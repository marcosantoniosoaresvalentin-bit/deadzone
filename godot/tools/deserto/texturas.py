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


def zinco(rng):
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    per = L / 13.0
    ph = 2 * np.pi * x / per
    shade = 0.78 + 0.22 * np.cos(ph)
    m = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    col = mix(srgb((150, 156, 158)), srgb((186, 190, 190)), m) * shade[..., None]
    # ferrugem: manchas + escorridos verticais
    rust = norm01(spec(L, 2.3, rng, lo=1, hi=8))
    streak = norm01(spec((L, L), 1.4, rng, lo=2, hi=60, aspect=(1.0, 0.05)))
    rm = np.clip((rust - 0.55) * 3, 0, 1) + np.clip((streak - 0.7) * 2.5, 0, 1) * 0.6
    rc = mix(srgb((122, 62, 32)), srgb((170, 98, 52)), norm01(spec(L, 1.0, rng, lo=10)))
    col = mix(col, rc * shade[..., None], np.clip(rm, 0, 0.9))
    # emenda das chapas (embaixo) e parafusos
    seam = (y % L) < 5
    col = np.where(seam[..., None], col * 0.6, col)
    return np.clip(col, 0, 1)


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
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    n = 14
    f = (y % (L / n)) / (L / n)
    shade = 0.55 + 0.45 * np.clip(f * 1.4, 0, 1)
    paint = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    col = mix(srgb((60, 96, 104)), srgb((84, 128, 132)), paint) * shade[..., None]
    wood = pranchas(rng, False, ((120, 96, 70), (150, 120, 90)), 14, 0.0)
    col = mix(col, wood, np.clip((paint - 0.75) * 3, 0, 1))
    fr = (x < 22) | (x > L - 22)
    col = np.where(fr[..., None], col * 0.8, col)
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
    y, x = np.mgrid[0:L, 0:L].astype(np.float64)
    rows = 4
    rh = L / rows
    r = np.floor(y / rh)
    xo = x + (r % 2) * L / 4
    fx = (xo % (L / 2)) / (L / 2)
    fy = (y - r * rh) / rh
    puff = np.sin(fx * np.pi) ** 0.5 * np.sin(fy * np.pi) ** 0.6
    m = norm01(spec(L, 2.0, rng, lo=1, hi=10))
    col = mix(srgb((150, 136, 100)), srgb((186, 170, 128)), m) * (0.55 + 0.45 * puff)[..., None]
    weave = (np.sin(x * 2.2) * np.sin(y * 2.2)) * 0.04
    col = col * (1 + weave[..., None])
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


CAMADAS = [  # nome, função (ordem = número da camada na Texture2DArray; 0 = branco)
    ('branco', branco), ('adobe', adobe), ('reboco', reboco), ('tijolo', tijolo),
    ('madeira', lambda r: pranchas(r, True)), ('piso_madeira', lambda r: pranchas(r, False, ((140, 100, 66), (176, 132, 90)), 8, 0.03)),
    ('zinco', zinco), ('ferrugem', ferrugem), ('concreto', concreto), ('bloco', bloco), ('ceramica', ceramica),
    ('ladrilho', ladrilho), ('telha', telha), ('asfalto', asfalto), ('estrada', estrada), ('cascalho', cascalho),
    ('veneziana', veneziana), ('placas', lambda r: placas()), ('placas2', lambda r: placa_vila()), ('lona', lona),
    ('aluminio', aluminio), ('sacos', sacos), ('terra_piso', terra_piso), ('faixa', faixa), ('heli', heli),
    ('madeira_escura', madeira_escura), ('pedra', pedra), ('tecido', tecido), ('palmeira', palmeira), ('cacto', cacto),
    ('porta', porta),
]
RECORTE = [('grade', grade), ('folha', folha)]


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
