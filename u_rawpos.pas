{ Posiciones guardadas del mapa, como las de /rs en SA-MP: x, y, z, angulo y una nota.

  Cada una es un TINST mas, creado, y se elige, se mueve, se copia y se deshace como
  cualquier objeto. Con id SKIN_ID se ve como el personaje 0; con el de un vehiculo e
  rawcar, como ese vehiculo. Al codigo no va con los objetos, sino como una linea:
    x,y,z,angulo ; nota                          la de rawpositions.txt de SA-MP
    modelo,x,y,z,angulo,color1,color2 ; nota     la de sus archivos de vehiculos
  en el .map en comentarios que empiezan por RAW_PREFIX, y en lo exportado en un bloque al
  final. ImportRawPos lee las tres cosas.

  RawPlacer es el modo de colocarlas: el personaje o el vehiculo sigue al raton por el suelo hasta que
  se hace clic. La lista esta en el panel de la camara. }
unit u_rawpos;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Types, Math, Controls, OpenGL12, VectorTypes, u_Objects, u_objfinder;

const
  RAW_PREFIX  = '// raw position: ';

type
  TRawPlacer = class
  private
    FActive, FOnView: boolean;
    FGhost: TModelPreview;
    FTurn: integer;          // lo girado con Q y E
    FModel: integer;         // SKIN_ID o el vehiculo que se coloca
    FPlace: TVector3f;
    function Heading: single;
  public
    Vehicle: integer;                    // el ultimo elegido
    constructor Create;
    procedure Start(model: integer);     // SKIN_ID o un vehiculo
    procedure Cancel;
    procedure Turn(angle: integer);
    procedure Draw;                      // en cada imagen, con la escena ya dibujada
    procedure Drop(another: boolean);    // clic. another: para colocar mas
    property Active: boolean read FActive;
    property Model: integer read FModel;
  end;

var
  RawPlacer: TRawPlacer;

function IsVehicleId(id: integer): boolean;
function IsRawPos(inst: TINST): boolean;
function RawPosText(inst: TINST; decimals: integer): string;   // la nota, en UTF-8
// Crea las que haya entre esas lineas y devuelve cuantas eran.
function ImportRawPos(lines: TStrings): integer;

implementation

uses
  u_edit, u_gllabel, u_materials, u_objprops;

const
  STANDING = 1.0;    // de los pies al centro del personaje, que es lo que se guarda
  FIRST_VEHICLE = 411;   // el que sale elegido la primera vez
  IN_THE_AIR = 10;   // distancia a la que queda si no hay nada bajo el raton

function IsRawPos(inst: TINST): boolean;
begin
  Result := inst.added and ((inst.id = SKIN_ID) or inst.rawcar);
end;

function IsVehicleId(id: integer): boolean;
begin
  Result := (id >= 400) and (id <= 611);
end;

function RawPosText(inst: TINST; decimals: integer): string;
var
  angle: double;
begin
  DecimalSeparator := '.';
  angle := inst.ruz - 360 * Floor(inst.ruz / 360);
  if angle > 359.99999 then
    angle := 0;
  Result := Format('%.*f,%.*f,%.*f,%.*f', [decimals, inst.Location[0], decimals, inst.Location[1],
    decimals, inst.Location[2], decimals, angle]);
  if inst.id <> SKIN_ID then
    Result := Format('%d,%s,%d,%d', [inst.id, Result, inst.carcolor1, inst.carcolor2]);
  Result := TrimRight(Result + ' ; ' + inst.note);
end;

// Exige los cuatro numeros con decimales y el punto y coma: nada de Pawn se escribe asi.
// Los colores solo valen si es un vehiculo; si no, model es SKIN_ID.
function ReadRawPos(line: string; out model: integer; out values: array of double; out color1, color2: integer;
  out note: string): boolean;
var
  i, gap, code: integer;
  part: string;
begin
  Result := False;
  model  := SKIN_ID;
  color1 := -1;
  color2 := -1;
  line   := Trim(line);
  if Pos(Trim(RAW_PREFIX), line) = 1 then
    line := Trim(Copy(line, Length(Trim(RAW_PREFIX)) + 1, MaxInt));
  gap := Pos(';', line);
  if gap = 0 then
    exit;
  note := Trim(Copy(line, gap + 1, MaxInt));
  line := Copy(line, 1, gap - 1);

  // siete numeros: el primero y los dos ultimos son enteros
  if Length(line) - Length(StringReplace(line, ',', '', [rfReplaceAll])) = 6 then
  begin
    gap   := Pos(',', line);
    model := StrToIntDef(Trim(Copy(line, 1, gap - 1)), -1);
    line  := Copy(line, gap + 1, MaxInt);
    if IsVehicleId(model) = False then
      exit;
    gap    := LastDelimiter(',', line);
    color2 := StrToIntDef(Trim(Copy(line, gap + 1, MaxInt)), -2);
    line   := Copy(line, 1, gap - 1);
    gap    := LastDelimiter(',', line);
    color1 := StrToIntDef(Trim(Copy(line, gap + 1, MaxInt)), -2);
    line   := Copy(line, 1, gap - 1);
    if (color1 = -2) or (color2 = -2) then
      exit;
    // un color que el juego no tiene: al azar
    if (color1 < 0) or (color1 > 255) then
      color1 := -1;
    if (color2 < 0) or (color2 > 255) then
      color2 := -1;
  end;

  for i := 0 to 3 do
  begin
    gap := Pos(',', line);
    if (gap = 0) <> (i = 3) then
      exit;
    if gap = 0 then
      gap := Length(line) + 1;
    part := Trim(Copy(line, 1, gap - 1));
    line := Copy(line, gap + 1, MaxInt);
    if Pos('.', part) = 0 then
      exit;
    Val(part, values[i], code);
    if code <> 0 then
      exit;
  end;
  Result := True;
end;

function ImportRawPos(lines: TStrings): integer;
var
  i, L, model, color1, color2: integer;
  values: array[0..3] of double;
  note: string;
  inst: TINST;
begin
  Result := 0;
  L := High(city.IPL);
  for i := 0 to lines.Count - 1 do
  begin
    if ReadRawPos(lines[i], model, values, color1, color2, note) = False then
      continue;
    inst := TINST.Create;
    inst.id      := model;
    inst.rawcar  := model <> SKIN_ID;
    inst.carcolor1 := color1;
    inst.carcolor2 := color2;
    inst.Name    := 'added object!';
    inst.LoadedModelIndex := -1;
    inst.lod     := -1;
    inst.rootlod := True;
    inst.added   := True;
    inst.Location[0] := values[0];
    inst.Location[1] := values[1];
    inst.Location[2] := values[2];
    inst.SetGTARotation(0, 0, values[3]);
    ReadNote(note, inst);
    inst.isstatic := False;
    SetLength(city.IPL[L].InstObjects, Length(city.IPL[L].InstObjects) + 1);
    city.IPL[L].InstObjects[High(city.IPL[L].InstObjects)] := inst;
    Inc(Result);
  end;
end;

{ ---- TRawPlacer ---- }

constructor TRawPlacer.Create;
begin
  Vehicle := FIRST_VEHICLE;
end;

procedure TRawPlacer.Start(model: integer);
begin
  FModel := model;
  if model <> SKIN_ID then
    Vehicle := model;
  FActive := True;
  FOnView := False;
  FTurn   := 0;
  if FGhost = nil then
    FGhost := TModelPreview.Create;
  if FGhost.ID <> model then
    FGhost.Load(model);
end;

procedure TRawPlacer.Cancel;
begin
  FActive := False;
end;

procedure TRawPlacer.Turn(angle: integer);
begin
  FTurn := (FTurn + angle) mod 360;
end;

// Mira hacia donde mira la camara, mas lo que se haya girado.
function TRawPlacer.Heading: single;
var
  angle: double;
begin
  angle  := RadToDeg(ArcTan2(Camera.Position[0] - Camera.View[0], Camera.View[1] - Camera.Position[1])) + FTurn;
  Result := angle - 360 * Floor(angle / 360);
end;

procedure TRawPlacer.Draw;
var
  mouse_: TPoint;
  proj, modl: TMatrix4d;
  viewport: TVector4i;
  a, b: array[0..2] of double;
  depth: single;
  len: double;
  y, k: integer;
begin
  if FActive = False then
    exit;
  mouse_  := GtaEditor.GlPanel.ScreenToClient(Mouse.CursorPos);
  FOnView := PtInRect(GtaEditor.GlPanel.ClientRect, mouse_) and (GtaEditor.overlayat(mouse_.X, mouse_.Y) = False);
  if FOnView = False then
    exit;

  glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
  glGetDoublev(GL_PROJECTION_MATRIX, @proj);
  glGetIntegerv(GL_VIEWPORT, @viewport);
  y     := viewport[3] - mouse_.Y - 1;
  depth := 1;
  glReadPixels(mouse_.X, y, 1, 1, GL_DEPTH_COMPONENT, GL_FLOAT, @depth);
  gluUnProject(mouse_.X, y, depth, modl, proj, viewport, @a[0], @a[1], @a[2]);
  if depth >= 1 then
  begin
    gluUnProject(mouse_.X, y, 0, modl, proj, viewport, @b[0], @b[1], @b[2]);
    len := Max(0.001, Sqrt(Sqr(a[0] - b[0]) + Sqr(a[1] - b[1]) + Sqr(a[2] - b[2])));
    for k := 0 to 2 do
      a[k] := b[k] + (a[k] - b[k]) / len * IN_THE_AIR;
  end;
  for k := 0 to 2 do
    FPlace[k] := a[k];
  if (FModel <> SKIN_ID) and (FGhost.ID = FModel) then
    FPlace[2] := FPlace[2] - FGhost.BoxMin[2]    // las ruedas en el suelo
  else
    FPlace[2] := FPlace[2] + STANDING;

  glPushMatrix;
  glTranslatef(FPlace[0], FPlace[1], FPlace[2]);
  glRotatef(Heading, 0, 0, 1);
  if FGhost.ID = FModel then
    FGhost.DrawInScene(nil, GtaEditor.Trackbar_322.Position / 255);
  glPopMatrix;
end;

procedure TRawPlacer.Drop(another: boolean);
var
  angle: single;
begin
  if (FActive = False) or (FOnView = False) then
    exit;
  angle := Heading;
  GtaEditor.insertobject(FModel, FPlace[0], FPlace[1], FPlace[2]);
  city.IPL[selipl].InstObjects[selitem].rawcar := FModel <> SKIN_ID;
  city.IPL[selipl].InstObjects[selitem].SetGTARotation(0, 0, angle);
  GtaEditor.makeundogroup;
  GtaEditor.refreshselectedobjectineditors;
  ShowToast(Tr('Raw position placed'));
  if another then
    exit;
  FActive := False;
  GtaEditor.updateicons;    // con el objeto elegido, el cuadro sobre el que sale la nota
  if wnd_objnote = nil then
    wnd_objnote := Twnd_objnote.Create(GtaEditor);
  wnd_objnote.HidePanel;
  wnd_objnote.Open;
  wnd_objnote.BackToCamera := True;
end;

initialization
  RawPlacer := TRawPlacer.Create;

finalization
  RawPlacer.Free;   // el modelo se va con la ventana

end.
