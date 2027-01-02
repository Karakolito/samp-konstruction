{ El pincel: coloca muchos objetos de una vez, repartidos en un circulo que sigue al raton por
  el suelo. Lo abre el panel "Brush" (u_brushpanel), que cambia lo que hay aqui:

    Painter.Kinds       los objetos y cuantos de cada uno van en un circulo entero. En look va lo
                        demas que se copia al pintarlos: texturas, colores, nota, si es estatico
                        y distancia. Tras cambiarlo hay que llamar a Changed
    Painter.Strength    que parte de esas cantidades se pone, en %
    Painter.Radius      del circulo, en unidades del juego
    Painter.Group       en que grupo va lo pintado: NO_GROUP, NEW_GROUP o su numero. Con
                        NEW_GROUP lo crea el primer trazo, y los siguientes van al mismo.
                        Cada objeto puede tener el suyo (Kinds[].group); con SAME_GROUP, este
    Painter.KeepAdding  con el boton apretado se siguen poniendo objetos donde esta el circulo,
                        Painter.Rate por segundo (KeepPlacing)

  Y desde el editor:
    Painter.Update      en cada imagen, antes de dibujar la escena
    Painter.Draw        con la escena ya dibujada
    Painter.Press       al pulsar el raton en la vista; Release, al soltarlo

  SaveTo y LoadFrom escriben y leen un pincel entero, para guardarlo: ver u_savedbrushes, que
  tiene un TObjectBrush por cada uno.

  Un trazo es todo lo que se pinta sin soltar el raton, y se deshace de una vez. En un mismo
  trazo no se pinta dos veces el mismo sitio: la cantidad por circulo sale igual al arrastrar
  despacio que deprisa. Otro trazo encima si suma, y lo de KeepAdding tambien.

  La altura del suelo sale de dibujar los alrededores desde arriba (FindGround). Lo que tiene
  el pincel no cuenta como suelo: un arbol no se pone encima de otro. Solo vale el suelo al que
  se llega desde el centro sin saltos, asi que no cae nada en los tejados de al lado. }
unit u_brush;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Types, Math, Graphics, Controls, OpenGL12, VectorTypes, CameraClass, u_objfinder, u_Objects;

const
  MIN_RADIUS = 1;
  MAX_RADIUS = 200;
  MAX_AMOUNT = 200;    // de un objeto, en un circulo
  MAX_KINDS  = 24;
  MAX_RATE   = 50;     // objetos por segundo
  NO_GROUP   = 0;
  NEW_GROUP  = -1;
  SAME_GROUP = -2;     // solo de un objeto: el del pincel

type
  // Hacia donde mira una pieza de un camino: con el camino, siempre igual, a un punto, o al azar.
  TFaceMode = (fmPath, fmFixed, fmPoint, fmRandom);

  TSpot = array[0..2] of double;

  TFacing = record
    mode: TFaceMode;
    turn: double;            // grados: de mas, o con fmFixed, los que son
    aimed: boolean;          // target ya se ha marcado
    target: TSpot;           // con fmPoint
    seed: integer;           // con fmRandom: otro numero, otros angulos
  end;

  TBrushKind = record
    id, amount: integer;
    look: TINST;             // como son los que se pintan; no esta en el mapa
    group: integer;          // el suyo, o SAME_GROUP
    base: single;            // lo que hay que subirlo para que se apoye en el suelo
    image: Graphics.TBitmap; // miniatura, o nil
    ready: boolean;          // ya se han mirado las dos cosas
    carry: double;           // lo que falta para el siguiente
    used: integer;           // puestos en este trazo
    face: TFacing;           // solo en los caminos: ver u_path
  end;

  // Una lista de objetos para poner en el mapa y lo que hace falta para ponerlos en el suelo.
  // Lo comun del pincel y de los caminos (u_path).
  TObjectKit = class
  protected
    FFine: boolean;                   // alturas con mas detalle
    FCanvas: THiddenCanvas;
    FFailed: boolean;
    FHit: TSpot;                      // lo que hay bajo el raton: FindHit
    FScanned: double;                 // radio con que se hizo el mapa de alturas; 0, no hay
    FScanTime: QWord;                 // y cuando
    FSide: integer;
    FHeights: array of single;        // de FSide x FSide, desde FLeft, FBottom
    FLeft, FBottom, FCell: double;
    function Ready_: boolean;
    function MouseSpot(out x, y: integer): boolean;
    function FindHit(x, y: integer): boolean;
    procedure ReadLayer(cx, cy, top, bottom, half: double; var layer: array of single);
    procedure ScanGround(const centers: array of TSpot);
    procedure FindGround(const centers: array of TSpot);
    function GroundAt(x, y: double; out z: double): boolean;
    function SlopeAt(x, y: double; out normal: TSpot): boolean;
  public
    Kinds: array of TBrushKind;
    Radius: integer;                  // lo que se mira del suelo alrededor de cada punto
    AllowSame: boolean;               // se puede repetir un objeto igual
    destructor Destroy; override;
    // Con source, un objeto del mapa, se copia todo lo suyo (CopyLook). False si ya estaba igual
    // (sin AllowSame), si no cabe o si no es un objeto. El mismo puede estar varias veces si no
    // son iguales.
    function Add(id, amount: integer; group: integer = SAME_GROUP; source: TINST = nil): boolean;
    procedure Remove(index: integer);
    procedure Clear;
    procedure RemoveMissing;               // los que no estan en este juego
    procedure Changed(index: integer);     // se ha cambiado su look
    function Customized(index: integer): boolean;   // si su look tiene algo puesto
    procedure Prepare(index: integer);     // mira su modelo, si no se habia mirado
    function Skips(inst: TINST): boolean;  // no cuenta como suelo
    // Para guardarlos: 'id:cantidad;...', con ':none' o ':new' detras si tienen grupo propio y
    // '/distancia/texturas/nota y demas' si tienen algo de eso. Los grupos son de cada mapa: el
    // que tenga uno del mapa se guarda como ':new'. Antes de la '/', ':f' y su face, si la tiene.
    function KindsText: string;
    procedure ReadKinds(const text: string);
  end;

  TObjectBrush = class(TObjectKit)
  private
    FActive, FPainting, FFirst, FOnView: boolean;
    FAt: TSpot;                       // hasta donde se ha pintado
    FHasHit: boolean;
    FMouse: TPoint;                   // con que se busco FHit
    FCam: TCamera;
    FTime, FShowUntil: QWord;
    FDiscs, FPoints: array of TSpot;  // de este trazo
    FCount: integer;
    FInto: array of integer;          // los grupos a los que ha ido este trazo
    FHoldTime: QWord;                 // hasta cuando se ha contado con el boton apretado
    FHeld: double;                    // objetos que tocan desde entonces
    function Painted(x, y: double): boolean;
    procedure Dab(const center: TSpot);
    function RandomKind: integer;
    function GroupFor(kind: integer): integer;
    procedure Place(kind: integer; const center: TSpot; again: boolean = False);
    procedure Advance;
    procedure KeepPlacing;
    procedure SetActive(value: boolean);
  public
    Strength, Group, Rate: integer;
    RandomTurn, FollowSlope, KeepAdding: boolean;
    constructor Create;
    procedure Update;
    procedure Draw;
    procedure Press;
    procedure Release;
    procedure LeaveMap;               // se cierra el mapa: sus grupos ya no valen
    procedure Drop;                   // deja el trazo a medias, con lo que haya puesto
    procedure ShowSize;               // ensena el circulo un momento, aunque el raton este fuera
    procedure SaveTo(lines: TStrings);     // lineas nombre=valor
    procedure LoadFrom(lines: TStrings);   // en lugar de lo que hubiera
    property Active: boolean read FActive write SetActive;
    property Painting: boolean read FPainting;
  end;

var
  Painter: TObjectBrush;
  GroundKit: TObjectKit;     // para quien se mira el suelo en TGtaEditor.drawground

// Copia lo que tiene un objeto aparte de su modelo, su sitio y su grupo.
procedure CopyLook(source, target: TINST);

implementation

uses
  u_edit, u_gllabel, u_texviewer, u_rawpos, u_gizmo, u_groups, u_materials, u_workaxes;

const
  SIDE      = 512;       // el maximo de los dibujos desde arriba
  MIN_CELL  = 0.1;       // lo que mide en el mapa cada uno de sus pixeles, como poco
  HOVER_DIV = 60;        // y si no, el radio entre esto,
  PAINT_DIV = 120;       // o entre esto al pintar
  MARGIN    = 0.6;       // del radio: lo que se mira de mas, para poder mover el circulo
  NOTHING   = -1E9;
  STEP_PART = 0.35;      // del radio, entre dos circulos de un trazo
  FAR_JUMP  = 500;       // mas lejos que esto no se une con lo anterior
  HEADROOM  = 2.5;       // bajo techo: hasta donde se mira por encima del suelo
  EVERY_MS  = 300;       // con todo quieto, por si ha cambiado el mapa
  SCAN_MS   = 1000;      // lo que valen las alturas, por lo mismo
  THUMB     = 40;
  AIM       = 15;        // pixeles de lado que se miran bajo el raton,
  AIM_WIDE  = 121;       // y hasta cuantos si lo que hay esta cerca
  THIN      = 0.6;       // lo que tape menos que esto a cada lado (cables, postes) no cuenta
  TRIES     = 24;        // para cada objeto: puntos que se prueban
  HOLD_MS   = 300;       // apretado menos que esto es un clic
  CHOICES   = 6;         // y de los que valen, entre cuantos se elige el mas suelto

procedure CopyLook(source, target: TINST);
begin
  target.newmaterials  := source.newmaterials;
  target.note          := source.note;
  target.isstatic      := source.isstatic;
  target.draw_distance := source.draw_distance;
end;

// Con punto decimal, sea cual sea el idioma de Windows.
function Dots: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator := '.';
end;

// Lo que copia CopyLook, en un texto sin ':' antes de la ultima '/' ni ';'; y al reves.
function LookToText(look: TINST): string;
begin
  Result := Format('%0.4f/%s/%s', [look.draw_distance, MaterialsToText(look.newmaterials), ExtrasToText(look)], Dots);
end;

procedure TextToLook(const text: string; look: TINST);
var
  parts: TStringList;
begin
  parts := TStringList.Create;
  try
    parts.StrictDelimiter := True;
    parts.Delimiter       := '/';
    parts.DelimitedText   := text;
    if parts.Count < 3 then
      exit;
    look.draw_distance := Max(0, StrToFloatDef(parts[0], 0, Dots));
    look.newmaterials  := TextToMaterials(parts[1]);
    TextToExtras(parts[2], look);
    look.groupids := nil;
    look.prefab := 0;
    look.rawcar := False;
  finally
    parts.Free;
  end;
end;

constructor TObjectBrush.Create;
begin
  Radius     := 10;
  Strength   := 100;
  Rate       := 5;
  RandomTurn := True;
end;

destructor TObjectKit.Destroy;
begin
  Clear;
  inherited Destroy;    // el lienzo se va con la ventana
end;

{ ---- Los objetos ---- }

function TObjectKit.Add(id, amount: integer; group: integer = SAME_GROUP; source: TINST = nil): boolean;
var
  i: integer;
  look: TINST;
begin
  Result := False;
  if (Length(Kinds) >= MAX_KINDS) or (id < 0) or (id = SKIN_ID) or IsVehicleId(id) then
    exit;
  look       := TINST.Create;
  look.id    := id;
  look.added := True;
  look.LoadedModelIndex := -1;
  if (source <> nil) and source.added then
    CopyLook(source, look);
  for i := 0 to High(Kinds) do
    if (AllowSame = False) and (Kinds[i].id = id) and (LookToText(Kinds[i].look) = LookToText(look)) then
    begin
      look.Free;
      exit;
    end;
  SetLength(Kinds, Length(Kinds) + 1);
  FillChar(Kinds[High(Kinds)], SizeOf(TBrushKind), 0);
  Kinds[High(Kinds)].id     := id;
  Kinds[High(Kinds)].amount := EnsureRange(amount, 1, MAX_AMOUNT);
  Kinds[High(Kinds)].group  := group;
  Kinds[High(Kinds)].look   := look;
  FScanned := 0;    // ya no cuenta como suelo
  Result   := True;
end;

procedure TObjectKit.Remove(index: integer);
var
  i: integer;
begin
  Kinds[index].image.Free;
  Kinds[index].look.Free;
  for i := index to High(Kinds) - 1 do
    Kinds[i] := Kinds[i + 1];
  SetLength(Kinds, High(Kinds));
  FScanned := 0;
end;

procedure TObjectKit.Clear;
begin
  while Length(Kinds) > 0 do
    Remove(High(Kinds));
end;

procedure TObjectKit.RemoveMissing;
var
  i: integer;
begin
  for i := High(Kinds) downto 0 do
    if findIDE(Kinds[i].id, False) = nil then
      Remove(i);
end;

procedure TObjectKit.Changed(index: integer);
begin
  FreeAndNil(Kinds[index].image);
  Kinds[index].ready := False;
end;

function TObjectKit.Customized(index: integer): boolean;
begin
  with Kinds[index].look do
    Result := (newmaterials <> nil) or (note <> '') or isstatic or (draw_distance > 0);
end;

{ Muchos modelos tienen el origen abajo, a veces con algo enterrado, como las raices: esos van
  tal cual. Los que lo tienen mas arriba, como las cajas, se suben hasta apoyarlos. }
procedure TObjectKit.Prepare(index: integer);
const
  BURIED = 0.2;    // parte de la altura que puede quedar bajo el suelo a proposito
var
  model: TModelPreview;
  item: TTextureItem;
begin
  if Kinds[index].ready then
    exit;
  Kinds[index].ready := True;
  model := TModelPreview.Create;
  item  := TTextureItem.Create;
  try
    if model.Load(Kinds[index].id) = False then
      exit;
    model.Materials := Kinds[index].look.newmaterials;
    if (model.BoxMin[2] > 0) or (-model.BoxMin[2] > BURIED * model.Size(2)) then
      Kinds[index].base := -model.BoxMin[2];
    if model.Render(4 * THUMB, 4 * THUMB, 35, 25, 1, item.Pixels) then
    begin
      item.Width  := 4 * THUMB;
      item.Height := 4 * THUMB;
      Kinds[index].image := item.Render(THUMB, THUMB, False);
    end;
  finally
    item.Free;
    model.Free;
  end;
end;

// 'modo,giro,marcado,x,y,z,semilla', y al reves.
function FaceToText(const face: TFacing): string;
begin
  with face do
    Result := Format('%d,%.3f,%d,%.3f,%.3f,%.3f,%d', [Ord(mode), turn, Ord(aimed), target[0], target[1], target[2], seed], Dots);
end;

function TextToFace(const text: string): TFacing;
var
  parts: TStringList;
  i: integer;
  v: array[0..6] of double;
begin
  FillChar(Result, SizeOf(Result), 0);
  parts := TStringList.Create;
  try
    parts.StrictDelimiter := True;
    parts.Delimiter       := ',';
    parts.DelimitedText   := text;
    if parts.Count <> Length(v) then
      exit;
    for i := 0 to High(v) do
    begin
      v[i] := StrToFloatDef(parts[i], 0, Dots);
      if IsNan(v[i]) or (Abs(v[i]) > 1E6) then
        v[i] := 0;
    end;
  finally
    parts.Free;
  end;
  Result.mode  := TFaceMode(EnsureRange(Round(v[0]), 0, Ord(High(TFaceMode))));
  Result.turn  := EnsureRange(v[1], -360, 360);
  Result.aimed := v[2] <> 0;
  for i := 0 to 2 do
    Result.target[i] := v[3 + i];
  Result.seed := Round(v[6]);
  if (Result.mode = fmPoint) and (Result.aimed = False) then
    Result.mode := fmPath;
end;

function TObjectKit.KindsText: string;
var
  i: integer;
begin
  Result := '';
  for i := 0 to High(Kinds) do
  begin
    Result := Result + Format('%d:%d', [Kinds[i].id, Kinds[i].amount]);
    if Kinds[i].group = NO_GROUP then
      Result := Result + ':none'
    else if Kinds[i].group <> SAME_GROUP then
      Result := Result + ':new';
    if (Kinds[i].face.mode <> fmPath) or (Kinds[i].face.turn <> 0) then
      Result := Result + ':f' + FaceToText(Kinds[i].face);
    if Customized(i) then
      Result := Result + '/' + LookToText(Kinds[i].look);
    Result := Result + ';';
  end;
end;

procedure TObjectKit.ReadKinds(const text: string);
var
  parts: TStringList;
  i, gap, group: integer;
  amount: string;
  look: TINST;
  face: TFacing;
begin
  parts := TStringList.Create;
  look  := TINST.Create;
  try
    parts.StrictDelimiter := True;
    parts.Delimiter       := ';';
    parts.DelimitedText   := text;
    for i := 0 to parts.Count - 1 do
    begin
      gap := Pos(':', parts[i]);
      if gap = 0 then
        continue;
      amount := Copy(parts[i], gap + 1, MaxInt);
      TextToLook('0/M/00:0.', look);    // sin nada
      if Pos('/', amount) > 0 then
      begin
        TextToLook(Copy(amount, Pos('/', amount) + 1, MaxInt), look);
        amount := Copy(amount, 1, Pos('/', amount) - 1);
      end;
      look.added := True;
      face := TextToFace('');
      if Pos(':f', amount) > 0 then
      begin
        face   := TextToFace(Copy(amount, Pos(':f', amount) + 2, MaxInt));
        amount := Copy(amount, 1, Pos(':f', amount) - 1);
      end;
      group  := SAME_GROUP;
      if Pos(':none', amount) > 0 then
        group := NO_GROUP
      else if Pos(':new', amount) > 0 then
        group := NEW_GROUP;
      if Pos(':', amount) > 0 then
        amount := Copy(amount, 1, Pos(':', amount) - 1);
      if Add(StrToIntDef(Copy(parts[i], 1, gap - 1), -1), StrToIntDef(amount, 1), group, look) then
        Kinds[High(Kinds)].face := face;
    end;
  finally
    look.Free;
    parts.Free;
  end;
end;

procedure TObjectBrush.SaveTo(lines: TStrings);
const
  ANSWERS: array[boolean] of string = ('no', 'yes');
begin
  lines.Clear;
  lines.Values['size']     := IntToStr(Radius);
  lines.Values['strength'] := IntToStr(Strength);
  lines.Values['turn']     := ANSWERS[RandomTurn];
  lines.Values['slope']    := ANSWERS[FollowSlope];
  lines.Values['keep']     := ANSWERS[KeepAdding];
  lines.Values['rate']     := IntToStr(Rate);
  lines.Values['group']    := ANSWERS[Group <> NO_GROUP];    // el numero es de cada mapa
  lines.Values['objects']  := KindsText;
end;

procedure TObjectBrush.LoadFrom(lines: TStrings);
begin
  Radius      := EnsureRange(StrToIntDef(lines.Values['size'], 10), MIN_RADIUS, MAX_RADIUS);
  Strength    := EnsureRange(StrToIntDef(lines.Values['strength'], 100), 1, 100);
  RandomTurn  := lines.Values['turn'] <> 'no';
  FollowSlope := lines.Values['slope'] = 'yes';
  KeepAdding  := lines.Values['keep'] = 'yes';
  Rate        := EnsureRange(StrToIntDef(lines.Values['rate'], 5), 1, MAX_RATE);
  Group       := NO_GROUP;
  if lines.Values['group'] = 'yes' then
    Group := NEW_GROUP;
  Clear;
  ReadKinds(lines.Values['objects']);
end;

{ ---- El suelo ---- }

function TObjectKit.Skips(inst: TINST): boolean;
var
  i: integer;
begin
  Result := inst.id = SKIN_ID;
  for i := 0 to High(Kinds) do
    Result := Result or (Kinds[i].id = inst.id);
end;

function TObjectKit.Ready_: boolean;
begin
  if (FCanvas.id = 0) and (FFailed = False) then
  begin
    FFailed := MakeCanvas(SIDE, FCanvas) = False;
    UseCanvas(0);
  end;
  Result := FFailed = False;
end;

// El punto de la vista donde se pintaria. False si el raton no esta en ella.
function TObjectKit.MouseSpot(out x, y: integer): boolean;
var
  p: TPoint;
begin
  p := GtaEditor.GlPanel.ScreenToClient(Mouse.CursorPos);
  x := p.X;
  y := p.Y;
  Result := PtInRect(GtaEditor.GlPanel.ClientRect, p) and (GtaEditor.overlayat(x, y) = False) and (HintAt(x, y) < 0);
end;

{ Dibuja solo ese punto de la vista y lo de alrededor, sin los objetos del pincel, para saber
  que hay ahi. La profundidad es la de en medio de todos los pixeles: asi un cable que pase por
  delante no se lleva el pincel. De cerca un cable llena esos pixeles: se compara con lo que
  hay en un cuadro mas ancho que las cosas finas, y si casi todo esta mas lejos, vale eso. }
function TObjectKit.FindHit(x, y: integer): boolean;
var
  proj, modl: TMatrix4d;
  viewport: TVector4i;
  depths: array of single;
  near_, depth, wide: double;
  behind: TSpot;
  w, h, i: integer;

  function Distance(const spot: TSpot): double;
  begin
    Result := Sqrt(Sqr(spot[0] - Camera.Position[0]) + Sqr(spot[1] - Camera.Position[1]) + Sqr(spot[2] - Camera.Position[2]));
  end;

  // La de en medio de un cuadro de ese lado, de AIM x AIM muestras.
  function Middle(size: double): single;
  var
    all: array[0..AIM * AIM - 1] of single;
    i, k, px, py: integer;
    d: single;
  begin
    for i := 0 to High(all) do    // en orden
    begin
      px := AIM_WIDE div 2 + Round((i mod AIM - AIM div 2) * size / AIM);
      py := AIM_WIDE div 2 + Round((i div AIM - AIM div 2) * size / AIM);
      d  := depths[py * AIM_WIDE + px];
      k  := i - 1;
      while (k >= 0) and (all[k] > d) do
      begin
        all[k + 1] := all[k];
        Dec(k);
      end;
      all[k + 1] := d;
    end;
    Result := all[High(all) div 2];
  end;

begin
  w := GtaEditor.GlPanel.Width;
  h := GtaEditor.GlPanel.Height;
  y := h - y - 1;
  viewport[0] := 0;
  viewport[1] := 0;
  viewport[2] := w;
  viewport[3] := h;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glMatrixMode(GL_PROJECTION);
  glGetDoublev(GL_PROJECTION_MATRIX, @proj);
  glPushMatrix;
  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  UseCanvas(FCanvas.id);
  SetLength(depths, AIM_WIDE * AIM_WIDE);
  for i := 0 to High(depths) do
    depths[i] := 1;
  try
    glLoadIdentity;
    gluLookAt(Camera.Position[0], Camera.Position[1], Camera.Position[2], Camera.View[0], Camera.View[1], Camera.View[2],
      Camera.UpVector[0], Camera.UpVector[1], Camera.UpVector[2]);
    glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
    glMatrixMode(GL_PROJECTION);
    glLoadIdentity;
    gluPickMatrix(x + 0.5, y + 0.5, AIM_WIDE, AIM_WIDE, viewport);
    glMultMatrixd(@proj);
    glMatrixMode(GL_MODELVIEW);
    glViewport(0, 0, AIM_WIDE, AIM_WIDE);
    GroundKit := Self;
    GtaEditor.drawground(modl);
    glPixelStorei(GL_PACK_ALIGNMENT, 4);
    glReadPixels(0, 0, AIM_WIDE, AIM_WIDE, GL_DEPTH_COMPONENT, GL_FLOAT, @depths[0]);
  finally
    UseCanvas(0);
    glMatrixMode(GL_PROJECTION);
    glPopMatrix;
    glMatrixMode(GL_MODELVIEW);
    glPopMatrix;
    glPopAttrib;
  end;
  depth  := Middle(AIM);
  Result := depth < 1;
  if Result = False then
    exit;
  gluUnProject(x + 0.5, y + 0.5, depth, modl, proj, viewport, @FHit[0], @FHit[1], @FHit[2]);
  near_ := Distance(FHit);
  wide  := Min(AIM_WIDE, 4 * THIN * proj[1][1] * h / 2 / Max(near_, 0.1));    // en pixeles
  if wide <= AIM then
    exit;
  depth := Middle(wide);
  if depth >= 1 then
    exit;
  gluUnProject(x + 0.5, y + 0.5, depth, modl, proj, viewport, @behind[0], @behind[1], @behind[2]);
  if Distance(behind) > near_ + 4 * THIN then
    FHit := behind;
end;

// Las alturas de un cuadrado, visto desde arriba, entre top y bottom.
procedure TObjectKit.ReadLayer(cx, cy, top, bottom, half: double; var layer: array of single);
var
  view: TMatrix4d;
  i: integer;
begin
  FillChar(view, SizeOf(view), 0);
  for i := 0 to 3 do
    view[i][i] := 1;
  view[3][0] := -cx;
  view[3][1] := -cy;
  view[3][2] := -top;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glMatrixMode(GL_PROJECTION);
  glPushMatrix;
  glLoadIdentity;
  glOrtho(-half, half, -half, half, 0, top - bottom);
  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  UseCanvas(FCanvas.id);
  try
    glViewport(0, 0, FSide, FSide);
    GroundKit := Self;
    GtaEditor.drawground(view);
    glPixelStorei(GL_PACK_ALIGNMENT, 4);
    glReadPixels(0, 0, FSide, FSide, GL_DEPTH_COMPONENT, GL_FLOAT, @layer[0]);
  finally
    UseCanvas(0);
    glMatrixMode(GL_PROJECTION);
    glPopMatrix;
    glMatrixMode(GL_MODELVIEW);
    glPopMatrix;
    glPopAttrib;
  end;
  for i := 0 to High(layer) do
    if layer[i] >= 1 then
      layer[i] := NOTHING
    else
      layer[i] := top - layer[i] * (top - bottom);
end;

{ Las alturas de alrededor de esos puntos, que estan cerca unos de otros. Se mira dos veces,
  desde arriba del todo y desde poco mas arriba del suelo:
  - si los centros tienen algo encima (techo, puente, arbol del mapa), vale lo de abajo, y lo
    de arriba solo donde abajo no se ve nada: una cuesta que sube mas que eso;
  - si no, vale lo de arriba, menos lo que tapan las cosas finas, como los cables, que si no
    partirian el suelo en trozos. }
procedure TObjectKit.ScanGround(const centers: array of TSpot);
const
  AROUND: array[0..3] of TPoint = ((X: 1; Y: 0), (X: -1; Y: 0), (X: 0; Y: 1), (X: 0; Y: -1));
var
  low, high_: TSpot;
  layer: array of single;
  found: array of boolean;
  away: array of single;    // de cada casilla tapada a la mas cercana sin tapar
  queue: array of integer;
  half, reach, climb, cx, cy, d, best: double;
  i, k, x, y, nx, ny, px, py, at, next, count, head, covered: integer;

  // La distancia, desde las casillas vecinas de un lado.
  procedure Near_(at, side_: integer);
  begin
    if away[at] > 0 then
      away[at] := Min(away[at], Min(Min(away[at + side_], away[at + side_ * FSide]) + 1,
        Min(away[at + side_ * (FSide - 1)], away[at + side_ * (FSide + 1)]) + 1.414));
  end;

begin
  low   := centers[0];
  high_ := centers[0];
  for i := 1 to High(centers) do
    for k := 0 to 2 do
    begin
      low[k]   := Min(low[k], centers[i][k]);
      high_[k] := Max(high_[k], centers[i][k]);
    end;
  half  := Radius * (1 + MARGIN) + Max(high_[0] - low[0], high_[1] - low[1]) / 2 + 1;
  reach := half * 1.5 + 3;
  // con mas detalle del necesario, el editor iba a saltos al mover el pincel
  if FFine then
    d := Max(MIN_CELL, Radius / PAINT_DIV)
  else
    d := Max(MIN_CELL, Radius / HOVER_DIV);
  FSide := EnsureRange(Ceil(2 * half / d), 32, SIDE);
  SetLength(FHeights, FSide * FSide);
  cx    := (low[0] + high_[0]) / 2;
  cy    := (low[1] + high_[1]) / 2;
  FLeft    := cx - half;
  FBottom  := cy - half;
  FCell    := 2 * half / FSide;
  FScanned := Radius;
  FScanTime := GetTickCount64;
  ReadLayer(cx, cy, high_[2] + reach, low[2] - reach, half, FHeights);
  SetLength(layer, FSide * FSide);
  ReadLayer(cx, cy, high_[2] + HEADROOM, low[2] - reach, half, layer);

  covered := 0;
  for i := 0 to High(centers) do
  begin
    x := EnsureRange(Floor((centers[i][0] - FLeft) / FCell), 0, FSide - 1);
    y := EnsureRange(Floor((centers[i][1] - FBottom) / FCell), 0, FSide - 1);
    if FHeights[y * FSide + x] > centers[i][2] + 1 + FCell then
      Inc(covered);
  end;
  if covered * 2 > Length(centers) then
  begin
    for i := 0 to High(layer) do
      if layer[i] > NOTHING then
        FHeights[i] := layer[i];
  end
  else
  begin
    SetLength(away, FSide * FSide);
    for i := 0 to High(away) do
      if (layer[i] > NOTHING) and (FHeights[i] > layer[i] + 1) then
        away[i] := 1E6
      else
        away[i] := 0;
    for y := 1 to FSide - 2 do
      for x := 1 to FSide - 2 do
        Near_(y * FSide + x, -1);
    for y := FSide - 2 downto 1 do
      for x := FSide - 2 downto 1 do
        Near_(y * FSide + x, 1);
    d := Max(THIN, 1.5 * FCell);
    for i := 0 to High(away) do
      if (away[i] > 0) and (away[i] * FCell <= d) then
        FHeights[i] := layer[i];
  end;

  // desde cada centro, a lo que se llega sin subir ni bajar un salto
  climb := 0.75 + 1.3 * FCell;
  SetLength(found, FSide * FSide);
  SetLength(queue, FSide * FSide);
  FillChar(found[0], FSide * FSide, 0);
  count := 0;
  for i := 0 to High(centers) do
  begin
    px   := Floor((centers[i][0] - FLeft) / FCell);
    py   := Floor((centers[i][1] - FBottom) / FCell);
    best := reach;
    at   := -1;
    for y := Max(0, py - 3) to Min(FSide - 1, py + 3) do
      for x := Max(0, px - 3) to Min(FSide - 1, px + 3) do
      begin
        d := Abs(FHeights[y * FSide + x] - centers[i][2]);
        if d < best then
        begin
          best := d;
          at   := y * FSide + x;
        end;
      end;
    if (at >= 0) and (found[at] = False) then
    begin
      found[at]    := True;
      queue[count] := at;
      Inc(count);
    end;
  end;
  head := 0;
  while head < count do
  begin
    at := queue[head];
    Inc(head);
    x := at mod FSide;
    y := at div FSide;
    for k := 0 to 3 do
    begin
      nx := x + AROUND[k].X;
      ny := y + AROUND[k].Y;
      if (nx < 0) or (ny < 0) or (nx >= FSide) or (ny >= FSide) then
        continue;
      next := ny * FSide + nx;
      if found[next] or (Abs(FHeights[next] - FHeights[at]) > climb) then
        continue;
      found[next]  := True;
      queue[count] := next;
      Inc(count);
    end;
  end;
  for i := 0 to High(found) do
    if found[i] = False then
      FHeights[i] := NOTHING;
end;

// Deja en FHeights las alturas alrededor de esos puntos. Si las que hay valen, no hace nada.
procedure TObjectKit.FindGround(const centers: array of TSpot);
const
  SAME = 0.3;    // el suelo que se conoce y el que se senala son el mismo
var
  i: integer;
  z, room: double;
  known: boolean;
begin
  known := (FScanned = Radius) and (GetTickCount64 - FScanTime < SCAN_MS);
  room  := Radius + FCell;
  for i := 0 to High(centers) do
    known := known and (centers[i][0] - room > FLeft) and (centers[i][0] + room < FLeft + FSide * FCell) and
      (centers[i][1] - room > FBottom) and (centers[i][1] + room < FBottom + FSide * FCell) and
      GroundAt(centers[i][0], centers[i][1], z) and (Abs(z - centers[i][2]) < SAME + FCell);
  if known = False then
    ScanGround(centers);
end;

function TObjectKit.GroundAt(x, y: double; out z: double): boolean;
var
  u, v: double;
  i, k, at: integer;
  h: array[0..3] of double;
begin
  Result := False;
  z := 0;
  if FScanned = 0 then
    exit;
  u := (x - FLeft) / FCell - 0.5;    // la altura es la del centro de cada casilla
  v := (y - FBottom) / FCell - 0.5;
  i := Floor(u);
  k := Floor(v);
  if (i < 0) or (k < 0) or (i >= FSide - 1) or (k >= FSide - 1) then
    exit;
  u  := u - i;
  v  := v - k;
  at := k * FSide + i;
  h[0] := FHeights[at];
  h[1] := FHeights[at + 1];
  h[2] := FHeights[at + FSide];
  h[3] := FHeights[at + FSide + 1];
  if (h[0] > NOTHING) and (h[1] > NOTHING) and (h[2] > NOTHING) and (h[3] > NOTHING) then
    z := (h[0] * (1 - u) + h[1] * u) * (1 - v) + (h[2] * (1 - u) + h[3] * u) * v
  else
    z := h[Ord(u > 0.5) + 2 * Ord(v > 0.5)];
  Result := z > NOTHING;
end;

// Hacia donde mira el suelo. False si no se sabe o si es un escalon.
function TObjectKit.SlopeAt(x, y: double; out normal: TSpot): boolean;
const
  STEEP = 1.75;    // unos 60 grados
var
  d, a, b, c, e, len: double;
begin
  d := Max(1.5 * FCell, 0.4);
  Result := GroundAt(x - d, y, a) and GroundAt(x + d, y, b) and GroundAt(x, y - d, c) and GroundAt(x, y + d, e);
  if Result = False then
    exit;
  normal[0] := (a - b) / (2 * d);
  normal[1] := (c - e) / (2 * d);
  normal[2] := 1;
  len := Sqrt(Sqr(normal[0]) + Sqr(normal[1]) + 1);
  Result := Sqrt(Sqr(normal[0]) + Sqr(normal[1])) <= STEEP;
  normal[0] := normal[0] / len;
  normal[1] := normal[1] / len;
  normal[2] := 1 / len;
end;

{ ---- Pintar ---- }

// Si ese sitio ya se ha pintado en este trazo.
function TObjectBrush.Painted(x, y: double): boolean;
var
  i: integer;
begin
  for i := High(FDiscs) downto 0 do
    if Sqr(x - FDiscs[i][0]) + Sqr(y - FDiscs[i][1]) < Sqr(1.0 * Radius) then
      exit(True);
  Result := False;
end;

// Uno de los objetos, al azar; sale mas el que tiene mas cantidad.
function TObjectBrush.RandomKind: integer;
var
  i, n: integer;
begin
  n := 0;
  for i := 0 to High(Kinds) do
    Inc(n, Kinds[i].amount);
  n := Random(n);
  Result := 0;
  while n >= Kinds[Result].amount do
  begin
    Dec(n, Kinds[Result].amount);
    Inc(Result);
  end;
end;

// El numero del grupo de lo que se ponga de ese objeto. Si es uno nuevo, lo crea aqui.
function TObjectBrush.GroupFor(kind: integer): integer;
var
  i: integer;
begin
  if Kinds[kind].group = NEW_GROUP then
    Kinds[kind].group := NewGroup;
  Result := Kinds[kind].group;
  if Result = SAME_GROUP then
  begin
    if Group = NEW_GROUP then
      Group := NewGroup;
    Result := Group;
  end;
  for i := 0 to High(FInto) do
    if FInto[i] = Result then
      exit;
  SetLength(FInto, Length(FInto) + 1);
  FInto[High(FInto)] := Result;
end;

// Un punto al azar del circulo, lo mas lejos posible de los ya puestos. Con again, tambien vale
// donde ya se ha pintado en este trazo.
procedure TObjectBrush.Place(kind: integer; const center: TSpot; again: boolean = False);
var
  i, k, valid: integer;
  a, r, x, y, z, near_, bestaway, yaw: double;
  best, normal: TSpot;
  axis: TVec;
  rx, ry, rz: single;
begin
  valid    := 0;
  bestaway := -1;
  for i := 1 to TRIES do
  begin
    a := Random * 2 * Pi;
    r := Sqrt(Random) * Radius;
    x := center[0] + r * Cos(a);
    y := center[1] + r * Sin(a);
    if ((again = False) and Painted(x, y)) or (GroundAt(x, y, z) = False) then
      continue;
    near_ := 1E12;
    for k := 0 to High(FPoints) do
      near_ := Min(near_, Sqr(FPoints[k][0] - x) + Sqr(FPoints[k][1] - y));
    if near_ > bestaway then
    begin
      bestaway := near_;
      best[0]  := x;
      best[1]  := y;
      best[2]  := z;
    end;
    Inc(valid);
    if valid = CHOICES then
      break;
  end;
  if valid = 0 then
    exit;

  yaw := 0;
  if WorkAxes.Active then
    yaw := WorkAxes.Angle(2);     // sin giro al azar, como los demas objetos nuevos
  if RandomTurn then
    yaw := Random(3600) / 10;
  rx := 0;
  ry := 0;
  rz := yaw;
  normal[0] := 0;
  normal[1] := 0;
  normal[2] := 1;
  if FollowSlope and SlopeAt(best[0], best[1], normal) and (normal[2] < 0.9999) then
  begin
    r := Sqrt(Sqr(normal[0]) + Sqr(normal[1]));
    axis[0] := -normal[1] / r;
    axis[1] := normal[0] / r;
    axis[2] := 0;
    TurnAngles(0, 0, yaw, axis, ArcCos(normal[2]), rx, ry, rz);
  end
  else
  begin
    normal[0] := 0;
    normal[1] := 0;
    normal[2] := 1;
  end;
  SetLength(FPoints, Length(FPoints) + 1);
  FPoints[High(FPoints)] := best;
  for k := 0 to 2 do
    best[k] := best[k] + normal[k] * Kinds[kind].base;
  GtaEditor.addpainted(Kinds[kind].look, GroupFor(kind), best[0], best[1], best[2], rx, ry, rz);
  Inc(Kinds[kind].used);
  Inc(FCount);
end;

// Un circulo del trazo: las cantidades, segun la parte que quede por pintar y tenga suelo.
procedure TObjectBrush.Dab(const center: TSpot);
const
  SAMPLES = 96;
  GOLDEN  = 2.39996323;
var
  i, k, n, total, free_: integer;
  r, z, share: double;
begin
  free_ := 0;
  for i := 0 to SAMPLES - 1 do
  begin
    r := Sqrt((i + 0.5) / SAMPLES) * Radius;
    if GroundAt(center[0] + r * Cos(i * GOLDEN), center[1] + r * Sin(i * GOLDEN), z) and
      (Painted(center[0] + r * Cos(i * GOLDEN), center[1] + r * Sin(i * GOLDEN)) = False) then
      Inc(free_);
  end;
  if free_ > 0 then
  begin
    share := free_ / SAMPLES * Strength / 100;
    total := 0;
    for k := 0 to High(Kinds) do
    begin
      Kinds[k].carry := Kinds[k].carry + Kinds[k].amount * share;
      n := Max(0, Floor(Kinds[k].carry + 0.5 * Ord(FFirst) + 1E-6));
      Kinds[k].carry := Kinds[k].carry - n;
      Inc(total, n);
      for i := 1 to n do
        Place(k, center);
    end;
    // un clic siempre pone algo
    if FFirst and (total = 0) then
    begin
      k := RandomKind;
      Kinds[k].carry := Kinds[k].carry - 1;
      Place(k, center);
    end;
    FFirst := False;
  end;
  SetLength(FDiscs, Length(FDiscs) + 1);
  FDiscs[High(FDiscs)] := center;
end;

// Pinta desde donde se quedo hasta el raton. Un tiron largo se reparte entre varias imagenes.
procedure TObjectBrush.Advance;
var
  centers: array of TSpot;
  from: TSpot;
  step, away: double;
  i, k, n: integer;
begin
  step := Radius * STEP_PART;
  away := Sqrt(Sqr(FHit[0] - FAt[0]) + Sqr(FHit[1] - FAt[1]));
  if (Length(FDiscs) = 0) or (away > FAR_JUMP) then
  begin
    SetLength(centers, 1);
    centers[0] := FHit;
  end
  else
  begin
    n := Min(Floor(away / step), Max(4, Floor(60 / step)));
    if n = 0 then
    begin
      FindGround([FHit]);    // para el circulo que se ve
      exit;
    end;
    from := FAt;
    SetLength(centers, n);
    for i := 0 to n - 1 do
      for k := 0 to 2 do
        centers[i][k] := from[k] + (FHit[k] - from[k]) * (i + 1) * step / away;
  end;
  FAt := centers[High(centers)];
  n   := Length(centers);
  if Sqrt(Sqr(FHit[0] - FAt[0]) + Sqr(FHit[1] - FAt[1])) < step then
  begin
    SetLength(centers, n + 1);
    centers[n] := FHit;      // tambien para el que se ve
  end;
  FindGround(centers);
  for i := 0 to n - 1 do
    Dab(centers[i]);
end;

{ Con KeepAdding, los objetos que tocan por el tiempo que lleva apretado el boton. Los reparte
  por el circulo que se ve; mientras Advance no lo alcanza, esperan. }
procedure TObjectBrush.KeepPlacing;
const
  MAX_GAP = 250;    // tras un paron no se ponen todos de golpe
var
  now_: QWord;
begin
  now_ := GetTickCount64;
  if now_ <= FHoldTime then
    exit;
  if KeepAdding and FHasHit and FOnView then
    FHeld := FHeld + Min(MAX_GAP, now_ - FHoldTime) * Rate / 1000;
  FHoldTime := now_;
  if (KeepAdding = False) or (FHasHit = False) or (FOnView = False) or (Length(FDiscs) = 0) or
    (Sqrt(Sqr(FHit[0] - FAt[0]) + Sqr(FHit[1] - FAt[1])) >= Radius * STEP_PART) then
    exit;
  while FHeld >= 1 do
  begin
    FHeld := FHeld - 1;
    Place(RandomKind, FHit, True);
  end;
end;

procedure TObjectBrush.Press;
var
  i: integer;
begin
  if Length(Kinds) = 0 then
  begin
    ShowToast(Tr('First add an object to the brush'));
    exit;
  end;
  if Ready_ = False then
  begin
    ShowToast(Tr('The graphics driver cannot use the brush'));
    exit;
  end;
  for i := 0 to High(Kinds) do
  begin
    Prepare(i);
    Kinds[i].carry := 0;
    Kinds[i].used  := 0;
  end;
  FDiscs    := nil;
  FPoints   := nil;
  FCount    := 0;
  FInto     := nil;
  FFirst    := True;
  FPainting := True;
  FFine     := True;
  FHeld     := 0;
  FHoldTime := GetTickCount64 + HOLD_MS;
  FScanned  := 0;      // con mas detalle
  GtaEditor.makeundogroup;
  FTime := 0;
  Update;     // ya: puede soltarse antes de la siguiente imagen
end;

procedure TObjectBrush.Release;
const
  LAST = 50;    // imagenes de retraso que se ponen al dia
var
  i: integer;
  before: TSpot;
begin
  if FPainting = False then
    exit;
  FTime := 0;
  Update;
  if FHasHit and FOnView then
    for i := 1 to LAST do
    begin
      before := FAt;
      Advance;
      if CompareMem(@before, @FAt, SizeOf(before)) then
        break;
    end;
  Drop;
end;

procedure TObjectBrush.LeaveMap;
var
  i: integer;
begin
  Drop;
  for i := 0 to High(Kinds) do
    if Kinds[i].group > 0 then
      Kinds[i].group := NEW_GROUP;
  if Group > 0 then
    Group := NEW_GROUP;
end;

procedure TObjectBrush.Drop;
var
  i: integer;
  where: string;
begin
  if FPainting = False then
    exit;
  FPainting := False;
  FFine     := False;
  FDiscs    := nil;
  FPoints   := nil;
  FScanned  := 0;
  GtaEditor.makeundogroup;
  if FCount = 0 then
  begin
    ShowToast(Tr('There is no ground to paint on there'));
    exit;
  end;
  for i := High(Kinds) downto 0 do
    if Kinds[i].used > 0 then
      GtaEditor.addrecent(Kinds[i].id);
  where := '';
  CountGroups(GtaEditor.lb_selection.Items);
  if (Length(FInto) = 1) and (FInto[0] > 0) then
    where := Tr(' in ') + Groups[FInto[0] - 1].name;
  if FCount = 1 then
    ShowToast(Tr('Painted 1 object') + where)
  else
    ShowToast(Format(Tr('Painted %d objects'), [FCount]) + where);
end;

procedure TObjectBrush.SetActive(value: boolean);
begin
  if value = FActive then
    exit;
  Drop;
  FActive    := value;
  FHasHit    := False;
  FShowUntil := 0;
end;

procedure TObjectBrush.ShowSize;
begin
  FShowUntil := GetTickCount64 + 1500;
end;

procedure TObjectBrush.Update;
var
  x, y: integer;
  now_: QWord;
begin
  FOnView := False;
  if (FActive = False) or gcp or (Ready_ = False) then
  begin
    // al mirar con la camara el trazo se corta: no se une con lo que venga despues
    if FPainting and FHasHit then
      FAt[0] := FHit[0] + 2 * FAR_JUMP;
    exit;
  end;
  FOnView := MouseSpot(x, y);
  now_    := GetTickCount64;
  if FOnView = False then
  begin
    if now_ > FShowUntil then
      exit;
    x := GtaEditor.GlPanel.Width div 2;
    y := GtaEditor.GlPanel.Height div 2;
  end;
  // el reloj avanza cada 16 ms: mas veces no se notaria, y costaria imagenes por segundo
  if (now_ <> FTime) and ((FScanned <> Radius) or (now_ - FTime > EVERY_MS) or (x <> FMouse.X) or (y <> FMouse.Y) or
    (CompareMem(@FCam, @Camera, SizeOf(TCamera)) = False)) then
  begin
    FMouse  := Types.Point(x, y);
    FCam    := Camera;
    FTime   := now_;
    FHasHit := FindHit(x, y);
    if FHasHit then
      if FPainting and FOnView then
        Advance
      else
        FindGround([FHit]);
  end
  else if FPainting and FHasHit and FOnView then
    if (Length(FDiscs) = 0) or (Sqrt(Sqr(FHit[0] - FAt[0]) + Sqr(FHit[1] - FAt[1])) >= Radius * STEP_PART) then
      Advance;
  if FPainting then
    KeepPlacing;
end;

// El circulo, pegado al suelo; donde no hay suelo que pintar, apagado.
procedure TObjectBrush.Draw;
const
  PARTS = 96;
var
  i: integer;
  x, y, z: double;
  good: boolean;
begin
  if (FActive = False) or gcp or (FHasHit = False) or ((FOnView = False) and (GetTickCount64 > FShowUntil)) then
    exit;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_DEPTH_TEST);
  glDisable(GL_LIGHTING);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_CULL_FACE);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_FOG);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glEnable(GL_LINE_SMOOTH);
  glLineWidth(2.5);
  glBegin(GL_LINE_LOOP);
  for i := 0 to PARTS - 1 do
  begin
    x    := FHit[0] + Radius * Cos(i * 2 * Pi / PARTS);
    y    := FHit[1] + Radius * Sin(i * 2 * Pi / PARTS);
    good := GroundAt(x, y, z);
    if good = False then
      z := FHit[2];
    glColor4f(1, 0.85, 0.1, 0.2 + 0.75 * Ord(good));
    glVertex3f(x, y, z + 0.05);
  end;
  glEnd;
  glEnable(GL_POINT_SMOOTH);
  glPointSize(6);
  glColor4f(1, 0.85, 0.1, 0.95);
  glBegin(GL_POINTS);
  glVertex3f(FHit[0], FHit[1], FHit[2] + 0.05);
  glEnd;
  glPopAttrib;
end;

initialization
  Randomize;
  Painter := TObjectBrush.Create;

finalization
  Painter.Free;

end.
