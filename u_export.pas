{ Exportar el mapa a un archivo que usa el servidor, con el formato de Texture Studio:

    .pwn  filterscript completo, listo para compilar
    .txt  solo las lineas de codigo, para pegarlas en otro script

  ExportCode escribe el codigo y Twnd_export es el panel "Export Map" del menu
  "Map Options". No cambia el mapa abierto ni su archivo .map. }
unit u_export;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, LCLType, u_overlay, u_theme;

type
  // Funcion con la que se crean los objetos.
  TExportCall = (ecObject, ecDynamic, ecDynamicEx);

  TExportCount = record
    objects, vehicles, removed, positions: integer;   // positions: de u_rawpos
    statics: integer;   // de los objetos, cuantos son estaticos
  end;

  Twnd_export = class(TOverlayPanel)
  private
    FBody: TPanel;
    FFiles: array[boolean] of TLabel;       // por FScript
    FCalls: array[TExportCall] of TLabel;
    FDistance, FTag: TEdit;
    FAbout, FCount, FStatics, FTagName, FTagView: TLabel;
    FScript: boolean;       // .pwn; si no, .txt
    FCall: TExportCall;
    FFolder: string;        // la ultima usada
    procedure FileClick(Sender: TObject);
    procedure CallClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure TagChange(Sender: TObject);
    procedure ShowChoice;
    procedure LoadChoice;
    procedure SaveChoice;
    function Distance: single;
    function AskFile(out filename: string; out script: boolean): boolean;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    function KeyPress_(key: word): boolean; override;   // Enter exporta
  end;

var
  wnd_export: Twnd_export;

function CountMap: TExportCount;

// El mapa abierto como codigo. script: filterscript entero, y no solo las lineas.
// distance: la de los objetos que no tienen una propia. name: para la cabecera, si no
// lo dicen los datos del mapa (u_mapinfo). tag: el de la variable de los objetos del
// streamer, 'DynamicObject:' o '' (ver CleanTag).
function ExportCode(script: boolean; call: TExportCall; distance: single; const name, tag: string): string;

// Lo escrito como tag, terminado en ':'; '' si no lleva. False si Pawn no lo admite.
function CleanTag(const text: string; out tag: string): boolean;

implementation

uses
  Registry, LazFileUtils, LazUTF8, u_edit, u_Objects, u_materials, u_gllabel, u_mapinfo, u_rawpos, u_mainpanels;

const
  PANEL_WIDTH      = 440;
  PANEL_HEIGHT     = 258;
  DEFAULT_DISTANCE = 300;   // la de Texture Studio
  DEFAULT_TAG      = 'DynamicObject:';   // el del streamer desde la version 2.9
  DYNAMIC_VARIABLE = 'tmpdynobjid';
  CODES: array[TExportCall] of string = ('object', 'dynamic', 'dynamicex');   // en el registro

{ ---- Codigo ---- }

function IsVehicle(inst: TINST): boolean;
begin
  Result := (inst.id >= 400) and (inst.id <= 611);
end;

function CountMap: TExportCount;
var
  L, i: integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  for L := 0 to High(city.IPL) do
    for i := 0 to High(city.IPL[L].InstObjects) do
      with city.IPL[L].InstObjects[i] do
        if deleted and not added then
          Inc(Result.removed)
        else if added and not deleted then
          if IsRawPos(city.IPL[L].InstObjects[i]) then
            Inc(Result.positions)
          else if IsVehicle(city.IPL[L].InstObjects[i]) then
            Inc(Result.vehicles)
          else
          begin
            Inc(Result.objects);
            Inc(Result.statics, Ord(isstatic));
          end;
end;

function ObjectCode(inst: TINST; call: TExportCall; distance: single): string;
var
  place: string;
begin
  if inst.draw_distance > 0 then
    distance := inst.draw_distance;
  with inst do
    place := Format('%d, %0.6f, %0.6f, %0.6f, %0.6f, %0.6f, %0.6f', [id, Location[0], Location[1], Location[2], rux, ruy, ruz]);
  case call of
    ecObject:  Result := Format('CreateObject(%s, %0.2f);', [place, distance]);
    // mundo, interior y jugador: todos. Despues, distancia de carga y de dibujado
    ecDynamic: Result := Format('CreateDynamicObject(%s, -1, -1, -1, %0.2f, %1:0.2f);', [place, distance]);
    else       Result := Format('CreateDynamicObjectEx(%s, %0.2f, %1:0.2f);', [place, distance]);
  end;
end;

function CleanTag(const text: string; out tag: string): boolean;
var
  i: integer;
begin
  tag := Trim(text);
  if Copy(tag, Length(tag), 1) = ':' then
    tag := Trim(Copy(tag, 1, Length(tag) - 1));
  Result := (tag = '') or not (tag[1] in ['0'..'9']);
  for i := 1 to Length(tag) do
    Result := Result and (tag[i] in ['a'..'z', 'A'..'Z', '0'..'9', '_', '@']);
  if tag <> '' then
    tag := tag + ':';
end;

function ExportCode(script: boolean; call: TExportCall; distance: single; const name, tag: string): string;
var
  out_, removed, vehicles, textured, plain, positions: TStringList;
  L, i, objects: integer;
  variable, declare, indent: string;
  inst: TINST;
  used: boolean;   // si algo lee la variable del objeto

  procedure Add(const text: string);
  begin
    out_.Add(text);
  end;

  // Los datos del mapa, en la cabecera.
  procedure AddInfo;
  var
    f: TMapField;
    lines: TStringList;
    n: integer;
    value: string;
  begin
    lines := TStringList.Create;
    try
      for f := Low(f) to High(f) do
      begin
        value := map_info[f];
        if (f = mfName) and (value = '') then
          value := name;
        // no puede cerrar el comentario ni abrir otro
        value := StringReplace(value, '*/', '* /', [rfReplaceAll]);
        value := StringReplace(value, '/*', '/ *', [rfReplaceAll]);
        if value = '' then
          continue;
        lines.Text := value;
        // el resto del archivo no es UTF-8, sino como lo lee el servidor
        if lines.Count = 1 then
          Add(#9 + FIELD_NAMES[f] + ': ' + UTF8ToWinCP(value))
        else
        begin
          Add(#9 + FIELD_NAMES[f] + ':');
          for n := 0 to lines.Count - 1 do
            Add(#9#9 + UTF8ToWinCP(lines[n]));
        end;
      end;
    finally
      lines.Free;
    end;
    Add('');
  end;

  procedure AddAll(list: TStringList);
  var
    n: integer;
  begin
    for n := 0 to list.Count - 1 do
      out_.Add(indent + list[n]);
  end;

  procedure AddObject(list: TStringList);
  var
    named: boolean;   // AddObjectCode ya le da nombre
  begin
    named := (Length(inst.newmaterials) > 0) or (inst.isstatic and (call <> ecObject));
    used  := used or named or (script and (call = ecObject));
    list.Add(ObjectCode(inst, call, distance));
    if named = False then
      list[list.Count - 1] := variable + ' = ' + list[list.Count - 1];
    // sin el streamer no hay objetos estaticos
    AddObjectCode(list, inst, call <> ecObject, call <> ecObject, False, variable);
    // los del streamer se borran solos al descargar el filterscript; estos no
    if script and (call = ecObject) then
      list.Add(Format('mapobjects[%d] = %s;', [objects, variable]));
    Inc(objects);
  end;

begin
  DecimalSeparator := '.';
  // los mismos nombres que usa Texture Studio
  variable := 'tmpobjid';
  declare  := 'new tmpobjid;';
  if call <> ecObject then
  begin
    variable := DYNAMIC_VARIABLE;
    declare  := 'new ' + tag + DYNAMIC_VARIABLE + ';';
  end;
  objects  := 0;
  used     := False;
  out_     := TStringList.Create;
  removed  := TStringList.Create;
  vehicles := TStringList.Create;
  textured := TStringList.Create;
  plain    := TStringList.Create;
  positions := TStringList.Create;
  try
    for L := 0 to High(city.IPL) do
      for i := 0 to High(city.IPL[L].InstObjects) do
      begin
        inst := city.IPL[L].InstObjects[i];
        with inst do
          if deleted and not added then
            removed.Add(Format('RemoveBuildingForPlayer(playerid, %d, %0.4f, %0.4f, %0.4f, 0.25);', [id, Location[0], Location[1], Location[2]]))
          else if deleted or not added then
            continue
          else if IsRawPos(inst) then
            positions.Add(#9 + StringReplace(UTF8ToWinCP(RawPosText(inst, 4)), '*/', '* /', [rfReplaceAll]))
          else if IsVehicle(inst) then
          begin
            vehicles.Add(Format('CreateVehicle(%d, %0.4f, %0.4f, %0.4f, %0.4f, %d, %d, -1);', [id, Location[0], Location[1], Location[2], ruz, carcolor1, carcolor2]));
            AddObjectCode(vehicles, inst, False, False);
          end
          else if Length(newmaterials) > 0 then
            AddObject(textured)
          else
            AddObject(plain);
      end;

    Add('/*');
    AddInfo;
    Add(Format(#9'%d objects, %d vehicles, %d removed buildings', [objects, vehicles.Count, removed.Count]));
    if positions.Count > 0 then
      Add(Format(#9'%d raw positions', [positions.Count]));
    Add(#9'Exported with ' + APP_NAME + ' on ' + FormatDateTime('yyyy"-"mm"-"dd hh":"nn', Now));
    Add('*/');
    Add('');
    if positions.Count > 0 then
    begin
      Add('/*');
      Add(#9'Raw positions: x,y,z,angle ; note. Vehicles: model,x,y,z,angle,color1,color2 ; note');
      out_.AddStrings(positions);
      Add('*/');
      Add('');
    end;

    if script then
    begin
      Add('#include <a_samp>');
      if (objects > 0) and (call <> ecObject) then
        Add('#include <streamer>');
      Add('');
      for i := 0 to vehicles.Count - 1 do
      begin
        Add(Format('new carvid_%d;', [i]));
        vehicles[i] := Format('carvid_%d = %s', [i, vehicles[i]]);
      end;
      if (objects > 0) and (call = ecObject) then
        Add(Format('new mapobjects[%d];', [objects]));
      Add('');
      Add('public OnFilterScriptInit()');
      Add('{');
      indent := '    ';
    end
    else
    begin
      indent := '';
      AddAll(removed);
      if removed.Count > 0 then
        Add('');
    end;

    if objects > 0 then
    begin
      Add(indent + declare);
      // si nadie la lee, el compilador avisaria
      if used = False then
        Add(indent + '#pragma unused ' + variable);
      Add('');
    end;
    AddAll(vehicles);
    if vehicles.Count > 0 then
      Add('');
    AddAll(textured);
    if (textured.Count > 0) and (plain.Count > 0) then
      Add(indent + StringOfChar('/', 80));
    AddAll(plain);

    if script then
    begin
      if removed.Count > 0 then
      begin
        Add('');
        Add('    // players already connected');
        Add('    for(new i = 0; i < MAX_PLAYERS; i++)');
        Add('    {');
        Add('        if(IsPlayerConnected(i)) OnPlayerConnect(i);');
        Add('    }');
      end;
      Add('    return 1;');
      Add('}');
      Add('');
      Add('public OnFilterScriptExit()');
      Add('{');
      for i := 0 to vehicles.Count - 1 do
        Add(Format('    DestroyVehicle(carvid_%d);', [i]));
      if (objects > 0) and (call = ecObject) then
        Add('    for(new i = 0; i < sizeof(mapobjects); i++) DestroyObject(mapobjects[i]);');
      Add('    return 1;');
      Add('}');
      if removed.Count > 0 then
      begin
        Add('');
        Add('public OnPlayerConnect(playerid)');
        Add('{');
        AddAll(removed);
        Add('    return 1;');
        Add('}');
      end;
    end;
    Result := out_.Text;
  finally
    out_.Free;
    removed.Free;
    vehicles.Free;
    textured.Free;
    plain.Free;
    positions.Free;
  end;
end;

{ ---- Twnd_export ---- }

constructor Twnd_export.Create(AOwner: TComponent);
const
  FILES: array[boolean] of string = ('.txt', '.pwn');
  CALLS: array[TExportCall] of string = ('CreateObject', 'CreateDynamicObject', 'CreateDynamicObjectEx');
  WIDTHS: array[TExportCall] of integer = (92, 136, 146);
  LEFT_ = 48;
var
  c: TExportCall;
  s: boolean;
  x: integer;

  function text(const caption_: string; x, y: integer; color: TColor): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent     := FBody;
    Result.Caption    := caption_;
    Result.Font.Color := color;
    Result.SetBounds(x, y, 200, 16);
  end;

begin
  inherited Create(AOwner);
  Title := Tr('Export Map');
  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  text(Tr('File'), 2, 12, OVERLAY_DIM);
  x := LEFT_;
  for s := True downto False do
  begin
    FFiles[s] := MakeButton(FBody, FILES[s], FileClick);
    FFiles[s].Tag := Ord(s);
    FFiles[s].SetBounds(x, 9, 60, 22);
    Inc(x, 64);
  end;
  FAbout := text('', x + 8, 12, OVERLAY_DIM);

  text(Tr('Code'), 2, 44, OVERLAY_DIM);
  x := LEFT_;
  for c := Low(c) to High(c) do
  begin
    FCalls[c] := MakeButton(FBody, CALLS[c], CallClick);
    FCalls[c].Tag := Ord(c);
    FCalls[c].SetBounds(x, 41, WIDTHS[c], 22);
    Inc(x, WIDTHS[c] + 1);
  end;

  text(Tr('Draw distance'), 2, 78, OVERLAY_DIM);
  FDistance := TEdit.Create(Self);
  FDistance.Parent := FBody;
  StyleField(FDistance);
  FDistance.SetBounds(92, 77, 60, 19);
  text(Tr('for objects without their own'), 160, 78, OVERLAY_DIM);

  FTagName := text(Tr('Variable tag'), 2, 108, OVERLAY_DIM);
  FTag := TEdit.Create(Self);
  FTag.Parent := FBody;
  StyleField(FTag);
  FTag.SetBounds(92, 107, 140, 19);
  FTag.TextHint := Tr('no tag');
  FTag.OnChange := TagChange;
  FTagView := text('', 240, 108, OVERLAY_DIM);
  FTagView.ShowAccelChar := False;

  FCount := text('', 2, 142, OVERLAY_TEXT);
  FStatics := text('', 2, 180, OVERLAY_MARK);
  with TDarkButton.Make(FBody, Tr('Export...'), PANEL_WIDTH - 16 - 110, 174, 110, 30, ExportClick) do
    Primary := True;

  FScript := True;
  FCall   := ecDynamic;
  FDistance.Text := IntToStr(DEFAULT_DISTANCE);
  FTag.Text := DEFAULT_TAG;
  LoadChoice;
end;

procedure Twnd_export.Open;
begin
  with CountMap do
    FCount.Caption := Format(Tr('%d objects, %d vehicles, %d removed buildings, %d raw positions'), [objects, vehicles, removed, positions]);
  ShowChoice;
  if wnd_main.Dock(Self, PANEL_WIDTH, PANEL_HEIGHT) = False then
    ShowCentered(GtaEditor.GlPanel, PANEL_WIDTH, PANEL_HEIGHT);
end;

procedure Twnd_export.ShowChoice;
const
  ABOUT: array[boolean] of string = {tr} ('Code only, to paste into a script', 'Filterscript, ready to compile');
var
  c: TExportCall;
  statics: integer;
begin
  MarkButton(FFiles[True], FScript);
  MarkButton(FFiles[False], not FScript);
  FAbout.Caption := Tr(ABOUT[FScript]);
  for c := Low(c) to High(c) do
    MarkButton(FCalls[c], c = FCall);
  FTag.Visible     := FCall <> ecObject;
  FTagName.Visible := FTag.Visible;
  FTagView.Visible := FTag.Visible;
  TagChange(nil);
  statics := CountMap.statics;
  FStatics.Visible := (FCall = ecObject) and (statics > 0);
  FStatics.Caption := Format(Tr('Static objects (%d) need CreateDynamicObject'), [statics]);
end;

// Ensena como quedara la variable.
procedure Twnd_export.TagChange(Sender: TObject);
var
  tag: string;
begin
  if CleanTag(FTag.Text, tag) then
    FTagView.Caption := 'new ' + tag + DYNAMIC_VARIABLE + ';'
  else
    FTagView.Caption := Tr('Only letters, numbers, _ and @');
end;

procedure Twnd_export.FileClick(Sender: TObject);
begin
  FScript := TLabel(Sender).Tag = Ord(True);
  ShowChoice;
end;

procedure Twnd_export.CallClick(Sender: TObject);
begin
  FCall := TExportCall(TLabel(Sender).Tag);
  ShowChoice;
end;

function Twnd_export.Distance: single;
var
  value: array[0..0] of double;
begin
  Result := DEFAULT_DISTANCE;
  if (ReadNumbers(FDistance.Text, value) = 1) and (value[0] > 0) then
    Result := value[0];
end;

function Twnd_export.KeyPress_(key: word): boolean;
begin
  Result := key = VK_RETURN;
  if Result then
    ExportClick(nil);
end;

// Lo elegido se recuerda de una vez para otra.
procedure Twnd_export.LoadChoice;
var
  reg: TRegistry;
  c: TExportCall;
begin
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, False) and reg.ValueExists('export_folder') then
    begin
      FFolder := reg.ReadString('export_folder');
      FScript := reg.ReadString('export_file') <> 'txt';
      FDistance.Text := reg.ReadString('export_distance');
      if reg.ValueExists('export_tag') then
        FTag.Text := reg.ReadString('export_tag');
      for c := Low(c) to High(c) do
        if reg.ReadString('export_code') = CODES[c] then
          FCall := c;
    end;
  finally
    reg.Free;
  end;
end;

procedure Twnd_export.SaveChoice;
const
  FILES: array[boolean] of string = ('txt', 'pwn');
var
  reg: TRegistry;
begin
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
    begin
      reg.WriteString('export_folder', FFolder);
      reg.WriteString('export_file', FILES[FScript]);
      reg.WriteString('export_code', CODES[FCall]);
      reg.WriteString('export_distance', FDistance.Text);
      reg.WriteString('export_tag', FTag.Text);
    end;
  finally
    reg.Free;
  end;
end;

// Pide el archivo. Si al nombre se le pone la otra extension, manda esa.
function Twnd_export.AskFile(out filename: string; out script: boolean): boolean;
const
  FILTERS: array[boolean] of string = {tr} ('Pawn code (*.txt)|*.txt', 'Filterscript (*.pwn)|*.pwn');
  EXTS: array[boolean] of string = ('txt', 'pwn');
var
  dialog: TSaveDialog;
  ext: string;
begin
  Result := False;
  script := FScript;
  dialog := TSaveDialog.Create(nil);
  try
    dialog.Title      := Tr('Export Map');
    dialog.InitialDir := FFolder;
    if (FFolder = '') or (DirectoryExistsUTF8(FFolder) = False) then
      dialog.InitialDir := GtaEditor.mapsfolder;
    dialog.FileName   := ChangeFileExt(ExtractFileName(currentmap), '');
    dialog.Filter     := Tr(FILTERS[FScript]);
    dialog.DefaultExt := EXTS[FScript];
    dialog.Options    := dialog.Options + [ofOverwritePrompt, ofNoChangeDir, ofPathMustExist];
    if dialog.Execute = False then
      exit;
    filename := dialog.FileName;
  finally
    dialog.Free;
  end;
  ext := LowerCase(ExtractFileExt(filename));
  if (ext = '.pwn') or (ext = '.txt') then
    script := ext = '.pwn'
  else
  begin
    // Windows deja pasar 'mapa.v2'; el nombre nuevo no lo ha preguntado el
    filename := filename + '.' + EXTS[FScript];
    if FileExistsUTF8(filename) and (MessageDlg(ExtractFileName(filename) + Tr(' already exists. Replace it?'), mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
      exit;
  end;
  Result := True;
end;

procedure Twnd_export.ExportClick(Sender: TObject);
var
  filename, tag: string;
  script: boolean;
  list: TStringList;
begin
  with CountMap do
    if objects + vehicles + removed + positions = 0 then
    begin
      MessageDlg(Tr('The map is empty: there is nothing to export.'), mtInformation, [mbOK], 0);
      exit;
    end;
  if (CleanTag(FTag.Text, tag) = False) and (FCall <> ecObject) then
  begin
    MessageDlg(Tr('That variable tag is not valid: use only letters, numbers, _ and @, and do not start with a number.'), mtInformation, [mbOK], 0);
    exit;
  end;
  if AskFile(filename, script) = False then
    exit;

  list := TStringList.Create;
  try
    try
      list.Text := ExportCode(script, FCall, Distance, ChangeFileExt(ExtractFileName(filename), ''), tag);
      list.SaveToFile(filename);
    except
      on e: Exception do
      begin
        MessageDlg(Tr('The map could not be exported.') + LineEnding + e.Message, mtError, [mbOK], 0);
        exit;
      end;
    end;
  finally
    list.Free;
  end;
  FFolder := ExtractFileDir(filename);
  FScript := script;
  SaveChoice;
  HidePanel;
  ShowToast(Tr('Exported to ') + ExtractFileName(filename));
end;

end.
