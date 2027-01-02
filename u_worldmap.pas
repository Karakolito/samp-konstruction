{ Panel "World Map" (tecla M): el mapa del juego, con la camara y los lugares donde
  hay objetos creados. Un clic lleva la camara a ese punto o a esos objetos.

  Los objetos cercanos se juntan en una sola marca, con su numero. Si en el mismo
  sitio hay grupos a distinta altura, como un interior en el cielo, otro clic en
  la marca lleva al siguiente.

  GameMap es la imagen del mapa, que tambien usa "New Map". opt_worldmap dice cual: el
  del juego o el realista (u_realmap). }
unit u_worldmap;

{$mode delphi}

interface

uses
  u_lang, Classes, SysUtils, Math, Types, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  LCLIntf, LCLType, VectorTypes, u_overlay;

const
  WORLD = 6000;     // lado del mapa del juego, con el centro en 0, 0

type
  TWorldMapStyle = (wmOriginal, wmRealistic);

  // Objetos creados que estan juntos.
  TPlace = record
    first: TVector3f;       // el primero: los demas estan cerca de el
    center: array[0..2] of double;
    count: integer;
    spread: double;         // distancia media al primero
    x, y, r: integer;       // la marca en el mapa
  end;

  Twnd_worldmap = class(TOverlayPanel)
  private
    FBox: TPaintBox;
    FPlace: TLabel;
    FMap: TBitmap;          // el mapa, a la medida de FBox
    FStyle: TWorldMapStyle; // el de FMap
    FTimer: TTimer;         // sigue a la camara mientras se ve
    FPlaces: array of TPlace;   // de mas a menos objetos
    FHover, FLast: integer;     // marca senalada y la marca donde esta la camara, o -1
    FCamera: array[0..5] of single;
    procedure FindPlaces;
    function PlaceAt(x, y: integer): integer;
    procedure Paint_(Sender: TObject);
    procedure MapMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure MapMouseLeave(Sender: TObject);
    procedure MapMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
    procedure FollowCamera(Sender: TObject);
    procedure ShowSummary;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Open;
    procedure HidePanel; override;
  end;

var
  wnd_worldmap: Twnd_worldmap;
  opt_worldmap: TWorldMapStyle = wmOriginal;

const
  STYLE_TEXT: array[TWorldMapStyle] of string = {tr} ('Original', 'Realistic');

// El mapa elegido, a ese tamano. Quien lo pide lo libera. El realista puede tener que dibujarse:
// el progreso sale sobre view.
function GameMap(size: integer; view: TWinControl): TBitmap;

implementation

uses
  rwtxd, u_texviewer, u_objfinder, u_realmap, u_gllabel, u_edit;

const
  TILES    = 12;       // radar00..radar143: 12 x 12 trozos
  TILE_PX  = 128;
  MAX_SIZE = 900;      // lado del mapa en pantalla
  FRAME    = 24 + 16;  // titulo y bordes del panel
  FOOT     = 26;       // linea de texto de debajo
  NEAR_    = 150;      // hasta esta distancia, los objetos van en la misma marca
  POINT_DISTANCE = 40; // a la que queda la camara de un punto sin objetos

var
  whole: TBitmap;      // los trozos unidos; solo se leen una vez

// Une los 144 trozos del radar del juego.
procedure LoadWhole;
var
  tile: TBitmap;
  txd: Ttxdloader;
  ms: TMemoryStream;
  item: TTextureItem;
  n, img, idx: integer;
begin
  whole := TBitmap.Create;
  Screen.Cursor := crHourGlass;
  try
    whole.SetSize(TILES * TILE_PX, TILES * TILE_PX);
    whole.Canvas.Brush.Color := $00806040;
    whole.Canvas.FillRect(0, 0, whole.Width, whole.Height);

    for n := 0 to TILES * TILES - 1 do
      for img := 0 to High(city.imglist) do
      begin
        if (city.imgfile[img] = '') or (city.imglist[img] = nil) then
          continue;
        idx := city.imglist[img].IndexOf(Format('radar%.2d.txd', [n]));
        if idx < 0 then
          continue;
        txd  := Ttxdloader.Create;
        item := TTextureItem.Create;
        ms   := ReadImgFile(img, idx);
        try
          try
            txd.loadfromstream(ms, 'radar.txd');
            if Length(txd.textures) > 0 then
            begin
              item.ReadFromGL(txd.textures[0].gltex);
              tile := item.Render(TILE_PX, TILE_PX, False);
              try
                whole.Canvas.Draw((n mod TILES) * TILE_PX, (n div TILES) * TILE_PX, tile);
              finally
                tile.Free;
              end;
            end;
          except
            on Exception do ; // ese trozo queda del color del mar
          end;
        finally
          ms.Free;
          item.Free;
          txd.unload;
          txd.Free;
        end;
        break;
      end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

function GameMap(size: integer; view: TWinControl): TBitmap;
var
  source: TBitmap;
begin
  source := nil;
  if opt_worldmap = wmRealistic then
  begin
    source := RealMap(view);
    if source = nil then
    begin
      opt_worldmap := wmOriginal;
      ShowToast(Tr('The graphics driver cannot draw the realistic map'));
    end;
  end;
  if source = nil then
  begin
    if whole = nil then
      LoadWhole;
    source := whole;
  end;
  Result := TBitmap.Create;
  Result.SetSize(size, size);
  SetStretchBltMode(Result.Canvas.Handle, HALFTONE);
  StretchBlt(Result.Canvas.Handle, 0, 0, size, size, source.Canvas.Handle, 0, 0, source.Width, source.Height, SRCCOPY);
end;

{ Twnd_worldmap }

constructor Twnd_worldmap.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Title := Tr('World Map');
  FHover := -1;
  FLast  := -1;

  FBox := TPaintBox.Create(Self);
  FBox.Parent       := Self;
  FBox.Cursor       := crCross;
  FBox.OnPaint      := Paint_;
  FBox.OnMouseMove  := MapMouseMove;
  FBox.OnMouseLeave := MapMouseLeave;
  FBox.OnMouseDown  := MapMouseDown;

  FPlace := TLabel.Create(Self);
  FPlace.Parent     := Self;
  FPlace.Font.Color := OVERLAY_DIM;

  FTimer := TTimer.Create(Self);
  FTimer.Enabled  := False;
  FTimer.Interval := 50;
  FTimer.OnTimer  := FollowCamera;
end;

destructor Twnd_worldmap.Destroy;
begin
  FMap.Free;
  inherited Destroy;
end;

procedure Twnd_worldmap.Open;
var
  view: TWinControl;
  size: integer;
begin
  view := GtaEditor.GlPanel;
  size := Min(view.Width, view.Height - FOOT - 24) - FRAME;
  size := EnsureRange(size, 200, MAX_SIZE);
  if (FMap = nil) or (FMap.Width <> size) or (FStyle <> opt_worldmap) then
  begin
    FreeAndNil(FMap);
    FMap   := GameMap(size, view);
    FStyle := opt_worldmap;
  end;
  FBox.SetBounds(8, 32, size, size);
  FPlace.SetBounds(10, 32 + size + 7, size - 4, 16);
  FHover := -1;
  FindPlaces;
  ShowSummary;
  ShowCentered(view, size + 16, 32 + size + FOOT + 4);
  FTimer.Enabled := True;
end;

procedure Twnd_worldmap.HidePanel;
begin
  inherited;
  FTimer.Enabled := False;
end;

// Junta los objetos creados que estan cerca unos de otros.
procedure Twnd_worldmap.FindPlaces;
var
  nearest, d: double;
  l, i, k, c: integer;
  where: TVector3f;
  swap: TPlace;

  function Distance(const a, b: TVector3f): double;
  begin
    Result := Sqrt(Sqr(a[0] - b[0]) + Sqr(a[1] - b[1]) + Sqr(a[2] - b[2]));
  end;

begin
  FPlaces := nil;
  for l := 0 to High(city.IPL) do
    for i := 0 to High(city.IPL[l].InstObjects) do
    begin
      if (city.IPL[l].InstObjects[i].added = False) or city.IPL[l].InstObjects[i].deleted then
        continue;
      where := city.IPL[l].InstObjects[i].Location;
      k := 0;
      while (k <= High(FPlaces)) and (Distance(FPlaces[k].first, where) > NEAR_) do
        Inc(k);
      if k > High(FPlaces) then
      begin
        SetLength(FPlaces, k + 1);
        FillChar(FPlaces[k], SizeOf(TPlace), 0);
        FPlaces[k].first := where;
      end;
      with FPlaces[k] do
      begin
        for c := 0 to 2 do
          center[c] := center[c] + where[c];
        spread := spread + Distance(first, where);
        Inc(count);
      end;
    end;

  for k := 0 to High(FPlaces) do
    with FPlaces[k] do
    begin
      for c := 0 to 2 do
        center[c] := center[c] / count;
      spread := spread / count;
      r := Min(15, 7 + Length(IntToStr(count)) * 2);
      // lo que queda fuera del mapa se marca en el borde
      x := EnsureRange(Round((center[0] + WORLD / 2) * FMap.Width / WORLD), r, FMap.Width - r);
      y := EnsureRange(Round((WORLD / 2 - center[1]) * FMap.Width / WORLD), r, FMap.Width - r);
    end;

  for i := 1 to High(FPlaces) do
    for k := i downto 1 do
    begin
      if FPlaces[k].count <= FPlaces[k - 1].count then
        break;
      swap           := FPlaces[k];
      FPlaces[k]     := FPlaces[k - 1];
      FPlaces[k - 1] := swap;
    end;

  FLast   := -1;
  nearest := NEAR_;
  for k := 0 to High(FPlaces) do
  begin
    d := Sqrt(Sqr(FPlaces[k].center[0] - Camera.Position[0]) + Sqr(FPlaces[k].center[1] - Camera.Position[1]) +
      Sqr(FPlaces[k].center[2] - Camera.Position[2]));
    if d < nearest then
    begin
      nearest := d;
      FLast   := k;
    end;
  end;
end;

// Marca bajo el raton: la mas grande, o la siguiente si ya se esta en una de ellas.
function Twnd_worldmap.PlaceAt(x, y: integer): integer;
var
  i, k: integer;
begin
  Result := -1;
  for i := 1 to Length(FPlaces) do
  begin
    k := (FLast + i) mod Length(FPlaces);
    if Sqr(FPlaces[k].x - x) + Sqr(FPlaces[k].y - y) > Sqr(FPlaces[k].r + 2) then
      continue;
    // la de la camara solo cuenta si el raton esta sobre ella
    if (FLast >= 0) and (Sqr(FPlaces[FLast].x - x) + Sqr(FPlaces[FLast].y - y) <= Sqr(FPlaces[FLast].r + 2)) then
      exit(k);
    if (Result < 0) or (k < Result) then
      Result := k;
  end;
end;

procedure Twnd_worldmap.Paint_(Sender: TObject);
var
  i, x, y: integer;
  dx, dy, len: double;
  text: string;
begin
  if FMap = nil then
    exit;
  with FBox.Canvas do
  begin
    Draw(0, 0, FMap);
    Font.Name   := OVERLAY_FONT;
    Font.Height := -11;
    Font.Style  := [fsBold];
    Font.Color  := clBlack;
    for i := High(FPlaces) downto 0 do    // las grandes, encima
      with FPlaces[i] do
      begin
        Brush.Style := bsSolid;
        Brush.Color := OVERLAY_MARK;
        Pen.Width   := 2;
        Pen.Color   := clBlack;
        if i = FHover then
          Pen.Color := clWhite;
        Ellipse(x - r, y - r, x + r + 1, y + r + 1);
        Brush.Style := bsClear;
        text := IntToStr(count);
        TextOut(x - TextWidth(text) div 2, y - TextHeight(text) div 2, text);
      end;

    // la camara: una flecha hacia donde mira
    x   := EnsureRange(Round((FCamera[0] + WORLD / 2) * FMap.Width / WORLD), 0, FMap.Width);
    y   := EnsureRange(Round((WORLD / 2 - FCamera[1]) * FMap.Width / WORLD), 0, FMap.Width);
    dx  := FCamera[3] - FCamera[0];
    dy  := FCamera[1] - FCamera[4];
    len := Sqrt(dx * dx + dy * dy);
    if len < 0.001 then
    begin
      dx  := 0;
      dy  := -1;
      len := 1;
    end;
    dx := dx / len;
    dy := dy / len;
    Brush.Style := bsSolid;
    Brush.Color := clWhite;
    Pen.Width   := 1;
    Pen.Color   := clBlack;
    Polygon([Point(Round(x + dx * 11), Round(y + dy * 11)),
      Point(Round(x - dx * 7 - dy * 7), Round(y - dy * 7 + dx * 7)),
      Point(Round(x - dx * 3), Round(y - dy * 3)),
      Point(Round(x - dx * 7 + dy * 7), Round(y - dy * 7 - dx * 7))]);
  end;
end;

procedure Twnd_worldmap.ShowSummary;
var
  i, n: integer;
begin
  n := 0;
  for i := 0 to High(FPlaces) do
    Inc(n, FPlaces[i].count);
  if n = 0 then
    FPlace.Caption := Tr('Click where you want to go. There are no created objects yet.')
  else
    FPlace.Caption := Format(Tr('Click where you want to go. Created objects: %d'), [n]);
end;

procedure Twnd_worldmap.MapMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
var
  now_: integer;
begin
  now_ := PlaceAt(X, Y);
  if now_ >= 0 then
    with FPlaces[now_] do
      FPlace.Caption := Format(Tr('X %.0f   Y %.0f   Z %.0f      Created objects: %d'), [center[0], center[1], center[2], count])
  else
    FPlace.Caption := Format('X %.0f   Y %.0f', [X * WORLD / FMap.Width - WORLD / 2, WORLD / 2 - Y * WORLD / FMap.Width]);
  if now_ <> FHover then
  begin
    FHover := now_;
    FBox.Invalidate;
  end;
end;

procedure Twnd_worldmap.MapMouseLeave(Sender: TObject);
begin
  FHover := -1;
  FBox.Invalidate;
  ShowSummary;
end;

procedure Twnd_worldmap.MapMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: integer);
var
  place: integer;
  gx, gy: single;
begin
  if Button <> mbLeft then
    exit;
  place := PlaceAt(X, Y);
  if place >= 0 then
    with FPlaces[place] do
      GtaEditor.lookat(center[0], center[1], center[2], EnsureRange(spread * 1.5, 25, 120))
  else
  begin
    gx := X * WORLD / FMap.Width - WORLD / 2;
    gy := WORLD / 2 - Y * WORLD / FMap.Width;
    GtaEditor.lookat(gx, gy, GtaEditor.groundheight(gx, gy), POINT_DISTANCE);
  end;
  HidePanel;
end;

procedure Twnd_worldmap.FollowCamera(Sender: TObject);
var
  now_: array[0..5] of single;
  i: integer;
begin
  for i := 0 to 2 do
  begin
    now_[i]     := Camera.Position[i];
    now_[i + 3] := Camera.View[i];
  end;
  if CompareMem(@now_, @FCamera, SizeOf(now_)) then
    exit;
  Move(now_, FCamera, SizeOf(now_));
  FBox.Invalidate;
end;

finalization
  whole.Free;
end.
