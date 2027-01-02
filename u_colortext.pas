{ Cuadro "Color and text": el color y el texto del index elegido en "Material
  index". Sale debajo de el, junto al Texture Finder, si lo seleccionado es un
  objeto creado.

  Escribir convierte el material en un texto (SetObjectMaterialText); si se borra
  todo, vuelve la textura. Sin texto, el color tine la textura.

  Los cambios se ven al momento. Arrastrar un color o escribir seguido es un solo
  paso de deshacer; ver Twnd_materials.Edit.

  Encima va Twnd_formatbar, con los botones que copian y pegan todo lo del objeto. }
unit u_colortext;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Types, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  u_Objects, u_overlay, u_theme;

const
  COLORTEXT_WIDTH  = 336;
  COLORTEXT_HEIGHT = 318;
  FORMATBAR_HEIGHT = 38;

type
  TPickerPart = (ppNone, ppShade, ppHue, ppOpacity);

  Twnd_colortext = class(TOverlayPanel)
  private
    FBody: TPanel;
    FTargets, FPicker: TPaintBox;
    FNoColor, FOpacity, FFontButton, FSizeButton: TLabel;
    FAligns: array[0..2] of TLabel;
    FHex, FFont, FFontSize: TEdit;
    FText: TMemo;
    FBold: TDarkCheck;
    FList: TListBox;            // para elegir la letra o el tamano de la imagen
    FListSizes: boolean;        // muestra los tamanos
    FShade: TBitmap;            // el cuadro del tono actual
    FShadeHue: double;
    FHue, FSat, FVal: double;   // 0..1; se guardan aparte: el negro no tiene tono
    FAlpha: integer;
    FDrag: TPickerPart;
    FBack: boolean;             // se esta eligiendo el fondo del texto
    FIsText: boolean;
    FTint: longword;            // color de la textura, ARGB
    FStyle: TObjectMaterial;    // aspecto del texto; sin texto, el ultimo usado
    FShown: string;
    FLoading: boolean;
    function Target: longword;
    procedure SetTarget(value: longword);
    procedure SplitColor(value: longword);
    procedure ShowColor;
    procedure LoadStyle;
    procedure TargetsPaint(Sender: TObject);
    procedure TargetsDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure PickerPaint(Sender: TObject);
    procedure PickerDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure PickerMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure PickerUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure HexChange(Sender: TObject);
    procedure NoColorClick(Sender: TObject);
    procedure TextChange(Sender: TObject);
    procedure FontChange(Sender: TObject);
    procedure FontSizeChange(Sender: TObject);
    procedure StepClick(Sender: TObject);
    procedure BoldChange(Sender: TObject);
    procedure AlignClick(Sender: TObject);
    procedure ListClick_(Sender: TObject);
    procedure ListPick(Sender: TObject);
    procedure ShowList(on_: boolean);
    procedure FieldExit(Sender: TObject);
    // Cambios que Twnd_materials.Edit hace en cada objeto.
    procedure PutColor(var material: TObjectMaterial; var remove: boolean);
    procedure PutText(var material: TObjectMaterial; var remove: boolean);
    procedure PutStyle(var material: TObjectMaterial; var remove: boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure HidePanel; override;
    // En cada imagen, despues de Twnd_materials.
    procedure Sync;
  end;

  Twnd_formatbar = class(TOverlayPanel)
  private
    procedure CopyClick(Sender: TObject);
    procedure PasteClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Sync;   // en cada imagen
  end;

var
  wnd_colortext: Twnd_colortext;
  wnd_formatbar: Twnd_formatbar;

implementation

uses
  LazUTF8, u_edit, u_materials, u_texfinder;

const
  SHADE_W = 206;
  SHADE_H = 100;
  BAR_W   = 16;
  HUE_X   = SHADE_W + 8;
  ALPHA_X = HUE_X + BAR_W + 8;
  SIDE_X  = ALPHA_X + BAR_W + 10;
  FULL_W  = COLORTEXT_WIDTH - 16;

  ALIGN_NAMES: array[0..2] of string = {tr} ('Left', 'Center', 'Right');
  // en el orden de OBJECT_MATERIAL_SIZE_*, que van de 10 en 10
  SIZE_NAMES: array[1..14] of string = ('32 x 32', '64 x 32', '64 x 64', '128 x 32', '128 x 64', '128 x 128', '256 x 32',
    '256 x 64', '256 x 128', '256 x 256', '512 x 64', '512 x 128', '512 x 256', '512 x 512');
  // las que trae Windows: el texto se dibuja con las letras del PC de cada jugador
  FONT_NAMES: array[0..18] of string = ('Arial', 'Arial Black', 'Calibri', 'Cambria', 'Comic Sans MS', 'Consolas', 'Courier New',
    'Georgia', 'Impact', 'Lucida Console', 'Palatino Linotype', 'Segoe Script', 'Segoe UI', 'Tahoma', 'Times New Roman',
    'Trebuchet MS', 'Verdana', 'Webdings', 'Wingdings');

{ ---- Colores ---- }

function HsvToColor(h, s, v: double): longword;
var
  i: integer;
  f, p, q, t, r, g, b: double;
begin
  h := Frac(h) * 6;
  i := Trunc(h);
  f := h - i;
  p := v * (1 - s);
  q := v * (1 - s * f);
  t := v * (1 - s * (1 - f));
  case i of
    0: begin r := v; g := t; b := p; end;
    1: begin r := q; g := v; b := p; end;
    2: begin r := p; g := v; b := t; end;
    3: begin r := p; g := q; b := v; end;
    4: begin r := t; g := p; b := v; end;
    else begin r := v; g := p; b := q; end;
  end;
  Result := longword(Round(r * 255)) shl 16 or longword(Round(g * 255)) shl 8 or longword(Round(b * 255));
end;

function ToColor(argb: longword): TColor;
begin
  Result := RGBToColor(byte(argb shr 16), byte(argb shr 8), byte(argb));
end;

function ToCode(argb: longword): string;
begin
  Result := '0';
  if argb <> 0 then
    Result := '0x' + IntToHex(argb, 8);
end;

{ ---- Twnd_colortext ---- }

constructor Twnd_colortext.Create(AOwner: TComponent);
var
  i: integer;

  function AddText(const caption_: string; x, y: integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent     := FBody;
    Result.Caption    := caption_;
    Result.Font.Color := OVERLAY_DIM;
    Result.SetBounds(x, y, 100, 16);
  end;

  function Field(x, y, w: integer; change: TNotifyEvent): TEdit;
  begin
    Result := TEdit.Create(Self);
    Result.Parent := FBody;
    StyleField(Result);
    Result.SetBounds(x, y, w, 19);
    Result.OnChange := change;
    Result.OnExit   := FieldExit;
  end;

  function Button(const caption_: string; x, y, w: integer; click: TNotifyEvent): TLabel;
  begin
    Result := MakeButton(FBody, caption_, click);
    Result.SetBounds(x, y, w, 20);
  end;

  function Box(x, y, w, h: integer; paint: TNotifyEvent; down: TMouseEvent): TPaintBox;
  begin
    Result := TPaintBox.Create(Self);
    Result.Parent := FBody;
    Result.SetBounds(x, y, w, h);
    Result.Cursor      := crHandPoint;
    Result.OnPaint     := paint;
    Result.OnMouseDown := down;
  end;

begin
  inherited Create(AOwner);
  Title := Tr('Color and text');
  Attach;

  FStyle           := Default(TObjectMaterial);
  FStyle.font      := '"Arial"';
  FStyle.size      := 90;
  FStyle.fontsize  := 40;
  FStyle.bold      := 1;
  FStyle.align     := 1;
  FStyle.color     := '0xFFFFFFFF';
  FStyle.backcolor := '0';
  FShadeHue := -1;

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;
  FBody.DoubleBuffered := True;

  FTargets := Box(0, 4, 236, 22, TargetsPaint, TargetsDown);
  FNoColor := Button('', FULL_W - 80, 5, 80, NoColorClick);

  FPicker := Box(0, 34, ALPHA_X + BAR_W, SHADE_H, PickerPaint, PickerDown);
  FPicker.OnMouseMove := PickerMove;
  FPicker.OnMouseUp   := PickerUp;
  AddText('Hex', SIDE_X, 34);
  FHex := Field(SIDE_X, 51, FULL_W - SIDE_X, HexChange);
  FHex.MaxLength := 10;
  AddText(Tr('Opacity'), SIDE_X, 82);
  FOpacity := TLabel.Create(Self);
  FOpacity.Parent := FBody;
  FOpacity.SetBounds(SIDE_X, 98, 50, 16);

  AddText(Tr('Text. Leave it empty to see the texture.'), 0, 142);
  FText := TMemo.Create(Self);
  FText.Parent := FBody;
  StyleField(FText);
  FText.ScrollBars := ssAutoVertical;
  FText.WordWrap   := False;
  FText.SetBounds(0, 160, FULL_W, 60);
  FText.OnChange := TextChange;
  FText.OnExit   := FieldExit;

  FFont := Field(0, 230, 110, FontChange);
  FFontButton := Button(#$E2#$96#$BE, 112, 229, 20, ListClick_);
  with AddText(Tr('Size'), 0, 0) do
  begin
    AutoSize  := False;
    Alignment := taRightJustify;    // pegado a su campo
    SetBounds(134, 231, 52, 16);
  end;
  FFontSize := Field(190, 230, 34, FontSizeChange);
  FFontSize.MaxLength   := 3;
  FFontSize.NumbersOnly := True;
  Button('-', 227, 229, 16, StepClick).Tag := -2;
  Button('+', 245, 229, 16, StepClick).Tag := 2;
  FBold := TDarkCheck.Make(FBody, Tr('Bold'), 268, 229, 52, BoldChange);

  for i := 0 to 2 do
  begin
    FAligns[i]     := Button(Tr(ALIGN_NAMES[i]), i * 53, 257, 51, AlignClick);
    FAligns[i].Tag := i;
  end;
  AddText(Tr('Image'), 172, 259);
  FSizeButton := Button('', FULL_W - 98, 257, 98, ListClick_);

  FList := TListBox.Create(Self);
  FList.Parent      := FBody;
  FList.Visible     := False;
  FList.BorderStyle := bsNone;
  FList.Color       := OVERLAY_FIELD;
  FList.Font.Color  := OVERLAY_TEXT;
  FList.OnClick     := ListPick;

  LoadStyle;
end;

destructor Twnd_colortext.Destroy;
begin
  FShade.Free;
  inherited Destroy;
end;

procedure Twnd_colortext.HidePanel;
begin
  FShown := '';
  ShowList(False);
  FDrag  := ppNone;
  inherited;
end;

procedure Twnd_colortext.Sync;
var
  inst: TINST;
  now_, plain: string;
  i: integer;
  view: TWinControl;
begin
  inst := wnd_materials.Subject;
  if (wnd_materials.Visible = False) or (wnd_materials.Count = 0) or (inst = nil) or (inst.added = False) then
  begin
    if Visible then
      HidePanel;
    exit;
  end;

  now_ := Format('%p %d ', [pointer(inst), wnd_materials.Index]);
  if Pos(now_, FShown) <> 1 then
  begin
    wnd_materials.EndLive;   // otro objeto u otro index: otro paso de deshacer
    ShowList(False);
    FDrag := ppNone;
  end;
  now_ := now_ + MaterialsToText(inst.newmaterials);
  if Visible and (now_ = FShown) then
    exit;
  FShown := now_;

  FIsText := False;
  FTint   := 0;
  plain   := '';
  for i := 0 to High(inst.newmaterials) do
    if inst.newmaterials[i].index = wnd_materials.Index then
    begin
      FIsText := inst.newmaterials[i].text <> '';
      if FIsText then
      begin
        FStyle := inst.newmaterials[i];
        plain  := WinCPToUTF8(Unquoted(FStyle.text));
      end
      else
        FTint := ColorValue(inst.newmaterials[i].color);
    end;
  if FIsText = False then
    FBack := False;

  FLoading := True;
  try
    // lo que se esta escribiendo ya es igual: no se toca, para no mover el cursor
    if StringReplace(FText.Text, #13, '', [rfReplaceAll]) <> plain then
      FText.Text := StringReplace(plain, #10, LineEnding, [rfReplaceAll]);
  finally
    FLoading := False;
  end;
  LoadStyle;

  if Visible = False then
  begin
    view   := GtaEditor.GlPanel;
    TopGap := Max(OVERLAY_GAP, view.Height - COLORTEXT_HEIGHT - OVERLAY_GAP);
    ShowOver(view, wnd_texfinder.Width + 6, COLORTEXT_WIDTH, COLORTEXT_HEIGHT);
    Anchors := [akRight, akBottom];
  end;
end;

// Pone en los controles el aspecto del texto y el color elegido.
procedure Twnd_colortext.LoadStyle;
var
  i: integer;
  name: string;
begin
  FLoading := True;
  try
    name := WinCPToUTF8(Unquoted(FStyle.font));
    if FFont.Text <> name then
      FFont.Text := name;
    if StrToIntDef(FFontSize.Text, 0) <> FStyle.fontsize then
      FFontSize.Text := IntToStr(FStyle.fontsize);
    FBold.Checked := FStyle.bold <> 0;
    for i := 0 to 2 do
      MarkButton(FAligns[i], i = FStyle.align);
    FSizeButton.Caption := SIZE_NAMES[EnsureRange(FStyle.size div 10, 1, 14)];
  finally
    FLoading := False;
  end;
  SplitColor(Target);
  ShowColor;
end;

{ ---- Color ---- }

function Twnd_colortext.Target: longword;
begin
  if FIsText = False then
    Result := FTint
  else if FBack then
    Result := ColorValue(FStyle.backcolor)
  else
    Result := ColorValue(FStyle.color);
end;

procedure Twnd_colortext.SetTarget(value: longword);
begin
  if FIsText = False then
    FTint := value
  else if FBack then
    FStyle.backcolor := ToCode(value)
  else
    FStyle.color := ToCode(value);
end;

// Un color a tono, viveza y brillo. Sin color, blanco opaco.
procedure Twnd_colortext.SplitColor(value: longword);
var
  r, g, b, hi, lo: double;
begin
  if value = 0 then
    value := $FFFFFFFF;
  // el que ya se muestra no se recalcula: con grises se perderia el tono
  if value = HsvToColor(FHue, FSat, FVal) or longword(FAlpha) shl 24 then
    exit;
  FAlpha := value shr 24;
  r  := byte(value shr 16) / 255;
  g  := byte(value shr 8) / 255;
  b  := byte(value) / 255;
  hi := Max(r, Max(g, b));
  lo := Min(r, Min(g, b));
  FVal := hi;
  FSat := 0;
  if hi > 0 then
    FSat := (hi - lo) / hi;
  if hi > lo then
  begin
    if hi = r then
      FHue := (g - b) / (hi - lo) / 6
    else if hi = g then
      FHue := (2 + (b - r) / (hi - lo)) / 6
    else
      FHue := (4 + (r - g) / (hi - lo)) / 6;
    if FHue < 0 then
      FHue := FHue + 1;
  end;
end;

function ReadHex(text: string; opacity: integer; out value: longword): boolean;
var
  number: int64;
begin
  text := Trim(text);
  if Copy(text, 1, 1) = '#' then
    Delete(text, 1, 1)
  else if LowerCase(Copy(text, 1, 2)) = '0x' then
    Delete(text, 1, 2);
  Result := (Length(text) in [6, 8]) and TryStrToInt64('$' + text, number);
  if Result = False then
    exit;
  value := longword(number);
  if Length(text) = 6 then
    value := value or longword(opacity) shl 24;
end;

procedure Twnd_colortext.ShowColor;
var
  shown, now_: longword;
begin
  now_ := HsvToColor(FHue, FSat, FVal) or longword(FAlpha) shl 24;
  FLoading := True;
  try
    if (ReadHex(FHex.Text, FAlpha, shown) = False) or (shown <> now_) then
      FHex.Text := IntToHex(now_ and $FFFFFF, 6);
  finally
    FLoading := False;
  end;
  FOpacity.Caption := Format('%d%%', [Round(FAlpha / 2.55)]);
  if FIsText = False then
    FNoColor.Caption := Tr('No color')
  else if FBack then
    FNoColor.Caption := Tr('Transparent')
  else
    FNoColor.Caption := Tr('White');
  FTargets.Invalidate;
  FPicker.Invalidate;
end;

procedure Twnd_colortext.TargetsPaint(Sender: TObject);

  procedure Entry(x, w: integer; const text: string; value: longword; active: boolean);
  begin
    with FTargets.Canvas do
    begin
      Brush.Style := bsSolid;
      Brush.Color := OVERLAY_FIELD;
      Font.Color  := OVERLAY_TEXT;
      if active then
      begin
        Brush.Color := OVERLAY_LINE;
        Font.Color  := OVERLAY_MARK;
      end;
      FillRect(x, 0, x + w, 22);
      TextOut(x + 26, 3, text);
      Pen.Color   := OVERLAY_DIM;
      Brush.Color := ToColor(value);
      if value = 0 then
        Brush.Color := OVERLAY_BACK;
      Rectangle(x + 5, 4, x + 20, 19);
      if value = 0 then
        Line(x + 6, 17, x + 19, 4);   // ninguno
    end;
  end;

begin
  FTargets.Canvas.Font.Assign(Font);
  if FIsText then
  begin
    Entry(0, 90, Tr('Letters'), ColorValue(FStyle.color), not FBack);
    Entry(94, 110, Tr('Background'), ColorValue(FStyle.backcolor), FBack);
  end
  else
    Entry(0, 116, Tr('Texture color'), FTint, True);
end;

procedure Twnd_colortext.TargetsDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if (FIsText = False) or (X > 204) then
    exit;
  FBack := X >= 92;
  SplitColor(Target);
  ShowColor;
end;

procedure Twnd_colortext.PickerPaint(Sender: TObject);
var
  x, y, k: integer;
  row: PLongWord;
  mark: longword;

  procedure Level(left, at: integer);
  begin
    with FPicker.Canvas do
    begin
      Brush.Style := bsClear;
      Pen.Color   := clBlack;
      Rectangle(left - 1, at - 3, left + BAR_W + 1, at + 4);
      Pen.Color := clWhite;
      Rectangle(left, at - 2, left + BAR_W, at + 3);
      Brush.Style := bsSolid;
    end;
  end;

begin
  if (FShade = nil) or (FShadeHue <> FHue) then
  begin
    if FShade = nil then
    begin
      FShade := TBitmap.Create;
      FShade.PixelFormat := pf32bit;
      FShade.SetSize(SHADE_W, SHADE_H);
    end;
    FShade.BeginUpdate;
    for y := 0 to SHADE_H - 1 do
    begin
      row := FShade.ScanLine[y];
      for x := 0 to SHADE_W - 1 do
      begin
        row^ := HsvToColor(FHue, x / (SHADE_W - 1), 1 - y / (SHADE_H - 1)) or $FF000000;
        Inc(row);
      end;
    end;
    FShade.EndUpdate;
    FShadeHue := FHue;
  end;

  with FPicker.Canvas do
  begin
    Draw(0, 0, FShade);
    mark := HsvToColor(FHue, FSat, FVal);
    for y := 0 to SHADE_H - 1 do
    begin
      Pen.Color := ToColor(HsvToColor(y / SHADE_H, 1, 1));
      Line(HUE_X, y, HUE_X + BAR_W, y);
      // la opacidad, sobre cuadros claros y oscuros
      for k := 0 to 1 do
      begin
        x := 90 + 90 * ((y div 8 + k) and 1);
        Pen.Color := RGBToColor(x + (integer(byte(mark shr 16)) - x) * (SHADE_H - 1 - y) div (SHADE_H - 1),
          x + (integer(byte(mark shr 8)) - x) * (SHADE_H - 1 - y) div (SHADE_H - 1),
          x + (integer(byte(mark)) - x) * (SHADE_H - 1 - y) div (SHADE_H - 1));
        Line(ALPHA_X + k * BAR_W div 2, y, ALPHA_X + (k + 1) * BAR_W div 2, y);
      end;
    end;
    Level(HUE_X, EnsureRange(Round(FHue * SHADE_H), 3, SHADE_H - 4));
    Level(ALPHA_X, EnsureRange(Round((255 - FAlpha) / 255 * SHADE_H), 3, SHADE_H - 4));

    x := Round(FSat * (SHADE_W - 1));
    y := Round((1 - FVal) * (SHADE_H - 1));
    Brush.Style := bsClear;
    Pen.Color   := clBlack;
    Ellipse(x - 6, y - 6, x + 7, y + 7);
    Pen.Color := clWhite;
    Ellipse(x - 5, y - 5, x + 6, y + 6);
    Brush.Style := bsSolid;
  end;
end;

procedure Twnd_colortext.PickerDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if Button <> mbLeft then
    exit;
  GtaEditor.ActiveControl := GtaEditor.GlPanel;   // deja de escribir: Ctrl+Z es del mapa
  if X < SHADE_W + 4 then
    FDrag := ppShade
  else if X < ALPHA_X - 4 then
    FDrag := ppHue
  else
    FDrag := ppOpacity;
  PickerMove(Sender, Shift, X, Y);
end;

procedure Twnd_colortext.PickerMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
var
  v: double;
begin
  if FDrag = ppNone then
    exit;
  v := EnsureRange(Y / (SHADE_H - 1), 0, 1);
  case FDrag of
    ppShade:
    begin
      FSat := EnsureRange(X / (SHADE_W - 1), 0, 1);
      FVal := 1 - v;
    end;
    ppHue:     FHue   := Min(v, 0.999);
    ppOpacity: FAlpha := Round((1 - v) * 255);
  end;
  SetTarget(HsvToColor(FHue, FSat, FVal) or longword(FAlpha) shl 24);
  ShowColor;
  wnd_materials.Edit(PutColor, 'color');
end;

procedure Twnd_colortext.PickerUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  if FDrag = ppNone then
    exit;
  FDrag := ppNone;
  wnd_materials.EndLive;
end;

procedure Twnd_colortext.HexChange(Sender: TObject);
var
  value: longword;
begin
  if FLoading or (ReadHex(FHex.Text, FAlpha, value) = False) then
    exit;
  SetTarget(value);
  SplitColor(value);
  ShowColor;
  wnd_materials.Edit(PutColor, 'hex');
end;

procedure Twnd_colortext.NoColorClick(Sender: TObject);
begin
  if FIsText and not FBack then
    SetTarget($FFFFFFFF)
  else
    SetTarget(0);
  SplitColor(Target);
  ShowColor;
  wnd_materials.Edit(PutColor, '');
end;

procedure Twnd_colortext.PutColor(var material: TObjectMaterial; var remove: boolean);
begin
  if (material.text <> '') <> FIsText then
    exit;   // en una seleccion mezclada, solo los que son como el activo
  if FIsText and FBack then
    material.backcolor := FStyle.backcolor
  else if FIsText then
    material.color := FStyle.color
  else
  begin
    material.color := ToCode(FTint);
    remove := (FTint = 0) and (material.model < 0);   // no queda nada cambiado
  end;
end;

{ ---- Texto ---- }

procedure Twnd_colortext.TextChange(Sender: TObject);
begin
  if FLoading then
    exit;
  FStyle.text := Quoted(UTF8ToWinCP(FText.Text));
  wnd_materials.Edit(PutText, 'text');
end;

// Al borrar el texto vuelve la textura que tuviera el material.
procedure Twnd_colortext.PutText(var material: TObjectMaterial; var remove: boolean);
begin
  if FText.Text <> '' then
  begin
    if material.text = '' then
      PutStyle(material, remove);
    material.text := FStyle.text;
  end
  else if material.text = '' then
    remove := material.model < 0
  else
  begin
    material.text  := '';
    material.color := '0';
    remove := material.model < 0;
  end;
end;

procedure Twnd_colortext.PutStyle(var material: TObjectMaterial; var remove: boolean);
begin
  if material.text = '' then
  begin
    material.color     := FStyle.color;
    material.backcolor := FStyle.backcolor;
  end;
  material.font     := FStyle.font;
  material.size     := FStyle.size;
  material.fontsize := FStyle.fontsize;
  material.bold     := FStyle.bold;
  material.align    := FStyle.align;
end;

procedure Twnd_colortext.FontChange(Sender: TObject);
begin
  if FLoading or (Trim(FFont.Text) = '') then
    exit;
  FStyle.font := Quoted(UTF8ToWinCP(Trim(FFont.Text)));
  if FIsText then
    wnd_materials.Edit(PutStyle, 'font');
end;

procedure Twnd_colortext.FontSizeChange(Sender: TObject);
begin
  if FLoading or (StrToIntDef(FFontSize.Text, 0) <= 0) then
    exit;
  FStyle.fontsize := Min(255, StrToInt(FFontSize.Text));
  if FIsText then
    wnd_materials.Edit(PutStyle, 'fontsize');
end;

procedure Twnd_colortext.StepClick(Sender: TObject);
begin
  FFontSize.Text := IntToStr(EnsureRange(FStyle.fontsize + TLabel(Sender).Tag, 1, 255));
end;

procedure Twnd_colortext.BoldChange(Sender: TObject);
begin
  if FLoading then
    exit;
  FStyle.bold := Ord(FBold.Checked);
  if FIsText then
    wnd_materials.Edit(PutStyle, '');
end;

procedure Twnd_colortext.AlignClick(Sender: TObject);
begin
  FStyle.align := TLabel(Sender).Tag;
  LoadStyle;
  if FIsText then
    wnd_materials.Edit(PutStyle, '');
end;

// Abre o cierra la lista de letras o la de tamanos, encima de lo demas.
procedure Twnd_colortext.ListClick_(Sender: TObject);
var
  i: integer;
  sizes: boolean;
begin
  sizes := Sender = FSizeButton;
  if FList.Visible and (sizes = FListSizes) then
  begin
    ShowList(False);
    exit;
  end;
  ShowList(False);
  FListSizes := sizes;
  FList.Items.Clear;
  if sizes then
  begin
    for i := 1 to High(SIZE_NAMES) do
      FList.Items.Add(SIZE_NAMES[i]);
    FList.ItemIndex := EnsureRange(FStyle.size div 10, 1, 14) - 1;
    FList.SetBounds(FULL_W - 98, 34, 98, 220);
  end
  else
  begin
    for i := 0 to High(FONT_NAMES) do
      FList.Items.Add(FONT_NAMES[i]);
    FList.ItemIndex := FList.Items.IndexOf(FFont.Text);
    FList.SetBounds(0, 34, 158, 192);
  end;
  ShowList(True);
end;

// Lo que queda debajo se oculta: con controles de Windows el orden no es de fiar.
procedure Twnd_colortext.ShowList(on_: boolean);
var
  i: integer;
  covered: TRect;
begin
  if on_ = FList.Visible then
    exit;
  for i := 0 to FBody.ControlCount - 1 do
    if FBody.Controls[i] <> FList then
      FBody.Controls[i].Visible := (on_ = False) or not (FBody.Controls[i] is TWinControl) or
        not IntersectRect(covered, FBody.Controls[i].BoundsRect, FList.BoundsRect);
  FList.Visible := on_;
end;

procedure Twnd_colortext.ListPick(Sender: TObject);
begin
  if FList.ItemIndex < 0 then
    exit;
  if FListSizes then
    FStyle.size := (FList.ItemIndex + 1) * 10
  else
    FStyle.font := '"' + FList.Items[FList.ItemIndex] + '"';
  ShowList(False);
  LoadStyle;
  if FIsText then
    wnd_materials.Edit(PutStyle, '');
end;

procedure Twnd_colortext.FieldExit(Sender: TObject);
begin
  wnd_materials.EndLive;
end;

{ ---- Twnd_formatbar ---- }

constructor Twnd_formatbar.Create(AOwner: TComponent);
var
  copy_, paste: TLabel;
begin
  inherited Create(AOwner);
  Title := Tr('Textures and colors');
  Attach;
  copy_ := AddButton(Tr('Copy'), CopyClick);
  paste := AddButton(Tr('Paste'), PasteClick);
  paste.AnchorSideLeft.Control := copy_;
  paste.BorderSpacing.Left := 4;
end;

// Tambien con objetos del mapa del juego: de ellos se puede copiar.
procedure Twnd_formatbar.Sync;
var
  view: TWinControl;
begin
  if (wnd_materials.Visible = False) or (wnd_materials.Count = 0) then
  begin
    if Visible then
      HidePanel;
    exit;
  end;
  if Visible then
    exit;
  view   := GtaEditor.GlPanel;
  TopGap := Max(OVERLAY_GAP, view.Height - COLORTEXT_HEIGHT - FORMATBAR_HEIGHT - 6 - OVERLAY_GAP);
  ShowOver(view, wnd_texfinder.Width + 6, COLORTEXT_WIDTH, FORMATBAR_HEIGHT);
  Anchors := [akRight, akBottom];
end;

procedure Twnd_formatbar.CopyClick(Sender: TObject);
begin
  wnd_materials.CopyFormat;
end;

procedure Twnd_formatbar.PasteClick(Sender: TObject);
begin
  wnd_materials.PasteFormat;
end;

end.
