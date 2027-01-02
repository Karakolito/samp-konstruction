{ Texturas, colores y textos puestos en los objetos, como SetObjectMaterial y
  SetObjectMaterialText de SA-MP.

  Cada objeto guarda los suyos en TINST.newmaterials. El index es la posicion del
  material en el modelo, de 0 a 15. Una textura se nombra por su TXD, su nombre y
  un modelo que use ese TXD: SA-MP lo carga a traves de ese modelo. Con el modelo
  -1 se conserva la textura y solo cambia el color.

  Twnd_materials es el cuadro para elegir el index. Sale junto al Texture Finder
  mientras haya un objeto seleccionado; Sync lo muestra y lo oculta. Su color y su
  texto se cambian en Twnd_colortext.

  Tambien sirven para un objeto que no esta en el mapa, como los del pincel: con SetGuest
  los cambios van a ese y no a lo seleccionado, y no se pueden deshacer. }
unit u_materials;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Types, Graphics, Controls, Forms, StdCtrls, ExtCtrls, OpenGL12, RenderWareDFF,
  u_Objects, u_overlay, u_theme, u_objfinder;

const
  MAX_MATERIALS = 16;

type
  // Cambia un material de un objeto. remove: que recupere el original.
  TMaterialEdit = procedure(var material: TObjectMaterial; var remove: boolean) of object;

  // Uno de los objetos que se cambian. ipl: -1 si no esta en el mapa.
  TSubject = record
    ipl, item: integer;
    inst: TINST;
  end;
  TSubjects = array of TSubject;

  Twnd_materials = class(TOverlayPanel)
  private
    FGuest: TINST;              // ver SetGuest
    FGuestModel: TModelPreview;
    FScroll: TScrollBox;
    FBox: TPaintBox;
    FCount: integer;
    FNames: array[0..MAX_MATERIALS - 1] of string;
    FThumbs: array[0..MAX_MATERIALS - 1] of TBitmap;
    FNotes: array[0..MAX_MATERIALS - 1] of string;        // que ha cambiado, o ''
    FColors: array[0..MAX_MATERIALS - 1] of longword;     // ARGB; 0 = el del modelo
    FShown: string;         // lo que se esta mostrando, para saber si ha cambiado
    FMessage: string;
    FLive: string;          // cambio que sigue en marcha, o ''; ver Edit
    FNew: TObjectMaterial;  // textura que pone Apply
    // Lo copiado con CopyFormat: lo cambiado en el objeto y, para pegarlo en otro
    // modelo, la textura de cada index aunque fuera la original.
    FCopiedId: integer;     // su modelo; 0 = nada copiado
    FCopied, FCopiedAll: TObjectMaterials;
    FHide: TLabel;
    FHiding: boolean;       // lo que hace PutHidden: ocultar o volver a mostrar
    function Subjects: TSubjects;
    procedure Remember(const which: TSubject);
    function ModelOf(inst: TINST): TDffLoader;
    procedure SyncPanel;
    procedure PutTexture(var material: TObjectMaterial; var remove: boolean);
    procedure Rebuild(inst: TINST);
    procedure PaintBox_(Sender: TObject);
    procedure BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure BoxMouseLeave(Sender: TObject);
    function IndexHidden: boolean;
    procedure PutHidden(var material: TObjectMaterial; var remove: boolean);
    procedure HideClick(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure ResetAllClick(Sender: TObject);
    procedure Change(const material: TObjectMaterial; remove: boolean);
  public
    Index: integer;         // el elegido
    Hover: integer;         // el senalado con el raton, o -1; se resalta en el objeto
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure HidePanel; override;
    procedure Sync;         // en cada imagen
    // Desde ahora se cambia ese objeto, que no esta en el mapa; model, el suyo ya cargado.
    // Con nil vuelve a ser lo seleccionado. Son de quien llama, que debe quitarlos antes de liberarlos.
    procedure SetGuest(inst: TINST; model: TModelPreview);
    function Subject: TINST;   // el que se ensena, o nil
    // Pone la textura en el index elegido de los objetos seleccionados.
    function Apply(model: integer; const txd, texture: string): boolean;   // si ha cambiado alguno
    // Aplica un cambio al index elegido de los objetos seleccionados y devuelve en
    // cuantos. Con la misma key varias veces seguidas (arrastrar un color, escribir)
    // es un solo paso de deshacer, hasta EndLive; con '' es uno suelto.
    function Edit(change_: TMaterialEdit; const key: string): integer;
    procedure EndLive;
    // Copia las texturas, colores y textos del objeto activo, y los pone en los
    // creados que esten seleccionados. No es el Ctrl+C de los objetos.
    procedure CopyFormat;
    procedure PasteFormat;
    property Count: integer read FCount;   // cuantos materiales tiene el modelo
    property Guest: TINST read FGuest;
  end;

var
  wnd_materials: Twnd_materials;

// Materiales en una sola palabra, para la lista de deshacer, y al reves.
function MaterialsToText(const materials: TObjectMaterials): string;
function TextToMaterials(const text: string): TObjectMaterials;

// Valor de un color escrito en Pawn: 0xAARRGGBB o un entero, quiza negativo.
function ColorValue(const color: string): longword;
// Un texto de Pawn, con sus comillas, al texto que se ve; y al reves.
function Unquoted(const code: string): string;
function Quoted(const text: string): string;

// Lo que cambia la transparencia: translucent, si alguna textura o color nuevos dejan ver
// lo de detras; faint, si ademas deben verse por tenues que sean (textos y colores).
procedure MaterialsAlpha(const materials: TObjectMaterials; out translucent, faint: boolean);
// Si alguna textura nueva es muy tenue, como un cristal: ver TextureFaint.
function MaterialsFaint(const materials: TObjectMaterials): boolean;

// Dibuja un modelo con sus texturas cambiadas. marked: index que se resalta, o -1.
procedure DrawWithMaterials(model: TDffLoader; const materials: TObjectMaterials; marked: integer;
  textures: TList; highlight: integer; nightcolors: boolean);

type
  // Lo anterior de un objeto del mapa, ya calculado: se usa en cada imagen, y buscar las
  // texturas por su nombre es lento. Vale mientras sean los mismos materiales.
  TMaterialLook = class
  private
    FMaterials: TObjectMaterials;   // la misma lista, no una copia
    FVersion: integer;              // la de looksversion
    FChanges: TMaterialChanges;
  public
    Translucent, Faint: boolean;    // de MaterialsAlpha
    Dim: boolean;                   // de MaterialsFaint
  end;

// nil si no tiene materiales cambiados.
function MaterialsLook(inst: TINST): TMaterialLook;
// Como DrawWithMaterials. look puede ser nil, si solo hay que resaltar marked.
procedure DrawLook(model: TDffLoader; look: TMaterialLook; marked: integer; textures: TList;
  highlight: integer; nightcolors: boolean);

const
  NOTE_LENGTH = 120;   // letras; Texture Studio lee las 63 primeras

// Una nota tal como se guarda: en una linea y solo con letras que el servidor admite.
function CleanNote(const text: string): string;
// La nota, el estado de estatico y el grupo en una sola palabra, para la lista de deshacer, y al reves.
function ExtrasToText(inst: TINST): string;
procedure TextToExtras(const text: string; inst: TINST);

// Tras anadir a lines la linea que crea un objeto: le pone su nota de comentario y, si
// hace falta, le da nombre y anade las lineas de sus materiales y la que lo hace estatico.
// forscreen: en UTF-8, para verlo o copiarlo; si no, como lo lee Pawn. withstatic: que no
// falte esa linea; solo la entiende el streamer, asi que con CreateObject no vale en un
// servidor, pero el .map la lleva para recordarlo. Sin ella lo dice el comentario, con
// STATIC_TAG al final, para que al importar no se pierda. El prefab y los grupos van siempre ahi (PrefabTag, GroupTag).
procedure AddObjectCode(lines: TStrings; inst: TINST; dynamic, withstatic: boolean; forscreen: boolean = False;
  const variable: string = 'tmpobjid');

// Variable a la que se asigna el objeto creado en una linea, o ''.
function ObjectVariable(const line: string): string;
// Si la linea es un Set(Dynamic)ObjectMaterial(Text), lo aplica y devuelve True.
// created: variables y objetos (TINST) ya leidos.
function ImportMaterial(const line: string; created: TStringList): boolean;
// Lo mismo con Streamer_ToggleItemStatic.
function ImportStatic(const line: string; created: TStringList): boolean;
// El codigo con una instruccion por linea y sin comentarios, para leerlo aunque haya
// varias en una linea o una partida en varias. Apunta los #define, que ImportMaterial
// necesita para los colores con nombre. Hay que liberar la lista.
// notes: recibe, para cada instruccion que crea un objeto o vehiculo, el comentario del
// final de su linea, para ReadNote; en las demas, ''.
function PawnStatements(lines: TStrings; notes: TStrings = nil): TStringList;
// Pone en inst lo que dice ese comentario: la nota y, si lleva STATIC_TAG, que es estatico.
procedure ReadNote(const comment: string; inst: TINST);

implementation

uses
  Windows, StrUtils, LazUTF8, rwtxd, textparser, u_edit, u_gllabel, u_texviewer, u_texfinder, u_colortext, u_groups, u_prefabs;

const
  BOX_WIDTH = 236;
  ALL_INDEXES = -1;   // en Change, para quitarlos todos
  ROW       = 42;
  THUMB     = 34;
  STATIC_TAG = '[static]';
  FOOTER    = 30;     // alto de la franja del boton Invisible
  // La textura del juego sin nada que ver; la misma que se usa en Texture Studio.
  HIDDEN_MODEL   = 19297;
  HIDDEN_TXD     = 'matlights';
  HIDDEN_TEXTURE = 'invisible';

var
  defines: TStringList;   // 'nombre=valor' del ultimo codigo leido

{ ---- Lista de materiales ---- }

// Copia de materials con uno cambiado, o quitado. Siempre una copia: varios
// objetos pueden compartir la misma lista.
function WithChange(const materials: TObjectMaterials; const material: TObjectMaterial; remove: boolean): TObjectMaterials;
var
  i, n: integer;
  done: boolean;
begin
  SetLength(Result, Length(materials) + 1);
  n    := 0;
  done := remove;
  for i := 0 to High(materials) do
  begin
    if (done = False) and (materials[i].index >= material.index) then
    begin
      Result[n] := material;
      Inc(n);
      done := True;
    end;
    if materials[i].index <> material.index then
    begin
      Result[n] := materials[i];
      Inc(n);
    end;
  end;
  if done = False then
  begin
    Result[n] := material;
    Inc(n);
  end;
  SetLength(Result, n);
end;

// Deja un texto sin separadores: todo lo que no es letra o cifra pasa a %XX.
function Encode(const text: string): string;
var
  i: integer;
begin
  Result := '';
  for i := 1 to Length(text) do
    if text[i] in ['0'..'9', 'A'..'Z', 'a'..'z', '_', '-'] then
      Result := Result + text[i]
    else
      Result := Result + '%' + IntToHex(Ord(text[i]), 2);
end;

function Decode(const text: string): string;
var
  i: integer;
begin
  Result := '';
  i := 1;
  while i <= Length(text) do
  begin
    if text[i] = '%' then
    begin
      Result := Result + Chr(StrToIntDef('$' + Copy(text, i + 1, 2), 32));
      Inc(i, 2);
    end
    else
      Result := Result + text[i];
    Inc(i);
  end;
end;

function CleanNote(const text: string): string;
var
  i: integer;
begin
  Result := text;
  for i := 1 to Length(Result) do
    if Result[i] < ' ' then
      Result[i] := ' ';
  Result := Trim(WinCPToUTF8(UTF8ToWinCP(Result)));
  while (Result <> '') and (Result[Length(Result)] = '\') do   // Pawn uniria la linea siguiente
    Result := TrimRight(Copy(Result, 1, Length(Result) - 1));
end;

function ExtrasToText(inst: TINST): string;
var
  i: integer;
begin
  Result := IntToStr(Ord(inst.isstatic) + 2 * Ord(inst.rawcar));
  for i := 0 to High(inst.groupids) do
    Result := Result + IntToStr(inst.groupids[i]) + '+';
  Result := Result + Format(':%d.%s', [inst.prefab, Encode(inst.note)]);
end;

procedure TextToExtras(const text: string; inst: TINST);
var
  dot, colon, i, id: integer;
  ids: TGroupIds;
begin
  inst.isstatic := Pos(Copy(text, 1, 1), '13') > 0;
  inst.rawcar := Pos(Copy(text, 1, 1), '23') > 0;
  dot := Pos('.', text);
  colon := Pos(':', text);
  ids := nil;
  id  := 0;
  for i := 2 to colon - 1 do
    if text[i] in ['0'..'9'] then
      id := id * 10 + Ord(text[i]) - Ord('0')
    else
    begin
      SetLength(ids, Length(ids) + 1);
      ids[High(ids)] := id;
      id := 0;
    end;
  inst.groupids := ids;
  inst.prefab   := StrToIntDef(Copy(text, colon + 1, dot - colon - 1), 0);
  inst.note     := Decode(Copy(text, dot + 1, MaxInt));
end;

const
  FIELDS = 12;

function MaterialsToText(const materials: TObjectMaterials): string;
var
  i: integer;
begin
  Result := 'M';   // nunca vacio: textparser se salta los huecos
  for i := 0 to High(materials) do
    with materials[i] do
      Result := Result + Format('%d|%d|%s|%s|%s|%s|%s|%d|%d|%d|%d|%s|', [index, model, Encode(txd), Encode(texture), Encode(color),
        Encode(text), Encode(font), size, fontsize, bold, align, Encode(backcolor)]);
end;

function TextToMaterials(const text: string): TObjectMaterials;
var
  parts: TStringList;
  i, p: integer;
begin
  parts := TStringList.Create;
  try
    parts.StrictDelimiter := True;
    parts.Delimiter       := '|';
    parts.DelimitedText   := Copy(text, 2, MaxInt);
    SetLength(Result, parts.Count div FIELDS);
    for i := 0 to High(Result) do
    begin
      p := i * FIELDS;
      Result[i].index     := StrToIntDef(parts[p], 0);
      Result[i].model     := StrToIntDef(parts[p + 1], -1);
      Result[i].txd       := Decode(parts[p + 2]);
      Result[i].texture   := Decode(parts[p + 3]);
      Result[i].color     := Decode(parts[p + 4]);
      Result[i].text      := Decode(parts[p + 5]);
      Result[i].font      := Decode(parts[p + 6]);
      Result[i].size      := StrToIntDef(parts[p + 7], 0);
      Result[i].fontsize  := StrToIntDef(parts[p + 8], 0);
      Result[i].bold      := StrToIntDef(parts[p + 9], 0);
      Result[i].align     := StrToIntDef(parts[p + 10], 0);
      Result[i].backcolor := Decode(parts[p + 11]);
    end;
  finally
    parts.Free;
  end;
end;

{ ---- Dibujado ---- }

var
  loadedtextures: TStringList;   // 'txd|textura' y su textura de OpenGL; 0 si no existe

  // Mientras se cambia un color o un texto, sus objetos se dibujan sin guardar el
  // resultado, y las imagenes de los textos intermedios se borran.
  livematerials: array of pointer;   // los newmaterials de esos objetos
  livetexts: TStringList;            // sus claves en loadedtextures
  looksversion: integer = 0;             // cambia al borrar alguna: ver MaterialsLook

// Se lee del IMG la primera vez que hace falta y ya no se descarga.
function MaterialTexture(const txd, texture: string): GLuint;
var
  key: string;
  i, img, idx: integer;
  loader: Ttxdloader;
  ms: TMemoryStream;
begin
  Result := 0;
  key    := LowerCase(txd + '|' + texture);
  i      := loadedtextures.IndexOf(key);
  if i >= 0 then
    exit(GLuint(PtrUInt(loadedtextures.Objects[i])));

  for img := 0 to High(city.imglist) do
  begin
    if (city.imgfile[img] = '') or (city.imglist[img] = nil) then
      continue;
    idx := city.imglist[img].IndexOf(LowerCase(txd) + '.txd');
    if idx < 0 then
      continue;
    loader := Ttxdloader.Create;
    ms     := ReadImgFile(img, idx);
    try
      try
        loader.loadfromstream(ms, txd + '.txd');
      except
        on Exception do ;   // un TXD danado: se queda la textura del modelo
      end;
      // se conserva esa; las demas se descargan con el TXD
      for i := 0 to High(loader.textures) do
        if (Result = 0) and (CompareText(loader.textures[i].Name, texture) = 0) then
        begin
          Result := loader.textures[i].gltex;
          loader.textures[i].gltex := 0;
        end;
      loader.unload;
    finally
      ms.Free;
      loader.Free;
    end;
    if Result <> 0 then
      break;
  end;
  loadedtextures.AddObject(key, TObject(PtrUInt(Result)));
end;

function ColorValue(const color: string): longword;
begin
  Result := longword(StrToInt64Def(color, 0) and $FFFFFFFF);
end;

// Color por el que se multiplica la textura, o 0. En los textos ya va en la letra.
// Sin opacidad se dibuja opaco: si no, no habria forma de ver el objeto.
function MaterialTint(const material: TObjectMaterial): longword;
begin
  Result := 0;
  if material.text <> '' then
    exit($FFFFFFFF);
  Result := ColorValue(material.color);
  if (Result <> 0) and (Result shr 24 = 0) then
    Result := Result or $FF000000;
end;

{ ---- Textos ---- }

// Junta los trozos entre comillas de una expresion de Pawn y resuelve los \n, \"...
function Unquoted(const code: string): string;
var
  i, n: integer;
  inside: boolean;
begin
  Result := '';
  inside := False;
  i := 1;
  while i <= Length(code) do
  begin
    if code[i] = '"' then
      inside := not inside
    else if inside and (code[i] = '\') and (i < Length(code)) then
    begin
      Inc(i);
      case code[i] of
        'n': Result := Result + #10;
        't': Result := Result + '    ';
        'r': ;
        'x', '0'..'9':   // \xE1; o \225;
        begin
          n := 0;
          if code[i] = 'x' then
            while (i < Length(code)) and (code[i + 1] in ['0'..'9', 'A'..'F', 'a'..'f']) do
            begin
              Inc(i);
              n := (n * 16 + StrToInt('$' + code[i])) and 255;
            end
          else
          begin
            n := Ord(code[i]) - 48;
            while (i < Length(code)) and (code[i + 1] in ['0'..'9']) do
            begin
              Inc(i);
              n := (n * 10 + Ord(code[i]) - 48) and 255;
            end;
          end;
          if (i < Length(code)) and (code[i + 1] = ';') then
            Inc(i);
          Result := Result + Chr(n);
        end;
        else
          Result := Result + code[i];
      end;
    end
    else if inside then
      Result := Result + code[i];
    Inc(i);
  end;
end;

function Quoted(const text: string): string;
var
  i: integer;
begin
  Result := '';
  for i := 1 to Length(text) do
    case text[i] of
      '"', '\': Result := Result + '\' + text[i];
      #10: Result := Result + '\n';
      #13: ;
      #9:  Result := Result + '    ';
      else
        Result := Result + text[i];
    end;
  Result := '"' + Result + '"';
end;

// Largo de un color {RRGGBB} que empiece en at, o 0.
function EmbeddedColor(const text: string; at: integer; out color: longword): integer;
begin
  Result := 0;
  if (at + 7 <= Length(text)) and (text[at] = '{') and (text[at + 7] = '}') and
    TryStrToInt('$' + Copy(text, at + 1, 6), integer(color)) then
  begin
    color  := color or $FF000000;
    Result := 8;
  end;
end;

// El texto sin colores ni saltos, en UTF-8, para mostrarlo en una lista.
function PlainText(const code: string): string;
var
  text: string;
  i, n: integer;
  color: longword;
begin
  text   := Unquoted(code);
  Result := '';
  i := 1;
  while i <= Length(text) do
  begin
    n := EmbeddedColor(text, i, color);
    if n = 0 then
    begin
      if text[i] = #10 then
        Result := Result + ' '
      else
        Result := Result + text[i];
      n := 1;
    end;
    Inc(i, n);
  end;
  Result := WinCPToUTF8(Result);
end;

// Dibuja el texto en una textura del tamano pedido, con GDI como hace el juego.
function CreateTextTexture(const material: TObjectMaterial): GLuint;
const
  WIDTHS:  array[1..14] of integer = (32, 64, 64, 128, 128, 128, 256, 256, 256, 256, 512, 512, 512, 512);
  HEIGHTS: array[1..14] of integer = (32, 32, 64, 32, 64, 128, 32, 64, 128, 256, 64, 128, 256, 512);
type
  TPixels = array[0..512 * 512 - 1] of longword;
  PPixels = ^TPixels;
var
  w, h, i, n, x, y, start, m, fa, ba, a, sh, value: integer;
  info: TBitmapInfo;
  dcs: array[0..1] of HDC;        // 0: letras blancas sobre negro; 1: color de cada zona
  bitmaps, oldbitmaps: array[0..1] of HGDIOBJ;
  pixels: array[0..1] of PPixels;
  output: array of longword;
  font_, oldfont: HGDIOBJ;
  text: string;
  lines: TStringList;
  fontname: WideString;
  color, back: longword;
  metrics: TTextMetricW;

  function Wide(const s: string): WideString;
  begin
    SetLength(Result, Length(s));
    SetLength(Result, MultiByteToWideChar(CP_ACP, 0, PAnsiChar(s), Length(s), PWideChar(Result), Length(Result)));
  end;

  function TextWidth(const s: string): integer;
  var
    size: TSize;
    words: WideString;
  begin
    Result := 0;
    words  := Wide(s);
    if (words <> '') and GetTextExtentPoint32W(dcs[0], PWideChar(words), Length(words), size) then
      Result := size.cx;
  end;

  // left, right: zona que toma el color, algo mas ancha que las letras en los extremos
  procedure Draw(const s: string; left, right: integer);
  var
    words: WideString;
    area: TRect;
    brush: HBRUSH;
  begin
    words := Wide(s);
    TextOutW(dcs[0], x, y, PWideChar(words), Length(words));
    area  := Types.Rect(left, y, right, y + metrics.tmHeight);
    brush := CreateSolidBrush(RGB(byte(color shr 16), byte(color shr 8), byte(color)));
    FillRect(dcs[1], area, brush);
    DeleteObject(brush);
    Inc(x, TextWidth(s));
  end;

  function WithoutColors(const s: string): string;
  var
    k, len: integer;
    ignored: longword;
  begin
    Result := '';
    k := 1;
    while k <= Length(s) do
    begin
      len := EmbeddedColor(s, k, ignored);
      if len = 0 then
      begin
        Result := Result + s[k];
        len := 1;
      end;
      Inc(k, len);
    end;
  end;

begin
  i := EnsureRange(material.size div 10, 1, 14);
  w := WIDTHS[i];
  h := HEIGHTS[i];
  color := ColorValue(material.color);
  back  := ColorValue(material.backcolor);
  fa    := color shr 24;
  ba    := 0;
  if back <> 0 then   // en el juego solo el 0 deja ver lo de detras, tenga la opacidad que tenga
    ba := 255;
  text  := Unquoted(material.text);

  FillChar(info, SizeOf(info), 0);
  info.bmiHeader.biSize     := SizeOf(info.bmiHeader);
  info.bmiHeader.biWidth    := w;
  info.bmiHeader.biHeight   := -h;   // de arriba abajo
  info.bmiHeader.biPlanes   := 1;
  info.bmiHeader.biBitCount := 32;
  for i := 0 to 1 do
  begin
    dcs[i]        := CreateCompatibleDC(0);
    pixels[i]     := nil;
    bitmaps[i]    := CreateDIBSection(dcs[i], info, DIB_RGB_COLORS, pointer(pixels[i]), 0, 0);
    oldbitmaps[i] := SelectObject(dcs[i], bitmaps[i]);
  end;
  fontname := Wide(Unquoted(material.font));
  value    := FW_NORMAL;
  if material.bold <> 0 then
    value := FW_BOLD;
  font_ := CreateFontW(EnsureRange(material.fontsize, 1, 255), 0, 0, 0, value, 0, 0, 0, DEFAULT_CHARSET,
    OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, ANTIALIASED_QUALITY, DEFAULT_PITCH, PWideChar(fontname));
  oldfont := SelectObject(dcs[0], font_);

  lines := TStringList.Create;
  try
    if pixels[0] = nil then
      exit(0);
    if pixels[1] = nil then
      exit(0);
    FillChar(pixels[0]^, w * h * 4, 0);
    for i := 0 to w * h - 1 do
      pixels[1]^[i] := color and $FFFFFF;
    SetBkMode(dcs[0], TRANSPARENT);
    SetTextColor(dcs[0], $FFFFFF);
    GetTextMetricsW(dcs[0], @metrics);

    // sin Text ni Split: quitarian las lineas vacias del final
    n := 1;
    for i := 1 to Length(text) + 1 do
      if (i > Length(text)) or (text[i] = #10) then
      begin
        lines.Add(Copy(text, n, i - n));
        n := i + 1;
      end;

    // centrado: tambien en vertical; a los lados: desde arriba
    y := 0;
    if material.align = 1 then
      y := (h - lines.Count * metrics.tmHeight) div 2;
    for n := 0 to lines.Count - 1 do
    begin
      text := lines[n];
      x    := 0;
      case material.align of
        1: x := (w - TextWidth(WithoutColors(text))) div 2;
        2: x := w - TextWidth(WithoutColors(text));
      end;
      start := 1;
      i     := 1;
      while i <= Length(text) do
      begin
        m := EmbeddedColor(text, i, back);
        if m > 0 then
        begin
          Draw(Copy(text, start, i - start), IfThen(start = 1, 0, x), w);
          color := back;
          fa    := 255;   // un color incrustado se ve aunque el de la letra sea 0
          Inc(i, m);
          start := i;
        end
        else
          Inc(i);
      end;
      Draw(Copy(text, start, MaxInt), IfThen(start = 1, 0, x), w);
      Inc(y, metrics.tmHeight);
    end;
    GdiFlush;

    // letra sobre fondo; sin fondo, el borde de la letra conserva su color
    back := ColorValue(material.backcolor);
    SetLength(output, w * h);
    for i := 0 to w * h - 1 do
    begin
      m := (pixels[0]^[i] and 255) * longword(fa) div 255;
      a := m + (255 - m) * ba div 255;
      output[i] := pixels[1]^[i] and $FFFFFF;
      if ba > 0 then
      begin
        color := 0;
        sh    := 0;
        while sh <= 16 do
        begin
          value := ((output[i] shr sh) and 255) * longword(m) + ((back shr sh) and 255) * longword((255 - m) * ba div 255);
          color := color or longword(Min(255, value div Max(1, a))) shl sh;
          Inc(sh, 8);
        end;
        output[i] := color;
      end;
      output[i] := output[i] or longword(a) shl 24;
    end;

    glGenTextures(1, @Result);
    glBindTexture(GL_TEXTURE_2D, Result);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexImage2D(GL_TEXTURE_2D, 0, 4, w, h, 0, GL_BGRA_EXT, GL_UNSIGNED_BYTE, @output[0]);
    SetTextureAlpha(Result, ba = 0);
  finally
    lines.Free;
    SelectObject(dcs[0], oldfont);
    DeleteObject(font_);
    for i := 0 to 1 do
    begin
      SelectObject(dcs[i], oldbitmaps[i]);
      DeleteObject(bitmaps[i]);
      DeleteDC(dcs[i]);
    end;
  end;
end;

// Textura de OpenGL de un material cambiado, o 0 si conserva la del modelo.
function MaterialGL(const material: TObjectMaterial): GLuint;
var
  key: string;
  i: integer;
begin
  Result := 0;
  if material.text = '' then
  begin
    if material.model >= 0 then
      Result := MaterialTexture(material.txd, material.texture);
    exit;
  end;
  with material do
    key := Format('text|%s|%s|%s|%s|%d|%d|%d|%d', [text, font, color, backcolor, size, fontsize, bold, align]);
  i := loadedtextures.IndexOf(key);
  if i >= 0 then
    exit(GLuint(PtrUInt(loadedtextures.Objects[i])));
  Result := CreateTextTexture(material);
  loadedtextures.AddObject(key, TObject(PtrUInt(Result)));
  if Length(livematerials) > 0 then
    livetexts.Add(key);
end;

procedure MaterialsAlpha(const materials: TObjectMaterials; out translucent, faint: boolean);
var
  i: integer;
  tint: longword;
begin
  translucent := False;
  faint       := False;
  for i := 0 to High(materials) do
  begin
    tint  := MaterialTint(materials[i]);
    faint := faint or ((materials[i].text <> '') and (ColorValue(materials[i].backcolor) = 0)) or ((tint <> 0) and (tint shr 24 < 255));
    translucent := translucent or faint or TextureAlpha(MaterialGL(materials[i]));
  end;
end;

function MaterialsFaint(const materials: TObjectMaterials): boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to High(materials) do
    if (materials[i].text = '') and TextureFaint(MaterialGL(materials[i])) then
      exit(True);
end;

function ChangesOf(const materials: TObjectMaterials): TMaterialChanges;
var
  i: integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.marked := -1;
  for i := 0 to High(materials) do
    if InRange(materials[i].index, 0, MAX_MATERIALS - 1) then
    begin
      Result.textures[materials[i].index] := MaterialGL(materials[i]);
      Result.tints[materials[i].index]    := MaterialTint(materials[i]);
      if materials[i].text <> '' then
        Result.texts := Result.texts or (1 shl materials[i].index);
    end;
end;

procedure DrawWithMaterials(model: TDffLoader; const materials: TObjectMaterials; marked: integer;
  textures: TList; highlight: integer; nightcolors: boolean);
var
  changes: TMaterialChanges;
  i: integer;
begin
  changes        := ChangesOf(materials);
  changes.marked := marked;
  for i := 0 to High(livematerials) do
    if (marked < 0) and (livematerials[i] = pointer(materials)) then
      changes.marked := MaxInt;   // ninguno, pero asi no guarda el dibujo
  model.DrawChanged(changes, textures, highlight, nightcolors);
end;

function MaterialsLook(inst: TINST): TMaterialLook;
begin
  if Length(inst.newmaterials) = 0 then
    exit(nil);
  Result := TMaterialLook(inst.lookcache);
  if Result = nil then
  begin
    Result    := TMaterialLook.Create;
    inst.lookcache := Result;
  end
  else if (pointer(Result.FMaterials) = pointer(inst.newmaterials)) and (Result.FVersion = looksversion) then
    exit;
  Result.FMaterials := inst.newmaterials;
  Result.FVersion   := looksversion;
  Result.FChanges   := ChangesOf(inst.newmaterials);
  MaterialsAlpha(inst.newmaterials, Result.Translucent, Result.Faint);
  Result.Dim := MaterialsFaint(inst.newmaterials);
end;

procedure DrawLook(model: TDffLoader; look: TMaterialLook; marked: integer; textures: TList;
  highlight: integer; nightcolors: boolean);
var
  changes: TMaterialChanges;
  i: integer;
begin
  if look = nil then
    FillChar(changes, SizeOf(changes), 0)
  else
    changes := look.FChanges;
  changes.marked := marked;
  if (look <> nil) and (marked < 0) then
    for i := 0 to High(livematerials) do
      if livematerials[i] = pointer(look.FMaterials) then
        changes.marked := MaxInt;   // como en DrawWithMaterials
  model.DrawChanged(changes, textures, highlight, nightcolors);
end;

{ ---- Codigo Pawn ---- }

function WithoutSpaces(const text: string): string;
begin
  Result := LowerCase(StringReplace(StringReplace(text, ' ', '', [rfReplaceAll]), #9, '', [rfReplaceAll]));
end;

function ObjectVariable(const line: string): string;
var
  i, p: integer;
begin
  Result := '';
  p := Pos('=', line);
  if (p = 0) or (p > Pos('(', line)) then
    exit;
  Result := Trim(Copy(line, 1, p - 1));
  for i := Length(Result) downto 1 do
    if Result[i] in [':', ';', '{'] then   // 'new Tag:nombre'
    begin
      Result := Copy(Result, i + 1, MaxInt);
      break;
    end;
  Result := Trim(Result);
  if Pos('new ', LowerCase(Result)) = 1 then
    Delete(Result, 1, 4);
  Result := WithoutSpaces(Result);
end;

// Da nombre al objeto que crea la ultima linea y anade las que ponen sus materiales.
procedure AddMaterialCode(lines: TStrings; const materials: TObjectMaterials; dynamic, forscreen: boolean; const variable: string);
var
  i: integer;
  name, line: string;
begin
  if Length(materials) = 0 then
    exit;
  lines[lines.Count - 1] := VARIABLE + ' = ' + lines[lines.Count - 1];
  name := 'SetObjectMaterial';
  if dynamic then
    name := 'SetDynamicObjectMaterial';
  for i := 0 to High(materials) do
    with materials[i] do
    begin
      if text = '' then
        line := Format('%s(%s, %d, %d, "%s", "%s", %s);', [name, VARIABLE, index, model, txd, texture, color])
      else
      begin
        // el streamer pone el index antes que el texto
        if dynamic then
          line := Format('%d, %s', [index, text])
        else
          line := Format('%s, %d', [text, index]);
        line := Format('%sText(%s, %s, %d, %s, %d, %d, %s, %s, %d);',
          [name, VARIABLE, line, size, font, fontsize, bold, color, backcolor, align]);
        if forscreen then
          line := WinCPToUTF8(line);
      end;
      lines.Add(line);
    end;
end;

procedure AddObjectCode(lines: TStrings; inst: TINST; dynamic, withstatic, forscreen: boolean; const variable: string);
var
  first: integer;
  comment: string;
begin
  first := lines.Count - 1;
  AddMaterialCode(lines, inst.newmaterials, dynamic, forscreen, variable);
  if withstatic and inst.isstatic then
  begin
    if Length(inst.newmaterials) = 0 then
      lines[first] := variable + ' = ' + lines[first];
    lines.Insert(first + 1, Format('Streamer_ToggleItemStatic(STREAMER_TYPE_OBJECT, %s, true);', [variable]));
  end;
  comment := inst.note;
  if inst.isstatic and (withstatic = False) then
    comment := Trim(comment + ' ' + STATIC_TAG);
  comment := Trim(Trim(comment + ' ' + PrefabTag(inst)) + ' ' + GroupTag(inst));
  if comment = '' then
    exit;
  if forscreen = False then
    comment := UTF8ToWinCP(comment);
  lines[first] := lines[first] + ' // ' + comment;
end;

// Separa los argumentos de una llamada, desde el parentesis que hay en open. Las
// comillas y las barras se conservan. False si no se cierra en esa linea.
function SplitCall(const line: string; open: integer; args: TStrings): boolean;
var
  i, depth: integer;
  quoted: boolean;
  part: string;
begin
  Result := False;
  part   := '';
  quoted := False;
  depth  := 0;
  i      := open + 1;
  while i <= Length(line) do
  begin
    if quoted and (line[i] = '\') then
    begin
      part := part + line[i];
      Inc(i);
    end
    else if line[i] = '"' then
      quoted := not quoted
    else if not quoted then
      case line[i] of
        '(', '[': Inc(depth);
        ')', ']':
        begin
          if depth = 0 then
          begin
            args.Add(Trim(part));
            exit(True);
          end;
          Dec(depth);
        end;
        ',':
          if depth = 0 then
          begin
            args.Add(Trim(part));
            part := '';
            Inc(i);
            continue;
          end;
      end;
    if i <= Length(line) then
      part := part + line[i];
    Inc(i);
  end;
end;

// Un numero o el nombre de una constante; lo demas, el valor por defecto.
function Number(const text: string; default_: integer): integer;
const
  SIZES: array[1..14] of string = ('32x32', '64x32', '64x64', '128x32', '128x64', '128x128', '256x32',
    '256x64', '256x128', '256x256', '512x64', '512x128', '512x256', '512x512');
var
  name: string;
  i: integer;
begin
  Result := StrToIntDef(text, MaxInt);
  if Result <> MaxInt then
    exit;
  Result := default_;
  name   := LowerCase(text);
  for i := 1 to High(SIZES) do
    if AnsiEndsStr('size_' + SIZES[i], name) then
      Result := i * 10;
  if (name = 'true') or AnsiEndsStr('align_center', name) then
    Result := 1
  else if (name = 'false') or AnsiEndsStr('align_left', name) then
    Result := 0
  else if AnsiEndsStr('align_right', name) then
    Result := 2;
end;

// Un color, como numero si se puede. Los nombres se cambian por su #define; lo que no
// se entiende se deja igual, para que al exportar no se pierda.
function ColorCode(const text, default_: string): string;
var
  depth: integer;
  value: int64;
begin
  Result := Trim(text);
  if Result = '' then
    exit(default_);
  for depth := 1 to 8 do   // un #define puede llevar a otro
  begin
    while (Length(Result) > 2) and (Result[1] = '(') and (PosEx(')', Result, 2) = Length(Result)) do
      Result := Trim(Copy(Result, 2, Length(Result) - 2));
    if defines.IndexOfName(Result) < 0 then
      break;
    Result := Trim(defines.Values[Result]);
  end;
  if (Pos('_', Result) > 0) and TryStrToInt64(StringReplace(Result, '_', '', [rfReplaceAll]), value) then
    Result := StringReplace(Result, '_', '', [rfReplaceAll]);   // 0xFF_00_00_00
end;

procedure ReadNote(const comment: string; inst: TINST);
var
  text: string;
begin
  text := Trim(comment);
  // Pawn no es UTF-8; un archivo o un texto pegado puede serlo
  if FindInvalidUTF8Codepoint(PChar(text), Length(text)) >= 0 then
    text := WinCPToUTF8(text);
  TakeGroupTag(text, inst);
  TakePrefabTag(text, inst);
  // la escriben los conversores de mapas de MTA en cada objeto: no es de nadie
  if (Pos('object(', LowerCase(text)) = 1) or (Pos('object (', LowerCase(text)) = 1) then
    exit;
  if AnsiEndsStr(STATIC_TAG, text) then
  begin
    inst.isstatic := True;
    text := Copy(text, 1, Length(text) - Length(STATIC_TAG));
  end;
  inst.note := CleanNote(UTF8Copy(text, 1, NOTE_LENGTH));
end;

function CreatesSomething(const statement: string): boolean;
var
  code: string;
begin
  code   := LowerCase(statement);
  Result := (Pos('createobject', code) > 0) or (Pos('createdynamicobject', code) > 0) or (Pos('createvehicle', code) > 0) or
    (Pos('addstaticvehicle', code) > 0);
end;

function PawnStatements(lines: TStrings; notes: TStrings): TStringList;
const
  MAX_JOINED = 12;   // un parentesis sin cerrar no debe tragarse el resto
var
  i, p, depth, joined, first: integer;
  line, code, remark: string;
  comment, quoted: boolean;
  next: char;

  procedure Flush;
  begin
    if Trim(code) <> '' then
      Result.Add(Trim(code));
    code   := '';
    depth  := 0;
    joined := 0;
  end;

  procedure Define(const text: string);
  var
    at: integer;
  begin
    at := 1;
    while (at <= Length(text)) and (text[at] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '@']) do
      Inc(at);
    if (at > 1) and (at <= Length(text)) and (text[at] in [' ', #9]) then
      defines.Values[Copy(text, 1, at - 1)] := Trim(Copy(text, at, MaxInt));
  end;

begin
  Result  := TStringList.Create;
  defines.Clear;
  code    := '';
  depth   := 0;
  joined  := 0;
  comment := False;
  for i := 0 to lines.Count - 1 do
  begin
    line   := lines[i];
    quoted := False;
    first  := Result.Count;
    remark := '';
    if (depth > 0) and (Pos('create', LowerCase(stripcomments('//', line))) > 0) then
      Flush;   // faltaba cerrar un parentesis mas arriba
    p := 1;
    while p <= Length(line) do
    begin
      if comment then
      begin
        if Copy(line, p, 2) = '*/' then
        begin
          comment := False;
          Inc(p);
        end;
      end
      else if quoted and (line[p] = '\') then
      begin
        code := code + Copy(line, p, 2);
        Inc(p);
      end
      else if (quoted = False) and (Copy(line, p, 2) = '//') then
      begin
        remark := Copy(line, p + 2, MaxInt);
        break;
      end
      else if (quoted = False) and (Copy(line, p, 2) = '/*') then
      begin
        comment := True;
        Inc(p);
      end
      else if (quoted = False) and (depth = 0) and (line[p] = ';') then
      begin
        code := code + ';';
        Flush;
      end
      else
      begin
        if line[p] = '"' then
          quoted := not quoted
        else if (quoted = False) and (line[p] = '(') then
          Inc(depth)
        else if (quoted = False) and (line[p] = ')') and (depth > 0) then
          Dec(depth);
        code := code + line[p];
        // 'if (a) { x = CreateObject(': lo que sigue es otra instruccion
        next := (TrimLeft(Copy(line, p + 1, 40)) + ' ')[1];
        if (quoted = False) and (depth = 0) and ((line[p] in ['{', '}']) or ((line[p] = ')') and
          (next in ['A'..'Z', 'a'..'z', '_', '{']))) then
          Flush;
      end;
      Inc(p);
    end;

    if (Copy(TrimLeft(code), 1, 1) = '#') then
    begin
      code := TrimLeft(code);
      if Copy(code, 1, 7) = '#define' then
        Define(TrimLeft(Copy(code, 8, MaxInt)));
      code  := '';
      depth := 0;
      continue;
    end;
    Inc(joined);
    if (depth = 0) or (joined >= MAX_JOINED) then
      Flush
    else
      code := code + ' ';
    // el comentario es de lo ultimo que acaba en esa linea
    if (notes <> nil) and (remark <> '') and (code = '') and (Result.Count > first) and
      CreatesSomething(Result[Result.Count - 1]) then
    begin
      while notes.Count < Result.Count - 1 do
        notes.Add('');
      notes.Add(remark);
    end;
  end;
  Flush;
  if notes <> nil then
    while notes.Count < Result.Count do
      notes.Add('');
end;

// El ultimo objeto creado con ese nombre, o nil. Hay codigo que crea los objetos sin
// guardarlos en la variable que usa despues: entonces es el que se acaba de crear.
function CreatedObject(created: TStringList; const variable: string): TINST;
var
  i: integer;
begin
  Result := nil;
  for i := created.Count - 1 downto 0 do
    if created[i] = WithoutSpaces(variable) then
      exit(TINST(created.Objects[i]));
  if (created.Count > 0) and (created[created.Count - 1] = '') then
    Result := TINST(created.Objects[created.Count - 1]);
end;

function ImportStatic(const line: string; created: TStringList): boolean;
var
  args: TStringList;
  inst: TINST;
  start: integer;
begin
  start  := Pos('streamer_toggleitemstatic', LowerCase(line));
  Result := start > 0;
  if Result = False then
    exit;
  args := TStringList.Create;
  try
    if SplitCall(line, PosEx('(', line, start), args) and (args.Count >= 3) and
      ((LowerCase(args[0]) = 'streamer_type_object') or (args[0] = '0')) then
    begin
      inst := CreatedObject(created, args[1]);
      if inst <> nil then
        inst.isstatic := Number(args[2], 0) <> 0;
    end;
  finally
    args.Free;
  end;
end;

function ImportMaterial(const line: string; created: TStringList): boolean;
var
  code: string;
  args: TStringList;
  i, start, open: integer;
  dynamic, istext: boolean;
  material: TObjectMaterial;
  inst: TINST;

  function Arg(n: integer): string;
  begin
    Result := '';
    if n < args.Count then
      Result := args[n];
  end;

begin
  Result  := False;
  code    := LowerCase(line);
  dynamic := False;
  start   := Pos('setobjectmaterial', code);
  if start = 0 then
  begin
    start   := Pos('setdynamicobjectmaterial', code);
    dynamic := start > 0;
  end;
  open := PosEx('(', line, Max(1, start));
  if (start = 0) or (open = 0) or (Pos('createobject', code) > 0) or (Pos('createdynamicobject', code) > 0) then
    exit;
  Result := True;
  if (Pos('//', line) > 0) and (Pos('//', line) < start) then
    exit;
  istext := AnsiEndsStr('text', TrimRight(Copy(code, 1, open - 1)));

  args := TStringList.Create;
  try
    if SplitCall(line, open, args) = False then
      exit;
    material := Default(TObjectMaterial);
    if istext then
    begin
      if args.Count < 2 then
        exit;
      // Pawn no es UTF-8; un archivo o un texto pegado puede serlo
      for i := 0 to args.Count - 1 do
        if FindInvalidUTF8Codepoint(PChar(args[i]), Length(args[i])) < 0 then
          args[i] := UTF8ToWinCP(args[i]);
      if dynamic then
      begin
        material.index := StrToIntDef(Arg(1), -1);
        material.text  := Arg(2);
      end
      else
      begin
        material.text  := Arg(1);
        material.index := Number(Arg(2), 0);
      end;
      material.model     := -1;
      material.size      := Number(Arg(3), 90);
      material.font      := Arg(4);
      if material.font = '' then
        material.font := '"Arial"';
      material.fontsize  := Number(Arg(5), 24);
      material.bold      := Number(Arg(6), 1);
      material.color     := ColorCode(Arg(7), '0xFFFFFFFF');
      material.backcolor := ColorCode(Arg(8), '0');
      material.align     := Number(Arg(9), 0);
      if material.text = '' then
        exit;
    end
    else
    begin
      if args.Count < 5 then
        exit;
      material.index   := StrToIntDef(Arg(1), -1);
      material.model   := StrToIntDef(Arg(2), -1);
      material.txd     := StringReplace(Arg(3), '"', '', [rfReplaceAll]);
      material.texture := StringReplace(Arg(4), '"', '', [rfReplaceAll]);
      material.color   := ColorCode(Arg(5), '0');
    end;
    if InRange(material.index, 0, MAX_MATERIALS - 1) = False then
      exit;

    inst := CreatedObject(created, Arg(0));
  finally
    args.Free;
  end;
  if inst <> nil then
    inst.newmaterials := WithChange(inst.newmaterials, material, False);
end;

{ ---- Twnd_materials ---- }

// Un vehiculo o una posicion guardada: ni texturas ni propiedades de objeto.
function NotAnObject(inst: TINST): boolean;
begin
  Result := InRange(inst.id, 400, 611) or (inst.id = SKIN_ID);
end;

// El modelo de un objeto, o nil si no esta cargado.
function LoadedUnit(inst: TINST): TDFFUnit;
begin
  Result := nil;
  if InRange(inst.LoadedModelIndex, 0, GtaObject.ComponentCount - 1) and
    (GtaObject.Components[inst.LoadedModelIndex] is TDFFUnit) then
    Result := TDFFUnit(GtaObject.Components[inst.LoadedModelIndex]);
  if (Result <> nil) and ((Result.IDE <> inst.id) or Result.markclear or (Result.model = nil)) then
    Result := nil;
end;

// Si un material cambiado es la textura invisible.
function IsHidden(const material: TObjectMaterial): boolean;
begin
  Result := (material.text = '') and (material.model >= 0) and SameText(material.txd, HIDDEN_TXD) and
    SameText(material.texture, HIDDEN_TEXTURE);
end;

procedure Twnd_materials.SetGuest(inst: TINST; model: TModelPreview);
begin
  EndLive;
  FGuest      := inst;
  FGuestModel := model;
  FShown      := '';
end;

function Twnd_materials.Subject: TINST;
begin
  Result := FGuest;
  if (Result = nil) and (GtaEditor.lb_selection.Items.Count > 0) and GtaEditor.objectexists(selipl, selitem) then
    Result := city.IPL[selipl].InstObjects[selitem];
end;

// Los que se cambian. En SA-MP solo se puede con objetos creados, no con los del mapa del juego.
function Twnd_materials.Subjects: TSubjects;
var
  i, n: integer;
  inst: TINST;
begin
  if FGuest <> nil then
  begin
    SetLength(Result, 1);
    Result[0].ipl  := -1;
    Result[0].item := -1;
    Result[0].inst := FGuest;
    exit;
  end;
  SetLength(Result, GtaEditor.lb_selection.Items.Count);
  n := 0;
  for i := 0 to High(Result) do
  begin
    textparser.setworkspace(GtaEditor.lb_selection.Items[i]);
    Result[n].ipl  := textparser.intindex(0);
    Result[n].item := textparser.intindex(1);
    if (GtaEditor.objectexists(Result[n].ipl, Result[n].item) = False) or OtherPiece(Result[n].ipl, Result[n].item) then
      continue;
    inst := city.IPL[Result[n].ipl].InstObjects[Result[n].item];
    if (inst.added = False) or NotAnObject(inst) then
      continue;
    Result[n].inst := inst;
    Inc(n);
  end;
  SetLength(Result, n);
end;

// Antes de cambiarlo, para poder deshacer.
procedure Twnd_materials.Remember(const which: TSubject);
begin
  if which.ipl >= 0 then
    GtaEditor.makeundo(which.ipl, which.item, 1, 'edited');
end;

// Su modelo, o nil si no esta cargado.
function Twnd_materials.ModelOf(inst: TINST): TDffLoader;
var
  unit3d: TDFFUnit;
begin
  Result := nil;
  if inst = FGuest then
    exit(FGuestModel.Model);
  unit3d := LoadedUnit(inst);
  if unit3d <> nil then
    Result := unit3d.model;
end;

constructor Twnd_materials.Create(AOwner: TComponent);
var
  reset, all: TLabel;
  foot: TPanel;
begin
  inherited Create(AOwner);
  Title := Tr('Material index');
  Hover := -1;
  Attach;
  reset := AddButton(Tr('Reset'), ResetClick);
  FitButton(reset, 46);
  all := AddButton(Tr('Reset All'), ResetAllClick);
  all.AnchorSideLeft.Control := reset;
  all.BorderSpacing.Left := 4;

  foot := TPanel.Create(Self);
  foot.Parent      := Self;
  foot.Align       := alBottom;
  foot.Height      := FOOTER;
  foot.BevelOuter  := bvNone;
  foot.ParentColor := True;
  FHide := MakeButton(foot, Tr('Invisible'), HideClick);
  FHide.AnchorSide[akRight].Control := foot;
  FHide.AnchorSide[akRight].Side    := asrBottom;
  FHide.Anchors := [akLeft, akTop, akRight];
  FHide.SetBounds(0, FOOTER - 22, foot.ClientWidth, 22);

  FScroll := TScrollBox.Create(Self);
  FScroll.Parent      := Self;
  FScroll.Align       := alClient;
  FScroll.BorderStyle := bsNone;
  FScroll.ParentColor := True;
  FScroll.HorzScrollBar.Visible := False;

  FBox := TPaintBox.Create(Self);
  FBox.Parent       := FScroll;
  FBox.Align        := alTop;
  FBox.Cursor       := crHandPoint;
  FBox.OnPaint      := PaintBox_;
  FBox.OnMouseDown  := BoxMouseDown;
  FBox.OnMouseMove  := BoxMouseMove;
  FBox.OnMouseLeave := BoxMouseLeave;
end;

destructor Twnd_materials.Destroy;
var
  i: integer;
begin
  for i := 0 to High(FThumbs) do
    FThumbs[i].Free;
  inherited;
end;

procedure Twnd_materials.HidePanel;
begin
  EndLive;
  if wnd_colortext <> nil then
    wnd_colortext.HidePanel;
  if wnd_formatbar <> nil then
    wnd_formatbar.HidePanel;
  Hover  := -1;
  FShown := '';
  inherited;
end;

procedure Twnd_materials.Sync;
begin
  SyncPanel;
  if wnd_colortext = nil then
    wnd_colortext := Twnd_colortext.Create(GtaEditor);
  if wnd_formatbar = nil then
    wnd_formatbar := Twnd_formatbar.Create(GtaEditor);
  wnd_formatbar.Sync;
  wnd_colortext.Sync;
end;

procedure Twnd_materials.SyncPanel;
var
  inst: TINST;
  now_: string;
  high_: integer;
  unit3d: TDFFUnit;
begin
  inst := Subject;
  if (wnd_texfinder = nil) or (wnd_texfinder.Visible = False) or (inst = nil) or NotAnObject(inst) then
  begin
    if Visible then
    begin
      HidePanel;
      wnd_texfinder.TargetChanged(0);
    end;
    exit;
  end;

  unit3d := LoadedUnit(inst);
  now_   := Format('%d %p %d %d %s', [GtaEditor.GlPanel.Height, pointer(inst), inst.id, Ord(ModelOf(inst) <> nil), MaterialsToText(inst.newmaterials)]);
  if unit3d <> nil then
    now_ := now_ + Format(' %d', [unit3d.txdref]);
  if Visible and (now_ = FShown) then
    exit;

  Rebuild(inst);
  // deja sitio debajo para el cuadro de color y texto
  high_ := Min(50 + FOOTER + Max(1, FCount) * ROW, Max(50 + FOOTER + ROW, GtaEditor.GlPanel.Height - TopGap - COLORTEXT_HEIGHT - FORMATBAR_HEIGHT - 3 * OVERLAY_GAP));
  if (Visible = False) or (Height <> high_) then
  begin
    ShowOver(GtaEditor.GlPanel, wnd_texfinder.Width + 6, BOX_WIDTH, high_);
    wnd_texfinder.TargetChanged(COLORTEXT_WIDTH + 6);
  end;
  FShown := now_;
end;

// Vuelve a leer los materiales del objeto: los de su modelo y los cambiados.
procedure Twnd_materials.Rebuild(inst: TINST);
var
  model: TDffLoader;
  names, textures: TStringList;
  list: TList;
  glids: array[0..MAX_MATERIALS - 1] of GLuint;
  item: TTextureItem;
  i, k: integer;
begin
  for i := 0 to High(FThumbs) do
  begin
    FreeAndNil(FThumbs[i]);
    FNotes[i]   := '';
    FColors[i]  := 0;
    FNames[i]   := '';
    glids[i]    := 0;
  end;
  FCount   := 0;
  FMessage := Tr('Loading the model...');
  model    := ModelOf(inst);

  if model <> nil then
  begin
    FMessage := Tr('This model has no materials.');
    names := TStringList.Create;
    if inst = FGuest then
      list := FGuestModel.Textures
    else
      list := GtaEditor.modeltextures(LoadedUnit(inst));
    try
      model.ListMaterials(names);
      FCount := Min(names.Count, MAX_MATERIALS);
      for i := 0 to FCount - 1 do
      begin
        FNames[i] := names[i];
        for k := 0 to list.Count - 1 do
          if (glids[i] = 0) and (list[k] <> nil) then
            glids[i] := Ttxdloader(list[k]).findglid(names[i]);
      end;
    finally
      list.Free;
      names.Free;
    end;
  end;

  for i := 0 to High(inst.newmaterials) do
  begin
    k := inst.newmaterials[i].index;
    if k >= FCount then
      continue;
    FNotes[k]  := Tr('changed');
    FColors[k] := MaterialTint(inst.newmaterials[i]);
    if inst.newmaterials[i].text <> '' then
    begin
      FNotes[k] := Tr('text');
      FColors[k] := 0;
      FNames[k] := PlainText(inst.newmaterials[i].text);
      glids[k]  := MaterialGL(inst.newmaterials[i]);
    end
    else if inst.newmaterials[i].model < 0 then
      FNotes[k] := Tr('color')
    else if IsHidden(inst.newmaterials[i]) then
    begin
      FNames[k]  := HIDDEN_TEXTURE;
      FNotes[k]  := Tr('not visible');
      FColors[k] := 0;
      glids[k]   := 0;   // sin miniatura
    end
    else
    begin
      FNames[k] := inst.newmaterials[i].texture;
      glids[k]  := MaterialGL(inst.newmaterials[i]);
    end;
  end;

  for i := 0 to FCount - 1 do
  begin
    item := TTextureItem.Create;
    try
      item.ReadFromGL(glids[i]);
      if item.Width > 0 then
        FThumbs[i] := item.Render(THUMB, THUMB, True);
    finally
      item.Free;
    end;
  end;

  if Index >= FCount then
    Index := 0;
  MarkButton(FHide, IndexHidden);
  FBox.Height := Max(1, FCount) * ROW;
  FBox.Invalidate;
end;

procedure Twnd_materials.PaintBox_(Sender: TObject);
var
  i, y: integer;
  text: string;
begin
  with FBox.Canvas do
  begin
    Font.Assign(Self.Font);
    Brush.Color := OVERLAY_FIELD;
    FillRect(0, 0, FBox.Width, FBox.Height);
    if FCount = 0 then
    begin
      Font.Color := OVERLAY_DIM;
      TextOut(8, 12, FMessage);
    end;
    for i := 0 to FCount - 1 do
    begin
      y := i * ROW;
      Brush.Color := OVERLAY_FIELD;
      if i = Index then
        Brush.Color := OVERLAY_LINE
      else if i = Hover then
        Brush.Color := OVERLAY_HOVER;
      FillRect(0, y, FBox.Width, y + ROW);

      Font.Style := [fsBold];
      Font.Color := OVERLAY_TEXT;
      if i = Index then
        Font.Color := OVERLAY_MARK;
      TextOut(8, y + 13, IntToStr(i));
      if FThumbs[i] <> nil then
        Draw(30, y + (ROW - THUMB) div 2, FThumbs[i]);

      Font.Style := [];
      text := FNames[i];
      if text = '' then
        text := Tr('(no texture)');
      if FNotes[i] <> '' then
      begin
        TextOut(72, y + 5, text);
        Font.Color := OVERLAY_DIM;
        TextOut(72, y + 21, FNotes[i]);
        if FColors[i] <> 0 then
        begin
          Brush.Color := RGBToColor(byte(FColors[i] shr 16), byte(FColors[i] shr 8), byte(FColors[i]));
          FillRect(120, y + 24, 148, y + 34);
          Brush.Style := bsClear;
        end;
      end
      else
        TextOut(72, y + 13, text);
    end;
  end;
end;

procedure Twnd_materials.BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if (Button = mbLeft) and InRange(Y div ROW, 0, FCount - 1) then
    Index := Y div ROW;
  MarkButton(FHide, IndexHidden);
  FBox.Invalidate;
end;

procedure Twnd_materials.BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
var
  row_: integer;
begin
  row_ := Y div ROW;
  if InRange(row_, 0, FCount - 1) = False then
    row_ := -1;
  if row_ = Hover then
    exit;
  Hover := row_;
  FBox.Invalidate;
end;

procedure Twnd_materials.BoxMouseLeave(Sender: TObject);
begin
  Hover := -1;
  FBox.Invalidate;
end;

// Cambia o quita un material en todo lo seleccionado, en un solo paso de deshacer.
procedure Twnd_materials.Change(const material: TObjectMaterial; remove: boolean);
var
  i, k, done: integer;
  list: TSubjects;
  inst: TINST;
  has: boolean;
begin
  done := 0;
  list := Subjects;
  EndLive;
  GtaEditor.makeundogroup;
  for i := 0 to High(list) do
  begin
    inst := list[i].inst;
    has := False;
    for k := 0 to High(inst.newmaterials) do
      has := has or (material.index = ALL_INDEXES) or (inst.newmaterials[k].index = material.index);
    if remove and not has then
      continue;
    Remember(list[i]);
    if material.index = ALL_INDEXES then
      inst.newmaterials := nil
    else
      inst.newmaterials := WithChange(inst.newmaterials, material, remove);
    Inc(done);
  end;
  GtaEditor.makeundogroup;

  if done = 0 then
  begin
    if material.index = ALL_INDEXES then
      ShowToast(Tr('No textures to reset'))
    else if remove then
      ShowToast(Format(Tr('Index %d has its original texture'), [material.index]))
    else
      ShowToast(Tr('Original map objects cannot be retextured'));
  end
  else if material.index = ALL_INDEXES then
    ShowToast(Tr('All textures reset'))
  else if remove then
    ShowToast(Format(Tr('Index %d reset'), [material.index]))
  else if done = 1 then
    ShowToast(Format('%s on index %d', [material.texture, material.index]))
  else
    ShowToast(Format('%s on index %d of %d objects', [material.texture, material.index, done]));
end;

procedure Twnd_materials.EndLive;
begin
  if FLive = '' then
    exit;
  FLive := '';
  livematerials := nil;
  livetexts.Clear;   // el ultimo texto se queda
  GtaEditor.makeundogroup;
end;

function Twnd_materials.Edit(change_: TMaterialEdit; const key: string): integer;
var
  i, k: integer;
  list: TSubjects;
  inst: TINST;
  material: TObjectMaterial;
  has, remove: boolean;
  texture: GLuint;
begin
  Result := 0;
  if (key = '') or (key <> FLive) then
  begin
    EndLive;
    GtaEditor.makeundogroup;
  end;
  for i := 0 to livetexts.Count - 1 do   // los del paso anterior ya no se ven
  begin
    k := loadedtextures.IndexOf(livetexts[i]);
    if k < 0 then
      continue;
    texture := GLuint(PtrUInt(loadedtextures.Objects[k]));
    if texture <> 0 then
      glDeleteTextures(1, @texture);
    loadedtextures.Delete(k);
    Inc(looksversion);
  end;
  livetexts.Clear;
  livematerials := nil;
  FLive := key;

  list := Subjects;
  for i := 0 to High(list) do
  begin
    inst := list[i].inst;
    material         := Default(TObjectMaterial);
    material.index   := Index;
    material.model   := -1;       // conserva la textura
    material.txd     := 'none';
    material.texture := 'none';
    material.color   := '0';
    has := False;
    for k := 0 to High(inst.newmaterials) do
      if inst.newmaterials[k].index = Index then
      begin
        material := inst.newmaterials[k];
        has      := True;
      end;
    remove := False;
    change_(material, remove);
    if remove and not has then
      continue;
    // sin cambios: en una seleccion mezclada no todos admiten lo mismo
    if (has = False) and (material.model < 0) and (material.text = '') and (material.color = '0') then
      continue;
    Remember(list[i]);
    inst.newmaterials := WithChange(inst.newmaterials, material, remove);
    if (key <> '') and (inst.newmaterials <> nil) then
    begin
      SetLength(livematerials, Length(livematerials) + 1);
      livematerials[High(livematerials)] := pointer(inst.newmaterials);
    end;
    Inc(Result);
  end;
  if key = '' then
    GtaEditor.makeundogroup;
end;

procedure Twnd_materials.PutTexture(var material: TObjectMaterial; var remove: boolean);
begin
  if material.text <> '' then
    material.color := '0';   // era el de la letra
  material.text    := '';
  material.model   := FNew.model;
  material.txd     := FNew.txd;
  material.texture := FNew.texture;
end;

function Twnd_materials.Apply(model: integer; const txd, texture: string): boolean;
var
  done: integer;
begin
  FNew.model   := model;
  FNew.txd     := txd;
  FNew.texture := texture;
  done   := Edit(PutTexture, '');
  Result := done > 0;
  if done = 0 then
    ShowToast(Tr('Original map objects cannot be retextured'))
  else if done = 1 then
    ShowToast(Format(Tr('%s on index %d'), [texture, Index]))
  else
    ShowToast(Format(Tr('%s on index %d of %d objects'), [texture, Index, done]));
end;

procedure Twnd_materials.CopyFormat;
var
  inst: TINST;
  names: TStringList;
  material: TObjectMaterial;
  obj: Pobjs;
  i, k: integer;
  own: boolean;
begin
  inst := Subject;
  if inst = nil then
    exit;
  obj := FindIDE(inst.id, False);
  if (ModelOf(inst) = nil) or (obj = nil) or (FCount = 0) then
  begin
    ShowToast(FMessage);
    exit;
  end;

  FCopiedId  := inst.id;
  FCopied    := Copy(inst.newmaterials);
  FCopiedAll := Copy(inst.newmaterials);
  names := TStringList.Create;
  try
    ModelOf(inst).ListMaterials(names);
    for i := 0 to Min(names.Count, MAX_MATERIALS) - 1 do
    begin
      material       := Default(TObjectMaterial);
      material.index := i;
      material.color := '0';
      own := True;
      for k := 0 to High(inst.newmaterials) do
        if inst.newmaterials[k].index = i then
        begin
          material := inst.newmaterials[k];
          own      := (material.text = '') and (material.model < 0);   // solo tenia color
        end;
      // las que estan en otro TXD no se pueden nombrar en SetObjectMaterial
      if (own = False) or (names[i] = '') or (MaterialTexture(obj.TextureName, names[i]) = 0) then
        continue;
      material.model   := inst.id;
      material.txd     := obj.TextureName;
      material.texture := names[i];
      FCopiedAll := WithChange(FCopiedAll, material, False);
    end;
  finally
    names.Free;
  end;
  ShowToast(Tr('Copied the textures and colors of ') + obj.ModelName);
end;

procedure Twnd_materials.PasteFormat;
var
  i, k, done, limit: integer;
  list: TSubjects;
  inst: TINST;
  names: TStringList;
  pasted: TObjectMaterials;
begin
  if FCopiedId = 0 then
  begin
    ShowToast(Tr('Nothing copied yet: select an object and press Copy'));
    exit;
  end;
  done := 0;
  EndLive;
  GtaEditor.makeundogroup;
  list := Subjects;
  for i := 0 to High(list) do
  begin
    inst := list[i].inst;
    if inst.id = FCopiedId then
      pasted := Copy(FCopied)     // el mismo modelo: queda identico
    else
    begin
      // otro modelo: solo los index que tenga; los que no se copiaron no cambian
      limit := MAX_MATERIALS;
      if ModelOf(inst) <> nil then
      begin
        names := TStringList.Create;
        ModelOf(inst).ListMaterials(names);
        limit := names.Count;
        names.Free;
      end;
      pasted := inst.newmaterials;
      for k := 0 to High(FCopiedAll) do
        if FCopiedAll[k].index < limit then
          pasted := WithChange(pasted, FCopiedAll[k], False);
    end;
    Remember(list[i]);
    inst.newmaterials := pasted;
    Inc(done);
  end;
  GtaEditor.makeundogroup;

  if done = 0 then
    ShowToast(Tr('Original map objects cannot be retextured'))
  else if done = 1 then
    ShowToast(Tr('Textures and colors pasted'))
  else
    ShowToast(Format(Tr('Textures and colors pasted on %d objects'), [done]));
end;

// Si el index elegido del objeto activo es invisible.
function Twnd_materials.IndexHidden: boolean;
var
  i: integer;
begin
  Result := False;
  if Subject = nil then
    exit;
  with Subject do
    for i := 0 to High(newmaterials) do
      if newmaterials[i].index = Index then
        Result := IsHidden(newmaterials[i]);
end;

procedure Twnd_materials.PutHidden(var material: TObjectMaterial; var remove: boolean);
begin
  if FHiding = False then
  begin
    remove := IsHidden(material);
    exit;
  end;
  material.text    := '';
  material.color   := '0';
  material.model   := HIDDEN_MODEL;
  material.txd     := HIDDEN_TXD;
  material.texture := HIDDEN_TEXTURE;
end;

// Hace invisible el index elegido o, si ya lo es, le devuelve su textura original.
procedure Twnd_materials.HideClick(Sender: TObject);
begin
  if FCount = 0 then
    exit;
  FHiding := IndexHidden = False;
  if Edit(PutHidden, '') = 0 then
    ShowToast(Tr('Original map objects cannot be retextured'))
  else if FHiding then
    ShowToast(Format(Tr('Index %d is now invisible'), [Index]))
  else
    ShowToast(Format(Tr('Index %d is visible again'), [Index]));
end;

procedure Twnd_materials.ResetClick(Sender: TObject);
var
  material: TObjectMaterial;
begin
  material.index := Index;
  Change(material, True);
end;

procedure Twnd_materials.ResetAllClick(Sender: TObject);
var
  material: TObjectMaterial;
begin
  material.index := ALL_INDEXES;
  Change(material, True);
end;

initialization
  loadedtextures := TStringList.Create;
  loadedtextures.Sorted        := True;
  loadedtextures.CaseSensitive := True;
  livetexts := TStringList.Create;
  defines   := TStringList.Create;
  defines.CaseSensitive := True;

finalization
  livetexts.Free;
  defines.Free;
  loadedtextures.Free;
end.
