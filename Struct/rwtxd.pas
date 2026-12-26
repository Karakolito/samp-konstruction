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

// Mira la textura activa y apunta si es de trama fina.
procedure MeasureDensity(gltex: gluint);
const
  GRID    = 32;   // basta con mirar unos 32 puntos por lado
  REACH   = 7;    // de esos puntos: lo mas lejos que puede quedar un hueco de lo visible
  FAINT   = 8;    // de 0 a 255; menos no se ve
var
  w, h, step, gw, gh: integer;
  pixels: array of byte;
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
  glGetTexLevelParameteriv(GL_TEXTURE_2D, 0, GL_TEXTURE_WIDTH, @w);
  glGetTexLevelParameteriv(GL_TEXTURE_2D, 0, GL_TEXTURE_HEIGHT, @h);
  if (w <= 0) or (h <= 0) then
    exit;
  setlength(pixels, w * h);
  glPixelStorei(GL_PACK_ALIGNMENT, 1);
  glGetTexImage(GL_TEXTURE_2D, 0, GL_ALPHA, GL_UNSIGNED_BYTE, @pixels[0]);
  glPixelStorei(GL_PACK_ALIGNMENT, 4);

  step := max(1, min(w, h) div GRID);
  gw   := max(1, w div step);
  gh   := max(1, h div step);
  setlength(seen, gw * gh);
  setlength(grown, gw * gh);
  if AllSeen(FAINT) then
    alphas[gltex] := alphas[gltex] or DENSE;
  if AllSeen(ALPHA_CUT + 1) then
    alphas[gltex] := alphas[gltex] or DENSE_CUT;
end;

procedure SetTextureAlpha(gltex: gluint; alpha: boolean);
begin
  if gltex >= gluint(length(alphas)) then
    setlength(alphas, gltex + 1024);
  alphas[gltex] := ord(alpha) * HAS_ALPHA;
end;


procedure UseLevels(levels: integer);
const
  MAX_LEVEL      = $813D;
  ANISOTROPY     = $84FE;
  MAX_ANISOTROPY = $84FF;
var
  most: single;
  generate: procedure(target: GLenum); stdcall;
begin
  if levels = 0 then
    exit;
  // casi todas las del juego traen solo el tamano grande: los demas los hace la tarjeta
  if levels = 1 then
  begin
    @generate := wglGetProcAddress('glGenerateMipmapEXT');
    if not Assigned(generate) then
      exit;
    while glGetError <> GL_NO_ERROR do;
    generate(GL_TEXTURE_2D);
    if glGetError <> GL_NO_ERROR then
      exit;
  end
  else
    glTexParameteri(GL_TEXTURE_2D, MAX_LEVEL, levels - 1);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR_MIPMAP_LINEAR);
  most := 1;   // sigue asi si la tarjeta no lo admite
  glGetFloatv(MAX_ANISOTROPY, @most);
  if most > 1 then
    glTexParameterf(GL_TEXTURE_2D, ANISOTROPY, min(most, 8));
  glGetError;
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
      MeasureDensity(textures[i].gltex);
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

