{ Piezas en un camino: vallas, barandillas, farolas... puestas a lo largo de los puntos que se
  marcan en el mapa. Lo abre el panel "Path" (u_pathpanel), que cambia lo que hay aqui:

    PathMaker.Kinds     las piezas, en orden; amount es cuantas seguidas de cada una. Al acabar
                        la lista se empieza otra vez. En face, hacia donde mira cada una
    PathMaker.Options   como se reparten (TPathOptions)
    PathMaker.Points    los puntos marcados
    PathMaker.Touch     hay que llamarlo tras cambiar cualquiera de los tres
    PathMaker.Marking   los clics en la vista marcan puntos, o mueven el que tengan debajo
    PathMaker.Aiming    el siguiente clic es el punto al que mira esa pieza de Kinds; -1, ninguna

  Y desde el editor:
    PathMaker.Update    en cada imagen: mira el suelo que falte y vuelve a repartir
    PathMaker.Draw      con la escena ya dibujada: el camino y las piezas como quedarian
    PathMaker.Press     al pulsar el raton en la vista; Release, al soltarlo

  De los puntos sale una linea, recta o curva; de ella, un carril o dos (SetRails), con la altura
  del suelo cada medio metro (ScanSome), y en cada carril se ponen las piezas (LayRail).

  Lo creado se puede cambiar despues: Paths recuerda de cada camino sus puntos, sus ajustes y
  cuales son sus objetos. Va en el .map, en una linea por camino (PathLines). Cada cambio hace
  otro TMadePath y borra las piezas del anterior, asi que deshacer funciona solo: el camino que
  vale es el que tiene objetos (PathAlive).

  Los objetos y el suelo son los del pincel: ver TObjectKit, en u_brush. }
unit u_path;

{$mode delphi}

interface

uses
  Classes, SysUtils, Types, Math, OpenGL12, VectorTypes, CameraClass, u_Objects, u_objfinder, u_gizmo, u_brush;

const
  MAX_PIECES = 1000;
  MAX_REPEAT = 50;       // seguidas de la misma

type
  // Una detras de otra, cada tantos metros, o tantas en todo el camino.
  TPathSpacing = (psJoined, psEvery, psAmount);

  TPathOptions = record
    spacing: TPathSpacing;
    gap: double;            // entre dos piezas, con psJoined
    every: double;          // con psEvery
    amount: integer;        // con psAmount, en cada lado
    height, turn, side: double;    // de mas: hacia arriba, grados, y hacia un lado del camino
    follow: boolean;        // miran hacia donde va el camino
    lean: boolean;          // se inclinan en las cuestas
    both: boolean;          // con side, tambien al otro lado
    ground: boolean;        // en el suelo; si no, a la altura de los puntos
    fit: boolean;           // el lado largo sigue el camino, y la ultima acaba en el ultimo punto
    curve: boolean;
    grouped: boolean;       // lo creado, en un grupo
  end;

  TPathPiece = record
    kind: integer;
    place: TSpot;
    angles: array[0..2] of single;
  end;

  // Lo que hay entre dos puntos marcados, en un carril.
  TRailPart = record
    spots, ways: array of TSpot;     // el recorrido, y hacia donde va ahi
    floor: array of double;          // la altura del suelo, hasta done
    done, missing, tries: integer;
  end;
  TRail = array of TRailPart;

  TMadePath = class
    name: string;                    // si sus objetos no tienen un grupo para ellos: ver PathName
    points: array of TSpot;
    options: TPathOptions;
    kinds: string;                   // de TObjectKit.KindsText
    items: array of integer;         // sus objetos, en el ultimo city.IPL
    ends: array[0..1] of TPathPiece; // como se pusieron el primero y el ultimo
  end;

  TPathMaker = class(TObjectKit)
  private
    FOpen, FMarking, FDirty: boolean;
    FRails: array of TRail;
    FBelow: boolean;                 // los carriles buscan el suelo
    FDrag: integer;                  // el punto que se lleva el raton, o -1
    FAiming: integer;                // ver Aiming
    FMouse: TPoint;
    FTime, FRetry: QWord;
    FModels: array of TModelPreview; // uno por cada Kinds
    FEditing: TMadePath;
    procedure SetOpen(value: boolean);
    procedure SetMarking(value: boolean);
    procedure SetAiming(value: integer);
    function BuildLine: TRail;
    procedure SetRails;
    function ScanSome: boolean;
    procedure LoadModels;
    procedure LayRail(index: integer);
    procedure Lay;
    procedure Finish;
    function PointAt(x, y: integer): integer;
    procedure HideOld(value: boolean);
    procedure RemovePieces(path: TMadePath);
  public
    Options: TPathOptions;
    Points: array of TSpot;
    Pieces: array of TPathPiece;     // donde irian ahora
    Long_: double;                   // del camino, en metros
    TooMany: boolean;                // no caben mas: MAX_PIECES
    constructor Create;
    destructor Destroy; override;
    procedure Touch;
    procedure Update;
    procedure Draw;
    function TakesClicks: boolean;       // los clics en la vista son suyos, y no eligen objetos
    procedure Press(x, y: integer);
    procedure Release;
    procedure UndoPoint;
    procedure ClearPoints;           // y deja de cambiar el camino que se cambiara
    procedure Make;                  // crea las piezas, o cambia las del camino
    procedure Edit(path: TMadePath);
    procedure DeletePath(path: TMadePath);
    procedure ShowPath(path: TMadePath);    // lo selecciona y lleva la camara
    procedure LeaveMap;
    // Los ajustes y las piezas en un texto, para la proxima vez.
    function SettingsText: string;
    procedure ReadSettings(const text: string);
    property Open: boolean read FOpen write SetOpen;          // el panel esta abierto
    property Marking: boolean read FMarking write SetMarking;
    property Aiming: integer read FAiming write SetAiming;
    property Dragging: integer read FDrag;
    property Editing: TMadePath read FEditing;                // el que se esta cambiando, o nil
  end;

var
  PathMaker: TPathMaker;
  Paths: array of TMadePath;     // tambien los que ya no tienen objetos: pueden volver al deshacer

procedure LimitOptions(var o: TPathOptions);     // cada numero, a lo que puede valer
function PathAlive(path: TMadePath): boolean;
function PathName(path: TMadePath): string;
function PathCount(path: TMadePath): integer;    // sus objetos
function LivePaths: integer;
procedure ClearPaths;

// Para el .map. Al leer: BeginPathImport antes de crear los objetos y EndPathImport despues.
function PathLines: string;
procedure BeginPathImport(lines: TStrings);
procedure EndPathImport;

implementation

uses
  u_edit, u_gllabel, u_groups, u_rawpos;

const
  LINE_START = '// map path: ';
  SEPARATOR  = ' | ';

  SAMPLE     = 0.5;     // metros entre dos alturas del suelo
  MAX_SAMPLES = 1000;   // entre dos puntos
  CHUNK      = 16;      // metros que se miran de una vez
  BUDGET_MS  = 8;       // por imagen
  RETRY_MS   = 1000;    // donde no habia suelo se vuelve a mirar: puede que faltara por cargar
  RETRIES    = 5;
  NO_FLOOR   = -1E8;
  CLOSEST    = 0.05;    // dos puntos mas juntos que esto son el mismo
  GRAB       = 10;      // pixeles
  OVERLAP    = 0.15;    // parte de una pieza que puede faltar al final antes de poner otra

{ ---- Cuentas ---- }

function Dots: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator  := '.';
  Result.ThousandSeparator := #0;
end;

function Away(const a, b: TSpot; flat: boolean = False): double;
begin
  Result := Sqrt(Sqr(a[0] - b[0]) + Sqr(a[1] - b[1]) + Sqr(IfThen(flat, 0, a[2] - b[2])));
end;

function Between(const a, b: TSpot; t: double): TSpot;
var
  k: integer;
begin
  for k := 0 to 2 do
    Result[k] := a[k] + (b[k] - a[k]) * t;
end;

// Punto t (de 0 a 1) de la curva que va de b a c y viene de a, camino de d: Catmull-Rom
// centripeta, que no hace lazos aunque los puntos esten mal repartidos.
function CurveAt(const a, b, c, d: TSpot; t: double): TSpot;
var
  t1, t2, t3: double;
begin
  t1 := Sqrt(Max(Away(a, b), 1E-6));
  t2 := t1 + Sqrt(Max(Away(b, c), 1E-6));
  t3 := t2 + Sqrt(Max(Away(c, d), 1E-6));
  t  := t1 + (t2 - t1) * t;
  Result := Between(
    Between(Between(a, b, t / t1), Between(b, c, (t - t1) / (t2 - t1)), t / t2),
    Between(Between(b, c, (t - t1) / (t2 - t1)), Between(c, d, (t - t2) / (t3 - t2)), (t - t1) / (t3 - t1)),
    (t - t1) / (t2 - t1));
end;

{ ---- TPathMaker ---- }

constructor TPathMaker.Create;
begin
  FDrag   := -1;
  FAiming := -1;
  Radius := 2;      // lo que se mira alrededor de cada punto del suelo
  AllowSame := True;
  with Options do
  begin
    every   := 10;
    amount  := 10;
    follow  := True;
    lean    := True;
    both    := True;
    ground  := True;
    fit     := True;
    curve   := True;
    grouped := True;
  end;
end;

destructor TPathMaker.Destroy;
begin
  ClearPaths;
  inherited;       // los modelos se van con la ventana
end;

procedure TPathMaker.Touch;
begin
  FDirty := True;
end;

// Mientras se cambia un camino no se ven sus objetos: se ven los que los van a sustituir.
procedure TPathMaker.HideOld(value: boolean);
var
  i: integer;
begin
  if FEditing <> nil then
    for i := 0 to High(FEditing.items) do
      city.IPL[High(city.IPL)].InstObjects[FEditing.items[i]].replaced := value;
end;

procedure TPathMaker.SetOpen(value: boolean);
begin
  if value = FOpen then
    exit;
  FOpen := value;
  FDrag := -1;
  FAiming := -1;
  HideOld(value);
  SetMarking(value);
  Touch;
end;

procedure TPathMaker.SetMarking(value: boolean);
begin
  FMarking := value and FOpen;
  FDrag    := -1;
end;

function TPathMaker.TakesClicks: boolean;
begin
  Result := FMarking or (FAiming >= 0);
end;

procedure TPathMaker.SetAiming(value: integer);
begin
  FAiming := -1;
  if FOpen and (value <= High(Kinds)) then
    FAiming := value;
  FDrag := -1;
end;

{ ---- La linea y los carriles ---- }

function TPathMaker.BuildLine: TRail;
var
  i, k, n: integer;
  a, d: TSpot;
begin
  Result := nil;
  SetLength(Result, Max(0, High(Points)));
  for i := 0 to High(Result) do
  begin
    if i > 0 then
      a := Points[i - 1]
    else
      a := Between(Points[1], Points[0], 2);    // sigue recta por detras
    if i + 2 <= High(Points) then
      d := Points[i + 2]
    else
      d := Between(Points[i], Points[i + 1], 2);
    n := EnsureRange(Ceil(Away(Points[i], Points[i + 1]) / SAMPLE), 2, MAX_SAMPLES);
    SetLength(Result[i].spots, n + 1);
    for k := 0 to n do
      if Options.curve and (Length(Points) > 2) then
        Result[i].spots[k] := CurveAt(a, Points[i], Points[i + 1], d, k / n)
      else
        Result[i].spots[k] := Between(Points[i], Points[i + 1], k / n);
  end;
end;

// Rehace los carriles. Los trozos que no cambian se quedan con el suelo que ya tenian.
procedure TPathMaker.SetRails;
var
  line: TRail;
  new_: array of TRail;
  r, i, k, sides: integer;
  move, len, corner: double;
  before, after, way: TSpot;

  function Direction(const a, b: TSpot): TSpot;
  begin
    len := Max(Away(a, b, True), 1E-9);
    Result[0] := (b[0] - a[0]) / len;
    Result[1] := (b[1] - a[1]) / len;
    Result[2] := 0;
  end;

  // Copia el suelo de ese trozo, si es el mismo de antes.
  procedure Reuse;
  var
    n: integer;
  begin
    if (r > High(FRails)) or (i > High(FRails[r])) or (Options.ground <> FBelow) then
      exit;
    n := Length(line[i].spots);
    if (Length(FRails[r][i].spots) <> n) or
      (CompareMem(@FRails[r][i].spots[0], @new_[r][i].spots[0], n * SizeOf(TSpot)) = False) then
      exit;
    new_[r][i].floor   := FRails[r][i].floor;
    new_[r][i].done    := FRails[r][i].done;
    new_[r][i].missing := FRails[r][i].missing;
    new_[r][i].tries   := FRails[r][i].tries;
  end;

begin
  line  := BuildLine;
  Long_ := 0;
  for i := 0 to High(line) do
    for k := 1 to High(line[i].spots) do
      Long_ := Long_ + Away(line[i].spots[k - 1], line[i].spots[k]);
  sides := 1 + Ord(Options.both and (Options.side <> 0));
  SetLength(new_, sides);
  for r := 0 to sides - 1 do
  begin
    move := Options.side * (1 - 2 * r);
    SetLength(new_[r], Length(line));
    for i := 0 to High(line) do
    begin
      SetLength(new_[r][i].spots, Length(line[i].spots));
      SetLength(new_[r][i].ways, Length(line[i].spots));
      SetLength(new_[r][i].floor, Length(line[i].spots));
      for k := 0 to High(line[i].spots) do
      begin
        // hacia donde se llega y hacia donde se sale; en una esquina no es lo mismo
        if k > 0 then
          before := Direction(line[i].spots[k - 1], line[i].spots[k])
        else if i > 0 then
          before := Direction(line[i - 1].spots[High(line[i - 1].spots) - 1], line[i].spots[0])
        else
          before := Direction(line[i].spots[0], line[i].spots[1]);
        if k < High(line[i].spots) then
          after := Direction(line[i].spots[k], line[i].spots[k + 1])
        else if i < High(line) then
          after := Direction(line[i].spots[k], line[i + 1].spots[1])
        else
          after := before;
        way := Between(before, after, 0.5);
        len := Sqrt(Sqr(way[0]) + Sqr(way[1]));
        if len < 0.05 then
        begin
          way := after;     // vuelve por donde ha venido
          len := 1;
        end;
        corner := Max(0.5, len);     // para que los dos lados sigan a la misma distancia
        way[0] := way[0] / len;
        way[1] := way[1] / len;
        new_[r][i].ways[k]  := way;
        new_[r][i].spots[k] := line[i].spots[k];
        new_[r][i].spots[k][0] := line[i].spots[k][0] + way[1] * move / corner;   // side, a la derecha
        new_[r][i].spots[k][1] := line[i].spots[k][1] - way[0] * move / corner;
      end;
      // recto entre dos esquinas, para que las dos rectas acaben donde se cruzan
      if (Options.curve = False) or (Length(Points) = 2) then
        for k := 1 to High(line[i].spots) - 1 do
          new_[r][i].spots[k] := Between(new_[r][i].spots[0], new_[r][i].spots[High(line[i].spots)], k / High(line[i].spots));
      Reuse;
    end;
  end;
  SetLength(FRails, sides);
  for r := 0 to sides - 1 do
    FRails[r] := new_[r];
  FBelow := Options.ground;
end;

{ Mira el suelo de unos cuantos metros mas de carril. False si ya no queda nada por mirar.
  La altura que se espera es la de la linea, corregida con la que habia en lo anterior: asi
  sigue el terreno en una loma entre dos puntos lejanos. }
function TPathMaker.ScanSome: boolean;
var
  r, i, k, n, first, last: integer;
  centers: array of TSpot;
  shift, z: double;
begin
  Result := False;
  if (Options.ground = False) or (Ready_ = False) then
    exit;
  for r := 0 to High(FRails) do
    for i := 0 to High(FRails[r]) do
      with FRails[r][i] do
      begin
        if done >= Length(spots) then
          continue;
        first := done;
        last  := High(spots);
        n     := 1;
        while (first + n <= last) and (Away(spots[first], spots[first + n], True) < CHUNK) do
          Inc(n);
        shift := 0;
        k     := first - 1;
        if (k >= 0) and (floor[k] > NO_FLOOR) then
          shift := floor[k] - spots[k][2];
        SetLength(centers, n);
        for k := 0 to n - 1 do
        begin
          centers[k] := spots[first + k];
          centers[k][2] := centers[k][2] + shift * (last - first - k) / Max(1, last - first + 1);
        end;
        ScanGround(centers);
        for k := 0 to n - 1 do
          if GroundAt(centers[k][0], centers[k][1], z) then
            floor[first + k] := z
          else
          begin
            floor[first + k] := NO_FLOOR;
            Inc(missing);
          end;
        done := first + n;
        exit(True);
      end;
end;

{ ---- El reparto ---- }

procedure TPathMaker.LoadModels;
var
  i: integer;
begin
  for i := Length(Kinds) to High(FModels) do
    FreeAndNil(FModels[i]);
  SetLength(FModels, Length(Kinds));
  for i := 0 to High(Kinds) do
  begin
    Prepare(i);
    if FModels[i] = nil then
      FModels[i] := TModelPreview.Create;
    if (FModels[i].Model = nil) or (FModels[i].ID <> Kinds[i].id) then
      FModels[i].Load(Kinds[i].id);
  end;
end;

procedure TPathMaker.LayRail(index: integer);
var
  track: array of TSpot;     // el carril entero, con su altura
  sums: array of double;     // lo recorrido hasta cada uno
  total: double;
  level: boolean;            // las distancias, en horizontal
  stops: array of double;    // lo recorrido hasta el final de cada trozo
  order, chosen: array of integer;
  lens: array of double;
  used: integer;             // piezas puestas, para seguir el orden de un tramo a otro
  placed: integer;           // lo mismo, de una en una

  // Donde el suelo no se sabe, la diferencia de los de los lados que si.
  procedure Collect;
  var
    i, k, a, b, count: integer;
    known: array of double;
    dirs: array of TSpot;
    last: array of integer;    // de cada trozo, su ultimo punto
    along: double;
  begin
    count := 0;
    for i := 0 to High(FRails[index]) do
      Inc(count, Length(FRails[index][i].spots));
    SetLength(track, count);
    SetLength(dirs, count);
    SetLength(known, count);
    count := 0;
    SetLength(last, Length(FRails[index]));
    SetLength(stops, Length(last));
    for i := 0 to High(FRails[index]) do
      with FRails[index][i] do
      begin
        last[i] := count + High(spots) - Ord(i > 0);
        for k := Ord(i > 0) to High(spots) do     // el primero es el ultimo del trozo anterior
        begin
          track[count] := spots[k];
          dirs[count]  := ways[k];
          known[count] := NO_FLOOR;
          if Options.ground and (k < done) and (floor[k] > NO_FLOOR) then
            known[count] := floor[k] - spots[k][2];
          Inc(count);
        end;
      end;
    SetLength(track, count);
    if Options.ground then
    begin
      a := -1;       // el ultimo que se sabe
      i := 0;
      while i < count do
      begin
        if known[i] > NO_FLOOR then
        begin
          a := i;
          Inc(i);
          continue;
        end;
        b := i;      // el siguiente
        while (b < count) and (known[b] <= NO_FLOOR) do
          Inc(b);
        for k := i to b - 1 do
          if (a < 0) and (b = count) then
            known[k] := 0
          else if a < 0 then
            known[k] := known[b]
          else if b = count then
            known[k] := known[a]
          else
            known[k] := known[a] + (known[b] - known[a]) * (k - a) / (b - a);
        i := b;
      end;
      for i := 0 to count - 1 do
        track[i][2] := track[i][2] + known[i];
    end;

    // por dentro de una curva mas cerrada que side, el carril iria hacia atras: se corta ahi
    k := 0;
    a := 0;
    for i := 1 to count - 1 do
    begin
      while last[a] < i do
      begin
        last[a] := k;
        Inc(a);
      end;
      along := (track[i][0] - track[k][0]) * dirs[i][0] + (track[i][1] - track[k][1]) * dirs[i][1];
      if (Options.side <> 0) and (along <= 0) then
        continue;
      Inc(k);
      track[k] := track[i];
    end;
    last[a] := k;
    SetLength(track, k + 1);
    SetLength(sums, k + 1);
    sums[0] := 0;
    for i := 1 to k do
      sums[i] := sums[i - 1] + Away(track[i - 1], track[i], level);
    total := sums[k];
    for i := 0 to High(stops) do
      stops[i] := sums[last[i]];
  end;

  // El punto a esa distancia del principio; fuera del carril sigue recto.
  function At(s: double): TSpot;
  var
    low, high_, middle: integer;
  begin
    low   := 0;
    high_ := High(track) - 1;
    while low < high_ do
    begin
      middle := (low + high_ + 1) div 2;
      if sums[middle] <= s then
        low := middle
      else
        high_ := middle - 1;
    end;
    while (low > 0) and (sums[low + 1] - sums[low] < 1E-9) do
      Dec(low);
    Result := Between(track[low], track[low + 1], (s - sums[low]) / Max(1E-9, sums[low + 1] - sums[low]));
  end;

  { El primer sitio, desde ese, que esta a esa distancia en linea recta: donde acaba una pieza
    que empieza en s. hint: el trozo por el que se va, para no buscarlo cada vez. }
  function Reach(s, distance: double; var hint: integer): double;
  var
    from, a, d: TSpot;
    i, k: integer;
    qa, qb, qc, t, root: double;
  begin
    from := At(s);
    i := hint;
    while (i > 0) and (sums[i] > s) do
      Dec(i);
    while (i < High(track) - 1) and (sums[i + 1] <= s) do
      Inc(i);
    while (i < High(track) - 1) and (Away(track[i + 1], from, level) < distance) do
      Inc(i);
    hint := i;
    a := track[i];
    for k := 0 to 2 do
      d[k] := track[i + 1][k] - a[k];
    if level then
    begin
      d[2]    := 0;
      from[2] := a[2];
    end;
    qa := Sqr(d[0]) + Sqr(d[1]) + Sqr(d[2]);
    qb := 2 * (d[0] * (a[0] - from[0]) + d[1] * (a[1] - from[1]) + d[2] * (a[2] - from[2]));
    qc := Sqr(a[0] - from[0]) + Sqr(a[1] - from[1]) + Sqr(a[2] - from[2]) - Sqr(distance);
    root := Max(0, qb * qb - 4 * qa * qc);
    t := (-qb + Sqrt(root)) / Max(1E-12, 2 * qa);
    Result := Max(s + distance * 0.01, sums[i] + t * (sums[i + 1] - sums[i]));
  end;

  // Hacia que lado de la pieza va el camino, en grados: 0 es su X, 90 su Y.
  function Heading(kind: integer): double;
  begin
    Result := 0;
    if Options.fit and (FModels[kind].Size(1) > FModels[kind].Size(0)) then
      Result := 90;
    Result := Result - Options.turn - Kinds[kind].face.turn;
  end;

  // Lo que ocupa a lo largo del camino. Si no gira con el, lo mas que puede ocupar.
  function LengthOf(kind: integer): double;
  var
    a: double;
  begin
    if Kinds[kind].face.mode <> fmPath then
      exit(Max(0.1, Max(FModels[kind].Size(0), FModels[kind].Size(1))));
    a := DegToRad(Heading(kind));
    Result := Max(0.1, Abs(Cos(a)) * FModels[kind].Size(0) + Abs(Sin(a)) * FModels[kind].Size(1));
  end;

  // El angulo de una que no gira con el camino, puesta en ese sitio. Al azar sale siempre el
  // mismo para la misma: si no, al mover un punto cambiarian todas.
  function FreeAngle(kind: integer; const place: TSpot): double;
  var
    mix: QWord;
    i: integer;
  begin
    with Kinds[kind].face do
    begin
      Result := turn;
      if (mode = fmPoint) and (Hypot(target[0] - place[0], target[1] - place[1]) > 0.001) then
        Result := turn - RadToDeg(ArcTan2(target[0] - place[0], target[1] - place[1]))    // su lado Y
      else if mode = fmRandom then
      begin
        mix := QWord(placed + 1) * 7919 + QWord(index) * 104729 + QWord(Abs(seed) mod 100000) * 1299709;
        for i := 1 to 4 do     // el xor: solo con cuentas, saldrian todos a la misma distancia
          mix := ((mix xor (mix shr 13)) * 48271 + 11) mod 2147483647;
        Result := (mix mod 3600) / 10;
      end;
    end;
    while Result > 180 do
      Result := Result - 360;
    while Result <= -180 do
      Result := Result + 360;
  end;

  // Pone una mirando de a hacia b, en place. centered: su centro, y no su origen, va ahi. Las
  // que no giran con el camino van derechas y con su origen, como el tronco de un arbol.
  procedure Put(kind: integer; const a, b, place: TSpot; centered: boolean);
  var
    way, left_: TVec;
    sides: TAxes;
    len, angle, across, along: double;
    k: integer;
    piece: TPathPiece;
  begin
    if Length(Pieces) >= MAX_PIECES then
    begin
      TooMany := True;
      exit;
    end;
    piece.kind := kind;
    for k := 0 to 2 do
      piece.angles[k] := 0;
    angle := DegToRad(Heading(kind));
    if Kinds[kind].face.mode <> fmPath then
    begin
      piece.angles[2] := FreeAngle(kind, place);
      sides    := AxesOf(0, 0, piece.angles[2]);
      centered := False;
    end
    else if Options.follow then
    begin
      if index = 1 then
        angle := angle + Pi;       // al otro lado miran al reves: las dos filas, hacia el camino
      for k := 0 to 2 do
        way[k] := b[k] - a[k];
      if Options.lean = False then
        way[2] := 0;
      len := Sqrt(Sqr(way[0]) + Sqr(way[1]));
      if len < 1E-6 then
      begin
        way[0] := 1;
        way[1] := 0;
        way[2] := 0;
        len    := 1;
      end;
      left_[0] := -way[1] / len;
      left_[1] := way[0] / len;
      left_[2] := 0;
      len := Sqrt(Sqr(len) + Sqr(way[2]));
      for k := 0 to 2 do
      begin
        sides[0][k] := Cos(angle) * way[k] / len - Sin(angle) * left_[k];
        sides[1][k] := Sin(angle) * way[k] / len + Cos(angle) * left_[k];
      end;
      sides[2][0] := sides[0][1] * sides[1][2] - sides[0][2] * sides[1][1];
      sides[2][1] := sides[0][2] * sides[1][0] - sides[0][0] * sides[1][2];
      sides[2][2] := sides[0][0] * sides[1][1] - sides[0][1] * sides[1][0];
      AnglesOf(sides, piece.angles[0], piece.angles[1], piece.angles[2]);
    end
    else
    begin
      piece.angles[2] := Options.turn + Kinds[kind].face.turn;
      sides := AxesOf(0, 0, piece.angles[2]);
    end;
    across := 0;
    along  := 0;
    if centered then
    begin
      along  := FModels[kind].Center(0);
      across := FModels[kind].Center(1);
      if Options.fit = False then     // solo a lo largo
      begin
        len    := along * Cos(angle) + across * Sin(angle);
        along  := len * Cos(angle);
        across := len * Sin(angle);
      end;
    end;
    for k := 0 to 2 do
      piece.place[k] := place[k] - sides[0][k] * along - sides[1][k] * across + sides[2][k] * Kinds[kind].base;
    piece.place[2] := piece.place[2] + Options.height;
    Inc(placed);
    SetLength(Pieces, Length(Pieces) + 1);
    Pieces[High(Pieces)] := piece;
  end;

  // Donde acabaria la ultima, desde ahi, con ese hueco entre una y otra.
  function EndWith(from, gap: double): double;
  var
    i, hint: integer;
  begin
    Result := from;
    hint   := 0;
    for i := 0 to High(chosen) do
    begin
      Result := Reach(Result, lens[i], hint);
      if i < High(chosen) then
        Result := Result + gap;
    end;
  end;

  // Una detras de otra, desde un punto del recorrido hasta otro.
  procedure Joined(from, to_: double);
  const
    TOO_SHORT = 0.3;    // de una pieza: en un tramo menor no se pone
  var
    i, hint: integer;
    s, e, sum, size, gap, low, high_: double;
    middle: TSpot;
  begin
    chosen := nil;
    lens   := nil;
    if (to_ - from < CLOSEST) or ((to_ - from < total - CLOSEST) and
      (to_ - from < TOO_SHORT * LengthOf(order[used mod Length(order)]))) then
      exit;
    // cuantas caben
    sum  := from;
    hint := 0;
    repeat
      i    := order[(used + Length(chosen)) mod Length(order)];
      size := LengthOf(i);
      if chosen <> nil then
      begin
        if Options.fit = False then
        begin
          if Reach(sum + Options.gap, size, hint) > to_ + 0.02 then
            break;
        end
        else if (Options.gap > 0) and (sum + (Options.gap + size) / 2 > to_) then
          break
        else if (Options.gap <= 0) and (sum > to_ - OVERLAP * size) then
          break;
        sum := sum + Options.gap;
      end;
      SetLength(chosen, Length(chosen) + 1);
      SetLength(lens, Length(chosen));
      chosen[High(chosen)] := i;
      lens[High(lens)]     := size;
      e := Reach(Max(from, sum), size, hint);
      if e <= sum - Options.gap + 0.01 then      // un hueco negativo mas grande que la pieza
        break;
      sum := e;
    until (Length(chosen) + Length(Pieces) > MAX_PIECES) or (sum >= to_ + 100);

    // con fit, el hueco que haga falta para acabar justo; una sola se pone en medio
    gap := Options.gap;
    if Options.fit and (Length(chosen) > 1) then
    begin
      low   := -MinValue(lens) * 0.95;
      high_ := Max(gap, 0) + MaxValue(lens);
      for i := 1 to 30 do
      begin
        gap := (low + high_) / 2;
        if EndWith(from, gap) > to_ then
          high_ := gap
        else
          low := gap;
      end;
    end;

    s    := from;
    hint := 0;
    if Options.fit and (Length(chosen) = 1) then
      s := (from + to_ - lens[0]) / 2;
    for i := 0 to High(chosen) do
    begin
      e := Reach(s, lens[i], hint);
      middle := Between(At(s), At(e), 0.5);
      if Options.lean = False then
        middle[2] := At((s + e) / 2)[2];
      Put(chosen[i], At(s), At(e), middle, True);
      s := e + gap;
    end;
    Inc(used, Length(chosen));
  end;

  procedure Spread;
  var
    i, count, kind: integer;
    step, s, half: double;
  begin
    if Options.spacing = psAmount then
    begin
      count := Options.amount;
      step  := total / Max(1, count - 1);
    end
    else
    begin
      step  := Options.every;
      count := Floor(Min(1E6, total / step + 1E-6)) + 1;
      if Options.fit then
      begin
        count := Max(1, Round(Min(1E6, total / step))) + 1;
        step  := total / (count - 1);
      end;
    end;
    for i := 0 to Min(count, MAX_PIECES + 1) - 1 do
    begin
      s := i * step;
      if count = 1 then
        s := total / 2;
      if (Options.spacing = psEvery) and (Options.fit = False) and (count = 1) then
        s := 0;
      kind := order[i mod Length(order)];
      half := EnsureRange(LengthOf(kind) / 2, 0.25, 5);
      Put(kind, At(s - half), At(s + half), At(s), False);
    end;
  end;

var
  i, k: integer;
begin
  for i := 0 to High(Kinds) do
    if FModels[i].Model <> nil then
      for k := 1 to Kinds[i].amount do
      begin
        SetLength(order, Length(order) + 1);
        order[High(order)] := i;
      end;
  if order = nil then
    exit;
  level := (Options.lean = False) or (Options.follow = False);
  Collect;
  if (Length(track) < 2) or (total < CLOSEST) then
    exit;
  used   := 0;
  placed := 0;
  if Options.spacing <> psJoined then
    Spread
  else if Options.fit and (Options.curve = False) then
    for i := 0 to High(stops) do      // cada recta por su lado: asi llegan a las esquinas
      if i = 0 then
        Joined(0, stops[0])
      else
        Joined(stops[i - 1], stops[i])
  else
    Joined(0, total);
end;

procedure TPathMaker.Lay;
var
  r: integer;
begin
  Pieces  := nil;
  TooMany := False;
  LoadModels;
  for r := 0 to High(FRails) do
    if FRails[r] <> nil then
      LayRail(r);
end;

// Todo al dia, tarde lo que tarde.
procedure TPathMaker.Finish;
begin
  SetRails;
  while ScanSome do ;
  Lay;
  FDirty := False;
end;

procedure TPathMaker.Update;
var
  start, now_: QWord;
  x, y, r, i: integer;
  more: boolean;
begin
  if (FOpen = False) or (Length(city.IPL) = 0) then
    exit;
  now_ := GetTickCount64;
  if (FDrag >= 0) and (gcp = False) and MouseSpot(x, y) and ((x <> FMouse.X) or (y <> FMouse.Y)) and (now_ <> FTime) then
  begin
    FMouse := Point(x, y);
    FTime  := now_;
    if Ready_ and FindHit(x, y) then
    begin
      Points[FDrag] := FHit;
      FDirty := True;
    end;
  end;

  // lo que no tenia suelo, otra vez
  if (now_ > FRetry) and (FDirty = False) then
  begin
    FRetry := now_ + RETRY_MS;
    for r := 0 to High(FRails) do
      for i := 0 to High(FRails[r]) do
        with FRails[r][i] do
          if (missing > 0) and (tries < RETRIES) and (done >= Length(spots)) then
          begin
            done    := 0;
            missing := 0;
            Inc(tries);
            FDirty  := True;
          end;
  end;
  if FDirty = False then
    exit;

  SetRails;
  start := GetTickCount64;
  repeat
    more := ScanSome;
  until (more = False) or (GetTickCount64 - start >= BUDGET_MS);
  if more = False then
  begin
    Lay;
    FDirty := False;
  end;
end;

{ ---- El raton y los puntos ---- }

// El punto marcado que se ve en ese sitio de la vista, o -1.
function TPathMaker.PointAt(x, y: integer): integer;
var
  proj, modl: TMatrix4d;
  viewport: TVector4i;
  sx, sy, sz, best, d: double;
  i: integer;
begin
  Result := -1;
  best   := GRAB;
  viewport[0] := 0;
  viewport[1] := 0;
  viewport[2] := GtaEditor.GlPanel.Width;
  viewport[3] := GtaEditor.GlPanel.Height;
  glGetDoublev(GL_PROJECTION_MATRIX, @proj);
  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  glLoadIdentity;
  gluLookAt(Camera.Position[0], Camera.Position[1], Camera.Position[2], Camera.View[0], Camera.View[1], Camera.View[2],
    Camera.UpVector[0], Camera.UpVector[1], Camera.UpVector[2]);
  glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
  glPopMatrix;
  for i := 0 to High(Points) do
  begin
    gluProject(Points[i][0], Points[i][1], Points[i][2], modl, proj, viewport, @sx, @sy, @sz);
    if (sz <= 0) or (sz >= 1) then
      continue;      // detras de la camara
    d := Sqrt(Sqr(sx - x) + Sqr(viewport[3] - sy - y));
    if d <= best then
    begin
      best   := d;
      Result := i;
    end;
  end;
end;

procedure TPathMaker.Press(x, y: integer);
begin
  if Ready_ = False then
  begin
    ShowToast('The graphics driver cannot mark points');
    exit;
  end;
  if FAiming >= 0 then
  begin
    if FindHit(x, y) = False then
    begin
      ShowToast('There is no ground there');
      exit;
    end;
    with Kinds[FAiming].face do
    begin
      mode   := fmPoint;
      aimed  := True;
      target := FHit;
    end;
    FAiming := -1;
    Touch;
    exit;
  end;
  FMouse := Point(x, y);
  FDrag  := PointAt(x, y);
  if FDrag >= 0 then
    exit;
  if FindHit(x, y) = False then
  begin
    ShowToast('There is no ground there');
    exit;
  end;
  if (Points <> nil) and (Away(Points[High(Points)], FHit) < CLOSEST) then
    exit;
  SetLength(Points, Length(Points) + 1);
  Points[High(Points)] := FHit;
  FDrag := High(Points);     // sin soltar todavia se puede llevar a otro sitio
  Touch;
end;

procedure TPathMaker.Release;
begin
  FDrag := -1;
end;

procedure TPathMaker.UndoPoint;
begin
  FDrag := -1;
  if Points <> nil then
    SetLength(Points, High(Points));
  Touch;
end;

procedure TPathMaker.ClearPoints;
begin
  HideOld(False);
  FEditing := nil;
  FDrag    := -1;
  Points   := nil;
  FRails   := nil;
  Pieces   := nil;
  Touch;
end;

{ ---- Crear ---- }

function Alive(item: integer): boolean;
begin
  Result := (item <= High(city.IPL[High(city.IPL)].InstObjects)) and
    city.IPL[High(city.IPL)].InstObjects[item].added and (city.IPL[High(city.IPL)].InstObjects[item].deleted = False);
end;

procedure SelectItems(const items: array of integer);
var
  i: integer;
  list: TStringList;
begin
  list := TStringList.Create;
  try
    for i := 0 to High(items) do
      if Alive(items[i]) then
      begin
        list.Add(Format('%d %d', [High(city.IPL), items[i]]));
        selitem := items[i];
      end;
    GtaEditor.lb_selection.Items.Assign(list);
    selipl := High(city.IPL);
    if list.Count = 0 then
    begin
      selipl  := 0;
      selitem := 0;
    end
    else
      GtaEditor.refreshselectedobjectineditors;
  finally
    list.Free;
  end;
end;

procedure TPathMaker.RemovePieces(path: TMadePath);
var
  i, L: integer;
begin
  L := High(city.IPL);
  for i := 0 to High(path.items) do
    if Alive(path.items[i]) then
    begin
      GtaEditor.makeundo(L, path.items[i], 1, 'deleted object');
      city.IPL[L].InstObjects[path.items[i]].deleted := True;
    end;
  GtaEditor.mapedited;
end;

// 'Path 1', 'Path 2'... el primero que no tenga otro camino ni otro grupo.
function FreePathName: string;
var
  i, n: integer;
  used: boolean;
begin
  n := 0;
  repeat
    Inc(n);
    Result := Format('Path %d', [n]);
    used   := False;
    for i := 0 to High(Paths) do
      used := used or (PathAlive(Paths[i]) and SameText(PathName(Paths[i]), Result));
    for i := 0 to High(Groups) do
      used := used or (LiveGroup(i + 1) and SameText(Groups[i].name, Result));
  until used = False;
end;

procedure TPathMaker.Make;
var
  path: TMadePath;
  groupids: TGroupIds;
  i, L, id: integer;
begin
  if Length(Kinds) = 0 then
  begin
    ShowToast('First add a piece to the path');
    exit;
  end;
  if Length(Points) < 2 then
  begin
    ShowToast('Mark at least two points on the map');
    exit;
  end;
  Finish;
  if Pieces = nil then
  begin
    ShowToast('No piece fits in that path');
    exit;
  end;

  L := High(city.IPL);
  GtaEditor.makeundogroup;
  path := TMadePath.Create;
  path.options := Options;
  path.kinds   := KindsText;
  path.points  := Copy(Points);
  groupids := nil;
  if FEditing <> nil then
  begin
    path.name := FEditing.name;
    HideOld(False);
    for i := High(FEditing.items) downto 0 do
      if Alive(FEditing.items[i]) then
        groupids := city.IPL[L].InstObjects[FEditing.items[i]].groupids;    // siguen en los suyos
    RemovePieces(FEditing);
  end
  else
  begin
    CountGroups(GtaEditor.lb_selection.Items);
    path.name := FreePathName;
    if Options.grouped then
    begin
      id := NewGroup;
      RenameGroup(id, path.name);
      SetLength(groupids, 1);
      groupids[0] := id;
    end;
  end;

  SetLength(path.items, Length(Pieces));
  for i := 0 to High(Pieces) do
  begin
    with Pieces[i] do
      GtaEditor.addpainted(Kinds[kind].look, NO_GROUP, place[0], place[1], place[2], angles[0], angles[1], angles[2]);
    path.items[i] := High(city.IPL[L].InstObjects);
    city.IPL[L].InstObjects[path.items[i]].groupids := groupids;
  end;
  path.ends[0] := Pieces[0];
  path.ends[1] := Pieces[High(Pieces)];
  SetLength(Paths, Length(Paths) + 1);
  Paths[High(Paths)] := path;
  GtaEditor.makeundogroup;
  for i := High(Kinds) downto 0 do
    GtaEditor.addrecent(Kinds[i].id);

  id := Length(Pieces);
  FEditing := nil;
  ClearPoints;
  SelectItems(path.items);
  CountGroups(GtaEditor.lb_selection.Items);
  if id = 1 then
    ShowToast('1 piece in ' + PathName(path))
  else
    ShowToast(Format('%d pieces in %s', [id, PathName(path)]));
end;

{ Si el camino se ha movido o girado entero despues de crearlo, sus puntos se mueven igual: se
  mira como estan ahora el primer objeto y el ultimo respecto a como se pusieron. }
procedure MovePoints(path: TMadePath; var points: array of TSpot);
var
  old, new_: TAxes;
  from, to_, other: TSpot;
  first, last: TINST;
  i: integer;

  function Moved(const spot: TSpot): TSpot;
  var
    i, k: integer;
    part: double;
  begin
    Result := to_;
    for i := 0 to 2 do
    begin
      part := 0;
      for k := 0 to 2 do
        part := part + (spot[k] - from[k]) * old[i][k];
      for k := 0 to 2 do
        Result[k] := Result[k] + part * new_[i][k];
    end;
  end;

begin
  if (path.items = nil) or (Alive(path.items[0]) = False) or (Alive(path.items[High(path.items)]) = False) then
    exit;
  first := city.IPL[High(city.IPL)].InstObjects[path.items[0]];
  last  := city.IPL[High(city.IPL)].InstObjects[path.items[High(path.items)]];
  old   := AxesOf(path.ends[0].angles[0], path.ends[0].angles[1], path.ends[0].angles[2]);
  new_  := AxesOf(first.rux, first.ruy, first.ruz);
  from  := path.ends[0].place;
  for i := 0 to 2 do
  begin
    to_[i]   := first.Location[i];
    other[i] := last.Location[i];
  end;
  if (Away(from, to_) < 0.005) and (Away(path.ends[1].place, other) < 0.005) then
    exit;
  if Away(Moved(path.ends[1].place), other) > 0.1 then
    exit;      // no se han movido juntos
  for i := 0 to High(points) do
    points[i] := Moved(points[i]);
end;

procedure TPathMaker.Edit(path: TMadePath);
var
  all: array of TSpot;    // los puntos y, de cada pieza, su target y dos que dan su angulo
  i, count: integer;
  angle: double;
begin
  FAiming := -1;
  ClearPoints;
  SelectItems([]);
  Clear;
  ReadKinds(path.kinds);
  RemoveMissing;
  Options  := path.options;
  count := Length(path.points);
  SetLength(all, count + 3 * Length(Kinds));
  for i := 0 to count - 1 do
    all[i] := path.points[i];
  for i := 0 to High(Kinds) do
  begin
    all[count + 3 * i]     := Kinds[i].face.target;
    all[count + 3 * i + 1] := path.points[0];
    all[count + 3 * i + 2] := path.points[0];
    angle := DegToRad(Kinds[i].face.turn);
    all[count + 3 * i + 2][0] := path.points[0][0] + 10 * Cos(angle);
    all[count + 3 * i + 2][1] := path.points[0][1] + 10 * Sin(angle);
  end;
  MovePoints(path, all);
  SetLength(Points, count);
  for i := 0 to count - 1 do
    Points[i] := all[i];
  for i := 0 to High(Kinds) do
    with Kinds[i].face do
    begin
      target := all[count + 3 * i];
      if mode <> fmFixed then
        continue;
      angle := RadToDeg(ArcTan2(all[count + 3 * i + 2][1] - all[count + 3 * i + 1][1], all[count + 3 * i + 2][0] - all[count + 3 * i + 1][0]));
      if Abs(Sin(DegToRad(angle - turn) / 2)) > 1E-5 then     // si no se ha girado, el que se escribio
        turn := angle;
    end;
  FEditing := path;
  HideOld(FOpen);
  Touch;
end;

procedure TPathMaker.DeletePath(path: TMadePath);
var
  name: string;
begin
  if path = FEditing then
    ClearPoints;
  name := PathName(path);
  SelectItems([]);
  GtaEditor.makeundogroup;
  RemovePieces(path);
  GtaEditor.makeundogroup;
  ShowToast('Deleted ' + name);
end;

procedure TPathMaker.ShowPath(path: TMadePath);
var
  i, k: integer;
  low, high_: TSpot;
  inst: TINST;
begin
  SelectItems(path.items);
  for k := 0 to 2 do
  begin
    low[k]   := 1E9;
    high_[k] := -1E9;
  end;
  for i := 0 to High(path.items) do
    if Alive(path.items[i]) then
    begin
      inst := city.IPL[High(city.IPL)].InstObjects[path.items[i]];
      for k := 0 to 2 do
      begin
        low[k]   := Min(low[k], inst.Location[k]);
        high_[k] := Max(high_[k], inst.Location[k]);
      end;
    end;
  if low[0] <= high_[0] then
    GtaEditor.lookat((low[0] + high_[0]) / 2, (low[1] + high_[1]) / 2, (low[2] + high_[2]) / 2,
      EnsureRange(8 + Away(low, high_), 10, 200));
end;

procedure TPathMaker.LeaveMap;
begin
  ClearPoints;
  ClearPaths;
end;

{ ---- Los ajustes, en texto ---- }

function OptionsText(const o: TPathOptions): string;

  function Yes(value: boolean): string;
  begin
    Result := ',' + IntToStr(Ord(value));
  end;

begin
  Result := Format('%d,%.3f,%.3f,%d,%.3f,%.3f,%.3f', [Ord(o.spacing), o.gap, o.every, o.amount, o.height, o.turn, o.side], Dots) +
    Yes(o.follow) + Yes(o.lean) + Yes(o.both) + Yes(o.ground) + Yes(o.fit) + Yes(o.curve) + Yes(o.grouped);
end;

function Numbers(const text: string; out values: TDoubleDynArray): integer;
var
  parts: TStringList;
  i: integer;
begin
  parts := TStringList.Create;
  try
    parts.StrictDelimiter := True;
    parts.Delimiter       := ',';
    parts.DelimitedText   := text;
    SetLength(values, parts.Count);
    for i := 0 to parts.Count - 1 do
    begin
      values[i] := StrToFloatDef(parts[i], 0, Dots);
      if IsNan(values[i]) or (Abs(values[i]) > 1E6) then
        values[i] := 0;
    end;
    Result := parts.Count;
  finally
    parts.Free;
  end;
end;

procedure LimitOptions(var o: TPathOptions);
begin
  o.gap    := EnsureRange(o.gap, -100, 1000);
  o.every  := EnsureRange(o.every, 0.1, 1000);
  o.amount := EnsureRange(o.amount, 1, MAX_PIECES);
  o.height := EnsureRange(o.height, -1000, 1000);
  o.turn   := EnsureRange(o.turn, -360, 360);
  o.side   := EnsureRange(o.side, -500, 500);
end;

function ReadOptions(const text: string; var o: TPathOptions): boolean;
var
  v: TDoubleDynArray;
begin
  Result := Numbers(text, v) = 14;
  if Result = False then
    exit;
  o.spacing := TPathSpacing(EnsureRange(Round(v[0]), 0, Ord(High(TPathSpacing))));
  o.gap     := v[1];
  o.every   := v[2];
  o.amount  := Round(v[3]);
  o.height  := v[4];
  o.turn    := v[5];
  o.side    := v[6];
  o.follow  := v[7] <> 0;
  o.lean    := v[8] <> 0;
  o.both    := v[9] <> 0;
  o.ground  := v[10] <> 0;
  o.fit     := v[11] <> 0;
  o.curve   := v[12] <> 0;
  o.grouped := v[13] <> 0;
  LimitOptions(o);
end;

function TPathMaker.SettingsText: string;
begin
  Result := OptionsText(Options) + SEPARATOR + KindsText;
end;

procedure TPathMaker.ReadSettings(const text: string);
var
  gap: integer;
begin
  gap := Pos(SEPARATOR, text);
  if (gap = 0) or (ReadOptions(Copy(text, 1, gap - 1), Options) = False) then
    exit;
  Clear;
  ReadKinds(Copy(text, gap + Length(SEPARATOR), MaxInt));
end;

{ ---- Los caminos del mapa ---- }

function PathCount(path: TMadePath): integer;
var
  i: integer;
begin
  Result := 0;
  for i := 0 to High(path.items) do
    Inc(Result, Ord(Alive(path.items[i])));
end;

function PathAlive(path: TMadePath): boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to High(path.items) do
    if Alive(path.items[i]) then
      exit(True);
end;

function LivePaths: integer;
var
  i: integer;
begin
  Result := 0;
  for i := 0 to High(Paths) do
    Inc(Result, Ord(PathAlive(Paths[i])));
end;

// El de su grupo, si hay uno solo para el.
function PathName(path: TMadePath): string;
var
  i, k, count: integer;
  ids: TGroupIds;
begin
  Result := path.name;
  count  := PathCount(path);
  for i := 0 to High(path.items) do
    if Alive(path.items[i]) then
    begin
      ids := city.IPL[High(city.IPL)].InstObjects[path.items[i]].groupids;
      for k := 0 to High(ids) do
        if LiveGroup(ids[k]) and (Groups[ids[k] - 1].count = count) then
          exit(Groups[ids[k] - 1].name);
      exit;
    end;
end;

procedure ClearPaths;
var
  i: integer;
begin
  for i := 0 to High(Paths) do
    Paths[i].Free;
  Paths := nil;
end;

// Los objetos se dicen por su orden entre los creados del archivo: '0-28,31'.
function PathLines: string;
var
  order, places: array of integer;
  i, k, n, from: integer;
  text: string;

  function PieceText(const piece: TPathPiece): string;
  begin
    Result := Format('%.3f,%.3f,%.3f,%.4f,%.4f,%.4f', [piece.place[0], piece.place[1], piece.place[2],
      piece.angles[0], piece.angles[1], piece.angles[2]], Dots);
  end;

begin
  Result := '';
  if LivePaths = 0 then
    exit;
  with city.IPL[High(city.IPL)] do
  begin
    SetLength(order, Length(InstObjects));
    n := 0;
    for i := 0 to High(InstObjects) do
    begin
      order[i] := n;
      Inc(n, Ord(Alive(i) and (IsRawPos(InstObjects[i]) = False)));
    end;
  end;
  for i := 0 to High(Paths) do
  begin
    if PathAlive(Paths[i]) = False then
      continue;
    with Paths[i] do
    begin
      text := '';
      for k := 0 to High(points) do
        text := text + Format('%.3f,%.3f,%.3f,', [points[k][0], points[k][1], points[k][2]], Dots);
      SetLength(text, Length(text) - 1);
      Result := Result + LINE_START + StringReplace(name, '|', '/', [rfReplaceAll]) + SEPARATOR + OptionsText(options) + SEPARATOR +
        text + SEPARATOR + PieceText(ends[0]) + ',' + PieceText(ends[1]) + SEPARATOR;
      places := nil;
      for k := 0 to High(items) do
        if Alive(items[k]) then
        begin
          SetLength(places, Length(places) + 1);
          places[High(places)] := order[items[k]];
        end;
      text := '';
      k    := 0;
      while k <= High(places) do
      begin
        from := k;
        while (k < High(places)) and (places[k + 1] = places[k] + 1) do
          Inc(k);
        if text <> '' then
          text := text + ',';
        text := text + IntToStr(places[from]);
        if k > from then
          text := text + '-' + IntToStr(places[k]);
        Inc(k);
      end;
      Result := Result + text + SEPARATOR + kinds + LineEnding;
    end;
  end;
end;

var
  importing: TStringList;
  importbase: integer;

procedure BeginPathImport(lines: TStrings);
var
  i: integer;
begin
  importing.Clear;
  for i := 0 to lines.Count - 1 do
    if Copy(lines[i], 1, Length(LINE_START)) = LINE_START then
      importing.Add(Copy(TrimRight(lines[i]), Length(LINE_START) + 1, MaxInt));
  importbase := Length(city.IPL[High(city.IPL)].InstObjects);
end;

procedure EndPathImport;
var
  created: array of integer;
  line: string;
  fields: array[0..4] of string;
  i, k, n, gap: integer;
  v: TDoubleDynArray;
  path: TMadePath;
  good: boolean;

  procedure ReadItems(text: string);
  var
    n, gap, first, last: integer;
    part: string;
  begin
    text := text + ',';
    while text <> '' do
    begin
      part := Copy(text, 1, Pos(',', text) - 1);
      Delete(text, 1, Pos(',', text));
      gap   := Pos('-', part);
      first := StrToIntDef(part, -1);
      last  := first;
      if gap > 1 then
      begin
        first := StrToIntDef(Copy(part, 1, gap - 1), -1);
        last  := StrToIntDef(Copy(part, gap + 1, MaxInt), -1);
      end;
      if first < 0 then
        continue;
      for n := first to Min(last, High(created)) do
        // si se ha tocado el archivo a mano puede ser otro objeto
        if Pos(Format(';%d:', [city.IPL[High(city.IPL)].InstObjects[created[n]].id]), ';' + path.kinds) > 0 then
        begin
          SetLength(path.items, Length(path.items) + 1);
          path.items[High(path.items)] := created[n];
        end;
    end;
  end;

begin
  if importing.Count = 0 then
    exit;
  with city.IPL[High(city.IPL)] do
    for i := importbase to High(InstObjects) do
      if Alive(i) and (IsRawPos(InstObjects[i]) = False) then
      begin
        SetLength(created, Length(created) + 1);
        created[High(created)] := i;
      end;
  for i := 0 to importing.Count - 1 do
  begin
    line := importing[i];
    good := True;
    for k := 0 to High(fields) do
    begin
      gap  := Pos(SEPARATOR, line);
      good := good and (gap > 0);
      fields[k] := Copy(line, 1, gap - 1);
      Delete(line, 1, gap + Length(SEPARATOR) - 1);
    end;
    if good = False then
      continue;
    path := TMadePath.Create;
    path.name  := Trim(fields[0]);
    path.kinds := line;
    good := ReadOptions(fields[1], path.options);
    SetLength(path.points, Numbers(fields[2], v) div 3);
    for k := 0 to High(path.points) do
      for n := 0 to 2 do
        path.points[k][n] := v[k * 3 + n];
    good := good and (Length(path.points) >= 2) and (Numbers(fields[3], v) = 12);
    if good then
    begin
      for k := 0 to 1 do
        for n := 0 to 2 do
        begin
          path.ends[k].place[n]  := v[k * 6 + n];
          path.ends[k].angles[n] := v[k * 6 + 3 + n];
        end;
      ReadItems(fields[4]);
    end;
    if (good = False) or (path.items = nil) then
    begin
      path.Free;
      continue;
    end;
    SetLength(Paths, Length(Paths) + 1);
    Paths[High(Paths)] := path;
  end;
  importing.Clear;
end;

{ ---- Dibujo ---- }

procedure TPathMaker.Draw;
const
  FACES: array[0..5, 0..3] of integer = ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3));
  LIGHT = 0.7;
var
  i, k, n: integer;
  sides: TAxes;
  m: TMatrix4f;
  corner: array[0..7] of TVector3f;
  line: TRail;
begin
  if FOpen = False then
    exit;
  if (Pieces <> nil) and (Points <> nil) then
  begin
    for i := 0 to High(Pieces) do
    begin
      if (Abs(Pieces[i].place[0] - Camera.Position[0]) > GtaEditor.drawdistance.Position) or
        (Abs(Pieces[i].place[1] - Camera.Position[1]) > GtaEditor.drawdistance.Position) or
        (Pieces[i].kind > High(FModels)) or (FModels[Pieces[i].kind].Model = nil) then
        continue;
      sides := AxesOf(Pieces[i].angles[0], Pieces[i].angles[1], Pieces[i].angles[2]);
      for k := 0 to 2 do
      begin
        for n := 0 to 2 do
          m[k][n] := sides[k][n];
        m[k][3] := 0;
        m[3][k] := Pieces[i].place[k];
      end;
      m[3][3] := 1;
      glPushMatrix;
      glMultMatrixf(@m);
      with FModels[Pieces[i].kind] do
      begin
        DrawInScene(Kinds[Pieces[i].kind].look.newmaterials, LIGHT);
        for k := 0 to 7 do
        begin
          corner[k][0] := IfThen(k and 1 = 0, BoxMin[0] - 0.01, BoxMax[0] + 0.01);
          corner[k][1] := IfThen(k and 2 = 0, BoxMin[1] - 0.01, BoxMax[1] + 0.01);
          corner[k][2] := IfThen(k and 4 = 0, BoxMin[2] - 0.01, BoxMax[2] + 0.01);
        end;
      end;
      // en azul, que se note que aun no esta puesta
      glPushAttrib(GL_ALL_ATTRIB_BITS);
      glDisable(GL_LIGHTING);
      glDisable(GL_TEXTURE_2D);
      glDisable(GL_CULL_FACE);
      glDisable(GL_ALPHA_TEST);
      glDisable(GL_FOG);
      glEnable(GL_BLEND);
      glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
      glDepthMask(False);
      glColor4f(0.35, 0.65, 1, 0.22);
      glBegin(GL_QUADS);
      for k := 0 to 5 do
        for n := 0 to 3 do
          glVertex3fv(@corner[FACES[k][n]]);
      glEnd;
      glPopAttrib;
      glPopMatrix;
    end;
  end;

  if Points = nil then
    exit;
  line := BuildLine;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_DEPTH_TEST);
  glDisable(GL_LIGHTING);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_FOG);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glEnable(GL_LINE_SMOOTH);
  glEnable(GL_POINT_SMOOTH);
  glLineWidth(2.5);
  glColor4f(1, 0.85, 0.1, 0.9);
  glBegin(GL_LINE_STRIP);
  for i := 0 to High(line) do
    for k := 0 to High(line[i].spots) do
      glVertex3f(line[i].spots[k][0], line[i].spots[k][1], line[i].spots[k][2] + 0.05);
  glEnd;
  // a donde miran las que miran a un punto
  glColor4f(1, 0.45, 0.2, 1);
  for i := 0 to High(Kinds) do
    if Kinds[i].face.mode = fmPoint then
    begin
      glPointSize(14);
      glBegin(GL_POINTS);
      glVertex3f(Kinds[i].face.target[0], Kinds[i].face.target[1], Kinds[i].face.target[2] + 0.05);
      glEnd;
    end;
  glColor4f(1, 0.85, 0.1, 0.9);
  for i := 0 to High(Points) do
  begin
    glPointSize(IfThen(i = FDrag, 14, 10));
    glBegin(GL_POINTS);
    glVertex3f(Points[i][0], Points[i][1], Points[i][2] + 0.05);
    glEnd;
  end;
  glPopAttrib;
end;

initialization
  importing := TStringList.Create;
  PathMaker := TPathMaker.Create;

finalization
  PathMaker.Free;
  importing.Free;

end.
