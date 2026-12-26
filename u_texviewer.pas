{
  Vista de texturas del panel "Advanced object/material info".

  TTextureGallery muestra las miniaturas y abre la ampliacion con doble clic.
  Uso: Clear, un AddTexture por textura y EndLoad para dibujar el resultado.
  AddTexture lee la imagen de OpenGL, asi que requiere su contexto activo.
  Para listas largas, AddPending deja la lectura para cuando la miniatura se vea:
  entonces se llama a OnLoad, que debe rellenar la textura con ReadFromGL, o poner
  Pixels, Width y Height.
  Con OnActivate, el doble clic llama a ese evento y se amplia con clic derecho; con
  OnMark, el clic derecho llama a ese y se amplia con EnlargeSelected.
}
unit u_texviewer;

{$mode delphi}

interface

uses
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  OpenGL12, u_overlay, u_theme;

type
  TPixelArray = array of longword;  // BGRA, primera fila arriba

  // Copia propia de la imagen: sigue siendo valida si el editor descarga el TXD.
  TTextureItem = class
  private
    FHasAlpha: boolean;
    FPending: boolean; // falta leer la imagen
    procedure MakeThumb;
  public
    Name, Source: string;
    Note: string;               // segunda linea; vacia = medidas de la textura
    Used: boolean;              // la usa el modelo, no solo esta en el TXD
    Marked: boolean;            // con un corazon
    Width, Height: integer;     // 0 si no hay imagen
    Pixels: TPixelArray;
    Thumb: TBitmap;
    destructor Destroy; override;
    procedure ReadFromGL(glid: gluint);
    // Imagen a la medida pedida; lo transparente deja ver un fondo de cuadros.
    function Render(w, h: integer; transparency: boolean): TBitmap;
    function SizeText: string;
  end;

  // Panel con la textura ampliada.
  TTextureWindow = class(TOverlayPanel)
  private
    FItem: TTextureItem;
    FImage: TBitmap;
    FName: TEdit;
    FInfo: TLabel;
    FAlpha: TDarkCheck;    // dibujar la transparencia
    FBox: TPaintBox;
    procedure PaintImage(Sender: TObject);
    procedure AlphaClick(Sender: TObject);
  public
    Offset: integer;       // donde se abre; ver TOverlayPanel.ShowOver
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ShowTexture(item: TTextureItem);
  end;

  TTextureLoadEvent = procedure(index: integer; item: TTextureItem) of object;
  TTextureSelectEvent = procedure(index: integer) of object;

  TTextureGallery = class(TPanel)
  private
    FBar: TScrollBar;  // en pasos de SCROLL_STEP pixeles
    FItems: TList;
    FBox: TPaintBox;
    FSelected: integer;
    FMessage: string;
    FWindow: TTextureWindow;
    FOnLoad: TTextureLoadEvent;
    FOnSelect: TTextureSelectEvent;
    FOnActivate, FOnMark: TTextureSelectEvent;
    FCanEnlarge: boolean;
    FBack, FFore, FMarkBack, FMarkFore: TColor;
    FMore: TTimer;     // sigue cargando las miniaturas que faltan por leer
    FThumbs: integer;  // miniaturas cargadas bajo demanda
    procedure MoreTimer(Sender: TObject);
    procedure DropHiddenThumbs;
    procedure Enlarge;
    procedure LoadPixels(index: integer);
    procedure UpdateBar;
    procedure BarChange(Sender: TObject);
    function Columns: integer;
    function CellRect(index: integer): TRect;
    procedure PaintItems(Sender: TObject);
    procedure PaintHeart(const cell: TRect);
    procedure BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure BoxDblClick(Sender: TObject);
    procedure Wheel(Sender: TObject; Shift: TShiftState; WheelDelta: integer; MousePos: TPoint; var Handled: boolean);
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Clear;
    // glid = 0 indica que el modelo pide la textura pero no se ha encontrado.
    procedure AddTexture(const aname, asource: string; glid: gluint; aused: boolean);
    procedure AddPending(const aname, asource: string; awidth, aheight: integer; const anote: string = '');
    // emptymessage se muestra cuando no se ha anadido ninguna textura.
    procedure EndLoad(const emptymessage: string);
    procedure CloseEnlarged;
    procedure EnlargeSelected;           // la cierra si ya estaba abierta
    function Count: integer;
    property Selected: integer read FSelected;   // -1, ninguna
    function Item(index: integer): TTextureItem;
    procedure Mark(index: integer; marked: boolean);
    // La miniatura que hay bajo el raton, o -1.
    function ItemAtMouse: integer;
    procedure ScrollTo(step: integer);
    function Scrolled: integer;
    procedure SetSide(space: integer);   // hueco extra hasta la ampliacion
    property OnLoad: TTextureLoadEvent read FOnLoad write FOnLoad;
    property OnSelect: TTextureSelectEvent read FOnSelect write FOnSelect;
    property OnActivate: TTextureSelectEvent read FOnActivate write FOnActivate;
    property OnMark: TTextureSelectEvent read FOnMark write FOnMark;   // sin OnSelect
    property CanEnlarge: boolean read FCanEnlarge write FCanEnlarge;
  end;

implementation

uses
  u_edit;

const
  HEART_COLOR = $005A3CFF;   // BGR
  THUMB_SIZE  = 96;
  CELL_WIDTH  = 104;
  CELL_HEIGHT = 130;
  SCROLL_STEP = 13;    // asi la posicion cabe en los 16 bits de la barra
  LOAD_BUDGET = 40;    // ms de carga seguidos, para no bloquear la ventana
  MAX_THUMBS  = 1500;  // Windows limita los bitmaps que puede tener un programa

{ TTextureItem }

destructor TTextureItem.Destroy;
begin
  Thumb.Free;
  inherited;
end;

procedure TTextureItem.ReadFromGL(glid: gluint);
var
  previous, w, h: GLint;
  i: integer;
  opaque, visible: boolean;
begin
  if glid = 0 then
    exit;

  glGetIntegerv(GL_TEXTURE_BINDING_2D, @previous);
  glBindTexture(GL_TEXTURE_2D, glid);
  try
    w := 0;
    h := 0;
    glGetTexLevelParameteriv(GL_TEXTURE_2D, 0, GL_TEXTURE_WIDTH, @w);
    glGetTexLevelParameteriv(GL_TEXTURE_2D, 0, GL_TEXTURE_HEIGHT, @h);
    // Los formatos que el editor no sabe cargar dejan la textura sin tamano.
    if (w <= 0) or (h <= 0) then
      exit;

    SetLength(Pixels, w * h);
    glGetTexImage(GL_TEXTURE_2D, 0, GL_BGRA_EXT, GL_UNSIGNED_BYTE, @Pixels[0]);
    Width  := w;
    Height := h;
  finally
    glBindTexture(GL_TEXTURE_2D, previous);
  end;

  opaque  := True;
  visible := False;
  for i := 0 to High(Pixels) do
  begin
    if Pixels[i] shr 24 <> 255 then
      opaque := False;
    if Pixels[i] shr 24 <> 0 then
      visible := True;
  end;
  // Un alfa totalmente a cero es un canal sin usar, no una imagen invisible.
  FHasAlpha := visible and not opaque;
end;

procedure TTextureItem.MakeThumb;
var
  big: integer;
begin
  if (Thumb <> nil) or (Pixels = nil) then
    exit;
  big   := Max(Width, Height);
  Thumb := Render(Max(1, Width * THUMB_SIZE div big), Max(1, Height * THUMB_SIZE div big), True);
end;

function TTextureItem.Render(w, h: integer; transparency: boolean): TBitmap;
var
  x, y, sx, sy, x1, x2, y1, y2: integer;
  p, a, r, g, b, suma, n, back: longword;
  row: PByte;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(w, h);
  Result.BeginUpdate;
  for y := 0 to h - 1 do
  begin
    row := Result.ScanLine[y];
    y1  := y * Height div h;
    y2  := Max(y1, (y + 1) * Height div h - 1);
    for x := 0 to w - 1 do
    begin
      // Media de los pixeles de origen que caen en este punto.
      x1 := x * Width div w;
      x2 := Max(x1, (x + 1) * Width div w - 1);
      r := 0;
      g := 0;
      b := 0;
      suma := 0;
      for sy := y1 to y2 do
        for sx := x1 to x2 do
        begin
          p := Pixels[sy * Width + sx];
          if FHasAlpha and transparency then
            a := p shr 24
          else
            a := 255;
          Inc(b, (p and 255) * a div 255);
          Inc(g, ((p shr 8) and 255) * a div 255);
          Inc(r, ((p shr 16) and 255) * a div 255);
          Inc(suma, a);
        end;
      n := (x2 - x1 + 1) * (y2 - y1 + 1);

      if odd((x div 8) + (y div 8)) then
        back := 150
      else
        back := 200;
      back := back * (255 * n - suma) div 255;

      row[x * 3]     := Min(255, (b + back) div n);
      row[x * 3 + 1] := Min(255, (g + back) div n);
      row[x * 3 + 2] := Min(255, (r + back) div n);
    end;
  end;
  Result.EndUpdate;
end;

function TTextureItem.SizeText: string;
begin
  if Note <> '' then
    Result := Note
  else if Width > 0 then
    Result := Format('%d x %d', [Width, Height])
  else if Source = '' then
    Result := 'not found'
  else
    Result := 'no preview';
end;

{ TTextureWindow }

constructor TTextureWindow.Create(AOwner: TComponent);
var
  top: TPanel;
begin
  inherited Create(AOwner);
  Title := 'Texture';

  top := TPanel.Create(Self);
  top.Parent := Self;
  top.SetBounds(0, 40, 200, 50);
  top.Align  := alTop;
  top.BevelOuter := bvNone;
  top.ParentColor := True;

  // Es un campo de texto para poder copiar el nombre.
  FName := TEdit.Create(Self);
  FName.Parent   := top;
  FName.ReadOnly := True;
  StyleField(FName);
  FName.SetBounds(2, 4, top.ClientWidth - 4, 19);
  FName.Anchors := [akLeft, akTop, akRight];

  FInfo := TLabel.Create(Self);
  FInfo.Parent := top;
  FInfo.Font.Color := OVERLAY_DIM;
  FInfo.SetBounds(2, 29, 200, 15);

  FAlpha := TDarkCheck.Make(top, 'Transparency', top.ClientWidth - 112, 27, 110, nil);
  FAlpha.Anchors  := [akTop, akRight];
  FAlpha.TabStop  := False;
  FAlpha.Checked  := True;
  FAlpha.OnChange := AlphaClick;

  FBox := TPaintBox.Create(Self);
  FBox.Parent  := Self;
  FBox.Align   := alClient;
  FBox.OnPaint := PaintImage;
end;

destructor TTextureWindow.Destroy;
begin
  FImage.Free;
  inherited;
end;

procedure TTextureWindow.ShowTexture(item: TTextureItem);
begin
  FreeAndNil(FImage);
  FItem := item;
  // La galeria llama con nil antes de borrar sus texturas.
  if (item = nil) or (item.Pixels = nil) then
  begin
    FItem := nil;
    HidePanel;
    exit;
  end;

  FImage := item.Render(item.Width, item.Height, FAlpha.Checked);
  FName.Text := item.Name;
  FInfo.Caption  := item.SizeText + '   ' + item.Source;
  FAlpha.Visible := item.FHasAlpha;
  FBox.Invalidate;
  if Visible = False then
    ShowOver(GtaEditor.GlPanel, Offset, 560, 620);
end;

procedure TTextureWindow.AlphaClick(Sender: TObject);
begin
  if FItem <> nil then
    ShowTexture(FItem);
end;

procedure TTextureWindow.PaintImage(Sender: TObject);
var
  scale: double;
  w, h, x, y: integer;
begin
  if FImage = nil then
    exit;
  // Ajusta la imagen a la ventana sin deformarla.
  scale := Min((FBox.Width - 12) / FImage.Width, (FBox.Height - 12) / FImage.Height);
  w := Max(1, Trunc(FImage.Width * scale));
  h := Max(1, Trunc(FImage.Height * scale));
  x := (FBox.Width - w) div 2;
  y := (FBox.Height - h) div 2;
  FBox.Canvas.StretchDraw(Rect(x, y, x + w, y + h), FImage);
end;

{ TTextureGallery }

constructor TTextureGallery.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems    := TList.Create;
  FSelected := -1;
  FBack     := OVERLAY_FIELD;
  FFore     := OVERLAY_TEXT;
  FMarkBack := OVERLAY_LINE;
  FMarkFore := OVERLAY_MARK;
  Color     := FBack;
  BevelOuter := bvNone;

  // Solo se dibuja lo visible: la LCL no admite controles de mas de 100000
  // pixeles, y la lista completa de objetos los supera.
  FBar := TScrollBar.Create(Self);
  FBar.Parent   := Self;
  FBar.Kind     := sbVertical;
  FBar.Align    := alRight;
  FBar.TabStop  := False;
  FBar.OnChange := BarChange;

  FBox := TPaintBox.Create(Self);
  FBox.Parent := Self;
  FBox.Align  := alClient;
  FBox.ShowHint    := True;
  FBox.OnPaint     := PaintItems;
  FBox.OnMouseDown := BoxMouseDown;
  FBox.OnDblClick  := BoxDblClick;
  FBox.OnMouseWheel := Wheel;
  OnMouseWheel      := Wheel;

  FWindow := TTextureWindow.Create(Self);
  FWindow.Offset := 460 + OVERLAY_GAP;   // junto al panel en el que esta la galeria
  FCanEnlarge := True;

  FMore := TTimer.Create(Self);
  FMore.Enabled  := False;
  FMore.Interval := 10;
  FMore.OnTimer  := MoreTimer;
end;

destructor TTextureGallery.Destroy;
begin
  Clear;
  FItems.Free;
  inherited;
end;

procedure TTextureGallery.Clear;
var
  i: integer;
begin
  FWindow.ShowTexture(nil);
  for i := 0 to FItems.Count - 1 do
    TTextureItem(FItems[i]).Free;
  FItems.Clear;
  FSelected := -1;
  FThumbs   := 0;
end;

procedure TTextureGallery.AddTexture(const aname, asource: string; glid: gluint; aused: boolean);
var
  item: TTextureItem;
begin
  item := TTextureItem.Create;
  FItems.Add(item);
  item.Name   := aname;
  item.Source := asource;
  item.Used   := aused;
  item.ReadFromGL(glid);
  item.MakeThumb;
end;

procedure TTextureGallery.AddPending(const aname, asource: string; awidth, aheight: integer; const anote: string);
var
  item: TTextureItem;
begin
  item := TTextureItem.Create;
  FItems.Add(item);
  item.Name   := aname;
  item.Source := asource;
  item.Width  := awidth;
  item.Height := aheight;
  item.Note   := anote;
  item.FPending := True;
end;

procedure TTextureGallery.LoadPixels(index: integer);
var
  item: TTextureItem;
begin
  item := TTextureItem(FItems[index]);
  if not item.FPending or (item.Pixels <> nil) or not Assigned(FOnLoad) then
    exit;
  try
    FOnLoad(index, item);
  except
    on EStreamError do; // se trata igual que un formato desconocido
  end;
  if item.Pixels = nil then
  begin
    item.FPending := False;
    item.Width    := 0;
  end;
end;

procedure TTextureGallery.MoreTimer(Sender: TObject);
begin
  FMore.Enabled := False;
  FBox.Invalidate;
end;

// Libera las miniaturas que no se ven; se vuelven a leer si hace falta.
procedure TTextureGallery.DropHiddenThumbs;
var
  i: integer;
  r: TRect;
  item: TTextureItem;
begin
  for i := 0 to FItems.Count - 1 do
  begin
    item := TTextureItem(FItems[i]);
    r := CellRect(i);
    if item.FPending and (item.Thumb <> nil) and
      ((r.Bottom < 0) or (r.Top > FBox.Height)) then
    begin
      FreeAndNil(item.Thumb);
      Dec(FThumbs);
    end;
  end;
end;

procedure TTextureGallery.EndLoad(const emptymessage: string);
begin
  FMessage := emptymessage;
  FBar.Position := 0;
  UpdateBar;
  FBox.Invalidate;
end;

procedure TTextureGallery.UpdateBar;
var
  total, page: integer;
begin
  total := ((FItems.Count + Columns - 1) div Columns) * CELL_HEIGHT div SCROLL_STEP;
  page  := Max(1, FBox.Height div SCROLL_STEP);
  FBar.Enabled     := total > page;
  FBar.LargeChange := page;
  FBar.SmallChange := CELL_HEIGHT div SCROLL_STEP div 2;
  // Con PageSize, la ultima posicion util es Max - PageSize.
  FBar.PageSize := 0;
  FBar.Max      := Max(1, total);
  FBar.PageSize := Min(page, FBar.Max);
  ScrollTo(FBar.Position);
end;

procedure TTextureGallery.ScrollTo(step: integer);
begin
  FBar.Position := EnsureRange(step, 0, Max(0, FBar.Max - FBar.PageSize));
end;

procedure TTextureGallery.BarChange(Sender: TObject);
begin
  FBox.Invalidate;
end;

procedure TTextureGallery.Resize;
begin
  inherited;
  if FBox <> nil then
    UpdateBar;
end;

function TTextureGallery.Columns: integer;
begin
  Result := Max(1, FBox.Width div CELL_WIDTH);
end;

function TTextureGallery.CellRect(index: integer): TRect;
begin
  Result := Bounds((index mod Columns) * CELL_WIDTH, (index div Columns) * CELL_HEIGHT - FBar.Position * SCROLL_STEP,
    CELL_WIDTH, CELL_HEIGHT);
end;

function TTextureGallery.Scrolled: integer;
begin
  Result := FBar.Position;
end;

function TTextureGallery.ItemAtMouse: integer;
var
  i: integer;
  p: TPoint;
begin
  Result := -1;
  p      := FBox.ScreenToClient(Mouse.CursorPos);
  if PtInRect(FBox.ClientRect, p) then
    for i := 0 to FItems.Count - 1 do
      if PtInRect(CellRect(i), p) then
        exit(i);
end;

// En la esquina de la miniatura, con el borde oscuro para que se vea sobre cualquiera.
procedure TTextureGallery.PaintHeart(const cell: TRect);
const
  HEART = #$E2#$99#$A5;
var
  x, y, i, k: integer;
begin
  with FBox.Canvas do
  begin
    Font.Name   := 'Segoe UI Symbol';
    Font.Height := -20;
    Brush.Style := bsClear;
    x := cell.Right - 6 - TextWidth(HEART);
    y := cell.Top;
    Font.Color := OVERLAY_BACK;
    for i := -1 to 1 do
      for k := -1 to 1 do
        TextOut(x + i, y + k, HEART);
    Font.Color := HEART_COLOR;
    TextOut(x, y, HEART);
    Brush.Style := bsSolid;
    Font.Assign(FBox.Font);
  end;
end;

procedure TTextureGallery.PaintItems(Sender: TObject);
var
  i: integer;
  r, text: TRect;
  item: TTextureItem;
  started: QWord;
begin
  started := GetTickCount64;
  if FThumbs > MAX_THUMBS then
    DropHiddenThumbs;

  with FBox.Canvas do
  begin
    Brush.Color := FBack;
    FillRect(FBox.ClientRect);
    Font.Color := FFore;
    if FItems.Count = 0 then
      TextOut(6, 6, FMessage);

    for i := 0 to FItems.Count - 1 do
    begin
      r := CellRect(i);
      if (r.Bottom < ClipRect.Top) or (r.Top > ClipRect.Bottom) then
        continue;
      item := TTextureItem(FItems[i]);
      if item.FPending and (item.Thumb = nil) then
        if GetTickCount64 - started < LOAD_BUDGET then
        begin
          LoadPixels(i);
          item.MakeThumb;
          item.Pixels := nil; // solo se conserva la miniatura
          if item.Thumb <> nil then
            Inc(FThumbs);
        end
        else
          FMore.Enabled := True;

      Brush.Color := FBack;
      Font.Color  := FFore;
      if i = FSelected then
      begin
        Brush.Color := FMarkBack;
        Font.Color  := FMarkFore;
        FillRect(r);
      end;

      if item.Thumb <> nil then
        Draw(r.Left + (CELL_WIDTH - item.Thumb.Width) div 2,
          r.Top + 3 + (THUMB_SIZE - item.Thumb.Height) div 2, item.Thumb);

      Brush.Style := bsClear;
      // En negrita, las que usa el modelo.
      if item.Used then
        Font.Style := [fsBold]
      else
        Font.Style := [];
      text := Rect(r.Left + 3, r.Top + THUMB_SIZE + 4, r.Right - 3, r.Top + THUMB_SIZE + 19);
      TextRect(text, text.Left, text.Top, item.Name);
      Font.Style := [];
      TextOut(text.Left, text.Top + 14, item.SizeText);
      Brush.Style := bsSolid;
      if item.Marked then
        PaintHeart(r);
    end;
  end;
end;

procedure TTextureGallery.BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  i: integer;
begin
  FSelected := -1;
  FBox.Hint := '';
  for i := 0 to FItems.Count - 1 do
    if PtInRect(CellRect(i), Point(X, Y)) then
    begin
      FSelected := i;
      FBox.Hint := TTextureItem(FItems[i]).Name;
    end;
  FBox.Invalidate;

  // Con la ampliacion ya abierta basta un clic para cambiar de textura.
  if FWindow.Visible or ((Button = mbRight) and Assigned(FOnActivate) and not Assigned(FOnMark)) then
    Enlarge;

  if (Button = mbRight) and Assigned(FOnMark) then
  begin
    if FSelected <> -1 then
      FOnMark(FSelected);   // puede vaciar la galeria
    exit;
  end;

  if Assigned(FOnSelect) and (FSelected <> -1) then
    FOnSelect(FSelected);
end;

// Una fila por paso. Siempre se da por atendida: si no, la rueda llega a la
// ventana principal y mueve la camara.
procedure TTextureGallery.Wheel(Sender: TObject; Shift: TShiftState; WheelDelta: integer; MousePos: TPoint; var Handled: boolean);
begin
  ScrollTo(FBar.Position - WheelDelta * CELL_HEIGHT div SCROLL_STEP div 120);
  Handled := True;
end;

procedure TTextureGallery.BoxDblClick(Sender: TObject);
begin
  if FSelected = -1 then
    exit;
  if Assigned(FOnActivate) then
    FOnActivate(FSelected)
  else
    Enlarge;
end;

procedure TTextureGallery.SetSide(space: integer);
begin
  FWindow.Offset := 460 + OVERLAY_GAP + space;
end;

procedure TTextureGallery.CloseEnlarged;
begin
  FWindow.HidePanel;
end;

procedure TTextureGallery.EnlargeSelected;
begin
  if FWindow.Visible then
    FWindow.HidePanel
  else
    Enlarge;
end;

function TTextureGallery.Count: integer;
begin
  Result := FItems.Count;
end;

function TTextureGallery.Item(index: integer): TTextureItem;
begin
  Result := TTextureItem(FItems[index]);
end;

procedure TTextureGallery.Mark(index: integer; marked: boolean);
begin
  Item(index).Marked := marked;
  FBox.Invalidate;
end;

procedure TTextureGallery.Enlarge;
begin
  if (FSelected = -1) or not FCanEnlarge then
    exit;
  // De las cargadas bajo demanda solo se conserva la imagen ampliada.
  if (FWindow.FItem <> nil) and FWindow.FItem.FPending then
    FWindow.FItem.Pixels := nil;
  LoadPixels(FSelected);
  FWindow.ShowTexture(TTextureItem(FItems[FSelected]));
end;

end.
