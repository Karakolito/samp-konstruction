{ Textos pequenos sobre la vista 3D. Se usan con el contexto de OpenGL activo;
  vieww y viewh son las medidas de la vista, en pixeles.

    DrawLabel(x, y, vieww, viewh, 'X 12.500');
      Etiqueta con el centro de su borde superior en x, y (desde arriba a la
      izquierda). Nunca se sale de la vista.

    DrawHints(vieww, viewh, [KeyHint('Shift', 'Snap', True), Option('Map', False)], hover);
      Cuadro de controles abajo a la izquierda. Cada fila es una tecla con su
      descripcion (resaltada si esta activa) o una casilla.
    HintAt(x, y)
      Fila que hay en ese punto del ultimo cuadro dibujado, o -1. HideHints lo
      olvida cuando no se dibuja.

    DrawCorner(vieww, viewh, '60 FPS', '', 'Ganton', 'Los Santos');
      Texto fijo en la esquina superior izquierda.

    ShowToast('Copied');  y  DrawToast(vieww, viewh, low) en cada imagen
      Aviso breve arriba en el centro, que se desvanece solo.

    DrawNote(vieww, viewh, 'Pared norte', 'Static Object', 'Estantes', $4DA3FF);
      Recuadros abajo en el centro, uno al lado del otro: el grupo, con un punto de su color
      ($RRGGBB); una nota, en varias lineas si no cabe en una, y las propiedades. Con '' no
      sale el suyo. }
unit u_gllabel;

interface

uses
  Types;

const
  MENU_H = 26;   // alto del boton Menu, que va encima de DrawCorner
  MAX_SIDES = 80;
  MAX_RULES = 12;

procedure DrawLabel(x, y, vieww, viewh: integer; const text: string);

type
  THint = record
    key, text: string;
    active, checkbox: boolean;
  end;

function KeyHint(const key, text: string; active: boolean): THint;
function Option(const text: string; checked: boolean): THint;
procedure DrawHints(vieww, viewh: integer; const hints: array of THint; hover: integer);
function HintAt(x, y: integer): integer;
procedure HideHints;
function HintBox: TRect;                                          // el cuadro de controles; sin ancho, si no se ve
procedure ShowToast(const text: string);
procedure DrawToast(vieww, viewh: integer; low: boolean);   // low: abajo; con el menu, arriba lo taparia
// Debajo del boton "Menu", una fila con text y otra con place; detail y region, en pequeno a su derecha.
procedure DrawCorner(vieww, viewh: integer; const text, detail, place, region: string);
// Etiqueta a la izquierda de x, centrada en y. n: cual de ellas es, de 0 a MAX_SIDES - 1.
procedure DrawSide(n, x, y, vieww, viewh: integer; const text: string; alpha: single);
// Una medida de u_ruler, centrada en x, y y con el texto de ese color. n: de 0 a MAX_RULES - 1.
// Si pisa a otra, baja. StartRules, en cada imagen antes de la primera, con un sitio que hay que dejar libre.
procedure StartRules(x, y, w, h: integer);
procedure DrawRule(n, x, y, vieww, viewh: integer; const text: string; r, g, b: single);
// Oscurece lo dibujado hasta ahora: el menu esta abierto.
procedure DrawDim(vieww, viewh: integer; part: double);
procedure DrawNote(vieww, viewh: integer; const note, props, group: string; groupcolor: longword);
// Entre los dos se dibuja en pixeles, desde arriba a la izquierda.
procedure Begin2D(vieww, viewh: integer);
procedure End2D;

implementation

uses
  Windows, Math, OpenGL12;

const
  TEX_W   = 512;
  TEX_H   = 64;            // tres lineas de una nota
  PAD_X   = 7;
  PAD_Y   = 3;
  CORNER  = 4;
  FONT_PX = 13;
  LINE_H  = 20;            // en el cuadro de controles
  KEY_GAP = 12;
  MARGIN  = 12;
  TOAST_SLOT = 45;         // caben 22 filas de controles
  CORNER_SLOT = 46;
  NOTE_SLOT  = 47;
  PROPS_SLOT = 48;
  DETAIL_SLOT = 49;
  GROUP_SLOT  = 50;
  SIDE_SLOT   = 51;        // y las siguientes, una por etiqueta de DrawSide
  RULE_SLOT   = SIDE_SLOT + MAX_SIDES;   // y las siguientes, las de DrawRule
  PLACE_SLOT  = RULE_SLOT + MAX_RULES;
  REGION_SLOT = PLACE_SLOT + 1;
  SMALL_PX   = 11;
  TOAST_MS   = 1600;
  FADE_MS    = 350;

type
  // Cada texto que se ve a la vez tiene su textura, para no rehacerla siempre.
  TSlot = record
    texture: GLuint;
    shown: string;   // texto que hay en la textura
    w, h: integer;
  end;

var
  dc: HDC = 0;
  bits: PByte;             // lienzo de GDI, 4 bytes por pixel
  hintx, hinty, hintw, hinth: integer;   // ultimo cuadro dibujado
  toast: string;
  taken: array of TRect;   // donde estan ya las medidas de esta imagen
  toaststart: QWord;
  // 0: la etiqueta; TOAST_SLOT: el aviso; CORNER_SLOT: la esquina; NOTE_SLOT: la nota; PROPS_SLOT: las propiedades; GROUP_SLOT: el grupo; el
  // resto, los controles
  slots: array[0..REGION_SLOT] of TSlot;
  small: HFONT = 0;        // la letra de DETAIL_SLOT y REGION_SLOT

procedure Prepare;
var
  info: TBitmapInfo;
begin
  FillChar(info, SizeOf(info), 0);
  info.bmiHeader.biSize     := SizeOf(info.bmiHeader);
  info.bmiHeader.biWidth    := TEX_W;
  info.bmiHeader.biHeight   := -TEX_H; // de arriba abajo
  info.bmiHeader.biPlanes   := 1;
  info.bmiHeader.biBitCount := 32;
  dc := CreateCompatibleDC(0);
  SelectObject(dc, CreateDIBSection(dc, info, DIB_RGB_COLORS, pointer(bits), 0, 0));
  SelectObject(dc, CreateFont(-FONT_PX, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET,
    OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, ANTIALIASED_QUALITY, DEFAULT_PITCH, 'Segoe UI'));
  small := CreateFont(-SMALL_PX, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET,
    OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, ANTIALIASED_QUALITY, DEFAULT_PITCH, 'Segoe UI');
  SetTextColor(dc, $FFFFFF);
  SetBkMode(dc, TRANSPARENT);
end;

// Deja en slots[n] la textura con el texto, dibujado con GDI como transparencia.
// Con wrap se parte en lineas de ese ancho, centradas.
procedure SetText(n: integer; const text: string; wrap: integer = 0);
var
  size: TSize;
  area: TRect;
  alpha: array[0..TEX_W * TEX_H - 1] of byte;
  i: integer;
  wide: WideString;
  font: HGDIOBJ;
begin
  if (n < 0) or (n > High(slots)) then
    exit;
  with slots[n] do
  begin
    if texture = 0 then
    begin
      glGenTextures(1, @texture);
      glBindTexture(GL_TEXTURE_2D, texture);
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    end
    else if shown = text then
      exit;
  end;

  FillChar(bits^, TEX_W * TEX_H * 4, 0);
  wide := UTF8Decode(text);
  if n in [DETAIL_SLOT, REGION_SLOT] then
    font := SelectObject(dc, small);
  if wrap > 0 then
  begin
    SetRect(area, 0, 0, wrap, TEX_H);
    DrawTextW(dc, PWideChar(wide), Length(wide), area, DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX or DT_CALCRECT);
    size.cx := area.Right;
    size.cy := area.Bottom;
    DrawTextW(dc, PWideChar(wide), Length(wide), area, DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX or DT_CENTER);
  end
  else
  begin
    GetTextExtentPoint32W(dc, PWideChar(wide), Length(wide), size);
    TextOutW(dc, 0, 0, PWideChar(wide), Length(wide));
  end;
  GdiFlush;
  if n in [DETAIL_SLOT, REGION_SLOT] then
    SelectObject(dc, font);
  for i := 0 to High(alpha) do
    alpha[i] := bits[i * 4];

  glBindTexture(GL_TEXTURE_2D, slots[n].texture);
  glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_ALPHA, TEX_W, TEX_H, 0, GL_ALPHA, GL_UNSIGNED_BYTE, @alpha[0]);
  glPixelStorei(GL_UNPACK_ALIGNMENT, 4);
  slots[n].shown := text;
  slots[n].w    := Min(size.cx, TEX_W);
  slots[n].h    := Min(size.cy, TEX_H);
end;

procedure Begin2D(vieww, viewh: integer);
begin
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  if dc = 0 then
    Prepare;

  glMatrixMode(GL_PROJECTION);
  glPushMatrix;
  glLoadIdentity;
  glOrtho(0, vieww, viewh, 0, -1, 1);
  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  glLoadIdentity;

  glDisable(GL_DEPTH_TEST);
  glDepthMask(False);
  glDisable(GL_LIGHTING);
  glDisable(GL_CULL_FACE);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_FOG);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_TEXTURE_GEN_S);
  glDisable(GL_TEXTURE_GEN_T);
  glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glEnable(GL_LINE_SMOOTH);
  glLineWidth(1);
  glTexEnvi(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE);
end;

procedure End2D;
begin
  glPopMatrix;
  glMatrixMode(GL_PROJECTION);
  glPopMatrix;
  glMatrixMode(GL_MODELVIEW);
  glPopAttrib;
end;

// Fondo oscuro translucido de esquinas redondeadas.
procedure DrawPanel(x, y, w, h: integer; alpha: single = 1);

  procedure Shape(mode: GLenum; inset: double);
  const
    cornerx: array[0..3] of integer = (1, 0, 0, 1);
    cornery: array[0..3] of integer = (1, 1, 0, 0);
  var
    c, i: integer;
    a: double;
  begin
    glBegin(mode);
    for c := 0 to 3 do
      for i := 0 to 4 do
      begin
        a := (c + i / 4) * Pi / 2;
        glVertex2f(x + CORNER + cornerx[c] * (w - 2 * CORNER) + cos(a) * (CORNER - inset),
          y + CORNER + cornery[c] * (h - 2 * CORNER) + sin(a) * (CORNER - inset));
      end;
    glEnd;
  end;

begin
  glColor4f(0.08, 0.09, 0.10, 0.72 * alpha);
  Shape(GL_POLYGON, 0);
  glColor4f(1, 1, 1, 0.22 * alpha);
  Shape(GL_LINE_LOOP, 0.5);
end;

// Texto de slots[n] con el color actual.
procedure DrawSlot(n, x, y: integer);
begin
  with slots[n] do
  begin
    glEnable(GL_TEXTURE_2D);
    glBindTexture(GL_TEXTURE_2D, texture);
    glBegin(GL_QUADS);
    glTexCoord2f(0, 0);
    glVertex2f(x, y);
    glTexCoord2f(w / TEX_W, 0);
    glVertex2f(x + w, y);
    glTexCoord2f(w / TEX_W, h / TEX_H);
    glVertex2f(x + w, y + h);
    glTexCoord2f(0, h / TEX_H);
    glVertex2f(x, y + h);
    glEnd;
    glDisable(GL_TEXTURE_2D);
  end;
end;

procedure DrawLabel(x, y, vieww, viewh: integer; const text: string);
var
  w, h: integer;
begin
  Begin2D(vieww, viewh);
  SetText(0, text);
  w := slots[0].w + 2 * PAD_X;
  h := slots[0].h + 2 * PAD_Y;
  x := EnsureRange(x - w div 2, 4, Max(4, vieww - w - 4));
  y := EnsureRange(y, 4, Max(4, viewh - h - 4));
  DrawPanel(x, y, w, h);
  glColor4f(1, 1, 1, 0.95);
  DrawSlot(0, x + PAD_X, y + PAD_Y);
  End2D;
end;

procedure DrawSide(n, x, y, vieww, viewh: integer; const text: string; alpha: single);
var
  w, h: integer;
begin
  Begin2D(vieww, viewh);
  n := n + SIDE_SLOT;
  SetText(n, text);
  w := slots[n].w + 2 * PAD_X;
  h := slots[n].h + 2 * PAD_Y;
  DrawPanel(x - w, y - h div 2, w, h, alpha);
  glColor4f(1, 1, 1, 0.95 * alpha);
  DrawSlot(n, x - w + PAD_X, y - h div 2 + PAD_Y);
  End2D;
end;

procedure StartRules(x, y, w, h: integer);
begin
  SetLength(taken, 1);
  SetRect(taken[0], x, y, x + w, y + h);
end;

procedure DrawRule(n, x, y, vieww, viewh: integer; const text: string; r, g, b: single);
var
  w, h, i: integer;
begin
  Begin2D(vieww, viewh);
  n := n + RULE_SLOT;
  SetText(n, text);
  w := slots[n].w + 2 * PAD_X;
  h := slots[n].h + 2;
  x := EnsureRange(x - w div 2, 4, Max(4, vieww - w - 4));
  y := y - h div 2;
  i := 0;
  while i <= High(taken) do   // cada vez que baja se vuelve a mirar desde la primera
    if (x < taken[i].Right) and (x + w > taken[i].Left) and (y < taken[i].Bottom) and (y + h > taken[i].Top) then
    begin
      y := taken[i].Bottom + 2;
      i := 0;
    end
    else
      Inc(i);
  y := EnsureRange(y, 4, Max(4, viewh - h - 4));
  SetLength(taken, Length(taken) + 1);
  SetRect(taken[High(taken)], x, y, x + w, y + h);
  DrawPanel(x, y, w, h);
  glColor4f(r, g, b, 1);
  DrawSlot(n, x + PAD_X, y + 1);
  End2D;
end;

procedure DrawCorner(vieww, viewh: integer; const text, detail, place, region: string);
const
  GAP = 10;
var
  top: integer;

  procedure Row(slot, small_: integer; const text, detail: string);
  var
    w: integer;
  begin
    if text = '' then
      exit;
    SetText(slot, text);
    w := slots[slot].w;
    if detail <> '' then
    begin
      SetText(small_, detail);
      w := w + GAP + slots[small_].w;
    end;
    DrawPanel(MARGIN, top, w + 2 * PAD_X, slots[slot].h + 2 * PAD_Y);
    glColor4f(1, 1, 1, 0.95);
    DrawSlot(slot, MARGIN + PAD_X, top + PAD_Y);
    if detail <> '' then
    begin
      glColor4f(1, 1, 1, 0.6);
      DrawSlot(small_, MARGIN + PAD_X + slots[slot].w + GAP, top + PAD_Y + (slots[slot].h - slots[small_].h + 1) div 2);
    end;
    top := top + slots[slot].h + 2 * PAD_Y + 4;
  end;

begin
  if text = '' then
    exit;
  Begin2D(vieww, viewh);
  top := MARGIN + MENU_H + 6;
  Row(CORNER_SLOT, DETAIL_SLOT, text, detail);
  Row(PLACE_SLOT, REGION_SLOT, place, region);
  End2D;
end;

procedure DrawNote(vieww, viewh: integer; const note, props, group: string; groupcolor: longword);
const
  GAP = 6;
  DOT = 5;               // radio del punto
  DOT_ROOM = 2 * DOT + 7;
var
  x, y, w, h: integer;

  // Lo que ocupa el punto de color delante del texto.
  function Before(slot: integer): integer;
  begin
    Result := 0;
    if slot = GROUP_SLOT then
      Result := DOT_ROOM;
  end;

  procedure ColorDot(cx, cy: double);
  var
    i: integer;
  begin
    glColor4f(byte(groupcolor shr 16) / 255, byte(groupcolor shr 8) / 255, byte(groupcolor) / 255, 1);
    glBegin(GL_POLYGON);
    for i := 0 to 23 do
      glVertex2f(cx + DOT * Cos(i * Pi / 12), cy + DOT * Sin(i * Pi / 12));
    glEnd;
  end;

  // Suma al conjunto las medidas de un recuadro.
  procedure Measure(slot: integer; const text: string);
  begin
    if text = '' then
      exit;
    SetText(slot, text, TEX_W - 8);
    if w > 0 then
      Inc(w, GAP);
    Inc(w, Before(slot) + slots[slot].w + 4 * PAD_X);
    h := Max(h, slots[slot].h + 4 * PAD_Y);
  end;

  procedure Box(slot: integer; const text: string);
  begin
    if text = '' then
      exit;
    DrawPanel(x, y, Before(slot) + slots[slot].w + 4 * PAD_X, h);
    if slot = GROUP_SLOT then
      ColorDot(x + 2 * PAD_X + DOT, y + h / 2);
    if slot = PROPS_SLOT then
      glColor4f(1, 0.85, 0.1, 1)       // el amarillo de lo activo
    else
      glColor4f(1, 1, 1, 0.95);
    DrawSlot(slot, x + 2 * PAD_X + Before(slot), y + (h - slots[slot].h) div 2);
    Inc(x, Before(slot) + slots[slot].w + 4 * PAD_X + GAP);
  end;

begin
  if (note = '') and (props = '') and (group = '') then
    exit;
  Begin2D(vieww, viewh);
  w := 0;
  h := 0;
  Measure(GROUP_SLOT, group);
  Measure(NOTE_SLOT, note);
  Measure(PROPS_SLOT, props);
  x := (vieww - w) div 2;
  y := viewh - h - 2 * MARGIN;
  Box(GROUP_SLOT, group);
  Box(NOTE_SLOT, note);
  Box(PROPS_SLOT, props);
  End2D;
end;

function KeyHint(const key, text: string; active: boolean): THint;
begin
  Result.key      := key;
  Result.text     := text;
  Result.active   := active;
  Result.checkbox := False;
end;

function Option(const text: string; checked: boolean): THint;
begin
  Result          := KeyHint('', text, checked);
  Result.checkbox := True;
end;

procedure DrawHints(vieww, viewh: integer; const hints: array of THint; hover: integer);
var
  i, x, y, keyw, textw: integer;

  procedure CheckBox(x, y: integer; checked: boolean);
  begin
    glBegin(GL_LINE_LOOP);
    glVertex2f(x + 0.5, y + 0.5);
    glVertex2f(x + 11.5, y + 0.5);
    glVertex2f(x + 11.5, y + 11.5);
    glVertex2f(x + 0.5, y + 11.5);
    glEnd;
    if checked = False then
      exit;
    glLineWidth(2);
    glBegin(GL_LINE_STRIP);
    glVertex2f(x + 3, y + 6);
    glVertex2f(x + 5.2, y + 8.5);
    glVertex2f(x + 9.2, y + 3.5);
    glEnd;
    glLineWidth(1);
  end;

begin
  Begin2D(vieww, viewh);
  keyw  := 0;
  textw := 0;
  for i := 0 to High(hints) do
  begin
    SetText(1 + i * 2, hints[i].key);
    SetText(2 + i * 2, hints[i].text);
    keyw  := Max(keyw, slots[1 + i * 2].w);
    textw := Max(textw, slots[2 + i * 2].w);
  end;

  hinth := Length(hints) * LINE_H + 2 * PAD_X;
  hintw := keyw + KEY_GAP + textw + 2 * PAD_X + 6;
  hintx := MARGIN;
  hinty := viewh - hinth - MARGIN;
  DrawPanel(hintx, hinty, hintw, hinth);

  x := hintx + PAD_X + 3;
  for i := 0 to High(hints) do
  begin
    y := hinty + PAD_X + i * LINE_H;
    if hints[i].active and not hints[i].checkbox then
      glColor4f(1, 0.85, 0.1, 1)       // el amarillo del eje agarrado
    else
      glColor4f(1, 1, 1, 0.95);
    if hints[i].checkbox then
      CheckBox(x + keyw - 12, y + (LINE_H - 12) div 2, hints[i].active)
    else
      DrawSlot(1 + i * 2, x, y + (LINE_H - slots[1 + i * 2].h) div 2);
    if hints[i].checkbox then
    begin
      if i <> hover then
        glColor4f(1, 1, 1, 0.75);
    end
    else if hints[i].active = False then
      glColor4f(1, 1, 1, 0.60);
    DrawSlot(2 + i * 2, x + keyw + KEY_GAP, y + (LINE_H - slots[2 + i * 2].h) div 2);
  end;
  End2D;
end;

function HintAt(x, y: integer): integer;
begin
  Result := -1;
  if (x >= hintx) and (y >= hinty) and (x < hintx + hintw) and (y < hinty + hinth) then
    Result := EnsureRange((y - hinty - PAD_X) div LINE_H, 0, (hinth - 2 * PAD_X) div LINE_H - 1);
end;

function HintBox: TRect;
begin
  Result := Bounds(hintx, hinty, hintw, hinth);
end;

procedure HideHints;
begin
  hintw := 0;
end;

procedure ShowToast(const text: string);
begin
  toast      := text;
  toaststart := GetTickCount64;
end;

procedure DrawDim(vieww, viewh: integer; part: double);
begin
  Begin2D(vieww, viewh);
  glColor4f(0, 0, 0, 0.68 * part);
  glBegin(GL_QUADS);
  glVertex2f(0, 0);
  glVertex2f(vieww, 0);
  glVertex2f(vieww, viewh);
  glVertex2f(0, viewh);
  glEnd;
  End2D;
end;

procedure DrawToast(vieww, viewh: integer; low: boolean);
var
  age: int64;
  alpha: single;
  x, y, w: integer;
begin
  if toast = '' then
    exit;
  age := GetTickCount64 - toaststart;
  if age >= TOAST_MS then
  begin
    toast := '';
    exit;
  end;
  alpha := Min(1, (TOAST_MS - age) / FADE_MS);

  Begin2D(vieww, viewh);
  SetText(TOAST_SLOT, toast);
  w := slots[TOAST_SLOT].w + 4 * PAD_X;
  x := (vieww - w) div 2;
  y := 2 * MARGIN;
  if low then
    y := viewh - y - slots[TOAST_SLOT].h - 4 * PAD_Y;
  DrawPanel(x, y, w, slots[TOAST_SLOT].h + 4 * PAD_Y, alpha);
  glColor4f(1, 1, 1, 0.95 * alpha);
  DrawSlot(TOAST_SLOT, x + 2 * PAD_X, y + 2 * PAD_Y);
  End2D;
end;

end.
