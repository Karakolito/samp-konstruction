{ Panel "Car Colors", que se abre con el icono del coche cuando hay un vehiculo
  seleccionado. Un clic en un color se lo pone a todos los vehiculos de la
  seleccion; "Random" (-1) deja que lo elija el servidor. }
unit u_carcolors;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, StdCtrls, ExtCtrls, u_overlay;

type
  Twnd_carcolors = class(TOverlayPanel)
  private
    FBody: TPanel;
    FGrids: array[1..2] of TPaintBox;   // color primario y secundario
    FTexts, FRandom: array[1..2] of TLabel;
    FColors: array[1..2] of integer;    // los del vehiculo activo
    procedure GridPaint(Sender: TObject);
    procedure GridDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure RandomClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    procedure HidePanel; override;
    // En cada imagen: muestra los colores del vehiculo activo si han cambiado.
    procedure Sync;
  end;

var
  wnd_carcolors: Twnd_carcolors;

implementation

uses
  u_edit;

const
  COLUMNS = 16;
  CELL    = 19;
  NAMES: array[1..2] of string = {tr} ('Primary', 'Secondary');

// Filas que ocupan los colores de carcols.dat.
function rowcount: integer;
begin
  Result := (city.colors.colorcount + COLUMNS - 1) div COLUMNS;
end;

constructor Twnd_carcolors.Create(AOwner: TComponent);
var
  k, y: integer;
begin
  inherited Create(AOwner);
  Title := Tr('Car Colors');

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  y := 6;
  for k := 1 to 2 do
  begin
    FColors[k] := -2; // ninguno: el primer Sync los rellena

    FTexts[k] := TLabel.Create(Self);
    FTexts[k].Parent := FBody;
    FTexts[k].SetBounds(2, y + 2, 150, 16);

    FRandom[k] := MakeButton(FBody, Tr('Random'), RandomClick);
    FRandom[k].Tag := k;
    FRandom[k].SetBounds(COLUMNS * CELL - 64, y, 64, 20);

    FGrids[k] := TPaintBox.Create(Self);
    FGrids[k].Parent := FBody;
    FGrids[k].Tag    := k;
    FGrids[k].Cursor := crHandPoint;
    FGrids[k].SetBounds(0, y + 26, COLUMNS * CELL, rowcount * CELL);
    FGrids[k].OnPaint     := GridPaint;
    FGrids[k].OnMouseDown := GridDown;
    y := y + 26 + rowcount * CELL + 14;
  end;
end;

procedure Twnd_carcolors.Open;
begin
  Sync;
  ShowOver(GtaEditor.GlPanel, 0, COLUMNS * CELL + 16, 24 + 16 + 6 + 2 * (26 + rowcount * CELL) + 14);
  GtaEditor.caricon.Active := True;
end;

procedure Twnd_carcolors.HidePanel;
begin
  inherited;
  GtaEditor.caricon.Active := False;
end;

procedure Twnd_carcolors.Sync;
var
  k, color: integer;
begin
  if GtaEditor.vehicleselected = False then
    exit;
  for k := 1 to 2 do
  begin
    if k = 1 then
      color := city.IPL[selipl].InstObjects[selitem].carcolor1
    else
      color := city.IPL[selipl].InstObjects[selitem].carcolor2;
    if color = FColors[k] then
      continue;
    FColors[k] := color;
    if color = -1 then
      FTexts[k].Caption := Tr(NAMES[k]) + Tr(': random')
    else
      FTexts[k].Caption := Tr(NAMES[k]) + ': ' + IntToStr(color);
    MarkButton(FRandom[k], color = -1);
    FGrids[k].Invalidate;
  end;
end;

procedure Twnd_carcolors.GridPaint(Sender: TObject);
var
  i, x, y, color: integer;
begin
  color := FColors[TPaintBox(Sender).Tag];
  with TPaintBox(Sender).Canvas do
  begin
    for i := 0 to city.colors.colorcount - 1 do
    begin
      x := (i mod COLUMNS) * CELL;
      y := (i div COLUMNS) * CELL;
      Brush.Color := city.colors.colors[i];
      FillRect(x + 1, y + 1, x + CELL - 1, y + CELL - 1);
    end;
    if (color < 0) or (color >= city.colors.colorcount) then
      exit;
    // el elegido, con un marco que se ve sobre cualquier color
    x := (color mod COLUMNS) * CELL;
    y := (color div COLUMNS) * CELL;
    Brush.Color := OVERLAY_MARK;
    FrameRect(x, y, x + CELL, y + CELL);
    FrameRect(x + 1, y + 1, x + CELL - 1, y + CELL - 1);
    Brush.Color := OVERLAY_BACK;
    FrameRect(x + 2, y + 2, x + CELL - 2, y + CELL - 2);
  end;
end;

procedure Twnd_carcolors.GridDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  color: integer;
begin
  if (Button <> mbLeft) or (X < 0) or (Y < 0) or (X >= COLUMNS * CELL) then
    exit;
  color := (Y div CELL) * COLUMNS + X div CELL;
  if color < city.colors.colorcount then
    GtaEditor.setcarcolor(TPaintBox(Sender).Tag, color);
end;

procedure Twnd_carcolors.RandomClick(Sender: TObject);
begin
  GtaEditor.setcarcolor(TLabel(Sender).Tag, -1);
end;

end.
