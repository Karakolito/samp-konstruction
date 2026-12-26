"""Dibuja el logo (una K hecha con un martillo y un destornillador) y escribe editor_mod.ico
y logo_layers.bin, con sus piezas sueltas para la animacion de entrada (u_intro.pas).

  python logo.py [vista.png]     necesita Pillow

Las medidas van sobre un lienzo de 256. Por debajo de 40 px se usa una version mas
gruesa y sin detalles, que si no no se distingue. """
import math, os, sys, zlib
from PIL import Image, ImageDraw

BACK, LINE = (25, 27, 30), (70, 74, 80)       # los de los paneles (u_overlay)
YELLOW, SHADE = (255, 217, 26), (214, 170, 0)
STEEL, STEEL2 = (242, 242, 242), (176, 182, 190)
SIZES = (16, 20, 24, 32, 40, 48, 64, 128, 256)
SS = 8

# Piezas de logo_layers.bin, en este orden: cuadros de 256 en filas de 4, de abajo arriba. BGRA con el
# color ya multiplicado por la opacidad, comprimido con zlib. 'groove' es una sola ranura, en el centro
# del mango: u_intro la repite alrededor para que parezca que gira.
LAYERS = ('box', 'handle', 'blade', 'groove', 'arm', 'hammer')
ALL = ('box', 'handle', 'blade', 'grooves', 'arm', 'hammer')


def draw(size, parts=ALL):
    small = size < 40
    n = size * SS
    im = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    k = n / 256

    def poly(points, color):
        d.polygon([(x * k, y * k) for x, y in points], fill=color)

    def box(x0, y0, x1, y1, color, r=0):
        d.rounded_rectangle((x0 * k, y0 * k, x1 * k - 1, y1 * k - 1), r * k, fill=color)

    if 'box' in parts:
        m = 0 if small else 4
        box(m, m, 256 - m, 256 - m, LINE, 52)
        e = 0 if small else 4
        box(m + e, m + e, 256 - m - e, 256 - m - e, BACK, 48)

    w = 27 if small else 23                    # medio grosor de los palos
    ax, ay = 86, 170
    bx, by = 172, 84
    u = math.sqrt(0.5)

    # destornillador: la pierna, con la punta hacia abajo. Coordenadas a lo largo (a) y a lo ancho (b)
    sx, sy = 124, 134
    ex, ey = 210, 226
    L = math.hypot(ex - sx, ey - sy)
    dx, dy = (ex - sx) / L, (ey - sy) / L

    def leg(points, color):
        poly([(sx + dx * a - dy * b, sy + dy * a + dx * b) for a, b in points], color)

    h = L * 0.60                               # hasta donde llega el mango
    s = 13 if small else 9
    end = L - 22 if 'blade' in parts else L - 18      # suelto, sigue un poco bajo la punta
    rod = [(h - 4, -s), (end, -s), (end, s), (h - 4, s)]
    blade = [(L - 22, -s), (L - 14, -s - 5), (L, -s - 1), (L, s + 1), (L - 14, s + 5), (L - 22, s)]
    if 'handle' in parts:
        leg([(0, -w), (h - 10, -w), (h, -w + 9), (h, w - 9), (h - 10, w), (0, w)], YELLOW)
        leg(rod, STEEL)
    if 'blade' in parts:
        leg(blade, STEEL)
    grooves = (-9, 9) if 'grooves' in parts else (0,) if 'groove' in parts else ()
    if not small:
        for b in grooves:
            leg([(26, b - 2.5), (h - 14, b - 2.5), (h - 14, b + 2.5), (26, b + 2.5)], SHADE)

    # brazo de arriba, corto para dejar sitio al martillo; un hueco lo separa del destornillador
    if 'arm' in parts:
        if not small:
            g = w + 6
            poly([(ax, ay), (bx, by), (bx + g * u, by + g * u), (ax + g * u, ay + g * u)], BACK)
        poly([(ax - w * u, ay - w * u), (bx - w * u, by - w * u), (bx + w * u, by + w * u), (ax + w * u, ay + w * u)], YELLOW)

    # martillo: el palo vertical y su cabeza, con la una a la izquierda y la cara a la derecha
    if 'hammer' in parts:
        hw = 25 if small else 22
        cx = 84
        box(cx - hw, 60, cx + hw, 226, YELLOW, 8)
        if not small:
            box(cx - hw, 196, cx + hw, 203, SHADE)
            box(cx - hw, 209, cx + hw, 216, SHADE)
        t, b = (28, 80) if small else (32, 78)
        box(cx - hw - 4, t, cx + hw + 12, b, STEEL, 4)
        box(cx + hw + 8, t - 2, cx + hw + 26, b + 2, STEEL if small else STEEL2, 5)
        poly([(cx - hw, t), (cx - hw - 22, t + 6), (22, b + 10), (30, b + 14), (cx - hw - 12, b - 12), (cx - hw, b)], STEEL)
    return im.resize((size, size), Image.LANCZOS)


def write_layers(path):
    sheet = Image.new('RGBA', (1024, 512), (0, 0, 0, 0))
    for i, name in enumerate(LAYERS):
        sheet.paste(draw(256, (name,)), (i % 4 * 256, i // 4 * 256))
    data = sheet.convert('RGBa').tobytes('raw', 'BGRa')
    with open(path, 'wb') as f:
        f.write(zlib.compress(data, 9))
    return sheet


if __name__ == '__main__':
    images = [draw(s) for s in SIZES]
    folder = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(folder, 'editor_mod.ico')
    write_layers(os.path.join(folder, 'logo_layers.bin'))
    # sin comprimir: con PNG dentro del icono, el editor se queda parado al arrancar
    images[-1].save(out, sizes=[(s, s) for s in SIZES], append_images=images[:-1], bitmap_format='bmp')
    if len(sys.argv) > 1:
        sheet = Image.new('RGB', (1000, 420), (255, 255, 255))
        sheet.paste((32, 32, 32), (0, 290, 1000, 420))
        sheet.paste(images[-1], (10, 15), images[-1])
        big = images[3].resize((256, 256), Image.NEAREST); sheet.paste(big, (290, 15), big)
        big = images[0].resize((256, 256), Image.NEAREST); sheet.paste(big, (570, 15), big)
        x = 10
        for i in images[:-1]:
            sheet.paste(i, (x, 291), i); x += i.width + 14
        sheet.save(sys.argv[1])
