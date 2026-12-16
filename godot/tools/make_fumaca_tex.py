# Texturas da GRANADA DE FUMAÇA (modelo de tools/build_fumaca.gd), feitas em código (numpy): cor, oclusão/aspereza/
# metal (R/G/B) e relevo (mapa de normais), 1024 px, no mesmo mapa de UV do modelo (as constantes de lá):
#   lateral da lata em cima (v 0 a 0,5): u = volta (0 = lado da alavanca), v = altura (0 = topo, 0,5 = fundo);
#   tampa de cima e fundo (círculos), argola/pino/topo da espoleta, alavanca e espoleta em faixas embaixo.
# Desenho próprio: lata de chapa verde-oliva com pintura gasta (lascas nas bordas, riscos, sujeira embaixo), faixa
# clara de fumaça branca (com DEADZONE), letreiro em estêncil "FUMAÇA BRANCA", código e lote, emenda da chapa e frisos; furos de saída
# da fumaça na tampa; espoleta serrilhada, alavanca e argola de aço zincado.
# Letras: Anton e Roboto (assets/fonts, licença OFL/Apache, já no jogo).
#   python3 tools/make_fumaca_tex.py [pasta de saída (padrão assets/items)] [prévia.png]
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

N = 1024
R = 0.034             # raio da lata (m)
H = 0.118             # altura da lata (m)
R_TOP = 0.0318        # raio da tampa de cima e do fundo
BODY_V = 0.5          # a lateral ocupa v de 0 a 0,5
TOP_C, TOP_RUV = (0.25, 0.75), 0.235
BOT_C, BOT_RUV = (0.69, 0.62), 0.095
RING = (0.81, 0.53, 0.99, 0.71)      # argola, pino e topo da espoleta: aço liso
SPOON = (0.52, 0.735, 0.99, 0.805)   # alavanca: u ao longo dela, v na largura
FUZE = (0.52, 0.82, 0.99, 0.99)      # lateral da espoleta: u = volta, v = altura (0,82 = embaixo)
FUZE_H = 0.0262                       # altura da espoleta (m)
KNURL = (0.0215, 0.0245)              # faixa serrilhada da espoleta (altura a partir da tampa)
HOLE_R, HOLE_D = 0.0040, 0.0205       # furos de saída da fumaça: raio e distância do meio

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, '..', 'assets', 'fonts')
rng = np.random.default_rng(1807)


def rgb(r, g, b):
    return np.array([r, g, b], dtype=np.float64) / 255.0


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def vnoise(h, w, gy, gx, wrap=False):
    gx = max(int(gx), 1)
    gy = max(int(gy), 1)
    g = rng.random((gy + 1, gx + (0 if wrap else 1)))
    ys = (np.arange(h) + 0.5) / h * gy
    xs = (np.arange(w) + 0.5) / w * gx
    y0 = np.minimum(np.floor(ys).astype(int), gy - 1)
    x0 = np.minimum(np.floor(xs).astype(int), gx - 1)
    fy = ys - y0
    fx = xs - x0
    x1 = (x0 + 1) % gx if wrap else x0 + 1
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]
    b = g[y0][:, x1]
    c = g[y0 + 1][:, x0]
    d = g[y0 + 1][:, x1]
    top = a + (b - a) * fx[None, :]
    bot = c + (d - c) * fx[None, :]
    return top + (bot - top) * fy[:, None]


def fbm(h, w, gy, gx, octaves=4, wrap=False):
    t = np.zeros((h, w))
    amp, s = 1.0, 0.0
    for o in range(octaves):
        t += amp * vnoise(h, w, gy * 2 ** o, gx * 2 ** o, wrap)
        s += amp
        amp *= 0.5
    t /= s
    # espalha para 0..1 (a soma das oitavas fica perto de 0,5)
    lo, hi = np.percentile(t, 1), np.percentile(t, 99)
    return np.clip((t - lo) / max(hi - lo, 1e-6), 0.0, 1.0)


def blur(a, r):
    im = Image.fromarray(np.clip(a * 255.0, 0, 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r)), dtype=np.float64) / 255.0


def blur_f(a, r):
    """desfoque sem perder precisão (altura): separa em 2 bytes"""
    lo, hi = a.min(), a.max()
    t = (a - lo) / max(hi - lo, 1e-9)
    return blur(t, r) * (hi - lo) + lo


def mix(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 and np.ndim(a) == 3 else t
    return a + (b - a) * t


def text_mask(w, h, items):
    """máscara (h, w) 0..1 com os textos: items = [(texto, fonte, altura das maiúsculas px, x do meio, y do topo)]"""
    S = 3
    im = Image.new('L', (w * S, h * S), 0)
    dr = ImageDraw.Draw(im)
    for txt, font, cap, cx, top in items:
        probe = ImageFont.truetype(font, 100)
        bb = probe.getbbox('H')
        size = int(round(100.0 * cap / (bb[3] - bb[1])))
        f = ImageFont.truetype(font, size * S)
        bb = f.getbbox(txt)
        hb = f.getbbox('H')
        x = cx * S - (bb[2] - bb[0]) / 2 - bb[0]
        y = top * S - hb[1]
        dr.text((x, y), txt, fill=255, font=f)
    im = im.resize((w, h), Image.LANCZOS)
    return np.asarray(im, dtype=np.float64) / 255.0


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'assets', 'items')
    prev = sys.argv[2] if len(sys.argv) > 2 else ''
    col = np.zeros((N, N, 3))
    rough = np.full((N, N), 0.6)
    metal = np.zeros((N, N))
    ao = np.ones((N, N))
    hgt = np.zeros((N, N))
    OLIVA = rgb(64, 70, 47)
    col[:] = OLIVA
    AÇO = rgb(132, 132, 126)
    ZINCO = rgb(178, 177, 168)

    # ------------------------------------------------------------------ lateral da lata
    BH = int(N * BODY_V)
    yy = (np.arange(BH) + 0.5) / BH
    ym = (H - yy * H)[:, None] * np.ones((1, N))          # altura de cada linha (m)
    um = (np.arange(N) + 0.5)[None, :] / N * np.ones((BH, 1))
    m1 = fbm(BH, N, 5, 10, 5, True)
    m2 = fbm(BH, N, 48, 96, 3, True)
    m3 = fbm(BH, N, 3, 7, 3, True)
    streak = fbm(BH, N, 2, 160, 2, True)                    # escorridos verticais da pintura
    c = np.ones((BH, N, 3)) * OLIVA
    c *= (1.0 + 0.13 * (m1 - 0.5))[..., None]
    c *= (1.0 + 0.07 * (m2 - 0.5))[..., None]
    c[..., 0] *= 1.0 + 0.08 * (m3 - 0.5)
    c[..., 2] *= 1.0 - 0.08 * (m3 - 0.5)
    c *= (1.0 + 0.05 * (streak - 0.5))[..., None]
    r_ = 0.80 + 0.08 * (m2 - 0.5) + 0.05 * (m1 - 0.5)
    h_ = np.full((BH, N), 0.30) + 0.03 * (m2 - 0.5)        # chapa = 0; tinta por cima
    mt = np.zeros((BH, N))
    a_ = np.ones((BH, N))

    # faixa clara (fumaça branca), com um filete escuro embaixo
    band = ss(0.0827, 0.0832, ym) * (1.0 - ss(0.0988, 0.0993, ym))
    BAND = rgb(200, 198, 184)
    bandc = BAND * (1.0 + 0.07 * (m2 - 0.5))[..., None] * (1.0 + 0.06 * (m1 - 0.5))[..., None]
    c = mix(c, bandc, band)
    r_ = r_ * (1 - band) + (0.74 + 0.05 * (m2 - 0.5)) * band
    h_ += 0.05 * band
    fil = ss(0.0806, 0.0810, ym) * (1.0 - ss(0.0816, 0.0820, ym))
    c = mix(c, rgb(34, 36, 26), fil * 0.85)

    # letreiro do lado oposto à alavanca (u = 0,5), em estêncil gasto
    anton = os.path.join(FONTS, 'Anton-Regular.ttf')
    roboto = os.path.join(FONTS, 'Roboto.ttf')
    row = lambda y: (H - y) / H * BH
    tm = text_mask(N, BH, [
        ('FUMAÇA', anton, row(0.0655) - row(0.0790), N * 0.5, row(0.0790)),
        ('BRANCA', anton, row(0.0545) - row(0.0628), N * 0.5, row(0.0628)),
        ('DZ-F7  ·  GRANADA DE MÃO', roboto, row(0.0466) - row(0.0500), N * 0.5, row(0.0500)),
        ('LOTE 07-26  ·  QUEIMA 40 s', roboto, row(0.0414) - row(0.0448), N * 0.5, row(0.0448)),
        # marcação pequena dos dois lados
        ('DZ-F7', anton, row(0.0510) - row(0.0560), N * 0.25, row(0.0560)),
        ('DZ-F7', anton, row(0.0510) - row(0.0560), N * 0.75, row(0.0560)),
    ])
    # dentro da faixa, letreiro escuro
    tb = text_mask(N, BH, [
        ('D E A D Z O N E', anton, row(0.0872) - row(0.0951), N * 0.5, row(0.0951)),
    ])
    tw = fbm(BH, N, 30, 60, 4, True)
    worn = 1.0 - 0.8 * ss(0.80, 0.88, tw)
    tm = tm * worn * (0.82 + 0.18 * m2)
    tb = tb * worn * (0.85 + 0.15 * m2)
    TXT = rgb(232, 224, 186)
    c = mix(c, TXT * (1.0 + 0.05 * (m2 - 0.5))[..., None], tm)
    c = mix(c, rgb(40, 43, 30), tb * 0.92)
    r_ = r_ * (1 - tm) + 0.72 * tm
    h_ += 0.10 * tm + 0.06 * tb

    # emenda da chapa (embaixo da alavanca) e frisos perto das bordas
    du = np.minimum(um, 1.0 - um) * 2 * math.pi * R            # distância (m) da emenda, na volta
    seam = 1.0 - ss(0.0004, 0.0011, du)
    h_ += 0.55 * seam
    c *= (1.0 - 0.10 * seam)[..., None]
    for yg in (0.0078, H - 0.0078):
        g = np.exp(-((ym - yg) / 0.0006) ** 2)
        h_ -= 0.65 * g
        a_ *= 1.0 - 0.28 * g
        c *= (1.0 - 0.18 * g)[..., None]

    # lascas da pintura: muitas nas bordas, poucas no meio (batidas)
    edge = np.maximum(1.0 - (H - ym) / 0.009, 1.0 - ym / 0.009).clip(0, 1)
    cn = fbm(BH, N, 24, 48, 5, True)
    thr = 0.935 - 0.40 * edge ** 1.5
    chips = ss(thr, thr + 0.025, cn)
    sc = fbm(BH, N, 60, 120, 3, True)
    chips = np.maximum(chips, ss(0.965, 0.975, sc) * (1.0 - band * 0.5))
    rim = np.maximum(ss(H - 0.0050, H - 0.0030, ym), 1.0 - ss(0.0030, 0.0050, ym))
    chips = np.maximum(chips, rim * ss(0.56, 0.62, cn))       # as bordas dobradas gastam mais
    edgec = np.clip(blur(chips, 1.6) * 1.8 - chips, 0, 1)      # beirada da lasca: tinta mais escura
    c *= (1.0 - 0.22 * edgec)[..., None]
    rn = fbm(BH, N, 40, 80, 3, True)
    steel = AÇO * (1.0 + 0.10 * (m2 - 0.5))[..., None]
    rust = ss(0.62, 0.72, rn) * chips * (0.4 + 0.6 * ss(0.4, 1.0, yy)[:, None])
    steel = mix(steel, rgb(112, 74, 46), rust * 0.85)
    c = mix(c, steel, chips)
    r_ = r_ * (1 - chips) + (0.34 + 0.4 * rust) * chips
    mt = np.maximum(mt, chips * (1.0 - rust) * 0.92)
    h_ = h_ * (1 - chips)                                      # a lasca é mais funda que a tinta

    # riscos de manuseio (mais deitados)
    S = 2
    sim = Image.new('L', (N * S, BH * S), 0)
    dr = ImageDraw.Draw(sim)
    for _ in range(90):
        x = rng.uniform(0, N * S)
        y = rng.uniform(0.08, 0.95) * BH * S
        ang = rng.normal(0, 0.35) + (math.pi if rng.random() < 0.5 else 0)
        ln = rng.uniform(10, 70) * S
        dr.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], fill=int(rng.uniform(90, 230)),
                width=int(rng.choice([1, 1, 2])))
    scr = np.asarray(sim.resize((N, BH), Image.LANCZOS), dtype=np.float64) / 255.0
    scr = np.clip(scr * 1.3, 0, 1) * (1.0 - chips)
    c = mix(c, mix(c * 1.35, steel, 0.5), scr * 0.75)
    r_ = r_ * (1 - scr * 0.5) + 0.38 * scr * 0.5
    mt = np.maximum(mt, scr * 0.45)
    h_ -= 0.18 * scr

    # sujeira: de baixo para cima, no friso e por cima das lascas
    gn = fbm(BH, N, 8, 16, 4, True)
    dirt = ss(0.50, 1.0, yy)[:, None] * (0.45 + 0.55 * gn)
    dirt = np.clip(dirt + 0.25 * (1.0 - ss(0.0025, 0.0060, ym)) * gn, 0, 1)
    c = mix(c, c * rgb(118, 104, 82) * 2.0, dirt * 0.38)
    c *= (1.0 - 0.16 * dirt)[..., None]
    r_ = np.clip(r_ + 0.16 * dirt, 0, 1)
    a_ *= 1.0 - 0.10 * ss(0.85, 1.0, yy)[:, None]
    a_ *= 1.0 - 0.12 * (1.0 - ss(0.0, 0.004, H - ym))

    col[:BH] = c
    rough[:BH] = r_
    metal[:BH] = mt
    ao[:BH] = a_
    hgt[:BH] = h_

    # ------------------------------------------------------------------ tampa de cima e fundo
    Y, X = np.mgrid[0:N, 0:N].astype(np.float64)
    big1 = fbm(N, N, 8, 8, 5)
    big2 = fbm(N, N, 64, 64, 3)
    cnr = fbm(N, N, 40, 40, 5)

    def disco(center, ruv, top):
        cx, cy = center[0] * N, center[1] * N
        rp = ruv * N
        dx = (X + 0.5 - cx) / rp * R_TOP
        dz = (Y + 0.5 - cy) / rp * R_TOP
        rr = np.hypot(dx, dz)
        inside = rr <= R_TOP * 1.06
        cc = OLIVA * (1.0 + 0.12 * (big1 - 0.5))[..., None] * (1.0 + 0.07 * (big2 - 0.5))[..., None]
        if top:
            cc = cc * 1.06
        hh = np.full((N, N), 0.3) + 0.03 * (big2 - 0.5)
        rr_ = 0.80 + 0.08 * (big2 - 0.5)
        mm = np.zeros((N, N))
        aa = np.ones((N, N))
        # friso prensado perto da borda e o fundo da borda (rebaixo)
        bead = np.exp(-((rr - 0.0272) / 0.0007) ** 2)
        hh += 0.55 * bead
        outer = ss(0.0300, 0.0318, rr)
        aa *= 1.0 - 0.35 * outer
        thr = 0.92 - 0.36 * ss(0.0265, 0.0318, rr)
        ch = ss(thr, thr + 0.03, cnr)
        if top:
            # furos de saída da fumaça (entre os lados, longe da alavanca)
            holes = np.zeros((N, N))
            lip = np.zeros((N, N))
            for k in range(4):
                a = math.pi * 0.25 + k * math.pi * 0.5
                d = np.hypot(dx - math.cos(a) * HOLE_D, dz - math.sin(a) * HOLE_D)
                holes = np.maximum(holes, 1.0 - ss(HOLE_R - 0.0003, HOLE_R + 0.0001, d))
                lip = np.maximum(lip, np.exp(-((d - HOLE_R - 0.0004) / 0.00045) ** 2))
                ch = np.maximum(ch, np.exp(-((d - HOLE_R - 0.0006) / 0.0007) ** 2) * ss(0.45, 0.6, cnr))
            # em volta da espoleta: sombra de contato e um rebaixo
            well = np.exp(-((rr - 0.0148) / 0.0010) ** 2)
            hh -= 0.35 * well
            aa *= 1.0 - 0.45 * (1.0 - ss(0.0136, 0.0175, rr))
            cc *= (1.0 - 0.25 * (1.0 - ss(0.0136, 0.0170, rr)))[..., None]
            stl = AÇO * (1.0 + 0.1 * (big2 - 0.5))[..., None]
            cc = mix(cc, stl, ch)
            mm = np.maximum(mm, ch * 0.9)
            rr_ = rr_ * (1 - ch) + 0.35 * ch
            hh = hh * (1 - ch)
            cc = mix(cc, stl * 1.2, lip * 0.6)
            hh += 0.35 * lip
            cc = mix(cc, rgb(16, 16, 14), holes)
            hh = hh * (1 - holes) - 1.2 * holes
            aa *= 1.0 - 0.8 * holes
            rr_ = rr_ * (1 - holes) + 0.9 * holes
            # fuligem fraca da fábrica em volta dos furos
            soot = 0.0
            for k in range(4):
                a = math.pi * 0.25 + k * math.pi * 0.5
                d = np.hypot(dx - math.cos(a) * HOLE_D, dz - math.sin(a) * HOLE_D)
                soot = np.maximum(soot, np.exp(-((d - HOLE_R) / 0.0016) ** 2) * (d > HOLE_R))
            cc *= (1.0 - 0.25 * soot * (0.5 + 0.5 * big2))[..., None]
        else:
            # fundo: carimbo redondo no meio, mais sujo
            stamp = np.exp(-((rr - 0.0100) / 0.0006) ** 2)
            hh += 0.45 * stamp
            cc *= 0.9
            dirt_ = 0.5 + 0.5 * big1
            cc = mix(cc, cc * rgb(120, 104, 80) * 2.0, dirt_ * 0.45)
            rr_ = rr_ + 0.15 * dirt_
            stl = AÇO * (1.0 + 0.1 * (big2 - 0.5))[..., None]
            cc = mix(cc, stl, ch)
            mm = np.maximum(mm, ch * 0.9)
            rr_ = rr_ * (1 - ch) + 0.4 * ch
            hh = hh * (1 - ch)
        sel = inside
        col[sel] = cc[sel]
        rough[sel] = np.clip(rr_[sel], 0, 1)
        metal[sel] = mm[sel]
        ao[sel] = aa[sel]
        hgt[sel] = hh[sel]

    disco(TOP_C, TOP_RUV, True)
    disco(BOT_C, BOT_RUV, False)

    # ------------------------------------------------------------------ aço: argola/pino/topo, alavanca, espoleta
    def faixa(rect):
        u0, v0, u1, v1 = rect
        return int(v0 * N), int(v1 * N) + 1, int(u0 * N), int(u1 * N) + 1

    y0, y1, x0, x1 = faixa(RING)
    hh_, ww_ = y1 - y0, x1 - x0
    n1 = fbm(hh_, ww_, 6, 6, 4)
    n2 = fbm(hh_, ww_, 40, 40, 3)
    col[y0:y1, x0:x1] = ZINCO * (1.0 + 0.10 * (n1 - 0.5))[..., None] * (1.0 + 0.06 * (n2 - 0.5))[..., None]
    rough[y0:y1, x0:x1] = 0.36 + 0.10 * n1
    metal[y0:y1, x0:x1] = 0.95
    hgt[y0:y1, x0:x1] = 0.05 * n2

    # alavanca: chapa de aço mais escura, cantos gastos mais claros, número estampado
    y0, y1, x0, x1 = faixa(SPOON)
    hh_, ww_ = y1 - y0, x1 - x0
    vv = (np.arange(hh_) + 0.5)[:, None] / hh_ * np.ones((1, ww_))
    uu = (np.arange(ww_) + 0.5)[None, :] / ww_ * np.ones((hh_, 1))
    n1 = fbm(hh_, ww_, 4, 24, 4)
    n2 = fbm(hh_, ww_, 30, 160, 3)
    sp = rgb(150, 152, 146) * (1.0 + 0.10 * (n1 - 0.5))[..., None] * (1.0 + 0.05 * (n2 - 0.5))[..., None]
    ed = 1.0 - ss(0.0, 0.12, np.minimum(vv, 1.0 - vv))
    sp = mix(sp, rgb(196, 196, 188), ed * 0.55)
    tl = text_mask(ww_, hh_, [('DZ  F7', anton, hh_ * 0.34, ww_ * 0.80, hh_ * 0.33)])
    sp = mix(sp, sp * 0.62, tl)
    col[y0:y1, x0:x1] = sp
    rough[y0:y1, x0:x1] = 0.40 + 0.10 * n1 - 0.08 * ed
    metal[y0:y1, x0:x1] = 0.95
    hgt[y0:y1, x0:x1] = -0.6 * ed - 0.2 * tl + 0.04 * n2
    ao[y0:y1, x0:x1] = 1.0 - 0.15 * ed

    # espoleta: aço zincado escovado na volta, serrilhado no alto, sombra embaixo
    y0, y1, x0, x1 = faixa(FUZE)
    hh_, ww_ = y1 - y0, x1 - x0
    vv = (np.arange(hh_) + 0.5)[:, None] / hh_ * np.ones((1, ww_))
    yf = (FUZE[1] + vv * (FUZE[3] - FUZE[1]) - FUZE[1]) / (FUZE[3] - FUZE[1]) * FUZE_H
    xs = (np.arange(ww_) + 0.5)[None, :] * np.ones((hh_, 1))
    n1 = fbm(hh_, ww_, 6, 12, 4)
    brush = fbm(hh_, ww_, 120, 3, 2)
    fz = ZINCO * (1.0 + 0.08 * (n1 - 0.5))[..., None] * (1.0 + 0.06 * (brush - 0.5))[..., None]
    fz *= np.array([1.0, 0.985, 0.94])                       # leve tom amarelado do zinco
    kn = ss(KNURL[0] - 0.0002, KNURL[0], yf) * (1.0 - ss(KNURL[1], KNURL[1] + 0.0002, yf))
    ridge = 0.5 + 0.5 * np.cos(xs / ww_ * 2 * math.pi * 96)
    fz *= (1.0 - kn * 0.22 * (1.0 - ridge))[..., None]
    grv = np.exp(-((yf - 0.0045) / 0.0003) ** 2) + np.exp(-((yf - 0.0055) / 0.0003) ** 2)
    fz *= (1.0 - 0.3 * grv)[..., None]
    bot = 1.0 - ss(0.0, 0.004, yf)
    fz *= (1.0 - 0.25 * bot)[..., None]
    col[y0:y1, x0:x1] = fz
    rough[y0:y1, x0:x1] = 0.36 + 0.08 * n1 + 0.06 * kn
    metal[y0:y1, x0:x1] = 0.95
    hgt[y0:y1, x0:x1] = kn * (ridge * 0.5) - 0.4 * grv + 0.03 * brush
    ao[y0:y1, x0:x1] = (1.0 - 0.35 * bot) * (1.0 - 0.25 * grv) * (1.0 - 0.15 * kn * (1.0 - ridge))

    # ------------------------------------------------------------------ mapas finais
    hs = blur_f(hgt, 0.6)
    gx = (np.roll(hs, -1, 1) - np.roll(hs, 1, 1)) * 0.5
    gy = (np.roll(hs, -1, 0) - np.roll(hs, 1, 0)) * 0.5
    k = 2.2
    nx, ny, nz = -gx * k, gy * k, np.ones_like(hs)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5
    # AO das cavidades pelo relevo
    cav = np.clip((blur_f(hgt, 3.0) - hgt) * 0.9, 0, 0.5)
    ao = np.clip(ao * (1.0 - cav), 0, 1)

    os.makedirs(out, exist_ok=True)
    to8 = lambda a: Image.fromarray(np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8))
    to8(col).save(os.path.join(out, 'fumaca_cor.png'), optimize=True)
    to8(np.stack([ao, np.clip(rough, 0, 1), np.clip(metal, 0, 1)], -1)).save(os.path.join(out, 'fumaca_orm.png'),
                                                                               optimize=True)
    to8(nrm).save(os.path.join(out, 'fumaca_normal.png'), optimize=True)
    if prev:
        sheet = Image.new('RGB', (N * 3 // 2, N // 2))
        sheet.paste(to8(col).resize((N // 2, N // 2)), (0, 0))
        sheet.paste(to8(np.stack([ao, rough, metal], -1)).resize((N // 2, N // 2)), (N // 2, 0))
        sheet.paste(to8(nrm).resize((N // 2, N // 2)), (N, 0))
        sheet.save(prev)
    print('texturas da fumaça em', out)


if __name__ == '__main__':
    main()
