"""Imagen promocional de la compra «Kuizzy completo» (1024×1024, sin alfa, sin texto y distinta del icono):
nueve fichas con los colores de los juegos y, en la del centro, un candado abierto.
Uso: promo_iap.py <salida.png>"""
import sys
from PIL import Image, ImageDraw, ImageFilter

N, K = 1024, 4                       # tamaño final y sobremuestreo
W = N * K
img = Image.new('RGB', (W, W), (9, 20, 62))
glow = Image.new('L', (W // 16, W // 16), 0)
ImageDraw.Draw(glow).ellipse((6, 6, W // 16 - 6, W // 16 - 6), fill=150)
glow = glow.filter(ImageFilter.GaussianBlur(9)).resize((W, W))
img = Image.composite(Image.new('RGB', (W, W), (24, 44, 120)), img, glow)

COLORS = [(250, 190, 40), (130, 160, 235), (245, 115, 95),
          (150, 200, 120), None, (240, 120, 160),
          (235, 150, 70), (245, 115, 95), (63, 211, 198)]
side, gap = 236 * K, 34 * K
x0 = (W - 3 * side - 2 * gap) // 2

def tile(color, size, radius):
    """Ficha con volumen: base más oscura, cara y brillo arriba."""
    t = Image.new('RGBA', (size, size + 14 * K), (0, 0, 0, 0))
    d = ImageDraw.Draw(t)
    dark = tuple(int(c * 0.72) for c in color)
    d.rounded_rectangle((0, 14 * K, size, size + 14 * K), radius, fill=dark)
    d.rounded_rectangle((0, 0, size, size), radius, fill=color)
    shine = Image.new('L', (size, size), 0)
    ImageDraw.Draw(shine).rounded_rectangle((10 * K, 8 * K, size - 10 * K, size * 0.46), radius * 0.8, fill=58)
    shine = shine.filter(ImageFilter.GaussianBlur(10 * K))
    t.paste(Image.new('RGBA', (size, size), (255, 255, 255, 255)), (0, 0), shine)
    mask = Image.new('L', t.size, 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle((0, 14 * K, size, size + 14 * K), radius, fill=255)
    md.rounded_rectangle((0, 0, size, size), radius, fill=255)
    t.putalpha(mask)
    return t

def drop(layer, pos, blur, alpha):
    sh = Image.new('RGBA', (W, W), (0, 0, 0, 0))
    black = Image.new('RGBA', layer.size, (0, 0, 20, alpha)); black.putalpha(layer.getchannel('A').point(lambda v: v * alpha // 255))
    sh.paste(black, (pos[0], pos[1] + 18 * K), black)
    return sh.filter(ImageFilter.GaussianBlur(blur))

img = img.convert('RGBA')
for i, c in enumerate(COLORS):
    if c is None: continue
    t = tile(c, side, 58 * K)
    pos = (x0 + (i % 3) * (side + gap), x0 + (i // 3) * (side + gap) - 6 * K)
    img = Image.alpha_composite(img, drop(t, pos, 14 * K, 120)); img.paste(t, pos, t)

# Ficha central, más grande y blanca, con el candado abierto.
big = 300 * K
t = tile((250, 250, 252), big, 74 * K)
pos = ((W - big) // 2, (W - big) // 2 - 10 * K)
img = Image.alpha_composite(img, drop(t, pos, 22 * K, 170)); img.paste(t, pos, t)
d = ImageDraw.Draw(img)
cx, cy = W // 2, W // 2 - 10 * K
ink = (9, 20, 62)
bw, bh = 150 * K, 112 * K            # cuerpo
top = cy - 2 * K
lw = 24 * K                           # grosor del arco
r = 46 * K                            # radio exterior del arco
ax = cx - bw // 2 + 26 * K            # pata izquierda, dentro del cuerpo
ay = top - 74 * K
white = (250, 250, 252)
d.pieslice((ax, ay, ax + 2 * r, ay + 2 * r), 180, 360, fill=ink)           # arco: media corona
d.pieslice((ax + lw, ay + lw, ax + 2 * r - lw, ay + 2 * r - lw), 180, 360, fill=white)
d.rectangle((ax, ay + r - K, ax + lw, top + 4 * K), fill=ink)              # pata que entra en el cuerpo
d.rectangle((ax + 2 * r - lw, ay + r - K, ax + 2 * r, ay + r + 10 * K), fill=ink)   # pata suelta
d.ellipse((ax + 2 * r - lw, ay + r + 10 * K - lw // 2, ax + 2 * r, ay + r + 10 * K + lw // 2), fill=ink)
d.rounded_rectangle((cx - bw // 2, top, cx + bw // 2, top + bh), 26 * K, fill=ink)
d.ellipse((cx - 15 * K, top + 30 * K, cx + 15 * K, top + 60 * K), fill=(250, 250, 252))
d.rounded_rectangle((cx - 6 * K, top + 48 * K, cx + 6 * K, top + 84 * K), 6 * K, fill=(250, 250, 252))

img.convert('RGB').resize((N, N), Image.LANCZOS).save(sys.argv[1])
