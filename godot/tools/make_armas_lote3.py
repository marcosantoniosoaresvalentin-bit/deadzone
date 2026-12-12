#!/usr/bin/env python3
"""Estampas das skins raras de arma do lote 3 (scripts/gun_skin.gd, "pinta"."tex"), feitas do zero em código.

Cada estampa é um quadrado 512 x 512 que repete sem emenda (as peças da arma recebem a estampa projetada pelo lado,
assets/weapons/skins/arma_skin.gdshaderinc): RGB = cor, A = quanto pinta (0 = aparece a cor da peça na skin).
Desenhos geométricos, de tinta e de materiais (nada de bichos, profissões nem floresta).

uso: python3 tools/make_armas_lote3.py [nome ...]      (sem nome: todas; saída em assets/weapons/skins/estampa_<nome>.png)
"""
import os
import sys

import numpy as np
from PIL import Image

N = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "weapons", "skins")
YY, XX = np.mgrid[0:N, 0:N].astype(np.float64)


# ---------------------------------------------------------------- ajudantes
def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def fbm(seed, fmin=2.0, fmax=64.0, beta=2.0, n=N):
    """ruído que repete (espectro com fase aleatória): média 0, desvio 1"""
    rng = np.random.default_rng(seed)
    k = np.fft.fftfreq(n) * n
    kk = np.sqrt(k[None, :] ** 2 + k[:, None] ** 2)
    amp = np.where((kk >= fmin) & (kk <= fmax), np.maximum(kk, 1e-6) ** (-beta / 2.0), 0.0)
    f = np.fft.ifft2(amp * np.exp(2j * np.pi * rng.random((n, n)))).real
    return (f - f.mean()) / (f.std() + 1e-9)


def wrap(d, n=N):
    return (d + n / 2.0) % n - n / 2.0


class Tela:
    """tela que repete: cor + cobertura, com carimbos que passam da borda e voltam do outro lado"""

    def __init__(self, cor=(0, 0, 0), alfa=0.0):
        self.c = np.zeros((N, N, 3)) + np.array(cor, dtype=np.float64)
        self.a = np.zeros((N, N)) + alfa

    def stamp(self, cx, cy, half, cov_fn, cor, k=1.0):
        x0, x1 = int(np.floor(cx - half)), int(np.ceil(cx + half)) + 1
        y0, y1 = int(np.floor(cy - half)), int(np.ceil(cy + half)) + 1
        xs = np.arange(x0, x1)
        ys = np.arange(y0, y1)
        dx = xs[None, :] + 0.5 - cx
        dy = ys[:, None] + 0.5 - cy
        cov = np.clip(cov_fn(dx, dy), 0.0, 1.0) * k
        if not np.any(cov > 0):
            return
        ix = np.ix_(ys % N, xs % N)
        cor = np.asarray(cor, dtype=np.float64)
        if cor.ndim == 1:
            cor = cor[None, None, :]
        self.c[ix] = self.c[ix] * (1.0 - cov[..., None]) + cor * cov[..., None]
        self.a[ix] = self.a[ix] * (1.0 - cov) + cov

    def full(self, cor, cov):
        cov = np.clip(cov, 0.0, 1.0)
        cor = np.asarray(cor, dtype=np.float64)
        if cor.ndim == 1:
            cor = cor[None, None, :]
        self.c = self.c * (1.0 - cov[..., None]) + cor * cov[..., None]
        self.a = self.a * (1.0 - cov) + cov

    def img(self):
        out = np.dstack([np.clip(self.c, 0, 1), np.clip(self.a, 0, 1)])
        return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGBA")


def poly_sdf(dx, dy, pts):
    """distância (px, negativa dentro) a um polígono convexo (pontos com (b - a) x (c - a) > 0)"""
    d = np.full(np.broadcast(dx, dy).shape, -1e9)
    m = len(pts)
    for i in range(m):
        ax, ay = pts[i]
        bx, by = pts[(i + 1) % m]
        ex, ey = bx - ax, by - ay
        L = np.hypot(ex, ey) + 1e-9
        # normal para fora: (ey, -ex), com os pontos na ordem em que o produto vetorial (b - a) x (c - a) é positivo
        nx, ny = ey / L, -ex / L
        d = np.maximum(d, (dx - ax) * nx + (dy - ay) * ny)
    return d


def convex(rng, r, m):
    ang = np.sort(rng.uniform(0, 2 * np.pi, m))
    rr = r * rng.uniform(0.65, 1.0, m)
    pts = [(np.cos(a) * q, np.sin(a) * q) for a, q in zip(ang, rr)]
    # garante convexo: casco convexo simples (Andrew)
    pts = sorted(pts)

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lo, hi = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(hi) >= 2 and cross(hi[-2], hi[-1], p) <= 0:
            hi.pop()
        hi.append(p)
    return lo[:-1] + hi[:-1]


def seg_dist(dx, dy, ax, ay, bx, by):
    ex, ey = bx - ax, by - ay
    t = np.clip(((dx - ax) * ex + (dy - ay) * ey) / (ex * ex + ey * ey + 1e-9), 0.0, 1.0)
    return np.hypot(dx - ax - t * ex, dy - ay - t * ey)


# ---------------------------------------------------------------- estampas
def azulejo():
    """azulejo de louça: estrela de oito pontas azul-cobalto no meio, anéis nos cantos que formam círculos com os
    vizinhos, losangos nas emendas e rejunte claro (2 x 2 azulejos)"""
    T = 256.0
    u = (XX % T) / T * 2.0 - 1.0 + 1.0 / T
    v = (YY % T) / T * 2.0 - 1.0 + 1.0 / T
    px = 2.0 / T                                     # um pixel em unidades do azulejo
    white = rgb("f2efe6")
    cob = rgb("1b3a8c")
    mid = rgb("4f78c4")
    pale = rgb("a9c1e8")
    t = Tela(white, 1.0)
    # leve variação do esmalte
    g = fbm(11, 3, 40)
    t.c *= (0.985 + 0.015 * g)[..., None]
    aa = lambda d: np.clip(0.5 - d / px, 0.0, 1.0)
    r = np.hypot(u, v)
    sq1 = np.maximum(np.abs(u), np.abs(v)) - 0.44
    sq2 = np.maximum(np.abs(u + v), np.abs(u - v)) / np.sqrt(2.0) - 0.44
    star = np.minimum(sq1, sq2)
    t.full(pale, aa(np.abs(star - 0.075) - 0.022))      # contorno fino em volta da estrela
    t.full(cob, aa(star))
    t.full(mid, aa(np.minimum(np.maximum(np.abs(u), np.abs(v)), np.maximum(np.abs(u + v), np.abs(u - v)) / np.sqrt(2)) - 0.36))
    t.full(cob, aa(np.minimum(np.maximum(np.abs(u), np.abs(v)), np.maximum(np.abs(u + v), np.abs(u - v)) / np.sqrt(2)) - 0.3))
    t.full(white, aa(r - 0.2))
    t.full(pale, aa(r - 0.13))
    t.full(cob, aa(r - 0.055))
    # cantos: anel largo + disco claro (vira um círculo inteiro com os 4 azulejos vizinhos)
    rc = np.hypot(1.0 - np.abs(u), 1.0 - np.abs(v))
    t.full(cob, aa(np.abs(rc - 0.36) - 0.05))
    t.full(pale, aa(np.abs(rc - 0.47) - 0.015))
    t.full(mid, aa(rc - 0.18))
    t.full(white, aa(rc - 0.08))
    # losangos no meio de cada emenda
    for du, dv in ((1.0, 0.0), (0.0, 1.0)):
        dd = np.abs(np.abs(u) - du) + np.abs(np.abs(v) - dv)
        t.full(cob, aa(dd - 0.16))
        t.full(pale, aa(dd - 0.07))
    # rejunte
    e = np.minimum(1.0 - np.abs(u), 1.0 - np.abs(v))
    t.full(rgb("d8d4c8"), aa(e - 0.012))
    return t


def grafite():
    """grafite de spray: bolhas de tinta com contorno preto, brilho, sombra, escorridos, névoa de spray e respingos"""
    rng = np.random.default_rng(7)
    t = Tela((0, 0, 0), 0.0)
    cores = [rgb(h) for h in ("ff3d8b", "22d3ee", "ffd60a", "a3e635", "9b5cff", "ff7a1a")]
    # névoa de spray (pontinhos) espalhada
    for _ in range(2400):
        cx, cy = rng.uniform(0, N, 2)
        c = cores[rng.integers(len(cores))]
        rr = rng.uniform(0.6, 1.6)
        t.stamp(cx, cy, 3, lambda dx, dy, rr=rr: rr - np.hypot(dx, dy) + 0.5, c, 0.55)
    # traços de assinatura (rabiscos soltos, sem letra) e setas, embaixo das bolhas
    for k in range(12):
        cx, cy = rng.uniform(0, N, 2)
        c = rgb("0b0b0f") if k % 3 else rgb("f4f4f4")
        L = rng.uniform(60, 110)
        f1, f2 = rng.uniform(0.05, 0.12), rng.uniform(0.15, 0.3)
        a1, a2 = rng.uniform(8, 16), rng.uniform(3, 7)
        ph1, ph2 = rng.uniform(0, 2 * np.pi, 2)
        xs = np.linspace(-L / 2, L / 2, 60)
        ys = a1 * np.sin(xs * f1 + ph1) + a2 * np.sin(xs * f2 + ph2)
        w = rng.uniform(1.8, 2.8)
        for i in range(len(xs) - 1):
            ax, ay, bx, by = xs[i], ys[i], xs[i + 1], ys[i + 1]
            mx, my = (ax + bx) / 2, (ay + by) / 2
            t.stamp(cx + mx, cy + my, 6, lambda dx, dy, ax=ax - mx, ay=ay - my, bx=bx - mx, by=by - my, w=w:
                    0.5 - (seg_dist(dx, dy, ax, ay, bx, by) - w), c)
    for k in range(6):
        cx, cy = rng.uniform(0, N, 2)
        c = cores[(k + 2) % len(cores)]
        a = rng.uniform(0, 2 * np.pi)
        L = rng.uniform(50, 80)
        bend = rng.uniform(-25, 25)
        ca, sa = np.cos(a), np.sin(a)
        P0 = np.array([-L / 2, 0.0])
        P1 = np.array([0.0, bend])
        P2 = np.array([L / 2, 0.0])
        pts = [P0 * (1 - u) ** 2 + 2 * P1 * (1 - u) * u + P2 * u * u for u in np.linspace(0, 1, 24)]
        pts = [(p[0] * ca - p[1] * sa, p[0] * sa + p[1] * ca) for p in pts]
        tip = pts[-1]
        dirx, diry = tip[0] - pts[-3][0], tip[1] - pts[-3][1]
        dl = np.hypot(dirx, diry) + 1e-9
        dirx, diry = dirx / dl, diry / dl
        head = [(tip[0] + dirx * 14, tip[1] + diry * 14), (tip[0] - diry * 11, tip[1] + dirx * 11),
                (tip[0] + diry * 11, tip[1] - dirx * 11)]
        hx, hy = head[0]; bx_, by_ = head[1]; qx, qy = head[2]
        if (bx_ - hx) * (qy - hy) - (by_ - hy) * (qx - hx) < 0:
            head = head[::-1]
        for wid, col in ((8.5, rgb("0b0b0f")), (5.0, c)):
            for i in range(len(pts) - 1):
                (ax, ay), (bx, by) = pts[i], pts[i + 1]
                t.stamp(cx + (ax + bx) / 2, cy + (ay + by) / 2, 12, lambda dx, dy, ax=(ax - bx) / 2, ay=(ay - by) / 2, wid=wid:
                        0.5 - (seg_dist(dx, dy, ax, ay, -ax, -ay) - wid), col)
            t.stamp(cx, cy, L / 2 + 30, lambda dx, dy, head=head, wid=wid: 0.5 - poly_sdf(dx, dy, head) + (wid - 5.0), col)
    bolhas = []
    centros = []
    while len(centros) < 9:
        p = rng.uniform(0, N, 2)
        if all(np.hypot(*wrap(p - q)) > 120 for q in centros):
            centros.append(p)
    for k, (cx, cy) in enumerate(centros):
        c = cores[k % len(cores)]
        circ = [(rng.uniform(-38, 38), rng.uniform(-24, 24), rng.uniform(24, 40)) for _ in range(rng.integers(3, 6))]
        bolhas.append((cx, cy, c, circ))
    for cx, cy, c, circ in bolhas:
        def field(dx, dy, circ=circ):
            s = np.zeros(np.broadcast(dx, dy).shape)
            for ox, oy, rr in circ:
                s += rr * rr / ((dx - ox) ** 2 + (dy - oy) ** 2 + 1.0)
            return s
        def sdf(dx, dy, field=field):
            f = field(dx, dy)
            return (1.0 - f) * 30.0            # ~distância em px perto da borda
        # escorridos (antes do contorno: saem de baixo da bolha)
        for _ in range(rng.integers(2, 5)):
            ox = rng.uniform(-40, 40)
            L = rng.uniform(55, 120)
            w = rng.uniform(3.0, 5.5)
            y0 = 14.0
            def drip(dx, dy, ox=ox, L=L, w=w, y0=y0):
                d = seg_dist(dx, dy, ox, y0, ox, y0 + L)
                ww = w * (1.0 - 0.35 * np.clip((dy - y0) / L, 0, 1))
                gota = np.hypot(dx - ox, dy - (y0 + L)) - w * 1.45
                return np.maximum(0.5 - (d - ww), 0.5 - gota)
            t.stamp(cx, cy, 130, drip, c * 0.92)
        t.stamp(cx + 8, cy + 8, 95, lambda dx, dy, sdf=sdf: 0.5 - (sdf(dx, dy) - 7.0), rgb("121018"), 0.85)  # sombra 3D
        t.stamp(cx, cy, 95, lambda dx, dy, sdf=sdf: 0.5 - (sdf(dx, dy) - 7.0), rgb("0b0b0f"))     # contorno
        # preenchimento com sombra embaixo e luz em cima
        def fill(dx, dy, sdf=sdf):
            return 0.5 - sdf(dx, dy)
        sh = lambda dx, dy: np.clip(0.5 + dy / 70.0, 0, 1)
        def colf(dx, dy, c=c):
            k = sh(dx, dy)[..., None]
            return c[None, None, :] * (1.15 - 0.45 * k)
        x0 = int(np.floor(cx - 95)); y0 = int(np.floor(cy - 95))
        xs = np.arange(x0, x0 + 191); ys = np.arange(y0, y0 + 191)
        dx = xs[None, :] + 0.5 - cx; dy = ys[:, None] + 0.5 - cy
        cov = np.clip(fill(dx, dy), 0, 1)
        col = np.clip(colf(dx, dy), 0, 1)
        ix = np.ix_(ys % N, xs % N)
        t.c[ix] = t.c[ix] * (1 - cov[..., None]) + col * cov[..., None]
        t.a[ix] = np.maximum(t.a[ix], cov)
        # brilho branco em cima à esquerda (meia-lua)
        hx, hy = circ[0][0] - circ[0][2] * 0.35, circ[0][1] - circ[0][2] * 0.45
        def hl(dx, dy, hx=hx, hy=hy, rr=circ[0][2]):
            a = rr * 0.42 - np.hypot(dx - hx, dy - hy)
            b = rr * 0.42 - np.hypot(dx - hx - 5, dy - hy - 5)
            return np.minimum(0.5 + a, 0.5 - b)
        t.stamp(cx, cy, 95, hl, rgb("ffffff"), 0.9)
    # respingos e brilhos de estrela
    for _ in range(90):
        cx, cy = rng.uniform(0, N, 2)
        c = cores[rng.integers(len(cores))] if rng.random() < 0.7 else rgb("ffffff")
        rr = rng.uniform(1.5, 4.5)
        t.stamp(cx, cy, 6, lambda dx, dy, rr=rr: rr - np.hypot(dx, dy) + 0.5, c)
    for _ in range(14):
        cx, cy = rng.uniform(0, N, 2)
        s = rng.uniform(6, 11)
        def star(dx, dy, s=s):
            a = np.maximum(np.abs(dx) * 4.0 / s, np.abs(dy))
            b = np.maximum(np.abs(dy) * 4.0 / s, np.abs(dx))
            return 0.5 - (np.minimum(a, b) - s * 0.3) * 0.6
        t.stamp(cx, cy, s + 2, star, rgb("ffffff"))
    return t


def art_deco():
    """art déco: leques em escama (fileiras desencontradas), raios e arcos dourados sobre preto e azul-noite"""
    W = 128.0                      # largura do leque
    H = 64.0                       # altura da fileira
    gold = rgb("d9b25c")
    t = Tela(rgb("0c0d12"), 1.0)
    # desenha de cima para baixo: cada fileira tampa a de cima
    for row in range(int(N / H) + 2):
        cy = row * H
        off = (W / 2.0) if row % 2 else 0.0
        for col in range(int(N / W) + 2):
            cx = col * W + off
            fundo = rgb("0f2f33") if (row + col) % 2 else rgb("0b0c10")
            def fan(dx, dy):
                r = np.hypot(dx, dy)
                return np.minimum(0.5 - (r - W / 2.0), 0.5 + (-dy))     # meio disco virado para cima
            t.stamp(cx, cy, W / 2 + 2, fan, fundo)
            def lines(dx, dy):
                r = np.hypot(dx, dy)
                inside = np.clip(0.5 - (r - W / 2.0), 0, 1) * np.clip(0.5 - dy, 0, 1)
                ring = np.zeros_like(r)
                for rr, ww in ((W / 2.0 - 2.5, 1.8), (W / 2.0 - 13.0, 1.2), (W / 2.0 - 20.0, 1.2), (W / 2.0 - 30.0, 1.6)):
                    ring = np.maximum(ring, np.clip(ww - np.abs(r - rr), 0, 1))
                ang = np.arctan2(-dy, dx)
                k = 11.0
                ray = np.clip(1.6 - np.abs(((ang / np.pi * k) % 1.0) - 0.5) * r * np.pi / k * 2.0, 0, 1) * (r < W / 2.0 - 30.0) * (r > 9.0)
                core = np.clip(0.5 - (r - 8.0), 0, 1)
                return np.maximum(np.maximum(ring, ray), core) * inside
            t.stamp(cx, cy, W / 2 + 2, lines, gold)
    return t


def tie_dye():
    """tie-dye em espiral: dois redemoinhos por quadro com as cores do arco-íris e vincos brancos"""
    pal = [rgb(h) for h in ("ff2e63", "ff8a00", "ffd400", "37d67a", "1fb6ff", "7a5cff", "e23fd1")]
    w1 = fbm(21, 2, 24) * 9.0
    w2 = fbm(22, 2, 24) * 9.0
    x = XX + w1
    y = YY + w2
    centros = [(128.0, 128.0), (384.0, 384.0), (384.0, 128.0), (128.0, 384.0)]
    best = np.full((N, N), 1e9)
    ang = np.zeros((N, N))
    rad = np.zeros((N, N))
    for i, (cx, cy) in enumerate(centros):
        dx = wrap(x - cx)
        dy = wrap(y - cy)
        r = np.hypot(dx, dy)
        m = r < best
        best = np.where(m, r, best)
        a = np.arctan2(dy, dx) * (1 if i < 2 else -1)
        ang = np.where(m, a, ang)
        rad = np.where(m, r, rad)
    s = ang / (2 * np.pi) * 3.0 + rad / 38.0 + fbm(23, 4, 60) * 0.08
    f = (s % 1.0) * len(pal)
    i0 = np.floor(f).astype(int) % len(pal)
    i1 = (i0 + 1) % len(pal)
    tt = ss(0.55, 1.0, f - np.floor(f))[..., None]
    P = np.array(pal)
    col = P[i0] * (1 - tt) + P[i1] * tt
    # vincos brancos onde o pano ficou dobrado (linhas de ruído fino) e miolo claro
    crease = np.clip(1.0 - np.abs(fbm(24, 10, 90)) * 3.2, 0, 1) ** 3 * 0.7
    col = col * (1 - crease[..., None]) + crease[..., None] * 0.98
    col = col * (1 - ss(14, 0, best)[..., None] * 0.8) + ss(14, 0, best)[..., None]
    t = Tela((0, 0, 0), 1.0)
    t.c = col
    return t


def circuito():
    """placa de circuito: trilhas cobreadas em 0/45/90 graus, ilhas, furos e chips, sobre verniz azul-petróleo escuro"""
    rng = np.random.default_rng(5)
    G = 16.0
    base = rgb("0b1d26")
    t = Tela(base, 1.0)
    t.c *= (0.9 + 0.1 * fbm(31, 2, 30) * 0.5 + 0.1)[..., None]
    cobre = rgb("e0a84a")
    occ = set()
    dirs = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
    n = int(N / G)
    tracks = []
    for _ in range(70):
        i, j = rng.integers(0, n, 2)
        if (i, j) in occ:
            continue
        d = rng.integers(0, 8)
        pts = [(i, j)]
        occ.add((i % n, j % n))
        for _s in range(rng.integers(3, 12)):
            if rng.random() < 0.3:
                d = (d + rng.choice([-1, 1])) % 8
            ni, nj = pts[-1][0] + dirs[d][0], pts[-1][1] + dirs[d][1]
            if (ni % n, nj % n) in occ:
                break
            pts.append((ni, nj))
            occ.add((ni % n, nj % n))
        if len(pts) >= 3:
            tracks.append(pts)
    for pts in tracks:
        for (a, b) in zip(pts[:-1], pts[1:]):
            ax, ay = a[0] * G + G / 2, a[1] * G + G / 2
            bx, by = b[0] * G + G / 2, b[1] * G + G / 2
            cx, cy = (ax + bx) / 2, (ay + by) / 2
            t.stamp(cx, cy, G + 4, lambda dx, dy, ax=ax - cx, ay=ay - cy, bx=bx - cx, by=by - cy:
                    0.5 - (seg_dist(dx, dy, ax, ay, bx, by) - 2.2), cobre)
        for (pi, pj) in (pts[0], pts[-1]):
            px, py = pi * G + G / 2, pj * G + G / 2
            t.stamp(px, py, 9, lambda dx, dy: 0.5 - (np.hypot(dx, dy) - 5.2), cobre)
            t.stamp(px, py, 9, lambda dx, dy: 0.5 - (np.hypot(dx, dy) - 2.0), rgb("05090c"))
    # chips: retângulos pretos com pernas
    for _ in range(5):
        cx, cy = rng.uniform(0, N, 2)
        w, h = rng.uniform(30, 60), rng.uniform(18, 34)
        def legs(dx, dy, w=w, h=h):
            m = (np.abs(dx) < w / 2 - 3) & (np.abs(dy) < h / 2 + 5) & ((np.abs(dx) % 7.0) < 3.5)
            return m.astype(float)
        t.stamp(cx, cy, max(w, h) / 2 + 8, legs, rgb("c9cdd2"))
        t.stamp(cx, cy, max(w, h) / 2 + 8, lambda dx, dy, w=w, h=h: 0.5 - (np.maximum(np.abs(dx) - w / 2, np.abs(dy) - h / 2)), rgb("15171b"))
        t.stamp(cx - w / 2 + 6, cy - h / 2 + 6, 5, lambda dx, dy: 0.5 - (np.hypot(dx, dy) - 2.0), rgb("3a3f47"))
    return t


def origami():
    """papel dobrado: triângulos com luz e sombra de cada dobra, do azul-noite ao turquesa, vincos claros"""
    rng = np.random.default_rng(9)
    n = 8
    G = N / n
    J = (rng.random((n, n, 2)) - 0.5) * G * 0.55
    P = np.zeros((n + 1, n + 1, 2))
    for i in range(n + 1):
        for j in range(n + 1):
            P[i, j] = (i * G + J[i % n, j % n, 0], j * G + J[i % n, j % n, 1])
    c0, c1, c2 = rgb("1e2a78"), rgb("2f7fd1"), rgb("43e0d0")
    lum = rng.uniform(0.72, 1.18, (n, n, 2))
    t = Tela(c0, 1.0)
    for i in range(n):
        for j in range(n):
            a, b, c, d = P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]
            tris = [(a, b, c), (a, c, d)] if (i + j) % 2 == 0 else [(a, b, d), (b, c, d)]
            for k, tri in enumerate(tris):
                cx = sum(p[0] for p in tri) / 3
                cy = sum(p[1] for p in tri) / 3
                # cor pela posição (gradiente em diagonal que repete) e luz da dobra
                g = 0.5 + 0.5 * np.sin(2 * np.pi * (cx + cy) / N)
                base = c0 * (1 - g) + c1 * g if g < 0.5 else c1 * (1 - g) + c2 * g
                col = np.clip(base * lum[i, j, k], 0, 1)
                pts = [(p[0] - cx, p[1] - cy) for p in tri]
                ax, ay = pts[0]; bx, by = pts[1]; qx, qy = pts[2]
                if (bx - ax) * (qy - ay) - (by - ay) * (qx - ax) < 0:
                    pts = pts[::-1]
                t.stamp(cx, cy, G * 1.2, lambda dx, dy, pts=pts: 0.5 - poly_sdf(dx, dy, pts) + 0.35, col)
                t.stamp(cx, cy, G * 1.2, lambda dx, dy, pts=pts: np.clip(1.0 - np.abs(poly_sdf(dx, dy, pts)), 0, 1) * 0.35,
                        rgb("e9f6ff"))
    return t


def confete():
    """confete: papeizinhos, bolinhas e serpentinas de festa (só onde tem confete; o resto é a cor da peça)"""
    rng = np.random.default_rng(3)
    t = Tela((0, 0, 0), 0.0)
    cores = [rgb(h) for h in ("ff4d8d", "ffd23f", "3ee0d0", "8bff5a", "ff8c2b", "a970ff", "ffffff", "4da3ff")]
    for _ in range(230):
        cx, cy = rng.uniform(0, N, 2)
        c = cores[rng.integers(len(cores))]
        k = rng.random()
        if k < 0.55:
            w, h = rng.uniform(13, 24), rng.uniform(6, 9)
            a = rng.uniform(0, np.pi)
            ca, sa = np.cos(a), np.sin(a)
            t.stamp(cx, cy, 16, lambda dx, dy, w=w, h=h, ca=ca, sa=sa:
                    0.5 - np.maximum(np.abs(dx * ca + dy * sa) - w / 2, np.abs(-dx * sa + dy * ca) - h / 2), c)
        elif k < 0.85:
            r = rng.uniform(5, 8.5)
            t.stamp(cx, cy, 11, lambda dx, dy, r=r: 0.5 - (np.hypot(dx, dy) - r), c)
        else:
            a = rng.uniform(0, np.pi)
            ca, sa = np.cos(a), np.sin(a)
            L = rng.uniform(30, 50)
            def curl(dx, dy, ca=ca, sa=sa, L=L):
                u = dx * ca + dy * sa
                v = -dx * sa + dy * ca
                d = np.abs(v - 6.0 * np.sin(u / L * 3 * np.pi))
                return np.clip(0.5 - (d - 2.6), 0, 1) * np.clip(0.5 + (L / 2 - np.abs(u)), 0, 1)
            t.stamp(cx, cy, 34, curl, c)
    return t


def pixel():
    """pixel: blocos de 16 px num degradê pontilhado (paleta de pôr do sol retrô), com borda clara e escura em cada
    bloco"""
    pal = np.array([rgb(h) for h in ("2b1055", "5c1a8c", "a2238f", "e8336e", "ff7849", "ffc85a", "fff3c4")])
    B = 16
    n = N // B
    f = fbm(41, 1, 6)
    f = (f - f.min()) / (f.max() - f.min())
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.5
    cell = f[::B, ::B][:n, :n]
    ii, jj = np.mgrid[0:n, 0:n]
    q = np.clip(cell * (len(pal) - 1) + bay[ii % 4, jj % 4] * 1.0, 0, len(pal) - 1)
    idx = np.rint(q).astype(int)
    col = pal[idx]
    big = np.repeat(np.repeat(col, B, 0), B, 1)
    ly = YY % B
    lx = XX % B
    shade = np.where((lx < 2) | (ly < 2), 1.18, np.where((lx >= B - 2) | (ly >= B - 2), 0.72, 1.0))
    t = Tela((0, 0, 0), 1.0)
    t.c = np.clip(big * shade[..., None], 0, 1)
    return t


def topografia():
    """mapa de curvas de nível: linhas finas a cada degrau e mais grossas a cada cinco, em azul-noite"""
    h = fbm(51, 1.5, 10, beta=3.2)
    h = (h - h.min()) / (h.max() - h.min())
    gy, gx = np.gradient(h)
    gm = np.hypot(gx, gy) + 1e-6
    K = 26.0
    f = h * K
    d = np.abs(f - np.rint(f)) / (gm * K)               # distância em px até a linha
    idx = np.rint(f).astype(int)
    major = (idx % 5) == 0
    w = np.where(major, 1.3, 0.55)
    line = np.clip(1.0 - (d - w), 0, 1)
    base = rgb("0b1622") * (1 - h[..., None] * 0.6) + rgb("15324a") * (h[..., None] * 0.6)
    lc = np.where(major[..., None], rgb("7ff5e0")[None, None, :], rgb("3fb6c8")[None, None, :])
    t = Tela((0, 0, 0), 1.0)
    t.c = base * (1 - line[..., None]) + lc * line[..., None]
    return t


def marmore():
    """mármore branco: nuvens cinza bem leves, veios cinza escuros em diagonal que somem e voltam, veios finos
    cruzados e veios dourados"""
    W = fbm(490, 1, 4, beta=3.0) * 0.5 + fbm(491, 4, 16, beta=2.0) * 0.08
    ph = 2 * np.pi * 2 * (XX / N + YY / N) + W * 2
    fade = np.clip(fbm(402, 1, 5) * 0.5 + 0.8, 0, 1)
    v1 = np.exp(-(np.sin(ph) / 0.2) ** 2) * fade
    W2 = fbm(410, 1, 4, beta=3.0) * 0.5 + fbm(411, 4, 20, beta=2.0) * 0.08
    v2 = np.exp(-(np.sin(2 * np.pi * (2 * XX / N - YY / N) + W2 * 2) / 0.08) ** 2) * np.clip(fbm(412, 1, 5) * 0.7 + 0.3, 0, 1)
    W3 = fbm(420, 1, 4, beta=3.0) * 0.5 + fbm(421, 4, 24, beta=2.0) * 0.08
    v3 = np.exp(-(np.sin(2 * np.pi * (XX / N - 3 * YY / N) + W3 * 2) / 0.13) ** 2) * np.clip(fbm(422, 1, 5) * 0.9 + 0.2, 0, 1)
    cloud = np.clip(fbm(65, 2, 20, beta=2.6) * 0.5 + 0.5, 0, 1)
    col = rgb("f3f1ec")[None, None, :] * (1 - 0.07 * cloud[..., None])
    halo = np.exp(-(np.sin(ph) / 0.55) ** 2) * fade
    col = col * (1 - 0.3 * halo[..., None])
    col = col * (1 - 0.9 * v1[..., None]) + rgb("2a2e35") * 0.9 * v1[..., None]
    col = col * (1 - 0.65 * v2[..., None]) + rgb("5d626b") * 0.65 * v2[..., None]
    col = col * (1 - v3[..., None]) + rgb("c08a26") * v3[..., None]
    t = Tela((0, 0, 0), 1.0)
    t.c = col
    return t


def carbono():
    """fibra trançada híbrida (sarja 2 x 2): carbono preto com um feixe vermelho a cada dois na vertical, cada feixe
    com o brilho atravessado"""
    C = 32.0
    i = np.floor(XX / C).astype(int)
    j = np.floor(YY / C).astype(int)
    u = (XX % C) / C
    v = (YY % C) / C
    horiz = ((i + j) // 2) % 2 == 0
    across = np.where(horiz, v, u)
    along = np.where(horiz, u, v)
    hl = np.sin(np.pi * across) ** 1.6
    edge = ss(0.0, 0.1, across) * ss(1.0, 0.9, across)
    fib = 0.92 + 0.08 * np.sin(across * np.pi * 16 + fbm(71, 8, 128) * 0.5)
    lum = (0.06 + 0.3 * hl * (0.9 + 0.1 * np.cos(along * np.pi * 2))) * edge * fib + 0.03
    preto = np.clip(lum[..., None] * rgb("b4c0d2") * 0.8, 0, 1)
    verm = np.clip(rgb("c8121c") * ((0.4 + 0.75 * hl * fib) * edge)[..., None] + 0.02, 0, 1)
    t = Tela((0, 0, 0), 1.0)
    t.c = np.where((~horiz & (i % 2 == 0))[..., None], verm, preto)
    return t


def caleidoscopio():
    """caleidoscópio: espelhado em 8 (o quadro repete sem emenda), cores de joia com bordas acesas"""
    u = np.abs((XX + 0.5) / N * 2.0 - 1.0)
    v = np.abs((YY + 0.5) / N * 2.0 - 1.0)
    a = np.maximum(u, v)
    b = np.minimum(u, v)
    # amostra um ruído (que não repete) no triângulo fundamental
    rng = np.random.default_rng(81)
    f = np.zeros_like(a)
    for k in range(6):
        fx, fy = rng.uniform(2, 9, 2)
        ph = rng.uniform(0, 2 * np.pi, 2)
        f += np.sin(a * fx * np.pi + ph[0] + np.sin(b * fy * np.pi + ph[1]) * 1.3) / (k + 1)
    r = np.hypot(a, b)
    f += np.cos(r * 12.0) * 0.6
    f = (f - f.min()) / (f.max() - f.min())
    pal = np.array([rgb(h) for h in ("0b1a4a", "1660c9", "19c3b9", "f6c445", "e8406b", "7b2fbf", "0b1a4a")])
    q = f * (len(pal) - 1)
    i0 = np.floor(q).astype(int).clip(0, len(pal) - 2)
    tt = ss(0.3, 0.7, q - i0)[..., None]
    col = pal[i0] * (1 - tt) + pal[i0 + 1] * tt
    edge = np.clip(1.0 - np.abs(((q % 1.0) - 0.5)) * 2.0 / 0.08, 0, 1)
    col = col * (1 - edge[..., None] * 0.0)
    # contornos finos claros nas trocas de cor
    gy, gx = np.gradient(i0.astype(float))
    ln = np.clip(np.hypot(gx, gy) * 1.5, 0, 1)
    col = col * (1 - ln[..., None] * 0.6) + rgb("fff4d6") * ln[..., None] * 0.6
    t = Tela((0, 0, 0), 1.0)
    t.c = col
    return t


def kintsugi():
    """cerâmica preta fosca rachada e emendada com ouro (rachaduras de Voronoi tortas, umas grossas e outras finas)"""
    rng = np.random.default_rng(91)
    wx = fbm(92, 2, 30) * 5.0
    wy = fbm(93, 2, 30) * 5.0
    x = XX + wx
    y = YY + wy

    def vor_edge(npts, seed):
        r = np.random.default_rng(seed)
        P = r.uniform(0, N, (npts, 2))
        d1 = np.full((N, N), 1e9)
        d2 = np.full((N, N), 1e9)
        for px, py in P:
            d = np.hypot(wrap(x - px), wrap(y - py))
            nd2 = np.where(d < d1, d1, np.minimum(d2, d))
            d1 = np.minimum(d1, d)
            d2 = nd2
        return d2 - d1

    e1 = vor_edge(16, 94)
    e2 = vor_edge(60, 95)
    w1 = 1.6 + 1.6 * (0.5 + 0.5 * fbm(96, 2, 20))
    gold1 = np.clip(1.0 - (e1 - w1) * 0.9, 0, 1)
    keep = np.clip(fbm(97, 1, 8) * 0.8 + 0.1, 0, 1)
    gold2 = np.clip(1.0 - (e2 - 0.7) * 1.2, 0, 1) * keep
    base = rgb("14161c") * (0.9 + 0.1 * fbm(98, 3, 60))[..., None]
    g = np.maximum(gold1, gold2 * 0.85)
    gc = rgb("e8b94f") * (0.88 + 0.12 * fbm(99, 20, 200))[..., None]
    t = Tela((0, 0, 0), 1.0)
    t.c = base * (1 - g[..., None]) + gc * g[..., None]
    return t


def xadrez():
    """xadrez escocês (tartã) em azul-marinho e azul-real com fios amarelo, branco e vermelho, na trama em sarja"""
    sett = [("1b2340", 40), ("2b4fae", 18), ("1b2340", 6), ("f2c230", 3), ("1b2340", 6), ("2b4fae", 18),
            ("1b2340", 40), ("2b4fae", 8), ("e8e4da", 3), ("2b4fae", 8), ("1b2340", 40), ("c43b3b", 5)]
    total = sum(w for _, w in sett)
    lut = []
    for c, w in sett:
        lut += [rgb(c)] * w
    lut = np.array(lut)
    k = total / N * 2.0          # dois "setts" por quadro
    ix = (np.floor(XX * k) % total).astype(int)
    iy = (np.floor(YY * k) % total).astype(int)
    warp = lut[ix]
    weft = lut[iy]
    tw = ((XX + YY) // 2 % 2 == 0)[..., None]
    col = np.where(tw, warp, weft)
    col = col * 0.55 + (warp + weft) * 0.225
    t = Tela((0, 0, 0), 1.0)
    t.c = col * (0.95 + 0.05 * fbm(101, 40, 200))[..., None]
    return t


def ondas():
    """ondas em escamas de arco (fileiras desencontradas de círculos concêntricos), do azul-marinho ao céu, com
    linhas brancas"""
    R = 64.0
    W = 2 * R
    H = R / 2
    t = Tela(rgb("0b2147"), 1.0)
    bandas = [rgb("0b2147"), rgb("174a8f"), rgb("2f7ccc"), rgb("6db7ea"), rgb("b9e3fb")]
    for row in range(int(N / H) + 3):
        cy = row * H
        off = R if row % 2 else 0.0
        for col in range(int(N / W) + 2):
            cx = col * W + off
            for k in range(5):
                rr = R - k * 12.0
                t.stamp(cx, cy, R + 2, lambda dx, dy, rr=rr: 0.5 - (np.hypot(dx, dy) - rr), bandas[k])
                t.stamp(cx, cy, R + 2, lambda dx, dy, rr=rr: np.clip(1.7 - np.abs(np.hypot(dx, dy) - rr + 1.5), 0, 1),
                        rgb("eef8ff"))
    return t


def glitch():
    """falha digital: faixas deslocadas, canais de cor separados, blocos e linhas de varredura"""
    rng = np.random.default_rng(111)
    base = rgb("07080d")
    img = np.zeros((N, N, 3)) + base
    # fundo com degradê frio
    img += (0.04 * (0.5 + 0.5 * np.sin(2 * np.pi * YY / N)))[..., None] * rgb("3050ff")
    cores = [rgb("19f2ff"), rgb("ff2bd6"), rgb("f5f7ff"), rgb("7a5cff")]
    for _ in range(46):
        y0 = rng.integers(0, N)
        h = int(rng.choice([2, 3, 4, 6, 10, 16, 24]))
        x0 = rng.integers(0, N)
        w = int(rng.integers(40, 300))
        c = cores[rng.integers(len(cores))]
        a = rng.uniform(0.5, 1.0)
        ys = np.arange(y0, y0 + h) % N
        xs = np.arange(x0, x0 + w) % N
        img[np.ix_(ys, xs)] = img[np.ix_(ys, xs)] * (1 - a) + c * a
    # blocos pixelados
    for _ in range(18):
        y0, x0 = rng.integers(0, N, 2)
        for by in range(rng.integers(1, 4)):
            for bx in range(rng.integers(2, 7)):
                c = cores[rng.integers(len(cores))] * rng.uniform(0.4, 1.0)
                ys = np.arange(y0 + by * 8, y0 + by * 8 + 8) % N
                xs = np.arange(x0 + bx * 8, x0 + bx * 8 + 8) % N
                img[np.ix_(ys, xs)] = c
    # separa canais (vermelho e azul andam para os lados em faixas)
    out = img.copy()
    for _ in range(10):
        y0 = rng.integers(0, N)
        h = int(rng.integers(8, 60))
        s = int(rng.integers(4, 14))
        ys = np.arange(y0, y0 + h) % N
        out[ys, :, 0] = np.roll(img[ys, :, 0], s, axis=1)
        out[ys, :, 2] = np.roll(img[ys, :, 2], -s, axis=1)
    scan = np.where(YY % 4 < 1, 0.78, 1.0)
    t = Tela((0, 0, 0), 1.0)
    t.c = np.clip(out * scan[..., None], 0, 1)
    return t


def respingos():
    """respingos de tinta: manchas com gotinhas em volta e fios de tinta pingada (só onde tem tinta)"""
    rng = np.random.default_rng(121)
    t = Tela((0, 0, 0), 0.0)
    cores = [rgb(h) for h in ("101114", "e63946", "ffd166", "118ab2", "f1faee", "06d6a0")]
    # fios pingados (caminhos curvos)
    for _ in range(44):
        c = cores[rng.integers(len(cores))]
        x, y = rng.uniform(0, N, 2)
        a = rng.uniform(0, 2 * np.pi)
        w = rng.uniform(1.4, 4.0)
        for s in range(rng.integers(30, 80)):
            a += rng.normal(0, 0.25)
            nx, ny = x + np.cos(a) * 4.0, y + np.sin(a) * 4.0
            ww = w * rng.uniform(0.7, 1.2)
            t.stamp((x + nx) / 2, (y + ny) / 2, 8, lambda dx, dy, ax=(x - nx) / 2, ay=(y - ny) / 2, ww=ww:
                    0.5 - (seg_dist(dx, dy, ax, ay, -ax, -ay) - ww), c)
            x, y = nx, ny
    # manchas
    for _ in range(46):
        c = cores[rng.integers(len(cores))]
        cx, cy = rng.uniform(0, N, 2)
        R = rng.uniform(12, 34)
        nl = rng.integers(5, 11)
        amp = rng.uniform(0.1, 0.3, nl)
        ph = rng.uniform(0, 2 * np.pi, nl)
        def blob(dx, dy, R=R, amp=amp, ph=ph):
            a = np.arctan2(dy, dx)
            rr = R * (1.0 + sum(amp[k] * np.sin((k + 2) * a + ph[k]) for k in range(len(amp))) * 0.6)
            return 0.5 - (np.hypot(dx, dy) - rr)
        t.stamp(cx, cy, R * 1.6 + 2, blob, c)
        for _k in range(rng.integers(6, 16)):
            a = rng.uniform(0, 2 * np.pi)
            dist = R * rng.uniform(1.3, 3.2)
            r = rng.uniform(1.0, 3.6) * (1.6 - dist / (R * 3.2))
            t.stamp(cx + np.cos(a) * dist, cy + np.sin(a) * dist, r + 2, lambda dx, dy, r=r: 0.5 - (np.hypot(dx, dy) - r), c)
    return t


def terrazzo():
    """granilite (terrazzo): lascas de pedra coloridas e pontinhos num cimento creme"""
    rng = np.random.default_rng(131)
    t = Tela(rgb("ece3d2"), 1.0)
    t.c *= (0.97 + 0.03 * fbm(132, 8, 120))[..., None]
    cores = [rgb(h) for h in ("c8553d", "e9a23b", "2f4b7c", "9db5a0", "f2b5a7", "7d7f86", "3a3a40")]
    for _ in range(170):
        cx, cy = rng.uniform(0, N, 2)
        r = rng.choice([rng.uniform(4, 8), rng.uniform(8, 16), rng.uniform(16, 26)], p=[0.55, 0.33, 0.12])
        pts = convex(rng, r, rng.integers(5, 8))
        c = cores[rng.integers(len(cores))] * rng.uniform(0.9, 1.06)
        t.stamp(cx, cy, r + 2, lambda dx, dy, pts=pts: 0.5 - poly_sdf(dx, dy, pts), np.clip(c, 0, 1))
    for _ in range(900):
        cx, cy = rng.uniform(0, N, 2)
        r = rng.uniform(0.6, 1.5)
        t.stamp(cx, cy, 3, lambda dx, dy, r=r: 0.5 - (np.hypot(dx, dy) - r), cores[rng.integers(len(cores))])
    return t


def galaxia():
    """galáxia: nebulosas roxas, magenta e azuis no escuro, cheias de estrelas (as maiores com cruz de luz)"""
    rng = np.random.default_rng(141)
    n1 = fbm(142, 2, 40, beta=2.6)
    n2 = fbm(143, 2, 40, beta=2.6)
    n3 = fbm(144, 3, 80, beta=2.2)
    neb1 = np.clip(n1 * 0.5 + 0.2, 0, 1) ** 1.6
    neb2 = np.clip(n2 * 0.5 + 0.1, 0, 1) ** 1.8
    dust = np.clip(n3 * 0.5 + 0.5, 0, 1)
    col = rgb("05040c") + neb1[..., None] * rgb("6a2bd1") * 0.9 + neb2[..., None] * rgb("e0338f") * 0.7
    col += (neb1 * neb2)[..., None] * rgb("39c6ff") * 1.2
    col *= (0.75 + 0.35 * dust)[..., None]
    t = Tela((0, 0, 0), 1.0)
    t.c = col
    for _ in range(900):
        cx, cy = rng.uniform(0, N, 2)
        r = rng.uniform(0.3, 1.0)
        t.stamp(cx, cy, 3, lambda dx, dy, r=r: (r * 1.4 - np.hypot(dx, dy)) * 1.2, rgb("ffffff"), rng.uniform(0.4, 1.0))
    for _ in range(26):
        cx, cy = rng.uniform(0, N, 2)
        s = rng.uniform(5, 11)
        c = rng.choice([0, 1, 2])
        cc = [rgb("ffffff"), rgb("bfe3ff"), rgb("ffe2f4")][c]
        def flare(dx, dy, s=s):
            r = np.hypot(dx, dy)
            core = np.exp(-(r / (s * 0.18)) ** 2)
            cross = np.exp(-np.abs(dx) / 0.9) * np.exp(-np.abs(dy) / s) + np.exp(-np.abs(dy) / 0.9) * np.exp(-np.abs(dx) / s)
            glow = np.exp(-(r / (s * 0.5)) ** 2) * 0.35
            return core + cross * 0.8 + glow
        t.stamp(cx, cy, s * 2, flare, cc)
    return t


def aquarela():
    """aquarela: manchas de tinta aguada espalhadas pelo papel (tinta junta na borda, miolo irregular, granulado,
    cores que escurecem onde se cruzam) e pingos"""
    rng = np.random.default_rng(151)
    paper = rgb("f6f3ec") * (0.975 + 0.025 * fbm(152, 20, 200))[..., None]
    col = paper.copy()
    cores = [rgb(h) for h in ("e8336f", "ff8a1f", "6a4cff", "1fa2e8", "12c79a", "ffc21f", "c13fd6")]
    gran = fbm(153, 60, 250)
    pos = [((gx + rng.uniform(0.15, 0.85)) * N / 4, (gy + rng.uniform(0.15, 0.85)) * N / 4)
           for gy in range(4) for gx in range(4)]
    rng.shuffle(pos)
    for k, (cx, cy) in enumerate(pos):
        c = cores[k % len(cores)]
        R = rng.uniform(50, 88)
        warp = fbm(160 + k, 2, 12, beta=2.4) * R * 0.24
        d = np.hypot(wrap(XX - cx), wrap(YY - cy)) + warp
        inside = ss(R, R - 3, d)
        miolo = np.clip(0.62 + 0.2 * fbm(180 + k, 2, 10), 0.3, 0.88)
        edge = np.exp(-((d - R + 4.0) / 5.0) ** 2)
        dens = inside * (miolo + 0.06 * gran) + edge * 0.6 * inside
        dens = np.clip(dens, 0, 1) * rng.uniform(0.75, 0.95)
        col = col * (1 - dens[..., None] * (1 - c))
    for k in range(40):
        c = cores[rng.integers(len(cores))]
        cx, cy = rng.uniform(0, N, 2)
        r = rng.uniform(2.5, 7.0)
        d = np.hypot(wrap(XX - cx), wrap(YY - cy))
        dens = ss(r, r - 1.5, d) * rng.uniform(0.7, 0.9)
        col = col * (1 - dens[..., None] * (1 - c))
    t = Tela((0, 0, 0), 1.0)
    t.c = col
    return t


def op_art():
    """op art: xadrez preto e branco que incha em duas bolhas (como lente), com as casas claras das bolhas coloridas
    e sombreadas como esfera: ilusão de ótica"""
    C = 32.0
    bolhas = [(128.0, 140.0, 168.0, "ff2d55"), (392.0, 380.0, 168.0, "2f6bff")]   # centro, raio, cor
    dxs = np.zeros((N, N))
    dys = np.zeros((N, N))
    cor = np.zeros((N, N, 3))
    peso = np.zeros((N, N))
    luz = np.zeros((N, N))
    for cx, cy, Rm, h in bolhas:
        dx = wrap(XX - cx)
        dy = wrap(YY - cy)
        s = np.clip((dx * dx + dy * dy) / (Rm * Rm), 0, 1)
        g = (1 - s) ** 2
        dxs -= dx * 0.6 * g
        dys -= dy * 0.6 * g
        w = ss(0.3, 0.42, 1 - s)
        nz = np.sqrt(np.clip(1 - s, 0, 1))
        sh = np.clip((-dx / Rm * 0.45 - dy / Rm * 0.55 + nz * 0.7), 0, 1)
        cor += rgb(h)[None, None, :] * w[..., None]
        peso += w
        luz += sh * w
    qx = XX + 0.5 + dxs
    qy = YY + 0.5 + dys
    f = np.sin(np.pi * qx / C) * np.sin(np.pi * qy / C)
    gy, gx = np.gradient(f)
    v = np.clip(0.5 + f / (np.hypot(gx, gy) * 1.4 + 1e-6), 0, 1)
    pw = np.clip(peso, 0, 1)
    cb = cor / np.maximum(peso, 1e-6)[..., None]
    sh = (luz / np.maximum(peso, 1e-6))[..., None]
    claro = rgb("f2f0ea") * (1 - pw[..., None]) + np.clip(cb * (0.45 + 0.75 * sh), 0, 1) * pw[..., None]
    escuro = rgb("0d0d10") * (1 - pw[..., None]) + cb * 0.12 * pw[..., None]
    t = Tela((0, 0, 0), 1.0)
    t.c = escuro * (1 - v[..., None]) + claro * v[..., None]
    return t


ESTAMPAS = {"azulejo": azulejo, "grafite": grafite, "art_deco": art_deco, "tie_dye": tie_dye, "circuito": circuito,
            "origami": origami, "confete": confete, "pixel": pixel, "topografia": topografia, "marmore": marmore,
            "carbono": carbono, "caleidoscopio": caleidoscopio, "kintsugi": kintsugi, "xadrez": xadrez,
            "ondas": ondas, "glitch": glitch, "respingos": respingos, "terrazzo": terrazzo, "galaxia": galaxia,
            "aquarela": aquarela, "op_art": op_art}


def main():
    nomes = sys.argv[1:] or list(ESTAMPAS)
    os.makedirs(OUT, exist_ok=True)
    for n in nomes:
        im = ESTAMPAS[n]().img()
        p = os.path.join(OUT, "estampa_%s.png" % n)
        im.save(p, optimize=True)
        print("ok", n, os.path.getsize(p))


if __name__ == "__main__":
    main()
