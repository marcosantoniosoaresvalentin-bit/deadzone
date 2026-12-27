#!/usr/bin/env python3
"""Duas máscaras de rosto inteiro feitas em código (roda no computador, não vai no jogo), em cima das ferramentas de
tools/make_acessorios.py (cabeça, mapas da pele, varre/torno/caixa, formato do JSON):

  mascara_gas   "Máscara de Gás Total": peça de borracha preta da testa até embaixo do queixo, visor panorâmico de uma
                lente só preso por um aro com parafusos, painel do focinho mais grosso com costura moldada, vedação
                enrolada na beira, bocal de voz no queixo com um filtro cilíndrico oliva rosqueado na frente (frisos de
                pegada), válvula de saída de ar embaixo e aranha de cinco tiras com fivelas (duas nas têmporas, duas
                embaixo e uma por cima da cabeça, na superfície "orelha") que se juntam numa almofada na nuca.
  mascara_robo  "Máscara Robô Sentinela" (lendária): rosto de androide de placas lisas brancas de alturas diferentes
                (testa, bochechas, nariz e queixo) com fendas escuras entre elas, faixa de visor preta brilhante com
                frisos de metal e uma luz que corre de um lado ao outro (superfície "led", UV.x de 0 a 1), módulos
                redondos com anel de luz e aletas nas têmporas, respiros nas bochechas, grade de barras na boca,
                dobradiças na mandíbula, parafusos e duas tiras de cada lado até uma almofada na nuca.

Como encaixa: a casca é medida em coordenadas polares a partir de um ponto dentro da cabeça (atrás do nariz): para
cada direção (ângulo para o lado, ângulo para cima) o raio da pele mais de fora. Assim a testa, os lados do rosto, o
queixo e a parte de baixo do queixo são vistos quase de frente. A casca é uma membrana esticada por cima de um
envelope liso da pele mais a folga (mais na boca, na mandíbula e no queixo, que mexem), presa na beira e alisada; os
contornos das peças são desenhados no plano (ângulo para o lado x cos(ângulo para cima), ângulo para cima) e viram
malha por Delaunay com anéis de bisel nas beiras. Tudo que passaria por cima da cabeça vai na superfície "orelha"
(some com capacete). No fim confere a folga de verdade (distância de cada pedaço até a pele: 0,35 cm no mínimo,
0,6 cm abaixo do nariz) e imprime.

    python3 tools/make_mascara_gas_robo.py cabeca.json saida.json [mascara_gas,mascara_robo] [ch=m,f]
    (cabeca.json: tools/export_cabeca.gd; o terceiro argumento escolhe os modelos; ch= os personagens, padrão "m".
    Na feminina a casca passa por cima do cabelo preso, como no masculino; as mechas soltas da frente e o rabo de
    cavalo, que mexem com a física, não contam)
"""
import json
import math
import sys

import numpy as np
from scipy.interpolate import RectBivariateSpline
from scipy.spatial import Delaunay, cKDTree

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import make_acessorios as A                                   # noqa: E402
from make_acessorios import Malha, nz, ss, varre, torno, caixa, orienta  # noqa: E402

D2R = math.pi / 180.0
RREF = 9.0                          # raio de referência do plano das peças (cm por radiano)


# ---------------------------------------------------------------- mapa polar da pele
class Polar:
    """raio da pele mais de fora em cada direção a partir do centro cc (quadro do rosto): th = ângulo para o lado
    (0 = frente, + = esquerda do personagem), ph = ângulo para cima. Grade de 1 grau"""

    def __init__(self, cab, cc=(0.0, -1.5, -3.5), th=(-125.0, 125.0), ph=(-86.0, 76.0), passo=1.0, tri=None):
        self.cab = cab
        self.cc = np.asarray(cc, float)
        self.th = np.arange(th[0], th[1] + 1e-6, passo) * D2R
        self.ph = np.arange(ph[0], ph[1] + 1e-6, passo) * D2R
        TH, PH = np.meshgrid(self.th, self.ph, indexing="ij")
        d = self.dir(TH, PH).reshape(-1, 3)
        RK = 6.0
        cc_ = self.cc

        def key(Q):
            v = Q - cc_
            return np.stack([np.arctan2(v[:, 0], v[:, 2]) * RK, np.arctan2(v[:, 1], np.hypot(v[:, 0], v[:, 2])) * RK], 1)
        T = cab.TL if tri is None else tri
        r = A.Raios(T, key, 1.0)
        with np.errstate(all="ignore"):
            t = r.cast(np.repeat(self.cc[None], len(d), 0), d, np.stack([TH.ravel() * RK, PH.ravel() * RK], 1), True)
        R = t.reshape(TH.shape)
        self.buraco = ~np.isfinite(R)
        self.R = A.preenche(R)

    @staticmethod
    def dir(th, ph):
        th = np.asarray(th, float)
        ph = np.asarray(ph, float)
        return np.stack([np.sin(th) * np.cos(ph), np.sin(ph) + 0 * th, np.cos(th) * np.cos(ph)], -1)

    def ang(self, P):
        v = np.asarray(P, float) - self.cc
        r = np.linalg.norm(v, axis=-1)
        return np.arctan2(v[..., 0], v[..., 2]), np.arcsin(np.clip(v[..., 1] / np.maximum(r, 1e-9), -1, 1)), r

    def pele(self, th, ph):
        return A.bilinear(self.R, (np.asarray(th) - self.th[0]) / (self.th[1] - self.th[0]),
                          (np.asarray(ph) - self.ph[0]) / (self.ph[1] - self.ph[0]))


def uv_de(th, ph):
    """plano das peças (cm): U = th cos(ph), V = ph (radianos x RREF)"""
    return np.stack([np.asarray(th) * np.cos(ph) * RREF, np.asarray(ph) * RREF + 0 * np.asarray(th)], -1)


def thph_de(UV):
    UV = np.asarray(UV, float)
    ph = UV[..., 1] / RREF
    return UV[..., 0] / (RREF * np.cos(ph)), ph


def uvg(thd, phd):
    """(graus, graus) -> plano das peças"""
    return uv_de(np.asarray(thd) * D2R, np.asarray(phd) * D2R)


class Campo:
    """raio R(th, ph) na grade polar, liso (spline cúbica): ponto e normal da casca"""

    def __init__(self, pol, R):
        self.pol = pol
        self.R = R
        self.sp = RectBivariateSpline(pol.th, pol.ph, R, kx=3, ky=3, s=0)

    def r(self, th, ph):
        return self.sp.ev(th, ph)

    def ponto(self, th, ph, off=0.0):
        th = np.asarray(th, float)
        ph = np.asarray(ph, float)
        r = self.sp.ev(th, ph)
        rt = self.sp.ev(th, ph, dx=1)
        rp = self.sp.ev(th, ph, dy=1)
        d = Polar.dir(th, ph)
        dt = np.stack([np.cos(th) * np.cos(ph), 0 * th, -np.sin(th) * np.cos(ph)], -1)
        dp = np.stack([-np.sin(th) * np.sin(ph), np.cos(ph) + 0 * th, -np.cos(th) * np.sin(ph)], -1)
        Pt = rt[..., None] * d + r[..., None] * dt
        Pp = rp[..., None] * d + r[..., None] * dp
        N = nz(np.cross(Pt, Pp))
        P = self.pol.cc + r[..., None] * d
        return P + N * np.asarray(off, float)[..., None], N

    def ponto_uv(self, UV, off=0.0):
        th, ph = thph_de(UV)
        return self.ponto(th, ph, off)


class GradeFina:
    """a mesma geometria do mapa polar com uma grade mais fina (o relevo fino entra depois da membrana)"""

    def __init__(self, pol, fator=2.5):
        self.cc = pol.cc
        self.th = np.linspace(pol.th[0], pol.th[-1], int((len(pol.th) - 1) * fator) + 1)
        self.ph = np.linspace(pol.ph[0], pol.ph[-1], int((len(pol.ph) - 1) * fator) + 1)
        self.base = pol


def refina(pol, R, fator=2.5):
    g = GradeFina(pol, fator)
    sp = RectBivariateSpline(pol.th, pol.ph, R, kx=3, ky=3, s=0)
    return g, sp(g.th, g.ph)


def alisa(R, sig, it=1):
    """desfoque gaussiano separável (em células da grade)"""
    from scipy.ndimage import gaussian_filter
    for _ in range(it):
        R = gaussian_filter(R, sig, mode="nearest")
    return R


# ---------------------------------------------------------------- contornos 2D e malha por Delaunay
def area2(P):
    x, y = P[:, 0], P[:, 1]
    return 0.5 * float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y))


def anti_horario(P, sim=True):
    """contorno no sentido pedido (sim = anti-horário)"""
    return P if (area2(P) > 0) == sim else P[::-1].copy()


def reamostra(P, passo=None, n=None):
    """pontos à mesma distância no contorno fechado P"""
    Q = np.vstack([P, P[:1]])
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
    if n is None:
        n = max(8, int(round(d[-1] / passo)))
    t = np.linspace(0, d[-1], n, endpoint=False)
    return np.stack([np.interp(t, d, Q[:, 0]), np.interp(t, d, Q[:, 1])], 1)


def reamostra_aberto(P, n=None, passo=None):
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    if n is None:
        n = max(2, int(round(d[-1] / passo)) + 1)
    t = np.linspace(0, d[-1], n)
    return np.stack([np.interp(t, d, P[:, k]) for k in range(P.shape[1])], 1)


def dentro(Q, P):
    """pontos Q (n,2) dentro do polígono P (k,2) (regra par-ímpar)"""
    x, y = Q[:, 0:1], Q[:, 1:2]
    a = P[None, :, :]
    b = np.roll(P, -1, 0)[None, :, :]
    cruza = ((a[..., 1] > y) != (b[..., 1] > y))
    with np.errstate(all="ignore"):
        xi = a[..., 0] + (y - a[..., 1]) * (b[..., 0] - a[..., 0]) / (b[..., 1] - a[..., 1])
    return (np.sum(cruza & (x < xi), 1) % 2) == 1


def dist_seg(Q, P, fechado=True):
    """distância de cada ponto Q até a polilinha P e o ponto mais perto"""
    a = P if fechado else P[:-1]
    b = np.roll(P, -1, 0) if fechado else P[1:]
    ab = b - a
    L2 = np.maximum(np.sum(ab * ab, 1), 1e-12)
    best = np.full(len(Q), np.inf)
    near = np.zeros_like(Q)
    for i0 in range(0, len(a), 256):
        aa, bb, LL = a[i0:i0 + 256], ab[i0:i0 + 256], L2[i0:i0 + 256]
        t = np.clip(np.einsum("nkd,kd->nk", Q[:, None, :] - aa[None], bb) / LL[None], 0, 1)
        pr = aa[None] + t[..., None] * bb[None]
        dd = np.linalg.norm(Q[:, None, :] - pr, axis=-1)
        k = np.argmin(dd, 1)
        m = dd[np.arange(len(Q)), k] < best
        best[m] = dd[np.arange(len(Q)), k][m]
        near[m] = pr[np.arange(len(Q)), k][m]
    return best, near


def normal_esq(P, fechado=True):
    """normal à esquerda da tangente de um contorno (fechado: para dentro, se a região fica à esquerda)"""
    T = np.roll(P, -1, 0) - np.roll(P, 1, 0) if fechado else np.gradient(P, axis=0)
    T = T / np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-12)
    return np.stack([-T[:, 1], T[:, 0]], 1)


def hexgrade(lo, hi, h):
    xs = np.arange(lo[0], hi[0] + h, h)
    ys = np.arange(lo[1], hi[1] + h, h * math.sqrt(3) / 2)
    P = []
    for j, y in enumerate(ys):
        P.append(np.stack([xs + (h / 2 if j % 2 else 0.0), np.full(len(xs), y)], 1))
    return np.vstack(P)


class Regiao:
    """região do plano das peças: contorno de fora (anti-horário) e furos (horários), cada beira com anéis
    (faixas de quadriláteros) às distâncias 'aneis' para dentro; o miolo por Delaunay de uma grade hexagonal"""

    def __init__(self, fora, furos=(), passo=0.6, aneis=(0.0,), passo_beira=None, extra=None, nome="", linhas=()):
        self.nome = nome
        pb = passo_beira or passo * 0.62
        lacos = [anti_horario(reamostra(fora, pb), True)] + [anti_horario(reamostra(f, pb), False) for f in furos]
        self.lacos = lacos
        self.fora = lacos[0]
        self.furos = lacos[1:]
        V, T, Dd = [], [], []
        inner = []
        n0 = 0
        for L in lacos:
            nin = normal_esq(L)
            k = len(L)
            idx0 = None
            for j, d in enumerate(aneis):
                V.append(L + nin * d)
                Dd.append(np.full(k, d))
                idx = n0 + np.arange(k)
                if idx0 is not None:
                    a, b = idx0, np.roll(idx0, -1)
                    c, e = np.roll(idx, -1), idx
                    T.append(np.stack([a, b, c], 1))
                    T.append(np.stack([a, c, e], 1))
                idx0 = idx
                n0 += k
            inner.append((idx0, L + nin * aneis[-1]))
        V = np.vstack(V)
        Dd = np.concatenate(Dd)
        # miolo: pontos da grade longe das beiras + os do anel de dentro
        dmax = aneis[-1]
        lo, hi = self.fora.min(0), self.fora.max(0)
        G = hexgrade(lo, hi, passo)
        G = G + 0.0
        # linhas (curvas abertas no plano) com pontos mais densos dos dois lados: tira a grade perto e põe faixas
        for Lc, offs, pl in linhas:
            Lc = reamostra_aberto(np.asarray(Lc, float), passo=pl)
            dl, _ = dist_seg(G, Lc, fechado=False)
            G = G[dl > max(abs(o) for o in offs) + passo * 0.55]
            nl = normal_esq(Lc, fechado=False)
            G = np.vstack([G] + [Lc + nl * o for o in offs])
        if extra is not None and len(extra):
            G = np.vstack([G, extra])
        ok = dentro(G, self.fora)
        for f in self.furos:
            ok &= ~dentro(G, f)
        G = G[ok]
        dist = np.full(len(G), np.inf)
        for L in lacos:
            dist = np.minimum(dist, dist_seg(G, L)[0])
        G = G[dist > dmax + passo * 0.62]
        ids_in = np.concatenate([i for i, _ in inner])
        Pin = np.vstack([V[ids_in], G])
        tri = Delaunay(Pin).simplices
        cen = Pin[tri].mean(1)
        ok = dentro(cen, inner[0][1])
        for _, Lf in inner[1:]:
            ok &= ~dentro(cen, Lf)
        tri = tri[ok]
        # índices: os do anel de dentro já existem; os da grade entram no fim
        mapa = np.concatenate([ids_in, len(V) + np.arange(len(G))])
        T.append(mapa[tri])
        V = np.vstack([V, G])
        Dd = np.concatenate([Dd, np.full(len(G), np.nan)])
        T = np.vstack(T)
        # todo triângulo anti-horário no plano
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
        cr = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        T[cr < 0] = T[cr < 0][:, [0, 2, 1]]
        self.V, self.T = V, T
        # bordas do anel de dentro que o Delaunay não fez (furo na malha)
        arestas = set()
        for t in tri:
            for i in range(3):
                arestas.add((t[i], t[(i + 1) % 3]))
                arestas.add((t[(i + 1) % 3], t[i]))
        falta = 0
        base = 0
        for ids, _ in inner:
            k = len(ids)
            for i in range(k):
                if (base + i, base + (i + 1) % k) not in arestas:
                    falta += 1
            base += k
        self.falta = falta
        # distância até a beira (de verdade, para o bisel) e direção para dentro
        dd = np.full(len(V), np.inf)
        near = np.zeros_like(V)
        for L in lacos:
            d_, n_ = dist_seg(V, L)
            m = d_ < dd
            dd[m] = d_[m]
            near[m] = n_[m]
        self.d = dd
        g = V - near
        nl = np.linalg.norm(g, axis=1, keepdims=True)
        # na beira (d = 0) a direção vem da normal do contorno
        gb = np.zeros_like(V)
        for L in lacos:
            nin = normal_esq(L)
            _, near_i = dist_seg(V, L)
            k = cKDTree(L).query(V)[1]
            m = np.linalg.norm(V - near_i, axis=1) < 1e-6
            gb[m] = nin[k[m]]
        self.g = np.where(nl > 1e-6, g / np.maximum(nl, 1e-12), gb)
        if falta:
            print("   aviso: região %s com %d bordas sem triângulo" % (nome, falta))


def levanta(campo, reg, h=None, dh=None, off=0.0):
    """vértices da região no 3D: raio do campo + h(d) para fora (d = distância até a beira) com a normal inclinada pelo
    bisel (dh = derivada de h)"""
    th, ph = thph_de(reg.V)
    P, N0 = campo.ponto(th, ph)
    hh = np.zeros(len(P)) + off if h is None else h(reg.d) + off
    N = N0
    if dh is not None:
        # direção para dentro da peça no 3D (gradiente da distância), tangente à casca
        th2, ph2 = thph_de(reg.V + reg.g * 0.02)
        P2, _ = campo.ponto(th2, ph2)
        gt = P2 - P
        gt = nz(gt - N0 * np.einsum("ij,ij->i", gt, N0)[:, None])
        s = dh(reg.d)
        N = nz(N0 - gt * s[:, None])
    return P + N0 * hh[:, None], N


# ---------------------------------------------------------------- utilidades 3D
def quadro(n, ref=(0.0, 1.0, 0.0)):
    """base (e1, e2) perpendicular a n"""
    n = nz(np.asarray(n, float))
    e1 = np.cross(ref, n)
    if np.linalg.norm(e1) < 1e-6:
        e1 = np.cross([1.0, 0.0, 0.0], n)
    e1 = nz(e1)
    return e1, np.cross(n, e1)


# ---------------------------------------------------------------- conferência
class Folga:
    """distância até a pele (pontos densos nos triângulos da pele)"""

    def __init__(self, cab, passo=0.12):
        T = cab.TL
        pts = [T.mean(1)]
        for i in range(3):
            pts.append(T[:, i])
        L = np.linalg.norm(T[:, 1] - T[:, 0], axis=1).max()
        k = max(2, int(math.ceil(L / passo)))
        for a in range(k + 1):
            for b in range(k + 1 - a):
                u, v = a / k, b / k
                pts.append(T[:, 0] * (1 - u - v) + T[:, 1] * u + T[:, 2] * v)
        self.P = np.unique(np.round(np.vstack(pts), 3), axis=0)
        self.kd = cKDTree(self.P)

    def dist(self, Q):
        return self.kd.query(Q)[0]


# ---------------------------------------------------------------- lente panorâmica
class Lente:
    """lente de uma peça só na frente dos dois olhos: z = f(x, y) no quadro do rosto, curva para os lados, reta de cima
    para baixo e inclinada (a parte de baixo mais para a frente). Coeficientes por programação linear: o mais perto do
    rosto possível com a folga pedida em cada ponto e sempre convexa"""

    def __init__(self, cab, contorno, folga, kappa=0.035, margem=0.6):
        from scipy.optimize import linprog
        self.cab = cab
        lo, hi = contorno.min(0) - margem, contorno.max(0) + margem
        xs = np.arange(lo[0], hi[0] + 1e-6, 0.12)
        ys = np.arange(lo[1], hi[1] + 1e-6, 0.12)
        X, Y = np.meshgrid(xs, ys, indexing="ij")
        Q = np.stack([X.ravel(), Y.ravel()], 1)
        ok = dentro(Q, contorno) | (dist_seg(Q, contorno)[0] < margem)
        Q = Q[ok]
        # o rosto dos dois lados (a lente fica simétrica)
        zs = np.maximum(cab.frente(Q[:, 0], Q[:, 1]), cab.frente(-Q[:, 0], Q[:, 1]))
        need = zs + folga(Q[:, 0], Q[:, 1])
        Tm = self.termos(Q[:, 0], Q[:, 1])
        # convexa para os lados em toda a lente
        D2 = self.termos_d2x(Q[::7, 0], Q[::7, 1])
        A_ub = np.vstack([-Tm, D2])
        b_ub = np.concatenate([-need, np.full(len(D2), -kappa)])
        res = linprog(Tm.sum(0), A_ub=A_ub, b_ub=b_ub, bounds=[(None, None)] * Tm.shape[1], method="highs")
        assert res.success, res.message
        self.c = res.x
        self.contorno = contorno

    @staticmethod
    def termos(x, y):
        x2 = x * x
        return np.stack([np.ones_like(x), y, x2, x2 * y, x2 * x2, x2 * x2 * y, x2 ** 3], -1)

    @staticmethod
    def termos_d2x(x, y):
        x2 = x * x
        z = np.zeros_like(x)
        return np.stack([z, z, 2 + z, 2 * y, 12 * x2, 12 * x2 * y, 30 * x2 * x2], -1)

    def z(self, x, y):
        return self.termos(np.asarray(x, float), np.asarray(y, float)) @ self.c

    def normal(self, x, y):
        x = np.asarray(x, float)
        y = np.asarray(y, float)
        c = self.c
        fx = 2 * x * (c[2] + c[3] * y) + 4 * x ** 3 * (c[4] + c[5] * y) + 6 * c[6] * x ** 5
        fy = c[1] + c[3] * x * x + c[5] * x ** 4
        return nz(np.stack([-fx, -fy, np.ones_like(x)], -1))

    def p(self, x, y):
        x = np.asarray(x, float)
        y = np.asarray(y, float)
        return np.stack([x, y, self.z(x, y)], -1)

    def raio_polar(self, pol, th, ph, t0=2.0, t1=16.0):
        """distância do centro polar até a lente em cada direção (bisseção); nan se não cruza"""
        d = Polar.dir(th, ph)
        lo = np.full(th.shape, t0)
        hi = np.full(th.shape, t1)

        def g(t):
            P = pol.cc + d * t[..., None]
            return self.z(P[..., 0], P[..., 1]) - P[..., 2]
        glo, ghi = g(lo), g(hi)
        ok = (glo > 0) & (ghi < 0)
        for _ in range(40):
            mid = (lo + hi) / 2
            gm = g(mid)
            lo = np.where(gm > 0, mid, lo)
            hi = np.where(gm > 0, hi, mid)
        return np.where(ok, (lo + hi) / 2, np.nan)


def contorno_visor(W, ytop, ybot, cai=0.55, sobe=1.0, nariz=0.95, nariz_w=1.45, ex=3.2, n=240):
    """contorno do visor visto de frente (x, y), anti-horário: em cima quase reto (desce 'cai' nas pontas), embaixo
    desce embaixo de cada olho, sobe 'nariz' no meio (por cima do nariz) e 'sobe' nas pontas; pontas redondas"""
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    c, s = np.cos(t), np.sin(t)
    u = np.sign(c) * np.abs(c) ** (2 / ex)
    v = np.sign(s) * np.abs(s) ** (2 / ex)
    x = W * u
    top = ytop - cai * u ** 2
    bot = ybot + sobe * u ** 4 + nariz * np.exp(-(x / nariz_w) ** 2)
    y = (top + bot) / 2 + (top - bot) / 2 * v
    return np.stack([x, y], 1)


def fecha(P):
    return np.vstack([P, P[:1]])


# ---------------------------------------------------------------- peças (cada uma guardada para a conferência)
PARTES = []


def poe(sup, nome, parte, V, N, UV, I, UV2=None):
    V = np.asarray(V, float).reshape(-1, 3)
    I = np.asarray(I, int).reshape(-1, 3)
    sup[nome].add(V, N, UV, I, UV2)
    PARTES.append((nome, parte, V, I))


def casca_membrana(pol, O, O_in, fixo, it=2500, sig=(1.6, 0.9)):
    """membrana presa em O nas células fixas (vedação e fora da peça) e por cima de O_in no resto; alisada no fim sem
    descer do obstáculo"""
    R = np.where(fixo, O, O_in)
    for _ in range(it):
        Aa = R.copy()
        Aa[1:-1, 1:-1] = 0.25 * (R[:-2, 1:-1] + R[2:, 1:-1] + R[1:-1, :-2] + R[1:-1, 2:])
        R = np.where(fixo, O, np.maximum(O_in, Aa))
    piso = np.where(fixo, O, O_in)
    for s in sig:
        R = np.maximum(alisa(R, s), piso)
    return R


def linha_relevo(UVg, pts, larg, alt, n=40):
    """relevo (cm para fora) de um friso pela curva pts (graus: lado, cima), perfil gaussiano de largura larg (cm)"""
    P = A.catmull(np.asarray(pts, float), n) if len(pts) > 2 else reamostra_aberto(np.asarray(pts, float), n)
    L = uvg(P[:, 0], P[:, 1])
    Q = UVg.reshape(-1, 2)
    d, t = proj_polilinha(Q, L)
    # o friso afina nas duas pontas (posição contínua ao longo da curva do ponto mais perto)
    ponta = ss(0.0, 0.22, t) * ss(1.0, 0.78, t)
    return (alt * ponta * np.exp(-(d / larg) ** 2)).reshape(UVg.shape[:-1])


def proj_polilinha(Q, L, bloco=20000):
    """distância de cada ponto Q até a polilinha aberta L e a posição (0..1, pelo comprimento) do ponto mais perto"""
    a, b = L[:-1], L[1:]
    e = b - a
    le = np.linalg.norm(e, axis=1)
    sL = np.concatenate([[0], np.cumsum(le)])
    dist = np.empty(len(Q))
    pos = np.empty(len(Q))
    for i0 in range(0, len(Q), bloco):
        q = Q[i0:i0 + bloco]
        w = q[:, None, :] - a[None]
        t = np.clip(np.einsum("nmk,mk->nm", w, e) / np.maximum(le ** 2, 1e-12), 0, 1)
        dd = np.linalg.norm(w - t[..., None] * e[None], axis=2)
        k = np.argmin(dd, 1)
        r = np.arange(len(q))
        dist[i0:i0 + bloco] = dd[r, k]
        pos[i0:i0 + bloco] = (sL[k] + t[r, k] * le[k]) / sL[-1]
    return dist, pos


# ---------------------------------------------------------------- tiras, almofada e fivelas (em volta da cabeça)
def cil_pele(cab, a, y, raio=0.3):
    """raio da pele no cilindro, o maior num disquinho em volta (as tiras não afundam entre dois fios de cabelo)"""
    a = np.asarray(a, float)
    y = np.asarray(y, float)
    out = cab.cil(np.angle(np.exp(1j * a)), y)
    for da, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (0.7, 0.7), (-0.7, 0.7), (0.7, -0.7), (-0.7, -0.7)):
        aa = a + da * raio / np.maximum(out, 3.0)
        out = np.maximum(out, cab.cil(np.angle(np.exp(1j * aa)), y + dy * raio))
    return out


def normal_cil(cab, a, y, folga=0.2, h=0.6):
    """normal da superfície (pele + folga) pelo mapa do cilindro, por diferenças"""
    def P(a_, y_):
        return cab.ponto_cil(a_, y_, cil_pele(cab, a_, y_) + folga)
    r = cil_pele(cab, a, y) + folga
    da = h / np.maximum(r, 3.0)
    N = nz(np.cross(P(a + da, y) - P(a - da, y), P(a, y + h) - P(a, y - h)))
    fora = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
    return np.where((np.einsum("ij,ij->i", N, fora) < 0)[:, None], -N, N)


def alisa_dir(Nn, it=3):
    Nn = Nn.copy()
    for _ in range(it):
        Nn[1:-1] = nz(Nn[:-2] + 2 * Nn[1:-1] + Nn[2:])
    return Nn


def caminho_tira(cab, ctrl, folga=0.2, n=36, alisa_it=25, ini=None):
    """caminho de uma tira em volta da cabeça: pontos de controle (graus em volta do eixo do cilindro, y); fica a
    'folga' por fora da pele (cabelo incluso), alisado sem afundar. ini: ponto 3D fixo do começo (a beira da máscara),
    de onde a tira desce esticada até encostar na cabeça. Devolve pontos e a direção para fora"""
    ctrl = [tuple(c) for c in ctrl]
    r_ini = None
    if ini is not None:
        ini = np.asarray(ini, float)
        ctrl[0] = (math.degrees(math.atan2(ini[0], ini[2] - cab.ZA)), float(ini[1]))
        r_ini = math.hypot(ini[0], ini[2] - cab.ZA)
    Q = A.catmull(np.asarray(ctrl, float), 10)
    a, y = Q[:, 0] * D2R, Q[:, 1]
    r0 = cil_pele(cab, a, y) + folga
    P0 = cab.ponto_cil(a, y, r0)
    P0 = reamostra_aberto(np.column_stack([P0, a, y]), n)
    a, y = P0[:, 3], P0[:, 4]
    piso = cil_pele(cab, a, y) + folga
    rr = piso.copy()
    if r_ini is not None:
        rr[0] = r_ini
    for _ in range(alisa_it):
        rr[1:-1] = np.maximum(0.5 * rr[1:-1] + 0.25 * (rr[:-2] + rr[2:]), piso[1:-1])
    P = cab.ponto_cil(a, y, rr)
    if ini is not None:
        P[0] = ini
    return P, alisa_dir(normal_cil(cab, a, y, folga), 4)


def cinta(P, ref, w, t, s0=0.0):
    """fita de tecido (seção retangular w x t) pelo caminho P com a cara para 'ref'; faces lisas (normais de cada
    face, sem arredondar a fita). UV = (comprimento em cm, através); UV2 = cm/10 para a trama"""
    P = np.asarray(P, float)
    T = nz(np.gradient(P, axis=0))
    Nn = nz(ref - T * np.einsum("ij,ij->i", ref, T)[:, None])
    B = np.cross(T, Nn)
    s = s0 + np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    m = len(P)
    faces = [(Nn * t / 2, B * w / 2, Nn), (-Nn * t / 2, -B * w / 2, -Nn), (B * w / 2, -Nn * t / 2, B), (-B * w / 2, Nn * t / 2, -B)]
    V, N, UV, I = [], [], [], []
    for off, half, nn in faces:
        k = len(V) and sum(len(v) for v in V)
        a = P + off - half
        b = P + off + half
        V.append(np.vstack([a, b]))
        N.append(np.vstack([nn, nn]))
        UV.append(np.vstack([np.column_stack([s, np.zeros(m)]), np.column_stack([s, np.ones(m)])]))
        ia = k + np.arange(m - 1)
        ib = k + m + np.arange(m - 1)
        I.append(np.stack([ia, ia + 1, ib + 1], 1))
        I.append(np.stack([ia, ib + 1, ib], 1))
    V, N, UV = np.vstack(V), np.vstack(N), np.vstack(UV)
    I = orienta(V, N, np.vstack(I))
    return V, N, UV, I, np.column_stack([UV[:, 0] / 10.0, UV[:, 1] * w / 10.0])


def tampa_cinta(P, ref, w, t, fim):
    """fecha a ponta de uma cinta"""
    i = 0 if fim == 0 else len(P) - 1
    T = nz(np.gradient(np.asarray(P, float), axis=0))[i]
    Nn = nz(ref[i] - T * ref[i].dot(T))
    B = np.cross(T, Nn)
    c = P[i]
    V = np.array([c - B * w / 2 - Nn * t / 2, c + B * w / 2 - Nn * t / 2, c + B * w / 2 + Nn * t / 2, c - B * w / 2 + Nn * t / 2])
    nn = -T if fim == 0 else T
    N = np.tile(nn, (4, 1))
    I = orienta(V, N, np.array([[0, 1, 2], [0, 2, 3]]))
    return V, N, None, I


def fivela(c, T, Nn, w, h, t=0.12, e=0.13):
    """fivela retangular de metal (moldura) em volta da fita: centro c, T ao longo da fita, Nn para fora"""
    T = nz(T)
    Nn = nz(Nn - T * Nn.dot(T))
    B = np.cross(T, Nn)
    out = []
    for sg in (1, -1):
        out.append(caixa(c + B * sg * (w / 2 - e / 2), T * h / 2, B * e / 2, Nn * t / 2))
        out.append(caixa(c + T * sg * (h / 2 - e / 2), T * e / 2, B * (w / 2 - e), Nn * t / 2))
    # barra do meio (onde a fita dá a volta)
    out.append(caixa(c, T * e * 0.4, B * (w / 2 - e), Nn * t * 0.45))
    return out


def normais_malha(V, I):
    Nn = np.zeros_like(V)
    fn = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]])
    for k in range(3):
        np.add.at(Nn, I[:, k], fn)
    return nz(Nn)


def almofada(cab, a0, y0, w, h, esp=0.3, raio=1.1, folga=0.2, passo=0.7):
    """almofada atrás da cabeça (onde as tiras se juntam): retângulo arredondado w x h (cm) no cilindro, centro
    (a0 graus, y0), com a beira arredondada"""
    ra = float(cab.cil(np.angle(np.exp(1j * a0 * D2R)), y0))
    q = A.retangulo(w, h, raio, 4)
    reg = Regiao(q, [], passo=passo, aneis=(0.0, 0.08, 0.2, 0.36), nome="almofada")
    a = a0 * D2R + reg.V[:, 0] / ra
    y = y0 + reg.V[:, 1]
    hh = esp * np.sqrt(np.clip(1 - (1 - np.clip(reg.d / 0.4, 0, 1)) ** 2, 0, 1)) * 0.8 + esp * 0.2
    base = cil_pele(cab, a, y, 0.5)
    # base lisa (o cabelo de trás tem fios): média com os vizinhos da grade
    P = cab.ponto_cil(a, y, base + folga + hh)
    I = reg.T.copy()
    N = normais_malha(P, I)
    fora = nz(np.stack([np.sin(a), 0 * a, np.cos(a)], 1))
    N = np.where((np.einsum("ij,ij->i", N, fora) < 0)[:, None], -N, N)
    I = orienta(P, N, I)
    return P, N, reg.V / 10.0, I, reg.V / 10.0


def raio_sagital(cab, cen, psi):
    """raio da cabeça (cabelo incluso) no plano do meio, a partir de cen, nos ângulos psi (0 = frente, 90 = em cima)"""
    d = np.stack([np.zeros_like(psi), np.sin(psi), np.cos(psi)], 1)
    T = cab.TL
    perto = np.abs(T[:, :, 0]).min(1) < 1.5
    T = T[perto]
    t = A._mt(np.repeat(np.asarray(cen, float)[None], len(d), 0), d, T[:, 0], T[:, 1], T[:, 2])
    with np.errstate(all="ignore"):
        return np.nanmax(t, 1)



def arnes(sup, cab, pol, campo, UVp, M, tiras, topo=True, base="borracha"):
    """tiras da máscara até uma almofada atrás da cabeça. tiras: (nome, altura na beira (graus), direção na peça
    (lado, cima), controle (graus no cilindro, y), canto da almofada ("cima"/"baixo"), opções). Opções: th (lado do
    começo em vez da beira), dentro (cm da beira até a fivela), ressalto/fivela (False para não pôr). topo: tira por
    cima da cabeça (superfície "orelha", some com capacete)"""
    cab.cilindro()
    ZA = cab.ZA

    def beira_lado(phd):
        """lado (graus) da beira de fora na altura phd (lado esquerdo)"""
        V = phd * D2R * RREF
        a, b = UVp, np.roll(UVp, -1, 0)
        cr = (a[:, 1] - V) * (b[:, 1] - V) <= 0
        t = (V - a[cr, 1]) / np.where(np.abs(b[cr, 1] - a[cr, 1]) < 1e-9, 1e-9, b[cr, 1] - a[cr, 1])
        U = (a[cr, 0] + (b[cr, 0] - a[cr, 0]) * t).max()
        return math.degrees(U / (RREF * math.cos(phd * D2R)))

    def beira_cima():
        m = np.abs(UVp[:, 0]) < 0.6
        return math.degrees(UVp[m, 1].max() / RREF)
    pad_y, pad_w, pad_h = M.get("almofada_y", 2.2), M.get("almofada_w", 5.4), M.get("almofada_h", 3.8)
    esp_p = 0.3
    poe(sup, "tira", "almofada", *almofada(cab, 180.0, pad_y, pad_w, pad_h, esp=esp_p))
    ra = float(cab.cil(math.pi, pad_y))
    da = math.degrees((pad_w / 2 - 0.85) / ra)
    wt, tt = M.get("tira_w", 1.5), 0.12

    def no_pad(P):
        """pontos em cima da almofada sobem a espessura dela"""
        a = np.degrees(np.arctan2(P[:, 0], P[:, 2] - ZA))
        dentro_ = (np.abs(np.abs(a) - 180) < math.degrees((pad_w / 2 - 0.2) / ra)) & (np.abs(P[:, 1] - pad_y) < pad_h / 2 - 0.2)
        fora = nz(np.stack([P[:, 0], 0 * P[:, 0], P[:, 2] - ZA], 1))
        return P + fora * (esp_p * dentro_)[:, None]

    def fixacao(th_e, ph_e, dirc, dentro_cm=1.15, fora_cm=0.9, ressalto=True):
        """fivela presa na peça (dentro da beira) com um ressalto embaixo; a tira sai dela, passa por cima da beira e
        desce até a cabeça. Devolve os primeiros pontos da tira, a direção da fivela, a normal e as normais da tira"""
        dth, dph = dirc
        L = math.hypot(dth, dph)
        dth, dph = dth / L, dph / L
        rr = float(campo.r(th_e * D2R, ph_e * D2R))

        def em(u, off):
            th_, ph_ = (th_e + math.degrees(u / rr) * dth) * D2R, (ph_e + math.degrees(u / rr) * dph) * D2R
            return campo.ponto(th_, ph_, off)
        pb, nb = em(-dentro_cm, 0.22)
        pa, na = em(-dentro_cm - 0.65, 0.0)
        pc, nc = em(-dentro_cm + 0.65, 0.0)
        if ressalto:
            poe(sup, base, "ressalto", *cinta(np.array([pa - na * 0.05, (pa + pc) / 2 + nb * 0.06, pc - nc * 0.05]),
                                              np.array([na, nb, nc]), wt + 0.55, 0.26)[:4])
        q, nq = [pb + nb * 0.02], [nb]
        for u, off in ((-0.55, 0.3), (-0.15, 0.4), (0.15, 0.38)):
            if u > -dentro_cm + 0.2:
                p_, n_ = em(u, off)
                q.append(p_)
                nq.append(n_)
        th_o, ph_o = (th_e + math.degrees(fora_cm / rr) * dth) * D2R, (ph_e + math.degrees(fora_cm / rr) * dph) * D2R
        q.append(pol.cc + Polar.dir(th_o, ph_o) * (pol.pele(th_o, ph_o) + 0.3))
        nq.append(nq[-1])
        return np.array(q), nz(pc - pa), nb, np.array(nq)

    for lado in (1, -1):
        for nome_t, ph_e, dirc, ctrl, canto, op in tiras:
            fim = (180 - da, pad_y + pad_h / 2 - 0.75) if canto == "cima" else (180 - da, pad_y - pad_h / 2 + 0.75)
            th_b = beira_lado(ph_e)
            dentro_cm = op.get("dentro", 1.15)
            if "th" in op:
                dentro_cm = (th_b - op["th"]) * D2R * float(campo.r(th_b * D2R, ph_e * D2R)) * math.cos(ph_e * D2R)
            q0, t_b, n_b, nq0 = fixacao(lado * th_b, ph_e, (lado * dirc[0], dirc[1]), dentro_cm, op.get("fora", 0.9),
                                        op.get("ressalto", True))
            c = [(0.0, 0.0)] + [(lado * a, y) for a, y in ctrl] + [(lado * fim[0], fim[1])]
            P, fora = caminho_tira(cab, c, folga=0.22, n=M.get("tira_n", 22), ini=q0[-2])
            P = np.vstack([q0[:-2], P])
            P = no_pad(P)
            fora = alisa_dir(np.vstack([nq0[:-2], fora]), 2)
            poe(sup, "tira", nome_t, *cinta(P, fora, wt, tt))
            for fim_ in (0, -1):
                poe(sup, "tira", nome_t, *tampa_cinta(P, fora, wt, tt, fim_))
            if op.get("fivela", True):
                for parte in fivela(q0[0] + n_b * 0.02, t_b, n_b, wt + 0.4, 1.0):
                    poe(sup, "detalhe", "fivela", *parte)
    if not topo:
        return
    # de cima: da beira de cima da testa por cima da cabeça até a almofada (some com capacete: superfície "orelha")
    ph_t = beira_cima()
    q0, t_b, n_b, nq0 = fixacao(0.0, ph_t, (0.0, 1.0), dentro_cm=1.05, fora_cm=0.6)
    for parte in fivela(q0[0] + n_b * 0.02, t_b, n_b, wt + 0.4, 1.0):
        poe(sup, "detalhe", "fivela", *parte)
    p_b = q0[-2]
    cen = np.array([0.0, 0.5, -5.5])
    v0 = p_b - cen
    psi0 = math.atan2(v0[1], v0[2])
    yfim = pad_y + pad_h / 2 - 0.5
    zfim = ZA - ra - esp_p
    psi1 = math.atan2(yfim - cen[1], zfim - cen[2])
    psi = np.linspace(psi0, psi1, 24)
    rr = raio_sagital(cab, cen, psi)
    rr = A.preenche(rr[None, :])[0] if np.isnan(rr).any() else rr
    for _ in range(30):
        rr[1:-1] = 0.5 * rr[1:-1] + 0.25 * (rr[:-2] + rr[2:])
    piso = rr - M.get("topo_afunda", 0.1)
    rr = piso.copy()
    rr[0] = np.linalg.norm(p_b - cen)
    for _ in range(25):
        rr[1:-1] = np.maximum(0.5 * rr[1:-1] + 0.25 * (rr[:-2] + rr[2:]), piso[1:-1])
    P = cen + np.stack([0 * psi, np.sin(psi), np.cos(psi)], 1) * rr[:, None]
    P[0] = p_b
    P = np.vstack([q0[:-2], P])
    P = no_pad(P)
    fora = nz(P - cen)
    fora[:len(q0) - 2] = nq0[:-2]
    fora = alisa_dir(fora, 2)
    poe(sup, "orelha", "topo", *cinta(P, fora, wt, tt))
    for fim_ in (0, -1):
        poe(sup, "orelha", "topo", *tampa_cinta(P, fora, wt, tt, fim_))


def mascara_gas(cab, M):
    sup = {k: Malha() for k in ("borracha", "lente", "aro", "filtro", "detalhe", "tira", "orelha")}
    pol = Polar(cab, M.get("centro", (0.0, -1.5, -3.5)))
    TH, PH = np.meshgrid(pol.th, pol.ph, indexing="ij")
    Ps = pol.cc + Polar.dir(TH, PH) * pol.R[..., None]          # pele no 3D em cada direção
    UVg = uv_de(TH, PH)
    flat = UVg.reshape(-1, 2)
    # ---- visor: contorno visto de frente e a lente
    Cv = contorno_visor(M["visor_w"], M["visor_top"], M["visor_bot"], M.get("visor_cai", 0.55),
                        M.get("visor_sobe", 1.0), M.get("visor_nariz", 0.95))
    olhos = cab.olhos_l

    def folga_lente(x, y):
        d = np.min([np.hypot(x - o[0], (y - o[1]) * 1.3) for o in olhos], 0)
        return 0.8 + 1.1 * (1 - ss(1.2, 2.6, d)) + 0.45 * ss(4.3, 6.0, np.abs(x))
    lente = Lente(cab, Cv, folga_lente)
    print("   lente: z(0,0)=%.2f z(olho)=%.2f z(%.1f,0)=%.2f" % (lente.z(0, 0), lente.z(olhos[0][0], 0), M["visor_w"],
                                                              lente.z(M["visor_w"], 0)))
    Cv3 = lente.p(Cv[:, 0], Cv[:, 1])
    th_v, ph_v, _ = pol.ang(Cv3)
    UVv = anti_horario(uv_de(th_v, ph_v))
    # ---- contorno de fora da peça (graus: lado, cima; o lado esquerdo do personagem, espelhado)
    per = np.array(M["contorno"], float)
    per = np.vstack([per, per[::-1][1:-1] * np.array([-1.0, 1.0])])
    per = A.catmull(np.vstack([per, per[:3]]), 8)[: -8 * 3 + 1]
    UVp = anti_horario(uvg(per[:, 0], per[:, 1]))
    # ---- obstáculo: pele + folga (mais na boca, na mandíbula e no queixo), o visor e o bojo do nariz e da boca
    fb, fq = M.get("folga", 0.8), M.get("folga_boca", 1.05)
    boca = ss(-3.0, -4.6, Ps[..., 1])
    # envelope liso por cima da pele (os fios do cabelo na testa e nas têmporas não marcam a borracha)
    Rsm = pol.R.copy()
    for sg in M.get("envelope", (2.5, 1.5)):
        Rsm = np.maximum(alisa(Rsm, sg), pol.R)
    O = Rsm + fb + (fq - fb) * boca + M.get("folga_testa", 0.22) * ss(16 * D2R, 30 * D2R, PH)
    Rl = lente.raio_polar(pol, TH, PH)
    dv, _ = dist_seg(flat, UVv)
    perto_v = (dentro(flat, UVv) | (dv < 0.55)).reshape(TH.shape) & np.isfinite(Rl)
    O_in = np.where(perto_v, np.maximum(O, np.nan_to_num(Rl) + 0.04), O)
    # proa: a frente embaixo do visor vai para a frente até o bocal (o copo do nariz e da boca) e volta no queixo
    pc, pw = M.get("proa_c", -36.0) * D2R, M.get("proa_th", 30.0) * D2R
    sobe = ss(M.get("proa_ini", -6.0) * D2R, (M.get("proa_ini", -6.0) - 20.0) * D2R, PH)
    desce = 1.0 - M.get("proa_queixo", 0.55) * ss(pc - 8 * D2R, pc - 34 * D2R, PH)
    proa = M.get("proa", 1.6) * sobe * desce * np.exp(-(TH / pw) ** 2)
    O_in = O_in + proa
    dentro_p = dentro(flat, UVp).reshape(TH.shape)
    dper = dist_seg(flat, UVp)[0].reshape(TH.shape)
    fixo = ~dentro_p | (dper < M.get("selo", 0.55))
    # a beira do furo do visor fica presa logo acima da lente (entra por baixo do aro)
    banda_v = (dentro(flat, UVv) | (dv < M.get("banda_visor", 0.35))).reshape(TH.shape) & np.isfinite(Rl)
    O_pin = np.where(banda_v & ~fixo, np.nan_to_num(Rl) + 0.06, O)
    R = casca_membrana(pol, O_pin, O_in, fixo | banda_v, M.get("it", 2500))
    # relevo moldado numa grade mais fina: frisos nas bochechas (descem do canto de baixo do visor para o queixo)
    pf, R = refina(pol, R, 2.5)
    THf, PHf = np.meshgrid(pf.th, pf.ph, indexing="ij")
    UVf = uv_de(THf, PHf)
    fixo_f = dist_seg(UVf.reshape(-1, 2), UVp)[0].reshape(THf.shape) < M.get("selo", 0.55) + 0.25
    fixo_f |= ~dentro(UVf.reshape(-1, 2), UVp).reshape(THf.shape)
    rel = np.zeros_like(R)
    for lado in (1, -1):
        for pts, alt, lg in M.get("frisos", []):
            rel += linha_relevo(UVf, [(lado * a, b) for a, b in pts], lg, alt)
    R = R + rel * (~fixo_f)
    campo0 = Campo(pf, R)
    # painel do focinho: a borracha do meio, embaixo do visor, é mais grossa, com um degrau na costura moldada
    costura = M.get("costura")
    linhas, Cg = [], None
    if costura:
        Cg = A.catmull(np.asarray(costura, float), 8)            # graus, lado esquerdo, de cima para baixo
        e0, e1 = M.get("costura_ext", ((24.0, 6.0), (4.0, -95.0)))
        poly = np.vstack([[e0], Cg, [e1]])
        poly = np.vstack([poly, poly[::-1] * np.array([-1.0, 1.0])])
        polyUV = uvg(poly[:, 0], poly[:, 1])
        Qf = UVf.reshape(-1, 2)
        dpol = dist_seg(Qf, polyUV)[0]
        sd = np.where(dentro(Qf, polyUV), dpol, -dpol).reshape(THf.shape)
        dvis = dist_seg(Qf, UVv)[0].reshape(THf.shape)
        dper_f = dist_seg(Qf, UVp)[0].reshape(THf.shape)
        w = M.get("degrau_w", 0.35)
        degr = M.get("degrau", 0.3) * ss(-w, w, sd) * ss(0.4, 1.0, dvis) * ss(0.8, 1.8, dper_f)
        R = R + degr * (~fixo_f)
        for lado in (1, -1):
            linhas.append((uvg(lado * Cg[:, 0], Cg[:, 1]), (-0.7, -0.35, 0.0, 0.35, 0.7), 0.55))
    pol_f = pf
    campo = Campo(pol_f, R)
    # ---- peça de borracha: malha da região entre o contorno de fora e o visor
    reg = Regiao(UVp, [UVv], passo=M.get("passo", 0.9), aneis=(0.0, 0.4), nome="borracha", linhas=linhas)
    P, N = levanta(campo, reg)
    poe(sup, "borracha", "peça", P, N, reg.V / 20.0, orienta(P, N, reg.T), reg.V / 10.0)
    # ---- costura moldada por cima do degrau (some para dentro da borracha perto do queixo)
    if costura:
        perf_c = np.array([[0.25, -0.22], [0.19, 0.07], [0.0, 0.15], [-0.19, 0.07], [-0.25, -0.22]])
        for lado in (1, -1):
            CU = reamostra_aberto(uvg(lado * Cg[:, 0], Cg[:, 1]), passo=0.65)
            th_c, ph_c = thph_de(CU)
            P_c = campo.ponto(th_c, ph_c)[0]
            N_c = campo0.ponto(th_c, ph_c)[1]
            t = np.linspace(0, 1, len(CU))
            fim = ss(0.8, 1.0, t)
            P_c = P_c - N_c * (0.3 * fim)[:, None]
            poe(sup, "borracha", "costura", *varre(P_c, N_c, perf_c, False, 1.0 - 0.35 * fim))
    # ---- vedação enrolada na beira de fora
    Lp = reamostra(UVp, M.get("selo_passo", 1.0))
    Pp, Np = campo.ponto(*thph_de(Lp))
    perf = np.array([[0.2, 0.0], [0.08, 0.21], [-0.25, 0.2], [-0.42, 0.0], [-0.1, -0.17]])
    poe(sup, "borracha", "vedação", *varre(Pp, Np, perf, True))
    # ---- lente (por baixo do aro: contorno 0.25 para fora)
    Cva = anti_horario(Cv)
    Cl = Cva - normal_esq(Cva) * 0.25
    rl = Regiao(Cl, [], passo=0.8, aneis=(0.0,), nome="lente")
    PL = lente.p(rl.V[:, 0], rl.V[:, 1])
    NL = lente.normal(rl.V[:, 0], rl.V[:, 1])
    yt, yb = Cl[:, 1].max(), Cl[:, 1].min()
    UVL = np.stack([(rl.V[:, 0] - Cl[:, 0].min()) / np.ptp(Cl[:, 0]), (yt - rl.V[:, 1]) / (yt - yb)], 1)
    poe(sup, "lente", "lente", PL, NL, UVL, orienta(PL, NL, rl.T))
    # ---- aro que prende o visor (por cima da lente e da borracha) e os parafusos
    Cr = reamostra(Cva, n=M.get("aro_n", 64))
    Pr = lente.p(Cr[:, 0], Cr[:, 1])
    Nr = lente.normal(Cr[:, 0], Cr[:, 1])
    perf_aro = np.array([[0.36, 0.0], [0.3, 0.3], [-0.24, 0.3], [-0.3, 0.12], [-0.3, -0.02], [0.3, -0.02]])
    poe(sup, "aro", "aro", *varre(Pr, Nr, perf_aro, True))
    s_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fecha(Pr), axis=0), axis=1))])
    nparaf = M.get("parafusos", 10)
    for k in range(nparaf):
        sk = (k + 0.5) / nparaf * s_[-1]
        i = int(np.searchsorted(s_, sk)) % len(Pr)
        c0 = Pr[i] + Nr[i] * 0.28
        poe(sup, "detalhe", "parafuso", *torno(c0, Nr[i], [(0.14, 0.0), (0.14, 0.045), (0.09, 0.09), (0.0, 0.1)], 6))
    # ---- saia de dentro: da beira da lente até perto do rosto (visto pela lente, fecha o vão)
    Ci = reamostra(Cva, n=64)
    Pi = lente.p(Ci[:, 0], Ci[:, 1]) - lente.normal(Ci[:, 0], Ci[:, 1]) * 0.03
    thi, phi, _ = pol.ang(Pi)
    Pf = pol.cc + Polar.dir(thi, phi) * (pol.pele(thi, phi) + M.get("saia_folga", 0.8))[:, None]
    G = np.stack([Pi, Pf], 1)
    Ng = nz(Pi.mean(0) - G)
    V_, N_, U_, I_ = A.grade(G, Ng, np.zeros((len(Ci), 2, 2)), True, False)
    poe(sup, "borracha", "saia", V_, N_, U_, orienta(V_, N_, I_))
    # ---- bocal no queixo e o filtro rosqueado na frente
    p0, n0 = campo.ponto(0.0, M.get("bocal_ph", -36.0) * D2R)
    ax = nz(n0 + np.array([0.0, -M.get("bocal_desce", 0.22), 0.0]))
    e1, e2 = quadro(ax)
    poe(sup, "aro", "bocal", *torno(p0 - ax * 0.45, ax, [(1.5, 0.0), (1.62, 0.4), (1.62, 0.9), (1.5, 1.05),
                                                          (1.38, 1.05)], 18, e2))
    poe(sup, "detalhe", "anel", *torno(p0 + ax * 1.0, ax, [(1.38, 0.0), (1.5, 0.05), (1.5, 0.32), (1.38, 0.37)], 18, e2))
    c1 = p0 + ax * 1.3
    rf, lf = M.get("filtro_r", 2.5), M.get("filtro_l", 3.1)
    perf_f = [(1.25, 0.0), (1.25, 0.28), (rf * 0.92, 0.42), (rf, 0.68), (rf, lf - 0.3), (rf * 0.94, lf - 0.05),
              (rf * 0.66, lf), (rf * 0.6, lf - 0.13), (rf * 0.26, lf - 0.13), (rf * 0.22, lf + 0.03), (0.0, lf + 0.05)]
    poe(sup, "filtro", "filtro", *torno(c1, ax, perf_f, 22, e2))
    nfr = M.get("frisos_filtro", 14)
    for k in range(nfr):
        a = 2 * math.pi * k / nfr
        rd = math.cos(a) * e1 + math.sin(a) * e2
        tg = np.cross(ax, rd)
        cc_ = c1 + ax * ((0.8 + lf - 0.4) / 2) + rd * (rf + 0.06)
        poe(sup, "filtro", "friso", *caixa(cc_, ax * ((lf - 1.3) / 2), tg * 0.13, rd * 0.1))
    # ---- válvula de saída de ar embaixo do queixo
    p2, n2 = campo.ponto(0.0, M.get("valvula_ph", -57.0) * D2R)
    ax2 = nz(n2 + np.array([0.0, -0.35, 0.0]))
    f1, f2 = quadro(ax2)
    poe(sup, "aro", "válvula", *torno(p2 - ax2 * 0.3, ax2, [(0.95, 0.0), (1.0, 0.35), (0.95, 0.62), (0.7, 0.72), (0.0, 0.74)], 16, f2))
    for k in (-1, 0, 1):
        poe(sup, "detalhe", "válvula", *caixa(p2 + ax2 * 0.42 + f2 * (k * 0.28), f1 * 0.62 * math.sqrt(1 - (k * 0.3) ** 2),
                                             f2 * 0.06, ax2 * 0.2))
    # ---- aranha de cinco tiras: aba de borracha na beira da peça, fivela, tira até a almofada atrás da cabeça
    arnes(sup, cab, pol, campo, UVp, M, [
        ("têmpora", M.get("tempora_ph", 24.0), (1.0, 0.15), M["tira_tempora"], "cima", {}),
        ("baixo", M.get("baixo_ph", -46.0), (1.0, M.get("baixo_sobe", 0.45)), M["tira_baixo"], "baixo", {})],
        topo=True, base="borracha")
    return sup, dict(pol=pol, campo=campo, lente=lente, reg=reg)


# ---------------------------------------------------------------- máscara robô
def _lacos_poly(g):
    """contorno de fora (anti-horário) e furos (horários) de um polígono do shapely"""
    ext = anti_horario(np.array(g.exterior.coords)[:-1])
    furos = [anti_horario(np.array(r.coords)[:-1], False) for r in g.interiors]
    return ext, furos


def bisel(H, b, dip=0.06, inclina=4.0):
    """altura h(d) de uma placa (beira arredondada de largura b que desce até -dip) e a derivada (limitada)"""
    def h(d):
        t = np.clip(d / b, 0.0, 1.0)
        return -dip + (H + dip) * np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1))

    def dh(d):
        t = np.clip(d / b, 0.0, 1.0)
        q = np.sqrt(np.clip(1 - (1 - t) ** 2, 1e-4, 1))
        return np.minimum((H + dip) / b * (1 - t) / q, inclina)
    return h, dh


def placa_malha(campo, g, H, b, passo, dip=0.06, aneis=(0.0, 0.1, 0.24), nome="", passo_beira=0.42):
    ext, furos = _lacos_poly(g)
    reg = Regiao(ext, furos, passo=passo, aneis=aneis, passo_beira=min(passo_beira, passo * 0.55), nome=nome)
    h, dh = bisel(H, b, dip)
    P, N = levanta(campo, reg, h, dh)
    return P, N, reg.V / 10.0, orienta(P, N, reg.T), reg.V / 10.0


def mascara_robo(cab, M):
    from shapely.geometry import Polygon, LineString, Point, box
    from shapely.ops import unary_union
    sup = {k: Malha() for k in ("casco", "placa", "visor", "led", "detalhe", "tira")}
    pol = Polar(cab, M.get("centro", (0.0, -1.5, -3.5)))
    TH, PH = np.meshgrid(pol.th, pol.ph, indexing="ij")
    Ps = pol.cc + Polar.dir(TH, PH) * pol.R[..., None]
    UVg = uv_de(TH, PH)
    flat = UVg.reshape(-1, 2)
    per = np.array(M["contorno"], float)
    per = np.vstack([per, per[::-1][1:-1] * np.array([-1.0, 1.0])])
    per = A.catmull(np.vstack([per, per[:3]]), 8)[: -8 * 3 + 1]
    UVp = anti_horario(uvg(per[:, 0], per[:, 1]))
    # ---- casca de baixo (escura): membrana por cima da pele + folga, presa na beira
    fb, fq = M.get("folga", 0.8), M.get("folga_boca", 1.05)
    boca = ss(-3.0, -4.6, Ps[..., 1])
    # envelope liso por cima da pele: dilata (os picos dos fios de cabelo se espalham) e alisa
    from scipy.ndimage import maximum_filter
    k_d, s_d = M.get("envelope_dil", (7, 2.8))
    Rsm = np.maximum(alisa(maximum_filter(pol.R, size=k_d, mode="nearest"), s_d), pol.R)
    O = Rsm + fb + (fq - fb) * boca + M.get("folga_testa", 0.22) * ss(16 * D2R, 30 * D2R, PH)
    O_in = O.copy()
    for (tc, pc_, wt_, wp_, alt) in M.get("volumes", []):
        O_in = O_in + alt * np.exp(-((TH - tc * D2R) / (wt_ * D2R)) ** 2 - ((PH - pc_ * D2R) / (wp_ * D2R)) ** 2)
    dentro_p = dentro(flat, UVp).reshape(TH.shape)
    dper = dist_seg(flat, UVp)[0].reshape(TH.shape)
    fixo = ~dentro_p | (dper < M.get("selo", 0.55))
    R = casca_membrana(pol, O, O_in, fixo, M.get("it", 2500), M.get("alisa_casca", (1.6, 0.9)))
    pf, R = refina(pol, R, 2.5)
    # escultura depois da membrana (grade fina): sobrancelha por cima do visor, maçãs do rosto, nariz e queixo
    THf, PHf = np.meshgrid(pf.th, pf.ph, indexing="ij")
    UVf = uv_de(THf, PHf)
    Qf = UVf.reshape(-1, 2)
    dper_f = dist_seg(Qf, UVp)[0].reshape(THf.shape)
    solto = dentro(Qf, UVp).reshape(THf.shape) * ss(M.get("selo", 0.55) + 0.2, M.get("selo", 0.55) + 1.2, dper_f)
    rel = np.zeros_like(R)
    for pts, alt, lg, esp in M.get("relevos", []):
        for l in ((1, -1) if esp else (1,)):
            rel += linha_relevo(UVf, [(l * a, b) for a, b in pts], lg, alt)
    R = R + rel * solto
    campo = Campo(pf, R)
    reg = Regiao(UVp, [], passo=M.get("passo_base", 1.5), aneis=(0.0, 0.4), nome="base")
    P, N = levanta(campo, reg)
    poe(sup, "placa", "base", P, N, reg.V / 10.0, orienta(P, N, reg.T), reg.V / 10.0)
    Lp = reamostra(UVp, M.get("aro_passo", 1.3))
    Pp, Np = campo.ponto(*thph_de(Lp))
    perf = np.array([[0.16, 0.0], [0.06, 0.2], [-0.25, 0.2], [-0.4, 0.0], [-0.1, -0.15]])
    poe(sup, "placa", "beira", *varre(Pp, Np, perf, True))

    # ---- desenho das placas no plano: faixa do visor, módulos dos lados, fendas, respiros e a grade da boca
    def curva(pts, n=6):
        P_ = np.asarray(pts, float)
        if len(P_) > 2:
            P_ = A.catmull(P_, n)
        return uvg(P_[:, 0], P_[:, 1])

    def espelha(pts):
        pts = np.asarray(pts, float)
        return np.vstack([pts[::-1] * np.array([-1.0, 1.0]), pts[1:]])
    R0 = Polygon(UVp)
    Rin = R0.buffer(-M.get("margem", 0.75))
    fenda = M.get("fenda", 0.3)
    vc = curva(espelha(M["visor_cima"]))
    vb = curva(espelha(M["visor_baixo"]))
    faixa = Polygon(np.vstack([vb, vc[::-1]])).buffer(0)
    thm, phm, rm = M["modulo_th"], M["modulo_ph"], M["modulo_r"]
    mods = [Point(*uvg(l * thm, phm)).buffer(rm * RREF / float(campo.r(thm * D2R, phm * D2R)), 48) for l in (1, -1)]
    cost = [LineString(curva(espelha(M["costura_queixo"])))]
    for l in (1, -1):
        cost.append(LineString(curva([(l * a, b) for a, b in M["costura_nariz"]])))
    for c_ in M.get("costuras_extra", []):
        for l in (1, -1):
            cost.append(LineString(curva([(l * a, b) for a, b in c_])))
    cortes = unary_union([c.buffer(fenda / 2, cap_style=2) for c in cost] + [faixa.buffer(fenda)] +
                         [m.buffer(fenda) for m in mods])
    furos = []
    for c_ in M.get("respiros", []):
        for l in (1, -1):
            furos.append(LineString(curva([(l * a, b) for a, b in c_])).buffer(M.get("respiro_w", 0.36) / 2, 12))
    sensor = M.get("sensor")
    if sensor:
        (st, sp_), sl, sw = sensor
        furos.append(LineString([uvg(st - sl, sp_), uvg(st + sl, sp_)]).buffer(sw / 2, 12))
    gc, gw, gh = M["grade_c"], M["grade_w"], M["grade_h"]
    g0 = uvg(-gw, gc[1] + gh)
    g1 = uvg(gw, gc[1] - gh)
    rg = M.get("grade_canto", 0.45)
    grade = box(min(g0[0], g1[0]) + rg, min(g0[1], g1[1]) + rg, max(g0[0], g1[0]) - rg, max(g0[1], g1[1]) - rg).buffer(rg, 16)
    furos.append(grade)
    pl = Rin.difference(cortes).difference(unary_union(furos))
    rc = M.get("canto", 0.35)
    pl = pl.buffer(-rc, join_style=1).buffer(rc, join_style=1)
    geoms = sorted([g for g in getattr(pl, "geoms", [pl]) if g.area > 1.0], key=lambda g: -g.centroid.y)
    H, bb = M.get("placa_h", 0.35), M.get("placa_bisel", 0.3)
    alturas = M.get("alturas", {})
    for g in geoms:
        q_ = g.representative_point()
        thc, phc = np.degrees(thph_de(np.array([[q_.x, q_.y]])))[:, 0]
        tipo = "testa" if phc > 20 else ("nariz" if abs(thc) < 10 else ("queixo" if phc < -38 else "bochecha"))
        poe(sup, "casco", "placa", *placa_malha(campo, g, alturas.get(tipo, H), bb, M.get("passo_placa", 1.2),
                                                nome="placa " + tipo, passo_beira=M.get("passo_beira", 0.42)))
    # visor: faixa preta lisa (vai até debaixo dos módulos)
    fv = faixa.intersection(R0.buffer(-M.get("margem_visor", 0.6)))
    fv = fv.buffer(-0.2, join_style=1).buffer(0.2, join_style=1)
    Hv = M.get("visor_h", 0.16)
    for g in getattr(fv, "geoms", [fv]):
        poe(sup, "visor", "visor", *placa_malha(campo, g, Hv, 0.22, 1.25, dip=0.05, aneis=(0.0, 0.14), nome="visor"))
    # frisos de metal nas beiras de cima e de baixo do visor (no meio da fenda)
    lim = R0.buffer(-M.get("margem_friso", 0.9))
    for cv, sg in ((vc, 1.0), (vb, -1.0)):
        cv2 = cv - normal_esq(cv, fechado=False) * (fenda * 0.5) * sg * np.sign(cv[-1, 0] - cv[0, 0])
        lin_ = LineString(cv2).intersection(lim)
        for gl in getattr(lin_, "geoms", [lin_]):
            if gl.length < 2.0:
                continue
            Lc = reamostra_aberto(np.array(gl.coords), passo=1.2)
            pc_, nc_ = campo.ponto(*thph_de(Lc))
            poe(sup, "detalhe", "friso", *varre(pc_, nc_, [(0.1, -0.06), (0.08, 0.25), (-0.08, 0.25), (-0.1, -0.06)], False))
    # faixa de luz no meio do visor: UV.x de 0 a 1 de um lado ao outro
    tl = M["led_th"]
    n_l = M.get("led_n", 41)
    thl = np.linspace(-tl, tl, n_l)
    mid = 0.5 * (curva(espelha(M["visor_cima"])) + curva(espelha(M["visor_baixo"])))
    # a linha do meio no plano, por U
    ordem = np.argsort(mid[:, 0])
    Ul = uvg(thl, np.zeros_like(thl))[:, 0] * 0  # só para o tamanho
    Vm = np.interp(np.radians(thl) * RREF, mid[ordem, 0] / np.cos(mid[ordem, 1] / RREF), mid[ordem, 1])
    phl = np.degrees(Vm / RREF) + M.get("led_sobe", 0.0)
    hl = M.get("led_alt", 0.42)
    lin = []
    for k_, dv in enumerate((-0.5, 0.0, 0.5)):
        ph_k = phl + np.degrees(dv * hl / RREF) * (1 - 0.55 * ss(0.8, 1.0, np.abs(thl) / tl))
        lin.append(campo.ponto(np.radians(thl), np.radians(ph_k), Hv + 0.025 + (0.025 if dv == 0 else 0.0)))
    Vl = np.vstack([l_[0] for l_ in lin])
    Nl = np.vstack([l_[1] for l_ in lin])
    UVl = np.vstack([np.column_stack([(thl + tl) / (2 * tl), np.full(n_l, w_)]) for w_ in (0.0, 0.5, 1.0)])
    Il = []
    for r_ in range(2):
        a_ = r_ * n_l + np.arange(n_l - 1)
        b_ = a_ + n_l
        Il += [np.stack([a_, a_ + 1, b_ + 1], 1), np.stack([a_, b_ + 1, b_], 1)]
    poe(sup, "led", "luz", Vl, Nl, UVl, orienta(Vl, Nl, np.vstack(Il)))
    # luz pequena no furo da testa: acende quando o ponto do visor passa pelo meio (UV.x perto de 0,5)
    if sensor:
        ths = np.linspace(st - sl * 0.8, st + sl * 0.8, 6)
        rows = []
        for dv in (-0.5, 0.5):
            phs = sp_ + np.degrees(dv * sw * 0.55 / RREF)
            rows.append(campo.ponto(np.radians(ths), np.radians(np.full_like(ths, phs)), 0.06))
        Vs = np.vstack([r_[0] for r_ in rows])
        Ns = np.vstack([r_[1] for r_ in rows])
        UVs = np.vstack([np.column_stack([0.45 + 0.1 * (ths - ths[0]) / (ths[-1] - ths[0]), np.full(6, w_)])
                         for w_ in (0.0, 1.0)])
        a_ = np.arange(5)
        Is = np.vstack([np.stack([a_, a_ + 1, a_ + 7], 1), np.stack([a_, a_ + 7, a_ + 6], 1)])
        poe(sup, "led", "sensor", Vs, Ns, UVs, orienta(Vs, Ns, Is))
    # ---- dobradiças da mandíbula (botões redondos de metal na ponta da fenda do queixo)
    for (tj, pj, rj) in M.get("dobradicas", []):
        for l in (1, -1):
            p0, n0 = campo.ponto(l * tj * D2R, pj * D2R)
            e1, e2 = quadro(n0)
            poe(sup, "detalhe", "dobradiça", *torno(p0, n0, [(rj, -0.1), (rj, 0.36), (rj * 0.84, 0.5), (rj * 0.55, 0.52)], 14, e2))
            poe(sup, "placa", "dobradiça", *torno(p0, n0, [(rj * 0.56, 0.5), (rj * 0.5, 0.44), (0.0, 0.43)], 14, e2))
            poe(sup, "detalhe", "dobradiça", *torno(p0, n0, [(rj * 0.22, 0.42), (rj * 0.2, 0.56), (0.0, 0.6)], 8, e2))
    # ---- módulos redondos dos lados (por cima das têmporas, na frente das orelhas)
    nseg = M.get("modulo_seg", 18)
    for l in (1, -1):
        p0, n0 = campo.ponto(l * thm * D2R, phm * D2R)
        e1, e2 = quadro(n0)
        s_ = rm / 2.0
        perf_c = [(2.0 * s_, -0.15), (2.08 * s_, 0.22), (2.0 * s_, 0.5), (1.82 * s_, 0.64), (1.6 * s_, 0.68)]
        poe(sup, "casco", "módulo", *torno(p0, n0, perf_c, nseg, e2))
        poe(sup, "detalhe", "módulo", *torno(p0, n0, [(1.62 * s_, 0.62), (1.6 * s_, 0.76), (1.48 * s_, 0.8),
                                                    (1.36 * s_, 0.77)], nseg, e2))
        poe(sup, "led", "anel", *torno(p0, n0, [(1.37 * s_, 0.74), (1.2 * s_, 0.74)], nseg, e2))
        poe(sup, "placa", "módulo", *torno(p0, n0, [(1.22 * s_, 0.72), (1.12 * s_, 0.6), (0.5 * s_, 0.55)], nseg, e2))
        poe(sup, "detalhe", "módulo", *torno(p0, n0, [(0.5 * s_, 0.5), (0.47 * s_, 0.66), (0.28 * s_, 0.75), (0.0, 0.77)],
                                            12, e2))
        nf = M.get("modulo_aletas", 6)
        for k in range(nf):
            a_ = 2 * math.pi * (k + 0.5) / nf
            d_ = math.cos(a_) * e1 + math.sin(a_) * e2
            t_ = np.cross(n0, d_)
            cc_ = p0 + d_ * (0.82 * s_) + n0 * 0.6
            poe(sup, "detalhe", "aleta", *caixa(cc_, d_ * (0.3 * s_), t_ * 0.05, n0 * 0.07))
    # ---- grade da boca: barras de metal atravessando a abertura
    for k in range(M.get("grade_barras", 3)):
        phk = gc[1] + gh * (1 - 2 * (k + 1) / (M.get("grade_barras", 3) + 1))
        thk = np.linspace(-gw - 1.5, gw + 1.5, 9)
        pk, nk = campo.ponto(np.radians(thk), np.radians(np.full_like(thk, phk)), 0.17)
        poe(sup, "detalhe", "grade", *varre(pk, nk, [(0.11, 0.0), (0.0, 0.09), (-0.11, 0.0), (0.0, -0.09)], False))
    # ---- parafusos
    for (tb, pb_) in M.get("parafusos", []):
        for l in (1, -1):
            p_, n_ = campo.ponto(l * tb * D2R, pb_ * D2R, H - 0.04)
            poe(sup, "detalhe", "parafuso", *torno(p_, n_, [(0.21, -0.05), (0.21, 0.05), (0.14, 0.11), (0.0, 0.12)], 7))
    # ---- tiras: de baixo do módulo e do canto da mandíbula até a almofada atrás da cabeça
    arnes(sup, cab, pol, campo, UVp, M, [
        ("cima", M.get("cima_ph", phm), (1.0, 0.1), M["tira_cima"], "cima", {"th": thm + 2.0, "ressalto": False,
                                                                            "fivela": False}),
        ("baixo", M.get("baixo_ph", -46.0), (1.0, M.get("baixo_sobe", 0.45)), M["tira_baixo"], "baixo",
         {"ressalto": True})], topo=False, base="placa")
    return sup, dict(pol=pol, campo=campo, reg=reg)



MODELOS = {
    "mascara_gas": dict(
        visor_w=6.3, visor_top=3.15, visor_bot=-2.55, visor_cai=0.6, visor_sobe=1.1, visor_nariz=1.15,
        folga=0.66, folga_boca=0.98, selo=0.55,
        costura=[(31.2, -4.4), (37, -20), (36.5, -36), (30, -52), (20, -64), (10, -72.5)], degrau=0.3, degrau_w=0.35,
        aro_n=56, parafusos=8, frisos_filtro=12,
        proa=2.3, proa_c=-37.0, proa_th=27.0, proa_ini=-8.0, proa_queixo=0.6,
        # contorno de fora (lado esquerdo do personagem, graus: lado, cima), do meio de cima até o meio de baixo
        contorno=[(0, 41.2), (20, 40.9), (40, 39.6), (60, 36.6), (76, 31.5), (90, 26.8), (99, 21.0), (102.5, 11.0),
                  (103.0, -5.0), (103.5, -25.0), (105, -45.0), (102, -58.0), (92, -68.0), (70, -74.0), (40, -77.0),
                  (0, -78.0)],
        tempora_ph=21.0, baixo_ph=-47.0,
        tira_tempora=[(118, 3.5), (140, 3.8)], tira_baixo=[(117, -6.6), (133, -4.6), (151, -1.6)],
        almofada_y=2.2, almofada_w=5.4, almofada_h=3.8,
        bocal_ph=-39.0, bocal_desce=0.42, filtro_r=2.35, filtro_l=2.9),
    "mascara_robo": dict(
        folga=0.75, folga_boca=1.12, selo=0.55,
        contorno=[(0, 41.2), (20, 40.9), (40, 39.6), (60, 36.6), (76, 31.5), (90, 26.8), (99, 21.0), (102.5, 11.0),
                  (103.0, -5.0), (103.5, -25.0), (105, -45.0), (102, -58.0), (92, -68.0), (70, -74.0), (40, -77.0),
                  (0, -78.0)],
        volumes=[],
        margem=0.75, fenda=0.3, canto=0.35, placa_h=0.35, placa_bisel=0.3,
        visor_cima=[(0, 23.0), (35, 22.5), (65, 20.0), (95, 16.5), (125, 14.5)],
        visor_baixo=[(0, 8.0), (35, 7.5), (65, 8.0), (95, 8.5), (125, 8.5)],
        modulo_th=88.0, modulo_ph=10.0, modulo_r=1.9,
        costura_queixo=[(0, -27.5), (20, -29.0), (45, -36.0), (75, -47.0), (100, -55.0), (125, -58.0)],
        costura_nariz=[(5.5, 8), (6.5, -6), (13, -19), (17, -29)],
        respiros=[[(48, -8), (64, -16)], [(52, -18), (68, -26)], [(56, -28), (72, -36)]], respiro_w=0.42,
        # relevos depois da membrana: (curva em graus, altura, largura cm, espelhada)
        relevos=[([(0, 25.5), (30, 25.0), (55, 23.0), (72, 21.0)], 0.26, 1.1, True),
                 ([(24, 3.5), (50, 3.0), (75, 4.0)], 0.22, 1.3, True),
                 ([(0, 6.0), (0, -8.0), (0, -20.0)], 0.3, 1.5, False),
                 ([(-16, -60.0), (0, -61.5), (16, -60.0)], 0.3, 1.6, False)],
        grade_c=(0, -39.5), grade_w=20.0, grade_h=4.6,
        led_th=62.0, led_alt=0.42,
        parafusos=[(55, 31), (28, -60)],
        dobradicas=[(85.0, -50.2, 0.62)], folga_testa=0.1,
        tira_cima=[(118, 3.8), (140, 3.9)], tira_baixo=[(117, -6.6), (133, -4.6), (151, -1.6)],
        cima_ph=19.0, baixo_ph=-47.0, almofada_y=2.2, almofada_w=5.4, almofada_h=3.8,
        alturas={"testa": 0.4, "nariz": 0.5, "bochecha": 0.32, "queixo": 0.42},
        alisa_casca=(2.6, 1.6), passo_placa=1.15, passo_beira=0.5, passo_base=1.9, aro_passo=1.9, tira_n=16,
        modulo_seg=16),
}


def confere(nome, sup, cab, pol, folga):
    """folga mínima de cada peça (vértices, meio das arestas e centro dos triângulos) até a pele; na boca, mandíbula e
    queixo (abaixo do nariz) o mínimo é 0,6 cm, no resto 0,35 cm"""
    print("  conferência %s:" % nome)
    pior = {}
    for s, parte, V, I in PARTES:
        if s in ("tira", "orelha"):
            continue
        Q = np.vstack([V, (V[I[:, 0]] + V[I[:, 1]]) / 2, (V[I[:, 1]] + V[I[:, 2]]) / 2, (V[I[:, 2]] + V[I[:, 0]]) / 2,
                       V[I].mean(1)])
        d = folga.dist(Q)
        baixo = Q[:, 1] < -4.6
        k = (s, parte)
        a, b = pior.get(k, (9.0, 9.0))
        pior[k] = (min(a, float(d[baixo].min()) if baixo.any() else 9.0), min(b, float(d[~baixo].min()) if (~baixo).any() else 9.0))
    for (s, parte), (a, b) in pior.items():
        print("    %-9s %-10s boca/queixo %5.2f %s   resto %5.2f %s" % (s, parte, a, "FALTA" if a < 0.6 else "ok   ",
                                                                         b, "FALTA" if b < 0.35 else "ok"))


def main():
    pos = [a for a in sys.argv[1:] if not a.startswith("ch=")]
    kinds = ["m"]
    for a in sys.argv[1:]:
        if a.startswith("ch="):
            kinds = a[3:].split(",")
    D = json.load(open(pos[0]))
    so = pos[2].split(",") if len(pos) > 2 and pos[2] not in ("", "-") else None
    out = {}
    for kind in kinds:
        cab = A.Cabeca(D[kind], kind)
        K = {"e0": cab.E0.tolist(), "rx": cab.R[0].tolist(), "ry": cab.R[1].tolist(), "rz": cab.R[2].tolist(), "modelos": {}}
        folga = Folga(cab)
        for nome, M in MODELOS.items():
            if so and nome not in so:
                continue
            PARTES.clear()
            sup, info = {"mascara_gas": mascara_gas, "mascara_robo": mascara_robo}[nome](cab, M)
            tot = sum(len(m.arrays()[3]) for m in sup.values() if m.n)
            print("  %s %s: %d triângulos (%s)" % (kind, nome, tot, ", ".join("%s %d" % (k, len(m.arrays()[3])) for k, m in sup.items() if m.n)))
            pp = {}
            for s, parte, V, I in PARTES:
                pp[parte] = pp.get(parte, 0) + len(I)
            print("     por peça: " + ", ".join("%s %d" % kv for kv in pp.items()))
            confere(nome, sup, cab, info["pol"], folga)
            K["modelos"][nome] = {"surfaces": [A.superficie(cab, k, m) for k, m in sup.items() if m.n]}
        out[kind] = K
    json.dump(out, open(pos[1], "w"))


if __name__ == "__main__":
    main()
