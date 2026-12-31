// Written by KCow (Alastair Burr) as part of moomapper.

unit RenderWareDFF;

interface

uses
  Classes, Controls, Dialogs,
  ExtCtrls, Forms, Graphics, Messages, OpenGL12, rwtxd, StdCtrls, SysUtils, vectortypes, Windows, u_modelanim;

const
  // sections
  rwDATA      = 1;
  rwSTRING    = 2;
  rwEXTENSION = 3;
  rwTEXTURE   = 6;
  rwMATERIALLIST = 8;
  rwMATERIAL  = 7;
  rwFRAMELIST = 14;
  rwGEOMETRY  = 15;
  rwCLUMP     = 16;
  rwATOMIC    = 20;
  rwGEOMETRYLIST = 26;
  rwAnimPlugin = 286;
  rwMATERIALEFFECTS = 288; // xvehicleenv128
  rwMATERIALSPLIT = 1294; // bin mesh plg
  rwFRAME     = $253F2FE;
  nvcolors    = $253F2F9;

  // constants for geometry data
  rwOBJECT_VERTEX_TRISTRIP = $1;
  rwOBJECT_VERTEX_POSITIONS = $2;
  rwOBJECT_VERTEX_UV     = $4;
  rwOBJECT_VERTEX_COLOR  = $8;
  rwOBJECT_VERTEX_NORMAL = $10;
  rwOBJECT_VERTEX_LIGHT  = $20;
  rwOBJECT_VERTEX_MODULATE = $40;
  rwOBJECT_VERTEX_TEXTURED = $80;

  // rockstar north extensions
  rnmultitexturespeca = $253F2F6;
  col3                = $253F2FA;
  particles           = $253F2F8;


type
  TVector3i = array [0..2] of longint;
  //  TVector3f = array [0..2] of Single;
  //TMatrix3f = array [0..2] of TVector3f;
  TMatrix3f = array [0..2, 0..2] of single;//TVector3f;

  TMatrix4f = vectortypes.TMatrix4f;

  // big part collision info here is based on research of Steve M and Kam.
  TVector3W = array [0..2] of word; // float:= vector[n] / 128;

  Tcollbox = packed record
    box_min, box_max: TVector3f;
  end;

  Tcollsphere = packed record
    sphere_center:      TVector3f;
    sphere_radius:      single;
    SurfaceA, SurfaceB: word;
  end; // 40 bytes needed

  Tcolface = packed record
    A, B, C: word;
    SurfaceA, SurfaceB: word;
	end;

	Tcollisionmodel = packed record
    col3: array[0..3] of char;
    size: longword;
    Name: array[0..23] of char;
    box_min, box_max, sphere_center: TVector3f;
    sphere_radius: single;
		Spherec: byte;
		a: array[0..3] of byte; // wtf.
    ColFacec,
    LW12,
    OFSspheres,
    LW0_0,
    LW0_1,
    OFS_VERT,
    OFS_Faces,
    LW0_2,
    ShadowFacec,
    OFSShadowvert,
    OFSShadowFace: longword;

    Dspheres: array of Tcollsphere;

    // collision mesh
    ColVerts: array of TVector3W;
    ColFaces: array of Tcolface;

    ColShadeVerts: array of TVector3W;
    ColShadeFaces: array of Tcolface;

  end; // 120 bytes

  TDFFFace = record
    V2: word;
    V1: word;
    material: word;
    V3: word;
  end;

  TDFFUV = record
    U, V: single;
  end;

  TDFFUVMAP = array of TDFFUV;

  TDFFFrame = record
    Name: string;

    matrix4: TMatrix4f;

    Matrix: TMatrix3f;
    Coord:  TVector3f;

    Parent: longint;
    Other1, Other2: word;
    internaldata: pointer; // used by GGMM
  end;

  // data parts

  TDFFDataClump = record
    ObjectCount: longword;
  end;

  TDFFDataFrameList = record
    FrameCount: longword;
    Frame:      array of TDFFFrame;
  end;

  TDFFDataGeometryList = record
    GeometryCount: longword;
  end;

  TDFFDataAtomic = record
    FrameNum:    longword;
    GeometryNum: longword;
    Other1:      longword; //D: 5
    Other2:      longword; //D: 0
  end;

  TDFFHeaderDataGeometry = record
    Flags: word;
    UVmaps, unknown: byte;

    TriangleCount: longword;
    VertexCount:   longword;
    MorphCount:    longword; // was OtherCount
  end;

  TDFFLightHeaderDataGeometry = record
    Ambient:  single;
    Diffuse:  single;
    Specular: single;
  end;

  TDFFDataGeometryBoundingSphere = record
    boundingsphere: TVector3f;
    BoundingRadius: single;
    Other1, Other2: longword; //D: 1
  end;

  TDFFDataGeometry = record
    Header: TDFFHeaderDataGeometry;

    LightHeader: TDFFLightHeaderDataGeometry;

    VertexColors: array of longword;
    NightColors: array of longword;

    UVmaps: array of TDFFUVMAP;

    Face: array of TDFFFace;

    BoundingSphere: TDFFDataGeometryBoundingSphere;

    Vertex: array of TVector3f;

    Normal: array of TVector3f;
  end;

  TDFFDataMaterialList = record
    MaterialCount: longword;
    Other: longword; //D: FF
  end;

  TDFFColor = packed array[0..4] of byte;

  TDFFDataMaterial = packed record
    Other1: longword; //D: 0 // alpha params?
    Color:  TDFFColor;
    Other3: longword;
    TextureCount: longword; //D: 1

    Other5: single; //D: 1.0 // shine?
    Other6: single;          // size?
    Other7: single; //D: 1.0 // opacity?
  end;

  TDFFDataTexture = record
  end;

  // level 5

  TDFFExtensionTexture = record
    Data: array[0..59] of byte;
    x:    array[0..47] of char;
  end;

  TDFFTextureMatPlugin = packed record
    lw2a:  longword;
    lw2b:  longword;
    flags: longword;
    lw0a:  longword;

    stuff:      array[0..31] of byte;
    maptype:    longword; // 16 = san andreas xvehicleenv (second uv map thing), 20 = sphere mapping (like chrome)
    FFFFthing:  longword;
    vehicleenv: array[0..15] of char;
    morestuff:  array[0..300] of byte;

    // no speca:
    //    2
    //    2
    //    0
    //    0
    //    0
    //    0

    // with speca:
    //    2
    //    2
    //    bit flags? (1065353216) (-------- -------- *------- --******)
    //    0
    //    1
    //    6
    //    72           -> some kind of section size indicator, add to position 4 bytes (data seem to belong to this header) and the data size will be at this number + 8
    //    FF FF 03 18
    //    1
    //    4
    //    FF FF 03 18
    //    flags (69894)
    //    2
    //    1
    //    FF FF 03 18
    //    26 bytes text padded with zeroes to 4 byte alignment (xvehicleenv128)
    //    2
    //    4
    //    FF FF 03 18
    //    0
    //    3
    //    0
    //    FF FF 03 18
    //    0

    // ..up to 288 bytes of garbage..
  end;

  TDFFTexture = record
    Data:    TDFFDataTexture;
    Name:    string;
    Desc:    string;
    GotName: boolean;

    // delfi's hack for san andreas reflections
    speca: array[0..255] of char;

    matpluginsize: integer;

    matplugin: TDFFTextureMatPlugin;

    //    Extension: TDFFExtensionTexture;
  end;

  // level 4

  TDFFMaterial = record
    Data:    TDFFDataMaterial;
    _test_Offset: integer;
    Texture: TDFFTexture;
    //Extension: TDFFExtensionMaterial;
  end;

  // level 3

  TDFFHeaderMaterialSplit = record
    TriagleFormat: longword; // 0 = triangles, 1= trianglestrip
    SplitCount:    longword;
    FaceCount:     longword;
  end;

  TDFFSplit = record
    FaceIndex:     longword;
    MaterialIndex: longword;

    Index: array of longword;
  end;

  TDFFMaterialSplit = record
    Header: TDFFHeaderMaterialSplit;
    Split:  array of TDFFSplit;
  end;

  TDFFMaterialList = record
    Data:     TDFFDataMaterialList;
    Material: array of TDFFMaterial;
    MaterialCount: word;
  end;

  // level 2

  Tparticleemitter = packed record
    entrytype: longword;
    Position: TVector3f;
    fuckknows: longword;
    particlenamebufflen: longword;
    particlename: string[24];
  end;


  TDFFGeometry = record
    Data: TDFFDataGeometry;
    MaterialList: TDFFMaterialList;
    MaterialSplit: TDFFMaterialSplit;
    pems: array of Tparticleemitter;
    fades: array of byte;   // por pieza, si algun vertice es transparente: ver SplitFades
  end;

  // level 1

  TDFFFrameList = record
    Data: TDFFDataFrameList;
  end;

  TDFFGeometryList = record
    Data:     TDFFDataGeometryList;
    Geometry: array of TDFFGeometry;
    GeometryCount: longword;
  end;

  TDFFAtomic = record
    Data: TDFFDataAtomic;
    //Extension: TDFFExtensionAtomic;
  end;

  // level 0
  TDFFClump = record
    Data:      TDFFDataClump;
    FrameList: TDFFFrameList;
    GeometryList: TDFFGeometryList;
    Atomic:    array of TDFFAtomic;
	AtomicCount: word;
	col3: TMemorystream;
//    col3:      Tcollisionmodel;
    RadiusSphere: single;
  end;

  // header

  TDFFHeader = record
    Start: longword;
    Back:  longword;

    Tag:  longword;
    Size: longword;
    renderversion: longword;
    //    Data: Word; //D: 784
    //    Version: Word;
  end;

  // Lo que cambia un objeto al dibujar su modelo.
  PMaterialChanges = ^TMaterialChanges;
  TMaterialChanges = record
    textures: array[0..15] of GLuint;   // por index; 0 = la del modelo
    tints: array[0..15] of longword;    // por index, ARGB; 0 = el color del modelo
    texts: longword;                    // un bit por index: es un texto y conserva la luz propia
    marked: integer;                    // index que se resalta, o -1
  end;

  TDffLoader = class
  public
    // Luz propia, de 0 a 255, que se le da con GameLit si viene sin ella; ver FixedLight.
    FixLight: byte;
    Translucent: boolean;   // tiene texturas o vertices transparentes; se sabe al dibujarlo
    TakesLight: boolean;    // tiene piezas sin luz propia, que reciben la de las farolas; tambien al dibujarlo
    Faint: boolean;         // y alguna suya, no de newmaterials, es muy tenue: ver TextureFaint
    // Solo las piezas con algo transparente: para repasarlas cuando las demas ya estan. Hay
    // que elegirlo antes de dibujar, como FixLight.
    OnlyClear: boolean;
  private
    FPose: array of TMatrix4f;
    FSeconds: double;
    FExtraOff: array of boolean;      // por pieza: ver ChooseExtras
    // Listas de dibujado de los objetos con materiales cambiados, una por combinacion.
    FVariants: array of record
      changes: TMaterialChanges;
      highlight: integer;
      night, lit, clear: boolean;
      list: GLuint;
    end;
    FLists: array[boolean, boolean, boolean] of GLuint;   // GameLit, OnlyClear y seleccionado
    procedure DropVariants;
    function Listable: boolean;
    function ListOf(textures: TList; highlight: integer; nightcolors: boolean): GLuint;
    procedure DrawTree(textures: TList; texreportonly: boolean; highlight: integer; nightcolors: boolean; plzdontinstance: boolean);
    function HiddenFrame(in_clump, in_frame: integer): boolean;
    function FirstMaterial(in_clump, geometry: integer): integer;
    function GetNextHeader(Stream: TStream; Level, Parent: longint): TDFFHeader;
    procedure ParseData(Stream: TStream; ParseHeader: TDFFHeader; Parent: longint);
    procedure ParseMaterialSplit(Stream: TStream; ParseHeader: TDFFHeader; Parent: longint);
    procedure ParseHeaders(Stream: TStream; ParseHeader: TDFFHeader; Level, Parent: longint);
    procedure ParseString(Stream: TStream; ParseHeader: TDFFHeader; Level, Parent: longint);
  public
    Clump:     array of TDFFClump;
    FrameUpTo: longint;
    lastofs:   integer;
    loaded:    boolean;
    filenint:  string;
    wheelrenders: boolean;
    used: boolean;
    primcolor: Tcolor;
    seccolor: Tcolor;
    // Animacion: con Moving se dibuja segun el ultimo SetPose; sin el, en reposo.
    Anim: TModelAnim;
    Moving: boolean;
    PoseFrame: longword;         // imagen en la que se calculo
    destructor Destroy; override;
    procedure SetPose(frames: TFrameAnim; seconds: double);   // frames: nil si solo se mueven las texturas
    // De un vehiculo, tras cargarlo: deja a la vista solo las piezas opcionales que pondria el
    // juego. rules: las de vehicles.ide.
    procedure ChooseExtras(rules: longword);
    function HiddenExtra(in_frame: integer): boolean;
    // Donde esta una pieza respecto al modelo.
    function GeometryMatrix(geometry: integer): TMatrix4f;
  public
    changes: PMaterialChanges;   // texturas cambiadas del objeto que se dibuja, o nil
    // Nombres de las texturas de sus materiales; la posicion es el index de SetObjectMaterial.
    procedure ListMaterials(names: TStrings);
    // Dibuja el modelo con esos materiales. Guarda el resultado: repetirlo es inmediato.
    procedure DrawChanged(var own: TMaterialChanges; textures: TList; highlight: integer; nightcolors: boolean);
    procedure ResetClump;
    procedure LoadFromFile(FileName: string);
    procedure LoadFromStream(Stream: TStream);
    procedure DropDL;
    procedure Unload;
    // Deja hecha la lista con la que lo dibuja glDraw, sin dibujarlo.
    procedure Compile(textures: TList; highlight: integer; nightcolors: boolean);

    procedure glDraw(textures: TList; texreportonly: boolean; highlight: integer; nightcolors: boolean; plzdontinstance: boolean);
    procedure glDrawRecurse(in_clump: longword; in_frame: longint; textures: TList; TheParent: boolean; texreportonly: boolean; highlight: integer; nightcolors: boolean; plzdontinstance: boolean);
    procedure renderawheel(parent: string; textures: TList; plzdontinstance: boolean);
  end;

var
  GTA_TEXTURE_MODE: boolean = False;

procedure PrelitLight(level: single);

const
  NO_LIGHT: array[0..3] of GLfloat = (0, 0, 0, 1);

  // Con GameLit, las luces de lo que no tiene luz propia: la ambiental y la del sol.
  GAME_SHADE = GL_LIGHT2;
  GAME_SUN   = GL_LIGHT3;
  GAME_LAMP  = GL_LIGHT4;   // y las tres siguientes: las farolas cercanas (u_lights)

var
  GameLit: boolean = False;                  // se dibuja con la luz del juego (u_gamelight)
  GameAmbient: array[0..3] of GLfloat;       // la que se suma a la propia

// Que se dibuja de los materiales transparentes; hay que elegirlo antes de cada modelo.
//   AlphaSolid       solo lo del todo opaco
//   AlphaAbove(ref)  lo que pasa de esa opacidad, mezclado con lo ya dibujado
const
  // San Andreas recorta los modelos por debajo de esta opacidad, de 0 a 255, salvo los
  // que el .ide marca como transparentes (cristales, rejas...). Solo en el interior 0: ver
  // GameInside, en u_gamelight. Comprobado en gta_sa.exe (0x553AC7).
  ALPHA_CUT = 140;

procedure AlphaSolid;
procedure AlphaAbove(ref: integer);

implementation

uses u_edit;

function min(a, b: single): single;
begin
result:= a;
if b < a then result:= b;
end;

function max(a, b: single): single;
begin
result:= a;
if b > a then result:= b;
end;

function isprim(col: TDFFColor): boolean;
begin
  Result := False;
  if col[0] = 60 then
    if col[1] = 255 then
      if col[2] = 0 then
        if col[3] = 255 then
          Result := True;
end;

function isterc(col: TDFFColor): boolean;
begin
  Result := False;
  if col[0] = 0 then
    if col[1] = 255 then
      if col[2] = 255 then
        Result := True;
end;

function islightcolor(col: TDFFColor): boolean;
begin
  Result := False;
  // for lights alpha is not important at all, just a RGB match is enough
  if col[0] = 255 then
    if col[1] = 175 then
      if col[2] = 0 then
        Result := True; // left front
  if col[0] = 0 then
    if col[1] = 255 then
      if col[2] = 200 then
        Result := True; // right front
  if col[0] = 185 then
    if col[1] = 255 then
      if col[2] = 200 then
        Result := True; // right front (COPCARRU BUG?)
  if col[0] = 255 then
    if col[1] = 0 then
      if col[2] = 175 then
        Result := True; // ?
  if col[0] = 255 then
    if col[1] = 0 then
      if col[2] = 175 then
        if col[3] = 255 then
          Result := True; // ?
end;

function issec(col: TDFFColor): boolean;
begin
  Result := False;
  if col[0] = 255 then
    if col[1] = 0 then
      if col[2] = 175 then
        if col[3] = 255 then
          Result := True;
end;

function GetRWVersion(ver: cardinal): cardinal; // Steve M.
var
  b: byte;
begin
  b      := ver shr 24;
  Result := (3 + b shr 6) shl 16 + ((b shr 2) and $0F) shl 12 + (b and $03) shl 8 + byte(ver shr 16);
end;

function DecompressVector(v: TVector3W): TVector3F; // Steve M.
begin
  Result[0] := (smallint(v[0]) / 128);
  Result[1] := (smallint(v[1]) / 128);
  Result[2] := (smallint(v[2]) / 128);
end;

procedure TDffLoader.ResetClump;
var
  i: integer;
begin
  for i := 0 to High(Clump) do
  begin
    FreeAndNil(Clump[i].col3);
    SetLength(Clump[i].Atomic, 0);
    SetLength(Clump[i].GeometryList.Geometry, 0);
    SetLength(Clump[i].FrameList.Data.Frame, 0);
  end;
  Clump := nil;
end;

procedure TDffLoader.LoadFromStream(Stream: TStream);
var
  MainHeader: TDFFHeader;
begin
  ResetClump;
  MainHeader.Start := 16;
  MainHeader.Tag := 0;
  MainHeader.Size := Stream.Size;
  MainHeader.renderversion := 0;//Data := 0;
  //  MainHeader.Version := 0;
  MainHeader.Back := 0;
  loaded := False;
  wheelrenders:= false;
  FExtraOff := nil;

  ParseHeaders(Stream, MainHeader, 0, 16);
  FreeAndNil(Anim);
  if Stream is TCustomMemoryStream then
    Anim := TModelAnim.Create(TCustomMemoryStream(Stream));
  loaded := True;

  //  lastofs:= stream.position;
end;

procedure TDffLoader.LoadFromFile(FileName: string);
var
  Stream: Tmemorystream;
begin
  Stream   := Tmemorystream.Create;
  filenint := filename;
  stream.loadfromfile(FileName);
  //  application.processmessages;
  LoadFromStream(Stream);
  //  application.processmessages;
  Stream.Free;
end;

procedure TDffLoader.ParseMaterialSplit(Stream: TStream; ParseHeader: TDFFHeader; Parent: longint);
var
  I: longint;
begin
  with Clump[High(Clump)].GeometryList.Geometry[Clump[High(Clump)].GeometryList.GeometryCount - 1].MaterialSplit do
  begin
    // ShowMessage(IntToStr(Stream.Position));
    Stream.Read(Header, SizeOf(Header));

    SetLength(Split, Header.SplitCount);

    for I := 0 to Header.SplitCount - 1 do
    begin
      Stream.Read(Split[I].FaceIndex, 4);
      Stream.Read(Split[I].MaterialIndex, 4);

      SetLength(Split[I].Index, Split[I].FaceIndex);
      Stream.Read(Split[I].Index[0], 4 * Split[I].FaceIndex);
    end;
  end;
end;

procedure TDffLoader.ParseData(Stream: TStream; ParseHeader: TDFFHeader; Parent: longint);
var
  I, J, fix: longword;
  f: file;
  c: integer;
begin

  case Parent of

    rwCLUMP:
    begin
      Stream.Read(Clump[High(Clump)].Data.ObjectCount, 4);
    end;

    rwMATERIALLIST:
    begin
      with Clump[High(Clump)].GeometryList.Geometry[Clump[High(Clump)].GeometryList.GeometryCount - 1].MaterialList.Data do
      begin
        Stream.Read(MaterialCount, 4);
        Stream.Read(Other, 4);
      end;
    end;

    rwMATERIAL:
    begin
      with Clump[High(Clump)].GeometryList.Geometry[Clump[High(Clump)].GeometryList.GeometryCount - 1].MaterialList.Material[Clump[High(Clump)].GeometryList.Geometry[Clump[High(Clump)].GeometryList.GeometryCount - 1].MaterialList.MaterialCount - 1] do
      begin
        Texture.GotName := False;
        _test_Offset    := Stream.Position;
        //showmessage(inttostr(Stream.Position));
        Stream.Read(Data, SizeOf(Data));

        // output colors
{// outputdebugstring(
pchar(
format('color: %d %d %d %d', [Data.Color[0], Data.Color[1], Data.Color[2], Data.Color[3]
])
)
);}
      end;
    end;

    rwGEOMETRYLIST:
    begin
      Stream.Read(Clump[High(Clump)].GeometryList.Data.GeometryCount, 4);
    end;

    rwATOMIC:
    begin
      with Clump[High(Clump)].Atomic[Clump[High(Clump)].AtomicCount - 1].Data do
      begin
        Stream.Read(FrameNum, 4);
        Stream.Read(GeometryNum, 4);
        Stream.Read(Other1, 4);
        Stream.Read(Other2, 4);
      end;
    end;

    rwFRAMELIST:
    begin
      with Clump[High(Clump)].FrameList.Data do
      begin
        Stream.Read(FrameCount, 4);
        SetLength(Frame, FrameCount);
        FrameUpTo := 0;

        for I := 0 to FrameCount - 1 do
        begin

          for J := 0 to 2 do
          begin
            Stream.Read(Frame[I].Matrix[J], 12);
          end;
          begin
            Stream.Read(Frame[I].Coord, 12);
          end;

          fillchar(Frame[I].Matrix4, sizeof(Frame[I].Matrix4), 0);

          Frame[I].Matrix4[0, 0] := 1;
          Frame[I].Matrix4[1, 1] := 1;
          Frame[I].Matrix4[2, 2] := 1;

          Frame[I].Matrix4[0, 0] := Frame[I].Matrix[0, 0];
          Frame[I].Matrix4[0, 1] := Frame[I].Matrix[0, 1];
          Frame[I].Matrix4[0, 2] := Frame[I].Matrix[0, 2];

          Frame[I].Matrix4[1, 0] := Frame[I].Matrix[1, 0];
          Frame[I].Matrix4[1, 1] := Frame[I].Matrix[1, 1];
          Frame[I].Matrix4[1, 2] := Frame[I].Matrix[1, 2];

          Frame[I].Matrix4[2, 0] := Frame[I].Matrix[2, 0];
          Frame[I].Matrix4[2, 1] := Frame[I].Matrix[2, 1];
          Frame[I].Matrix4[2, 2] := Frame[I].Matrix[2, 2];

          Frame[I].Matrix4[3, 0] := frame[I].Coord[0];
          Frame[I].Matrix4[3, 1] := frame[I].Coord[1];
          Frame[I].Matrix4[3, 2] := frame[I].Coord[2];

          Frame[I].Matrix4[3, 3] := 1;

          Stream.Read(Frame[I].Parent, 4);
          Stream.Read(Frame[I].Other1, 2);
          Stream.Read(Frame[I].Other2, 2);
        end;
      end;
    end;

    rwGEOMETRY:
    begin
      with Clump[High(Clump)].GeometryList.Geometry[Clump[High(Clump)].GeometryList.GeometryCount - 1].Data do
      begin

        fix := stream.position;

        Stream.Read(Header, SizeOf(Header));

        // Scene colors only for RW versions before 3.4 (GTA3)
        if GetRWVersion(ParseHeader.renderversion) < $34000 then
          Stream.Read(LightHeader, SizeOf(LightHeader))
        else
          FillChar(LightHeader, SizeOf(LightHeader), 0);

        // outputdebugstring(pchar('Start: ' + inttostr(fix)));
        // outputdebugstring(pchar('Flags: ' + inttostr(Header.Flags)));
        // outputdebugstring(pchar('UVmaps: ' + inttostr(Header.UVmaps)));
        // outputdebugstring(pchar('unknown: ' + inttostr(Header.unknown)));
        // outputdebugstring(pchar('TriangleCount: ' + inttostr(Header.TriangleCount)));
        // outputdebugstring(pchar('VertexCount: ' + inttostr(Header.VertexCount)));
        // outputdebugstring(pchar('MorphCount: ' + inttostr(Header.MorphCount)));

{
  rwOBJECT_VERTEX_TRISTRIP = $1;
  rwOBJECT_VERTEX_POSITIONS = $2;
  rwOBJECT_VERTEX_UV = $4;
  rwOBJECT_VERTEX_COLOR = $8;
  rwOBJECT_VERTEX_NORMAL = $10; // 16
  rwOBJECT_VERTEX_LIGHT = $20;
  rwOBJECT_VERTEX_MODULATE = $40;
  rwOBJECT_VERTEX_TEXTURED = $80;
}

        // read vertex colors
        if (rwOBJECT_VERTEX_COLOR and Header.Flags) = rwOBJECT_VERTEX_COLOR then
        begin
          // outputdebugstring('READING: VERTEX COLORS');
          SetLength(VertexColors, Header.VertexCount);
          Stream.Read(Pointer(VertexColors)^, 4 * Header.VertexCount);
        end
        else
          SetLength(VertexColors, 0);

        // zmodeler2 compatibility - zmodeler2 doesn't set the flags properly.
        // we can aniway find if uv channels are present from uv channel count (as gta seem to do this as well)

        //        if (rwOBJECT_VERTEX_UV and Header.Flags) = rwOBJECT_VERTEX_UV then
        //        If ((Header.Flags and rwOBJECT_VERTEX_UV) <> 0) or ((Header.Flags and 128) <> 0) then
        //        begin

        if header.UVmaps <> 0 then
        begin
          setlength(uvmaps, header.UVmaps);
          // outputdebugstring('READING: UV data');

          for i := 0 to header.UVmaps - 1 do
          begin
            setlength(uvmaps[i], Header.VertexCount);
            Stream.Read(UVmaps[i][0], 8 * Header.VertexCount);
          end;
        end
        else
          SetLength(UVmaps, 0);

{        If ((Header.Flags and rwOBJECT_VERTEX_UV) <> 0) or ((Header.Flags and 128) <> 0) then
        begin
          SetLength(UV, Header.VertexCount);
          Stream.Read(UV[0], 8 * Header.VertexCount); // read first uv map

          if header.UVmaps = 2 then // read second uv map
          Stream.Read(UV2[0], 8 * Header.VertexCount);

          stream.Seek((8 * Header.VertexCount) * (header.UVmaps - 1), sofromcurrent);
        end else
          SetLength(UV, 0);}

        // outputdebugstring('READING: FACE INDICES');
        SetLength(Face, Header.TriangleCount);
        Stream.Read(Pointer(Face)^, 8 * Header.TriangleCount);

        // outputdebugstring('READING: Bounding Sphere');
        Stream.Read(BoundingSphere, SizeOf(BoundingSphere));

        // outputdebugstring('READING: VERTICES');
        SetLength(Vertex, Header.VertexCount);
        Stream.Read(Pointer(Vertex)^, 12 * Header.VertexCount);

				Clump[High(Clump)].RadiusSphere := 0;

				for c := 0 to high(Vertex) do
				begin
					if vertex[c][0] > Clump[High(Clump)].RadiusSphere then
						Clump[High(Clump)].RadiusSphere := vertex[c][0];
					if vertex[c][1] > Clump[High(Clump)].RadiusSphere then
						Clump[High(Clump)].RadiusSphere := vertex[c][1];
					if vertex[c][2] > Clump[High(Clump)].RadiusSphere then
						Clump[High(Clump)].RadiusSphere := vertex[c][2];
				end;

//				Clump[High(Clump)].FrameList.Data.Frame[0].matrix4

        if (rwOBJECT_VERTEX_NORMAL and Header.Flags) = rwOBJECT_VERTEX_NORMAL then
        begin
          // outputdebugstring('READING: Normals');
          SetLength(Normal, Header.VertexCount);
          Stream.Read(Pointer(Normal)^, 12 * Header.VertexCount);
        end
        else
          SetLength(Normal, 0);

        stream.position := fix + parseheader.Size;

        // outputdebugstring(pchar('Color: ' + inttostr(high(Color))));
        // outputdebugstring(pchar('UVmaps: ' + inttostr(high(UVmaps))));
        // outputdebugstring(pchar('Face: ' + inttostr(high(Face))));
        // outputdebugstring(pchar('Vertex: ' + inttostr(high(Vertex))));
        // outputdebugstring(pchar('Normal: ' + inttostr(high(Normal))));

      end;
    end;
  end;
end;

procedure TDffLoader.ParseString(Stream: TStream; ParseHeader: TDFFHeader; Level, Parent: longint);
var
  Buf: PChar;
  PreString: string;
  I:   integer;
begin
  PreString := '';
  for I := 0 to Level do
    PreString := PreString + '      ';

  GetMem(Buf, ParseHeader.Size + 1);
  Buf[ParseHeader.Size] := #0;
  Stream.Read(Pointer(Buf)^, ParseHeader.Size);

  case Parent of

    rwTEXTURE:
    begin
      with Clump[High(Clump)].GeometryList.Geometry[Clump[High(Clump)].GeometryList.GeometryCount - 1].MaterialList.Material[Clump[High(Clump)].GeometryList.Geometry[Clump[High(Clump)].GeometryList.GeometryCount - 1].MaterialList.MaterialCount - 1].Texture do
      begin
        if GotName then
          Desc := Trim(Buf)
        else
          Name := Trim(Buf);
        GotName := True;
      end;
    end;

    rwFRAMELIST:
    begin
      Clump[High(Clump)].FrameList.Data.Frame[FrameUpTo].Name := Trim(Buf);
      Inc(FrameUpTo);
    end;
  end;

  FreeMem(Buf);
end;

procedure TDffLoader.ParseHeaders(Stream: TStream; ParseHeader: TDFFHeader; Level, Parent: longint);
var
  InHeader: TDFFHeader;
  MoreData: boolean;
  pre:      integer;
	i, j: integer;
	thisclump: integer;
	buffer: pchar;
begin
	MoreData := True;
	thisclump:= High(Clump);

  while MoreData do
  begin
    InHeader := GetNextHeader(Stream, Level, Parent);

	//    if length(Clump) = 1 then exit;

	if (InHeader.Tag = rwClump) then
    begin
      SetLength(Clump, Length(Clump) + 1);
      Level := 0;
    end;

    case InHeader.Tag of
      rwATOMIC:
      begin
        Inc(Clump[thisclump].AtomicCount);
        SetLength(Clump[thisclump].Atomic, Clump[thisclump].AtomicCount);
        FillChar(Clump[thisclump].Atomic[High(Clump[thisclump].Atomic)], SizeOf(TDFFAtomic), 0);
      end;
      rwGEOMETRY:
      begin
        Inc(Clump[thisclump].GeometryList.GeometryCount);
        SetLength(Clump[thisclump].GeometryList.Geometry, Clump[thisclump].GeometryList.GeometryCount);
        FillChar(Clump[thisclump].GeometryList.Geometry[High(Clump[thisclump].GeometryList.Geometry)], SizeOf(TDFFGeometry), 0);

      end;
      rwMATERIAL:
      begin
        Inc(Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.MaterialCount);
        SetLength(Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.Material, Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.MaterialCount);
        // read speca?

        //        showmessage('found material extension at ' + inttostr(stream.position));
      end;
			col3:
	  begin

				pre := stream.position;

				Clump[thisclump].col3.Free;
				Clump[thisclump].col3:= TMemoryStream.create;
				Clump[thisclump].col3.Size:= 0;
				Clump[thisclump].col3.CopyFrom(Stream, inheader.size);

				stream.position := pre;

      end;

      rnmultitexturespeca:
      begin
        pre := stream.position;
        stream.seek(4, sofromcurrent); // skip 4 bytes
        stream.Read(

          Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.Material[
          Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.MaterialCount - 1
          ].Texture.speca

          , InHeader.Size - 4);
        stream.position := pre;
      end;
      rwMATERIALEFFECTS:
      begin

        pre := stream.position;
        stream.seek(4, sofromcurrent); // skip 4 bytes

        fillchar(Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.Material[
          Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.MaterialCount - 1
          ].Texture.matplugin, inheader.Size, 0);

        Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.Material[
          Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.MaterialCount - 1
          ].Texture.matpluginsize := InHeader.Size;

        stream.Read(
          Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.Material[
          Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].MaterialList.MaterialCount - 1
          ].Texture.matplugin
          , InHeader.Size);

        stream.position := pre;
      end;

      rwCLUMP:
      begin

      end;

    end;

    case InHeader.Tag of
      rwTEXTURE,
      rwMATERIALLIST,
      rwMATERIAL,
      rwCLUMP,
      rwFRAMELIST,
      rwGEOMETRYLIST,
      rwGEOMETRY,
      rwATOMIC:
        ParseHeaders(Stream, InHeader, Level + 1, InHeader.Tag);
      rwMATERIALSPLIT:
        ParseMaterialSplit(Stream, InHeader, Parent);

      particles: begin
        pre := stream.position;

        setlength(Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].pems, InHeader.Size div 48);

        if length(Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].pems) > 0 then
          for i:= 0 to high(Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].pems) do begin
            stream.read(Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].pems[i].entrytype, 48);
            //showmessage(Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].pems[i].particlename);
          end;

        stream.position := pre;
      end;
      rwDATA:
      begin
				//        // outputdebugstring(pchar(inttostr(InHeader.Start)));
        try
          ParseData(Stream, InHeader, Parent);
        except
        end;
      end;
      rwEXTENSION:
        if (InHeader.Size > 0) then
          ParseHeaders(Stream, InHeader, Level + 1, Parent);
      rwFRAME,rwSTRING:
        ParseString(Stream, InHeader, Level + 1, Parent);
        //      rwAnimPlugin:

      nvcolors:
      begin

      if length(Clump[thisclump].GeometryList.Geometry) > 0 then begin

      with Clump[thisclump].GeometryList.Geometry[Clump[thisclump].GeometryList.GeometryCount - 1].Data do
      begin
          SetLength(NightColors, Header.VertexCount);
          stream.seek(4, sofromcurrent); // skip 4
          Stream.Read(Pointer(NightColors)^, 4 * Header.VertexCount);
      end;

      end;

      end;
      else
      begin
        //        showmessage(Self.filenint + #13 + inttostr(inheader.Tag) + #13 + ' @ ' + inttostr(stream.position) + ' size ' + inttostr(InHeader.Size));
        stream.seek(4, sofromcurrent);
        stream.seek(InHeader.Size, sofromcurrent);
      end;

    end;




      {
        $253F2F9: if (lvl>1) and (sec[lvl-1].ID=$03) and (sec[lvl-2].ID=$0F) then with Geometry[nGeometry] do begin // SA second vertex colors
        $253F2FE: begin // Frame
        $11E: begin // Bone
        $50E: begin // Bin Mesh PLG
        $510: if RWVer>=$36000 then begin // Native Data PLG (SA PS2, RW 3.5+)
      }

    Stream.Seek(InHeader.Back + InHeader.Size, soFromBeginning);

    if (Stream.Position >= (ParseHeader.Back + ParseHeader.Size)) or (InHeader.Tag = 0) then
      MoreData := False;

  end;
end;

function TDffLoader.GetNextHeader(Stream: TStream; Level, Parent: longint): TDFFHeader;
var
  OutHeader: TDFFHeader;
begin
  with OutHeader do
  begin
    Start := Stream.position;

    Stream.Read(Tag, 4);
    Stream.Read(Size, 4);
    Stream.Read(renderversion, 4); //(Data, 2);
    //    Stream.Read(Version, 2);
    Back := Stream.position;
  end;
  Result := OutHeader;
end;

// Si algun vertice de la pieza split es transparente: asi se funden con el suelo los
// parches de terreno. Se mira una sola vez.
function SplitFades(var geometry: TDFFGeometry; split: integer): boolean;
const
  NO_ = 1;
  YES = 2;
var
  i: integer;
begin
  if length(geometry.fades) <> length(geometry.MaterialSplit.Split) then
  begin
    geometry.fades := nil;
    setlength(geometry.fades, length(geometry.MaterialSplit.Split));
  end;
  if geometry.fades[split] = 0 then
  begin
    geometry.fades[split] := NO_;
    if length(geometry.Data.VertexColors) > 0 then
      with geometry.MaterialSplit.Split[split] do
        for i := 0 to high(Index) do
          if (Index[i] < longword(length(geometry.Data.VertexColors))) and (geometry.Data.VertexColors[Index[i]] shr 24 < 255) then
          begin
            geometry.fades[split] := YES;
            break;
          end;
  end;
  Result := geometry.fades[split] = YES;
end;

procedure AlphaSolid;
begin
  glAlphaFunc(GL_GREATER, 0.98);
end;

procedure AlphaAbove(ref: integer);
begin
  glAlphaFunc(GL_GREATER, ref / 255);
end;

// Luz ambiental que el juego suma a la propia de cada modelo (colores de vertice): sin
// ella, los que la traen casi negra, pensados para interiores, no se ven. Se llama con
// GL_LIGHTING activo antes de dibujar modelos, y con 0 al acabar. level: de 0 a 1.
procedure PrelitLight(level: single);
const
  AMBIENT = 0.27;   // ajustado comparando con capturas del juego
var
  light: array[0..3] of GLfloat;
begin
  light[0] := level * AMBIENT;
  light[1] := light[0];
  light[2] := light[0];
  light[3] := 1;
  if GameLit and (level > 0) then
    glMaterialfv(GL_FRONT_AND_BACK, GL_EMISSION, @GameAmbient)
  else
    glMaterialfv(GL_FRONT_AND_BACK, GL_EMISSION, @light);
end;

{ Las piezas 'extra1' a 'extra6' de un vehiculo son alternativas, como los carteles de la Mule: van
  en el mismo sitio y el juego pone una al azar. Si hay reglas, son dos mitades de 16 bits, cada
  una para una pieza: el primer digito dice cuando sale (2, solo si llueve) y los otros tres,
  entre cuales se elige ($F, ninguna). Aqui sale siempre la primera, para que no cambie sola. }
procedure Tdffloader.ChooseExtras(rules: longword);
const
  MOST   = 6;
  WHEN_RAINING = 2;
  ANY_   = 4;      // cualquiera, sin lista
var
  extras: array[0..MOST - 1] of integer;
  count, i, k, half, choice: integer;

  procedure Show(which: integer);
  begin
    if which < count then
      FExtraOff[extras[which]] := False;
  end;

begin
  FExtraOff := nil;
  if Clump = nil then
    exit;
  SetLength(FExtraOff, Length(Clump[0].FrameList.Data.Frame));
  count := 0;
  for k := 1 to MOST do
    for i := 0 to High(FExtraOff) do
      if (count < MOST) and (lowercase(Clump[0].FrameList.Data.Frame[i].Name) = 'extra' + IntToStr(k)) then
      begin
        FExtraOff[i]  := True;
        extras[count] := i;
        Inc(count);
        break;
      end;
  if rules = 0 then
  begin
    Show(0);
    exit;
  end;
  for half := 0 to 1 do
  begin
    i := (rules shr (16 * half)) and $FFFF;
    if (i shr 12 = 0) or (i shr 12 = WHEN_RAINING) then
      continue;
    choice := MOST;
    if i shr 12 = ANY_ then
      choice := 0
    else
      for k := 0 to 2 do
        if (i shr (4 * k)) and $F < choice then
          choice := (i shr (4 * k)) and $F;
    Show(choice);
  end;
end;

function Tdffloader.HiddenExtra(in_frame: integer): boolean;
begin
  Result := (in_frame >= 0) and (in_frame <= High(FExtraOff)) and FExtraOff[in_frame];
end;

// Piezas que no se dibujan: danadas, de lejos, niveles de detalle inferiores y extras de sobra.
function Tdffloader.HiddenFrame(in_clump, in_frame: integer): boolean;
var
  name: string;
  n: integer;
begin
  name := lowercase(Clump[in_clump].FrameList.Data.Frame[in_frame].Name);
  n    := length(name);
  Result := ((in_clump = 0) and HiddenExtra(in_frame)) or (pos('_dam', name) > 0) or (pos('_vlo', name) > 0) or
    ((n >= 3) and (name[n - 2] = '_') and (name[n - 1] = 'l') and (StrToIntDef(name[n], -1) > 0));
end;

// Index del primer material de una pieza: siguen a los de las piezas anteriores.
function Tdffloader.FirstMaterial(in_clump, geometry: integer): integer;
var
  i: integer;
begin
  Result := 0;
  for i := 0 to integer(Clump[in_clump].AtomicCount) - 1 do
    with Clump[in_clump].Atomic[i].Data do
    begin
      if integer(GeometryNum) = geometry then
        exit;
      if HiddenFrame(in_clump, FrameNum) = False then
        Result := Result + length(Clump[in_clump].GeometryList.Geometry[GeometryNum].MaterialList.Material);
    end;
end;

procedure Tdffloader.ListMaterials(names: TStrings);
var
  i, k: integer;
begin
  if Clump = nil then
    exit;
  for i := 0 to integer(Clump[0].AtomicCount) - 1 do
    with Clump[0].Atomic[i].Data do
      if HiddenFrame(0, FrameNum) = False then
        with Clump[0].GeometryList.Geometry[GeometryNum].MaterialList do
          for k := 0 to high(Material) do
            names.Add(Material[k].Texture.Name);
end;

var
  pulsing: boolean = False;   // se guarda en una lista lo seleccionado: el color se pone aparte

// El rojo de lo seleccionado, que cambia en cada imagen.
procedure SelectedColor;
begin
  glColor4f(1.0 - (sin(application.Tag * 0.1) * 0.1), 0.0, 0.0, 1.0);
end;

// Si lo seleccionado puede guardarse sin color. Los vehiculos no: sus ruedas llevan el suyo.
function Tdffloader.Listable: boolean;
begin
  Result := (Clump <> nil) and (Clump[0].FrameList.Data.FrameCount <= 5);
end;

procedure Tdffloader.DrawChanged(var own: TMaterialChanges; textures: TList; highlight: integer; nightcolors: boolean);
const
  MAX_VARIANTS = 256;
var
  i: integer;
  list: GLuint;
begin
  // lo senalado dura poco y lo animado cambia: no se guardan
  if ((highlight = hl_selected) and (Listable = False)) or (own.marked >= 0) or Moving then
  begin
    changes := @own;
    try
      glDraw(textures, False, highlight, nightcolors, True);
    finally
      changes := nil;
    end;
    exit;
  end;

  for i := 0 to high(FVariants) do
    if (FVariants[i].highlight = highlight) and (FVariants[i].night = nightcolors) and (FVariants[i].lit = GameLit) and
      (FVariants[i].clear = OnlyClear) and
      CompareMem(@FVariants[i].changes, @own, SizeOf(own)) then
    begin
      if highlight = hl_selected then
        SelectedColor;
      glCallList(FVariants[i].list);
      exit;
    end;

  if length(FVariants) >= MAX_VARIANTS then
    DropVariants;
  list := glGenLists(1);
  changes := @own;
  pulsing := highlight = hl_selected;
  try
    glNewList(list, GL_COMPILE);
    glDraw(textures, False, highlight, nightcolors, True);
    glEndList;
  finally
    changes := nil;
    pulsing := False;
  end;
  SetLength(FVariants, length(FVariants) + 1);
  FVariants[high(FVariants)].changes   := own;
  FVariants[high(FVariants)].highlight := highlight;
  FVariants[high(FVariants)].night     := nightcolors;
  FVariants[high(FVariants)].lit       := GameLit;
  FVariants[high(FVariants)].clear     := OnlyClear;
  FVariants[high(FVariants)].list      := list;
  if highlight = hl_selected then
    SelectedColor;
  glCallList(list);
end;

destructor TDffLoader.Destroy;
begin
  Anim.Free;
  inherited;
end;

procedure TDffLoader.SetPose(frames: TFrameAnim; seconds: double);
var
  i: integer;
begin
  Moving   := (Anim <> nil) and (length(Clump) > 0) and ((frames <> nil) or Anim.HasUV);
  FSeconds := seconds;
  if (Moving = False) or (frames = nil) then
  begin
    FPose := nil;
    exit;
  end;
  SetLength(FPose, Clump[0].FrameList.Data.FrameCount);
  for i := 0 to high(FPose) do
  begin
    FPose[i] := Clump[0].FrameList.Data.Frame[i].matrix4;
    if i <= high(Anim.FrameNames) then
      frames.Pose(Anim.FrameNames[i], seconds, FPose[i]);
  end;
end;

function TDffLoader.GeometryMatrix(geometry: integer): TMatrix4f;
var
  i, frame, steps: integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  for i := 0 to 3 do
    Result[i][i] := 1;
  if length(Clump) = 0 then
    exit;
  frame := -1;
  for i := 0 to integer(Clump[0].AtomicCount) - 1 do
    if integer(Clump[0].Atomic[i].Data.GeometryNum) = geometry then
      frame := Clump[0].Atomic[i].Data.FrameNum;
  steps := 0;   // por si un modelo danado se senala a si mismo
  while (frame >= 0) and (frame < integer(Clump[0].FrameList.Data.FrameCount)) and (steps < 100) do
  begin
    if Moving and (frame <= high(FPose)) then
      Result := Combine(FPose[frame], Result)
    else
      Result := Combine(Clump[0].FrameList.Data.Frame[frame].matrix4, Result);
    frame := Clump[0].FrameList.Data.Frame[frame].Parent;
    Inc(steps);
  end;
end;

procedure Tdffloader.DropVariants;
var
  i: integer;
begin
  for i := 0 to high(FVariants) do
    glDeleteLists(FVariants[i].list, 1);
  SetLength(FVariants, 0);
end;

procedure Tdffloader.DrawTree(textures: TList; texreportonly: boolean; highlight: integer; nightcolors: boolean; plzdontinstance: boolean);
var
  i: integer;
begin
  if Clump <> nil then
    for i := 0 to integer(Clump[0].FrameList.Data.FrameCount) - 1 do
      if Clump[0].FrameList.Data.Frame[i].Parent = -1 then
        glDrawRecurse(0, i, textures, True, texreportonly, highlight, nightcolors, plzdontinstance);
end;

// La lista con la que se dibuja: la comparten todos los objetos de ese modelo, sin cambios.
function Tdffloader.ListOf(textures: TList; highlight: integer; nightcolors: boolean): GLuint;
var
  picked: boolean;
begin
  picked := highlight = hl_selected;
  Result := FLists[GameLit, OnlyClear, picked];
  if Result <> 0 then
    exit;
  Result  := glGenLists(1);
  pulsing := picked;
  glNewList(Result, GL_COMPILE);
  DrawTree(textures, False, highlight, nightcolors, False);
  glEndList;
  pulsing := False;
  FLists[GameLit, OnlyClear, picked] := Result;
end;

procedure Tdffloader.Compile(textures: TList; highlight: integer; nightcolors: boolean);
begin
  if (Moving = False) and (highlight <> hl_selected) then
    ListOf(textures, highlight, nightcolors);
end;

procedure Tdffloader.glDraw(textures: TList; texreportonly: boolean; highlight: integer; nightcolors: boolean; plzdontinstance: boolean);
begin
  used := true;
  if texreportonly or Moving or (changes <> nil) or ((highlight = hl_selected) and (Listable = False)) or
    ((highlight <> hl_selected) and plzdontinstance) then
    DrawTree(textures, texreportonly, highlight, nightcolors, plzdontinstance)
  else
  begin
    if highlight = hl_selected then
      SelectedColor;
    glCallList(ListOf(textures, highlight, nightcolors));
  end;
  used := false;
end;

procedure Tdffloader.glDrawRecurse(in_clump: longword; in_frame: longint; textures: TList; TheParent: boolean; texreportonly: boolean; highlight: integer; nightcolors: boolean; plzdontinstance: boolean);
var
  I:    integer;
  Gn, OnC: longint;
  N:    array[0..15] of single;
  UV, Alp: boolean;
  ttex: gluint;
  Normals: byte;
  tidx: integer;
  first, slot: integer;
  tint: longword;
  plain: boolean;   // color sin luz
  flat: boolean;    // sin luz propia
  lamp: integer;
  dyed: boolean;    // con GameLit: algun color nuevo le ha quitado la luz propia
  seethrough: boolean;   // material transparente
  drawn: gluint;         // su textura
  density: array[0..3] of single;
  shift: TMatrix4f;
  shifted: boolean;
begin

  if (in_clump = 0) and HiddenExtra(in_frame) then
    exit;

// filter out car lods.
if (lowercase(Clump[in_clump].FrameList.Data.Frame[in_frame].Name) <> '') then begin
  if pos('_dam', lowercase(Clump[in_clump].FrameList.Data.Frame[in_frame].Name)) > 0 then exit;
  if pos('_vlo', lowercase(Clump[in_clump].FrameList.Data.Frame[in_frame].Name)) > 0 then exit;
end;

  glPushMatrix;

  if pulsing = False then
    glColor4f(1.0, 1.0, 1.0, 1.0);

  Gn := -1;
  if (Clump[in_clump].AtomicCount > 0) then
    for I := 0 to Clump[in_clump].AtomicCount - 1 do
    begin
      if Clump[in_clump].Atomic[i].Data.FrameNum = longword(in_frame) then
        Gn := Clump[in_clump].Atomic[i].Data.GeometryNum;
    end;

  if wheelrenders = false then begin

    // multiply matrix if not root object
    if Moving and (in_clump = 0) and (in_frame <= high(FPose)) then
      glMultMatrixf(@FPose[in_frame])
    else
      glMultMatrixf(@Clump[in_clump].FrameList.Data.Frame[in_frame].matrix4);

    if ((Clump[in_clump].FrameList.Data.Frame[in_frame].Name = 'wheel') or (Clump[in_clump].FrameList.Data.Frame[in_frame].Name = 'wheel2'))
    and (Clump[in_clump].FrameList.Data.FrameCount > 5) // hack so we dont break modding wheels
    then exit;

    if (pos('wheel_', Clump[in_clump].FrameList.Data.Frame[in_frame].Name) > 0) and (Clump[in_clump].FrameList.Data.FrameCount > 5) and ((Clump[in_clump].FrameList.Data.Frame[in_frame].Name <> 'wheel_front') and (Clump[in_clump].FrameList.Data.Frame[in_frame].Name <> 'wheel_rear')) then
    begin

      // todo.. DON'T DO THIS ON BIKES!!!!!!!!!!!!!

      renderawheel(Clump[in_clump].FrameList.Data.Frame[in_frame].Name, textures, plzdontinstance);
      glpopmatrix;
      exit;
    end;
  end else begin

  end;

  if (Gn < longint(Clump[in_clump].FrameList.Data.FrameCount)) and not (Gn = -1) then
  begin

    // draw all frames
    if True then
    begin

      // draw object in local coordinate system
      with Clump[in_clump].GeometryList.Geometry[Gn] do
      begin

        UV := Length(Data.UVmaps) > 0;
        first := 0;
        if changes <> nil then
          first := FirstMaterial(in_clump, Gn);
        dyed := False;
        if GameLit and (changes <> nil) then
          for i := first to first + high(MaterialList.Material) do
            if i <= high(changes.tints) then
              dyed := dyed or ((changes.tints[i] <> 0) and (changes.texts and (1 shl i) = 0));
        for i := 0 to MaterialSplit.Header.SplitCount - 1 do
        begin

          //u_edit.GtaEditor.Memo1.Lines.add(inttostr(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Other1));
          //u_edit.GtaEditor.Memo1.Lines.add(inttostr(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Other3));

          if texreportonly = True then
            with MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Texture do
              gtaeditor.materials.Add(format('Material %d, split %d: %s %s', [MaterialSplit.Split[i].MaterialIndex, i, Name, Desc]))
          else
          begin

            gldisable(GL_TEXTURE_2D);
            gldisable(GL_ALPHA_TEST);
            seethrough := False;
            drawn      := 0;

            if MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Texture.Name <> '' then
            begin

              glenable(gl_texture_2d); // got texture!

              seethrough := MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Texture.Desc <> '';
            end;

            if textures <> nil then
            begin
              if textures.Count > 0 then
              begin
                ttex := 0;
                glenable(GL_TEXTURE_2D);

                for tidx := 0 to textures.Count-1 do
                begin
                  if textures[tidx] <> nil then
                  begin
                    ttex := Ttxdloader(textures[tidx]).findglid(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Texture.Name);

                    if ttex <> 0 then
                    begin
                      Break;  
                    end;
                  end;  
                end;
                
                glBindTexture(GL_TEXTURE_2D, ttex);
                drawn := ttex;
                if TextureAlpha(ttex) then
                begin
                  seethrough  := True;
                  Translucent := True;
                  Faint       := Faint or TextureFaint(ttex);
                end;
              end;
            end;

            slot := -1;
            tint := 0;
            if changes <> nil then
            begin
              slot := first + integer(MaterialSplit.Split[i].MaterialIndex);
              if (slot <= high(changes.tints)) and (highlight <> hl_selected) then
                tint := changes.tints[slot];
              if (slot <= high(changes.textures)) and (changes.textures[slot] <> 0) then
              begin
                glEnable(GL_TEXTURE_2D);
                glBindTexture(GL_TEXTURE_2D, changes.textures[slot]);
                drawn      := changes.textures[slot];
                seethrough := TextureAlpha(drawn);
              end;
              if (tint <> 0) and (tint shr 24 < 255) then
                seethrough := True;
            end;

            if (highlight = hl_normal) and SplitFades(Clump[in_clump].GeometryList.Geometry[Gn], i) then
            begin
              seethrough  := True;
              Translucent := True;
            end;

            if (length(Data.VertexColors) > 0) and (length(Data.NightColors) <> length(Data.VertexColors)) and (highlight = hl_normal) then
              nightcolors := false; // precaution.
            if OnlyClear and (seethrough = False) then
              continue;

            if seethrough then   // cuanto se ve lo deciden AlphaSolid y AlphaAbove
            begin
              glEnable(GL_BLEND);
              glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
              glEnable(GL_ALPHA_TEST);
              // no cambia el dibujo: lo lee el sombreador de u_idview, porque esto se
              // guarda en listas que sirven igual para ver y para elegir
              density[0] := ord(TextureDense(drawn, False));
              density[1] := ord(TextureDense(drawn, True));
              density[2] := 0;
              density[3] := 0;
              glTexEnvfv(GL_TEXTURE_ENV, GL_TEXTURE_ENV_COLOR, @density);
            end;

            if pulsing then
            begin
            end
            else if isprim(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Color) or isterc(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Color) or islightcolor(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Color) or issec(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Color)
            then begin

              if isprim(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Color) = True then
                glcolor3ubv(@primcolor)
              else if issec(MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Color) = True then
                glcolor3ubv(@seccolor)
              else
                glColor4f(1,1,1,1)

            end else
              glColor3ubv(@MaterialList.Material[MaterialSplit.Split[i].MaterialIndex].Data.Color);

            glEnableClientState(GL_VERTEX_ARRAY);
            glVertexPointer(3, GL_FLOAT, 0, @Data.Vertex[0]);

{
            if Normals <> 0 then
            begin
              glEnableClientState(GL_NORMAL_ARRAY);
              glNormalPointer(GL_FLOAT, 0, @Data.Normal[0]);
            end else
              glDisableClientState(GL_NORMAL_ARRAY);
}
            if length(Data.UVmaps) > 0 then
            begin
              glEnableClientState(GL_TEXTURE_COORD_ARRAY);
              glTexCoordPointer(2, GL_FLOAT, 0, @Data.UVmaps[0][0]);
            end
            else
              glDisableClientState(GL_TEXTURE_COORD_ARRAY);

			if (highlight = hl_normal) then
			begin
              if length(Data.VertexColors) > 0 then
              begin
                glEnableClientState(GL_COLOR_ARRAY);

                if nightcolors = false then
                  glColorPointer(4, GL_UNSIGNED_BYTE, 0, @Data.VertexColors[0])
                else
                  glColorPointer(4, GL_UNSIGNED_BYTE, 0, @Data.NightColors[0]);

              end
              else
                glDisableClientState(GL_COLOR_ARRAY);
			end
            else
            begin
              glDisableClientState(GL_COLOR_ARRAY);

			  if (highlight = hl_selected) and (pulsing = False) then
                SelectedColor;

              if highlight = hl_novertexl then
                glColor4f(1.0, 1.0, 1.0, 1.0);
            end;

            // Como en el juego: al cambiar el color de un material, el objeto pierde la
            // luz propia (colores de vertice) y queda textura x color. Con GameLit lo ilumina
            // GAME_SHADE; si no, va a plena luz, para que se vea el color elegido.
            plain := False;
            if tint <> 0 then
            begin
              if (changes.texts and (1 shl slot) = 0) or (highlight <> hl_normal) or (length(Data.VertexColors) = 0) then
              begin
                glDisableClientState(GL_COLOR_ARRAY);
                glColor4ub(byte(tint shr 16), byte(tint shr 8), byte(tint), byte(tint shr 24));
                plain := changes.texts and (1 shl slot) = 0;
              end;
            end;

            if (slot >= 0) and (slot = changes.marked) then
            begin
              glDisableClientState(GL_COLOR_ARRAY);
              glColor4f(1.0, 0.75, 0.0, 1.0);
            end;



            // La luz ambiental se suma a la propia (ver PrelitLight). Lo que no la
            // tiene, o va de un color fijo, se multiplica por la luz: con GL_LIGHT1 o, con
            // GameLit, con GAME_SHADE y, si trae normales, GAME_SUN.
            flat := (highlight <> hl_normal) or (length(Data.VertexColors) = 0) or ((slot >= 0) and (slot = changes.marked));
            if GameLit then
            begin
              // lo seleccionado y lo senalado, a plena luz: son avisos del editor
              plain := (highlight <> hl_normal) or ((slot >= 0) and (slot = changes.marked));
              flat  := (plain = False) and (dyed or (length(Data.VertexColors) = 0));
              if flat and dyed then
                glDisableClientState(GL_COLOR_ARRAY)
              else if flat and (FixLight > 0) then
              begin
                flat := False;
                glColor3ub(FixLight, FixLight, FixLight);
              end;
            end;
            if plain or flat then
              glPushAttrib(GL_LIGHTING_BIT);
            if plain then
              glDisable(GL_LIGHTING)
            else if flat then
            begin
              glMaterialfv(GL_FRONT_AND_BACK, GL_EMISSION, @NO_LIGHT);
              if GameLit then
              begin
                glDisable(GL_LIGHT0);
                glEnable(GAME_SHADE);
                if (length(Data.Normal) = length(Data.Vertex)) and (FixLight = 0) then
                begin
                  glEnable(GAME_SUN);
                  TakesLight := True;
                  for lamp := 0 to 3 do
                    glEnable(GAME_LAMP + lamp);   // a oscuras si no hay ninguna cerca
                  glEnableClientState(GL_NORMAL_ARRAY);
                  glNormalPointer(GL_FLOAT, 0, @Data.Normal[0]);
                end;
              end
              else
                glEnable(GL_LIGHT1);
            end;

            shifted := Moving and Anim.UVMatrix(Gn, MaterialSplit.Split[i].MaterialIndex, FSeconds, shift);
            if shifted then
            begin
              glMatrixMode(GL_TEXTURE);
              glPushMatrix;
              glLoadMatrixf(@shift);
              glMatrixMode(GL_MODELVIEW);
            end;

            if (MaterialSplit.Header.TriagleFormat = 0) then
              glDrawElements(GL_TRIANGLES, High(MaterialSplit.Split[i].Index) + 1, GL_UNSIGNED_INT, @MaterialSplit.Split[i].Index[0])
            else
              glDrawElements(GL_TRIANGLE_STRIP, High(MaterialSplit.Split[i].Index) + 1, GL_UNSIGNED_INT, @MaterialSplit.Split[i].Index[0]);

            glDisableClientState(GL_NORMAL_ARRAY);
            if plain or flat then
              glPopAttrib;

            if shifted then
            begin
              glMatrixMode(GL_TEXTURE);
              glPopMatrix;
              glMatrixMode(GL_MODELVIEW);
            end;

          end;
        end;

        // experimental - particle emitters

        if length(Clump[in_clump].GeometryList.Geometry[Gn].pems) > 0 then

        for i:= 0 to high(Clump[in_clump].GeometryList.Geometry[Gn].pems) do begin

          if (Clump[in_clump].GeometryList.Geometry[Gn].pems[i].entrytype = 1) then begin
            {
            glDisable(GL_DEPTH_TEST);
            gldisable(gl_texture_2d);
            glpointsize(20);
            glcolor4f(0, 0.5, 0.5, 1);

            glBegin(GL_POINTS);
            glvertex3fv(@Clump[in_clump].GeometryList.Geometry[Gn].pems[i].Position);
            glend;
            glEnable(GL_DEPTH_TEST);
            }
          end;
        end;

      end;

    end;

  end;

  // Draw all frames that has the current frame as parent..
  if (Clump[in_clump].FrameList.Data.FrameCount > 0) then
    for Onc := 0 to Clump[in_clump].FrameList.Data.FrameCount - 1 do
    begin
      if (Clump[in_clump].FrameList.Data.Frame[Onc].Parent = in_frame) then
      begin
        I := Length(Clump[in_clump].FrameList.Data.Frame[Onc].Name);
        if (I >= 3) then
        begin
          if (Clump[in_clump].FrameList.Data.Frame[Onc].Name[I - 2] = '_') and ((Clump[in_clump].FrameList.Data.Frame[Onc].Name[I - 1] = 'L') or (Clump[in_clump].FrameList.Data.Frame[Onc].Name[I - 1] = 'l')) then
          begin
            if (StrToIntDef(Clump[in_clump].FrameList.Data.Frame[Onc].Name[I], -1) <= 0) then
							glDrawRecurse(in_clump, OnC, textures, True, texreportonly, highlight, nightcolors, plzdontinstance);
					end
          else if not ((Clump[in_clump].FrameList.Data.Frame[Onc].Name[1] = 'C') and (Clump[in_clump].FrameList.Data.Frame[Onc].Name[2] = 'o') and (Clump[in_clump].FrameList.Data.Frame[Onc].Name[3] = 'l')) then
            glDrawRecurse(in_clump, OnC, textures, False, texreportonly, highlight, nightcolors, plzdontinstance);
        end
        else
          glDrawRecurse(in_clump, OnC, textures, False, texreportonly, highlight, nightcolors, plzdontinstance);
      end;
    end;

  // now pop the matrix, so we don't affect siblings
  glPopMatrix;
end;


procedure Tdffloader.Unload;
begin
  DropDL();
  ResetClump;
end;

procedure TDffLoader.DropDL;
var
  lit, clear, picked: boolean;
begin
  for lit := False to True do
    for clear := False to True do
      for picked := False to True do
        if FLists[lit, clear, picked] <> 0 then
        begin
          glDeleteLists(FLists[lit, clear, picked], 1);
          FLists[lit, clear, picked] := 0;
        end;
  DropVariants;
end;

procedure TDffLoader.renderawheel(parent: string; textures: TList; plzdontinstance: boolean);
var
  i, y: integer;
  wheelparent: integer;
  wheelmodel: integer;
  wantedmodel: string;
  fi:   boolean;
begin

// the IDE vehicle tire size or something?
//  glTranslatef(0, 0, wheelzchange / 2); // -> looks bad (not really)

  if pos('dummy', parent) = 0 then
    exit; // not a wheel dummy

  // workaround for san andreas tractor
{
  if carclass = 531 then
    if (pos('b', parent) <> 0) then
      glscalef(2, 2, 2);
  // and combine harvester
  if carclass = 532 then
    if (pos('m_', parent) <> 0) then
      glscalef(2, 2, 2);
}
{
  if (pos('_lf_', parent) <> 0) or (pos('_rf_', parent) <> 0) then
  begin
    glrotatef(180 + wnd_info.fronttireheading.position, 0, 0, 1); // i think that this the way game renders wheels, it doesn't work correctly for monster truck wheel grips
  end;
}
  if pos('wheel_l', parent) <> 0 then
  begin // left wheels should be rotated / mirrored
    glrotatef(180, 0, 0, 1); // i think that this the way game renders wheels, it doesn't work correctly for monster truck wheel grips
//    if (animate = True) or (showanimate = True) then
//      glrotatef(gettickcount div 5, 1, 0, 0); // rotate forward
  end;
//  else
//  if (animate = True) or (showanimate = True) then
//    glrotatef(gettickcount div 5, -1, 0, 0); // rotate into other direction


  if (pos('steer', parent) = 0) then
  begin // check for steeringwheel dummy in sa cars too, some ported cars may still have it...

    wheelrenders := True;

    // the wheel to render is object that its parent is 'wheel_rf_dummy'

    for i := 0 to clump[0].FrameList.Data.FrameCount - 1 do
      for y := 0 to clump[0].FrameList.Data.FrameCount - 1 do
        if lowercase(clump[0].FrameList.Data.Frame[i].Name) = 'wheel_rf_dummy' then
          if clump[0].FrameList.Data.Frame[y].Parent = i then
          begin
              gldrawrecurse(0, i, textures, True, false, hl_normal, false, plzdontinstance);
              break; // we rendered it already, don't render yosemite / feltzer odd wheels
          end;

    wheelrenders := False;

  end;

end;

end.

