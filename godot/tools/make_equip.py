#!/usr/bin/env python3
"""Colete (o mesmo nos 3 níveis) e capacetes nv1, nv2 e nv3 feitos em código, sob medida para os dois personagens
(roda no computador, não vai no jogo).

Entrada: o corpo de cada personagem gravado por tools/export_equip.gd (pele em cm na pose de descanso, no espaço da
malha do corpo, com os ossos e os pesos, e as camisetas e as calças prontas de cada um). Saída: JSON com cada
peça de cada personagem (posição, normal, UV, ossos, pesos e triângulos no mesmo espaço da malha do corpo), que
tools/build_equip.gd grava em res://assets/equip/<peça>_<m|f>.res, e o desenho do atlas (contornos das placas) para
tools/make_equip_tex.py.

Colete "Guardião" (desenho próprio de colete porta-placas):
  - placa da frente e placa das costas: bolsas acolchoadas de 2,4 cm com a borda arredondada (debrum), cada uma
    encostada no tronco por um mapa de profundidade (raios vindos da frente / de trás), "fechado" para passar reto
    pelos vãos (embaixo do peito na personagem, a barriga) e com folga mínima em todo lugar;
  - faixas laterais elásticas (passam por baixo das placas) que contornam a cintura com raios saindo da coluna;
  - alças de ombro acolchoadas por cima do trapézio, descendo pela frente da placa até a fivela;
  - três porta-carregadores com o carregador para fora, alça de resgate atrás, fivelas;
  - pesos dos ossos: média (gaussiana) dos pesos do corpo embaixo de cada ponto, só nos ossos do tronco (placas
    duras não seguem o braço; as alças seguem também as clavículas).

    python3 tools/make_equip.py <pasta dos dados> <saida.json> [ch=m,f]

ch: personagens a fazer (padrão os dois). O do chão (colete_chao) sai junto com o masculino.
"""
import json
import math
import sys

import numpy as np

# ---------------------------------------------------------------- utilidades
def nz(v):
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-9)


def ss(a, b, x):
    t = np.clip((np.asarray(x, dtype=float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gauss1(a, sig, axis):
    """borra com uma gaussiana de sig amostras ao longo do eixo (bordas repetidas)"""
    if sig <= 0:
        return a
    r = int(math.ceil(sig * 3))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sig) ** 2)
    k /= k.sum()
    a = np.moveaxis(a, axis, -1)
    p = np.concatenate([np.repeat(a[..., :1], r, -1), a, np.repeat(a[..., -1:], r, -1)], -1)
    out = np.zeros_like(a)
    for i, w in enumerate(k):
        out = out + w * p[..., i:i + a.shape[-1]]
    return np.moveaxis(out, -1, axis)


def gauss2(a, sig):
    return gauss1(gauss1(a, sig, 0), sig, 1)


def maxfiltro(a, r):
    """máximo num disco de raio r amostras (aproximado por quadrados em cruz)"""
    out = a.copy()
    for di in range(-r, r + 1):
        for dj in range(-r, r + 1):
            if di * di + dj * dj > r * r:
                continue
            s = np.roll(np.roll(a, di, 0), dj, 1)
            # bordas: não deixa dar a volta
            if di > 0:
                s[:di] = -np.inf
            elif di < 0:
                s[di:] = -np.inf
            if dj > 0:
                s[:, :dj] = -np.inf
            elif dj < 0:
                s[:, dj:] = -np.inf
            out = np.maximum(out, s)
    return out


def preenche_nan(M):
    """completa os buracos (nan) de um mapa com o vizinho válido mais perto (linhas e colunas, várias passadas)"""
    M = M.copy()
    for _ in range(200):
        bur = np.isnan(M)
        if not bur.any():
            break
        acc = np.zeros_like(M)
        cnt = np.zeros_like(M)
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            s = np.roll(np.roll(M, di, 0), dj, 1)
            if di > 0:
                s[:di] = np.nan
            elif di < 0:
                s[di:] = np.nan
            if dj > 0:
                s[:, :dj] = np.nan
            elif dj < 0:
                s[:, dj:] = np.nan
            ok = ~np.isnan(s)
            acc[ok] += s[ok]
            cnt[ok] += 1
        novo = bur & (cnt > 0)
        M[novo] = acc[novo] / cnt[novo]
    return M


def bilinear(M, xs, zs, x, z):
    """amostra o mapa M (len(xs), len(zs)) em (x, z)"""
    x = np.asarray(x, float)
    z = np.asarray(z, float)
    fi = np.clip((x - xs[0]) / (xs[1] - xs[0]), 0, len(xs) - 1.001)
    fj = np.clip((z - zs[0]) / (zs[1] - zs[0]), 0, len(zs) - 1.001)
    i = np.floor(fi).astype(int)
    j = np.floor(fj).astype(int)
    a = fi - i
    b = fj - j
    return (M[i, j] * (1 - a) * (1 - b) + M[i + 1, j] * a * (1 - b) + M[i, j + 1] * (1 - a) * b
            + M[i + 1, j + 1] * a * b)


def raios(O, Dr, A, B, C, chunk=96, kmax=10):
    """Möller-Trumbore: todas as distâncias de acerto (n, kmax) em ordem e o triângulo de cada uma"""
    e1 = B - A
    e2 = C - A
    T = np.full((len(O), kmax), np.nan)
    I = np.full((len(O), kmax), -1)
    for i0 in range(0, len(O), chunk):
        o = O[i0:i0 + chunk]
        dr = Dr[i0:i0 + chunk]
        p = np.cross(dr[:, None, :], e2[None, :, :])
        det = np.einsum("nmk,mk->nm", p, e1)
        ok = np.abs(det) > 1e-12
        inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
        s = o[:, None, :] - A[None, :, :]
        u = np.einsum("nmk,nmk->nm", s, p) * inv
        q = np.cross(s, e1[None, :, :])
        v = np.einsum("nmk,nk->nm", q, dr) * inv
        t = np.einsum("nmk,mk->nm", q, e2) * inv
        hit = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 0)
        th = np.where(hit, t, np.inf)
        k = min(kmax, th.shape[1])
        ordem = np.argsort(th, axis=1)[:, :k]
        ts = np.take_along_axis(th, ordem, 1)
        fin = np.isfinite(ts)
        T[i0:i0 + chunk, :k] = np.where(fin, ts, np.nan)
        I[i0:i0 + chunk, :k] = np.where(fin, ordem, -1)
    return T, I


def camada(T, I, vao=3.0):
    """a saída da camada que começa no primeiro acerto (pára no primeiro vão maior que 'vao'): distância e triângulo"""
    out = np.full(len(T), np.nan)
    tri = np.full(len(T), -1)
    for i in range(len(T)):
        ok = ~np.isnan(T[i])
        t = T[i][ok]
        ti = I[i][ok]
        if len(t) == 0:
            continue
        r = t[0]
        k = ti[0]
        for x, kk in zip(t[1:], ti[1:]):
            if x - r > vao:
                break
            r = x
            k = kk
        out[i] = r
        tri[i] = k
    return out, tri


def vizinho(Q, P, chunk=1024):
    """índice do ponto de P mais perto de cada ponto de Q e a distância"""
    out = np.empty(len(Q), int)
    dist = np.empty(len(Q))
    P2 = (P * P).sum(1)
    for i in range(0, len(Q), chunk):
        q = Q[i:i + chunk]
        d2 = (q * q).sum(1)[:, None] - 2 * q @ P.T + P2[None, :]
        j = d2.argmin(1)
        out[i:i + chunk] = j
        dist[i:i + chunk] = np.sqrt(np.maximum(d2[np.arange(len(q)), j], 0))
    return out, dist


def reamostra_cantos(P, n, k):
    """n pontos no contorno fechado P (2D), mais juntos nas curvas: o passo é comprimento + k * ângulo da virada"""
    Q = np.vstack([P, P[:1]])
    seg = np.diff(Q, axis=0)
    L = np.linalg.norm(seg, axis=1)
    ang = np.arctan2(seg[:, 1], seg[:, 0])
    vir = np.abs((np.diff(np.concatenate([ang, ang[:1]])) + math.pi) % (2 * math.pi) - math.pi)
    vir_seg = 0.5 * (vir + np.roll(vir, 1))         # metade da virada de cada ponta do segmento
    custo = L + k * vir_seg
    d = np.concatenate([[0], np.cumsum(custo)])
    t = np.linspace(0, d[-1], n, endpoint=False)
    return np.stack([np.interp(t, d, Q[:, 0]), np.interp(t, d, Q[:, 1])], 1)


def reamostra(P, n):
    """n pontos à mesma distância no contorno fechado P (2D)"""
    Q = np.vstack([P, P[:1]])
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
    t = np.linspace(0, d[-1], n, endpoint=False)
    return np.stack([np.interp(t, d, Q[:, 0]), np.interp(t, d, Q[:, 1])], 1)


def canto_redondo(P, raios_c, nseg=6):
    """polígono convexo anti-horário com cada canto i arredondado com raio raios_c[i]"""
    out = []
    n = len(P)
    for i in range(n):
        a, b, c = P[i - 1], P[i], P[(i + 1) % n]
        r = raios_c[i]
        if r <= 1e-6:
            out.append(b)
            continue
        u = nz(a - b)
        v = nz(c - b)
        ang = math.acos(np.clip(u.dot(v), -1, 1))
        d = r / math.tan(ang / 2)
        p0 = b + u * d
        p1 = b + v * d
        bis = nz(u + v)
        cen = b + bis * (r / math.sin(ang / 2))
        a0 = math.atan2(p0[1] - cen[1], p0[0] - cen[0])
        a1 = math.atan2(p1[1] - cen[1], p1[0] - cen[0])
        da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        for t in np.linspace(0, 1, nseg + 1):
            out.append(cen + r * np.array([math.cos(a0 + da * t), math.sin(a0 + da * t)]))
    return np.array(out)


# ---------------------------------------------------------------- malha em construção
class Malha:
    """peças: posição, UV, triângulos anti-horários vistos de fora, âncora no corpo e grupo de ossos de cada vértice"""

    def __init__(self):
        self.V, self.UV, self.I, self.anc, self.grupo, self.sig, self.parte = [], [], [], [], [], [], []
        self.n = 0

    def add(self, V, UV, I, anc, grupo, sig, parte):
        V = np.asarray(V, float).reshape(-1, 3)
        self.V.append(V)
        self.UV.append(np.asarray(UV, float).reshape(-1, 2))
        self.I.append(np.asarray(I, int).reshape(-1, 3) + self.n)
        self.anc.append(np.asarray(anc, float).reshape(-1, 3))
        self.grupo += [grupo] * len(V)
        self.sig += [sig] * len(V)
        self.parte += [parte] * len(V)
        self.n += len(V)

    def arrays(self):
        return (np.concatenate(self.V), np.concatenate(self.UV), np.concatenate(self.I), np.concatenate(self.anc),
                np.array(self.grupo), np.array(self.sig), np.array(self.parte))


def grade_idx(nu, nv, fecha_u=False, fecha_v=False):
    idx = np.arange(nu * nv).reshape(nu, nv)
    if fecha_u:
        idx = np.vstack([idx, idx[:1]])
    if fecha_v:
        idx = np.hstack([idx, idx[:, :1]])
    a = idx[:-1, :-1].ravel()
    b = idx[1:, :-1].ravel()
    c = idx[1:, 1:].ravel()
    d = idx[:-1, 1:].ravel()
    return np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])


def orienta_para(V, I, fora):
    """vira os triângulos para que a normal aponte para 'fora' (função posição -> direção)"""
    a, b, c = V[I[:, 0]], V[I[:, 1]], V[I[:, 2]]
    fn = np.cross(b - a, c - a)
    d = fora((a + b + c) / 3)
    vira = np.einsum("ij,ij->i", fn, d) < 0
    I = I.copy()
    I[vira] = I[vira][:, [0, 2, 1]]
    return I


def normais(V, I, parte, tol=1e-3):
    """normais suaves por peça (vértices na mesma posição da mesma peça somam juntos: costuras de UV ficam lisas)"""
    N = np.zeros_like(V)
    a, b, c = V[I[:, 0]], V[I[:, 1]], V[I[:, 2]]
    fn = np.cross(b - a, c - a)
    for k in range(3):
        np.add.at(N, I[:, k], fn)
    chave = np.concatenate([np.round(V / tol).astype(np.int64), parte[:, None]], 1)
    _, inv = np.unique(chave, axis=0, return_inverse=True)
    inv = inv.ravel()
    acc = np.zeros((inv.max() + 1, 3))
    np.add.at(acc, inv, N)
    return nz(acc[inv])


# ---------------------------------------------------------------- o corpo
BRACO = ["LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand*", "RightHand*"]
GRUPOS = {
    "placa": ["Hips", "Spine", "Spine1", "Spine2"],
    "faixa": ["Hips", "Spine", "Spine1", "Spine2"],
    "alca": ["Spine1", "Spine2", "Neck", "LeftShoulder", "RightShoulder"],
}


class Corpo:
    def __init__(self, D, k):
        meta = json.load(open(f"{D}/{k}_meta.json"))
        n = meta["n"]
        v = np.fromfile(f"{D}/{k}_v.f32", np.float32).reshape(n, 8)
        self.k = k
        self.P = v[:, :3].astype(float)
        self.B = np.fromfile(f"{D}/{k}_b.i32", np.int32).reshape(n, 4)
        self.W = np.fromfile(f"{D}/{k}_w.f32", np.float32).reshape(n, 4).astype(float)
        self.T = np.fromfile(f"{D}/{k}_t.i32", np.int32).reshape(-1, 3)
        self.names = meta["names"]
        self.J = {a: np.array(b, float) for a, b in meta["joints"].items()}
        self.arm = self.peso(BRACO)
        self.hair = self.peso(["DZH*", "DZT*"])
        self.cab = self.peso(["Head", "Bip01_*"])
        ta = self.arm[self.T].mean(1)
        th = self.hair[self.T].max(1)
        ok = (ta < 0.75) & (th < 0.3) & (self.cab[self.T].max(1) < 0.3)
        tri = [self.P[self.T[ok]]]
        self.roupa = None
        if meta.get("roupas"):
            tv = self.P
            for nm in meta["roupas"]:
                rv = np.fromfile(f"{D}/{k}_roupa_{nm}_v.f32", np.float32).reshape(-1, 3).astype(float)
                rt = np.fromfile(f"{D}/{k}_roupa_{nm}_t.i32", np.int32).reshape(-1, 3)
                j, _ = vizinho(rv, tv)
                rarm = self.arm[j]
                okr = rarm[rt].mean(1) < 0.75
                tri.append(rv[rt[okr]])
        self.tri = np.concatenate(tri)
        self.tz0 = self.tri[:, :, 2].min(1)
        self.tz1 = self.tri[:, :, 2].max(1)
        # vértices do tronco (para os pesos)
        self.vt = np.where((self.arm < 0.5) & (self.hair < 0.3) & (self.P[:, 2] > 85) & (self.P[:, 2] < 165))[0]

    def peso(self, nomes):
        sel = np.zeros(len(self.names), bool)
        for i, nm in enumerate(self.names):
            for q in nomes:
                if (q.endswith("*") and nm.startswith(q[:-1])) or nm == q:
                    sel[i] = True
        return (self.W * sel[self.B]).sum(1)

    def mapa(self, xs, zs, lado):
        """profundidade (y) do tronco visto de frente (lado -1: o y menor) ou de trás (lado +1: o y maior)"""
        Dm = np.full((len(xs), len(zs)), np.nan)
        dx = xs[1] - xs[0]
        dz = zs[1] - zs[0]
        tri = self.tri
        X = tri[:, :, 0]
        Z = tri[:, :, 2]
        Y = tri[:, :, 1]
        i0 = np.ceil((X.min(1) - xs[0]) / dx).astype(int)
        i1 = np.floor((X.max(1) - xs[0]) / dx).astype(int)
        j0 = np.ceil((Z.min(1) - zs[0]) / dz).astype(int)
        j1 = np.floor((Z.max(1) - zs[0]) / dz).astype(int)
        i0 = np.maximum(i0, 0)
        j0 = np.maximum(j0, 0)
        i1 = np.minimum(i1, len(xs) - 1)
        j1 = np.minimum(j1, len(zs) - 1)
        for t in np.where((i1 >= i0) & (j1 >= j0))[0]:
            gx, gz = np.meshgrid(xs[i0[t]:i1[t] + 1], zs[j0[t]:j1[t] + 1], indexing="ij")
            x0, x1, x2 = X[t]
            z0, z1, z2 = Z[t]
            det = (z1 - z2) * (x0 - x2) + (x2 - x1) * (z0 - z2)
            if abs(det) < 1e-12:
                continue
            l0 = ((z1 - z2) * (gx - x2) + (x2 - x1) * (gz - z2)) / det
            l1 = ((z2 - z0) * (gx - x2) + (x0 - x2) * (gz - z2)) / det
            l2 = 1 - l0 - l1
            dentro = (l0 >= -1e-9) & (l1 >= -1e-9) & (l2 >= -1e-9)
            if not dentro.any():
                continue
            y = l0 * Y[t, 0] + l1 * Y[t, 1] + l2 * Y[t, 2]
            sub = Dm[i0[t]:i1[t] + 1, j0[t]:j1[t] + 1]
            if lado < 0:
                nv = np.where(dentro & (np.isnan(sub) | (y < sub)), y, sub)
            else:
                nv = np.where(dentro & (np.isnan(sub) | (y > sub)), y, sub)
            Dm[i0[t]:i1[t] + 1, j0[t]:j1[t] + 1] = nv
        return Dm

    def tris_faixa(self, z0, z1):
        sel = (self.tz1 >= z0) & (self.tz0 <= z1)
        t = self.tri[sel]
        return t[:, 0], t[:, 1], t[:, 2]

    def pesos(self, anc, grupo, sig):
        """média gaussiana dos pesos do corpo perto de cada âncora, só nos ossos do grupo -> (n,4) ossos, (n,4) pesos"""
        nb = len(self.names)
        Pt = self.P[self.vt]
        Bt = self.B[self.vt]
        Wt = self.W[self.vt]
        OB = np.zeros((len(anc), 4), int)
        OW = np.zeros((len(anc), 4))
        for g in np.unique(grupo):
            permit = np.zeros(nb, bool)
            for i, nm in enumerate(self.names):
                if nm in GRUPOS[g]:
                    permit[i] = True
            idx = np.where(grupo == g)[0]
            for i0 in range(0, len(idx), 512):
                ii = idx[i0:i0 + 512]
                q = anc[ii]
                s = sig[ii][:, None]
                d2 = ((q[:, None, :] - Pt[None, :, :]) ** 2).sum(-1)
                w = np.exp(-0.5 * d2 / (s * s))
                w[d2 > (3 * s) ** 2] = 0.0
                acc = np.zeros((len(ii), nb))
                for c in range(4):
                    bc = Bt[:, c]
                    wc = Wt[:, c] * permit[bc]
                    # acc[:, bc] += w * wc  (por osso)
                    for b in np.unique(bc[wc > 0]):
                        m = (bc == b)
                        acc[:, b] += (w[:, m] * wc[m][None, :]).sum(1)
                # sem nada perto: o osso permitido mais perto pela junta
                vazio = acc.sum(1) <= 1e-9
                if vazio.any():
                    for r in np.where(vazio)[0]:
                        best = None
                        for b in np.where(permit)[0]:
                            dj = np.linalg.norm(self.J[self.names[b]] - q[r])
                            if best is None or dj < best[0]:
                                best = (dj, b)
                        acc[r, best[1]] = 1.0
                top = np.argsort(-acc, 1)[:, :4]
                tw = np.take_along_axis(acc, top, 1)
                tw = tw / np.maximum(tw.sum(1, keepdims=True), 1e-9)
                OB[ii] = top
                OW[ii] = tw
        return OB, OW


# ---------------------------------------------------------------- atlas do colete (u0, v0, u1, v1; v para baixo)
ATLAS = {
    "frente": (0.0, 0.0, 0.5, 0.5),
    "costas": (0.5, 0.0, 1.0, 0.5),
    "faixa": (0.0, 0.5, 0.5, 0.75),
    "alca": (0.5, 0.5, 1.0, 0.6),
    "forro": (0.5, 0.6, 0.75, 0.85),
    "bolsa": (0.0, 0.75, 0.25, 1.0),
    "pente": (0.25, 0.75, 0.375, 0.875),
    "fivela": (0.375, 0.75, 0.5, 0.875),
    "debrum": (0.25, 0.875, 0.5, 1.0),
}
TEX_PX = 1024
FORRO_DMAX = 16.0           # cm da beirada da placa até v = 1 no forro
MARGEM = 6.0 / TEX_PX       # cada região usa só o miolo; a borda é pintada continuando o desenho


def reg(nome, u, v):
    u0, v0, u1, v1 = ATLAS[nome]
    u0, v0, u1, v1 = u0 + MARGEM, v0 + MARGEM, u1 - MARGEM, v1 - MARGEM
    return np.stack([u0 + (u1 - u0) * np.asarray(u, float), v0 + (v1 - v0) * np.asarray(v, float)], -1)


# contorno das placas (normalizado: x de 0 a 1 da direita do personagem para a esquerda, z de 0 embaixo a 1 em
# cima); a mesma forma serve para os dois personagens (o tamanho muda) e o desenho da textura usa os mesmos números
FORMA = {
    "frente": dict(topo=0.56, corte=0.30, r_inf=0.11, r_corte=0.05),
    "costas": dict(topo=0.74, corte=0.16, r_inf=0.10, r_corte=0.06),
}


def contorno_norm(nome, aspecto, n=44):
    """contorno anti-horário (visto de frente) em [0,1]x[0,1]; aspecto = altura/largura (para os raios ficarem redondos)"""
    f = FORMA[nome]
    t0 = 0.5 - f["topo"] / 2
    t1 = 0.5 + f["topo"] / 2
    zc = 1.0 - f["corte"]
    P = np.array([[0.0, 0.0], [1.0, 0.0], [1.0, zc], [t1, 1.0], [t0, 1.0], [0.0, zc]])
    # arredonda numa escala de cm iguais (x 1, z aspecto) e volta
    Pa = P * [1.0, aspecto]
    rr = [f["r_inf"], f["r_inf"], f["r_corte"], f["r_corte"] * 0.8, f["r_corte"] * 0.8, f["r_corte"]]
    Q = canto_redondo(Pa, rr, 16)
    Q = reamostra_cantos(Q, n, 0.2)
    return Q / [1.0, aspecto]


# ---------------------------------------------------------------- colete
class Colete:
    def __init__(self, corpo, dims):
        self.c = corpo
        self.d = dims
        self.M = Malha()
        self.placas = {}

    # ---- placa (lado -1 frente, +1 costas)
    def placa(self, nome, lado):
        c = self.c
        d = self.d[nome]
        W, H, z0 = d["W"], d["H"], d["z0"]
        xs = np.arange(-W / 2 - 4, W / 2 + 4.01, 0.5)
        zs = np.arange(z0 - 4, z0 + H + 4.01, 0.5)
        env = c.mapa(xs, zs, lado)
        o_env = lado * env                      # "para fora": maior = mais longe do corpo
        o_env = preenche_nan(o_env)
        dil = maxfiltro(o_env, 10)              # passa reto pelos vãos (5 cm)
        sm = gauss2(dil, 6.0)
        o_in = np.maximum(sm + d["folga"], o_env + d["folga_min"])
        o_in = gauss2(o_in, 2.0)
        o_in = np.maximum(o_in, o_env + d["folga_min"])
        o_in = gauss2(o_in, 1.0)
        o_in = np.maximum(o_in, o_env + d["folga_min"] * 0.8)
        self.placas[nome] = dict(xs=xs, zs=zs, o_in=o_in, o_env=o_env, lado=lado, W=W, H=H, z0=z0, T0=d["T0"])
        # contorno no corpo (x da direita do personagem para a esquerda vista de frente; nas costas ao contrário)
        Cn = contorno_norm(nome, H / W)
        Cn = np.vstack([Cn, Cn[:1]])            # a costura do anel: o primeiro ponto repetido no fim (u do forro 0 e 1)
        if lado < 0:
            cx = -W / 2 + Cn[:, 0] * W
        else:
            cx = W / 2 - Cn[:, 0] * W
        cz = z0 + Cn[:, 1] * H
        cen = np.array([0.0, z0 + H * 0.46])
        S = [1.0, 0.99, 0.965, 0.92, 0.83, 0.64, 0.36]
        T0 = d["T0"]
        e = 1.15
        P0 = 0.45
        rings_o, rings_i, uvo, uvi = [], [], [], []
        # forro (face de dentro): u = volta no contorno, v = distância da beirada (debrum até 1,3 cm)
        cm = np.stack([Cn[:, 0] * W, Cn[:, 1] * H], 1)
        volta = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(cm, axis=0), axis=1))])
        volta = volta / volta[-1]
        for s in S:
            x = cen[0] + (cx - cen[0]) * s
            z = cen[1] + (cz - cen[1]) * s
            dist = np.hypot(cx - cen[0], cz - cen[1])
            delta = (1 - s) * dist
            f = np.sqrt(np.clip(1 - (1 - np.minimum(delta / e, 1)) ** 2, 0, 1))
            puff = P0 * ss(1.0, 6.5, delta)
            om = bilinear(o_in, xs, zs, x, z) + T0 / 2
            oo = om + (T0 / 2) * f + puff
            oi = om - (T0 / 2) * f
            rings_o.append(np.stack([x, lado * oo, z], 1))
            rings_i.append(np.stack([x, lado * oi, z], 1))
            un = (Cn[:, 0] - 0.5) * s + 0.5
            vn = ((Cn[:, 1] - (cen[1] - z0) / H) * s + (cen[1] - z0) / H)
            uvo.append(np.stack([un, 1 - vn], 1))
            uvi.append(np.stack([volta, np.clip(delta / FORRO_DMAX, 0, 1)], 1))
        n = len(cx)
        # centro
        omc = bilinear(o_in, xs, zs, cen[0], cen[1]) + T0 + P0
        oic = bilinear(o_in, xs, zs, cen[0], cen[1])
        for face, rings, uvs, oc in (("o", rings_o, uvo, omc), ("i", rings_i, uvi, oic)):
            V = np.concatenate(rings + [np.array([[cen[0], lado * oc, cen[1]]])])
            uvc = [0.5, 1 - (cen[1] - z0) / H] if face == "o" else [0.5, 1.0]
            UVn = np.concatenate(uvs + [np.array([uvc])])
            I = grade_idx(len(S), n)
            ic = len(V) - 1
            last = (len(S) - 1) * n
            I = np.concatenate([I, np.array([[last + a, last + a + 1, ic] for a in range(n - 1)])])
            fora = (lambda p, l=lado: np.tile([0, l, 0.0], (len(p), 1))) if face == "o" else \
                (lambda p, l=lado: np.tile([0, -l, 0.0], (len(p), 1)))
            I = orienta_para(V, I, fora)
            if face == "o":
                uv = reg(nome, UVn[:, 0], UVn[:, 1])
            else:
                uv = reg("forro", UVn[:, 0], UVn[:, 1])
            anc = np.stack([V[:, 0], lado * bilinear(o_env, xs, zs, V[:, 0], V[:, 2]), V[:, 2]], 1)
            self.M.add(V, uv, I, anc, "placa", 5.0, 1 if lado < 0 else 2)
        return self.placas[nome]

    def ponto_placa(self, nome, x, z, extra=0.0):
        """ponto na face de fora da placa (sem o estufado) e a normal para fora"""
        p = self.placas[nome]
        l = p["lado"]
        o = bilinear(p["o_in"], p["xs"], p["zs"], x, z) + p["T0"] + extra
        h = 0.5
        ox = (bilinear(p["o_in"], p["xs"], p["zs"], x + h, z) - bilinear(p["o_in"], p["xs"], p["zs"], x - h, z)) / (2 * h)
        oz = (bilinear(p["o_in"], p["xs"], p["zs"], x, z + h) - bilinear(p["o_in"], p["xs"], p["zs"], x, z - h)) / (2 * h)
        pos = np.array([x, l * o, z])
        # superfície y = l*o(x,z); gradiente (-l*ox, 1, -l*oz), para fora = l * gradiente
        n = nz(np.array([-ox, float(l), -oz]))
        anc = np.array([x, l * bilinear(p["o_env"], p["xs"], p["zs"], x, z), z])
        return pos, n, anc

    # ---- eixo do tronco: meio entre a frente e as costas na linha do meio
    def yc(self, z):
        f = self.placas["frente"]
        b = self.placas["costas"]
        yf = -bilinear(f["o_env"], f["xs"], f["zs"], 0.0, z)
        yb = bilinear(b["o_env"], b["xs"], b["zs"], 0.0, z)
        return 0.5 * (yf + yb)

    # ---- faixa lateral elástica (sx +1: lado esquerdo do personagem, +x)
    def faixa(self, sx):
        c = self.c
        d = self.d["faixa"]
        z0, z1, esp, folga = d["z0"], d["z1"], d["esp"], d["folga"]
        nth = 22
        ths = np.radians(np.linspace(d["th"][0], d["th"][1], nth)) * sx
        # envelope fino: a camada de fora (roupa solta inclusive) e uma faixa dura por cima, sem dobras
        thf = np.radians(np.linspace(d["th"][0] - 6, d["th"][1] + 6, 3 * nth)) * sx
        zr = np.arange(z0 - 3.0, z1 + 3.01, 0.5)
        A, B, C = c.tris_faixa(z0 - 6, z1 + 6)
        Rf = np.zeros((len(thf), len(zr)))
        for j, z in enumerate(zr):
            yc = self.yc(z)
            O = np.tile([0.0, yc, z], (len(thf), 1))
            Dr = np.stack([np.sin(thf), -np.cos(thf), np.zeros(len(thf))], 1)
            T, I = raios(O, Dr, A, B, C)
            for i in range(len(thf)):
                h = T[i][~np.isnan(T[i])]
                Rf[i, j] = h[h <= h[0] + 8.0].max() if len(h) else np.nan
        Rf = preenche_nan(Rf)
        # inclinação máxima: 0.45 cm por cm (de altura e de volta)
        arco = np.abs(np.diff(thf)).mean() * np.nanmean(Rf)
        ii = np.arange(len(thf)) * arco
        E = np.max(Rf[:, None, :] - 0.45 * np.abs(ii[:, None] - ii[None, :])[:, :, None], axis=0)
        E = np.max(E[:, :, None] - 0.45 * np.abs(zr[:, None] - zr[None, :])[None, :, :], axis=1)
        E = gauss1(gauss1(E, 1.0, 0), 1.0, 1) + 0.15
        R = np.zeros((nth, len(zr)))
        for i in range(nth):
            for j in range(len(zr)):
                R[i, j] = np.interp(ths[i] * sx, thf * sx, E[:, j])
        # perfil fechado (dr para fora, z): tampa de baixo, face de fora, tampa de cima, face de dentro
        rr = esp / 2
        pf = []
        for a in np.radians([180, 240, 300]):
            pf.append([rr + rr * math.cos(a), z0 + rr + rr * math.sin(a), 0.0])
        for t in np.linspace(0, 1, 5):
            pf.append([esp, z0 + rr + (z1 - z0 - 2 * rr) * t, 0.05 + 0.9 * t])
        for a in np.radians([60, 120]):
            pf.append([rr + rr * math.cos(a), z1 - rr + rr * math.sin(a), 1.0])
        for t in np.linspace(0, 1, 2):
            pf.append([0.0, z1 - rr - (z1 - z0 - 2 * rr) * t, 1.0 - t])
        pf = np.array(pf)
        # v da textura: tampas nas beiradas da tira (debrum), face de fora no meio
        vv = np.concatenate([[0.0, 0.015, 0.035], 0.06 + 0.88 * np.linspace(0, 1, 5), [0.965, 0.985],
                             np.linspace(1.0, 0.0, 2)])
        k = len(pf)
        V = np.zeros((nth, k, 3))
        MID = np.zeros((nth, k, 3))
        ANC = np.zeros((nth, k, 3))
        for i in range(nth):
            dr = np.array([math.sin(ths[i]), -math.cos(ths[i]), 0.0])
            for j in range(k):
                z = pf[j, 1]
                yc = self.yc(z)
                r = np.interp(z, zr, R[i])
                base = np.array([0.0, yc, z])
                V[i, j] = base + dr * (r + folga + pf[j, 0])
                MID[i, j] = base + dr * (r + folga + esp / 2)
                ANC[i, j] = base + dr * r
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(V[:, 5], axis=0), axis=1))])
        u = s / s[-1]
        if sx < 0:
            u = 1 - u
        UV = reg("faixa", np.repeat(u[:, None], k, 1), np.repeat((1 - vv)[None, :], nth, 0))
        I = grade_idx(nth, k, fecha_v=True)
        Vf = V.reshape(-1, 3)
        Mf = MID.reshape(-1, 3)
        # para fora do miolo da faixa
        a, b, cc = I[:, 0], I[:, 1], I[:, 2]
        cen = (Vf[a] + Vf[b] + Vf[cc]) / 3
        mid = (Mf[a] + Mf[b] + Mf[cc]) / 3
        fn = np.cross(Vf[b] - Vf[a], Vf[cc] - Vf[a])
        out = cen - mid
        # as faces de dentro e de fora: para fora = radial; as tampas: para cima/baixo
        # grade com enrolamento uniforme: decide pela maioria e vira tudo junto
        if (np.einsum("ij,ij->i", fn, out) < 0).mean() > 0.5:
            I = I[:, [0, 2, 1]]
        self.M.add(Vf, UV.reshape(-1, 2), I, ANC.reshape(-1, 3), "faixa", 3.0, 3)

    # ---- alça de ombro (sx +1 esquerda)
    def alca(self, sx):
        c = self.c
        d = self.d["alca"]
        f = self.placas["frente"]
        b = self.placas["costas"]
        zc0 = d["zc"]
        yc0 = self.yc(zc0 + 7)
        # pontas: um pouco abaixo da borda de cima de cada placa
        zf = f["z0"] + f["H"] - d["desce_f"]
        zb = b["z0"] + b["H"] - d["desce_b"]
        pf, _, _ = self.ponto_placa("frente", sx * d["x_f"], zf)
        pb, _, _ = self.ponto_placa("costas", sx * d["x_b"], zb)
        a_f = math.atan2(pf[1] - yc0, pf[2] - zc0)
        a_b = math.atan2(pb[1] - yc0, pb[2] - zc0)
        n = 30
        al = np.linspace(a_f, a_b, n)
        xk = np.interp(al, [a_f, 0.0, a_b], [d["x_f"], d["x_t"], d["x_b"]]) * sx
        # alvo: o tronco e a face de fora das placas
        A0, B0, C0 = c.tris_faixa(zc0 - 5, c.J["Neck"][2] + 3)
        Vo = []
        for nm in ("frente", "costas"):
            V, I = self.placas[nm]["malha_o"]
            Vo.append((V[I[:, 0]], V[I[:, 1]], V[I[:, 2]]))
        A = np.concatenate([A0] + [x[0] for x in Vo])
        B = np.concatenate([B0] + [x[1] for x in Vo])
        C = np.concatenate([C0] + [x[2] for x in Vo])
        O = np.stack([xk, np.full(n, yc0), np.full(n, zc0)], 1)
        Dr = np.stack([np.zeros(n), np.sin(al), np.cos(al)], 1)
        T, I = raios(O, Dr, A, B, C, kmax=14)
        r, ti = camada(T, I, 3.5)
        r = preenche_nan(r[:, None])[:, 0]
        # corpo só (para a âncora dos pesos)
        Tb, Ib = raios(O, Dr, A0, B0, C0)
        rb, _ = camada(Tb, Ib, 3.0)
        rb = preenche_nan(rb[:, None])[:, 0]
        # não corta a quina das placas: máximo corrido e depois suaviza
        rm = r.copy()
        for k in range(1, 3):
            rm = np.maximum(rm, np.maximum(np.roll(r, k), np.roll(r, -k)))
        rm[:2] = r[:2]
        rm[-2:] = r[-2:]
        r = gauss1(rm[:, None], 1.2, 0)[:, 0]
        r = np.maximum(r, gauss1(rm[:, None], 0.6, 0)[:, 0])
        # normal da superfície em cada ponto (triângulo acertado), suavizada
        tn = np.cross(B - A, C - A)
        Nn = np.zeros((n, 3))
        for i in range(n):
            if ti[i] >= 0:
                v = nz(tn[ti[i]])
                Nn[i] = v if v.dot(Dr[i]) > 0 else -v
            else:
                Nn[i] = Dr[i]
        Nn = nz(gauss1(Nn, 2.0, 0) * 0.6 + Dr * 0.4)
        esp = d["esp"]
        w = d["w"]
        path = O + Dr * (r[:, None] + 0.12 + esp / 2)
        anc = O + Dr * rb[:, None]
        T_ = nz(np.gradient(path, axis=0))
        Nn = nz(Nn - T_ * np.einsum("ij,ij->i", Nn, T_)[:, None])
        Bn = np.cross(T_, Nn)
        # perfil (b na largura, n na espessura), anti-horário, cantos redondos
        pr = []
        rc = 0.42
        hw, he = w / 2, esp / 2
        for cxp, cyp, a0 in ((hw - rc, -he + rc, -90), (hw - rc, he - rc, 0), (-hw + rc, he - rc, 90), (-hw + rc, -he + rc, 180)):
            for t in np.linspace(a0, a0 + 90, 3):
                pr.append([cxp + rc * math.cos(math.radians(t)), cyp + rc * math.sin(math.radians(t))])
        pr = np.array(pr)
        k = len(pr)
        P = path[:, None, :] + Bn[:, None, :] * pr[None, :, 0:1] + Nn[:, None, :] * pr[None, :, 1:2]
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        u = np.repeat((s / s[-1])[:, None], k, 1)
        v = np.repeat((0.5 + 0.46 * np.clip(pr[:, 0] / hw, -1, 1))[None, :], n, 0)
        UV = reg("alca", u, v)
        I = grade_idx(n, k, fecha_v=True)
        Vf = P.reshape(-1, 3)
        ctr = np.repeat(path, k, 0)
        a, b2, cc = I[:, 0], I[:, 1], I[:, 2]
        fn = np.cross(Vf[b2] - Vf[a], Vf[cc] - Vf[a])
        out = (Vf[a] + Vf[b2] + Vf[cc]) / 3 - (ctr[a] + ctr[b2] + ctr[cc]) / 3
        # grade com enrolamento uniforme: decide pela maioria e vira tudo junto
        if (np.einsum("ij,ij->i", fn, out) < 0).mean() > 0.5:
            I = I[:, [0, 2, 1]]
        ANC = np.repeat(anc, k, 0)
        self.M.add(Vf, UV.reshape(-1, 2), I, ANC, "alca", 3.0, 4)
        # tampas das pontas
        for fim in (0, -1):
            i = 0 if fim == 0 else n - 1
            ring = P[i]
            cen = path[i]
            Vt = np.vstack([cen[None], ring])
            It = np.array([[0, 1 + a, 1 + (a + 1) % k] for a in range(k)])
            dirn = -T_[i] if fim == 0 else T_[i]
            It = orienta_para(Vt, It, lambda p, dd=dirn: np.tile(dd, (len(p), 1)))
            self.M.add(Vt, reg("alca", np.full(len(Vt), 0.02 if fim == 0 else 0.98), np.full(len(Vt), 0.5)), It,
                       np.tile(anc[i], (len(Vt), 1)), "alca", 3.0, 4)
        # fivela na ponta da frente (por cima da alça)
        i = 2
        self.caixa(path[i] + Nn[i] * (esp / 2 + 0.25), Bn[i], T_[i], Nn[i], (w / 2 + 0.35, 1.5, 0.42), 0.3,
                   "fivela", anc[i], "alca", 3.0, 5, nseg=1)

    # ---- caixa de cantos redondos (eixos ex, ey, ez; meias medidas h; raio r)
    def caixa(self, c, ex, ey, ez, h, r, regiao, anc, grupo, sig, parte, uvfn=None, nseg=2):
        hx, hy, hz = h
        r = min(r, hx * 0.95, hy * 0.95, hz * 0.95)

        def eixo(hh):
            ts = [-hh]
            for t in np.linspace(0, 1, nseg + 1)[1:]:
                ts.append(-hh + r * (1 - math.cos(t * math.pi / 2)))
            mid = np.linspace(-hh + r, hh - r, max(2, int((2 * hh - 2 * r) / 6.0) + 2))[1:-1]
            ts += list(mid)
            for t in np.linspace(0, 1, nseg + 1)[:-1][::-1]:
                ts.append(hh - r * (1 - math.cos(t * math.pi / 2)))
            ts.append(hh)
            return np.unique(np.round(ts, 6))

        gx, gy, gz = eixo(hx), eixo(hy), eixo(hz)
        Vs, UVs, Is = [], [], []
        base = 0
        for ax, sgn in ((0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1)):
            if ax == 0:
                A_, B_ = np.meshgrid(gy, gz, indexing="ij")
                P = np.stack([np.full_like(A_, sgn * hx), A_, B_], -1)
            elif ax == 1:
                A_, B_ = np.meshgrid(gx, gz, indexing="ij")
                P = np.stack([A_, np.full_like(A_, sgn * hy), B_], -1)
            else:
                A_, B_ = np.meshgrid(gx, gy, indexing="ij")
                P = np.stack([A_, B_, np.full_like(A_, sgn * hz)], -1)
            P = P.reshape(-1, 3)
            lim = np.array([hx - r, hy - r, hz - r])
            q = np.clip(P, -lim, lim)
            dd = P - q
            dn = nz(dd)
            dn[np.linalg.norm(dd, axis=1) < 1e-9] = 0
            Q = q + r * dn
            # se a direção é nula (miolo de face), fica onde está
            plano = np.linalg.norm(dd, axis=1) < 1e-9
            Q[plano] = P[plano]
            if uvfn is not None:
                uv = uvfn(Q, ax, sgn, (hx, hy, hz))
            else:
                uv = np.stack([(Q[:, 0] / hx + 1) / 2, (1 - (Q[:, 1] / hy + 1) / 2)], 1)
            Vs.append(Q)
            UVs.append(uv)
            I = grade_idx(A_.shape[0], A_.shape[1]) + base
            Is.append(I)
            base += len(Q)
        V = np.concatenate(Vs)
        UV = np.concatenate(UVs)
        I = np.concatenate(Is)
        I = orienta_para(V, I, lambda p: p)
        W = c[None, :] + V[:, 0:1] * ex[None, :] + V[:, 1:2] * ey[None, :] + V[:, 2:3] * ez[None, :]
        if isinstance(regiao, str):
            UV = reg(regiao, UV[:, 0], UV[:, 1])
        self.M.add(W, UV, I, np.tile(anc, (len(W), 1)), grupo, sig, parte)
        return W

    # ---- porta-carregadores com o carregador para fora
    def bolsas(self):
        d = self.d["bolsa"]
        for x in d["xs"]:
            zc = d["zb"] + d["h"] / 2
            pos, n, anc = self.ponto_placa("frente", x, zc, extra=0.25)
            up = nz(np.array([0, 0, 1.0]) - n * n[2])
            rt = np.cross(up, n)
            hw, hh, hp = d["w"] / 2, d["h"] / 2, d["prof"] / 2
            cen = pos + n * (hp - 0.35)

            def uvb(Q, ax, sgn, h):
                # frente (eixo z local = normal, sinal +): painel da bolsa; o resto: lona lisa
                if ax == 2 and sgn > 0:
                    return np.stack([0.02 + 0.7 * (Q[:, 0] / h[0] + 1) / 2, 0.02 + 0.96 * (1 - (Q[:, 1] / h[1] + 1) / 2)], 1)
                if ax == 0:
                    return np.stack([0.76 + 0.2 * (Q[:, 2] / h[2] + 1) / 2, 0.02 + 0.96 * (1 - (Q[:, 1] / h[1] + 1) / 2)], 1)
                return np.stack([0.76 + 0.2 * (Q[:, 0] / h[0] + 1) / 2, 0.02 + 0.3 * (Q[:, 2] / h[2] + 1) / 2], 1)

            self.caixa(cen, rt, up, n, (hw, hh, hp), 0.7, "bolsa", anc, "placa", 5.0, 6, uvfn=uvb, nseg=2)
            # carregador saindo por cima
            mh = d["pente_sai"]
            ch = cen + up * (hh + mh / 2 - 1.2)

            def uvp(Q, ax, sgn, h):
                if ax == 2:
                    return np.stack([(Q[:, 0] / h[0] + 1) / 2 * 0.7, 1 - (Q[:, 1] / h[1] + 1) / 2], 1)
                return np.stack([0.75 + 0.2 * (Q[:, 2] / h[2] + 1) / 2, 1 - (Q[:, 1] / h[1] + 1) / 2], 1)

            self.caixa(ch, rt, up, n, (hw - 0.75, mh / 2 + 1.2, hp - 0.55), 0.35, "pente", anc, "placa", 5.0, 7,
                       uvfn=uvp, nseg=1)
            # base do carregador (um pouco mais larga)
            self.caixa(ch + up * (mh / 2 + 1.2 + 0.25), rt, up, n, (hw - 0.55, 0.32, hp - 0.4), 0.25, "pente", anc,
                       "placa", 5.0, 7, uvfn=uvp, nseg=1)

    # ---- alça de resgate atrás, em cima
    def resgate(self):
        b = self.placas["costas"]
        zt = b["z0"] + b["H"] - 2.6
        n = 16
        xs = np.linspace(-5.0, 5.0, n)
        pts, nns, ancs = [], [], []
        for x in xs:
            p, nn, a = self.ponto_placa("costas", x, zt, extra=0.35)
            bulge = 2.2 * math.sin(math.pi * (x + 5) / 10) ** 0.8
            pts.append(p + nn * (0.2 + bulge) + np.array([0, 0, 0.8 * math.sin(math.pi * (x + 5) / 10)]))
            nns.append(nn)
            ancs.append(a)
        path = np.array(pts)
        Nn = nz(np.array(nns))
        T_ = nz(np.gradient(path, axis=0))
        Nn = nz(Nn - T_ * np.einsum("ij,ij->i", Nn, T_)[:, None])
        Bn = np.cross(T_, Nn)
        pr = np.array([[1.35, -0.2], [1.35, 0.2], [-1.35, 0.2], [-1.35, -0.2]])
        pr = np.array([[1.4, -0.16], [1.48, 0.0], [1.4, 0.16], [-1.4, 0.16], [-1.48, 0.0], [-1.4, -0.16]])
        k = len(pr)
        P = path[:, None, :] + Bn[:, None, :] * pr[None, :, 0:1] + Nn[:, None, :] * pr[None, :, 1:2]
        u = np.repeat(np.linspace(0, 1, n)[:, None], k, 1)
        v = np.repeat((0.5 + 0.45 * pr[:, 0] / 1.48)[None, :], n, 0)
        UV = reg("debrum", u, v)
        I = grade_idx(n, k, fecha_v=True)
        Vf = P.reshape(-1, 3)
        ctr = np.repeat(path, k, 0)
        a, b2, cc = I[:, 0], I[:, 1], I[:, 2]
        fn = np.cross(Vf[b2] - Vf[a], Vf[cc] - Vf[a])
        out = (Vf[a] + Vf[b2] + Vf[cc]) / 3 - (ctr[a] + ctr[b2] + ctr[cc]) / 3
        # grade com enrolamento uniforme: decide pela maioria e vira tudo junto
        if (np.einsum("ij,ij->i", fn, out) < 0).mean() > 0.5:
            I = I[:, [0, 2, 1]]
        self.M.add(Vf, UV.reshape(-1, 2), I, np.repeat(np.array(ancs), k, 0), "placa", 5.0, 8)

    def faz(self):
        po = self.placa("frente", -1)
        pc = self.placa("costas", +1)
        # malhas das faces de fora (para a alça passar por cima)
        V, UV, I, anc, g, s, parte = self.M.arrays()
        for nm, pid in (("frente", 1), ("costas", 2)):
            sel = np.where(parte == pid)[0]
            # só a face de fora: a primeira metade dos vértices da peça
            m = np.zeros(len(V), bool)
            m[sel[:len(sel) // 2]] = True
            ok = m[I].all(1)
            self.placas[nm]["malha_o"] = (V, I[ok])
        for sx in (1, -1):
            self.faixa(sx)
        for sx in (1, -1):
            self.alca(sx)
        self.bolsas()
        self.resgate()
        V, UV, I, anc, grupo, sig, parte = self.M.arrays()
        tp = parte[I[:, 0]]
        print("   triângulos por peça:", {int(p): int((tp == p).sum()) for p in np.unique(tp)})
        N = normais(V, I, parte)
        Bo, Wo = self.c.pesos(anc, grupo, sig)
        return dict(V=V, N=N, UV=UV, I=I, B=Bo, W=Wo)


DIMS = {
    "m": {
        "frente": dict(W=30.0, H=31.5, z0=111.5, T0=2.4, folga=1.6, folga_min=1.1),
        "costas": dict(W=30.5, H=32.5, z0=112.0, T0=2.4, folga=1.4, folga_min=1.0),
        "faixa": dict(z0=113.0, z1=127.5, th=(38, 142), esp=0.9, folga=0.35),
        "alca": dict(zc=128.0, x_f=6.6, x_t=10.2, x_b=8.2, w=4.6, esp=1.15, desce_f=4.5, desce_b=4.0),
        "bolsa": dict(xs=[-9.2, 0.0, 9.2], zb=113.2, h=11.0, w=8.2, prof=3.0, pente_sai=3.6),
    },
    # personagem: tronco mais estreito (cintura +-11,5 cm, peito +-13,4) e o busto até 15,4 cm para a frente; a placa da
    # frente vai do alto do peito (abaixo da clavícula) até a cintura e passa reta embaixo do busto
    "f": {
        "frente": dict(W=24.0, H=29.0, z0=110.5, T0=2.3, folga=1.5, folga_min=1.0),
        "costas": dict(W=24.5, H=30.0, z0=111.0, T0=2.3, folga=1.3, folga_min=0.9),
        "faixa": dict(z0=111.5, z1=125.0, th=(38, 142), esp=0.85, folga=0.3),
        "alca": dict(zc=125.0, x_f=5.6, x_t=8.8, x_b=7.0, w=4.2, esp=1.1, desce_f=4.0, desce_b=3.8),
        "bolsa": dict(xs=[-7.2, 0.0, 7.2], zb=111.5, h=10.0, w=6.8, prof=2.9, pente_sai=3.3),
    },
}


def arr(a, nd=4):
    return [round(float(x), nd) for x in np.asarray(a).ravel()]


def main():
    D = sys.argv[1]
    out = sys.argv[2]
    chs = ("m", "f")
    for a in sys.argv[3:]:
        if a.startswith("ch="):
            chs = tuple(a[3:].split(","))
    res = {"atlas": ATLAS, "forma": {k: contorno_norm(k, 1.05).tolist() for k in FORMA}, "pecas": {}}
    for k in chs:
        corpo = Corpo(D, k)
        col = Colete(corpo, DIMS[k]).faz()
        res["pecas"]["colete_" + k] = dict(kind=k, surfaces=[dict(
            name="colete", V=arr(col["V"]), N=arr(col["N"]), UV=arr(col["UV"], 5), I=[int(x) for x in col["I"].ravel()],
            B=[int(x) for x in col["B"].ravel()], W=arr(col["W"], 4))])
        print(k, "colete: vértices", len(col["V"]), "triângulos", len(col["I"]))
        if k == "m":
            V, N = no_chao(col["V"], col["N"])
            res["pecas"]["colete_chao"] = dict(kind="chao", surfaces=[dict(
                name="colete", V=arr(V), N=arr(N), UV=arr(col["UV"], 5), I=[int(x) for x in col["I"].ravel()])])
            print("colete do chão: %.2f x %.2f x %.2f m" % tuple(V.max(0) - V.min(0)))
    json.dump(res, open(out, "w"))


def no_chao(V, N, achata=0.3):
    """colete largado no chão: deitado de costas (frente para cima), achatado (sem ninguém dentro), em metros com y
    para cima e o fundo em y = 0 (a malha é em cm com z para cima e a frente para -y)"""
    R = np.array([1.0, -1.0, -1.0])            # meia volta no eixo x: frente para cima, gola para -z
    P = V * R * 0.01
    Nn = N * R
    c = (P.min(0) + P.max(0)) / 2
    P = P - c
    P[:, 1] *= achata
    Nn = nz(Nn * np.array([1.0, 1.0 / achata, 1.0]))
    P[:, 1] -= P[:, 1].min()
    return P, Nn


if __name__ == "__main__":
    main()
