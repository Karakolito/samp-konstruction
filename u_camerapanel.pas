{ Panel "Camera", que se abre con el icono de la esquina superior derecha de la
  vista: posicion de la camara y punto al que mira, ir a una coordenada, los ajustes
  de su movimiento (CameraSettings, en u_freecamera) y las posiciones guardadas del
  mapa (ver u_rawpos). }
unit u_camerapanel;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Types, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  LCLType, Clipbrd, Trackbar_32, u_overlay, u_theme, u_rawpos, u_Objects, u_freecamera;

type
  Twnd_camera = class(TOverlayPanel)
  private
    FPosition, FTarget: TLabel;
    FGoTo: TEdit;
    FTitle_, FEmpty: TLabel;           // de las posiciones guardadas
    FPlace, FPlaceCar, FCar: TLabel;   // colocar un personaje, un vehiculo, y cual
    FList: TListBox;         // cada linea: nota, tabulador y coordenadas; en Objects, el objeto
    FListed, FMarked: string;   // lo que hay en ella, y lo que habia elegido
    FBars: array[TCameraSetting] of TTrackbar_32;   // en proporcion: ver BarValue
    FValues: array[TCameraSetting] of TEdit;
    FShowing: boolean;       // se estan poniendo al dia, no los cambia la persona
    FTimer: TTimer;          // refresca las coordenadas y la lista mientras se ve
    procedure ShowSettings;
    procedure SetSetting(setting: TCameraSetting; value: integer);
    procedure BarChange(Sender: TObject);
    procedure BarUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ReturnFocus(data: PtrInt);
    procedure ValueDone(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure UpdateList;
    procedure DrawLine(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    function LineAt(x, y: integer): integer;
    procedure ListDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ListUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ListDouble(Sender: TObject);
    procedure PlaceClick(Sender: TObject);
    procedure CarClick(Sender: TObject);
    procedure CopyAllClick(Sender: TObject);
    procedure ShowCoords(Sender: TObject);
    procedure GoClick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure BackToView;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Open;
    procedure HidePanel; override;
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_camera: Twnd_camera;

implementation

uses
  u_edit, u_gllabel, u_objfinder;

const
  PANEL_WIDTH  = 330;
  MOVE_H       = 130;    // lo que ocupan los ajustes del movimiento
  BAR_STEPS    = 200;
  SETTING_TEXT: array[TCameraSetting] of string = {tr} ('Slow speed', 'Fast speed', 'Acceleration %', 'Sensitivity %');
  SETTING_HINT: array[TCameraSetting] of string = {tr} (
    'Moving with the keys, without the right button. Units per second',
    'The highest one, holding the right button. Units per second. Ctrl multiplies it by 4',
    'How soon it reaches the fast speed. 100 takes 3 seconds; 200, half of that',
    'How much the view turns when you move the mouse');
  PANEL_HEIGHT = 399 + MOVE_H;
  LIST_LINE    = 34;
  LIST_LINES   = 5;      // las que se ven a la vez
  GO_DISTANCE  = 15;     // a la que queda la camara del punto pedido

{ Twnd_camera }

constructor Twnd_camera.Create(AOwner: TComponent);
var
  top: TPanel;
  setting: TCameraSetting;
  y: integer;

  function text(const caption_: string; x, y: integer; color: TColor): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent     := top;
    Result.Caption    := caption_;
    Result.Font.Color := color;
    Result.SetBounds(x, y, 200, 16);
  end;

  function button(const caption_: string; x, y, w: integer; click: TNotifyEvent): TLabel;
  begin
    Result := MakeButton(top, caption_, click);
    Result.SetBounds(x, y, w, 21);
  end;

begin
  inherited Create(AOwner);
  Title := Tr('Camera');

  top := TPanel.Create(Self);
  top.Parent := Self;
  top.SetBounds(0, 40, PANEL_WIDTH - 16, 359 + MOVE_H);   // debajo del titulo
  top.Align := alTop;
  top.BevelOuter  := bvNone;
  top.ParentColor := True;

  text(Tr('Position'), 2, 8, OVERLAY_DIM);
  FPosition := text('', 72, 8, OVERLAY_TEXT);
  text(Tr('Looking at'), 2, 28, OVERLAY_DIM);
  FTarget := text('', 72, 28, OVERLAY_TEXT);
  button(Tr('Copy as SA-MP code'), 2, 50, 130, CopyClick);

  text(Tr('Go to'), 2, 86, OVERLAY_DIM);
  FGoTo := TEdit.Create(Self);
  FGoTo.Parent := top;
  StyleField(FGoTo);
  FGoTo.SetBounds(72, 85, 186, 19);
  FGoTo.TextHint := 'X, Y, Z';
  button(Tr('Go'), 264, 84, 48, GoClick);

  text(Tr('Movement'), 2, 119, OVERLAY_TEXT).Font.Style := [fsBold];
  button(Tr('Reset'), 256, 116, 56, ResetClick);
  for setting := Low(TCameraSetting) to High(TCameraSetting) do
  begin
    y := 145 + Ord(setting) * 24;
    with text(Tr(SETTING_TEXT[setting]), 2, y, OVERLAY_DIM) do
    begin
      Hint     := Tr(SETTING_HINT[setting]);
      ShowHint := True;
    end;
    FBars[setting] := TTrackbar_32.Create(Self);
    FBars[setting].Parent := top;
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
    FValues[setting] := TEdit.Create(Self);
    FValues[setting].Parent := top;
    StyleField(FValues[setting]);
    with FValues[setting] do
    begin
      NumbersOnly := True;
      MaxLength   := 4;
      Tag         := Ord(setting);
      SetBounds(264, y - 2, 48, 19);
      OnExit      := ValueDone;
    end;
  end;

  FTitle_ := text(Tr('Raw positions'), 2, 119 + MOVE_H, OVERLAY_TEXT);
  FTitle_.Font.Style := [fsBold];
  button(Tr('Copy all'), 240, 116 + MOVE_H, 72, CopyAllClick);
  FPlace    := button(Tr('Character'), 2, 142 + MOVE_H, 76, PlaceClick);
  FPlaceCar := button(Tr('Vehicle'), 82, 142 + MOVE_H, 66, PlaceClick);
  FCar      := button('', 152, 142 + MOVE_H, 160, CarClick);
  FList := TListBox.Create(Self);
  FList.Parent      := top;
  FList.Style       := lbOwnerDrawFixed;
  FList.ItemHeight  := LIST_LINE;
  FList.BorderStyle := bsNone;
  FList.Color       := OVERLAY_FIELD;
  FList.SetBounds(2, 169 + MOVE_H, 310, LIST_LINE * LIST_LINES);
  FList.OnDrawItem  := DrawLine;
  FList.OnMouseDown := ListDown;
  FList.OnMouseUp   := ListUp;
  FList.OnDblClick  := ListDouble;
  FEmpty := text(Tr('None yet. Choose above what to place.'), 10, 179 + MOVE_H, OVERLAY_DIM);
  text(Tr('Click selects, double-click goes to it.'), 2, 343 + MOVE_H, OVERLAY_DIM);

  FListed := #0;   // para que la primera vez se ponga al dia aunque no haya ninguna

  FTimer := TTimer.Create(Self);
  FTimer.Enabled  := False;
  FTimer.Interval := 100;
  FTimer.OnTimer  := ShowCoords;
end;

destructor Twnd_camera.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  inherited;
end;

procedure Twnd_camera.Open;
begin
  ShowSettings;
  ShowCoords(nil);
  ShowOver(GtaEditor.GlPanel, 0, PANEL_WIDTH, PANEL_HEIGHT);
  FTimer.Enabled := True;
  GtaEditor.cameraicon.Active := True;
end;

procedure Twnd_camera.HidePanel;
begin
  inherited;
  FTimer.Enabled := False;
  GtaEditor.cameraicon.Active := False;
end;

function Twnd_camera.KeyPress_(key: word): boolean;
begin
  Result := False;
  if key <> VK_RETURN then
    exit;
  if GtaEditor.ActiveControl = FGoTo then
  begin
    GoClick(nil);
    Result := True;
  end
  else if (GtaEditor.ActiveControl is TEdit) and (GtaEditor.ActiveControl.Owner = Self) then
  begin
    BackToView;    // al salir del campo se aplica
    Result := True;
  end;
end;

{ ---- Movimiento ---- }

// El valor de una posicion de la barra. Va en proporcion: cada paso cambia lo mismo, en
// porcentaje, a 5 que a 5000. Se redondea a dos cifras.
function BarValue(setting: TCameraSetting; position: integer): integer;
var
  value, unit_: double;
begin
  value  := CAMERA_MIN[setting] * Power(CAMERA_MAX[setting] / CAMERA_MIN[setting], position / BAR_STEPS);
  unit_  := Max(1, Power(10, Floor(Log10(value) + 1E-9) - 1));
  Result := EnsureRange(Round(Round(value / unit_) * unit_), CAMERA_MIN[setting], CAMERA_MAX[setting]);
end;

procedure Twnd_camera.ShowSettings;
var
  setting: TCameraSetting;
begin
  FShowing := True;
  try
    for setting := Low(TCameraSetting) to High(TCameraSetting) do
    begin
      FBars[setting].Position := Round(BAR_STEPS * Ln(CameraSettings[setting] / CAMERA_MIN[setting]) /
        Ln(CAMERA_MAX[setting] / CAMERA_MIN[setting]));
      FValues[setting].Text := IntToStr(CameraSettings[setting]);
    end;
  finally
    FShowing := False;
  end;
end;

procedure Twnd_camera.SetSetting(setting: TCameraSetting; value: integer);
begin
  CameraSettings[setting] := EnsureRange(value, CAMERA_MIN[setting], CAMERA_MAX[setting]);
  ShowSettings;
end;

procedure Twnd_camera.BarChange(Sender: TObject);
var
  setting: TCameraSetting;
begin
  if FShowing then
    exit;
  setting := TCameraSetting(TControl(Sender).Tag);
  CameraSettings[setting] := BarValue(setting, FBars[setting].Position);
  FValues[setting].Text   := IntToStr(CameraSettings[setting]);
end;

// Al soltarla: el teclado vuelve a la vista, para probar.
procedure Twnd_camera.BarUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  GtaEditor.saveeditorinfo;
  Application.QueueAsyncCall(ReturnFocus, 0);
end;

procedure Twnd_camera.ReturnFocus(data: PtrInt);
begin
  BackToView;
end;

// Se ha escrito un valor. Vacio, se queda el que habia.
procedure Twnd_camera.ValueDone(Sender: TObject);
var
  setting: TCameraSetting;
  value: integer;
begin
  setting := TCameraSetting(TControl(Sender).Tag);
  value   := StrToIntDef(FValues[setting].Text, CameraSettings[setting]);
  if value <> CameraSettings[setting] then
  begin
    SetSetting(setting, value);
    GtaEditor.saveeditorinfo;
  end
  else
    ShowSettings;
end;

procedure Twnd_camera.ResetClick(Sender: TObject);
var
  setting: TCameraSetting;
begin
  for setting := Low(TCameraSetting) to High(TCameraSetting) do
    CameraSettings[setting] := CAMERA_DEFAULT[setting];
  ShowSettings;
  GtaEditor.saveeditorinfo;
  BackToView;
end;

procedure Twnd_camera.BackToView;
begin
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
end;

procedure Twnd_camera.ShowCoords(Sender: TObject);
begin
  FPosition.Caption := Format('%.3f, %.3f, %.3f', [Camera.Position[0], Camera.Position[1], Camera.Position[2]]);
  FTarget.Caption   := Format('%.3f, %.3f, %.3f', [Camera.View[0], Camera.View[1], Camera.View[2]]);
  UpdateList;
end;

{ ---- Posiciones guardadas ---- }

procedure Twnd_camera.PlaceClick(Sender: TObject);
var
  model: integer;
begin
  if maploaded = False then
    exit;
  model := SKIN_ID;
  if Sender = FPlaceCar then
    model := RawPlacer.Vehicle;
  if RawPlacer.Active and (RawPlacer.Model = model) then
    RawPlacer.Cancel
  else
    RawPlacer.Start(model);
  UpdateList;
  BackToView;
end;

// Al elegirlo en el buscador ya se empieza a colocar.
procedure Twnd_camera.CarClick(Sender: TObject);
begin
  if maploaded then
    GtaEditor.openobjfinder(False, True);
end;

// Pone la lista al dia, solo si algo ha cambiado: rehacerla parpadea y la desplaza.
procedure Twnd_camera.UpdateList;
var
  lines: TStringList;
  i, L, first: integer;
  now_: string;
begin
  if (FPlace.Font.Color = OVERLAY_MARK) <> (RawPlacer.Active and (RawPlacer.Model = SKIN_ID)) then
    MarkButton(FPlace, RawPlacer.Active and (RawPlacer.Model = SKIN_ID));
  if (FPlaceCar.Font.Color = OVERLAY_MARK) <> (RawPlacer.Active and (RawPlacer.Model <> SKIN_ID)) then
    MarkButton(FPlaceCar, RawPlacer.Active and (RawPlacer.Model <> SKIN_ID));
  now_ := GtaEditor.selectionname(1, RawPlacer.Vehicle) + ' '#$E2#$96#$BC;
  if FCar.Caption <> now_ then
    FCar.Caption := now_;
  if (city = nil) or (Length(city.IPL) = 0) then
    exit;
  L     := High(city.IPL);
  now_  := '';
  lines := TStringList.Create;
  try
    for i := 0 to High(city.IPL[L].InstObjects) do
      if IsRawPos(city.IPL[L].InstObjects[i]) and (city.IPL[L].InstObjects[i].deleted = False) then
        with city.IPL[L].InstObjects[i] do
        begin
          now_ := now_ + IntToStr(i) + ':' + IntToStr(id) + ' ';   // al recargar un mapa solo cambian los numeros
          lines.AddObject(note + #9 + Format('%.4f, %.4f, %.4f, %.2f', [Location[0], Location[1], Location[2], ruz]), TObject(PtrInt(i)));
        end;
    now_ := now_ + lines.Text;
    if now_ <> FListed then
    begin
      FListed := now_;
      first   := FList.TopIndex;
      FList.Items.Assign(lines);
      FList.TopIndex  := first;
      FTitle_.Caption := Tr('Raw positions');
      if lines.Count > 0 then
        FTitle_.Caption := Format(Tr('Raw positions (%d)'), [lines.Count]);
      FEmpty.Visible := lines.Count = 0;
      FList.Visible  := lines.Count > 0;
    end;
  finally
    lines.Free;
  end;
  if FMarked <> GtaEditor.lb_selection.Items.Text then
  begin
    FMarked := GtaEditor.lb_selection.Items.Text;
    FList.Invalidate;
  end;
end;

procedure Twnd_camera.DrawLine(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
var
  gap, left_, item: integer;
  words, model: string;
begin
  if (Index < 0) or (Index >= FList.Items.Count) then
    exit;
  words := FList.Items[Index];
  gap   := Pos(#9, words);
  with FList.Canvas do
  begin
    Font.Assign(FList.Font);
    Brush.Color := OVERLAY_FIELD;
    Font.Color  := OVERLAY_TEXT;
    if GtaEditor.lb_selection.Items.IndexOf(Format('%d %d', [High(city.IPL), PtrInt(FList.Items.Objects[Index])])) <> -1 then
    begin
      Brush.Color := OVERLAY_LINE;
      Font.Color  := OVERLAY_MARK;
    end;
    FillRect(ARect);
    if gap > 1 then
      TextRect(ARect, ARect.Left + 8, ARect.Top + 2, Copy(words, 1, gap - 1))
    else
      TextRect(ARect, ARect.Left + 8, ARect.Top + 2, Tr('No note'));
    Font.Color := OVERLAY_DIM;
    // de los vehiculos, cual es, a la derecha de la nota
    item := PtrInt(FList.Items.Objects[Index]);
    if GtaEditor.objectexists(High(city.IPL), item) and city.IPL[High(city.IPL)].InstObjects[item].rawcar then
    begin
      model := GtaEditor.selectionname(1, city.IPL[High(city.IPL)].InstObjects[item].id);
      left_  := ARect.Right - TextWidth(model) - 8;
      TextRect(Rect(left_ - 8, ARect.Top, ARect.Right, ARect.Top + 17), left_, ARect.Top + 2, model);
    end;
    TextRect(Rect(ARect.Left, ARect.Top + 17, ARect.Right, ARect.Bottom), ARect.Left + 8, ARect.Top + 17, Copy(words, gap + 1, MaxInt));
  end;
end;

// El objeto de la linea que hay en ese punto, o -1.
function Twnd_camera.LineAt(x, y: integer): integer;
begin
  Result := FList.ItemAtPos(Point(x, y), True);
  if Result <> -1 then
    Result := PtrInt(FList.Items.Objects[Result]);
end;

procedure Twnd_camera.ListDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and (LineAt(X, Y) <> -1) then
    GtaEditor.selectcreated(LineAt(X, Y), ssCtrl in Shift);
  UpdateList;
end;

// El teclado vuelve a la vista: Supr borra lo elegido.
procedure Twnd_camera.ListUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  BackToView;
end;

procedure Twnd_camera.ListDouble(Sender: TObject);
var
  p: TPoint;
begin
  p := FList.ScreenToClient(Mouse.CursorPos);
  if LineAt(p.X, p.Y) = -1 then
    exit;
  if wnd_objfinder = nil then
    wnd_objfinder := Twnd_objfinder.Create(GtaEditor);
  wnd_objfinder.GoToPlaced(LineAt(p.X, p.Y));
end;

procedure Twnd_camera.CopyAllClick(Sender: TObject);
var
  lines: TStringList;
  i: integer;
begin
  lines := TStringList.Create;
  try
    for i := 0 to FList.Items.Count - 1 do
      lines.Add(RawPosText(city.IPL[High(city.IPL)].InstObjects[PtrInt(FList.Items.Objects[i])], 4));
    if lines.Count = 0 then
      ShowToast(Tr('There are no raw positions yet'))
    else
    begin
      Clipboard.AsText := lines.Text;
      ShowToast(Format(Tr('Copied %d raw positions'), [lines.Count]));
    end;
  finally
    lines.Free;
  end;
  BackToView;
end;

// Con solo X e Y busca la altura del suelo.
procedure Twnd_camera.GoClick(Sender: TObject);
var
  v: array[0..2] of double;
  count: integer;
begin
  count := ReadNumbers(FGoTo.Text, v);
  if count < 2 then
  begin
    ShowToast(Tr('Write the coordinates as X, Y, Z'));
    exit;
  end;
  if count = 2 then
    v[2] := GtaEditor.groundheight(v[0], v[1]);
  GtaEditor.lookat(v[0], v[1], v[2], GO_DISTANCE);
  ShowCoords(nil);
  BackToView;
end;

procedure Twnd_camera.CopyClick(Sender: TObject);
begin
  Clipboard.AsText := GtaEditor.getcameracmds;
  ShowToast(Tr('Copied camera code'));
end;

end.
