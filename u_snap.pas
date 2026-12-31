{ Pega el objeto que se mueve a los que tiene cerca.

  Junta los bordes del objeto con las caras planas de los demas (suelos, paredes)
  y con sus bordes, eje a eje. Al bajar hasta un suelo tambien toma su inclinacion:
  gira el objeto lo justo para que quede perpendicular al suelo bajo su centro.
  Varios objetos a la vez se apoyan como un bloque, sin inclinarse.

  Uso:
    Snapper.Start(objetos, posicion);              // al agarrarlos
    Snapper.Apply(posicion, ejes, alcance);        // en cada imagen, con Shift
    if Snapper.Tilted then                         // girar con TurnAngles
      ... Snapper.TiltAxis, Snapper.TiltAngle ...  // desde el giro inicial
    Snapper.Draw;                                  // marca donde se ha pegado
    Snapper.Release;                               // sin Shift o al soltar

  SetFrame, antes de Start, cambia los ejes del mapa por los del pivote: las cajas, los suelos y los
  ejes de Apply son entonces los suyos.

  Mine y Map eligen a que objetos se pega: los creados por el usuario y los
  originales del mapa. Solo cuentan los que tienen el modelo cargado. }
unit u_snap;

interface

uses
  VectorTypes, u_gizmo, u_Objects;

type
  // Un objeto del mapa: city.IPL[ipl].InstObjects[item].
  TMapItem = record
    ipl, item: integer;
  end;

  TSnapAxes = set of 0..2;

  TSnapBox = record
    lo, hi: array[0..2] of single;
  end;

  // Triangulo perpendicular a un eje, con el rectangulo que ocupa. Con axis SLOPE
  // es un suelo inclinado y p son sus vertices.
  TSnapFace = record
    axis: integer;
    at: single;
    box: TSnapBox;
    p: array[0..2] of TVector3f;
  end;

  TSnapTarget = record
    ipl, item: integer;
    box: TSnapBox;
    faces: array of TSnapFace;
  end;

  TSnapper = object
  private
    items: array of TMapItem;           // lo que se mueve
    ready: boolean;
    own: TSnapBox;                      // respecto a la posicion del objeto
    standing: TVec;                     // eje del objeto que apunta hacia arriba
    base: double;                       // de la posicion a la base, por ese eje
    slopex, slopey: double;             // pendiente del suelo al que se ha pegado
    targets: array of TSnapTarget;      // ya medidos en este arrastre
    snapped: TSnapAxes;
    place: array[0..2] of single;       // donde se ha pegado en cada eje
    pos: TVector3f;
    framed: boolean;                    // si no, los ejes del mapa
    frame: TAxes;
    start_: TVector3f;                  // el punto del mapa desde el que se mide con frame
    here: TVector3f;                    // lo que se mueve, en el mapa
    function Measure(L, i: integer; const from: TVector3f; wantfaces: boolean; out target: TSnapTarget;
      upright: boolean = False): boolean;
    function Moving(L, i: integer): boolean;
    procedure Pull(var p: TVector3f; axes: TSnapAxes; reach: single);
    function Find(L, i: integer): integer;
  public
    Mine, Map: boolean;
    WantAll: boolean;                   // Triangles los da todos, no solo los rectos y los suelos
    Tilted: boolean;                    // se ha pegado a un suelo
    TiltAxis: TVec;
    TiltAngle: double;                  // en radianes
    procedure SetFrame(on_: boolean; const axes: TAxes; const from: TVector3f);
    procedure Start(const objects: array of TMapItem; const at: TVector3f);
    procedure Apply(var p: TVector3f; axes: TSnapAxes; reach: single);
    procedure Release;
    procedure Draw;
    // caja del modelo de un objeto, sin girar; False si no esta cargado
    function ModelBox(L, i: integer; out box: TSnapBox): boolean;
    // sus triangulos, en el mapa; para u_ruler
    function Triangles(L, i: integer; out target: TSnapTarget): boolean;
  end;

// Ejes de un objeto en el mundo, segun su giro.
function InstAxes(inst: TINST): TAxes;

implementation

uses
  Math, OpenGL12, RenderWareDFF, u_edit;

const
  FLAT      = 0.999;    // coseno minimo para dar una cara por plana
  EDGE_SIZE = 60;       // los bordes de algo mayor (terreno) no son utiles
  FACE_GAP  = 0.25;     // margen a los lados al buscar caras
  SLOPE     = 3;
  ANY_FACE  = 4;        // con WantAll
  WALKABLE  = 0.5;      // hasta 60 grados de pendiente cuenta como suelo

function Overlaps(const a, b: TSnapBox; axis: integer; gap: single): boolean;
var
  k: integer;
begin
  Result := True;
  for k := 0 to 2 do
    if k <> axis then
      Result := Result and (a.lo[k] <= b.hi[k] + gap) and (b.lo[k] <= a.hi[k] + gap);
end;

function InstAxes(inst: TINST): TAxes;
var
  x, y, z, w, len: double;
begin
  // la misma matriz que TINST.SetQuaternion
  len := sqrt(sqr(inst.rx) + sqr(inst.ry) + sqr(inst.rz) + sqr(inst.rw));
  if len < 1e-6 then
    len := 1;
  x := inst.rx / len;
  y := inst.ry / len;
  z := inst.rz / len;
  w := inst.rw / len;
  Result[0][0] := 1 - 2 * (y * y + z * z);
  Result[0][1] := 2 * (x * y - z * w);
  Result[0][2] := 2 * (x * z + y * w);
  Result[1][0] := 2 * (x * y + z * w);
  Result[1][1] := 1 - 2 * (x * x + z * z);
  Result[1][2] := 2 * (y * z - x * w);
  Result[2][0] := 2 * (x * z - y * w);
  Result[2][1] := 2 * (y * z + x * w);
  Result[2][2] := 1 - 2 * (x * x + y * y);
end;

procedure TSnapper.SetFrame(on_: boolean; const axes: TAxes; const from: TVector3f);
begin
  framed := on_;
  frame  := axes;
  start_ := from;
end;

function TSnapper.ModelBox(L, i: integer; out box: TSnapBox): boolean;
var
  me: TSnapTarget;
  zero: TVector3f;
begin
  FillChar(zero, SizeOf(zero), 0);
  Result := Measure(L, i, zero, True, me, True);   // con caras no toca lo que se arrastra
  box    := me.box;
end;

function TSnapper.Triangles(L, i: integer; out target: TSnapTarget): boolean;
var
  zero: TVector3f;
begin
  FillChar(zero, SizeOf(zero), 0);
  Result := Measure(L, i, zero, True, target);
end;

{ Caja y caras de un objeto, con las coordenadas medidas desde from. Coloca cada
  pieza del modelo igual que al dibujarlo. Sin wantfaces es el objeto que se
  mueve, y calcula standing y base. Con upright, como si estuviera en el origen y sin girar. }
function TSnapper.Measure(L, i: integer; const from: TVector3f; wantfaces: boolean; out target: TSnapTarget;
  upright: boolean = False): boolean;
var
  inst: TINST;
  model: TDffLoader;
  m, t, n: array[0..3, 0..2] of double;   // m: ejes del objeto en el mundo y posicion
  points: array of TVector3f;
  a, f, g, k, j, v, steps, count: integer;
  idx: array[0..2] of integer;
  turn: TAxes;
  len: double;
  e1, e2, nor: array[0..2] of double;
  first: boolean;
begin
  Result := False;
  target.ipl  := L;
  target.item := i;
  target.faces := nil;
  FillChar(target.box, SizeOf(target.box), 0);
  inst := city.IPL[L].InstObjects[i];
  if (inst.LoadedModelIndex < 0) or (inst.LoadedModelIndex >= GtaObject.ComponentCount) or
    not (GtaObject.Components[inst.LoadedModelIndex] is TDFFUnit) then
    exit;
  if TDFFUnit(GtaObject.Components[inst.LoadedModelIndex]).IDE <> inst.id then
    exit;
  model := TDFFUnit(GtaObject.Components[inst.LoadedModelIndex]).model;
  if (model = nil) or (model.loaded = False) or (Length(model.Clump) = 0) then
    exit;

  FillChar(m, SizeOf(m), 0);
  if upright then
    for k := 0 to 2 do
      m[k, k] := 1
  else
  begin
    turn := InstAxes(inst);
    for j := 0 to 2 do
      for k := 0 to 2 do
        m[j, k] := turn[j][k];
  end;
  if upright = False then
    for k := 0 to 2 do
      m[3, k] := inst.Location[k] - from[k];
  if framed and (upright = False) then
  begin
    n := m;
    for j := 0 to 3 do
      for k := 0 to 2 do
        m[j, k] := n[j, 0] * frame[k][0] + n[j, 1] * frame[k][1] + n[j, 2] * frame[k][2];
  end;

  if wantfaces = False then
  begin
    // El eje Z, salvo que el objeto este tumbado: entonces el mas vertical.
    a := 2;
    if m[2, 2] < 0.5 then
      for k := 0 to 1 do
        if abs(m[k, 2]) > abs(m[a, 2]) then
          a := k;
    for k := 0 to 2 do
      standing[k] := m[a, k] * IfThen(m[a, 2] < 0, -1, 1);
    base := 0;
  end;

  first := True;
  count := 0;
  with model.Clump[0] do
    for a := 0 to High(Atomic) do
    begin
      g := integer(Atomic[a].Data.GeometryNum);
      if (g < 0) or (g > High(GeometryList.Geometry)) or model.HiddenExtra(integer(Atomic[a].Data.FrameNum)) then
        continue;

      // t: de la pieza al mundo, pasando por las piezas de las que cuelga
      FillChar(t, SizeOf(t), 0);
      for k := 0 to 2 do
        t[k, k] := 1;
      f := integer(Atomic[a].Data.FrameNum);
      steps := 0;
      while (f >= 0) and (f <= High(FrameList.Data.Frame)) and (steps < 64) do
      begin
        for j := 0 to 3 do
          for k := 0 to 2 do
            n[j, k] := t[j, 0] * FrameList.Data.Frame[f].matrix4[0][k] + t[j, 1] * FrameList.Data.Frame[f].matrix4[1][k] +
              t[j, 2] * FrameList.Data.Frame[f].matrix4[2][k] + Ord(j = 3) * FrameList.Data.Frame[f].matrix4[3][k];
        t := n;
        f := FrameList.Data.Frame[f].Parent;
        Inc(steps);
      end;
      for j := 0 to 3 do
        for k := 0 to 2 do
          n[j, k] := t[j, 0] * m[0, k] + t[j, 1] * m[1, k] + t[j, 2] * m[2, k] + Ord(j = 3) * m[3, k];
      t := n;

      with GeometryList.Geometry[g].Data do
      begin
        SetLength(points, Length(Vertex));
        for v := 0 to High(Vertex) do
          for k := 0 to 2 do
          begin
            points[v][k] := Vertex[v][0] * t[0, k] + Vertex[v][1] * t[1, k] + Vertex[v][2] * t[2, k] + t[3, k];
            if first or (points[v][k] < target.box.lo[k]) then
              target.box.lo[k] := points[v][k];
            if first or (points[v][k] > target.box.hi[k]) then
              target.box.hi[k] := points[v][k];
            if k = 2 then
            begin
              len := points[v][0] * standing[0] + points[v][1] * standing[1] + points[v][2] * standing[2];
              if (wantfaces = False) and (first or (len < base)) then
                base := len;
              first := False;
            end;
          end;

        if wantfaces then
          for f := 0 to High(Face) do
          begin
            idx[0] := Face[f].V1;
            idx[1] := Face[f].V2;
            idx[2] := Face[f].V3;
            if Max(idx[0], Max(idx[1], idx[2])) > High(points) then
              continue;
            for k := 0 to 2 do
            begin
              e1[k] := points[idx[1]][k] - points[idx[0]][k];
              e2[k] := points[idx[2]][k] - points[idx[0]][k];
            end;
            nor[0] := e1[1] * e2[2] - e1[2] * e2[1];
            nor[1] := e1[2] * e2[0] - e1[0] * e2[2];
            nor[2] := e1[0] * e2[1] - e1[1] * e2[0];
            len := sqrt(sqr(nor[0]) + sqr(nor[1]) + sqr(nor[2]));
            if len < 1e-6 then
              continue;
            // 0..2: cara recta en ese eje; SLOPE: suelo inclinado
            for k := 0 to ANY_FACE do
              if (WantAll and (k = ANY_FACE)) or ((WantAll = False) and (k < SLOPE) and (abs(nor[Min(k, 2)]) >= FLAT * len)) or
                ((WantAll = False) and (k = SLOPE) and (abs(nor[2]) < FLAT * len) and (abs(nor[2]) >= WALKABLE * len)) then
              begin
                if count = Length(target.faces) then
                  SetLength(target.faces, 32 + count * 2);
                target.faces[count].axis := k;
                if k < SLOPE then
                  target.faces[count].at := (points[idx[0]][k] + points[idx[1]][k] + points[idx[2]][k]) / 3;
                for j := 0 to 2 do
                  target.faces[count].p[j] := points[idx[j]];
                for j := 0 to 2 do
                begin
                  target.faces[count].box.lo[j] := Min(points[idx[0]][j], Min(points[idx[1]][j], points[idx[2]][j]));
                  target.faces[count].box.hi[j] := Max(points[idx[0]][j], Max(points[idx[1]][j], points[idx[2]][j]));
                end;
                Inc(count);
              end;
          end;
      end;
    end;
  SetLength(target.faces, count);
  Result := not first;
end;

// Altura del triangulo en x, y. False si ese punto queda fuera.
function HeightAt(const f: TSnapFace; x, y: single; out z: single): boolean;
var
  d, a, b: double;
begin
  Result := False;
  d := (f.p[1][1] - f.p[2][1]) * (f.p[0][0] - f.p[2][0]) + (f.p[2][0] - f.p[1][0]) * (f.p[0][1] - f.p[2][1]);
  if abs(d) < 1e-9 then
    exit;
  a := ((f.p[1][1] - f.p[2][1]) * (x - f.p[2][0]) + (f.p[2][0] - f.p[1][0]) * (y - f.p[2][1])) / d;
  b := ((f.p[2][1] - f.p[0][1]) * (x - f.p[2][0]) + (f.p[0][0] - f.p[2][0]) * (y - f.p[2][1])) / d;
  if (a < -1e-4) or (b < -1e-4) or (a + b > 1 + 1e-4) then
    exit;
  z := a * f.p[0][2] + b * f.p[1][2] + (1 - a - b) * f.p[2][2];
  Result := True;
end;

procedure TSnapper.Start(const objects: array of TMapItem; const at: TVector3f);
var
  me: TSnapTarget;
  i, k: integer;
begin
  SetLength(items, Length(objects));
  targets := nil;
  snapped := [];
  Tilted  := False;
  ready   := False;
  for i := 0 to High(objects) do
  begin
    items[i] := objects[i];
    if Measure(items[i].ipl, items[i].item, at, False, me) = False then
      continue;
    for k := 0 to 2 do
    begin
      if (ready = False) or (me.box.lo[k] < own.lo[k]) then
        own.lo[k] := me.box.lo[k];
      if (ready = False) or (me.box.hi[k] > own.hi[k]) then
        own.hi[k] := me.box.hi[k];
    end;
    ready := True;
  end;
end;

function TSnapper.Moving(L, i: integer): boolean;
var
  n: integer;
begin
  Result := True;
  for n := 0 to High(items) do
    if (items[n].item = i) and (items[n].ipl = L) then
      exit;
  Result := False;
end;

// Indice en targets, midiendo el objeto la primera vez. -1 si no se puede.
function TSnapper.Find(L, i: integer): integer;
const
  zero: TVector3f = (0, 0, 0);
var
  t: TSnapTarget;
begin
  for Result := 0 to High(targets) do
    if (targets[Result].item = i) and (targets[Result].ipl = L) then
      exit;
  Result := -1;
  if framed then
  begin
    if Measure(L, i, start_, True, t) = False then
      exit;
  end
  else if Measure(L, i, zero, True, t) = False then
    exit;
  Result := Length(targets);
  SetLength(targets, Result + 1);
  targets[Result] := t;
end;

{ Ajusta p en los ejes indicados si hay algo a menos de reach. }
procedure TSnapper.Apply(var p: TVector3f; axes: TSnapAxes; reach: single);
var
  before, q: TVector3f;
  tilt: TVec;
  i, k: integer;
begin
  snapped := [];
  Tilted  := False;
  slopex  := 0;
  slopey  := 0;
  if (ready = False) or not (Mine or Map) then
    exit;
  // la altura al final: el suelo depende de donde quede el objeto
  here := p;
  q    := p;
  if framed then
    for k := 0 to 2 do
      q[k] := (p[0] - start_[0]) * frame[k][0] + (p[1] - start_[1]) * frame[k][1] + (p[2] - start_[2]) * frame[k][2];
  before := q;
  Pull(q, axes * [0, 1], reach);
  Pull(q, axes * [2], reach);
  pos := q;
  if framed = False then
    p := q
  else
  begin
    for k := 0 to 2 do
      p[k] := p[k] + (q[0] - before[0]) * frame[0][k] + (q[1] - before[1]) * frame[1][k] + (q[2] - before[2]) * frame[2][k];
    if Tilted then
    begin
      tilt := TiltAxis;
      for i := 0 to 2 do
        TiltAxis[i] := tilt[0] * frame[0][i] + tilt[1] * frame[1][i] + tilt[2] * frame[2][i];
    end;
  end;
end;

procedure TSnapper.Pull(var p: TVector3f; axes: TSnapAxes; reach: single);
var
  L, i, k, f, t: integer;
  me: TSnapBox;
  near, radius, size, bounds, height, floorz: single;
  best: array[0..2] of single;
  inst: TINST;
  n: TVec;
  d: double;

  procedure Try_(axis: integer; at: single; onlybase: boolean = False);
  var
    d: single;
  begin
    d := at - me.lo[axis];
    if (onlybase = False) and (abs(at - me.hi[axis]) < abs(d)) then
      d := at - me.hi[axis];
    if abs(d) < abs(best[axis]) then
    begin
      best[axis]  := d;
      place[axis] := at;
      Include(snapped, axis);
      if axis = 2 then
        Tilted := False;
    end;
  end;

  // Normal del triangulo, hacia arriba.
  function Up(const f: TSnapFace): TVec;
  var
    k: integer;
    a, b: TVec;
    len: double;
  begin
    for k := 0 to 2 do
    begin
      a[k] := f.p[1][k] - f.p[0][k];
      b[k] := f.p[2][k] - f.p[0][k];
    end;
    Result[0] := a[1] * b[2] - a[2] * b[1];
    Result[1] := a[2] * b[0] - a[0] * b[2];
    Result[2] := a[0] * b[1] - a[1] * b[0];
    len := sqrt(sqr(Result[0]) + sqr(Result[1]) + sqr(Result[2]));
    if Result[2] < 0 then
      len := -len;
    for k := 0 to 2 do
      Result[k] := Result[k] / len;
  end;

  // Apoya el objeto en el suelo f, inclinado como el. height: altura del suelo
  // bajo el centro del objeto.
  procedure Stand(const f: TSnapFace; height: single);
  var
    ground, sine: double;
    k: integer;
  begin
    n := Up(f);
    if (f.axis = 2) then
    begin // suelo llano: sin los decimales del modelo
      n[0] := 0;
      n[1] := 0;
      n[2] := 1;
    end;
    // altura del suelo en la posicion del objeto, que puede no ser su centro
    ground := height - (n[0] * (p[0] - (me.lo[0] + me.hi[0]) / 2) + n[1] * (p[1] - (me.lo[1] + me.hi[1]) / 2)) / n[2];
    d := ground - base / n[2] - p[2];
    if abs(d) >= abs(best[2]) then
      exit;
    best[2]  := d;
    place[2] := ground;
    Include(snapped, 2);
    slopex := -n[0] / n[2];
    slopey := -n[1] / n[2];

    // giro mas corto que lleva standing hasta la normal del suelo
    TiltAxis[0] := standing[1] * n[2] - standing[2] * n[1];
    TiltAxis[1] := standing[2] * n[0] - standing[0] * n[2];
    TiltAxis[2] := standing[0] * n[1] - standing[1] * n[0];
    sine := sqrt(sqr(TiltAxis[0]) + sqr(TiltAxis[1]) + sqr(TiltAxis[2]));
    TiltAngle := ArcTan2(sine, standing[0] * n[0] + standing[1] * n[1] + standing[2] * n[2]);
    if sine < 1e-4 then
      TiltAngle := 0
    else
      for k := 0 to 2 do
        TiltAxis[k] := TiltAxis[k] / sine;
    Tilted := True;
  end;

begin
  if axes = [] then
    exit;
  size := 0;
  for k := 0 to 2 do
  begin
    me.lo[k] := own.lo[k] + p[k];
    me.hi[k] := own.hi[k] + p[k];
    size     := Max(size, own.hi[k] - own.lo[k]);
    best[k]  := reach;
  end;
  near := Max(1, size / 2);   // separacion a la que un objeto aun es vecino

  for L := 0 to High(city.IPL) do
    for i := 0 to High(city.IPL[L].InstObjects) do
    begin
      inst := city.IPL[L].InstObjects[i];
      if inst.deleted or inst.unseen or inst.lodobject or (inst.LoadedModelIndex < 0) then
        continue;
      if inst.added then
      begin
        if Mine = False then
          continue;
      end
      else if Map = False then
        continue;

      // descarte rapido por distancia
      radius := 300;
      if (inst.id >= 0) and (inst.id <= High(city.idemapping)) and (city.idemapping[inst.id] <> nil) then
      begin
        bounds := TIDEinforecord(city.idemapping[inst.id]).collbounds.radius;
        if bounds > 0 then
          radius := EnsureRange(2 * bounds, 20, 300);
      end;
      radius := radius + size + near + reach;
      if (abs(inst.Location[0] - here[0]) > radius) or (abs(inst.Location[1] - here[1]) > radius) or
        (abs(inst.Location[2] - here[2]) > radius) or Moving(L, i) then
        continue;

      t := Find(L, i);
      if t < 0 then
        continue;
      with targets[t] do
        for k := 0 to 2 do
        begin
          if not (k in axes) or (Overlaps(me, box, k, near) = False) or
            (me.lo[k] > box.hi[k] + reach) or (me.hi[k] < box.lo[k] - reach) then
            continue;

          // Un solo objeto que baja a un suelo: manda la inclinacion del suelo.
          floorz := MaxSingle;
          if (k = 2) and (Length(items) = 1) then
            for f := 0 to High(faces) do
              if (faces[f].axis >= 2) and
                HeightAt(faces[f], (me.lo[0] + me.hi[0]) / 2, (me.lo[1] + me.hi[1]) / 2, height) and
                (height < (me.lo[2] + me.hi[2]) / 2 + reach) then
              begin
                Stand(faces[f], height);
                if abs(height - me.lo[2]) < abs(floorz - me.lo[2]) then
                  floorz := height;
              end;

          if (floorz = MaxSingle) and
            (Max(box.hi[0] - box.lo[0], Max(box.hi[1] - box.lo[1], box.hi[2] - box.lo[2])) <= EDGE_SIZE) then
          begin
            Try_(k, box.lo[k]);
            Try_(k, box.hi[k]);
          end;
          for f := 0 to High(faces) do
            if (faces[f].axis = k) and Overlaps(me, faces[f].box, k, FACE_GAP) then
            begin
              if abs(faces[f].at - floorz) > 0.05 then
                Try_(k, faces[f].at);
            end
            else if (k = 2) and (faces[f].axis = SLOPE) and (Length(items) > 1) and
              HeightAt(faces[f], (me.lo[0] + me.hi[0]) / 2, (me.lo[1] + me.hi[1]) / 2, height) then
              Try_(2, height, True);
        end;
    end;

  for k := 0 to 2 do
    if (k in axes) and (k in snapped) then
      p[k] := p[k] + best[k];
end;

procedure TSnapper.Release;
begin
  snapped := [];
  Tilted  := False;
end;

// Un rectangulo amarillo donde el objeto toca la cara a la que se ha pegado.
procedure TSnapper.Draw;
var
  k, u, v, pass: integer;

  procedure Corner(a, b: single);
  var
    c, q: array[0..2] of single;
    i: integer;
  begin
    c[k] := place[k];
    c[u] := pos[u] + a;
    c[v] := pos[v] + b;
    if Tilted and (k = 2) then
      c[2] := c[2] + slopex * a + slopey * b;
    if framed then
    begin
      q := c;
      for i := 0 to 2 do
        c[i] := start_[i] + q[0] * frame[0][i] + q[1] * frame[1][i] + q[2] * frame[2][i];
    end;
    glVertex3f(c[0], c[1], c[2]);
  end;

begin
  if snapped = [] then
    exit;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_DEPTH_TEST);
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
  glLineWidth(1.5);
  for k := 0 to 2 do
    if k in snapped then
    begin
      u := (k + 1) mod 3;
      v := (k + 2) mod 3;
      for pass := 0 to 1 do
      begin
        if pass = 0 then
        begin
          glColor4f(1, 0.85, 0.1, 0.18);
          glBegin(GL_QUADS);
        end
        else
        begin
          glColor4f(1, 0.85, 0.1, 0.9);
          glBegin(GL_LINE_LOOP);
        end;
        Corner(own.lo[u], own.lo[v]);
        Corner(own.hi[u], own.lo[v]);
        Corner(own.hi[u], own.hi[v]);
        Corner(own.lo[u], own.hi[v]);
        glEnd;
      end;
    end;
  glPopAttrib;
end;

end.
