{ Regla: guias y medidas de lo seleccionado respecto a lo que tiene cerca.

  Lo que se ve:
    - Medidas en blanco hasta lo primero que hay a cada lado, y hasta el suelo, con una
      marca por unidad del juego. En amarillo si quedan iguales las de dos lados opuestos.
    - Lineas amarillas cuando el centro o un borde queda alineado con otro objeto, y grises
      cuando le falta poco. Siguen el giro de ese objeto, no los ejes del mapa: valen
      igual para una valla puesta en diagonal.
    - La separacion que ya hay entre dos objetos vecinos, cuando lo que se mueve la repite.
    - Al girar, el angulo con el objeto mas cercano.

  Todo se calcula con cajas verticales (TPlan): cada objeto es su centro, hacia donde mira en
  el plano del suelo y cuanto ocupa a cada lado. Uno tumbado sirve igual. Los muy grandes
  (terreno, edificios) no dan guias, pero las medidas llegan hasta sus paredes y suelos.
  De los arboles y postes solo cuenta el tronco; ver u_axisspot.

  Uso:
    Ruler.SetMine(objetos);                          // en cada imagen, con lo seleccionado
    Ruler.Align(desplazamiento, ejes, alcance);      // al moverlos: lo que falta hasta la guia
    if Ruler.AlignTurn(eje, lados, alcance, falta) then ...    // al girarlos, en radianes
    Ruler.Leads := [0, 3];                           // si giran cada uno en su sitio: cuales se miran
    Ruler.Draw(ancho, alto, ejes, giro);             // con la escena ya dibujada

  Mode dice cuando se ve; Parts, que partes, y Magnet, si atrae a lo que se mueve o se gira.
  Lo que atrae no depende de lo que se ve: puede quedar solo el iman. Las guias salen solo de los
  objetos que permiten Snapper.Mine y Snapper.Map; las medidas, de todos.

  Los ejes de Align y Draw son los de Gizmo.Frame: los del mapa o los del pivote.

  Tambien vale para algo que aun no es un objeto, como la linea de un camino (u_path):
    Ruler.SetPlan(caja);                             // en lugar de SetMine
    Ruler.AlignAlong(desplazamiento, direcciones, False, alcance);
    Ruler.Spans := ...;                              // otras medidas y guias que dibujar
    Ruler.Draw(ancho, alto, [0, 1], False, eje); }
unit u_ruler;

interface

uses
  u_lang, VectorTypes, u_gizmo, u_snap;

type
  TRulerMode = (rmOff, rmMoving, rmAlways);
  // lo que se ve: medidas a los lados y en vertical, lineas, separaciones repetidas y el
  // angulo al girar; y cuando atrae, si Magnet
  TRulerPart = (rpSides, rpHeight, rpLines, rpSpacing, rpAngle, rpPullMove, rpPullTurn);
  TRulerParts = set of TRulerPart;
  TRulerLeads = array of integer;

const
  RULER_SHOW = [rpSides..rpAngle];
  RULER_PULL = [rpPullMove, rpPullTurn];

type

  TPlan = record
    c: TVec;
    dir: TAxes;                 // los dos lados, en horizontal, y la vertical
    ext: TVec;                  // lo que ocupa desde el centro en cada una
  end;

  TNear = record
    item: TMapItem;
    id: integer;
    plan: TPlan;
    away: double;               // entre las cajas
    guide: boolean;             // si da guias; si no, solo se mide hasta el
    trunk: boolean;             // se mide hasta su caja, no hasta sus hojas
  end;

  // Triangulos de un objeto y donde estaba al medirlos.
  TRulerMesh = record
    key: array[0..7] of single;
    target: TSnapTarget;
  end;

  TGap = record
    found, straight: boolean;   // straight: la pared es paralela
    size: double;
    from, till: TVec;
  end;

  // Una medida de a hasta b o, sin measured, una guia.
  TRulerSpan = record
    a, b: TVec;
    measured: boolean;
  end;

  TVecs = array of TVec;

  TGuideKind = (gkCenter, gkEdge, gkTouch, gkMiddle, gkSpacing);

  TGuide = record
    kind: TGuideKind;
    dir: TVec;                  // hacia donde hay que mover
    delta: double;              // y cuanto falta
    side: double;               // del centro de lo que se mueve a la linea, por dir
    away: double;
    other: integer;             // en around; -1 si no es de un objeto
    a, b: TVec;                 // gkSpacing: los centros de los dos que marcan el paso
  end;

  TRuler = object
  private
    eyes: TSnapper;             // mide los triangulos
    items: array of TMapItem;
    mine: TPlan;
    trunk: boolean;             // es un solo arbol: las medidas, cerca de su base
    ready: boolean;
    loose: boolean;             // mine es de SetPlan, no de items
    print: double;              // resumen de como estaban los objetos al medirlos
    last: TVec;                 // y donde estaba el primero
    around: array of TNear;
    gathered: QWord;
    gathercenter: TVec;
    meshes: array of TRulerMesh;
    guides: array of TGuide;
    gaps: array[0..2, 0..1] of TGap;     // lado de mine; 0 hacia atras, 1 hacia delante
    seen: record                // para saber si ha cambiado desde la ultima imagen
      count, total: integer;
      item: TMapItem;
      print: double;
      last: TVec;
      time: QWord;
    end;
    function IsMine(L, i: integer): boolean;
    function Fingerprint: double;
    procedure Gather;
    function MeshOf(const item: TMapItem): integer;
    function Hit(const from, dir: TVec; least: double; var best: double; out straight: boolean): boolean;
    procedure MeasureGaps(const me: TPlan; up: boolean);
    procedure FindGuides(const me: TPlan; height: boolean; reach: double);
    procedure Add(kind: TGuideKind; const dir: TVec; delta, side: double; other: integer; reach: double);
  public
    Mode: TRulerMode;
    Parts: TRulerParts;
    Magnet: boolean;
    // De los de SetMine, los que se comparan con lo de alrededor al girar cada uno en su sitio.
    // nil: giran juntos y cuenta el primero.
    Leads: TRulerLeads;
    Spans: array of TRulerSpan;              // solo con SetPlan
    procedure SwitchMagnet;                   // lo apaga, o lo vuelve a poner como estaba
    procedure SwitchPart(part: TRulerPart);
    procedure OnlyPart(part: TRulerPart);     // esa sola de RULER_SHOW o RULER_PULL; si ya lo esta, todas
    procedure SetMine(const objects: array of TMapItem);
    procedure SetPlan(const plan: TPlan);
    function Pulls: boolean;                  // si atrae a lo que se mueve
    // hacia donde miran los objetos cercanos, de mas cerca a mas lejos
    function Headings: TVecs;
    procedure Align(var shift: TVec; axes: TSnapAxes; reach: double);
    // lo mismo por una o dos direcciones, perpendiculares; height: si por ellas cambia la altura
    procedure AlignAlong(var shift: TVec; const ways: array of TVec; height: boolean; reach: double);
    // lo que falta para que un objeto con esos lados quede alineado; False si no hay nada cerca
    function AlignTurn(const axis: TVec; const mineaxes: TAxes; reach: double; out angle: double): boolean;
    // si hay que verla: se esta moviendo, o acaba de cambiar de sitio
    function Wanted(dragging: boolean): boolean;
    procedure Draw(vieww, viewh: integer; axes: TSnapAxes; turning: boolean; const axis: TVec);
  end;

function PlanOf(const center: TVec; const half: TAxes): TPlan;

implementation

uses
  Windows, SysUtils, Math, OpenGL12, u_Objects, u_edit, u_gllabel;

const
  RANGE     = 40;       // hasta donde se mide
  GUIDE_FAR    = 20;       // y hasta donde hay guias; en altura, NEAR_BY
  NEAR_BY   = 8;
  BIG       = 60;       // los bordes de algo mayor (terreno) no son utiles
  BIG_MAP   = 25;       // y de lo original del mapa, menos: son calles y manzanas
  MAX_NEAR  = 24;       // cuantos objetos dan guias
  INSIDE    = 0.3;      // lo que puede haberse metido en una pared y aun ser esa
  EXACT     = 0.004;    // alineado
  PARALLEL_ = 0.9998;   // coseno: 1 grado
  LINGER_MS = 2500;     // lo que sigue a la vista tras un cambio con el teclado
  GATHER_MS = 300;

function Vec(x, y, z: double): TVec;
begin
  Result[0] := x;
  Result[1] := y;
  Result[2] := z;
end;

function Plus(const a, b: TVec; s: double): TVec;   // a + b * s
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

function Len(const a: TVec): double;
begin
  Result := sqrt(Dot(a, a));
end;

function Level(const a: TVec): TVec;
begin
  Result := Vec(a[0], a[1], 0);
end;

// Lo que ocupa una caja hacia dir, desde su centro.
function Extent(const p: TPlan; const dir: TVec): double;
begin
  Result := p.ext[0] * abs(Dot(p.dir[0], dir)) + p.ext[1] * abs(Dot(p.dir[1], dir)) + p.ext[2] * abs(Dot(p.dir[2], dir));
end;

function PlanOf(const center: TVec; const half: TAxes): TPlan;
var
  j, k: integer;
  size, flat_, best: double;
begin
  Result.c := center;
  Result.dir[0] := Vec(1, 0, 0);
  // mira hacia su lado mas largo de los que estan casi en horizontal
  best := 0;
  for j := 0 to 2 do
  begin
    size  := Len(half[j]);
    flat_ := Len(Level(half[j]));
    if (size > 0) and (flat_ > 0.7 * size) and (flat_ > best * 1.001) then
    begin
      best := flat_;
      Result.dir[0] := Vec(half[j][0] / flat_, half[j][1] / flat_, 0);
    end;
  end;
  Result.dir[1] := Vec(-Result.dir[0][1], Result.dir[0][0], 0);
  Result.dir[2] := Vec(0, 0, 1);
  for k := 0 to 2 do
  begin
    Result.ext[k] := 0;
    for j := 0 to 2 do
      Result.ext[k] := Result.ext[k] + abs(Dot(half[j], Result.dir[k]));
  end;
end;

function InstOf(const item: TMapItem): TINST;
begin
  Result := city.IPL[item.ipl].InstObjects[item.item];
end;

function PlaceOf(const item: TMapItem): TVec;
begin
  with InstOf(item) do
    Result := Vec(Location[0], Location[1], Location[2]);
end;

procedure TRuler.SwitchMagnet;
begin
  Magnet := not Magnet;
  if Magnet and (Parts * RULER_PULL = []) then
    Parts := Parts + RULER_PULL;
end;

procedure TRuler.SwitchPart(part: TRulerPart);
begin
  if (part in RULER_PULL) and (Magnet = False) then
    Parts := Parts - RULER_PULL;   // apagado: se enciende solo con esta
  if part in Parts then
    Exclude(Parts, part)
  else
    Include(Parts, part);
  if part in RULER_PULL then
    Magnet := Parts * RULER_PULL <> [];
end;

procedure TRuler.OnlyPart(part: TRulerPart);
var
  kind: TRulerParts;
begin
  kind := RULER_SHOW;
  if part in RULER_PULL then
    kind := RULER_PULL;
  if (Parts * kind = [part]) and (Magnet or (part in RULER_SHOW)) then
    Parts := Parts + kind
  else
    Parts := Parts - kind + [part];
  if part in RULER_PULL then
    Magnet := True;
end;

function TRuler.IsMine(L, i: integer): boolean;
var
  n: integer;
begin
  for n := 0 to High(items) do
    if (items[n].item = i) and (items[n].ipl = L) then
      exit(True);
  Result := False;
end;

// Cambia si alguno gira o se mueve respecto al primero; no, si se mueven todos juntos.
function TRuler.Fingerprint: double;
var
  i: integer;
  inst, first: TINST;
begin
  Result := Length(items);
  first  := InstOf(items[0]);
  for i := 0 to High(items) do
  begin
    inst   := InstOf(items[i]);
    Result := Result * 0.9 + items[i].item * 1.37 + inst.id * 3.1 + inst.rux * 0.71 + inst.ruy * 0.37 + inst.ruz * 0.53 +
      Round((inst.Location[0] - first.Location[0]) * 100) * 0.0011 + Round((inst.Location[1] - first.Location[1]) * 100) * 0.0017 +
      Round((inst.Location[2] - first.Location[2]) * 100) * 0.0023 + Ord(inst.LoadedModelIndex >= 0);
  end;
end;

procedure TRuler.SetMine(const objects: array of TMapItem);
var
  i, k: integer;
  center: TVec;
  half: TAxes;
  one, whole: TPlan;
  lo, hi: TVec;
  at, now_: double;
  place: TVec;
begin
  if Length(objects) = 0 then
  begin
    ready := False;
    items := nil;
    exit;
  end;
  if (Length(items) <> Length(objects)) or (CompareMem(@items[0], @objects[0], SizeOf(TMapItem) * Length(items)) = False) then
  begin
    SetLength(items, Length(objects));
    Move(objects[0], items[0], SizeOf(TMapItem) * Length(items));
    ready    := False;
    gathered := 0;
  end;
  place := PlaceOf(items[0]);
  loose := False;
  now_  := Fingerprint;
  if ready and (now_ = print) then
  begin
    mine.c := Plus(mine.c, Plus(place, last, -1), 1);
    last   := place;
    exit;
  end;
  print := now_;
  last  := place;
  ready := False;
  for i := 0 to High(items) do
  begin
    if AxisSpot.BoxOf([items[i]], center, half) = False then
      continue;   // el modelo aun no esta cargado
    one := PlanOf(center, half);
    if ready = False then
      whole := one;   // los demas se miden con el giro del primero
    for k := 0 to 2 do
    begin
      at := Dot(center, whole.dir[k]);
      if (ready = False) or (at - Extent(one, whole.dir[k]) < lo[k]) then
        lo[k] := at - Extent(one, whole.dir[k]);
      if (ready = False) or (at + Extent(one, whole.dir[k]) > hi[k]) then
        hi[k] := at + Extent(one, whole.dir[k]);
    end;
    ready := True;
  end;
  if ready = False then
    exit;
  whole.c := Vec(0, 0, 0);
  for k := 0 to 2 do
  begin
    whole.c      := Plus(whole.c, whole.dir[k], (lo[k] + hi[k]) / 2);
    whole.ext[k] := (hi[k] - lo[k]) / 2;
  end;
  mine  := whole;
  trunk := (Length(items) = 1) and AxisSpot.IsTrunk(InstOf(items[0]).id);
end;

procedure TRuler.SetPlan(const plan: TPlan);
begin
  if (loose = False) or (ready = False) then
    gathered := 0;
  items := nil;
  trunk := False;
  loose := True;
  ready := True;
  mine  := plan;
end;

function TRuler.Pulls: boolean;
begin
  Result := (Mode <> rmOff) and Magnet and (rpPullMove in Parts);
end;

function TRuler.Headings: TVecs;
const
  MOST = 6;
var
  i: integer;
begin
  Result := nil;
  if ready = False then
    exit;
  Gather;
  for i := 0 to High(around) do
    if around[i].guide and (around[i].trunk = False) and (around[i].away <= NEAR_BY) and (Length(Result) < MOST) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := around[i].plan.dir[0];
    end;
end;

{ Lo que hay cerca. Recorre todo el mapa, asi que no se hace en cada imagen. }
procedure TRuler.Gather;
var
  L, i, k, n, count: integer;
  inst: TINST;
  radius, bounds, d, away: double;
  center: TVec;
  half: TAxes;
  one: TNear;
begin
  if (gathered <> 0) and (GetTickCount64 - gathered < GATHER_MS) and (Len(Plus(mine.c, gathercenter, -1)) < 3) then
    exit;
  gathered     := GetTickCount64;
  gathercenter := mine.c;
  count := 0;
  bounds := Len(mine.ext);
  for L := 0 to High(city.IPL) do
    for i := 0 to High(city.IPL[L].InstObjects) do
    begin
      inst := city.IPL[L].InstObjects[i];
      if inst.deleted or inst.unseen or inst.replaced or inst.lodobject or (inst.LoadedModelIndex < 0) then
        continue;
      radius := 300;
      if (inst.id >= 0) and (inst.id <= High(city.idemapping)) and (city.idemapping[inst.id] <> nil) then
      begin
        d := TIDEinforecord(city.idemapping[inst.id]).collbounds.radius;
        if d > 0 then
          radius := EnsureRange(2 * d, 20, 300);
      end;
      radius := radius + bounds + RANGE;
      if (abs(inst.Location[0] - mine.c[0]) > radius) or (abs(inst.Location[1] - mine.c[1]) > radius) or
        (abs(inst.Location[2] - mine.c[2]) > radius) or IsMine(L, i) then
        continue;
      one.item.ipl  := L;
      one.item.item := i;
      one.id        := inst.id;
      if AxisSpot.BoxOf([one.item], center, half) = False then
        continue;
      one.plan  := PlanOf(center, half);
      one.trunk := AxisSpot.IsTrunk(inst.id);
      // separacion aproximada: en cada lado del otro
      away := 0;
      for k := 0 to 2 do
      begin
        d    := abs(Dot(Plus(mine.c, one.plan.c, -1), one.plan.dir[k])) - one.plan.ext[k] - Extent(mine, one.plan.dir[k]);
        away := away + sqr(Max(0, d));
      end;
      one.away := sqrt(away);
      if one.away > RANGE then
        continue;
      one.guide := (one.away <= GUIDE_FAR) and (Max(one.plan.ext[0], Max(one.plan.ext[1], one.plan.ext[2])) * 2 <= IfThen(inst.added, BIG, BIG_MAP)) and
        ((inst.added and Snapper.Mine) or ((inst.added = False) and Snapper.Map));
      // de mas cerca a mas lejos
      if count = Length(around) then
        SetLength(around, 32 + count * 2);
      n := count;
      while (n > 0) and (around[n - 1].away > one.away) do
      begin
        around[n] := around[n - 1];
        Dec(n);
      end;
      around[n] := one;
      Inc(count);
    end;
  SetLength(around, count);
  // solo los primeros dan guias
  n := 0;
  for i := 0 to High(around) do
    if around[i].guide then
    begin
      Inc(n);
      around[i].guide := n <= MAX_NEAR;
    end;
  if Length(meshes) > 300 then
    meshes := nil;
end;

// Sus triangulos, medidos la primera vez o si se ha movido. -1 si no se puede.
function TRuler.MeshOf(const item: TMapItem): integer;
var
  inst: TINST;
  key: array[0..7] of single;
  target: TSnapTarget;
begin
  inst := InstOf(item);
  key[0] := inst.Location[0];
  key[1] := inst.Location[1];
  key[2] := inst.Location[2];
  key[3] := inst.rx;
  key[4] := inst.ry;
  key[5] := inst.rz;
  key[6] := inst.rw;
  key[7] := inst.id;
  Result := 0;
  while (Result < Length(meshes)) and ((meshes[Result].target.item <> item.item) or (meshes[Result].target.ipl <> item.ipl)) do
    Inc(Result);
  if (Result < Length(meshes)) and CompareMem(@meshes[Result].key, @key, SizeOf(key)) then
    exit;
  eyes.WantAll := True;
  if eyes.Triangles(item.ipl, item.item, target) = False then
    exit(-1);
  if Result = Length(meshes) then
    SetLength(meshes, Result + 1);
  Move(key, meshes[Result].key, SizeOf(key));
  meshes[Result].target := target;
end;

{ Lo primero que toca una linea desde from hacia dir a mas de least y a menos de best.
  straight: si da de frente. }
function TRuler.Hit(const from, dir: TVec; least: double; var best: double; out straight: boolean): boolean;
var
  i, f, k, m, side: integer;
  near_, far_, a, d, t1, t2, det, u, v, t, size: double;
  e1, e2, h, q, s, nor: TVec;
begin
  Result   := False;
  straight := False;
  for i := 0 to High(around) do
  begin
    // primero su caja, que descarta casi todos
    near_ := least;
    far_  := best;
    side  := -1;      // por donde se entra; -1, ya se esta dentro
    for k := 0 to 2 do
    begin
      a := Dot(Plus(from, around[i].plan.c, -1), around[i].plan.dir[k]);
      d := Dot(dir, around[i].plan.dir[k]);
      if abs(d) < 1e-9 then
      begin
        if abs(a) > around[i].plan.ext[k] + 0.01 then
          far_ := -MaxDouble;
        continue;
      end;
      t1    := (-around[i].plan.ext[k] - 0.01 - a) / d;
      t2    := (around[i].plan.ext[k] + 0.01 - a) / d;
      if Min(t1, t2) > near_ then
      begin
        near_ := Min(t1, t2);
        side  := k;
      end;
      far_  := Min(far_, Max(t1, t2));
    end;
    if near_ > far_ then
      continue;
    if around[i].trunk then
    begin
      if side >= 0 then
      begin
        d := abs(Dot(dir, around[i].plan.dir[side]));
        t := near_ + 0.01 / d;    // sin el margen
        if t < best - 1e-6 then
        begin
          best     := t;
          straight := d > PARALLEL_;
          Result   := True;
        end;
      end;
      continue;
    end;
    m := MeshOf(around[i].item);
    if m < 0 then
      continue;
    for f := 0 to High(meshes[m].target.faces) do
      with meshes[m].target.faces[f] do
      begin
        for k := 0 to 2 do
        begin
          e1[k] := p[1][k] - p[0][k];
          e2[k] := p[2][k] - p[0][k];
          s[k]  := from[k] - p[0][k];
        end;
        h   := Cross(dir, e2);
        det := Dot(e1, h);
        if abs(det) < 1e-9 then
          continue;
        u := Dot(s, h) / det;
        if (u < -1e-4) or (u > 1.0001) then
          continue;
        q := Cross(s, e1);
        v := Dot(dir, q) / det;
        if (v < -1e-4) or (u + v > 1.0001) then
          continue;
        t := Dot(e2, q) / det;
        if (t < least) or (t >= best) then
          continue;
        best     := t;
        nor      := Cross(e1, e2);
        size     := Len(nor);
        straight := (size > 0) and (abs(Dot(nor, dir)) > PARALLEL_ * size);
        Result   := True;
      end;
  end;
end;

{ Lo que hay libre a cada lado de me. up: tambien hacia arriba. }
procedure TRuler.MeasureGaps(const me: TPlan; up: boolean);
const
  // por donde salen las lineas de cada lado, en partes de lo que mide
  ABOVE = 1;      // de la base, en un arbol
  SPOTS: array[0..4, 0..1] of double = ((0, 0), (-0.8, -0.8), (0.8, -0.8), (-0.8, 0.8), (0.8, 0.8));
var
  a, way, i, j, k, u, v: integer;
  dir, from, start: TVec;
  best, d, over, low, high_: double;
  straight, touch: boolean;

  // De una linea que sale a un lado, a que altura: partes de lo que mide me. En un arbol,
  // cerca de la base y no a media copa, que suele quedar fuera de la vista.
  function Rise(i: integer): double;
  begin
    if trunk = False then
      Result := SPOTS[i, IfThen(u = 2, 0, 1)]
    else
      case i of
        0:    Result := -1 + Min(1, ABOVE / me.ext[2]);
        1, 2: Result := -1 + Min(1, 0.3 / me.ext[2]);
      else
        Result := 0;
      end;
  end;

begin
  for a := 0 to 2 do
    for way := 0 to 1 do
    begin
      gaps[a, way].found    := False;
      gaps[a, way].straight := False;
      if (a = 2) and (way = 1) and (up = False) then
        continue;
      dir  := Plus(Vec(0, 0, 0), me.dir[a], 2 * way - 1);
      best := me.ext[a] + RANGE;
      u    := (a + 1) mod 3;
      v    := (a + 2) mod 3;
      with gaps[a, way] do
      begin
        for i := 0 to High(SPOTS) do
        begin
          if a = 2 then
            start := Plus(Plus(me.c, me.dir[u], SPOTS[i, 0] * me.ext[u]), me.dir[v], SPOTS[i, 1] * me.ext[v])
          else
          begin
            k     := 1 - a;    // el otro lado
            start := Plus(Plus(me.c, me.dir[k], SPOTS[i, IfThen(u = 2, 1, 0)] * me.ext[k]), me.dir[2], Rise(i) * me.ext[2]);
          end;
          if Hit(start, dir, Max(0, me.ext[a] - INSIDE), best, touch) then
          begin
            found    := True;
            straight := touch;
            from     := start;
          end;
        end;
        // y la caja de los que estan en paralelo: una linea pasa entre los barrotes
        if a < 2 then
          for i := 0 to High(around) do
          begin
            if around[i].guide = False then
              continue;
            if Max(abs(Dot(around[i].plan.dir[0], dir)), abs(Dot(around[i].plan.dir[1], dir))) < PARALLEL_ then
              continue;
            touch := True;
            start := Plus(around[i].plan.c, me.c, -1);
            for j := 0 to 2 do
              if j <> a then
              begin
                over  := me.ext[j] + Extent(around[i].plan, me.dir[j]) - abs(Dot(start, me.dir[j]));
                touch := touch and (over > 0.02);
              end;
            d := Dot(start, dir) - Extent(around[i].plan, dir);
            if (touch = False) or (d < me.ext[a] - INSIDE) or (d >= best) then
              continue;
            best     := d;
            found    := True;
            straight := True;
            // a la altura y por el medio de lo que comparten
            from := me.c;
            for j := 0 to 2 do
              if j <> a then
              begin
                over  := Dot(start, me.dir[j]);
                low   := Max(-me.ext[j], over - Extent(around[i].plan, me.dir[j]));
                high_ := Min(me.ext[j], over + Extent(around[i].plan, me.dir[j]));
                over  := (low + high_) / 2;
                if (j = 2) and trunk then
                  over := Min(over, low + ABOVE);
                from := Plus(from, me.dir[j], over);
              end;
          end;
        if found = False then
          continue;
        size := best - me.ext[a];
        till := Plus(from, dir, best);
        from := Plus(from, dir, me.ext[a]);
      end;
    end;
end;

procedure TRuler.Add(kind: TGuideKind; const dir: TVec; delta, side: double; other: integer; reach: double);
var
  n: integer;
begin
  if abs(delta) > reach then
    exit;
  n := Length(guides);
  SetLength(guides, n + 1);
  guides[n].kind  := kind;
  guides[n].dir   := dir;
  guides[n].delta := delta;
  guides[n].side  := side;
  guides[n].other := other;
  guides[n].away  := 0;
  if other >= 0 then
    guides[n].away := around[other].away;
end;

{ Todo con lo que me puede quedar alineado moviendose menos de reach. Con height, tambien en
  altura. }
procedure TRuler.FindGuides(const me: TPlan; height: boolean; reach: double);
var
  i, j, k, a: integer;
  rel, step, dir: TVec;
  s, mine_, his, over, size, d, along: double;
  parallel, between: boolean;
begin
  guides := nil;
  for i := 0 to High(around) do
  begin
    if around[i].guide = False then
      continue;
    rel      := Plus(me.c, around[i].plan.c, -1);
    // un punto no tiene lados: le valen todos los bordes
    parallel := (me.ext[0] + me.ext[1] < 1e-6) or (Max(abs(Dot(around[i].plan.dir[0], me.dir[0])), abs(Dot(around[i].plan.dir[1], me.dir[0]))) > PARALLEL_);
    for a := 0 to 1 + Ord(height) do
    begin
      if (a = 2) and (around[i].away > NEAR_BY) then
        break;
      dir   := around[i].plan.dir[a];
      s     := Dot(rel, dir);
      mine_ := Extent(me, dir);
      his   := around[i].plan.ext[a];
      if a < 2 then
        Add(gkCenter, dir, -s, 0, i, reach);
      if (a < 2) and (parallel = False) then
        continue;   // girado de otra manera, sus bordes no dicen nada
      if abs(mine_ - his) > 0.01 then
      begin
        Add(gkEdge, dir, mine_ - his - s, -mine_, i, reach);
        Add(gkEdge, dir, his - mine_ - s, mine_, i, reach);
      end
      else if a = 2 then
        Add(gkEdge, dir, -s, -mine_, i, reach);   // las dos bases a la vez que las dos tapas
      // pegado a el, solo si se tocarian
      over := MaxDouble;
      for k := 0 to 2 do
        if k <> a then
          over := Min(over, around[i].plan.ext[k] + Extent(me, around[i].plan.dir[k]) - abs(Dot(rel, around[i].plan.dir[k])));
      if over > -0.5 then
      begin
        Add(gkTouch, dir, his + mine_ - s, -mine_, i, reach);
        Add(gkTouch, dir, -his - mine_ - s, mine_, i, reach);
      end;
    end;

    // el paso que lleva: de un vecino igual a el, y otra vez lo mismo
    for j := 0 to High(around) do
    begin
      if (j = i) or (around[j].guide = False) or (around[j].id <> around[i].id) then
        continue;
      step := Plus(around[i].plan.c, around[j].plan.c, -1);
      step[2] := 0;
      size := Len(step);
      if (size < 0.2) or (size > RANGE) then
        continue;
      dir   := Plus(Vec(0, 0, 0), step, 1 / size);
      along := Dot(rel, dir);
      if (abs(along - size) > reach) or (Len(Plus(Vec(rel[0], rel[1], 0), dir, -along)) > 0.5) then
        continue;
      between := False;   // que no haya otro igual entre los dos
      for k := 0 to High(around) do
        if (k <> i) and (k <> j) and around[k].guide and (around[k].id = around[i].id) then
        begin
          rel := Plus(around[k].plan.c, around[j].plan.c, -1);
          rel[2] := 0;
          d   := Dot(rel, dir);
          between := between or ((d > 0.05) and (d < size - 0.05) and (Len(Plus(rel, dir, -d)) < 0.5));
        end;
      rel := Plus(me.c, around[i].plan.c, -1);
      if between then
        continue;
      Add(gkSpacing, dir, size - along, 0, i, reach);
      if (Length(guides) > 0) and (guides[High(guides)].kind = gkSpacing) then
      begin
        guides[High(guides)].a := around[j].plan.c;
        guides[High(guides)].b := around[i].plan.c;
      end;
    end;
  end;

  for a := 0 to 2 do
  begin
    if (a = 2) and (height = False) then
      continue;
    if (a < 2) and gaps[a, 0].found and gaps[a, 1].found then
      Add(gkMiddle, me.dir[a], (gaps[a, 1].size - gaps[a, 0].size) / 2, 0, -1, reach);
    for k := 0 to 1 do   // paredes y suelos
      if gaps[a, k].found and (gaps[a, k].straight or ((a = 2) and (k = 0))) then
        Add(gkTouch, me.dir[a], (2 * k - 1) * gaps[a, k].size, (2 * k - 1) * me.ext[a], -1, reach);
  end;
end;

// Si por esos ejes tambien cambia la altura.
function Climbs(axes: TSnapAxes): boolean;
var
  k: integer;
begin
  Result := False;
  for k := 0 to 2 do
    if (k in axes) and (abs(Gizmo.Frame[k][2]) > 0.35) then
      Result := True;
end;

{ shift: lo que se ha movido en esta imagen desde donde estan ahora; sale corregido, sin tocar
  los ejes que no se estan moviendo. }
procedure TRuler.Align(var shift: TVec; axes: TSnapAxes; reach: double);
var
  ways: TVecs;
  k: integer;
begin
  ways := nil;
  for k := 0 to 2 do
    if (k in axes) and (Length(ways) < 2) then
    begin
      SetLength(ways, Length(ways) + 1);
      ways[High(ways)] := Gizmo.Frame[k];
    end;
  AlignAlong(shift, ways, Climbs(axes), reach);
end;

procedure TRuler.AlignAlong(var shift: TVec; const ways: array of TVec; height: boolean; reach: double);
var
  me: TPlan;
  free: array[0..1] of TVec;
  count, i, k, best: integer;
  score, bestscore, part, size, left, t: double;
  push, turn: TVec;
  added: TVec;
begin
  if (ready = False) or (Magnet = False) or ((rpPullMove in Parts) = False) then
    exit;
  me   := mine;
  me.c := Plus(me.c, shift, 1);
  Gather;
  count := Min(2, Length(ways));
  for k := 0 to count - 1 do
    free[k] := ways[k];
  MeasureGaps(me, height);
  FindGuides(me, height, reach * 1.5);
  added := Vec(0, 0, 0);
  // primero la mas cercana; despues, en un plano, otra que no la estropee
  while count > 0 do
  begin
    best      := -1;
    bestscore := MaxDouble;
    for i := 0 to High(guides) do
    begin
      push := Vec(0, 0, 0);
      for k := 0 to count - 1 do
        push := Plus(push, free[k], Dot(guides[i].dir, free[k]));
      size := Dot(push, push);
      if size < 0.12 then
        continue;   // moviendo por ahi casi no se acercaria
      left  := guides[i].delta - Dot(added, guides[i].dir);
      part  := abs(left) / sqrt(size);
      score := part + reach * 0.3 * guides[i].away / RANGE;
      if guides[i].kind = gkMiddle then
        score := score + reach * 0.1;
      if (part <= reach) and (score < bestscore) then
      begin
        best      := i;
        bestscore := score;
      end;
    end;
    if best < 0 then
      break;
    push := Vec(0, 0, 0);
    for k := 0 to count - 1 do
      push := Plus(push, free[k], Dot(guides[best].dir, free[k]));
    size  := Dot(push, push);
    t     := (guides[best].delta - Dot(added, guides[best].dir)) / size;
    added := Plus(added, push, t);
    if count = 2 then
    begin  // queda libre lo perpendicular
      part    := Dot(push, free[0]) / sqrt(size);
      left    := Dot(push, free[1]) / sqrt(size);
      turn    := Plus(Plus(Vec(0, 0, 0), free[0], -left), free[1], part);
      free[0] := turn;
    end;
    Dec(count);
  end;
  shift := Plus(shift, added, 1);
end;

// Lo que va de from a till girando sobre axis, sin contar los cuartos de vuelta: de -45 a 45
// grados, en radianes. False si no estan en ese plano.
function Apart(const axis, from, till: TVec; out angle: double): boolean;
var
  a, b: TVec;
begin
  Result := (abs(Dot(axis, from)) < 0.05 * Len(from)) and (abs(Dot(axis, till)) < 0.05 * Len(till));
  if Result = False then
    exit;
  a     := Cross(axis, from);
  b     := till;
  angle := ArcTan2(Dot(b, a), Dot(b, from));
  angle := angle - Round(angle / (Pi / 2)) * Pi / 2;
end;

// El menor de los desvios entre los lados de los dos.
function Turned(const axis: TVec; const mine, his: TAxes; out angle: double; out side, other: integer): boolean;
var
  i, j: integer;
  d: double;
begin
  Result := False;
  for i := 0 to 2 do
    for j := 0 to 2 do
      if Apart(axis, mine[i], his[j], d) and ((Result = False) or (abs(d) < abs(angle) - 1e-6)) then
      begin
        Result := True;
        angle  := d;
        side   := i;
        other  := j;
      end;
end;

{ Lo que hay que girar sobre axis para quedar como algun objeto cercano, o recto en el mapa o
  con el pivote.
  mineaxes: los lados de lo que se gira, ya como estaria. 0 si no hay nada a menos de reach. }
function TRuler.AlignTurn(const axis: TVec; const mineaxes: TAxes; reach: double; out angle: double): boolean;
var
  i, a, b: integer;
  d: double;
begin
  Result := False;
  angle  := reach;
  if (ready = False) or (Magnet = False) or ((rpPullTurn in Parts) = False) then
    exit;
  Gather;
  for i := -1 to High(around) do
  begin
    if i < 0 then
    begin
      if Turned(axis, mineaxes, Gizmo.Frame, d, a, b) = False then
        continue;
    end
    else if (around[i].guide = False) or (Turned(axis, mineaxes, InstAxes(InstOf(around[i].item)), d, a, b) = False) then
      continue;
    if abs(d) < abs(angle) then
    begin
      angle  := d;
      Result := True;
    end;
  end;
end;

function TRuler.Wanted(dragging: boolean): boolean;
var
  total: integer;
  now_: QWord;
begin
  Result := False;
  if ready = False then
    exit;
  now_  := GetTickCount64;
  total := Length(city.IPL[High(city.IPL)].InstObjects);
  with seen do
  begin
    if (count <> Length(items)) or (item.ipl <> items[0].ipl) or (item.item <> items[0].item) then
    begin
      if (total > seen.total) and (seen.total > 0) then
        time := now_        // recien creado
      else
        time := 0;          // solo se ha elegido otro
    end
    else if dragging or (print <> Self.print) or (Len(Plus(last, Self.last, -1)) > 1e-4) then
      time := now_;
    count      := Length(items);
    item       := items[0];
    print      := Self.print;
    last       := Self.last;
    seen.total := total;
    case Mode of
      rmMoving: Result := dragging or ((time <> 0) and (now_ - time < LINGER_MS));
      rmAlways: Result := True;
    end;
  end;
end;

{ ---- Dibujo ---- }

type
  TInk = array[0..3] of single;

const
  WHITE:  TInk = (1, 1, 1, 0.85);
  YELLOW: TInk = (1, 0.85, 0.1, 0.95);
  GRAY:   TInk = (1, 1, 1, 0.35);
  BLUE:   TInk = (0.35, 0.75, 1, 0.9);

var
  modl, proj: TMatrix4d;
  view: TVector4i;
  labels: integer;       // las que van en esta imagen
  vw, vh: integer;

procedure Line(const a, b: TVec; const ink: TInk; width: single; dashed: boolean = False);
begin
  glLineWidth(width);
  if dashed then
  begin
    glLineStipple(3, $5555);
    glEnable(GL_LINE_STIPPLE);
  end;
  glColor4fv(@ink);
  glBegin(GL_LINES);
  glVertex3dv(@a);
  glVertex3dv(@b);
  glEnd;
  if dashed then
    glDisable(GL_LINE_STIPPLE);
end;

// En pixeles, desde arriba a la izquierda. False si queda detras de la camara.
function OnScreen(const p: TVec; out x, y: double): boolean;
var
  z: double;
begin
  Result := (gluProject(p[0], p[1], p[2], modl, proj, view, @x, @y, @z) <> 0) and (z > 0) and (z < 1);
  y := view[3] - y;
end;

procedure Note(const p: TVec; const text: string; const ink: TInk);
var
  x, y: double;
begin
  if (labels >= MAX_RULES) or (OnScreen(p, x, y) = False) or (x < 0) or (y < 0) or (x > vw) or (y > vh) then
    exit;
  DrawRule(labels, Round(x), Round(y), vw, vh, text, ink[0], ink[1], ink[2]);
  Inc(labels);
end;

function Number(d: double): string;
begin
  DecimalSeparator := '.';
  Result := Format('%.2f', [abs(d)]);
end;

{ Una medida: linea con topes, una marca por unidad (o cada 5, 10... si no caben) y su valor. }
procedure Measure(const a, b: TVec; const ink: TInk; const prefix: string = '');
var
  dir, side, p, look: TVec;
  size, step, tick, t, pixels, x1, y1, x2, y2: double;
  n: integer;
begin
  size := Len(Plus(b, a, -1));
  if size < 0.01 then
    exit;
  dir := Plus(Vec(0, 0, 0), Plus(b, a, -1), 1 / size);
  // las marcas, de cara a la camara
  look := Plus(Vec(Camera.Position[0], Camera.Position[1], Camera.Position[2]), a, -1);
  side := Cross(dir, look);
  if Len(side) < 1e-6 then
    exit;
  side := Plus(Vec(0, 0, 0), side, 1 / Len(side));
  Line(a, b, ink, 2);
  tick := Len(look) * 0.008;
  if OnScreen(a, x1, y1) and OnScreen(b, x2, y2) then
    pixels := sqrt(sqr(x2 - x1) + sqr(y2 - y1)) / size
  else
    pixels := 20;
  step := 1;
  if pixels * step < 7 then
    step := 5;
  if pixels * step < 7 then
    step := 10;
  Line(Plus(a, side, -2 * tick), Plus(a, side, 2 * tick), ink, 2);
  Line(Plus(b, side, -2 * tick), Plus(b, side, 2 * tick), ink, 2);
  if pixels * step >= 7 then
    for n := 1 to Trunc((size - 0.001) / step) do
    begin
      t := n * step;
      p := Plus(a, dir, t);
      Line(p, Plus(p, side, tick * (1 + Ord(Round(t) mod 5 = 0))), ink, 1);
    end;
  Note(Plus(a, dir, size / 2), prefix + Number(size), ink);
end;

procedure TRuler.Draw(vieww, viewh: integer; axes: TSnapAxes; turning: boolean; const axis: TVec);
const
  MAX_MET  = 5;
  MAX_HINT = 2;
type
  TShown = record
    dir: TVec;
    at, lo, hi: double;
    met: boolean;
  end;
var
  shown: array of TShown;
  met, hinted, i, k, g, n: integer;
  used: array of boolean;
  best: integer;
  w, base, p: TVec;
  at, lo, hi, his: double;
  equal, up: boolean;
  longest: double;

  // Una recta por la base de lo que se mueve, de lado a lado de los dos objetos y algo mas.
  procedure AddLine(const g: TGuide; ismet: boolean);
  var
    j: integer;
  begin
    w  := Cross(mine.dir[2], g.dir);
    at := Dot(mine.c, g.dir) + g.side + g.delta;
    lo := Dot(mine.c, w) - Extent(mine, w);
    hi := Dot(mine.c, w) + Extent(mine, w);
    if g.other >= 0 then
    begin
      his := Extent(around[g.other].plan, w);
      lo  := Min(lo, Dot(around[g.other].plan.c, w) - his);
      hi  := Max(hi, Dot(around[g.other].plan.c, w) + his);
    end;
    lo := lo - 1.5;
    hi := hi + 1.5;
    for j := 0 to High(shown) do
      if (abs(Dot(shown[j].dir, g.dir)) > 0.99999) and (abs(shown[j].at * Sign(Dot(shown[j].dir, g.dir)) - at) < 0.02) then
      begin  // la misma recta, por otro objeto
        if Dot(shown[j].dir, g.dir) < 0 then
        begin
          his := lo;
          lo  := -hi;
          hi  := -his;
        end;
        if shown[j].met = ismet then
        begin
          shown[j].lo := Min(shown[j].lo, lo);
          shown[j].hi := Max(shown[j].hi, hi);
        end;
        exit;
      end;
    if ismet then
    begin
      if met >= MAX_MET then
        exit;
      Inc(met);
    end
    else
    begin
      if hinted >= MAX_HINT then
        exit;
      Inc(hinted);
    end;
    SetLength(shown, Length(shown) + 1);
    shown[High(shown)].dir := g.dir;
    shown[High(shown)].at  := at;
    shown[High(shown)].lo  := lo;
    shown[High(shown)].hi  := hi;
    shown[High(shown)].met := ismet;
  end;

  // A la altura en que coinciden: de un objeto al otro y el borde del que se mueve.
  procedure DrawLevel(const g: TGuide);
  var
    j: integer;
    z: double;
    c: array[0..3] of TVec;
  begin
    z := mine.c[2] + g.side;
    for j := 0 to 3 do
    begin
      c[j] := Plus(Plus(mine.c, mine.dir[0], mine.ext[0] * IfThen(j in [1, 2], 1, -1)), mine.dir[1], mine.ext[1] * IfThen(j > 1, 1, -1));
      c[j][2] := z;
    end;
    for j := 0 to 3 do
      Line(c[j], c[(j + 1) mod 4], YELLOW, 1.5);
    if g.other >= 0 then
      Line(Vec(mine.c[0], mine.c[1], z), Vec(around[g.other].plan.c[0], around[g.other].plan.c[1], z), YELLOW, 1.5);
  end;

  { El angulo con el objeto mas cercano o, si ya esta alineado con alguno, con ese. Con Leads,
    se ve en el que este alineado o, si no, en el que tenga algo mas cerca. }
  procedure DrawTurn;
  var
    j, m, n, lead, pick, a, b, pa, pb: integer;
    d, angle, reach, t, apart_, nearest: double;
    me: TPlan;
    center: TVec;
    half: TAxes;
    axes_, hisaxes: TAxes;
    c, x, y, q, last_: TVec;
    ok: boolean;
    text: string;
  begin
    pick    := -2;
    angle   := 0;
    pa      := 0;
    pb      := 0;
    lead    := 0;
    nearest := 0;
    for m := 0 to Max(0, High(Leads)) do
    begin
      n := 0;
      if Leads <> nil then
        n := Leads[m];
      if n > High(items) then
        continue;
      axes_ := InstAxes(InstOf(items[n]));
      for j := 0 to High(around) do
        if around[j].guide and Turned(axis, axes_, InstAxes(InstOf(around[j].item)), d, a, b) then
        begin
          apart_ := j;     // ya van de mas cerca a mas lejos
          if Leads <> nil then
            apart_ := Len(Plus(around[j].plan.c, PlaceOf(items[n]), -1));
          ok := abs(d) < 0.0003;
          if (pick = -2) or (ok and (abs(angle) >= 0.0003)) or ((ok = (abs(angle) < 0.0003)) and (apart_ < nearest)) then
          begin
            pick    := j;
            angle   := d;
            pa      := a;
            pb      := b;
            lead    := n;
            nearest := apart_;
          end;
        end;
    end;
    axes_ := InstAxes(InstOf(items[lead]));
    me    := mine;
    if (Leads <> nil) and AxisSpot.BoxOf([items[lead]], center, half) then
      me := PlanOf(center, half);
    if pick = -2 then
    begin
      if Turned(axis, axes_, Gizmo.Frame, angle, pa, pb) = False then
        exit;
      hisaxes := Gizmo.Frame;
    end
    else
      hisaxes := InstAxes(InstOf(around[pick].item));
    ok := abs(angle) < 0.0003;
    // x: hacia donde mira; y: lo mismo, girado un cuarto
    x := axes_[pa];
    y := Cross(axis, x);
    reach := Max(1.5, 1.6 * Max(me.ext[0], Max(me.ext[1], me.ext[2])));
    c := me.c;
    Line(Plus(c, x, -reach), Plus(c, x, reach), WHITE, 2);
    q := Plus(Plus(Vec(0, 0, 0), x, cos(angle)), y, sin(angle));
    if ok then
      Line(Plus(c, q, -1.6 * reach), Plus(c, q, 1.6 * reach), YELLOW, 2)
    else
    begin
      Line(Plus(c, q, -1.3 * reach), Plus(c, q, 1.3 * reach), GRAY, 1.5, True);
      last_ := Plus(c, x, reach);
      for j := 1 to 16 do
      begin
        t := angle * j / 16;
        q := Plus(Plus(c, x, reach * cos(t)), y, reach * sin(t));
        Line(last_, q, BLUE, 2.5);
        last_ := q;
      end;
    end;
    text := Tr('the map');
    if Gizmo.Framed then
      text := Tr('the axes');
    if pick >= 0 then
    begin
      // la direccion del otro, sobre el
      q := Plus(Vec(0, 0, 0), hisaxes[pb], 1.2 * Max(1, Extent(around[pick].plan, hisaxes[pb])));
      if ok then
        Line(Plus(around[pick].plan.c, q, -1), Plus(around[pick].plan.c, q, 1), YELLOW, 2)
      else
        Line(Plus(around[pick].plan.c, q, -1), Plus(around[pick].plan.c, q, 1), GRAY, 1.5, True);
      text := '';
      if (around[pick].id >= 0) and (around[pick].id <= High(mainidelist)) and (mainidelist[around[pick].id] <> nil) then
        text := string(mainidelist[around[pick].id].ModelName);
      if text = '' then
        text := IntToStr(around[pick].id);
    end;
    q := Plus(Plus(c, x, 1.15 * reach * cos(angle / 2)), y, 1.15 * reach * sin(angle / 2));
    if ok then
      Note(q, Tr('Aligned with ') + text, YELLOW)
    else
      Note(q, Format('%.1f', [abs(RadToDeg(angle))]) + #$C2#$B0 + Tr(' to ') + text, BLUE);
  end;

begin
  if (ready = False) or (Parts * RULER_SHOW = []) or (turning and ((rpAngle in Parts) = False)) then
    exit;
  Gather;
  up := (loose = False) and Climbs(axes);
  MeasureGaps(mine, up);
  vw := vieww;
  vh := viewh;
  labels := 0;
  if (loose = False) and ((axes <> []) or turning) then
  begin
    Gizmo.CaptionAt(i, k);   // ahi va el valor de los ejes
    StartRules(i - 110, k, 220, 24);
  end
  else
    StartRules(0, 0, 0, 0);
  glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
  glGetDoublev(GL_PROJECTION_MATRIX, @proj);
  glGetIntegerv(GL_VIEWPORT, @view);
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_DEPTH_TEST);
  glDepthMask(False);
  glDisable(GL_LIGHTING);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_CULL_FACE);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_FOG);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glEnable(GL_LINE_SMOOTH);

  if turning then
    DrawTurn
  else
  begin
    if loose then
      for i := 0 to High(Spans) do
        if Spans[i].measured then
          Measure(Spans[i].a, Spans[i].b, WHITE)
        else
          Line(Spans[i].a, Spans[i].b, YELLOW, 1.5, True);
    FindGuides(mine, up, IfThen(axes = [], EXACT, 0.6));
    shown  := nil;
    met    := 0;
    hinted := 0;
    // de la mas ajustada a la que menos
    SetLength(used, Length(guides));
    for i := 0 to High(guides) do
    begin
      best := -1;
      for g := 0 to High(guides) do
        if (used[g] = False) and ((best < 0) or (Max(EXACT, abs(guides[g].delta)) + guides[g].away * 1e-5 <
          Max(EXACT, abs(guides[best].delta)) + guides[best].away * 1e-5)) then
          best := g;
      used[best] := True;
      with guides[best] do
      begin
        n := Ord(loose and (axes <> []));
        for k := 0 to 2 do
          if (loose = False) and (k in axes) and (abs(Dot(dir, Gizmo.Frame[k])) > 0.35) then
            n := 1;
        if (abs(delta) > EXACT) and ((n = 0) or (hinted >= MAX_HINT)) then
          continue;
        if kind = gkMiddle then
          continue;   // se ve en las medidas
        if (kind = gkTouch) and (other < 0) then
          continue;   // y pegado a una pared, a la vista esta
        if ((kind = gkSpacing) and ((rpSpacing in Parts) = False)) or ((kind <> gkSpacing) and ((rpLines in Parts) = False)) then
          continue;
        if kind = gkSpacing then
        begin
          if abs(delta) > EXACT then
            continue;
          p    := b;
          base := a;
          p[2]    := mine.c[2];
          base[2] := mine.c[2];
          Measure(base, p, YELLOW, '= ');
          Measure(p, Plus(p, Plus(p, base, -1), 1), YELLOW, '= ');
        end
        else if abs(dir[2]) > 0.5 then
        begin
          if (abs(delta) <= EXACT) and (met < MAX_MET) then
          begin
            Inc(met);
            DrawLevel(guides[best]);
          end;
        end
        else
          AddLine(guides[best], abs(delta) <= EXACT);
      end;
    end;
    for i := 0 to High(shown) do
      with shown[i] do
      begin
        w    := Cross(mine.dir[2], dir);
        base := Plus(Vec(0, 0, mine.c[2] - mine.ext[2]), dir, at);
        if met then
          Line(Plus(base, w, lo), Plus(base, w, hi), YELLOW, 2)
        else
          Line(Plus(base, w, lo), Plus(base, w, hi), GRAY, 1.5, True);
      end;
    // las muy largas, para algo pequeno, solo estorban
    longest := EnsureRange(6 * Max(mine.ext[0], Max(mine.ext[1], mine.ext[2])), 8, RANGE);
    for k := 0 to 2 do
    begin
      if ((k < 2) and ((rpSides in Parts) = False)) or ((k = 2) and ((rpHeight in Parts) = False)) then
        continue;
      equal := (k < 2) and gaps[k, 0].found and gaps[k, 1].found and (gaps[k, 0].size > 0.01) and
        (abs(gaps[k, 0].size - gaps[k, 1].size) <= 2 * EXACT);
      for i := 0 to 1 do
        if gaps[k, i].found and (gaps[k, i].size >= 0.01) and (gaps[k, i].size <= longest) then
          if equal then
            Measure(gaps[k, i].from, gaps[k, i].till, YELLOW, '= ')
          else
            Measure(gaps[k, i].from, gaps[k, i].till, WHITE);
    end;
  end;
  glPopAttrib;
end;

end.
