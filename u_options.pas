{ "Editor Options" del menu: una ventana por seccion (Twnd_section), que se abren todas juntas
  (TMenuSections en u_mainpanels).

  Los controles de carga y dibujado son los del formulario principal (pnl_cam en u_edit.lfm),
  que es quien los lee; aqui solo se colocan sobre la vista con su texto y su valor.

  Para otra opcion: su control en el metodo Build de su seccion y, si no es una casilla del
  formulario, ponerla al dia en ShowValues y guardarla en TGtaEditor.saveeditorinfo; las barras y
  casillas del formulario se guardan en TGtaEditor.formoptions. Para otra
  seccion: un valor en TSection, su nombre en SECTIONS y su metodo Build. }
unit u_options;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType, Trackbar_32, u_overlay, u_theme, u_hitbox, u_groups,
  u_mainpanels, u_ruler, u_worldmap;

type
  TSection = (osScreen, osLanguage, osLoading, osWater, osLight, osObjects, osAxes, osWorldMap, osAutosave, osUpdates, osTutorial);

  Twnd_section = class(TOverlayPanel)
  private
    FBody: TPanel;
    FTop: integer;               // donde va la fila siguiente
    FSliders, FValues: TList;    // barra y TLabel con su valor, por parejas
    FBoxes, FChecks: TList;      // casilla del formulario (oculta) y la que se ve, por parejas
    function AddChoice(const text: string; x, w: integer; click: TNotifyEvent): TLabel;
    function AddText(const text: string; x, y, w: integer; color: TColor): TLabel;
    procedure AddHead(const text: string);
    procedure PlaceBar(bar: TTrackbar_32; x, y, w: integer);
    procedure AddSlider(const text: string; bar: TTrackbar_32; showvalue: boolean);
    procedure AddBox(box: TCheckBox; const text: string; x: integer);
    procedure AddTitleButton(const text: string; click: TNotifyEvent);
    procedure Mark_(button: TLabel; active: boolean);
    procedure CheckChange(Sender: TObject);
    procedure BarMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ShowValues;
    function KeyPress_(key: word): boolean; override;   // Enter en un campo de texto lo aplica
  end;

  Twnd_options = class(TMenuSections)
  private
    FSections: array[TSection] of Twnd_section;
    FSwatch: TPanel;             // muestra del color del agua
    FNotes, FStatic, FGroups: TLabel;
    FNames: array[TGroupNames] of TLabel;
    FHitbox: array[THitboxMode] of TLabel;
    FRuler: array[TRulerMode] of TLabel;
    FRulerParts: array[TRulerPart] of TLabel;
    FAutosave: array[0..5] of TLabel;
    FMaps: array[TWorldMapStyle] of TLabel;
    FGameLight, FWeather, FHour, FPrelight, FInside: TLabel;
    FUpdate, FUpdateText: TLabel;
    FAutomatic, FTutorial, FFullScreen: TDarkCheck;
    FAgain, FFullKey: TLabel;
    FLanguages: array of TLabel;   // un boton por idioma, en el orden de Languages
    FOpenAgain, FAboutLanguage: TLabel;
    FMinutes: TEdit;             // para otros minutos
    procedure BuildScreen(s: Twnd_section);
    procedure BuildLanguage(s: Twnd_section);
    procedure BuildLoading(s: Twnd_section);
    procedure BuildWater(s: Twnd_section);
    procedure BuildLight(s: Twnd_section);
    procedure BuildObjects(s: Twnd_section);
    procedure BuildAxes(s: Twnd_section);
    procedure BuildWorldMap(s: Twnd_section);
    procedure BuildAutosave(s: Twnd_section);
    procedure BuildUpdates(s: Twnd_section);
    procedure BuildTutorial(s: Twnd_section);
    procedure FullScreenClick(Sender: TObject);
    procedure LanguageClick(Sender: TObject);
    procedure AgainClick(Sender: TObject);
    procedure ShowLanguage;
    procedure TutorialClick(Sender: TObject);
    procedure TutorialAgain(Sender: TObject);
    procedure TutorialChanged(Sender: TObject);
    procedure UpdateClick(Sender: TObject);
    procedure UpdateAutomatic(Sender: TObject);
    procedure UpdateChanged(Sender: TObject);
    procedure MapClick(Sender: TObject);
    procedure GameLightClick(Sender: TObject);
    procedure AutosaveClick(Sender: TObject);
    procedure MinutesDone(Sender: TObject);
    procedure ShowClick(Sender: TObject);
    procedure NamesClick(Sender: TObject);
    procedure HitboxClick(Sender: TObject);
    procedure RulerClick(Sender: TObject);
    procedure PartClick(Sender: TObject);
    procedure PartDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure Refresh_(Sender: TObject);
    procedure BoxChange(Sender: TObject);
    procedure ReturnFocus(data: PtrInt);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Opening; override;
    procedure Closed; override;
    procedure ShowValues;        // pone al dia todas las secciones
  end;

var
  wnd_options: Twnd_options;

implementation

uses
  u_edit, u_tags, u_updates, u_session, u_hotkeys, u_gamelight, u_tutorial, u_fullscreen;

const
  PANEL_WIDTH = 330;   // de cada seccion
  COLUMN      = 160;   // segunda columna de casillas

{ ---- Twnd_section ---- }

constructor Twnd_section.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSliders := TList.Create;
  FValues  := TList.Create;
  FBoxes   := TList.Create;
  FChecks  := TList.Create;
  FBody    := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;
  FTop := 8;
  NoCloseButton;
end;

destructor Twnd_section.Destroy;
begin
  FSliders.Free;
  FValues.Free;
  FBoxes.Free;
  FChecks.Free;
  inherited;
end;

function Twnd_section.AddText(const text: string; x, y, w: integer; color: TColor): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent     := FBody;
  Result.AutoSize   := False;
  Result.Caption    := text;
  Result.Font.Color := color;
  Result.SetBounds(x, y, w, 16);
end;

procedure Twnd_section.AddHead(const text: string);
begin
  AddText(text, 2, FTop, 200, OVERLAY_TEXT).Font.Style := [fsBold];
  Inc(FTop, 20);
end;

function Twnd_section.AddChoice(const text: string; x, w: integer; click: TNotifyEvent): TLabel;
begin
  Result := MakeButton(FBody, text, click);
  Result.SetBounds(x, FTop, w, 21);
end;

procedure Twnd_section.AddTitleButton(const text: string; click: TNotifyEvent);
begin
  AddButton(text, click);
end;

procedure Twnd_section.Mark_(button: TLabel; active: boolean);
begin
  MarkButton(button, active);
end;

// w = 0: hasta el borde derecho
procedure Twnd_section.PlaceBar(bar: TTrackbar_32; x, y, w: integer);
begin
  if w = 0 then
    w := PANEL_WIDTH - 18 - x;
  bar.Parent := FBody;
  bar.Align  := alNone;
  bar.SetBounds(x, y, w, 18);
  bar.OnChange  := Twnd_options(Owner).Refresh_;
  bar.OnMouseUp := BarMouseUp;
end;

procedure Twnd_section.AddSlider(const text: string; bar: TTrackbar_32; showvalue: boolean);
var
  value: TLabel;
begin
  AddText(text, 2, FTop, 250, OVERLAY_TEXT);
  if showvalue then
  begin
    value := AddText('', PANEL_WIDTH - 80, FTop, 60, OVERLAY_DIM);
    value.Alignment := taRightJustify;
    FSliders.Add(bar);
    FValues.Add(value);
  end;
  PlaceBar(bar, 0, FTop + 17, 0);
  Inc(FTop, 41);
end;

// Las casillas de Windows no admiten fondo oscuro: la del formulario se queda
// oculta, con su valor, y se ve otra unida a ella.
procedure Twnd_section.AddBox(box: TCheckBox; const text: string; x: integer);
var
  check: TDarkCheck;
begin
  box.Visible  := False;
  box.OnChange := Twnd_options(Owner).BoxChange;

  check := TDarkCheck.Make(FBody, text, x + 2, FTop, COLUMN - 6, nil);
  if (box = GtaEditor.cb_realrendering) or (box = GtaEditor.cb_lights) then
    check.Width := PANEL_WIDTH - 24;
  check.TabStop  := False;
  check.Checked  := box.Checked;
  check.OnChange := CheckChange;
  FBoxes.Add(box);
  FChecks.Add(check);
end;

procedure Twnd_section.ShowValues;
var
  i: integer;
begin
  for i := 0 to FSliders.Count - 1 do
    TLabel(FValues[i]).Caption := IntToStr(TTrackbar_32(FSliders[i]).Position);
  for i := 0 to FBoxes.Count - 1 do
  begin
    TDarkCheck(FChecks[i]).Checked := TCheckBox(FBoxes[i]).Checked;
    TDarkCheck(FChecks[i]).Enabled := TCheckBox(FBoxes[i]).Enabled;   // algunas no se pueden usar todavia
  end;
end;

procedure Twnd_section.CheckChange(Sender: TObject);
begin
  TCheckBox(FBoxes[FChecks.IndexOf(Sender)]).Checked := TDarkCheck(Sender).Checked;
end;

procedure Twnd_section.BarMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  Application.QueueAsyncCall(Twnd_options(Owner).ReturnFocus, 0);
end;

function Twnd_section.KeyPress_(key: word): boolean;
begin
  Result := (key = VK_RETURN) and (GtaEditor.ActiveControl is TCustomEdit);
  if Result then
    Twnd_options(Owner).ReturnFocus(0);   // al salir se aplica
end;

{ ---- Twnd_options ---- }

constructor Twnd_options.Create(AOwner: TComponent);
const
  SECTIONS: array[TSection] of string = {tr} ('Screen', 'Language', 'Loading', 'Water', 'Light and effects', 'Objects', 'Axes and ruler', 'World Map', 'Autosave', 'Updates', 'Tutorial');
var
  s: TSection;
begin
  inherited Create(AOwner);
  GtaEditor.pnl_cam.Visible := False;   // se queda con lo que no sale en ninguna seccion
  for s := Low(TSection) to High(TSection) do
  begin
    FSections[s] := Twnd_section.Create(Self);
    FSections[s].Title := Tr(SECTIONS[s]);
    case s of
      osScreen:   BuildScreen(FSections[s]);
      osLanguage: BuildLanguage(FSections[s]);
      osLoading:  BuildLoading(FSections[s]);
      osWater:    BuildWater(FSections[s]);
      osLight:    BuildLight(FSections[s]);
      osObjects:  BuildObjects(FSections[s]);
      osAxes:     BuildAxes(FSections[s]);
      osWorldMap: BuildWorldMap(FSections[s]);
      osAutosave: BuildAutosave(FSections[s]);
      osUpdates:  BuildUpdates(FSections[s]);
      osTutorial: BuildTutorial(FSections[s]);
    end;
    AddSection(FSections[s], PANEL_WIDTH, FSections[s].FTop + 40);
  end;
end;

destructor Twnd_options.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  if Updater <> nil then
    Updater.OnChange := nil;
  inherited;
end;

procedure Twnd_options.BuildScreen(s: Twnd_section);
begin
  FFullScreen := TDarkCheck.Make(s.FBody, Tr('Full screen'), 2, s.FTop, COLUMN - 6, nil);
  FFullScreen.TabStop  := False;
  FFullScreen.OnChange := FullScreenClick;
  FFullKey := s.AddText('', PANEL_WIDTH - 120, s.FTop + 1, 100, OVERLAY_DIM);
  FFullKey.Alignment := taRightJustify;
  Inc(s.FTop, 24);
  s.AddText(Tr('Without the title bar: Alt+F4 closes the editor.'), 2, s.FTop, PANEL_WIDTH - 24, OVERLAY_DIM);
  Inc(s.FTop, 22);
end;

procedure Twnd_options.FullScreenClick(Sender: TObject);
begin
  GtaEditor.setfullscreen(FFullScreen.Checked);
  Application.QueueAsyncCall(ReturnFocus, 0);
end;

// Los que traiga el programa y los de su carpeta Languages (u_lang).
procedure Twnd_options.BuildLanguage(s: Twnd_section);
const
  IN_ROW = 3;
  W      = 101;
var
  found: TArray<TLanguage>;
  i: integer;
begin
  found := Languages;
  SetLength(FLanguages, Length(found));
  for i := 0 to High(found) do
  begin
    FLanguages[i] := s.AddChoice(found[i].name, 2 + (i mod IN_ROW) * (W + 4), W, LanguageClick);
    FLanguages[i].Tag := i;
    if (i mod IN_ROW = IN_ROW - 1) or (i = High(found)) then
      Inc(s.FTop, 27);
  end;
  FAboutLanguage := s.AddText('', 2, s.FTop + 3, 190, OVERLAY_DIM);
  FOpenAgain := s.AddChoice(Tr('Open again now'), PANEL_WIDTH - 138, 120, AgainClick);
  FOpenAgain.Hint     := Tr('Closes the editor and opens it again. Your map is kept, also what is not saved: choose "Continue Map".');
  FOpenAgain.ShowHint := True;
  Inc(s.FTop, 27);
  ShowLanguage;
end;

procedure Twnd_options.ShowLanguage;
var
  found: TArray<TLanguage>;
  i: integer;
  chosen: string;
begin
  found  := Languages;
  chosen := LanguageChosen;
  for i := 0 to High(found) do
    FSections[osLanguage].Mark_(FLanguages[i], SameText(found[i].code, chosen));
  FOpenAgain.Visible := SameText(chosen, LanguageNow) = False;
  if FOpenAgain.Visible then
    FAboutLanguage.Caption := Tr('Changes when you open it again.')
  else
    FAboutLanguage.Caption := Tr('The language of the editor.');
end;

procedure Twnd_options.LanguageClick(Sender: TObject);
begin
  ChooseLanguage(Languages[TLabel(Sender).Tag].code);
  ShowLanguage;
end;

procedure Twnd_options.AgainClick(Sender: TObject);
begin
  OpenAgain;
end;

procedure Twnd_options.BuildLoading(s: Twnd_section);
begin
  s.AddTitleButton(Tr('Streamed'), GtaEditor.SpeedButton2Click);
  s.AddSlider(Tr('LOD Distance Factor (more = less LODs)'), GtaEditor.lodaggresivity, True);
  s.AddSlider(Tr('Draw Distance (more = slower)'), GtaEditor.drawdistance, True);
  s.AddSlider(Tr('Stream (objects/frame)'), GtaEditor.streamlimit, True);
  s.AddBox(GtaEditor.box_tex, Tr('Load Textures'), 0);
  s.AddBox(GtaEditor.cb_showlod, Tr('Show All Lods'), COLUMN);
  Inc(s.FTop, 24);
  s.AddBox(GtaEditor.cb_cullzones, Tr('CULL zones'), 0);
  Inc(s.FTop, 28);
end;

procedure Twnd_options.BuildWater(s: Twnd_section);

  procedure Channel(const name: string; bar: TTrackbar_32);
  begin
    s.AddText(name, 6, s.FTop, 12, OVERLAY_DIM);
    s.PlaceBar(bar, 20, s.FTop, 0);
    Inc(s.FTop, 20);
  end;

begin
  s.AddText(Tr('Water Color'), 2, s.FTop, 200, OVERLAY_TEXT);
  FSwatch := TPanel.Create(Self);
  FSwatch.Parent     := s.FBody;
  FSwatch.BevelOuter := bvNone;
  FSwatch.SetBounds(PANEL_WIDTH - 60, s.FTop, 40, 14);
  Inc(s.FTop, 18);
  Channel('R', GtaEditor.waterr);
  Channel('G', GtaEditor.waterg);
  Channel('B', GtaEditor.waterb);
  Inc(s.FTop, 6);
  s.AddSlider(Tr('Water Transparency'), GtaEditor.watera, True);
  s.AddSlider(Tr('Water Speed'), GtaEditor.Trackbar_321, False);
  s.AddBox(GtaEditor.btn_animatewater, Tr('Animated water'), 0);
  s.AddBox(GtaEditor.CheckBox2, Tr('Solid water'), COLUMN);
  Inc(s.FTop, 28);
end;

procedure Twnd_options.BuildLight(s: Twnd_section);
const
  VALUE_X = 86;
  VALUE_W = 196;

  // Un valor entre dos flechas; su Tag dice a GameLightClick que cambian.
  function Stepper(const text: string; tag: integer): TLabel;
  begin
    s.AddText(text, 6, s.FTop + 3, 50, OVERLAY_DIM);
    s.AddChoice('<', VALUE_X - 26, 22, GameLightClick).Tag := -tag;
    s.AddChoice('>', VALUE_X + VALUE_W + 4, 22, GameLightClick).Tag := tag;
    Result := s.AddText('', VALUE_X, s.FTop + 3, VALUE_W, OVERLAY_TEXT);
    Result.Alignment := taCenter;
    Inc(s.FTop, 25);
  end;

begin
  FGameLight := s.AddChoice(Tr('Light of the game'), 2, 124, GameLightClick);
  FPrelight  := s.AddChoice(Tr('Walls with Prelight Fix'), 130, 160, GameLightClick);
  FPrelight.Tag := 1;
  Inc(s.FTop, 27);
  FInside := s.AddChoice(Tr('Faint parts, as in interiors'), 2, 180, GameLightClick);
  FInside.Tag := 4;
  Inc(s.FTop, 27);
  FWeather := Stepper(Tr('Weather'), 2);
  FHour    := Stepper(Tr('Hour'), 3);
  Inc(s.FTop, 5);
  s.AddBox(GtaEditor.cb_effects, Tr('Particles animation'), 0);
  s.AddBox(GtaEditor.cb_objanim, Tr('Object animation'), COLUMN);
  Inc(s.FTop, 24);
  s.AddBox(GtaEditor.cb_lights, Tr('Lamps: glow and light around them'), 0);
  Inc(s.FTop, 24);
  s.AddBox(GtaEditor.cb_realrendering, Tr('Correct Alpha mode (slower, prettier)'), 0);
  Inc(s.FTop, 30);
  s.AddText(Tr('Without the light of the game:'), 2, s.FTop, 300, OVERLAY_DIM);
  Inc(s.FTop, 20);
  s.AddBox(GtaEditor.cb_ambient, Tr('Ambient Lighting'), 0);
  s.PlaceBar(GtaEditor.Trackbar_322, COLUMN, s.FTop, 0);
  Inc(s.FTop, 24);
  s.AddBox(GtaEditor.cb_mode_nolighting, Tr('No vertex lighting'), 0);
  s.AddBox(GtaEditor.cb_nvc, Tr('Night Colors Mode'), COLUMN);
  Inc(s.FTop, 28);
end;

procedure Twnd_options.BuildObjects(s: Twnd_section);
const
  // texto y ancho de cada boton
  HITBOX_TEXT: array[THitboxMode] of string = {tr} ('Off', 'Selected', 'Selected + hover', 'Always');
  HITBOX_WIDTH: array[THitboxMode] of integer = (44, 72, 116, 66);
  NAMES_TEXT: array[TGroupNames] of string = {tr} ('Near the mouse', 'Always', 'Off');
  NAMES_WIDTH: array[TGroupNames] of integer = (102, 60, 44);
var
  mode: THitboxMode;
  names: TGroupNames;
  x: integer;
begin
  s.AddHead(Tr('Show on objects'));
  FNotes  := s.AddChoice(Tr('Notes'), 2, 100, ShowClick);
  FStatic := s.AddChoice(Tr('Static objects'), 106, 102, ShowClick);
  FStatic.Tag := 1;
  FGroups := s.AddChoice(Tr('Group colors'), 212, 100, ShowClick);
  FGroups.Tag := 2;
  Inc(s.FTop, 32);
  s.AddHead(Tr('Group names'));
  x := 2;
  for names := Low(TGroupNames) to High(TGroupNames) do
  begin
    FNames[names] := s.AddChoice(Tr(NAMES_TEXT[names]), x, NAMES_WIDTH[names], NamesClick);
    FNames[names].Tag := Ord(names);
    x := x + NAMES_WIDTH[names] + 4;
  end;
  Inc(s.FTop, 32);
  s.AddHead(Tr('Hitbox'));
  x := 2;
  for mode := Low(THitboxMode) to High(THitboxMode) do
  begin
    FHitbox[mode] := s.AddChoice(Tr(HITBOX_TEXT[mode]), x, HITBOX_WIDTH[mode], HitboxClick);
    FHitbox[mode].Tag := Ord(mode);
    x := x + HITBOX_WIDTH[mode] + 4;
  end;
  Inc(s.FTop, 32);
  s.AddHead(Tr('Collisions of the game map'));
  s.AddBox(GtaEditor.cb_showcoll, Tr('Show colls'), 0);
  s.AddBox(GtaEditor.cb_wire, Tr('Wireframe colls'), COLUMN);
  Inc(s.FTop, 28);
end;

procedure Twnd_options.BuildAxes(s: Twnd_section);
const
  RULER_TEXT: array[TRulerMode] of string = {tr} ('Off', 'While moving', 'Always');
  RULER_WIDTH: array[TRulerMode] of integer = (44, 88, 60);
  PART_TEXT: array[TRulerPart] of string = {tr} ('Distance', 'Height', 'Lines', 'Spacing', 'Angle', 'Moving', 'Turning');
  PART_WIDTH: array[TRulerPart] of integer = (68, 56, 50, 64, 54, 62, 62);
  PART_HINT: array[TRulerPart] of string = {tr} (
    'The free space on each side',
    'The free space down to the ground',
    'When its center or an edge lines up with another object, or almost',
    'When it repeats the gap between two equal objects',
    'While turning, the degrees to the nearest object',
    'What you move lines up when it passes near. Ctrl releases it',
    'What you turn lines up with the nearest objects. Ctrl releases it');

  procedure Parts(first, last: TRulerPart);
  var
    part: TRulerPart;
    x: integer;
  begin
    x := 2;
    for part := first to last do
    begin
      FRulerParts[part] := s.AddChoice(Tr(PART_TEXT[part]), x, PART_WIDTH[part], PartClick);
      FRulerParts[part].Tag         := Ord(part);
      FRulerParts[part].OnMouseDown := PartDown;
      FRulerParts[part].Hint        := Tr(PART_HINT[part]);
      FRulerParts[part].ShowHint    := True;
      x := x + PART_WIDTH[part] + 4;
    end;
  end;

var
  mode: TRulerMode;
  x: integer;
begin
  s.AddBox(GtaEditor.cb_axisfollow, Tr('Axis follows view'), 0);
  Inc(s.FTop, 30);
  s.AddHead(Tr('Ruler'));
  x := 2;
  for mode := Low(TRulerMode) to High(TRulerMode) do
  begin
    FRuler[mode] := s.AddChoice(Tr(RULER_TEXT[mode]), x, RULER_WIDTH[mode], RulerClick);
    FRuler[mode].Tag := Ord(mode);
    x := x + RULER_WIDTH[mode] + 4;
  end;
  Inc(s.FTop, 29);
  s.AddText(Tr('Right-click: only that one'), 150, s.FTop, 160, OVERLAY_DIM);
  s.AddHead(Tr('Show on the ruler'));
  Parts(rpSides, rpAngle);
  Inc(s.FTop, 29);
  s.AddHead(Tr('Magnet of the ruler'));
  Parts(rpPullMove, rpPullTurn);
  Inc(s.FTop, 32);
end;

// El que se ve con la tecla M y al crear un mapa.
procedure Twnd_options.BuildWorldMap(s: Twnd_section);
const
  HINT_TEXT: array[TWorldMapStyle] of string = {tr} (
    'The map of the game',
    'The world of the game seen from above. It takes a while the first time');
var
  style: TWorldMapStyle;
begin
  for style := Low(TWorldMapStyle) to High(TWorldMapStyle) do
  begin
    FMaps[style] := s.AddChoice(Tr(STYLE_TEXT[style]), 2 + Ord(style) * 80, 76, MapClick);
    FMaps[style].Tag      := Ord(style);
    FMaps[style].Hint     := Tr(HINT_TEXT[style]);
    FMaps[style].ShowHint := True;
  end;
  Inc(s.FTop, 29);
end;

procedure Twnd_options.MapClick(Sender: TObject);
begin
  opt_worldmap := TWorldMapStyle(TLabel(Sender).Tag);
  ShowValues;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_options.BuildAutosave(s: Twnd_section);
const
  MINUTES: array[0..5] of integer = (0, 1, 2, 5, 10, 15);
var
  i: integer;
begin
  s.AddText(Tr('Minutes. It does not change the saved map.'), 2, s.FTop, 300, OVERLAY_DIM);
  Inc(s.FTop, 22);
  for i := 0 to High(FAutosave) do
  begin
    FAutosave[i] := s.AddChoice(IntToStr(MINUTES[i]), 2 + i * 42, 38, AutosaveClick);
    FAutosave[i].Tag := MINUTES[i];
  end;
  FAutosave[0].Caption := Tr('Off');
  FMinutes := TEdit.Create(Self);
  FMinutes.Parent      := s.FBody;
  FMinutes.NumbersOnly := True;
  FMinutes.MaxLength   := 3;
  FMinutes.TextHint    := Tr('Other');
  s.StyleField(FMinutes);
  FMinutes.SetBounds(256, s.FTop + 1, 56, 19);
  FMinutes.OnExit := MinutesDone;
  Inc(s.FTop, 31);
end;

procedure Twnd_options.Opening;
begin
  ShowValues;
end;

// Se guardan ya: si luego el programa falla, no se pierde el cambio.
procedure Twnd_options.Closed;
begin
  GtaEditor.saveeditorinfo;
end;

// Una barra se ha movido.
procedure Twnd_options.Refresh_(Sender: TObject);
var
  s: TSection;
begin
  for s := Low(TSection) to High(TSection) do
    if FSections[s] <> nil then
      FSections[s].ShowValues;
  if FSwatch <> nil then
    FSwatch.Color := RGBToColor(GtaEditor.waterr.Position, GtaEditor.waterg.Position, GtaEditor.waterb.Position);
end;

procedure Twnd_options.BoxChange(Sender: TObject);
begin
  if Sender = GtaEditor.cb_axisfollow then
    GtaEditor.axischanged;
  Refresh_(nil);
  Application.QueueAsyncCall(ReturnFocus, 0);
end;

// La luz del juego (u_gamelight). Tag: 0, usarla; 1, Prelight Fix; 4, GameInside; 2 y 3, clima y hora, con
// el signo de la flecha.
procedure Twnd_options.GameLightClick(Sender: TObject);
var
  step, count: integer;
begin
  if (Abs(TLabel(Sender).Tag) = 2) and (WeatherCount = 0) then
    exit;   // aun no se sabe donde esta el juego
  step  := Sign(TLabel(Sender).Tag);
  count := Max(1, WeatherCount);
  case Abs(TLabel(Sender).Tag) of
    0: opt_gamelight := not opt_gamelight;
    1: opt_prelightfix := not opt_prelightfix;
    2: opt_weather := (Min(opt_weather, count - 1) + step + count) mod count;
    3: opt_hour := (opt_hour + step + 24) mod 24;
    4: opt_inside := not opt_inside;
  end;
  if (Abs(TLabel(Sender).Tag) in [2, 4]) = False then
    GtaEditor.reloadmodels;   // la luz propia va guardada en sus listas de dibujado
  ShowValues;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_options.BuildUpdates(s: Twnd_section);
begin
  s.AddText(Tr('You have version ') + CurrentVersion, 2, s.FTop, 180, OVERLAY_TEXT);
  Dec(s.FTop, 3);
  FUpdate := s.AddChoice(Tr('Check now'), PANEL_WIDTH - 118, 100, UpdateClick);
  Inc(s.FTop, 27);
  FUpdateText := s.AddText('', 2, s.FTop, PANEL_WIDTH - 24, OVERLAY_DIM);
  Inc(s.FTop, 22);
  FAutomatic := TDarkCheck.Make(s.FBody, Tr('Look for updates every 5 minutes'), 2, s.FTop, PANEL_WIDTH - 24, nil);
  FAutomatic.TabStop  := False;
  FAutomatic.Checked  := Updater.Automatic;
  FAutomatic.OnChange := UpdateAutomatic;
  Inc(s.FTop, 26);
  Updater.OnChange := UpdateChanged;
end;

procedure Twnd_options.BuildTutorial(s: Twnd_section);
begin
  FTutorial := TDarkCheck.Make(s.FBody, Tr('Tutorial mode'), 2, s.FTop, 154, nil);
  FTutorial.TabStop  := False;
  FTutorial.Checked  := Tutorial.Active;
  FTutorial.OnChange := TutorialClick;
  Dec(s.FTop, 2);
  FAgain := s.AddChoice(Tr('Show all again'), PANEL_WIDTH - 118, 100, TutorialAgain);
  Inc(s.FTop, 26);
  s.AddText(Tr('Explains each panel, and each button under the mouse.'), 2, s.FTop, PANEL_WIDTH - 24, OVERLAY_DIM);
  Inc(s.FTop, 22);
  Tutorial.OnChange := TutorialChanged;
  TutorialChanged(nil);
end;

procedure Twnd_options.TutorialClick(Sender: TObject);
begin
  Tutorial.Active := FTutorial.Checked;
end;

procedure Twnd_options.TutorialAgain(Sender: TObject);
begin
  Tutorial.ShowAgain;
end;

procedure Twnd_options.TutorialChanged(Sender: TObject);
begin
  FTutorial.Checked := Tutorial.Active;
  FAgain.Visible    := Tutorial.Active;
end;

procedure Twnd_options.UpdateClick(Sender: TObject);
begin
  if Updater.State = usAvailable then
    OpenUpdateWindow
  else
    Updater.Check;
end;

procedure Twnd_options.UpdateAutomatic(Sender: TObject);
begin
  Updater.Automatic := FAutomatic.Checked;
end;

procedure Twnd_options.UpdateChanged(Sender: TObject);
begin
  FUpdateText.Caption := Updater.Status;
  FUpdate.Caption     := Tr('Check now');
  if Updater.State = usAvailable then
    FUpdate.Caption := Tr('See it...');
end;

procedure Twnd_options.AutosaveClick(Sender: TObject);
begin
  SetAutosave(TLabel(Sender).Tag);
  ShowValues;
end;

procedure Twnd_options.MinutesDone(Sender: TObject);
begin
  if StrToIntDef(FMinutes.Text, autosave_minutes) <> autosave_minutes then
    SetAutosave(StrToInt(FMinutes.Text));
  ShowValues;
end;

// Lo que se ve sobre los objetos: 0, las notas; 1, si son estaticos (u_tags); 2, el color
// de su grupo (u_groups).
procedure Twnd_options.ShowClick(Sender: TObject);
begin
  case TLabel(Sender).Tag of
    0: opt_tagnotes := not opt_tagnotes;
    1: opt_tagstatic := not opt_tagstatic;
    2: opt_showgroups := not opt_showgroups;
  end;
  ShowValues;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_options.NamesClick(Sender: TObject);
begin
  opt_groupnames := TGroupNames(TLabel(Sender).Tag);
  ShowValues;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_options.HitboxClick(Sender: TObject);
begin
  opt_hitbox := THitboxMode(TLabel(Sender).Tag);
  ShowValues;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_options.RulerClick(Sender: TObject);
begin
  Ruler.Mode := TRulerMode(TLabel(Sender).Tag);
  ShowValues;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_options.PartClick(Sender: TObject);
begin
  Ruler.SwitchPart(TRulerPart(TLabel(Sender).Tag));
  ShowValues;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_options.PartDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if Button <> mbRight then
    exit;
  Ruler.OnlyPart(TRulerPart(TLabel(Sender).Tag));
  ShowValues;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_options.ShowValues;
var
  rule: TRulerMode;
  part: TRulerPart;
  mode: THitboxMode;
  names: TGroupNames;
  style: TWorldMapStyle;
  i: integer;
  other: boolean;
begin
  Refresh_(nil);
  UpdateChanged(nil);
  FFullScreen.Checked := FullScreen.Active;
  FFullKey.Caption    := HotkeyText(hkFullScreen);
  for style := Low(TWorldMapStyle) to High(TWorldMapStyle) do
    FSections[osWorldMap].Mark_(FMaps[style], style = opt_worldmap);
  for mode := Low(THitboxMode) to High(THitboxMode) do
    FSections[osObjects].Mark_(FHitbox[mode], mode = opt_hitbox);
  for names := Low(TGroupNames) to High(TGroupNames) do
    FSections[osObjects].Mark_(FNames[names], names = opt_groupnames);
  for rule := Low(TRulerMode) to High(TRulerMode) do
    FSections[osAxes].Mark_(FRuler[rule], rule = Ruler.Mode);
  for part := Low(TRulerPart) to High(TRulerPart) do
    FSections[osAxes].Mark_(FRulerParts[part], (part in Ruler.Parts) and (Ruler.Magnet or (part in RULER_SHOW)));
  FSections[osObjects].Mark_(FNotes, opt_tagnotes);
  FSections[osLight].Mark_(FGameLight, opt_gamelight);
  FSections[osLight].Mark_(FPrelight, opt_prelightfix);
  FSections[osLight].Mark_(FInside, opt_inside);
  PrepareGameLight(working_gta_dir);   // para saber los nombres
  FWeather.Caption := WeatherName(opt_weather);
  FHour.Caption    := Format('%d:00', [opt_hour]);
  FSections[osObjects].Mark_(FStatic, opt_tagstatic);
  FSections[osObjects].Mark_(FGroups, opt_showgroups);
  other := True;
  for i := 0 to High(FAutosave) do
  begin
    FSections[osAutosave].Mark_(FAutosave[i], FAutosave[i].Tag = autosave_minutes);
    other := other and (FAutosave[i].Tag <> autosave_minutes);
  end;
  FMinutes.Text := '';   // solo si no es ninguno de los botones
  if other then
    FMinutes.Text := IntToStr(autosave_minutes);
end;

// Las flechas vuelven al menu, no a la ultima barra tocada.
procedure Twnd_options.ReturnFocus(data: PtrInt);
begin
  if wnd_main.CanFocus then
    wnd_main.SetFocus;
end;

end.
