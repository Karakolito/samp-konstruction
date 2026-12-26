{ El personaje 0 (CJ), con el que se ven las posiciones guardadas (u_rawpos).

  No tiene modelo propio: el juego lo monta con las piezas de ropa de models\player.img,
  que son mallas con huesos. Aqui se juntan las de su ropa de fabrica, quietas en la
  primera postura de la animacion de reposo, y se devuelven como un .dff y un .txd
  corrientes, para que el resto del editor los trate como los de cualquier objeto.

    SkinModel(dir), SkinTextures(dir)   dir: la carpeta del juego. Hay que liberar lo que
                                        devuelven. Lanzan una excepcion si falta algo. }
unit u_skin;

{$mode delphi}

interface

uses
  Classes, SysUtils, VectorTypes;

const
  SKIN_NAME = 'cj_skin';   // con el que se guarda su textura

function SkinModel(const dir: string): TMemoryStream;
function SkinTextures(const dir: string): TMemoryStream;

implementation

uses
  u_modelanim;

const
  CHUNK_STRUCT     = $1;
  CHUNK_STRING     = $2;
  CHUNK_EXTENSION  = $3;
  CHUNK_TEXTURE    = $6;
  CHUNK_MATERIAL   = $7;
  CHUNK_MATERIALS  = $8;
  CHUNK_FRAMES     = $E;
  CHUNK_GEOMETRY   = $F;
  CHUNK_CLUMP      = $10;
  CHUNK_ATOMIC     = $14;
  CHUNK_NATIVE     = $15;
  CHUNK_TXD        = $16;
  CHUNK_GEOMETRIES = $1A;
  CHUNK_SKIN       = $116;
  CHUNK_HANIM      = $11E;
  CHUNK_BINMESH    = $50E;
  CHUNK_NAME       = $253F2FE;
  RW_VERSION       = $1803FFFF;

  BUILD = 'Normal';          // cada pieza trae tres cuerpos: Normal, Fat y Ripped
  POSE = 'idle_stance';
  PARTS: array[0..4, 0..1] of string = (   // pieza y su textura en SkinTextures
    ('vest', 'cj_torso'), ('head', 'cj_face'), ('hands', 'cj_torso'), ('jeans', 'cj_legs'), ('sneaker', 'cj_feet'));
  // textura, y de donde sale: archivo y nombre de la piel, y la ropa que va encima
  SKINS: array[0..3, 0..4] of string = (
    ('cj_torso', 'player_torso', 'torso', 'vest', 'vest'),
    ('cj_face', 'player_face', 'face', '', ''),
    ('cj_legs', 'player_legs', 'legs', 'jeansdenim', 'legs'),
    ('cj_feet', 'player_feet', 'foot', 'sneakerbincblk', 'sneakerbincblk'));

  NATIVE_NAME   = 32;        // del comienzo de la textura a su nombre...
  NATIVE_DEPTH  = 12 + 12 + 84;
  NATIVE_PIXELS = 116;       // ... y a sus pixeles

type
  TChunk = record
    at, stop: integer;       // su contenido
  end;

function ReadInt(data: PByte; at: integer): integer;
begin
  Move(data[at], Result, 4);
end;

function ReadFloat(data: PByte; at: integer): single;
begin
  Move(data[at], Result, 4);
end;

function ReadName(data: PByte; at, size: integer): string;
begin
  SetString(Result, PAnsiChar(@data[at]), size);
  if Pos(#0, Result) > 0 then
    Result := Copy(Result, 1, Pos(#0, Result) - 1);
end;

// El siguiente trozo de ese tipo entre at y stop, sin entrar en los demas. at queda detras.
function Next(data: PByte; tag: integer; var at: integer; stop: integer; out chunk: TChunk): boolean;
var
  found, size: integer;
begin
  Result := False;
  while (Result = False) and (at + 12 <= stop) do
  begin
    found := ReadInt(data, at);
    size  := ReadInt(data, at + 4);
    if (size < 0) or (size > stop - at - 12) then
      exit;
    chunk.at   := at + 12;
    chunk.stop := at + 12 + size;
    at         := chunk.stop;
    Result     := found = tag;
  end;
end;

// El primero de ese tipo dentro de otro.
function Need(data: PByte; tag: integer; const where: TChunk): TChunk;
var
  at: integer;
begin
  at := where.at;
  if Next(data, tag, at, where.stop, Result) = False then
    raise Exception.Create('player.img: unknown model format');
end;

function ReadPlayerFile(const dir, name: string): TMemoryStream;
type
  TEntry = packed record
    start: longword;
    size, size2: word;
    name: array[0..23] of ansichar;
  end;
var
  img: TFileStream;
  entry: TEntry;
  i, count: integer;
  magic: array[0..3] of ansichar;
begin
  img := TFileStream.Create(dir + '\models\player.img', fmOpenRead or fmShareDenyNone);
  try
    img.ReadBuffer(magic, 4);
    img.ReadBuffer(count, 4);
    for i := 1 to count do
    begin
      img.ReadBuffer(entry, SizeOf(entry));
      if SameText(ReadName(@entry.name, 0, 24), name) = False then
        continue;
      Result := TMemoryStream.Create;
      try
        img.Position := int64(entry.start) * 2048;
        Result.CopyFrom(img, int64(entry.size) * 2048);
        exit;
      except
        Result.Free;
        raise;
      end;
    end;
  finally
    img.Free;
  end;
  raise Exception.Create('player.img: missing ' + name);
end;

{ ---- Escritura ---- }

procedure Put(out_: TStream; const values: array of integer);
begin
  out_.WriteBuffer(values, SizeOf(values));
end;

// Abre un trozo; Close le pone el tamano.
function Open(out_: TStream; tag: integer): int64;
begin
  Result := out_.Position;
  Put(out_, [tag, 0, integer(RW_VERSION)]);
end;

procedure Close(out_: TStream; start: int64);
var
  size: integer;
  stop: int64;
begin
  stop := out_.Position;
  size := stop - start - 12;
  out_.Position := start + 4;
  out_.WriteBuffer(size, 4);
  out_.Position := stop;
end;

procedure PutChunk(out_: TStream; tag: integer; const values: array of integer);
var
  start: int64;
begin
  start := Open(out_, tag);
  if Length(values) > 0 then
    Put(out_, values);
  Close(out_, start);
end;

// Con ceros detras hasta ser multiplo de 4.
procedure PutString(out_: TStream; const text: string);
var
  start: int64;
  padded: string;
begin
  padded := text + #0;
  while Length(padded) mod 4 <> 0 do
    padded := padded + #0;
  start := Open(out_, CHUNK_STRING);
  out_.WriteBuffer(padded[1], Length(padded));
  Close(out_, start);
end;

{ ---- Piezas ---- }

// Anade a out_ la malla de una pieza, con sus vertices ya en la postura.
procedure AddPart(out_: TStream; const dir, name, texture: string; anim: TFrameAnim);
const
  ONE = $3F800000;     // 1.0
type
  TBone = record
    id, parent: integer;
    world: TMatrix4f;
  end;
var
  file_: TMemoryStream;
  data: PByte;
  clump, frames, part, geometry, body, skin, mesh: TChunk;
  bones: array of TBone;
  order: array of integer;           // id de cada hueso, segun los numera la malla
  moves: array of TMatrix4f;         // de la postura original a esta
  at, i, k, n, c, count, vertices, triangles, verts, normals, weights, bind: integer;
  found: boolean;
  start, inner: int64;
  own: string;

  // Las piezas de un hueso: nombre y numero.
  procedure ReadBone(index: integer; const where: TChunk);
  var
    p, j: integer;
    piece: TChunk;
  begin
    p := where.at;
    if Next(data, CHUNK_NAME, p, where.stop, piece) and (index = 1) then
      own := Trim(ReadName(data, piece.at, piece.stop - piece.at));
    p := where.at;
    if Next(data, CHUNK_HANIM, p, where.stop, piece) then
    begin
      bones[index].id := ReadInt(data, piece.at + 4);
      p := ReadInt(data, piece.at + 8);
      if p > 0 then     // el primero trae la lista de todos
      begin
        SetLength(order, p);
        for j := 0 to p - 1 do
          order[j] := ReadInt(data, piece.at + 20 + 12 * j);
      end;
    end;
  end;

  function ReadMatrix(at, columns: integer): TMatrix4f;
  var
    row, column: integer;
  begin
    FillChar(Result, SizeOf(Result), 0);
    for row := 0 to 3 do
      for column := 0 to 2 do
        Result[row][column] := ReadFloat(data, at + 4 * (row * columns + column));
    Result[3][3] := 1;
  end;

  // Cambia un vertice, o una normal, por la mezcla de lo que hacen con el sus huesos.
  procedure Move_(at, vertex: integer; place: single);
  var
    old, new: array[0..2] of single;
    b, axis, from: integer;
    weight: single;
  begin
    Move(data[at], old, 12);
    FillChar(new, SizeOf(new), 0);
    for b := 0 to 3 do
    begin
      weight := ReadFloat(data, weights + 16 * vertex + 4 * b);
      from   := data[weights - 4 * vertices + 4 * vertex + b];
      if (weight > 0) and (from <= High(moves)) then
        for axis := 0 to 2 do
          new[axis] := new[axis] + weight * (old[0] * moves[from][0][axis] + old[1] * moves[from][1][axis] +
            old[2] * moves[from][2][axis] + place * moves[from][3][axis]);
    end;
    Move(new, data[at], 12);
  end;

begin
  file_ := ReadPlayerFile(dir, name + '.dff');
  try
    data  := file_.Memory;
    at    := 0;
    found := False;
    while (found = False) and Next(data, CHUNK_CLUMP, at, file_.Size, clump) do
    begin
      frames := Need(data, CHUNK_FRAMES, clump);
      body   := Need(data, CHUNK_STRUCT, frames);
      count  := ReadInt(data, body.at);
      if (count <= 0) or (body.at + 4 + int64(count) * 56 > body.stop) then
        raise Exception.Create('player.img: unknown model format');
      SetLength(bones, count);
      own := '';
      k   := body.stop;
      n   := 0;
      for i := 0 to count - 1 do
        bones[i].id := -1;
      while (n < count) and Next(data, CHUNK_EXTENSION, k, frames.stop, part) do
      begin
        ReadBone(n, part);
        Inc(n);
      end;
      found := SameText(own, BUILD);
    end;
    if found = False then
      raise Exception.Create('player.img: unknown model format');

    for i := 0 to count - 1 do
      with bones[i] do
      begin
        world  := ReadMatrix(body.at + 4 + 56 * i, 3);
        parent := ReadInt(data, body.at + 4 + 56 * i + 48);
        if id >= 0 then
          anim.PoseBone(id, 0, world);
        if (parent >= 0) and (parent < i) then
          world := Combine(bones[parent].world, world);
      end;

    geometry := Need(data, CHUNK_GEOMETRY, Need(data, CHUNK_GEOMETRIES, clump));
    body     := Need(data, CHUNK_STRUCT, geometry);
    part     := Need(data, CHUNK_EXTENSION, geometry);
    skin     := Need(data, CHUNK_SKIN, part);
    mesh     := Need(data, CHUNK_BINMESH, part);

    triangles := ReadInt(data, body.at + 4);
    vertices  := ReadInt(data, body.at + 8);
    // cabecera, un mapa de coordenadas de textura, caras y esfera; despues van los vertices
    verts   := body.at + 16 + 8 * vertices + 8 * triangles + 24;
    normals := verts + 12 * vertices;
    count   := data[skin.at];
    weights := skin.at + 4 + data[skin.at + 1] + 4 * vertices;
    bind    := weights + 16 * vertices;
    if (normals + 12 * vertices > body.stop) or (bind + 64 * count > skin.stop) or (count > Length(order)) then
      raise Exception.Create('player.img: unknown model format');

    SetLength(moves, count);
    for i := 0 to count - 1 do
      for c := 0 to High(bones) do
        if bones[c].id = order[i] then
          moves[i] := Combine(bones[c].world, ReadMatrix(bind + 64 * i, 4));
    for i := 0 to vertices - 1 do
    begin
      Move_(verts + 12 * i, i, 1);
      Move_(normals + 12 * i, i, 0);
    end;

    count := ReadInt(data, Need(data, CHUNK_STRUCT, Need(data, CHUNK_MATERIALS, geometry)).at);
    start := Open(out_, CHUNK_GEOMETRY);
    out_.WriteBuffer(data[body.at - 12], body.stop - body.at + 12);
    // los materiales de la pieza no dicen la textura: la pone el juego segun la ropa
    inner := Open(out_, CHUNK_MATERIALS);
    n     := Open(out_, CHUNK_STRUCT);
    Put(out_, [count]);
    for c := 1 to count do
      Put(out_, [-1]);
    Close(out_, n);
    for c := 1 to count do
    begin
      i := Open(out_, CHUNK_MATERIAL);
      PutChunk(out_, CHUNK_STRUCT, [0, -1, 0, 1, ONE, ONE, ONE]);
      k := Open(out_, CHUNK_TEXTURE);
      PutChunk(out_, CHUNK_STRUCT, [$1102]);
      PutString(out_, texture);
      PutString(out_, '');
      PutChunk(out_, CHUNK_EXTENSION, []);
      Close(out_, k);
      PutChunk(out_, CHUNK_EXTENSION, []);
      Close(out_, i);
    end;
    Close(out_, inner);
    inner := Open(out_, CHUNK_EXTENSION);
    out_.WriteBuffer(data[mesh.at - 12], mesh.stop - mesh.at + 12);
    Close(out_, inner);
    Close(out_, start);
  finally
    file_.Free;
  end;
end;

function SkinModel(const dir: string): TMemoryStream;
const
  ONE = $3F800000;
var
  anim: TFrameAnim;
  ifp: TMemoryStream;
  clump, list, frames: int64;
  i, count: integer;
begin
  count  := Length(PARTS);
  Result := TMemoryStream.Create;
  anim   := nil;
  ifp    := TMemoryStream.Create;
  try
    try
      ifp.LoadFromFile(dir + '\anim\ped.ifp');
      anim  := TFrameAnim.Create(ifp, POSE);
      clump := Open(Result, CHUNK_CLUMP);
      PutChunk(Result, CHUNK_STRUCT, [count, 0, 0]);
      // una raiz y, de ella, un marco por pieza: en cada uno solo cabe una malla
      list   := Open(Result, CHUNK_FRAMES);
      frames := Open(Result, CHUNK_STRUCT);
      Put(Result, [count + 1]);
      for i := 0 to count do
        Put(Result, [ONE, 0, 0, 0, ONE, 0, 0, 0, ONE, 0, 0, 0, -Ord(i = 0), 0]);
      Close(Result, frames);
      for i := 0 to count do
        PutChunk(Result, CHUNK_EXTENSION, []);
      Close(Result, list);
      list := Open(Result, CHUNK_GEOMETRIES);
      PutChunk(Result, CHUNK_STRUCT, [count]);
      for i := 0 to count - 1 do
        AddPart(Result, dir, PARTS[i, 0], PARTS[i, 1], anim);
      Close(Result, list);
      for i := 0 to count - 1 do
      begin
        list := Open(Result, CHUNK_ATOMIC);
        PutChunk(Result, CHUNK_STRUCT, [i + 1, i, 5, 0]);
        PutChunk(Result, CHUNK_EXTENSION, []);
        Close(Result, list);
      end;
      PutChunk(Result, CHUNK_EXTENSION, []);
      Close(Result, clump);
      Result.Position := 0;
    except
      Result.Free;
      raise;
    end;
  finally
    anim.Free;
    ifp.Free;
  end;
end;

{ ---- Texturas ---- }

// Una textura de player.img, entera. Todas las que se usan son de 32 bits, sin comprimir.
function ReadNative(const dir, txd, name: string): TMemoryStream;
var
  file_: TMemoryStream;
  data: PByte;
  at: integer;
  chunk: TChunk;
begin
  file_ := ReadPlayerFile(dir, txd + '.txd');
  try
    data := file_.Memory;
    at   := 12;
    while Next(data, CHUNK_NATIVE, at, file_.Size, chunk) do
      if SameText(ReadName(data, chunk.at - 12 + NATIVE_NAME, 32), name) then
      begin
        if data[chunk.at - 12 + NATIVE_DEPTH] <> 32 then
          raise Exception.Create('player.img: unknown texture format');
        Result := TMemoryStream.Create;
        Result.WriteBuffer(data[chunk.at - 12], chunk.stop - chunk.at + 12);
        exit;
      end;
  finally
    file_.Free;
  end;
  raise Exception.Create('player.img: missing ' + name);
end;

function SkinTextures(const dir: string): TMemoryStream;
var
  skin, clothes: TMemoryStream;
  i, k, c, size, alpha: integer;
  below, above: PByte;
  name: array[0..31] of ansichar;
  start: int64;
begin
  Result := TMemoryStream.Create;
  try
    start := Open(Result, CHUNK_TXD);
    PutChunk(Result, CHUNK_STRUCT, [$20000 or Length(SKINS)]);
    for i := 0 to High(SKINS) do
    begin
      skin    := ReadNative(dir, SKINS[i, 1], SKINS[i, 2]);
      clothes := nil;
      try
        below := skin.Memory;
        if SKINS[i, 3] <> '' then
        begin
          clothes := ReadNative(dir, SKINS[i, 3], SKINS[i, 4]);
          above   := clothes.Memory;
          size    := ReadInt(below, NATIVE_PIXELS - 4);
          if (clothes.Size <> skin.Size) or (size < 0) or (NATIVE_PIXELS + size > skin.Size) then
            raise Exception.Create('player.img: unknown texture format');
          for k := 0 to size div 4 - 1 do
          begin
            alpha := above[NATIVE_PIXELS + 4 * k + 3];
            for c := NATIVE_PIXELS + 4 * k to NATIVE_PIXELS + 4 * k + 2 do
              below[c] := (above[c] * alpha + below[c] * (255 - alpha)) div 255;
          end;
        end;
        FillChar(name, SizeOf(name), 0);
        StrPLCopy(name, SKINS[i, 0], 31);
        Move(name, below[NATIVE_NAME], SizeOf(name));
        Result.WriteBuffer(below^, skin.Size);
      finally
        skin.Free;
        clothes.Free;
      end;
    end;
    PutChunk(Result, CHUNK_EXTENSION, []);
    Close(Result, start);
    Result.Position := 0;
  except
    Result.Free;
    raise;
  end;
end;

end.
