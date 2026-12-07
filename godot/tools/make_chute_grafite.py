"""Ferramenta (roda no computador, não vai no jogo): arte da skin de paraquedas "Marco Zero" (Temporada 1, rara).
Grafite no velame visto de cima, esticado: x = envergadura (ponta esquerda -> direita), y = corda (bordo de
ataque em cima). No mesmo jeito das skins do helicóptero e do avião: cores chapadas, contorno preto grosso,
escorridos de tinta e brilhos. Fundo grafite (cinza-chumbo) com névoa de spray, pichações finas no fundo,
respingos; no meio a peça principal DEADZONE em letras tortas (amarelo -> laranja), com sombra 3D roxa,
"nuvem" branca em volta, setas lima e ciano, e a faixa TEMPORADA 1 embaixo; selos T1 nas pontas.
Gera assets/vehicles/skins/chute_grafite.png (2048 x 576). Usa a fonte Anton do jogo (assets/fonts).
uso: python3 tools/make_chute_grafite.py
"""
import math
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SS = 2
W0, H0 = 2048, 576
W, H = W0 * SS, H0 * SS
OUT = "assets/vehicles/skins/chute_grafite.png"
FONT = "assets/fonts/Anton-Regular.ttf"
rng = random.Random(11)

INK = (10, 10, 14)
YEL = (255, 228, 40)
ORA = (255, 104, 16)
LIME = (150, 245, 40)
CYAN = (20, 215, 240)
PURP = (92, 30, 150)
PURP_D = (46, 12, 82)
WHITE = (248, 248, 246)


def L(a):
    return Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))


def A(im):
    return np.asarray(im, dtype=np.float32) / 255.0


def grow(m, r):
    """engorda a máscara r pixels (imagem final)"""
    if r <= 0:
        return m
    b = A(L(m).filter(ImageFilter.GaussianBlur(r * SS * 0.5)))
    return np.clip((b - 0.02) * 30, 0, 1) if r > 0 else m


def shift(m, dx, dy):
    return np.roll(np.roll(m, int(dy * SS), axis=0), int(dx * SS), axis=1)


def paint(img, m, col):
    """pinta a cor onde a máscara (0..1) está"""
    a = m[..., None]
    img[:] = img * (1 - a) + np.array(col, np.float32)[None, None, :] / 255.0 * a


def mask_draw(fn):
    im = Image.new("L", (W, H), 0)
    fn(ImageDraw.Draw(im))
    return A(im)


def P(x, y):
    return (x * SS, y * SS)


def bez(pts, n=40):
    out = []
    Pp = [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(Pp) - 2):
        p0, p1, p2, p3 = Pp[i - 1], Pp[i], Pp[i + 1], Pp[i + 2]
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t ** 3) for j in range(2)))
    out.append(pts[-1])
    return out


def tube(path, w0, w1):
    Lp, R = [], []
    n = len(path)
    for i, p in enumerate(path):
        a = path[max(0, i - 1)]
        b = path[min(n - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy) or 1
        nx, ny = -dy / ln, dx / ln
        w = (w0 + (w1 - w0) * i / (n - 1)) * 0.5
        Lp.append((p[0] + nx * w, p[1] + ny * w))
        R.append((p[0] - nx * w, p[1] - ny * w))
    return Lp + R[::-1]


def text_mask(txt, cx, cy, size, rots, dys, spacing=0.92, scales=None):
    """letras tortas: cada uma girada e com a base subindo e descendo"""
    font = ImageFont.truetype(FONT, int(size * SS))
    glyphs = []
    for i, ch in enumerate(txt):
        bb = font.getbbox(ch)
        gw, gh = bb[2] - bb[0], bb[3] - bb[1]
        g = Image.new("L", (gw + 40 * SS, gh + 40 * SS), 0)
        ImageDraw.Draw(g).text((20 * SS - bb[0], 20 * SS - bb[1]), ch, font=font, fill=255)
        sc = scales[i] if scales else 1.0
        if sc != 1.0:
            g = g.resize((int(g.width * sc), int(g.height * sc)), Image.LANCZOS)
        g = g.rotate(rots[i], resample=Image.BICUBIC, expand=True)
        glyphs.append((g, gw * sc))
    total = sum(gw for _, gw in glyphs) * spacing
    x = cx * SS - total / 2
    out = Image.new("L", (W, H), 0)
    for i, (g, gw) in enumerate(glyphs):
        px = int(x + gw * spacing / 2 - g.width / 2)
        py = int(cy * SS + dys[i] * SS - g.height / 2)
        out.paste(255, (px, py), g)
        x += gw * spacing
    return A(out)


img = np.zeros((H, W, 3), np.float32)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
u = xx / (W - 1)
v = yy / (H - 1)

# ---------------- fundo: cinza-chumbo com névoa de spray ----------------
base = np.array([34, 34, 40], np.float32) / 255
img[:] = base
noise = A(Image.effect_noise((W // 3, H // 3), 40).resize((W, H), Image.BILINEAR))
img *= (0.85 + 0.3 * noise[..., None])
haze = [(0.12, 0.35, LIME), (0.3, 0.75, CYAN), (0.5, 0.2, ORA), (0.7, 0.8, CYAN), (0.88, 0.4, LIME),
        (0.02, 0.8, ORA), (0.98, 0.75, ORA), (0.4, 0.95, LIME), (0.62, 0.05, LIME)]
for hx, hy, col in haze:
    r = 0.11 + rng.random() * 0.06
    d = ((u - hx) / r) ** 2 + ((v - hy) * 0.28 / r) ** 2
    a = np.exp(-d * 2.2) * 0.32
    paint(img, a, col)

# pichações finas no fundo (letras altas e retas, em branco gasto)
def pixo(d, x0, y0, h, n, wdt):
    x = x0
    for _ in range(n):
        kind = rng.randint(0, 5)
        w = h * (0.32 + rng.random() * 0.18)
        top, bot = y0, y0 + h
        if kind == 0:      # N alongado
            pts = [(x, bot), (x, top), (x + w, bot), (x + w, top)]
        elif kind == 1:    # A pontudo
            pts = [(x, bot), (x + w / 2, top - h * 0.12), (x + w, bot)]
            d.line([P(x + w * 0.2, y0 + h * 0.62), P(x + w * 0.8, y0 + h * 0.62)], fill=255, width=wdt)
        elif kind == 2:    # R / P quadrado com perna
            pts = [(x, bot), (x, top), (x + w, top), (x + w, y0 + h * 0.45), (x, y0 + h * 0.45), (x + w, bot)]
        elif kind == 3:    # E
            pts = [(x + w, top), (x, top), (x, bot), (x + w, bot)]
            d.line([P(x, y0 + h / 2), P(x + w * 0.8, y0 + h / 2)], fill=255, width=wdt)
        elif kind == 4:    # S anguloso
            pts = [(x + w, top), (x, top), (x, y0 + h / 2), (x + w, y0 + h / 2), (x + w, bot), (x, bot)]
        else:              # traço com cruz
            pts = [(x + w / 2, top - h * 0.1), (x + w / 2, bot + h * 0.08)]
            d.line([P(x, y0 + h * 0.3), P(x + w, y0 + h * 0.3)], fill=255, width=wdt)
        d.line([P(*p) for p in pts], fill=255, width=wdt, joint="curve")
        x += w + h * 0.14
    # sublinhado
    d.line([P(x0 - 6, y0 + h + 10), P(x - 4, y0 + h + 6)], fill=255, width=wdt)
    return x


tags = mask_draw(lambda d: [pixo(d, x, y, h, n, int(3 * SS)) for x, y, h, n in [
    (60, 40, 60, 6), (250, 120, 46, 5), (90, 360, 54, 7), (1450, 80, 50, 6), (1760, 300, 58, 6),
    (1530, 470, 44, 8), (420, 470, 40, 6), (1240, 24, 36, 5), (700, 24, 32, 6), (1880, 120, 40, 3),
    (330, 250, 34, 5), (1640, 200, 30, 6)]])
paint(img, tags * 0.42, WHITE)

# respingos e pingos de spray
def splats(d):
    for _ in range(120):
        x, y = rng.random() * W0, rng.random() * H0
        r = rng.random() ** 3 * 9 + 1.2
        d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=255)


for col in (LIME, CYAN, ORA, WHITE):
    paint(img, mask_draw(splats) * 0.85, col)

# ---------------- peça principal ----------------
CXm, CYm = 1024, 262
word = text_mask("DEADZONE", CXm, CYm, 232, rots=[7, -5, 6, -8, 5, -6, 8, -4],
                 dys=[-10, 12, -16, 8, -6, 14, -12, 6], spacing=0.95, scales=[1.12, 0.95, 1.0, 1.05, 0.95, 1.05, 1.0, 1.12])
ys, xs = np.nonzero(word > 0.5)
x0w, x1w, y0w, y1w = xs.min() / SS, xs.max() / SS, ys.min() / SS, ys.max() / SS

# setas (atrás da peça)
arrows = [
    ([(x0w + 40, y0w + 30), (x0w - 60, y0w - 40), (x0w - 170, y0w - 20)], LIME),
    ([(x1w - 40, y1w - 30), (x1w + 70, y1w + 40), (x1w + 190, y1w + 10)], CYAN),
    ([(x1w - 60, y0w + 20), (x1w + 40, y0w - 60), (x1w + 150, y0w - 70)], LIME),
    ([(x0w + 60, y1w - 20), (x0w - 40, y1w + 60), (x0w - 150, y1w + 50)], CYAN),
]


def arrow_mask(pts, w):
    def f(d):
        path = bez(pts, 20)
        d.polygon([P(*p) for p in tube(path, w, w * 0.8)], fill=255)
        ex, ey = path[-1]
        a = math.atan2(ey - path[-4][1], ex - path[-4][0])
        tip = (ex + math.cos(a) * w * 1.6, ey + math.sin(a) * w * 1.6)
        l = (ex + math.cos(a + 1.57) * w * 1.25, ey + math.sin(a + 1.57) * w * 1.25)
        r = (ex - math.cos(a + 1.57) * w * 1.25, ey - math.sin(a + 1.57) * w * 1.25)
        d.polygon([P(*tip), P(*l), P(*r)], fill=255)
    return mask_draw(f)


arr_masks = [(arrow_mask(p, 26), c) for p, c in arrows]
for m, c in arr_masks:
    paint(img, shift(grow(m, 5), 8, 8), INK)
for m, c in arr_masks:
    paint(img, grow(m, 5), INK)
    paint(img, m, c)
    paint(img, m * (1 - shift(m, 4, 5)), WHITE)

# sombra 3D (extrusão para baixo e para a direita)
ext = np.zeros_like(word)
for k in range(1, 23):
    ext = np.maximum(ext, shift(word, k * 0.8, k))
# nuvem em volta (branca com contorno preto) e sombra no tecido
cloud = grow(np.maximum(word, ext), 16)
# borda da nuvem em "bolhas"
bub = mask_draw(lambda d: [d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=255) for x, y, r in
                           [(x0w + (x1w - x0w) * t + rng.uniform(-10, 10), (y0w if k else y1w + 20) + rng.uniform(-8, 8),
                             rng.uniform(24, 40)) for k in (0, 1) for t in np.linspace(0, 1, 16)]])
cloud = np.clip(cloud + bub * grow(np.maximum(word, ext), 46), 0, 1)
paint(img, A(L(shift(cloud, 14, 16)).filter(ImageFilter.GaussianBlur(10 * SS))) * 0.7, INK)
paint(img, grow(cloud, 5), INK)
paint(img, cloud, WHITE)
# respingos ciano dentro da nuvem
paint(img, mask_draw(splats) * cloud * 0.9, CYAN)

# drips da peça (escorridos) — desenhados antes do contorno para ganharem a linha preta junto
def drips(d):
    cols = np.nonzero(word.max(axis=0) > 0.5)[0]
    for _ in range(26):
        cx = rng.choice(cols)
        ys_ = np.nonzero(word[:, cx] > 0.5)[0]
        by = ys_.max() / SS
        x = cx / SS
        ln = rng.uniform(18, 70)
        w = rng.uniform(5, 9)
        d.rounded_rectangle([P(x - w / 2, by - 6), P(x + w / 2, by + ln)], radius=int(w * SS / 2), fill=255)
        d.ellipse([P(x - w * 0.8, by + ln - w * 0.6), P(x + w * 0.8, by + ln + w)], fill=255)


drip = mask_draw(drips)
paint(img, grow(np.maximum(ext, 0), 5), INK)
# extrusão roxa com degradê (mais escura embaixo)
eg = np.clip((yy / SS - y0w) / max(1, (y1w - y0w)), 0, 1)[..., None]
ecol = (np.array(PURP) * (1 - eg) + np.array(PURP_D) * eg) / 255
img[:] = img * (1 - ext[..., None]) + ecol * ext[..., None]
# linhas de profundidade na extrusão
paint(img, ext * (1 - shift(ext, -3, -3)) * 0.6, INK)
fillm = np.clip(word + drip, 0, 1)
paint(img, grow(fillm, 6), INK)
# preenchimento: amarelo em cima, laranja embaixo, faixa ciano no meio
gy = np.clip((yy / SS - (y0w + 20)) / max(1, (y1w - y0w - 20)), 0, 1)[..., None]
fcol = (np.array(YEL) * (1 - gy) + np.array(ORA) * gy) / 255
band = (np.abs(yy / SS - (y0w + (y1w - y0w) * 0.62)) < 9)[..., None] * 1.0
fcol = fcol * (1 - band) + np.array(CYAN) / 255 * band
img[:] = img * (1 - fillm[..., None]) + fcol * fillm[..., None]

# brilhos brancos: borda de cima-esquerda das letras e riscos curtos
rim = word * (1 - shift(word, 5, 6))
paint(img, rim * 0.95, WHITE)
def shines(d):
    for _ in range(18):
        ys_, xs_ = np.nonzero(word[::8, ::8] > 0.5)
        k = rng.randrange(len(xs_))
        x, y = xs_[k] * 8 / SS, ys_[k] * 8 / SS
        d.line([P(x, y), P(x + 10, y - 14)], fill=255, width=int(5 * SS))
        d.ellipse([P(x + 13, y - 22), P(x + 19, y - 16)], fill=255)


paint(img, mask_draw(shines) * word, WHITE)

# estrelas de brilho (4 pontas)
def sparkle(d, x, y, r):
    pts = []
    for i in range(8):
        a = i * math.pi / 4 - math.pi / 2
        rr = r if i % 2 == 0 else r * 0.22
        pts.append(P(x + math.cos(a) * rr, y + math.sin(a) * rr))
    d.polygon(pts, fill=255)


spk = [(x0w + 30, y0w - 10, 30), (x1w - 10, y0w + 10, 24), (x1w - 200, y1w + 6, 20), (x0w + 260, y0w - 6, 18),
       (CXm + 40, y0w - 20, 22)]
sm = mask_draw(lambda d: [sparkle(d, x, y, r) for x, y, r in spk])
paint(img, grow(sm, 3), INK)
paint(img, sm, WHITE)

# faixa TEMPORADA 1 embaixo, inclinada
sub = text_mask("TEMPORADA 1", CXm + 120, y1w + 62, 70, rots=[3] * 11, dys=[i * -1.6 for i in range(11)], spacing=1.0)
paint(img, shift(grow(sub, 7), 6, 6), INK)
paint(img, grow(sub, 7), INK)
paint(img, grow(sub, 4), LIME)
paint(img, grow(sub, 1.2), INK)
paint(img, sub, WHITE)

# ---------------- selos T1 nas pontas ----------------
def badge(cx, cy, r, rot):
    disc = mask_draw(lambda d: d.ellipse([P(cx - r, cy - r), P(cx + r, cy + r)], fill=255))
    ring = mask_draw(lambda d: d.ellipse([P(cx - r * 0.82, cy - r * 0.82), P(cx + r * 0.82, cy + r * 0.82)], fill=255))
    paint(img, shift(grow(disc, 5), 6, 7), INK)
    paint(img, grow(disc, 5), INK)
    paint(img, disc, LIME)
    paint(img, disc * (1 - ring), INK)
    paint(img, ring * (1 - shift(ring, 4, 5)), WHITE)
    t = text_mask("T1", cx, cy, r * 1.15, rots=[rot, rot], dys=[0, 0], spacing=0.9)
    paint(img, grow(t, 4), INK)
    paint(img, t, WHITE)
    s = mask_draw(lambda d: sparkle(d, cx + r * 0.7, cy - r * 0.75, r * 0.3))
    paint(img, grow(s, 2), INK)
    paint(img, s, YEL)


badge(150, 250, 74, 8)
badge(1898, 250, 74, -8)

# ---------------- costuras das células e reforço do bordo de ataque ----------------
seam = np.zeros((H, W), np.float32)
for i in range(1, 24):
    x = int(W * i / 24)
    seam[:, max(0, x - 2):x + 2] = 1
img *= (1 - 0.14 * seam[..., None])
img[: 10 * SS] = np.array(ORA, np.float32) / 255 * 0.85

out = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((W0, H0), Image.LANCZOS)
out.save(OUT)
print("ok", OUT, out.size)
