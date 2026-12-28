{ Particulas y objetos animados en la vista 3D.

  Las particulas se leen de models\effects.fxp, con las texturas de effectsPC.txd,
  y se simulan como en el juego; el viento, la refraccion del calor y el choque con
  el suelo no se tienen en cuenta. Los efectos de una sola vez, como una explosion,
  se repiten para poder verlos.

  En cada imagen, desde glDraw:
    Effects.BeginFrame(carpeta del juego);
    Effects.Animate(modelo, id);                 antes de dibujar cada objeto
    Effects.Place(ipl, item, modelo, matriz);    si tiene emisores
    Effects.Draw;                                al final, lo transparente
  Effects.Stop(modelo) lo devuelve a su posicion de reposo y Effects.Clear quita
  las particulas.

  Los objetos de SA-MP que solo son un efecto se eligen por sus particulas: DrawPick,
  al dibujar para IdView. Spot dice donde salen, que no es donde esta el objeto. }
unit u_effects;

{$mode delphi}

interface

uses
  Classes, SysUtils, Math, OpenGL12, VectorTypes, RenderWareDFF, rwtxd, u_modelanim, u_Objects;

type
  // Datos de un emisor que cambian con el tiempo, con su nombre en el .fxp.
  TCurveKind = (ckRate, ckSpeed, ckSpeedBias, ckDirX, ckDirY, ckDirZ, ckLife, ckLifeBias, ckAngleMin, ckAngleMax,
    ckRotMin, ckRotMax, ckRadius, ckMinX, ckMaxX, ckMinY, ckMaxY, ckMinZ, ckMaxZ, ckPosX, ckPosY, ckPosZ,
    ckForceX, ckForceY, ckForceZ, ckFriction, ckNoise, ckSizeX, ckSizeY, ckSizeBiasX, ckSizeBiasY,
    ckRed, ckGreen, ckBlue, ckAlpha, ckMinCW, ckMaxCW, ckMinCCW, ckMaxCCW, ckTop, ckBottom, ckLeft, ckRight,
    ckAlignX, ckAlignY, ckAlignZ, ckTrail, ckFlatRX, ckFlatRY, ckFlatRZ, ckFlatUX, ckFlatUY, ckFlatUZ,
    ckPointX, ckPointY, ckPointZ, ckPointForce, ckTexture);

  TCurve = array of record
    time, value: single;
  end;

  TFxPrim = class
    Matrix: TMatrix4f;
    Textures: array[0..1] of string;
    Glow: boolean;            // se suma a lo que hay detras
    Hidden: boolean;          // solo deforma la imagen: no se dibuja
    Aligned, Flat: boolean;   // orientado segun su movimiento; tumbado
    Curves: array[TCurveKind] of TCurve;
    function At(kind: TCurveKind; time, default_: single): single;
  end;

  TFxSystem = class
    Name: string;
    Length_, CullDist: single;
    Once: boolean;
    Prims: array of TFxPrim;
    destructor Destroy; override;
  end;

  TParticle = record
    pos, vel: TVector3f;
    age, life, rot, rotspeed, sizex, sizey: single;
  end;

  TEffect = class
    System_: TFxSystem;
    Ipl, Item, Emitter: integer;
    Ghost: boolean;           // de una vista previa; Ipl e Item no valen
    Inst: TINST;
    Model: integer;           // ID que tenia el objeto
    Matrix: TMatrix4f;
    Time, Distance: single;
    Particles: array of record
      list: array of TParticle;
      count: integer;
      pending: single;        // fraccion de la particula siguiente
    end;
    // Lejos, borrado o cambiado por otro objeto. Actualiza Distance.
    function OutOfSight: boolean;
    procedure Emit(prim: integer; seconds: single);
    procedure Update(seconds: single);
    // La que toca ahora, o 0.
    function TextureOf(prim: integer; textures: Ttxdloader): GLuint;
    // Con pick dibuja solo la zona que cuenta para elegirlo con el raton.
    procedure Draw(prim: integer; const right, up, eye: TVector3f; pick: boolean = False);
  end;

  TSkipId = function(id: longword): boolean;

  TEffects = class
  private
    FSystems: TStringList;    // nombre -> TFxSystem
    FAnims: TStringList;      // ID -> TFrameAnim, o nil
    FActive: TList;
    FTextures: Ttxdloader;
    FSeconds: double;
    FTick: QWord;
    FFrame: longword;
    FStep: single;
    FGameDir: string;
    procedure Load;
    procedure ParseSystems(lines: TStrings);
    function FrameAnim(id: integer): TFrameAnim;
  public
    constructor Create;
    destructor Destroy; override;
    procedure BeginFrame(const gamedir: string);
    procedure Animate(model: TDffLoader; id: integer);
    procedure Stop(model: TDffLoader);
    // ghost: objeto que no esta en el mapa, de una vista previa. Deja de verse al marcarlo
    // como borrado, y no se puede liberar mientras el editor siga abierto.
    procedure Place(ipl, item: integer; model: TDffLoader; const matrix: TMatrix4f; ghost: TINST = nil);
    procedure Draw;
    // skip: objetos que no cuentan, como MakeLong(ipl, item)
    procedure DrawPick(skip: TSkipId);
    // Donde salen las particulas de un objeto que solo es un efecto.
    function Spot(inst: TINST; out place: TVector3f): boolean;
    procedure Clear;
  end;

var
  Effects: TEffects;

// Si el objeto es de los de SA-MP que solo son un efecto.
function OnlyEffect(id: integer): boolean;

// Cubo pequeno para poder elegirlos con el raton.
procedure DrawPickCube;

implementation

uses
  u_edit, u_objfinder, u_idview;

const
  MAX_EFFECTS   = 48;
  MAX_PARTICLES = 400;     // por emisor
  MIN_VIEW      = 100;     // se ven al menos hasta esta distancia, aunque en el juego sea menos
  WARM_UP       = 60;      // segundos de humo ya salido al aparecer
  REPLAY        = 1;       // pausa antes de repetir un efecto de una sola vez

  CURVE_NAMES: array[TCurveKind] of string = ('EMRATE.RATE', 'EMSPEED.SPEED', 'EMSPEED.BIAS', 'EMDIR.DIRX', 'EMDIR.DIRY',
    'EMDIR.DIRZ', 'EMLIFE.LIFE', 'EMLIFE.BIAS', 'EMANGLE.MIN', 'EMANGLE.MAX', 'EMROTATION.ANGLEMIN', 'EMROTATION.ANGLEMAX',
    'EMSIZE.RADIUS', 'EMSIZE.SIZEMINX', 'EMSIZE.SIZEMAXX', 'EMSIZE.SIZEMINY', 'EMSIZE.SIZEMAXY', 'EMSIZE.SIZEMINZ',
    'EMSIZE.SIZEMAXZ', 'EMPOS.X', 'EMPOS.Y', 'EMPOS.Z', 'FORCE.FORCEX', 'FORCE.FORCEY', 'FORCE.FORCEZ', 'FRICTION.FRICTION',
    'NOISE.NOISE', 'SIZE.SIZEX', 'SIZE.SIZEY', 'SIZE.SIZEXBIAS', 'SIZE.SIZEYBIAS', 'COLOUR.RED', 'COLOUR.GREEN',
    'COLOUR.BLUE', 'COLOUR.ALPHA', 'ROTSPEED.MINCW', 'ROTSPEED.MAXCW', 'ROTSPEED.MINCCW', 'ROTSPEED.MAXCCW',
    'SPRITERECT.TOP', 'SPRITERECT.BOTTOM', 'SPRITERECT.LEFT', 'SPRITERECT.RIGHT', 'DIR.X', 'DIR.Y', 'DIR.Z',
    'TRAIL.TRAILTIME', 'FLAT.RX', 'FLAT.RY', 'FLAT.RZ', 'FLAT.UX', 'FLAT.UY', 'FLAT.UZ', 'ATTRACTPT.POSX',
    'ATTRACTPT.POSY', 'ATTRACTPT.POSZ', 'ATTRACTPT.FORCE', 'ANIMTEX.TEXID');

{ ---- Vectores ---- }

function Vec(x, y, z: single): TVector3f;
begin
  Result[0] := x;
  Result[1] := y;
  Result[2] := z;
end;

function Rotated(const m: TMatrix4f; const v: TVector3f): TVector3f;
var
  i: integer;
begin
  for i := 0 to 2 do
    Result[i] := v[0] * m[0][i] + v[1] * m[1][i] + v[2] * m[2][i];
end;

function Moved(const m: TMatrix4f; const v: TVector3f): TVector3f;
var
  i: integer;
begin
  Result := Rotated(m, v);
  for i := 0 to 2 do
    Result[i] := Result[i] + m[3][i];
end;

function Cross(const a, b: TVector3f): TVector3f;
begin
  Result[0] := a[1] * b[2] - a[2] * b[1];
  Result[1] := a[2] * b[0] - a[0] * b[2];
  Result[2] := a[0] * b[1] - a[1] * b[0];
end;

function LengthOf(const v: TVector3f): single;
begin
  Result := Sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
end;

function Unit_(const v, default_: TVector3f): TVector3f;
var
  n: single;
begin
  n := LengthOf(v);
  if n < 0.00001 then
    exit(default_);
  Result := Vec(v[0] / n, v[1] / n, v[2] / n);
end;

function Between(a, b: single): single;
begin
  Result := a + (b - a) * Random;
end;

{ ---- TFxPrim y TFxSystem ---- }

function TFxPrim.At(kind: TCurveKind; time, default_: single): single;
var
  i, last: integer;
begin
  last := High(Curves[kind]);
  if last < 0 then
    exit(default_);
  if (last = 0) or (time <= Curves[kind][0].time) then
    exit(Curves[kind][0].value);
  for i := 1 to last do
    if time < Curves[kind][i].time then
      exit(Curves[kind][i - 1].value + (Curves[kind][i].value - Curves[kind][i - 1].value) *
        (time - Curves[kind][i - 1].time) / (Curves[kind][i].time - Curves[kind][i - 1].time));
  Result := Curves[kind][last].value;
end;

destructor TFxSystem.Destroy;
var
  i: integer;
begin
  for i := 0 to High(Prims) do
    Prims[i].Free;
  inherited;
end;

{ ---- TEffect ---- }

function TEffect.OutOfSight: boolean;
begin
  Result := (Ghost = False) and ((Ipl > High(city.IPL)) or (Item > High(city.IPL[Ipl].InstObjects)) or
    (city.IPL[Ipl].InstObjects[Item] <> Inst));
  Result := Result or Inst.deleted or Inst.unseen or Inst.replaced or (Inst.id <> Model);
  if Result then
    exit;
  Distance := LengthOf(Vec(Matrix[3][0] - CenX, Matrix[3][1] - CenY, Matrix[3][2] - CenZ));
  Result   := Distance > Max(MIN_VIEW, System_.CullDist);
end;

procedure TEffect.Emit(prim: integer; seconds: single);
var
  p: TFxPrim;
  n: integer;
  angle, turn, speed, r: single;
  dir, side, other, offset: TVector3f;
  world: TMatrix4f;
  part: TParticle;
  i: integer;
begin
  p := System_.Prims[prim];
  with Particles[prim] do
  begin
    pending := pending + p.At(ckRate, Time, 0) * seconds;
    if pending < 1 then
      exit;
    world := Combine(Matrix, p.Matrix);
    for n := 1 to Min(Trunc(pending), MAX_PARTICLES - count) do
    begin
      FillChar(part, SizeOf(part), 0);
      part.life := p.At(ckLife, Time, 1) + p.At(ckLifeBias, Time, 0) * Between(-1, 1);
      if part.life <= 0 then
        continue;

      // direccion dentro de un cono alrededor de la del emisor
      dir   := Unit_(Vec(p.At(ckDirX, Time, 0), p.At(ckDirY, Time, 0), p.At(ckDirZ, Time, 1)), Vec(0, 0, 1));
      side  := Unit_(Cross(dir, Vec(1, 0, 0)), Vec(0, 1, 0));
      other := Cross(dir, side);
      angle := DegToRad(Between(p.At(ckAngleMin, Time, 0), p.At(ckAngleMax, Time, 0)));
      turn  := Random * 2 * Pi;
      for i := 0 to 2 do
        part.vel[i] := dir[i] * Cos(angle) + (side[i] * Cos(turn) + other[i] * Sin(turn)) * Sin(angle);
      speed    := p.At(ckSpeed, Time, 0) + p.At(ckSpeedBias, Time, 0) * Between(-1, 1);
      part.vel := Rotated(world, part.vel);
      for i := 0 to 2 do
        part.vel[i] := part.vel[i] * speed;

      offset := Vec(p.At(ckPosX, Time, 0) + Between(p.At(ckMinX, Time, 0), p.At(ckMaxX, Time, 0)),
        p.At(ckPosY, Time, 0) + Between(p.At(ckMinY, Time, 0), p.At(ckMaxY, Time, 0)),
        p.At(ckPosZ, Time, 0) + Between(p.At(ckMinZ, Time, 0), p.At(ckMaxZ, Time, 0)));
      r := p.At(ckRadius, Time, 0) * Random;
      if r > 0 then
      begin
        dir := Unit_(Vec(Between(-1, 1), Between(-1, 1), Between(-1, 1)), Vec(0, 0, 1));
        for i := 0 to 2 do
          offset[i] := offset[i] + dir[i] * r;
      end;
      part.pos := Moved(world, offset);

      part.rot := Between(p.At(ckRotMin, Time, 0), p.At(ckRotMax, Time, 0));
      if Random(2) = 0 then
        part.rotspeed := Between(p.At(ckMinCW, 0, 0), p.At(ckMaxCW, 0, 0))
      else
        part.rotspeed := -Between(p.At(ckMinCCW, 0, 0), p.At(ckMaxCCW, 0, 0));
      part.sizex := Between(-1, 1);
      part.sizey := part.sizex;
      part.age   := Random * seconds;   // repartidas dentro del paso

      if count = Length(list) then
        SetLength(list, count * 2 + 16);
      list[count] := part;
      Inc(count);
    end;
    pending := Frac(pending);
  end;
end;

procedure TEffect.Update(seconds: single);
var
  k, i, c, alive: integer;
  p: TFxPrim;
  t, drag, noise, pull: single;
  force, point, towards: TVector3f;
begin
  Time  := Time + seconds;
  alive := 0;
  for k := 0 to High(Particles) do
  begin
    p := System_.Prims[k];
    if p.Hidden then
      continue;
    with Particles[k] do
    begin
      i := 0;
      while i < count do
      begin
        list[i].age := list[i].age + seconds;
        if list[i].age >= list[i].life then
        begin
          Dec(count);
          list[i] := list[count];
          continue;
        end;
        t     := list[i].age / list[i].life;
        force := Vec(p.At(ckForceX, t, 0), p.At(ckForceY, t, 0), p.At(ckForceZ, t, 0));
        drag  := p.At(ckFriction, t, 1);
        if drag < 1 then
          drag := Power(Max(drag, 0.001), seconds * 50);   // el juego la aplica 50 veces por segundo
        noise := p.At(ckNoise, t, 0);
        pull  := p.At(ckPointForce, t, 0);
        if pull <> 0 then
        begin
          point := Moved(Matrix, Vec(p.At(ckPointX, t, 0), p.At(ckPointY, t, 0), p.At(ckPointZ, t, 0)));
          for c := 0 to 2 do
            towards[c] := point[c] - list[i].pos[c];
          towards := Unit_(towards, Vec(0, 0, 0));
          for c := 0 to 2 do
            force[c] := force[c] + towards[c] * pull;
        end;
        for c := 0 to 2 do
        begin
          list[i].vel[c] := (list[i].vel[c] + (force[c] + Between(-noise, noise)) * seconds) * drag;
          list[i].pos[c] := list[i].pos[c] + list[i].vel[c] * seconds;
        end;
        list[i].rot := list[i].rot + list[i].rotspeed * seconds;
        Inc(i);
      end;
      if (System_.Once = False) or (Time <= System_.Length_) then
        Emit(k, seconds);
      Inc(alive, count);
    end;
  end;

  if System_.Once then
  begin
    if (alive = 0) and (Time > System_.Length_ + REPLAY) then
      Time := 0;
  end
  else if (System_.Length_ > 0) and (Time > System_.Length_) then
    Time := Time - Int(Time / System_.Length_) * System_.Length_;
end;

procedure TEffect.Draw(prim: integer; const right, up, eye: TVector3f; pick: boolean);
const
  GLOW_SIZE = 0.7;   // las que suman luz no llevan su forma en la transparencia
var
  p: TFxPrim;
  i, c: integer;
  t, w, h, s, co, angle: single;
  r, u, x, y, towards: TVector3f;
  left_, right_, top_, bottom_: single;

  procedure Corner(a, b, texu, texv: single);
  begin
    glTexCoord2f(texu, texv);
    glVertex3f(Particles[prim].list[i].pos[0] + x[0] * a + y[0] * b, Particles[prim].list[i].pos[1] + x[1] * a + y[1] * b,
      Particles[prim].list[i].pos[2] + x[2] * a + y[2] * b);
  end;

begin
  p := System_.Prims[prim];
  glBegin(GL_QUADS);
  for i := 0 to Particles[prim].count - 1 do
    with Particles[prim].list[i] do
    begin
      t := EnsureRange(age / life, 0, 1);
      w := p.At(ckSizeX, t, 1) + p.At(ckSizeBiasX, t, 0) * sizex;
      h := p.At(ckSizeY, t, 1) + p.At(ckSizeBiasY, t, 0) * sizey;
      if pick then
      begin
        for c := 0 to 2 do
          towards[c] := eye[c] - pos[c];
        // con la camara dentro del humo taparia todo lo demas
        if LengthOf(towards) < Max(Abs(w), Abs(h)) then
          continue;
        if p.Glow then
        begin
          w := w * GLOW_SIZE;
          h := h * GLOW_SIZE;
        end;
      end;
      r := right;
      u := up;
      if p.Flat then
      begin
        r := Rotated(Matrix, Vec(p.At(ckFlatRX, t, 1), p.At(ckFlatRY, t, 0), p.At(ckFlatRZ, t, 0)));
        u := Rotated(Matrix, Vec(p.At(ckFlatUX, t, 0), p.At(ckFlatUY, t, 1), p.At(ckFlatUZ, t, 0)));
      end
      else if p.Aligned then
      begin
        // sin direccion propia, la de su movimiento
        u := Unit_(Rotated(Matrix, Vec(p.At(ckAlignX, t, 0), p.At(ckAlignY, t, 0), p.At(ckAlignZ, t, 0))), Unit_(vel, up));
        for c := 0 to 2 do
          towards[c] := eye[c] - pos[c];
        r := Unit_(Cross(u, towards), right);
        h := h + LengthOf(vel) * p.At(ckTrail, t, 0) / 1000;
      end;

      angle := 0;
      if p.Aligned = False then
        angle := DegToRad(rot);
      s  := Sin(angle);
      co := Cos(angle);
      for c := 0 to 2 do
      begin
        x[c] := r[c] * co + u[c] * s;
        y[c] := u[c] * co - r[c] * s;
      end;
      left_   := -p.At(ckLeft, t, 0.5) * w;
      right_  := -p.At(ckRight, t, -0.5) * w;
      top_    := p.At(ckTop, t, 0.5) * h;
      bottom_ := p.At(ckBottom, t, -0.5) * h;

      glColor4f(p.At(ckRed, t, 255) / 255, p.At(ckGreen, t, 255) / 255, p.At(ckBlue, t, 255) / 255, p.At(ckAlpha, t, 255) / 255);
      Corner(left_, top_, 0, 0);
      Corner(left_, bottom_, 0, 1);
      Corner(right_, bottom_, 1, 1);
      Corner(right_, top_, 1, 0);
    end;
  glEnd;
end;

function TEffect.TextureOf(prim: integer; textures: Ttxdloader): GLuint;
var
  p: TFxPrim;
begin
  p      := System_.Prims[prim];
  Result := textures.findglid(p.Textures[Ord((p.At(ckTexture, Time, 1) >= 1.5) and (p.Textures[1] <> 'NULL'))]);
end;

{ ---- TEffects ---- }

constructor TEffects.Create;
begin
  FActive := TList.Create;
  FAnims  := TStringList.Create;
  FAnims.Sorted      := True;
  FAnims.OwnsObjects := True;
end;

destructor TEffects.Destroy;
begin
  Clear;
  FActive.Free;
  FAnims.Free;
  FSystems.Free;
  FTextures.Free;
  inherited;
end;

// La primera vez que un objeto tiene particulas.
procedure TEffects.Load;
var
  lines: TStringList;
begin
  FSystems := TStringList.Create;
  FSystems.CaseSensitive := False;
  FSystems.Duplicates    := dupIgnore;
  FSystems.Sorted        := True;
  FSystems.OwnsObjects   := True;
  FTextures := Ttxdloader.Create;
  lines     := TStringList.Create;
  try
    try
      lines.LoadFromFile(FGameDir + '\models\effects.fxp');
      ParseSystems(lines);
      FTextures.loadfromfile(FGameDir + '\models\effectspc.txd');
    except
      on e: Exception do
        GtaEditor.logger.Lines.Add('particles: ' + e.Message);   // sin ellas, lo demas sigue igual
    end;
  finally
    lines.Free;
  end;
end;

procedure TEffects.ParseSystems(lines: TStrings);
var
  i, k, p: integer;
  key, value, info, channel: string;
  sys: TFxSystem;
  prim: TFxPrim;
  fmt: TFormatSettings;
  curve, c: TCurveKind;
  known: boolean;
  time: single;
  parts: TStringList;

  function Number: single;
  begin
    Result := StrToFloatDef(value, 0, fmt);
  end;

begin
  fmt := DefaultFormatSettings;
  fmt.DecimalSeparator := '.';
  sys    := nil;
  prim   := nil;
  known  := False;
  curve  := ckRate;
  time   := 0;
  parts  := TStringList.Create;
  try
    parts.Delimiter := ' ';
    for i := 0 to lines.Count - 1 do
    begin
      p := Pos(':', lines[i]);
      if p = 0 then
        continue;
      key   := Copy(lines[i], 1, p - 1);
      value := Trim(Copy(lines[i], p + 1, MaxInt));

      if key = 'FX_SYSTEM_DATA' then
      begin
        sys  := TFxSystem.Create;
        prim := nil;
      end
      else if sys = nil then
        continue
      else if key = 'FX_PRIM_BASE_DATA' then
      begin
        prim  := TFxPrim.Create;
        known := False;
        info  := '';
        SetLength(sys.Prims, Length(sys.Prims) + 1);
        sys.Prims[High(sys.Prims)] := prim;
      end
      else if prim = nil then
      begin
        if (key = 'NAME') and (sys.Name = '') then
        begin
          sys.Name := value;
          if FSystems.IndexOf(value) >= 0 then   // repetido: vale el primero
            sys.Name := value + '*' + IntToStr(i);
          FSystems.AddObject(sys.Name, sys);
        end
        else if (key = 'LENGTH') and (sys.Length_ = 0) then
          sys.Length_ := Number
        else if key = 'PLAYMODE' then
          sys.Once := value = '0'
        else if key = 'CULLDIST' then
          sys.CullDist := Number;
      end
      else if Pos('FX_INFO_', key) = 1 then
      begin
        info  := Copy(key, 9, Length(key) - 13);   // sin _DATA
        known := False;
        if info = 'COLOURBRIGHT' then
          info := 'COLOUR';
        prim.Hidden  := prim.Hidden or (info = 'HEATHAZE');
        prim.Aligned := prim.Aligned or (info = 'DIR') or (info = 'TRAIL');
        prim.Flat    := prim.Flat or (info = 'FLAT');
      end
      else if key = 'MATRIX' then
      begin
        parts.DelimitedText := value;
        FillChar(prim.Matrix, SizeOf(prim.Matrix), 0);
        prim.Matrix[3][3] := 1;
        for k := 0 to Min(11, parts.Count - 1) do
          prim.Matrix[k div 3][k mod 3] := StrToFloatDef(parts[k], 0, fmt);
      end
      else if key = 'TEXTURE' then
        prim.Textures[0] := value
      else if key = 'TEXTURE2' then
        prim.Textures[1] := value
      else if key = 'DSTBLENDID' then
        prim.Glow := value = '1'
      else if key = 'TIME' then
        time := Number
      else if key = 'VAL' then
      begin
        if known then
        begin
          SetLength(prim.Curves[curve], Length(prim.Curves[curve]) + 1);
          prim.Curves[curve][High(prim.Curves[curve])].time  := time;
          prim.Curves[curve][High(prim.Curves[curve])].value := Number;
        end;
      end
      else if (value = '') and (Pos('FX_', key) <> 1) then
      begin
        channel := info + '.' + key;
        known   := False;
        for c := Low(TCurveKind) to High(TCurveKind) do
          if CURVE_NAMES[c] = channel then
          begin
            curve := c;
            known := Length(prim.Curves[c]) = 0;
          end;
      end;
    end;
  finally
    parts.Free;
  end;
end;

procedure TEffects.BeginFrame(const gamedir: string);
var
  now_: QWord;
begin
  FGameDir := gamedir;
  now_     := GetTickCount64;
  if FTick = 0 then
    FTick := now_;
  FStep    := Min(0.1, (now_ - FTick) / 1000);   // tras una pausa no da un salto
  FTick    := now_;
  FSeconds := FSeconds + FStep;
  Inc(FFrame);
end;

// La animacion de piezas de un objeto de la seccion "anim" de los .ide, o nil.
function TEffects.FrameAnim(id: integer): TFrameAnim;
var
  i, img, index: integer;
  obj: Pobjs;
  ms: TMemoryStream;
begin
  Result := nil;
  i := FAnims.IndexOf(IntToStr(id));
  if i >= 0 then
    exit(TFrameAnim(FAnims.Objects[i]));
  obj := FindIDE(id, False);
  if (obj <> nil) and (obj.AnimFile <> '') then
    for img := 0 to High(city.imglist) do
      if (Result = nil) and (city.imgfile[img] <> '') and (city.imglist[img] <> nil) then
      begin
        index := city.imglist[img].IndexOf(obj.AnimFile + '.ifp');
        if index < 0 then
          continue;
        ms := ReadImgFile(img, index);
        try
          try
            Result := TFrameAnim.Create(ms, obj.ModelName);
          except
            on e: Exception do
              GtaEditor.logger.Lines.Add(obj.AnimFile + '.ifp: ' + e.Message);
          end;
        finally
          ms.Free;
        end;
      end;
  FAnims.AddObject(IntToStr(id), Result);
end;

procedure TEffects.Animate(model: TDffLoader; id: integer);
begin
  if model.PoseFrame = FFrame then
    exit;
  model.PoseFrame := FFrame;
  model.SetPose(FrameAnim(id), FSeconds);
end;

procedure TEffects.Stop(model: TDffLoader);
begin
  model.Moving := False;
end;

procedure TEffects.Place(ipl, item: integer; model: TDffLoader; const matrix: TMatrix4f; ghost: TINST);
var
  i, k, index: integer;
  effect, found: TEffect;
  inst: TINST;
  world: TMatrix4f;
  place: TVector3f;
  warm, step: single;
begin
  if FSystems = nil then
    Load;
  inst := ghost;
  if inst = nil then
    inst := city.IPL[ipl].InstObjects[item];
  for k := 0 to High(model.Anim.Emitters) do
  begin
    world := Combine(matrix, model.GeometryMatrix(model.Anim.Emitters[k].geometry));
    place := Moved(world, model.Anim.Emitters[k].position);
    Move(place, world[3], SizeOf(place));

    found := nil;
    for i := 0 to FActive.Count - 1 do
    begin
      effect := TEffect(FActive[i]);
      if (effect.Inst = inst) and (effect.Emitter = k) and (effect.Model = inst.id) then
        found := effect;
    end;
    if found <> nil then
    begin
      found.Matrix := world;
      continue;
    end;

    index := FSystems.IndexOf(model.Anim.Emitters[k].name);
    if (index < 0) or (FActive.Count >= MAX_EFFECTS) then
      continue;
    effect := TEffect.Create;
    effect.System_ := TFxSystem(FSystems.Objects[index]);
    effect.Ipl     := ipl;
    effect.Ghost   := ghost <> nil;
    effect.Item    := item;
    effect.Emitter := k;
    effect.Inst    := inst;
    effect.Model   := inst.id;
    effect.Matrix  := world;
    SetLength(effect.Particles, Length(effect.System_.Prims));
    FActive.Add(effect);
    if effect.OutOfSight then
    begin
      FActive.Remove(effect);
      effect.Free;
      continue;
    end;

    // un humo continuo aparece ya formado
    if effect.System_.Once = False then
    begin
      warm := 0;
      for i := 0 to High(effect.System_.Prims) do
        warm := Max(warm, effect.System_.Prims[i].At(ckLife, 0, 1));
      warm := Min(warm, WARM_UP);
      step := Max(0.05, warm / 150);
      while warm > 0 do
      begin
        effect.Update(step);
        warm := warm - step;
      end;
    end;
  end;
end;

function FarthestFirst(a, b: pointer): integer;
begin
  Result := Sign(TEffect(b).Distance - TEffect(a).Distance);
end;

procedure TEffects.Draw;
var
  i, k: integer;
  effect: TEffect;
  view: TMatrix4f;
  right, up, eye: TVector3f;
  texture: GLuint;
begin
  for i := FActive.Count - 1 downto 0 do
  begin
    effect := TEffect(FActive[i]);
    if effect.OutOfSight then
    begin
      effect.Free;
      FActive.Delete(i);
    end
    else
      effect.Update(FStep);
  end;
  if FActive.Count = 0 then
    exit;
  FActive.Sort(FarthestFirst);

  glGetFloatv(GL_MODELVIEW_MATRIX, @view);
  right := Vec(view[0][0], view[1][0], view[2][0]);
  up    := Vec(view[0][1], view[1][1], view[2][1]);
  eye   := Vec(CenX, CenY, CenZ);

  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_LIGHTING);
  glDisable(GL_CULL_FACE);
  glDisable(GL_ALPHA_TEST);
  glEnable(GL_DEPTH_TEST);
  glDepthMask(False);
  glEnable(GL_TEXTURE_2D);
  glEnable(GL_BLEND);
  for i := 0 to FActive.Count - 1 do
  begin
    effect := TEffect(FActive[i]);
    for k := 0 to High(effect.Particles) do
      with effect.System_.Prims[k] do
      begin
        if effect.Particles[k].count = 0 then
          continue;
        texture := effect.TextureOf(k, FTextures);
        if texture = 0 then
          continue;
        glBindTexture(GL_TEXTURE_2D, texture);
        if Glow then
          glBlendFunc(GL_SRC_ALPHA, GL_ONE)
        else
          glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
        effect.Draw(k, right, up, eye);
      end;
  end;
  glPopAttrib;
end;

procedure TEffects.DrawPick(skip: TSkipId);
const
  PICK_ALPHA = 0.04;  // lo que apenas se ve no cuenta
  PLAIN: array[0..3] of single = (0, 0, 0, 0);   // ver TIdView.Compile
var
  i, k: integer;
  texture: GLuint;
  id: longword;
  effect: TEffect;
  view: TMatrix4f;
  right, up, eye: TVector3f;
begin
  if FActive.Count = 0 then
    exit;
  glGetFloatv(GL_MODELVIEW_MATRIX, @view);
  right := Vec(view[0][0], view[1][0], view[2][0]);
  up    := Vec(view[0][1], view[1][1], view[2][1]);
  eye   := Vec(CenX, CenY, CenZ);

  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_CULL_FACE);
  glEnable(GL_ALPHA_TEST);
  glAlphaFunc(GL_GREATER, PICK_ALPHA);
  glEnable(GL_TEXTURE_2D);
  glEnable(GL_DEPTH_TEST);
  glDepthMask(True);
  glTexEnvfv(GL_TEXTURE_ENV, GL_TEXTURE_ENV_COLOR, @PLAIN);
  if IdView.Active then
    IdView.SetCut(False);
  for i := 0 to FActive.Count - 1 do
  begin
    effect := TEffect(FActive[i]);
    id     := longword(effect.Ipl) or longword(effect.Item) shl 16;
    if effect.Ghost or (OnlyEffect(effect.Model) = False) or effect.OutOfSight or skip(id) then
      continue;
    if IdView.Active then
      IdView.SetObject(id)
    else
      glPushName(id);
    for k := 0 to High(effect.Particles) do
    begin
      if effect.Particles[k].count = 0 then
        continue;
      texture := effect.TextureOf(k, FTextures);
      if texture = 0 then
        continue;
      glBindTexture(GL_TEXTURE_2D, texture);
      effect.Draw(k, right, up, eye, True);
    end;
    // el sitio del que salen, por si en ese momento no hay ninguna
    glPushMatrix;
    glTranslatef(effect.Matrix[3][0], effect.Matrix[3][1], effect.Matrix[3][2]);
    DrawPickCube;
    glPopMatrix;
    if IdView.Active then
      IdView.SetObject(0)
    else
      glPopName;
  end;
  glPopAttrib;
end;

function TEffects.Spot(inst: TINST; out place: TVector3f): boolean;
var
  i: integer;
begin
  Result := False;
  if OnlyEffect(inst.id) then
    for i := 0 to FActive.Count - 1 do
      if (TEffect(FActive[i]).Inst = inst) and (TEffect(FActive[i]).Model = inst.id) then
      begin
        Move(TEffect(FActive[i]).Matrix[3], place, SizeOf(place));
        exit(True);
      end;
end;

procedure TEffects.Clear;
var
  i: integer;
begin
  for i := 0 to FActive.Count - 1 do
    TEffect(FActive[i]).Free;
  FActive.Clear;
end;

function OnlyEffect(id: integer): boolean;
begin
  Result := id > 18630;
end;

procedure DrawPickCube;
const
  R = 0.25;
var
  i, k: integer;
  a: single;
begin
  glPushAttrib(GL_ALL_ATTRIB_BITS);
  glDisable(GL_CULL_FACE);
  glDisable(GL_TEXTURE_2D);
  glDisable(GL_ALPHA_TEST);
  glBegin(GL_QUADS);
  for i := 0 to 2 do
    for k := 0 to 1 do
    begin
      a := R * (2 * k - 1);
      case i of
        0: begin glVertex3f(a, -R, -R); glVertex3f(a, R, -R); glVertex3f(a, R, R); glVertex3f(a, -R, R); end;
        1: begin glVertex3f(-R, a, -R); glVertex3f(R, a, -R); glVertex3f(R, a, R); glVertex3f(-R, a, R); end;
        2: begin glVertex3f(-R, -R, a); glVertex3f(R, -R, a); glVertex3f(R, R, a); glVertex3f(-R, R, a); end;
      end;
    end;
  glEnd;
  glPopAttrib;
end;

initialization
  Effects := TEffects.Create;

finalization
  Effects.Free;
end.
