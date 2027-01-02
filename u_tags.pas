{ Textos flotantes en los objetos creados: su nota y si son estaticos.

    opt_tagnotes, opt_tagstatic   que se ve; se eligen en Editor Options
    DrawTags(vieww, viewh)        en cada imagen, con las matrices de la escena puestas
    TagShown(ipl, item)           si el de ese objeto se leia en la ultima imagen

  El tamano depende de la distancia, sin pasar de MAX_SIZE; por debajo de MIN_SIZE no se
  lee y no sale, como si el objeto esta tapado. }
unit u_tags;

{$mode delphi}

interface

var
  opt_tagnotes: boolean = False;
  opt_tagstatic: boolean = False;

procedure DrawTags(vieww, viewh: integer);
function TagShown(ipl, item: integer): boolean;

implementation

uses
  u_lang, Windows, Classes, SysUtils, Math, OpenGL12, VectorTypes, u_edit, u_Objects, u_effects, u_gllabel;

const
  WORLD_SIZE = 0.12;   // alto de la letra, en unidades del juego
  MAX_SIZE   = 22;     // y en pixeles
  MIN_SIZE   = 7;
  MIN_SEEN   = 0.35;   // parte del texto sin nada delante para que salga

  FONT_PX    = 24;     // con la que se dibuja la textura; luego se reduce
  SAMPLES_PASSED   = $8914;   // consultas de oclusion, de OpenGL 1.5
  RESULT_          = $8866;
  RESULT_AVAILABLE = $8867;

  TEX_W      = 512;
  TEX_H      = 128;    // cuatro lineas
  PAD        = 0.35;   // margen, en altos de letra
  MAX_CACHED = 500;    // textos distintos
  GENERATE_MIPMAP = $8191;

  STATIC_TEXT = {tr} 'Static Object';

type
  TTagText = class
    texture: GLuint;
    w, h: integer;     // lo que ocupa el texto
    tw, th: integer;   // la textura
    destructor Destroy; override;
  end;

  TTag = record
    ipl, item: integer;
    x, y, depth: double;   // centro, en pixeles, y profundidad de 0 a 1
    distance, size: double;
    w, h: double;          // del texto, en pixeles
    parts: array[0..1] of TTagText;   // la nota y si es estatico, o nil
  end;
  PTag = ^TTag;

  // Lo que se sabe de si el sitio de un texto esta tapado. Lo cuenta la tarjeta
  // grafica y la respuesta llega alguna imagen despues, para no esperarla.
  TSight = record
    query: GLuint;
    asked: boolean;      // falta la respuesta
    area: double;        // pixeles por los que se pregunto
    frame: cardinal;     // ultima imagen en la que hacia falta
    clear: boolean;      // la ultima respuesta
  end;

var
  dc: HDC = 0;
  bits: PByte;             // lienzo de GDI, 4 bytes por pixel
  texts: TStringList;      // texto -> TTagText
  tags: array of TTag;     // los de la ultima imagen
  tagcount: integer = 0;
  sights: array of TSight;   // por objeto
  frame: cardinal = 1;

  queriesready: boolean = False;   // ya se han buscado
  glGenQueries: procedure(n: GLsizei; ids: PGLuint); stdcall;
  glBeginQuery: procedure(target: GLenum; id: GLuint); stdcall;
  glEndQuery: procedure(target: GLenum); stdcall;
  glGetQueryObjectuiv: procedure(id: GLuint; name: GLenum; value: PGLuint); stdcall;

destructor TTagText.Destroy;
begin
  glDeleteTextures(1, @texture);
  inherited;
end;

procedure Prepare;
var
  info: TBitmapInfo;
begin
  FillChar(info, SizeOf(info), 0);
  info.bmiHeader.biSize     := SizeOf(info.bmiHeader);
  info.bmiHeader.biWidth    := TEX_W;
  info.bmiHeader.biHeight   := -TEX_H;   // de arriba abajo
  info.bmiHeader.biPlanes   := 1;
  info.bmiHeader.biBitCount := 32;
  dc := CreateCompatibleDC(0);
  SelectObject(dc, CreateDIBSection(dc, info, DIB_RGB_COLORS, pointer(bits), 0, 0));
  SelectObject(dc, CreateFont(-FONT_PX, 0, 0, 0, FW_SEMIBOLD, 0, 0, 0, DEFAULT_CHARSET,
    OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, ANTIALIASED_QUALITY, DEFAULT_PITCH, 'Segoe UI'));
  SetTextColor(dc, $FFFFFF);
  SetBkMode(dc, TRANSPARENT);
end;

// La textura de un texto, partido en lineas si es largo. Se guarda para otras imagenes.
function TagText(const text: string): TTagText;
const
  FLAGS = DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX;
var
  i, x, y: integer;
  wide: WideString;
  area: TRect;
  alpha: array of byte;
begin
  if texts.Find(text, i) then
    exit(TTagText(texts.Objects[i]));
  if dc = 0 then
    Prepare;
  FillChar(bits^, TEX_W * TEX_H * 4, 0);
  wide := UTF8Decode(text);
  SetRect(area, 0, 0, TEX_W, TEX_H);
  DrawTextW(dc, PWideChar(wide), Length(wide), area, FLAGS or DT_CALCRECT);
  DrawTextW(dc, PWideChar(wide), Length(wide), area, FLAGS or DT_CENTER);
  GdiFlush;

  Result    := TTagText.Create;
  Result.w  := EnsureRange(area.Right, 1, TEX_W);
  Result.h  := EnsureRange(area.Bottom, 1, TEX_H);
  Result.tw := 1;
  while Result.tw < Result.w do
    Result.tw := Result.tw * 2;
  Result.th := 1;
  while Result.th < Result.h do
    Result.th := Result.th * 2;
  SetLength(alpha, Result.tw * Result.th);
  for y := 0 to Result.th - 1 do
    for x := 0 to Result.tw - 1 do
      alpha[y * Result.tw + x] := bits[(y * TEX_W + x) * 4];

  glPushAttrib(GL_TEXTURE_BIT);
  glGenTextures(1, @Result.texture);
  glBindTexture(GL_TEXTURE_2D, Result.texture);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR_MIPMAP_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GENERATE_MIPMAP, 1);
  glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_ALPHA, Result.tw, Result.th, 0, GL_ALPHA, GL_UNSIGNED_BYTE, @alpha[0]);
  glPixelStorei(GL_UNPACK_ALIGNMENT, 4);
  glPopAttrib;
  texts.AddObject(text, Result);
end;

function HasTag(inst: TINST): boolean;
begin
  Result := (inst.deleted = False) and (inst.unseen = False) and (inst.replaced = False) and
    ((opt_tagnotes and (inst.note <> '')) or (opt_tagstatic and inst.isstatic));
end;

// Centro de un objeto, el de su colision, y hasta donde llega desde ahi hacia eye.
procedure Middle(const inst: TINST; const eye: TVector3d; out center: TVector3d; out reach: double);
const
  UNKNOWN = 1;     // sin colision
  MARGIN  = 0.05;
  ABOVE_HEAD = 1.15;   // en las posiciones guardadas
var
  info: TIDEinforecord;
  v: TVector3d;
  place: TVector3f;
  len: double;
  i: integer;

  // Gira v como el objeto, o al reves: v + 2w(q x v) + 2q x (q x v)
  function Turn(const v: TVector3d; back: boolean): TVector3d;
  var
    q, t: array[0..2] of double;
    w: double;
    i, a, b: integer;
  begin
    q[0] := inst.rx;
    q[1] := inst.ry;
    q[2] := inst.rz;
    w    := -inst.rw;
    if back then
      w := -w;
    for i := 0 to 2 do
    begin
      a    := (i + 1) mod 3;
      b    := (i + 2) mod 3;
      t[i] := 2 * (q[a] * v[b] - q[b] * v[a]);
    end;
    for i := 0 to 2 do
    begin
      a := (i + 1) mod 3;
      b := (i + 2) mod 3;
      Result[i] := v[i] + w * t[i] + q[a] * t[b] - q[b] * t[a];
    end;
  end;

begin
  reach := UNKNOWN;
  for i := 0 to 2 do
    center[i] := inst.Location[i];
  if inst.id = SKIN_ID then
  begin
    center[2] := center[2] + ABOVE_HEAD;
    reach     := 0.3;
    exit;
  end;
  if Effects.Spot(inst, place) then   // no esta donde se ven sus particulas
  begin
    for i := 0 to 2 do
      center[i] := place[i];
    exit;
  end;
  if (InRange(inst.id, 0, High(city.idemapping)) = False) or (city.idemapping[inst.id] = nil) then
    exit;
  info := city.idemapping[inst.id] as TIDEinforecord;
  if info.collbounds.radius <= 0 then
    exit;
  for i := 0 to 2 do
    if info.collbounds.max[i] < info.collbounds.min[i] then
      exit;   // los archivos COL antiguos los guardan en otro orden

  for i := 0 to 2 do
    v[i] := (info.collbounds.min[i] + info.collbounds.max[i]) / 2;
  v := Turn(v, False);
  for i := 0 to 2 do
    center[i] := center[i] + v[i];

  // por donde sale de la caja la linea que va hacia eye
  for i := 0 to 2 do
    v[i] := eye[i] - center[i];
  len := Sqrt(Sqr(v[0]) + Sqr(v[1]) + Sqr(v[2]));
  if len = 0 then
    exit;
  v     := Turn(v, True);
  reach := info.collbounds.radius;
  for i := 0 to 2 do
    if Abs(v[i]) > 1E-6 then
      reach := Min(reach, (info.collbounds.max[i] - info.collbounds.min[i]) / 2 / Abs(v[i]) * len);
  reach := reach + MARGIN;
end;

// Textos de un objeto y lo que ocupan.
procedure Measure(var tag: TTag);
var
  i: integer;
begin
  tag.parts[0] := nil;
  tag.parts[1] := nil;
  with city.IPL[tag.ipl].InstObjects[tag.item] do
  begin
    if opt_tagnotes and (note <> '') then
      tag.parts[0] := TagText(note);
    if opt_tagstatic and isstatic then
      tag.parts[1] := TagText(Tr(STATIC_TEXT));
  end;
  tag.w := 0;
  tag.h := 0;
  for i := 0 to 1 do
    if tag.parts[i] <> nil then
    begin
      tag.w := Max(tag.w, tag.parts[i].w * tag.size / FONT_PX);
      tag.h := tag.h + tag.parts[i].h * tag.size / FONT_PX;
    end;
end;

procedure LoadQueries;
begin
  queriesready        := True;
  glGenQueries        := wglGetProcAddress('glGenQueries');
  glBeginQuery        := wglGetProcAddress('glBeginQuery');
  glEndQuery          := wglGetProcAddress('glEndQuery');
  glGetQueryObjectuiv := wglGetProcAddress('glGetQueryObjectuiv');
end;

// Si lo que hay delante deja ver el sitio del texto. Entre Begin2D y End2D. Sin
// consultas de oclusion en la tarjeta, siempre.
function Uncovered(const tag: TTag; vieww, viewh: integer): boolean;
var
  value: GLuint;
  samples: GLint;
  x, y, w, h, z: double;
begin
  if (Assigned(glGenQueries) and Assigned(glBeginQuery) and Assigned(glEndQuery) and Assigned(glGetQueryObjectuiv)) = False then
    exit(True);
  if tag.item > High(sights) then
    SetLength(sights, tag.item + 256);
  with sights[tag.item] do
  begin
    if frame <> u_tags.frame - 1 then
    begin
      asked := False;   // lo que se supiera es de otro momento
      clear := False;
    end;
    frame := u_tags.frame;
    if query = 0 then
      glGenQueries(1, @query);
    if asked then
    begin
      glGetQueryObjectuiv(query, RESULT_AVAILABLE, @value);
      if value <> 0 then
      begin
        glGetQueryObjectuiv(query, RESULT_, @value);
        clear := value >= MIN_SEEN * area;
        asked := False;
      end;
    end;
    if asked = False then
    begin
      x := Max(0, tag.x - tag.w / 2);
      y := Max(0, tag.y - tag.h / 2);
      w := Min(vieww, tag.x + tag.w / 2) - x;
      h := Min(viewh, tag.y + tag.h / 2) - y;
      samples := 0;
      glGetIntegerv(GL_SAMPLES_ARB, @samples);   // con suavizado cuenta varias por pixel
      area := w * h * Max(1, samples);
      z    := 1 - 2 * tag.depth;                 // en la proyeccion de Begin2D
      glBeginQuery(SAMPLES_PASSED, query);
      glBegin(GL_QUADS);
      glVertex3d(x, y, z);
      glVertex3d(x + w, y, z);
      glVertex3d(x + w, y + h, z);
      glVertex3d(x, y + h, z);
      glEnd;
      glEndQuery(SAMPLES_PASSED);
      asked := True;
    end;
    Result := clear;
  end;
end;

// Deja en tags solo los que no estan tapados.
procedure DropCovered(vieww, viewh: integer);
var
  i, n: integer;
begin
  if queriesready = False then
    LoadQueries;
  Inc(frame);
  glPushAttrib(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT or GL_ENABLE_BIT);
  glColorMask(False, False, False, False);   // se cuenta sin dibujar nada
  glEnable(GL_DEPTH_TEST);
  glDepthFunc(GL_LEQUAL);
  n := 0;
  for i := 0 to tagcount - 1 do
    if Uncovered(tags[i], vieww, viewh) then
    begin
      tags[n] := tags[i];
      Inc(n);
    end;
  tagcount := n;
  glPopAttrib;
end;

// Apunta en tags los que se leerian desde donde esta la camara.
procedure FindTags(vieww, viewh: integer);
var
  proj, modl: TMatrix4d;
  viewport: TVector4i;
  camera_, center: TVector3d;
  eye: array[0..2] of double;   // el centro, visto desde la camara
  reach, distance, near_: double;
  L, i, k: integer;
  tag: TTag;
  last: TINST;   // la ultima pieza de un prefab
begin
  last     := nil;
  tagcount := 0;
  L := High(city.IPL);   // los creados van todos en el ultimo
  if L < 0 then
    exit;
  glGetDoublev(GL_PROJECTION_MATRIX, @proj);
  glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
  glGetIntegerv(GL_VIEWPORT, @viewport);
  for k := 0 to 2 do
    camera_[k] := Camera.Position[k];
  for i := 0 to High(city.IPL[L].InstObjects) do
  begin
    if HasTag(city.IPL[L].InstObjects[i]) = False then
      continue;
    with city.IPL[L].InstObjects[i] do
      if prefab > 0 then
      begin   // lo puesto al prefab entero se lee una vez, no en cada pieza
        if (last <> nil) and (last.prefab = prefab) and (last.note = note) and (last.isstatic = isstatic) then
          continue;
        last := city.IPL[L].InstObjects[i];
      end;
    Middle(city.IPL[L].InstObjects[i], camera_, center, reach);
    for k := 0 to 2 do
      eye[k] := modl[0][k] * center[0] + modl[1][k] * center[1] + modl[2][k] * center[2] + modl[3][k];
    if eye[2] >= 0 then
      continue;   // detras de la camara
    distance := Sqrt(Sqr(eye[0]) + Sqr(eye[1]) + Sqr(eye[2]));
    // delante del objeto, para que el mismo no lo tape
    near_    := Max(0.01, distance - Min(reach, distance / 2));
    tag.size := Min(MAX_SIZE, WORLD_SIZE * proj[1][1] * viewh / 2 / near_);
    if tag.size < MIN_SIZE then
      continue;
    if gluProject(center[0], center[1], center[2], modl, proj, viewport, @tag.x, @tag.y, @tag.depth) = 0 then
      continue;
    tag.x := tag.x - viewport[0];
    tag.y := viewh - (tag.y - viewport[1]);
    if (tag.x < 0) or (tag.y < 0) or (tag.x >= vieww) or (tag.y >= viewh) then
      continue;
    // la profundidad de ese punto mas cercano, en la misma linea de vision
    eye[2]    := eye[2] * near_ / distance;
    tag.depth := EnsureRange(((proj[2][2] * eye[2] + proj[3][2]) / -eye[2] + 1) / 2, 0, 1);
    tag.distance := near_;
    tag.ipl      := L;
    tag.item     := i;
    Measure(tag);
    if tagcount = Length(tags) then
      SetLength(tags, tagcount + 64);
    tags[tagcount] := tag;
    Inc(tagcount);
  end;
end;

function FartherFirst(a, b: pointer): integer;
begin
  Result := Sign(PTag(b).distance - PTag(a).distance);
end;

procedure DrawTag(const tag: TTag);
var
  scale, x, y, gap: double;
  i: integer;
begin
  scale := tag.size / FONT_PX;
  gap   := PAD * tag.size;
  x := Round(tag.x - tag.w / 2);
  y := Round(tag.y - tag.h / 2);

  glDisable(GL_TEXTURE_2D);
  glColor4f(0.08, 0.09, 0.10, 0.72);
  glBegin(GL_QUADS);
  glVertex2d(x - 2 * gap, y - gap / 2);
  glVertex2d(x + tag.w + 2 * gap, y - gap / 2);
  glVertex2d(x + tag.w + 2 * gap, y + tag.h + gap / 2);
  glVertex2d(x - 2 * gap, y + tag.h + gap / 2);
  glEnd;

  glEnable(GL_TEXTURE_2D);
  for i := 0 to 1 do
  begin
    if tag.parts[i] = nil then
      continue;
    if i = 0 then
      glColor4f(1, 1, 1, 1)
    else
      glColor4f(1, 0.85, 0.1, 1);   // el amarillo de lo activo, como en DrawNote
    glBindTexture(GL_TEXTURE_2D, tag.parts[i].texture);
    with tag.parts[i] do
    begin
      x := Round(tag.x - w * scale / 2);
      glBegin(GL_QUADS);
      glTexCoord2d(0, 0);
      glVertex2d(x, y);
      glTexCoord2d(w / tw, 0);
      glVertex2d(x + w * scale, y);
      glTexCoord2d(w / tw, h / th);
      glVertex2d(x + w * scale, y + h * scale);
      glTexCoord2d(0, h / th);
      glVertex2d(x, y + h * scale);
      glEnd;
      y := y + h * scale;
    end;
  end;
end;

procedure DrawTags(vieww, viewh: integer);
var
  order: TList;
  i: integer;
begin
  tagcount := 0;
  if (opt_tagnotes or opt_tagstatic) = False then
    exit;
  if texts.Count > MAX_CACHED then
  begin
    for i := 0 to texts.Count - 1 do
      texts.Objects[i].Free;
    texts.Clear;
  end;
  FindTags(vieww, viewh);
  if tagcount = 0 then
    exit;
  order := TList.Create;
  try
    Begin2D(vieww, viewh);
    DropCovered(vieww, viewh);
    for i := 0 to tagcount - 1 do
      order.Add(@tags[i]);
    order.Sort(FartherFirst);
    for i := 0 to order.Count - 1 do
      DrawTag(PTag(order[i])^);
    End2D;
  finally
    order.Free;
  end;
end;

function TagShown(ipl, item: integer): boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to tagcount - 1 do
    Result := Result or ((tags[i].ipl = ipl) and (tags[i].item = item));
end;

initialization
  texts := TStringList.Create;
  texts.CaseSensitive := True;
  texts.Sorted        := True;

finalization
  texts.Free;   // las texturas se van con la ventana

end.
