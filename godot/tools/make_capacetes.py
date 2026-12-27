#!/usr/bin/env python3
"""Capacetes nv1, nv2 e nv3 feitos em código, sob medida para os dois personagens (roda no computador, não vai no jogo).

Entrada: o corpo de cada personagem gravado por tools/export_equip.gd (o mesmo de tools/make_equip.py). Saída: JSON com
cada capacete de cada personagem (posição, normal, UV e triângulos no espaço da malha do corpo, em cm; tudo no osso da
cabeça), que tools/build_equip.gd grava em res://assets/equip/capacete<n>_<m|f>.res, e o desenho do casco (elipsoide,
bordas) para tools/make_capacetes_tex.py.

A cabeça é medida com raios saindo de dentro dela: no masculino vale a última batida (cabelo curto, orelhas); na
feminina vale a primeira (o cabelo preso é a própria cabeça: a camada de dentro do coque conta e as de fora, o rabo de
cavalo e as mechas da frente ficam de fora; o shader da cabeça, assets/equip/aperto_capacete.gdshaderinc, aperta para
dentro do casco o que passa dele). Em cima dessa medida entra um elipsoide por octante (semi-eixos diferentes na frente
e atrás, em cima e embaixo: liso, sem quina), ajustado para ficar o mais justo possível sem encostar; ele é a face de
dentro do casco. O cabelo de cima pode ficar até AJUSTE["aperta"] cm para fora dele e, atrás (o coque da personagem),
mais AJUSTE["coque"] cm: o shader aperta. Desenhos próprios:

  nv1 "Leve": casco de corte médio forrado de lona (gomos costurados), faixa elástica, jugular simples de 2 pontas;
  nv2 "Tático": casco de corte alto (recorte nas orelhas) com trilhos laterais, placa de fixação na frente, velcro,
      jugular de 4 pontas e regulagem atrás (catraca);
  nv3 "Pesado": casco grosso de corte total com protetor de nuca em lâminas abertas para fora, conchas nas orelhas e
      viseira fumê levantada presa em dois pivôs (superfície própria "viseira").

    python3 tools/make_capacetes.py <pasta dos dados> <saida.json> [ch=m,f]

ch: personagens a fazer (padrão os dois). Os do chão (capacete<n>_chao) saem junto com o masculino.
"""
import json
import math
import sys

import numpy as np

import make_equip as me
from make_equip import nz, ss

D2R = math.pi / 180.0


# ---------------------------------------------------------------- utilidades
def nelder_mead(f, x0, passo, iters=2500, tol=1e-7):
    """minimiza f (vetor -> número) sem derivada"""
    n = len(x0)
    S = [np.array(x0, float)]
    for i in range(n):
        x = np.array(x0, float)
        x[i] += passo[i]
        S.append(x)
    F = [f(x) for x in S]
    for _ in range(iters):
        o = np.argsort(F)
        S = [S[i] for i in o]
        F = [F[i] for i in o]
        if abs(F[-1] - F[0]) < tol:
            break
        c = np.mean(S[:-1], axis=0)
        xr = c + (c - S[-1])
        fr = f(xr)
        if fr < F[0]:
            xe = c + 2 * (c - S[-1])
            fe = f(xe)
            if fe < fr:
                S[-1], F[-1] = xe, fe
            else:
                S[-1], F[-1] = xr, fr
        elif fr < F[-2]:
            S[-1], F[-1] = xr, fr
        else:
            xc = c + 0.5 * (S[-1] - c)
            fc = f(xc)
            if fc < F[-1]:
                S[-1], F[-1] = xc, fc
            else:
                for i in range(1, len(S)):
                    S[i] = S[0] + 0.5 * (S[i] - S[0])
                    F[i] = f(S[i])
    i = int(np.argmin(F))
    return S[i], F[i]


def carrega(D, k):
    meta = json.load(open(f"{D}/{k}_meta.json"))
    n = meta["n"]
    v = np.fromfile(f"{D}/{k}_v.f32", np.float32).reshape(n, 8)
    P = v[:, :3].astype(float)
    B = np.fromfile(f"{D}/{k}_b.i32", np.int32).reshape(n, 4)
    W = np.fromfile(f"{D}/{k}_w.f32", np.float32).reshape(n, 4).astype(float)
    T = np.fromfile(f"{D}/{k}_t.i32", np.int32).reshape(-1, 3)
    J = {a: np.array(b, float) for a, b in meta["joints"].items()}
    return meta, P, B, W, T, J


def peso(meta, B, W, nomes):
    sel = np.zeros(len(meta["names"]), bool)
    for i, nm in enumerate(meta["names"]):
        for q in nomes:
            if (q.endswith("*") and nm.startswith(q[:-1])) or nm == q:
                sel[i] = True
    return (W * sel[B]).sum(1)


# ---------------------------------------------------------------- a forma do casco (elipsoide por octante)
class Forma:
    """referencial do capacete (centro c, base X para a esquerda do personagem, F para a frente, Z para cima) e os
    semi-eixos da face de dentro: ax (lados), af (frente), ab (trás), azt (em cima), azb (embaixo). A metade de cima é
    superelíptica com expoente nt (2 = elipsoide; maior = copa mais achatada e ombros mais cheios, como capacete)"""

    def __init__(self, c, pitch, roll, ax, af, ab, azt, azb, nt=2.0):
        self.c = np.asarray(c, float)
        self.pitch = float(pitch)
        self.roll = float(roll)
        self.ax, self.af, self.ab, self.azt, self.azb = map(float, (ax, af, ab, azt, azb))
        self.nt = float(nt)
        X = np.array([1.0, 0, 0])
        F = np.array([0, -1.0, 0])
        Z = np.array([0, 0, 1.0])
        a, r = pitch * D2R, roll * D2R
        F1 = F * math.cos(a) + Z * math.sin(a)
        Z1 = Z * math.cos(a) - F * math.sin(a)
        self.X = X * math.cos(r) + Z1 * math.sin(r)
        self.Z = Z1 * math.cos(r) - X * math.sin(r)
        self.F = F1
        self.M = np.stack([self.X, self.F, self.Z], 1)      # local -> mundo (colunas)

    def para_local(self, p):
        return (np.asarray(p, float) - self.c) @ self.M

    def para_mundo(self, q):
        return self.c + np.asarray(q, float) @ self.M.T

    def eixos(self, q):
        A = np.where(q[..., 1] >= 0, self.af, self.ab)
        Zs = np.where(q[..., 2] >= 0, self.azt, self.azb)
        return A, Zs

    def e(self, q):
        """'raio' normalizado do ponto local q (1 = na superfície)"""
        A, Zs = self.eixos(q)
        rh = np.sqrt((q[..., 0] / self.ax) ** 2 + (q[..., 1] / A) ** 2)
        rz = np.abs(q[..., 2] / Zs)
        n = np.where(q[..., 2] >= 0, self.nt, 2.0)
        return (rh ** n + rz ** n) ** (1.0 / n)

    def e_elipse(self, q):
        """o mesmo com a copa elíptica (o elipsoide fica todo dentro da forma: é nele que o cabelo é apertado)"""
        A, Zs = self.eixos(q)
        return np.sqrt((q[..., 0] / self.ax) ** 2 + (q[..., 1] / A) ** 2 + (q[..., 2] / Zs) ** 2)

    def local(self, th, ph, s=1.0):
        """ponto local da superfície (escala s) no ângulo th (0 = frente, +90 = esquerda) e elevação ph (radianos)"""
        th = np.asarray(th, float)
        ph = np.asarray(ph, float)
        A = np.where(np.cos(th) >= 0, self.af, self.ab)
        Zs = np.where(ph >= 0, self.azt, self.azb)
        ex = np.where(ph >= 0, 2.0 / self.nt, 1.0)
        rh = np.abs(np.cos(ph)) ** ex
        rz = np.sign(ph) * np.abs(np.sin(ph)) ** ex
        return np.stack([s * self.ax * np.sin(th) * rh, s * A * np.cos(th) * rh, s * Zs * rz], -1)

    def normal_local(self, q):
        A, Zs = self.eixos(q)
        rh = np.sqrt((q[..., 0] / self.ax) ** 2 + (q[..., 1] / A) ** 2)
        n = np.where(q[..., 2] >= 0, self.nt, 2.0)
        kh = np.maximum(rh, 1e-9) ** (n - 2.0)
        rz = np.abs(q[..., 2] / Zs)
        kz = rz ** (n - 1.0) * np.sign(q[..., 2]) / Zs
        return nz(np.stack([kh * q[..., 0] / self.ax ** 2, kh * q[..., 1] / A ** 2, kz], -1))

    def ponto(self, th, ph, off=0.0):
        """ponto no mundo e normal (para fora) da superfície deslocada 'off' cm pela normal"""
        q = self.local(th, ph)
        n = self.normal_local(q)
        q = q + n * np.asarray(off, float)[..., None] if np.ndim(off) else q + n * off
        return self.para_mundo(q), n @ self.M.T

    def elevacao_z(self, th, z_alvo):
        """elevação ph (rad) em que a superfície no ângulo th fica na altura z_alvo (mundo)"""
        th = np.asarray(th, float)
        lo = np.full(th.shape, -85 * D2R)
        hi = np.full(th.shape, 89.5 * D2R)
        for _ in range(50):
            mid = 0.5 * (lo + hi)
            z = self.para_mundo(self.local(th, mid))[..., 2]
            acima = z > z_alvo
            hi = np.where(acima, mid, hi)
            lo = np.where(acima, lo, mid)
        return 0.5 * (lo + hi)

    def dic(self):
        return dict(c=self.c.tolist(), pitch=self.pitch, roll=self.roll, ax=self.ax, af=self.af, ab=self.ab,
                    azt=self.azt, azb=self.azb, nt=self.nt)

    def maior(self, s):
        """a mesma forma afastada s cm"""
        return Forma(self.c, self.pitch, self.roll, self.ax + s, self.af + s, self.ab + s, self.azt + s, self.azb + s,
                     self.nt)


# ---------------------------------------------------------------- a cabeça medida
# ajuste do casco por personagem: folga sobre a medida, quanto o cabelo de cima pode ser apertado e o aperto a mais atrás
# (o coque da personagem: o casco segue o crânio e o coque é apertado para dentro pelo shader)
AJUSTE = {"m": dict(folga=0.4, aperta=1.5, coque=0.0), "f": dict(folga=0.4, aperta=1.5, coque=3.0)}


class Cabeca:
    def __init__(self, D, k):
        self.k = k
        meta, P, B, W, T, J = carrega(D, k)
        self.meta, self.P, self.T, self.J = meta, P, T, J
        self.brow = J["Bip01_MMiddleEyebrow"]
        self.olho = 0.5 * (J["Bip01_LEye"] + J["Bip01_REye"])
        le, re = J["Bip01_LEye"], J["Bip01_REye"]
        # a personagem tem a cabeça um pouco inclinada para o lado (os olhos e a boca mostram): o capacete acompanha
        self.roll = math.degrees(math.atan2(le[2] - re[2], le[0] - re[0]))
        self.boca = J["Bip01_MBottomLip"]
        cab = peso(meta, B, W, ["Head", "Bip01_*"])
        cabelo = peso(meta, B, W, ["DZH*"])
        if k == "m":
            self.c0 = np.array([0.0, 2.0, self.olho[2]])
        else:
            self.c0 = np.array([self.brow[0], 0.5, self.olho[2]])
        tv = P[T]
        perto = (np.abs(tv - self.c0).max(2) < 24).all(1) & (tv[:, :, 2].min(1) > self.c0[2] - 26)
        # cabeça sem os cachos (os raios passam pelos cachos e batem no couro cabeludo e na pele)
        self.tri_cab = tv[perto & (cab[T].max(1) > 0.2) & (cabelo[T].max(1) < 0.3)]
        # rosto sem os cachos, só da cabeça (para a jugular)
        self.tri_rosto_cab = tv[perto & (cabelo[T].max(1) < 0.2) & (cab[T].min(1) > 0.5)]
        # ponta de baixo do queixo: o ponto mais baixo da cabeça perto do meio, na frente
        lab = J["Bip01_MBottomLip"]
        m = (cab > 0.8) & (cabelo < 0.1) & (np.abs(P[:, 0] - lab[0]) < 1.2) & (P[:, 1] < lab[1] + 4.0) & (P[:, 2] < lab[2])
        i = np.argmin(np.where(m, P[:, 2], 1e9))
        self.queixo = P[i].copy()
        self.cab_w = cab
        self.cabelo_w = cabelo

    def envelope(self, passo_t=4.0, passo_p=3.0):
        """pontos da cabeça vistos do centro: última batida no masculino, primeira na feminina"""
        ths = np.arange(0, 360, passo_t) * D2R
        phs = np.arange(-54, 88.1, passo_p) * D2R
        TH, PH = np.meshgrid(ths, phs, indexing="ij")
        d = np.stack([np.sin(TH) * np.cos(PH), -np.cos(TH) * np.cos(PH), np.sin(PH)], -1).reshape(-1, 3)
        A, B, C = self.tri_cab[:, 0], self.tri_cab[:, 1], self.tri_cab[:, 2]
        O = np.repeat(self.c0[None], len(d), 0)
        Tt, _ = me.raios(O, d, A, B, C, chunk=6, kmax=16)
        if self.k == "m":
            r = np.nanmax(Tt, 1)
        else:
            r = Tt[:, 0]
        ok = np.isfinite(r)
        self.env_dir = d[ok]
        self.env_r = r[ok]
        self.env_p = self.c0 + d[ok] * r[ok, None]
        self.env_ph = PH.ravel()[ok]
        return self.env_p

    def zcorte(self, th):
        """até onde o capacete mais baixo (nv3) desce: frente acima da sobrancelha, lado na ponta da orelha, nuca"""
        zF = self.brow[2] + 1.0
        zS = self.olho[2] - 6.0
        zB = self.olho[2] - 9.0
        a1 = (zF - zB) / 2
        a0 = ((zF + zB) / 2 + zS) / 2
        a2 = ((zF + zB) / 2 - zS) / 2
        return a0 + a1 * np.cos(th) + a2 * np.cos(2 * th)

    def nominal(self):
        """centro de partida: no meio da cabeça na altura em que ela é mais larga"""
        p = self.env_p
        z0 = self.olho[2] + (1.0 if self.k == "m" else 0.5)
        m = np.abs(p[:, 2] - z0) < 1.6
        q = p[m]
        cy = 0.5 * (q[:, 1].min() + q[:, 1].max())
        cx = 0.5 * (q[:, 0].min() + q[:, 0].max()) if self.k == "f" else 0.0
        return np.array([cx, cy, z0])

    def ajusta(self, folga, aperta=0.0, coque=0.0):
        """elipsoide por octante mais justo sobre o envelope (todos os pontos dentro), mais a folga. O centro anda
        pouco em volta do nominal e a inclinação fica pequena (capacete de verdade, não um ovo deitado). 'aperta': o
        cabelo de cima pode ser apertado até tantos cm (o shader do corpo empurra para dentro do casco); 'coque': mais
        tanto atrás, da altura do centro para cima (o coque da personagem)"""
        ph = self.env_ph
        r = self.env_r - aperta * ss(12 * D2R, 32 * D2R, ph)
        if coque > 0.0:
            th_d = np.arctan2(self.env_dir[:, 0], -self.env_dir[:, 1])
            r = r - coque * ss(100 * D2R, 150 * D2R, np.abs(th_d)) * ss(-5 * D2R, 20 * D2R, ph)
        p = self.c0 + self.env_dir * r[:, None]
        th = np.arctan2(p[:, 0] - self.c0[0], -(p[:, 1] - self.c0[1]))
        sel = p[:, 2] >= self.zcorte(th)
        Q = p[sel]
        w = np.cos(self.env_ph[sel]) + 0.15
        cn = self.nominal()
        roll = self.roll

        def custo_eixos(fm_base, la):
            ax, af, ab, azt, azb = np.exp(la[:5])
            nt = 2.0 + 1.0 / (1.0 + math.exp(-la[5]))
            fm = Forma(fm_base.c, fm_base.pitch, roll, ax, af, ab, azt, azb, nt)
            q = fm.para_local(Q)
            e = fm.e(q)
            r = np.linalg.norm(q, axis=1)
            gap = (1 - e) * r
            fora = np.maximum(e - 1, 0) * r
            return float((w * np.maximum(gap, 0)).sum() / w.sum() + 80 * (fora ** 2).mean() + 10 * fora.max())

        best = None
        for dy in (-1.0, 0.0, 1.0):
            for dz in (-1.5, 0.0, 1.5):
                for pitch in (-8.0, -4.0, 0.0, 4.0):
                    base = Forma(cn + np.array([0, dy, dz]), pitch, roll, 9, 11, 11, 12, 10)
                    la0 = np.concatenate([np.log([9.0, 11.0, 11.0, 12.0, 10.0]), [0.0]])
                    la, fx = nelder_mead(lambda v: custo_eixos(base, v), la0, [0.1] * 5 + [1.0], iters=2500)
                    fx += 0.02 * (dy * dy + dz * dz) + 0.002 * pitch * pitch
                    if best is None or fx < best[0]:
                        best = (fx, base, la)
        fx, base, la = best
        ax, af, ab, azt, azb = np.exp(la[:5])
        nt = 2.0 + 1.0 / (1.0 + math.exp(-la[5]))
        fm = Forma(base.c, base.pitch, roll, ax, af, ab, azt, azb, nt)
        e = fm.e(fm.para_local(Q))
        s = max(1.0, float(e.max()))
        fm = Forma(base.c, base.pitch, roll, ax * s + folga, af * s + folga, ab * s + folga, azt * s + folga,
                   azb * s + folga, nt)
        q = fm.para_local(Q)
        self.forma = fm
        self.fit_q = q
        self.fit_gap = (1 - fm.e(q)) * np.linalg.norm(q, axis=1)
        return fm



# ---------------------------------------------------------------- atlas dos capacetes (u0, v0, u1, v1; v para baixo)
ATLAS = {
    "casco1": (0.0, 0.0, 0.5, 0.5),
    "casco2": (0.5, 0.0, 1.0, 0.5),
    "casco3": (0.0, 0.5, 0.5, 1.0),
    "borda1": (0.5, 0.5, 1.0, 0.53125),
    "borda2": (0.5, 0.53125, 1.0, 0.5625),
    "borda3": (0.5, 0.5625, 1.0, 0.59375),
    "forro": (0.5, 0.59375, 0.75, 0.84375),
    "fita": (0.75, 0.59375, 1.0, 0.65625),
    "trilho": (0.75, 0.65625, 1.0, 0.71875),
    "placa": (0.75, 0.71875, 0.875, 0.84375),
    "peca": (0.875, 0.71875, 1.0, 0.84375),
    "concha": (0.5, 0.84375, 0.75, 1.0),
    "pivo": (0.75, 0.84375, 0.875, 0.96875),
}
TEX_PX = 1024
MARGEM = 4.0 / TEX_PX


def reg(nome, u, v):
    u0, v0, u1, v1 = ATLAS[nome]
    u0, v0, u1, v1 = u0 + MARGEM, v0 + MARGEM, u1 - MARGEM, v1 - MARGEM
    return np.stack([u0 + (u1 - u0) * np.asarray(u, float), v0 + (v1 - v0) * np.asarray(v, float)], -1)


# ---------------------------------------------------------------- os três desenhos
# borda: (ângulo em graus a partir da frente, referência "b" sobrancelha / "o" olho, cm acima dela); espelhada
NIVEIS = {
    1: dict(esp=0.85, afasta=0.0, bead=0.16, nh=24, nt=16, faixa=(0.47, 0.6), fita_l=2.0,
            borda=[(0, "b", 2.3), (30, "b", 2.0), (60, "o", 1.6), (90, "o", 0.8), (120, "o", -1.2), (150, "o", -4.4),
                   (180, "o", -5.8)]),
    2: dict(esp=0.95, afasta=0.15, bead=0.2, nh=28, nt=16, fita_l=2.2,
            borda=[(0, "b", 2.6), (30, "b", 2.4), (55, "o", 3.0), (72, "o", 4.6), (90, "o", 5.2), (108, "o", 4.6),
                   (125, "o", 1.6), (150, "o", -2.6), (180, "o", -4.6)]),
    3: dict(esp=1.25, afasta=0.35, bead=0.22, nh=28, nt=18, fita_l=2.5,
            borda=[(0, "b", 1.9), (30, "b", 1.3), (60, "o", -0.6), (90, "o", -5.0), (120, "o", -6.8), (150, "o", -8.4),
                   (180, "o", -8.8)]),
}


def curva(pontos, sig=7.0):
    """função periódica e par do ângulo (graus): liga os pontos (ângulo, valor) de 0 a 180 e suaviza"""
    a = np.array([p[0] for p in pontos], float)
    z = np.array([p[1] for p in pontos], float)
    th = np.arange(-180.0, 180.0, 0.5)
    zz = np.interp(np.abs(th), a, z)
    r = int(sig * 3 / 0.5)
    k = np.exp(-0.5 * ((np.arange(-r, r + 1) * 0.5) / sig) ** 2)
    k /= k.sum()
    pad = np.concatenate([zz[-r:], zz, zz[:r]])
    zs = np.convolve(pad, k, mode="valid")

    def f(t_deg):
        t = (np.asarray(t_deg, float) + 180.0) % 360.0 - 180.0
        return np.interp(t, np.concatenate([th, [180.0]]), np.concatenate([zs, zs[:1]]))
    return f


class Peca:
    """malha de uma superfície: posição, normal, UV e triângulos (anti-horários vistos de fora)"""

    def __init__(self):
        self.V, self.N, self.UV, self.I, self.parte = [], [], [], [], []
        self.n = 0

    def add(self, V, N, UV, I, parte):
        V = np.asarray(V, float).reshape(-1, 3)
        self.V.append(V)
        self.N.append(np.asarray(N, float).reshape(-1, 3))
        self.UV.append(np.asarray(UV, float).reshape(-1, 2))
        self.I.append(np.asarray(I, int).reshape(-1, 3) + self.n)
        self.parte += [parte] * len(V)
        self.n += len(V)

    def arrays(self):
        return (np.concatenate(self.V), np.concatenate(self.N), np.concatenate(self.UV), np.concatenate(self.I),
                np.array(self.parte))


def orienta(V, I, Nref):
    """vira os triângulos para a frente ficar do lado de Nref (média das normais de referência dos 3 vértices)"""
    a, b, c = V[I[:, 0]], V[I[:, 1]], V[I[:, 2]]
    fn = np.cross(b - a, c - a)
    d = Nref[I[:, 0]] + Nref[I[:, 1]] + Nref[I[:, 2]]
    vira = np.einsum("ij,ij->i", fn, d) < 0
    I = I.copy()
    I[vira] = I[vira][:, [0, 2, 1]]
    return I


def grade(nu, nv):
    return me.grade_idx(nu, nv)


# ---------------------------------------------------------------- peças que vão em cima do casco ou do rosto
def fita3d(P, N, Wd, larg, esp, regiao, peca, parte, tampa=True, v0=0.0, v1=1.0):
    """fita de seção retangular ao longo da linha P: N = "cima" da fita (cola na superfície de baixo), Wd = de lado.
    larg pode variar ponto a ponto. Topo com a textura da região (u ao longo, v de um lado a outro), lados e fundo
    pegam a beirada da mesma região"""
    P = np.asarray(P, float)
    n = len(P)
    larg = np.broadcast_to(np.asarray(larg, float), (n,))
    esp = np.broadcast_to(np.asarray(esp, float), (n,))[:, None]
    seg = np.linalg.norm(np.diff(P, axis=0), axis=1)
    sacc = np.concatenate([[0], np.cumsum(seg)])
    u = sacc / max(sacc[-1], 1e-6)
    L = P + Wd * (larg / 2)[:, None]
    R = P - Wd * (larg / 2)[:, None]
    Lt, Rt = L + N * esp, R + N * esp
    lados = [
        (Lt, Rt, N, (v0, v1)),            # topo
        (R, L, -N, (v1, v0)),             # fundo
        (L, Lt, Wd, (v0, v0)),            # lado esquerdo
        (Rt, R, -Wd, (v1, v1)),           # lado direito
    ]
    for A, B, Nn, (va, vb) in lados:
        V = np.stack([A, B], 1).reshape(-1, 3)
        Nv = np.repeat(Nn, 2, 0)
        uv = reg(regiao, np.repeat(u, 2), np.tile([va, vb], n))
        I = orienta(V, grade(n, 2), Nv)
        peca.add(V, Nv, uv, I, parte)
    if tampa:
        for k, sgn in ((0, -1.0), (n - 1, 1.0)):
            t = nz(P[min(k + 1, n - 1)] - P[max(k - 1, 0)]) * sgn
            V = np.array([L[k], R[k], Rt[k], Lt[k]])
            Nv = np.repeat(t[None], 4, 0)
            uv = reg(regiao, np.full(4, u[k]), [v0, v1, v1, v0])
            I = orienta(V, np.array([[0, 1, 2], [0, 2, 3]]), Nv)
            peca.add(V, Nv, uv, I, parte)


def suaviza_linha(P, it=3):
    P = np.array(P, float)
    for _ in range(it):
        Q = P.copy()
        Q[1:-1] = 0.25 * P[:-2] + 0.5 * P[1:-1] + 0.25 * P[2:]
        P = Q
    return P


def reamostra_linha(P, n):
    P = np.asarray(P, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    t = np.linspace(0, d[-1], n)
    return np.stack([np.interp(t, d, P[:, i]) for i in range(3)], 1)


# ---------------------------------------------------------------- o casco
class Casco:
    def __init__(self, cab, nivel):
        self.cab = cab
        self.nivel = nivel
        sp = NIVEIS[nivel]
        self.sp = sp
        self.fi = cab.forma.maior(sp["afasta"])
        self.T = sp["esp"]
        ref = {"b": cab.brow[2], "o": cab.olho[2]}
        self.zb = curva([(a, ref[r] + dz) for a, r, dz in sp["borda"]])
        self.peca = Peca()
        self.visor = Peca()

    # ---- geometria do casco em (ângulo, t): t = 0 no alto, 1 na borda
    def phi_borda(self, th):
        return self.fi.elevacao_z(th, self.zb(np.degrees(th)))

    def abre(self, th, t):
        """o quanto o casco inteiro (dentro e fora) se abre para fora perto da borda (nuca do nv3)"""
        th = np.asarray(th, float)
        t = np.asarray(t, float)
        if self.nivel == 3:
            atras = ss(100 * D2R, 140 * D2R, np.abs(th))
            return 1.3 * ss(0.62, 1.0, t) ** 2 * atras
        return np.zeros(np.broadcast(th, t).shape)

    def relevo(self, th, t):
        """o quanto a face de fora sai além da espessura (desenho de cada nível)"""
        th = np.asarray(th, float)
        t = np.asarray(t, float)
        r = np.zeros(np.broadcast(th, t).shape)
        if self.nivel == 1:
            a, b = self.sp["faixa"]
            r = r + 0.22 * ss(a - 0.012, a + 0.006, t) * (1 - ss(b - 0.006, b + 0.012, t))
        if self.nivel == 3:
            frente = ss(math.cos(62 * D2R), math.cos(38 * D2R), np.cos(th))
            r = r + 0.32 * ss(0.85, 0.93, t) * frente
            atras = ss(105 * D2R, 140 * D2R, np.abs(th))
            r = r + (0.28 * ss(0.735, 0.75, t) + 0.28 * ss(0.865, 0.88, t)) * atras
        return r

    def linhas_t(self):
        nt = self.sp["nt"]
        ts = list(np.linspace(0, 1, nt + 1)[1:])
        extra = [0.985, 0.95]
        if self.nivel == 1:
            a, b = self.sp["faixa"]
            extra += [a - 0.014, a - 0.004, a + 0.008, b - 0.008, b + 0.004, b + 0.014]
        if self.nivel == 2:
            extra += [0.9, 0.86, 0.82]
        if self.nivel == 3:
            extra += [0.83, 0.85, 0.87, 0.89, 0.91, 0.93, 0.725, 0.735, 0.75, 0.76, 0.855, 0.865, 0.88, 0.89]
        ts = np.unique(np.round(np.concatenate([ts, extra]), 4))
        ok = np.concatenate([[True], np.diff(ts) > 0.003])
        return ts[ok]

    def pos(self, th, t, h):
        """ponto e normal (para fora) no casco: h cm pela normal a partir da face de dentro (já com a abertura)"""
        th = np.asarray(th, float)
        t = np.asarray(t, float)
        phr = self.phi_borda(th)
        ph = math.pi / 2 - t * (math.pi / 2 - phr)
        P, N = self.fi.ponto(th, ph, 0.0)
        hh = np.asarray(h, float) + self.abre(th, t)
        return P + N * hh[..., None], N

    def metrica(self, th, t):
        """cm por radiano de ângulo e cm por unidade de t no ponto (para desenhar peças em cm em cima do casco)"""
        e = 1e-3
        a, _ = self.pos(th + e, t, 0.0)
        b, _ = self.pos(th - e, t, 0.0)
        c, _ = self.pos(th, np.minimum(t + e, 1.0), 0.0)
        d, _ = self.pos(th, np.maximum(t - e, 0.0), 0.0)
        gth = np.linalg.norm(a - b, axis=-1) / (2 * e)
        gt = np.linalg.norm(c - d, axis=-1) / (np.minimum(t + e, 1.0) - np.maximum(t - e, 0.0))
        return gth, gt

    def t_de_z(self, th, z):
        """t do casco (face de dentro) na altura z (mundo) no ângulo th"""
        ph = self.fi.elevacao_z(th, z)
        phr = self.phi_borda(th)
        return (math.pi / 2 - ph) / (math.pi / 2 - phr)

    # ---- casco: fora, borda enrolada e forro
    def casco(self):
        sp = self.sp
        nh = sp["nh"]
        T = self.T
        reg_c = "casco%d" % self.nivel
        ts = self.linhas_t()
        nt = len(ts)
        for sg in (1.0, -1.0):
            ths = sg * np.linspace(0, math.pi, nh + 1)
            TH, TT = np.meshgrid(ths, ts, indexing="ij")
            Po, Ni = self.pos(TH, TT, T + self.relevo(TH, TT))
            uv = reg(reg_c, np.abs(TH) / math.pi, TT)
            I = grade(nh + 1, nt)
            polo, npolo = self.pos(np.zeros(1), np.zeros(1), np.full(1, T))
            Vp = np.repeat(polo, nh, 0)
            uvp = reg(reg_c, (np.abs(ths[:-1]) + np.abs(ths[1:])) / 2 / math.pi, np.zeros(nh))
            V = np.concatenate([Po.reshape(-1, 3), Vp])
            UV = np.concatenate([uv.reshape(-1, 2), uvp])
            base = (nh + 1) * nt
            If = np.stack([base + np.arange(nh), np.arange(nh) * nt, (np.arange(nh) + 1) * nt], 1)
            I = np.concatenate([I, If])
            Nref = np.concatenate([Ni.reshape(-1, 3), np.repeat(npolo, nh, 0)])
            I = orienta(V, I, Nref)
            self.peca.add(V, Nref, UV, I, 1)
            # borda enrolada (de fora para dentro, passando pela ponta)
            na = 6
            Pb, Nb = self.pos(ths, np.ones_like(ths), 0.0)
            Pb2, _ = self.pos(ths, np.full_like(ths, 0.995), 0.0)
            m = nz(Pb - Pb2)
            m = nz(m - np.einsum("ij,ij->i", m, Nb)[:, None] * Nb)
            Tb = T + self.relevo(ths, np.ones_like(ths))
            M = Pb + Nb * (Tb / 2)[:, None]
            al = np.linspace(0, math.pi, na + 1)
            Vb, Nbb, UVb = [], [], []
            for j in range(nh + 1):
                rr = Tb[j] / 2 + sp["bead"] * np.sin(al)
                dirs = np.cos(al)[:, None] * Nb[j] + np.sin(al)[:, None] * m[j]
                Vb.append(M[j] + rr[:, None] * dirs)
                Nbb.append(dirs)
                UVb.append(reg("borda%d" % self.nivel, np.full(na + 1, abs(ths[j]) / math.pi), al / math.pi))
            Vb = np.concatenate(Vb)
            Nbb = np.concatenate(Nbb)
            UVb = np.concatenate(UVb)
            Ib = orienta(Vb, grade(nh + 1, na + 1), Nbb)
            self.peca.add(Vb, Nbb, UVb, Ib, 2)
            # forro por dentro (só a faixa de baixo: em cima a cabeça tampa)
            ti = np.linspace(1.0, 0.42, 7)
            TH2, TT2 = np.meshgrid(ths, ti, indexing="ij")
            Pf, Nf = self.pos(TH2, TT2, 0.0)
            uvf = reg("forro", np.abs(TH2) / math.pi, (1.0 - TT2) / (1.0 - 0.42))
            If = orienta(Pf.reshape(-1, 3), grade(nh + 1, len(ti)), -Nf.reshape(-1, 3))
            self.peca.add(Pf.reshape(-1, 3), -Nf.reshape(-1, 3), uvf.reshape(-1, 2), If, 3)

    # ---- placa que acompanha o casco (contorno em cm em volta de (th0, t0))
    def placa(self, th0, t0, contorno, alt, regiao, parte, perfil=None, base=-0.15, sg_th=1.0):
        """contorno: polígono 2D anti-horário em cm (x ao longo do ângulo, y para a borda). alt: altura do topo acima
        da face de fora; perfil(s) (s = 1 na beirada, 0 no meio) multiplica a altura (cúpula)"""
        gth, gt = self.metrica(np.array([th0]), np.array([t0]))
        gth, gt = float(gth[0]), float(gt[0])
        C = np.asarray(contorno, float)
        S = [1.0, 0.985, 0.94, 0.85, 0.7, 0.5, 0.28]
        mn, mx = C.min(0), C.max(0)

        def para(xy):
            th = th0 + sg_th * xy[..., 0] / gth
            t = t0 + xy[..., 1] / gt
            return th, t

        aneis = []
        for s_ in S:
            xy = C * s_
            th, t = para(xy)
            pr = 1.0 if perfil is None else perfil(s_)
            h = self.T + self.relevo(th, t) + alt * pr
            P, N = self.pos(th, t, h)
            aneis.append((P, N, xy))
        n = len(C)
        V = np.concatenate([a[0] for a in aneis])
        Nn = np.concatenate([a[1] for a in aneis])
        XY = np.concatenate([a[2] for a in aneis])
        thc, tc = para(np.zeros((1, 2)))
        hc = self.T + self.relevo(thc, tc) + alt * (1.0 if perfil is None else perfil(0.0))
        Pc, Nc = self.pos(thc, tc, hc)
        V = np.concatenate([V, Pc])
        Nn = np.concatenate([Nn, Nc])
        XY = np.concatenate([XY, np.zeros((1, 2))])
        I = []
        for k in range(len(S) - 1):
            for j in range(n):
                a = k * n + j
                b = k * n + (j + 1) % n
                c = (k + 1) * n + (j + 1) % n
                d = (k + 1) * n + j
                I += [[a, b, c], [a, c, d]]
        ci = len(V) - 1
        k = len(S) - 1
        for j in range(n):
            I.append([k * n + j, k * n + (j + 1) % n, ci])
        I = orienta(V, np.array(I), Nn)
        uv = reg(regiao, (XY[:, 0] - mn[0]) / (mx[0] - mn[0]), (XY[:, 1] - mn[1]) / (mx[1] - mn[1]))
        self.peca.add(V, Nn, uv, I, parte)
        # parede: do topo da beirada até um pouco abaixo da face de fora
        th, t = para(C)
        h_top = self.T + self.relevo(th, t) + alt * (1.0 if perfil is None else perfil(1.0))
        Ptop, N0 = self.pos(th, t, h_top)
        Pbot, _ = self.pos(th, t, self.T + self.relevo(th, t) + base)
        Ce = np.vstack([C, C[:1]])
        Ptop = np.vstack([Ptop, Ptop[:1]])
        Pbot = np.vstack([Pbot, Pbot[:1]])
        cen = Pc[0]
        fora = nz((Ptop + Pbot) / 2 - cen)
        fora = nz(fora - np.einsum("ij,ij->i", fora, np.vstack([N0, N0[:1]]))[:, None] * np.vstack([N0, N0[:1]]))
        Vw = np.stack([Ptop, Pbot], 1).reshape(-1, 3)
        Nw = np.repeat(fora, 2, 0)
        per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Ce, axis=0), axis=1))])
        uvw = reg(regiao, np.repeat(per / per[-1], 2), np.tile([0.985, 1.0], len(Ce)))
        Iw = orienta(Vw, grade(len(Ce), 2), Nw)
        self.peca.add(Vw, Nw, uvw, Iw, parte + 1)

    # ---- jugular
    def rosto_raio(self, O, D):
        """última batida no rosto (sem os cachos) a partir de O na direção D"""
        cb = self.cab
        T, _ = me.raios(O, D, cb.tri_rosto_cab[:, 0], cb.tri_rosto_cab[:, 1], cb.tri_rosto_cab[:, 2], chunk=16, kmax=8)
        return np.nanmax(T, 1)

    def encosta(self, P, folga):
        """empurra os pontos da linha para fora do rosto (folga cm), olhando de um eixo dentro da cabeça"""
        cb = self.cab
        O = np.array([cb.queixo[0], cb.queixo[1] + 6.0, 0.0])
        Os = np.repeat(O[None], len(P), 0)
        Os[:, 2] = np.clip(P[:, 2], cb.queixo[2] + 1.5, cb.olho[2])
        D = nz(P - Os)
        r = self.rosto_raio(Os, D)
        d = np.linalg.norm(P - Os, axis=1)
        precisa = np.isfinite(r) & (d < r + folga)
        P = P.copy()
        P[precisa] = Os[precisa] + D[precisa] * (r[precisa] + folga)[:, None]
        return P

    def jugular(self):
        sp = self.sp
        cb = self.cab
        larg = sp["fita_l"]
        esp = 0.16
        xm = cb.queixo[0]
        for sg in (1.0, -1.0):
            pontas = []
            if self.nivel == 2:
                pontas = [(sg * 62 * D2R, 0.97), (sg * 122 * D2R, 0.97)]
            elif self.nivel == 1:
                pontas = [(sg * 92 * D2R, 0.96)]
            else:
                pontas = [(sg * 84 * D2R, 0.94)]
            junta = None
            jz = cb.queixo[2] + (6.0 if self.nivel == 2 else 4.0)
            # ponto da mandíbula (embaixo da orelha, um pouco para a frente)
            mas = cb.J["Bip01_LMasseter"] if sg > 0 else cb.J["Bip01_RMasseter"]
            Jt = np.array([mas[0] + sg * 0.8, mas[1] + 0.8, jz])
            for (tha, ta) in pontas:
                A, NA = self.pos(np.array([tha]), np.array([ta]), np.array([-0.15]))
                A = A[0]
                # desce do casco até a junta
                K = [A, A + np.array([0, 0, -1.5]) + sg * np.array([0.25, 0, 0]), 0.5 * (A + Jt) + sg * np.array([0.6, 0, 0]), Jt]
                L = reamostra_linha(suaviza_linha(reamostra_linha(np.array(K), 14), 2), 18)
                L = suaviza_linha(self.encosta(L, 0.22), 2)
                self._fita_rosto(L, larg, esp)
                junta = Jt
            # da junta até o meio, embaixo do queixo
            q = cb.queixo
            K = [junta, np.array([xm + sg * 3.2, q[1] + 1.2, q[2] - 0.2]), np.array([xm, q[1] + 0.6, q[2] - 0.55])]
            L = reamostra_linha(suaviza_linha(reamostra_linha(np.array(K), 12), 2), 16)
            L = suaviza_linha(self.encosta(L, 0.22), 2)
            w = larg if self.nivel != 3 else np.linspace(larg, 3.6, len(L))
            self._fita_rosto(L, w, esp)
            # fivela na junta (nv2) ou do lado esquerdo (nv1)
            if self.nivel == 2 or (self.nivel == 1 and sg > 0):
                self._fivela(junta if self.nivel == 2 else L[len(L) // 3], L, larg)

    def _fita_rosto(self, L, larg, esp):
        cb = self.cab
        O = np.array([cb.queixo[0], cb.queixo[1] + 6.0, 0.0])
        Os = np.repeat(O[None], len(L), 0)
        Os[:, 2] = np.clip(L[:, 2], cb.queixo[2] + 1.5, cb.olho[2])
        up = nz(L - Os)
        tg = nz(np.gradient(L, axis=0))
        up = nz(up - np.einsum("ij,ij->i", up, tg)[:, None] * tg)
        Wd = nz(np.cross(tg, up))
        fita3d(L - up * 0.05, up, Wd, larg, esp, "fita", self.peca, 10)

    def _fivela(self, c, L, larg):
        cb = self.cab
        i = int(np.argmin(np.linalg.norm(L - c, axis=1)))
        i = min(max(i, 1), len(L) - 2)
        tg = nz(L[i + 1] - L[i - 1])
        O = np.array([cb.queixo[0], cb.queixo[1] + 6.0, np.clip(L[i][2], cb.queixo[2] + 1.5, cb.olho[2])])
        up = nz(L[i] - O)
        up = nz(up - up.dot(tg) * tg)
        Wd = nz(np.cross(tg, up))
        P = np.array([L[i] - tg * 1.6, L[i] + tg * 1.6]) + up * 0.12
        fita3d(P, np.repeat(up[None], 2, 0), np.repeat(Wd[None], 2, 0), larg + 0.5, 0.45, "peca", self.peca, 12)

    # ---- detalhes de cada nível
    def detalhes(self):
        cb = self.cab
        if self.nivel == 2:
            # trilhos dos lados, acompanhando o recorte da borda
            for sg in (1.0, -1.0):
                ths = sg * np.linspace(40, 136, 40) * D2R
                gth, gt = self.metrica(ths, np.full_like(ths, 0.95))
                tc = 1.0 - (0.35 + 1.1) / gt
                h = self.T + self.relevo(ths, tc)
                P, N = self.pos(ths, tc, h - 0.08)
                P2, _ = self.pos(ths, tc - 0.02, h - 0.08)
                Wd = nz(P2 - P)
                Wd = nz(Wd - np.einsum("ij,ij->i", Wd, N)[:, None] * N)
                s_ = np.linspace(0, 1, len(ths))
                ponta = ss(0.0, 0.05, s_) * ss(0.0, 0.05, 1.0 - s_)
                fita3d(P, N, Wd, 2.0 + 0.2 * ponta, 0.5 * (0.45 + 0.55 * ponta), "trilho", self.peca, 20)
            # placa de fixação na frente (para equipamento), três parafusos na textura
            C = me.canto_redondo(np.array([[-3.6, -2.4], [3.6, -2.4], [3.6, 2.0], [-3.6, 2.0]]), [1.3, 1.3, 0.8, 0.8], 4)
            C = me.reamostra(C, 40)[:, ::1]
            tz = self.t_de_z(np.array([0.0]), cb.brow[2] + 5.2)[0]
            self.placa(0.0, tz, C, 0.42, "placa", 30)
        if self.nivel == 3:
            # conchas das orelhas (cúpula achatada)
            for sg in (1.0, -1.0):
                ze = cb.olho[2] - 1.8
                th = sg * 92 * D2R
                t0 = self.t_de_z(np.array([th]), ze)[0]
                C = me.reamostra(np.stack([4.0 * np.cos(np.linspace(0, 2 * np.pi, 40, endpoint=False)),
                                           4.6 * np.sin(np.linspace(0, 2 * np.pi, 40, endpoint=False))], 1), 40)
                self.placa(th, t0, C, 0.95, "concha", 40, perfil=lambda s_: 1.0 - 0.55 * ss(0.55, 1.0, s_) ** 1.5,
                           sg_th=sg)
            self.viseira()

    def viseira(self):
        """viseira fumê levantada em cima da testa, presa em dois pivôs dos lados (superfície 'viseira')"""
        nth, ntt = 40, 8
        th = np.linspace(-1, 1, nth + 1)
        TH = th * 86 * D2R
        a = np.abs(th)
        t_cima = 0.17 + 0.30 * a ** 3
        t_baixo = 0.60 - 0.12 * a ** 2
        V, N, UV = [], [], []
        for j in range(nth + 1):
            tt = np.linspace(t_cima[j], t_baixo[j], ntt + 1)
            thj = np.full_like(tt, TH[j])
            h = self.T + self.relevo(thj, tt) + 0.7 + 0.25 * np.sin(np.linspace(0, math.pi, ntt + 1))
            P, Nn = self.pos(thj, tt, h)
            V.append(P)
            N.append(Nn)
            UV.append(np.stack([np.full(ntt + 1, (th[j] + 1) / 2), np.linspace(0, 1, ntt + 1)], 1))
        V = np.concatenate(V)
        N = np.concatenate(N)
        UV = np.concatenate(UV)
        I = orienta(V, grade(nth + 1, ntt + 1), N)
        self.visor.add(V, N, UV, I, 50)
        # pivôs (discos) nas pontas
        for sg in (1.0, -1.0):
            thp = sg * 88 * D2R
            tp = 0.5 * (0.47 + 0.48)
            C = np.stack([1.7 * np.cos(np.linspace(0, 2 * np.pi, 24, endpoint=False)),
                          1.7 * np.sin(np.linspace(0, 2 * np.pi, 24, endpoint=False))], 1)
            self.placa(thp, tp, C, 0.55, "pivo", 60, perfil=lambda s_: 1.0 - 0.3 * ss(0.7, 1.0, s_), sg_th=sg)

    def faz(self, com_jugular=True):
        self.casco()
        if com_jugular:
            self.jugular()
        self.detalhes()
        out = []
        for nome, pc in (("capacete", self.peca), ("viseira", self.visor)):
            if pc.n == 0:
                continue
            V, N, UV, I, parte = pc.arrays()
            Nn = me.normais(V, I, parte)
            ruim = np.einsum("ij,ij->i", Nn, N) < 0.3
            Nn[ruim] = N[ruim]
            out.append(dict(name=nome, V=V, N=Nn, UV=UV, I=I))
        return out

    def squash(self):
        """parâmetros do shader que aperta o cabelo para dentro deste casco: elipsoide (copa elíptica, cabe dentro da
        forma) um pouco menor que a face de dentro, e a borda como elevação nesse elipsoide em série de cossenos"""
        fi = self.fi
        enc = 0.35
        el = fi.maior(-enc)
        th = np.linspace(-math.pi, math.pi, 181)
        pb, _ = fi.ponto(th, self.phi_borda(th), 0.0)
        q = el.para_local(pb)
        A, Zs = el.eixos(q)
        n = np.stack([q[:, 0] / el.ax, q[:, 1] / A, q[:, 2] / Zs], 1)
        e = np.linalg.norm(n, axis=1)
        the = np.arctan2(n[:, 0], n[:, 1])
        phe = np.arcsin(np.clip(n[:, 2] / e, -1, 1))
        M = np.stack([np.cos(k * the) for k in range(6)], 1)
        coef, *_ = np.linalg.lstsq(M, phe, rcond=None)
        return dict(c=fi.c.tolist(), M=fi.M.tolist(), eixos=[el.ax, el.af, el.ab, el.azt, el.azb],
                    borda=coef.tolist(), fora=1.0 + (self.T + self.sp["bead"]) / 10.0)


def no_chao(sup):
    """capacete largado no chão, apoiado na borda (inclina até a borda encostar na frente e atrás), em metros com y
    para cima, o ponto mais baixo em y = 0 e a frente para +z"""
    R = np.array([[1.0, 0, 0], [0, 0, 1.0], [0, -1.0, 0]])     # malha (x, y costas, z cima) -> (x, z cima, -y)
    c0 = np.concatenate([g["V"] for g in sup]).mean(0)
    todos = (np.concatenate([g["V"] for g in sup]) - c0) @ R.T * 0.01
    def giro(a):
        ca, sa = math.cos(a), math.sin(a)
        return np.array([[1, 0, 0], [0, ca, -sa], [0, sa, ca]])

    def dif(a):
        Q = todos @ giro(a).T
        return Q[Q[:, 2] > 0, 1].min() - Q[Q[:, 2] <= 0, 1].min()

    # a menor inclinação (a partir de em pé) que deixa a borda encostando na frente e atrás
    angs = np.radians(np.linspace(0, 45, 181))
    a_ok = 0.0
    for sg in (1.0, -1.0):
        d = [dif(sg * a) for a in angs]
        for i in range(1, len(angs)):
            if np.sign(d[i]) != np.sign(d[i - 1]):
                if a_ok == 0.0 or angs[i] < abs(a_ok):
                    a_ok = sg * angs[i]
                break
    melhor = (0.0, giro(a_ok))
    M = melhor[1] @ R
    Q = todos @ melhor[1].T
    print("  no chão: inclinado %.1f graus" % math.degrees(math.atan2(melhor[1][2, 1], melhor[1][1, 1])))
    off = np.array([-(Q[:, 0].min() + Q[:, 0].max()) / 2, -Q[:, 1].min(), -(Q[:, 2].min() + Q[:, 2].max()) / 2])
    out = []
    for g in sup:
        out.append(dict(name=g["name"], V=(g["V"] - c0) @ M.T * 0.01 + off, N=g["N"] @ M.T, UV=g["UV"], I=g["I"]))
    return out


def arr(a, nd=4):
    return [round(float(x), nd) for x in np.asarray(a).ravel()]


def main():
    D = sys.argv[1]
    out = sys.argv[2]
    chs = ("m", "f")
    for a in sys.argv[3:]:
        if a.startswith("ch="):
            chs = tuple(a[3:].split(","))
    res = {"atlas": ATLAS, "formas": {}, "pecas": {}}
    for k in chs:
        cab = Cabeca(D, k)
        cab.envelope()
        cab.ajusta(**AJUSTE[k])
        print(k, "forma", {a: (np.round(b, 2).tolist() if isinstance(b, list) else round(b, 2)) for a, b in cab.forma.dic().items()})
        res["formas"][k] = cab.forma.dic()
        for nv in (1, 2, 3):
            cs = Casco(cab, nv)
            sup = cs.faz()
            pc = dict(kind=k, surfaces=[dict(name=g["name"], V=arr(g["V"]), N=arr(g["N"]), UV=arr(g["UV"], 5),
                                             I=[int(x) for x in g["I"].ravel()]) for g in sup])
            pc["meta"] = {"squash": cs.squash()}
            res["pecas"]["capacete%d_%s" % (nv, k)] = pc
            print(k, "capacete%d:" % nv, ", ".join("%s %d vért. %d tri." % (g["name"], len(g["V"]), len(g["I"])) for g in sup))
            if k == "m":
                # o do chão: sem a jugular, apoiado na borda
                sup = no_chao(Casco(cab, nv).faz(com_jugular=False))
                res["pecas"]["capacete%d_chao" % nv] = dict(kind="chao", surfaces=[
                    dict(name=g["name"], V=arr(g["V"]), N=arr(g["N"]), UV=arr(g["UV"], 5),
                         I=[int(x) for x in g["I"].ravel()]) for g in sup])
    json.dump(res, open(out, "w"))


if __name__ == "__main__":
    main()
