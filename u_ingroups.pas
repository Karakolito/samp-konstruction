{ Panel "Groups of the selection", que se abre con "Groups..." en "Object options": todos los
  grupos del mapa, cada uno con sus subgrupos debajo, y una casilla que dice si lo
  seleccionado esta en el (un guion, si solo esta una parte). Un clic lo mete o lo saca.
  Al senalar una fila, sus objetos se ven con su color. Los grupos son de u_groups. }
unit u_ingroups;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, StdCtrls, ExtCtrls, u_overlay, u_objprops;

type
  Twnd_ingroups = class(TObjectBox)
  private
    FList: TPaintBox;
    FNew: TLabel;
    FFirst, FHover: integer;   // la primera fila visible; la senalada, o -1
    FDrawn: string;            // lo dibujado, para no repetirlo en cada imagen
    function VisibleRows: integer;
    procedure ListPaint(Sender: TObject);
    procedure ListDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ListMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure ListLeave(Sender: TObject);
    procedure ListWheel(delta: integer);
    procedure NewClick(Sender: TObject);
  protected
    procedure Load; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure HidePanel; override;
  end;

var
  wnd_ingroups: Twnd_ingroups;

implementation

uses
  Windows, u_edit, u_groups, u_gllabel, u_objtools;

const
  INNER     = OBJTOOLS_WIDTH - 16;
  ROW       = 22;
  MAX_ROWS  = 10;
  INDENT    = 14;
  BAR_WIDTH = 10;
  REST      = 92;     // del panel sin la lista

constructor Twnd_ingroups.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Title := Tr('Groups of the selection');
  FList := TPaintBox.Create(Self);
  FList.Parent := FBody;
  FList.Cursor := crHandPoint;
  FList.OnPaint      := ListPaint;
  FList.OnMouseDown  := ListDown;
  FList.OnMouseMove  := ListMove;
  FList.OnMouseLeave := ListLeave;
  OnWheel := ListWheel;
  FHover  := -1;
  FNew := MakeButton(FBody, Tr('New group with the selection'), NewClick);
end;

procedure Twnd_ingroups.HidePanel;
begin
  if Visible then
    grouplisthover := 0;
  FHover := -1;
  FDrawn := '';
  inherited HidePanel;
end;

function Twnd_ingroups.VisibleRows: integer;
begin
  Result := Max(1, FList.Height div ROW);
end;

// En cada imagen: el alto que piden los grupos que haya; solo redibuja si algo ha cambiado.
procedure Twnd_ingroups.Load;
var
  i, n, room: integer;
  drawn, about: string;
begin
  CountGroups(GtaEditor.lb_selection.Items);
  n    := Length(GroupTree);
  room := (GtaEditor.GlPanel.Height - OBJTOOLS_HEIGHT - 3 * OVERLAY_GAP - REST) div ROW;
  FHeight := REST + EnsureRange(n, 1, EnsureRange(room, 2, MAX_ROWS)) * ROW;
  if FList.Height <> FHeight - REST then
  begin
    FList.SetBounds(0, 4, INNER, FHeight - REST);
    FAbout.SetBounds(2, FList.Height + 9, INNER - 4, 16);
    FNew.SetBounds(0, FList.Height + 30, INNER, 23);
  end;
  if Visible and (Height <> FHeight) then
    SetBounds(Left, Top + Height - FHeight, Width, FHeight);   // crece hacia arriba
  FFirst := EnsureRange(FFirst, 0, Max(0, n - VisibleRows));
  if FHover >= n then
    FHover := -1;
  grouplisthover := 0;
  if FHover >= 0 then
    grouplisthover := GroupTree[FHover].id;

  about := Tr('Adding to a subgroup also adds to the group around it');
  if n = 0 then
    about := '';
  if FAbout.Caption <> about then
    FAbout.Caption := about;

  drawn := Format('%d %d %d', [FFirst, FHover, GtaEditor.lb_selection.Items.Count]);
  for i := 0 to n - 1 do
    with Groups[GroupTree[i].id - 1] do
      drawn := drawn + Format('|%d %d %d %d %d %s', [GroupTree[i].id, GroupTree[i].depth, color, count, picked, name]);
  if drawn = FDrawn then
    exit;
  FDrawn := drawn;
  FList.Invalidate;
end;

// Todo lo seleccionado esta en el.
function AllIn(id: integer): boolean;
var
  i: integer;
begin
  Result := False;
  if Groups[id - 1].picked = Groups[id - 1].count then
    Result := Groups[id - 1].picked = PickedObjectCount
  else
    for i := 0 to High(GroupsAround) do
      if GroupsAround[i] = id then
        exit(True);
end;

procedure Twnd_ingroups.ListPaint(Sender: TObject);
const
  BOX = 13;
var
  i, x, y, right_, number: integer;
  back: TColor;
  style: TTextStyle;
begin
  with FList.Canvas do
  begin
    Font := Self.Font;
    style := TextStyle;
    style.Layout      := tlCenter;
    style.SingleLine  := True;
    style.EndEllipsis := True;
    style.Clipping    := True;
    style.Opaque      := False;
    style.ShowPrefix  := False;
    Brush.Color := OVERLAY_BACK;
    FillRect(0, 0, FList.Width, FList.Height);
    if Length(GroupTree) = 0 then
    begin
      Font.Color := OVERLAY_DIM;
      TextRect(Classes.Rect(2, 0, FList.Width, ROW), 2, 0, Tr('There are no groups in this map yet'), style);
      exit;
    end;
    right_ := FList.Width;
    if Length(GroupTree) > VisibleRows then
    begin
      Dec(right_, BAR_WIDTH);
      Brush.Color := OVERLAY_FIELD;
      FillRect(right_ + 4, 0, FList.Width, FList.Height);
      Brush.Color := OVERLAY_DIM;
      FillRect(right_ + 4, FFirst * FList.Height div Length(GroupTree), FList.Width, (FFirst + VisibleRows) * FList.Height div Length(GroupTree));
    end;
    for i := FFirst to Min(High(GroupTree), FFirst + VisibleRows - 1) do
      with Groups[GroupTree[i].id - 1] do
      begin
        y    := (i - FFirst) * ROW;
        x    := 4 + Min(GroupTree[i].depth, 6) * INDENT;
        back := OVERLAY_BACK;
        if i = FHover then
          back := OVERLAY_HOVER;
        Brush.Color := back;
        FillRect(0, y, right_, y + ROW);
        // la casilla
        Brush.Color := OVERLAY_LINE;
        FillRect(x, y + 4, x + BOX, y + 4 + BOX);
        Brush.Color := OVERLAY_FIELD;
        FillRect(x + 1, y + 5, x + BOX - 1, y + 3 + BOX);
        Brush.Color := OVERLAY_MARK;
        if AllIn(GroupTree[i].id) then
          FillRect(x + 3, y + 7, x + BOX - 3, y + 1 + BOX)
        else if picked > 0 then
          FillRect(x + 3, y + 9, x + BOX - 3, y + 12);
        // su color, su nombre y cuantos son
        Inc(x, BOX + 7);
        Brush.Color := RGBToColor(byte(color shr 16), byte(color shr 8), byte(color));
        Pen.Color   := Brush.Color;
        Ellipse(x, y + 5, x + 12, y + 17);
        Brush.Color := back;
        Inc(x, 18);
        Font.Color := OVERLAY_DIM;
        number := TextWidth(IntToStr(count));
        TextRect(Classes.Rect(right_ - 8 - number, y, right_, y + ROW), right_ - 8 - number, y, IntToStr(count), style);
        Font.Color := OVERLAY_TEXT;
        TextRect(Classes.Rect(x, y, right_ - 16 - number, y + ROW), x, y, name, style);
      end;
  end;
end;

procedure Twnd_ingroups.ListMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
begin
  FHover := -1;
  if (Y >= 0) and (Y < VisibleRows * ROW) and (FFirst + Y div ROW <= High(GroupTree)) then
    FHover := FFirst + Y div ROW;
end;

procedure Twnd_ingroups.ListDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  id, count: integer;
begin
  ListMove(Sender, Shift, X, Y);
  if (Button <> mbLeft) or (FHover < 0) or PieceBlocked then
    exit;
  CountGroups(GtaEditor.lb_selection.Items);
  id := GroupTree[FHover].id;
  if AllIn(id) then
  begin
    count := PutInGroup(id, False);
    ShowToast(Format(Tr('%d removed from %s'), [count, Groups[id - 1].name]));
  end
  else
  begin
    count := PutInGroup(id, True);
    ShowToast(Format(Tr('%d added to %s'), [count, Groups[id - 1].name]));
  end;
end;

procedure Twnd_ingroups.ListLeave(Sender: TObject);
begin
  FHover := -1;
end;

procedure Twnd_ingroups.ListWheel(delta: integer);
var
  pt: TPoint;
begin
  FFirst := EnsureRange(FFirst - Sign(delta) * 2, 0, Max(0, Length(GroupTree) - VisibleRows));
  // debajo del raton hay ahora otra fila
  pt := FList.ScreenToClient(Mouse.CursorPos);
  if PtInRect(FList.ClientRect, pt) then
    ListMove(FList, [], pt.x, pt.y);
end;

procedure Twnd_ingroups.NewClick(Sender: TObject);
begin
  if PieceBlocked = False then
    GroupInNew;
end;

end.
