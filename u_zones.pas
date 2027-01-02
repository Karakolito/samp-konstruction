{ En que parte de San Andreas cae un punto, con los nombres que ensena el juego. Las zonas salen de
  data\info.zon y los nombres, de text\american.gxt:
    PlaceAt(carpeta, x, y, z, name, region)   'Ganton', 'Los Santos'
  Los archivos se leen la primera vez. Si falta alguno, los nombres quedan vacios. }
unit u_zones;

{$mode delphi}

interface

// region: la ciudad o el condado; vacio si no hay, o si name ya es ese.
procedure PlaceAt(const folder: string; x, y, z: double; out name, region: string);

implementation

uses
  u_lang, Classes, SysUtils, Math, crc;

const
  BIG      = 1.5e6;     // las zonas mayores son las ciudades y los condados
  INSIDE_Z = 900;       // los interiores estan mas arriba, y no son de la zona que tienen debajo

type
  TZone = record
    x1, y1, x2, y2: double;
    name: string;
  end;

var
  zones: array of TZone;     // de menor a mayor
  loadedfrom: string;

// Los textos de la tabla MAIN de un .gxt de San Andreas: "TABL", "TKEY" (sitio y CRC de cada nombre) y "TDAT".
procedure ReadNames(const filename: string; keys: TStrings);
var
  data: TMemoryStream;
  bytes: PByte;
  size: int64;
  table, count, texts, i, k, at: longword;
  hashes: array of longword;
  key: string;

  function Long_(offset: int64): longword;
  begin
    if offset + 4 > size then
      raise EReadError.Create('gxt');
    Result := PLongWord(bytes + offset)^;
  end;

begin
  data := TMemoryStream.Create;
  try
    data.LoadFromFile(filename);
    bytes := data.Memory;
    size  := data.Size;
    table := Long_(20);                        // la primera tabla es MAIN
    count := Long_(int64(table) + 4) div 8;
    texts := table + 8 + count * 8 + 8;
    SetLength(hashes, keys.Count);
    for k := 0 to keys.Count - 1 do
    begin
      key       := UpperCase(keys.Names[k]);
      hashes[k] := not crc32(crc32(0, nil, 0), PByte(PChar(key)), Length(key));
    end;
    for i := 0 to count - 1 do
      for k := 0 to High(hashes) do
        if Long_(int64(table) + 12 + i * 8) = hashes[k] then
        begin
          at  := texts + Long_(int64(table) + 8 + i * 8);
          key := '';
          while (at < size) and (bytes[at] <> 0) do
          begin
            key := key + Chr(bytes[at]);
            Inc(at);
          end;
          if key <> '' then           // con '' se quitaria de la lista
            keys.ValueFromIndex[k] := key;
        end;
  finally
    data.Free;
  end;
end;

function Area(const zone: TZone): double;
begin
  Result := (zone.x2 - zone.x1) * (zone.y2 - zone.y1);
end;

procedure Load(const folder: string);
var
  lines, parts, keys: TStringList;
  i, k: integer;
  zone: TZone;
  dots: TFormatSettings;       // con punto decimal, como el archivo
begin
  loadedfrom := folder;
  dots := DefaultFormatSettings;
  dots.DecimalSeparator := '.';
  zones := nil;
  lines := TStringList.Create;
  parts := TStringList.Create;
  keys  := TStringList.Create;
  try
    try
      // nombre, tipo, x1, y1, z1, x2, y2, z2, isla, texto
      lines.LoadFromFile(folder + '\data\info.zon');
      parts.StrictDelimiter := True;
      for i := 0 to lines.Count - 1 do
      begin
        parts.DelimitedText := StringReplace(lines[i], ' ', '', [rfReplaceAll]);
        if (parts.Count >= 10) and (keys.IndexOfName(parts[9]) < 0) then
          keys.Add(parts[9] + '=?');
      end;
      ReadNames(folder + '\text\american.gxt', keys);
      for i := 0 to lines.Count - 1 do
      begin
        parts.DelimitedText := StringReplace(lines[i], ' ', '', [rfReplaceAll]);
        if (parts.Count < 10) or (keys.Values[parts[9]] = '?') then
          continue;
        zone.x1 := Min(StrToFloat(parts[2], dots), StrToFloat(parts[5], dots));
        zone.x2 := Max(StrToFloat(parts[2], dots), StrToFloat(parts[5], dots));
        zone.y1 := Min(StrToFloat(parts[3], dots), StrToFloat(parts[6], dots));
        zone.y2 := Max(StrToFloat(parts[3], dots), StrToFloat(parts[6], dots));
        zone.name := keys.Values[parts[9]];
        SetLength(zones, Length(zones) + 1);
        k := High(zones);
        while (k > 0) and (Area(zones[k - 1]) > Area(zone)) do
        begin
          zones[k] := zones[k - 1];
          Dec(k);
        end;
        zones[k] := zone;
      end;
    except
      on EStreamError do ;      // no estan, o no son los del juego
      on EConvertError do ;
    end;
  finally
    lines.Free;
    parts.Free;
    keys.Free;
  end;
end;

procedure PlaceAt(const folder: string; x, y, z: double; out name, region: string);
var
  i: integer;
begin
  name   := '';
  region := '';
  if loadedfrom <> folder then
    Load(folder);
  if zones = nil then
    exit;
  if z >= INSIDE_Z then
  begin
    name := Tr('Interior');
    exit;
  end;
  for i := 0 to High(zones) do
    if (x >= zones[i].x1) and (x <= zones[i].x2) and (y >= zones[i].y1) and (y <= zones[i].y2) then
      if Area(zones[i]) > BIG then
      begin
        region := zones[i].name;
        break;
      end
      else if name = '' then
        name := zones[i].name;
  if name = '' then
  begin
    name   := region;
    region := '';
  end;
  if name = '' then
    name := 'San Andreas';      // el mar, fuera de todas
end;

end.
