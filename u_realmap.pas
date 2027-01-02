{ El mapa "Realistic" del World Map y de "New Map": el mundo del juego visto desde arriba,
  dibujado con sus propios modelos. RealMap lo dibuja la primera vez, que tarda, y lo
  guarda en editor_mod_worldmap.jpg; borrar ese archivo hace que se dibuje de nuevo.
  AreaView dibuja igual, y en el momento, solo los alrededores de un punto.

  No salen los objetos creados, los interiores ni lo pequeno (MIN_DISTANCE, AREA_DISTANCE). Los modelos se
  cargan de uno en uno y se dibujan de golpe todas las veces que aparecen, asi que no hace
  falta tener el mundo entero en memoria. }
unit u_realmap;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, Forms;

// La imagen, que no hay que liberar, o nil si no se ha podido dibujar. El progreso se ve en
// el centro de view. Necesita el juego cargado.
function RealMap(view: TWinControl): Graphics.TBitmap;

// Una zona cuadrada de width unidades con ese centro, en una imagen de side puntos (multiplo
// de 16). Quien la pide la libera. nil si no se ha podido dibujar. top: la altura de lo que
// se ve en el centro, sea suelo o tejado; en el mar, 0.
function AreaView(x, y, width: double; side: integer; out top: single): Graphics.TBitmap;

implementation

uses
  Windows, OpenGL12, vectortypes, RenderWareDFF, u_Objects, u_objfinder, u_materials, u_mainpanels, u_worldmap, u_edit;

const
  SIDE         = 2048;    // de la imagen
  DETAIL       = 2;       // se dibuja a ese multiplo y se reduce, para suavizarla
  AREA_DETAIL  = 4;       // lo mismo, en AreaView
  MIN_DISTANCE = 60;      // DrawDist; lo que se deja de ver antes no se apreciaria
  AREA_DISTANCE = 30;     // lo mismo, en AreaView
  FAR_REACH    = 300;     // lo que puede sobresalir de su sitio un trozo de terreno
  NEAR_REACH   = 60;      // y lo que se deja de ver antes de FAR_REACH / 2
  SKY          = 600;     // de ahi para arriba son interiores
  DEEP         = 400;     // lo que se ve por debajo de 0
  NOON         = 12;      // los objetos que solo salen a ciertas horas
  BRIGHT       = 0.72;    // menos de 1 aclara: la luz guardada en los modelos es oscura
  STRIP        = 64;      // filas que se leen de una vez
  SPOT         = 1.5;     // la altura del centro es la de casi todo lo que hay a esa distancia
  FULL_LIGHT: array[0..3] of GLfloat = (1, 1, 1, 1);

var
  image: Graphics.TBitmap;

function CacheName: string;
begin
  Result := ChangeFileExt(Application.ExeName, '_worldmap.jpg');
end;

function OutAtNoon(obj: TOBJS): boolean;
begin
  if obj.TimeOn = obj.TimeOff then
    Result := True
  else if obj.TimeOn < obj.TimeOff then
    Result := (NOON >= obj.TimeOn) and (NOON < obj.TimeOff)
  else
    Result := (NOON >= obj.TimeOn) or (NOON < obj.TimeOff);
end;

// Los modelos que salen, cada uno con la lista de sus TINST. Los transparentes van al final y
// los que comparten texturas, seguidos: asi se leen menos veces.
// Solo los que pueden asomar en la zona de ese centro y mitad de lado.
function ListModels(cx, cy, half, mindistance: double): TStringList;
var
  lists: array of TList;
  l, i: integer;
  inst: TINST;
  obj: TOBJS;
  reach: double;
begin
  Result := TStringList.Create;
  SetLength(lists, Length(mainidelist));
  for l := 0 to High(city.IPL) do
    for i := 0 to High(city.IPL[l].InstObjects) do
    begin
      inst := city.IPL[l].InstObjects[i];
      if inst.added or inst.lodobject or (inst.Location[2] > SKY) or not (inst.int_id and $FF in [0, 13]) or
        (inst.id < 0) or (inst.id > High(mainidelist)) then
        continue;
      obj := mainidelist[inst.id];
      if (obj = nil) or (obj.DrawDist < mindistance) or not OutAtNoon(obj) then
        continue;
      reach := half + FAR_REACH;
      if obj.DrawDist < FAR_REACH / 2 then
        reach := half + NEAR_REACH;
      if (Abs(inst.Location[0] - cx) > reach) or (Abs(inst.Location[1] - cy) > reach) then
        continue;
      if lists[inst.id] = nil then
      begin
        lists[inst.id] := TList.Create;
        Result.AddObject(Format('%d %s %d', [Ord(obj.Flags and (4 or 8) <> 0), LowerCase(obj.TextureName), inst.id]), lists[inst.id]);
      end;
      lists[inst.id].Add(inst);
    end;
  Result.Sort;
end;

procedure DrawWater;
const
  CORNERS: array[0..3] of integer = (3, 2, 0, 1);
var
  i, k: integer;
begin
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_LIGHTING);
  glDisable(GL_ALPHA_TEST);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glColor4f(0.10, 0.22, 0.32, 0.8);    // deja ver el fondo cerca de la orilla
  glBegin(GL_QUADS);
  for i := 0 to High(city.Water) do
    for k := 0 to 3 do
      glVertex3fv(@city.Water[i].vertices[CORNERS[k]].pos[0]);
  glEnd;
end;

// card: nil si no hace falta ensenar el progreso.
procedure DrawWorld(models: TStringList; card: TLoadingCard);
var
  model: TModelPreview;
  matrix: TMatrix4f;
  msg: Windows.TMsg;
  i, k, id: integer;
  shown: QWord;
  water: boolean;
begin
  model := TModelPreview.Create;
  water := False;
  shown := 0;
  if card <> nil then
    card.Max := models.Count;
  try
    for i := 0 to models.Count - 1 do
    begin
      if (card <> nil) and (GetTickCount64 - shown > 100) then
      begin
        shown := GetTickCount64;
        card.Position := i;
        card.Update;
        Windows.PeekMessage(@msg, 0, 0, 0, Windows.PM_NOREMOVE);    // si no, Windows da el programa por colgado
      end;
      if (water = False) and (models[i][1] = '1') then
      begin
        water := True;
        glPushAttrib(GL_ALL_ATTRIB_BITS);
        DrawWater;
        glPopAttrib;
      end;
      id := TINST(TList(models.Objects[i])[0]).id;
      if model.Load(id) = False then
        continue;
      for k := 0 to TList(models.Objects[i]).Count - 1 do
      begin
        matrix := TINST(TList(models.Objects[i])[k]).Matrix;
        glPushMatrix;
        glMultMatrixf(@matrix[0, 0]);
        model.DrawBare;
        glPopMatrix;
      end;
    end;
  finally
    model.Free;
  end;
end;

// Pasa lo dibujado a la imagen, reducido y aclarado.
procedure ReadBack(image: Graphics.TBitmap; side, detail: integer);
var
  raw: array of byte;
  sum: array of integer;
  tone: array[0..255] of byte;
  line: PByte;
  y, x, c, top: integer;
  wide: integer;
begin
  for x := 0 to 255 do
    tone[x] := Round(255 * Power(x / 255, BRIGHT));
  wide := side * detail;
  SetLength(raw, wide * STRIP * 4);
  SetLength(sum, side * 3);
  image.PixelFormat := pf24bit;
  image.SetSize(side, side);
  glPixelStorei(GL_PACK_ALIGNMENT, 4);
  image.BeginUpdate;
  try
    for top := 0 to wide div STRIP - 1 do
    begin
      glReadPixels(0, top * STRIP, wide, STRIP, GL_BGRA_EXT, GL_UNSIGNED_BYTE, @raw[0]);
      for y := 0 to STRIP - 1 do
      begin
        if y mod DETAIL = 0 then
          FillChar(sum[0], Length(sum) * SizeOf(integer), 0);
        for x := 0 to wide - 1 do
          for c := 0 to 2 do
            Inc(sum[x div DETAIL * 3 + c], raw[(y * wide + x) * 4 + c]);
        if y mod DETAIL <> DETAIL - 1 then
          continue;
        line := image.ScanLine[SIDE - 1 - (top * STRIP + y) div DETAIL];   // OpenGL empieza por abajo
        for x := 0 to High(sum) do
          line[x] := tone[sum[x] div (DETAIL * DETAIL)];
      end;
    end;
  finally
    image.EndUpdate;
  end;
end;

// La altura del centro del lienzo: la mediana, por si justo ahi hay un cable o una rama.
function CenterHeight(size, count: integer): single;
var
  depth: array of GLfloat;
  value: GLfloat;
  i, k: integer;
begin
  SetLength(depth, count * count);
  glPixelStorei(GL_PACK_ALIGNMENT, 4);
  glReadPixels((size - count) div 2, (size - count) div 2, count, count, GL_DEPTH_COMPONENT, GL_FLOAT, @depth[0]);
  for i := 1 to High(depth) do
  begin
    value := depth[i];
    k := i;
    while (k > 0) and (depth[k - 1] > value) do
    begin
      depth[k] := depth[k - 1];
      Dec(k);
    end;
    depth[k] := value;
  end;
  Result := Math.Max(0.0, SKY - depth[High(depth) div 2] * (SKY + DEEP));
end;

// Dibuja esa zona en image. view: sobre que sale el progreso, o nil si es poca cosa.
function Draw_(image: Graphics.TBitmap; cx, cy, width: double; side, detail: integer; mindistance: double; view: TWinControl;
  out top: single): boolean;
var
  hidden: THiddenCanvas;
  models: TStringList;
  card: TLoadingCard;
  i: integer;
begin
  top    := 0;
  Result := MakeCanvas(side * detail, hidden);
  if Result = False then
    exit;
  models := ListModels(cx, cy, width / 2, mindistance);
  card   := nil;
  Screen.Cursor := crHourGlass;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glMatrixMode(GL_PROJECTION);
  glPushMatrix;
  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  try
    if view <> nil then
    begin
      card := TLoadingCard.Create(nil);
      card.Head   := Tr('Drawing the realistic map');
      card.Detail := Tr('Only this time: it is kept for the next ones.');
      card.ShowOver(view);
    end;
    glViewport(0, 0, side * detail, side * detail);
    glDisable(GL_SCISSOR_TEST);
    glEnable(GL_LIGHTING);          // como las vistas previas: ver RenderScene
    glDisable(GL_LIGHT0);
    glDisable(GL_LIGHT1);
    glLightModelfv(GL_LIGHT_MODEL_AMBIENT, @FULL_LIGHT);
    glEnable(GL_COLOR_MATERIAL);
    glColorMaterial(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE);
    PrelitLight(1);
    glDisable(GL_CULL_FACE);
    glDisable(GL_FOG);
    glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
    glEnable(GL_DEPTH_TEST);
    glDepthFunc(GL_LEQUAL);
    glDepthMask(True);
    glColorMask(True, True, True, True);
    glClearColor(0.08, 0.17, 0.25, 1);
    glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);
    glMatrixMode(GL_PROJECTION);
    glLoadIdentity;
    glOrtho(-width / 2, width / 2, -width / 2, width / 2, 0, SKY + DEEP);
    glMatrixMode(GL_MODELVIEW);
    glLoadIdentity;
    glTranslatef(-cx, -cy, -SKY);
    DrawWorld(models, card);
    ReadBack(image, side, detail);
    top := CenterHeight(side * detail, Max(1, Round(2 * SPOT * side * detail / width)));
  finally
    glMatrixMode(GL_PROJECTION);
    glPopMatrix;
    glMatrixMode(GL_MODELVIEW);
    glPopMatrix;
    glPopAttrib;
    FreeCanvas(hidden);
    Screen.Cursor := crDefault;
    card.Free;
    for i := 0 to models.Count - 1 do
      models.Objects[i].Free;
    models.Free;
  end;
end;

function AreaView(x, y, width: double; side: integer; out top: single): Graphics.TBitmap;
begin
  Result := Graphics.TBitmap.Create;
  if Draw_(Result, x, y, width, side, AREA_DETAIL, AREA_DISTANCE, nil, top) = False then
    FreeAndNil(Result);
end;

function RealMap(view: TWinControl): Graphics.TBitmap;
var
  jpg: TJPEGImage;
  top: single;
begin
  if image <> nil then
    exit(image);
  image := Graphics.TBitmap.Create;
  jpg   := TJPEGImage.Create;
  try
    if FileExists(CacheName) then
      try
        jpg.LoadFromFile(CacheName);
        image.Assign(jpg);
        exit(image);
      except
        on Exception do ;    // danado: se dibuja otra vez
      end;
    if Draw_(image, 0, 0, WORLD, SIDE, DETAIL, MIN_DISTANCE, view, top) = False then
    begin
      FreeAndNil(image);
      exit(nil);
    end;
    jpg.CompressionQuality := 90;
    jpg.Assign(image);
    try
      jpg.SaveToFile(CacheName);
    except
      on EStreamError do ;   // vale para esta vez
    end;
  finally
    jpg.Free;
  end;
  Result := image;
end;

end.
