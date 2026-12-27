{ Decide en que punto de lo seleccionado se ven los ejes.

  Es el que queda mas cerca del centro de la vista: si se mira al objeto, justo donde
  se mira; si no, en su borde. Asi siguen a mano aunque el centro del objeto quede fuera
  de la pantalla. Varios objetos cuentan como la caja que los contiene a todos.

  De un arbol o un poste cuenta solo el tronco (su colision, a lo alto de todo el modelo): la
  caja con la copa es casi toda aire, y los ejes quedarian lejos de el. La regla usa lo mismo.

  Solo cambia donde se dibujan y se agarran: mover y girar se hace como siempre, desde
  la posicion de lo seleccionado.

  Con Follow en False se ven en la posicion de lo seleccionado.

  Uso:
    AxisSpot.Update(Camera, objetos, posicion);   // en cada imagen, si no se arrastra
    ... AxisSpot.At(posicion) ...                 // el punto, tambien al arrastrar
    AxisSpot.Hold(Camera);                        // mientras se arrastra

  Tras Hold, el punto no cambia hasta que se mueva la camara, y entonces va poco a poco:
  si no, al soltar un eje se escaparia de debajo del puntero. }
unit u_axisspot;

interface

uses
  VectorTypes, CameraClass, u_gizmo, u_snap;

type
  TAxisSpot = object
  private
    offset: TVec;                       // de la posicion de lo seleccionado al punto
    slide: TVec;                        // lo que falta por recorrer tras Hold
    held: boolean;
    heldcam: array[0..5] of double;     // camara en el ultimo Hold
    items: array of TMapItem;
    time: QWord;
    known: array of record              // cajas ya medidas, una por modelo
      id: integer;
      box, whole: TSnapBox;             // whole: con la copa
      trunk: boolean;
    end;
    function ModelBox(const item: TMapItem; out box: TSnapBox; whole: boolean = False): boolean;
  public
    Follow: boolean;                    // casilla Axis follows view
    // La caja que los contiene: su centro y sus tres medios lados. False si no se sabe.
    // whole: los arboles, con su copa.
    function BoxOf(const objects: array of TMapItem; out center: TVec; out half: TAxes; whole: boolean = False): boolean;
    function IsTrunk(id: integer): boolean;   // si de el solo cuenta el tronco; tras BoxOf
    procedure Update(const cam: TCamera; const objects: array of TMapItem; const pos: TVector3f);
    procedure Hold(const cam: TCamera);
    function At(const pos: TVector3f): TVector3f;
  end;

{ Punto de una caja mas cercano al centro de la vista. half son sus tres medios lados.
  False si toda la caja queda detras de la camara. }
function NearestToView(const cam: TCamera; const center: TVec; const half: TAxes; out p: TVec): boolean;

implementation

uses
  SysUtils, Math, u_Objects, u_edit, u_hitbox, u_rawpos;

const
  SLIDE_TIME = 0.1;    // segundos en recorrer ~63% de lo que falta tras Hold
  NEAR_VIEW  = 2;      // desde dentro del objeto, a que distancia se ven los ejes
  BEHIND     = 0.35;   // mas cerca no se pueden dibujar

// a + b * s
function Plus(const a, b: TVec; s: double): TVec;
var
  k: integer;
begin
  for k := 0 to 2 do
    Result[k] := a[k] + b[k] * s;
end;

function Along(const a, b: TVec): double;
begin
  Result := a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
end;

function NearestToView(const cam: TCamera; const center: TVec; const half: TAxes; out p: TVec): boolean;
var
  forw, side, up, rel, a, b, q: TVec;
  t0, t1, o, d, len, near_, far_, da, db, ax, ay, bx, by, s, best: double;
  i, k: integer;
  hit: boolean;

  function Corner(i: integer): TVec;
  var
    k: integer;
  begin
    Result := rel;
    for k := 0 to 2 do
      Result := Plus(Result, half[k], IfThen((i shr k) and 1 = 1, 1, -1));
  end;

begin
  for k := 0 to 2 do
  begin
    forw[k] := cam.View[k] - cam.Position[k];
    rel[k]  := center[k] - cam.Position[k];
  end;
  len := Max(sqrt(Along(forw, forw)), 1e-9);
  for k := 0 to 2 do
    forw[k] := forw[k] / len;

  // la linea del centro de la vista, contra cada par de caras
  t0  := 0;
  t1  := MaxDouble;
  hit := True;
  for k := 0 to 2 do
  begin
    len := Max(sqrt(Along(half[k], half[k])), 1e-9);
    o   := -Along(rel, half[k]) / len;
    d   := Along(forw, half[k]) / len;
    if abs(d) < 1e-9 then
      hit := hit and (abs(o) <= len)
    else
    begin
      near_ := (-Sign(d) * len - o) / d;
      far_  := (Sign(d) * len - o) / d;
      t0    := Max(t0, near_);
      t1    := Min(t1, far_);
    end;
  end;
  if hit and (t0 <= t1) then
  begin
    t0 := Min(Max(t0, NEAR_VIEW), t1);
    for k := 0 to 2 do
      p[k] := cam.Position[k] + forw[k] * t0;
    Result := t0 > BEHIND;
    exit;
  end;

  // no se mira a la caja: el punto de sus aristas mas cercano en pantalla
  if abs(forw[2]) < 0.9 then
  begin
    side[0] := forw[1];
    side[1] := -forw[0];
    side[2] := 0;
  end
  else
  begin
    side[0] := 0;
    side[1] := forw[2];
    side[2] := -forw[1];
  end;
  len := sqrt(Along(side, side));
  for k := 0 to 2 do
    side[k] := side[k] / len;
  for k := 0 to 2 do
    up[k] := side[(k + 1) mod 3] * forw[(k + 2) mod 3] - side[(k + 2) mod 3] * forw[(k + 1) mod 3];

  Result := False;
  best   := MaxDouble;
  for i := 0 to 7 do
    for k := 0 to 2 do
    begin
      if (i shr k) and 1 = 1 then
        continue;
      a  := Corner(i);
      b  := Corner(i or (1 shl k));
      da := Along(a, forw);
      db := Along(b, forw);
      if (da < BEHIND) and (db < BEHIND) then
        continue;
      // solo la parte que queda delante
      if da < BEHIND then
      begin
        a  := Plus(b, Plus(a, b, -1), (db - BEHIND) / (db - da));
        da := BEHIND;
      end
      else if db < BEHIND then
      begin
        b  := Plus(a, Plus(b, a, -1), (da - BEHIND) / (da - db));
        db := BEHIND;
      end;
      ax := Along(a, side) / da;
      ay := Along(a, up) / da;
      bx := Along(b, side) / db - ax;
      by := Along(b, up) / db - ay;
      s  := bx * bx + by * by;
      if s > 1e-18 then
        s := EnsureRange(-(ax * bx + ay * by) / s, 0, 1);
      o := sqr(ax + bx * s) + sqr(ay + by * s);
      if o < best then
      begin
        best := o;
        // de la proporcion en pantalla a la real, por la perspectiva
        q := Plus(a, Plus(b, a, -1), s * da / (s * da + (1 - s) * db));
        p[0] := cam.Position[0] + q[0];
        p[1] := cam.Position[1] + q[1];
        p[2] := cam.Position[2] + q[2];
        Result := True;
      end;
    end;
end;

// Si es un arbol o algo parecido: la colision es alta y mucho mas estrecha que el modelo, a lo
// ancho y a lo largo. Entonces estrecha la caja hasta ella.
function CutToTrunk(id: integer; var box: TSnapBox): boolean;
const
  NARROW   = 0.4;    // del ancho del modelo, como mucho
  TALL     = 1.5;    // veces mas alta que ancha
  LEAST    = 1;      // un modelo mas estrecho que esto ya vale
var
  lo, hi: TVector3f;
  k: integer;
begin
  Result := False;
  if IsVehicleId(id) or (Min(box.hi[0] - box.lo[0], box.hi[1] - box.lo[1]) < LEAST) or (CollisionBox(id, lo, hi) = False) then
    exit;
  for k := 0 to 1 do
    if (hi[k] - lo[k] > NARROW * (box.hi[k] - box.lo[k])) or (hi[2] - lo[2] < TALL * (hi[k] - lo[k])) then
      exit;
  for k := 0 to 1 do
  begin
    box.lo[k] := lo[k];
    box.hi[k] := hi[k];
  end;
  Result := True;
end;

function TAxisSpot.IsTrunk(id: integer): boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to High(known) do
    if known[i].id = id then
      exit(known[i].trunk);
end;

// Caja del modelo sin girar, respecto a la posicion del objeto.
function TAxisSpot.ModelBox(const item: TMapItem; out box: TSnapBox; whole: boolean = False): boolean;
const
  PERSON: TSnapBox = (lo: (-0.35, -0.25, -1); hi: (0.35, 0.25, 0.85));
var
  i, id: integer;
begin
  Result := True;
  id := city.IPL[item.ipl].InstObjects[item.item].id;
  if id = SKIN_ID then
  begin
    box := PERSON;
    exit;
  end;
  for i := 0 to High(known) do
    if known[i].id = id then
    begin
      box := known[i].box;
      if whole then
        box := known[i].whole;
      exit;
    end;
  Result := Snapper.ModelBox(item.ipl, item.item, box);
  if Result = False then
    exit;   // el modelo aun no esta cargado
  SetLength(known, Length(known) + 1);
  known[High(known)].id    := id;
  known[High(known)].whole := box;
  known[High(known)].box   := box;
  known[High(known)].trunk := CutToTrunk(id, known[High(known)].box);
  if whole = False then
    box := known[High(known)].box;
end;

// Con un objeto, su caja, girada como el; con varios, la recta que los contiene.
function TAxisSpot.BoxOf(const objects: array of TMapItem; out center: TVec; out half: TAxes; whole: boolean = False): boolean;
var
  i, j, k: integer;
  box: TSnapBox;
  axes: TAxes;
  lo, hi: TVec;
  reach: double;
begin
  Result := False;
  for i := 0 to High(objects) do
  begin
    if ModelBox(objects[i], box, whole) = False then
      continue;
    axes := InstAxes(city.IPL[objects[i].ipl].InstObjects[objects[i].item]);
    for k := 0 to 2 do
      center[k] := city.IPL[objects[i].ipl].InstObjects[objects[i].item].Location[k];
    for j := 0 to 2 do
    begin
      center := Plus(center, axes[j], (box.lo[j] + box.hi[j]) / 2);
      for k := 0 to 2 do
        half[j][k] := axes[j][k] * Max((box.hi[j] - box.lo[j]) / 2, 0.005);
    end;
    for k := 0 to 2 do
    begin
      reach := abs(half[0][k]) + abs(half[1][k]) + abs(half[2][k]);
      if (Result = False) or (center[k] - reach < lo[k]) then
        lo[k] := center[k] - reach;
      if (Result = False) or (center[k] + reach > hi[k]) then
        hi[k] := center[k] + reach;
    end;
    Result := True;
  end;
  if (Result = False) or (Length(objects) = 1) then
    exit;
  FillChar(half, SizeOf(half), 0);
  for k := 0 to 2 do
  begin
    center[k]  := (lo[k] + hi[k]) / 2;
    half[k][k] := (hi[k] - lo[k]) / 2;
  end;
end;

procedure TAxisSpot.Update(const cam: TCamera; const objects: array of TMapItem; const pos: TVector3f);
var
  center, p, target: TVec;
  half: TAxes;
  i, k: integer;
  same, still: boolean;
  now_: QWord;
begin
  if Follow = False then
  begin
    held := False;
    FillChar(slide, SizeOf(slide), 0);
    offset := slide;
    exit;
  end;

  now_ := GetTickCount64;
  same := Length(items) = Length(objects);
  for i := 0 to High(objects) do
    same := same and (items[i].ipl = objects[i].ipl) and (items[i].item = objects[i].item);
  if same = False then
  begin
    SetLength(items, Length(objects));
    for i := 0 to High(objects) do
      items[i] := objects[i];
    held := False;
    FillChar(slide, SizeOf(slide), 0);
  end;

  if held then
  begin
    still := True;
    for k := 0 to 2 do
      still := still and (heldcam[k] = cam.Position[k]) and (heldcam[k + 3] = cam.View[k]);
    if still then
    begin
      time := now_;
      exit;
    end;
  end;

  FillChar(target, SizeOf(target), 0);
  if BoxOf(objects, center, half) and NearestToView(cam, center, half, p) then
    for k := 0 to 2 do
      target[k] := p[k] - pos[k];

  if held then
    slide := Plus(offset, target, -1)
  else
    for k := 0 to 2 do
      slide[k] := slide[k] * Exp(-(now_ - time) / 1000 / SLIDE_TIME);
  held   := False;
  time   := now_;
  offset := Plus(target, slide, 1);
end;

procedure TAxisSpot.Hold(const cam: TCamera);
var
  k: integer;
begin
  held := True;
  for k := 0 to 2 do
  begin
    heldcam[k]     := cam.Position[k];
    heldcam[k + 3] := cam.View[k];
  end;
end;

function TAxisSpot.At(const pos: TVector3f): TVector3f;
var
  k: integer;
begin
  for k := 0 to 2 do
    Result[k] := pos[k] + offset[k];
end;

end.
