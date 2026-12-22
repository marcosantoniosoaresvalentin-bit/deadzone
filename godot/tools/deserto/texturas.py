#!/usr/bin/env python3
"""CÂNION RUBRO: texturas feitas em código (numpy + PIL), nada baixado. Todas repetem sem emenda.

uso: python3 tools/deserto/texturas.py     (de dentro da pasta godot/)
Saída:
  map_deserto/tex/chao_*.png          terreno (areia, chão seco, rocha, barro rachado, terra batida) + camadas.png
  tools/deserto/dados/camadas/*.png   uma por camada da Texture2DArray dos prédios (o build_deserto.gd -- prep junta)
  map_deserto/tex/porta.png           folha das portas (doors.gd)
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(AQUI, '..'))
from make_ilha_tex import spec, norm01, blur, voronoi  # noqa: E402

RAIZ = os.path.normpath(os.path.join(AQUI, '..', '..'))
OUT = os.path.join(RAIZ, 'map_deserto', 'tex')
CAM = os.path.join(AQUI, 'dados', 'camadas')   # camadas soltas (o build_deserto.gd -- prep junta na Texture2DArray)
FONTE = os.path.join(RAIZ, 'assets', 'fonts', 'Anton-Regular.ttf')
L = 512


def srgb(c):
    return np.array(c, dtype=np.float64) / 255.0


def mix(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(t) else t
    return a * (1 - t) + b * t


def salva(nome, rgb, alpha=None, pasta=None):
    a = np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)
    dst = os.path.join(pasta or OUT, nome + '.png')
    if alpha is not None:
        al = np.clip(alpha * 255.0 + 0.5, 0, 255).astype(np.uint8)
        Image.fromarray(np.dstack([a, al]), 'RGBA').save(dst)
    else:
        Image.fromarray(a, 'RGB').save(dst)


def grao(rng, S, amp=0.06):
    return spec(S, 0.3, rng, lo=S / 6) * amp


def manchas(rng, S, lo=1, hi=8, amp=0.12):
    return spec(S, 2.2, rng, lo=lo, hi=hi) * amp


def wrap_coords(S):
    y, x = np.mgrid[0:S, 0:S].astype(np.float64)
    return x / S, y / S


# ================================================================ TERRENO (1024)
def areia(rng, S=1024):
    u, v = wrap_coords(S)
    warp = spec(S, 2.6, rng, lo=1, hi=6) * 0.05
    ph = (u * 0.9 + v * 0.42 + warp) * 2 * np.pi * 26        # ondinhas do vento (tile inteiro de ondas)
    rip = np.sin(ph + spec(S, 2.0, rng, lo=2, hi=10) * 0.8)
    rip = np.sign(rip) * np.abs(rip) ** 0.7
    base = srgb((214, 168, 112))
    clara = srgb((232, 196, 142))
    esc = srgb((176, 128, 82))
    m = norm01(spec(S, 2.4, rng, lo=1, hi=10))
    col = mix(mix(esc, base, m), clara, norm01(m * 0.6 + rip * 0.09) * 0.6)
    col = col * (1 + rip[..., None] * 0.035)
    g = spec(S, 0.1, rng, lo=S / 3)
    col = col * (1 + g[..., None] * 0.07)
    # pedrinhas escuras espalhadas
    pts = (rng.random((S, S)) > 0.9985).astype(np.float64)
    pts = np.clip(blur(pts, 0.8) * 8, 0, 1)
    col = mix(col, srgb((120, 86, 60)), pts * 0.7)
    return np.clip(col, 0, 1)


def chao_seco(rng, S=1024):
    base = srgb((178, 136, 96))
    m = norm01(spec(S, 2.2, rng, lo=1, hi=12))
    col = mix(srgb((150, 110, 76)), srgb((196, 158, 114)), m)
    col = col * (1 + spec(S, 0.4, rng, lo=S / 8)[..., None] * 0.07)
    # crosta com rachaduras finas
    f1, f2, _ = voronoi(S, 18, rng, 0.95)
    crack = 1 - np.clip((f2 - f1) / 0.05, 0, 1)
    crack *= norm01(spec(S, 2.0, rng, lo=2, hi=10)) > 0.45
    col = mix(col, srgb((112, 80, 56)), crack * 0.45)
    # cascalho: pedrinhas com sombra
    for n, r, cc in [(1400, 2.2, (120, 96, 78)), (2600, 1.2, (210, 190, 160)), (900, 3.4, (138, 104, 84))]:
        ys = rng.integers(0, S, n)
        xs = rng.integers(0, S, n)
        m2 = np.zeros((S, S))
        m2[ys, xs] = 1
        m2 = np.clip(blur(m2, r * 0.6) * (r * r * 3.2), 0, 1)
        sh = np.roll(np.roll(m2, 2, 0), 2, 1)
        col = mix(col, col * 0.7, np.clip(sh - m2, 0, 1) * 0.6)
        col = mix(col, srgb(cc) * (0.9 + 0.2 * norm01(spec(S, 1.0, rng, lo=20))[..., None]), m2 * 0.85)
    return np.clip(col, 0, 1)


def rocha(rng, S=1024):
    u, v = wrap_coords(S)
    # arenito em camadas (horizontais no v) com ondulação, grão e fraturas finas só em parte da pedra
    wv = spec(S, 2.4, rng, lo=1, hi=6) * 0.04
    bands = (np.sin((v + wv) * 2 * np.pi * 9) * 0.5 + np.sin((v + wv * 1.7) * 2 * np.pi * 23) * 0.25
             + np.sin((v + wv * 0.6) * 2 * np.pi * 47) * 0.12)
    m = norm01(spec(S, 2.0, rng, lo=1, hi=16))
    col = mix(srgb((150, 80, 54)), srgb((198, 120, 82)), m)
    col = col * (1 + bands[..., None] * 0.1)
    f1, f2, idv = voronoi(S, (5, 8), rng, 0.9, aspect=0.5)
    edge = 1 - np.clip((f2 - f1) / 0.022, 0, 1)
    mask = np.clip((norm01(spec(S, 2.0, rng, lo=2, hi=10)) - 0.5) * 4, 0, 1)
    col = mix(col, srgb((100, 54, 36)), edge * mask * 0.32)
    tint = (idv * 7919 % 97) / 97.0
    col = col * (0.96 + 0.08 * tint[..., None])
    col = col * (1 + spec(S, 0.5, rng, lo=S / 10)[..., None] * 0.12)
    col = col * (1 + spec(S, 1.3, rng, lo=8, hi=60)[..., None] * 0.1)
    # manchas claras de sal/pó
    p = norm01(spec(S, 2.6, rng, lo=2, hi=12))
    col = mix(col, srgb((214, 170, 130)), np.clip((p - 0.7) * 3, 0, 1) * 0.45)
    return np.clip(col, 0, 1)


def barro(rng, S=1024):
    m = norm01(spec(S, 2.2, rng, lo=1, hi=10))
    col = mix(srgb((200, 176, 144)), srgb((228, 206, 174)), m)
    f1, f2, idv = voronoi(S, 9, rng, 0.85)
    edge = 1 - np.clip((f2 - f1) / 0.035, 0, 1)
    rim = 1 - np.clip((f2 - f1) / 0.12, 0, 1)
    col = col * (1 - rim[..., None] * 0.08)
    col = mix(col, srgb((122, 96, 70)), edge * 0.8)
    g1, g2, _ = voronoi(S, 34, rng, 0.9)
    e2 = 1 - np.clip((g2 - g1) / 0.05, 0, 1)
    col = mix(col, srgb((156, 130, 102)), e2 * 0.35)
    col = col * (1 + spec(S, 0.4, rng, lo=S / 8)[..., None] * 0.04)
    return np.clip(col, 0, 1)


def terra(rng, S=1024):
    m = norm01(spec(S, 2.0, rng, lo=1, hi=14))
    col = mix(srgb((128, 98, 72)), srgb((166, 130, 96)), m)
    col = col * (1 + spec(S, 0.3, rng, lo=S / 6)[..., None] * 0.08)
    for n, r, cc in [(1800, 1.6, (96, 76, 60)), (1200, 2.4, (180, 160, 132))]:
        ys = rng.integers(0, S, n)
        xs = rng.integers(0, S, n)
        m2 = np.zeros((S, S))
        m2[ys, xs] = 1
        m2 = np.clip(blur(m2, r * 0.6) * (r * r * 3.2), 0, 1)
        col = mix(col, srgb(cc), m2 * 0.8)
    return np.clip(col, 0, 1)


def camadas():
    """faixas coloridas das paredes de rocha (lidas pela altura no shader do terreno), 1 x 256"""
    rng = np.random.default_rng(77)
    pal = [(178, 92, 58), (204, 128, 82), (150, 70, 48), (222, 168, 118), (186, 104, 66), (236, 196, 150),
           (160, 82, 56), (198, 120, 74), (120, 60, 44), (214, 150, 100)]
    out = np.zeros((256, 3))
    y = 0
    while y < 256:
        h = int(rng.integers(4, 22))
        c = np.array(pal[int(rng.integers(len(pal)))], dtype=np.float64)
        c2 = np.array(pal[int(rng.integers(len(pal)))], dtype=np.float64)
        for k in range(h):
            if y + k < 256:
                out[y + k] = c * (1 - k / h * 0.3) + c2 * (k / h * 0.3)
        y += h
    # suaviza um pouco (repete)
    k = np.array([1, 2, 3, 2, 1], dtype=np.float64)
    k /= k.sum()
    for ch in range(3):
        out[:, ch] = np.convolve(np.concatenate([out[-2:, ch], out[:, ch], out[:2, ch]]), k, mode='valid')
    img = np.clip(out / 255.0, 0, 1)[:, None, :].repeat(4, 1)
    return img


# ================================================================ PRÉDIOS (512)
def branco(rng):
    return np.ones((L, L, 3)) * 0.92 + spec(L, 1.5, rng, lo=2, hi=40)[..., None] * 0.015


def adobe(rng):
    m = norm01(spec(L, 2.2, rng, lo=1, hi=10))
    col = mix(srgb((176, 128, 92)), srgb((206, 160, 118)), m)
    col = col * (1 + spec(L, 0.6, rng, lo=30)[..., None] * 0.06)
    # palha (risquinhos claros e escuros)
    img = Image.new('L', (L, L), 0)
    d = ImageDraw.Draw(img)
    for _ in range(900):
        x = rng.uniform(0, L)
        y = rng.uniform(0, L)
        a = rng.uniform(0, math.pi)
        ln = rng.uniform(3, 9)
        d.line([x, y, x + math.cos(a) * ln, y + math.sin(a) * ln], fill=int(rng.integers(90, 255)), width=1)
    st = np.asarray(img, dtype=np.float64) / 255.0
    col = mix(col, srgb((226, 196, 140)), st * 0.25)
    # reboco gasto: buracos e rachaduras
    f1, f2, _ = voronoi(L, 5, rng, 0.95)
    crack = 1 - np.clip((f2 - f1) / 0.025, 0, 1)
    crack *= norm01(spec(L, 2.0, rng, lo=1, hi=6)) > 0.55
    col = mix(col, srgb((110, 76, 52)), crack * 0.5)
    holes = norm01(spec(L, 1.8, rng, lo=3, hi=30))
    col = mix(col, col * 0.78, np.clip((holes - 0.82) * 6, 0, 1))
    return np.clip(col, 0, 1)


def reboco(rng):
    m = norm01(spec(L, 2.0, rng, lo=1, hi=12))
    col = mix(np.full(3, 0.80), np.full(3, 0.93), m)
    col = col * (1 + spec(L, 0.7, rng, lo=24)[..., None] * 0.05)
    bumps = spec(L, 1.6, rng, lo=8, hi=80)
    col = col * (1 + bumps[..., None] * 0.035)
    stain = norm01(spec(L, 2.6, rng, lo=1, hi=6))
    col = mix(col, col * srgb((200, 186, 160)), np.clip((stain - 0.6) * 2, 0, 1) * 0.5)
    return np.clip(col, 0, 1)


def tijolo(rng):
    col = np.zeros((L, L, 3))
    rows = 12
    per = 4
    rh = L / rows
    rw = L / per
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    r = np.floor(y / rh)
    xo = x + (r % 2) * rw * 0.5
    c = np.floor(xo / rw) % per
    fy = (y - r * rh) / rh
    fx = (xo % rw) / rw
    mort = (fy < 0.12) | (fx < 0.035)
    idb = (r * 13 + c * 7).astype(int)
    tint = rng.random(200)[idb % 200]
    base = mix(srgb((150, 66, 44)), srgb((194, 104, 70)), tint)
    base = base * (1 + spec(L, 0.6, rng, lo=30)[..., None] * 0.08)
    col = np.where(mort[..., None], srgb((196, 184, 164)) * (0.9 + 0.1 * norm01(spec(L, 1, rng, lo=20)))[..., None], base)
    edge = np.clip(1 - np.minimum(np.minimum(fy - 0.12, 1 - fy), np.minimum(fx - 0.035, 1 - fx)) * 14, 0, 1)
    col = col * (1 - edge[..., None] * 0.12 * (~mort)[..., None])
    return np.clip(col, 0, 1)


def pranchas(rng, vertical=True, cores=((112, 100, 88), (150, 136, 118)), n=8, gap=0.04):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    a = x if vertical else y
    b = y if vertical else x
    w = L / n
    k = np.floor(a / w)
    fa = (a - k * w) / w
    tint = rng.random(64)[(k.astype(int)) % 64]
    grain = spec((L, L), 1.2, rng, lo=4, hi=120, aspect=(1.0, 0.08) if vertical else (0.08, 1.0))
    if not vertical:
        grain = spec((L, L), 1.2, rng, lo=4, hi=120, aspect=(0.08, 1.0))
    col = mix(srgb(cores[0]), srgb(cores[1]), np.clip(tint + grain * 0.12, 0, 1))
    col = col * (1 + grain[..., None] * 0.07)
    gapm = (fa < gap) | (fa > 1 - gap * 0.5)
    col = np.where(gapm[..., None], col * 0.35, col)
    # pregos
    for kk in range(n):
        for yy in (0.12, 0.62):
            cx = (kk + 0.5) * w
            cy = yy * L
            if vertical:
                m = ((x - cx) ** 2 + (y - cy) ** 2) < 4.5
            else:
                m = ((y - cx) ** 2 + (x - cy) ** 2) < 4.5
            col = np.where(m[..., None], srgb((70, 60, 54)), col)
    return np.clip(col, 0, 1)


# ---------------------------------------------------------------- metais (galpões, telhados, objetos)
def _xy():
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    return x, y


def _pontos(rng, n, r):
    """manchinhas redondas espalhadas (repete)"""
    m = np.zeros((L, L))
    ys = rng.integers(0, L, n)
    xs = rng.integers(0, L, n)
    m[ys, xs] = 1
    return np.clip(blur(m, r) * (r * r * 6.0), 0, 1)


def _escorridos(rng, pts, comp, larg, forca):
    """escorrido vertical para baixo saindo de cada ponto (x, y): some aos poucos (repete em y)"""
    m = np.zeros((L, L))
    for (px, py) in pts:
        ln = int(comp * rng.uniform(0.4, 1.0))
        a = forca * rng.uniform(0.5, 1.0)
        for k in range(ln):
            yy = (int(py) + k) % L
            xx = int(px + math.sin(k * 0.21 + px) * 0.6)
            t = 1.0 - k / max(ln, 1)
            for dx in range(-larg, larg + 1):
                m[yy, (xx + dx) % L] = max(m[yy, (xx + dx) % L], a * t * (1.0 - abs(dx) / (larg + 1.0)))
    return blur(m, 0.7)


def _parafusos(pts, r=2.2):
    """cabeça de parafuso: miolo escuro + aro claro em cima"""
    x, y = _xy()
    esc = np.zeros((L, L))
    luz = np.zeros((L, L))
    for (px, py) in pts:
        d = np.sqrt(np.minimum(np.abs(x - px), L - np.abs(x - px)) ** 2 + np.minimum(np.abs(y - py), L - np.abs(y - py)) ** 2)
        esc = np.maximum(esc, np.clip(1.4 - d / r, 0, 1))
        luz = np.maximum(luz, np.clip(1.0 - np.abs(d - r * 0.9) / 1.0, 0, 1) * (y < py))
    return esc, luz


# telha ondulada de zinco galvanizada: 2 x 2 m (26 ondas de ~77 mm, 2 chapas de 1 m, emenda em cima)
def zinco(rng):
    x, y = _xy()
    ondas = 26                                    # ~77 mm por onda
    ph = 2 * np.pi * x * ondas / L
    perfil = np.cos(ph)                           # 1 = crista
    incl = -np.sin(ph)                            # inclinação (esquerda clara, direita escura)
    luz = 0.80 + 0.13 * perfil * 0.5 + 0.11 * incl
    luz = luz - 0.07 * np.clip(-perfil - 0.55, 0, 1) * 2.2   # fundo da onda mais escuro (oclusão)
    # zinco: cinza levemente azulado, flor de zinco (manchinhas cristalinas) bem fraca
    m = norm01(spec(L, 2.0, rng, lo=1, hi=6))
    base = mix(srgb((150, 156, 160)), srgb((182, 186, 188)), m)
    f1, f2, idv = voronoi(L, 40, rng, 0.95)
    flor = ((idv * 2654435761) % 1000) / 1000.0
    base = base * (0.975 + 0.05 * flor[..., None])
    # chapas: 2 por ladrilho (1 m); sobreposição na crista (linha escura fina + borda clara)
    col = base * luz[..., None]
    for sx in (0.0, 0.5):
        cx = sx * L + L / ondas * 0.5
        ed = np.abs(((x - cx + L / 2) % L) - L / 2)
        col = col * (1 - np.exp(-(ed / 1.6) ** 2)[..., None] * 0.16)
        col = col * (1 + np.exp(-((ed - 3.0) / 1.5) ** 2)[..., None] * 0.05)
    # emenda horizontal (a chapa de cima cobre a de baixo): sombra embaixo da borda
    ey = (y - 2) % L
    col = col * (1 - np.clip(2.5 - ey, 0, 1)[..., None] * 0.18)
    col = col * (1 - np.exp(-((ey - 3) / 5.0) ** 2)[..., None] * 0.08)
    # pregos com arruela nas cristas, 2 fileiras por ladrilho
    pts = []
    for fy in (0.25, 0.75):
        for k in range(0, ondas, 3):
            pts.append(((k + 0.0) * L / ondas, fy * L))
    esc, brilho = _parafusos(pts, 2.4)
    col = col * (1 - esc[..., None] * 0.45) + brilho[..., None] * 0.08
    # ferrugem: escorridos finos saindo de alguns pregos e da emenda, e manchas pequenas perto da emenda
    rp = [p for p in pts if rng.random() < 0.5]
    rp += [(rng.uniform(0, L), 3) for _ in range(14)]
    esc2 = _escorridos(rng, rp, 70, 1, 0.55)
    ferr = mix(srgb((126, 70, 40)), srgb((168, 104, 60)), norm01(spec(L, 1.2, rng, lo=6)))
    mancha = np.clip((norm01(spec(L, 2.2, rng, lo=2, hi=12)) - 0.78) * 3.0, 0, 1)
    mancha *= np.clip(1.0 - ((y - 4) % L) / 140.0, 0, 1)        # só perto da emenda
    rm = np.clip(esc2 + mancha * 0.7, 0, 0.85)
    col = mix(col, ferr * luz[..., None], rm)
    # poeira/sujeira suave em grande escala (sem manchas fortes)
    p = spec(L, 2.4, rng, lo=1, hi=5)
    col = col * (1 + p[..., None] * 0.035)
    return np.clip(col, 0, 1)


# ---------------------------------------------------------------- telha/chapa trapezoidal (galpões, contêineres): 2 x 2 m, quase branca (cor no vértice)
def _trapezio(f):
    """perfil trapezoidal (0 = fundo, 1 = crista) e inclinação; f = posição na onda (0..1)"""
    h = np.zeros_like(f)
    s = np.zeros_like(f)
    c0, c1 = 0.40, 0.60          # crista
    w0, w1 = 0.27, 0.73          # pé das almas
    up = (f >= w0) & (f < c0)
    dn = (f > c1) & (f <= w1)
    h = np.where(up, (f - w0) / (c0 - w0), h)
    h = np.where((f >= c0) & (f <= c1), 1.0, h)
    h = np.where(dn, (w1 - f) / (w1 - c1), h)
    s = np.where(up, 1.0, s)
    s = np.where(dn, -1.0, s)
    # nervurinhas no fundo
    for c in (0.08, 0.92):
        r = np.exp(-((f - c) / 0.018) ** 2)
        h = h + r * 0.06
    return h, s


def chapa(rng):
    x, y = _xy()
    nerv = 8                                       # 250 mm por onda
    per = L / nerv
    f = (x % per) / per
    h, s = _trapezio(f)
    luz = 0.86 + 0.05 * h + np.where(s > 0, 0.10, np.where(s < 0, -0.22, 0.0))   # alma da esquerda clara, da direita escura
    # oclusão no pé das almas e brilho na quina da crista
    for c in (0.27, 0.73):
        luz = luz - np.exp(-((f - c) / 0.035) ** 2) * 0.08
    luz = luz + np.exp(-((f - 0.40) / 0.010) ** 2) * 0.08
    luz = luz - np.exp(-((f - 0.60) / 0.010) ** 2) * 0.05
    m = norm01(spec(L, 2.0, rng, lo=1, hi=5))
    base = mix(np.full(3, 0.86), np.full(3, 0.93), m)
    col = base * luz[..., None]
    # sobreposição das chapas (1 m = 4 ondas): borda na crista
    for k in (0, 4):
        cx = (k + 0.60) * per
        ed = np.abs(((x - cx + L / 2) % L) - L / 2)
        col = col * (1 - np.clip(1.5 - ed, 0, 1)[..., None] * 0.30)
    # parafusos com arruela no fundo das ondas (2 fileiras por ladrilho = 1 m)
    pts = []
    for fy in (0.12, 0.62):
        for k in range(nerv):
            for c in (0.16, 0.84):
                pts.append(((k + c) * per, fy * L))
    esc, brilho = _parafusos(pts, 2.6)
    col = col * (1 - esc[..., None] * 0.35) + brilho[..., None] * 0.06
    # sujeira: escorridos fracos dos parafusos e poeira no fundo das ondas
    rp = [p for p in pts if rng.random() < 0.35]
    esc2 = _escorridos(rng, rp, 90, 1, 0.35)
    suj = mix(srgb((150, 120, 92)), srgb((120, 84, 58)), norm01(spec(L, 1.0, rng, lo=8)))
    col = mix(col, suj, np.clip(esc2, 0, 0.6))
    poeira = np.clip(1 - h, 0, 1) * norm01(spec((L, L), 1.6, rng, lo=2, hi=40, aspect=(0.3, 1.0)))
    col = mix(col, srgb((196, 172, 140)), np.clip(poeira - 0.45, 0, 1) * 0.35)
    col = col * (1 + spec(L, 2.4, rng, lo=1, hi=5)[..., None] * 0.03)
    # riscos e descascados pequenos
    chips = _pontos(rng, 18, 1.0)
    col = mix(col, srgb((140, 136, 128)), chips * 0.35)
    return np.clip(col, 0, 1)


# ---------------------------------------------------------------- porta de enrolar (lâminas horizontais): 2 x 2 m
def portao(rng):
    x, y = _xy()
    n = 22
    per = L / n
    f = (y % per) / per
    # lâmina abaulada: clara em cima, escura embaixo; frestinha escura entre lâminas
    luz = 0.80 + 0.16 * np.cos((f - 0.35) * np.pi) - 0.05 * f
    luz = np.where(f > 0.9, 0.45 + (1.0 - f) * 2.0, luz)
    m = norm01(spec(L, 2.0, rng, lo=1, hi=6))
    base = mix(np.full(3, 0.80), np.full(3, 0.90), m)
    col = base * luz[..., None]
    # amassados (faixas mais escuras de poucas lâminas) e sujeira embaixo
    am = norm01(spec((L, L), 2.0, rng, lo=1, hi=8, aspect=(1.0, 0.25)))
    col = col * (1 - np.clip(am - 0.75, 0, 1)[..., None] * 0.5)
    esc = _escorridos(rng, [(rng.uniform(0, L), rng.uniform(0, L)) for _ in range(10)], 120, 1, 0.3)
    col = mix(col, srgb((130, 96, 70)), np.clip(esc, 0, 0.5))
    # furinhos de ventilação em algumas lâminas
    furo = ((np.floor(y / per) % 11) == 5) & ((x % 24) < 10) & (np.abs(f - 0.45) < 0.12)
    col = np.where(furo[..., None], col * 0.6, col)
    col = col * (1 + spec(L, 2.4, rng, lo=1, hi=5)[..., None] * 0.03)
    return np.clip(col, 0, 1)


# ---------------------------------------------------------------- palha / feno (fibras douradas)
def palha(rng):
    img = Image.new('L', (L, L), 0)
    d = ImageDraw.Draw(img)
    img2 = Image.new('L', (L, L), 0)
    d2 = ImageDraw.Draw(img2)
    for _ in range(5200):
        x0 = rng.uniform(0, L)
        y0 = rng.uniform(0, L)
        a = rng.normal(0.0, 0.35)
        ln = rng.uniform(14, 60)
        dx, dy = math.cos(a) * ln, math.sin(a) * ln
        v = int(rng.integers(120, 256))
        for ox in (-L, 0, L):
            for oy in (-L, 0, L):
                d.line([x0 + ox, y0 + oy, x0 + dx + ox, y0 + dy + oy], fill=v, width=1)
                d2.line([x0 + ox, y0 + oy + 1.2, x0 + dx + ox, y0 + dy + oy + 1.2], fill=255, width=1)
    fib = np.asarray(img, dtype=np.float64) / 255.0
    som = np.asarray(img2, dtype=np.float64) / 255.0
    m = norm01(spec(L, 2.0, rng, lo=1, hi=8))
    base = mix(srgb((150, 118, 58)), srgb((196, 160, 86)), m)
    col = base * (0.78 + 0.1 * som)[..., None]
    col = mix(col, mix(srgb((214, 182, 108)), srgb((236, 210, 140)), fib), np.clip(fib * 1.3, 0, 1) * 0.85)
    col = col * (1 + spec(L, 1.0, rng, lo=20)[..., None] * 0.05)
    return np.clip(col, 0, 1)


# ---------------------------------------------------------------- caixilho de aço (recorte): 4 x 3 vidros, quadro grosso
def caixilho(rng):
    x, y = _xy()
    u = x / L
    v = y / L
    bw = 0.035
    q = (u < bw) | (u > 1 - bw) | (v < bw) | (v > 1 - bw)
    for k in (1, 2, 3):
        q |= np.abs(u - k / 4.0) < 0.012
    for k in (1, 2):
        q |= np.abs(v - k / 3.0) < 0.016
    # basculante no meio (quadrinho a mais)
    q |= (np.abs(v - 0.5) < 0.01) & (u > 0.25) & (u < 0.75)
    col = np.ones((L, L, 3)) * srgb((70, 74, 76))
    col = col * (0.85 + 0.15 * norm01(spec(L, 1.5, rng, lo=4, hi=40)))[..., None]
    # quina clara em cima das barras
    return np.clip(col, 0, 1), q.astype(np.float64)


def ferrugem(rng):
    m = norm01(spec(L, 2.0, rng, lo=1, hi=14))
    col = mix(srgb((96, 50, 30)), srgb((160, 86, 44)), m)
    pit = norm01(spec(L, 0.8, rng, lo=20))
    col = col * (0.85 + 0.3 * pit[..., None])
    paint = norm01(spec(L, 2.4, rng, lo=1, hi=8))
    col = mix(col, srgb((96, 104, 92)), np.clip((paint - 0.6) * 3, 0, 1) * 0.8)
    return np.clip(col, 0, 1)


def concreto(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    m = norm01(spec(L, 2.0, rng, lo=1, hi=12))
    col = mix(np.array([0.60, 0.59, 0.56]), np.array([0.74, 0.73, 0.70]), m)
    col = col * (1 + spec(L, 0.5, rng, lo=30)[..., None] * 0.06)
    pits = (rng.random((L, L)) > 0.996).astype(np.float64)
    pits = np.clip(blur(pits, 0.7) * 6, 0, 1)
    col = mix(col, col * 0.55, pits)
    # juntas das fôrmas (painel de 1,2 m: a textura inteira) e furos dos tirantes
    j = (np.abs(y - L * 0.5) < 1.5) | (x < 2)
    col = np.where(j[..., None], col * 0.72, col)
    for cx in (0.25, 0.75):
        for cy in (0.25, 0.75):
            mm = ((x - cx * L) ** 2 + (y - cy * L) ** 2) < 30
            col = np.where(mm[..., None], col * 0.6, col)
    stain = norm01(spec(L, 2.6, rng, lo=1, hi=5))
    col = col * (1 - np.clip(stain - 0.6, 0, 1)[..., None] * 0.35)
    return np.clip(col, 0, 1)


def bloco(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    rows, per = 6, 3
    rh, rw = L / rows, L / per
    r = np.floor(y / rh)
    xo = x + (r % 2) * rw * 0.5
    fy = (y - r * rh) / rh
    fx = (xo % rw) / rw
    mort = (fy < 0.06) | (fx < 0.03)
    m = norm01(spec(L, 1.6, rng, lo=2, hi=60))
    col = mix(np.array([0.62, 0.62, 0.58]), np.array([0.74, 0.73, 0.69]), m)
    col = col * (1 + spec(L, 0.2, rng, lo=60)[..., None] * 0.08)
    col = np.where(mort[..., None], col * 0.78, col)
    return np.clip(col, 0, 1)


def ceramica(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    n = 4
    w = L / n
    i = np.floor(x / w)
    j = np.floor(y / w)
    f = np.minimum(np.minimum(x - i * w, (i + 1) * w - x), np.minimum(y - j * w, (j + 1) * w - y))
    tint = rng.random(64)[((i * 5 + j * 11).astype(int)) % 64]
    col = mix(srgb((168, 84, 52)), srgb((204, 116, 76)), tint)
    col = col * (1 + spec(L, 1.0, rng, lo=10)[..., None] * 0.07)
    col = np.where((f < 3)[..., None], srgb((150, 136, 118)), col)
    return np.clip(col, 0, 1)


def ladrilho(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    n = 4
    w = L / n
    i = np.floor(x / w)
    j = np.floor(y / w)
    chk = ((i + j) % 2).astype(np.float64)
    col = mix(srgb((222, 214, 196)), srgb((70, 74, 78)), chk)
    f = np.minimum(np.minimum(x - i * w, (i + 1) * w - x), np.minimum(y - j * w, (j + 1) * w - y))
    col = np.where((f < 2)[..., None], srgb((150, 144, 130)), col)
    col = col * (1 + spec(L, 1.4, rng, lo=2, hi=20)[..., None] * 0.05)
    return np.clip(col, 0, 1)


def telha(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    nx, ny = 6, 8
    w, h = L / nx, L / ny
    r = np.floor(y / h)
    xo = x + (r % 2) * w * 0.5
    fx = (xo % w) / w
    fy = (y - r * h) / h
    curve = np.cos((fx - 0.5) * np.pi) ** 0.8
    shade = 0.55 + 0.45 * curve * (0.75 + 0.25 * fy)
    tint = rng.random(256)[((r * 17 + np.floor(xo / w) * 3).astype(int)) % 256]
    col = mix(srgb((150, 70, 44)), srgb((196, 108, 66)), tint) * shade[..., None]
    col = np.where((fy > 0.9)[..., None], col * 0.6, col)
    col = col * (1 + spec(L, 0.6, rng, lo=30)[..., None] * 0.06)
    return np.clip(col, 0, 1)


def asfalto(rng):
    m = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    col = mix(np.full(3, 0.20), np.full(3, 0.29), m)
    g = spec(L, 0.1, rng, lo=L / 3)
    col = col * (1 + g[..., None] * 0.18)
    stones = (rng.random((L, L)) > 0.992).astype(np.float64)
    col = mix(col, np.full(3, 0.48), np.clip(blur(stones, 0.6) * 5, 0, 1) * 0.6)
    f1, f2, _ = voronoi(L, 4, rng, 0.9)
    crack = (1 - np.clip((f2 - f1) / 0.015, 0, 1)) * (norm01(spec(L, 2, rng, lo=1, hi=5)) > 0.6)
    col = mix(col, np.full(3, 0.1), crack * 0.6)
    return np.clip(col, 0, 1)


def estrada(rng):
    """asfalto com as faixas: u = largura inteira (0..1), v = 8 m de comprimento"""
    col = asfalto(rng)
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    u = x / L
    v = y / L
    worn = norm01(spec(L, 1.6, rng, lo=4, hi=60))
    edge = ((np.abs(u - 0.045) < 0.012) | (np.abs(u - 0.955) < 0.012))
    col = mix(col, np.array([0.86, 0.85, 0.80]), edge * np.clip(worn * 1.4, 0.3, 0.95))
    cen = (np.abs(u - 0.5) < 0.011) & (v < 0.4)
    col = mix(col, np.array([0.88, 0.70, 0.18]), cen * np.clip(worn * 1.4, 0.3, 0.95))
    # rastro dos pneus mais escuro
    for c in (0.25, 0.75):
        t = np.exp(-((u - c) / 0.06) ** 2)
        col = col * (1 - t[..., None] * 0.12)
    return np.clip(col, 0, 1)


def cascalho(rng):
    f1, f2, idv = voronoi(L, 28, rng, 0.95)
    stone = np.clip(1 - f1 / 0.55, 0, 1)
    tint = (idv * 2654435761 % 1000) / 1000.0
    col = mix(np.array([0.42, 0.40, 0.38]), np.array([0.70, 0.66, 0.60]), tint)
    col = col * (0.55 + 0.45 * stone[..., None])
    col = mix(col, np.array([0.25, 0.22, 0.20]), np.clip(1 - (f2 - f1) / 0.08, 0, 1) * 0.5)
    return np.clip(col, 0, 1)


def porta(rng):
    """folha de porta de madeira com almofadas (u = largura, v = altura)"""
    col = pranchas(rng, True, ((110, 74, 50), (146, 100, 66)), 5, 0.02)
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    u = x / L
    v = y / L
    fr = (u < 0.1) | (u > 0.9) | (v < 0.06) | (v > 0.94) | (np.abs(v - 0.5) < 0.04)
    col = np.where(fr[..., None], col * 0.82, col)
    for (a, b) in ((0.12, 0.44), (0.56, 0.9)):
        m = (u > 0.18) & (u < 0.82) & (v > a) & (v < b)
        e = m & ((np.abs(u - 0.18) < 0.012) | (np.abs(u - 0.82) < 0.012) | (np.abs(v - a) < 0.008) | (np.abs(v - b) < 0.008))
        col = np.where(e[..., None], col * 0.6, col)
    paint = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    col = mix(col, srgb((70, 104, 110)) * (0.85 + 0.15 * paint)[..., None], np.clip((paint - 0.25) * 2, 0, 0.85))
    return np.clip(col, 0, 1)


def veneziana(rng):
    """veneziana NEUTRA (lâminas claras; a cor sai do vértice): sombra entre as lâminas, pó e pontos de ferrugem"""
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    n = 14
    per = L / n
    f = (y % per) / per
    shade = 0.6 + 0.4 * np.clip(f * 1.35, 0, 1) ** 0.8
    shade = np.where(f > 0.94, 0.42, shade)
    paint = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    col = mix(srgb((204, 202, 196)), srgb((230, 228, 222)), paint)
    po = np.clip(1.0 - f * 4.0, 0, 1) * 0.12
    col = mix(col, srgb((176, 150, 116)), po + 0.06 * norm01(spec(L, 1.5, rng, lo=2, hi=20)))
    fer = norm01(spec(L, 0.9, rng, lo=20, hi=120))
    fer = np.clip((fer - 0.86) * 9.0, 0, 1) * (0.4 + 0.6 * (f > 0.6))
    col = mix(col, srgb((150, 92, 58)), fer * 0.55)
    col = col * shade[..., None]
    fr = (x < 22) | (x > L - 22)
    col = np.where(fr[..., None], col * 0.86, col)
    return np.clip(col, 0, 1)


def lona(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    st = (np.floor(x / (L / 8)) % 2).astype(np.float64)
    col = mix(srgb((222, 212, 190)), srgb((176, 64, 48)), st)
    weave = (np.sin(x * 1.6) * np.sin(y * 1.6)) * 0.03
    col = col * (1 + weave[..., None] + spec(L, 2.2, rng, lo=1, hi=8)[..., None] * 0.06)
    return np.clip(col, 0, 1)


def aluminio(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    m = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    col = mix(np.array([0.66, 0.67, 0.68]), np.array([0.80, 0.81, 0.82]), m)
    pw, ph = L / 4, L / 2
    seam = ((x % pw) < 2) | ((y % ph) < 2)
    col = np.where(seam[..., None], col * 0.72, col)
    riv = ((((x % pw) - 6) ** 2 < 2) & ((y % 16) < 3)) | ((((y % ph) - 6) ** 2 < 2) & ((x % 16) < 3))
    col = np.where(riv[..., None], col * 0.8, col)
    dirt = norm01(spec(L, 2.5, rng, lo=1, hi=6))
    col = mix(col, srgb((150, 120, 90)), np.clip((dirt - 0.55) * 2, 0, 0.6))
    return np.clip(col, 0, 1)


def sacos(rng):
    """sacos de areia empilhados (4 fiadas de 2 sacos, desencontradas): almofada com dobra nas pontas, juntas escuras"""
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    rows = 4
    rh = L / rows
    r = np.floor(y / rh)
    bw = L / 2
    xo = x + (r % 2) * bw * 0.5 + np.sin(r * 2.1) * 9
    c = np.floor(xo / bw)
    fx = (xo - c * bw) / bw
    fy = (y - r * rh) / rh
    ux = np.abs(2 * fx - 1)
    uy = np.abs(2 * fy - 1)
    d = (ux * 0.97) ** 4.5 + (uy * 0.95) ** 3.0
    dentro = np.clip((1.0 - d) * 9.0, 0, 1)
    alt = np.clip(1.0 - d, 0, 1) ** 0.45
    # luz de cima/esquerda pela derivada da altura
    gy_, gx_ = np.gradient(alt)
    luz = np.clip(0.8 + (gy_ * 22.0) + (gx_ * 6.0), 0.5, 1.2)
    idb = ((r * 7 + c * 13) % 17) / 17.0
    base = mix(srgb((158, 138, 98)), srgb((190, 170, 126)), idb * 0.8 + 0.1)
    m = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    base = base * (0.9 + 0.18 * m)[..., None]
    trama = (np.sin(x * 2.4) * np.sin(y * 2.4)) * 0.035 + spec(L, 0.2, rng, lo=60) * 0.05
    # dobras/rugas nas pontas (amarração)
    rug = np.clip((ux - 0.72) / 0.28, 0, 1) * (0.5 + 0.5 * np.sin(fy * 38 + c * 3.0))
    col = base * (luz * (1 + trama) - rug * 0.18)[..., None]
    junta = srgb((62, 54, 40))
    col = mix(junta, col, dentro)
    return np.clip(col, 0, 1)


def terra_piso(rng):
    t = terra(rng, L)
    return t


def faixa(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    st = (np.floor((x + y) / (L / 8)) % 2).astype(np.float64)
    col = mix(srgb((222, 178, 38)), srgb((30, 30, 30)), st)
    col = col * (1 + spec(L, 2.0, rng, lo=1, hi=12)[..., None] * 0.08)
    return np.clip(col, 0, 1)


def heli(rng):
    col = concreto(rng) * 0.9
    img = Image.new('L', (L, L), 0)
    d = ImageDraw.Draw(img)
    d.ellipse([40, 40, L - 40, L - 40], outline=255, width=18)
    d.rectangle([170, 130, 205, 382], fill=255)
    d.rectangle([307, 130, 342, 382], fill=255)
    d.rectangle([205, 238, 307, 274], fill=255)
    m = np.asarray(img, dtype=np.float64) / 255.0
    worn = norm01(spec(L, 1.6, rng, lo=4, hi=60))
    col = mix(col, np.array([0.92, 0.9, 0.86]), m * np.clip(worn * 1.5, 0.4, 1))
    return np.clip(col, 0, 1)


def grade(rng):
    """alambrado (com transparência)"""
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    p = L / 10
    a = ((x + y) % p)
    b = ((x - y) % p)
    wire = (np.minimum(a, p - a) < 2.2) | (np.minimum(b, p - b) < 2.2)
    col = np.ones((L, L, 3)) * np.array([0.62, 0.64, 0.64])
    col = col * (0.85 + 0.15 * norm01(spec(L, 1.0, rng, lo=10)))[..., None]
    return np.clip(col, 0, 1), wire.astype(np.float64)


def madeira_escura(rng):
    return pranchas(rng, False, ((78, 56, 40), (104, 76, 54)), 3, 0.01)


def pedra(rng):
    f1, f2, idv = voronoi(L, (5, 7), rng, 0.8, aspect=1.4)
    tint = (idv * 2654435761 % 1000) / 1000.0
    col = mix(srgb((150, 116, 86)), srgb((198, 162, 124)), tint)
    col = col * (1 + spec(L, 0.8, rng, lo=20)[..., None] * 0.08)
    mort = np.clip(1 - (f2 - f1) / 0.09, 0, 1)
    col = mix(col, srgb((120, 104, 88)), mort * 0.85)
    return np.clip(col, 0, 1)


def placas():
    """letreiros (8 faixas de 64 px de altura; u = largura do letreiro, v = faixa)"""
    nomes = [('POSTO MIRAGEM', (200, 40, 36), (250, 240, 220)), ('HOTEL POEIRA', (40, 60, 90), (240, 220, 160)),
             ('MERCADO', (60, 100, 60), (245, 240, 220)), ('BANCO', (30, 30, 30), (220, 190, 110)),
             ('PREFEITURA', (110, 70, 40), (245, 235, 210)), ('MOTEL', (180, 60, 120), (250, 230, 120)),
             ('LANCHONETE', (40, 110, 140), (250, 245, 230)), ('ESTAÇÃO RUBRO', (40, 40, 40), (240, 230, 210))]
    img = Image.new('RGB', (L, L), (0, 0, 0))
    d = ImageDraw.Draw(img)
    for i, (t, bg, fg) in enumerate(nomes):
        y0 = i * 64
        d.rectangle([0, y0, L, y0 + 63], fill=bg)
        d.rectangle([4, y0 + 4, L - 5, y0 + 59], outline=fg, width=3)
        fs = 44
        while True:
            f = ImageFont.truetype(FONTE, fs)
            w = d.textlength(t, font=f)
            if w < L - 40 or fs < 16:
                break
            fs -= 2
        d.text(((L - w) / 2, y0 + 32), t, fill=fg, font=f, anchor='lm')
    a = np.asarray(img, dtype=np.float64) / 255.0
    rng = np.random.default_rng(3)
    worn = norm01(spec(L, 1.8, rng, lo=2, hi=40))
    a = a * (0.82 + 0.18 * worn[..., None])
    return np.clip(a, 0, 1)


def placa_vila():
    """placa da entrada / outdoors (CANION RUBRO, VILA POEIRA, BASE ESCORPIAO...) — 8 faixas"""
    nomes = [('VILA POEIRA', (120, 80, 50), (250, 236, 200)), ('BASE ESCORPIÃO', (60, 70, 50), (230, 220, 160)),
             ('MINA DO CORVO', (70, 50, 40), (240, 210, 160)), ('CEMITÉRIO DE AVIÕES', (90, 90, 96), (240, 240, 230)),
             ('OÁSIS', (40, 110, 90), (250, 245, 220)), ('FAZENDA SECA', (120, 90, 40), (250, 240, 210)),
             ('OBSERVATÓRIO', (30, 40, 70), (230, 230, 250)), ('CÂNION RUBRO', (150, 50, 30), (250, 230, 190))]
    img = Image.new('RGB', (L, L), (0, 0, 0))
    d = ImageDraw.Draw(img)
    for i, (t, bg, fg) in enumerate(nomes):
        y0 = i * 64
        d.rectangle([0, y0, L, y0 + 63], fill=bg)
        fs = 40
        while True:
            f = ImageFont.truetype(FONTE, fs)
            w = d.textlength(t, font=f)
            if w < L - 30 or fs < 14:
                break
            fs -= 2
        d.text(((L - w) / 2, y0 + 32), t, fill=fg, font=f, anchor='lm')
    a = np.asarray(img, dtype=np.float64) / 255.0
    rng = np.random.default_rng(4)
    worn = norm01(spec(L, 1.8, rng, lo=2, hi=40))
    a = a * (0.8 + 0.2 * worn[..., None])
    return np.clip(a, 0, 1)


# ---------------------------------------------------------------- letreiros novos (8 faixas de 64 px)
def letreiros():
    img = Image.new('RGB', (L, L), (0, 0, 0))
    d = ImageDraw.Draw(img)

    def caixa(y0, bg, fg=None, borda=3):
        d.rectangle([0, y0, L, y0 + 63], fill=bg)
        if fg:
            d.rectangle([4, y0 + 4, L - 5, y0 + 59], outline=fg, width=borda)

    def texto(t, y0, fg, fs=44, x0=0, x1=L):
        while True:
            f = ImageFont.truetype(FONTE, fs)
            w = d.textlength(t, font=f)
            if w < (x1 - x0) - 30 or fs < 12:
                break
            fs -= 2
        d.text(((x0 + x1 - w) / 2, y0 + 32), t, fill=fg, font=f, anchor='lm')
    # 0 OFICINA
    caixa(0, (28, 70, 130), (240, 240, 235))
    texto('OFICINA MECÂNICA', 0, (250, 250, 245))
    # 1 MOTEL (letreiro alto: vermelho com borda amarela)
    caixa(64, (170, 30, 40), (250, 210, 70), 4)
    texto('MOTEL ESTRELA', 64, (255, 236, 150))
    # 2: números 1..16 (placas 64 x 32: 1..8 em cima, 9..16 embaixo)
    f = ImageFont.truetype(FONTE, 26)
    for i in range(16):
        r, c = divmod(i, 8)
        x0 = c * 64
        y0 = 128 + r * 32
        d.rectangle([x0 + 1, y0 + 1, x0 + 62, y0 + 30], fill=(236, 230, 214))
        d.rectangle([x0 + 3, y0 + 3, x0 + 60, y0 + 28], outline=(60, 50, 40), width=2)
        t = '%d' % (i + 1)
        d.text((x0 + 32, y0 + 16.5), t, fill=(40, 34, 30), font=f, anchor='mm')
    # 3: loja da vila (letreiro antigo pintado)
    caixa(192, (226, 208, 164), (120, 44, 32), 4)
    texto('EMPÓRIO  POEIRA', 192 - 4, (150, 38, 28), 31)
    f3 = ImageFont.truetype(FONTE, 12)
    d.text((L / 2, 192 + 50), 'SECOS  ·  MOLHADOS  ·  FERRAGENS', fill=(70, 52, 36), font=f3, anchor='mm')
    # 4 VAGAS (luminoso)
    caixa(256, (20, 20, 24), (90, 90, 96))
    texto('VAGAS  ·  TV  ·  AR', 256, (255, 90, 80), 40)
    # 5 DEPÓSITO (estêncil em chapa clara)
    caixa(320, (214, 206, 186), (60, 56, 50))
    texto('DEPÓSITO', 320, (54, 50, 46))
    # 6 PERIGO INFLAMÁVEL
    caixa(384, (232, 186, 40), (30, 30, 30), 5)
    texto('PERIGO  INFLAMÁVEL', 384, (170, 24, 20))
    # 7 preços do posto (painel escuro com números vermelhos)
    caixa(448, (24, 26, 30), (180, 180, 180))
    f2 = ImageFont.truetype(FONTE, 30)
    for k, (nm, pr) in enumerate((('GASOLINA', '6,49'), ('ETANOL', '4,59'), ('DIESEL', '6,19'))):
        x0 = 14 + k * 166
        d.text((x0, 448 + 22), nm, fill=(235, 235, 230), font=ImageFont.truetype(FONTE, 18), anchor='lm')
        d.text((x0, 448 + 46), pr, fill=(255, 70, 50), font=f2, anchor='lm')
    a = np.asarray(img, dtype=np.float64) / 255.0
    rng = np.random.default_rng(5)
    worn = norm01(spec(L, 1.8, rng, lo=2, hi=40))
    a = a * (0.85 + 0.15 * worn[..., None])
    return np.clip(a, 0, 1)


def tecido(rng):
    m = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    weave = (np.sin(x * 1.3) * np.sin(y * 1.3)) * 0.05
    col = mix(np.full(3, 0.75), np.full(3, 0.9), m) * (1 + weave)[..., None]
    return np.clip(col, 0, 1)


def palmeira(rng):
    """casca do tronco da palmeira (u em volta, v para cima)"""
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    rows = 16
    fy = (y % (L / rows)) / (L / rows)
    m = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    col = mix(srgb((96, 78, 58)), srgb((138, 116, 88)), m)
    col = col * (0.6 + 0.4 * np.clip(fy * 1.5, 0, 1))[..., None]
    col = col * (1 + spec((L, L), 1.0, rng, lo=4, hi=100, aspect=(0.1, 1.0))[..., None] * 0.08)
    return np.clip(col, 0, 1)


def folha(rng):
    """folha da palmeira / planta (alfa): placa com folíolos"""
    img = Image.new('RGBA', (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = L / 2
    for i in range(46):
        t = i / 46
        y = 20 + t * (L - 40)
        ln = (L * 0.46) * math.sin(math.pi * (0.15 + t * 0.85)) ** 0.7
        for s in (-1, 1):
            x2 = cx + s * ln
            y2 = y + ln * 0.35
            g = int(90 + 60 * rng.random())
            d.line([cx, y, x2, y2], fill=(40 + int(30 * rng.random()), g, 30, 255), width=5)
    d.line([cx, 10, cx, L - 10], fill=(110, 100, 50, 255), width=7)
    a = np.asarray(img, dtype=np.float64) / 255.0
    return a[..., :3], a[..., 3]


def cacto(rng):
    """pele do cacto (u em volta, v para cima): gomos verticais com espinhos"""
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    n = 12
    f = (x % (L / n)) / (L / n)
    rib = np.cos((f - 0.5) * np.pi) ** 0.6
    m = norm01(spec(L, 2.0, rng, lo=1, hi=8))
    col = mix(srgb((70, 104, 58)), srgb((104, 136, 76)), m) * (0.6 + 0.4 * rib)[..., None]
    sp = ((np.abs(f - 0.5) < 0.06) & ((y % 18) < 3)).astype(np.float64)
    col = mix(col, srgb((230, 220, 180)), sp * 0.8)
    return np.clip(col, 0, 1)


def detalhes(rng):
    """atlas de detalhes (regiões fixas, usadas com uvr): carga, contêiner, bomba, carro, avião, avisos, rodas
    px (x0, y0, x1, y1) em 512:  contêiner portas (0,0,128,128) | bomba (128,0,192,128) | carro frente (192,0,320,32)
    carro trás (192,32,320,64) | roda carro (192,64,256,128) | roda trator (256,64,320,128) | ar-cond. (320,0,384,64)
    inflamável (384,0,448,64) | alta tensão (448,0,512,64) | veneziana (320,64,384,128) | painel (384,64,512,128)
    janelas avião (0,128,512,160) | matrícula (0,160,256,192) | cabine avião (256,160,512,192)
    outdoor 1 (0,192,256,256) | outdoor 2 (256,192,512,256) | caixote (0,256,128,384) | caixote 2 (128,256,256,384)
    palete papelão (256,256,384,384) | palete 2 (384,256,512,384) | caixa papelão (0,384,128,512)
    caixa militar (128,384,256,512) | caixa munição (256,384,384,512) | caixa branca (384,384,512,512)"""
    S = 4                                   # desenha em 2048 e reduz (bordas lisas)
    img = Image.new('RGB', (L * S, L * S), (128, 128, 128))
    d = ImageDraw.Draw(img)

    def R(x0, y0, x1, y1):
        return [x0 * S, y0 * S, x1 * S - 1, y1 * S - 1]

    def fonte(px):
        return ImageFont.truetype(FONTE, max(6, int(px * S)))

    def texto(t, cx, cy, px, cor, anchor='mm', larg=None):
        f = fonte(px)
        if larg is not None:
            while d.textlength(t, font=f) > larg * S and px > 3:
                px -= 0.5
                f = fonte(px)
        d.text((cx * S, cy * S), t, fill=cor, font=f, anchor=anchor)

    # ---------------- contêiner: duas portas com ondas, 4 barras de trava, dobradiças, placa
    x0, y0 = 0, 0
    d.rectangle(R(0, 0, 128, 128), fill=(214, 214, 208))
    for k in range(26):
        xx = 4 + k * 4.6
        d.rectangle(R(xx, 8, xx + 2.0, 120), fill=(188, 188, 182))
        d.rectangle(R(xx + 2.0, 8, xx + 2.8, 120), fill=(232, 232, 226))
    d.rectangle(R(0, 0, 128, 8), fill=(160, 160, 155))          # travessa de cima
    d.rectangle(R(0, 120, 128, 128), fill=(150, 150, 145))      # soleira
    d.rectangle(R(0, 0, 4, 128), fill=(150, 150, 145))
    d.rectangle(R(124, 0, 128, 128), fill=(150, 150, 145))
    d.rectangle(R(63, 8, 65, 120), fill=(70, 70, 68))           # fresta entre as portas
    for cx in (20, 44, 84, 108):                                 # barras de trava
        d.rectangle(R(cx - 1.4, 4, cx + 1.4, 124), fill=(120, 120, 116))
        d.rectangle(R(cx - 1.4, 4, cx - 0.6, 124), fill=(232, 232, 228))
        for yy in (6, 30, 92, 116):
            d.rectangle(R(cx - 3, yy - 2, cx + 3, yy + 2), fill=(96, 96, 92))
        d.rectangle(R(cx - 1.5, 56, cx + 6, 60), fill=(88, 88, 84))   # alavanca
    for yy in (14, 44, 84, 112):                                # dobradiças
        d.rectangle(R(0, yy - 3, 8, yy + 3), fill=(104, 104, 100))
        d.rectangle(R(120, yy - 3, 128, yy + 3), fill=(104, 104, 100))
    for (cx, cy) in ((2, 2), (126, 2), (2, 126), (126, 126)):
        d.rectangle(R(cx - 2, cy - 2, cx + 2, cy + 2), fill=(70, 70, 68))
    d.rectangle(R(68, 12, 104, 22), fill=(226, 226, 220))
    texto('DZRU 451206', 86, 17, 6.4, (30, 30, 30))
    d.rectangle(R(68, 24, 92, 28), fill=(40, 40, 40))
    d.rectangle(R(30, 98, 40, 104), fill=(190, 186, 170))       # placa CSC

    # ---------------- bomba de combustível (frente): faixa da marca, visor, bicos, base
    d.rectangle(R(128, 0, 192, 128), fill=(232, 232, 228))
    d.rectangle(R(128, 0, 192, 16), fill=(196, 36, 32))
    texto('MIRAGEM', 160, 8.5, 8, (255, 240, 220))
    d.rectangle(R(132, 20, 188, 50), fill=(40, 42, 46))
    d.rectangle(R(135, 23, 185, 33), fill=(20, 26, 22))
    texto('186,40', 160, 28.4, 7, (120, 240, 120))
    d.rectangle(R(135, 36, 185, 46), fill=(20, 26, 22))
    texto('6,49', 160, 41.4, 7, (250, 190, 70))
    d.rectangle(R(134, 54, 160, 62), fill=(220, 180, 40))
    texto('GASOLINA', 147, 58.3, 4.6, (30, 30, 30))
    d.rectangle(R(164, 54, 186, 62), fill=(40, 120, 60))
    texto('ETANOL', 175, 58.3, 4.6, (240, 240, 235))
    for cx, cor in ((144, (220, 180, 40)), (176, (40, 120, 60))):     # nichos dos bicos
        d.rectangle(R(cx - 10, 66, cx + 10, 96), fill=(64, 66, 70))
        d.rectangle(R(cx - 4, 70, cx + 4, 92), fill=cor)
        d.rectangle(R(cx - 2, 86, cx + 2, 100), fill=(30, 30, 30))
    d.rectangle(R(130, 100, 190, 104), fill=(190, 190, 186))
    for k in range(5):
        d.rectangle(R(134 + k * 11, 106, 141 + k * 11, 118), fill=(150, 150, 146))
    d.rectangle(R(128, 120, 192, 128), fill=(80, 80, 80))

    # ---------------- carro: frente (grade, faróis, para-choque) e traseira (lanternas, placa)
    d.rectangle(R(192, 0, 320, 64), fill=(222, 222, 218))
    d.rectangle(R(226, 6, 286, 22), fill=(34, 36, 38))           # grade
    for k in range(9):
        d.rectangle(R(228, 8 + k * 1.6, 284, 8.6 + k * 1.6), fill=(110, 112, 114))
    for cx in (208, 304):                                        # faróis
        d.ellipse(R(cx - 10, 5, cx + 10, 20), fill=(200, 200, 190))
        d.ellipse(R(cx - 6, 8, cx + 6, 17), fill=(250, 248, 230))
        d.rectangle(R(cx - 14, 6, cx - 11, 18) if cx < 256 else R(cx + 11, 6, cx + 14, 18), fill=(230, 150, 40))
    d.rectangle(R(194, 24, 318, 31), fill=(176, 178, 180))      # para-choque
    d.rectangle(R(194, 24, 318, 25.5), fill=(230, 232, 234))
    d.rectangle(R(240, 25, 272, 31), fill=(236, 236, 230))      # placa
    texto('DZR 1E47', 256, 28.3, 4.4, (30, 30, 30))
    for cx in (210, 302):                                        # lanternas
        d.rectangle(R(cx - 14, 38, cx + 14, 50), fill=(170, 30, 26))
        d.rectangle(R(cx - 14, 46, cx + 14, 50), fill=(230, 160, 50))
        d.rectangle(R(cx - 12, 39, cx + 12, 42), fill=(220, 80, 70))
    d.rectangle(R(238, 38, 274, 50), fill=(236, 236, 230))
    texto('DZR 1E47', 256, 44.3, 5.4, (30, 30, 30))
    d.rectangle(R(194, 54, 318, 62), fill=(60, 62, 64))
    d.rectangle(R(194, 54, 318, 55.5), fill=(140, 142, 144))
    d.ellipse(R(290, 58, 300, 63), fill=(20, 20, 20))           # escapamento

    # ---------------- rodas (disco: pneu, aro, cubo)
    def roda(cx, cy, r, aro, cravos=False):
        d.rectangle(R(cx - 32, cy - 32, cx + 32, cy + 32), fill=(24, 24, 24))
        if cravos:
            for k in range(20):
                a = k / 20 * 2 * math.pi
                pts = []
                for (da, rr) in ((-0.07, r), (0.07, r), (0.11, r + 3.2), (-0.03, r + 3.2)):
                    pts.append(((cx + math.cos(a + da) * rr) * S, (cy + math.sin(a + da) * rr) * S))
                d.polygon(pts, fill=(36, 36, 36))
        d.ellipse(R(cx - r, cy - r, cx + r, cy + r), fill=(30, 30, 30))
        d.ellipse(R(cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2), outline=(48, 48, 48), width=S)
        ra = r * aro
        d.ellipse(R(cx - ra, cy - ra, cx + ra, cy + ra), fill=(206, 206, 200))
        d.ellipse(R(cx - ra + 2, cy - ra + 2, cx + ra - 2, cy + ra - 2), fill=(176, 176, 170))
        for k in range(6):
            a = k / 6 * 2 * math.pi
            hx, hy = cx + math.cos(a) * ra * 0.55, cy + math.sin(a) * ra * 0.55
            d.ellipse(R(hx - ra * 0.15, hy - ra * 0.15, hx + ra * 0.15, hy + ra * 0.15), fill=(90, 90, 88))
        d.ellipse(R(cx - ra * 0.3, cy - ra * 0.3, cx + ra * 0.3, cy + ra * 0.3), fill=(210, 210, 204))
        d.ellipse(R(cx - ra * 0.12, cy - ra * 0.12, cx + ra * 0.12, cy + ra * 0.12), fill=(70, 70, 68))
    roda(224, 96, 31, 0.58)
    roda(288, 96, 27.5, 0.62, True)

    # ---------------- ar-condicionado (frente)
    d.rectangle(R(320, 0, 384, 64), fill=(222, 218, 206))
    d.ellipse(R(326, 8, 370, 52), fill=(60, 60, 58))
    for k in range(7):
        d.ellipse(R(328 + k * 3, 10 + k * 3, 368 - k * 3, 50 - k * 3), outline=(150, 150, 146), width=S)
    d.line([(348 * S, 10 * S), (348 * S, 50 * S)], fill=(150, 150, 146), width=S)
    d.line([(328 * S, 30 * S), (368 * S, 30 * S)], fill=(150, 150, 146), width=S)
    d.ellipse(R(345, 27, 351, 33), fill=(200, 200, 196))
    for k in range(9):
        d.rectangle(R(373, 6 + k * 6, 381, 8 + k * 6), fill=(150, 148, 140))
    d.rectangle(R(320, 58, 384, 64), fill=(170, 166, 156))

    # ---------------- avisos
    d.rectangle(R(384, 0, 448, 64), fill=(236, 234, 226))
    d.polygon([(416 * S, 4 * S), (446 * S, 32 * S), (416 * S, 60 * S), (386 * S, 32 * S)], fill=(200, 30, 28))
    d.polygon([(416 * S, 9 * S), (441 * S, 32 * S), (416 * S, 55 * S), (391 * S, 32 * S)], outline=(255, 255, 255), width=S)
    fl = []
    for k in range(40):
        t = k / 40 * 2 * math.pi
        fl.append(((416 + 8.5 * math.sin(t) * math.sin(t / 2)) * S, (31 - 13 * math.cos(t)) * S))
    d.polygon(fl, fill=(255, 255, 255))
    d.rectangle(R(405, 41, 427, 43), fill=(255, 255, 255))
    texto('3', 416, 49, 8, (255, 255, 255))
    d.rectangle(R(448, 0, 512, 64), fill=(236, 234, 226))
    d.polygon([(480 * S, 5 * S), (508 * S, 52 * S), (452 * S, 52 * S)], fill=(20, 20, 20))
    d.polygon([(480 * S, 11 * S), (502 * S, 49 * S), (458 * S, 49 * S)], fill=(250, 200, 30))
    d.polygon([(483 * S, 18 * S), (474 * S, 34 * S), (481 * S, 34 * S), (476 * S, 46 * S), (488 * S, 29 * S), (481 * S, 29 * S), (486 * S, 18 * S)], fill=(20, 20, 20))
    texto('PERIGO', 480, 58, 6, (180, 20, 20))

    # ---------------- veneziana de ventilação
    d.rectangle(R(320, 64, 384, 128), fill=(150, 152, 150))
    for k in range(11):
        yy = 68 + k * 5.4
        d.rectangle(R(324, yy, 380, yy + 3.2), fill=(70, 72, 72))
        d.rectangle(R(324, yy + 3.2, 380, yy + 4.4), fill=(200, 202, 198))
    d.rectangle(R(320, 64, 384, 66), fill=(110, 112, 110))
    d.rectangle(R(320, 126, 384, 128), fill=(110, 112, 110))

    # ---------------- painel elétrico / gerador
    d.rectangle(R(384, 64, 512, 128), fill=(160, 166, 160))
    d.rectangle(R(388, 68, 446, 124), fill=(176, 182, 176))
    d.rectangle(R(450, 68, 508, 124), fill=(176, 182, 176))
    for (cx, cy) in ((402, 84), (430, 84)):
        d.ellipse(R(cx - 9, cy - 9, cx + 9, cy + 9), fill=(30, 30, 30))
        d.ellipse(R(cx - 7, cy - 7, cx + 7, cy + 7), fill=(236, 236, 226))
        d.line([(cx * S, cy * S), ((cx + 5) * S, (cy - 4) * S)], fill=(200, 20, 20), width=S)
    for k in range(4):
        d.ellipse(R(394 + k * 12, 102, 400 + k * 12, 108), fill=[(200, 40, 30), (40, 160, 60), (230, 180, 30), (40, 40, 40)][k])
    d.rectangle(R(456, 74, 502, 92), fill=(250, 200, 30))
    d.polygon([(479 * S, 76 * S), (488 * S, 90 * S), (470 * S, 90 * S)], fill=(20, 20, 20))
    d.rectangle(R(500, 96, 504, 110), fill=(60, 60, 60))
    for k in range(5):
        d.rectangle(R(456, 98 + k * 4.4, 494, 99.6 + k * 4.4), fill=(120, 124, 120))

    # ---------------- avião: faixa de janelas, matrícula, para-brisa
    d.rectangle(R(0, 128, 512, 160), fill=(238, 238, 234))
    d.rectangle(R(0, 150, 512, 154), fill=(30, 70, 150))
    d.rectangle(R(0, 155, 512, 157), fill=(200, 40, 40))
    for k in range(24):
        cx = 10 + k * 20.8
        d.rounded_rectangle(R(cx - 4.5, 135, cx + 4.5, 146), radius=3 * S, fill=(40, 50, 62))
        d.rounded_rectangle(R(cx - 3, 136, cx + 1, 140), radius=1 * S, fill=(110, 130, 150))
    d.rectangle(R(0, 160, 256, 192), fill=(238, 238, 234))
    texto('PT-DZR', 128, 176.5, 22, (30, 40, 70))
    d.rectangle(R(256, 160, 512, 192), fill=(238, 238, 234))
    for k, (a, bq) in enumerate(((268, 340), (346, 418), (424, 496))):
        d.polygon([(a * S, 186 * S), (a * S + 8 * S, 166 * S), (bq * S - 8 * S, 166 * S), (bq * S, 186 * S)], fill=(36, 46, 58))
        d.polygon([(a * S + 10 * S, 182 * S), (a * S + 14 * S, 170 * S), (a * S + 30 * S, 170 * S), (a * S + 18 * S, 182 * S)], fill=(90, 110, 130))

    # ---------------- outdoors
    d.rectangle(R(0, 192, 256, 256), fill=(30, 110, 160))
    d.ellipse(R(150, 180, 290, 300), fill=(250, 200, 50))
    d.rectangle(R(0, 240, 256, 256), fill=(200, 150, 80))
    texto('ÁGUA GELADA', 82, 210, 17, (255, 255, 255))
    texto('PRÓXIMO POSTO 40 km', 82, 230, 8, (255, 240, 200))
    d.rectangle(R(208, 214, 226, 244), fill=(240, 240, 240))
    d.rectangle(R(212, 208, 222, 214), fill=(40, 120, 200))
    d.rectangle(R(256, 192, 512, 256), fill=(160, 30, 34))
    d.polygon([(256 * S, 256 * S), (330 * S, 214 * S), (390 * S, 256 * S)], fill=(120, 24, 26))
    texto('RÁDIO DUNA', 400, 212, 15, (255, 230, 120))
    texto('FM 98.7  ·  A VOZ DO DESERTO', 400, 236, 7.6, (255, 255, 255))
    d.ellipse(R(268, 200, 316, 248), fill=(255, 230, 120))
    d.ellipse(R(276, 208, 308, 240), fill=(160, 30, 34))
    d.ellipse(R(284, 216, 300, 232), fill=(255, 230, 120))

    # ---------------- carga: caixotes de madeira
    def caixote(x0, y0, base, esc, diag, txt):
        d.rectangle(R(x0, y0, x0 + 128, y0 + 128), fill=esc)
        for k in range(6):
            yy = y0 + 2 + k * 20.7
            c = tuple(int(v * (0.92 + 0.16 * ((k * 37) % 5) / 5)) for v in base)
            d.rectangle(R(x0 + 2, yy + 1, x0 + 126, yy + 19.7), fill=c)
            for g in range(3):
                gx = x0 + 10 + ((k * 53 + g * 41) % 100)
                d.line([(gx * S, (yy + 4) * S), ((gx + 18) * S, (yy + 5) * S)], fill=tuple(int(v * 0.85) for v in c), width=S)
        fr = tuple(int(v * 0.86) for v in base)
        d.rectangle(R(x0, y0, x0 + 128, y0 + 13), fill=fr)
        d.rectangle(R(x0, y0 + 115, x0 + 128, y0 + 128), fill=fr)
        d.rectangle(R(x0, y0, x0 + 13, y0 + 128), fill=fr)
        d.rectangle(R(x0 + 115, y0, x0 + 128, y0 + 128), fill=fr)
        if diag:
            d.line([((x0 + 10) * S, (y0 + 118) * S), ((x0 + 118) * S, (y0 + 10) * S)], fill=fr, width=12 * S)
        for (cx, cy) in ((x0 + 6, y0 + 6), (x0 + 122, y0 + 6), (x0 + 6, y0 + 122), (x0 + 122, y0 + 122), (x0 + 64, y0 + 6), (x0 + 64, y0 + 122)):
            d.ellipse(R(cx - 1.6, cy - 1.6, cx + 1.6, cy + 1.6), fill=(50, 44, 38))
        if txt:
            texto(txt, x0 + 64, y0 + 64 if not diag else y0 + 40, 15, (40, 34, 30), larg=90)
    caixote(0, 256, (176, 136, 92), (120, 92, 62), True, 'FRÁGIL')
    caixote(128, 256, (140, 108, 74), (96, 72, 50), False, 'DZ-07')

    # ---------------- carga: palete de caixas de papelão (lado), com filme
    def papelao(x0, y0, cols, rows, cores):
        d.rectangle(R(x0, y0, x0 + 128, y0 + 128), fill=(110, 84, 56))
        cw = 128 / cols
        rh = 128 / rows
        for r in range(rows):
            off = (r % 2) * cw * 0.5 if cols > 1 else 0
            for c in range(-1, cols + 1):
                bx0 = x0 + c * cw + off
                a = max(bx0 + 1, x0)
                bq = min(bx0 + cw - 1, x0 + 128)
                if bq <= a + 1:
                    continue
                cor = cores[(r * 3 + c * 7 + 9) % len(cores)]
                d.rectangle(R(a, y0 + r * rh + 1, bq, y0 + (r + 1) * rh - 1), fill=cor)
                fx = bx0 + cw * 0.5
                if x0 < fx < x0 + 128:
                    d.rectangle(R(fx - 3, y0 + r * rh + 1, fx + 3, y0 + r * rh + rh * 0.3), fill=tuple(int(v * 0.82) for v in cor))
                    if (r + c) % 3 == 0:
                        d.rectangle(R(fx - 10, y0 + r * rh + rh * 0.55, fx + 8, y0 + r * rh + rh * 0.8), fill=(236, 234, 226))
                        d.rectangle(R(fx - 8, y0 + r * rh + rh * 0.6, fx + 2, y0 + r * rh + rh * 0.64), fill=(40, 40, 40))
                    if (r + c) % 4 == 1:
                        texto('↑↑', fx + cw * 0.28, y0 + r * rh + rh * 0.68, 5, (60, 40, 30))
    papelao(256, 256, 3, 3, [(190, 150, 104), (176, 138, 94), (200, 160, 112), (184, 146, 100)])
    papelao(384, 256, 2, 2, [(200, 160, 112), (226, 222, 210), (186, 146, 100), (230, 226, 214)])

    # ---------------- caixas soltas
    d.rectangle(R(0, 384, 128, 512), fill=(192, 152, 106))     # caixa de papelão
    d.rectangle(R(56, 384, 72, 512), fill=(170, 134, 92))
    d.rectangle(R(12, 440, 52, 470), fill=(236, 232, 222))
    for k in range(4):
        d.rectangle(R(16, 446 + k * 5.5, 46 - k * 6, 448 + k * 5.5), fill=(60, 60, 60))
    texto('↑ ↑', 96, 412, 12, (70, 50, 36))
    d.rectangle(R(128, 384, 256, 512), fill=(84, 96, 62))      # caixa militar
    d.rectangle(R(128, 384, 256, 394), fill=(66, 76, 48))
    d.rectangle(R(128, 502, 256, 512), fill=(66, 76, 48))
    for cx in (150, 234):
        d.rectangle(R(cx - 6, 396, cx + 6, 500), fill=(72, 82, 52))
    texto('EB-0457', 192, 430, 12, (230, 220, 160))
    texto('MATERIAL', 192, 458, 9, (230, 220, 160))
    texto('MILITAR', 192, 478, 9, (230, 220, 160))
    d.rectangle(R(256, 384, 384, 512), fill=(72, 80, 52))      # munição
    d.rectangle(R(260, 420, 380, 476), fill=(62, 70, 44))
    d.rectangle(R(306, 388, 334, 400), fill=(40, 40, 38))
    texto('7,62 mm', 320, 436, 11, (240, 220, 120))
    texto('1200 CART.', 320, 460, 8, (240, 220, 120))
    d.rectangle(R(384, 384, 512, 512), fill=(232, 230, 222))   # caixa branca (medicamentos)
    d.rectangle(R(384, 384, 512, 396), fill=(210, 206, 196))
    d.rectangle(R(436, 418, 460, 478), fill=(200, 30, 30))
    d.rectangle(R(418, 436, 478, 460), fill=(200, 30, 30))
    texto('SUPRIMENTOS', 448, 494, 9, (60, 60, 60))

    a = np.asarray(img.resize((L, L), Image.LANCZOS), dtype=np.float64) / 255.0
    # desgaste: grão fino + manchas leves de poeira
    g = spec(L, 0.4, rng, lo=40) * 0.025
    m = norm01(spec(L, 2.0, rng, lo=2, hi=30))
    a = a * (1 + g[..., None]) * (0.9 + 0.1 * m[..., None])
    return np.clip(a, 0, 1)


CAMADAS = [  # nome, função (ordem = número da camada na Texture2DArray; 0 = branco)
    ('branco', branco), ('adobe', adobe), ('reboco', reboco), ('tijolo', tijolo),
    ('madeira', lambda r: pranchas(r, True)), ('piso_madeira', lambda r: pranchas(r, False, ((140, 100, 66), (176, 132, 90)), 8, 0.03)),
    ('zinco', zinco), ('ferrugem', ferrugem), ('concreto', concreto), ('bloco', bloco), ('ceramica', ceramica),
    ('ladrilho', ladrilho), ('telha', telha), ('asfalto', asfalto), ('estrada', estrada), ('cascalho', cascalho),
    ('veneziana', veneziana), ('placas', lambda r: placas()), ('placas2', lambda r: placa_vila()), ('lona', lona),
    ('aluminio', aluminio), ('sacos', sacos), ('terra_piso', terra_piso), ('faixa', faixa), ('heli', heli),
    ('madeira_escura', madeira_escura), ('pedra', pedra), ('tecido', tecido), ('palmeira', palmeira), ('cacto', cacto),
    ('porta', porta), ('chapa', chapa), ('portao', portao), ('letreiros', lambda r: letreiros()), ('palha', palha),
    ('detalhes', detalhes),
]
RECORTE = [('grade', grade), ('folha', folha), ('caixilho', caixilho)]


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(CAM, exist_ok=True)
    rng = np.random.default_rng(2024)
    for nome, fn, S in [('chao_areia', areia, 1024), ('chao_seco', chao_seco, 1024), ('chao_rocha', rocha, 1024),
                        ('chao_barro', barro, 1024), ('chao_terra', terra, 1024)]:
        salva(nome, fn(rng, S))
        print('terreno', nome)
    salva('chao_camadas', camadas())
    for i, (nome, fn) in enumerate(CAMADAS):
        salva('predios_%02d_%s' % (i, nome), fn(np.random.default_rng(100 + i)), pasta=CAM)
    for i, (nome, fn) in enumerate(RECORTE):
        c, a = fn(np.random.default_rng(300 + i))
        salva('recorte_%02d_%s' % (i, nome), c, a, pasta=CAM)
    salva('porta', porta(np.random.default_rng(9)))
    print('camadas', len(CAMADAS), 'recorte', len(RECORTE))


if __name__ == '__main__':
    main()
