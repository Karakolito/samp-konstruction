{ Aspecto comun del editor: controles y ventanas oscuras, con los colores de
  u_overlay. Los controles de Windows no admiten fondo oscuro, asi que estos se
  dibujan enteros.

    TDarkButton    boton; Flat para barras y menus, Primary para el principal.
    TDarkCheck     casilla con su texto.
    TDarkSplitter  separador entre dos zonas de un panel.
    TDarkForm      ventana modal, con el aspecto de los paneles. Enter pulsa DefaultButton; Esc la cierra si
                   EscCloses.

  ShowMessage, MessageDlg e InputQuery sustituyen a los de Dialogs: basta con
  poner u_theme detras de Dialogs en el uses. }
unit u_theme;

{$mode delphi}

interface

uses
  Windows, Classes, SysUtils, Math, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, LCLType, u_overlay;

type
  TDarkButton = class(TCustomControl)
  private
    FHover, FDown, FPrimary, FFlat, FActive: boolean;
    FDetail: string;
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
    procedure Click; override;
    property Checked: boolean read FChecked write SetChecked;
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
    constructor CreateNew(AOwner: TComponent; Num: integer = 0); override;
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
  SetBounds(x, y, w, 20);
end;

procedure TDarkCheck.Paint;
const
  BOX = 14;
var
  y: integer;
begin
  y := (Height - BOX) div 2;
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.FillRect(ClientRect);

  Canvas.Pen.Width   := 1;
  Canvas.Pen.Color   := OVERLAY_LINE;
  Canvas.Brush.Color := OVERLAY_FIELD;
  if FHover and Enabled then
    Canvas.Pen.Color := OVERLAY_DIM;
  if Focused then
    Canvas.Pen.Color := OVERLAY_MARK;
  Canvas.Rectangle(0, y, BOX, y + BOX);
  if FChecked then
  begin
    Canvas.Pen.Color := OVERLAY_MARK;
    if Enabled = False then
      Canvas.Pen.Color := OFF_TEXT;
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
  NAMES: array[0..6] of string = ('Yes', 'No', 'OK', 'Retry', 'Ignore', 'Abort', 'Cancel');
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
        button := TDarkButton.Make(wnd, NAMES[i], x, wnd.ClientHeight - MARGIN - 30, BUTTON_W, 30, nil);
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
    wnd.DefaultButton := TDarkButton.Make(wnd, 'OK', W - MARGIN - 2 * BUTTON_W - 8, 84, BUTTON_W, 30, nil);
    wnd.DefaultButton.Primary     := True;
    wnd.DefaultButton.ModalResult := mrOk;
    TDarkButton.Make(wnd, 'Cancel', W - MARGIN - BUTTON_W, 84, BUTTON_W, 30, nil).ModalResult := mrCancel;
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
