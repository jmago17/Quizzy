"""Compone capturas de la App Store: titular arriba + dispositivo.
Uso: compose.py <iphone|ipad> <es|en> <dir_capturas> <dir_reloj> <dir_salida> <orden,separado,por,comas>
  p. ej. murdoku,hub,wordle,anygram,decoder,arrows,crossword,planes,watch
Si las capturas ya traen el marco real del dispositivo (ficheros `*_framed.png` de `frames`, ver `enmarcar.sh`), se pegan
tal cual con su sombra; si no, se dibuja un marco genérico de esquinas redondeadas."""
import sys, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

kind, lang, src, watchdir, out = sys.argv[1:6]
W, H = (1320, 2868) if kind == 'iphone' else (2064, 2752)
K = W / 1320 if kind == 'iphone' else 1.25  # escala tipográfica
SF = '/System/Library/Fonts/SFNS.ttf'

def font(size, weight):
    f = ImageFont.truetype(SF, int(size))
    axes = f.get_variation_axes()
    vals = []
    for a in axes:
        n = a['name'] if isinstance(a['name'], str) else a['name'].decode()
        if 'eight' in n: vals.append(weight)
        elif 'idth' in n: vals.append(100)
        elif 'ptical' in n: vals.append(min(max(size, a['minimum']), a['maximum']))
        else: vals.append(a['default'])
    f.set_variation_by_axes(vals)
    return f

T = {
 'es': {
  'murdoku': ('MISTERIO', 'Resuelve un asesinato\npor pura deducción', (232, 168, 92)),
  'hub': ('DOCE PASATIEMPOS', 'Una partida nueva\ncada día', (142, 190, 240)),
  'wordle': ('PALABRO', 'La palabra del día,\nen seis intentos', (150, 200, 120)),
  'anygram': ('ANYGRAM', 'Encuentra todos\nlos anagramas', (95, 205, 190)),
  'decoder': ('DECODER', 'Descifra el código\nde colores', (240, 170, 70)),
  'arrows': ('FLECHAZO', 'Niveles sin fin,\ntres vidas', (235, 120, 150)),
  'crossword': ('CRUCIGRAMAS', 'Autodefinido, mini\ny sopa de letras', (130, 160, 235)),
  'minicross': ('CRUCIGRAMAS', 'Autodefinido, mini\ny sopa de letras', (130, 160, 235)),
  'planes': ('ESCUADRÓN', 'Y un arcade\npara desconectar', (240, 200, 80)),
  'watch': ('APPLE WATCH', 'Arcades con\nla Corona Digital', (240, 120, 100)),
  'foot': 'Sin anuncios · Sin registro · Sin suscripción',
 },
 'en': {
  'murdoku': ('MYSTERY', 'Solve a murder\nby pure deduction', (232, 168, 92)),
  'hub': ('DAILY PUZZLES', 'A new game\nevery day', (142, 190, 240)),
  'wordle': ('PALABRO', 'Guess the word\nin six tries', (150, 200, 120)),
  'anygram': ('ANYGRAM', 'Find every\nanagram', (95, 205, 190)),
  'decoder': ('DECODER', 'Crack the\ncolour code', (240, 170, 70)),
  'arrows': ('FLY OUT', 'Endless levels,\nthree lives', (235, 120, 150)),
  'crossword': ('CROSSWORDS', 'Crossword, mini\nand word search', (130, 160, 235)),
  'minicross': ('CROSSWORDS', 'Crossword, mini\nand word search', (130, 160, 235)),
  'planes': ('SQUADRON', 'And an arcade\nto unwind', (240, 200, 80)),
  'watch': ('APPLE WATCH', 'Arcade games on\nthe Digital Crown', (240, 120, 100)),
  'foot': 'No ads · No sign-up · No subscription',
 },
}[lang]

def background(accent):
    bg = Image.new('RGB', (W, H), (13, 16, 28))
    px = Image.linear_gradient('L').resize((W, H))        # 0 arriba → 255 abajo
    top = Image.new('RGB', (W, H), (22, 28, 48)); bg = Image.composite(bg, top, px)
    glow = Image.new('L', (W // 8, H // 8), 0)
    ImageDraw.Draw(glow).ellipse((W // 8 * 0.05, -H // 8 * 0.18, W // 8 * 0.95, H // 8 * 0.30), fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(28)).resize((W, H))
    return Image.composite(Image.new('RGB', (W, H), accent), bg, glow)

def header(img, eyebrow, title, accent):
    d = ImageDraw.Draw(img)
    fe, ft = font(40 * K, 700), font(112 * K, 800)
    y = int(150 * K) if kind == 'iphone' else int(120 * K)
    tw = d.textlength(eyebrow, font=fe) + (len(eyebrow) - 1) * 7 * K
    x = (W - tw) / 2
    for ch in eyebrow:
        d.text((x, y), ch, font=fe, fill=accent); x += d.textlength(ch, font=fe) + 7 * K
    y += int(78 * K)
    for line in title.split('\n'):
        w = d.textlength(line, font=ft)
        d.text(((W - w) / 2, y), line, font=ft, fill=(255, 255, 255)); y += int(132 * K)
    return y

def rounded(im, r):
    m = Image.new('L', im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, im.width - 1, im.height - 1), r, fill=255)
    im = im.convert('RGBA'); im.putalpha(m); return im

def place(img, shot, top, width, radius, bleed=True):
    s = Image.open(shot).convert('RGB')
    h = int(s.height * width / s.width); s = s.resize((int(width), h), Image.LANCZOS)
    x = (W - s.width) // 2
    sh = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((x, top + 30, x + s.width, top + h + 30), radius, fill=(0, 0, 0, 170))
    img.paste(sh.filter(ImageFilter.GaussianBlur(45)), (0, 0), sh.filter(ImageFilter.GaussianBlur(45)))
    b = int(10 * K)  # marco
    fr = Image.new('RGBA', (s.width + 2 * b, h + 2 * b), (0, 0, 0, 0))
    ImageDraw.Draw(fr).rounded_rectangle((0, 0, fr.width - 1, fr.height - 1), radius + b, fill=(58, 66, 92, 255))
    img.paste(fr, (x - b, top - b), fr)
    s = rounded(s, radius); img.paste(s, (x, top), s)

def stem(f):
    return os.path.basename(f).split('_framed')[0].split('.')[0]

def find(name):
    fs = [f for f in sorted(os.listdir(src)) if not f.startswith('.')]
    for f in fs:                                  # nombre exacto primero («hub» no debe coger «hub2»)
        if stem(f) == name: return os.path.join(src, f)
    for f in fs:
        if name in f: return os.path.join(src, f)

def place_device(img, shot, top, width, max_h=None):
    """Pega un dispositivo ya enmarcado (PNG con alfa) centrado, con sombra sacada de su silueta."""
    s = Image.open(shot).convert('RGBA')
    h = int(s.height * width / s.width)
    if max_h and h > max_h: width = width * max_h / h; h = int(max_h)
    s = s.resize((int(width), h), Image.LANCZOS)
    paste_device(img, s, (W - s.width) // 2, int(top))
    return h

def paste_device(img, s, x, y, blur=45, drop=30, alpha=170):
    a = s.getchannel('A').point(lambda v: v * alpha // 255)
    sh = Image.new('RGBA', img.size, (0, 0, 0, 0))
    black = Image.new('RGBA', s.size, (0, 0, 0, 255)); black.putalpha(a)
    sh.paste(black, (x, y + drop), black)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    img.paste(sh, (0, 0), sh); img.paste(s, (x, y), s)

os.makedirs(out, exist_ok=True)
order = sys.argv[6].split(',')
for i, name in enumerate(order, 1):
    eyebrow, title, accent = T[name]
    img = background(accent)
    y = header(img, eyebrow, title, accent)
    if name == 'watch':
        ws = [os.path.join(watchdir, f) for f in sorted(os.listdir(watchdir)) if f.endswith('.jpg')]
        pick = [w for w in ws if any(k in w for k in ('planes', 'leaks', 'drift', 'bubbles'))][:4]
        cols = 2; gap = int(60 * K); ww = int((W * (0.84 if kind == 'iphone' else 0.56) - gap) / cols)
        hh0 = int(514 * ww / 422); blockh = 2 * hh0 + gap + int(60 * K) + int(60 * K)
        top0 = y + max(int(110 * K), (H - y - blockh) // 2)
        framed = [os.path.join(watchdir, f) for f in sorted(os.listdir(watchdir)) if f.endswith('_framed.png')]
        fpick = [w for w in framed if any(k in w for k in ('planes', 'leaks', 'drift', 'bubbles'))][:4]
        if len(fpick) == 4:                      # relojes con su caja y correa, 2 × 2
            gap = int(50 * K); foot = int(190 * K); s0 = Image.open(fpick[0])
            avail = H - y - int(90 * K) - foot
            ww = int(min((W * 0.86 - gap) / 2, (avail - gap) / 2 * s0.width / s0.height)); hh = int(s0.height * ww / s0.width)
            x0 = (W - (2 * ww + gap)) // 2; y0 = y + int(90 * K) + (avail - 2 * hh - gap) // 2
            for j, w in enumerate(fpick):
                s = Image.open(w).convert('RGBA').resize((ww, hh), Image.LANCZOS)
                paste_device(img, s, x0 + (j % 2) * (ww + gap), y0 + (j // 2) * (hh + gap), blur=int(26 * K), drop=int(18 * K))
            hh = 2 * hh + gap - int(60 * K)
            d = ImageDraw.Draw(img); ff = font(44 * K, 600); t = T['foot']
            d.text(((W - d.textlength(t, font=ff)) / 2, y0 + hh + int(130 * K)), t, font=ff, fill=(170, 180, 205))
            p = os.path.join(out, f'{i:02d}-{name}.jpg'); img.convert('RGB').save(p, quality=92); print(p, img.size)
            continue
        for j, w in enumerate(pick):
            s = Image.open(w).convert('RGB'); hh = int(s.height * ww / s.width); s = s.resize((ww, hh), Image.LANCZOS)
            x0 = (W - (cols * ww + gap)) // 2 + (j % cols) * (ww + gap); y0 = top0 + (j // cols) * (hh + gap)
            b = int(14 * K); r = int(ww * 0.2)
            fr = Image.new('RGBA', (ww + 2 * b, hh + 2 * b), (0, 0, 0, 0))
            ImageDraw.Draw(fr).rounded_rectangle((0, 0, fr.width - 1, fr.height - 1), r + b, fill=(48, 54, 74, 255))
            img.paste(fr, (x0 - b, y0 - b), fr); s = rounded(s, r); img.paste(s, (x0, y0), s)
        d = ImageDraw.Draw(img); ff = font(44 * K, 600); t = T['foot']
        d.text(((W - d.textlength(t, font=ff)) / 2, top0 + 2 * (hh + gap) + int(60 * K)), t, font=ff, fill=(170, 180, 205))
    else:
        f = find(name)
        if not f: print('FALTA', name); continue
        top = y + int(70 * K)
        if f.endswith('_framed.png'):
            if kind == 'iphone': place_device(img, f, top - int(10 * K), W * 0.86, max_h=H - top - int(60 * K))
            else: place_device(img, f, top - int(10 * K), W * 0.90, max_h=H - top - int(70 * K))
        elif kind == 'iphone': place(img, f, top, W * 0.80, int(96 * K))
        else:
            s = Image.open(f); width = (H - top - int(90 * K)) * s.width / s.height
            place(img, f, top, min(width, W * 0.86), int(40 * K))
    p = os.path.join(out, f'{i:02d}-{name}.jpg'); img.convert('RGB').save(p, quality=92); print(p, img.size)
