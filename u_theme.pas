{ Aspecto comun del editor: controles y ventanas oscuras, con los colores de
  u_overlay. Los controles de Windows no admiten fondo oscuro, asi que estos se
  dibujan enteros.

    TDarkButton    boton; Flat para barras y menus, Primary para el principal.
    TDarkCheck     casilla con su texto.
    TDarkTabs      pestanas: una siempre abierta, y debajo lo suyo. Quien las usa cambia el
                   contenido en OnChange.
    TDarkSplitter  separador entre dos zonas de un panel.
    TDarkForm      ventana modal, con el aspecto de los paneles. Enter pulsa DefaultButton; Esc la cierra si
                   EscCloses.

  ShowMessage, MessageDlg e InputQuery sustituyen a los de Dialogs: basta con
  poner u_theme detras de Dialogs en el uses. }
unit u_theme;

{$mode delphi}

interface

uses
  u_lang, Windows, Classes, SysUtils, Math, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, LCLType, u_overlay, u_motion;

type
  TDarkButton = class(TCustomControl)
  private
    FHover, FDown, FPrimary, FFlat, FActive: boolean;
    FDetail: string;
    FBack, FFore: TColorFade;
    procedure SetPrimary(value: boolean);
    procedure SetActive(value: boolean);
  protected
    procedure Paint; override;
    procedure TextChanged; override;
    procedure EnabledChanged; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    procedure DblClick; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure KeyDown(var Key: word; Shift: TShiftState); override;
  public
    ModalResult: TModalResult;   // si no es mrNone, cierra su ventana
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    constructor Make(where: TWinControl; const text: string; x, y, w, h: integer; click_: TNotifyEvent);
    procedure Click; override;
    property Primary: boolean read FPrimary write SetPrimary;
    // Sin borde ni fondo hasta que se senala, y con el texto a la izquierda si
    // tiene Detail.
    property Flat: boolean read FFlat write FFlat;
    property Active: boolean read FActive write SetActive;   // resaltado
    property Detail: string read FDetail write FDetail;      // texto apagado a la derecha
    property Caption;
    property OnClick;
  end;

  TDarkCheck = class(TCustomControl)
  private
    FChecked, FHover: boolean;
    FTick, FEdge: TColorFade;
    FOnChange: TNotifyEvent;
    procedure SetChecked(value: boolean);
  protected
    procedure Paint; override;
    procedure TextChanged; override;
    procedure EnabledChanged; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure DblClick; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure KeyDown(var Key: word; Shift: TShiftState); override;
  public
    constructor Make(where: TWinControl; const text: string; x, y, w: integer; change: TNotifyEvent);
    destructor Destroy; override;
    procedure Click; override;
    property Checked: boolean read FChecked write SetChecked;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  { Para que cada seccion de un panel sea una ventana con su pestana. Va en una fila propia, y
    se enlazan en orden con Add: la primera es la 0.
      FTabs := TDarkTabs.Make(Self, 28, TabChange);
      FTabs.Add('All objects');   FTabs.Add('Saved', 'Texto de ayuda'); }
  TDarkTabs = class(TCustomControl)
  private
    FItems: array of record
      text, hint: string;
      shown: boolean;
      fore: TColorFade;
    end;
    FIndex, FHover: integer;      // FHover: la que hay bajo el raton, o -1
    FLeft, FRight: TMotion;       // los lados de la abierta
    FOnChange: TNotifyEvent;
    procedure MoveStep(Sender: TObject);
    procedure SetIndex(value: integer);
    procedure SetShown(tab: integer; value: boolean);
    function GetShown(tab: integer): boolean;
    procedure Place(animate: boolean);
    function TabRect(tab: integer): TRect;
    function TabAt(x: integer): integer;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: integer); override;
    procedure MouseLeave; override;
  public
    // y: solo para el orden, si hay mas controles alineados arriba.
    constructor Make(where: TWinControl; y: integer; change: TNotifyEvent);
    destructor Destroy; override;
    procedure Add(const text: string; const hint_: string = '');
    property Index: integer read FIndex write SetIndex;      // cambiarla aqui no llama a OnChange
    property Shown[tab: integer]: boolean read GetShown write SetShown;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  TDarkSplitter = class(TSplitter)
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TDarkForm = class(TForm)
  private
    FFirst: TWinControl;
    FTitle: TPanel;
    FFade: TMotion;
    procedure FadeStep(Sender: TObject);
    procedure FormKeys(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure CloseClick(Sender: TObject);
    procedure TitleMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure AddTitle;
  protected
    procedure DoShow; override;
    procedure Paint; override;
  public
    DefaultButton: TDarkButton;
    EscCloses: boolean;
    Fades: boolean;      // aparece poco a poco; no, si lleva dentro una vista de OpenGL
    constructor CreateNew(AOwner: TComponent; Num: integer = 0); override;
    destructor Destroy; override;
    function ShowModal: integer; override;
    function AddText(const text: string; x, y: integer; color: TColor = OVERLAY_TEXT): TLabel;
    // Campo de texto con los colores del tema, dentro de un marco.
    function AddField(x, y, w: integer): TEdit;
    property First: TWinControl read FFirst write FFirst;   // recibe el teclado al abrirse
  end;

// Barra de titulo oscura (Windows 10 2004 o posterior; antes no hace nada).
procedure DarkTitle(form: TCustomForm);

procedure ShowMessage(const text: string);
function MessageDlg(const text: string; kind: TMsgDlgType; buttons: TMsgDlgButtons; help: longint): integer; overload;
function MessageDlg(const text: string; kind: TMsgDlgType; buttons: TMsgDlgButtons; help: longint; default_: TMsgDlgBtn): integer; overload;
function InputQuery(const title, prompt: string; var value: string): boolean;

implementation

const
  OFF_TEXT   = $006A6460;

function DwmSetWindowAttribute(wnd: HWND; attribute: DWORD; value: pointer; size: DWORD): HRESULT; stdcall; external 'dwmapi.dll';

procedure DarkTitle(form: TCustomForm);
const
  USE_DARK_MODE = 20;
var
  on_: BOOL;
begin
  on_ := True;
  DwmSetWindowAttribute(form.Handle, USE_DARK_MODE, @on_, SizeOf(on_));
end;

// Menus de los campos de texto y ventanas de abrir y guardar en oscuro. Windows
// no lo documenta: en las versiones que no lo tienen se quedan claros.
procedure DarkSystemMenus;
type
  TSetPreferredAppMode = function(mode: longint): longint; stdcall;
const
  FORCE_DARK = 2;
var
  setmode: TSetPreferredAppMode;
begin
  if (Win32MajorVersion < 10) or (Win32BuildNumber < 18362) then
    exit;
  setmode := TSetPreferredAppMode(GetProcAddress(LoadLibrary('uxtheme.dll'), PChar(135)));
  if Assigned(setmode) then
    setmode(FORCE_DARK);
end;

{ TDarkButton }

constructor TDarkButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  DoubleBuffered := True;
  TabStop        := True;
  Cursor         := crHandPoint;
  ControlStyle   := ControlStyle + [csOpaque];
  FBack := TColorFade.Create(Self);
  FFore := TColorFade.Create(Self);
end;

destructor TDarkButton.Destroy;
begin
  FreeAndNil(FBack);
  FreeAndNil(FFore);
  inherited;
end;

constructor TDarkButton.Make(where: TWinControl; const text: string; x, y, w, h: integer; click_: TNotifyEvent);
begin
  Create(where);
  Parent  := where;
  Caption := text;
  OnClick := click_;
  SetBounds(x, y, w, h);
end;

procedure TDarkButton.Paint;
const
  PAD = 8;
var
  back, fore: TColor;
  size: TSize;
begin
  fore := OVERLAY_TEXT;
  if FFlat then
    back := OVERLAY_BACK
  else
    back := OVERLAY_FIELD;
  if FActive then
    back := OVERLAY_LINE;
  if FHover and Enabled then
    back := OVERLAY_HOVER;
  if FDown and Enabled then
    back := OVERLAY_LINE;
  if FActive or FPrimary then
    fore := OVERLAY_MARK;
  if Enabled = False then
    fore := OFF_TEXT;

  back := FBack.Toward(back);
  fore := FFore.Toward(fore);
  Canvas.Brush.Color := back;
  Canvas.Pen.Color   := back;
  if FFlat = False then
    Canvas.Pen.Color := OVERLAY_LINE;
  if Focused and TabStop then
    Canvas.Pen.Color := OVERLAY_MARK;
  Canvas.Rectangle(0, 0, Width, Height);

  Canvas.Font.Assign(Font);
  Canvas.Font.Color  := fore;
  Canvas.Brush.Style := bsClear;
  size := Canvas.TextExtent(Caption);
  if FDetail = '' then
    Canvas.TextOut((Width - size.cx) div 2, (Height - size.cy) div 2, Caption)
  else
  begin
    Canvas.TextOut(PAD, (Height - size.cy) div 2, Caption);
    if Enabled then
      Canvas.Font.Color := OVERLAY_DIM;
    Canvas.TextOut(Width - PAD - Canvas.TextWidth(FDetail), (Height - size.cy) div 2, FDetail);
  end;
  Canvas.Brush.Style := bsSolid;
end;

procedure TDarkButton.Click;
var
  form: TCustomForm;
begin
  if Enabled = False then
    exit;
  form := GetParentForm(Self);
  inherited Click;
  if (ModalResult <> mrNone) and (form <> nil) then
    form.ModalResult := ModalResult;
end;

// Dos clics seguidos cuentan como dos.
procedure TDarkButton.DblClick;
begin
  Click;
end;

procedure TDarkButton.KeyDown(var Key: word; Shift: TShiftState);
begin
  if Key = VK_SPACE then
  begin
    Key := 0;
    Click;
  end
  else
    inherited;
end;

procedure TDarkButton.SetPrimary(value: boolean);
begin
  FPrimary := value;
  Invalidate;
end;

procedure TDarkButton.SetActive(value: boolean);
begin
  if FActive = value then
    exit;
  FActive := value;
  Invalidate;
end;

procedure TDarkButton.TextChanged;
begin
  inherited;
  Invalidate;
end;

procedure TDarkButton.EnabledChanged;
begin
  inherited;
  Invalidate;
end;

procedure TDarkButton.MouseEnter;
begin
  inherited;
  FHover := True;
  Invalidate;
end;

procedure TDarkButton.MouseLeave;
begin
  inherited;
  FHover := False;
  FDown  := False;
  Invalidate;
end;

procedure TDarkButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  inherited;
  FDown := Button = mbLeft;
  Invalidate;
end;

procedure TDarkButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  FDown := False;
  Invalidate;
  inherited;
end;

procedure TDarkButton.DoEnter;
begin
  inherited;
  Invalidate;
end;

procedure TDarkButton.DoExit;
begin
  inherited;
  Invalidate;
end;

{ TDarkCheck }

constructor TDarkCheck.Make(where: TWinControl; const text: string; x, y, w: integer; change: TNotifyEvent);
begin
  Create(where);
  DoubleBuffered := True;
  TabStop  := True;
  Cursor   := crHandPoint;
  Parent   := where;
  Caption  := text;
  FOnChange := change;
  FTick := TColorFade.Create(Self);
  FEdge := TColorFade.Create(Self);
  SetBounds(x, y, w, 20);
end;

destructor TDarkCheck.Destroy;
begin
  FreeAndNil(FTick);
  FreeAndNil(FEdge);
  inherited;
end;

procedure TDarkCheck.Paint;
const
  BOX = 14;
var
  y: integer;
  tick, edge: TColor;
begin
  y := (Height - BOX) div 2;
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.FillRect(ClientRect);

  Canvas.Pen.Width   := 1;
  Canvas.Brush.Color := OVERLAY_FIELD;
  edge := OVERLAY_LINE;
  if FHover and Enabled then
    edge := OVERLAY_DIM;
  if Focused then
    edge := OVERLAY_MARK;
  Canvas.Pen.Color := FEdge.Toward(edge);
  Canvas.Rectangle(0, y, BOX, y + BOX);
  tick := OVERLAY_FIELD;      // sin marcar, del color del fondo
  if FChecked and Enabled then
    tick := OVERLAY_MARK
  else if FChecked then
    tick := OFF_TEXT;
  tick := FTick.Toward(tick);
  if tick <> OVERLAY_FIELD then
  begin
    Canvas.Pen.Color := tick;
    Canvas.Pen.Width := 2;
    Canvas.Polyline([Point(3, y + 7), Point(6, y + 10), Point(11, y + 4)]);
    Canvas.Pen.Width := 1;
  end;

  Canvas.Font.Assign(Font);
  Canvas.Font.Color := OVERLAY_TEXT;
  if Enabled = False then
    Canvas.Font.Color := OFF_TEXT;
  Canvas.Brush.Style := bsClear;
  Canvas.TextOut(BOX + 7, (Height - Canvas.TextHeight('X')) div 2, Caption);
  Canvas.Brush.Style := bsSolid;
end;

procedure TDarkCheck.SetChecked(value: boolean);
begin
  if FChecked = value then
    exit;
  FChecked := value;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TDarkCheck.Click;
begin
  inherited;
  if Enabled then
    Checked := not FChecked;
end;

procedure TDarkCheck.DblClick;
begin
  Click;
end;

procedure TDarkCheck.KeyDown(var Key: word; Shift: TShiftState);
begin
  if Key = VK_SPACE then
  begin
    Key := 0;
    Click;
  end
  else
    inherited;
end;

procedure TDarkCheck.TextChanged;
begin
  inherited;
  Invalidate;
end;

procedure TDarkCheck.EnabledChanged;
begin
  inherited;
  Invalidate;
end;

procedure TDarkCheck.MouseEnter;
begin
  inherited;
  FHover := True;
  Invalidate;
end;

procedure TDarkCheck.MouseLeave;
begin
  inherited;
  FHover := False;
  Invalidate;
end;

procedure TDarkCheck.DoEnter;
begin
  inherited;
  Invalidate;
end;

procedure TDarkCheck.DoExit;
begin
  inherited;
  Invalidate;
end;

{ TDarkTabs }

const
  TABS_H  = 28;
  TAB_PAD = 13;      // a cada lado del texto

constructor TDarkTabs.Make(where: TWinControl; y: integer; change: TNotifyEvent);
begin
  Create(where);
  DoubleBuffered := True;
  ControlStyle   := ControlStyle + [csOpaque];
  FHover    := -1;
  FLeft     := TMotion.Create(MoveStep);
  FRight    := TMotion.Create(MoveStep);
  FOnChange := change;
  Cursor    := crHandPoint;
  ShowHint  := True;
  Parent    := where;
  SetBounds(0, y, 200, TABS_H);
  Align     := alTop;
end;

destructor TDarkTabs.Destroy;
var
  i: integer;
begin
  for i := 0 to High(FItems) do
    FItems[i].fore.Free;
  FItems := nil;
  FreeAndNil(FLeft);
  FreeAndNil(FRight);
  inherited;
end;

procedure TDarkTabs.Add(const text, hint_: string);
var
  n: integer;
begin
  n := Length(FItems);
  SetLength(FItems, n + 1);
  FItems[n].text  := text;
  FItems[n].hint  := hint_;
  FItems[n].shown := True;
  FItems[n].fore  := TColorFade.Create(Self);
  Place(False);
end;

var
  ruler: TBitmap = nil;     // para medir textos sin la ventana, que quiza aun no exista

function TDarkTabs.TabRect(tab: integer): TRect;
var
  i, w: integer;
begin
  Result := Rect(0, 0, 0, Height);
  if ruler = nil then
    ruler := TBitmap.Create;
  ruler.Canvas.Font.Assign(Font);
  for i := 0 to tab do
  begin
    w := 0;
    if FItems[i].shown then
      w := ruler.Canvas.TextWidth(FItems[i].text) + 2 * TAB_PAD;
    Result.Left  := Result.Right;
    Result.Right := Result.Left + w;
  end;
end;

function TDarkTabs.TabAt(x: integer): integer;
begin
  for Result := 0 to High(FItems) do
    if FItems[Result].shown and (x >= TabRect(Result).Left) and (x < TabRect(Result).Right) then
      exit;
  Result := -1;
end;

// Lleva el marco a la abierta.
procedure TDarkTabs.Place(animate: boolean);
var
  r: TRect;
begin
  if FIndex > High(FItems) then
    exit;
  r := TabRect(FIndex);
  if animate then
  begin
    FLeft.Go(r.Left);
    FRight.Go(r.Right);
  end
  else
  begin
    FLeft.Jump(r.Left);
    FRight.Jump(r.Right);
  end;
end;

procedure TDarkTabs.MoveStep(Sender: TObject);
begin
  Invalidate;
end;

procedure TDarkTabs.SetIndex(value: integer);
begin
  if value = FIndex then
    exit;
  FIndex := value;
  Place(IsVisible);
  Invalidate;
end;

function TDarkTabs.GetShown(tab: integer): boolean;
begin
  Result := FItems[tab].shown;
end;

procedure TDarkTabs.SetShown(tab: integer; value: boolean);
begin
  if FItems[tab].shown = value then
    exit;
  FItems[tab].shown := value;
  Place(False);
  Invalidate;
end;

procedure TDarkTabs.Paint;
var
  i: integer;
  r: TRect;
  color_: TColor;
begin
  if (FLeft.Moving or FRight.Moving) = False then
    Place(False);      // la letra o las pestanas pueden ser otras
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := OVERLAY_LINE;
  Canvas.FillRect(0, Height - 1, Width, Height);
  // la abierta se une con lo que tiene debajo
  r := Rect(Round(FLeft.Value), 0, Round(FRight.Value), Height);
  Canvas.FillRect(r);
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.FillRect(r.Left + 1, 2, r.Right - 1, Height);
  Canvas.Brush.Color := OVERLAY_MARK;
  Canvas.FillRect(r.Left, 0, r.Right, 2);

  Canvas.Font.Assign(Font);
  Canvas.Brush.Style := bsClear;
  for i := 0 to High(FItems) do
    if FItems[i].shown then
    begin
      color_ := OVERLAY_DIM;
      if (i = FIndex) or (i = FHover) then
        color_ := OVERLAY_TEXT;
      r := TabRect(i);
      Canvas.Font.Color := FItems[i].fore.Toward(color_);
      Canvas.TextOut(r.Left + TAB_PAD, (Height - Canvas.TextHeight('X')) div 2 + 1, FItems[i].text);
    end;
  Canvas.Brush.Style := bsSolid;
end;

procedure TDarkTabs.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  tab: integer;
begin
  inherited;
  tab := TabAt(X);
  if (Button <> mbLeft) or (tab < 0) or (tab = FIndex) then
    exit;
  Index := tab;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TDarkTabs.MouseMove(Shift: TShiftState; X, Y: integer);
begin
  inherited;
  if TabAt(X) = FHover then
    exit;
  FHover := TabAt(X);
  Hint   := '';
  if FHover >= 0 then
    Hint := FItems[FHover].hint;
  Invalidate;
end;

procedure TDarkTabs.MouseLeave;
begin
  inherited;
  FHover := -1;
  Invalidate;
end;

{ TDarkSplitter }

constructor TDarkSplitter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Color := OVERLAY_BACK;
  Width := 8;
  Height := 8;
end;

procedure TDarkSplitter.Paint;
var
  x, y: integer;
begin
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := OVERLAY_LINE;
  x := Width div 2;
  y := Height div 2;
  if Width > Height then
    Canvas.FillRect(x - 16, y - 1, x + 16, y + 1)
  else
    Canvas.FillRect(x - 1, y - 16, x + 1, y + 16);
end;

{ TDarkForm }

constructor TDarkForm.CreateNew(AOwner: TComponent; Num: integer);
begin
  inherited CreateNew(AOwner, Num);
  BorderStyle := bsNone;
  Position    := poMainFormCenter;
  if (Application.MainForm = nil) or (Application.MainForm.Visible = False) then
    Position := poScreenCenter;
  Color       := OVERLAY_BACK;
  Font.Name   := OVERLAY_FONT;
  Font.Height := -OVERLAY_FONT_PX;
  Font.Color  := OVERLAY_TEXT;
  KeyPreview  := True;
  OnKeyDown   := FormKeys;
  EscCloses   := True;
  Fades       := True;
  FFade       := TMotion.Create(FadeStep);
end;

destructor TDarkForm.Destroy;
begin
  FreeAndNil(FFade);
  inherited;
end;

procedure TDarkForm.FadeStep(Sender: TObject);
begin
  AlphaBlendValue := Round(255 * FFade.Value);
end;

procedure TDarkForm.DoShow;
begin
  if (FFirst <> nil) and FFirst.CanFocus then
    ActiveControl := FFirst;
  inherited;
  DarkBars(Self);
end;

function TDarkForm.ShowModal: integer;
begin
  AddTitle;
  if Fades and AnimationsAllowed then
  begin
    AlphaBlendValue := 0;
    AlphaBlend      := True;
    FFade.Jump(0);
    FFade.Go(1, FADE_MS);
  end;
  Result := inherited ShowModal;
end;

// Titulo como el de los paneles. Se anade al mostrarla, cuando ya tiene dentro
// todo lo suyo, que baja para dejarle sitio.
procedure TDarkForm.AddTitle;
const
  TITLE_H = 30;
var
  i: integer;
  words: TLabel;
begin
  if FTitle <> nil then
    exit;
  for i := 0 to ControlCount - 1 do
    Controls[i].Top := Controls[i].Top + TITLE_H;
  ClientHeight := ClientHeight + TITLE_H;

  FTitle := TPanel.Create(Self);
  FTitle.Parent      := Self;
  FTitle.BevelOuter  := bvNone;
  FTitle.ParentColor := True;
  FTitle.SetBounds(1, 1, ClientWidth - 2, TITLE_H - 1);
  FTitle.OnMouseDown := TitleMouseDown;

  words := TLabel.Create(Self);
  words.Parent      := FTitle;
  words.Caption     := Caption;
  words.Font.Style  := [fsBold];
  words.OnMouseDown := TitleMouseDown;
  words.SetBounds(11, 9, 100, 16);

  if EscCloses then
    with TDarkButton.Make(FTitle, #$C3#$97, FTitle.Width - 30, 5, 24, 22, CloseClick) do
    begin
      Flat        := True;
      TabStop     := False;
      Font.Height := -17;
    end;
end;

procedure TDarkForm.Paint;
begin
  inherited;
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color   := OVERLAY_LINE;
  Canvas.Rectangle(0, 0, ClientWidth, ClientHeight);
  Canvas.Brush.Style := bsSolid;
end;

procedure TDarkForm.CloseClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

// Se arrastra por el titulo.
procedure TDarkForm.TitleMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
const
  MOVE_WINDOW = SC_MOVE or HTCAPTION;
begin
  if Button <> mbLeft then
    exit;
  ReleaseCapture;
  SendMessage(Handle, WM_SYSCOMMAND, MOVE_WINDOW, 0);
end;

procedure TDarkForm.FormKeys(Sender: TObject; var Key: word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and EscCloses then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if Key = VK_RETURN then
  begin
    Key := 0;
    if ActiveControl is TDarkButton then
      TDarkButton(ActiveControl).Click
    else if DefaultButton <> nil then
      DefaultButton.Click;
  end;
end;

function TDarkForm.AddText(const text: string; x, y: integer; color: TColor): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent     := Self;
  Result.Caption    := text;
  Result.Font.Color := color;
  Result.SetBounds(x, y, 100, 16);
end;

function TDarkForm.AddField(x, y, w: integer): TEdit;
var
  frame: TPanel;
begin
  frame := TPanel.Create(Self);
  frame.Parent     := Self;
  frame.BevelOuter := bvNone;
  frame.Color      := OVERLAY_FIELD;
  frame.SetBounds(x, y, w, 28);
  Result := TEdit.Create(Self);
  Result.Parent      := frame;
  Result.AutoSize    := False;
  Result.BorderStyle := bsNone;
  Result.Color       := OVERLAY_FIELD;
  Result.Font.Color  := OVERLAY_TEXT;
  Result.SetBounds(8, 6, w - 16, 18);
end;

{ ---- Mensajes ---- }

const
  BUTTON_W = 92;
  MARGIN   = 20;

function MessageDlg(const text: string; kind: TMsgDlgType; buttons: TMsgDlgButtons; help: longint; default_: TMsgDlgBtn): integer;
const
  ORDER: array[0..6] of TMsgDlgBtn = (mbYes, mbNo, mbOK, mbRetry, mbIgnore, mbAbort, mbCancel);
  NAMES: array[0..6] of string = {tr} ('Yes', 'No', 'OK', 'Retry', 'Ignore', 'Abort', 'Cancel');
  RESULTS: array[0..6] of integer = (mrYes, mrNo, mrOk, mrRetry, mrIgnore, mrAbort, mrCancel);
var
  wnd: TDarkForm;
  words: TLabel;
  button: TDarkButton;
  i, count, x, w: integer;
begin
  wnd := TDarkForm.CreateNew(nil);
  try
    wnd.Caption := APP_NAME;
    count := 0;
    for i := 0 to High(ORDER) do
      if ORDER[i] in buttons then
        Inc(count);

    words := wnd.AddText(text, MARGIN, MARGIN);
    words.Constraints.MaxWidth := 420;
    words.WordWrap := True;
    wnd.Canvas.Font.Assign(wnd.Font);
    words.AutoSize := True;
    words.AdjustSize;

    w := Max(320, Max(words.Width, count * (BUTTON_W + 8) - 8) + 2 * MARGIN);
    wnd.ClientWidth  := w;
    wnd.ClientHeight := MARGIN + words.Height + 22 + 30 + MARGIN;

    // con uno solo, Esc hace lo mismo que el; sin Cancel ni No, no se puede escapar
    wnd.EscCloses := (count = 1) or (mbCancel in buttons) or (mbNo in buttons);
    x := w - MARGIN - count * (BUTTON_W + 8) + 8;
    for i := 0 to High(ORDER) do
      if ORDER[i] in buttons then
      begin
        button := TDarkButton.Make(wnd, Tr(NAMES[i]), x, wnd.ClientHeight - MARGIN - 30, BUTTON_W, 30, nil);
        button.ModalResult := RESULTS[i];
        if (wnd.DefaultButton = nil) or (ORDER[i] = default_) then
        begin
          wnd.DefaultButton := button;
          wnd.First := button;
        end;
        Inc(x, BUTTON_W + 8);
      end;
    if wnd.DefaultButton <> nil then
      wnd.DefaultButton.Primary := True;
    Result := wnd.ShowModal;
    if (Result = mrCancel) and not (mbCancel in buttons) then
      if mbNo in buttons then
        Result := mrNo
      else
        Result := mrOk;
  finally
    wnd.Free;
  end;
end;

function MessageDlg(const text: string; kind: TMsgDlgType; buttons: TMsgDlgButtons; help: longint): integer;
begin
  Result := MessageDlg(text, kind, buttons, help, mbHelp); // mbHelp: el primero
end;

procedure ShowMessage(const text: string);
begin
  MessageDlg(text, mtInformation, [mbOK], 0);
end;

function InputQuery(const title, prompt: string; var value: string): boolean;
const
  W = 340;
var
  wnd: TDarkForm;
  field: TEdit;
begin
  wnd := TDarkForm.CreateNew(nil);
  try
    wnd.Caption      := title;
    wnd.ClientWidth  := W;
    wnd.ClientHeight := 134;
    wnd.AddText(prompt, MARGIN, 16, OVERLAY_DIM);
    field := wnd.AddField(MARGIN, 38, W - 2 * MARGIN);
    field.Text := value;
    field.SelectAll;
    wnd.First := field;
    wnd.DefaultButton := TDarkButton.Make(wnd, Tr('OK'), W - MARGIN - 2 * BUTTON_W - 8, 84, BUTTON_W, 30, nil);
    wnd.DefaultButton.Primary     := True;
    wnd.DefaultButton.ModalResult := mrOk;
    TDarkButton.Make(wnd, Tr('Cancel'), W - MARGIN - BUTTON_W, 84, BUTTON_W, 30, nil).ModalResult := mrCancel;
    Result := wnd.ShowModal = mrOk;
    if Result then
      value := field.Text;
  finally
    wnd.Free;
  end;
end;

initialization
  DarkSystemMenus;
end.
