{ Paneles "Note", "Properties" y "New prefab" de lo seleccionado, que se abren desde "Object options" y
  salen encima de el. Solo valen para objetos creados: los del mapa del juego no se exportan.

    Note        un texto por objeto (TINST.note), que en el codigo es un comentario al final
                de su linea. Se guarda mientras se escribe; Enter o Esc cierran. El cuadro
                crece con el texto. Con varios seleccionados puede llevar un numero detras,
                en el orden en que se eligieron: 'caja' da caja1, caja2... Las piezas de
                un prefab cuentan como uno y llevan la misma. El formato es un
                texto en el que # es el numero ('_#': caja_1; '_##': caja_01).
    New prefab  pide el nombre para guardar como prefab el grupo seleccionado (u_prefabs).
    Properties  de momento, "Static Object" (TINST.isstatic); ver AddObjectCode en u_materials.

  Para otra propiedad: una casilla mas en Twnd_objprops.Create, leerla en Load, nombrarla en
  PropertiesText, que es lo que se ve al senalar el objeto, y llevarla tambien al guardado,
  a deshacer (ExtrasToText) y a copiar y pegar (TCopiedObject). }
unit u_objprops;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, LCLType, LCLIntf, LazUTF8, u_overlay, u_theme, u_Objects;

type
  // Lo comun: su sitio encima de "Object options" y saber cuando cambia la seleccion.
  TObjectBox = class(TOverlayPanel)
  protected
    FBody: TPanel;
    FAbout: TLabel;
    FHeight: integer;
    FKey: string;         // seleccion que se esta editando
    FLoading: boolean;    // los controles cambian solos, no por la persona
    procedure Load; virtual; abstract;   // del objeto activo a los controles
  public
    constructor Create(AOwner: TComponent); override;
    procedure Toggle;
    procedure Sync;       // en cada imagen, con un objeto activo
    procedure HidePanel; override;
  end;

  Twnd_objnote = class(TObjectBox)
  private
    FText: TMemo;
    FRemove, FDone: TLabel;
    FNumbers: TPanel;        // lo de numerar; solo con varios seleccionados
    FNumber: TDarkCheck;
    FFormat: TEdit;
    FSamples: array[0..3] of TLabel;
    FSeen: string;           // lo que habia en los objetos al leerlos o escribirlos
    FRange: string;          // la primera y la ultima nota, si van numeradas
    FMixed: boolean;         // tienen notas distintas, que no son una numeracion
    procedure Fit;
    function Several: boolean;
    function State: string;
    function Suffix(position: integer): string;
    procedure ShowRange;
    procedure Write_;
    procedure ShowFormat;
    procedure LoadChoice;
    procedure SaveChoice;
    procedure NumberChange(Sender: TObject);
    procedure FormatChange(Sender: TObject);
    procedure SampleClick(Sender: TObject);
    procedure TextChange(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure DoneClick(Sender: TObject);
    procedure Finish;
  protected
    procedure Load; override;
  public
    BackToCamera: boolean;   // al acabar vuelve al panel de la camara, de donde se vino
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    function KeyPress_(key: word): boolean; override;
  end;

  Twnd_newprefab = class(TObjectBox)
  private
    FName: TEdit;
    FSave: TLabel;
    procedure SaveClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
  protected
    procedure Load; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    function KeyPress_(key: word): boolean; override;
  end;

  Twnd_objprops = class(TObjectBox)
  private
    FStatic: TDarkCheck;
    procedure StaticChange(Sender: TObject);
  protected
    procedure Load; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

var
  wnd_objnote: Twnd_objnote;
  wnd_objprops: Twnd_objprops;
  wnd_newprefab: Twnd_newprefab;

// Las propiedades cambiadas de un objeto, una por linea; '' si no tiene ninguna.
function PropertiesText(inst: TINST): string;

implementation

uses
  Messages, Windows, Registry, StrUtils, u_edit, u_materials, u_gllabel, u_objtools, u_camerapanel, u_groups, u_prefabs, textparser;

const
  BOX_HEIGHT = 118;
  LINE_HEIGHT = 15;   // de la letra de los paneles
  INNER      = OBJTOOLS_WIDTH - 16;
  NUMBERS_HEIGHT = 54;
  SAMPLES: array[0..3] of string = ('#', '_#', '-#', ' #');   // formatos a un clic

function PropertiesText(inst: TINST): string;
begin
  Result := '';
  if inst.isstatic then
    Result := Tr('Static Object');
end;

function ActiveObject: TINST;
begin
  Result := city.IPL[selipl].InstObjects[selitem];
end;

// Un vehiculo o una posicion guardada: ni texturas ni propiedades de objeto.
function NotAnObject(inst: TINST): boolean;
begin
  Result := InRange(inst.id, 400, 611) or (inst.id = SKIN_ID);
end;

type
  TPicked = record
    ipl, item: integer;
    number: integer;   // desde 0; las piezas de un prefab, el mismo
    inst: TINST;
  end;
  TPickedList = array of TPicked;

// Los objetos creados que hay seleccionados, en el orden en que se eligieron.
function PickedObjects: TPickedList;
var
  i, n, ipl, item, number: integer;
begin
  number := -1;
  SetLength(Result, GtaEditor.lb_selection.Items.Count);
  n := 0;
  for i := 0 to High(Result) do
  begin
    textparser.setworkspace(GtaEditor.lb_selection.Items[i]);
    ipl  := textparser.intindex(0);
    item := textparser.intindex(1);
    if (GtaEditor.objectexists(ipl, item) = False) or (city.IPL[ipl].InstObjects[item].added = False) then
      continue;
    Result[n].ipl  := ipl;
    Result[n].item := item;
    Result[n].inst := city.IPL[ipl].InstObjects[item];
    if (n = 0) or (Result[n].inst.prefab = 0) or (Result[n].inst.prefab <> Result[n - 1].inst.prefab) then
      Inc(number);
    Result[n].number := number;
    Inc(n);
  end;
  SetLength(Result, n);
end;

procedure SetNote(const picked: TPicked; const note: string);
begin
  if picked.inst.note = note then
    exit;
  GtaEditor.makeundo(picked.ipl, picked.item, 1, 'edited');
  picked.inst.note := note;
end;

// El numero escrito con un formato: '_##' y 3 dan '_03'. Sin #, va detras.
function Numbered(const format_: string; number: integer): string;
var
  p, digits: integer;
begin
  p := Pos('#', format_);
  if p = 0 then
    exit(format_ + IntToStr(number));
  digits := 1;
  while (p + digits <= Length(format_)) and (format_[p + digits] = '#') do
    Inc(digits);
  Result := Copy(format_, 1, p - 1) + AddChar('0', IntToStr(number), digits) + Copy(format_, p + digits, MaxInt);
end;

// Si una nota es un texto numerado con ese formato, con el numero que sea, devuelve el
// texto; si no, ''.
function WithoutNumber(const note, format_: string): string;
var
  before, after: string;
  p, last, first: integer;
begin
  Result := '';
  p := Pos('#', format_);
  if p = 0 then
    p := Length(format_) + 1;
  before := Copy(format_, 1, p - 1);
  while (p <= Length(format_)) and (format_[p] = '#') do
    Inc(p);
  after := TrimRight(Copy(format_, p, MaxInt));
  if AnsiEndsStr(after, note) = False then
    exit;
  last  := Length(note) - Length(after);
  first := last;
  while (first > 0) and (note[first] in ['0'..'9']) do
    Dec(first);
  if (first < last) and AnsiEndsStr(before, Copy(note, 1, first)) then
    Result := Copy(note, 1, first - Length(before));
end;

{ ---- TObjectBox ---- }

constructor TObjectBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHeight := BOX_HEIGHT;
  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  FAbout := TLabel.Create(Self);
  FAbout.Parent     := FBody;
  FAbout.Font.Color := OVERLAY_DIM;
end;

procedure TObjectBox.Toggle;
begin
  if Visible then
  begin
    HidePanel;
    exit;
  end;
  if ActiveObject.added = False then
  begin
    ShowToast(Tr('Only for created objects, not the original map'));
    exit;
  end;
  GtaEditor.closepanels(Self);
  FKey := '';
  Sync;
  TopGap := Max(OVERLAY_GAP, GtaEditor.GlPanel.Height - wnd_objtools.Height - FHeight - 2 * OVERLAY_GAP);
  ShowOver(GtaEditor.GlPanel, 0, OBJTOOLS_WIDTH, FHeight);
  Anchors := [akRight, akBottom];
end;

procedure TObjectBox.Sync;
var
  key: string;
begin
  if ActiveObject.added = False then
  begin
    HidePanel;
    exit;
  end;
  key := Format('%d %d %d', [selipl, selitem, GtaEditor.lb_selection.Items.Count]);
  if key <> FKey then
  begin
    FKey := key;
    GtaEditor.makeundogroup;   // lo de otra seleccion se deshace aparte
  end;
  FLoading := True;
  try
    Load;
  finally
    FLoading := False;
  end;
end;

procedure TObjectBox.HidePanel;
begin
  if Visible then
    GtaEditor.makeundogroup;
  inherited HidePanel;
end;

{ ---- Twnd_objnote ---- }

function Twnd_objnote.Several: boolean;
begin
  Result := (GtaEditor.lb_selection.Items.Count > 1) and (PrefabSelected = 0);
end;

// Lo que cambia cuando otro toca las notas: deshacer, otra seleccion...
function Twnd_objnote.State: string;
begin
  Result := FKey + '|' + GtaEditor.lb_selection.Items[0] + '|' + ActiveObject.note;
end;

// Lo que lleva detras la nota del objeto elegido en ese puesto, desde 0.
function Twnd_objnote.Suffix(position: integer): string;
begin
  Result := '';
  if Several and FNumber.Checked then
    Result := Numbered(FFormat.Text, position + 1);
end;

// Prepara la muestra de como han quedado las notas.
procedure Twnd_objnote.ShowRange;

  function Short(const note: string): string;
  const
    ENOUGH = 17;
  begin
    Result := note;
    if UTF8Length(note) > ENOUGH then
      Result := '..' + UTF8Copy(note, UTF8Length(note) - ENOUGH + 3, ENOUGH);
  end;

var
  list: TPickedList;
begin
  FRange := '';
  list   := PickedObjects;
  if Length(list) > 1 then
    if list[0].inst.note <> list[High(list)].inst.note then
      FRange := Short(list[0].inst.note) + '  ...  ' + Short(list[High(list)].inst.note);
end;

// Pone en los objetos la nota escrita.
procedure Twnd_objnote.Write_;
var
  list: TPickedList;
  i: integer;
  text, last: string;
begin
  text := CleanNote(FText.Text);
  list := PickedObjects;
  for i := 0 to High(list) do
    if text = '' then
      SetNote(list[i], '')
    else
    begin
      last := Suffix(list[i].number);
      SetNote(list[i], CleanNote(UTF8Copy(text, 1, NOTE_LENGTH - UTF8Length(last)) + last));
    end;
  FMixed := False;
  FSeen  := State;
  ShowRange;
end;

// Resalta el formato en uso.
procedure Twnd_objnote.ShowFormat;
var
  i: integer;
begin
  for i := 0 to High(FSamples) do
    MarkButton(FSamples[i], FNumber.Checked and (FFormat.Text = SAMPLES[i]));
end;

procedure Twnd_objnote.NumberChange(Sender: TObject);
begin
  if FLoading then
    exit;
  ShowFormat;
  SaveChoice;
  if FMixed then
    exit;   // no pisa notas distintas hasta que se escriba una
  GtaEditor.makeundogroup;
  Write_;
end;

procedure Twnd_objnote.FormatChange(Sender: TObject);
begin
  if FLoading then
    exit;
  FLoading := True;
  FNumber.Checked := True;   // elegir un formato es querer numerar
  FLoading := False;
  NumberChange(Sender);
end;

procedure Twnd_objnote.SampleClick(Sender: TObject);
var
  same: boolean;
begin
  same := FFormat.Text = SAMPLES[TLabel(Sender).Tag];
  FFormat.Text := SAMPLES[TLabel(Sender).Tag];
  if same then
    FormatChange(Sender);   // el campo no avisa si no cambia
end;

// Si se numera y como se recuerda de una vez para otra.
procedure Twnd_objnote.LoadChoice;
var
  reg: TRegistry;
begin
  FLoading := True;
  FNumber.Checked := True;
  FFormat.Text    := SAMPLES[0];
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, False) and reg.ValueExists('note_format') then
    begin
      // el registro quita los espacios de los lados: va entre corchetes
      FFormat.Text    := Copy(reg.ReadString('note_format'), 2, Length(reg.ReadString('note_format')) - 2);
      FNumber.Checked := reg.ReadString('note_number') <> 'no';
    end;
  finally
    reg.Free;
    FLoading := False;
  end;
  ShowFormat;
end;

procedure Twnd_objnote.SaveChoice;
const
  ANSWERS: array[boolean] of string = ('no', 'yes');
var
  reg: TRegistry;
begin
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
    begin
      reg.WriteString('note_format', '[' + FFormat.Text + ']');
      reg.WriteString('note_number', ANSWERS[FNumber.Checked]);
    end;
  finally
    reg.Free;
  end;
end;

constructor Twnd_objnote.Create(AOwner: TComponent);
var
  i: integer;
  dim: TLabel;
begin
  inherited Create(AOwner);
  Title := Tr('Note');
  FText := TMemo.Create(Self);
  FText.Parent := FBody;
  StyleField(FText);
  FText.ScrollBars  := ssNone;
  FText.WordWrap    := True;
  FText.WantReturns := False;   // Enter cierra
  FText.SetBounds(2, 6, INNER - 4, LINE_HEIGHT + 4);
  FText.MaxLength := NOTE_LENGTH;
  FText.OnChange  := TextChange;
  FAbout.SetBounds(2, 32, INNER - 4, 16);
  FRemove := MakeButton(FBody, Tr('Remove'), RemoveClick);
  FRemove.SetBounds(INNER - 140, 54, 68, 22);
  FDone := MakeButton(FBody, Tr('Done'), DoneClick);
  FDone.SetBounds(INNER - 68, 54, 68, 22);

  FNumbers := TPanel.Create(Self);
  FNumbers.Parent      := FBody;
  FNumbers.BevelOuter  := bvNone;
  FNumbers.ParentColor := True;
  FNumbers.Visible     := False;
  FNumbers.SetBounds(0, 54, INNER, NUMBERS_HEIGHT);
  FNumber := TDarkCheck.Make(FNumbers, Tr('Number them in the order selected'), 2, 0, INNER - 4, NumberChange);
  for i := 0 to High(FSamples) do
  begin
    FSamples[i] := MakeButton(FNumbers, 'a' + Numbered(SAMPLES[i], 1), SampleClick);
    FSamples[i].Tag := i;
    FSamples[i].SetBounds(i * 40, 24, 36, 20);
  end;
  dim := TLabel.Create(Self);
  dim.Parent     := FNumbers;
  dim.Font.Color := OVERLAY_DIM;
  dim.Caption    := Tr('Custom');
  dim.SetBounds(168, 26, 46, 16);
  FFormat := TEdit.Create(Self);
  FFormat.Parent := FNumbers;
  StyleField(FFormat);
  FFormat.MaxLength := 12;
  FFormat.SetBounds(216, 25, INNER - 218, 18);
  FFormat.OnChange := FormatChange;
  LoadChoice;
end;

// Da al campo las lineas que ocupa el texto. Lo de debajo baja con el, y el panel crece
// hacia arriba para no tapar "Object options".
procedure Twnd_objnote.Fit;
var
  extra, numbers: integer;
begin
  if Visible = False then
    exit;   // aun no hay donde medirlo
  extra   := (Max(1, SendMessage(FText.Handle, EM_GETLINECOUNT, 0, 0)) - 1) * LINE_HEIGHT;
  numbers := 0;
  if Several then
    numbers := NUMBERS_HEIGHT;
  FNumbers.Visible := Several;
  if FHeight = BOX_HEIGHT + extra + numbers then
    exit;
  FHeight := BOX_HEIGHT + extra + numbers;
  SetBounds(Left, Top + Height - FHeight, Width, FHeight);
  FText.Height := LINE_HEIGHT + 4 + extra;
  FAbout.Top   := 32 + extra;
  FNumbers.Top := 54 + extra;
  FRemove.Top  := 54 + extra + numbers;
  FDone.Top    := 54 + extra + numbers;
  // al partirse la linea, el campo aun pequeno habia escondido la primera
  SendMessage(FText.Handle, EM_LINESCROLL, 0, -FText.Lines.Count - 99);
end;

procedure Twnd_objnote.Open;
begin
  BackToCamera := False;
  Toggle;
  if Visible then
  begin
    Fit;
    FText.SetFocus;
    FText.SelStart := Length(FText.Text);
  end;
end;

procedure Twnd_objnote.Load;
var
  about, note, base: string;
  list: TPickedList;
  i: integer;
  same, inorder, loose: boolean;
begin
  if State <> FSeen then
  begin
    FSeen := State;
    list  := PickedObjects;
    note  := ActiveObject.note;
    // el texto comun de unas notas ya numeradas: en este orden o, si no, en otro
    base := '';
    for i := 0 to High(list) do
      if list[i].inst = ActiveObject then
        base := Copy(note, 1, Length(note) - Length(Suffix(list[i].number)));
    same    := True;
    inorder := base <> '';
    loose   := WithoutNumber(note, FFormat.Text) <> '';
    for i := 0 to High(list) do
    begin
      same    := same and (list[i].inst.note = note);
      inorder := inorder and (list[i].inst.note = CleanNote(base + Suffix(list[i].number)));
      loose   := loose and (WithoutNumber(list[i].inst.note, FFormat.Text) = WithoutNumber(note, FFormat.Text));
    end;
    FMixed := (same or inorder or loose) = False;
    if (same = False) and inorder then
      note := base
    else if (same = False) and loose then
      note := WithoutNumber(note, FFormat.Text);
    if CleanNote(FText.Text) <> note then
      FText.Text := note;
    ShowRange;
    Fit;
  end;

  about := Tr('Exported as a comment in the code');
  if Several then
  begin
    about := Format(Tr('For the %d selected objects'), [GtaEditor.lb_selection.Items.Count]);
    if FRange <> '' then
      about := FRange;
  end;
  if FMixed then
    about := Tr('They have different notes; typing replaces them');
  if FAbout.Caption <> about then
    FAbout.Caption := about;
end;

procedure Twnd_objnote.TextChange(Sender: TObject);
begin
  if FLoading then
    exit;
  Fit;
  Write_;
end;

procedure Twnd_objnote.RemoveClick(Sender: TObject);
var
  list: TPickedList;
  i: integer;
begin
  list := PickedObjects;
  for i := 0 to High(list) do
    SetNote(list[i], '');
  HidePanel;
end;

procedure Twnd_objnote.Finish;
begin
  HidePanel;
  if BackToCamera and ((wnd_camera = nil) or (wnd_camera.Visible = False)) then
    GtaEditor.cameraiconClick(nil);
  BackToCamera := False;
end;

procedure Twnd_objnote.DoneClick(Sender: TObject);
begin
  Finish;
end;

function Twnd_objnote.KeyPress_(key: word): boolean;
begin
  Result := key = VK_RETURN;
  if Result then
    Finish;
end;

{ ---- Twnd_newprefab ---- }

constructor Twnd_newprefab.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Title := Tr('New prefab');
  FName := TEdit.Create(Self);
  FName.Parent := FBody;
  StyleField(FName);
  FName.MaxLength := PREFAB_NAME_LENGTH;
  FName.TextHint  := Tr('Name');
  FName.SetBounds(2, 6, INNER - 4, 19);
  FAbout.SetBounds(2, 32, INNER - 4, 16);
  MakeButton(FBody, Tr('Cancel'), CancelClick).SetBounds(INNER - 140, 54, 68, 22);
  FSave := MakeButton(FBody, Tr('Save'), SaveClick);
  FSave.SetBounds(INNER - 68, 54, 68, 22);
end;

// Propone el nombre del grupo.
procedure Twnd_newprefab.Open;
var
  id: integer;
begin
  Toggle;
  if Visible = False then
    exit;
  if GroupAction(id) = gaUngroup then
    FName.Text := CleanPrefabName(Groups[id - 1].name);
  FName.SetFocus;
  FName.SelectAll;
end;

procedure Twnd_newprefab.Load;
var
  id: integer;
  about, save: string;
begin
  if GroupAction(id) <> gaUngroup then
  begin
    HidePanel;   // ya no es un grupo entero
    exit;
  end;
  save  := Tr('Save');
  about := Format(Tr('%d objects, placed from now on as one'), [Groups[id - 1].count]);
  if CleanPrefabName(FName.Text) = '' then
    about := Tr('It needs a name')
  else if FindPrefab(CleanPrefabName(FName.Text)) <> nil then
  begin
    save  := Tr('Replace');
    about := Tr('Already saved. The ones on the map stay as they are');
  end;
  if FAbout.Caption <> about then
    FAbout.Caption := about;
  if FSave.Caption <> save then
    FSave.Caption := save;
end;

procedure Twnd_newprefab.SaveClick(Sender: TObject);
var
  name, error: string;
begin
  name := CleanPrefabName(FName.Text);
  if name = '' then
    exit;
  HidePanel;
  if CreatePrefab(name, error) then
    ShowToast(name + Tr(' saved. It is in Object Finder, Prefabs'))
  else
    MessageDlg(Tr('The prefab could not be saved.') + LineEnding + error, mtError, [mbOK], 0);
end;

procedure Twnd_newprefab.CancelClick(Sender: TObject);
begin
  HidePanel;
end;

function Twnd_newprefab.KeyPress_(key: word): boolean;
begin
  Result := key = VK_RETURN;
  if Result then
    SaveClick(nil);
end;

{ ---- Twnd_objprops ---- }

constructor Twnd_objprops.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Title   := Tr('Properties');
  FStatic := TDarkCheck.Make(FBody, Tr('Static Object'), 2, 6, INNER - 4, StaticChange);
  FAbout.SetBounds(2, 32, INNER - 4, 32);
end;

procedure Twnd_objprops.Load;
var
  about: string;
begin
  if FStatic.Checked <> ActiveObject.isstatic then
    FStatic.Checked := ActiveObject.isstatic;
  if FStatic.Enabled = NotAnObject(ActiveObject) then
    FStatic.Enabled := not FStatic.Enabled;
  if NotAnObject(ActiveObject) then
    about := Tr('Only objects can be static')
  else
    about := Tr('Streamer_ToggleItemStatic in the code.') + LineEnding + Tr('Needs CreateDynamicObject or Ex.');
  if FAbout.Caption <> about then
    FAbout.Caption := about;
end;

procedure Twnd_objprops.StaticChange(Sender: TObject);
var
  list: TPickedList;
  i: integer;
begin
  if FLoading then
    exit;
  GtaEditor.makeundogroup;   // cada clic se deshace aparte
  list := PickedObjects;
  for i := 0 to High(list) do
    if (NotAnObject(list[i].inst) = False) and (list[i].inst.isstatic <> FStatic.Checked) then
    begin
      GtaEditor.makeundo(list[i].ipl, list[i].item, 1, 'edited');
      list[i].inst.isstatic := FStatic.Checked;
    end;
  GtaEditor.makeundogroup;
end;

end.
