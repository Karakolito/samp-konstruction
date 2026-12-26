{ Cuadro "Object options", en la esquina inferior derecha de la vista: posicion y rotacion
  del objeto activo (un clic las copia), el icono que abre su panel y acciones para lo
  seleccionado, sea uno o varios objetos. Sale solo mientras haya algo seleccionado y
  se aparta si otro panel ocupa ese sitio.

  Para otra accion: un AddOption mas en Create y, si estrena fila, sumar OPTION_ROW a
  OBJTOOLS_HEIGHT. }
unit u_objtools;

{$mode delphi}

interface

uses
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls, u_overlay, u_hotkeys;

const
  OBJTOOLS_WIDTH  = 314;
  OBJTOOLS_HEIGHT = 244;

type
  Twnd_objtools = class(TOverlayPanel)
  private
    FBody: TPanel;
    FName: TLabel;                 // junto al titulo
    FNote, FProps: TLabel;
    FGroup: TLabel;                // su texto dice lo que haria: ver GroupAction
    FPrefab: TLabel;               // crea o separa uno; solo cuando se puede
    FTurns: array[0..2] of TLabel; // uno por eje: X, Y, Z
    FKeys: array[0..2] of string;  // las que se han puesto en cada uno
    FHasNote, FIsStatic: boolean;  // como estan marcados esos dos botones
    procedure Put(control: TControl; x, y, w, h: integer);
    // column: 0 la fila entera, 1 la mitad izquierda, 2 la derecha.
    function AddOption(const text: string; row, column: integer; click: TNotifyEvent): TLabel;
    function Covered: boolean;
    procedure SwapClick(Sender: TObject);
    procedure NoteClick(Sender: TObject);
    procedure PropsClick(Sender: TObject);
    procedure TurnDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure NameTurns;
    procedure ResetClick(Sender: TObject);
    procedure BringClick(Sender: TObject);
    procedure GroupClick(Sender: TObject);
    procedure PrefabClick(Sender: TObject);
    procedure ShowGroup;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Sync(selected: boolean);   // en cada imagen
  end;

var
  wnd_objtools: Twnd_objtools;

implementation

uses
  u_edit, u_Objects, u_objprops, u_rawpos, u_gllabel, u_groups, u_prefabs;

const
  PANEL_WIDTH  = OBJTOOLS_WIDTH;
  PANEL_HEIGHT = OBJTOOLS_HEIGHT;
  TEXTS_TOP    = 2;
  TEXT_HEIGHT  = 22;
  OPTIONS_TOP  = 54;
  OPTION_ROW   = 27;
  TURN_ROW     = 2;    // la fila de los giros, mas alta: el eje y debajo sus teclas
  TURN_HEIGHT  = 37;

  // las teclas de cada boton: el giro de 90 y el de -90
  TURNS: array[0..2, 0..1] of THotkey = (
    (hkTurnXLeft, hkTurnXRight), (hkTurnYLeft, hkTurnYRight), (hkTurnLeft, hkTurnRight));

constructor Twnd_objtools.Create(AOwner: TComponent);
const
  THIRD = (PANEL_WIDTH - 16 - 8) div 3;
var
  i: integer;
begin
  inherited Create(AOwner);
  Title := 'Object options';
  Attach;

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  FName := AddDetail;

  Put(GtaEditor.coordstext, 0, TEXTS_TOP, PANEL_WIDTH - 22 - OVERLAY_ICON, TEXT_HEIGHT);
  Put(GtaEditor.rotationtext, 0, TEXTS_TOP + TEXT_HEIGHT + 2, PANEL_WIDTH - 22 - OVERLAY_ICON, TEXT_HEIGHT);
  Put(GtaEditor.axisicon, PANEL_WIDTH - 16 - OVERLAY_ICON, TEXTS_TOP + 5, OVERLAY_ICON, OVERLAY_ICON);

  AddOption('Swap for another object', 0, 0, SwapClick);
  FNote  := AddOption('Add note', 1, 1, NoteClick);
  FProps := AddOption('Properties', 1, 2, PropsClick);
  for i := 0 to 2 do
  begin
    FTurns[i] := AddOption('', TURN_ROW, 0, nil);
    FTurns[i].SetBounds(i * (THIRD + 4), FTurns[i].Top, THIRD, TURN_HEIGHT);
    FTurns[i].Tag           := i;
    FTurns[i].ShowAccelChar := False;
    FTurns[i].OnMouseDown   := TurnDown;
    FKeys[i] := '?';   // sin poner todavia
    FTurns[i].ShowHint      := True;
  end;
  AddOption('Reset rotation', 3, 1, ResetClick);
  AddOption('Bring to camera', 3, 2, BringClick);
  FGroup := AddOption('Group', 4, 0, GroupClick);
  FPrefab := AddOption('Create prefab', 4, 2, PrefabClick);
  FPrefab.Visible := False;
end;

procedure Twnd_objtools.Put(control: TControl; x, y, w, h: integer);
begin
  control.Parent := FBody;
  control.Cursor := crHandPoint;
  control.SetBounds(x, y, w, h);
end;

function Twnd_objtools.AddOption(const text: string; row, column: integer; click: TNotifyEvent): TLabel;
const
  FULL = PANEL_WIDTH - 16;
  HALF = (FULL - 4) div 2;
var
  y: integer;
begin
  y := OPTIONS_TOP + row * OPTION_ROW;
  if row > TURN_ROW then
    Inc(y, TURN_HEIGHT - 23);
  Result := MakeButton(FBody, text, click);
  Result.OnDblClick := nil;
  case column of
    0: Result.SetBounds(0, y, FULL, 23);
    1: Result.SetBounds(0, y, HALF, 23);
    2: Result.SetBounds(FULL - HALF, y, HALF, 23);
  end;
end;

// Si otro panel visible pisa la esquina.
function Twnd_objtools.Covered: boolean;
var
  i: integer;
  corner: TPoint;
  place, common: TRect;
  view: TWinControl;
begin
  Result := False;
  view   := GtaEditor.GlPanel;
  corner := GtaEditor.ScreenToClient(view.ClientToScreen(Point(view.Width, view.Height)));
  place  := Rect(corner.x - OVERLAY_GAP - PANEL_WIDTH, corner.y - OVERLAY_GAP - PANEL_HEIGHT, corner.x, corner.y);
  for i := 0 to GtaEditor.ControlCount - 1 do
    if (GtaEditor.Controls[i] is TOverlayPanel) and (GtaEditor.Controls[i] <> Self) and GtaEditor.Controls[i].Visible and
      IntersectRect(common, place, GtaEditor.Controls[i].BoundsRect) then
      exit(True);
end;

procedure Twnd_objtools.Sync(selected: boolean);
var
  text: string;
  which: integer;
  pose: TPose;
begin
  if (selected = False) or Covered then
  begin
    if Visible then
      HidePanel;
    exit;
  end;

  text := GtaEditor.selectionname(GtaEditor.lb_selection.Items.Count, city.IPL[selipl].InstObjects[selitem].id);
  if (GtaEditor.lb_selection.Items.Count = 1) and city.IPL[selipl].InstObjects[selitem].rawcar then
    text := 'raw position, ' + text;
  if FName.Caption <> text then
    FName.Caption := text;
  // de un prefab, el sitio y el giro de todo el
  which := PrefabSelected;
  if which > 0 then
    pose := GetPose(which)
  else
    pose := PoseOf(city.IPL[selipl].InstObjects[selitem]);
  with city.IPL[selipl].InstObjects[selitem] do
  begin
    GtaEditor.coordstext.Show_('Pos', Format('%0.4f, %0.4f, %0.4f', [pose.pos[0], pose.pos[1], pose.pos[2]]));
    GtaEditor.rotationtext.Show_('Rot', Format('%0.4f, %0.4f, %0.4f', [pose.rot[0], pose.rot[1], pose.rot[2]]));
    // en amarillo si el objeto ya tiene nota o alguna propiedad puesta
    if FHasNote <> (note <> '') then
    begin
      FHasNote := note <> '';
      MarkButton(FNote, FHasNote);
      if FHasNote then
        FNote.Caption := 'Edit note'
      else
        FNote.Caption := 'Add note';
    end;
    if FIsStatic <> isstatic then
    begin
      FIsStatic := isstatic;
      MarkButton(FProps, FIsStatic);
    end;
  end;
  ShowGroup;
  NameTurns;
  if Visible then
    exit;
  TopGap := Max(OVERLAY_GAP, GtaEditor.GlPanel.Height - PANEL_HEIGHT - OVERLAY_GAP);
  ShowOver(GtaEditor.GlPanel, 0, PANEL_WIDTH, PANEL_HEIGHT);
  Anchors := [akRight, akBottom];
end;

// Las dos teclas juntas, "Shift+Q/E", o las que haya: se pueden cambiar en "Controls".
function PairText(first, second: THotkey): string;
var
  a, b: string;
  i: integer;
begin
  a := HotkeyText(first);
  b := HotkeyText(second);
  if (a = '') or (b = '') then
    exit(a + b);
  i := Length(a) - 1;   // el ultimo signo puede ser la tecla
  while (i > 0) and (a[i] <> '+') do
    Dec(i);
  if (i > 0) and (Copy(a, 1, i) = Copy(b, 1, i)) and (Pos('+', Copy(b, i + 1, Length(b) - i - 1)) = 0) then
    Delete(b, 1, i);
  Result := a + '/' + b;
end;

// Lo que ocupa un texto; el lienzo del propio boton no sirve hasta que se ve.
function WidthOf(const text: string; font: TFont): integer;
var
  paper: TBitmap;
begin
  paper := TBitmap.Create;
  try
    paper.Canvas.Font := font;
    Result := paper.Canvas.TextWidth(text);
  finally
    paper.Free;
  end;
end;

procedure Twnd_objtools.NameTurns;
const
  AXES: array[0..2] of string = ('X', 'Y', 'Z');
var
  i: integer;
  text, keys: string;
begin
  for i := 0 to 2 do
  begin
    text := 'Turn ' + AXES[i];
    keys := PairText(TURNS[i, 0], TURNS[i, 1]);
    if FKeys[i] = keys then
      continue;
    FKeys[i] := keys;
    FTurns[i].Hint := Trim('Click: 90'#$C2#$B0'. Right-click: -90'#$C2#$B0'. ' + keys);
    if WidthOf(keys, FTurns[i].Font) > FTurns[i].Width - 6 then
      keys := '...';   // no caben: se ven dejando el raton encima
    if keys <> '' then
      text := text + LineEnding + keys;
    FTurns[i].Caption := text;
  end;
end;

// Al pulsar y no al soltar: asi dos clics seguidos son dos giros, tambien con el derecho.
procedure Twnd_objtools.TurnDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  case Button of
    mbLeft:  GtaEditor.turnbykey(TURNS[TLabel(Sender).Tag, 0]);
    mbRight: GtaEditor.turnbykey(TURNS[TLabel(Sender).Tag, 1]);
  end;
end;

procedure Twnd_objtools.ShowGroup;
var
  id: integer;
  text, second: string;
  color: TColor;
  action: TGroupAction;
  row: TRect;
begin
  color  := OVERLAY_TEXT;
  action := GroupAction(id);
  second := '';
  if PrefabSelected > 0 then
    second := 'Unpack prefab'
  else if action = gaUngroup then
    second := 'Create prefab';
  case action of
    gaGroup:   text := 'Group these objects';
    gaUngroup: text := 'Ungroup ' + Groups[id - 1].name;
    gaRemove:  text := 'Remove from ' + Groups[id - 1].name;
    gaAdd:     text := 'Add to ' + Groups[id - 1].name;
    else
    begin
      text  := 'Group';
      color := OVERLAY_DIM;   // hacen falta varios objetos
    end;
  end;
  if second <> '' then     // comparten la fila: no cabe el nombre
    case action of
      gaUngroup: text := 'Ungroup';
      gaRemove:  text := 'Remove from group';
    end;
  if FPrefab.Visible <> (second <> '') then
  begin
    FPrefab.Visible := second <> '';
    row := FPrefab.BoundsRect;
    if FPrefab.Visible then
      FGroup.Width := row.Right - row.Left
    else
      FGroup.Width := row.Right;
  end;
  if (second <> '') and (FPrefab.Caption <> second) then
    FPrefab.Caption := second;
  if FGroup.Caption <> text then
    FGroup.Caption := text;
  if FGroup.Font.Color <> color then
    FGroup.Font.Color := color;
end;

procedure Twnd_objtools.GroupClick(Sender: TObject);
begin
  GroupSelection;
end;

procedure Twnd_objtools.PrefabClick(Sender: TObject);
begin
  if PrefabSelected > 0 then
  begin
    Unpack(PrefabSelected);
    exit;
  end;
  if wnd_newprefab = nil then
    wnd_newprefab := Twnd_newprefab.Create(GtaEditor);
  wnd_newprefab.Open;
end;

procedure Twnd_objtools.SwapClick(Sender: TObject);
begin
  if PrefabPicked then
  begin
    ShowToast('Unpack the prefab to swap its objects');
    exit;
  end;
  if city.IPL[selipl].InstObjects[selitem].id = SKIN_ID then
  begin
    ShowToast('A raw position cannot be swapped');
    exit;
  end;
  // la de un vehiculo, solo por otro vehiculo
  GtaEditor.openobjfinder(True, IsRawPos(city.IPL[selipl].InstObjects[selitem]));
end;

procedure Twnd_objtools.NoteClick(Sender: TObject);
begin
  if wnd_objnote = nil then
    wnd_objnote := Twnd_objnote.Create(GtaEditor);
  wnd_objnote.Open;
end;

procedure Twnd_objtools.PropsClick(Sender: TObject);
begin
  if wnd_objprops = nil then
    wnd_objprops := Twnd_objprops.Create(GtaEditor);
  wnd_objprops.Toggle;
end;

procedure Twnd_objtools.BringClick(Sender: TObject);
begin
  GtaEditor.bringselection;
end;

procedure Twnd_objtools.ResetClick(Sender: TObject);
begin
  GtaEditor.resetrotation;
end;

end.
