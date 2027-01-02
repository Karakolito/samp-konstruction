{ Grupos de objetos creados. Un objeto puede estar en varios: guarda sus numeros
  (TINST.groupids), que van con el al deshacer; el nombre y el color estan en Groups.

  Un grupo es subgrupo de otro si todos sus objetos estan tambien en el y le quedan mas. No
  se guarda en ningun sitio: lo deduce CountGroups, que deja en GroupTree el orden en que
  salen todos. Lo que se anade a un subgrupo entra tambien en los que lo contienen.

    GroupSelection             el boton de "Object options": agrupa, desagrupa... (GroupAction)
    PutInGroup                 mete lo seleccionado en uno o lo saca, sin tocar los demas
    SelectGroup, ToggleGroup   seleccionar uno entero
    DrawGroupTints             tine los objetos: el grupo senalado y, con opt_showgroups, todos
    DrawGroupChain             la cadena de aros a la derecha de la vista, uno por grupo
    GroupAt(x, y)              grupo del aro que hay en ese punto, o 0
    GroupsButtonAt(x, y)       si ahi esta el boton de encima, que abre la lista de todos

  En el codigo, cada objeto lo dice al final de su comentario: [group: Estantes #4DA3FF], uno
  detras de otro si son varios.
  El .map lleva ademas una linea por grupo (GroupLines), que conserva su orden.

  Un grupo sin objetos no sale en ningun sitio, pero sigue en Groups por si se deshace.
  Se configura en u_grouppanel; en cuales esta lo seleccionado se elige en u_ingroups. }
unit u_groups;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, u_Objects;

type
  TGroup = record
    name: string;       // UTF-8; no se repite
    color: longword;    // $RRGGBB
    count: integer;     // sus objetos, y cuantos estan seleccionados: ver CountGroups
    picked: integer;
  end;

  // Los nombres junto a los aros: aparecen al acercar el raton, siempre o nunca.
  TGroupNames = (gnNear, gnAlways, gnOff);

  // Un grupo en el orden en que se muestran: cada uno, seguido de sus subgrupos.
  TGroupNode = record
    id, depth: integer;   // depth: dentro de cuantos esta
  end;

  TGroupAction = (gaNone, gaGroup, gaUngroup, gaRemove, gaAdd);

const
  GROUP_NAME_LENGTH = 30;
  GROUP_COLORS: array[0..15] of longword = ($4DA3FF, $FF9F1C, $34D399, $D36BFF, $FFD91A, $22D3EE, $FF6FB5, $A3E635,
    $8B7BFF, $FF4D4D, $FFFFFF, $B0B0B0, $B5713C, $1E8449, $1F5FBF, $A02850);
  CHAIN_WIDTH = 38;     // lo que ocupa la cadena, desde el borde de la vista

var
  opt_showgroups: boolean = False;   // se eligen en Editor Options
  opt_groupnames: TGroupNames = gnNear;
  Groups: array of TGroup;           // el grupo n esta en n - 1
  GroupTree: array of TGroupNode;    // los que tienen objetos: ver CountGroups
  grouplistopen: boolean = False;    // los pone u_grouppanel: su lista esta abierta,
  grouplisthover: integer = 0;       // y el grupo que se senala en ella, o 0

procedure ClearGroups;
// Rehace las cuentas de Groups y GroupTree. selection: lineas 'ipl objeto'.
procedure CountGroups(selection: TStrings);
function LiveGroup(id: integer): boolean;        // existe y tiene objetos
function InGroup(inst: TINST; id: integer): boolean;
// Los de un objeto para DrawNote, del mas grande al mas pequeno, que da el color; '' si ninguno.
function GroupNames(const ids: TGroupIds; out color: longword): string;

// Lo que haria el boton con lo que hay seleccionado, y el grupo al que se refiere.
function GroupAction(out id: integer): TGroupAction;
procedure GroupSelection;
// Mete lo seleccionado en ese grupo, y en los que lo contienen, o lo saca solo de el. Es un
// paso de deshacer. Devuelve cuantos objetos cambian.
function PutInGroup(which: integer; inside: boolean): integer;
procedure GroupInNew;                            // lo seleccionado, en uno nuevo
// Los que contienen todo lo seleccionado y ademas algo mas.
function GroupsAround: TGroupIds;
function WithAround(which: integer): TGroupIds;  // ese y los que lo contienen
function PieceBlocked: boolean;                  // una pieza sola no cambia de grupos; avisa
function PickedObjectCount: integer;             // cuantos creados hay seleccionados
function NewGroup: integer;                      // vacio, con nombre y color libres
procedure Ungroup(which: integer);
function RenameGroup(id: integer; const name: string): boolean;   // False si no vale o ya esta
function CopyOfGroup(id: integer): integer;      // un grupo nuevo para los objetos copiados

procedure SelectGroup(id: integer; more: boolean);
// Ctrl+clic en un objeto: suma a la seleccion su grupo mas pequeno que falte; si no falta
// ninguno, los quita todos. False si no esta en ninguno.
function ToggleGroupsOf(inst: TINST): boolean;
procedure ToggleGroup(id: integer);              // lo suma a la seleccion o, si ya esta, lo quita

function GroupTag(inst: TINST): string;
procedure TakeGroupTag(var text: string; inst: TINST);   // los quita del comentario y los aplica
function GroupLines: string;
// Antes de leer objetos. Sus grupos no se mezclan con los que ya hay, aunque se llamen igual.
procedure BeginGroupImport(lines: TStrings);

procedure DrawGroupTints;
procedure DrawGroupChain(vieww, viewh: integer);
procedure HideGroupChain;
function GroupAt(x, y: integer): integer;
function GroupsButtonAt(x, y: integer): boolean;
function GroupY(id: integer): integer;           // altura de su aro, o -1
function ScrollGroups(x, delta: integer): boolean;   // la rueda, si no caben todos

implementation

uses
  Windows, Math, LazUTF8, OpenGL12, VectorTypes, RenderWareDFF, u_edit, u_materials, u_gllabel, u_idview, u_prefabs, u_objtools;

const
  TAG_START   = '[group: ';
  LINE_PREFIX = '// map group: ';

  RADIUS     = 10;     // de los aros
  THICK      = 3;
  SUB_RADIUS = 7;      // y de los subgrupos
  SUB_THICK  = 2.2;
  STEP       = 31;     // de un aro al siguiente
  MIN_STEP   = 25;     // si hay muchos se juntan hasta aqui; luego, la rueda
  TOP_ROOM   = 97;     // libre arriba, para los iconos y el boton, y abajo, para "Object options"
  LOW_ROOM   = OBJTOOLS_HEIGHT + 29;

  SHOWN_TINT = 0.40;   // fuerza del color con opt_showgroups
  HOVER_TINT = 0.65;   // del grupo senalado
  SHOWN_NAME = 18;     // letras que caben junto a su aro; entero, al senalarlo
  NAME_REACH = 150;    // a cuantos pixeles empieza a verse con gnNear

  XRAY_TINT  = 0.16;   // y de lo que tiene tapado

type
  TRing = record
    id, x, y: integer;
    r: integer;          // su radio
    thick: single;
  end;

  TPicked = record
    ipl, item: integer;
  end;

var
  rings: array of TRing;       // los de la ultima imagen
  scroll: integer = 0;         // aros que quedan por encima
  hidden: integer = 0;         // cuantos no caben
  hovered: integer = 0;
  buttony: integer = -1;       // altura del boton de la lista, o -1 si no se ve
  pickedfree: integer = 0;     // creados seleccionados sin grupo; un prefab es uno
  pickedtotal: integer = 0;    // todos los creados seleccionados, contados igual
  pickedobjects: integer = 0;  // y contando cada pieza
  freeobjects: integer = 0;
  common: array of array of integer;   // [a, b]: objetos que estan en a + 1 y en b + 1
  imported: TStringList;       // nombre en el archivo que se lee -> numero de grupo

  tintfailed: boolean = False;
  tintprogram: GLuint = 0;
  tintcolor: GLint;

{ ---- Datos ---- }

procedure ClearGroups;
begin
  Groups := nil;
  GroupTree := nil;
  common := nil;
  scroll := 0;
  HideGroupChain;
  imported.Clear;
end;

// 'ipl objeto'. False si ya no existe o no es un objeto creado.
function ReadPicked(const line: string; out picked: TPicked): boolean;
var
  gap: integer;
begin
  gap := Pos(' ', line);
  picked.ipl  := StrToIntDef(Copy(line, 1, gap - 1), -1);
  picked.item := StrToIntDef(Copy(line, gap + 1, 20), -1);
  Result := GtaEditor.objectexists(picked.ipl, picked.item) and
    city.IPL[picked.ipl].InstObjects[picked.item].added;
end;

function InstOf(const picked: TPicked): TINST;
begin
  Result := city.IPL[picked.ipl].InstObjects[picked.item];
end;

function InGroup(inst: TINST; id: integer): boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to High(inst.groupids) do
    if inst.groupids[i] = id then
      exit(True);
end;

function Exists(id: integer): boolean;
begin
  Result := (id > 0) and (id <= Length(Groups));
end;

// Las listas nunca se cambian en el sitio: puede tenerlas tambien lo copiado.
function With_(const ids, more: TGroupIds): TGroupIds;
var
  i, k: integer;
  known: boolean;
begin
  Result := Copy(ids);
  for i := 0 to High(more) do
  begin
    known := False;
    for k := 0 to High(Result) do
      known := known or (Result[k] = more[i]);
    if known then
      continue;
    SetLength(Result, Length(Result) + 1);
    k := High(Result);
    while (k > 0) and (Result[k - 1] > more[i]) do
    begin
      Result[k] := Result[k - 1];
      Dec(k);
    end;
    Result[k] := more[i];
  end;
end;

function Without(const ids: TGroupIds; id: integer): TGroupIds;
var
  i, n: integer;
begin
  SetLength(Result, Length(ids));
  n := 0;
  for i := 0 to High(ids) do
    if ids[i] <> id then
    begin
      Result[n] := ids[i];
      Inc(n);
    end;
  SetLength(Result, n);
end;

// Si todos los objetos de inner estan en outer, y outer tiene mas.
function Contains(outer, inner: integer): boolean;
begin
  Result := (inner <= Length(common)) and (outer <= Length(common)) and (Groups[inner - 1].count > 0) and
    (Groups[outer - 1].count > Groups[inner - 1].count) and (common[inner - 1, outer - 1] = Groups[inner - 1].count);
end;

function WithAround(which: integer): TGroupIds;
var
  i: integer;
begin
  Result := nil;
  if which <= 0 then
    exit;
  SetLength(Result, 1);
  Result[0] := which;
  for i := 1 to Length(Groups) do
    if Contains(i, which) then
      Result := With_(Result, [i]);
end;

function GroupsAround: TGroupIds;
var
  i: integer;
begin
  Result := nil;
  if pickedobjects > 0 then
    for i := 0 to High(Groups) do
      if (Groups[i].picked = pickedobjects) and (Groups[i].count > pickedobjects) then
        Result := With_(Result, [i + 1]);
end;

function PickedObjectCount: integer;
begin
  Result := pickedobjects;
end;

// Los que existen de esa lista, del mas pequeno al mas grande.
function BySize(const ids: TGroupIds): TGroupIds;
var
  i, k, n: integer;
begin
  SetLength(Result, Length(ids));
  n := 0;
  for i := 0 to High(ids) do
    if LiveGroup(ids[i]) then
    begin
      k := n;
      while (k > 0) and (Groups[Result[k - 1] - 1].count > Groups[ids[i] - 1].count) do
      begin
        Result[k] := Result[k - 1];
        Dec(k);
      end;
      Result[k] := ids[i];
      Inc(n);
    end;
  SetLength(Result, n);
end;

// El mas pequeno de los que esta, que es el que le da el color; 0 si ninguno.
function Innermost(const ids: TGroupIds): integer;
var
  i: integer;
begin
  Result := 0;
  for i := 0 to High(ids) do
    if LiveGroup(ids[i]) and ((Result = 0) or (Groups[ids[i] - 1].count < Groups[Result - 1].count)) then
      Result := ids[i];
end;

// Cada grupo cuelga del mas pequeno de los que lo contienen. El que cuelga tiene siempre menos
// objetos, asi que no puede haber vueltas.
procedure PlantTree;
var
  parents: array of integer;
  i, k: integer;

  procedure Hang(parent, depth: integer);
  var
    i: integer;
  begin
    for i := 1 to Length(Groups) do
      if (Groups[i - 1].count > 0) and (parents[i - 1] = parent) then
      begin
        SetLength(GroupTree, Length(GroupTree) + 1);
        GroupTree[High(GroupTree)].id    := i;
        GroupTree[High(GroupTree)].depth := depth;
        Hang(i, depth + 1);
      end;
  end;

begin
  GroupTree := nil;
  SetLength(parents, Length(Groups));
  for i := 1 to Length(Groups) do
  begin
    parents[i - 1] := 0;
    if Groups[i - 1].count > 0 then
      for k := 1 to Length(Groups) do
        if (common[i - 1, k - 1] > 0) and Contains(k, i) and
          ((parents[i - 1] = 0) or (Groups[k - 1].count < Groups[parents[i - 1] - 1].count)) then
          parents[i - 1] := k;
  end;
  Hang(0, 0);
end;

procedure CountGroups(selection: TStrings);
var
  i, k, m, L, last: integer;
  picked: TPicked;
  inst: TINST;
  free, newunit: boolean;
begin
  last          := 0;
  pickedfree    := 0;
  pickedtotal   := 0;
  pickedobjects := 0;
  freeobjects   := 0;
  for i := 0 to High(Groups) do
  begin
    Groups[i].count  := 0;
    Groups[i].picked := 0;
  end;
  GroupTree := nil;
  if Length(common) <> Length(Groups) then
    SetLength(common, Length(Groups), Length(Groups));
  for i := 0 to High(common) do
    FillChar(common[i, 0], Length(Groups) * SizeOf(integer), 0);
  if city = nil then
    exit;
  L := High(city.IPL);   // los creados van todos en el ultimo
  if (L >= 0) and (Length(Groups) > 0) then
    for i := 0 to High(city.IPL[L].InstObjects) do
      with city.IPL[L].InstObjects[i] do
        if (groupids <> nil) and added and (deleted = False) then
          for k := 0 to High(groupids) do
          begin
            if Exists(groupids[k]) = False then
              continue;
            Inc(Groups[groupids[k] - 1].count);
            for m := 0 to High(groupids) do
              if Exists(groupids[m]) then
                Inc(common[groupids[k] - 1, groupids[m] - 1]);
          end;
  PlantTree;
  for i := 0 to selection.Count - 1 do
    if ReadPicked(selection[i], picked) then
    begin
      inst    := InstOf(picked);
      free    := inst.groupids = nil;
      newunit := (inst.prefab = 0) or (inst.prefab <> last);
      last    := inst.prefab;
      Inc(pickedobjects);
      Inc(freeobjects, Ord(free));
      Inc(pickedtotal, Ord(newunit));
      Inc(pickedfree, Ord(newunit and free));
      for k := 0 to High(inst.groupids) do
        if Exists(inst.groupids[k]) then
          Inc(Groups[inst.groupids[k] - 1].picked);
    end;
end;

function LiveGroup(id: integer): boolean;
begin
  Result := (id > 0) and (id <= Length(Groups)) and (Groups[id - 1].count > 0);
end;

function GroupNames(const ids: TGroupIds; out color: longword): string;
const
  LONG = 70;   // letras; los mas grandes que no quepan se quedan en puntos
var
  list: TGroupIds;
  i: integer;
  gap: string;
begin
  Result := '';
  color  := 0;
  list   := BySize(ids);
  if list = nil then
    exit;
  Result := Groups[list[0] - 1].name;
  color  := Groups[list[0] - 1].color;
  for i := 1 to High(list) do
  begin
    gap := ', ';
    if Contains(list[i], list[i - 1]) then
      gap := ' '#$E2#$80#$BA' ';
    if UTF8Length(Result) + UTF8Length(Groups[list[i] - 1].name) > LONG then
      exit(#$E2#$80#$A6 + gap + Result);
    Result := Groups[list[i] - 1].name + gap + Result;
  end;
end;

function CleanName(const name: string): string;
begin
  Result := StringReplace(StringReplace(name, '[', '(', [rfReplaceAll]), ']', ')', [rfReplaceAll]);
  Result := Trim(UTF8Copy(CleanNote(Result), 1, GROUP_NAME_LENGTH));
end;

// Que grupo se llama asi, o 0. onlylive: sin contar los que se han quedado vacios.
function FindName(const name: string; onlylive: boolean): integer;
var
  i: integer;
begin
  Result := 0;
  for i := 0 to High(Groups) do
    if SameText(Groups[i].name, name) and ((onlylive = False) or (Groups[i].count > 0)) then
      exit(i + 1);
end;

// El primero libre de 'base 2', 'base 3'... from: por que numero se empieza.
function FreeName(base: string; from: integer; onlylive: boolean): string;
var
  last: integer;
begin
  last := Length(base);
  while (last > 0) and (base[last] in ['0'..'9']) do
    Dec(last);
  if (last > 1) and (last < Length(base)) and (base[last] = ' ') then
    base := Copy(base, 1, last - 1);
  base := TrimRight(UTF8Copy(base, 1, GROUP_NAME_LENGTH - 5));
  repeat
    Result := base + ' ' + IntToStr(from);
    Inc(from);
  until FindName(Result, onlylive) = 0;
end;

// Un grupo vacio cede su nombre: si vuelve al deshacer, sera con otro.
procedure FreeUp(const name: string);
var
  i: integer;
begin
  for i := 0 to High(Groups) do
    if (Groups[i].count = 0) and SameText(Groups[i].name, name) then
      Groups[i].name := FreeName(name, 2, False);
end;

function AddGroup(const name: string; color: longword): integer;
begin
  SetLength(Groups, Length(Groups) + 1);
  Result := Length(Groups);
  Groups[Result - 1].name  := name;
  Groups[Result - 1].color := color;
end;

// El primer color que no use ningun otro grupo; si no queda, se repiten.
function NextColor: longword;
var
  i, k: integer;
  used: boolean;
begin
  for i := 0 to High(GROUP_COLORS) do
  begin
    used := False;
    for k := 0 to High(Groups) do
      used := used or ((Groups[k].count > 0) and (Groups[k].color = GROUP_COLORS[i]));
    if used = False then
      exit(GROUP_COLORS[i]);
  end;
  Result := GROUP_COLORS[Length(Groups) mod Length(GROUP_COLORS)];
end;

function RenameGroup(id: integer; const name: string): boolean;
var
  clean: string;
  other: integer;
begin
  clean  := CleanName(name);
  other  := FindName(clean, True);
  Result := (clean <> '') and ((other = 0) or (other = id));
  if (Result = False) or (Groups[id - 1].name = clean) then
    exit;
  Groups[id - 1].name := '';   // que no se tropiece consigo mismo
  FreeUp(clean);
  Groups[id - 1].name := clean;
end;

function CopyOfGroup(id: integer): integer;
begin
  Result := AddGroup(FreeName(Groups[id - 1].name, 2, False), NextColor);
  Groups[Result - 1].count := 1;   // los suyos llegan ahora; que otro no repita su color
end;

{ ---- Seleccionar ---- }

procedure SetSelection(list: TStrings);
var
  picked: TPicked;
begin
  GtaEditor.lb_selection.Items.Assign(list);
  selipl  := 0;
  selitem := 0;
  if list.Count = 0 then
    exit;
  ReadPicked(list[list.Count - 1], picked);
  selipl  := picked.ipl;
  selitem := picked.item;
  GtaEditor.refreshselectedobjectineditors;
end;

// which y no id: dentro de los with seria el modelo del objeto.
procedure ChangeSelection(which: integer; keep, add: boolean);
var
  list, known: TStringList;
  i, L: integer;
  line: string;
  picked: TPicked;
begin
  list  := TStringList.Create;
  known := TStringList.Create;
  try
    known.Sorted := True;   // para no buscar en toda la lista por cada objeto
    if keep then
      for i := 0 to GtaEditor.lb_selection.Items.Count - 1 do
      begin
        line := GtaEditor.lb_selection.Items[i];
        // nunca se mezclan con los del mapa del juego
        if ReadPicked(line, picked) and (add or (InGroup(InstOf(picked), which) = False)) then
        begin
          list.Add(line);
          known.Add(line);
        end;
      end;
    L := High(city.IPL);
    if add then
      for i := 0 to High(city.IPL[L].InstObjects) do
        with city.IPL[L].InstObjects[i] do
          if (groupids <> nil) and added and (deleted = False) and InGroup(city.IPL[L].InstObjects[i], which) then
          begin
            line := Format('%d %d', [L, i]);
            if known.IndexOf(line) = -1 then
              list.Add(line);
          end;
    SetSelection(list);
  finally
    list.Free;
    known.Free;
  end;
end;

procedure SelectGroup(id: integer; more: boolean);
begin
  ChangeSelection(id, more, True);
end;

procedure ToggleGroup(id: integer);
begin
  CountGroups(GtaEditor.lb_selection.Items);
  ChangeSelection(id, True, Groups[id - 1].picked < Groups[id - 1].count);
end;

function ToggleGroupsOf(inst: TINST): boolean;
var
  list: TGroupIds;
  i: integer;
  text: string;
begin
  CountGroups(GtaEditor.lb_selection.Items);
  list   := BySize(inst.groupids);
  Result := list <> nil;
  for i := 0 to High(list) do
    if Groups[list[i] - 1].picked < Groups[list[i] - 1].count then
    begin
      ChangeSelection(list[i], True, True);
      if High(list) = 0 then
        exit;
      text := Format(Tr('Selected %s (%d)'), [Groups[list[i] - 1].name, Groups[list[i] - 1].count]);
      if i < High(list) then
        text := text + Tr('. Ctrl+click again: ') + Groups[list[i + 1] - 1].name;
      ShowToast(text);
      exit;
    end;
  for i := 0 to High(list) do
    ChangeSelection(list[i], True, False);
end;

{ ---- Agrupar ---- }

function GroupAction(out id: integer): TGroupAction;
var
  i: integer;
  best, full: boolean;
begin
  id := 0;
  if pickedtotal = 0 then
    exit(gaNone);
  for i := High(Groups) downto 0 do   // justo un grupo: si son dos iguales, el ultimo
    if (Groups[i].picked = pickedobjects) and (Groups[i].count = pickedobjects) then
    begin
      id := i + 1;
      exit(gaUngroup);
    end;
  if pickedfree = pickedtotal then
  begin
    Result := gaNone;
    if pickedfree > 1 then
      Result := gaGroup;
    exit;
  end;
  if pickedfree > 0 then
  begin
    // Uno con todos los que no van sueltos. Mejor si esta entero, y entonces el mas grande;
    // si no, el mas pequeno.
    for i := 0 to High(Groups) do
      if Groups[i].picked = pickedobjects - freeobjects then
      begin
        full := Groups[i].picked = Groups[i].count;
        best := id = 0;
        if best = False then
          if full <> (Groups[id - 1].picked = Groups[id - 1].count) then
            best := full
          else
            best := Groups[i].count < Groups[id - 1].count;   // enteros, todos miden lo mismo
        if best then
          id := i + 1;
      end;
    Result := gaGroup;
    if id > 0 then
      Result := gaAdd;
    exit;
  end;
  id     := Innermost(GroupsAround);
  Result := gaGroup;     // id: el grupo del que seria subgrupo, o 0
  if (pickedtotal = 1) and (id > 0) then
    Result := gaRemove;
end;

function PieceBlocked: boolean;
begin
  Result := PieceSelected;
  if Result then
    ShowToast(Tr('A prefab goes in a group as a whole'));
end;

function PutInGroup(which: integer; inside: boolean): integer;
var
  i: integer;
  picked: TPicked;
  into, ids: TGroupIds;
  inst: TINST;
begin
  CountGroups(GtaEditor.lb_selection.Items);
  into := WithAround(which);
  Result := 0;
  GtaEditor.makeundogroup;
  for i := 0 to GtaEditor.lb_selection.Items.Count - 1 do
    if ReadPicked(GtaEditor.lb_selection.Items[i], picked) then
    begin
      inst := InstOf(picked);
      if inside then
        ids := With_(inst.groupids, into)
      else
        ids := Without(inst.groupids, which);
      if Length(ids) = Length(inst.groupids) then
        continue;
      GtaEditor.makeundo(picked.ipl, picked.item, 1, 'edited');
      inst.groupids := ids;
      Inc(Result);
    end;
  GtaEditor.makeundogroup;
  GtaEditor.mapedited;
  CountGroups(GtaEditor.lb_selection.Items);
end;

function NewGroup: integer;
var
  name: string;
begin
  CountGroups(GtaEditor.lb_selection.Items);
  name := FreeName(Tr('Group'), 1, True);
  FreeUp(name);
  Result := AddGroup(name, NextColor);
end;

procedure GroupInNew;
var
  id, count, outer: integer;
  text: string;
begin
  CountGroups(GtaEditor.lb_selection.Items);
  outer := Innermost(GroupsAround);
  id    := NewGroup;
  count := PutInGroup(id, True);
  text  := Format(Tr('%s: %d objects'), [Groups[id - 1].name, count]);
  if count = 1 then
    text := Groups[id - 1].name + Tr(': 1 object');
  if outer > 0 then
    text := text + Tr(', inside ') + Groups[outer - 1].name;
  ShowToast(text);
end;

procedure GroupSelection;
var
  id, count: integer;
  action: TGroupAction;
  name: string;
begin
  CountGroups(GtaEditor.lb_selection.Items);
  action := GroupAction(id);
  if (action <> gaNone) and PieceBlocked then
    exit;
  name   := '';
  if id > 0 then
    name := Groups[id - 1].name;
  case action of
    gaNone:
      if (pickedfree = 0) and (GtaEditor.lb_selection.Items.Count > 0) then
        ShowToast(Tr('Only for created objects, not the original map'))
      else
        ShowToast(Tr('Select several objects to group them'));
    gaGroup:
      GroupInNew;
    gaAdd:
    begin
      count := PutInGroup(id, True);
      ShowToast(Format(Tr('%d added to %s'), [count, name]));
    end;
    gaRemove:
    begin
      count := PutInGroup(id, False);
      ShowToast(Format(Tr('%d removed from %s'), [count, name]));
    end;
    gaUngroup:
    begin
      PutInGroup(id, False);
      ShowToast(Tr('Ungrouped: ') + name);
    end;
  end;
end;

procedure Ungroup(which: integer);
var
  i, L: integer;
begin
  L := High(city.IPL);
  GtaEditor.makeundogroup;
  for i := 0 to High(city.IPL[L].InstObjects) do
    with city.IPL[L].InstObjects[i] do
      if (groupids <> nil) and added and (deleted = False) and InGroup(city.IPL[L].InstObjects[i], which) then
      begin
        GtaEditor.makeundo(L, i, 1, 'edited');
        groupids := Without(groupids, which);
      end;
  GtaEditor.makeundogroup;
  GtaEditor.mapedited;
  CountGroups(GtaEditor.lb_selection.Items);
  ShowToast(Tr('Ungrouped: ') + Groups[which - 1].name);
end;

{ ---- Codigo ---- }

function Described(const group: TGroup): string;
begin
  Result := group.name + ' #' + IntToHex(group.color, 6);
end;

function GroupTag(inst: TINST): string;
var
  i: integer;
begin
  Result := '';
  for i := 0 to High(inst.groupids) do
    if Exists(inst.groupids[i]) then
      Result := Trim(Result + ' ' + TAG_START + Described(Groups[inst.groupids[i] - 1]) + ']');
end;

// El grupo de 'nombre #RRGGBB' entre los del archivo que se lee; si es nuevo, lo crea.
function ImportGroup(const text: string): integer;
var
  name, shown: string;
  color: int64;
  i: integer;
begin
  Result := 0;
  i := Length(text) - 6;
  if (i < 2) or (text[i] <> '#') or (TryStrToInt64('$' + Copy(text, i + 1, 6), color) = False) then
    exit;
  name := CleanName(Copy(text, 1, i - 1));
  if name = '' then
    exit;
  i := imported.IndexOf(name);
  if i <> -1 then
    exit(PtrInt(imported.Objects[i]));
  shown := name;
  if FindName(shown, False) <> 0 then
    shown := FreeName(name, 2, False);
  Result := AddGroup(shown, color);
  imported.AddObject(name, TObject(PtrInt(Result)));
end;

procedure TakeGroupTag(var text: string; inst: TINST);
var
  i, start: integer;
begin
  repeat   // desde el final, hasta lo que ya es la nota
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
    i := ImportGroup(Copy(text, start + Length(TAG_START), Length(text) - start - Length(TAG_START)));
    if i = 0 then
      exit;
    inst.groupids := With_(inst.groupids, [i]);
    text := TrimRight(Copy(text, 1, start - 1));
  until False;
end;

function GroupLines: string;
var
  i: integer;
begin
  CountGroups(GtaEditor.lb_selection.Items);
  Result := '';
  for i := 0 to High(Groups) do
    if Groups[i].count > 0 then
      Result := Result + LINE_PREFIX + Described(Groups[i]) + LineEnding;
end;

procedure BeginGroupImport(lines: TStrings);
var
  i: integer;
begin
  imported.Clear;
  for i := 0 to lines.Count - 1 do
    if Copy(lines[i], 1, Length(LINE_PREFIX)) = LINE_PREFIX then
      ImportGroup(TrimRight(Copy(lines[i], Length(LINE_PREFIX) + 1, MaxInt)));
end;

{ ---- Color sobre los objetos ---- }

procedure DrawGroupTints;
const
  // el color del grupo, con los huecos de la textura. id.a: su fuerza
  SOURCE: PAnsiChar = 'uniform vec4 id; uniform sampler2D tex; void main() { ' +
    'gl_FragColor = vec4(id.rgb, texture2D(tex, gl_TexCoord[0].st).a * gl_Color.a * id.a); }';

  procedure DrawObject(inst: TINST; which: integer; strength: single);
  var
    model: TDffLoader;
    textures: TList;
    matrix: TMatrix4f;
    color: longword;
  begin
    if inst.LoadedModelIndex = -1 then
      exit;
    if (GtaObject.Components[inst.LoadedModelIndex] is TDFFUnit) = False then
      exit;
    with GtaObject.Components[inst.LoadedModelIndex] as TDFFUnit do
      if (IDE <> inst.id) or markclear then
        exit;
    model := (GtaObject.Components[inst.LoadedModelIndex] as TDFFUnit).model;
    if (model = nil) or (model.loaded = False) then
      exit;
    color := Groups[which - 1].color;
    SetFragmentColor(tintcolor, byte(color shr 16) / 255, byte(color shr 8) / 255, byte(color) / 255, strength);
    matrix := inst.Matrix;
    glPushMatrix;
    glMultMatrixf(@matrix[0, 0]);
    textures := GtaEditor.modeltextures(GtaObject.Components[inst.LoadedModelIndex]);
    try
      if Length(inst.newmaterials) > 0 then
        DrawWithMaterials(model, inst.newmaterials, -1, textures, hl_normal, False)
      else
        model.glDraw(textures, False, hl_normal, False, inst.id <= 611);
    finally
      textures.Free;
    end;
    glPopMatrix;
  end;

  procedure DrawAll(L: integer; strength: single; onlyhovered: boolean);
  var
    i, which: integer;
  begin
    for i := 0 to High(city.IPL[L].InstObjects) do
      with city.IPL[L].InstObjects[i] do
      begin
        if (groupids = nil) or deleted or unseen or replaced or (added = False) or (visibility = False) then
          continue;
        which := hovered;
        if ((hovered > 0) and InGroup(city.IPL[L].InstObjects[i], hovered)) <> onlyhovered then
          continue;
        if onlyhovered = False then
          which := Innermost(groupids);   // en varios: el color del mas pequeno
        if which = 0 then
          continue;
        // lo seleccionado ya se ve en rojo
        if (onlyhovered = False) and (selection_now.IndexOf(Format('%d %d', [L, i])) <> -1) then
          continue;
        DrawObject(city.IPL[L].InstObjects[i], which, strength);
      end;
  end;

var
  L: integer;
begin
  L := High(city.IPL);
  if (L < 0) or (Length(Groups) = 0) or ((opt_showgroups = False) and (hovered = 0)) then
    exit;
  if (tintprogram = 0) and (tintfailed = False) then
    tintfailed := CompileFragment(SOURCE, tintprogram, tintcolor) = False;
  if tintfailed then
    exit;   // sin sombreadores

  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_CULL_FACE);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  AlphaAbove(0);
  glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
  glEnable(GL_DEPTH_TEST);
  glDepthFunc(GL_LEQUAL);
  glDepthMask(False);
  glEnable(GL_POLYGON_OFFSET_FILL);   // coincide con el objeto ya dibujado
  glPolygonOffset(-1, -1);
  UseFragment(tintprogram);
  if opt_showgroups then
    DrawAll(L, SHOWN_TINT, False);
  if hovered > 0 then
  begin
    DrawAll(L, HOVER_TINT, True);
    glDisable(GL_DEPTH_TEST);
    DrawAll(L, XRAY_TINT, True);
  end;
  UseFragment(0);
  glPopAttrib;
end;

{ ---- La cadena ---- }

procedure HideGroupChain;
begin
  rings   := nil;
  hovered := 0;
  hidden  := 0;
  buttony := -1;
end;

procedure Disc(x, y, inner, outer: double);
const
  SIDES = 32;
var
  i: integer;
  a: double;
begin
  glBegin(GL_TRIANGLE_STRIP);
  for i := 0 to SIDES do
  begin
    a := 2 * Pi * i / SIDES;
    glVertex2f(x + Cos(a) * inner, y + Sin(a) * inner);
    glVertex2f(x + Cos(a) * outer, y + Sin(a) * outer);
  end;
  glEnd;
end;

procedure Link(x, top, bottom, half: double);
begin
  glBegin(GL_QUADS);
  glVertex2f(x - half, top);
  glVertex2f(x + half, top);
  glVertex2f(x + half, bottom);
  glVertex2f(x - half, bottom);
  glEnd;
end;

// Punta de flecha: por ahi quedan mas grupos. way: -1, hacia arriba; 1, hacia abajo.
procedure Arrow(x, y, way: integer);
begin
  glColor4f(1, 1, 1, 0.8);
  glBegin(GL_TRIANGLES);
  glVertex2f(x - 5, y);
  glVertex2f(x + 5, y);
  glVertex2f(x, y + 5 * way);
  glEnd;
end;

procedure SetColor(color: longword; alpha: single);
begin
  glColor4f(byte(color shr 16) / 255, byte(color shr 8) / 255, byte(color) / 255, alpha);
end;

// El boton de la lista: un aro mas de la cadena, gris y con tres rayas dentro.
procedure DrawButton(x: integer; pointed: boolean);
var
  i: integer;
  r: double;
begin
  r := RADIUS;
  if pointed then
    r := RADIUS + 2;
  glColor4f(0.08, 0.09, 0.10, 0.85);
  Disc(x, buttony, 0, r + 1.5);
  if grouplistopen then
    SetColor($FFD91A, 1)
  else if pointed then
    SetColor($F2F2F2, 1)
  else
    glColor4f(0.75, 0.75, 0.75, 1);
  Disc(x, buttony, r - 2, r);
  for i := -1 to 1 do
  begin
    glBegin(GL_QUADS);
    glVertex2f(x - 4, buttony + i * 4);
    glVertex2f(x + 4, buttony + i * 4);
    glVertex2f(x + 4, buttony + i * 4 + 1);
    glVertex2f(x - 4, buttony + i * 4 + 1);
    glEnd;
  end;
end;

// Lo que se ve el nombre de un aro, de 0 a 1. free: si el raton esta sobre la vista.
function NameAlpha(const ring: TRing; const mouse: TPoint; free: boolean): single;
begin
  Result := 0;
  if grouplistopen then   // la lista ya los dice, y los taparia a medias
    exit;
  if (opt_groupnames = gnAlways) or ((opt_groupnames = gnNear) and (ring.id = hovered)) then
    Result := 1
  else if (opt_groupnames = gnNear) and free then
    Result := EnsureRange((NAME_REACH - Hypot(mouse.x - ring.x, mouse.y - ring.y)) / (NAME_REACH - RADIUS), 0, 1);
end;

function ShownName(const ring: TRing): string;
begin
  with Groups[ring.id - 1] do
  begin
    Result := name;
    if ring.id = hovered then
    begin
      Result := Format(Tr('%d objects  '#$C2#$B7'  %s'), [count, name]);
      if count = 1 then
        Result := Tr('1 object  '#$C2#$B7'  ') + name;
    end
    else if UTF8Length(name) > SHOWN_NAME then
      Result := TrimRight(UTF8Copy(name, 1, SHOWN_NAME - 1)) + #$E2#$80#$A6;
  end;
end;

procedure DrawGroupChain(vieww, viewh: integer);
var
  free, onbutton: boolean;
  alpha: single;
  i, n, fit, room, middle, step_, x, y: integer;
  r: double;
  pt: TPoint;
begin
  CountGroups(selection_now);
  n := Length(GroupTree);
  if n = 0 then
  begin
    HideGroupChain;
    exit;
  end;

  // en el medio, o mas arriba si hace falta para no llegar a "Object options"
  room  := Max(4 * STEP, viewh - TOP_ROOM - LOW_ROOM);
  step_ := EnsureRange(room div n, MIN_STEP, STEP);
  fit   := Min(Min(n, MAX_SIDES - 1), Max(1, room div step_));
  middle := EnsureRange(viewh div 2, TOP_ROOM + (fit * step_) div 2, Max(TOP_ROOM + (fit * step_) div 2, viewh - LOW_ROOM - (fit * step_) div 2));
  hidden := n - fit;
  scroll := EnsureRange(scroll, 0, hidden);
  SetLength(rings, fit);
  for i := 0 to fit - 1 do
  begin
    rings[i].id := GroupTree[scroll + i].id;
    rings[i].r     := RADIUS;
    rings[i].thick := THICK;
    if GroupTree[scroll + i].depth > 0 then
    begin
      rings[i].r     := SUB_RADIUS;
      rings[i].thick := SUB_THICK;
    end;
    rings[i].x  := vieww - CHAIN_WIDTH div 2 - 3;
    rings[i].y  := middle - ((fit - 1) * step_) div 2 + i * step_;
  end;
  buttony := rings[0].y - STEP;

  GetCursorPos(pt);
  pt := GtaEditor.GlPanel.ScreenToClient(pt);
  hovered := 0;
  free := (gcp or Gizmo.Dragging or GtaEditor.panelat(pt.x, pt.y)) = False;
  if free then
    hovered := GroupAt(pt.x, pt.y);
  onbutton := free and GroupsButtonAt(pt.x, pt.y);
  if LiveGroup(grouplisthover) then
    hovered := grouplisthover;

  Begin2D(vieww, viewh);
  x := rings[0].x;
  if scroll = 0 then   // si no, ahi va la flecha
  begin
    glColor4f(0.08, 0.09, 0.10, 0.72);
    Link(x, buttony + RADIUS, rings[0].y - rings[0].r, 2.5);
    glColor4f(0.75, 0.75, 0.75, 1);
    Link(x, buttony + RADIUS - 1, rings[0].y - rings[0].r + 1, 1);
  end;
  DrawButton(x, onbutton);
  // los eslabones, primero en oscuro para que se vean sobre cualquier fondo
  for i := 1 to fit - 1 do
  begin
    glColor4f(0.08, 0.09, 0.10, 0.72);
    Link(x, rings[i - 1].y + rings[i - 1].r, rings[i].y - rings[i].r, 2.5);
    glColor4f(0.75, 0.75, 0.75, 1);
    Link(x, rings[i - 1].y + rings[i - 1].r - 1, rings[i].y - rings[i].r + 1, 1);
  end;
  for i := 0 to fit - 1 do
    with Groups[rings[i].id - 1] do
    begin
      y := rings[i].y;
      r := rings[i].r;
      if rings[i].id = hovered then
        r := r + 2;
      glColor4f(0.08, 0.09, 0.10, 0.72);
      Disc(x, y, 0, r + 1.5);
      SetColor(color, 1);
      Disc(x, y, r - rings[i].thick, r);
      // por dentro: lleno si esta seleccionado entero; un punto, si lo esta en parte
      if picked = count then
        Disc(x, y, 0, r - rings[i].thick - rings[i].thick / 2)
      else if picked > 0 then
        Disc(x, y, 0, rings[i].r / 4);
    end;
  if scroll > 0 then
    Arrow(x, rings[0].y - RADIUS - 6, -1);
  if scroll < hidden then
    Arrow(x, rings[fit - 1].y + RADIUS + 6, 1);
  End2D;

  for i := 0 to fit - 1 do
  begin
    alpha := NameAlpha(rings[i], pt, free);
    if alpha > 0.02 then
      DrawSide(i, x - RADIUS - 10, rings[i].y, vieww, viewh, ShownName(rings[i]), alpha);
  end;
  if onbutton and (grouplistopen = False) then
    DrawSide(MAX_SIDES - 1, x - RADIUS - 10, buttony, vieww, viewh, Tr('All groups'), 1);
end;

function GroupAt(x, y: integer): integer;
var
  i: integer;
begin
  Result := 0;
  for i := 0 to High(rings) do
    if (Abs(x - rings[i].x) <= CHAIN_WIDTH div 2 - 3) and (Abs(y - rings[i].y) <= RADIUS + 2) then
      Result := rings[i].id;
end;

function GroupsButtonAt(x, y: integer): boolean;
begin
  Result := (buttony <> -1) and (Length(rings) > 0) and (Abs(x - rings[0].x) <= CHAIN_WIDTH div 2 - 3) and
    (Abs(y - buttony) <= RADIUS + 2);
end;

function GroupY(id: integer): integer;
var
  i: integer;
begin
  Result := -1;
  for i := 0 to High(rings) do
    if rings[i].id = id then
      Result := rings[i].y;
end;

function ScrollGroups(x, delta: integer): boolean;
begin
  Result := (hidden > 0) and (Length(rings) > 0) and (Abs(x - rings[0].x) <= CHAIN_WIDTH div 2);
  if Result then
    scroll := EnsureRange(scroll - Sign(delta), 0, hidden);
end;

initialization
  imported := TStringList.Create;
  imported.CaseSensitive := True;

finalization
  imported.Free;

end.
