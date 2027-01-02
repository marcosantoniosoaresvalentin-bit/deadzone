# Texturas da CAIXA DE SUPRIMENTOS DO AIRDROP (modelo de tools/build_airdrop.gd), feitas em código (numpy): cor,
# oclusão/aspereza/metal (R/G/B) e relevo (mapa de normais), 1024 px, UM atlas para o corpo e a tampa, no mesmo mapa de
# UV do modelo (as constantes R_*/C_*/M_* de lá, em pixels; o modelo deixa 1,5 px de margem em cada retângulo).
# Desenho próprio: painéis em azul-marinho pintado (acetinado) com nervuras e rebites, moldura e cantoneiras em
# amarelo-sinal com a tinta lascada nas quinas (aparece o primer e o aço), zebrado preto e amarelo nos patins, cintas
# laranja, ferragens de aço zincado, forro de espuma escura e maletas de plástico. Estêncil branco SEM PALAVRAS: "DZ"
# grande (a marca do jogo) nas laterais maiores e nas tampas, setas de "este lado para cima", paraquedas, losango de
# atenção e o número de série 07-31; poeira embaixo, escorridos leves e riscos de uso.
# Números: Anton (assets/fonts, licença OFL, já no jogo).
#   python3 tools/make_airdrop_tex.py [pasta de saída (padrão assets/items)] [prévia.png]
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

N = 1024
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, '..', 'assets', 'fonts')
ANTON = os.path.join(FONTS, 'Anton-Regular.ttf')
rng = np.random.default_rng(731)

# atlas (px: x, y, largura, altura) — igual a tools/build_airdrop.gd
R_LONG = (0, 0, 640, 368)        # lateral maior: x -0,60..0,60 (u), y 0,87..0,18 (v)
R_LID = (0, 368, 640, 244)       # tampa: x 0,59..-0,59 (u), z 0,47..0,02 (v)
R_END = (640, 0, 384, 294)       # cabeceira: z 0,45..-0,45 (u), y 0,87..0,18 (v)
M_ZINC = (640, 294, 192, 40)
M_ZINCT = (832, 294, 192, 40)
C_FX = (640, 334, 100, 60)
C_FZ = (640, 394, 100, 46)
C_TOP = (740, 334, 60, 46)
C_GE = (740, 380, 92, 60)
C_GL = (640, 440, 96, 46)
C_CH = (736, 440, 96, 46)
M_DARK = (832, 334, 96, 76)
M_PLATE = (928, 334, 96, 76)
M_BLACK = (832, 410, 96, 76)
M_GRIP = (928, 410, 96, 76)
R_CASE_A = (640, 486, 192, 126)
R_CASE_B = (832, 486, 192, 126)
R_T1 = (0, 612, 1024, 80)
R_T2 = (0, 692, 1024, 56)
R_T3 = (0, 748, 1024, 58)
R_T4 = (0, 806, 1024, 36)
R_T5 = (0, 842, 1024, 12)
R_ZEB = (0, 854, 1024, 48)
R_FOAMW = (0, 902, 256, 122)
R_FOAMF = (256, 902, 256, 122)
R_STRAP = (512, 902, 512, 24)
R_WEB = (512, 926, 512, 14)
R_DIRT = (512, 940, 256, 84)     # fundo de baixo e patins (cinza grafite com poeira)

# por dentro (iguais aos de build_airdrop.gd): fundo falso, topo da espuma das paredes, metade de dentro (x, z) e as
# maletas (x, z do meio da base, meias-medidas x, y, z, giro em y em graus, estampa)
YF = 0.74
YT_ESP = 0.86
XI, ZI = 0.57, 0.45
MALETAS = [(0.0, -0.255, 0.46, 0.0875, 0.145, 0.0, 0), (-0.27, 0.172, 0.205, 0.09, 0.182, 4.0, 1),
           (0.272, 0.165, 0.195, 0.0875, 0.172, -3.0, 0)]
R_LIDB = (768, 940, 256, 84)     # tampa por baixo: x (u), z (v)

COL = np.zeros((N, N, 3))
ROUGH = np.full((N, N), 0.6)
METAL = np.zeros((N, N))
AO = np.ones((N, N))
NRM = np.zeros((N, N, 3))
NRM[..., 2] = 1.0


def rgb(r, g, b):
    return np.array([r, g, b], dtype=np.float64) / 255.0


NAVY = rgb(33, 45, 66)
YEL = rgb(226, 156, 16)
PRIMER = rgb(112, 112, 104)
STEEL = rgb(128, 130, 132)
RUST = rgb(112, 66, 38)
DUST = rgb(146, 128, 100)
WHITE = rgb(228, 228, 220)
BLACK = rgb(28, 28, 27)
ZINC = rgb(156, 160, 160)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def vnoise(h, w, gy, gx):
    gx = max(int(round(gx)), 1)
    gy = max(int(round(gy)), 1)
    g = rng.random((gy + 1, gx + 1))
    ys = (np.arange(h) + 0.5) / h * gy
    xs = (np.arange(w) + 0.5) / w * gx
    y0 = np.minimum(np.floor(ys).astype(int), gy - 1)
    x0 = np.minimum(np.floor(xs).astype(int), gx - 1)
    fy = ys - y0
    fx = xs - x0
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]
    b = g[y0][:, x0 + 1]
    c = g[y0 + 1][:, x0]
    d = g[y0 + 1][:, x0 + 1]
    top = a + (b - a) * fx[None, :]
    bot = c + (d - c) * fx[None, :]
    return top + (bot - top) * fy[:, None]


def fbm(h, w, gy, gx, octaves=4):
    t = np.zeros((h, w))
    amp, s = 1.0, 0.0
    for o in range(octaves):
        t += amp * vnoise(h, w, gy * 2 ** o, gx * 2 ** o)
        s += amp
        amp *= 0.5
    t /= s
    lo, hi = np.percentile(t, 1), np.percentile(t, 99)
    return np.clip((t - lo) / max(hi - lo, 1e-6), 0.0, 1.0)


def blur(a, r):
    return ndimage.gaussian_filter(a, r, mode='nearest')


def mix(a, b, t):
    t = np.asarray(t)
    if t.ndim == 2 and np.ndim(a) == 3:
        t = t[..., None]
    return a + (b - a) * t


class Reg:
    """um retângulo do atlas: mapas locais + px por metro (ppx ao longo de u, ppy ao longo de v)"""

    def __init__(self, rect, ppx=600.0, ppy=None):
        self.x, self.y, self.w, self.h = rect
        self.ppx = ppx
        self.ppy = ppx if ppy is None else ppy
        self.col = np.zeros((self.h, self.w, 3))
        self.rough = np.full((self.h, self.w), 0.6)
        self.metal = np.zeros((self.h, self.w))
        self.ao = np.ones((self.h, self.w))
        self.hgt = np.zeros((self.h, self.w))
        self.X, self.Y = np.meshgrid(np.arange(self.w) + 0.5, np.arange(self.h) + 0.5)
        self.s = np.clip((self.X - 1.5) / (self.w - 3.0), 0, 1)     # 0..1 como o modelo (sem a margem)
        self.t = np.clip((self.Y - 1.5) / (self.h - 3.0), 0, 1)

    def noise(self, scale_m, octaves=4, sy=None):
        """ruído com manchas de ~scale_m metros (sy: outra escala na vertical, para escorridos)"""
        gx = self.w / (self.ppx * scale_m)
        gy = self.h / (self.ppy * (scale_m if sy is None else sy))
        return fbm(self.h, self.w, max(gy, 1.0), max(gx, 1.0), octaves)

    def commit(self, k=2.0):
        sl = (slice(self.y, self.y + self.h), slice(self.x, self.x + self.w))
        COL[sl] = np.clip(self.col, 0, 1)
        ROUGH[sl] = np.clip(self.rough, 0.04, 1)
        METAL[sl] = np.clip(self.metal, 0, 1)
        hs = blur(self.hgt, 0.6)
        gy, gx = np.gradient(hs)
        nx, ny, nz = -gx * k, gy * k, np.ones_like(hs)
        ln = np.sqrt(nx * nx + ny * ny + nz * nz)
        NRM[sl] = np.stack([nx / ln, ny / ln, nz / ln], -1)
        cav = np.clip((blur(self.hgt, 2.5) - self.hgt) * 0.8, 0, 0.45)
        AO[sl] = np.clip(self.ao * (1.0 - cav), 0, 1)


class Mask:
    """desenho (PIL, 4x) em coordenadas do objeto: to_px(h, v) -> (px, py) no retângulo"""

    def __init__(self, r, to_px, S=4):
        self.r = r
        self.S = S
        self.to_px = to_px
        self.im = Image.new('L', (r.w * S, r.h * S), 0)
        self.dr = ImageDraw.Draw(self.im)

    def P(self, h, v):
        px, py = self.to_px(h, v)
        return (px * self.S, py * self.S)

    def poly(self, pts, fill=255):
        self.dr.polygon([self.P(h, v) for h, v in pts], fill=fill)

    def rect(self, h0, v0, h1, v1, fill=255):
        self.poly([(h0, v0), (h1, v0), (h1, v1), (h0, v1)], fill)

    def line(self, pts, width_m, fill=255):
        wpx = max(1, int(round(width_m * self.r.ppx * self.S)))
        self.dr.line([self.P(h, v) for h, v in pts], fill=fill, width=wpx)
        for h, v in pts:
            x, y = self.P(h, v)
            rr = wpx * 0.5
            self.dr.ellipse([x - rr, y - rr, x + rr, y + rr], fill=fill)

    def circle(self, h, v, rad, fill=255):
        x, y = self.P(h, v)
        rx = rad * self.r.ppx * self.S
        ry = rad * self.r.ppy * self.S
        self.dr.ellipse([x - rx, y - ry, x + rx, y + ry], fill=fill)

    def text(self, txt, cap_m, h, v, fill=255):
        """texto com altura das maiúsculas cap_m, centrado em (h, v)"""
        cap_px = cap_m * self.r.ppy * self.S
        probe = ImageFont.truetype(ANTON, 200)
        bb = probe.getbbox('0')
        size = max(4, int(round(200.0 * cap_px / (bb[3] - bb[1]))))
        f = ImageFont.truetype(ANTON, size)
        bb = f.getbbox(txt)
        hb = f.getbbox('0')
        x, y = self.P(h, v)
        self.dr.text((x - (bb[2] - bb[0]) / 2 - bb[0], y - (hb[3] - hb[1]) / 2 - hb[1]), txt, fill=fill, font=f)

    def get(self):
        return np.asarray(self.im.resize((self.r.w, self.r.h), Image.LANCZOS), dtype=np.float64) / 255.0


# ------------------------------------------------------------------ desenhos (estêncil, sem palavras)
# letras "DZ" de desenho próprio (em 0..1, y para baixo), com as pontes de estêncil
D_OUT = [(0, 0.05), (0.05, 0), (0.60, 0), (1, 0.28), (1, 0.72), (0.60, 1), (0.05, 1), (0, 0.95)]
D_IN = [(0.34, 0.25), (0.53, 0.25), (0.71, 0.39), (0.71, 0.61), (0.53, 0.75), (0.34, 0.75)]
D_GAP = [[(0.25, -0.05), (0.34, -0.05), (0.34, 0.25), (0.25, 0.25)], [(0.25, 0.75), (0.34, 0.75), (0.34, 1.05), (0.25, 1.05)]]
Z_OUT = [(0.05, 0), (1, 0), (1, 0.21), (0.40, 0.79), (1, 0.79), (1, 0.95), (0.95, 1), (0, 1), (0, 0.79), (0.60, 0.21),
         (0, 0.21), (0, 0.05)]
Z_GAP = [[(0.50, 0.21), (1.05, 0.21), (1.05, 0.27), (0.50, 0.27)], [(-0.05, 0.73), (0.50, 0.73), (0.50, 0.79), (-0.05, 0.79)]]


def draw_dz(m, ch, cv, H):
    """DZ centrado em (ch, cv), altura H (m)"""
    wd, wz, gap = 0.72 * H, 0.66 * H, 0.16 * H
    x0 = ch - (wd + gap + wz) / 2

    def tr(pts, xa, w):
        return [(xa + u * w, cv + H / 2 - v * H) for u, v in pts]
    m.poly(tr(D_OUT, x0, wd), 255)
    m.poly(tr(D_IN, x0, wd), 0)
    for g in D_GAP:
        m.poly(tr(g, x0, wd), 0)
    xz = x0 + wd + gap
    m.poly(tr(Z_OUT, xz, wz), 255)
    for g in Z_GAP:
        m.poly(tr(g, xz, wz), 0)


def draw_up(m, ch, cv, s):
    """este lado para cima: duas setas sobre uma barra"""
    def T(pts):
        return [(ch + u * s, cv + v * s) for u, v in pts]
    m.poly(T([(-0.45, -0.50), (0.45, -0.50), (0.45, -0.39), (-0.45, -0.39)]))
    for cx in (-0.22, 0.22):
        m.poly(T([(cx - 0.065, -0.30), (cx + 0.065, -0.30), (cx + 0.065, 0.12), (cx - 0.065, 0.12)]))
        m.poly(T([(cx - 0.18, 0.08), (cx + 0.18, 0.08), (cx, 0.50)]))


def draw_chute(m, ch, cv, s):
    """paraquedas: cúpula com a borda em ondas, linhas e a carga"""
    def T(u, v):
        return (ch + u * s, cv + v * s)
    pts = []
    for i in range(25):
        a = math.pi * i / 24.0
        pts.append(T(0.47 * math.cos(a), 0.12 + 0.36 * math.sin(a)))
    # borda de baixo: 4 ondas (de -0,47 a 0,47)
    for k in range(4):
        xa = -0.47 + k * 0.235
        for i in range(1, 9):
            t = i / 8.0
            pts.append(T(xa + 0.235 * t, 0.12 + 0.07 * math.sin(math.pi * t)))
    m.poly(pts)
    m.poly([T(-0.47, 0.12), T(0.47, 0.12), T(0.47, 0.13), T(-0.47, 0.13)], 0)
    for ux in (-0.47, -0.235, 0.0, 0.235, 0.47):
        m.line([T(ux, 0.12), T(0.0, -0.27)], 0.028 * s)
    m.poly([T(-0.13, -0.27), T(0.13, -0.27), T(0.13, -0.50), T(-0.13, -0.50)])


def draw_alvo(m, ch, cv, rad):
    """alvo de zona de lançamento (simétrico a 90 graus): dois anéis, ponto no meio e quatro marcas em cruz"""
    m.circle(ch, cv, rad)
    m.circle(ch, cv, rad * 0.80, 0)
    m.circle(ch, cv, rad * 0.50)
    m.circle(ch, cv, rad * 0.36, 0)
    m.circle(ch, cv, rad * 0.13)
    w = rad * 0.11
    for sg in (-1.0, 1.0):
        m.rect(ch + sg * rad * 0.62, cv - w, ch + sg * rad * 1.30, cv + w)
        m.rect(ch - w, cv + sg * rad * 0.62, ch + w, cv + sg * rad * 1.30)


def draw_losango(m, ch, cv, s):
    """losango vazado com ponto no meio (simétrico a 180 graus)"""
    def T(pts):
        return [(ch + u * s, cv + v * s) for u, v in pts]
    m.poly(T([(0, 0.5), (0.5, 0), (0, -0.5), (-0.5, 0)]))
    m.poly(T([(0, 0.36), (0.36, 0), (0, -0.36), (-0.36, 0)]), 0)
    m.circle(ch, cv, 0.09 * s)


def draw_warn(m, ch, cv, s):
    """losango de atenção (sem texto): contorno grosso e o sinal de exclamação"""
    def T(pts):
        return [(ch + u * s, cv + v * s) for u, v in pts]
    m.poly(T([(0, 0.5), (0.5, 0), (0, -0.5), (-0.5, 0)]))
    m.poly(T([(0, 0.39), (0.39, 0), (0, -0.39), (-0.39, 0)]), 0)
    m.poly(T([(-0.055, 0.25), (0.055, 0.25), (0.032, -0.07), (-0.032, -0.07)]))
    m.circle(ch, cv - 0.19 * s, 0.052 * s)


# ------------------------------------------------------------------ camadas
def paint(r, base, rough, var=0.10, peel=0.02):
    m1 = r.noise(0.30, 5)
    m2 = r.noise(0.035, 3)
    m3 = r.noise(0.8, 3)
    c = base * (1.0 + var * (m1 - 0.5))[..., None] * (1.0 + 0.45 * var * (m2 - 0.5))[..., None]
    c[..., 0] *= 1.0 + 0.05 * (m3 - 0.5)
    c[..., 2] *= 1.0 - 0.05 * (m3 - 0.5)
    r.col = c
    r.rough = rough + 0.06 * (m2 - 0.5) + 0.06 * (m1 - 0.5)
    r.metal = np.zeros_like(r.rough)
    r.hgt = r.hgt + peel * (r.noise(0.006, 2) - 0.5) + 0.25          # tinta = 0,25 acima do aço


def chips(r, edge, amount=0.40, thr0=0.935, scale=0.025, rust=0.35, scuffs=True, seed=None):
    """lascas da pintura (mais nas quinas: edge 0..1): aparece o primer em volta e o aço no meio"""
    cn = r.noise(scale, 5)
    thr = thr0 - amount * np.clip(edge, 0, 1) ** 1.4
    ch = ss(thr, thr + 0.03, cn)
    if scuffs:
        sc = r.noise(scale * 0.35, 3)
        ch = np.maximum(ch, ss(0.975, 0.99, sc) * 0.85)
    ring = np.clip(blur(ch, 1.2) * 2.0 - ch, 0, 1)
    rn = r.noise(scale * 1.6, 3)
    ru = ss(0.60, 0.78, rn) * rust
    stc = STEEL * (1.0 + 0.16 * (r.noise(0.008, 2) - 0.5))[..., None]
    stc = mix(stc, RUST * (0.8 + 0.4 * rn)[..., None], ru)
    r.col = mix(r.col, PRIMER * (0.9 + 0.2 * rn)[..., None], ring * 0.75)
    r.col = mix(r.col, stc, ch)
    r.rough = r.rough * (1 - ch) + (0.30 + 0.45 * ru) * ch
    r.metal = np.maximum(r.metal * (1 - ch), ch * (1.0 - ru) * 0.92)
    r.hgt = r.hgt * (1 - np.maximum(ch, ring * 0.3))
    return ch


def scratches(r, n, len_m=(0.02, 0.12), ang=None, amt=0.7, width=1):
    S = 3
    im = Image.new('L', (r.w * S, r.h * S), 0)
    dr = ImageDraw.Draw(im)
    for _ in range(n):
        x = rng.uniform(0, r.w * S)
        y = rng.uniform(0, r.h * S)
        a = rng.uniform(0, math.pi) if ang is None else rng.normal(ang, 0.35)
        ln = rng.uniform(*len_m) * r.ppx * S
        dr.line([(x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln)], fill=int(rng.uniform(80, 230)),
                width=int(rng.choice([1, 1, width * S // 2 + 1])))
    sc = np.asarray(im.resize((r.w, r.h), Image.LANCZOS), dtype=np.float64) / 255.0
    sc = np.clip(sc * 1.4, 0, 1) * amt
    r.col = mix(r.col, mix(r.col * 1.25, PRIMER, 0.45), sc * 0.8)
    r.rough = r.rough * (1 - sc * 0.4) + 0.4 * sc * 0.4
    r.hgt = r.hgt - 0.12 * sc
    return sc


def dirt(r, amount, color=DUST, k=0.55, rough_up=0.25):
    g = r.noise(0.12, 4)
    d = np.clip(amount * (0.45 + 0.7 * g), 0, 1)
    r.col = mix(r.col, color * (0.85 + 0.3 * g)[..., None], d * k)
    r.rough = np.clip(r.rough + rough_up * d, 0, 1)
    r.metal = r.metal * (1 - 0.7 * d)
    return d


def stencil(r, mask, color=WHITE, wear=0.25):
    """tinta de estêncil: borda levemente borrifada, gasta por ruído"""
    over = np.clip(blur(mask, 0.9) * 1.15, 0, 1)
    sp = r.noise(0.004, 2)
    over = np.maximum(mask, over * ss(0.55, 0.9, sp) * 0.5)
    wn = r.noise(0.02, 4)
    keep = 1.0 - ss(1.0 - wear, 1.08 - wear, wn) * 0.9
    m = np.clip(over * keep, 0, 1) * (0.86 + 0.14 * r.noise(0.05, 3))
    c = color * (1.0 + 0.06 * (r.noise(0.03, 3) - 0.5))[..., None]
    r.col = mix(r.col, c, m)
    r.rough = r.rough * (1 - m) + 0.62 * m
    r.metal = r.metal * (1 - m)
    r.hgt = r.hgt + 0.05 * mask * keep
    return m


def rivets(r, pts_px, rad_px, dome=0.9):
    hh = np.zeros((r.h, r.w))
    rim = np.zeros((r.h, r.w))
    for px, py in pts_px:
        d = np.hypot(r.X - px, r.Y - py)
        hh = np.maximum(hh, np.sqrt(np.clip(1.0 - (d / rad_px) ** 2, 0, 1)))
        rim = np.maximum(rim, np.exp(-((d - rad_px * 1.05) / (rad_px * 0.35)) ** 2))
    r.hgt = r.hgt + dome * hh
    r.ao = r.ao * (1.0 - 0.35 * rim)
    r.col = r.col * (1.0 - 0.18 * rim)[..., None] * (1.0 + 0.10 * hh)[..., None]
    return hh


def bake(r, occl, k=0.55):
    """sombra de canto (AO) que também escurece a cor (aparece no sol)"""
    occl = np.clip(occl, 0, 1)
    r.ao = r.ao * (1.0 - occl)
    r.col = r.col * (1.0 - k * occl)[..., None]


def gauss_line(x, c, w):
    return np.exp(-((x - c) / w) ** 2)


# ------------------------------------------------------------------ painéis azuis
def panel(r, hmin, hmax, ymin, ymax, rib_axis_len):
    """base comum dos painéis (lateral maior e cabeceira): r.H (m, da esquerda para a direita), r.V (altura, m)"""
    paint(r, NAVY, 0.62, var=0.12)
    H, V = r.H, r.V
    # escorridos leves (claros de poeira e calcário) que descem da travessa de cima e das nervuras
    st_n = r.noise(0.012, 3, sy=0.5)
    src = ss(0.0, 0.25, (0.855 - V)) * (1.0 - ss(0.25, 0.60, 0.855 - V))
    for yc in (0.27, 0.775):
        src = np.maximum(src, ss(0.0, 0.03, yc - 0.025 - V) * (1.0 - ss(0.03, 0.22, yc - 0.025 - V)))
    streak = ss(0.62, 0.95, st_n) * src
    r.col = mix(r.col, r.col * 1.25 + DUST * 0.08, streak * 0.45)
    r.rough = r.rough + 0.10 * streak
    # nervuras estampadas: AO no pé, desgaste e poeira em cima
    rib = np.zeros_like(V)
    for yc in (0.27, 0.775):
        rib = np.maximum(rib, 1.0 - ss(0.0135, 0.0145, np.abs(V - yc)))
        bake(r, 0.45 * gauss_line(np.abs(V - yc), 0.025, 0.004), 0.5)
        crest = gauss_line(np.abs(V - yc), 0.014, 0.003)
        r.hgt = r.hgt + 0.0 * crest
    # cantos do rebaixo (moldura 2,3 cm mais alta): sombra
    dx = np.minimum(H - hmin, hmax - H)
    dy = np.minimum(V - ymin, ymax - V)
    dmin = np.clip(np.minimum(dx, dy), 0, 1)
    bake(r, 0.55 * np.exp(-dmin / 0.012), 0.55)
    # lascas: nas quinas das nervuras, perto da moldura e batidas soltas
    edge = np.exp(-dmin / 0.012) * 0.75
    for yc in (0.27, 0.775):
        edge = np.maximum(edge, gauss_line(np.abs(V - yc), 0.014, 0.0035) * 0.8)
    edge = np.maximum(edge, ss(0.30, 0.19, V) * 0.55)
    chips(r, edge, amount=0.30, thr0=0.99, scale=0.03, rust=0.4, scuffs=False)
    scratches(r, int(r.w * r.h / 5000), (0.02, 0.10), ang=0.15, amt=0.35)
    # rebites em volta (2,2 cm da moldura, a cada 8 cm)
    pts = []
    xs = np.arange(hmin + 0.03, hmax - 0.029, 0.08)
    for yy in (ymin + 0.022, ymax - 0.022):
        for xx in xs:
            pts.append((xx, yy))
    for xx in (hmin + 0.022, hmax - 0.022):
        for yy in np.arange(ymin + 0.07, ymax - 0.069, 0.08):
            pts.append((xx, yy))
    r.rivet_pts = pts
    return rib


def to_px_fn(r, h0, h1, v0, v1):
    """(h, v) físicos -> px do retângulo (h0 em s = 0, h1 em s = 1; v0 em t = 0, v1 em t = 1)"""
    def f(h, v):
        return (1.5 + (h - h0) / (h1 - h0) * (r.w - 3.0), 1.5 + (v - v0) / (v1 - v0) * (r.h - 3.0))
    return f


def long_panel():
    r = Reg(R_LONG, 640 / 1.2, 368 / 0.69)
    r.H = -0.60 + r.s * 1.20
    r.V = 0.87 - r.t * 0.69
    panel(r, -0.59, 0.59, 0.19, 0.855, 1.18)
    H, V = r.H, r.V
    tp = to_px_fn(r, -0.60, 0.60, 0.87, 0.18)
    # sombra das cintas (passam 1,3 cm acima do painel) e da catraca
    for xc in (-0.44, 0.44):
        bake(r, 0.22 * np.exp(-((np.abs(H - xc) - 0.022) / 0.012) ** 2) + 0.18 * (1.0 - ss(0.02, 0.03, np.abs(H - xc))), 0.35)
        bk = (1.0 - ss(0.03, 0.042, np.abs(H - xc))) * ss(0.345, 0.36, V) * (1.0 - ss(0.475, 0.49, V))
        bake(r, 0.35 * blur(bk, 2.0), 0.4)
    # estêncil
    m = Mask(r, tp)
    draw_dz(m, 0.0, 0.5225, 0.30)
    draw_up(m, -0.33, 0.675, 0.085)
    draw_chute(m, 0.33, 0.675, 0.09)
    m.text('07-31', 0.030, 0.33, 0.335)
    stencil(r, m.get(), wear=0.13)
    rivets(r, [tp(h, v) for h, v in r.rivet_pts], 3.0)
    # poeira de baixo para cima e em cima das nervuras
    dust_amt = ss(0.42, 0.19, V) * 0.85 + 0.25 * gauss_line(V, 0.79, 0.006) + 0.25 * gauss_line(V, 0.285, 0.006)
    dirt(r, dust_amt)
    r.commit(2.2)


def end_panel():
    r = Reg(R_END, 384 / 0.90, 294 / 0.69)
    r.H = -0.45 + r.s * 0.90
    r.V = 0.87 - r.t * 0.69
    panel(r, -0.44, 0.44, 0.19, 0.855, 0.88)
    H, V = r.H, r.V
    tp = to_px_fn(r, -0.45, 0.45, 0.87, 0.18)
    # suportes e alça: sombra no painel
    for zc in (-0.15, 0.15):
        sup = (1.0 - ss(0.022, 0.03, np.abs(H - zc))) * ss(0.605, 0.612, V) * (1.0 - ss(0.668, 0.675, V))
        bake(r, 0.5 * blur(sup, 2.5), 0.5)
        leg = (1.0 - ss(0.006, 0.014, np.abs(H - zc))) * ss(0.53, 0.56, V) * (1.0 - ss(0.61, 0.62, V))
        bake(r, 0.35 * blur(leg, 1.5), 0.4)
    grip = (1.0 - ss(0.09, 0.105, np.abs(H))) * gauss_line(V, 0.522, 0.014)
    bake(r, 0.4 * grip, 0.4)
    bar = (1.0 - ss(0.12, 0.15, np.abs(H))) * gauss_line(V, 0.523, 0.008)
    bake(r, 0.25 * bar, 0.3)
    m = Mask(r, tp)
    draw_up(m, -0.31, 0.645, 0.13)
    draw_warn(m, -0.31, 0.405, 0.14)
    draw_chute(m, 0.31, 0.645, 0.14)
    m.text('07-31', 0.036, 0.31, 0.405)
    draw_dz(m, 0.0, 0.40, 0.11)
    stencil(r, m.get(), wear=0.13)
    rivets(r, [tp(h, v) for h, v in r.rivet_pts], 2.6)
    dust_amt = ss(0.42, 0.19, V) * 0.85 + 0.25 * gauss_line(V, 0.79, 0.006) + 0.25 * gauss_line(V, 0.285, 0.006)
    dirt(r, dust_amt)
    r.commit(2.2)


# ------------------------------------------------------------------ tampa (por cima)
def lid():
    r = Reg(R_LID, 640 / 1.18, 244 / 0.45)
    X = 0.59 - r.s * 1.18          # x local da tampa
    Z = 0.47 - r.t * 0.45          # z local (0,47 = borda livre, no meio da caixa)
    Hh = -X                        # horizontal de quem olha (da esquerda para a direita)
    paint(r, YEL, 0.55, var=0.10)
    field = (np.abs(X) < 0.5375) & (Z > 0.0775) & (Z < 0.4125)
    fld = blur(field.astype(np.float64), 0.6)
    navy = NAVY * (1.0 + 0.12 * (r.noise(0.3, 5) - 0.5))[..., None] * (1.0 + 0.05 * (r.noise(0.035, 3) - 0.5))[..., None]
    r.col = mix(r.col, navy, fld)
    r.rough = r.rough * (1 - fld) + (0.62 + 0.05 * (r.noise(0.05, 3) - 0.5)) * fld
    # faixa zebrada na borda livre (onde as duas tampas se encontram)
    hz = (Z > 0.4175)
    # a outra tampa é esta mesma girada 180 graus: a fase vira -fase. Com listras pares (cosseno) as diagonais das
    # duas tampas continuam certinhas através da emenda
    fase = (Hh + (0.47 - Z)) / 0.06
    blk = ss(-0.12, 0.12, -np.cos(2.0 * math.pi * fase)) * hz
    blk = blur(blk.astype(np.float64), 0.5)
    r.col = mix(r.col, BLACK * (1.0 + 0.1 * (r.noise(0.05, 3) - 0.5))[..., None], blk * 0.95)
    # rebaixo do miolo: sombra no pé da parede
    dfx = 0.535 - np.abs(X)
    dfz = np.minimum(Z - 0.08, 0.41 - Z)
    dfin = np.minimum(dfx, dfz)
    bake(r, 0.35 * np.exp(-np.clip(dfin, 0, 1) / 0.008) * field, 0.4)
    # bordas da chapa (quinas): lascas
    de = np.minimum(np.minimum(0.589 - np.abs(X), Z - 0.02), 0.47 - Z)
    edge = np.exp(-np.clip(de, 0, 1) / 0.012)
    edge = np.maximum(edge, 0.8 * np.exp(-np.abs(dfin) / 0.004))
    chips(r, edge, amount=0.34, thr0=0.99, scale=0.03, rust=0.3, scuffs=False)
    scratches(r, 70, (0.02, 0.14), amt=0.4)
    # estêncil
    tp = to_px_fn(r, -0.59, 0.59, 0.47, 0.02)
    m = Mask(r, tp)
    # a outra tampa é esta girada 180 graus: só desenhos simétricos a 180 graus (sem letras), para nenhum ficar de
    # cabeça para baixo. No meio, o alvo de zona de lançamento; dos lados, losangos com ponto
    draw_alvo(m, 0.0, 0.245, 0.13)
    for hh in (-0.39, 0.39):
        draw_losango(m, hh, 0.245, 0.085)
    stencil(r, m.get(), wear=0.15)
    # dobradiças, fecho e batente: sombra em volta
    occ = np.zeros_like(X)
    for c in (-0.28, 0.28):
        occ = np.maximum(occ, (1.0 - ss(0.05, 0.058, np.abs(X - c))) * (1.0 - ss(0.07, 0.078, Z)))
    occ = np.maximum(occ, (1.0 - ss(0.035, 0.043, np.abs(X - 0.30))) * ss(0.41, 0.418, Z))
    occ = np.maximum(occ, (1.0 - ss(0.030, 0.038, np.abs(X + 0.30))) * ss(0.433, 0.441, Z))
    bake(r, 0.45 * np.clip(blur(occ, 2.0) * 1.3 - occ * 0.3, 0, 1), 0.45)
    # parafusos nas pontas da chapa (rebites nos cantos da borda)
    pts = []
    for xx in (-0.565, 0.565):
        for zz in (0.045, 0.245, 0.445):
            pts.append(tp(-xx, zz))
    for xx in (-0.45, -0.15, 0.15, 0.45):
        pts.append(tp(-xx, 0.045))
    rivets(r, pts, 3.0)
    # poeira assentada (é a face de cima) mais nos cantos do rebaixo
    dirt(r, 0.18 + 0.35 * np.exp(-np.clip(dfin, 0, 1) / 0.02) * field + 0.2 * edge, k=0.45)
    r.commit(2.2)


# ------------------------------------------------------------------ perfis amarelos e cantoneiras
def trim(rect, dirt_bottom=0.0, wear=1.0, ppm=640.0, vinco=True):
    r = Reg(rect, ppm, ppm)
    paint(r, YEL, 0.55, var=0.11)
    t = r.t
    if vinco:
        wv = 1.2 / r.h            # ~1,2 px
        for tc in (0.2, 0.8):
            g = gauss_line(t, tc, wv * 1.6)
            r.hgt = r.hgt - 0.9 * g + 0.35 * gauss_line(t, tc + (wv * 2.2 if tc < 0.5 else -wv * 2.2), wv * 1.4)
            bake(r, 0.28 * g, 0.3)
    edge = np.maximum(1.0 - t / 0.16, 1.0 - (1.0 - t) / 0.16).clip(0, 1)
    chips(r, edge * wear, amount=0.36, thr0=0.99, scale=0.03, rust=0.4, scuffs=False)
    scratches(r, int(r.w * r.h / 3000), (0.02, 0.09), ang=0.0, amt=0.4)
    bake(r, 0.18 * np.maximum(ss(0.12, 0.0, t), ss(0.88, 1.0, t)), 0.25)
    st_n = r.noise(0.01, 3, sy=0.4)
    r.col = mix(r.col, r.col * 0.82, ss(0.7, 0.95, st_n) * 0.4)
    dirt(r, 0.20 + dirt_bottom * ss(0.3, 1.0, t), k=0.5)
    r.commit(1.8)


def chamfer_trim(rect, ppm=640.0):
    r = Reg(rect, ppm, ppm)
    paint(r, YEL, 0.45, var=0.12)
    chips(r, np.full((r.h, r.w), 0.85), amount=0.42, thr0=0.97, scale=0.02, rust=0.25, scuffs=False)
    r.col = mix(r.col, r.col * 1.15, 0.2)
    dirt(r, 0.2, k=0.4)
    r.commit(1.0)


def cap_part(rect, ppm, heavy=False):
    r = Reg(rect, ppm, ppm)
    paint(r, YEL * 0.98, 0.52, var=0.12)
    dmin = np.minimum(np.minimum(r.s, 1 - r.s), np.minimum(r.t, 1 - r.t))
    edge = np.exp(-dmin / 0.10)
    if heavy:
        edge = np.full_like(edge, 0.9)
    chips(r, edge, amount=0.45 if heavy else 0.36, thr0=0.985, scale=0.02, rust=0.45, scuffs=False)
    scratches(r, 10, (0.01, 0.05), amt=0.45)
    bake(r, 0.12 * np.exp(-dmin / 0.06), 0.2)
    dirt(r, 0.28, k=0.5)
    r.commit(1.6)


def zebra():
    r = Reg(R_ZEB, 480.0, 480.0)
    S = r.X / 480.0
    T = r.Y / 480.0
    stripe = ((S + T) / 0.10) % 1.0
    blk = ss(0.48, 0.52, stripe) * (1.0 - ss(0.97, 1.0, stripe)) + (1.0 - ss(0.0, 0.03, stripe)) * 0.0
    paint(r, YEL, 0.56, var=0.12)
    blk_c = BLACK * (1.0 + 0.12 * (r.noise(0.05, 3) - 0.5))[..., None]
    r.col = mix(r.col, blk_c, blk)
    t = r.t
    edge = np.maximum(1.0 - t / 0.25, 1.0 - (1.0 - t) / 0.25).clip(0, 1)
    chips(r, edge, amount=0.4, thr0=0.98, scale=0.03, rust=0.5, scuffs=False)
    scratches(r, 120, (0.02, 0.10), amt=0.45)
    dirt(r, 0.35 + 0.55 * ss(0.2, 1.0, t), k=0.6)
    r.commit(1.8)


# ------------------------------------------------------------------ aço, plásticos, espuma, cintas, maletas
def metal_part(rect, base, rough, metal, var=0.10, spangle=0.0, grime=0.2, edge_light=0.0):
    r = Reg(rect, 1500.0)
    n1 = r.noise(0.02, 4)
    n2 = r.noise(0.004, 3)
    c = base * (1.0 + var * (n1 - 0.5))[..., None] * (1.0 + 0.5 * var * (n2 - 0.5))[..., None]
    if spangle > 0:
        sp = r.noise(0.006, 2)
        c *= (1.0 + spangle * (np.round(sp * 4) / 4 - 0.5))[..., None]
    r.col = c
    r.rough = rough + 0.08 * (n1 - 0.5) + 0.05 * (n2 - 0.5)
    r.metal = np.full((r.h, r.w), metal)
    r.hgt = 0.03 * (n2 - 0.5)
    g = r.noise(0.03, 3)
    gm = ss(0.55, 0.9, g) * grime
    r.col = mix(r.col, r.col * 0.55, gm)
    r.rough = r.rough + 0.2 * gm
    if edge_light > 0:
        dmin = np.minimum(np.minimum(r.s, 1 - r.s), np.minimum(r.t, 1 - r.t))
        e = np.exp(-dmin / 0.06) * edge_light
        r.col = mix(r.col, STEEL * 1.1, e)
        r.metal = np.maximum(r.metal, e)
    r.commit(1.0)


def grip():
    r = Reg(M_GRIP, 1500.0)
    n1 = r.noise(0.02, 3)
    rib = 0.5 + 0.5 * np.cos(r.X / 3.0 * 2 * math.pi)
    r.col = rgb(30, 30, 30) * (1.0 + 0.1 * (n1 - 0.5))[..., None] * (1.0 - 0.15 * rib)[..., None]
    r.rough = 0.82 + 0.06 * rib
    r.metal = np.zeros((r.h, r.w))
    r.hgt = 0.5 * rib
    r.commit(1.2)


def foam(rect, wall):
    """espuma de células fechadas, cinza médio: calombos largos e macios sem grade regular (uma grade fina vira
    hachura/moiré de 2-3 m) e um granulado fraco; sombra de canto leve (o interior é visto quase sempre na sombra)"""
    alt = YT_ESP - YF
    r = Reg(rect, rect[2] / (2 * XI), rect[3] / (alt if wall else 2 * ZI))
    n_big = r.noise(0.16, 3)
    n_mid = r.noise(0.05, 3)
    n_fin = r.noise(0.012, 2)
    r.col = rgb(102, 104, 106) * (1.0 + 0.10 * (n_big - 0.5))[..., None] * (1.0 + 0.06 * (n_mid - 0.5))[..., None] \
        * (1.0 + 0.03 * (n_fin - 0.5))[..., None]
    r.rough = np.full((r.h, r.w), 0.93)
    r.metal = np.zeros((r.h, r.w))
    r.hgt = 0.5 * (n_mid - 0.5) + 0.12 * (n_fin - 0.5)
    if wall:
        dfun = (1.0 - r.t) * alt                  # metros até o fundo falso
        dtop = r.t * alt                          # metros até a aba de cima
        dcan = np.minimum(r.s, 1 - r.s) * 2 * XI  # até o canto
        bake(r, 0.22 * np.exp(-dfun / 0.03) + 0.15 * np.exp(-dtop / 0.02) + 0.12 * np.exp(-dcan / 0.04), 0.3)
    else:
        X = -XI + r.s * 2 * XI
        Z = -ZI + r.t * 2 * ZI
        dmin = np.minimum(XI - np.abs(X), ZI - np.abs(Z))
        occ = 0.20 * np.exp(-dmin / 0.05) + 0.04
        for (mx, mz, hx, hy, hz, rot, _e) in MALETAS:
            a = math.radians(rot)
            dx, dz = X - mx, Z - mz
            lx = dx * math.cos(a) - dz * math.sin(a)       # inverso do giro de Godot em y
            lz = dx * math.sin(a) + dz * math.cos(a)
            ox = np.abs(lx) - hx
            oz = np.abs(lz) - hz
            d = np.sqrt(np.maximum(ox, 0) ** 2 + np.maximum(oz, 0) ** 2) + np.minimum(np.maximum(ox, oz), 0)
            occ = np.maximum(occ, 0.6 * np.exp(-np.maximum(d, 0) / 0.03) * (1.0 - 0.15 * ss(-0.02, 0.0, d)))
        bake(r, occ, 0.35)
    dirt(r, 0.08, k=0.25, rough_up=0.0)
    r.commit(0.6)


def fundo():
    """fundo de baixo e patins: chapa pintada de cinza grafite médio (fosca, sem metal), poeira clara do chão,
    algumas manchas de graxa e riscos com o aço aparecendo. É o que mais se vê com a caixa descendo de paraquedas."""
    r = Reg(R_DIRT, 256 / 1.14, 84 / 0.88)
    n1 = r.noise(0.30, 4)
    n2 = r.noise(0.05, 3)
    r.col = rgb(104, 106, 108) * (1.0 + 0.12 * (n1 - 0.5))[..., None] * (1.0 + 0.08 * (n2 - 0.5))[..., None]
    r.rough = 0.78 + 0.08 * (n2 - 0.5)
    r.metal = np.full((r.h, r.w), 0.04)
    r.hgt = 0.15 * (n2 - 0.5)
    chips(r, np.full((r.h, r.w), 0.6), amount=0.30, thr0=0.985, scale=0.04, rust=0.35, scuffs=False)
    scratches(r, 26, (0.04, 0.18), amt=0.4)
    g = r.noise(0.12, 3)
    graxa = ss(0.72, 0.9, g) * 0.35
    r.col = mix(r.col, r.col * 0.72, graxa)
    dirt(r, 0.55, k=0.42, rough_up=0.1)
    dmin = np.minimum(np.minimum(r.s, 1 - r.s), np.minimum(r.t, 1 - r.t))
    bake(r, 0.25 * np.exp(-dmin / 0.05), 0.3)
    r.commit(1.0)


def lid_under():
    """tampa por baixo: chapa pintada de grafite com borda dobrada, dois reforços estampados e rebites"""
    r = Reg(R_LIDB, 256 / 1.18, 84 / 0.45)
    X = -0.59 + r.s * 1.18
    Z = 0.02 + r.t * 0.45
    paint(r, rgb(40, 46, 56), 0.64, var=0.10)
    de = np.minimum(np.minimum(0.589 - np.abs(X), Z - 0.02), 0.47 - Z)
    border = 1.0 - ss(0.028, 0.034, de)
    r.hgt = r.hgt + 0.5 * border
    bake(r, 0.35 * gauss_line(de, 0.036, 0.006), 0.35)
    ribs = np.zeros_like(X)
    for xc in (-0.20, 0.20):
        ribs = np.maximum(ribs, 1.0 - ss(0.015, 0.025, np.abs(X - xc)))
    ribs = ribs * (1.0 - border)
    r.hgt = r.hgt + 0.6 * blur(ribs, 0.8)
    pts = []
    for xx in np.arange(-0.54, 0.541, 0.12):
        for zz in (0.045, 0.445):
            pts.append((1.5 + (xx + 0.59) / 1.18 * (r.w - 3), 1.5 + (zz - 0.02) / 0.45 * (r.h - 3)))
    rivets(r, pts, 1.6)
    chips(r, np.exp(-np.clip(de, 0, 1) / 0.01), amount=0.3, thr0=0.99, scale=0.03, rust=0.3, scuffs=False)
    dirt(r, 0.12, k=0.3)
    r.commit(1.4)


def webbing(rect, base, along_m):
    r = Reg(rect, rect[2] / along_m, rect[3] / 0.05)
    n1 = r.noise(0.06, 4)
    n2 = r.noise(0.005, 2)
    lines = 0.5 + 0.5 * np.cos(r.Y * 2.2 * math.pi / 1.0)
    twill = 0.5 + 0.5 * np.cos((r.X * 0.9 + r.Y * 1.6) * 2 * math.pi / 3.0)
    c = base * (1.0 + 0.10 * (n1 - 0.5))[..., None] * (1.0 + 0.08 * (n2 - 0.5))[..., None]
    c = c * (1.0 - 0.10 * lines * twill)[..., None]
    edge = np.maximum(ss(0.18, 0.0, r.t), ss(0.82, 1.0, r.t))
    c = c * (1.0 - 0.25 * edge)[..., None]
    r.col = c
    r.rough = 0.82 + 0.06 * (n1 - 0.5)
    r.metal = np.zeros((r.h, r.w))
    r.hgt = 0.25 * lines * twill - 0.3 * edge
    r.ao = 1.0 - 0.2 * edge
    dirt(r, 0.15 + 0.6 * ss(0.35, 0.0, r.s), k=0.45, rough_up=0.05)
    r.commit(1.2)


def case(rect, base, rough):
    r = Reg(rect, 210.0, 210.0)
    n1 = r.noise(0.08, 4)
    peb = r.noise(0.004, 2)
    r.col = base * (1.0 + 0.08 * (n1 - 0.5))[..., None] * (1.0 + 0.06 * (peb - 0.5))[..., None]
    r.rough = rough + 0.06 * (peb - 0.5)
    r.metal = np.zeros((r.h, r.w))
    r.hgt = 0.15 * peb
    top_h = int(round(rect[3] * 0.55))
    # tampo: borda moldada e um rebaixo no meio
    tt = np.clip((r.Y - 1.5) / (top_h - 3.0), 0, 1)
    ttop = r.Y < top_h
    dmin = np.minimum(np.minimum(r.s, 1 - r.s), np.minimum(tt, 1 - tt))
    rim = gauss_line(dmin, 0.08, 0.012) * ttop
    inner = (dmin > 0.16) * ttop
    r.hgt = r.hgt + 0.6 * rim - 0.25 * blur(inner.astype(np.float64), 1.0)
    bake(r, 0.25 * gauss_line(dmin, 0.16, 0.01) * ttop, 0.3)
    # lados: a emenda da tampa da maleta e frisos
    sv = np.clip((r.Y - top_h - 1.5) / (rect[3] - top_h - 3.0), 0, 1)
    side = ~ttop
    seam = gauss_line(sv, 0.28, 0.025) * side
    r.hgt = r.hgt - 0.8 * seam + 0.3 * (gauss_line(sv, 0.62, 0.02) + gauss_line(sv, 0.80, 0.02)) * side
    bake(r, 0.4 * seam + 0.3 * ss(0.75, 1.0, sv) * side, 0.35)
    sc = scratches(r, 40, (0.02, 0.10), amt=0.5)
    r.col = mix(r.col, r.col * 1.3, sc * 0.3)
    dirt(r, 0.12, k=0.35)
    r.commit(1.6)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'assets', 'items')
    prev = sys.argv[2] if len(sys.argv) > 2 else ''
    long_panel()
    end_panel()
    lid()
    trim(R_T1, 0.25)
    trim(R_T2, 0.15)
    trim(R_T3, 0.70)
    trim(R_T4, 0.25, vinco=False)
    chamfer_trim(R_T5)
    zebra()
    cap_part(C_FX, 960.0)
    cap_part(C_FZ, 960.0)
    cap_part(C_TOP, 960.0)
    cap_part(C_GE, 740.0)
    cap_part(C_GL, 760.0)
    cap_part(C_CH, 900.0, heavy=True)
    metal_part(M_ZINC, ZINC, 0.40, 0.9, spangle=0.06, grime=0.35)
    metal_part(M_ZINCT, ZINC, 0.38, 0.9, spangle=0.05, grime=0.3)
    metal_part(M_PLATE, ZINC * 0.92, 0.42, 0.88, spangle=0.08, grime=0.4)
    metal_part(M_DARK, rgb(50, 52, 54), 0.45, 0.75, grime=0.2, edge_light=0.35)
    metal_part(M_BLACK, rgb(30, 30, 32), 0.55, 0.0, var=0.06, grime=0.15)
    grip()
    foam(R_FOAMW, True)
    foam(R_FOAMF, False)
    webbing(R_STRAP, rgb(210, 76, 30), 0.665)
    webbing(R_WEB, rgb(150, 152, 148), 0.9)
    fundo()
    lid_under()
    case(R_CASE_A, rgb(212, 116, 34), 0.55)
    case(R_CASE_B, rgb(190, 160, 108), 0.6)

    os.makedirs(out, exist_ok=True)
    to8 = lambda a: Image.fromarray(np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8))
    to8(COL).save(os.path.join(out, 'airdrop_cor.png'), optimize=True)
    to8(np.stack([AO, ROUGH, METAL], -1)).save(os.path.join(out, 'airdrop_orm.png'), optimize=True)
    to8(NRM * 0.5 + 0.5).save(os.path.join(out, 'airdrop_normal.png'), optimize=True)
    if prev:
        sheet = Image.new('RGB', (N * 2, N * 2))
        sheet.paste(to8(COL), (0, 0))
        sheet.paste(to8(np.stack([AO, ROUGH, METAL], -1)), (N, 0))
        sheet.paste(to8(NRM * 0.5 + 0.5), (0, N))
        sheet.paste(to8(np.stack([AO, AO, AO], -1)), (N, N))
        sheet.save(prev)
    print('texturas do airdrop em', out)


if __name__ == '__main__':
    main()
