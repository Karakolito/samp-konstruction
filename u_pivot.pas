{ El pivote: un objeto que presta su giro a los ejes. Sirve para trabajar en algo construido
  en diagonal: las flechas, los anillos, Q y E, lo que se pega con Shift y la regla siguen los
  lados de ese objeto en lugar de los del mapa.

  Puede ser cualquiera, tambien uno del mapa del juego, y no hace falta que este seleccionado.
  No se guarda con el mapa. Borrado no cuenta, pero si se deshace vuelve a ser el pivote.

  Uso:
    Pivot.Put(ipl, objeto);  Pivot.Clear;
    if Pivot.Active then ... Pivot.Axes, Pivot.Place ...
    Pivot.Draw;              // con la escena ya dibujada

  A u_gizmo se los pasa TGtaEditor.axisready, y u_snap y u_ruler los toman de el. Para un angulo
  que no sea el de un objeto, u_workaxes. }
unit u_pivot;

{$mode delphi}

interface

uses
  VectorTypes, u_gizmo, u_snap, u_Objects;

const
  PIVOT_COLOR = $001A8CFF;   // BGR: el naranja de Draw, para los controles

type
  TPivot = object
  private
    item: TMapItem;
    inst: TINST;       // para saber si en ese sitio sigue el mismo; puede no existir ya
  public
    Around: boolean;   // casilla "Turn around the pivot": si no, cada giro es en el sitio
    procedure Put(ipl, index: integer);
    procedure Clear;
    function Active: boolean;
    function IsPivot(ipl, index: integer): boolean;
    // Sus lados en el mapa. El mas vertical es siempre Z y apunta hacia arriba, aunque el
    // objeto este tumbado.
    function Axes: TAxes;
    function Place: TVec;
    procedure GoThere;     // lleva la camara hasta el
    function Name: string;
    procedure Draw;    // su caja, en naranja
  end;

var
  Pivot: TPivot;

// Los mismos lados, llamando Z al mas vertical y hacia arriba.
function UprightAxes(own: TAxes): TAxes;

implementation

uses
  SysUtils, Math, OpenGL12, u_edit, u_axisspot, u_objfinder;

procedure TPivot.Put(ipl, index: integer);
begin
  if GtaEditor.objectexists(ipl, index) = False then
    exit;
  item.ipl  := ipl;
  item.item := index;
  inst      := city.IPL[ipl].InstObjects[index];
end;

procedure TPivot.Clear;
begin
  inst := nil;
end;

function TPivot.Active: boolean;
begin
  Result := (inst <> nil) and GtaEditor.objectexists(item.ipl, item.item) and
    (city.IPL[item.ipl].InstObjects[item.item] = inst);
end;

function TPivot.IsPivot(ipl, index: integer): boolean;
begin
  Result := (item.ipl = ipl) and (item.item = index) and Active;
end;

function TPivot.Axes: TAxes;
begin
  Result := UprightAxes(InstAxes(inst));
end;

function UprightAxes(own: TAxes): TAxes;
const
  NOTHING = 1E-6;   // los decimales que sobran de los giros: recto tiene que ser recto
var
  up, i, k: integer;
begin
  up := 2;
  for i := 0 to 1 do
    if abs(own[i][2]) > abs(own[up][2]) + 1E-3 then
      up := i;
  for i := 0 to 2 do
    for k := 0 to 2 do
      if abs(own[i][k]) < NOTHING then
        own[i][k] := 0;
  for k := 0 to 2 do
  begin
    Result[0][k] := own[(up + 1) mod 3][k];
    Result[1][k] := own[(up + 2) mod 3][k];
    Result[2][k] := own[up][k];
    if own[up][2] < 0 then
    begin   // boca abajo: media vuelta sobre X
      Result[1][k] := -Result[1][k];
      Result[2][k] := -Result[2][k];
    end;
  end;
end;

function TPivot.Place: TVec;
var
  k: integer;
begin
  for k := 0 to 2 do
    Result[k] := inst.Location[k];
end;

procedure TPivot.GoThere;
begin
  if Active = False then
    exit;
  if wnd_objfinder = nil then
    wnd_objfinder := Twnd_objfinder.Create(GtaEditor);
  wnd_objfinder.GoToPlaced(item.item, item.ipl);
end;

function TPivot.Name: string;
begin
  Result := GtaEditor.selectionname(1, inst.id);
end;

procedure TPivot.Draw;
var
  center: TVec;
  half: TAxes;
  i, a, b, k: integer;

  procedure Corner(i: integer);
  var
    p: TVec;
    k, j: integer;
  begin
    p := center;
    for j := 0 to 2 do
      for k := 0 to 2 do
        p[k] := p[k] + half[j][k] * IfThen((i shr j) and 1 = 1, 1, -1);
    glVertex3f(p[0], p[1], p[2]);
  end;

begin
  if (Active = False) or (AxisSpot.BoxOf([item], center, half, True) = False) then
    exit;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_DEPTH_TEST);
  glDepthMask(False);
  glDisable(GL_LIGHTING);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_FOG);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glEnable(GL_LINE_SMOOTH);
  glLineWidth(2);
  glColor4f(1, 0.55, 0.1, 0.7);
  glBegin(GL_LINES);
  for i := 0 to 7 do
    for k := 0 to 2 do
    begin   // las aristas: dos esquinas que solo cambian de lado en un eje
      a := i;
      b := i or (1 shl k);
      if a = b then
        continue;
      Corner(a);
      Corner(b);
    end;
  glEnd;
  glPopAttrib;
end;

end.
