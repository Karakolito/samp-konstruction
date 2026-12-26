{ Temporizador del editor.

  El original (Delphi) usaba un hilo que llamaba a OnTimer con Synchronize y
  esperaba a que terminara. Aqui es un TTimer de la LCL con esa misma garantia:
  OnTimer no vuelve a entrar si la llamada anterior sigue en marcha, aunque
  dentro de ella se llame a Application.ProcessMessages. }
unit ThdTimer;

interface

uses
  Classes, ExtCtrls;

type
  TThreadedTimer = class(TTimer)
  private
    FRunning: boolean;
  protected
    procedure DoOnTimer; override;
  end;

procedure Register;

implementation

procedure TThreadedTimer.DoOnTimer;
begin
  if FRunning then
    exit;
  FRunning := True;
  try
    inherited DoOnTimer;
  finally
    FRunning := False;
  end;
end;

procedure Register;
begin
  RegisterComponents('DNK components', [TThreadedTimer]);
end;

end.
