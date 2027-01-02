{ Ejes de trabajo: un angulo elegido para los ejes, en lugar del del mapa, para construir junto a
  algo que esta en diagonal. No dependen de ningun objeto y se guardan con el mapa.

  Los siguen las flechas, los anillos, Q y E, lo que se pega con Shift, la regla y los pasos del
  panel del objeto. Con un pivote (u_pivot) mandan los suyos mientras lo haya.

  Uso:
    WorkAxes.SetAngles(0, 0, 34.5);                 // y quedan puestos
    WorkAxes.Active := False;                       // los del mapa, sin olvidar el angulo
    if FrameActive then ... FrameAxes ...           // los que valen ahora: del pivote o estos

  AxisPicker es el modo de tomar el angulo de la vista: un clic en un borde de un objeto (se
  resalta el mas cercano) o una linea trazada arrastrando. Se maneja en u_axespanel. }
unit u_workaxes;

{$mode delphi}

interface

uses
  u_lang, Classes, VectorTypes, u_gizmo, u_snap;

type
  TWorkAxes = object
  private
    turned: array[0..2] of single;    // en grados, como los de un objeto
    procedure Put(const axes: TAxes);
  public
    Active: boolean;
    Slope: boolean;                   // casilla: tomar tambien la inclinacion
    procedure Clear;
    procedure SetAngles(x, y, z: double);
    function Angle(k: integer): single;
    function Chosen: boolean;         // se ha elegido algun angulo, este puesto o no
    // Los pone a lo largo de dir. X e Y quedan lo mas cerca posible de los del mapa: dir es uno de los dos.
    procedure Along(const dir: TVec);
    procedure Like(const axes: TAxes);     // como los lados de un objeto
    function Axes: TAxes;
    function Name: string;            // el giro: '34.5' y el signo de grados
    function FileLine: string;        // su linea del archivo .map, o ''
    procedure Read(lines: TStrings);
  end;

  // Una arista de un objeto, en el mapa.
  TEdgeLine = record
    a, b: TVec;
  end;

  TAxisPicker = object
  private
    FActive, FPressed, FFound, FHasEdge: boolean;
    FSpot, FStart: TVec;              // el punto del mapa bajo el raton, y donde se pulso
    FMouse, FFrom: TPoint;            // en pixeles
    FEdge: TEdgeLine;
    FEyes: TSnapper;                  // lee los triangulos
    FEdges: array of TEdgeLine;       // las del objeto FOf
    FOf: TMapItem;
    FPrint: array[0..7] of single;    // como estaba al leerlas
    procedure ReadEdges(const item: TMapItem);
    procedure FindEdge(const item: TMapItem);
    function Drawing: boolean;        // se esta trazando una linea
  public
    procedure Start;
    procedure Cancel;
    procedure Press(x, y: integer);
    procedure Release;
    procedure LetGo;           // suelta la linea a medias, sin usarla
    procedure Draw;                   // en cada imagen, con la escena ya dibujada
    property Active: boolean read FActive;
    property Pulling: boolean read Drawing;
  end;

var
  WorkAxes: TWorkAxes;
  AxisPicker: TAxisPicker;

// Los ejes que valen ahora, si no son los del mapa.
function FrameActive: boolean;
function FrameAxes: TAxes;
// De una medida por esos ejes a una del mapa.
function FrameToMap(const v: TVec): TVec;

implementation

uses
  Windows, SysUtils, Types, Math, Controls, OpenGL12, u_edit, u_gllabel, u_overlay, u_pivot, u_Objects;

const
  LINE_START  = '// map axes: ';
  LINE_OFF    = ' off';
  DRAG_PIXELS = 6;       // menos es un clic
  SHORTEST    = 0.05;    // en horizontal; menos no da una direccion
  STEEPEST    = 0.87;    // aristas casi verticales: tampoco
  SAME_PLANE  = 0.9995;  // coseno entre dos caras que son la misma
  LIFT        = 0.004;   // hacia la camara, para que las lineas no se hundan en las paredes

function Plus(const a, b: TVec; s: double): TVec;   // a + b * s
var
  k: integer;
begin
  for k := 0 to 2 do
    Result[k] := a[k] + b[k] * s;
end;

function Dot(const a, b: TVec): double;
begin
  Result := a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
end;

function FrameActive: boolean;
begin
  Result := WorkAxes.Active or Pivot.Active;
end;

function FrameAxes: TAxes;
begin
  if Pivot.Active then
    Result := Pivot.Axes
  else
    Result := WorkAxes.Axes;
end;

function FrameToMap(const v: TVec): TVec;
var
  sides: TAxes;
  k: integer;
begin
  Result := v;
  if FrameActive = False then
    exit;
  sides := FrameAxes;
  for k := 0 to 2 do
    Result[k] := sides[0][k] * v[0] + sides[1][k] * v[1] + sides[2][k] * v[2];
end;

{ ---- TWorkAxes ---- }

procedure TWorkAxes.Clear;
begin
  Active := False;
  FillChar(turned, SizeOf(turned), 0);
end;

// Entre -180 y 180, con los decimales que se guardan.
function Tidy(value: double): single;
begin
  value  := value - 360 * Round(value / 360);
  Result := Round(value * 1E4) / 1E4;
  if Result = 0 then
    Result := 0;   // sin signo
end;

procedure TWorkAxes.SetAngles(x, y, z: double);
begin
  turned[0] := Tidy(x);
  turned[1] := Tidy(y);
  turned[2] := Tidy(z);
  Active    := True;
end;

function TWorkAxes.Angle(k: integer): single;
begin
  Result := turned[k];
end;

function TWorkAxes.Chosen: boolean;
begin
  Result := (turned[0] <> 0) or (turned[1] <> 0) or (turned[2] <> 0);
end;

procedure TWorkAxes.Put(const axes: TAxes);
var
  x, y, z: single;
begin
  x := 0;
  y := 0;
  z := 0;
  if Slope then
    AnglesOf(axes, x, y, z)
  else
    z := RadToDeg(ArcTan2(axes[0][1], axes[0][0]));
  // las medidas de un modelo no son exactas: 34.5008 es 34.5
  if Abs(z - Round(z * 10) / 10) < 0.003 then
    z := Round(z * 10) / 10;
  SetAngles(x, y, z);
end;

procedure TWorkAxes.Like(const axes: TAxes);
var
  heading: double;
  quarters, i: integer;
  sides, old: TAxes;
begin
  // cuartos de vuelta hasta que X queda a menos de 45 grados de la del mapa
  heading  := RadToDeg(ArcTan2(axes[0][1], axes[0][0]));
  quarters := Round(heading / 90);
  sides    := axes;
  for i := 1 to ((quarters mod 4) + 4) mod 4 do
  begin
    old := sides;
    sides[0] := Plus(old[1], old[1], -2);
    sides[1] := old[0];
  end;
  Put(sides);
end;

procedure TWorkAxes.Along(const dir: TVec);
var
  sides: TAxes;
  flat, len: double;
begin
  flat := Sqrt(Sqr(dir[0]) + Sqr(dir[1]));
  len  := Sqrt(Dot(dir, dir));
  if flat < 1E-9 then
    exit;
  FillChar(sides, SizeOf(sides), 0);
  sides[0] := Plus(sides[0], dir, 1 / len);
  sides[1][0] := -dir[1] / flat;
  sides[1][1] := dir[0] / flat;
  sides[2][0] := -sides[0][2] * sides[1][1];
  sides[2][1] := sides[0][2] * sides[1][0];
  sides[2][2] := flat / len;
  Like(sides);
end;

function TWorkAxes.Axes: TAxes;
var
  i, k: integer;
begin
  Result := AxesOf(turned[0], turned[1], turned[2]);
  // recto tiene que ser recto
  for i := 0 to 2 do
    for k := 0 to 2 do
      if Abs(Result[i][k]) < 1E-9 then
        Result[i][k] := 0
      else if Abs(Result[i][k]) > 1 - 1E-12 then
        Result[i][k] := Sign(Result[i][k]);
end;

function Dots: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator  := '.';
  Result.ThousandSeparator := #0;
end;

function TWorkAxes.Name: string;
begin
  Result := FormatFloat('0.##', turned[2], Dots) + #$C2#$B0;
end;

function TWorkAxes.FileLine: string;
begin
  Result := '';
  if (Active = False) and (Chosen = False) then
    exit;
  Result := LINE_START + Format('%.4f, %.4f, %.4f', [turned[0], turned[1], turned[2]], Dots);
  if Active = False then
    Result := Result + LINE_OFF;
  Result := Result + LineEnding;
end;

procedure TWorkAxes.Read(lines: TStrings);
var
  i: integer;
  v: array[0..2] of double;
begin
  Clear;
  for i := 0 to lines.Count - 1 do
    if Copy(lines[i], 1, 2) <> '//' then
      break    // van al principio, con los datos del mapa
    else if Copy(lines[i], 1, Length(LINE_START)) = LINE_START then
    begin
      if ReadNumbers(Copy(lines[i], Length(LINE_START) + 1, MaxInt), v) < 3 then
        exit;
      SetAngles(v[0], v[1], v[2]);
      Active := Copy(TrimRight(lines[i]), Length(TrimRight(lines[i])) - Length(LINE_OFF) + 1, MaxInt) <> LINE_OFF;
      exit;
    end;
end;

{ ---- TAxisPicker ---- }

procedure TAxisPicker.Start;
begin
  FActive  := True;
  FPressed := False;
  FFound   := False;
  FHasEdge := False;
end;

procedure TAxisPicker.Cancel;
begin
  FActive  := False;
  FPressed := False;
  FEdges   := nil;
  FOf.ipl  := -1;
end;

function TAxisPicker.Drawing: boolean;
begin
  Result := FPressed and ((Abs(FMouse.X - FFrom.X) > DRAG_PIXELS) or (Abs(FMouse.Y - FFrom.Y) > DRAG_PIXELS));
end;

type
  TSide = record
    a, b: TVector3f;
    normal: TVec;
  end;
  PSide = ^TSide;

function ComparePoints(const a, b: TVector3f): integer;
var
  k: integer;
begin
  Result := 0;
  for k := 0 to 2 do
    if a[k] <> b[k] then
      exit(IfThen(a[k] < b[k], -1, 1));
end;

function BySide(first, second: pointer): integer;
begin
  Result := ComparePoints(PSide(first).a, PSide(second).a);
  if Result = 0 then
    Result := ComparePoints(PSide(first).b, PSide(second).b);
end;

// Las aristas de un objeto que sirven: sin las que solo parten una cara plana ni las verticales.
procedure TAxisPicker.ReadEdges(const item: TMapItem);
var
  target: TSnapTarget;
  sides: array of TSide;
  order: TFPList;
  e1, e2, n: TVec;
  i, k, j, first, last, count: integer;
  len, flat: double;
  single_: boolean;
  print: array[0..7] of single;
begin
  with city.IPL[item.ipl].InstObjects[item.item] do
  begin
    for k := 0 to 2 do
      print[k] := Location[k];
    print[3] := rx;
    print[4] := ry;
    print[5] := rz;
    print[6] := rw;
    print[7] := LoadedModelIndex;
  end;
  if (FOf.ipl = item.ipl) and (FOf.item = item.item) and CompareMem(@print, @FPrint, SizeOf(print)) then
    exit;
  FOf    := item;
  Move(print, FPrint, SizeOf(print));
  FEdges := nil;
  FEyes.WantAll := True;
  if FEyes.Triangles(item.ipl, item.item, target) = False then
    exit;

  SetLength(sides, 3 * Length(target.faces));
  order := TFPList.Create;
  try
    order.Capacity := Length(sides);
    for i := 0 to High(target.faces) do
      with target.faces[i] do
      begin
        for k := 0 to 2 do
        begin
          e1[k] := p[1][k] - p[0][k];
          e2[k] := p[2][k] - p[0][k];
        end;
        n[0] := e1[1] * e2[2] - e1[2] * e2[1];
        n[1] := e1[2] * e2[0] - e1[0] * e2[2];
        n[2] := e1[0] * e2[1] - e1[1] * e2[0];
        len  := Max(1E-12, Sqrt(Dot(n, n)));
        for k := 0 to 2 do
          n[k] := n[k] / len;
        for k := 0 to 2 do
          with sides[3 * i + k] do
          begin
            j := (k + 1) mod 3;
            if ComparePoints(p[k], p[j]) < 0 then
            begin
              a := p[k];
              b := p[j];
            end
            else
            begin
              a := p[j];
              b := p[k];
            end;
            normal := n;
            order.Add(@sides[3 * i + k]);
          end;
      end;
    order.Sort(BySide);

    SetLength(FEdges, order.Count);
    count := 0;
    first := 0;
    while first < order.Count do
    begin
      last    := first + 1;
      single_ := True;   // si hay dos caras, no son la misma
      while (last < order.Count) and (BySide(order[first], order[last]) = 0) do
      begin
        if Abs(Dot(PSide(order[first]).normal, PSide(order[last]).normal)) > SAME_PLANE then
          single_ := False;
        Inc(last);
      end;
      for k := 0 to 2 do
      begin
        FEdges[count].a[k] := PSide(order[first]).a[k];
        FEdges[count].b[k] := PSide(order[first]).b[k];
      end;
      e1   := Plus(FEdges[count].b, FEdges[count].a, -1);
      len  := Sqrt(Dot(e1, e1));
      flat := Sqrt(Sqr(e1[0]) + Sqr(e1[1]));
      if single_ and (flat > SHORTEST) and (Abs(e1[2]) < STEEPEST * len) then
        Inc(count);
      first := last;
    end;
    SetLength(FEdges, count);
  finally
    order.Free;
  end;
end;

// La mas cercana a FSpot.
procedure TAxisPicker.FindEdge(const item: TMapItem);
var
  i: integer;
  d, best, t: double;
  way, off: TVec;
begin
  FHasEdge := False;
  if (FFound = False) or (GtaEditor.objectexists(item.ipl, item.item) = False) then
    exit;
  ReadEdges(item);
  best := MaxDouble;
  for i := 0 to High(FEdges) do
  begin
    way := Plus(FEdges[i].b, FEdges[i].a, -1);
    off := Plus(FSpot, FEdges[i].a, -1);
    t   := EnsureRange(Dot(off, way) / Dot(way, way), 0, 1);
    off := Plus(off, way, -t);
    d   := Dot(off, off);
    if d < best then
    begin
      best     := d;
      FEdge    := FEdges[i];
      FHasEdge := True;
    end;
  end;
end;

procedure TAxisPicker.Press(x, y: integer);
var
  picked: longword;
  item: TMapItem;
begin
  if (FActive = False) or (FFound = False) then
    exit;
  // lo que se sabe del objeto bajo el raton puede ser de hace un momento
  picked    := GtaEditor.pickobject(x, y);
  item.ipl  := loword(picked);
  item.item := hiword(picked);
  FindEdge(item);
  FPressed := True;
  FStart   := FSpot;
  FFrom    := Classes.Point(x, y);
  FMouse   := FFrom;
end;

procedure TAxisPicker.LetGo;
begin
  FPressed := False;
end;

procedure TAxisPicker.Release;
var
  way: TVec;
  line: boolean;
begin
  if (FActive = False) or (FPressed = False) then
    exit;
  line     := Drawing;
  FPressed := False;
  if line then
    way := Plus(FSpot, FStart, -1)
  else if FHasEdge then
    way := Plus(FEdge.b, FEdge.a, -1)
  else
  begin
    ShowToast(Tr('There is no edge here. Drag to draw a line instead'));
    exit;
  end;
  if Sqrt(Sqr(way[0]) + Sqr(way[1])) < SHORTEST then
  begin
    ShowToast(Tr('That line is too short, or goes straight up'));
    exit;
  end;
  Pivot.Clear;    // si no, seguirian mandando los suyos
  WorkAxes.Along(way);
  Cancel;
  ShowToast(Tr('Axes turned to ') + WorkAxes.Name);
end;

procedure TAxisPicker.Draw;
var
  p: TPoint;
  proj, modl: TMatrix4d;
  viewport: TVector4i;
  way, eye, at: TVec;
  depth: single;
  reach: double;
  y, k: integer;
  item: TMapItem;
  tried: TWorkAxes;
  sides: TAxes;

  // Un poco hacia la camara.
  function Lifted(const p: TVec): TVec;
  begin
    Result := Plus(p, Plus(eye, p, -1), LIFT);
  end;

  procedure Line(const a, b: TVec; red, green, blue: single; width: single);
  var
    c, d: TVec;
  begin
    c := Lifted(a);
    d := Lifted(b);
    glLineWidth(width);
    glColor4f(red, green, blue, 1);
    glBegin(GL_LINES);
    glVertex3dv(@c);
    glVertex3dv(@d);
    glEnd;
  end;

begin
  if FActive = False then
    exit;
  p := GtaEditor.GlPanel.ScreenToClient(Mouse.CursorPos);
  if PtInRect(GtaEditor.GlPanel.ClientRect, p) and (FPressed or
    ((GtaEditor.overlayat(p.X, p.Y) = False) and (HintAt(p.X, p.Y) < 0))) then
  begin
    glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
    glGetDoublev(GL_PROJECTION_MATRIX, @proj);
    glGetIntegerv(GL_VIEWPORT, @viewport);
    y     := viewport[3] - p.Y - 1;
    depth := 1;
    glReadPixels(p.X, y, 1, 1, GL_DEPTH_COMPONENT, GL_FLOAT, @depth);
    if depth < 1 then
    begin
      gluUnProject(p.X + 0.5, y + 0.5, depth, modl, proj, viewport, @FSpot[0], @FSpot[1], @FSpot[2]);
      FMouse := p;
      FFound := True;
    end
    else if FPressed = False then
      FFound := False;    // al trazar una linea vale el ultimo sitio
  end
  else if FPressed = False then
    FFound := False;
  if FPressed = False then
  begin
    item.ipl  := hoveripl;
    item.item := hoveritem;
    FindEdge(item);
  end;
  if (FFound = False) or ((Drawing = False) and (FHasEdge = False)) then
    exit;

  if Drawing then
  begin
    way := Plus(FSpot, FStart, -1);
    at  := FStart;
  end
  else
  begin
    way := Plus(FEdge.b, FEdge.a, -1);
    at  := FSpot;
  end;
  tried := WorkAxes;
  if Sqrt(Sqr(way[0]) + Sqr(way[1])) >= SHORTEST then
    tried.Along(way);
  sides := tried.Axes;
  for k := 0 to 2 do
    eye[k] := Camera.Position[k];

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
  // como quedarian los ejes, con los colores de u_gizmo
  reach := 0.12 * Sqrt(Dot(Plus(eye, at, -1), Plus(eye, at, -1)));
  Line(Plus(at, sides[0], -reach), Plus(at, sides[0], reach), 0.95, 0.25, 0.25, 2);
  Line(Plus(at, sides[1], -reach), Plus(at, sides[1], reach), 0.35, 0.85, 0.3, 2);
  // y de donde salen
  if Drawing then
    Line(FStart, FSpot, 1, 0.85, 0.1, 3)
  else
    Line(FEdge.a, FEdge.b, 1, 0.85, 0.1, 4);
  glPopAttrib;
  DrawLabel(FMouse.X, FMouse.Y + 24, GtaEditor.GlPanel.Width, GtaEditor.GlPanel.Height, Tr('Axes at ') + tried.Name);
end;

initialization
  AxisPicker.Cancel;

end.
