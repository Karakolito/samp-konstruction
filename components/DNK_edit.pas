{ Campo de texto del editor: borde plano opcional y filtro de solo numeros.
  La alineacion ya la aporta el TEdit de la LCL. }
unit DNK_edit;

interface

uses
  Windows, Classes, LCLType, Controls, StdCtrls;

type
  TDNK_edit = class(TEdit)
  private
    FFlat: boolean;
    FNumbersOnly: boolean;
    procedure SetFlat(Value: boolean);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure KeyUp(var Key: word; Shift: TShiftState); override;
    procedure KeyPress(var Key: char); override;
  published
    property Flat: boolean read FFlat write SetFlat;
    // solo admite digitos y '-'; si queda vacio escribe 0
    property Numbersonly: boolean read FNumbersOnly write FNumbersOnly;
  end;

procedure Register;

implementation

procedure TDNK_edit.SetFlat(Value: boolean);
begin
  if FFlat = Value then
    exit;
  FFlat := Value;
  if HandleAllocated then
    RecreateWnd(Self);
end;

procedure TDNK_edit.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  if FFlat then
    Params.ExStyle := Params.ExStyle or WS_EX_STATICEDGE;
end;

procedure TDNK_edit.KeyUp(var Key: word; Shift: TShiftState);
begin
  if FNumbersOnly and (Text = '') then
  begin
    Text := '0';
    SelectAll;
  end;
  inherited KeyUp(Key, Shift);
end;

procedure TDNK_edit.KeyPress(var Key: char);
begin
  inherited KeyPress(Key);
  // los caracteres de control (retroceso, Ctrl+C, Ctrl+V...) siempre pasan
  if FNumbersOnly and (Key >= #32) and not (Key in ['0'..'9', '-']) then
    Key := #0;
end;

procedure Register;
begin
  RegisterComponents('DNK components', [TDNK_edit]);
end;

end.
