{ Modo tutorial ("Editor Options" > "Tutorial"). Hace dos cosas, con los textos de u_tutorialtext:

    - una tarjeta (Twnd_tutorial) explica lo que hay abierto o seleccionado, y cambia con ello. Se
      pone donde no tape nada. "Got it" quita la de ese tema hasta que se pida verlas otra vez;
    - al dejar el raton en un control se lee para que sirve: son Hint normales, que se ponen y se
      quitan (Dress) sin tocar los que ya tenian el suyo.

  TGtaEditor.showupdate llama a Tutorial.Sync en cada imagen. Para que un panel nuevo tenga su
  tarjeta: un valor en TTopic, sus paginas en PAGES y cuando sale, en TTutorial.TopicNow.

  La primera vez que se usa el editor esta puesto; a quien ya lo usaba no le aparece. }
unit u_tutorial;

{$mode delphi}

interface

uses
  u_lang, Windows, Classes, SysUtils, Math, Types, Graphics, Controls, Forms, StdCtrls, ExtCtrls, u_overlay, u_tutorialtext;

type
  Twnd_tutorial = class(TOverlayPanel)
  private
    FBox: TPaintBox;
    FOff, FBack, FNext, FDone: TLabel;
    FCount: TLabel;
    FPage: integer;                 // en PAGES
    FBoxH: integer;
    FTaken: array of TRect;         // donde no puede ponerse, en la vista
    FCrowd: integer;                // cuantos hay en FTaken
    FStill: QWord;                  // desde cuando no se mueve nada; 0 si ya tiene su sitio
    FTexts: string;                 // el de la pagina, ya con las teclas
    procedure ShowPage(page: integer);
    procedure Open(topic: TTopic);
    function RowsHeight(const text: string): integer;
    function DrawRows(canvas_: TCanvas; const text: string; paint_: boolean): integer;
    procedure PaintBox(Sender: TObject);
    procedure OffClick(Sender: TObject);
    procedure StepClick(Sender: TObject);
    procedure DoneClick(Sender: TObject);
    procedure LookAround;
    function Overlap(const place: TRect): int64;
    procedure FindPlace;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Follow;               // en cada imagen: se pone donde quepa
  end;

  TTutorial = class
  private
    FActive: boolean;
    FTopic: TTopic;                 // el de la tarjeta
    FSeen: set of TTopic;           // con "Got it"
    FPages: array[TTopic] of integer;   // por donde iba cada uno
    FDressed: QWord;                // cuando se repasaron los Hint
    FTips: TStringList;             // los de TIPS partidos en lineas y ordenados, para reconocerlos
    FLines: array of string;        // los mismos, en el orden de TIPS
    FAreas, FNames: array of string;   // area y name de TIPS, en el idioma elegido
    FPause: integer;                // lo que duraban las ayudas
    procedure SetActive(value: boolean);
    procedure Save;
    function TopicNow: TTopic;
    function FindTip(const area, name: string): integer;
    function TipFor(control: TControl; const area: string): integer;
    procedure DressOne(control: TControl; const area: string);
    procedure Dress(where: TWinControl; const area: string);
    procedure DressAll;
  public
    OnChange: TNotifyEvent;         // se ha puesto o quitado
    constructor Create;
    destructor Destroy; override;
    procedure Load;                 // al abrirse el editor
    procedure Sync;                 // en cada imagen
    procedure ShowAgain;            // olvida los "Got it"
    property Active: boolean read FActive write SetActive;
  end;

var
  Tutorial: TTutorial;
  wnd_tutorial: Twnd_tutorial;

// Un texto con sus %tecla%.
function WithKeys(const text: string): string;

implementation

uses
  TypInfo, Registry, Trackbar_32, u_edit, u_theme, u_hotkeys, u_gllabel, u_intro, u_rawpos, u_prefabs, u_mainpanels,
  u_mapwindows, u_options, u_controls, u_export, u_mapinfo, u_showcode, u_objfinder, u_texfinder, u_materials, u_brushpanel, u_brushobject,
  u_pathpanel, u_pathface, u_camerapanel, u_axespanel, u_worldmap, u_grouppanel, u_ingroups, u_objectpanel, u_carcolors, u_infopanel;

const
  CARD_W   = 430;
  INNER    = CARD_W - 16;
  KEY_MAX  = 128;            // ancho de lo que va a la izquierda
  KEY_GAP  = 12;
  ROW_GAP  = 6;
  HEAD_H   = 40;
  FOOT_H   = 32;
  TIP_LINE = 60;             // letras por linea en las ayudas
  DRESS_MS = 400;
  STILL_MS = 100;
  TIP_MS   = 12000;          // lo que dura una ayuda sin mover el raton

type
  TAnyControl = class(TControl);   // para leer Caption y ShowHint de cualquiera

function WithKeys(const text: string): string;
var
  a, b: integer;
  key: string;
begin
  Result := text;
  repeat
    a := Pos('%', Result);
    b := Pos('%', Result, a + 1);
    if (a = 0) or (b = 0) then
      exit;
    key := HotkeyText(HotkeyById(Copy(Result, a + 1, b - a - 1)));
    if key = '' then
      key := Tr('(no key)');
    Result := Copy(Result, 1, a - 1) + key + Copy(Result, b + 1, MaxInt);
  until False;
end;

{ ---- La tarjeta ---- }

constructor Twnd_tutorial.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Attach;               // Esc no es para ella
  BigTitle;
  FBox := TPaintBox.Create(Self);
  FBox.Parent  := Self;
  FBox.OnPaint := PaintBox;
  FOff  := MakeButton(Self, Tr('Turn off'), OffClick);
  FBack := MakeButton(Self, Tr('Back'), StepClick);
  FNext := MakeButton(Self, Tr('Next'), StepClick);
  FDone := MakeButton(Self, Tr('Got it'), DoneClick);
  FNext.Tag := 1;
  FBack.Tag := -1;
  FCount := TLabel.Create(Self);
  FCount.Parent     := Self;
  FCount.AutoSize   := False;
  FCount.Alignment  := taCenter;
  FCount.Font.Color := OVERLAY_DIM;
end;

// Las filas de la pagina: la tecla o el nombre en amarillo y, a su lado, la explicacion. Da su alto.
function Twnd_tutorial.DrawRows(canvas_: TCanvas; const text: string; paint_: boolean): integer;
var
  rows: TStringList;
  i, gap, keyw, x, y, high_: integer;

  // El alto que ocupa s entre esas dos columnas.
  function Put_(const s: string; left_, right_: integer; color: TColor): integer;
  var
    r: TRect;
    wide: unicodestring;
  begin
    wide := UTF8Decode(s);
    canvas_.Font.Color := color;
    r := Rect(left_, y, right_, y);
    DrawTextW(canvas_.Handle, PWideChar(wide), Length(wide), r, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Put_ := r.Bottom - r.Top;
    r.Right := right_;
    if paint_ then
      DrawTextW(canvas_.Handle, PWideChar(wide), Length(wide), r, DT_WORDBREAK or DT_NOPREFIX);
  end;

begin
  y := 0;
  canvas_.Font.Name   := OVERLAY_FONT;
  canvas_.Font.Height := -OVERLAY_FONT_PX - 1;
  canvas_.Brush.Style := bsClear;
  rows := TStringList.Create;
  try
    rows.Text := text;
    keyw := 0;
    for i := 0 to rows.Count - 1 do
      keyw := Max(keyw, canvas_.TextWidth(Copy(rows[i], 1, Pos('~', rows[i]) - 1)));
    keyw := Min(keyw + 2, KEY_MAX);
    for i := 0 to rows.Count - 1 do
    begin
      gap   := Pos('~', rows[i]);
      x     := 0;
      high_ := 0;
      if gap > 0 then
      begin
        high_ := Put_(Copy(rows[i], 1, gap - 1), 0, keyw, OVERLAY_MARK);
        x     := keyw + KEY_GAP;
      end;
      Inc(y, Max(high_, Put_(Copy(rows[i], gap + 1, MaxInt), x, INNER - 4, OVERLAY_TEXT)) + ROW_GAP);
    end;
  finally
    rows.Free;
  end;
  Result := y;
end;

function Twnd_tutorial.RowsHeight(const text: string): integer;
var
  sheet: TBitmap;     // el panel no tiene donde medir hasta que se ve
begin
  sheet := TBitmap.Create;
  try
    sheet.SetSize(1, 1);
    Result := DrawRows(sheet.Canvas, text, False);
  finally
    sheet.Free;
  end;
end;

procedure Twnd_tutorial.PaintBox(Sender: TObject);
begin
  DrawRows(FBox.Canvas, FTexts, True);
end;

// Con el alto de la pagina mas larga, para que los botones no se muevan al pasarlas.
procedure Twnd_tutorial.Open(topic: TTopic);
var
  i, first: integer;
begin
  HidePanel;
  first  := -1;
  FBoxH  := 0;
  for i := High(PAGES) downto 0 do
    if PAGES[i].topic = topic then
    begin
      first := i;
      FBoxH := Max(FBoxH, RowsHeight(WithKeys(Tr(PAGES[i].text))));
    end;
  if first < 0 then
    exit;
  FBox.SetBounds(8, HEAD_H, INNER, FBoxH);
  FOff.SetBounds(8, HEAD_H + FBoxH + 6, 64, 22);
  FCount.SetBounds(80, HEAD_H + FBoxH + 9, 60, 16);
  FBack.SetBounds(CARD_W - 8 - 3 * 68, HEAD_H + FBoxH + 6, 64, 22);
  FNext.SetBounds(CARD_W - 8 - 2 * 68, HEAD_H + FBoxH + 6, 64, 22);
  FDone.SetBounds(CARD_W - 8 - 66, HEAD_H + FBoxH + 6, 64, 22);
  ShowPage(first + Tutorial.FPages[topic]);
  FStill := GetTickCount64;
end;

procedure Twnd_tutorial.ShowPage(page: integer);
var
  i, first, count: integer;
begin
  FPage := page;
  first := 0;
  count := 0;
  for i := High(PAGES) downto 0 do
    if PAGES[i].topic = PAGES[page].topic then
    begin
      first := i;
      Inc(count);
    end;
  Tutorial.FPages[PAGES[page].topic] := page - first;
  Title  := Tr(PAGES[page].title);
  FTexts := WithKeys(Tr(PAGES[page].text));
  FCount.Caption := Format(Tr('%d of %d'), [page - first + 1, count]);
  FCount.Visible := count > 1;
  FBack.Visible  := page > first;
  FNext.Visible  := page < first + count - 1;
  // lo que toca pulsar, en amarillo
  MarkButton(FNext, True);
  MarkButton(FDone, FNext.Visible = False);
  FBox.Invalidate;
end;

procedure Twnd_tutorial.StepClick(Sender: TObject);
begin
  ShowPage(FPage + TLabel(Sender).Tag);
end;

procedure Twnd_tutorial.DoneClick(Sender: TObject);
begin
  Include(Tutorial.FSeen, PAGES[FPage].topic);
  Tutorial.FPages[PAGES[FPage].topic] := 0;
  Tutorial.Save;
end;

procedure Twnd_tutorial.OffClick(Sender: TObject);
begin
  Tutorial.Active := False;
  ShowToast(Tr('Tutorial off. It is in "Editor Options"'));
end;

// Apunta lo que hay sobre la vista. Si algo ha cambiado, FStill vuelve a contar.
procedure Twnd_tutorial.LookAround;
var
  n: integer;
  view: TWinControl;
  corner: TPoint;
  i: integer;
  control: TControl;
  changed: boolean;

  procedure Take(const r: TRect);
  begin
    if n > High(FTaken) then
      SetLength(FTaken, n + 16);
    if EqualRect(FTaken[n], r) = False then
    begin
      FTaken[n] := r;
      changed   := True;
    end;
    Inc(n);
  end;

begin
  n       := 0;
  changed := False;
  view    := GtaEditor.GlPanel;
  corner  := GtaEditor.ScreenToClient(view.ClientToScreen(Point(0, 0)));
  Take(Rect(view.Width, view.Height, view.Width, view.Height));   // no quita sitio: por si cambia su tamano
  Take(HintBox);
  if GtaEditor.inmenu then
    Take(Rect(view.Width div 2 - 150, view.Height - 60, view.Width div 2 + 150, view.Height));   // los avisos, ver DrawToast
  for i := 0 to GtaEditor.ControlCount - 1 do
  begin
    control := GtaEditor.Controls[i];
    if control.Visible and (control <> Self) and ((control is TOverlayPanel) or (control is TDarkButton) or
      (control is TOverlayIcon) or (control is TOverlayText)) then
      Take(Classes.Bounds(control.Left - corner.x, control.Top - corner.y, control.Width, control.Height));
  end;
  if changed or (n <> FCrowd) then
    FStill := GetTickCount64;
  FCrowd := n;
end;

function Twnd_tutorial.Overlap(const place: TRect): int64;
var
  i: integer;
  common: TRect;
begin
  Result := 0;
  for i := 1 to FCrowd - 1 do
    if IntersectRect(common, Rect(place.Left - 6, place.Top - 6, place.Right + 6, place.Bottom + 6), FTaken[i]) then
      Inc(Result, int64(common.Right - common.Left) * (common.Bottom - common.Top));
end;

// Abajo en el centro o, si ahi tapa algo, lo mas cerca que quepa. Si no cabe, donde menos tape.
// No se mueve mientras no estorbe.
procedure Twnd_tutorial.FindPlace;
const
  STEP = 16;
  AXES = 130;        // lo que ocupan los ejes a cada lado de su centro
var
  view: TWinControl;
  axes_: TRect;
  common: TRect;
  corner, best: TPoint;
  x, y, h, midx, lowy: integer;
  cost, least: int64;
begin
  view   := GtaEditor.GlPanel;
  corner := GtaEditor.ScreenToClient(view.ClientToScreen(Point(0, 0)));
  h      := HEAD_H + FBoxH + FOOT_H + 4;
  if Visible and (Left >= corner.x) and (Top >= corner.y) and (Left + Width <= corner.x + view.Width) and
    (Top + Height <= corner.y + view.Height) and
    (Overlap(Classes.Bounds(Left - corner.x, Top - corner.y, Width, Height)) = 0) then
    exit;
  midx  := Max(0, (view.Width - CARD_W) div 2);
  lowy  := Max(0, view.Height - h - OVERLAY_GAP);
  best  := Point(midx, lowy);
  least := High(int64);
  // al ponerse no los tapa; si luego se mueven, no va detras de ellos
  axes_ := Rect(0, 0, 0, 0);
  if GtaEditor.axisready and Gizmo.CenterAt(x, y) then
    axes_ := Rect(x - AXES, y - AXES, x + AXES, y + AXES);
  y := lowy;
  while y >= Min(lowy, OVERLAY_GAP) do
  begin
    x := midx mod STEP;
    while x + CARD_W <= Max(view.Width, x + CARD_W) - OVERLAY_GAP * Ord(view.Width > CARD_W + 2 * OVERLAY_GAP) do
    begin
      cost := Overlap(Classes.Bounds(x, y, CARD_W, h)) * 1000 + Abs(x - midx) + 2 * (lowy - y);
      if IntersectRect(common, axes_, Classes.Bounds(x, y, CARD_W, h)) then
        Inc(cost, 3000);
      if (cost < least) and ((x >= OVERLAY_GAP) or (x = midx)) then
      begin
        least := cost;
        best  := Point(x, y);
      end;
      Inc(x, STEP);
    end;
    Dec(y, STEP);
  end;
  ShowAt(view, best.x, best.y, CARD_W, h);
end;

procedure Twnd_tutorial.Follow;
begin
  LookAround;
  // los paneles entran deslizandose: se espera a que paren
  if (FStill = 0) or (GetTickCount64 - FStill < STILL_MS) then
    exit;
  FStill := 0;
  FindPlace;
end;

{ ---- El modo ---- }

// En lineas de TIP_LINE letras.
function Folded(const text: string): string;
var
  i, start, space: integer;
begin
  Result := text;
  start  := 1;
  space  := 0;
  for i := 1 to Length(Result) do
  begin
    if Result[i] = ' ' then
      space := i;
    if (i - start >= TIP_LINE) and (space > start) then
    begin
      Result[space] := #10;
      start := space + 1;
    end;
  end;
end;

constructor TTutorial.Create;
var
  i: integer;
begin
  inherited Create;
  FPause := Application.HintHidePause;
  FTips  := TStringList.Create;
  FTips.Sorted := True;
  FTips.Duplicates := dupIgnore;
  SetLength(FLines, Length(TIPS));
  SetLength(FAreas, Length(TIPS));
  SetLength(FNames, Length(TIPS));
  for i := 0 to High(TIPS) do
  begin
    FLines[i] := Folded(Tr(TIPS[i].text));
    FAreas[i] := Tr(TIPS[i].area);
    FNames[i] := Tr(TIPS[i].name);      // los acabados en '*', traducidos con el
    FTips.Add(FLines[i]);
  end;
end;

destructor TTutorial.Destroy;
begin
  FTips.Free;
  inherited;
end;

procedure TTutorial.Load;
var
  reg: TRegistry;
  seen: string;
  topic: TTopic;
  on_, known: boolean;
begin
  on_   := True;
  known := False;
  seen  := '';
  reg   := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKeyReadOnly(editor_regkey) then
    begin
      known := reg.ValueExists('tutorial');
      if known then
        on_ := reg.ReadBool('tutorial')
      else
        on_ := reg.ValueExists('autokeys') = False;    // esta desde siempre: ya se ha usado
      if reg.ValueExists('tutorial_seen') then
        seen := reg.ReadString('tutorial_seen');
    end;
  finally
    reg.Free;
  end;
  FSeen := [];
  for topic := Low(TTopic) to High(TTopic) do
    if Pos(',' + GetEnumName(TypeInfo(TTopic), Ord(topic)) + ',', ',' + seen + ',') > 0 then
      Include(FSeen, topic);
  if on_ then
  begin
    FActive := True;
    Application.HintHidePause := TIP_MS;
  end;
  if known = False then
    Save;     // la proxima vez ya habra ajustes
end;

procedure TTutorial.Save;
var
  reg: TRegistry;
  topic: TTopic;
  seen: string;
begin
  seen := '';
  for topic := Low(TTopic) to High(TTopic) do
    if topic in FSeen then
      seen := seen + ',' + GetEnumName(TypeInfo(TTopic), Ord(topic));
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
    begin
      reg.WriteBool('tutorial', FActive);
      reg.WriteString('tutorial_seen', Copy(seen, 2, MaxInt));
    end;
  finally
    reg.Free;
  end;
end;

procedure TTutorial.SetActive(value: boolean);
begin
  if value = FActive then
    exit;
  FActive := value;
  if value then
  begin
    Application.HintHidePause := TIP_MS;
    ShowAgain;
  end
  else
  begin
    Application.HintHidePause := FPause;
    DressAll;      // se los quita
    Save;
  end;
  if Assigned(OnChange) then
    OnChange(Self);
end;

procedure TTutorial.ShowAgain;
begin
  FSeen := [];
  FillChar(FPages, SizeOf(FPages), 0);
  FTopic := tpNone;
  Save;
end;

function Shown(panel: TControl): boolean;
begin
  Result := (panel <> nil) and panel.Visible;
end;

// Lo que esta delante: primero lo que se abre desde otro panel.
function TTutorial.TopicNow: TTopic;
begin
  if Intro.Running or GtaEditor.loadcard.Visible then
    exit(tpNone);
  if Shown(wnd_export) then
    exit(tpExport);
  if Shown(wnd_mapinfo) then
    exit(tpMapInfo);
  if Shown(wnd_showcode) then
    exit(tpCode);
  if GtaEditor.inmenu then
  begin
    if Shown(wnd_menu) then
      exit(tpMenu);
    if (wnd_options <> nil) and wnd_options.Row[0].panel.Visible then
      exit(tpOptions);
    if (wnd_controls <> nil) and wnd_controls.Row[0].panel.Visible then
      exit(tpControls);
    exit(tpNone);
  end;
  if starting then
  begin
    if Shown(wnd_start) then
      exit(tpStart);
    exit(tpNone);
  end;
  if GtaEditor.hasopenmap = False then
    exit(tpNone);
  if Shown(wnd_texfinder) or Shown(wnd_materials) then
    exit(tpTextures);
  if Shown(wnd_objfinder) then
    exit(tpObjects);
  if Shown(wnd_pathface) then
    exit(tpDirection);
  if Shown(wnd_brushobject) then
    exit(tpPiece);
  if Shown(wnd_brush) then
    exit(tpBrush);
  if Shown(wnd_path) then
    exit(tpPath);
  if Shown(wnd_camera) then
    exit(tpCamera);
  if Shown(wnd_axes) then
    exit(tpAxes);
  if Shown(wnd_worldmap) then
    exit(tpWorldMap);
  if Shown(wnd_group) or Shown(wnd_ingroups) then
    exit(tpGroups);
  if Shown(wnd_carcolors) then
    exit(tpCar);
  if Shown(wnd_object) then
    exit(tpNumbers);
  if Shown(wnd_info) then
    exit(tpInfo);
  if GtaEditor.lb_selection.Items.Count = 0 then
    exit(tpBasics);
  if PrefabSelected > 0 then
    exit(tpPrefab);
  if GtaEditor.lb_selection.Items.Count > 1 then
    exit(tpSeveral);
  Result := tpSelected;
end;

procedure TTutorial.Sync;
var
  topic: TTopic;
begin
  if FActive and (GetTickCount64 - FDressed >= DRESS_MS) then
    DressAll;
  topic := tpNone;
  if FActive then
    topic := TopicNow;
  if topic in FSeen then
    topic := tpNone;
  if topic <> FTopic then
  begin
    FTopic := topic;
    if wnd_tutorial = nil then
      wnd_tutorial := Twnd_tutorial.Create(GtaEditor);
    if topic = tpNone then
      wnd_tutorial.HidePanel
    else
      wnd_tutorial.Open(topic);
  end;
  if topic <> tpNone then
    wnd_tutorial.Follow;
end;

{ ---- Las ayudas de los controles ---- }

// -1 si no hay. Las de ese panel van antes que las que valen en cualquiera.
function TTutorial.FindTip(const area, name: string): integer;
var
  i, long: integer;
begin
  Result := -1;
  if name = '' then
    exit;
  for i := 0 to High(TIPS) do
  begin
    long := Length(FNames[i]);
    if (FNames[i] = name) or ((FNames[i][long] = '*') and (Copy(FNames[i], 1, long - 1) = Copy(name, 1, long - 1))) then
    begin
      if FAreas[i] = area then
        exit(i);
      if (FAreas[i] = '') and (Result < 0) then
        Result := i;
    end;
  end;
end;

function TTutorial.TipFor(control: TControl; const area: string): integer;
var
  text: string;
  i, near_, far_, tip: integer;
  other: TControl;
begin
  text   := TAnyControl(control).Caption;
  Result := -1;
  if (control is TLabel) or (control is TDarkCheck) or (control is TDarkButton) then
    Result := FindTip(area, text);
  if Result >= 0 then
    exit;
  // las barras, los campos y las flechas: por el texto que tengan a su izquierda o, las barras, encima
  if ((control is TTrackbar_32) or (control is TEdit) or (text = '<') or (text = '>')) = False then
    exit;
  near_ := MaxInt;
  for i := 0 to control.Parent.ControlCount - 1 do
  begin
    other := control.Parent.Controls[i];
    if (other = control) or (other.Visible = False) or (((other.ClassType = TLabel) or (other is TDarkCheck)) = False) then
      continue;
    if Abs(2 * other.Top + other.Height - 2 * control.Top - control.Height) < 20 then
      far_ := control.Left - other.Left
    else if (control is TTrackbar_32) and (control.Top - other.Top in [12..20]) and (Abs(control.Left - other.Left) <= 4) then
      far_ := 1
    else
      continue;
    if (far_ <= 0) or (far_ >= near_) then
      continue;
    tip := FindTip(area, TAnyControl(other).Caption);
    if tip >= 0 then
    begin
      Result := tip;
      near_  := far_;
    end;
  end;
end;

// No toca los que ya tenian ayuda. Con el modo apagado, quita las de aqui.
procedure TTutorial.DressOne(control: TControl; const area: string);
var
  tip: integer;
  text: string;
begin
  if (control.Hint <> '') and (FTips.IndexOf(control.Hint) < 0) then
    exit;
  text := '';
  if FActive then
  begin
    tip := TipFor(control, area);
    if tip >= 0 then
      text := FLines[tip];
  end;
  if control.Hint = text then
    exit;
  control.Hint := text;
  if text <> '' then
    TAnyControl(control).ShowHint := True;
end;

procedure TTutorial.Dress(where: TWinControl; const area: string);
var
  i: integer;
begin
  for i := 0 to where.ControlCount - 1 do
  begin
    DressOne(where.Controls[i], area);
    if where.Controls[i] is TWinControl then
      Dress(TWinControl(where.Controls[i]), area);
  end;
end;

procedure TTutorial.DressAll;
var
  i: integer;
  control: TControl;
begin
  FDressed := GetTickCount64;
  for i := 0 to GtaEditor.ControlCount - 1 do
  begin
    control := GtaEditor.Controls[i];
    if control = wnd_tutorial then
      continue;
    // al apagarlo, tambien los que no se ven
    if (control is TOverlayPanel) and (control.Visible or (FActive = False)) then
      Dress(TOverlayPanel(control), TOverlayPanel(control).Title)
    else if control is TDarkButton then
      DressOne(control, 'view');
  end;
  if (Screen.ActiveForm <> nil) and (Screen.ActiveForm <> GtaEditor) and (Screen.ActiveForm is TDarkForm) then
    Dress(Screen.ActiveForm, '');
end;

initialization
  Tutorial := TTutorial.Create;

finalization
  FreeAndNil(Tutorial);

end.
