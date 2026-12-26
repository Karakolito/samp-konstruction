{ Grupos de objetos creados. Cada objeto guarda el numero del suyo (TINST.group; 0,
  ninguno), que va con el al deshacer; el nombre y el color estan en Groups.

    GroupSelection             el boton de "Object options": agrupa, desagrupa... (GroupAction)
    SelectGroup, ToggleGroup   seleccionar uno entero
    DrawGroupTints             tine los objetos: el grupo senalado y, con opt_showgroups, todos
    DrawGroupChain             la cadena de aros a la derecha de la vista, uno por grupo
    GroupAt(x, y)              grupo del aro que hay en ese punto, o 0
    GroupsButtonAt(x, y)       si ahi esta el boton de encima, que abre la lista de todos

  En el codigo, cada objeto lo dice al final de su comentario: [group: Estantes #4DA3FF].
  El .map lleva ademas una linea por grupo (GroupLines), que conserva su orden.

  Un grupo sin objetos no sale en ningun sitio, pero sigue en Groups por si se deshace.
  Se configura en u_grouppanel. }
unit u_groups;

{$mode delphi}

interface

uses
  Classes, SysUtils, u_Objects;

type
  TGroup = record
    name: string;       // UTF-8; no se repite
    color: longword;    // $RRGGBB
    count: integer;     // sus objetos, y cuantos estan seleccionados: ver CountGroups
    picked: integer;
  end;

  // Los nombres junto a los aros: aparecen al acercar el raton, siempre o nunca.
  TGroupNames = (gnNear, gnAlways, gnOff);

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
  grouplistopen: boolean = False;    // los pone u_grouppanel: su lista esta abierta,
  grouplisthover: integer = 0;       // y el grupo que se senala en ella, o 0

procedure ClearGroups;
// Rehace las cuentas de Groups. selection: lineas 'ipl objeto'.
procedure CountGroups(selection: TStrings);
function LiveGroup(id: integer): boolean;        // existe y tiene objetos
// Para DrawNote; '' si no es un grupo.
function GroupName(id: integer; out color: longword): string;

// Lo que haria el boton con lo que hay seleccionado, y el grupo al que se refiere.
function GroupAction(out id: integer): TGroupAction;
procedure GroupSelection;
procedure Ungroup(which: integer);
function RenameGroup(id: integer; const name: string): boolean;   // False si no vale o ya esta
function CopyOfGroup(id: integer): integer;      // un grupo nuevo para los objetos copiados

procedure SelectGroup(id: integer; more: boolean);
procedure ToggleGroup(id: integer);              // lo suma a la seleccion o, si ya esta, lo quita

function GroupTag(inst: TINST): string;
procedure TakeGroupTag(var text: string; inst: TINST);   // lo quita del comentario y lo aplica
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
  imported: TStringList;       // nombre en el archivo que se lee -> numero de grupo

  tintfailed: boolean = False;
  tintprogram: GLuint = 0;
  tintcolor: GLint;

{ ---- Datos ---- }

procedure ClearGroups;
begin
  Groups := nil;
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

function GroupOf(const picked: TPicked): integer;
begin
  Result := city.IPL[picked.ipl].InstObjects[picked.item].group;
  if Result > Length(Groups) then
    Result := 0;
end;

procedure CountGroups(selection: TStrings);
var
  i, L, id, last, which: integer;
  picked: TPicked;
begin
  last       := 0;
  pickedfree := 0;
  for i := 0 to High(Groups) do
  begin
    Groups[i].count  := 0;
    Groups[i].picked := 0;
  end;
  if city = nil then
    exit;
  L := High(city.IPL);   // los creados van todos en el ultimo
  if (L >= 0) and (Length(Groups) > 0) then
    for i := 0 to High(city.IPL[L].InstObjects) do
      with city.IPL[L].InstObjects[i] do
        if (group > 0) and (group <= Length(Groups)) and added and (deleted = False) then
          Inc(Groups[group - 1].count);
  for i := 0 to selection.Count - 1 do
    if ReadPicked(selection[i], picked) then
    begin
      id := GroupOf(picked);
      if id <> 0 then
      begin
        Inc(Groups[id - 1].picked);
        continue;
      end;
      which := city.IPL[picked.ipl].InstObjects[picked.item].prefab;
      if (which = 0) or (which <> last) then
        Inc(pickedfree);
      last := which;
    end;
end;

function LiveGroup(id: integer): boolean;
begin
  Result := (id > 0) and (id <= Length(Groups)) and (Groups[id - 1].count > 0);
end;

function GroupName(id: integer; out color: longword): string;
begin
  Result := '';
  color  := 0;
  if LiveGroup(id) = False then
    exit;
  Result := Groups[id - 1].name;
  color  := Groups[id - 1].color;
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
        if ReadPicked(line, picked) and (add or (GroupOf(picked) <> which)) then
        begin
          list.Add(line);
          known.Add(line);
        end;
      end;
    L := High(city.IPL);
    if add then
      for i := 0 to High(city.IPL[L].InstObjects) do
        with city.IPL[L].InstObjects[i] do
          if (group = which) and added and (deleted = False) then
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

{ ---- Agrupar ---- }

function GroupAction(out id: integer): TGroupAction;
var
  i, n: integer;
begin
  id := 0;
  n  := 0;
  for i := 0 to High(Groups) do
    if Groups[i].picked > 0 then
    begin
      Inc(n);
      id := i + 1;
    end;
  if n > 1 then
    Result := gaGroup       // de varios grupos: uno nuevo con todos
  else if n = 0 then
  begin
    Result := gaNone;
    if pickedfree > 1 then
      Result := gaGroup;
  end
  else if pickedfree > 0 then
    Result := gaAdd
  else if Groups[id - 1].picked = Groups[id - 1].count then
    Result := gaUngroup
  else
    Result := gaRemove;
end;

// Pone en ese grupo lo seleccionado, como un paso de deshacer. Devuelve cuantos cambian.
function PutInGroup(id: integer): integer;
var
  i: integer;
  picked: TPicked;
begin
  Result := 0;
  GtaEditor.makeundogroup;
  for i := 0 to GtaEditor.lb_selection.Items.Count - 1 do
    if ReadPicked(GtaEditor.lb_selection.Items[i], picked) and (GroupOf(picked) <> id) then
    begin
      GtaEditor.makeundo(picked.ipl, picked.item, 1, 'edited');
      city.IPL[picked.ipl].InstObjects[picked.item].group := id;
      Inc(Result);
    end;
  GtaEditor.makeundogroup;
  GtaEditor.mapedited;
  CountGroups(GtaEditor.lb_selection.Items);
end;

procedure GroupSelection;
var
  id, count: integer;
  action: TGroupAction;
  name: string;
begin
  CountGroups(GtaEditor.lb_selection.Items);
  action := GroupAction(id);
  if PieceSelected and (action in [gaRemove, gaAdd]) then
  begin
    ShowToast('A prefab goes in a group as a whole');
    exit;
  end;
  name   := '';
  if id > 0 then
    name := Groups[id - 1].name;
  case action of
    gaNone:
      if (pickedfree = 0) and (GtaEditor.lb_selection.Items.Count > 0) then
        ShowToast('Only for created objects, not the original map')
      else
        ShowToast('Select several objects to group them');
    gaGroup:
    begin
      name := FreeName('Group', 1, True);
      FreeUp(name);
      id    := AddGroup(name, NextColor);
      count := PutInGroup(id);
      ShowToast(Format('%s: %d objects', [name, count]));
    end;
    gaAdd:
    begin
      count := PutInGroup(id);
      ShowToast(Format('%d added to %s', [count, name]));
    end;
    gaRemove:
    begin
      count := PutInGroup(0);
      ShowToast(Format('%d removed from %s', [count, name]));
    end;
    gaUngroup:
    begin
      PutInGroup(0);
      ShowToast('Ungrouped: ' + name);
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
      if (group = which) and added and (deleted = False) then
      begin
        GtaEditor.makeundo(L, i, 1, 'edited');
        group := 0;
      end;
  GtaEditor.makeundogroup;
  GtaEditor.mapedited;
  CountGroups(GtaEditor.lb_selection.Items);
  ShowToast('Ungrouped: ' + Groups[which - 1].name);
end;

{ ---- Codigo ---- }

function Described(const group: TGroup): string;
begin
  Result := group.name + ' #' + IntToHex(group.color, 6);
end;

function GroupTag(inst: TINST): string;
begin
  Result := '';
  if (inst.group > 0) and (inst.group <= Length(Groups)) then
    Result := TAG_START + Described(Groups[inst.group - 1]) + ']';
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
  inst.group := i;
  text := TrimRight(Copy(text, 1, start - 1));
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

  procedure DrawObject(inst: TINST; strength: single);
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
    color := Groups[inst.group - 1].color;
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
    i: integer;
  begin
    for i := 0 to High(city.IPL[L].InstObjects) do
      with city.IPL[L].InstObjects[i] do
      begin
        if (group = 0) or (group > Length(Groups)) or deleted or (added = False) or (visibility = False) then
          continue;
        if (group = hovered) <> onlyhovered then
          continue;
        // lo seleccionado ya se ve en rojo
        if (onlyhovered = False) and (selection_now.IndexOf(Format('%d %d', [L, i])) <> -1) then
          continue;
        DrawObject(city.IPL[L].InstObjects[i], strength);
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
      Result := Format('%d objects  '#$C2#$B7'  %s', [count, name]);
      if count = 1 then
        Result := '1 object  '#$C2#$B7'  ' + name;
    end
    else if UTF8Length(name) > SHOWN_NAME then
      Result := TrimRight(UTF8Copy(name, 1, SHOWN_NAME - 1)) + #$E2#$80#$A6;
  end;
end;

procedure DrawGroupChain(vieww, viewh: integer);
var
  free, onbutton: boolean;
  alpha: single;
  live: array of integer;
  i, n, fit, room, middle, step_, x, y: integer;
  r: double;
  pt: TPoint;
begin
  CountGroups(selection_now);
  SetLength(live, Length(Groups));
  n := 0;
  for i := 0 to High(Groups) do
    if Groups[i].count > 0 then
    begin
      live[n] := i + 1;
      Inc(n);
    end;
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
    rings[i].id := live[scroll + i];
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
    Link(x, buttony + RADIUS, rings[0].y - RADIUS, 2.5);
    glColor4f(0.75, 0.75, 0.75, 1);
    Link(x, buttony + RADIUS - 1, rings[0].y - RADIUS + 1, 1);
  end;
  DrawButton(x, onbutton);
  // los eslabones, primero en oscuro para que se vean sobre cualquier fondo
  for i := 1 to fit - 1 do
  begin
    glColor4f(0.08, 0.09, 0.10, 0.72);
    Link(x, rings[i - 1].y + RADIUS, rings[i].y - RADIUS, 2.5);
    glColor4f(0.75, 0.75, 0.75, 1);
    Link(x, rings[i - 1].y + RADIUS - 1, rings[i].y - RADIUS + 1, 1);
  end;
  for i := 0 to fit - 1 do
    with Groups[rings[i].id - 1] do
    begin
      y := rings[i].y;
      r := RADIUS;
      if rings[i].id = hovered then
        r := RADIUS + 2;
      glColor4f(0.08, 0.09, 0.10, 0.72);
      Disc(x, y, 0, r + 1.5);
      SetColor(color, 1);
      Disc(x, y, r - THICK, r);
      // por dentro: lleno si esta seleccionado entero; un punto, si lo esta en parte
      if picked = count then
        Disc(x, y, 0, r - THICK - 1.5)
      else if picked > 0 then
        Disc(x, y, 0, 2.5);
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
    DrawSide(MAX_SIDES - 1, x - RADIUS - 10, buttony, vieww, viewh, 'All groups', 1);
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
