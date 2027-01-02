{ Panel "Pawn Code": el mapa como codigo, objetos arriba y vehiculos abajo, con una pestana
  por formato. Lo rellena TGtaEditor.gencode segun Format_ y Centered. }
unit u_showcode;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, u_overlay, u_theme;

type
  TCodeFormat = (cfObject, cfDynamic, cfRaw, cfIpl);

  Twnd_showcode = class(TOverlayPanel)
  private
    FTabs: TDarkTabs;
    FCentered: TDarkCheck;
    procedure TabChange(Sender: TObject);
    procedure Rebuild(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    function GetCentered: boolean;
  public
    Format_: TCodeFormat;
    readwriter, lin_cars: TMemo;
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    property Centered: boolean read GetCentered;   // coordenadas desde el centro del mapa
  end;

var
  wnd_showcode: Twnd_showcode;

implementation

uses
  u_edit, u_mainpanels;

constructor Twnd_showcode.Create(AOwner: TComponent);
const
  NAMES: array[TCodeFormat] of string = {tr} ('CreateObject', 'CreateDynamicObject', 'Raw data', 'IPL');
var
  top: TPanel;
  split: TDarkSplitter;
  f: TCodeFormat;

  function code(align_: TAlign): TMemo;
  begin
    Result := TMemo.Create(Self);
    Result.Parent     := Self;
    Result.Align      := align_;
    Result.WordWrap   := False;
    Result.ScrollBars := ssAutoBoth;
    Result.Font.Name  := 'Consolas';
    StyleField(Result);
  end;

begin
  inherited Create(AOwner);
  Title := Tr('Pawn Code');
  FitButton(AddButton(Tr('Export .pwn'), ExportClick), 80);

  FTabs := TDarkTabs.Make(Self, 28, TabChange);
  for f := Low(f) to High(f) do
    FTabs.Add(Tr(NAMES[f]));

  top := TPanel.Create(Self);
  top.Parent := Self;
  top.SetBounds(0, 80, 200, 38);   // debajo de las pestanas
  top.Align  := alTop;
  top.BevelOuter  := bvNone;
  top.ParentColor := True;
  MakeButton(top, Tr('Rebuild'), Rebuild).SetBounds(2, 9, 64, 22);
  FCentered := TDarkCheck.Make(top, Tr('Centered'), 80, 10, 90, Rebuild);

  lin_cars := code(alBottom);
  lin_cars.Height := 180;
  split := TDarkSplitter.Create(Self);
  split.Parent := Self;
  split.Align  := alBottom;
  readwriter := code(alClient);
end;

// Con lo que hubiera; antes hay que llamar a TGtaEditor.gencode.
procedure Twnd_showcode.Open;
begin
  if wnd_main.Dock(Self, 640, 0) = False then
    ShowOver(GtaEditor.GlPanel, 0, 640);
end;

function Twnd_showcode.GetCentered: boolean;
begin
  Result := FCentered.Checked;
end;

procedure Twnd_showcode.TabChange(Sender: TObject);
begin
  Format_ := TCodeFormat(FTabs.Index);
  GtaEditor.gencode;
end;

procedure Twnd_showcode.Rebuild(Sender: TObject);
begin
  GtaEditor.gencode;
end;

procedure Twnd_showcode.ExportClick(Sender: TObject);
var
  dialog: TSaveDialog;
  list: TStringList;
begin
  dialog := TSaveDialog.Create(nil);
  list   := TStringList.Create;
  try
    dialog.Filter := '*.pwn|*.pwn';
    if dialog.Execute = False then
      exit;
    list.AddStrings(readwriter.Lines);
    list.AddStrings(lin_cars.Lines);
    list.SaveToFile(ChangeFileExt(dialog.FileName, '.pwn'));
  finally
    list.Free;
    dialog.Free;
  end;
end;

end.
