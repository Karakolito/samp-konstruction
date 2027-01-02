{ Lo que lleva puesto un objeto del pincel o una pieza de un camino (TBrushKind.look), que se
  copia en todos los que se ponen. Lo abre "Edit", en su fila del panel "Brush" o del panel
  "Path", y sale al lado: ese panel es Host, y su lista de objetos, FKit.

  La nota, "Static Object" y la distancia se cambian aqui. "Textures, colors and text" abre el
  Texture Finder con sus cuadros, que pasan a cambiar este objeto en vez de lo seleccionado en
  el mapa (Twnd_materials.SetGuest). Mientras tanto Host se cierra, porque ocupa el mismo sitio,
  y este se aparta; al cerrar cualquiera de los dos vuelve todo como estaba.

  Los cambios valen al momento para lo que se ponga despues; lo ya puesto no cambia. }
unit u_brushobject;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Types, Math, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType,
  u_Objects, u_overlay, u_theme, u_objfinder, u_brush;

type
  Twnd_brushobject = class(TOverlayPanel)
  private
    FKit: TObjectKit;        // Painter o PathMaker
    FKind: integer;          // en FKit.Kinds
    FLook: TINST;            // el suyo
    FModel: TModelPreview;
    FBody: TPanel;
    FName: TLabel;
    FView: TPaintBox;
    FImage: TBitmap;
    FDrawn: string;          // lo que ensena FImage
    FYaw, FPitch, FZoom: double;
    FDrag: TPoint;
    FNote, FDistance: TEdit;
    FStatic: TDarkCheck;
    FTextures, FUse: TLabel;
    FLoading: boolean;       // los controles cambian solos, no por la persona
    FEdited: boolean;        // hay algo sin guardar
    FTexturing: boolean;     // esta abierto el Texture Finder
    FMoving: boolean;        // cambiando de sitio: que se cierre no cuenta
    FReturn: boolean;        // acaba de cerrarse con el Texture Finder: ver Sync
    function Host: TOverlayPanel;
    procedure ShowRows;
    procedure ShowBeside;
    procedure Render;
    procedure Touched;
    procedure Save;
    function OthersOpen: boolean;
    procedure ViewPaint(Sender: TObject);
    procedure ViewDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure ViewMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure Zoom(delta: integer);
    procedure NoteChange(Sender: TObject);
    procedure StaticChange(Sender: TObject);
    procedure DistanceDone(Sender: TObject);
    procedure TexturesClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Open(kit: TObjectKit; kind: integer);   // si ya es ese, lo cierra
    procedure HidePanel; override;
    procedure Sync;                  // en cada imagen, tambien cerrado
    function KeyPress_(key: word): boolean; override;
  end;

var
  wnd_brushobject: Twnd_brushobject;

implementation

uses
  u_edit, u_path, u_pathpanel, u_brushpanel, u_materials, u_colortext, u_texfinder, u_texviewer, u_gllabel;

const
  PANEL_W = 330;
  INNER   = PANEL_W - 16;
  VIEW_H  = 220;
  BODY_H  = VIEW_H + 164;
  // [es de un camino]
  TITLES: array[boolean] of string = {tr} ('Brush object', 'Path piece');
  BACK_TEXTS: array[boolean] of string = {tr} ('Back to the brush', 'Back to the path');
  USE_TEXTS: array[boolean] of string = {tr} ('Used for what you paint from now on.', 'Used for all of these in the path.');

constructor Twnd_brushobject.Create(AOwner: TComponent);

  function text(const caption_: string; x, y: integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent     := FBody;
    Result.Caption    := caption_;
    Result.Font.Color := OVERLAY_DIM;
    Result.SetBounds(x, y, 200, 16);
  end;

  function field(x, y, w: integer): TEdit;
  begin
    Result := TEdit.Create(Self);
    Result.Parent := FBody;
    StyleField(Result);
    Result.SetBounds(x, y, w, 19);
  end;

begin
  inherited Create(AOwner);
  OnWheel := Zoom;
  FName   := AddDetail;
  FKind   := -1;
  FModel  := TModelPreview.Create;

  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align  := alClient;
  FBody.BevelOuter  := bvNone;
  FBody.ParentColor := True;

  FView := TPaintBox.Create(Self);
  FView.Parent := FBody;
  FView.SetBounds(0, 4, INNER, VIEW_H);
  FView.OnPaint     := ViewPaint;
  FView.OnMouseDown := ViewDown;
  FView.OnMouseMove := ViewMove;

  FTextures := MakeButton(FBody, '', TexturesClick);
  FTextures.SetBounds(0, VIEW_H + 12, INNER, 23);

  text(Tr('Note'), 2, VIEW_H + 48);
  FNote := field(92, VIEW_H + 46, INNER - 94);
  FNote.MaxLength := NOTE_LENGTH;
  FNote.Hint      := Tr('Exported as a comment in the code, the same for all of them');
  FNote.ShowHint  := True;
  FNote.OnChange  := NoteChange;

  text(Tr('Draw distance'), 2, VIEW_H + 74);
  FDistance := field(92, VIEW_H + 72, 60);
  FDistance.Hint     := Tr('0 uses the one in the export options');
  FDistance.ShowHint := True;
  FDistance.OnExit   := DistanceDone;

  FStatic := TDarkCheck.Make(FBody, Tr('Static Object'), 2, VIEW_H + 98, INNER - 4, StaticChange);
  FStatic.Hint     := Tr('Streamer_ToggleItemStatic in the code. Needs CreateDynamicObject or Ex');
  FStatic.ShowHint := True;
  FUse := text('', 2, VIEW_H + 126);
end;

destructor Twnd_brushobject.Destroy;
begin
  FImage.Free;
  FModel.Free;
  inherited;
end;

// El panel que lo ha abierto.
function Twnd_brushobject.Host: TOverlayPanel;
begin
  if FKit = PathMaker then
    Result := wnd_path
  else
    Result := wnd_brush;
end;

// Sus filas, que marcan los que tienen algo puesto.
procedure Twnd_brushobject.ShowRows;
begin
  if Host.Visible = False then
    exit;
  if FKit = PathMaker then
    wnd_path.ShowPieces
  else
    wnd_brush.ShowRows;
end;

procedure Twnd_brushobject.Open(kit: TObjectKit; kind: integer);
begin
  if Visible and (kit = FKit) and (kind = FKind) then
  begin
    HidePanel;
    exit;
  end;
  if Visible then
    Save;     // era otro
  FKit  := kit;
  FKind := kind;
  FLook := FKit.Kinds[kind].look;
  Title := Tr(TITLES[FKit = PathMaker]);
  FUse.Caption := Tr(USE_TEXTS[FKit = PathMaker]);
  if FModel.ID <> FLook.id then
  begin
    FModel.Load(FLook.id);
    FYaw   := 35;
    FPitch := 25;
    FZoom  := 1;
  end;
  FDrawn := '';
  FName.Caption := findIDE(FLook.id, False).ModelName;
  FLoading := True;
  try
    FNote.Text      := FLook.note;
    FDistance.Text  := FormatFloat('0.####', FLook.draw_distance);
    FStatic.Checked := FLook.isstatic;
  finally
    FLoading := False;
  end;
  ShowBeside;
  Sync;
end;

// A la izquierda de lo que este abierto.
procedure Twnd_brushobject.ShowBeside;
var
  offset: integer;
begin
  FTextures.Caption := Tr('Textures, colors and text');
  if FTexturing then
    FTextures.Caption := Tr(BACK_TEXTS[FKit = PathMaker]);
  offset := Host.Width + 6;
  if FTexturing then
    offset := wnd_texfinder.Width + 6 + COLORTEXT_WIDTH + 6;
  // en una vista estrecha tapa algo, pero sale entero
  offset := Max(0, Min(offset, GtaEditor.GlPanel.Width - PANEL_W - 2 * OVERLAY_GAP));
  ShowOver(GtaEditor.GlPanel, offset, PANEL_W, BODY_H + 40);
end;

// Ha cambiado algo suyo.
procedure Twnd_brushobject.Touched;
begin
  FEdited := True;
  ShowRows;    // el color de su "Edit"
end;

procedure Twnd_brushobject.Save;
begin
  if FEdited = False then
    exit;
  FEdited := False;
  FKit.Changed(FKind);     // la miniatura
  if FKit = PathMaker then
    PathMaker.Touch;
  ShowRows;
  GtaEditor.saveeditorinfo;
end;

procedure Twnd_brushobject.HidePanel;
begin
  if Visible = False then
    exit;
  if (FMoving = False) and (GtaEditor.ActiveControl = FDistance) then
    DistanceDone(nil);
  inherited;
  if FMoving then
    exit;
  Save;
  if FTexturing then
  begin
    FTexturing := False;
    FReturn    := True;
    wnd_materials.SetGuest(nil, nil);
  end;
end;

// Si se ha abierto otro panel en lugar de este y de los suyos.
function Twnd_brushobject.OthersOpen: boolean;
var
  i: integer;
begin
  Result := False;
  for i := 0 to GtaEditor.ControlCount - 1 do
    if (GtaEditor.Controls[i] is TOverlayPanel) and (GtaEditor.Controls[i] <> Self) then
      Result := Result or (GtaEditor.Controls[i].Visible and (TOverlayPanel(GtaEditor.Controls[i]).Attached = False));
end;

procedure Twnd_brushobject.Sync;
var
  now_: string;
begin
  if FReturn then
  begin
    FReturn := False;
    if wnd_texfinder.Visible then
      wnd_texfinder.HidePanel;
    if OthersOpen = False then
    begin
      if FKit = PathMaker then
        GtaEditor.pathiconClick(nil)
      else
        GtaEditor.brushiconClick(nil);
      Open(FKit, FKind);
    end;
    exit;
  end;
  if Visible = False then
    exit;
  if FTexturing and (wnd_texfinder.Visible = False) then
  begin
    HidePanel;
    exit;
  end;

  FModel.Marked := -1;
  if FTexturing then
    FModel.Marked := wnd_materials.Hover;
  now_ := Format('%d %d %0.1f %0.1f %0.3f ', [FKind, FModel.Marked, FYaw, FPitch, FZoom]) + MaterialsToText(FLook.newmaterials);
  if now_ = FDrawn then
    exit;
  FDrawn := now_;
  Render;
end;

procedure Twnd_brushobject.Render;
var
  item: TTextureItem;
begin
  FreeAndNil(FImage);
  FModel.Materials := FLook.newmaterials;
  item := TTextureItem.Create;
  try
    if FModel.Render(INNER, VIEW_H, FYaw, FPitch, FZoom, item.Pixels) then
    begin
      item.Width  := INNER;    // cabe en el lienzo: ver RenderScene
      item.Height := VIEW_H;
      FImage := item.Render(INNER, VIEW_H, False);
    end;
  finally
    item.Free;
  end;
  FView.Invalidate;
end;

procedure Twnd_brushobject.ViewPaint(Sender: TObject);
begin
  FView.Canvas.Brush.Color := OVERLAY_FIELD;
  FView.Canvas.FillRect(FView.ClientRect);
  if FImage <> nil then
    FView.Canvas.Draw((FView.Width - FImage.Width) div 2, (FView.Height - FImage.Height) div 2, FImage);
end;

procedure Twnd_brushobject.ViewDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
begin
  FDrag := Point(X, Y);
end;

procedure Twnd_brushobject.ViewMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
begin
  if not (ssLeft in Shift) then
    exit;
  FYaw   := FYaw + (X - FDrag.X) * 0.7;
  FPitch := EnsureRange(FPitch + (Y - FDrag.Y) * 0.7, -90, 90);
  FDrag  := Point(X, Y);
end;

procedure Twnd_brushobject.Zoom(delta: integer);
begin
  FZoom := EnsureRange(FZoom * Power(1.15, delta / 120), 0.3, 8);
end;

procedure Twnd_brushobject.NoteChange(Sender: TObject);
begin
  if FLoading then
    exit;
  FLook.note := CleanNote(FNote.Text);
  Touched;
end;

procedure Twnd_brushobject.StaticChange(Sender: TObject);
begin
  if FLoading then
    exit;
  FLook.isstatic := FStatic.Checked;
  Touched;
end;

// Si no es un numero, se queda la que habia.
procedure Twnd_brushobject.DistanceDone(Sender: TObject);
var
  v: array[0..0] of double;
begin
  if (ReadNumbers(FDistance.Text, v) = 1) and (v[0] >= 0) and (Abs(v[0] - FLook.draw_distance) > 1E-4) then
  begin
    FLook.draw_distance := v[0];
    Touched;
  end;
  FDistance.Text := FormatFloat('0.####', FLook.draw_distance);
end;

procedure Twnd_brushobject.TexturesClick(Sender: TObject);
begin
  if FTexturing then
  begin
    HidePanel;
    exit;
  end;
  if FModel.Model = nil then
  begin
    ShowToast(Tr('The model of this object could not be read'));
    exit;
  end;
  if GtaEditor.ActiveControl = FDistance then
    DistanceDone(nil);
  FMoving := True;
  try
    GtaEditor.opentexfinder;    // cierra los demas, y este
  finally
    FMoving := False;
  end;
  FTexturing := True;
  FEdited    := True;    // no avisa de lo que cambia
  wnd_materials.SetGuest(FLook, FModel);
  ShowBeside;
end;

function Twnd_brushobject.KeyPress_(key: word): boolean;
begin
  Result := (key = VK_RETURN) and (GtaEditor.ActiveControl is TEdit);
  if Result then
    GtaEditor.ActiveControl := GtaEditor.GlPanel;    // al salir del campo se aplica
end;

end.
