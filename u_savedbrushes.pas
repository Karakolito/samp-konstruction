{ Pinceles guardados: sus ajustes y sus objetos, con lo que lleva puesto cada uno.

  Van uno por archivo en la carpeta Brushes del juego; para compartir uno basta con copiar su
  archivo. Dentro hay lineas nombre=valor (TObjectBrush.SaveTo).

  Twnd_savedbrushes es la ventana "Saved brushes", que sale junto al panel "Brush": arriba se
  guarda el pincel actual con un nombre, y cada uno de los guardados se puede cargar, renombrar o
  borrar. Relee la carpeta al abrirse. }
unit u_savedbrushes;

{$mode delphi}

interface

uses
  Classes, SysUtils, Math, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, LCLType,
  u_overlay, u_brush;

const
  SAVED_ROWS = 5;

type
  TSavedBrush = class
    name: string;            // UTF-8; es tambien el nombre del archivo
    brush: TObjectBrush;     // no pinta: solo guarda lo leido y sus miniaturas
    constructor Create;
    destructor Destroy; override;
  end;

  TSavedRow = record
    back: TPanel;
    card: TPaintBox;
    load, rename, remove: TLabel;
  end;

  Twnd_savedbrushes = class(TOverlayPanel)
  private
    FList: TList;            // de TSavedBrush, por nombre
    FBody: TPanel;
    FName: TEdit;
    FSave, FEmpty, FMore: TLabel;
    FRows: array[0..SAVED_ROWS - 1] of TSavedRow;
    FFirst: integer;         // el de la primera fila
    procedure ClearList;
    procedure ReadFolder;
    function Find(const name: string): TSavedBrush;
    function RowBrush(row: TObject): TSavedBrush;
    function CurrentIsSaved: boolean;
    procedure ShowRows;
    procedure NameChange(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure LoadClick(Sender: TObject);
    procedure RenameClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure CardPaint(Sender: TObject);
    procedure Scroll(delta: integer);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Open;
    procedure Sync;          // en cada imagen: prepara las miniaturas, una cada vez
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_savedbrushes: Twnd_savedbrushes;

implementation

uses
  LazUTF8, LazFileUtils, u_edit, u_brushpanel, u_gllabel, u_prefabs;

const
  EXTENSION = '.brush';
  PANEL_W   = 330;
  INNER     = PANEL_W - 16;
  LIST_TOP  = 40;
  ROW_H     = 88;
  THUMB     = 40;
  IMAGES    = 7;       // miniaturas que caben en una fila
  BODY_H    = LIST_TOP + SAVED_ROWS * ROW_H + 22;

function Folder: string;
begin
  Result := ExtractFilePath(GtaEditor.mapsfolder) + 'Brushes\';
end;

function FileOf(const name: string): string;
begin
  Result := Folder + name + EXTENSION;
end;

{ TSavedBrush }

constructor TSavedBrush.Create;
begin
  brush := TObjectBrush.Create;
end;

destructor TSavedBrush.Destroy;
begin
  brush.Free;
  inherited;
end;

function ByName(a, b: pointer): integer;
begin
  Result := UTF8CompareText(TSavedBrush(a).name, TSavedBrush(b).name);
end;

{ Twnd_savedbrushes }

constructor Twnd_savedbrushes.Create(AOwner: TComponent);
var
  i: integer;

  function text(const caption_: string; x, y: integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent     := FBody;
    Result.Caption    := caption_;
    Result.Font.Color := OVERLAY_DIM;
    Result.SetBounds(x, y, 200, 16);
  end;

  function button(row: integer; const caption_: string; x, w: integer; click: TNotifyEvent): TLabel;
  begin
    Result := MakeButton(FRows[row].back, caption_, click);
    Result.SetBounds(x, 4, w, 20);
    Result.Color := OVERLAY_BACK;
    Result.Tag   := row;
  end;

begin
  inherited Create(AOwner);
  Title   := 'Saved brushes';
  OnWheel := Scroll;
  FList   := TList.Create;

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  FName := TEdit.Create(Self);
  FName.Parent := FBody;
  StyleField(FName);
  FName.MaxLength := PREFAB_NAME_LENGTH;
  FName.TextHint  := 'Name for the current brush';
  FName.OnChange  := NameChange;
  FName.SetBounds(2, 8, INNER - 80, 19);
  FSave := MakeButton(FBody, 'Save', SaveClick);
  FSave.Hint     := 'Saves the settings and the objects of the brush, with all they have';
  FSave.ShowHint := True;
  FSave.SetBounds(INNER - 72, 7, 72, 21);

  for i := 0 to SAVED_ROWS - 1 do
    with FRows[i] do
    begin
      back := TPanel.Create(Self);
      back.Parent     := FBody;
      back.BevelOuter := bvNone;
      back.Color      := OVERLAY_FIELD;
      back.SetBounds(0, LIST_TOP + i * ROW_H, INNER, ROW_H - 4);
      card := TPaintBox.Create(Self);
      card.Parent   := back;
      card.Align    := alClient;
      card.Tag      := i;
      card.OnPaint  := CardPaint;
      load   := button(i, 'Load', INNER - 138, 48, LoadClick);
      rename := button(i, 'Rename', INNER - 86, 56, RenameClick);
      remove := button(i, #$C3#$97, INNER - 26, 22, DeleteClick);
      remove.Hint     := 'Delete it';
      remove.ShowHint := True;
    end;
  FEmpty := text('None yet. Write a name above and press Save.', 8, LIST_TOP + 8);
  FMore  := text('', 2, LIST_TOP + SAVED_ROWS * ROW_H + 2);
end;

destructor Twnd_savedbrushes.Destroy;
begin
  ClearList;
  FList.Free;
  inherited;
end;

procedure Twnd_savedbrushes.Open;
begin
  ReadFolder;
  NameChange(nil);
  ShowRows;
  ShowOver(GtaEditor.GlPanel, wnd_brush.Width + 6, PANEL_W, BODY_H + 40);
end;

{ ---- Los archivos ---- }

procedure Twnd_savedbrushes.ClearList;
var
  i: integer;
begin
  for i := 0 to FList.Count - 1 do
    TSavedBrush(FList[i]).Free;
  FList.Clear;
end;

// Los que no se pueden leer o no tienen ningun objeto no salen.
procedure Twnd_savedbrushes.ReadFolder;
var
  found: TSearchRec;
  lines: TStringList;
  saved: TSavedBrush;
begin
  ClearList;
  lines := TStringList.Create;
  try
    if FindFirstUTF8(Folder + '*' + EXTENSION, faAnyFile, found) = 0 then
      repeat
        if found.Attr and faDirectory <> 0 then
          continue;
        saved := TSavedBrush.Create;
        saved.name := ChangeFileExt(found.Name, '');
        try
          lines.LoadFromFile(Folder + found.Name);
          saved.brush.LoadFrom(lines);
        except
          on Exception do
            saved.brush.Clear;
        end;
        if Length(saved.brush.Kinds) > 0 then
          FList.Add(saved)
        else
          saved.Free;
      until FindNextUTF8(found) <> 0;
    FindCloseUTF8(found);
  finally
    lines.Free;
  end;
  FList.Sort(ByName);
end;

function Twnd_savedbrushes.Find(const name: string): TSavedBrush;
var
  i: integer;
begin
  Result := nil;
  for i := 0 to FList.Count - 1 do
    if UTF8CompareText(TSavedBrush(FList[i]).name, name) = 0 then
      exit(TSavedBrush(FList[i]));
end;

// El de la fila de ese control.
function Twnd_savedbrushes.RowBrush(row: TObject): TSavedBrush;
begin
  Result := TSavedBrush(FList[FFirst + TControl(row).Tag]);
end;

// Si el pincel de ahora no se perderia al cargar otro.
function Twnd_savedbrushes.CurrentIsSaved: boolean;
var
  i: integer;
  mine, other: TStringList;
begin
  Result := Length(Painter.Kinds) = 0;
  mine   := TStringList.Create;
  other  := TStringList.Create;
  try
    Painter.SaveTo(mine);
    for i := 0 to FList.Count - 1 do
    begin
      TSavedBrush(FList[i]).brush.SaveTo(other);
      Result := Result or (mine.Text = other.Text);
    end;
  finally
    mine.Free;
    other.Free;
  end;
end;

procedure Twnd_savedbrushes.SaveClick(Sender: TObject);
var
  lines: TStringList;
  name, error: string;
begin
  name := CleanPrefabName(FName.Text);
  if (name = '') or (Length(Painter.Kinds) = 0) then
  begin
    if name = '' then
      ShowToast('Write a name for the brush')
    else
      ShowToast('First add an object to the brush');
    exit;
  end;
  error := '';
  lines := TStringList.Create;
  try
    Painter.SaveTo(lines);
    try
      ForceDirectories(Folder);
      lines.SaveToFile(FileOf(name) + '.tmp');   // si falla a medias, no estropea el que hubiera
      if FileExistsUTF8(FileOf(name)) then
        DeleteFileUTF8(FileOf(name));
      if RenameFileUTF8(FileOf(name) + '.tmp', FileOf(name)) = False then
        error := 'The file could not be written';
    except
      on E: Exception do
        error := E.Message;
    end;
  finally
    lines.Free;
  end;
  if error <> '' then
  begin
    MessageDlg('The brush could not be saved.' + LineEnding + error, mtError, [mbOK], 0);
    exit;
  end;
  ReadFolder;
  FFirst := Max(FFirst, FList.IndexOf(Find(name)) - SAVED_ROWS + 1);    // que se vea
  FFirst := Min(FFirst, Max(0, FList.IndexOf(Find(name))));
  FName.Text := name;
  NameChange(nil);
  ShowRows;
  GtaEditor.ActiveControl := GtaEditor.GlPanel;
  ShowToast(name + ' saved');
end;

procedure Twnd_savedbrushes.LoadClick(Sender: TObject);
var
  saved: TSavedBrush;
  lines: TStringList;
  count: integer;
begin
  saved := RowBrush(Sender);
  if (CurrentIsSaved = False) and (MessageDlg('Load ' + saved.name + '?' + LineEnding +
    'The brush you have now is not saved and will be replaced.', mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes) then
    exit;
  lines := TStringList.Create;
  try
    saved.brush.SaveTo(lines);
    Painter.LoadFrom(lines);
  finally
    lines.Free;
  end;
  count := Length(Painter.Kinds);
  Painter.RemoveMissing;
  FName.Text := saved.name;
  wnd_brush.Reload;
  GtaEditor.saveeditorinfo;
  if count = Length(Painter.Kinds) then
    ShowToast(saved.name + ' loaded')
  else
    ShowToast(Format('%s loaded, without %d objects that this game does not have', [saved.name, count - Length(Painter.Kinds)]));
end;

procedure Twnd_savedbrushes.RenameClick(Sender: TObject);
var
  saved, other: TSavedBrush;
  name: string;
begin
  saved := RowBrush(Sender);
  name  := saved.name;
  if InputQuery('Rename brush', 'New name', name) = False then
    exit;
  name  := CleanPrefabName(name);
  other := Find(name);
  if name = '' then
    MessageDlg('It needs a name.', mtInformation, [mbOK], 0)
  else if (other <> nil) and (other <> saved) then
    MessageDlg('Another brush has that name.', mtInformation, [mbOK], 0)
  else if (name <> saved.name) and (RenameFileUTF8(FileOf(saved.name), FileOf(name)) = False) then
    MessageDlg('The file could not be renamed.', mtError, [mbOK], 0);
  ReadFolder;
  NameChange(nil);
  ShowRows;
end;

procedure Twnd_savedbrushes.DeleteClick(Sender: TObject);
var
  saved: TSavedBrush;
begin
  saved := RowBrush(Sender);
  if MessageDlg('Delete the brush ' + saved.name + '? This cannot be undone.', mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then
    exit;
  if DeleteFileUTF8(FileOf(saved.name)) = False then
    MessageDlg('The file could not be deleted.', mtError, [mbOK], 0);
  ReadFolder;
  NameChange(nil);
  ShowRows;
end;

{ ---- La ventana ---- }

procedure Twnd_savedbrushes.NameChange(Sender: TObject);
begin
  FSave.Caption := 'Save';
  if Find(CleanPrefabName(FName.Text)) <> nil then
    FSave.Caption := 'Replace';
end;

procedure Twnd_savedbrushes.ShowRows;
var
  i: integer;
begin
  FFirst := EnsureRange(FFirst, 0, Max(0, FList.Count - SAVED_ROWS));
  for i := 0 to SAVED_ROWS - 1 do
  begin
    FRows[i].back.Visible := FFirst + i < FList.Count;
    FRows[i].card.Invalidate;
  end;
  FEmpty.Visible := FList.Count = 0;
  FMore.Visible  := FList.Count > SAVED_ROWS;
  FMore.Caption  := Format('%d to %d of %d. The mouse wheel shows the rest.', [FFirst + 1, FFirst + SAVED_ROWS, FList.Count]);
end;

procedure Twnd_savedbrushes.Sync;
var
  i, k: integer;
  brush: TObjectBrush;
begin
  for i := FFirst to Min(FList.Count, FFirst + SAVED_ROWS) - 1 do
  begin
    brush := TSavedBrush(FList[i]).brush;
    for k := 0 to Min(Length(brush.Kinds), IMAGES) - 1 do
      if brush.Kinds[k].ready = False then
      begin
        brush.Prepare(k);
        FRows[i - FFirst].card.Invalidate;
        exit;
      end;
  end;
end;

procedure Twnd_savedbrushes.CardPaint(Sender: TObject);
var
  box: TPaintBox;
  saved: TSavedBrush;
  style: TTextStyle;
  about: string;
  i, count: integer;
begin
  box := TPaintBox(Sender);
  if FFirst + box.Tag >= FList.Count then
    exit;
  saved := RowBrush(Sender);
  count := Length(saved.brush.Kinds);
  about := Format('%d objects', [count]);
  if count = 1 then
    about := '1 object';
  about := about + Format(', size %d, strength %d%%', [saved.brush.Radius, saved.brush.Strength]);
  if count > IMAGES then
    about := about + Format('. The first %d:', [IMAGES]);
  with box.Canvas do
  begin
    Font        := FBody.Font;
    Font.Color  := OVERLAY_TEXT;
    Font.Style  := [fsBold];
    Brush.Color := OVERLAY_FIELD;
    FillRect(box.ClientRect);
    style := TextStyle;
    style.Layout      := tlCenter;
    style.SingleLine  := True;
    style.EndEllipsis := True;
    style.Clipping    := True;
    style.Opaque      := False;
    style.ShowPrefix  := False;
    TextRect(Rect(8, 4, INNER - 144, 24), 8, 4, saved.name, style);
    Font.Style := [];
    Font.Color := OVERLAY_DIM;
    TextRect(Rect(8, 24, INNER - 8, 40), 8, 24, about, style);
    for i := 0 to Min(count, IMAGES) - 1 do
      if saved.brush.Kinds[i].image <> nil then
        Draw(8 + i * (THUMB + 3), 41, saved.brush.Kinds[i].image);
  end;
end;

procedure Twnd_savedbrushes.Scroll(delta: integer);
begin
  FFirst := FFirst - Sign(delta);
  ShowRows;
end;

function Twnd_savedbrushes.KeyPress_(key: word): boolean;
begin
  Result := (key = VK_RETURN) and (GtaEditor.ActiveControl = FName);
  if Result then
    SaveClick(nil);
end;

end.
