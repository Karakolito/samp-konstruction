{ El logo y el nombre del programa, en grande, y debajo los creditos (ABOUT). Se ven sobre
  la vista con el menu abierto.

    DrawMenuLogo(vieww, viewh, right, bottom);

  right y bottom son hasta donde llegan las ventanas del menu. Va en el centro de la mitad
  derecha, algo transparente; si lo tapan, se aparta a la derecha o abajo, y si no cabe, no sale.
  El logo es el icono del ejecutable (ver logo.py). Se dibujan una vez, a una textura. }
unit u_menulogo;

{$mode delphi}

interface

procedure DrawMenuLogo(vieww, viewh, right, bottom: integer; part: double);

implementation

uses
  u_lang, SysUtils, Windows, Math, OpenGL12, u_overlay, u_gllabel;

const
  TEX    = 512;          // lado de la textura
  LOGO   = 256;          // el tamano mayor del icono
  NAME_Y = LOGO + 14;
  NAME_H = 25;           // letra del nombre: queda algo menos ancho que el logo
  SUB_Y  = NAME_Y + 36;
  SUB_H  = 17;
  ABOUT_Y = SUB_Y + 44;
  ABOUT_H = 14;
  ABOUT_LINE = 21;
  ABOUT: array[0..6] of string = {tr} (
    'Map editor for SA-MP (San Andreas Multiplayer)',
    'Lazarus version, %s',
    '',
    'Based on the SA-MP Map Editor by Jernej L, Steve-M and',
    'Alastair Burr (KCow), 2007-2014, and the vsergeenko777 fork',
    'Thanks to Kye / Kalcor, Maxorator, Vike, Trix and Matite',
    'Partially based on the original moomapper source code');
  HEIGHT = ABOUT_Y + (High(ABOUT) + 1) * ABOUT_LINE;   // de todo el conjunto
  HALF   = 200;          // lo que ocupa el texto hacia cada lado
  SMALL_VIEW = 760;      // en una vista mas baja se reduce

type
  TPixels = array[0..TEX * TEX - 1] of longword;
  PPixels = ^TPixels;

var
  texture: GLuint = 0;

// Dibuja todo sobre un fondo liso.
procedure Paint(dc: HDC; back: COLORREF);
const
  PARTS: array[0..2] of string = ('SA:MP ', 'K', 'onstruction');
  SUBTITLE = {tr} 'Map Editor';
var
  brush: HBRUSH;
  icon: HICON;
  font, old: HFONT;
  area: TRect;
  size: TSize;
  i, x: integer;
  words: string;

  procedure Centered(const text: string; y: integer);
  var
    wide: unicodestring;
  begin
    wide := UTF8Decode(text);
    GetTextExtentPoint32W(dc, PWideChar(wide), Length(wide), size);
    TextOutW(dc, (TEX - size.cx) div 2, y, PWideChar(wide), Length(wide));
  end;

  function MakeFont(height, weight: integer): HFONT;
  begin
    // sin ClearType: sus bordes de color no valen para una textura
    Result := CreateFont(-height, 0, 0, 0, weight, 0, 0, 0, DEFAULT_CHARSET, 0, 0, ANTIALIASED_QUALITY, 0, OVERLAY_FONT);
  end;

begin
  SetRect(area, 0, 0, TEX, TEX);
  brush := CreateSolidBrush(back);
  FillRect(dc, area, brush);
  DeleteObject(brush);
  SetBkMode(dc, TRANSPARENT);

  icon := LoadImage(HInstance, 'MAINICON', IMAGE_ICON, LOGO, LOGO, 0);
  if icon <> 0 then
  begin
    DrawIconEx(dc, (TEX - LOGO) div 2, 0, icon, LOGO, LOGO, 0, 0, DI_NORMAL);
    DestroyIcon(icon);
  end;

  font := MakeFont(NAME_H, FW_BOLD);
  old  := SelectObject(dc, font);
  x := 0;
  for i := 0 to High(PARTS) do
  begin
    GetTextExtentPoint32(dc, PChar(PARTS[i]), Length(PARTS[i]), size);
    Inc(x, size.cx);
  end;
  x := (TEX - x) div 2;
  for i := 0 to High(PARTS) do
  begin
    if i = 1 then
      SetTextColor(dc, OVERLAY_MARK)
    else
      SetTextColor(dc, OVERLAY_TEXT);
    TextOut(dc, x, NAME_Y, PChar(PARTS[i]), Length(PARTS[i]));
    GetTextExtentPoint32(dc, PChar(PARTS[i]), Length(PARTS[i]), size);
    Inc(x, size.cx);
  end;
  SelectObject(dc, old);
  DeleteObject(font);

  font := MakeFont(SUB_H, FW_NORMAL);
  old  := SelectObject(dc, font);
  SetTextColor(dc, OVERLAY_DIM);
  Centered(Tr(SUBTITLE), SUB_Y);
  SelectObject(dc, old);
  DeleteObject(font);

  font := MakeFont(ABOUT_H, FW_NORMAL);
  old  := SelectObject(dc, font);
  for i := 0 to High(ABOUT) do
  begin
    SetTextColor(dc, OVERLAY_DIM);
    if i < 2 then
      SetTextColor(dc, OVERLAY_TEXT);
    words := Tr(ABOUT[i]);
    if i = 1 then
      words := Format(words, [{$I %DATE%}]);
    Centered(words, ABOUT_Y + i * ABOUT_LINE);
  end;
  SelectObject(dc, old);
  DeleteObject(font);
  GdiFlush;
end;

// GDI no guarda la transparencia: se saca comparando lo mismo sobre negro y sobre blanco.
procedure Prepare;
var
  dc: HDC;
  info: TBitmapInfo;
  bitmaps: array[0..1] of HBITMAP;
  bits: array[0..1] of pointer;
  black, white: PPixels;
  old: HGDIOBJ;
  i: integer;
  a: longword;
begin
  FillChar(info, SizeOf(info), 0);
  info.bmiHeader.biSize     := SizeOf(info.bmiHeader);
  info.bmiHeader.biWidth    := TEX;
  info.bmiHeader.biHeight   := -TEX;   // la primera fila, arriba
  info.bmiHeader.biPlanes   := 1;
  info.bmiHeader.biBitCount := 32;
  dc := CreateCompatibleDC(0);
  for i := 0 to 1 do
  begin
    bitmaps[i] := CreateDIBSection(dc, info, DIB_RGB_COLORS, bits[i], 0, 0);
    old := SelectObject(dc, bitmaps[i]);
    if i = 0 then
      Paint(dc, $000000)
    else
      Paint(dc, $FFFFFF);
    SelectObject(dc, old);
  end;
  black := bits[0];
  white := bits[1];
  for i := 0 to TEX * TEX - 1 do
  begin
    a := 255 - EnsureRange(integer((white[i] shr 8) and $FF) - integer((black[i] shr 8) and $FF), 0, 255);
    black[i] := (black[i] and $FFFFFF) or (a shl 24);
  end;

  glGenTextures(1, @texture);
  glBindTexture(GL_TEXTURE_2D, texture);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, TEX, TEX, 0, GL_BGRA_EXT, GL_UNSIGNED_BYTE, black);

  DeleteDC(dc);
  for i := 0 to 1 do
    DeleteObject(bitmaps[i]);
end;

procedure DrawMenuLogo(vieww, viewh, right, bottom: integer; part: double);
const
  GAP = 16;
  OPACITY = 0.4;     // para que destaque el menu
var
  scale: double;
  x, y, w, h, reach: integer;
begin
  scale := Min(1, viewh / SMALL_VIEW);
  reach := Round(HALF * scale) + GAP;
  h     := Round(HEIGHT * scale);
  x     := vieww * 3 div 4;
  y     := viewh div 9;
  if x - reach < right then
    x := (right + vieww) div 2;
  if x - reach < right then
  begin
    x := vieww * 3 div 4;
    y := viewh - h - GAP;
    if y < bottom + GAP then
      exit;
  end;
  Begin2D(vieww, viewh);
  if texture = 0 then
    Prepare;
  w := Round(TEX * scale);
  x := x - w div 2;
  glEnable(GL_TEXTURE_2D);
  glBindTexture(GL_TEXTURE_2D, texture);
  glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);   // el color ya viene multiplicado
  glColor4f(OPACITY * part, OPACITY * part, OPACITY * part, OPACITY * part);
  glBegin(GL_QUADS);
  glTexCoord2f(0, 0);
  glVertex2f(x, y);
  glTexCoord2f(1, 0);
  glVertex2f(x + w, y);
  glTexCoord2f(1, HEIGHT / TEX);
  glVertex2f(x + w, y + h);
  glTexCoord2f(0, HEIGHT / TEX);
  glVertex2f(x, y + h);
  glEnd;
  End2D;
end;

end.
