{ Camara libre de la vista 3D.

  Se actualiza una vez por imagen con el tiempo transcurrido, asi que la
  velocidad no depende de los FPS ni de la repeticion de teclas de Windows.

  Uso, en el bucle de dibujado:
    FreeCamera.Look(dx, dy);                       // pixeles que movio el raton
    FreeCamera.Update(Camera, dt, adelante, lado, turbo);
  o, para ir despacio y a velocidad constante:
    FreeCamera.Update(Camera, dt, adelante, lado, False, True);
  y en la rueda del raton:
    FreeCamera.Glide(unidades);

  CameraSettings son los ajustes del panel "Camera", que guarda saveeditorinfo.

  Si otra parte del programa cambia Camera (marcadores, ir a un objeto...), se
  continua desde la posicion nueva. }
unit u_freecamera;

interface

uses
  Math, CameraClass;

const
  // Con el boton derecho se arranca a cam_speed_start, en unidades del juego por segundo, y se
  // llega a csFast en cam_speed_ramp segundos, menos cuanto mayor es csAccel.
  cam_speed_start = 40;
  cam_speed_ramp  = 3.0;
  cam_turbo       = 4;     // multiplicador con Control

  // Suavizado: segundos en recorrer ~63% del cambio. Menos es mas directo.
  cam_smooth_move  = 0.10;
  cam_smooth_look  = 0.03;
  cam_smooth_wheel = 0.10;

  cam_look_speed = 1 / 500;     // radianes por pixel
  cam_max_pitch  = 85 * Pi / 180;
  cam_max_step   = 0.1;         // tras un paron no se avanza mas que esto

type
  // Velocidad constante sin el boton derecho y la mayor con el, en unidades por segundo;
  // aceleracion y sensibilidad del raton, en %.
  TCameraSetting = (csSlow, csFast, csAccel, csLook);

const
  CAMERA_DEFAULT: array[TCameraSetting] of integer = (25, 500, 100, 100);
  CAMERA_MIN: array[TCameraSetting] of integer     = (1, 10, 10, 10);
  CAMERA_MAX: array[TCameraSetting] of integer     = (500, 5000, 1000, 1000);

var
  CameraSettings: array[TCameraSetting] of integer = (25, 500, 100, 100);

type
  TFreeCamera = object
  private
    pos, vel: array[0..2] of double;
    yaw, pitch: double;
    pendyaw, pendpitch, pendglide: double; // lo que falta por aplicar
    held: double;                          // segundos con teclas pulsadas
    lastpos, lastview: array[0..2] of single;
    procedure Sync(const cam: TCamera);
  public
    procedure Look(dx, dy: integer);
    procedure Glide(units: double);
    // forward y side valen -1, 0 o 1.
    procedure Update(var cam: TCamera; dt: double; forward, side: integer; turbo: boolean; walk: boolean = False);
    function Moving: boolean;
  end;

implementation

procedure TFreeCamera.Sync(const cam: TCamera);
var
  i: integer;
  changed: boolean;
  d: array[0..2] of double;
begin
  changed := False;
  for i := 0 to 2 do
    if (cam.Position[i] <> lastpos[i]) or (cam.View[i] <> lastview[i]) then
      changed := True;
  if not changed then
    exit;

  for i := 0 to 2 do
  begin
    pos[i] := cam.Position[i];
    d[i]   := cam.View[i] - cam.Position[i];
  end;
  yaw   := ArcTan2(d[1], d[0]);
  pitch := ArcTan2(d[2], Sqrt(Sqr(d[0]) + Sqr(d[1])));
end;

procedure TFreeCamera.Look(dx, dy: integer);
var
  speed: double;
begin
  speed     := cam_look_speed * CameraSettings[csLook] / 100;
  pendyaw   := pendyaw - dx * speed;
  pendpitch := pendpitch - dy * speed;
end;

procedure TFreeCamera.Glide(units: double);
begin
  pendglide := pendglide + units;
end;

function TFreeCamera.Moving: boolean;
begin
  Result := (Abs(vel[0]) + Abs(vel[1]) + Abs(vel[2]) > 0.5) or
    (Abs(pendyaw) + Abs(pendpitch) > 0.001) or (Abs(pendglide) > 0.05);
end;

procedure TFreeCamera.Update(var cam: TCamera; dt: double; forward, side: integer; turbo: boolean; walk: boolean = False);
var
  i: integer;
  k, step, speed, len, start, ramp: double;
  dir, want: array[0..2] of double;
begin
  dt := EnsureRange(dt, 0, cam_max_step);
  if (forward = 0) and (side = 0) then
    held := 0
  else
    held := held + dt;

  if (held = 0) and not Moving then
  begin
    for i := 0 to 2 do
      vel[i] := 0;
    pendyaw   := 0;
    pendpitch := 0;
    pendglide := 0;
    exit;
  end;

  Sync(cam);

  // giro
  k     := 1 - Exp(-dt / cam_smooth_look);
  yaw   := yaw + pendyaw * k;
  // el limite no se impone a una vista que ya lo superaba hasta que se gira
  if pendpitch <> 0 then
    pitch := EnsureRange(pitch + pendpitch * k, -cam_max_pitch, cam_max_pitch);
  pendyaw   := pendyaw * (1 - k);
  pendpitch := pendpitch * (1 - k);

  dir[0] := Cos(pitch) * Cos(yaw);
  dir[1] := Cos(pitch) * Sin(yaw);
  dir[2] := Sin(pitch);

  // velocidad que piden las teclas; en diagonal no se va mas rapido
  want[0] := dir[0] * forward + Sin(yaw) * side;
  want[1] := dir[1] * forward - Cos(yaw) * side;
  want[2] := dir[2] * forward;
  len := Sqrt(Sqr(want[0]) + Sqr(want[1]) + Sqr(want[2]));
  start := Min(cam_speed_start, CameraSettings[csFast]);
  ramp  := cam_speed_ramp * 100 / CameraSettings[csAccel];
  speed := start * Power(CameraSettings[csFast] / start, Min(held / ramp, 1));
  if turbo then
    speed := speed * cam_turbo;
  if walk then
    speed := CameraSettings[csSlow];
  if len > 0.001 then
    speed := speed / len;

  k    := 1 - Exp(-dt / cam_smooth_wheel);
  step := pendglide * k;
  pendglide := pendglide - step;

  // El desplazamiento es la integral exacta de la velocidad suavizada: el
  // recorrido sale igual a 20 que a 144 FPS.
  k := 1 - Exp(-dt / cam_smooth_move);
  for i := 0 to 2 do
  begin
    want[i] := want[i] * speed;
    if walk then
      vel[i] := want[i];   // arranca ya a su velocidad
    pos[i]  := pos[i] + want[i] * dt + (vel[i] - want[i]) * cam_smooth_move * k + dir[i] * step;
    vel[i]  := vel[i] + (want[i] - vel[i]) * k;

    cam.Position[i] := pos[i];
    cam.View[i]     := pos[i] + dir[i] * 10; // lejos, para no perder precision
    lastpos[i]  := cam.Position[i];
    lastview[i] := cam.View[i];
  end;
  if walk then
    held := 0;   // no cuenta para acelerar despues
end;

end.
