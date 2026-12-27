#!/usr/bin/env python3
"""Máscaras de rosto inteiro de casco esculpido (desenhos próprios), feitas em código sobre a cabeça de cada personagem
(masculino "m", feminina "f"). Mesmo formato de tools/make_acessorios.py (usa as ferramentas dele) e tools/build_acessorios.gd:

  mascara_porcelana: rosto sereno de porcelana branca brilhante, rachado e consertado com ouro (veios dourados em
                     relevo que seguem as rachaduras, com galhos, e uma lasca que faltava preenchida de ouro), fitas
                     escuras atrás da cabeça;
  mascara_grafite:   o mesmo casco em preto brilhante pichado de tinta neon (textura acess/grafite_neon.png: jatos de
                     spray grossos, respingos e escorridos que descem; sem letras nem símbolos).

Casco: superfície que acompanha o rosto de verdade a uma distância fixa (o nível da distância até a pele, medido em
raios que saem de um ponto dentro da cabeça), alisada para ler como um rosto esculpido (testa, sobrancelha, nariz,
lábios fechados, maçãs, queixo), da testa (abaixo do cabelo) até embaixo do queixo e dos lados até a frente das
orelhas. Furos de amêndoa nos olhos (o olho e as pálpebras aparecem), borda enrolada para dentro em toda a volta (a
espessura aparece na beira) e folga da pele em todo lugar (mais na boca, no queixo e na mandíbula, que mexem).
A forma larga vem de uma spline lisa por cima do limite da folga; nariz e volta dos olhos seguem o rosto de perto; os
lábios, o arco do cupido, as sobrancelhas, o queixo e as maçãs são um relevo esculpido por cima (só para fora).
A malha é triangulada num mapa plano do casco (comprimento de arco em cm), com os furos e a borda exatos.
UV2 = esse mapa em cm/10 (u = arco a partir do meio do rosto + U0, v = V0 - altura): a pintura do grafite não estica;
no catálogo tex_cm = TEX_CM (29).

    python3 tools/make_mascara_porcelana.py <cabeca.json> <saida.json> [--ch=m,f] [--tex] [--previa=pasta] [--cache=campo.npz]
      --ch: os personagens (padrão "m"); na feminina o casco passa por cima do cabelo preso (as mechas soltas e o rabo
            de cavalo, que mexem com a física, não contam)
      --tex: grava também assets/outfit/acess/grafite_neon.png (a textura do grafite; a mesma para os dois, não depende
             da cabeça: só com o masculino na lista, a prévia usa o contorno dele)
      --previa: pasta para as prévias (mapa da malha, textura com o contorno do casco)
      --cache: guarda/lê o campo de distância até a pele (a parte demorada); com mais de um personagem, um arquivo por
               personagem (o nome ganha _m / _f antes da extensão)
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.interpolate import LinearNDInterpolator, RegularGridInterpolator
from scipy.spatial import Delaunay, cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_acessorios as A          # noqa: E402
from make_acessorios import nz, ss   # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PREVIA = None                        # pasta das imagens de conferência (--previa=)

# centro dos raios (quadro do rosto, cm): no meio da cabeça, na altura do nariz; daqui o queixo é visto por baixo
C0 = np.array([0.0, -3.5, -4.0])
PASSO = 0.75                         # grade dos raios (graus)
PHI = (-114.0, 114.0)
TETA = (-80.0, 62.0)

# folgas (cm): da pele até qualquer parte da máscara; embaixo (boca, queixo, mandíbula) mais
FOLGA = 0.37
FOLGA_BAIXO = 0.63
ENROLA = 0.125                       # raio da borda enrolada (a beira desce 2x isso para dentro)
CASCO = 0.60                         # distância da frente do casco até a pele no meio do rosto
CASCO_BAIXO = 0.67                   # na boca e no queixo (longe da beira)


def direcao(phi, teta):
    phi = np.asarray(phi, float)
    teta = np.asarray(teta, float)
    return np.stack([np.sin(phi) * np.cos(teta), np.sin(teta), np.cos(phi) * np.cos(teta)], -1)


def angulos(P):
    """(phi, teta) em radianos da direção de C0 até P"""
    Q = np.asarray(P, float) - C0
    return np.arctan2(Q[..., 0], Q[..., 2]), np.arctan2(Q[..., 1], np.hypot(Q[..., 0], Q[..., 2]))


# ---------------------------------------------------------------- distância até a pele
class Pele:
    """distância exata de pontos até a pele (triângulos da cabeça no quadro do rosto, com o cabelo e as orelhas)"""

    def __init__(self, T):
        self.T = T
        pts, idx = [], []
        for k in range(len(T)):
            a, b, c = T[k]
            L = max(np.linalg.norm(b - a), np.linalg.norm(c - b), np.linalg.norm(a - c))
            n = max(1, int(math.ceil(L / 0.08)))
            i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1), indexing="ij")
            m = i + j <= n
            u, v = i[m] / n, j[m] / n
            pts.append(a + np.outer(u, b - a) + np.outer(v, c - a))
            idx.append(np.full(m.sum(), k))
        self.S = np.concatenate(pts)
        self.Sk = np.concatenate(idx)
        self.kd = cKDTree(self.S)

    def aprox(self, P):
        """distância até a amostra mais perto (no máximo uns 0.05 cm a mais que a de verdade)"""
        d, _ = self.kd.query(np.asarray(P).reshape(-1, 3), workers=-1)
        return d.reshape(np.shape(P)[:-1])

    def exata(self, P, k=12):
        P = np.asarray(P, float).reshape(-1, 3)
        _, ii = self.kd.query(P, k=k, workers=-1)
        tri = self.Sk[ii]                          # (n, k) triângulos candidatos
        best = np.full(len(P), np.inf)
        for c in range(k):
            T = self.T[tri[:, c]]
            best = np.minimum(best, dist_tri(P, T[:, 0], T[:, 1], T[:, 2]))
        return best


def dist_tri(P, A_, B, C):
    """distância de cada ponto P[i] ao triângulo (A_[i], B[i], C[i]) (Ericson, vetorizado)"""
    ab, ac, ap = B - A_, C - A_, P - A_
    d1 = np.einsum("ij,ij->i", ab, ap)
    d2 = np.einsum("ij,ij->i", ac, ap)
    bp = P - B
    d3 = np.einsum("ij,ij->i", ab, bp)
    d4 = np.einsum("ij,ij->i", ac, bp)
    cp = P - C
    d5 = np.einsum("ij,ij->i", ab, cp)
    d6 = np.einsum("ij,ij->i", ac, cp)
    va = d3 * d6 - d5 * d4
    vb = d5 * d2 - d1 * d6
    vc = d1 * d4 - d3 * d2
    with np.errstate(all="ignore"):
        den = 1.0 / (va + vb + vc)
        v = vb * den
        w = vc * den
        Q = A_ + ab * v[:, None] + ac * w[:, None]                          # dentro
        t_ab = d1 / (d1 - d3)
        t_ac = d2 / (d2 - d6)
        t_bc = (d4 - d3) / ((d4 - d3) + (d5 - d6))
    cases = [
        ((d1 <= 0) & (d2 <= 0), A_),
        ((d3 >= 0) & (d4 <= d3), B),
        ((d6 >= 0) & (d5 <= d6), C),
        ((vc <= 0) & (d1 >= 0) & (d3 <= 0), A_ + ab * np.nan_to_num(t_ab)[:, None]),
        ((vb <= 0) & (d2 >= 0) & (d6 <= 0), A_ + ac * np.nan_to_num(t_ac)[:, None]),
        ((va <= 0) & ((d4 - d3) >= 0) & ((d5 - d6) >= 0), B + (C - B) * np.nan_to_num(t_bc)[:, None]),
    ]
    out = Q.copy()
    feito = np.zeros(len(P), bool)
    for m, R in cases:
        mm = m & ~feito
        out[mm] = R[mm]
        feito |= mm
    return np.linalg.norm(P - out, axis=1)


# ---------------------------------------------------------------- campo do casco (raio em cada direção)
class Campo:
    """grade de raios (phi, teta) saindo de C0: onde cada raio sai da pele, a distância até a pele ao longo dele e o
    raio do casco (interpolação bilinear)"""

    def __init__(self, cab, pele, cache=None):
        self.cab, self.pele = cab, pele
        self.ph = np.radians(np.arange(PHI[0], PHI[1] + 1e-6, PASSO))
        self.te = np.radians(np.arange(TETA[0], TETA[1] + 1e-6, PASSO))
        PH, TE = np.meshgrid(self.ph, self.te, indexing="ij")
        self.PH, self.TE = PH, TE
        D = direcao(PH, TE)
        self.D = D
        RK = 7.0
        # passos ao longo do raio (cm para fora da pele): finos perto, mais largos longe (raio que passa raspando embaixo
        # da sobrancelha só chega na distância bem longe)
        self.passos = np.concatenate([np.arange(0.0, 1.2, 0.02), np.arange(1.2, 3.6001, 0.05)])
        if cache and os.path.exists(cache):
            z = np.load(cache)
            if z["rho"].shape == PH.shape and z["dist"].shape[2] == len(self.passos):
                self.rho, self.buraco, self.dist = z["rho"], z["buraco"], z["dist"]
                self.H = C0 + D * self.rho[..., None]
                print("   campo: %d x %d raios (do cache)" % PH.shape)
                return

        def chave(Q):
            f, t = angulos(Q)
            return np.stack([f * RK, t * RK], 1)
        r = A.Raios(cab.TL, chave, 1.0)
        O = np.tile(C0, (PH.size, 1))
        rho = r.cast(O, D.reshape(-1, 3), np.stack([PH.ravel() * RK, TE.ravel() * RK], 1), mais_longe=True)
        rho = rho.reshape(PH.shape)
        self.buraco = ~np.isfinite(rho)
        self.rho = A.preenche(rho)
        self.H = C0 + D * self.rho[..., None]                  # onde o raio sai da pele
        # distância até a pele ao longo de cada raio
        dist = np.zeros(PH.shape + (len(self.passos),))
        for i in range(PH.shape[0]):
            Q = self.H[i][:, None, :] + D[i][:, None, :] * self.passos[None, :, None]
            dist[i] = pele.aprox(Q)
        # a amostra fica no máximo uns 0.05 cm longe demais: desconta (lado seguro). Vale a menor distância daqui para
        # fora (o casco nesse raio fica com folga dali em diante, mesmo passando perto de outra coisa)
        self.dist = np.flip(np.minimum.accumulate(np.flip(dist - 0.04, 2), axis=2), 2)
        print("   campo: %d x %d raios, %d sem pele" % (PH.shape[0], PH.shape[1], self.buraco.sum()))
        if cache:
            np.savez(cache, rho=self.rho, buraco=self.buraco, dist=self.dist)

    def nivel(self, d):
        """raio onde a distância até a pele chega a d (grade do tamanho de phi x teta, ou número)"""
        d = np.broadcast_to(np.asarray(d, float), self.PH.shape)
        k = (self.dist < d[..., None]).sum(2)
        k = np.clip(k, 1, len(self.passos) - 1)
        i0 = k - 1
        g0 = np.take_along_axis(self.dist, i0[..., None], 2)[..., 0]
        g1 = np.take_along_axis(self.dist, k[..., None], 2)[..., 0]
        t = np.clip((d - g0) / np.maximum(g1 - g0, 1e-6), 0, 1)
        return self.rho + self.passos[i0] + t * (self.passos[k] - self.passos[i0])

    def interp(self, M):
        return RegularGridInterpolator((self.ph, self.te), M, bounds_error=False, fill_value=None)


def borrao(M, W, sig):
    """média com peso (só o que vale, W) e núcleo gaussiano de sig células"""
    a = ndimage.gaussian_filter(M * W, sig, mode="nearest")
    b = ndimage.gaussian_filter(W, sig, mode="nearest")
    return np.where(b > 1e-6, a / np.maximum(b, 1e-6), M)


# ---------------------------------------------------------------- contornos (em phi, teta)
def amendoa(lado, cx=3.05, cy=0.07, w=3.5, h_up=0.8, h_dn=0.72, inclina=0.12, q=0.9, n=200):
    """furo do olho (lado 1 = esquerdo do personagem) visto de frente (x, y em cm), anti-horário visto de frente"""
    u = np.linspace(-1, 1, n)
    base = np.clip(1 - u * u, 0, 1) ** q
    cima = cy + h_up * base * (1 - 0.14 * u) + u * inclina
    baixo = cy - h_dn * base * (1 + 0.12 * u) + u * inclina
    x = cx + u * w / 2
    P = np.vstack([np.stack([x, baixo], 1), np.stack([x[::-1], cima[::-1]], 1)[1:-1]])
    P[:, 0] *= lado
    if lado < 0:
        P = P[::-1]
    return P


def fecha_suave(P, n, met):
    """curva fechada lisa (Catmull-Rom) pelos pontos P (k, 2), reamostrada em n pontos à mesma distância na métrica
    met(P) -> pontos escalados"""
    P = np.asarray(P, float)
    k = len(P)
    Q = []
    for i in range(k):
        p0, p1, p2, p3 = P[i - 1], P[i], P[(i + 1) % k], P[(i + 2) % k]
        for t in np.linspace(0, 1, 16, endpoint=False):
            Q.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                            + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    Q = np.array(Q)
    M = met(Q)
    M2 = np.vstack([M, M[:1]])
    Q2 = np.vstack([Q, Q[:1]])
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(M2, axis=0), axis=1))])
    t = np.linspace(0, d[-1], n, endpoint=False)
    return np.stack([np.interp(t, d, Q2[:, 0]), np.interp(t, d, Q2[:, 1])], 1)


def reamostra_aberta(P, passo):
    P = np.asarray(P, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    n = max(2, int(round(d[-1] / passo)) + 1)
    t = np.linspace(0, d[-1], n)
    return np.stack([np.interp(t, d, P[:, k]) for k in range(P.shape[1])], 1)


def dentro(P, poly):
    """ponto dentro do polígono (cruzamentos)"""
    x, y = P[:, 0], P[:, 1]
    xi, yi = poly[:, 0], poly[:, 1]
    xj, yj = np.roll(xi, 1), np.roll(yi, 1)
    c = np.zeros(len(P), bool)
    for a, b, c_, d in zip(xi, yi, xj, yj):
        cond = ((b > y) != (d > y)) & (x < (c_ - a) * (y - b) / np.where(d - b == 0, 1e-12, d - b) + a)
        c ^= cond
    return c


def dist_poli(P, poly, fechado=True):
    """distância de pontos 2D até a poligonal"""
    a = poly
    b = np.roll(poly, -1, 0) if fechado else poly[1:]
    if not fechado:
        a = poly[:-1]
    out = np.full(len(P), np.inf)
    for s in range(0, len(a), 64):
        A_, B_ = a[s:s + 64], b[s:s + 64]
        ab = B_ - A_
        ap = P[:, None, :] - A_[None]
        t = np.clip(np.einsum("nmk,mk->nm", ap, ab) / np.maximum((ab * ab).sum(1), 1e-12), 0, 1)
        q = A_[None] + t[..., None] * ab[None]
        out = np.minimum(out, np.linalg.norm(P[:, None, :] - q, axis=2).min(1))
    return out


def labios(x):
    """desenho dos lábios fechados visto de frente (cm): linha da boca ym, borda do lábio de cima yv (arco do cupido),
    borda do lábio de baixo yl e o quanto cada x está dentro da boca (au, 0 nos cantos)"""
    x = np.asarray(x, float)
    xm = 2.35
    u = x / xm
    au = np.clip(1 - u * u, 0, 1)
    ym = -6.33 - 0.08 * u * u
    yv = ym + 0.55 * au ** 0.5 + 0.08 * np.exp(-((np.abs(x) - 0.45) / 0.25) ** 2) - 0.07 * np.exp(-(x / 0.18) ** 2)
    yl = ym - 0.78 * au ** 0.6
    return dict(ym=ym, yv=yv, yl=yl, au=au, xm=xm)


def base_spline(n, h):
    """base de B-spline cúbica uniforme (n amostras, nós a cada h amostras) -> matriz esparsa (n, m)"""
    from scipy import sparse
    m = int(math.ceil((n - 1) / h)) + 3
    t = np.arange(n) / h + 1.0          # posição na grade dos nós (o primeiro nó útil é o 1)
    i0 = np.floor(t).astype(int)
    u = t - i0
    w = [(1 - u) ** 3 / 6, (3 * u ** 3 - 6 * u ** 2 + 4) / 6, (-3 * u ** 3 + 3 * u ** 2 + 3 * u + 1) / 6, u ** 3 / 6]
    rows, cols, vals = [], [], []
    for k in range(4):
        c = np.clip(i0 - 1 + k, 0, m - 1)
        rows.append(np.arange(n)); cols.append(c); vals.append(w[k])
    return sparse.csr_matrix((np.concatenate(vals), (np.concatenate(rows), np.concatenate(cols))), shape=(n, m))


def spline_por_cima(T, Rmin, W, h=8, rigidez=2.0, voltas=25):
    """superfície lisa (spline cúbica em phi x teta, nós a cada h raios) que segue T e nunca fica abaixo de Rmin dentro
    do domínio W: mínimos quadrados com rigidez (segunda diferença dos coeficientes) e, a cada volta, peso forte puxando
    para Rmin + 0.02 onde a superfície fura o limite"""
    from scipy import sparse
    from scipy.sparse.linalg import spsolve
    nf, nt = T.shape
    Bf, Bt = base_spline(nf, h), base_spline(nt, h)
    mf, mt = Bf.shape[1], Bt.shape[1]
    B = sparse.kron(Bf, Bt).tocsr()        # (nf*nt, mf*mt), índice da amostra i*nt + j
    def d2(m):
        return sparse.diags([np.ones(m - 2), -2 * np.ones(m - 2), np.ones(m - 2)], [0, 1, 2], shape=(m - 2, m))
    Df = sparse.kron(d2(mf), sparse.eye(mt))
    Dt = sparse.kron(sparse.eye(mf), d2(mt))
    Dx = sparse.kron(sparse.diags([np.ones(mf - 1), -np.ones(mf - 1)], [0, 1], shape=(mf - 1, mf)),
                     sparse.diags([np.ones(mt - 1), -np.ones(mt - 1)], [0, 1], shape=(mt - 1, mt)))
    Reg = (Df.T @ Df + Dt.T @ Dt + 2 * Dx.T @ Dx) * rigidez
    dentro = (W > 0.5).ravel()
    w = np.where(dentro, 1.0, 0.02)
    alvo = T.ravel().copy()
    lim = Rmin.ravel()
    extra = np.zeros_like(w)
    for volta in range(voltas):
        ww = w + extra
        A = (B.T @ sparse.diags(ww) @ B + Reg).tocsc()
        c = spsolve(A, B.T @ (ww * np.where(extra > 0, lim + 0.02, alvo)))
        S = B @ c
        fura = dentro & (S < lim + 0.005)
        if not fura.any():
            break
        extra[fura] += 20.0
    return np.maximum(S.reshape(nf, nt), np.where(W > 0.5, Rmin, -1e9))


# ---------------------------------------------------------------- o casco
class Casco:
    """casco esculpido: campo do raio, contornos, mapa plano (U, V em cm), malha com furos e borda enrolada"""

    def __init__(self, cab, pele, campo, M):
        self.cab, self.pele, self.cp, self.M = cab, pele, campo, M
        cp = campo
        Hy = cp.H[..., 1]
        # parte de baixo do rosto (boca, queixo, mandíbula): mais folga
        self.w_baixo = ss(-4.4, -5.8, Hy)
        # 1) casco provisório a CASCO da pele, para desenhar os contornos
        R0 = cp.nivel(CASCO)
        W = np.ones_like(R0)
        R0 = borrao(R0, W, 2.0)
        self.R = R0
        self._prepara()
        self.contornos()
        # 2) folga mínima e distância do casco (a beira enrolada desce 2*ENROLA para dentro: perto da beira o casco
        #    fica a folga + 2*ENROLA da pele)
        wb = self.perto_da_beira()
        folga = FOLGA + (FOLGA_BAIXO - FOLGA) * self.w_baixo
        precisa = folga + 2 * ENROLA * wb + 0.01
        alvo = np.maximum(CASCO + (CASCO_BAIXO - CASCO) * self.w_baixo, precisa + 0.01)
        R_min = cp.nivel(precisa)
        R_alvo = cp.nivel(alvo)
        # 3) alisa (rosto esculpido): média gaussiana só dentro do casco (mais uma margem), sem chegar mais perto da pele
        #    do que precisa
        Wd = self.mascara_dominio(margem=1.2)
        wf = self.detalhe()
        # superfície lisa por cima do limite: spline cúbica com nós a cada ~1 cm (só formas largas), ajustada ao nível
        # alvo e empurrada para fora onde chegaria mais perto da pele do que precisa
        S = spline_por_cima(R_alvo, R_min, Wd, M.get("nos", 6), M.get("rigidez", 300.0))
        # perto do nariz e em volta dos furos dos olhos o casco segue o rosto de perto (alisado leve)
        # limite alisado para o detalhe: perto dos furos o limite (folga + a borda enrolada) já fica colado no nível
        # alvo e traria as ondulações da pele; um envelope local (máximo em volta e média) tira o ruído
        R_ms = np.maximum(borrao(ndimage.grey_dilation(R_min, size=(5, 5)), Wd, 1.5), R_min)
        Rd = np.maximum(R_alvo, R_ms)
        kd = 0.2 * (1 - self.w_nariz)
        for k in range(150):
            Pd = np.pad(Rd, 1, mode="edge")
            Rd = np.maximum(Rd + (0.2 if k < 30 else kd) * (Pd[:-2, 1:-1] + Pd[2:, 1:-1] + Pd[1:-1, :-2] + Pd[1:-1, 2:] - 4 * Rd), R_ms)
        R = np.maximum(wf * Rd + (1 - wf) * S, R_min)
        self.R = R
        self.R_min = R_min
        self._prepara()
        print("   casco: raio a %.2f..%.2f cm da pele (no meio %.2f)" % (
            float((R - cp.rho)[Wd > 0.5].min()), float((R - cp.rho)[Wd > 0.5].max()),
            float((R - cp.rho)[np.argmin(np.abs(cp.ph)), np.argmin(np.abs(cp.te))])))

    # ---- superfície
    def _prepara(self):
        cp = self.cp
        R = self.R
        P = C0 + cp.D * R[..., None]
        self.P = P
        dph = np.gradient(P, cp.ph, axis=0)
        dte = np.gradient(P, cp.te, axis=1)
        N = nz(np.cross(dph, dte))
        N = np.where((np.einsum("ijk,ijk->ij", N, cp.D) < 0)[..., None], -N, N)
        self.N = N
        # mapa plano: U = arco ao longo de cada linha (teta fixo) a partir de phi = 0; V = arco ao longo de cada coluna
        # (phi fixo) a partir de teta = 0
        du = np.linalg.norm(np.diff(P, axis=0), axis=-1)
        U = np.vstack([np.zeros((1, P.shape[1])), np.cumsum(du, 0)])
        i0 = int(np.argmin(np.abs(cp.ph)))
        U -= U[i0]
        dv = np.linalg.norm(np.diff(P, axis=1), axis=-1)
        V = np.hstack([np.zeros((P.shape[0], 1)), np.cumsum(dv, 1)])
        j0 = int(np.argmin(np.abs(cp.te)))
        V -= V[:, j0:j0 + 1]
        self.U, self.V = U, V
        self.iR = cp.interp(R)
        self.iU = cp.interp(U)
        self.iV = cp.interp(V)
        self.iN = [cp.interp(N[..., k]) for k in range(3)]
        self._inv = None

    def ponto(self, ft, relevo=True):
        """(phi, teta) em radianos (n, 2) -> posição e normal da frente do casco (com o relevo esculpido)"""
        ft = np.asarray(ft, float).reshape(-1, 2)
        r = self.iR(ft)
        D = direcao(ft[:, 0], ft[:, 1])
        P = C0 + D * r[:, None]
        N = nz(np.stack([f(ft) for f in self.iN], 1))
        if not relevo:
            return P, N
        h = 0.004
        x, y = P[:, 0], P[:, 1]
        E = self.esc(x, y)
        g = np.stack([(self.esc(x + h, y) - self.esc(x - h, y)) / (2 * h),
                      (self.esc(x, y + h) - self.esc(x, y - h)) / (2 * h), np.zeros_like(x)], 1)
        g = g - N * np.einsum("ij,ij->i", g, N)[:, None]
        return P + D * E[:, None], nz(N - g)

    def uv(self, ft):
        ft = np.asarray(ft, float).reshape(-1, 2)
        return np.stack([self.iU(ft), self.iV(ft)], 1)

    def ft_de_uv(self, UV):
        """mapa plano -> (phi, teta) (interpolação nos pontos da grade)"""
        if self._inv is None:
            m = (np.abs(self.cp.PH) < math.radians(112)) & (self.cp.TE > math.radians(-79))
            pts = np.stack([self.U[m], self.V[m]], 1)
            val = np.stack([self.cp.PH[m], self.cp.TE[m]], 1)
            self._inv = LinearNDInterpolator(pts, val)
        out = self._inv(np.asarray(UV, float).reshape(-1, 2))
        # refina com Newton no mapa direto
        for _ in range(2):
            e = self.uv(out) - UV
            h = 1e-4
            J = np.zeros((len(out), 2, 2))
            for k in range(2):
                d = np.zeros(2)
                d[k] = h
                J[:, :, k] = (self.uv(out + d) - self.uv(out - d)) / (2 * h)
            out = out - np.linalg.solve(J, e[..., None])[..., 0]
        return out

    def ft_de_xy(self, XY):
        """ponto do casco com esse (x, y) visto de frente -> (phi, teta)"""
        cp = self.cp
        m = (np.abs(cp.PH) < math.radians(80)) & (np.abs(cp.TE) < math.radians(55))
        it = LinearNDInterpolator(np.stack([self.P[..., 0][m], self.P[..., 1][m]], 1), np.stack([cp.PH[m], cp.TE[m]], 1))
        return it(np.asarray(XY, float))

    # ---- contornos
    def contornos(self):
        """contorno de fora (testa, lados na frente das orelhas, embaixo do queixo) e furos dos olhos, em (phi, teta)"""
        cab, cp = self.cab, self.cp
        M = self.M
        # testa: arco abaixo do cabelo, visto de frente
        xs = np.linspace(-4.8, 4.8, 13)
        yt = M.get("testa", 4.65) - M.get("testa_cai", 0.048) * xs ** 2
        topo = self.ft_de_xy(np.stack([xs, yt], 1))
        # lados: na frente da orelha (z do quadro do rosto), da têmpora à mandíbula
        lados = {}
        for lado in (1, -1):
            pts = []
            for y, z in M.get("lado", ((2.3, -4.3), (0.9, -5.1), (-1.2, -5.45), (-3.2, -5.3), (-5.1, -4.75), (-6.6, -3.85))):
                x = abs(float(cab.lado(lado, y, z)))
                f, t = angulos(np.array([lado * x, y, z]))
                pts.append((float(f), float(t)))
            lados[lado] = np.array(pts)
        # embaixo: o casco vira para baixo do queixo e da mandíbula e anda mais um tanto por baixo
        phs = np.radians(np.arange(-84.0, 84.01, 6.0))
        tb = self.linha_de_baixo(phs)
        baixo = np.stack([phs, tb], 1)
        # contorno fechado anti-horário visto de fora (de frente: x para a esquerda do personagem = direita da imagem):
        # em (phi, teta), anti-horário = testa da esquerda (phi > 0) para a direita, lado direito descendo, embaixo da
        # direita para a esquerda, lado esquerdo subindo
        e_lado = lados[1]          # de cima para baixo
        d_lado = lados[-1]
        canto_te = np.array([(e_lado[0, 0] + topo[-1, 0]) / 2 + math.radians(1.0), (e_lado[0, 1] + topo[-1, 1]) / 2 + math.radians(0.5)])
        canto_td = np.array([(d_lado[0, 0] + topo[0, 0]) / 2 - math.radians(1.0), (d_lado[0, 1] + topo[0, 1]) / 2 + math.radians(0.5)])
        # cantos de baixo (mandíbula): entre o fim do lado e o começo da linha de baixo
        canto_be = np.array([(e_lado[-1, 0] + baixo[-1, 0]) / 2 + math.radians(1.0), (e_lado[-1, 1] + baixo[-1, 1]) / 2 - math.radians(0.5)])
        canto_bd = np.array([(d_lado[-1, 0] + baixo[0, 0]) / 2 - math.radians(1.0), (d_lado[-1, 1] + baixo[0, 1]) / 2 - math.radians(0.5)])
        pts = ([canto_te] + list(topo[::-1]) + [canto_td] + list(d_lado) + [canto_bd] + list(baixo[1:-1]) + [canto_be]
               + list(e_lado[::-1]))
        pts = np.array(pts)

        def met(Q):
            return np.stack([Q[:, 0] * 8.0 * np.cos(Q[:, 1]), Q[:, 1] * 8.0], 1)
        self.fora_ft = fecha_suave(pts, 900, met)
        self.olhos_ft = []
        for lado in (1, -1):
            am = amendoa(lado, **M.get("olho", {}))
            self.olhos_ft.append(self.ft_de_xy(am))

    def linha_de_baixo(self, phs):
        """teta da beira de baixo em cada phi: onde a frente do casco vira para baixo (normal com y < -0.55) e mais um
        tanto por baixo (mais no queixo, quase nada nos lados)"""
        cp = self.cp
        out = []
        for f in phs:
            i = int(np.argmin(np.abs(cp.ph - f)))
            Ny = self.N[i, :, 1]
            P = self.P[i]
            # descendo de baixo da boca (o nariz e o lábio de baixo também têm a normal para baixo): primeira vez que a
            # normal aponta para baixo
            u = min(abs(math.degrees(f)) / 90.0, 1.0)
            y_ini = -8.4 + 1.4 * u ** 1.5
            Hy = cp.H[i, :, 1]
            j0 = int(np.where(Hy < y_ini)[0].max()) if (Hy < y_ini).any() else 0
            js = np.arange(j0, -1, -1)
            vira = js[Ny[js] < -0.55]
            jv = vira[0] if len(vira) else 0
            L = self.M.get("por_baixo", 1.15) * (1 - u ** 1.6) + 0.35 * u ** 1.6
            s = 0.0
            j = jv
            while j > 0 and s < L:
                s += float(np.linalg.norm(P[j] - P[j - 1]))
                j -= 1
            out.append(cp.te[j])
        out = np.array(out)
        for _ in range(6):
            out[1:-1] = 0.5 * out[1:-1] + 0.25 * (out[:-2] + out[2:])
        return out

    def mascara_dominio(self, margem=0.0):
        """1 dentro do casco (com margem em cm) e 0 fora, na grade dos raios"""
        cp = self.cp
        pts = np.stack([cp.PH.ravel(), cp.TE.ravel()], 1)
        dd = dentro(pts, self.fora_ft)
        for o in self.olhos_ft:
            dd &= ~dentro(pts, o)
        M = dd.reshape(cp.PH.shape).astype(float)
        if margem > 0:
            cel = math.radians(PASSO) * 8.0
            M = ndimage.binary_dilation(M > 0.5, iterations=max(1, int(round(margem / cel)))).astype(float)
        return M

    def perto_da_beira(self):
        """peso 1 perto da beira (onde a borda enrolada desce) e 0 a partir de 1.4 cm dela (em cm aproximados)"""
        cp = self.cp
        sel = (np.abs(cp.PH) < math.radians(113)) & (cp.TE > math.radians(-80))
        P = np.stack([cp.PH[sel] * 8.0 * np.cos(cp.TE[sel]), cp.TE[sel] * 8.0], 1)
        d = np.full(len(P), np.inf)
        for poly in [self.fora_ft] + self.olhos_ft:
            Q = np.stack([poly[:, 0] * 8.0 * np.cos(poly[:, 1]), poly[:, 1] * 8.0], 1)
            d = np.minimum(d, dist_poli(P, Q))
        out = np.zeros(cp.PH.shape)
        out[sel] = 1.0 - ss(0.5, 2.6, d)
        return out

    def detalhe(self):
        """peso 1 onde o casco guarda o desenho do rosto (nariz, olhos, boca, queixo) e 0 onde alisa forte (testa,
        bochechas, lados)"""
        x, y = self.cp.H[..., 0], self.cp.H[..., 1]
        # nariz: estreito na ponte (entre os olhos fica liso, sem as rugas da testa), largo nas asas
        w = 0.95 + 0.65 * ss(-1.0, -3.6, y)
        nariz = (1 - ss(w, w + 0.9, np.abs(x))) * (1 - ss(0.0, 1.0, y)) * ss(-4.6, -3.9, y)
        self.w_nariz = nariz
        # olhos: só uma faixa em volta do furo (a beira do furo fica perto da pálpebra, sem vão)
        olhos = np.zeros_like(x)
        for lado in (1, -1):
            e = np.hypot((x - lado * 3.05) / 1.85, (y - 0.05) / 0.8)
            olhos = np.maximum(olhos, 1 - ss(1.0, 1.8, e))
        return np.clip(np.maximum(nariz, olhos), 0, 1)

    def linhas_xy(self):
        """linhas onde a malha ganha pontos fixos (visto de frente, cm) e o espaçamento deles"""
        xs = np.linspace(-2.35, 2.35, 60)
        lb = labios(xs)
        xs2 = np.linspace(-1.95, 1.95, 40)
        lb2 = labios(xs2)
        xs3 = np.linspace(-2.2, 2.2, 50)
        lb3 = labios(xs3)
        return [(np.stack([xs, lb["ym"]], 1), 0.12),
                (np.stack([xs3, lb3["ym"] + 0.09], 1), 0.13),
                (np.stack([xs3, lb3["ym"] - 0.09], 1), 0.13),
                (np.stack([xs2, lb2["yv"]], 1), 0.15),
                (np.stack([xs2, lb2["yv"] + 0.13], 1), 0.17),
                (np.stack([xs2 * 0.95, labios(xs2 * 0.95)["yl"] + 0.1], 1), 0.18)]

    def esc(self, x, y):
        """relevo esculpido (cm, sempre para fora: só aumenta a folga) no ponto do casco visto de frente (x, y): lábios
        fechados com o arco do cupido e a linha da boca, sulco do lábio de cima, asas do nariz, arco da sobrancelha,
        queixo e maçãs do rosto"""
        x = np.asarray(x, float)
        y = np.asarray(y, float)
        M = self.M.get("esc", {})
        E = np.zeros_like(x)
        lb = labios(x)
        ym, yv, yl, au = lb["ym"], lb["yv"], lb["yl"], lb["au"]
        dv = y - ym
        # volume da boca (os lábios ficam num focinho arredondado, como na arcada de verdade)
        E += M.get("focinho", 0.14) * np.exp(-(x / 2.6) ** 2 - ((y + 6.4) / 1.4) ** 2)
        # lábio de cima: almofada que sobe firme da linha da boca até a borda (arco do cupido) e desce macia
        hu = np.maximum(yv - ym, 0.05)
        t = dv / hu
        E += M.get("labio_cima", 0.15) * ss(-0.05, 0.4, t) * (1 - ss(0.95, 1.55, t)) * au ** 0.8
        E += M.get("filete", 0.03) * np.exp(-((y - yv) / 0.05) ** 2) * au ** 0.8
        # lábio de baixo: mais cheio e redondo, a borda de baixo some macia no sulco do queixo
        hl = np.maximum(ym - yl, 0.05)
        t = -dv / hl
        perfil = ss(-0.05, 0.32, t) * np.where(t < 0.42, 1.0, np.exp(-((t - 0.42) / 0.72) ** 2))
        E += M.get("labio_baixo", 0.14) * perfil * au ** 0.8
        # cantos da boca: covinha rasa
        for sg in (1, -1):
            E -= M.get("cantos", 0.04) * np.exp(-((x - sg * 2.45) / 0.22) ** 2 - ((y + 6.42) / 0.2) ** 2)
        # linha da boca: vinco fino onde os dois lábios se encostam
        ac = np.clip(1 - (x / (lb["xm"] * 1.06)) ** 2, 0, 1)
        E -= M.get("boca", 0.05) * np.exp(-(dv / 0.04) ** 2) * ac ** 0.35
        # sulco do lábio de cima: duas cristas do arco do cupido até o nariz
        for sg in (1, -1):
            a = np.array([sg * 0.42, float(labios(np.array([0.42]))["yv"][0])])
            b = np.array([sg * 0.3, -4.45])
            ab = b - a
            tt = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1]) / (ab @ ab), 0, 1)
            dd = np.hypot(x - (a[0] + tt * ab[0]), y - (a[1] + tt * ab[1]))
            E += M.get("filtro", 0.045) * np.exp(-(dd / 0.13) ** 2) * ss(0.0, 0.15, tt) * (1 - ss(0.8, 1.0, tt))
        # asas do nariz
        for sg in (1, -1):
            E += M.get("asas", 0.09) * np.exp(-((x - sg * 1.25) / 0.48) ** 2 - ((y + 3.7) / 0.42) ** 2)
        # sobrancelha: arco com a beira de baixo mais definida
        for sg in (1, -1):
            ax = np.abs(x)
            u = np.clip((ax - 1.0) / 4.2, 0, 1)
            yb = 1.28 + 0.32 * np.sin(math.pi * u) ** 0.8 - 0.1 * u
            dy = y - yb
            perfil = np.where(dy < 0, np.exp(-(dy / 0.24) ** 2), np.exp(-(dy / 0.55) ** 2))
            lado_ok = (np.sign(x) == sg)
            E += M.get("sobrancelha", 0.07) * perfil * ss(-0.05, 0.45, u) * (1 - ss(0.7, 1.0, u)) * lado_ok
        # queixo e maçãs
        E += M.get("queixo", 0.17) * np.exp(-(x / 1.6) ** 2 - ((y + 9.0) / 1.1) ** 2)
        for sg in (1, -1):
            E += M.get("macas", 0.1) * np.exp(-((x - sg * 4.0) / 1.7) ** 2 - ((y + 2.2) / 1.4) ** 2)
        return E

    # ---- malha
    def malha(self, h_fun, hb_fora=0.5, hb_olho=0.24):
        """triangula o casco no mapa plano: contornos reamostrados, um anel de pontos por dentro de cada contorno e o
        miolo em pontos espalhados (tamanho h_fun(U, V))"""
        loops = []
        for poly, hb in [(self.fora_ft, hb_fora)] + [(o, hb_olho) for o in self.olhos_ft]:
            Q = self.uv(poly)
            # reamostra à mesma distância no mapa plano
            Q2 = np.vstack([Q, Q[:1]])
            d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q2, axis=0), axis=1))])
            n = int(round(d[-1] / hb))
            t = np.linspace(0, d[-1], n, endpoint=False)
            loops.append(np.stack([np.interp(t, d, Q2[:, 0]), np.interp(t, d, Q2[:, 1])], 1))
        fora, olhos = loops[0], loops[1:]
        # orientação: contorno de fora anti-horário no mapa plano, olhos no sentido contrário
        def area(L):
            return 0.5 * np.sum(L[:, 0] * np.roll(L[:, 1], -1) - np.roll(L[:, 0], -1) * L[:, 1])
        if area(fora) < 0:
            fora = fora[::-1]
        olhos = [o if area(o) < 0 else o[::-1] for o in olhos]
        self.loops_uv = [fora] + olhos

        def no_dominio(P, folga=0.0):
            ok = dentro(P, fora)
            for o in olhos:
                ok &= ~dentro(P, o)
            if folga > 0:
                for L in [fora] + olhos:
                    ok &= dist_poli(P, L) > folga
            return ok
        # anel por dentro de cada contorno
        aneis = []
        for L in self.loops_uv:
            T = np.roll(L, -1, 0) - np.roll(L, 1, 0)
            nrm = nz(np.stack([T[:, 1], -T[:, 0]], 1))              # para fora do domínio (anti-horário: direita)
            hb = np.linalg.norm(np.roll(L, -1, 0) - L, axis=1).mean()
            A_ = L - nrm * hb * 0.85
            aneis.append(A_[no_dominio(A_, hb * 0.55)])
        # linhas do desenho (boca e bordas dos lábios): pontos fixos para o relevo sair nítido
        linhas = []
        for xy, passo in self.linhas_xy():
            Q = self.uv(self.ft_de_xy(xy))
            Q = Q[np.all(np.isfinite(Q), 1)]
            Q = reamostra_aberta(Q, passo)
            Q = Q[no_dominio(Q, 0.4)]
            linhas.append(Q)
        fixos = np.vstack(self.loops_uv + aneis + linhas)
        # miolo: pontos espalhados com tamanho variável (arremesso de dardos numa grade fina embaralhada)
        rng = np.random.default_rng(7)
        lo, hi = fora.min(0), fora.max(0)
        g = np.mgrid[lo[0]:hi[0]:0.07, lo[1]:hi[1]:0.07].reshape(2, -1).T
        g = g + rng.uniform(-0.03, 0.03, g.shape)
        g = g[no_dominio(g)]
        hg = h_fun(g)
        dfix = np.min([dist_poli(g, L) for L in self.loops_uv], 0)
        g = g[dfix > hg * 1.45]
        hg = h_fun(g)
        order = rng.permutation(len(g))
        aceitos = []
        kd_fix = cKDTree(fixos)
        grid = {}
        cel = 0.3
        for i in order:
            p = g[i]
            h = hg[i] * 0.92
            if kd_fix.query(p)[0] < h * 1.15:
                continue
            ci, cj = int(p[0] // cel), int(p[1] // cel)
            r = int(math.ceil(h / cel))
            ok = True
            for a in range(ci - r, ci + r + 1):
                for b in range(cj - r, cj + r + 1):
                    for q in grid.get((a, b), ()):
                        if (q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2 < h * h:
                            ok = False
                            break
                    if not ok:
                        break
                if not ok:
                    break
            if ok:
                grid.setdefault((ci, cj), []).append(p)
                aceitos.append(p)
        miolo = np.array(aceitos)
        nf = len(fixos)
        P2 = np.vstack([fixos, miolo])
        # alisa o miolo (Lloyd simples pelos vizinhos da triangulação)
        for _ in range(4):
            tri = Delaunay(P2).simplices
            c = P2[tri].mean(1)
            tri = tri[no_dominio(c)]
            soma = np.zeros_like(P2)
            cnt = np.zeros(len(P2))
            for k in range(3):
                for k2 in range(3):
                    if k != k2:
                        np.add.at(soma, tri[:, k], P2[tri[:, k2]])
                        np.add.at(cnt, tri[:, k], 1)
            novo = soma / np.maximum(cnt, 1)[:, None]
            mexe = np.arange(len(P2)) >= nf
            cand = P2.copy()
            cand[mexe] = 0.5 * P2[mexe] + 0.5 * novo[mexe]
            okm = no_dominio(cand[mexe], 0.1)
            idx = np.where(mexe)[0][okm]
            P2[idx] = cand[idx]
        tri = Delaunay(P2).simplices
        c = P2[tri].mean(1)
        tri = tri[no_dominio(c)]
        # tira triângulos degenerados (área quase zero) que a triangulação possa deixar na beira
        e1 = P2[tri[:, 1]] - P2[tri[:, 0]]
        e2 = P2[tri[:, 2]] - P2[tri[:, 0]]
        a2 = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0])
        tri = tri[a2 > 1e-5]
        self.UV2d = P2
        self.tri = tri
        self.n_loops = [len(L) for L in self.loops_uv]
        ft = self.ft_de_uv(P2)
        self.ft = ft
        V, N = self.ponto(ft)
        self.Vm, self.Nm = V, N
        print("   malha do casco: %d vértices, %d triângulos (beira %d pontos, olhos %s)" % (
            len(P2), len(tri), self.n_loops[0], self.n_loops[1:]))
        return V, N, tri

    def bordas(self, prof=None):
        """borda enrolada para dentro em cada contorno: começa na beira do casco (mesmo vértice e normal), vai para
        fora e desce em meia-volta até 2*ENROLA para dentro e se esconde por baixo. Devolve (V, N, UVplano, I) que
        continua a malha do casco (índices depois dos vértices dele) e, para cada contorno, os anéis do perfil"""
        r = ENROLA
        ss_ = np.array([0.0, 0.36, 0.72, 1.06, 1.4]) * math.pi if prof is None else prof
        Vs, Ns, Us, Is = [], [], [], []
        base = len(self.Vm)
        nv = base
        self.aneis_borda = []
        ini = 0
        for L, n in zip(self.loops_uv, self.n_loops):
            idx = np.arange(ini, ini + n)
            ini += n
            B = self.Vm[idx]
            N = self.Nm[idx]
            # para fora do domínio no mapa plano -> direção no espaço (pela malha: diferença finita no mapa)
            T2 = np.roll(L, -1, 0) - np.roll(L, 1, 0)
            n2 = nz(np.stack([T2[:, 1], -T2[:, 0]], 1))
            Pf, _ = self.ponto(self.ft_de_uv(L + n2 * 0.05))
            Tout = Pf - B
            Tout = nz(Tout - N * np.einsum("ij,ij->i", Tout, N)[:, None])
            Cb = B - N * r
            anel = [np.arange(n) + idx[0]]           # o primeiro anel é a própria beira do casco
            rings = [B]
            for s in ss_[1:]:
                Q = Cb + r * (N * math.cos(s) + Tout * math.sin(s))
                Nq = nz(N * math.cos(s) + Tout * math.sin(s))
                Vs.append(Q)
                Ns.append(Nq)
                Us.append(L)
                anel.append(np.arange(n) + nv)
                rings.append(Q)
                nv += n
            for a, b in zip(anel[:-1], anel[1:]):
                i0, i1 = a, np.roll(a, -1)
                j0, j1 = b, np.roll(b, -1)
                Is.append(np.concatenate([np.stack([i0, i1, j1], 1), np.stack([i0, j1, j0], 1)]))
            self.aneis_borda.append(dict(rings=np.array(rings), N=N, Tout=Tout, B=B, L=L))
        V = np.concatenate(Vs)
        N = np.concatenate(Ns)
        U = np.concatenate(Us)
        I = np.concatenate(Is)
        return V, N, U, I


def h_padrao(cs):
    """tamanho dos triângulos no mapa plano (cm): mais finos nos olhos, no nariz e na boca"""
    def pos(x, y):
        f = cs.ft_de_xy(np.array([[x, y]]))
        return cs.uv(f)[0]
    olhos = [pos(3.05, 0.1), pos(-3.05, 0.1)]
    nariz = [pos(0.0, -1.0), pos(0.0, -3.4)]
    boca = pos(0.0, -7.3)

    def h(P):
        d_o = np.min([np.linalg.norm(P - o, axis=1) for o in olhos], 0)
        # nariz: segmento
        a, b = nariz
        ab = b - a
        t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
        d_n = np.linalg.norm(P - (a + t[:, None] * ab), axis=1)
        d_b = np.hypot((P[:, 0] - boca[0]) / 1.6, P[:, 1] - boca[1])
        h = np.full(len(P), 0.56)
        h = np.minimum(h, 0.3 + 0.12 * np.maximum(d_o - 1.6, 0))
        h = np.minimum(h, 0.27 + 0.13 * np.maximum(d_n - 1.4, 0))
        h = np.minimum(h, 0.3 + 0.12 * np.maximum(d_b - 1.6, 0))
        # lados e embaixo do queixo mais grossos
        h = np.where(np.abs(P[:, 0]) > 7.5, np.maximum(h, 0.6), h)
        return h
    return h


# ---------------------------------------------------------------- fitas atrás da cabeça
def fitas(cs, alturas, largura, esp, sup, nome, folga=0.4):
    """fitas que saem de trás da beira do lado do casco (escondidas pela borda enrolada) e dão a volta atrás da cabeça.
    alturas: (y na beira, y atrás)"""
    cab = cs.cab
    cab.cilindro()
    L = cs.loops_uv[0]
    B = cs.aneis_borda[0]
    for (y0, ymid) in alturas:
        pontas = []
        for lado in (1, -1):
            # ponto da beira do lado nessa altura (mais perto em y, do lado certo)
            cand = np.where(lado * B["B"][:, 0] > 3.0)[0]
            k = cand[np.argmin(np.abs(B["B"][cand, 1] - y0))]
            fundo = B["rings"][-1][k]          # fim da borda enrolada (embaixo do casco)
            pontas.append((fundo, B["N"][k], B["Tout"][k], B["B"][k]))
        a0 = math.atan2(pontas[0][3][0], pontas[0][3][2] - cab.ZA)
        a1 = math.atan2(pontas[1][3][0], pontas[1][3][2] - cab.ZA)
        th = np.linspace(a0 + 0.06, 2 * math.pi + a1 - 0.06, 40)
        w = np.abs((th - math.pi) / (math.pi - a0))
        yy = ymid + (y0 - ymid) * ss(0.55, 1.0, w)
        a = (th + math.pi) % (2 * math.pi) - math.pi

        def cil(a_, y_):
            if cab.kind != "f":
                return cab.cil(a_, y_)
            # feminina: o cabelo preso na nuca desce inclinado; vale o mais de fora na largura da fita
            return np.maximum.reduce([cab.cil(a_, y_ + d) for d in (-largura / 2, 0.0, largura / 2)])
        rr = cil(a, yy) + folga + esp / 2
        for _ in range(30):
            rr[1:-1] = np.maximum(0.5 * rr[1:-1] + 0.25 * (rr[:-2] + rr[2:]), cil(a[1:-1], yy[1:-1]) + folga + esp / 2)
        pts = cab.ponto_cil(a, yy, rr)
        # as pontas começam escondidas embaixo do casco e saem por baixo da borda enrolada
        ctrl = []
        for k, (fundo, N, Tout, Bk) in enumerate(pontas):
            q = [Bk - Tout * 0.5 - N * (2 * ENROLA + 0.04), Bk + Tout * 0.25 - N * (2 * ENROLA + 0.04)]
            ctrl.append(q if k == 0 else q[::-1])
        meio = pts[3:-3:3]
        cam = A.catmull(np.vstack([ctrl[0], meio, ctrl[1]]), 2)
        radial = nz(cam - np.stack([0 * cam[:, 0], cam[:, 1], 0 * cam[:, 0] + cab.ZA], 1))
        V_, N_, U_, I_ = A.varre(cam, radial, A.retangulo(largura, esp), False)
        sup[nome].add(V_, N_, U_, I_, U_ * np.array([0.1, 1.0]))


# ---------------------------------------------------------------- modelos
def casco_base(cab, pele, campo, M):
    cs = Casco(cab, pele, campo, M)
    V, N, tri = cs.malha(h_padrao(cs), M.get("hb_fora", 0.5), M.get("hb_olho", 0.24))
    Vb, Nb, Ub, Ib = cs.bordas()
    cs.malha_casco = (np.vstack([V, Vb]), np.vstack([N, Nb]), np.vstack([cs.UV2d, Ub]),
                      np.vstack([tri, Ib + 0]))
    return cs


U0, V0 = 14.5, 10.0                  # a pintura: u = U + U0, v = V0 - V (cm), o casco inteiro cabe em 0..TEX_CM


def uv2_casco(UVp):
    """UV2 da pintura (cm/10): u = arco a partir do meio + U0, v = V0 - altura no mapa plano"""
    return np.stack([(UVp[:, 0] + U0) / 10.0, (V0 - UVp[:, 1]) / 10.0], 1)


def add_casco(sup, nome, cs):
    V, N, UVp, I = cs.malha_casco
    I = A.orienta(V, N, I)
    uv = np.stack([(UVp[:, 0] + U0) / 29.0, (V0 - UVp[:, 1]) / 29.0], 1)
    sup[nome].add(V, N, uv, I, uv2_casco(UVp))



# ---------------------------------------------------------------- kintsugi: rachaduras consertadas com ouro
# cada rachadura: pontos de passagem (x, y vistos de frente, cm), pontas que saem pela beira, largura no começo e no fim
RACHADURAS = [
    # a grande: da testa (lado direito do personagem) entre as sobrancelhas, pela ponte do nariz, bochecha esquerda até
    # a mandíbula
    dict(nome="A", xy=[(-2.3, 4.3), (-1.9, 3.4), (-1.1, 2.3), (-0.35, 1.3), (0.25, 0.3), (0.55, -0.9), (1.3, -2.1),
                       (2.4, -2.9), (3.3, -4.4), (3.7, -6.2), (4.3, -7.9), (4.7, -9.2)],
         beira=(True, True), w=(0.195, 0.130), semente=3),
    dict(nome="B", xy=[(-6.6, -1.7), (-6.0, -2.0), (-4.9, -2.9), (-3.6, -3.4), (-2.6, -4.4), (-2.15, -5.3)],
         beira=(True, False), w=(0.143, 0.065), semente=7),
    dict(nome="C", xy=[(-0.75, -9.9), (-0.7, -9.6), (-1.35, -8.5), (-1.0, -7.55)],
         beira=(True, False), w=(0.156, 0.065), semente=11),
    dict(nome="D", xy=[(4.55, 0.25), (5.6, 1.2), (6.0, 2.4), (6.2, 3.0)],
         beira=(True, True), w=(0.117, 0.091), semente=5),
    # galhos (começam num ponto de passagem da rachadura mãe)
    dict(nome="A1", xy=[(-1.1, 2.3), (-2.2, 1.95), (-3.3, 2.15), (-4.5, 2.85)], beira=(False, False), w=(0.104, 0.039), semente=13),
    dict(nome="A2", xy=[(2.4, -2.9), (3.6, -2.55), (4.9, -3.3), (6.0, -3.0)], beira=(False, False), w=(0.104, 0.039), semente=17),
    dict(nome="A3", xy=[(3.7, -6.2), (2.75, -7.2), (2.2, -8.5)], beira=(False, False), w=(0.091, 0.039), semente=19),
    dict(nome="C1", xy=[(-0.7, -9.6), (-1.9, -9.35), (-3.0, -9.75)], beira=(False, False), w=(0.091, 0.039), semente=23),
    dict(nome="B1", xy=[(-4.9, -2.9), (-5.35, -4.2), (-5.15, -5.5)], beira=(False, False), w=(0.091, 0.039), semente=29),
    dict(nome="A4", xy=[(0.55, -0.9), (-0.3, -1.6)], beira=(False, False), w=(0.065, 0.033), semente=31),
]
# lasca que caiu e foi preenchida de ouro (no encontro da rachadura grande com um galho)
LASCA = dict(centro=(2.4, -2.9), xy=[(-0.42, 0.02), (-0.2, 0.3), (0.12, 0.26), (0.24, 0.4), (0.46, 0.1), (0.3, -0.16), (0.06, -0.36), (-0.22, -0.2)])


def no_casco(cs, Q, margem):
    """pontos do mapa plano dentro do casco (dentro da beira, fora dos furos dos olhos) e a margem das beiras"""
    fora = cs.loops_uv[0]
    ok = dentro(Q, fora)
    for L in cs.loops_uv[1:]:
        ok &= ~dentro(Q, L)
    d = np.min([dist_poli(Q, L) for L in cs.loops_uv], 0)
    return ok & (d > margem)


def zigue(Q, rng, amp=0.085, passo=0.5):
    """rachadura: cada trecho ganha um ponto no meio empurrado de lado (fractal) até os trechos ficarem curtos"""
    out = [Q[0]]
    quina = [True]
    for a, b in zip(Q[:-1], Q[1:]):
        seg = [a, b]
        while True:
            novo = [seg[0]]
            mudou = False
            for p, q in zip(seg[:-1], seg[1:]):
                L = np.linalg.norm(q - p)
                if L > passo:
                    t = (q - p) / L
                    n = np.array([-t[1], t[0]])
                    m = (p + q) / 2 + n * np.clip(rng.normal(0, amp), -2 * amp, 2 * amp) * L + t * rng.uniform(-0.1, 0.1) * L
                    novo += [m, q]
                    mudou = True
                else:
                    novo.append(q)
            seg = novo
            if not mudou:
                break
        out += seg[1:]
        quina += [True] * (len(seg) - 1)
    return np.array(out), np.array(quina)


def rachaduras(cs, M):
    """caminhos das rachaduras no mapa plano (U, V em cm) com a largura em cada ponto"""
    out = []
    for r in M.get("rachaduras", RACHADURAS):
        rng = np.random.default_rng(r["semente"])
        ft = cs.ft_de_xy(np.array(r["xy"], float))
        Q = cs.uv(ft)
        assert np.all(np.isfinite(Q)), r["nome"]
        # pontas que saem pela beira: estica 2 cm para fora no mesmo rumo (depois corta na beira)
        if r["beira"][0]:
            d = Q[0] - Q[1]
            Q = np.vstack([Q[0] + d / np.linalg.norm(d) * 2.0, Q])
        if r["beira"][1]:
            d = Q[-1] - Q[-2]
            Q = np.vstack([Q, Q[-1] + d / np.linalg.norm(d) * 2.0])
        Z, quina = zigue(Q, rng)
        # densifica, corta no casco (o maior trecho dentro) e escolhe os pontos da malha (quinas + a cada ~0.3 cm)
        dens, q2 = [Z[0]], [True]
        for a, b, qb in zip(Z[:-1], Z[1:], quina[1:]):
            n = max(1, int(math.ceil(np.linalg.norm(b - a) / 0.04)))
            for k in range(1, n + 1):
                dens.append(a + (b - a) * k / n)
                q2.append(qb if k == n else False)
        dens, q2 = np.array(dens), np.array(q2)
        ok = no_casco(cs, dens, 0.05)
        if not ok.any():
            continue
        # o trecho dentro mais comprido
        runs, ini = [], None
        for i, v in enumerate(ok):
            if v and ini is None:
                ini = i
            if (not v or i == len(ok) - 1) and ini is not None:
                runs.append((ini, i if v else i - 1))
                ini = None
        a, b = max(runs, key=lambda t: t[1] - t[0])
        D, Qk = dens[a:b + 1], q2[a:b + 1]
        s_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(D, axis=0), axis=1))])
        keep = [0]
        for i in range(1, len(D) - 1):
            if Qk[i] or s_[i] - s_[keep[-1]] >= 0.3:
                keep.append(i)
        keep.append(len(D) - 1)
        D, s_ = D[keep], s_[keep]
        L = s_[-1]
        u = s_ / max(L, 1e-6)
        w0, w1 = r["w"]
        ruido = 1 + 0.22 * np.sin(s_ * 2.3 + rng.uniform(0, 6.3)) * np.sin(s_ * 0.9 + rng.uniform(0, 6.3))
        w = (w0 + (w1 - w0) * u) * ruido
        livre_ini = not r["beira"][0] and r["nome"] in ("B", "C", "D")
        if livre_ini:
            w *= ss(0.0, 0.8, s_)
        if not r["beira"][1]:
            w *= np.maximum(ss(0.0, 1.0, L - s_), 0.0)
        w = np.maximum(w, 0.004)
        out.append(dict(nome=r["nome"], uv=D, w=w, L=L))
        print("   rachadura %s: %.1f cm, %d pontos" % (r["nome"], L, len(D)))
    return out


def veios(cs, sup, nome, rach, M):
    """filetes de ouro em relevo por cima das rachaduras: perfil de 3 pontos (bordas e crista), normais das bordas
    tombadas para fora (parece arredondado)"""
    m = sup[nome]
    he = M.get("veio_base", 0.012)
    for r in rach:
        Q, w = r["uv"], r["w"]
        n = len(Q)
        t = np.zeros_like(Q)
        t[1:-1] = Q[2:] - Q[:-2]
        t[0] = Q[1] - Q[0]
        t[-1] = Q[-1] - Q[-2]
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        nn = np.stack([-t[:, 1], t[:, 0]], 1)
        # nas quinas o lado fica na bissetriz: alarga um pouco para manter a largura
        esc_ = np.ones(n)
        for i in range(1, n - 1):
            a = Q[i] - Q[i - 1]
            b = Q[i + 1] - Q[i]
            ca = np.dot(a, b) / max(np.linalg.norm(a) * np.linalg.norm(b), 1e-9)
            esc_[i] = 1 / max(math.sqrt((1 + ca) / 2), 0.66)
        Lp = Q + nn * (w * esc_ / 2)[:, None]
        Rp = Q - nn * (w * esc_ / 2)[:, None]
        allp = np.vstack([Lp, Q, Rp])
        ft = cs.ft_de_uv(allp)
        P, N = cs.ponto(ft)
        PL, PC, PR = P[:n], P[n:2 * n], P[2 * n:]
        NL, NC, NR = N[:n], N[n:2 * n], N[2 * n:]
        lado = nz(PL - PR)
        hc = M.get("veio_alto", 0.36) * w + 0.006
        VL = PL + NL * he
        VC = PC + NC * (he + hc)[:, None]
        VR = PR + NR * he
        NLv = nz(NL + lado * 0.95)
        NRv = nz(NR - lado * 0.95)
        V = np.vstack([VL, VC, VR])
        Nv = np.vstack([NLv, NC, NRv])
        s_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
        uv = np.vstack([np.stack([s_ / 10, np.zeros(n)], 1), np.stack([s_ / 10, np.full(n, 0.5)], 1),
                        np.stack([s_ / 10, np.ones(n)], 1)])
        I = []
        for i in range(n - 1):
            for a_, b_ in ((0, 1), (1, 2)):
                p0, p1 = a_ * n + i, b_ * n + i
                I += [[p0, p1, p1 + 1], [p0, p1 + 1, p0 + 1]]
        I = np.array(I)
        I = A.orienta(V, Nv, I)
        m.add(V, Nv, uv, I, uv2_casco(allp))
    return m


def lasca_ouro(cs, sup, nome, M):
    """lasca que caiu, preenchida de ouro: placa fina com a borda chanfrada"""
    L = M.get("lasca", LASCA)
    if not L:
        return
    c = np.array(L["centro"], float)
    xy = c + np.array(L["xy"], float)
    Q = cs.uv(cs.ft_de_xy(xy))
    # contorno denso e anel de dentro (puxado para o centro)
    dens = []
    for a, b in zip(Q, np.roll(Q, -1, 0)):
        k = max(1, int(math.ceil(np.linalg.norm(b - a) / 0.1)))
        for j in range(k):
            dens.append(a + (b - a) * j / k)
    O = np.array(dens)
    cc = O.mean(0)
    In = cc + (O - cc) * 0.72
    n = len(O)
    allp = np.vstack([O, In, cc[None]])
    ft = cs.ft_de_uv(allp)
    P, N = cs.ponto(ft)
    he = M.get("veio_base", 0.012)
    hi = 0.04
    PO, PI, PCn = P[:n], P[n:2 * n], P[2 * n:]
    NO, NI, NC = N[:n], N[n:2 * n], N[2 * n:]
    fora_dir = nz(PO - PCn)
    V = np.vstack([PO + NO * he, PI + NI * hi, PCn + NC * hi])
    Nv = np.vstack([nz(NO + fora_dir * 0.9), NI, NC])
    I = []
    for i in range(n):
        j = (i + 1) % n
        I += [[i, n + i, n + j], [i, n + j, j], [n + i, 2 * n, n + j]]
    I = A.orienta(V, Nv, np.array(I))
    uv = np.zeros((len(V), 2))
    sup[nome].add(V, Nv, uv, I, uv2_casco(allp))


def porcelana(cs, M):
    sup = {"casco": A.Malha(), "veio": A.Malha(), "tira": A.Malha()}
    add_casco(sup, "casco", cs)
    veios(cs, sup, "veio", rachaduras(cs, M), M)
    lasca_ouro(cs, sup, "veio", M)
    fitas(cs, ((2.2, 3.0), (-5.2, -6.6)), 0.75, 0.06, sup, "tira")
    return sup, cs


def grafite(cs, M):
    sup = {"casco": A.Malha(), "tira": A.Malha()}
    add_casco(sup, "casco", cs)
    fitas(cs, ((2.2, 3.0), (-5.2, -6.6)), 0.9, 0.08, sup, "tira")
    return sup, cs


CASCO_M = {}                         # parâmetros do casco (os dois modelos usam o mesmo)

MODELOS = {
    "mascara_porcelana": (porcelana, {}),
    "mascara_grafite": (grafite, {}),
}



# ---------------------------------------------------------------- textura do grafite
TEX_CM = 29.0                        # a textura cobre 29 x 29 cm do mapa plano (u = U + U0, v = V0 - V)
NEON = {"rosa": (255, 30, 150), "verde": (150, 255, 25), "amarelo": (255, 226, 25), "ciano": (25, 222, 255),
        "branco": (246, 246, 240)}


class Tela:
    """pintura em spray sobre o casco preto: coordenadas em cm do mapa plano (U para a esquerda do personagem, V para
    cima); a imagem tem v para baixo, então escorrido desce na imagem"""

    def __init__(self, n=2048, semente=1):
        self.n = n
        self.k = n / TEX_CM
        self.rng = np.random.default_rng(semente)
        base = np.array([9, 9, 11], np.float32)
        ruido = ndimage.gaussian_filter(self.rng.normal(0, 1, (n, n)).astype(np.float32), 3.0)
        self.img = base[None, None, :] * (1 + 0.25 * ruido[..., None] / max(ruido.std(), 1e-6))

    def px(self, Q):
        Q = np.asarray(Q, float).reshape(-1, 2)
        return np.stack([(Q[:, 0] + U0) * self.k, (V0 - Q[:, 1]) * self.k], 1)

    def compoe(self, a, cor, y0, x0):
        """mistura a cor com opacidade a (bloco que começa em y0, x0)"""
        h, w = a.shape
        y1, x1 = min(y0 + h, self.n), min(x0 + w, self.n)
        ya, xa = max(y0, 0), max(x0, 0)
        if y1 <= ya or x1 <= xa:
            return
        a = a[ya - y0:y1 - y0, xa - x0:x1 - x0, None]
        c = np.array(cor, np.float32)[None, None, :]
        blk = self.img[ya:y1, xa:x1]
        self.img[ya:y1, xa:x1] = blk * (1 - a) + c * a

    def pingos(self, P, r, alfa, cor):
        """pontinhos (px): centros P (n, 2), raios r, opacidades alfa"""
        for (x, y), rr, aa in zip(P, r, alfa):
            m = int(math.ceil(rr + 1.5))
            x0, y0 = int(x) - m, int(y) - m
            yy, xx = np.mgrid[y0:y0 + 2 * m + 1, x0:x0 + 2 * m + 1]
            d = np.hypot(xx + 0.5 - x, yy + 0.5 - y)
            self.compoe(np.clip(rr + 0.5 - d, 0, 1) * aa, cor, y0, x0)

    def traco(self, ctrl, w, cor, macio=0.35, nevoa=0.16, poeira=1.0, escorre=0.0, pressao=0.18, fechado=False):
        """jato de spray por uma curva (pontos de controle em cm), largura w em cm (número ou um por ponto)"""
        rng = self.rng
        C = np.asarray(ctrl, float)
        wc = np.full(len(C), float(w)) if np.isscalar(w) else np.asarray(w, float)
        P = A.catmull(np.vstack([C, C[:1]]) if fechado else C, 12)
        Wd = np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, len(wc)), wc)
        X = self.px(P)
        # densifica a 0.4 px
        seg = np.linalg.norm(np.diff(X, axis=0), axis=1)
        s_ = np.concatenate([[0], np.cumsum(seg)])
        ss_ = np.arange(0, s_[-1], 0.4)
        X = np.stack([np.interp(ss_, s_, X[:, 0]), np.interp(ss_, s_, X[:, 1])], 1)
        Wd = np.interp(ss_, s_, Wd)
        Wd = Wd * (1 + pressao * np.sin(ss_ / self.k * 1.7 + rng.uniform(0, 6.3)) * np.sin(ss_ / self.k * 0.6 + rng.uniform(0, 6.3)))
        R = Wd * self.k / 2
        m = int(R.max() * 3.2) + 4
        x0, y0 = int(X[:, 0].min()) - m, int(X[:, 1].min()) - m
        x1, y1 = int(X[:, 0].max()) + m, int(X[:, 1].max()) + m
        yy, xx = np.mgrid[y0:y1, x0:x1]
        G = np.stack([xx.ravel() + 0.5, yy.ravel() + 0.5], 1)
        d, i = cKDTree(X).query(G, distance_upper_bound=m)
        ok = np.isfinite(d)
        a = np.zeros(len(G), np.float32)
        r = R[np.minimum(i, len(R) - 1)]
        dd = d[ok]
        rr = r[ok]
        nucleo = ss(rr * (1 + macio), rr * (1 - macio), dd)
        halo = nevoa * np.exp(-((np.maximum(dd - rr, 0)) / (0.9 * rr + 1.0)) ** 2)
        a[ok] = np.maximum(nucleo, halo)
        self.compoe(a.reshape(yy.shape), cor, y0, x0)
        # poeira do spray: pontinhos em volta
        n = int(poeira * s_[-1] * R.mean() * 0.05)
        if n > 0:
            j = rng.integers(0, len(X), n)
            ang = rng.uniform(0, 2 * math.pi, n)
            dist = R[j] * (1.0 + np.abs(rng.normal(0, 0.9, n)))
            Pp = X[j] + np.stack([np.cos(ang), np.sin(ang)], 1) * dist[:, None]
            self.pingos(Pp, rng.uniform(0.5, 1.6, n), rng.uniform(0.35, 0.9, n), cor)
        # escorridos: descem da borda de baixo do traço
        if escorre > 0:
            nd = int(escorre * s_[-1] / self.k * 0.9)
            for _ in range(nd):
                j = int(rng.integers(0, len(X)))
                self.escorrido(X[j] + np.array([0, R[j] * 0.6]), min(R[j] * 0.55, rng.uniform(0.07, 0.16) * self.k),
                               rng.uniform(0.5, 3.2) * self.k * escorre, cor)

    def escorrido(self, P0, r, L, cor):
        """fio de tinta que desce (px): afina devagar e termina numa gota"""
        rng = self.rng
        n = max(int(L / 1.0), 2)
        y = P0[1] + np.arange(n) * L / n
        x = P0[0] + np.cumsum(rng.normal(0, 0.12, n))
        rr = r * (1 - 0.35 * np.arange(n) / n)
        m = int(r * 2.5) + 3
        x0, y0 = int(x.min()) - m, int(P0[1]) - m
        x1, y1 = int(x.max()) + m, int(y.max()) + m
        yy, xx = np.mgrid[y0:y1, x0:x1]
        a = np.zeros(yy.shape, np.float32)
        G = np.stack([xx.ravel() + 0.5, yy.ravel() + 0.5], 1)
        d, i = cKDTree(np.stack([x, y], 1)).query(G)
        a = np.clip(rr[i] + 0.6 - d, 0, 1).reshape(yy.shape)
        # gota na ponta
        gb = np.clip(rr[-1] * 1.45 + 0.6 - np.hypot(xx + 0.5 - x[-1], yy + 0.5 - (y[-1] + rr[-1] * 0.4)), 0, 1)
        self.compoe(np.maximum(a, gb).astype(np.float32), cor, y0, x0)

    def respingo(self, c, raio, cor, n=40, escorre=0.6):
        """respingo: mancha irregular (cm) com gotas em volta, algumas puxadas para fora"""
        rng = self.rng
        C = self.px([c])[0]
        R = raio * self.k
        # mancha: alguns discos juntos
        for _ in range(5):
            o = rng.normal(0, 0.35 * R, 2)
            self.pingos([C + o], [R * rng.uniform(0.45, 0.8)], [1.0], cor)
        ang = rng.uniform(0, 2 * math.pi, n)
        dist = R * (0.9 + rng.exponential(1.1, n))
        rr = np.maximum(R * 0.28 * np.exp(-(dist - R) / (1.4 * R)) * rng.uniform(0.4, 1.0, n), 0.7)
        Pp = C + np.stack([np.cos(ang), np.sin(ang)], 1) * dist[:, None]
        self.pingos(Pp, rr, np.ones(n), cor)
        # gotas puxadas (risquinho apontando para fora)
        for k_ in range(n // 4):
            a_ = ang[k_]
            d0 = dist[k_] * 0.75
            pts = [C + np.array([math.cos(a_), math.sin(a_)]) * t for t in np.linspace(d0, dist[k_], 6)]
            self.pingos(np.array(pts), np.linspace(rr[k_] * 0.4, rr[k_], 6), np.ones(6), cor)
        if escorre > 0:
            for _ in range(int(rng.integers(2, 5))):
                o = rng.normal(0, 0.4 * R, 2)
                self.escorrido(C + o + np.array([0, R * 0.5]), rng.uniform(0.25, 0.45) * R, rng.uniform(0.8, 2.6) * self.k * escorre, cor)

    def nevoa(self, c, raio, cor, alfa=0.3):
        """nuvem de spray de fundo (cm): mancha macia e granulada"""
        C = self.px([c])[0]
        R = raio * self.k
        m = int(R * 2.2)
        x0, y0 = int(C[0]) - m, int(C[1]) - m
        yy, xx = np.mgrid[y0:y0 + 2 * m, x0:x0 + 2 * m]
        d = np.hypot((xx - C[0]) / 1.0, (yy - C[1]) / 0.8) / R
        forma = ndimage.gaussian_filter(self.rng.normal(0, 1, d.shape).astype(np.float32), R * 0.25)
        forma /= max(forma.std(), 1e-6)
        grao = self.rng.uniform(0.55, 1.0, d.shape).astype(np.float32)
        a = np.exp(-(d * (1 + 0.18 * forma)) ** 2 * 1.6) * alfa * grao
        self.compoe(a.astype(np.float32), cor, y0, x0)

    def poligono(self, Q, cor, macio=1.6):
        """forma cheia (cm) com borda de spray"""
        X = self.px(Q)
        m = 8
        x0, y0 = int(X[:, 0].min()) - m, int(X[:, 1].min()) - m
        x1, y1 = int(X[:, 0].max()) + m, int(X[:, 1].max()) + m
        im = Image.new("L", (x1 - x0, y1 - y0), 0)
        ImageDraw.Draw(im).polygon([(float(x - x0), float(y - y0)) for x, y in X], fill=255)
        a = ndimage.gaussian_filter(np.asarray(im, np.float32) / 255.0, macio)
        self.compoe(a, cor, y0, x0)

    def estrela(self, c, R, cor, giro=0.0, pontas=5):
        ang = giro + np.arange(2 * pontas) * math.pi / pontas
        rr = np.where(np.arange(2 * pontas) % 2 == 0, R, R * 0.45)
        Q = np.array(c) + np.stack([np.sin(ang) * rr, np.cos(ang) * rr], 1)
        self.poligono(Q, cor)

    def seta(self, ctrl, w, cor, cabeca=1.0, **kw):
        """seta: traço curvo e duas pernas na ponta"""
        self.traco(ctrl, w, cor, **kw)
        C = np.asarray(ctrl, float)
        P = A.catmull(C, 12)
        t = P[-1] - P[-4]
        t /= np.linalg.norm(t)
        for sg in (1, -1):
            a = math.radians(150 * sg)
            d = np.array([t[0] * math.cos(a) - t[1] * math.sin(a), t[0] * math.sin(a) + t[1] * math.cos(a)])
            self.traco([P[-1] + d * 0.05, P[-1] + d * cabeca * 0.5, P[-1] + d * cabeca], [w, w * 0.9, w * 0.8], cor, escorre=0.0)

    def poeira(self, n, cores):
        rng = self.rng
        for nome in cores:
            P = rng.uniform(0, self.n, (n, 2))
            self.pingos(P, rng.uniform(0.5, 1.4, n), rng.uniform(0.2, 0.6, n), NEON[nome])


def tex_grafite(caminho, n=2048, saida=1024):
    """pinta a textura do grafite neon (sem letras nem símbolos: jatos, respingos, escorridos, uma seta e estrelas)"""
    T = Tela(n, semente=7)
    N_ = NEON
    # coordenadas no mapa plano (cm): olhos em (+-3.2, 3.6), ponta do nariz (0, 0.5), boca (0, -3.1), queixo (0, -6.4),
    # testa em cima até V 9.5, bochechas em U +-7, beira de baixo em V -9.3
    T.poeira(900, ["rosa", "verde", "amarelo", "ciano"])
    # nuvens de fundo
    T.nevoa((-5.0, 6.6), 3.4, (150, 40, 220), 0.55)
    T.nevoa((8.0, -1.4), 3.0, N_["ciano"], 0.36)
    T.nevoa((-6.8, -6.0), 2.8, N_["verde"], 0.34)
    T.nevoa((2.6, -7.0), 2.3, N_["rosa"], 0.3)
    # ciano: onda atravessando o rosto na altura do nariz
    T.traco([(-14.5, 1.4), (-10.5, 2.7), (-6.5, 1.1), (-2.8, 2.3), (0.8, 0.9), (4.4, 2.3), (8.2, 0.8), (11.8, 2.1), (14.5, 1.3)],
            [0.45, 0.7, 0.85, 0.72, 0.85, 0.75, 0.8, 0.6, 0.45], N_["ciano"], escorre=0.55)
    # amarelo: meia-lua grossa na bochecha direita e uma faixa embaixo do queixo
    T.traco([(-10.8, 6.4), (-8.9, 3.9), (-7.9, 0.6), (-8.3, -2.6), (-10.0, -5.0)], [0.7, 1.2, 1.4, 1.15, 0.6], N_["amarelo"],
            escorre=0.9)
    T.traco([(-4.6, -7.4), (-1.6, -8.3), (1.4, -7.6), (4.6, -8.6)], [0.5, 0.75, 0.7, 0.45], N_["amarelo"], escorre=0.3)
    # verde ácido: onda solta passando pela boca
    T.traco([(-11.0, -1.0), (-8.2, -4.6), (-5.0, -2.6), (-2.6, -5.2), (0.6, -4.4), (3.0, -1.6), (5.8, -4.0), (8.6, -5.4), (11.0, -3.0)],
            [0.42, 0.66, 0.72, 0.78, 0.8, 0.74, 0.7, 0.6, 0.42], N_["verde"], escorre=0.8, macio=0.3)
    # rosa: arco grande da têmpora direita pela testa descendo pela bochecha esquerda
    T.traco([(-12.0, 4.6), (-8.4, 7.0), (-4.2, 8.2), (0.0, 8.2), (4.0, 7.2), (7.2, 5.0), (8.9, 1.6), (9.0, -2.0), (8.0, -5.4), (6.4, -8.4)],
            [0.5, 0.95, 1.25, 1.3, 1.25, 1.2, 1.1, 0.95, 0.75, 0.45], N_["rosa"], escorre=1.0)
    # linha fina acompanhando o arco rosa por fora (eco)
    T.traco([(-12.4, 5.9), (-8.8, 8.3), (-4.4, 9.5), (0.0, 9.5), (4.4, 8.6), (8.2, 6.0), (10.2, 2.0), (10.4, -2.0), (9.4, -5.6)],
            0.13, N_["ciano"], poeira=0.4, nevoa=0.08, pressao=0.3)
    # seta ciano no queixo, subindo para a bochecha esquerda
    T.seta([(0.8, -5.0), (3.0, -6.6), (5.6, -6.9), (7.6, -5.6)], 0.3, N_["ciano"], cabeca=0.9, escorre=0.3)
    # estrelas
    T.estrela((-4.4, -5.6), 0.9, N_["rosa"], giro=0.25)
    T.estrela((4.8, 5.4), 0.7, N_["amarelo"], giro=-0.2)
    T.estrela((-10.6, -3.4), 0.55, N_["ciano"], giro=0.5)
    # respingos
    T.respingo((-1.2, 8.9), 0.26, N_["verde"], n=40)
    T.respingo((4.4, -3.6), 0.3, N_["amarelo"], n=45)
    T.respingo((-6.2, -6.4), 0.28, N_["rosa"], n=40)
    T.respingo((1.6, 2.9), 0.16, N_["ciano"], n=25, escorre=0.4)
    T.respingo((-10.4, 7.2), 0.2, N_["verde"], n=30)
    # brilhos brancos (realce de grafite) em cima do rosa
    T.traco([(-5.6, 8.55), (-3.6, 8.95), (-1.6, 8.95)], 0.1, N_["branco"], poeira=0.3, nevoa=0.05)
    T.traco([(7.6, 4.6), (8.5, 2.9)], 0.09, N_["branco"], poeira=0.3, nevoa=0.05)
    T.poeira(500, ["rosa", "ciano"])
    im = Image.fromarray(np.clip(T.img, 0, 255).astype(np.uint8)).resize((saida, saida), Image.LANCZOS)
    im.save(caminho)
    print("gravado", caminho)
    return im


# ---------------------------------------------------------------- conferência
def confere(nome, sup, cs, pele):
    """folga de toda a máscara até a pele (exata, por vértice; boca, queixo e mandíbula à parte) e se a pele fura o
    casco (raios da pele coberta para fora)"""
    tot = 0
    for k, m in sup.items():
        if not m.n:
            continue
        V, N, UV, I = m.arrays()
        tot += len(I)
        d = pele.exata(V)
        baixo = V[:, 1] < -5.6
        print("   %s/%s: %d triângulos, folga mín %.3f (em cima) %.3f (boca, queixo, mandíbula)" % (
            nome, k, len(I), float(d[~baixo].min()) if (~baixo).any() else 99, float(d[baixo].min()) if baixo.any() else 99))
        for sel, lim in ((~baixo, 0.35 if k != "tira" else 0.2), (baixo, 0.6 if k != "tira" else 0.2)):
            ruins = np.where(sel & (d < lim))[0]
            if len(ruins):
                o = ruins[np.argsort(d[ruins])[:5]]
                print("      perto demais (%d vértices < %.2f):" % (len(ruins), lim), "; ".join(
                    "%.3f em (%.1f, %.1f, %.1f)" % (d[i], V[i, 0], V[i, 1], V[i, 2]) for i in o))
    # pele fura o casco? raios saindo de cada triângulo de pele coberto, pela normal, até o casco
    V, N, UV, I = sup["casco"].arrays()
    T = V[I]
    print("   %s: %d triângulos no total" % (nome, tot))
    return tot


def previa_mapa(cs, nome):
    if not PREVIA:
        return
    S = 40
    P = cs.UV2d
    lo = P.min(0) - 1
    hi = P.max(0) + 1
    W, H = int((hi[0] - lo[0]) * S), int((hi[1] - lo[1]) * S)
    im = Image.new("RGB", (W, H), (20, 20, 24))
    d = ImageDraw.Draw(im)

    def q(p):
        return ((p[0] - lo[0]) * S, (hi[1] - p[1]) * S)
    for t in cs.tri:
        d.polygon([q(P[k]) for k in t], outline=(120, 160, 200))
    for L in cs.loops_uv:
        d.line([q(p) for p in np.vstack([L, L[:1]])], fill=(255, 200, 0), width=2)
    im.save(os.path.join(PREVIA, nome + "_mapa.png"))


def main():
    global PREVIA
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    for a in sys.argv[1:]:
        if a.startswith("--previa="):
            PREVIA = a.split("=", 1)[1]
    cab_json, saida = args[0], args[1]
    D = json.load(open(cab_json))
    kinds = ["m"]
    cache0 = None
    for a in sys.argv[1:]:
        if a.startswith("--cache="):
            cache0 = a.split("=", 1)[1]
        elif a.startswith("--ch="):
            kinds = a.split("=", 1)[1].split(",")
    out = {}
    cs_m = None
    for kind in kinds:
        cab = A.Cabeca(D[kind], kind)
        cab.cilindro()
        pele = Pele(cab.TL)
        cache = cache0
        if cache and len(kinds) > 1:
            b, e = os.path.splitext(cache)
            cache = "%s_%s%s" % (b, kind, e)
        campo = Campo(cab, pele, cache)
        cs = casco_base(cab, pele, campo, CASCO_M)
        K = {"e0": cab.E0.tolist(), "rx": cab.R[0].tolist(), "ry": cab.R[1].tolist(), "rz": cab.R[2].tolist(), "modelos": {}}
        for nome, (fn, M) in MODELOS.items():
            sup, cs = fn(cs, M)
            confere(nome, sup, cs, pele)
            previa_mapa(cs, nome if kind == "m" else nome + "_" + kind)
            K["modelos"][nome] = {"surfaces": [A.superficie(cab, k, m) for k, m in sup.items() if m.n]}
        out[kind] = K
        if kind == "m":
            cs_m = cs
    json.dump(out, open(saida, "w"))
    print("gravado", saida)
    if "--tex" in sys.argv and kinds == ["m"]:
        cs = cs_m
        im = tex_grafite(os.path.join(RAIZ, "assets/outfit/acess/grafite_neon.png"))
        if PREVIA:
            # prévia: a textura com o contorno do casco e os furos dos olhos
            pv = im.convert("RGB")
            d = ImageDraw.Draw(pv)
            for L in cs.loops_uv:
                q = [((u + U0) / TEX_CM * pv.size[0], (V0 - v) / TEX_CM * pv.size[1]) for u, v in L]
                d.line(q + q[:1], fill=(255, 255, 255), width=2)
            pv.save(os.path.join(PREVIA, "grafite_tex_previa.png"))


if __name__ == "__main__":
    main()
