#!/usr/bin/env python3
"""Máscaras de bicho de rosto inteiro, lisas e pintadas (raposa, lobo, panda, onça-pintada, coruja e o tigre neon),
feitas em código sob medida para a cabeça do personagem (roda no computador, não vai no jogo).

Cada bicho fica em tools/mascaras_bicho/<nome>.py: a função bicho(L) recebe este módulo (as ferramentas daqui) e
devolve o desenho dele (sólido do focinho/bochechas/testa, contorno da máscara, olhos, orelhas e pintura). Aqui fica o
resto, igual para todos (quadro do rosto de tools/make_acessorios.py: origem no meio dos olhos, x para a esquerda do
personagem, y para cima, z para a frente, cm):
  1. casco: membrana esticada por cima da pele com folga (da testa até embaixo do queixo, dos lados até a frente das
     orelhas) unida ao sólido do bicho com emenda suave; cada raio que sai do eixo da cabeça acha a superfície;
  2. malha lisa: pontos espalhados onde a superfície curva (pyfqmr: pip install pyfqmr) mais o contorno e os olhos
     (shapely 2), triangulados no plano (u, v) do casco; a normal de cada vértice sai da própria superfície (sombra
     lisa); a beira dobra para trás (espessura) e os olhos vazados têm parede e fundo escuros;
  3. pintura numa textura 1024² (o casco em cima, as orelhas na faixa de baixo): cores do bicho, pinceladas de pelo
     seguindo o fluxo do pelo, sombra nos cantos fundos e os detalhes por cima (nariz, contorno dos olhos); o brilho
     da lendária vai numa segunda textura;
  4. orelhas lisas com concha na frente (superfície "orelha", que o jogo tira com capacete) e o elástico ("tira").

    python3 tools/make_mascaras_bicho.py cabeca.json saida.json [so=raposa,lobo] [ch=m,f]
    godot --headless --path . --import                     (texturas novas ou mudadas)
    godot --headless --path . -s res://tools/build_acessorios.gd -- --json=saida.json

A cabeça vem de tools/export_cabeca.gd (--noanim). ch= escolhe os personagens (padrão "m").
A pintura (assets/outfit/acess/<bicho>_pintura.png e _luz.png) é uma só para os dois e sai da máscara do masculino:
só ele grava as texturas. A da feminina é feita na cabeça dela (casco, olhos, orelhas, elástico) e usa a mesma
pintura: o u da textura é esticado de leve (monótono, só na largura) para o meio de cada olho dela cair no meio do
olho do masculino na pintura (o v já é relativo à testa e ao queixo de cada um).
O jogo desenha com assets/outfit/acess_pintada.gdshader (textura pelo UV, cor dos vértices escurece beira e olhos).
"""
import importlib
import json
import math
import os
import sys

import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import make_acessorios as A  # noqa: E402

nz = A.nz
ZA = -5.0                     # eixo de pé da cabeça (z), o mesmo do cilindro de make_acessorios
TEX = 1024                    # textura TEX x TEX
HC = int(TEX * 0.8)           # linhas do casco (em cima); a faixa de baixo é das orelhas
PASTA_TEX = os.path.normpath(os.path.join(AQUI, "..", "assets", "outfit", "acess"))
BICHOS = ["raposa", "lobo", "panda", "onca", "coruja", "tigre"]
CAB_ATUAL = None              # a cabeça sendo montada (main põe antes de cada desenho)


# ================================================================ formas (distância com sinal, cm)
def sd_cone(p, a, b, r1, r2):
    """cone arredondado de a (raio r1) até b (raio r2)"""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    ba = b - a
    l2 = ba @ ba
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pa = p - a
    y = pa @ ba
    z = y - l2
    xv = pa * l2 - y[..., None] * ba
    x2 = np.einsum("...i,...i->...", xv, xv)
    y2 = y * y * l2
    z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    d1 = np.sqrt(x2 * a2 * il2) + y * rr
    out = np.where(np.sign(z) * a2 * z2 > k, np.sqrt(x2 + z2) * il2 - r2,
                   np.where(np.sign(y) * a2 * y2 < k, np.sqrt(x2 + y2) * il2 - r1, d1 * il2 - r1))
    return out


def sd_elip(p, c, r):
    """elipsoide (distância aproximada)"""
    q = (p - np.asarray(c, float)) / np.asarray(r, float)
    k0 = np.linalg.norm(q, axis=-1)
    k1 = np.linalg.norm(q / np.asarray(r, float), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def sd_toro(p, c, eixo, R, r):
    e = nz(np.asarray(eixo, float))
    q = p - np.asarray(c, float)
    h = q @ e
    rad = np.linalg.norm(q - h[..., None] * e, axis=-1)
    return np.sqrt((rad - R) ** 2 + h * h) - r


def sd_capsula(p, a, b, r):
    return sd_cone(p, a, b, r, r)


def smin(a, b, k):
    """união com emenda suave de largura k (cm)"""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
    """interseção/corte com emenda suave"""
    return -smin(-a, -b, k)


def esc(p, s):
    """escala por eixo (s = (sx, sy, sz)): o sólido fica s vezes maior em cada eixo"""
    return p / np.asarray(s, float)


def esc_x(p, s):
    q = p.copy()
    q[..., 0] = q[..., 0] / s
    return q


def espelha(f):
    """o sólido dos dois lados (|x|)"""
    def g(p):
        q = p.copy()
        q[..., 0] = np.abs(q[..., 0])
        return f(q)
    return g


def placa(p, a, b, r1, r2, achata, n):
    """cone arredondado achatado na direção n (tufo de pelo deitado no rosto): achata > 1 = mais fino em n"""
    a = np.asarray(a, float)
    n = nz(np.asarray(n, float))
    q = p - a
    k = q @ n
    q = q + (achata - 1.0) * k[..., None] * n
    return sd_cone(q + a, a, b, r1, r2) / math.sqrt(achata)


# ================================================================ cor
def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def smooth(e0, e1, x):
    t = np.clip((np.asarray(x, float) - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    """mistura de cores (a, b: (3,) ou (N, 3); t: escalar ou (N,))"""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    t = np.asarray(t, float)
    if t.ndim == 1:
        t = t[:, None]
    return a + (b - a) * t


def _hash(ix, iy, iz, seed):
    n = (ix.astype(np.uint64) * np.uint64(73856093)) ^ (iy.astype(np.uint64) * np.uint64(19349663)) ^ \
        (iz.astype(np.uint64) * np.uint64(83492791)) ^ np.uint64(seed * 2654435761 % (1 << 32))
    n = (n ^ (n >> np.uint64(13))) * np.uint64(1274126177)
    n = n ^ (n >> np.uint64(16))
    return (n & np.uint64(0xFFFF)).astype(float) / 32767.5 - 1.0


def ruido(P, freq=1.0, seed=0):
    """ruído liso em 3D (-1..1), detalhes de 1/freq cm"""
    X = np.asarray(P, float) * freq + 1000.0
    i = np.floor(X).astype(np.int64)
    f = X - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * \
                    (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out


def fbm(P, freq=1.0, oit=3, seed=0):
    out = 0.0
    amp = 1.0
    tot = 0.0
    for o in range(oit):
        out = out + amp * ruido(P, freq * (2 ** o), seed + o * 17)
        tot += amp
        amp *= 0.5
    return out / tot


# ================================================================ casco
class Casco:
    """a superfície do casco (membrana + bicho) em (u, v): u de 0 a 1 de um lado ao outro do rosto (ângulo de -100° a
    100° em volta do eixo da cabeça), v de 0 (y = 10,5, acima da testa) a 1 (2 cm embaixo da linha do queixo)"""

    def __init__(self, cab, B):
        self.cab = cab
        self.B = B
        cab.cilindro()
        self.amax = math.radians(100.0)
        # membrana por cima da pele numa grade (ângulo de -102° a 102° a cada 1°, y de 12 a -16 a cada 0,1)
        self.ga = np.radians(np.arange(-102.0, 102.001, 1.0))
        self.gy = np.arange(12.0, -16.0001, -0.1)
        Ag, Yg = np.meshgrid(self.ga, self.gy, indexing="ij")
        folga = B.get("folga", 0.55)
        O = A.pele_max(cab, Ag, Yg) + folga
        yj = A.linha_queixo(cab, np.clip(self.ga, -math.radians(95), math.radians(95)))
        self.yj_g = yj
        rj = cab.cil(self.ga, yj + 0.3)[:, None] + folga
        # embaixo do queixo o casco desce inclinado (não entra no pescoço)
        O = np.where(Yg < yj[:, None], rj - 1.1 * (yj[:, None] - Yg), O)
        self.O = O
        self.R0 = A.membrana(O, B.get("it", 1200))
        self.k = B.get("emenda", 1.1)
        self.remap_u = None           # u da malha -> u da textura (feminina: pintura do masculino)

    def r0(self, a, y):
        return A.bilinear(self.R0, (np.asarray(a) - self.ga[0]) / math.radians(1.0), (self.gy[0] - np.asarray(y)) / 0.1)

    def ytop(self, a):
        return 10.5 + 0.0 * np.asarray(a, float)

    def ybot(self, a):
        return np.interp(a, self.ga, self.yj_g) - 2.0

    def metrica(self):
        """cm por unidade de u e de v (aproximado), para medir distâncias no plano (u, v)"""
        return np.array([2 * self.amax * 7.6, float(np.mean(self.ytop(0.0) - self.ybot(self.ga)))])

    def contorno_uv(self):
        """contorno da máscara (polígono em UV) pelos pontos de controle do bicho (ângulo em graus, y) do lado
        esquerdo, de cima no meio até embaixo no meio, espelhados para o outro lado"""
        pc = np.array(self.B["contorno"], float)
        lado = np.vstack([pc, (pc * [-1, 1])[::-1][1:-1]])
        ctrl = np.vstack([lado[-1:], lado, lado[:2]])
        cur = A.catmull(ctrl, 8)[8:-8]
        return self.ay_uv(np.radians(cur[:, 0]), cur[:, 1])

    def ay_uv(self, a, y):
        a = np.asarray(a, float)
        u = (a + self.amax) / (2 * self.amax)
        v = (np.asarray(y, float) - self.ytop(a)) / (self.ybot(a) - self.ytop(a))
        return np.stack([u, v], -1)

    def ay(self, u, v):
        a = -self.amax + 2 * self.amax * np.asarray(u, float)
        yt, yb = self.ytop(a), self.ybot(a)
        return a, yt + (yb - yt) * np.asarray(v, float)

    def uv(self, P):
        a = np.arctan2(P[..., 0], P[..., 2] - ZA)
        return self.ay_uv(a, P[..., 1])

    def raio(self, a, y):
        """raio da superfície (membrana unida ao bicho) em cada (a, y): o ponto mais de fora do raio que sai do eixo"""
        shp = np.shape(a)
        a = np.asarray(a, float).ravel()
        y = np.asarray(y, float).ravel()
        R0 = self.r0(a, y)
        out = R0.copy()
        dr = 0.04
        ks = np.arange(-6, 330)
        sol = self.B["solido"]
        for i0 in range(0, len(a), 4000):
            sl = slice(i0, i0 + 4000)
            aa, yy, rr0 = a[sl], y[sl], R0[sl]
            r = rr0[:, None] + ks[None, :] * dr
            P = np.stack([np.sin(aa)[:, None] * r, np.broadcast_to(yy[:, None], r.shape),
                          ZA + np.cos(aa)[:, None] * r], -1)
            f = smin(r - rr0[:, None], sol(P.reshape(-1, 3)).reshape(r.shape), self.k)
            dentro = f <= 0
            idx = dentro.shape[1] - 1 - np.argmax(dentro[:, ::-1], axis=1)
            tem = dentro.any(1)
            i1 = np.minimum(idx + 1, r.shape[1] - 1)
            f0 = f[np.arange(len(idx)), idx]
            f1 = f[np.arange(len(idx)), i1]
            t = np.clip(f0 / np.where(np.abs(f0 - f1) < 1e-9, -1e-9, f0 - f1), 0, 1)
            rs = r[np.arange(len(idx)), idx] + t * dr
            out[sl] = np.where(tem, rs, rr0)
        return out.reshape(shp)

    def ponto(self, a, y, r):
        a = np.asarray(a, float)
        return np.stack([np.sin(a) * r, np.asarray(y, float) + 0 * a, ZA + np.cos(a) * r], -1)

    def ponto_uv(self, uv):
        a, y = self.ay(uv[..., 0], uv[..., 1])
        return self.ponto(a, y, self.raio(a, y))

    def normal_uv(self, uv, h=0.002):
        """normal da superfície (para fora) por diferenças nos dois sentidos"""
        du = np.array([h, 0.0])
        dv = np.array([0.0, h])
        Pu = self.ponto_uv(uv + du) - self.ponto_uv(uv - du)
        Pv = self.ponto_uv(uv + dv) - self.ponto_uv(uv - dv)
        n = nz(np.cross(Pv, Pu))
        P = self.ponto_uv(uv)
        rad = P - np.stack([0 * P[..., 0], P[..., 1], 0 * P[..., 0] + ZA], -1)
        vira = np.einsum("...i,...i->...", n, rad) < 0
        n[vira] *= -1
        return n


# ================================================================ olhos
def olho_contorno(B, n=40):
    """contorno do olho vazado (x, y no plano do rosto, em volta do centro do olho), anti-horário; x positivo = para
    fora do rosto no olho esquerdo"""
    w, h = B["olho_w"], B["olho_h"]
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    if B["olho"] == "amendoa":
        x = w * np.cos(t)
        y = np.sign(np.sin(t)) * h * np.abs(np.sin(t)) ** 0.8 * (1 - 0.25 * (np.cos(t) > 0) * np.cos(t) ** 2)
    else:
        x = w * np.cos(t)
        y = h * np.sin(t)
    inc = math.radians(B.get("olho_incl", 0.0))
    xr = x * math.cos(inc) - y * math.sin(inc) + B.get("olho_dx", 0.0)
    yr = x * math.sin(inc) + y * math.cos(inc) + B.get("olho_dy", 0.0)
    return np.stack([xr, yr], 1)


def olhos_uv(C, B):
    """contorno de cada olho no casco (UV): o ponto do casco na frente de cada ponto do contorno do olho"""
    out = []
    for lado in (1, -1):
        e = C.cab.olhos_l[0 if lado == 1 else 1]
        c2 = olho_contorno(B) * np.array([lado, 1.0])
        xs, ys = e[0] + c2[:, 0], e[1] + c2[:, 1]
        cand = np.radians(np.linspace(-60, 60, 721))
        uvc = []
        for i in range(len(xs)):
            rr = C.raio(cand, np.full_like(cand, ys[i]))
            ai = cand[np.argmin(np.abs(np.sin(cand) * rr - xs[i]))]
            uvc.append(C.ay_uv(ai, ys[i]))
        out.append((lado, np.array(uvc)))
    return out


# ================================================================ malha
class Superficie:
    """superfície lisa (vértices compartilhados): posição, normal, UV (na textura), cor (multiplica a pintura)"""

    def __init__(self):
        self.V, self.N, self.UV, self.C, self.I = [], [], [], [], []
        self.n = 0

    def add(self, V, N, UV, C, I):
        V = np.asarray(V, float).reshape(-1, 3)
        self.V.append(V)
        self.N.append(nz(np.asarray(N, float).reshape(-1, 3)))
        self.UV.append(np.asarray(UV, float).reshape(-1, 2))
        c = np.broadcast_to(np.asarray(C, float), (len(V),)) if np.ndim(C) <= 1 else np.asarray(C)
        self.C.append(np.asarray(c, float).reshape(len(V)))
        self.I.append(np.asarray(I, int).reshape(-1, 3) + self.n)
        self.n += len(V)

    def arrays(self):
        return (np.concatenate(self.V), np.concatenate(self.N), np.concatenate(self.UV), np.concatenate(self.C),
                np.concatenate(self.I))

    def json(self, cab, nome):
        V, N, UV, C, I = self.arrays()
        r4 = lambda x: np.round(x, 4).ravel().tolist()
        rgba = np.stack([C, C, C, np.ones_like(C)], 1)
        return {"name": nome, "V": r4(cab.mundo(V)), "N": r4(nz(cab.vec_mundo(N))), "UV": r4(UV), "C": r4(rgba),
                "I": I.ravel().tolist()}


def orienta_fora(V, I, fora):
    """vira os triângulos com a frente para dentro (fora: direção de fora em cada vértice)"""
    a, b, c = V[I[:, 0]], V[I[:, 1]], V[I[:, 2]]
    fn = np.cross(b - a, c - a)
    vn = fora[I[:, 0]] + fora[I[:, 1]] + fora[I[:, 2]]
    vira = np.einsum("ij,ij->i", fn, vn) < 0
    I = I.copy()
    I[vira] = I[vira][:, [0, 2, 1]]
    return I


def radial(P):
    return nz(np.stack([P[..., 0], 0 * P[..., 0], P[..., 2] - ZA], -1))


def tira_de_aneis(aneis, fechado=True):
    """triângulos entre anéis seguidos (cada anel com k pontos, na ordem)"""
    k = len(aneis[0])
    I = []
    for r in range(len(aneis) - 1):
        o0, o1 = r * k, (r + 1) * k
        for i in range(k if fechado else k - 1):
            j = (i + 1) % k
            I.append([o0 + i, o0 + j, o1 + j])
            I.append([o0 + i, o1 + j, o1 + i])
    return np.array(I)


def malha_casco(C, B, olhos):
    """casco liso recortado no contorno e nos olhos + beira + parede e fundo dos olhos. Devolve (Superficie, região
    (shapely, em UV), anéis do contorno em UV)"""
    import pyfqmr
    import shapely
    from shapely import affinity
    from shapely.geometry import Polygon
    from scipy.spatial import Delaunay
    M = C.metrica()
    reg = Polygon(C.contorno_uv()).buffer(0)
    for _, f in olhos:
        reg = reg.difference(Polygon(f).buffer(0))
    if reg.geom_type != "Polygon":
        reg = max(reg.geoms, key=lambda g: g.area)
    regM = affinity.scale(reg, xfact=M[0], yfact=M[1], origin=(0, 0))
    # 1. pontos de dentro: vértices da superfície fina simplificada (mais pontos onde ela curva)
    u0, v0, u1, v1 = reg.bounds
    nu = int((u1 - u0) * M[0] / 0.13) + 2
    nv = int((v1 - v0) * M[1] / 0.13) + 2
    U, Vv = np.meshgrid(np.linspace(u0, u1, nu), np.linspace(v0, v1, nv), indexing="ij")
    a, y = C.ay(U, Vv)
    P = C.ponto(a, y, C.raio(a, y))
    idx = np.arange(nu * nv).reshape(nu, nv)
    q = np.stack([idx[:-1, :-1].ravel(), idx[1:, :-1].ravel(), idx[1:, 1:].ravel(), idx[:-1, 1:].ravel()], 1)
    T = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    s = pyfqmr.Simplify()
    s.setMesh(P.reshape(-1, 3), T.astype(np.int32))
    s.simplify_mesh(target_count=B.get("tris", 3400), aggressiveness=7, preserve_border=True, verbose=False)
    V2, _, _ = s.getMesh()
    pm = C.uv(V2) * M
    dentro = shapely.contains_xy(regM, pm[:, 0], pm[:, 1])
    longe = shapely.distance(regM.boundary, shapely.points(pm)) > 0.36
    pin = pm[dentro & longe]
    if C.cab.kind == "f":
        # feminina: a simplificação gasta os pontos no cabelo da testa e deixa a bochecha sem ponto nenhum (triângulos
        # de 10 cm que cortam por dentro da curva do rosto): uma grade de 1 cm completa onde não há ponto perto
        from scipy.spatial import cKDTree
        b0, b1, b2, b3 = regM.bounds
        G = np.stack(np.meshgrid(np.arange(b0, b2, 1.0), np.arange(b1, b3, 1.0), indexing="ij"), -1).reshape(-1, 2)
        G = G[shapely.contains_xy(regM, G[:, 0], G[:, 1]) & (shapely.distance(regM.boundary, shapely.points(G)) > 0.36)]
        if len(pin):
            G = G[cKDTree(pin).query(G)[0] > 0.5]
        pin = np.vstack([pin, G])
    # 2. beira: o contorno e os olhos a cada 0,34 cm
    aneis = []
    for ring in [regM.exterior] + list(regM.interiors):
        xy = np.array(ring.coords)[:-1]
        per = ring.length
        r = A.reamostra(xy, max(12, int(per / 0.34)))
        # anti-horário no plano (u, v) para o de fora, horário para os furos (a região fica sempre à esquerda)
        area = 0.5 * np.sum(r[:, 0] * np.roll(r[:, 1], -1) - np.roll(r[:, 0], -1) * r[:, 1])
        if (area < 0) == (len(aneis) == 0):
            r = r[::-1]
        aneis.append(r)
    pts = np.vstack(aneis + [pin])
    tri = Delaunay(pts)
    Tq = tri.simplices
    cen = pts[Tq].mean(1)
    Tq = Tq[shapely.contains_xy(regM, cen[:, 0], cen[:, 1])]
    uv = pts / M
    Pv = C.ponto_uv(uv)
    Nv = C.normal_uv(uv)
    Tq = orienta_fora(Pv, Tq, radial(Pv))
    sup = Superficie()
    ut = uv[:, 0] if C.remap_u is None else C.remap_u(uv[:, 0])
    uvt = np.stack([ut, uv[:, 1] * HC / TEX], 1)
    sup.add(Pv, Nv, uvt, 1.0, Tq)
    # 3. beira (espessura) e olhos
    o0 = 0
    aneis_uv = []
    for ia, r in enumerate(aneis):
        k = len(r)
        ids = np.arange(o0, o0 + k)
        o0 += k
        Pb, Nb, ub = Pv[ids], Nv[ids], uvt[ids]
        aneis_uv.append(uv[ids])
        tg = nz(np.roll(Pb, -1, 0) - np.roll(Pb, 1, 0))
        # para fora da região: a região fica à esquerda de quem anda no anel (visto de fora)
        o = nz(np.cross(tg, Nb))
        teste = C.uv(Pb + o * 0.25) * M
        vira = shapely.contains_xy(regM, teste[:, 0], teste[:, 1])
        o[vira] *= -1
        if ia == 0:
            rho, prof = 0.12, 0.36
            perfil = [(0.0, 0.0, 1.0), (math.sin(0.79) * rho, (math.cos(0.79) - 1) * rho, 0.9),
                      (rho, -prof, 0.66), (rho - 0.16, -prof - 0.04, 0.5)]
            nors = [Nb, nz(o + Nb), o, nz(o * 0.3 - Nb)]
        else:
            rho, prof = 0.07, B.get("olho_prof", 0.5)
            perfil = [(0.0, 0.0, 0.85), (rho, -rho, 0.4), (rho, -prof, 0.12)]
            nors = [Nb, nz(o + Nb), o]
        Vs, Ns, Cs = [], [], []
        for (do, dn, cc), nn in zip(perfil, nors):
            Vs.append(Pb + o * do + Nb * dn)
            Ns.append(nn)
            Cs.append(np.full(k, cc))
        Ir = tira_de_aneis(Vs)
        Vr = np.concatenate(Vs)
        Ir = orienta_fora(Vr, Ir, np.concatenate([nors[min(i, len(nors) - 1)] for i in range(len(Vs))]))
        sup.add(Vr, np.concatenate(Ns), np.tile(ub, (len(Vs), 1)), np.concatenate(Cs), Ir)
        if ia > 0:
            # fundo do olho: leque escuro atrás da parede
            ult = Vs[-1]
            cen3 = ult.mean(0) - Nb.mean(0) * 0.12
            Vf = np.vstack([cen3[None], ult])
            Nf = np.tile(nz(Nb.mean(0)), (k + 1, 1))
            If = np.array([[0, 1 + i, 1 + (i + 1) % k] for i in range(k)])
            If = orienta_fora(Vf, If, Nf)
            sup.add(Vf, Nf, np.vstack([ub.mean(0)[None], ub]), 0.03, If)
    return sup, reg, aneis_uv


# ================================================================ pintura
class Ctx:
    """o que a pintura de cada bicho recebe: pontos da superfície (cm, quadro do rosto), normais e medidas úteis"""
    pass


def _pinceladas(img, P, Nn, dentro, prm, rng, cor_base):
    """pinceladas de pelo: traços finos e afinados nas pontas, na direção do fluxo do pelo (prm['fluxo'](P) -> (N,3)),
    um pouco mais claros ou mais escuros que a cor de baixo"""
    W, H = img.shape[:2]
    Pu = np.gradient(P, axis=0)
    Pv = np.gradient(P, axis=1)
    cand = np.argwhere(dentro)
    if len(cand) == 0:
        return
    dens = prm.get("densidade")
    n_tot = int(prm.get("n", 16000))
    pick = cand[rng.integers(0, len(cand), n_tot * 2)]
    if dens is not None:
        w = dens[pick[:, 0], pick[:, 1]]
        pick = pick[rng.random(len(pick)) < w][:n_tot]
    else:
        pick = pick[:n_tot]
    n_s = len(pick)
    p = P[pick[:, 0], pick[:, 1]]
    nn = Nn[pick[:, 0], pick[:, 1]]
    d = prm["fluxo"](p)
    d = d - nn * np.einsum("ij,ij->i", d, nn)[:, None]
    d = nz(d + 1e-9)
    J = np.stack([Pu[pick[:, 0], pick[:, 1]], Pv[pick[:, 0], pick[:, 1]]], 2)
    JtJ = np.einsum("nki,nkj->nij", J, J) + np.eye(2) * 1e-12
    Jtd = np.einsum("nki,nk->ni", J, d)
    duv = np.linalg.solve(JtJ, Jtd[..., None])[..., 0]          # texels por cm na direção do pelo
    comp = rng.uniform(*prm.get("comp", (0.45, 1.0)), n_s)
    larg = rng.uniform(*prm.get("larg", (0.035, 0.075)), n_s)
    escuro = rng.random(n_s) < prm.get("escuro", 0.5)
    fator = np.where(escuro, rng.uniform(*prm.get("f_escuro", (0.68, 0.88)), n_s),
                     rng.uniform(*prm.get("f_claro", (1.1, 1.32)), n_s))
    alfa = rng.uniform(*prm.get("alfa", (0.3, 0.65)), n_s)
    curva = rng.normal(0, prm.get("curva", 0.12), n_s)
    ordem = np.argsort(~escuro)                                   # escuros primeiro, claros por cima
    for s in ordem:
        i, j = pick[s]
        base = cor_base[i, j]
        c = np.clip(base * fator[s] + (0.04 if not escuro[s] else -0.01), 0, 1)
        dv = duv[s]
        npx = np.linalg.norm(dv)
        if not np.isfinite(npx) or npx < 1e-6:
            continue
        L = comp[s] * npx
        wpx = max(0.7, larg[s] * npx * 0.5)
        ax = dv / npx
        perp = np.array([-ax[1], ax[0]])
        c0 = np.array([i, j], float) - ax * L * 0.5
        c2 = np.array([i, j], float) + ax * L * 0.5
        c1 = np.array([i, j], float) + perp * L * curva[s]
        lo = np.floor(np.minimum(np.minimum(c0, c1), c2) - wpx - 1).astype(int)
        hi = np.ceil(np.maximum(np.maximum(c0, c1), c2) + wpx + 1).astype(int)
        lo = np.maximum(lo, 0)
        hi = np.minimum(hi, [W - 1, H - 1])
        if (hi <= lo).any():
            continue
        gi, gj = np.mgrid[lo[0]:hi[0] + 1, lo[1]:hi[1] + 1]
        X = np.stack([gi, gj], -1).astype(float)
        # dois trechos retos (c0-c1, c1-c2): distância ao traço e posição ao longo dele
        best = np.full(gi.shape, 1e9)
        tpos = np.zeros(gi.shape)
        for k, (a0, a1) in enumerate(((c0, c1), (c1, c2))):
            e = a1 - a0
            ee = max(e @ e, 1e-9)
            t = np.clip(((X - a0) @ e) / ee, 0, 1)
            dd = np.linalg.norm(X - (a0 + t[..., None] * e), axis=-1)
            mel = dd < best
            best = np.where(mel, dd, best)
            tpos = np.where(mel, 0.5 * (t + k), tpos)
        larg_t = wpx * np.sin(np.pi * np.clip(tpos, 0, 1)) ** 0.6
        cob = np.clip(larg_t - best + 0.5, 0, 1) * alfa[s]
        cob *= dentro[lo[0]:hi[0] + 1, lo[1]:hi[1] + 1]
        reg = img[lo[0]:hi[0] + 1, lo[1]:hi[1] + 1]
        reg += (c - reg) * cob[..., None]


def _preenche_fora(img, dentro):
    """as cores de fora da região copiam a cor de dentro mais perto (o mipmap não puxa preto na beira)"""
    from scipy.ndimage import distance_transform_edt
    _, (ii, jj) = distance_transform_edt(~dentro, return_indices=True)
    return img[ii, jj]


def pinta_casco(C, B, olhos, reg):
    """textura do casco (TEX x HC): cor do bicho + pinceladas + sombra nos cantos + detalhes; e o brilho"""
    import shapely
    from scipy.ndimage import map_coordinates, gaussian_filter, distance_transform_edt
    from shapely.geometry import Polygon
    W, H = TEX, HC
    fu = (np.arange(W) + 0.5) / W
    fv = (np.arange(H) + 0.5) / H
    # raio numa grade grossa e interpolado (a superfície é lisa)
    gu = np.linspace(fu[0], fu[-1], 257)
    gv = np.linspace(fv[0], fv[-1], 206)
    GU, GV = np.meshgrid(gu, gv, indexing="ij")
    ga, gy = C.ay(GU, GV)
    Rg = C.raio(ga, gy)
    IU, IV = np.meshgrid((fu - gu[0]) / (gu[1] - gu[0]), (fv - gv[0]) / (gv[1] - gv[0]), indexing="ij")
    Rf = map_coordinates(Rg, [IU, IV], order=3, mode="nearest")
    U, V = np.meshgrid(fu, fv, indexing="ij")
    a, y = C.ay(U, V)
    P = C.ponto(a, y, Rf)
    Nn = A.normais_grade(P, radial(P))
    dentro = shapely.contains_xy(reg, U, V)
    M = C.metrica()
    px = (M[0] / W, M[1] / H)                       # cm por texel
    furo = np.zeros_like(dentro)
    for _, f in olhos:
        furo |= shapely.contains_xy(Polygon(f), U, V)
    ctx = Ctx()
    ctx.P = P.reshape(-1, 3)
    ctx.n = Nn.reshape(-1, 3)
    ctx.x, ctx.y, ctx.z = ctx.P[:, 0], ctx.P[:, 1], ctx.P[:, 2]
    ctx.u, ctx.v = U.ravel(), V.ravel()
    ctx.olhos = [np.asarray(o, float) for o in C.cab.olhos_l]
    ctx.d_olho = distance_transform_edt(~furo, sampling=px).ravel()          # cm até o buraco do olho
    fora = ~shapely.contains_xy(Polygon(C.contorno_uv()), U, V)
    ctx.d_beira = distance_transform_edt(~fora, sampling=px).ravel()         # cm até a beira da máscara
    ctx.fundo = (gaussian_filter(Rf, (0.8 / px[0], 0.8 / px[1])) - Rf).ravel()  # > 0 nos cantos fundos
    ctx.N = len(ctx.P)
    pin = B["pintura"](ctx)
    cor = np.clip(np.asarray(pin["cor"], float), 0, 1).reshape(W, H, 3)
    img = cor.copy()
    rng = np.random.default_rng(sum(map(ord, B["nome"])))
    if B.get("pelo"):
        prm = dict(B["pelo"])
        if "densidade" in prm and callable(prm["densidade"]):
            prm["densidade"] = np.clip(prm["densidade"](ctx), 0, 1).reshape(W, H)
        _pinceladas(img, P, Nn, dentro, prm, rng, cor)
    for camada in (B["detalhe"](ctx) if B.get("detalhe") else []):
        c, al = camada
        c = np.broadcast_to(np.asarray(c, float), (ctx.N, 3)).reshape(W, H, 3)
        al = np.clip(np.asarray(al, float), 0, 1).reshape(W, H, 1)
        img = img + (c - img) * al
    # sombra nos cantos fundos (entre o focinho e a bochecha, embaixo da sobrancelha)
    ao = np.clip(1.0 - B.get("sombra", 0.22) * np.maximum(ctx.fundo.reshape(W, H), 0), 0.55, 1.0)
    img = img * ao[..., None]
    img = np.clip(img, 0, 1)
    img = _preenche_fora(img, dentro | furo)
    luz = None
    if pin.get("luz") is not None:
        luz = np.clip(np.asarray(pin["luz"], float), 0, 1).reshape(W, H, 3)
        luz = _preenche_fora(luz, dentro)
    return img, luz, ctx


# ================================================================ orelhas
def orelha_meia_largura(o, t):
    """meia largura da orelha (cm) em t (0 = base, 1 = ponta)"""
    w = o["w"] * 0.5
    tipo = o.get("tipo", "ponta")
    if tipo == "redonda":
        return w * np.sqrt(np.clip(1 - t ** 2, 0, 1)) * (1 + 0.05 * np.sin(np.pi * t))
    if tipo == "gato":
        return w * (1 - t) ** 0.7 * (1 + 0.35 * np.sin(np.pi * t)) * np.sqrt(np.clip(1 - t ** 8, 0, 1))
    if tipo == "tufo":
        return w * (1 - t) ** 1.1 * (1 + 0.2 * np.sin(np.pi * t))
    return w * (1 - t) ** 0.85 * (1 + 0.28 * np.sin(np.pi * t))


def orelha_malha(o, lado, base, up, frente, ns=9, nt=12):
    """orelha lisa: frente com concha (fundo da orelha) e costas abauladas, unidas na borda fina. UV na faixa de baixo
    da textura (frente: metade esquerda, costas: metade direita)"""
    side = nz(np.cross(up, frente)) * -lado
    s = np.linspace(0, 1, ns)
    t = np.linspace(0, 1, nt)
    S, T = np.meshgrid(s, t, indexing="ij")
    h = o["h"]
    afunda = o.get("afunda", 1.0)
    hw = orelha_meia_largura(o, T)
    X = (2 * S - 1) * hw
    Y = T * (h + afunda) - afunda
    meio = 1 - (2 * S - 1) ** 2
    cup = o.get("concha", 0.55) * meio * np.sin(np.pi * np.clip(T * 1.05, 0, 1)) ** 0.7
    costas = (o.get("grossura", 0.35) + 0.25 * (1 - T)) * meio ** 0.6 + 0.02
    curva = o.get("curva", 0.0) * T ** 2                # a ponta dobra para a frente (+) ou para trás (-)
    torto = o.get("torto", 0.0) * T ** 2 * lado          # a ponta vai para fora
    def P(prof):
        return (base[None, None, :] + side[None, None, :] * (X + torto)[..., None] + up[None, None, :] * Y[..., None]
                + frente[None, None, :] * (prof + curva)[..., None])
    Pf = P(-cup)
    Pb = P(-costas)
    sup = Superficie()
    for k, (PP, fora_sinal) in enumerate(((Pf, 1.0), (Pb, -1.0))):
        Ng = A.normais_grade(PP, np.broadcast_to(frente * fora_sinal, PP.shape))
        uu = 0.004 + 0.492 * S + (0.5 if k == 1 else 0.0)
        vv = (HC + 2 + (TEX - HC - 4) * (1 - T)) / TEX
        Vv, Nv, UVv, I = A.grade(PP, Ng, np.stack([uu, vv], -1), False)
        I = orienta_fora(Vv, I, Nv)
        cc = np.clip(0.75 + 0.25 * np.clip((T.ravel() * (h + afunda) - afunda) / 1.2 + 0.3, 0, 1), 0, 1)
        sup.add(Vv, Nv, UVv, cc, I)
    return sup


def pinta_orelhas(B, img_total, rng):
    """faixa de baixo da textura: frente (fundo da orelha) e costas, com pinceladas para a ponta"""
    o = B["orelha"]
    Wr = TEX // 2
    Hr = TEX - HC
    s = (np.arange(Wr) + 0.5) / Wr
    t = 1 - (np.arange(Hr) + 0.5) / Hr
    S, T = np.meshgrid(s, t, indexing="ij")              # (Wr, Hr)
    lado = np.abs(2 * S - 1)
    for k in (0, 1):
        if o.get("pintura"):
            cor = np.asarray(o["pintura"](S, T, k), float)
        else:
            fora = np.asarray(o["fora"], float)
            cor = np.broadcast_to(fora, S.shape + (3,)).copy()
            if k == 0:
                lim = o.get("miolo", 0.74) * (1 - T ** 1.4)
                dentro = smooth(lim, lim - 0.12, lado) * smooth(0.97, 0.85, T)
                cor = mix(cor.reshape(-1, 3), o["dentro"], dentro.ravel()).reshape(cor.shape)
            pf = o.get("ponta_frac", 0.0)
            if pf > 0:
                pt = smooth(1 - pf - 0.06, 1 - pf + 0.06, T + 0.05 * np.sin(S * 19.0))
                cor = mix(cor.reshape(-1, 3), o["ponta"], pt.ravel()).reshape(cor.shape)
        cor = np.clip(cor, 0, 1)
        im = cor.copy()
        # pinceladas para a ponta (no plano da faixa: s na largura, t na altura)
        n = 2600
        ii = rng.integers(0, Wr, n)
        jj = rng.integers(0, Hr, n)
        for q in range(n):
            i, j = ii[q], jj[q]
            base = cor[i, j]
            esc_ = rng.random() < 0.5
            f = rng.uniform(0.7, 0.88) if esc_ else rng.uniform(1.1, 1.3)
            c = np.clip(base * f, 0, 1)
            L = rng.uniform(10, 22)
            # direção: para a ponta, puxando para o meio
            ds = -(S[i, j] - 0.5) * 0.6
            dv = np.array([ds * Wr / 4, -1.0 * Hr / 4])
            dv = dv / max(np.linalg.norm(dv), 1e-6)
            c0 = np.array([i, j], float) - dv * L / 2
            c1 = np.array([i, j], float) + dv * L / 2
            lo = np.maximum(np.floor(np.minimum(c0, c1) - 3).astype(int), 0)
            hi = np.minimum(np.ceil(np.maximum(c0, c1) + 3).astype(int), [Wr - 1, Hr - 1])
            gi, gj = np.mgrid[lo[0]:hi[0] + 1, lo[1]:hi[1] + 1]
            X = np.stack([gi, gj], -1).astype(float)
            e = c1 - c0
            tt = np.clip(((X - c0) @ e) / max(e @ e, 1e-9), 0, 1)
            dd = np.linalg.norm(X - (c0 + tt[..., None] * e), axis=-1)
            cob = np.clip(1.1 * np.sin(np.pi * tt) ** 0.6 - dd + 0.5, 0, 1) * rng.uniform(0.3, 0.6)
            r_ = im[lo[0]:hi[0] + 1, lo[1]:hi[1] + 1]
            r_ += (c - r_) * cob[..., None]
        img_total[k * Wr:(k + 1) * Wr, HC:TEX] = np.clip(im, 0, 1)


def orelhas(C, B, contorno_uv):
    o = B["orelha"]
    sup = Superficie()
    cu = contorno_uv
    a_c = -C.amax + 2 * C.amax * cu[:, 0]
    y_c = C.ytop(a_c) + (C.ybot(a_c) - C.ytop(a_c)) * cu[:, 1]
    for lado in (1, -1):
        a = math.radians(o["a"]) * lado
        perto = np.abs(a_c - a) < math.radians(4)
        yb = float(y_c[perto].max()) - o.get("desce", 1.2)
        r = float(C.raio(np.array([a]), np.array([yb]))[0]) - o.get("enterra", 0.3)
        base = C.ponto(a, yb, r)
        ab = math.radians(o["abre"]) * lado
        tr = math.radians(o["tras"])
        up = np.array([math.sin(ab), math.cos(ab), 0.0])
        up = nz(up * math.cos(tr) + np.array([0, 0, -1.0]) * math.sin(tr))
        gi = math.radians(o["gira"]) * lado
        frente = np.array([math.sin(gi), 0.0, math.cos(gi)])
        frente = nz(frente - up * frente.dot(up))
        # o bicho pode trazer a própria orelha (o["malha"]: mesma assinatura, UV na faixa de baixo da textura)
        s = o.get("malha", orelha_malha)(o, lado, base, up, frente)
        V, N, UV, Cc, I = s.arrays()
        sup.add(V, N, UV, Cc, I)
    return sup


# ================================================================ elástico
def elastico(cab, C, y0, malha):
    """fita que sai dos lados do casco e dá a volta atrás da cabeça, por cima da orelha"""
    ts = C.amax - math.radians(8)
    th = np.linspace(ts - 0.04, 2 * math.pi - ts + 0.04, 41)
    a = (th + math.pi) % (2 * math.pi) - math.pi
    w = np.abs((th - math.pi) / (math.pi - ts))
    yy = 3.6 + (y0 - 3.6) * A.ss(0.5, 1.0, w)
    rr = cab.cil(a, yy) + 0.3
    for _ in range(30):
        rr[1:-1] = np.maximum(0.5 * rr[1:-1] + 0.25 * (rr[:-2] + rr[2:]), cab.cil(a[1:-1], yy[1:-1]) + 0.3)
    pts = C.ponto(a, yy, rr)
    for i, aa in ((0, ts), (-1, -ts)):
        r = float(C.raio(np.array([aa]), np.array([y0]))[0])
        pts[i] = C.ponto(aa, y0, r - 0.3)
    rad = nz(pts - np.stack([0 * a, yy, 0 * a + ZA], 1))
    V_, N_, U_, I_ = A.varre(pts, rad, A.retangulo(1.1, 0.14), False)
    malha.add(V_, N_, U_, I_)


# ================================================================ conferência
def folga_minima(cab, C, sup):
    """menor distância (radial, cm) entre a pele e o casco, olhando os raios da pele do rosto"""
    V, _, _, _, I = sup.arrays()
    tris = V[I]
    R = A.Raios(tris, lambda P: np.stack([np.arctan2(P[:, 0], P[:, 2] - ZA) * 7.0, P[:, 1]], 1), 0.5)
    Vp = cab.TL.reshape(-1, 3)
    a = np.arctan2(Vp[:, 0], Vp[:, 2] - ZA)
    uv = C.uv(Vp)
    m = (uv[:, 0] > 0.02) & (uv[:, 0] < 0.98) & (uv[:, 1] > 0.02) & (uv[:, 1] < 0.98)
    Vp, a = Vp[m], a[m]
    O = np.stack([np.zeros(len(Vp)), Vp[:, 1], np.full(len(Vp), ZA)], 1)
    D = np.stack([np.sin(a), np.zeros(len(Vp)), np.cos(a)], 1)
    t = R.cast(O, D, np.stack([a * 7.0, Vp[:, 1]], 1), mais_longe=True)
    rp = np.sqrt(Vp[:, 0] ** 2 + (Vp[:, 2] - ZA) ** 2)
    d = t - rp
    ok = np.isfinite(d)
    return float(np.nanmin(d[ok])) if ok.any() else float("nan"), Vp[ok][np.argmin(d[ok])] if ok.any() else None


# ================================================================ montagem
def u_olho(C, B):
    """u (no casco) do meio do olho esquerdo: média do contorno do furo"""
    return float(dict(olhos_uv(C, B))[1][:, 0].mean())


def remap_olhos(u_de, u_para):
    """u da malha -> u da textura: monótono (spline que preserva a forma), fixo nas pontas e no meio, leva o meio de
    cada olho (u_de, 1 - u_de) para o do outro personagem (u_para, 1 - u_para)"""
    from scipy.interpolate import PchipInterpolator
    ue, up = max(u_de, 1 - u_de), max(u_para, 1 - u_para)
    f = PchipInterpolator([0.0, 1 - ue, 0.5, ue, 1.0], [0.0, 1 - up, 0.5, up, 1.0])
    return lambda u: f(np.clip(np.asarray(u, float), 0.0, 1.0))


def monta(cab, B, pinta=True, ref=None):
    """ref: cabeça do masculino (feminina: a pintura é a dele; o u da textura é ajustado pelos olhos)"""
    C = Casco(cab, B)
    if ref is not None:
        Cm = Casco(ref, B)
        uf, um = u_olho(C, B), u_olho(Cm, B)
        C.remap_u = remap_olhos(uf, um)
        print("   %s: meio do olho em u %.4f (masculino %.4f)" % (B["nome"], uf, um))
    olhos = olhos_uv(C, B)
    casco, reg, aneis = malha_casco(C, B, olhos)
    img = luz_t = None
    if pinta:
        img = np.zeros((TEX, TEX, 3))
        pin, luz, _ = pinta_casco(C, B, olhos, reg)
        img[:, :HC] = pin
        rng = np.random.default_rng(sum(map(ord, B["nome"])) + 1)
        pinta_orelhas(B, img, rng)
        if luz is not None:
            luz_t = np.zeros((TEX, TEX, 3))
            luz_t[:, :HC] = luz
    orelha = orelhas(C, B, C.contorno_uv())
    tira = A.Malha()
    elastico(cab, C, B.get("tira_y", 1.2), tira)
    return C, {"casco": casco, "orelha": orelha, "tira": tira}, img, luz_t


def salva_png(img, path):
    Image.fromarray((np.clip(img, 0, 1).transpose(1, 0, 2) * 255 + 0.5).astype(np.uint8)).save(path, optimize=True)


def main():
    cab_json = json.load(open(sys.argv[1]))
    so = None
    kinds = ["m"]
    for arg in sys.argv[3:]:
        if arg.startswith("so="):
            so = arg[3:].split(",")
        elif arg.startswith("ch="):
            kinds = arg[3:].split(",")
    L = sys.modules[__name__]
    out = {}
    ref = None
    for kind in kinds:
        c = A.Cabeca(cab_json[kind], kind)
        if kind != "m" and ref is None:
            ref = A.Cabeca(cab_json["m"], "m")
        K = {"e0": c.E0.tolist(), "rx": c.R[0].tolist(), "ry": c.R[1].tolist(), "rz": c.R[2].tolist(), "modelos": {}}
        for nome in BICHOS:
            if so and nome not in so:
                continue
            mod = importlib.import_module("mascaras_bicho." + nome)
            importlib.reload(mod)
            L.CAB_ATUAL = c           # a cabeça deste personagem (desenhos que medem a cabeça, como a raposa)
            B = mod.bicho(L)
            # a pintura é uma só (a do masculino): só ele grava as texturas
            C, sup, img, luz = monta(c, B, pinta=(kind == "m"), ref=(ref if kind != "m" else None))
            if kind == "m":
                salva_png(img, os.path.join(PASTA_TEX, B["nome"] + "_pintura.png"))
                if luz is not None:
                    salva_png(luz, os.path.join(PASTA_TEX, B["nome"] + "_luz.png"))
            fm, onde = folga_minima(c, C, sup["casco"])
            n = {k: (len(s.arrays()[4]) if isinstance(s, Superficie) else len(s.arrays()[3])) for k, s in sup.items()}
            print("%s %s: triângulos %s, folga mínima %.2f cm em %s" % (kind, B["nome"], n, fm,
                                                                        None if onde is None else np.round(onde, 1)))
            surfs = []
            for k, s in sup.items():
                if isinstance(s, Superficie):
                    surfs.append(s.json(c, k))
                elif s.n:
                    surfs.append(A.superficie(c, k, s))
            K["modelos"][B["nome"]] = {"surfaces": surfs}
        out[kind] = K
    json.dump(out, open(sys.argv[2], "w"))


if __name__ == "__main__":
    main()
