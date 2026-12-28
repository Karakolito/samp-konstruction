{ Panel oscuro sobre la vista 3D, con el aspecto del cuadro de controles: titulo,
  boton de cerrar y borde derecho de la vista. De el heredan los buscadores.

  Uso, en la clase heredada:
    constructor: inherited Create(AOwner), Title, y los controles con Parent := Self
                 (StyleField da los colores a los campos de texto);
    KeyPress_:   las teclas propias, con el foco en el panel.
  Y desde el editor:
    panel.ShowOver(GlPanel);   panel.HidePanel;   panel.Covers(x, y)

  Al abrirse entra deslizandose unos pixeles; Slides = False lo quita. Los botones cambian de
  color poco a poco (u_motion). }
unit u_overlay;

{$mode delphi}

interface

uses
  Windows, Classes, SysUtils, Types, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType, LCLIntf, u_motion;

const
  OVERLAY_BACK  = $001E1B19;   // BGR
  OVERLAY_FIELD = $002F2B28;
  OVERLAY_LINE  = $00504A46;
  OVERLAY_TEXT  = $00F2F2F2;
  OVERLAY_DIM   = $00A8A8A8;
  OVERLAY_MARK  = $001AD9FF;   // el amarillo de las teclas activas
  OVERLAY_HOVER = $003B3733;   // boton senalado
  OVERLAY_FONT  = 'Segoe UI';
  OVERLAY_FONT_PX = 12;
  OVERLAY_GAP   = 12;          // hasta el borde de la vista
  LOGO_SIZE     = 64;          // el del titulo, ver LogoTitle
  OVERLAY_ICON  = 36;          // lado de los iconos de la esquina

  APP_NAME      = 'SA:MP Konstruction: Map Editor';

type
  TWheelEvent = procedure(delta: integer) of object;

  // Los botones de MakeButton. Con Keys, su tecla sale en gris: a la derecha del texto si
  // cabe, o debajo con KeysBelow.
  TOverlayButton = class(TLabel)
  private
    FKeys: string;
    FHover: boolean;
    FBack, FFore: TColorFade;
    procedure SetKeys(const value: string);
    procedure SetHover(value: boolean);
  protected
    procedure Paint; override;
  public
    KeysBelow: boolean;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    property Keys: string read FKeys write SetKeys;
  end;

  TOverlayPanel = class(TPanel)
  private
    FTop: TPanel;
    FTitle, FClose: TLabel;
    FView: TWinControl;
    FSlide: TMotion;         // de 1, apartado, a 0, en su sitio
    FAway, FShift: TPoint;   // cuanto se aparta, y cuanto lo esta ahora
    procedure Put(view: TWinControl; x, y, w, h: integer);
    procedure SlideStep(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    procedure CloseEnter(Sender: TObject);
    procedure CloseLeave(Sender: TObject);
    procedure ButtonEnter(Sender: TObject);
    procedure ButtonLeave(Sender: TObject);
    procedure SwallowWheel(Sender: TObject; Shift: TShiftState; WheelDelta: integer; MousePos: TPoint; var Handled: boolean);
    function GetTitle: string;
    procedure SetTitle(const value: string);
  protected
    procedure Paint; override;
    procedure StyleField(field: TCustomEdit);
    // Queda unido a otro panel, que lo abre y lo cierra: sin boton de cerrar ni Esc.
    procedure Attach;
    function MakeButton(where: TWinControl; const text: string; click: TNotifyEvent): TLabel;
    // Boton a la derecha del titulo; MarkButton lo resalta mientras esta activo.
    function AddButton(const text: string; click: TNotifyEvent): TLabel;
    procedure MarkButton(button: TLabel; active: boolean);
    procedure BigTitle;
    procedure NoCloseButton;
    // El logo y el nombre del programa en lugar del titulo.
    function LogoTitle: TWinControl;
    // Texto a la derecha del titulo, hasta el borde.
    function AddDetail: TLabel;
  public
    Attached: boolean;   // ver Attach
    Slides: boolean;     // si entra deslizandose
    OnHidden: TNotifyEvent;   // despues de cerrarse, por lo que sea
    OnWheel: TWheelEvent;     // la rueda, con el raton encima
    TopGap: integer;   // hasta el borde superior; de fabrica, debajo del icono de la camara
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Pasa a ocupar un hueco de otro panel, como una de sus pestanas: sin titulo ni borde.
    procedure MakePage(where: TWinControl);
    // Lo muestra sobre view, a offset pixeles de su borde derecho. Con h = 0 llega
    // de arriba a abajo.
    procedure ShowOver(view: TWinControl; offset: integer = 0; w: integer = 460; h: integer = 0);
    // Lo muestra en ese sitio de la vista, aunque una parte quede fuera.
    procedure ShowAt(view: TWinControl; x, y, w, h: integer);
    // Lo muestra en el centro de view.
    procedure ShowCentered(view: TWinControl; w, h: integer);
    procedure HidePanel; virtual;
    // Tecla pulsada con el foco en el panel; True si la ha usado.
    function KeyPress_(key: word): boolean; virtual;
    function HasFocus: boolean;
    // x, y: punto de la vista
    function Covers(x, y: integer): boolean;
    property Title: string read GetTitle write SetTitle;
  end;

  TIconKind = (ikCamera, ikAxis, ikCar, ikHidden, ikBrush, ikPath);

  // Icono en la esquina superior derecha de la vista (Place) o dentro de un panel.
  TOverlayIcon = class(TCustomControl)
  private
    FKind: TIconKind;
    FActive, FHover: boolean;
    FView: TWinControl;
    FCount: integer;
    FLit: TMotion;       // 1, en amarillo
    procedure LitStep(Sender: TObject);
    procedure SetActive(value: boolean);
    procedure SetCount(value: integer);
  protected
    procedure Paint; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure DblClick; override;
  public
    constructor Create(AOwner: TComponent; kind: TIconKind); reintroduce;
    destructor Destroy; override;
    // Lo coloca; hay que repetirlo si cambia el tamano de la vista. slot: 0 es la
    // esquina, 1 a su izquierda...
    procedure Place(view: TWinControl; slot: integer);
    function Covers(x, y: integer): boolean;
    property Active: boolean read FActive write SetActive; // su panel esta abierto
    property Count: integer read FCount write SetCount;    // numero debajo; 0, sin el
    property ShowHint;
    property OnClick;
  end;

  // Logo y nombre del programa. El logo es el icono del ejecutable (ver logo.py).
  TLogoHeader = class(TCustomControl)
  protected
    procedure Paint; override;
  public
    constructor Make(where: TWinControl; x, y: integer);
  end;

  // Recuadro con un nombre apagado y un texto, dentro de un panel.
  TOverlayText = class(TCustomControl)
  private
    FName, FText: string;
    FNameColor: TColor;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Show_(const name_, text: string);
    property NameColor: TColor read FNameColor write FNameColor;   // apagado si no se cambia
    property Text: string read FText;
    property ShowHint;
    property OnClick;
    property OnMouseUp;
  end;

// Numeros que hay en un texto, sea cual sea el separador: '1.5, -2; 3'.
function ReadNumbers(const text: string; out values: array of double): integer;

// Oscurece las barras de desplazamiento de control y de lo que tiene dentro.
procedure DarkBars(control: TWinControl);

implementation

// Barras de desplazamiento oscuras; en Windows antiguos quedan como siempre.
function SetWindowTheme(wnd: THandle; app, ids: PWideChar): longint; stdcall; external 'uxtheme.dll';

var
  sliding: array of record      // lo que se mueve en este paso, ver MoveSliding
    panel: TOverlayPanel;
    place: TPoint;
  end;

function ReadNumbers(const text: string; out values: array of double): integer;
var
  i, start, code: integer;
  value: double;
begin
  Result := 0;
  i := 1;
  while (i <= Length(text)) and (Result <= High(values)) do
  begin
    start := i;
    if text[i] in ['-', '+'] then
      Inc(i);
    while (i <= Length(text)) and (text[i] in ['0'..'9', '.']) do
      Inc(i);
    Val(Copy(text, start, i - start), value, code);
    if (i > start) and (code = 0) then
    begin
      values[Result] := value;
      Inc(Result);
    end
    else if i = start then
      Inc(i);
  end;
end;

procedure DarkBars(control: TWinControl);
var
  i: integer;
begin
  if (control is TCustomMemo) or (control is TCustomListBox) or (control is TScrollBar) then
    SetWindowTheme(control.Handle, 'DarkMode_Explorer', nil);
  for i := 0 to control.ControlCount - 1 do
    if control.Controls[i] is TWinControl then
      DarkBars(TWinControl(control.Controls[i]));
end;

{ ---- TLogoHeader ---- }

constructor TLogoHeader.Make(where: TWinControl; x, y: integer);
begin
  inherited Create(where);
  Parent         := where;
  DoubleBuffered := True;
  SetBounds(x, y, 300, LOGO_SIZE);
end;

procedure TLogoHeader.Paint;
const
  NAME: array[0..2] of string = ('SA:MP ', 'K', 'onstruction');
var
  logo: HICON;
  i, x: integer;
begin
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.FillRect(ClientRect);
  logo := LoadImage(HInstance, 'MAINICON', IMAGE_ICON, LOGO_SIZE, LOGO_SIZE, 0);
  if logo <> 0 then
  begin
    DrawIconEx(Canvas.Handle, 0, 0, logo, LOGO_SIZE, LOGO_SIZE, 0, 0, DI_NORMAL);
    DestroyIcon(logo);
  end;

  Canvas.Font.Name   := OVERLAY_FONT;
  Canvas.Font.Style  := [fsBold];
  Canvas.Font.Height := -21;
  x := LOGO_SIZE + 14;
  for i := 0 to High(NAME) do
  begin
    Canvas.Font.Color := OVERLAY_TEXT;
    if i = 1 then
      Canvas.Font.Color := OVERLAY_MARK;
    Canvas.TextOut(x, 7, NAME[i]);
    Inc(x, Canvas.TextWidth(NAME[i]));
  end;
  Canvas.Font.Style  := [];
  Canvas.Font.Height := -14;
  Canvas.Font.Color  := OVERLAY_DIM;
  Canvas.TextOut(LOGO_SIZE + 14, 35, 'Map Editor');
end;

{ ---- TOverlayPanel ---- }

constructor TOverlayPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Visible     := False;
  Slides      := True;
  FSlide      := TMotion.Create(SlideStep);
  TopGap      := 2 * OVERLAY_GAP + OVERLAY_ICON;
  Width       := 460;
  BevelOuter  := bvNone;
  Color       := OVERLAY_BACK;
  Font.Color  := OVERLAY_TEXT;
  BorderWidth := 8;
  DoubleBuffered := True;
  OnMouseWheel   := SwallowWheel;

  FTop := TPanel.Create(Self);
  FTop.Parent      := Self;
  FTop.Align       := alTop;
  FTop.Height      := 24;
  FTop.BevelOuter  := bvNone;
  FTop.ParentColor := True;

  FTitle := TLabel.Create(Self);
  FTitle.Parent     := FTop;
  FTitle.Font.Style := [fsBold];
  FTitle.SetBounds(2, 2, 200, 16);

  FClose := TLabel.Create(Self);
  FClose.Parent      := FTop;
  FClose.AutoSize    := False;
  FClose.Alignment   := taCenter;
  FClose.Layout      := tlCenter;
  FClose.Caption     := #$C3#$97; // signo de multiplicar, en UTF-8
  FClose.Font.Size   := 13;
  FClose.Font.Color  := OVERLAY_DIM;
  FClose.Cursor      := crHandPoint;
  FClose.SetBounds(FTop.ClientWidth - 24, 0, 24, 20);
  FClose.Anchors      := [akTop, akRight];
  FClose.OnClick      := CloseClick;
  FClose.OnMouseEnter := CloseEnter;
  FClose.OnMouseLeave := CloseLeave;
end;

destructor TOverlayPanel.Destroy;
begin
  FSlide.Free;
  inherited;
end;

procedure TOverlayPanel.Paint;
begin
  Canvas.Brush.Color := Color;
  Canvas.Pen.Color   := OVERLAY_LINE;
  if BorderWidth = 0 then      // ver MakePage
    Canvas.Pen.Color := Color;
  Canvas.Rectangle(0, 0, Width, Height);
end;

procedure TOverlayPanel.BigTitle;
begin
  FTitle.Font.Height := -17;
  FTop.Height := 30;
end;

procedure TOverlayPanel.NoCloseButton;
begin
  FClose.Visible := False;
end;

function TOverlayPanel.LogoTitle: TWinControl;
begin
  FTop.Height := LOGO_SIZE + 10;
  Result := TLogoHeader.Make(FTop, 6, 6);
end;

procedure TOverlayPanel.StyleField(field: TCustomEdit);
begin
  field.BorderStyle := bsNone;
  field.Color       := OVERLAY_FIELD;
  field.Font.Color  := OVERLAY_TEXT;
end;

constructor TOverlayButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBack := TColorFade.Create(Self);
  FFore := TColorFade.Create(Self);
end;

destructor TOverlayButton.Destroy;
begin
  FreeAndNil(FBack);
  FreeAndNil(FFore);
  inherited;
end;

procedure TOverlayButton.SetHover(value: boolean);
begin
  FHover := value;
  Invalidate;
end;

procedure TOverlayButton.SetKeys(const value: string);
begin
  if FKeys = value then
    exit;
  FKeys := value;
  Invalidate;
end;

procedure TOverlayButton.Paint;
const
  GAP = 8;
var
  x, y, h, textw, keysw: integer;
  shown: string;
  back: TColor;
begin
  back := Color;
  if FHover and ((back = OVERLAY_FIELD) or (back = OVERLAY_BACK)) then
    back := OVERLAY_HOVER;      // el que ya esta resaltado se queda como esta
  Canvas.Font        := Font;
  Canvas.Font.Color  := FFore.Toward(Font.Color);
  Canvas.Brush.Color := FBack.Toward(back);
  Canvas.Brush.Style := bsSolid;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Style := bsClear;
  shown := FKeys;
  h     := Canvas.TextHeight('Mg');
  textw := Canvas.TextWidth(Caption);
  if FKeys = '' then
  begin
    Canvas.TextOut((Width - textw) div 2, (Height - h) div 2, Caption);
    exit;
  end;
  keysw := Canvas.TextWidth(shown);
  if KeysBelow then
  begin
    if keysw > Width - 6 then
    begin
      shown := '...';
      keysw := Canvas.TextWidth(shown);
    end;
    y := (Height - 2 * h) div 2;
    Canvas.TextOut((Width - textw) div 2, y, Caption);
    x := (Width - keysw) div 2;
    Inc(y, h);
  end
  else
  begin
    y := (Height - h) div 2;
    if textw + GAP + keysw > Width - 6 then
    begin
      Canvas.TextOut((Width - textw) div 2, y, Caption);
      exit;
    end;
    x := (Width - textw - GAP - keysw) div 2;
    Canvas.TextOut(x, y, Caption);
    Inc(x, textw + GAP);
  end;
  Canvas.Font.Color := OVERLAY_DIM;
  Canvas.TextOut(x, y, shown);
end;

function TOverlayPanel.MakeButton(where: TWinControl; const text: string; click: TNotifyEvent): TLabel;
begin
  Result := TOverlayButton.Create(Self);
  Result.Parent      := where;
  Result.AutoSize    := False;
  Result.Alignment   := taCenter;
  Result.Layout      := tlCenter;
  Result.Transparent := False;
  Result.Caption     := text;
  Result.Cursor      := crHandPoint;
  Result.OnClick     := click;
  Result.OnDblClick  := click;   // dos clics seguidos cuentan como dos
  Result.OnMouseEnter := ButtonEnter;
  Result.OnMouseLeave := ButtonLeave;
  Result.SetBounds(0, 0, 64, 20);
  MarkButton(Result, False);
end;

procedure TOverlayPanel.ButtonEnter(Sender: TObject);
begin
  TOverlayButton(Sender).SetHover(True);
end;

procedure TOverlayPanel.ButtonLeave(Sender: TObject);
begin
  TOverlayButton(Sender).SetHover(False);
end;

procedure TOverlayPanel.Attach;
begin
  Attached := True;
  NoCloseButton;
end;

procedure TOverlayPanel.MakePage(where: TWinControl);
begin
  Attached     := True;
  Slides       := False;
  Parent       := where;
  FTop.Visible := False;
  BorderWidth  := 0;
  Align        := alClient;
end;

function TOverlayPanel.AddButton(const text: string; click: TNotifyEvent): TLabel;
begin
  Result := MakeButton(FTop, text, click);
  Result.AnchorSideLeft.Control := FTitle;
  Result.AnchorSideLeft.Side    := asrRight;
  Result.BorderSpacing.Left     := 12;
end;

function TOverlayPanel.AddDetail: TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent        := FTop;
  Result.ShowAccelChar := False;
  Result.Font.Color    := OVERLAY_MARK;
  Result.Top           := FTitle.Top;
  Result.AnchorSideLeft.Control := FTitle;
  Result.AnchorSideLeft.Side    := asrRight;
  Result.BorderSpacing.Left     := 10;
end;

procedure TOverlayPanel.MarkButton(button: TLabel; active: boolean);
begin
  if active then
  begin
    button.Color      := OVERLAY_LINE;
    button.Font.Color := OVERLAY_MARK;
  end
  else
  begin
    button.Color      := OVERLAY_FIELD;
    button.Font.Color := OVERLAY_TEXT;
  end;
end;

// Lo pone en ese sitio y, si no se veia, empieza a entrar: desde el lado de la vista que le
// queda mas cerca o, si va en el centro, desde abajo.
procedure TOverlayPanel.Put(view: TWinControl; x, y, w, h: integer);
const
  DISTANCE = 20;
var
  left_, right_: integer;
begin
  if Visible = False then
  begin
    FSlide.Jump(0);
    FShift := Point(0, 0);
    if Slides and AnimationsAllowed then
    begin
      left_  := x - Parent.ScreenToClient(view.ClientToScreen(Point(0, 0))).x;
      right_ := view.Width - left_ - w;
      FAway  := Point(0, 0);
      if Abs(left_ - right_) < 2 * OVERLAY_GAP then
        FAway.y := DISTANCE
      else if left_ > right_ then
        FAway.x := DISTANCE
      else
        FAway.x := -DISTANCE;
      FShift := FAway;
      FSlide.Jump(1);
      FSlide.Go(0);
    end;
  end;
  SetBounds(x + FShift.x, y + FShift.y, w, h);
end;

procedure TOverlayPanel.SlideStep(Sender: TObject);
var
  next: TPoint;
begin
  next := Point(Round(FAway.x * FSlide.Value), Round(FAway.y * FSlide.Value));
  if (next.x = FShift.x) and (next.y = FShift.y) then
    exit;
  // desde donde este ahora: la ventana ha podido cambiar de tamano
  if HandleAllocated then
  begin
    SetLength(sliding, Length(sliding) + 1);
    sliding[High(sliding)].panel := Self;
    sliding[High(sliding)].place := Point(Left - FShift.x + next.x, Top - FShift.y + next.y);
  end
  else
    SetBounds(Left - FShift.x + next.x, Top - FShift.y + next.y, Width, Height);
  FShift := next;
end;

// Al acabar el paso, todos a la vez: uno a uno tardan el doble, y el menu mueve hasta diez.
procedure MoveSliding;
var
  i: integer;
  batch: HDWP;
begin
  if Length(sliding) = 0 then
    exit;
  batch := BeginDeferWindowPos(Length(sliding));
  for i := 0 to High(sliding) do
    if batch <> 0 then
      batch := DeferWindowPos(batch, sliding[i].panel.Handle, 0, sliding[i].place.x, sliding[i].place.y,
        0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
  if (batch = 0) or (EndDeferWindowPos(batch) = False) then
    for i := 0 to High(sliding) do
      with sliding[i] do
        panel.SetBounds(place.x, place.y, panel.Width, panel.Height);
  sliding := nil;
end;

procedure TOverlayPanel.ShowOver(view: TWinControl; offset, w, h: integer);
var
  corner: TPoint;
  full, before: boolean;
  wanted: integer;
begin
  before := Visible;
  FView  := view;
  Parent := GetParentForm(view);
  corner := Parent.ScreenToClient(view.ClientToScreen(Point(0, 0)));
  full   := h = 0;
  wanted := h;
  h      := view.Height - TopGap - OVERLAY_GAP;
  if full = False then
    h := Min(wanted, h);
  w := Max(200, Min(w, view.Width - offset - 2 * OVERLAY_GAP));
  Anchors := [];
  Put(view, corner.x + view.Width - offset - w - OVERLAY_GAP, corner.y + TopGap, w, h);
  if full then
    Anchors := [akTop, akRight, akBottom]
  else
    Anchors := [akTop, akRight];
  Visible := True;
  BringToFront;
  if before = False then
    DarkBars(Self);
end;

procedure TOverlayPanel.ShowAt(view: TWinControl; x, y, w, h: integer);
var
  corner: TPoint;
  before: boolean;
begin
  before  := Visible;
  FView   := view;
  Parent  := GetParentForm(view);
  corner  := Parent.ScreenToClient(view.ClientToScreen(Point(0, 0)));
  Anchors := [akLeft, akTop];
  Put(view, corner.x + x, corner.y + y, w, h);
  if before then
    exit;       // al desplazar el menu se repite en cada paso
  Visible := True;
  BringToFront;
  DarkBars(Self);
end;

procedure TOverlayPanel.ShowCentered(view: TWinControl; w, h: integer);
begin
  TopGap := Max(OVERLAY_GAP, (view.Height - h) div 2);
  ShowOver(view, Max(0, (view.Width - w) div 2 - OVERLAY_GAP), w, h);
end;

procedure TOverlayPanel.HidePanel;
var
  form: TCustomForm;
begin
  if Visible = False then
    exit;
  form := GetParentForm(Self);
  if HasFocus and (form <> nil) and (FView <> nil) then
    form.ActiveControl := FView; // el teclado vuelve a la vista
  Visible := False;
  if Assigned(OnHidden) then
    OnHidden(Self);
end;

function TOverlayPanel.KeyPress_(key: word): boolean;
begin
  Result := False;
end;

function TOverlayPanel.HasFocus: boolean;
var
  form: TCustomForm;
begin
  form   := GetParentForm(Self);
  Result := Visible and (form <> nil) and (form.ActiveControl <> nil) and
    ((form.ActiveControl = Self) or ContainsControl(form.ActiveControl));
end;

function TOverlayPanel.Covers(x, y: integer): boolean;
begin
  Result := Visible and (FView <> nil) and
    PtInRect(BoundsRect, Parent.ScreenToClient(FView.ClientToScreen(Point(x, y))));
end;

procedure TOverlayPanel.CloseClick(Sender: TObject);
begin
  HidePanel;
end;

procedure TOverlayPanel.CloseEnter(Sender: TObject);
begin
  FClose.Font.Color := OVERLAY_MARK;
end;

procedure TOverlayPanel.CloseLeave(Sender: TObject);
begin
  FClose.Font.Color := OVERLAY_DIM;
end;

// La rueda sobre el panel no debe mover la camara.
procedure TOverlayPanel.SwallowWheel(Sender: TObject; Shift: TShiftState; WheelDelta: integer; MousePos: TPoint; var Handled: boolean);
begin
  Handled := True;
  if Assigned(OnWheel) then
    OnWheel(WheelDelta);
end;

function TOverlayPanel.GetTitle: string;
begin
  Result := FTitle.Caption;
end;

procedure TOverlayPanel.SetTitle(const value: string);
begin
  FTitle.Caption := value;
end;

{ TOverlayIcon }

constructor TOverlayIcon.Create(AOwner: TComponent; kind: TIconKind);
begin
  inherited Create(AOwner);
  FKind := kind;
  FLit  := TMotion.Create(LitStep);
end;

destructor TOverlayIcon.Destroy;
begin
  FreeAndNil(FLit);
  inherited;
end;

procedure TOverlayIcon.LitStep(Sender: TObject);
begin
  Invalidate;
end;

procedure TOverlayIcon.Place(view: TWinControl; slot: integer);
var
  corner: TPoint;
begin
  FView  := view;
  Parent := GetParentForm(view);
  Cursor := crHandPoint;
  corner := Parent.ScreenToClient(view.ClientToScreen(Point(0, 0)));
  SetBounds(corner.x + view.Width - OVERLAY_GAP - OVERLAY_ICON - slot * (OVERLAY_ICON + 6), corner.y + OVERLAY_GAP, OVERLAY_ICON, OVERLAY_ICON);
  BringToFront;
end;

function TOverlayIcon.Covers(x, y: integer): boolean;
begin
  Result := Visible and (FView <> nil) and
    PtInRect(BoundsRect, Parent.ScreenToClient(FView.ClientToScreen(Point(x, y))));
end;

// Se dibuja al cuadruple y se reduce, para que los bordes queden suaves.
procedure TOverlayIcon.Paint;
const
  K = 4;
var
  big: TBitmap;

  // Una flecha desde el centro de los ejes, con la punta en x, y.
  procedure Arrow(x, y: integer; color: TColor);
  const
    CX = 15;
    CY = 21;
  var
    len, ux, uy: double;
  begin
    color := BlendColor(color, OVERLAY_MARK, FLit.Value);
    len := Sqrt(Sqr(x - CX) + Sqr(y - CY));
    ux  := (x - CX) / len * K;
    uy  := (y - CY) / len * K;
    with big.Canvas do
    begin
      Pen.Color   := color;
      Pen.Width   := 2 * K;
      Line(CX * K, CY * K, Round(x * K - 4 * ux), Round(y * K - 4 * uy));
      Pen.Width   := 1;
      Brush.Color := color;
      Polygon([Point(x * K, y * K),
        Point(Round(x * K - 6 * ux - 3.5 * uy), Round(y * K - 6 * uy + 3.5 * ux)),
        Point(Round(x * K - 6 * ux + 3.5 * uy), Round(y * K - 6 * uy - 3.5 * ux))]);
    end;
  end;

  procedure DrawCamera;
  begin
    with big.Canvas do
    begin
      Pen.Width   := 1;
      Brush.Color := BlendColor(OVERLAY_TEXT, OVERLAY_MARK, FLit.Value);
      Pen.Color := Brush.Color;
      // de cine: los dos rollos, el cuerpo y el objetivo a la derecha
      Ellipse(6 * K, 7 * K, 15 * K, 16 * K);
      Ellipse(15 * K, 6 * K, 25 * K, 16 * K);
      RoundRect(7 * K, 17 * K, 24 * K, 28 * K, 4 * K, 4 * K);
      Polygon([Point(25 * K, 22 * K), Point(31 * K, 18 * K), Point(31 * K, 27 * K), Point(25 * K, 23 * K)]);
      Brush.Color := OVERLAY_BACK;
      Pen.Color   := OVERLAY_BACK;
      Ellipse(9 * K, 10 * K, 12 * K, 13 * K);
      Ellipse(18 * K, 9 * K, 22 * K, 13 * K);
    end;
  end;

  procedure DrawCar;
  begin
    with big.Canvas do
    begin
      Pen.Width   := 1;
      Brush.Color := BlendColor(OVERLAY_TEXT, OVERLAY_MARK, FLit.Value);
      Pen.Color := Brush.Color;
      Polygon([Point(10 * K, 17 * K), Point(13 * K, 10 * K), Point(22 * K, 10 * K), Point(26 * K, 17 * K)]); // techo
      RoundRect(5 * K, 16 * K, 31 * K, 24 * K, 4 * K, 4 * K);  // carroceria
      Pen.Color := OVERLAY_BACK;     // ruedas, separadas por un borde
      Pen.Width := 2 * K;
      Ellipse(8 * K, 19 * K, 16 * K, 27 * K);
      Ellipse(20 * K, 19 * K, 28 * K, 27 * K);
      Pen.Width   := 1;              // ventanas
      Brush.Color := OVERLAY_BACK;
      Polygon([Point(13 * K, 16 * K), Point(15 * K, 12 * K), Point(17 * K, 12 * K), Point(17 * K, 16 * K)]);
      Polygon([Point(19 * K, 16 * K), Point(19 * K, 12 * K), Point(21 * K, 12 * K), Point(23 * K, 16 * K)]);
    end;
  end;

  // En diagonal: el mango arriba a la derecha y las cerdas, en punta, abajo a la izquierda.
  // Un camino en curva con sus puntos.
  procedure DrawPath;

    procedure Dot(x, y: integer);
    begin
      big.Canvas.Ellipse((x - 4) * K, (y - 4) * K, (x + 4) * K, (y + 4) * K);
    end;

  begin
    with big.Canvas do
    begin
      Pen.Color   := BlendColor(OVERLAY_TEXT, OVERLAY_MARK, FLit.Value);
      Pen.Width   := 2 * K;
      Brush.Style := bsClear;
      PolyBezier([Point(8 * K, 28 * K), Point(10 * K, 12 * K), Point(25 * K, 25 * K), Point(28 * K, 8 * K)]);
      Brush.Style := bsSolid;
      Brush.Color := Pen.Color;
      Pen.Width   := 1;
      Dot(8, 28);
      Dot(18, 18);
      Dot(28, 8);
    end;
  end;

  procedure DrawBrush;
  begin
    with big.Canvas do
    begin
      Brush.Color := BlendColor(OVERLAY_TEXT, OVERLAY_MARK, FLit.Value);
      Pen.Color := Brush.Color;
      Pen.Width := 1;
      Polygon([Point(16 * K, 17 * K), Point(27 * K, 6 * K), Point(30 * K, 6 * K), Point(30 * K, 9 * K), Point(19 * K, 20 * K)]);
      PolyBezier([Point(14 * K, 18 * K), Point(8 * K, 18 * K), Point(11 * K, 25 * K), Point(5 * K, 28 * K),
        Point(11 * K, 32 * K), Point(19 * K, 29 * K), Point(18 * K, 22 * K), Point(17 * K, 20 * K), Point(16 * K, 19 * K), Point(14 * K, 18 * K)], True, True);
    end;
  end;

  // Un ojo tachado; debajo va el numero.
  procedure DrawHidden;
  begin
    with big.Canvas do
    begin
      Brush.Color := OVERLAY_BACK;
      Pen.Color   := BlendColor(OVERLAY_TEXT, OVERLAY_MARK, FLit.Value);
      Pen.Width := 2 * K;
      PolyBezier([Point(7 * K, 13 * K), Point(12 * K, 5 * K), Point(24 * K, 5 * K), Point(29 * K, 13 * K),
        Point(24 * K, 21 * K), Point(12 * K, 21 * K), Point(7 * K, 13 * K)]);
      Brush.Color := Pen.Color;
      Ellipse(15 * K, 10 * K, 21 * K, 16 * K);
      Pen.Color := OVERLAY_BACK;   // el borde que separa la raya del ojo
      Pen.Width := 6 * K;
      Line(10 * K, 21 * K, 26 * K, 5 * K);
      Pen.Color := Brush.Color;
      Pen.Width := 2 * K;
      Line(10 * K, 21 * K, 26 * K, 5 * K);
    end;
  end;

var
  text: string;
begin
  FLit.Go(Ord(FActive or FHover), FADE_MS);
  big := TBitmap.Create;
  try
    big.PixelFormat := pf24bit;
    big.SetSize(Width * K, Height * K);
    with big.Canvas do
    begin
      Brush.Color := OVERLAY_BACK;
      Pen.Color   := OVERLAY_LINE;
      Pen.Width   := 2 * K - 1;
      Rectangle(0, 0, big.Width, big.Height);
    end;
    if FKind = ikCamera then
      DrawCamera
    else if FKind = ikCar then
      DrawCar
    else if FKind = ikHidden then
      DrawHidden
    else if FKind = ikBrush then
      DrawBrush
    else if FKind = ikPath then
      DrawPath
    else
    begin
      Arrow(15, 6, $00FF9040);    // Z, X e Y con los colores de los ejes
      Arrow(30, 21, $004040F0);
      Arrow(6, 30, $0040D040);
    end;
    SetStretchBltMode(Canvas.Handle, HALFTONE);
    StretchBlt(Canvas.Handle, 0, 0, Width, Height, big.Canvas.Handle, 0, 0, big.Width, big.Height, SRCCOPY);
    if FCount > 0 then
    begin
      text := IntToStr(FCount);
      Canvas.Font.Name   := OVERLAY_FONT;
      Canvas.Font.Height := -10;
      Canvas.Font.Color  := OVERLAY_TEXT;
      Canvas.Brush.Style := bsClear;
      Canvas.TextOut((Width - Canvas.TextWidth(text)) div 2, Height - Canvas.TextHeight(text) - 1, text);
      Canvas.Brush.Style := bsSolid;
    end;
  finally
    big.Free;
  end;
end;

procedure TOverlayIcon.SetCount(value: integer);
begin
  if value = FCount then
    exit;
  FCount := value;
  Invalidate;
end;

procedure TOverlayIcon.SetActive(value: boolean);
begin
  FActive := value;
  Invalidate;
end;

procedure TOverlayIcon.MouseEnter;
begin
  inherited;
  FHover := True;
  Invalidate;
end;

// Dos clics seguidos cuentan como dos.
procedure TOverlayIcon.DblClick;
begin
  Click;
end;

procedure TOverlayIcon.MouseLeave;
begin
  inherited;
  FHover := False;
  Invalidate;
end;

{ TOverlayText }

constructor TOverlayText.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FNameColor := OVERLAY_DIM;
end;

procedure TOverlayText.Show_(const name_, text: string);
begin
  if (FText = text) and (FName = name_ + '  ') then
    exit;
  FName := name_ + '  ';
  FText := text;
  Invalidate;
end;

procedure TOverlayText.Paint;
begin
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.Pen.Color   := OVERLAY_LINE;
  Canvas.Pen.Width   := 2;
  Canvas.Rectangle(1, 1, Width, Height);
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := FNameColor;
  Canvas.TextOut(10, (Height - Canvas.TextHeight(FText)) div 2, FName);
  Canvas.Font.Color := OVERLAY_TEXT;
  Canvas.TextOut(10 + Canvas.TextWidth(FName), (Height - Canvas.TextHeight(FText)) div 2, FText);
end;

initialization
  AfterStep := MoveSliding;
end.
