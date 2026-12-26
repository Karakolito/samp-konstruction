{ Para elegir el mapa.

  Twnd_start    panel que sale al abrir el programa: continuar, abrir, nuevo o
                importar, y las opciones del editor. No se puede cerrar. Al elegir se oculta
                y avisa con OnChoose. Con animate
                entra con una animacion (u_intro): mientras Playing, hay que
                llamar a Step en cada imagen.
  Twnd_newmap   ajustes de un mapa nuevo: nombre y lugar, elegido sobre el mapa
                del juego. Necesita el juego ya cargado (usa sus imagenes). }
unit u_mapwindows;

{$mode delphi}

interface

uses
  Classes, SysUtils, Math, Types, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  LCLIntf, LCLType, u_overlay, u_theme;

type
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
    procedure ShowPage(page: integer);
    function GetColls: boolean;
    function GetPlaying: boolean;
    procedure Play;
  public
    constructor Create(AOwner: TComponent); override;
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
    FHelp, FPlace: TLabel;
    FBox: TPaintBox;
    FCreate: TDarkButton;
    FMap: TBitmap;                // el mapa del juego, a la medida de FBox
    FChosen: boolean;
    procedure Paint_(Sender: TObject);
    procedure MapMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure Changed(Sender: TObject);
    procedure CreateClick(Sender: TObject);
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
    property FileName: string read GetFileName;
  end;

var
  wnd_start: Twnd_start;

implementation

uses
  u_worldmap, u_edit, u_intro;

const
  MAP_SIZE = 660;      // en pantalla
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
  NoCloseButton;
  for i := 0 to 1 do
  begin
    FPages[i] := TPanel.Create(Self);
    FPages[i].Parent     := Self;
    FPages[i].BevelOuter := bvNone;
    FPages[i].ParentColor := True;
    FPages[i].SetBounds(1, 36 + HEADER, START_W - 2, 250);
  end;
  FContinue := AddButton(0, 0, 'Continue Map', Ord(saContinue));
  AddButton(0, 1, 'Load Map', Ord(saLoad));
  AddButton(0, 2, 'New/Import Map', ACTION_PAGE + 1);
  FOptions := AddButton(0, 3, 'Editor Options', OPTIONS_ACTION);
  AddButton(1, 0, 'New Map', Ord(saNew));
  AddButton(1, 1, 'Import Map', Ord(saImport));
  AddButton(1, 2, 'Back', ACTION_PAGE);

  FColls := TDarkCheck.Make(Self, 'Load collision models', 10, 294 + HEADER, 200, nil);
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
  FContinue.Caption := 'Continue Map';
  if proceed <> '' then
    FContinue.Caption := 'Continue Map: ' + proceed;
  if unsaved then
    FContinue.Caption := FContinue.Caption + ' (not saved)';
  FColls.Enabled := not loaded;
  FContinue.Primary := FContinue.Enabled;
  ShowCentered(GtaEditor.GlPanel, START_W, START_H);
  ShowPage(0);
  // si la vista es tan baja que recorta el panel, sin animacion
  if animate and AnimationsAllowed and (Height = START_H) and (Width = START_W) then
    Play;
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
end;

procedure Twnd_start.HidePanel;
begin
  Intro.Finish;
  inherited HidePanel;
end;

procedure Twnd_start.Reopen;
begin
  ShowCentered(GtaEditor.GlPanel, START_W, START_H);
  if FOptions.CanFocus then
    FOptions.SetFocus;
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

constructor Twnd_newmap.CreateNew(AOwner: TComponent; Num: integer = 0);
const
  LEFT_ = 12;

begin
  inherited CreateNew(AOwner, Num);
  Caption      := 'New Map';
  ClientWidth  := MAP_SIZE + 2 * LEFT_;
  ClientHeight := 66 + MAP_SIZE + 52;

  AddText('Name', LEFT_, 17, OVERLAY_DIM);
  FName := AddField(58, 11, 280);
  FName.MaxLength := 60;
  FName.OnChange  := Changed;
  First := FName;

  FInterior := TDarkCheck.Make(Self, 'Interior Map', LEFT_ + MAP_SIZE - 100, 15, 100, Changed);

  FHelp := AddText('', LEFT_, 45, OVERLAY_DIM);

  FBox := TPaintBox.Create(Self);
  FBox.Parent      := Self;
  FBox.Cursor      := crCross;
  FBox.OnPaint     := Paint_;
  FBox.OnMouseDown := MapMouseDown;
  FBox.SetBounds(LEFT_, 66, MAP_SIZE, MAP_SIZE);

  FPlace  := AddText('', LEFT_, 66 + MAP_SIZE + 18);
  FCreate := TDarkButton.Make(Self, 'Create', LEFT_ + MAP_SIZE - 192, 66 + MAP_SIZE + 11, 92, 30, CreateClick);
  FCreate.Primary := True;
  DefaultButton   := FCreate;
  TDarkButton.Make(Self, 'Cancel', LEFT_ + MAP_SIZE - 92, 66 + MAP_SIZE + 11, 92, 30, nil).ModalResult := mrCancel;
end;

destructor Twnd_newmap.Destroy;
begin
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
    FMap := GameMap(MAP_SIZE);
  Changed(nil);
end;

function Twnd_newmap.Execute: boolean;
begin
  Result := ShowModal = mrOk;
end;

procedure Twnd_newmap.Paint_(Sender: TObject);
var
  x, y: integer;
begin
  FBox.Canvas.Draw(0, 0, FMap);
  if FChosen = False then
    exit;
  x := Round((MapX + WORLD / 2) * MAP_SIZE / WORLD);
  y := Round((WORLD / 2 - MapY) * MAP_SIZE / WORLD);
  with FBox.Canvas do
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

procedure Twnd_newmap.MapMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if Button <> mbLeft then
    exit;
  MapX    := EnsureRange(X, 0, MAP_SIZE) * WORLD / MAP_SIZE - WORLD / 2;
  MapY    := WORLD / 2 - EnsureRange(Y, 0, MAP_SIZE) * WORLD / MAP_SIZE;
  FChosen := True;
  Changed(nil);
  FBox.Invalidate;
end;

procedure Twnd_newmap.Changed(Sender: TObject);
begin
  if FInterior.Checked then
    FHelp.Caption := 'Click where to place the interior. It will be in the sky, at height 1000.'
  else
    FHelp.Caption := 'Click where you want to build your map.';
  if FChosen = False then
    FPlace.Caption := 'No location selected.'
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
    ShowMessage('There is already a map with that name.');
    exit;
  end;
  ModalResult := mrOk;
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
