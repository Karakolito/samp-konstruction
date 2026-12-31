{

<Zamaroht> your editor shouldn't let letters to be pressed in the coordinates or rotation boxes :p
<Zamaroht> if you touch something there, and then move the camera around with wasd, the keys get written there
<Zamaroht> or maybe remove focus from the box when right click is pressed in the 3d view

<Zamaroht> when using your editor Jernej , and trying to add an object, sometimes it will just show a small red square. I can't drag it around, but if I try to move it with the arrow keys, the object I had selected by the time I created this new object will spawn itself again

<Kalcor_> first thing people want to do is add lots of prefabs
<Kalcor_> find all the models they'll need to decorate the floor
<Kalcor_> that should be easy.. but when you scroll through the models, press Okay to add it to your prefabs
<Kalcor_> if you click Add again the selected prefap is not the last one you added
<Kalcor_> so it takes ages to scroll through and you end up having to type in the IDEs manually

<Kalcor_> but they really need to translate relative to the rotation, not purely on the X/Y
<Kalcor_> some strange things can happen with the mouse
<Kalcor_> you can select something and it'll move by itself
<Kalcor_> like there needs to be some pause between selecting and being able to move
<Kalcor_> when you duplicate the duplicated object needs to be slightly offset from the original
<Kalcor_> otherwise the 2 objects perfectly cover the other


- If GTA is running, the map won't be rendered. Maybe search for proccess and show a message if GTA is started?
- After right clicking in the 3D part, the text boxes do not lose focus. That is, WASD get printed in the boxes.
- More often than not, when clicking the "No vertex lighting" checkbox, the objects will stop rendering (they will show as red dots).
- Sometimes, after inserting a new object, a red square will appear instead of the object itself. If the square is clicked and the arrow keys pressed, the object will spawn out of it, but the square will remain. More objects can be spawned out of it by clicking and pressing arrow keys.

Badger: Hm. When I click on an object, and press any button with ctrl, it makes a copy of it
  JernejL: only ctrl+c should do that
  Badger: It's all the letters
  Badger: Like, I hold control and tap a twice and I have 2 new copies



}

unit u_edit;

interface

uses
	Windows, LCLType, Messages, SysUtils, Classes, Graphics,
  Controls, Forms, Dialogs, StdCtrls, ExtCtrls, ThdTimer,
  ComCtrls, Buttons, clipbrd, Math,
  gtadll,
  textparser,
  u_Objects,
  FrustumCulling,
  Geometry,
  u_motion,
  VectorTypes,
  RenderWareDFF,
  CameraClass, u_freecamera, u_gizmo, u_snap, u_ruler, u_axisspot,
  rwtxd,
  u_txdrecords,
  OpenGL12, Menus, ImgList,
  colobject, newton, FileCtrl
  , DNK_edit, uHashedStringList, Trackbar_32, inifiles,
  checkbox_32, bitunit, Grids, registry,
  u_texviewer, u_overlay, u_theme, u_mainpanels, u_hotkeys;

const

  hl_normal    = 0;
  hl_selected  = 1;
	hl_novertexl = 2;

	HIDDEN_COLOR = TColor($00F0B060);   // BGR: el punto del aviso de objetos ocultos
	editor_regkey = 'SOFTWARE\JernejL\SAMP-MAPED\';

type

  t3drect = array[0..1] of TVector3f;

  THit = packed record
    NCount: gluint;
    DNear,
    DFar:   gluint;
		Name:   gluint; //array[0..31] of GLuint; - one geom shouldn't be drawn twice, if this gets changed fix this.
  end;
	PHit = ^THit;

  // Un objeto copiado con CTRL+C, con sus datos de ese momento.
  TCopiedObject = record
    id, model, color1, color2: integer;
    Location: TVector3f;
    rx, ry, rz, rw, rux, ruy, ruz, distance: single;
    materials: TObjectMaterials;
    note: string;
    isstatic, rawcar: boolean;
    groupids: TGroupIds;   // solo los que se copiaron enteros: ver u_groups
    prefab: integer;  // las piezas del mismo numero serian un prefab con ese nombre: ver u_prefabs
    prefabname: string;
  end;
  TCopiedObjects = array of TCopiedObject;

  // Un objeto que se arrastra con los ejes y como estaba al agarrarlo.
  TAxisObject = record
    item: TMapItem;
    Location: TVector3f;
    rux, ruy, ruz: single;
  end;

  TGtaEditor = class(TForm)
    Panel5:    TPanel;
    ThreadedTimer1: TThreadedTimer;
    GlPanel:   TPanel;
    PageControl1: TPageControl;
    ThreadedTimer2: TThreadedTimer;
    imgipls:   TMemo;
    Memo2:     TMemo;
    readwriter: TMemo;
    pnl_cam:   TPanel;
    box_tex:   TCheckBox;
    OpenDialog1: TOpenDialog;
    cb_cullzones: TCheckBox;
    cb_mode_nolighting: TCheckBox;
    btn_ipl:   TSpeedButton;
    SaveDialog2: TSaveDialog;
    Memo3:     TMemo;
    ProgressBar2: TProgressBar;
    btn_impipl: TSpeedButton;
    OpenDialog2: TOpenDialog;
    ThreadedTimer3: TThreadedTimer;
    cb_nvc:    TCheckBox;
		lodaggresivity: TTrackbar_32;
    drawdistance: TTrackbar_32;
    streamlimit: TTrackbar_32;
    renderpredabbtn: TBitBtn;
    dimmer: TMotion;             // lo oscurecida que esta la vista, con el menu abierto
    btn_update: TDarkButton;     // hay una version nueva: ver showupdate
    btn_menu: TDarkButton;       // en la esquina de la vista, encima de los FPS
    pnl_addide: TPanel;
    Label9:    TLabel;
    Label18:   TLabel;
    addidetext: TDNK_edit;
    addidedesc: TDNK_edit;
		btndec:    TBitBtn;
    btninc:    TBitBtn;
    Label19:   TLabel;
		renderone: TBitBtn;
    btn_renderranges: TBitBtn;
    Edit5: TDNK_edit;
    Edit6: TDNK_edit;
    waterr:    TTrackbar_32;
    waterg:    TTrackbar_32;
    watera:    TTrackbar_32;
    waterb:    TTrackbar_32;
    Trackbar_321: TTrackbar_32;
    btn_animatewater: Tcheckbox_32;
    Panel15:   TPanel;
    Image11:   TImage;
    btn_addprefabok: TSpeedButton;
		cb_fixup_addprefab: TCheckBox;
		cb_ambient: TCheckBox;
    Trackbar_322: TTrackbar_32;
		cb_realrendering: TCheckBox;
    btn_prefabresetzoom: TBitBtn;
    list_ideall: TListBox;
    Label48:   TLabel;
    inp_searchide: TDNK_edit;
    Label49:   TLabel;
    inp_bysizer: TDNK_edit;
    rb_bigger: TRadioButton;
    RadioButton2: TRadioButton;
    cb_bysize: TCheckBox;
    tab_newton: TTabSheet;
    btn_newton_a: TBitBtn;
    btn_buildworld: TBitBtn;
    CheckBox1: TCheckBox;
    Edit1: TDNK_edit;
    Edit2: TDNK_edit;
    Edit3: TDNK_edit;
    Memo1:     TMemo;
		oyea:      TMemo;
		cb_showlod: TCheckBox;
    cb_wire: TCheckBox;
    cb_axis: TCheckBox;
    cb_axisfollow: TCheckBox;   // los ejes se deslizan por el objeto; ver u_axisspot
    cb_effects: TCheckBox;   // particulas
    cb_objanim: TCheckBox;   // objetos animados
		cb_showcoll: TCheckBox;
    dassaddsa: TBitBtn;
    Panel37: TPanel;
    Image14: TImage;
    Memo4: TMemo;
    CheckBox2: TCheckBox;
    Panel39: TPanel;
    Image16: TImage;
    btn_gtfoaddide: TSpeedButton;
    lb_selection: TListBox;
    undostack: TListBox;
    convert_some_colls: TBitBtn;
    btn_exportmap: TBitBtn;

		function calculatecenterofmapping: t3drect;

		procedure switch2img(imgidx: integer);

    function ScreenVectorIntersectWithPlaneXY(const aScreenPoint: TVector; const z: single; var intersectPoint: TVector): boolean;

    function MouseWorldPos(x, y: integer): TVector;
    function ScreenVectorIntersectWithPlane(const aScreenPoint: TVector; const planePoint, planeNormal: TVector; var intersectPoint: TVector): boolean;
    function ScreenToVector(const aPoint: TVector): TVector;
    function ScreenToWorld(const aPoint: TVector): TVector;

    procedure performmousemoving(X, Y: integer);
    procedure CloneSelection(switchnewobj: boolean);

		function importreadwriter: boolean;   // False si no habia nada
    procedure createmenus;
    procedure placemenubutton;
    procedure btn_menuClick(Sender: TObject);
    procedure leavemenu(done: boolean);
    procedure openexport;
    procedure opensettings(exporting: boolean);
    function inmenu: boolean;
    function samepick(picked: gluint): boolean;
    function pickgroup(picked: gluint): boolean;
    function panelat(x, y: integer): boolean;
    function canchangemap: boolean;
    function hasopenmap: boolean;
    procedure btn_mapoptionsClick(Sender: TObject);
    procedure btn_editoroptionsClick(Sender: TObject);
    procedure closepanels(keep: TObject);
    procedure cameraiconClick(Sender: TObject);
    procedure brushiconClick(Sender: TObject);
    procedure pathiconClick(Sender: TObject);
    procedure axisiconClick(Sender: TObject);
    procedure cariconClick(Sender: TObject);
    procedure updateicons;
    procedure axischanged;
    procedure setmousemode(mode: integer);
    function objectexists(ipl, item: integer): boolean;
    procedure changeobjectid(ipl, item, id: integer);
    procedure nudgeselection(dx, dy, dz, turnx, turny, turnz: single);
    procedure turnselection(angle: integer; around: integer = 2);
    procedure turnbykey(hk: THotkey);
    procedure switchpivot(remove: boolean);
    procedure setaxes(x, y, z: double);
    procedure switchaxes;
    procedure setfullscreen(on_: boolean);
    procedure btn_axesClick(Sender: TObject);
    procedure btn_countClick(Sender: TObject);
    procedure pivotmarkClick(Sender: TObject);
    procedure countobjects;
    procedure bringselection;
    procedure hideselection;
    procedure showhidden;
    procedure hiddenmarkClick(Sender: TObject);
    procedure drawruler;
    function seenahead(const without: array of TMapItem; out place: TVector3f): boolean;
    procedure resetrotation;
    function vehicleselected: boolean;
    procedure setcarcolor(which, color: integer);
    function modeltextures(model: TComponent): TList;   // un TDFFUnit
    procedure mi_createmapClick(Sender: TObject);
    procedure mi_importmapClick(Sender: TObject);
    procedure mi_importpasteClick(Sender: TObject);
    procedure mi_loadmapClick(Sender: TObject);
    procedure mi_savemapClick(Sender: TObject);
    procedure mi_exportmapClick(Sender: TObject);
    procedure mi_mapsettingsClick(Sender: TObject);
    procedure mi_deletemapClick(Sender: TObject);
    procedure mi_showcodeClick(Sender: TObject);
    procedure clearmap;
    procedure startup(Data: PtrInt);
    procedure startoptions;
    procedure startoptionsdone;
    procedure showcorners;
    procedure showupdate;
    procedure btn_updateClick(Sender: TObject);
    procedure playintro;
    procedure skipintro;
    procedure startchosen(Sender: TObject);
    procedure runstart(Data: PtrInt);
    function lastmap: string;
    procedure loadworld;
    function ensureworld: boolean;
    function mapsfolder: string;
    function maptext: string;
    function savemap: boolean;
    function continuemap: boolean;
    function readytoimport: boolean;
    procedure readcamera(lines: TStrings);
    function canleavemap: boolean;
    procedure setcurrentmap(const filename: string);
    function openmap(filename: string): boolean;
    function choosemap: boolean;
    function newmap: boolean;
    procedure placefloor(id: integer; x, y, z: single; const low, high: array of single);
    // Tumba el objeto y lo centra, con su cara de arriba en Location.
    procedure settlefloor(inst: TINST; const low, high: array of single);
    // Dibuja en el lienzo en uso, de w x h, el juego sin nada de lo que se ha creado o
    // borrado, visto desde cam; ground es un objeto mas, o nil. Ver u_placeview.
    procedure drawplace(const cam: TCamera; w, h: integer; ground: TINST);
    // Dibuja, en el lienzo y con la proyeccion en uso, solo lo que cuenta como suelo para el
    // pincel: sin sus objetos, ni agua, ni lo borrado u oculto. Lo que importa es la profundidad.
    procedure drawground(const view: TMatrix4d);
    // Crea un objeto como look sin seleccionarlo, en el paso de deshacer que este abierto.
    procedure addpainted(look: TINST; group: integer; x, y, z, rx, ry, rz: single);
    function importmapfile: boolean;
    procedure lookat(x, y, z, distance: single);
    procedure lookatnew(first: integer);
    function groundheight(x, y: single): single;
    function importlines(lines: TStrings): integer;
    procedure openobjfinder(swap: boolean = False; vehicles: boolean = False);
    procedure swapselection(id: integer);
    procedure opentexfinder;
    procedure openworldmap;

		procedure makeundogroup();
		function objectstate(group, iplf, ipli: integer; const reason: string): string;
		procedure restorestate(const line: string);
		procedure redolast;
		procedure makeundo(iplf, ipli: integer; typ: integer; reason:string);

		procedure QuickSort(iLo, iHi: Integer) ;

    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
		procedure GlPanelResize(Sender: TObject);
    procedure ThreadedTimer1Timer(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
		procedure GlPanelMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ThreadedTimer2Timer(Sender: TObject);
    procedure saveeditorinfo();
    procedure formoptions(reg: TRegistry; save: boolean);
    procedure reloadmodels;
		procedure addrecent(id: integer);
    function recentselected(first: integer): string;
    procedure FormShow(Sender: TObject);
    // aligned: con el giro de los ejes propios (u_workaxes), si estan puestos
    procedure insertobject(ide: integer; px, py, pz: single; aligned: boolean = False);
    procedure selectcreated(item: integer; more: boolean);
    procedure GlPanelDblClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: boolean);
    procedure coordsMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure GlPanelMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure renderpredabbtnClick(Sender: TObject);
    procedure GlPanelClick(Sender: TObject);
    procedure GlPanelMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure updateeditorfromipl;
		procedure btn_iplClick(Sender: TObject);
    procedure btn_buildRCserverClick(Sender: TObject);
    procedure randomfunc2Click(Sender: TObject);
		procedure BitBtn3Click(Sender: TObject);
    procedure FormMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: integer; MousePos: TPoint; var Handled: boolean);
    procedure FormKeyPress(Sender: TObject; var Key: char);
    procedure btn_impiplClick(Sender: TObject);
		procedure btn_oldtestgtarClick(Sender: TObject);
		procedure gencode();
    procedure FormKeyUp(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure refreshselectedobjectineditors();
    procedure refreshtexturegallery();
    function cursorinview(): boolean;
    function overlayat(x, y: integer): boolean;
    function selectionname(count, id: integer): string;
    procedure mapedited();
    procedure renderbackground();
    procedure a2mp;
    procedure updatefreecamera;
    procedure dragobject;
    procedure axiscursor;
    function pickobject(x, y: integer): gluint;
    function pickbehind(x, y: integer; current: gluint): gluint;
    function cyclinghere(x, y: integer): boolean;
    procedure cycleselection(x, y: integer);
    procedure selectonly(id: gluint);
    function nearnote(x, y: integer): boolean;
    procedure measurebounds(L, i: integer);
    procedure hovernote;
    procedure sweepbegin(x, y: integer);
    procedure sweepselect(x, y: integer);
    procedure sweepadd(picked: gluint);
    procedure endsweep;
    procedure selectsametype(x, y: integer);
    function axisready: boolean;
    function cleanview: boolean;
    procedure trackaxis(x, y: integer);
    procedure alignruler(axes: TSnapAxes; reach: double);
    procedure moveaxisobjects;
    procedure drawaxishelp;
    procedure undolast;
    function deleteselection: string;
    function copyselection: TCopiedObjects;
    procedure pasteobjects(const objects: TCopiedObjects; select: boolean);
    function shortcutsallowed(typing: boolean = False): boolean;   // typing: tambien al escribir
    procedure endlook;
    procedure letgo;
    procedure btn_sosClick(Sender: TObject);
    procedure ThreadedTimer3Timer(Sender: TObject);
    procedure btn_randomthingsClick(Sender: TObject);
    procedure cb_nvcClick(Sender: TObject);
		function getcameracmds(): string;
    procedure btn_addnewobjClick(Sender: TObject);
		procedure renderoneClick(Sender: TObject);
    procedure btn_renderrangesClick(Sender: TObject);
    procedure btn_addprefabokClick(Sender: TObject);
    procedure btn_gtfoaddideClick(Sender: TObject);
		procedure addidetextChange(Sender: TObject);
    procedure btndecClick(Sender: TObject);
    procedure btnincClick(Sender: TObject);
    procedure cb_mode_nolightingClick(Sender: TObject);
		procedure SpeedButton2Click(Sender: TObject);
    procedure btn_prefabresetzoomClick(Sender: TObject);
    procedure inp_searchideChange(Sender: TObject);
    procedure list_ideallClick(Sender: TObject);
	procedure pleaseloadmethis(ide: integer);
    procedure btn_newton_aClick(Sender: TObject);
    procedure btn_buildworldClick(Sender: TObject);
    procedure DebugShowCollision_POLY;
    procedure dassaddsaClick(Sender: TObject);
    procedure convert_some_collsClick(Sender: TObject);
    procedure btn_exportmapClick(Sender: TObject);
	private
		{ Private declarations }
		 procedure WMNCHitTest(var Msg: TWMNCHitTest) ; message WM_NCHitTest; 
		 procedure WMActivate(var Msg: TWMActivate); message WM_ACTIVATE;
  public
    { Public declarations }
    cameraicon, brushicon, pathicon, axisicon, caricon: TOverlayIcon;
    coordstext, rotationtext: TOverlayText;   // del objeto activo
    btn_axes: TDarkButton;       // junto a "Menu": el angulo de los ejes
    btn_count: TDarkButton;      // cuantos objetos hay creados y cuantos del mapa borrados
    counttime: QWord;            // cuando se contaron
    pivotmark: TOverlayText;     // a su lado, mientras haya pivote
    hiddenmark: TOverlayText;    // y despues, mientras haya objetos ocultos
    loadcard: TLoadingCard;
    materials: TStrings;         // donde TDFFLoader escribe sus materiales
    logger: TMemo;               // el de wnd_log
    wantcolls: boolean;          // cargar tambien las colisiones
    gamemissing: boolean;        // no se encuentra el juego
    recents: TStringList;   // ID de los objetos colocados o elegidos en la vista, sin repetir; el ultimo, al final
    DC: hdc;
    rc: HGLRC;
    procedure Idle(Sender: TObject; var Done: boolean);
	procedure glDraw();
	procedure StreamView(budget: integer = 0; limit: integer = 0);
    procedure loadmodel(modelid: integer);
    procedure loadahead;
	function loadcoll(fobj: Pobjs): integer;
	procedure coll2newton(fname: string; coll: TColObject);

  end;

  TTxdUnit = class(TComponent)
  public
    filename: string;
		texture:  Ttxdloader;
    refcount: integer;
  end;

  TDFFUnit = class(TComponent)
  public
    IDE:      integer;
		model:    TDffLoader;
    markclear: boolean;
    lastframe: longword;
    lastdrawn: longword;
    copyflags: longword;
    lastrendercoords: TVector3f;
    txdref:   integer;
    collref:  TColObject;
    colllist: integer;
  end;

  Tmediastoreparent = class(TComponent)
  public

	end;

  Tlodinfo = packed record
    idenum:   integer;
    distance: single;
	end;

	Tlodarray = array[0..32] of Tlodinfo;

const
	SCREEN_NONE    = 0;
	SCREEN_XYPLANE = 1;
	SCREEN_XZPLANE = 2;
	SCREEN_YZPLANE = 3;
	SCREEN_XAXIS   = 4;
	SCREEN_YAXIS   = 5;
	SCREEN_ZAXIS   = 6;
	SCREEN_SCREEN  = 7;

	X = 0.525731112119133606;
	Z = 0.850650808352039932;


var




	undogroup: integer = 0;
	undohold: boolean = False;	// varias acciones en un solo paso: makeundogroup no hace nada
	// Lo deshecho, a la par: como estaba cada objeto y su linea de undostack.
	redostates, redosteps: TStringList;

	blobs: single = 0.02;
	nudgemp: single = 0.02;   // pasos del panel "Object": unidades...
	nudgerotmp: single = 1;   // ...y grados

  materialcolors: array[0..12] of longword = ($505000, $909000, $535E64, $32C092, $405F77, $7EE1E7, $FCE9A7, $446993, $D5C8BF, $A0AAAF, $63A52E, $E19364, $07ABF1

{
$005050,
$009090,
$645E53,
$92C032,
$775F40,
$E7E17E,
$A7E9FC,
$936944,
$BFC8D5,
$AFAAA0,
$2EA563,
$6493E1,
$F1AB07
});

  matmappers: array[0..178] of longword = (0, // Default
    0, // Tarmac
    0, // Tarmac (fucked)
    0, // Tarmac (really fucked)
	1, // Pavement
    1, // Pavement (fucked)
    2, // Gravel
    1, // Concrete (fucked)
    1, // Painted Ground
    3, // Grass (short, lush)
    3, // Grass (medium, lush)
    3, // Grass (long, lush)
    3, // Grass (short, dry)
    3, // Grass (medium, dry)
    3, // Grass (long, dry)
		3, // Golf Grass (rough)
		3, // Golf Grass (smooth)
    3, // Steep Slidy Grass
		9, // Steep Cliff
    4, // Flower Bed
    3, // Meadow
    4, // Waste Ground
    4, // Woodland Ground
    10, // Vegetation
    4, // Mud (wet)
    4, // Mud (dry)
    4, // Dirt
    4, // Dirt Track
    5, // Sand (deep)
    5, // Sand (medium)
    5, // Sand (compact)
    5, // Sand (arid)
    5, // Sand (more)
    5, // Sand (beach)
    1, // Concrete (beach)
    9, // Rock (dry)
    9, // Rock (wet)
    9, // Rock (cliff)
    11, // Water (riverbed)
    11, // Water (shallow)
    4, // Corn Field
    10, // Hedge
    7, // Wood (crates)
    7, // Wood (solid)
    7, // Wood (thin)
		6, // Glass
		6, // Glass Windows (large)
    6, // Glass Windows (small)
    12, // Empty1
    12, // Empty2
    8, // Garage Door
    8, // Thick Metal Plate
    8, // Scaffold Pole
    8, // Lamp Post
    8, // Metal Gate
    8, // Metal Chain fence
    8, // Girder
    8, // Fire Hydrant
    8, // Container
		8, // News Vendor
    12, // Wheelbase
    12, // Cardboard Box
    12, // Ped
    8, // Car
    8, // Car (panel)
    8, // Car (moving component)
    12, // Transparent Cloth
    12, // Rubber
    12, // Plastic
    9, // Transparent Stone
    7, // Wood (bench)
    12, // Carpet
    7, // Floorboard
    7, // Stairs (wood)
    5, // P Sand
		5, // P Sand (dense)
		5, // P Sand (arid)
    5, // P Sand (compact)
    5, // P Sand (rocky)
    5, // P Sand (beach)
    3, // P Grass (short)
    3, // P Grass (meadow)
    3, // P Grass (dry)
    4, // P Woodland
    4, // P Wood Dense
    2, // P Roadside
    5, // P Roadside Des
    4, // P Flowerbed
    4, // P Waste Ground
    1, // P Concrete
    12, // P Office Desk
    12, // P 711 Shelf 1
    12, // P 711 Shelf 2
    12, // P 711 Shelf 3
    12, // P Restuarant Table
    12, // P Bar Table
    5, // P Underwater (lush)
    5, // P Underwater (barren)
    5, // P Underwater (coral)
    5, // P Underwater (deep)
		4, // P Riverbed
    2, // P Rubble
    12, // P Bedroom Floor
    12, // P Kitchen Floor
    12, // P Livingroom Floor
		12, // P corridor Floor
		12, // P 711 Floor
    12, // P Fast Food Floor
    12, // P Skanky Floor
    9, // P Mountain
    4, // P Marsh
    10, // P Bushy
    10, // P Bushy (mix)
    10, // P Bushy (dry)
	10, // P Bushy (mid)
    3, // P Grass (wee flowers)
    3, // P Grass (dry, tall)
    3, // P Grass (lush, tall)
    3, // P Grass (green, mix)
    3, // P Grass (brown, mix)
    3, // P Grass (low)
    3, // P Grass (rocky)
    3, // P Grass (small trees)
    4, // P Dirt (rocky)
    4, // P Dirt (weeds)
    3, // P Grass (weeds)
    4, // P River Edge
    1, // P Poolside
    4, // P Forest (stumps)
    4, // P Forest (sticks)
    4, // P Forest (leaves)
    5, // P Desert Rocks
    4, // Forest (dry)
    4, // P Sparse Flowers
    2, // P Building Site
		1, // P Docklands
		1, // P Industrial
    1, // P Industrial Jetty
    1, // P Concrete (litter)
    1, // P Alley Rubbish
    2, // P Junkyard Piles
		4, // P Junkyard Ground
    4, // P Dump
    5, // P Cactus Dense
    1, // P Airport Ground
    4, // P Cornfield
    3, // P Grass (light)
    3, // P Grass (lighter)
    3, // P Grass (lighter 2)
    3, // P Grass (mid 1)
    3, // P Grass (mid 2)
    3, // P Grass (dark)
    3, // P Grass (dark 2)
    3, // P Grass (dirt mix)
    9, // P Riverbed (stone)
    4, // P Riverbed (shallow)
    4, // P Riverbed (weeds)
    5, // P Seaweed
    12, // Door
    12, // Plastic Barrier
    3, // Park Grass
    9, // Stairs (stone)
    8, // Stairs (metal)
    12, // Stairs (carpet)
    8, // Floor (metal)
		1, // Floor (concrete)
		12, // Bin Bag
    8, // Thin Metal Sheet
    8, // Metal Barrel
	12, // Plastic Cone
    12, // Plastic Dumpster
    8, // Metal Dumpster
    7, // Wood Picket Fence
    7, // Wood Slatted Fence
    7, // Wood Ranch Fence
    6, // Unbreakable Glass
    12, // Hay Bale
    12, // Gore
    12 // Rail Track
    );


	vdata: array [0..11] of Tvector3f = ((-X, 0.0, Z), (X, 0.0, Z), (-X, 0.0, -Z), (X, 0.0, -Z), (0.0, Z, X), (0.0, Z, -X), (0.0, -Z, X), (0.0, -Z, -X), (Z, X, 0.0), (-Z, X, 0.0), (Z, -X, 0.0), (-Z, -X, 0.0));

  tindices: array [0..19] of array [0..2] of GLint = ((0, 4, 1), (0, 9, 4), (9, 5, 4), (4, 5, 8), (4, 8, 1), (8, 10, 1), (8, 3, 10), (5, 3, 8), (5, 2, 3), (2, 7, 3), (7, 10, 3), (7, 6, 10), (7, 11, 6), (11, 0, 6), (0, 1, 6), (6, 1, 10), (9, 0, 11), (9, 11, 2), (9, 2, 5), (7, 2, 11));

  cursorseen: boolean = True;

  GtaEditor: TGtaEditor;
  GtaObject: Tmediastoreparent;

  nworld: PNewtonWorld = nil;

  newtonshapes: array[0..60000,0..1] of PNewtonCollision;
  newtonvehicles: array[0..2000] of PNewtonBody;

  mousecontrol: boolean = False;

  // Seleccion arrastrando: Shift con el boton izquierdo apretado fuera de los ejes.
  leftheld:     boolean = False;   // boton izquierdo apretado en la vista, sin eje
  shiftpos:     Tpoint;            // ultimo clic con Shift, para reconocer el doble
  shifttime:    QWord = 0;
  sweeping:     boolean = False;
  sweeppos:     Tpoint;            // hasta donde se ha recorrido la linea del raton
  // clic repetido sobre lo ya elegido: pasa a lo de detras (cycleselection)
  clickpos:     TPoint;            // el ultimo clic izquierdo y su hora
  clicktime:    QWord;
  clickrepeat:  (ckNone, ckObject, ckHandle, ckGroup);   // si al soltar toca pasar; ckHandle: en un eje; ckGroup: ahi y con Ctrl
  cyclefrom:    gluint;            // objeto que estaba elegido antes de pasar, o 0
  cycletime:    QWord;             // cuando, donde y con que camara
  cyclepos:     TPoint;
  cyclecam:     TCamera;
  notehover:    string;            // nota del objeto que hay bajo el puntero, o ''
  propshover:   string;            // y sus propiedades (PropertiesText)
  grouphover:   TGroupIds;         // y sus grupos: ver u_groups
  prefabhover:  integer;           // y su prefab, o 0: ver u_prefabs
  notetime:     QWord;             // hora, punto y camara de la ultima vez que se miro
  notepos:      TPoint;
  notecam:      TCamera;
  hoveripl:     integer = -1;   // el objeto bajo el raton, si hace falta saberlo; -1, ninguno
  hoveritem:    integer;
  sweepcam:     TCamera;           // camara y hora de la imagen de IdView en uso
  sweeptime:    QWord;
  sweepchanged: boolean = False;   // falta mostrar en el panel lo seleccionado
  sweepfirst:   integer = 0;       // cuantos habia elegidos al empezar

  FreeCamera: TFreeCamera;
  selection_now: TStringList; // copia de lb_selection para la imagen en curso
  lastcamtick: int64 = 0; // QueryPerformanceCounter de la imagen anterior

  working_gta_dir: string;

  gcp:   boolean = False;
  oldcp: Tpoint;

  keys: TKeyboardState;

  mmp:    single = 1.0; // timed multiplier thing
  Gizmo:      TGizmo;            // ejes del objeto seleccionado
  Snapper:    TSnapper;          // Shift al mover: pega a los objetos cercanos
  copied:     TCopiedObjects;    // CTRL+C
  turnheld:   boolean = False;   // Q o E siguen pulsadas: un giro por pulsacion
  pasteheld:  boolean = False;   // V sigue pulsada: no se repite el pegado
  axisobjs:   array of TAxisObject;     // los que mueven los ejes
  axispos, axisstart: TVector3f;        // posicion de esos objetos, ahora y al agarrarlos
  hiddencount: integer = 0;             // cuantos ha ocultado hideselection
  Ruler:      TRuler;                   // medidas y guias de lo seleccionado
  AxisSpot:   TAxisSpot;                // en que punto de ellos se ven los ejes
  axisrot:    array[0..2] of single;    // con un objeto, sus angulos; si no, lo girado
  clickmoved: boolean = False;          // el ultimo clic movio un eje
  axissaved:  boolean = False;          // ya hay paso de deshacer de este arrastre
  axisown:    boolean = False;          // en este giro, cada objeto sobre su sitio: Ctrl + Shift
  axisowns:   array of TVector3f;       // y sobre que punto gira cada uno
  axishidden: boolean = False;          // puntero oculto mientras se mueve con los ejes
  axiscentered: boolean = False;        // puntero puesto en el centro de los ejes...
  axiscenter: Tpoint;                   // ...aqui, en la pantalla
  escused:    boolean = False;          // ese ESC ha cerrado un panel
  optionrow:  integer = -1;      // fila de la primera casilla del cuadro de controles
  hinthover:  integer = -1;      // fila del cuadro de controles bajo el puntero
  showaxis:   boolean = True;    // casilla Toggle Axis
  mousemode:   integer = 0;       // que hace arrastrar sin los ejes (teclas 1 a 4)
  mouseauto:   boolean = True;    // lo eligen el boton del raton y Ctrl (tecla 5)
  framescale: single = 1.0;   // duracion de la imagen anterior; 1 = a 60 FPS
  panelpending: boolean = False; // falta mostrar en el panel lo que se ha movido
  movacc: single = 1.0;

  fpsclock:  integer;
  fpstext:   string;             // lo que se lee en la esquina de la vista
  fpsframes: longword = 0;

  nw: Tvector3f = (-2048, 2048, 100.0);
  SE: Tvector3f = (2048, -2048, 0.0);

  identity: TMatrix4f = ((1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1));

  lastimg:   integer;
  maploaded: boolean = False;
  startshown:   boolean = False;   // la ventana de inicio ya ha salido
  worldloading: boolean = False;
  starting:  boolean = True;    // aun en el panel de inicio: no se puede usar nada mas
  currentmap: string = '';      // archivo del mapa abierto; '' si aun no se ha guardado
  savedmap:   string = '';      // maptext la ultima vez que se guardo o abrio
  mapopen:   boolean = False;   // hay un mapa de la persona: creado, importado o editado

  city:   TGTAMAP;
	Camera: TCamera;

  is_picking: boolean = False;
	buffer:   array[1..1400] of longword;  // Selection Buffer
  hits:     integer;                     // Number of hits
  viewport: tvector4i;

  selipl:  longword = 0;
  selitem: longword = 0;

  sel_ide: integer;

  Selection: gluint;

  cx, cy:  integer;
  mouse3d: Tvector3f = (0, 0, 0);

  loadnext: TStrings;


  tx, ty:    integer;
  nightmode: boolean = False;

  // both -90 = topdown
  rotation_x_axis: single = -90.0;
  rotation_y_axis: single = 350.0;
  zoom:    single = 50;
  zoomadd: single = 0;

  StartV:      TVector3d;
  MouseButton: integer;
  MouseXVal, MouseYVal: integer;
	Speed, MoveMode, AxisMode: byte;

  CenX, CenY, CenZ: glFloat;

  texturegallery: TTextureGallery;

  prefabrenderid: string;
  prefabextrastr: string = '';

  cameradrag: boolean = False;
	lastmouse:  Tpoint;

  vehicletxd, particletxd, backgroundtxd: integer;

  map_water_edge:    single = 3000;
  water_extreme_end: single = 15500;

  light_position: array[0..3] of GLfloat = (0, 0, 1000, 1);
  light_ambient:  array[0..3] of GLfloat = (1, 1, 1, 1);
  light_none:     array[0..3] of GLfloat = (0, 0, 0, 1);
  opt_light:      single = 1;   // brillo elegido en las opciones, de 0 a 1

  MatDiffuse:  array [0..3] of GLfloat = (1.0, 1.0, 1.0, 1.0);
  MatSpecular: array [0..3] of GLfloat = (1.0, 1.0, 1.0, 1.0);
  MatShine:    GLfloat = 30.0;

  lastMouseWorldPos: Tvector;

const
  CAMERA_SPEED = 0.005;

  nxt: array[0..2] of integer = (1, 2, 0);



function findIDE(ide: longword; wantindex: boolean): Pobjs;

function AlphaLimit(id: integer): integer;

// El modelo ya cargado de un objeto, en GtaObject.Components, o -1.
function rendermodel(idenum: integer): integer;
function CameraLine: string;   // la primera linea de un .map
function CopiedFrom(inst: TINST): TCopiedObject;
function GetOpenGLPos(X, Y: integer): Tvector3f;   // el punto del mapa dibujado ahi

implementation

uses LazFileUtils, u_fullscreen, u_zones, u_workaxes, u_tutorial, u_axespanel, u_showcode, u_placeview, u_brush, u_brushpanel, u_brushobject, u_savedbrushes, u_path, u_pathpanel, u_export, u_mapinfo, u_infopanel, u_materials, u_effects, u_hitbox, u_carcolors, u_texfinder, u_objfinder, u_gllabel, u_mapwindows, u_worldmap, u_idview, u_options, u_camerapanel, u_objectpanel, u_objtools, u_objprops, u_tags, u_skin, u_rawpos, u_session, u_menulogo, u_groups, u_grouppanel, u_prefabs, u_controls, u_gamelight, u_intro, u_pivot, u_ingroups, u_updates;

{$R *.lfm}

const
  CLICK_SLACK = 4;   // pixeles que puede moverse el raton en un clic

  RULER_TEXTS: array[TRulerMode] of string = ('off', 'while moving', 'always');

function CreateGlRotateMatrix(angle, x, y, z: single): TMatrix;
var
  axis:   TVector3f;
  b, c, ac, s: single;
  invLen: single;
begin

  angle := geometry.degtorad(angle);

  invLen := RSqrt(x * x + y * y + z * z);
  x      := x * invLen;
  y      := y * invLen;
  z      := z * invLen;

	Result := IdentityHmgMatrix;

  c := cos(angle);
  s := sin(angle);

  Result[0, 0] := (x * x) * (1 - c) + c;
  Result[1, 0] := x * y * (1 - c) - z * s;
  Result[2, 0] := x * z * (1 - c) + y * s;

  Result[0, 1] := y * x * (1 - c) + z * s;
  Result[1, 1] := (y * y) * (1 - c) + c;
	Result[2, 1] := y * z * (1 - c) - x * s;

  Result[0, 2] := x * z * (1 - c) - y * s;
  Result[1, 2] := y * z * (1 - c) + x * s;
  Result[2, 2] := (z * z) * (1 - c) + c;

end;

function clamp360(angle: single): single;
begin
  Result := angle;

  if Result >= 360 then
    Result := Result - (system.trunc(Result) div 360 * 360);
  if Result < 0 then
    Result := 360 + Result - (system.trunc(Result) div 360 * 360);

  Assert((Result >= 0) and (Result <= 360), format('clamp360 failed for angle %f, produced %f!', [angle, Result]));

{
  while Result < 0 do
    Result := Result + 360;

  while Result > 360 do
    Result := Result - 360;
}
end;

procedure FindAll(const Path: string; Attr: integer; List: TStrings);
var
  Res:     TSearchRec;
  EOFound: boolean;
begin
  EOFound := False;
  if FindFirst(Path, Attr, Res) < 0 then
    exit
  else
    while not EOFound do
    begin
      List.Add(Res.Name);
      EOFound := FindNext(Res) <> 0;
	end;
  FindClose(Res);
end;

procedure cachewrite(serializeHandle: Pointer; const buffer: Pointer; size: integer); cdecl;
begin
  Tmemorystream(serializeHandle).Write(buffer^, size);
end;

procedure cacheread(serializeHandle: Pointer; const buffer: Pointer; size: integer); cdecl;
begin
  Tmemorystream(serializeHandle).Read(buffer^, size);
end;

procedure Tgtaeditor.updateeditorfromipl;
begin
  panelpending := False;
  if (wnd_object <> nil) and wnd_object.Visible then
    wnd_object.Reload;
end;

procedure ScreenToWorldCoordsDrag(X, Y: double; var OutV: TVector3d);
var
  Proj:     TMatrix4d;
  Modl:     TMatrix4d;
  ViewPort: TVector4i;
  FindV, NearV, DiffV: TVector3d;
begin
  //  wglMakeCurrent(dc, rc);

  glGetDoublev(GL_PROJECTION_MATRIX, @Proj);
  glGetDoublev(GL_MODELVIEW_MATRIX, @Modl);
  glGetIntegerv(GL_VIEWPORT, @ViewPort);
  Modl[3][0] := 0;
  Modl[3][1] := 0;
  Modl[3][2] := 0;
  Y := Viewport[3] - Y - 1;

  gluUnProject(X, Y, 0, Modl, Proj, ViewPort, @NearV[0], @NearV[1], @NearV[2]);
  gluUnProject(X, Y, 1, Modl, Proj, ViewPort, @DiffV[0], @DiffV[1], @DiffV[2]);

  DiffV[0] := DiffV[0] - NearV[0];
  DiffV[1] := DiffV[1] - NearV[1];
  DiffV[2] := DiffV[2] - NearV[2];

  FindV[2] := CenZ - NearV[2];
  FindV[0] := NearV[0] + (FindV[2] / DiffV[2]) * DiffV[0];
  FindV[1] := NearV[1] + (FindV[2] / DiffV[2]) * DiffV[1];

  OutV[0] := NearV[0] + FindV[0];
  OutV[1] := NearV[1] + FindV[1];
  OutV[2] := NearV[2] + FindV[2];
end;

procedure ScreenToWorldCoords(X, Y: double; ObjV: TVector3d; inMode: byte; var OutV: TVector3d);
var
  Proj:     TMatrix4d;
  Modl:     TMatrix4d;
  ViewPort: TVector4i;
  FindV, NearV, DiffV: TVector3d;
begin
  //  wglMakeCurrent(dc, rc);

  glGetDoublev(GL_PROJECTION_MATRIX, @Proj);
  glGetDoublev(GL_MODELVIEW_MATRIX, @Modl);
  glGetIntegerv(GL_VIEWPORT, @ViewPort);
  Y := Viewport[3] - Y - 1;

  gluUnProject(X, Y, 0, Modl, Proj, ViewPort, @NearV[0], @NearV[1], @NearV[2]);
  gluUnProject(X, Y, 1, Modl, Proj, ViewPort, @DiffV[0], @DiffV[1], @DiffV[2]);

  DiffV[0] := DiffV[0] - NearV[0];
  DiffV[1] := DiffV[1] - NearV[1];
  DiffV[2] := DiffV[2] - NearV[2];

  case inMode of
    SCREEN_XYPLANE:
    begin
      FindV[2] := ObjV[2] - NearV[2];
      FindV[0] := NearV[0] + (FindV[2] / DiffV[2]) * DiffV[0];
      FindV[1] := NearV[1] + (FindV[2] / DiffV[2]) * DiffV[1];

      OutV[0] := NearV[0] + FindV[0];
      OutV[1] := NearV[1] + FindV[1];
      OutV[2] := NearV[2] + FindV[2];
    end;
    SCREEN_XZPLANE:
    begin
      FindV[1] := ObjV[1] - NearV[1];
      FindV[0] := NearV[0] + (FindV[1] / DiffV[1]) * DiffV[0];
      FindV[2] := NearV[2] + (FindV[1] / DiffV[1]) * DiffV[2];

      OutV[0] := NearV[0] + FindV[0];
      OutV[1] := NearV[1] + FindV[1];
      OutV[2] := NearV[2] + FindV[2];
    end;
    SCREEN_YZPLANE:
    begin
      FindV[0] := ObjV[0] - NearV[0];
      FindV[1] := NearV[1] + (FindV[0] / DiffV[0]) * DiffV[1];
      FindV[2] := NearV[2] + (FindV[0] / DiffV[0]) * DiffV[2];

      OutV[0] := NearV[0] + FindV[0];
      OutV[1] := NearV[1] + FindV[1];
      OutV[2] := NearV[2] + FindV[2];
    end;
	SCREEN_XAXIS:
    begin
      FindV[1] := ObjV[1] - NearV[1];
      FindV[2] := ObjV[2] - NearV[2];
      FindV[0] := NearV[0] + (FindV[2] / DiffV[2]) * DiffV[0];

      OutV[0] := NearV[0] + FindV[0];
      OutV[1] := NearV[1] + FindV[1];
      OutV[2] := NearV[2] + FindV[2];
    end;
    SCREEN_YAXIS:
    begin
      FindV[0] := ObjV[0] - NearV[0];
      FindV[2] := ObjV[2] - NearV[2];
      FindV[1] := NearV[1] + (FindV[2] / DiffV[2]) * DiffV[1];

      OutV[0] := NearV[0] + FindV[0];
      OutV[1] := NearV[1] + FindV[1];
      OutV[2] := NearV[2] + FindV[2];
    end;
    SCREEN_ZAXIS:
    begin
      FindV[0] := ObjV[0] - NearV[0];
      FindV[1] := ObjV[1] - NearV[1];
      FindV[2] := NearV[2] + (FindV[1] / DiffV[1]) * DiffV[2];

      OutV[0] := NearV[0] + FindV[0];
      OutV[1] := NearV[1] + FindV[1];
      OutV[2] := NearV[2] + FindV[2];
    end;
  end;
end;


procedure ScanLinesFromRaw(stream: Tstream; Bitmap: TBitmap; linebytes: integer);
var
  y: longint;
begin
  for y := bitmap.Height - 1 downto 0 do
    stream.Read(Bitmap.ScanLine[y]^, linebytes);
end;

function GetOpenGLPos(X, Y: integer): Tvector3f;
var
  viewport:   Tvector4i;
  modelview:  tmatrix4d;
  projection: tmatrix4d;
  winZ, winY: single;
  rx, ry, rz: double;
  worldok:    longword;
begin
  glGetDoublev(GL_MODELVIEW_MATRIX, @modelview);                          // Get the Current Modelview matrix
  glGetDoublev(GL_PROJECTION_MATRIX, @projection);                        // Get the Current Projection Matrix
  glGetIntegerv(GL_VIEWPORT, @viewport);                                  // Get the Current Viewport

  winY := viewport[3] - y;                                                 //Change from Win32 to OpenGL coordinate system

  glReadPixels(X, geometry.Round(winY), 1, 1, GL_DEPTH_COMPONENT, GL_FLOAT, @winZ);//Read the Depth value at the current X and Y position
  worldok := gluUnProject(X, winY, winZ,
    modelview, projection, viewport,                             // Get the vector for the current mouse position
    @rx, @ry, @rz);                         // And Return it from the function

  rz := rz;

  //  ry:= - ry;

  worldok := integer((rz > 0) and (rz < 8));

  Result[0] := rx;
  Result[1] := ry;
  Result[2] := rz;
end;

procedure GlEnable2D;
var
  vport: array[0..3] of integer;
begin
  glGetIntegerv(GL_VIEWPORT, @vPort);

  glMatrixMode(GL_PROJECTION);
  glPushMatrix;
  glLoadIdentity;
  glOrtho(0, vPort[2], 0, vPort[3], -1, 1);

  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  glLoadIdentity;
end;

procedure GlDisable2D;
begin
  glMatrixMode(GL_PROJECTION);
  glPopMatrix;
  glMatrixMode(GL_MODELVIEW);
  glPopMatrix;
end;

procedure startpicking;
begin
  fillchar(buffer, sizeof(buffer), #0);

  glSelectBuffer(high(buffer), @buffer);               // Tell OpenGL To Use Our Array For Selection

  // Puts OpenGL In Selection Mode. Nothing Will Be Drawn.  Object ID's and Extents Are Stored In The Buffer.
  glRenderMode(GL_SELECT);

  glInitNames;                   // Initializes The Name Stack

  // This Sets The 'viewport' Array To The Size And Location Of The Screen Relative To The Window
  glGetIntegerv(GL_VIEWPORT, @viewport);
  glMatrixMode(GL_PROJECTION);   // Selects The Projection Matrix
  glPushMatrix;                   // Push The Projection Matrix
  glLoadIdentity;                 // Resets The Matrix

  gluPickMatrix(cx, (viewport[3] - cy), 1.0, 1.0, viewport);  // Zoom into a small area where the mouse is
  gluPerspective(45.0, (viewport[2] - viewport[0]) / (viewport[3] - viewport[1]), 0.2, 10000.0);  // Do the perspective calculations. Last value = max clipping depth
  //  gluPerspective(45.0, (viewport[2]-viewport[0])/(viewport[3]-viewport[1]), 0.1, 10000.0); // Apply The Perspective Matrix

  //  glPushName(1337);               // Push At Least One Entry Onto The Stack

  glMatrixMode(GL_MODELVIEW);      // Select The Modelview Matrix
end;

procedure endpicking;

var
  //  tst:   string;
  i: longword;
  //  xfar, xnear: single;
  //  hit:   PHit;
  //  xyz:   tvector3f;

  //  idx: integer;
  //  ids: string;

  fof, fnf: single;

  column: array[0..High(buffer) div 4 - 1] of THit;

begin

  glMatrixMode(GL_PROJECTION);     // Select The Projection Matrix
  glPopMatrix;                     // Pop The Projection Matrix
  glMatrixMode(GL_MODELVIEW);      // Select The Modelview Matrix
  hits := glRenderMode(GL_RENDER); // Switch To Render Mode, Find Out How Many

  if (hits < 0) or (hits > length(column)) then
    hits := length(column);   // no cabian todos
  if (hits > 0) then
  begin

    fillchar(column, sizeof(column), 0);
    CopyMemory(@column[0], @buffer, hits * 16);

    selection := hits - 1;

    for i := 0 to hits - 1 do
    begin

      fof := column[i].DNear * (1 / MaxInt);
      fnf := column[selection].DNear * (1 / MaxInt);

      if fof <= fnf then
        Selection := i;
    end;

    selection := column[selection].Name;

  end;

end;

var
  // Donde esta cada cosa, para no recorrer listas de miles en cada imagen. Lo que dicen
  // unitat y texat se comprueba al usarlo: puede haberse descargado.
  ideat: array of Pobjs;       // por ID, en los .ide
  idecity: TGTAMAP = nil;      // de quien es ideat
  unitat: array of integer;    // por ID, el TDFFUnit en GtaObject, mas 1; 0 si nunca se cargo
  texat: TStringList;          // por nombre, el TTxdUnit en GtaObject; ordenada
  freetexs: array of integer;  // los TTxdUnit descargados, para usarlos otra vez

function IsTextureLoaded(Texname: string): integer;
var
  i: integer;
begin
  Result := -1;
  if texat.Find(Texname, i) = False then
    exit;
  i := integer(PtrUInt(texat.Objects[i]));
  if (TTxdUnit(GtaObject.Components[i]).filename = Texname) and (TTxdUnit(GtaObject.Components[i]).texture <> nil) then
    Result := i;
end;

// Apunta donde esta una textura recien cargada; ya con su filename.
procedure TextureLoaded(which: TTxdUnit);
var
  i: integer;
begin
  if texat.Find(which.filename, i) then
    texat.Objects[i] := TObject(PtrUInt(which.ComponentIndex))
  else
    texat.AddObject(which.filename, TObject(PtrUInt(which.ComponentIndex)));
end;

// Un TTxdUnit vacio: uno descargado, que ya nadie usa, o uno nuevo.
function EmptyTexture: TTxdUnit;
begin
  if length(freetexs) > 0 then
  begin
    Result := TTxdUnit(GtaObject.Components[freetexs[high(freetexs)]]);
    setlength(freetexs, high(freetexs));
  end
  else
    Result := TTxdUnit.Create(GtaObject);
end;

function IsCollLoaded(ColName: string): integer;
var
  i: integer;
begin

  Result := -1;

  for i := 0 to GtaObject.ComponentCount - 1 do
    if GtaObject.Components[i] <> nil then
      if GtaObject.Components[i] is TColObject then
        if (GtaObject.Components[i] as TColObject).Name = ColName then
          //          if (GtaObject.Components[i] as TColObject). <> nil then
        begin
          Result := i;
          exit;
        end;

end;

function rendermodel(idenum: integer): integer;
begin
  Result := -1;
  if (idenum < 0) or (idenum >= length(unitat)) or (unitat[idenum] = 0) then
    exit;
  if TDFFUnit(GtaObject.Components[unitat[idenum] - 1]).model <> nil then
    Result := unitat[idenum] - 1;
end;

// El TDFFUnit de un modelo que se va a cargar. Si ya se cargo y se descargo es el mismo.
function EmptyUnit(id: integer): TDFFUnit;
begin
  if id >= length(unitat) then
    setlength(unitat, id + 1000);
  if unitat[id] = 0 then
    unitat[id] := TDFFUnit.Create(GtaObject).ComponentIndex + 1;
  Result := TDFFUnit(GtaObject.Components[unitat[id] - 1]);
end;

function GetTempDir: string;
var
  n: dword;
  p: PChar;
begin
  n := MAX_PATH;
  p := stralloc(n);
  gettemppath(n, p);
  Result := strpas(p);
  strdispose(p);
end;

function findIDE(ide: longword; wantindex: boolean): Pobjs;
var
	iide, ii, i: longword;
  needdff:  string;
  needtxd:  string;

  // El primero de cada ID; ninguno se anade ni se quita con el juego ya cargado.
  procedure indexall;
  var
    a, b: integer;
  begin
    ideat := nil;
    for a := high(city.IDE) downto 0 do
      for b := high(city.IDE[a].Objects) downto 0 do
      begin
        if integer(city.IDE[a].Objects[b].ID) >= length(ideat) then
          setlength(ideat, city.IDE[a].Objects[b].ID + 1000);
        ideat[city.IDE[a].Objects[b].ID] := @city.IDE[a].Objects[b];
      end;
    idecity := city;
  end;

  procedure lookupfile(findthis: string; imgidx: integer; var outidx: integer; var outimg: integer);
	begin

		outidx:= -1;
		outimg:= -1;

		outidx := city.imglist[imgidx].Indexof(findthis);

		if outidx <> -1 then
			outimg := imgidx;
  end;

begin
  Result := nil;

  if (wantindex = False) and city.loaded then
  begin
    if idecity <> city then
      indexall;
    if ide < longword(length(ideat)) then
      Result := ideat[ide];
    exit;
  end;

  for iide := 0 to high(city.IDE) do
  begin
    if city.IDE[iide].Objects <> nil then
      for ii := 0 to high(city.IDE[iide].Objects) do
      begin
        if city.IDE[iide].Objects[ii].ID = ide then
        begin

          if wantindex = True then
		  begin
{
						city.IDE[iide].Objects[ii].ModelName:= 'electromagnet1';
						city.IDE[iide].Objects[ii].TextureName:= 'electromagnet1';
}
            city.IDE[iide].Objects[ii].modelinimg := -1;
            city.IDE[iide].Objects[ii].txdinimg   := -1;

            needdff := lowercase(city.IDE[iide].Objects[ii].ModelName + '.dff');
						needtxd := lowercase(city.IDE[iide].Objects[ii].TextureName + '.txd');

						// todos, tambien cutscene.img: SA-MP usa texturas de ahi (la mesa 19922, por ejemplo)
						for i:= high(city.imglist) downto 0 do begin
							if city.imglist[i] <> nil then
							begin
								if city.IDE[iide].Objects[ii].modelinimg = -1 then
									lookupfile(needdff, i, city.IDE[iide].Objects[ii].Modelidx, city.IDE[iide].Objects[ii].modelinimg);
								if city.IDE[iide].Objects[ii].TXDInIMG = -1 then
									lookupfile(needtxd, i, city.IDE[iide].Objects[ii].Textureidx, city.IDE[iide].Objects[ii].TXDInIMG);
							end;
						end;

						if city.IDE[iide].Objects[ii].Modelidx = -1 then
							gtaeditor.logger.Lines.Add('CANNOT FIND DFF: ' + needdff);

            if city.IDE[iide].Objects[ii].Textureidx = -1 then
              gtaeditor.logger.Lines.Add('CANNOT FIND TXD: ' + needtxd);

          end;

          Result := @city.IDE[iide].Objects[ii];
          exit;
        end;
      end;
  end;

end;

procedure UnloadUnneededTextures;
var
  i: integer;
  //  removedtexs: TStrings;
begin

  //  removedtexs:= TStringList.Create;

  if GtaObject = nil then
    exit;

  for i := GtaObject.ComponentCount - 1 downto 0 do
    if GtaObject.Components[i] <> nil then
      if GtaObject.Components[i] is TTxdUnit then
        if (GtaObject.Components[i] as TTxdUnit).texture <> nil then
          if (GtaObject.Components[i] as TTxdUnit).refcount < 1 then
          begin
            //         if ft > 10 then exit; // only 10 at a time!
			//GtaEditor.logger.lines.add('Unloading texture: ' + (GtaObject.Components[i] as TTxdUnit).filename + '.txd');
            (GtaObject.Components[i] as TTxdUnit).texture.unload;
            (GtaObject.Components[i] as TTxdUnit).texture.Free;
            (GtaObject.Components[i] as TTxdUnit).texture := nil;
            (GtaObject.Components[i] as TTxdUnit).filename := '';
            setlength(freetexs, length(freetexs) + 1);
            freetexs[high(freetexs)] := i;

            // don't delete it - improper referencing by INDEX from tdffunit will make a rather nice crash, this might be connected to threading'n stuff..
            //            (GtaObject.Components[i] as TTxdUnit).Free;
            //            removedtexs.Add(inttostr(i))
          end;

  // remove all txdrefs - (GtaObject.Components[i] as TDFFUnit).txdref
{
  for i := GtaObject.ComponentCount - 1 downto 0 do
    if GtaObject.Components[i] <> nil then
      if GtaObject.Components[i] is TDFFUnit then
        if (GtaObject.Components[i] as TDFFUnit).model <> nil then with (GtaObject.Components[i] as TDFFUnit) do begin

          if removedtexs.IndexOf(inttostr(txdref)) <> -1 then begin
            txdref:= -1;
          end;

        end;
}
end;

procedure UnloadUnneededModels(forceunloadall: boolean);
var
  i:    integer;
  fobj: Pobjs;
  temp: tvector3f;
begin

  if GtaObject = nil then
    exit;

  for i := GtaObject.ComponentCount - 1 downto 0 do
    if GtaObject.Components[i] <> nil then
      if GtaObject.Components[i] is TDFFUnit then
        if (GtaObject.Components[i] as TDFFUnit).model <> nil then
          if ((GtaObject.Components[i] as TDFFUnit).lastframe < fpsframes) or (forceunloadall = True) then
          begin // wasn't drawn the last frame
            if ((GtaObject.Components[i] as TDFFUnit).lastdrawn + 5000 < gettickcount) or (forceunloadall = True) then
            begin // wasn't drawn in last 5 seconds

              // TODO: do not unload if within streaming range - if distance < drawdistance.position then

              temp := geometry.VectorSubtract(Camera.Position, (GtaObject.Components[i] as TDFFUnit).lastrendercoords);

              if (geometry.VectorLength(temp) < gtaeditor.drawdistance.Position) and (forceunloadall = False) then
                continue;

              if (GtaObject.Components[i] as TDFFUnit).model.used = True then
                continue; // can't unload it now, ffs.

              if (GtaObject.Components[i] as TDFFUnit).txdref <> -1 then
			  begin // decrese reference count
                (GtaObject.Components[(GtaObject.Components[i] as TDFFUnit).txdref] as TTxdUnit).refcount :=
                  (GtaObject.Components[(GtaObject.Components[i] as TDFFUnit).txdref] as TTxdUnit).refcount - 1;
              end;

              //fobj := findIDE(((GtaObject.Components[i] as TDFFUnit).IDE), False);
              //fobj.Model:= -1;

              //GtaEditor.logger.Lines.add('Unloading Model: ' + fobj.ModelName + '.dff');

              // free it up
              (GtaObject.Components[i] as TDFFUnit).model.Unload;
              (GtaObject.Components[i] as TDFFUnit).model.Free;
              (GtaObject.Components[i] as TDFFUnit).model := nil;
              (GtaObject.Components[i] as TDFFUnit).markclear := True;

              {

              city.IPL[iplfile].InstObjects[IplItem] LoadedModelIndex
              if (GtaObject.Components[LoadedModelIndex] as TDFFUnit).IDE = id then begin

              }
            end;

          end;
end;

procedure glInit();
begin
  //glClearColor(0.0, 0.0, 0.0, 0.0);

  glClearColor(32 / 255, 39 / 255, 29 / 255, 0.0); // ugly green

  glShadeModel(GL_SMOOTH);

  glClearDepth(1.0);
  glEnable(GL_DEPTH_TEST);
  glDepthFunc(GL_LESS);

  gldisable(gl_dither);

  glenable(gl_texture_2d);
  gldisable(GL_BLEND);

  glHint(GL_PERSPECTIVE_CORRECTION_HINT, GL_FASTEST);

{
  Camera.PositionCamera(
    80, 288 + 100, 16 - 100,
    80, 288, 17,
    0, 1, 0);

  Camera.MoveCamera(0.98);
}

  //  Camera.PositionCamera(80, 288, 16, 80, 288, 17, 0, 1, 0);

  Camera.Position[0] := 366.15;
  Camera.Position[1] := 1762.83;
  Camera.Position[2] := 158.91;

  Camera.View[0] := 365.31;
  Camera.View[1] := 1763.38;
  Camera.View[2] := 158.06;

  Camera.UpVector[0] := 0;
  Camera.UpVector[1] := 0;
  Camera.UpVector[2] := 1;

end;

// Borra los objetos seleccionados, en un solo paso de deshacer.
// Para los avisos: 'nombre (ID)', o cuantos son si hay varios.
function TGtaEditor.selectionname(count, id: integer): string;
begin
  if (count > 1) and (PrefabSelected > 0) then
    Result := PlacedName(PrefabSelected) + ' (prefab)'
  else if count > 1 then
    Result := format('%d objects', [count])
  else if id = SKIN_ID then
    Result := 'raw position'
  else if findIDE(id, False) <> nil then
    Result := format('%s (%d)', [findIDE(id, False).ModelName, id])
  else
    Result := IntToStr(id);
end;

// Devuelve que se ha borrado, o '' si no habia nada que borrar.
function TGtaEditor.deleteselection: string;
var
	i, count, id: integer;
	tipl, titem: integer;
begin

	makeundogroup();
	count := 0;
	id    := 0;

	for i:= 0 to lb_selection.items.count-1 do begin

	textparser.setworkspace(lb_selection.Items[i]);

	tipl:= textparser.intindex(0);
	titem:= textparser.intindex(1);

	if city.IPL[tipl].InstObjects[titem].deleted then
		continue;

	count := count + 1;
	id    := city.IPL[tipl].InstObjects[titem].id;

	makeundo(tipl, titem, 1, 'deleted object');

	city.IPL[tipl].InstObjects[titem].deleted := True;

	if city.IPL[tipl].InstObjects[titem].lod <> -1 then begin
		makeundo(tipl, city.IPL[tipl].InstObjects[titem].lod, 1, 'deleted object');
		city.IPL[tipl].InstObjects[city.IPL[tipl].InstObjects[titem].lod].deleted := True;
	end;

	mapedited();

	end;

	Result := '';
	if count > 0 then
		Result := selectionname(count, id);

end;

procedure TGtaEditor.Idle(Sender: TObject; var Done: boolean);
var
  hk: THotkey;
  nudging: boolean;   // se mueve lo seleccionado con el teclado
  i: integer;
	chead: single;
	tipl, titem: integer;

  // Mirando con la camara, las teclas de volar no mueven lo seleccionado.
  function NudgeHeld(hk: THotkey): boolean;
  begin
    Result := HotkeyHeld(hk, keys) and ((gcp = False) or (FlyKey(HotkeyCode(hk)) = False) or
      ((keys[VK_RBUTTON] <= 13) and (HotkeyOf(HotkeyCode(hk), [ssAlt]) = hk)));   // elegida con Alt: ver updatefreecamera
  end;

begin

  if pnl_addide.Visible = True then
  begin
    renderpredabbtnClick(renderpredabbtn);
	exit;
  end;

  if Intro.Running then
  begin
    playintro;
    Done := False;
    exit;
  end;

  if CheckBox1.Checked = False then
    if GetForegroundWindow <> Handle then
      exit;

  Done := False;

  if maploaded = False then
    exit;

	GetKeyboardState(keys);

  nudging := False;
  for hk := Low(THotkey) to High(THotkey) do
    nudging := nudging or ((hk in NUDGE_KEYS) and NudgeHeld(hk));

  for i:= 0 to lb_selection.items.count-1 do begin

	textparser.setworkspace(lb_selection.Items[i]);

	tipl:= textparser.intindex(0);
	titem:= textparser.intindex(1);

	if (tipl > 0) and (titem > 0) then
		if (cursorinview() = True) and city.IPL[tipl].InstObjects[titem].added = True then
		begin

				if NudgeHeld(hkSpinLeft) then
				begin
					makeundo(tipl, titem, 1, 'edited');
					city.IPL[tipl].InstObjects[titem].ruz := clamp360(city.IPL[tipl].InstObjects[titem].ruz + 0.01 * mmp * framescale);
          panelpending := True;
          city.IPL[tipl].InstObjects[titem].SetGTARotation(city.IPL[tipl].InstObjects[titem].rux, city.IPL[tipl].InstObjects[titem].ruy, city.IPL[tipl].InstObjects[titem].ruz);
          a2mp;
        end;

				if NudgeHeld(hkSpinRight) then
				begin
					makeundo(tipl, titem, 1, 'edited');
          city.IPL[tipl].InstObjects[titem].ruz := clamp360(city.IPL[tipl].InstObjects[titem].ruz - 0.01 * mmp * framescale);
          panelpending := True;
          city.IPL[tipl].InstObjects[titem].SetGTARotation(city.IPL[tipl].InstObjects[titem].rux, city.IPL[tipl].InstObjects[titem].ruy, city.IPL[tipl].InstObjects[titem].ruz);
          a2mp;
        end;

        if NudgeHeld(hkRaise) then
				begin
					makeundo(tipl, titem, 1, 'edited');
          city.IPL[tipl].InstObjects[titem].Location[2] := city.IPL[tipl].InstObjects[titem].Location[2] + 0.01 * mmp * framescale;
          panelpending := True;
          a2mp;
        end;
        if NudgeHeld(hkLower) then
				begin
					makeundo(tipl, titem, 1, 'edited');
          city.IPL[tipl].InstObjects[titem].Location[2] := city.IPL[tipl].InstObjects[titem].Location[2] - 0.01 * mmp * framescale;
          panelpending := True;
          a2mp;
        end;

        if NudgeHeld(hkNudgeLeft) then
				begin
					chead := camera.getheading;
					makeundo(tipl, titem, 1, 'edited');
					city.IPL[tipl].InstObjects[titem].Location[0] := city.IPL[tipl].InstObjects[titem].Location[0] + (cos(chead + 1.57079633) * 0.01 * mmp * framescale);
          city.IPL[tipl].InstObjects[titem].Location[1] := city.IPL[tipl].InstObjects[titem].Location[1] + (sin(chead + 1.57079633) * 0.01 * mmp * framescale);
          panelpending := True;
          a2mp;
        end;
        if NudgeHeld(hkNudgeRight) then
        begin
					chead := camera.getheading;
					makeundo(tipl, titem, 1, 'edited');
          city.IPL[tipl].InstObjects[titem].Location[0] := city.IPL[tipl].InstObjects[titem].Location[0] - (cos(chead + 1.57079633) * 0.01 * mmp * framescale);
          city.IPL[tipl].InstObjects[titem].Location[1] := city.IPL[tipl].InstObjects[titem].Location[1] - (sin(chead + 1.57079633) * 0.01 * mmp * framescale);
          panelpending := True;
          a2mp;
        end;


        if NudgeHeld(hkNudgeForward) then
        begin
					chead := camera.getheading;
					makeundo(tipl, titem, 1, 'edited');
          city.IPL[tipl].InstObjects[titem].Location[0] := city.IPL[tipl].InstObjects[titem].Location[0] + (cos(chead) * 0.01 * mmp * framescale);
          city.IPL[tipl].InstObjects[titem].Location[1] := city.IPL[tipl].InstObjects[titem].Location[1] + (sin(chead) * 0.01 * mmp * framescale);
          panelpending := True;
          a2mp;
        end;
        if NudgeHeld(hkNudgeBack) then
        begin
					chead := camera.getheading;
					makeundo(tipl, titem, 1, 'edited');
          city.IPL[tipl].InstObjects[titem].Location[0] := city.IPL[tipl].InstObjects[titem].Location[0] - (cos(chead) * 0.01 * mmp * framescale);
					city.IPL[tipl].InstObjects[titem].Location[1] := city.IPL[tipl].InstObjects[titem].Location[1] - (sin(chead) * 0.01 * mmp * framescale);
          panelpending := True;
          a2mp;
        end;

      if nudging = False then
      begin
        // al soltar las flechas empieza otro paso de deshacer
        if (mmp <> 10) and (mousecontrol = False) then
          makeundogroup();
        mmp := 10;
      end;

    end; // cursor in view

	end;

  Gizmo.Follow(Camera, framescale / 60); // antes de arrastrar: el objeto va con la camara
  dragobject;
  updatefreecamera;
  if Painter.Painting and (keys[VK_LBUTTON] <= 13) then
    Painter.Release    // se solto con otra ventana delante y no llego el aviso
  else
    Painter.Update;
  if (PathMaker.Dragging >= 0) and (keys[VK_LBUTTON] <= 13) then
    PathMaker.Release;
  PathMaker.Update;
  axiscursor;
  updateicons;
  hovernote;
  if wnd_objfinder <> nil then
    wnd_objfinder.UpdatePlaced;

  // Pocos milisegundos por imagen al moverse, para que cargar no de tirones.
  if FreeCamera.Moving then
    StreamView(6, streamlimit.Position)
  else
    StreamView(40, streamlimit.Position);
  loadahead;

  application.Tag := application.Tag + 1;
  StepMotions;
  // lo que destape un panel al moverse sale ya en esta imagen: sin esto se veria antes el fondo
  ValidateRect(GlPanel.Handle, nil);
  glDraw;
  Inc(fpsclock);
  SwapBuffers(DC);
end;

type
  TWanted = record
    id: integer;
    away: single;
    place: TVector3f;
  end;
  // Modelos que faltan, sin repetir y con la distancia del mas cercano de cada uno.
  TWantedList = record
    items: array of TWanted;
    count: integer;
    at: array of record stamp: longword; index: integer; end;   // por ID; vale si stamp es el de la lista
    stamp: longword;
  end;

  TNearby = record
    inst: TINST;
    ipl, item: integer;
  end;

var
  { Objetos del juego que pueden verse desde donde esta la camara. Son unos 50 000 en todo
    el mapa: se apartan estos y se vuelven a buscar al alejarse NEAR_MARGIN. De ellos si se
    mira todo en cada imagen: donde estan, si se han borrado... Los del mapa que se edita,
    el ultimo IPL, no estan aqui. nearby[True] es el de drawplace, con otra camara. }
  nearby: array[boolean] of record
    items: array of TNearby;
    count: integer;
    x, y: single;
    reach, ipls: integer;
    stamp: longword;
    age: integer;
    hidden: integer;    // de los que no estan en items, cuantos ha ocultado hideselection
  end;
  nearstamp: longword = 1;   // al cambiarlo se vuelven a buscar: ver forgetnearby

  missing: TWantedList;      // de la imagen que se dibuja
  ahead: TWantedList;        // de loadahead
  aheadnext: integer = 0;    // el siguiente de ahead
  aheadfrom, stillat: TVector3f;
  aheadstamp: longword = 0;
  stillsince: double = 0;

  // Como se dibujo la ultima imagen normal; para compilemodel
  drawnlit, drawnnight: boolean;
  drawnlook: integer = hl_normal;
  unittextures: TList = nil;
  selectstamp: longword = 0;

const
  NEAR_MARGIN = 80;
  NEAR_AGE    = 60;     // imagenes; por si algo ha cambiado sin avisar

function Clock: double;   // en milisegundos
var
  now, freq: int64;
begin
  QueryPerformanceCounter(now);
  QueryPerformanceFrequency(freq);
  Result := now * 1000 / freq;
end;

// Hay que llamarlo si aparece, se mueve de golpe o se oculta un objeto del juego.
procedure forgetnearby;
begin
  Inc(nearstamp);
end;

procedure findnearby(place: boolean; reach: integer);
var
  L, i: integer;
begin
  with nearby[place] do
  begin
    Inc(age);
    if (stamp = nearstamp) and (ipls = length(city.IPL)) and (reach = nearby[place].reach) and (age < NEAR_AGE) and
      (abs(Camera.Position[0] - x) < NEAR_MARGIN) and (abs(Camera.Position[1] - y) < NEAR_MARGIN) then
      exit;
    stamp  := nearstamp;
    ipls   := length(city.IPL);
    age    := 0;
    x      := Camera.Position[0];
    y      := Camera.Position[1];
    count  := 0;
    hidden := 0;
  end;
  nearby[place].reach := reach;
  reach := reach + NEAR_MARGIN;
  for L := 0 to high(city.IPL) - 1 do
    for i := 0 to high(city.IPL[L].InstObjects) do
      with city.IPL[L].InstObjects[i] do
        if (abs(Location[0] - nearby[place].x) <= reach) and (abs(Location[1] - nearby[place].y) <= reach) then
          with nearby[place] do
          begin
            if count = length(items) then
              setlength(items, count + 4096);
            items[count].inst := city.IPL[L].InstObjects[i];
            items[count].ipl  := L;
            items[count].item := i;
            Inc(count);
          end
        else if unseen and (deleted = False) and (lodobject = False) then
          Inc(nearby[place].hidden);
end;

// Apunta un modelo que falta. Antes de empezar una lista: count := 0 y otro stamp.
procedure want(var list: TWantedList; id: integer; away: single; const place: TVector3f);
begin
  if (id < 0) or (findIDE(id, False) = nil) then
    exit;
  if id >= length(list.at) then
    setlength(list.at, id + 1000);
  if list.at[id].stamp = list.stamp then
  begin
    if away >= list.items[list.at[id].index].away then
      exit;
  end
  else
  begin
    if list.count = length(list.items) then
      setlength(list.items, list.count + 256);
    list.at[id].stamp := list.stamp;
    list.at[id].index := list.count;
    list.items[list.count].id := id;
    Inc(list.count);
  end;
  list.items[list.at[id].index].away  := away;
  list.items[list.at[id].index].place := place;
end;

// De cerca a lejos.
procedure sortwanted(var list: TWantedList);

  procedure sort(lo, hi: integer);
  var
    i, j: integer;
    middle: single;
    swap: TWanted;
  begin
    i := lo;
    j := hi;
    middle := list.items[(lo + hi) div 2].away;
    repeat
      while list.items[i].away < middle do Inc(i);
      while list.items[j].away > middle do Dec(j);
      if i <= j then
      begin
        swap := list.items[i];
        list.items[i] := list.items[j];
        list.items[j] := swap;
        Inc(i);
        Dec(j);
      end;
    until i > j;
    if lo < j then sort(lo, j);
    if i < hi then sort(i, hi);
  end;

begin
  if list.count > 1 then
    sort(0, list.count - 1);
end;

{ Pide los modelos que han faltado en la imagen, los cercanos antes. Sustituye a lo que
  aun estaba pendiente: si ya no se ve no hace falta. }
procedure askmissing;
var
  k: integer;
begin
  if missing.count = 0 then
    exit;
  sortwanted(missing);
  loadnext.Clear;
  for k := 0 to missing.count - 1 do
    loadnext.Add(IntToStr(missing.items[k].id));
end;

// Las texturas de un modelo cargado. La lista es siempre la misma: no hay que liberarla.
function texturesof(model: TDFFUnit): TList;
var
  i: integer;
begin
  if unittextures = nil then
    unittextures := TList.Create;
  Result       := unittextures;
  Result.Count := 0;
  if model.txdref <> -1 then
    Result.Add(TTxdUnit(GtaObject.Components[model.txdref]).texture);
  Result.Add(TTxdUnit(GtaObject.Components[vehicletxd]).texture);
  if city.globaltextures <> nil then
    for i := 0 to city.globaltextures.Count - 1 do
      Result.Add(TTxdUnit(city.globaltextures[i]).texture);
end;

// Prepara la lista de dibujo de un modelo, para que la primera vez que se vea no cueste mas.
procedure compilemodel(model: TDFFUnit);
begin
  if (model.model = nil) or (model.model.loaded = False) or (model.IDE <= 611) then
    exit;
  model.model.FixLight  := FixedLight(model.IDE);
  model.model.OnlyClear := False;
  GameLit := drawnlit;
  try
    model.model.Compile(texturesof(model), drawnlook, drawnnight);
  finally
    GameLit := False;
  end;
end;

type
  // Objeto con partes transparentes, que se dibuja al final.
  PDeferred = ^TDeferred;
  TDeferred = record
    ipl, item: integer;
    distance: single;
  end;

var
  placing: boolean = False;    // en drawplace
  probing: boolean = False;    // en drawground
  probeview: TMatrix4d;        // su view
  placeground: TINST;          // su ground
  placewidth, placeheight: integer;
  pickskip: array of gluint;   // objetos que pickobject no ve; los pone pickbehind

const
  PICK_ALPHA = 40;   // lo menos opaco no se puede elegir: casi no se ve
  SOLID_     = 1000; // para setalpha, en glDraw
  INSIDE_CUT = 2;    // lo que recorta el juego en un interior

function skipped(id: gluint): boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to high(pickskip) do
    if pickskip[i] = id then
      exit(True);
end;

function FartherFirst(a, b: pointer): integer;
begin
  Result := Sign(PDeferred(b).distance - PDeferred(a).distance);
end;

var
  alphalimits: array of smallint;   // por ID, mas 1; 0 es que aun no se ha mirado

// Opacidad, de 0 a 255, por debajo de la que no se ve un modelo. Los que el .ide marca
// como transparentes y los vehiculos se ven enteros.
function AlphaLimit(id: integer): integer;
var
  obj: Pobjs;
begin
  if (id >= 0) and (id < length(alphalimits)) and (alphalimits[id] > 0) then
    exit(alphalimits[id] - 1);

  Result := ALPHA_CUT;
  obj    := findIDE(id, False);
  if ((id >= 400) and (id <= 611)) or (obj = nil) or (obj.Flags and (4 or 8) <> 0) then
    Result := 0;

  // buscarlo es lento y esto se pide para cada objeto en cada imagen
  if (obj <> nil) and (id >= 0) then
  begin
    if id >= length(alphalimits) then
      setlength(alphalimits, id + 1000);
    alphalimits[id] := Result + 1;
  end;
end;

procedure markselected(ipl, item: integer);
begin
  if (ipl >= 0) and (ipl <= high(city.IPL)) and (item >= 0) and (item <= high(city.IPL[ipl].InstObjects)) then
    city.IPL[ipl].InstObjects[item].selectstamp := selectstamp;
end;

procedure TGtaEditor.glDraw();
var
  place, region: string;       // donde esta la camara
  hovername: string;
  hovercolor: longword;
  i, l:     integer;
  x, y, z, w, s: single;
  Axis:     Tvector3f;
  Angle:    single;
  //  tobj:     Tobjs;

  fobj:    Pobjs;

  // Copia de las opciones del panel, leidas una vez por imagen: en la LCL cada
  // lectura pregunta a Windows, y por objeto eso costaba mas que dibujar.
  opt_realrendering, opt_nolighting, opt_showcoll, opt_showlod, opt_wire, opt_effects, opt_objanim: boolean;
  opt_lodaggresivity, opt_drawdistance: integer;

  // Objetos con partes transparentes, para la segunda pasada.
  deferred: array of TDeferred;
  deferredcount: integer;

  drawtime: longword;
  gamelight: boolean;    // con la luz del juego (u_gamelight)
  darkcolors: boolean;   // con los colores de noche de los modelos
  inside: boolean;       // con la regla de los interiores (GameInside)
  early: array of array of boolean;   // lo que ha dibujado ya drawfaint
  unseencount: integer;
  near_: boolean;        // cual de nearby

  // Lo que ya tiene puesto OpenGL: repetirlo para cada objeto costaba mas que dibujarlo.
  culling: integer;      // 0, 1 o -1, no se sabe
  alphacut: integer;     // el de AlphaAbove, SOLID_ o -1, no se sabe
  prelit: boolean;       // con PrelitLight

  procedure setculling(on_: boolean);
  begin
    if culling = Ord(on_) then
      exit;
    culling := Ord(on_);
    if on_ then
      glEnable(GL_CULL_FACE)
    else
      glDisable(GL_CULL_FACE);
  end;

  // cut: lo que se recorta, o SOLID_, solo lo opaco
  procedure setalpha(cut: integer);
  begin
    if alphacut = cut then
      exit;
    alphacut := cut;
    if cut = SOLID_ then
      AlphaSolid
    else
      AlphaAbove(cut);
  end;

  // Con la luz de los modelos o, para lo demas, sin ella.
  procedure setprelit(on_: boolean);
  begin
    if prelit = on_ then
      exit;
    prelit := on_;
    if on_ then
      PrelitLight(opt_light + Ord(gamelight))
    else
      PrelitLight(0);
  end;

  // No se dibuja: borrado u oculto; en drawplace, creado; en drawground, de lo que se esta poniendo.
  function absent(inst: TINST): boolean;
  begin
    if placing then
      exit(inst.added and (inst <> placeground));
    Result := inst.deleted or inst.unseen or inst.replaced or (probing and GroundKit.Skips(inst));
  end;

  procedure defer(iplfile, IplItem: integer);
  begin
    if deferredcount = length(deferred) then
      setlength(deferred, deferredcount + 256);
    deferred[deferredcount].ipl      := iplfile;
    deferred[deferredcount].item     := IplItem;
    deferred[deferredcount].distance := geometry.VectorDistance(Camera.Position, city.IPL[iplfile].InstObjects[IplItem].Location);
    Inc(deferredcount);
  end;

  function lookuplods(iplfile, IplItem: integer; cameradistance: single; recursivedepth: integer; lodarray: Tlodarray): integer;
  var
    thislod:      integer;
    drawdistance: single;
  begin

    if recursivedepth <> 0 then
      Result := -1;

    Result := -1;

    if iplfile > high(city.IPL) then
      exit;
    if IplItem > high(city.IPL[iplfile].InstObjects) then
      exit;

    Result := IplItem; // draw the one

    //EXIT;

    if recursivedepth > 10 then
    begin
      logger.Lines.add(format('recursive lod info %d %d', [iplfile, IplItem]));
      Result := -1;
      exit; // so much for a infinite loop!
    end;

	thislod := city.IPL[iplfile].InstObjects[IplItem].lod;
    if thislod = -1 then
      exit; // no lods!

	fobj := FindIDE(city.IPL[iplfile].InstObjects[IplItem].id, False); // we need the ide info for this object
    if fobj <> nil then
    begin

      //    lodarray[recursivedepth].idenum:= fobj.ID;
      //    lodarray[recursivedepth].distance:= fobj.DrawDist;

      drawdistance := fobj.DrawDist * (opt_lodaggresivity + 1);

      if cameradistance > drawdistance then // distance is close enough, and the object HAS lod (meaning it's not a lod or no-lod object)
        Result := lookuplods(iplfile, city.IPL[iplfile].InstObjects[IplItem].lod, cameradistance, recursivedepth + 1, lodarray);
    end;

  end;

  /////////////
  procedure rendercoll(coll: TColObject; selectionmode: boolean);
  var
    hilitemodel: integer;
    alphatrickery: boolean;
	rotang:  vectortypes.Tmatrix4f;
    i, j, k: integer;
    normal:  TVector3f;
    verts:   array[0..3] of TVector3f;
  begin

	with coll do
	begin

			glPushAttrib(GL_ALL_ATTRIB_BITS);

      glColor4f(1, 1, 1, 1);

      gldisable(gl_texture_2d);
      glDisable(gl_cull_face);

      glenable(gl_lighting);

      glBegin(GL_TRIANGLES);

      k := 0; // 0 = model, 1 = shadow

      if selectionmode then
        glcolor4f(0.5, 0.0, 0.0, 1.0)
      else
        glcolor4f(0.5, 0.5, 0.5, 1.0);


	  for i := 0 to length(Face[k]) - 1 do
      begin

		if not selectionmode then
          glcolor3ubv(@materialcolors[matmappers[face[k][i].surf.mat]]);

        normal := GetFaceNormal(
          Vertex[k][face[k][i].c].v,
		  Vertex[k][face[k][i].b].v,
		  Vertex[k][face[k][i].a].v
		  );

		glNormal3f(normal[0], normal[1], normal[2]);

						{
						glColor3f(  Vertex[k][ face[k][i].c  ].v[0],
									Vertex[k][ face[k][i].c  ].v[1],
									Vertex[k][ face[k][i].c  ].v[2]
						);
						}
		glVertex3f(Vertex[k][face[k][i].c].v[0],
		  Vertex[k][face[k][i].c].v[1],
          Vertex[k][face[k][i].c].v[2]);

		glVertex3f(Vertex[k][face[k][i].b].v[0],
		  Vertex[k][face[k][i].b].v[1],
		  Vertex[k][face[k][i].b].v[2]);

		glVertex3f(Vertex[k][face[k][i].a].v[0],
		  Vertex[k][face[k][i].a].v[1],
		  Vertex[k][face[k][i].a].v[2]);

	  end;

      glend;

	  for i := 0 to length(Box) - 1 do
	  begin

        glBegin(gl_quads);

        if not selectionmode then
          glcolor3ubv(@materialcolors[matmappers[box[i].surf.mat]]);

        verts[0] := geometry.AffineVectorMake(box[i].min[0], box[i].min[1], box[i].min[2]);
        verts[1] := geometry.AffineVectorMake(box[i].max[0], box[i].min[1], box[i].min[2]);
        verts[2] := geometry.AffineVectorMake(box[i].max[0], box[i].min[1], box[i].max[2]);
        verts[3] := geometry.AffineVectorMake(box[i].min[0], box[i].min[1], box[i].max[2]);

        normal := GetFaceNormal(verts[0], verts[1], verts[2]);
        glNormal3f(normal[0], normal[1], normal[2]);

        glvertex3fv(@verts[0][0]);
        glvertex3fv(@verts[1][0]);
        glvertex3fv(@verts[2][0]);
        glvertex3fv(@verts[3][0]);

        verts[0] := geometry.AffineVectorMake(box[i].min[0], box[i].min[1], box[i].max[2]);
		verts[1] := geometry.AffineVectorMake(box[i].max[0], box[i].min[1], box[i].max[2]);
        verts[2] := geometry.AffineVectorMake(box[i].max[0], box[i].max[1], box[i].max[2]);
        verts[3] := geometry.AffineVectorMake(box[i].min[0], box[i].max[1], box[i].max[2]);

        normal := GetFaceNormal(verts[0], verts[1], verts[2]);
        glNormal3f(normal[0], normal[1], normal[2]);

        glvertex3fv(@verts[0][0]);
        glvertex3fv(@verts[1][0]);
        glvertex3fv(@verts[2][0]);
        glvertex3fv(@verts[3][0]);

        verts[0] := geometry.AffineVectorMake(box[i].min[0], box[i].min[1], box[i].min[2]);
        verts[1] := geometry.AffineVectorMake(box[i].min[0], box[i].max[1], box[i].min[2]);
        verts[2] := geometry.AffineVectorMake(box[i].max[0], box[i].max[1], box[i].min[2]);
        verts[3] := geometry.AffineVectorMake(box[i].max[0], box[i].min[1], box[i].min[2]);

        normal := GetFaceNormal(verts[0], verts[1], verts[2]);
        glNormal3f(normal[0], normal[1], normal[2]);

        glvertex3fv(@verts[0][0]);
        glvertex3fv(@verts[1][0]);
        glvertex3fv(@verts[2][0]);
        glvertex3fv(@verts[3][0]);

        verts[0] := geometry.AffineVectorMake(box[i].max[0], box[i].min[1], box[i].min[2]);
        verts[1] := geometry.AffineVectorMake(box[i].max[0], box[i].max[1], box[i].min[2]);
        verts[2] := geometry.AffineVectorMake(box[i].max[0], box[i].max[1], box[i].max[2]);
        verts[3] := geometry.AffineVectorMake(box[i].max[0], box[i].min[1], box[i].max[2]);

        normal := GetFaceNormal(verts[0], verts[1], verts[2]);
        glNormal3f(normal[0], normal[1], normal[2]);

        glvertex3fv(@verts[0][0]);
        glvertex3fv(@verts[1][0]);
        glvertex3fv(@verts[2][0]);
        glvertex3fv(@verts[3][0]);

        verts[0] := geometry.AffineVectorMake(box[i].min[0], box[i].min[1], box[i].min[2]);
        verts[1] := geometry.AffineVectorMake(box[i].min[0], box[i].min[1], box[i].max[2]);
        verts[2] := geometry.AffineVectorMake(box[i].min[0], box[i].max[1], box[i].max[2]);
        verts[3] := geometry.AffineVectorMake(box[i].min[0], box[i].max[1], box[i].min[2]);

        normal := GetFaceNormal(verts[0], verts[1], verts[2]);
        glNormal3f(normal[0], normal[1], normal[2]);

        glvertex3fv(@verts[0][0]);
        glvertex3fv(@verts[1][0]);
        glvertex3fv(@verts[2][0]);
        glvertex3fv(@verts[3][0]);

        verts[0] := geometry.AffineVectorMake(box[i].min[0], box[i].max[1], box[i].min[2]);
        verts[1] := geometry.AffineVectorMake(box[i].min[0], box[i].max[1], box[i].max[2]);
        verts[2] := geometry.AffineVectorMake(box[i].max[0], box[i].max[1], box[i].max[2]);
        verts[3] := geometry.AffineVectorMake(box[i].max[0], box[i].max[1], box[i].min[2]);

        normal := GetFaceNormal(verts[0], verts[1], verts[2]);
        glNormal3f(normal[0], normal[1], normal[2]);

        glvertex3fv(@verts[0][0]);
        glvertex3fv(@verts[1][0]);
        glvertex3fv(@verts[2][0]);
        glvertex3fv(@verts[3][0]);

{
                          glvertex3f(box[i].min[0], box[i].min[1], box[i].min[2]);
                          glvertex3f(box[i].max[0], box[i].min[1], box[i].min[2]);
                          glvertex3f(box[i].max[0], box[i].min[1], box[i].max[2]);
                          glvertex3f(box[i].min[0], box[i].min[1], box[i].max[2]);

                          glvertex3f(box[i].min[0], box[i].min[1], box[i].max[2]);
                          glvertex3f(box[i].max[0], box[i].min[1], box[i].max[2]);
                          glvertex3f(box[i].max[0], box[i].max[1], box[i].max[2]);
                          glvertex3f(box[i].min[0], box[i].max[1], box[i].max[2]);

                          glvertex3f( box[i].min[0], box[i].min[1], box[i].min[2]);
                          glvertex3f( box[i].min[0], box[i].max[1], box[i].min[2]);
                          glvertex3f( box[i].max[0], box[i].max[1], box[i].min[2]);
                          glvertex3f( box[i].max[0], box[i].min[1], box[i].min[2]);

                          glvertex3f( box[i].max[0], box[i].min[1], box[i].min[2]);
                          glvertex3f( box[i].max[0], box[i].max[1], box[i].min[2]);
                          glvertex3f( box[i].max[0], box[i].max[1], box[i].max[2]);
                          glvertex3f( box[i].max[0], box[i].min[1], box[i].max[2]);

                          glvertex3f( box[i].min[0], box[i].min[1], box[i].min[2]);
                          glvertex3f( box[i].min[0], box[i].min[1], box[i].max[2]);
                          glvertex3f( box[i].min[0], box[i].max[1], box[i].max[2]);
                          glvertex3f( box[i].min[0], box[i].max[1], box[i].min[2]);

                          glvertex3f( box[i].min[0], box[i].max[1], box[i].min[2]);
                          glvertex3f( box[i].min[0], box[i].max[1], box[i].max[2]);
                          glvertex3f( box[i].max[0], box[i].max[1], box[i].max[2]);
                          glvertex3f( box[i].max[0], box[i].max[1], box[i].min[2]);
}
        glend;

      end;

	  for i := 0 to length(Sphere) - 1 do
      begin

        glPushMatrix;
        glTranslatef(Sphere[i].pos[0], Sphere[i].pos[1], Sphere[i].pos[2]);

        glScalef(Sphere[i].r, Sphere[i].r, Sphere[i].r);

        for j := 0 to 19 do
        begin
          glBegin(GL_TRIANGLES);

          if not selectionmode then
            glcolor3ubv(@materialcolors[matmappers[sphere[i].surf.mat]]);

          normal := GetFaceNormal(vdata[tindices[j][0]], vdata[tindices[j][1]], vdata[tindices[j][2]]);
          glNormal3f(normal[0], normal[1], normal[2]);

          glVertex3fv(@vdata[tindices[j][0]][0]);
          glVertex3fv(@vdata[tindices[j][1]][0]);
          glVertex3fv(@vdata[tindices[j][2]][0]);
		  glEnd();
        end;

        glPopMatrix;

	  end;

      gldisable(gl_lighting);

      glPopAttrib;

    end; // with coll do

  end;
  //////////

  // Dibuja un objeto. Con "Correct Alpha mode" las partes transparentes van en una
  // segunda pasada (order 1), con todo lo demas ya puesto: si no, detras de ellas se
  // veria el cielo y taparian lo que se dibuja despues.
  procedure drawthisobject(iplfile, IplItem: integer; var distance: single; nightcolors: boolean; order: integer);
  var
    hilitemodel: integer;
    rotang:  vectortypes.Tmatrix4f;
    textures: TList;
    unit3d: TDFFUnit;
    look: TMaterialLook;
    marked: integer;
    model: TDffLoader;
    translucent, faint, twopass: boolean;
    limit: integer;
  begin

    if IplItem = -1 then
      exit;

    if is_picking and skipped(MakeLong(iplfile, IplItem)) then
      exit;
    if order = 0 then
      if (iplfile < length(early)) and (IplItem < length(early[iplfile])) and early[iplfile][IplItem] then
        exit;

    if iplfile > high(city.IPL) then
      exit; //showmessage('screwed #1');
    if IplItem > high(city.IPL[iplfile].InstObjects) then
      exit; //showmessage('screwed #2');
    if absent(city.IPL[iplfile].InstObjects[IplItem]) then
      exit;

    // en su lugar se ve el objeto por el que se cambiaria
    if (is_picking = False) and (wnd_objfinder <> nil) and wnd_objfinder.HidesSelection and
      (city.IPL[iplfile].InstObjects[IplItem].selectstamp = selectstamp) then
      exit;

    if (order = 0) and (is_picking = False) and (IdView.Active = False) and (cleanview = False) then
      HitboxSeen(iplfile, IplItem);

    with city.IPL[iplfile].InstObjects[IplItem] do
      if placing or (deleted = False) then
      begin

        if LoadedModelIndex <> -1 then
        begin // if the model is loaded & ready

          unit3d := TDFFUnit(GtaObject.Components[LoadedModelIndex]);
          if (unit3d.IDE = id) and (unit3d.markclear = False) then
            begin

              setculling((bitunit.IsBitSet(unit3d.copyflags, 21) or bitunit.IsBitSet(unit3d.copyflags, 2) or bitunit.IsBitSet(unit3d.copyflags, 3)) = False);

              {
              0000000000000000000000000000100 = ALPHA Transparency 1
              0000000000000000000000000001000 = ALPHA Transparency 2 *
              0000000001000000000000000000000 = Disable Backface Culling
              }

              glPushMatrix;
              glTranslatef(Location[0], Location[1], Location[2]);

              rotang := IdentityHmgMatrix;
              // preprocess quarternion rotations
              X := rx;
              Y := ry;
              Z := rz;
              W := -rw;
              S := Sqrt(1.0 - W * W);

              // divide by zero
              if not (S = 0) then
              begin
                Axis[0] := X / S;
                Axis[1] := Y / S;
                Axis[2] := Z / S;
                Angle   := 2 * geometry.ArcCos(W);

                if not (Angle = 0) then
                begin

                  rotang := CreateGlRotateMatrix(Angle * 180 / Pi, Axis[0], Axis[1], Axis[2]);
                  glMultMatrixf(@rotang[0, 0]);

                  //glRotatef(Angle * 180 / Pi, Axis[0], Axis[1], Axis[2]);

                end;
              end;

              if IdView.Active then
                IdView.SetObject(MakeLong(iplfile, IplItem))
              else if is_picking = True then
                glPushName(MakeLong(iplfile, IplItem));

              model := unit3d.model;
              if (order = 0) and (probing = False) and (model <> nil) and (model.Anim <> nil) then
              begin
                if opt_objanim then
                  Effects.Animate(model, id)
                else
                  Effects.Stop(model);
                if length(model.Anim.Emitters) > 0 then
                  if IdView.Active or is_picking then
                  begin
                    if OnlyEffect(id) then   // y por sus particulas: Effects.DrawPick
                    begin
                      setprelit(False);
                      DrawPickCube;
                      culling  := -1;
                      alphacut := -1;
                    end;
                  end
                  else if opt_effects then
                  begin
                    rotang[3][0] := Location[0];
                    rotang[3][1] := Location[1];
                    rotang[3][2] := Location[2];
                    Effects.Place(iplfile, IplItem, model, rotang);
                  end;
              end;

			  hilitemodel := hl_normal;

			  if (selectstamp = u_edit.selectstamp) or ((selipl = iplfile) and (IplItem = selitem)) then
//			  if (selipl = iplfile) and (IplItem = selitem) then
					hilitemodel := hl_selected;

			  // eligiendo colores, el rojo de la seleccion no dejaria verlos
			  if (hilitemodel = hl_selected) and (wnd_carcolors <> nil) and wnd_carcolors.Visible and (id >= 400) and (id <= 611) then
				hilitemodel := hl_normal;

			  if (hilitemodel = hl_selected) and (wnd_materials <> nil) and wnd_materials.Visible and (wnd_materials.Guest = nil) and ((id < 400) or (id > 611)) then
				hilitemodel := hl_normal;

			  if (opt_nolighting = True) and (hilitemodel <> 1) then
				hilitemodel := hl_novertexl;
              if hilitemodel <> hl_selected then
                drawnlook := hilitemodel;

              if carcolor1 = -1 then
                model.primcolor := city.colors.colors[1]
              else
                model.primcolor := city.colors.colors[carcolor1];

              if carcolor2 = -1 then
                model.seccolor := city.colors.colors[1]
              else
                model.seccolor := city.colors.colors[carcolor2];


			  if opt_showcoll = True then
              begin
				if (order = 0) and (unit3d.collref <> nil) then
				begin
				  setprelit(False);
				  // do it now

									glPushAttrib(GL_ALL_ATTRIB_BITS);

									if opt_wire then
										glPolygonMode(GL_FRONT_AND_BACK, GL_LINE)
									else
										glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);


									if (hilitemodel > 0) then
									begin

										rendercoll(unit3d.collref, True);

									end
									else
									begin

										if (unit3d.colllist = -1) then
										begin

											unit3d.colllist := glGenLists(1);
											glNewList(unit3d.colllist, GL_COMPILE);

											rendercoll(unit3d.collref, False);

											glEndList;

										end
										else
										begin
											glCallList(unit3d.colllist);
										end;
									end;

                  glPopAttrib();

                end;
              end
              else
              begin
                textures := texturesof(unit3d);
                look     := MaterialsLook(city.IPL[iplfile].InstObjects[IplItem]);

                // el material senalado en el cuadro de index, solo en el objeto activo
                marked := -1;
                if (wnd_materials <> nil) and (wnd_materials.Guest = nil) and (selipl = iplfile) and (IplItem = selitem) then
                  marked := wnd_materials.Hover;

                translucent := (look <> nil) and look.Translucent;
                faint       := (look <> nil) and look.Faint;
                limit := AlphaLimit(id);
                if probing then
                  limit := Max(limit, PICK_ALPHA)
                else if faint then
                begin
                  limit := 0;
                  if IdView.Active then
                    IdView.SetCut(False);
                end
                else if IdView.Active then
                begin
                  IdView.SetCut(limit > 0);
                  limit := Max(limit, PICK_ALPHA);
                end;
                if inside and (limit = ALPHA_CUT) and (faint = False) and (model.Faint or (look <> nil) and look.Dim) and (IdView.Active = False) and (is_picking = False) then
                begin
                  setalpha(INSIDE_CUT);
                  twopass := False;
                end
                else
                begin
                // Los modelos sin marca de transparencia van enteros en la primera pasada,
                // recortados: el juego lo hace asi, y por eso sus bordes se mezclan con el cielo.
                twopass := opt_realrendering and (limit < ALPHA_CUT) and (IdView.Active = False) and (is_picking = False) and (probing = False);
                if twopass and (order = 0) then
                  setalpha(SOLID_)
                else
                  setalpha(limit);
                end;

                model.FixLight  := FixedLight(id);
                model.OnlyClear := order = 1;
                setprelit(True);
                if (look <> nil) or (marked >= 0) then
                  DrawLook(model, look, marked, textures, hilitemodel, nightcolors)
                else
                  model.glDraw(textures, False, hilitemodel, nightcolors, id <= 611);
                model.OnlyClear := False;   // tambien lo dibujan otros: grupos, texturas usadas
                if twopass and (order = 0) and (translucent or model.Translucent) then
                  defer(iplfile, IplItem);
              end;

              unit3d.lastdrawn := drawtime;
              unit3d.lastframe := fpsframes;
              unit3d.lastrendercoords := Location;

              if (is_picking = True) and (IdView.Active = False) then
                glPopName;

              glpopmatrix;
            end
            else
              LoadedModelIndex := -1; // no longer valid, got streamed out?
        end
        else
        begin

          LoadedModelIndex := rendermodel(id); // finds model (if loaded)
          if probing then
            exit;

          setprelit(False);
          if IdView.Active then
            IdView.SetObject(0);
          gldisable(gl_texture_2d);
          glpointsize(10);
          glcolor4f(0.5, 0, 0, 1);
          glbegin(gl_points);
          glvertex3fv(@location);
          glend;

          if ((distance < 0.0) or (distance < opt_drawdistance) and (LoadedModelIndex = -1)) then
          begin
            if is_picking = False then
              want(missing, id, geometry.VectorDistance(Camera.Position, Location), Location);
		  end;

        end;

      end;

  end;

  // En los interiores, lo muy tenue antes que lo demas y sobre el cielo: ver u_gamelight.
  procedure drawfaint;
  const
    FAR_FIRST = 300;   // lo que se ve desde mas lejos lo dibuja el juego antes que nada
  var
    i, map: integer;
    inmap: boolean;   // si hay algo tenue en el mapa que se edita
    found: array of gluint;
    sizes: array of single;

    function ready(ipl, item: integer): boolean;
    var
      seen: TDFFUnit;
    begin
      Result := False;
      with city.IPL[ipl].InstObjects[item] do
      begin
        if (LoadedModelIndex < 0) or absent(city.IPL[ipl].InstObjects[item]) or lodobject or
          (abs(Camera.Position[0] - Location[0]) > opt_drawdistance) or (abs(Camera.Position[1] - Location[1]) > opt_drawdistance) then
          exit;
        if LoadedModelIndex >= GtaObject.ComponentCount then
          exit;
        seen   := TDFFUnit(GtaObject.Components[LoadedModelIndex]);
        Result := (seen.IDE = id) and (seen.model <> nil) and seen.model.loaded and
          (geometry.VectorDistance(Camera.Position, Location) <= opt_drawdistance);
      end;
    end;

    // ya con ready
    function faint(ipl, item: integer): boolean;
    var
      look: TMaterialLook;
    begin
      with city.IPL[ipl].InstObjects[item] do
      begin
        Result := TDFFUnit(GtaObject.Components[LoadedModelIndex]).model.Faint;
        if Result = False then
        begin
          look   := MaterialsLook(city.IPL[ipl].InstObjects[item]);
          Result := (look <> nil) and look.Dim;
        end;
        Result := Result and (AlphaLimit(id) = ALPHA_CUT);
      end;
    end;

    procedure paint(ipl, item: integer);
    var
      away: single;
    begin
      if length(early[ipl]) = 0 then
        setlength(early[ipl], length(city.IPL[ipl].InstObjects));
      if early[ipl][item] then
        exit;
      away := geometry.VectorDistance(Camera.Position, city.IPL[ipl].InstObjects[item].Location);
      drawthisobject(ipl, item, away, darkcolors, 0);
      early[ipl][item] := True;
    end;

    procedure add(L, item: integer);
    var
      k: integer;
      size: single;
    begin
      if ready(L, item) and faint(L, item) then
      begin
        inmap := inmap or (L = map);
        // de menor a mayor: el edificio donde esta una lampara no puede quedar tras su haz
        size := TDFFUnit(GtaObject.Components[city.IPL[L].InstObjects[item].LoadedModelIndex]).model.Clump[0].RadiusSphere;
        k    := length(found);
        setlength(found, k + 1);
        setlength(sizes, k + 1);
        while (k > 0) and (sizes[k - 1] > size) do
        begin
          found[k] := found[k - 1];
          sizes[k] := sizes[k - 1];
          Dec(k);
        end;
        found[k] := MakeLong(L, item);
        sizes[k] := size;
      end;
    end;

  begin
    found := nil;
    sizes := nil;
    inmap := False;
    map   := high(city.IPL);   // el ultimo es el mapa que se edita
    for i := 0 to nearby[near_].count - 1 do
      with nearby[near_].items[i] do
        add(ipl, item);
    for i := 0 to high(city.IPL[map].InstObjects) do
      add(map, i);
    if found = nil then
      exit;
    if backgroundtxd <> -1 then
    begin
      glPushAttrib(GL_COLOR_BUFFER_BIT);
      glClearColor(GameSky[0], GameSky[1], GameSky[2], 0);
      glClear(GL_COLOR_BUFFER_BIT);
      glPopAttrib;
    end;

    setlength(early, map + 1);
    if inmap then
    begin
      // el juego dibuja antes lo que se ve desde muy lejos y los objetos sin texturas
      // cambiadas, del ultimo creado al primero: eso si se ve detras de lo tenue
      for i := 0 to high(city.IPL[map].InstObjects) do
        if ready(map, i) and (mainidelist[city.IPL[map].InstObjects[i].id] <> nil) and
          (mainidelist[city.IPL[map].InstObjects[i].id].DrawDist > FAR_FIRST) then
          paint(map, i);
      for i := high(city.IPL[map].InstObjects) downto 0 do
        if ready(map, i) and (length(city.IPL[map].InstObjects[i].newmaterials) = 0) and
          (AlphaLimit(city.IPL[map].InstObjects[i].id) = ALPHA_CUT) then   // los demas van al final
          paint(map, i);
    end;
    for i := 0 to high(found) do
      paint(loword(found[i]), hiword(found[i]));
    if backgroundtxd = -1 then
      exit;
    setprelit(False);
    // donde no han caido, otra vez el fondo del editor
    glPushAttrib(GL_ALL_ATTRIB_BITS);
    AlphaAbove(0);
    glDisable(GL_ALPHA_TEST);
    glEnable(GL_DEPTH_TEST);
    glDepthFunc(GL_LEQUAL);
    glDepthRange(1, 1);
    glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
    renderbackground;
    glPopAttrib;
  end;

  // Dibuja un objeto del mapa, o el LOD que lo sustituye de lejos, si puede verse.
  procedure visit(L, i: integer; inst: TINST);
  var
    unit3d: TDFFUnit;
    distance: single;
    realvis: integer;
    lodinfo: Tlodarray;
  begin
    with inst do
    begin
      visibility := False;
      if placing then
      begin
        if absent(inst) then
          exit;
      end
      else if (unseen or replaced) and (deleted = False) then
      begin
        if unseen and (lodobject = False) then
          Inc(unseencount);
        exit;
      end;

      // casi todos caen aqui: se descartan sin calcular la distancia exacta
      if (abs(Camera.Position[0] - Location[0]) > opt_drawdistance) or (abs(Camera.Position[1] - Location[1]) > opt_drawdistance) then
        exit;
      distance := geometry.VectorDistance(Camera.Position, Location);
      if distance > opt_drawdistance then
        exit; // too far
      if probing and absent(inst) then
        exit;

      unit3d := nil;
      if LoadedModelIndex <> -1 then
      begin
        unit3d := TDFFUnit(GtaObject.Components[LoadedModelIndex]);
        if unit3d.model = nil then
        begin
          LoadedModelIndex := -1;
          unit3d := nil;
        end
        else if unit3d.model.loaded = False then
          exit; // broken dff
      end;

      if added then
        measurebounds(L, i);

      if id = SKIN_ID then
        visibility := Frustum.IsSphereWithin(Location, SKIN_RADIUS)   // no tiene colision que lo diga
      else if city.idemapping[id] <> nil then
        with TIDEinforecord(city.idemapping[id]).collbounds do
          visibility := Frustum.IsSphereWithin(Location, radius + geometry.VectorLength(center))
      else if unit3d <> nil then
        visibility := Frustum.IsSphereWithin(Location, unit3d.model.Clump[0].RadiusSphere * 2)
      else
        visibility := Frustum.IsPointWithin(Location);
      if visibility = False then
        exit;

      if opt_showlod then
      begin
        distance := -1;
        drawthisobject(L, i, distance, darkcolors, 0);
      end
      else if haslod = False then
      begin
        realvis := lookuplods(L, i, distance, 0, lodinfo);
        drawthisobject(L, realvis, distance, darkcolors, 0);
      end;
    end;
  end;

  // La segunda pasada: de lejos a cerca, para que cada cosa se mezcle con lo de detras.
  procedure drawdeferred;
  var
    order: TFPList;
    k: integer;
    away: single;
  begin
    order := TFPList.Create;
    try
      for k := 0 to deferredcount - 1 do
        order.Add(@deferred[k]);
      order.Sort(FartherFirst);
      for k := 0 to order.Count - 1 do
        with PDeferred(order[k])^ do
        begin
          away := distance;
          drawthisobject(ipl, item, away, darkcolors, 1);
        end;
    finally
      order.Free;
    end;
  end;

begin

  if city = nil then
    exit;

  if city.loaded = False then
    exit;

  if pnl_addide.Visible = True then
    exit;

  // tras el panel de inicio, el mismo fondo liso tambien si el juego ya esta cargado
  if starting and (is_picking = False) and (placing = False) then
  begin
    glPushAttrib(GL_COLOR_BUFFER_BIT);
    glClearColor(GetRValue(OVERLAY_BACK) / 255, GetGValue(OVERLAY_BACK) / 255, GetBValue(OVERLAY_BACK) / 255, 1);
    glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);
    glPopAttrib;
    exit;
  end;

  opt_realrendering  := cb_realrendering.Checked;
  opt_nolighting     := cb_mode_nolighting.Checked;
  opt_showcoll       := cb_showcoll.Checked;
  opt_showlod        := cb_showlod.Checked;
  opt_wire           := cb_wire.Checked;
  opt_effects        := cb_effects.Checked;
  opt_objanim        := cb_objanim.Checked;
  if probing then
  begin
    opt_showcoll := False;
    opt_effects  := False;
    opt_objanim  := False;
  end
  else
  begin
    if (is_picking = False) and (opt_effects or opt_objanim) then
      Effects.BeginFrame(working_gta_dir);
    if opt_effects = False then
      Effects.Clear;
  end;
  opt_lodaggresivity := lodaggresivity.Position;
  opt_drawdistance   := drawdistance.Position;
  opt_light          := Trackbar_322.position / 255;
  deferredcount      := 0;
  CompleteSelection(lb_selection.Items);   // al deshacer puede volver a haber un prefab a medias
  selection_now.Assign(lb_selection.Items);
  if placing then
    selection_now.Clear;
  // cada objeto elegido lleva la marca de esta imagen
  Inc(selectstamp);
  for i := 0 to selection_now.Count - 1 do
  begin
    l := pos(' ', selection_now[i]);
    markselected(StrToIntDef(copy(selection_now[i], 1, l - 1), -1), StrToIntDef(copy(selection_now[i], l + 1, 20), -1));
  end;
  drawtime := GetTickCount;
  culling  := -1;
  alphacut := -1;
  prelit   := False;
  near_    := placing;
  findnearby(near_, opt_drawdistance);
  missing.count := 0;
  Inc(missing.stamp);
  if (is_picking = False) and (placing = False) and (probing = False) and (wnd_objfinder <> nil) then
    wnd_objfinder.UpdatePreview;

  glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);  // Clear The Screen And The Depth Buffer
  glLoadIdentity;                                       // Reset The View

  if probing = False then
    renderbackground();

  if cb_ambient.Checked = True then
  begin
    glEnable(GL_LIGHTING);
    glEnable(GL_LIGHT0);

    // Enable Lighting

    light_ambient[0] := Trackbar_322.position * 1 / 255;
    light_ambient[1] := Trackbar_322.position * 1 / 255;
    light_ambient[2] := Trackbar_322.position * 1 / 255;
{
  MatDiffuse[0]:= Trackbar_322.position * 1 / 255;
  MatDiffuse[1]:= Trackbar_322.position * 1 / 255;
  MatDiffuse[2]:= Trackbar_322.position * 1 / 255;
}
    glLightfv(GL_LIGHT0, GL_AMBIENT, @light_ambient);
    // solo ambiental: con luz difusa el brillo cambiaba al inclinar la camara
    glLightfv(GL_LIGHT0, GL_DIFFUSE, @light_none);
    glLightfv(GL_LIGHT0, GL_SPECULAR, @light_none);
    // para los modelos sin luz propia; la enciende RenderWareDFF
    for i := 0 to 2 do
      light_ambient[i] := light_ambient[i] * 0.55;
    glLightfv(GL_LIGHT1, GL_AMBIENT, @light_ambient);
    glLightfv(GL_LIGHT1, GL_DIFFUSE, @light_none);
    glLightfv(GL_LIGHT1, GL_SPECULAR, @light_none);
    glLightfv(GL_LIGHT0, GL_POSITION, @light_position);

    glMaterialfv(GL_FRONT_AND_BACK, GL_DIFFUSE, @MatDiffuse);
    glMaterialfv(GL_FRONT_AND_BACK, GL_SPECULAR, @MatSpecular);
    glMaterialfv(GL_FRONT_AND_BACK, GL_SHININESS, @MatShine);

    glenable(GL_COLOR_MATERIAL);
    glColorMaterial(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE);
    glLightModeli(GL_LIGHT_MODEL_TWO_SIDE, 0);  //sets lighting to one-sided
    //  glColorMaterial(GL_FRONT,GL_DIFFUSE);
  end
  else
  begin
    gldisable(GL_LIGHTING);
    gldisable(GL_LIGHT0);
  end;

  glmatrixmode(GL_MODELVIEW);

  if probing = False then
    fpsframes := fpsframes + 1;


  // Give OpenGL our camera position, then camera view, then camera up vector
  gluLookAt(Camera.Position[0], Camera.Position[1], Camera.Position[2],
    Camera.View[0], Camera.View[1], Camera.View[2],
    Camera.UpVector[0], Camera.UpVector[1], Camera.UpVector[2]);
  if probing then
    glLoadMatrixd(@probeview);

  gamelight  := (probing = False) and PrepareGameLight(working_gta_dir);
  inside     := gamelight and GameInside(Camera.Position[2]) and (is_picking = False) and (IdView.Active = False);
  early      := nil;
  darkcolors := nightmode;
  if gamelight then
  begin
    BeginGameLight(Camera.Position[2]);
    darkcolors := GameNight;
  end;

  CenX := Camera.Position[0];
  CenY := Camera.Position[1];
  CenZ := Camera.Position[2];

  glColor3f(1, 1, 1);
{
  // SEVER
  //  glColor4f(1, 0, 0, 1);
  glbegin(gl_quads);
  glTexCoord2f(0.25, 0);
  glVertex3f(NW[0], NW[1], SE[2]);
  glTexCoord2f(0, 0);
  glVertex3f(SE[0], NW[1], SE[2]);
  glTexCoord2f(0, 1);
  glVertex3f(SE[0], SE[1], SE[2]);
  glTexCoord2f(0.25, 1);
  glVertex3f(NW[0], SE[1], SE[2]);
  glend;

  // JUG
  //  glColor4f(0, 1, 0, 1);
  glbegin(gl_quads);
  glTexCoord2f(0.5, 0);
  glVertex3f(NW[0], NW[1], NW[2]);
  glTexCoord2f(0.75, 0);
  glVertex3f(SE[0], NW[1], NW[2]);
  glTexCoord2f(0.75, 1);
  glVertex3f(SE[0], SE[1], NW[2]);
  glTexCoord2f(0.5, 1);
  glVertex3f(NW[0], SE[1], NW[2]);
  glend;

  // VZHOD
  //  glColor4f(0, 0, 1, 1);
  glbegin(gl_quads);
  glTexCoord2f(0.5, 1);
  glVertex3f(NW[0], SE[1], NW[2]);
  glTexCoord2f(0.25, 1);
  glVertex3f(NW[0], SE[1], SE[2]);
  glTexCoord2f(0.25, 0);
  glVertex3f(NW[0], NW[1], SE[2]);
  glTexCoord2f(0.5, 0);
  glVertex3f(NW[0], NW[1], NW[2]);
  glend;

  // ZAHOD
  //  glColor4f(0, 0, 0, 1);
  glbegin(gl_quads);
  glTexCoord2f(0.75, 1);
  glVertex3f(SE[0], SE[1], NW[2]);
  glTexCoord2f(1, 1);
  glVertex3f(SE[0], SE[1], SE[2]);
  glTexCoord2f(1, 0);
  glVertex3f(SE[0], NW[1], SE[2]);
  glTexCoord2f(0.75, 0);
  glVertex3f(SE[0], NW[1], NW[2]);
  glend;
}

  glenable(GL_CULL_FACE);
  Frustum.Calculate;

  if IdView.Active then
  begin
    IdView.BeginScene;
    if IdView.Single_ then
    begin
      IdView.Narrow(True);   // solo se dibuja lo que puede estar en ese pixel
      Frustum.Calculate;
      IdView.Narrow(False);
    end;
  end
  else if is_picking = True then
  begin
    startpicking;
    // la vista de elegir es de 1 pixel: asi solo se examina lo que hay debajo
    glMatrixMode(GL_MODELVIEW);
    Frustum.Calculate;
  end;




if probing then
  glPushAttrib(GL_ALL_ATTRIB_BITS)   // lo quita el final
else if is_picking = false then begin
  // draw water

	glPushAttrib(GL_ALL_ATTRIB_BITS);
	gldisable(gl_texture_2d);

	if particletxd <> -1 then
	begin
		glBindTexture(GL_TEXTURE_2D, (GtaObject.Components[particletxd] as TTxdUnit).texture.findglid('waterclear256'));
		glenable(gl_texture_2d);

		if CheckBox2.checked = true then
			gldisable(gl_texture_2d);

		glenable(GL_TEXTURE_GEN_S);
		glenable(GL_TEXTURE_GEN_T);
		glTexGend(GL_S, GL_TEXTURE_GEN_MODE, GL_OBJECT_LINEAR);
		glTexGend(GL_T, GL_TEXTURE_GEN_MODE, GL_OBJECT_LINEAR);

		glMatrixMode(GL_TEXTURE);
		glPushMatrix();
		glScalef(0.05, 0.05, 0.05);

		if btn_animatewater.Checked = True then
		begin
			glTranslatef(application.tag * (1 / Trackbar_321.position), application.tag * (1 / Trackbar_321.position), 0.0);
		end;

		glMatrixMode(GL_MODELVIEW);

    glEnable(gl_blend);
		glcolor4ub(waterr.position, waterg.position, waterb.position, watera.position);

	end
	else
	begin

		glEnable(GL_BLEND);
		glPolygonMode(GL_FRONT, GL_FILL);
		glPolygonMode(GL_BACK, GL_FILL);
		glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
		glcolor4f(0, 0, 1, 0.5);

	end;

	gldisable(gl_cull_face); // problem with triangular waters.

	if cb_cullzones.Checked = True then
	begin

		for L := 0 to high(city.IPL) do
		begin
			for i := 0 to high(city.IPL[L].CullZones) do
			begin

				if (city.IPL[L].CullZones[i].flags and 8 <> 8) and (city.IPL[L].CullZones[i].flags <> -1) then
					continue;

				glPushMatrix();

				glTranslatef(city.IPL[L].CullZones[i].startorigin[0], city.IPL[L].CullZones[i].startorigin[1], city.IPL[L].CullZones[i].startorigin[2]);

				glRotatef(Math.degtorad(city.IPL[L].CullZones[i].rotation), 0, 0, 1);

				glBegin(gl_quads);

				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);

				glcolor3f(1, 0, 0);
				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glcolor4ub(waterr.position, waterg.position, waterb.position, watera.position);

				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], 0);

				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);

				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], -city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], 0);

				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], 0);
				glvertex3f(-city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], +city.IPL[L].CullZones[i].dimensions[2]);
				glvertex3f(+city.IPL[L].CullZones[i].dimensions[0], +city.IPL[L].CullZones[i].dimensions[1], 0);
				glend;

				glPopMatrix();

			end;
		end;

	end;

{
glbegin(GL_POINTS);
glDisable(gl_cull_face);
glcolor4f(0, 1, 0, 1);
gldisable(gl_blend);
glPointSize(10);
	for L:= 0 to Memo4.lines.count-1 do begin

		textparser.setworkspace(Memo4.lines[L]);

		if textparser.foo.Count > 2 then begin
			glvertex3f(textparser.fltindex(0), textparser.fltindex(1), textparser.fltindex(2));
		end;

	end;
	glend;
}

	for i := 0 to high(city.Water) do
	begin
		glbegin(gl_quads);
		glVertex3fv(@city.Water[i].vertices[3].pos[0]);
		glVertex3fv(@city.Water[i].vertices[2].pos[0]);
		glVertex3fv(@city.Water[i].vertices[0].pos[0]);
		glVertex3fv(@city.Water[i].vertices[1].pos[0]);

		glend;
	end;

	// north fakewater
	glbegin(gl_quads);
	glVertex3f(-map_water_edge, map_water_edge, 0.0);
	glVertex3f(map_water_edge, map_water_edge, 0.0);
	glVertex3f(water_extreme_end, water_extreme_end, 0.0);
	glVertex3f(-water_extreme_end, water_extreme_end, 0.0);
	glend;

	// south fakewater
	glbegin(gl_quads);
	glVertex3f(map_water_edge, -map_water_edge, 0.0);
	glVertex3f(-map_water_edge, -map_water_edge, 0.0);
	glVertex3f(-water_extreme_end, -water_extreme_end, 0.0);
	glVertex3f(water_extreme_end, -water_extreme_end, 0.0);
	glend;

	// west
	glbegin(gl_quads);
	glVertex3f(-water_extreme_end, -water_extreme_end, 0.0);
	glVertex3f(-map_water_edge, -map_water_edge, 0.0);
	glVertex3f(-map_water_edge, map_water_edge, 0.0);
	glVertex3f(-water_extreme_end, water_extreme_end, 0.0);
	glend;

	// east
	glbegin(gl_quads);
	glVertex3f(water_extreme_end, water_extreme_end, 0.0);
	glVertex3f(map_water_edge, map_water_edge, 0.0);
	glVertex3f(map_water_edge, -map_water_edge, 0.0);
	glVertex3f(water_extreme_end, -water_extreme_end, 0.0);
	glend;

	glMatrixMode(GL_TEXTURE);
	glpopMatrix();

	glMatrixMode(GL_MODELVIEW);


		gldisable(GL_TEXTURE_GEN_S);
		gldisable(GL_TEXTURE_GEN_T);
		glTexGend(GL_S, GL_TEXTURE_GEN_MODE, GL_OBJECT_LINEAR);
		glTexGend(GL_T, GL_TEXTURE_GEN_MODE, GL_OBJECT_LINEAR);

end; // not picking: water.








	//  glPolygonMode(GL_FRONT, GL_LINE);

	if inside then
		drawfaint;
	unseencount := nearby[near_].hidden;

  for i := 0 to nearby[near_].count - 1 do
    with nearby[near_].items[i] do
      visit(ipl, item, inst);
  L := high(city.IPL);
  for i := 0 to high(city.IPL[L].InstObjects) do
    visit(L, i, city.IPL[L].InstObjects[i]);

  if (placing or probing) = False then
    hiddencount := unseencount;
  drawdeferred;
  setprelit(False);
  AlphaAbove(0);
  if (is_picking = False) and (IdView.Active = False) and (probing = False) then
  begin
    askmissing;
    if placing = False then
    begin
      drawnlit   := gamelight;
      drawnnight := darkcolors;
    end;
  end;

  DebugShowCollision_POLY();

  glenable(GL_CULL_FACE);
  glPopAttrib;

  if gamelight then
    if is_picking or IdView.Active then
      GameLit := False
    else
    begin
      if placing then
        EndGameLight(placewidth, placeheight)
      else
      begin
        if wnd_objfinder <> nil then
          wnd_objfinder.DrawPreview;
        EndGameLight(GlPanel.Width, GlPanel.Height);
      end;
    end;

  if is_picking then
    Effects.DrawPick(skipped);
  if IdView.Active then
    IdView.EndScene
  else if is_picking = True then
    endpicking
  else if placing or probing then
  begin
    if opt_effects then
      Effects.Draw;
  end
  else
  begin
    RawPlacer.Draw;   // antes que nada que tape el suelo
    if cleanview = False then
      AxisPicker.Draw;
    Painter.Draw;
    PathMaker.Draw;
    if cleanview = False then
    begin
      DrawGroupTints;
      DrawHitboxes(hoveripl, hoveritem, GlPanel.Width, GlPanel.Height);
    end;
    if (gamelight = False) and (wnd_objfinder <> nil) then
      wnd_objfinder.DrawPreview;
    if opt_effects then
      Effects.Draw;
    if cleanview = False then
      DrawTags(GlPanel.Width, GlPanel.Height);
    if (cleanview = False) and (Painter.Active = False) and (PathMaker.TakesClicks = False) then
      Pivot.Draw;
    if axisready then
    begin
      drawruler;
      if Gizmo.Dragging then
        Snapper.Draw;
      Gizmo.Draw;
      if Gizmo.Dragging then
      begin
        Gizmo.CaptionAt(i, l);
        DrawLabel(i, l, GlPanel.Width, GlPanel.Height, Gizmo.Caption(axispos, axisrot[0], axisrot[1], axisrot[2]));
      end;
    end;
    if inmenu or starting or cleanview then
    begin
      HideHints;
      HideGroupChain;
    end
    else
    begin
      drawaxishelp;
      DrawGroupChain(GlPanel.Width, GlPanel.Height);
    end;
    PlaceAt(working_gta_dir, Camera.Position[0], Camera.Position[1], Camera.Position[2], place, region);
    DrawCorner(GlPanel.Width, GlPanel.Height, fpstext, Session.Countdown, place, region);
    dimmer.Go(Ord(inmenu));
    if dimmer.Value > 0 then
    begin
      DrawDim(GlPanel.Width, GlPanel.Height, dimmer.Value);
      DrawMenuLogo(GlPanel.Width, GlPanel.Height, wnd_main.RightEdge, wnd_main.BottomEdge, dimmer.Value);
    end;
    DrawToast(GlPanel.Width, GlPanel.Height, inmenu);
    hovername := GroupNames(grouphover, hovercolor);
    if (PlacedName(prefabhover) <> '') and (hovername <> '') then
      hovername := PlacedName(prefabhover) + '  '#$C2#$B7'  ' + hovername
    else if PlacedName(prefabhover) <> '' then
    begin
      hovername  := PlacedName(prefabhover) + ' (prefab)';
      hovercolor := $F2F2F2;
    end;
    if cleanview = False then
      DrawNote(GlPanel.Width, GlPanel.Height, notehover, propshover, hovername, hovercolor);
  end;

end;

procedure TGtaEditor.drawplace(const cam: TCamera; w, h: integer; ground: TINST);
var
  mine: TCamera;
  ipl, item, count: integer;
begin
  mine  := Camera;
  ipl   := selipl;
  item  := selitem;
  count := length(city.IPL[high(city.IPL)].InstObjects);
  if ground <> nil then
  begin
    // en el mapa solo mientras se dibuja
    setlength(city.IPL[high(city.IPL)].InstObjects, count + 1);
    city.IPL[high(city.IPL)].InstObjects[count] := ground;
  end;
  Camera      := cam;
  selipl      := -1;
  selitem     := -1;
  placing     := True;
  placeground := ground;
  placewidth  := w;
  placeheight := h;
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glMatrixMode(GL_PROJECTION);
  glPushMatrix;
  glLoadIdentity;
  gluPerspective(60, w / h, 0.2, 10000);
  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  try
    glViewport(0, 0, w, h);
    glDraw;
  finally
    glMatrixMode(GL_PROJECTION);
    glPopMatrix;
    glMatrixMode(GL_MODELVIEW);
    glPopMatrix;
    glPopAttrib;
    placing := False;
    Camera  := mine;
    selipl  := ipl;
    selitem := item;
    setlength(city.IPL[high(city.IPL)].InstObjects, count);
  end;
end;

procedure TGtaEditor.drawground(const view: TMatrix4d);
begin
  probeview := view;
  probing   := True;
  try
    glDraw;
  finally
    probing := False;
  end;
end;

procedure TGtaEditor.addpainted(look: TINST; group: integer; x, y, z, rx, ry, rz: single);
var
  inst: TINST;
  L: integer;
begin
  inst := TINST.Create;
  inst.id      := look.id;
  CopyLook(look, inst);
  inst.groupids := WithAround(group);
  inst.Name    := 'added object!';
  inst.LoadedModelIndex := -1;
  inst.lod     := -1;
  inst.rootlod := True;
  inst.added   := True;
  inst.Location[0] := Round(x * 1E3) / 1E3;
  inst.Location[1] := Round(y * 1E3) / 1E3;
  inst.Location[2] := Round(z * 1E3) / 1E3;
  inst.SetGTARotation(rx, ry, rz);
  L := high(city.IPL);
  setlength(city.IPL[L].InstObjects, length(city.IPL[L].InstObjects) + 1);
  city.IPL[L].InstObjects[high(city.IPL[L].InstObjects)] := inst;
  redostates.Clear;
  redosteps.Clear;
  // sin makeundo, que antes busca si ya estaba: con cientos seguidos se notaria
  undostack.Items.Add(format('0,%d,%d,%d,added object', [undogroup, L, high(city.IPL[L].InstObjects)]));
  mapedited;
end;

// Carga el juego: sus modelos, texturas y objetos originales.
procedure TGtaEditor.loadworld;
var
  i, j:     integer;
  iide, ii: longword;
  //  model:    TDffLoader;
  tmpname:  string;
  //  txd:      Ttxdloader;
  DefaultDatDataList: TStrings;
  GtaDatDataList: TStrings;
  done, log: TStringList;
  binary: TMemoryStream;
  drawn: longword;
  //  tmpstr:   string;
  newtex:   Ttxdunit;
  canopen:  boolean;
  HFileRes: HFILE;

  Reg:    TRegistry;
  TmpStr: string;

  // La ventana se atiende de vez en cuando: hacerlo por cada archivo tardaba mas que leerlos.
  procedure breathe;
  begin
    if GetTickCount - drawn < 40 then
      exit;
    application.ProcessMessages;
    drawn := GetTickCount;
  end;

  procedure buildidetable(idefile, ideitem: integer);
  var
    fobj: Pobjs;
  begin

    if idefile > high(city.IDE) then
      exit;
    if ideitem > high(city.IDE[idefile].objects) then
      exit;

    if fobj <> nil then
    begin

      if city.IDE[idefile].Objects[ideitem].ID > high(city.idemapping) then
        setlength(city.idemapping, city.IDE[idefile].Objects[ideitem].ID + 200); // alloc MORE

      city.idemapping[city.IDE[idefile].Objects[ideitem].ID] := TIDEinforecord.Create;
      (city.idemapping[city.IDE[idefile].Objects[ideitem].ID] as TIDEinforecord).idefile := idefile;
      (city.idemapping[city.IDE[idefile].Objects[ideitem].ID] as TIDEinforecord).ideitem := ideitem;
      (city.idemapping[city.IDE[idefile].Objects[ideitem].ID] as TIDEinforecord).ideidx := city.IDE[idefile].Objects[ideitem].ID;

      (city.idemapping[city.IDE[idefile].Objects[ideitem].ID] as TIDEinforecord).collmodelindex := -1;
      (city.idemapping[city.IDE[idefile].Objects[ideitem].ID] as TIDEinforecord).collectionfileindex := -1;


			city.idetable.Add(lowercase(city.IDE[idefile].Objects[ideItem].ModelName), city.idemapping[city.IDE[idefile].Objects[ideitem].ID]);
{
			if city.IDE[idefile].Objects[ideitem] = nil then
				logger.Lines.Add(city.IDE[idefile].Objects[ideItem].ModelName + ' DUNNO IDE')
			else
				logger.Lines.Add(city.IDE[idefile].Objects[ideItem].ModelName + ' ' + inttostr(city.IDE[idefile].Objects[ideitem].ID));
}
    end;

  end;

begin
  if wnd_start <> nil then
  begin
    wantcolls := wnd_start.Colls;
    wnd_start.HidePanel;
  end;
  wnd_main.HidePanel;
  loadcard.ShowOver(GlPanel);

  if fileexists(working_gta_dir + '\data\gta.dat') = False then
  begin

    Reg := TRegistry.Create;
    Reg.RootKey := HKEY_CURRENT_USER;
    Reg.OpenKey('SOFTWARE\Rockstar Games\GTA San Andreas\Installation', False);
    if Reg.ValueExists('ExePath') then
      TmpStr := Reg.ReadString('ExePath')
    else
    begin
      Reg.RootKey := HKEY_LOCAL_MACHINE;
      Reg.OpenKey('SOFTWARE\Rockstar Games\GTA San Andreas\Installation', False);
      if Reg.ValueExists('ExePath') then
        TmpStr := Reg.ReadString('ExePath');
    end;
    Reg.CloseKey;
    
    if FileExists(TmpStr) = True then
    begin
      working_gta_dir := extractfiledir(TmpStr);
    end;

    if fileexists(working_gta_dir + '\data\gta.dat') = False then
    begin
      loadcard.Hide;
      gamemissing := True;
      ShowMessage('You have to manually copy the program files to the directory where you installed your gta-sa.');
      exit;
    end;
  end;

  HFileRes := CreateFile(PChar(working_gta_dir + '\models\gta3.img'), GENERIC_READ, 0, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  canopen  := (HFileRes = INVALID_HANDLE_VALUE);
  if not canopen then
  begin
    CloseHandle(HFileRes);
  end
  else
  begin
    loadcard.Hide;
    ShowMessage('You cannot use the editor while game is running - close gta-sa, and try again.');
    exit;
  end;

  DefaultDatDataList := TStringList.Create;
  DefaultDatDataList.loadfromfile(working_gta_dir + '\data\default.dat');

  GtaDatDataList := TStringList.Create;
  GtaDatDataList.loadfromfile(working_gta_dir + '\data\gta.dat');

  drawn := GetTickCount;
  City  := TGTAMAP.Create;
  city.loaded := False;

  city.idetable := TurboHashedStringList.Create;

  city.loadimg(
    working_gta_dir + '\models\gta3.img',
    working_gta_dir + '\models\gta_int.img',
    working_gta_dir + '\samp\samp.img',
		working_gta_dir + '\samp\SAMPCOL.img',
		working_gta_dir + '\samp\custom.img',
		working_gta_dir + '\models\cutscene.img'
  );

  city.loadwater(working_gta_dir + '\data\water.dat');
  city.loadcolors(working_gta_dir + '\data\carcols.dat');

{
  w:= City.imglist[0].IndexOf(lowercase('farmstuff.txd'));
  txd:= Ttxdloader.Create;
  IMGExportFile(w, PChar(GetTempDir + '\' + 'farmstuff.txd'));
  txd.loadfromfile(PChar(GetTempDir + '\' + 'farmstuff.txd'));

  w:= City.imglist[0].IndexOf(lowercase('tikitorch01_lvs.dff'));

  IMGExportFile(w, PChar(GetTempDir + '\' + 'tikitorch01_lvs.dff'));
}
{
  model:= TDffLoader.create;
  tmpstr:= PChar(GetTempDir + '\' + 'nomodelfile.dff');
  model.LoadFromFile('C:\Documents and Settings\Jernej\Desktop\nomodelfile.dff');
  if model.loaded = false then logger.lines.add('MOO!');
}

{
  exit;
}
  
	if fileexists(working_gta_dir + '\samp\samp.ide') = True then
		city.loadfile('IDE', working_gta_dir + '\samp\samp.ide', False);

  if fileexists(working_gta_dir + '\samp\custom.ide') = True then
    city.loadfile('IDE', working_gta_dir + '\samp\custom.ide', False);

  city.loadfile('IDE', working_gta_dir + '\data\maps\veh_mods\veh_mods.ide', False);
  city.loadfile('IDE', working_gta_dir + '\data\maps\txd.ide', False);

  loadcard.Max := GtaDatDataList.Count;

  for i := 0 to DefaultDatDataList.Count - 1 do
  begin
    textparser.setworkspace(stripcomments('#', DefaultDatDataList[i]));

    if trim(textparser.indexed(0)) <> '' then
    begin
      loadcard.Detail := 'Section: ' + textparser.indexed(0) + ' File: ' + textparser.indexed(1);
			breathe;
      city.loadfile(textparser.indexed(0), working_gta_dir + '\' + textparser.indexed(1), False);
    end;

    loadcard.Position := i;
  end;

  for i := 0 to GtaDatDataList.Count - 1 do
  begin
    textparser.setworkspace(stripcomments('#', GtaDatDataList[i]));

    if trim(textparser.indexed(0)) <> '' then
    begin
      loadcard.Detail := 'Section: ' + textparser.indexed(0) + ' File: ' + textparser.indexed(1);
			breathe;
      city.loadfile(textparser.indexed(0), working_gta_dir + '\' + textparser.indexed(1), False);
    end;

    loadcard.Position := i;
  end;

  done := TStringList.Create;
  done.Assign(imgipls.Lines);
  log  := TStringList.Create;
  for j := high(City.imglist) downto 0 do
  begin
    if (City.imgfile[j] = '') then
      continue;

    loadcard.Detail := 'Loading IPL info from: ' + extractfilename(City.imgfile[j]);
    application.ProcessMessages;

    switch2img(j);

    if (City.imglist[j].Count < 1) then
    begin
      logger.Lines.add(format('%s index %d has no data: %d', [City.imgfile[j], j, City.imglist[j].Count]));
      continue;
    end;

    for i := 0 to City.imglist[j].Count - 1 do
    begin
      if pos('.ipl', City.imglist[j][i]) <> 0 then
      if done.IndexOf(City.imglist[j][i]) = -1 then
      begin
        loadcard.Detail := 'Loading IPL info from: ' + extractfilename(City.imgfile[j]) + ', parsing IPL: ' + City.imglist[j].Strings[i];
        log.Add(loadcard.Detail);
        breathe;

        binary := ReadImgFile(j, i);
        city.loadbinary(binary);
        binary.Free;
      end;
    end;
  end;
  done.Free;

  IMGLoadImg(PChar(city.imgfile[0]));
  lastimg := 0;

  loadcard.Detail := 'Processing LOD hierarchy';
  application.ProcessMessages;

  for i := 0 to high(city.ipl) do
  begin
    city.IPL[i].processlodinfo;
  end;


  // create a ide index to more easily manage the ide to coll & other references

  loadcard.Detail := 'Building IDE index...';
  application.ProcessMessages;

  for iide := 0 to high(city.IDE) do
    if city.IDE[iide].Objects <> nil then
      for ii := 0 to high(city.IDE[iide].Objects) do
        buildidetable(iide, ii);

  // load colls, ide index is used to know which model has which ipl file and obj index.
  // order is intentionally reversed, we want to first look inside sampcol.img, so overriding colls works properly.
  for j := high(City.imglist) downto 0 do
  begin

    if (City.imgfile[j] = '') then
      continue;

    loadcard.Detail := 'Loading COLL info from: ' + extractfilename(City.imgfile[j]);
    application.ProcessMessages;

		switch2img(j);

    if (City.imglist[j].Count < 1) then
    begin
      logger.Lines.add(format('%s index %d has no data: %d', [City.imgfile[j], j, City.imglist[j].Count]));
      continue;
    end;

    loadcard.Max := City.imglist[j].Count - 1;

    for i := 0 to City.imglist[j].Count - 1 do
    begin

      if i mod 50 = 0 then
        loadcard.Position := i;

      if lowercase(extractfileext(City.imglist[j].Strings[i])) = '.col' then
      begin
        loadcard.Detail := 'Loading COLL info from: ' + extractfilename(City.imgfile[j]) + ', parsing collection: ' + City.imglist[j].Strings[i];
        log.Add(loadcard.Detail);
        breathe;
        city.loadcolldata(i, j);
      end;

    end;
  end;

  logger.Lines.AddStrings(log);
  log.Free;

  newtex := Ttxdunit.Create(GtaObject);
  newtex.texture := Ttxdloader.Create;
  newtex.texture.loadfromfile(working_gta_dir + '\models\generic\vehicle.txd');
  newtex.filename := 'vehicle';
  TextureLoaded(newtex);
  newtex.refcount := 1;// always at least 1 so it doesnt get unloaded.

  newtex := Ttxdunit.Create(GtaObject);
  newtex.texture := Ttxdloader.Create;
  newtex.texture.loadfromfile(working_gta_dir + '\models\particle.txd');
  newtex.filename := 'particle';
  TextureLoaded(newtex);
  newtex.refcount := 1;// always at least 1 so it doesnt get unloaded.

  newtex := Ttxdunit.Create(GtaObject);
  newtex.texture := Ttxdloader.Create;
  newtex.texture.loadfromfile(extractfilepath(application.ExeName) + '\background.txd');
  newtex.filename := 'background';
  TextureLoaded(newtex);
  newtex.refcount := 1;// always at least 1 so it doesnt get unloaded.

  vehicletxd    := IsTextureLoaded('vehicle');
  particletxd   := IsTextureLoaded('particle');
  backgroundtxd := IsTextureLoaded('background');

  loadcard.Position := 0;
  loadcard.Detail   := 'Loaded.';

  GtaDatDataList.Clear;
  DefaultDatDataList.Clear;

  loadcard.Hide;
  maploaded := True;

  btn_impipl.Enabled  := True;

	if wantcolls = false then begin
		cb_wire.Checked:= false;
		cb_showcoll.Checked:= false;
		cb_wire.enabled:= false;
		cb_showcoll.enabled:= false;
	end;

  city.loaded := True;

  DecimalSeparator := '.';

end;


procedure TGtaEditor.FormCreate(Sender: TObject);
var
  pfd: TPIXELFORMATDESCRIPTOR;
	pf:  integer;
	buffer: pchar;
begin
  redostates := TStringList.Create;
  redosteps  := TStringList.Create;
  createmenus;
  Updater.Start;

  // La carpeta del juego puede indicarse como primer parametro; si no, es la del editor.
  if DirectoryExists(ParamStr(1)) then
    working_gta_dir := ExcludeTrailingPathDelimiter(ParamStr(1))
  else
    working_gta_dir := extractfiledir(application.exename);

  recents := TStringList.Create;

  nworld := NewtonCreate;
  NewtonSetWorldSize(nworld, @nw[0], @se[0]);

  DecimalSeparator := '.';
  opengl12.LoadOpenGL;

  // OpenGL initialize
  dc := GetDC(GlPanel.Handle);

  // PixelFormat
  FillChar(pfd, SizeOf(pfd), 0);
  pfd.nSize      := sizeof(pfd);
  pfd.nVersion   := 1;
  pfd.dwFlags    := PFD_DRAW_TO_WINDOW or PFD_SUPPORT_OPENGL or PFD_DOUBLEBUFFER or 0;
  pfd.iPixelType := PFD_TYPE_RGBA;      // PFD_TYPE_RGBA or PFD_TYPEINDEX
  pfd.cColorBits := 32;
  pfd.cDepthBits := 24;
  pfd.cStencilBits := 8;   // para u_hitbox

  pf := ChoosePixelFormat(dc, @pfd);   // Returns format that most closely matches above pixel format
  SetPixelFormat(dc, pf, @pfd);

  rc := wglCreateContext(dc);    // Rendering Context = window-glCreateContext
  wglMakeCurrent(dc, rc);        // Make the DC (Form1) the rendering Context

	Buffer:= glGetString(GL_RENDERER);

	if (Buffer = 'GDI Generic') then begin
		showmessage('Please install proper drivers for your graphics card from your card''s manufacturer (and not microsoft driver). Google will help you in achieving this task.' + buffer);
		halt;
	end;

	Buffer:= glGetString(GL_Vendor);

	if (Buffer = 'Microsoft Corporation') then begin
		showmessage('Please install proper drivers for your graphics card from your card''s manufacturer (and not microsoft driver). Google will help you in achieving this task.' + buffer);
		halt;
	end;

	// Initialist GL environment variables
  glInit;
  GlPanelResize(Sender);    // sets up the perspective

  opengl12.ReadExtensions;
	opengl12.ReadWGLExtensions;

  cameraicon := TOverlayIcon.Create(Self, ikCamera);
  cameraicon.OnClick := cameraiconClick;
  cameraicon.Place(GlPanel, 0);
  cameraicon.Visible := False;
  brushicon := TOverlayIcon.Create(Self, ikBrush);
  brushicon.OnClick := brushiconClick;
  brushicon.Place(GlPanel, 1);
  brushicon.Visible := False;
  pathicon := TOverlayIcon.Create(Self, ikPath);
  pathicon.OnClick := pathiconClick;
  pathicon.Place(GlPanel, 2);
  pathicon.Visible := False;
  axisicon := TOverlayIcon.Create(Self, ikAxis);
  axisicon.OnClick := axisiconClick;   // Twnd_objtools lo coloca, y los dos textos
  caricon := TOverlayIcon.Create(Self, ikCar);
  caricon.Visible := False;
  caricon.OnClick := cariconClick;
  caricon.Place(GlPanel, 3);
  placemenubutton;
  coordstext := TOverlayText.Create(Self);
  coordstext.OnMouseUp := coordsMouseUp;
  rotationtext := TOverlayText.Create(Self);
  rotationtext.OnMouseUp := coordsMouseUp;

  // when the app has spare time, render the GL scene
  Application.OnIdle := Idle;

  GtaObject := Tmediastoreparent.Create(application);
  loadnext  := TStringList.Create;
  texat     := TStringList.Create;
  texat.CaseSensitive := True;
  texat.Sorted        := True;
  selection_now := TStringList.Create;
  selection_now.Sorted := True;   // se busca en ella por cada objeto dibujado

  Cameraclass.thispanel := GlPanel.handle;
end;

procedure TGtaEditor.FormDestroy(Sender: TObject);
begin
  wglMakeCurrent(0, 0);
  wglDeleteContext(rc);
  application.Terminate;
end;

procedure TGtaEditor.GlPanelResize(Sender: TObject);
begin
  if caricon <> nil then
  begin
    cameraicon.Place(GlPanel, 0);
    brushicon.Place(GlPanel, 1);
    pathicon.Place(GlPanel, 2);
    caricon.Place(GlPanel, 3);
    placemenubutton;
  end;
  if wnd_start <> nil then
  begin
    wnd_start.Center;
    showupdate;
  end;
  if wnd_main <> nil then
    wnd_main.Arrange;

  glViewport(0, 0, GlPanel.Width, GlPanel.Height);    // Set the viewport for the OpenGL window
  glMatrixMode(GL_PROJECTION);        // Change Matrix Mode to Projection
  glLoadIdentity();                   // Reset View
  gluPerspective(45.0, GlPanel.Width / GlPanel.Height, 0.2, 10000.0);  // Do the perspective calculations. Last value = max clipping depth

  //  gluPerspective( 10.0, GlPanel.Width / GlPanel.Height, 0.2, 10000.0);  // Do the perspective calculations. Last value = max clipping depth

  glMatrixMode(GL_MODELVIEW);         // Return to the modelview matrix
end;

procedure TGtaEditor.ThreadedTimer1Timer(Sender: TObject);
begin

  if CheckBox1.Checked = True then
    btn_buildworldClick(btn_buildworld);

  showupdate;
  if maploaded = False then
    exit;

  Session.Tick;
  if loadnext.Count > 0 then
    fpstext := format('%d FPS - loading %d', [fpsclock, loadnext.Count])
  else
    fpstext := format('%d FPS', [fpsclock]);
  fpsclock := 0;
end;

// Carga un modelo, con sus texturas y, si se piden, su colision. Nada si ya lo esta.
procedure TGtaEditor.loadmodel(modelid: integer);
var
  texname: string;
  fobj:   Pobjs;
  newobj: TDFFUnit;
  newtex: Ttxdunit;
  filebuff: Tmemorystream;
  texbuff: Tmemorystream;
  collindex: integer;
begin
  if rendermodel(modelid) <> -1 then
    exit;
  fobj := findIDE(modelid, True);
  if fobj = nil then
    exit;

  newobj     := EmptyUnit(fobj.ID);
  newobj.IDE := fobj.ID;
  newobj.txdref := -1;
  newobj.markclear := False;
  newobj.lastdrawn := gettickcount + 5000;
  newobj.lastframe := fpsframes + 5;
  newobj.model := TDffLoader.Create;

  //      if Pos('fence', lowercase(fobj.ModelName)) > 0 then logger.lines.add(fobj.ModelName);
  //      if fobj.ID >= 1411 then if fobj.id <= 1413 then logger.lines.add(fobj.ModelName + ' - ' + fobj.TextureName);

  texname := fobj.TextureName;
  if modelid = SKIN_ID then
  begin
    texname := SKIN_NAME;
    newobj.copyflags := 0;
    newobj.colllist  := -1;
    newobj.model.filenint := SKIN_NAME;
    try
      filebuff := SkinModel(working_gta_dir);
      newobj.model.LoadFromStream(filebuff);
      filebuff.Free;
    except
      on e: Exception do
        logger.Lines.Add('Raw positions: ' + e.Message);
    end;
  end
  else if (fobj.Modelidx <> -1) and (fobj.modelinimg <> -1) then
  begin

			try

      filebuff := ReadImgFile(fobj.modelinimg, fobj.Modelidx);
      newobj.copyflags := fobj.Flags;
      newobj.model.filenint := GetTempDir + fobj.ModelName + '.dff';
      newobj.model.LoadFromStream(filebuff);
      if (modelid >= 400) and (modelid <= 611) then
        newobj.model.ChooseExtras(fobj.CompRules);
      newobj.colllist := -1;

      //        outputdebugstring(pchar(fobj.ModelName + ' ide ' + inttostr(fobj.ID) + ' size ' +  inttostr(IMGGetThisFile(fobj.Modelidx).sizeblocks * 2048) + ' txds ' + inttostr(IMGGetThisFile(fobj.Textureidx).sizeblocks * 2048  )));
      //        outputdebugstring(pchar(GetTempDir + fobj.ModelName + '.dff'));
      //        outputdebugstring(pchar(fobj.ModelName + ' is ' + inttostr(fobj.ID)));

      filebuff.Free;

      if wantcolls then
      begin

			collindex:= loadcoll(fobj);

        if collindex <> -1 then
          newobj.collref := TColObject(gtaobject.Components[collindex])
        else
        begin
			//            showmessage('could not load: ' + fobj.ModelName + ' in file: ' + (city.idemapping[ fobj.ID ] as TIDEinforecord).collectionname);
        end;

      end; // want colls loaded


    except
      ShowMessage('You probably tried to use the editor while game locked the files in background - this doesn''t work, it can''t work so don''t try it again.');
    end;

    //      if newobj.model.loaded = False then
    //        logger.Lines.add(fobj.ModelName + '.dff');

    //deletefile(PChar(GetTempDir + '\' + fobj.ModelName + '.dff'));
  end; // object

  // load texture
  if box_tex.Checked = True then
  begin
    newobj.txdref := IsTextureLoaded(texname); // try to find existing texture

    if (newobj.txdref = -1) then
    begin // load new texture

      if modelid = SKIN_ID then
      begin
        try
          texbuff := SkinTextures(working_gta_dir);
          newtex  := EmptyTexture;
          newtex.refcount := 1;
          newtex.texture  := Ttxdloader.Create;
          newtex.texture.loadfromstream(texbuff, texname + '.txd');
          texbuff.Free;
          newtex.filename := texname;
          TextureLoaded(newtex);
          newobj.txdref   := newtex.ComponentIndex;
        except
          on e: Exception do
            logger.Lines.Add('Raw positions: ' + e.Message);
        end;
      end
      else if (fobj.Textureidx <> -1) then
      begin

        newtex := EmptyTexture;
        newtex.refcount := 1;
        newtex.texture  := Ttxdloader.Create;
        texbuff := ReadImgFile(fobj.txdinimg, fobj.Textureidx);
        newtex.texture.loadfromstream(texbuff, fobj.TextureName + '.txd');

        //        if newtex.texture.is_loaded = False then
        //          logger.Lines.add(fobj.TextureName + '.txd');

        texbuff.Free;

        newtex.filename := fobj.TextureName;
        TextureLoaded(newtex);
        newobj.txdref   := newtex.ComponentIndex;

      end;

    end
    else
    begin
      (GtaObject.Components[newobj.txdref] as TTxdUnit).refcount :=
        (GtaObject.Components[newobj.txdref] as TTxdUnit).refcount + 1;
    end;
  end; // texture loader
end;

{ Carga los modelos pendientes, en el orden de loadnext: ver askmissing. Se detiene al
  pasar budget milisegundos o limit modelos, si no son 0, y deja el resto para la
  proxima vez. }
procedure TGtaEditor.StreamView(budget: integer = 0; limit: integer = 0);
var
  started: double;
  modelid, done: integer;
begin

  if is_picking = True then
    exit;

  if (loadnext = nil) or (loadnext.Count = 0) then
    exit;

  started := Clock;
  done    := 0;
  HoldImgFiles(True);   // sin abrir y cerrar el .img por cada modelo
  try
    while (done < loadnext.Count) and ((limit = 0) or (done < limit)) do
    begin
      if (budget > 0) and (Clock - started >= budget) then
        break;
      modelid := StrToIntDef(loadnext[done], -1);
      Inc(done);
      if modelid >= 0 then
        loadmodel(modelid);
    end;
  finally
    HoldImgFiles(False);
  end;
  while done > 0 do
  begin
    Dec(done);
    loadnext.Delete(0);
  end;

end;

{ Con la camara quieta y todo lo que se ve ya cargado, carga tambien lo que hay alrededor,
  de cerca a lejos: asi esta listo al girarla. Se llama en cada imagen; usa poco tiempo
  de cada una, y nada mientras se hace otra cosa. }
procedure TGtaEditor.loadahead;
const
  WAIT     = 400;    // milisegundos quieta antes de empezar
  BUDGET   = 3;      // milisegundos por imagen
  AGAIN    = 40;     // lo que se mueve la camara para volver a mirar que falta
  RESERVE  = 700;    // MB de direcciones libres que se dejan: el programa es de 32 bits
var
  started: double;
  k: integer;
  memory: TMemoryStatus;
  coming: TDFFUnit;

  // Los que faltan de los que se verian desde aqui, con los mismos LOD que glDraw.
  procedure lookaround;
  var
    reach, detail: integer;

    procedure look(L, item: integer);
    var
      inst: TINST;
      obj: Pobjs;
      away: single;
      steps: integer;
    begin
      inst := city.IPL[L].InstObjects[item];
      if inst.haslod or inst.deleted or inst.unseen or (inst.LoadedModelIndex <> -1) and (inst.lod = -1) then
        exit;
      away := geometry.VectorDistance(Camera.Position, inst.Location);
      if away > reach then
        exit;
      for steps := 0 to 9 do
      begin
        if inst.lod = -1 then
          break;
        obj := findIDE(inst.id, False);
        if (obj = nil) or (away <= obj.DrawDist * (detail + 1)) then
          break;
        inst := city.IPL[L].InstObjects[inst.lod];
      end;
      if inst.deleted or inst.unseen or (rendermodel(inst.id) <> -1) then
        exit;
      want(ahead, inst.id, away, inst.Location);
    end;

  var
    k: integer;
  begin
    reach  := drawdistance.Position;
    detail := lodaggresivity.Position;
    ahead.count := 0;
    Inc(ahead.stamp);
    findnearby(False, reach);
    for k := 0 to nearby[False].count - 1 do
      look(nearby[False].items[k].ipl, nearby[False].items[k].item);
    for k := 0 to high(city.IPL[high(city.IPL)].InstObjects) do
      look(high(city.IPL), k);
    sortwanted(ahead);
    aheadnext  := 0;
    aheadfrom  := Camera.Position;
    aheadstamp := nearstamp;
  end;

begin
  if (geometry.VectorDistance(Camera.Position, stillat) > 0.01) or (loadnext.Count > 0) or cb_showlod.Checked or
    (keys[VK_LBUTTON] > 13) or (keys[VK_RBUTTON] > 13) or (keys[VK_MBUTTON] > 13) or Gizmo.Dragging then
  begin
    stillat    := Camera.Position;
    stillsince := Clock;
    exit;
  end;
  if Clock - stillsince < WAIT then
    exit;
  if (aheadstamp <> nearstamp) or (geometry.VectorDistance(Camera.Position, aheadfrom) > AGAIN) then
    lookaround;
  if aheadnext >= ahead.count then
    exit;
  memory.dwLength := SizeOf(memory);
  GlobalMemoryStatus(memory);
  if memory.dwAvailVirtual < RESERVE * 1024 * 1024 then
  begin
    aheadnext := ahead.count;
    exit;
  end;

  started := Clock;
  HoldImgFiles(True);
  try
    while (aheadnext < ahead.count) and (Clock - started < BUDGET) do
    begin
      if rendermodel(ahead.items[aheadnext].id) = -1 then
      begin
        loadmodel(ahead.items[aheadnext].id);
        k := rendermodel(ahead.items[aheadnext].id);
        if k <> -1 then
        begin
          coming := TDFFUnit(GtaObject.Components[k]);
          coming.lastrendercoords := ahead.items[aheadnext].place;   // cerca: no se descarga
          compilemodel(coming);
        end;
      end;
      Inc(aheadnext);
    end;
  finally
    HoldImgFiles(False);
  end;
end;

// Los atajos no se usan con el menu abierto ni mientras se escribe en una casilla o se arrastra.
function TGtaEditor.shortcutsallowed(typing: boolean): boolean;
begin
  Result := maploaded and (inmenu = False) and (starting = False) and (pnl_addide.Visible = False) and (Gizmo.Dragging = False) and
    (Painter.Painting = False) and (PathMaker.Dragging < 0) and (typing or not ((ActiveControl is TCustomEdit) or (ActiveControl is TCustomComboBox)));
end;

// Deja de mirar con el raton, que vuelve a donde estaba.
procedure TGtaEditor.endlook;
begin
  SetCursorPos(oldcp.X, oldcp.Y);
  gcp := False;
  GlPanel.Cursor := crDefault;
end;

{ Se ha pasado a otra ventana, por ejemplo con Alt+Tab: lo que se suelte alli no llega aqui.
  Termina lo que se hacia con el raton o con una tecla apretada. Si no, al volver, lo que se
  hubiera movido el raton en la otra ventana giraba la camara o arrastraba el objeto. }
procedure TGtaEditor.letgo;
begin
  if gcp then
    endlook;
  Painter.Drop;
  PathMaker.Release;
  AxisPicker.LetGo;
  if leftheld then
    endsweep;
  if mousecontrol or Gizmo.Dragging then
  begin
    mousecontrol := False;
    Gizmo.EndDrag;
    if panelpending then
      updateeditorfromipl;
    makeundogroup;
  end;
  // el puntero: performmousemoving y axiscursor lo esconden
  if cursorseen = False then
  begin
    ShowCursor(True);
    cursorseen := True;
  end;
  axishidden   := False;
  axiscentered := False;
  GlPanel.Cursor := crDefault;
  clickrepeat := ckNone;
  cameradrag  := False;
  turnheld    := False;
  pasteheld   := False;
end;

// Que hizo un paso de la lista de deshacer: el motivo es el ultimo campo.
function undoname(const line: string): string;
begin
  Result := copy(line, LastDelimiter(',', line) + 1, 100);
  if Result = 'added object' then
    Result := 'object added'
  else if Result = 'deleted object' then
    Result := 'object deleted'
  else
    Result := 'object edited';
end;

procedure TGtaEditor.FormKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
var
  look, withalt: boolean;
  rect: Trect;
  pt:   Tpoint;
  clip: TCopiedObjects;
  text: string;
  i: integer;
  hk: THotkey;
begin
  escused := False;
  if Intro.Running then
  begin
    skipintro;
    key := 0;
    exit;
  end;
  // la persona esta eligiendo una tecla
  if wnd_controls.Capture(key, Shift) then
  begin
    escused := key = VK_ESCAPE;
    key := 0;
    exit;
  end;
  hk := HotkeyOf(key, Shift);
  // vale en todas partes, tambien antes de abrir un mapa
  if (hk = hkFullScreen) and (worldloading = False) and (Gizmo.Dragging = False) and
    (not (ActiveControl is TCustomEdit) or (key in [VK_F1..VK_F24])) then
  begin
    if gcp then
      endlook;
    if turnheld = False then
      setfullscreen(not FullScreen.Active);
    turnheld := True;
    key := 0;
    exit;
  end;
  if AxisPicker.Active and (key = VK_ESCAPE) then
  begin
    AxisPicker.Cancel;
    escused := True;
    key := 0;
    exit;
  end;
  if RawPlacer.Active and not (ActiveControl is TCustomEdit) then
    case key of
      VK_ESCAPE:
      begin
        RawPlacer.Cancel;
        escused := True;
        key := 0;
        exit;
      end;
      else if HotkeyLoose(key, Shift) in TURN_KEYS then   // estas solo giran sobre si mismas
      begin
        if HotkeyLoose(key, Shift) in [hkTurnLeft, hkTurnXLeft, hkTurnYLeft] then
          RawPlacer.Turn(15)
        else
          RawPlacer.Turn(-15);
        key := 0;
        exit;
      end;
    end;

  if (key = VK_ESCAPE) and inmenu and (Gizmo.Dragging = False) then
  begin
    wnd_main.Back;
    escused := True;
    key := 0;
    exit;
  end;
  if (key = VK_ESCAPE) and (PathMaker.Aiming >= 0) then
  begin
    PathMaker.Aiming := -1;    // solo eso: "Direction" sigue abierto
    escused := True;
    key := 0;
    exit;
  end;
  for i := ControlCount - 1 downto 0 do
    if (Controls[i] is TOverlayPanel) and Controls[i].Visible then
    begin
      if (key = VK_ESCAPE) and (Gizmo.Dragging = False) and (Controls[i] <> wnd_start) and
        (TOverlayPanel(Controls[i]).Attached = False) then
      begin
        TOverlayPanel(Controls[i]).HidePanel; // de uno en uno, el de encima primero
        escused := True;
        key := 0;
        exit;
      end;
      if TOverlayPanel(Controls[i]).HasFocus and TOverlayPanel(Controls[i]).KeyPress_(key) then
      begin
        key := 0;
        exit;
      end;
    end;

  if (key = VK_RETURN) and PathMaker.Marking and shortcutsallowed then
  begin
    PathMaker.Make;
    key := 0;
    exit;
  end;

  // nada que cerrar ni que quitar de la seleccion
  if (key = VK_ESCAPE) and (lb_selection.Items.Count = 0) and (gcp = False) and (Gizmo.Dragging = False) and
    (pnl_addide.Visible = False) and (starting = False) then
  begin
    escused := True;
    key := 0;
    btn_menuClick(nil);
    exit;
  end;

  // con un eje agarrado no se mira con la camara
  look := (key <> 0) and (key = HotkeyCode(hkLook));
  if ((key = VK_RBUTTON) or look) and Gizmo.Dragging then
  begin
    key := 0;
    exit;
  end;

  // ALT GR llega como CTRL + ALT: no cuenta
  if (key = VK_RBUTTON) or
    (look and (gcp or shortcutsallowed) and not (ssCtrl in Shift)) then
  begin
    GetWindowRect(GlPanel.handle, rect);
    pt.x := rect.Left + ((rect.right - rect.left) div 2);
    pt.y := rect.top + ((rect.bottom - rect.top) div 2);

    if gcp = False then
    begin
      // con Alt+Tab, el aviso de Alt puede llegar cuando ya se ha pasado a la otra ventana
      if GetForegroundWindow <> Handle then
        exit;
      GetCursorPos(oldcp);

      if ((oldcp.x < rect.left) or (oldcp.x > rect.right)) or ((oldcp.y < rect.top) or (oldcp.y > rect.bottom)) then
        exit;

      gcp := True;
      GlPanel.Cursor := crNone;
      // solo al empezar: al repetirse la tecla se perdia parte del giro
      SetCursorPos(pt.x, pt.y);
    end;

    key := 0;
  end;

  // Alt sirve para mirar y tambien puede ser parte de una combinacion elegida (Alt+S).
  withalt := gcp and (ssAlt in Shift) and (GetKeyState(VK_RBUTTON) >= 0) and (hk <> hkNone);
  // Mirando con la camara, las teclas de volar no hacen otra cosa: Ctrl+S es ir atras deprisa.
  if gcp and FlyKey(key) and (withalt = False) then
    hk := hkNone;
  // estas valen tambien con Shift, Alt o Ctrl de mas, como al mirar o volar; al escribir, no:
  // Shift+Insert pega
  if (hk = hkNone) and ((gcp and FlyKey(key)) = False) and not (ActiveControl is TCustomEdit) and
    (HotkeyLoose(key, Shift) in [hkInsert, hkClone, hkCloneMove, hkMode1..hkMode5]) then
    hk := HotkeyLoose(key, Shift);

  // las del menu, que valen tambien dentro de el y antes de cargar el juego
  if (hk in [hkMapOptions, hkEditorOptions, hkExport, hkSave]) and ((gcp = False) or withalt) and (Gizmo.Dragging = False) and
    (pnl_addide.Visible = False) and (worldloading = False) and
    not ((ActiveControl is TCustomEdit) or (ActiveControl is TCustomComboBox)) then
  begin
    if starting then
    begin
      if hk = hkEditorOptions then
        startoptions;
      key := 0;
      exit;
    end;
    if gcp then
      endlook;
    case hk of
      hkMapOptions:    btn_mapoptionsClick(nil);
      hkEditorOptions: btn_editoroptionsClick(nil);
      hkExport:
        if (wnd_export <> nil) and wnd_export.Visible then
          wnd_export.HidePanel
        else if (wnd_mapinfo <> nil) and wnd_mapinfo.Visible and wnd_mapinfo.FExporting then
          wnd_mapinfo.HidePanel
        else if hasopenmap then
          mi_exportmapClick(nil)
        else
          ShowToast('There is no map to export');
      hkSave:
        if hasopenmap then
          mi_savemapClick(nil);
    end;
    key := 0;
    exit;
  end;

  // al escribir en un campo, clonar y anadir valen si su tecla no escribe nada
  if shortcutsallowed((hk in [hkInsert, hkClone, hkCloneMove]) and (key in [VK_INSERT, VK_F1..VK_F24])) then
  begin
    case hk of
      hkInsert:
      begin
        GlPanelMouseDown(nil, mbleft, Shift, tx, ty);
        btn_addnewobjClick(nil);
      end;
      hkCopy:
      begin
        clip := copyselection;
        if Length(clip) > 0 then
        begin
          copied := clip;
          ShowToast('Copied ' + selectionname(Length(copied), copied[0].id));
        end;
      end;
      hkPaste:
      begin
        if (pasteheld = False) and (Length(copied) > 0) then
        begin
          pasteobjects(copied, True);
          ShowToast('Pasted ' + selectionname(Length(copied), copied[0].id));
        end;
        pasteheld := True;
      end;
      hkUndo:
        if PathMaker.Marking and (PathMaker.Points <> nil) then
          PathMaker.UndoPoint
        else if undostack.Items.Count = 0 then
          ShowToast('Nothing to undo')
        else
        begin
          text := undoname(undostack.Items[undostack.Items.Count - 1]);
          undolast;
          ShowToast('Undone: ' + text);
        end;
      hkRedo:
        if redosteps.Count = 0 then
          ShowToast('Nothing to redo')
        else
        begin
          text := undoname(redosteps[redosteps.Count - 1]);
          redolast;
          ShowToast('Redone: ' + text);
        end;
      hkDelete:
      begin
        text := deleteselection;
        if text <> '' then
          ShowToast('Deleted ' + text);
      end;
      hkClone:     CloneSelection(True);
      hkCloneMove:
      begin
        CloneSelection(False);
        deleteselection;
      end;
      hkCamera:   cameraiconClick(nil);
      hkBrush:    brushiconClick(nil);
      hkPath:     pathiconClick(nil);
      hkObjects:  openobjfinder;
      hkTextures: opentexfinder;
      hkWorldMap: openworldmap;
      hkRuler:
      begin
        if Ruler.Mode = High(TRulerMode) then
          Ruler.Mode := rmOff
        else
          Ruler.Mode := Succ(Ruler.Mode);
        ShowToast('Ruler: ' + RULER_TEXTS[Ruler.Mode]);
        saveeditorinfo;
      end;
      hkPivot:
      begin
        if turnheld = False then
          switchpivot(Pivot.Active);
        turnheld := True;
      end;
      hkAxes:
      begin
        if turnheld = False then
          switchaxes;
        turnheld := True;
      end;
      hkTurnLeft..hkTurnYRight:
      begin
        if (turnheld = False) and (lb_selection.Items.Count > 0) then
          turnbykey(hk);
        turnheld := True;
      end;
      hkBring:
      begin
        if (turnheld = False) and (lb_selection.Items.Count > 0) then
          bringselection;
        turnheld := True;
      end;
      hkHide:   hideselection;
      hkUnhide: showhidden;
      hkMode1..hkMode5:
        if (ActiveControl is TListBox) = False then
          setmousemode(Ord(hk) - Ord(hkMode1));
    end;
    // las de mover, solo con Alt: Windows buscaria un menu con esa letra y sonaria un aviso
    if (hk <> hkNone) and (not (hk in NUDGE_KEYS) or (ssAlt in Shift)) then
      key := 0;
  end;

  // con ALT, Windows buscaria un menu con esa letra y sonaria un aviso
  if gcp and (ssAlt in Shift) and (key <> VK_F4) and (key <> VK_TAB) then
    key := 0;

end;

// Si el objeto es de algun grupo o de un prefab, suma el grupo o el prefab entero a la
// seleccion, o lo quita.
function TGtaEditor.pickgroup(picked: gluint): boolean;
begin
  Result := objectexists(loword(picked), hiword(picked));
  if Result = False then
    exit;
  with city.IPL[loword(picked)].InstObjects[hiword(picked)] do
    if ToggleGroupsOf(city.IPL[loword(picked)].InstObjects[hiword(picked)]) then
    else if PlacedName(prefab) <> '' then
      TogglePrefab(prefab)
    else
      Result := False;
end;

// Si es el objeto activo, u otra pieza del mismo prefab.
function TGtaEditor.samepick(picked: gluint): boolean;
begin
  Result := picked = MakeLong(selipl, selitem);
  if (Result = False) and (PieceSelected = False) and objectexists(loword(picked), hiword(picked)) and
    objectexists(selipl, selitem) then
    with city.IPL[loword(picked)].InstObjects[hiword(picked)] do
      Result := (prefab > 0) and (prefab = city.IPL[selipl].InstObjects[selitem].prefab);
end;

procedure TGtaEditor.GlPanelMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  i:    integer;
  ObjV: TVector3d;
  nkey: word;
  v:    TVector;
	pickres: Tvector;
	stupidtext: string;
  moving: array of TMapItem;
  again, single, double_: boolean;
  picked: gluint;
begin
  if Intro.Running then
  begin
    skipintro;
    exit;
  end;
  // los botones laterales del raton no hacen nada en la vista
  if button in [mbExtra1, mbExtra2] then
    exit;
  clickrepeat := ckNone;

  if (Sender <> nil) and (inmenu or starting) then
    exit;   // del menu solo se sale con Esc o con su boton

  // al volver a la vista, las teclas dejan de escribir en el buscador
  if (Sender <> nil) and (ActiveControl is TCustomEdit) then
    ActiveControl := GlPanel;

	makeundogroup();

  if pnl_addide.Visible = True then
  begin
    cameradrag     := True;
    lastmouse.x    := x;
    lastmouse.y    := y;
	GlPanel.Cursor := crNone;
    exit;
  end;

  if (Sender <> nil) and (gcp = False) and (Gizmo.Dragging = False) and GroupsButtonAt(X, Y) then
  begin
    if (button = mbLeft) and (Shift * [ssDouble, ssTriple, ssQuad] = []) then   // dos clics cuentan como uno
      ToggleGroupList;
    exit;
  end;

  if (Sender <> nil) and (button = mbRight) and (gcp = False) and (Gizmo.Dragging = False) and (GroupAt(X, Y) > 0) then
  begin
    GoToGroup(GroupAt(X, Y));
    exit;
  end;

  if button = mbRight then
  begin
    nkey := VK_RBUTTON;
    FormKeyDown(Sender, nkey, Shift);
    GlPanel.Cursor := crNone;
    exit;
  end;

  // cuadro de controles: el clic no pasa a los objetos que tapa
  if (Sender <> nil) and (HintAt(X, Y) >= 0) then
  begin
    if (button = mbLeft) and (optionrow >= 0) then
    begin
      if HintAt(X, Y) = optionrow then
        Snapper.Mine := not Snapper.Mine;
      if HintAt(X, Y) = optionrow + 1 then
        Snapper.Map := not Snapper.Map;
      if (HintAt(X, Y) = optionrow + 2) and (Ruler.Mode <> rmOff) then   // si no, ahi va otra fila
        Ruler.SwitchMagnet;
      if (HintAt(X, Y) = optionrow + 2 + Ord(Ruler.Mode <> rmOff)) and Pivot.Active then
        Pivot.Around := not Pivot.Around;
    end;
    exit;
  end;

  // los aros de los grupos
  if (Sender <> nil) and (GroupAt(X, Y) > 0) then
  begin
    if button = mbLeft then
      if ssCtrl in Shift then
        ToggleGroup(GroupAt(X, Y))
      else
      begin
        SelectGroup(GroupAt(X, Y), False);
        if (wnd_group <> nil) and wnd_group.Visible then
          wnd_group.Open(GroupAt(X, Y));   // pasa a editar ese
      end;
    exit;
  end;

  if (Sender <> nil) and (button = mbLeft) and RawPlacer.Active then
  begin
    RawPlacer.Drop(ssCtrl in Shift);
    exit;
  end;

  if (Sender <> nil) and (button = mbLeft) and AxisPicker.Active then
  begin
    if gcp = False then
      AxisPicker.Press(X, Y);
    exit;
  end;

  if (Sender <> nil) and (button = mbLeft) and Painter.Active then
  begin
    if gcp = False then
      Painter.Press;
    exit;
  end;

  if (Sender <> nil) and (button = mbLeft) and PathMaker.TakesClicks then
  begin
    if gcp = False then
      PathMaker.Press(X, Y);
    exit;
  end;

  // Shift + doble clic. No vale GlPanelDblClick: si se acaba de hacer clic para
  // elegir el objeto, los dos siguientes ya cuentan como triple clic.
  if (Sender <> nil) and (button = mbLeft) and (gcp = False) and (Shift * [ssShift, ssCtrl] = [ssShift]) then
  begin
    again := (clickmoved = False) and (GetTickCount64 - shifttime <= GetDoubleClickTime) and
      (Abs(X - shiftpos.x) <= 4) and (Abs(Y - shiftpos.y) <= 4);
    shiftpos  := Point(X, Y);
    shifttime := GetTickCount64;
    if again then
    begin
      shifttime := 0;
      selectsametype(X, Y);
      exit;   // que al mover el raton antes de soltar no se elija nada mas
    end;
  end;

  // Un clic suelto sobre el unico objeto elegido pasa a lo de detras, pero al soltar:
  // antes no se sabe si lo va a arrastrar. El segundo de un doble clic no cuenta.
  single  := (Sender <> nil) and (button = mbLeft) and (gcp = False) and (Shift * [ssCtrl, ssShift] = []) and
    ((lb_selection.Items.Count = 1) or (PrefabSelected > 0)) and objectexists(selipl, selitem);
  double_ := (GetTickCount64 - clicktime <= GetDoubleClickTime) and (Abs(X - clickpos.x) <= CLICK_SLACK) and
    (Abs(Y - clickpos.y) <= CLICK_SLACK);
  if button = mbLeft then
  begin
    clickpos  := Point(X, Y);
    clicktime := GetTickCount64;
  end;

  // Con los ejes visibles solo ellos mueven el objeto; un clic fuera elige otro.
  // Sender es nil cuando el clic lo simula la tecla INSERT.
  if (Sender <> nil) and axisready then
  begin
    if (button = mbLeft) and (gcp = False) then
      if Gizmo.BeginDrag(X, Y, axisrot[0], axisrot[1], axisrot[2]) then
      begin
        axisstart := axispos;
        axissaved := False;
        axisown   := False;
        SetLength(axisowns, Length(axisobjs));
        for i := 0 to High(axisobjs) do
        begin
          axisowns[i] := axisobjs[i].Location;
          // un prefab gira entero
          if PrefabOf(axisobjs[i].item.ipl, axisobjs[i].item.item) > 0 then
            with GetPose(PrefabOf(axisobjs[i].item.ipl, axisobjs[i].item.item)) do
            begin
              axisowns[i][0] := pos[0];
              axisowns[i][1] := pos[1];
              axisowns[i][2] := pos[2];
            end;
        end;
        SetLength(moving, Length(axisobjs));
        for i := 0 to High(axisobjs) do
          moving[i] := axisobjs[i].item;
        Snapper.SetFrame(Gizmo.Framed, Gizmo.Frame, axispos);
        Snapper.Start(moving, axispos);
        if single and not double_ then
          clickrepeat := ckHandle;
        if ssCtrl in Shift then
          clickrepeat := ckGroup;   // el eje tapa el objeto, que puede ser de un grupo
        exit;
      end;
    mousecontrol := False;
  end
  else
    // tampoco el objeto que se elige con este mismo clic
    mousecontrol := (Sender = nil) or (showaxis = False);

  if (Sender <> nil) and (button = mbLeft) and (gcp = False) then
  begin
    leftheld := True;
    if Shift * [ssShift, ssCtrl] = [ssShift, ssCtrl] then
    begin
      picked := pickobject(X, Y);
      if objectexists(loword(picked), hiword(picked)) and
        (PlacedName(city.IPL[loword(picked)].InstObjects[hiword(picked)].prefab) <> '') then
      begin
        mousecontrol := False;
        SelectPiece(loword(picked), hiword(picked));
        exit;
      end;
    end;
    if ssShift in Shift then
    begin
      mousecontrol := False;
      sweepbegin(X, Y);
      exit;
    end;
  end;
  MouseXVal    := X;
  MouseYVal    := Y;

  mouse3d := GetOpenGLPos(X, Y);

  if selipl <> 0 then
	begin

    MouseButton := 1;

		ObjV[0] := city.IPL[selipl].InstObjects[selitem].Location[0];
    ObjV[1] := city.IPL[selipl].InstObjects[selitem].Location[1];
    ObjV[2] := city.IPL[selipl].InstObjects[selitem].Location[2];

    if Button = mbMiddle then
      MoveMode := SCREEN_ZAXIS
    else
      MoveMode := SCREEN_XYPLANE;

    ScreenToWorldCoords(X, Y, ObjV, MoveMode, StartV);

{    oyea.Lines.Add(format('(%0.4f %0.4f %0.4f)' + #10 + #13 + '(%0.4f, %0.4f, %0.4f)' + #10 + #13 + '(%0.4f, %0.4f, %0.4f) E', [

ObjV[0],
ObjV[1],
ObjV[2],

city.IPL[selipl].InstObjects[selitem].Location[0],
city.IPL[selipl].InstObjects[selitem].Location[1],
city.IPL[selipl].InstObjects[selitem].Location[2],

StartV[0],
StartV[1],
StartV[2]

]
));}

  end;

  if single and cyclinghere(X, Y) then
    picked := MakeLong(selipl, selitem)   // sigue el de detras, aunque tape otro
  else
    picked := pickobject(X, Y);
  if picked = 0 then
    exit;
  if single and not double_ and samepick(picked) then
    clickrepeat := ckObject;

  // Ctrl sobre un objeto agrupado o de un prefab: entero
  if (Sender <> nil) and (ssCtrl in Shift) and pickgroup(picked) then
  begin
    mousecontrol := False;
    exit;
  end;

  selipl  := loword(picked);
	selitem := hiword(picked);

		if not (ssCtrl in Shift) then
			lb_selection.items.clear;

		stupidtext:= format('%d %d', [selipl, selitem]);

		if lb_selection.Items.indexof(stupidtext) = -1 then
			lb_selection.items.add(stupidtext)
		else
		begin
			// se ha quitado de la seleccion: el activo pasa a ser otro de ella
			lb_selection.items.Delete(lb_selection.Items.indexof(stupidtext));
			selipl  := 0;
			selitem := 0;
			if lb_selection.items.count > 0 then
			begin
				textparser.setworkspace(lb_selection.Items[lb_selection.items.count - 1]);
				selipl  := textparser.intindex(0);
				selitem := textparser.intindex(1);
			end;
		end;

  if lb_selection.items.count > 0 then
    refreshselectedobjectineditors();
  // si no se ha quitado, es la ultima linea
  if (Sender <> nil) and (lb_selection.Items.IndexOf(stupidtext) <> -1) then
  begin
    stupidtext := recentselected(lb_selection.Items.IndexOf(stupidtext));
    if stupidtext <> '' then
      ShowToast('Added to Recent: ' + stupidtext);
  end;

end;

procedure TGtaEditor.ThreadedTimer2Timer(Sender: TObject);
begin
  if pnl_addide.Visible = True then
    exit;

  UnloadUnneededModels(False);
end;

procedure TGtaEditor.FormShow(Sender: TObject);
var
  part: TRulerPart;
  old: TStringList;
	i: integer;
	TempDC: HDC;
	boxmin, boxmax: Tvector;
	reg: Tregistry;
begin

	Reg := TRegistry.Create;
	Reg.RootKey := HKEY_CURRENT_USER;
	Reg.OpenKey(editor_regkey, False);
	if Reg.ValueExists('autokeys') then
		mouseauto:= Reg.readbool('autokeys');

	Snapper.Mine := not Reg.ValueExists('snap_created') or Reg.readbool('snap_created');
	Snapper.Map  := not Reg.ValueExists('snap_map') or Reg.readbool('snap_map');

	Pivot.Around := not Reg.ValueExists('pivot_turn') or Reg.readbool('pivot_turn');
	WorkAxes.Slope := Reg.ValueExists('axes_slope') and Reg.readbool('axes_slope');

	Ruler.Mode   := rmMoving;
	if Reg.ValueExists('ruler') then
		Ruler.Mode := TRulerMode(EnsureRange(Reg.readinteger('ruler'), 0, Ord(High(TRulerMode))));
	Ruler.Magnet := not Reg.ValueExists('ruler_magnet') or Reg.readbool('ruler_magnet');
	// se guarda lo apagado, una parte por bit: todo lo demas, encendido
	Ruler.Parts  := RULER_SHOW + RULER_PULL;
	if Reg.ValueExists('ruler_off') then
		for part := Low(TRulerPart) to High(TRulerPart) do
			if Reg.readinteger('ruler_off') and (1 shl Ord(part)) <> 0 then
				Exclude(Ruler.Parts, part);

	if Reg.ValueExists('show_axis') then
		cb_axis.checked:= Reg.readbool('show_axis');
	if Reg.ValueExists('axis_follow') then
		cb_axisfollow.checked:= Reg.readbool('axis_follow');
	axischanged;
	if Reg.ValueExists('show_effects') then
		cb_effects.checked:= Reg.readbool('show_effects');
	if Reg.ValueExists('show_notes') then
		opt_tagnotes := Reg.readbool('show_notes');
	if Reg.ValueExists('show_static') then
		opt_tagstatic := Reg.readbool('show_static');
	if Reg.ValueExists('game_light') then
	begin
		opt_gamelight   := Reg.readbool('game_light');
		opt_prelightfix := Reg.readbool('prelight_fix');
		opt_weather     := Max(0, Reg.readinteger('game_weather'));
		opt_hour        := EnsureRange(Reg.readinteger('game_hour'), 0, 23);
		opt_inside      := not Reg.ValueExists('game_inside') or Reg.readbool('game_inside');
	end;
	if Reg.ValueExists('world_map') then
		opt_worldmap := TWorldMapStyle(EnsureRange(Reg.readinteger('world_map'), 0, Ord(High(TWorldMapStyle))));
	if Reg.ValueExists('place_view') then
		opt_placeview := Reg.readbool('place_view');
	if Reg.ValueExists('show_groups') then
		opt_showgroups := Reg.readbool('show_groups');
	if Reg.ValueExists('group_names') then
		opt_groupnames := TGroupNames(EnsureRange(Reg.readinteger('group_names'), 0, Ord(High(TGroupNames))));
	if Reg.ValueExists('show_hitbox') then
		opt_hitbox := THitboxMode(EnsureRange(Reg.readinteger('show_hitbox'), 0, Ord(High(THitboxMode))));
	if Reg.ValueExists('brush_objects') then
	begin
		Painter.ReadKinds(Reg.readstring('brush_objects'));
		Painter.Radius      := EnsureRange(Reg.readinteger('brush_size'), MIN_RADIUS, MAX_RADIUS);
		Painter.Strength    := EnsureRange(Reg.readinteger('brush_strength'), 1, 100);
		Painter.RandomTurn  := Reg.readbool('brush_turn');
		Painter.FollowSlope := Reg.readbool('brush_slope');
	end;
	if Reg.ValueExists('brush_keep') then
	begin
		Painter.KeepAdding := Reg.readbool('brush_keep');
		Painter.Rate       := EnsureRange(Reg.readinteger('brush_rate'), 1, MAX_RATE);
	end;
	if Reg.ValueExists('brush_group') and Reg.readbool('brush_group') then
		Painter.Group := NEW_GROUP;
	if Reg.ValueExists('path_settings') then
		PathMaker.ReadSettings(Reg.readstring('path_settings'));
	if Reg.ValueExists('raw_vehicle') then
		RawPlacer.Vehicle := EnsureRange(Reg.readinteger('raw_vehicle'), 400, 611);
	if Reg.ValueExists('autosave_minutes') then
		autosave_minutes := Max(0, Reg.readinteger('autosave_minutes'));
	if Reg.ValueExists('show_objanim') then
		cb_objanim.checked:= Reg.readbool('show_objanim');

	formoptions(Reg, False);

	if Reg.ValueExists('nudge_step') then
		nudgemp := StrToFloatDef(Reg.readstring('nudge_step'), nudgemp)
	else if Reg.ValueExists('nudge_power') then
		nudgemp := Reg.readinteger('nudge_power') / 1000; // de versiones anteriores
	if Reg.ValueExists('nudge_step_rotation') then
		nudgerotmp := StrToFloatDef(Reg.readstring('nudge_step_rotation'), nudgerotmp);

	Reg.CloseKey;

  // De fabrica es True. La vista la tapa entera, y la LCL llena un bufer del tamano de la mayor
  // ventana que lo use cada vez que dibuja cualquier control.
  DoubleBuffered := False;
  DarkTitle(Self);

	TempDC:= GetDC(GetDesktopWindow());
	i:= GetDeviceCaps(TempDC, BITSPIXEL);

	if i <> 32 then begin
		showmessage('Change desktop color depth to 32 bits. Your current settings are: ' + inttostr(i) + ' bits. (THAT IS NOT ENOUGH POWER FOR MAP EDITOR!)');
		halt;
	end;

{
  nworld:= NewtonCreate(nil, nil);

  boxmin := geometry.VectorMake(-99999999, -99999999, -99999999);
  boxmax := geometry.VectorMake(99999999, 99999999, 99999999);
  NewtonSetWorldSize(nworld, @boxmin, @boxmax);
}

  // convert old formats.

  if fileexists(ChangeFileExt(application.exename, '_prefabs')) = True then
  begin
    old := TStringList.Create;
    old.loadfromfile(ChangeFileExt(application.exename, '_prefabs'));

    for i := old.Count - 1 downto 1 do
    begin
      if i mod 2 <> 1 then
        continue;
      old[i - 1] := old[i - 1] + '%' + old[i];
      old.Delete(i);
    end;

    old.savetofile(ChangeFileExt(application.exename, '_objects'));
    deletefile(ChangeFileExt(application.exename, '_prefabs'));
    old.Free;
  end;

  if fileexists(ChangeFileExt(application.exename, '_objects')) = True then
  begin
    // un ID por linea; en la antigua lista de objetos era 'nombre%ID'
    recents.loadfromfile(ChangeFileExt(application.exename, '_objects'));
    for i := recents.Count - 1 downto 0 do
    begin
      recents[i] := copy(recents[i], LastDelimiter('%', recents[i]) + 1, 20);
      if StrToIntDef(recents[i], -1) < 0 then
        recents.Delete(i);
    end;
  end;

  if startshown = False then
    Application.QueueAsyncCall(startup, 0);
  startshown := True;

end;


procedure TGtaEditor.GlPanelDblClick(Sender: TObject);
var
  pt: TPoint;
begin
  if inmenu or starting or Painter.Active or PathMaker.TakesClicks or AxisPicker.Active then
    exit;
  GetCursorPos(pt);
  pt := GlPanel.ScreenToClient(pt);
  if GroupsButtonAt(pt.x, pt.y) then
    exit;
  if GroupAt(pt.x, pt.y) > 0 then
  begin
    if wnd_group = nil then
      wnd_group := Twnd_group.Create(Self);
    wnd_group.Open(GroupAt(pt.x, pt.y));
    exit;
  end;
  // El primer clic hace aparecer los ejes bajo el puntero: pulsarlos tambien vale,
  // salvo que se este moviendo el objeto a tirones cortos.
  if clickmoved or (HintAt(pt.x, pt.y) >= 0) then
    exit;
  if objectexists(selipl, selitem) = False then
    exit;
  if GetKeyState(VK_SHIFT) < 0 then   // es de selectsametype
    exit;
  if GetKeyState(VK_CONTROL) < 0 then   // dos Ctrl+clic seguidos: ver ToggleGroupsOf
    exit;
  // el primero de los dos clics habia pasado a lo de detras: se queria el de antes
  if (cyclefrom <> 0) and (GetTickCount64 - cycletime <= GetDoubleClickTime) and
    objectexists(loword(cyclefrom), hiword(cyclefrom)) then
    selectonly(cyclefrom);
  cyclefrom := 0;
  closepanels(wnd_info);
  wnd_info.Open;
  refreshselectedobjectineditors;
end;

// ---- Menu ----

procedure TGtaEditor.btn_menuClick(Sender: TObject);
begin
  if inmenu then
    wnd_main.HidePanel
  else
  begin
    closepanels(wnd_main);
    wnd_main.Open;
  end;
end;

procedure TGtaEditor.btn_mapoptionsClick(Sender: TObject);
begin
  if inmenu = False then
    closepanels(wnd_main);
  wnd_main.ShowSub(0);
end;

// Al terminar algo que cambia de mapa: se sale del menu para verlo. Si no se ha hecho, se
// queda en el, o vuelve si se cerro para cargar el juego.
procedure TGtaEditor.leavemenu(done: boolean);
begin
  if done then
    wnd_main.HidePanel
  else if (inmenu = False) and (gamemissing = False) then
    wnd_main.Open;
end;

// Con el menu abierto, o uno de sus paneles, la vista queda oscurecida y sin usar.
function TGtaEditor.inmenu: boolean;
begin
  Result := wnd_main.Visible;
end;

procedure TGtaEditor.placemenubutton;
var
  corner: TPoint;
begin
  corner := ScreenToClient(GlPanel.ClientToScreen(Point(0, 0)));
  btn_menu.SetBounds(corner.x + OVERLAY_GAP, corner.y + OVERLAY_GAP, 74, MENU_H);
  btn_axes.SetBounds(btn_menu.Left + btn_menu.Width + 6, btn_menu.Top, 96, MENU_H);
  btn_count.SetBounds(btn_axes.Left + btn_axes.Width + 6, btn_menu.Top, btn_count.Width, MENU_H);
  pivotmark.SetBounds(btn_count.Left + btn_count.Width + 6, btn_menu.Top, 66, MENU_H);
end;

function TGtaEditor.canchangemap: boolean;
begin
  Result := not worldloading;
end;

function TGtaEditor.hasopenmap: boolean;
begin
  Result := maploaded and mapopen;
end;

// El menu y los paneles que existen desde el principio.
procedure TGtaEditor.createmenus;
begin
  dimmer := TMotion.Create;
  Panel5.Visible := False;   // la barra de arriba; solo guarda botones que ya no se usan
  btn_menu := TDarkButton.Make(Self, #$E2#$89#$A1 + '  Menu', 0, 0, 74, MENU_H, btn_menuClick);   // tres rayas
  btn_menu.TabStop := False;
  btn_menu.Visible := False;
  btn_update := TDarkButton.Make(Self, '', 0, 0, 200, MENU_H, btn_updateClick);
  btn_update.TabStop := False;
  btn_update.Primary := True;
  btn_update.Visible := False;
  btn_axes := TDarkButton.Make(Self, 'Axes: map', 0, 0, 96, MENU_H, btn_axesClick);
  btn_axes.TabStop  := False;
  btn_axes.ShowHint := True;
  btn_axes.Visible  := False;
  btn_count := TDarkButton.Make(Self, '', 0, 0, 130, MENU_H, btn_countClick);
  btn_count.TabStop  := False;
  btn_count.ShowHint := True;
  btn_count.Hint     := 'Objects created, and objects of the game removed. Click to see the ones you placed';
  btn_count.Visible  := False;
  pivotmark := TOverlayText.Create(Self);
  pivotmark.Cursor  := crHandPoint;
  pivotmark.OnClick := pivotmarkClick;
  pivotmark.Parent    := Self;
  pivotmark.NameColor := PIVOT_COLOR;
  pivotmark.Show_(#$E2#$97#$8F, 'Pivot');   // un punto
  pivotmark.ShowHint  := True;
  pivotmark.Visible   := False;
  hiddenmark := TOverlayText.Create(Self);
  hiddenmark.Cursor  := crHandPoint;
  hiddenmark.OnClick := hiddenmarkClick;
  hiddenmark.Parent    := Self;
  hiddenmark.NameColor := HIDDEN_COLOR;
  hiddenmark.ShowHint  := True;
  hiddenmark.Visible   := False;

  LoadHotkeys;
  Tutorial.Load;
  wnd_main := Twnd_main.Create(Self);   // en el orden de Twnd_main.ShowSub
  wnd_main.AddItem('Map Options', hkMapOptions, btn_mapoptionsClick, nil);
  wnd_main.AddItem('Editor Options', hkEditorOptions, btn_editoroptionsClick, nil);
  wnd_main.AddItem('Controls', hkNone, btn_sosClick, nil);

  wnd_menu := Twnd_menu.Create(Self);
  wnd_menu.AddItem('Create Map...', hkNone, mi_createmapClick, canchangemap);
  wnd_menu.AddItem('Load Map...', hkNone, mi_loadmapClick, canchangemap);
  wnd_menu.AddItem('Save Map', hkSave, mi_savemapClick, hasopenmap);
  wnd_menu.AddItem('Import Map...', hkNone, mi_importmapClick, canchangemap);
  wnd_menu.AddItem('Import Paste', hkNone, mi_importpasteClick, canchangemap);
  wnd_menu.AddItem('Export Map...', hkExport, mi_exportmapClick, hasopenmap);
  wnd_menu.AddItem('Delete Map', hkNone, mi_deletemapClick, hasopenmap);
  wnd_menu.AddLine;
  wnd_menu.AddItem('Map Settings...', hkNone, mi_mapsettingsClick, hasopenmap);
  wnd_menu.AddItem('Show Code', hkNone, mi_showcodeClick, hasopenmap);

  wnd_controls := Twnd_controls.Create(Self);
  wnd_log      := Twnd_log.Create(Self);
  logger       := wnd_log.Memo;
  wnd_showcode := Twnd_showcode.Create(Self);
  wnd_info     := Twnd_info.Create(Self);
  texturegallery := wnd_info.Gallery;
  loadcard     := TLoadingCard.Create(Self);

  Application.HintColor := OVERLAY_FIELD;
  Screen.HintFont.Color := OVERLAY_TEXT;
end;

procedure TGtaEditor.btn_editoroptionsClick(Sender: TObject);
begin
  if inmenu = False then
    closepanels(wnd_main);
  wnd_main.ShowSub(1);
end;

procedure TGtaEditor.cameraiconClick(Sender: TObject);
begin
  if wnd_camera = nil then
    wnd_camera := Twnd_camera.Create(Self);
  closepanels(wnd_camera);
  if wnd_camera.Visible then
    wnd_camera.HidePanel
  else
    wnd_camera.Open;
end;

procedure TGtaEditor.brushiconClick(Sender: TObject);
begin
  if wnd_brush = nil then
    wnd_brush := Twnd_brush.Create(Self);
  closepanels(wnd_brush);
  if wnd_brush.Visible then
    wnd_brush.HidePanel
  else
    wnd_brush.Open;
end;

procedure TGtaEditor.pathiconClick(Sender: TObject);
begin
  if wnd_path = nil then
    wnd_path := Twnd_path.Create(Self);
  closepanels(wnd_path);
  if wnd_path.Visible then
    wnd_path.HidePanel
  else
    wnd_path.Open;
end;

procedure TGtaEditor.axisiconClick(Sender: TObject);
begin
  if wnd_object = nil then
    wnd_object := Twnd_object.Create(Self);
  closepanels(wnd_object);
  if wnd_object.Visible then
    wnd_object.HidePanel
  else
    wnd_object.Open;
end;

procedure TGtaEditor.cariconClick(Sender: TObject);
begin
  if wnd_carcolors = nil then
    wnd_carcolors := Twnd_carcolors.Create(Self);
  closepanels(wnd_carcolors);
  if wnd_carcolors.Visible then
    wnd_carcolors.HidePanel
  else
    wnd_carcolors.Open;
end;

// El cuadro y el panel del objeto solo estan cuando hay algo seleccionado; el icono y
// el panel del coche, cuando es un vehiculo.
procedure TGtaEditor.updateicons;
var
  selected, anything: boolean;
begin
  selected := (lb_selection.Items.Count > 0) and objectexists(selipl, selitem);
  if (wnd_object <> nil) and wnd_object.Visible then
    if selected then
      wnd_object.Sync
    else
      wnd_object.HidePanel;

  anything := selected;
  selected := selected and vehicleselected and (inmenu = False);
  showcorners;
  showupdate;
  if caricon.Visible <> selected then
    caricon.Visible := selected;
  if (wnd_carcolors <> nil) and wnd_carcolors.Visible then
    if selected then
      wnd_carcolors.Sync
    else
      wnd_carcolors.HidePanel;

  wnd_main.Sync;
  if wnd_materials <> nil then
    wnd_materials.Sync;
  if wnd_objtools = nil then
    wnd_objtools := Twnd_objtools.Create(Self);
  wnd_objtools.Sync(anything and (inmenu = False));
  if (wnd_objnote <> nil) and wnd_objnote.Visible then
    if anything then
      wnd_objnote.Sync
    else
      wnd_objnote.HidePanel;
  if (wnd_objprops <> nil) and wnd_objprops.Visible then
    if anything then
      wnd_objprops.Sync
    else
      wnd_objprops.HidePanel;
  if (wnd_newprefab <> nil) and wnd_newprefab.Visible then
    if anything then
      wnd_newprefab.Sync
    else
      wnd_newprefab.HidePanel;
  if (wnd_ingroups <> nil) and wnd_ingroups.Visible then
    if anything then
      wnd_ingroups.Sync
    else
      wnd_ingroups.HidePanel;
  if (wnd_group <> nil) and wnd_group.Visible then
    wnd_group.Sync;
  if wnd_axes <> nil then
    wnd_axes.Sync;
  if (wnd_brush <> nil) and wnd_brush.Visible then
    wnd_brush.Sync;
  if wnd_brushobject <> nil then
    wnd_brushobject.Sync;
  if (wnd_path <> nil) and wnd_path.Visible then
    wnd_path.Sync;
  if (wnd_savedbrushes <> nil) and wnd_savedbrushes.Visible then
    wnd_savedbrushes.Sync;
end;

procedure TGtaEditor.axischanged;
begin
  showaxis := cb_axis.Checked;
  AxisSpot.Follow := cb_axisfollow.Checked;
  Gizmo.ShowPivot := AxisSpot.Follow;   // sin deslizarse, los ejes ya estan ahi
  Gizmo.EndDrag;
  Gizmo.Hot := ghNone;
end;

// Teclas 1 a 5: que hace arrastrar un objeto cuando no se ven los ejes.
procedure TGtaEditor.setmousemode(mode: integer);
const
  NAMES: array[0..4] of string = ('move on the ground', 'move up and down', 'turn', 'tilt', 'automatic');
begin
  mouseauto := mode = 4;
  if mouseauto then
    mousemode := 0
  else
    mousemode := mode;
  if showaxis then
    ShowToast('Mouse modes need Toggle Axis off')
  else
    ShowToast('Mouse mode: ' + NAMES[mode]);
end;

function TGtaEditor.objectexists(ipl, item: integer): boolean;
begin
  Result := (city <> nil) and (ipl > 0) and (ipl <= high(city.IPL)) and (item >= 0) and
    (item <= high(city.IPL[ipl].InstObjects)) and (city.IPL[ipl].InstObjects[item].deleted = False);
end;

// Los TXD en los que se buscan las texturas de un modelo. Hay que liberar la lista.
function TGtaEditor.modeltextures(model: TComponent): TList;
var
  i: integer;
  unit3d: TDFFUnit;
begin
  unit3d := model as TDFFUnit;
  Result := TList.Create;
  if unit3d.txdref <> -1 then
    Result.Add((GtaObject.Components[unit3d.txdref] as TTxdUnit).texture);
  Result.Add((GtaObject.Components[vehicletxd] as TTxdUnit).texture);
  if city.globaltextures <> nil then
    for i := 0 to city.globaltextures.Count - 1 do
      Result.Add(TTxdUnit(city.globaltextures[i]).texture);
end;

procedure TGtaEditor.changeobjectid(ipl, item, id: integer);
begin
  if (city.IPL[ipl].InstObjects[item].added = False) or (city.IPL[ipl].InstObjects[item].id = id) then
    exit;
  if (id = SKIN_ID) or (IsRawPos(city.IPL[ipl].InstObjects[item]) and
    not (city.IPL[ipl].InstObjects[item].rawcar and IsVehicleId(id))) then
  begin
    ShowToast('A raw position is not an object');
    exit;
  end;
  if PrefabOf(ipl, item) > 0 then
  begin
    ShowToast('Unpack the prefab to change its objects');
    exit;
  end;
  makeundogroup;
  makeundo(ipl, item, 1, 'edited');
  city.IPL[ipl].InstObjects[item].id := id;
  city.IPL[ipl].InstObjects[item].LoadedModelIndex := -1; // se carga solo
  makeundogroup;
  if (ipl = selipl) and (item = selitem) then
    refreshselectedobjectineditors;
end;

// Cambia todo lo seleccionado por otro objeto, en el mismo sitio y con el mismo giro.
// Los creados conservan sus texturas. Los del mapa no admiten otro modelo: se borran
// y se crea uno en su lugar.
procedure TGtaEditor.swapselection(id: integer);
var
  i, ipl, item, first, count: integer;
  mine, fromgame: TStringList;
  objects: TCopiedObjects;
begin
  if PrefabPicked then
  begin
    ShowToast('Unpack the prefab to swap its objects');
    exit;
  end;
  count    := 0;
  mine     := TStringList.Create;
  fromgame := TStringList.Create;
  makeundogroup;
  undohold := True;
  try
    for i := 0 to lb_selection.Items.Count - 1 do
    begin
      textparser.setworkspace(lb_selection.Items[i]);
      ipl  := textparser.intindex(0);
      item := textparser.intindex(1);
      if objectexists(ipl, item) = False then
        continue;
      // una posicion guardada de vehiculo solo se cambia por otro vehiculo
      if IsRawPos(city.IPL[ipl].InstObjects[item]) and
        not (city.IPL[ipl].InstObjects[item].rawcar and IsVehicleId(id)) then
        continue;
      if city.IPL[ipl].InstObjects[item].id = id then
      begin
        mine.Add(lb_selection.Items[i]);   // ya lo es: solo sigue seleccionado
        continue;
      end;
      Inc(count);
      if city.IPL[ipl].InstObjects[item].added = False then
      begin
        fromgame.Add(lb_selection.Items[i]);
        continue;
      end;
      makeundo(ipl, item, 1, 'edited');
      city.IPL[ipl].InstObjects[item].id := id;
      city.IPL[ipl].InstObjects[item].LoadedModelIndex := -1; // se carga solo
      mine.Add(lb_selection.Items[i]);
    end;

    if count = 0 then
    begin
      if mine.Count > 0 then
        ShowToast('It is already that object')
      else
        ShowToast('Select the objects to swap first');
      exit;
    end;

    if fromgame.Count > 0 then
    begin
      lb_selection.Items.Assign(fromgame);
      objects := copyselection;
      for i := 0 to High(objects) do
      begin
        objects[i].id    := id;
        objects[i].model := -1;
      end;
      deleteselection;
      ipl   := high(city.IPL);
      first := Length(city.IPL[ipl].InstObjects);
      pasteobjects(objects, False);
      for i := first to High(city.IPL[ipl].InstObjects) do
        mine.Add(format('%d %d', [ipl, i]));
    end;

    lb_selection.Items.Assign(mine);
    textparser.setworkspace(mine[mine.Count - 1]);
    selipl  := textparser.intindex(0);
    selitem := textparser.intindex(1);
  finally
    undohold := False;
    makeundogroup;
    fromgame.Free;
    mine.Free;
  end;

  mapedited;
  addrecent(id);
  saveeditorinfo;
  refreshselectedobjectineditors;
  if count = 1 then
    ShowToast('Swapped for ' + selectionname(1, id))
  else
    ShowToast(format('Swapped %d objects for %s', [count, selectionname(1, id)]));
end;

// Mueve (unidades) y gira sobre si mismos (grados) los objetos seleccionados; un prefab, entero.
procedure TGtaEditor.nudgeselection(dx, dy, dz, turnx, turny, turnz: single);
var
  i, ipl, item, last: integer;
  pose: TPose;
begin
  last := 0;
  makeundogroup;
  for i := 0 to lb_selection.Items.Count - 1 do
  begin
    textparser.setworkspace(lb_selection.Items[i]);
    ipl  := textparser.intindex(0);
    item := textparser.intindex(1);
    if (objectexists(ipl, item) = False) or (city.IPL[ipl].InstObjects[item].added = False) then
      continue;
    makeundo(ipl, item, 1, 'edited');
    with city.IPL[ipl].InstObjects[item] do
    begin
      Location[0] := Location[0] + dx;
      Location[1] := Location[1] + dy;
      Location[2] := Location[2] + dz;
      if (PrefabOf(ipl, item) = 0) and ((turnx <> 0) or (turny <> 0) or (turnz <> 0)) then
        SetGTARotation(clamp360(rux + turnx), clamp360(ruy + turny), clamp360(ruz + turnz));
    end;
  end;
  // despues, cuando ya estan todas sus piezas en su sitio
  if (turnx <> 0) or (turny <> 0) or (turnz <> 0) then
    for i := 0 to lb_selection.Items.Count - 1 do
    begin
      textparser.setworkspace(lb_selection.Items[i]);
      ipl  := textparser.intindex(0);
      item := textparser.intindex(1);
      if (objectexists(ipl, item) = False) or (PrefabOf(ipl, item) = last) then
        continue;
      last := PrefabOf(ipl, item);
      if last = 0 then
        continue;
      pose := GetPose(last);
      pose.rot[0] := clamp360(pose.rot[0] + turnx);
      pose.rot[1] := clamp360(pose.rot[1] + turny);
      pose.rot[2] := clamp360(pose.rot[2] + turnz);
      SetPose(last, pose);
    end;
  makeundogroup;
  if objectexists(selipl, selitem) then
    updateeditorfromipl;
end;

// Pone el objeto activo como pivote, o quita el que haya.
procedure TGtaEditor.switchpivot(remove: boolean);
begin
  if remove then
  begin
    if Pivot.Active then
      ShowToast('Pivot removed');
    Pivot.Clear;
  end
  else if objectexists(selipl, selitem) = False then
    ShowToast('Select the object to use as pivot first')
  else
  begin
    Pivot.Put(selipl, selitem);
    ShowToast('Pivot: ' + Pivot.Name + '. The axes follow it');
  end;
end;

// Pone los ejes de trabajo con ese giro. Quita el pivote: si no, seguirian mandando los suyos.
procedure TGtaEditor.setaxes(x, y, z: double);
begin
  Pivot.Clear;
  WorkAxes.SetAngles(x, y, z);
end;

// De los ejes de trabajo a los del mapa, o al reves. Sin haberlos elegido, abre su panel.
// Desde las opciones o con su tecla; se guarda.
procedure TGtaEditor.setfullscreen(on_: boolean);
begin
  if on_ = FullScreen.Active then
    exit;
  FullScreen.Active := on_;
  if on_ and (HotkeyText(hkFullScreen) <> '') then
    ShowToast('Full screen. ' + HotkeyText(hkFullScreen) + ' leaves it');
  if (wnd_options <> nil) and wnd_main.Visible then
    wnd_options.ShowValues;
  saveeditorinfo;
end;

procedure TGtaEditor.switchaxes;
begin
  if WorkAxes.Active and (Pivot.Active = False) then
  begin
    WorkAxes.Active := False;
    ShowToast('Axes of the map');
  end
  else if WorkAxes.Active or WorkAxes.Chosen then
  begin
    setaxes(WorkAxes.Angle(0), WorkAxes.Angle(1), WorkAxes.Angle(2));
    ShowToast('Axes at ' + WorkAxes.Name);
  end
  else
    btn_axesClick(nil);
end;

// Lo que dice btn_count. Recorre todo el mapa, asi que no se hace en cada imagen.
procedure TGtaEditor.countobjects;
const
  EVERY = 300;   // milisegundos
  PAD   = 12;
var
  L, i, created, removed: integer;
  text: string;
begin
  if GetTickCount64 - counttime < EVERY then
    exit;
  counttime := GetTickCount64;
  created := 0;
  removed := 0;
  if city <> nil then
    for L := 0 to High(city.IPL) do
      for i := 0 to High(city.IPL[L].InstObjects) do
        with city.IPL[L].InstObjects[i] do
          if added then
          begin
            if (deleted = False) and (IsRawPos(city.IPL[L].InstObjects[i]) = False) then
              Inc(created);
          end
          else if deleted then
            Inc(removed);
  text := Format('Obj(s): %d  Rem(s): %d', [created, removed]);
  if btn_count.Caption = text then
    exit;
  btn_count.Caption     := text;
  btn_count.Canvas.Font := btn_count.Font;
  btn_count.Width       := btn_count.Canvas.TextWidth(text) + 2 * PAD;
  placemenubutton;
end;

procedure TGtaEditor.btn_countClick(Sender: TObject);
begin
  if wnd_objfinder = nil then
    wnd_objfinder := Twnd_objfinder.Create(Self);
  wnd_objfinder.TogglePlaced;
end;

procedure TGtaEditor.pivotmarkClick(Sender: TObject);
begin
  Pivot.GoThere;
end;

procedure TGtaEditor.btn_axesClick(Sender: TObject);
begin
  if wnd_axes = nil then
    wnd_axes := Twnd_axes.Create(Self);
  closepanels(wnd_axes);
  if wnd_axes.Visible then
    wnd_axes.HidePanel
  else
    wnd_axes.Open;
end;

// Lo que hace cada una de TURN_KEYS; tambien los botones de "Object options".
procedure TGtaEditor.turnbykey(hk: THotkey);
const
  AXES: array[0..2] of integer = (2, 0, 1);
var
  i: integer;
begin
  i := Ord(hk) - Ord(hkTurnLeft);
  if odd(i) then
    turnselection(-90, AXES[i div 2])
  else
    turnselection(90, AXES[i div 2]);
end;

// Gira lo seleccionado, en grados, sobre un eje del mapa, de trabajo o del pivote (around: 0 X, 1 Y, 2 Z),
// como los anillos; varios objetos, juntos alrededor de su centro, que es el de los ejes.
procedure TGtaEditor.turnselection(angle: integer; around: integer);
var
  i, n, k, u, v, ipl, item: integer;
  s, c, along: double;
  center, rel: array[0..2] of double;
  turned: array of TINST;
  axis: TVec;
  rx, ry, rz: single;

  function Clean(value: single): single;   // 89.99999 es 90
  begin
    Result := clamp360(Round(value * 1E4) / 1E4);
  end;

  // Si solo hay posiciones guardadas, que no se inclinan.
  function OnlyRaw: boolean;
  var
    i, ipl, item: integer;
  begin
    Result := False;
    for i := 0 to lb_selection.Items.Count - 1 do
    begin
      textparser.setworkspace(lb_selection.Items[i]);
      ipl  := textparser.intindex(0);
      item := textparser.intindex(1);
      if objectexists(ipl, item) = False then
        continue;
      Result := IsRawPos(city.IPL[ipl].InstObjects[item]);
      if Result = False then
        exit;
    end;
  end;

begin
  // los otros dos ejes, los que cambian de sitio
  u := (around + 1) mod 3;
  v := (around + 2) mod 3;
  if (around <> 2) and OnlyRaw then
  begin
    ShowToast('A raw position only turns on Z');
    exit;
  end;
  SetLength(turned, lb_selection.Items.Count);
  n := 0;
  for k := 0 to 2 do
  begin
    center[k] := 0;
    axis[k]   := Ord(k = around);
  end;
  if FrameActive then
    axis := FrameAxes[around];
  makeundogroup;
  for i := 0 to lb_selection.Items.Count - 1 do
  begin
    textparser.setworkspace(lb_selection.Items[i]);
    ipl  := textparser.intindex(0);
    item := textparser.intindex(1);
    if (objectexists(ipl, item) = False) or (city.IPL[ipl].InstObjects[item].added = False) then
      continue;
    makeundo(ipl, item, 1, 'edited');
    turned[n] := city.IPL[ipl].InstObjects[item];
    for k := 0 to 2 do
      center[k] := center[k] + turned[n].Location[k];
    Inc(n);
  end;

  // exactos en los multiplos de 90: el grupo no se deforma
  s := Round(Sin(DegToRad(angle)) * 1E9) / 1E9;
  c := Round(Cos(DegToRad(angle)) * 1E9) / 1E9;
  for k := 0 to 2 do
    if n > 0 then
      center[k] := center[k] / n;
  if Pivot.Active and Pivot.Around then
    for k := 0 to 2 do
      center[k] := Pivot.Place[k];
  for i := 0 to n - 1 do
    with turned[i] do
    begin
      if FrameActive then
      begin
        if (n > 1) or (Pivot.Active and Pivot.Around) then
        begin
          for k := 0 to 2 do
            rel[k] := Location[k] - center[k];
          along := rel[0] * axis[0] + rel[1] * axis[1] + rel[2] * axis[2];
          for k := 0 to 2 do
            Location[k] := center[k] + rel[k] * c + axis[k] * along * (1 - c) +
              (axis[(k + 1) mod 3] * rel[(k + 2) mod 3] - axis[(k + 2) mod 3] * rel[(k + 1) mod 3]) * s;
        end;
      end
      else if n > 1 then
      begin
        for k := 0 to 2 do
          rel[k] := Location[k] - center[k];
        Location[u] := center[u] + rel[u] * c - rel[v] * s;
        Location[v] := center[v] + rel[u] * s + rel[v] * c;
      end;
      if (around = 2) and (axis[2] = 1) then
        SetGTARotation(rux, ruy, clamp360(ruz + angle))
      else if IsRawPos(turned[i]) = False then   // esas van con las demas, pero siguen de pie
      begin
        TurnAngles(rux, ruy, ruz, axis, DegToRad(angle), rx, ry, rz);
        SetGTARotation(Clean(rx), Clean(ry), Clean(rz));
      end;
    end;
  makeundogroup;
  if objectexists(selipl, selitem) then
    updateeditorfromipl;
end;

// Lo que se ve en el centro de la vista sin contar esos objetos. False si no hay nada, o si la
// tarjeta grafica no deja saberlo.
function TGtaEditor.seenahead(const without: array of TMapItem; out place: TVector3f): boolean;
const
  // tres puntos, y vale el mas bajo, por si un cable o un poste cruza el centro
  ASIDE: array[0..2] of integer = (0, -25, 25);
var
  i, x, y: integer;
  p: TVector3f;
begin
  Result := False;
  if IdView.Start = False then
    exit;
  SetLength(pickskip, length(without));
  for i := 0 to high(without) do
    pickskip[i] := MakeLong(without[i].ipl, without[i].item);
  is_picking := True;
  try
    gldraw;
  finally
    is_picking := False;
    IdView.Stop;
    pickskip := nil;
  end;
  for i := 0 to 2 do
  begin
    x := GlPanel.Width div 2 + ASIDE[i];
    y := GlPanel.Height div 2 + ASIDE[i];
    if IdView.At(x, y) = 0 then
      continue;
    p := GetOpenGLPos(x, y);
    if (Result = False) or (p[2] < place[2]) then
      place := p;
    Result := True;
  end;
end;

// Oculta lo seleccionado para trabajar con lo que tapa: no se ve ni se puede elegir, y nada
// se pega a ello, pero sigue en el mapa y se guarda y exporta como siempre. Lo que es de un
// grupo o un prefab se sigue moviendo con el. Dura hasta showhidden o hasta cerrar el mapa.
procedure TGtaEditor.hideselection;
var
  i, ipl, item, id: integer;
  text: string;
begin
  forgetnearby;
  if (lb_selection.Items.Count = 0) or Gizmo.Dragging then
    exit;
  id   := 0;
  text := '';
  for i := 0 to lb_selection.Items.Count - 1 do
  begin
    textparser.setworkspace(lb_selection.Items[i]);
    ipl  := textparser.intindex(0);
    item := textparser.intindex(1);
    if objectexists(ipl, item) = False then
      continue;
    id := city.IPL[ipl].InstObjects[item].id;
    city.IPL[ipl].InstObjects[item].unseen := True;
    if city.IPL[ipl].InstObjects[item].lod <> -1 then   // si no, de lejos volveria a verse
      city.IPL[ipl].InstObjects[city.IPL[ipl].InstObjects[item].lod].unseen := True;
  end;
  text := selectionname(lb_selection.Items.Count, id);
  lb_selection.Items.Clear;
  selipl  := 0;
  selitem := 0;
  if HotkeyText(hkUnhide) <> '' then
    ShowToast('Hidden ' + text + '. ' + HotkeyText(hkUnhide) + ' shows it again')
  else
    ShowToast('Hidden ' + text);
end;

procedure TGtaEditor.showhidden;
var
  L, i, count: integer;
begin
  forgetnearby;
  count := 0;
  for L := 0 to high(city.IPL) do
    for i := 0 to high(city.IPL[L].InstObjects) do
      with city.IPL[L].InstObjects[i] do
      begin
        if unseen and (deleted = False) and (lodobject = False) then
          Inc(count);
        unseen := False;
      end;
  hiddencount := 0;
  if count = 0 then
    ShowToast('Nothing is hidden')
  else if count = 1 then
    ShowToast('1 object shown again')
  else
    ShowToast(format('%d objects shown again', [count]));
end;

procedure TGtaEditor.hiddenmarkClick(Sender: TObject);
begin
  showhidden;
end;

// Trae lo seleccionado delante de la camara, todo junto y sin girarlo: su centro queda donde
// se mira, a una distancia a la que se vea entero, como lo que crea el Object Finder. Si ahi
// quedaria bajo el suelo se apoya en el, y si hay una pared se queda delante de ella.
procedure TGtaEditor.bringselection;
const
  LEVEL   = -0.2;   // mirando mas abajo que esto se ve el suelo
  NEAREST = 3;      // metros; mas cerca no se veria
var
  i, k, n, ipl, item: integer;
  mine: array of TMapItem;
  center, reach, lo, hi, dir, target: TVec;
  half: TAxes;
  ahead: TVector3f;
  len, radius, away, flat, needed: double;

  // Como BoxOf, con su colision: de lejos el modelo no esta cargado.
  procedure CollisionBox(inst: TINST);
  var
    j, k: integer;
    axes: TAxes;
    low, high_: TVec;
  begin
    for k := 0 to 2 do
    begin
      center[k] := inst.Location[k];
      low[k]    := -2;   // no se sabe
      high_[k]  := 2;
    end;
    if (inst.id >= 0) and (inst.id <= high(city.idemapping)) and (city.idemapping[inst.id] <> nil) then
      with (city.idemapping[inst.id] as TIDEinforecord).collbounds do
        if radius > 0 then
          for k := 0 to 2 do
          begin
            low[k]   := min[k];
            high_[k] := max[k];
          end;
    axes := InstAxes(inst);
    for j := 0 to 2 do
      for k := 0 to 2 do
      begin
        center[k]  := center[k] + axes[j][k] * (low[j] + high_[j]) / 2;
        half[j][k] := axes[j][k] * (high_[j] - low[j]) / 2;
      end;
  end;

begin
  SetLength(mine, lb_selection.Items.Count);
  n := 0;
  for i := 0 to lb_selection.Items.Count - 1 do
  begin
    textparser.setworkspace(lb_selection.Items[i]);
    ipl  := textparser.intindex(0);
    item := textparser.intindex(1);
    if (objectexists(ipl, item) = False) or (city.IPL[ipl].InstObjects[item].added = False) then
      continue;
    mine[n].ipl  := ipl;
    mine[n].item := item;
    Inc(n);
  end;
  SetLength(mine, n);
  if n = 0 then
  begin
    ShowToast('Only objects you placed can be moved');
    exit;
  end;

  // la caja recta que lo contiene todo
  for i := 0 to n - 1 do
  begin
    if AxisSpot.BoxOf([mine[i]], center, half, True) = False then
      CollisionBox(city.IPL[mine[i].ipl].InstObjects[mine[i].item]);
    for k := 0 to 2 do
      reach[k] := abs(half[0][k]) + abs(half[1][k]) + abs(half[2][k]);
    for k := 0 to 2 do
    begin
      if (i = 0) or (center[k] - reach[k] < lo[k]) then
        lo[k] := center[k] - reach[k];
      if (i = 0) or (center[k] + reach[k] > hi[k]) then
        hi[k] := center[k] + reach[k];
    end;
  end;
  radius := 0;
  for k := 0 to 2 do
  begin
    center[k] := (lo[k] + hi[k]) / 2;
    radius    := radius + sqr((hi[k] - lo[k]) / 2);
  end;
  radius := sqrt(radius);

  len := 0;
  for k := 0 to 2 do
  begin
    dir[k] := Camera.View[k] - Camera.Position[k];
    len    := len + sqr(dir[k]);
  end;
  len  := Max(0.0001, sqrt(len));
  away := EnsureRange(radius * 3, 5, 250);
  for k := 0 to 2 do
  begin
    dir[k]    := dir[k] / len;
    target[k] := Camera.Position[k] + dir[k] * away;
  end;

  if seenahead(mine, ahead) then
    if dir[2] > LEVEL then
    begin  // de frente: lo que se ve es una pared
      len := sqrt(sqr(ahead[0] - Camera.Position[0]) + sqr(ahead[1] - Camera.Position[1]) + sqr(ahead[2] - Camera.Position[2]));
      if len - radius < away then
        for k := 0 to 2 do
          target[k] := Camera.Position[k] + dir[k] * Max(NEAREST, len - radius);
    end
    else if target[2] - (hi[2] - lo[2]) / 2 < ahead[2] then
    begin  // hacia abajo: es el suelo
      for k := 0 to 1 do
        target[k] := ahead[k];
      target[2] := ahead[2] + (hi[2] - lo[2]) / 2;
      // algo grande no debe dejar la camara dentro: se aleja lo que haga falta
      flat   := sqrt(sqr(dir[0]) + sqr(dir[1]));
      needed := NEAREST;
      if flat > 0.01 then
        needed := needed + (abs(dir[0]) * (hi[0] - lo[0]) + abs(dir[1]) * (hi[1] - lo[1])) / flat / 2;
      if (flat > 0.01) and (Camera.Position[2] < ahead[2] + hi[2] - lo[2] + 1) and
        (sqrt(sqr(ahead[0] - Camera.Position[0]) + sqr(ahead[1] - Camera.Position[1])) < needed) then
        for k := 0 to 1 do
          target[k] := Camera.Position[k] + dir[k] / flat * needed;
    end;

  makeundogroup;
  for i := 0 to n - 1 do
  begin
    makeundo(mine[i].ipl, mine[i].item, 1, 'edited');
    with city.IPL[mine[i].ipl].InstObjects[mine[i].item] do
      for k := 0 to 2 do
        Location[k] := Location[k] - center[k] + target[k];
  end;
  makeundogroup;
  if objectexists(selipl, selitem) then
    updateeditorfromipl;
end;

// Pone a 0 los tres angulos de cada objeto seleccionado, sin moverlo de su sitio. Un
// prefab vuelve entero al giro con que se guardo.
procedure TGtaEditor.resetrotation;
var
  i, ipl, item, mine, count, last: integer;
  pose: TPose;
begin
  last  := 0;
  mine  := 0;
  count := 0;
  makeundogroup;
  for i := 0 to lb_selection.Items.Count - 1 do
  begin
    textparser.setworkspace(lb_selection.Items[i]);
    ipl  := textparser.intindex(0);
    item := textparser.intindex(1);
    if (objectexists(ipl, item) = False) or (city.IPL[ipl].InstObjects[item].added = False) then
      continue;
    Inc(mine);
    if PrefabOf(ipl, item) > 0 then
    begin
      if PrefabOf(ipl, item) = last then
        continue;
      last := PrefabOf(ipl, item);
      pose := GetPose(last);
      if (pose.rot[0] = 0) and (pose.rot[1] = 0) and (pose.rot[2] = 0) then
        continue;
      FillChar(pose.rot, SizeOf(pose.rot), 0);
      SetPose(last, pose);
      Inc(count);
      continue;
    end;
    with city.IPL[ipl].InstObjects[item] do
      if (rux <> 0) or (ruy <> 0) or (ruz <> 0) then
      begin
        makeundo(ipl, item, 1, 'edited');
        SetGTARotation(0, 0, 0);
        Inc(count);
      end;
  end;
  makeundogroup;
  if mine = 0 then
    ShowToast('Only objects you placed can be turned')
  else if count = 0 then
    ShowToast('The rotation is already 0')
  else
    ShowToast('Rotation reset');
  if objectexists(selipl, selitem) then
    updateeditorfromipl;
end;

// Si el objeto activo es un vehiculo colocado en el mapa.
function TGtaEditor.vehicleselected: boolean;
begin
  Result := objectexists(selipl, selitem) and city.IPL[selipl].InstObjects[selitem].added and
    (city.IPL[selipl].InstObjects[selitem].id >= 400) and (city.IPL[selipl].InstObjects[selitem].id <= 611);
end;

// Pone un color (which: 1 primario, 2 secundario; -1 al azar) a los vehiculos
// seleccionados.
procedure TGtaEditor.setcarcolor(which, color: integer);
var
  i, ipl, item: integer;
begin
  makeundogroup;
  for i := 0 to lb_selection.Items.Count - 1 do
  begin
    textparser.setworkspace(lb_selection.Items[i]);
    ipl  := textparser.intindex(0);
    item := textparser.intindex(1);
    if objectexists(ipl, item) = False then
      continue;
    with city.IPL[ipl].InstObjects[item] do
    begin
      if (added = False) or (id < 400) or (id > 611) then
        continue;
      if ((which = 1) and (carcolor1 = color)) or ((which = 2) and (carcolor2 = color)) then
        continue;
      makeundo(ipl, item, 1, 'edited');
      if which = 1 then
        carcolor1 := color
      else
        carcolor2 := color;
    end;
  end;
  makeundogroup;
end;

// Solo se ve un panel a la vez: cierra los demas. El menu se arregla solo con los suyos.
procedure TGtaEditor.closepanels(keep: TObject);
var
  i: integer;
begin
  RawPlacer.Cancel;
  if keep <> wnd_main then
    wnd_main.HidePanel;   // antes que los suyos, para que los recuerde
  for i := ControlCount - 1 downto 0 do
    if (Controls[i] is TOverlayPanel) and (Controls[i] <> keep) and (Controls[i] <> wnd_start) and (Controls[i] <> wnd_version) and
      (Controls[i] <> wnd_tutorial) and (Controls[i] <> wnd_objtools) then  // esos se apartan solos
      TOverlayPanel(Controls[i]).HidePanel;
end;


procedure TGtaEditor.mi_createmapClick(Sender: TObject);
begin
  leavemenu(newmap);
end;

procedure TGtaEditor.mi_loadmapClick(Sender: TObject);
begin
  leavemenu(choosemap);
end;

procedure TGtaEditor.mi_savemapClick(Sender: TObject);
begin
  if savemap then
    ShowToast('Map saved');
end;

// Sin los datos del mapa, que van en la cabecera, primero los pide.
procedure TGtaEditor.mi_exportmapClick(Sender: TObject);
begin
  if MapInfoEmpty = False then
  begin
    openexport;
    exit;
  end;
  opensettings(True);
  ShowToast('First, the settings of the map');
end;

procedure TGtaEditor.openexport;
begin
  if wnd_export = nil then
    wnd_export := Twnd_export.Create(Self);
  if inmenu = False then
    closepanels(wnd_export);
  wnd_export.Open;
end;

procedure TGtaEditor.mi_mapsettingsClick(Sender: TObject);
begin
  opensettings(False);
end;

procedure TGtaEditor.opensettings(exporting: boolean);
begin
  if wnd_mapinfo = nil then
    wnd_mapinfo := Twnd_mapinfo.Create(Self);
  if inmenu = False then
    closepanels(wnd_mapinfo);
  wnd_mapinfo.Open(exporting);
end;

procedure TGtaEditor.mi_importmapClick(Sender: TObject);
begin
  leavemenu(importmapfile);
end;

// ---- Mapas ----
// Se guardan en la carpeta Maps del juego. Son lineas de codigo de SA-MP, asi que
// "Import Map" tambien los lee; las primeras son comentarios con la camara y los
// datos del mapa (u_mapinfo). Lo que se esta haciendo va aparte: ver u_session.

// Ventana de inicio. Vuelve a salir si se cancela lo elegido.
// Muestra el panel de inicio.
// Lo guardado, con la ventana ya a la vista.
procedure startfullscreen;
var
  reg: TRegistry;
begin
  FullScreen.Attach(GtaEditor.Handle);
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKeyReadOnly(editor_regkey) and reg.ValueExists('full_screen') then
      FullScreen.Active := reg.ReadBool('full_screen');
  finally
    reg.Free;
  end;
end;

procedure TGtaEditor.startup(Data: PtrInt);
var
  proceed: string;
  first: boolean;   // la animacion, solo al abrir el programa
begin
  first := wnd_start = nil;
  if first then
    startfullscreen;
  if wnd_start = nil then
  begin
    wnd_start := Twnd_start.Create(Self);
    wnd_start.OnChoose := startchosen;
  end;
  proceed := lastmap;
  if Session.Exists then
    proceed := Session.MapFile;
  proceed := ChangeFileExt(ExtractFileName(proceed), '');
  if Session.Exists and (proceed = '') then
    proceed := 'New map';
  starting := True;
  showcorners;
  wnd_start.Open(proceed, Session.Unsaved, maploaded, first);
end;

// Una imagen de la animacion del panel de inicio.
procedure TGtaEditor.playintro;
var
  more: boolean;
begin
  more := wnd_start.Step;
  SwapBuffers(DC);
  if more then
    Sleep(1)   // sin sincronia vertical ocuparia todo el procesador
  else
    wnd_start.EndPlay;
end;

// La termina ya, si no ha acabado.
procedure TGtaEditor.skipintro;
begin
  if Intro.Running = False then
    exit;
  Intro.Skip;
  playintro;
end;

procedure TGtaEditor.startchosen(Sender: TObject);
begin
  Application.QueueAsyncCall(runstart, 0); // cuando acabe el clic: cargar tarda
end;

// Lo elegido en el panel de inicio; si no se termina, vuelve a salir.
procedure TGtaEditor.runstart(Data: PtrInt);
var
  done: boolean;
begin
  done := False;
  try
    case wnd_start.Action of
      saContinue: done := continuemap;
      saLoad:     done := choosemap;
      saNew:      done := newmap;
      saImport:   done := importmapfile;
    end;
  finally
    if done or gamemissing then
    begin
      starting := False;
      showcorners;
    end
    else
    begin
      startup(0);   // tambien si ha fallado: si no, no quedaria nada que pulsar
      if wnd_start.Action in [saNew, saImport] then
        wnd_start.ShowPage(1);   // donde estaba
    end;
  end;
end;

// "Menu" y el icono de la camara no salen hasta que hay un mapa.
procedure TGtaEditor.showcorners;
var
  text: string;
  beside: TControl;
begin
  if btn_menu.Visible = starting then
    btn_menu.Visible := not starting;
  if cameraicon.Visible = (starting or inmenu) then
    cameraicon.Visible := not (starting or inmenu);
  if brushicon.Visible <> cameraicon.Visible then
    brushicon.Visible := cameraicon.Visible;
  if pathicon.Visible <> cameraicon.Visible then
    pathicon.Visible := cameraicon.Visible;
  if btn_axes.Visible <> cameraicon.Visible then
    btn_axes.Visible := cameraicon.Visible;
  if btn_count.Visible <> cameraicon.Visible then
    btn_count.Visible := cameraicon.Visible;
  if btn_count.Visible then
    countobjects;
  text := 'Axes: map';
  if WorkAxes.Active then
    text := 'Axes: ' + WorkAxes.Name;
  if btn_axes.Caption <> text then
    btn_axes.Caption := text;
  if btn_axes.Active <> WorkAxes.Active then
    btn_axes.Active := WorkAxes.Active;
  btn_axes.Hint := Trim('Turn the axes to the angle of what you are building  ' + HotkeyText(hkAxes));
  if pivotmark.Visible <> (cameraicon.Visible and Pivot.Active) then
    pivotmark.Visible := pivotmark.Visible = False;
  if pivotmark.Visible then
    pivotmark.Hint := Trim('Go to ' + Pivot.Name + ', the pivot. Remove it  ' + HotkeyText(hkPivot));
  text := Format('Hidden: %d', [hiddencount]);
  if hiddenmark.Text <> text then
  begin
    hiddenmark.Show_(#$E2#$97#$8F, text);
    hiddenmark.Canvas.Font := hiddenmark.Font;
    hiddenmark.Width := hiddenmark.Canvas.TextWidth(#$E2#$97#$8F + '  ' + text) + 20;
  end;
  beside := btn_count;      // pegado al del pivote, o en su sitio si no lo hay
  if pivotmark.Visible then
    beside := pivotmark;
  if (hiddenmark.Left <> beside.Left + beside.Width + 6) or (hiddenmark.Top <> beside.Top) then
    hiddenmark.SetBounds(beside.Left + beside.Width + 6, beside.Top, hiddenmark.Width, MENU_H);
  if hiddenmark.Visible <> (cameraicon.Visible and (hiddencount > 0)) then
    hiddenmark.Visible := hiddenmark.Visible = False;
  if hiddenmark.Visible then
    hiddenmark.Hint := Trim('Show hidden objects  ' + HotkeyText(hkUnhide));
end;

// Lo de las versiones: en el inicio, la tarjeta de al lado del panel; en el menu, un boton arriba si
// hay una nueva. Mientras se construye, un aviso y el mismo boton, hasta que se abra su ventana.
procedure TGtaEditor.showupdate;
const
  ICONS_W = 230;     // lo que ocupan los iconos de arriba a la derecha, con todos
var
  corner: TPoint;
  atstart, building: boolean;
  text: string;
  beside: TControl;
begin
  Updater.Poll;
  Tutorial.Sync;
  atstart := (wnd_start <> nil) and wnd_start.Visible and (Intro.Running = False);
  if wnd_version = nil then
    wnd_version := Twnd_version.Create(Self);
  if atstart then
    wnd_version.ShowBeside(wnd_start, GlPanel)
  else
    wnd_version.HidePanel;
  corner := ScreenToClient(GlPanel.ClientToScreen(Point(0, 0)));
  building := hasopenmap and (starting = False) and (inmenu = False);
  if building then
  begin
    text := Updater.TakeToast;
    if text <> '' then
      ShowToast(text);
  end;
  // a la derecha de los demas de arriba, si cabe antes de los iconos
  beside := btn_count;
  if pivotmark.Visible then
    beside := pivotmark;
  if hiddenmark.Visible then
    beside := hiddenmark;
  building := building and btn_count.Visible and Updater.Unseen and
    (beside.Left + beside.Width + 6 + 200 < corner.x + GlPanel.Width - ICONS_W);
  if (Updater.Notice = False) or wnd_version.Visible or Intro.Running or ((atstart or (inmenu and (starting = False)) or building) = False) then
  begin
    if btn_update.Visible then
      btn_update.Visible := False;
    exit;
  end;

  text := Format('Version %s is available', [Updater.Release.name]);
  if btn_update.Caption <> text then
    btn_update.Caption := text;
  if building then
    btn_update.SetBounds(beside.Left + beside.Width + 6, btn_menu.Top, 200, MENU_H)
  else if atstart and (wnd_start.Top + wnd_start.Height + 12 + 34 <= corner.y + GlPanel.Height) then
    btn_update.SetBounds(wnd_start.Left, wnd_start.Top + wnd_start.Height + 12, wnd_start.Width, 34)
  else if btn_menu.Visible then
    btn_update.SetBounds(btn_menu.Left + btn_menu.Width + 6, btn_menu.Top, 200, MENU_H)
  else
    btn_update.SetBounds(corner.x + OVERLAY_GAP, corner.y + OVERLAY_GAP, 200, MENU_H);
  if btn_update.Visible = False then
  begin
    btn_update.Visible := True;
    btn_update.BringToFront;
  end;
end;

procedure TGtaEditor.btn_updateClick(Sender: TObject);
begin
  OpenUpdateWindow;
end;

// Las opciones del editor antes de cargar nada, por si alguna impide abrir los mapas.
procedure TGtaEditor.startoptions;
begin
  if inmenu then
  begin
    wnd_main.HidePanel;
    exit;
  end;
  if (wnd_start = nil) or (wnd_start.Visible = False) then
    exit;
  wnd_start.HidePanel;
  wnd_main.OpenAtStart;
end;

procedure TGtaEditor.startoptionsdone;
begin
  wnd_start.Reopen;
end;

// Archivo del ultimo mapa, o '' si ya no existe.
function TGtaEditor.lastmap: string;
var
  reg: TRegistry;
begin
  Result := '';
  reg    := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, False) and reg.ValueExists('last_map') then
      Result := reg.ReadString('last_map');
  finally
    reg.Free;
  end;
  if FileExists(Result) = False then
    Result := '';
end;

// Carga el juego si aun no lo esta. False si no se puede.
function TGtaEditor.ensureworld: boolean;
begin
  if (maploaded = False) and (worldloading = False) then
  begin
    worldloading := True;
    try
      loadworld;
    finally
      worldloading := False;
    end;
  end;
  Result := maploaded;
end;

function TGtaEditor.mapsfolder: string;
begin
  Result := working_gta_dir + '\Maps';
end;

// El mapa abierto, como lineas de codigo. Los edificios borrados van primero:
// al leerlos, RemoveBuildingForPlayer tambien quitaria objetos ya creados.
// Ultimo parametro de CreateObject; se omite si es la distancia normal (0).
function drawdistancetext(distance: single): string;
begin
  Result := '';
  if distance > 0 then
    Result := format(', %0.2f', [distance]);
end;

function TGtaEditor.maptext: string;
var
  L, i: integer;
  list, objects, positions: TStringList;
begin
  positions := TStringList.Create;
  list    := TStringList.Create;
  objects := TStringList.Create;
  try
    for L := 0 to high(city.IPL) do
      for i := 0 to high(city.IPL[L].InstObjects) do
        with city.IPL[L].InstObjects[i] do
          if deleted and not added then
            list.Add(format('RemoveBuildingForPlayer(playerid, %d, %0.4f, %0.4f, %0.4f, 0.25);', [id, Location[0], Location[1], Location[2]]))
          else if IsRawPos(city.IPL[L].InstObjects[i]) and not deleted then
            positions.Add(TrimRight(RAW_PREFIX + Trim(RawPosText(city.IPL[L].InstObjects[i], 5) + ' ' + PrefabTag(city.IPL[L].InstObjects[i])) + ' ' + GroupTag(city.IPL[L].InstObjects[i])))
          else if added and not deleted then
          begin
            if (id >= 400) and (id <= 611) then
              objects.Add(format('CreateVehicle(%d, %0.5f, %0.5f, %0.5f, %0.5f, %d, %d, 100);', [id, Location[0], Location[1], Location[2], ruz, carcolor1, carcolor2]))
            else
              objects.Add(format('CreateObject(%d, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f%s);', [id, Location[0], Location[1], Location[2], rux, ruy, ruz, drawdistancetext(draw_distance)]));
            AddObjectCode(objects, city.IPL[L].InstObjects[i], False, True);
          end;
    Result := MapInfoText + WorkAxes.FileLine + GroupLines + PathLines + positions.Text + list.Text + objects.Text;
  finally
    positions.Free;
    list.Free;
    objects.Free;
  end;
end;

function CameraLine: string;
begin
  Result := format('// camera %0.3f %0.3f %0.3f %0.3f %0.3f %0.3f', [Camera.Position[0], Camera.Position[1], Camera.Position[2],
    Camera.View[0], Camera.View[1], Camera.View[2]]);
end;

procedure TGtaEditor.readcamera(lines: TStrings);
var
  k: integer;
begin
  if (lines.Count = 0) or (pos('// camera ', lines[0]) <> 1) then
    exit;
  textparser.setworkspace(copy(lines[0], 11, 200));
  for k := 0 to 2 do
  begin
    Camera.Position[k] := textparser.fltindex(k);
    Camera.View[k]     := textparser.fltindex(k + 3);
  end;
end;

procedure TGtaEditor.setcurrentmap(const filename: string);
begin
  currentmap := filename;
  Caption    := APP_NAME;
  if filename <> '' then
    Caption := Caption + ' - ' + ChangeFileExt(ExtractFileName(filename), '');
end;

// Guarda el mapa; pregunta el nombre si aun no tiene. False si no se ha guardado.
function TGtaEditor.savemap: boolean;
var
  dialog: TSaveDialog;
  list: TStringList;
  reg: TRegistry;
  name, text, fault: string;
begin
  Result := False;
  name   := currentmap;
  if name = '' then
  begin
    ForceDirectories(mapsfolder);
    dialog := TSaveDialog.Create(nil);
    try
      dialog.Title      := 'Save Map';
      dialog.InitialDir := mapsfolder;
      dialog.Filter     := 'Maps (*.map)|*.map';
      dialog.DefaultExt := 'map';
      dialog.Options    := dialog.Options + [ofOverwritePrompt, ofNoChangeDir, ofPathMustExist];
      if dialog.Execute = False then
        exit;
      name := dialog.FileName;
    finally
      dialog.Free;
    end;
  end;

  text := maptext;
  list := TStringList.Create;
  try
    try
      ForceDirectories(ExtractFileDir(name));
      list.Text := CameraLine + LineEnding + text;
      WriteWhole(name, list);
    except
      on e: Exception do
      begin
        MessageDlg('The map could not be saved.' + LineEnding + e.Message, mtError, [mbOK], 0);
        exit;
      end;
    end;
  finally
    list.Free;
  end;
  setcurrentmap(name);
  savedmap := text;
  Session.Write(fault);   // y vuelve a empezar la cuenta

  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
      reg.WriteString('last_map', name);
  finally
    reg.Free;
  end;
  Result := True;
end;

// Sigue con el proyecto en marcha, o abre el ultimo mapa si no hay ninguno.
function TGtaEditor.continuemap: boolean;
var
  list: TStringList;
  name, fault: string;
  unsaved: boolean;
begin
  Result := False;
  if Session.Exists = False then
    exit(openmap(lastmap));
  if ensureworld = False then
    exit;
  list := TStringList.Create;
  try
    try
      Session.Load(list, name, unsaved);
    except
      on e: Exception do
      begin
        MessageDlg('The project could not be opened.' + LineEnding + e.Message, mtError, [mbOK], 0);
        exit;
      end;
    end;
    clearmap;
    importlines(list);
    ReadMapInfo(list);
    WorkAxes.Read(list);
    readcamera(list);
    mapedited;
    setcurrentmap(name);
    savedmap := '';
    if unsaved = False then
      savedmap := maptext
    else if (name <> '') and FileExists(name) then
      try   // para saber si se vuelve a dejar como estaba guardado
        list.LoadFromFile(name);
        if (list.Count > 0) and (pos('// camera ', list[0]) = 1) then
          list.Delete(0);
        savedmap := list.Text;
      except
        on EStreamError do ;
      end;
  finally
    list.Free;
  end;
  Session.Discard;
  Session.Write(fault);
  ShowToast('Welcome back');
  Result := True;
end;

// Importar anade al mapa abierto; si no hay ninguno, empieza uno. False si se cancela.
function TGtaEditor.readytoimport: boolean;
begin
  Result := mapopen;
  if Result then
    exit;
  Result := canleavemap;
  if Result and mapopen then
    clearmap;    // se ha abierto el proyecto de antes solo para guardarlo
end;

// Antes de cambiar de mapa, cuando el proyecto en marcha deja su sitio a otro: ofrece
// guardar los cambios. False si se cancela.
function TGtaEditor.canleavemap: boolean;
var
  answer: integer;
  mine: boolean;
begin
  Result := True;
  if (maploaded = False) then
    exit;
  mine := mapopen;     // si no, puede haber uno en el disco que no se llego a abrir
  if mine then
  begin
    if maptext = savedmap then
      exit;
  end
  else if (Session.Foreign = False) or (Session.Unsaved = False) then
    exit;

  answer := MessageDlg('Your project has changes that are not saved in a map.' + LineEnding + 'Do you want to save them?', mtConfirmation, [mbYes, mbNo, mbCancel], 0);
  if answer = mrYes then
    Result := (mine or continuemap) and savemap
  else if answer = mrNo then
    Session.Discard
  else
    Result := False;
end;

// filename va por valor: puede ser currentmap, que clearmap vacia.
function TGtaEditor.openmap(filename: string): boolean;
var
  list: TStringList;
  fault: string;
  reg: TRegistry;
begin
  Result := False;
  if ensureworld = False then
    exit;
  if canleavemap = False then
    exit;
  list := TStringList.Create;
  try
    try
      list.LoadFromFile(filename);
    except
      on e: Exception do
      begin
        MessageDlg('The map could not be opened.' + LineEnding + e.Message, mtError, [mbOK], 0);
        exit;
      end;
    end;

    clearmap;
    importlines(list);
    ReadMapInfo(list);
    WorkAxes.Read(list);
    readcamera(list);
  finally
    list.Free;
  end;
  mapedited;
  setcurrentmap(filename);
  savedmap := maptext;
  Session.Discard;
  Session.Write(fault);

  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
      reg.WriteString('last_map', filename);
  finally
    reg.Free;
  end;
  ShowToast('Opened ' + ChangeFileExt(ExtractFileName(filename), ''));
  Result := True;
end;

function TGtaEditor.choosemap: boolean;
var
  dialog: TOpenDialog;
begin
  dialog := TOpenDialog.Create(nil);
  try
    dialog.Title := 'Load Map';
    if DirectoryExists(mapsfolder) then
      dialog.InitialDir := mapsfolder;
    dialog.Filter  := 'Maps (*.map)|*.map';
    dialog.Options := dialog.Options + [ofFileMustExist, ofNoChangeDir];
    Result := dialog.Execute and openmap(dialog.FileName);
  finally
    dialog.Free;
  end;
end;

// Crea el piso de un interior: centrado en x, y, y con lo de arriba a altura z. Una pared se
// tumba. low, high: lo que ocupa el modelo.
procedure TGtaEditor.placefloor(id: integer; x, y, z: single; const low, high: array of single);
begin
  insertobject(id, x, y, z);
  settlefloor(city.IPL[selipl].InstObjects[selitem], low, high);
  // parte del mapa nuevo: ni seleccionado ni en la lista de deshacer
  lb_selection.Items.Clear;
  selipl  := 0;
  selitem := 0;
  undostack.Clear;
end;

procedure TGtaEditor.settlefloor(inst: TINST; const low, high: array of single);
var
  m: TMatrix4f;
  i, k: integer;
  value, top, left, right: double;
begin
  case FlatAxis(low, high) of
    0: inst.SetGTARotation(0, 90, 0);
    1: inst.SetGTARotation(90, 0, 0);
  end;
  m := inst.Matrix;
  for k := 0 to 2 do
  begin
    // el centro de su caja, y cuanto sobresale a cada lado
    value := 0;
    top   := 0;
    for i := 0 to 2 do
    begin
      left  := low[i] * m[i][k];
      right := high[i] * m[i][k];
      value := value + (left + right) / 2;
      top   := top + abs(right - left) / 2;
    end;
    if k = 2 then
      value := value + top;
    inst.Location[k] := Round((inst.Location[k] - value) * 1E3) / 1E3;
  end;
end;

function TGtaEditor.newmap: boolean;
var
  wnd: Twnd_newmap;
  floor_: TFloor;
  k: integer;
  fault: string;
begin
  Result := False;
  // antes de elegir el nombre: el del proyecto puede no existir aun como archivo
  if (ensureworld = False) or (canleavemap = False) then
    exit;
  wnd := Twnd_newmap.CreateNew(Self);
  try
    wnd.Prepare(mapsfolder);
    if wnd.Execute = False then
      exit;
    clearmap;
    mapedited;
    setcurrentmap(wnd.FileName);
    if wnd.Interior then
    begin
      Camera.Position[0] := Round(wnd.MapX);
      Camera.Position[1] := Round(wnd.MapY);
      Camera.Position[2] := INTERIOR_Z;
      for k := 0 to 2 do
        Camera.View[k] := Camera.Position[k] + 10 * Ord(k = 1);
      floor_ := wnd.Floor;
      if floor_.id <> 0 then
      begin
        placefloor(floor_.id, Round(wnd.MapX), Round(wnd.MapY), INTERIOR_Z, floor_.low, floor_.high);
        lookat(Round(wnd.MapX), Round(wnd.MapY), INTERIOR_Z, 15);
      end;
    end
    else
      lookat(wnd.MapX, wnd.MapY, groundheight(wnd.MapX, wnd.MapY), 60);
  finally
    wnd.Free;
  end;
  savedmap := maptext;
  Session.Discard;
  Session.Write(fault);
  ShowToast('Map created');
  Result := True;
end;

function TGtaEditor.importmapfile: boolean;
var
  list: TStringList;
  first, i: integer;
begin
  Result := False;
  if OpenDialog1.Execute = False then
    exit;
  if ensureworld = False then
    exit;
  if readytoimport = False then
    exit;
  first := length(city.IPL[high(city.IPL)].InstObjects);
  list  := TStringList.Create;
  try
    try
      list.LoadFromFile(OpenDialog1.FileName);
    except
      on e: Exception do
      begin
        MessageDlg('The file could not be opened.' + LineEnding + e.Message, mtError, [mbOK], 0);
        exit;
      end;
    end;
    i := importlines(list);
    if MapInfoEmpty then
      ReadMapInfo(list);
    if (WorkAxes.Active or WorkAxes.Chosen) = False then
      WorkAxes.Read(list);
  finally
    list.Free;
  end;
  if i = 0 then
  begin
    MessageDlg('No objects were found to import.', mtInformation, [mbOK], 0);
    exit;
  end;
  ShowToast(format('%d objects imported', [i]));
  Result := True;

  lookatnew(first);
end;

// Lleva la camara a los objetos creados a partir de first. Si estan repartidos en
// varias zonas, a la que tiene mas, para no acabar en medio de la nada.
procedure TGtaEditor.lookatnew(first: integer);
const
  ZONE = 150;     // radio de una zona
var
  i, j, k, n, best, bestcount: integer;
  center: array[0..2] of double;
  size: single;
begin
  with city.IPL[high(city.IPL)] do
  begin
    best      := -1;
    bestcount := 0;
    for i := first to high(InstObjects) do
    begin
      n := 0;
      for j := first to high(InstObjects) do
        if geometry.VectorDistance(InstObjects[i].Location, InstObjects[j].Location) < ZONE then
          n := n + 1;
      if n > bestcount then
      begin
        best      := i;
        bestcount := n;
      end;
    end;
    if best < 0 then
      exit;   // solo borraba objetos del mapa

    for k := 0 to 2 do
      center[k] := 0;
    size := 0;
    for i := first to high(InstObjects) do
    begin
      if geometry.VectorDistance(InstObjects[i].Location, InstObjects[best].Location) >= ZONE then
        continue;
      for k := 0 to 2 do
        center[k] := center[k] + InstObjects[i].Location[k] / bestcount;
      size := size + geometry.VectorDistance(InstObjects[i].Location, InstObjects[best].Location) / bestcount;
    end;
  end;
  // mas lejos cuanto mas ocupa
  size := size * 1.5;
  if size < 25 then
    size := 25;
  if size > 120 then
    size := 120;
  lookat(center[0], center[1], center[2], size);
end;

// Pone la camara mirando a un punto desde arriba, al sur, a esa distancia.
procedure TGtaEditor.lookat(x, y, z, distance: single);
begin
  Camera.Position[0] := x;
  Camera.Position[1] := y - distance * 0.8;
  Camera.Position[2] := z + distance * 0.6;
  Camera.View[0]     := x;
  Camera.View[1]     := y - distance * 0.8 + 8;
  Camera.View[2]     := z + distance * 0.6 - 6;
end;

// Altura aproximada del terreno: la mediana de los objetos originales mas
// cercanos. Sin objetos cerca es el mar, a altura 0.
function TGtaEditor.groundheight(x, y: single): single;
const
  NEAREST = 9;
var
  L, i, n, k: integer;
  d, t: single;
  dist, height: array[0..NEAREST] of single;
begin
  n := 0;
  for L := 0 to high(city.IPL) do
    for i := 0 to high(city.IPL[L].InstObjects) do
      with city.IPL[L].InstObjects[i] do
      begin
        if added or lodobject or (int_id <> 0) or (Location[2] > 600) then
          continue;
        d := sqr(Location[0] - x) + sqr(Location[1] - y);
        if (d > 200 * 200) or ((n = NEAREST) and (d >= dist[n - 1])) then
          continue;
        k := n;
        while (k > 0) and (dist[k - 1] > d) do
        begin
          dist[k]   := dist[k - 1];
          height[k] := height[k - 1];
          k := k - 1;
        end;
        dist[k]   := d;
        height[k] := Location[2];
        if n < NEAREST then
          n := n + 1;
      end;

  Result := 0;
  if n = 0 then
    exit;
  for i := 1 to n - 1 do
    for k := i downto 1 do
      if height[k] < height[k - 1] then
      begin
        t             := height[k];
        height[k]     := height[k - 1];
        height[k - 1] := t;
      end;
  Result := height[n div 2];
end;

procedure TGtaEditor.mi_deletemapClick(Sender: TObject);
begin
  if MessageDlg('Delete the current map? This cannot be undone.' + LineEnding + 'If it was saved, its file is kept.', mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then
    exit;
  clearmap;
  Session.Delete;
  // eran de ese mapa
  if wnd_mapinfo <> nil then
    wnd_mapinfo.HidePanel;
  if wnd_export <> nil then
    wnd_export.HidePanel;
  wnd_showcode.HidePanel;
  ShowToast('Map deleted');
end;

// Quita todos los objetos creados y recupera los originales borrados.
procedure TGtaEditor.clearmap;
var
  i, l: integer;
begin
  mapopen := False;
  RawPlacer.Cancel;
  Painter.LeaveMap;
  PathMaker.LeaveMap;
  ClearMapInfo;
  ClearGroups;
  ClearPlaced;
  Pivot.Clear;
  AxisPicker.Cancel;
  WorkAxes.Clear;
  for i := 0 to High(copied) do
    copied[i].groupids := nil;   // eran de los de este mapa
  setcurrentmap('');
  savedmap := '';
  leftheld := False;
  sweeping := False;
  selipl  := 0;
  selitem := 0;
  lb_selection.items.clear;
  undostack.clear;
  redostates.Clear;
  redosteps.Clear;
  forgetnearby;

  for L := 0 to high(city.IPL) do
  begin
    for i := 0 to high(city.IPL[L].InstObjects) do
    begin

      with city.IPL[L].InstObjects[i] do
      begin

        unseen := False;
        if (added = False) and (deleted = True) then
        begin
          deleted := False;
        end;

        if (added = True) then
        begin
          deleted := True;
        end;

      end;

    end;
  end;

end;

procedure TGtaEditor.FormCloseQuery(Sender: TObject; var CanClose: boolean);
var
  fault: string;
begin
  // El original mataba su propio proceso, y ademas llamaba a TerminateProcess con
  // un identificador sin inicializar, que podia cerrar cualquier otro programa.
  // El proyecto se queda como esta para seguir otro dia. Solo pregunta si no ha podido
  // guardarlo.
  CanClose := (worldloading = False) and ((hasopenmap = False) or Session.Write(fault) or canleavemap);
  if CanClose then
    saveeditorinfo();
end;

// Un clic en la posicion o en la rotacion la copia.
procedure TGtaEditor.coordsMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  clipboard.AsText := TOverlayText(Sender).Text;
  ShowToast('Copied ' + TOverlayText(Sender).Text);
end;

procedure TGtaEditor.GlPanelMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
var
  OutV, ObjV: TVector3d;
  SendV:      Tvector3f;
  newPos:     Tvector;
begin

  // normal world mode
  tx := x;
  ty := y;

  // prefab mode
  if pnl_addide.Visible = True then
  begin

    if cameradrag = False then
      exit;

    rotation_x_axis := rotation_x_axis + (lastmouse.x - x);
    rotation_y_axis := rotation_y_axis + (lastmouse.y - y);

    lastmouse.x := x;
    lastmouse.y := y;

    renderpredabbtnClick(renderpredabbtn);

    exit;
  end;

  // El arrastre de objetos lo atiende dragobject, una vez por imagen.

{
  newPos:= MouseWorldPos(x, y);

//  if Assigned(currentPick) and (VectorNorm(lastMouseWorldPos)<>0) then
//  currentPick.Position.Translate(VectorSubtract(newPos, lastMouseWorldPos));

  SendV[0] := newPos[0] - lastMouseWorldPos[0];
  SendV[1] := newPos[1] - lastMouseWorldPos[1];
  SendV[2] := newPos[2] - lastMouseWorldPos[2];


	city.IPL[selipl].InstObjects[selitem].Location[0] := city.IPL[selipl].InstObjects[selitem].Location[0] + SendV[0];
  city.IPL[selipl].InstObjects[selitem].Location[1] := city.IPL[selipl].InstObjects[selitem].Location[1] + SendV[1];
  city.IPL[selipl].InstObjects[selitem].Location[2] := city.IPL[selipl].InstObjects[selitem].Location[2] + SendV[2];

  lastMouseWorldPos:= newPos;
}

end;

procedure TGtaEditor.renderpredabbtnClick(Sender: TObject);
var
  ps:   Tmemorystream;
  renderw, renderh: integer;
  bmp:  Tbitmap;
  jpg:  TJPEGImage;
  fobj: Pobjs;
  textures: TList;
  gtxdidx: integer;

  // finding optimal distance..
  obj, splits, vert, vart: integer;
  d, cd:     single;
  dffloader: TDffLoader;
  avail2render: integer;
begin

  // Con mkdir y $I- quedaba un error pendiente que saltaba al guardar la imagen.
  ForceDirectories(working_gta_dir + '\PrefabPics');

  prefabrenderid := IntToStr(strtointdef(prefabrenderid, 300));

  // we load this later down the road.
  //  Addpleaseloadmethis(prefabrenderid);
  //  StreamView;

  fobj := findIDE(StrToInt(prefabrenderid), False);

  if fobj = nil then
		exit;
	
	renderw := GlPanel.width;
  renderh := GlPanel.height;

  //glClearColor(248/256, 214/256, 122/256, 1);

  glClearColor(1, 1, 1, 1);

  glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);  // Clear The Screen And The Depth Buffer
  glLoadIdentity;                                       // Reset The View

  glClearColor(0, 0, 0, 1);
{
  showmessage(inttostr(rendermodel(fobj.ID)));
  showmessage(inttostr(GtaObject.ComponentCount));
}

  avail2render := rendermodel(fobj.ID);

  if avail2render = -1 then
  begin

	if loadnext.indexof(IntToStr(fobj.ID)) = -1 then
	  pleaseloadmethis(fobj.ID);

	StreamView(); // force loading of the object id we need.
	avail2render := rendermodel(fobj.ID);
  end;

  dffloader := (GtaObject.Components[avail2render] as TDFFUnit).model;

  if dffloader = nil then
  begin
	if loadnext.indexof(IntToStr(fobj.ID)) = -1 then
	  pleaseloadmethis(fobj.ID);

	StreamView(); // force loading of the object id we need.
  end
  else
  begin

    dffloader := (GtaObject.Components[rendermodel(fobj.ID)] as TDFFUnit).model;

    if length(dffloader.Clump) = 0 then
    begin
      exit;
    end;

    d := 0;

    for obj := 0 to dffloader.Clump[0].GeometryList.GeometryCount - 1 do
      for splits := 0 to high(dffloader.Clump[0].GeometryList.Geometry[obj].MaterialSplit.Split) do
        for vert := 0 to high(dffloader.Clump[0].GeometryList.Geometry[obj].MaterialSplit.Split[splits].Index) do
        begin

          vart := dffloader.Clump[0].GeometryList.Geometry[obj].MaterialSplit.Split[splits].Index[vert];

          //  for vert:= 0 to high(dffloader.Clump[0].GeometryList.Geometry[obj].Data.Vertex) do begin

          cd := sqrt(
            dffloader.Clump[0].GeometryList.Geometry[obj].Data.Vertex[vart][0] * dffloader.Clump[0].GeometryList.Geometry[obj].Data.Vertex[vart][0] +
            dffloader.Clump[0].GeometryList.Geometry[obj].Data.Vertex[vart][1] * dffloader.Clump[0].GeometryList.Geometry[obj].Data.Vertex[vart][1] +
            dffloader.Clump[0].GeometryList.Geometry[obj].Data.Vertex[vart][2] * dffloader.Clump[0].GeometryList.Geometry[obj].Data.Vertex[vart][2]
            );

          if cd < 100 then
            if cd > d then
			  d := cd;

        end;

    zoom := d / 0.05; //strtofloat(Edit2.text);//0.828427;

    glTranslatef(0, 0, -((zoom + zoomadd) / 8));

    glscalef(-1, 1, 1);

    glRotatef(-rotation_y_axis, 1, 0, 0);
    glRotatef(rotation_x_axis, 0, 1, 0);

    glMatrixMode(GL_MODELVIEW);         // Return to the modelview matrix

    glViewport(0, 0, renderw, renderh);    // Set the viewport for the OpenGL window

    glColor4f(1, 1, 1, 1);

    glScalef(-1, 1, 1);
    glRotatef(90, 0, 0, 1);
    glRotatef(90, 0, 1, 0);

    if cb_fixup_addprefab.Checked = True then
      glTranslatef(0, 0, -d * 0.5);

    glDisable(gl_cull_face);

    textures := TList.Create;
    if (GtaObject.Components[rendermodel(fobj.ID)] as TDFFUnit).txdref <> -1 then
    begin
      textures.Add((GtaObject.Components[(GtaObject.Components[rendermodel(fobj.ID)] as TDFFUnit).txdref] as TTxdUnit).texture);
    end;
    textures.Add((GtaObject.Components[vehicletxd] as TTxdUnit).texture);

    if city.globaltextures <> nil then
    begin
      if city.globaltextures.Count > 0 then
      begin
        for gtxdidx := 0 to city.globaltextures.Count-1 do
        begin
          textures.Add(TTxdUnit(city.globaltextures[gtxdidx]).texture);
        end;
      end;
    end;

    AlphaAbove(AlphaLimit(fobj.ID));
    (GtaObject.Components[rendermodel(fobj.ID)] as TDFFUnit).model.glDraw(textures, False, 0, nightmode, false);
    textures.Free;

    SwapBuffers(DC);

    ps      := Tmemorystream.Create;
    ps.size := renderw * renderh * 4;
    glReadPixels(0, 0, renderw, renderh, GL_BGRA_EXT, GL_UNSIGNED_BYTE, ps.Memory);

    bmp := TBitmap.Create;
		bmp.Width := renderw;
    bmp.Height := renderh;
    bmp.pixelformat := pf32bit;
    ScanLinesFromRaw(ps, bmp, renderw * 4);
    ps.Free;
    bmp.Modified := True;

    jpg := TJPEGImage.Create;
    jpg.Assign(bmp);
    jpg.SaveToFile(working_gta_dir + '\PrefabPics\' + prefabrenderid + prefabextrastr + '.jpg');
    jpg.Free;
    //    bmp.SaveToFile(working_gta_dir + '\PrefabPics\' + prefabrenderid + prefabextrastr + '.bmp');
    bmp.Free;

	//sleep(1000);

    GlPanelResize(GlPanel); // restore viewport

  end;

end;

procedure TGtaEditor.GlPanelClick(Sender: TObject);
begin
  if inmenu or starting then
    exit;   // el teclado sigue siendo del menu
  GlPanel.SetFocus;
  ActiveControl := GlPanel;
end;

procedure TGtaEditor.GlPanelMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  nkey: word;
begin
  if button in [mbExtra1, mbExtra2] then
    exit;

  if button = mbLeft then
  begin
    Painter.Release;
    PathMaker.Release;
    AxisPicker.Release;
  end;
  if button <> mbRight then
  begin
    dragobject; // lo movido desde la ultima imagen
    clickmoved := Gizmo.Dragging and axissaved;
    Gizmo.EndDrag;
    if button = mbLeft then
      endsweep;
    if (button = mbLeft) and (clickrepeat <> ckNone) and (clickmoved = False) and
      (Abs(X - clickpos.x) <= CLICK_SLACK) and (Abs(Y - clickpos.y) <= CLICK_SLACK) then
      if clickrepeat = ckGroup then
        pickgroup(pickobject(X, Y))
      else
        cycleselection(X, Y);
    clickrepeat := ckNone;
  end;
  if panelpending then
    updateeditorfromipl;
  makeundogroup();

  if cursorseen = False then
  begin
    ShowCursor(True);
    cursorseen := True;
  end;


  GlPanel.Cursor := crDefault;
  if button <> mbRight then
    axiscursor;

  if pnl_addide.Visible = True then
  begin
    cameradrag := False;
    exit;
  end;

  if button = mbRight then
  begin
    nkey := VK_RBUTTON;
    FormKeyUp(Sender, nkey, Shift);
    exit;
  end;

  mousecontrol := False;
end;


procedure TGtaEditor.btn_iplClick(Sender: TObject);
var
  i, l: integer;
  rotx, roty, rotz: string;
begin

  if SaveDialog2.Execute = False then
    exit;

  readwriter.Lines.Clear;

  readwriter.Lines.add('# IPL generated with ' + APP_NAME);
  readwriter.Lines.add('inst');

  for L := 0 to high(city.IPL) do
  begin
    for i := 0 to high(city.IPL[L].InstObjects) do
    begin

      with city.IPL[L].InstObjects[i] do
      begin

        //        if (id = 1775) or (id = 1776) or (id = 955) or (id = 956) or (id = 1209) or (id = 1302) or (id = 1206) then
        //        begin

        if (deleted = False) and (added = True) and (id <> SKIN_ID) and (rawcar = False) then
        begin

          readwriter.Lines.add(format('%d, %s, %d, %f, %f, %f, %f, %f, %f, %f, -1 ',
            [
            id,
            //Name,
            'sampobj',
            int_id,
            Location[0],
            Location[1],
            Location[2],
			rx,
            ry,
            rz,
            rw
            ]));
        end;

      end;

    end;
  end;

  readwriter.Lines.add('end');

  readwriter.Lines.add('cull');
  readwriter.Lines.add('end');
  readwriter.Lines.add('path');
  readwriter.Lines.add('end');
  readwriter.Lines.add('grge');
  readwriter.Lines.add('end');
  readwriter.Lines.add('enex');
  readwriter.Lines.add('end');
  readwriter.Lines.add('pick');
  readwriter.Lines.add('end');
  readwriter.Lines.add('jump');
  readwriter.Lines.add('end');
  readwriter.Lines.add('tcyc');
  readwriter.Lines.add('end');
  readwriter.Lines.add('auzo');
  readwriter.Lines.add('end');
  readwriter.Lines.add('mult');
  readwriter.Lines.add('end');


  readwriter.Lines.SaveToFile(changefileext(SaveDialog2.filename, '.ipl'));

end;

procedure TGtaEditor.btn_buildRCserverClick(Sender: TObject);
{var
i, l, iide: integer;
f: file;}
begin
{
if SaveDialog1.execute = false then exit;

assignfile(f, extractfiledir(SaveDialog1.filename) + '\BPL.ipl');
Rewrite(f, 1);

  for L := 0 to high(city.IPL) do
  begin

//  readwriter.lines.add('FIL: ' + city.IPL[L].filename);

    for i := 0 to high(city.IPL[L].InstObjects) do
	begin

      with city.IPL[L].InstObjects[i] do
      begin

      if (lodobject = false) then begin

        findIDE(id, false).exportRC:= true;

        BlockWrite(f, id, sizeof(id));
        BlockWrite(f, Location[0], sizeof(Location[0]));
        BlockWrite(f, Location[1], sizeof(Location[1]));
        BlockWrite(f, Location[2], sizeof(Location[2]));
        BlockWrite(f, rx, sizeof(rx));
        BlockWrite(f, ry, sizeof(ry));
        BlockWrite(f, rz, sizeof(rz));
        BlockWrite(f, rw, sizeof(rw));

      end;

      end;

    end;
  end;

closefile(f);

readwriter.lines.clear;

for iide := 0 to high(city.IDE) do
for i:= 0 to high(city.IDE[iide].Objects) do begin

with city.IDE[iide].Objects[i] do begin

if exportRC = true then
readwriter.lines.add(format('%s=%d', [ModelName, ID]));
end;
end;

readwriter.lines.SaveToFile(extractfiledir(SaveDialog1.filename) + '\IDE.ide');

IMGLoadImg(pchar(city.imgfile[0]));

for i:= 0 to city.imglist[0].Count-1 do begin
if extractfileext(city.imglist[0][i]) = '.col' then
IMGExportFile(i, pchar(extractfiledir(SaveDialog1.filename) + '\gtacol\' + city.imglist[0][i]));
end;

IMGLoadImg(pchar(city.imgfile[1]));

for i:= 0 to city.imglist[1].Count-1 do begin
if extractfileext(city.imglist[1][i]) = '.col' then
IMGExportFile(i, pchar(extractfiledir(SaveDialog1.filename) + '\gtacol\' + city.imglist[1][i]));
end;
}
end;

procedure TGtaEditor.randomfunc2Click(Sender: TObject);
{var

  mt: Tmatrix;
  ppx, ppy, ppz: single;

  tmpc: PNewtonCollision;
  tmpb: PNewtonBody;

  filelist: Tstrings;
  colholder: Tstrings;

  i, j: integer;

  cobj: TColObject;
  ms: Tmemorystream;
  load_succ: boolean;
  blargh: array [0..2] of TVector3F;

  newmesh: PNewtonCollision;
  cachefile: Tmemorystream;

  idelist: Tstrings;

  colfname: string;
}
begin
(*

  SaveDialog1.filename:= 'C:\Documents and Settings\Jernej\Desktop\raycastserver\bla.txt';

  idelist:= TStringList.create;
  idelist.NameValueSeparator:= '=';
  idelist.LoadFromFile('C:\Documents and Settings\Jernej\Desktop\raycastserver\ide.ide');

  filelist:= TStringlist.Create;
  FindAll(extractfiledir(SaveDialog1.filename) + '\gtacol\*.col', faAnyFile, filelist);

  colholder:= TStringList.create;

  ms:= Tmemorystream.Create;

  for i:= 0 to filelist.count-1 do
  if fileexists(extractfiledir(SaveDialog1.filename) + '\gtacol\' + filelist[i]) = true then
  begin

  ms.LoadFromFile(extractfiledir(SaveDialog1.filename) + '\gtacol\' + filelist[i]);
  ms.position:= 0;
  load_succ:= true;

  repeat
  cobj:= TColObject.create(nil);
  load_succ:= cobj.LoadFromStream(ms);

  if load_succ = true then begin
	colholder.AddObject(cobj.Name, cobj);

	colfname:= idelist.Values[cobj.Name];
	if colfname = '' then
	Memo3.lines.add('Unused: ' + cobj.Name);

	colfname:= extractfiledir(SaveDialog1.filename) + '\NTC\' + colfname + '.NTC';

	if fileexists(colfname) = false then begin

//    showmessage(filelist[i] + #13 + colfname);

	newmesh:= NewtonCreateTreeCollision(nworld, 0);
	NewtonTreeCollisionBeginBuild(newmesh);

	for j:= 0 to high(cobj.Face[0]) do begin

	  blargh[0]:= cobj.Vertex[0][  cobj.Face[0][j].a  ].v;
	  blargh[1]:= cobj.Vertex[0][  cobj.Face[0][j].b  ].v;
	  blargh[2]:= cobj.Vertex[0][  cobj.Face[0][j].c  ].v;

	  Memo3.lines.add(
	  format('%f %f %f   %f %f %f   %f %f %f   ', [
	  blargh[0][0],
	  blargh[0][1],
	  blargh[0][2],

	  blargh[1][0],
	  blargh[1][1],
	  blargh[1][2],

	  blargh[2][0],
	  blargh[2][1],
	  blargh[2][2]
	  ]));

	  NewtonTreeCollisionAddFace(newmesh, 3, @blargh[0][0], 12, 0);
    end;

    Memo3.lines.SaveToFile('c:\dump.txt');

    NewtonTreeCollisionEndBuild(newmesh, 1);

    cachefile := Tmemorystream.Create;
    NewtonCollisionSerialize(nworld, newmesh, cachewrite, cachefile);
    cachefile.SaveToFile(colfname);
    cachefile.Free;
    end; // old file already exists

    // please create a newton collision and dump it into a file named by IDE number, if there is a ide number, it it has no ide number put it in a list to investigate.

//    Memo3.Lines.add(cobj.Name);
  end;

  until load_succ = false;

  end;

  ms.free;
  idelist.free;
*)
end;

procedure TGtaEditor.BitBtn3Click(Sender: TObject);
{var
  filelist: Tstrings;
  colholder: Tstrings;
  ms: Tmemorystream;
  i, j: integer;
  nbody: PNewtonBody;
  newcoll: PNewtonCollision;

  q: TQuaternion;
  qa, qb, qc, qd: single;

  id: integer;
  location: TVertex;
  mt: TMatrix;
const
  root = 'C:\Documents and Settings\Jernej\Desktop\raycastserver\';       }
begin
(*

  filelist:= TStringlist.Create;
  FindAll(root + 'NTC\*.ntc', faAnyFile, filelist);

  colholder:= TStringList.create;

  for i:= 0 to filelist.Count-1 do begin
    ms:= Tmemorystream.Create;

    ms.LoadFromFile(root + 'NTC\' + filelist[i]);

    newcoll:= NewtonCreateCollisionFromSerialization(nworld, cacheread, ms);

    colholder.AddObject(extractfilename(changefileext(filelist[i], '')), Tobject(newcoll));

    ms.free;
  end;

  ms:= Tmemorystream.Create;
  ms.LoadFromFile(root + 'BPL.ipl');

  ProgressBar2.max:= ms.size;

  repeat

  ms.read(id, sizeof(id));

  j:= colholder.IndexOf(inttostr(id));

  if j = -1 then begin
    ms.Seek(7 * 4, sofromcurrent);
    showmessage('Missing: ' + inttostr(id));
    continue;
  end;
                                                                                                          // 3523 3343 3347 3338
  nbody:= NewtonCreateBody(nworld, Pnewtoncollision(
  pointer(colholder.Objects[j])
  ));

  ms.read(location, sizeof(location));

  ms.read(qa, sizeof(qa));
  ms.read(qb, sizeof(qb));
  ms.read(qc, sizeof(qc));
  ms.read(qd, sizeof(qd));

  q.ImagPart[0]:= qa;
  q.ImagPart[1]:= qb;
  q.ImagPart[2]:= qc;
  q.RealPart:= qd;

  mt:= QuaternionToMatrix(q);

  NewtonBodySetMatrix(nbody, @mt[0]);

  ProgressBar2.Position:= ms.position;
  application.processmessages;

  until ms.Position >= ms.Size;

  ms.free;
*)
end;

procedure TGtaEditor.FormMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: integer; MousePos: TPoint; var Handled: boolean);
var
  lp: Tpoint;
begin

  // En Lazarus MousePos no viene en coordenadas de pantalla, como en Delphi.
  MousePos := Mouse.CursorPos;
  lp := GlPanel.ScreenToClient(MousePos);

  if lp.x < 0 then
    exit;
  if lp.y < 0 then
    exit;
  if lp.x > glpanel.Width then
    exit;
  if lp.y > glpanel.Height then
    exit;

  Handled := True;
  if inmenu then
  begin
    wnd_main.Scroll(WheelDelta);
    exit;
  end;

  if (panelat(lp.x, lp.y) = False) and ScrollGroups(lp.x, WheelDelta) then
    exit;

  // Sobre un panel la rueda es para sus listas, no para la camara.
  if overlayat(lp.x, lp.y) then
    exit;

  if pnl_addide.Visible = True then
  begin
    if ssCtrl in Shift then
      zoomadd := zoomadd + (wheeldelta)
    else
      zoomadd := zoomadd + (wheeldelta / 80);
    exit;
  end;

  FreeCamera.Glide(WheelDelta * 0.1);
end;

procedure TGtaEditor.FormKeyPress(Sender: TObject; var Key: char);
begin
  if (Key = #27) and escused then // ya cerro un panel: no quita la seleccion
  begin
    Key := #0;
    exit;
  end;

  GetKeyboardState(keys);

  if keys[vk_escape] > 13 then
  begin
		selipl  := 0;
		selitem := 0;
		lb_selection.items.clear;
  end;

  // en los cuadros de una linea, Enter solo haria sonar un aviso
  if (key = #13) and not (ActiveControl is TCustomMemo) then
    key := #0;

end;

procedure TGtaEditor.btn_impiplClick(Sender: TObject);
var
  i, j, o: integer;
  tmpstr:  string;
  iplidx:  integer;
  sinx, siny, sinz, cosx, cosy, cosz: single;
begin
  if OpenDialog2.Execute = False then
    exit;

  readwriter.Lines.loadfromfile(OpenDialog2.filename);

  iplidx := high(city.IPL);

  for i := 0 to readwriter.Lines.Count - 1 do
  begin

    j := pos('sampobj', lowercase(readwriter.Lines[i]));

    if j = 0 then
      continue; // no CreateObject no cake!

    textparser.setworkspace(readwriter.Lines[i]);

	if textparser.foo.Count = 12 then
    begin

      setlength(city.IPL[iplidx].InstObjects, length(city.IPL[iplidx].InstObjects) + 1);
      city.IPL[iplidx].InstObjects[high(city.IPL[iplidx].InstObjects)] := TINST.Create;

      with city.IPL[iplidx].InstObjects[high(city.IPL[iplidx].InstObjects)] do
      begin

        id   := StrToInt(textparser.indexed(0));
        Name := 'added object!';
		LoadedModelIndex := -1;
		draw_distance:= 500.0;

        int_id      := 0;
        Location[0] := textparser.fltindex(3);
        Location[1] := textparser.fltindex(4);
        Location[2] := textparser.fltindex(5);

        SetQuaternion(textparser.fltindex(6), textparser.fltindex(7), textparser.fltindex(8), textparser.fltindex(9));

        lod := -1;

        haslod  := False;
        rootlod := True;

        added   := True;
        deleted := False;

      end;

    end;

  end;

  mapedited();

end;

procedure TGtaEditor.btn_oldtestgtarClick(Sender: TObject);
{var
  tma, tmn: TMatrix3f;
  x, y:     integer;
}
begin
{
  if codeupdating = True then
    exit;

  if city.IPL[selipl].InstObjects[selitem].added = False then
    exit;

  city.IPL[selipl].InstObjects[selitem].SetGTARotation(
    strtofloat(i_rotx.Text),
    strtofloat(i_roty.Text),
    strtofloat(i_rotz.Text));
}
end;

function gtarot2matrix3x3(x, y, z: single): TMatrix3f;
var
  v5,
  v6,
  v7,
  v8,
  v9,
  v10: double;

  v11,
  v12,
  v13: single;

begin

  v5 := cos(x);
//  LODWORD(this->pos.X) = 0;
//  LODWORD(this->pos.Y) = 0;
//  LODWORD(this->pos.Z) = 0;
  v6 := sin(x);
  v11 := cos(y);
  v7 := sin(y);
  v8 := cos(z);
  v9 := sin(z);
  v12 := v9;
  v10 := v9 * v6;
  v13 := v8 * v6;

  result[0,0] := v8 * v11 - v10 * v7;
  result[0,1] := v13 * v7 + v12 * v11;
  result[0,2] := -(v7 * v5);
  result[1,0] := -(v12 * v5);
  result[1,1] := v8 * v5;
  result[1,2] := v6;
  result[2,0] := v8 * v7 + v10 * v11;
  result[2,1] := v12 * v7 - v13 * v11;
  result[2,2] := v11 * v5;

  {
  this->right.X = v8 * v11 - v10 * v7;
  this->right.Y = v13 * v7 + v12 * v11;
  this->right.Z = -(v7 * v5);
  this->up.X = -(v12 * v5);
  this->up.Y = v8 * v5;
  this->up.Z = v6;
  this->at.X = v8 * v7 + v10 * v11;
  this->at.Y = v12 * v7 - v13 * v11;
  this->at.Z = v11 * v5;
  }

end;

procedure matrix3f2quaternion(m: TMatrix3f; var rx, ry, rz, rw: single);
var
  tr: single;
  S: single;
begin

tr:= m[0,0] + m[1,1] + m[2,2];

if (tr > 0) then begin
  S := sqrt(tr+1.0) * 2; // S=4*rw
  rw := 0.25 * S;
  rx := (m[2,1] - m[1,2]) / S;
  ry := (m[0,2] - m[2,0]) / S;
  rz := (m[1,0] - m[0,1]) / S;
end else if ((m[0,0] > m[1,1]) and (m[0,0] > m[2,2])) then begin
  S := sqrt(1.0 + m[0,0] - m[1,1] - m[2,2]) * 2; // S:=4*rx
  rw := (m[2,1] - m[1,2]) / S;
  rx := 0.25 * S;
  ry := (m[0,1] + m[1,0]) / S;
  rz := (m[0,2] + m[2,0]) / S;
end else if (m[1,1] > m[2,2]) then begin
  S := sqrt(1.0 + m[1,1] - m[0,0] - m[2,2]) * 2; // S:=4*ry
  rw := (m[0,2] - m[2,0]) / S;
  rx := (m[0,1] + m[1,0]) / S;
  ry := 0.25 * S;
  rz := (m[1,2] + m[2,1]) / S;
end else begin
  S := sqrt(1.0 + m[2,2] - m[0,0] - m[1,1]) * 2; // S:=4*rz
  rw := (m[1,0] - m[0,1]) / S;
  rx := (m[0,2] + m[2,0]) / S;
  ry := (m[1,2] + m[2,1]) / S;
  rz := 0.25 * S;
end;
end;

procedure TGtaEditor.gencode();
var
  i, l:   integer;
  ftext:  string;
  center: t3drect;
  realcenter: TVector3f;
  obj: Pobjs;
  quatX: single;
  quatY: single;
  quatZ: single;
  quatW: single;
  tmp: TMatrix3f;
  retextured: boolean;
  code, cars: TStringList;
begin
  retextured := False;

  // Aparte: el cuadro de texto se rehace con cada linea que se le anade.
  code := TStringList.Create;
  cars := TStringList.Create;
  DecimalSeparator := '.';

  ftext := 'CreateObject(%d, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f);';

  if wnd_showcode.Format_ = cfRaw then
    ftext := '%d, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f;';

  if wnd_showcode.Format_ = cfIpl then
    ftext := '%d, %s, 0, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f, %.05f, -1';

  if wnd_showcode.Format_ = cfDynamic then
    ftext := 'CreateDynamicObject(%d, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f, %0.5f);';

  // #1: calculate center of objects, #2: use that as relative coords for stuff.
  if wnd_showcode.Centered then
  begin
    center     := calculatecenterofmapping;
    realcenter := center[0];

    realcenter[0] := realcenter[0] + ((center[1][0] - center[0][0]) * 0.5);
    realcenter[1] := realcenter[1] + ((center[1][1] - center[0][1]) * 0.5);
    realcenter[2] := realcenter[2] + ((center[1][2] - center[0][2]) * 0.5);

  end;

  for L := 0 to high(city.IPL) do
  begin
    for i := 0 to high(city.IPL[L].InstObjects) do
    begin

      with city.IPL[L].InstObjects[i] do
      begin

        if IsRawPos(city.IPL[L].InstObjects[i]) then
        begin
          if (deleted = False) and (wnd_showcode.Format_ in [cfObject, cfDynamic]) then
            code.Add(RAW_PREFIX + RawPosText(city.IPL[L].InstObjects[i], 4));
        end
        else if (deleted = False) and (added = True) then
        begin

          if (id <= 611) and (id >= 400) then
          begin
            cars.add(format('CreateVehicle(%d, %0.4f, %0.4f, %0.4f, %0.4f, %d, %d, %d);', [id, Location[0], Location[1], Location[2], ruz, carcolor1, carcolor2, 100]));
            AddObjectCode(cars, city.IPL[L].InstObjects[i], False, False, True);
          end
          else
          begin

            if wnd_showcode.Centered then
            begin
              if wnd_showcode.Format_ = cfIpl then
              begin
                tmp := gtarot2matrix3x3(Math.degtorad(rux), Math.degtorad(ruy), Math.degtorad(ruz));
                matrix3f2quaternion(tmp, quatX, quatY, quatZ, quatW);

                obj := findIDE(id, False);
                if obj = nil then
		            begin
                  code.Add(format(ftext, [id, 'null', Location[0] - realcenter[0], Location[1] - realcenter[1], Location[2] - realcenter[2], quatX, quatY, quatZ, quatW]));
                end
                else
                begin
                  code.Add(format(ftext, [id, obj.ModelName, Location[0] - realcenter[0], Location[1] - realcenter[1], Location[2] - realcenter[2], quatX, quatY, quatZ, quatW]));
                end
              end
              else
              begin
                if pos('CreateObject', ftext) = 1 then
                  code.Add(StringReplace(format(ftext, [id, Location[0] - realcenter[0], Location[1] - realcenter[1], Location[2] - realcenter[2], rux, ruy, ruz]), ')', drawdistancetext(draw_distance) + ')', []))
                else
                  code.Add(format(ftext, [id, Location[0] - realcenter[0], Location[1] - realcenter[1], Location[2] - realcenter[2], rux, ruy, ruz]));
              end
            end
            else if wnd_showcode.Format_ = cfIpl then
            begin
              tmp := gtarot2matrix3x3(Math.degtorad(rux), Math.degtorad(ruy), Math.degtorad(ruz));
              matrix3f2quaternion(tmp, quatX, quatY, quatZ, quatW);

              obj := findIDE(id, False);
              if obj = nil then
		          begin
                code.Add(format(ftext, [id, 'null', Location[0], Location[1], Location[2], quatX, quatY, quatZ, quatW]));
              end
              else
              begin
                code.Add(format(ftext, [id, obj.ModelName, Location[0], Location[1], Location[2], quatX, quatY, quatZ, quatW]));
              end
            end
            else
            begin
              if pos('CreateObject', ftext) = 1 then
                code.Add(StringReplace(format(ftext, [id, Location[0], Location[1], Location[2], rux, ruy, ruz]), ')', drawdistancetext(draw_distance) + ')', []))
              else
                code.Add(format(ftext, [id, Location[0], Location[1], Location[2], rux, ruy, ruz]));
            end;
            if wnd_showcode.Format_ in [cfObject, cfDynamic] then
            begin
              retextured := retextured or (length(newmaterials) > 0) or (isstatic and (wnd_showcode.Format_ = cfDynamic));
              AddObjectCode(code, city.IPL[L].InstObjects[i], wnd_showcode.Format_ = cfDynamic, wnd_showcode.Format_ = cfDynamic, True);
            end;
          end;
        end;


        if (deleted = True) and (added = False) then
        begin
          // remove map object
          code.Add(format('RemoveBuildingForPlayer(playerid, %d, %0.4f, %0.4f, %0.4f, 0.25);', [id, Location[0], Location[1], Location[2]]));

{
          if lod <> -1 then
						code.Add(format('RemoveBuildingForPlayer(playerid, %d, %0.4f, %0.4f, %0.4f, 0.25); // lod for %d', [city.IPL[selipl].InstObjects[lod].id, city.IPL[selipl].InstObjects[lod].Location[0], city.IPL[selipl].InstObjects[lod].Location[1], city.IPL[selipl].InstObjects[lod].Location[2], id]));
}
        end;

      end;

    end;
  end;

  if retextured then
    code.Insert(0, 'new tmpobjid;');

  wnd_showcode.readwriter.Text := code.Text;
  wnd_showcode.lin_cars.Text   := cars.Text;
  code.Free;
  cars.Free;

end;

procedure TGtaEditor.mi_showcodeClick(Sender: TObject);
begin
  if wnd_showcode.Visible then
    exit;   // ya esta; para rehacerlo tiene su boton
  if inmenu = False then
    closepanels(wnd_showcode);
  gencode();
  wnd_showcode.Open;
end;

procedure TGtaEditor.FormKeyUp(Sender: TObject; var Key: word; Shift: TShiftState);
var
  hk: THotkey;
begin
  if key = HotkeyCode(hkPaste) then
    pasteheld := False;
  for hk := hkTurnLeft to hkBring do
    if key = HotkeyCode(hk) then
      turnheld := False;
  if (key = HotkeyCode(hkPivot)) or (key = HotkeyCode(hkAxes)) or (key = HotkeyCode(hkFullScreen)) then
    turnheld := False;


  if cursorseen = False then
  begin
    ShowCursor(True);
    cursorseen := True;
  end;

  if ((key = VK_RBUTTON) or (key = VK_MENU) or (key = HotkeyCode(hkLook))) and (gcp = True) then
  begin
    // si no, al soltar ALT Windows abriria el menu de la ventana
    if key = VK_MENU then
      key := 0;
    // se puede soltar uno y seguir mirando con otro
    if (GetKeyState(VK_RBUTTON) < 0) or ((HotkeyCode(hkLook) <> 0) and (GetKeyState(HotkeyCode(hkLook)) < 0)) then
      exit;

    endlook;
  end;

  // si no, al soltar Alt Windows abriria el menu de la ventana, que no tiene
  if key = VK_MENU then
    key := 0;
end;

// Si ese punto de la vista no es de la escena: un panel, un icono o el aro de un grupo.
function TGtaEditor.overlayat(x, y: integer): boolean;
begin
  Result := panelat(x, y) or (GroupAt(x, y) > 0) or GroupsButtonAt(x, y);
end;

// Si un panel (los buscadores...) o un icono tapa ese punto de la vista.
function TGtaEditor.panelat(x, y: integer): boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to ControlCount - 1 do
    if Controls[i] is TOverlayPanel then
      Result := Result or TOverlayPanel(Controls[i]).Covers(x, y);
  if (btn_menu <> nil) and btn_menu.Visible then
    Result := Result or PtInRect(btn_menu.BoundsRect, ScreenToClient(GlPanel.ClientToScreen(Point(x, y))));
  if (btn_update <> nil) and btn_update.Visible then
    Result := Result or PtInRect(btn_update.BoundsRect, ScreenToClient(GlPanel.ClientToScreen(Point(x, y))));
  if (btn_axes <> nil) and btn_axes.Visible then
    Result := Result or PtInRect(btn_axes.BoundsRect, ScreenToClient(GlPanel.ClientToScreen(Point(x, y))));
  if (btn_count <> nil) and btn_count.Visible then
    Result := Result or PtInRect(btn_count.BoundsRect, ScreenToClient(GlPanel.ClientToScreen(Point(x, y))));
  if (pivotmark <> nil) and pivotmark.Visible then
    Result := Result or PtInRect(pivotmark.BoundsRect, ScreenToClient(GlPanel.ClientToScreen(Point(x, y))));
  if (hiddenmark <> nil) and hiddenmark.Visible then
    Result := Result or PtInRect(hiddenmark.BoundsRect, ScreenToClient(GlPanel.ClientToScreen(Point(x, y))));
  if caricon <> nil then
    Result := Result or cameraicon.Covers(x, y) or brushicon.Covers(x, y) or pathicon.Covers(x, y) or caricon.Covers(x, y);
end;

function TGtaEditor.cursorinview: boolean;
var
  rect: Trect;
  ncp:  Tpoint;
begin
  GetWindowRect(GlPanel.handle, rect);

  GetCursorPos(ncp);

  Result := inmenu = False; // con el menu abierto, las flechas son suyas

  if ((ncp.x < rect.left) or (ncp.x > rect.right)) or ((ncp.y < rect.top) or (ncp.y > rect.bottom)) then
    Result := False;

  // escribiendo en un panel, o encima de el, las flechas no mueven el objeto
  if (ActiveControl <> GlPanel) and (ActiveControl is TCustomEdit) or
    overlayat(ncp.x - rect.left, ncp.y - rect.top) then
    Result := False;
end;

procedure TGtaEditor.a2mp;
begin
  mmp := mmp * Power(1.01, framescale);
  if mmp > 200 then
    mmp := 200;
end;

procedure TGtaEditor.btn_sosClick(Sender: TObject);
begin
  if inmenu = False then
    closepanels(wnd_main);
  wnd_main.ShowSub(2);
end;

procedure TGtaEditor.ThreadedTimer3Timer(Sender: TObject);
begin

  // Mientras se mueve un objeto, el panel se actualiza 10 veces por segundo.
  if panelpending and (selipl > 0) then
    updateeditorfromipl;

  if pnl_addide.Visible = True then
    exit;

  UnloadUnneededTextures;
end;

procedure TGtaEditor.btn_randomthingsClick(Sender: TObject);
{var
  i, l: integer;
}
begin
  // mass translation of added objs
{
  for L := 0 to high(city.IPL) do
  begin
    for i := 0 to high(city.IPL[L].InstObjects) do
    begin

      with city.IPL[L].InstObjects[i] do
      begin

          if (deleted = false) and (added = true) then begin

            // 1284.53, 2090.80, 1235.45
            // -567.52 -2928.91 0.00

            Location[0]:= Location[0] - 1284 - 550;
            Location[1]:= Location[1] - 6000;

        end;

      end;

    end;
  end;
}
end;

procedure TGtaEditor.cb_nvcClick(Sender: TObject);
begin
  nightmode := cb_nvc.Checked;
  UnloadUnneededModels(True);
end;

// Selecciona un objeto creado, solo o, con more, ademas de los que hubiera.
procedure TGtaEditor.selectcreated(item: integer; more: boolean);
var
  line: string;
begin
  if objectexists(high(city.IPL), item) = False then
    exit;
  line := format('%d %d', [high(city.IPL), item]);
  // nunca se mezclan con los del mapa del juego
  if (more = False) or (objectexists(selipl, selitem) and (selipl <> high(city.IPL))) then
    lb_selection.Items.Clear;
  if lb_selection.Items.IndexOf(line) = -1 then
    lb_selection.Items.Add(line);
  selipl  := high(city.IPL);
  selitem := item;
  city.IPL[selipl].InstObjects[selitem].unseen := False;   // elegido en una lista
  refreshselectedobjectineditors;
end;

procedure TGtaEditor.insertobject(ide: integer; px, py, pz: single; aligned: boolean);
var
  iplidx: integer;
begin

  if (length(city.IPL) = 0) then
    exit;

  iplidx := high(city.IPL);

  setlength(city.IPL[iplidx].InstObjects, length(city.IPL[iplidx].InstObjects) + 1);

  //  outputdebugstring(PChar(format('added +1 inst for: %d, added inst idx is now %d', [iplidx, high(city.IPL[iplidx].InstObjects)])));

  city.IPL[iplidx].InstObjects[high(city.IPL[iplidx].InstObjects)] := TINST.Create;

	selipl  := iplidx;
	selitem := high(city.IPL[iplidx].InstObjects);

	makeundogroup();
  makeundo(selipl, selitem, 0, 'added object');

	lb_selection.items.clear;
	lb_selection.items.add(format('%d %d', [selipl, selitem]));

  with city.IPL[iplidx].InstObjects[high(city.IPL[iplidx].InstObjects)] do
  begin

    id   := ide;
    Name := 'added object!';
    LoadedModelIndex := -1;

    int_id      := 0;
    Location[0] := px;
    Location[1] := py;
    Location[2] := pz;

    rx := 0;
    ry := 0;
    rz := 0;
    rw := 1;

    rux := 0;
    ruy := 0;
    ruz := 0;
    if aligned and WorkAxes.Active then
      SetGTARotation(clamp360(WorkAxes.Angle(0)), clamp360(WorkAxes.Angle(1)), clamp360(WorkAxes.Angle(2)));

    lod := -1;

    haslod  := False;
    rootlod := True;

    added   := True;
    deleted := False;

  end;

  // map has been edited.
  mapedited();
  mousecontrol := False;

  refreshselectedobjectineditors();

  addrecent(ide);
  saveeditorinfo();

end;

procedure TGtaEditor.btn_addnewobjClick(Sender: TObject);
var
  stringhere: string;
  modelid:    integer;
begin

  if (mouse3d[0] = 0) and (mouse3d[1] = 0) and (mouse3d[2] = 0) then
  begin
    ShowMessage('Click where you want to add object first, or just point at some place and press ' + HotkeyText(hkInsert) + '.');
    exit;
  end;

  // propone repetir el ultimo colocado
  if recents.Count > 0 then
    stringhere := recents[recents.Count - 1]
  else
  begin
    stringhere := '2000';
  end;

  if InputQuery('Add object', 'Enter IDE number', stringhere) = True then
  begin
    modelid := strtointdef(stringhere, 2000);

    if (modelid >= 0) and (modelid < 20000) then
    begin
      insertobject(modelid, mouse3d[0], mouse3d[1], mouse3d[2], True);
    end
    else
    begin
      ShowMessage('Invalid IDE number');
    end
  end;

  GlPanel.SetFocus;

end;

procedure TGtaEditor.renderoneClick(Sender: TObject);
begin

  u_edit.prefabextrastr := '_southnorth';
  rotation_x_axis := 0;
  rotation_y_axis := 0; // profile south-north
  renderpredabbtnClick(renderpredabbtn);

  u_edit.prefabextrastr := '_eastwest';
  rotation_x_axis := 90;
  rotation_y_axis := 0; // profile east-west
  renderpredabbtnClick(renderpredabbtn);

  u_edit.prefabextrastr := '_topbottom';
  rotation_x_axis := -90;
  rotation_y_axis := -90; // profile top-bottom
  renderpredabbtnClick(renderpredabbtn);

  u_edit.prefabextrastr := '_iso1';
  rotation_x_axis := -40;
  rotation_y_axis := -40; // isometrical 1
  renderpredabbtnClick(renderpredabbtn);

  u_edit.prefabextrastr := '_iso2';
  rotation_x_axis := 40;
  rotation_y_axis := -40; // isometrical 2
  renderpredabbtnClick(renderpredabbtn);

  u_edit.prefabextrastr := '';

end;

procedure TGtaEditor.btn_renderrangesClick(Sender: TObject);
var
  i: integer;
begin

  // check: lod_

  for i := StrToInt(Edit5.Text) to StrToInt(Edit6.Text) do
  begin
    addidetext.Text := IntToStr(i);
    renderoneClick(renderone);
  end;
end;

procedure TGtaEditor.btn_addprefabokClick(Sender: TObject);
begin
  addrecent(StrToIntDef(addidetext.Text, -1));
  pnl_addide.hide;
  GlPanel.Align := alClient;

  saveeditorinfo();
end;

procedure TGtaEditor.btn_gtfoaddideClick(Sender: TObject);
begin
  pnl_addide.hide;
  GlPanel.Align := alClient;
end;

procedure TGtaEditor.addidetextChange(Sender: TObject);
begin
  prefabrenderid := addidetext.Text;
  renderpredabbtnClick(renderpredabbtn);
end;

procedure TGtaEditor.btndecClick(Sender: TObject);
begin
  addidetext.Text := IntToStr(StrToInt(addidetext.Text) - 1);
  if (StrToInt(addidetext.Text) < 0) then
    addidetext.Text := '0';
end;

procedure TGtaEditor.btnincClick(Sender: TObject);
begin
  addidetext.Text := IntToStr(StrToInt(addidetext.Text) + 1);
end;

// Vuelve a leer los modelos: su luz va guardada en sus listas de dibujado.
procedure TGtaEditor.reloadmodels;
begin
  UnloadUnneededModels(True);
end;

procedure TGtaEditor.cb_mode_nolightingClick(Sender: TObject);
begin
  UnloadUnneededModels(True);
end;

procedure TGtaEditor.SpeedButton2Click(Sender: TObject);
var
  i: integer;
  list: TStringList;
begin
  if inmenu = False then
    closepanels(wnd_log);
  list := TStringList.Create;   // aparte: linea a linea seria lento
  if GtaObject <> nil then

  for i := GtaObject.ComponentCount - 1 downto 0 do
    if GtaObject.Components[i] <> nil then
    begin

      if GtaObject.Components[i] is TTxdUnit then
        list.Add(format('Texture: %s, ref: %d', [(GtaObject.Components[i] as TTxdUnit).filename, (GtaObject.Components[i] as TTxdUnit).refcount]));


      if GtaObject.Components[i] is TColObject then
        list.Add(format('Collision: %s', [(GtaObject.Components[i] as TColObject).Name]));

      if GtaObject.Components[i] is TDFFUnit then
      begin
        if (GtaObject.Components[i] as TDFFUnit).model = nil then
          continue;

        list.Add(format('Model: %s, IDE: %d, texture: %d', [(GtaObject.Components[i] as TDFFUnit).model.filenint, (GtaObject.Components[i] as TDFFUnit).IDE, (GtaObject.Components[i] as TDFFUnit).txdref]));

      end;

    end;

  logger.Lines.AddStrings(list);
  list.Free;
  wnd_log.Open;
end;

// Guarda (save) o recupera las barras y casillas de "Editor Options" que son controles del
// formulario. Lo que no esta en el registro se queda como viene de fabrica.
procedure TGtaEditor.formoptions(reg: TRegistry; save: boolean);
const
  CAMERA_KEYS: array[TCameraSetting] of string = ('camera_slow', 'camera_fast', 'camera_accel', 'camera_look');
var
  setting: TCameraSetting;

  procedure Bar(const name: string; control: TTrackbar_32);
  begin
    if save then
      reg.WriteInteger(name, control.Position)
    else if reg.ValueExists(name) then
      control.Position := reg.ReadInteger(name);   // se queda entre su minimo y su maximo
  end;

  procedure Box(const name: string; control: TCheckBox);
  begin
    if save then
    begin
      if control.Enabled then   // sin colisiones cargadas, las suyas se apagan solas
        reg.WriteBool(name, control.Checked);
    end
    else if reg.ValueExists(name) then
      control.Checked := reg.ReadBool(name);
  end;

begin
  Bar('lod_factor', lodaggresivity);
  Bar('draw_distance', drawdistance);
  Bar('stream_limit', streamlimit);
  Box('load_textures', box_tex);
  Box('show_lods', cb_showlod);
  Box('cull_zones', cb_cullzones);
  Bar('water_r', waterr);
  Bar('water_g', waterg);
  Bar('water_b', waterb);
  Bar('water_alpha', watera);
  Bar('water_speed', Trackbar_321);
  Box('water_animated', btn_animatewater);
  Box('water_solid', CheckBox2);
  Box('correct_alpha', cb_realrendering);
  Box('ambient_light', cb_ambient);
  Bar('ambient_level', Trackbar_322);
  Box('no_vertex_light', cb_mode_nolighting);
  Box('night_colors', cb_nvc);
  Box('show_colls', cb_showcoll);
  Box('wire_colls', cb_wire);
  for setting := Low(TCameraSetting) to High(TCameraSetting) do
    if save then
      reg.WriteInteger(CAMERA_KEYS[setting], CameraSettings[setting])
    else if reg.ValueExists(CAMERA_KEYS[setting]) then
      CameraSettings[setting] := EnsureRange(reg.ReadInteger(CAMERA_KEYS[setting]), CAMERA_MIN[setting], CAMERA_MAX[setting]);
end;

procedure TGtaEditor.saveeditorinfo;
var
	part: TRulerPart;
	off: integer;
	reg: Tregistry;
begin

	Reg := TRegistry.Create;
	Reg.RootKey := HKEY_CURRENT_USER;
	Reg.OpenKey(editor_regkey, true);
	Reg.writebool('autokeys', mouseauto);
	Reg.writebool('show_axis', cb_axis.checked);
	Reg.writebool('axis_follow', cb_axisfollow.checked);
	Reg.writebool('show_effects', cb_effects.checked);
	Reg.writebool('show_notes', opt_tagnotes);
	Reg.writebool('show_static', opt_tagstatic);
	Reg.writebool('show_groups', opt_showgroups);
	Reg.writeinteger('group_names', Ord(opt_groupnames));
	Reg.writebool('game_light', opt_gamelight);
	Reg.writebool('prelight_fix', opt_prelightfix);
	Reg.writeinteger('game_weather', opt_weather);
	Reg.writeinteger('game_hour', opt_hour);
	Reg.writebool('game_inside', opt_inside);
	Reg.writeinteger('world_map', Ord(opt_worldmap));
	Reg.writebool('place_view', opt_placeview);
	Reg.writeinteger('show_hitbox', Ord(opt_hitbox));
	Reg.writeinteger('brush_size', Painter.Radius);
	Reg.writeinteger('brush_strength', Painter.Strength);
	Reg.writebool('brush_turn', Painter.RandomTurn);
	Reg.writebool('brush_slope', Painter.FollowSlope);
	Reg.writebool('brush_keep', Painter.KeepAdding);
	Reg.writeinteger('brush_rate', Painter.Rate);
	Reg.writestring('brush_objects', Painter.KindsText);
	Reg.writebool('brush_group', Painter.Group <> NO_GROUP);
	Reg.writestring('path_settings', PathMaker.SettingsText);
	Reg.writeinteger('raw_vehicle', RawPlacer.Vehicle);
	Reg.writebool('show_objanim', cb_objanim.checked);
	Reg.writebool('snap_created', Snapper.Mine);
	Reg.writebool('snap_map', Snapper.Map);
	Reg.writeinteger('ruler', Ord(Ruler.Mode));
	Reg.writebool('ruler_magnet', Ruler.Magnet);
	Reg.writebool('pivot_turn', Pivot.Around);
	Reg.writebool('axes_slope', WorkAxes.Slope);
	Reg.writebool('full_screen', FullScreen.Active);
	off := 0;
	for part := Low(TRulerPart) to High(TRulerPart) do
		if (part in Ruler.Parts) = False then
			off := off or (1 shl Ord(part));
	Reg.writeinteger('ruler_off', off);
	formoptions(Reg, True);

	Reg.writestring('nudge_step', FloatToStr(nudgemp));
	Reg.writestring('nudge_step_rotation', FloatToStr(nudgerotmp));

	Reg.CloseKey;

  recents.SaveToFile(ChangeFileExt(application.exename, '_objects'));
end;

// Pone el objeto como el ultimo usado. No guarda la lista: ver saveeditorinfo.
procedure TGtaEditor.addrecent(id: integer);
const
  MAX_RECENT = 200;
var
  i: integer;
begin
  if (id < 0) or (id = SKIN_ID) then
    exit;
  i := recents.IndexOf(IntToStr(id));
  if i <> -1 then
    recents.Delete(i);
  recents.Add(IntToStr(id));
  while recents.Count > MAX_RECENT do
    recents.Delete(0);
  if wnd_objfinder <> nil then
    wnd_objfinder.RecentChanged;
end;

// Pone en "Recent" lo que se acaba de elegir en la vista: lb_selection desde la linea first.
// Devuelve como llamar a los que no estaban ya, para el aviso, o ''.
function TGtaEditor.recentselected(first: integer): string;
var
  i, ipl, item, count, last: integer;
begin
  Result := '';
  count  := 0;
  last   := 0;
  for i := Max(first, 0) to lb_selection.Items.Count - 1 do
  begin
    textparser.setworkspace(lb_selection.Items[i]);
    ipl  := textparser.intindex(0);
    item := textparser.intindex(1);
    if objectexists(ipl, item) = False then
      continue;
    with city.IPL[ipl].InstObjects[item] do
    begin
      // las piezas no: se coloca el prefab, no ellas
      if (id = SKIN_ID) or rawcar or (prefab > 0) or (findIDE(id, False) = nil) then
        continue;
      if recents.IndexOf(IntToStr(id)) = -1 then
      begin
        Inc(count);
        last := id;
      end;
      addrecent(id);
    end;
  end;
  if count = 0 then
    exit;
  Result := selectionname(count, last);
  try
    recents.SaveToFile(ChangeFileExt(application.exename, '_objects'));
  except
    on EStreamError do ;   // se vuelve a intentar al cerrar
  end;
end;

procedure TGtaEditor.opentexfinder;
begin
  TextureFinder;
  if wnd_materials = nil then
    wnd_materials := Twnd_materials.Create(Self);
  closepanels(wnd_texfinder);
  wnd_texfinder.Open;
end;

procedure TGtaEditor.openworldmap;
begin
  if wnd_worldmap = nil then
    wnd_worldmap := Twnd_worldmap.Create(Self);
  closepanels(wnd_worldmap);
  if wnd_worldmap.Visible then
    wnd_worldmap.HidePanel
  else
    wnd_worldmap.Open;
end;

procedure TGtaEditor.openobjfinder(swap, vehicles: boolean);
begin
  if wnd_objfinder = nil then
    wnd_objfinder := Twnd_objfinder.Create(Self);
  closepanels(wnd_objfinder);
  wnd_objfinder.Open(swap, vehicles);
end;

function TGtaEditor.getcameracmds: string;
begin
  Result := format('SetPlayerCameraPos(playerid, %0.4f, %0.4f, %0.4f);' + LineEnding + 'SetPlayerCameraLookAt(playerid, %0.4f, %0.4f, %0.4f);', [
    Camera.Position[0], Camera.Position[1], Camera.Position[2],
    Camera.View[0], Camera.View[1], Camera.View[2]]);
end;

procedure TGtaEditor.mapedited;
begin
  mapopen := True;
  btn_ipl.Enabled := True;
end;

{ Mueve la camara libre segun el raton y las teclas de esta imagen. Usa keys, que
  Idle acaba de leer. Soltar el boton no la para en seco: frena sola. }
procedure TGtaEditor.updatefreecamera;
var
  now, freq: int64;
  dt:     double;
  rect:   Trect;
  middle, mpos: Tpoint;
  forward, side: integer;
  fly: boolean;    // con el boton derecho: acelera, y mas con hkFast. Con Alt solo se mira

  function Held(hk: THotkey): integer;
  begin
    // mirando con Alt, si Alt con esa tecla es otra accion, no se mueve
    Result := Ord(HotkeyHeld(hk, keys) and (fly or (keys[VK_MENU] <= 13) or (HotkeyOf(HotkeyCode(hk), [ssAlt]) = hkNone)));
  end;

  procedure ReadKeys;
  begin
    forward := Held(hkForward) - Held(hkBack);
    side    := Held(hkRight) - Held(hkLeft);
  end;

begin
  QueryPerformanceCounter(now);
  QueryPerformanceFrequency(freq);
  dt := (now - lastcamtick) / freq;
  lastcamtick := now;
  framescale  := EnsureRange(dt * 60, 0.05, 6);

  forward := 0;
  side    := 0;
  fly     := gcp and (keys[VK_RBUTTON] > 13);

  if gcp = True then
    if fly or HotkeyHeld(hkLook, keys) then
    begin
      GetWindowRect(GlPanel.handle, rect);
      middle.x := (rect.left + rect.right) div 2;
      middle.y := (rect.top + rect.bottom) div 2;
      GetCursorPos(mpos);
      if (mpos.x <> middle.x) or (mpos.y <> middle.y) then
      begin
        FreeCamera.Look(mpos.x - middle.x, mpos.y - middle.y);
        SetCursorPos(middle.x, middle.y);
      end;

      ReadKeys;
    end
    else
    begin
      // se solto con otra ventana delante y no llego el aviso
      gcp := False;
      GlPanel.Cursor := crDefault;
    end;

  // Sin el boton derecho se mueve despacio y a velocidad constante.
  if (gcp = False) and (GetForegroundWindow = Handle) and shortcutsallowed and
    (keys[vk_control] <= 13) and (keys[VK_MENU] <= 13) then
    ReadKeys;

  FreeCamera.Update(Camera, dt, forward, side, fly and HotkeyHeld(hkFast, keys), (fly = False) and ((forward <> 0) or (side <> 0)));
end;

procedure TGtaEditor.btn_prefabresetzoomClick(Sender: TObject);
begin
  zoomadd := 0;
end;

procedure TGtaEditor.inp_searchideChange(Sender: TObject);
var
	iide, ii: longword;
	nidx: integer;
begin

	list_ideall.Items.BeginUpdate;
	list_ideall.Items.Clear;

	for iide := 0 to high(mainidelist) do begin

		if mainidelist[iide] = nil then continue;

		with TOBJS(mainidelist[iide]) do begin
				if ((inp_searchide.Text = '') or  ((Pos(inp_searchide.Text, ModelName) <> 0)) and (Pos('lod', lowercase(ModelName)) = 0)) then
				begin

					if cb_bysize.Checked = True then
						if city.idemapping[iide] <> nil then
						begin

							if (rb_bigger.Checked = True) then
							begin
								if (city.idemapping[iide] as TIDEinforecord).collbounds.radius < strtofloat(inp_bysizer.Text) then
									continue
								else
								if (city.idemapping[iide] as TIDEinforecord).collbounds.radius > strtofloat(inp_bysizer.Text) then
									continue;
							end;
						end;


					nidx:= list_ideall.Items.Add(IntToStr(iide) + ',' + ModelName);

			end;

		end;

	end;

	list_ideall.Items.Endupdate;

end;

procedure TGtaEditor.list_ideallClick(Sender: TObject);
begin

  if list_ideall.ItemIndex = -1 then
    exit;

  textparser.setworkspace(list_ideall.items[list_ideall.ItemIndex]);

  addidetext.Text := textparser.indexed(0);
  addidedesc.Text := textparser.indexed(1);
end;

procedure TGtaEditor.refreshselectedobjectineditors;
var
  L, i, collindex: integer;
  obj: Pobjs;
  lmi, realptr: integer;
  data: TStringList;
begin
  CompleteSelection(lb_selection.Items);   // de un prefab, todas las piezas

  lmi := -1;

  obj := findIDE(city.IPL[selipl].InstObjects[selitem].id, False);

  if obj = nil then
    exit;

  lmi := city.IPL[selipl].InstObjects[selitem].LoadedModelIndex;

  sel_ide := obj.ID;

  data := TStringList.Create;

  updateeditorfromipl;

  data.Add('Name: ' + obj.ModelName);
  data.Add(format('ID: %d', [obj.ID]));
  if obj.modelinimg <> -1 then
    data.Add('Model: ' + obj.ModelName + '.dff (' + extractfilename(city.imgfile[obj.modelinimg]) + ')')
  else
    data.Add('Model: ' + obj.ModelName + '.dff (unknown)');
  if obj.txdinimg <> -1 then
    data.Add('Textures: ' + obj.TextureName + '.txd (' + extractfilename(city.imgfile[obj.txdinimg]) + ')')
  else
    data.Add('Textures: ' + obj.TextureName + '.txd (unknown)');
  data.Add(format('Interior: %d', [city.IPL[selipl].InstObjects[selitem].int_id]));
  data.Add(format('Item: %d %s', [selitem, extractfilename(city.IPL[selipl].filename)]));
  if city.IPL[selipl].InstObjects[selitem].lod <> -1 then
    data.Add(format('LOD: item %d, ID %d', [city.IPL[selipl].InstObjects[selitem].lod, city.IPL[selipl].InstObjects[city.IPL[selipl].InstObjects[selitem].lod].id]));
  data.Add('');

  if city.idemapping[city.IPL[selipl].InstObjects[selitem].id] <> nil then
  begin

    with city.idemapping[city.IPL[selipl].InstObjects[selitem].id] as TIDEinforecord do
    begin

      if lmi <> -1 then
      begin
        if (GtaObject.Components[lmi] as TDFFUnit).collref <> nil then
          realptr := integer((GtaObject.Components[lmi] as TDFFUnit).collref)
        else
        begin

          collindex := IsCollLoaded(obj.ModelName);

		  if collindex <> -1 then
            (GtaObject.Components[lmi] as TDFFUnit).collref := TColObject(gtaobject.Components[collindex]);

          realptr := 0;
        end;
      end;

			data.Add(format('Collision radius: %0.2f', [collbounds.radius]));
			data.Add(format('Collision file: %s', [collname]));
			data.Add(format('Collision collection: %s', [collectionname]));

			data.Add('');
			for i := 0 to 30 do
				if bitunit.IsBitSet(city.IDE[idefile].objects[ideitem].Flags, i) then
					data.Add('Flag: ' + FlagText(i));

    end;

  end;

  data.Add('');
  materials := data;
  if (lmi <> -1) and (TDFFUnit(GtaObject.Components[lmi]).model <> nil) then   // puede haberse descargado
    TDFFUnit(GtaObject.Components[lmi]).model.glDraw(nil, True, 0, nightmode, false);
  data.Add('');

  lmi := city.IPL[selipl].InstObjects[selitem].LoadedModelIndex;

  if lmi <> -1 then
  begin

    if (GtaObject.Components[lmi] as TDFFUnit).txdref <> -1 then
      if GtaObject.Components[(GtaObject.Components[lmi] as TDFFUnit).txdref] <> nil then
        for i := 0 to high((GtaObject.Components[(GtaObject.Components[lmi] as TDFFUnit).txdref] as TtxdUnit).texture.textures) do
          data.Add('Texture: ' + (GtaObject.Components[(GtaObject.Components[lmi] as TDFFUnit).txdref] as TtxdUnit).texture.textures[i].Name);
  end;

  if wnd_info.Memo.Lines.Text <> data.Text then
    wnd_info.Memo.Lines.Assign(data);
  data.Free;
  refreshtexturegallery;

end;

// Muestra las texturas del objeto seleccionado: primero las que usa su modelo y
// despues el resto de su TXD. Con el panel cerrado solo vacia la galeria.
procedure TGtaEditor.refreshtexturegallery;
var
  i, j, k, lmi: integer;
  unit3d: TDFFUnit;
  used: TStringList;
  texname, maintxd: string;
  main: Ttxdloader;

  // Busca en un TXD compartido, igual que hace el dibujado del modelo.
  function addshared(source: Ttxdloader; const sourcename: string): boolean;
  var
    glid: gluint;
  begin
    Result := False;
    if source = nil then
      exit;
    glid := source.findglid(texname);
    Result := glid <> 0;
    if Result then
      texturegallery.AddTexture(texname, sourcename, glid, True);
  end;

  function addglobal: boolean;
  var
    g: integer;
  begin
    Result := False;
    if city.globaltextures <> nil then
      for g := 0 to city.globaltextures.Count - 1 do
        if addshared(TTxdUnit(city.globaltextures[g]).texture, TTxdUnit(city.globaltextures[g]).filename) then
        begin
          Result := True;
          exit;
        end;
  end;

begin

  texturegallery.Clear;

  if (wnd_info.Visible = False) or (city = nil) or (selipl = 0) then
  begin
    texturegallery.EndLoad('No object selected.');
    exit;
  end;

  lmi := city.IPL[selipl].InstObjects[selitem].LoadedModelIndex;
  if lmi = -1 then
  begin
    texturegallery.EndLoad('Model not loaded yet, select it again.');
    exit;
  end;

  unit3d := GtaObject.Components[lmi] as TDFFUnit;
  main   := nil;
  if unit3d.txdref <> -1 then
  begin
    main    := (GtaObject.Components[unit3d.txdref] as TTxdUnit).texture;
    maintxd := (GtaObject.Components[unit3d.txdref] as TTxdUnit).filename + '.txd';
  end;

  used := TStringList.Create;
  try
    used.Sorted     := True;
    used.Duplicates := dupIgnore;
    if unit3d.model <> nil then
      for i := 0 to high(unit3d.model.Clump) do
        for j := 0 to high(unit3d.model.Clump[i].GeometryList.Geometry) do
          with unit3d.model.Clump[i].GeometryList.Geometry[j].MaterialList do
            for k := 0 to high(Material) do
              if Material[k].Texture.Name <> '' then
                used.Add(lowercase(Material[k].Texture.Name));

    for i := 0 to used.Count - 1 do
    begin
      texname := used[i];
      if not addshared(main, maintxd) then
        if not addshared((GtaObject.Components[vehicletxd] as TTxdUnit).texture, 'vehicle.txd') then
          if not addglobal then
            texturegallery.AddTexture(texname, '', 0, True);
    end;

    if main <> nil then
      for i := 0 to high(main.textures) do
        if used.IndexOf(lowercase(main.textures[i].Name)) = -1 then
          texturegallery.AddTexture(main.textures[i].Name, maintxd, main.textures[i].gltex, False);
  finally
    used.Free;
  end;

  texturegallery.EndLoad('This object has no textures.');
  wnd_info.MarkSaved;

end;

procedure TGtaEditor.pleaseloadmethis(ide: integer);
begin

{
if ide = 400 then begin
  outputdebugstring(pchar('list: ' + loadnext.GetText));
end;
}
{
  if rendermodel(ide) = -1 then begin
    outputdebugstring('a-ha!');
    exit; // it is ALREADY LOADED ffs.
  end;
}
  loadnext.add(IntToStr(ide));
end;

procedure TGtaEditor.btn_newton_aClick(Sender: TObject);
var
  i, j, skiptil: integer;
  ide, spherecount: integer;
  parser:   TStrings;
  mkoffset: TMatrix4f;
  spheres:  array[0..255] of PNewtonCollision;
  cachefile: Tmemorystream;
begin

for ide:= 4 to 2000 do begin

	if FileExists(working_gta_dir + '\gta_shapes\' + inttostr(ide) + '.nsg') then begin
		cachefile := Tmemorystream.Create;
		cachefile.loadfromfile(working_gta_dir + '\gta_shapes\' + inttostr(ide) + '.nsg');
		newtonshapes[ide][0] := NewtonCreateCollisionFromSerialization(nworld, cacheread, cachefile);
		cachefile.Free;
	end;

	if FileExists(working_gta_dir + '\gta_shapes\' + inttostr(ide) + '.nsm') then begin
		cachefile := Tmemorystream.Create;
		cachefile.loadfromfile(working_gta_dir + '\gta_shapes\' + inttostr(ide) + '.nsm');
		newtonshapes[ide][1] := NewtonCreateCollisionFromSerialization(nworld, cacheread, cachefile);
		cachefile.Free;
	end;

end;

{
  parser := TStringList.Create;
  parser.LoadFromFile(extractfiledir(application.exename) + '\cars_coll_spheres.txt');

  skiptil := -1;

  for i := 0 to parser.Count - 1 do
  begin

    if skiptil >= i then
      continue;

    textparser.setworkspace(parser.Strings[i]);

    ide     := textparser.intindex(1);
    spherecount := textparser.intindex(2);
    skiptil := i + spherecount;

    if (spherecount > 0) then
    begin

      for j := 1 to spherecount do
      begin
        textparser.setworkspace(parser.Strings[i + j]);

        // build offset matrix.
		mkoffset := identity;
		mkoffset[3, 0] := textparser.fltindex(0);
		mkoffset[3, 1] := textparser.fltindex(1);
		mkoffset[3, 2] := textparser.fltindex(2);

		// build the sphere with specified offset matrix.
        spheres[j - 1] := NewtonCreateSphere(nworld, textparser.fltindex(3), textparser.fltindex(3), textparser.fltindex(3), 0, @mkoffset[0, 0]);

      end;

      // build the compound shape.
      newtonshapes[ide] := NewtonCreateCompoundCollision(nworld, spherecount, spheres[0], 0);
	end;

  end;

  parser.Free;
}

end;

procedure DebugShowGeometryCollision_POLY(const body: PNewtonBody; vertexCount: integer; const FaceArray: PFloat; faceId: integer); cdecl;
var
  i: integer;

  procedure rendervertex(const num: integer);
  begin
    glVertex3fv(pointer(integer(FaceArray) + num * 12));
  end;

begin

  glBegin(gl_polygon);

  for i := 0 to vertexCount - 1 do
  begin
    rendervertex(i);
  end;

  glend;
end;

// show rigid body collision geometry
procedure DebugShowBodyCollision_POLY(const body: Pnewtonbody; userData: pointer); cdecl;
var
  tempmatrix: TMatrix;
  material: PNewtonCollision;
  buffer: array[0..1024] of byte;
  colsptr: pointer;
  coltype: integer;
  compounds: array[0..1024] of PNewtonCollision;
  compoundcnt: integer;
  i: integer;
  f: file;
begin

  NewtonBodyGetMatrix(body, @tempmatrix);

  NewtonCollisionGetInfo(NewtonBodyGetCollision(body), @buffer);
  move(buffer[64], coltype, 4);
  // beta 19 public release adds +4
  move(buffer[72 + 4], compoundcnt, 4);
  move(buffer[76 + 4], colsptr, 4);

  if coltype = SERIALIZE_ID_COMPOUND then
  begin

    CopyMemory(@compounds, colsptr, compoundcnt * 4);

    for i := 0 to compoundcnt - 1 do
    begin
      glColor3ubv(@compounds[i]);
	  NewtonCollisionForEachPolygonDo(compounds[i], @tempmatrix, @DebugShowGeometryCollision_POLY, nil);
    end;

  end
  else
  begin
    material := NewtonBodyGetCollision(body);
    glColor3ubv(@material);
    NewtonCollisionForEachPolygonDo(NewtonBodyGetCollision(body), @tempmatrix, @DebugShowGeometryCollision_POLY, nil);
  end;

end;

procedure TGtaEditor.btn_buildworldClick(Sender: TObject);
var
  i:     integer;
  cl:    TStrings;
  carofs, carofs2: vectortypes.Tmatrix4f;
  rot:   vectortypes.Tmatrix4f;
  rot2:  vectortypes.Tmatrix4f;
  rot3:  vectortypes.Tmatrix4f;
  xx, xy, xz, xw, yy, yz, yw, zz, zw: single;
  Axis, temp: Tvector3f;
  tma:   TMatrix3f;
  quat:  array[0..3] of single;
  quat2: TQuaternion;
  x, y, z, w, s, Angle: single;
begin

	// todo: support virtual worlds

  cl := TStringList.Create;
  cl.LoadFromFile('C:\Documents and Settings\Jernej\Desktop\PSRVR\samp\scriptfiles\cars.txt');

  NewtonDestroyAllBodies(nworld);

  for i := 0 to cl.Count - 1 do
  begin

    textparser.setworkspace(cl.Strings[i]);

    if textparser.foo.Count < 5 then
      continue;

    carofs := IdentityHmgMatrix;

    quat[0] := textparser.fltindex(8);
    quat[1] := textparser.fltindex(9);
    quat[2] := textparser.fltindex(10);
    quat[3] := textparser.fltindex(11);
{
    quat2.ImagPart[0]:= quat[0];
    quat2.ImagPart[1]:= quat[1];
    quat2.ImagPart[2]:= quat[2];
    quat2.RealPart:= quat[3];

    carofs:= geometry.QuaternionToMatrix(quat2);
}

    // preprocess quarternion rotations
    X := quat[0];
    Y := quat[1];
    Z := quat[2];
    W := -quat[3];
    S := Sqrt(1.0 - W * W);

    // divide by zero
    if not (S = 0) then
    begin
      Axis[0] := X / S;
      Axis[1] := Y / S;
      Axis[2] := Z / S;
      Angle   := 2 * geometry.ArcCos(W);

      if not (Angle = 0) then
      begin
        carofs := CreateGlRotateMatrix(Angle * 180 / Pi, Axis[2], Axis[1], Axis[0]);
      end;
    end;

    rot := carofs;

	carofs[3, 0] := textparser.fltindex(2);
    carofs[3, 1] := textparser.fltindex(3);
	carofs[3, 2] := textparser.fltindex(4);

    Memo1.Lines.Clear;
	Memo1.Lines.Add(format('%0.4f %0.4f %0.4f', [carofs[0][0], carofs[0][1], carofs[0][2]]));
	Memo1.Lines.Add(format('%0.4f %0.4f %0.4f', [carofs[1][0], carofs[1][1], carofs[1][2]]));
	Memo1.Lines.Add(format('%0.4f %0.4f %0.4f', [carofs[2][0], carofs[2][1], carofs[2][2]]));

	if (newtonshapes[textparser.intindex(1)][0] <> nil) then
		newtonvehicles[textparser.intindex(0)] := NewtonCreateBody(nworld, newtonshapes[textparser.intindex(1)][0], @carofs[0, 0])
	else
		Memo1.Lines.Add(format('vehicle %d has no shape for %d', [textparser.intindex(0), textparser.intindex(1)]));

	//create newton bodies -> newtonvehicles

  end;

  cl.Free;

end;

procedure NewtonWorldForEachBodyDo(const newtonWorld: PNewtonWorld; callback: PNewtonBodyIterator);
var
  thebody:  PNewtonBody;
  mtr:      Tmatrix4f;
  Location: TVector3f;
  temp:     Tvector3f;
  distance: single;
begin

  thebody := NewtonWorldGetFirstBody(newtonWorld);

  while thebody <> nil do
  begin

    NewtonBodyGetMatrix(thebody, @mtr[0, 0]);

    location[0] := mtr[3, 0];
    location[1] := mtr[3, 1];
    location[2] := mtr[3, 2];

    temp     := geometry.VectorSubtract(Camera.Position, location);
    distance := geometry.VectorLength(temp);

    if distance < gtaeditor.drawdistance.Position then
    begin
      if (Frustum.IsPointWithin(Location)) = True then
        callback(thebody, newtonbodygetuserdata(thebody));
	end;

    thebody := NewtonWorldGetNextBody(newtonWorld, thebody);
  end;

end;


procedure TGtaEditor.DebugShowCollision_POLY;
begin
  if nworld <> nil then
	NewtonWorldForEachBodyDo(nWorld, DebugShowBodyCollision_POLY);
end;

function TGtaEditor.MouseWorldPos(x, y: integer): TVector;
var
  v, pickres: TVector;
begin
  y := glpanel.Height - y;

  geometry.SetVector(v, city.IPL[selipl].InstObjects[selitem].Location[0], city.IPL[selipl].InstObjects[selitem].Location[1], 0);

  ScreenVectorIntersectWithPlaneXY(v, city.IPL[selipl].InstObjects[selitem].Location[2], pickres);

  Result := pickres;
end;

function TGtaEditor.ScreenVectorIntersectWithPlaneXY(const aScreenPoint: TVector; const z: single; var intersectPoint: TVector): boolean;
begin

  Result := ScreenVectorIntersectWithPlane(aScreenPoint, geometry.VectorMake(0, 0, z), ZHmgVector, intersectPoint);
  intersectPoint[3] := 0;

end;

procedure TGtaEditor.renderbackground;
var
  w, h: integer;
begin
  w := GlPanel.Width;
  h := GlPanel.Height;
  if placing then
  begin
    w := placewidth;
    h := placeheight;
  end;
  if backgroundtxd <> -1 then
  begin

    gldisable(gl_lighting);

    GlEnable2D();

    glBindTexture(GL_TEXTURE_2D, (GtaObject.Components[backgroundtxd] as TTxdUnit).texture.findglid('backg'));

    glDepthMask(False);
    glDisable(gl_cull_face);
    gldisable(GL_TEXTURE_GEN_S);
    gldisable(GL_TEXTURE_GEN_T);

    glColor4f(1, 1, 1, 0.5);
    glDisable(gl_blend);
    glenable(gl_texture_2d);

    glBegin(GL_QUADS);
    glTexCoord2f(0, 0);
    glvertex2f(0, 0);
    glTexCoord2f(1, 0);
    glvertex2f(w, 0);
    glTexCoord2f(1, 1);
    glvertex2f(w, h);
    glTexCoord2f(0, 1);
    glvertex2f(0, h);
    glend;

    glDisable2d();
    glDepthMask(True);

  end;
end;

function TGtaEditor.ScreenVectorIntersectWithPlane(const aScreenPoint, planePoint, planeNormal: TVector; var intersectPoint: TVector): boolean;
var
  v: TVector;
begin

  geometry.SetVector(v, ScreenToVector(aScreenPoint));
  Result := geometry.RayCastPlaneIntersect(geometry.VectorMake(Camera.Position[0], Camera.Position[1], Camera.Position[2]), v, planePoint, planeNormal, @intersectPoint);
  intersectPoint[3] := 1;

end;

function TGtaEditor.ScreenToVector(const aPoint: TVector): TVector;
begin
  Result    := geometry.VectorSubtract(ScreenToWorld(aPoint), geometry.VectorMake(Camera.Position[0], Camera.Position[1], Camera.Position[2]));
  Result[3] := 0;
end;

function TGtaEditor.ScreenToWorld(const aPoint: TVector): TVector;
var
  proj, mv: THomogeneousDblMatrix;
  x, y, z:  double;
begin
{
      SetMatrix(proj, ProjectionMatrix);
      SetMatrix(mv, ModelViewMatrix);
      gluUnProject(aPoint[0], aPoint[1], aPoint[2],
                   mv, proj, PHomogeneousIntVector(@FViewPort)^,
                   @x, @y, @z);
      SetVector(Result, x, y, z);
}
end;

function bla: tvector;
begin
{
  GLdouble pos3D_x, pos3D_y, pos3D_z;// arrays to hold matrix information
  GLdouble model_view[16];
  glGetDoublev(GL_MODELVIEW_MATRIX, model_view);
  GLdouble projection[16];
  glGetDoublev(GL_PROJECTION_MATRIX, projection);
  GLint viewport[4];
  glGetIntegerv(GL_VIEWPORT, viewport);  // get 3D coordinates based on window coordinates
  gluUnProject(SCREEN_WIDTH/2, SCREEN_HEIGHT/2, 0.01,  model_view, projection, viewport,  &pos3D_x, &pos3D_y, &pos3D_z);  
}
end;

{ Mueve el objeto que se arrastra segun lo que haya avanzado el puntero desde la
  imagen anterior. Hacerlo por cada aviso del raton (hasta 1000 por segundo) no
  dejaba tiempo para dibujar. }
// Objeto de la vista en ese pixel: MakeLong(ipl, objeto), o 0 si no hay ninguno.
// Sin sombreadores lo decide GL_SELECT, que no distingue los agujeros de las texturas.
function TGtaEditor.pickobject(x, y: integer): gluint;
var
  exact: boolean;
begin
  exact := (IdView.Active = False) and IdView.StartAt(x, y);
  cx := x;
  cy := y;
  Selection  := 0;
  is_picking := True;
  try
    gldraw;
  finally
    is_picking := False;
    if exact then
      IdView.Stop;
  end;
  if exact then
    Selection := IdView.At(x, y);
  Result := Selection;
end;

// El objeto que hay en ese pixel detras de current; tras el ultimo, el primero. Solo los
// de su misma clase (creados o del mapa): si no, saldria tambien el suelo.
function TGtaEditor.pickbehind(x, y: integer; current: gluint): gluint;
const
  MAX_LAYERS = 24;
var
  picked, first: gluint;
  found, own, solid: boolean;
begin
  Result := current;
  solid  := False;
  first  := 0;
  found  := False;
  pickskip := nil;
  try
    while length(pickskip) < MAX_LAYERS do
    begin
      picked := pickobject(x, y);
      if picked = 0 then
      begin
        // al final, los creados que no se ven en ese punto: los hechos invisibles
        if solid then
          break;
        solid        := True;
        IdView.Solid := True;
        continue;
      end;
      SetLength(pickskip, length(pickskip) + 1);
      pickskip[high(pickskip)] := picked;
      if objectexists(loword(picked), hiword(picked)) = False then
        continue;
      own := city.IPL[loword(picked)].InstObjects[hiword(picked)].added;
      if solid then
      begin
        if own = False then
          continue;
      end
      else if own <> city.IPL[loword(current)].InstObjects[hiword(current)].added then
        continue;
      if found then
        if samepick(picked) then
          continue   // otra pieza del mismo prefab
        else
          exit(picked);
      if first = 0 then
        first := picked;
      found := samepick(picked);
    end;
  finally
    pickskip     := nil;
    IdView.Solid := False;
  end;
  if first <> 0 then
    Result := first;
end;

// Si se sigue en el punto del ultimo clic repetido, sin haber movido la camara.
function TGtaEditor.cyclinghere(x, y: integer): boolean;
begin
  Result := (cyclefrom <> 0) and (Abs(x - cyclepos.x) <= CLICK_SLACK) and (Abs(y - cyclepos.y) <= CLICK_SLACK) and
    CompareMem(@cyclecam, @Camera, SizeOf(TCamera));
end;

procedure TGtaEditor.selectonly(id: gluint);
begin
  selipl  := loword(id);
  selitem := hiword(id);
  lb_selection.Items.Clear;
  lb_selection.Items.Add(format('%d %d', [selipl, selitem]));
  refreshselectedobjectineditors();
end;

// Clic sobre lo que ya estaba elegido: pasa al siguiente objeto de detras.
procedure TGtaEditor.cycleselection(x, y: integer);
var
  current, next: gluint;
  here: boolean;
  name: string;
begin
  current := MakeLong(selipl, selitem);
  here    := cyclinghere(x, y);
  // en un eje falta saber si debajo esta ese objeto u otro
  if (clickrepeat = ckHandle) and (here = False) and (samepick(pickobject(x, y)) = False) then
    exit;
  if here then
  begin
    x := cyclepos.x;   // el mismo pixel, para no saltarse ninguno
    y := cyclepos.y;
  end;
  next := pickbehind(x, y, current);
  if samepick(next) then
    exit;
  cyclefrom := current;
  cycletime := GetTickCount64;
  cyclepos  := Point(x, y);
  cyclecam  := Camera;
  selectonly(next);
  name := 'Selected ' + selectionname(lb_selection.Items.Count, city.IPL[selipl].InstObjects[selitem].id);
  if recentselected(0) <> '' then
    name := name + ', added to Recent';
  ShowToast(name);
end;

// Los vehiculos llevan la colision dentro del modelo y no en los archivos COL, de donde
// salen los limites de los demas: sin esto medirian 0 y solo contaria su punto central al
// buscar que se ve, que hay bajo el puntero y donde va su nota. Se mide una vez por modelo.
procedure TGtaEditor.measurebounds(L, i: integer);
var
  info: TIDEinforecord;
  box: TSnapBox;
  k: integer;
begin
  with city.IPL[L].InstObjects[i] do
  begin
    if (id < 0) or (id > high(city.idemapping)) or (city.idemapping[id] = nil) then
      exit;
    info := city.idemapping[id] as TIDEinforecord;
  end;
  if (info.collbounds.radius > 0) or (Snapper.ModelBox(L, i, box) = False) then
    exit;
  with info.collbounds do
  begin
    radius := 0;
    for k := 0 to 2 do
    begin
      min[k]    := box.lo[k];
      max[k]    := box.hi[k];
      center[k] := (box.lo[k] + box.hi[k]) / 2;
      radius    := radius + sqr(box.hi[k] - center[k]);
    end;
    radius := sqrt(radius) + 0.01;   // nunca 0, para no medirlo otra vez
  end;
end;

// Si en ese pixel podria verse un objeto con nota o propiedades: la linea que sale de el pasa por la
// esfera de alguno. Es mucho mas barato que pickobject, que dibuja la escena.
function TGtaEditor.nearnote(x, y: integer): boolean;
const
  UNKNOWN = 300;   // radio de los que no tienen colision
var
  proj, modl: TMatrix4d;
  viewport: TVector4i;
  a, b: TVector3d;
  dir, rel: array[0..2] of double;
  place: TVector3f;
  len, along, radius, off: double;
  L, i, k: integer;
begin
  Result := False;
  L := high(city.IPL);   // los creados van todos en el ultimo
  if L < 0 then
    exit;
  len := 0;
  for i := 0 to high(city.IPL[L].InstObjects) do
    with city.IPL[L].InstObjects[i] do
    begin
      if ((note = '') and (isstatic = False) and (groupids = nil) and (prefab = 0)) or deleted then
        continue;
      if len = 0 then
      begin
        glGetDoublev(GL_PROJECTION_MATRIX, @proj);
        glGetDoublev(GL_MODELVIEW_MATRIX, @modl);
        glGetIntegerv(GL_VIEWPORT, @viewport);
        gluUnProject(x, viewport[3] - y - 1, 0, modl, proj, viewport, @a[0], @a[1], @a[2]);
        gluUnProject(x, viewport[3] - y - 1, 1, modl, proj, viewport, @b[0], @b[1], @b[2]);
        for k := 0 to 2 do
          dir[k] := b[k] - a[k];
        len := sqrt(sqr(dir[0]) + sqr(dir[1]) + sqr(dir[2]));
        if len = 0 then
          exit;
        for k := 0 to 2 do
          dir[k] := dir[k] / len;
      end;
      radius := 0;
      if (id >= 0) and (id <= high(city.idemapping)) and (city.idemapping[id] <> nil) then
      begin
        radius := (city.idemapping[id] as TIDEinforecord).collbounds.radius;
        if radius > 0 then
          radius := radius + geometry.VectorLength((city.idemapping[id] as TIDEinforecord).collbounds.center);
      end;
      if (radius = 0) or Effects.Spot(city.IPL[L].InstObjects[i], place) then
        radius := UNKNOWN;
      if id = SKIN_ID then
        radius := SKIN_RADIUS;
      for k := 0 to 2 do
        rel[k] := Location[k] - a[k];
      along := rel[0] * dir[0] + rel[1] * dir[1] + rel[2] * dir[2];
      off   := sqr(rel[0]) + sqr(rel[1]) + sqr(rel[2]) - sqr(along);
      if (along > -radius) and (off <= sqr(radius)) then
        exit(True);
    end;
end;

// Busca la nota, las propiedades y el grupo del objeto que hay bajo el puntero, para ensenarlas
// abajo en el centro.
procedure TGtaEditor.hovernote;
const
  EVERY   = 100;   // milisegundos entre dos miradas con el raton o la camara en marcha
  MAX_AGE = 500;   // y con todo quieto: el objeto o su nota pueden cambiar
var
  pt: TPoint;
  age: QWord;
  picked: gluint;
begin
  GetCursorPos(pt);
  pt := GlPanel.ScreenToClient(pt);
  if (maploaded = False) or inmenu or RawPlacer.Active or Painter.Active or PathMaker.TakesClicks or gcp or sweeping or mousecontrol or Gizmo.Dragging or pnl_addide.Visible or
    (pt.x < 0) or (pt.y < 0) or (pt.x >= GlPanel.Width) or (pt.y >= GlPanel.Height) or
    overlayat(pt.x, pt.y) or (HintAt(pt.x, pt.y) >= 0) then
  begin
    notehover  := '';
    propshover := '';
    grouphover := nil;
    prefabhover := 0;
    hoveripl   := -1;
    notetime   := 0;
    exit;
  end;

  age := GetTickCount64 - notetime;
  if age < EVERY then
    exit;
  if (age < MAX_AGE) and (pt.x = notepos.x) and (pt.y = notepos.y) and CompareMem(@notecam, @Camera, SizeOf(TCamera)) then
    exit;
  notepos    := pt;
  notecam    := Camera;
  notehover  := '';
  propshover := '';
  grouphover := nil;
  prefabhover := 0;
  hoveripl   := -1;
  if (opt_hitbox = hbHover) or AxisPicker.Active or nearnote(pt.x, pt.y) then
  begin
    picked := pickobject(pt.x, pt.y);
    if objectexists(loword(picked), hiword(picked)) then
    begin
      hoveripl   := loword(picked);
      hoveritem  := hiword(picked);
      notehover  := city.IPL[loword(picked)].InstObjects[hiword(picked)].note;
      propshover := PropertiesText(city.IPL[loword(picked)].InstObjects[hiword(picked)]);
      grouphover := city.IPL[loword(picked)].InstObjects[hiword(picked)].groupids;
      prefabhover := city.IPL[loword(picked)].InstObjects[hiword(picked)].prefab;
      // lo que ya se lee en el texto flotante del objeto no se repite
      if TagShown(loword(picked), hiword(picked)) then
      begin
        if opt_tagnotes then
          notehover := '';
        if opt_tagstatic then
          propshover := '';
      end;
    end;
  end;
  notetime := GetTickCount64;
end;

// Anade un objeto a la seleccion. Solo los de la misma clase que lo ya
// seleccionado (creados o del mapa): si no, se llevaria tambien el suelo.
procedure TGtaEditor.sweepadd(picked: gluint);
var
  L, item: integer;
  text: string;
begin
  L    := loword(picked);
  item := hiword(picked);
  if (L < 1) or (L > high(city.IPL)) or (item > high(city.IPL[L].InstObjects)) then
    exit;
  text := format('%d %d', [L, item]);
  if lb_selection.Items.IndexOf(text) <> -1 then
    exit;
  if (lb_selection.Items.Count > 0) and (selipl > 0) then
    if city.IPL[L].InstObjects[item].added <> city.IPL[selipl].InstObjects[selitem].added then
      exit;

  lb_selection.Items.Add(text);
  if city.IPL[L].InstObjects[item].prefab > 0 then
    CompleteSelection(lb_selection.Items);
  selipl       := L;
  selitem      := item;
  sweepchanged := True;
end;

procedure TGtaEditor.sweepbegin(x, y: integer);
begin
  if sweepchanged = False then
    sweepfirst := lb_selection.Items.Count;
  sweeping  := True;
  sweeppos  := Point(x, y);
  sweeptime := 0;
  sweepselect(x, y);
end;

// Selecciona todo lo que hay en la linea del raton hasta x, y: asi no se salta
// objetos aunque vaya deprisa.
procedure TGtaEditor.sweepselect(x, y: integer);
const
  MAX_AGE = 500;   // milisegundos; pueden haber aparecido modelos que faltaban
var
  i, steps, px, py: integer;
  last, picked: gluint;
  exact: boolean;
begin
  exact := False;
  if (sweeptime = 0) or (GetTickCount64 - sweeptime > MAX_AGE) or
    (CompareMem(@sweepcam, @Camera, SizeOf(TCamera)) = False) then
  begin
    if IdView.Start then
      try
        pickobject(x, y);
        sweeptime := GetTickCount64;
        sweepcam  := Camera;
      finally
        IdView.Stop;
      end
    else
      exact := True; // sin sombreadores: solo lo que hay bajo el cursor
  end;

  steps := Max(Max(Abs(x - sweeppos.x), Abs(y - sweeppos.y)), 1);
  if exact then
    steps := 1;
  last := 0;
  for i := 1 to steps do
  begin
    px := sweeppos.x + round((x - sweeppos.x) * i / steps);
    py := sweeppos.y + round((y - sweeppos.y) * i / steps);
    if (px < 0) or (py < 0) or (px >= GlPanel.Width) or (py >= GlPanel.Height) or (HintAt(px, py) >= 0) or overlayat(px, py) then
      continue;
    if exact then
      picked := pickobject(px, py)
    else
      picked := IdView.At(px, py);
    if (picked <> 0) and (picked <> last) then
      sweepadd(picked);
    last := picked;
  end;
  sweeppos := Point(x, y);
end;

procedure TGtaEditor.endsweep;
var
  text: string;
begin
  leftheld := False;
  sweeping := False;
  if sweepchanged and (selipl > 0) then
  begin
    refreshselectedobjectineditors();
    text := recentselected(sweepfirst);
    if text <> '' then
      ShowToast('Added to Recent: ' + text);
  end;
  sweepchanged := False;
end;

// Shift + doble clic: anade a la seleccion todos los objetos con el ID del que hay en
// ese punto, de los creados o de los del mapa segun sea el. Si es un prefab, los de su nombre.
procedure TGtaEditor.selectsametype(x, y: integer);
var
  list: TStringList;
  L, item, i, count, wanted: integer;
  mine: boolean;
  picked: gluint;
  name: string;
begin
  L    := selipl;
  item := selitem;
  if (axisready = False) or (Gizmo.HitTest(x, y) = ghNone) then   // sobre los ejes vale el activo
  begin
    picked := pickobject(x, y);
    L      := loword(picked);
    item   := hiword(picked);
  end;
  if objectexists(L, item) = False then
    exit;

  name := PlacedName(city.IPL[L].InstObjects[item].prefab);
  if name <> '' then
  begin
    SelectPrefabs(name);
    ShowToast(format('Selected %s, placed %d times', [name, CountPlaced(name)]));
    exit;
  end;

  wanted := city.IPL[L].InstObjects[item].id;
  mine   := city.IPL[L].InstObjects[item].added;
  count  := 0;
  list   := TStringList.Create;
  try
    list.Sorted := True;   // sin repetidos
    // nunca se mezclan creados y del mapa, como en sweepadd
    if objectexists(selipl, selitem) and (city.IPL[selipl].InstObjects[selitem].added = mine) then
      list.AddStrings(lb_selection.Items);
    selipl  := L;
    selitem := item;
    for L := 1 to high(city.IPL) do
      for i := 0 to high(city.IPL[L].InstObjects) do
        with city.IPL[L].InstObjects[i] do
          if (id = wanted) and (added = mine) and (deleted = False) and (unseen = False) and (prefab = 0) then
          begin
            list.Add(format('%d %d', [L, i]));
            Inc(count);
          end;
    lb_selection.Items.Assign(list);
  finally
    list.Free;
  end;

  refreshselectedobjectineditors;
  name := IntToStr(wanted);
  if findIDE(wanted, False) <> nil then
    name := format('%s (%d)', [findIDE(wanted, False).ModelName, wanted]);
  if count = 1 then
    ShowToast('There is only one ' + name)
  else
    ShowToast(format('Selected %d objects: %s', [count, name]));
end;

// Al mover o girar con los ejes oculta el puntero; al soltar lo pone en su centro y lo
// lleva con ellos mientras la camara frena, salvo que se mueva el raton.
procedure TGtaEditor.axiscursor;
var
  pt: Tpoint;
begin
  if Gizmo.Dragging then
  begin
    axiscentered := False;
    if axissaved and (axishidden = False) then
    begin
      axishidden     := True;
      GlPanel.Cursor := crNone;
    end;
    exit;
  end;

  if axishidden then
  begin
    axishidden     := False;
    axiscentered   := True;
    GlPanel.Cursor := crDefault;
  end
  else if axiscentered then
  begin
    GetCursorPos(pt);
    if (Gizmo.Following = False) or gcp or (pt.x <> axiscenter.x) or (pt.y <> axiscenter.y) then
      axiscentered := False;
  end;

  if axiscentered and axisready and Gizmo.CenterAt(pt.x, pt.y) then
  begin
    axiscenter := GlPanel.ClientToScreen(pt);
    SetCursorPos(axiscenter.x, axiscenter.y);
  end;
end;

procedure TGtaEditor.dragobject;
var
  pt: Tpoint;
begin
  if leftheld and (keys[VK_LBUTTON] <= 13) then
    endsweep; // se solto sin que llegara el aviso
  if (mousecontrol = False) and (showaxis = False) and (leftheld = False) then
    exit;
  GetCursorPos(pt);
  pt := GlPanel.ScreenToClient(pt);

  if leftheld and (gcp = False) and (keys[vk_shift] > 13) then
  begin
    if sweeping = False then // Shift se pulso con el boton ya apretado
    begin
      mousecontrol := False;
      sweepbegin(pt.x, pt.y);
    end;
    sweepselect(pt.x, pt.y);
  end
  else
    sweeping := False;

  if showaxis then
    trackaxis(pt.x, pt.y);
  if mousecontrol = False then
    exit;
  performmousemoving(pt.x, pt.y);
end;

// Si se estan cambiando las texturas de un objeto, en drawplace o en drawground: no se dibuja nada encima del mapa.
function TGtaEditor.cleanview: boolean;
begin
  Result := placing or probing or ((wnd_materials <> nil) and wnd_materials.Visible);
end;

// Coloca los ejes en lo seleccionado; con varios objetos, axispos es el centro de todos.
// False si no hay que mostrarlos: los originales del mapa no se pueden mover.
function TGtaEditor.axisready: boolean;
const
  NOWHERE: TVec = (0, 0, 0);   // giran en su sitio
var
  i, k, n, L, item, gap: integer;
  text: string;
  shown: array of TMapItem;
begin
  Result := False;
  if (showaxis = False) or cleanview or Painter.Active or PathMaker.TakesClicks or AxisPicker.Active then
    exit;

  if Gizmo.Dragging = False then
  begin
    SetLength(axisobjs, lb_selection.Items.Count);
    n := 0;
    for i := 0 to High(axisobjs) do
    begin
      text := lb_selection.Items[i];   // 'ipl objeto'
      gap  := pos(' ', text);
      L    := StrToIntDef(copy(text, 1, gap - 1), -1);
      item := StrToIntDef(copy(text, gap + 1, 20), -1);
      if (L < 1) or (L > high(city.IPL)) then
        continue;
      if (item < 0) or (item > high(city.IPL[L].InstObjects)) then
        continue;
      if (city.IPL[L].InstObjects[item].added = False) or city.IPL[L].InstObjects[item].deleted then
        continue;
      axisobjs[n].item.ipl  := L;
      axisobjs[n].item.item := item;
      axisobjs[n].Location  := city.IPL[L].InstObjects[item].Location;
      axisobjs[n].rux       := city.IPL[L].InstObjects[item].rux;
      axisobjs[n].ruy       := city.IPL[L].InstObjects[item].ruy;
      axisobjs[n].ruz       := city.IPL[L].InstObjects[item].ruz;
      n := n + 1;
    end;
    SetLength(axisobjs, n);

    if n = 1 then
    begin
      axispos    := axisobjs[0].Location;
      axisrot[0] := axisobjs[0].rux;
      axisrot[1] := axisobjs[0].ruy;
      axisrot[2] := axisobjs[0].ruz;
    end
    else if n > 1 then
      for k := 0 to 2 do
      begin
        axisrot[k] := 0;
        axispos[k] := 0;
        for i := 0 to n - 1 do
          axispos[k] := axispos[k] + axisobjs[i].Location[k] / n;
      end;
  end;

  if Length(axisobjs) = 0 then
    exit;
  if Gizmo.Dragging or Gizmo.Following then
    AxisSpot.Hold(Camera)
  else
  begin
    SetLength(shown, Length(axisobjs));
    for i := 0 to High(axisobjs) do
      shown[i] := axisobjs[i].item;
    AxisSpot.Update(Camera, shown, axispos);
  end;
  if Pivot.Active then
    Gizmo.UsePivot(Pivot.Axes, Pivot.Place, Pivot.Around, (Length(axisobjs) = 1) and
      (Pivot.IsPivot(axisobjs[0].item.ipl, axisobjs[0].item.item) = False))
  else if WorkAxes.Active then
    Gizmo.UsePivot(WorkAxes.Axes, NOWHERE, False, Length(axisobjs) = 1)
  else
    Gizmo.NoPivot;
  Gizmo.Place(Camera, axispos, AxisSpot.At(axispos), GlPanel.Width, GlPanel.Height);
  Result := True;
end;

// Sigue el puntero, en pixeles de la vista: marca el tirador que hay debajo o,
// si ya se arrastra uno, mueve lo seleccionado.
procedure TGtaEditor.trackaxis(x, y: integer);
const
  SNAP_PIXELS = 14;   // a que distancia se pega: en pantalla...
  SNAP_MAX    = 4;    // ...y como mucho, en unidades del juego
  RULER_PIXELS = 10;   // lo mismo, la regla
  RULER_MAX    = 0.5;
var
  k: integer;
  snap: boolean;
  axes: TSnapAxes;
  slow: boolean;
begin
  if Gizmo.Dragging = False then
    hinthover := HintAt(x, y);

  if axisready = False then
  begin
    Gizmo.EndDrag;
    exit;
  end;

  if Gizmo.Dragging = False then
  begin
    if gcp or sweeping or overlayat(x, y) or (hinthover >= 0) or (x < 0) or (y < 0) or (x >= GlPanel.Width) or (y >= GlPanel.Height) then
      Gizmo.Hot := ghNone
    else
      Gizmo.Hot := Gizmo.HitTest(x, y);
    exit;
  end;

  snap := keys[vk_shift] > 13;
  slow := keys[vk_control] > 13;
  // Con las dos, cada uno sobre si mismo. Se queda asi hasta soltar el raton: si no, al dejar
  // antes una tecla darian un salto. Ya asi, cada tecla sola sigue haciendo lo suyo.
  if (Gizmo.Hot >= ghRotX) and (Length(axisobjs) > 1) and snap and slow then
  begin
    axisown := True;
    snap    := False;
    slow    := False;
  end;
  slow := Gizmo.Drag(x, y, snap, slow, axispos, axisrot[0], axisrot[1], axisrot[2]) and (slow = False);

  axes := [];
  for k := 0 to 2 do
    if Gizmo.Moves(k) then
      Include(axes, k);
  // sin Shift ni Ctrl, la regla: con uno mandan los demas objetos y con el otro, la mano
  if slow and (snap = False) and (Ruler.Mode <> rmOff) and Ruler.Magnet then
    alignruler(axes, Min(RULER_PIXELS * Gizmo.PixelSize, RULER_MAX));

  if snap and (Gizmo.Hot < ghRotX) then
  begin
    Snapper.Apply(axispos, axes, Min(SNAP_PIXELS * Gizmo.PixelSize, SNAP_MAX));
  end
  else
    Snapper.Release;

  moveaxisobjects;
end;

// Con Ctrl + Shift, uno de cada cosa que gira en su sitio (objeto suelto o prefab), para la
// regla. Si giran juntos, nil. Con muchos bastan los primeros: se miran en cada imagen.
function ownleads: TRulerLeads;
const
  MOST = 60;
var
  i, k: integer;
  known: boolean;
begin
  Result := nil;
  if axisown = False then
    exit;
  for i := 0 to Min(High(axisobjs), High(axisowns)) do
  begin
    known := False;
    for k := 0 to High(Result) do
      known := known or CompareMem(@axisowns[i], @axisowns[Result[k]], SizeOf(TVector3f));
    if known then
      continue;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := i;
    if Length(Result) = MOST then
      exit;
  end;
end;

// Corrige lo que se acaba de arrastrar para que quede alineado con lo que tiene cerca.
procedure TGtaEditor.alignruler(axes: TSnapAxes; reach: double);
const
  TURN_REACH = 2.5;   // grados
var
  i, k: integer;
  mine: array of TMapItem;
  shift, around: TVec;
  sides: TAxes;
  rx, ry, rz: single;
  angle, one: double;
  leads: TRulerLeads;
begin
  SetLength(mine, Length(axisobjs));
  for i := 0 to High(mine) do
    mine[i] := axisobjs[i].item;
  Ruler.SetMine(mine);

  if Gizmo.Turning(around) then
  begin
    leads := ownleads;
    if leads = nil then
      SetLength(leads, 1);    // el primero
    // todos giran lo mismo: se ajusta el que este mas cerca de quedar alineado
    angle := DegToRad(TURN_REACH);
    for i := 0 to High(leads) do
      with axisobjs[leads[i]] do
      begin
        rx := rux;
        ry := ruy;
        rz := ruz;
        Gizmo.TurnedAngles(rux, ruy, ruz, rx, ry, rz);
        sides := AxesOf(rx, ry, rz);
        if Ruler.AlignTurn(around, sides, Abs(angle), one) then
          angle := one;
      end;
    if angle = DegToRad(TURN_REACH) then
      angle := 0;
    if angle <> 0 then
    begin
      Gizmo.TurnMore(angle, axisrot[0], axisrot[1], axisrot[2]);
      if Gizmo.Framed = False then
        for k := 0 to 2 do   // 89.99999 es 90
          axisrot[k] := clamp360(Round(axisrot[k] * 1E3) / 1E3);
    end;
    exit;
  end;
  if axes = [] then
    exit;

  // desde donde estan ahora: aun no se han movido
  with city.IPL[axisobjs[0].item.ipl].InstObjects[axisobjs[0].item.item] do
    for k := 0 to 2 do
      shift[k] := axispos[k] - axisstart[k] - (Location[k] - axisobjs[0].Location[k]);
  around := shift;
  Ruler.Align(shift, axes, reach);
  for k := 0 to 2 do   // solo ha cambiado por los ejes que se mueven
    axispos[k] := axispos[k] + shift[k] - around[k];
end;

// La regla de lo seleccionado, si toca verla. Va despues de axisready.
procedure TGtaEditor.drawruler;
var
  i, k: integer;
  mine: array of TMapItem;
  axes: TSnapAxes;
  around: TVec;
  turning: boolean;
begin
  if (Ruler.Mode = rmOff) or inmenu then
    exit;
  SetLength(mine, Length(axisobjs));
  for i := 0 to High(mine) do
    mine[i] := axisobjs[i].item;
  Ruler.SetMine(mine);
  if Ruler.Wanted(Gizmo.Dragging) = False then
    exit;
  axes := [];
  if Gizmo.Dragging then
    for k := 0 to 2 do
      if Gizmo.Moves(k) then
        Include(axes, k);
  FillChar(around, SizeOf(around), 0);
  turning := Gizmo.Turning(around);
  Ruler.Leads := nil;
  if turning then
    Ruler.Leads := ownleads;
  Ruler.Draw(GlPanel.Width, GlPanel.Height, axes, turning, around);
end;

// Lleva los objetos agarrados a donde dicen los ejes, siempre desde como estaban
// al agarrarlos.
procedure TGtaEditor.moveaxisobjects;
var
  i, k: integer;
  changed: boolean;
  inst: TINST;
  target: array of TAxisObject;
  turned, center: TVector3f;
begin
  changed := False;
  if axisown then
    axispos := axisstart
  else if Gizmo.Hot >= ghRotX then
    axispos := Gizmo.TurnedPoint(axisstart);   // los ejes van con lo que gira alrededor del pivote
  SetLength(target, Length(axisobjs));
  for i := 0 to High(axisobjs) do
  begin
    inst      := city.IPL[axisobjs[i].item.ipl].InstObjects[axisobjs[i].item.item];
    target[i] := axisobjs[i];
    if Gizmo.Hot >= ghRotX then
    begin
      if Length(axisobjs) = 1 then
      begin
        target[i].rux := axisrot[0];
        target[i].ruy := axisrot[1];
        target[i].ruz := axisrot[2];
        target[i].Location := Gizmo.TurnedPoint(axisobjs[i].Location);   // el mismo, si no hay pivote
      end
      else
      begin
        target[i].rux := inst.rux;
        target[i].ruy := inst.ruy;
        target[i].ruz := inst.ruz;
        Gizmo.TurnedAngles(axisobjs[i].rux, axisobjs[i].ruy, axisobjs[i].ruz, target[i].rux, target[i].ruy, target[i].ruz);
        turned := Gizmo.TurnedPoint(axisobjs[i].Location);
        if axisown then
        begin
          center := Gizmo.TurnedPoint(axisowns[i]);
          for k := 0 to 2 do
            target[i].Location[k] := axisowns[i][k] + (turned[k] - center[k]);   // el mismo, si es suelto
        end
        else
          target[i].Location := turned;
      end;
    end
    else
    begin
      if Length(axisobjs) = 1 then
        target[i].Location := axispos
      else
        for k := 0 to 2 do
          target[i].Location[k] := axisobjs[i].Location[k] + (axispos[k] - axisstart[k]);
      if Snapper.Tilted then
      begin
        target[i].rux := inst.rux;
        target[i].ruy := inst.ruy;
        target[i].ruz := inst.ruz;
        TurnAngles(axisobjs[i].rux, axisobjs[i].ruy, axisobjs[i].ruz, Snapper.TiltAxis, Snapper.TiltAngle,
          target[i].rux, target[i].ruy, target[i].ruz);
      end;
    end;
    if (inst.rux <> target[i].rux) or (inst.ruy <> target[i].ruy) or (inst.ruz <> target[i].ruz) then
      changed := True;
    for k := 0 to 2 do
      if inst.Location[k] <> target[i].Location[k] then
        changed := True;
  end;
  if changed = False then
    exit;

  if axissaved = False then
    for i := 0 to High(axisobjs) do
      makeundo(axisobjs[i].item.ipl, axisobjs[i].item.item, 1, 'edited');
  axissaved := True;

  for i := 0 to High(target) do
  begin
    inst := city.IPL[target[i].item.ipl].InstObjects[target[i].item.item];
    inst.Location := target[i].Location;
    if (inst.rux <> target[i].rux) or (inst.ruy <> target[i].ruy) or (inst.ruz <> target[i].ruz) then
      inst.SetGTARotation(target[i].rux, target[i].ruy, target[i].ruz);
  end;
  panelpending := True;
end;

// Cuadro de abajo a la izquierda, con lo que se puede hacer en cada momento. Las
// casillas las atiende GlPanelMouseDown.
procedure TGtaEditor.drawaxishelp;
var
  shift, ctrl: boolean;
  rows: array of THint;

  // Una tecla que se puede cambiar; si no tiene, no sale.
  procedure AddHot(hk: THotkey; const text: string; active: boolean = False);
  begin
    if HotkeyText(hk) = '' then
      exit;
    SetLength(rows, Length(rows) + 1);
    rows[High(rows)] := KeyHint(HotkeyText(hk), text, active);
  end;

  procedure Add(const row: THint);
  begin
    SetLength(rows, Length(rows) + 1);
    rows[High(rows)] := row;
  end;

begin
  optionrow := -1;
  rows      := nil;
  if maploaded = False then
    exit;

  if RawPlacer.Active then
  begin
    Add(KeyHint('Click', 'Save this position', False));
    Add(KeyHint('Ctrl+Click', 'Save it and place another', False));
    AddHot(hkTurnLeft, 'Turn left');
    AddHot(hkTurnRight, 'Turn right');
    Add(KeyHint('Esc', 'Cancel', False));
    DrawHints(GlPanel.Width, GlPanel.Height, rows, -1);
    exit;
  end;

  if AxisPicker.Active then
  begin
    Add(KeyHint('Click', 'Axes along the yellow edge', False));
    Add(KeyHint('Drag', 'Axes along a line', AxisPicker.Pulling));
    Add(KeyHint('Esc', 'Cancel', False));
    DrawHints(GlPanel.Width, GlPanel.Height, rows, -1);
    exit;
  end;

  if Painter.Active then
  begin
    Add(KeyHint('Click', 'Paint one circle', False));
    Add(KeyHint('Drag', 'Keep painting', Painter.Painting));
    if Painter.KeepAdding then
      Add(KeyHint('Hold', 'Keep adding objects', Painter.Painting));
    if undostack.Items.Count > 0 then
      AddHot(hkUndo, 'Undo');
    if redosteps.Count > 0 then
      AddHot(hkRedo, 'Redo');
    Add(KeyHint('Esc', 'Close the brush', False));
    DrawHints(GlPanel.Width, GlPanel.Height, rows, -1);
    exit;
  end;

  if PathMaker.Aiming >= 0 then
  begin
    Add(KeyHint('Click', 'Where the piece looks', True));
    Add(KeyHint('Esc', 'Cancel', False));
    DrawHints(GlPanel.Width, GlPanel.Height, rows, -1);
    exit;
  end;
  if PathMaker.Marking then
  begin
    Add(KeyHint('Click', 'Add a point', False));
    if PathMaker.Points <> nil then
    begin
      Add(KeyHint('Drag', 'Move a point', PathMaker.Dragging >= 0));
      AddHot(hkUndo, 'Take out the last point');
    end
    else if undostack.Items.Count > 0 then
      AddHot(hkUndo, 'Undo');
    if redosteps.Count > 0 then
      AddHot(hkRedo, 'Redo');
    if (Length(PathMaker.Points) >= 2) and (PathMaker.Pieces <> nil) then
      if PathMaker.Editing <> nil then
        Add(KeyHint('Enter', 'Apply the changes', False))
      else
        Add(KeyHint('Enter', 'Create the pieces', False));
    Add(KeyHint('Esc', 'Close the path', False));
    DrawHints(GlPanel.Width, GlPanel.Height, rows, -1);
    exit;
  end;

  shift := Gizmo.Dragging and (keys[vk_shift] > 13);
  ctrl  := Gizmo.Dragging and (keys[vk_control] > 13);
  if Gizmo.Dragging and (Gizmo.Hot >= ghRotX) then
  begin
    Add(KeyHint('Drag', 'Rotate', False));
    Add(KeyHint('Shift', 'Snap to 5'#$C2#$B0, shift));
    Add(KeyHint('Ctrl', 'Slow rotation', ctrl));
    if lb_selection.Items.Count > 1 then
      Add(KeyHint('Ctrl+Shift', 'Turn each one in its place', shift and ctrl));
  end
  else
  begin
    if showaxis and (Length(axisobjs) > 0) then
    begin
      Add(KeyHint('Drag', 'Move', False));
      Add(KeyHint('Shift', 'Snap to nearby objects', shift));
      Add(KeyHint('Ctrl', 'Slow movement', ctrl));
      optionrow := Length(rows);
      Add(Option('Snap to created objects', Snapper.Mine));
      Add(Option('Snap to map objects', Snapper.Map));
      if Ruler.Mode <> rmOff then
        Add(Option('Align with the ruler', Ruler.Magnet));
      if Pivot.Active then
        Add(Option('Turn around the pivot', Pivot.Around));
      AddHot(hkRuler, 'Ruler: ' + RULER_TEXTS[Ruler.Mode], Ruler.Mode <> rmOff);
    end;
    if Gizmo.Dragging = False then
    begin
      if Pivot.Active then
        AddHot(hkPivot, 'Remove pivot', True)
      else if lb_selection.Items.Count > 0 then
        AddHot(hkPivot, 'Set as pivot');
      if WorkAxes.Active and (Pivot.Active = False) then
        AddHot(hkAxes, 'Back to the axes of the map', True)
      else if WorkAxes.Active or WorkAxes.Chosen then
        AddHot(hkAxes, 'Axes at ' + WorkAxes.Name);
      if lb_selection.Items.Count > 0 then
      begin
        Add(KeyHint('Shift+Drag', 'Select more objects', sweeping));
        Add(KeyHint('Shift+2 clicks', 'Select all of this type', False));
        if PrefabSelected > 0 then
          Add(KeyHint('Ctrl+Shift+Click', 'Select only one piece', False));
      end;
      if lb_selection.Items.Count > 0 then
        AddHot(hkCopy, 'Copy');
      if Length(copied) > 0 then
        AddHot(hkPaste, 'Paste');
      if lb_selection.Items.Count > 0 then
        AddHot(hkDelete, 'Delete');
      if lb_selection.Items.Count > 0 then
        AddHot(hkHide, 'Hide');
      if hiddencount > 0 then
        AddHot(hkUnhide, Format('Show hidden objects (%d)', [hiddencount]), True);
      if undostack.Items.Count > 0 then
        AddHot(hkUndo, 'Undo');
      if redosteps.Count > 0 then
        AddHot(hkRedo, 'Redo');
      if mapopen then
        AddHot(hkSave, 'Save map');
      AddHot(hkMapOptions, 'Map Options');
      if lb_selection.Items.Count = 0 then   // si no, ya son muchas
      begin
        AddHot(hkEditorOptions, 'Editor Options');
        if mapopen then
          AddHot(hkExport, 'Export Map');
        Add(KeyHint('Esc', 'Menu', False));
      end;
      AddHot(hkObjects, 'Object Finder', (wnd_objfinder <> nil) and wnd_objfinder.Visible);
      AddHot(hkTextures, 'Texture Finder', (wnd_texfinder <> nil) and wnd_texfinder.Visible);
      AddHot(hkWorldMap, 'World Map', (wnd_worldmap <> nil) and wnd_worldmap.Visible);
      AddHot(hkCamera, 'Camera', (wnd_camera <> nil) and wnd_camera.Visible);
      AddHot(hkBrush, 'Brush');
      AddHot(hkPath, 'Path', (wnd_path <> nil) and wnd_path.Visible);
    end;
  end;

  if Length(rows) = 0 then
    HideHints
  else
    DrawHints(GlPanel.Width, GlPanel.Height, rows, hinthover);
end;

procedure TGtaEditor.performmousemoving(X, Y: integer);
var
  oldpos: Tpoint;
  OutV, ObjV: TVector3d;
  SendV:      Tvector3f;
  newPos:     Tvector;

  rect: Trect;
  middleX, middleY: integer;

  mx, my: integer;
  chead:  single;
  before: TPose;

begin

  if mousecontrol = False then
    exit;

  if selipl = 0 then
    exit;

try
	if city.IPL[selipl].InstObjects[selitem].added = False then
		exit;

except
	exit;
end;

  //  GlPanel.Cursor:= crNone;

  mx := MouseXVal - X;
  my := MouseYVal - Y;

  if (mx = 0) and (my = 0) then
    exit; // nothing changed.

  before := PoseOf(city.IPL[selipl].InstObjects[selitem]);
  chead := camera.getheading;

  if mouseauto = True then
  begin

    if (MoveMode = SCREEN_ZAXIS) then
    begin // middle mouse button

      if keys[vk_control] > 13 then
      begin
        mousemode := 3;
      end
      else
      begin
        mousemode := 1;
      end;

    end
    else
    begin

      if keys[vk_control] > 13 then
      begin
        mousemode := 2;
      end
      else
      begin
        mousemode := 0;
      end;

    end;

  end;


  if mousemode = 3 then
  begin
    if my <> 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
			city.IPL[selipl].InstObjects[selitem].rux := city.IPL[selipl].InstObjects[selitem].rux + my * blobs * 3;
			city.IPL[selipl].InstObjects[selitem].SetGTARotation(city.IPL[selipl].InstObjects[selitem].rux, city.IPL[selipl].InstObjects[selitem].ruy, city.IPL[selipl].InstObjects[selitem].ruz);
		end;

		if mx <> 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
			city.IPL[selipl].InstObjects[selitem].ruy := city.IPL[selipl].InstObjects[selitem].ruy + mx * blobs * 3;
			city.IPL[selipl].InstObjects[selitem].SetGTARotation(city.IPL[selipl].InstObjects[selitem].rux, city.IPL[selipl].InstObjects[selitem].ruy, city.IPL[selipl].InstObjects[selitem].ruz);
		end;
	end;

	if mousemode = 1 then
	begin
		if my < 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
			city.IPL[selipl].InstObjects[selitem].Location[2] := city.IPL[selipl].InstObjects[selitem].Location[2] - (cos(chead) * my * blobs);
		end;

		if my > 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
			city.IPL[selipl].InstObjects[selitem].Location[2] := city.IPL[selipl].InstObjects[selitem].Location[2] - (cos(chead) * my * blobs);
		end;
	end;


	if mousemode = 2 then
	begin
		if mx <> 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
			city.IPL[selipl].InstObjects[selitem].ruz := city.IPL[selipl].InstObjects[selitem].ruz + mx * blobs * 3;
			city.IPL[selipl].InstObjects[selitem].SetGTARotation(city.IPL[selipl].InstObjects[selitem].rux, city.IPL[selipl].InstObjects[selitem].ruy, city.IPL[selipl].InstObjects[selitem].ruz);
		end;
	end;



	if mousemode = 0 then
	begin
		// left
		if mx < 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
			city.IPL[selipl].InstObjects[selitem].Location[0] := city.IPL[selipl].InstObjects[selitem].Location[0] + (cos(chead + 1.57079633) * mx * blobs);
			city.IPL[selipl].InstObjects[selitem].Location[1] := city.IPL[selipl].InstObjects[selitem].Location[1] + (sin(chead + 1.57079633) * mx * blobs);
		end;

		// right
		if mx > 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
			city.IPL[selipl].InstObjects[selitem].Location[0] := city.IPL[selipl].InstObjects[selitem].Location[0] + (cos(chead + 1.57079633) * mx * blobs);
			city.IPL[selipl].InstObjects[selitem].Location[1] := city.IPL[selipl].InstObjects[selitem].Location[1] + (sin(chead + 1.57079633) * mx * blobs);
		end;

		if my < 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
			city.IPL[selipl].InstObjects[selitem].Location[0] := city.IPL[selipl].InstObjects[selitem].Location[0] + (cos(chead) * my * blobs);
			city.IPL[selipl].InstObjects[selitem].Location[1] := city.IPL[selipl].InstObjects[selitem].Location[1] + (sin(chead) * my * blobs);
		end;

		if my > 0 then
		begin
			makeundo(selipl, selitem, 1, 'edited');
      city.IPL[selipl].InstObjects[selitem].Location[0] := city.IPL[selipl].InstObjects[selitem].Location[0] + (cos(chead) * my * blobs);
      city.IPL[selipl].InstObjects[selitem].Location[1] := city.IPL[selipl].InstObjects[selitem].Location[1] + (sin(chead) * my * blobs);
    end;

  end;

  if PrefabOf(selipl, selitem) > 0 then
    CarryPrefab(city.IPL[selipl].InstObjects[selitem], before);   // las demas piezas, detras
  panelpending := True;
  a2mp;

  GetWindowRect(GlPanel.Handle, rect);

  middleX := rect.Left + ((rect.right - rect.left) div 2);
  middleY := rect.top + ((rect.bottom - rect.top) div 2);

  // Set the mouse position to the middle of our window
  SetCursorPos(middleX, middleY);
  //  SetCursorPos(left + middleX, top + middleY + glpanel.top);

  // Se lee donde ha quedado de verdad: con escalado de pantalla puede variar un
  // pixel, y el objeto se iria moviendo solo.
  GetCursorPos(oldpos);
  oldpos    := GlPanel.ScreenToClient(oldpos);
  MouseXVal := oldpos.x;
  MouseYVal := oldpos.y;

  if cursorseen = True then
  begin
    ShowCursor(False);
    cursorseen := False;
  end;

{
  exit;

  ObjV[0] := city.IPL[selipl].InstObjects[selitem].Location[0];
  ObjV[1] := city.IPL[selipl].InstObjects[selitem].Location[1];
  ObjV[2] := city.IPL[selipl].InstObjects[selitem].Location[2];

  ScreenToWorldCoords(X, Y, ObjV, MoveMode, OutV);

  SendV[0] := 0;
  SendV[1] := 0;
  SendV[2] := 0;

  if (MoveMode = SCREEN_XYPLANE) then
  begin
    SendV[0] := (OutV[0] - StartV[0]);
    SendV[1] := (OutV[1] - StartV[1]);

    if SendV[0] > 10 then
      exit;
    if SendV[1] > 10 then
      exit;

    SendV[2] := 0;
  end;

  if (MoveMode = SCREEN_ZAXIS) then
  begin
    SendV[0] := 0;
    SendV[1] := 0;
    SendV[2] := OutV[2] - StartV[2];
    if SendV[2] > 1 then
      exit;
  end;

  city.IPL[selipl].InstObjects[selitem].Location[0] := city.IPL[selipl].InstObjects[selitem].Location[0] + SendV[0];
  city.IPL[selipl].InstObjects[selitem].Location[1] := city.IPL[selipl].InstObjects[selitem].Location[1] + SendV[1];
  city.IPL[selipl].InstObjects[selitem].Location[2] := city.IPL[selipl].InstObjects[selitem].Location[2] + SendV[2];

  ObjV[0] := city.IPL[selipl].InstObjects[selitem].Location[0];
  ObjV[1] := city.IPL[selipl].InstObjects[selitem].Location[1];
  ObjV[2] := city.IPL[selipl].InstObjects[selitem].Location[2];

  ScreenToWorldCoords(X, Y, ObjV, MoveMode, StartV);

	updateeditorfromipl;
}
end;

function TGtaEditor.calculatecenterofmapping: t3drect;
var
  L, i: integer;
begin

  Result[0] := geometry.AffineVectorMake(99999, 999999, 99999);
  Result[1] := geometry.AffineVectorMake(-99999, -999999, -99999);

  for L := 0 to high(city.IPL) do
  begin
    for i := 0 to high(city.IPL[L].InstObjects) do
    begin

      with city.IPL[L].InstObjects[i] do
      begin

        if (deleted = True) or (added = False) then
          continue;

        if Location[0] < Result[0][0] then
          Result[0][0] := Location[0];
        if Location[1] < Result[0][1] then
          Result[0][1] := Location[1];
        if Location[2] < Result[0][2] then
          Result[0][2] := Location[2];

        if Location[0] > Result[1][0] then
          Result[1][0] := Location[0];
        if Location[1] > Result[1][1] then
          Result[1][1] := Location[1];
		if Location[2] > Result[1][2] then
          Result[1][2] := Location[2];

      end; // with object

    end;
  end;

end;

// F2: duplica lo seleccionado en el mismo sitio.
procedure TGtaEditor.CloneSelection(switchnewobj: boolean);
begin
	pasteobjects(copyselection, switchnewobj);
end;

// Datos de los objetos seleccionados, sin los borrados.
// Los datos de un objeto. Sin grupo: depende de que se copien los demas.
function CopiedFrom(inst: TINST): TCopiedObject;
begin
	Result := Default(TCopiedObject);
	Result.id       := inst.id;
	Result.model    := inst.LoadedModelIndex;
	Result.color1   := inst.carcolor1;
	Result.color2   := inst.carcolor2;
	Result.Location := inst.Location;
	Result.rx       := inst.rx;
	Result.ry       := inst.ry;
	Result.rz       := inst.rz;
	Result.rw       := inst.rw;
	Result.rux      := inst.rux;
	Result.ruy      := inst.ruy;
	Result.ruz      := inst.ruz;
	Result.distance := inst.draw_distance;
	Result.materials := inst.newmaterials;
	Result.note     := inst.note;
	Result.isstatic := inst.isstatic;
	Result.rawcar   := inst.rawcar;
	Result.prefab     := inst.prefab;
	Result.prefabname := PlacedName(inst.prefab);
end;

function TGtaEditor.copyselection: TCopiedObjects;
var
	i, k, n: integer;
	inst: TINST;
begin
	SetLength(Result, lb_selection.items.count);
	n := 0;
	CountGroups(lb_selection.Items);

	for i := 0 to lb_selection.items.count - 1 do
	begin
		textparser.setworkspace(lb_selection.Items[i]);
		inst := city.IPL[textparser.intindex(0)].InstObjects[textparser.intindex(1)];
		if inst.deleted then
			continue;

		Result[n] := CopiedFrom(inst);
		if PieceSelected then
			Result[n].prefabname := '';   // una pieza sola se copia suelta
		// una parte de un grupo se copia suelta; cada uno que vaya entero sera otro grupo
		for k := 0 to High(inst.groupids) do
			if LiveGroup(inst.groupids[k]) and (Groups[inst.groupids[k] - 1].picked = Groups[inst.groupids[k] - 1].count) then
			begin
				SetLength(Result[n].groupids, Length(Result[n].groupids) + 1);
				Result[n].groupids[High(Result[n].groupids)] := inst.groupids[k];
			end;
		n := n + 1;
	end;

	SetLength(Result, n);
end;

// Crea los objetos donde estaban al copiarlos. Con select, quedan seleccionados.
procedure TGtaEditor.pasteobjects(const objects: TCopiedObjects; select: boolean);
var
	i, k, iplidx, item: integer;
	inst: TINST;
	copies: array of integer;   // grupo copiado -> el de sus copias
	prefabs_: array of integer;   // y lo mismo con los prefabs
begin
	if (Length(objects) = 0) or (length(city.IPL) = 0) then
		exit;

	iplidx := high(city.IPL);
	SetLength(copies, Length(Groups) + 1);
	prefabs_ := nil;
	makeundogroup();
	if select then
		lb_selection.items.clear;

	for i := 0 to High(objects) do
	begin
		item := length(city.IPL[iplidx].InstObjects);
		setlength(city.IPL[iplidx].InstObjects, item + 1);
		inst := TINST.Create;
		city.IPL[iplidx].InstObjects[item] := inst;
		makeundo(iplidx, item, 0, 'added object');

		inst.id   := objects[i].id;
		inst.Name := 'added object!';

		// el modelo pudo descargarse desde que se copio: entonces se carga solo
		inst.LoadedModelIndex := -1;
		if (objects[i].model >= 0) and (objects[i].model < GtaObject.ComponentCount) and
			(GtaObject.Components[objects[i].model] is TDFFUnit) then
			if TDFFUnit(GtaObject.Components[objects[i].model]).IDE = inst.id then
				inst.LoadedModelIndex := objects[i].model;

		inst.int_id    := 0;
		inst.carcolor1 := objects[i].color1;
		inst.carcolor2 := objects[i].color2;
		inst.Location  := objects[i].Location;
		inst.rx  := objects[i].rx;
		inst.ry  := objects[i].ry;
		inst.rz  := objects[i].rz;
		inst.rw  := objects[i].rw;
		inst.rux := objects[i].rux;
		inst.ruy := objects[i].ruy;
		inst.ruz := objects[i].ruz;
		inst.draw_distance := objects[i].distance;
		inst.newmaterials := objects[i].materials;
		inst.note     := objects[i].note;
		inst.isstatic := objects[i].isstatic;
		inst.rawcar := objects[i].rawcar;
		SetLength(inst.groupids, Length(objects[i].groupids));   // al crearse en orden, quedan ordenados
		for k := 0 to High(inst.groupids) do
		begin
			if copies[objects[i].groupids[k]] = 0 then
				copies[objects[i].groupids[k]] := CopyOfGroup(objects[i].groupids[k]);
			inst.groupids[k] := copies[objects[i].groupids[k]];
		end;
		if objects[i].prefabname <> '' then
		begin
			if objects[i].prefab > High(prefabs_) then
				SetLength(prefabs_, objects[i].prefab + 1);
			if prefabs_[objects[i].prefab] = 0 then
				prefabs_[objects[i].prefab] := AddPlaced(objects[i].prefabname);
			inst.prefab := prefabs_[objects[i].prefab];
		end;

		inst.lod     := -1;
		inst.haslod  := False;
		inst.rootlod := True;
		inst.added   := True;
		inst.deleted := False;
		if inst.prefab = 0 then
			addrecent(inst.id);   // las piezas no: se coloca el prefab, no ellas

		if select then
		begin
			selipl  := iplidx;
			selitem := item;
			lb_selection.items.add(format('%d %d', [iplidx, item]));
		end;
	end;

	mapedited();
	makeundogroup();
	if select then
		refreshselectedobjectineditors();
	saveeditorinfo();
end;

// Anade al mapa los objetos de unas lineas de codigo. Devuelve cuantas valian.
function TGtaEditor.importlines(lines: TStrings): integer;
var
  L, i, j, o: integer;
  tmpstr:   string;
  iplidx:   integer;
  before, removed, positions: integer;
  iscar:    boolean;
  idei:     integer;
  tempoint: tvector3f;
  radius:   single;
  sinx, siny, sinz, cosx, cosy, cosz: single;
  created: TStringList;   // variables de los objetos creados, para sus texturas
  notes: TStringList;     // la de cada linea

begin

  BeginGroupImport(lines);
  BeginPrefabImport;
  BeginPathImport(lines);
  positions := ImportRawPos(lines);
  created := TStringList.Create;
  notes  := TStringList.Create;
  lines  := PawnStatements(lines, notes);
  iplidx := high(city.IPL);
  before := length(city.IPL[iplidx].InstObjects);
  removed := 0;

  for i := 0 to lines.Count - 1 do
  begin

	try
    iscar := False;
    if ImportMaterial(lines[i], created) or ImportStatic(lines[i], created) then
      continue;

    j := pos('createobject', lowercase(lines[i]));

    // not found, try streamer createdynamicobject
    if j = 0 then
      j := pos('createdynamicobject', lowercase(lines[i]));

    if j = 0 then
    begin
      j := pos('removebuildingforplayer', lowercase(lines[i]));

      if j > 0 then
      begin

        j := pos('(', lines[i]);
        o := pos(')', lines[i]);

        if j > 0 then
        begin
		  tmpstr := copy(lines[i], j + 1, o - j - 1);

          tmpstr := textparser.stripcomments('//', tmpstr);
          textparser.setworkspace(tmpstr);

          idei     := textparser.intindex(1);
          tempoint := geometry.AffineVectorMake(textparser.fltindex(2), textparser.fltindex(3), textparser.fltindex(4));
          radius   := textparser.fltindex(5);

          for L := 0 to high(city.IPL) do
          begin
            for j := 0 to high(city.IPL[L].InstObjects) do
            begin

              with city.IPL[L].InstObjects[j] do
              begin

                // como en el juego, no quita objetos creados: en un .pwn van antes
                if (id <> idei) or added then
                  continue;

                if (geometry.VectorDistance(Location, tempoint) < radius) then
                begin
                  Deleted := True;
                  removed := removed + 1;
                end;

              end;
            end;
          end;

		end;

		continue;
	  end;

    end; // removebuilding

	// CreateVehicle(400, 231.1018, 1855.6725, 21.7846, 0.0000, -1, -1, 100);

	if j = 0 then
	begin
      j := pos('createvehicle', lowercase(lines[i]));

      if j = 0 then
        j := pos('addstaticvehicle', lowercase(lines[i]));

      if j = 0 then
        j := pos('addvehicle', lowercase(lines[i]));

      if j = 0 then
        j := pos('addspecialvehicle', lowercase(lines[i]));


      if (j <> 0) then
        iscar := True;

    end;

	if j = 0 then
      continue; // no CreateObject no cake!

    j := pos('(', lines[i]);
    o := pos(')', lines[i]);

    if j > 0 then
    begin
      tmpstr := copy(lines[i], j + 1, o - j - 1);

      tmpstr := textparser.stripcomments('//', tmpstr);
      textparser.setworkspace(tmpstr);

      // en un archivo entero hay lineas que no crean nada: CreateObject(modelid, ...)
      if StrToIntDef(trim(textparser.indexed(0)), 0) <= 0 then
        continue;

      setlength(city.IPL[iplidx].InstObjects, length(city.IPL[iplidx].InstObjects) + 1);

      city.IPL[iplidx].InstObjects[high(city.IPL[iplidx].InstObjects)] := TINST.Create;

      with city.IPL[iplidx].InstObjects[high(city.IPL[iplidx].InstObjects)] do
      begin

        //if textparser.indexed(0) > 0 

        try
          id   := StrToInt(trim(textparser.indexed(0)));
          Name := 'added object!';
          LoadedModelIndex := -1;

          int_id      := 0;
          Location[0] := textparser.fltindex(1);
          Location[1] := textparser.fltindex(2);
          Location[2] := textparser.fltindex(3);

          if iscar = True then
          begin
            SetGTARotation(0, 0, textparser.fltindex(4));

            carcolor1 := textparser.intindex(5);
            carcolor2 := textparser.intindex(6);

          end
          else
          begin
            SetGTARotation(textparser.fltindex(4), textparser.fltindex(5), textparser.fltindex(6));
            // en CreateDynamicObject ese parametro es el mundo virtual
            if (pos('createobject', lowercase(lines[i])) > 0) and (textparser.foo.Count > 7) then
              draw_distance := StrToFloatDef(trim(textparser.indexed(7)), 0);
          end;

          lod := -1;

          haslod  := False;
          rootlod := True;

          added   := True;
          deleted := False;
          ReadNote(notes[i], city.IPL[iplidx].InstObjects[high(city.IPL[iplidx].InstObjects)]);
          if iscar = False then
            created.AddObject(ObjectVariable(lines[i]), city.IPL[iplidx].InstObjects[high(city.IPL[iplidx].InstObjects)]);
        except
        end;

      end;

	end;

		except end;

	end;

  created.Free;
  notes.Free;
  lines.Free;   // la copia de PawnStatements
  EndPathImport;
  Result := length(city.IPL[iplidx].InstObjects) - before + removed + positions;
  if Result > 0 then
    mapedited();
end;

function TGtaEditor.importreadwriter: boolean;
var
  n, first: integer;
begin
  first := length(city.IPL[high(city.IPL)].InstObjects);
  n := importlines(readwriter.Lines);
  Result := n > 0;
  if n = 0 then
    MessageDlg('No objects were found to import.', mtInformation, [mbOK], 0)
  else
  begin
    ShowToast(format('%d objects imported', [n]));
    lookatnew(first);
  end;
end;

procedure TGtaEditor.mi_importpasteClick(Sender: TObject);
begin

  if (ensureworld = False) or (readytoimport = False) then
  begin
    leavemenu(False);
    exit;
  end;
  readwriter.Lines.SetText(PChar(clipboard.astext));
  leavemenu(importreadwriter);
end;

procedure TGtaEditor.dassaddsaClick(Sender: TObject);
var
  i, l: integer;
begin

  for L := 0 to high(city.IPL) do
  begin
    for i := 0 to high(city.IPL[L].InstObjects) do
    begin

      with city.IPL[L].InstObjects[i] do
      begin

			// WTF je to.
				if ((id <> 1209)
	and (id <> 1302  )
	and (id <> 1776 )
	and (id <> 1775)
	and (id <> 955)) then
	continue;

				added := True;

			end;

		end;
	end;

end;


procedure TGtaEditor.switch2img(imgidx: integer);
begin

	if imgidx = lastimg then exit;

	IMGLoadImg(PChar(city.imgfile[imgidx]));
	lastimg := imgidx;

end;

// Un objeto en una linea, para las listas de deshacer y rehacer.
function TGtaEditor.objectstate(group, iplf, ipli: integer; const reason: string): string;
begin
	Result := format('1,%d,%d,%d,%d,%s,%0.9f,%0.9f,%0.9f,%0.9f,%0.9f,%0.9f,%0.9f,%d,%d,%0.9f,%0.9f,%0.9f,%d,%d,%0.4f,%s,%s,%s', [group,
	iplf,
	ipli,
	city.IPL[iplf].InstObjects[ipli].id,
	'FF',
	city.IPL[iplf].InstObjects[ipli].Location[0],
	city.IPL[iplf].InstObjects[ipli].Location[1],
	city.IPL[iplf].InstObjects[ipli].Location[2],
	city.IPL[iplf].InstObjects[ipli].rx,
	city.IPL[iplf].InstObjects[ipli].ry,
	city.IPL[iplf].InstObjects[ipli].rz,
	city.IPL[iplf].InstObjects[ipli].rw,
	byte(city.IPL[iplf].InstObjects[ipli].added),
	byte(city.IPL[iplf].InstObjects[ipli].deleted),
	city.IPL[iplf].InstObjects[ipli].rux,
	city.IPL[iplf].InstObjects[ipli].ruy,
	city.IPL[iplf].InstObjects[ipli].ruz,
	city.IPL[iplf].InstObjects[ipli].carcolor1,
	city.IPL[iplf].InstObjects[ipli].carcolor2,
	city.IPL[iplf].InstObjects[ipli].draw_distance,
	MaterialsToText(city.IPL[iplf].InstObjects[ipli].newmaterials),
	ExtrasToText(city.IPL[iplf].InstObjects[ipli]),
	reason]);
end;

// Grupo de una linea de esas listas; cada grupo se deshace de una vez.
function undogroupof(const line: string): integer;
begin
	textparser.setworkspace(line);
	Result := textparser.intindex(1);
end;

procedure TGtaEditor.makeundo(iplf, ipli: integer; typ: integer; reason:string);
var
	i: integer;
	kind, saved: string;
begin
	forgetnearby;

// Al deshacer se vuelve al primer estado del grupo: con guardar ese basta.
	saved := format(',%d,%d,%d,', [undogroup, iplf, ipli]);
	for i := undostack.Items.Count - 1 downto 0 do
	begin
		kind := undostack.Items[i];
		if pos(format(',%d,', [undogroup]), kind) <> 2 then
			break; // otro grupo
		if pos(saved, kind) = 2 then
			exit;
	end;

	redostates.Clear;	// un cambio nuevo: ya no hay nada que rehacer
	redosteps.Clear;

// type 0: delete this object on undo (was added later), type 1: revert to previous settings.

if typ = 0 then
	undostack.Items.Add(format('0,%d,%d,%d,%s', [undogroup, iplf, ipli, reason]))
else
	undostack.Items.Add(objectstate(undogroup, iplf, ipli, reason));

end;

// Vuelve a poner un objeto como estaba al guardar esa linea.
procedure TGtaEditor.restorestate(const line: string);
var
	iplf, ipli: integer;
begin
	forgetnearby;
	textparser.setworkspace(line);
	iplf:= textparser.intindex(2);
	ipli:= textparser.intindex(3);

	if city.IPL[iplf].InstObjects[ipli].id <> textparser.intindex(4) then
		city.IPL[iplf].InstObjects[ipli].LoadedModelIndex:= -1; // otro modelo
	city.IPL[iplf].InstObjects[ipli].id:= textparser.intindex(4);
	city.IPL[iplf].InstObjects[ipli].Name:= textparser.indexed(5);
	city.IPL[iplf].InstObjects[ipli].Location[0]:= textparser.fltindex(6);
	city.IPL[iplf].InstObjects[ipli].Location[1]:= textparser.fltindex(7);
	city.IPL[iplf].InstObjects[ipli].Location[2]:= textparser.fltindex(8);
	city.IPL[iplf].InstObjects[ipli].rx:= textparser.fltindex(9);
	city.IPL[iplf].InstObjects[ipli].ry:= textparser.fltindex(10);
	city.IPL[iplf].InstObjects[ipli].rz:= textparser.fltindex(11);
	city.IPL[iplf].InstObjects[ipli].rw:= textparser.fltindex(12);
	city.IPL[iplf].InstObjects[ipli].added:= textparser.fltindex(13) = 1;
	city.IPL[iplf].InstObjects[ipli].deleted:= textparser.fltindex(14) = 1;
	city.IPL[iplf].InstObjects[ipli].unseen:= False; // que se vea lo que se deshace
	city.IPL[iplf].InstObjects[ipli].rux:= textparser.fltindex(15);
	city.IPL[iplf].InstObjects[ipli].ruy:= textparser.fltindex(16);
	city.IPL[iplf].InstObjects[ipli].ruz:= textparser.fltindex(17);
	city.IPL[iplf].InstObjects[ipli].carcolor1:= textparser.intindex(18);
	city.IPL[iplf].InstObjects[ipli].carcolor2:= textparser.intindex(19);
	city.IPL[iplf].InstObjects[ipli].draw_distance:= textparser.fltindex(20);
	city.IPL[iplf].InstObjects[ipli].newmaterials:= TextToMaterials(textparser.indexed(21));
	TextToExtras(textparser.indexed(22), city.IPL[iplf].InstObjects[ipli]);
end;

// CTRL+Z: deshace el ultimo grupo de cambios.
procedure TGtaEditor.undolast;
var
	line: string;
	iplf, ipli, group: integer;
begin
	if undostack.Items.Count < 1 then
		exit;
	group := undogroupof(undostack.Items[undostack.Items.Count - 1]);
	panelpending := selipl > 0;

	while (undostack.Items.Count > 0) and (undogroupof(undostack.Items[undostack.Items.Count - 1]) = group) do
	begin
		line := undostack.Items[undostack.Items.Count - 1];
		textparser.setworkspace(line);
		iplf := textparser.intindex(2);
		ipli := textparser.intindex(3);

		// para rehacer: como estaba antes de deshacer, y este mismo paso
		redostates.Add(objectstate(group, iplf, ipli, 'redo'));
		redosteps.Add(line);

		if line[1] = '0' then
			city.IPL[iplf].InstObjects[ipli].deleted := True
		else
			restorestate(line);
		undostack.Items.Delete(undostack.Items.Count - 1);
	end;
	makeundogroup;	// lo siguiente no se junta con lo que queda en la lista
end;

// CTRL+Y: rehace lo ultimo que se deshizo. Un cambio nuevo vacia la lista.
procedure TGtaEditor.redolast;
var
	group, last: integer;
begin
	if redosteps.Count < 1 then
		exit;
	group := undogroupof(redosteps[redosteps.Count - 1]);
	panelpending := selipl > 0;

	while (redosteps.Count > 0) and (undogroupof(redosteps[redosteps.Count - 1]) = group) do
	begin
		last := redosteps.Count - 1;
		restorestate(redostates[last]);
		undostack.Items.Add(redosteps[last]);
		redostates.Delete(last);
		redosteps.Delete(last);
	end;
	makeundogroup;
end;

procedure TGtaEditor.makeundogroup;
begin
	if undohold = False then
		undogroup:= undogroup + 1;
end;

procedure TGtaEditor.QuickSort(iLo, iHi: Integer);
var
	 Lo, Hi, Pivot, T: Integer;
begin
	 Lo := iLo;
	 Hi := iHi;

	 Pivot:= integer(list_ideall.Items.Objects[(Lo + Hi) div 2]);

	 repeat

		 while integer(list_ideall.Items.Objects[Lo]) < Pivot do Inc(Lo);
		 while integer(list_ideall.Items.Objects[Hi]) > Pivot do Dec(Hi);

		 if Lo <= Hi then
		 begin

			 list_ideall.Items.Move(Lo, Hi);

			 Inc(Lo);
			 Dec(Hi);
		 end;
	 until Lo > Hi;
	 if Hi > iLo then QuickSort(iLo, Hi) ;
	 if Lo < iHi then QuickSort(Lo, iHi) ;
end;


// La ventana pasa a ser la activa o deja de serlo.
procedure TGtaEditor.WMActivate(var Msg: TWMActivate);
begin
  inherited;
  if maploaded and (Msg.Active = WA_INACTIVE) then
    letgo;
end;

procedure TGtaEditor.WMNCHitTest(var Msg: TWMNCHitTest);
begin
	inherited;
	
//	if Msg.Result = htClient then Msg.Result := htCaption;
end;



procedure TGtaEditor.convert_some_collsClick(Sender: TObject);
var
	i: integer;
	map, filebuff: Tmemorystream;
	collindex: integer;
	fobj: pobjs;
	avail2render: integer;
	dffloader:    TDffLoader;
	coll: TColObject;
	iide, ii: integer;
begin

if city.idetable = nil then begin
	showmessage('load the map.. or something.');
	exit;
end;


map:= tmemorystream.create;

//	city.IPL[selipl].InstObjects[selitem]

  for iide := 0 to high(city.IPL) do
  begin
	  for ii := 0 to high(city.IPL[iide].InstObjects) do
	  begin


		i:= city.IPL[iide].InstObjects[ii].id;


		if ((FileExists(working_gta_dir + '\gta_shapes\' + inttostr(i) + '.nsm')) or (FileExists(working_gta_dir + '\gta_shapes\' + inttostr(i) + '.nsg'))) then begin

			map.Write(i, sizeof(i));

			map.Write(city.IPL[iide].InstObjects[ii].Location[0], sizeof(city.IPL[iide].InstObjects[ii].Location[0]));
			map.Write(city.IPL[iide].InstObjects[ii].Location[1], sizeof(city.IPL[iide].InstObjects[ii].Location[1]));
			map.Write(city.IPL[iide].InstObjects[ii].Location[2], sizeof(city.IPL[iide].InstObjects[ii].Location[2]));

			map.Write(city.IPL[iide].InstObjects[ii].rx, sizeof(city.IPL[iide].InstObjects[ii].rx));
			map.Write(city.IPL[iide].InstObjects[ii].ry, sizeof(city.IPL[iide].InstObjects[ii].ry));
			map.Write(city.IPL[iide].InstObjects[ii].rz, sizeof(city.IPL[iide].InstObjects[ii].rz));
			map.Write(city.IPL[iide].InstObjects[ii].rw, sizeof(city.IPL[iide].InstObjects[ii].rw));

		end;


	  end;
  end;

  map.SaveToFile(working_gta_dir + '\gta_shapes\game.map');
  map.free;


  for iide := 0 to high(city.IDE) do
  begin
	if city.IDE[iide].Objects <> nil then
	  for ii := 0 to high(city.IDE[iide].Objects) do
	  begin
		i:= city.IDE[iide].Objects[ii].ID;

//	if (city.idetable.items[i] = nil) then
//		continue;

	fobj:= findIDE(i, true);

	if fobj = nil then continue;

	// vehicles are 400-611
	if ((i >= 400) and (i <= 611)) then begin

		if (fobj.Modelidx <> -1) and (fobj.modelinimg <> -1) then begin

			switch2img(fobj.modelinimg);

			filebuff      := Tmemorystream.Create;
			filebuff.size := IMGGetThisFile(fobj.Modelidx).sizeblocks * 2048;

			IMGExportBuffer(fobj.Modelidx, filebuff.Memory);

			dffloader:= TDffLoader.create;
			dffloader.filenint := GetTempDir + fobj.ModelName + '.dff';
			dffloader.LoadFromStream(filebuff);

			if dffloader <> nil then begin

				  if (length(dffloader.Clump) > 0) then begin

					if (dffloader.Clump[0].col3 <> nil) then begin

						coll:= TColObject.Create(self);
						dffloader.Clump[0].col3.Seek(0, soFromBeginning);

						if (coll.LoadFromStream(dffloader.Clump[0].col3) <> false) then
							coll2newton(inttostr(fobj.ID), coll)
						else
							Memo1.Lines.add('failed dff coll for: ' + fobj.modelname);

						coll.Free;

						continue;
					end;
				end;

			end;

			filebuff.Free;
			dffloader.Free;

		end;


	end;


	collindex:= loadcoll(fobj);

	if collindex <> -1 then
		coll2newton(inttostr(fobj.ID), TColObject(gtaobject.Components[collindex]));

	end;
	end;


	// TODO: shape for WATER.
	// TODO: export world data

end;

function TGtaEditor.loadcoll(fobj: Pobjs): integer;
var
	collindex: integer;
	filebuff: Tmemorystream;
	newcoll: TColObject;
begin

	collindex := IsCollLoaded(fobj.ModelName);

          if collindex = -1 then
          begin

            if city.idemapping[fobj.ID] <> nil then
            begin
              with city.idemapping[fobj.ID] as TIDEinforecord do
              begin

                if ((collectionfileindex <> -1) and (collectionfileindex <> -1)) then
                begin

                  filebuff := ReadImgFile(imgindex, collectionfileindex);

                  while True = True do
                  begin
                    newcoll := TColObject.Create(GtaObject);

                    if newcoll.LoadFromStream(filebuff) = True then
                      newcoll.Name := lowercase(newcoll.Name)
                    else
                      break;

                  end;

                  filebuff.Free;

                end;
              end;

            end;

            // we loaded it.
			collindex := IsCollLoaded(fobj.ModelName);

		  end; // is coll loaded

	result:= collindex;

end;

procedure TGtaEditor.coll2newton(fname: string; coll: TColObject);
  var
	cachefile: Tmemorystream;
	pieces: array[0..255] of PNewtonCollision;
	compound_a: PNewtonCollision;
	trimesh: PNewtonCollision;
	usedpieces: integer;
	mkoffset: TMatrix4f;
	i: integer;
	blargh: array [0..2] of TVector3F;
  begin

	with coll do begin

	usedpieces:= 0;

	If not DirectoryExists(working_gta_dir + '\gta_shapes\') then
		MkDir(working_gta_dir + '\gta_shapes\');

	  for i := 0 to length(Box) - 1 do begin

		mkoffset := identity;

		mkoffset[3, 0] := box[i].min[0] + ((box[i].max[0] - box[i].min[0]) * 0.5);
		mkoffset[3, 1] := box[i].min[1] + ((box[i].max[1] - box[i].min[1]) * 0.5);
		mkoffset[3, 2] := box[i].min[2] + ((box[i].max[2] - box[i].min[2]) * 0.5);

		pieces[usedpieces]:= NewtonCreateBox(nworld, box[i].max[0] - box[i].min[0], box[i].max[1] - box[i].min[1], box[i].max[2] - box[i].min[2], 0, @mkoffset[0, 0]);
		Inc(usedpieces);

		//materialcolors[matmappers[box[i].surf.mat]]
		//box[i].min[0], box[i].min[1], box[i].min[2];

	  end;

	  for i := 0 to length(Sphere) - 1 do begin

		mkoffset := identity;
		mkoffset[3, 0] := Sphere[i].pos[0];
		mkoffset[3, 1] := Sphere[i].pos[1];
		mkoffset[3, 2] := Sphere[i].pos[2];

	   pieces[usedpieces]:= NewtonCreateSphere(nworld, Sphere[i].r, Sphere[i].r, Sphere[i].r, 0, @mkoffset[0, 0]);
	   Inc(usedpieces);

	  end;

	  if (usedpieces > 0) then begin
		compound_a:= NewtonCreateCompoundCollision(nworld, usedpieces, pieces[0], 0);

		cachefile := Tmemorystream.Create;
		NewtonCollisionSerialize(nworld, compound_a, cachewrite, cachefile);
		cachefile.SaveToFile(working_gta_dir + '\gta_shapes\' + fname + '.nsg');
		cachefile.Free;

	  end;

	  // serialize it
	  // gzip it

	  if (length(Face[0]) > 0) then begin

		trimesh:= NewtonCreateTreeCollision(nworld, 0);

		// start adding faces to the collision tree
		NewtonTreeCollisionBeginBuild(trimesh);

		  for i := 0 to length(Face[0]) - 1 do // 0 = model, 1 = shadow
		  begin

			//glcolor3ubv(@materialcolors[matmappers[face[k][i].surf.mat]]);

			blargh[0]:= Vertex[0][  Face[0][i].a  ].v;
			blargh[1]:= Vertex[0][  Face[0][i].b  ].v;
			blargh[2]:= Vertex[0][  Face[0][i].c  ].v;

			NewtonTreeCollisionAddFace(trimesh, 3, @blargh[0][0], 12, 0);

		  end;

		  NewtonTreeCollisionEndBuild(trimesh, 1);

		cachefile := Tmemorystream.Create;
		NewtonCollisionSerialize(nworld, trimesh, cachewrite, cachefile);
		cachefile.SaveToFile(working_gta_dir + '\gta_shapes\' + fname + '.nsm');
		cachefile.Free;


	  end;


	end;

end;

procedure TGtaEditor.btn_exportmapClick(Sender: TObject);
//var
//	iide, ii, i: integer;
//	map: tmemorystream;
begin

{
map:= TStringlist.create;

//	city.IPL[selipl].InstObjects[selitem]

  for iide := 0 to high(city.IPL) do
  begin
	  for ii := 0 to high(city.IPL[iide].InstObjects) do
	  begin


		i:= city.IPL[iide].InstObjects[ii].id;


		if ((FileExists(working_gta_dir + '\gta_shapes\' + inttostr(i) + '.nsm')) or (FileExists(working_gta_dir + '\gta_shapes\' + inttostr(i) + '.nsg'))) then begin


			map.Add(format('%d %0.5f %0.5f %0.5f %0.5f %0.5f %0.5f %0.5f ', [i, city.IPL[iide].InstObjects[ii].Location[0], city.IPL[iide].InstObjects[ii].Location[1], city.IPL[iide].InstObjects[ii].Location[2],
			city.IPL[iide].InstObjects[ii].rx,
			city.IPL[iide].InstObjects[ii].ry,
			city.IPL[iide].InstObjects[ii].rz,
			city.IPL[iide].InstObjects[ii].rw
			]))


		end;


	  end;
  end;

  map.SaveToFile(working_gta_dir + '\gta_shapes\' + inttostr(i) + '.mapt');
}
end;

finalization
  redostates.Free;
  redosteps.Free;

end.

