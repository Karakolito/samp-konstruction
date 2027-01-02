{ Panel "Object", que se abre con el icono de los ejes cuando hay algo
  seleccionado: ID, distancia de dibujado, coordenadas y rotacion del objeto
  activo, y botones para mover y girar poco a poco toda la seleccion.

  Un campo se aplica con Enter o al salir de el; Esc lo descarta. }
unit u_objectpanel;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType, LCLIntf, u_overlay;

type
  Twnd_object = class(TOverlayPanel)
  private
    FBody: TPanel;
    FName: TLabel;
    FId, FDistance, FPosition, FRotation: TEdit;
    FMoveStep, FTurnStep, FOffset: TEdit;
    FIpl, FItem: integer;        // objeto cuyos datos se muestran
    FCount: integer;             // y cuantos hay seleccionados
    function AddText(const text: string; x, y: integer; color: TColor): TLabel;
    function AddField(x, y, w: integer): TEdit;
    function AddAction(const text: string; x, y, w: integer; click: TNotifyEvent; action: integer = 0): TLabel;
    procedure Show_(field: TEdit; const value: string);
    procedure Apply(field: TEdit);
    procedure FieldExit(Sender: TObject);
    procedure IdClick(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure MoveClick(Sender: TObject);
    procedure TurnClick(Sender: TObject);
    procedure CameraClick(Sender: TObject);
    procedure OffsetClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    procedure HidePanel; override;
    function KeyPress_(key: word): boolean; override;
    // Vuelve a leer el objeto activo; respeta el campo que se este escribiendo.
    procedure Reload;
    // En cada imagen: lo relee si ha cambiado la seleccion.
    procedure Sync;
  end;

var
  wnd_object: Twnd_object;

implementation

uses
  u_edit, u_gllabel, u_Objects, u_prefabs, u_workaxes, u_gizmo;

const
  PANEL_WIDTH  = 330;
  PANEL_HEIGHT = 338;
  RIGHT_EDGE   = PANEL_WIDTH - 18;
  FIELDS_X     = 72;

constructor Twnd_object.Create(AOwner: TComponent);
const
  NAMES: array[0..2] of string = ('X', 'Y', 'Z');
  LESS  = '<';
  MORE  = '>';
  LOWER = #$E2#$96#$BC;   // flechas en UTF-8
  UPPER = #$E2#$96#$B2;
var
  k, x: integer;
begin
  inherited Create(AOwner);
  Title := Tr('Object');

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  FName := AddText('', 2, 6, OVERLAY_MARK);

  AddText('ID', 2, 31, OVERLAY_DIM);
  AddAction('<', FIELDS_X, 29, 24, IdClick, -1);
  FId := AddField(FIELDS_X + 28, 30, 48);
  AddAction('>', FIELDS_X + 80, 29, 24, IdClick, 1);
  AddText(Tr('Draw distance'), 184, 31, OVERLAY_DIM);
  FDistance := AddField(264, 30, RIGHT_EDGE - 264);

  AddText(Tr('Position'), 2, 58, OVERLAY_DIM);
  FPosition := AddField(FIELDS_X, 57, RIGHT_EDGE - FIELDS_X);
  AddText(Tr('Rotation'), 2, 83, OVERLAY_DIM);
  FRotation := AddField(FIELDS_X, 82, 184);
  AddAction(Tr('Reset'), 262, 81, RIGHT_EDGE - 262, ResetClick);

  AddText(Tr('Nudge'), 2, 116, OVERLAY_TEXT).Font.Style := [fsBold];
  AddText(Tr('Move'), 2, 140, OVERLAY_DIM);
  AddText(Tr('Rotate'), 2, 166, OVERLAY_DIM);
  for k := 0 to 2 do
  begin
    x := FIELDS_X + k * 82;
    AddText(NAMES[k], x, 140, OVERLAY_TEXT);
    AddText(NAMES[k], x, 166, OVERLAY_TEXT);
    if k = 2 then
    begin
      AddAction(LOWER, x + 14, 138, 28, MoveClick, -(k + 1));
      AddAction(UPPER, x + 45, 138, 28, MoveClick, k + 1);
    end
    else
    begin
      AddAction(LESS, x + 14, 138, 28, MoveClick, -(k + 1));
      AddAction(MORE, x + 45, 138, 28, MoveClick, k + 1);
    end;
    AddAction(LESS, x + 14, 164, 28, TurnClick, -(k + 1));
    AddAction(MORE, x + 45, 164, 28, TurnClick, k + 1);
  end;

  // hacia donde mira la camara: 0 adelante, 1 izquierda, 2 atras, 3 derecha
  AddText(Tr('By camera'), 2, 192, OVERLAY_DIM);
  AddAction(LESS, FIELDS_X + 14, 190, 28, CameraClick, 1);
  AddAction(UPPER, FIELDS_X + 45, 190, 28, CameraClick, 0);
  AddAction(LOWER, FIELDS_X + 76, 190, 28, CameraClick, 2);
  AddAction(MORE, FIELDS_X + 107, 190, 28, CameraClick, 3);

  AddText(Tr('Step'), 2, 219, OVERLAY_DIM);
  FMoveStep := AddField(FIELDS_X, 218, 60);
  AddText(Tr('units'), FIELDS_X + 66, 219, OVERLAY_DIM);
  FTurnStep := AddField(FIELDS_X + 114, 218, 60);
  AddText(Tr('degrees'), FIELDS_X + 180, 219, OVERLAY_DIM);

  AddText(Tr('Move by'), 2, 252, OVERLAY_DIM);
  FOffset := AddField(FIELDS_X, 251, 184);
  FOffset.TextHint := 'X, Y, Z';
  AddAction(Tr('Apply'), 262, 250, RIGHT_EDGE - 262, OffsetClick);
end;

function Twnd_object.AddText(const text: string; x, y: integer; color: TColor): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent     := FBody;
  Result.Caption    := text;
  Result.Font.Color := color;
  Result.SetBounds(x, y, 60, 16);
end;

function Twnd_object.AddField(x, y, w: integer): TEdit;
begin
  Result := TEdit.Create(Self);
  Result.Parent := FBody;
  StyleField(Result);
  Result.SetBounds(x, y, w, 19);
  Result.OnExit := FieldExit;
end;

function Twnd_object.AddAction(const text: string; x, y, w: integer; click: TNotifyEvent; action: integer): TLabel;
begin
  Result := MakeButton(FBody, text, click);
  Result.Tag := action;
  Result.SetBounds(x, y, w, 21);
end;

procedure Twnd_object.Open;
begin
  Reload;
  ShowOver(GtaEditor.GlPanel, 0, PANEL_WIDTH, PANEL_HEIGHT);
  GtaEditor.axisicon.Active := True;
end;

procedure Twnd_object.HidePanel;
begin
  // Esc descarta lo que se estaba escribiendo; cerrar de otro modo lo aplica
  if Visible and (GtaEditor.ActiveControl is TEdit) and HasFocus then
    if GetKeyState(VK_ESCAPE) < 0 then
      TEdit(GtaEditor.ActiveControl).Modified := False
    else
      Apply(TEdit(GtaEditor.ActiveControl));
  inherited;
  GtaEditor.axisicon.Active := False;
end;

function Twnd_object.KeyPress_(key: word): boolean;
begin
  Result := (key = VK_RETURN) and (GtaEditor.ActiveControl is TEdit);
  if Result = False then
    exit;
  if GtaEditor.ActiveControl = FOffset then
    OffsetClick(nil)
  else
    Apply(TEdit(GtaEditor.ActiveControl));
end;

procedure Twnd_object.FieldExit(Sender: TObject);
begin
  Apply(TEdit(Sender));
end;

procedure Twnd_object.Show_(field: TEdit; const value: string);
begin
  if field.Modified and field.Focused then
    exit;
  if field.Text <> value then
    field.Text := value;
  field.Modified := False;
end;

procedure Twnd_object.Reload;
var
  obj: TINST;
  count, which: integer;
  pose: TPose;
begin
  Show_(FMoveStep, FormatFloat('0.####', nudgemp));
  Show_(FTurnStep, FormatFloat('0.####', nudgerotmp));
  if GtaEditor.objectexists(selipl, selitem) = False then
    exit;

  FIpl  := selipl;
  FItem := selitem;
  obj   := city.IPL[FIpl].InstObjects[FItem];
  count := GtaEditor.lb_selection.Items.Count;
  FCount := count;
  which  := PrefabSelected;
  pose   := PoseOf(obj);
  FName.Caption := GtaEditor.selectionname(1, obj.id);
  if which > 0 then
  begin   // el sitio y el giro son los de todo el
    pose := GetPose(which);
    FName.Caption := GtaEditor.selectionname(count, obj.id);
    count := 1;
  end;
  if PieceSelected then
    FName.Caption := FName.Caption + Tr('  -  piece of ') + PlacedName(obj.prefab);
  if obj.added = False then
    FName.Caption := FName.Caption + Tr('  -  original map object, cannot be edited')
  else if count > 1 then
    FName.Caption := FName.Caption + Format(Tr('  -  %d selected'), [count]);

  Show_(FId, IntToStr(obj.id));
  Show_(FDistance, FormatFloat('0.####', obj.draw_distance));
  Show_(FPosition, Format('%.4f, %.4f, %.4f', [pose.pos[0], pose.pos[1], pose.pos[2]]));
  Show_(FRotation, Format('%.4f, %.4f, %.4f', [pose.rot[0], pose.rot[1], pose.rot[2]]));
  FId.ReadOnly       := (obj.added = False) or (which > 0);
  FDistance.ReadOnly := not obj.added;
  FPosition.ReadOnly := not obj.added;
  FRotation.ReadOnly := not obj.added;
end;

procedure Twnd_object.Sync;
begin
  if (FIpl <> selipl) or (FItem <> selitem) or (FCount <> GtaEditor.lb_selection.Items.Count) then
    Reload;
end;

// Pasa al objeto lo escrito en un campo. Si no vale, lo deja como estaba.
procedure Twnd_object.Apply(field: TEdit);
var
  v: array[0..2] of double;
  count, which, i, k: integer;
  obj: TINST;
  pose: TPose;
begin
  if (field.Modified = False) or (field = FOffset) then
    exit;
  field.Modified := False;
  count := ReadNumbers(field.Text, v);

  if (field = FMoveStep) or (field = FTurnStep) then
  begin
    if (count = 1) and (v[0] > 0) then
      if field = FMoveStep then
        nudgemp := v[0]
      else
        nudgerotmp := v[0];
    Reload;
    exit;
  end;

  if GtaEditor.objectexists(FIpl, FItem) = False then
    exit;
  obj := city.IPL[FIpl].InstObjects[FItem];
  if obj.added = False then
    exit;
  which := 0;
  if (FIpl = selipl) and (FItem = selitem) then
    which := PrefabSelected;

  if field = FId then
  begin
    if (count = 1) and (v[0] = Int(v[0])) and (v[0] >= 0) and (v[0] < 20000) and (findIDE(Round(v[0]), False) <> nil) then
      GtaEditor.changeobjectid(FIpl, FItem, Round(v[0]))
    else
      ShowToast(Tr('There is no object with that ID'));
  end
  else if field = FDistance then
  begin
    if (count = 1) and (v[0] >= 0) then
    begin
      GtaEditor.makeundogroup;
      GtaEditor.makeundo(FIpl, FItem, 1, 'edited');
      obj.draw_distance := v[0];
      if which > 0 then
        for i := 0 to High(city.IPL[FIpl].InstObjects) do
          if (city.IPL[FIpl].InstObjects[i].prefab = which) and (city.IPL[FIpl].InstObjects[i].deleted = False) then
          begin
            GtaEditor.makeundo(FIpl, i, 1, 'edited');
            city.IPL[FIpl].InstObjects[i].draw_distance := v[0];
          end;
      GtaEditor.makeundogroup;
    end;
  end
  else if count < 3 then
    ShowToast(Tr('Write three numbers: X, Y, Z'))
  else if which > 0 then
  begin
    pose := GetPose(which);
    for k := 0 to 2 do
      if field = FPosition then
        pose.pos[k] := v[k]
      else
        pose.rot[k] := v[k];
    GtaEditor.makeundogroup;
    SetPose(which, pose);
    GtaEditor.makeundogroup;
  end
  else
  begin
    GtaEditor.makeundogroup;
    GtaEditor.makeundo(FIpl, FItem, 1, 'edited');
    if field = FPosition then
    begin
      obj.Location[0] := v[0];
      obj.Location[1] := v[1];
      obj.Location[2] := v[2];
    end
    else
      obj.SetGTARotation(v[0], v[1], v[2]);
    GtaEditor.makeundogroup;
  end;
  Reload;
end;

// Al ID anterior o siguiente que exista en el juego.
procedure Twnd_object.IdClick(Sender: TObject);
var
  id, step: integer;
begin
  if GtaEditor.objectexists(selipl, selitem) = False then
    exit;
  if PrefabSelected > 0 then
  begin
    ShowToast(Tr('Unpack the prefab to change its objects'));
    exit;
  end;
  step := TLabel(Sender).Tag;
  id   := city.IPL[selipl].InstObjects[selitem].id + step;
  while (id >= 0) and (id < 20000) and (findIDE(id, False) = nil) do
    id := id + step;
  if (id >= 0) and (id < 20000) then
    GtaEditor.changeobjectid(selipl, selitem, id);
  FId.Modified := False;
  Reload;
end;

procedure Twnd_object.ResetClick(Sender: TObject);
begin
  FRotation.Text     := '0, 0, 0';
  FRotation.Modified := True;
  Apply(FRotation);
end;

procedure Twnd_object.MoveClick(Sender: TObject);
var
  d: TVec;
  action: integer;
begin
  FillChar(d, SizeOf(d), 0);
  action := TLabel(Sender).Tag;
  Apply(FMoveStep);
  d[Abs(action) - 1] := Sign(action) * nudgemp;
  d := FrameToMap(d);
  GtaEditor.nudgeselection(d[0], d[1], d[2], 0, 0, 0);
end;

procedure Twnd_object.TurnClick(Sender: TObject);
var
  d: array[0..2] of single;
  action: integer;
begin
  FillChar(d, SizeOf(d), 0);
  action := TLabel(Sender).Tag;
  Apply(FTurnStep);
  d[Abs(action) - 1] := Sign(action) * nudgerotmp;
  GtaEditor.nudgeselection(0, 0, 0, d[0], d[1], d[2]);
end;

procedure Twnd_object.CameraClick(Sender: TObject);
var
  heading: double;
begin
  Apply(FMoveStep);
  heading := Camera.getheading + TLabel(Sender).Tag * Pi / 2;
  GtaEditor.nudgeselection(Cos(heading) * nudgemp, Sin(heading) * nudgemp, 0, 0, 0, 0);
end;

procedure Twnd_object.OffsetClick(Sender: TObject);
var
  v: TVec;
begin
  if ReadNumbers(FOffset.Text, v) = 3 then
  begin
    v := FrameToMap(v);
    GtaEditor.nudgeselection(v[0], v[1], v[2], 0, 0, 0);
  end
  else
    ShowToast(Tr('Write three numbers: X, Y, Z'));
end;

end.
