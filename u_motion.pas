{ Animaciones cortas de los paneles: un valor que va de un sitio a otro frenando al llegar.

    TMotion     el valor. Go lo lleva hasta otro, Jump lo pone alli de golpe. OnStep avisa en
                cada paso, para redibujar o mover lo que dependa de el.
    TColorFade  el color de un control, que cambia poco a poco. En su Paint:
                  Canvas.Brush.Color := FBack.Toward(el que deberia tener);
                y el solo redibuja el control hasta llegar.

  El tiempo cuenta desde el primer paso, no desde Go: si abrir un panel tarda, la animacion se
  ve igualmente entera. Se puede cambiar de destino a medias. Con las animaciones de Windows
  desactivadas, todo llega al momento.

  Los pasos los da TGtaEditor.Idle antes de cada imagen (StepMotions) y, cuando no se dibuja,
  como al empezar o con una ventana de dialogo, un temporizador que solo corre si algo se mueve. }
unit u_motion;

{$mode delphi}

interface

uses
  Windows, Classes, SysUtils, Math, Graphics, Controls, ExtCtrls;

const
  FADE_MS   = 110;     // colores
  SLIDE_MS  = 170;     // paneles y listas

type
  TMotion = class
  private
    FFrom, FTarget, FValue, FStart: double;
    FTime: integer;
    FMoving, FStarted: boolean;
    FOnStep: TNotifyEvent;
    procedure Stop;
    procedure Step(time: double);
  protected
    procedure Changed; virtual;
  public
    constructor Create(step_: TNotifyEvent = nil);
    destructor Destroy; override;
    procedure Go(target_: double; ms: integer = SLIDE_MS);
    procedure Jump(target_: double);      // sin OnStep
    property Value: double read FValue;
    property Target: double read FTarget;
    property Moving: boolean read FMoving;
  end;

  TColorFade = class(TMotion)
  private
    FControl: TControl;
    FOld, FNew: TColor;
    FKnown: boolean;
  protected
    procedure Changed; override;
  public
    constructor Create(control: TControl);
    function Toward(color: TColor): TColor;
  end;

// De a (part = 0) a b (1).
function BlendColor(a, b: TColor; part: double): TColor;
// Si Windows tiene activadas las animaciones.
function AnimationsAllowed: boolean;
procedure StepMotions;      // antes de dibujar cada imagen
// Milisegundos, con decimales.
function PreciseTime: double;

var
  AfterStep: procedure = nil;     // tras mover todo lo de un paso

implementation

const
  FRAME_GAP = 100;     // ms sin imagenes para que siga el temporizador

var
  running: TList = nil;
  lastframe: double = 0;
  clock: TTimer = nil;

type
  TClock = class
    procedure Tick(Sender: TObject);
  end;

function PreciseTime: double;
var
  count, frequency: int64;
begin
  QueryPerformanceCounter(count);
  QueryPerformanceFrequency(frequency);
  Result := count * 1000 / frequency;
end;

function AnimationsAllowed: boolean;
const
  GET_ANIMATION = $1042;   // SPI_GETCLIENTAREAANIMATION
var
  on_: BOOL;
begin
  Result := (SystemParametersInfo(GET_ANIMATION, 0, @on_, 0) = False) or on_;
end;

function BlendColor(a, b: TColor; part: double): TColor;
var
  k: integer;
  from, to_: integer;
begin
  Result := 0;
  for k := 0 to 2 do
  begin
    from   := (a shr (8 * k)) and 255;
    to_    := (b shr (8 * k)) and 255;
    Result := Result or (Round(from + (to_ - from) * EnsureRange(part, 0, 1)) shl (8 * k));
  end;
end;

procedure StepAll;
var
  i: integer;
  time: double;
begin
  if (running = nil) or (running.Count = 0) then
    exit;
  time := PreciseTime;
  for i := running.Count - 1 downto 0 do
    if i < running.Count then      // un paso puede quitar otros
      TMotion(running[i]).Step(time);
  if Assigned(AfterStep) then
    AfterStep;
  if running.Count = 0 then
    clock.Enabled := False;
end;

procedure StepMotions;
begin
  lastframe := PreciseTime;
  StepAll;
end;

// Mientras se dibuja no hace falta: moverlos entre dos imagenes dejaria ver el fondo.
procedure TClock.Tick(Sender: TObject);
begin
  if PreciseTime - lastframe > FRAME_GAP then
    StepAll;
end;

{ TMotion }

constructor TMotion.Create(step_: TNotifyEvent);
begin
  FOnStep := step_;
end;

destructor TMotion.Destroy;
begin
  Stop;
  inherited;
end;

procedure TMotion.Stop;
begin
  if FMoving and (running <> nil) then
    running.Remove(Self);
  FMoving := False;
end;

procedure TMotion.Changed;
begin
  if Assigned(FOnStep) then
    FOnStep(Self);
end;

procedure TMotion.Jump(target_: double);
begin
  Stop;
  FTarget := target_;
  FValue  := target_;
end;

procedure TMotion.Go(target_: double; ms: integer);
begin
  if target_ = FTarget then
    exit;       // ya esta alli, o en camino
  if AnimationsAllowed = False then
  begin
    Jump(target_);
    Changed;
    exit;
  end;
  FFrom    := FValue;
  FTarget  := target_;
  FTime    := ms;
  FStarted := False;
  if FMoving then
    exit;
  FMoving := True;
  if running = nil then
  begin
    running := TList.Create;
    clock   := TTimer.Create(nil);
    clock.Enabled  := False;
    clock.Interval := 10;
    clock.OnTimer  := TClock(nil).Tick;
  end;
  running.Add(Self);
  clock.Enabled := True;
end;

procedure TMotion.Step(time: double);
var
  part: double;
begin
  if FStarted = False then
  begin
    FStarted := True;
    FStart   := time;
  end;
  part := (time - FStart) / FTime;
  if part >= 1 then
  begin
    FValue := FTarget;
    Stop;
  end
  else
    FValue := FFrom + (FTarget - FFrom) * (1 - (1 - part) * (1 - part) * (1 - part));
  Changed;
end;

{ TColorFade }

constructor TColorFade.Create(control: TControl);
begin
  inherited Create;
  FControl := control;
end;

procedure TColorFade.Changed;
begin
  FControl.Invalidate;
end;

function TColorFade.Toward(color: TColor): TColor;
begin
  if FKnown = False then
  begin
    FKnown := True;      // la primera vez sale ya con el suyo
    FOld   := color;
    FNew   := color;
    Jump(1);
  end
  else if color <> FNew then
  begin
    FOld := BlendColor(FOld, FNew, Value);
    FNew := color;
    Jump(0);
    Go(1, FADE_MS);
  end;
  Result := BlendColor(FOld, FNew, Value);
end;

finalization
  FreeAndNil(clock);
  FreeAndNil(running);    // la ventana principal se destruye despues
end.
