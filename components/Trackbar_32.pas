{ Barra deslizante oscura. Hace clic o se arrastra; el valor va de Min a Max. }
unit Trackbar_32;

{$mode delphi}

interface

uses
  Classes, Math, Graphics, Controls;

type
  TTrackbar_32 = class(TCustomControl)
  private
    FMin, FMax, FPosition: integer;
    FHover, FDragging: boolean;
    FOnChange: TNotifyEvent;
    procedure SetMin(value: integer);
    procedure SetMax(value: integer);
    procedure SetPosition(value: integer);
    procedure MoveTo(x: integer);
  protected
    procedure Loaded; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer); override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Align;
    property Max: integer read FMax write SetMax default 10;
    property Min: integer read FMin write SetMin default 0;
    property Position: integer read FPosition write SetPosition default 0;
    property TabOrder;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnMouseUp;
  end;

implementation

uses
  u_overlay;

const
  KNOB = 6;   // radio del tirador

constructor TTrackbar_32.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMax := 10;
  DoubleBuffered := True;
  Cursor := crHandPoint;
  SetInitialBounds(0, 0, 100, 18);
end;

procedure TTrackbar_32.Loaded;
begin
  inherited;
  FPosition := EnsureRange(FPosition, FMin, Math.Max(FMin, FMax));
end;

procedure TTrackbar_32.SetMin(value: integer);
begin
  FMin := value;
  SetPosition(FPosition);
end;

procedure TTrackbar_32.SetMax(value: integer);
begin
  FMax := value;
  SetPosition(FPosition);
end;

procedure TTrackbar_32.SetPosition(value: integer);
begin
  if not (csLoading in ComponentState) then
    value := EnsureRange(value, FMin, Math.Max(FMin, FMax));
  if FPosition = value then
    exit;
  FPosition := value;
  Invalidate;
  if Assigned(FOnChange) and not (csLoading in ComponentState) then
    FOnChange(Self);
end;

procedure TTrackbar_32.MoveTo(x: integer);
begin
  Position := FMin + Round((x - KNOB) * (FMax - FMin) / Math.Max(1, Width - 2 * KNOB));
end;

procedure TTrackbar_32.Paint;
var
  x, y: integer;
begin
  Canvas.Brush.Color := OVERLAY_BACK;
  Canvas.FillRect(ClientRect);
  x := KNOB;
  y := Height div 2;
  if FMax > FMin then
    x := KNOB + Round((FPosition - FMin) * (Width - 2 * KNOB) / (FMax - FMin));
  Canvas.Brush.Color := OVERLAY_LINE;
  Canvas.FillRect(KNOB, y - 1, Width - KNOB, y + 2);
  Canvas.Brush.Color := OVERLAY_DIM;
  Canvas.FillRect(KNOB, y - 1, x, y + 2);
  Canvas.Brush.Color := OVERLAY_TEXT;
  if FHover or FDragging then
    Canvas.Brush.Color := OVERLAY_MARK;
  Canvas.Pen.Color := OVERLAY_BACK;
  Canvas.Ellipse(x - KNOB, y - KNOB, x + KNOB + 1, y + KNOB + 1);
end;

procedure TTrackbar_32.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  inherited;
  if Button <> mbLeft then
    exit;
  FDragging := True;
  Invalidate;
  MoveTo(X);
end;

procedure TTrackbar_32.MouseMove(Shift: TShiftState; X, Y: integer);
begin
  inherited;
  if FDragging then
    MoveTo(X);
end;

procedure TTrackbar_32.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  FDragging := False;
  Invalidate;
  inherited;
end;

procedure TTrackbar_32.MouseEnter;
begin
  inherited;
  FHover := True;
  Invalidate;
end;

procedure TTrackbar_32.MouseLeave;
begin
  inherited;
  FHover := False;
  Invalidate;
end;

end.
