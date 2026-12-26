{ Panel "Group": nombre y color de un grupo (ver u_groups). Se abre con doble clic en su
  aro y sale a su lado. Los cambios se aplican al momento; Enter o Esc lo cierran. }
unit u_grouppanel;

{$mode delphi}

interface

uses
  Classes, SysUtils, Math, Graphics, Controls, StdCtrls, ExtCtrls, LCLType, u_overlay;

type
  Twnd_group = class(TOverlayPanel)
  private
    FBody: TPanel;
    FName, FHex: TEdit;
    FColors: TPaintBox;
    FAbout: TLabel;
    FId: integer;            // el grupo que se edita
    FLoading: boolean;
    FTaken: boolean;         // el nombre escrito no vale
    procedure SetColor_(color: longword);
    procedure NameChange(Sender: TObject);
    procedure HexChange(Sender: TObject);
    procedure ColorsPaint(Sender: TObject);
    procedure ColorsDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure GoClick(Sender: TObject);
    procedure UngroupClick(Sender: TObject);
    procedure DoneClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open(id: integer);
    procedure Sync;          // en cada imagen
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_group: Twnd_group;

procedure GoToGroup(id: integer);   // lleva la camara hasta el

implementation

uses
  u_edit, u_groups;

const
  PANEL_WIDTH  = 270;
  PANEL_HEIGHT = 206;
  INNER   = PANEL_WIDTH - 16;
  COLUMNS = 8;
  CELL    = 31;

constructor Twnd_group.Create(AOwner: TComponent);

  procedure AddText(const caption_: string; x, y: integer);
  begin
    with TLabel.Create(Self) do
    begin
      Parent     := FBody;
      Caption    := caption_;
      Font.Color := OVERLAY_DIM;
      SetBounds(x, y, 60, 16);
    end;
  end;

  function Field(x, y, w, length_: integer; change: TNotifyEvent): TEdit;
  begin
    Result := TEdit.Create(Self);
    Result.Parent := FBody;
    StyleField(Result);
    Result.MaxLength := length_;
    Result.SetBounds(x, y, w, 19);
    Result.OnChange := change;
  end;

begin
  inherited Create(AOwner);
  Title := 'Group';
  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  AddText('Name', 2, 9);
  FName := Field(52, 8, INNER - 54, GROUP_NAME_LENGTH, NameChange);
  FAbout := TLabel.Create(Self);
  FAbout.Parent := FBody;
  FAbout.SetBounds(52, 32, INNER - 54, 16);

  FColors := TPaintBox.Create(Self);
  FColors.Parent := FBody;
  FColors.Cursor := crHandPoint;
  FColors.SetBounds(2, 56, COLUMNS * CELL, 2 * 22);
  FColors.OnPaint     := ColorsPaint;
  FColors.OnMouseDown := ColorsDown;
  AddText('Hex', 2, 109);
  FHex := Field(52, 108, 70, 7, HexChange);

  MakeButton(FBody, 'Go to', GoClick).SetBounds(2, 138, 80, 22);
  MakeButton(FBody, 'Ungroup', UngroupClick).SetBounds(86, 138, 80, 22);
  MakeButton(FBody, 'Done', DoneClick).SetBounds(170, 138, INNER - 172, 22);
end;

procedure Twnd_group.Open(id: integer);
var
  view: TWinControl;
begin
  GtaEditor.closepanels(Self);
  FId      := id;
  FTaken   := False;
  FLoading := True;
  FName.Text := Groups[id - 1].name;
  FHex.Text  := IntToHex(Groups[id - 1].color, 6);
  FLoading := False;
  view   := GtaEditor.GlPanel;
  TopGap := EnsureRange(GroupY(id) - PANEL_HEIGHT div 2, OVERLAY_GAP, Max(OVERLAY_GAP, view.Height - PANEL_HEIGHT - OVERLAY_GAP));
  ShowOver(view, CHAIN_WIDTH, PANEL_WIDTH, PANEL_HEIGHT);
  Sync;
  FColors.Invalidate;
  FName.SetFocus;
  FName.SelectAll;
end;

procedure Twnd_group.Sync;
var
  about: string;
  color: TColor;
begin
  if LiveGroup(FId) = False then   // desagrupado, borrado o de otro mapa
  begin
    HidePanel;
    exit;
  end;
  about := Format('%d objects', [Groups[FId - 1].count]);
  if Groups[FId - 1].count = 1 then
    about := '1 object';
  color := OVERLAY_DIM;
  if FTaken then
  begin
    about := 'Another group has that name';
    if Trim(FName.Text) = '' then
      about := 'It needs a name';
    color := OVERLAY_MARK;
  end;
  if FAbout.Caption <> about then
    FAbout.Caption := about;
  if FAbout.Font.Color <> color then
    FAbout.Font.Color := color;
end;

procedure Twnd_group.NameChange(Sender: TObject);
begin
  if FLoading or (LiveGroup(FId) = False) then
    exit;
  FTaken := RenameGroup(FId, FName.Text) = False;
  GtaEditor.mapedited;
end;

procedure Twnd_group.SetColor_(color: longword);
begin
  Groups[FId - 1].color := color;
  GtaEditor.mapedited;
  FColors.Invalidate;
end;

procedure Twnd_group.HexChange(Sender: TObject);
var
  text: string;
  color: int64;
begin
  text := Trim(FHex.Text);
  if Copy(text, 1, 1) = '#' then
    Delete(text, 1, 1);
  if (FLoading = False) and LiveGroup(FId) and (Length(text) = 6) and TryStrToInt64('$' + text, color) then
    SetColor_(color);
end;

procedure Twnd_group.ColorsPaint(Sender: TObject);
var
  i, x, y: integer;
begin
  if FId > Length(Groups) then
    exit;
  with FColors.Canvas do
    for i := 0 to High(GROUP_COLORS) do
    begin
      x := (i mod COLUMNS) * CELL;
      y := (i div COLUMNS) * 22;
      if GROUP_COLORS[i] = Groups[FId - 1].color then
      begin
        Brush.Color := OVERLAY_TEXT;
        FillRect(x, y, x + CELL - 3, y + 19);
        Brush.Color := OVERLAY_BACK;
        FillRect(x + 1, y + 1, x + CELL - 4, y + 18);
      end;
      Brush.Color := RGBToColor(byte(GROUP_COLORS[i] shr 16), byte(GROUP_COLORS[i] shr 8), byte(GROUP_COLORS[i]));
      FillRect(x + 2, y + 2, x + CELL - 5, y + 17);
    end;
end;

procedure Twnd_group.ColorsDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  i: integer;
begin
  i := (Y div 22) * COLUMNS + X div CELL;
  if (Button <> mbLeft) or (InRange(i, 0, High(GROUP_COLORS)) = False) or (LiveGroup(FId) = False) then
    exit;
  FLoading  := True;
  FHex.Text := IntToHex(GROUP_COLORS[i], 6);
  FLoading  := False;
  SetColor_(GROUP_COLORS[i]);
end;

// Lleva la camara a donde se ve el grupo entero.
procedure GoToGroup(id: integer);
var
  i, k: integer;
  low_, high_: array[0..2] of double;
begin
  for k := 0 to 2 do
  begin
    low_[k]  := 1E9;
    high_[k] := -1E9;
  end;
  with city.IPL[High(city.IPL)] do
    for i := 0 to High(InstObjects) do
      if (InstObjects[i].group = id) and InstObjects[i].added and (InstObjects[i].deleted = False) then
        for k := 0 to 2 do
        begin
          low_[k]  := Min(low_[k], InstObjects[i].Location[k]);
          high_[k] := Max(high_[k], InstObjects[i].Location[k]);
        end;
  if low_[0] > high_[0] then
    exit;
  GtaEditor.lookat((low_[0] + high_[0]) / 2, (low_[1] + high_[1]) / 2, (low_[2] + high_[2]) / 2,
    EnsureRange(8 + Sqrt(Sqr(high_[0] - low_[0]) + Sqr(high_[1] - low_[1]) + Sqr(high_[2] - low_[2])), 10, 200));
end;

procedure Twnd_group.GoClick(Sender: TObject);
begin
  GoToGroup(FId);
end;

procedure Twnd_group.UngroupClick(Sender: TObject);
begin
  if LiveGroup(FId) then
    Ungroup(FId);
  HidePanel;
end;

procedure Twnd_group.DoneClick(Sender: TObject);
begin
  HidePanel;
end;

function Twnd_group.KeyPress_(key: word): boolean;
begin
  Result := key = VK_RETURN;
  if Result then
    HidePanel;
end;

end.
