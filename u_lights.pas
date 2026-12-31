{ Las luces de los modelos (farolas, focos, semaforos...) y lo que iluminan, como en
  el juego. Vienen en el .dff como efectos 2dfx de tipo 0; las lee u_modelanim.

    el halo                 un brillo que mira a la camara y se suma a lo de detras
    la luz en el suelo      una mancha debajo de la luz. Como en el juego, solo sobre el mapa
                            original: los objetos creados no la reciben
    la luz en los objetos   sobre las piezas sin luz propia (sin colores de vertice o con un color
                            de SetObjectMaterial), sean del mapa o creadas. Va por objeto entero,
                            segun lo cerca que este su posicion. Necesita "Light of the game"

  Los semaforos (TRAFFIC) llevan el ciclo del juego: 16384 pasos de 2 ms, unos 33 segundos, el
  mismo para todos. Los que miran a un eje del mapa y los que miran al otro se turnan, y al
  final tienen paso los peatones. Lucen tambien de dia, solo por el lado al que miran.

  En cada imagen, desde glDraw:
    Lights.BeginFrame(...);        con la camara ya puesta
    Lights.Place(objeto, modelo, ...);  cada objeto cercano, aunque no se vea: su luz puede verse
    Lights.Light(posicion);        antes de dibujar un objeto que la reciba
    Lights.EndObjects;             tras el ultimo
    Lights.Draw(ancho, alto);      al final, con lo dibujado en la plantilla: ON_MAP o no

  Light usa las luces de la imagen anterior: las de esta aun no se conocen todas.
  Las reglas y los numeros salen de gta_sa.exe (CEntity::ProcessLightsForEntity, CCoronas,
  CPointLights::GenerateLightsAffectingObject, CShadows, CTrafficLights, CBrightLights). No se
  imitan los pasos a nivel ni las luces que dependen de la lluvia: quedan apagados. }
unit u_lights;

{$mode delphi}

interface

uses
  Windows, SysUtils, Math, OpenGL12, VectorTypes, RenderWareDFF, u_modelanim, u_Objects;

const
  ON_MAP = 1;   // en la plantilla, lo que es del mapa original
  // Para Draw sin "Light of the game".
  CLEAR_GLOW = 0.7;
  NO_FILTER: array[0..2] of single = (1, 1, 1);

type
  TPlacedLight = record
    data: TModelLight;
    place: TVector3f;
    level: single;          // de 0 a 1, segun la hora y el parpadeo
    glow: single;           // lo mismo, para el halo
    seen: boolean;          // el halo se ve desde donde esta la camara
    bulb: single;           // radio de la bombilla encendida de un semaforo, o 0
    across, up: TVector3f;  // y hacia donde se extiende
  end;

  // La senal de los peatones: un rectangulo con media textura "handman".
  TSign = record
    corners: array[0..3] of TVector3f;
    walk: boolean;
    level: single;
  end;

  TLightList = record
    items: array of TPlacedLight;
    count: integer;
    signs: array of TSign;
    signcount: integer;
  end;

  TLights = class
  private
    // De la vista principal y de "Place view", cada una con las suyas; de esta imagen y de la anterior.
    FLists: array[boolean, boolean] of TLightList;
    FView, FNow: boolean;
    FEye: TVector3f;
    FNight: single;
    FTick: QWord;
    FGlow: single;               // brillo de los halos con ese clima
    FFilter: array[0..2] of single;
    FHalo, FPool, FWalkers: GLuint;   // texturas
    FLit: boolean;               // hay alguna GAME_LAMP con color
    FProgram: GLuint;
    FFailed: boolean;
    FScreen, FSpot, FReach, FDepthAt: GLint;
    FDepth: GLuint;
    FDepthW, FDepthH: integer;
    function Flicker(const light: TModelLight; seed: integer): single;
    procedure Dark;
    procedure Compile;
    procedure CopyDepth(w, h: integer);
    procedure DrawPools(w, h: integer);
    procedure DrawHalos;
    procedure Add(const light: TPlacedLight);
    procedure PlaceTraffic(inst: TINST; model: TDffLoader; const world: TMatrix4f; amount: single);
    procedure DrawTraffic;
  public
    // view: cual de las dos vistas. night: de 0 (de dia) a 1. Lo demas, sus texturas.
    procedure BeginFrame(view: boolean; const eye: TVector3f; night: single; halo, pool, walkers: GLuint);
    // amount: de 0 a 1, cuanto se ve ya el objeto
    procedure Place(inst: TINST; model: TDffLoader; seed: integer; amount: single = 1);
    procedure Light(const spot: TVector3f);
    procedure EndObjects;
    // glow y filter: GameGlow y GameFilter, de u_gamelight.
    procedure Draw(w, h: integer; glow: single; const filter: array of single);
  end;

var
  Lights: TLights;

// Cuanto alumbran a esa hora las luces de noche: de 6 a 7 se apagan y de 20 a 21 se encienden.
function LampNight(hour: integer): single;

implementation

uses
  u_idview;

const
  // TModelLight.flags
  LF_BY_DAY    = $20;
  LF_BY_NIGHT  = $40;
  LF_TREMBLE   = $80;      // tiembla un poco
  LF_FROMBELOW = $100;     // el halo solo se ve desde mas abajo
  LF_FAST      = $200;     // una de cada cuatro imagenes
  LF_FACING    = $800;     // el halo solo se ve desde el lado al que mira
  LF_STROBE    = $1000;    // un destello de vez en cuando

  // Los modelos que el juego trata como semaforos. bulb: radio de la bombilla. sign: esquinas
  // opuestas de su senal de peatones, si tiene; la primera mitad es la de no pasar.
  TRAFFIC: array[0..8] of record
    id: integer;
    bulb: single;
    walkers: boolean;
    sign: array[0..1] of TVector3f;
  end = (
    (id: 1262; bulb: 0.18; walkers: False; sign: ((0, 0, 0), (0, 0, 0))),
    (id: 1283; bulb: 0.10; walkers: False; sign: ((0, 0, 0), (0, 0, 0))),
    (id: 1284; bulb: 0.18; walkers: False; sign: ((0, 0, 0), (0, 0, 0))),
    (id: 3516; bulb: 0.18; walkers: False; sign: ((0, 0, 0), (0, 0, 0))),
    (id: 1352; bulb: 0.10; walkers: False; sign: ((0, 0, 0), (0, 0, 0))),
    (id: 1350; bulb: 0.10; walkers: True; sign: ((-0.141, -0.157, 1.607), (0.189, -0.157, 1.848))),
    (id: 3855; bulb: 0.10; walkers: True; sign: ((-0.141, -0.157, 1.607), (0.189, -0.157, 1.848))),
    (id: 1351; bulb: 0.10; walkers: True; sign: ((-0.044, -0.261, 1.561), (0.222, -0.261, 1.867))),
    (id: 1315; bulb: 0.18; walkers: True; sign: ((2.673, 1.262, -0.539), (2.673, 0.713, -0.127))));
  TRAFFIC_SHOW  = 7;      // TModelLight.show de sus bombillas; las demas son de farola
  TRAFFIC_HALO  = 1.75;
  TRAFFIC_GLOW  = 0.7;    // brillan menos que las farolas
  TRAFFIC_RANGE = 14;     // de noche iluminan lo cercano...
  TRAFFIC_POWER = 0.4;
  TRAFFIC_POOL  = 8;      // ...y el suelo
  TRAFFIC_FAR   = 60;     // hasta donde se ven la bombilla y la senal

  UPRIGHT    = 0.96;    // mas inclinado que esto, no da luz
  HALO_NEAR  = 0.8;     // el halo se dibuja este trozo mas cerca, por delante de la bombilla
  // Mitad del ancho y del alto del halo por unidad de tamano. En una pantalla 16:9 el juego
  // lo estira a lo ancho.
  HALO_W     = 1.4;
  HALO_H     = 0.79;
  POOL_DROP  = 15;      // hasta donde baja la mancha, si el modelo no lo dice
  // El juego solo dibuja las manchas a menos de 40; aqui se mira desde mas lejos.
  POOL_FAR   = 160;
  POOL_FADE  = 0.75;    // desde esta parte de POOL_FAR se va apagando
  MAX_POOLS  = 128;
  MAX_LAMPS  = 4;       // luces que recibe un objeto

  GL_TEXTURE0_ = $84C0;
  GL_TEXTURE1_ = $84C1;
  GL_CLAMP_TO_EDGE_ = $812F;

type
  TGetUniform = function(prog: GLuint; name: PAnsiChar): GLint; stdcall;
  TUniform1i  = procedure(where, value: GLint); stdcall;

function LampNight(hour: integer): single;
begin
  Result := Ord((hour <= 6) or (hour >= 21));
end;

function Distance(const a, b: TVector3f): single;
begin
  Result := Sqrt(Sqr(a[0] - b[0]) + Sqr(a[1] - b[1]) + Sqr(a[2] - b[2]));
end;

procedure TLights.BeginFrame(view: boolean; const eye: TVector3f; night: single; halo, pool, walkers: GLuint);
begin
  FView  := view;
  FNow   := not FNow;
  FLists[FView, FNow].count := 0;
  FLists[FView, FNow].signcount := 0;
  FEye   := eye;
  FNight := night;
  FHalo  := halo;
  FPool  := pool;
  FWalkers := walkers;
  FTick  := GetTickCount64;
  FLit   := True;
  Dark;
end;

// Los modos de parpadeo del juego; seed separa a unas farolas de otras.
function TLights.Flicker(const light: TModelLight; seed: integer): single;
var
  frame: integer;

  function Beat(bit: integer): single;
  begin
    Result := Ord((FTick + QWord(seed and 7) * QWord(bit) div 4) and QWord(bit) = 0);
  end;

begin
  frame  := (FTick div 33 + QWord(seed) * 7) and $FFFF;
  Result := 1;
  case light.show of
    1, 2:   // tubo que falla
      if ((FTick shr 11) xor QWord(seed)) and 3 = 0 then
        Result := Ord((FTick xor QWord(seed * 37)) and $60 <> 0);
    3: Result := Beat($200);
    4: Result := Beat($400);
    5: Result := Beat($800);
    7..10: Result := 0;
    11: Result := Ord(FTick mod 10000 < 5000);
    12: Result := Ord(FTick mod 10000 < 6000);
    13: Result := Ord(FTick mod 10000 < 4000);
  end;
  if light.flags and LF_TREMBLE <> 0 then
    Result := Result * (1 - Random(32) * 0.012);
  if (light.flags and LF_FAST <> 0) and (frame and 3 <> 0) then
    Result := 0;
  if (light.flags and LF_STROBE <> 0) and (frame and 63 > 1) then
    Result := 0;
end;

procedure TLights.Add(const light: TPlacedLight);
begin
  with FLists[FView, FNow] do
  begin
    if count = Length(items) then
      SetLength(items, count * 2 + 64);
    items[count] := light;
    Inc(count);
  end;
end;

// Ese punto de una pieza, en el mapa.
function Spot(const own: TMatrix4f; const p: TVector3f): TVector3f;
var
  k: integer;
begin
  for k := 0 to 2 do
    Result[k] := own[3][k] + own[0][k] * p[0] + own[1][k] * p[1] + own[2][k] * p[2];
end;

procedure TLights.PlaceTraffic(inst: TINST; model: TDffLoader; const world: TMatrix4f; amount: single);
type
  TLamp = (laGreen, laAmber, laRed);
const
  COLORS: array[TLamp] of array[0..2] of byte = ((0, 255, 0), (255, 128, 0), (255, 0, 0));
  LEAST = 50;     // lo que ilumina lleva al menos esto de cada color
var
  i, k, kind, step, sum: integer;
  angle, side: single;
  now_, lamp: TLamp;
  own: TMatrix4f;
  new_: TPlacedLight;
  middle, a, b, m: TVector3f;
begin
  kind := 0;
  while (kind <= High(TRAFFIC)) and (TRAFFIC[kind].id <> inst.id) do
    Inc(kind);
  if kind > High(TRAFFIC) then
    exit;

  step  := (FTick shr 1) and $3FFF;
  angle := RadToDeg(ArcTan2(world[1][1], world[1][0]));
  if angle < 0 then
    angle := angle + 360;
  now_ := laRed;
  if (angle > 60) and (angle < 150) or (angle > 240) and (angle < 330) then
  begin
    if step < 5000 then
      now_ := laGreen
    else if step < 6000 then
      now_ := laAmber;
  end
  else if (step >= 6000) and (step < 11000) then
    now_ := laGreen
  else if (step >= 11000) and (step < 12000) then
    now_ := laAmber;

  sum := 0;
  FillChar(middle, SizeOf(middle), 0);
  for i := 0 to High(model.Anim.Lights) do
  begin
    if model.Anim.Lights[i].show <> TRAFFIC_SHOW then
      continue;
    new_.data  := model.Anim.Lights[i];
    own        := Combine(world, model.GeometryMatrix(new_.data.geometry));
    new_.place := Spot(own, new_.data.position);
    Inc(sum);
    for k := 0 to 2 do
      middle[k] := middle[k] + new_.place[k];
    // que bombilla es lo dice su color
    lamp := laGreen;
    if new_.data.color[0] > 200 then
      if new_.data.color[1] > 100 then
        lamp := laAmber
      else
        lamp := laRed;
    if lamp <> now_ then
      continue;
    // cada una mira hacia el lado del modelo en el que esta
    side := 0;
    for k := 0 to 2 do
      side := side + (FEye[k] - new_.place[k]) * own[1][k];
    if (side > 0) <> (new_.data.position[1] > 0) then
      continue;
    Move(COLORS[lamp], new_.data.color, SizeOf(COLORS[lamp]));
    new_.data.range := 0;
    new_.data.pool  := 0;
    new_.data.halo  := TRAFFIC_HALO;
    new_.level := amount;
    new_.glow  := amount * TRAFFIC_GLOW;
    new_.seen  := True;
    new_.bulb  := TRAFFIC[kind].bulb;
    for k := 0 to 2 do
    begin
      new_.across[k] := own[0][k];
      new_.up[k]     := own[2][k];
    end;
    Add(new_);
  end;

  // lo que ilumina, desde el centro de todas las bombillas
  if (sum > 0) and (FNight > 0) then
  begin
    FillChar(new_, SizeOf(new_), 0);
    for k := 0 to 2 do
    begin
      new_.place[k]      := middle[k] / sum;
      new_.data.color[k] := Max(LEAST, COLORS[now_][k]);
    end;
    new_.data.range     := TRAFFIC_RANGE;
    new_.data.pool      := TRAFFIC_POOL;
    new_.data.poolcolor := 80;    // level ya lo rebaja
    new_.data.drop      := 12;
    new_.level          := amount * FNight * TRAFFIC_POWER;
    Add(new_);
  end;

  // los peatones pasan al final del ciclo; en los ultimos dos segundos, parpadeando
  if (TRAFFIC[kind].walkers = False) or (step >= 15384) and (FTick and $100 = 0) then
    exit;
  with FLists[FView, FNow] do
  begin
    if signcount = Length(signs) then
      SetLength(signs, signcount * 2 + 16);
    a := TRAFFIC[kind].sign[0];
    b := TRAFFIC[kind].sign[1];
    m[0] := (a[0] + b[0]) / 2;
    m[1] := (a[1] + b[1]) / 2;
    signs[signcount].walk  := step >= 12000;
    signs[signcount].level := amount;
    if signs[signcount].walk then
    begin
      a[0] := m[0];
      a[1] := m[1];
    end
    else
    begin
      b[0] := m[0];
      b[1] := m[1];
    end;
    // de arriba abajo, empezando por a
    for i := 0 to 3 do
    begin
      if i in [0, 3] then
        m := a
      else
        m := b;
      m[2] := IfThen(i < 2, b[2], a[2]);
      signs[signcount].corners[i] := Spot(world, m);
    end;
    Inc(signcount);
  end;
end;

procedure TLights.Place(inst: TINST; model: TDffLoader; seed: integer; amount: single = 1);
var
  i, k: integer;
  x, y, z, w, side: single;
  world, own: TMatrix4f;
  level: single;
  new_: TPlacedLight;
begin
  if (inst.id >= 400) and (inst.id <= 611) then
    exit;   // las de los vehiculos van aparte en el juego
  x := inst.rx;
  y := inst.ry;
  z := inst.rz;
  w := -inst.rw;
  if 1 - 2 * (x * x + y * y) < UPRIGHT then
    exit;
  world[0][0] := 1 - 2 * (y * y + z * z);
  world[0][1] := 2 * (x * y + w * z);
  world[0][2] := 2 * (x * z - w * y);
  world[0][3] := 0;
  world[1][0] := 2 * (x * y - w * z);
  world[1][1] := 1 - 2 * (x * x + z * z);
  world[1][2] := 2 * (y * z + w * x);
  world[1][3] := 0;
  world[2][0] := 2 * (x * z + w * y);
  world[2][1] := 2 * (y * z - w * x);
  world[2][2] := 1 - 2 * (x * x + y * y);
  world[2][3] := 0;
  for k := 0 to 2 do
    world[3][k] := inst.Location[k];
  world[3][3] := 1;
  PlaceTraffic(inst, model, world, amount);

  FillChar(new_, SizeOf(new_), 0);
  for i := 0 to High(model.Anim.Lights) do
  begin
    new_.data := model.Anim.Lights[i];
    level     := 0;
    if new_.data.flags and LF_BY_DAY <> 0 then
      level := 1 - FNight;
    if new_.data.flags and LF_BY_NIGHT <> 0 then
      level := level + FNight;
    if level > 0 then
      level := level * Flicker(new_.data, seed + i);
    if level <= 0 then
      continue;
    level      := level * amount;
    new_.level := level;
    new_.glow  := level;
    own := Combine(world, model.GeometryMatrix(new_.data.geometry));
    new_.place := Spot(own, new_.data.position);
    new_.seen := new_.data.halo > 0;
    if (new_.data.flags and LF_FROMBELOW <> 0) and (FEye[2] > new_.place[2]) then
      new_.seen := False;
    if new_.seen and (new_.data.flags and LF_FACING <> 0) then
    begin
      side := 0;
      for k := 0 to 2 do
        side := side + (FEye[k] - new_.place[k]) * (own[0][k] * new_.data.look[0] + own[1][k] * new_.data.look[1] +
          own[2][k] * new_.data.look[2]);
      new_.seen := side > 0;
    end;
    Add(new_);
  end;
end;

// Apaga las que reciben los objetos.
procedure TLights.Dark;
var
  i: integer;
begin
  if FLit then
    for i := 0 to MAX_LAMPS - 1 do
      glLightfv(GAME_LAMP + i, GL_DIFFUSE, @NO_LIGHT);
  FLit := False;
end;

// Pone en GAME_LAMP las luces que llegan a ese punto: cada una de lleno hasta la mitad de su
// alcance y desde ahi menos. Vienen de una direccion, no de un punto, como en el juego.
procedure TLights.Light(const spot: TVector3f);
var
  i, k, worst, used: integer;
  list: ^TLightList;
  away, power: single;
  best: array[0..MAX_LAMPS - 1] of integer;
  powers: array[0..MAX_LAMPS - 1] of single;
  color, from: array[0..3] of GLfloat;
begin
  used := 0;
  list := @FLists[FView, not FNow];
  for i := 0 to list.count - 1 do
  begin
    if Abs(spot[0] - list.items[i].place[0]) >= list.items[i].data.range then
      continue;
    away := Distance(spot, list.items[i].place) / list.items[i].data.range;
    if (away >= 1) or (away < 0.001) then
      continue;
    power := list.items[i].level * Min(1, 2 - 2 * away);
    if used < MAX_LAMPS then
    begin
      worst := used;
      Inc(used);
    end
    else
    begin
      worst := 0;
      for k := 1 to MAX_LAMPS - 1 do
        if powers[k] < powers[worst] then
          worst := k;
      if powers[worst] >= power then
        continue;
    end;
    best[worst]   := i;
    powers[worst] := power;
  end;
  if used = 0 then
  begin
    Dark;
    exit;
  end;

  FLit := True;
  for i := 0 to MAX_LAMPS - 1 do
  begin
    if i >= used then
    begin
      glLightfv(GAME_LAMP + i, GL_DIFFUSE, @NO_LIGHT);
      continue;
    end;
    for k := 0 to 2 do
    begin
      color[k] := list.items[best[i]].data.color[k] / 255 * powers[i];
      from[k]  := list.items[best[i]].place[k] - spot[k];
    end;
    color[3] := 1;
    from[3]  := 0;
    glLightfv(GAME_LAMP + i, GL_DIFFUSE, @color);
    glLightfv(GAME_LAMP + i, GL_POSITION, @from);
  end;
end;

procedure TLights.EndObjects;
begin
  Dark;
end;

procedure TLights.Compile;
const
  // De cada pixel calcula, con la profundidad, que punto de la escena es, y le suma la textura
  // de la mancha segun lo que se aparte de la vertical de la luz. id: 2 / tamano de la vista y 1 /
  // tamano. spot: la luz, respecto a la camara, y el tamano. reach.x: hasta donde baja.
  SOURCE: PAnsiChar = 'uniform vec4 id; uniform vec4 spot; uniform vec4 reach; uniform sampler2D tex; ' +
    'uniform sampler2D depth; void main() { ' +
    'float d = texture2D(depth, gl_FragCoord.xy * id.zw).r * 2.0 - 1.0; ' +
    'float z = -gl_ProjectionMatrix[3][2] / (d + gl_ProjectionMatrix[2][2]); ' +
    'vec2 n = gl_FragCoord.xy * id.xy - 1.0; ' +
    'vec3 e = vec3(-z * n.x / gl_ProjectionMatrix[0][0], -z * n.y / gl_ProjectionMatrix[1][1], z); ' +
    'vec3 up = gl_ModelViewMatrix[2].xyz; ' +
    'float flat_ = dot(normalize(cross(dFdx(e), dFdy(e))), up); ' +
    'vec3 r = e - spot.xyz; float down = -dot(r, up); ' +
    'vec2 uv = vec2(dot(r, gl_ModelViewMatrix[0].xyz), dot(r, gl_ModelViewMatrix[1].xyz)) / spot.w; ' +
    'vec3 c = texture2D(tex, uv * 0.5 + 0.5).rgb; ' +
    'if (d >= 1.0 || down < 0.0 || down > reach.x || abs(uv.x) > 1.0 || abs(uv.y) > 1.0) discard; ' +
    'gl_FragColor = vec4(gl_Color.rgb * c * smoothstep(0.1, 0.35, flat_), 1.0); }';
var
  getuniform: TGetUniform;
  uniform1i: TUniform1i;
begin
  FFailed    := True;
  getuniform := wglGetProcAddress('glGetUniformLocation');
  uniform1i  := wglGetProcAddress('glUniform1i');
  if (Assigned(getuniform) and Assigned(uniform1i) and Assigned(glActiveTextureARB)) = False then
    exit;
  if CompileFragment(SOURCE, FProgram, FScreen) = False then
    exit;
  FSpot    := getuniform(FProgram, 'spot');
  FReach   := getuniform(FProgram, 'reach');
  FDepthAt := getuniform(FProgram, 'depth');
  UseFragment(FProgram);
  uniform1i(getuniform(FProgram, 'tex'), 0);
  uniform1i(FDepthAt, 1);
  UseFragment(0);
  FFailed := False;
end;

// La profundidad de lo dibujado, en FDepth, que queda puesta.
procedure TLights.CopyDepth(w, h: integer);
begin
  if FDepth = 0 then
    glGenTextures(1, @FDepth);
  glBindTexture(GL_TEXTURE_2D, FDepth);
  if (FDepthW = w) and (FDepthH = h) then
    glCopyTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, 0, 0, w, h)
  else
  begin
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE_);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE_);
    glCopyTexImage2D(GL_TEXTURE_2D, 0, GL_DEPTH_COMPONENT, 0, 0, w, h, 0);
    FDepthW := w;
    FDepthH := h;
  end;
end;

// Las caras de atras de una caja, que se ven tambien con la camara dentro de ella.
procedure DrawBox(const a, b: TVector3f);
const
  FACES: array[0..23] of byte = (0, 2, 3, 1, 4, 5, 7, 6, 0, 1, 5, 4, 2, 6, 7, 3, 0, 4, 6, 2, 1, 3, 7, 5);
var
  i: integer;
  p: TVector3f;
begin
  glBegin(GL_QUADS);
  for i := 0 to 23 do
  begin
    p := a;
    if FACES[i] and 1 <> 0 then
      p[0] := b[0];
    if FACES[i] and 2 <> 0 then
      p[1] := b[1];
    if FACES[i] and 4 <> 0 then
      p[2] := b[2];
    glVertex3fv(@p);
  end;
  glEnd;
end;

procedure TLights.DrawPools(w, h: integer);
var
  i, k, drawn: integer;
  away, power, reach: single;
  view: TMatrix4f;
  eye, low_, high_: TVector3f;
  list: ^TLightList;
begin
  if FFailed or (FPool = 0) then
    exit;
  list  := @FLists[FView, FNow];
  drawn := 0;
  for i := 0 to list.count - 1 do
    with list.items[i] do
    begin
      away := Distance(place, FEye);
      if (data.pool <= 0) or (away >= POOL_FAR) or (drawn >= MAX_POOLS) then
        continue;
      if drawn = 0 then
      begin
        if FProgram = 0 then
        begin
          Compile;
          if FFailed then
            exit;
        end;
        glActiveTextureARB(GL_TEXTURE1_);
        CopyDepth(w, h);
        glActiveTextureARB(GL_TEXTURE0_);
        glBindTexture(GL_TEXTURE_2D, FPool);
        glGetFloatv(GL_MODELVIEW_MATRIX, @view);
        UseFragment(FProgram);
        SetFragmentColor(FScreen, 2 / w, 2 / h, 1 / w, 1 / h);
        glEnable(GL_STENCIL_TEST);
        glStencilFunc(GL_EQUAL, ON_MAP, $FF);
        glStencilOp(GL_KEEP, GL_KEEP, GL_KEEP);
        glDisable(GL_DEPTH_TEST);   // el sombreador mira la profundidad
        glEnable(GL_CULL_FACE);
        glCullFace(GL_FRONT);
      end;
      Inc(drawn);
      power := level * data.poolcolor / 256 * Min(1, (1 - away / POOL_FAR) / (1 - POOL_FADE)) / 255;
      reach := data.drop;
      if reach <= 0 then
        reach := POOL_DROP;
      for k := 0 to 2 do
        eye[k] := view[0][k] * place[0] + view[1][k] * place[1] + view[2][k] * place[2] + view[3][k];
      SetFragmentColor(FSpot, eye[0], eye[1], eye[2], data.pool);
      SetFragmentColor(FReach, reach, 0, 0, 0);
      for k := 0 to 1 do
      begin
        low_[k]  := place[k] - data.pool;
        high_[k] := place[k] + data.pool;
      end;
      low_[2]  := place[2] - reach;
      high_[2] := place[2];
      glColor3f(data.color[0] * power * FFilter[0], data.color[1] * power * FFilter[1], data.color[2] * power * FFilter[2]);
      DrawBox(low_, high_);
    end;
  if drawn = 0 then
    exit;
  UseFragment(0);
  glDisable(GL_STENCIL_TEST);
end;

procedure TLights.DrawHalos;
const
  CORNERS: array[0..3, 0..1] of integer = ((0, 0), (1, 0), (1, 1), (0, 1));
var
  i, k, c: integer;
  away, power, u, v: single;
  view: TMatrix4f;
  p: TVector3f;
  list: ^TLightList;
begin
  if FHalo = 0 then
    exit;
  glGetFloatv(GL_MODELVIEW_MATRIX, @view);
  glEnable(GL_DEPTH_TEST);
  glDisable(GL_CULL_FACE);
  glBindTexture(GL_TEXTURE_2D, FHalo);
  list := @FLists[FView, FNow];
  glBegin(GL_QUADS);
  for i := 0 to list.count - 1 do
    with list.items[i] do
    begin
      if seen = False then
        continue;
      away := Distance(place, FEye);
      if (away >= data.far_) or (away <= HALO_NEAR) then
        continue;
      power := glow * FGlow * Min(1, 2 - 2 * away / data.far_) / 255;
      glColor3f(data.color[0] * power * FFilter[0], data.color[1] * power * FFilter[1], data.color[2] * power * FFilter[2]);
      for c := 0 to 3 do
      begin
        u := (CORNERS[c, 0] * 2 - 1) * data.halo * HALO_W;
        v := (CORNERS[c, 1] * 2 - 1) * data.halo * HALO_H;
        for k := 0 to 2 do
          p[k] := place[k] + (FEye[k] - place[k]) * HALO_NEAR / away + view[k][0] * u + view[k][1] * v;
        glTexCoord2f(CORNERS[c, 0], CORNERS[c, 1]);
        glVertex3fv(@p);
      end;
    end;
  glEnd;
end;

// Las bombillas encendidas de los semaforos y las senales de los peatones.
procedure TLights.DrawTraffic;
const
  SIDES = 12;
  FRONT = 0.03;     // por delante del cristal
var
  i, k, c: integer;
  away, power, u, v: single;
  p: TVector3f;
  list: ^TLightList;

  function Faded(const place: TVector3f; amount: single): single;
  begin
    away   := Distance(place, FEye);
    Result := amount * EnsureRange((TRAFFIC_FAR - away) / (TRAFFIC_FAR * 0.25), 0, 1);
  end;

begin
  list := @FLists[FView, FNow];
  glEnable(GL_DEPTH_TEST);
  glDisable(GL_CULL_FACE);
  glDisable(GL_TEXTURE_2D);
  for i := 0 to list.count - 1 do
    with list.items[i] do
    begin
      if bulb <= 0 then
        continue;
      power := Faded(place, level) / 255;
      if power <= 0 then
        continue;
      glColor3f(data.color[0] * power, data.color[1] * power, data.color[2] * power);
      glBegin(GL_TRIANGLE_FAN);
      for c := 0 to SIDES - 1 do
      begin
        u := Cos(c * 2 * Pi / SIDES) * bulb;
        v := Sin(c * 2 * Pi / SIDES) * bulb;
        for k := 0 to 2 do
          p[k] := place[k] + across[k] * u + up[k] * v + (FEye[k] - place[k]) * FRONT / Max(away, FRONT);
        glVertex3fv(@p);
      end;
      glEnd;
    end;
  if FWalkers = 0 then
    exit;
  glEnable(GL_TEXTURE_2D);
  glBindTexture(GL_TEXTURE_2D, FWalkers);
  for i := 0 to list.signcount - 1 do
    with list.signs[i] do
    begin
      power := Faded(corners[0], level);
      if power <= 0 then
        continue;
      if walk then
        glColor3f(power, power, power)
      else
        glColor3f(power, 0, 0);
      glBegin(GL_QUADS);
      for c := 0 to 3 do
      begin
        glTexCoord2f(0.5 * Ord(walk) + 0.5 * Ord(c in [0, 3]), Ord(c >= 2));
        for k := 0 to 2 do
          p[k] := corners[c][k] + (FEye[k] - corners[c][k]) * FRONT / Max(away, FRONT);
        glVertex3fv(@p);
      end;
      glEnd;
    end;
end;

procedure TLights.Draw(w, h: integer; glow: single; const filter: array of single);
var
  k: integer;
begin
  if FLists[FView, FNow].count + FLists[FView, FNow].signcount = 0 then
    exit;
  FGlow := glow;
  for k := 0 to 2 do
    FFilter[k] := filter[k];
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
  glDisable(GL_LIGHTING);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_FOG);
  glDepthMask(False);
  glEnable(GL_TEXTURE_2D);
  glEnable(GL_BLEND);
  glBlendFunc(GL_ONE, GL_ONE);
  DrawPools(w, h);
  DrawHalos;
  DrawTraffic;
  glPopAttrib;
end;

initialization
  Lights := TLights.Create;

finalization
  Lights.Free;

end.
