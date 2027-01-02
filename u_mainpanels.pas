{ Piezas de la ventana principal que no son del mapa:

    Twnd_menu     panel con una lista de acciones (AddItem / AddLine).
    TMenuSections las ventanas que abre una opcion del menu, una por seccion.
    Twnd_main     el del boton "Menu", el menu de pausa: ver Dock y ShowSub.
    Twnd_log      lista de lo cargado, y mensajes de la carga.
    TLoadingCard  progreso mientras se carga el juego. }
unit u_mainpanels;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Types, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType, u_overlay, u_theme, u_motion, u_hotkeys;

type
  TMenuCondition = function: boolean of object;

  TMenuEntry = record
    button: TDarkButton;
    hk: THotkey;             // la que hace lo mismo, o hkNone
    action: TNotifyEvent;
    usable: TMenuCondition;
  end;

  Twnd_menu = class(TOverlayPanel)
  protected
    FItems: array of TMenuEntry;
    FWidth, FHeight, FMarked: integer;                  // FMarked: la elegida con las flechas
    procedure ItemClick(Sender: TObject);
    procedure Mark(step: integer);
    function CanUse(i: integer): boolean;
    function IsOpen(i: integer): boolean; virtual;      // si lo que abre esa opcion se ve
  public
    constructor Create(AOwner: TComponent); override;
    // usable: si se puede usar ahora; nil, siempre.
    function AddItem(const text: string; hk: THotkey; action: TNotifyEvent; usable: TMenuCondition): TDarkButton;
    procedure AddLine;
    procedure Sync; virtual;                            // resalta lo abierto y apaga lo que no se puede usar
    function KeyPress_(key: word): boolean; override;   // flechas y Enter
  end;

  TDockRow = array of record
    panel: TOverlayPanel;
    w, h: integer;
  end;

  { Para que una opcion del menu abra varias ventanas a la vez: se crean en el constructor y se
    apuntan con AddSection. Todas del mismo ancho. Se cierran con el menu, o al volver a pulsar
    su opcion. }
  TMenuSections = class(TComponent)
  protected
    FRow: TDockRow;
    procedure AddSection(panel: TOverlayPanel; w, h: integer);
  public
    procedure Opening; virtual;    // antes de verse
    procedure Closed; virtual;
    property Row: TDockRow read FRow;
  end;

  { El menu de pausa, arriba a la izquierda. Cada opcion abre a su derecha una ventana o varias
    (Base); las que no caben en la fila pasan debajo de las primeras, y si tampoco caben, la
    rueda las desplaza. Lo que se abra desde ellas (Dock) va despues. Una raya amarilla va
    hasta la opcion abierta. Al cerrar el menu se
    recuerda lo abierto, y sale igual al volver; tambien al pasar de una opcion a otra. }
  Twnd_main = class(Twnd_menu)
  private
    FSub, FLast: integer;               // la opcion abierta, y la que lo estaba al cerrar; o -1
    FRow: TDockRow;                     // sus ventanas, y detras lo que se ha abierto desde ellas
    FBase: integer;                     // cuantas son las suyas
    FKept: array[0..2] of TDockRow;     // lo que habia abierto desde cada opcion
    FScroll, FBottom: integer;          // lo desplazado, y lo mas que se puede
    FScrolling: TMotion;
    FMark: TPanel;                      // la raya
    FMarkAt: TMotion;
    FBack: TDarkButton;
    FAtStart: boolean;                  // ver OpenAtStart
    procedure BackClick(Sender: TObject);
    procedure ScrollStep(Sender: TObject);
    procedure MarkStep(Sender: TObject);
    procedure PlaceMark;
    function TopEdge: integer;
    procedure ShowAlone;
    procedure CloseSub;
    procedure PanelHidden(Sender: TObject);
    procedure Take(panel: TOverlayPanel; w, h: integer);
    function Find(panel: TObject): integer;
    function Sections(i: integer): TMenuSections;
    function ArrangeBase(view: TWinControl; x: integer): integer;
  protected
    function IsOpen(i: integer): boolean; override;
  public
    RightEdge, BottomEdge: integer;     // hasta donde llegan las ventanas, en la vista
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Open;
    procedure OpenAtStart;              // solo "Editor Options", desde el panel de inicio, y un boton para volver
    procedure ShowSub(i: integer);      // abre esa opcion, y el menu si no lo esta; o la cierra
    procedure HidePanel; override;
    procedure Back;                     // Esc: cancela lo que se este preguntando, o cierra el menu
    // Pone el panel despues de los demas. h = 0: hasta abajo. False si el menu esta cerrado.
    function Dock(panel: TOverlayPanel; w, h: integer): boolean;
    procedure Arrange;                  // al cambiar el tamano de la vista
    procedure Scroll(delta: integer);   // la rueda
    function KeyPress_(key: word): boolean; override;
    procedure Sync; override;
  end;

  Twnd_log = class(TOverlayPanel)
  public
    Memo: TMemo;
    constructor Create(AOwner: TComponent); override;
    procedure Open;
  end;

  TLoadingCard = class(TCustomControl)
  private
    FMax, FPosition: integer;
    FHead, FDetail: string;
    procedure SetMax(value: integer);
    procedure SetPosition(value: integer);
    procedure SetDetail(const value: string);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowOver(view: TWinControl);     // en el centro
    property Head: string read FHead write FHead;
    property Max: integer read FMax write SetMax;
    property Position: integer read FPosition write SetPosition;
    property Detail: string read FDetail write SetDetail;
  end;

var
  wnd_main:  Twnd_main;
  wnd_menu:  Twnd_menu;
  wnd_log:   Twnd_log;

implementation

uses
  u_edit, u_gllabel, u_options, u_controls, u_showcode, u_export, u_mapinfo, u_mapwindows;

{ Twnd_menu }

const
  MENU_WIDTH = 330;
  ITEM_H     = 36;
  ITEM_FONT  = -16;
  EDGE       = 2;

constructor Twnd_menu.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Title   := Tr('Map Options');
  FWidth  := MENU_WIDTH;
  FHeight := 46;       // debajo del titulo
  FMarked := -1;
  BigTitle;
  TabStop := True;     // recibe las flechas mientras esta abierto
end;

function Twnd_menu.AddItem(const text: string; hk: THotkey; action: TNotifyEvent; usable: TMenuCondition): TDarkButton;
var
  n: integer;
begin
  n := Length(FItems);
  SetLength(FItems, n + 1);
  FItems[n].hk     := hk;
  FItems[n].action := action;
  FItems[n].usable := usable;
  FItems[n].button := TDarkButton.Make(Self, text, EDGE, FHeight, FWidth - 2 * EDGE, ITEM_H, ItemClick);
  with FItems[n].button do
  begin
    Flat    := True;
    TabStop := False;
    Tag     := n;
    Font.Height := ITEM_FONT;
    Detail  := ' ';      // el texto va a la izquierda
  end;
  Result := FItems[n].button;
  Inc(FHeight, ITEM_H);
end;

procedure Twnd_menu.AddLine;
var
  line: TPanel;
begin
  line := TPanel.Create(Self);
  line.Parent     := Self;
  line.BevelOuter := bvNone;
  line.Color      := OVERLAY_LINE;
  line.SetBounds(EDGE + 8, FHeight + 6, FWidth - 2 * EDGE - 16, 1);
  Inc(FHeight, 13);
end;

function Twnd_menu.CanUse(i: integer): boolean;
begin
  Result := (Assigned(FItems[i].usable) = False) or FItems[i].usable();
end;

function Twnd_menu.IsOpen(i: integer): boolean;
begin
  Result := False;
end;

procedure Twnd_menu.Sync;
var
  i: integer;
  detail_: string;
begin
  for i := 0 to High(FItems) do
    with FItems[i] do
    begin
      button.Enabled := CanUse(i);
      button.Active  := IsOpen(i) or ((i = FMarked) and Self.HasFocus);
      detail_ := HotkeyText(hk);
      if detail_ = '' then
        detail_ := ' ';
      if button.Detail <> detail_ then
      begin
        button.Detail := detail_;
        button.Invalidate;
      end;
    end;
end;

// El menu sigue abierto: lo cierra la accion, si ha cambiado de mapa (TGtaEditor.leavemenu).
procedure Twnd_menu.ItemClick(Sender: TObject);
var
  i: integer;
begin
  i := TDarkButton(Sender).Tag;
  FMarked := -1;
  if CanUse(i) and (IsOpen(i) = False) then     // su ventana ya esta abierta
    FItems[i].action(Sender);
end;

// Pasa a la opcion siguiente (1) o anterior (-1) que se pueda usar.
procedure Twnd_menu.Mark(step: integer);
var
  i, n: integer;
begin
  n := FMarked;
  if (n = -1) and (step = -1) then
    n := 0;
  for i := 0 to High(FItems) do
  begin
    n := (n + step + Length(FItems)) mod Length(FItems);
    if CanUse(n) then
      break;
  end;
  FMarked := n;
  Sync;
end;

function Twnd_menu.KeyPress_(key: word): boolean;
var
  n: integer;
begin
  Result := True;
  case key of
    VK_DOWN: Mark(1);
    VK_UP:   Mark(-1);
    VK_LEFT: wnd_main.SetFocus;
    VK_RETURN:
      if FMarked >= 0 then
      begin
        n := FMarked;
        FItems[n].button.Click;
        FMarked := n;
      end;
    else
      Result := False;
  end;
end;

{ TMenuSections }

procedure TMenuSections.AddSection(panel: TOverlayPanel; w, h: integer);
var
  n: integer;
begin
  n := Length(FRow);
  SetLength(FRow, n + 1);
  FRow[n].panel := panel;
  FRow[n].w     := w;
  FRow[n].h     := h;
end;

procedure TMenuSections.Opening;
begin
end;

procedure TMenuSections.Closed;
begin
end;

{ Twnd_main }

const
  MAIN_WIDTH = 250;
  SPACE      = 6;                                 // entre una ventana y la siguiente

constructor Twnd_main.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Title   := Tr('Menu');
  FWidth  := MAIN_WIDTH;
  FSub    := -1;
  FLast   := -1;
  OnWheel := Scroll;
  NoCloseButton;       // solo Esc o el boton Menu
  FBack := TDarkButton.Make(Self, Tr('Back'), EDGE + 8, FHeight, MAIN_WIDTH - 2 * EDGE - 16, ITEM_H, BackClick);
  FBack.TabStop := False;
  FBack.Font.Height := ITEM_FONT;
  FBack.Visible := False;
  FScrolling := TMotion.Create(ScrollStep);
  FMarkAt    := TMotion.Create(MarkStep);
  FMark := TPanel.Create(Self);
  FMark.Parent     := Self;
  FMark.BevelOuter := bvNone;
  FMark.Color      := OVERLAY_MARK;
  FMark.Visible    := False;
  FMark.SetBounds(EDGE, 0, 3, ITEM_H);
end;

destructor Twnd_main.Destroy;
begin
  FreeAndNil(FScrolling);
  FreeAndNil(FMarkAt);
  inherited;
end;

procedure Twnd_main.MarkStep(Sender: TObject);
begin
  FMark.Top := Round(FMarkAt.Value);
end;

// Lleva la raya a la opcion abierta, si hay.
procedure Twnd_main.PlaceMark;
begin
  if (FSub < 0) or FAtStart then
  begin
    FMark.Visible := False;
    exit;
  end;
  if FMark.Visible then
    FMarkAt.Go(FItems[FSub].button.Top)
  else
  begin
    FMarkAt.Jump(FItems[FSub].button.Top);
    MarkStep(nil);
    FMark.Visible := True;
    FMark.BringToFront;
  end;
end;

// Hasta donde llegan por arriba las ventanas: debajo del boton Menu, si esta.
function Twnd_main.TopEdge: integer;
begin
  Result := OVERLAY_GAP;
  if FAtStart = False then
    Result := OVERLAY_GAP + MENU_H + SPACE;
end;

procedure Twnd_main.BackClick(Sender: TObject);
begin
  HidePanel;
end;

procedure Twnd_main.OpenAtStart;
var
  i: integer;
begin
  FAtStart := True;
  Title    := Tr('Editor Options');
  for i := 0 to High(FItems) do
    FItems[i].button.Visible := False;
  FBack.Visible := True;
  ShowSub(1);
end;

function Twnd_main.IsOpen(i: integer): boolean;
begin
  Result := i = FSub;
end;

// "Map Options" (0) es una sola ventana.
function Twnd_main.Sections(i: integer): TMenuSections;
begin
  Result := nil;
  if i = 1 then
  begin
    if wnd_options = nil then
      wnd_options := Twnd_options.Create(GtaEditor);
    Result := wnd_options;
  end
  else if i = 2 then
    Result := wnd_controls;
end;

procedure Twnd_main.ShowAlone;
begin
  FMarked := -1;
  Visible := True;
  Arrange;
  GtaEditor.btn_menu.Active := True;
  if CanFocus then
    SetFocus;
end;

procedure Twnd_main.Open;
begin
  ShowAlone;
  ShowSub(Max(0, FLast));     // siempre hay una abierta
end;

procedure Twnd_main.Take(panel: TOverlayPanel; w, h: integer);
var
  i: integer;
begin
  i := Find(panel);
  if i < 0 then
  begin
    i := Length(FRow);
    SetLength(FRow, i + 1);
  end;
  FRow[i].panel  := panel;
  FRow[i].w      := w;
  FRow[i].h      := h;
  panel.OnHidden := PanelHidden;
  panel.OnWheel  := Scroll;
end;

procedure Twnd_main.ShowSub(i: integer);
var
  kept: TDockRow;
  k: integer;
  again: boolean;
begin
  if Visible = False then
    ShowAlone;
  again := i = FSub;
  CloseSub;
  FScrolling.Jump(0);
  if CanFocus then
    SetFocus;
  if again then
  begin
    PlaceMark;
    Arrange;
    exit;
  end;

  FSub    := i;
  FScroll := 0;
  if Sections(i) = nil then
    Take(wnd_menu, wnd_menu.FWidth, wnd_menu.FHeight + 8)
  else
  begin
    Sections(i).Opening;
    for k := 0 to High(Sections(i).Row) do
      with Sections(i).Row[k] do
        Take(panel, w, h);
  end;
  FBase := Length(FRow);
  PlaceMark;
  Arrange;
  if i = 0 then
  begin
    wnd_menu.FMarked := -1;
    if wnd_menu.CanFocus then
      wnd_menu.SetFocus;
  end;

  kept     := FKept[i];
  FKept[i] := nil;
  for k := 0 to High(kept) do
  begin
    if kept[k].panel = wnd_showcode then
      if GtaEditor.hasopenmap then
        GtaEditor.gencode     // pudo cambiar el mapa
      else
        continue;
    Dock(kept[k].panel, kept[k].w, kept[k].h);
  end;
end;

// Cierra la opcion abierta y recuerda lo que se habia abierto desde ella.
procedure Twnd_main.CloseSub;
var
  row: TDockRow;
  sub, i: integer;
begin
  if FSub < 0 then
    exit;
  row  := FRow;
  FRow := nil;     // PanelHidden ya no los busca
  sub  := FSub;
  FSub := -1;
  FKept[sub] := nil;
  for i := FBase to High(row) do
    if (row[i].panel <> wnd_export) and (row[i].panel <> wnd_mapinfo) then   // esas son preguntas
      FKept[sub] := FKept[sub] + [row[i]];
  for i := 0 to High(row) do
    row[i].panel.HidePanel;
  if Sections(sub) <> nil then
    Sections(sub).Closed;
end;

procedure Twnd_main.HidePanel;
var
  i: integer;
begin
  if Visible = False then
    exit;
  FLast := FSub;
  CloseSub;
  FMark.Visible := False;
  GtaEditor.btn_menu.Active := False;
  inherited;
  if FAtStart = False then
    exit;
  FAtStart := False;
  FLast    := -1;
  Title    := Tr('Menu');
  FBack.Visible := False;
  for i := 0 to High(FItems) do
    FItems[i].button.Visible := True;
  GtaEditor.startoptionsdone;
end;

procedure Twnd_main.Back;
begin
  if (wnd_export <> nil) and wnd_export.Visible then
    wnd_export.HidePanel
  else if (wnd_mapinfo <> nil) and wnd_mapinfo.Visible then
    wnd_mapinfo.HidePanel
  else
    HidePanel;
end;

function Twnd_main.Find(panel: TObject): integer;
begin
  Result := High(FRow);
  while (Result >= 0) and (FRow[Result].panel <> panel) do
    Dec(Result);
end;

function Twnd_main.Dock(panel: TOverlayPanel; w, h: integer): boolean;
var
  i: integer;
begin
  Result := Visible;
  if Result = False then
    exit;
  if (FSub <> 0) and (panel <> wnd_log) then
    ShowSub(0);    // lo demas es de "Map Options"; llega aqui con su tecla
  for i := High(FRow) downto FBase do    // una a la vez
    if FRow[i].panel <> panel then
      FRow[i].panel.HidePanel;
  Take(panel, w, h);
  Arrange;
end;

procedure Twnd_main.PanelHidden(Sender: TObject);
var
  i: integer;
begin
  i := Find(Sender);
  if i < 0 then
    exit;
  if i < FBase then
    CloseSub     // "Map Options"; las secciones no tienen boton de cerrar
  else
    Delete(FRow, i, 1);
  Arrange;
  if (FSub = 0) and wnd_menu.CanFocus then
    wnd_menu.SetFocus
  else if CanFocus then
    SetFocus;
end;

{ Coloca las ventanas de la opcion abierta desde x, en columnas: la que no cabe en la fila va
  debajo de la primera, la siguiente debajo de la segunda... Si asi no caben a lo alto, cada una
  va a la columna mas corta. Devuelve donde acaban por la derecha. }
function Twnd_main.ArrangeBase(view: TWinControl; x: integer): integer;
var
  places: array of TPoint;
  bottoms: array of integer;
  columns, i: integer;

  function Pack(shortest: boolean): integer;
  var
    i, k, c: integer;
  begin
    for c := 0 to columns - 1 do
      bottoms[c] := TopEdge;
    for i := 0 to FBase - 1 do
    begin
      c := i mod columns;
      if shortest then
        for k := 0 to columns - 1 do
          if bottoms[k] < bottoms[c] then
            c := k;
      places[i] := Point(x + c * (FRow[i].w + SPACE), bottoms[c]);
      Inc(bottoms[c], FRow[i].h + SPACE);
    end;
    Result := MaxIntValue(bottoms) - SPACE;
  end;

begin
  columns := EnsureRange((view.Width - OVERLAY_GAP - x + SPACE) div (FRow[0].w + SPACE), 1, FBase);
  SetLength(places, FBase);
  SetLength(bottoms, columns);
  BottomEdge := Pack(False);
  if BottomEdge > view.Height - OVERLAY_GAP then
    BottomEdge := Pack(True);
  FBottom := Max(0, BottomEdge - (view.Height - OVERLAY_GAP));
  FScroll := EnsureRange(FScroll, 0, FBottom);
  for i := 0 to FBase - 1 do
    FRow[i].panel.ShowAt(view, places[i].x, places[i].y - FScroll, FRow[i].w, FRow[i].h);
  Dec(BottomEdge, FScroll);
  Result := x + columns * (FRow[0].w + SPACE) - SPACE;
end;

procedure Twnd_main.Arrange;
var
  view: TWinControl;
  i, w, h, top_: integer;
begin
  if Visible = False then
    exit;
  view := GtaEditor.GlPanel;
  top_ := TopEdge;
  h    := FHeight + 8;
  if FAtStart then
    h := FBack.Top + FBack.Height + 10;
  ShowAt(view, OVERLAY_GAP, top_, MAIN_WIDTH, h);
  RightEdge  := OVERLAY_GAP + MAIN_WIDTH;
  BottomEdge := TOP_ + Height;
  if FSub >= 0 then
  begin
    RightEdge := ArrangeBase(view, RightEdge + SPACE);
    // si no cabe al lado, encima antes que cortada
    for i := FBase to High(FRow) do
    begin
      w := Min(FRow[i].w, view.Width - 2 * OVERLAY_GAP);
      h := view.Height - TOP_ - OVERLAY_GAP;
      if FRow[i].h > 0 then
        h := Min(h, FRow[i].h);
      RightEdge  := Min(RightEdge + SPACE + w, view.Width - OVERLAY_GAP);
      BottomEdge := Max(BottomEdge, TOP_ + h);
      FRow[i].panel.ShowAt(view, RightEdge - w, TOP_, w, h);
    end;
  end;
  Sync;
end;

procedure Twnd_main.Scroll(delta: integer);
begin
  if FScrolling.Moving = False then
    FScrolling.Jump(FScroll);
  FScrolling.Go(EnsureRange(FScrolling.Target - delta / 2, 0, FBottom));     // un paso de la rueda son 120
end;

procedure Twnd_main.ScrollStep(Sender: TObject);
begin
  if FScroll = Round(FScrolling.Value) then
    exit;
  FScroll := Round(FScrolling.Value);
  Arrange;
end;

procedure Twnd_main.Sync;
begin
  if Visible = False then
    exit;
  inherited;
  if wnd_menu.Visible then
    wnd_menu.Sync;
end;

function Twnd_main.KeyPress_(key: word): boolean;
begin
  Result := True;
  if FAtStart then
  begin
    Result := key = VK_RETURN;
    if Result then
      HidePanel;
  end
  else if key <> VK_LEFT then
    Result := inherited KeyPress_(key);
end;

{ Twnd_log }

constructor Twnd_log.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Title  := Tr('Streamed');
  Memo := TMemo.Create(Self);
  Memo.Parent     := Self;
  Memo.Align      := alClient;
  Memo.ReadOnly   := True;
  Memo.WordWrap   := False;
  Memo.ScrollBars := ssAutoBoth;
  StyleField(Memo);
end;

procedure Twnd_log.Open;
begin
  if wnd_main.Dock(Self, 560, 0) = False then
    ShowOver(GtaEditor.GlPanel, 0, 560);
end;

{ TLoadingCard }

const
  CARD_W = 460;
  CARD_H = 92;

constructor TLoadingCard.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Visible        := False;
  DoubleBuffered := True;
  FHead          := Tr('Loading San Andreas');
end;

procedure TLoadingCard.ShowOver(view: TWinControl);
var
  corner: TPoint;
begin
  Parent := GetParentForm(view);
  corner := Parent.ScreenToClient(view.ClientToScreen(Point(0, 0)));
  Anchors := [];
  SetBounds(corner.x + (view.Width - CARD_W) div 2, corner.y + (view.Height - CARD_H) div 2, CARD_W, CARD_H);
  Visible := True;
  BringToFront;
end;

procedure TLoadingCard.Paint;
const
  PAD = 18;
var
  w: integer;
  text: string;
begin
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.Pen.Color   := OVERLAY_LINE;
  Canvas.Rectangle(0, 0, Width, Height);
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := OVERLAY_TEXT;
  Canvas.Font.Style := [fsBold];
  Canvas.TextOut(PAD, 14, FHead);
  Canvas.Font.Style := [];
  Canvas.Font.Color := OVERLAY_DIM;

  text := FDetail;
  if Canvas.TextWidth(text) > Width - 2 * PAD then
  begin
    while (text <> '') and (Canvas.TextWidth(text + '...') > Width - 2 * PAD) do
      SetLength(text, Length(text) - 1);
    text := text + '...';
  end;
  Canvas.TextOut(PAD, 62, text);

  w := Width - 2 * PAD;
  Canvas.Brush.Color := OVERLAY_FIELD;
  Canvas.FillRect(PAD, 42, PAD + w, 48);
  Canvas.Brush.Color := OVERLAY_MARK;
  if FMax > 0 then
    Canvas.FillRect(PAD, 42, PAD + Round(w * EnsureRange(FPosition / FMax, 0, 1)), 48);
end;

procedure TLoadingCard.SetMax(value: integer);
begin
  FMax := value;
  Invalidate;
end;

procedure TLoadingCard.SetPosition(value: integer);
begin
  FPosition := value;
  Invalidate;
end;

procedure TLoadingCard.SetDetail(const value: string);
begin
  FDetail := value;
  Invalidate;
end;

end.
