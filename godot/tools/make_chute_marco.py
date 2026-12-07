"""Ferramenta (roda no computador, não vai no jogo): arte do paraquedas "Marco Zero" — prêmio do passe grátis
(Zone Pass) da Temporada 1. Velame visto de cima, esticado: x = envergadura (ponta esquerda -> direita),
y = corda (bordo de ataque em cima). Mesmo jeito das skins do helicóptero e do avião (cores chapadas, contorno
preto grosso, escorridos e brilhos), com cara de grafite em muro:
  - fundo: muro de tijolos cinza-chumbo, névoa de spray, pinceladas largas lima e ciano, retícula laranja
    nas pontas, respingos e estrelas;
  - meio: "MARCO ZERO" em letras de grafite (tortas, em arco, as das pontas maiores), preenchimento amarelo
    -> laranja com bolhas, linha branca por dentro, cortes, setas saindo das letras, bloco 3D roxo, contorno
    branco e preto, em cima de um respingo lima; coroa em cima; escorridos embaixo;
  - faixa ciano dobrada embaixo com "DEADZONE · TEMPORADA 1";
  - nas pontas: brasão com asas, coroa e "T1" em 3D.
Gera assets/vehicles/skins/chute_marco.png (2048 x 576). Usa a fonte Anton do jogo (assets/fonts).
uso: python3 tools/make_chute_marco.py
"""
import math
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SS = 2
W0, H0 = 2048, 576
W, H = W0 * SS, H0 * SS
OUT = "assets/vehicles/skins/chute_marco.png"
FONT = "assets/fonts/Anton-Regular.ttf"
rng = random.Random(5)

INK = (10, 10, 14)
YEL = (255, 232, 46)
GOLD = (255, 196, 30)
ORA = (255, 110, 18)
LIME = (150, 245, 40)
LIME_D = (60, 140, 16)
CYAN = (24, 214, 240)
CYAN_D = (8, 110, 150)
PURP = (100, 34, 160)
PURP_D = (44, 12, 80)
WHITE = (250, 250, 248)


# ---------------- utilidades ----------------
def L(a):
    return Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))


def A(im):
    return np.asarray(im, dtype=np.float32) / 255.0


def grow(m, r):
    if r <= 0:
        return m
    b = A(L(m).filter(ImageFilter.GaussianBlur(r * SS * 0.5)))
    return np.clip((b - 0.02) * 30, 0, 1)


def shrink(m, r):
    return 1 - grow(1 - m, r)


def soft(m, r):
    return A(L(m).filter(ImageFilter.GaussianBlur(r * SS)))


def shift(m, dx, dy):
    return np.roll(np.roll(m, int(round(dy * SS)), axis=0), int(round(dx * SS)), axis=1)


def C(c):
    return np.array(c, np.float32) / 255.0


def paint(img, m, col):
    a = np.clip(m, 0, 1)[..., None]
    img[:] = img * (1 - a) + (C(col) if not isinstance(col, np.ndarray) else col) * a


def mask_draw(fn):
    im = Image.new("L", (W, H), 0)
    fn(ImageDraw.Draw(im))
    return A(im)


def P(x, y):
    return (x * SS, y * SS)


def bez(pts, n=40):
    out = []
    Q = [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(Q) - 2):
        p0, p1, p2, p3 = Q[i - 1], Q[i], Q[i + 1], Q[i + 2]
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t ** 3) for j in range(2)))
    out.append(pts[-1])
    return out


def tube(path, w0, w1, prof=None):
    Lp, R = [], []
    n = len(path)
    for i, p in enumerate(path):
        a = path[max(0, i - 1)]
        b = path[min(n - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy) or 1
        nx, ny = -dy / ln, dx / ln
        t = i / (n - 1)
        w = (prof(t) if prof else w0 + (w1 - w0) * t) * 0.5
        Lp.append((p[0] + nx * w, p[1] + ny * w))
        R.append((p[0] - nx * w, p[1] - ny * w))
    return Lp + R[::-1]


def sparkle(d, x, y, r, fill=255):
    pts = []
    for i in range(8):
        a = i * math.pi / 4 - math.pi / 2
        rr = r if i % 2 == 0 else r * 0.2
        pts.append(P(x + math.cos(a) * rr, y + math.sin(a) * rr))
    d.polygon(pts, fill=fill)


def star5(d, x, y, r, fill=255):
    pts = []
    for i in range(10):
        a = i * math.pi / 5 - math.pi / 2
        rr = r if i % 2 == 0 else r * 0.45
        pts.append(P(x + math.cos(a) * rr, y + math.sin(a) * rr))
    d.polygon(pts, fill=fill)


def word_mask(txt, cx, cy, size, arc=0.0, rot_amp=0.0, end_scale=1.0, spacing=0.9, jitter=None):
    """letras de grafite: em arco (arc px: meio mais alto), giradas acompanhando o arco + um tanto torto,
    as das pontas maiores (end_scale). Devolve a máscara e a lista de caixas de cada letra."""
    font = ImageFont.truetype(FONT, int(size * SS))
    n = len(txt)
    glyphs = []
    for i, ch in enumerate(txt):
        t = i / max(1, n - 1) * 2 - 1
        sc = 1 + (end_scale - 1) * abs(t) ** 1.5
        if ch == " ":
            glyphs.append((None, size * 0.28 * SS * sc, 0))
            continue
        bb = font.getbbox(ch)
        gw, gh = bb[2] - bb[0], bb[3] - bb[1]
        g = Image.new("L", (gw + 60 * SS, gh + 60 * SS), 0)
        ImageDraw.Draw(g).text((30 * SS - bb[0], 30 * SS - bb[1]), ch, font=font, fill=255)
        g = g.resize((int(g.width * sc), int(g.height * sc)), Image.LANCZOS)
        rot = -t * arc * 0.09 + (jitter[i] if jitter else 0) * rot_amp
        g = g.rotate(rot, resample=Image.BICUBIC, expand=True)
        glyphs.append((g, gw * sc, sc))
    total = sum(gw for _, gw, _ in glyphs) * spacing
    x = cx * SS - total / 2
    out = Image.new("L", (W, H), 0)
    boxes = []
    for i, (g, gw, sc) in enumerate(glyphs):
        t = i / max(1, n - 1) * 2 - 1
        if g is not None:
            px = int(x + gw * spacing / 2 - g.width / 2)
            py = int(cy * SS + arc * SS * t * t - arc * SS - g.height / 2)
            out.paste(255, (px, py), g)
            a = np.asarray(g) > 127
            ys, xs = np.nonzero(a)
            boxes.append(((px + xs.min()) / SS, (py + ys.min()) / SS, (px + xs.max()) / SS, (py + ys.max()) / SS))
        x += gw * spacing
    return A(out), boxes


def bbox(m):
    ys, xs = np.nonzero(m > 0.5)
    return xs.min() / SS, ys.min() / SS, xs.max() / SS, ys.max() / SS


img = np.zeros((H, W, 3), np.float32)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
u = xx / (W - 1)
v = yy / (H - 1)
X = xx / SS
Y = yy / SS

# ================= fundo =================
img[:] = C((36, 36, 42))
# muro de tijolos (bem discreto)
bh, bw = 30, 78
row = np.floor(Y / bh)
bx = (X + (row % 2) * bw / 2) % bw
by = Y % bh
mortar = ((by < 3) | (bx < 3)).astype(np.float32)
brick_id = row * 97 + np.floor((X + (row % 2) * bw / 2) / bw)
tone = (np.sin(brick_id * 12.9898) * 43758.5453) % 1.0
img *= (0.9 + 0.12 * tone[..., None]) * (1 - 0.25 * mortar[..., None])
grain = A(Image.effect_noise((W // 2, H // 2), 50).resize((W, H), Image.BILINEAR))
img *= (0.9 + 0.2 * grain[..., None])
# névoa de spray
for hx, hy, r, col, k in [(0.5, 0.45, 0.2, CYAN, 0.22), (0.25, 0.6, 0.16, LIME, 0.2), (0.75, 0.6, 0.16, LIME, 0.2),
                          (0.06, 0.45, 0.1, ORA, 0.3), (0.94, 0.45, 0.1, ORA, 0.3), (0.5, 0.95, 0.2, ORA, 0.18)]:
    d = ((u - hx) / r) ** 2 + ((v - hy) * 0.28 / r) ** 2
    paint(img, np.exp(-d * 2.0) * k, col)

# retícula (pontinhos) laranja nas pontas, crescendo para fora
cell = 13
gx = (X % cell) - cell / 2
gy = ((Y + (np.floor(X / cell) % 2) * cell / 2) % cell) - cell / 2
edge = np.clip((np.abs(u - 0.5) - 0.3) / 0.2, 0, 1)
rad = edge * cell * 0.36
dots = np.clip(rad - np.sqrt(gx * gx + gy * gy) + 0.5, 0, 1)
paint(img, dots * 0.32, ORA)


# pinceladas largas (spray em faixa) atrás da peça
def brush(path, w, col, alpha=0.9):
    pts = bez(path, 30)
    m = mask_draw(lambda d: d.polygon([P(*p) for p in tube(pts, w * 0.3, w, lambda t: w * (0.35 + 0.65 * math.sin(math.pi * min(1, t * 1.15)) ** 0.5))], fill=255))
    streak = A(Image.effect_noise((W // 40, H // 2), 60).resize((W, H), Image.BICUBIC))
    m = soft(m, 1.5) * (0.72 + 0.28 * streak)
    paint(img, shift(m, 6, 7) * 0.5, INK)
    paint(img, m * alpha, col)


brush([(230, 470), (420, 380), (640, 330), (860, 300)], 120, LIME_D, 0.75)
brush([(1818, 110), (1620, 190), (1400, 240), (1180, 270)], 120, CYAN_D, 0.75)
brush([(120, 130), (330, 170), (520, 150)], 60, CYAN_D, 0.6)
brush([(1930, 470), (1720, 440), (1530, 470)], 60, LIME_D, 0.6)

# respingos
def splats(d, n, area=None):
    for _ in range(n):
        if area:
            x, y = rng.uniform(area[0], area[2]), rng.uniform(area[1], area[3])
        else:
            x, y = rng.random() * W0, rng.random() * H0
        r = rng.random() ** 3 * 7 + 1.2
        d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=255)


for col in (LIME, CYAN, ORA, WHITE):
    paint(img, mask_draw(lambda d: splats(d, 34)) * 0.8, col)
# estrelinhas de brilho espalhadas
sp = mask_draw(lambda d: [sparkle(d, rng.uniform(40, 2000), rng.uniform(30, 550), rng.uniform(6, 13)) for _ in range(22)])
paint(img, sp * 0.9, WHITE)

# ================= peça principal: MARCO ZERO =================
CXm, CYm = 1024, 262
word, boxes = word_mask("MARCO ZERO", CXm, CYm, 205, arc=26, rot_amp=5, end_scale=1.22, spacing=0.93,
                        jitter=[1, -0.6, 0.8, -1, 0.5, 0, -0.8, 1, -0.5, 0.9])
x0w, y0w, x1w, y1w = bbox(word)

# setas saindo das letras (M para a esquerda e para cima, O final para a direita e para baixo)
def arrow(path, w):
    def f(d):
        pts = bez(path, 20)
        d.polygon([P(*p) for p in tube(pts, w, w * 0.75)], fill=255)
        ex, ey = pts[-1]
        a = math.atan2(ey - pts[-4][1], ex - pts[-4][0])
        tip = (ex + math.cos(a) * w * 1.7, ey + math.sin(a) * w * 1.7)
        l = (ex + math.cos(a + 1.57) * w * 1.3 - math.cos(a) * w * 0.3, ey + math.sin(a + 1.57) * w * 1.3 - math.sin(a) * w * 0.3)
        r = (ex - math.cos(a + 1.57) * w * 1.3 - math.cos(a) * w * 0.3, ey - math.sin(a + 1.57) * w * 1.3 - math.sin(a) * w * 0.3)
        d.polygon([P(*tip), P(*l), P(*r)], fill=255)
    return mask_draw(f)


bM = boxes[0]
bO = boxes[-1]
arrows = arrow([(bM[0] + 30, bM[1] + 40), (bM[0] - 40, bM[1] - 4), (bM[0] - 120, bM[1] - 30)], 24)
arrows = np.maximum(arrows, arrow([(bO[2] - 30, bO[3] - 40), (bO[2] + 40, bO[3] + 2), (bO[2] + 125, bO[3] + 24)], 24))
arrows = np.maximum(arrows, arrow([(boxes[3][2] - 10, boxes[3][1] + 20), (boxes[3][2] + 30, boxes[3][1] - 34), (boxes[3][2] + 20, boxes[3][1] - 70)], 18))
letters = np.maximum(word, arrows)

# respingo lima atrás da peça (forma de mancha com pontas e gotas)
def splash(d):
    cx, cy = CXm, CYm - 6
    pts = []
    N = 64
    for i in range(N):
        a = i / N * 2 * math.pi
        rx, ry = 600, 158
        r = 1.0 + 0.05 * math.sin(a * 5 + 1) + (0.16 if i % 4 == 0 else 0) * (0.5 + rng.random() * 0.5)
        pts.append(P(cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r))
    d.polygon(pts, fill=255)
    for _ in range(26):
        a = rng.random() * 2 * math.pi
        rr = rng.uniform(1.12, 1.35)
        x, y = cx + math.cos(a) * 620 * rr, cy + math.sin(a) * 170 * rr
        r = rng.uniform(5, 14)
        d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=255)


spl = mask_draw(splash)
spl = np.clip(spl * (1 - soft(letters, 0.1) * 0), 0, 1)
paint(img, soft(shift(spl, 12, 14), 6) * 0.7, INK)
paint(img, grow(spl, 4), INK)
sg = np.clip((Y - (CYm - 190)) / 380, 0, 1)[..., None]
paint(img, spl, C(LIME) * (1 - sg) + C(LIME_D) * sg)
# retícula escura no respingo (textura de spray)
paint(img, spl * dots.clip(0, 1) * 0 + spl * np.clip(0.5 - np.sqrt(gx * gx + gy * gy) / cell, 0, 1) * 0.35 * (Y > CYm), LIME_D)

# escorridos das letras (cor do preenchimento, saem do pé das letras)
def drips(d):
    for (bx0, by0, bx1, by1) in boxes:
        for _ in range(2 if rng.random() < 0.6 else 1):
            x = rng.uniform(bx0 + 14, bx1 - 14)
            col = int(x * SS)
            ys = np.nonzero(word[:, col] > 0.5)[0]
            if len(ys) == 0:
                continue
            bot = ys.max() / SS
            ln = rng.uniform(16, 58)
            w = rng.uniform(7, 11)
            d.rounded_rectangle([P(x - w / 2, bot - 8), P(x + w / 2, bot + ln)], radius=int(w * SS / 2), fill=255)
            d.ellipse([P(x - w * 0.85, bot + ln - w * 0.7), P(x + w * 0.85, bot + ln + w)], fill=255)


drip = mask_draw(drips)
fillm = np.clip(letters + drip, 0, 1)

# bloco 3D (para baixo e para a direita)
ext = np.zeros_like(word)
for k in range(1, 20):
    ext = np.maximum(ext, shift(letters, k * 0.7, k))
ext = np.clip(ext - fillm, 0, 1)
allp = np.clip(fillm + ext, 0, 1)
# contorno branco grosso e preto por fora
paint(img, grow(allp, 13), INK)
paint(img, grow(allp, 10), WHITE)
paint(img, grow(allp, 4), INK)
eg = np.clip((Y - y0w) / max(1, (y1w - y0w + 30)), 0, 1)[..., None]
paint(img, ext, C(PURP) * (1 - eg) + C(PURP_D) * eg)
paint(img, ext * (1 - shift(ext, -2.5, -2.5)) * 0.55, INK)       # quinas do bloco
paint(img, grow(fillm, 3) * (1 - fillm), INK)
# preenchimento: amarelo -> dourado -> laranja, setas lima
gyy = np.clip((Y - y0w) / max(1, (y1w - y0w)), 0, 1)[..., None]
fcol = np.where(gyy < 0.5, C(YEL) * (1 - gyy * 2) + C(GOLD) * gyy * 2, C(GOLD) * (2 - gyy * 2) + C(ORA) * (gyy * 2 - 1))
paint(img, fillm, fcol)
paint(img, arrows * (1 - word), np.where(gyy < 0.5, C(LIME), C(LIME)))
# bolhas mais claras na metade de baixo
bub = mask_draw(lambda d: [d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=255) for x, y, r in
                           [(rng.uniform(x0w, x1w), rng.uniform(CYm - 10, y1w + 30), rng.uniform(4, 12)) for _ in range(160)]])
paint(img, bub * word * 0.55, C((255, 236, 150)))
# linha branca por dentro (inline) e brilho de cima
inner = shrink(word, 7) * (1 - shrink(word, 10))
paint(img, inner * 0.9, WHITE)
paint(img, word * (1 - shift(word, 4, 5)) * 0.85, WHITE)
# cortes diagonais (quebras do grafite)
def cuts(d):
    for (bx0, by0, bx1, by1) in boxes:
        if rng.random() < 0.55:
            y = rng.uniform(by0 + (by1 - by0) * 0.35, by0 + (by1 - by0) * 0.7)
            d.line([P(bx0 - 4, y + 10), P(bx1 + 4, y - 10)], fill=255, width=int(4 * SS))


# brilhos (riscos e estrelas) por cima das letras
def shines(d):
    for (bx0, by0, bx1, by1) in boxes:
        x, y = bx0 + (bx1 - bx0) * 0.3, by0 + (by1 - by0) * 0.2
        d.line([P(x, y + 18), P(x + 9, y)], fill=255, width=int(6 * SS))
        d.ellipse([P(x + 11, y - 9), P(x + 18, y - 2)], fill=255)


paint(img, mask_draw(shines) * shrink(word, 2), WHITE)
sk = mask_draw(lambda d: [sparkle(d, x, y, r) for x, y, r in
                          [(boxes[0][0] + 10, boxes[0][1] + 6, 30), (boxes[4][2] - 6, boxes[4][1] + 10, 22),
                           (boxes[6][0] + 20, boxes[6][3] - 10, 20), (boxes[-1][2] - 10, boxes[-1][1] + 4, 28)]])
paint(img, grow(sk, 3), INK)
paint(img, sk, WHITE)

# coroa em cima do meio
def crown(d, cx, cy, s):
    pts = [(-1, 0.55), (-1.05, -0.45), (-0.55, 0.0), (-0.28, -0.75), (0, -0.05), (0.28, -0.75), (0.55, 0.0), (1.05, -0.45), (1, 0.55)]
    d.polygon([P(cx + x * s, cy + y * s) for x, y in pts], fill=255)


cw = mask_draw(lambda d: crown(d, CXm, y0w - 34, 62))
ctip = mask_draw(lambda d: [d.ellipse([P(CXm + x * 62 - 9, y0w - 34 + y * 62 - 9), P(CXm + x * 62 + 9, y0w - 34 + y * 62 + 9)], fill=255)
                            for x, y in [(-1.05, -0.45), (-0.28, -0.75), (0.28, -0.75), (1.05, -0.45)]])
crw = np.clip(cw + ctip, 0, 1)
paint(img, shift(grow(crw, 5), 6, 7), INK)
paint(img, grow(crw, 5), INK)
cg = np.clip((Y - (y0w - 90)) / 90, 0, 1)[..., None]
paint(img, crw, C(YEL) * (1 - cg) + C(ORA) * cg)
paint(img, crw * (1 - shift(crw, 3, 4)), WHITE)
band = mask_draw(lambda d: d.rectangle([P(CXm - 62, y0w - 34 + 0.25 * 62), P(CXm + 62, y0w - 34 + 0.55 * 62)], fill=255)) * cw
paint(img, band * 0.35, INK)
gems = mask_draw(lambda d: [d.ellipse([P(CXm + x - 7, y0w - 34 + 0.4 * 62 - 7), P(CXm + x + 7, y0w - 34 + 0.4 * 62 + 7)], fill=255) for x in (-34, 0, 34)])
paint(img, grow(gems, 2), INK)
paint(img, gems, CYAN)

# ================= faixa DEADZONE · TEMPORADA 1 =================
rb_y = y1w + 62
rb_x0, rb_x1 = CXm - 330, CXm + 330
def ribbon_pts(x0, x1, yc, h, sag):
    top = [(x, yc - h / 2 + sag * (1 - ((x - (x0 + x1) / 2) / ((x1 - x0) / 2)) ** 2)) for x in np.linspace(x0, x1, 40)]
    bot = [(x, y + h) for x, y in top[::-1]]
    return top + bot


body = mask_draw(lambda d: d.polygon([P(*p) for p in ribbon_pts(rb_x0, rb_x1, rb_y, 56, 14)], fill=255))
tails = mask_draw(lambda d: [d.polygon([P(*p) for p in t], fill=255) for t in [
    [(rb_x0 + 10, rb_y - 10), (rb_x0 - 80, rb_y - 4), (rb_x0 - 52, rb_y + 22), (rb_x0 - 84, rb_y + 50), (rb_x0 + 10, rb_y + 46)],
    [(rb_x1 - 10, rb_y - 10), (rb_x1 + 80, rb_y - 4), (rb_x1 + 52, rb_y + 22), (rb_x1 + 84, rb_y + 50), (rb_x1 - 10, rb_y + 46)]]])
folds = mask_draw(lambda d: [d.polygon([P(*p) for p in t], fill=255) for t in [
    [(rb_x0 + 10, rb_y + 32), (rb_x0 + 10, rb_y + 46), (rb_x0 + 28, rb_y + 32)],
    [(rb_x1 - 10, rb_y + 32), (rb_x1 - 10, rb_y + 46), (rb_x1 - 28, rb_y + 32)]]])
paint(img, shift(grow(np.maximum(body, tails), 5), 6, 7), INK)
paint(img, grow(np.maximum(body, tails), 5), INK)
paint(img, tails, CYAN_D)
paint(img, folds, INK)
rg = np.clip((Y - (rb_y - 28)) / 60, 0, 1)[..., None]
paint(img, body, C(CYAN) * (1 - rg * 0.45) + C(CYAN_D) * rg * 0.45)
paint(img, body * (1 - shift(body, 0, 4)) * 0.9, WHITE)
txt = "DEADZONE    TEMPORADA 1"
rt, rboxes = word_mask(txt, CXm, rb_y + 30, 40, arc=-14, rot_amp=0, end_scale=1.0, spacing=1.04)
rt = rt * 1.0
paint(img, grow(rt, 3.5), INK)
paint(img, rt, WHITE)
# estrela entre as duas palavras
sx_ = (rboxes[7][2] + rboxes[8][0]) / 2
sy_ = (rboxes[7][1] + rboxes[7][3]) / 2
st = mask_draw(lambda d: star5(d, sx_, sy_, 13))
paint(img, grow(st, 2.5), INK)
paint(img, st, YEL)

# ================= brasões T1 nas pontas =================
def emblem(cx, cy, flip):
    s = 1.0
    # asas (penas em leque dos dois lados)
    def wings(d):
        for side in (-1, 1):
            for k in range(5):
                a0 = math.radians(-35 + k * 22)
                ln = 120 - k * 14
                bx_, by_ = cx + side * 48, cy - 30 + k * 16
                tip = (bx_ + side * math.cos(a0) * ln, by_ + math.sin(a0) * ln * 0.7)
                mid = ((bx_ + tip[0]) / 2, (by_ + tip[1]) / 2 - 14)
                d.polygon([P(*p) for p in tube(bez([(bx_, by_), mid, tip], 10), 30, 4)], fill=255)
    wm = mask_draw(wings)
    paint(img, shift(grow(wm, 5), 6, 7), INK)
    paint(img, grow(wm, 5), INK)
    paint(img, wm, WHITE)
    # sombras entre as penas
    paint(img, wm * (1 - shift(wm, 0, -5)) * 0.5, CYAN_D)
    # escudo
    shp = [(-62, -78), (-20, -86), (0, -100), (20, -86), (62, -78), (66, 0), (48, 50), (0, 96), (-48, 50), (-66, 0)]
    sh = mask_draw(lambda d: d.polygon([P(cx + x, cy + y) for x, y in shp], fill=255))
    paint(img, shift(grow(sh, 6), 7, 8), INK)
    paint(img, grow(sh, 6), INK)
    paint(img, sh, LIME)
    inn = shrink(sh, 9)
    paint(img, sh * (1 - inn), LIME_D)
    paint(img, grow(inn, 2.5) * (1 - inn), INK)
    ig = np.clip((Y - (cy - 90)) / 190, 0, 1)[..., None]
    paint(img, inn, C((40, 40, 48)) * (1 - ig) + C((18, 18, 24)) * ig)
    # faixas em V (divisas) no fundo do escudo
    chev = mask_draw(lambda d: [d.line([P(cx - 60, cy + 6 + k * 22), P(cx, cy + 46 + k * 22), P(cx + 60, cy + 6 + k * 22)],
                                       fill=255, width=int(9 * SS)) for k in range(3)])
    paint(img, chev * inn * 0.55, LIME_D)
    paint(img, sh * (1 - shift(sh, 3, 4)) * 0.9, WHITE)
    # T1 em 3D
    t1, _ = word_mask("T1", cx + 2, cy - 6, 92, arc=0, rot_amp=4, end_scale=1.0, spacing=1.12, jitter=[-1 * flip, 1 * flip])
    e1 = np.zeros_like(t1)
    for k in range(1, 11):
        e1 = np.maximum(e1, shift(t1, k * 0.6, k * 0.8))
    e1 = np.clip(e1 - t1, 0, 1)
    paint(img, grow(np.clip(t1 + e1, 0, 1), 5), INK)
    paint(img, e1, ORA)
    paint(img, e1 * (1 - shift(e1, -2, -2)) * 0.5, INK)
    tg = np.clip((Y - (cy - 60)) / 110, 0, 1)[..., None]
    paint(img, t1, C(WHITE) * (1 - tg) + C(YEL) * tg)
    paint(img, shrink(t1, 5) * (1 - shrink(t1, 7)) * 0.7, ORA)
    # coroa pequena e estrelas
    cr = mask_draw(lambda d: crown(d, cx, cy - 122, 34))
    paint(img, grow(cr, 4), INK)
    paint(img, cr, YEL)
    paint(img, cr * (1 - shift(cr, 2, 3)), WHITE)
    stx = mask_draw(lambda d: [star5(d, cx + dx, cy + 122 + abs(dx) * -0.12, 11 if dx else 15) for dx in (-34, 0, 34)])
    paint(img, grow(stx, 3), INK)
    paint(img, stx, YEL)
    sp2 = mask_draw(lambda d: sparkle(d, cx + 54 * flip, cy - 84, 18))
    paint(img, grow(sp2, 2.5), INK)
    paint(img, sp2, WHITE)


emblem(176, 262, 1)
emblem(1872, 262, -1)

# ================= costuras e bordo de ataque =================
seam = np.zeros((H, W), np.float32)
for i in range(1, 24):
    x = int(W * i / 24)
    seam[:, max(0, x - 2):x + 2] = 1
img *= (1 - 0.12 * seam[..., None])
img[: 10 * SS] = C(ORA) * 0.9
img[10 * SS: 13 * SS] = C(INK)

out = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((W0, H0), Image.LANCZOS)
out.save(OUT)
print("ok", OUT, out.size)
