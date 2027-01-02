{ Panel "Brush", que se abre con el icono del pincel o la tecla X: tamano, fuerza y objetos del
  pincel (Painter, en u_brush). Se pinta mientras esta abierto. Cambia los ajustes al momento y
  los guarda con saveeditorinfo.

  "Keep adding while held" es Painter.KeepAdding, y el numero de al lado, Painter.Rate.

  "Group" elige en que grupo va lo pintado, y el de cada fila, el de ese objeto. Al pulsar
  cualquiera sale la misma lista (FDrop); FTarget dice para quien: BRUSH_ITSELF o el objeto.

  "Edit", en cada fila, abre lo demas de ese objeto (u_brushobject): textura, color, nota... En
  amarillo, si tiene algo puesto. Sale al lado y se cierra con este. La pestana "Saved brushes"
  son los pinceles guardados (u_savedbrushes).

  La lista de objetos ensena ROWS objetos a la vez; con mas, la rueda la recorre. }
unit u_brushpanel;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType,
  Trackbar_32, u_overlay, u_theme;

const
  ROWS = 6;

type
  TBrushSetting = (bsSize, bsStrength);

  TBrushRow = record
    back: TPanel;
    image: TPaintBox;
    name, less, more, remove, edit: TLabel;
    group: TPaintBox;
    amount: TEdit;
  end;

  Twnd_brush = class(TOverlayPanel)
  private
    FBars: array[TBrushSetting] of TTrackbar_32;
    FValues: array[TBrushSetting] of TEdit;
    FTurn, FSlope, FKeep: TDarkCheck;
    FRate: TEdit;            // objetos por segundo de FKeep
    FRows: array[0..ROWS - 1] of TBrushRow;
    FFirst: integer;         // el objeto de la primera fila
    FHead, FEmpty, FMore: TLabel;
    FShowing: boolean;       // se estan poniendo al dia, no los cambia la persona
    FTabs: TDarkTabs;
    FBody: TPanel;           // la primera pestana
    FGroup, FChoices: TPaintBox;   // el elegido, y la lista de todos
    FDrop: TPanel;
    FTarget: integer;              // para quien es la lista
    FGroups: array of integer;     // los que tiene, como Painter.Group
    FScroll, FHover: integer;      // el primero que se ve; el senalado, o -1
    FDrawn: string;                // lo dibujado, para no repetirlo en cada imagen
    procedure CloseDrop;
    procedure FillGroups;
    function BoxTarget(box: TObject): integer;
    function GroupOf(target: integer): integer;
    procedure DrawGroup(box: TPaintBox; group, y: integer; back: TColor);
    procedure GroupPaint(Sender: TObject);
    procedure GroupDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ChoicesPaint(Sender: TObject);
    procedure ChoicesDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ChoicesMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure ChoicesLeave(Sender: TObject);
    procedure ShowSettings;
    procedure SetSetting(setting: TBrushSetting; value: integer);
    procedure BarChange(Sender: TObject);
    procedure BarUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ReturnFocus(data: PtrInt);
    procedure ValueDone(Sender: TObject);
    procedure CheckChange(Sender: TObject);
    procedure RateDone(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure AddSelectedClick(Sender: TObject);
    procedure RowChanged;
    procedure SetAmount(row, value: integer);
    procedure StepClick(Sender: TObject);
    procedure AmountDone(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure TabChange(Sender: TObject);
    procedure PaintImage(Sender: TObject);
    procedure Scroll(delta: integer);
    procedure BackToView;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Open;
    procedure HidePanel; override;
    procedure Sync;          // en cada imagen: los grupos cambian desde otros sitios
    procedure ShowRows;      // la lista: tras cambiar algo de un objeto
    procedure Reload;        // todo: el pincel es otro
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_brush: Twnd_brush;

implementation

uses
  u_edit, u_Objects, u_objfinder, u_gllabel, u_groups, u_brush, u_brushobject, u_savedbrushes;

const
  PANEL_WIDTH = 330;
  LIST_TOP    = 228;
  GROUP_TOP   = 138;
  GROUP_LEFT  = 92;
  GROUP_W     = 220;
  GROUP_H     = 22;     // de cada uno en la lista
  MAX_CHOICES = 12;     // con mas, la rueda
  ROW_H       = 46;
  BRUSH_ITSELF = -1;
  BODY_H      = LIST_TOP + ROWS * ROW_H + 22;
  PANEL_H     = BODY_H + 74;
  BAR_STEPS   = 200;
  NEW_AMOUNT  = 5;
  GROUP_HINT  = {tr} 'The group for everything you paint, except the objects below that have their own';
  SETTING_TEXT: array[TBrushSetting] of string = {tr} ('Size', 'Strength %');
  SETTING_HINT: array[TBrushSetting] of string = {tr} (
    'Radius of the circle, in units of the game',
    'How much of the amounts below is placed. 100 places them whole in each circle; 50, half');
  SETTING_MIN: array[TBrushSetting] of integer = (MIN_RADIUS, 1);
  SETTING_MAX: array[TBrushSetting] of integer = (MAX_RADIUS, 100);

{ Twnd_brush }

constructor Twnd_brush.Create(AOwner: TComponent);
var
  setting: TBrushSetting;
  i, y: integer;

  function text(where: TWinControl; const caption_: string; x, y: integer; color: TColor): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent        := where;
    Result.ShowAccelChar := False;
    Result.Caption       := caption_;
    Result.Font.Color    := color;
    Result.SetBounds(x, y, 200, 16);
  end;

  function button(where: TWinControl; const caption_: string; x, y, w: integer; click: TNotifyEvent): TLabel;
  begin
    Result := MakeButton(where, caption_, click);
    Result.SetBounds(x, y, w, 21);
  end;

  function field(where: TWinControl; x, y: integer; done: TNotifyEvent): TEdit;
  begin
    Result := TEdit.Create(Self);
    Result.Parent := where;
    StyleField(Result);
    Result.NumbersOnly := True;
    Result.MaxLength   := 3;
    Result.OnExit      := done;
    Result.SetBounds(x, y, 48, 19);
  end;

begin
  inherited Create(AOwner);
  Title   := Tr('Brush');
  FTabs := TDarkTabs.Make(Self, 28, TabChange);
  FTabs.Add(Tr('Brush'));
  FTabs.Add(Tr('Saved brushes'));
  OnWheel := Scroll;

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.SetBounds(0, 80, PANEL_WIDTH - 16, BODY_H);   // debajo de las pestanas
  FBody.Align := alTop;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  text(FBody, Tr('Click or drag on the map to paint.'), 2, 6, OVERLAY_DIM);
  for setting := Low(TBrushSetting) to High(TBrushSetting) do
  begin
    y := 34 + Ord(setting) * 24;
    with text(FBody, Tr(SETTING_TEXT[setting]), 2, y, OVERLAY_DIM) do
    begin
      Hint     := Tr(SETTING_HINT[setting]);
      ShowHint := True;
    end;
    FBars[setting] := TTrackbar_32.Create(Self);
    FBars[setting].Parent := FBody;
    with FBars[setting] do
    begin
      Max       := BAR_STEPS;
      Tag       := Ord(setting);
      Hint      := Tr(SETTING_HINT[setting]);
      ShowHint  := True;
      SetBounds(92, y - 1, 166, 18);
      OnChange  := BarChange;
      OnMouseUp := BarUp;
    end;
    FValues[setting]     := field(FBody, 264, y - 2, ValueDone);
    FValues[setting].Tag := Ord(setting);
  end;

  FTurn := TDarkCheck.Make(FBody, Tr('Random turn'), 2, 86, 120, CheckChange);
  FTurn.Hint      := Tr('Each object faces a different way');
  FTurn.ShowHint  := True;
  FSlope := TDarkCheck.Make(FBody, Tr('Follow the slope'), 150, 86, 140, CheckChange);
  FSlope.Hint     := Tr('Objects lean with the ground, for rubbish or rocks. Without it they stand straight, for trees');
  FSlope.ShowHint := True;

  FKeep := TDarkCheck.Make(FBody, Tr('Keep adding while held'), 2, 110, 170, CheckChange);
  FKeep.Hint     := Tr('While the mouse button is down, more objects keep appearing inside the circle');
  FKeep.ShowHint := True;
  FRate := field(FBody, 190, 110, RateDone);
  FRate.MaxLength := 2;
  FRate.Width     := 38;
  FRate.Hint      := Format(Tr('How many objects are added each second, up to %d'), [MAX_RATE]);
  FRate.ShowHint  := True;
  text(FBody, Tr('per second'), 236, 112, OVERLAY_DIM);

  with text(FBody, Tr('Group'), 2, GROUP_TOP + 3, OVERLAY_DIM) do
  begin
    Hint     := Tr(GROUP_HINT);
    ShowHint := True;
  end;
  FGroup := TPaintBox.Create(Self);
  FGroup.Parent := FBody;
  FGroup.SetBounds(GROUP_LEFT, GROUP_TOP, GROUP_W, GROUP_H);
  FGroup.Cursor      := crHandPoint;
  FGroup.Tag         := BRUSH_ITSELF;
  FGroup.Hint        := Tr(GROUP_HINT);
  FGroup.ShowHint    := True;
  FGroup.OnPaint     := GroupPaint;
  FGroup.OnMouseDown := GroupDown;
  FDrop := TPanel.Create(Self);
  FDrop.Parent     := FBody;
  FDrop.Visible    := False;
  FDrop.BevelOuter := bvNone;
  FDrop.Color      := OVERLAY_LINE;    // el borde
  FChoices := TPaintBox.Create(Self);
  FChoices.Parent       := FDrop;
  FChoices.OnPaint      := ChoicesPaint;
  FChoices.OnMouseDown  := ChoicesDown;
  FChoices.OnMouseMove  := ChoicesMove;
  FChoices.OnMouseLeave := ChoicesLeave;

  FHead := text(FBody, Tr('Objects'), 2, 175, OVERLAY_TEXT);
  FHead.Font.Style := [fsBold];
  button(FBody, Tr('Add object'#$E2#$80#$A6), 2, 198, 152, AddClick);
  with button(FBody, Tr('Add the selected ones'), 160, 198, 152, AddSelectedClick) do
  begin
    Hint     := Tr('What is selected in the map, with its textures, colors, texts, note and properties');
    ShowHint := True;
  end;
  with text(FBody, Tr('Amount per circle'), 200, 175, OVERLAY_DIM) do
  begin
    AutoSize  := False;
    Alignment := taRightJustify;
    SetBounds(162, 175, 150, 16);
  end;

  for i := 0 to ROWS - 1 do
    with FRows[i] do
    begin
      back := TPanel.Create(Self);
      back.Parent      := FBody;
      back.BevelOuter  := bvNone;
      back.Color       := OVERLAY_FIELD;
      back.SetBounds(2, LIST_TOP + i * ROW_H, 310, ROW_H - 2);
      image := TPaintBox.Create(Self);
      image.Parent  := back;
      image.Tag     := i;
      image.OnPaint := PaintImage;
      image.SetBounds(2, 2, 40, 40);
      name := text(back, '', 50, 2, OVERLAY_TEXT);
      name.AutoSize := False;
      name.ShowHint := True;     // entero, por si no cabe
      name.SetBounds(50, 2, 134, 16);
      group := TPaintBox.Create(Self);
      group.Parent      := back;
      group.Tag         := i;
      group.Cursor      := crHandPoint;
      group.Hint        := Tr('The group for this object. "Same as brush" uses the one chosen above');
      group.ShowHint    := True;
      group.OnPaint     := GroupPaint;
      group.OnMouseDown := GroupDown;
      group.SetBounds(50, 20, 134, GROUP_H);
      less   := button(back, '-', 188, 1, 20, StepClick);
      amount := field(back, 211, 1, AmountDone);
      amount.Color := OVERLAY_BACK;
      amount.Width := 38;
      more   := button(back, '+', 252, 1, 20, StepClick);
      remove := button(back, #$C3#$97, 282, 12, 22, RemoveClick);
      remove.Hint     := Tr('Take it out of the brush');
      remove.ShowHint := True;
      edit := button(back, Tr('Edit'), 188, 23, 84, EditClick);
      edit.Height   := 20;
      edit.Hint     := Tr('Its textures, colors, texts, note and properties, which the brush copies');
      edit.ShowHint := True;
      edit.Tag      := i;
      less.Color   := OVERLAY_BACK;
      more.Color   := OVERLAY_BACK;
      remove.Color := OVERLAY_BACK;
      less.Tag     := i;
      amount.Tag   := i;
      more.Tag     := i;
      remove.Tag   := i;
    end;
  FEmpty := text(FBody, Tr('None yet. Add what you want to paint with.'), 10, LIST_TOP + 10, OVERLAY_DIM);
  FMore  := text(FBody, '', 2, LIST_TOP + ROWS * ROW_H + 3, OVERLAY_DIM);
end;

destructor Twnd_brush.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  inherited;
end;

procedure Twnd_brush.Open;
begin
  Painter.RemoveMissing;
  ShowSettings;
  ShowRows;
  FTabs.Index := 0;
  TabChange(nil);
  ShowOver(GtaEditor.GlPanel, 0, PANEL_WIDTH, PANEL_H);
  Painter.Active := True;
  GtaEditor.brushicon.Active := True;
end;

procedure Twnd_brush.HidePanel;
begin
  inherited;
  CloseDrop;
  if wnd_brushobject <> nil then
    wnd_brushobject.HidePanel;
  if wnd_savedbrushes <> nil then
    wnd_savedbrushes.HidePanel;
  Painter.Active := False;
  GtaEditor.brushicon.Active := False;
end;

function Twnd_brush.KeyPress_(key: word): boolean;
begin
  if FTabs.Index = 1 then
    exit(wnd_savedbrushes.KeyPress_(key));
  Result := (key = VK_RETURN) and (GtaEditor.ActiveControl is TEdit);
  if Result then
    BackToView;    // al salir del campo se aplica
end;

procedure Twnd_brush.BackToView;
begin
  CloseDrop;
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
end;

{ ---- Tamano y fuerza ---- }

procedure Twnd_brush.ShowSettings;
begin
  FShowing := True;
  try
    // el tamano, en proporcion: cada paso cambia lo mismo, en porcentaje
    FBars[bsSize].Position     := Round(BAR_STEPS * Ln(Painter.Radius / MIN_RADIUS) / Ln(MAX_RADIUS / MIN_RADIUS));
    FBars[bsStrength].Position := Round(BAR_STEPS * (Painter.Strength - 1) / 99);
    FValues[bsSize].Text       := IntToStr(Painter.Radius);
    FValues[bsStrength].Text   := IntToStr(Painter.Strength);
    FTurn.Checked  := Painter.RandomTurn;
    FSlope.Checked := Painter.FollowSlope;
    FKeep.Checked  := Painter.KeepAdding;
    FRate.Text     := IntToStr(Painter.Rate);
  finally
    FShowing := False;
  end;
end;

procedure Twnd_brush.SetSetting(setting: TBrushSetting; value: integer);
begin
  value := EnsureRange(value, SETTING_MIN[setting], SETTING_MAX[setting]);
  if setting = bsStrength then
    Painter.Strength := value
  else
  begin
    Painter.Radius := value;
    Painter.ShowSize;
  end;
end;

procedure Twnd_brush.BarChange(Sender: TObject);
var
  setting: TBrushSetting;
  part: double;
begin
  if FShowing then
    exit;
  setting := TBrushSetting(TControl(Sender).Tag);
  part    := FBars[setting].Position / BAR_STEPS;
  if setting = bsSize then
    SetSetting(setting, Round(MIN_RADIUS * Power(MAX_RADIUS / MIN_RADIUS, part)))
  else
    SetSetting(setting, Round(1 + 99 * part));
  FValues[bsSize].Text     := IntToStr(Painter.Radius);
  FValues[bsStrength].Text := IntToStr(Painter.Strength);
end;

// Al soltarla: el teclado vuelve a la vista.
procedure Twnd_brush.BarUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  GtaEditor.saveeditorinfo;
  Application.QueueAsyncCall(ReturnFocus, 0);
end;

procedure Twnd_brush.ReturnFocus(data: PtrInt);
begin
  BackToView;
end;

// Se ha escrito un valor. Vacio, se queda el que habia.
procedure Twnd_brush.ValueDone(Sender: TObject);
var
  setting: TBrushSetting;
  before: integer;
begin
  setting := TBrushSetting(TControl(Sender).Tag);
  before  := Painter.Radius;
  if setting = bsStrength then
    before := Painter.Strength;
  if StrToIntDef(FValues[setting].Text, before) <> before then
  begin
    SetSetting(setting, StrToIntDef(FValues[setting].Text, before));
    GtaEditor.saveeditorinfo;
  end;
  ShowSettings;
end;

procedure Twnd_brush.CheckChange(Sender: TObject);
begin
  if FShowing then
    exit;
  Painter.RandomTurn  := FTurn.Checked;
  Painter.FollowSlope := FSlope.Checked;
  Painter.KeepAdding  := FKeep.Checked;
  GtaEditor.saveeditorinfo;
  BackToView;
end;

// Vacio, se queda el que habia.
procedure Twnd_brush.RateDone(Sender: TObject);
var
  value: integer;
begin
  value := EnsureRange(StrToIntDef(FRate.Text, Painter.Rate), 1, MAX_RATE);
  if value <> Painter.Rate then
  begin
    Painter.Rate := value;
    GtaEditor.saveeditorinfo;
  end;
  ShowSettings;
end;

{ ---- El grupo ---- }

procedure Twnd_brush.CloseDrop;
begin
  if FDrop.Visible = False then
    exit;
  FDrop.Visible := False;
  FDrawn := '';     // la flecha
end;

// De quien es ese cuadro.
function Twnd_brush.BoxTarget(box: TObject): integer;
begin
  Result := TControl(box).Tag;
  if Result <> BRUSH_ITSELF then
    Inc(Result, FFirst);
end;

function Twnd_brush.GroupOf(target: integer): integer;
begin
  if target = BRUSH_ITSELF then
    Result := Painter.Group
  else
    Result := Painter.Kinds[target].group;
end;

// Los que hay para elegir. El elegido sale aunque se haya quedado vacio al deshacer.
procedure Twnd_brush.FillGroups;
var
  i: integer;

  procedure Put(group: integer);
  begin
    SetLength(FGroups, Length(FGroups) + 1);
    FGroups[High(FGroups)] := group;
  end;

begin
  FGroups := nil;
  if FTarget <> BRUSH_ITSELF then
    Put(SAME_GROUP);
  Put(NO_GROUP);
  Put(NEW_GROUP);
  for i := 0 to High(GroupTree) do
    Put(GroupTree[i].id);
  if (GroupOf(FTarget) > 0) and (LiveGroup(GroupOf(FTarget)) = False) then
    Put(GroupOf(FTarget));
  FScroll := EnsureRange(FScroll, 0, Max(0, Length(FGroups) - MAX_CHOICES));
end;

procedure Twnd_brush.Sync;
var
  i, y, height_: integer;
  now_: string;

  procedure Note(group: integer);
  begin
    now_ := now_ + '|' + IntToStr(group);
    if group > 0 then
      with Groups[group - 1] do
        now_ := now_ + Format(' %d %d %s', [color, count, name]);
  end;

begin
  if Painter.Painting then
    CloseDrop;
  now_ := IntToStr(FFirst);
  Note(Painter.Group);
  for i := 0 to High(Painter.Kinds) do
    Note(Painter.Kinds[i].group);
  if FDrop.Visible then
  begin
    FillGroups;
    height_ := Min(Length(FGroups), MAX_CHOICES) * GROUP_H + 2;
    if FTarget = BRUSH_ITSELF then
      FDrop.SetBounds(GROUP_LEFT, GROUP_TOP + GROUP_H, GROUP_W, height_)
    else
    begin
      with FRows[FTarget - FFirst] do
        y := back.Top + group.Top;
      if y + GROUP_H + height_ > BODY_H then
        y := y - height_             // abajo no cabe
      else
        y := y + GROUP_H;
      FDrop.SetBounds(FRows[0].back.Left + FRows[0].group.Left, y, GROUP_W, height_);
    end;
    FChoices.SetBounds(1, 1, GROUP_W - 2, height_ - 2);
    for i := 0 to High(FGroups) do
      Note(FGroups[i]);
  end;
  if now_ = FDrawn then
    exit;
  FDrawn := now_;
  FGroup.Invalidate;
  for i := 0 to ROWS - 1 do
    FRows[i].group.Invalidate;
  FChoices.Invalidate;
end;

procedure Twnd_brush.DrawGroup(box: TPaintBox; group, y: integer; back: TColor);
var
  style: TTextStyle;
  words, about: string;
  i, left_, right_: integer;
begin
  words := Tr('No group');
  about := '';
  left_ := 8;
  with box.Canvas do
  begin
    Font        := FBody.Font;
    Font.Color  := OVERLAY_TEXT;
    Brush.Color := back;
    FillRect(0, y, box.Width, y + GROUP_H);
    right_ := box.Width - 8;
    if box <> FChoices then
      Dec(right_, 16);      // la flecha
    if group = NEW_GROUP then
      words := Tr('New group')
    else if group = SAME_GROUP then
    begin
      words := Tr('Same as brush');
      Font.Color := OVERLAY_DIM;
    end
    else if group > 0 then
    begin
      words := Groups[group - 1].name;
      about := IntToStr(Groups[group - 1].count);
      left_ := 26;
      if box = FChoices then   // los subgrupos, debajo del suyo
        for i := 0 to High(GroupTree) do
          if GroupTree[i].id = group then
            left_ := 26 + Min(GroupTree[i].depth, 6) * 12;
      Brush.Color := RGBToColor(byte(Groups[group - 1].color shr 16), byte(Groups[group - 1].color shr 8), byte(Groups[group - 1].color));
      Pen.Color   := Brush.Color;
      Ellipse(left_ - 18, y + 5, left_ - 6, y + 17);
      Brush.Color := back;
    end;
    style := TextStyle;
    style.Layout      := tlCenter;
    style.SingleLine  := True;
    style.EndEllipsis := True;
    style.Clipping    := True;
    style.Opaque      := False;
    style.ShowPrefix  := False;
    if about <> '' then
    begin
      Font.Color := OVERLAY_DIM;
      TextRect(Rect(right_ - TextWidth(about), y, right_, y + GROUP_H), right_ - TextWidth(about), y, about, style);
      Dec(right_, TextWidth(about) + 8);
      Font.Color := OVERLAY_TEXT;
    end;
    TextRect(Rect(left_, y, right_, y + GROUP_H), left_, y, words, style);
  end;
end;

procedure Twnd_brush.GroupPaint(Sender: TObject);
var
  x, y, target: integer;
  box: TPaintBox;
begin
  box    := TPaintBox(Sender);
  target := BoxTarget(box);
  if target > High(Painter.Kinds) then
    exit;
  if target = BRUSH_ITSELF then
    DrawGroup(box, GroupOf(target), 0, OVERLAY_FIELD)
  else
    DrawGroup(box, GroupOf(target), 0, OVERLAY_BACK);    // la fila ya es del otro color
  x := box.Width - 13;
  y := GROUP_H div 2;
  with box.Canvas do
  begin
    Brush.Color := OVERLAY_DIM;
    Pen.Color   := OVERLAY_DIM;
    if FDrop.Visible and (target = FTarget) then
      Polygon([Point(x - 4, y + 2), Point(x + 4, y + 2), Point(x, y - 2)])
    else
      Polygon([Point(x - 4, y - 2), Point(x + 4, y - 2), Point(x, y + 2)]);
  end;
end;

procedure Twnd_brush.GroupDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  i: integer;
  show_: boolean;
begin
  if Button <> mbLeft then
    exit;
  show_ := (FDrop.Visible = False) or (FTarget <> BoxTarget(Sender));
  BackToView;       // aplica lo que se estuviera escribiendo, y la cierra
  if show_ = False then
    exit;
  FTarget := BoxTarget(Sender);
  FHover  := -1;
  FScroll := 0;
  FillGroups;
  for i := 0 to High(FGroups) do
    if FGroups[i] = GroupOf(FTarget) then
      FScroll := Max(0, i - MAX_CHOICES + 1);     // el elegido, a la vista
  FDrop.Visible := True;
  FDrop.BringToFront;
  FDrawn := '';
  Sync;
end;

procedure Twnd_brush.ChoicesPaint(Sender: TObject);
var
  i: integer;
  back: TColor;
begin
  for i := FScroll to Min(High(FGroups), FScroll + MAX_CHOICES - 1) do
  begin
    back := OVERLAY_FIELD;
    if FGroups[i] = GroupOf(FTarget) then
      back := OVERLAY_LINE
    else if i = FHover then
      back := OVERLAY_HOVER;
    DrawGroup(FChoices, FGroups[i], (i - FScroll) * GROUP_H, back);
  end;
end;

procedure Twnd_brush.ChoicesMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
var
  before: integer;
begin
  before := FHover;
  FHover := FScroll + Y div GROUP_H;
  if (Y < 0) or (FHover > High(FGroups)) then
    FHover := -1;
  if FHover <> before then
    FChoices.Invalidate;
end;

procedure Twnd_brush.ChoicesLeave(Sender: TObject);
begin
  FHover := -1;
  FChoices.Invalidate;
end;

procedure Twnd_brush.ChoicesDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if Button <> mbLeft then
    exit;
  ChoicesMove(Sender, Shift, X, Y);
  if FHover < 0 then
    exit;
  if FTarget = BRUSH_ITSELF then
    Painter.Group := FGroups[FHover]
  else
    Painter.Kinds[FTarget].group := FGroups[FHover];
  GtaEditor.saveeditorinfo;
  BackToView;
  Sync;
end;

{ ---- Los objetos ---- }

procedure Twnd_brush.ShowRows;
var
  i, count: integer;
begin
  count  := Length(Painter.Kinds);
  FFirst := EnsureRange(FFirst, 0, Max(0, count - ROWS));
  for i := 0 to ROWS - 1 do
    with FRows[i] do
    begin
      back.Visible := FFirst + i < count;
      if back.Visible = False then
        continue;
      Painter.Prepare(FFirst + i);
      name.Caption := IntToStr(Painter.Kinds[FFirst + i].id) + ' ' + findIDE(Painter.Kinds[FFirst + i].id, False).ModelName;
      name.Hint    := name.Caption;
      group.Invalidate;
      amount.Text  := IntToStr(Painter.Kinds[FFirst + i].amount);
      image.Invalidate;
      MarkButton(edit, Painter.Customized(FFirst + i));
      if Painter.Customized(FFirst + i) = False then
        edit.Color := OVERLAY_BACK;
    end;
  FHead.Caption := Tr('Objects');
  if count > 0 then
    FHead.Caption := Format(Tr('Objects (%d)'), [count]);
  FEmpty.Visible := count = 0;
  FMore.Visible  := count > ROWS;
  FMore.Caption  := Format(Tr('%d to %d of %d. The mouse wheel shows the rest.'), [FFirst + 1, FFirst + ROWS, count]);
end;

procedure Twnd_brush.Reload;
begin
  FFirst := 0;
  FDrawn := '';
  CloseDrop;
  ShowSettings;
  ShowRows;
end;

procedure Twnd_brush.PaintImage(Sender: TObject);
var
  index: integer;
begin
  index := FFirst + TControl(Sender).Tag;
  if (index < Length(Painter.Kinds)) and (Painter.Kinds[index].image <> nil) then
    TPaintBox(Sender).Canvas.Draw(0, 0, Painter.Kinds[index].image);
end;

procedure Twnd_brush.Scroll(delta: integer);
var
  before: integer;
begin
  if FDrop.Visible then
  begin
    FScroll := EnsureRange(FScroll - Sign(delta), 0, Max(0, Length(FGroups) - MAX_CHOICES));
    FHover  := -1;
    FChoices.Invalidate;
    exit;
  end;
  if Length(Painter.Kinds) <= ROWS then
    exit;
  if (GtaEditor.ActiveControl is TEdit) and (GtaEditor.ActiveControl.Owner = Self) then
    BackToView;     // lo escrito es de la fila que habia
  before := FFirst;
  FFirst := EnsureRange(FFirst - Sign(delta), 0, Length(Painter.Kinds) - ROWS);
  if FFirst <> before then
    ShowRows;
end;

procedure Twnd_brush.RowChanged;
begin
  ShowRows;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_brush.AddClick(Sender: TObject);
var
  id: integer;
begin
  if Length(Painter.Kinds) >= MAX_KINDS then
  begin
    ShowToast(Format(Tr('The brush holds up to %d objects'), [MAX_KINDS]));
    exit;
  end;
  id := ChooseObject(Tr('Add an object to the brush'));
  BackToView;
  if id < 0 then
    exit;
  if Painter.Add(id, NEW_AMOUNT) = False then
  begin
    ShowToast(Tr('That object is already in the brush'));
    exit;
  end;
  FFirst := MAX_KINDS;     // el ultimo, a la vista
  RowChanged;
end;

procedure Twnd_brush.AddSelectedClick(Sender: TObject);
var
  i, gap, added: integer;
  line: string;
  inst: TINST;
begin
  added := 0;
  for i := 0 to GtaEditor.lb_selection.Items.Count - 1 do
  begin
    line := GtaEditor.lb_selection.Items[i];     // "archivo objeto"
    gap  := Pos(' ', line);
    inst := city.IPL[StrToInt(Copy(line, 1, gap - 1))].InstObjects[StrToInt(Copy(line, gap + 1, MaxInt))];
    Inc(added, Ord(Painter.Add(inst.id, NEW_AMOUNT, SAME_GROUP, inst)));
  end;
  BackToView;
  if GtaEditor.lb_selection.Items.Count = 0 then
    ShowToast(Tr('Nothing is selected in the map'))
  else if (added = 0) and (Length(Painter.Kinds) >= MAX_KINDS) then
    ShowToast(Format(Tr('The brush holds up to %d objects'), [MAX_KINDS]))
  else if added = 0 then
    ShowToast(Tr('There is nothing new to add to the brush'))
  else
  begin
    FFirst := MAX_KINDS;
    RowChanged;
  end;
end;

procedure Twnd_brush.SetAmount(row, value: integer);
begin
  if FFirst + row >= Length(Painter.Kinds) then
    exit;
  value := EnsureRange(value, 1, MAX_AMOUNT);
  if value <> Painter.Kinds[FFirst + row].amount then
  begin
    Painter.Kinds[FFirst + row].amount := value;
    GtaEditor.saveeditorinfo;
  end;
  FRows[row].amount.Text := IntToStr(value);
end;

procedure Twnd_brush.StepClick(Sender: TObject);
var
  row: integer;
begin
  row := TControl(Sender).Tag;
  BackToView;
  if Sender = FRows[row].less then
    SetAmount(row, Painter.Kinds[FFirst + row].amount - 1)
  else
    SetAmount(row, Painter.Kinds[FFirst + row].amount + 1);
end;

procedure Twnd_brush.AmountDone(Sender: TObject);
var
  row: integer;
begin
  row := TControl(Sender).Tag;
  if FFirst + row < Length(Painter.Kinds) then
    SetAmount(row, StrToIntDef(FRows[row].amount.Text, Painter.Kinds[FFirst + row].amount));
end;

procedure Twnd_brush.RemoveClick(Sender: TObject);
begin
  BackToView;
  if wnd_brushobject <> nil then
    wnd_brushobject.HidePanel;    // el suyo puede ser este, o cambiar de numero
  Painter.Remove(FFirst + TControl(Sender).Tag);
  RowChanged;
end;

procedure Twnd_brush.EditClick(Sender: TObject);
begin
  BackToView;
  if wnd_brushobject = nil then
    wnd_brushobject := Twnd_brushobject.Create(GtaEditor);
  wnd_brushobject.Open(Painter, FFirst + TControl(Sender).Tag);
end;

procedure Twnd_brush.TabChange(Sender: TObject);
begin
  BackToView;
  if wnd_brushobject <> nil then
    wnd_brushobject.HidePanel;
  if FTabs.Index = 1 then
  begin
    if wnd_savedbrushes = nil then
    begin
      wnd_savedbrushes := Twnd_savedbrushes.Create(GtaEditor);
      wnd_savedbrushes.MakePage(Self);
    end;
    FBody.Visible := False;
    wnd_savedbrushes.Open;
  end
  else
  begin
    if wnd_savedbrushes <> nil then
      wnd_savedbrushes.HidePanel;
    FBody.Visible := True;
    FBody.Top     := 80;      // otra vez debajo de las pestanas
  end;
end;

end.
