{ Pantalla completa: la ventana principal sin marco ni titulo, tapando la barra de tareas.

    FullScreen.Attach(ventana);       // una vez, con la ventana ya a la vista
    FullScreen.Active := True;        // y False la deja como estaba

  Se quita el marco con Windows y no con BorderStyle: la LCL volveria a crear la ventana, y con
  ella se perderia el contexto de OpenGL. La ventana queda maximizada: sin titulo, eso es el
  monitor entero, y Windows la ajusta solo si cambia la resolucion. }
unit u_fullscreen;

{$mode delphi}

interface

uses
  Windows;

type
  TFullScreen = object
  private
    FWindow: HWND;
    FActive: boolean;
    FBefore: TWindowPlacement;     // donde estaba, y si maximizada
    procedure SetActive(value: boolean);
  public
    procedure Attach(window: HWND);
    property Active: boolean read FActive write SetActive;
  end;

var
  FullScreen: TFullScreen;

implementation

uses
  MultiMon;

const
  FRAME = WS_CAPTION or WS_THICKFRAME;

procedure TFullScreen.Attach(window: HWND);
begin
  FWindow := window;
end;

procedure TFullScreen.SetActive(value: boolean);
var
  info: TMonitorInfo;
  style: PtrInt;
begin
  if (FWindow = 0) or (value = FActive) or IsIconic(FWindow) then
    exit;
  if value then
  begin
    FBefore.length := SizeOf(FBefore);
    info.cbSize    := SizeOf(info);
    if (GetWindowPlacement(FWindow, @FBefore) = False) or
      (GetMonitorInfo(MonitorFromWindow(FWindow, MONITOR_DEFAULTTONEAREST), @info) = False) then
      exit;
    FActive := True;
    if IsZoomed(FWindow) = False then
      ShowWindow(FWindow, SW_SHOWMAXIMIZED);
    style := GetWindowLong(FWindow, GWL_STYLE);
    SetWindowLong(FWindow, GWL_STYLE, style and not FRAME);
    with info.rcMonitor do
      SetWindowPos(FWindow, 0, Left, Top, Right - Left, Bottom - Top, SWP_NOZORDER or SWP_NOOWNERZORDER or SWP_FRAMECHANGED);
  end
  else
  begin
    FActive := False;
    style   := GetWindowLong(FWindow, GWL_STYLE);
    SetWindowLong(FWindow, GWL_STYLE, style or FRAME);
    SetWindowPlacement(FWindow, @FBefore);
    SetWindowPos(FWindow, 0, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_NOOWNERZORDER or SWP_FRAMECHANGED);
  end;
end;

end.
