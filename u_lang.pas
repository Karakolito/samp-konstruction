{ Idiomas. En el codigo los textos van en ingles, dentro de Tr: Tr('Save Map') da el del idioma
  elegido, o el mismo si no esta traducido.

  Cada idioma es un archivo .po (formato de gettext; se edita con Poedit):
    - los de la carpeta languages del codigo van dentro del programa, como recursos LANG_xx
      (<Resources> de editor_mod.lpi);
    - los que haya en una carpeta Languages junto al programa se suman. Con el mismo codigo que uno
      de dentro, lo sustituye: sirve para probar una traduccion sin compilar.
  En su cabecera, Language es el codigo y X-Language-Name, el nombre que se lee en las opciones.

  Las constantes no pueden llamar a Tr: se marcan con un comentario "tr" entre llaves tras el '=' y se
  traducen al usarlas. languages/update.py saca los textos del codigo, pone al dia los .po y los revisa.

  El idioma se lee una vez, al abrir el programa: los paneles ya creados no cambian. }
unit u_lang;

{$mode delphi}

interface

const
  EDITOR_KEY = 'SOFTWARE\JernejL\SAMP-MAPED\';   // donde se guardan las opciones, en el registro
  ENGLISH    = 'en';

type
  TLanguage = record
    code, name: string;
  end;

function Tr(const text: string): string;

function Languages: TArray<TLanguage>;     // el ingles, el primero
function LanguageNow: string;              // codigo del que se ve
function LanguageChosen: string;           // el de la proxima vez que se abra
procedure ChooseLanguage(const code: string);

implementation

uses
  Windows, Classes, SysUtils, Contnrs, Registry, Forms, LazFileUtils;

const
  RES_START  = 'LANG_';
  NAME_FIELD = 'X-Language-Name:';
  CODE_FIELD = 'Language:';

var
  ready: boolean = False;
  current: string = ENGLISH;
  texts: TFPStringHashTable = nil;         // nil en ingles

{ ---- Archivos .po ---- }

// Lo que va entre comillas en una linea, con sus \n, \" y \\.
function Unquoted(const line: string): string;
var
  i, last: integer;
begin
  Result := '';
  i    := Pos('"', line) + 1;
  last := Length(line);
  while (last > 0) and (line[last] <> '"') do
    Dec(last);
  while i < last do
  begin
    if (line[i] = '\') and (i + 1 < last) then
    begin
      Inc(i);
      case line[i] of
        'n': Result := Result + #10;
        't': Result := Result + #9;
        else Result := Result + line[i];
      end;
    end
    else
      Result := Result + line[i];
    Inc(i);
  end;
end;

// Los %d, %s, %.1f... de un texto, seguidos. Si no son los mismos que en ingles, Format fallaria.
function Places(const text: string): string;
var
  i, from, last: integer;
begin
  Result := '';
  i := 1;
  while i < Length(text) do
  begin
    if text[i] = '%' then
    begin
      from := i;
      Inc(i);
      // las teclas del tutorial, %undo%, pueden ir en otro orden
      last := i;
      while (last <= Length(text)) and (text[last] in ['a'..'z', '_']) do
        Inc(last);
      if (last - i > 2) and (last <= Length(text)) and (text[last] = '%') then
      begin
        i := last + 1;
        continue;
      end;
      while (i < Length(text)) and (text[i] in ['0'..'9', '.', ':', '-', '*']) do
        Inc(i);
      if text[i] in ['a'..'z', 'A'..'Z', '%'] then
        Result := Result + Copy(text, from, i - from + 1);
    end;
    Inc(i);
  end;
end;

// Un campo de la cabecera, que es la traduccion del texto vacio.
function Field(const head, name: string): string;
var
  lines: TStringList;
  i: integer;
begin
  Result := '';
  lines := TStringList.Create;
  try
    lines.Text := head;
    for i := 0 to lines.Count - 1 do
      if Pos(name, lines[i]) = 1 then
        Result := Trim(Copy(lines[i], Length(name) + 1, MaxInt));
  finally
    lines.Free;
  end;
end;

// Con table = nil solo lee la cabecera.
procedure ReadPo(source: TStream; table: TFPStringHashTable; out language: TLanguage);
var
  lines: TStringList;
  i: integer;
  line, id, text, head: string;
  intext, fuzzy, next_: boolean;

  procedure Keep;
  begin
    if id = '' then
    begin
      if head = '' then
        head := text;
    end
    else if (table <> nil) and (text <> '') and (fuzzy = False) and (Places(id) = Places(text)) and (table.Find(id) = nil) then
      table.Add(id, text);
    id     := '';
    text   := '';
    intext := False;
    fuzzy  := next_;
    next_  := False;
  end;

begin
  head   := '';
  id     := '';
  text   := '';
  intext := False;
  fuzzy  := False;
  next_  := False;
  lines  := TStringList.Create;
  try
    lines.LoadFromStream(source);
    for i := 0 to lines.Count - 1 do
    begin
      line := Trim(lines[i]);
      if (Pos('#,', line) = 1) and (Pos('fuzzy', line) > 0) then
        next_ := True            // es del que viene
      else if Pos('msgid ', line) = 1 then
      begin
        Keep;
        if (table = nil) and (head <> '') then
          break;
        id := Unquoted(line);
      end
      else if Pos('msgstr ', line) = 1 then
      begin
        intext := True;
        text   := Unquoted(line);
      end
      else if Copy(line, 1, 1) = '"' then
        if intext then
          text := text + Unquoted(line)
        else
          id := id + Unquoted(line);
    end;
    Keep;
  finally
    lines.Free;
  end;
  language.code := Field(head, CODE_FIELD);
  language.name := Field(head, NAME_FIELD);
  if language.name = '' then
    language.name := language.code;
end;

{ ---- Los que hay ---- }

type
  TSource = record
    language: TLanguage;
    from: string;            // recurso o archivo
    inside: boolean;
  end;

var
  sources: array of TSource;

function OpenSource(const from: string; inside: boolean): TStream;
begin
  if inside then
    Result := TResourceStream.Create(HInstance, from, RT_RCDATA)
  else
    Result := TFileStream.Create(from, fmOpenRead or fmShareDenyWrite);
end;

procedure AddSource(const from: string; inside: boolean);
var
  stream: TStream;
  found: TSource;
  i: integer;
begin
  found.from   := from;
  found.inside := inside;
  try
    stream := OpenSource(from, inside);
    try
      ReadPo(stream, nil, found.language);
    finally
      stream.Free;
    end;
  except
    on EStreamError do
      exit;                  // no se puede leer: como si no estuviera
  end;
  if (found.language.code = '') or SameText(found.language.code, ENGLISH) then
    exit;
  for i := 0 to High(sources) do
    if SameText(sources[i].language.code, found.language.code) then
    begin
      sources[i] := found;
      exit;
    end;
  SetLength(sources, Length(sources) + 1);
  sources[High(sources)] := found;
end;

function EachResource(module: HMODULE; kind, name: PChar; data: PtrInt): BOOL; stdcall;
begin
  Result := True;
  if (PtrUInt(name) > $FFFF) and (Pos(RES_START, string(name)) = 1) then
    AddSource(name, True);
end;

procedure FindSources;
var
  folder: string;
  search: TSearchRec;
begin
  EnumResourceNames(HInstance, RT_RCDATA, @EachResource, 0);
  folder := ExtractFilePath(Application.ExeName) + 'Languages\';
  if FindFirstUTF8(folder + '*.po', faAnyFile, search) = 0 then
    repeat
      if search.Attr and faDirectory = 0 then
        AddSource(folder + search.Name, False);
    until FindNextUTF8(search) <> 0;
  FindCloseUTF8(search);
end;

{ ---- El elegido ---- }

function LanguageChosen: string;
var
  reg: TRegistry;
begin
  Result := '';
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKeyReadOnly(EDITOR_KEY) and reg.ValueExists('language') then
      Result := reg.ReadString('language');
  finally
    reg.Free;
  end;
  if Result = '' then
    Result := ENGLISH;
end;

procedure ChooseLanguage(const code: string);
var
  reg: TRegistry;
begin
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(EDITOR_KEY, True) then
      reg.WriteString('language', code);
  finally
    reg.Free;
  end;
end;

// Con el primer texto que se pide: algunas unidades los usan ya al iniciarse.
procedure Prepare;
var
  i: integer;
  chosen: string;
  stream: TStream;
  language: TLanguage;
begin
  ready := True;
  FindSources;
  chosen := LanguageChosen;
  for i := 0 to High(sources) do
    if SameText(sources[i].language.code, chosen) then
    begin
      texts := TFPStringHashTable.CreateWith(4093, @RSHash);
      try
        stream := OpenSource(sources[i].from, sources[i].inside);
        try
          ReadPo(stream, texts, language);
        finally
          stream.Free;
        end;
        current := sources[i].language.code;
      except
        on EStreamError do
          FreeAndNil(texts);
      end;
      exit;
    end;
end;

function Languages: TArray<TLanguage>;
var
  i: integer;
begin
  if ready = False then
    Prepare;
  SetLength(Result, Length(sources) + 1);
  Result[0].code := ENGLISH;
  Result[0].name := 'English';
  for i := 0 to High(sources) do
    Result[i + 1] := sources[i].language;
end;

function LanguageNow: string;
begin
  if ready = False then
    Prepare;
  Result := current;
end;

function Tr(const text: string): string;
var
  node: THTStringNode;
begin
  if ready = False then
    Prepare;
  Result := text;
  if (texts = nil) or (text = '') then
    exit;
  node := THTStringNode(texts.Find(text));
  if node <> nil then
    Result := node.Data;
end;

finalization
  texts.Free;
end.
