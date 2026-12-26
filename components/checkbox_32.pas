{ Casilla que puede mostrarse como boton y con texto en varias lineas. }
unit checkbox_32;

interface

uses
  Windows, Classes, LCLType, Controls, StdCtrls;

type
  Tcheckbox_32 = class(TCheckBox)
  private
    FWordWrap, FButton, FFlat: boolean;
    procedure SetStyleFlag(Index: integer; Value: boolean);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property wordwrap: boolean index 0 read FWordWrap write SetStyleFlag;
    property button: boolean index 1 read FButton write SetStyleFlag;
    property Flat: boolean index 2 read FFlat write SetStyleFlag;
  end;

procedure Register;

implementation

constructor Tcheckbox_32.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWordWrap := True;
end;

procedure Tcheckbox_32.SetStyleFlag(Index: integer; Value: boolean);
begin
  case Index of
    0: FWordWrap := Value;
    1: FButton := Value;
    2: FFlat := Value;
  end;
  if HandleAllocated then
    RecreateWnd(Self);
end;

procedure Tcheckbox_32.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  if FWordWrap then
    Params.Style := Params.Style or BS_MULTILINE;
  if FButton then
    Params.Style := Params.Style or BS_PUSHLIKE;
  if FFlat then
    Params.Style := Params.Style or BS_FLAT;
end;

procedure Register;
begin
  RegisterComponents('DNK components', [Tcheckbox_32]);
end;

end.
