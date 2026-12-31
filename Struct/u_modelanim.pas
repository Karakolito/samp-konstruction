{ Lo que se mueve en un modelo, que RenderWareDFF no lee por si mismo:

  TModelAnim: emisores de particulas y luces (2dfx), nombres de las piezas y texturas que
  se desplazan (UV anim), leidos del .dff.
  TFrameAnim: una animacion de piezas de un .ifp (seccion "anim" de los .ide).

  Las matrices son como en OpenGL: cada fila es un eje y la ultima, la posicion. }
unit u_modelanim;

{$mode delphi}

interface

uses
  Classes, SysUtils, VectorTypes;

type
  TModelEmitter = record
    geometry: integer;
    position: TVector3f;
    name: string;               // efecto de effects.fxp
  end;

  // Una luz: el halo, la mancha que deja debajo y lo que alumbra a los objetos. Ver u_lights.
  TModelLight = record
    geometry: integer;
    position: TVector3f;
    color: array[0..3] of byte;
    far_: single;               // hasta donde se ve el halo
    range: single;              // alcance sobre los objetos, o 0
    halo, pool: single;         // medio ancho del halo y de la mancha, o 0
    show: byte;                 // como parpadea
    poolcolor: byte;            // parte del color que lleva la mancha, de 256
    flags: word;                // LF_, en u_lights
    drop: byte;                 // hasta donde baja la mancha; 0: lo normal
    look: array[0..2] of shortint;   // hacia donde mira, con LF_FACING
  end;

  TUVKey = record
    time: single;
    uv: array[0..5] of single;  // giro, escala u y v, sesgo, desplazamiento u y v
  end;

  TModelAnim = class
  private
    FUV: array of record
      name: string;
      duration: single;
      keys: array of TUVKey;
    end;
    FUses: array of record
      geometry, material: integer;
      name: string;
    end;
    FGeometry, FMaterial: integer;
    procedure Parse(data: PByte; at, stop: integer);
    procedure ReadEffects(data: PByte; at, stop: integer);
    procedure ReadUVAnim(data: PByte; at, stop: integer);
  public
    Emitters: array of TModelEmitter;
    Lights: array of TModelLight;
    FrameNames: array of string;    // '' si la pieza no tiene
    constructor Create(stream: TCustomMemoryStream);
    function HasUV: boolean;
    // Matriz de textura de un material en ese segundo; False si no se mueve.
    function UVMatrix(geometry, material: integer; seconds: double; out matrix: TMatrix4f): boolean;
  end;

  TFrameKey = record
    time: single;
    q: array[0..3] of single;
    moves: boolean;
    pos: TVector3f;
  end;

  TFrameAnim = class
  private
    FTracks: array of record
      name: string;
      bone: integer;    // en los personajes, el hueso que mueve
      keys: array of TFrameKey;
    end;
    FDuration: single;
    procedure PoseTrack(index: integer; seconds: double; var matrix: TMatrix4f);
  public
    // name: el del modelo. Lanza una excepcion si no esta en ese .ifp.
    constructor Create(stream: TCustomMemoryStream; const name: string);
    // Cambia matrix (la de reposo) por la de la pieza en ese segundo.
    procedure Pose(const frame: string; seconds: double; var matrix: TMatrix4f);
    // Lo mismo por el numero del hueso.
    procedure PoseBone(bone: integer; seconds: double; var matrix: TMatrix4f);
  end;

// child respecto a parent.
function Combine(const parent, child: TMatrix4f): TMatrix4f;

implementation

const
  CHUNK_STRUCT     = $1;
  CHUNK_EXTENSION  = $3;
  CHUNK_MATERIAL   = $7;
  CHUNK_MATERIALS  = $8;
  CHUNK_FRAMES     = $E;
  CHUNK_GEOMETRY   = $F;
  CHUNK_CLUMP      = $10;
  CHUNK_GEOMETRIES = $1A;
  CHUNK_ANIM       = $1B;
  CHUNK_UVDICT     = $2B;
  CHUNK_UVPLUGIN   = $135;
  CHUNK_2DFX       = $253F2F8;
  CHUNK_NAME       = $253F2FE;

  EFFECT_LIGHT    = 0;
  EFFECT_PARTICLE = 1;

function Combine(const parent, child: TMatrix4f): TMatrix4f;
var
  i, j, k: integer;
begin
  for i := 0 to 3 do
    for j := 0 to 3 do
    begin
      Result[i][j] := 0;
      for k := 0 to 3 do
        Result[i][j] := Result[i][j] + child[i][k] * parent[k][j];
    end;
end;

function ReadInt(data: PByte; at: integer): integer;
begin
  Move(data[at], Result, 4);
end;

function ReadFloat(data: PByte; at: integer): single;
begin
  Move(data[at], Result, 4);
end;

// Texto terminado en cero, de size bytes como mucho.
function ReadName(data: PByte; at, size: integer): string;
begin
  Result := '';
  while (size > 0) and (data[at] <> 0) do
  begin
    Result := Result + Chr(data[at]);
    Inc(at);
    Dec(size);
  end;
end;

// Segundo dentro de un ciclo de esa duracion.
function Wrapped(seconds: double; duration: single): single;
begin
  Result := 0;
  if duration > 0 then
    Result := seconds - Int(seconds / duration) * duration;
end;

{ ---- TModelAnim ---- }

constructor TModelAnim.Create(stream: TCustomMemoryStream);
begin
  FGeometry := -1;
  Parse(stream.Memory, 0, stream.Size);
end;

procedure TModelAnim.Parse(data: PByte; at, stop: integer);
var
  tag, size, last, k, start: integer;
begin
  while at + 12 <= stop do
  begin
    tag  := ReadInt(data, at);
    size := ReadInt(data, at + 4);
    Inc(at, 12);
    if (size < 0) or (size > stop - at) then
      exit;
    last := at + size;
    case tag of
      CHUNK_CLUMP, CHUNK_GEOMETRIES, CHUNK_MATERIALS, CHUNK_EXTENSION: Parse(data, at, last);
      CHUNK_GEOMETRY:
      begin
        Inc(FGeometry);
        FMaterial := -1;
        Parse(data, at, last);
      end;
      CHUNK_MATERIAL:
      begin
        Inc(FMaterial);
        Parse(data, at, last);
      end;
      CHUNK_FRAMES:
      begin
        // tras los datos va una extension por pieza, vacia si no tiene nombre
        start := at;
        while start + 12 <= last do
        begin
          k := ReadInt(data, start + 4);
          if ReadInt(data, start) = CHUNK_EXTENSION then
          begin
            SetLength(FrameNames, Length(FrameNames) + 1);
            Parse(data, start + 12, start + 12 + k);
          end;
          Inc(start, 12 + k);
        end;
      end;
      CHUNK_NAME:
        if Length(FrameNames) > 0 then
          FrameNames[High(FrameNames)] := Trim(ReadName(data, at, size));
      CHUNK_2DFX: ReadEffects(data, at, last);
      CHUNK_UVDICT:
      begin
        start := at;
        while start + 12 <= last do
        begin
          k := ReadInt(data, start + 4);
          if ReadInt(data, start) = CHUNK_ANIM then
            ReadUVAnim(data, start + 12, start + 12 + k);
          Inc(start, 12 + k);
        end;
      end;
      CHUNK_UVPLUGIN:
        if size >= 48 then   // cabecera, mascara de canales y nombre de la del primero
        begin
          SetLength(FUses, Length(FUses) + 1);
          FUses[High(FUses)].geometry := FGeometry;
          FUses[High(FUses)].material := FMaterial;
          FUses[High(FUses)].name     := ReadName(data, at + 16, 32);
        end;
    end;
    at := last;
  end;
end;

procedure TModelAnim.ReadEffects(data: PByte; at, stop: integer);
var
  count, kind, size: integer;
begin
  count := ReadInt(data, at);
  Inc(at, 4);
  while (count > 0) and (at + 20 <= stop) do
  begin
    kind := ReadInt(data, at + 12);
    size := ReadInt(data, at + 16);
    if (size < 0) or (at + 20 + size > stop) then
      exit;
    if (kind = EFFECT_PARTICLE) and (size > 0) then
    begin
      SetLength(Emitters, Length(Emitters) + 1);
      with Emitters[High(Emitters)] do
      begin
        geometry := FGeometry;
        Move(data[at], position, SizeOf(position));
        name     := ReadName(data, at + 20, size);
      end;
    end;
    if (kind = EFFECT_LIGHT) and (size >= 76) then
    begin
      SetLength(Lights, Length(Lights) + 1);
      with Lights[High(Lights)] do
      begin
        geometry  := FGeometry;
        Move(data[at], position, SizeOf(position));
        Move(data[at + 20], color, SizeOf(color));
        far_      := ReadFloat(data, at + 24);
        range     := ReadFloat(data, at + 28);
        halo      := ReadFloat(data, at + 32);
        pool      := ReadFloat(data, at + 36);
        show      := data[at + 40];
        poolcolor := data[at + 43];
        // en medio, los nombres de las texturas: en el juego son siempre las mismas
        flags     := data[at + 44] or (data[at + 94] shl 8);
        drop      := data[at + 93];
        if size >= 80 then
          Move(data[at + 95], look, SizeOf(look));
      end;
    end;
    Inc(at, 20 + size);
    Dec(count);
  end;
end;

procedure TModelAnim.ReadUVAnim(data: PByte; at, stop: integer);
const
  KEY_SIZE = 32;
var
  i, k, count, prev, roots, n: integer;
  nodes: array of integer;
begin
  if (stop - at < 88) or (ReadInt(data, at + 4) <> $1C1) then
    exit;
  count := ReadInt(data, at + 8);
  if at + 88 + count * KEY_SIZE > stop then
    exit;
  SetLength(FUV, Length(FUV) + 1);
  with FUV[High(FUV)] do
  begin
    duration := ReadFloat(data, at + 16);
    name     := ReadName(data, at + 24, 32);
    // puede llevar mezclados dos canales: solo interesa el primero. Cada clave
    // senala a la anterior de su canal, y las que empiezan uno, a ninguna.
    SetLength(nodes, count);
    SetLength(keys, count);
    roots := 0;
    n     := 0;
    for i := 0 to count - 1 do
    begin
      k    := at + 88 + i * KEY_SIZE;
      prev := ReadInt(data, k + 28);
      if (prev < 0) or (i = 0) then
      begin
        nodes[i] := roots;
        Inc(roots);
      end
      else if prev div KEY_SIZE < i then
        nodes[i] := nodes[prev div KEY_SIZE]
      else
        nodes[i] := 0;
      if nodes[i] = 0 then
      begin
        Move(data[k], keys[n], SizeOf(TUVKey));
        Inc(n);
      end;
    end;
    SetLength(keys, n);
  end;
end;

function TModelAnim.HasUV: boolean;
begin
  Result := (Length(FUses) > 0) and (Length(FUV) > 0);
end;

function TModelAnim.UVMatrix(geometry, material: integer; seconds: double; out matrix: TMatrix4f): boolean;
var
  i, a, k, c: integer;
  t, f, s, co: single;
  uv: array[0..5] of single;
begin
  Result := False;
  for i := 0 to High(FUses) do
    if (FUses[i].geometry = geometry) and (FUses[i].material = material) then
      for a := 0 to High(FUV) do
        with FUV[a] do
          if (name = FUses[i].name) and (Length(keys) > 0) then
          begin
            t := Wrapped(seconds, duration);
            k := 0;
            while (k < High(keys)) and (keys[k + 1].time <= t) do
              Inc(k);
            f := 0;
            if (k < High(keys)) and (keys[k + 1].time > keys[k].time) and (t > keys[k].time) then
              f := (t - keys[k].time) / (keys[k + 1].time - keys[k].time);
            for c := 0 to 5 do
            begin
              uv[c] := keys[k].uv[c];
              if f > 0 then
                uv[c] := uv[c] + (keys[k + 1].uv[c] - uv[c]) * f;
            end;
            s  := Sin(uv[0]);
            co := Cos(uv[0]);
            FillChar(matrix, SizeOf(matrix), 0);
            matrix[0][0] := co * uv[1];
            matrix[0][1] := s * uv[1];
            matrix[1][0] := -s * uv[2];
            matrix[1][1] := co * uv[2];
            matrix[2][2] := 1;
            matrix[3][0] := uv[4] + 0.5 - 0.5 * co + 0.5 * s;   // gira sobre el centro
            matrix[3][1] := uv[5] + 0.5 - 0.5 * s - 0.5 * co;
            matrix[3][3] := 1;
            exit(True);
          end;
end;

{ ---- TFrameAnim ---- }

constructor TFrameAnim.Create(stream: TCustomMemoryStream; const name: string);
var
  data: PByte;
  at, anims, objects, kind, count, size, i, k: integer;
  wanted: boolean;
  key: TFrameKey;
  packed_: array[0..7] of smallint;
begin
  data := stream.Memory;
  if (stream.Size < 36) or (ReadName(data, 0, 4) <> 'ANP3') then
    raise Exception.Create('Unknown animation format');
  anims := ReadInt(data, 32);
  at    := 36;
  while anims > 0 do
  begin
    wanted  := SameText(ReadName(data, at, 24), name);
    objects := ReadInt(data, at + 24);
    Inc(at, 36);
    while objects > 0 do
    begin
      kind  := ReadInt(data, at + 24);
      count := ReadInt(data, at + 28);
      case kind of      // con o sin posicion, en decimales o comprimido
        1: size := 20;
        2: size := 32;
        3: size := 10;
        4: size := 16;
        else
          raise Exception.Create('Unknown animation format');
      end;
      if (count < 0) or (at + 36 + int64(count) * size > stream.Size) then
        raise Exception.Create('Damaged animation');
      if wanted then
      begin
        SetLength(FTracks, Length(FTracks) + 1);
        FTracks[High(FTracks)].name := ReadName(data, at, 24);
        FTracks[High(FTracks)].bone := ReadInt(data, at + 32);
        SetLength(FTracks[High(FTracks)].keys, count);
      end;
      Inc(at, 36);
      if wanted then
        for i := 0 to count - 1 do
        begin
          key.moves := kind in [2, 4];
          FillChar(key.pos, SizeOf(key.pos), 0);
          if kind <= 2 then
          begin
            Move(data[at + i * size], key.q, 16);
            key.time := ReadFloat(data, at + i * size + 16);
            if key.moves then
              Move(data[at + i * size + 20], key.pos, 12);
          end
          else
          begin
            Move(data[at + i * size], packed_, size);
            for k := 0 to 3 do
              key.q[k] := packed_[k] / 4096;
            key.time := packed_[4] / 60;
            if key.moves then
              for k := 0 to 2 do
                key.pos[k] := packed_[5 + k] / 1024;
          end;
          FTracks[High(FTracks)].keys[i] := key;
          if key.time > FDuration then
            FDuration := key.time;
        end;
      Inc(at, count * size);
      Dec(objects);
    end;
    Dec(anims);
  end;
  if Length(FTracks) = 0 then
    raise Exception.Create('Animation not found');
end;

procedure TFrameAnim.Pose(const frame: string; seconds: double; var matrix: TMatrix4f);
var
  i: integer;
begin
  for i := 0 to High(FTracks) do
    if (Length(FTracks[i].keys) > 0) and SameText(FTracks[i].name, frame) then
    begin
      PoseTrack(i, seconds, matrix);
      exit;
    end;
end;

procedure TFrameAnim.PoseBone(bone: integer; seconds: double; var matrix: TMatrix4f);
var
  i: integer;
begin
  for i := 0 to High(FTracks) do
    if (Length(FTracks[i].keys) > 0) and (FTracks[i].bone = bone) then
    begin
      PoseTrack(i, seconds, matrix);
      exit;
    end;
end;

procedure TFrameAnim.PoseTrack(index: integer; seconds: double; var matrix: TMatrix4f);
var
  k, c: integer;
  t, f, len, sign, x, y, z, w: single;
  q: array[0..3] of single;
  a, b: TFrameKey;
begin
  with FTracks[index] do
  begin
    t := Wrapped(seconds, FDuration);
    k := 0;
    while (k < High(keys)) and (keys[k + 1].time <= t) do
      Inc(k);
    a := keys[k];
    b := a;
    f := 0;
    if (k < High(keys)) and (t > a.time) then
    begin
      b := keys[k + 1];
      if b.time > a.time then
        f := (t - a.time) / (b.time - a.time);
    end;

    // por el camino corto entre los dos giros
    sign := a.q[0] * b.q[0] + a.q[1] * b.q[1] + a.q[2] * b.q[2] + a.q[3] * b.q[3];
    if sign < 0 then
      sign := -1
    else
      sign := 1;
    len := 0;
    for c := 0 to 3 do
    begin
      q[c] := a.q[c] * (1 - f) + b.q[c] * sign * f;
      len  := len + q[c] * q[c];
    end;
    if len < 0.000001 then
      exit;
    len := Sqrt(len);
    x := q[0] / len;
    y := q[1] / len;
    z := q[2] / len;
    w := q[3] / len;
    matrix[0][0] := 1 - 2 * (y * y + z * z);
    matrix[0][1] := 2 * (x * y + w * z);
    matrix[0][2] := 2 * (x * z - w * y);
    matrix[1][0] := 2 * (x * y - w * z);
    matrix[1][1] := 1 - 2 * (x * x + z * z);
    matrix[1][2] := 2 * (y * z + w * x);
    matrix[2][0] := 2 * (x * z + w * y);
    matrix[2][1] := 2 * (y * z - w * x);
    matrix[2][2] := 1 - 2 * (x * x + y * y);
    if a.moves then
      for c := 0 to 2 do
        matrix[3][c] := a.pos[c] + (b.pos[c] - a.pos[c]) * f;
    exit;
  end;
end;

end.
