{ Datos del mapa abierto: nombre, creador, servidor, version y descripcion.

  Van con el mapa: en su archivo .map como comentarios ("// map author: ...") y en la
  cabecera de lo exportado (u_export). Se cambian en el panel "Map Settings" del menu
  "Map Options".

  Para otro dato: un valor mas en TMapField, con su nombre en FIELD_KEYS y FIELD_NAMES. }
unit u_mapinfo;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType, u_overlay, u_theme;

type
  TMapField = (mfName, mfAuthor, mfServer, mfVersion, mfDescription);   // el ultimo admite varias lineas
  TMapInfo  = array[TMapField] of string;   // UTF-8

  Twnd_mapinfo = class(TOverlayPanel)
  private
    FFields: array[TMapField] of TCustomEdit;
    FSave: TDarkButton;
    procedure SaveClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
  public
    FExporting: boolean;         // al guardar se pasa a exportar
    constructor Create(AOwner: TComponent); override;
    procedure Open(exporting: boolean = False);         // exporting: al guardar sigue con "Export Map"
    function KeyPress_(key: word): boolean; override;   // Enter guarda, menos en la descripcion
  end;

const
  FIELD_NAMES: array[TMapField] of string = {tr} ('Name', 'Author', 'Server', 'Version', 'Description');

var
  wnd_mapinfo: Twnd_mapinfo;
  map_info: TMapInfo;          // los del mapa abierto

function MapInfoEmpty: boolean;
procedure ClearMapInfo;
function MapInfoText: string;                 // sus lineas del archivo .map
procedure ReadMapInfo(lines: TStrings);       // deja en blanco los que no esten

implementation

uses
  Registry, u_edit, u_gllabel, u_mainpanels;

const
  FIELD_KEYS: array[TMapField] of string = ('name', 'author', 'server', 'version', 'description');
  PREFIX       = '// map ';
  REMEMBERED   = [mfAuthor, mfServer];   // se proponen en el siguiente mapa
  PANEL_WIDTH  = 460;
  PANEL_HEIGHT = 338;

function MapInfoEmpty: boolean;
var
  f: TMapField;
begin
  Result := True;
  for f := Low(f) to High(f) do
    Result := Result and (map_info[f] = '');
end;

procedure ClearMapInfo;
var
  f: TMapField;
begin
  for f := Low(f) to High(f) do
    map_info[f] := '';
end;

// Cada dato ocupa una linea: los saltos se escriben \n, y la barra, \\.
function MapInfoText: string;
var
  f: TMapField;
  value: string;
begin
  Result := '';
  for f := Low(f) to High(f) do
    if map_info[f] <> '' then
    begin
      value  := StringReplace(map_info[f], '\', '\\', [rfReplaceAll]);
      value  := StringReplace(value, #10, '\n', [rfReplaceAll]);
      Result := Result + PREFIX + FIELD_KEYS[f] + ': ' + value + LineEnding;
    end;
end;

procedure ReadMapInfo(lines: TStrings);
var
  i, k: integer;
  f: TMapField;
  start, value: string;
begin
  ClearMapInfo;
  for i := 0 to lines.Count - 1 do
  begin
    if Copy(lines[i], 1, 2) <> '//' then
      break;    // van juntos, al principio
    for f := Low(f) to High(f) do
    begin
      start := PREFIX + FIELD_KEYS[f] + ': ';
      if Copy(lines[i], 1, Length(start)) <> start then
        continue;
      value := Copy(lines[i], Length(start) + 1, MaxInt);
      k := 1;
      while k < Length(value) do
      begin
        if value[k] = '\' then
        begin
          Delete(value, k, 1);
          if value[k] = 'n' then
            value[k] := #10;
        end;
        Inc(k);
      end;
      map_info[f] := value;
    end;
  end;
end;

{ ---- Twnd_mapinfo ---- }

constructor Twnd_mapinfo.Create(AOwner: TComponent);
const
  LEFT_ = 84;
  HINTS: array[TMapField] of string = {tr} ('The file name, if left empty', '', 'Server the map is made for', '', '');
var
  body: TPanel;
  f: TMapField;
  y: integer;

  procedure Text(const caption_: string; x, y: integer);
  begin
    with TLabel.Create(Self) do
    begin
      Parent     := body;
      Caption    := caption_;
      Font.Color := OVERLAY_DIM;
      SetBounds(x, y, 200, 16);
    end;
  end;

begin
  inherited Create(AOwner);
  Title := Tr('Map Settings');
  body := TPanel.Create(Self);
  body.Parent := Self;
  body.Align  := alClient;
  body.BevelOuter  := bvNone;
  body.ParentColor := True;

  y := 10;
  for f := Low(f) to High(f) do
  begin
    Text(Tr(FIELD_NAMES[f]), 2, y + 1);
    if f = mfDescription then
    begin
      FFields[f] := TMemo.Create(Self);
      TMemo(FFields[f]).ScrollBars := ssAutoVertical;
    end
    else
    begin
      FFields[f] := TEdit.Create(Self);
      TEdit(FFields[f]).TextHint  := Tr(HINTS[f]);
      TEdit(FFields[f]).MaxLength := 100;
    end;
    FFields[f].Parent := body;
    StyleField(FFields[f]);
    if f = mfDescription then
      FFields[f].SetBounds(LEFT_, y, PANEL_WIDTH - 16 - LEFT_, 92)
    else
      FFields[f].SetBounds(LEFT_, y, PANEL_WIDTH - 16 - LEFT_, 19);
    Inc(y, 28);
  end;

  Text(Tr('Written at the top of the exported file.'), 2, 262);
  TDarkButton.Make(body, Tr('Cancel'), PANEL_WIDTH - 16 - 88, 254, 88, 30, CancelClick);
  FSave := TDarkButton.Make(body, Tr('Save'), PANEL_WIDTH - 16 - 88 - 96, 254, 88, 30, SaveClick);
  FSave.Primary := True;
end;

procedure Twnd_mapinfo.Open(exporting: boolean);
var
  f: TMapField;
  reg: TRegistry;
begin
  FExporting    := exporting;
  FSave.Caption := Tr('Save');
  if exporting then
    FSave.Caption := Tr('Next');
  if Visible = False then   // si no, se perderia lo que se esta escribiendo
    for f := Low(f) to High(f) do
      FFields[f].Text := map_info[f];
  if MapInfoEmpty and (Visible = False) then
  begin
    reg := TRegistry.Create;
    try
      reg.RootKey := HKEY_CURRENT_USER;
      if reg.OpenKey(editor_regkey, False) then
        for f := Low(f) to High(f) do
          if (f in REMEMBERED) and reg.ValueExists('map_' + FIELD_KEYS[f]) then
            FFields[f].Text := reg.ReadString('map_' + FIELD_KEYS[f]);
    finally
      reg.Free;
    end;
  end;
  if wnd_main.Dock(Self, PANEL_WIDTH, PANEL_HEIGHT) = False then
    ShowCentered(GtaEditor.GlPanel, PANEL_WIDTH, PANEL_HEIGHT);
  FFields[mfName].SetFocus;
end;

procedure Twnd_mapinfo.CancelClick(Sender: TObject);
begin
  HidePanel;
end;

procedure Twnd_mapinfo.SaveClick(Sender: TObject);
var
  f: TMapField;
  reg: TRegistry;
begin
  for f := Low(f) to High(f) do
    map_info[f] := Trim(AdjustLineBreaks(FFields[f].Text, tlbsLF));
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
      for f := Low(f) to High(f) do
        if f in REMEMBERED then
          reg.WriteString('map_' + FIELD_KEYS[f], map_info[f]);
  finally
    reg.Free;
  end;
  HidePanel;
  ShowToast(Tr('Map settings changed'));
  if FExporting then
    GtaEditor.openexport;
end;

function Twnd_mapinfo.KeyPress_(key: word): boolean;
begin
  Result := (key = VK_RETURN) and not (GtaEditor.ActiveControl is TCustomMemo) and not (GtaEditor.ActiveControl is TDarkButton);
  if Result then
    SaveClick(nil);
end;

end.
