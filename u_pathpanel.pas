{ Panel "Path", que se abre con su icono o la tecla L: vallas, barandillas o farolas a lo largo de
  los puntos que se marcan en el mapa. Lo que hace esta en u_path (PathMaker); aqui solo se
  cambian sus piezas y sus ajustes, y la vista ensena al momento como quedaria.

  En cada pieza, "Edit" abre lo que lleva puesto (u_brushobject, el mismo del pincel) y
  "Direction", hacia donde mira (u_pathface). Los dos salen al lado, uno cada vez.

  La segunda pestana es la lista de los caminos ya creados (Paths): ir a uno, cambiarlo o
  borrarlo. Al cambiar uno se vuelve a la primera con sus puntos y sus ajustes, y "Create" pasa
  a ser "Apply".

  Con mas filas de las que caben, la rueda las recorre. }
unit u_pathpanel;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType, u_overlay, u_theme;

const
  PIECE_ROWS = 3;
  PATH_ROWS  = 13;

type
  // Los numeros. pfSpacing es otro segun como se repartan, y pfUp, segun como suban.
  TPathField = (pfSpacing, pfHeight, pfSide, pfTurn, pfLevels, pfUp);
  TPathCheck = (pcFollow, pcLean, pcGround, pcBoth, pcFit, pcGrouped);

  Twnd_path = class(TOverlayPanel)
  private
    FTabs: TDarkTabs;
    FBody, FList: TPanel;       // las dos pestanas
    FStatus, FHead, FEmpty, FMore: TLabel;
    FMark, FUndo, FClear, FCreate: TLabel;
    FPieces: array[0..PIECE_ROWS - 1] of record
      back: TPanel;
      image: TPaintBox;
      name, less, more, remove, edit, face: TLabel;
      amount: TEdit;
    end;
    FSpacing: array[0..2] of TLabel;       // en el orden de TPathSpacing
    FSpacingName: TLabel;
    FLine: array[0..1] of TLabel;          // recto y curvo
    FFields: array[TPathField] of TEdit;
    FUp: array[0..2] of TLabel;            // en el orden de TPathUp
    FLevelsName, FUpName: TLabel;
    FChecks: array[TPathCheck] of TDarkCheck;
    FPaths: array[0..PATH_ROWS - 1] of record
      back: TPanel;
      name, count, go, edit, remove: TLabel;
    end;
    FNone, FMorePaths: TLabel;
    FFirst, FFirstPath: integer;           // lo que ensena la primera fila
    FLive: array of integer;               // los que hay, en Paths
    FListTime: QWord;
    FLoading: boolean;          // se estan poniendo al dia, no los cambia la persona
    procedure MakeForm;
    procedure MakeList;
    function Text(where: TWinControl; const caption_: string; x, y: integer; color: TColor; const hint_: string = ''): TLabel;
    function Button(where: TWinControl; const caption_: string; x, y, w: integer; click: TNotifyEvent; const hint_: string = ''): TLabel;
    procedure BackToView;
    procedure CloseSides;
    procedure PieceEditClick(Sender: TObject);
    procedure FaceClick(Sender: TObject);
    procedure ShowOptions;
    procedure ShowPaths;
    procedure FieldChange(Sender: TObject);
    procedure FieldExit(Sender: TObject);
    procedure CheckChange(Sender: TObject);
    procedure SpacingClick(Sender: TObject);
    procedure LineClick(Sender: TObject);
    procedure UpClick(Sender: TObject);
    procedure MarkClick(Sender: TObject);
    procedure UndoClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure CreateClick(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure AddSelectedClick(Sender: TObject);
    procedure SetAmount(row, value: integer);
    procedure StepClick(Sender: TObject);
    procedure AmountExit(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure PaintImage(Sender: TObject);
    procedure TabChange(Sender: TObject);
    procedure GoClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure Scroll(delta: integer);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    procedure HidePanel; override;
    procedure Sync;             // en cada imagen
    procedure Changed;          // para los de al lado: algo de una pieza
    procedure ShowPieces;
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_path: Twnd_path;

implementation

uses
  CameraClass, u_edit, u_Objects, u_objfinder, u_gllabel, u_brush, u_path, u_brushobject, u_pathface;

const
  PANEL_WIDTH = 330;
  PIECES_TOP  = 108;
  PIECE_H     = 58;
  SPACING_TOP = PIECES_TOP + PIECE_ROWS * PIECE_H + 24;
  FIELDS_TOP  = SPACING_TOP + 30;
  UP_TOP      = FIELDS_TOP + 54;
  LINE_TOP    = UP_TOP + 56;
  CHECKS_TOP  = LINE_TOP + 32;
  CREATE_TOP  = CHECKS_TOP + 80;
  BODY_H      = CREATE_TOP + 32;
  PANEL_H     = BODY_H + 74;
  PATH_H      = 28;
  LIST_MS     = 200;
  FAR_AWAY    = 150;      // de la camara: al cambiar un camino, va hasta el

  SPACING_TEXT: array[TPathSpacing] of string = {tr} ('Joined', 'Distance', 'Amount');
  SPACING_HINT: array[TPathSpacing] of string = {tr} (
    'One after another, by the size of each piece: fences, walls, rails',
    'One each so many meters: lamps, trees, bollards',
    'So many of them, evenly along the path');
  SPACING_NAME: array[TPathSpacing] of string = {tr} ('Gap (m)', 'Every (m)', 'Pieces');
  FIELD_NAME: array[TPathField] of string = {tr} ('', 'Height (m)', 'To the side (m)', 'Turn ('#$C2#$B0')', 'Levels', '');
  UP_TEXT: array[TPathUp] of string = {tr} ('Flat', 'Stacked', 'Rising');
  UP_HINT: array[TPathUp] of string = {tr} (
    'All the pieces on the line',
    'More rows on top of the first, each piece over the same one: for tall walls',
    'Each piece higher than the one before: stairs and ramps');
  UP_NAME: array[TPathUp] of string = {tr} ('', 'Gap (m)', 'Each one (m)');
  FIELD_HINT: array[TPathField] of string = {tr} (
    'Between one piece and the next, from one to the next, or how many on each side',
    'Added to each piece. Negative goes down',
    'Away from the line. With "Both sides", a row on each',
    'Added to each piece that turns with the path. "Direction" sets it for one of them',
    'How many rows, counting the first',
    'Between one row and the next, or how much higher each piece is. Negative goes down');
  CHECK_TEXT: array[TPathCheck] of string = {tr} ('Follow the path', 'Lean on slopes', 'On the ground', 'Both sides', 'Fit to the path', 'Group them');
  CHECK_HINT: array[TPathCheck] of string = {tr} (
    'Pieces turn with the path. Without it all of them face the same way',
    'Pieces tilt when the path goes up or down. Without it they stand straight',
    'Follows the ground between the points. Without it, straight from the height of one point to the next',
    'Another row on the other side, facing the other way. It needs a distance "To the side"',
    'Places the long side along the path and adjusts the spacing so that the last piece ends at the last point. In a straight line, also at each corner',
    'What is created goes in a new group');

{ ---- Los controles ---- }

function Twnd_path.Text(where: TWinControl; const caption_: string; x, y: integer; color: TColor; const hint_: string = ''): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent        := where;
  Result.ShowAccelChar := False;
  Result.Caption       := caption_;
  Result.Font.Color    := color;
  Result.Hint          := hint_;
  Result.ShowHint      := hint_ <> '';
  Result.SetBounds(x, y, 200, 16);
end;

function Twnd_path.Button(where: TWinControl; const caption_: string; x, y, w: integer; click: TNotifyEvent; const hint_: string = ''): TLabel;
begin
  Result := MakeButton(where, caption_, click);
  Result.Hint     := hint_;
  Result.ShowHint := hint_ <> '';
  Result.SetBounds(x, y, w, 21);
end;

constructor Twnd_path.Create(AOwner: TComponent);

  function Page: TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.Parent := Self;
    Result.SetBounds(0, 80, PANEL_WIDTH - 16, BODY_H);   // debajo de las pestanas
    Result.Align  := alTop;
    Result.BevelOuter  := bvNone;
    Result.ParentColor := True;
  end;

begin
  inherited Create(AOwner);
  Title := Tr('Path');
  FTabs := TDarkTabs.Make(Self, 28, TabChange);
  FTabs.Add(Tr('Path'));
  FTabs.Add(Tr('Paths in the map'));
  OnWheel := Scroll;
  FBody := Page;
  FList := Page;
  FList.Visible := False;
  MakeForm;
  MakeList;
end;

procedure Twnd_path.MakeForm;
var
  i, x, y: integer;
  field: TPathField;
  check: TPathCheck;
  spacing: TPathSpacing;
  up: TPathUp;

  function NewEdit(where: TWinControl; x, y, w: integer; done: TNotifyEvent): TEdit;
  begin
    Result := TEdit.Create(Self);
    Result.Parent := where;
    StyleField(Result);
    Result.MaxLength := 8;
    Result.OnExit    := done;
    Result.SetBounds(x, y, w, 19);
  end;

begin
  FStatus := Text(FBody, '', 2, 6, OVERLAY_DIM);
  FMark   := Button(FBody, Tr('Mark points'), 2, 28, 100, MarkClick, Tr('While it is on, a click on the map adds a point, and dragging a point moves it. With Shift, the line is straight and follows the ruler'));
  FUndo   := Button(FBody, Tr('Undo point'), 107, 28, 100, UndoClick, Tr('Takes out the last one'));
  FClear  := Button(FBody, Tr('Clear'), 212, 28, 100, ClearClick);

  FHead := Text(FBody, Tr('Pieces'), 2, 60, OVERLAY_TEXT);
  FHead.Font.Style := [fsBold];
  FHead.Hint       := Tr('They are placed in this order, and then again from the first');
  FHead.ShowHint   := True;
  with Text(FBody, Tr('In a row'), 162, 60, OVERLAY_DIM, Tr('How many of that piece before the next one')) do
  begin
    AutoSize  := False;
    Alignment := taRightJustify;
    SetBounds(212, 60, 100, 16);
  end;
  Button(FBody, Tr('Add object'#$E2#$80#$A6), 2, 80, 152, AddClick);
  Button(FBody, Tr('Add the selected ones'), 160, 80, 152, AddSelectedClick,
    Tr('What is selected in the map, with its textures, colors, texts, note and properties'));
  for i := 0 to PIECE_ROWS - 1 do
    with FPieces[i] do
    begin
      back := TPanel.Create(Self);
      back.Parent     := FBody;
      back.BevelOuter := bvNone;
      back.Color      := OVERLAY_FIELD;
      back.SetBounds(2, PIECES_TOP + i * PIECE_H, 310, PIECE_H - 2);
      image := TPaintBox.Create(Self);
      image.Parent  := back;
      image.Tag     := i;
      image.OnPaint := PaintImage;
      image.SetBounds(1, 1, 30, 30);
      name := Text(back, '', 38, 8, OVERLAY_TEXT);
      name.AutoSize := False;
      name.ShowHint := True;     // entero, por si no cabe
      name.SetBounds(38, 8, 144, 16);
      less   := Button(back, '-', 188, 5, 20, StepClick);
      amount := NewEdit(back, 211, 6, 38, AmountExit);
      amount.NumbersOnly := True;
      amount.MaxLength   := 2;
      amount.Color       := OVERLAY_BACK;
      more   := Button(back, '+', 252, 5, 20, StepClick);
      remove := Button(back, #$C3#$97, 282, 5, 22, RemoveClick, Tr('Take it out'));
      edit := Button(back, Tr('Edit'), 38, 31, 60, PieceEditClick, Tr('Its textures, color, text, note and properties, before placing it'));
      face := Button(back, '', 102, 31, 170, FaceClick, Tr('Where it looks: along the path, one direction, at a point or random'));
      edit.Color   := OVERLAY_BACK;
      face.Color   := OVERLAY_BACK;
      edit.Tag     := i;
      face.Tag     := i;
      less.Color   := OVERLAY_BACK;
      more.Color   := OVERLAY_BACK;
      remove.Color := OVERLAY_BACK;
      less.Tag     := i;
      amount.Tag   := i;
      more.Tag     := i;
      remove.Tag   := i;
    end;
  FEmpty := Text(FBody, Tr('None yet. Add a fence, a lamp...'), 10, PIECES_TOP + 8, OVERLAY_DIM);
  FMore  := Text(FBody, '', 2, PIECES_TOP + PIECE_ROWS * PIECE_H + 2, OVERLAY_DIM);

  Text(FBody, Tr('Spacing'), 2, SPACING_TOP + 3, OVERLAY_DIM);
  for spacing := Low(spacing) to High(spacing) do
  begin
    FSpacing[Ord(spacing)] := Button(FBody, Tr(SPACING_TEXT[spacing]), 80 + Ord(spacing) * 78, SPACING_TOP, 76, SpacingClick, Tr(SPACING_HINT[spacing]));
    FSpacing[Ord(spacing)].Tag := Ord(spacing);
  end;
  for field := Low(field) to High(field) do
  begin
    x := 2 + 160 * (Ord(field) mod 2);
    y := FIELDS_TOP + 25 * (Ord(field) div 2);
    if field >= pfLevels then
      y := UP_TOP + 27;
    if field = pfSpacing then
      FSpacingName := Text(FBody, '', x, y + 2, OVERLAY_DIM, Tr(FIELD_HINT[field]))
    else if field = pfLevels then
      FLevelsName := Text(FBody, Tr(FIELD_NAME[field]), x, y + 2, OVERLAY_DIM, Tr(FIELD_HINT[field]))
    else if field = pfUp then
      FUpName := Text(FBody, '', x, y + 2, OVERLAY_DIM, Tr(FIELD_HINT[field]))
    else
      Text(FBody, Tr(FIELD_NAME[field]), x, y + 2, OVERLAY_DIM, Tr(FIELD_HINT[field]));
    FFields[field] := NewEdit(FBody, x + 92, y, 56, FieldExit);
    FFields[field].Tag      := Ord(field);
    FFields[field].Hint     := Tr(FIELD_HINT[field]);
    FFields[field].ShowHint := True;
    FFields[field].OnChange := FieldChange;
  end;

  Text(FBody, Tr('Upwards'), 2, UP_TOP + 3, OVERLAY_DIM);
  for up := Low(up) to High(up) do
  begin
    FUp[Ord(up)] := Button(FBody, Tr(UP_TEXT[up]), 80 + Ord(up) * 78, UP_TOP, 76, UpClick, Tr(UP_HINT[up]));
    FUp[Ord(up)].Tag := Ord(up);
  end;

  Text(FBody, Tr('Line'), 2, LINE_TOP + 3, OVERLAY_DIM);
  FLine[1] := Button(FBody, Tr('Smooth curve'), 80, LINE_TOP, 115, LineClick);
  FLine[0] := Button(FBody, Tr('Straight'), 197, LINE_TOP, 115, LineClick);
  FLine[1].Tag := 1;

  for check := Low(check) to High(check) do
  begin
    FChecks[check] := TDarkCheck.Make(FBody, Tr(CHECK_TEXT[check]), 2 + 160 * (Ord(check) mod 2), CHECKS_TOP + 24 * (Ord(check) div 2), 150, CheckChange);
    FChecks[check].Hint     := Tr(CHECK_HINT[check]);
    FChecks[check].ShowHint := True;
  end;
  FCreate := Button(FBody, Tr('Create'), 2, CREATE_TOP, 310, CreateClick);
  FCreate.Height     := 24;
  FCreate.Font.Style := [fsBold];
end;

procedure Twnd_path.MakeList;
var
  i: integer;
begin
  for i := 0 to PATH_ROWS - 1 do
    with FPaths[i] do
    begin
      back := TPanel.Create(Self);
      back.Parent     := FList;
      back.BevelOuter := bvNone;
      back.Color      := OVERLAY_FIELD;
      back.SetBounds(2, 8 + i * PATH_H, 310, PATH_H - 2);
      name := Text(back, '', 8, 5, OVERLAY_TEXT);
      name.AutoSize := False;
      name.SetBounds(8, 5, 98, 16);
      count := Text(back, '', 110, 5, OVERLAY_DIM);
      go     := Button(back, Tr('Go to'), 186, 2, 46, GoClick, Tr('Selects it and takes the camera there'));
      edit   := Button(back, Tr('Edit'), 236, 2, 42, EditClick, Tr('Change its points, its pieces or its settings'));
      remove := Button(back, #$C3#$97, 282, 2, 22, DeleteClick, Tr('Delete all its pieces'));
      go.Color     := OVERLAY_BACK;
      edit.Color   := OVERLAY_BACK;
      remove.Color := OVERLAY_BACK;
      go.Tag     := i;
      edit.Tag   := i;
      remove.Tag := i;
    end;
  FNone := Text(FList, Tr('No paths in this map yet.'), 10, 14, OVERLAY_DIM);
  FMorePaths := Text(FList, '', 2, 12 + PATH_ROWS * PATH_H, OVERLAY_DIM);
end;

procedure Twnd_path.Open;
begin
  PathMaker.RemoveMissing;
  FTabs.Index := 0;
  TabChange(nil);
  ShowOptions;
  ShowPieces;
  ShowOver(GtaEditor.GlPanel, 0, PANEL_WIDTH, PANEL_H);
  PathMaker.Open := True;
  GtaEditor.pathicon.Active := True;
  Sync;
end;

procedure Twnd_path.HidePanel;
begin
  inherited;
  CloseSides;
  PathMaker.Open := False;
  GtaEditor.pathicon.Active := False;
end;

function Twnd_path.KeyPress_(key: word): boolean;
begin
  Result := (key = VK_RETURN) and (GtaEditor.ActiveControl is TEdit);
  if Result then
    BackToView;    // al salir del campo se aplica
end;

procedure Twnd_path.BackToView;
begin
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
end;

// Los que salen al lado, que son de una pieza.
procedure Twnd_path.CloseSides;
begin
  if wnd_brushobject <> nil then
    wnd_brushobject.HidePanel;
  if wnd_pathface <> nil then
    wnd_pathface.HidePanel;
end;

procedure Twnd_path.TabChange(Sender: TObject);
begin
  BackToView;
  CloseSides;
  FBody.Visible := FTabs.Index = 0;
  FList.Visible := FTabs.Index = 1;
  if FBody.Visible then
    FBody.Top := 80      // otra vez debajo de las pestanas
  else
    FList.Top := 80;
  FListTime := 0;
end;

procedure Twnd_path.Scroll(delta: integer);
begin
  if FTabs.Index = 1 then
  begin
    FFirstPath := FFirstPath - Sign(delta);
    ShowPaths;
    exit;
  end;
  if Length(PathMaker.Kinds) <= PIECE_ROWS then
    exit;
  if (GtaEditor.ActiveControl is TEdit) and (GtaEditor.ActiveControl.Owner = Self) then
    BackToView;     // lo escrito es de la fila que habia
  FFirst := FFirst - Sign(delta);
  ShowPieces;
end;

// Lo que cambia solo: los puntos y lo que se crea o se deshace desde la vista.
procedure Twnd_path.Sync;
var
  status, clear_, create_: string;

  procedure Put(where: TLabel; const words: string);
  begin
    if where.Caption <> words then
      where.Caption := words;
  end;

  procedure Mark(button: TLabel; active: boolean);
  begin
    if (button.Font.Color = OVERLAY_MARK) <> active then
      MarkButton(button, active);
  end;

  function Several(n: integer; const one, more: string): string;
  begin
    Result := one;
    if n <> 1 then
      Result := Format(more, [n]);
  end;

begin
  if FTabs.Index = 1 then
  begin
    if GetTickCount64 - FListTime > LIST_MS then
      ShowPaths;
    exit;
  end;
  if wnd_pathface <> nil then
    wnd_pathface.Sync;
  clear_  := Tr('Clear');
  create_ := Tr('Create');
  with PathMaker do
  begin
    if Length(Points) >= 2 then
    begin
      status := Several(Length(Points), Tr('1 point'), Tr('%d points')) + ' '#$C2#$B7' ' + Format('%.1f m', [Long_]) + ' '#$C2#$B7' ' + Several(Length(Pieces), Tr('1 piece'), Tr('%d pieces'));
      if TooMany then
        status := status + Tr(', no more fit');
      if Length(Kinds) = 0 then
        status := Tr('Now add at least one piece.');
    end
    else if Marking = False then
      status := Tr('Press "Mark points" to mark the path on the map.')
    else if Length(Points) = 1 then
      status := Tr('1 point. Click on the map to mark the next one.')
    else
      status := Tr('Click on the map to mark at least two points.');
    if Editing <> nil then
    begin
      clear_  := Tr('Cancel');
      create_ := Tr('Apply to ') + PathName(Editing);
    end;
    Mark(FMark, Marking);
    Mark(FCreate, (Length(Points) >= 2) and (Length(Kinds) > 0));
  end;
  Put(FStatus, status);
  Put(FClear, clear_);
  Put(FCreate, create_);
end;

{ ---- Los ajustes ---- }

procedure Twnd_path.Changed;
begin
  PathMaker.Touch;
  GtaEditor.saveeditorinfo;
end;

function NumberText(value: double): string;
begin
  Result := StringReplace(FormatFloat('0.###', value), DefaultFormatSettings.DecimalSeparator, '.', []);
end;

procedure Twnd_path.ShowOptions;
var
  i: integer;
begin
  FLoading := True;
  try
    with PathMaker.Options do
    begin
      for i := 0 to High(FSpacing) do
        MarkButton(FSpacing[i], i = Ord(spacing));
      FSpacingName.Caption := Tr(SPACING_NAME[spacing]);
      case spacing of
        psJoined: FFields[pfSpacing].Text := NumberText(gap);
        psEvery:  FFields[pfSpacing].Text := NumberText(every);
        psAmount: FFields[pfSpacing].Text := IntToStr(amount);
      end;
      FFields[pfHeight].Text := NumberText(height);
      FFields[pfSide].Text   := NumberText(side);
      FFields[pfTurn].Text   := NumberText(turn);
      for i := 0 to High(FUp) do
        MarkButton(FUp[i], i = Ord(up));
      FUpName.Caption := Tr(UP_NAME[up]);
      FLevelsName.Visible := up = puStacked;
      FUpName.Visible     := up <> puFlat;
      FFields[pfLevels].Visible := up = puStacked;
      FFields[pfUp].Visible     := up <> puFlat;
      FFields[pfLevels].Text    := IntToStr(levels);
      if up = puRising then
        FFields[pfUp].Text := NumberText(rise)
      else
        FFields[pfUp].Text := NumberText(upgap);
      MarkButton(FLine[0], curve = False);
      MarkButton(FLine[1], curve);
      FChecks[pcFollow].Checked  := follow;
      FChecks[pcLean].Checked    := lean;
      FChecks[pcGround].Checked  := ground;
      FChecks[pcBoth].Checked    := both;
      FChecks[pcFit].Checked     := fit;
      FChecks[pcGrouped].Checked := grouped;
    end;
  finally
    FLoading := False;
  end;
end;

// Al escribir, ya se ve en el mapa. Lo que no sea un numero no cambia nada.
procedure Twnd_path.FieldChange(Sender: TObject);
var
  value: double;
  dots: TFormatSettings;
begin
  if FLoading then
    exit;
  dots := DefaultFormatSettings;
  dots.DecimalSeparator := '.';
  if (TryStrToFloat(StringReplace(Trim(TEdit(Sender).Text), ',', '.', []), value, dots) = False) or IsNan(value) or (Abs(value) > 1E6) then
    exit;
  with PathMaker.Options do
    case TPathField(TControl(Sender).Tag) of
      pfSpacing:
        case spacing of
          psJoined: gap    := value;
          psEvery:  every  := value;
          psAmount: amount := Round(value);
        end;
      pfHeight: height := value;
      pfSide:   side   := value;
      pfTurn:   turn   := value;
      pfLevels: levels := Round(EnsureRange(value, 1, 100));
      pfUp:
        if up = puRising then
          rise := value
        else
          upgap := value;
    end;
  LimitOptions(PathMaker.Options);
  PathMaker.Touch;
end;

procedure Twnd_path.FieldExit(Sender: TObject);
begin
  ShowOptions;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_path.CheckChange(Sender: TObject);
begin
  if FLoading then
    exit;
  with PathMaker.Options do
  begin
    follow  := FChecks[pcFollow].Checked;
    lean    := FChecks[pcLean].Checked;
    ground  := FChecks[pcGround].Checked;
    both    := FChecks[pcBoth].Checked;
    fit     := FChecks[pcFit].Checked;
    grouped := FChecks[pcGrouped].Checked;
  end;
  Changed;
  BackToView;
end;

procedure Twnd_path.SpacingClick(Sender: TObject);
begin
  BackToView;
  PathMaker.Options.spacing := TPathSpacing(TControl(Sender).Tag);
  ShowOptions;
  Changed;
end;

procedure Twnd_path.LineClick(Sender: TObject);
begin
  BackToView;
  PathMaker.Options.curve := TControl(Sender).Tag = 1;
  ShowOptions;
  Changed;
end;

procedure Twnd_path.UpClick(Sender: TObject);
begin
  BackToView;
  PathMaker.Options.up := TPathUp(TControl(Sender).Tag);
  ShowOptions;
  Changed;
end;

procedure Twnd_path.MarkClick(Sender: TObject);
begin
  BackToView;
  PathMaker.Marking := PathMaker.Marking = False;
end;

procedure Twnd_path.UndoClick(Sender: TObject);
begin
  BackToView;
  PathMaker.UndoPoint;
end;

procedure Twnd_path.ClearClick(Sender: TObject);
begin
  BackToView;
  PathMaker.ClearPoints;
end;

procedure Twnd_path.CreateClick(Sender: TObject);
begin
  BackToView;       // aplica lo que se estuviera escribiendo
  PathMaker.Make;
end;

{ ---- Las piezas ---- }

procedure Twnd_path.ShowPieces;
var
  i, count: integer;
begin
  count  := Length(PathMaker.Kinds);
  FFirst := EnsureRange(FFirst, 0, Max(0, count - PIECE_ROWS));
  for i := 0 to PIECE_ROWS - 1 do
    with FPieces[i] do
    begin
      back.Visible := FFirst + i < count;
      if back.Visible = False then
        continue;
      PathMaker.Prepare(FFirst + i);
      name.Caption := IntToStr(PathMaker.Kinds[FFirst + i].id) + ' ' + findIDE(PathMaker.Kinds[FFirst + i].id, False).ModelName;
      name.Hint    := name.Caption;
      amount.Text  := IntToStr(PathMaker.Kinds[FFirst + i].amount);
      image.Invalidate;
      if face.Caption <> FaceText(PathMaker.Kinds[FFirst + i].face) then
        face.Caption := FaceText(PathMaker.Kinds[FFirst + i].face);
      // en amarillo si tienen algo puesto
      MarkButton(edit, PathMaker.Customized(FFirst + i));
      if PathMaker.Customized(FFirst + i) = False then
        edit.Color := OVERLAY_BACK;
      MarkButton(face, (PathMaker.Kinds[FFirst + i].face.mode <> fmPath) or (PathMaker.Kinds[FFirst + i].face.turn <> 0));
      if face.Font.Color <> OVERLAY_MARK then
        face.Color := OVERLAY_BACK;
    end;
  FHead.Caption := Tr('Pieces');
  if count > 1 then
    FHead.Caption := Format(Tr('Pieces (%d), in this order'), [count]);
  FEmpty.Visible := count = 0;
  FMore.Visible  := count > PIECE_ROWS;
  FMore.Caption  := Format(Tr('%d to %d of %d. The mouse wheel shows the rest.'), [FFirst + 1, FFirst + PIECE_ROWS, count]);
end;

procedure Twnd_path.PaintImage(Sender: TObject);
var
  index: integer;
begin
  index := FFirst + TControl(Sender).Tag;
  if (index < Length(PathMaker.Kinds)) and (PathMaker.Kinds[index].image <> nil) then
    with TPaintBox(Sender) do
    begin
      Canvas.AntialiasingMode := amOn;
      Canvas.StretchDraw(ClientRect, PathMaker.Kinds[index].image);
    end;
end;

procedure Twnd_path.AddClick(Sender: TObject);
var
  id: integer;
begin
  if Length(PathMaker.Kinds) >= MAX_KINDS then
  begin
    ShowToast(Format(Tr('A path holds up to %d different pieces'), [MAX_KINDS]));
    exit;
  end;
  id := ChooseObject(Tr('Add a piece to the path'));
  BackToView;
  if (id < 0) or (PathMaker.Add(id, 1) = False) then
    exit;
  FFirst := MAX_KINDS;     // la ultima, a la vista
  ShowPieces;
  Changed;
end;

procedure Twnd_path.AddSelectedClick(Sender: TObject);
var
  i, gap, added: integer;
  line: string;
  inst: TINST;
begin
  added := 0;
  PathMaker.AllowSame := False;     // de varias iguales, una
  for i := 0 to GtaEditor.lb_selection.Items.Count - 1 do
  begin
    line := GtaEditor.lb_selection.Items[i];     // "archivo objeto"
    gap  := Pos(' ', line);
    inst := city.IPL[StrToInt(Copy(line, 1, gap - 1))].InstObjects[StrToInt(Copy(line, gap + 1, MaxInt))];
    Inc(added, Ord(PathMaker.Add(inst.id, 1, SAME_GROUP, inst)));
  end;
  PathMaker.AllowSame := True;
  BackToView;
  if GtaEditor.lb_selection.Items.Count = 0 then
    ShowToast(Tr('Nothing is selected in the map'))
  else if (added = 0) and (Length(PathMaker.Kinds) >= MAX_KINDS) then
    ShowToast(Format(Tr('A path holds up to %d different pieces'), [MAX_KINDS]))
  else if added = 0 then
    ShowToast(Tr('There is nothing new to add to the path'))
  else
  begin
    FFirst := MAX_KINDS;
    ShowPieces;
    Changed;
  end;
end;

procedure Twnd_path.SetAmount(row, value: integer);
begin
  if FFirst + row >= Length(PathMaker.Kinds) then
    exit;
  value := EnsureRange(value, 1, MAX_REPEAT);
  if value <> PathMaker.Kinds[FFirst + row].amount then
  begin
    PathMaker.Kinds[FFirst + row].amount := value;
    Changed;
  end;
  FPieces[row].amount.Text := IntToStr(value);
end;

procedure Twnd_path.StepClick(Sender: TObject);
var
  row: integer;
begin
  row := TControl(Sender).Tag;
  BackToView;
  if Sender = FPieces[row].less then
    SetAmount(row, PathMaker.Kinds[FFirst + row].amount - 1)
  else
    SetAmount(row, PathMaker.Kinds[FFirst + row].amount + 1);
end;

procedure Twnd_path.AmountExit(Sender: TObject);
var
  row: integer;
begin
  row := TControl(Sender).Tag;
  if FFirst + row < Length(PathMaker.Kinds) then
    SetAmount(row, StrToIntDef(FPieces[row].amount.Text, PathMaker.Kinds[FFirst + row].amount));
end;

procedure Twnd_path.PieceEditClick(Sender: TObject);
begin
  BackToView;
  if wnd_pathface <> nil then
    wnd_pathface.HidePanel;
  if wnd_brushobject = nil then
    wnd_brushobject := Twnd_brushobject.Create(GtaEditor);
  wnd_brushobject.Open(PathMaker, FFirst + TControl(Sender).Tag);
end;

procedure Twnd_path.FaceClick(Sender: TObject);
begin
  BackToView;
  if wnd_brushobject <> nil then
    wnd_brushobject.HidePanel;
  if wnd_pathface = nil then
    wnd_pathface := Twnd_pathface.Create(GtaEditor);
  wnd_pathface.Open(FFirst + TControl(Sender).Tag);
end;

procedure Twnd_path.RemoveClick(Sender: TObject);
begin
  BackToView;
  CloseSides;     // el suyo puede ser este, o cambiar de numero
  PathMaker.Remove(FFirst + TControl(Sender).Tag);
  PathMaker.Pieces := nil;      // eran con las de antes
  ShowPieces;
  Changed;
end;

{ ---- Los caminos del mapa ---- }

procedure Twnd_path.ShowPaths;
var
  i, n: integer;

  procedure Put(where: TLabel; const words: string);
  begin
    if where.Caption <> words then
      where.Caption := words;
  end;

begin
  FListTime := GetTickCount64;
  FLive := nil;
  for i := 0 to High(Paths) do
    if PathAlive(Paths[i]) then
    begin
      SetLength(FLive, Length(FLive) + 1);
      FLive[High(FLive)] := i;
    end;
  FFirstPath := EnsureRange(FFirstPath, 0, Max(0, Length(FLive) - PATH_ROWS));
  for i := 0 to PATH_ROWS - 1 do
    with FPaths[i] do
    begin
      back.Visible := FFirstPath + i < Length(FLive);
      if back.Visible = False then
        continue;
      Put(name, PathName(Paths[FLive[FFirstPath + i]]));
      n := PathCount(Paths[FLive[FFirstPath + i]]);
      if n = 1 then
        Put(count, Tr('1 piece'))
      else
        Put(count, Format(Tr('%d pieces'), [n]));
    end;
  FNone.Visible := FLive = nil;
  FMorePaths.Visible := Length(FLive) > PATH_ROWS;
  Put(FMorePaths, Format(Tr('%d to %d of %d. The mouse wheel shows the rest.'), [FFirstPath + 1, FFirstPath + PATH_ROWS, Length(FLive)]));
end;

procedure Twnd_path.GoClick(Sender: TObject);
begin
  BackToView;
  if FFirstPath + TControl(Sender).Tag <= High(FLive) then
    PathMaker.ShowPath(Paths[FLive[FFirstPath + TControl(Sender).Tag]]);
end;

procedure Twnd_path.EditClick(Sender: TObject);
var
  path: TMadePath;
begin
  if FFirstPath + TControl(Sender).Tag > High(FLive) then
    exit;
  path := Paths[FLive[FFirstPath + TControl(Sender).Tag]];
  CloseSides;
  if Sqrt(Sqr(Camera.Position[0] - path.points[0][0]) + Sqr(Camera.Position[1] - path.points[0][1])) > FAR_AWAY then
    PathMaker.ShowPath(path);
  PathMaker.Edit(path);
  PathMaker.Marking := True;
  FFirst := 0;
  FTabs.Index := 0;
  TabChange(nil);
  ShowOptions;
  ShowPieces;
end;

procedure Twnd_path.DeleteClick(Sender: TObject);
begin
  BackToView;
  if FFirstPath + TControl(Sender).Tag <= High(FLive) then
    PathMaker.DeletePath(Paths[FLive[FFirstPath + TControl(Sender).Tag]]);
  ShowPaths;
end;

end.
