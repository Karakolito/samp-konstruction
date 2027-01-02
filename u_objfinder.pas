{
  Buscador de objetos ("Object Finder").

  Muestra todos los objetos del juego con su imagen. Un clic lo inspecciona:
  datos y vista previa que se gira arrastrando y se acerca con la rueda. Doble
  clic lo crea delante de la camara, lo deja seleccionado y cierra el panel; con
  Ctrl pulsado lo deja abierto.

  Cada seccion es una pestana (TFinderSection), con su propia busqueda y su sitio en la lista
  (FKept). "Recent" son los ultimos colocados o elegidos en la vista (TGtaEditor.recents), del
  mas nuevo al mas antiguo.

  El clic derecho sobre una miniatura guarda el objeto en "Saved", con un corazon, o lo
  quita. La lista vale para todos los mapas: editor_mod_saved, un ID por linea.

  "Placed" son los objetos colocados en el mapa, uno por uno. Ahi un clic
  lo selecciona (con Ctrl, ademas de los que hubiera), doble clic lleva la camara a el
  y Shift la lleva solo mientras se senala. UpdatePlaced, una vez por imagen y fuera
  del dibujo, mueve esa camara y pone la lista al dia.

  "Prefabs" son los guardados (u_prefabs): doble clic coloca uno, y bajo la
  vista previa se les cambia el nombre o se borran.

  Con Open(True) no crea: el doble clic cambia lo seleccionado en el mapa por ese
  objeto (TGtaEditor.swapselection). Con Open(..., True) solo salen vehiculos; si no es
  para cambiar, el doble clic elige el de las posiciones guardadas (u_rawpos).

  ChooseObject lo abre en una ventana aparte, solo para elegir uno: no toca el mapa.

  Con Shift pulsado, el objeto de la miniatura que hay bajo el raton se ve en el mapa,
  donde lo pondria el doble clic, sin crearlo ni tocar la lista de deshacer. Al
  cambiar un objeto por otro se ve en lugar de los seleccionados. En cada imagen:
    UpdatePreview, antes de dibujar la escena; HidesSelection dice si no hay que dibujar
    lo seleccionado; DrawPreview, despues de los objetos.

  Los modelos se leen aparte de los del mapa y se descargan tras dibujarlos.
}
unit u_objfinder;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Types, Math, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls,
  OpenGL12, vectortypes, CameraClass, RenderWareDFF, rwtxd, u_Objects, u_texviewer, u_overlay, u_theme, u_prefabs;

type
  TFinderSection = (fsAll, fsRecent, fsSaved, fsPlaced, fsPrefabs);   // en el orden de las pestanas
  TCorner = array[0..2] of single;

  // Un modelo con sus texturas, y su dibujo fuera de pantalla.
  TModelPreview = class
  private
    FModel: TDffLoader;
    FTxd: Ttxdloader;
    FTxdName: string;       // se conserva: los objetos vecinos suelen compartirlo
    FMaterials: TObjectMaterials;   // los que usa DrawBare
    procedure Measure;
  public
    ID: integer;
    Marked: integer;        // el index que resalta DrawBare, o -1
    BoxMin, BoxMax: TCorner;
    Triangles: integer;
    constructor Create;
    destructor Destroy; override;
    function Load(aid: integer): boolean;
    procedure Unload;
    // Angulos en grados. zoom 1 encaja el modelo entero. BGRA, primera fila arriba.
    function Render(w, h: integer; yaw, pitch, zoom: double; out pixels: TPixelArray): boolean;
    // Lo dibuja en la escena, con la matriz que haya puesta. light: brillo, de 0 a 1.
    procedure DrawInScene(const materials: TObjectMaterials; light: single);
    procedure DrawBare;     // lo mismo, con la luz que haya
    procedure ListTextures(list: TStrings);
    function Textures: TList;   // de Ttxdloader; hay que liberar la lista
    function Size(axis: integer): double;
    function Center(axis: integer): double;
    function Radius: double;
    property Model: TDffLoader read FModel;    // nil si no hay ninguno cargado
    property Materials: TObjectMaterials read FMaterials write FMaterials;
  end;

  // Lo mismo con un prefab: sus modelos, cada uno en su sitio respecto al centro.
  TPrefabPreview = class
  private
    FPrefab: TPrefab;
    FVersion: integer;                  // el PrefabsVersion en que se cargo
    FModels: TList;                     // de TModelPreview, uno por modelo distinto
    FUsed: array of TModelPreview;      // el de cada pieza; nil si no se ha podido cargar
    procedure SetPiece(index: integer);
    procedure DrawBare;
  public
    BoxMin, BoxMax: TCorner;
    constructor Create;
    destructor Destroy; override;
    procedure Load(prefab: TPrefab);    // nada, si ya es ese
    procedure Unload;
    function Ready: boolean;            // hay algo cargado y el prefab sigue siendo ese
    function Radius: double;
    function Render(w, h: integer; yaw, pitch, zoom: double; out pixels: TPixelArray): boolean;
    procedure DrawInScene(light: single);
  end;

  Twnd_objfinder = class(TOverlayPanel)
  private
    FResults: TList;           // identificadores de los objetos mostrados
    FSearch: TEdit;
    FStatus: TLabel;
    FInfo: TMemo;
    FGallery: TTextureGallery;
    FDelay: TTimer;
    FThumbs: TModelPreview;    // para las miniaturas
    FView: TModelPreview;      // el objeto inspeccionado
    FBox: TPaintBox;
    FImage: TBitmap;
    FYaw, FPitch, FZoom: double;
    FDrag: TPoint;
    FTabs: TDarkTabs;
    FSection: TFinderSection;  // la abierta
    FKept: array[TFinderSection] of record    // como se dejo cada una
      query: string;
      place: integer;
    end;
    FPlaced: TList;            // con fsPlaced, el objeto (item) de cada resultado
    FPlacedSum: cardinal;      // para saber si el mapa ha cambiado
    FPlacedTime: QWord;
    FPeeking: boolean;         // la camara esta de visita en el objeto senalado
    FPeekItem: integer;
    FPeekFrom: TCamera;        // y de aqui venia
    FSwap: boolean;            // abierto para cambiar lo seleccionado
    FVehicles: boolean;        // solo vehiculos
    FChoosing: boolean;        // dentro de la ventana de ChooseObject
    FGhost: TModelPreview;     // el que se ve en el mapa con Shift
    FGhostId: integer;         // el ultimo que se intento cargar
    FGhostOn: boolean;
    FHoverId: integer;         // el que hay bajo el raton, y desde cuando
    FHoverTime: QWord;
    FPrefabThumbs, FPrefabView, FPrefabGhost: TPrefabPreview;
    FPrefabOn: boolean;        // se ve el ultimo en el mapa
    FListVersion: integer;     // el PrefabsVersion de la lista
    FTools: TPanel;            // los botones de los prefabs
    FAhead: TVector3f;         // lo que se ve en el centro de la vista, con Prefabs abierto
    FGhosts: TList;            // TINST de sus particulas, uno por sitio
    procedure PlaceAhead(known: boolean; const low, high: TCorner; radius: double; out place: TVector3f);
    procedure NewPlace(preview: TModelPreview; id: integer; out place: TVector3f);
    function PrefabAt(index: integer): TPrefab;
    procedure ListPrefabs(const query: string);
    procedure SelectPrefab(index: integer);
    procedure CreatePrefab_(index: integer);
    procedure PrefabPlace(preview: TPrefabPreview; out place: TVector3f);
    procedure PreviewPrefab;
    procedure RenameClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure MarkSection;
    function Inspecting: boolean;
    function HoveredItem: integer;
    function HoveredObject: integer;
    procedure SetSection(section: TFinderSection);
    function PlacedSum: cardinal;
    function PlacedInst(index: integer): TINST;
    procedure ListPlaced(const query: string);
    procedure SelectPlaced(index: integer);
    procedure DrawBox(const matrix: TMatrix4f; const low, high: TCorner);
    procedure HideGhosts;
    procedure DrawGhost(n: integer; const matrix: TMatrix4f; const materials: TObjectMaterials);
    function ActionHint: string;
    procedure ChooseClick(Sender: TObject);
    procedure SwapFor(index: integer);
    procedure SearchChange(Sender: TObject);
    procedure DelayTimer(Sender: TObject);
    procedure RunSearch;
    procedure ListResults;
    procedure MarkSaved;
    procedure ToggleSaved(index: integer);
    procedure LoadImage(index: integer; item: TTextureItem);
    procedure SelectObject(index: integer);
    procedure CreateObject(index: integer);
    procedure TabChange(Sender: TObject);
    procedure ShowTabs(recent, placed: boolean);
    procedure Reload;
    procedure UpdateView;
    procedure PaintView(Sender: TObject);
    procedure ViewMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ViewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure ViewWheel(Sender: TObject; Shift: TShiftState; WheelDelta: integer; MousePos: TPoint; var Handled: boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Open(swap: boolean = False; vehicles: boolean = False);
    // La camara va a ese objeto: uno creado o, con ipl, cualquiera del mapa.
    procedure GoToPlaced(item: integer; ipl: integer = -1);
    procedure TogglePlaced;    // se abre en "Placed"; si ya estaba, se cierra
    procedure UpdatePlaced;    // con "Placed"; ver arriba
    procedure UpdatePreview;   // vista previa en el mapa; ver arriba
    procedure DrawPreview;
    function HidesSelection: boolean;
    procedure RecentChanged;   // se ha colocado otro objeto
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_objfinder: Twnd_objfinder;

function ReadImgFile(img, index: integer): TMemoryStream;
// Entre True y False los .img se quedan abiertos, para leer varios seguidos.
procedure HoldImgFiles(hold: boolean);

type
  // Un lienzo oculto donde dibujar: el framebuffer y sus dos capas.
  THiddenCanvas = record
    id: GLuint;
    layers: array[0..1] of GLuint;
  end;

// False si la tarjeta grafica no puede. Si puede, queda puesto como destino del dibujo.
function MakeCanvas(size: integer; out canvas: THiddenCanvas): boolean;
procedure UseCanvas(id: GLuint);     // 0, la ventana
procedure FreeCanvas(var canvas: THiddenCanvas);

// Deja elegir cualquier objeto en una ventana con ese titulo. -1 si se cancela.
function ChooseObject(const title: string): integer;
// Si esta en "Saved".
function IsSavedObject(id: integer): boolean;
// Los pone en "Saved", o los quita, y lo dice. Los repetidos cuentan una vez.
procedure SaveObjects(const ids: array of integer; keep: boolean);

implementation

uses
  LazFileUtils, LazUTF8, LCLIntf, LCLType, gtadll, u_edit, u_materials, u_effects, u_gllabel, u_skin, u_rawpos, u_camerapanel, u_gamelight, u_gizmo, u_workaxes;

const
  FIRST_OBJECT = 312;     // antes van los personajes, que no se crean como objetos
  CANVAS_SIZE  = 512;     // lado del lienzo oculto; tope de Render
  VIEW_SIZE    = 230;
  TWO_SIDED    = $200000 or 4 or 8;   // Flags del .ide
  LIST_MS      = 500;     // cada cuanto se mira si han cambiado los objetos del mapa
  HOVER_MS     = 60;      // con el raton de paso no se carga cada objeto
  VIEW_FOV     = 35;
  SEARCH_HINT  = {tr} 'Object name or part of it, or its ID';
  DEFAULT_YAW  = 35;
  DEFAULT_PITCH = 25;
  FULL_LIGHT: array[0..3] of GLfloat = (1, 1, 1, 1);

  GL_FRAMEBUFFER_ = $8D40;
  GL_RENDERBUFFER_ = $8D41;
  GL_COLOR_ATTACHMENT0_ = $8CE0;
  GL_DEPTH_ATTACHMENT_ = $8D00;
  GL_FRAMEBUFFER_COMPLETE_ = $8CD5;
  GL_RGBA8_ = $8058;
  GL_DEPTH_COMPONENT24_ = $81A6;

type
  TGenProc = procedure(n: GLsizei; ids: PGLuint); stdcall;
  TBindProc = procedure(target: GLenum; id: GLuint); stdcall;
  TStorageProc = procedure(target, format: GLenum; w, h: GLsizei); stdcall;
  TAttachProc = procedure(target, attachment, rtarget: GLenum; id: GLuint); stdcall;
  TCheckProc = function(target: GLenum): GLenum; stdcall;

var
  canvas: THiddenCanvas;  // vive tanto como el contexto de OpenGL
  canvasfailed: boolean = False;
  bindframebuffer: TBindProc;

{ Lienzo oculto (framebuffer object). OpenGL12.pas es anterior a esta extension,
  por eso se piden aqui sus funciones. }
function MakeCanvas(size: integer; out canvas: THiddenCanvas): boolean;
var
  gen, genrb: TGenProc;
  bindrb: TBindProc;
  storage: TStorageProc;
  attach: TAttachProc;
  check: TCheckProc;
begin
  Result := False;
  FillChar(canvas, SizeOf(canvas), 0);
  gen     := wglGetProcAddress('glGenFramebuffersEXT');
  genrb   := wglGetProcAddress('glGenRenderbuffersEXT');
  bindrb  := wglGetProcAddress('glBindRenderbufferEXT');
  storage := wglGetProcAddress('glRenderbufferStorageEXT');
  attach  := wglGetProcAddress('glFramebufferRenderbufferEXT');
  check   := wglGetProcAddress('glCheckFramebufferStatusEXT');
  bindframebuffer := wglGetProcAddress('glBindFramebufferEXT');
  if (Assigned(gen) and Assigned(genrb) and Assigned(bindrb) and Assigned(storage) and
    Assigned(attach) and Assigned(check) and Assigned(bindframebuffer)) = False then
    exit;
  gen(1, @canvas.id);
  bindframebuffer(GL_FRAMEBUFFER_, canvas.id);
  genrb(2, @canvas.layers[0]);
  bindrb(GL_RENDERBUFFER_, canvas.layers[0]);
  storage(GL_RENDERBUFFER_, GL_RGBA8_, size, size);
  attach(GL_FRAMEBUFFER_, GL_COLOR_ATTACHMENT0_, GL_RENDERBUFFER_, canvas.layers[0]);
  bindrb(GL_RENDERBUFFER_, canvas.layers[1]);
  storage(GL_RENDERBUFFER_, GL_DEPTH_COMPONENT24_, size, size);
  attach(GL_FRAMEBUFFER_, GL_DEPTH_ATTACHMENT_, GL_RENDERBUFFER_, canvas.layers[1]);
  Result := check(GL_FRAMEBUFFER_) = GL_FRAMEBUFFER_COMPLETE_;
  if Result = False then
    FreeCanvas(canvas);
end;

procedure UseCanvas(id: GLuint);
begin
  bindframebuffer(GL_FRAMEBUFFER_, id);
end;

procedure FreeCanvas(var canvas: THiddenCanvas);
var
  delete_, deleterb: TGenProc;
begin
  UseCanvas(0);
  delete_  := wglGetProcAddress('glDeleteFramebuffersEXT');
  deleterb := wglGetProcAddress('glDeleteRenderbuffersEXT');
  if Assigned(delete_) and Assigned(deleterb) then
  begin
    delete_(1, @canvas.id);
    deleterb(2, @canvas.layers[0]);
  end;
  FillChar(canvas, SizeOf(canvas), 0);
end;

// El de las miniaturas y las vistas previas.
function BindCanvas: boolean;
begin
  if (canvas.id = 0) and not canvasfailed then
  begin
    canvasfailed := MakeCanvas(CANVAS_SIZE, canvas) = False;
    if canvasfailed then
      GtaEditor.logger.Lines.Add('Object Finder: the graphics driver cannot draw previews.');
  end;
  Result := not canvasfailed;
  if Result then
    UseCanvas(canvas.id);
end;

type
  TImgEntry = packed record
    start, blocks: longword;     // en bloques de 2048; de blocks solo valen los 16 bits bajos
    name: array[0..23] of char;
  end;

var
  imgdirs: array[0..5] of array of TImgEntry;   // el indice de cada .img: no cambia
  imgread: array[0..5] of boolean;
  imgfiles: array[0..5] of TFileStream;         // solo mientras HoldImgFiles
  imgheld: boolean = False;

procedure HoldImgFiles(hold: boolean);
var
  i: integer;
begin
  imgheld := hold;
  if hold = False then
    for i := 0 to High(imgfiles) do
      FreeAndNil(imgfiles[i]);
end;

// Directamente, sin GTAINTERFACE: esa vuelve a leer el indice entero cada vez que se cambia
// de .img. nil si no es de los de San Andreas o no se puede abrir.
function ReadDirect(img, index: integer): TMemoryStream;
var
  f: TFileStream;
  head: packed record magic: array[0..3] of char; count: longword; end;
begin
  Result := nil;
  try
    if imgfiles[img] = nil then
      imgfiles[img] := TFileStream.Create(ChangeFileExt(city.imgfile[img], '.img'), fmOpenRead or fmShareDenyNone);
    f := imgfiles[img];
    if imgread[img] = False then
    begin
      f.Position := 0;
      f.ReadBuffer(head, SizeOf(head));
      if (head.magic = 'VER2') and (head.count > 0) and (head.count < $100000) then
      begin
        SetLength(imgdirs[img], head.count);
        f.ReadBuffer(imgdirs[img][0], head.count * SizeOf(TImgEntry));
      end;
      imgread[img] := True;
    end;
    if index < Length(imgdirs[img]) then
    begin
      Result := TMemoryStream.Create;
      Result.Size := int64(imgdirs[img][index].blocks and $FFFF) * 2048;
      f.Position  := int64(imgdirs[img][index].start) * 2048;
      f.Read(Result.Memory^, Result.Size);
    end;
  except
    on Exception do
    begin
      imgdirs[img] := nil;
      FreeAndNil(Result);
    end;
  end;
  if imgheld = False then
    FreeAndNil(imgfiles[img]);
end;

// Lee un archivo del IMG indicado.
function ReadImgFile(img, index: integer): TMemoryStream;
begin
  Result := ReadDirect(img, index);
  if Result <> nil then
    exit;
  GtaEditor.switch2img(img);
  Result := TMemoryStream.Create;
  Result.Size := int64(IMGGetThisFile(index).sizeblocks) * 2048;
  IMGExportBuffer(index, Result.Memory);
end;

// Media diagonal de una caja.
function RadiusOf(const low, high: TCorner): double;
begin
  Result := Max(0.05, Sqrt(Sqr(high[0] - low[0]) + Sqr(high[1] - low[1]) + Sqr(high[2] - low[2])) / 2);
end;

type
  TDrawScene = procedure of object;

// Lo que dibuja draw, que ocupa esa caja, en el lienzo oculto. Ver TModelPreview.Render.
function RenderScene(w, h: integer; yaw, pitch, zoom: double; const low, high: TCorner; draw: TDrawScene;
  out pixels: TPixelArray): boolean;
var
  y: integer;
  distance, radius: double;
  raw: TPixelArray;
begin
  Result := False;
  pixels := nil;
  w := Min(w, CANVAS_SIZE);
  h := Min(h, CANVAS_SIZE);
  if BindCanvas = False then
    exit;

  radius := RadiusOf(low, high);
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glMatrixMode(GL_PROJECTION);
  glPushMatrix;
  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  try
    glViewport(0, 0, w, h);
    glDisable(GL_SCISSOR_TEST);
    // la misma luz que en el mapa: sin ella algunos objetos salen negros
    glEnable(GL_LIGHTING);
    glDisable(GL_LIGHT0);
    glDisable(GL_LIGHT1);
    glLightModelfv(GL_LIGHT_MODEL_AMBIENT, @FULL_LIGHT);
    glEnable(GL_COLOR_MATERIAL);
    glColorMaterial(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE);
    PrelitLight(1);
    glDisable(GL_CULL_FACE);
    glDisable(GL_FOG);
    glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
    glEnable(GL_DEPTH_TEST);
    glDepthMask(True);
    glColorMask(True, True, True, True);
    glClearColor(0.33, 0.36, 0.39, 1);
    glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);

    distance := radius / Sin(DegToRad(VIEW_FOV / 2)) / zoom;
    glMatrixMode(GL_PROJECTION);
    glLoadIdentity;
    gluPerspective(VIEW_FOV, w / h, Max(0.01, distance / 100), distance + radius * 4);
    glMatrixMode(GL_MODELVIEW);
    glLoadIdentity;
    glTranslatef(0, 0, -distance);
    glRotatef(pitch - 90, 1, 0, 0);
    glRotatef(yaw, 0, 0, 1);
    glTranslatef(-(low[0] + high[0]) / 2, -(low[1] + high[1]) / 2, -(low[2] + high[2]) / 2);

    draw;

    SetLength(raw, w * h);
    glPixelStorei(GL_PACK_ALIGNMENT, 4);
    glReadPixels(0, 0, w, h, GL_BGRA_EXT, GL_UNSIGNED_BYTE, @raw[0]);
    SetLength(pixels, w * h);
    for y := 0 to h - 1 do
      Move(raw[(h - 1 - y) * w], pixels[y * w], w * 4);
    Result := True;
  finally
    glMatrixMode(GL_PROJECTION);
    glPopMatrix;
    glMatrixMode(GL_MODELVIEW);
    glPopMatrix;
    glPopAttrib;
    UseCanvas(0);
  end;
end;

{ TModelPreview }

constructor TModelPreview.Create;
begin
  ID     := -1;
  Marked := -1;
end;

destructor TModelPreview.Destroy;
begin
  Unload;
  if FTxd <> nil then
    FTxd.unload;
  FTxd.Free;
  inherited;
end;

procedure TModelPreview.Unload;
begin
  if FModel <> nil then
    FModel.Unload;
  FreeAndNil(FModel);
  ID := -1;
end;

function TModelPreview.Load(aid: integer): boolean;
var
  fobj: Pobjs;
  ms: TMemoryStream;
  txd: string;
begin
  Unload;
  Result := False;
  fobj := findIDE(aid, True);
  if (fobj = nil) or ((aid <> SKIN_ID) and ((fobj^.modelinimg = -1) or (fobj^.Modelidx = -1))) then
    exit;

  if aid = SKIN_ID then
    try
      ms := SkinModel(working_gta_dir);
    except
      exit;    // sin player.img no hay con que montarlo
    end
  else
    ms := ReadImgFile(fobj^.modelinimg, fobj^.Modelidx);
  FModel := TDffLoader.Create;
  try
    try
      FModel.LoadFromStream(ms);
      if Length(FModel.Clump) = 0 then
        Abort;
      if (aid >= 400) and (aid <= 611) then
        FModel.ChooseExtras(fobj^.CompRules);
      FModel.primcolor := city.colors.colors[1];
      FModel.seccolor  := city.colors.colors[1];
      Measure;
      ID := aid;
    except
      on Exception do // modelo danado o de un formato que el editor no lee
      begin
        Unload;
        exit;
      end;
    end;
  finally
    ms.Free;
  end;
  Result := True;

  txd := fobj^.TextureName;
  if aid = SKIN_ID then
    txd := SKIN_NAME;
  if (FTxd <> nil) and SameText(FTxdName, txd) then
    exit;
  if FTxd <> nil then
    FTxd.unload;
  FreeAndNil(FTxd);
  FTxdName := txd;
  if (aid <> SKIN_ID) and ((fobj^.txdinimg = -1) or (fobj^.Textureidx = -1)) then
    exit;
  if aid = SKIN_ID then
    try
      ms := SkinTextures(working_gta_dir);
    except
      exit;
    end
  else
    ms := ReadImgFile(fobj^.txdinimg, fobj^.Textureidx);
  FTxd := Ttxdloader.Create;
  try
    try
      FTxd.loadfromstream(ms, FTxdName + '.txd');
    except
      on Exception do
        FreeAndNil(FTxd); // se vera sin texturas
    end;
  finally
    ms.Free;
  end;
end;

// Caja que ocupa el modelo, con cada pieza en su sitio.
procedure TModelPreview.Measure;
var
  a, v, axis, frame, geo, steps, i: integer;
  p, q: array[0..2] of single;
  first: boolean;
begin
  first := True;
  Triangles := 0;
  FillChar(BoxMin, SizeOf(BoxMin), 0);
  FillChar(BoxMax, SizeOf(BoxMax), 0);

  with FModel.Clump[0] do
    for a := 0 to High(Atomic) do
    begin
      geo := integer(Atomic[a].Data.GeometryNum);
      if (geo < 0) or (geo > High(GeometryList.Geometry)) or FModel.HiddenExtra(integer(Atomic[a].Data.FrameNum)) then
        continue;
      for i := 0 to High(GeometryList.Geometry[geo].MaterialSplit.Split) do
        if GeometryList.Geometry[geo].MaterialSplit.Header.TriagleFormat = 0 then
          Inc(Triangles, Length(GeometryList.Geometry[geo].MaterialSplit.Split[i].Index) div 3)
        else
          Inc(Triangles, Max(0, Length(GeometryList.Geometry[geo].MaterialSplit.Split[i].Index) - 2));

      for v := 0 to High(GeometryList.Geometry[geo].Data.Vertex) do
      begin
        for axis := 0 to 2 do
          p[axis] := GeometryList.Geometry[geo].Data.Vertex[v][axis];

        frame := integer(Atomic[a].Data.FrameNum);
        steps := 0;
        while (frame >= 0) and (frame <= High(FrameList.Data.Frame)) and (steps < 64) do
        begin
          for axis := 0 to 2 do
            q[axis] := FrameList.Data.Frame[frame].matrix4[0][axis] * p[0] +
              FrameList.Data.Frame[frame].matrix4[1][axis] * p[1] +
              FrameList.Data.Frame[frame].matrix4[2][axis] * p[2] +
              FrameList.Data.Frame[frame].matrix4[3][axis];
          p     := q;
          frame := FrameList.Data.Frame[frame].Parent;
          Inc(steps);
        end;

        for axis := 0 to 2 do
        begin
          if first or (p[axis] < BoxMin[axis]) then
            BoxMin[axis] := p[axis];
          if first or (p[axis] > BoxMax[axis]) then
            BoxMax[axis] := p[axis];
        end;
        first := False;
      end;
    end;
end;

function TModelPreview.Size(axis: integer): double;
begin
  Result := BoxMax[axis] - BoxMin[axis];
end;

function TModelPreview.Center(axis: integer): double;
begin
  Result := (BoxMax[axis] + BoxMin[axis]) / 2;
end;

function TModelPreview.Radius: double;
begin
  Result := RadiusOf(BoxMin, BoxMax);
end;

// Donde buscar sus texturas, en el mismo orden que en el mapa. Hay que liberar la lista.
function TModelPreview.Textures: TList;
var
  i: integer;
begin
  Result := TList.Create;
  if FTxd <> nil then
    Result.Add(FTxd)
  else if SameText(FTxdName, 'particle') then   // no esta en ningun .img: se carga al abrir
    Result.Add((GtaObject.Components[particletxd] as TTxdUnit).texture);
  if (GtaObject.Components[vehicletxd] as TTxdUnit).texture <> nil then
    Result.Add((GtaObject.Components[vehicletxd] as TTxdUnit).texture);
  if city.globaltextures <> nil then
    for i := 0 to city.globaltextures.Count - 1 do
      if TTxdUnit(city.globaltextures[i]).texture <> nil then
        Result.Add(TTxdUnit(city.globaltextures[i]).texture);
end;

procedure TModelPreview.DrawInScene(const materials: TObjectMaterials; light: single);
var
  list: TList;
begin
  if FModel = nil then
    exit;
  list := Textures;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  try
    glEnable(GL_LIGHTING);
    // como Render: una luz pareja, y la guardada en el modelo. Con GameLit, la que ya hay
    if GameLit = False then
    begin
      glDisable(GL_LIGHT0);
      glDisable(GL_LIGHT1);
      glLightModelfv(GL_LIGHT_MODEL_AMBIENT, @FULL_LIGHT);
    end;
    FModel.FixLight := FixedLight(ID);
    glEnable(GL_COLOR_MATERIAL);
    glColorMaterial(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE);
    // las caras de atras, solo en los modelos en que las muestra el mapa
    if findIDE(ID, False).Flags and TWO_SIDED <> 0 then
      glDisable(GL_CULL_FACE)
    else
      glEnable(GL_CULL_FACE);
    glEnable(GL_DEPTH_TEST);
    glDepthMask(True);
    PrelitLight(light);
    AlphaAbove(AlphaLimit(ID));
    if Length(materials) > 0 then
      DrawWithMaterials(FModel, materials, -1, list, 0, False)
    else
      FModel.glDraw(list, False, 0, False, ID <= 611);
    PrelitLight(0);
  finally
    glPopAttrib;
    list.Free;
  end;
end;

procedure TModelPreview.DrawBare;
var
  list: TList;
begin
  list := Textures;
  try
    AlphaAbove(AlphaLimit(ID));
    if (Length(FMaterials) > 0) or (Marked >= 0) then
      DrawWithMaterials(FModel, FMaterials, Marked, list, 0, False)
    else
      FModel.glDraw(list, False, 0, False, ID <= 611);
  finally
    list.Free;
  end;
end;

function TModelPreview.Render(w, h: integer; yaw, pitch, zoom: double; out pixels: TPixelArray): boolean;
begin
  pixels := nil;
  Result := (FModel <> nil) and RenderScene(w, h, yaw, pitch, zoom, BoxMin, BoxMax, DrawBare, pixels);
end;

procedure TModelPreview.ListTextures(list: TStrings);
var
  g, m: integer;
  name: string;
begin
  if FModel = nil then
    exit;
  with FModel.Clump[0].GeometryList do
    for g := 0 to High(Geometry) do
      for m := 0 to High(Geometry[g].MaterialList.Material) do
      begin
        name := Geometry[g].MaterialList.Material[m].Texture.Name;
        if (name <> '') and (list.IndexOf(name) = -1) then
          list.Add(name);
      end;
end;

{ TPrefabPreview }

constructor TPrefabPreview.Create;
begin
  FModels := TList.Create;
end;

destructor TPrefabPreview.Destroy;
begin
  Unload;
  FModels.Free;
  inherited;
end;

procedure TPrefabPreview.Unload;
var
  i: integer;
begin
  for i := 0 to FModels.Count - 1 do
    TModelPreview(FModels[i]).Free;
  FModels.Clear;
  FUsed   := nil;
  FPrefab := nil;
end;

function TPrefabPreview.Ready: boolean;
begin
  Result := (FPrefab <> nil) and (FVersion = PrefabsVersion);
end;

procedure TPrefabPreview.Load(prefab: TPrefab);
var
  i, k, axis: integer;
  model: TModelPreview;
  matrix: TMatrix4f;
  corner: TCorner;
  value: single;
  first: boolean;
begin
  if Ready and (FPrefab = prefab) then
    exit;
  Unload;
  FPrefab  := prefab;
  FVersion := PrefabsVersion;
  FillChar(BoxMin, SizeOf(BoxMin), 0);
  FillChar(BoxMax, SizeOf(BoxMax), 0);
  first := True;
  SetLength(FUsed, Length(prefab.pieces));
  for i := 0 to High(prefab.pieces) do
  begin
    FUsed[i] := nil;
    for k := 0 to i - 1 do
      if prefab.pieces[k].id = prefab.pieces[i].id then
        FUsed[i] := FUsed[k];
    model := FUsed[i];
    if model = nil then
    begin
      model := TModelPreview.Create;
      if model.Load(prefab.pieces[i].id) = False then
      begin
        model.Free;
        continue;
      end;
      FModels.Add(model);
      FUsed[i] := model;
    end;
    matrix := prefab.pieces[i].Matrix;
    for k := 0 to 7 do
    begin
      for axis := 0 to 2 do
        if Odd(k shr axis) then
          corner[axis] := model.BoxMax[axis]
        else
          corner[axis] := model.BoxMin[axis];
      for axis := 0 to 2 do
      begin
        value := matrix[0][axis] * corner[0] + matrix[1][axis] * corner[1] + matrix[2][axis] * corner[2] + matrix[3][axis];
        if first or (value < BoxMin[axis]) then
          BoxMin[axis] := value;
        if first or (value > BoxMax[axis]) then
          BoxMax[axis] := value;
      end;
      first := False;
    end;
  end;
end;

function TPrefabPreview.Radius: double;
begin
  Result := RadiusOf(BoxMin, BoxMax);
end;

// Deja puestos su matriz y, si es un vehiculo, sus colores.
procedure TPrefabPreview.SetPiece(index: integer);
var
  matrix: TMatrix4f;

  function Color(number: integer): integer;
  begin
    Result := number;
    if (number < 0) or (number > High(city.colors.colors)) then
      Result := 1;
  end;

begin
  matrix := FPrefab.pieces[index].Matrix;
  glMultMatrixf(@matrix[0, 0]);
  FUsed[index].FModel.primcolor := city.colors.colors[Color(FPrefab.pieces[index].carcolor1)];
  FUsed[index].FModel.seccolor  := city.colors.colors[Color(FPrefab.pieces[index].carcolor2)];
  FUsed[index].FMaterials       := FPrefab.pieces[index].newmaterials;
end;

procedure TPrefabPreview.DrawBare;
var
  i: integer;
begin
  for i := 0 to High(FUsed) do
    if FUsed[i] <> nil then
    begin
      glPushMatrix;
      SetPiece(i);
      FUsed[i].DrawBare;
      glPopMatrix;
    end;
end;

procedure TPrefabPreview.DrawInScene(light: single);
var
  i: integer;
begin
  if Ready then
    for i := 0 to High(FUsed) do
      if FUsed[i] <> nil then
      begin
        glPushMatrix;
        SetPiece(i);
        FUsed[i].DrawInScene(FUsed[i].FMaterials, light);
        glPopMatrix;
      end;
end;

function TPrefabPreview.Render(w, h: integer; yaw, pitch, zoom: double; out pixels: TPixelArray): boolean;
begin
  pixels := nil;
  Result := Ready and (FModels.Count > 0) and RenderScene(w, h, yaw, pitch, zoom, BoxMin, BoxMax, DrawBare, pixels);
end;

{ Twnd_objfinder }

constructor Twnd_objfinder.Create(AOwner: TComponent);
var
  top, bottom, side: TPanel;
  split: TDarkSplitter;
begin
  inherited Create(AOwner);
  FResults := TList.Create;
  FPlaced  := TList.Create;
  FThumbs  := TModelPreview.Create;
  FView    := TModelPreview.Create;
  FGhost   := TModelPreview.Create;
  FGhosts  := TList.Create;
  FGhostId := -1;
  FHoverId := -1;
  FPrefabThumbs := TPrefabPreview.Create;
  FPrefabView   := TPrefabPreview.Create;
  FPrefabGhost  := TPrefabPreview.Create;

  Title := Tr('Object Finder');
  FTabs := TDarkTabs.Make(Self, 28, TabChange);
  FTabs.Add(Tr('All objects'));
  FTabs.Add(Tr('Recent'), Tr('The last ones you placed or selected'));
  FTabs.Add(Tr('Saved'), Tr('Right-click an object to save it, or to remove it'));
  FTabs.Add(Tr('Placed'), Tr('The ones on your map'));
  FTabs.Add(Tr('Prefabs'));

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
  FSearch.TextHint := Tr(SEARCH_HINT);
  FSearch.OnChange := SearchChange;

  FStatus := TLabel.Create(Self);
  FStatus.Parent := top;
  FStatus.Font.Color := OVERLAY_DIM;
  FStatus.SetBounds(2, 35, 300, 15);

  bottom := TPanel.Create(Self);
  bottom.Parent := Self;
  bottom.Align  := alBottom;
  bottom.Height := VIEW_SIZE;
  bottom.BevelOuter  := bvNone;
  bottom.ParentColor := True;
  bottom.Constraints.MinHeight := 120;

  FBox := TPaintBox.Create(Self);
  FBox.Parent  := bottom;
  FBox.Align   := alLeft;
  FBox.Width   := VIEW_SIZE;
  FBox.Cursor  := crSizeAll;
  FBox.OnPaint := PaintView;
  FBox.OnMouseDown  := ViewMouseDown;
  FBox.OnMouseMove  := ViewMouseMove;
  FBox.OnMouseWheel := ViewWheel;

  side := TPanel.Create(Self);
  side.Parent := bottom;
  side.Align  := alClient;
  side.BevelOuter  := bvNone;
  side.ParentColor := True;

  FTools := TPanel.Create(Self);
  FTools.Parent  := side;
  FTools.Align   := alBottom;
  FTools.Height  := 30;
  FTools.BevelOuter  := bvNone;
  FTools.ParentColor := True;
  FTools.Visible := False;
  MakeButton(FTools, Tr('Rename'), RenameClick).SetBounds(8, 6, 80, 22);
  MakeButton(FTools, Tr('Delete'), DeleteClick).SetBounds(92, 6, 80, 22);

  FInfo := TMemo.Create(Self);
  FInfo.Parent   := side;
  FInfo.Align    := alClient;
  FInfo.ReadOnly := True;
  FInfo.WordWrap := False;
  FInfo.ScrollBars := ssAutoBoth;
  StyleField(FInfo);

  split := TDarkSplitter.Create(Self);
  split.Parent := Self;
  split.Align  := alBottom;

  FGallery := TTextureGallery.Create(Self);
  FGallery.Parent     := Self;
  FGallery.Align      := alClient;
  FGallery.CanEnlarge := False;
  FGallery.OnLoad     := LoadImage;
  FGallery.OnSelect   := SelectObject;
  FGallery.OnActivate := CreateObject;
  FGallery.OnMark     := ToggleSaved;

  // Espera a que se deje de escribir antes de buscar.
  FDelay := TTimer.Create(Self);
  FDelay.Enabled  := False;
  FDelay.Interval := 250;
  FDelay.OnTimer  := DelayTimer;
end;

destructor Twnd_objfinder.Destroy;
begin
  FImage.Free;
  FPrefabThumbs.Free;
  FPrefabView.Free;
  FPrefabGhost.Free;
  FView.Free;
  FThumbs.Free;
  HideGhosts;       // no se liberan: ver TEffects.Place
  FGhosts.Free;
  FGhost.Free;
  FResults.Free;
  FPlaced.Free;
  inherited;
end;

procedure Twnd_objfinder.Open(swap, vehicles: boolean);
var
  changed: boolean;
begin
  changed := (FSwap <> swap) or (FVehicles <> vehicles);
  if FVehicles <> vehicles then
  begin
    FSearch.Text := '';     // lo buscado entre objetos no sirve entre vehiculos
    FKept[fsAll].query := '';
  end;
  FSwap     := swap;
  FVehicles := vehicles;
  if vehicles and not swap then
    Title := Tr('Choose a vehicle')
  else if swap then
    Title := Tr('Swap for...')
  else
    Title := Tr('Object Finder');
  ShowTabs(not vehicles, not (swap or vehicles));   // se cambia por un tipo de objeto, no por uno del mapa
  if (swap and (FSection in [fsPlaced, fsPrefabs])) or (vehicles and (FSection <> fsAll)) then
    SetSection(fsAll);
  ShowOver(GtaEditor.GlPanel);
  if changed or (FResults.Count = 0) then
    RunSearch
  else if FSection <> fsAll then
    Reload
  else
    MarkSaved;   // se ha podido guardar alguno al elegir un piso
  FSearch.SetFocus;
  FSearch.SelectAll;
end;

// "recent" vale tambien para "Saved", y placed, para "Prefabs".
procedure Twnd_objfinder.ShowTabs(recent, placed: boolean);
begin
  FTabs.Visible := recent;
  FTabs.Top     := 20;      // al volver a verse, encima del campo de buscar
  FTabs.Shown[Ord(fsPlaced)]  := placed;
  FTabs.Shown[Ord(fsPrefabs)] := placed;
end;

function Twnd_objfinder.ActionHint: string;
begin
  if FSection = fsPlaced then
    Result := Tr('Click selects, double-click goes to it, Shift shows it.')
  else if (FSection = fsSaved) and not (FChoosing or FSwap) then
    Result := Tr('Shift previews, double-click creates.')
  else if FChoosing or (FVehicles and not FSwap) then
    Result := Tr('Double-click chooses it.')
  else if FSwap then
    Result := Tr('Shift previews, double-click swaps (Ctrl keeps this open).')
  else
    Result := Tr('Shift previews, double-click creates (Ctrl keeps this open).');
end;

procedure Twnd_objfinder.SearchChange(Sender: TObject);
begin
  FDelay.Enabled := False;
  FDelay.Enabled := True;
end;

procedure Twnd_objfinder.DelayTimer(Sender: TObject);
begin
  RunSearch;
end;

function SavedObjects: TStringList; forward;

// La misma lista, puesta al dia, sin moverse de donde estaba.
procedure Twnd_objfinder.Reload;
var
  place: integer;
begin
  place := FGallery.Scrolled;
  RunSearch;
  FGallery.ScrollTo(place);
end;

procedure Twnd_objfinder.RunSearch;
begin
  ListResults;
  MarkSaved;
end;

procedure Twnd_objfinder.ListResults;
var
  query, name: string;
  pass, i, p: integer;
  kept: TStringList;
begin
  FDelay.Enabled := False;
  query := lowercase(Trim(FSearch.Text));
  FGallery.Clear;
  FResults.Clear;
  FPlaced.Clear;

  if FSection = fsPlaced then
  begin
    ListPlaced(query);
    exit;
  end;
  if FSection = fsPrefabs then
  begin
    ListPrefabs(query);
    exit;
  end;

  if FSection in [fsRecent, fsSaved] then
  begin
    kept := GtaEditor.recents;
    if FSection = fsSaved then
      kept := SavedObjects;
    for i := kept.Count - 1 downto 0 do
    begin
      p := StrToIntDef(kept[i], -1);
      if (p < 0) or (p > High(mainidelist)) or (mainidelist[p] = nil) then
        continue;
      name := mainidelist[p].ModelName;
      if (query = '') or (query = IntToStr(p)) or (Pos(query, lowercase(name)) > 0) then
      begin
        FResults.Add(Pointer(PtrInt(p)));
        FGallery.AddPending(name, '', 0, 0, 'ID ' + IntToStr(p), IntToStr(p));
      end;
    end;
    if FSection = fsSaved then
      FStatus.Caption := Format(Tr('%d saved. Right-click removes. '), [FResults.Count]) + ActionHint
    else
      FStatus.Caption := Format(Tr('%d placed or selected lately. '), [FResults.Count]) + ActionHint;
    if query <> '' then
      FGallery.EndLoad(Tr('No object here matches that name.'))
    else if FSection = fsSaved then
      FGallery.EndLoad(Tr('Right-click an object to save it here.'))
    else
      FGallery.EndLoad(Tr('You have not placed or selected any object yet.'));
    exit;
  end;

  // Primero el ID exacto y los que empiezan por el texto; luego los que lo contienen.
  for pass := 1 to 2 do
    for i := FIRST_OBJECT to High(mainidelist) do
      if (mainidelist[i] <> nil) and ((FVehicles = False) or IsVehicleId(i)) then
      begin
        name := mainidelist[i].ModelName;
        if (query = '') or (query = IntToStr(i)) then
          p := 1
        else
          p := Pos(query, lowercase(name));
        if ((pass = 1) and (p = 1)) or ((pass = 2) and (p > 1)) then
        begin
          FResults.Add(Pointer(PtrInt(i)));
          FGallery.AddPending(name, '', 0, 0, 'ID ' + IntToStr(i), IntToStr(i));
        end;
      end;

  FStatus.Caption := Format(Tr('%d found. '), [FResults.Count]) + ActionHint;
  if FVehicles then
    FGallery.EndLoad(Tr('No vehicle matches that name.'))
  else
    FGallery.EndLoad(Tr('No object matches that name.'));
end;

{ ---- Guardados ---- }

var
  saved: TStringList;     // ID; el ultimo guardado, al final

// Los guardados, que se leen la primera vez.
function SavedObjects: TStringList;
var
  i: integer;
begin
  if saved = nil then
  begin
    saved := TStringList.Create;
    if FileExists(ChangeFileExt(Application.ExeName, '_saved')) then
      saved.LoadFromFile(ChangeFileExt(Application.ExeName, '_saved'));
    for i := saved.Count - 1 downto 0 do
      if StrToIntDef(saved[i], -1) < 0 then
        saved.Delete(i);
  end;
  Result := saved;
end;

function IsSavedObject(id: integer): boolean;
begin
  Result := SavedObjects.IndexOf(IntToStr(id)) <> -1;
end;

procedure SaveObjects(const ids: array of integer; keep: boolean);
var
  i, count: integer;
  text: string;
begin
  count := 0;
  for i := 0 to High(ids) do
    if IsSavedObject(ids[i]) <> keep then
    begin
      if keep then
        SavedObjects.Add(IntToStr(ids[i]))
      else
        SavedObjects.Delete(SavedObjects.IndexOf(IntToStr(ids[i])));
      text := mainidelist[ids[i]].ModelName;
      Inc(count);
    end;
  if count = 0 then
    exit;
  if count > 1 then
    text := Format(Tr('%d objects'), [count]);
  try
    SavedObjects.SaveToFile(ChangeFileExt(Application.ExeName, '_saved'));
    if keep then
      ShowToast(Tr('Saved: ') + text)
    else
      ShowToast(Tr('Removed from Saved: ') + text);
  except
    on EStreamError do
      ShowToast(Tr('The saved objects could not be written to disk'));
  end;
end;

// Pone los corazones.
procedure Twnd_objfinder.MarkSaved;
var
  i, id: integer;
  kept: array of boolean;     // por ID: con la lista entera, buscar cada uno tarda
begin
  if FSection = fsPrefabs then
    exit;
  SetLength(kept, Length(mainidelist));
  for i := 0 to SavedObjects.Count - 1 do
  begin
    id := StrToInt(SavedObjects[i]);
    if id < Length(kept) then
      kept[id] := True;
  end;
  for i := 0 to FResults.Count - 1 do
    FGallery.Item(i).Marked := kept[PtrInt(FResults[i])];
  FGallery.Redraw;
end;

// Clic derecho en una miniatura.
procedure Twnd_objfinder.ToggleSaved(index: integer);
var
  id: integer;
begin
  if FSection = fsPrefabs then
    exit;
  id := PtrInt(FResults[index]);
  SaveObjects([id], not IsSavedObject(id));
  if FSection <> fsSaved then
    MarkSaved     // en "Placed" puede salir varias veces
  else
    Reload;
end;

{ ---- Prefabs ---- }

procedure Twnd_objfinder.ListPrefabs(const query: string);
var
  i: integer;
begin
  LoadPrefabs;
  FListVersion := PrefabsVersion;
  for i := 0 to High(Prefabs) do
    if (query = '') or (UTF8Pos(UTF8LowerCase(query), UTF8LowerCase(Prefabs[i].name)) > 0) then
    begin
      FResults.Add(Pointer(PtrInt(i)));
      FGallery.AddPending(Prefabs[i].name, '', 0, 0, Format(Tr('%d objects'), [Length(Prefabs[i].pieces)]));
    end;
  FStatus.Caption := Format(Tr('%d saved. '), [FResults.Count]) + ActionHint;
  if Length(Prefabs) = 0 then
    FGallery.EndLoad(Tr('Select a group and press "Create prefab" in Object options.'))
  else
    FGallery.EndLoad(Tr('No prefab matches that name.'));
end;

// El prefab de un resultado, o nil. Los de una lista anterior a algun cambio no valen.
function Twnd_objfinder.PrefabAt(index: integer): TPrefab;
begin
  Result := nil;
  if (FSection = fsPrefabs) and (FListVersion = PrefabsVersion) and (index >= 0) and (index < FResults.Count) then
    Result := Prefabs[PtrInt(FResults[index])];
end;

procedure Twnd_objfinder.SelectPrefab(index: integer);
var
  prefab: TPrefab;
  names: TStringList;
  i, k: integer;
  name: string;
begin
  prefab := PrefabAt(index);
  if prefab = nil then
    exit;
  if (FPrefabView.Ready = False) or (FPrefabView.FPrefab <> prefab) then
  begin
    FPrefabView.Load(prefab);
    FYaw   := DEFAULT_YAW;
    FPitch := DEFAULT_PITCH;
    FZoom  := 1;
  end;
  UpdateView;

  names := TStringList.Create;
  try
    // cuantos lleva de cada modelo
    for i := 0 to High(prefab.pieces) do
    begin
      name := GtaEditor.selectionname(1, prefab.pieces[i].id);
      k    := names.IndexOf(name);
      if k = -1 then
        names.AddObject(name, TObject(PtrInt(1)))
      else
        names.Objects[k] := TObject(PtrInt(names.Objects[k]) + 1);
    end;
    for i := 0 to names.Count - 1 do
      names[i] := Format('%d x %s', [PtrInt(names.Objects[i]), names[i]]);
    names.Insert(0, prefab.name);
    names.Insert(1, '');
    names.Insert(2, Format(Tr('Objects: %d'), [Length(prefab.pieces)]));
    names.Insert(3, Format(Tr('Size: %.2f x %.2f x %.2f'), [FPrefabView.BoxMax[0] - FPrefabView.BoxMin[0],
      FPrefabView.BoxMax[1] - FPrefabView.BoxMin[1], FPrefabView.BoxMax[2] - FPrefabView.BoxMin[2]]));
    names.Insert(4, Format(Tr('Placed on the map: %d'), [CountPlaced(prefab.name)]));
    names.Insert(5, '');
    FInfo.Lines.Assign(names);
    FInfo.SelStart := 0;
  finally
    names.Free;
  end;
end;

// La caja de algo recien creado: con los ejes propios nace girado como ellos. El giro es
// alrededor de su origen, asi que tambien cambia de sitio su centro.
procedure TurnedBox(const boxmin, boxmax: TCorner; out low, high: TCorner);
var
  axes: TAxes;
  i, k: integer;
  center, half: double;
begin
  low  := boxmin;
  high := boxmax;
  if WorkAxes.Active = False then
    exit;
  axes := WorkAxes.Axes;
  for k := 0 to 2 do
  begin
    center := 0;
    half   := 0;
    for i := 0 to 2 do
    begin
      center := center + axes[i][k] * (boxmin[i] + boxmax[i]) / 2;
      half   := half + Abs(axes[i][k]) * (boxmax[i] - boxmin[i]) / 2;
    end;
    low[k]  := center - half;
    high[k] := center + half;
  end;
end;

// Como un objeto, pero si antes hay algo en el centro de la vista se apoya ahi: uno grande
// va lejos y quedaria bajo el suelo.
procedure Twnd_objfinder.PrefabPlace(preview: TPrefabPreview; out place: TVector3f);
const
  NEAREST = 3;    // metros; mas cerca no se veria
var
  k: integer;
  away, reach: double;
  low, high: TCorner;
begin
  TurnedBox(preview.BoxMin, preview.BoxMax, low, high);
  PlaceAhead(True, low, high, preview.Radius, place);
  away  := 0;
  reach := 0;
  for k := 0 to 2 do
  begin
    away  := away + Sqr(FAhead[k] - Camera.Position[k]);
    reach := reach + Sqr(place[k] + (low[k] + high[k]) / 2 - Camera.Position[k]);
  end;
  if (away < Sqr(NEAREST)) or (away > reach) then
    exit;
  for k := 0 to 1 do
    place[k] := FAhead[k] - (low[k] + high[k]) / 2;
  place[2] := FAhead[2] - low[2];
end;

// Lo pone en el mapa, delante de la camara.
procedure Twnd_objfinder.CreatePrefab_(index: integer);
var
  prefab: TPrefab;
  place: TVector3f;
begin
  prefab := PrefabAt(index);
  if prefab = nil then
    exit;
  PrefabPlace(FPrefabView, place);
  PlacePrefab(prefab, place);
  FStatus.Caption := Format(Tr('Created %s.'), [prefab.name]);
  if GetKeyState(VK_CONTROL) >= 0 then
    HidePanel;
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
end;

procedure Twnd_objfinder.RenameClick(Sender: TObject);
var
  prefab: TPrefab;
  name, error: string;
begin
  prefab := PrefabAt(FGallery.Selected);
  if prefab = nil then
  begin
    ShowToast(Tr('Click a prefab first'));
    exit;
  end;
  name := prefab.name;
  if InputQuery(Tr('Rename prefab'), Tr('New name'), name) = False then
    exit;
  if RenamePrefab(prefab, CleanPrefabName(name), error) = False then
    MessageDlg(error + '.', mtInformation, [mbOK], 0);
  FInfo.Clear;
  RunSearch;
  UpdateView;
end;

procedure Twnd_objfinder.DeleteClick(Sender: TObject);
var
  prefab: TPrefab;
begin
  prefab := PrefabAt(FGallery.Selected);
  if prefab = nil then
  begin
    ShowToast(Tr('Click a prefab first'));
    exit;
  end;
  if MessageDlg(Tr('Delete the prefab ') + prefab.name + Tr('? This cannot be undone.') + LineEnding +
    Tr('The ones already on the map are kept.'), mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then
    exit;
  if DeletePrefab(prefab) = False then
    MessageDlg(Tr('The file could not be deleted.'), mtError, [mbOK], 0);
  FInfo.Clear;
  RunSearch;
  UpdateView;
end;

{ ---- Objetos colocados ---- }

// El objeto del mapa de un resultado de "Placed"; nil si ya no esta.
function Twnd_objfinder.PlacedInst(index: integer): TINST;
var
  item: integer;
begin
  Result := nil;
  if (FSection <> fsPlaced) or (index < 0) or (index >= FPlaced.Count) then
    exit;
  item := PtrInt(FPlaced[index]);
  if GtaEditor.objectexists(High(city.IPL), item) and
    (city.IPL[High(city.IPL)].InstObjects[item].id = PtrInt(FResults[index])) then
    Result := city.IPL[High(city.IPL)].InstObjects[item];
end;

// Cambia al crear, borrar o cambiar de tipo o de nota algun objeto.
function Twnd_objfinder.PlacedSum: cardinal;
var
  i: integer;
  sum: int64;
begin
  sum := 0;
  for i := 0 to High(city.IPL[High(city.IPL)].InstObjects) do
    with city.IPL[High(city.IPL)].InstObjects[i] do
      if added and not deleted and not IsRawPos(city.IPL[High(city.IPL)].InstObjects[i]) then
        sum := (sum * 31 + i * 7 + id + Length(note)) and $FFFFFFFF;
  Result := sum;
end;

function ByName(list: TStringList; a, b: integer): integer;
begin
  Result := CompareText(list[a], list[b]);
  if Result = 0 then
    Result := PtrInt(list.Objects[a]) - PtrInt(list.Objects[b]);
end;

// Por nombre y, los iguales, en el orden en que se colocaron. Tambien busca en las notas.
procedure Twnd_objfinder.ListPlaced(const query: string);
var
  list: TStringList;
  i, id_: integer;
  name, about: string;
begin
  FPlacedSum := PlacedSum;
  list := TStringList.Create;
  try
    for i := 0 to High(city.IPL[High(city.IPL)].InstObjects) do
      with city.IPL[High(city.IPL)].InstObjects[i] do
      begin
        if (added = False) or deleted or rawcar or (id <= SKIN_ID) or (id > High(mainidelist)) or (mainidelist[id] = nil) then
          continue;
        name := mainidelist[id].ModelName;
        if (query = '') or (query = IntToStr(id)) or (Pos(query, LowerCase(name)) > 0) or
          (Pos(UTF8LowerCase(query), UTF8LowerCase(note)) > 0) then
          list.AddObject(name, TObject(PtrInt(i)));
      end;
    list.CustomSort(ByName);
    for i := 0 to list.Count - 1 do
      with city.IPL[High(city.IPL)].InstObjects[PtrInt(list.Objects[i])] do
      begin
        id_   := id;
        about := 'ID ' + IntToStr(id);
        if note <> '' then
          about := StringReplace(note, #10, ' ', [rfReplaceAll]);
        FResults.Add(Pointer(PtrInt(id_)));
        FPlaced.Add(Pointer(list.Objects[i]));
        FGallery.AddPending(list[i], '', 0, 0, about, IntToStr(id_));
      end;
  finally
    list.Free;
  end;
  FStatus.Caption := Format(Tr('%d on the map. '), [FResults.Count]) + ActionHint;
  if query = '' then
    FGallery.EndLoad(Tr('There are no objects on the map yet.'))
  else
    FGallery.EndLoad(Tr('No object on the map matches that name.'));
end;

procedure Twnd_objfinder.SelectPlaced(index: integer);
begin
  if PlacedInst(index) <> nil then
    GtaEditor.selectcreated(PtrInt(FPlaced[index]), GetKeyState(VK_CONTROL) < 0);
end;

// Pone la camara delante de un objeto, a una distancia a la que se vea entero. Prueba
// varios lados, empezando por el que ya se miraba, hasta que nada lo tape.
procedure Twnd_objfinder.GoToPlaced(item: integer; ipl: integer = -1);
const
  SIDES: array[0..7] of integer = (0, 45, -45, 90, -90, 135, -135, 180);
  PITCHES: array[0..2] of integer = (20, 50, 0);
  AROUND  = 30;    // metros
  LOAD_MS = 150;
  FLAT  = 0.25;    // lo que mide su lado mas fino, comparado con los otros
var
  inst: TINST;
  matrix: TMatrix4f;
  center: array[0..2] of double;
  heading, distance, first: double;
  i, k, pitch: integer;

  // Lo que es plano, como una pared, se mira de frente y no de canto.
  procedure Face;
  var
    k, thin: integer;
  begin
    thin := 0;
    for k := 1 to 2 do
      if FGhost.Size(k) < FGhost.Size(thin) then
        thin := k;
    if FGhost.Size(thin) > FLAT * Min(FGhost.Size((thin + 1) mod 3), FGhost.Size((thin + 2) mod 3)) then
      exit;
    if Hypot(matrix[thin][0], matrix[thin][1]) < 0.5 then
      exit;    // tumbado, como un suelo
    if matrix[thin][0] * Cos(heading) + matrix[thin][1] * Sin(heading) >= 0 then
      heading := ArcTan2(matrix[thin][1], matrix[thin][0])
    else
      heading := ArcTan2(-matrix[thin][1], -matrix[thin][0]);
  end;

  // Lo que aun no se ha cargado no se ve ni tapa: antes de elegir el lado se carga el
  // objeto y despues lo que tiene cerca.
  procedure LoadAround;
  var
    L, i: integer;

    procedure Want(id: integer);
    begin
      if (rendermodel(id) = -1) and (loadnext.IndexOf(IntToStr(id)) = -1) then
        loadnext.Add(IntToStr(id));
    end;

  begin
    loadnext.Clear;    // lo que siga haciendo falta se vuelve a pedir al dibujar
    Want(inst.id);
    for L := High(city.IPL) downto 0 do
      for i := 0 to High(city.IPL[L].InstObjects) do
        with city.IPL[L].InstObjects[i] do
          if (LoadedModelIndex = -1) and not deleted and (Abs(Location[0] - center[0]) < AROUND) and
            (Abs(Location[1] - center[1]) < AROUND) and (Abs(Location[2] - center[2]) < AROUND) then
            Want(id);
    if loadnext.Count = 0 then
      exit;
    GtaEditor.StreamView(LOAD_MS);
    // al dibujarlos se enteran de que ya estan
    GtaEditor.pickobject(GtaEditor.GlPanel.Width div 2, GtaEditor.GlPanel.Height div 2);
  end;

  procedure Stand(angle: double);
  var
    dir: array[0..2] of double;
    k: integer;
  begin
    dir[0] := Cos(angle) * Cos(DegToRad(pitch));
    dir[1] := Sin(angle) * Cos(DegToRad(pitch));
    dir[2] := -Sin(DegToRad(pitch));
    for k := 0 to 2 do
    begin
      Camera.Position[k] := center[k] - dir[k] * distance;
      Camera.View[k]     := Camera.Position[k] + dir[k] * 10;
    end;
  end;

begin
  if ipl < 0 then
    ipl := High(city.IPL);
  inst := city.IPL[ipl].InstObjects[item];
  if FGhostId <> inst.id then
  begin
    HideGhosts;
    FGhostId := inst.id;
    FGhost.Load(inst.id);
  end;
  distance := 8;
  for k := 0 to 2 do
    center[k] := inst.Location[k];
  if FGhost.ID = inst.id then
  begin
    matrix := inst.Matrix;
    for k := 0 to 2 do
      center[k] := matrix[0][k] * FGhost.Center(0) + matrix[1][k] * FGhost.Center(1) + matrix[2][k] * FGhost.Center(2) + matrix[3][k];
    if FGhost.Radius > 0.1 then    // los que solo son un efecto no tienen medidas
      distance := EnsureRange(FGhost.Radius * 2.5, 2.5, 250);
  end;
  heading := ArcTan2(Camera.View[1] - Camera.Position[1], Camera.View[0] - Camera.Position[0]);
  if FGhost.ID = inst.id then
    Face;
  first := heading;
  pitch := PITCHES[0];
  Stand(first);
  LoadAround;
  for k := 0 to High(PITCHES) do
    for i := 0 to High(SIDES) do
    begin
      pitch := PITCHES[k];
      Stand(heading + DegToRad(SIDES[i]));
      if GtaEditor.pickobject(GtaEditor.GlPanel.Width div 2, GtaEditor.GlPanel.Height div 2) = gluint(MakeLong(ipl, item)) then
        exit;
    end;
  pitch := PITCHES[0];
  Stand(first);
end;

procedure Twnd_objfinder.UpdatePlaced;
var
  index, item, top: integer;
begin
  if (city = nil) or ((FSection <> fsPlaced) and (FPeeking = False)) then
    exit;
  index := HoveredItem;
  item  := -1;
  if PlacedInst(index) <> nil then
    item := PtrInt(FPlaced[index]);

  if item <> FHoverId then
  begin
    FHoverId   := item;
    FHoverTime := GetTickCount64;
  end;
  if (item = -1) and FPeeking then
  begin
    FPeeking := False;
    Camera   := FPeekFrom;
  end;
  if (item <> -1) and (GetTickCount64 - FHoverTime >= HOVER_MS) and ((FPeeking = False) or (item <> FPeekItem)) then
  begin
    if FPeeking then
      Camera := FPeekFrom     // el lado desde el que se mira no depende del anterior
    else
      FPeekFrom := Camera;
    FPeeking  := True;
    FPeekItem := item;
    GoToPlaced(item);
  end;

  if Visible and (FSection = fsPlaced) and (GetTickCount64 - FPlacedTime >= LIST_MS) then
  begin
    FPlacedTime := GetTickCount64;
    if (FDelay.Enabled = False) and (PlacedSum <> FPlacedSum) then
    begin
      top := FGallery.Scrolled;
      RunSearch;
      FGallery.ScrollTo(top);
    end;
  end;
end;

procedure Twnd_objfinder.LoadImage(index: integer; item: TTextureItem);
begin
  if FSection = fsPrefabs then
  begin
    if PrefabAt(index) = nil then
      exit;
    FPrefabThumbs.Load(PrefabAt(index));
    if FPrefabThumbs.Render(192, 192, DEFAULT_YAW, DEFAULT_PITCH, 1, item.Pixels) then
    begin
      item.Width  := 192;
      item.Height := 192;
    end;
    FPrefabThumbs.Unload;
    exit;
  end;
  if FThumbs.Load(PtrInt(FResults[index])) then
    if FThumbs.Render(192, 192, DEFAULT_YAW, DEFAULT_PITCH, 1, item.Pixels) then
    begin
      item.Width  := 192;
      item.Height := 192;
    end;
  FThumbs.Unload;
end;

procedure Twnd_objfinder.SelectObject(index: integer);
var
  id, l, i, count: integer;
  obj: TOBJS;
  names: TStringList;
  loaded: boolean;

  function ImgName(img: integer): string;
  begin
    if img = -1 then
      Result := Tr('not found')
    else
      Result := ExtractFileName(city.imgfile[img]);
  end;

begin
  if FSection = fsPrefabs then
  begin
    SelectPrefab(index);
    exit;
  end;
  if FSection = fsPlaced then
    SelectPlaced(index);
  id := PtrInt(FResults[index]);
  if id = FView.ID then
    exit;
  loaded := FView.Load(id);
  FYaw   := DEFAULT_YAW;
  FPitch := DEFAULT_PITCH;
  FZoom  := 1;
  UpdateView;

  obj := mainidelist[id];
  count := 0;
  for l := 0 to High(city.IPL) do
    for i := 0 to High(city.IPL[l].InstObjects) do
      if (city.IPL[l].InstObjects[i].id = id) and not city.IPL[l].InstObjects[i].deleted then
        Inc(count);

  names := TStringList.Create;
  try
    names.Add(obj.ModelName);
    names.Add('');
    names.Add(Format('ID: %d', [id]));
    names.Add(Format(Tr('Model: %s.dff (%s)'), [obj.ModelName, ImgName(obj.modelinimg)]));
    names.Add(Format(Tr('Textures: %s.txd (%s)'), [obj.TextureName, ImgName(obj.txdinimg)]));
    if loaded then
    begin
      names.Add(Format(Tr('Size: %.2f x %.2f x %.2f'), [FView.Size(0), FView.Size(1), FView.Size(2)]));
      names.Add(Format(Tr('Triangles: %d'), [FView.Triangles]));
    end
    else
      names.Add(Tr('The model could not be loaded.'));
    names.Add(Format(Tr('Draw distance: %.0f'), [obj.DrawDist]));
    names.Add(Format(Tr('Flags: %d'), [obj.Flags]));
    names.Add(Format(Tr('Placed on the map: %d'), [count]));
    names.Add('');
    names.Add(Tr('Texture names:'));
    FView.ListTextures(names);
    FInfo.Lines.Assign(names);
    FInfo.SelStart := 0;
  finally
    names.Free;
  end;
end;

// Cambia lo seleccionado en el mapa por ese objeto.
procedure Twnd_objfinder.SwapFor(index: integer);
begin
  GtaEditor.swapselection(PtrInt(FResults[index]));
  if GetKeyState(VK_CONTROL) >= 0 then
    HidePanel;
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
end;

// Donde poner algo que ocupa esa caja: su centro queda donde mira la camara, a una
// distancia a la que se vea entero. known: False si no se sabe lo que ocupa.
procedure Twnd_objfinder.PlaceAhead(known: boolean; const low, high: TCorner; radius: double; out place: TVector3f);
var
  axis: integer;
  dir: array[0..2] of double;
  len, distance: double;
begin
  len := 0;
  for axis := 0 to 2 do
  begin
    dir[axis] := Camera.View[axis] - Camera.Position[axis];
    len := len + Sqr(dir[axis]);
  end;
  len := Max(0.0001, Sqrt(len));
  if known then
    distance := EnsureRange(radius * 3, 5, 250)
  else
    distance := 10;
  for axis := 0 to 2 do
  begin
    place[axis] := Camera.Position[axis] + dir[axis] / len * distance;
    if known then
      place[axis] := place[axis] - (low[axis] + high[axis]) / 2;
  end;
end;

// Donde se crea un objeto. preview: el modelo, si se ha podido cargar.
procedure Twnd_objfinder.NewPlace(preview: TModelPreview; id: integer; out place: TVector3f);
var
  low, high: TCorner;
begin
  TurnedBox(preview.BoxMin, preview.BoxMax, low, high);
  PlaceAhead(preview.ID = id, low, high, preview.Radius, place);
end;

{ ---- Vista previa en el mapa ---- }

// La miniatura bajo el raton si hay que ver su objeto en el mapa, o -1.
function Twnd_objfinder.HoveredItem: integer;
begin
  Result := -1;
  if (Visible = False) or (Application.Active = False) or (GetKeyState(VK_SHIFT) >= 0) then
    exit;
  Result := FGallery.ItemAtMouse;
  if Result >= FResults.Count then
    Result := -1;
end;

// Y el identificador de ese objeto.
function Twnd_objfinder.HoveredObject: integer;
begin
  Result := HoveredItem;
  if Result <> -1 then
    Result := PtrInt(FResults[Result]);
end;

// UpdatePreview con los prefabs.
procedure Twnd_objfinder.PreviewPrefab;
var
  index: integer;
  prefab: TPrefab;
begin
  index  := HoveredItem;
  prefab := PrefabAt(index);
  if index <> FHoverId then
  begin
    FHoverId   := index;
    FHoverTime := GetTickCount64;
  end;
  if (prefab <> nil) and (GetTickCount64 - FHoverTime >= HOVER_MS) then
    FPrefabGhost.Load(prefab);
  FPrefabOn := (prefab <> nil) and FPrefabGhost.Ready and (FPrefabOn or (FPrefabGhost.FPrefab = prefab));
end;

procedure Twnd_objfinder.UpdatePreview;
var
  id: integer;
begin
  if FSection = fsPrefabs then
  begin
    if FGhostOn then
      HideGhosts;
    FGhostOn := False;
    PreviewPrefab;
    exit;
  end;
  FPrefabOn := False;
  if FSection = fsPlaced then   // lo lleva UpdatePlaced
  begin
    if FGhostOn then
      HideGhosts;
    FGhostOn := False;
    exit;
  end;
  id := HoveredObject;
  if id <> FHoverId then
  begin
    FHoverId   := id;
    FHoverTime := GetTickCount64;
  end;
  if id = -1 then
  begin
    if FGhostOn then
      HideGhosts;
    FGhostOn := False;
    exit;
  end;
  if (id <> FGhostId) and (GetTickCount64 - FHoverTime >= HOVER_MS) then
  begin
    HideGhosts;
    FGhostId := id;       // aunque falle: no se reintenta en cada imagen
    FGhost.Load(id);
  end;
  // entre dos miniaturas sigue el anterior, para que no parpadee
  FGhostOn := (FGhost.ID <> -1) and (FGhostOn or (id = FGhostId));
end;

function Twnd_objfinder.HidesSelection: boolean;
begin
  Result := FGhostOn and FSwap;
end;

// Quita las particulas de la vista previa.
procedure Twnd_objfinder.HideGhosts;
var
  i: integer;
begin
  for i := 0 to FGhosts.Count - 1 do
    TINST(FGhosts[i]).deleted := True;
end;

// La caja amarilla alrededor de lo que ocupa la vista previa.
procedure Twnd_objfinder.DrawBox(const matrix: TMatrix4f; const low, high: TCorner);
var
  i, axis: integer;
  tiny: boolean;
  p: TVector3f;
  a, b: array[0..2] of single;

  // Las aristas de la caja que ocupa.
  procedure Box;
  var
    i, k: integer;
  begin
    glBegin(GL_LINES);
    for i := 0 to 2 do
      for k := 0 to 3 do
      begin
        p[(i + 1) mod 3] := a[(i + 1) mod 3];
        if Odd(k) then
          p[(i + 1) mod 3] := b[(i + 1) mod 3];
        p[(i + 2) mod 3] := a[(i + 2) mod 3];
        if k > 1 then
          p[(i + 2) mod 3] := b[(i + 2) mod 3];
        p[i] := a[i];
        glVertex3fv(@p);
        p[i] := b[i];
        glVertex3fv(@p);
      end;
    glEnd;
  end;

begin
  tiny := RadiusOf(low, high) < 0.1;
  glPushMatrix;
  glMultMatrixf(@matrix[0, 0]);
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_LIGHTING);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_ALPHA_TEST);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glDepthMask(False);
  glLineWidth(1.5);
  for axis := 0 to 2 do
  begin
    // un poco mayor que el objeto; los que solo son un efecto no tienen medidas
    a[axis] := low[axis] - 0.02 - 0.1 * Ord(tiny);
    b[axis] := high[axis] + 0.02 + 0.1 * Ord(tiny);
  end;
  for i := 0 to 1 do
  begin
    // entera y tenue, y encima lo que no tapa nada
    if i = 0 then
      glDisable(GL_DEPTH_TEST)
    else
      glEnable(GL_DEPTH_TEST);
    glColor4f(1, 0.85, 0.1, 0.25 + 0.6 * i);
    Box;
  end;
  glPopAttrib;
  glPopMatrix;
end;

// n: sitio, si se ve en varios a la vez
procedure Twnd_objfinder.DrawGhost(n: integer; const matrix: TMatrix4f; const materials: TObjectMaterials);
var
  inst: TINST;
begin
  if (FGhost.FModel.Anim <> nil) and GtaEditor.cb_objanim.Checked then
    Effects.Animate(FGhost.FModel, FGhost.ID);
  if (FGhost.FModel.Anim <> nil) and (Length(FGhost.FModel.Anim.Emitters) > 0) and GtaEditor.cb_effects.Checked then
  begin
    while FGhosts.Count <= n do
    begin
      inst := TINST.Create;
      inst.deleted := True;
      FGhosts.Add(inst);
    end;
    inst    := TINST(FGhosts[n]);
    inst.id := FGhost.ID;
    inst.deleted := False;
    Effects.Place(-1, n, FGhost.FModel, matrix, inst);
  end;

  glPushMatrix;
  glMultMatrixf(@matrix[0, 0]);
  FGhost.DrawInScene(materials, GtaEditor.Trackbar_322.Position / 255);
  glPopMatrix;
  DrawBox(matrix, FGhost.BoxMin, FGhost.BoxMax);
end;

procedure Twnd_objfinder.DrawPreview;
var
  matrix: TMatrix4f;
  place: TVector3f;
  i, k, n, ipl, item, gap: integer;
  line: string;
  view: TWinControl;

begin
  view := GtaEditor.GlPanel;
  if FPeeking and GtaEditor.objectexists(High(city.IPL), FPeekItem) then
  begin
    if FGhost.ID = -1 then
      exit;
    DrawBox(city.IPL[High(city.IPL)].InstObjects[FPeekItem].Matrix, FGhost.BoxMin, FGhost.BoxMax);
    DrawLabel((view.Width - Width) div 2, view.Height - 60, view.Width, view.Height,
      Format('%s (%d)', [mainidelist[FGhost.ID].ModelName, FGhost.ID]));
    exit;
  end;
  // solo se puede leer aqui, con la escena recien dibujada
  if Visible and (FSection = fsPrefabs) then
  begin
    // el mas bajo de tres puntos, por si un cable o un poste cruza el centro
    FAhead := GetOpenGLPos(view.Width div 2, view.Height div 2);
    for i := 0 to 1 do
    begin
      place := GetOpenGLPos(view.Width div 2 - 25 + 50 * i, view.Height div 2 - 25 + 50 * i);
      if place[2] < FAhead[2] then
        FAhead := place;
    end;
  end;
  if (FGhostOn = False) and (FPrefabOn = False) then
    exit;
  FillChar(matrix, SizeOf(matrix), 0);
  for i := 0 to 3 do
    matrix[i][i] := 1;
  if WorkAxes.Active and (FPrefabOn or (FSwap = False)) then
    for i := 0 to 2 do
      for k := 0 to 2 do
        matrix[i][k] := WorkAxes.Axes[i][k];    // como quedara al crearlo

  if FPrefabOn then
  begin
    PrefabPlace(FPrefabGhost, place);
    Move(place, matrix[3], SizeOf(place));
    glPushMatrix;
    glMultMatrixf(@matrix[0, 0]);
    FPrefabGhost.DrawInScene(GtaEditor.Trackbar_322.Position / 255);
    glPopMatrix;
    DrawBox(matrix, FPrefabGhost.BoxMin, FPrefabGhost.BoxMax);
    DrawLabel((view.Width - Width) div 2, view.Height - 95, view.Width, view.Height,
      Format(Tr('Preview: %s (prefab)'), [FPrefabGhost.FPrefab.name]));
    exit;
  end;

  if FSwap = False then
  begin
    NewPlace(FGhost, FGhost.ID, place);
    Move(place, matrix[3], SizeOf(place));
    DrawGhost(0, matrix, nil);
  end
  else
  begin
    n := 0;
    for k := 0 to GtaEditor.lb_selection.Items.Count - 1 do
    begin
      line := GtaEditor.lb_selection.Items[k];   // 'ipl objeto'
      gap  := Pos(' ', line);
      ipl  := StrToIntDef(Copy(line, 1, gap - 1), -1);
      item := StrToIntDef(Copy(line, gap + 1, 20), -1);
      if GtaEditor.objectexists(ipl, item) = False then
        continue;
      DrawGhost(n, city.IPL[ipl].InstObjects[item].Matrix, city.IPL[ipl].InstObjects[item].newmaterials);
      Inc(n);
    end;
  end;

  DrawLabel((view.Width - Width) div 2, view.Height - 60, view.Width, view.Height,
    Format(Tr('Preview: %s (%d)'), [mainidelist[FGhost.ID].ModelName, FGhost.ID]));
end;

procedure Twnd_objfinder.CreateObject(index: integer);
var
  id: integer;
  place: TVector3f;
begin
  SelectObject(index);
  if FChoosing then
  begin
    GetParentForm(Self).ModalResult := mrOk;
    exit;
  end;
  if FSection = fsPrefabs then
  begin
    CreatePrefab_(index);
    exit;
  end;
  if FSection = fsPlaced then
  begin
    if PlacedInst(index) = nil then
      exit;
    if FPeeking then          // la visita se convierte en ida
      Camera := FPeekFrom;
    FPeeking := False;
    GoToPlaced(PtrInt(FPlaced[index]));
    if GetKeyState(VK_CONTROL) >= 0 then
      HidePanel;
    GtaEditor.ActiveControl := GtaEditor.GlPanel;
    exit;
  end;
  if FVehicles and not FSwap then
  begin
    HidePanel;
    if (wnd_camera = nil) or (wnd_camera.Visible = False) then
      GtaEditor.cameraiconClick(nil);
    RawPlacer.Start(PtrInt(FResults[index]));
    GtaEditor.saveeditorinfo;
    GtaEditor.ActiveControl := GtaEditor.GlPanel;
    exit;
  end;
  if FSwap then
  begin
    SwapFor(index);
    exit;
  end;
  id := PtrInt(FResults[index]);

  NewPlace(FView, id, place);
  GtaEditor.insertobject(id, place[0], place[1], place[2], True);
  FStatus.Caption := Format(Tr('Created %s (ID %d).'), [mainidelist[id].ModelName, id]);

  if GetKeyState(VK_CONTROL) >= 0 then
    HidePanel;
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
end;

// Tambien con Enter: si se acaba de escribir, primero busca.
procedure Twnd_objfinder.ChooseClick(Sender: TObject);
begin
  if FDelay.Enabled then
    RunSearch
  else if FGallery.Selected >= 0 then
    GetParentForm(Self).ModalResult := mrOk
  else
    FStatus.Caption := Tr('Click an object first.');
end;

function ChooseObject(const title: string): integer;
const
  W    = 680;
  H    = 660;
  FOOT = 52;
var
  wnd: TDarkForm;
  finder: Twnd_objfinder;
begin
  Result := -1;
  wnd := TDarkForm.CreateNew(GtaEditor);
  try
    wnd.Caption      := title;
    wnd.ClientWidth  := W;
    wnd.ClientHeight := Min(H, Screen.WorkAreaHeight - 60);
    finder := Twnd_objfinder.Create(wnd);
    finder.FChoosing := True;
    finder.NoCloseButton;
    finder.Slides := False;
    finder.ShowTabs(True, False);
    finder.ShowAt(wnd, 0, 0, W, wnd.ClientHeight - FOOT);
    wnd.DefaultButton := TDarkButton.Make(wnd, Tr('Choose'), W - 204, wnd.ClientHeight - 41, 92, 30, finder.ChooseClick);
    wnd.DefaultButton.Primary := True;
    TDarkButton.Make(wnd, Tr('Cancel'), W - 104, wnd.ClientHeight - 41, 92, 30, nil).ModalResult := mrCancel;
    wnd.First := finder.FSearch;
    finder.RunSearch;
    if (wnd.ShowModal = mrOk) and (finder.FGallery.Selected >= 0) then
      Result := PtrInt(finder.FResults[finder.FGallery.Selected]);
  finally
    wnd.Free;
  end;
end;

procedure Twnd_objfinder.MarkSection;
begin
  FTabs.Index := Ord(FSection);
  if FTools.Visible = (FSection = fsPrefabs) then
    exit;
  FTools.Visible := FSection = fsPrefabs;
  if FTools.Visible then
    FSearch.TextHint := Tr('Prefab name or part of it')
  else
    FSearch.TextHint := Tr(SEARCH_HINT);
  FInfo.Clear;      // la vista previa pasa de los objetos a los prefabs, o al reves
  FView.Unload;
  FPrefabView.Unload;
  UpdateView;
end;

// Pasa a una seccion, que sale como se dejo.
procedure Twnd_objfinder.SetSection(section: TFinderSection);
begin
  if FSection = section then
    exit;
  FKept[FSection].query := FSearch.Text;
  FKept[FSection].place := FGallery.Scrolled;
  if Visible then
    FGallery.SlideIn(Sign(Ord(section) - Ord(FSection)));
  FSection := section;
  MarkSection;
  FSearch.Text := FKept[section].query;
  RunSearch;
  FGallery.ScrollTo(FKept[section].place);
  if Visible then
    FSearch.SetFocus;
end;

procedure Twnd_objfinder.TabChange(Sender: TObject);
begin
  SetSection(TFinderSection(FTabs.Index));
end;

procedure Twnd_objfinder.TogglePlaced;
begin
  if Visible and (FSection = fsPlaced) then
  begin
    HidePanel;
    exit;
  end;
  if FSection <> fsPlaced then
    FKept[fsPlaced].query := '';     // para verlos todos
  GtaEditor.openobjfinder;
  SetSection(fsPlaced);
end;

procedure Twnd_objfinder.RecentChanged;
begin
  // con espera: puede venir del doble clic en la propia lista
  if (FSection = fsRecent) and Visible then
    SearchChange(nil);
end;

procedure Twnd_objfinder.UpdateView;
var
  item: TTextureItem;
  side: integer;
  drawn: boolean;
begin
  FreeAndNil(FImage);
  side := EnsureRange(Min(FBox.Width, FBox.Height), 16, CANVAS_SIZE);
  item := TTextureItem.Create;
  try
    if FSection = fsPrefabs then
      drawn := FPrefabView.Render(side, side, FYaw, FPitch, FZoom, item.Pixels)
    else
      drawn := FView.Render(side, side, FYaw, FPitch, FZoom, item.Pixels);
    if drawn then
    begin
      item.Width  := side;
      item.Height := side;
      FImage := item.Render(side, side, False);
    end;
  finally
    item.Free;
  end;
  FBox.Invalidate;
end;

// Si hay algo en la vista previa.
function Twnd_objfinder.Inspecting: boolean;
begin
  Result := ((FSection = fsPrefabs) and FPrefabView.Ready) or ((FSection <> fsPrefabs) and (FView.ID <> -1));
end;

procedure Twnd_objfinder.PaintView(Sender: TObject);
begin
  FBox.Canvas.Brush.Color := OVERLAY_FIELD;
  FBox.Canvas.Font.Color  := OVERLAY_DIM;
  FBox.Canvas.FillRect(FBox.ClientRect);
  if FImage <> nil then
    FBox.Canvas.Draw((FBox.Width - FImage.Width) div 2, (FBox.Height - FImage.Height) div 2, FImage)
  else if Inspecting = False then
    if FSection = fsPrefabs then
      FBox.Canvas.TextOut(8, 8, Tr('Click a prefab to inspect it.'))
    else
      FBox.Canvas.TextOut(8, 8, Tr('Click an object to inspect it.'));
end;

procedure Twnd_objfinder.ViewMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  FDrag := Point(X, Y);
end;

procedure Twnd_objfinder.ViewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
begin
  if (Inspecting = False) or not (ssLeft in Shift) then
    exit;
  FYaw   := FYaw + (X - FDrag.X) * 0.7;
  FPitch := EnsureRange(FPitch + (Y - FDrag.Y) * 0.7, -90, 90);
  FDrag  := Point(X, Y);
  UpdateView;
end;

procedure Twnd_objfinder.ViewWheel(Sender: TObject; Shift: TShiftState; WheelDelta: integer; MousePos: TPoint; var Handled: boolean);
begin
  Handled := True;
  if Inspecting = False then
    exit;
  FZoom := EnsureRange(FZoom * Power(1.15, WheelDelta / 120), 0.3, 8);
  UpdateView;
end;

function Twnd_objfinder.KeyPress_(key: word): boolean;
begin
  Result := key = 13;
  if Result then
    RunSearch;
end;

end.
