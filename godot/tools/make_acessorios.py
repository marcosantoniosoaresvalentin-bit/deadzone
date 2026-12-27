#!/usr/bin/env python3
"""Acessórios do rosto (óculos e máscaras) feitos em código, sob medida para os dois personagens (roda no computador,
não vai no jogo).

Entrada: a cabeça de cada personagem exportada por tools/export_cabeca.gd (pele em cm na pose de descanso, no espaço da
malha do corpo). Saída: JSON com cada modelo para cada personagem (superfícies com posição, normal, UV e triângulos no
mesmo espaço), que tools/build_acessorios.gd transforma em res://assets/outfit/acess/<modelo>_<m|f>.res presas no osso da
cabeça (encolhem junto com ela na 1ª pessoa).

Como encaixa:
  1. quadro do rosto: origem no meio dos olhos (ossos dos olhos), x para a esquerda do personagem, y para cima, z para a
     frente. Só a pele conta (na personagem o cabelo da frente sai pela cor da textura e pelo peso dos ossos do cabelo);
  2. mapas da pele por raios (a frente do rosto vista de frente, os dois lados da cabeça vistos de lado, e uma esfera
     em volta da boca para as máscaras);
  3. óculos: a armação é desenhada em 2D (aro de cada lente, ponte, hastes), curvada no rosto e empurrada para a frente
     até ficar com folga da pele em todo lugar (sobrancelha, maçã do rosto, nariz); as hastes seguem o lado da cabeça
     com folga e descem atrás da orelha;
  4. máscaras: o pano é uma membrana esticada por cima da pele (fica encostado no nariz, nas maçãs e no queixo e passa
     reto pelos vãos, como pano de verdade), com bainha, elástico nas orelhas ou nó atrás da cabeça.

    python3 tools/make_acessorios.py cabeca.json acessorios.json [prévia.json|-] [mapas_png|-] [so=a,b] [ch=m,f]

so: só esses modelos; ch: só esses personagens (padrão os dois).
"""
import json
import math
import sys

import numpy as np
from PIL import Image

RAIZ = __file__.rsplit("/tools/", 1)[0]
DEBUG = True


def nz(v):
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-9)


def ss(a, b, x):
    t = np.clip((np.asarray(x, dtype=float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------- raios contra triângulos
def _mt(O, Dr, A, B, C):
    """Möller-Trumbore: O, Dr (n,3) contra A, B, C (m,3) -> t (n,m), nan sem acerto"""
    e1 = B - A
    e2 = C - A
    p = np.cross(Dr[:, None, :], e2[None, :, :])
    det = np.einsum("nmk,mk->nm", p, e1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    s = O[:, None, :] - A[None, :, :]
    u = np.einsum("nmk,nmk->nm", s, p) * inv
    q = np.cross(s, e1[None, :, :])
    v = np.einsum("nmk,nk->nm", q, Dr) * inv
    t = np.einsum("nmk,mk->nm", q, e2) * inv
    hit = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 0)
    return np.where(hit, t, np.nan)


class Raios:
    """raios contra a pele, com os triângulos separados em células de um parâmetro 2D do raio (para não testar todos)"""

    def __init__(self, T, key, cel):
        # T (m,3,3) triângulos; key(P) -> (k,2) parâmetro 2D de pontos; cel = tamanho da célula no parâmetro
        self.T = T
        self.key = key
        self.cel = cel
        K = key(T.reshape(-1, 3)).reshape(-1, 3, 2)
        lo = np.floor(K.min(1) / cel).astype(int)
        hi = np.floor(K.max(1) / cel).astype(int)
        self.bins = {}
        for i in range(len(T)):
            if (hi[i] - lo[i]).max() > 40:       # triângulo que dá a volta no parâmetro (costura): fica de fora
                continue
            for a in range(lo[i, 0], hi[i, 0] + 1):
                for b in range(lo[i, 1], hi[i, 1] + 1):
                    self.bins.setdefault((a, b), []).append(i)

    def cast(self, O, Dr, kq, mais_longe=True, filtro=None):
        """kq (n,2) parâmetro de cada raio; devolve a distância do acerto mais longe (ou mais perto), nan sem acerto.
        filtro(t) -> máscara dos acertos que valem"""
        out = np.full(len(O), np.nan)
        cell = np.floor(kq / self.cel).astype(int)
        order = {}
        for i, c in enumerate(map(tuple, cell)):
            order.setdefault(c, []).append(i)
        for c, idx in order.items():
            tri = set()
            for da in (-1, 0, 1):
                for db in (-1, 0, 1):
                    tri.update(self.bins.get((c[0] + da, c[1] + db), ()))
            if not tri:
                continue
            tri = np.fromiter(tri, int)
            idx = np.array(idx)
            T = self.T[tri]
            t = _mt(O[idx], Dr[idx], T[:, 0], T[:, 1], T[:, 2])
            if filtro is not None:
                with np.errstate(all="ignore"):
                    t = np.where(filtro(t), t, np.nan)
            with np.errstate(all="ignore"):
                r = np.nanmax(t, 1) if mais_longe else np.nanmin(t, 1)
            out[idx] = r
        return out


# ---------------------------------------------------------------- cabeça
class Cabeca:
    def __init__(self, D, kind):
        self.kind = kind
        V = np.array(D["V"], float).reshape(-1, 3)
        I = np.array(D["I"], int).reshape(-1, 3)
        wc = np.array(D["wc"], float)
        S = np.array(D["S"], int)
        UV = np.array(D["UV"], float).reshape(-1, 2)
        J = {k: np.array(v, float) for k, v in D["joints"].items()}
        self.J = J
        # a cabeça que conta. Masculino: a superfície da cabeça (o cabelo curto é uma touca, não chega no rosto).
        # Feminina: a casca da cabeça, como no masculino: a superfície da cabeça (rosto e o cabelo preso, que é a casca
        # do crânio) sem o cabelo com física (mechas da frente e rabo de cavalo, pelo peso dos ossos DZH*), mais a pele
        # do pescoço (superfície do corpo) até 2 cm acima do osso do pescoço (a cabeça do masculino acaba na emenda do
        # pescoço; sem os ombros, que as máscaras de rosto inteiro viam de cima), só o pedaço ligado ao rosto, e sem as
        # mechas presas soltas na frente da testa e das têmporas (cartões de cabelo a mais de 0,6 cm da casca, ver
        # _mechas_soltas): os acessórios ficam por baixo delas, que caem por cima (não empurram a armação nem a máscara)
        if kind == "f":
            img = np.asarray(Image.open(RAIZ + "/" + D["tex"].replace("res://", "")).convert("RGB"), np.float32) / 255
            h, w, _ = img.shape
            T = UV[I]
            cen = T.mean(1)
            amos = [cen] + [T[:, k] * 0.6 + cen * 0.4 for k in range(3)]
            cols = np.stack([img[np.clip((s[:, 1] % 1) * h, 0, h - 1).astype(int),
                                 np.clip((s[:, 0] % 1) * w, 0, w - 1).astype(int)] for s in amos])
            lum = np.median(cols, 0) @ np.array([0.3, 0.59, 0.11])
            sem_fis = (wc[I].max(1) < 0.02) & (V[I][:, :, 2].min(1) > J["Neck"][2] + 2.0)
            # só vale o pedaço ligado ao rosto (com o nariz)
            tri_ok = sem_fis & pedaco_do_nariz(V, I, sem_fis)
            self.lum_ok = lum[tri_ok]
        else:
            tri_ok = (S[I] == S.max()).all(1)
        # quadro do rosto: origem no meio dos olhos (ossos dos olhos, certos nos dois), x para a esquerda do personagem,
        # y para cima, z para a frente
        self.olhos = [J["Bip01_LEye"], J["Bip01_REye"]]
        ex = nz(self.olhos[0] - self.olhos[1])
        up = np.array([0.0, 0.0, 1.0])
        up = nz(up - ex * up.dot(ex))
        fw = np.cross(ex, up)
        assert fw[1] < 0, "a frente do personagem devia ser -Y"
        self.V = V
        self.I_ok = I[tri_ok]
        self._quadro((self.olhos[0] + self.olhos[1]) * 0.5, np.stack([ex, up, fw]))
        if kind == "f":
            solta = self._mechas_soltas()
            self.I_ok = self.I_ok[~solta]
            self.lum_ok = self.lum_ok[~solta]
            # só a pele (clara), para achar as orelhas: o cabelo em volta delas atrapalha os mapas dos lados
            self.I_pele = self.I_ok[self.lum_ok > 0.27]
            print("  %d triângulos de mechas soltas na frente da casca (ficam de fora)" % solta.sum())
            self._quadro(self.E0, self.R)
        # o meio do rosto é a crista do nariz (quase não muda)
        xs = np.arange(-2.0, 2.001, 0.05)
        dx = float(np.median([xs[np.argmax(self.frente(xs, np.full_like(xs, y)))] for y in np.arange(-1.5, 0.51, 0.25)]))
        if abs(dx) > 0.04:
            self._quadro(self.E0 + ex * dx, self.R)
        print("%s: %d triângulos de pele de %d, meio do rosto %+.2f cm, olhos %s" % (
            kind, len(self.TL), len(I), dx, [np.round(o, 2).tolist() for o in self.olhos_l]))

    def _quadro(self, E0, R):
        self.E0 = E0
        self.R = R                     # linhas: x, y, z do rosto
        self.VL = self.loc(self.V)
        self.TL = self.VL[self.I_ok]
        self.olhos_l = [self.loc(o) for o in self.olhos]
        self._mapas()

    def _mechas_soltas(self, folga=0.6):
        """feminina: cartões de cabelo preso soltos na frente da casca (testa dos lados e têmporas). Raio de um ponto no
        meio da cabeça até cada vértice: solto se algum vértice fica a mais de 'folga' cm além do primeiro acerto (a casca) nessa
        direção, é cabelo, fica na frente (z > -7) e fora do meio do rosto (|x| < 3,5 abaixo da sobrancelha: nariz,
        lábios e o canto de dentro dos olhos ficam); e o resto dos cartões escuros que estão em boa parte soltos"""
        T = self.TL
        Cc = np.array([0.0, 2.0, -8.0])
        RK = 6.0

        def chave(Q):
            v = Q - Cc
            return np.stack([np.arctan2(v[:, 0], v[:, 2]) * RK, np.arctan2(v[:, 1], np.hypot(v[:, 0], v[:, 2])) * RK], 1)
        C = T.mean(1)
        # vale o vértice mais de fora de cada triângulo (cartão de cabelo de lado para o raio: o meio fica perto da
        # casca e a ponta longe)
        Pv = T.reshape(-1, 3)
        d = Pv - Cc
        rr = np.linalg.norm(d, axis=1)
        r = Raios(T, chave, 1.0)
        Rin = r.cast(np.tile(Cc, (len(Pv), 1)), d / rr[:, None], chave(Pv), mais_longe=False, filtro=lambda t: t > 0.5)
        with np.errstate(invalid="ignore"):
            fora = np.nan_to_num(rr - Rin, nan=0.0).reshape(-1, 3).max(1) > folga
        # cabelo pela cor (escuro); os fios claros do cabelo só acima da testa (perto dos olhos e nas têmporas a pele
        # também fica um pouco além da casca nesses raios)
        cabelo = (self.lum_ok <= 0.27) | (C[:, 1] > 5.5)
        sol = fora & (C[:, 2] > -7.0) & ((np.abs(C[:, 0]) > 3.5) | (C[:, 1] > 1.2)) & cabelo
        # o cartão inteiro (pedaço da malha ligado pelos índices, escuro) sai quando ao menos 1/4 dele está solto: senão
        # sobra a raiz ou um pedaço da mecha no ar, que empurra a máscara (o resto do cartão cai por cima dela)
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        Iv = self.I_ok
        nv = int(Iv.max()) + 1
        ar = np.concatenate([Iv[:, [0, 1]], Iv[:, [1, 2]]])
        _, rot = connected_components(coo_matrix((np.ones(len(ar)), (ar[:, 0], ar[:, 1])), shape=(nv, nv)), directed=False)
        _, ilha = np.unique(rot[Iv[:, 0]], return_inverse=True)
        ordem = np.argsort(ilha, kind="stable")
        cortes = np.flatnonzero(np.diff(ilha[ordem])) + 1
        lum_ilha = np.array([np.median(g) for g in np.split(self.lum_ok[ordem], cortes)])
        parte = np.bincount(ilha, weights=sol.astype(float)) / np.bincount(ilha)
        return sol | ((parte[ilha] >= 0.25) & (lum_ilha[ilha] <= 0.27))

    def loc(self, P):
        return (np.asarray(P) - self.E0) @ self.R.T

    def mundo(self, P):
        return np.asarray(P) @ self.R + self.E0

    def vec_mundo(self, N):
        return np.asarray(N) @ self.R

    # ---- mapas da pele (quadro do rosto)
    def _mapas(self):
        st = self.ST = 0.1
        # frente: z da pele mais à frente em cada (x, y)
        xs = np.arange(-12.0, 12.0 + 1e-6, st)
        ys = np.arange(-18.0, 10.0 + 1e-6, st)
        X, Y = np.meshgrid(xs, ys, indexing="ij")
        P = np.stack([X.ravel(), Y.ravel()], 1)
        r = Raios(self.TL, lambda Q: Q[:, :2], 1.0)
        O = np.column_stack([P, np.full(len(P), 40.0)])
        t = r.cast(O, np.tile([0, 0, -1.0], (len(P), 1)), P, mais_longe=False)
        F = (40.0 - t).reshape(X.shape)
        self.F_buraco = ~np.isfinite(F)
        self.F = preenche(F)
        self.fx0, self.fy0 = xs[0], ys[0]
        # lados: x da pele da cabeça (sem a orelha) em cada (y, z), olhando de fora para dentro
        ys2 = np.arange(-16.0, 12.0 + 1e-6, st)
        zs2 = np.arange(-20.0, 6.0 + 1e-6, st)
        Y2, Z2 = np.meshgrid(ys2, zs2, indexing="ij")
        P2 = np.stack([Y2.ravel(), Z2.ravel()], 1)
        r2 = Raios(self.TL, lambda Q: Q[:, 1:], 1.0)
        self.L = {}
        self.Lfora = {}
        for lado in (1, -1):
            O = np.column_stack([np.full(len(P2), 40.0 * lado), P2])
            Dr = np.tile([-lado, 0, 0.0], (len(P2), 1))
            # a pele mais de dentro que ainda está do lado de fora da cabeça (|x| > 3): o couro e não a orelha
            tin = r2.cast(O, Dr, P2, mais_longe=True, filtro=lambda tt: (40.0 - tt) > 3.0)
            tout = r2.cast(O, Dr, P2, mais_longe=False)
            self.L[lado] = preenche((40.0 - tin).reshape(Y2.shape))
            self.Lfora[lado] = preenche((40.0 - tout).reshape(Y2.shape))
        self.ly0, self.lz0 = ys2[0], zs2[0]
        # feminina: mapas dos lados só com a pele, para as orelhas (o cabelo preso em volta parece orelha)
        self.Lp, self.Lpfora = self.L, self.Lfora
        if hasattr(self, "I_pele"):
            r3 = Raios(self.VL[self.I_pele], lambda Q: Q[:, 1:], 1.0)
            self.Lp, self.Lpfora = {}, {}
            for lado in (1, -1):
                O = np.column_stack([np.full(len(P2), 40.0 * lado), P2])
                Dr = np.tile([-lado, 0, 0.0], (len(P2), 1))
                tin = r3.cast(O, Dr, P2, mais_longe=True, filtro=lambda tt: (40.0 - tt) > 3.0)
                tout = r3.cast(O, Dr, P2, mais_longe=False)
                self.Lp[lado] = preenche((40.0 - tin).reshape(Y2.shape))
                self.Lpfora[lado] = preenche((40.0 - tout).reshape(Y2.shape))

    def cilindro(self):
        """mapa da pele em volta de um eixo de pé (x = 0, z = ZA) para as máscaras: raio da pele mais de fora em cada
        (ângulo, y); ângulo 0 = frente, positivo para a esquerda do personagem"""
        if hasattr(self, "C"):
            return
        ZA = self.ZA = -5.0
        self.ca0, self.cst_a = -math.pi, math.radians(1.0)
        self.cy0, self.cst_y = -20.0, 0.1
        angs = self.ca0 + np.arange(360) * self.cst_a
        # de y = -20 a 8 (acima disso vale a última linha: a testa do masculino já vira para trás); na feminina até 12:
        # o volume do cabelo preso acima da testa é mais largo que embaixo
        ys = self.cy0 + np.arange(281 if self.kind == "m" else 321) * self.cst_y
        A, Y = np.meshgrid(angs, ys, indexing="ij")
        O = np.stack([np.zeros(A.size), Y.ravel(), np.full(A.size, ZA)], 1)
        D = np.stack([np.sin(A.ravel()), np.zeros(A.size), np.cos(A.ravel())], 1)
        RK = 7.0
        r = Raios(self.TL, lambda Q: np.stack([np.arctan2(Q[:, 0], Q[:, 2] - ZA) * RK, Q[:, 1]], 1), 1.0)
        t = r.cast(O, D, np.stack([A.ravel() * RK, Y.ravel()], 1), mais_longe=True)
        C = t.reshape(A.shape)
        self.C_buraco = ~np.isfinite(C)
        self.C = preenche(C)
        if self.kind == "f":
            # feminina: cartões de cabelo de lado para os raios (e a beira da orelha) escapam dos raios; os vértices da
            # casca, o meio das arestas e o meio de cada triângulo também marcam o raio nas 4 células em volta (a
            # leitura bilinear no ponto não fica abaixo dele)
            T = self.TL
            Q = np.concatenate([T.reshape(-1, 3), (0.5 * (T + np.roll(T, 1, axis=1))).reshape(-1, 3), T.mean(1)])
            qr = np.hypot(Q[:, 0], Q[:, 2] - ZA)
            fa = (np.arctan2(Q[:, 0], Q[:, 2] - ZA) - self.ca0) / self.cst_a
            fy = (Q[:, 1] - self.cy0) / self.cst_y
            for da in (0, 1):
                for dy in (0, 1):
                    ia = (np.floor(fa).astype(int) + da) % len(angs)
                    iy = np.floor(fy).astype(int) + dy
                    ok = (iy >= 0) & (iy < len(ys))
                    np.maximum.at(self.C, (ia[ok], iy[ok]), qr[ok])

    def cil(self, a, y):
        """raio da pele no cilindro (bilinear)"""
        return bilinear(self.C, (np.asarray(a) - self.ca0) / self.cst_a, (np.asarray(y) - self.cy0) / self.cst_y)

    def ponto_cil(self, a, y, r):
        a = np.asarray(a, float)
        return np.stack([np.sin(a) * r, np.asarray(y, float) + 0 * a, self.ZA + np.cos(a) * r], -1)

    def frente(self, x, y):
        """z da frente da pele (bilinear)"""
        return bilinear(self.F, (np.asarray(x) - self.fx0) / self.ST, (np.asarray(y) - self.fy0) / self.ST)

    def lado(self, lado, y, z, orelha=False):
        """|x| da pele do lado (sem a orelha; orelha=True: com ela)"""
        M = (self.Lfora if orelha else self.L)[lado]
        return lado * bilinear(M, (np.asarray(y) - self.ly0) / self.ST, (np.asarray(z) - self.lz0) / self.ST)


def pedaco_do_nariz(V, I, ok):
    """triângulos (entre os ok) ligados, pelos vértices na mesma posição, ao triângulo mais à frente (ponta do nariz)"""
    key = np.round(V * 50).astype(np.int64)
    _, w = np.unique(key, axis=0, return_inverse=True)
    w = w.ravel()
    T = w[I]
    idx = np.where(ok)[0]
    par = np.arange(w.max() + 1)

    def find(a):
        r = a
        while par[r] != r:
            r = par[r]
        while par[a] != r:
            par[a], a = r, par[a]
        return r
    for t in idx:
        a, b, c = T[t]
        ra, rb, rc = find(a), find(b), find(c)
        if ra != rb:
            par[rb] = ra
        ra = find(ra)
        if ra != rc:
            par[rc] = ra
    cen = V[I].mean(1)
    rosto = idx[(cen[idx, 2] > 148.0) & (cen[idx, 2] < 165.0)]        # sem o peito (que fica mais à frente que o nariz)
    nariz = rosto[np.argmin(cen[rosto, 1])]
    rn = find(T[nariz, 0])
    out = np.zeros(len(I), bool)
    for t in idx:
        out[t] = find(T[t, 0]) == rn
    print("  pele ligada ao nariz: %d de %d triângulos" % (out.sum(), ok.sum()))
    return out


def preenche(M, it=400):
    """buracos (nan) recebem a média dos vizinhos, de fora para dentro"""
    M = M.copy()
    ok = np.isfinite(M)
    if ok.all():
        return M
    for _ in range(it):
        if ok.all():
            break
        P = np.pad(np.where(ok, M, 0.0), 1)
        W = np.pad(ok.astype(float), 1)
        s = P[:-2, 1:-1] + P[2:, 1:-1] + P[1:-1, :-2] + P[1:-1, 2:]
        w = W[:-2, 1:-1] + W[2:, 1:-1] + W[1:-1, :-2] + W[1:-1, 2:]
        novo = (~ok) & (w > 0)
        M[novo] = s[novo] / w[novo]
        ok = ok | novo
    M[~ok] = np.nanmean(M) if ok.any() else 0.0
    return M


def bilinear(M, i, j):
    i = np.clip(np.asarray(i, float), 0, M.shape[0] - 1.001)
    j = np.clip(np.asarray(j, float), 0, M.shape[1] - 1.001)
    i0 = np.floor(i).astype(int)
    j0 = np.floor(j).astype(int)
    fi = i - i0
    fj = j - j0
    return (M[i0, j0] * (1 - fi) * (1 - fj) + M[i0 + 1, j0] * fi * (1 - fj) + M[i0, j0 + 1] * (1 - fi) * fj
            + M[i0 + 1, j0 + 1] * fi * fj)


# ---------------------------------------------------------------- malha
class Malha:
    """superfície em construção (quadro do rosto): posição, normal, UV, triângulos no sentido anti-horário visto de fora"""

    def __init__(self):
        self.V, self.N, self.UV, self.UV2, self.I = [], [], [], [], []
        self.n = 0
        self.tem_uv2 = False

    def add(self, V, N, UV, I, UV2=None):
        V = np.asarray(V, float).reshape(-1, 3)
        self.V.append(V)
        self.N.append(nz(np.asarray(N, float).reshape(-1, 3)))
        self.UV.append(np.zeros((len(V), 2)) if UV is None else np.asarray(UV, float).reshape(-1, 2))
        self.UV2.append(np.zeros((len(V), 2)) if UV2 is None else np.asarray(UV2, float).reshape(-1, 2))
        self.tem_uv2 |= UV2 is not None
        self.I.append(np.asarray(I, int).reshape(-1, 3) + self.n)
        self.n += len(V)

    def arrays(self):
        if not self.V:
            return np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 2)), np.zeros((0, 3), int)
        return np.concatenate(self.V), np.concatenate(self.N), np.concatenate(self.UV), np.concatenate(self.I)

    def uv2(self):
        return np.concatenate(self.UV2) if self.tem_uv2 else None


def orienta(V, N, I):
    """vira os triângulos que ficaram com a frente para dentro (pela normal dos vértices)"""
    a, b, c = V[I[:, 0]], V[I[:, 1]], V[I[:, 2]]
    fn = np.cross(b - a, c - a)
    vn = N[I[:, 0]] + N[I[:, 1]] + N[I[:, 2]]
    vira = np.einsum("ij,ij->i", fn, vn) < 0
    I = I.copy()
    I[vira] = I[vira][:, [0, 2, 1]]
    return I


def grade(P, NN, UV, fecha_u, fecha_v=False):
    """P (nu, nv, 3) -> triângulos da grade (fecha_u: a primeira coluna volta no fim)"""
    nu, nv = P.shape[:2]
    idx = np.arange(nu * nv).reshape(nu, nv)
    if fecha_u:
        idx = np.vstack([idx, idx[:1]])
    if fecha_v:
        idx = np.hstack([idx, idx[:, :1]])
    a = idx[:-1, :-1].ravel()
    b = idx[1:, :-1].ravel()
    c = idx[1:, 1:].ravel()
    d = idx[:-1, 1:].ravel()
    I = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
    return P.reshape(-1, 3), NN.reshape(-1, 3), UV.reshape(-1, 2), I


def varre(path, ref, perfil, fechado, esc=None):
    """arrasta o perfil (k,2: b para fora, n para a frente; fechado) pelo caminho (m,3).
    ref (m,3): direção da "frente" em cada ponto (vira n). Normais do perfil suaves. esc (m,): escala do b em cada ponto"""
    path = np.asarray(path, float)
    m = len(path)
    if fechado:
        T = nz(np.roll(path, -1, 0) - np.roll(path, 1, 0))
    else:
        T = nz(np.gradient(path, axis=0))
    Nn = nz(ref - T * np.einsum("ij,ij->i", ref, T)[:, None])
    B = np.cross(T, Nn)
    pf = np.asarray(perfil, float)
    k = len(pf)
    # normal 2D do perfil (para fora do polígono do perfil, que é anti-horário em (b, n))
    e = np.roll(pf, -1, 0) - pf
    en = nz(np.stack([e[:, 1], -e[:, 0]], 1))
    pn = nz(en + np.roll(en, 1, 0))
    pb = pf[None, :, 0:1] if esc is None else pf[None, :, 0:1] * np.asarray(esc, float)[:, None, None]
    P = path[:, None, :] + B[:, None, :] * pb + Nn[:, None, :] * pf[None, :, 1:2]
    NN = B[:, None, :] * pn[None, :, 0:1] + Nn[:, None, :] * pn[None, :, 1:2]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    U = np.repeat(s[:, None], k, 1)
    W = np.repeat((np.arange(k) / k)[None, :], m, 0)
    V, N, UV, I = grade(P, NN, np.stack([U, W], -1), fechado, True)
    return V, N, UV, orienta(V, N, I)


def tampa(path, ref, perfil, fim):
    """fecha a ponta de um varre aberto (fim: 0 começo, -1 fim) com um leque, no mesmo quadro do varre"""
    path = np.asarray(path, float)
    T = nz(np.gradient(path, axis=0))
    i = 0 if fim == 0 else len(path) - 1
    t = T[i]
    Nn = nz(ref[i] - t * ref[i].dot(t))
    B = np.cross(t, Nn)
    pf = np.asarray(perfil, float)
    P = path[i] + B[None, :] * pf[:, 0:1] + Nn[None, :] * pf[:, 1:2]
    V = np.vstack([path[i][None], P])
    N = np.tile(-t if fim == 0 else t, (len(V), 1))
    k = len(pf)
    I = np.array([[0, 1 + a, 1 + (a + 1) % k] for a in range(k)])
    return V, N, None, orienta(V, N, I)


def retangulo(w, h, r=0.0, nseg=3):
    """perfil retangular (b de -w/2 a w/2, n de -h/2 a h/2) com cantos arredondados de raio r, anti-horário"""
    if r <= 1e-6:
        return np.array([[w / 2, -h / 2], [w / 2, h / 2], [-w / 2, h / 2], [-w / 2, -h / 2]])
    pts = []
    for cx, cy, a0 in ((w / 2 - r, -h / 2 + r, -90), (w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90),
                       (-w / 2 + r, -h / 2 + r, 180)):
        for t in np.linspace(a0, a0 + 90, nseg + 1):
            pts.append([cx + r * math.cos(math.radians(t)), cy + r * math.sin(math.radians(t))])
    return np.array(pts)


def circulo(r, n=10, c=(0.0, 0.0)):
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    return np.stack([c[0] + r * np.cos(a), c[1] + r * np.sin(a)], 1)


# ---------------------------------------------------------------- óculos
def reamostra(P, n):
    """n pontos à mesma distância no contorno fechado P"""
    Q = np.vstack([P, P[:1]])
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
    t = np.linspace(0, d[-1], n, endpoint=False)
    return np.stack([np.interp(t, d, Q[:, 0]), np.interp(t, d, Q[:, 1])], 1)


def canto_redondo(P, r, nseg=7):
    """polígono convexo anti-horário com os cantos arredondados de raio r"""
    out = []
    n = len(P)
    for i in range(n):
        a, b, c = P[i - 1], P[i], P[(i + 1) % n]
        e1 = (b - a) / np.linalg.norm(b - a)
        e2 = (c - b) / np.linalg.norm(c - b)
        n1 = np.array([e1[1], -e1[0]])
        n2 = np.array([e2[1], -e2[0]])
        bis = (n1 + n2) / np.linalg.norm(n1 + n2)
        ctr = b - bis * r / bis.dot(n1)
        a1 = math.atan2(n1[1], n1[0])
        a2 = math.atan2(n2[1], n2[0])
        if a2 < a1:
            a2 += 2 * math.pi
        for t in np.linspace(a1, a2, nseg):
            out.append(ctr + r * np.array([math.cos(t), math.sin(t)]))
    return np.array(out)


def contorno(forma, w, h, n=96, nariz=0.22, gato=0.0, raio=0.45):
    """aro de uma lente do lado esquerdo do personagem (+x para a têmpora), anti-horário visto de frente, centro (0, 0),
    largura w e altura h. nariz: quanto o canto de baixo do lado do nariz recolhe; gato: quanto o canto de cima de fora
    sobe (óculos de gatinho)"""
    t = np.linspace(0, 2 * math.pi, 400, endpoint=False)
    c, s_ = np.cos(t), np.sin(t)
    if forma == "gatinho":
        return contorno_gatinho(w, h, n, nariz, gato or 0.42)
    if forma in ("hexagono", "octogono"):
        # polígono com os cantos arredondados (raio em cm), em cima e embaixo retos
        a = np.radians(np.arange(0, 360, 60) if forma == "hexagono" else np.arange(22.5, 360, 45))
        Q = np.stack([np.cos(a), np.sin(a)], 1)
        Q = (Q - (Q.max(0) + Q.min(0)) / 2) / (Q.max(0) - Q.min(0)) * np.array([w, h])
        P = canto_redondo(Q, raio)
    elif forma == "aviador":
        # gota: em cima quase reto (superelipse alta), embaixo bem redondo
        ex = np.where(s_ > 0, 4.2, 2.1)
        P = np.stack([np.sign(c) * np.abs(c) ** (2 / ex), np.sign(s_) * np.abs(s_) ** (2 / ex)], 1)
    else:
        ex = {"redondo": 2.0, "oval": 2.4, "quadrado": 4.2, "festa": 3.0}[forma]
        P = np.stack([np.sign(c) * np.abs(c) ** (2 / ex), np.sign(s_) * np.abs(s_) ** (2 / ex)], 1)
    P = P - (P.max(0) + P.min(0)) / 2
    P = P / (P.max(0) - P.min(0)) * np.array([w, h])
    x, y = P[:, 0], P[:, 1]
    k = np.clip(-x / (w / 2), 0, 1) * np.clip(-y / (h / 2), 0, 1)
    x = x + k ** 1.2 * w * nariz
    if gato:
        y = y + gato * h * np.clip(x / (w / 2), 0, 1) ** 2.5 * np.clip(y / (h / 2) + 0.3, 0, 1)
    if forma == "aviador":
        x = x + 0.1 * w * np.clip(-y / (h / 2), 0, 1) ** 2            # o fundo da gota vai para a têmpora
        y = y - 0.07 * h * np.clip(x / (w / 2), 0, 1) * (y > 0)       # o topo desce um pouco para fora
    return reamostra(np.stack([x, y], 1), n)


def contorno_gatinho(w, h, n, nariz, puxa, inclina=14.0):
    """olho de gato: amêndoa (em cima mais reta, embaixo redonda) com o canto de cima de fora puxado para fora e para
    cima em curva (a asa) e a lente toda subindo para fora"""
    t = np.linspace(0, 2 * math.pi, 400, endpoint=False)
    c, s_ = np.cos(t), np.sin(t)
    ex = np.where(s_ > 0, 3.2, 2.2)
    P = np.stack([np.sign(c) * np.abs(c) ** (2 / ex), np.sign(s_) * np.abs(s_) ** (2 / ex)], 1)
    P = P - (P.max(0) + P.min(0)) / 2
    P = P / (P.max(0) - P.min(0)) * np.array([w, h])
    x, y = P[:, 0], P[:, 1]
    k = np.clip(-x / (w / 2), 0, 1) * np.clip(-y / (h / 2), 0, 1)
    x = x + k ** 1.2 * w * nariz
    u = np.clip(x / (w / 2), 0, 1)
    v = np.clip(y / (h / 2) + 0.35, 0, 1.35) / 1.35
    k2 = u ** 2.2 * v ** 1.6
    x = x + 0.14 * w * k2
    y = y + puxa * h * k2
    y = y + math.tan(math.radians(inclina)) * x * 0.6
    P = np.stack([x, y], 1)
    P = P - np.array([(P[:, 0].max() + P[:, 0].min()) / 2, (P[:, 1].max() + P[:, 1].min()) / 2])
    return reamostra(P, n)


class Arco:
    """superfície da frente da armação: curvada para trás nos lados e inclinada (a parte de baixo mais perto do rosto)"""

    def __init__(self, z0, curva, xw, incl, yc):
        self.z0, self.curva, self.xw, self.tg, self.yc = z0, curva, xw, math.tan(math.radians(incl)), yc

    def z(self, x, y):
        x = np.asarray(x, float)
        return self.z0 - self.curva * (x / self.xw) ** 2 + (np.asarray(y, float) - self.yc) * self.tg

    def p(self, x, y):
        x = np.asarray(x, float)
        y = np.asarray(y, float)
        return np.stack([x, y, self.z(x, y)], -1)

    def n(self, x, y):
        x = np.asarray(x, float)
        dzdx = -2 * self.curva * x / self.xw ** 2
        dzdy = np.full_like(x, self.tg)
        return nz(np.stack([-dzdx, -dzdy, np.ones_like(x)], -1))


def lente(arco, C2, cx, cy, sag, an=5):
    """lente: anéis do centro (cx, cy) até o contorno C2 (pontos absolutos em x, y), abaulada para a frente"""
    k = len(C2)
    rs = np.linspace(0.0, 1.0, an + 1)[1:]
    P, NN, UV = [], [], []
    x0, x1 = C2[:, 0].min(), C2[:, 0].max()
    y0, y1 = C2[:, 1].min(), C2[:, 1].max()
    for r in rs:
        q = np.array([cx, cy]) + (C2 - np.array([cx, cy])) * r
        pp = arco.p(q[:, 0], q[:, 1])
        nn = arco.n(q[:, 0], q[:, 1])
        pp = pp + nn * sag * (1 - r * r)
        rad = nz(np.column_stack([q - np.array([cx, cy]), np.zeros(k)]))
        nn = nz(nn + rad * 2 * sag * r / max(x1 - x0, 1e-3) * 2)
        P.append(pp)
        NN.append(nn)
        UV.append(np.stack([(q[:, 0] - x0) / (x1 - x0), (y1 - q[:, 1]) / (y1 - y0)], 1))
    P = np.array(P)
    NN = np.array(NN)
    UV = np.array(UV)
    V, N, U, I = grade(P, NN, UV, False, True)
    c = arco.p(cx, cy) + arco.n(np.array(cx), np.array(cy)) * sag
    cn = arco.n(np.array(cx), np.array(cy))
    V = np.vstack([V, c[None]])
    N = np.vstack([N, cn[None]])
    U = np.vstack([U, [[(cx - x0) / (x1 - x0), (y1 - cy) / (y1 - y0)]]])
    ic = len(V) - 1
    fan = np.array([[ic, a, (a + 1) % k] for a in range(k)])
    I = np.vstack([I, fan])
    return V, N, U, orienta(V, N, I)


def oculos(cab, M):
    """monta um modelo de óculos (dicionário M) no rosto da cabeça cab; devolve {superfície: Malha}.
    Encaixe: a ponte apoia no nariz; o lado do nariz de cada aro abre para fora no formato do nariz deste personagem; se
    ainda encostar em algum lugar (sobrancelha, maçã do rosto), a armação inteira vai para a frente"""
    if M["forma"] == "escudo":
        return oculos_escudo(cab, M, Arco(0.0, M.get("curva", 1.5), M["w"], M.get("incl", 6.0), M.get("yc", 0.0)),
                             {"armacao": Malha(), "lente": Malha()})
    w, h = M["w"], M["h"]
    ponte = M["ponte"]
    cx = ponte / 2 + w / 2
    yc = M.get("yc", -0.15)
    metal = M.get("metal", False)
    aro = M["aro"]
    prof = M["prof"]
    sup = {"armacao": Malha(), "lente": Malha()}
    if metal or M.get("ponteira"):
        sup["ponteira"] = Malha()
    xw = cx + w / 2 + aro
    arco = Arco(0.0, M.get("curva", 0.5), xw, M.get("incl", 8.0), yc)
    C0 = contorno(M["forma"], w, h, n=M.get("n", 52), nariz=M.get("nariz", 0.08), gato=M.get("gato", 0.0),
                  raio=M.get("raio", 0.45))
    if metal:
        perfil = circulo(aro / 2, 6, (aro * 0.25, 0.0))
        ext, tras = aro * 0.75, aro / 2
    else:
        perfil = retangulo(aro, prof, M.get("raio_aro", 0.09), 1) + np.array([aro / 2 - 0.08, 0.0])
        ext, tras = aro - 0.08, prof / 2
    clr = M.get("folga", 0.25)
    clr_nariz = M.get("folga_nariz", 0.12)
    baixo = M.get("aro_baixo", 1.0)            # o aro afina embaixo (acetato)

    def folga(nome, V):
        if nome == "lente":
            d = np.min([np.hypot(V[:, 0] - o[0], V[:, 1] - o[1]) for o in cab.olhos_l], 0)
            return 0.3 + 0.45 * np.clip(1 - d / 2.0, 0, 1)          # longe dos cílios
        # perto do nariz (ponte e lado de dentro dos aros) a armação encosta
        return clr_nariz + (clr - clr_nariz) * ss(1.4, 2.4, np.abs(V[:, 0]))

    def monta(C):
        lentes = []
        for lado in (1, -1):
            C2 = np.column_stack([lado * (cx + C[:, 0]), yc + C[:, 1]])
            lentes.append(C2 if lado > 0 else C2[::-1])
        esc = 1 - (1 - baixo) * np.clip(-C[:, 1] / (h / 2), 0, 1) ** 1.2
        partes = []
        for lado, C2 in zip((1, -1), lentes):
            path = arco.p(C2[:, 0], C2[:, 1])
            ref = arco.n(C2[:, 0], C2[:, 1])
            partes.append(("armacao", "aro") + varre(path, ref, perfil, True, esc if lado > 0 else esc[::-1]))
            partes.append(("lente", "lente") + lente(arco, C2, lado * cx, yc, M.get("sag", 0.12), 3))
        for pp, perf, nome in ponte_pts(M, lentes, arco, cx, yc, w, h):
            ref = arco.n(pp[:, 0], pp[:, 1])
            partes.append((nome, "ponte") + varre(pp, ref, perf, False))
            for fim in (0, -1):
                partes.append((nome, "ponte") + tampa(pp, ref, perf, fim))
        return lentes, partes

    def falta(partes, so=None):
        pior = (-1e9, None, None)
        for nome, tipo, V, N, U, I in partes:
            if so and tipo != so:
                continue
            need = cab.frente(V[:, 0], V[:, 1]) + folga(nome, V) - V[:, 2]
            k = int(np.argmax(need))
            if need[k] > pior[0]:
                pior = (float(need[k]), tipo, np.round(V[k], 2).tolist())
        return pior

    # 1) a ponte apoiada no nariz; 2) o lado do nariz dos aros abre até ter folga; 3) o resto empurra para a frente
    arco.z0 = 0.0
    arco.z0 = falta(monta(C0)[1], "ponte")[0]
    C = C0
    for _ in range(6):
        d = recorte_nariz(cab, arco, C0, cx, yc, ext, tras, clr_nariz + 0.04, M.get("recorte_max", 1.1),
                             M.get("recorte_y", 0.3) * h / 2)
        C = reamostra(C0 + np.column_stack([d, np.zeros(len(d))]), len(C0))
        lentes, partes = monta(C)
        dz, tipo, onde = falta(partes)
        if DEBUG > 1:
            print("      z0 %.2f  d.max %.2f  falta %.3f (%s em %s)" % (arco.z0, d.max(), dz, tipo, onde),
                  " ".join("%s:%.3f" % (t, falta(partes, t)[0]) for t in ("ponte", "aro", "lente")))
        arco.z0 += dz
        if abs(dz) < 0.005:
            break
    lentes, partes = monta(C)
    if DEBUG:
        dz, tipo, onde = falta(partes)
        ol = cab.olhos_l[0]
        print("   %s: frente da armação z0=%.2f (encosta: %s em %s), lente %.2f cm na frente do olho, nariz abriu %.2f cm" % (
            M["forma"], arco.z0, tipo, onde, float(arco.z(ol[0], ol[1]) - cab.frente(ol[0], ol[1])), float(d.max())))
    for nome, tipo, V, N, U, I in partes:
        sup[nome].add(V, N, U, I)
    # plaquetas do nariz (armação de metal) e hastes
    if metal:
        plaquetas(cab, M, arco, lentes, sup, cx, yc, w, h)
    for lado, C2 in zip((1, -1), lentes):
        haste(cab, M, arco, C2, lado, sup, yc, h, aro, prof)
    if M.get("strass"):
        # pedrinhas na ponta da asa de cada aro (o canto de cima de fora), na frente da armação
        sup["strass"] = Malha()
        for lado, C2 in zip((1, -1), lentes):
            k = int(np.argmax(lado * C2[:, 0] * 0.8 + C2[:, 1]))
            for j, (dk, r) in enumerate(((-5, 0.11), (-2, 0.14), (1, 0.17))):
                q = C2[(k + dk * lado) % len(C2)]
                cq = np.array([q[0] + lado * aro * 0.35, q[1] + aro * 0.15])
                pp = arco.p(cq[0], cq[1]) + arco.n(np.array(cq[0]), np.array(cq[1])) * (prof * 0.5 + r * 0.55)
                nn = arco.n(np.array(cq[0]), np.array(cq[1]))
                ex_ = nz(np.cross([0.0, 1.0, 0.0], nn)) * r
                ey_ = nz(np.cross(nn, ex_)) * r
                sup["strass"].add(*elipsoide(pp, ex_, ey_, nn * r * 0.6, 8, 6))
    return sup


def recorte_nariz(cab, arco, C0, cx, yc, ext, tras, clr, dmax, ymax, ns=7):
    """quanto (em |x|) cada ponto do contorno C0 (lente esquerda, relativo ao centro dela) precisa ir para fora para o
    aro (que avança ext para fora da lente e tem as costas 'tras' atrás da superfície do arco) ficar com folga clr do
    nariz. Vale o pior dos dois lados (os óculos ficam simétricos); o deslocamento é suave pelo contorno"""
    n = len(C0)
    T = np.roll(C0, -1, 0) - np.roll(C0, 1, 0)
    B = nz(np.column_stack([T[:, 1], -T[:, 0]]))          # para fora da lente (contorno anti-horário)
    s = np.linspace(0.0, 1.0, ns)
    ds = np.linspace(0.0, dmax, int(round(dmax / 0.02)) + 1)
    need = np.zeros(n)
    for i in np.where((C0[:, 0] < 0) & (C0[:, 1] < ymax))[0]:       # só a parte de baixo do lado do nariz
        X = (cx + C0[i, 0] + B[i, 0] * ext * s)[None, :] + ds[:, None]
        Y = np.broadcast_to((yc + C0[i, 1] + B[i, 1] * ext * s)[None, :], X.shape)
        v = np.full(len(ds), -1e9)
        for lado in (1, -1):
            xx = lado * X
            v = np.maximum(v, (cab.frente(xx, Y) + clr - (arco.z(xx, Y) - tras)).max(1))
        if v[0] <= 0:
            continue
        ok = np.where(v <= 0)[0]
        # se não resolve só abrindo para o lado (sobrancelha, bochecha), abre o quanto ajuda e o empurrão faz o resto
        need[i] = ds[ok[0]] if len(ok) else ds[int(np.argmin(v + 0.3 * ds))]
    d = need.copy()
    for _ in range(12):
        d = np.maximum(need, 0.5 * d + 0.25 * (np.roll(d, 1) + np.roll(d, -1)))
    return d


def ponte_pts(M, lentes, arco, cx, yc, w, h):
    """caminhos da ponte (lista de (pontos, perfil, superfície))"""
    out = []
    metal = M.get("metal", False)
    aro = M["aro"]
    prof = M["prof"]
    L, R = lentes
    tipo = M.get("ponte_tipo", "barra")

    def ponto_nariz(C2, alto):
        # ponto do contorno do lado do nariz exatamente na altura relativa alto (-1 embaixo .. 1 em cima)
        lado = 1 if C2[:, 0].mean() > 0 else -1
        yy = yc + alto * h / 2
        a, b = C2, np.roll(C2, -1, 0)
        cruza = (a[:, 1] - yy) * (b[:, 1] - yy) <= 0
        t = np.clip((yy - a[cruza, 1]) / np.where(np.abs(b[cruza, 1] - a[cruza, 1]) < 1e-9, 1e-9, b[cruza, 1] - a[cruza, 1]), 0, 1)
        xs = a[cruza, 0] + (b[cruza, 0] - a[cruza, 0]) * t
        return np.array([xs[np.argmin(lado * xs)], yy])

    if tipo in ("barra", "duplo"):
        # acetato: peça grossa que liga os aros por cima do nariz, um pouco arqueada
        a = ponto_nariz(L, M.get("ponte_alt", 0.35))
        b = ponto_nariz(R, M.get("ponte_alt", 0.35))
        xs = np.linspace(b[0] + (aro * 0.4 if not metal else 0), a[0] - (aro * 0.4 if not metal else 0), 13)
        bx = (a[0] - b[0]) / 2
        yy = (a[1] + b[1]) / 2 + M.get("arqueia", 0.18) * (1 - (xs / bx) ** 2)
        pp = arco.p(xs, yy)
        if metal:
            perf = circulo(aro / 2, 6)
        else:
            perf = retangulo(M.get("ponte_h", 0.55), prof, 0.12, 1)
        out.append((pp, perf, "armacao"))
    if tipo in ("buraco", "duplo"):
        # metal: arame em arco (buraco de fechadura) entre os aros, mais alto no meio
        a = ponto_nariz(L, 0.15)
        b = ponto_nariz(R, 0.15)
        t = np.linspace(0, 1, 15)
        xs = b[0] + (a[0] - b[0]) * t
        yy = (a[1] + b[1]) / 2 + M.get("arqueia", 0.45) * np.sin(math.pi * t)
        pp = arco.p(xs, yy)
        out.append((pp, circulo(aro / 2, 6), "armacao"))
    if tipo == "duplo":
        # barra de cima reta, de um canto de cima ao outro (por cima das lentes)
        top = yc + h / 2 + aro * 0.6
        a = L[np.argmin(np.abs(L[:, 1] - (top - aro)) + 0.3 * np.abs(L[:, 0] - (L[:, 0].min() + w * 0.18)))]
        b = R[np.argmin(np.abs(R[:, 1] - (top - aro)) + 0.3 * np.abs(R[:, 0] - (R[:, 0].max() - w * 0.18)))]
        xs = np.linspace(b[0], a[0], 14)
        pp = arco.p(xs, np.full_like(xs, top))
        out.append((pp, circulo(aro / 2, 6), "armacao"))
    return out


def plaquetas(cab, M, arco, lentes, sup, cx, yc, w, h):
    """plaquetas de silicone no nariz presas por um arame no aro"""
    for lado, C2 in zip((1, -1), lentes):
        yp = yc - h * 0.18
        # do meio para fora até achar o lado do nariz um pouco atrás do aro
        xs = np.linspace(0.3, 2.5, 120) * lado
        zf = cab.frente(xs, np.full_like(xs, yp))
        zaro = arco.z(lado * 1.2, yp) - 0.25
        i = np.argmax(zf < zaro) if (zf < zaro).any() else len(xs) - 1
        x_p = xs[i]
        nrm = nz(np.array([lado * 1.0, 0.0, 0.55]))           # a plaqueta encosta de lado no nariz
        c = np.array([x_p, yp, cab.frente(x_p, yp)]) + nrm * 0.18
        # plaqueta: disco oval achatado
        u = nz(np.cross(nrm, [0, 1.0, 0]))
        v = nz(np.cross(u, nrm))
        kq = 8
        a = np.linspace(0, 2 * math.pi, kq, endpoint=False)
        ring = c + np.outer(np.cos(a) * 0.32, u) + np.outer(np.sin(a) * 0.5, v)
        frente = np.vstack([c + nrm * 0.06, ring + nrm * 0.03])
        tras = np.vstack([c - nrm * 0.06, ring - nrm * 0.03])
        Vv = np.vstack([frente, tras])
        Nn = np.vstack([np.tile(nrm, (kq + 1, 1)), np.tile(-nrm, (kq + 1, 1))])
        I = ([[0, 1 + k, 1 + (k + 1) % kq] for k in range(kq)]
             + [[kq + 1, kq + 2 + (k + 1) % kq, kq + 2 + k] for k in range(kq)])
        I = orienta(Vv, Nn, np.array(I))
        sup["ponteira"].add(Vv, Nn, None, I)
        # arame da plaqueta até o aro (lado do nariz, um pouco acima)
        nar = C2[np.argmin(lado * C2[:, 0] + 3 * np.abs(C2[:, 1] - (yc + h * 0.05)))]
        q = arco.p(nar[0], nar[1]) - arco.n(np.array(nar[0]), np.array(nar[1])) * 0.05
        t = np.linspace(0, 1, 7)[:, None]
        mid = (c + q) / 2 + np.array([0, 0, 0.25])
        pp = (1 - t) ** 2 * (c + nrm * 0.02) + 2 * (1 - t) * t * mid + t ** 2 * q
        ref = np.tile([0, 0, 1.0], (len(pp), 1))
        sup["armacao"].add(*varre(pp, ref, circulo(0.045, 4), False))


def orelha(cab, lado):
    """raiz da orelha (z da frente, z da dobra de trás, y de cima) pela parte da pele que sai do lado da cabeça"""
    D = cab.Lpfora[lado] - cab.Lp[lado]
    if cab.kind == "f":
        # só a pele (cab.Lp); cabeça simétrica, mas o cabelo cobre partes diferentes de cada orelha: vale a pele dos
        # dois lados
        D = np.maximum(D, cab.Lpfora[-lado] - cab.Lp[-lado])
    ys = cab.ly0 + np.arange(D.shape[0]) * cab.ST
    zs = cab.lz0 + np.arange(D.shape[1]) * cab.ST
    Y, Z = np.meshgrid(ys, zs, indexing="ij")
    m = (D > 0.45) & (Y > -8) & (Y < 5) & (Z > -15) & (Z < -3)
    if m.sum() < 30:
        return None
    zf = np.percentile(Z[m], 92)
    zb = np.percentile(Z[m], 8)
    yt = np.percentile(Y[m], 95)
    return zf, zb, yt


def haste(cab, M, arco, C2, lado, sup, yc, h, aro, prof):
    """dobradiça + haste do lado (lado 1 esquerdo): segue o lado da cabeça com folga e desce atrás da orelha"""
    metal = M.get("metal", False)
    # ponto de fora do aro, um pouco acima do meio
    i = np.argmax(lado * C2[:, 0] - 2.0 * np.abs(C2[:, 1] - (yc + h * M.get("dobra_alt", 0.28))))
    q = C2[i]
    p0 = arco.p(q[0], q[1])
    n0 = arco.n(np.array(q[0]), np.array(q[1]))
    fora = nz(np.array([lado, 0.0, 0.0]) - n0 * lado * n0[0])
    p_dob = p0 + fora * (aro * 0.75) - n0 * (prof * 0.3)
    t_l = M.get("haste_w", 0.28)          # espessura (para o lado)
    t_h = M.get("haste_h", 0.55)          # altura
    # orelha
    o = orelha(cab, lado)
    if o is None:
        zf, zb, yt = -7.6, -9.6, 1.4
    else:
        zf, zb, yt = o
    z_dobra = zf - 0.5 * (zf - zb)
    y_raiz = min(yt - 0.7, p_dob[1] + 0.4)
    folga = M.get("folga_haste", 0.18) + t_l / 2
    # caminho reto da dobradiça até em cima da orelha, empurrado para fora onde a cabeça é mais larga
    n = 22
    zz = np.linspace(p_dob[2] - 0.15, z_dobra, n)
    tt = (p_dob[2] - zz) / (p_dob[2] - z_dobra)
    yy = p_dob[1] + (y_raiz - p_dob[1]) * tt
    xl = lado * cab.lado(lado, yy, zz) + folga
    x_alvo = lado * cab.lado(lado, y_raiz, z_dobra) + folga
    xr = abs(p_dob[0]) + (x_alvo - abs(p_dob[0])) * tt
    xx = np.maximum(xr, xl)
    # alisa (sem dobras bruscas) e garante que continua por fora
    for _ in range(6):
        xx[1:-1] = np.maximum(0.5 * xx[1:-1] + 0.25 * (xx[:-2] + xx[2:]), xl[1:-1])
    pts = np.stack([lado * xx, yy, zz], 1)
    # ponta que desce atrás da orelha
    R_e = M.get("raio_ponta", 1.7)
    ph = np.radians(np.linspace(0, M.get("ang_ponta", 105), 11))[1:]
    zc, ycn = z_dobra, y_raiz - R_e
    zt = zc - R_e * np.sin(ph) * 0.85
    yt2 = ycn + R_e * np.cos(ph)
    xt = lado * cab.lado(lado, yt2, zt) + folga
    xt = np.maximum(xt, xx[-1] - 0.4)
    for _ in range(4):
        xt[1:-1] = 0.5 * xt[1:-1] + 0.25 * (xt[:-2] + xt[2:])
    ponta = np.stack([lado * xt, yt2, zt], 1)
    caminho = np.vstack([p_dob[None], pts, ponta])
    ref = np.tile([lado, 0.0, 0.0], (len(caminho), 1))    # "frente" do perfil da haste: para fora
    # a espessura afina para a ponta
    if metal:
        perf = circulo(M.get("haste_r", 0.075), 5)
        V, N, U, I = varre(caminho[: n + 1], ref[: n + 1], perf, False)
        sup["armacao"].add(V, N, U, I)
        # ponteira de plástico (mais grossa) na parte que desce atrás da orelha
        pc = np.vstack([caminho[n - 4: n + 1], ponta])
        rc = np.tile([lado, 0.0, 0.0], (len(pc), 1))
        perf2 = retangulo(0.2, 0.3, 0.09, 1)
        sup["ponteira"].add(*varre(pc, rc, perf2, False))
        for fim in (0, -1):
            sup["ponteira"].add(*tampa(pc, rc, perf2, fim))
        # dobradiça: bloquinho do aro até a haste
        pdb = np.array([p0 + fora * aro * 0.3, p_dob + np.array([0, 0, -0.15])])
        pdb = np.vstack([pdb[0], (pdb[0] + pdb[1]) / 2, pdb[1]])
        rdb = np.tile([lado, 0.0, 0.0], (3, 1))
        perf3 = retangulo(0.22, 0.16, 0.05, 1)
        sup["armacao"].add(*varre(pdb, rdb, perf3, False))
    else:
        perf = retangulo(t_h, t_l, min(t_h, t_l) * 0.45, 1)
        V, N, U, I = varre(caminho, ref, perf, False)
        sup["armacao"].add(V, N, U, I)
        sup["armacao"].add(*tampa(caminho, ref, perf, -1))
        # peça da dobradiça (canto de fora da frente, encorpado)
        pdb = np.array([p0 - n0 * prof * 0.2, p_dob, p_dob + np.array([lado * 0.02, 0, -0.35])])
        rdb = np.tile([lado, 0.0, 0.0], (3, 1))
        perf3 = retangulo(t_h * 1.05, prof * 0.9, min(t_h, prof) * 0.4, 1)
        sup["armacao"].add(*varre(pdb, rdb, perf3, False))
        sup["armacao"].add(*tampa(pdb, rdb, perf3, 0))


def oculos_escudo(cab, M, arco, sup):
    """óculos esportivos: uma lente só (viseira) que dá a volta no rosto, barra por cima, recorte no formato do nariz
    embaixo (com borracha) e hastes"""
    W = M["w"]                         # meia-largura (da ponta de uma têmpora ao meio)
    h = M["h"]                         # altura da lente na frente dos olhos
    yc = M.get("yc", 0.0)
    esp = M.get("esp", 0.15)           # espessura da lente
    ponte_min = M.get("ponte_min", 1.3)  # lente que sobra por cima do nariz
    clr = M.get("folga", 0.3)
    clr_n = M.get("folga_nariz", 0.15)
    nx, ny = 45, 8
    xs = np.linspace(-W, W, nx)
    u = xs / W
    topo = yc + h * 0.45 - M.get("cai", 0.6) * u ** 4
    base = yc - h * 0.55 + M.get("sobe", 1.5) * np.abs(u) ** 3
    sup["ponteira"] = Malha()

    def recorte():
        # para cada x, o y mais baixo de onde para cima a lente passa livre do nariz (só no meio)
        bot = base.copy()
        for i, x in enumerate(xs):
            if abs(x) > 2.6:
                continue
            ys = np.linspace(base[i], topo[i], 120)
            v = cab.frente(x, ys) + clr_n - (arco.z(x, ys) - esp)
            ruim = np.where(v > 0)[0]
            if len(ruim):
                bot[i] = max(base[i], ys[min(ruim[-1] + 1, len(ys) - 1)])
        # arredonda o recorte (sem degraus): máximo nos vizinhos e média
        d = bot - base
        for _ in range(3):
            d = np.maximum(d, np.maximum(np.roll(d, 1), np.roll(d, -1)))
        for _ in range(10):
            d[1:-1] = 0.5 * d[1:-1] + 0.25 * (d[:-2] + d[2:])
        return base + np.maximum(d, bot - base)

    def grade_lente(bot):
        v = np.linspace(0, 1, ny)
        Y = topo[:, None] + (bot - topo)[:, None] * v[None, :]
        X = np.repeat(xs[:, None], ny, 1)
        F = arco.p(X, Y)
        Nf = arco.n(X, Y)
        return X, Y, F, Nf

    def falta(bot):
        X, Y, F, Nf = grade_lente(bot)
        B = F - Nf * esp
        d = np.min([np.hypot(X - o[0], Y - o[1]) for o in cab.olhos_l], 0)
        fo = np.where(np.abs(X) < 2.4, clr_n, clr) + 0.4 * np.clip(1 - d / 2.0, 0, 1)
        need = cab.frente(B[..., 0], B[..., 1]) + fo - B[..., 2]
        # barra de cima (um pouco acima do topo)
        tb = arco.p(xs, topo + 0.12) - arco.n(xs, topo + 0.12) * 0.3
        need_b = cab.frente(tb[:, 0], tb[:, 1]) + clr - tb[:, 2]
        return max(float(need.max()), float(need_b.max()))

    # 1) a parte da lente por cima do nariz apoia nele; 2) recorte do nariz; 3) o resto empurra para a frente
    arco.z0 = 0.0
    xm = np.linspace(-0.9, 0.9, 19)
    ym = np.linspace(yc + h * 0.45 - ponte_min, yc + h * 0.45, 12)
    XM, YM = np.meshgrid(xm, ym)
    arco.z0 = float((cab.frente(XM, YM) + clr_n - (arco.z(XM, YM) - esp)).max())
    for _ in range(6):
        bot = recorte()
        dz = falta(bot)
        arco.z0 += dz
        if abs(dz) < 0.005:
            break
    bot = recorte()
    if DEBUG:
        ol = cab.olhos_l[0]
        print("   escudo: frente z0=%.2f, lente %.2f cm na frente do olho, recorte do nariz até y=%.2f (topo %.2f)" % (
            arco.z0, float(arco.z(ol[0], ol[1]) - cab.frente(ol[0], ol[1])), float(bot[nx // 2]), float(topo[nx // 2])))
    X, Y, F, Nf = grade_lente(bot)
    # lente: frente (abaulada de leve) e costas; UV: x de 0 a 1 de ponta a ponta, y de 0 (topo do meio) a 1 (h abaixo)
    U = np.stack([(X + W) / (2 * W), (topo[nx // 2] - Y) / h], -1)
    Vf, Nf_, Uf, If = grade(F, Nf, U, False, False)
    sup["lente"].add(Vf, Nf_, Uf, orienta(Vf, Nf_, If))
    Bk = F - Nf * esp
    Vb, Nb, Ub, Ib = grade(Bk, -Nf, U, False, False)
    sup["lente"].add(Vb, Nb, Ub, orienta(Vb, Nb, Ib))
    # borda da lente (fecha a frente com as costas pelo contorno)
    anel = np.concatenate([[(i, 0) for i in range(nx)], [(nx - 1, j) for j in range(1, ny)],
                           [(i, ny - 1) for i in range(nx - 2, -1, -1)], [(0, j) for j in range(ny - 2, 0, -1)]])
    Pf = F[anel[:, 0], anel[:, 1]]
    Pb = Bk[anel[:, 0], anel[:, 1]]
    cen = F.reshape(-1, 3).mean(0)
    tg = np.roll(Pf, -1, 0) - np.roll(Pf, 1, 0)
    nb = nz(np.cross(tg, Nf[anel[:, 0], anel[:, 1]]))
    nb = np.where((np.einsum("ij,ij->i", nb, Pf - cen) < 0)[:, None], -nb, nb)
    k = len(anel)
    Pe = np.stack([Pf, Pb], 1)
    Ne = np.stack([nb, nb], 1)
    Ue = np.stack([Uf.reshape(nx, ny, 2)[anel[:, 0], anel[:, 1]]] * 2, 1)
    Ve, Nn, Uu, Ie = grade(Pe, Ne, Ue, True, False)
    sup["lente"].add(Ve, Nn, Uu, orienta(Ve, Nn, Ie))
    # barra de cima (plástico), um pouco acima da lente, segurando a borda
    tb = arco.p(xs, topo + 0.1)
    ref = arco.n(xs, topo + 0.1)
    perf = retangulo(M.get("barra_h", 0.42), M.get("barra_p", 0.42), 0.12, 1) + np.array([0.0, -esp * 0.5])
    sup["armacao"].add(*varre(tb, ref, perf, False))
    for fim in (0, -1):
        sup["armacao"].add(*tampa(tb, ref, perf, fim))
    # borracha do nariz: segue a borda do recorte (onde ele subiu)
    sub = bot - base
    i_n = np.where(sub > 0.15)[0]
    if len(i_n) > 4:
        i_n = np.arange(max(i_n[0] - 2, 0), min(i_n[-1] + 3, nx))
        pn = arco.p(xs[i_n], bot[i_n] + 0.08) - arco.n(xs[i_n], bot[i_n]) * esp * 0.5
        rn = arco.n(xs[i_n], bot[i_n])
        perf_n = retangulo(0.3, esp + 0.14, 0.1, 1)
        sup["ponteira"].add(*varre(pn, rn, perf_n, False))
        for fim in (0, -1):
            sup["ponteira"].add(*tampa(pn, rn, perf_n, fim))
    # hastes: saem das pontas da barra de cima
    for lado in (1, -1):
        j = nx - 1 if lado > 0 else 0
        C2 = np.array([[xs[j], topo[j] - 0.05], [xs[j], topo[j] - 0.4], [xs[j] - lado * 0.3, topo[j] - 0.2]])
        haste(cab, dict(M, dobra_alt=0.0), arco, C2, lado, sup, topo[j] - 0.2, 0.0, M.get("barra_h", 0.42) * 0.5,
              M.get("barra_p", 0.42))
    return sup


# ---------------------------------------------------------------- máscaras
def linha_queixo(cab, angs):
    """y onde o rosto acaba embaixo (queixo e mandíbula) em cada ângulo: onde o raio da pele cai de vez (pescoço)"""
    ys = np.arange(-15.0, -3.0, 0.1)
    out = []
    for a in angs:
        r = cab.cil(np.full_like(ys, a), ys)
        d = np.zeros_like(r)
        d[3:-3] = r[6:] - r[:-6]
        out.append(ys[int(np.argmax(d))])
    out = np.array(out)
    for _ in range(8):
        out[1:-1] = 0.5 * out[1:-1] + 0.25 * (out[:-2] + out[2:])
    return out


def pele_max(cab, A, Y):
    """raio da pele no cilindro, o maior dentro da célula de cada ponto da grade (colunas = ângulo, linhas = y)"""
    da = np.gradient(A, axis=0)
    dy = np.gradient(Y, axis=1)
    out = cab.cil(A, Y)
    for fa in (-0.5, -0.25, 0.0, 0.25, 0.5):
        for fy in (-0.5, -0.25, 0.0, 0.25, 0.5):
            out = np.maximum(out, cab.cil(A + fa * da, Y + fy * dy))
    return out


def denso(amax, n, p):
    """ângulos de -amax a amax com as colunas mais juntas na frente (o pano segue o lado do nariz)"""
    t = np.linspace(-1.0, 1.0, n)
    return amax * np.sign(t) * np.abs(t) ** p


def fio_nariz(A, Y, ytop, M):
    """peso (0..1) do pano preso na pele perto da beira de cima na frente do rosto (o arame do nariz da máscara e a
    bandana bem puxada): o pano desce colado do lado do nariz e na maçã, e os óculos apoiam por cima sem atravessar"""
    dy = ytop[:, None] - Y
    prof = M.get("fio", 2.0)
    return (1.0 - ss(prof - 0.7, prof + 0.4, dy)) * (1.0 - ss(0.42, 0.62, np.abs(A)))


def membrana(O, it=600, solto=(), preso=None):
    """pano esticado por cima do obstáculo O (colunas = ângulo, linhas = de cima para baixo): a borda fica presa em O,
    por dentro max(O, média dos vizinhos). solto: bordas que não ficam presas ('baixo', 'lados') e só seguem o vizinho"""
    R = O.copy()
    for _ in range(it):
        A = R.copy()
        A[1:-1, 1:-1] = 0.25 * (R[:-2, 1:-1] + R[2:, 1:-1] + R[1:-1, :-2] + R[1:-1, 2:])
        if "baixo" in solto:
            A[1:-1, -1] = (R[:-2, -1] + R[2:, -1] + 2 * R[1:-1, -2]) / 4
        if "lados" in solto:
            A[0, 1:-1] = R[1, 1:-1]
            A[-1, 1:-1] = R[-2, 1:-1]
        R = np.maximum(O, A)
        if preso is not None:
            R = O + (R - O) * (1.0 - preso)
    return R


def normais_grade(P, fora):
    """normais de uma grade (na, nv, 3), viradas para o lado de 'fora' (na, nv, 3)"""
    du = np.gradient(P, axis=0)
    dv = np.gradient(P, axis=1)
    n = nz(np.cross(du, dv))
    vira = np.einsum("ijk,ijk->ij", n, fora) < 0
    n[vira] *= -1
    return n


def uv_pano(P):
    """UV2 do pano em cm/10: comprimento ao longo de cada linha (a partir do meio) e de cada coluna (do topo)"""
    na, nv = P.shape[:2]
    du = np.linalg.norm(np.diff(P, axis=0), axis=-1)
    su = np.vstack([np.zeros((1, nv)), np.cumsum(du, 0)])
    su -= su[na // 2]
    dv = np.linalg.norm(np.diff(P, axis=1), axis=-1)
    sv = np.hstack([np.zeros((na, 1)), np.cumsum(dv, 1)])
    return np.stack([su, sv], -1) / 10.0


def borda_grade(na, nv):
    """índices (i, j) do contorno de uma grade, em volta"""
    return np.concatenate([[(i, 0) for i in range(na)], [(na - 1, j) for j in range(1, nv)],
                           [(i, nv - 1) for i in range(na - 2, -1, -1)], [(0, j) for j in range(nv - 2, 0, -1)]])


def catmull(P, n=12):
    """curva lisa passando pelos pontos P (Catmull-Rom), n pontos por trecho"""
    P = np.asarray(P, float)
    Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(1, len(Q) - 2):
        p0, p1, p2, p3 = Q[i - 1], Q[i], Q[i + 1], Q[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(P[-1])
    return np.array(out)


def orelha_ou_padrao(cab, lado):
    o = orelha(cab, lado)
    return o if o is not None else (-7.6, -9.6, 1.4)


def mascara_pano(cab, M):
    """máscara de pano: cobre nariz e boca, presa na ponte do nariz e nas maçãs, dobra embaixo do queixo, costura no
    meio, bainha em volta e elástico nas orelhas"""
    cab.cilindro()
    sup = {"pano": Malha(), "elastico": Malha()}
    ts = math.radians(M.get("lado", 84.0))
    na, nv = M.get("na", 31), M.get("nv", 18)
    angs = denso(ts, na, M.get("dens", 1.4))
    u = np.abs(angs) / ts
    cu, cyy = zip(*M["topo"])
    ytop = np.interp(u, cu, cyy)
    yj = linha_queixo(cab, angs)
    ybot = yj - M.get("dobra", 0.6)
    v = np.linspace(0, 1, nv)
    Y = ytop[:, None] + (ybot - ytop)[:, None] * v[None, :]
    A = np.repeat(angs[:, None], nv, 1)
    folga = M.get("folga", 0.2)
    O = pele_max(cab, A, Y) + folga
    # embaixo do queixo o mapa já é o pescoço: o pano dobra para dentro a partir da borda do queixo
    rj = cab.cil(angs, yj + 0.3)[:, None] + folga
    O = np.where(Y < yj[:, None], rj - 1.3 * (yj[:, None] - Y), O)
    R = membrana(O, M.get("it", 700), preso=fio_nariz(A, Y, ytop, M))
    if M.get("costura", True):
        R = R + 0.07 * np.exp(-(A / 0.035) ** 2)
    P = cab.ponto_cil(A, Y, R)
    fora = cab.ponto_cil(A, Y, R + 1.0) - P
    Nn = normais_grade(P, fora)
    UV = np.stack([(A + ts) / (2 * ts), np.repeat(v[None, :], na, 0)], -1)
    V_, N_, U_, I_ = grade(P, Nn, UV, False, False)
    sup["pano"].add(V_, N_, U_, orienta(V_, N_, I_), uv_pano(P).reshape(-1, 2))
    # bainha: tubo em volta da borda
    b = borda_grade(na, nv)
    pb = P[b[:, 0], b[:, 1]] + Nn[b[:, 0], b[:, 1]] * 0.02
    nb = Nn[b[:, 0], b[:, 1]]
    hb = M.get("bainha", 0.13)
    V_, N_, U_, I_ = varre(pb, nb, retangulo(hb * 2.2, hb * 1.3, hb * 0.6, 1), True)
    sup["pano"].add(V_, N_, U_, I_, U_ * np.array([0.1, 0.0]))
    # elástico em volta de cada orelha: sai dos cantos do lado da máscara
    for lado in (1, -1):
        i = na - 1 if lado > 0 else 0
        p_top = P[i, 1] - Nn[i, 1] * 0.05
        p_bot = P[i, -2] - Nn[i, -2] * 0.05
        zf, zb, yt = orelha_ou_padrao(cab, lado)
        fx = lambda y, z, e=0.3: lado * (abs(cab.lado(lado, y, z)) + e)
        Q = [p_top,
             np.array([fx(yt - 0.9, zf + 0.6), yt - 0.9, zf + 0.6]),
             np.array([fx(yt - 0.1, (zf + zb) / 2), yt - 0.1, (zf + zb) / 2]),
             np.array([fx(yt - 1.4, zb - 0.25), yt - 1.4, zb - 0.25]),
             np.array([fx(yt - 3.6, zb + 0.1), yt - 3.6, zb + 0.1]),
             np.array([fx(yt - 5.0, zf + 0.4), yt - 5.0, zf + 0.4]),
             p_bot]
        cam = catmull(Q, 5)
        ref = np.tile([lado, 0.0, 0.0], (len(cam), 1))
        r_el = M.get("elastico", 0.1)
        V_, N_, U_, I_ = varre(cam, ref, retangulo(r_el * 2.4, r_el * 1.2), False)
        sup["elastico"].add(V_, N_, U_, I_)
    if DEBUG:
        print("   máscara: queixo y=%.2f no meio, %.2f nos lados; pano a até %.2f cm da pele" % (
            float(yj[na // 2]), float(yj[0]), float((R - O).max())))
    return sup


def elipsoide(c, ex, ey, ez, n=10, m=8):
    """elipsoide (quadro do rosto) com semieixos ex, ey, ez (vetores)"""
    th = np.linspace(0, math.pi, m)
    ph = np.linspace(0, 2 * math.pi, n, endpoint=False)
    T, Ph = np.meshgrid(th, ph, indexing="ij")
    d = np.stack([np.sin(T) * np.cos(Ph), np.cos(T), np.sin(T) * np.sin(Ph)], -1)
    E = np.stack([ex, ey, ez])
    P = c + d @ E
    Nn = nz(d @ np.stack([nz(ex) / np.linalg.norm(ex), nz(ey) / np.linalg.norm(ey), nz(ez) / np.linalg.norm(ez)]))
    UV = np.stack([Ph / (2 * math.pi), T / math.pi], -1)
    V, N, U, I = grade(P, Nn, UV, False, True)
    return V, N, U, orienta(V, N, I)


def bandana(cab, M):
    """bandana dobrada em triângulo: a dobra passa na ponte do nariz e vai reta para trás por baixo das orelhas, a
    ponta cai na frente do pescoço, nó na nuca com as duas pontas soltas"""
    cab.cilindro()
    sup = {"pano": Malha()}
    na, nv = M.get("na", 57), M.get("nv", 20)
    amax = math.radians(176.0)
    angs = denso(amax, na, M.get("dens", 1.3))
    u = np.abs(angs) / math.pi
    cu, cyy = zip(*M["topo"])
    ytop = np.interp(u, cu, cyy)
    yj = linha_queixo(cab, np.clip(angs, -math.radians(95), math.radians(95)))
    # embaixo: na frente a ponta do triângulo (um V que chega na mandíbula em av graus); dos lados o pano cobre até um
    # pouco abaixo da mandíbula; atrás das orelhas só a faixa estreita que vai até o nó
    larg_tras = M.get("faixa", 1.7)
    ponta = M.get("ponta", -16.5)
    av = math.radians(M.get("v_ang", 48.0))
    lado_y = yj - M.get("dobra", 0.5)
    ylado_v = float(np.interp(av, angs, lado_y))
    tri = ponta + np.clip(np.abs(angs) / av, 0, 1) ** 1.1 * (ylado_v - ponta)
    k = ss(math.radians(92.0), math.radians(118.0), np.abs(angs))
    base = lado_y * (1 - k) + (ytop - larg_tras) * k
    ybot = np.minimum(tri, base)
    v = np.linspace(0, 1, nv)
    Y = ytop[:, None] + (ybot - ytop)[:, None] * v[None, :]
    A = np.repeat(angs[:, None], nv, 1)
    folga = M.get("folga", 0.22)
    O = pele_max(cab, A, Y) + folga
    # abaixo do queixo e da mandíbula o pano cai solto (o mapa ali é o pescoço)
    yjj = np.where(np.abs(angs) < math.radians(95), yj, -99.0)[:, None]
    O = np.where(Y < yjj, cab.cil(A, Y) + folga, O)
    pres = np.ones_like(O, bool)
    R = O.copy()
    solto = Y < yjj
    preso = fio_nariz(A, Y, ytop, M)
    for _ in range(M.get("it", 900)):
        Aa = R.copy()
        Aa[1:-1, 1:-1] = 0.25 * (R[:-2, 1:-1] + R[2:, 1:-1] + R[1:-1, :-2] + R[1:-1, 2:])
        # borda de baixo da frente solta: segue o vizinho de cima (cai reto)
        Aa[:, -1] = np.where(solto[:, -1], R[:, -2], Aa[:, -1])
        # o pano solto não encosta no pescoço por dentro: só não atravessa
        R = np.maximum(O, Aa)
        R = O + (R - O) * (1.0 - preso)
    P = cab.ponto_cil(A, Y, R)
    fora = cab.ponto_cil(A, Y, R + 1.0) - P
    Nn = normais_grade(P, fora)
    # UV: x de 0 a 1 em volta, y = distância até a borda de baixo (cm/10, para a barra da estampa); UV2 = cm/10
    U2 = uv_pano(P)
    dist_baixo = (U2[:, -1:, 1] - U2[:, :, 1])
    UV = np.stack([(A + math.pi) / (2 * math.pi), dist_baixo], -1)
    V_, N_, U_, I_ = grade(P, Nn, UV, False, False)
    sup["pano"].add(V_, N_, U_, orienta(V_, N_, I_), U2.reshape(-1, 2))
    # bainha fina só na borda solta (embaixo); a dobra de cima é um rolinho mais grosso
    for j, hb in ((0, M.get("dobra_r", 0.16)), (nv - 1, 0.07)):
        pb = P[:, j] + Nn[:, j] * 0.01
        V_, N_, U_, I_ = varre(pb, Nn[:, j], retangulo(hb * 2.0, hb * 1.4, hb * 0.6, 1), False)
        sup["pano"].add(V_, N_, U_ * 0.0 + np.array([0.5, 0.0]), I_, U_ * np.array([0.1, 0.0]))
    # nó na nuca e as duas pontas soltas
    yn = (ytop[0] + ybot[0]) / 2
    rn = float(cab.cil(math.pi, yn)) + folga
    cn = cab.ponto_cil(math.pi, yn, rn + 0.6)
    tr = np.array([0.0, 0.0, -1.0])
    # nó e pontas: UV.y longe da borda (a barra da estampa fica só na beira do pano)
    V_, N_, U_, I_ = elipsoide(cn, np.array([1.3, 0, 0]), np.array([0, 1.0, 0]), tr * 0.8, 8, 6)
    sup["pano"].add(V_, N_, np.tile([0.5, 5.0], (len(V_), 1)), I_, U_ * 0.5)
    for lado in (1, -1):
        t = np.linspace(0, 1, 9)[:, None]
        p0 = cn + np.array([lado * 0.5, -0.4, -0.3])
        pts = p0 + t * np.array([lado * 2.0, -6.5, -0.5]) + (t ** 2) * np.array([lado * 0.9, 0.9, -0.9])
        w = 2.4 - 1.3 * t[:, 0]                          # a ponta afina
        ref = np.tile(tr, (len(pts), 1))                 # a cara da fita olha para trás
        perf = retangulo(1.0, 0.12, 0.05)                # b = largura (escala por ponto), n = espessura
        V_, N_, U_, I_ = varre(pts, ref, perf, False, esc=w)
        sup["pano"].add(V_, N_, np.tile([0.5, 5.0], (len(V_), 1)), I_, U_ * np.array([0.1, 0.4]))
        V_, N_, _, I_ = tampa(pts, ref, perf * np.array([w[-1], 1.0]), -1)
        sup["pano"].add(V_, N_, np.tile([0.5, 5.0], (len(V_), 1)), I_)
    if DEBUG:
        print("   bandana: ponta em y=%.1f, nó em (%.1f, %.1f), pano até %.2f cm da pele" % (
            ponta, float(cn[1]), float(cn[2]), float((R - O).max())))
    return sup


def torno(c, eixo, perfil, n=24, ref=None):
    """superfície de revolução em volta do eixo (centro c, direção eixo): perfil (k, 2) = (raio, altura) da base para a
    frente. Normais pelo perfil; UV = (volta, posição no perfil)"""
    e = nz(np.asarray(eixo, float))
    a1 = nz(np.cross(e, [0.0, 1.0, 0.0] if ref is None else ref))
    if np.linalg.norm(np.cross(e, [0.0, 1.0, 0.0])) < 1e-3 and ref is None:
        a1 = nz(np.cross(e, [1.0, 0.0, 0.0]))
    a2 = np.cross(e, a1)
    pf = np.asarray(perfil, float)
    k = len(pf)
    ang = np.linspace(0, 2 * math.pi, n, endpoint=False)
    d = np.cos(ang)[:, None] * a1 + np.sin(ang)[:, None] * a2            # (n, 3)
    P = c + d[:, None, :] * pf[None, :, 0:1] + e * pf[None, :, 1:2]
    # normal 2D do perfil (r para fora, h para a frente): tangente (dr, dh) -> normal (dh, -dr)
    t = np.gradient(pf, axis=0)
    n2 = nz(np.stack([t[:, 1], -t[:, 0]], 1))
    NN = d[:, None, :] * n2[None, :, 0:1] + e * n2[None, :, 1:2]
    UV = np.stack(np.meshgrid(ang / (2 * math.pi), np.linspace(0, 1, k), indexing="ij"), -1)
    V, N, U, I = grade(P, NN, UV, True, False)
    return V, N, U, orienta(V, N, I)


def toro(c, eixo, R, r, n=24, m=8):
    """anel (toro) de raio R e espessura r em volta do eixo"""
    e = nz(np.asarray(eixo, float))
    a1 = nz(np.cross(e, [0.0, 1.0, 0.0]))
    if np.linalg.norm(a1) < 1e-6:
        a1 = nz(np.cross(e, [1.0, 0.0, 0.0]))
    a2 = np.cross(e, a1)
    ang = np.linspace(0, 2 * math.pi, n, endpoint=False)
    path = c + R * (np.cos(ang)[:, None] * a1 + np.sin(ang)[:, None] * a2)
    return varre(path, np.tile(e, (n, 1)), circulo(r, m), True)


def caixa(c, ex, ey, ez):
    """caixa centrada em c com semieixos ex, ey, ez (vetores); normais por face"""
    V, N, I = [], [], []
    E = [np.asarray(ex, float), np.asarray(ey, float), np.asarray(ez, float)]
    for ax in range(3):
        for sg in (1, -1):
            a, b = E[(ax + 1) % 3], E[(ax + 2) % 3]
            f = c + sg * E[ax]
            q = [f - a - b, f + a - b, f + a + b, f - a + b]
            k = len(V)
            V += q
            N += [nz(sg * E[ax])] * 4
            I += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
    V, N, I = np.array(V), np.array(N), np.array(I)
    return V, N, None, orienta(V, N, I)


def respirador(cab, M):
    """respirador tático: peça de borracha rígida no nariz e na boca (com a borda de vedação), dois filtros redondos
    nas bochechas, válvula na frente do queixo e duas tiras elásticas em volta da cabeça"""
    cab.cilindro()
    sup = {"borracha": Malha(), "filtro": Malha(), "detalhe": Malha(), "tira": Malha()}
    ts = math.radians(M.get("lado", 66.0))
    na, nv = 31, 18
    angs = np.linspace(-ts, ts, na)
    u = np.abs(angs) / ts
    cu, cyy = zip(*M["topo"])
    ytop = np.interp(u, cu, cyy)
    yj = linha_queixo(cab, angs)
    ybot = yj - M.get("dobra", 0.3)
    v = np.linspace(0, 1, nv)
    Y = ytop[:, None] + (ybot - ytop)[:, None] * v[None, :]
    A = np.repeat(angs[:, None], nv, 1)
    folga = M.get("folga", 0.3)
    O = pele_max(cab, A, Y) + folga
    rj = cab.cil(angs, yj + 0.3)[:, None] + folga
    O = np.where(Y < yj[:, None], rj - 1.2 * (yj[:, None] - Y), O)
    # borracha dura: além de esticada, fica abaulada para fora na boca (onde vai a válvula)
    bojo = M.get("bojo", 0.9) * np.exp(-(A / 0.55) ** 2 - ((Y - M.get("y_bojo", -6.0)) / 2.6) ** 2)
    R = membrana(O + bojo, M.get("it", 1500))
    esp = M.get("esp", 0.45)
    P = cab.ponto_cil(A, Y, R)
    fora = cab.ponto_cil(A, Y, R + 1.0) - P
    Nn = normais_grade(P, fora)
    Pf = P + Nn * esp
    UV = np.stack([(A + ts) / (2 * ts), np.repeat(v[None, :], na, 0)], -1)
    V_, N_, U_, I_ = grade(Pf, Nn, UV, False, False)
    sup["borracha"].add(V_, N_, U_, orienta(V_, N_, I_))
    # borda de vedação (rolinho grosso) em volta
    b = borda_grade(na, nv)
    pb = P[b[:, 0], b[:, 1]] + Nn[b[:, 0], b[:, 1]] * (esp * 0.5)
    nb = Nn[b[:, 0], b[:, 1]]
    V_, N_, U_, I_ = varre(pb, nb, retangulo(0.5, esp + 0.12, 0.22, 1), True)
    sup["borracha"].add(V_, N_, U_, I_)

    def no_rosto(a, y):
        i = int(np.argmin(np.abs(angs - a)))
        j = int(np.argmin(np.abs(Y[i] - y)))
        return Pf[i, j], Nn[i, j]
    # filtros: cilindros com a frente em grade, virados para fora, para a frente e um pouco para baixo
    for lado in (1, -1):
        c0, n0 = no_rosto(lado * ts * M.get("filtro_a", 0.6), M.get("filtro_y", -5.6))
        ax = nz(n0 + np.array([lado * 0.25, -0.3, 0.35]))
        rf, lf = M.get("filtro_r", 1.75), M.get("filtro_l", 1.7)
        base = c0 - ax * 0.25
        sup["borracha"].add(*torno(base, ax, [(rf * 0.75, 0.0), (rf * 0.82, 0.35), (rf * 0.82, 0.55)], 18))
        sup["filtro"].add(*torno(base + ax * 0.5, ax, [(rf * 0.82, 0.0), (rf, 0.12), (rf, lf - 0.25), (rf * 0.95, lf - 0.1),
                                                       (rf * 0.8, lf), (0.0, lf)], 18))
        for rr in (0.35, 0.75, 1.15):
            sup["detalhe"].add(*toro(base + ax * (0.5 + lf + 0.03), ax, rr * rf / 1.75, 0.07, 14, 4))
        sup["detalhe"].add(*toro(base + ax * (0.5 + lf * 0.45), ax, rf + 0.03, 0.09, 18, 4))
    # válvula da frente (abaixo da boca) com grelha de frisos
    c0, n0 = no_rosto(0.0, M.get("valvula_y", -7.4))
    ax = nz(n0 + np.array([0.0, -0.35, 0.0]))
    sup["filtro"].add(*torno(c0 - ax * 0.2, ax, [(1.0, 0.0), (1.2, 0.15), (1.2, 0.75), (1.05, 0.95), (0.0, 0.95)], 16))
    lat = nz(np.cross(ax, [0.0, 1.0, 0.0]))
    up = np.cross(lat, ax)
    for k in range(-2, 3):
        cc = c0 + ax * 0.8 + up * (k * 0.32)
        hw = math.sqrt(max(1.0 - (k * 0.32 / 1.0) ** 2, 0.1)) * 0.85
        sup["detalhe"].add(*caixa(cc, lat * hw, up * 0.07, ax * 0.06))
    # tiras: saem do lado da peça, uma por cima da orelha e uma por baixo, e dão a volta na cabeça
    for (y0, y1, ymid) in ((ytop[-1] + 0.8, 2.6, 2.8), (ybot[-1] + 1.2, -6.4, -6.2)):
        th = np.linspace(ts - 0.05, 2 * math.pi - ts + 0.05, 33)
        w = np.abs((th - math.pi) / (math.pi - ts))           # 1 nos lados, 0 atrás
        yy = ymid + (y0 - ymid) * ss(0.55, 1.0, w)
        a = (th + math.pi) % (2 * math.pi) - math.pi
        rr = cab.cil(a, yy) + 0.28
        for _ in range(20):
            rr[1:-1] = np.maximum(0.5 * rr[1:-1] + 0.25 * (rr[:-2] + rr[2:]), cab.cil(a[1:-1], yy[1:-1]) + 0.28)
        pts = cab.ponto_cil(a, yy, rr)
        # as pontas entram na borda da peça
        pts[0] = no_rosto(ts, y0)[0] - no_rosto(ts, y0)[1] * 0.2
        pts[-1] = no_rosto(-ts, y0)[0] - no_rosto(-ts, y0)[1] * 0.2
        radial = nz(pts - np.array([0.0, 0.0, cab.ZA]) * np.array([0, 0, 1]) - np.stack([0 * a, yy, 0 * a], 1))
        V_, N_, U_, I_ = varre(pts, radial, retangulo(1.7, 0.14), False)
        sup["tira"].add(V_, N_, U_, I_, U_ * np.array([0.1, 1.0]))
    if DEBUG:
        print("   respirador: queixo y=%.2f, borracha até %.2f cm da pele" % (float(yj[na // 2]), float((R - O).max())))
    return sup


# ---------------------------------------------------------------- máscaras duras (lote 3)
def casco_rigido(cab, M, extra=None):
    """meia máscara dura do nariz ao queixo (como a do respirador): grade ângulo x altura esticada por cima da pele,
    com o bojo da boca e o que extra(A, Y) somar (cm para fora). Devolve a grade, UV, UV2 da pintura (cm/10: arco a
    partir do meio + 12 e 4 - altura) e ponto(a, y, off) -> (posição, normal) na frente do casco"""
    cab.cilindro()
    ts = math.radians(M.get("lado", 66.0))
    na, nv = M.get("na", 41), M.get("nv", 24)
    angs = np.linspace(-ts, ts, na)
    u = np.abs(angs) / ts
    cu, cyy = zip(*M["topo"])
    ytop = np.interp(u, cu, cyy)
    yj = linha_queixo(cab, angs)
    ybot = yj - M.get("dobra", 0.3)
    v = np.linspace(0, 1, nv)
    Y = ytop[:, None] + (ybot - ytop)[:, None] * v[None, :]
    A = np.repeat(angs[:, None], nv, 1)
    folga = M.get("folga", 0.3)
    O = pele_max(cab, A, Y) + folga
    rj = cab.cil(angs, yj + 0.3)[:, None] + folga
    O = np.where(Y < yj[:, None], rj - 1.2 * (yj[:, None] - Y), O)
    bojo = M.get("bojo", 0.9) * np.exp(-(A / 0.55) ** 2 - ((Y - M.get("y_bojo", -6.0)) / 2.6) ** 2)
    if extra is not None:
        bojo = bojo + extra(A, Y)
    R = membrana(O + bojo, M.get("it", 1500))
    esp = M.get("esp", 0.45)
    P = cab.ponto_cil(A, Y, R)
    fora = cab.ponto_cil(A, Y, R + 1.0) - P
    Nn = normais_grade(P, fora)
    Pf = P + Nn * esp

    def ponto(a, y, off=0.0):
        fi = float(np.clip((a + ts) / (2 * ts) * (na - 1), 0, na - 1.0001))
        i0 = int(fi)
        t = fi - i0
        res = []
        for ii in (i0, i0 + 1):
            fj = float(np.clip(np.interp(-y, -Y[ii], np.arange(nv)), 0, nv - 1.0001))
            j0 = int(fj)
            q = fj - j0
            res.append((Pf[ii, j0] * (1 - q) + Pf[ii, j0 + 1] * q, Nn[ii, j0] * (1 - q) + Nn[ii, j0 + 1] * q))
        p = res[0][0] * (1 - t) + res[1][0] * t
        n = nz(res[0][1] * (1 - t) + res[1][1] * t)
        return p + n * off, n

    UV = np.stack([(A + ts) / (2 * ts), np.repeat(v[None, :], na, 0)], -1)
    UV2 = np.stack([(A * R + 12.0) / 10.0, (4.0 - Y) / 10.0], -1)
    rm = float(R[na // 2, int(np.argmin(np.abs(Y[na // 2] - M.get("y_bojo", -6.0))))])
    return dict(ts=ts, na=na, nv=nv, A=A, Y=Y, R=R, P=P, Nn=Nn, Pf=Pf, ytop=ytop, ybot=ybot, yj=yj, esp=esp,
                ponto=ponto, UV=UV, UV2=UV2, rm=rm)


def casco_add(sup, nome, C, borda=None, borda_perfil=None):
    V_, N_, U_, I_ = grade(C["Pf"], C["Nn"], C["UV"], False, False)
    sup[nome].add(V_, N_, U_, orienta(V_, N_, I_), C["UV2"].reshape(-1, 2))
    if borda:
        b = borda_grade(C["na"], C["nv"])
        pb = C["P"][b[:, 0], b[:, 1]] + C["Nn"][b[:, 0], b[:, 1]] * (C["esp"] * 0.5)
        nb = C["Nn"][b[:, 0], b[:, 1]]
        perf = borda_perfil if borda_perfil is not None else retangulo(0.5, C["esp"] + 0.12, 0.22, 1)
        V_, N_, U_, I_ = varre(pb, nb, perf, True)
        sup[borda].add(V_, N_, U_, I_)


def tubo(path, raio, n=12, ref=None):
    """tubo pelo caminho com raio que muda em cada ponto (chifre, pistão): anéis em quadros que não giram à toa"""
    path = np.asarray(path, float)
    raio = np.broadcast_to(np.asarray(raio, float), (len(path),))
    T = nz(np.gradient(path, axis=0))
    r0 = np.array([0.0, 1.0, 0.0]) if ref is None else np.asarray(ref, float)
    Nf = nz(np.cross(T[0], r0) if np.linalg.norm(np.cross(T[0], r0)) > 1e-4 else np.cross(T[0], [1.0, 0.0, 0.0]))
    NS, BS = [], []
    for i in range(len(path)):
        Nf = nz(Nf - T[i] * Nf.dot(T[i]))
        NS.append(Nf)
        BS.append(np.cross(T[i], Nf))
    NS, BS = np.array(NS), np.array(BS)
    ang = np.linspace(0, 2 * math.pi, n, endpoint=False)
    d = np.cos(ang)[None, :, None] * NS[:, None, :] + np.sin(ang)[None, :, None] * BS[:, None, :]
    P = path[:, None, :] + d * raio[:, None, None]
    UV = np.stack(np.meshgrid(np.linspace(0, 1, len(path)), ang / (2 * math.pi), indexing="ij"), -1)
    V, N, U, I = grade(P, d, UV, False, True)
    return V, N, U, orienta(V, N, I)


def presa(base, eixo, r0, L, n=12, rombuda=0.0):
    """dente em cone (presa) da base para a ponta ao longo do eixo; rombuda > 0 = ponta achatada (dentinho)"""
    pf = [(r0, 0.0), (r0 * 0.95, L * 0.25), (r0 * 0.75, L * 0.55), (max(r0 * 0.4, rombuda), L * 0.82),
          (max(0.015, rombuda * 0.6), L * 0.97), (0.0, L)]
    return torno(base, eixo, pf, n)


def tiras_cabeca(cab, C, alturas, perfil, sup, nome):
    """tiras que saem dos lados do casco e dão a volta atrás da cabeça (uma por altura: y na beira do casco, y atrás)"""
    ts = C["ts"]
    for (y0, ymid) in alturas:
        th = np.linspace(ts - 0.05, 2 * math.pi - ts + 0.05, 33)
        w = np.abs((th - math.pi) / (math.pi - ts))
        yy = ymid + (y0 - ymid) * ss(0.55, 1.0, w)
        a = (th + math.pi) % (2 * math.pi) - math.pi
        rr = cab.cil(a, yy) + 0.28
        for _ in range(20):
            rr[1:-1] = np.maximum(0.5 * rr[1:-1] + 0.25 * (rr[:-2] + rr[2:]), cab.cil(a[1:-1], yy[1:-1]) + 0.28)
        pts = cab.ponto_cil(a, yy, rr)
        p0, n0 = C["ponto"](ts, y0)
        p1, n1 = C["ponto"](-ts, y0)
        pts[0] = p0 - n0 * 0.2
        pts[-1] = p1 - n1 * 0.2
        radial = nz(pts - np.stack([0 * a, yy, 0 * a + cab.ZA], 1))
        V_, N_, U_, I_ = varre(pts, radial, perfil, False)
        sup[nome].add(V_, N_, U_, I_, U_ * np.array([0.1, 1.0]))


def boca_demonio(t, yb=-6.0):
    """beiras de cima e de baixo da boca do demônio (t de -1 a 1 de um canto ao outro): careta com os cantos caídos.
    A pintura (tools/make_roupas_lote3.py, tex_demonio) usa a mesma conta para os lábios pretos"""
    cima = yb + 0.62 - 0.32 * t ** 2 - 0.3 * np.abs(t) ** 4
    baixo = yb - 0.55 - 0.45 * (1 - t ** 2)
    return cima, baixo


def demonio(cab, M):
    """Demônio Rubro: meia máscara dura de laca vermelha (desenho próprio). Maçãs e focinho esculpidos, boca aberta
    num rosnado com presas e dentinhos de marfim e o lábio em relevo, chifres curvos que saem das laterais do queixo e
    sobem do lado do rosto, borda dourada e dois cordões pretos atrás da cabeça"""
    def extra(A, Y):
        macas = 0.55 * np.exp(-((np.abs(A) - 0.62) / 0.22) ** 2 - ((Y + 2.9) / 1.5) ** 2)
        focinho = 0.35 * np.exp(-(A / 0.25) ** 2 - ((Y + 3.6) / 1.4) ** 2)
        return macas + focinho
    C = casco_rigido(cab, M, extra)
    sup = {"casco": Malha(), "borda": Malha(), "boca": Malha(), "dente": Malha(), "chifre": Malha(), "tira": Malha()}
    casco_add(sup, "casco", C, "borda", retangulo(0.42, C["esp"] + 0.16, 0.18, 1))
    ponto, rm = C["ponto"], C["rm"]
    MW = M.get("boca_w", 3.1)
    yb = M.get("y_bojo", -6.0)

    def lab(t):
        return boca_demonio(t, yb)
    # boca: fundo escuro na frente do casco
    nt, nw = 25, 7
    ts_ = np.linspace(-1, 1, nt)
    G = np.zeros((nt, nw, 3))
    GN = np.zeros((nt, nw, 3))
    for i, t in enumerate(ts_):
        c_, b_ = lab(t)
        for j, w in enumerate(np.linspace(0, 1, nw)):
            p, n = ponto(t * MW / rm, c_ + (b_ - c_) * w, 0.03)
            G[i, j], GN[i, j] = p, n
    UVb = np.stack(np.meshgrid(np.linspace(0, 1, nt), np.linspace(0, 1, nw), indexing="ij"), -1)
    V_, N_, U_, I_ = grade(G, GN, UVb, False, False)
    sup["boca"].add(V_, N_, U_, orienta(V_, N_, I_))
    # lábio em relevo em volta da boca (mesma laca do casco)
    ct, cb = lab(ts_)
    contorno_b = [ponto(t * MW / rm, y, 0.06) for t, y in zip(ts_, ct)] + \
        [ponto(t * MW / rm, y, 0.06) for t, y in zip(ts_[::-1][1:-1], cb[::-1][1:-1])]
    pb = np.array([p for p, n in contorno_b])
    nb = np.array([n for p, n in contorno_b])
    perf_l = retangulo(0.36, 0.3, 0.12, 1)
    V_, N_, U_, I_ = varre(pb, nb, perf_l, True)
    # a pintura do casco continua no lábio (UV2 do ponto do contorno, repetido em cada ponto do perfil)
    ts_l = np.concatenate([ts_, ts_[::-1][1:-1]])
    ys_l = np.concatenate([ct, cb[::-1][1:-1]])
    uv2_l = np.repeat(np.stack([(ts_l * MW + 12.0) / 10.0, (4.0 - ys_l) / 10.0], 1), len(perf_l), 0)
    sup["casco"].add(V_, N_, U_, I_, uv2_l)
    # presas de cima (nos cantos), de baixo (mais para dentro) e dentinhos no meio, ao longo do casco
    for lado in (1, -1):
        for t, cima, L, r0 in ((0.58, True, 1.45, 0.3), (0.34, False, 0.9, 0.24)):
            tt = lado * t
            c_, b_ = lab(tt)
            y0 = c_ - 0.02 if cima else b_ + 0.02
            p, n = ponto(tt * MW / rm, y0, 0.0)
            q, _ = ponto(tt * MW / rm, y0 + (-0.4 if cima else 0.4), 0.0)
            eixo = nz((q - p) + n * 0.12)
            sup["dente"].add(*presa(p - eixo * 0.1 + n * 0.05, eixo, r0, L))
    for t in (-0.36, -0.12, 0.12, 0.36):
        c_, b_ = lab(t)
        p, n = ponto(t * MW / rm, c_ - 0.02, 0.0)
        q, _ = ponto(t * MW / rm, c_ - 0.42, 0.0)
        eixo = nz((q - p) + n * 0.1)
        sup["dente"].add(*presa(p + n * 0.05, eixo, 0.22, 0.42, 10, rombuda=0.13))
    # chifres: saem das laterais do queixo, vão para fora e para trás e sobem do lado do rosto
    for lado in (1, -1):
        p0, n0 = ponto(lado * C["ts"] * 0.8, M.get("chifre_y", -6.8), -0.25)
        fora = nz(np.array([lado * 1.0, 0.0, 0.0]) + n0 * 0.6)
        tras = np.array([0.0, 0.0, -1.0])
        cima = np.array([0.0, 1.0, 0.0])
        L = M.get("chifre", 1.7)
        ctrl = [p0, p0 + fora * 0.9 * L + tras * 0.5 * L - cima * 0.45 * L, p0 + fora * 1.6 * L + tras * 1.2 * L - cima * 0.2 * L,
                p0 + fora * 2.0 * L + tras * 1.7 * L + cima * 1.2 * L, p0 + fora * 2.05 * L + tras * 1.85 * L + cima * 2.4 * L]
        cam = np.array(catmull(ctrl, 6))
        tt = np.linspace(0, 1, len(cam))
        sup["chifre"].add(*tubo(cam, 0.52 * L * (1 - tt) ** 0.8 + 0.02, 12))
    tiras_cabeca(cab, C, ((C["ytop"][-1] - 0.6, 2.4), (C["ybot"][-1] + 1.6, -6.2)), circulo(0.12, 6), sup, "tira")
    if DEBUG:
        print("   demônio: queixo y=%.2f, casco até %.2f cm da pele" % (float(C["yj"][C["na"] // 2]), float(C["R"].max())))
    return sup


def ciborgue(cab, M):
    """Ciborgue: placa de cromo do nariz ao queixo (desenho próprio) com emendas que acendem, uma faixa de luz na
    boca que varre de um lado ao outro, grades de ar nas bochechas, pistões na dobra do queixo com uma luzinha, parafusos
    e duas tiras atrás da cabeça"""
    def extra(A, Y):
        queixo = 0.3 * np.exp(-(A / 0.4) ** 2 - ((Y + 9.0) / 1.2) ** 2)
        meio = 0.22 * (1.0 - ss(0.13, 0.17, np.abs(A))) * ss(-1.6, -2.4, Y)      # placa do meio mais alta (s = ±1.35 cm)
        return queixo + meio
    C = casco_rigido(cab, M, extra)
    sup = {"casco": Malha(), "placa": Malha(), "linha": Malha(), "led": Malha(), "detalhe": Malha(), "tira": Malha()}
    casco_add(sup, "casco", C, "placa", retangulo(0.36, C["esp"] + 0.12, 0.08, 1))
    ponto, rm, ts = C["ponto"], C["rm"], C["ts"]
    yb = M.get("y_bojo", -6.0)

    def linha(pts_ay, off):
        Q = [ponto(a, y, off) for a, y in pts_ay]
        return np.array([q for q, n in Q]), np.array([n for q, n in Q])
    # emendas das chapas: duas verticais do nariz ao queixo e uma embaixo do nariz
    for xs in (-1.35, 1.35):
        a = xs / rm
        y0 = float(np.interp(abs(a) / ts, [0, 1], [C["ytop"][C["na"] // 2], C["ytop"][-1]])) - 0.4
        ys = np.linspace(y0, float(C["ybot"][C["na"] // 2]) + 0.6, 16)
        p, n = linha([(a, y) for y in ys], 0.02)
        sup["linha"].add(*varre(p, n, retangulo(0.12, 0.1, 0.03, 1), False))
    xs = np.linspace(-4.2, 4.2, 22)
    p, n = linha([(x / rm, -4.4 - 0.04 * x * x) for x in xs], 0.02)
    sup["linha"].add(*varre(p, n, retangulo(0.12, 0.1, 0.03, 1), False))
    # faixa de luz na boca: moldura escura e a luz por dentro (UV.x de 0 a 1 de um lado ao outro)
    LW, LH = M.get("led_w", 3.3), M.get("led_h", 0.78)
    nt, nw = 31, 4
    G = np.zeros((nt, nw, 3))
    GN = np.zeros((nt, nw, 3))
    for i, t in enumerate(np.linspace(-1, 1, nt)):
        for j, w in enumerate(np.linspace(-1, 1, nw)):
            G[i, j], GN[i, j] = ponto(t * LW / rm, yb + 0.1 + w * LH / 2, 0.07)
    UVl = np.stack(np.meshgrid(np.linspace(0, 1, nt), np.linspace(0, 1, nw), indexing="ij"), -1)
    V_, N_, U_, I_ = grade(G, GN, UVl, False, False)
    sup["led"].add(V_, N_, U_, orienta(V_, N_, I_))
    mold = []
    for t in np.linspace(-1, 1, 25):
        mold.append((t * (LW + 0.12) / rm, yb + 0.1 + LH / 2 + 0.1))
    for w in np.linspace(1, -1, 5)[1:-1]:
        mold.append(((LW + 0.2) / rm, yb + 0.1 + w * (LH / 2 + 0.1)))
    for t in np.linspace(1, -1, 25):
        mold.append((t * (LW + 0.12) / rm, yb + 0.1 - LH / 2 - 0.1))
    for w in np.linspace(-1, 1, 5)[1:-1]:
        mold.append((-(LW + 0.2) / rm, yb + 0.1 + w * (LH / 2 + 0.1)))
    p, n = linha(mold, 0.06)
    sup["placa"].add(*varre(p, n, retangulo(0.22, 0.2, 0.06, 1), True))
    # grades de ar nas bochechas: três frisos escuros de cada lado
    for lado in (1, -1):
        for k in range(3):
            y = -7.0 - k * 0.55
            xs = np.linspace(2.6, 4.2, 8) * lado
            p, n = linha([(x / rm, y + 0.12 * (abs(x) - 2.6)) for x in xs], 0.04)
            sup["placa"].add(*varre(p, n, retangulo(0.24, 0.16, 0.06, 1), False))
            for fim in (0, -1):
                sup["placa"].add(*tampa(p, n, retangulo(0.24, 0.16, 0.06, 1), fim))
    # pistões na dobra do queixo (perto da orelha) com uma luzinha na ponta, e parafusos nas chapas
    for lado in (1, -1):
        p0, n0 = ponto(lado * ts * 0.96, -5.2, 0.0)
        eixo = nz(np.array([0.0, 0.25, -1.0]) + np.array([lado * 0.15, 0.0, 0.0]))
        sup["detalhe"].add(*torno(p0 - n0 * 0.1, eixo, [(0.42, 0.0), (0.42, 0.9), (0.3, 1.0), (0.3, 1.7), (0.36, 1.8),
                                                         (0.36, 2.0), (0.0, 2.05)], 14))
        sup["led"].add(*elipsoide(p0 + n0 * 0.3, nz(eixo) * 0.0 + np.array([0.0, 0.16, 0.0]),
                                  nz(np.cross(eixo, [0.0, 1.0, 0.0])) * 0.16, n0 * 0.1, 8, 6))
        for a_, y_ in ((0.33, -2.6), (0.5, -8.6), (0.12, -9.6)):
            p, n = ponto(lado * a_ * ts, y_, -0.02)
            sup["detalhe"].add(*torno(p, n, [(0.2, 0.0), (0.2, 0.1), (0.16, 0.16), (0.0, 0.17)], 6))
    tiras_cabeca(cab, C, ((C["ytop"][-1] - 0.5, 2.6), (C["ybot"][-1] + 1.4, -6.4)), retangulo(1.4, 0.14), sup, "tira")
    if DEBUG:
        print("   ciborgue: queixo y=%.2f, raio da boca %.2f" % (float(C["yj"][C["na"] // 2]), rm))
    return sup



# modelos (formas). As cores e os materiais de cada peça à venda ficam no catálogo (scripts/outfit.gd, ACESS)
OCULOS = {
    # aro redondo de arame, ponte em arco (buraco de fechadura) e plaquetas no nariz
    "oculos_redondo": {"forma": "redondo", "w": 4.5, "h": 4.5, "ponte": 1.9, "aro": 0.15, "prof": 0.15, "metal": True,
                       "ponte_tipo": "buraco", "arqueia": 0.5, "curva": 0.35, "incl": 7, "sag": 0.1, "yc": -0.1},
    # acetato grosso e quadrado (afina embaixo)
    "oculos_quadrado": {"forma": "quadrado", "w": 5.0, "h": 3.9, "ponte": 1.8, "aro": 0.58, "prof": 0.48, "curva": 0.5,
                        "aro_baixo": 0.75, "ponte_alt": 0.42, "ponte_h": 0.6, "arqueia": 0.1, "haste_w": 0.3,
                        "haste_h": 0.6},
    # hexágono de arame com barra reta em cima
    "oculos_hexagonal": {"forma": "hexagono", "w": 5.0, "h": 4.3, "ponte": 1.8, "aro": 0.15, "prof": 0.15, "metal": True,
                         "ponte_tipo": "duplo", "arqueia": 0.38, "curva": 0.4},
    # festa: acetato bem grosso com o canto de cima puxado para fora
    "oculos_festa": {"forma": "festa", "w": 5.2, "h": 4.2, "ponte": 1.7, "aro": 0.75, "prof": 0.55, "gato": 0.2,
                     "curva": 0.55, "aro_baixo": 0.7, "ponte_alt": 0.4, "ponte_h": 0.68, "haste_w": 0.36, "haste_h": 0.68},
    # esportivo: viseira que dá a volta no rosto
    "oculos_esportivo": {"forma": "escudo", "w": 6.7, "h": 4.3, "yc": 0.05, "curva": 1.6, "incl": 6, "cai": 0.7,
                         "sobe": 1.6, "esp": 0.14, "barra_h": 0.38, "barra_p": 0.4, "haste_w": 0.3, "haste_h": 0.62,
                         "aro": 0.42, "prof": 0.4},
    # oval de acetato fino (tartaruga)
    "oculos_oval": {"forma": "oval", "w": 5.0, "h": 3.5, "ponte": 1.8, "aro": 0.42, "prof": 0.4, "curva": 0.5,
                    "aro_baixo": 0.8, "ponte_alt": 0.35, "ponte_h": 0.46, "haste_w": 0.26, "haste_h": 0.5},
    # aviador: gota grande de arame, ponte dupla (barra reta em cima) e plaquetas
    "oculos_aviador": {"forma": "aviador", "w": 5.5, "h": 4.6, "ponte": 1.6, "aro": 0.13, "prof": 0.13, "metal": True,
                       "ponte_tipo": "duplo", "arqueia": 0.32, "curva": 0.45, "incl": 8, "sag": 0.16, "yc": -0.4,
                       "nariz": 0.3},
    # gatinho: acetato grosso com a asa bem puxada para cima e três pedrinhas na ponta
    "oculos_gatinho": {"forma": "gatinho", "w": 5.5, "h": 3.6, "ponte": 1.7, "aro": 0.7, "prof": 0.5, "gato": 0.42,
                       "curva": 0.55, "aro_baixo": 0.6, "ponte_alt": 0.42, "ponte_h": 0.62, "haste_w": 0.34,
                       "haste_h": 0.62, "nariz": 0.12, "strass": True},
    # visor: viseira maior que dá a volta no rosto (lente de holograma no catálogo)
    "oculos_visor": {"forma": "escudo", "w": 7.1, "h": 4.9, "yc": 0.1, "curva": 1.9, "incl": 6, "cai": 0.45,
                     "sobe": 1.1, "esp": 0.16, "barra_h": 0.3, "barra_p": 0.36, "haste_w": 0.32, "haste_h": 0.66,
                     "aro": 0.42, "prof": 0.4},
}


MASCARAS = {
    # pano com costura no meio e elástico nas orelhas
    "mascara_pano": {"tipo": "pano", "lado": 84.0, "topo": [(0.0, -0.1), (0.12, -0.45), (0.33, -1.9), (0.55, -2.3),
                                                          (0.8, -1.9), (1.0, -1.5)]},
    # respirador tático de borracha com dois filtros
    "respirador": {"tipo": "respirador", "lado": 66.0, "topo": [(0.0, -0.5), (0.15, -0.9), (0.4, -2.2), (0.7, -2.7),
                                                               (1.0, -2.6)]},
    # bandana dobrada em triângulo, nó na nuca (u = ângulo / 180°)
    "bandana": {"tipo": "bandana", "topo": [(0.0, -0.2), (0.07, -0.5), (0.18, -1.9), (0.3, -2.6), (0.5, -4.4),
                                           (0.62, -4.9), (1.0, -4.9)], "faixa": 1.7, "ponta": -16.0},
    # demônio de laca vermelha (presas, dentes, chifres no queixo)
    "mascara_demonio": {"tipo": "demonio", "lado": 72.0, "topo": [(0.0, -0.3), (0.12, -0.7), (0.35, -1.9), (0.65, -2.3),
                                                                 (1.0, -2.1)], "bojo": 1.0, "esp": 0.5, "dobra": 0.4},
    # placa de cromo com a faixa de luz
    "mascara_ciborgue": {"tipo": "ciborgue", "lado": 70.0, "topo": [(0.0, -0.4), (0.12, -0.8), (0.35, -2.0), (0.65, -2.5),
                                                                   (1.0, -2.3)], "bojo": 0.7, "esp": 0.5, "dobra": 0.35},
}


def sobre_mascara(sup_m, sup_o, folga=0.08):
    """para onde os óculos vão (quadro do rosto, cm) para ficar por cima da máscara: para a frente e, se ajudar, um
    pouco para cima (apoiados na borda da máscara, como de verdade). A lente fica toda na frente do pano; a armação
    pode afundar um pouco nele (apoiada, aperta o pano) e as plaquetas do nariz ficam por baixo. O pano, a borracha e
    os filtros contam (o elástico e as tiras não: passam do lado da cabeça)"""
    T = [m.arrays()[0][m.arrays()[3]] for k, m in sup_m.items() if k not in ("elastico", "tira", "chifre") and m.n]
    R = Raios(np.concatenate(T), lambda P: P[:, :2], 0.5)
    partes = [(sup_o[k].arrays()[0], af) for k, af in (("lente", 0.0), ("armacao", 0.15)) if k in sup_o and sup_o[k].n]

    def falta(desl):
        pior = 0.0
        for P0, afunda in partes:
            P = P0 + desl
            O = P.copy()
            O[:, 2] = -30.0
            t = R.cast(O, np.tile([0.0, 0.0, 1.0], (len(P), 1)), P[:, :2], True)
            need = (-30.0 + t) + folga - afunda - P[:, 2]
            ok = np.isfinite(need) & (need < 2.5)          # muito atrás do pano (a haste lá atrás) não conta
            if ok.any():
                pior = max(pior, float(need[ok].max()))
        return pior

    if falta(np.zeros(3)) <= 0.0:
        return np.zeros(3)
    melhor = None
    for ang in (0.0, 15.0, 30.0, 45.0):
        d = np.array([0.0, math.sin(math.radians(ang)), math.cos(math.radians(ang))])
        lo, hi = 0.0, 3.0
        for _ in range(12):
            mid = (lo + hi) / 2
            if falta(d * mid) > 0.0:
                lo = mid
            else:
                hi = mid
        v = d * hi
        if v[1] > 0.7:                 # mais que isso as lentes saem da frente dos olhos
            continue
        if melhor is None or np.linalg.norm(v) < np.linalg.norm(melhor) - 0.05:
            melhor = v
    return melhor


def main():
    # posicionais: cabeca.json saida.json [prévia.json|-] [mapas_png|-] [modelos]; nomeados: so=a,b ch=m,f
    pos = [a for a in sys.argv[1:] if not (a.startswith("so=") or a.startswith("ch="))]
    cab = json.load(open(pos[0]))
    out = {}
    prev = {}
    so = pos[4].split(",") if len(pos) > 4 else None
    chs = ("m", "f")
    for a in sys.argv[1:]:
        if a.startswith("so="):
            so = a[3:].split(",")
        elif a.startswith("ch="):
            chs = tuple(a[3:].split(","))
    for kind in chs:
        c = Cabeca(cab[kind], kind)
        for lado in (1, -1):
            print("  largura da cabeça (lado %d, y=0.5): " % lado + " ".join(
                "z%.0f:%.2f" % (z, c.lado(lado, 0.5, z)) for z in (2, 0, -2, -4, -6, -8, -10)), "orelha", orelha(c, lado))
        if len(pos) > 3 and pos[3] != "-":
            mapas_png(c, pos[3])
        K = {"e0": c.E0.tolist(), "rx": c.R[0].tolist(), "ry": c.R[1].tolist(), "rz": c.R[2].tolist(), "modelos": {}}
        feitos = {}
        for nome, M in list(OCULOS.items()) + list(MASCARAS.items()):
            if so and nome not in so:
                continue
            sup = oculos(c, M) if nome in OCULOS else {"pano": mascara_pano, "bandana": bandana, "respirador": respirador, "demonio": demonio, "ciborgue": ciborgue}[M["tipo"]](c, M)
            feitos[nome] = sup
            K["modelos"][nome] = {"surfaces": [superficie(c, k, m) for k, m in sup.items() if m.n]}
        # óculos com máscara: cada máscara diz quanto cada óculos anda (espaço da malha, cm) para ficar apoiado por
        # cima do pano em vez de atravessar
        for nm in MASCARAS:
            if nm not in feitos:
                continue
            ds = {no: sobre_mascara(feitos[nm], feitos[no]) for no in OCULOS if no in feitos}
            K["modelos"][nm]["sobre"] = {no: np.round(c.vec_mundo(d[None])[0], 4).tolist() for no, d in ds.items()}
            if DEBUG and ds:
                print("   %s: óculos por cima " % nm + " ".join("%s:%.2f/%.2f" % (no.replace("oculos_", ""), d[2], d[1])
                                                                 for no, d in ds.items()))
        out[kind] = K
        prev[kind] = {k: v for k, v in K.items() if k != "modelos"}
        prev[kind]["modelos"] = {}
        for nome, md in K["modelos"].items():
            prev[kind]["modelos"][nome] = {"surfaces": [dict(sf, mat=MAT_PREVIA.get(sf["name"], {})) for sf in md["surfaces"]]}
        prev[kind]["surfaces"] = [marcadores([c.olhos[0], c.olhos[1], c.E0], 0.3, [1, 0.1, 0.1, 1])]
    if len(pos) > 2 and pos[2] != "-":
        json.dump(prev, open(pos[2], "w"))
    json.dump(out, open(pos[1], "w"))


MAT_PREVIA = {"pano": {"cor": [0.08, 0.08, 0.09, 1], "rug": 0.9},
              "borracha": {"cor": [0.07, 0.075, 0.08, 1], "rug": 0.75},
              "filtro": {"cor": [0.24, 0.27, 0.17, 1], "rug": 0.55},
              "detalhe": {"cor": [0.05, 0.05, 0.05, 1], "rug": 0.4, "metal": 0.5},
              "tira": {"cor": [0.1, 0.1, 0.1, 1], "rug": 0.8},
              "elastico": {"cor": [0.05, 0.05, 0.05, 1], "rug": 0.7},
              "armacao": {"cor": [0.05, 0.05, 0.06, 1], "rug": 0.25, "metal": 0.0},
              "lente": {"cor": [0.1, 0.12, 0.1, 0.55], "rug": 0.05, "metal": 0.3, "cull": "none"},
              "ponteira": {"cor": [0.25, 0.15, 0.08, 1], "rug": 0.4}}


def superficie(c, nome, m):
    V, N, UV, I = m.arrays()
    V = c.mundo(V)
    N = nz(c.vec_mundo(N))
    r4 = lambda a: np.round(a, 4).ravel().tolist()
    out = {"name": nome, "V": r4(V), "N": r4(N), "UV": r4(UV), "I": I.ravel().tolist()}
    if m.uv2() is not None:
        out["UV2"] = r4(m.uv2())
    elif nome == "armacao":
        # estampa da armação (tartaruga) em cm/10: a frente vista de frente (o desenho atravessa a espessura, como no
        # acetato de verdade) e as hastes desenroladas para trás a partir da dobradiça
        L = m.arrays()[0]
        zf = L[:, 2].max() - 1.2
        u = L[:, 0] + np.sign(L[:, 0]) * np.maximum(0.0, zf - L[:, 2])
        out["UV2"] = r4(np.stack([u, L[:, 1]], 1) / 10.0)
    return out


def mapas_png(c, pre):
    def png(M, nome, lo, hi):
        a = np.clip((M - lo) / (hi - lo), 0, 1)
        Image.fromarray((a.T[::-1] * 255).astype(np.uint8)).save("%s_%s_%s.png" % (pre, c.kind, nome))
    png(c.F, "frente", -6, 6)
    png(np.where(c.F_buraco, -6, c.F), "frente_crua", -6, 6)
    png(c.L[1], "lado_esq", 4, 11)
    png(c.Lfora[1], "lado_esq_orelha", 4, 11)
    png(-c.L[-1], "lado_dir", 4, 11)


def marcadores(P, r, cor):
    V, N, I = [], [], []
    oc = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
    fc = [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5)]
    for p in P:
        for f in fc:
            n = nz(oc[list(f)].sum(0))
            b = len(V)
            for k in f:
                V.append(np.asarray(p) + oc[k] * r)
                N.append(n)
            I += [b, b + 1, b + 2]
    return {"name": "marca", "V": np.array(V).ravel().tolist(), "N": np.array(N).ravel().tolist(), "I": I,
            "mat": {"cor": cor, "unshaded": True, "nodepth": True}}


if __name__ == "__main__":
    main()
