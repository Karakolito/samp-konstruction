{ Las teclas del editor y cuales ha elegido la persona. Se cambian en el panel "Controls"
  (u_controls) y se guardan en el registro, solo las distintas de fabrica.

    HotkeyOf(key, shift)     que accion pide una tecla recien pulsada, o hkNone
    HotkeyHeld(hk, keys)     si se mantiene pulsada; keys, de GetKeyboardState
    HotkeyText(hk)           como se lee: 'Ctrl+C', o '' si no tiene
    AssignHotkey(hk, combo)  la cambia; si otra accion la usaba, esa se queda sin tecla

  Una tecla (combo) es su codigo de Windows, mas KEY_SHIFT, KEY_CTRL y KEY_ALT.

  Para otra accion: un valor en THotkey, su fila en HOTKEYS, su AddBind en u_controls y lo
  que hace, en TGtaEditor.FormKeyDown. No se cambian Esc, Enter, el raton ni lo que hacen
  Shift y Ctrl al arrastrar o hacer clic. }
unit u_hotkeys;

{$mode delphi}

interface

uses
  Windows, Classes, SysUtils, LCLType;

type
  THotkey = (hkNone,
    // se mantienen pulsadas, con cualquier otra a la vez: ver HOLD_KEYS
    hkForward, hkBack, hkLeft, hkRight, hkLook, hkFast,
    hkMapOptions, hkEditorOptions, hkExport, hkCamera, hkBrush, hkPath, hkObjects, hkTextures, hkWorldMap,
    hkFullScreen,
    hkRuler, hkPivot, hkAxes,
    hkCopy, hkPaste, hkUndo, hkRedo, hkSave, hkDelete, hkInsert, hkClone, hkCloneMove,
    hkTurnLeft, hkTurnRight, hkTurnXLeft, hkTurnXRight, hkTurnYLeft, hkTurnYRight,   // ver TURN_KEYS
    hkBring, hkHide, hkUnhide,
    // se mantienen pulsadas para mover lo seleccionado: ver NUDGE_KEYS
    hkNudgeForward, hkNudgeBack, hkNudgeLeft, hkNudgeRight, hkSpinLeft, hkSpinRight, hkRaise, hkLower,
    hkMode1, hkMode2, hkMode3, hkMode4, hkMode5);

const
  KEY_SHIFT = $100;
  KEY_CTRL  = $200;
  KEY_ALT   = $400;

  HOLD_KEYS  = [hkForward..hkFast];
  NUDGE_KEYS = [hkNudgeForward..hkLower];
  TURN_KEYS  = [hkTurnLeft..hkTurnYRight];   // de dos en dos, 90 y -90 grados: eje Z, X e Y

function HotkeyOf(key: word; shift: TShiftState): THotkey;
// Lo mismo, pero si no hay ninguna vale con Shift, Alt o Ctrl de mas.
function HotkeyLoose(key: word; shift: TShiftState): THotkey;
function HotkeyHeld(hk: THotkey; const keys: TKeyboardState): boolean;
function HotkeyCode(hk: THotkey): word;                  // su tecla, sin Ctrl ni las demas; 0 si no tiene
function FlyKey(key: word): boolean;                     // si es una de las de volar con la camara
function HotkeyText(hk: THotkey): string;
function HotkeyName(hk: THotkey): string;                // lo que hace
function ComboText(combo: integer): string;
function ComboOf(hk: THotkey; key: word; shift: TShiftState): integer;
function ComboProblem(hk: THotkey; combo: integer): string;     // por que no vale, o ''
function AssignHotkey(hk: THotkey; combo: integer): THotkey;    // la que se queda sin tecla, o hkNone
function DefaultCombo(hk: THotkey): integer;
function HotkeyChanged(hk: THotkey): boolean;            // no es la de fabrica
function HotkeyById(const id: string): THotkey;          // hkNone si no hay
procedure ResetHotkeys;
procedure LoadHotkeys;

implementation

uses
  Registry, u_edit;

type
  THotkeyInfo = record
    id, name: string;      // id: en el registro
    combo: integer;        // de fabrica
  end;

const
  PREFIX = 'key_';

  HOTKEYS: array[THotkey] of THotkeyInfo = (
    (id: ''; name: ''; combo: 0),
    (id: 'forward'; name: 'Fly forward'; combo: Ord('W')),
    (id: 'back'; name: 'Fly back'; combo: Ord('S')),
    (id: 'left'; name: 'Fly left'; combo: Ord('A')),
    (id: 'right'; name: 'Fly right'; combo: Ord('D')),
    (id: 'look'; name: 'Hold to look around'; combo: VK_MENU),
    (id: 'fast'; name: 'With the right mouse: faster'; combo: VK_CONTROL),
    (id: 'map_options'; name: 'Map Options'; combo: Ord('P')),
    (id: 'editor_options'; name: 'Editor Options'; combo: Ord('O')),
    (id: 'export'; name: 'Export Map'; combo: Ord('K')),
    (id: 'camera'; name: 'Camera'; combo: Ord('C')),
    (id: 'brush'; name: 'Brush'; combo: Ord('X')),
    (id: 'path'; name: 'Path'; combo: Ord('Z')),
    (id: 'objects'; name: 'Object Finder'; combo: Ord('B')),
    (id: 'textures'; name: 'Texture Finder'; combo: Ord('T')),
    (id: 'world_map'; name: 'World Map'; combo: Ord('M')),
    (id: 'full_screen'; name: 'Full screen'; combo: VK_F11),
    (id: 'ruler'; name: 'Ruler: moving, always, off'; combo: Ord('R')),
    (id: 'pivot'; name: 'Set or remove the pivot'; combo: Ord('V')),
    (id: 'axes'; name: 'Your axes, or the map''s'; combo: Ord('N')),
    (id: 'copy'; name: 'Copy'; combo: KEY_CTRL or Ord('C')),
    (id: 'paste'; name: 'Paste'; combo: KEY_CTRL or Ord('V')),
    (id: 'undo'; name: 'Undo'; combo: KEY_CTRL or Ord('Z')),
    (id: 'redo'; name: 'Redo'; combo: KEY_CTRL or Ord('Y')),
    (id: 'save'; name: 'Save map'; combo: KEY_CTRL or Ord('S')),
    (id: 'delete'; name: 'Delete'; combo: VK_DELETE),
    (id: 'insert'; name: 'Add an object by its ID'; combo: VK_INSERT),
    (id: 'clone'; name: 'Clone'; combo: VK_F2),
    (id: 'clone_move'; name: 'Clone and delete the original'; combo: KEY_CTRL or VK_F2),
    (id: 'turn_left'; name: 'Turn 90'#$C2#$B0' on Z'; combo: Ord('Q')),
    (id: 'turn_right'; name: 'Turn -90'#$C2#$B0' on Z'; combo: Ord('E')),
    (id: 'turn_x_left'; name: 'Turn 90'#$C2#$B0' on X'; combo: KEY_SHIFT or Ord('Q')),
    (id: 'turn_x_right'; name: 'Turn -90'#$C2#$B0' on X'; combo: KEY_SHIFT or Ord('E')),
    (id: 'turn_y_left'; name: 'Turn 90'#$C2#$B0' on Y'; combo: KEY_CTRL or Ord('Q')),
    (id: 'turn_y_right'; name: 'Turn -90'#$C2#$B0' on Y'; combo: KEY_CTRL or Ord('E')),
    (id: 'bring'; name: 'Bring to camera'; combo: KEY_SHIFT or Ord('C')),
    (id: 'hide'; name: 'Hide'; combo: Ord('H')),
    (id: 'unhide'; name: 'Show hidden objects'; combo: KEY_SHIFT or Ord('H')),
    (id: 'nudge_forward'; name: 'Move forward'; combo: VK_UP),
    (id: 'nudge_back'; name: 'Move back'; combo: VK_DOWN),
    (id: 'nudge_left'; name: 'Move left'; combo: VK_LEFT),
    (id: 'nudge_right'; name: 'Move right'; combo: VK_RIGHT),
    (id: 'spin_left'; name: 'Turn left'; combo: KEY_CTRL or VK_LEFT),
    (id: 'spin_right'; name: 'Turn right'; combo: KEY_CTRL or VK_RIGHT),
    (id: 'raise'; name: 'Raise'; combo: KEY_CTRL or VK_UP),
    (id: 'lower'; name: 'Lower'; combo: KEY_CTRL or VK_DOWN),
    (id: 'mode_ground'; name: 'Drag: ground'; combo: Ord('1')),
    (id: 'mode_height'; name: 'Drag: height'; combo: Ord('2')),
    (id: 'mode_turn'; name: 'Drag: turn'; combo: Ord('3')),
    (id: 'mode_tilt'; name: 'Drag: tilt'; combo: Ord('4')),
    (id: 'mode_auto'; name: 'Drag: by mouse button'; combo: Ord('5')));

var
  combos: array[THotkey] of integer;

function HotkeyById(const id: string): THotkey;
begin
  for Result := High(THotkey) downto Low(THotkey) do
    if HOTKEYS[Result].id = id then
      exit;
  Result := hkNone;
end;

function DefaultCombo(hk: THotkey): integer;
begin
  Result := HOTKEYS[hk].combo;
end;

function HotkeyChanged(hk: THotkey): boolean;
begin
  Result := combos[hk] <> HOTKEYS[hk].combo;
end;

function HotkeyName(hk: THotkey): string;
begin
  Result := HOTKEYS[hk].name;
end;

function HotkeyCode(hk: THotkey): word;
begin
  Result := combos[hk] and $FF;
end;

function FlyKey(key: word): boolean;
begin
  Result := (key <> 0) and ((key = HotkeyCode(hkForward)) or (key = HotkeyCode(hkBack)) or (key = HotkeyCode(hkLeft)) or
    (key = HotkeyCode(hkRight)));
end;

function HotkeyText(hk: THotkey): string;
begin
  Result := ComboText(combos[hk]);
end;

function ComboOf(hk: THotkey; key: word; shift: TShiftState): integer;
begin
  Result := key and $FF;
  if hk in HOLD_KEYS then
    exit;    // no miran las demas
  if ssShift in shift then
    Result := Result or KEY_SHIFT;
  if ssCtrl in shift then
    Result := Result or KEY_CTRL;
  if ssAlt in shift then
    Result := Result or KEY_ALT;
end;

function HotkeyOf(key: word; shift: TShiftState): THotkey;
var
  hk: THotkey;
  combo: integer;
begin
  Result := hkNone;
  combo  := ComboOf(hkNone, key, shift);
  if (key = 0) or (key > $FF) then
    exit;
  for hk := Succ(hkNone) to High(THotkey) do
    if (combos[hk] = combo) and not (hk in HOLD_KEYS) then
      exit(hk);
end;

function HotkeyLoose(key: word; shift: TShiftState): THotkey;
begin
  Result := HotkeyOf(key, shift);
  if Result = hkNone then
    Result := HotkeyOf(key, shift - [ssShift, ssAlt]);
  if Result = hkNone then
    Result := HotkeyOf(key, shift - [ssShift, ssAlt, ssCtrl]);
end;

function HotkeyHeld(hk: THotkey; const keys: TKeyboardState): boolean;
var
  other: THotkey;
  pressed: integer;

  function Down(code: integer): boolean;
  begin
    Result := keys[code] and $80 <> 0;
  end;

begin
  Result := (combos[hk] <> 0) and Down(HotkeyCode(hk));
  if (Result = False) or (hk in HOLD_KEYS) then
    exit;
  if Down(VK_CONTROL) <> (combos[hk] and KEY_CTRL <> 0) then
    exit(False);
  if ((combos[hk] and KEY_SHIFT <> 0) and not Down(VK_SHIFT)) or ((combos[hk] and KEY_ALT <> 0) and not Down(VK_MENU)) then
    exit(False);
  // Shift y Alt de mas no molestan, como al usar las flechas mirando con la camara, salvo
  // que con ellos sea la tecla de otra accion
  pressed := combos[hk];
  if Down(VK_SHIFT) then
    pressed := pressed or KEY_SHIFT;
  if Down(VK_MENU) then
    pressed := pressed or KEY_ALT;
  if pressed <> combos[hk] then
    for other := Succ(hkNone) to High(THotkey) do
      if (combos[other] and combos[hk] = combos[hk]) and (combos[other] <> combos[hk]) and (combos[other] and not pressed = 0) and
        (HotkeyCode(other) = HotkeyCode(hk)) and not (other in HOLD_KEYS) then
        exit(False);
end;

function KeyText(key: word): string;
const
  NAMES: array[0..28] of record key: word; name: string; end = (
    (key: VK_MENU; name: 'Alt'), (key: VK_CONTROL; name: 'Ctrl'), (key: VK_SHIFT; name: 'Shift'),
    (key: VK_SPACE; name: 'Space'), (key: VK_BACK; name: 'Backspace'), (key: VK_TAB; name: 'Tab'),
    (key: VK_DELETE; name: 'Supr'), (key: VK_INSERT; name: 'Insert'), (key: VK_HOME; name: 'Home'),
    (key: VK_END; name: 'End'), (key: VK_PRIOR; name: 'Page Up'), (key: VK_NEXT; name: 'Page Down'),
    (key: VK_LEFT; name: #$E2#$97#$80), (key: VK_RIGHT; name: #$E2#$96#$B6),
    (key: VK_UP; name: #$E2#$96#$B2), (key: VK_DOWN; name: #$E2#$96#$BC),
    (key: VK_PAUSE; name: 'Pause'), (key: VK_CLEAR; name: 'Clear'), (key: VK_APPS; name: 'Menu key'),
    (key: VK_MULTIPLY; name: 'Num *'), (key: VK_ADD; name: 'Num +'), (key: VK_SUBTRACT; name: 'Num -'),
    (key: VK_DECIMAL; name: 'Num .'), (key: VK_DIVIDE; name: 'Num /'), (key: VK_SEPARATOR; name: 'Num ,'),
    (key: VK_ESCAPE; name: 'Esc'), (key: VK_RETURN; name: 'Enter'),
    (key: VK_LWIN; name: 'Win'), (key: VK_RWIN; name: 'Win'));
var
  i: integer;
  letter: longword;
begin
  for i := 0 to High(NAMES) do
    if NAMES[i].key = key then
      exit(NAMES[i].name);
  case key of
    Ord('0')..Ord('9'), Ord('A')..Ord('Z'): Result := Chr(key);
    VK_NUMPAD0..VK_NUMPAD9: Result := 'Num ' + IntToStr(key - VK_NUMPAD0);
    VK_F1..VK_F24: Result := 'F' + IntToStr(key - VK_F1 + 1);
    else
    begin
      // las que cambian con el idioma del teclado
      letter := MapVirtualKeyW(key, 2) and $FFFF;
      if letter > 32 then
        Result := UTF8Encode(WideString(WideChar(letter)))
      else
        Result := 'Key ' + IntToStr(key);
    end;
  end;
end;

function ComboText(combo: integer): string;
begin
  Result := '';
  if combo = 0 then
    exit;
  if combo and KEY_CTRL <> 0 then
    Result := 'Ctrl+';
  if combo and KEY_ALT <> 0 then
    Result := Result + 'Alt+';
  if combo and KEY_SHIFT <> 0 then
    Result := Result + 'Shift+';
  Result := Result + KeyText(combo and $FF);
end;

function ComboProblem(hk: THotkey; combo: integer): string;
var
  key: word;
begin
  Result := '';
  key    := combo and $FF;
  case key of
    0..7, VK_RETURN, VK_ESCAPE, VK_TAB, VK_LWIN, VK_RWIN, VK_CAPITAL, VK_NUMLOCK, VK_SCROLL, $E5, $FF:
      Result := 'That key cannot be used';   // el raton, las de los paneles y las del sistema
    VK_SHIFT, VK_CONTROL, VK_MENU:
      if not (hk in HOLD_KEYS) then
        Result := 'It needs another key too'
      else if (hk = hkLook) and (key <> VK_MENU) then
        Result := 'Shift and Ctrl already change what the mouse does'
      else if not (hk in [hkLook, hkFast]) then
        Result := 'That key cannot be used to move';
  end;
  if (combo and KEY_ALT <> 0) and (key in [VK_F4, VK_SPACE]) then
    Result := 'Windows uses that one';
end;

procedure Store(hk: THotkey);
var
  reg: TRegistry;
begin
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(editor_regkey, True) then
      if combos[hk] <> HOTKEYS[hk].combo then
        reg.WriteInteger(PREFIX + HOTKEYS[hk].id, combos[hk])
      else if reg.ValueExists(PREFIX + HOTKEYS[hk].id) then
        reg.DeleteValue(PREFIX + HOTKEYS[hk].id);
  finally
    reg.Free;
  end;
end;

function AssignHotkey(hk: THotkey; combo: integer): THotkey;
var
  other: THotkey;
begin
  Result := hkNone;
  for other := Succ(hkNone) to High(THotkey) do
    if (other <> hk) and (combos[other] = combo) and (combo <> 0) then
    begin
      combos[other] := 0;
      Store(other);
      Result := other;
    end;
  combos[hk] := combo;
  Store(hk);
end;

procedure ResetHotkeys;
var
  hk: THotkey;
begin
  for hk := Succ(hkNone) to High(THotkey) do
    if combos[hk] <> HOTKEYS[hk].combo then
    begin
      combos[hk] := HOTKEYS[hk].combo;
      Store(hk);
    end;
end;

procedure LoadHotkeys;
var
  reg: TRegistry;
  hk, other: THotkey;
  chosen: set of THotkey;
  combo: integer;
begin
  for hk := Low(THotkey) to High(THotkey) do
    combos[hk] := HOTKEYS[hk].combo;
  chosen := [];
  reg := TRegistry.Create;
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKeyReadOnly(editor_regkey) then
      for hk := Succ(hkNone) to High(THotkey) do
        if reg.ValueExists(PREFIX + HOTKEYS[hk].id) then
          try
            combo := reg.ReadInteger(PREFIX + HOTKEYS[hk].id);
            if (combo = 0) or (ComboProblem(hk, combo) = '') then
            begin
              combos[hk] := combo;
              Include(chosen, hk);
            end;
          except
            on ERegistryException do ;   // no es un numero: se queda la de fabrica
          end;
  finally
    reg.Free;
  end;
  // una accion nueva puede traer de fabrica una tecla que ya se habia elegido para otra
  for hk := Succ(hkNone) to High(THotkey) do
    for other := Succ(hkNone) to High(THotkey) do
      if (hk <> other) and (combos[hk] <> 0) and (combos[hk] = combos[other]) and not (hk in chosen) then
        combos[hk] := 0;
end;

end.
