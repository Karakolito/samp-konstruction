{ Hitbox de los objetos: su modelo de colision, lo que frena al jugador, dibujado
  encima de ellos.

    opt_hitbox               de cuales se ve; se elige en Editor Options
    HitboxSeen(ipl, item)    al dibujar cada objeto de la escena
    DrawHitboxes(...)        despues de ellos, con las matrices de la escena puestas
    CollisionBox(id, lo, hi) lo que ocupa la de un modelo, sin girar; la usa u_axisspot

  Lee cada colision de su archivo .col la primera vez que hace falta, aunque el mapa se
  haya cargado sin "Load collision models"; los vehiculos la llevan en su .dff. }
unit u_hitbox;

{$mode delphi}

interface

uses
  u_lang, VectorTypes;

type
  THitboxMode = (hbOff, hbSelected, hbHover, hbAlways);   // hbHover: y el seleccionado

var
  opt_hitbox: THitboxMode = hbOff;

procedure HitboxSeen(ipl, item: integer);
// hoveripl, hoveritem: el objeto bajo el raton; hoveripl = -1 si no hay.
procedure DrawHitboxes(hoveripl, hoveritem, vieww, viewh: integer);
// Lee el archivo cada vez. False si no tiene; los vehiculos tampoco: la llevan en el modelo.
function CollisionBox(id: integer; out lo, hi: TVector3f): boolean;

implementation

uses
  Windows, Classes, SysUtils, Math, OpenGL12, RenderWareDFF, ColObject, u_Objects,
  u_edit, u_objfinder, u_gllabel, u_rawpos, u_prefabs;

const
  MAX_DISTANCE = 60;      // con hbAlways, de la camara a la hitbox
  LOAD_MS      = 4;       // con hbAlways, lo que se dedica a leerlas en cada imagen
  FLAT_        = 0.998;   // coseno entre dos caras que se dan por una sola
  NEARER       = 0.998;   // se acercan un poco a la camara: suelen coincidir con el modelo
  ROUND_STEPS  = 24;

  GREEN: array[0..2] of single = (0.25, 1, 0.45);
  BLUE:  array[0..2] of single = (0.35, 0.75, 1);

type
  THitbox = class
    faces, edges: GLuint;   // listas de OpenGL; 0 si no tiene colision
    center: TVector3f;
    radius: single;
  end;

  TEdge = record
    a, b, face: integer;
  end;
  PEdge = ^TEdge;

var
  hitboxes: array of THitbox;           // por ID
  seen: array of record ipl, item: integer; end;
  seencount: integer = 0;
  collection: TMemoryStream = nil;      // el ultimo .col leido; cada uno trae muchas
  collectionimg, collectionfile: integer;

{ ---- Lectura ---- }

// Deja en col la colision de un modelo. False si no tiene.
function ReadCollision(id: integer; col: TColObject): boolean;
var
  info: TIDEinforecord;
  i: integer;
begin
  Result := False;
  if (InRange(id, 0, High(city.idemapping)) = False) or (city.idemapping[id] = nil) then
    exit;
  info := city.idemapping[id] as TIDEinforecord;
  if (info.gotcollbounds = False) and (mainidelist[id] <> nil) then
  begin
    // las colisiones van por nombre, y al leerlas solo se apuntan en uno de los ID
    i := city.idetable.IndexOfName(LowerCase(mainidelist[id].ModelName), True);
    if i <> -1 then
      info := city.idetable.Items[i].ObjectRef as TIDEinforecord;
  end;
  if info.gotcollbounds = False then
    exit;

  if (collection = nil) or (collectionimg <> info.imgindex) or (collectionfile <> info.collectionfileindex) then
  begin
    FreeAndNil(collection);
    collection     := ReadImgFile(info.imgindex, info.collectionfileindex);
    collectionimg  := info.imgindex;
    collectionfile := info.collectionfileindex;
  end;
  collection.Position := info.colloffset;
  Result := col.LoadFromStream(collection);
end;

function CollisionBox(id: integer; out lo, hi: TVector3f): boolean;
var
  col: TColObject;
  i, k: integer;
  any: boolean;

  procedure Grow(const p: TVector3f; r: single);
  var
    k: integer;
  begin
    for k := 0 to 2 do
    begin
      if (any = False) or (p[k] - r < lo[k]) then
        lo[k] := p[k] - r;
      if (any = False) or (p[k] + r > hi[k]) then
        hi[k] := p[k] + r;
    end;
    any := True;
  end;

begin
  any := False;
  for k := 0 to 2 do
  begin
    lo[k] := 0;
    hi[k] := 0;
  end;
  col := TColObject.Create(nil);
  try
    try
      if ReadCollision(id, col) then
      begin
        for i := 0 to High(col.Face[0]) do
          with col.Face[0][i] do
          begin
            Grow(col.Vertex[0][a].v, 0);
            Grow(col.Vertex[0][b].v, 0);
            Grow(col.Vertex[0][c].v, 0);
          end;
        for i := 0 to High(col.Box) do
        begin
          Grow(col.Box[i].min, 0);
          Grow(col.Box[i].max, 0);
        end;
        for i := 0 to High(col.Sphere) do
          Grow(col.Sphere[i].pos, col.Sphere[i].r);
      end;
    except
      any := False;    // esta mal: como si no tuviera
    end;
  finally
    col.Free;
  end;
  Result := any;
end;

function ByEnds(a, b: pointer): integer;
begin
  Result := PEdge(a).a - PEdge(b).a;
  if Result = 0 then
    Result := PEdge(a).b - PEdge(b).b;
end;

function SameWay(const a, b: TVector3f): boolean;
begin
  Result := a[0] * b[0] + a[1] * b[1] + a[2] * b[2] > FLAT_;
end;

// Las aristas de la malla, sin las que solo parten una cara plana.
procedure MeshEdges(col: TColObject);
var
  edges: array of TEdge;
  order: TFPList;
  names: TStringList;
  same: array of integer;    // el primer vertice en el mismo sitio
  ends: array[0..2] of integer;
  i, k, n, first: integer;
  key: string;
  flat: boolean;
begin
  if Length(col.Face[0]) = 0 then
    exit;
  order := TFPList.Create;
  names := TStringList.Create;
  try
    names.CaseSensitive := True;
    names.Sorted := True;
    SetLength(same, Length(col.Vertex[0]));
    for i := 0 to High(same) do
    begin
      with col.Vertex[0][i] do
        key := Format('%.3f %.3f %.3f', [v[0], v[1], v[2]]);
      if names.Find(key, n) then
        same[i] := PtrInt(names.Objects[n])
      else
      begin
        names.AddObject(key, TObject(PtrInt(i)));
        same[i] := i;
      end;
    end;

    SetLength(edges, 3 * Length(col.Face[0]));
    for i := 0 to High(col.Face[0]) do
    begin
      ends[0] := same[col.Face[0][i].a];
      ends[1] := same[col.Face[0][i].b];
      ends[2] := same[col.Face[0][i].c];
      for k := 0 to 2 do
      begin
        edges[3 * i + k].a    := Min(ends[k], ends[(k + 1) mod 3]);
        edges[3 * i + k].b    := Max(ends[k], ends[(k + 1) mod 3]);
        edges[3 * i + k].face := i;
        order.Add(@edges[3 * i + k]);
      end;
    end;
    order.Sort(ByEnds);

    first := 0;
    while first < order.Count do
    begin
      n    := first + 1;
      flat := True;
      while (n < order.Count) and (ByEnds(order[first], order[n]) = 0) do
      begin
        flat := flat and SameWay(col.Face[0][PEdge(order[first]).face].n, col.Face[0][PEdge(order[n]).face].n);
        Inc(n);
      end;
      if (flat = False) or (n = first + 1) then
      begin
        glVertex3fv(@col.Vertex[0][PEdge(order[first]).a].v);
        glVertex3fv(@col.Vertex[0][PEdge(order[first]).b].v);
      end;
      first := n;
    end;
  finally
    order.Free;
    names.Free;
  end;
end;

{ ---- Listas de OpenGL ---- }

// Una esquina de la caja: los bits de corner eligen entre min y max.
procedure Corner(const box: TBox; corner: integer);
var
  p: TVector3f;
  i: integer;
begin
  for i := 0 to 2 do
    if Odd(corner shr i) then
      p[i] := box.max[i]
    else
      p[i] := box.min[i];
  glVertex3fv(@p);
end;

procedure MakeFaces(col: TColObject);
const
  QUADS: array[0..5, 0..3] of integer = ((0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5));
var
  i, k, m: integer;
  ball: PGLUquadric;
begin
  glBegin(GL_TRIANGLES);
  for i := 0 to High(col.Face[0]) do
    with col.Face[0][i] do
    begin
      glVertex3fv(@col.Vertex[0][a].v);
      glVertex3fv(@col.Vertex[0][b].v);
      glVertex3fv(@col.Vertex[0][c].v);
    end;
  glEnd;
  glBegin(GL_QUADS);
  for i := 0 to High(col.Box) do
    for k := 0 to 5 do
      for m := 0 to 3 do
        Corner(col.Box[i], QUADS[k][m]);
  glEnd;
  if Length(col.Sphere) = 0 then
    exit;
  ball := gluNewQuadric;
  for i := 0 to High(col.Sphere) do
    with col.Sphere[i] do
    begin
      glPushMatrix;
      glTranslatef(pos[0], pos[1], pos[2]);
      gluSphere(ball, r, ROUND_STEPS, ROUND_STEPS div 2);
      glPopMatrix;
    end;
  gluDeleteQuadric(ball);
end;

procedure MakeEdges(col: TColObject);
var
  i, k, m: integer;
  p: TVector3f;
begin
  glBegin(GL_LINES);
  MeshEdges(col);
  for i := 0 to High(col.Box) do
    for k := 0 to 7 do
      for m := 0 to 2 do
        if Odd(k shr m) = False then
        begin
          Corner(col.Box[i], k);
          Corner(col.Box[i], k or (1 shl m));
        end;
  glEnd;
  // de cada esfera, tres circulos
  for i := 0 to High(col.Sphere) do
    for k := 0 to 2 do
    begin
      glBegin(GL_LINE_LOOP);
      for m := 0 to ROUND_STEPS - 1 do
      begin
        p := col.Sphere[i].pos;
        p[k] := p[k] + col.Sphere[i].r * Cos(2 * Pi * m / ROUND_STEPS);
        p[(k + 1) mod 3] := p[(k + 1) mod 3] + col.Sphere[i].r * Sin(2 * Pi * m / ROUND_STEPS);
        glVertex3fv(@p);
      end;
      glEnd;
    end;
end;

function MakeHitbox(col: TColObject): THitbox;
begin
  Result := THitbox.Create;
  if Length(col.Face[0]) + Length(col.Box) + Length(col.Sphere) = 0 then
    exit;
  Result.center := col.Bounds.center;
  Result.radius := col.Bounds.radius;
  Result.faces  := glGenLists(2);
  Result.edges  := Result.faces + 1;
  glNewList(Result.faces, GL_COMPILE);
  MakeFaces(col);
  glEndList;
  glNewList(Result.edges, GL_COMPILE);
  MakeEdges(col);
  glEndList;
end;

// La del modelo de un objeto; nil si todavia no se sabe. load: leerla si hace falta.
function HitboxOf(inst: TINST; load: boolean): THitbox;
var
  col: TColObject;
  model: TDffLoader;
  found: boolean;
begin
  Result := nil;
  if (inst.id < 0) or (inst.id > High(mainidelist)) then
    exit;
  if inst.id > High(hitboxes) then
    SetLength(hitboxes, High(mainidelist) + 1);
  Result := hitboxes[inst.id];
  if (Result <> nil) or (load = False) then
    exit;

  col := TColObject.Create(nil);
  try
    try
      found := ReadCollision(inst.id, col);
      if found = False then
      begin
        if inst.LoadedModelIndex = -1 then
          exit;   // puede venir en el modelo: hay que esperar a que cargue
        model := (GtaObject.Components[inst.LoadedModelIndex] as TDFFUnit).model;
        if (model = nil) or (model.loaded = False) then
          exit;
        if (Length(model.Clump) > 0) and (model.Clump[0].col3 <> nil) then
        begin
          model.Clump[0].col3.Position := 0;
          found := col.LoadFromStream(model.Clump[0].col3);
        end;
      end;
      if found then
        Result := MakeHitbox(col);
    except
      on E: Exception do
        GtaEditor.logger.Lines.Add(Format('Hitbox of %d: %s', [inst.id, E.Message]));
    end;
    if Result = nil then
      Result := THitbox.Create;   // no tiene, y no se vuelve a buscar
    hitboxes[inst.id] := Result;
  finally
    col.Free;
  end;
end;

{ ---- Dibujo ---- }

type
  THitboxPart = (hpFaces, hpHidden, hpEdges);   // hpHidden: las aristas, aunque algo las tape

procedure DrawPart(inst: TINST; hitbox: THitbox; part: THitboxPart; const color: array of single; alpha: single);
var
  matrix: TMatrix4f;
begin
  matrix := inst.Matrix;
  glPushMatrix;
  glMultMatrixf(@matrix[0, 0]);
  glColor4f(color[0], color[1], color[2], alpha);
  if part = hpFaces then
    glCallList(hitbox.faces)
  else
    glCallList(hitbox.edges);
  glPopMatrix;
end;

// Los objetos de una lista ('ipl objeto'), como si fueran uno solo: donde sus hitbox se
// solapan, como en las piezas de un prefab, el color no se acumula. bare: el primero
// que no tiene hitbox, si aun no habia otro.
procedure DrawTogether(list: TStrings; const color: array of single; var bare: TINST);
const
  ALPHAS: array[THitboxPart] of single = (0.22, 0.25, 0.9);
var
  insts: array of TINST;
  i, gap, ipl, item, count: integer;
  inst: TINST;
  hitbox: THitbox;
  part: THitboxPart;
begin
  SetLength(insts, list.Count);
  count := 0;
  for i := 0 to list.Count - 1 do
  begin
    gap  := Pos(' ', list[i]);
    ipl  := StrToIntDef(Copy(list[i], 1, gap - 1), -1);
    item := StrToIntDef(Copy(list[i], gap + 1, 20), -1);
    if GtaEditor.objectexists(ipl, item) = False then
      continue;
    inst   := city.IPL[ipl].InstObjects[item];
    hitbox := HitboxOf(inst, True);
    if hitbox = nil then
      continue;
    if hitbox.edges <> 0 then
    begin
      insts[count] := inst;
      Inc(count);
    end
    else if bare = nil then
      bare := inst;
  end;
  if count = 0 then
    exit;

  // la plantilla apunta los pixeles ya pintados, y no se pintan otra vez
  glEnable(GL_STENCIL_TEST);
  glStencilFunc(GL_EQUAL, 0, $FF);
  glStencilOp(GL_KEEP, GL_KEEP, GL_INCR);
  glClearStencil(0);
  for part := Low(part) to High(part) do
  begin
    glClear(GL_STENCIL_BUFFER_BIT);
    if part = hpHidden then
      glDisable(GL_DEPTH_TEST)
    else
      glEnable(GL_DEPTH_TEST);
    for i := 0 to count - 1 do
      DrawPart(insts[i], HitboxOf(insts[i], False), part, color, ALPHAS[part]);
  end;
  glDisable(GL_STENCIL_TEST);
end;

// Lo que se seleccionaria con un clic en ese objeto: el, o su prefab entero. Sin lo
// que ya esta seleccionado.
procedure ListHovered(ipl, item: integer; list: TStrings);

  procedure Add(i: integer);
  var
    line: string;
  begin
    line := Format('%d %d', [ipl, i]);
    if GtaEditor.lb_selection.Items.IndexOf(line) = -1 then
      list.Add(line);
  end;

var
  i, number: integer;
begin
  if GtaEditor.objectexists(ipl, item) = False then
    exit;
  number := PrefabOf(ipl, item);
  if number = 0 then
    Add(item)
  else
    for i := 0 to High(city.IPL[ipl].InstObjects) do
      if city.IPL[ipl].InstObjects[i].prefab = number then
        Add(i);
end;

procedure HitboxSeen(ipl, item: integer);
begin
  if (opt_hitbox <> hbAlways) or IsRawPos(city.IPL[ipl].InstObjects[item]) then
    exit;
  if seencount = Length(seen) then
    SetLength(seen, seencount + 1024);
  seen[seencount].ipl  := ipl;
  seen[seencount].item := item;
  Inc(seencount);
end;

// Si la hitbox queda a menos de MAX_DISTANCE de la camara.
function Near_(inst: TINST; hitbox: THitbox): boolean;
var
  matrix: TMatrix4f;
  k: integer;
  distance: double;
begin
  matrix   := inst.Matrix;
  distance := 0;
  for k := 0 to 2 do
    distance := distance + Sqr(matrix[0][k] * hitbox.center[0] + matrix[1][k] * hitbox.center[1] +
      matrix[2][k] * hitbox.center[2] + matrix[3][k] - Camera.Position[k]);
  Result := Sqrt(distance) - hitbox.radius < MAX_DISTANCE;
end;

// El radio de un objeto cuya colision aun no se ha leido.
function Reach(inst: TINST): double;
begin
  Result := 0;
  if (inst.id >= 0) and (inst.id <= High(city.idemapping)) and (city.idemapping[inst.id] <> nil) then
    with TIDEinforecord(city.idemapping[inst.id]).collbounds do
      Result := radius + Sqrt(Sqr(center[0]) + Sqr(center[1]) + Sqr(center[2]));
end;

procedure DrawHitboxes(hoveripl, hoveritem, vieww, viewh: integer);
var
  i, k: integer;
  list: TStringList;
  inst, bare: TINST;
  hitbox: THitbox;
  start: QWord;
  distance: double;
  modl, proj: TMatrix4d;
  viewport: TVector4i;
  x, y, z: double;
begin
  if opt_hitbox = hbOff then
    exit;
  bare := nil;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_LIGHTING);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_CULL_FACE);
  glDisable(GL_FOG);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glEnable(GL_DEPTH_TEST);
  glDepthFunc(GL_LEQUAL);
  glDepthMask(False);
  glLineWidth(1.5);
  glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);

  // cada punto, un poco mas cerca en su misma linea de vision
  glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
  glPushMatrix;
  for i := 0 to 3 do
    for k := 0 to 2 do
      modl[i][k] := modl[i][k] * NEARER;
  glLoadMatrixd(@modl);

  start := GetTickCount64;
  for i := 0 to seencount - 1 do
  begin
    if GtaEditor.objectexists(seen[i].ipl, seen[i].item) = False then
      continue;
    if GtaEditor.lb_selection.Items.IndexOf(Format('%d %d', [seen[i].ipl, seen[i].item])) <> -1 then
      continue;   // se dibuja luego
    inst   := city.IPL[seen[i].ipl].InstObjects[seen[i].item];
    hitbox := HitboxOf(inst, False);
    if hitbox = nil then
    begin
      distance := 0;
      for k := 0 to 2 do
        distance := distance + Sqr(inst.Location[k] - Camera.Position[k]);
      if Sqrt(distance) - Reach(inst) < MAX_DISTANCE then
        hitbox := HitboxOf(inst, GetTickCount64 - start < LOAD_MS);
    end;
    if (hitbox <> nil) and (hitbox.edges <> 0) and Near_(inst, hitbox) then
    begin
      DrawPart(inst, hitbox, hpFaces, GREEN, 0.18);
      DrawPart(inst, hitbox, hpEdges, GREEN, 0.9);
    end;
  end;
  seencount := 0;

  DrawTogether(GtaEditor.lb_selection.Items, GREEN, bare);
  if opt_hitbox = hbHover then
  begin
    list := TStringList.Create;
    try
      ListHovered(hoveripl, hoveritem, list);
      DrawTogether(list, BLUE, bare);
    finally
      list.Free;
    end;
  end;
  glPopMatrix;
  glPopAttrib;

  if bare = nil then
    exit;
  glGetDoublev(GL_PROJECTION_MATRIX, @proj);
  glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
  glGetIntegerv(GL_VIEWPORT, @viewport);
  if (gluProject(bare.Location[0], bare.Location[1], bare.Location[2], modl, proj, viewport, @x, @y, @z) <> 0) and (z < 1) then
    DrawLabel(Round(x) - viewport[0], viewh - (Round(y) - viewport[1]), vieww, viewh, Tr('No hitbox'));
end;

finalization
  FreeAndNil(collection);

end.
