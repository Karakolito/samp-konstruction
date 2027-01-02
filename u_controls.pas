{ "Controls" del menu: todo lo que hacen el teclado y el raton, por secciones, y donde se cambian las
  teclas (ver u_hotkeys). Un clic en una tecla espera la nueva; Esc la deja como estaba, y el
  clic derecho pone la de fabrica. Las cambiadas salen en amarillo.

  Mientras espera, TGtaEditor.FormKeyDown le da cada tecla a Capture antes que a nadie. }
unit u_controls;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Graphics, Controls, StdCtrls, ExtCtrls, LCLType, u_overlay, u_hotkeys, u_mainpanels;

type
  TKeySection = class(TOverlayPanel)
  private
    FY: integer;                 // donde va la fila siguiente
    procedure AddRow(key: TLabel; const text: string);
    procedure AddKey(const key, text: string);     // no se puede cambiar
  end;

  Twnd_controls = class(TMenuSections)
  private
    FFirst: TKeySection;         // los avisos y "Reset all"
    FKeys: array[THotkey] of TLabel;
    FStatus: TLabel;
    FWaiting: THotkey;           // la que se cambia, o hkNone
    function Start(const title_: string): TKeySection;
    procedure Finish(s: TKeySection);
    procedure AddBinds(s: TKeySection; first, last: THotkey);
    procedure KeyClick(Sender: TObject);
    procedure KeyDown_(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ResetClick(Sender: TObject);
    procedure Assign_(hk: THotkey; combo: integer);
    procedure Wait(hk: THotkey);
    procedure Say(const text: string; warning: boolean);
    procedure ShowKeys;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Opening; override;
    procedure Closed; override;
    function Capture(key: word; shift: TShiftState): boolean;   // True si la esperaba
  end;

var
  wnd_controls: Twnd_controls;

implementation

uses
  Dialogs;

const
  SECTION   = 306;
  LEFT_     = 10;
  KEY_WIDTH = 106;
  ROW       = 24;
  HOW_TO    = {tr} 'Click a key to change it; right-click puts back the default one.';

{ TKeySection }

procedure TKeySection.AddRow(key: TLabel; const text: string);
var
  words: TLabel;
begin
  key.SetBounds(LEFT_, FY, KEY_WIDTH - 8, ROW - 4);
  words := TLabel.Create(Self);
  words.Parent     := Self;
  words.Caption    := text;
  words.Font.Color := OVERLAY_DIM;
  words.SetBounds(LEFT_ + KEY_WIDTH, FY + 2, SECTION - LEFT_ - KEY_WIDTH - 10, 16);
  Inc(FY, ROW);
end;

procedure TKeySection.AddKey(const key, text: string);
var
  words: TLabel;
begin
  words := TLabel.Create(Self);
  words.Parent     := Self;
  words.AutoSize   := False;
  words.Alignment  := taCenter;
  words.Layout     := tlCenter;
  words.Font.Color := OVERLAY_DIM;
  words.Caption    := key;
  AddRow(words, text);
end;

{ Twnd_controls }

constructor Twnd_controls.Create(AOwner: TComponent);
var
  s: TKeySection;
begin
  inherited Create(AOwner);
  FFirst := Start(Tr('Change the keys'));
  FFirst.AddButton(Tr('Reset all'), ResetClick);
  FStatus := TLabel.Create(FFirst);
  FStatus.Parent   := FFirst;
  FStatus.AutoSize := False;
  FStatus.WordWrap := True;
  FStatus.SetBounds(LEFT_, FFirst.FY, SECTION - 2 * LEFT_, 3 * 17);
  Inc(FFirst.FY, 3 * 17);
  Finish(FFirst);

  s := Start(Tr('Camera'));
  AddBinds(s, hkForward, hkRight);
  s.AddKey(Tr('Right mouse'), Tr('Hold to fly: faster and faster'));
  AddBinds(s, hkFast, hkFast);
  AddBinds(s, hkLook, hkLook);
  s.AddKey(Tr('Mouse wheel'), Tr('Move forward / back'));
  Finish(s);

  s := Start(Tr('Panels'));
  AddBinds(s, hkMapOptions, hkFullScreen);
  s.AddKey('Esc', Tr('Close, deselect, or menu'));
  Finish(s);

  s := Start(Tr('Edit'));
  AddBinds(s, hkCopy, hkCloneMove);
  Finish(s);

  s := Start(Tr('Select'));
  s.AddKey(Tr('Click'), Tr('Select an object'));
  s.AddKey(Tr('Ctrl+Click'), Tr('Add or remove it, or its group'));
  s.AddKey(Tr('Ctrl+Shift+Click'), Tr('One piece of a prefab'));
  s.AddKey(Tr('Shift+Drag'), Tr('Everything you pass over'));
  s.AddKey(Tr('Shift+2 clicks'), Tr('All objects of that type'));
  s.AddKey(Tr('2 clicks'), Tr('Its information and textures'));
  s.AddKey(Tr('Rings, right'), Tr('2 clicks edit, right-click goes'));
  Finish(s);

  s := Start(Tr('Move the selection'));
  s.AddKey(Tr('Drag an axis'), Tr('Shift snaps, Ctrl is slow'));
  AddBinds(s, hkTurnLeft, hkLower);
  AddBinds(s, hkRuler, hkAxes);
  Finish(s);

end;

function Twnd_controls.Start(const title_: string): TKeySection;
begin
  Result := TKeySection.Create(Self);
  Result.Title := title_;
  Result.FY    := 38;       // debajo del titulo
  Result.NoCloseButton;
end;

procedure Twnd_controls.Finish(s: TKeySection);
begin
  AddSection(s, SECTION, s.FY + 8);
end;

procedure Twnd_controls.AddBinds(s: TKeySection; first, last: THotkey);
var
  hk: THotkey;
begin
  for hk := first to last do
  begin
    FKeys[hk] := s.MakeButton(s, '', KeyClick);
    FKeys[hk].Tag := Ord(hk);
    FKeys[hk].ShowAccelChar := False;
    FKeys[hk].OnMouseDown   := KeyDown_;
    s.AddRow(FKeys[hk], HotkeyName(hk));
  end;
end;

procedure Twnd_controls.Opening;
begin
  Wait(hkNone);
  Say(Tr(HOW_TO), False);
end;

procedure Twnd_controls.Closed;
begin
  FWaiting := hkNone;
end;

procedure Twnd_controls.ShowKeys;
var
  hk: THotkey;
  text: string;
begin
  for hk := Succ(hkNone) to High(THotkey) do
  begin
    text := HotkeyText(hk);
    if text = '' then
      text := Tr('(none)');
    if hk = FWaiting then
      text := Tr('Press a key');
    FKeys[hk].Caption := text;
    FFirst.MarkButton(FKeys[hk], hk = FWaiting);
    if HotkeyChanged(hk) then
      FKeys[hk].Font.Color := OVERLAY_MARK;
  end;
end;

procedure Twnd_controls.Say(const text: string; warning: boolean);
begin
  FStatus.Caption    := text;
  FStatus.Font.Color := OVERLAY_DIM;
  if warning then
    FStatus.Font.Color := OVERLAY_MARK;
end;

procedure Twnd_controls.Wait(hk: THotkey);
begin
  FWaiting := hk;
  ShowKeys;
end;

procedure Twnd_controls.KeyClick(Sender: TObject);
begin
  Wait(THotkey(TLabel(Sender).Tag));
  Say(HotkeyName(FWaiting) + Tr(': press the new key, or Esc to leave it as it is.'), False);
end;

procedure Twnd_controls.KeyDown_(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  hk: THotkey;
begin
  hk := THotkey(TLabel(Sender).Tag);
  if Button = mbRight then
    Assign_(hk, DefaultCombo(hk));
end;

procedure Twnd_controls.ResetClick(Sender: TObject);
begin
  if MessageDlg(Tr('Put back all the default keys?'), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    exit;
  ResetHotkeys;
  Wait(hkNone);
  Say(Tr('All the keys are back to the default ones.'), False);
end;

procedure Twnd_controls.Assign_(hk: THotkey; combo: integer);
var
  other: THotkey;
begin
  other := AssignHotkey(hk, combo);
  Wait(hkNone);
  if other = hkNone then
    Say(Format('%s: %s', [HotkeyName(hk), HotkeyText(hk)]), False)
  else
    Say(Format(Tr('%s: %s. "%s" used it and has no key now.'), [HotkeyName(hk), HotkeyText(hk), HotkeyName(other)]), True);
end;

function Twnd_controls.Capture(key: word; shift: TShiftState): boolean;
var
  problem: string;
begin
  Result := FWaiting <> hkNone;
  if Result = False then
    exit;
  if key = VK_ESCAPE then
  begin
    Wait(hkNone);
    Say(Tr(HOW_TO), False);
    exit;
  end;
  // Ctrl, Shift y Alt suelen ser el principio de una combinacion
  if (key in [VK_SHIFT, VK_CONTROL, VK_MENU]) and not (FWaiting in HOLD_KEYS) then
    exit;
  problem := ComboProblem(FWaiting, ComboOf(FWaiting, key, shift));
  if problem <> '' then
    Say(problem + Tr('. Press another one, or Esc.'), True)
  else
    Assign_(FWaiting, ComboOf(FWaiting, key, shift));
end;

end.
