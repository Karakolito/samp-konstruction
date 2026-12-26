{ Animacion de entrada del panel de inicio, sobre la vista (OpenGL): sale el logo sin sus
  herramientas, el martillo y el destornillador llegan volando a completarlo, el destornillador
  da media vuelta sobre su eje, y el logo va a su sitio en el panel.

    Intro.Start(panel, logo, parts);        // foto del panel; logo y parts, zonas de el
    while Intro.Draw(vieww, viewh) do ...   // una imagen cada vez; False tras la ultima
    Intro.Finish;                           // libera las texturas

  El panel tiene que estar visible, aunque quede fuera de la ventana, y lo que no este en
  logo ni en parts, vacio. La ultima imagen es igual que el panel en el centro de la vista
  (IntroCorner): al ponerlo encima no se nota el cambio. Los tiempos estan en segundos, antes de aplicar SPEED.

  Las piezas del logo estan en el recurso LOGO_LAYERS (logo_layers.bin), que hace logo.py. }
unit u_intro;

{$mode delphi}

interface

uses
  Windows, Types, Math, Controls, OpenGL12;

type
  // Piezas del logo, en el orden de logo.py y de abajo arriba.
  TPiece = (piBox, piHandle, piBlade, piGroove, piArm, piHammer);

  // Donde esta una herramienta respecto a su sitio, en unidades del logo (256 de lado) y grados.
  TToolPose = record
    x, y, angle, scale, alpha: double;
  end;

  TStartIntro = class
  private
    FPanel, FPieces: GLuint;     // la foto y las piezas del logo
    FW, FH: integer;             // del panel
    FLogo: TRect;
    FParts: array of TRect;
    FFirst: integer;             // de FParts, la primera debajo del logo
    FTime: double;
    FLast: int64;                // reloj de la imagen anterior; 0 si no la hay
    FRunning: boolean;
    procedure Tick;
    procedure DrawGrid(vieww, viewh: integer);
    procedure DrawPart(const part: TRect; x, y, alpha: double);
    procedure DrawPiece(piece: TPiece; alpha: double);
    function HammerPose(time, reach: double): TToolPose;
    function DriverPose(time, reach: double): TToolPose;
    procedure DrawHammer(const pose: TToolPose);
    procedure DrawDriver(const pose: TToolPose);
    procedure DrawRing(x, y, start, reach: double);
    procedure DrawLogo(left, top: integer; vieww, viewh: integer);
    procedure DrawShine(left, top: integer; viewh: integer);
  public
    procedure Start(panel: TWinControl; const logo: TRect; const parts: array of TRect);
    function Draw(vieww, viewh: integer): boolean;
    procedure Skip;              // la proxima imagen es la ultima
    procedure Finish;
    property Running: boolean read FRunning;
  end;

// False si en Windows estan apagadas las animaciones.
function AnimationsAllowed: boolean;

// Donde deja TOverlayPanel.ShowCentered un panel de w x h.
function IntroCorner(vieww, viewh, w, h: integer): TPoint;

var
  Intro: TStartIntro;

implementation

uses
  Classes, SysUtils, zstream, u_overlay, u_gllabel;

const
  TEX      = 512;       // lado de la textura del panel
  UNITS    = 256;       // lado del logo en sus piezas
  BIG_LOGO = 176;       // en el centro, antes de ir a su sitio
  CELL     = 48;        // de la rejilla
  SPEED    = 1.2;       // de toda la animacion; con 1, los tiempos de abajo son segundos
  MAX_STEP = 0.05;      // si el equipo se atasca, la animacion espera

  WAVE_LEN = 1.1;       // la onda que descubre la rejilla
  POP_AT   = 0.1;       // sale el logo sin herramientas
  POP_LEN  = 0.4;
  HAMMER_AT  = 0.45;
  HAMMER_LEN = 0.5;
  HAMMER_HIT = HAMMER_AT + HAMMER_LEN;
  DRIVER_AT  = 0.75;
  DRIVER_LEN = 0.55;
  DRIVER_HIT = DRIVER_AT + DRIVER_LEN;
  TWIST_AT   = DRIVER_HIT + 0.03;
  TWIST_LEN  = 0.5;
  GRID_OUT = 2.3;       // cuando se empieza a ir la rejilla
  MOVE_AT  = 1.95;
  MOVE_LEN = 0.45;
  CARD_AT  = 2.02;
  CARD_LEN = 0.42;
  PART_AT  = 2.3;
  PART_GAP = 0.08;
  PART_LEN = 0.35;
  SHINE_AT = 2.7;
  SHINE_LEN = 0.4;
  TOTAL    = 3.15;

  // el destornillador, como en logo.py
  DRIVER_X = 124;       // principio del mango
  DRIVER_Y = 134;
  DRIVER_ANGLE = 46.93;
  DRIVER_HALF  = 23;    // medio grosor del mango
  GROOVES  = 8;         // alrededor del mango: asi quedan dos a la vista donde las tiene el logo

function AnimationsAllowed: boolean;
const
  GET_ANIMATION = $1042;   // SPI_GETCLIENTAREAANIMATION
var
  on_: BOOL;
begin
  Result := (SystemParametersInfo(GET_ANIMATION, 0, @on_, 0) = False) or on_;
end;

function IntroCorner(vieww, viewh, w, h: integer): TPoint;
begin
  Result.x := vieww - Max(0, (vieww - w) div 2 - OVERLAY_GAP) - w - OVERLAY_GAP;
  Result.y := Max(OVERLAY_GAP, (viewh - h) div 2);
end;

{ ---- Curvas, de 0 a 1 ---- }

function Phase(time, start, length: double): double;
begin
  Result := EnsureRange((time - start) / length, 0, 1);
end;

function EaseOut(t: double): double;
begin
  Result := 1 - Power(1 - t, 3);
end;

function EaseInOut(t: double): double;
begin
  if t < 0.5 then
    Result := 4 * t * t * t
  else
    Result := 1 - Power(2 - 2 * t, 3) / 2;
end;

// Se pasa un poco y vuelve.
function EaseBack(t: double): double;
const
  OVER = 1.9;
begin
  Result := 1 + (OVER + 1) * Power(t - 1, 3) + OVER * Sqr(t - 1);
end;

procedure SetColor(color: longword; alpha: double);
begin
  glColor4f(byte(color) / 255, byte(color shr 8) / 255, byte(color shr 16) / 255, alpha);
end;

procedure Quad(x, y, w, h, s0, t0, s1, t1: double);
begin
  glBegin(GL_QUADS);
  glTexCoord2f(s0, t0);
  glVertex2f(x, y);
  glTexCoord2f(s1, t0);
  glVertex2f(x + w, y);
  glTexCoord2f(s1, t1);
  glVertex2f(x + w, y + h);
  glTexCoord2f(s0, t1);
  glVertex2f(x, y + h);
  glEnd;
end;

{ ---- Texturas ---- }

function MakeCanvas(dc: HDC; size: integer; out bits: pointer): HBITMAP;
var
  info: TBitmapInfo;
begin
  FillChar(info, SizeOf(info), 0);
  info.bmiHeader.biSize     := SizeOf(info.bmiHeader);
  info.bmiHeader.biWidth    := size;
  info.bmiHeader.biHeight   := -size;   // la primera fila, arriba
  info.bmiHeader.biPlanes   := 1;
  info.bmiHeader.biBitCount := 32;
  Result := CreateDIBSection(dc, info, DIB_RGB_COLORS, bits, 0, 0);
end;

function MakeTexture(w, h: integer; format: GLint; bits: pointer; small: boolean): GLuint;
const
  GENERATE_MIPMAP = $8191;
begin
  glGenTextures(1, @Result);
  glBindTexture(GL_TEXTURE_2D, Result);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
  if small then
  begin
    glTexParameteri(GL_TEXTURE_2D, GENERATE_MIPMAP, 1);   // se ve mucho mas pequena
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR_MIPMAP_LINEAR);
  end
  else
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
  glTexImage2D(GL_TEXTURE_2D, 0, format, w, h, 0, GL_BGRA_EXT, GL_UNSIGNED_BYTE, bits);
end;

function PanelTexture(panel: TWinControl): GLuint;
var
  dc: HDC;
  bitmap: HBITMAP;
  old: HGDIOBJ;
  bits: pointer;
begin
  dc     := CreateCompatibleDC(0);
  bitmap := MakeCanvas(dc, TEX, bits);
  old    := SelectObject(dc, bitmap);
  panel.PaintTo(dc, 0, 0);
  GdiFlush;
  Result := MakeTexture(TEX, TEX, GL_RGB, bits, False);
  SelectObject(dc, old);
  DeleteObject(bitmap);
  DeleteDC(dc);
end;

function PiecesTexture: GLuint;
const
  W = UNITS * 4;
  H = UNITS * 2;
var
  source: TResourceStream;
  unpacked: TDecompressionStream;
  bits: array of byte;
begin
  SetLength(bits, W * H * 4);
  source := TResourceStream.Create(HInstance, 'LOGO_LAYERS', RT_RCDATA);
  try
    unpacked := TDecompressionStream.Create(source);
    try
      unpacked.ReadBuffer(bits[0], Length(bits));
    finally
      unpacked.Free;
    end;
  finally
    source.Free;
  end;
  Result := MakeTexture(W, H, GL_RGBA, @bits[0], True);
end;

{ ---- TStartIntro ---- }

procedure TStartIntro.Start(panel: TWinControl; const logo: TRect; const parts: array of TRect);
var
  i: integer;
begin
  Finish;
  FW    := panel.Width;
  FH    := panel.Height;
  FLogo := logo;
  SetLength(FParts, Length(parts));
  for i := 0 to High(parts) do
    FParts[i] := parts[i];
  FFirst := 0;
  while (FFirst < High(FParts)) and (FParts[FFirst].Top < FLogo.Bottom) do
    Inc(FFirst);
  FPanel   := PanelTexture(panel);
  FPieces  := PiecesTexture;
  FTime    := 0;
  FLast    := 0;
  FRunning := True;
end;

procedure TStartIntro.Finish;
begin
  if FRunning = False then
    exit;
  FRunning := False;
  glDeleteTextures(1, @FPanel);
  glDeleteTextures(1, @FPieces);
end;

procedure TStartIntro.Skip;
begin
  FTime := TOTAL;
end;

procedure TStartIntro.Tick;
var
  now_, frequency: int64;
begin
  QueryPerformanceCounter(now_);
  QueryPerformanceFrequency(frequency);
  if FLast <> 0 then
    FTime := FTime + Min(MAX_STEP, (now_ - FLast) / frequency) * SPEED;
  FLast := now_;
end;

// Rejilla de plano: una onda la descubre desde el centro y luego se apaga.
procedure TStartIntro.DrawGrid(vieww, viewh: integer);
const
  LINE_ALPHA = 0.95;
  WAVE_WIDTH = 110;
var
  cx, cy, radius, reach, fade: double;
  i, k, nx, ny: integer;

  procedure Vertex(i, k: integer);
  var
    x, y, distance, wave, base: double;
  begin
    x := cx + i * CELL;
    y := cy + k * CELL;
    distance := Sqrt(Sqr(x - cx) + Sqr(y - cy));
    base := 0;
    if distance < radius then
      base := LINE_ALPHA * Max(0, 1 - distance / reach) * Min(1, (radius - distance) / WAVE_WIDTH);
    wave := Exp(-Sqr((distance - radius) / WAVE_WIDTH * 2)) * Max(0, 1 - radius / reach);
    // de gris a amarillo en el frente de la onda
    glColor4f(0.40 + 0.60 * wave, 0.42 + 0.43 * wave, 0.45 - 0.35 * wave, Min(1, base + 0.95 * wave) * fade);
    glVertex2f(x, y);
  end;

begin
  fade := 1 - EaseInOut(Phase(FTime, GRID_OUT, TOTAL - 0.15 - GRID_OUT));
  if fade <= 0 then
    exit;
  cx     := vieww div 2 + 0.5;
  cy     := viewh div 2 + 0.5;
  reach  := Sqrt(Sqr(cx) + Sqr(cy));
  radius := EaseOut(Phase(FTime, 0, WAVE_LEN)) * reach;
  nx     := Ceil(cx / CELL);
  ny     := Ceil(cy / CELL);
  glBegin(GL_LINES);
  for i := -nx to nx do
    for k := -ny to ny do
    begin
      Vertex(i, k);
      Vertex(i + 1, k);
      Vertex(i, k);
      Vertex(i, k + 1);
    end;
  glEnd;
end;

// Una zona de la foto del panel.
procedure TStartIntro.DrawPart(const part: TRect; x, y, alpha: double);
begin
  if alpha <= 0 then
    exit;
  glEnable(GL_TEXTURE_2D);
  glBindTexture(GL_TEXTURE_2D, FPanel);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glColor4f(1, 1, 1, alpha);
  Quad(x + part.Left, y + part.Top, part.Right - part.Left, part.Bottom - part.Top, part.Left / TEX, part.Top / TEX, part.Right / TEX,
    part.Bottom / TEX);
  glDisable(GL_TEXTURE_2D);
end;

// Una pieza en su sitio, en unidades del logo.
procedure TStartIntro.DrawPiece(piece: TPiece; alpha: double);
var
  column, row: integer;
begin
  column := Ord(piece) mod 4;
  row    := Ord(piece) div 4;
  glColor4f(alpha, alpha, alpha, alpha);
  Quad(0, 0, UNITS, UNITS, column / 4, row / 2, (column + 1) / 4, (row + 1) / 2);
end;

// El martillo entra dando vueltas por la izquierda, cada vez mas deprisa, y al golpear rebota.
// reach: del centro de la vista a su borde.
function TStartIntro.HammerPose(time, reach: double): TToolPose;
var
  p, left_, since: double;
begin
  p     := Phase(time, HAMMER_AT, HAMMER_LEN);
  left_ := 1 - Power(p, 1.4);
  since := Max(0, time - HAMMER_HIT);
  Result.x     := -reach * 1.15 * left_;
  Result.y     := -reach * 0.35 * left_ - 170 * Sin(Pi * left_);
  Result.angle := -600 * left_ - 13 * Exp(-6 * since) * Sin(20 * since) * (1 - Phase(since, 0, 0.7));
  Result.scale := 1 + 1.5 * left_;
  Result.alpha := Min(1, p * 5);
end;

// El destornillador, por la derecha y desde abajo; frena al llegar.
function TStartIntro.DriverPose(time, reach: double): TToolPose;
var
  p, left_: double;
begin
  p     := Phase(time, DRIVER_AT, DRIVER_LEN);
  left_ := Power(1 - p, 1.9);
  Result.x     := reach * 1.15 * left_;
  Result.y     := reach * 0.4 * left_ + 150 * Sin(Pi * left_);
  Result.angle := 540 * left_;
  Result.scale := 1 + 1.5 * left_;
  Result.alpha := Min(1, p * 5);
end;

// Pone el origen de las piezas segun pose, que gira alrededor de cx, cy.
procedure Apply(const pose: TToolPose; cx, cy: double);
begin
  glTranslatef(cx + pose.x, cy + pose.y, 0);
  glRotatef(pose.angle, 0, 0, 1);
  glScalef(pose.scale, pose.scale, 1);
  glTranslatef(-cx, -cy, 0);
end;

procedure TStartIntro.DrawHammer(const pose: TToolPose);
begin
  if pose.alpha <= 0 then
    exit;
  glPushMatrix;
  Apply(pose, 84, 128);
  DrawPiece(piHammer, pose.alpha);
  glPopMatrix;
end;

// Al llegar da media vuelta sobre su eje, como al atornillar: las ranuras recorren el mango
// y la punta, que es plana, se estrecha y se vuelve a ensanchar.
procedure TStartIntro.DrawDriver(const pose: TToolPose);
var
  twist, angle, facing: double;
  i: integer;

  // Dibuja una pieza movida a lo ancho del destornillador y estrechada.
  procedure Across(piece: TPiece; offset, narrow, alpha: double);
  begin
    glPushMatrix;
    glTranslatef(DRIVER_X, DRIVER_Y, 0);
    glRotatef(DRIVER_ANGLE, 0, 0, 1);
    glTranslatef(0, offset, 0);
    glScalef(1, narrow, 1);
    glRotatef(-DRIVER_ANGLE, 0, 0, 1);
    glTranslatef(-DRIVER_X, -DRIVER_Y, 0);
    DrawPiece(piece, alpha);
    glPopMatrix;
  end;

begin
  if pose.alpha <= 0 then
    exit;
  twist := EaseInOut(Phase(FTime, TWIST_AT, TWIST_LEN));
  glPushMatrix;
  Apply(pose, 167, 180);
  // mientras gira, aprieta un poco hacia la punta
  glTranslatef(Cos(DegToRad(DRIVER_ANGLE)) * 7 * Sin(Pi * twist), Sin(DegToRad(DRIVER_ANGLE)) * 7 * Sin(Pi * twist), 0);
  DrawPiece(piHandle, pose.alpha);
  Across(piBlade, 0, Max(0.4, Abs(Cos(Pi * twist))), pose.alpha);
  for i := 0 to GROOVES - 1 do
  begin
    angle  := Pi * twist + (i + 0.5) * 2 * Pi / GROOVES;
    facing := Cos(angle);   // 1, de frente; las del borde se pierden
    if facing > 0.4 then
      Across(piGroove, DRIVER_HALF * Sin(angle), facing, pose.alpha * Min(1, (facing - 0.4) / 0.3));
  end;
  glPopMatrix;
end;

// Un aro que se abre y se apaga, desde start.
procedure TStartIntro.DrawRing(x, y, start, reach: double);
const
  SIDES = 72;
var
  t, radius: double;
  i: integer;
begin
  t := Phase(FTime, start, 0.6);
  if (t <= 0) or (t >= 1) then
    exit;
  radius := BIG_LOGO * 0.45 + EaseOut(t) * reach;
  glLineWidth(2);
  SetColor(OVERLAY_MARK, 0.75 * Sqr(1 - t));
  glBegin(GL_LINE_LOOP);
  for i := 0 to SIDES - 1 do
    glVertex2f(x + Cos(i * 2 * Pi / SIDES) * radius, y + Sin(i * 2 * Pi / SIDES) * radius);
  glEnd;
  glLineWidth(1);
end;

// Sale en el centro sin herramientas, llegan, y va a su sitio en el panel.
procedure TStartIntro.DrawLogo(left, top: integer; vieww, viewh: integer);
const
  SIDES  = 72;
  TRAIL  = 4;          // copias tenues de las herramientas, que dejan estela
  TRAIL_STEP = 0.016;
var
  pop, move, alpha, size, x, y, glow, since, reach: double;
  pose: TToolPose;
  i: integer;
begin
  pop   := Phase(FTime, POP_AT, POP_LEN);
  move  := EaseInOut(Phase(FTime, MOVE_AT, MOVE_LEN));
  alpha := Min(1, pop * 3);
  if alpha <= 0 then
    exit;
  size := BIG_LOGO * (0.5 + 0.5 * EaseBack(pop));
  size := size + (FLogo.Right - FLogo.Left - size) * move;
  x    := vieww / 2 + (left + (FLogo.Left + FLogo.Right) / 2 - vieww / 2) * move;
  y    := viewh / 2 + (top + (FLogo.Top + FLogo.Bottom) / 2 - viewh / 2) * move;

  // el golpe del martillo lo empuja y lo ilumina
  since := FTime - HAMMER_HIT;
  glow  := 0.12;
  if since > 0 then
  begin
    x    := x + 9 * Exp(-9 * since) * Sin(28 * since) * (1 - Phase(since, 0, 0.6));
    y    := y + 5 * Exp(-9 * since) * Sin(28 * since) * (1 - Phase(since, 0, 0.6));
    glow := glow + 0.25 * Exp(-3 * since);
  end;
  glow := glow * EaseOut(pop) * (1 - move);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE);
  glBegin(GL_TRIANGLE_FAN);
  SetColor(OVERLAY_MARK, glow);
  glVertex2f(x, y);
  SetColor(OVERLAY_MARK, 0);
  for i := 0 to SIDES do
    glVertex2f(x + Cos(i * 2 * Pi / SIDES) * size * 1.25, y + Sin(i * 2 * Pi / SIDES) * size * 1.25);
  glEnd;
  DrawRing(x, y, HAMMER_HIT, 210);
  DrawRing(x, y, DRIVER_HIT, 110);

  glEnable(GL_TEXTURE_2D);
  glBindTexture(GL_TEXTURE_2D, FPieces);
  glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
  glPushMatrix;
  glTranslatef(x, y, 0);
  glScalef(size / UNITS, size / UNITS, 1);
  glTranslatef(-UNITS / 2, -UNITS / 2, 0);
  reach := vieww / 2 * UNITS / BIG_LOGO;

  // de abajo arriba, como en el logo: el brazo tapa la punta del mango, y el martillo, el brazo
  DrawPiece(piBox, alpha);
  if FTime < DRIVER_HIT + TRAIL * TRAIL_STEP then
    for i := TRAIL downto 1 do
    begin
      pose := DriverPose(FTime - i * TRAIL_STEP, reach);
      pose.alpha := pose.alpha * 0.25 * (1 - i / (TRAIL + 1));
      DrawDriver(pose);
    end;
  DrawDriver(DriverPose(FTime, reach));
  DrawPiece(piArm, alpha);
  if FTime < HAMMER_HIT then
    for i := TRAIL downto 1 do
    begin
      pose := HammerPose(FTime - i * TRAIL_STEP, reach);
      pose.alpha := pose.alpha * 0.25 * (1 - i / (TRAIL + 1));
      DrawHammer(pose);
    end;
  DrawHammer(HammerPose(FTime, reach));
  glPopMatrix;
  glDisable(GL_TEXTURE_2D);

  // al llegar pasa a ser el de la foto, que es el que dibuja Windows a ese tamano
  DrawPart(FLogo, left, top, Phase(FTime, MOVE_AT + MOVE_LEN, 0.12));
end;

// Un reflejo cruza el boton principal.
procedure TStartIntro.DrawShine(left, top: integer; viewh: integer);
const
  BAND = 70;
  SLANT = 24;
var
  t, x: double;
  area: TRect;
begin
  t := Phase(FTime, SHINE_AT, SHINE_LEN);
  if (t <= 0) or (t >= 1) then
    exit;
  area := FParts[FFirst];
  OffsetRect(area, left, top);
  x := area.Left - BAND - SLANT + (area.Right - area.Left + 2 * BAND + SLANT) * EaseInOut(t);
  glEnable(GL_SCISSOR_TEST);
  glScissor(area.Left, viewh - area.Bottom, area.Right - area.Left, area.Bottom - area.Top);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE);
  glBegin(GL_QUAD_STRIP);
  SetColor(OVERLAY_MARK, 0);
  glVertex2f(x + SLANT - BAND, area.Top);
  glVertex2f(x - BAND, area.Bottom);
  SetColor(OVERLAY_MARK, 0.28);
  glVertex2f(x + SLANT, area.Top);
  glVertex2f(x, area.Bottom);
  SetColor(OVERLAY_MARK, 0);
  glVertex2f(x + SLANT + BAND, area.Top);
  glVertex2f(x + BAND, area.Bottom);
  glEnd;
  glDisable(GL_SCISSOR_TEST);
end;

function TStartIntro.Draw(vieww, viewh: integer): boolean;
var
  corner: TPoint;
  open, half, middle, t: double;
  i: integer;
begin
  Result := False;
  if FRunning = False then
    exit;
  Tick;
  corner := IntroCorner(vieww, viewh, FW, FH);

  Begin2D(vieww, viewh);
  glClearColor(byte(OVERLAY_BACK) / 255, byte(OVERLAY_BACK shr 8) / 255, byte(OVERLAY_BACK shr 16) / 255, 1);
  glClear(GL_COLOR_BUFFER_BIT);
  DrawGrid(vieww, viewh);

  // el panel se abre desde su centro
  open := EaseOut(Phase(FTime, CARD_AT, CARD_LEN));
  if open > 0 then
  begin
    half   := FH / 2 * open;
    middle := corner.y + FH / 2;
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    SetColor(OVERLAY_LINE, Min(1, open * 2));
    Quad(corner.x, middle - half, FW, 2 * half, 0, 0, 0, 0);
    SetColor(OVERLAY_BACK, 1);
    Quad(corner.x + 1, middle - half + 1, FW - 2, Max(0, 2 * half - 2), 0, 0, 0, 0);
  end;

  // sus partes entran de una en una: las de la cabecera, de lado, y el resto, desde abajo
  for i := 0 to High(FParts) do
  begin
    t := EaseOut(Phase(FTime, PART_AT + i * PART_GAP, PART_LEN));
    if i < FFirst then
      DrawPart(FParts[i], corner.x - 18 * (1 - t), corner.y, t)
    else
      DrawPart(FParts[i], corner.x, corner.y + 20 * (1 - t), t);
  end;
  DrawShine(corner.x, corner.y, viewh);
  DrawLogo(corner.x, corner.y, vieww, viewh);
  End2D;
  Result := FTime < TOTAL;
end;

initialization
  Intro := TStartIntro.Create;

finalization
  Intro.Free;

end.
