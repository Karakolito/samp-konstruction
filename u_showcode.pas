{ Panel "Pawn Code": el mapa como codigo, objetos arriba y vehiculos abajo. Lo
  rellena TGtaEditor.gencode segun Format_ y Centered. }
unit u_showcode;

{$mode delphi}

interface

uses
  Classes, SysUtils, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, u_overlay, u_theme;

type
  TCodeFormat = (cfObject, cfDynamic, cfRaw, cfIpl);

  Twnd_showcode = class(TOverlayPanel)
  private
    FFormats: array[TCodeFormat] of TLabel;
    FCentered: TDarkCheck;
    procedure FormatClick(Sender: TObject);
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
  NAMES: array[TCodeFormat] of string = ('CreateObject', 'CreateDynamicObject', 'Raw data', 'IPL');
  WIDTHS: array[TCodeFormat] of integer = (96, 142, 72, 48);
var
  top: TPanel;
  split: TDarkSplitter;
  f: TCodeFormat;
  x: integer;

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
  Title := 'Pawn Code';
  AddButton('Export .pwn', ExportClick).Width := 80;

  top := TPanel.Create(Self);
  top.Parent := Self;
  top.SetBounds(0, 40, 200, 38);   // debajo del titulo
  top.Align  := alTop;
  top.BevelOuter  := bvNone;
  top.ParentColor := True;
  x := 2;
  for f := Low(f) to High(f) do
  begin
    FFormats[f] := MakeButton(top, NAMES[f], FormatClick);
    FFormats[f].Tag := Ord(f);
    FFormats[f].SetBounds(x, 6, WIDTHS[f], 22);
    Inc(x, WIDTHS[f] + 4);
  end;
  MarkButton(FFormats[cfObject], True);
  FCentered := TDarkCheck.Make(top, 'Centered', x + 12, 7, 90, Rebuild);
  MakeButton(top, 'Rebuild', Rebuild).SetBounds(x + 112, 6, 64, 22);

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

procedure Twnd_showcode.FormatClick(Sender: TObject);
var
  f: TCodeFormat;
begin
  Format_ := TCodeFormat(TLabel(Sender).Tag);
  for f := Low(f) to High(f) do
    MarkButton(FFormats[f], f = Format_);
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
