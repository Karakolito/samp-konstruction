{ Panel "Direction": hacia donde mira una de las piezas de un camino (TBrushKind.face). Lo abre
  "Direction", en su fila del panel "Path", y sale al lado. Lo que se cambia se ve al momento en
  la vista. Las cuentas estan en TPathMaker.LayRail.

  Para mirar a un punto hay que marcarlo: PathMaker.Aiming hace que el siguiente clic en la
  vista sea ese punto y no uno del camino. }
unit u_pathface;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType, u_overlay, u_theme, u_brush;

type
  Twnd_pathface = class(TOverlayPanel)
  private
    FKind: integer;              // en PathMaker.Kinds
    FBody: TPanel;
    FName, FAbout, FTurnName, FAction: TLabel;
    FModes: array[TFaceMode] of TLabel;
    FTurn: TEdit;
    FSteps: array[0..3] of TLabel;
    FAimed: boolean;             // se estaba marcando el punto
    FLoading: boolean;           // se pone al dia solo, no lo cambia la persona
    procedure Show_;
    procedure Changed;
    procedure ModeClick(Sender: TObject);
    procedure TurnChange(Sender: TObject);
    procedure TurnExit(Sender: TObject);
    procedure StepClick(Sender: TObject);
    procedure ActionClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open(kind: integer);     // si ya es esa, lo cierra
    procedure HidePanel; override;
    procedure Sync;                    // en cada imagen
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_pathface: Twnd_pathface;

// Lo que pone el boton que lo abre.
function FaceText(const face: TFacing): string;

implementation

uses
  u_edit, u_Objects, u_path, u_pathpanel;

const
  PANEL_W = 330;
  INNER   = PANEL_W - 16;
  HALF    = (INNER - 4) div 2;
  BODY_H  = 176;
  DEGREE  = #$C2#$B0;
  STEPS: array[0..3] of integer = (-90, -15, 15, 90);
  MODE_TEXT: array[TFaceMode] of string = {tr} ('Along the path', 'One direction', 'At a point', 'Random');
  ABOUT: array[TFaceMode] of string = {tr} (
    'Turns with the path, like the rest. "Turn" is added to it: 90 to look to one side.',
    'All of them face the same way on the map, whatever the path does.',
    'All of them look at a point you click on the map. If it is another side that faces it, use "Turn".',
    'Each one at a different angle. For trees, bushes or rocks.');

function Number(value: double): string;
begin
  Result := StringReplace(FormatFloat('0.###', value), DefaultFormatSettings.DecimalSeparator, '.', []);
end;

function FaceText(const face: TFacing): string;
begin
  case face.mode of
    fmFixed:  Result := Number(face.turn) + DEGREE;
    fmPoint:  Result := Tr('at a point');
    fmRandom: Result := Tr('random');
    else
      Result := Tr('path');
      if face.turn > 0 then
        Result := Result + ' +' + Number(face.turn) + DEGREE
      else if face.turn < 0 then
        Result := Result + ' ' + Number(face.turn) + DEGREE;
  end;
  Result := Tr('Direction: ') + Result;
end;

constructor Twnd_pathface.Create(AOwner: TComponent);
var
  mode: TFaceMode;
  i: integer;
begin
  inherited Create(AOwner);
  Title := Tr('Direction');
  FName := AddDetail;
  FKind := -1;

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  for mode := Low(mode) to High(mode) do
  begin
    FModes[mode] := MakeButton(FBody, Tr(MODE_TEXT[mode]), ModeClick);
    FModes[mode].Tag := Ord(mode);
    FModes[mode].SetBounds((Ord(mode) mod 2) * (HALF + 4), 6 + 27 * (Ord(mode) div 2), HALF, 23);
  end;

  FAbout := TLabel.Create(Self);
  FAbout.Parent     := FBody;
  FAbout.AutoSize   := False;
  FAbout.WordWrap   := True;
  FAbout.Font.Color := OVERLAY_DIM;
  FAbout.SetBounds(2, 66, INNER - 4, 34);

  FTurnName := TLabel.Create(Self);
  FTurnName.Parent     := FBody;
  FTurnName.Font.Color := OVERLAY_DIM;
  FTurnName.SetBounds(2, 110, 60, 16);
  FTurn := TEdit.Create(Self);
  FTurn.Parent := FBody;
  StyleField(FTurn);
  FTurn.MaxLength := 8;
  FTurn.SetBounds(64, 108, 56, 19);
  FTurn.OnChange := TurnChange;
  FTurn.OnExit   := TurnExit;
  for i := 0 to High(FSteps) do
  begin
    FSteps[i] := MakeButton(FBody, IntToStr(STEPS[i]), StepClick);
    if STEPS[i] > 0 then
      FSteps[i].Caption := '+' + FSteps[i].Caption;
    FSteps[i].Tag := i;
    FSteps[i].SetBounds(130 + i * 46, 107, 42, 21);
  end;

  FAction := MakeButton(FBody, '', ActionClick);
end;

procedure Twnd_pathface.Open(kind: integer);
begin
  if Visible and (kind = FKind) then
  begin
    HidePanel;
    exit;
  end;
  PathMaker.Aiming := -1;
  FAimed := False;
  FKind  := kind;
  FName.Caption := findIDE(PathMaker.Kinds[kind].id, False).ModelName;
  Show_;
  // al lado del panel "Path"; en una vista estrecha lo tapa, pero sale entero
  ShowOver(GtaEditor.GlPanel, Max(0, Min(wnd_path.Width + OVERLAY_GAP, GtaEditor.GlPanel.Width - PANEL_W - 2 * OVERLAY_GAP)),
    PANEL_W, BODY_H + 40);
end;

procedure Twnd_pathface.HidePanel;
begin
  if Visible = False then
    exit;
  PathMaker.Aiming := -1;
  inherited;
end;

procedure Twnd_pathface.Show_;
var
  mode, now_: TFaceMode;
  i: integer;
begin
  now_ := PathMaker.Kinds[FKind].face.mode;
  if PathMaker.Aiming >= 0 then
    now_ := fmPoint;
  for mode := Low(mode) to High(mode) do
    MarkButton(FModes[mode], mode = now_);
  FAbout.Caption := ABOUT[now_];
  FTurnName.Caption := Tr('Turn (') + DEGREE + ')';
  if now_ = fmFixed then
    FTurnName.Caption := Tr('Angle (') + DEGREE + ')';
  FTurnName.Visible := now_ <> fmRandom;
  FTurn.Visible     := now_ <> fmRandom;
  for i := 0 to High(FSteps) do
    FSteps[i].Visible := now_ <> fmRandom;
  FLoading := True;
  try
    if GtaEditor.ActiveControl <> FTurn then
      FTurn.Text := Number(PathMaker.Kinds[FKind].face.turn);
  finally
    FLoading := False;
  end;

  FAction.Visible := now_ in [fmPoint, fmRandom];
  MarkButton(FAction, PathMaker.Aiming >= 0);
  if now_ = fmRandom then
  begin
    FAction.Caption := Tr('Shuffle');
    FAction.SetBounds(0, 107, INNER, 23);
  end
  else
  begin
    FAction.SetBounds(0, 138, INNER, 23);
    if PathMaker.Aiming >= 0 then
      FAction.Caption := Tr('Click on the map where they should look')
    else
      FAction.Caption := Tr('Pick another point on the map');
  end;
end;

procedure Twnd_pathface.Changed;
begin
  Show_;
  wnd_path.ShowPieces;     // lo que pone su boton
  wnd_path.Changed;
end;

// El punto se marca en la vista: aqui se ve que ya esta.
procedure Twnd_pathface.Sync;
begin
  if (Visible = False) or (FAimed = (PathMaker.Aiming >= 0)) then
    exit;
  FAimed := PathMaker.Aiming >= 0;
  Changed;
end;

procedure Twnd_pathface.ModeClick(Sender: TObject);
var
  mode: TFaceMode;
begin
  GtaEditor.ActiveControl := GtaEditor.GlPanel;    // aplica lo que se estuviera escribiendo
  mode := TFaceMode(TControl(Sender).Tag);
  if (mode = fmPoint) and (PathMaker.Kinds[FKind].face.aimed = False) then
    PathMaker.Aiming := FKind      // lo sera cuando se marque
  else
  begin
    PathMaker.Aiming := -1;
    PathMaker.Kinds[FKind].face.mode := mode;
  end;
  FAimed := PathMaker.Aiming >= 0;
  Changed;
end;

procedure Twnd_pathface.TurnChange(Sender: TObject);
var
  value: double;
  dots: TFormatSettings;
begin
  if FLoading then
    exit;
  dots := DefaultFormatSettings;
  dots.DecimalSeparator := '.';
  if (TryStrToFloat(StringReplace(Trim(FTurn.Text), ',', '.', []), value, dots) = False) or IsNan(value) or (Abs(value) > 1E6) then
    exit;
  PathMaker.Kinds[FKind].face.turn := EnsureRange(value, -360, 360);
  PathMaker.Touch;
  wnd_path.ShowPieces;     // lo que pone su boton
end;

procedure Twnd_pathface.TurnExit(Sender: TObject);
begin
  FLoading := True;
  FTurn.Text := Number(PathMaker.Kinds[FKind].face.turn);
  FLoading := False;
  wnd_path.ShowPieces;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_pathface.StepClick(Sender: TObject);
begin
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
  with PathMaker.Kinds[FKind].face do
  begin
    turn := turn + STEPS[TControl(Sender).Tag];
    if turn > 180 then
      turn := turn - 360
    else if turn <= -180 then
      turn := turn + 360;
  end;
  Changed;
end;

procedure Twnd_pathface.ActionClick(Sender: TObject);
begin
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
  if (PathMaker.Aiming < 0) and (PathMaker.Kinds[FKind].face.mode = fmRandom) then
    Inc(PathMaker.Kinds[FKind].face.seed)
  else if PathMaker.Aiming >= 0 then
    PathMaker.Aiming := -1
  else
    PathMaker.Aiming := FKind;
  FAimed := PathMaker.Aiming >= 0;
  Changed;
end;

function Twnd_pathface.KeyPress_(key: word): boolean;
begin
  Result := (key = VK_RETURN) and (GtaEditor.ActiveControl = FTurn);
  if Result then
    GtaEditor.ActiveControl := GtaEditor.GlPanel;    // al salir del campo se aplica
end;

end.
