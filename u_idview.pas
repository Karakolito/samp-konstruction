{ Que objeto hay en cada pixel de la vista 3D.

  La escena se dibuja una vez con un color por objeto, que no se llega a ver, y
  se guarda. Consultar un pixel es entonces inmediato. Vale lo que se ve: por los huecos
  de una textura se elige lo de detras, salvo en las de trama fina y los vidrios
  (TextureDense), que cuentan como solidos. Con Solid cuenta todo, hasta lo invisible.

  Uso:
    if IdView.Start then
    try
      dibujar la escena:  IdView.BeginScene;  IdView.SetObject(id);  IdView.EndScene;
    finally
      IdView.Stop;
    end;
    id := IdView.At(x, y);   // 0 si no hay nada

  Para un solo punto, IdView.StartAt(x, y) en vez de Start: dibuja y lee solo ese pixel.
  Entre Narrow(True) y Narrow(False) la proyeccion es la de ese pixel, para calcular con
  ella que objetos pueden verse en el. }
unit u_idview;

{$mode delphi}

interface

uses
  Windows, SysUtils, OpenGL12, VectorTypes;

type
  TIdView = class
  private
    FActive, FFailed: boolean;
    FProgram: GLuint;
    FColor: GLint;                // donde espera el color el sombreador
    FWidth, FHeight: integer;
    FPixels: array of longword;   // primera fila abajo
    FSingle: boolean;             // solo el pixel FX, FY
    FX, FY: integer;
    FClear: array[0..3] of single;
    FId: longword;
    FCut: boolean;
    FSolid: boolean;
    procedure SendObject;
    procedure Compile;
  public
    // False si la tarjeta grafica no admite sombreadores.
    function Start: boolean;
    function StartAt(x, y: integer): boolean;
    procedure Narrow(on_: boolean);
    procedure Stop;
    procedure BeginScene;
    procedure SetObject(id: longword);   // ipl en los 16 bits bajos, objeto en los altos
    // Si el modelo que viene se recorta por debajo de ALPHA_CUT.
    procedure SetCut(cut: boolean);
    procedure EndScene;
    function At(x, y: integer): longword;
    property Active: boolean read FActive;
    property Single_: boolean read FSingle;
    property Solid: boolean read FSolid write FSolid;
  end;

var
  IdView: TIdView;

// Sombreadores de color, tambien para u_groups. source debe tener un 'uniform vec4 id', que
// se cambia con SetFragmentColor. False si la tarjeta grafica no los admite.
function CompileFragment(source: PAnsiChar; out prog: GLuint; out color: GLint): boolean;
procedure UseFragment(prog: GLuint);   // 0: ninguno
procedure SetFragmentColor(where: GLint; r, g, b, a: single);

implementation

const
  GL_FRAGMENT_SHADER_ = $8B30;
  GL_LINK_STATUS_     = $8B82;
  GL_MULTISAMPLE_     = $809D;

type
  // OpenGL12.pas es anterior a los sombreadores: se piden aqui sus funciones.
  TCreateShader  = function(kind: GLenum): GLuint; stdcall;
  TShaderSource  = procedure(shader: GLuint; count: GLsizei; source: PPAnsiChar; len: PGLint); stdcall;
  TOneId         = procedure(id: GLuint); stdcall;
  TCreateProgram = function: GLuint; stdcall;
  TAttach        = procedure(prog, shader: GLuint); stdcall;
  TGetProgram    = procedure(prog: GLuint; name: GLenum; value: PGLint); stdcall;
  TGetUniform    = function(prog: GLuint; name: PAnsiChar): GLint; stdcall;
  TUniform4f     = procedure(where: GLint; a, b, c, d: single); stdcall;

var
  useprogram: TOneId;
  uniform4f: TUniform4f;

procedure UseFragment(prog: GLuint);
begin
  useprogram(prog);
end;

procedure SetFragmentColor(where: GLint; r, g, b, a: single);
begin
  uniform4f(where, r, g, b, a);
end;

procedure TIdView.Compile;
const
  // La transparencia, como al dibujar: GL_ALPHA_TEST descarta los huecos. En
  // gl_TextureEnvColor dice RenderWareDFF si la textura es de trama fina, sin y con
  // recorte. id.a: 0 sin recorte, 1 con el, 2 todo solido.
  SOURCE: PAnsiChar = 'uniform vec4 id; uniform sampler2D tex; void main() { ' +
    'float a = texture2D(tex, gl_TexCoord[0].st).a * gl_Color.a; ' +
    'float dense = id.a > 0.5 ? gl_TextureEnvColor[0].g : gl_TextureEnvColor[0].r; ' +
    'if (id.a > 1.5 || (dense > 0.5 && gl_Color.a > 0.03)) a = 1.0; ' +
    'gl_FragColor = vec4(id.rgb, a); }';
begin
  FFailed := CompileFragment(SOURCE, FProgram, FColor) = False;
end;

function CompileFragment(source: PAnsiChar; out prog: GLuint; out color: GLint): boolean;
var
  createshader: TCreateShader;
  shadersource: TShaderSource;
  compileshader, linkprogram: TOneId;
  createprogram: TCreateProgram;
  attach: TAttach;
  getprogram: TGetProgram;
  getuniform: TGetUniform;
  shader: GLuint;
  linked: GLint;
begin
  Result := False;
  prog   := 0;
  createshader  := wglGetProcAddress('glCreateShader');
  shadersource  := wglGetProcAddress('glShaderSource');
  compileshader := wglGetProcAddress('glCompileShader');
  createprogram := wglGetProcAddress('glCreateProgram');
  attach        := wglGetProcAddress('glAttachShader');
  linkprogram   := wglGetProcAddress('glLinkProgram');
  getprogram    := wglGetProcAddress('glGetProgramiv');
  getuniform    := wglGetProcAddress('glGetUniformLocation');
  useprogram    := wglGetProcAddress('glUseProgram');
  uniform4f     := wglGetProcAddress('glUniform4f');
  if not (Assigned(createshader) and Assigned(shadersource) and Assigned(compileshader) and
    Assigned(createprogram) and Assigned(attach) and Assigned(linkprogram) and
    Assigned(getprogram) and Assigned(getuniform) and Assigned(useprogram) and Assigned(uniform4f)) then
    exit;

  shader := createshader(GL_FRAGMENT_SHADER_);
  shadersource(shader, 1, @source, nil);
  compileshader(shader);
  prog := createprogram();
  attach(prog, shader);
  linkprogram(prog);
  linked := 0;
  getprogram(prog, GL_LINK_STATUS_, @linked);
  color  := getuniform(prog, 'id');
  Result := (linked <> 0) and (color >= 0);
end;

function TIdView.Start: boolean;
begin
  if (FProgram = 0) and (FFailed = False) then
    Compile;
  FActive := not FFailed;
  FSingle := False;
  Result  := FActive;
end;

function TIdView.StartAt(x, y: integer): boolean;
begin
  Result  := Start;
  FSingle := True;
  FX      := x;
  FY      := y;
end;

procedure TIdView.Narrow(on_: boolean);
var
  view: TVector4i;
  whole: array[0..15] of single;
begin
  glMatrixMode(GL_PROJECTION);
  if on_ then
  begin
    glGetIntegerv(GL_VIEWPORT, @view);
    glGetFloatv(GL_PROJECTION_MATRIX, @whole);
    glPushMatrix;
    glLoadIdentity;
    gluPickMatrix(view[0] + FX + 0.5, view[1] + view[3] - FY - 0.5, 1, 1, view);
    glMultMatrixf(@whole);
  end
  else
    glPopMatrix;
  glMatrixMode(GL_MODELVIEW);
end;

procedure TIdView.Stop;
begin
  FActive := False;
end;

procedure TIdView.BeginScene;
var
  view: array[0..3] of GLint;
begin
  if FSingle then
  begin
    glGetIntegerv(GL_VIEWPORT, @view);
    glScissor(view[0] + FX, view[1] + view[3] - 1 - FY, 1, 1);
    glEnable(GL_SCISSOR_TEST);
  end;
  glGetFloatv(GL_COLOR_CLEAR_VALUE, @FClear);
  glClearColor(0, 0, 0, 0);
  glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);
  // nada que mezcle los colores de dos objetos. Los modelos activan GL_BLEND al dibujarse;
  // con GL_COLOR_LOGIC_OP no tiene efecto
  glDisable(GL_BLEND);
  glEnable(GL_COLOR_LOGIC_OP);
  glLogicOp(GL_COPY);
  glDisable(GL_DITHER);
  glDisable(GL_MULTISAMPLE_);
  useprogram(FProgram);
  SetObject(0);
end;

procedure TIdView.SetObject(id: longword);
begin
  FId := id;
  SendObject;
end;

procedure TIdView.SetCut(cut: boolean);
begin
  FCut := cut;
  SendObject;
end;

procedure TIdView.SendObject;
var
  mode: single;
begin
  mode := ord(FCut);
  if FSolid then
    mode := 2;
  uniform4f(FColor, (FId and $FF) / 255, ((FId shr 16) and $FF) / 255, (FId shr 24) / 255, mode);
end;

procedure TIdView.EndScene;
var
  view: array[0..3] of GLint;
begin
  useprogram(0);
  glDisable(GL_SCISSOR_TEST);
  glDisable(GL_COLOR_LOGIC_OP);
  glEnable(GL_DITHER);
  glEnable(GL_MULTISAMPLE_);
  glClearColor(FClear[0], FClear[1], FClear[2], FClear[3]);

  glGetIntegerv(GL_VIEWPORT, @view);
  if FSingle then
  begin
    SetLength(FPixels, 1);
    glReadPixels(view[0] + FX, view[1] + view[3] - 1 - FY, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, @FPixels[0]);
    exit;
  end;
  FWidth  := view[2];
  FHeight := view[3];
  SetLength(FPixels, FWidth * FHeight);
  if Length(FPixels) > 0 then
    glReadPixels(view[0], view[1], FWidth, FHeight, GL_RGBA, GL_UNSIGNED_BYTE, @FPixels[0]);
end;

function TIdView.At(x, y: integer): longword;
var
  color: longword;
begin
  Result := 0;
  if FSingle then
  begin
    if (x = FX) and (y = FY) and (Length(FPixels) = 1) then
      Result := (FPixels[0] and $FF) or ((FPixels[0] and $FFFF00) shl 8);
    exit;
  end;
  if (x < 0) or (y < 0) or (x >= FWidth) or (y >= FHeight) then
    exit;
  color  := FPixels[(FHeight - 1 - y) * FWidth + x];
  Result := (color and $FF) or ((color and $FFFF00) shl 8);
end;

initialization
  IdView := TIdView.Create;

finalization
  IdView.Free;

end.
