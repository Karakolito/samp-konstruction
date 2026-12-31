{ Prefabs: objetos hechos con varios, que se guardan con un nombre y se colocan como uno.

  Los guardados estan en Prefabs, uno por archivo en la carpeta Prefabs del juego; para
  compartir uno basta con copiar su archivo.
    CreatePrefab      guarda lo seleccionado y lo convierte en el primero colocado
    PlacePrefab       pone otro en el mapa
    RenamePrefab, DeletePrefab

  Cada uno de los colocados tiene un numero, que llevan todas sus piezas (TINST.prefab; 0,
  ninguno) y va con ellas al deshacer. Lo que hace que sea un solo objeto:
    CompleteSelection   elegida una pieza, quedan elegidas todas
    PrefabSelected      si lo elegido es justo un prefab, cual
    GetPose, SetPose    su sitio (el centro) y su giro, y ponerlo entero en otros
    CarryPrefab         lleva las demas piezas tras una que ya se ha movido

  SelectPiece elige una sola pieza (Ctrl+Shift+clic). Mientras es lo unico elegido se trata como
  un objeto suelto, aunque sigue siendo del prefab: por eso, para un objeto de la seleccion, hay
  que preguntar a PrefabOf y no mirar TINST.prefab.

  En el codigo cada pieza lo dice en su comentario: [prefab: Casa #3]. Las del mismo numero
  son el mismo. Un cambio en los guardados no toca a los que ya hay en el mapa. }
unit u_prefabs;

{$mode delphi}

interface

uses
  Classes, SysUtils, u_Objects;

type
  TPrefab = class
    name: string;                // UTF-8; es tambien el nombre del archivo
    pieces: array of TINST;      // su sitio es respecto al centro; no estan en el mapa
    destructor Destroy; override;
    procedure Add(inst: TINST);
  end;

  TAngles = array[0..2] of single;
  TPose = record
    pos: array[0..2] of double;
    rot: TAngles;                // grados, como TINST.rux...
  end;

const
  PREFAB_NAME_LENGTH = 30;

var
  Prefabs: array of TPrefab;         // por nombre
  PrefabsVersion: integer = 0;       // cambia con ellos: los TPrefab de antes ya no valen

procedure LoadPrefabs;               // lee la carpeta, si ha cambiado
function FindPrefab(const name: string): TPrefab;   // nil si no esta guardado
function CleanPrefabName(const name: string): string;
// error: que ha fallado, si devuelve False.
function CreatePrefab(const name: string; out error: string): boolean;
function RenamePrefab(prefab: TPrefab; const name: string; out error: string): boolean;
function DeletePrefab(prefab: TPrefab): boolean;
procedure PlacePrefab(prefab: TPrefab; const place: array of single);

procedure ClearPlaced;
function AddPlaced(const name: string): integer;    // un numero para uno que se va a colocar
function PlacedName(which: integer): string;        // '' si no hay ninguno con ese numero
function CountPlaced(const title: string): integer;  // cuantos hay en el mapa

// list: lineas 'ipl objeto'. Pone las piezas que falten, en el orden del mapa.
procedure CompleteSelection(list: TStrings);
function PrefabSelected: integer;    // 0: nada, otra cosa o varias
function PrefabPicked: boolean;      // si hay alguno entre lo elegido
procedure TogglePrefab(which: integer);             // lo suma a la seleccion, o lo quita
procedure SelectPiece(ipl, item: integer);
function PieceSelected: boolean;                    // si lo elegido es una pieza sola
function PrefabOf(ipl, item: integer): integer;     // 0: ninguno, o es esa pieza
procedure SelectPrefabs(const name: string);        // suma todos los de ese nombre
procedure Unpack(which: integer);                   // vuelven a ser objetos sueltos
// Una textura es de una pieza y no del prefab: con uno elegido, solo para la activa.
function OtherPiece(ipl, item: integer): boolean;

function PoseOf(inst: TINST): TPose;
function GetPose(which: integer): TPose;
procedure SetPose(which: integer; const pose: TPose);
procedure CarryPrefab(inst: TINST; const before: TPose);

function PrefabTag(inst: TINST): string;
procedure TakePrefabTag(var text: string; inst: TINST);   // lo quita del comentario y lo aplica
procedure BeginPrefabImport;         // antes de leer objetos

implementation

uses
  Math, LazUTF8, LazFileUtils, textparser, u_edit, u_materials, u_gllabel, u_gizmo, u_snap, u_rawpos, u_groups, u_workaxes;

const
  EXTENSION = '.prefab';
  HEAD      = '// SA:MP Konstruction prefab';
  TAG_START = '[prefab: ';
  ALIKE     = 0.01;     // lo que pueden diferir los ejes de dos giros iguales

var
  placed: array of string;    // el nombre del numero n esta en n - 1
  imported: TStringList;      // 'nombre #n' en lo que se lee -> numero
  piece: string = '';         // la de SelectPiece, 'ipl objeto'
  seenfolder: string = '-';   // lo que habia en la carpeta al leerla

{ ---- Los guardados ---- }

destructor TPrefab.Destroy;
var
  i: integer;
begin
  for i := 0 to High(pieces) do
    pieces[i].Free;
  inherited;
end;

procedure TPrefab.Add(inst: TINST);
begin
  SetLength(pieces, Length(pieces) + 1);
  pieces[High(pieces)] := inst;
end;

function Folder: string;
begin
  Result := ExtractFilePath(GtaEditor.mapsfolder) + 'Prefabs\';
end;

function FileOf(const name: string): string;
begin
  Result := Folder + name + EXTENSION;
end;

function ReadPrefab(const filename: string): TPrefab;
var
  list: TStringList;
  i: integer;
  inst: TINST;
begin
  Result := TPrefab.Create;
  Result.name := ChangeFileExt(ExtractFileName(filename), '');
  list := TStringList.Create;
  try
    try
      list.LoadFromFile(filename);
      for i := 0 to list.Count - 1 do
      begin
        if Pos('object ', list[i]) <> 1 then
          continue;
        textparser.setworkspace(list[i]);
        if (textparser.foo.Count < 13) or (InRange(textparser.intindex(1), 0, High(mainidelist)) = False) then
          continue;
        inst := TINST.Create;
        Result.Add(inst);
        inst.id := textparser.intindex(1);
        inst.LoadedModelIndex := -1;
        inst.Location[0]   := textparser.fltindex(2);
        inst.Location[1]   := textparser.fltindex(3);
        inst.Location[2]   := textparser.fltindex(4);
        inst.carcolor1     := textparser.intindex(8);
        inst.carcolor2     := textparser.intindex(9);
        inst.draw_distance := textparser.fltindex(10);
        inst.newmaterials  := TextToMaterials(textparser.indexed(11));
        TextToExtras(textparser.indexed(12), inst);
        inst.groupids := nil;
        inst.prefab := 0;
        inst.SetGTARotation(textparser.fltindex(5), textparser.fltindex(6), textparser.fltindex(7));
      end;
    except
      on Exception do   // no se puede leer, o alguien lo ha cambiado a mano
        FreeAndNil(Result);
    end;
  finally
    list.Free;
  end;
  if (Result <> nil) and (Length(Result.pieces) = 0) then
    FreeAndNil(Result);
end;

function ByName(list: TStringList; a, b: integer): integer;
begin
  Result := UTF8CompareText(list[a], list[b]);
end;

procedure LoadPrefabs;
var
  names: TStringList;
  found: TSearchRec;
  seen: string;
  prefab: TPrefab;
  i: integer;
begin
  seen  := Folder;
  names := TStringList.Create;
  try
    if FindFirstUTF8(Folder + '*' + EXTENSION, faAnyFile, found) = 0 then
      repeat
        if found.Attr and faDirectory = 0 then
        begin
          names.Add(found.Name);
          seen := seen + Format('|%s %d %d', [found.Name, found.Time, found.Size]);
        end;
      until FindNextUTF8(found) <> 0;
    FindCloseUTF8(found);
    if seen = seenfolder then
      exit;
    seenfolder := seen;

    Inc(PrefabsVersion);
    for i := 0 to High(Prefabs) do
      Prefabs[i].Free;
    Prefabs := nil;
    names.CustomSort(ByName);
    for i := 0 to names.Count - 1 do
    begin
      prefab := ReadPrefab(Folder + names[i]);
      if prefab = nil then
        continue;
      SetLength(Prefabs, Length(Prefabs) + 1);
      Prefabs[High(Prefabs)] := prefab;
    end;
  finally
    names.Free;
  end;
end;

function FindPrefab(const name: string): TPrefab;
var
  i: integer;
begin
  if seenfolder = '-' then
    LoadPrefabs;
  Result := nil;
  for i := 0 to High(Prefabs) do
    if UTF8CompareText(Prefabs[i].name, name) = 0 then
      exit(Prefabs[i]);
end;

// Solo lo que admiten a la vez un nombre de archivo y el comentario del codigo.
function CleanPrefabName(const name: string): string;
var
  i: integer;
begin
  Result := UTF8Copy(CleanNote(name), 1, PREFAB_NAME_LENGTH);
  for i := 1 to Length(Result) do
    if Result[i] in ['\', '/', ':', '*', '?', '"', '<', '>', '|', '[', ']'] then
      Result[i] := '-';
  while (Result <> '') and (Result[Length(Result)] in ['.', ' ']) do
    SetLength(Result, Length(Result) - 1);
end;

// 'ipl objeto'. nil si no es un objeto creado; tambien vale uno recien borrado.
function ReadPiece(const line: string; out ipl, item: integer): TINST;
var
  gap: integer;
begin
  Result := nil;
  gap  := Pos(' ', line);
  ipl  := StrToIntDef(Copy(line, 1, gap - 1), -1);
  item := StrToIntDef(Copy(line, gap + 1, 20), -1);
  if (city = nil) or (ipl < 1) or (ipl > High(city.IPL)) or (item < 0) or (item > High(city.IPL[ipl].InstObjects)) then
    exit;
  Result := city.IPL[ipl].InstObjects[item];
  if Result.added = False then
    Result := nil;
end;

function PieceOf(const line: string): integer;
var
  ipl, item: integer;
  inst: TINST;
begin
  Result := 0;
  inst := ReadPiece(line, ipl, item);
  if (inst <> nil) and (inst.prefab <= Length(placed)) and (line <> piece) then
    Result := inst.prefab;
end;

function CreatePrefab(const name: string; out error: string): boolean;
var
  list: TStringList;
  chosen: array of TMapItem;
  i, k, L, which: integer;
  center: array[0..2] of double;
  around: TGroupIds;
begin
  Result := False;
  error  := '';
  // en el orden del mapa, que es el que tendran al colocarlo: ver GetPose
  L := High(city.IPL);
  chosen := nil;
  FillChar(center, SizeOf(center), 0);
  for i := 0 to High(city.IPL[L].InstObjects) do
    with city.IPL[L].InstObjects[i] do
      if added and (deleted = False) and (GtaEditor.lb_selection.Items.IndexOf(Format('%d %d', [L, i])) <> -1) then
      begin
        SetLength(chosen, Length(chosen) + 1);
        chosen[High(chosen)].ipl  := L;
        chosen[High(chosen)].item := i;
        for k := 0 to 2 do
          center[k] := center[k] + Location[k];
      end;
  if chosen = nil then
  begin
    error := 'Select a group first';
    exit;
  end;
  for k := 0 to 2 do
    center[k] := center[k] / Length(chosen);

  list := TStringList.Create;
  try
    list.Add(HEAD);
    for i := 0 to High(chosen) do
      with city.IPL[L].InstObjects[chosen[i].item] do
        list.Add(Format('object %d,%0.5f,%0.5f,%0.5f,%0.5f,%0.5f,%0.5f,%d,%d,%0.4f,%s,%s', [id, Location[0] - center[0],
          Location[1] - center[1], Location[2] - center[2], rux, ruy, ruz, carcolor1, carcolor2, draw_distance,
          MaterialsToText(newmaterials), ExtrasToText(city.IPL[L].InstObjects[chosen[i].item])]));
    try
      ForceDirectories(Folder);
      list.SaveToFile(FileOf(name) + '.tmp');   // si falla a medias, no estropea el que hubiera
      if FileExistsUTF8(FileOf(name)) then
        DeleteFileUTF8(FileOf(name));
      if RenameFileUTF8(FileOf(name) + '.tmp', FileOf(name)) = False then
        error := 'The file could not be written';
    except
      on E: Exception do
        error := E.Message;
    end;
  finally
    list.Free;
  end;
  if error <> '' then
    exit;
  seenfolder := '';   // el nuevo puede tener la misma hora y tamano
  LoadPrefabs;

  which := AddPlaced(name);
  CountGroups(GtaEditor.lb_selection.Items);
  around := GroupsAround;   // va entero en los grupos: en los que son solo una parte de el, no sigue
  GtaEditor.makeundogroup;
  for i := 0 to High(chosen) do
  begin
    GtaEditor.makeundo(L, chosen[i].item, 1, 'edited');
    city.IPL[L].InstObjects[chosen[i].item].groupids := around;
    city.IPL[L].InstObjects[chosen[i].item].prefab := which;
  end;
  GtaEditor.makeundogroup;
  GtaEditor.mapedited;
  Result := True;
end;

function RenamePrefab(prefab: TPrefab; const name: string; out error: string): boolean;
var
  i: integer;
  other: TPrefab;
  old: string;
begin
  Result := False;
  error  := '';
  other  := FindPrefab(name);
  if name = '' then
    error := 'It needs a name'
  else if (other <> nil) and (other <> prefab) then
    error := 'Another prefab has that name'
  else if (name <> prefab.name) and (RenameFileUTF8(FileOf(prefab.name), FileOf(name)) = False) then
    error := 'The file could not be renamed';
  if error <> '' then
    exit;
  old := prefab.name;
  LoadPrefabs;
  for i := 0 to High(placed) do   // los de este mapa siguen siendo suyos
    if UTF8CompareText(placed[i], old) = 0 then
      placed[i] := name;
  if CountPlaced(name) > 0 then
    GtaEditor.mapedited;
  Result := True;
end;

function DeletePrefab(prefab: TPrefab): boolean;
begin
  Result := DeleteFileUTF8(FileOf(prefab.name));
  LoadPrefabs;
end;

function Turned(const before, after: TAxes; const v: TVec): TVec; forward;

procedure PlacePrefab(prefab: TPrefab; const place: array of single);
var
  objects: TCopiedObjects;
  i, k: integer;
  straight, axes: TAxes;
  offset: TVec;
  angles: TAngles;
  turned_: TINST;     // solo para pasar los angulos a lo que guarda un objeto
begin
  SetLength(objects, Length(prefab.pieces));
  straight := AxesOf(0, 0, 0);
  for i := 0 to High(objects) do
  begin
    objects[i] := CopiedFrom(prefab.pieces[i]);
    objects[i].prefab     := 1;
    objects[i].prefabname := prefab.name;
    if WorkAxes.Active then      // todo el, girado como los ejes propios
    begin
      for k := 0 to 2 do
        offset[k] := objects[i].Location[k];
      offset := Turned(straight, WorkAxes.Axes, offset);
      for k := 0 to 2 do
        objects[i].Location[k] := offset[k];
      axes := AxesOf(objects[i].rux, objects[i].ruy, objects[i].ruz);
      for k := 0 to 2 do
        axes[k] := Turned(straight, WorkAxes.Axes, axes[k]);
      angles := PoseOf(prefab.pieces[i]).rot;
      AnglesOf(axes, angles[0], angles[1], angles[2]);
      turned_ := TINST.Create;
      try
        turned_.id     := objects[i].id;
        turned_.rawcar := objects[i].rawcar;
        turned_.SetGTARotation(angles[0], angles[1], angles[2]);
        objects[i].rux := turned_.rux;
        objects[i].ruy := turned_.ruy;
        objects[i].ruz := turned_.ruz;
        objects[i].rx  := turned_.rx;
        objects[i].ry  := turned_.ry;
        objects[i].rz  := turned_.rz;
        objects[i].rw  := turned_.rw;
      finally
        turned_.Free;
      end;
    end;
    for k := 0 to 2 do
      objects[i].Location[k] := objects[i].Location[k] + place[k];
  end;
  GtaEditor.pasteobjects(objects, True);
end;

{ ---- Los colocados ---- }

procedure ClearPlaced;
begin
  placed := nil;
  piece  := '';
  imported.Clear;
end;

function AddPlaced(const name: string): integer;
begin
  SetLength(placed, Length(placed) + 1);
  Result := Length(placed);
  placed[Result - 1] := name;
end;

function PlacedName(which: integer): string;
begin
  Result := '';
  if (which > 0) and (which <= Length(placed)) then
    Result := placed[which - 1];
end;

function CountPlaced(const title: string): integer;
var
  i: integer;
  counted: array of boolean;
begin
  Result := 0;
  if (city = nil) or (Length(city.IPL) = 0) then
    exit;
  SetLength(counted, Length(placed));
  for i := 0 to High(city.IPL[High(city.IPL)].InstObjects) do
    with city.IPL[High(city.IPL)].InstObjects[i] do
      if added and (deleted = False) and (prefab > 0) and (prefab <= Length(placed)) and (counted[prefab - 1] = False) then
      begin
        counted[prefab - 1] := True;
        if UTF8CompareText(placed[prefab - 1], title) = 0 then
          Inc(Result);
      end;
end;

procedure AddPieces(list: TStrings; which: integer);
var
  i, L: integer;
begin
  L := High(city.IPL);
  for i := 0 to High(city.IPL[L].InstObjects) do
    with city.IPL[L].InstObjects[i] do
      if (prefab = which) and added and (deleted = False) then
        list.Add(Format('%d %d', [L, i]));
end;

// Se llama en cada imagen: casi siempre no hay ninguno, o ya estan enteros.
procedure CompleteSelection(list: TStrings);
var
  i, ipl, item, have, all: integer;
  last: array of integer;       // la ultima pieza vista de cada uno; -1, no esta en la lista
  inst: TINST;
  sorted: boolean;
  full: TStringList;
begin
  if (piece <> '') and (list.Count = 1) and (list[0] = piece) then
    exit;
  piece := '';   // se ha elegido otra cosa
  if (Length(placed) = 0) or (city = nil) or (Length(city.IPL) = 0) then
    exit;
  SetLength(last, Length(placed));
  for i := 0 to High(last) do
    last[i] := -1;
  have   := 0;
  sorted := True;
  for i := 0 to list.Count - 1 do
  begin
    inst := ReadPiece(list[i], ipl, item);
    if (inst = nil) or inst.deleted or (inst.prefab = 0) or (inst.prefab > Length(placed)) then
      continue;
    Inc(have);
    sorted := sorted and (item > last[inst.prefab - 1]);
    last[inst.prefab - 1] := item;
  end;
  if have = 0 then
    exit;
  all := 0;
  for i := 0 to High(city.IPL[High(city.IPL)].InstObjects) do
    with city.IPL[High(city.IPL)].InstObjects[i] do
      if (prefab > 0) and (prefab <= Length(placed)) and added and (deleted = False) and (last[prefab - 1] <> -1) then
        Inc(all);
  if sorted and (have = all) then
    exit;

  full := TStringList.Create;
  try
    for i := 0 to list.Count - 1 do
    begin
      inst := ReadPiece(list[i], ipl, item);
      if (inst = nil) or inst.deleted or (inst.prefab = 0) or (inst.prefab > Length(placed)) then
        full.Add(list[i])
      else if last[inst.prefab - 1] <> -1 then
      begin
        AddPieces(full, inst.prefab);
        last[inst.prefab - 1] := -1;
      end;
    end;
    list.Assign(full);
  finally
    full.Free;
  end;
end;

function PrefabSelected: integer;
var
  i: integer;
begin
  Result := 0;
  with GtaEditor.lb_selection do
    for i := 0 to Items.Count - 1 do
    begin
      if i = 0 then
        Result := PieceOf(Items[0])
      else if PieceOf(Items[i]) <> Result then
        Result := 0;
      if Result = 0 then
        exit;
    end;
end;

function PrefabPicked: boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to GtaEditor.lb_selection.Items.Count - 1 do
    if PieceOf(GtaEditor.lb_selection.Items[i]) > 0 then
      exit(True);
end;

procedure SetSelection(list: TStrings);
var
  ipl, item: integer;
begin
  GtaEditor.lb_selection.Items.Assign(list);
  selipl  := 0;
  selitem := 0;
  if list.Count = 0 then
    exit;
  ReadPiece(list[list.Count - 1], ipl, item);
  selipl  := ipl;
  selitem := item;
  GtaEditor.refreshselectedobjectineditors;
end;

procedure TogglePrefab(which: integer);
var
  list: TStringList;
  i, ipl, item: integer;
  had: boolean;
  alone: string;
begin
  had   := False;
  alone := piece;
  piece := '';
  list := TStringList.Create;
  try
    with GtaEditor.lb_selection do
      for i := 0 to Items.Count - 1 do
        if PieceOf(Items[i]) = which then
          had := had or (Items[i] <> alone)   // si solo estaba esa pieza, ahora entero
        else if ReadPiece(Items[i], ipl, item) <> nil then   // nunca se mezclan con los del mapa del juego
          list.Add(Items[i]);
    if had = False then
      AddPieces(list, which);
    SetSelection(list);
  finally
    list.Free;
  end;
end;

procedure SelectPiece(ipl, item: integer);
var
  list: TStringList;
begin
  list := TStringList.Create;
  try
    list.Add(Format('%d %d', [ipl, item]));
    piece := list[0];
    SetSelection(list);
  finally
    list.Free;
  end;
  ShowToast('One piece of ' + PlacedName(city.IPL[ipl].InstObjects[item].prefab));
end;

function PieceSelected: boolean;
begin
  with GtaEditor.lb_selection do
    Result := (piece <> '') and (Items.Count = 1) and (Items[0] = piece);
end;

function PrefabOf(ipl, item: integer): integer;
begin
  Result := city.IPL[ipl].InstObjects[item].prefab;
  if PieceSelected and (piece = Format('%d %d', [ipl, item])) then
    Result := 0;
end;

procedure SelectPrefabs(const name: string);
var
  list: TStringList;
  i, ipl, item: integer;
  inst: TINST;
begin
  piece := '';
  list := TStringList.Create;
  try
    // lo que ya estaba elegido se queda; los de ese nombre se anaden enteros abajo
    with GtaEditor.lb_selection do
      for i := 0 to Items.Count - 1 do
      begin
        inst := ReadPiece(Items[i], ipl, item);   // nil si es del mapa del juego: no se mezclan
        if (inst <> nil) and (UTF8CompareText(PlacedName(inst.prefab), name) <> 0) then
          list.Add(Items[i]);
      end;
    for i := 0 to High(placed) do
      if UTF8CompareText(placed[i], name) = 0 then
        AddPieces(list, i + 1);
    SetSelection(list);
  finally
    list.Free;
  end;
end;

procedure Unpack(which: integer);
var
  i, L: integer;
begin
  L := High(city.IPL);
  GtaEditor.makeundogroup;
  for i := 0 to High(city.IPL[L].InstObjects) do
    with city.IPL[L].InstObjects[i] do
      if (prefab = which) and added and (deleted = False) then
      begin
        GtaEditor.makeundo(L, i, 1, 'edited');
        prefab := 0;
      end;
  GtaEditor.makeundogroup;
  GtaEditor.mapedited;
  ShowToast('Unpacked: ' + PlacedName(which));
end;

function OtherPiece(ipl, item: integer): boolean;
begin
  Result := ((ipl <> selipl) or (item <> selitem)) and (PrefabSelected > 0);
end;

{ ---- Sitio y giro ---- }

function PoseOf(inst: TINST): TPose;
var
  k: integer;
begin
  for k := 0 to 2 do
    Result.pos[k] := inst.Location[k];
  Result.rot[0] := inst.rux;
  Result.rot[1] := inst.ruy;
  Result.rot[2] := inst.ruz;
end;

// v, girado como lo que lleva los ejes before a after.
function Turned(const before, after: TAxes; const v: TVec): TVec;
var
  j, k: integer;
  along: double;
begin
  Result := Default(TVec);
  for k := 0 to 2 do
  begin
    along := before[k][0] * v[0] + before[k][1] * v[1] + before[k][2] * v[2];
    for j := 0 to 2 do
      Result[j] := Result[j] + after[k][j] * along;
  end;
end;

{ El giro sale de comparar cada pieza con la suya del prefab guardado: es el de la mayoria, asi
  que da igual que alguna se haya movido, girado o borrado. Si no hay mayoria (ya no esta
  guardado, o es otro), es el de la primera pieza. }
function GetPose(which: integer): TPose;
var
  i, k, n, count, next_, votes, agree: integer;
  first: TINST;
  prefab_: TPrefab;
  turns: array of TAxes;      // el giro de cada pieza que se ha podido comparar
  best: TAxes;

  // Cuanto ha girado la pieza respecto a la guardada.
  function TurnOf(model, inst: TINST): TAxes;
  var
    k: integer;
    start, now_: TAxes;
  begin
    Result := AxesOf(0, 0, 0);
    start  := AxesOf(model.rux, model.ruy, model.ruz);
    now_   := AxesOf(inst.rux, inst.ruy, inst.ruz);
    for k := 0 to 2 do
      Result[k] := Turned(start, now_, Result[k]);
  end;

  function Same(const a, b: TAxes): boolean;
  var
    j, k: integer;
  begin
    Result := True;
    for k := 0 to 2 do
      for j := 0 to 2 do
        Result := Result and (Abs(a[k][j] - b[k][j]) < ALIKE);
  end;

begin
  Result  := Default(TPose);
  first   := nil;
  count   := 0;
  n       := 0;
  next_   := 0;
  prefab_ := FindPrefab(PlacedName(which));
  if prefab_ <> nil then
    SetLength(turns, Length(prefab_.pieces));
  for i := 0 to High(city.IPL[High(city.IPL)].InstObjects) do
    with city.IPL[High(city.IPL)].InstObjects[i] do
    begin
      if (prefab <> which) or (added = False) or deleted then
        continue;
      Inc(count);
      for k := 0 to 2 do
        Result.pos[k] := Result.pos[k] + Location[k];
      // las posiciones guardadas no se inclinan, y en el .map cambian de orden
      if IsRawPos(city.IPL[High(city.IPL)].InstObjects[i]) then
        continue;
      if first = nil then
        first := city.IPL[High(city.IPL)].InstObjects[i];
      if prefab_ = nil then
        continue;
      // van en el mismo orden; puede faltar alguna, o tener otro modelo
      k := next_;
      while (k <= High(prefab_.pieces)) and (IsRawPos(prefab_.pieces[k]) or (prefab_.pieces[k].id <> id)) do
        Inc(k);
      if k > High(prefab_.pieces) then
        continue;
      turns[n] := TurnOf(prefab_.pieces[k], city.IPL[High(city.IPL)].InstObjects[i]);
      Inc(n);
      next_ := k + 1;
    end;
  if count = 0 then
    exit;
  for k := 0 to 2 do
    Result.pos[k] := Result.pos[k] / count;
  if first = nil then
    exit;
  Result.rot := PoseOf(first).rot;
  if n = 0 then
    exit;

  // el unico que puede ser mayoria, y si lo es
  best  := turns[0];
  votes := 0;
  for i := 0 to n - 1 do
    if votes = 0 then
    begin
      best  := turns[i];
      votes := 1;
    end
    else if Same(turns[i], best) then
      Inc(votes)
    else
      Dec(votes);
  agree := 0;
  for i := 0 to n - 1 do
    if Same(turns[i], best) then
      Inc(agree);
  if 2 * agree <= n then
  begin
    if n <> 2 then
      exit;
    best := turns[0];
  end;

  FillChar(Result.rot, SizeOf(Result.rot), 0);
  AnglesOf(best, Result.rot[0], Result.rot[1], Result.rot[2]);
  for k := 0 to 2 do   // sin los restos de tanta cuenta
  begin
    Result.rot[k] := Round(Result.rot[k] * 1000) / 1000;
    if Result.rot[k] >= 360 then
      Result.rot[k] := 0;
  end;
end;

// Mueve y gira todas las piezas, menos skip, como lo que va de before a after.
procedure MoveRigid(which: integer; skip: TINST; const before, after: TPose);
var
  i, k, L: integer;
  turning: boolean;
  start, end_, axes: TAxes;
  rel: TVec;
  angles: TAngles;
  inst: TINST;
begin
  turning := False;
  for k := 0 to 2 do
    turning := turning or (before.rot[k] <> after.rot[k]);
  start := AxesOf(before.rot[0], before.rot[1], before.rot[2]);
  end_  := AxesOf(after.rot[0], after.rot[1], after.rot[2]);
  L := High(city.IPL);
  for i := 0 to High(city.IPL[L].InstObjects) do
  begin
    inst := city.IPL[L].InstObjects[i];
    if (inst.prefab <> which) or (inst.added = False) or inst.deleted or (inst = skip) then
      continue;
    GtaEditor.makeundo(L, i, 1, 'edited');
    for k := 0 to 2 do
      rel[k] := inst.Location[k] - before.pos[k];
    if turning then
      rel := Turned(start, end_, rel);
    for k := 0 to 2 do
      inst.Location[k] := after.pos[k] + rel[k];
    if turning then
    begin
      axes := AxesOf(inst.rux, inst.ruy, inst.ruz);
      for k := 0 to 2 do
        axes[k] := Turned(start, end_, axes[k]);
      angles := PoseOf(inst).rot;
      AnglesOf(axes, angles[0], angles[1], angles[2]);
      inst.SetGTARotation(angles[0], angles[1], angles[2]);
    end;
  end;
end;

procedure SetPose(which: integer; const pose: TPose);
begin
  MoveRigid(which, nil, GetPose(which), pose);
end;

procedure CarryPrefab(inst: TINST; const before: TPose);
begin
  if PlacedName(inst.prefab) <> '' then
    MoveRigid(inst.prefab, inst, before, PoseOf(inst));
end;

{ ---- Codigo ---- }

function PrefabTag(inst: TINST): string;
begin
  Result := '';
  if PlacedName(inst.prefab) <> '' then
    Result := Format('%s%s #%d]', [TAG_START, PlacedName(inst.prefab), inst.prefab]);
end;

procedure BeginPrefabImport;
begin
  imported.Clear;
end;

procedure TakePrefabTag(var text: string; inst: TINST);
var
  i, start: integer;
  key, name: string;
begin
  text := TrimRight(text);
  if (text = '') or (text[Length(text)] <> ']') then
    exit;
  start := 0;
  for i := Length(text) - Length(TAG_START) downto 1 do
    if Copy(text, i, Length(TAG_START)) = TAG_START then
    begin
      start := i;
      break;
    end;
  if start = 0 then
    exit;
  key := Copy(text, start + Length(TAG_START), Length(text) - start - Length(TAG_START));
  i   := Length(key);
  while (i > 0) and (key[i] in ['0'..'9']) do
    Dec(i);
  if (i < 3) or (i = Length(key)) or (key[i] <> '#') or (key[i - 1] <> ' ') then
    exit;
  name := CleanPrefabName(Copy(key, 1, i - 2));
  if name = '' then
    exit;
  i := imported.IndexOf(key);
  if i = -1 then
    i := imported.AddObject(key, TObject(PtrInt(AddPlaced(name))));
  inst.prefab := PtrInt(imported.Objects[i]);
  text := TrimRight(Copy(text, 1, start - 1));
end;

initialization
  imported := TStringList.Create;
  imported.CaseSensitive := True;

finalization
  imported.Free;   // lo demas se va con el programa

end.
