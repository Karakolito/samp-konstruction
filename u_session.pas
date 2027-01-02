{ El proyecto en marcha, aparte de los mapas guardados, como la partida de un juego.

  El .map solo cambia al guardar (Ctrl+S). Lo que se esta haciendo va a su propio archivo,
  PROJECT_FILE, junto al programa: se escribe solo cada autosave_minutes minutos, al cerrar,
  al guardar y al cambiar de mapa. "Continue Map" sigue desde el, asi que cerrar no pregunta
  nada. Son dos lineas de comentario, con el .map al que pertenece y si le faltan cambios, y
  despues lo mismo que un .map.

  Solo lo usa un editor a la vez (Owned). Un segundo abierto a la vez funciona sin el: no se
  autoguarda, y al cerrar pregunta. }
unit u_session;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math;

type
  TSession = class
  private
    FLock: THandle;
    FOwned: boolean;
    FForeign: boolean;      // el proyecto del disco no es el que hay abierto
    FNext: QWord;           // cuando toca el autoguardado
    FSaved: QWord;          // cuando fue el ultimo
    function ReadHead(out mapfile: string; out unsaved: boolean): boolean;
    procedure KeepOther;
  public
    constructor Create;
    destructor Destroy; override;
    function Exists: boolean;
    function Unsaved: boolean;       // el del disco tiene cambios que no estan en su .map
    function MapFile: string;
    procedure Load(lines: TStrings; out mapfile_: string; out unsaved_: boolean);
    // Guarda el mapa abierto. False si no se puede; fault dice por que.
    function Write(out fault: string): boolean;
    procedure Discard;               // el del disco ya no hace falta
    procedure Delete;
    property Owned: boolean read FOwned;
    // Hay uno en el disco que se perderia al empezar otro.
    property Foreign: boolean read FForeign;

    procedure Restart;               // la cuenta del autoguardado
    procedure Tick;                  // cada segundo, mas o menos
    function Countdown: string;      // lo que se lee al lado de los FPS
  end;

var
  Session: TSession;
  autosave_minutes: integer = 2;    // 0: sin autoguardado

// Cambia los minutos y los guarda para la proxima vez; se eligen en Editor Options.
procedure SetAutosave(minutes: integer);
// Escribe el archivo entero o deja el que habia; lanza una excepcion si no puede.
procedure WriteWhole(const filename: string; lines: TStrings);

implementation

uses
  Windows, Forms, Registry, u_edit, u_gllabel;

const
  MOVEFILE_WRITE_THROUGH = 8;
  PROJECT_FILE = '_project';               // detras del nombre del programa
  HEAD_FILE    = '// project map: ';
  HEAD_CHANGED = '// project unsaved: ';
  MAX_MINUTES  = 120;
  SAVED_MS     = 2500;                     // lo que se ve el aviso

function ProjectFile: string;
begin
  Result := ChangeFileExt(Application.ExeName, PROJECT_FILE);
end;

procedure WriteWhole(const filename: string; lines: TStrings);
begin
  lines.SaveToFile(filename + '.tmp');
  if MoveFileExW(PWideChar(UTF8Decode(filename + '.tmp')), PWideChar(UTF8Decode(filename)),
    MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) = False then
  begin
    SysUtils.DeleteFile(filename + '.tmp');
    raise EInOutError.Create(Tr('The file is in use or read-only.'));
  end;
end;

{ ---- TSession ---- }

constructor TSession.Create;
begin
  // el sistema lo borra al cerrarse el programa, aunque se cierre mal
  FLock := CreateFileW(PWideChar(UTF8Decode(ProjectFile + '.lock')), GENERIC_WRITE, 0, nil, CREATE_ALWAYS,
    FILE_ATTRIBUTE_HIDDEN or FILE_FLAG_DELETE_ON_CLOSE, 0);
  // si no se puede por otra causa, como una carpeta protegida, ya fallara al escribir
  FOwned   := (FLock <> INVALID_HANDLE_VALUE) or (GetLastError <> ERROR_SHARING_VIOLATION);
  FForeign := Exists;
  if FOwned and (FForeign = False) and FileExists(ProjectFile) then   // estropeado: se aparta
    MoveFileExW(PWideChar(UTF8Decode(ProjectFile)), PWideChar(UTF8Decode(ProjectFile + '_damaged')), MOVEFILE_REPLACE_EXISTING);
end;

destructor TSession.Destroy;
begin
  if FLock <> INVALID_HANDLE_VALUE then
    CloseHandle(FLock);
  inherited;
end;

function TSession.Exists: boolean;
var
  name: string;
  changed: boolean;
begin
  Result := ReadHead(name, changed);
end;

function TSession.ReadHead(out mapfile: string; out unsaved: boolean): boolean;
var
  source: TextFile;
  line: string;
begin
  mapfile := '';
  unsaved := False;
  Result  := False;
  if (FOwned = False) or (FileExists(ProjectFile) = False) then
    exit;
  try
    AssignFile(source, ProjectFile);
    FileMode := fmOpenRead;
    Reset(source);
    try
      ReadLn(source, line);
      Result  := Pos(HEAD_FILE, line) = 1;
      mapfile := Copy(line, Length(HEAD_FILE) + 1, MaxInt);
      ReadLn(source, line);
      unsaved := line = HEAD_CHANGED + '1';
    finally
      CloseFile(source);
    end;
  except
    on EInOutError do
      Result := False;
  end;
end;

function TSession.Unsaved: boolean;
var
  name: string;
begin
  ReadHead(name, Result);
end;

function TSession.MapFile: string;
var
  changed: boolean;
begin
  ReadHead(Result, changed);
end;

procedure TSession.Load(lines: TStrings; out mapfile_: string; out unsaved_: boolean);
begin
  if ReadHead(mapfile_, unsaved_) = False then
    raise EInOutError.Create(Tr('The project file is damaged.'));
  lines.LoadFromFile(ProjectFile);
  lines.Delete(0);
  lines.Delete(0);
end;

// Por si algo empieza un mapa sin haber preguntado por el que habia: se queda en la
// carpeta de los mapas, y se puede abrir.
procedure TSession.KeepOther;
var
  lines: TStringList;
  name, base: string;
  changed: boolean;
  n: integer;
begin
  lines := TStringList.Create;
  try
    Load(lines, name, changed);
    if changed = False then
      exit;
    base := ChangeFileExt(ExtractFileName(name), '');
    if base = '' then
      base := 'Map';
    ForceDirectories(GtaEditor.mapsfolder);
    n := 1;
    repeat
      name := Format('%s\%s (recovered %d).map', [GtaEditor.mapsfolder, base, n]);
      Inc(n);
    until FileExists(name) = False;
    WriteWhole(name, lines);
    ShowToast(Tr('Your previous project was kept in Maps'));
  finally
    lines.Free;
  end;
end;

function TSession.Write(out fault: string): boolean;
var
  lines: TStringList;
  text: string;
begin
  Result := False;
  fault  := Tr('Another editor is open.');
  if FOwned = False then
    exit;
  Restart;
  lines := TStringList.Create;
  try
    try
      if FForeign and Exists then
        KeepOther;
      text := GtaEditor.maptext;
      lines.Text := HEAD_FILE + currentmap + LineEnding +
        HEAD_CHANGED + IntToStr(Ord(text <> savedmap)) + LineEnding + CameraLine + LineEnding + text;
      WriteWhole(ProjectFile, lines);
      FForeign := False;
      Result   := True;
    except
      on e: Exception do
        fault := e.Message;
    end;
  finally
    lines.Free;
  end;
end;

procedure TSession.Discard;
begin
  FForeign := False;
end;

procedure TSession.Delete;
begin
  if FOwned then
    SysUtils.DeleteFile(ProjectFile);
  FForeign := False;
end;

procedure TSession.Restart;
begin
  FNext := GetTickCount64 + QWord(autosave_minutes) * 60000;
end;

procedure TSession.Tick;
var
  fault: string;
begin
  if (FOwned = False) or (autosave_minutes = 0) or (GtaEditor.hasopenmap = False) then
  begin
    Restart;    // empieza a contar cuando haya un mapa
    exit;
  end;
  if GetTickCount64 < FNext then
    exit;
  if Write(fault) then
    FSaved := GetTickCount64
  else
    ShowToast(Tr('Autosave failed: ') + fault);
end;

function TSession.Countdown: string;
var
  left: int64;
begin
  Result := '';
  if GtaEditor.hasopenmap = False then
    exit;
  if FOwned = False then
    exit(Tr('No autosave: another editor is open'));
  if (FSaved > 0) and (GetTickCount64 - FSaved < SAVED_MS) then
    exit(Tr('Autosaved'));
  if autosave_minutes = 0 then
    exit;
  left   := Max(0, (int64(FNext) - int64(GetTickCount64) + 999) div 1000);
  Result := Format(Tr('Autosave %d:%.2d'), [left div 60, left mod 60]);
end;

procedure SetAutosave(minutes: integer);
var
  reg: TRegistry;
begin
  autosave_minutes := EnsureRange(minutes, 0, MAX_MINUTES);
  Session.Restart;
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
      reg.WriteInteger('autosave_minutes', autosave_minutes);
  finally
    reg.Free;
  end;
end;

initialization
  Session := TSession.Create;

finalization
  Session.Free;

end.
