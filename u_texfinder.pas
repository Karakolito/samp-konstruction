{
  Buscador de texturas por nombre ("Texture finder").

  La primera vez recorre las cabeceras de todos los TXD de los IMG cargados y
  guarda un indice en memoria. Las imagenes se leen del IMG solo al mostrarlas.
  Los IMG se abren en modo lectura, sin pasar por GTAINTERFACE.dll, para no
  cambiar el IMG que el editor tiene activo.

  Con un objeto seleccionado, el doble clic le pone la textura en el index elegido
  en Twnd_materials; sin el, copia su nombre.

  Tiene tres pestanas, cada una con su busqueda (FKept). "Saved": las favoritas; el clic derecho sobre una textura, aqui o en el panel de un
  objeto (u_infopanel), la guarda o la quita. "Recent": las ultimas usadas y las pulsadas
  en ese panel. Van al archivo '_textures', junto al programa: una por linea, con S o R
  delante de su Key, que no depende de en que TXD se encontro.
}
unit u_texfinder;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  Clipbrd, crc, u_texviewer, u_overlay, u_theme;

type
  // Una textura dentro de un TXD.
  TTextureEntry = class
    Name, Txd: string;     // Txd sin extension
    Img: integer;          // posicion en city.imgfile
    Offset, Size: int64;   // bloque de la textura dentro del IMG
    Width, Height: integer;
    Key: string;           // igual en las copias de una misma textura
  end;

  TTextureSection = (tsAll, tsRecent, tsSaved);   // en el orden de las pestanas

  Twnd_texfinder = class(TOverlayPanel)
  private
    FEntries: TList;       // ordenadas por Key
    FResults: TList;       // la primera copia de cada textura encontrada
    FSearch: TEdit;
    FStatus: TLabel;
    FUsedBy: TMemo;
    FGallery: TTextureGallery;
    FDelay: TTimer;
    FFound: integer;
    FSection: TTextureSection;
    FTabs: TDarkTabs;
    FKept: array[TTextureSection] of record    // como se dejo cada una
      query: string;
      place: integer;
    end;
    FSaved, FRecent: TStringList;   // Key; la ultima, al final
    procedure LoadLists;
    procedure SaveLists;
    procedure EnsureIndex;
    function LowerBound(const key: string): integer;
    function FindTexture(const name, source: string): TTextureEntry;
    function ToggleSaved(entry: TTextureEntry): boolean;
    procedure AddRecent(entry: TTextureEntry);
    procedure ListKept(const query: string);
    procedure MarkResults;
    procedure SetSection(section: TTextureSection);
    procedure TabChange(Sender: TObject);
    procedure Reload;
    procedure EnlargeClick(Sender: TObject);
    procedure MarkTexture(index: integer);
    procedure ShowStatus;
    procedure ActivateTexture(index: integer);
    function FindModel(index: integer; out txd: string): integer;
    procedure BuildIndex;
    procedure IndexImg(img: integer);
    procedure IndexTxd(f: TStream; img: integer; const txd: string; start, size: int64);
    procedure SearchChange(Sender: TObject);
    procedure DelayTimer(Sender: TObject);
    procedure RunSearch;
    procedure LoadImage(index: integer; item: TTextureItem);
    procedure SelectTexture(index: integer);
    procedure CopyName(index: integer);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Open;
    procedure HidePanel; override;
    // Hay o no un objeto al que ponerle la textura. space: ancho de su cuadro.
    procedure TargetChanged(space: integer);
    function KeyPress_(key: word): boolean; override;
    // Para otras listas de texturas. source: su TXD.
    function IsSaved(const name, source: string): boolean;
    procedure Toggle(const name, source: string);   // la guarda, o la quita si ya estaba
    procedure Use(const name, source: string);      // la pone en "Recent"
  end;

var
  wnd_texfinder: Twnd_texfinder;

// wnd_texfinder; la primera vez lo crea, sin mostrarlo.
function TextureFinder: Twnd_texfinder;

implementation

uses
  gtadll, u_txdrecords, rwtxd, u_edit, u_gllabel, u_materials;

const
  MAX_RESULTS = 1000;
  MAX_RECENT  = 100;
  TXD_HEADER  = 28;          // hasta la primera textura
  CHUNK_HEADER = 12;
  RW_TEXTURE_NATIVE = $15;

function TextureFinder: Twnd_texfinder;
begin
  if wnd_texfinder = nil then
    wnd_texfinder := Twnd_texfinder.Create(GtaEditor);
  Result := wnd_texfinder;
end;

function CompareEntries(a, b: Pointer): integer;
begin
  Result := CompareStr(TTextureEntry(a).Key, TTextureEntry(b).Key);
  if Result = 0 then
    Result := CompareStr(TTextureEntry(a).Txd, TTextureEntry(b).Txd);
end;

function OpenImg(img: integer): TFileStream;
begin
  Result := TFileStream.Create(ChangeFileExt(city.imgfile[img], '.img'), fmOpenRead or fmShareDenyNone);
end;

constructor Twnd_texfinder.Create(AOwner: TComponent);
var
  top: TPanel;
  split: TDarkSplitter;
begin
  inherited Create(AOwner);
  FEntries := TList.Create;
  FResults := TList.Create;
  FSaved   := TStringList.Create;
  FRecent  := TStringList.Create;
  FSaved.CaseSensitive  := True;
  FRecent.CaseSensitive := True;
  LoadLists;

  Title := Tr('Texture Finder');
  FTabs := TDarkTabs.Make(Self, 28, TabChange);
  FTabs.Add(Tr('All textures'));
  FTabs.Add(Tr('Recent'), Tr('The last ones you used'));
  FTabs.Add(Tr('Saved'), Tr('Right-click a texture to save it, or to remove it'));
  AddButton(Tr('Enlarge'), EnlargeClick);

  top := TPanel.Create(Self);
  top.Parent := Self;
  top.SetBounds(0, 80, 200, 56);   // debajo de las pestanas
  top.Align  := alTop;
  top.BevelOuter  := bvNone;
  top.ParentColor := True;

  FSearch := TEdit.Create(Self);
  FSearch.Parent := top;
  StyleField(FSearch);
  FSearch.SetBounds(2, 9, top.ClientWidth - 4, 19);
  FSearch.Anchors  := [akLeft, akTop, akRight];
  FSearch.TextHint := Tr('Texture name, or part of it');
  FSearch.OnChange := SearchChange;

  FStatus := TLabel.Create(Self);
  FStatus.Parent := top;
  FStatus.Font.Color := OVERLAY_DIM;
  FStatus.SetBounds(2, 35, 300, 15);

  FUsedBy := TMemo.Create(Self);
  FUsedBy.Parent   := Self;
  FUsedBy.Align    := alBottom;
  FUsedBy.Height   := 150;
  FUsedBy.ReadOnly := True;
  FUsedBy.WordWrap := False;
  FUsedBy.ScrollBars := ssAutoBoth;
  StyleField(FUsedBy);

  split := TDarkSplitter.Create(Self);
  split.Parent := Self;
  split.Align  := alBottom;

  FGallery := TTextureGallery.Create(Self);
  FGallery.Parent   := Self;
  FGallery.Align    := alClient;
  FGallery.OnLoad   := LoadImage;
  FGallery.OnSelect := SelectTexture;
  FGallery.OnActivate := ActivateTexture;
  FGallery.OnMark     := MarkTexture;

  // Espera a que se deje de escribir antes de buscar.
  FDelay := TTimer.Create(Self);
  FDelay.Enabled  := False;
  FDelay.Interval := 250;
  FDelay.OnTimer  := DelayTimer;
end;

destructor Twnd_texfinder.Destroy;
var
  i: integer;
begin
  for i := 0 to FEntries.Count - 1 do
    TTextureEntry(FEntries[i]).Free;
  FEntries.Free;
  FResults.Free;
  FSaved.Free;
  FRecent.Free;
  inherited;
end;

procedure Twnd_texfinder.Open;
begin
  ShowOver(GtaEditor.GlPanel);
  FStatus.Caption := Tr('Reading the texture list...');
  Update;
  EnsureIndex;
  if FResults.Count = 0 then
    RunSearch
  else if FSection <> tsAll then
    Reload
  else
    MarkResults;   // se ha podido guardar alguna desde un objeto
  TargetChanged(0);   // si hay un objeto, su cuadro sale despues y avisa
  FSearch.SetFocus;
  FSearch.SelectAll;
end;

procedure Twnd_texfinder.HidePanel;
begin
  FGallery.CloseEnlarged;
  inherited;
  if wnd_materials <> nil then
    wnd_materials.HidePanel;
end;

procedure Twnd_texfinder.TargetChanged(space: integer);
begin
  FGallery.SetSide(space);
  ShowStatus;
end;

procedure Twnd_texfinder.EnsureIndex;
begin
  if FEntries.Count = 0 then
    BuildIndex;
end;

{ ---- Guardadas y recientes ---- }

procedure Twnd_texfinder.LoadLists;
var
  lines: TStringList;
  i: integer;
begin
  if FileExists(ChangeFileExt(Application.ExeName, '_textures')) = False then
    exit;
  lines := TStringList.Create;
  try
    lines.LoadFromFile(ChangeFileExt(Application.ExeName, '_textures'));
    for i := 0 to lines.Count - 1 do
      if Copy(lines[i], 1, 1) = 'S' then
        FSaved.Add(Copy(lines[i], 2, MaxInt))
      else if Copy(lines[i], 1, 1) = 'R' then
        FRecent.Add(Copy(lines[i], 2, MaxInt));
  finally
    lines.Free;
  end;
end;

procedure Twnd_texfinder.SaveLists;
var
  lines: TStringList;
  i: integer;
begin
  lines := TStringList.Create;
  try
    for i := 0 to FSaved.Count - 1 do
      lines.Add('S' + FSaved[i]);
    for i := 0 to FRecent.Count - 1 do
      lines.Add('R' + FRecent[i]);
    try
      lines.SaveToFile(ChangeFileExt(Application.ExeName, '_textures'));
    except
      on e: EStreamError do
        ShowToast(Tr('The saved textures could not be written to disk'));
    end;
  finally
    lines.Free;
  end;
end;

// La primera de FEntries cuya Key no es menor.
function Twnd_texfinder.LowerBound(const key: string): integer;
var
  last, middle: integer;
begin
  Result := 0;
  last   := FEntries.Count;
  while Result < last do
  begin
    middle := (Result + last) div 2;
    if CompareStr(TTextureEntry(FEntries[middle]).Key, key) < 0 then
      Result := middle + 1
    else
      last := middle;
  end;
end;

// nil si no esta en ningun IMG, como las de vehicle.txd.
function Twnd_texfinder.FindTexture(const name, source: string): TTextureEntry;
var
  i: integer;
  start, txd: string;
begin
  EnsureIndex;
  start := LowerCase(name) + #1;
  txd   := ChangeFileExt(ExtractFileName(source), '');
  for i := LowerBound(start) to FEntries.Count - 1 do
  begin
    Result := TTextureEntry(FEntries[i]);
    if Copy(Result.Key, 1, Length(start)) <> start then
      break;
    if SameText(Result.Txd, txd) then
      exit;
  end;
  Result := nil;
end;

function Twnd_texfinder.IsSaved(const name, source: string): boolean;
var
  i: integer;
  start: string;
  entry: TTextureEntry;
begin
  Result := False;
  start  := LowerCase(name) + #1;
  for i := 0 to FSaved.Count - 1 do
    if Copy(FSaved[i], 1, Length(start)) = start then
    begin
      // hay otra con ese nombre; solo entonces hace falta el indice
      entry := FindTexture(name, source);
      exit((entry <> nil) and (FSaved.IndexOf(entry.Key) <> -1));
    end;
end;

// Devuelve si queda guardada.
function Twnd_texfinder.ToggleSaved(entry: TTextureEntry): boolean;
var
  i: integer;
begin
  i      := FSaved.IndexOf(entry.Key);
  Result := i = -1;
  if Result then
  begin
    FSaved.Add(entry.Key);
    ShowToast(Tr('Saved: ') + entry.Name);
  end
  else
  begin
    FSaved.Delete(i);
    ShowToast(Tr('Removed from Saved: ') + entry.Name);
  end;
  SaveLists;
end;

procedure Twnd_texfinder.AddRecent(entry: TTextureEntry);
var
  i: integer;
begin
  i := FRecent.IndexOf(entry.Key);
  if (i <> -1) and (i = FRecent.Count - 1) then
    exit;
  if i <> -1 then
    FRecent.Delete(i);
  FRecent.Add(entry.Key);
  while FRecent.Count > MAX_RECENT do
    FRecent.Delete(0);
  SaveLists;
end;

procedure Twnd_texfinder.Toggle(const name, source: string);
var
  entry: TTextureEntry;
begin
  entry := FindTexture(name, source);
  if entry = nil then
    ShowToast(Tr('That texture is not in the IMG files: it cannot be saved'))
  else
    ToggleSaved(entry);
end;

procedure Twnd_texfinder.Use(const name, source: string);
var
  entry: TTextureEntry;
begin
  entry := FindTexture(name, source);
  if entry = nil then
    ShowToast(Tr('That texture is not in the IMG files: it cannot be used'))
  else
  begin
    AddRecent(entry);
    ShowToast(Tr('Added to Recent: ') + entry.Name);
  end;
end;

// "Saved" o "Recent", de la ultima a la primera.
procedure Twnd_texfinder.ListKept(const query: string);
var
  list: TStringList;
  i, k: integer;
  entry: TTextureEntry;
begin
  list := FSaved;
  if FSection = tsRecent then
    list := FRecent;
  for i := list.Count - 1 downto 0 do
  begin
    k := LowerBound(list[i]);
    if k >= FEntries.Count then
      continue;
    entry := TTextureEntry(FEntries[k]);
    // la que ya no esta en el juego sigue en la lista, por si vuelve
    if (entry.Key <> list[i]) or ((query <> '') and (Pos(query, LowerCase(entry.Name)) = 0)) then
      continue;
    FResults.Add(entry);
    FGallery.AddPending(entry.Name, entry.Txd + '.txd', entry.Width, entry.Height, '', entry.Key);
  end;
  FFound := FResults.Count;
  if query <> '' then
    FGallery.EndLoad(Tr('No texture here matches that name.'))
  else if FSection = tsSaved then
    FGallery.EndLoad(Tr('Right-click a texture to save it here.'))
  else
    FGallery.EndLoad(Tr('The textures you use will appear here.'));
end;

procedure Twnd_texfinder.MarkResults;
var
  i: integer;
begin
  for i := 0 to FResults.Count - 1 do
    FGallery.Item(i).Marked := FSaved.IndexOf(TTextureEntry(FResults[i]).Key) <> -1;
  FGallery.Redraw;
end;

// Pasa a una seccion, que sale como se dejo.
procedure Twnd_texfinder.SetSection(section: TTextureSection);
begin
  if FSection = section then
    exit;
  FKept[FSection].query := FSearch.Text;
  FKept[FSection].place := FGallery.Scrolled;
  if Visible then
    FGallery.SlideIn(Sign(Ord(section) - Ord(FSection)));
  FSection     := section;
  FTabs.Index  := Ord(section);
  FSearch.Text := FKept[section].query;
  RunSearch;
  FGallery.ScrollTo(FKept[section].place);
  if Visible then
    FSearch.SetFocus;
end;

procedure Twnd_texfinder.TabChange(Sender: TObject);
begin
  SetSection(TTextureSection(FTabs.Index));
end;

// La misma lista, puesta al dia, sin moverse de donde estaba.
procedure Twnd_texfinder.Reload;
var
  place: integer;
begin
  place := FGallery.Scrolled;
  RunSearch;
  FGallery.ScrollTo(place);
end;

procedure Twnd_texfinder.EnlargeClick(Sender: TObject);
begin
  if FGallery.Selected = -1 then
    ShowToast(Tr('Click a texture first'))
  else
    FGallery.EnlargeSelected;
end;

procedure Twnd_texfinder.MarkTexture(index: integer);
begin
  FGallery.Mark(index, ToggleSaved(TTextureEntry(FResults[index])));
  if FSection <> tsSaved then
  begin
    SelectTexture(index);
    exit;
  end;
  Reload;
end;

{ ---- Indice ---- }

procedure Twnd_texfinder.BuildIndex;
var
  i: integer;
begin
  Screen.Cursor := crHourGlass;
  try
    for i := low(city.imgfile) to high(city.imgfile) do
      if city.imgfile[i] <> '' then
        try
          IndexImg(i);
        except
          on e: EStreamError do
            GtaEditor.logger.Lines.Add('Texture finder: ' + city.imgfile[i] + ': ' + e.Message);
        end;
    FEntries.Sort(CompareEntries);
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure Twnd_texfinder.IndexImg(img: integer);
var
  f: TFileStream;
  magic: array[0..3] of char;
  count, i: integer;
  dir: array of Tdirentry;
  filename: string;
begin
  f := OpenImg(img);
  try
    f.ReadBuffer(magic, 4);
    if magic <> 'VER2' then
      exit;
    f.ReadBuffer(count, 4);
    if (count <= 0) or (count > (f.Size - 8) div sizeof(Tdirentry)) then
      exit;
    SetLength(dir, count);
    f.ReadBuffer(dir[0], count * sizeof(Tdirentry));

    for i := 0 to count - 1 do
    begin
      filename := lowercase(dir[i].Name);
      if ExtractFileExt(filename) = '.txd' then
        IndexTxd(f, img, ChangeFileExt(filename, ''), int64(dir[i].startblock) * 2048,
          int64(dir[i].sizeblocks and $FFFF) * 2048);
    end;
  finally
    f.Free;
  end;
end;

procedure Twnd_texfinder.IndexTxd(f: TStream; img: integer; const txd: string; start, size: int64);
var
  head: array[0..TXD_HEADER - 1] of byte;
  // Cabecera mas el principio de la imagen, que distingue texturas distintas
  // que comparten nombre y tamano.
  buf: array[0..1023] of byte;
  tex: ^TTXD_image_header;
  chunk: array[0..1] of longword;
  i, count, got: integer;
  pos, limit: int64;
  entry: TTextureEntry;
begin
  limit := Min(start + size, f.Size);
  if start + TXD_HEADER > limit then
    exit;
  f.Position := start;
  f.ReadBuffer(head, TXD_HEADER);
  count := PWord(@head[24])^;
  // La informacion del TXD puede medir mas de lo habitual.
  pos := start + 24 + PLongword(@head[16])^;

  // TTXD_image_header empieza 12 bytes antes del bloque de la textura.
  tex := Pointer(@buf[0]);
  for i := 1 to count do
  begin
    if pos + sizeof(TTXD_image_header) > limit then
      exit;
    f.Position := pos;
    FillChar(buf, sizeof(buf), 0);
    got := f.Read(buf[CHUNK_HEADER], Min(sizeof(buf) - CHUNK_HEADER, limit - pos));
    Move(buf[CHUNK_HEADER], chunk, sizeof(chunk));
    if (chunk[0] <> RW_TEXTURE_NATIVE) or (pos + CHUNK_HEADER + chunk[1] > limit) then
      exit;

    entry := TTextureEntry.Create;
    FEntries.Add(entry);
    entry.Name   := PChar(@tex.Name[0]);
    entry.Txd    := txd;
    entry.Img    := img;
    entry.Offset := pos;
    entry.Size   := CHUNK_HEADER + chunk[1];
    entry.Width  := tex.Width;
    entry.Height := tex.Height;
    got := Min(got, entry.Size) + CHUNK_HEADER - sizeof(TTXD_image_header);
    entry.Key := Format('%s'#1'%d,%d,%d,%x', [lowercase(entry.Name), entry.Width, entry.Height, entry.Size,
      crc32(0, @buf[sizeof(TTXD_image_header)], Max(0, got))]);

    pos := pos + entry.Size;
  end;
end;

procedure Twnd_texfinder.SearchChange(Sender: TObject);
begin
  FDelay.Enabled := False;
  FDelay.Enabled := True;
end;

procedure Twnd_texfinder.DelayTimer(Sender: TObject);
begin
  RunSearch;
end;

procedure Twnd_texfinder.RunSearch;
var
  query, name, lastkey: string;
  pass, found, i, p: integer;
  entry: TTextureEntry;
begin
  FDelay.Enabled := False;
  query := lowercase(Trim(FSearch.Text));
  FGallery.Clear;
  FResults.Clear;
  FUsedBy.Clear;
  found := 0;

  if FSection <> tsAll then
  begin
    ListKept(query);
    MarkResults;
    ShowStatus;
    exit;
  end;

  if query <> '' then
    // Primero las que empiezan por el texto y luego las que lo contienen.
    for pass := 1 to 2 do
    begin
      lastkey := '';
      for i := 0 to FEntries.Count - 1 do
      begin
        entry := TTextureEntry(FEntries[i]);
        if entry.Key = lastkey then
          continue;
        lastkey := entry.Key;
        name := lowercase(entry.Name);
        p := Pos(query, name);
        if ((pass = 1) and (p = 1)) or ((pass = 2) and (p > 1)) then
        begin
          Inc(found);
          if found <= MAX_RESULTS then
          begin
            FResults.Add(entry);
            FGallery.AddPending(entry.Name, entry.Txd + '.txd', entry.Width, entry.Height, '', entry.Key);
          end;
        end;
      end;
    end;

  if query = '' then
    FGallery.EndLoad(Tr('Type a name to search.'))
  else
    FGallery.EndLoad(Tr('No texture matches that name.'));
  FFound := found;
  MarkResults;
  ShowStatus;
end;

procedure Twnd_texfinder.ShowStatus;
var
  what: string;
begin
  what := Tr('copies the name');
  if (wnd_materials <> nil) and wnd_materials.Visible then
    what := Tr('puts it on the object');
  if FSection = tsSaved then
    FStatus.Caption := Format(Tr('%d saved. Double-click %s, right-click removes it.'), [FFound, what])
  else if FSection = tsRecent then
    FStatus.Caption := Format(Tr('%d recent. Double-click %s, right-click saves.'), [FFound, what])
  else if Trim(FSearch.Text) = '' then
    FStatus.Caption := Format(Tr('%d textures in the game files.'), [FEntries.Count])
  else if FFound > MAX_RESULTS then
    FStatus.Caption := Format(Tr('First %d of %d. Double-click %s, right-click saves.'), [MAX_RESULTS, FFound, what])
  else
    FStatus.Caption := Format(Tr('%d found. Double-click %s, right-click saves.'), [FFound, what]);
end;

// Monta un TXD con esa unica textura y lo pasa por el cargador del editor.
procedure Twnd_texfinder.LoadImage(index: integer; item: TTextureItem);
var
  entry: TTextureEntry;
  f: TFileStream;
  ms: TMemoryStream;
  loader: Ttxdloader;
  head: array[0..TXD_HEADER - 1] of byte;
begin
  entry := TTextureEntry(FResults[index]);
  FillChar(head, sizeof(head), 0);
  head[24] := 1; // numero de texturas

  ms     := TMemoryStream.Create;
  loader := Ttxdloader.Create;
  try
    f := OpenImg(entry.Img);
    try
      ms.WriteBuffer(head, sizeof(head));
      f.Position := entry.Offset;
      ms.CopyFrom(f, entry.Size);
    finally
      f.Free;
    end;
    loader.loadfromstream(ms, entry.Txd + '.txd');
    if length(loader.textures) > 0 then
      item.ReadFromGL(loader.textures[0].gltex);
    loader.unload;
  finally
    loader.Free;
    ms.Free;
  end;
end;

// Lista los TXD que contienen la textura y los modelos que usan cada uno.
procedure Twnd_texfinder.SelectTexture(index: integer);
var
  entry, copy: TTextureEntry;
  i, iide, ii: integer;
  models: boolean;
  lines: TStringList;
begin
  entry := TTextureEntry(FResults[index]);
  lines := TStringList.Create;
  try
    lines.Add(Format(Tr('%s (%d x %d) is in:'), [entry.Name, entry.Width, entry.Height]));
    for i := FEntries.IndexOf(entry) to FEntries.Count - 1 do
    begin
      copy := TTextureEntry(FEntries[i]);
      if copy.Key <> entry.Key then
        break;
      lines.Add('');
      lines.Add(Format('%s.txd (%s)', [copy.Txd, ExtractFileName(city.imgfile[copy.Img])]));
      models := False;
      for iide := 0 to high(city.IDE) do
        for ii := 0 to high(city.IDE[iide].Objects) do
          with city.IDE[iide].Objects[ii] do
            if CompareText(TextureName, copy.Txd) = 0 then
            begin
              lines.Add(Format('    %d  %s', [ID, ModelName]));
              models := True;
            end;
      if not models then
        lines.Add(Tr('    (no model uses this TXD)'));
    end;
    FUsedBy.Lines.Assign(lines);
    FUsedBy.SelStart := 0;
  finally
    lines.Free;
  end;
end;

// Un modelo que use la textura, y con que TXD. Mejor un objeto que un vehiculo,
// un arma o una persona. -1 si no la usa ninguno.
function Twnd_texfinder.FindModel(index: integer; out txd: string): integer;
var
  entry, copy: TTextureEntry;
  i, iide, ii: integer;
begin
  Result := -1;
  entry  := TTextureEntry(FResults[index]);
  for i := FEntries.IndexOf(entry) to FEntries.Count - 1 do
  begin
    copy := TTextureEntry(FEntries[i]);
    if copy.Key <> entry.Key then
      break;
    for iide := 0 to high(city.IDE) do
      for ii := 0 to high(city.IDE[iide].Objects) do
        with city.IDE[iide].Objects[ii] do
          if (CompareText(TextureName, copy.Txd) = 0) and ((Result = -1) or ((Result <= 611) and (ID > 611))) then
          begin
            Result := ID;
            txd    := copy.Txd;
            if Result > 611 then
              exit;
          end;
  end;
end;

procedure Twnd_texfinder.ActivateTexture(index: integer);
var
  txd: string;
  model: integer;
begin
  if (wnd_materials = nil) or (wnd_materials.Visible = False) then
  begin
    CopyName(index);
    AddRecent(TTextureEntry(FResults[index]));
    exit;
  end;
  model := FindModel(index, txd);
  if model = -1 then
    ShowToast(Tr('No model uses that texture: SA-MP could not load it'))
  else if wnd_materials.Apply(model, txd, TTextureEntry(FResults[index]).Name) then
    AddRecent(TTextureEntry(FResults[index]));
end;

procedure Twnd_texfinder.CopyName(index: integer);
begin
  Clipboard.AsText := TTextureEntry(FResults[index]).Name;
  FStatus.Caption  := Tr('Copied: ') + TTextureEntry(FResults[index]).Name;
end;

function Twnd_texfinder.KeyPress_(key: word): boolean;
begin
  Result := key = 13;
  if Result then
    RunSearch;
end;

end.
