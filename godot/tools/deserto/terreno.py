#!/usr/bin/env python3
"""CÂNION RUBRO (mapa do deserto, 2 x 2 km): relevo, solos, estradas, ferrovia e locais.

Roda no computador (não vai para o jogo). Grava em tools/deserto/dados/:
  h.bin        alturas (float32, N x N, linha = z, coluna = x, 4 m entre pontos, de -EXT a +EXT)
  spl.bin      pesos dos solos por ponto (uint8 RGBA: chão seco, areia, rocha, barro rachado)
  ext.bin      dados extras por ponto (uint8 x2: terra batida de estrada/vila, escurecido úmido do oásis)
  layout.json  locais, estradas, ferrovia, pontes, cânion, prédios, objetos e plantas (lido pelo build_deserto.gd)
  relevo.png   mapa de cima para conferir

uso: python3 tools/deserto/terreno.py
"""
import json
import math
import os
import sys

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

AQUI = os.path.dirname(os.path.abspath(__file__))
DADOS = os.path.join(AQUI, 'dados')

S = 4.0                 # m entre pontos da grade
EXT = 1280.0            # a grade vai de -EXT a +EXT (área jogável: até ~1000 m do centro)
N = int(round(2 * EXT / S)) + 1
XS = np.linspace(-EXT, EXT, N)
X, Z = np.meshgrid(XS, XS)          # [j, i]: z = XS[j], x = XS[i]
BORDA = 1000.0                      # parede invisível (superelipse) — além dela só montanha


# ---------------------------------------------------------------- ruído
def fade(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


class Perlin:
    def __init__(self, seed):
        rng = np.random.default_rng(seed)
        p = rng.permutation(256)
        self.p = np.concatenate([p, p])
        ang = rng.random(256) * 2 * np.pi
        self.g = np.stack([np.cos(ang), np.sin(ang)], 1)

    def __call__(self, x, y):
        x = np.asarray(x, dtype=np.float64)
        y = np.asarray(y, dtype=np.float64)
        xi = np.floor(x).astype(np.int64)
        yi = np.floor(y).astype(np.int64)
        xf = x - xi
        yf = y - yi
        xi &= 255
        yi &= 255
        p = self.p
        g = self.g

        def dot(hx, hy, dx, dy):
            h = p[p[hx] + hy]
            return g[h, 0] * dx + g[h, 1] * dy

        n00 = dot(xi, yi, xf, yf)
        n10 = dot(xi + 1, yi, xf - 1, yf)
        n01 = dot(xi, yi + 1, xf, yf - 1)
        n11 = dot(xi + 1, yi + 1, xf - 1, yf - 1)
        u = fade(xf)
        v = fade(yf)
        return (n00 * (1 - u) + n10 * u) * (1 - v) + (n01 * (1 - u) + n11 * u) * v


_P = {}


def perlin(seed):
    if seed not in _P:
        _P[seed] = Perlin(seed)
    return _P[seed]


def fbm(x, y, oct=4, seed=0, lac=2.0, gain=0.5):
    a = 1.0
    f = 1.0
    s = 0.0
    nrm = 0.0
    for o in range(oct):
        s = s + a * perlin(seed * 31 + o)(x * f + o * 17.31, y * f - o * 9.13)
        nrm += a
        a *= gain
        f *= lac
    return s / nrm * 1.45


def ridged(x, y, oct=4, seed=0):
    a = 1.0
    f = 1.0
    s = 0.0
    nrm = 0.0
    for o in range(oct):
        n = 1.0 - np.abs(perlin(seed * 37 + o)(x * f + o * 5.7, y * f + o * 3.3) * 1.5)
        s = s + a * n * n
        nrm += a
        a *= 0.5
        f *= 2.0
    return s / nrm


def sstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def terrace(h, step, k=0.72):
    q = h / step
    f = np.floor(q)
    r = q - f
    return (f + sstep(k, 1.0, r)) * step


# ---------------------------------------------------------------- curvas
def catmull(pts, ds=2.0):
    """pontos de controle -> pontos a cada ~ds m (Catmull-Rom passando pelos pontos)"""
    P = [np.array(p, dtype=np.float64) for p in pts]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        L = np.linalg.norm(p2 - p1)
        n = max(2, int(L / ds))
        for k in range(n):
            t = k / n
            t2 = t * t
            t3 = t2 * t
            q = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
            out.append(q)
    out.append(np.array(pts[-1], dtype=np.float64))
    return np.array(out)


def arclen(c):
    d = np.linalg.norm(np.diff(c, axis=0), axis=1)
    return np.concatenate([[0.0], np.cumsum(d)])


def tangents(c):
    t = np.gradient(c, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-9
    return t


def near_curve(c, maxd):
    """para cada ponto da grade: distância até a curva, índice da amostra mais perto e lado (+1/-1)"""
    tree = cKDTree(c)
    pts = np.stack([X.ravel(), Z.ravel()], 1)
    d, idx = tree.query(pts, distance_upper_bound=maxd)
    ok = np.isfinite(d)
    idx2 = np.where(ok, idx, 0)
    t = tangents(c)
    rel = pts - c[idx2]
    side = np.sign(t[idx2, 0] * rel[:, 1] - t[idx2, 1] * rel[:, 0])
    return d.reshape(X.shape), idx2.reshape(X.shape), side.reshape(X.shape), ok.reshape(X.shape)


def grid_sample(H, x, z):
    """altura interpolada da grade num ponto (bilinear)"""
    fx = (x + EXT) / S
    fz = (z + EXT) / S
    i0 = int(np.clip(math.floor(fx), 0, N - 2))
    j0 = int(np.clip(math.floor(fz), 0, N - 2))
    u = fx - i0
    v = fz - j0
    return float(H[j0, i0] * (1 - u) * (1 - v) + H[j0, i0 + 1] * u * (1 - v) + H[j0 + 1, i0] * (1 - u) * v + H[j0 + 1, i0 + 1] * u * v)


# ---------------------------------------------------------------- desenho do mapa
# +x = leste, +z = sul (no minimapa o norte fica em cima)
# o cânion nasce e morre dentro da bacia (as pontas vão ficando rasas): a serra da borda fica inteira
CANYON = [(-250, -872), (-238, -790), (-196, -700), (-150, -560), (-62, -430), (60, -300), (150, -110), (205, 60),
          (250, 190), (360, 330), (540, 418), (700, 452), (852, 484)]
CANYON_PONTA = 230.0      # metros em que o cânion vai do raso (ponta) até a profundidade cheia
# o jogo trata o que fica abaixo de y = 0 como mar (nadar, som de água, queda na água): o mapa todo sobe 40 m e o
# fundo do cânion fica bem acima de zero
BASE_Y = 40.0
MESAS = [  # centro, raio, altura, nome
    ((-70, -130), 104.0, 36.0, 'mesa_observatorio'),
    ((770, -40), 74.0, 30.0, 'mesa_leste'),
    ((-290, 455), 24.0, 40.0, 'torre_pedra_1'),
    ((300, 820), 27.0, 34.0, 'torre_pedra_2'),
    ((-830, -150), 34.0, 44.0, 'torre_pedra_3'),
    ((90, 300), 18.0, 26.0, 'torre_pedra_4'),
]
DUNAS = ((-220, 840), (330, 190))          # centro, semi-eixos
SAL = ((-560, 640), (225, 170))           # salar do cemitério de aviões
OASIS = (-640, -600)
LAGO = ((-640, -612), (44.0, 28.0))
MINA = (610, -730)

LUGARES = {
    'vila': {'nome': 'Vila Poeira', 'c': (-520, 70), 'r': 230},
    'posto': {'nome': 'Posto Miragem', 'c': (390, -300), 'r': 120},
    'mina': {'nome': 'Mina do Corvo', 'c': (600, -690), 'r': 190},
    'estacao': {'nome': 'Estação Ferroviária', 'c': (440, 150), 'r': 140},
    'base': {'nome': 'Base Escorpião', 'c': (640, 720), 'r': 170},
    'avioes': {'nome': 'Cemitério de Aviões', 'c': (-560, 640), 'r': 200},
    'oasis': {'nome': 'Oásis', 'c': (-640, -610), 'r': 140},
    'fazenda': {'nome': 'Fazenda Seca', 'c': (70, 660), 'r': 140},
    'observatorio': {'nome': 'Observatório', 'c': (-70, -130), 'r': 95},
    # lugares novos nas pontas da rodovia e da ferrovia (as vias acabam neles, antes da serra) e no cruzamento
    'parada': {'nome': 'Parada 47', 'c': (-790, -300), 'r': 85},
    'ferro_velho': {'nome': 'Ferro-Velho', 'c': (815, -248), 'r': 80},
    'patio': {'nome': 'Pátio de Trens', 'c': (-790, 296), 'r': 85},
    'pedreira': {'nome': 'Pedreira', 'c': (815, 104), 'r': 78},
    'encruzilhada': {'nome': 'Encruzilhada', 'c': (-92, 206), 'r': 90},
}

# estradas: tipo, largura, pontos. Nenhuma via sai da bacia: a rodovia vai da Parada 47 (oeste) ao Ferro-Velho (leste)
# e a ferrovia do Pátio de Trens (oeste) à Pedreira (leste), com para-choque no fim da linha
ESTRADAS = [
    ('asfalto', 9.0, [(-846, -300), (-770, -299), (-600, -262), (-380, -292), (-170, -338), (8, -350), (170, -318),
                      (300, -300), (480, -300), (620, -282), (740, -258), (842, -244)]),
    ('asfalto', 9.0, [(-578, -268), (-548, -150), (-522, -60), (-520, -20), (-520, 70)]),            # acesso da vila
    ('terra', 6.5, [(-520, 70), (-520, 200), (-540, 330), (-570, 460), (-560, 545)]),                 # vila -> aviões
    ('terra', 6.0, [(-650, -20), (-390, -20)]),                                                        # ruas da vila
    ('terra', 6.0, [(-665, 60), (-375, 60)]),
    ('terra', 6.0, [(-645, 140), (-400, 140)]),
    ('terra', 6.5, [(-590, -266), (-616, -420), (-640, -530)]),                                        # rodovia -> oásis
    ('terra', 6.0, [(-470, 600), (-330, 610), (-200, 640), (-40, 652), (60, 660), (150, 668), (340, 700), (520, 712)]),  # aviões -> fazenda -> base
    ('terra', 6.5, [(640, 600), (630, 520), (600, 440), (560, 330), (500, 250), (420, 200), (380, 160), (380, 120), (400, -20),
                    (410, -160), (395, -292)]),                                                         # base -> estação -> posto (ponte)
    ('terra', 6.5, [(470, -306), (500, -420), (540, -560), (590, -640)]),                             # posto -> mina
    ('terra', 6.0, [(-375, 60), (-200, 120), (-60, 220), (40, 380), (70, 560), (70, 652)]),           # vila -> fazenda
    ('terra', 6.0, [(-772, -296), (-758, -190), (-772, -40), (-758, 120), (-784, 240), (-790, 290)]),  # Parada 47 -> Pátio de Trens
    ('terra', 6.0, [(458, 226), (540, 192), (660, 178), (760, 160), (812, 130)]),                      # estação -> Pedreira
    ('terra', 5.5, [(-298, -303), (-150, -150)]),                                                      # rodovia -> observatório (rampa)
]
RAMPA = len(ESTRADAS) - 1          # a última sobe a mesa do observatório em linha reta

FERROVIA = [(-872, 300), (-800, 300), (-680, 290), (-560, 262), (-300, 228), (-60, 200), (120, 180), (270, 148), (340, 140),
            (580, 140), (720, 122), (800, 108), (876, 96)]

# trilhas que descem para o fundo do cânion: (posição ao longo do cânion em m, lado, comprimento)
TRILHAS = [(360.0, 1, 90.0), (800.0, -1, 90.0), (1000.0, 1, 90.0), (1330.0, -1, 90.0), (1500.0, 1, 90.0)]

LEITOS = [  # leitos secos de rio (arroios) que descem para o cânion
    [(-470, -520), (-330, -470), (-200, -440), (-90, -428)],
    [(120, 540), (220, 470), (300, 380), (352, 340)],
    [(640, -420), (560, -250), (470, -40), (330, 120), (240, 178)],
]


def gerar():
    rng = np.random.default_rng(7)
    # ---------------- planície ondulada
    H = BASE_Y + 18.0 + 6.0 * fbm(X / 820.0, Z / 820.0, 4, seed=1) + 1.8 * fbm(X / 140.0, Z / 140.0, 3, seed=2)
    H += 0.5 * fbm(X / 35.0, Z / 35.0, 2, seed=3)
    # ---------------- montanhas da borda (degraus de rocha)
    p = 8.0
    sq = (np.abs(X) ** p + np.abs(Z) ** p) ** (1.0 / p)
    ang = np.arctan2(Z, X)
    edge = 975.0 + 42.0 * fbm(np.cos(ang) * 3.0 + 10.0, np.sin(ang) * 3.0 + 10.0, 3, seed=4)
    o = sq - edge
    m = sstep(-35.0, 140.0, o) ** 1.25
    alt = 95.0 + 70.0 * fbm(X / 380.0, Z / 380.0, 4, seed=5) + 40.0 * ridged(X / 260.0, Z / 260.0, 3, seed=6)
    mont = terrace(m * alt, 13.0, 0.7) + m * 4.0 * fbm(X / 60.0, Z / 60.0, 2, seed=7)
    mont = ndimage.gaussian_filter(mont, 0.9, mode='nearest')      # degraus sem dentes de serra na grade de 4 m
    H = H + mont
    # ---------------- mesas (topo plano, paredes de rocha em degraus e rampa de pedras na base)
    for (cx, cz), R, hm, _ in MESAS:
        dx = X - cx
        dz = Z - cz
        d = np.sqrt(dx * dx + dz * dz)
        a = np.arctan2(dz, dx)
        rr = R * (1.0 + 0.16 * fbm(np.cos(a) * 2.2 + cx * 0.01, np.sin(a) * 2.2 + cz * 0.01, 3, seed=8))
        u = d / rr
        top = 1.0 - sstep(0.9, 1.0, u)
        talus = 0.2 * (1.0 - sstep(1.0, 1.42, u))
        f = np.maximum(top, talus * (u >= 0.95))
        add = hm * f
        add = np.where(u < 1.02, terrace(add, hm / 3.0, 0.62), add)
        add += top * 0.8 * fbm(X / 30.0, Z / 30.0, 2, seed=9)
        H = H + add
    mz = np.zeros_like(H)
    for (cx, cz), R, hm, _ in MESAS:
        d = np.sqrt((X - cx) ** 2 + (Z - cz) ** 2)
        mz = np.maximum(mz, 1.0 - sstep(R * 1.25, R * 1.6, d))
    H = H * (1 - mz) + ndimage.gaussian_filter(H, 0.85, mode='nearest') * mz
    # ---------------- dunas
    (dcx, dcz), (dax, daz) = DUNAS
    e = np.sqrt(((X - dcx) / dax) ** 2 + ((Z - dcz) / daz) ** 2)
    dm = 1.0 - sstep(0.55, 1.0, e)
    wx = (X - dcx) * 0.82 + (Z - dcz) * 0.57
    wz = -(X - dcx) * 0.57 + (Z - dcz) * 0.82
    ph = wx / 62.0 * 2 * np.pi + 1.3 * fbm(wz / 160.0, wx / 160.0, 2, seed=10) * 2 * np.pi * 0.4
    crest = np.mod(ph, 2 * np.pi) / (2 * np.pi)
    prof = np.where(crest < 0.72, crest / 0.72, (1.0 - crest) / 0.28)      # lado do vento suave, lado da sombra íngreme
    prof = prof ** 1.6
    dunes = dm * (6.5 + 2.5 * fbm(X / 120.0, Z / 120.0, 2, seed=11)) * prof
    H = H + dunes
    # ---------------- salar (bem plano)
    (scx, scz), (sax, saz) = SAL
    es = np.sqrt(((X - scx) / sax) ** 2 + ((Z - scz) / saz) ** 2)
    sm = 1.0 - sstep(0.75, 1.15, es)
    H = H * (1 - sm) + (BASE_Y + 14.0 + 0.15 * fbm(X / 50.0, Z / 50.0, 2, seed=12)) * sm
    # ---------------- lugares mais planos
    for k, L in LUGARES.items():
        if k == 'observatorio':
            continue
        cx, cz = L['c']
        r = L['r']
        d = np.sqrt((X - cx) ** 2 + (Z - cz) ** 2)
        w = 1.0 - sstep(r * 0.55, r * 1.1, d)
        lvl = grid_sample(H, cx, cz)
        H = H * (1 - w * 0.85) + lvl * w * 0.85
    return H, {'mont': m, 'dunas': dm * prof, 'sal': sm}


def cavar_canyon(H, info):
    c = catmull(CANYON, 2.0)
    s = arclen(c)
    d, idx, side, ok = near_curve(c, 70.0)
    ss = s[idx]
    nz1 = fbm(ss / 160.0, side * 0.0 + 3.0, 2, seed=20)
    nz2 = fbm(ss / 90.0, side * 1.7 + 8.0, 2, seed=21)
    tot = s[-1]
    # pontas: o cânion nasce raso e estreito (um leito seco) e vai afundando; no fim volta a ficar raso
    fp = sstep(0.0, CANYON_PONTA, ss) * sstep(0.0, CANYON_PONTA, tot - ss)
    larg = 0.42 + 0.58 * fp
    wb = (15.0 + 5.0 * nz1) * larg        # meia largura do leito
    w1 = (10.0 + 2.0 * nz2) * larg        # primeira parede
    w2 = (7.0 + 6.0 * (0.5 + 0.5 * fbm(ss / 70.0, side * 2.3, 2, seed=22))) * larg   # degrau do meio
    w3 = (11.0 + 2.0 * nz2) * larg        # segunda parede
    rim = H
    fundo = BASE_Y - 13.0 - 6.0 * (ss / tot) + 0.5 * fbm(X / 25.0, Z / 25.0, 2, seed=23)
    bed = rim - (1.3 + (rim - fundo - 1.3) * fp)
    ledge = bed + 0.48 * (rim - bed) + 1.5 * nz2 * fp
    y = np.where(d < wb, bed,
        np.where(d < wb + w1, bed + (ledge - bed) * sstep(0.0, 1.0, (d - wb) / w1),
        np.where(d < wb + w1 + w2, ledge + 1.2 * (d - wb - w1) / np.maximum(w2, 1.0),
        np.where(d < wb + w1 + w2 + w3, ledge + 1.2 + (rim - ledge - 1.2) * sstep(0.0, 1.0, (d - wb - w1 - w2) / w3), rim))))
    y = np.where(ok, y, rim)
    Hn = np.minimum(H, y)
    # paredes íngremes numa grade de 4 m viram dentes de serra: arredonda só a faixa das paredes
    zona = np.where(ok, 1.0 - sstep(wb + w1 + w2 + w3 + 4.0, wb + w1 + w2 + w3 + 14.0, d), 0.0)
    Hn = Hn * (1 - zona) + ndimage.gaussian_filter(Hn, 1.0, mode='nearest') * zona
    info['canyon_d'] = np.where(ok, d, 999.0)
    info['canyon_wb'] = np.where(ok, wb, 0.0)
    info['canyon_bed'] = np.where(ok, (d < wb + 1.0).astype(np.float64), 0.0)
    return Hn, c, s


def cavar_leitos(H, info, cc):
    mask = np.zeros_like(H)
    for L in LEITOS:
        c = catmull(L, 2.0)
        s = arclen(c)
        d, idx, side, ok = near_curve(c, 30.0)
        w = 5.0 + 2.5 * (s[idx] / s[-1])
        depth = 1.2 + 1.8 * (s[idx] / s[-1])
        prof = depth * (1.0 - sstep(w * 0.5, w * 1.6, d))
        H = H - np.where(ok, prof, 0.0)
        mask = np.maximum(mask, np.where(ok, 1.0 - sstep(w * 0.4, w * 1.3, d), 0.0))
    info['leito'] = mask
    return H


def trilhas(H, cc, cs, info):
    """rampas que descem do alto até o fundo do cânion (andando)"""
    t = tangents(cc)
    out = []
    for s0, sd, L in TRILHAS:
        i0 = int(np.searchsorted(cs, s0))
        i1 = int(np.searchsorted(cs, s0 + L))
        i1 = min(i1, len(cc) - 1)
        pts = []
        hs = []
        for k, i in enumerate(range(i0, i1 + 1, 3)):
            f = (i - i0) / max(1, (i1 - i0))
            nrm = np.array([-t[i, 1], t[i, 0]]) * sd
            off = 52.0 * (1 - f) + 4.0 * f            # do alto (fora do cânion) até o leito
            p = cc[i] + nrm * off
            pts.append(p)
        pts = np.array(pts)
        top = grid_sample(H, pts[0][0], pts[0][1])
        bot = grid_sample(H, pts[-1][0], pts[-1][1])
        n = len(pts)
        for k in range(n):
            f = k / (n - 1)
            hs.append(top * (1 - f) + bot * f)
        tree = cKDTree(pts)
        q = np.stack([X.ravel(), Z.ravel()], 1)
        d, idx = tree.query(q, distance_upper_bound=14.0)
        okm = np.isfinite(d)
        idx = np.where(okm, idx, 0)
        hh = np.array(hs)[idx]
        w = np.where(okm, 1.0 - sstep(3.5, 9.0, d), 0.0).reshape(H.shape)
        H = H * (1 - w) + hh.reshape(H.shape) * w
        out.append({'p': pts.round(2).tolist(), 'h': np.round(hs, 2).tolist()})
    info['trilhas'] = out
    return H


def cavar_mina(H, info):
    cx, cz = MINA
    d = np.sqrt((X - cx) ** 2 + (Z - cz) ** 2)
    top = grid_sample(H, cx + 90, cz)
    a = np.arctan2(Z - cz, X - cx)
    # 3 bancadas: raio 72 -> 18 m de fundo
    prof = np.where(d < 30, -24.0, np.where(d < 44, -24 + 8 * sstep(30, 34, d), np.where(d < 58, -16 + 8 * sstep(44, 48, d),
                    np.where(d < 72, -8 + 8 * sstep(58, 62, d), 0.0))))
    # rampa em espiral pela parede (descendo do leste até o fundo)
    th = np.mod(a - 0.2, 2 * np.pi) / (2 * np.pi)
    ramp_h = -24.0 * th
    in_ramp = (d > 38) & (d < 70) & (th < 0.97)
    rw = (1.0 - sstep(62, 70, d)) * sstep(38, 44, d)
    prof = np.where(in_ramp, prof * (1 - rw) + np.maximum(prof, ramp_h) * rw, prof)
    w = 1.0 - sstep(72, 110, d)
    H = H * (1 - w) + (top + prof) * w
    info['mina'] = {'c': [cx, cz], 'top': round(top, 2)}
    return H


def lago(H, info):
    (cx, cz), (ax, az) = LAGO
    e = np.sqrt(((X - cx) / ax) ** 2 + ((Z - cz) / az) ** 2)
    lvl = grid_sample(H, cx, cz)
    bowl = 1.45 * (1.0 - sstep(0.0, 1.0, e)) + 0.4 * (1.0 - sstep(1.0, 1.25, e))   # raso: dá pé (água até a cintura)
    w = 1.0 - sstep(1.2, 2.2, e)
    H = H * (1 - w) + (lvl - bowl) * w
    info['lago'] = {'c': [cx, cz], 'r': [ax, az], 'agua': round(lvl - 0.55, 2)}
    info['umido'] = 1.0 - sstep(0.9, 2.4, e)
    return H


def perfil_estrada(H, c, grade, janela, canyon_d, canyon_wb):
    """altura da estrada em cada amostra: chão suavizado, rampa máxima limitada; sobre o cânion vira ponte reta"""
    n = len(c)
    raw = np.array([grid_sample(H, p[0], p[1]) for p in c])
    # fora da borda (serra): segue no nível de dentro da bacia (vira um corte na serra)
    sq = np.array([(abs(p[0]) ** 8 + abs(p[1]) ** 8) ** 0.125 for p in c])
    dentro = np.where(sq <= 880.0)[0]
    if len(dentro):
        raw[:dentro[0]] = raw[dentro[0]]
        raw[dentro[-1] + 1:] = raw[dentro[-1]]
    cd = np.array([ndimage.map_coordinates(canyon_d, [[(p[1] + EXT) / S], [(p[0] + EXT) / S]], order=1)[0] for p in c])
    cw = np.array([ndimage.map_coordinates(canyon_wb, [[(p[1] + EXT) / S], [(p[0] + EXT) / S]], order=1)[0] for p in c])
    over = cd < (cw + 26.0)
    # ponte: trechos sobre o cânion (com folga para as cabeceiras)
    bridge = np.zeros(n, bool)
    if over.any():
        idx = np.where(over)[0]
        groups = np.split(idx, np.where(np.diff(idx) > 1)[0] + 1)
        for g in groups:
            a = max(0, g[0] - 6)
            b = min(n - 1, g[-1] + 6)
            bridge[a:b + 1] = True
    k = max(1, int(janela / 2.0))
    ker = np.ones(2 * k + 1) / (2 * k + 1)
    pad = np.pad(raw, k, mode='edge')
    hs = np.convolve(pad, ker, mode='valid')
    # nas pontes: reta entre as cabeceiras
    if bridge.any():
        idx = np.where(bridge)[0]
        groups = np.split(idx, np.where(np.diff(idx) > 1)[0] + 1)
        for g in groups:
            a = max(0, g[0] - 1)
            b = min(n - 1, g[-1] + 1)
            ha = hs[a]
            hb = hs[b]
            for i in range(a, b + 1):
                f = (i - a) / max(1, b - a)
                hs[i] = ha * (1 - f) + hb * f
    ds = np.linalg.norm(np.diff(c, axis=0), axis=1)
    for _ in range(3):
        for i in range(1, n):
            hs[i] = np.clip(hs[i], hs[i - 1] - grade * ds[i - 1], hs[i - 1] + grade * ds[i - 1])
        for i in range(n - 2, -1, -1):
            hs[i] = np.clip(hs[i], hs[i + 1] - grade * ds[i], hs[i + 1] + grade * ds[i])
    return hs, bridge


def perfis(H, info):
    """altura de cada estrada, da ferrovia e da rampa do observatório (as pontes saem retas)"""
    roads = []
    for n, (tipo, w, pts) in enumerate(ESTRADAS):
        c = catmull(pts, 2.0)
        if n == RAMPA:
            h0 = grid_sample(H, c[0][0], c[0][1])
            h1 = grid_sample(H, c[-1][0], c[-1][1])
            hs = np.linspace(h0, h1, len(c))
            br = np.zeros(len(c), bool)
        else:
            hs, br = perfil_estrada(H, c, 0.085 if tipo == 'asfalto' else 0.11, 70.0, info['canyon_d'], info['canyon_wb'])
        roads.append({'tipo': tipo, 'w': w, 'p': c.round(2).tolist(), 'h': np.round(hs, 3).tolist(), 'ponte': br.astype(int).tolist()})
    c = catmull(FERROVIA, 2.0)
    hs, br = perfil_estrada(H, c, 0.02, 160.0, info['canyon_d'], info['canyon_wb'])
    hs = nivelar_estacao(c, hs)
    rail = {'p': c.round(2).tolist(), 'h': np.round(hs, 3).tolist(), 'ponte': br.astype(int).tolist()}
    return roads, rail


# trecho plano da ferrovia na Estação Ferroviária (x0, x1, z): a plataforma de 90 m (lugares.estacao) e o prédio
# ficam num nível só, sem ponta enterrada nem ponta voando (antes o trilho subia 1,8 m ao longo da plataforma)
ESTACAO_TRILHO = (395.0, 495.0, 141.0)


def nivelar_estacao(c, hs, transicao=70.0):
    x0, x1, zc = ESTACAO_TRILHO
    perto = (c[:, 0] >= x0) & (c[:, 0] <= x1) & (np.abs(c[:, 1] - zc) < 20.0)
    if not perto.any():
        return hs
    nivel = float(hs[perto].mean())
    s = np.concatenate([[0.0], np.cumsum(np.hypot(np.diff(c[:, 0]), np.diff(c[:, 1])))])
    sp = s[perto]
    d = np.maximum(np.maximum(sp.min() - s, s - sp.max()), 0.0)
    w = 1.0 - sstep(0.0, transicao, d)
    return hs * (1.0 - w) + nivel * w


def assentar(H, roads, rail, info, fixo=None):
    """encosta o chão nas estradas (aterro/corte com barranco mais largo onde a diferença é grande).
    fixo (2ª passada, depois dos prédios): 1 no chão aplainado de cada prédio; ali só a pista mexe no chão (o barranco
    da estrada não sobe/desce o chão do prédio: era isso que enterrava ou deixava prédios voando perto das vias)"""
    allp, allh, allw, allb, allt = [], [], [], [], []
    for r in roads:
        c = np.array(r['p'])
        allp.append(c)
        allh.append(np.array(r['h']))
        allw.append(np.full(len(c), r['w']))
        allb.append(np.array(r['ponte'], bool))
        allt.append(np.full(len(c), 1 if r['tipo'] == 'terra' else 0))
    c = np.array(rail['p'])
    allp.append(c)
    allh.append(np.array(rail['h']))
    allw.append(np.full(len(c), 6.0))
    allb.append(np.array(rail['ponte'], bool))
    allt.append(np.full(len(c), 2))
    P = np.concatenate(allp)
    Hh = np.concatenate(allh)
    W = np.concatenate(allw)
    B = np.concatenate(allb)
    T = np.concatenate(allt)
    tree = cKDTree(P)
    q = np.stack([X.ravel(), Z.ravel()], 1)
    d, idx = tree.query(q, distance_upper_bound=34.0)
    fin = np.isfinite(d)
    idx = np.where(fin, idx, 0)
    ok = fin & ~B[idx]
    half = W[idx] * 0.5
    dif = np.abs(H.ravel() - Hh[idx])
    shoulder = 4.0 + np.minimum(dif * 1.6, 22.0)
    wgt = np.where(ok, 1.0 - sstep(half + 1.2, half + 1.2 + shoulder, d), 0.0)
    if fixo is not None:
        wgt = np.where(d < half + 1.2, wgt, wgt * (1.0 - fixo.ravel()))
    else:
        # 1ª passada: o quanto cada ponto ainda vai ser puxado para a altura da via (lugares.cabe evita prédio ali)
        info['via_peso'] = wgt.reshape(H.shape)
        info['via_h'] = np.where(fin, Hh[idx], H.ravel()).reshape(H.shape)
    Hn = H.ravel() * (1 - wgt) + (Hh[idx] - 0.06) * wgt
    # pontes: o chão embaixo do tabuleiro fica abaixo dele (nas cabeceiras o terreno não fura o asfalto)
    debaixo = fin & B[idx] & (d < half + 1.2)
    Hn = np.where(debaixo, np.minimum(Hn, Hh[idx] - 0.35), Hn)
    dirt = np.where(ok & (T[idx] >= 1), 1.0 - sstep(half - 0.6, half + 1.8, d), 0.0)
    info['terra_estrada'] = dirt.reshape(H.shape)
    asf = np.where(ok & (T[idx] == 0), 1.0 - sstep(half + 0.3, half + 2.6, d), 0.0)
    info['beira_asfalto'] = asf.reshape(H.shape)
    return Hn.reshape(H.shape)


def solos(H, info):
    gz, gx = np.gradient(H, S)
    slope = np.sqrt(gx * gx + gz * gz)
    n1 = fbm(X / 90.0, Z / 90.0, 3, seed=40)
    n2 = fbm(X / 26.0, Z / 26.0, 2, seed=41)
    rock = sstep(0.62, 1.05, slope + 0.12 * n2)
    rock = np.maximum(rock, info['mont'] * sstep(0.25, 0.6, slope + 0.2 * n1))
    sand = sstep(0.15, 0.6, n1 * 0.8 + 0.1) * 0.55
    (dcx, dcz), (dax, daz) = DUNAS
    e = np.sqrt(((X - dcx) / dax) ** 2 + ((Z - dcz) / daz) ** 2)
    sand = np.maximum(sand, 1.0 - sstep(0.75, 1.15, e))
    sand = np.maximum(sand, info['canyon_bed'])
    sand = np.maximum(sand, info['leito'])
    clay = info['sal']
    dry = np.ones_like(H)
    sand = sand * (1 - rock)
    clay = clay * (1 - rock)
    dry = dry * (1 - np.maximum(sand, np.maximum(clay, rock)))
    tot = rock + sand + clay + dry + 1e-6
    spl = np.stack([dry / tot, sand / tot, rock / tot, clay / tot], -1)
    spl8 = np.clip(np.round(spl * 255), 0, 255).astype(np.uint8)
    ext = np.stack([np.clip(np.maximum(info['terra_estrada'], info['beira_asfalto'] * 0.7), 0, 1), np.clip(info['umido'], 0, 1)], -1)
    ext8 = np.clip(np.round(ext * 255), 0, 255).astype(np.uint8)
    return spl8, ext8, slope


def preview(H, spl, ext, roads, rail, extra_pts, path):
    from PIL import Image, ImageDraw
    gz, gx = np.gradient(H, S)
    ls = np.array([-0.6, 0.55, -0.58])
    nrm = np.stack([-gx, np.ones_like(H), -gz], -1)
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    shade = np.clip((nrm * ls / np.linalg.norm(ls)).sum(-1), 0, 1) * 0.75 + 0.25
    cols = np.array([[176, 140, 98], [224, 190, 136], [150, 78, 52], [222, 214, 196]], dtype=np.float64)
    s = spl.astype(np.float64) / 255.0
    col = (s[..., :, None] * cols[None, None]).sum(-2)
    col = col * (1 - ext[..., 0:1] / 255.0 * 0.4) + np.array([150, 120, 90]) * (ext[..., 0:1] / 255.0 * 0.4)
    col *= shade[..., None]
    img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)

    def px(p):
        return ((p[0] + EXT) / S, (p[1] + EXT) / S)
    for r in roads:
        pts = [px(p) for p in r['p']]
        d.line(pts, fill=(60, 60, 64) if r['tipo'] == 'asfalto' else (120, 92, 64), width=3 if r['tipo'] == 'asfalto' else 2)
    d.line([px(p) for p in rail['p']], fill=(40, 30, 30), width=2)
    for L in LUGARES.values():
        x, y = px(L['c'])
        d.text((x - 20, y - 6), L['nome'], fill=(255, 255, 255))
    for (a0, a1) in extra_pts:
        x0, y0 = px(a0)
        x1, y1 = px(a1)
        d.rectangle([x0, y0, max(x1, x0 + 1), max(y1, y0 + 1)], fill=(250, 250, 250))
    # borda
    t = np.linspace(0, 2 * np.pi, 400)
    pts = []
    for a in t:
        ca, sa = math.cos(a), math.sin(a)
        r = BORDA / ((abs(ca) ** 8 + abs(sa) ** 8) ** (1 / 8))
        pts.append(px((ca * r, sa * r)))
    d.line(pts, fill=(255, 60, 60), width=1)
    img.save(path)


def main():
    import lugares
    os.makedirs(DADOS, exist_ok=True)
    H, info = gerar()
    H, cc, cs = cavar_canyon(H, info)
    H = cavar_leitos(H, info, cc)
    H = cavar_mina(H, info)
    H = lago(H, info)
    roads, rail = perfis(H, info)
    H = assentar(H, roads, rail, info)
    H = trilhas(H, cc, cs, info)
    info['lugares'] = LUGARES
    H, P = lugares.montar(H, info, roads, rail)
    H = assentar(H, roads, rail, info, lugares.chao_dos_predios(P))   # estradas por cima do aplainado (fora do chão dos prédios)
    cont = lugares.decoracao(P, np.random.default_rng(5), H, info)
    spl, ext, slope = solos(H, info)
    H.astype(np.float32).tofile(os.path.join(DADOS, 'h.bin'))
    spl.tofile(os.path.join(DADOS, 'spl.bin'))
    ext.tofile(os.path.join(DADOS, 'ext.bin'))
    lay = {'S': S, 'EXT': EXT, 'N': N, 'borda': BORDA, 'lugares': LUGARES, 'estradas': roads, 'ferrovia': rail,
           'canyon': {'p': cc.round(2).tolist()}, 'trilhas': info['trilhas'], 'mina': info['mina'], 'lago': info['lago'],
           'predios': P.predios, 'objetos': P.objetos}
    with open(os.path.join(DADOS, 'layout.json'), 'w') as f:
        json.dump(lay, f)
    pts = []
    for b in P.predios:
        x0, x1, z0, z1 = lugares.retangulo(b)
        pts.append(((x0, z0), (x1, z1)))
    preview(H, spl, ext, roads, rail, pts, os.path.join(DADOS, 'relevo.png'))
    por = {}
    for b in P.predios:
        por[b['lugar']] = por.get(b['lugar'], 0) + 1
    print('alturas', round(float(H.min()), 1), round(float(H.max()), 1), 'N', N, 'predios', len(P.predios), por)
    print('objetos', len(P.objetos), cont)


if __name__ == '__main__':
    sys.path.insert(0, AQUI)
    main()
