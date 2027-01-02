{ Panel "Object information", que se abre con doble clic en un objeto del mapa:
  sus datos, en texto que se puede copiar, y las imagenes de sus texturas. Un clic en una
  la pone en "Recent" del Texture Finder y el derecho, en "Saved". }
unit u_infopanel;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Graphics, Controls, Forms, StdCtrls, ExtCtrls, u_overlay, u_theme, u_texviewer;

type
  Twnd_info = class(TOverlayPanel)
  private
    procedure UseTexture(index: integer);
    procedure SaveTexture(index: integer);
  public
    Memo: TMemo;
    Gallery: TTextureGallery;
    constructor Create(AOwner: TComponent); override;
    procedure Open;
    procedure HidePanel; override;
    procedure MarkSaved;   // al terminar de llenar Gallery
  end;

// Lo que significa cada opcion de un objeto en su IDE (el bit 0 es la primera).
function FlagText(bit: integer): string;

var
  wnd_info: Twnd_info;

implementation

uses
  u_edit, u_texfinder;

function FlagText(bit: integer): string;
const
  NAMES: array[0..21] of string = {tr} (
    'Wet effect', 'Time object, night', 'Alpha transparency 1', 'Alpha transparency 2',
    'Time object, day', 'Interior object', 'Disable shadow mesh (?)', 'Disable collision mesh (?)',
    'Disable draw distance (?)', 'Breakable glass', 'Breakable glass with crack', 'Garage door',
    'Two clumps (switches from clump 2 to 1 after a collision)', 'Small vegetation (?)',
    'Standard vegetation (palms in hotels, etc.) (?)', 'Use timecyc pole shadow', 'Explosive',
    '', '', '', 'Graffiti', 'Disable backface culling');
begin
  Result := '';
  if bit <= High(NAMES) then
    Result := Tr(NAMES[bit]);
  if Result = '' then
    Result := Format(Tr('Unknown (bit %d)'), [bit]);
end;

constructor Twnd_info.Create(AOwner: TComponent);
var
  split: TDarkSplitter;
begin
  inherited Create(AOwner);
  Title := Tr('Object information');
  with AddDetail do
  begin
    Font.Color := OVERLAY_DIM;
    Caption    := Tr('Textures: click, to Recent; right-click, to Saved');
  end;

  Memo := TMemo.Create(Self);
  Memo.Parent     := Self;
  Memo.SetBounds(0, 40, 200, 230);   // debajo del titulo
  Memo.Align      := alTop;
  Memo.ReadOnly   := True;
  Memo.WordWrap   := False;
  Memo.ScrollBars := ssAutoBoth;
  StyleField(Memo);

  split := TDarkSplitter.Create(Self);
  split.Parent := Self;
  split.Top    := 300;
  split.Align  := alTop;

  Gallery := TTextureGallery.Create(Self);
  Gallery.Parent := Self;
  Gallery.Align  := alClient;
  Gallery.OnSelect := UseTexture;
  Gallery.OnMark   := SaveTexture;
end;

procedure Twnd_info.UseTexture(index: integer);
begin
  TextureFinder.Use(Gallery.Item(index).Name, Gallery.Item(index).Source);
end;

procedure Twnd_info.SaveTexture(index: integer);
begin
  TextureFinder.Toggle(Gallery.Item(index).Name, Gallery.Item(index).Source);
  MarkSaved;
end;

procedure Twnd_info.MarkSaved;
var
  i: integer;
begin
  for i := 0 to Gallery.Count - 1 do
    Gallery.Mark(i, TextureFinder.IsSaved(Gallery.Item(i).Name, Gallery.Item(i).Source));
end;

procedure Twnd_info.Open;
begin
  ShowOver(GtaEditor.GlPanel);
end;

procedure Twnd_info.HidePanel;
var
  open_: boolean;
begin
  open_ := Visible;
  Gallery.CloseEnlarged;
  inherited;
  if open_ then
    GtaEditor.refreshtexturegallery; // libera las imagenes
end;

end.
