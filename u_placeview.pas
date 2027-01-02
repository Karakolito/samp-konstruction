{ Un lugar del mapa visto desde dentro, dibujado como en el editor: con su luz, su agua y
  sus texturas. Lo usa "New Map".

    vista := TPlaceView.Create(Self);     // y Parent y SetBounds
    vista.Go(x, y, z, 1, 0);              // los ojos, y hacia donde miran: norte y arriba
    vista.SetFloor(id, low, high, x, y, z);    // un piso que aun no esta en el mapa; id 0, ninguno

  Arrastrando se mira alrededor, con el raton oculto y sujeto hasta soltarlo. Con el foco se mueve con las teclas de volar del editor, y
  con el boton derecho mas deprisa; la rueda avanza. Los modelos que falten se van cargando
  y apareciendo. Oculta no gasta nada. }
unit u_placeview;

{$mode delphi}

interface

uses
  u_lang, Windows, Messages, Classes, SysUtils, Math, Types, Graphics, Controls, ExtCtrls, CameraClass,
  u_freecamera, u_objfinder, u_Objects;

type
  TPlaceView = class(TCustomControl)
  private
    FTimer: TTimer;
    FCanvas: THiddenCanvas;
    FCam: TCamera;
    FFly: TFreeCamera;
    FFloor: TINST;
    FPixels: array of longword;     // la imagen, a SHARP veces su medida
    FPlaced, FFailed, FDrag, FFast: boolean;
    FMouse: TPoint;                 // donde estaba el raton al empezar a arrastrar
    FTick: int64;
    procedure Tick(Sender: TObject);
    procedure Render;
    procedure DropCanvas;
    procedure LookAround;
    procedure EndLook;
    procedure WMEraseBkgnd(var msg: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: integer; MousePos: TPoint): boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Go(x, y, z, north, up: single);
    // low y high: lo que ocupa el modelo. La superficie queda en ese punto.
    procedure SetFloor(id: integer; const low, high: array of single; x, y, z: single);
  end;

var
  opt_placeview: boolean = True;    // si "New Map" la muestra

implementation

uses
  LCLType, OpenGL12, u_overlay, u_theme, u_hotkeys, u_edit;

const
  SHARP   = 2;      // se dibuja a ese multiplo y se reduce, para suavizarla
  LOAD_MS = 20;     // en cada imagen, para cargar modelos
  STEP_MS = 30;

constructor TPlaceView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  CaptureMouseButtons := [mbLeft, mbRight];
  Cursor := crSizeAll;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled  := False;
  FTimer.Interval := STEP_MS;
  FTimer.OnTimer  := Tick;
end;

destructor TPlaceView.Destroy;
begin
  FTimer.Enabled := False;
  EndLook;
  DropCanvas;
  FFloor.Free;
  if FPlaced and (loadnext <> nil) then
    loadnext.Clear;    // el editor pide otra vez lo que vea
  inherited Destroy;
end;

procedure TPlaceView.DropCanvas;
begin
  if FCanvas.id <> 0 then
    FreeCanvas(FCanvas);
end;

procedure TPlaceView.Resize;
begin
  inherited Resize;
  DropCanvas;
  FPixels := nil;
end;

procedure TPlaceView.Go(x, y, z, north, up: single);
begin
  FillChar(FFly, SizeOf(FFly), 0);
  FCam.Position[0] := x;
  FCam.Position[1] := y;
  FCam.Position[2] := z;
  FCam.View := FCam.Position;
  FCam.View[1] := y + north;
  FCam.View[2] := z + up;
  FCam.UpVector[0] := 0;
  FCam.UpVector[1] := 0;
  FCam.UpVector[2] := 1;
  loadnext.Clear;      // lo que faltase del lugar anterior
  FPlaced        := True;
  FTimer.Enabled := True;
  QueryPerformanceCounter(FTick);
end;

procedure TPlaceView.SetFloor(id: integer; const low, high: array of single; x, y, z: single);
begin
  FreeAndNil(FFloor);
  if id = 0 then
    exit;
  FFloor := TINST.Create;
  FFloor.id    := id;
  FFloor.LoadedModelIndex := -1;
  FFloor.rw    := 1;
  FFloor.lod   := -1;
  FFloor.added := True;
  FFloor.rootlod     := True;
  FFloor.Location[0] := x;
  FFloor.Location[1] := y;
  FFloor.Location[2] := z;
  GtaEditor.settlefloor(FFloor, low, high);
end;

procedure TPlaceView.Tick(Sender: TObject);
var
  now, freq: int64;
  keys: LCLType.TKeyboardState;
  forward_, side: integer;
  fast: boolean;
begin
  // se cambio de ventana o se cerro con el boton pulsado, y no llego el aviso
  if FDrag and ((MouseCapture = False) or (IsVisible = False)) then
    EndLook;
  if (FPlaced = False) or FFailed or (IsVisible = False) then
    exit;
  QueryPerformanceCounter(now);
  QueryPerformanceFrequency(freq);
  forward_ := 0;
  side     := 0;
  fast     := FDrag and FFast;
  if Focused and Windows.GetKeyboardState(Windows.TKeyboardState(keys)) then
  begin
    forward_ := Ord(HotkeyHeld(hkForward, keys)) - Ord(HotkeyHeld(hkBack, keys));
    side     := Ord(HotkeyHeld(hkRight, keys)) - Ord(HotkeyHeld(hkLeft, keys));
    fast     := fast and ((forward_ <> 0) or (side <> 0));
  end;
  FFly.Update(FCam, (now - FTick) / freq, forward_, side, fast and HotkeyHeld(hkFast, keys),
    (fast = False) and ((forward_ <> 0) or (side <> 0)));
  FTick := now;
  GtaEditor.StreamView(LOAD_MS);
  Render;
  Repaint;
end;

procedure TPlaceView.Render;
var
  w, h: integer;
begin
  w := ClientWidth * SHARP;
  h := ClientHeight * SHARP;
  if FCanvas.id = 0 then
  begin
    FFailed := MakeCanvas(Max(w, h), FCanvas) = False;
    if FFailed then
    begin
      UseCanvas(0);
      exit;
    end;
    SetLength(FPixels, w * h);
  end;
  UseCanvas(FCanvas.id);
  try
    GtaEditor.drawplace(FCam, w, h, FFloor);
    glPixelStorei(GL_PACK_ALIGNMENT, 4);
    glReadPixels(0, 0, w, h, GL_BGRA_EXT, GL_UNSIGNED_BYTE, @FPixels[0]);
  finally
    UseCanvas(0);
  end;
end;

procedure TPlaceView.WMEraseBkgnd(var msg: TWMEraseBkgnd);
begin
  msg.Result := 1;
end;

procedure TPlaceView.Paint;
var
  info: Windows.BITMAPINFO;
  words: string;
begin
  if (FPixels <> nil) and FPlaced then
  begin
    FillChar(info, SizeOf(info), 0);
    with info.bmiHeader do
    begin
      biSize     := SizeOf(info.bmiHeader);
      biWidth    := ClientWidth * SHARP;
      biHeight   := ClientHeight * SHARP;    // positiva: empieza por abajo, como OpenGL
      biPlanes   := 1;
      biBitCount := 32;
    end;
    SetStretchBltMode(Canvas.Handle, HALFTONE);
    StretchDIBits(Canvas.Handle, 0, 0, ClientWidth, ClientHeight, 0, 0, ClientWidth * SHARP, ClientHeight * SHARP,
      @FPixels[0], info, DIB_RGB_COLORS, SRCCOPY);
    exit;
  end;
  words := Tr('Click the map to stand there');
  if FFailed then
    words := Tr('The graphics driver cannot draw this place');
  Canvas.Font        := Font;
  Canvas.Font.Color  := OVERLAY_DIM;
  Canvas.Brush.Color := OVERLAY_FIELD;
  Canvas.Pen.Color   := OVERLAY_LINE;
  Canvas.Rectangle(0, 0, ClientWidth, ClientHeight);
  Canvas.TextOut((ClientWidth - Canvas.TextWidth(words)) div 2, ClientHeight div 2 - 8, words);
end;

// Gira lo que se haya movido el raton, que vuelve al centro: asi no choca con los bordes.
procedure TPlaceView.LookAround;
var
  middle, at: TPoint;
begin
  middle := ClientToScreen(Types.Point(ClientWidth div 2, ClientHeight div 2));
  if GetCursorPos(at) and ((at.X <> middle.X) or (at.Y <> middle.Y)) then
  begin
    FFly.Look(at.X - middle.X, at.Y - middle.Y);
    SetCursorPos(middle.X, middle.Y);
  end;
end;

// Suelta el raton, que vuelve a donde estaba.
procedure TPlaceView.EndLook;
begin
  if FDrag = False then
    exit;
  FDrag  := False;
  Cursor := crSizeAll;
  SetCursorPos(FMouse.X, FMouse.Y);
end;

procedure TPlaceView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  middle: TPoint;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if CanFocus then
    SetFocus;
  if (FPlaced = False) or FFailed or not (Button in [mbLeft, mbRight]) then
    exit;
  FFast := ssRight in Shift;
  if FDrag then
    exit;       // ya se arrastraba con el otro boton
  FDrag := True;
  GetCursorPos(FMouse);
  middle := ClientToScreen(Types.Point(ClientWidth div 2, ClientHeight div 2));
  SetCursorPos(middle.X, middle.Y);
  Cursor := crNone;
end;

procedure TPlaceView.MouseMove(Shift: TShiftState; X, Y: integer);
begin
  inherited MouseMove(Shift, X, Y);
  if FDrag then
    if Shift * [ssLeft, ssRight] = [] then
      EndLook
    else
      LookAround;
end;

procedure TPlaceView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if FDrag = False then
    exit;
  FFast := ssRight in Shift;
  if Shift * [ssLeft, ssRight] = [] then
    EndLook
  else
    MouseCapture := True;    // sigue pulsado el otro
end;

function TPlaceView.DoMouseWheel(Shift: TShiftState; WheelDelta: integer; MousePos: TPoint): boolean;
begin
  FFly.Glide(WheelDelta * 0.1);
  Result := True;
end;

end.
