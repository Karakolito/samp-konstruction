{ Actualizaciones del editor, desde las versiones publicadas en GitHub.

  Al abrirse y despues cada CHECK_EVERY, si no se ha quitado en "Editor Options", pregunta en otro
  hilo cual es la ultima. Las de despues son calladas: solo se nota si hay una nueva. Solo pide esa pagina: no envia nada de la persona ni de sus mapas. Si es posterior a
  la de este programa, Notice pasa a True y TGtaEditor.showupdate ensena el boton que abre la
  ventana. En el inicio, Twnd_version dice la version, si esta al dia y sus cambios, que se guardan
  para cuando no haya conexion.

  Al aceptar, la ventana baja el .zip e InstallUpdate cambia los archivos:
    - lo bajado tiene que coincidir con la huella SHA-256 que da GitHub, y el programa que lleva
      dentro, ser de la version anunciada;
    - se descomprime en <programa>_update, al lado. Windows no deja borrar un programa abierto,
      pero si moverlo: los de antes van a <programa>_update\old y los nuevos, a su sitio. Si uno
      falla, vuelven todos los de antes;
    - el editor se cierra como siempre, con el proyecto guardado, y se abre el nuevo (Relaunch,
      en editor_mod.lpr), que borra esa carpeta.

  Para publicar una version: subir el numero en editor_mod.lpi y crear en GitHub la version vX.Y.Z
  con un solo .zip, que lleve editor_mod.exe y los demas archivos sin carpetas. }
unit u_updates;

{$mode delphi}

interface

uses
  u_lang, Windows, Classes, SysUtils, Controls, StdCtrls, ExtCtrls, u_overlay;

type
  TVersion = array[0..3] of integer;

  // Baja una direccion en otro hilo. Finished: ya esta, bien o con Fault.
  TDownload = class(TThread)
  private
    FUrl, FClean, FFault: string;
    FLimit: int64;
    FGot: longint;
    FRoot: pointer;         // la conexion; quien la quita de aqui la cierra
    procedure CloseRoot;
    procedure Fetch;
  protected
    procedure Execute; override;
  public
    Data: TMemoryStream;
    // clean: carpeta que borra antes de empezar. Sin url no baja nada.
    constructor Create(const url, clean: string; limit: int64);
    destructor Destroy; override;     // si estaba a medias, lo corta
    property Got: longint read FGot;
    property Fault: string read FFault;
  end;

  TRelease = record
    version: TVersion;
    name, notes, page: string;        // name: 1.4.0
    url, digest: string;              // del .zip; digest, en hexadecimal
    size: int64;
  end;

  TUpdateState = (usNone, usChecking, usCurrent, usAvailable, usFailed, usInstalled);

  TUpdater = class
  private
    FState: TUpdateState;
    FJob: TDownload;
    FQuiet: boolean;                  // FJob es de las que se hacen solas cada poco
    FNext: QWord;                     // cuando toca la siguiente de esas
    FHold: boolean;                   // la ventana esta abierta: Release no puede cambiar
    FSeen: string;                    // la version cuya ventana ya se ha abierto
    FRelease: TRelease;
    FFault, FSkip, FToast: string;
    FNotes, FNotesOf: string;         // los cambios de una version, y cual
    FAutomatic: boolean;
    procedure KeepNotes;
    procedure SetState(value: TUpdateState);
    procedure SetAutomatic(value: boolean);
    procedure Save;
  public
    OnChange: TNotifyEvent;
    destructor Destroy; override;
    procedure Start;                  // al abrirse el editor
    procedure Check;                  // pregunta ahora
    procedure Poll;                   // en cada imagen: recoge la respuesta y, si toca, pregunta
    procedure Skip;                   // no avisar mas de esta
    function Notice: boolean;         // hay una de la que avisar
    function Unseen: boolean;         // y no se ha abierto su ventana
    function Status: string;
    // Cambios de la nueva o, si no hay, de esta. '' si no se saben.
    function Changes(out version: string): string;
    function TakeToast: string;       // lo que haya que decir sobre la vista, una vez
    property State: TUpdateState read FState;
    property Release: TRelease read FRelease;
    property Automatic: boolean read FAutomatic write SetAutomatic;
  end;

  // Al lado del panel de inicio o, si no cabe, debajo y sin los cambios.
  Twnd_version = class(TOverlayPanel)
  private
    FStatus, FHead, FButton: TLabel;
    FFrame: TPanel;
    FNotes: TMemo;
    FDrawn: string;          // lo que ya muestra
    procedure ButtonClick(Sender: TObject);
    procedure Sync;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowBeside(start: TOverlayPanel; view: TWinControl);
  end;

var
  Updater: TUpdater;
  wnd_version: Twnd_version;

// La de este programa, como 1.3.0.
function CurrentVersion: string;
// Ventana con las novedades de la version nueva, para instalarla.
procedure OpenUpdateWindow;
// Al final de todo: si se acaba de actualizar, abre el nuevo.
// Cierra el editor, con el proyecto guardado, y lo abre otra vez. False si se queda abierto.
function OpenAgain: boolean;
procedure Relaunch;

// Para lo de dentro; aqui, para poder probarlo por partes.
function ParseVersion(const text: string; out version: TVersion): boolean;
function CompareVersions(const a, b: TVersion): integer;
function ParseRelease(const text: string; out release: TRelease): boolean;
procedure InstallUpdate(data: TMemoryStream; const release: TRelease);

implementation

uses
  Math, Graphics, Forms, Registry, WinInet, fpjson, jsonparser, zipper,
  FileUtil, LazFileUtils, LCLIntf, u_theme, u_gllabel, u_session, u_edit;

const
  API_URL    = 'https://api.github.com/repos/Karakolito/samp-konstruction/releases/latest';
  SITE       = 'https://github.com/Karakolito/samp-konstruction/';
  AGENT      = 'samp-konstruction';
  PROGRAM_   = 'editor_mod.exe';       // como se llama dentro del .zip
  MAX_ANSWER = 1 shl 20;
  MAX_ZIP    = 200 shl 20;
  TIMEOUT    = 15000;                  // ms
  CHECK_EVERY = 5 * 60 * 1000;         // ms; GitHub deja preguntar 60 veces por hora

var
  relaunching: boolean = False;

{ ---- Versiones ---- }

// 1.4, v1.4.0 o 1.4.0.0. False con cualquier otra cosa.
function ParseVersion(const text: string; out version: TVersion): boolean;
var
  parts: TStringList;
  i: integer;
begin
  FillChar(version, SizeOf(version), 0);
  parts := TStringList.Create;
  try
    parts.StrictDelimiter := True;
    parts.Delimiter       := '.';
    parts.DelimitedText   := StringReplace(LowerCase(Trim(text)), 'v', '', []);
    Result := (parts.Count >= 1) and (parts.Count <= 4);
    for i := 0 to Min(parts.Count, 4) - 1 do
      Result := Result and TryStrToInt(parts[i], version[i]) and (version[i] >= 0);
  finally
    parts.Free;
  end;
end;

function CompareVersions(const a, b: TVersion): integer;
var
  i: integer;
begin
  Result := 0;
  for i := 0 to 3 do
    if Result = 0 then
      Result := Sign(a[i] - b[i]);
end;

function VersionText(const version: TVersion): string;
begin
  Result := Format('%d.%d.%d', [version[0], version[1], version[2]]);
  if version[3] > 0 then
    Result := Result + '.' + IntToStr(version[3]);
end;

function FileVersion(const filename: string; out version: TVersion): boolean;
var
  name: unicodestring;
  size, handle, length_: DWORD;
  data: pointer;
  info: PVSFixedFileInfo;
begin
  FillChar(version, SizeOf(version), 0);
  Result := False;
  name := UTF8Decode(filename);
  size := GetFileVersionInfoSizeW(PWideChar(name), @handle);
  if size = 0 then
    exit;
  GetMem(data, size);
  try
    if GetFileVersionInfoW(PWideChar(name), 0, size, data) and VerQueryValueW(data, '\', pointer(info), length_) then
    begin
      version[0] := HiWord(info^.dwFileVersionMS);
      version[1] := LoWord(info^.dwFileVersionMS);
      version[2] := HiWord(info^.dwFileVersionLS);
      version[3] := LoWord(info^.dwFileVersionLS);
      Result := True;
    end;
  finally
    FreeMem(data);
  end;
end;

var
  known: boolean;      // si se ha podido leer own; si no, no se sabe si hay otra mas nueva
  own: TVersion;       // se lee al empezar: despues el archivo puede ser ya el nuevo

function CurrentVersion: string;
begin
  Result := VersionText(own);
end;

{ ---- Descarga ---- }

constructor TDownload.Create(const url, clean: string; limit: int64);
begin
  Data   := TMemoryStream.Create;
  FUrl   := url;
  FClean := clean;
  FLimit := limit;
  inherited Create(False);
end;

destructor TDownload.Destroy;
begin
  Terminate;
  CloseRoot;      // lo que este esperando de la red falla en el acto
  inherited;      // espera al hilo
  Data.Free;
end;

procedure TDownload.CloseRoot;
var
  root: pointer;
begin
  root := System.InterlockedExchange(FRoot, nil);
  if root <> nil then
    InternetCloseHandle(root);
end;

procedure TDownload.Execute;
var
  i: integer;
begin
  // el editor de antes puede tardar un poco en acabar de cerrarse
  if FClean <> '' then
    for i := 1 to 20 do
      if Terminated or (DirectoryExistsUTF8(FClean) = False) or DeleteDirectory(FClean, False) then
        break
      else
        Sleep(250);
  if (FUrl = '') or Terminated then
    exit;
  try
    Fetch;
  except
    on E: Exception do
      FFault := E.Message;
  end;
  CloseRoot;
end;

procedure TDownload.Fetch;
const
  FLAGS = INTERNET_FLAG_RELOAD or INTERNET_FLAG_NO_CACHE_WRITE or INTERNET_FLAG_NO_COOKIES or INTERNET_FLAG_NO_UI;
var
  root, page: HINTERNET;
  wait, status, size, index, got_: DWORD;
  buffer: array[0..32767] of byte;
begin
  root := InternetOpenW(AGENT, INTERNET_OPEN_TYPE_PRECONFIG, nil, nil, 0);
  if root = nil then
    raise Exception.Create(Tr('No connection'));
  FRoot := root;
  if Terminated then
    exit;
  wait := TIMEOUT;
  InternetSetOption(root, INTERNET_OPTION_CONNECT_TIMEOUT, @wait, SizeOf(wait));
  InternetSetOption(root, INTERNET_OPTION_RECEIVE_TIMEOUT, @wait, SizeOf(wait));
  page := InternetOpenUrlW(root, PWideChar(UTF8Decode(FUrl)), nil, 0, FLAGS, 0);
  if page = nil then
    raise Exception.Create(Tr('GitHub could not be reached'));
  try
    size   := SizeOf(status);
    index  := 0;
    status := 0;
    HttpQueryInfoW(page, HTTP_QUERY_STATUS_CODE or HTTP_QUERY_FLAG_NUMBER, @status, size, index);
    if status <> 200 then
      raise Exception.CreateFmt(Tr('GitHub answered with error %d'), [status]);
    repeat
      if InternetReadFile(page, @buffer, SizeOf(buffer), got_) = False then
        raise Exception.Create(Tr('The connection was cut'));
      if Data.Size + got_ > FLimit then
        raise Exception.Create(Tr('The answer is too big'));
      Data.WriteBuffer(buffer, got_);
      FGot := Data.Size;
    until (got_ = 0) or Terminated;
  finally
    InternetCloseHandle(page);
  end;
end;

{ ---- Lo que dice GitHub ---- }

// False si no es una version que se pueda instalar desde aqui.
function ParseRelease(const text: string; out release: TRelease): boolean;
const
  HASH = 'sha256:';
var
  root, item: TJSONData;
  answer: TJSONObject;
  assets: TJSONArray;
  i: integer;
begin
  Result  := False;
  release := Default(TRelease);
  root    := nil;
  try
    try
      root := GetJSON(text);
      if (root is TJSONObject) = False then
        exit;
      answer := TJSONObject(root);
      if ParseVersion(answer.Get('tag_name', ''), release.version) = False then
        exit;
      release.name  := VersionText(release.version);
      release.notes := answer.Get('body', '');
      release.page  := answer.Get('html_url', '');
      if Pos(SITE, release.page) <> 1 then
        release.page := SITE + 'releases';
      if answer.Find('assets', assets) then
        for i := 0 to assets.Count - 1 do
        begin
          item := assets[i];
          if (item is TJSONObject) and (LowerCase(ExtractFileExt(TJSONObject(item).Get('name', ''))) = '.zip') then
          begin
            release.url    := TJSONObject(item).Get('browser_download_url', '');
            release.size   := TJSONObject(item).Get('size', int64(0));
            release.digest := LowerCase(TJSONObject(item).Get('digest', ''));
            break;
          end;
        end;
      if Pos(HASH, release.digest) = 1 then
        Delete(release.digest, 1, Length(HASH))
      else
        release.digest := '';
      if Pos(SITE, release.url) <> 1 then
        release.url := '';       // se avisa igual, y se baja a mano desde la pagina
      Result := True;
    except
      on Exception do
        Result := False;         // no es lo que se esperaba
    end;
  finally
    root.Free;
  end;
end;

{ ---- Instalar ---- }

const
  PROV_RSA_AES_    = 24;
  VERIFY_CONTEXT   = $F0000000;
  CALG_SHA_256_    = $800C;
  HP_HASHVAL_      = 2;

function CryptAcquireContextW(out prov: PtrUInt; container, provider: PWideChar; kind, flags: DWORD): BOOL; stdcall; external 'advapi32.dll';
function CryptReleaseContext(prov: PtrUInt; flags: DWORD): BOOL; stdcall; external 'advapi32.dll';
function CryptCreateHash(prov: PtrUInt; alg: DWORD; key: PtrUInt; flags: DWORD; out hash: PtrUInt): BOOL; stdcall; external 'advapi32.dll';
function CryptHashData(hash: PtrUInt; data: pointer; size, flags: DWORD): BOOL; stdcall; external 'advapi32.dll';
function CryptGetHashParam(hash: PtrUInt; what: DWORD; data: pointer; var size: DWORD; flags: DWORD): BOOL; stdcall; external 'advapi32.dll';
function CryptDestroyHash(hash: PtrUInt): BOOL; stdcall; external 'advapi32.dll';

// En hexadecimal y minusculas; '' si Windows no puede.
function Sha256(data: TMemoryStream): string;
var
  prov, hash: PtrUInt;
  value: array[0..31] of byte;
  size: DWORD;
  i: integer;
begin
  Result := '';
  if CryptAcquireContextW(prov, nil, nil, PROV_RSA_AES_, VERIFY_CONTEXT) = False then
    exit;
  if CryptCreateHash(prov, CALG_SHA_256_, 0, 0, hash) then
  begin
    size := SizeOf(value);
    if CryptHashData(hash, data.Memory, data.Size, 0) and CryptGetHashParam(hash, HP_HASHVAL_, @value, size, 0) then
      for i := 0 to High(value) do
        Result := Result + LowerCase(IntToHex(value[i], 2));
    CryptDestroyHash(hash);
  end;
  CryptReleaseContext(prov, 0);
end;

function UpdateFolder: string;
begin
  Result := ChangeFileExt(Application.ExeName, '_update') + PathDelim;
end;

// Insiste un poco: un antivirus puede estar mirando el archivo recien escrito.
procedure MoveFile_(const from, to_: string);
const
  WRITE_THROUGH = 8;
var
  i: integer;
  error: DWORD;
begin
  for i := 1 to 12 do
  begin
    if MoveFileExW(PWideChar(UTF8Decode(from)), PWideChar(UTF8Decode(to_)), WRITE_THROUGH) then
      exit;
    error := GetLastError;
    Sleep(150);
  end;
  raise Exception.Create(ExtractFileName(to_) + Tr(' could not be replaced: ') + SysErrorMessage(error));
end;

function SameContent(const a, b: string): boolean;
var
  x, y: TMemoryStream;
begin
  x := TMemoryStream.Create;
  y := TMemoryStream.Create;
  try
    x.LoadFromFile(a);
    y.LoadFromFile(b);
    Result := (x.Size = y.Size) and CompareMem(x.Memory, y.Memory, x.Size);
  finally
    x.Free;
    y.Free;
  end;
end;

procedure Unpack(const archive, folder: string);
var
  zip: TUnZipper;
  i: integer;
  name: string;
begin
  zip := TUnZipper.Create;
  try
    zip.FileName   := archive;
    zip.OutputPath := folder;
    zip.Examine;
    // solo archivos sueltos: ninguno puede salir de la carpeta
    for i := 0 to zip.Entries.Count - 1 do
    begin
      name := zip.Entries[i].ArchiveFileName;
      if (name = '') or (name[1] = '.') or (LastDelimiter('/\:', name) > 0) then
        raise Exception.Create(Tr('The download has files that were not expected'));
    end;
    zip.UnZipAllFiles;
  finally
    zip.Free;
  end;
end;

// Cambia los archivos del editor por los de release, que vienen en data. Si no se puede, lanza una
// excepcion con lo ocurrido y queda todo como estaba.
procedure InstallUpdate(data: TMemoryStream; const release: TRelease);
var
  base, fresh, old, target: string;
  found: TVersion;
  files: TStringList;
  moved, placed: TStringList;     // los de antes ya apartados; los nuevos ya en su sitio
  i: integer;
  search: TSearchRec;
begin
  if (release.digest = '') or (Sha256(data) <> release.digest) then
    raise Exception.Create(Tr('The download is damaged. Try again.'));
  base  := UpdateFolder;
  fresh := base + 'new' + PathDelim;
  old   := base + 'old' + PathDelim;
  if DirectoryExistsUTF8(base) then
    DeleteDirectory(base, False);
  if (ForceDirectoriesUTF8(fresh) = False) or (ForceDirectoriesUTF8(old) = False) then
    raise Exception.Create(Tr('The editor cannot write in its folder.'));

  files  := TStringList.Create;
  moved  := TStringList.Create;
  placed := TStringList.Create;
  try
    try
      data.SaveToFile(base + 'update.zip');
      Unpack(base + 'update.zip', fresh);
      // si no fuera la anunciada, volveria a avisar de ella una y otra vez
      if (FileVersion(fresh + PROGRAM_, found) = False) or (CompareVersions(found, release.version) <> 0) then
        raise Exception.Create(Tr('The download is not version ') + release.name + '.');
      if FindFirstUTF8(fresh + '*', faAnyFile, search) = 0 then
        repeat
          if search.Attr and faDirectory = 0 then
            files.Add(search.Name);
        until FindNextUTF8(search) <> 0;
      FindCloseUTF8(search);

      for i := 0 to files.Count - 1 do
      begin
        target := ExtractFilePath(Application.ExeName) + files[i];
        if SameText(files[i], PROGRAM_) then
          target := Application.ExeName;      // aunque le hayan cambiado el nombre
        if FileExistsUTF8(target) then
        begin
          if SameContent(target, fresh + files[i]) then
            continue;
          MoveFile_(target, old + files[i]);
          moved.Values[files[i]] := target;
        end;
        MoveFile_(fresh + files[i], target);
        placed.Add(target);
      end;
    except
      on Exception do
      begin
        for i := 0 to placed.Count - 1 do
          DeleteFileUTF8(placed[i]);
        for i := 0 to moved.Count - 1 do
          MoveFile_(old + moved.Names[i], moved.ValueFromIndex[i]);
        DeleteDirectory(base, False);
        raise;
      end;
    end;
  finally
    files.Free;
    moved.Free;
    placed.Free;
  end;
end;

procedure Relaunch;
var
  name, line: unicodestring;
  start: TStartupInfoW;
  info: TProcessInformation;
begin
  if relaunching = False then
    exit;
  FreeAndNil(Session);       // suelta el proyecto para el que se abre
  name  := UTF8Decode(Application.ExeName);
  line  := GetCommandLineW;  // con la misma carpeta del juego
  UniqueString(line);
  start := Default(TStartupInfoW);
  start.cb := SizeOf(start);
  if CreateProcessW(PWideChar(name), PWideChar(line), nil, nil, False, 0, nil, nil, start, info) then
  begin
    CloseHandle(info.hThread);
    CloseHandle(info.hProcess);
  end;
end;

{ ---- TUpdater ---- }

destructor TUpdater.Destroy;
begin
  FJob.Free;
  inherited;
end;

procedure TUpdater.Start;
var
  reg: TRegistry;
  clean, url: string;
begin
  FAutomatic := True;
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, False) then
    begin
      if reg.ValueExists('update_check') then
        FAutomatic := reg.ReadBool('update_check');
      if reg.ValueExists('update_skip') then
        FSkip := reg.ReadString('update_skip');
      if reg.ValueExists('update_notes') and reg.ValueExists('update_notes_of') then
      begin
        FNotes   := reg.ReadString('update_notes');
        FNotesOf := reg.ReadString('update_notes_of');
      end;
    end;
  finally
    reg.Free;
  end;

  clean := '';
  if Session.Owned and DirectoryExistsUTF8(UpdateFolder) then    // si no, puede ser de otro editor abierto
  begin
    clean := UpdateFolder;
    if DirectoryExistsUTF8(clean + 'old') then
      FToast := Tr('Updated to version ') + CurrentVersion;
  end;
  url := '';
  if FAutomatic then
  begin
    url := API_URL;
    SetState(usChecking);
  end;
  if (clean <> '') or (url <> '') then
    FJob := TDownload.Create(url, clean, MAX_ANSWER);
end;

procedure TUpdater.Check;
begin
  if ((FJob <> nil) and (FQuiet = False)) or (FState = usInstalled) then
    exit;
  FSkip := '';         // si la pide, quiere verla
  Save;
  SetState(usChecking);
  if FJob = nil then
    FJob := TDownload.Create(API_URL, '', MAX_ANSWER);
  FQuiet := False;     // si ya estaba preguntando sola, vale esa respuesta
end;

procedure TUpdater.Poll;
var
  job: TDownload;
  text, fault, before: string;
  found: TRelease;
begin
  if FHold then
    exit;
  if FJob = nil then
  begin
    if (FAutomatic = False) or (FState = usInstalled) or (GetTickCount64 < FNext) then
      exit;
    FQuiet := True;
    FJob   := TDownload.Create(API_URL, '', MAX_ANSWER);
    exit;
  end;
  if FJob.Finished = False then
    exit;
  job   := FJob;
  FJob  := nil;
  FNext := GetTickCount64 + CHECK_EVERY;
  try
    if (FQuiet = False) and (FState <> usChecking) then
      exit;            // solo tenia que limpiar
    fault := job.Fault;
    if fault = '' then
    begin
      SetString(text, PChar(job.Data.Memory), job.Data.Size);
      if ParseRelease(text, found) = False then
        fault := Tr('GitHub gave an answer that was not expected');
    end;
    if FQuiet and ((fault <> '') or (FAutomatic = False)) then
      exit;            // sin conexion, por ejemplo: sigue lo que se sabia, y ya preguntara otra vez
    before := '';
    if FState = usAvailable then
      before := FRelease.name;
    FFault := fault;
    if fault = '' then
      FRelease := found;
    if (FFault = '') and known and (CompareVersions(FRelease.version, own) = 0) then
      KeepNotes;
    if FFault <> '' then
      SetState(usFailed)
    else if known and (CompareVersions(FRelease.version, own) > 0) then
    begin
      SetState(usAvailable);
      if Notice and (FToast = '') and (FRelease.name <> before) then    // de cada una, una vez
        FToast := Format(Tr('Version %s of the editor is available'), [FRelease.name]);
    end
    else
      SetState(usCurrent);
  finally
    job.Free;
  end;
end;

procedure TUpdater.SetState(value: TUpdateState);
begin
  FState := value;
  if Assigned(OnChange) then
    OnChange(Self);
end;

procedure TUpdater.SetAutomatic(value: boolean);
begin
  if value = FAutomatic then
    exit;
  FAutomatic := value;
  Save;
end;

procedure TUpdater.Save;
var
  reg: TRegistry;
begin
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
    begin
      reg.WriteBool('update_check', FAutomatic);
      reg.WriteString('update_skip', FSkip);
    end;
  finally
    reg.Free;
  end;
end;

procedure TUpdater.Skip;
begin
  FSkip  := FRelease.name;
  FToast := '';
  Save;
  SetState(FState);
end;

function TUpdater.Notice: boolean;
begin
  Result := (FState = usAvailable) and (FRelease.name <> FSkip);
end;

function TUpdater.Unseen: boolean;
begin
  Result := Notice and (FRelease.name <> FSeen);
end;

function TUpdater.Status: string;
begin
  case FState of
    usChecking:  Result := Tr('Checking...');
    usCurrent:   Result := Tr('Up to date: it is the latest version.');
    usAvailable: Result := Format(Tr('Version %s is available.'), [FRelease.name]);
    usFailed:    Result := FFault + '.';
    usInstalled: Result := Format(Tr('Version %s opens next time.'), [FRelease.name]);
    else
      Result := '';
  end;
end;

// Guarda los cambios de Release, que es la de este programa o la que se acaba de instalar.
procedure TUpdater.KeepNotes;
var
  reg: TRegistry;
begin
  if (FNotes = FRelease.notes) and (FNotesOf = FRelease.name) then
    exit;
  FNotes   := FRelease.notes;
  FNotesOf := FRelease.name;
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
    begin
      reg.WriteString('update_notes', FNotes);
      reg.WriteString('update_notes_of', FNotesOf);
    end;
  finally
    reg.Free;
  end;
end;

function TUpdater.Changes(out version: string): string;
begin
  version := FRelease.name;
  Result  := FRelease.notes;
  if FState in [usAvailable, usInstalled] then
    exit;
  version := CurrentVersion;
  Result  := '';
  if FNotesOf = version then
    Result := FNotes;
end;

function TUpdater.TakeToast: string;
begin
  Result := FToast;
  FToast := '';
end;

{ ---- Ventana ---- }

// Las novedades se escriben para la pagina: aqui, sin sus marcas.
function PlainNotes(const notes: string): string; forward;

type
  TUpdateWindow = class(TDarkForm)
  private
    FJob: TDownload;
    FTimer: TTimer;
    FBar, FDone: TPanel;
    FStatus: TLabel;
    FUpdate, FLater, FOther: TDarkButton;   // FOther: "Skip this version" o "Open the page"
    procedure Say(const text: string; color: TColor);
    procedure Failed(const text: string);
    procedure UpdateClick(Sender: TObject);
    procedure OtherClick(Sender: TObject);
    procedure Tick(Sender: TObject);
  public
    constructor CreateNew(AOwner: TComponent; Num: integer = 0); override;
    destructor Destroy; override;
  end;

function PlainNotes(const notes: string): string;
var
  lines: TStringList;
  i: integer;
begin
  lines := TStringList.Create;
  try
    lines.Text := StringReplace(StringReplace(notes, '**', '', [rfReplaceAll]), '`', '', [rfReplaceAll]);
    for i := 0 to lines.Count - 1 do
      if (Copy(lines[i], 1, 2) = '- ') or (Copy(lines[i], 1, 2) = '* ') then
        lines[i] := #$E2#$80#$A2 + Copy(lines[i], 2, MaxInt)
      else
        while Copy(lines[i], 1, 1) = '#' do
          lines[i] := TrimLeft(Copy(lines[i], 2, MaxInt));
    Result := lines.Text;
  finally
    lines.Free;
  end;
end;

constructor TUpdateWindow.CreateNew(AOwner: TComponent; Num: integer);
const
  W      = 540;
  MARGIN = 20;
  INNER  = W - 2 * MARGIN;
  NOTES  = 210;
var
  frame: TPanel;
  y: integer;
begin
  inherited CreateNew(AOwner, Num);
  Caption     := Tr('Update available');
  ClientWidth := W;
  with AddText(Format(Tr('Version %s is available'), [Updater.Release.name]), MARGIN, 14) do
    Font.Height := -17;
  AddText(Format(Tr('You have version %s.'), [CurrentVersion]), MARGIN, 40, OVERLAY_DIM);

  frame := TPanel.Create(Self);
  frame.Parent      := Self;
  frame.BevelOuter  := bvNone;
  frame.Color       := OVERLAY_FIELD;
  frame.BorderWidth := 8;
  frame.SetBounds(MARGIN, 66, INNER, NOTES);
  with TMemo.Create(Self) do
  begin
    Parent      := frame;
    Align       := alClient;
    BorderStyle := bsNone;
    Color       := OVERLAY_FIELD;
    Font.Color  := OVERLAY_TEXT;
    ReadOnly    := True;
    TabStop     := False;
    ScrollBars  := ssAutoVertical;
    Text        := PlainNotes(Updater.Release.notes);
  end;

  y := 66 + NOTES + 12;
  FStatus := AddText('', MARGIN, y);
  FStatus.AutoSize := False;
  FStatus.WordWrap := True;
  FStatus.SetBounds(MARGIN, y, INNER, 34);
  Inc(y, 40);
  FBar := TPanel.Create(Self);
  FBar.Parent     := Self;
  FBar.BevelOuter := bvNone;
  FBar.Color      := OVERLAY_FIELD;
  FBar.SetBounds(MARGIN, y, INNER, 4);
  FBar.Visible := False;
  FDone := TPanel.Create(Self);
  FDone.Parent     := FBar;
  FDone.BevelOuter := bvNone;
  FDone.Color      := OVERLAY_MARK;
  FDone.SetBounds(0, 0, 0, 4);
  Inc(y, 16);

  FOther  := TDarkButton.Make(Self, Tr('Skip this version'), MARGIN, y, 130, 30, OtherClick);
  FLater  := TDarkButton.Make(Self, Tr('Later'), W - MARGIN - 92, y, 92, 30, nil);
  FLater.ModalResult := mrCancel;
  FUpdate := TDarkButton.Make(Self, Tr('Update and restart'), W - MARGIN - 92 - 8 - 150, y, 150, 30, UpdateClick);
  FUpdate.Primary := True;
  DefaultButton := FUpdate;
  First         := FUpdate;
  ClientHeight  := y + 30 + MARGIN;

  FTimer := TTimer.Create(Self);
  FTimer.Enabled  := False;
  FTimer.Interval := 50;
  FTimer.OnTimer  := Tick;

  if (Updater.Release.url = '') or (Updater.Release.digest = '') then
    Failed(Tr('This version has to be downloaded from its page.'))
  else if GtaEditor.hasopenmap then
    Say(Tr('The editor closes and opens again. Your map is kept, also what is not saved: choose "Continue Map".'), OVERLAY_DIM)
  else
    Say(Tr('The editor closes and opens again.'), OVERLAY_DIM);
end;

destructor TUpdateWindow.Destroy;
begin
  FTimer.Enabled := False;
  FreeAndNil(FJob);
  inherited;
end;

procedure TUpdateWindow.Say(const text: string; color: TColor);
begin
  FStatus.Font.Color := color;
  FStatus.Caption    := text;
end;

procedure TUpdateWindow.Failed(const text: string);
begin
  Say(text, OVERLAY_TEXT);
  FBar.Visible    := False;
  FUpdate.Caption := Tr('Try again');
  FUpdate.Enabled := (Updater.Release.url <> '') and (Updater.Release.digest <> '');
  FLater.Caption  := Tr('Later');
  FOther.Caption  := Tr('Open the page');
  FOther.Visible  := True;
end;

procedure TUpdateWindow.UpdateClick(Sender: TObject);
begin
  if FJob <> nil then
    exit;
  if Session.Owned = False then
  begin
    Failed(Tr('There is another editor open. Close it and try again.'));
    exit;
  end;
  FUpdate.Enabled := False;
  FOther.Visible  := False;
  FLater.Caption  := Tr('Cancel');
  FDone.Width     := 0;
  FBar.Visible    := True;
  Say(Tr('Downloading...'), OVERLAY_DIM);
  FJob := TDownload.Create(Updater.Release.url, '', MAX_ZIP);
  FTimer.Enabled := True;
end;

procedure TUpdateWindow.OtherClick(Sender: TObject);
begin
  if FUpdate.Caption = Tr('Try again') then
    OpenURL(Updater.Release.page)
  else
    Updater.Skip;
  ModalResult := mrCancel;
end;

procedure TUpdateWindow.Tick(Sender: TObject);
var
  job: TDownload;
  size: int64;
begin
  if FJob = nil then
    exit;
  size := Max(1, Updater.Release.size);
  FDone.Width := Round(FBar.Width * Min(1, FJob.Got / size));
  if FJob.Finished = False then
  begin
    Say(Format(Tr('Downloading... %.1f of %.1f MB'), [FJob.Got / 1048576, size / 1048576]), OVERLAY_DIM);
    exit;
  end;
  FTimer.Enabled := False;
  job  := FJob;
  FJob := nil;
  try
    if job.Fault <> '' then
    begin
      Failed(job.Fault + '.');
      exit;
    end;
    Say(Tr('Installing...'), OVERLAY_DIM);
    FLater.Enabled := False;
    Update;
    try
      InstallUpdate(job.Data, Updater.Release);
      ModalResult := mrOk;
    except
      on E: Exception do
        Failed(E.Message);
    end;
    FLater.Enabled := True;
  finally
    job.Free;
  end;
end;

function OpenAgain: boolean;
begin
  relaunching := True;
  GtaEditor.Close;
  // si no se ha podido guardar el proyecto y prefiere no cerrar
  Result := Application.Terminated;
  if Result = False then
    relaunching := False;
end;

procedure OpenUpdateWindow;
var
  wnd: TUpdateWindow;
  done: boolean;
begin
  if Updater.State <> usAvailable then
    exit;
  Updater.TakeToast;
  Updater.FHold := True;
  try
    wnd := TUpdateWindow.CreateNew(GtaEditor);
    try
      done := wnd.ShowModal = mrOk;
    finally
      wnd.Free;
    end;
  finally
    Updater.FHold := False;
  end;
  Updater.FSeen := Updater.Release.name;
  if done = False then
    exit;
  Updater.SetState(usInstalled);
  Updater.KeepNotes;
  if OpenAgain = False then
    ShowToast(Updater.Status);
end;

{ ---- Tarjeta del inicio ---- }

const
  CARD_W    = 330;
  CARD_LOW  = 100;           // alto sin los cambios
  CARD_GAP  = 12;
  GOOD      = $006EC85C;     // verde

constructor Twnd_version.Create(AOwner: TComponent);

  function text(y: integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent   := Self;
    Result.AutoSize := False;
    Result.SetBounds(10, y, CARD_W - 20, 16);
    Result.Anchors  := [akLeft, akTop, akRight];
  end;

begin
  inherited Create(AOwner);
  Attach;                    // se va con el panel de inicio, no con Esc
  BigTitle;
  Title   := Tr('Version ') + CurrentVersion;
  Width   := CARD_W;
  Height  := 386;
  FStatus := text(40);
  FHead   := text(70);
  FHead.Font.Style := [fsBold];

  FFrame := TPanel.Create(Self);
  FFrame.Parent      := Self;
  FFrame.BevelOuter  := bvNone;
  FFrame.Color       := OVERLAY_FIELD;
  FFrame.BorderWidth := 8;
  FFrame.SetBounds(10, 92, Width - 20, Height - 92 - 48);
  FFrame.Anchors     := [akLeft, akTop, akRight, akBottom];
  FNotes := TMemo.Create(Self);
  FNotes.Parent      := FFrame;
  FNotes.Align       := alClient;
  FNotes.BorderStyle := bsNone;
  FNotes.Color       := OVERLAY_FIELD;
  FNotes.Font.Color  := OVERLAY_TEXT;
  FNotes.ReadOnly    := True;
  FNotes.TabStop     := False;
  FNotes.ScrollBars  := ssAutoVertical;

  FButton := MakeButton(Self, '', ButtonClick);
  FButton.SetBounds(10, Height - 38, Width - 20, 28);
  FButton.Anchors := [akLeft, akRight, akBottom];
end;

procedure Twnd_version.ButtonClick(Sender: TObject);
begin
  if Updater.State = usAvailable then
    OpenUpdateWindow
  else
    Updater.Check;
  Sync;
end;

procedure Twnd_version.Sync;
var
  version, notes, status, now_: string;
begin
  notes  := Updater.Changes(version);
  status := Updater.Status;
  if Updater.State = usNone then
    status := Tr('It does not look for updates on its own.');
  now_ := IntToStr(Ord(Updater.State)) + status + #0 + version + #0 + notes;
  if now_ = FDrawn then
    exit;
  FDrawn := now_;

  FStatus.Caption    := status;
  FStatus.Font.Color := OVERLAY_DIM;
  if Updater.State = usCurrent then
    FStatus.Font.Color := GOOD
  else if Updater.State in [usAvailable, usInstalled] then
    FStatus.Font.Color := OVERLAY_MARK;

  FHead.Caption := Tr('Changes in version ') + version;
  if notes <> '' then
    FNotes.Text := PlainNotes(notes)
  else if Updater.State = usChecking then
    FNotes.Text := ''
  else
    FNotes.Text := Tr('Press "Check now" to read the changes.');

  FButton.Caption := Tr('Check now');
  if Updater.State = usAvailable then
    FButton.Caption := Format(Tr('Update to version %s...'), [version]);
  FButton.Enabled := (Updater.State in [usChecking, usInstalled]) = False;
  MarkButton(FButton, Updater.State = usAvailable);
end;

procedure Twnd_version.ShowBeside(start: TOverlayPanel; view: TWinControl);
var
  corner: TPoint;
  x, y: integer;
  beside: boolean;
begin
  corner := start.Parent.ScreenToClient(view.ClientToScreen(Point(0, 0)));
  x := start.Left - corner.x;
  y := start.Top - corner.y;
  beside := x + start.Width + 2 * CARD_GAP + CARD_W <= view.Width;
  if (beside = False) and (y + start.Height + 2 * CARD_GAP + CARD_LOW > view.Height) then
  begin
    HidePanel;               // no cabe: queda el boton, si hay una nueva
    exit;
  end;
  FHead.Visible  := beside;
  FFrame.Visible := beside;
  Sync;
  if beside then
    ShowAt(view, x + start.Width + CARD_GAP, y, CARD_W, start.Height)
  else
    ShowAt(view, x, y + start.Height + CARD_GAP, start.Width, CARD_LOW);
end;

initialization
  known   := FileVersion(ParamStr(0), own) and (own[0] > 0);
  Updater := TUpdater.Create;

finalization
  FreeAndNil(Updater);
end.
