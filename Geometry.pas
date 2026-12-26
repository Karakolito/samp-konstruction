{ Matematica de vectores, matrices y cuaterniones del editor.

  Reemplaza a las antiguas Geometry (Mike Lischke) y VectorGeometry (GLScene),
  que dependian de ensamblador escrito para Delphi 7. Contiene solo lo que usa
  el editor, en Pascal puro y con los mismos nombres y convenciones. }
unit Geometry;

{$mode delphi}

interface

uses
  VectorTypes;

const
  EPSILON2 = 1e-30;

type
  PAffineVector = ^TAffineVector;
  TAffineVector = TVector3f;
  TAffineDblVector = TVector3d;
  PVector = ^TVector;
  TVector = TVector4f;
  PMatrix = ^TMatrix;
  TMatrix = TMatrix4f;
  THomogeneousDblMatrix = TMatrix4d;

  TQuaternion = record
    case integer of
      0: (ImagPart: TAffineVector; RealPart: single);
      1: (Vector: TVector4f);
  end;

const
  NullVector: TAffineVector = (0, 0, 0);
  ZHmgVector: TVector = (0, 0, 1, 0);
  IdentityHmgMatrix: TMatrix = ((1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1));

function Round(v: extended): integer;
function Trunc(v: extended): integer;
function RSqrt(v: single): single; // 1 / raiz(v)
function ArcCos(x: extended): extended;
function ArcSin(x: extended): extended;
function ArcTan2(y, x: extended): extended;
function DegToRad(Degrees: extended): extended;
function MinFloat(a, b: single): single;
function MaxFloat(a, b: single): single;

function AffineVectorMake(x, y, z: single): TAffineVector;
function VectorMake(x, y, z: single; w: single = 0): TVector;
procedure SetVector(var v: TAffineVector; x, y, z: single); overload;
procedure SetVector(var v: TAffineVector; const Src: TAffineVector); overload;
procedure SetVector(var v: TVector; x, y, z: single; w: single = 0); overload;
procedure SetVector(var v: TVector; const Src: TAffineVector; w: single = 0); overload;
procedure SetVector(var v: TVector; const Src: TVector); overload;
procedure SetMatrix(var Dest: THomogeneousDblMatrix; const Src: TMatrix);

function VectorAdd(const v1, v2: TAffineVector): TAffineVector;
procedure AddVector(var v1: TAffineVector; const v2: TAffineVector);
function VectorSubtract(const v1, v2: TAffineVector): TAffineVector; overload;
function VectorSubtract(const v1, v2: TVector): TVector; overload;
function VectorScale(const v: TAffineVector; f: single): TAffineVector;
procedure ScaleVector(var v: TAffineVector; f: single);
function VectorDotProduct(const v1, v2: TAffineVector): single; overload;
function VectorDotProduct(const v1, v2: TVector): single; overload;
function VectorCrossProduct(const v1, v2: TAffineVector): TAffineVector;
function VectorNorm(const v: TAffineVector): single; // longitud al cuadrado
function VectorLength(const v: TAffineVector): single;
function VectorDistance(const v1, v2: TAffineVector): single;
function VectorDistance2(const v1, v2: TAffineVector): single;
procedure NormalizeVector(var v: TAffineVector);

function QuaternionToMatrix(q: TQuaternion): TMatrix;

// Falso si el rayo es paralelo al plano o si este queda detras.
function RayCastPlaneIntersect(const RayStart, RayVector, PlanePoint, PlaneNormal: TVector;
  IntersectPoint: PVector = nil): boolean;

implementation

uses
  Math;

function Round(v: extended): integer;
begin
  Result := integer(System.Round(v));
end;

function Trunc(v: extended): integer;
begin
  Result := integer(System.Trunc(v));
end;

function RSqrt(v: single): single;
begin
  Result := 1 / Sqrt(v);
end;

function ArcCos(x: extended): extended;
begin
  // el redondeo puede dejar x apenas fuera de [-1, 1]
  Result := Math.ArcCos(EnsureRange(x, -1.0, 1.0));
end;

function ArcSin(x: extended): extended;
begin
  Result := Math.ArcSin(EnsureRange(x, -1.0, 1.0));
end;

function ArcTan2(y, x: extended): extended;
begin
  Result := Math.ArcTan2(y, x);
end;

function DegToRad(Degrees: extended): extended;
begin
  Result := Degrees * (Pi / 180);
end;

function MinFloat(a, b: single): single;
begin
  if a < b then Result := a else Result := b;
end;

function MaxFloat(a, b: single): single;
begin
  if a > b then Result := a else Result := b;
end;

function AffineVectorMake(x, y, z: single): TAffineVector;
begin
  Result[0] := x;
  Result[1] := y;
  Result[2] := z;
end;

function VectorMake(x, y, z: single; w: single): TVector;
begin
  Result[0] := x;
  Result[1] := y;
  Result[2] := z;
  Result[3] := w;
end;

procedure SetVector(var v: TAffineVector; x, y, z: single);
begin
  v := AffineVectorMake(x, y, z);
end;

procedure SetVector(var v: TAffineVector; const Src: TAffineVector);
begin
  v := Src;
end;

procedure SetVector(var v: TVector; x, y, z: single; w: single);
begin
  v := VectorMake(x, y, z, w);
end;

procedure SetVector(var v: TVector; const Src: TAffineVector; w: single);
begin
  v := VectorMake(Src[0], Src[1], Src[2], w);
end;

procedure SetVector(var v: TVector; const Src: TVector);
begin
  v := Src;
end;

procedure SetMatrix(var Dest: THomogeneousDblMatrix; const Src: TMatrix);
var
  i, j: integer;
begin
  for i := 0 to 3 do
    for j := 0 to 3 do
      Dest[i, j] := Src[i, j];
end;

function VectorAdd(const v1, v2: TAffineVector): TAffineVector;
begin
  Result := AffineVectorMake(v1[0] + v2[0], v1[1] + v2[1], v1[2] + v2[2]);
end;

procedure AddVector(var v1: TAffineVector; const v2: TAffineVector);
begin
  v1 := VectorAdd(v1, v2);
end;

function VectorSubtract(const v1, v2: TAffineVector): TAffineVector;
begin
  Result := AffineVectorMake(v1[0] - v2[0], v1[1] - v2[1], v1[2] - v2[2]);
end;

function VectorSubtract(const v1, v2: TVector): TVector;
begin
  Result := VectorMake(v1[0] - v2[0], v1[1] - v2[1], v1[2] - v2[2], v1[3] - v2[3]);
end;

function VectorScale(const v: TAffineVector; f: single): TAffineVector;
begin
  Result := AffineVectorMake(v[0] * f, v[1] * f, v[2] * f);
end;

procedure ScaleVector(var v: TAffineVector; f: single);
begin
  v := VectorScale(v, f);
end;

function VectorDotProduct(const v1, v2: TAffineVector): single;
begin
  Result := v1[0] * v2[0] + v1[1] * v2[1] + v1[2] * v2[2];
end;

function VectorDotProduct(const v1, v2: TVector): single;
begin
  Result := v1[0] * v2[0] + v1[1] * v2[1] + v1[2] * v2[2] + v1[3] * v2[3];
end;

function VectorCrossProduct(const v1, v2: TAffineVector): TAffineVector;
begin
  Result := AffineVectorMake(
    v1[1] * v2[2] - v1[2] * v2[1],
    v1[2] * v2[0] - v1[0] * v2[2],
    v1[0] * v2[1] - v1[1] * v2[0]);
end;

function VectorNorm(const v: TAffineVector): single;
begin
  Result := VectorDotProduct(v, v);
end;

function VectorLength(const v: TAffineVector): single;
begin
  Result := Sqrt(VectorNorm(v));
end;

function VectorDistance(const v1, v2: TAffineVector): single;
begin
  Result := VectorLength(VectorSubtract(v1, v2));
end;

function VectorDistance2(const v1, v2: TAffineVector): single;
begin
  Result := VectorNorm(VectorSubtract(v1, v2));
end;

procedure NormalizeVector(var v: TAffineVector);
var
  n: single;
begin
  n := VectorNorm(v);
  if n > 0 then
    ScaleVector(v, RSqrt(n));
end;

function QuaternionToMatrix(q: TQuaternion): TMatrix;
var
  m, w, x, y, z: single;
begin
  m := Sqrt(VectorDotProduct(q.Vector, q.Vector));
  Result := IdentityHmgMatrix;
  if m <= EPSILON2 then
    exit;
  x := q.ImagPart[0] / m;
  y := q.ImagPart[1] / m;
  z := q.ImagPart[2] / m;
  w := q.RealPart / m;
  Result[0, 0] := 1 - 2 * (y * y + z * z);
  Result[1, 0] := 2 * (x * y - z * w);
  Result[2, 0] := 2 * (x * z + y * w);
  Result[0, 1] := 2 * (x * y + z * w);
  Result[1, 1] := 1 - 2 * (x * x + z * z);
  Result[2, 1] := 2 * (y * z - x * w);
  Result[0, 2] := 2 * (x * z - y * w);
  Result[1, 2] := 2 * (y * z + x * w);
  Result[2, 2] := 1 - 2 * (x * x + y * y);
end;

function RayCastPlaneIntersect(const RayStart, RayVector, PlanePoint, PlaneNormal: TVector;
  IntersectPoint: PVector): boolean;
var
  d, t: single;
  i: integer;
begin
  d := VectorDotProduct(RayVector, PlaneNormal);
  Result := Abs(d) > EPSILON2;
  if not Result or (IntersectPoint = nil) then
    exit;
  t := VectorDotProduct(VectorSubtract(PlanePoint, RayStart), PlaneNormal) / d;
  Result := t > 0;
  if Result then
    for i := 0 to 3 do
      IntersectPoint^[i] := RayStart[i] + RayVector[i] * t;
end;

end.
