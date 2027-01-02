{ Panel "Axes", que se abre con el boton "Axes" que hay junto a "Menu": el angulo de los ejes de
  trabajo (u_workaxes), escrito, tomado de un borde de la vista, de una linea o de lo seleccionado.

  Un campo se aplica con Enter o al salir de el. }
unit u_axespanel;

{$mode delphi}

interface

uses
  u_lang, Windows, Classes, SysUtils, Controls, StdCtrls, ExtCtrls, LCLType, u_overlay, u_theme;

type
  Twnd_axes = class(TOverlayPanel)
  private
    FBody: TPanel;
    FOn, FSlope: TDarkCheck;
    FAngle, FTilt: TEdit;
    FPick: TLabel;
    FHint: TLabel;
    FPicking: boolean;          // como esta marcado FPick
    FLoading: boolean;
    procedure Text(const caption_: string; x, y: integer);
    function AddField(x, y, w: integer; const hint_: string): TEdit;
    procedure Show_(field: TEdit; const value: string);
    procedure Apply(field: TEdit);
    procedure FieldExit(Sender: TObject);
    procedure OnChange_(Sender: TObject);
    procedure SlopeChange(Sender: TObject);
    procedure StepClick(Sender: TObject);
    procedure PickClick(Sender: TObject);
    procedure LikeClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    procedure HidePanel; override;
    function KeyPress_(key: word): boolean; override;
    procedure Sync;             // en cada imagen
  end;

var
  wnd_axes: Twnd_axes;

implementation

uses
  u_edit, u_gllabel, u_hotkeys, u_pivot, u_snap, u_workaxes;

const
  PANEL_WIDTH  = 300;
  PANEL_HEIGHT = 248;
  PANEL_TOP    = OVERLAY_GAP + MENU_H + 66;   // debajo de "Menu", de los FPS y del sitio
  INNER        = PANEL_WIDTH - 16;
  FIELDS_X     = 62;
  STEPS: array[0..3] of double = (-1, -0.1, 0.1, 1);
  STEP_TEXTS: array[0..3] of string = ('-1', '-0.1', '+0.1', '+1');

constructor Twnd_axes.Create(AOwner: TComponent);
const
  STEP_W = 36;
var
  i: integer;
  button: TLabel;
begin
  inherited Create(AOwner);
  Title := Tr('Axes');
  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  FOn := TDarkCheck.Make(FBody, Tr('Use these axes instead of the map''s'), 2, 6, INNER - 4, OnChange_);

  Text(Tr('Angle'), 2, 37);
  FAngle := AddField(FIELDS_X, 36, 62, Tr('Degrees around Z, like the rotation of an object'));
  for i := 0 to High(STEPS) do
  begin
    button := MakeButton(FBody, STEP_TEXTS[i], StepClick);
    button.Tag := i;
    button.SetBounds(INNER - (4 - i) * (STEP_W + 3) + 3, 35, STEP_W, 21);
  end;
  Text(Tr('Tilt X, Y'), 2, 63);
  FTilt := AddField(FIELDS_X, 62, 100, Tr('For something built on a slope. 0, 0 is level'));

  FPick := MakeButton(FBody, Tr('Pick it in the view'), PickClick);
  FPick.SetBounds(0, 91, INNER, 23);
  button := MakeButton(FBody, Tr('Same angle as the selected object'), LikeClick);
  button.SetBounds(0, 118, INNER, 23);
  FSlope := TDarkCheck.Make(FBody, Tr('Take the slope too'), 2, 147, INNER - 4, SlopeChange);
  FSlope.Hint     := Tr('For those two buttons. Without it the axes stay level');
  FSlope.ShowHint := True;

  FHint := TLabel.Create(Self);
  FHint.Parent     := FBody;
  FHint.AutoSize   := False;
  FHint.WordWrap   := True;
  FHint.Font.Color := OVERLAY_DIM;
  FHint.SetBounds(2, 172, INNER - 4, 34);
end;

procedure Twnd_axes.Text(const caption_: string; x, y: integer);
begin
  with TLabel.Create(Self) do
  begin
    Parent     := FBody;
    Caption    := caption_;
    Font.Color := OVERLAY_DIM;
    SetBounds(x, y, 60, 16);
  end;
end;

function Twnd_axes.AddField(x, y, w: integer; const hint_: string): TEdit;
begin
  Result := TEdit.Create(Self);
  Result.Parent := FBody;
  StyleField(Result);
  Result.SetBounds(x, y, w, 19);
  Result.Hint     := hint_;
  Result.ShowHint := True;
  Result.OnExit   := FieldExit;
end;

procedure Twnd_axes.Open;
begin
  ShowAt(GtaEditor.GlPanel, OVERLAY_GAP, PANEL_TOP, PANEL_WIDTH, PANEL_HEIGHT);
  Sync;
end;

procedure Twnd_axes.HidePanel;
begin
  if Visible then
  begin
    AxisPicker.Cancel;
    // Esc descarta lo que se estaba escribiendo; cerrar de otro modo lo aplica
    if (GtaEditor.ActiveControl is TEdit) and HasFocus then
      if GetKeyState(VK_ESCAPE) < 0 then
        TEdit(GtaEditor.ActiveControl).Modified := False
      else
        Apply(TEdit(GtaEditor.ActiveControl));
  end;
  inherited HidePanel;
end;

function Twnd_axes.KeyPress_(key: word): boolean;
begin
  Result := (key = VK_RETURN) and (GtaEditor.ActiveControl is TEdit);
  if Result then
    Apply(TEdit(GtaEditor.ActiveControl));
end;

procedure Twnd_axes.FieldExit(Sender: TObject);
begin
  Apply(TEdit(Sender));
end;

procedure Twnd_axes.Show_(field: TEdit; const value: string);
begin
  if field.Modified and field.Focused then
    exit;
  if field.Text <> value then
    field.Text := value;
  field.Modified := False;
end;

procedure Twnd_axes.Sync;
var
  dots: TFormatSettings;
  text_: string;
begin
  if Visible = False then
    exit;
  dots := DefaultFormatSettings;
  dots.DecimalSeparator := '.';
  FLoading := True;
  try
    FOn.Checked    := WorkAxes.Active;
    FSlope.Checked := WorkAxes.Slope;
  finally
    FLoading := False;
  end;
  Show_(FAngle, FormatFloat('0.####', WorkAxes.Angle(2), dots));
  Show_(FTilt, FormatFloat('0.####', WorkAxes.Angle(0), dots) + ', ' + FormatFloat('0.####', WorkAxes.Angle(1), dots));
  if FPicking <> AxisPicker.Active then
  begin
    FPicking := AxisPicker.Active;
    MarkButton(FPick, FPicking);
  end;
  if AxisPicker.Active then
    text_ := Tr('Click the edge of a wall or a curb, or drag a line along what you are building.')
  else if Pivot.Active then
    text_ := Tr('There is a pivot now: the axes follow it until it is removed.')
  else
  begin
    text_ := Tr('Saved with the map.');
    if HotkeyText(hkAxes) <> '' then
      text_ := text_ + ' ' + HotkeyText(hkAxes) + Tr(' switches between these and the map''s.');
  end;
  if FHint.Caption <> text_ then
    FHint.Caption := text_;
end;

// Pasa a los ejes lo escrito en un campo. Si no vale, lo deja como estaba.
procedure Twnd_axes.Apply(field: TEdit);
var
  v: array[0..1] of double;
  count: integer;
begin
  if field.Modified = False then
    exit;
  field.Modified := False;
  count := ReadNumbers(field.Text, v);
  if (field = FAngle) and (count = 1) then
    GtaEditor.setaxes(WorkAxes.Angle(0), WorkAxes.Angle(1), v[0])
  else if (field = FTilt) and (count = 2) then
    GtaEditor.setaxes(v[0], v[1], WorkAxes.Angle(2))
  else if field = FAngle then
    ShowToast(Tr('Write one number, in degrees'))
  else
    ShowToast(Tr('Write two numbers: X, Y'));
  Sync;
end;

procedure Twnd_axes.OnChange_(Sender: TObject);
begin
  if FLoading then
    exit;
  if FOn.Checked then
    GtaEditor.setaxes(WorkAxes.Angle(0), WorkAxes.Angle(1), WorkAxes.Angle(2))
  else
    WorkAxes.Active := False;
end;

procedure Twnd_axes.SlopeChange(Sender: TObject);
begin
  if FLoading = False then
    WorkAxes.Slope := FSlope.Checked;
end;

procedure Twnd_axes.StepClick(Sender: TObject);
begin
  Apply(FAngle);
  GtaEditor.setaxes(WorkAxes.Angle(0), WorkAxes.Angle(1), WorkAxes.Angle(2) + STEPS[TLabel(Sender).Tag]);
end;

procedure Twnd_axes.PickClick(Sender: TObject);
begin
  if AxisPicker.Active then
    AxisPicker.Cancel
  else
    AxisPicker.Start;
end;

procedure Twnd_axes.LikeClick(Sender: TObject);
begin
  if GtaEditor.objectexists(selipl, selitem) = False then
  begin
    ShowToast(Tr('Select an object first'));
    exit;
  end;
  AxisPicker.Cancel;
  Pivot.Clear;
  WorkAxes.Like(UprightAxes(InstAxes(city.IPL[selipl].InstObjects[selitem])));
  ShowToast(Tr('Axes turned to ') + WorkAxes.Name);
end;

end.
