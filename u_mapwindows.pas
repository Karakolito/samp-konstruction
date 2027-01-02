{ Para elegir el mapa.

  Twnd_start    panel que sale al abrir el programa: continuar, abrir, nuevo o
                importar, y las opciones del editor. No se puede cerrar. Al elegir se oculta
                y avisa con OnChoose. Con animate
                entra con una animacion (u_intro): mientras Playing, hay que
                llamar a Step en cada imagen.
  Twnd_newmap   ajustes de un mapa nuevo: nombre y lugar, elegido sobre el mapa
                del juego, en el estilo de opt_worldmap. Necesita el juego ya cargado (usa sus imagenes). Con
                "Interior Map" sale debajo la lista de pisos (FLOORS), y su ultima
                casilla deja elegir cualquier otro objeto; Floor es el elegido.
                A la derecha, el lugar elegido visto desde arriba (AreaView) y, debajo, desde
                dentro (TPlaceView), que se quita con "3D view". }
unit u_mapwindows;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Types, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  LCLIntf, LCLType, u_overlay, u_theme, u_objfinder, u_worldmap, u_placeview;

const
  INTERIOR_Z = 1000;    // donde se construyen los interiores

type
  TFloor = record
    id: integer;                  // 0, sin piso
    name: string;
    image: TBitmap;
    low, high: TCorner;           // lo que ocupa el modelo; las dos a 0 si no se pudo leer
  end;

  TStartAction = (saNone, saContinue, saLoad, saNew, saImport);

  Twnd_start = class(TOverlayPanel)
  private
    FHeader: TWinControl;
    FPages: array[0..1] of TPanel;
    FContinue, FOptions: TDarkButton;
    FColls: TDarkCheck;
    FAction: TStartAction;
    FOnChoose: TNotifyEvent;
    function AddButton(page, row: integer; const text: string; action: integer): TDarkButton;
    procedure ButtonClick(Sender: TObject);
    function GetColls: boolean;
    function GetPlaying: boolean;
    procedure Play;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowPage(page: integer);   // 0, la primera; 1, la de crear o importar
    // proceed: el mapa que se puede continuar, o '' si no hay ninguno. unsaved: tiene
    // cambios sin guardar.
    procedure Open(const proceed: string; unsaved, loaded: boolean; animate: boolean = False);
    procedure Reopen;                // al volver de las opciones
    procedure Center;
    function Step: boolean;          // dibuja una imagen; False si es la ultima
    procedure EndPlay;               // pone el panel en su sitio
    procedure HidePanel; override;
    property Playing: boolean read GetPlaying;
    function KeyPress_(key: word): boolean; override;   // Enter, flechas y Esc
    property Action: TStartAction read FAction;
    property OnChoose: TNotifyEvent read FOnChoose write FOnChoose;
    property Colls: boolean read GetColls;    // cargar tambien las colisiones
  end;

  Twnd_newmap = class(TDarkForm)
  private
    FFolder: string;
    FName: TEdit;
    FInterior: TDarkCheck;
    FHelp, FPlace, FFloorText: TLabel;
    FBox, FFloorBox: TPaintBox;
    FCreate, FCancel: TDarkButton;
    FSize: integer;               // lado del mapa en pantalla
    FFloors: array of TFloor;     // la primera, sin piso
    FFloor, FHover: integer;      // la elegida y la que hay bajo el raton, o -1
    FMap: TBitmap;                // el mapa, a la medida de FBox
    FStyles: array[TWorldMapStyle] of TDarkButton;
    FArea: TPaintBox;             // la zona elegida, desde arriba
    FAreaText: TLabel;
    FView: TBitmap;
    FAreaSize: integer;           // lado de FArea
    FTop: single;                 // altura del lugar elegido
    FPlace3D: TPlaceView;
    F3DText: TLabel;
    F3D: TDarkButton;
    FChosen: boolean;
    FClicks: integer;
    procedure Paint_(Sender: TObject);
    procedure MapMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure Changed(Sender: TObject);
    procedure CreateClick(Sender: TObject);
    procedure StyleClick(Sender: TObject);
    procedure MarkStyle;
    procedure PaintArea(Sender: TObject);
    procedure LoadArea(data: PtrInt);
    procedure Toggle3D(Sender: TObject);
    procedure Show3D;
    procedure InteriorChange(Sender: TObject);
    procedure AddFloor(id: integer; const name: string);
    function FloorRect(index: integer): TRect;
    function FloorAt(x, y: integer): integer;
    procedure PaintFloors(Sender: TObject);
    procedure FloorsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure FloorsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure FloorsMouseLeave(Sender: TObject);
    procedure ShowFloor;
    function GetFloor: TFloor;
    function GetInterior: boolean;
    function GetFileName: string;
  public
    MapX, MapY: single;           // lugar elegido, en coordenadas del juego
    constructor CreateNew(AOwner: TComponent; Num: integer = 0); override;
    destructor Destroy; override;
    // folder: carpeta de los mapas guardados, para no repetir un nombre.
    procedure Prepare(const folder: string);
    function Execute: boolean;
    property Interior: boolean read GetInterior;
    property Floor: TFloor read GetFloor;        // id 0 si no lleva
    property FileName: string read GetFileName;
  end;

// El eje en que es plano un objeto: 0 o 1 si esta de pie, como una pared, y 2 si es un suelo o
// no es plano.
function FlatAxis(const low, high: array of single): integer;

var
  wnd_start: Twnd_start;

implementation

uses
  u_edit, u_realmap, u_intro, u_motion, u_Objects, u_texviewer, u_hotkeys;

const
  MAP_SIZE = 660;      // en pantalla, si cabe
  MIN_MAP  = 400;
  LEFT_    = 12;
  AREA_PX  = 320;      // ancho de las dos vistas; la de la zona encoge si no hay sitio
  VIEW_GAP = 32;       // entre las dos, con el boton
  EYES     = 2.5;      // altura desde la que se mira
  AREA     = 320;
  MAP_TOP  = 66;       // sin la lista de pisos, que baja todo FLOOR_H
  FLOOR_H  = 134;
  TILES    = 8;        // casillas de pisos por fila
  TILE_GAP = 6;
  TILE_H   = 100;
  TILE_IMG = 58;
  FLOORS: array[0..4] of record
    id: integer;
    name: string;
  end = {tr} (   // la primera es la elegida de fabrica
    (id: 19531; name: 'Concrete'), (id: 19529; name: 'Grass'), (id: 19530; name: 'Sand'),
    (id: 19376; name: 'Dark wood'), (id: 19379; name: 'Light wood'));
  ACTION_PAGE = 100;   // acciones de los botones que solo cambian de pagina
  START_W  = 380;
  START_H  = 386;
  OPTIONS_ACTION = 50;   // abre las opciones del editor
  HEADER   = 54;       // lo que baja todo por el logo

{ ---- Twnd_start ---- }

constructor Twnd_start.Create(AOwner: TComponent);
var
  i: integer;
begin
  inherited Create(AOwner);
  FHeader := LogoTitle;
  Slides  := False;      // tiene su propia animacion: ver Play
  NoCloseButton;
  for i := 0 to 1 do
  begin
    FPages[i] := TPanel.Create(Self);
    FPages[i].Parent     := Self;
    FPages[i].BevelOuter := bvNone;
    FPages[i].ParentColor := True;
    FPages[i].SetBounds(1, 36 + HEADER, START_W - 2, 250);
  end;
  FContinue := AddButton(0, 0, Tr('Continue Map'), Ord(saContinue));
  AddButton(0, 1, Tr('Load Map'), Ord(saLoad));
  AddButton(0, 2, Tr('New/Import Map'), ACTION_PAGE + 1);
  FOptions := AddButton(0, 3, Tr('Editor Options'), OPTIONS_ACTION);
  AddButton(1, 0, Tr('New Map'), Ord(saNew));
  AddButton(1, 1, Tr('Import Map'), Ord(saImport));
  AddButton(1, 2, Tr('Back'), ACTION_PAGE);

  FColls := TDarkCheck.Make(Self, Tr('Load collision models'), 10, 294 + HEADER, 200, nil);
end;

function Twnd_start.AddButton(page, row: integer; const text: string; action: integer): TDarkButton;
begin
  Result := TDarkButton.Make(FPages[page], text, 9, 6 + row * 60, START_W - 20, 50, ButtonClick);
  Result.Tag         := action;
  Result.Font.Height := -15;
end;

procedure Twnd_start.ButtonClick(Sender: TObject);
begin
  if TDarkButton(Sender).Tag >= ACTION_PAGE then
  begin
    ShowPage(TDarkButton(Sender).Tag - ACTION_PAGE);
    exit;
  end;
  if TDarkButton(Sender).Tag = OPTIONS_ACTION then
  begin
    GtaEditor.startoptions;
    exit;
  end;
  FAction := TStartAction(TDarkButton(Sender).Tag);
  HidePanel;
  if Assigned(FOnChoose) then
    FOnChoose(Self);
end;

procedure Twnd_start.ShowPage(page: integer);
begin
  FPages[page].Visible     := True;
  FPages[1 - page].Visible := False;
  // el teclado, al primer boton que se pueda usar
  if Visible then
    if TDarkButton(FPages[page].Controls[0]).Enabled then
      TDarkButton(FPages[page].Controls[0]).SetFocus
    else
      TDarkButton(FPages[page].Controls[1]).SetFocus;
end;

function Twnd_start.GetColls: boolean;
begin
  Result := FColls.Checked;
end;

procedure Twnd_start.Open(const proceed: string; unsaved, loaded: boolean; animate: boolean);
begin
  FContinue.Enabled := proceed <> '';
  FContinue.Caption := Tr('Continue Map');
  if proceed <> '' then
    FContinue.Caption := Tr('Continue Map: ') + proceed;
  if unsaved then
    FContinue.Caption := FContinue.Caption + Tr(' (not saved)');
  FColls.Enabled := not loaded;
  FContinue.Primary := FContinue.Enabled;
  ShowCentered(GtaEditor.GlPanel, START_W, START_H);
  ShowPage(0);
  // si la vista es tan baja que recorta el panel, sin animacion
  if animate and AnimationsAllowed and (Height = START_H) and (Width = START_W) then
    Play
  else
    GtaEditor.showupdate;    // su tarjeta de la version, al lado
end;

// El panel espera fuera de la ventana, con el teclado, hasta que acaba la animacion.
procedure Twnd_start.Play;
var
  parts: array[0..5] of TRect;   // el nombre, los cuatro botones y la casilla
  logo: TRect;
  i: integer;

  function Area(control: TControl): TRect;
  var
    corner: TPoint;
  begin
    corner := ScreenToClient(control.ClientToScreen(Point(0, 0)));
    Result := Bounds(corner.x, corner.y, control.Width, control.Height);
  end;

begin
  ShowAt(GtaEditor.GlPanel, GtaEditor.GlPanel.Width + 100, 0, START_W, START_H);
  parts[0] := Area(FHeader);
  logo     := Bounds(parts[0].Left, parts[0].Top, LOGO_SIZE, LOGO_SIZE);
  parts[0].Left := logo.Right;
  for i := 0 to 3 do
    parts[1 + i] := Area(FPages[0].Controls[i]);
  parts[5] := Area(FColls);
  Intro.Start(Self, logo, parts);
end;

function Twnd_start.GetPlaying: boolean;
begin
  Result := Intro.Running;
end;

function Twnd_start.Step: boolean;
begin
  Result := Intro.Draw(GtaEditor.GlPanel.Width, GtaEditor.GlPanel.Height);
end;

procedure Twnd_start.EndPlay;
begin
  if Playing = False then
    exit;
  Intro.Finish;
  Center;
  GtaEditor.showupdate;
end;

procedure Twnd_start.HidePanel;
begin
  Intro.Finish;
  inherited HidePanel;
  GtaEditor.showupdate;
end;

procedure Twnd_start.Reopen;
begin
  ShowCentered(GtaEditor.GlPanel, START_W, START_H);
  if FOptions.CanFocus then
    FOptions.SetFocus;
  GtaEditor.showupdate;
end;

procedure Twnd_start.Center;
begin
  if Visible and not Playing then
    ShowCentered(GtaEditor.GlPanel, START_W, START_H);
end;

function Twnd_start.KeyPress_(key: word): boolean;
var
  now_: TWinControl;
begin
  Result := True;
  now_   := GtaEditor.ActiveControl;
  case key of
    VK_RETURN:
      if now_ is TDarkButton then
        TDarkButton(now_).Click;
    VK_DOWN: SelectNext(now_, True, True);
    VK_UP:   SelectNext(now_, False, True);
    VK_ESCAPE: ShowPage(0);
    else
      Result := False;
  end;
end;

{ ---- Twnd_newmap ---- }

function FlatAxis(const low, high: array of single): integer;
const
  FLAT = 8;    // tantas veces mas fino que ancho
var
  k: integer;
  size: array[0..2] of double;
begin
  for k := 0 to 2 do
    size[k] := high[k] - low[k];
  for Result := 0 to 1 do
    if size[Result] * FLAT <= Min(size[(Result + 1) mod 3], size[(Result + 2) mod 3]) then
      exit;
  Result := 2;
end;

constructor Twnd_newmap.CreateNew(AOwner: TComponent; Num: integer = 0);
var
  style: TWorldMapStyle;
begin
  inherited CreateNew(AOwner, Num);
  // que quepa tambien con la lista de pisos
  FSize  := EnsureRange(Screen.WorkAreaHeight - MAP_TOP - FLOOR_H - 100, MIN_MAP, MAP_SIZE);
  FFloor := -1;
  FHover := -1;
  Caption      := Tr('New Map');
  Fades        := False;     // lleva FPlace3D
  ClientWidth  := MAP_SIZE + 3 * LEFT_ + AREA_PX;
  ClientHeight := MAP_TOP + FSize + 52;

  AddText(Tr('Name'), LEFT_, 17, OVERLAY_DIM);
  FName := AddField(58, 11, 280);
  FName.MaxLength := 60;
  FName.OnChange  := Changed;
  First := FName;

  FInterior := TDarkCheck.Make(Self, Tr('Interior Map'), LEFT_ + MAP_SIZE - 100, 15, 100, InteriorChange);
  FFloorText := AddText('', LEFT_, 45);
  FFloorText.ShowAccelChar := False;
  FFloorText.Visible       := False;
  FFloorBox  := TPaintBox.Create(Self);
  FFloorBox.Parent       := Self;
  FFloorBox.Cursor       := crHandPoint;
  FFloorBox.Visible      := False;
  FFloorBox.OnPaint      := PaintFloors;
  FFloorBox.OnMouseDown  := FloorsMouseDown;
  FFloorBox.OnMouseMove  := FloorsMouseMove;
  FFloorBox.OnMouseLeave := FloorsMouseLeave;
  FFloorBox.SetBounds(LEFT_, 66, MAP_SIZE, TILE_H);

  FHelp := AddText('', LEFT_, 45, OVERLAY_DIM);
  for style := Low(TWorldMapStyle) to High(TWorldMapStyle) do
  begin
    FStyles[style] := TDarkButton.Make(Self, Tr(STYLE_TEXT[style]), LEFT_ + MAP_SIZE - 160 + Ord(style) * 82, 41, 78, 21, StyleClick);
    FStyles[style].Tag     := Ord(style);
    FStyles[style].TabStop := False;
  end;

  FBox := TPaintBox.Create(Self);
  FBox.Parent      := Self;
  FBox.Cursor      := crCross;
  FBox.OnPaint     := Paint_;
  FBox.OnMouseDown := MapMouseDown;
  FBox.SetBounds(LEFT_ + (MAP_SIZE - FSize) div 2, MAP_TOP, FSize, FSize);

  FArea := TPaintBox.Create(Self);
  FArea.Parent  := Self;
  FArea.OnPaint := PaintArea;
  FAreaSize := Min(AREA_PX, FSize div 32 * 16);
  FArea.SetBounds(2 * LEFT_ + MAP_SIZE, MAP_TOP, FAreaSize, FAreaSize);
  FAreaText := AddText('', 2 * LEFT_ + MAP_SIZE, 45, OVERLAY_DIM);

  F3DText := AddText(Format(Tr('Drag to look, %s %s %s %s to move'), [HotkeyText(hkForward), HotkeyText(hkLeft), HotkeyText(hkBack), HotkeyText(hkRight)]),
    2 * LEFT_ + MAP_SIZE, MAP_TOP + FAreaSize + 9, OVERLAY_DIM);
  F3D := TDarkButton.Make(Self, Tr('3D view'), ClientWidth - LEFT_ - 78, MAP_TOP + FAreaSize + 5, 78, 21, Toggle3D);
  F3D.TabStop  := False;
  FPlace3D := TPlaceView.Create(Self);
  FPlace3D.Parent := Self;
  FPlace3D.SetBounds(2 * LEFT_ + MAP_SIZE, MAP_TOP + FAreaSize + VIEW_GAP, AREA_PX, FSize - FAreaSize - VIEW_GAP);
  Show3D;

  FPlace  := AddText('', LEFT_, MAP_TOP + FSize + 18);
  FCreate := TDarkButton.Make(Self, Tr('Create'), ClientWidth - LEFT_ - 192, MAP_TOP + FSize + 11, 92, 30, CreateClick);
  FCreate.Primary := True;
  DefaultButton   := FCreate;
  FCancel := TDarkButton.Make(Self, Tr('Cancel'), ClientWidth - LEFT_ - 92, MAP_TOP + FSize + 11, 92, 30, nil);
  FCancel.ModalResult := mrCancel;
end;

destructor Twnd_newmap.Destroy;
var
  i: integer;
begin
  for i := 0 to High(FFloors) do
    FFloors[i].image.Free;
  Application.RemoveAsyncCalls(Self);
  FView.Free;
  FMap.Free;
  inherited Destroy;
end;

procedure Twnd_newmap.Prepare(const folder: string);
var
  n: integer;
begin
  FFolder := folder;
  n := 1;
  while FileExists(FFolder + '\Map ' + IntToStr(n) + '.map') do
    n := n + 1;
  FName.Text := 'Map ' + IntToStr(n);
  if FMap = nil then
    FMap := GameMap(FSize, GtaEditor.GlPanel);
  MarkStyle;
  Changed(nil);
end;

procedure Twnd_newmap.MarkStyle;
var
  style: TWorldMapStyle;
begin
  for style := Low(TWorldMapStyle) to High(TWorldMapStyle) do
    FStyles[style].Primary := style = opt_worldmap;
end;

// Cambia el mapa que se ve, aqui y en el World Map.
procedure Twnd_newmap.StyleClick(Sender: TObject);
begin
  if opt_worldmap = TWorldMapStyle(TControl(Sender).Tag) then
    exit;
  opt_worldmap := TWorldMapStyle(TControl(Sender).Tag);
  FreeAndNil(FMap);
  FMap := GameMap(FSize, Self);
  MarkStyle;
  FBox.Invalidate;
  GtaEditor.saveeditorinfo;
end;

function Twnd_newmap.Execute: boolean;
begin
  Result := ShowModal = mrOk;
end;

// El lugar elegido.
procedure DrawMark(canvas: TCanvas; x, y: integer);
begin
  with canvas do
  begin
    Brush.Style := bsClear;
    Pen.Width   := 5;
    Pen.Color   := clBlack;
    Ellipse(x - 9, y - 9, x + 10, y + 10);
    Pen.Width := 2;
    Pen.Color := OVERLAY_MARK;
    Ellipse(x - 9, y - 9, x + 10, y + 10);
    Line(x, y - 4, x, y + 5);
    Line(x - 4, y, x + 5, y);
  end;
end;

procedure Twnd_newmap.Paint_(Sender: TObject);
begin
  FBox.Canvas.Draw(0, 0, FMap);
  if FChosen then
    DrawMark(FBox.Canvas, Round((MapX + WORLD / 2) * FSize / WORLD), Round((WORLD / 2 - MapY) * FSize / WORLD));
end;

procedure Twnd_newmap.PaintArea(Sender: TObject);
const
  EMPTY_TEXT = {tr} 'Click the map to see the place here';
begin
  with FArea.Canvas do
  begin
    if FView <> nil then
    begin
      Draw(0, 0, FView);
      DrawMark(FArea.Canvas, FAreaSize div 2, FAreaSize div 2);
      exit;
    end;
    Font        := Self.Font;
    Font.Color  := OVERLAY_DIM;
    Brush.Color := OVERLAY_FIELD;
    Pen.Width   := 1;
    Pen.Color   := OVERLAY_LINE;
    Rectangle(0, 0, FAreaSize, FAreaSize);
    if FChosen = False then
      TextOut((FAreaSize - TextWidth(Tr(EMPTY_TEXT))) div 2, FAreaSize div 2 - 8, Tr(EMPTY_TEXT));
  end;
end;

// Tras el clic y no en el, para que la marca se vea ya en el mapa. Varios clics seguidos la
// dibujan una vez: data es el numero de clic.
procedure Twnd_newmap.LoadArea(data: PtrInt);
begin
  if data <> FClicks then
    exit;
  FBox.Update;
  FreeAndNil(FView);
  FView := AreaView(MapX, MapY, AREA, FAreaSize, FTop);
  if FView <> nil then
    FAreaText.Caption := Format(Tr('From above, %d x %d'), [AREA, AREA])
  else
    FAreaText.Caption := Tr('The graphics driver cannot draw this place');
  FArea.Invalidate;
  Show3D;
end;

procedure Twnd_newmap.Toggle3D(Sender: TObject);
begin
  opt_placeview := not opt_placeview;
  Show3D;
  GtaEditor.saveeditorinfo;
end;

// Pone la vista desde dentro en el lugar elegido, o la quita. Un interior se ve como al crearlo.
procedure Twnd_newmap.Show3D;
var
  ground: TFloor;
begin
  F3D.Primary      := opt_placeview;
  F3DText.Visible  := opt_placeview;
  FPlace3D.Visible := opt_placeview;
  if (opt_placeview = False) or (FView = nil) then
    exit;
  ground := Floor;
  FPlace3D.SetFloor(ground.id, ground.low, ground.high, Round(MapX), Round(MapY), INTERIOR_Z);
  if ground.id <> 0 then
    FPlace3D.Go(Round(MapX), Round(MapY) - 12, INTERIOR_Z + 9, 8, -6)
  else if Interior then
    FPlace3D.Go(Round(MapX), Round(MapY), INTERIOR_Z, 1, 0)
  else
    FPlace3D.Go(MapX, MapY, FTop + EYES, 1, 0);
end;

procedure Twnd_newmap.MapMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if Button <> mbLeft then
    exit;
  MapX    := EnsureRange(X, 0, FSize) * WORLD / FSize - WORLD / 2;
  MapY    := WORLD / 2 - EnsureRange(Y, 0, FSize) * WORLD / FSize;
  FChosen := True;
  Changed(nil);
  FBox.Invalidate;
  Inc(FClicks);
  Application.QueueAsyncCall(LoadArea, FClicks);
end;

procedure Twnd_newmap.Changed(Sender: TObject);
begin
  if FInterior.Checked then
    FHelp.Caption := Tr('Click where to place the interior. It will be in the sky, at height 1000.')
  else
    FHelp.Caption := Tr('Click where you want to build your map.');
  if FChosen = False then
    FPlace.Caption := Tr('No location selected.')
  else if FInterior.Checked then
    FPlace.Caption := Format('X %.0f   Y %.0f   Z 1000', [MapX, MapY])
  else
    FPlace.Caption := Format('X %.0f   Y %.0f', [MapX, MapY]);
  FCreate.Enabled := FChosen and (Trim(FName.Text) <> '');
end;

procedure Twnd_newmap.CreateClick(Sender: TObject);
begin
  if FileExists(FileName) then
  begin
    ShowMessage(Tr('There is already a map with that name.'));
    exit;
  end;
  ModalResult := mrOk;
end;

{ ---- Los pisos ---- }

// Hace o quita sitio para la lista entre la casilla y el mapa.
procedure Twnd_newmap.InteriorChange(Sender: TObject);
var
  style: TWorldMapStyle;
  shift, i: integer;
begin
  if FInterior.Checked and (Length(FFloors) = 0) then
  begin
    Screen.Cursor := crHourGlass;
    try
      AddFloor(0, Tr('No floor'));
      for i := 0 to High(FLOORS) do
        AddFloor(FLOORS[i].id, Tr(FLOORS[i].name));
    finally
      Screen.Cursor := crDefault;
    end;
    FFloor := Min(1, High(FFloors));
    ShowFloor;
  end;
  shift := FLOOR_H;
  if FInterior.Checked = False then
    shift := -FLOOR_H;
  if FFloorBox.Visible <> FInterior.Checked then
  begin
    FFloorBox.Visible  := FInterior.Checked;
    FFloorText.Visible := FInterior.Checked;
    FHelp.Top   := FHelp.Top + shift;
    for style := Low(TWorldMapStyle) to High(TWorldMapStyle) do
      FStyles[style].Top := FStyles[style].Top + shift;
    FBox.Top    := FBox.Top + shift;
    FArea.Top     := FArea.Top + shift;
    FAreaText.Top := FAreaText.Top + shift;
    F3DText.Top   := F3DText.Top + shift;
    F3D.Top       := F3D.Top + shift;
    FPlace3D.Top  := FPlace3D.Top + shift;
    FPlace.Top  := FPlace.Top + shift;
    FCreate.Top := FCreate.Top + shift;
    FCancel.Top := FCancel.Top + shift;
    SetBounds(Left, Max(Screen.WorkAreaTop, Top - shift div 2), Width, Height + shift);
    Invalidate;
    Show3D;
  end;
  Changed(nil);
end;

// Lo anade al final. Nada, si el juego no tiene ese objeto.
procedure Twnd_newmap.AddFloor(id: integer; const name: string);
const
  YAW: array[0..2] of double   = (90, 0, 0);     // de frente a lo plano
  PITCH: array[0..2] of double = (0, 0, 90);
var
  model: TModelPreview;
  item: TTextureItem;
  axis: integer;
  drawn: boolean;
begin
  if (id <> 0) and ((id < 0) or (id > High(mainidelist)) or (mainidelist[id] = nil)) then
    exit;
  SetLength(FFloors, Length(FFloors) + 1);
  with FFloors[High(FFloors)] do
  begin
    FillChar(low, SizeOf(low), 0);
    FillChar(high, SizeOf(high), 0);
    image := nil;
  end;
  FFloors[High(FFloors)].id   := id;
  FFloors[High(FFloors)].name := name;
  if id = 0 then
    exit;
  model := TModelPreview.Create;
  item  := TTextureItem.Create;
  try
    if model.Load(id) = False then
      exit;
    FFloors[High(FFloors)].low  := model.BoxMin;
    FFloors[High(FFloors)].high := model.BoxMax;
    axis := FlatAxis(model.BoxMin, model.BoxMax);
    if (axis < 2) or (model.Size(2) * 8 < Min(model.Size(0), model.Size(1))) then
      drawn := model.Render(TILE_IMG * 4, TILE_IMG * 4, YAW[axis], PITCH[axis], 1.3, item.Pixels)
    else
      drawn := model.Render(TILE_IMG * 4, TILE_IMG * 4, 35, 25, 1, item.Pixels);
    if drawn then
    begin
      item.Width  := TILE_IMG * 4;
      item.Height := TILE_IMG * 4;
      FFloors[High(FFloors)].image := item.Render(TILE_IMG, TILE_IMG, False);
    end;
  finally
    item.Free;
    model.Free;
  end;
end;

// La que sigue a la ultima abre el Object Finder.
function Twnd_newmap.FloorRect(index: integer): TRect;
var
  w: integer;
begin
  w := (MAP_SIZE + TILE_GAP) div TILES;
  Result := Bounds(index * w, 0, w - TILE_GAP, TILE_H);
end;

function Twnd_newmap.FloorAt(x, y: integer): integer;
begin
  for Result := 0 to Length(FFloors) do
    if PtInRect(FloorRect(Result), Point(x, y)) then
      exit;
  Result := -1;
end;

procedure Twnd_newmap.PaintFloors(Sender: TObject);
var
  i: integer;
  r: TRect;

  // En el centro de la casilla, recortado si no cabe.
  procedure Words(text: string; y: integer; color: TColor);
  const
    DOTS = #$E2#$80#$A6;
  var
    w: integer;
  begin
    with FFloorBox.Canvas do
    begin
      Font.Color := color;
      w := r.Right - r.Left - 6;
      if TextWidth(text) > w then
      begin
        while (text <> '') and (TextWidth(text + DOTS) > w) do
          Delete(text, Length(text), 1);
        text := text + DOTS;
      end;
      TextOut((r.Left + r.Right - TextWidth(text)) div 2, y, text);
    end;
  end;

begin
  with FFloorBox.Canvas do
  begin
    Font := Self.Font;
    for i := 0 to Length(FFloors) do
    begin
      r := FloorRect(i);
      Brush.Style := bsSolid;
      Brush.Color := OVERLAY_FIELD;
      if i = FHover then
        Brush.Color := OVERLAY_HOVER;
      Pen.Width := 1;
      Pen.Color := OVERLAY_LINE;
      if i = FFloor then
        Pen.Color := OVERLAY_MARK;
      Rectangle(r);
      if i = FFloor then
        Rectangle(r.Left + 1, r.Top + 1, r.Right - 1, r.Bottom - 1);
      Brush.Style := bsClear;
      if i = Length(FFloors) then
      begin
        Words(Tr('Object'), 32, OVERLAY_TEXT);
        Words(Tr('Finder') + #$E2#$80#$A6, 48, OVERLAY_TEXT);
        continue;
      end;
      if FFloors[i].image <> nil then
        Draw((r.Left + r.Right - TILE_IMG) div 2, 5, FFloors[i].image)
      else if FFloors[i].id <> 0 then
        Words('?', 26, OVERLAY_DIM);
      if FFloors[i].id = 0 then
        Words(FFloors[i].name, 40, OVERLAY_TEXT)
      else
      begin
        Words(FFloors[i].name, 65, OVERLAY_TEXT);
        Words(IntToStr(FFloors[i].id), 80, OVERLAY_DIM);
      end;
    end;
  end;
end;

procedure Twnd_newmap.FloorsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  index, id, i: integer;
begin
  index := FloorAt(X, Y);
  if (Button <> mbLeft) or (index < 0) then
    exit;
  if index = Length(FFloors) then
  begin
    id := ChooseObject(Tr('Choose the floor'));
    if id < 0 then
      exit;
    index := -1;
    for i := 1 to High(FFloors) do
      if FFloors[i].id = id then
        index := i;
    if index < 0 then
    begin
      // hay sitio para uno: el siguiente ocupa el suyo
      if Length(FFloors) = TILES - 1 then
      begin
        FFloors[High(FFloors)].image.Free;
        SetLength(FFloors, High(FFloors));
      end;
      AddFloor(id, mainidelist[id].ModelName);
      index := High(FFloors);
    end;
  end;
  FFloor := index;
  ShowFloor;
end;

procedure Twnd_newmap.FloorsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
var
  index: integer;
begin
  index := FloorAt(X, Y);
  if index = FHover then
    exit;
  FHover := index;
  FFloorBox.Invalidate;
end;

procedure Twnd_newmap.FloorsMouseLeave(Sender: TObject);
begin
  FHover := -1;
  FFloorBox.Invalidate;
end;

// Dice cual es la elegida y cuanto mide, ya tumbada.
procedure Twnd_newmap.ShowFloor;
var
  axis: integer;
  side: array[0..1] of double;
begin
  FFloorBox.Invalidate;
  Show3D;
  with Floor do
  begin
    if id = 0 then
    begin
      FFloorText.Caption := Tr('Floor: none');
      exit;
    end;
    axis    := FlatAxis(low, high);
    side[0] := high[(axis + 1) mod 3] - low[(axis + 1) mod 3];
    side[1] := high[(axis + 2) mod 3] - low[(axis + 2) mod 3];
    FFloorText.Caption := Format(Tr('Floor: %s (%d), %.1f x %.1f'), [mainidelist[id].ModelName, id, side[0], side[1]]);
  end;
end;

function Twnd_newmap.GetFloor: TFloor;
begin
  FillChar(Result, SizeOf(Result), 0);
  if Interior and (FFloor >= 0) then
    Result := FFloors[FFloor];
end;

function Twnd_newmap.GetInterior: boolean;
begin
  Result := FInterior.Checked;
end;

function Twnd_newmap.GetFileName: string;
var
  i: integer;
begin
  Result := Trim(FName.Text);
  for i := 1 to Length(Result) do
    if Result[i] in ['\', '/', ':', '*', '?', '"', '<', '>', '|'] then
      Result[i] := '_';
  Result := FFolder + '\' + Result + '.map';
end;

end.
