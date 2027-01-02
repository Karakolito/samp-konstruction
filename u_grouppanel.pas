{ Panel "Group": nombre y color de un grupo (ver u_groups). Se abre con doble clic en su
  aro y sale a su lado. Los cambios se aplican al momento; Enter o Esc lo cierran.

  El boton de encima de la cadena lo abre con la lista de todos (ToggleGroupList): lo de
  abajo es entonces del grupo elegido en ella, y Enter pasa al siguiente. }
unit u_grouppanel;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, StdCtrls, ExtCtrls, LCLType, u_overlay;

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
    // la lista
    FAll: boolean;           // se ve
    FList: TPaintBox;
    FColorsOn: TLabel;
    FRows: array of integer; // sus grupos, como en GroupTree
    FFirst, FHover: integer; // la primera fila visible; la senalada, o -1
    FBar: boolean;           // se arrastra su barra
    FUngrouped: qword;       // cuando se pulso "Ungroup"
    FDrawn: string;          // lo dibujado, para no repetirlo en cada imagen
    procedure Load(id: integer);
    procedure Edit(id: integer);
    procedure SyncList;
    function VisibleRows: integer;
    procedure ScrollTo(row: integer);
    procedure ShowRow(id: integer);
    function Neighbour(step: integer): integer;
    procedure ListPaint(Sender: TObject);
    procedure ListDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ListMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure ListUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ListLeave(Sender: TObject);
    procedure ListWheel(delta: integer);
    procedure ColorsOnClick(Sender: TObject);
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
    procedure OpenAll;
    procedure HidePanel; override;
    procedure Sync;          // en cada imagen
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_group: Twnd_group;

procedure GoToGroup(id: integer);   // lleva la camara hasta el
procedure ToggleGroupList;          // abre o cierra la lista de todos

implementation

uses
  Windows, u_edit, u_groups, u_objtools;

const
  PANEL_WIDTH  = 270;
  PANEL_HEIGHT = 206;
  INNER   = PANEL_WIDTH - 16;
  COLUMNS = 8;
  CELL    = 31;

  ROW       = 24;
  MIN_ROWS  = 3;
  LIST_GAP  = 8;       // de la lista a lo de abajo
  BAR_WIDTH = 10;
  LOW_ROOM  = OBJTOOLS_HEIGHT + 2 * OVERLAY_GAP;   // "Object options", que sale debajo al seleccionar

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
  Title := Tr('Group');
  FColorsOn := AddButton(Tr('Show colors'), ColorsOnClick);
  FColorsOn.Width := 84;

  FList := TPaintBox.Create(Self);
  FList.Parent := Self;
  FList.Align  := alTop;
  FList.Top    := 24;       // debajo del titulo
  FList.Cursor := crHandPoint;
  FList.BorderSpacing.Bottom := LIST_GAP;
  FList.OnPaint      := ListPaint;
  FList.OnMouseDown  := ListDown;
  FList.OnMouseMove  := ListMove;
  FList.OnMouseUp    := ListUp;
  FList.OnMouseLeave := ListLeave;
  OnWheel := ListWheel;
  FHover  := -1;

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  AddText(Tr('Name'), 2, 9);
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

  MakeButton(FBody, Tr('Go to'), GoClick).SetBounds(2, 138, 80, 22);
  MakeButton(FBody, Tr('Ungroup'), UngroupClick).SetBounds(86, 138, 80, 22);
  MakeButton(FBody, Tr('Done'), DoneClick).SetBounds(170, 138, INNER - 172, 22);
end;

// Pasa a editar ese grupo.
procedure Twnd_group.Load(id: integer);
begin
  FId      := id;
  FTaken   := False;
  FLoading := True;
  FName.Text := Groups[id - 1].name;
  FHex.Text  := IntToHex(Groups[id - 1].color, 6);
  FLoading := False;
  FColors.Invalidate;
end;

// Lo mismo, y deja el nombre listo para escribir otro.
procedure Twnd_group.Edit(id: integer);
begin
  Load(id);
  Sync;
  ShowRow(id);
  FName.SetFocus;
  FName.SelectAll;
end;

procedure Twnd_group.Open(id: integer);
var
  view: TWinControl;
begin
  if Visible and FAll then
  begin
    Edit(id);
    exit;
  end;
  GtaEditor.closepanels(Self);
  FAll  := False;
  Title := Tr('Group');
  FList.Visible     := False;
  FColorsOn.Visible := False;
  FBody.Visible     := True;
  Load(id);
  view   := GtaEditor.GlPanel;
  TopGap := EnsureRange(GroupY(id) - PANEL_HEIGHT div 2, OVERLAY_GAP, Max(OVERLAY_GAP, view.Height - PANEL_HEIGHT - OVERLAY_GAP));
  ShowOver(view, CHAIN_WIDTH, PANEL_WIDTH, PANEL_HEIGHT);
  Edit(id);
end;

procedure Twnd_group.OpenAll;
const
  TOP = 2 * OVERLAY_GAP + OVERLAY_ICON;   // debajo de los iconos de la esquina
var
  i, h, first: integer;
  view: TWinControl;
begin
  HidePanel;
  GtaEditor.closepanels(Self);
  CountGroups(GtaEditor.lb_selection.Items);
  FAll   := True;
  FFirst := 0;
  FHover := -1;
  FDrawn := '';
  FId    := 0;
  grouplistopen := True;
  FList.Visible     := True;
  FColorsOn.Visible := True;
  MarkButton(FColorsOn, opt_showgroups);

  // se empieza por el que este seleccionado
  h     := 0;
  first := 0;
  for i := High(GroupTree) downto 0 do
    with GroupTree[i] do
    begin
      Inc(h);
      if (first = 0) or (Groups[id - 1].picked > 0) or (Groups[first - 1].picked = 0) then
        first := id;
    end;
  if GroupAction(i) = gaUngroup then   // si lo es justo uno, ese
    first := i;
  view   := GtaEditor.GlPanel;
  h      := PANEL_HEIGHT + LIST_GAP + Max(MIN_ROWS, h) * ROW;
  TopGap := Max(TOP, Min((view.Height - h) div 2, view.Height - LOW_ROOM - h));
  ShowOver(view, CHAIN_WIDTH, PANEL_WIDTH, h);
  if first > 0 then
    Edit(first)
  else
    Sync;
end;

procedure Twnd_group.HidePanel;
begin
  grouplistopen  := False;
  grouplisthover := 0;
  FBar := False;
  inherited;
end;

{ ---- La lista ---- }

function Twnd_group.VisibleRows: integer;
begin
  Result := Max(1, FList.Height div ROW);
end;

procedure Twnd_group.ScrollTo(row: integer);
begin
  FFirst := EnsureRange(row, 0, Max(0, Length(FRows) - VisibleRows));
end;

procedure Twnd_group.ShowRow(id: integer);
var
  i: integer;
begin
  for i := 0 to High(FRows) do
    if FRows[i] = id then
      ScrollTo(EnsureRange(FFirst, i - VisibleRows + 1, i));
end;

// El grupo que hay a step filas del que se edita, sin salirse de la lista.
function Twnd_group.Neighbour(step: integer): integer;
var
  i: integer;
begin
  Result := FId;
  for i := 0 to High(FRows) do
    if FRows[i] = FId then
      exit(FRows[EnsureRange(i + step, 0, High(FRows))]);
end;

// Pone al dia las filas y el alto; solo redibuja si algo ha cambiado.
procedure Twnd_group.SyncList;
var
  i, n, h, next: integer;
  drawn: string;
begin
  next := 0;     // el que ocupa el sitio de FId si ya no esta
  for i := 0 to High(FRows) do
    if FRows[i] = FId then
      next := i;
  n := Length(GroupTree);
  SetLength(FRows, n);
  for i := 0 to n - 1 do
    FRows[i] := GroupTree[i].id;
  if n > 0 then
    next := FRows[Min(next, n - 1)];

  h := GtaEditor.GlPanel.Height - TopGap - LOW_ROOM - PANEL_HEIGHT - LIST_GAP;
  h := EnsureRange(n, MIN_ROWS, Max(MIN_ROWS, h div ROW)) * ROW;
  if FList.Height <> h then
    FList.Height := h;
  h := h + PANEL_HEIGHT + LIST_GAP;
  if Height <> h then
    Height := h;
  ScrollTo(FFirst);

  if FBody.Visible <> (n > 0) then
    FBody.Visible := n > 0;
  if (LiveGroup(FId) = False) and (n > 0) then
  begin
    Load(next);
    ShowRow(next);
  end;

  grouplisthover := 0;
  if (FHover >= 0) and (FHover < n) then
    grouplisthover := FRows[FHover];

  drawn := Format(Tr('Groups (%d)'), [n]);
  if Title <> drawn then
    Title := drawn;
  drawn := Format('%d %d %d', [FId, FFirst, FHover]);
  for i := 0 to n - 1 do
    with Groups[FRows[i] - 1] do
      drawn := drawn + Format('|%d %d %d %d %d %s', [FRows[i], GroupTree[i].depth, color, count, picked, name]);
  if drawn = FDrawn then
    exit;
  FDrawn := drawn;
  FList.Invalidate;
end;

procedure Twnd_group.ListPaint(Sender: TObject);
const
  INDENT = 14;     // cada subgrupo, respecto al suyo
  K    = 4;        // los aros se dibujan mas grandes y se reducen, para suavizarlos
  SIDE = 18;

  // Como en la cadena: lleno si esta seleccionado entero; un punto, si lo esta en parte.
  procedure Ring(x, y: integer; color, back: TColor; const group: TGroup);
  var
    big: Graphics.TBitmap;

    procedure Circle(radius: double; fill: TColor);
    var
      a, b: integer;
    begin
      a := Round((SIDE / 2 - radius) * K);
      b := Round((SIDE / 2 + radius) * K);
      big.Canvas.Brush.Color := fill;
      big.Canvas.Pen.Color   := fill;
      big.Canvas.Ellipse(a, a, b, b);
    end;

  begin
    big := Graphics.TBitmap.Create;
    try
      big.PixelFormat := pf24bit;
      big.SetSize(SIDE * K, SIDE * K);
      big.Canvas.Brush.Color := back;
      big.Canvas.FillRect(0, 0, SIDE * K, SIDE * K);
      Circle(8, color);
      Circle(5.5, back);
      if group.picked = group.count then
        Circle(4, color)
      else if group.picked > 0 then
        Circle(2, color);
      SetStretchBltMode(FList.Canvas.Handle, HALFTONE);
      StretchBlt(FList.Canvas.Handle, x, y, SIDE, SIDE, big.Canvas.Handle, 0, 0, SIDE * K, SIDE * K, SRCCOPY);
    finally
      big.Free;
    end;
  end;

  procedure Text(const s: string; left, top, right: integer; flags: UINT);
  var
    wide: UnicodeString;
    area: TRect;
  begin
    wide := UTF8Decode(s);
    area := Classes.Rect(left, top, right, top + ROW);
    FList.Canvas.Brush.Style := bsClear;
    DrawTextW(FList.Canvas.Handle, PWideChar(wide), Length(wide), area, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or flags);
    FList.Canvas.Brush.Style := bsSolid;
  end;

var
  i, y, left_, right, number: integer;
  back: TColor;
begin
  with FList.Canvas do
  begin
    Font := Self.Font;
    Brush.Color := OVERLAY_BACK;
    FillRect(0, 0, FList.Width, FList.Height);
    if Length(FRows) = 0 then
    begin
      Font.Color := OVERLAY_DIM;
      Text(Tr('There are no groups in this map'), 2, 0, FList.Width, 0);
      exit;
    end;
    right := FList.Width;
    if Length(FRows) > VisibleRows then
    begin
      Dec(right, BAR_WIDTH);
      Brush.Color := OVERLAY_FIELD;
      FillRect(right + 4, 0, FList.Width, FList.Height);
      Brush.Color := OVERLAY_DIM;
      FillRect(right + 4, FFirst * FList.Height div Length(FRows), FList.Width, (FFirst + VisibleRows) * FList.Height div Length(FRows));
    end;
    for i := FFirst to Min(High(FRows), FFirst + VisibleRows - 1) do
    begin
      y    := (i - FFirst) * ROW;
      back := OVERLAY_BACK;
      if FRows[i] = FId then
        back := OVERLAY_LINE
      else if i = FHover then
        back := OVERLAY_HOVER;
      Brush.Color := back;
      FillRect(0, y, right, y + ROW - 1);
      with Groups[FRows[i] - 1] do
      begin
        left_ := 4 + Min(GroupTree[i].depth, 6) * INDENT;
        Ring(left_, y + 2, RGBToColor(byte(color shr 16), byte(color shr 8), byte(color)), back, Groups[FRows[i] - 1]);
        Font.Color := OVERLAY_DIM;
        number := TextWidth(IntToStr(count));
        Text(IntToStr(count), 30, y - 1, right - 8, DT_RIGHT);
        Font.Color := OVERLAY_TEXT;
        Text(name, left_ + 26, y - 1, right - 18 - number, DT_END_ELLIPSIS);
      end;
    end;
  end;
end;

procedure Twnd_group.ListDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  id: integer;
begin
  if Button <> mbLeft then
    exit;
  if (Length(FRows) > VisibleRows) and (X >= FList.Width - BAR_WIDTH) then
  begin
    FBar := True;
    ListMove(Sender, Shift, X, Y);
    exit;
  end;
  ListMove(Sender, Shift, X, Y);
  if (FHover < 0) or (LiveGroup(FRows[FHover]) = False) then
    exit;
  id := FRows[FHover];
  if ssDouble in Shift then
    GoToGroup(id)
  else if ssCtrl in Shift then
    ToggleGroup(id)
  else
    SelectGroup(id, False);
  Edit(id);
end;

procedure Twnd_group.ListMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
begin
  FHover := -1;
  if FBar then
    ScrollTo(Round(Y * Length(FRows) / FList.Height - VisibleRows / 2))
  else if (Y >= 0) and (Y < VisibleRows * ROW) and (FFirst + Y div ROW <= High(FRows)) and
    ((Length(FRows) <= VisibleRows) or (X < FList.Width - BAR_WIDTH)) then
    FHover := FFirst + Y div ROW;
end;

procedure Twnd_group.ListUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  FBar := False;
end;

procedure Twnd_group.ListLeave(Sender: TObject);
begin
  FHover := -1;
end;

procedure Twnd_group.ListWheel(delta: integer);
var
  pt: TPoint;
begin
  if FAll = False then
    exit;
  ScrollTo(FFirst - Sign(delta) * 2);
  // debajo del raton hay ahora otra fila
  pt := FList.ScreenToClient(Mouse.CursorPos);
  if PtInRect(FList.ClientRect, pt) then
    ListMove(FList, [], pt.x, pt.y);
end;

procedure Twnd_group.ColorsOnClick(Sender: TObject);
begin
  opt_showgroups := not opt_showgroups;   // la misma que "Group colors" en Editor Options
  MarkButton(FColorsOn, opt_showgroups);
  GtaEditor.saveeditorinfo;
end;

{ ---- El grupo ---- }

procedure Twnd_group.Sync;
var
  about: string;
  color: TColor;
begin
  if FAll then
    SyncList;
  if LiveGroup(FId) = False then   // desagrupado, borrado o de otro mapa
  begin
    if FAll = False then
      HidePanel;
    exit;
  end;
  about := Format(Tr('%d objects'), [Groups[FId - 1].count]);
  if Groups[FId - 1].count = 1 then
    about := Tr('1 object');
  color := OVERLAY_DIM;
  if FTaken then
  begin
    about := Tr('Another group has that name');
    if Trim(FName.Text) = '' then
      about := Tr('It needs a name');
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
      if InGroup(InstObjects[i], id) and InstObjects[i].added and (InstObjects[i].deleted = False) then
        for k := 0 to 2 do
        begin
          low_[k]  := Math.Min(low_[k], InstObjects[i].Location[k]);
          high_[k] := Math.Max(high_[k], InstObjects[i].Location[k]);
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
  // un doble clic no debe llevarse tambien el siguiente de la lista
  if FAll and (GetTickCount64 - FUngrouped <= GetDoubleClickTime) then
    exit;
  FUngrouped := GetTickCount64;
  if LiveGroup(FId) then
    Ungroup(FId);
  if FAll = False then   // en la lista se pasa al siguiente
    HidePanel;
end;

procedure Twnd_group.DoneClick(Sender: TObject);
begin
  HidePanel;
end;

function Twnd_group.KeyPress_(key: word): boolean;
begin
  Result := key = VK_RETURN;
  if FAll then
  begin
    Result := key in [VK_RETURN, VK_UP, VK_DOWN];
    if Result and LiveGroup(FId) then
      if key = VK_UP then
        Edit(Neighbour(-1))
      else
        Edit(Neighbour(1));
  end
  else if Result then
    HidePanel;
end;

procedure ToggleGroupList;
begin
  if wnd_group = nil then
    wnd_group := Twnd_group.Create(GtaEditor);
  if grouplistopen then
    wnd_group.HidePanel
  else
    wnd_group.OpenAll;
end;

end.
