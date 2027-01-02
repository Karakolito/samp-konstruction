{ Ejes para mover y girar un objeto con el raton en la vista 3D.

  Flechas: mover en un eje; la entera sale siempre hacia el lado de la camara y al otro
  lado queda solo la punta, que hace lo mismo. Cuadrados: mover en un plano. Anillos: girar sobre un
  eje del mundo, o del pivote. Anillo blanco: girar segun se mira. X rojo, Y verde, Z azul.

  Uso:
    Gizmo.Place(Camera, posicion, punto, ancho, alto);   // en cada imagen
    Gizmo.Hot := Gizmo.HitTest(x, y);               // tirador bajo el puntero
    Gizmo.Draw;
    if Gizmo.BeginDrag(x, y, rux, ruy, ruz) then    // al pulsar
      Gizmo.Drag(x, y, snap, slow, posicion, rux, ruy, ruz);    // en cada imagen, hasta EndDrag

  Los ejes se ven en punto, que elige u_axisspot; los giros son sobre posicion.

  UsePivot, antes de Place, cambia los ejes del mundo por otros y, si se quiere, el centro de los
  giros. Entonces X, Y y Z son esos ejes, tambien en Moves, y al arrastrar se lee lo recorrido.

  Con snap en True, Drag ajusta los giros a multiplos de SNAP_DEGREES; con slow,
  el objeto se mueve o gira SLOW_FACTOR veces lo que el raton. Al mover, Drag
  devuelve la posicion sin ajustar: de pegarla a otros objetos se ocupa u_snap.

  Follow mueve la camara cuando lo que se arrastra se acerca al borde de la vista.
  Se llama en cada imagen, se arrastre o no, para que tambien frene poco a poco.

  Todo se calcula con la posicion inicial del arrastre, asi que no acumula error. }
unit u_gizmo;

interface

uses
  u_lang, SysUtils, Math, OpenGL12, VectorTypes, CameraClass;

type
  TVec = array[0..2] of double;
  TAxes = array[0..2] of TVec;

  TGizmoHandle = (ghNone, ghMoveX, ghMoveY, ghMoveZ, ghPlaneX, ghPlaneY, ghPlaneZ,
    ghRotX, ghRotY, ghRotZ, ghRotView);

  TGizmo = object
  private
    eye, forw, side, up: TVec;   // camara
    focal: double;               // pixeles por unidad a distancia 1
    vw, vh: integer;
    origin: TVec;                // donde se ven los ejes
    pivot: TVec;                 // posicion de lo seleccionado
    center: TVec;                // sobre donde gira: pivot, o el de UsePivot
    centered, alone: boolean;    // de UsePivot
    givencenter: TVec;
    size: double;                // radio de los anillos en unidades del juego
    usable: boolean;
    facing: TVec;                // 1 o -1: hacia donde sale cada flecha
    // arrastre
    startpos, startpivot, startcenter, axis, grab: TVec;
    travel: TVec;                // movido desde que se agarro
    startrot: TAxes;
    handle: TVec;                // del centro de los ejes al punto agarrado
    farthest: array[0..3] of double;  // lo mas lejos que ha estado de cada borde
    camspeed: TVec;              // de Follow, en unidades por segundo
    lastx, lasty: integer;
    byangle: boolean;            // el puntero sigue el anillo; si no, su tangente
    lastangle, turned: double;   // girado con el raton
    applied: double;             // lo mismo, ya ajustado si snap
    startangle: double;          // angulo del anillo al agarrarlo, en grados
    follows: double;             // 1 o -1 si el anillo cambia solo ese angulo
    stepped, fine: boolean;      // ultimo snap y slow
    tanx, tany: double;
    function Project(const p: TVec; out x, y: double): boolean;
    function Ray(x, y: integer): TVec;
    function OnPlane(x, y: integer; const n: TVec; out p: TVec): boolean;
    function OnAxis(x, y: integer; const a: TVec; out t: double): boolean;
    function Shown(h: TGizmoHandle): boolean;
    function RingAxis(h: TGizmoHandle): TVec;
    function RingPoint(h: TGizmoHandle; i: integer; out p: TVec): boolean;
    function PlanePoint(k, i: integer): TVec;
    function ArrowPoint(k: integer; r: double): TVec;
  public
    Hot: TGizmoHandle;
    Dragging: boolean;
    ShowPivot: boolean;                   // marca con un punto el centro de los giros
    Frame: TAxes;                         // los ejes: los del mundo o los de UsePivot
    Framed: boolean;                      // si son de UsePivot
    // around: los giros son sobre place. single: se mueve un solo objeto, y sus giros se
    // ajustan respecto a axes. Mientras se arrastra, los ejes no cambian.
    procedure UsePivot(const axes: TAxes; const place: TVec; around, single: boolean);
    procedure NoPivot;
    procedure Place(const cam: TCamera; const pos, spot: TVector3f; w, h: integer);
    function HitTest(x, y: integer): TGizmoHandle;
    procedure Draw;
    function BeginDrag(x, y: integer; rux, ruy, ruz: single): boolean;
    function Drag(x, y: integer; snap, slow: boolean; var pos: TVector3f; var rux, ruy, ruz: single): boolean;
    procedure EndDrag;
    procedure Follow(var cam: TCamera; dt: double);
    function Following: boolean;          // la camara aun se mueve por Follow
    function CenterAt(out x, y: integer): boolean;   // centro de los ejes, en pixeles
    // donde queda, con el giro actual, un punto que estaba en p al agarrar
    function TurnedPoint(const p: TVector3f): TVector3f;
    // y los angulos de un objeto que tenia srx, sry, srz
    procedure TurnedAngles(srx, sry, srz: single; var rux, ruy, ruz: single);
    // al girar sobre un eje del mapa: ese eje, y girar un poco mas de lo que pide el raton
    function Turning(out around: TVec): boolean;
    procedure TurnMore(angle: double; var rux, ruy, ruz: single);
    function Moves(k: integer): boolean;  // si lo que se arrastra mueve el eje k, de Frame
    function PixelSize: double;           // unidades del juego por pixel
    // valor de lo que se arrastra y donde mostrarlo, en pixeles
    function Caption(const pos: TVector3f; rux, ruy, ruz: single): string;
    procedure CaptionAt(out x, y: integer);
  end;

{ Gira sobre axis (unitario) un objeto que tiene los angulos srx, sry, srz. Al
  entrar, rux, ruy y ruz son los angulos anteriores, para que avancen sin saltos. }
procedure TurnAngles(srx, sry, srz: single; const axis: TVec; angle: double; var rux, ruy, ruz: single);
// Los ejes en el mundo de un objeto con esos angulos, y al reves; con los anteriores, igual.
function AxesOf(rux, ruy, ruz: single): TAxes;
procedure AnglesOf(const axes: TAxes; var rux, ruy, ruz: single);

implementation

const
  RING_PIXELS  = 95;     // radio de los anillos en pantalla
  VIEW_RING    = 1.18;   // lo demas, en proporcion a ese radio
  ARROW_LENGTH = 0.86;
  CONE_LENGTH  = 0.18;
  CONE_RADIUS  = 0.055;
  PLANE_NEAR   = 0.16;
  PLANE_FAR    = 0.38;
  GRAB_PIXELS  = 8;      // margen para agarrar
  RING_STEPS   = 72;
  PIVOT_PIXELS = 4.5;    // radio del punto de ShowPivot
  SNAP_DEGREES = 5;
  SLOW_FACTOR  = 0.1;
  MAX_REACH    = 6000;   // el mapa mide 6000: mas lejos es el horizonte

function Vec(x, y, z: double): TVec;
begin
  Result[0] := x;
  Result[1] := y;
  Result[2] := z;
end;

function Unit3(k: integer): TVec;
begin
  Result    := Vec(0, 0, 0);
  Result[k] := 1;
end;

// a + b * s
function AddMul(const a, b: TVec; s: double): TVec;
begin
  Result := Vec(a[0] + b[0] * s, a[1] + b[1] * s, a[2] + b[2] * s);
end;

function Dot(const a, b: TVec): double;
begin
  Result := a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
end;

function Cross(const a, b: TVec): TVec;
begin
  Result := Vec(a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]);
end;

function Normal(const a: TVec): TVec;
var
  len: double;
begin
  len := sqrt(Dot(a, a));
  if len < 1e-12 then
    Result := Vec(0, 0, 1)
  else
    Result := Vec(a[0] / len, a[1] / len, a[2] / len);
end;

// Dos ejes perpendiculares a n, con u x v = n.
procedure Basis(const n: TVec; out u, v: TVec);
begin
  if abs(n[2]) < 0.9 then
    u := Normal(Cross(Unit3(2), n))
  else
    u := Normal(Cross(Unit3(0), n));
  v := Cross(n, u);
end;

// Gira p sobre el eje a (unitario).
function Rotate(const p, a: TVec; angle: double): TVec;
var
  c, s: double;
begin
  c      := cos(angle);
  s      := sin(angle);
  Result := AddMul(AddMul(Vec(p[0] * c, p[1] * c, p[2] * c), Cross(a, p), s), a, Dot(a, p) * (1 - c));
end;

// Ejes del objeto en el mundo: la misma matriz que gtarot2matrix3x3.
function AxesOf(rux, ruy, ruz: single): TAxes;
var
  cx, sx, cy, sy, cz, sz: double;
begin
  sincos(rux * Pi / 180, sx, cx);
  sincos(ruy * Pi / 180, sy, cy);
  sincos(ruz * Pi / 180, sz, cz);
  Result[0] := Vec(cz * cy - sz * sx * sy, cz * sx * sy + sz * cy, -sy * cx);
  Result[1] := Vec(-sz * cx, cz * cx, sx);
  Result[2] := Vec(cz * sy + sz * sx * cy, sz * sy - cz * sx * cy, cy * cx);
end;

procedure AnglesFrom(m: TAxes; const axis: TVec; angle: double; var rux, ruy, ruz: single);
var
  a, ex, ey, ez: double;
  k: integer;

  function Degrees(rad: double): single;
  begin
    rad := rad * 180 / Pi;
    Result := rad - 360 * Floor(rad / 360);
    if (Result >= 359.99995) or (Result < 0.00005) then
      Result := 0;
  end;

  // Diferencia entre un angulo en radianes y otro en grados, por el lado corto.
  function Apart(rad: double; deg: single): double;
  begin
    rad    := rad - deg * Pi / 180;
    Result := abs(rad - 2 * Pi * Round(rad / (2 * Pi)));
  end;

begin
  for k := 0 to 2 do
    m[k] := Rotate(m[k], axis, angle);

  a  := hypot(m[1][0], m[1][1]);
  ex := ArcTan2(m[1][2], a);
  if a > 1e-4 then
  begin
    ey := ArcTan2(-m[0][2], m[2][2]);
    ez := ArcTan2(-m[1][0], m[1][1]);
    // El mismo giro se puede escribir de dos formas: se usa la mas
    // parecida a la anterior, para que los angulos avancen sin saltos.
    if Apart(ex, rux) + Apart(ey, ruy) + Apart(ez, ruz) >
      Apart(Pi - ex, rux) + Apart(ey + Pi, ruy) + Apart(ez + Pi, ruz) then
    begin
      ex := Pi - ex;
      ey := ey + Pi;
      ez := ez + Pi;
    end;
  end
  else
  begin // X a +-90 grados: Y y Z giran sobre el mismo eje, se conserva Y
    ey := ruy * Pi / 180;
    ez := ArcTan2(m[0][1], m[0][0]) - Sign(ex) * ey;
  end;
  rux := Degrees(ex);
  ruy := Degrees(ey);
  ruz := Degrees(ez);
end;

procedure TurnAngles(srx, sry, srz: single; const axis: TVec; angle: double; var rux, ruy, ruz: single);
begin
  if angle = 0 then
  begin // exactos
    rux := srx;
    ruy := sry;
    ruz := srz;
  end
  else
    AnglesFrom(AxesOf(srx, sry, srz), axis, angle, rux, ruy, ruz);
end;

procedure AnglesOf(const axes: TAxes; var rux, ruy, ruz: single);
begin
  AnglesFrom(axes, Unit3(2), 0, rux, ruy, ruz);
end;

// Distancia en pixeles de un punto a un segmento.
function SegmentDistance(px, py, x1, y1, x2, y2: double): double;
var
  dx, dy, t: double;
begin
  dx := x2 - x1;
  dy := y2 - y1;
  t  := dx * dx + dy * dy;
  if t > 1e-9 then
    t := EnsureRange(((px - x1) * dx + (py - y1) * dy) / t, 0, 1);
  Result := hypot(px - x1 - dx * t, py - y1 - dy * t);
end;

procedure TGizmo.UsePivot(const axes: TAxes; const place: TVec; around, single: boolean);
begin
  givencenter := place;
  if Dragging then
    exit;
  Frame    := axes;
  Framed   := True;
  centered := around;
  alone    := single;
end;

procedure TGizmo.NoPivot;
begin
  if Dragging then
    exit;
  Framed   := False;
  centered := False;
end;

procedure TGizmo.Place(const cam: TCamera; const pos, spot: TVector3f; w, h: integer);
const
  EDGE_ON = 0.05;   // casi de lado no cambia de sentido, para que no parpadee
var
  k: integer;
  depth: double;
  look: TVec;
begin
  for k := 0 to 2 do
  begin
    eye[k]    := cam.Position[k];
    forw[k]   := cam.View[k] - cam.Position[k];
    up[k]     := cam.UpVector[k];
    origin[k] := spot[k];
    pivot[k]  := pos[k];
    if (Framed = False) and (Dragging = False) then
      Frame[k] := Unit3(k);
  end;
  if centered then
    center := givencenter
  else
    center := pivot;
  forw  := Normal(forw);
  side  := Normal(Cross(forw, up));
  up    := Cross(side, forw);
  vw    := w;
  vh    := h;
  focal := h / 2 / tan(22.5 * Pi / 180);   // la vista usa 45 grados
  depth := Dot(AddMul(origin, eye, -1), forw);
  usable := (depth > 0.3) and (h > 0);
  look := Normal(AddMul(eye, origin, -1));
  for k := 0 to 2 do
    if (facing[k] = 0) or ((Dragging = False) and (abs(Dot(look, Frame[k])) > EDGE_ON)) then
      facing[k] := IfThen(Dot(look, Frame[k]) < 0, -1, 1);
  if usable then
    size := RING_PIXELS * depth / focal
  else if Dragging = False then
    Hot := ghNone;
end;

function TGizmo.Project(const p: TVec; out x, y: double): boolean;
var
  d: TVec;
  depth: double;
begin
  d      := AddMul(p, eye, -1);
  depth  := Dot(d, forw);
  Result := depth > 0.01;
  if Result = False then
    exit;
  x := vw / 2 + Dot(d, side) * focal / depth;
  y := vh / 2 - Dot(d, up) * focal / depth;
end;

function TGizmo.Ray(x, y: integer): TVec;
begin
  Result := Normal(AddMul(AddMul(forw, side, (x - vw / 2) / focal), up, (vh / 2 - y) / focal));
end;

// Punto del plano (que pasa por origin) que hay bajo el puntero.
function TGizmo.OnPlane(x, y: integer; const n: TVec; out p: TVec): boolean;
var
  d: TVec;
  t: double;
begin
  Result := False;
  d := Ray(x, y);
  t := Dot(d, n);
  if abs(t) < 1e-4 then
    exit;
  t := Dot(AddMul(origin, eye, -1), n) / t;
  if (t <= 0) or (t > MAX_REACH) then
    exit;
  p      := AddMul(eye, d, t);
  Result := True;
end;

// Punto del eje mas cercano a la linea del puntero, en unidades desde origin.
function TGizmo.OnAxis(x, y: integer; const a: TVec; out t: double): boolean;
var
  d, w: TVec;
  b, den, along: double;
begin
  Result := False;
  d   := Ray(x, y);
  w   := AddMul(origin, eye, -1);
  b   := Dot(a, d);
  den := 1 - b * b;
  if den < 1e-4 then
    exit;
  t     := (b * Dot(d, w) - Dot(a, w)) / den;
  along := Dot(d, w) + t * b;
  Result := (along > 0) and (along < MAX_REACH);
end;

// Se ocultan las flechas y planos que se ven de canto: no se podrian usar bien.
function TGizmo.Shown(h: TGizmoHandle): boolean;
var
  look: TVec;
begin
  Result := usable;
  if Result = False then
    exit;
  look := Normal(AddMul(origin, eye, -1));
  case h of
    ghNone: Result := False;
    ghMoveX..ghMoveZ: Result := abs(Dot(look, Frame[Ord(h) - Ord(ghMoveX)])) < 0.985;
    ghPlaneX..ghPlaneZ: Result := abs(Dot(look, Frame[Ord(h) - Ord(ghPlaneX)])) > 0.15;
  end;
end;

function TGizmo.RingAxis(h: TGizmoHandle): TVec;
begin
  if h = ghRotView then
    Result := Normal(AddMul(eye, origin, -1))
  else
    Result := Frame[Ord(h) - Ord(ghRotX)];
end;

// Punto i del anillo. Devuelve False en la mitad de atras, que no se dibuja.
function TGizmo.RingPoint(h: TGizmoHandle; i: integer; out p: TVec): boolean;
var
  u, v, dir: TVec;
  r: double;
begin
  Basis(RingAxis(h), u, v);
  r   := i * 2 * Pi / RING_STEPS;
  dir := AddMul(Vec(u[0] * cos(r), u[1] * cos(r), u[2] * cos(r)), v, sin(r));
  Result := (h = ghRotView) or (Dot(dir, Normal(AddMul(eye, origin, -1))) > -0.03);
  if h = ghRotView then
    p := AddMul(origin, dir, size * VIEW_RING)
  else
    p := AddMul(origin, dir, size);
end;

// Esquina i (0..3) del cuadrado perpendicular al eje k.
function TGizmo.PlanePoint(k, i: integer): TVec;
const
  a: array[0..3] of double = (PLANE_NEAR, PLANE_FAR, PLANE_FAR, PLANE_NEAR);
  b: array[0..3] of double = (PLANE_NEAR, PLANE_NEAR, PLANE_FAR, PLANE_FAR);
begin
  Result := AddMul(ArrowPoint((k + 1) mod 3, a[i]), Frame[(k + 2) mod 3], size * b[i] * facing[(k + 2) mod 3]);
end;

// Punto de la flecha del eje k, a r del centro; negativo, hacia la punta del otro lado.
function TGizmo.ArrowPoint(k: integer; r: double): TVec;
begin
  Result := AddMul(origin, Frame[k], size * r * facing[k]);
end;

function TGizmo.HitTest(x, y: integer): TGizmoHandle;
var
  h: TGizmoHandle;
  i, k: integer;
  best, d, x1, y1, x2, y2: double;
  p: TVec;
  inside, front, wasfront: boolean;
  px, py: array[0..3] of double;
begin
  Result := ghNone;
  if usable = False then
    exit;

  // los cuadrados, si el puntero esta dentro
  for k := 0 to 2 do
    if Shown(TGizmoHandle(Ord(ghPlaneX) + k)) then
    begin
      inside := True;
      for i := 0 to 3 do
        inside := Project(PlanePoint(k, i), px[i], py[i]) and inside;
      if inside = False then
        continue;
      for i := 0 to 3 do
        if ((py[i] > y) <> (py[(i + 1) mod 4] > y)) and
          (x < (px[(i + 1) mod 4] - px[i]) * (y - py[i]) / (py[(i + 1) mod 4] - py[i]) + px[i]) then
          inside := not inside;
      // inside empezo en True: cambia una vez si esta dentro
      if inside = False then
      begin
        Result := TGizmoHandle(Ord(ghPlaneX) + k);
        exit;
      end;
    end;

  best := GRAB_PIXELS;

  // las flechas, sin el centro, donde se juntan las tres
  for h := ghMoveX to ghMoveZ do
    if Shown(h) then
    begin
      k := Ord(h) - Ord(ghMoveX);
      for i := 0 to 1 do   // la flecha entera y la punta del otro lado
        if Project(ArrowPoint(k, IfThen(i = 0, 0.12, -ARROW_LENGTH)), x1, y1) and
          Project(ArrowPoint(k, IfThen(i = 0, 1, -1) * (ARROW_LENGTH + CONE_LENGTH)), x2, y2) then
        begin
          d := SegmentDistance(x, y, x1, y1, x2, y2);
          if d < best then
          begin
            best   := d;
            Result := h;
          end;
        end;
    end;
  if Result <> ghNone then
    exit;

  for h := ghRotX to ghRotView do
  begin
    wasfront := False;
    x1 := 0;
    y1 := 0;
    for i := 0 to RING_STEPS do
    begin
      front := RingPoint(h, i, p);
      front := Project(p, x2, y2) and front;
      if front and wasfront then
      begin
        d := SegmentDistance(x, y, x1, y1, x2, y2);
        if d < best then
        begin
          best   := d;
          Result := h;
        end;
      end;
      wasfront := front;
      x1 := x2;
      y1 := y2;
    end;
  end;
end;

procedure TGizmo.Draw;
var
  h: TGizmoHandle;
  i, k, way: integer;
  p, u, v, tip, base: TVec;
  front, open: boolean;

  procedure Paint(handle: TGizmoHandle; k: integer; alpha: double);
  const
    colors: array[0..3, 0..2] of double =
      ((0.95, 0.20, 0.20), (0.35, 0.90, 0.10), (0.20, 0.40, 1.00), (0.85, 0.85, 0.85));
  begin
    if handle = Hot then
      glColor4f(1, 0.85, 0.1, Min(1, alpha + 0.25))
    else if Dragging then
      glColor4f(colors[k, 0], colors[k, 1], colors[k, 2], alpha * 0.4)
    else
      glColor4f(colors[k, 0], colors[k, 1], colors[k, 2], alpha);
  end;

  procedure Vertex(const p: TVec);
  begin
    glVertex3f(p[0], p[1], p[2]);
  end;

  // Circulo de cara a la camara en el centro de los giros.
  procedure Dot_(pixels: double);
  var
    i: integer;
    r: double;
  begin
    r := Dot(AddMul(center, eye, -1), forw);
    if r <= 0.3 then
      exit;   // detras de la camara
    r := pixels * r / focal;
    glBegin(GL_TRIANGLE_FAN);
    for i := 0 to 24 do
      Vertex(AddMul(AddMul(center, side, r * cos(i * Pi / 12)), up, r * sin(i * Pi / 12)));
    glEnd;
  end;

begin
  if usable = False then
    exit;

  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_DEPTH_TEST);     // siempre por delante del objeto
  glDepthMask(False);
  glDisable(GL_LIGHTING);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_CULL_FACE);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_FOG);
  glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glEnable(GL_LINE_SMOOTH);
  glLineWidth(2.5);

  for h := ghRotX to ghRotView do
  begin
    Paint(h, Ord(h) - Ord(ghRotX), 0.95);
    open := False;
    for i := 0 to RING_STEPS do
    begin
      front := RingPoint(h, i, p);
      if front and not open then
        glBegin(GL_LINE_STRIP);
      if open and not front then
        glEnd;
      open := front;
      if front then
        Vertex(p);
    end;
    if open then
      glEnd;
  end;

  for k := 0 to 2 do
  begin
    h := TGizmoHandle(Ord(ghPlaneX) + k);
    if Shown(h) = False then
      continue;
    Paint(h, k, 0.45);
    glBegin(GL_QUADS);
    for i := 0 to 3 do
      Vertex(PlanePoint(k, i));
    glEnd;
  end;

  for k := 0 to 2 do
  begin
    h := TGizmoHandle(Ord(ghMoveX) + k);
    if Shown(h) = False then
      continue;
    Paint(h, k, 1);
    glBegin(GL_LINES);
    Vertex(origin);
    Vertex(ArrowPoint(k, ARROW_LENGTH));
    glEnd;
    Basis(Frame[k], u, v);
    for way := 0 to 1 do
    begin
      base := ArrowPoint(k, IfThen(way = 0, 1, -1) * ARROW_LENGTH);
      tip  := ArrowPoint(k, IfThen(way = 0, 1, -1) * (ARROW_LENGTH + CONE_LENGTH));
      glBegin(GL_TRIANGLE_FAN);
      Vertex(tip);
      for i := 0 to 16 do
        Vertex(AddMul(AddMul(base, u, size * CONE_RADIUS * cos(i * Pi / 8)), v, size * CONE_RADIUS * sin(i * Pi / 8)));
      glEnd;
    end;
  end;

  if ShowPivot or centered then
  begin
    glColor4f(0, 0, 0, 0.8);
    Dot_(PIVOT_PIXELS + 2);
    glColor4f(1, 1, 1, 1);
    Dot_(PIVOT_PIXELS);
  end;

  glPopAttrib;
end;

function TGizmo.BeginDrag(x, y: integer; rux, ruy, ruz: single): boolean;
var
  t, x1, y1, x2, y2, best, d: double;
  u, v, p, r: TVec;
  i, k: integer;
begin
  Result := False;
  Hot := HitTest(x, y);
  if Hot = ghNone then
    exit;

  startpos   := origin;
  startpivot := pivot;
  startcenter := center;
  lastx    := x;
  lasty    := y;
  travel   := Vec(0, 0, 0);
  turned   := 0;
  applied  := 0;
  stepped  := False;
  fine     := False;

  startrot := AxesOf(rux, ruy, ruz);

  // Cuanto coincide el eje del anillo con el eje sobre el que gira cada angulo.
  follows := 0;
  case Hot of
    ghRotX:
    begin
      follows    := cos(ruz * Pi / 180);
      startangle := rux;
    end;
    ghRotY:
    begin
      follows    := startrot[1][1];
      startangle := ruy;
    end;
    ghRotZ:
    begin
      follows    := 1;
      startangle := ruz;
    end;
  end;
  if abs(follows) < 1 - 1e-7 then
    follows := 0
  else
    follows := Sign(follows);
  if Framed then
  begin
    // El angulo que cuenta es el que lleva respecto al pivote; si no comparten ese eje, o son
    // varios objetos, lo que se gire.
    follows := 0;
    if alone and (Hot in [ghRotX..ghRotZ]) then
    begin
      k := Ord(Hot) - Ord(ghRotX);
      for i := 0 to 2 do
        if abs(Dot(startrot[i], Frame[k])) > 0.99999 then
        begin
          follows    := 1;
          p          := startrot[(i + 1) mod 3];
          startangle := ArcTan2(Dot(p, Frame[(k + 2) mod 3]), Dot(p, Frame[(k + 1) mod 3])) * 180 / Pi;
        end;
    end;
  end;

  case Hot of
    ghMoveX..ghMoveZ:
    begin
      axis := Frame[Ord(Hot) - Ord(ghMoveX)];
      if OnAxis(x, y, axis, t) = False then
        exit;
      grab := AddMul(origin, axis, t);
    end;
    ghPlaneX..ghPlaneZ:
    begin
      axis := Frame[Ord(Hot) - Ord(ghPlaneX)];
      if OnPlane(x, y, axis, grab) = False then
        exit;
    end;
    else
    begin
      axis    := RingAxis(Hot);
      byangle := (abs(Dot(axis, Normal(AddMul(origin, eye, -1)))) > 0.35) and OnPlane(x, y, axis, p);
      if byangle then
      begin
        Basis(axis, u, v);
        r := AddMul(p, origin, -1);
        lastangle := ArcTan2(Dot(r, v), Dot(r, u));
      end
      else
      begin
        // Anillo casi de canto: se gira arrastrando a lo largo de su tangente.
        best := MaxDouble;
        for i := 0 to RING_STEPS - 1 do
          if RingPoint(Hot, i, p) and Project(p, x1, y1) then
          begin
            d := hypot(x1 - x, y1 - y);
            if d < best then
            begin
              best := d;
              grab := p;
            end;
          end;
        r := Normal(Cross(axis, AddMul(grab, origin, -1)));
        if not (Project(grab, x1, y1) and Project(AddMul(grab, r, size * 0.05), x2, y2)) then
          exit;
        d := hypot(x2 - x1, y2 - y1);
        if d < 1e-6 then
          exit;
        tanx := (x2 - x1) / d;
        tany := (y2 - y1) / d;
      end;
    end;
  end;

  handle := AddMul(grab, origin, -1);
  for i := 0 to 3 do
    farthest[i] := -MaxDouble;
  Dragging := True;
  Result   := True;
end;

{ Calcula posicion y angulos (en grados, 0 a 360) para el puntero en x, y.
  Devuelve False si no hay cambio o el puntero no da una posicion valida. }
function TGizmo.Drag(x, y: integer; snap, slow: boolean; var pos: TVector3f; var rux, ruy, ruz: single): boolean;
var
  t, a: double;
  coord: single;
  p, u, v, r, keep: TVec;
  k: integer;
begin
  Result := False;
  if (Dragging = False) or ((x = lastx) and (y = lasty) and (turned = 0) and
    (Hot in [ghRotX..ghRotView])) then
    exit;

  // las cuentas parten siempre de donde estaba el objeto al agarrarlo
  keep   := origin;
  origin := startpos;
  try
    case Hot of
      ghMoveX..ghMoveZ:
      begin
        if OnAxis(x, y, axis, t) = False then
          exit;
        p := AddMul(startpos, axis, t);
      end;
      ghPlaneX..ghPlaneZ:
      begin
        if OnPlane(x, y, axis, p) = False then
          exit;
      end;
      else
      begin
        if byangle then
        begin
          if OnPlane(x, y, axis, p) = False then
            exit;
          Basis(axis, u, v);
          r := AddMul(p, origin, -1);
          a := ArcTan2(Dot(r, v), Dot(r, u));
          t := a - lastangle;
          if t > Pi then
            t := t - 2 * Pi;
          if t < -Pi then
            t := t + 2 * Pi;
          lastangle := a;
        end
        else
          t := ((x - lastx) * tanx + (y - lasty) * tany) / RING_PIXELS;
        lastx := x;
        lasty := y;
        if slow then
          t := t * SLOW_FACTOR;
        turned := turned + t;
        fine   := slow;

        // Se ajusta el angulo del objeto (90, 95...). Si el objeto esta inclinado
        // y el anillo cambia varios angulos, se ajusta lo girado.
        applied := turned;
        stepped := snap;
        if snap then
        begin
          a := applied * 180 / Pi;
          if follows <> 0 then
            a := (Round((startangle + a * follows) / SNAP_DEGREES) * SNAP_DEGREES - startangle) * follows
          else
            a := Round(a / SNAP_DEGREES) * SNAP_DEGREES;
          applied := a * Pi / 180;
        end;

        AnglesFrom(startrot, axis, applied, rux, ruy, ruz);
        Result := True;
        exit;
      end;
    end;

    t := 1;
    if slow then
      t := SLOW_FACTOR;
    travel := AddMul(travel, AddMul(p, grab, -1), t);
    grab   := p;
    p      := AddMul(startpivot, travel, 1);

    // solo cambian las coordenadas del tirador: las demas quedan exactas
    for k := 0 to 2 do
      if Framed or Moves(k) then
      begin
        coord := p[k];
        if pos[k] <> coord then
        begin
          pos[k] := coord;
          Result := True;
        end;
      end;
  finally
    origin := keep;
  end;
end;

procedure TGizmo.EndDrag;
begin
  Dragging := False;
end;

function TGizmo.Following: boolean;
begin
  Result := Dot(camspeed, camspeed) > 0;
end;

function TGizmo.CenterAt(out x, y: integer): boolean;
var
  px, py: double;
begin
  Result := usable and Project(origin, px, py);
  if Result = False then
    exit;
  x := Round(EnsureRange(px, 0, vw - 1));
  y := Round(EnsureRange(py, 0, vh - 1));
end;

procedure TGizmo.Follow(var cam: TCamera; dt: double);
const
  MARGIN = 0.18;   // parte de la vista, junto a cada borde, en la que sigue
  SPEED  = 0.5;    // alturas de la vista por segundo, en el borde
  SMOOTH = 0.25;   // segundos en recorrer ~63% del cambio de velocidad
var
  target, want, along: TVec;
  gap, push: array[0..3] of double;   // izquierda, derecha, arriba, abajo
  x, y, m, len, k: double;
  i: integer;
begin
  target := Vec(0, 0, 0);
  if Dragging and usable and (Hot in [ghMoveX..ghPlaneZ]) and Project(AddMul(origin, handle, 1), x, y) then
  begin
    gap[0] := x;
    gap[1] := vw - x;
    gap[2] := y;
    gap[3] := vh - y;
    m      := MARGIN * Min(vw, vh);
    for i := 0 to 3 do
    begin
      // agarrado ya cerca del borde: no empieza hasta que se acerca mas
      farthest[i] := Max(farthest[i], gap[i]);
      push[i]   := EnsureRange((Min(m, farthest[i]) - gap[i]) / m, 0, 1.5);
    end;
    want := AddMul(AddMul(target, side, push[1] - push[0]), up, push[2] - push[3]);

    // solo en las direcciones en que se mueve el objeto
    along := target;
    for i := 0 to 2 do
      if Moves(i) then
        along := AddMul(along, Frame[i], Dot(want, Frame[i]));
    len := sqrt(Dot(want, want));
    if len > 1e-6 then
      target := AddMul(target, along, SPEED * vh * PixelSize / Max(sqrt(Dot(along, along)) / len, 0.3));
  end;

  dt := EnsureRange(dt, 0, 0.1);
  k  := 1 - Exp(-dt / SMOOTH);
  camspeed := AddMul(camspeed, AddMul(target, camspeed, -1), k);
  if (Dot(target, target) = 0) and (Dot(camspeed, camspeed) <= Sqr(PixelSize)) then
  begin
    camspeed := target;   // menos de un pixel por segundo: parada
    exit;
  end;
  for i := 0 to 2 do
  begin
    cam.Position[i] := cam.Position[i] + camspeed[i] * dt;
    cam.View[i]     := cam.View[i] + camspeed[i] * dt;
  end;
end;

function TGizmo.TurnedPoint(const p: TVector3f): TVector3f;
var
  v: TVec;
  k: integer;
begin
  for k := 0 to 2 do
    v[k] := p[k] - startcenter[k];
  v := Rotate(v, axis, applied);
  for k := 0 to 2 do
    Result[k] := startcenter[k] + v[k];
end;

procedure TGizmo.TurnedAngles(srx, sry, srz: single; var rux, ruy, ruz: single);
begin
  TurnAngles(srx, sry, srz, axis, applied, rux, ruy, ruz);
end;

function TGizmo.Turning(out around: TVec): boolean;
begin
  Result := Dragging and (Hot in [ghRotX..ghRotZ]);
  if Result then
    around := axis;
end;

procedure TGizmo.TurnMore(angle: double; var rux, ruy, ruz: single);
begin
  applied := applied + angle;
  AnglesFrom(startrot, axis, applied, rux, ruy, ruz);
end;

function TGizmo.Moves(k: integer): boolean;
begin
  case Hot of
    ghMoveX..ghMoveZ: Result := k = Ord(Hot) - Ord(ghMoveX);
    ghPlaneX..ghPlaneZ: Result := k <> Ord(Hot) - Ord(ghPlaneX);
    else
      Result := False;
  end;
end;

function TGizmo.PixelSize: double;
begin
  Result := size / RING_PIXELS;
end;

function TGizmo.Caption(const pos: TVector3f; rux, ruy, ruz: single): string;
const
  letters: array[0..2] of char = ('X', 'Y', 'Z');
  degree = #$C2#$B0;   // simbolo de grado en UTF-8
var
  k, a, b, digits: integer;
  t: double;
  angles: array[0..2] of single;

  // Con pivote no hay una coordenada que leer: lo recorrido por ese eje.
  function Moved(k: integer): string;
  var
    i: integer;
    sum: double;
  begin
    if Framed = False then
      exit(Format('%s  %.3f', [letters[k], pos[k]]));
    sum := 0;
    for i := 0 to 2 do
      sum := sum + (pos[i] - startpivot[i]) * Frame[k][i];
    Result := Format('%s  %s%.3f', [letters[k], Copy('+', 1, Ord(sum >= 0)), sum]);
  end;

begin
  digits := 1 + Ord(fine);
  angles[0] := rux;
  angles[1] := ruy;
  angles[2] := ruz;
  case Hot of
    ghMoveX..ghMoveZ:
    begin
      k      := Ord(Hot) - Ord(ghMoveX);
      Result := Moved(k);
    end;
    ghPlaneX..ghPlaneZ:
    begin
      k := Ord(Hot) - Ord(ghPlaneX);
      a := Ord(k = 0);          // los otros dos ejes, en orden
      b := 2 - Ord(k = 2);
      Result := Moved(a) + '    ' + Moved(b);
    end;
    ghRotX..ghRotZ:
    begin
      k      := Ord(Hot) - Ord(ghRotX);
      if Framed then
      begin
        t      := applied * 180 / Pi + 0.0;
        Result := Format('%s  %s%.*f', [letters[k], Copy('+', 1, Ord(t >= 0)), digits, t]) + degree;
        if follows <> 0 then
        begin
          t      := startangle + t;
          t      := t - 360 * Round(t / 360);
          Result := Result + Format('  (%.*f', [digits, t]) + degree + Tr(' to these axes)');
        end;
        exit;
      end;
      Result := Format('%s  %.*f', [letters[k], digits, angles[k]]) + degree;
      if stepped and (follows = 0) then
        Result := Result + Format('  (%.0f', [applied * 180 / Pi + 0.0]) + degree + ')';
    end;
    ghRotView: // no corresponde a un solo angulo: lo girado desde que se agarro
      Result := Format('%.*f', [digits, applied * 180 / Pi + 0.0]) + degree;
    else
      Result := '';
  end;
end;

// Debajo del tirador.
procedure TGizmo.CaptionAt(out x, y: integer);
const
  GAP = 9;
var
  i, k: integer;
  px, py, cx, low: double;
  p: TVec;

  procedure Lowest(const p: TVec);
  begin
    if Project(p, px, py) and (py > low) then
    begin
      low := py;
      cx  := px;
    end;
  end;

begin
  cx  := vw / 2;
  low := -MaxDouble;
  case Hot of
    ghMoveX..ghMoveZ:
    begin
      k := Ord(Hot) - Ord(ghMoveX);
      Lowest(ArrowPoint(k, ARROW_LENGTH + CONE_LENGTH));
      Lowest(ArrowPoint(k, -ARROW_LENGTH - CONE_LENGTH));
    end;
    ghPlaneX..ghPlaneZ:
      for i := 0 to 3 do
        Lowest(PlanePoint(Ord(Hot) - Ord(ghPlaneX), i));
    else
      for i := 0 to RING_STEPS - 1 do
        if RingPoint(Hot, i, p) then
          Lowest(p);
  end;
  x := Round(cx);
  y := Round(EnsureRange(low, 0, vh)) + GAP;
end;

end.
