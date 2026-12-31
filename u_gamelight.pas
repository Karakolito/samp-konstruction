{ La luz del juego: que la vista 3D tenga los colores que se veran dentro de el.

    opt_gamelight, opt_weather, opt_hour   se eligen en Editor Options
    PrepareGameLight(carpeta)   al empezar cada imagen; False si no se usa o falta el archivo
    BeginGameLight(z)           con la camara puesta y antes de dibujar modelos
    EndGameLight(ancho, alto)   despues de ellos; pone el filtro de color del clima

  Los numeros salen de data\timecyc.dat, que trae los colores de cada clima a ocho horas
  del dia, y las cuentas de gta_sa.exe (CTimeCycle, CEntity::SetupLighting, CPostEffects):

    con luz propia (colores de vertice)   propia + Amb
    sin ella, o con un color de SetObjectMaterial
                                          Amb + Amb_Obj x L + sol x L, con L = 0.05 + 0.95 x (Amb + suelo)
    toda la imagen                        x (RGB1 + RGB2) x exposicion

  GameInside(z) dice si ademas toca la regla de los interiores (SetPlayerInterior distinto
  de 0). Fuera, el juego no dibuja lo que tiene menos de ALPHA_CUT de opacidad; dentro si, y
  ademas tapa lo que se dibuja despues, detras queda el cielo. Es lo que pasa con el haz de luz
  de la lampara 945, que alli parece blanco, y con un cristal puesto con SetObjectMaterial en
  un modelo que el .ide no marca como transparente. El orden, segun las capturas: primero lo
  que se ve desde mas de 300, luego los objetos sin texturas cambiadas y despues los demas; al
  final, los modelos marcados como transparentes. Lo aplica drawfaint, en u_edit.

  La exposicion es la del ojo: hasta el doble cuanto mas oscuro es el sitio donde esta el
  jugador. RenderWareDFF es quien aplica la luz a cada pieza (GameLit). }
unit u_gamelight;

{$mode delphi}

interface

var
  GameFilter: array[0..2] of single; // el filtro de color de toda la imagen; tambien
  GameGlow: single;                  // y el brillo de los halos de las luces (u_lights)
  GameSky: array[0..2] of single;    // color del cielo, sin el filtro; lo pone BeginGameLight
  opt_gamelight: boolean = True;
  opt_weather: integer = 12;        // el mismo numero que SetWeather
  opt_hour: integer = 12;           // el mismo que SetWorldTime
  // La modificacion PRELIGHT FIX da luz propia a las paredes de SA-MP que vienen sin ella.
  opt_prelightfix: boolean = True;
  opt_inside: boolean = True;       // por encima de INSIDE_Z, como con SetPlayerInterior

function PrepareGameLight(const folder: string): boolean;
function GameInside(cameraz: single): boolean;
procedure BeginGameLight(cameraz: single);
procedure EndGameLight(w, h: integer);

// Si a esa hora los modelos usan sus colores de noche.
function GameNight: boolean;
function WeatherCount: integer;
function WeatherName(weather: integer): string;
// Luz propia (0 a 255) que PRELIGHT FIX da a un objeto, o 0.
function FixedLight(id: integer): byte;

implementation

uses
  Classes, SysUtils, Math, OpenGL12, RenderWareDFF;

const
  HOURS: array[0..8] of integer = (0, 5, 6, 7, 12, 19, 20, 22, 24);   // las de timecyc.dat
  // De donde viene el sol, a toda hora. El ejecutable parece decir (-0.5, -0.5), pero en
  // las capturas lo que mira hacia +X esta iluminado.
  SUN: array[0..3] of GLfloat = (0.5, 0.5, 0.7071, 0);

  INSIDE_Z = 900;        // los interiores estan mas arriba
  GROUND   = 0.4;        // luz del suelo, fuera y de dia; dentro, 0
  DARK     = 0.35;       // por debajo de esta luz, la exposicion sube
  GAIN     = 1.14;       // lo que falta para igualar las capturas del juego

type
  TColor3 = array[0..2] of single;   // de 0 a 1
  TMoment = record
    amb, ambobj, sky, filter1, filter2: TColor3;
    glow: single;
  end;

var
  table: array of array[0..7] of TMoment;
  names: TStringList;
  loadedfrom: string;     // carpeta de table

procedure Load(const folder: string);
var
  lines, parts: TStringList;
  format_: TFormatSettings;
  line, title: string;
  i, count: integer;
  moment: TMoment;

  function Color(at: integer): TColor3;
  var
    k: integer;
  begin
    for k := 0 to 2 do
      Result[k] := StrToFloatDef(parts[at + k], 0, format_) / 255;
  end;

  function Mean2(const a, b: TColor3): TColor3;
  var
    k: integer;
  begin
    for k := 0 to 2 do
      Result[k] := (a[k] + b[k]) / 2;
  end;

begin
  loadedfrom := folder;
  SetLength(table, 0);
  names.Clear;
  if FileExists(folder + '\data\timecyc.dat') = False then
    exit;
  format_ := DefaultFormatSettings;
  format_.DecimalSeparator := '.';
  title := '';
  count := 0;
  lines := TStringList.Create;
  parts := TStringList.Create;
  try
    try
      lines.LoadFromFile(folder + '\data\timecyc.dat');
    except
      on EStreamError do
        exit;   // lo tiene otro programa: se queda la luz de siempre
    end;
    parts.Delimiter := ' ';   // y los tabuladores
    for i := 0 to lines.Count - 1 do
    begin
      line := Trim(lines[i]);
      if Copy(line, 1, 8) = '////////' then
      begin
        while (line <> '') and (line[1] = '/') do
          Delete(line, 1, 1);
        title := Trim(line);
      end;
      if Pos('//', line) > 0 then
        line := Copy(line, 1, Pos('//', line) - 1);
      parts.DelimitedText := line;
      if parts.Count < 40 then
        continue;
      moment.amb     := Color(0);
      moment.ambobj  := Color(3);
      moment.sky     := Mean2(Color(9), Color(12));   // arriba y en el horizonte
      moment.glow    := StrToFloatDef(parts[23], 1, format_);
      moment.filter1 := Color(parts.Count - 10);   // desde el final: el juego trae una
      moment.filter2 := Color(parts.Count - 6);    // linea a la que le faltan numeros
      if count mod 8 = 0 then
      begin
        SetLength(table, Length(table) + 1);
        names.Add(title);
      end;
      table[High(table)][count mod 8] := moment;
      Inc(count);
    end;
    if count mod 8 <> 0 then   // a medias
      SetLength(table, Length(table) - 1);
  finally
    parts.Free;
    lines.Free;
  end;
end;

function PrepareGameLight(const folder: string): boolean;
begin
  if folder <> loadedfrom then
    Load(folder);
  Result := opt_gamelight and (Length(table) > 0);
end;

function GameInside(cameraz: single): boolean;
begin
  Result := opt_gamelight and opt_inside and (cameraz >= INSIDE_Z);
end;

function WeatherCount: integer;
begin
  Result := Length(table);
end;

function WeatherName(weather: integer): string;
begin
  Result := IntToStr(weather);
  if InRange(weather, 0, Length(table) - 1) then
    Result := Result + '  ' + StringReplace(names[weather], '_', ' ', [rfReplaceAll]);
end;

function GameNight: boolean;
begin
  Result := (opt_hour <= 6) or (opt_hour >= 21);
end;

function FixedLight(id: integer): byte;
const
  DAY   = 110;
  NIGHT = 25;
begin
  Result := 0;
  if opt_prelightfix and (id >= 19353) and (id <= 19457) then
    if GameNight then
      Result := NIGHT
    else
      Result := DAY;
end;

// Los colores del clima y la hora elegidos, entre las dos horas que trae el archivo.
function Now_: TMoment;
var
  i, k: integer;
  t: single;
  a, b: TMoment;
begin
  i := 0;
  while (i < 7) and (opt_hour >= HOURS[i + 1]) do
    Inc(i);
  t := (opt_hour - HOURS[i]) / (HOURS[i + 1] - HOURS[i]);
  a := table[EnsureRange(opt_weather, 0, High(table))][i];
  b := table[EnsureRange(opt_weather, 0, High(table))][(i + 1) mod 8];
  Result.glow := a.glow + (b.glow - a.glow) * t;
  for k := 0 to 2 do
  begin
    Result.amb[k]     := a.amb[k] + (b.amb[k] - a.amb[k]) * t;
    Result.ambobj[k]  := a.ambobj[k] + (b.ambobj[k] - a.ambobj[k]) * t;
    Result.sky[k]     := a.sky[k] + (b.sky[k] - a.sky[k]) * t;
    Result.filter1[k] := a.filter1[k] + (b.filter1[k] - a.filter1[k]) * t;
    Result.filter2[k] := a.filter2[k] + (b.filter2[k] - a.filter2[k]) * t;
  end;
end;

procedure Light(which: GLenum; const ambient, diffuse: array of GLfloat);
begin
  glLightfv(which, GL_AMBIENT, @ambient);
  glLightfv(which, GL_DIFFUSE, @diffuse);
  glLightfv(which, GL_SPECULAR, @NO_LIGHT);
end;

procedure BeginGameLight(cameraz: single);
const
  WHITE: array[0..3] of GLfloat = (1, 1, 1, 1);
var
  moment: TMoment;
  k: integer;
  ground_, level, seen: single;
  shade, sunlight: array[0..3] of GLfloat;
begin
  moment  := Now_;
  ground_ := 0;
  if (cameraz < INSIDE_Z) and (GameNight = False) then
    ground_ := GROUND;
  level := 0.05 + 0.95 * Min(1, Mean(moment.amb) + ground_);
  for k := 0 to 2 do
  begin
    GameAmbient[k] := moment.amb[k];
    GameSky[k]     := moment.sky[k];
    shade[k]       := moment.amb[k] + moment.ambobj[k] * level;
    sunlight[k]    := level;
  end;
  GameGlow       := moment.glow;
  GameAmbient[3] := 1;
  shade[3]       := 1;
  sunlight[3]    := 1;

  glEnable(GL_LIGHTING);
  glLightModelfv(GL_LIGHT_MODEL_AMBIENT, @NO_LIGHT);
  glLightModeli(GL_LIGHT_MODEL_TWO_SIDE, 0);
  glEnable(GL_COLOR_MATERIAL);
  glColorMaterial(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE);
  Light(GL_LIGHT0, WHITE, NO_LIGHT);        // la propia, tal cual
  Light(GAME_SHADE, shade, NO_LIGHT);       // las otras dos las enciende RenderWareDFF
  Light(GAME_SUN, NO_LIGHT, sunlight);
  glLightfv(GAME_SUN, GL_POSITION, @SUN);
  glEnable(GL_LIGHT0);
  glDisable(GL_LIGHT1);
  GameLit := True;

  seen := (Mean(moment.amb) + ground_) * (0.5 + 0.5 * Mean(moment.filter1)) + 0.5 * Mean(moment.filter2);
  for k := 0 to 2 do
    GameFilter[k] := (moment.filter1[k] + moment.filter2[k]) * GAIN * (2 - Min(seen, DARK) / DARK);
end;

// Multiplica lo dibujado por el filtro. Solo donde hay algo: el fondo del editor no es el
// cielo del juego y se queda como esta.
procedure EndGameLight(w, h: integer);
const
  DEFAULT_AMBIENT: array[0..3] of GLfloat = (0.2, 0.2, 0.2, 1);
begin
  GameLit := False;
  glLightModelfv(GL_LIGHT_MODEL_AMBIENT, @DEFAULT_AMBIENT);

  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glMatrixMode(GL_PROJECTION);
  glPushMatrix;
  glLoadIdentity;
  glMatrixMode(GL_MODELVIEW);
  glPushMatrix;
  glLoadIdentity;
  glViewport(0, 0, w, h);
  glDisable(GL_LIGHTING);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_TEXTURE_GEN_S);
  glDisable(GL_TEXTURE_GEN_T);
  glDisable(GL_ALPHA_TEST);
  glDisable(GL_CULL_FACE);
  glDisable(GL_FOG);
  glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
  glEnable(GL_DEPTH_TEST);
  glDepthFunc(GL_GREATER);
  glDepthMask(False);
  glEnable(GL_BLEND);
  glBlendFunc(GL_DST_COLOR, GL_SRC_COLOR);   // x 2: el filtro suele aclarar
  glColor4f(GameFilter[0] / 2, GameFilter[1] / 2, GameFilter[2] / 2, 1);
  glBegin(GL_QUADS);
  glVertex3f(-1, -1, 1);
  glVertex3f(1, -1, 1);
  glVertex3f(1, 1, 1);
  glVertex3f(-1, 1, 1);
  glEnd;
  glPopMatrix;
  glMatrixMode(GL_PROJECTION);
  glPopMatrix;
  glMatrixMode(GL_MODELVIEW);
  glPopAttrib;
end;

initialization
  names := TStringList.Create;

finalization
  names.Free;

end.
