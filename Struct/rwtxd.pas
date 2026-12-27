unit rwtxd;

interface

uses sysutils, math, dialogs, classes, opengl12, u_txdrecords;

const
  GL_RGBA4 = $8056;
  GL_RGB4  = $804F;

  // savage S3 texture compression
  GL_COMPRESSED_RGB_S3TC_DXT1_EXT  = $83F0;
  GL_COMPRESSED_RGBA_S3TC_DXT1_EXT = $83F1; // this one is rare, AVOID IT!
  GL_COMPRESSED_RGBA_S3TC_DXT3_EXT = $83F2;
  GL_COMPRESSED_RGBA_S3TC_DXT5_EXT = $83F3;

type

  Tnamedtexture = packed record
    gltex: gluint;
    Name:  array[0..31] of char;
  end;

  Ttxdloader = class
  public
    Texturecount: integer;
    is_loaded:    boolean;
    textures:     array of Tnamedtexture;
    procedure unload;
    procedure loadfromfile(filen: string);
    procedure loadfromstream(ms: Tmemorystream; filen: string);
    function findglid(Name: string): gluint;
  end;

// Si una textura de OpenGL tiene partes transparentes. SetTextureAlpha, al crearla.
function TextureAlpha(gltex: gluint): boolean;
procedure SetTextureAlpha(gltex: gluint; alpha: boolean);
// Si una textura es de trama fina (una reja) o se ve entera a medias (un vidrio): ningun
// hueco queda lejos de algo que se vea. Para elegir objetos cuenta como si fuera solida.
// cut: en un modelo que el juego recorta por debajo de ALPHA_CUT.
function TextureDense(gltex: gluint; cut: boolean): boolean;
// Si buena parte de una textura es tan tenue que el juego solo la dibuja en un interior: un
// haz de luz. Ver GameInside, en u_gamelight.
function TextureFaint(gltex: gluint): boolean;
// Como se ve de lejos y de lado la textura activa, con los tamanos que tiene cargados.
procedure UseLevels(levels: integer);

implementation

uses u_edit, RenderWareDFF;

var
  alphas: array of byte;   // HAS_ALPHA...; por numero de textura, que OpenGL reutiliza

const
  HAS_ALPHA = 1;
  DENSE     = 2;   // ver TextureDense
  DENSE_CUT = 4;
  IS_FAINT  = 8;

function TextureAlpha(gltex: gluint): boolean;
begin
  Result := (gltex < gluint(length(alphas))) and (alphas[gltex] and HAS_ALPHA <> 0);
end;

function TextureDense(gltex: gluint; cut: boolean): boolean;
begin
  if gltex >= gluint(length(alphas)) then
    exit(False);
  if cut then
    Result := alphas[gltex] and DENSE_CUT <> 0
  else
    Result := alphas[gltex] and DENSE <> 0;
end;

function TextureFaint(gltex: gluint): boolean;
begin
  Result := (gltex < gluint(length(alphas))) and (alphas[gltex] and IS_FAINT <> 0);
end;

type
  TBytes_ = array of byte;

// La opacidad de cada punto del tamano grande, sacada del archivo. Pedirsela a OpenGL obliga
// a esperar a la tarjeta: era lo mas lento de cargar un modelo. format_: 0, sin comprimir.
procedure ReadAlpha(data: PByte; format_: longword; bits, w, h: integer; out pixels: TBytes_);
var
  x, y, bx, by, k, a0, a1, code: integer;
  block: PByte;
  levels: array[0..7] of byte;
  codes: qword;
  two: word;
begin
  setlength(pixels, w * h);
  if (format_ = GL_COMPRESSED_RGB_S3TC_DXT1_EXT) or ((format_ = 0) and (bits <> 32)) then
  begin
    fillchar(pixels[0], w * h, 255);
    exit;
  end;
  if format_ = 0 then
  begin
    for k := 0 to w * h - 1 do
      pixels[k] := data[k * 4 + 3];
    exit;
  end;
  block := data;
  for by := 0 to (h + 3) div 4 - 1 do
    for bx := 0 to (w + 3) div 4 - 1 do
    begin
      codes := 0;
      case format_ of
        GL_COMPRESSED_RGBA_S3TC_DXT1_EXT: codes := PLongword(block + 4)^;
        GL_COMPRESSED_RGBA_S3TC_DXT3_EXT: codes := PQWord(block)^;
        GL_COMPRESSED_RGBA_S3TC_DXT5_EXT:
        begin
          a0 := block[0];
          a1 := block[1];
          levels[0] := a0;
          levels[1] := a1;
          if a0 > a1 then
            for k := 1 to 6 do
              levels[k + 1] := ((7 - k) * a0 + k * a1) div 7
          else
          begin
            for k := 1 to 4 do
              levels[k + 1] := ((5 - k) * a0 + k * a1) div 5;
            levels[6] := 0;
            levels[7] := 255;
          end;
          codes := PQWord(block)^ shr 16;
        end;
      end;
      for y := by * 4 to by * 4 + 3 do
        for x := bx * 4 to bx * 4 + 3 do
        begin
          case format_ of
            GL_COMPRESSED_RGBA_S3TC_DXT1_EXT:
            begin
              code  := 255;   // solo es transparente el cuarto color, y si el primero no es mayor
              if (codes and 3 = 3) and (PWord(block)^ <= PWord(block + 2)^) then
                code := 0;
              codes := codes shr 2;
            end;
            GL_COMPRESSED_RGBA_S3TC_DXT3_EXT:
            begin
              code  := (codes and 15) * 17;
              codes := codes shr 4;
            end;
            else
            begin
              code  := levels[codes and 7];
              codes := codes shr 3;
            end;
          end;
          if (x < w) and (y < h) then
            pixels[y * w + x] := code;
        end;
      if format_ = GL_COMPRESSED_RGBA_S3TC_DXT1_EXT then
        Inc(block, 8)
      else
        Inc(block, 16);
    end;
end;

// Apunta si una textura es de trama fina o muy tenue. pixels: de ReadAlpha.
procedure MeasureDensity(gltex: gluint; w, h: integer; const pixels: TBytes_);
const
  GRID    = 32;   // basta con mirar unos 32 puntos por lado
  REACH   = 7;    // de esos puntos: lo mas lejos que puede quedar un hueco de lo visible
  FAINT   = 8;    // de 0 a 255; menos no se ve
  SHARE   = 4;    // muy tenue: al menos uno de cada tantos puntos
var
  step, gw, gh, i, count: integer;
  seen, grown: array of boolean;

  function AllSeen(limit: integer): boolean;
  var
    i, x, y, pass: integer;
  begin
    for y := 0 to gh - 1 do
      for x := 0 to gw - 1 do
        seen[y * gw + x] := pixels[y * step * w + x * step] >= limit;
    // lo visible crece un punto por pasada; la textura se repite por los bordes
    for pass := 1 to min(gw, gh) * REACH div GRID do
    begin
      for y := 0 to gh - 1 do
        for x := 0 to gw - 1 do
          grown[y * gw + x] := seen[y * gw + x] or seen[y * gw + (x + 1) mod gw] or seen[y * gw + (x + gw - 1) mod gw];
      for y := 0 to gh - 1 do
        for x := 0 to gw - 1 do
          seen[y * gw + x] := grown[y * gw + x] or grown[((y + 1) mod gh) * gw + x] or grown[((y + gh - 1) mod gh) * gw + x];
    end;
    Result := True;
    for i := 0 to gw * gh - 1 do
      Result := Result and seen[i];
  end;

begin
  if (w <= 0) or (h <= 0) then
    exit;

  step := max(1, min(w, h) div GRID);
  gw   := max(1, w div step);
  gh   := max(1, h div step);
  setlength(seen, gw * gh);
  setlength(grown, gw * gh);
  if AllSeen(FAINT) then
    alphas[gltex] := alphas[gltex] or DENSE;
  if AllSeen(ALPHA_CUT + 1) then
    alphas[gltex] := alphas[gltex] or DENSE_CUT;

  count := 0;
  for i := 0 to high(pixels) do
    if (pixels[i] >= FAINT) and (pixels[i] <= ALPHA_CUT) then
      Inc(count);
  if count * SHARE >= length(pixels) then
    alphas[gltex] := alphas[gltex] or IS_FAINT;
end;

procedure SetTextureAlpha(gltex: gluint; alpha: boolean);
begin
  if gltex >= gluint(length(alphas)) then
    setlength(alphas, gltex + 1024);
  alphas[gltex] := ord(alpha) * HAS_ALPHA;
end;


var
  // de la tarjeta; se piden una sola vez
  generate: procedure(target: GLenum); stdcall = nil;
  asked: boolean = False;
  works: boolean = False;     // generate no da errores
  most: single = 0;

procedure UseLevels(levels: integer);
const
  MAX_LEVEL      = $813D;
  ANISOTROPY     = $84FE;
  MAX_ANISOTROPY = $84FF;
begin
  if levels = 0 then
    exit;
  // casi todas las del juego traen solo el tamano grande: los demas los hace la tarjeta
  if levels = 1 then
  begin
    if asked = False then
      @generate := wglGetProcAddress('glGenerateMipmapEXT');
    asked := True;
    if not Assigned(generate) then
      exit;
    if works = False then
      while glGetError <> GL_NO_ERROR do;
    generate(GL_TEXTURE_2D);
    if works = False then
    begin
      if glGetError <> GL_NO_ERROR then
        exit;
      works := True;
    end;
  end
  else
    glTexParameteri(GL_TEXTURE_2D, MAX_LEVEL, levels - 1);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR_MIPMAP_LINEAR);
  if most = 0 then
  begin
    most := 1;   // sigue asi si la tarjeta no lo admite
    glGetFloatv(MAX_ANISOTROPY, @most);
    glGetError;
  end;
  if most > 1 then
    glTexParameterf(GL_TEXTURE_2D, ANISOTROPY, min(most, 8));
end;

{ Ttxdloader }

function Ttxdloader.findglid(Name: string): gluint;
var
  i: integer;
begin
  Result := 0;

  for i := 0 to high(textures) do
  begin
    if lowercase(textures[i].Name) = lowercase(Name) then
    begin
      Result := textures[i].gltex;
      exit;
    end;
  end;

end;

procedure Ttxdloader.loadfromfile(filen: string);
var
  ms: Tmemorystream;
begin
  ms := Tmemorystream.Create;
  ms.LoadFromFile(filen);
  loadfromstream(ms, filen);
  ms.Free;
end;

procedure Ttxdloader.loadfromstream(ms: Tmemorystream; filen: string);
var
  header: TTXD_file_header;
  texheader: TTXD_image_header;
  texcount: byte;
  i, j: integer;
  imgptr: pointer;
  lw, format_: longword;
  alpha: boolean;
  levels, block, w, h: integer;
  big: pointer;       // los datos del tamano grande
  pixels: TBytes_;
begin

  is_loaded := False;

  ms.position := 24;
	ms.Read(texcount, 1);

	ms.position := sizeof(header);

	if (texcount > 200) then begin
		 showmessage(format('%s contains unusual number of textures: %d - please investigate.', [filen, texcount]));
	end;

//	if filen = 'balloon_texts.txd' then
//	ms.SaveToFile('c:\dmp.txd');
		//showmessage('balloon');

  setlength(textures, texcount);

  for i := 0 to texcount - 1 do
  begin

    ms.Read(texheader, sizeof(texheader) - 4);
    fillchar(textures[i].Name, sizeof(textures[i].Name), 0);
    //textures[i].Name:= lowercase(textures[i].Name);
    move(texheader.Name, textures[i].Name, sizeof(texheader.Name));

    //glGetError)

    glGenTextures(1, @textures[i].gltex);
    glBindTexture(GL_TEXTURE_2D, textures[i].gltex);

    glTexEnvi(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);

    // en los de San Andreas lo dice un bit; en los antiguos, que tengan mascara
    if texheader.txdversion = 9 then
      alpha := odd(texheader.dxtcompression)
    else
      alpha := texheader.alphaname <> '';
    SetTextureAlpha(textures[i].gltex, alpha);

    if texheader.bitsperpixel = 0 then
      continue;
    //if texheader.bitsperpixel <> 16 then showmessage(inttostr(texheader.bitsperpixel));

    { txdversion: 9 bitsperpixel: 16 dxtcompression: 8 }
    // GL_BGRA_EXT, GL_BGR_EXT, GL_RGBA, GL_RGB

    // Todos los tamanos que trae: sin los pequenos, de lejos las rejas y los ladrillos
    // se rompen en puntos que cambian al mover la camara.
    levels := 0;
    format_ := 0;
    block   := 16;
    if copy(texheader.alpha_used, 0, 3) = 'DXT' then
      case texheader.alpha_used[3] of
        '1':
        begin
          block := 8;
          if alpha or (texheader.alphaname <> '') then
            format_ := GL_COMPRESSED_RGBA_S3TC_DXT1_EXT
          else
            format_ := GL_COMPRESSED_RGB_S3TC_DXT1_EXT;
        end;
        '3': format_ := GL_COMPRESSED_RGBA_S3TC_DXT3_EXT;
        '5': format_ := GL_COMPRESSED_RGBA_S3TC_DXT5_EXT;
      end;

    if (copy(texheader.alpha_used, 0, 3) = 'DXT') or (texheader.bitsperpixel in [24, 32]) then
      for j := 0 to max(texheader.mipmaps, 1) - 1 do
      begin
        ms.Read(lw, sizeof(lw));
        imgptr := pointer(longword(ms.Memory) + ms.position);
        if j = 0 then
          big := imgptr;
        w := max(texheader.Width shr j, 1);
        h := max(texheader.Height shr j, 1);

        // los ultimos pueden venir vacios: se para en el primero que no cuadra
        if (j = levels) and (ms.position + lw <= ms.size) then
          if format_ <> 0 then
          begin
            if lw = longword(((w + 3) div 4) * ((h + 3) div 4) * block) then
            begin
              glCompressedTexImage2DARB(GL_TEXTURE_2D, j, format_, w, h, 0, lw, imgptr);
              inc(levels);
            end;
          end
          else if lw = longword(w * h * (texheader.bitsperpixel div 8)) then
          begin
            if texheader.bitsperpixel = 32 then
              glTexImage2D(GL_TEXTURE_2D, j, 4, w, h, 0, GL_BGRA_EXT, GL_UNSIGNED_BYTE, imgptr)
            else
              glTexImage2D(GL_TEXTURE_2D, j, 3, w, h, 0, GL_BGR_EXT, GL_UNSIGNED_BYTE, imgptr);
            inc(levels);
          end;

        ms.seek(lw, sofromcurrent);
      end;
    UseLevels(levels);
    if alpha and (levels > 0) then
    begin
      ReadAlpha(big, format_, texheader.bitsperpixel, texheader.Width, texheader.Height, pixels);
      MeasureDensity(textures[i].gltex, texheader.Width, texheader.Height, pixels);
    end;
  end;

  is_loaded := True;

end;

procedure Ttxdloader.unload;
var
  i: integer;
  texuint: array[0..255] of gluint;
begin

  for i := 0 to high(textures) do
  begin
    texuint[i] := textures[i].gltex;
  end;

  glDeleteTextures(length(textures), @texuint[0]);

  setlength(textures, 0);

end;

end.

