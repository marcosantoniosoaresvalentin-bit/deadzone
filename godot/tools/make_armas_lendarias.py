#!/usr/bin/env python3
"""Texturas das lendárias de pintura das armas (lote 3, etapa 4; scripts/gun_skin.gd "pinta"."lz"), feitas do zero.

Para cada lendária <nome>:
  lend_<nome>.png    estampa 512 x 512 que repete (RGB = cor, A = quanto pinta), como as raras
  lend_<nome>_b.png  dados do brilho animado 512 x 512 (R = onde brilha, G = fase, B = sorteio), mesma projeção
  mira_<nome>.png    mira especial 256 x 256 (R = parte parada, G = parte que gira, B = parte que pulsa)
E um atlas das partículas, aura_atlas.png (4 x 4 desenhos de 64 px, tons de cinza).
Nada de bichos, profissões, floresta, fogo ou gelo: luz, geometria, materiais, energia e som.

uso: python3 tools/make_armas_lendarias.py [nome ... | atlas]   (sem nome: tudo; saída em assets/weapons/skins/)
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_armas_lote3 import N, XX, YY, Tela, fbm, rgb, seg_dist, ss, wrap  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "weapons", "skins")
M = 256                                   # lado da mira
MY, MX = np.mgrid[0:M, 0:M].astype(np.float64)
TAU = 2.0 * np.pi


# ---------------------------------------------------------------- ajudantes
class Brilho:
    """dados do brilho: R = onde brilha (máximo), G = fase e B = sorteio do pedaço mais forte em cada pixel"""

    def __init__(self):
        self.r = np.zeros((N, N))
        self.g = np.zeros((N, N))
        self.b = np.zeros((N, N))

    def put(self, m, g, b, ix=None):
        if ix is None:
            sel = m > self.r
            self.r = np.where(sel, m, self.r)
            self.g = np.where(sel, g, self.g)
            self.b = np.where(sel, b, self.b)
            return
        R, G, B = self.r[ix], self.g[ix], self.b[ix]
        sel = m > R
        self.r[ix] = np.where(sel, m, R)
        self.g[ix] = np.where(sel, g, G)
        self.b[ix] = np.where(sel, b, B)

    def stamp(self, cx, cy, half, fn, b):
        """carimbo que passa da borda: fn(dx, dy) -> (máscara, fase)"""
        x0, x1 = int(np.floor(cx - half)), int(np.ceil(cx + half)) + 1
        y0, y1 = int(np.floor(cy - half)), int(np.ceil(cy + half)) + 1
        xs = np.arange(x0, x1)
        ys = np.arange(y0, y1)
        dx = xs[None, :] + 0.5 - cx
        dy = ys[:, None] + 0.5 - cy
        m, g = fn(dx, dy)
        shp = (len(ys), len(xs))
        m = np.clip(np.broadcast_to(m, shp), 0, 1)
        g = np.broadcast_to(g, shp)
        self.put(m, g % 1.0, np.full(m.shape, b), np.ix_(ys % N, xs % N))

    def img(self):
        out = np.dstack([np.clip(self.r, 0, 1), np.clip(self.g, 0, 1), np.clip(self.b, 0, 1)])
        return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGB")


def mira_img(r, g, b):
    out = np.dstack([np.clip(r, 0, 1), np.clip(g, 0, 1), np.clip(b, 0, 1)])
    # borda sempre apagada (a parte que gira e a que cresce leem fora do quadrado)
    e = np.minimum(np.minimum(MX, M - 1 - MX), np.minimum(MY, M - 1 - MY))
    out *= np.clip(e / 3.0, 0, 1)[..., None]
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGB")


def aa(d, px=1.0):
    """cobertura de uma distância assinada (px; negativa dentro)"""
    return np.clip(0.5 - d / px, 0.0, 1.0)


def mira_polar():
    dx = MX + 0.5 - M / 2.0
    dy = MY + 0.5 - M / 2.0
    r = np.hypot(dx, dy) / (M / 2.0)          # 0 no meio, 1 na borda do quadrado
    a = np.arctan2(dy, dx)
    return dx, dy, r, a


def segs_field(segs, halfw):
    """distância (px) a uma lista de segmentos que repetem na borda, com o valor de cada segmento ao longo dele e o
    número do caminho: segs = [(ax, ay, bx, by, va, vb, ident)]; devolve (dist, val, ident) em N x N"""
    D = np.full((N, N), 1e9)
    V = np.zeros((N, N))
    ID = np.zeros((N, N))
    pad = halfw + 2.0
    for (ax, ay, bx, by, va, vb, ident) in segs:
        x0, x1 = int(np.floor(min(ax, bx) - pad)), int(np.ceil(max(ax, bx) + pad)) + 1
        y0, y1 = int(np.floor(min(ay, by) - pad)), int(np.ceil(max(ay, by) + pad)) + 1
        xs = np.arange(x0, x1)
        ys = np.arange(y0, y1)
        px = xs[None, :] + 0.5
        py = ys[:, None] + 0.5
        ex, ey = bx - ax, by - ay
        tt = np.clip(((px - ax) * ex + (py - ay) * ey) / (ex * ex + ey * ey + 1e-9), 0.0, 1.0)
        d = np.hypot(px - ax - tt * ex, py - ay - tt * ey)
        ix = np.ix_(ys % N, xs % N)
        cur = D[ix]
        sel = d < cur
        D[ix] = np.where(sel, d, cur)
        V[ix] = np.where(sel, va + (vb - va) * tt, V[ix])
        ID[ix] = np.where(sel, ident, ID[ix])
    return D, V, ID


def path_segs(pts, ident, v0=0.0, v1=1.0):
    """segmentos de um caminho (lista de pontos) com o valor indo de v0 a v1 pelo comprimento"""
    pts = np.asarray(pts, dtype=np.float64)
    L = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
    tot = max(L[-1], 1e-6)
    out = []
    for i in range(len(pts) - 1):
        out.append((pts[i, 0], pts[i, 1], pts[i + 1, 0], pts[i + 1, 1], v0 + (v1 - v0) * L[i] / tot,
                    v0 + (v1 - v0) * L[i + 1] / tot, ident))
    return out


def tri_raster(tris, vals):
    """triângulos que repetem na borda: índice do triângulo em cada pixel e distância (px) até a aresta mais perto"""
    IDX = np.full((N, N), -1)
    E = np.full((N, N), 1e9)
    for k, (p0, p1, p2) in enumerate(tris):
        P = np.array([p0, p1, p2], dtype=np.float64)
        x0, x1 = int(np.floor(P[:, 0].min())) - 1, int(np.ceil(P[:, 0].max())) + 2
        y0, y1 = int(np.floor(P[:, 1].min())) - 1, int(np.ceil(P[:, 1].max())) + 2
        xs = np.arange(x0, x1)
        ys = np.arange(y0, y1)
        px = xs[None, :] + 0.5
        py = ys[:, None] + 0.5
        # orientação positiva
        if (P[1, 0] - P[0, 0]) * (P[2, 1] - P[0, 1]) - (P[1, 1] - P[0, 1]) * (P[2, 0] - P[0, 0]) < 0:
            P = P[[0, 2, 1]]
        dmin = np.full(np.broadcast(px, py).shape, 1e9)
        inside = np.ones_like(dmin, dtype=bool)
        for i in range(3):
            a, b = P[i], P[(i + 1) % 3]
            ex, ey = b[0] - a[0], b[1] - a[1]
            L = np.hypot(ex, ey) + 1e-9
            sd = ((px - a[0]) * ey - (py - a[1]) * ex) / L       # positivo fora (orientação anti-horária)
            inside &= sd <= 0.0
            dmin = np.minimum(dmin, np.abs(sd))
        ix = np.ix_(ys % N, xs % N)
        IDX[ix] = np.where(inside, k, IDX[ix])
        E[ix] = np.where(inside, dmin, E[ix])
    return IDX, E


# ---------------------------------------------------------------- atlas das partículas
def atlas():
    C = 64
    img = np.zeros((4 * C, 4 * C))
    y, x = np.mgrid[0:C, 0:C].astype(np.float64)
    u = (x + 0.5 - C / 2) / (C / 2) / 0.82          # -1..1 com folga na borda (mipmap sem vazar)
    v = (y + 0.5 - C / 2) / (C / 2) / 0.82
    r = np.hypot(u, v)
    a = np.arctan2(v, u)
    px = 2.0 / C / 0.82
    S = []
    S.append(np.exp(-(r / 0.42) ** 2))                                                      # 0 ponto suave
    cr = np.exp(-(np.abs(u) / 0.05) ** 2) * np.exp(-(np.abs(v) / 0.75) ** 2) + \
        np.exp(-(np.abs(v) / 0.05) ** 2) * np.exp(-(np.abs(u) / 0.75) ** 2)
    S.append(np.clip(cr + np.exp(-(r / 0.2) ** 2), 0, 1))                                    # 1 brilho de 4 pontas
    st6 = np.zeros_like(r)
    for k in range(3):
        an = k * np.pi / 3
        uu = u * np.cos(an) + v * np.sin(an)
        vv = -u * np.sin(an) + v * np.cos(an)
        st6 += np.exp(-(np.abs(vv) / 0.045) ** 2) * np.exp(-(np.abs(uu) / 0.7) ** 2)
    S.append(np.clip(st6 + np.exp(-(r / 0.18) ** 2), 0, 1))                                  # 2 estrela de 6
    S.append(aa(np.abs(r - 0.72) - 0.07, px) * 0.95)                                         # 3 anel fino
    S.append(np.exp(-(u / 0.12) ** 2) * np.exp(-(v / 0.85) ** 2 * 1.2) * (0.6 + 0.4 * (v < 0)))   # 4 risco de faísca
    zz = np.zeros_like(r)                                                                   # 5 raio em zigue-zague
    pts = [(-0.15, -0.9), (0.25, -0.25), (-0.1, -0.05), (0.3, 0.45), (0.0, 0.25), (0.2, 0.9)]
    for i in range(len(pts) - 1):
        d = seg_dist(u, v, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1])
        zz = np.maximum(zz, np.exp(-(d / 0.07) ** 2))
    S.append(zz)
    bub = aa(np.abs(r - 0.7) - 0.06, px) * 0.85 + np.exp(-((u + 0.3) ** 2 + (v + 0.3) ** 2) / 0.02) * 0.9
    S.append(np.clip(bub, 0, 1))                                                             # 6 bolha
    sq = np.maximum(np.abs(u), np.abs(v))
    S.append(aa(sq - 0.5, px) * 0.8 + np.exp(-(sq / 0.7) ** 4) * 0.2)                        # 7 quadradinho
    S.append(aa(np.abs(u) + np.abs(v) * 0.6 - 0.6, px))                                      # 8 losango
    tri = np.maximum(np.maximum(-v - 0.45, v * 0.5 + u * 0.866 - 0.45), v * 0.5 - u * 0.866 - 0.45)
    S.append(aa(tri / 0.9, px) * 0.95)                                                       # 9 triângulo
    hx = np.maximum(np.abs(u) * 0.866 + np.abs(v) * 0.5, np.abs(v))
    S.append(aa(np.abs(hx - 0.62) - 0.07, px))                                               # 10 sextavado vazado
    pl = np.zeros_like(r)
    for k in range(4):
        an = k * np.pi / 4
        uu = u * np.cos(an) + v * np.sin(an)
        vv = -u * np.sin(an) + v * np.cos(an)
        L = 0.9 if k % 2 == 0 else 0.45
        pl += np.exp(-(np.abs(vv) / 0.04) ** 2) * np.exp(-(np.abs(uu) / L) ** 2)
    S.append(np.clip(pl + np.exp(-(r / 0.16) ** 2), 0, 1))                                   # 11 brilho de 8 pontas
    dr = np.where(v > 0, r, np.hypot(u / (1 + v * 1.4), v))                                  # 12 gota
    S.append(aa(dr - 0.5, px))
    gl = np.zeros_like(r)                                                                   # 13 sinal (traços)
    for (ax, ay, bx, by) in [(-0.5, -0.6, -0.5, 0.6), (-0.5, 0.0, 0.4, -0.5), (-0.5, 0.0, 0.4, 0.55), (0.4, -0.5, 0.4, 0.55)]:
        gl = np.maximum(gl, aa(seg_dist(u, v, ax, ay, bx, by) - 0.08, px))
    S.append(gl)
    S.append(aa(np.abs(np.abs(u) + np.abs(v) * 0.6 - 0.62) - 0.06, px))                      # 14 losango vazado
    bu = np.zeros_like(r)
    for k in range(8):
        an = k * np.pi / 4
        uu = u * np.cos(an) + v * np.sin(an)
        vv = -u * np.sin(an) + v * np.cos(an)
        bu = np.maximum(bu, np.exp(-(np.abs(vv) / 0.05) ** 2) * ss(0.25, 0.4, uu) * (1 - ss(0.7, 0.95, uu)))
    S.append(np.clip(bu + np.exp(-(r / 0.13) ** 2), 0, 1))                                   # 15 estouro de raios
    for i, s in enumerate(S):
        cy, cx = divmod(i, 4)
        img[cy * C:(cy + 1) * C, cx * C:(cx + 1) * C] = np.clip(s, 0, 1)
    return Image.fromarray((img * 255 + 0.5).astype(np.uint8), "L")


# ---------------------------------------------------------------- lendárias
def eclipse():
    """AK ECLIPSE: aço preto espelhado com eclipses de ouro (disco negro, coroa fina com raios e o diamante de luz);
    o brilho dá a volta em cada coroa e acende os raios por onde passa; poeira de ouro cintilando"""
    rng = np.random.default_rng(31)
    t = Tela((0, 0, 0), 0.0)
    br = Brilho()
    ouro = rgb("e8b04a")
    ouro_c = rgb("ffe2a0")
    # eclipses: posições sem encostar (repetem na borda)
    rings = []
    tries = 0
    while len(rings) < 7 and tries < 4000:
        tries += 1
        R = rng.uniform(26, 58) if len(rings) > 2 else rng.uniform(48, 62)
        cx, cy = rng.uniform(0, N, 2)
        ok = True
        for (x2, y2, r2) in rings:
            if np.hypot(wrap(cx - x2), wrap(cy - y2)) < (R + r2) * 1.75 + 14:
                ok = False
                break
        if ok:
            rings.append((cx, cy, R))
    for k, (cx, cy, R) in enumerate(rings):
        off = rng.random()
        nr = int(48 + R)
        L = rng.uniform(0.25, 0.75, nr)             # comprimento de cada raio (fração do raio)
        ang0 = np.sort(rng.uniform(0, TAU, nr))
        diam = rng.uniform(0, TAU)                  # onde fica o diamante de luz

        def ray_cov(dx, dy, R=R, L=L, ang0=ang0):
            rr = np.hypot(dx, dy)
            aa_ = np.arctan2(dy, dx) % TAU
            # raio mais perto em ângulo
            idx = np.searchsorted(ang0, aa_) % len(ang0)
            d1 = np.abs(((aa_ - ang0[idx]) + np.pi) % TAU - np.pi)
            d0 = np.abs(((aa_ - ang0[idx - 1]) + np.pi) % TAU - np.pi)
            use = np.where(d1 < d0, idx, idx - 1)
            da = np.minimum(d1, d0) * rr                     # distância em px até a linha do raio
            ll = L[use] * R
            along = (rr - R * 1.04) / np.maximum(ll, 1e-6)
            w = 0.7 + 0.5 * (1 - np.clip(along, 0, 1))
            cov = np.clip(1.0 - da / w, 0, 1) * (along > 0) * np.clip(1.0 - along, 0, 1) ** 1.3
            return cov

        half = R * 1.9
        # disco negro (tira a cor de baixo) + coroa + raios + halo
        t.stamp(cx, cy, half, lambda dx, dy, R=R: aa(np.hypot(dx, dy) - R * 0.98), rgb("050507"), 1.0)
        t.stamp(cx, cy, half, lambda dx, dy, R=R: ray_cov(dx, dy) * 0.95, ouro, 1.0)
        t.stamp(cx, cy, half, lambda dx, dy, R=R: aa(np.abs(np.hypot(dx, dy) - R) - 1.6), ouro_c, 1.0)
        t.stamp(cx, cy, half, lambda dx, dy, R=R: np.exp(-((np.hypot(dx, dy) - R * 1.04) / (R * 0.06)) ** 2) * 0.55, ouro, 1.0)
        # diamante de luz (contas no anel)
        ddx, ddy = np.cos(diam) * R, np.sin(diam) * R
        t.stamp(cx + ddx, cy + ddy, 12, lambda dx, dy: aa(np.hypot(dx, dy) - 3.2), rgb("fff4d6"), 1.0)

        # brilho: o anel e os raios (fase = ângulo em volta, começando em lugar sorteado)
        def gl(dx, dy, R=R, off=off, ray_cov=ray_cov):
            rr = np.hypot(dx, dy)
            ang = (np.arctan2(dy, dx) / TAU + off) % 1.0
            ring = np.exp(-((rr - R) / 2.4) ** 2)
            m = np.maximum(ring, ray_cov(dx, dy) * 0.55)
            return m, ang

        br.stamp(cx, cy, half, gl, rng.random())
        br.stamp(cx + ddx, cy + ddy, 10, lambda dx, dy, a=(diam / TAU + off) % 1.0: (np.exp(-(np.hypot(dx, dy) / 3.0) ** 2), a), rng.random())
    # poeira de ouro
    for _ in range(140):
        cx, cy = rng.uniform(0, N, 2)
        rr = rng.uniform(0.6, 1.5)
        t.stamp(cx, cy, 4, lambda dx, dy, rr=rr: aa(np.hypot(dx, dy) - rr), ouro_c, rng.uniform(0.5, 1.0))
        br.stamp(cx, cy, 4, lambda dx, dy, rr=rr, f=rng.random(): (np.exp(-(np.hypot(dx, dy) / (rr + 0.6)) ** 2) * 0.8, f), rng.random())
    # mira: disco negro com coroa fina e ponto (parado), raios da coroa (girando), halo (respira)
    dx, dy, r, a = mira_polar()
    px = 2.0 / M
    mr = aa((np.abs(r - 0.42) - 0.012) / px) + aa((r - 0.035) / px)
    for k in range(4):                                # quatro marcas curtas fora da coroa (cruz)
        an = k * np.pi / 2
        uu = np.cos(an) * dx / (M / 2) + np.sin(an) * dy / (M / 2)
        vv = -np.sin(an) * dx / (M / 2) + np.cos(an) * dy / (M / 2)
        mr = np.maximum(mr, aa((np.maximum(np.abs(vv) - 0.006, np.abs(uu - 0.86) - 0.07)) / px))
    rng2 = np.random.default_rng(5)
    nr = 72
    angs = np.sort(rng2.uniform(0, TAU, nr))
    Ls = rng2.uniform(0.08, 0.3, nr)
    idx = np.searchsorted(angs, a % TAU) % nr
    d1 = np.abs(((a % TAU - angs[idx]) + np.pi) % TAU - np.pi)
    d0 = np.abs(((a % TAU - angs[idx - 1]) + np.pi) % TAU - np.pi)
    use = np.where(d1 < d0, idx, idx - 1)
    da = np.minimum(d1, d0) * r
    along = (r - 0.45) / Ls[use]
    mg = np.clip(1.0 - da / 0.008, 0, 1) * (along > 0) * np.clip(1 - along, 0, 1) ** 1.2
    # diamante de luz que gira junto com os raios
    mg = np.maximum(mg, np.exp(-(((dx / (M / 2)) - 0.42 * np.cos(0.6)) ** 2 + ((dy / (M / 2)) - 0.42 * np.sin(0.6)) ** 2) / 0.0012))
    mb = np.exp(-((r - 0.43) / 0.07) ** 2) * 0.7
    return t, br, mira_img(mr, mg, mb)


def prisma():
    """SCAR PRISMA: cristal perolado em facetas triangulares (cada uma com um reflexo de cor diferente) e arestas de
    prata; um arco-íris corre pela arma e uma faixa de luz varre as facetas"""
    rng = np.random.default_rng(41)
    cols, rows = 8, 10
    sx, sy = N / cols, N / rows
    J = rng.uniform(-0.22, 0.22, (rows, cols, 2))

    def vtx(i, j):
        jj, ii = j % rows, i % cols
        off = 0.5 * sx if j % 2 else 0.0
        return (i * sx + off + J[jj, ii, 0] * sx, j * sy + J[jj, ii, 1] * sy)

    tris = []
    for j in range(rows):
        for i in range(-1, cols + 1):
            a, b = vtx(i, j), vtx(i + 1, j)
            if j % 2 == 0:
                c, d = vtx(i, j + 1), vtx(i - 1, j + 1)
                tris.append((a, b, c))
                tris.append((a, c, d))
            else:
                c, d = vtx(i + 1, j + 1), vtx(i, j + 1)
                tris.append((a, b, c))
                tris.append((a, c, d))
    IDX, E = tri_raster(tris, None)
    nt = len(tris)
    lum = rng.uniform(0.84, 1.0, nt)
    hue = rng.uniform(0, 1, nt)
    sat = rng.uniform(0.03, 0.09, nt)
    tint = 0.5 + 0.5 * np.cos(TAU * (hue[:, None] + np.array([0.0, 0.33, 0.67])[None, :]))
    fc = lum[:, None] * ((1 - sat[:, None]) * rgb("f4f3f8")[None, :] + sat[:, None] * tint)
    ii = np.clip(IDX, 0, nt - 1)
    col = fc[ii]
    # brilho suave dentro de cada faceta (luz vinda de cima à esquerda)
    g = fbm(43, 2, 24) * 0.012
    col = col * (1 + g[..., None])
    edge = np.exp(-(E / 0.9) ** 2)
    col = col * (1 - 0.35 * edge[..., None]) + rgb("aeb4c2") * 0.35 * edge[..., None]
    t = Tela((0, 0, 0), 1.0)
    t.c = np.clip(col, 0, 1)
    br = Brilho()
    br.r = np.clip(0.55 + 0.45 * np.exp(-(E / 1.6) ** 2), 0, 1)
    br.g = np.zeros((N, N))
    br.b = rng.uniform(0, 0.25, nt)[ii]
    # mira: triângulo fino e ponto (parado), anel de traços (gira, arco-íris), triângulo cheio que respira
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    tri_d = np.maximum(np.maximum(v - 0.24, -v * 0.5 + u * 0.866 - 0.24), -v * 0.5 - u * 0.866 - 0.24)
    mr = aa((np.abs(tri_d) - 0.008) / px) + aa((r - 0.03) / px)
    seg = (np.floor((a % TAU) / TAU * 18) % 2 == 0)
    mg = aa((np.abs(r - 0.66) - 0.014) / px) * seg
    mb = aa(tri_d / px) * 0.35
    return t, br, mira_img(mr, mg, mb)


def magnetica():
    """GALIL MAGNÉTICA: aço azul-noite com linhas de campo de prata entre polos (desenhadas seguindo o campo de verdade);
    pulsos de luz correm de um polo ao outro pelas linhas"""
    rng = np.random.default_rng(53)
    polos = [(112.0, 138.0, 1.0), (392.0, 118.0, -1.0), (138.0, 392.0, -1.0), (372.0, 404.0, 1.0)]
    k = np.fft.fftfreq(N) * TAU
    KX, KY = np.meshgrid(k, k)
    K2 = KX ** 2 + KY ** 2
    K2[0, 0] = 1.0
    rho = np.zeros((N, N))
    for (x, y, q) in polos:
        ddx = wrap(XX + 0.5 - x)
        ddy = wrap(YY + 0.5 - y)
        rho += q * np.exp(-(ddx ** 2 + ddy ** 2) / (2 * 3.0 ** 2))
    phi_h = np.fft.fft2(rho) / K2
    phi_h[0, 0] = 0.0
    phi = np.fft.ifft2(phi_h).real
    Ex = -np.fft.ifft2(1j * KX * phi_h).real
    Ey = -np.fft.ifft2(1j * KY * phi_h).real
    # E = -grad(phi), phi = rho/k2: sai do + e entra no -

    def campo(x, y):
        ix, iy = int(x) % N, int(y) % N
        return Ex[iy, ix], Ey[iy, ix]

    segs = []
    ident = 0
    for (x, y, q) in polos:
        if q < 0:
            continue
        nl = 20
        for i in range(nl):
            an = TAU * (i + 0.5) / nl + rng.uniform(-0.08, 0.08)
            px_, py_ = x + np.cos(an) * 7.0, y + np.sin(an) * 7.0
            pts = [(px_, py_)]
            for st in range(2600):
                fx, fy = campo(px_, py_)
                m = np.hypot(fx, fy) + 1e-12
                # meio passo (RK2)
                mx, my = px_ + fx / m * 0.9, py_ + fy / m * 0.9
                fx2, fy2 = campo(mx, my)
                m2 = np.hypot(fx2, fy2) + 1e-12
                px_, py_ = px_ + fx2 / m2 * 1.8, py_ + fy2 / m2 * 1.8
                pts.append((px_, py_))
                fim = False
                for (x2, y2, q2) in polos:
                    if q2 < 0 and np.hypot(wrap(px_ - x2), wrap(py_ - y2)) < 7.0:
                        fim = True
                if fim:
                    break
            if len(pts) > 4:
                segs += path_segs(pts, ident)
                ident += 1
    D, V, ID = segs_field(segs, 3.0)
    # fase = potencial (de 0 no polo + a 1 no polo -), suave
    ph = 0.5 - 0.5 * np.tanh(phi / (np.std(phi) * 1.2))
    t = Tela(rgb("0c1018"), 1.0)
    g = fbm(57, 3, 60)
    t.c *= (1.0 + 0.06 * g)[..., None]
    lin = aa(D - 1.05)
    t.full(rgb("3b5f9e"), np.exp(-(D / 3.2) ** 2) * 0.45)
    t.full(rgb("a9bddc"), lin)
    br = Brilho()
    br.r = np.exp(-(D / 1.8) ** 2)
    br.g = ph
    br.b = (ID * 0.618) % 1.0
    for (x, y, q) in polos:
        c1 = rgb("c9d3e6")
        t.stamp(x, y, 16, lambda dx, dy: aa(np.abs(np.hypot(dx, dy) - 9.0) - 1.6), c1, 1.0)
        t.stamp(x, y, 16, lambda dx, dy: aa(np.hypot(dx, dy) - 6.0), rgb("0a0d14"), 1.0)
        t.stamp(x, y, 16, lambda dx, dy: aa(np.hypot(dx, dy) - 3.0), rgb("e9f0ff"), 1.0)
        br.stamp(x, y, 14, lambda dx, dy, q=q: (np.exp(-(np.hypot(dx, dy) / 4.0) ** 2), 0.0 if q > 0 else 0.99), rng.random())
    # mira: anel fino com marcas e ponto (parado); dipolo com arcos de campo (gira); onda que cresce (pulsa)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((np.abs(r - 0.8) - 0.008) / px) + aa((r - 0.03) / px)
    for kk in range(12):
        an = kk * TAU / 12
        uu = np.cos(an) * u + np.sin(an) * v
        vv = -np.sin(an) * u + np.cos(an) * v
        mr = np.maximum(mr, aa(np.maximum(np.abs(vv) - 0.006, np.abs(uu - 0.86) - 0.04) / px))
    mg = aa((np.hypot(u - 0.42, v) - 0.04) / px) + aa((np.hypot(u + 0.42, v) - 0.04) / px)
    for c in (0.12, 0.24, 0.38):        # arcos entre os polos (círculos que passam pelos dois polos)
        for sgn in (-1, 1):
            cy = sgn * (0.42 ** 2 / (2 * c) - c / 2)
            R = np.hypot(0.42, cy)
            dd = np.abs(np.hypot(u, v - cy) - R)
            mg = np.maximum(mg, aa((dd - 0.006) / px) * (np.abs(u) < 0.42) * (np.sign(v) == -np.sign(cy) * -1 if False else 1))
    mg = np.clip(mg * (np.abs(u) <= 0.44), 0, 1)
    mb = np.exp(-((r - 0.62) / 0.05) ** 2) * 0.8
    return t, br, mira_img(mr, mg, mb)


def sintonia():
    """MPX SINTONIA: pôr do sol de neon dos anos 80: sol listrado laranja e rosa, céu roxo estrelado e chão de grade rosa;
    pulsos correm pela grade como se a arma andasse para dentro dela"""
    rng = np.random.default_rng(61)
    H = N / 2.0
    y = YY + 0.5
    x = XX + 0.5
    t = Tela((0, 0, 0), 1.0)
    br = Brilho()
    # céu
    s = np.clip(y / H, 0, 1)
    ceu = (1 - s)[..., None] * rgb("12052a") + s[..., None] * rgb("6a1257")
    ceu = (1 - s ** 3)[..., None] * ceu + (s ** 3)[..., None] * rgb("c2266e")
    chao = rgb("0b0420")
    col = np.where((y < H)[..., None], ceu, chao)
    t.c = col
    # estrelas
    for _ in range(70):
        cx, cy = rng.uniform(0, N), rng.uniform(4, H - 60)
        rr = rng.uniform(0.5, 1.3)
        t.stamp(cx, cy, 4, lambda dx, dy, rr=rr: aa(np.hypot(dx, dy) - rr), rgb("fff0ff"), rng.uniform(0.5, 1))
        br.stamp(cx, cy, 4, lambda dx, dy, rr=rr: (np.exp(-(np.hypot(dx, dy) / (rr + 0.7)) ** 2) * 0.7, rng.random()), rng.random())
    # sol listrado
    R = 112.0
    cxs, cys = H, H - 6
    dsun = np.hypot(wrap(x - cxs), y - cys)
    sv = np.clip((y - (cys - R)) / R, 0, 1)
    solc = (1 - sv)[..., None] * rgb("ffe259") + sv[..., None] * rgb("ff3d8b")
    solc = np.where((sv > 0.55)[..., None], (1 - (sv - 0.55) / 0.45)[..., None] * rgb("ff7a3d") + ((sv - 0.55) / 0.45)[..., None] * rgb("ff2d7a"), solc)
    faixa = np.ones((N, N))
    for k in range(6):
        yc = cys - R * 0.42 + k * R * 0.085
        hw = 0.8 + k * 1.1
        faixa *= 1 - aa(np.abs(y - yc) - hw)
    sol = aa(dsun - R) * (y < H) * faixa
    t.full(solc, sol)
    t.full(rgb("ff9ac8"), np.exp(-((dsun - R - 3) / 6) ** 2) * (y < H) * 0.45)
    br.put(sol * 0.55, np.clip(1 - (y - (cys - R)) / R, 0, 1), np.full((N, N), 0.5))
    # grade do chão: linhas de profundidade (mais juntas perto do horizonte) e linhas em pé paralelas
    zz = np.arange(0, 14)
    ylines = H + 2 + 254 * (1 - 1 / (1 + zz * 0.32))
    dh = np.full((N, N), 1e9)
    gh = np.zeros((N, N))
    for i, yl in enumerate(ylines):
        d = np.abs(y - yl)
        sel = d < dh
        dh = np.where(sel, d, dh)
        gh = np.where(sel, i / len(ylines), gh)
    sp = N / 8.0
    dvv = np.abs(((x + sp / 2) % sp) - sp / 2)
    chao_m = y > H
    wl = 0.9 + (y - H) / H * 1.4                      # mais grossas perto de quem olha
    lh = aa(dh - wl) * chao_m
    lv = aa(dvv - wl) * chao_m * np.clip((y - H) / 20, 0, 1)
    hz = aa(np.abs(y - H - 1) - 1.5)
    rosa = rgb("ff3dc8")
    t.full(rosa, np.maximum(lh, lv))
    t.full(rgb("ffd0f4"), hz)
    t.full(rosa, np.exp(-(np.minimum(dh, dvv) / (wl * 3.5)) ** 2) * chao_m * 0.35)
    mg_ = np.maximum(np.maximum(lh, lv), hz)
    br.put(np.maximum(np.exp(-(np.minimum(dh, dvv) / (wl * 1.6)) ** 2) * chao_m, hz), np.where(lh >= lv, gh, (y - H) / H), np.full((N, N), 0.3))
    # mira: meio sol listrado em cima e ponto (parado), anel de quadradinhos (gira), onda (pulsa)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    sun = aa((np.hypot(u, v + 0.02) - 0.34) / px) * (v < -0.06)
    for kk in range(3):
        yc = -0.1 - kk * 0.07
        sun *= 1 - aa((np.abs(v - yc) - (0.016 - kk * 0.004)) / px)
    mr = sun * 0.85 + aa((r - 0.03) / px) + aa((np.maximum(np.abs(v) - 0.006, np.abs(np.abs(u) - 0.62) - 0.2)) / px)
    mg = np.zeros((M, M))
    for kk in range(16):
        an = kk * TAU / 16
        cx_, cy_ = np.cos(an) * 0.78, np.sin(an) * 0.78
        mg = np.maximum(mg, aa((np.maximum(np.abs(u - cx_), np.abs(v - cy_)) - 0.028) / px))
    mb = np.exp(-((r - 0.5) / 0.04) ** 2)
    return t, br, mira_img(mr, mg, mb)


def mercurio():
    """PP-19 MERCÚRIO: metal líquido espelhado com ondas de gotas que caíram; as ondas de luz saem do centro de cada gota
    e se abrem pela arma"""
    rng = np.random.default_rng(71)
    t = Tela(rgb("c9ced8"), 1.0)
    br = Brilho()
    gotas = []
    tries = 0
    while len(gotas) < 9 and tries < 3000:
        tries += 1
        R = rng.uniform(70, 120)
        cx, cy = rng.uniform(0, N, 2)
        if all(np.hypot(wrap(cx - x2), wrap(cy - y2)) > (R + r2) * 0.8 for (x2, y2, r2) in gotas):
            gotas.append((cx, cy, R))
    onda = np.zeros((N, N))
    peso = np.zeros((N, N))
    for (cx, cy, R) in gotas:
        dd = np.hypot(wrap(XX + 0.5 - cx), wrap(YY + 0.5 - cy))
        w = np.exp(-(dd / R) ** 2 * 1.6)
        onda += np.cos(dd / R * TAU * 3.2) * w * (1 - np.exp(-(dd / 10) ** 2))
        peso += w

        def gl(dx, dy, R=R):
            rr = np.hypot(dx, dy)
            return (np.clip(1 - rr / R, 0, 1) ** 1.2, np.clip(rr / R, 0, 1))

        br.stamp(cx, cy, R, gl, rng.random())
    base = fbm(73, 1, 6) * 0.04
    lum = 0.82 + 0.13 * onda + base
    t.c = np.clip(lum[..., None] * rgb("d6dbe4") + (0.06 * np.clip(-onda, 0, 1))[..., None] * rgb("6e86b8"), 0, 1)
    # mira: anel fino e ponto (parado), coroa de gotas apontando para o meio (gira), ondas que crescem (pulsa)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((np.abs(r - 0.26) - 0.008) / px) + aa((r - 0.03) / px)
    mg = np.zeros((M, M))
    for kk in range(8):
        an = kk * TAU / 8
        s_ = np.cos(an) * u + np.sin(an) * v - 0.6          # para fora
        q_ = -np.sin(an) * u + np.cos(an) * v
        rb, L = 0.034, 0.1
        circ = aa((np.hypot(s_, q_) - rb) / px)
        cone = aa((np.abs(q_) - rb * np.clip(1 + s_ / L, 0, 1)) / px) * (s_ < 0) * (s_ > -L)
        mg = np.maximum(mg, np.maximum(circ, cone))
    mb = (aa((np.abs(r - 0.42) - 0.012) / px) + aa((np.abs(r - 0.62) - 0.009) / px) * 0.7 +
          aa((np.abs(r - 0.82) - 0.007) / px) * 0.45)
    return t, br, mira_img(mr, mg, mb)


def voltagem():
    """UZI VOLTAGEM: aço escuro escovado com eletrodos de latão; arcos elétricos saltam de um eletrodo ao outro em
    zigue-zague (sem ramos) e a descarga corre por cada arco no seu tempo"""
    rng = np.random.default_rng(83)
    t = Tela(rgb("0b0e18"), 1.0)
    linhas = np.convolve(rng.normal(size=N * 3), np.ones(3) / 3.0, "same")[N:2 * N]
    t.c *= (1.0 + 0.07 * linhas[:, None] + 0.04 * fbm(85, 2, 90, beta=1.0))[..., None]

    def raio(A, B, rough, levels=6):
        """descarga entre dois pontos: meio deslocado em ângulo reto, cada nível com metade do desvio"""
        pts = [np.asarray(A, float), np.asarray(B, float)]
        off = rough * np.hypot(*(pts[1] - pts[0]))
        for _ in range(levels):
            new = [pts[0]]
            for p, q in zip(pts[:-1], pts[1:]):
                d = q - p
                nrm = np.array([-d[1], d[0]]) / (np.hypot(*d) + 1e-9)
                new += [(p + q) / 2.0 + nrm * rng.uniform(-off, off), q]
            pts = new
            off *= 0.55
        return pts

    segs, segs2, eletro = [], [], []
    # 8 pares espalhados (centros sorteados longe uns dos outros, contando a repetição), quase na horizontal
    cent = []
    while len(cent) < 8:
        c = rng.uniform(0, N, 2)
        if all(np.hypot(*wrap(c - o)) > 150 for o in cent):
            cent.append(c)
    for k, c in enumerate(cent):
        ang = rng.uniform(-0.45, 0.45)
        L = rng.uniform(130, 200)
        d = np.array([np.cos(ang), np.sin(ang)]) * L / 2.0
        A, B = c - d, c + d
        segs += path_segs(raio(A, B, 0.13), k, 0.0, 1.0)
        segs2 += path_segs(raio(A, B, 0.09), k, 0.0, 1.0)
        eletro += [(A, 0.0, k), (B, 1.0, k)]
    D, V, ID = segs_field(segs, 7.0)
    D2, V2, ID2 = segs_field(segs2, 4.0)
    halo = np.exp(-(D / 6.5) ** 2)
    t.full(rgb("1d3cff"), halo * 0.5)
    t.full(rgb("7fa6ff"), np.exp(-(D / 2.2) ** 2) * 0.8)
    t.full(rgb("9cb8ff"), aa(D2 - 0.45) * 0.55)
    t.full(rgb("f2f6ff"), aa(D - 0.8))
    br = Brilho()
    br.put(np.maximum(np.exp(-(D / 1.4) ** 2), halo * 0.4), V, (ID * 0.618 + 0.13) % 1.0)
    br.put(aa(D2 - 0.6) * 0.6, V2, (ID2 * 0.618 + 0.13) % 1.0)
    # eletrodos: pino de latão com anel escuro e brilho azul em volta
    for (P, g, k) in eletro:
        def pino(dx, dy):
            return aa(np.hypot(dx, dy) - 6.0)

        def anel(dx, dy):
            r = np.hypot(dx, dy)
            return np.exp(-((r - 7.5) / 1.6) ** 2)

        t.stamp(P[0], P[1], 12, anel, rgb("8fb4ff"), 0.9)
        t.stamp(P[0], P[1], 8, pino, rgb("b8963f"))
        t.stamp(P[0], P[1], 8, lambda dx, dy: aa(np.hypot(dx + 1.5, dy + 1.5) - 2.6), rgb("f6e2a4"), 0.85)
        t.stamp(P[0], P[1], 8, lambda dx, dy: aa(np.abs(np.hypot(dx, dy) - 5.4) - 0.7), rgb("3a2c12"), 0.8)
        br.stamp(P[0], P[1], 12, lambda dx, dy, g=g: (np.exp(-((np.hypot(dx, dy) - 7.5) / 2.0) ** 2), g), (k * 0.618 + 0.13) % 1.0)
    # mira: ponto, quatro marcas e seis terminais (parado); anel em zigue-zague (gira); arcos entre os terminais (pisca)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((r - 0.03) / px)
    for kk in range(4):
        an = kk * TAU / 4 + TAU / 8
        uu = np.cos(an) * u + np.sin(an) * v
        vv = -np.sin(an) * u + np.cos(an) * v
        mr = np.maximum(mr, aa(np.maximum(np.abs(vv) - 0.007, np.abs(uu - 0.2) - 0.07) / px))
    rt = 0.74
    term = [(np.cos(kk * TAU / 6) * rt, np.sin(kk * TAU / 6) * rt) for kk in range(6)]
    for (tx, ty) in term:
        mr = np.maximum(mr, aa((np.hypot(u - tx, v - ty) - 0.028) / px))
    zig = 0.5 + 0.03 * np.sign(np.sin(a * 16)) * np.abs(np.sin(a * 16)) ** 0.3
    mg = aa((np.abs(r - zig) - 0.009) / px)
    mb = np.zeros((M, M))
    for kk in range(6):
        A = np.array(term[kk])
        B = np.array(term[(kk + 1) % 6])
        mid = (A + B) / 2.0
        A2 = A + (mid - A) * 0.12
        B2 = B + (mid - B) * 0.12
        pts = raio(A2, B2, 0.16, 4)
        for p, q in zip(pts[:-1], pts[1:]):
            mb = np.maximum(mb, aa((seg_dist(u, v, p[0], p[1], q[0], q[1]) - 0.006) / px))
    return t, br, mira_img(mr, mg, mb)


def stamp_rgb(t, cx, cy, half, fn):
    """carimbo com cor por pixel: fn(dx, dy) -> (cobertura, cor h x w x 3)"""
    x0, x1 = int(np.floor(cx - half)), int(np.ceil(cx + half)) + 1
    y0, y1 = int(np.floor(cy - half)), int(np.ceil(cy + half)) + 1
    xs = np.arange(x0, x1)
    ys = np.arange(y0, y1)
    dx = xs[None, :] + 0.5 - cx
    dy = ys[:, None] + 0.5 - cy
    cov, col = fn(dx, dy)
    cov = np.clip(cov, 0.0, 1.0)
    ix = np.ix_(ys % N, xs % N)
    t.c[ix] = t.c[ix] * (1.0 - cov[..., None]) + col * cov[..., None]
    t.a[ix] = t.a[ix] * (1.0 - cov) + cov


def raios_polar(dx, dy, angs, L0, L1):
    """raios saindo do centro (ângulos em ordem): distância (px) ao raio mais perto, fração ao longo dele, distância
    à ponta e se está dentro do comprimento"""
    rr = np.hypot(dx, dy)
    an = np.arctan2(dy, dx) % TAU
    idx = np.searchsorted(angs, an) % len(angs)
    d1 = np.abs((an - angs[idx] + np.pi) % TAU - np.pi)
    d0 = np.abs((an - angs[idx - 1] + np.pi) % TAU - np.pi)
    use = np.where(d1 < d0, idx, idx - 1)
    da = np.minimum(d1, d0) * rr
    l0, l1 = L0[use], L1[use]
    f = np.clip((rr - l0) / np.maximum(l1 - l0, 1e-6), 0, 1)
    dentro = (rr > l0) & (rr < l1)
    tipd = np.hypot(da, rr - l1)
    return da, f, tipd, dentro, rr


def estrela4(u, v, cx, cy, L, w, px):
    """estrela de 4 pontas fina (mira)"""
    uu, vv = np.abs(u - cx), np.abs(v - cy)
    ln = np.maximum(uu, vv)
    st = aa((np.minimum(uu, vv) - w * np.clip(1 - ln / L, 0, 1)) / px) * (ln < L)
    return np.maximum(st, aa((np.hypot(uu, vv) - w * 1.8) / px))


def reveillon():
    """MP9 RÉVEILLON: laca azul-meia-noite com fogos de artifício (raios finos com uma estrela na ponta) em ouro, rosa,
    ciano, violeta e branco; cada fogo estoura no seu tempo: a luz sai do miolo e corre até as pontas"""
    rng = np.random.default_rng(101)
    t = Tela(rgb("0a0f26"), 1.0)
    neb = fbm(102, 1, 10)
    t.full(rgb("2a1850"), np.clip(neb * 0.18, 0, 0.3))
    t.full(rgb("0f2a4a"), np.clip(-neb * 0.15, 0, 0.25))
    br = Brilho()
    cores = [rgb("ffc54a"), rgb("ff4fb8"), rgb("4fe3ff"), rgb("b77bff"), rgb("f4f4ff"), rgb("ff8a3c")]
    fogos = []
    tries = 0
    while len(fogos) < 8 and tries < 4000:
        tries += 1
        R = rng.uniform(58, 84) if len(fogos) < 3 else rng.uniform(32, 54)
        c = rng.uniform(0, N, 2)
        if all(np.hypot(*wrap(c - np.array(o[:2]))) > (R + o[2]) * 0.95 for o in fogos):
            fogos.append((c[0], c[1], R))
    for k, (cx, cy, R) in enumerate(fogos):
        nr = int(rng.integers(30, 46))
        angs = np.sort(((np.arange(nr) + rng.uniform(-0.3, 0.3, nr)) / nr * TAU + rng.uniform(0, TAU)) % TAU)
        L1 = R * rng.uniform(0.78, 1.0, nr)
        L0 = R * rng.uniform(0.12, 0.3, nr)
        c1 = cores[k % len(cores)]
        c2 = cores[(k + 2 + rng.integers(3)) % len(cores)]
        b = rng.random()
        half = R * 1.05 + 5

        def linha(dx, dy, angs=angs, L0=L0, L1=L1):
            da, f, tipd, dentro, rr = raios_polar(dx, dy, angs, L0, L1)
            return aa(da - (0.35 + 0.55 * f)) * dentro * (0.35 + 0.65 * f)

        def ponta(dx, dy, angs=angs, L0=L0, L1=L1, s=1.0):
            da, f, tipd, dentro, rr = raios_polar(dx, dy, angs, L0, L1)
            return aa(tipd - 1.7 * s)

        def halo(dx, dy, angs=angs, L0=L0, L1=L1):
            da, f, tipd, dentro, rr = raios_polar(dx, dy, angs, L0, L1)
            return np.exp(-(tipd / 3.6) ** 2) * 0.45

        t.stamp(cx, cy, half, linha, c1)
        t.stamp(cx, cy, half, halo, c2)
        t.stamp(cx, cy, half, ponta, c2 * 0.45 + 0.55)
        t.stamp(cx, cy, R * 0.35, lambda dx, dy, R=R: np.exp(-(np.hypot(dx, dy) / (R * 0.1)) ** 2) * 0.55, c1 * 0.5 + 0.5)

        def gl(dx, dy, angs=angs, L0=L0, L1=L1, R=R):
            da, f, tipd, dentro, rr = raios_polar(dx, dy, angs, L0, L1)
            ln = np.clip(aa(da - (0.6 + 0.6 * f)) * dentro * 1.3, 0, 1)
            m = np.maximum(ln, np.exp(-(tipd / 2.6) ** 2))
            return m, np.clip(rr / R, 0, 1) * 0.8

        br.stamp(cx, cy, half, gl, b)
    # purpurina
    for _ in range(170):
        cx, cy = rng.uniform(0, N, 2)
        rr = rng.uniform(0.4, 1.0)
        cc = cores[rng.integers(len(cores))] * 0.5 + 0.5
        t.stamp(cx, cy, 3, lambda dx, dy, rr=rr: aa(np.hypot(dx, dy) - rr), cc, rng.uniform(0.4, 0.9))
        br.stamp(cx, cy, 3, lambda dx, dy, rr=rr, g=rng.random(): (np.exp(-(np.hypot(dx, dy) / (rr + 0.6)) ** 2) * 0.5, g), rng.random())
    # mira: ponto e anel (parado), coroa de raios com estrela na ponta (gira), anel de estrelinhas que cresce (onda)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((r - 0.03) / px) + aa((np.abs(r - 0.2) - 0.007) / px)
    nr = 24
    an = a % TAU
    kk = np.round(an / (TAU / nr))
    da = np.abs((an - kk * TAU / nr + np.pi) % TAU - np.pi) * r
    f = np.clip((r - 0.34) / 0.24, 0, 1)
    mg = aa((da - (0.003 + 0.006 * f)) / px) * (r > 0.34) * (r < 0.58) * (0.4 + 0.6 * f)
    mg = np.maximum(mg, aa((np.hypot(da, r - 0.6) - 0.02) / px))
    mb = np.zeros((M, M))
    for k in range(12):
        ang = k * TAU / 12 + TAU / 24
        mb = np.maximum(mb, estrela4(u, v, np.cos(ang) * 0.78, np.sin(ang) * 0.78, 0.055, 0.007, px))
    return t, br, mira_img(mr, mg, mb)


def constelacao():
    """M110 CONSTELAÇÃO: carta celeste azul-marinho com poeira de estrelas, grade de coordenadas em ouro e constelações
    inventadas (estrelas ligadas por linhas finas); a luz corre de estrela em estrela e as estrelas piscam"""
    rng = np.random.default_rng(111)
    t = Tela(rgb("0a1430"), 1.0)
    neb = fbm(112, 1, 12)
    neb2 = fbm(113, 2, 24)
    t.full(rgb("3b2a6e"), np.clip(neb * 0.2, 0, 0.35))
    t.full(rgb("12506a"), np.clip(neb2 * 0.15, 0, 0.25))
    br = Brilho()
    gx = np.zeros((N, N))
    for k in range(4):
        yy = (k + 0.5) * N / 4 + 10 * np.sin(TAU * (XX + 0.5) / N + k)
        gx = np.maximum(gx, aa(np.abs(wrap(YY + 0.5 - yy)) - 0.45))
        xx = (k + 0.5) * N / 4 + 10 * np.sin(TAU * (YY + 0.5) / N + k * 1.7)
        gx = np.maximum(gx, aa(np.abs(wrap(XX + 0.5 - xx)) - 0.45))
    t.full(rgb("c9a45a"), gx * 0.35)
    for _ in range(320):
        cx, cy = rng.uniform(0, N, 2)
        rr = rng.uniform(0.35, 0.9)
        t.stamp(cx, cy, 3, lambda dx, dy, rr=rr: aa(np.hypot(dx, dy) - rr), rgb("e8eeff"), rng.uniform(0.35, 1.0))
        br.stamp(cx, cy, 3, lambda dx, dy, rr=rr, g=rng.random(): (np.exp(-(np.hypot(dx, dy) / (rr + 0.7)) ** 2) * 0.6, g), rng.random())
    grupos = []
    tries = 0
    while len(grupos) < 6 and tries < 3000:
        tries += 1
        c = rng.uniform(0, N, 2)
        if all(np.hypot(*wrap(c - o)) > 150 for o in grupos):
            grupos.append(c)
    segs = []
    estrelas = []
    for gi, c in enumerate(grupos):
        n = int(rng.integers(5, 8))
        pts = []
        while len(pts) < n:
            p = c + rng.uniform(-62, 62, 2)
            if all(np.hypot(*(p - q)) > 24 for q in pts):
                pts.append(p)
        P = np.array(pts)
        dist = np.hypot(P[:, None, 0] - P[None, :, 0], P[:, None, 1] - P[None, :, 1])
        inn = [0]
        dpath = {0: 0.0}
        edges = []
        while len(inn) < n:
            best = None
            for i in inn:
                for j in range(n):
                    if j not in inn and (best is None or dist[i, j] < best[0]):
                        best = (dist[i, j], i, j)
            _, i, j = best
            inn.append(j)
            dpath[j] = dpath[i] + dist[i, j]
            edges.append((i, j))
        tot = max(dpath.values())
        for (i, j) in edges:
            segs += path_segs([P[i], P[j]], gi, dpath[i] / tot, dpath[j] / tot)
        for i in range(n):
            estrelas.append((P[i][0], P[i][1], 2.8 if i == 0 else rng.uniform(1.4, 2.5), dpath[i] / tot, gi))
    D, V, ID = segs_field(segs, 4.0)
    t.full(rgb("6f9cff"), np.exp(-(D / 1.8) ** 2) * 0.25)
    t.full(rgb("a9c8ff"), aa(D - 0.5) * 0.75)
    br.put(np.maximum(aa(D - 0.7), np.exp(-(D / 1.6) ** 2) * 0.7), V, (ID * 0.618 + 0.29) % 1.0)
    for (x, y, rr, g, gi) in estrelas:
        b = (gi * 0.618 + 0.29) % 1.0
        t.stamp(x, y, 10, lambda dx, dy, rr=rr: np.exp(-(np.hypot(dx, dy) / (rr * 2.2)) ** 2) * 0.6, rgb("8fb4ff"))
        t.stamp(x, y, 10, lambda dx, dy, rr=rr: aa(np.hypot(dx, dy) - rr), rgb("ffffff"))
        if rr > 2.3:
            t.stamp(x, y, 10, lambda dx, dy, rr=rr: np.clip(np.exp(-(dx / 0.5) ** 2) * np.exp(-(dy / (rr * 3)) ** 2) +
                                                            np.exp(-(dy / 0.5) ** 2) * np.exp(-(dx / (rr * 3)) ** 2), 0, 1), rgb("e8f0ff"))
        br.stamp(x, y, 10, lambda dx, dy, rr=rr, g=g: (np.exp(-(np.hypot(dx, dy) / (rr * 1.6)) ** 2), g), b)
    # mira: ponto, anel e cruz fina (parado), escala graduada (gira), oito estrelas (respira)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((r - 0.03) / px) + aa((np.abs(r - 0.3) - 0.006) / px)
    for k in range(4):
        an = k * TAU / 4
        uu = np.cos(an) * u + np.sin(an) * v
        vv = -np.sin(an) * u + np.cos(an) * v
        mr = np.maximum(mr, aa(np.maximum(np.abs(vv) - 0.004, np.abs(uu - 0.15) - 0.07) / px))
    n = 72
    kk = np.round((a % TAU) / (TAU / n))
    da = np.abs(((a % TAU) - kk * TAU / n + np.pi) % TAU - np.pi) * r
    r1 = np.where((kk.astype(int) % 6) == 0, 0.65, 0.58)
    mg = aa((da - 0.004) / px) * (r > 0.52) * (r < r1)
    mg = np.maximum(mg, aa((np.abs(r - 0.52) - 0.005) / px))
    mb = np.zeros((M, M))
    for k in range(8):
        ang = k * TAU / 8 + TAU / 16
        mb = np.maximum(mb, estrela4(u, v, np.cos(ang) * 0.8, np.sin(ang) * 0.8, 0.06, 0.007, px))
    return t, br, mira_img(mr, mg, mb)


# grade 3 x 3 dos sinais da RELÍQUIA: 12 traços retos e 8 diagonais entre vizinhos
_TRACOS = ([((i, j), (i + 1, j)) for i in range(2) for j in range(3)] + [((i, j), (i, j + 1)) for i in range(3) for j in range(2)] +
           [((i, j), (i + 1, j + 1)) for i in range(2) for j in range(2)] + [((i + 1, j), (i, j + 1)) for i in range(2) for j in range(2)])


def sinal(rng):
    """sinal inventado: traços na grade 3 x 3 (2 de cada 3 espelhados), às vezes um anel ou um ponto;
    devolve listas de traços ((x0, y0), (x1, y1)) e anéis (x, y, r) em -1..1"""
    sym = rng.random() < 0.67
    tr = set()
    for _ in range(int(rng.integers(2, 4))):
        (a, b) = _TRACOS[rng.integers(len(_TRACOS))]
        tr.add((a, b))
        if sym:
            tr.add(((2 - a[0], a[1]), (2 - b[0], b[1])))
    segs = [((a[0] - 1.0, a[1] - 1.0), (b[0] - 1.0, b[1] - 1.0)) for (a, b) in tr]
    rings = []
    if rng.random() < 0.3:
        rings.append((0.0 if sym else float(rng.integers(-1, 2)), float(rng.integers(-1, 2)), 0.38))
    if rng.random() < 0.25:
        segs.append(((0.0 if sym else float(rng.integers(-1, 2)), float(rng.integers(-1, 2))),) * 2)
    return segs, rings


def reliquia():
    """SVD RELÍQUIA: bronze antigo com pátina turquesa e faixas de sinais inventados, gravados e incrustados de
    turquesa; a luz corre pelas inscrições como se a arma acordasse"""
    rng = np.random.default_rng(121)
    t = Tela(rgb("7a5a2e"), 1.0)
    n1 = fbm(122, 2, 40)
    n2 = fbm(123, 1, 10)
    t.c = np.clip(t.c * (1 + 0.12 * n1)[..., None], 0, 1)
    pat = ss(0.6, 1.6, n2 + 0.3 * n1)
    br = Brilho()
    segs = []
    faixas = [(76.0, "sinais"), (204.0, "zigue"), (332.0, "sinais"), (460.0, "zigue")]
    banda = np.zeros((N, N))
    for fi, (yc, tipo) in enumerate(faixas):
        hh = 36.0 if tipo == "sinais" else 14.0
        banda = np.maximum(banda, ss(hh + 1.5, hh - 1.5, np.abs(wrap(YY + 0.5 - yc))))
        for dy_ in (-hh, -hh + 5.0, hh - 5.0, hh):
            segs.append((0.0, yc + dy_, float(N), yc + dy_, 0.0, 1.0, fi))
        if tipo == "sinais":
            cel = N / 8.0
            s = cel * 0.26
            for k in range(8):
                cx = (k + 0.5) * cel
                sg, rings = sinal(rng)
                for (p0, p1) in sg:
                    ax, ay, bx, by = cx + p0[0] * s, yc + p0[1] * s, cx + p1[0] * s, yc + p1[1] * s
                    segs.append((ax, ay, bx, by, ax / N, bx / N, fi))
                for (rx, ry, rr) in rings:
                    pts = [(cx + (rx + rr * np.cos(q)) * s, yc + (ry + rr * np.sin(q)) * s) for q in np.linspace(0, TAU, 15)]
                    for i in range(14):
                        segs.append((pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], pts[i][0] / N, pts[i + 1][0] / N, fi))
        else:
            per = N / 16.0
            for k in range(16):
                x0 = k * per
                pts = [(x0, yc + 5.5), (x0 + per / 2, yc - 5.5), (x0 + per, yc + 5.5)]
                for i in range(2):
                    segs.append((pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], pts[i][0] / N, pts[i + 1][0] / N, fi))
                segs.append((x0 + per / 2, yc + 4.0, x0 + per / 2, yc + 4.0, (x0 + per / 2) / N, (x0 + per / 2) / N, fi))
    # pátina mais fraca nas faixas (polidas pelo uso)
    t.full(rgb("3f9e8c"), pat * 0.6 * (1 - 0.7 * banda))
    t.full(rgb("2a6f63"), pat * ss(0.5, 1.5, n1) * 0.4 * (1 - 0.7 * banda))
    t.full(rgb("b8924e"), banda * 0.55)
    D, V, ID = segs_field(segs, 5.0)
    t.full(rgb("e8c886"), aa(D - 3.0) * 0.55)
    t.full(rgb("2e1f0c"), aa(D - 2.3) * 0.92)
    t.full(rgb("5fe0c8"), aa(D - 1.15))
    br.put(np.maximum(aa(D - 1.3), np.exp(-(D / 2.2) ** 2) * 0.5), V % 1.0, (ID * 0.37 + 0.1) % 1.0)
    # mira: ponto e losango (parado), anel de 12 sinais (gira), anel duplo (respira)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((r - 0.03) / px) + aa((np.abs(np.abs(u) + np.abs(v) - 0.13) - 0.006) / px)
    mg = np.zeros((M, M))
    rng2 = np.random.default_rng(12)
    for k in range(12):
        ang = k * TAU / 12
        tx, ty = -np.sin(ang), np.cos(ang)          # tangente
        cxm, cym = np.cos(ang) * 0.6, np.sin(ang) * 0.6
        lu = (u - cxm) * tx + (v - cym) * ty         # coordenadas do sinal (x ao longo do anel, y para fora)
        lv = (u - cxm) * np.cos(ang) + (v - cym) * np.sin(ang)
        sg, rings = sinal(rng2)
        s = 0.045
        for (p0, p1) in sg:
            mg = np.maximum(mg, aa((seg_dist(lu, -lv, p0[0] * s, p0[1] * s, p1[0] * s, p1[1] * s) - 0.006) / px))
        for (rx, ry, rr) in rings:
            mg = np.maximum(mg, aa((np.abs(np.hypot(lu - rx * s, -lv - ry * s) - rr * s) - 0.006) / px))
    mb = aa((np.abs(r - 0.78) - 0.006) / px) + aa((np.abs(r - 0.84) - 0.004) / px) * 0.8
    return t, br, mira_img(mr, mg, mb)


def nucleo():
    """M82 NÚCLEO: blindagem sextavada de grafite com juntas de energia vermelha e núcleos de reator; a energia sai dos
    núcleos em ondas pelas juntas"""
    rng = np.random.default_rng(131)
    s = N / 18.0
    f = (N / 10.0) / (np.sqrt(3) * s)                 # sextavado um tiquinho esticado para repetir certinho
    cents = np.array([(1.5 * s * c, np.sqrt(3) * s * (r_ + 0.5 * (c % 2)) * f) for c in range(12) for r_ in range(10)])
    best = np.full((N, N), 1e9)
    cid = np.zeros((N, N), int)
    lx = np.zeros((N, N))
    ly = np.zeros((N, N))
    for i, (x, y) in enumerate(cents):
        dx_ = wrap(XX + 0.5 - x)
        dy_ = wrap(YY + 0.5 - y) / f
        d = dx_ * dx_ + dy_ * dy_
        sel = d < best
        best = np.where(sel, d, best)
        cid = np.where(sel, i, cid)
        lx = np.where(sel, dx_, lx)
        ly = np.where(sel, dy_, ly)
    inr = s * np.sqrt(3) / 2
    e = inr - np.maximum(np.abs(ly), np.abs(lx) * 0.866025 + np.abs(ly) * 0.5)
    shade = rng.uniform(-1, 1, len(cents))[cid]
    t = Tela(rgb("1c1f25"), 1.0)
    t.c = np.clip(t.c * (1 + 0.16 * shade + 0.05 * fbm(132, 4, 80))[..., None], 0, 1)
    rl = np.hypot(lx, ly) + 1e-6
    luz = (-(lx + ly) / rl) / np.sqrt(2)              # borda virada para cima e para a esquerda clareia
    bev = ss(3.5, 0.5, e)
    t.full(rgb("5a606c"), bev * np.clip(luz, 0, 1) * 0.55)
    t.full(rgb("050608"), bev * np.clip(-luz, 0, 1) * 0.5)
    # núcleos longe uns dos outros
    nucs = []
    for i in rng.permutation(len(cents)):
        if all(np.hypot(*wrap(cents[i] - cents[j])) > 190 for j in nucs):
            nucs.append(i)
        if len(nucs) == 4:
            break
    dn = np.full((N, N), 1e9)
    for j in nucs:
        dn = np.minimum(dn, np.hypot(wrap(XX + 0.5 - cents[j][0]), wrap(YY + 0.5 - cents[j][1])))
    junta = aa(e - 1.6)
    t.full(rgb("08080a"), junta)
    perto = ss(150, 20, dn)
    t.full(rgb("ff3a22"), np.exp(-(e / 2.4) ** 2) * (0.12 + 0.3 * perto))
    t.full(rgb("ff4a2a"), aa(e - 0.75) * (0.6 + 0.4 * perto))
    br = Brilho()
    br.put(np.maximum(aa(e - 0.8), np.exp(-(e / 1.4) ** 2) * 0.6), np.clip(dn / 220.0, 0, 1), np.zeros((N, N)))
    for j in nucs:
        cx, cy = cents[j]

        def miolo(dx, dy):
            rr = np.hypot(dx, dy / f)
            ring = aa(np.abs(rr - inr * 0.74) - 2.2)
            disk = np.exp(-(rr / (inr * 0.42)) ** 2)
            an = np.arctan2(dy, dx)
            ribs = aa(np.abs(((an * 3 / np.pi) % 1.0) - 0.5) * rr * 2.0 - 1.0) * (rr > inr * 0.38) * (rr < inr * 0.68)
            return ring, disk, ribs, rr

        def cov_ring(dx, dy):
            return miolo(dx, dy)[0]

        def cov_disk(dx, dy):
            ring, disk, ribs, rr = miolo(dx, dy)
            return np.clip(disk * 1.2, 0, 1)

        def cov_ribs(dx, dy):
            return miolo(dx, dy)[2] * 0.85

        h = inr * 1.1
        t.stamp(cx, cy, inr * 2.6, lambda dx, dy: np.exp(-(np.hypot(dx, dy / f) / (inr * 1.25)) ** 2) * 0.45, rgb("ff3a1e"))
        t.stamp(cx, cy, h, lambda dx, dy: aa(np.hypot(dx, dy / f) - inr * 0.9), rgb("0c0d10"))
        t.stamp(cx, cy, h, cov_ribs, rgb("8a2a1e"))
        t.stamp(cx, cy, h, cov_ring, rgb("ff4a2a"))
        t.stamp(cx, cy, h, cov_disk, rgb("ffd2a0"))

        def gl(dx, dy):
            ring, disk, ribs, rr = miolo(dx, dy)
            return np.maximum(np.maximum(ring, disk), ribs * 0.5), np.clip(np.hypot(dx, dy) / 220.0, 0, 1)

        br.stamp(cx, cy, h, gl, 0.0)
    # mira: ponto e sextavado (parado), três arcos (gira), sextavado que cresce (onda)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    hx = np.maximum(np.abs(v), np.abs(u) * 0.866025 + np.abs(v) * 0.5)
    mr = aa((r - 0.03) / px) + aa((np.abs(hx - 0.26) - 0.007) / px)
    seg = ((a % (TAU / 3)) / (TAU / 3))
    mg = aa((np.abs(r - 0.55) - 0.012) / px) * (seg < 0.62)
    mg = np.maximum(mg, aa((np.abs(r - 0.6) - 0.005) / px) * (seg < 0.62) * (seg > 0.05))
    mb = aa((np.abs(hx - 0.72) - 0.01) / px)
    return t, br, mira_img(mr, mg, mb)


def _gas_cor(q):
    """cor do gás pela distância ao horizonte (0 perto, 1 longe): branco quente, laranja, vermelho, violeta"""
    xs = [0.0, 0.18, 0.45, 0.75, 1.0]
    cs = np.array([rgb("fff2d0"), rgb("ffb24a"), rgb("ff5a1e"), rgb("b01e3c"), rgb("4a1a8a")])
    return np.dstack([np.interp(q, xs, cs[:, i]) for i in range(3)])


def singularidade():
    """KSVK SINGULARIDADE: espaço negro com buracos negros cercados de gás quente em espiral (branco, laranja, vermelho
    e violeta) e o anel de luz em volta do horizonte; o gás gira sem parar"""
    rng = np.random.default_rng(141)
    t = Tela(rgb("040308"), 1.0)
    neb = fbm(142, 1, 9)
    neb2 = fbm(143, 2, 20)
    t.full(rgb("2a0f4a"), np.clip(neb * 0.22, 0, 0.4))
    t.full(rgb("0a2a4a"), np.clip(neb2 * 0.16, 0, 0.3))
    br = Brilho()
    for _ in range(240):
        cx, cy = rng.uniform(0, N, 2)
        rr = rng.uniform(0.35, 0.85)
        t.stamp(cx, cy, 3, lambda dx, dy, rr=rr: aa(np.hypot(dx, dy) - rr), rgb("dfe6ff"), rng.uniform(0.3, 0.9))
    bur = []
    for R in (58.0, 44.0, 34.0, 26.0, 20.0):
        for _ in range(4000):
            c = rng.uniform(0, N, 2)
            if all(np.hypot(*wrap(c - np.array(o[:2]))) > (R + o[2]) * 2.15 for o in bur):
                bur.append((c[0], c[1], R))
                break
    k = 2.3
    for (cx, cy, R) in bur:
        off = rng.uniform(0, TAU)

        def gas(dx, dy, R=R, off=off):
            rr = np.hypot(dx, dy) + 1e-6
            an = np.arctan2(dy, dx)
            phi = an + k * np.log(rr / R) + off
            band = 0.5 + 0.5 * np.cos(2 * phi + 0.6 * np.sin(5 * phi))
            fine = 0.5 + 0.5 * np.cos(9 * phi + 3 * np.log(rr / R))
            rad = np.exp(-((rr - 1.6 * R) / (0.95 * R)) ** 2) * ss(R * 0.98, R * 1.12, rr) * ss(R * 3.0, R * 2.3, rr)
            dens = rad * (0.3 + 0.7 * band) * (0.72 + 0.28 * fine)
            return dens, phi, rr

        half = R * 3.0

        def cor_gas(dx, dy, R=R):
            dens, phi, rr = gas(dx, dy)
            q = np.clip((rr - R) / (1.7 * R), 0, 1)
            return np.clip(dens * 1.35, 0, 1), _gas_cor(q)

        stamp_rgb(t, cx, cy, half, cor_gas)
        t.stamp(cx, cy, half, lambda dx, dy, R=R: np.exp(-((np.hypot(dx, dy) - R) / (0.16 * R)) ** 2) * 0.5, rgb("ffb060"))
        t.stamp(cx, cy, half, lambda dx, dy, R=R: aa(np.hypot(dx, dy) - R * 0.97), rgb("000000"))
        t.stamp(cx, cy, half, lambda dx, dy, R=R: np.exp(-((np.hypot(dx, dy) - R * 1.02) / 1.3) ** 2), rgb("fff2d8"))

        def gl(dx, dy, R=R):
            dens, phi, rr = gas(dx, dy)
            ring = np.exp(-((rr - R * 1.02) / 1.8) ** 2)
            return np.maximum(np.clip(dens * 1.3, 0, 1), ring), (phi / TAU) % 1.0

        br.stamp(cx, cy, half, gl, 0.0)
    # mira: ponto e anel de luz (parado), dois braços de espiral (gira), halo do anel (respira)
    dx, dy, r, a = mira_polar()
    px = 2.0 / M
    mr = aa((r - 0.03) / px) + aa((np.abs(r - 0.28) - 0.008) / px)
    kk = 2.0
    phi = a + kk * np.log(np.maximum(r, 1e-3) / 0.3)
    ph2 = (2 * phi + np.pi) % TAU - np.pi
    dist = np.abs(ph2) / 2 * r / np.sqrt(1 + kk * kk)
    mg = aa((dist - 0.007 * (1.4 - r)) / px) * ss(0.3, 0.36, r) * ss(0.88, 0.62, r)
    mb = np.exp(-((r - 0.3) / 0.05) ** 2) * 0.75
    return t, br, mira_img(mr, mg, mb)


def frequencia():
    """M870 FREQUÊNCIA: preto fosco de caixa de som (tela de furinhos) com faixas de equalizador de LEDs, do ciano ao
    magenta, e uma onda sonora; as barras sobem e descem como se a arma tocasse música"""
    rng = np.random.default_rng(151)
    t = Tela(rgb("17171d"), 1.0)
    pxh = N / 64.0
    pyh = N / 74.0
    gy = (YY + 0.5) / pyh
    row = np.floor(gy)
    fx = ((XX + 0.5) / pxh + (row % 2) * 0.5) % 1.0 - 0.5
    fy = gy % 1.0 - 0.5
    furo = np.hypot(fx * pxh, fy * pyh)
    t.full(rgb("26262e"), aa(np.abs(furo - 2.6) - 0.6) * 0.6)
    t.full(rgb("050507"), aa(furo - 2.1))
    br = Brilho()
    grad = lambda g: np.dstack([np.interp(g, [0, 0.5, 1], [0.31, 0.6, 1.0]), np.interp(g, [0, 0.5, 1], [0.89, 0.36, 0.24]),
                                np.interp(g, [0, 0.5, 1], [1.0, 1.0, 0.78])])
    for bi, (y0, desce) in enumerate([(36.0, False), (300.0, True)]):
        nseg = 20
        hgt = nseg * 8.0
        painel = ss(2, 0, np.maximum(np.abs(wrap(YY + 0.5 - (y0 + hgt / 2))) - hgt / 2 - 4, 0))
        t.full(rgb("09090c"), painel)
        cols = (XX + 0.5) // 16.0
        lx = (XX + 0.5) % 16.0 - 8.0
        ly = wrap(YY + 0.5 - y0) % N
        seg = np.floor(ly / 8.0)
        sy = ly % 8.0 - 4.0
        dentro = (seg >= 0) & (seg < nseg)
        led = aa(np.maximum(np.abs(lx) - 6.0, np.abs(sy) - 3.0) + 0.0) * dentro
        g = (seg + 0.5) / nseg
        g = np.where(desce, g, 1.0 - g)
        gc = np.clip(g, 0, 1)
        cc = grad(gc)
        t.c = t.c * (1 - led[..., None]) + (cc * 0.24 + 0.03) * led[..., None]
        colb = rng.random(32)
        b = colb[cols.astype(int) % 32]
        br.put(led, gc, b)
    # onda sonora entre as faixas (sempre acesa: fase 0)
    xs_ = (XX + 0.5) / N * TAU
    yw = 264.0 + 16 * np.sin(3 * xs_) * (0.6 + 0.4 * np.sin(2 * xs_ + 1)) + 6 * np.sin(11 * xs_ + 0.5)
    yw2 = 488.0 + 10 * np.sin(4 * xs_ + 2) + 4 * np.sin(13 * xs_)
    dw = np.minimum(np.abs(wrap(YY + 0.5 - yw)), np.abs(wrap(YY + 0.5 - yw2)))
    t.full(rgb("4fe3ff"), np.exp(-(dw / 2.5) ** 2) * 0.35)
    t.full(rgb("e8fbff"), aa(dw - 0.7))
    br.put(np.maximum(aa(dw - 0.9), np.exp(-(dw / 2.0) ** 2) * 0.5) * 0.8, np.zeros((N, N)), np.full((N, N), 0.5))
    # mira: ponto e colchetes (parado), equalizador redondo (gira), anel que cresce (onda)
    dx, dy, r, a = mira_polar()
    px = 2.0 / M
    an = np.abs(((a + np.pi / 2) % np.pi) - np.pi / 2)          # 0 nos lados (esquerda e direita)
    mr = aa((r - 0.03) / px) + aa((np.abs(r - 0.28) - 0.007) / px) * (an < 0.7)
    nb = 48
    kk = np.round((a % TAU) / (TAU / nb))
    da = np.abs(((a % TAU) - kk * TAU / nb + np.pi) % TAU - np.pi) * r
    rng2 = np.random.default_rng(15)
    Ls = rng2.uniform(0.06, 0.22, nb + 1)
    Ls[nb] = Ls[0]
    ll = Ls[kk.astype(int)]
    mg = aa((da - 0.011) / px) * (r > 0.45) * (r < 0.45 + ll)
    mb = aa((np.abs(r - 0.4) - 0.01) / px)
    return t, br, mira_img(mr, mg, mb)


def labirinto():
    """SERRADA LABIRINTO: obsidiana polida com um labirinto de ouro incrustado (sem fim: continua do outro lado); a luz
    entra pelo labirinto e corre por todos os caminhos ao mesmo tempo"""
    rng = np.random.default_rng(161)
    t = Tela(rgb("0c0b10"), 1.0)
    t.c = np.clip(t.c * (1 + 0.25 * fbm(162, 2, 30))[..., None], 0, 1)
    n = 16
    cel = N / n
    vis = np.zeros((n, n), bool)
    prof = np.zeros((n, n))
    grau = np.zeros((n, n), int)
    edges = []
    stack = [(0, 0)]
    vis[0, 0] = True
    while stack:
        i, j = stack[-1]
        viz = [((i + di) % n, (j + dj) % n, di, dj) for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        viz = [w for w in viz if not vis[w[0], w[1]]]
        if not viz:
            stack.pop()
            continue
        a, b, di, dj = viz[rng.integers(len(viz))]
        vis[a, b] = True
        prof[a, b] = prof[i, j] + 1
        grau[i, j] += 1
        grau[a, b] += 1
        edges.append((i, j, di, dj, a, b))
        stack.append((a, b))
    mx = prof.max()
    segs = []
    for (i, j, di, dj, a, b) in edges:
        x0, y0 = (i + 0.5) * cel, (j + 0.5) * cel
        segs.append((x0, y0, x0 + di * cel, y0 + dj * cel, prof[i, j] / mx, prof[a, b] / mx, 0))
    D, V, ID = segs_field(segs, 7.0)
    t.full(rgb("050407"), aa(D - 5.4))
    ouro = np.clip(rgb("c99a3e")[None, None, :] * (1 + 0.12 * fbm(164, 8, 120))[..., None], 0, 1)
    cov = aa(D - 4.3)
    t.c = t.c * (1 - cov[..., None]) + ouro * cov[..., None]
    t.full(rgb("ffe6a8"), aa(D - 1.1) * 0.55)
    br = Brilho()
    br.put(np.maximum(aa(D - 1.6), np.exp(-(D / 3.0) ** 2) * 0.5), V, np.zeros((N, N)))
    # pontas sem saída: tachinha redonda
    for i in range(n):
        for j in range(n):
            if grau[i, j] == 1:
                cx, cy = (i + 0.5) * cel, (j + 0.5) * cel
                t.stamp(cx, cy, 9, lambda dx, dy: aa(np.hypot(dx, dy) - 6.0), rgb("e8c070"))
                t.stamp(cx, cy, 9, lambda dx, dy: aa(np.hypot(dx + 1.6, dy + 1.6) - 2.0) * 0.8, rgb("fff2d0"))
                br.stamp(cx, cy, 9, lambda dx, dy, g=prof[i, j] / mx: (np.exp(-(np.hypot(dx, dy) / 4.5) ** 2), g), 0.0)
    # mira: ponto e anel (parado), labirinto redondo (gira), anel com quatro portas (respira)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    an = a % TAU
    mr = aa((r - 0.03) / px) + aa((np.abs(r - 0.15) - 0.006) / px)
    mg = np.zeros((M, M))
    for (rr, gaps) in ((0.32, [0.3]), (0.47, [1.9, 4.4]), (0.62, [0.9, 3.3, 5.2])):
        ring = aa((np.abs(r - rr) - 0.008) / px)
        for g0 in gaps:
            dd = np.abs((an - g0 + np.pi) % TAU - np.pi) * rr
            ring = ring * np.clip((dd - 0.035) / px, 0, 1)
        mg = np.maximum(mg, ring)
    for (r0, r1, ang) in ((0.32, 0.47, 1.2), (0.32, 0.47, 3.9), (0.47, 0.62, 0.2), (0.47, 0.62, 2.6), (0.47, 0.62, 4.9)):
        mg = np.maximum(mg, aa((seg_dist(u, v, np.cos(ang) * r0, np.sin(ang) * r0, np.cos(ang) * r1, np.sin(ang) * r1) - 0.008) / px))
    mb = aa((np.abs(r - 0.8) - 0.008) / px)
    for g0 in (0.0, np.pi / 2, np.pi, 1.5 * np.pi):
        mb = mb * np.clip((np.abs((an - g0 + np.pi) % TAU - np.pi) * 0.8 - 0.05) / px, 0, 1)
    return t, br, mira_img(mr, mg, mb)


def engrenagem():
    """SAIGA ENGRENAGEM: aço azulado escovado com engrenagens de latão, cobre e aço que se encaixam dente com dente; a
    luz âmbar corre pelos dentes de cada engrenagem, umas para um lado e outras para o outro, como se girassem"""
    rng = np.random.default_rng(231)
    t = Tela(rgb("141820"), 1.0)
    linhas = np.convolve(rng.normal(size=N * 3), np.ones(4) / 4.0, "same")[N:2 * N]
    t.c = np.clip(t.c * (1.0 + 0.08 * linhas[None, :] + 0.05 * fbm(232, 2, 60))[..., None], 0, 1)
    md = 5.0                                          # módulo (passo dos dentes)
    eng = []                                          # (x, y, R, n, fase, sentido)

    def cabe(x, y, R):
        return all(np.hypot(*wrap(np.array([x - e[0], y - e[1]]))) > R + e[2] + 2 * md + 3 for e in eng)

    n0 = 18
    eng.append((N * 0.5, N * 0.5, n0 * md / 2, n0, 0.0, 1.0))
    tries = 0
    while len(eng) < 11 and tries < 3000:
        tries += 1
        pa = eng[rng.integers(len(eng))]
        n = int(rng.choice([10, 12, 14, 16, 20, 24]))
        R = n * md / 2
        al = rng.uniform(0, TAU)
        x = pa[0] + np.cos(al) * (pa[2] + R)
        y = pa[1] + np.sin(al) * (pa[2] + R)
        if not all(np.hypot(*wrap(np.array([x - e[0], y - e[1]]))) > R + e[2] + 2 * md + 3 for e in eng if e is not pa):
            continue
        fase = al + np.pi - (pa[3] * (al - pa[4]) + np.pi) / n
        eng.append((x, y, R, n, fase, -pa[5]))
    for _ in range(400):                              # algumas soltas nos vãos
        n = int(rng.choice([8, 10, 12]))
        R = n * md / 2
        x, y = rng.uniform(0, N, 2)
        if cabe(x, y, R):
            eng.append((x, y, R, n, rng.uniform(0, TAU), 1.0 if rng.random() < 0.5 else -1.0))
    metais = [rgb("c9a04a"), rgb("c87a4a"), rgb("9aa3ad"), rgb("b8903e")]
    br = Brilho()
    for k, (cx, cy, R, n, fase, sent) in enumerate(eng):
        cor = metais[k % len(metais)]
        nesp = 5 if n >= 14 else 4

        def forma(dx, dy, R=R, n=n, fase=fase, nesp=nesp):
            rr = np.hypot(dx, dy)
            th = np.arctan2(dy, dx)
            s = np.clip(1.7 * np.sin(n * (th - fase)), -1, 1)
            sdf = rr - (R + md * 0.95 * s)
            ae = (th - fase) % (TAU / nesp)
            ang = np.minimum(ae, TAU / nesp - ae) * rr
            furo = (rr > R * 0.36) & (rr < R - md * 1.9) & (ang > R * 0.13 + 1.5)
            furo_c = aa(np.maximum(np.maximum(R * 0.36 - rr, rr - (R - md * 1.9)), R * 0.13 + 1.5 - ang))
            eixo = aa(rr - R * 0.13)
            return sdf, furo_c, eixo, rr, th

        half = R + md + 3

        def corpo(dx, dy):
            sdf, furo_c, eixo, rr, th = forma(dx, dy)
            return aa(sdf) * (1 - furo_c) * (1 - eixo)

        t.stamp(cx + 2.0, cy + 2.5, half, lambda dx, dy: corpo(dx, dy) * 0.6, rgb("07080b"))       # sombra
        t.stamp(cx, cy, half, corpo, cor)

        def luz(dx, dy, R=R):
            sdf, furo_c, eixo, rr, th = forma(dx, dy)
            sh = np.clip(-(dx + dy) / (np.hypot(dx, dy) + 1e-6), -1, 1)
            return aa(sdf) * (1 - furo_c) * (1 - eixo) * np.clip(sh, 0, 1) * 0.35 * ss(R * 0.5, R, rr)

        t.stamp(cx, cy, half, luz, rgb("fff2d0"))
        t.stamp(cx, cy, half, lambda dx, dy: aa(np.abs(forma(dx, dy)[3] - R * 0.36) - 1.0) * aa(forma(dx, dy)[0]) * 0.7, cor * 0.45)
        t.stamp(cx, cy, half, lambda dx, dy, R=R: aa(np.abs(np.hypot(dx, dy) - R * 0.2) - 1.3) * 0.9, cor * 0.5 + 0.5)
        kk = max(1, int(round(TAU * R / 70.0)))

        def gl(dx, dy, sent=sent, kk=kk, R=R):
            sdf, furo_c, eixo, rr, th = forma(dx, dy)
            borda = np.exp(-(sdf / 1.4) ** 2) * (1 - furo_c)
            anel = np.exp(-((rr - R * 0.36) / 1.2) ** 2) * 0.6
            g = (th / TAU) * kk
            g = g if sent > 0 else -g
            return np.maximum(borda, anel), g % 1.0

        br.stamp(cx, cy, half, gl, 0.0)
    # mira: ponto e anel (parado), engrenagem (gira), quatro marcas (pulsam)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((r - 0.03) / px) + aa((np.abs(r - 0.16) - 0.006) / px)
    s = np.clip(1.7 * np.sin(16 * a), -1, 1)
    sdf = r - (0.52 + 0.045 * s)
    mg = aa((np.abs(sdf) - 0.006) / px * 0.7) + aa((np.abs(r - 0.4) - 0.006) / px)
    mb = np.zeros((M, M))
    for k in range(4):
        an = k * TAU / 4 + TAU / 8
        uu = np.cos(an) * u + np.sin(an) * v
        vv = -np.sin(an) * u + np.cos(an) * v
        mb = np.maximum(mb, aa(np.maximum(np.abs(vv) - 0.012, np.abs(uu - 0.78) - 0.06) / px))
    return t, br, mira_img(mr, mg, mb)


def radioativa():
    """AA-12 RADIOATIVA: metal escuro coberto de gosma verde-limão que escorre em gotas grossas, com bolhas; a gosma
    brilha e a luz desce pelas gotas"""
    rng = np.random.default_rng(181)
    t = Tela(rgb("1a1d1a"), 1.0)
    t.c = np.clip(t.c * (1 + 0.18 * fbm(182, 3, 80))[..., None], 0, 1)
    br = Brilho()
    sdf = np.full((N, N), 1e9)
    G = np.zeros((N, N))
    B = np.zeros((N, N))

    def smin(a, b, k):
        h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
        return b * (1 - h) + a * h - k * h * (1 - h)

    for bi, y0 in enumerate((40.0, 296.0)):
        dyb = wrap(YY + 0.5 - y0)
        borda = 9.0 + 4.0 * np.sin(TAU * (XX + 0.5) / N * 5 + bi) + 2.5 * np.sin(TAU * (XX + 0.5) / N * 13 + 2 * bi)
        banda = np.maximum(-dyb - 12.0, dyb - borda)
        sb = (bi * 0.37 + 0.11) % 1.0
        sel = banda < sdf
        G = np.where(sel, 0.0, G)
        B = np.where(sel, sb, B)
        sdf = np.minimum(sdf, banda)
        xs = np.sort(rng.uniform(0, N, 13))
        for x0 in xs:
            L = rng.uniform(40, 175)
            w = rng.uniform(3.5, 7.5)
            dxp = wrap(XX + 0.5 - x0)
            yy = dyb
            tt = np.clip(yy / L, 0, 1)
            wob = 1.5 * np.sin(yy * 0.08 + x0)
            cap = np.hypot(dxp - wob * (1 - tt), yy - tt * L) - w * (0.8 + 0.25 * tt)
            bulbo = np.hypot(dxp, yy - L) - w * 1.45
            gota = np.minimum(cap, bulbo)
            b = rng.random()
            sel = gota < sdf - 0.5
            G = np.where(sel, np.clip(yy / (L + w * 1.45), 0, 1), G)
            B = np.where(sel, b, B)
            sdf = smin(sdf, gota, 5.0)
    cov = aa(sdf)
    inner = ss(0.0, -7.0, sdf)
    col = rgb("3f7a0c")[None, None, :] * (1 - inner[..., None]) + rgb("b4ff2e")[None, None, :] * inner[..., None]
    t.c = t.c * (1 - cov[..., None]) + col * cov[..., None]
    # bolhas dentro da gosma
    ys, xs_ = np.nonzero(sdf < -4.0)
    for _ in range(70):
        k = rng.integers(len(ys))
        cx, cy = xs_[k] + 0.5, ys[k] + 0.5
        rr = rng.uniform(1.4, 3.6)
        t.stamp(cx, cy, 6, lambda dx, dy, rr=rr: aa(np.abs(np.hypot(dx, dy) - rr) - 0.55), rgb("e8ffb0"), 0.8)
        t.stamp(cx, cy, 6, lambda dx, dy, rr=rr: aa(np.hypot(dx + rr * 0.4, dy + rr * 0.4) - rr * 0.3), rgb("ffffff"), 0.9)
    br.put(cov * (0.55 + 0.45 * inner), G, B)
    # mira: núcleo (parado), três órbitas com elétrons (giram), brilho do núcleo (pulsa)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((r - 0.045) / px)
    mg = np.zeros((M, M))
    for k in range(3):
        an = k * np.pi / 3
        x = np.cos(an) * u + np.sin(an) * v
        y = -np.sin(an) * u + np.cos(an) * v
        ea, eb = 0.64, 0.21
        f = (x / ea) ** 2 + (y / eb) ** 2 - 1
        gr = np.hypot(2 * x / ea ** 2, 2 * y / eb ** 2) + 1e-6
        mg = np.maximum(mg, aa((np.abs(f) / gr - 0.007) / px))
        q = 1.1 + k * 2.1
        ex, ey = ea * np.cos(q), eb * np.sin(q)
        mg = np.maximum(mg, aa((np.hypot(x - ex, y - ey) - 0.03) / px))
    mb = np.exp(-(r / 0.1) ** 2) * 0.9
    return t, br, mira_img(mr, mg, mb)


def diamante():
    """M9 DIAMANTE ROSA: pavê de pedras rosa lapidadas presas em ouro rosé (cada pedra com facetas e reflexo); as pedras
    faíscam cada uma no seu tempo"""
    rng = np.random.default_rng(191)
    t = Tela(rgb("c8906a"), 1.0)
    br = Brilho()
    a_ = N / 24.0
    hrow = N / 28.0
    rad = a_ * 0.47
    for row in range(28):
        for col in range(24):
            cx = (col + 0.5 * (row % 2) + 0.25) * a_
            cy = (row + 0.5) * hrow
            tom = rgb("ff6fb0") * rng.uniform(0.82, 1.08) + rng.uniform(-0.04, 0.04, 3)
            ph = rng.uniform(0, TAU)
            b = rng.random()

            def pedra(dx, dy, tom=tom, ph=ph):
                rr = np.hypot(dx, dy) / rad
                an = np.arctan2(dy, dx)
                fac = 0.78 + 0.22 * np.sign(np.cos(8 * an + ph)) * (rr > 0.45)
                mesa = (np.maximum(np.abs(dx), np.abs(dy)) * 0.92 + 0.38 * np.minimum(np.abs(dx), np.abs(dy)) < rad * 0.45)
                lum = (0.72 + 0.35 * (1 - rr ** 2)) * fac * np.where(mesa, 1.12, 1.0)
                c = np.clip(tom[None, None, :] * lum[..., None], 0, 1)
                return aa(np.hypot(dx, dy) - rad), c

            stamp_rgb(t, cx, cy, rad + 2, pedra)
            t.stamp(cx, cy, rad + 2, lambda dx, dy: aa(np.abs(np.hypot(dx, dy) - rad) - 0.5) * 0.7, rgb("7a3a52"))
            t.stamp(cx, cy, rad + 2, lambda dx, dy: aa(np.hypot(dx + rad * 0.35, dy + rad * 0.35) - rad * 0.2), rgb("fff4fa"), 0.9)
            br.stamp(cx, cy, rad + 2, lambda dx, dy: (np.maximum(np.exp(-(np.hypot(dx + rad * 0.35, dy + rad * 0.35) / (rad * 0.32)) ** 2),
                                                                aa(np.hypot(dx, dy) - rad) * 0.25), 0.5), b)
            # garras de ouro rosé entre as pedras
            for (gx, gy) in ((cx + a_ / 2, cy), (cx + a_ / 4, cy + hrow / 2)):
                t.stamp(gx, gy, 4, lambda dx, dy: aa(np.hypot(dx, dy) - 1.7), rgb("f0c8a0"))
                t.stamp(gx, gy, 4, lambda dx, dy: aa(np.hypot(dx + 0.6, dy + 0.6) - 0.7), rgb("fff0e0"), 0.8)
    # mira: ponto e octógono pequeno (parado), lapidação vista de cima (gira), quatro brilhos (piscam)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M

    def oct_pts(R, off=0.0):
        return [(np.cos(off + k * TAU / 8) * R, np.sin(off + k * TAU / 8) * R) for k in range(8)]

    mr = aa((r - 0.03) / px)
    po = oct_pts(0.12, TAU / 16)
    for k in range(8):
        mr = np.maximum(mr, aa((seg_dist(u, v, *po[k], *po[(k + 1) % 8]) - 0.006) / px))
    out = oct_pts(0.58, TAU / 16)
    inn = oct_pts(0.32, 0.0)
    mg = np.zeros((M, M))
    for k in range(8):
        mg = np.maximum(mg, aa((seg_dist(u, v, *out[k], *out[(k + 1) % 8]) - 0.007) / px))
        mg = np.maximum(mg, aa((seg_dist(u, v, *out[k], *inn[k]) - 0.005) / px))
        mg = np.maximum(mg, aa((seg_dist(u, v, *out[k], *inn[(k + 1) % 8]) - 0.005) / px))
        mg = np.maximum(mg, aa((seg_dist(u, v, *inn[k], *inn[(k + 1) % 8]) - 0.005) / px))
    mb = np.zeros((M, M))
    for k in range(4):
        an = k * TAU / 4 + TAU / 8
        mb = np.maximum(mb, estrela4(u, v, np.cos(an) * 0.78, np.sin(an) * 0.78, 0.09, 0.009, px))
    return t, br, mira_img(mr, mg, mb)


def fractal():
    """CZ 75 FRACTAL: laca verde-petróleo com triângulos de ouro que se repetem dentro de si mesmos (cada um guarda três
    menores, e assim por diante); a luz entra do triângulo maior para os menores"""
    rng = np.random.default_rng(221)
    t = Tela(rgb("0d3b3e"), 1.0)
    t.c = np.clip(t.c * (1 + 0.1 * fbm(222, 2, 40))[..., None], 0, 1)
    L = N / 3.0
    h = N / 4.0
    tris = []
    for rw in range(4):
        off = (rw % 2) * L / 2
        for c in range(3):
            x0 = c * L + off
            tris.append(((x0, (rw + 1) * h), (x0 + L, (rw + 1) * h), (x0 + L / 2, rw * h)))
            tris.append(((x0 + L / 2, rw * h), (x0 + 1.5 * L, rw * h), (x0 + L, (rw + 1) * h)))
    niv = [[] for _ in range(5)]
    furos = [[] for _ in range(3)]

    def sub(p0, p1, p2, lv, ident):
        if lv == 0:
            for (a, b) in ((p0, p1), (p1, p2), (p2, p0)):
                niv[0].append((a[0], a[1], b[0], b[1], 0.0, 0.0, ident))
        if lv >= 4:
            return
        m01 = ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2)
        m12 = ((p1[0] + p2[0]) / 2, (p1[1] + p2[1]) / 2)
        m20 = ((p2[0] + p0[0]) / 2, (p2[1] + p0[1]) / 2)
        g = (lv + 1) / 5.0
        for (a, b) in ((m01, m12), (m12, m20), (m20, m01)):
            niv[lv + 1].append((a[0], a[1], b[0], b[1], g, g, ident))
        if lv < 3:
            furos[min(lv, 2)].append((m01, m12, m20))
        sub(p0, m01, m20, lv + 1, ident)
        sub(m01, p1, m12, lv + 1, ident)
        sub(m20, m12, p2, lv + 1, ident)

    for k, (p0, p1, p2) in enumerate(tris):
        sub(p0, p1, p2, 0, k)
    # miolos vazados mais escuros (dá a profundidade)
    for lv, lst in enumerate(furos):
        idx, _ = tri_raster(lst, None)
        t.full(rgb("072628"), (idx >= 0) * (0.55 - 0.15 * lv))
    br = Brilho()
    larg = [1.9, 1.35, 1.0, 0.75, 0.55]
    ids = rng.random(len(tris))
    for lv in range(5):
        D, V, ID = segs_field(niv[lv], 4.0)
        t.full(rgb("e2b24e") * (1.0 - 0.06 * lv), aa(D - larg[lv]))
        m = np.maximum(aa(D - larg[lv] * 1.2), np.exp(-(D / (larg[lv] * 1.6)) ** 2) * 0.5)
        br.put(m, np.full((N, N), lv / 5.0 + 0.05), ids[ID.astype(int)])
    # mira: ponto e triângulo pequeno (parado), triângulo que se repete (gira), triângulo invertido que cresce (onda)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M

    def tri_pts(R, rot):
        return [(np.cos(rot + k * TAU / 3) * R, np.sin(rot + k * TAU / 3) * R) for k in range(3)]

    def contorno(ps, w):
        m = np.zeros((M, M))
        for k in range(3):
            m = np.maximum(m, aa((seg_dist(u, v, *ps[k], *ps[(k + 1) % 3]) - w) / px))
        return m

    mr = aa((r - 0.03) / px) + contorno(tri_pts(0.12, -np.pi / 2), 0.005)
    mg = np.zeros((M, M))

    def sier(ps, lv):
        nonlocal mg
        mg = np.maximum(mg, contorno(ps, 0.007 if lv == 0 else 0.005))
        if lv >= 3:
            return
        m = [((ps[i][0] + ps[(i + 1) % 3][0]) / 2, (ps[i][1] + ps[(i + 1) % 3][1]) / 2) for i in range(3)]
        sier([ps[0], m[0], m[2]], lv + 1)
        sier([m[0], ps[1], m[1]], lv + 1)
        sier([m[2], m[1], ps[2]], lv + 1)

    sier(tri_pts(0.62, -np.pi / 2), 0)
    mb = contorno(tri_pts(0.8, np.pi / 2), 0.008)
    return t, br, mira_img(mr, mg, mb)


def opala():
    """P320 OPALA: opala negra com um mosaico de lampejos de cor (azul, verde, laranja, rosa e violeta) separados por
    veios escuros; as cores mudam e faíscam como na pedra de verdade"""
    rng = np.random.default_rng(201)
    t = Tela(rgb("070a12"), 1.0)
    wx = XX + 0.5 + 10 * fbm(202, 2, 14)
    wy = YY + 0.5 + 10 * fbm(203, 2, 14)
    npt = 110
    P = rng.uniform(0, N, (npt, 2))
    d1 = np.full((N, N), 1e9)
    d2 = np.full((N, N), 1e9)
    cid = np.zeros((N, N), int)
    for i, (x, y) in enumerate(P):
        d = np.hypot(wrap(wx - x), wrap(wy - y))
        nd2 = np.where(d < d1, d1, np.minimum(d2, d))
        cid = np.where(d < d1, i, cid)
        d1 = np.minimum(d1, d)
        d2 = nd2
    pal = np.array([rgb("2a7bff"), rgb("2aff8a"), rgb("ff8a2a"), rgb("ff4fa8"), rgb("9a4fff"), rgb("2ae0ff"), rgb("c8ff3a")])
    h1 = pal[rng.integers(len(pal), size=npt)]
    h2 = pal[rng.integers(len(pal), size=npt)]
    bri = rng.random(npt) ** 1.3 * 0.8 + 0.2
    th = rng.uniform(0, TAU, npt)
    gx = wrap(XX + 0.5 - P[cid, 0]) * np.cos(th[cid]) + wrap(YY + 0.5 - P[cid, 1]) * np.sin(th[cid])
    kk = np.clip(0.5 + gx / 30.0, 0, 1)[..., None]
    grao = np.clip(0.75 + 0.35 * fbm(204, 30, 160), 0, 1.2)
    lamp = np.clip(0.55 + 0.45 * fbm(205, 3, 30) + 0.25 * (rng.random(npt)[cid] - 0.5), 0.1, 1.0) ** 1.6
    borda = ss(0.8, 4.5, d2 - d1)
    m = np.clip(bri[cid] * lamp * grao * borda, 0, 1)
    col = h1[cid] * (1 - kk) + h2[cid] * kk
    t.c = t.c * (1 - m[..., None]) + col * m[..., None]
    t.full(rgb("ffffff"), np.clip((lamp * grao - 0.95) * 5, 0, 1) * borda * 0.35)
    br = Brilho()
    br.put(m * 0.9, np.clip(lamp, 0, 1), (cid * 0.618 + 0.2) % 1.0)
    # mira: ponto e anel (parado), seis crescentes (giram, arco-íris), halo (pulsa)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((r - 0.03) / px) + aa((np.abs(r - 0.25) - 0.006) / px)
    mg = np.zeros((M, M))
    for k in range(6):
        an = k * TAU / 6
        cx, cy = np.cos(an) * 0.55, np.sin(an) * 0.55
        c1 = np.hypot(u - cx, v - cy) - 0.09
        c2 = np.hypot(u - cx * 1.12, v - cy * 1.12) - 0.08
        mg = np.maximum(mg, aa(np.maximum(c1, -c2) / px))
    mb = np.exp(-((r - 0.25) / 0.06) ** 2) * 0.7
    return t, br, mira_img(mr, mg, mb)


def radar():
    """MAKAROV RADAR: tela verde de radar com escopos redondos (anéis, cruz, marcas e alvos) sobre grade fina; o feixe
    gira em cada escopo deixando rastro"""
    rng = np.random.default_rng(211)
    t = Tela(rgb("04110a"), 1.0)
    dl = np.minimum(8.0 - np.abs((XX + 0.5) % 16.0 - 8.0), 8.0 - np.abs((YY + 0.5) % 16.0 - 8.0))
    t.full(rgb("123a22"), aa(dl - 0.45) * 0.55)
    br = Brilho()
    esc = []
    for R in (72.0, 54.0, 42.0, 32.0, 26.0):
        for _ in range(4000):
            c = rng.uniform(0, N, 2)
            if all(np.hypot(*wrap(c - np.array(o[:2]))) > (R + o[2]) * 1.12 + 6 for o in esc):
                esc.append((c[0], c[1], R))
                break
    verde = rgb("3aff8a")
    for k, (cx, cy, R) in enumerate(esc):
        off = rng.random()
        b = rng.random()
        alvos = [(rng.uniform(0.2, 0.9) * R, rng.uniform(0, TAU)) for _ in range(int(rng.integers(2, 5)))]

        def partes(dx, dy, R=R, alvos=alvos):
            rr = np.hypot(dx, dy)
            an = np.arctan2(dy, dx)
            aneis = np.zeros_like(rr)
            for q in (0.33, 0.66, 1.0):
                aneis = np.maximum(aneis, aa(np.abs(rr - R * q) - (0.7 if q == 1.0 else 0.45)))
            cruz = aa(np.minimum(np.abs(dx), np.abs(dy)) - 0.4) * (rr < R)
            tq = np.abs(((an / (TAU / 36)) + 0.5) % 1.0 - 0.5) * (TAU / 36) * rr
            marcas = aa(tq - 0.5) * (rr > R * 0.92) * (rr < R)
            alv = np.zeros_like(rr)
            for (ar, aq) in alvos:
                alv = np.maximum(alv, aa(np.hypot(dx - np.cos(aq) * ar, dy - np.sin(aq) * ar) - 1.8))
            return aneis, cruz, marcas, alv, rr, an

        half = R + 3
        t.stamp(cx, cy, half, lambda dx, dy, R=R: aa(np.hypot(dx, dy) - R), rgb("082a16"), 0.9)
        t.stamp(cx, cy, half, lambda dx, dy: np.maximum(np.maximum(partes(dx, dy)[0], partes(dx, dy)[1] * 0.6), partes(dx, dy)[2]) * 0.8, verde)
        t.stamp(cx, cy, half, lambda dx, dy: partes(dx, dy)[3], rgb("b8ffd0"))

        def gl(dx, dy, R=R, off=off):
            aneis, cruz, marcas, alv, rr, an = partes(dx, dy)
            m = np.maximum(np.maximum(aneis, cruz * 0.7), np.maximum(marcas, alv))
            m = np.maximum(m, aa(rr - R) * 0.35)
            return m, (an / TAU + off) % 1.0

        br.stamp(cx, cy, half, gl, b)
    # mira: ponto, dois anéis e marcas (parado), feixe com rastro (gira), alvos (piscam)
    dx, dy, r, a = mira_polar()
    u, v = dx / (M / 2), dy / (M / 2)
    px = 2.0 / M
    mr = aa((r - 0.03) / px) + aa((np.abs(r - 0.3) - 0.005) / px) + aa((np.abs(r - 0.6) - 0.006) / px)
    tq = np.abs(((a / (TAU / 12)) + 0.5) % 1.0 - 0.5) * (TAU / 12) * r
    mr = np.maximum(mr, aa((tq - 0.006) / px) * (r > 0.66) * (r < 0.74))
    rel = (a % TAU) / TAU                      # o rastro fica logo antes do ângulo 0, onde está o feixe
    mg = (rel ** 8) * ss(0.62, 0.56, r) * ss(0.02, 0.06, r) * 0.6
    lead = np.abs(np.arctan2(np.sin(a), np.cos(a))) * r
    mg = np.maximum(mg, aa((lead - 0.006) / px) * (r < 0.6) * (np.cos(a) > 0))
    mb = np.zeros((M, M))
    for (ar, aq) in ((0.45, 0.8), (0.22, 2.6), (0.5, 4.1)):
        mb = np.maximum(mb, aa((np.hypot(u - np.cos(aq) * ar, v - np.sin(aq) * ar) - 0.022) / px))
    return t, br, mira_img(mr, mg, mb)


LENDARIAS = {"eclipse": eclipse, "prisma": prisma, "magnetica": magnetica, "sintonia": sintonia, "mercurio": mercurio,
             "voltagem": voltagem, "reveillon": reveillon, "constelacao": constelacao, "reliquia": reliquia,
             "nucleo": nucleo, "singularidade": singularidade, "frequencia": frequencia, "labirinto": labirinto,
             "engrenagem": engrenagem, "radioativa": radioativa, "diamante": diamante, "fractal": fractal, "opala": opala,
             "radar": radar}


def main():
    nomes = sys.argv[1:] or (["atlas"] + list(LENDARIAS))
    os.makedirs(OUT, exist_ok=True)
    for n in nomes:
        if n == "atlas":
            p = os.path.join(OUT, "aura_atlas.png")
            atlas().save(p, optimize=True)
            print("ok atlas", os.path.getsize(p))
            continue
        t, b, m = LENDARIAS[n]()
        for im, nome in ((t.img(), "lend_%s.png"), (b.img(), "lend_%s_b.png"), (m, "mira_%s.png")):
            p = os.path.join(OUT, nome % n)
            im.save(p, optimize=True)
            print("ok", nome % n, os.path.getsize(p))


if __name__ == "__main__":
    main()
