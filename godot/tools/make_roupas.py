#!/usr/bin/env python3
"""Caimento das roupas do personagem masculino e da personagem feminina (roda no computador, não vai no jogo).

Entrada: a pele do personagem exportada por tools/export_corpo.gd (posição/normal de descanso em cm, osso principal e
posição nas medidas de referência do outfit.gd). Saída: para cada peça (camiseta de manga curta e comprida, cada corte de
calça) a posição do pano em cima de cada vértice da pele (deslocamento + normal do pano) e a lista dos vértices da pele que
ficam escondidos dentro da peça. tools/build_roupas.gd transforma isso nas malhas prontas (res://assets/outfit/malhas/).

O pano não copia a pele:
  1. sai da pele pela normal (folga), mas nunca mais que metade do vão até a parte do corpo da frente (axila, entre as
     coxas, rego), para um lado do pano não entrar no outro;
  2. em cada fatia do tronco (ou de cada braço/perna, em volta do osso) passa por fora do corpo como um elástico que
     atravessa os vãos estreitos (gomos da barriga, peito, coluna, bumbum) e cai do peito/das costas/da coxa para baixo
     como pano pendurado (só pode fechar um pouco por centímetro que desce);
  3. esse empurrão para fora só vale onde o pano fica pendurado ou atravessa um vão: em cima dos ombros o pano está
     apoiado, e se o caminho para fora passa pelo braço ou pela outra perna ele para antes;
  4. a camiseta fica sempre por fora de todas as calças e tudo é alisado.

    python3 tools/make_roupas.py corpo.json caimento.json [--ch=f] [--chaves=lista.json]

A personagem feminina (--ch=f, corpo de tools/export_corpo.gd --ch=f) usa os mesmos cortes nas medidas de referência e
o caimento dela (CFG["f"]): pano mais solto (mais afastado da pele, pendurado do busto: o sutiã e o contorno dos seios
não aparecem marcados), só as peças que ela usa e o cabelo fora das contas de vão.
As peças dela são as chaves que tools/export_corpo.gd junta do catálogo do outfit.gd ("chaves" no corpo.json: o "corte"
de cada peça "g":"f", as variantes por dentro do cano e as de iniciante); --chaves= troca por outra lista (JSON: lista de
chaves ou objeto com listas). Os cortes dela vêm na chave (mesma gramática do outfit.gd corte_cam/corte_cal):
    camiseta_<manga>[_b<barra>][_g<v|u|q|a><n>][_j|_x]     manga 0 = sem manga (cava de regata)
    calca_<barra>_<solta>_<dentro>[_w<cós>][_j|_l][_f<flare>]
O masculino continua com as chaves de sempre (PANTS_CUTS e CFG["m"]["camisetas"]): sem token, as contas de sempre.
"""
import json
import sys

import numpy as np

HEM = 93.0          # barra da camiseta (cm, medidas de referência; no corpo novo 88 deixava a camiseta comprida)
WAIST = 110.0       # cós da calça
CUFF = 9.5          # barra da calça
SLEEVE = 19.0       # manga curta
OFF_N = 0.45        # afastamento mínimo do pano (cm, na direção da normal da pele)
GOLA_MIN = 137.0    # o fundo de um decote nunca fica abaixo disso (o bojo do sutiã dela começa logo embaixo)

TORSO = {"Hips", "Spine", "Spine1", "Spine2", "Neck", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm",
         "LeftUpLeg", "RightUpLeg"}
LEGS = {"Hips", "Spine", "Spine1", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"}

# caimento de cada personagem. "m" = os números de sempre (as malhas prontas do masculino saíram deles); "f" = mais solta
CFG = {
    "m": {
        "off_n": OFF_N,                 # afastamento mínimo pela normal
        "cam_off": 0.0,                 # a mais no afastamento do tronco da camiseta
        "manga_off": 0.0,               # a mais nas mangas
        "eixo_z": (95.0, 145.0),        # fatias do tronco para o eixo (z real)
        "topo": 160.0,                  # a = 0 do pano do tronco (z real, acima do pescoço)
        "queda": (0.24, 0.08),          # quanto o pano do tronco fecha por cm que desce (frente, costas)
        "ponte": 9.0,                   # vão mais largo que o pano do tronco atravessa (cm)
        "teto": (2.0, 5.5),             # máximo do pano pendurado do tronco (frente, costas)
        "sig_a": 6.0,
        "manga": (0.25, 2.5, 0.2, 2.0),  # pano pendurado da manga: (queda, máximo) do braço e do antebraço
        "cortina": None,                # frente pendurada do busto (só a feminina, ver cortina())
        "cal_off": 0.0,                 # a mais no afastamento da calça
        "quadril_teto": 3.0,            # pano pendurado do bumbum (calça)
        "perna_teto": 3.0,
        "perna_queda": 0.14,
        "calcas": None,                 # None = PANTS_CUTS
        "camisetas": ((19.0, False), (19.0, True), (51.0, False), (51.0, True)),
        "sem_cabelo": False,            # o cabelo (ossos DZH*) não conta nos vãos
        "dobras": False,                # o pano não copia a pele dobrada (bordas do sutiã, alças), ver alisa_dobras()
    },
    "f": {
        "off_n": 0.6,
        "cam_off": 0.75,
        "manga_off": 0.2,
        "eixo_z": (95.0, 140.0),
        "topo": 158.0,
        "queda": (0.1, 0.07),
        "ponte": 12.0,
        "teto": (6.0, 5.5),
        "sig_a": 6.0,
        "manga": (0.6, 1.3, 0.35, 1.3),
        # a frente cai do busto: fecha "queda" cm por cm que desce, atravessa vãos de até "ponte" cm entre os seios e
        # fica no máximo "teto" cm na frente da pele
        "cortina": {"queda": 0.22, "ponte": 22.0, "teto": 7.5},
        "cal_off": 0.45,
        "apara": 2.0,                   # calça: pele escondida sem triângulo tirado que chegue na borda (apara())
        # calça solta por dentro do cano alto: justa como a skinny até perto de "cano" cm (o cano do coturno vai a 23,7
        # atrás) e só estufa acima dele
        "cano": 26.0,
        # boca larga (pantacourt, pantalona, flare, short): perto da barra a pele fica onde o pano passa a mais de
        # "boca_pele" cm dela (pela boca aparecia o fim serrilhado da pele escondida)
        "boca_pele": 2.5,
        "quadril_teto": 3.5,
        "perna_teto": 3.0,
        "perna_queda": 0.12,
        # sem a lista de chaves no corpo.json (export_corpo.gd antigo): só a roupa de iniciante
        "calcas": ((9.5, 1.0, False),),
        "camisetas": ((50.0, False),),  # o punho dela fica antes da mão (o pulso dela é mais curto)
        "sem_cabelo": True,
        "dobras": True,
        # blusa justa ("j" na chave): perto do corpo (mais de 1 cm sobre o sutiã: alisa_dobras ainda esconde o relevo do
        # bojo e da faixa) e sem a frente pendurada do busto; solta ("x"): mais longe do corpo, caindo mais reto
        "ajuste": {
            "j": {"cam_off": 0.45, "queda": (0.35, 0.25), "teto": (1.5, 1.5), "cortina": None, "manga_off": 0.0,
                  "manga": (0.8, 0.6, 0.5, 0.6), "manga_abre": 0.25},
            "x": {"cam_off": 1.6, "queda": (0.06, 0.05), "teto": (8.5, 7.5), "manga_off": 0.5,
                  "cortina": {"queda": 0.14, "ponte": 24.0, "teto": 10.0}, "manga": (0.4, 2.2, 0.25, 2.0),
                  "manga_abre": 1.1},
        },
        # calça justa ("j": legging, skinny): sem pano pendurado (o elástico ainda passa por cima do rego) e sem folga no
        # quadril e na canela; larga ("l": pantalona): cai reta do quadril até o pé
        "tipo": {
            "j": {"cal_off": 0.0, "quadril_teto": 0.0, "perna_teto": 0.0, "perna_queda": 0.0, "cal_folga": 0.3},
            "l": {"perna_teto": 9.0, "perna_queda": 0.03},
        },
    },
}
C = CFG["m"]


def ss(a, b, x):
    t = np.clip((np.asarray(x, dtype=float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def nz(v):
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-9)


def limb(b):
    """0 tronco/cabeça, 1/2 braço esquerdo/direito, 3/4 perna esquerda/direita"""
    side = 0 if b.startswith("Left") else (1 if b.startswith("Right") else -1)
    if side < 0:
        return 0
    if "Arm" in b or "Hand" in b:
        return 1 + side
    if "Leg" in b or "Foot" in b or "Toe" in b:
        return 3 + side
    return 0


def smax(a, b, k=1.5):
    """máximo liso (cantos arredondados de k cm)"""
    h = min(max(0.5 + 0.5 * (a - b) / k, 0.0), 1.0)
    return b + (a - b) * h + k * h * (1.0 - h)


# ---------------------------------------------------------------- cortes (gramática das chaves)
# cópia do outfit.gd corte_cam()/corte_cal(): o sufixo da chave da malha pronta ("corte" no catálogo). Token que falta =
# o valor de sempre (as chaves do masculino não têm tokens novos e caem nas contas de antes)
def corte_cam(s):
    """camiseta: "<manga>[_recorte][_b<barra>][_g<v|u|q|a><n>][_j|_x]" (com ou sem o "camiseta_" na frente) ->
    slv (manga, cm do ombro; 0 = sem manga), barra (z da barra), gola ("" careca; "v", "u", "q" com o fundo da frente em
    z = gola_n; "a" alta, gola_n cm acima da careca), ajuste ("" | "j" justa | "x" solta), recorte"""
    if s.startswith("camiseta_"):
        s = s[len("camiseta_"):]
    p = [k for k in s.split("_") if k]
    d = {"slv": float(p[0]), "barra": HEM, "gola": "", "gola_n": 0.0, "ajuste": "", "recorte": False}
    for t in p[1:]:
        if t == "recorte":
            d["recorte"] = True
        elif t == "j" or t == "x":
            d["ajuste"] = t
        elif t.startswith("b") and len(t) > 1:
            d["barra"] = float(t[1:])
        elif t.startswith("g") and len(t) > 2:
            d["gola"] = t[1]
            d["gola_n"] = float(t[2:])
    return d


def corte_cal(s):
    """calça: "<barra>_<solta>_<dentro>[_w<cós>][_j|_l][_f<flare>]" (com ou sem o "calca_" na frente) -> cuff (z da
    barra), solta, dentro (por dentro do cano do calçado), cos (z do cós), tipo ("" | "j" justa | "l" larga), flare (cm que
    a barra abre do joelho para baixo)"""
    if s.startswith("calca_"):
        s = s[len("calca_"):]
    p = [k for k in s.split("_") if k]
    d = {"cuff": float(p[0]), "solta": float(p[1]), "dentro": p[2] == "1", "cos": WAIST, "tipo": "", "flare": 0.0}
    for t in p[3:]:
        if t == "j" or t == "l":
            d["tipo"] = t
        elif t.startswith("w") and len(t) > 1:
            d["cos"] = float(t[1:])
        elif t.startswith("f") and len(t) > 1:
            d["flare"] = float(t[1:])
    return d


def gola_z(q, P):
    """altura da gola em (x, y) (igual ao outfit.gd): careca = a de sempre; v/u/q descem só na frente, até |x| 7,5 (a alça
    do sutiã, em |x| 8 a 14 no alto do ombro, fica coberta), com o fundo nunca abaixo de GOLA_MIN; a = gola alta (sobe no
    pescoço)"""
    collar = 150.2 + 0.085 * q[0] * q[0] - 2.6 * float(ss(-2.0, -9.0, q[1]))
    g = P["gola"]
    if g == "a":
        return collar + P["gola_n"]
    if g not in ("v", "u", "q"):
        return collar
    z0 = max(P["gola_n"], GOLA_MIN)
    ax = abs(float(q[0]))
    if g == "v":
        line = z0 + (153.5 - z0) * ax / 7.5
    elif g == "u":
        line = z0 + (153.5 - z0) * (ax / 7.5) ** 2
    else:
        line = z0 if ax < 6.5 else z0 + (ax - 6.5) * 12.0
    return collar - float(ss(-1.0, -6.0, q[1])) * max(0.0, collar - line)


def cava(q, b, t):
    """sem manga (igual ao outfit.gd): no ombro fica |x| até 14,5 cm (alças e lado do sutiã cobertos), abrindo 0,3 cm por cm
    que desce; debaixo do braço corta em z 140,5; no braço só o comecinho (t < 1)"""
    xc = 14.5 + 0.3 * max(0.0, 151.0 - float(q[2]))
    if b.endswith("Arm"):
        return min(xc - abs(float(q[0])), 1.0 - t)
    return smax(xc - abs(float(q[0])), 140.5 - float(q[2]))


# ---------------------------------------------------------------- corpo
class Corpo:
    def __init__(self, path):
        d = json.load(open(path))
        self.chaves = d.get("chaves")       # peças a fazer (só na feminina: tools/export_corpo.gd junta do catálogo)
        self.names = d["names"]
        self.J = {k: np.array(v, dtype=float) for k, v in d["joints"].items()}
        S = d["surfaces"]
        self.counts = [len(s["pos"]) // 3 for s in S]
        self.P = np.concatenate([np.array(s["pos"], float).reshape(-1, 3) for s in S])
        self.N = np.concatenate([np.array(s["nrm"], float).reshape(-1, 3) for s in S])
        self.Q = np.concatenate([np.array(s["ref"], float).reshape(-1, 3) for s in S])
        self.dom = np.concatenate([np.array(s["dom"], int) for s in S])
        tris = []
        o = 0
        for s, c in zip(S, self.counts):
            tris.append(np.array(s["idx"], int).reshape(-1, 3) + o)
            o += c
        self.tri = np.concatenate(tris)
        self.bname = np.array([self.names[b] for b in self.dom])
        # solda por posição (a mesma chave do outfit.gd): vértices repetidos nas costuras da textura viram um nó só
        keys = np.round(self.P * 20.0).astype(np.int64)
        _, first, inv = np.unique(keys, axis=0, return_index=True, return_inverse=True)
        self.node = inv.ravel()
        self.nn = len(first)
        self.NP = self.P[first]
        self.NQ = self.Q[first]
        self.Nbone = self.bname[first]
        self.limb = np.array([limb(b) for b in self.Nbone])
        nsum = np.zeros((self.nn, 3))
        np.add.at(nsum, self.node, self.N)
        self.NN = nz(nsum)
        t = self.node[self.tri]
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]
        self.ntri = t                        # triângulos nos nós (com o sentido original)
        e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        e = np.unique(np.sort(e, axis=1), axis=0)
        self.edges = e
        V0 = self.NP[t[:, 0]]
        V1 = self.NP[t[:, 1]]
        V2 = self.NP[t[:, 2]]
        self._v0 = V0
        self._e1 = V1 - V0
        self._e2 = V2 - V0
        self._bmin = np.minimum(np.minimum(V0, V1), V2)
        self._bmax = np.maximum(np.maximum(V0, V1), V2)
        # cabelo (ossos DZH*, mechas e rabo de cavalo da feminina): não é corpo, não conta nos vãos do pano
        self.ray_ok = np.ones(len(t), bool)
        if C["sem_cabelo"]:
            hair = np.char.startswith(self.Nbone.astype(str), "DZH")
            self.ray_ok = ~hair[t].all(1)

    def raycast(self, O, D, tmax, tmin=0.05, chunk=64, skip=None):
        """distância até a primeira pele que o raio O + t·D cruza em (tmin, tmax); inf se nenhuma.
        skip: triângulos (de ntri) que o raio atravessa sem parar"""
        n = len(O)
        out = np.full(n, np.inf)
        if n == 0:
            return out
        tmax = np.broadcast_to(np.asarray(tmax, float), (n,))
        order = np.argsort(O[:, 2])
        for s in range(0, n, chunk):
            idx = order[s:s + chunk]
            o = O[idx]
            d = D[idx]
            tm = tmax[idx]
            e = o + d * tm[:, None]
            lo = np.minimum(o, e).min(0) - 0.05
            hi = np.maximum(o, e).max(0) + 0.05
            m = np.all(self._bmax >= lo, 1) & np.all(self._bmin <= hi, 1) & self.ray_ok
            if skip is not None:
                m &= ~skip
            if not m.any():
                continue
            v0 = self._v0[m]
            e1 = self._e1[m]
            e2 = self._e2[m]
            p = np.cross(d[:, None, :], e2[None, :, :])
            det = np.einsum("tk,rtk->rt", e1, p)
            ok = np.abs(det) > 1e-9
            inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
            tv = o[:, None, :] - v0[None, :, :]
            u = np.einsum("rtk,rtk->rt", tv, p) * inv
            q = np.cross(tv, e1[None, :, :])
            v = np.einsum("rk,rtk->rt", d, q) * inv
            t = np.einsum("tk,rtk->rt", e2, q) * inv
            hit = ok & (u >= 0.0) & (v >= 0.0) & (u + v <= 1.0) & (t > tmin) & (t < tm[:, None])
            out[idx] = np.where(hit, t, np.inf).min(1)
        return out


# ---------------------------------------------------------------- geometria
def blur1(a, sig, axis, wrap):
    if sig <= 0:
        return a
    k = int(np.ceil(sig * 3))
    x = np.arange(-k, k + 1)
    w = np.exp(-0.5 * (x / sig) ** 2)
    w /= w.sum()
    out = np.zeros_like(a)
    n = a.shape[axis]
    for i, wi in zip(x, w):
        if wrap:
            out += wi * np.roll(a, i, axis=axis)
        else:
            idx = np.clip(np.arange(n) - i, 0, n - 1)
            out += wi * np.take(a, idx, axis=axis)
    return out


def local_hull(G, Lmax):
    """raio do contorno de cada fatia (linhas de G, em volta do eixo) com as pontes de até Lmax cm: um elástico que
    atravessa os vãos estreitos (entre os gomos, o rego) mas entra nos largos (entre as pernas)"""
    na, n = G.shape
    phis = np.arange(n) / n * 2 * np.pi - np.pi
    c = np.cos(phis)
    s = np.sin(phis)
    x = G * c
    y = G * s
    R = G.copy()
    rmin = max(float(G.min()), 0.5)
    th = 2.0 * np.arcsin(min(1.0, Lmax / (2.0 * rmin)))
    kmax = min(n // 2 - 1, int(np.ceil(th / (2 * np.pi / n))) + 1)
    for k in range(2, kmax + 1):
        xj = np.roll(x, -k, axis=1)
        yj = np.roll(y, -k, axis=1)
        dx = xj - x
        dy = yj - y
        ok = dx * dx + dy * dy <= Lmax * Lmax
        if not ok.any():
            continue
        cr = x * yj - y * xj
        for m in range(1, k):
            cm = np.roll(c, -m)
            sm = np.roll(s, -m)
            den = cm[None, :] * dy - sm[None, :] * dx
            with np.errstate(divide="ignore", invalid="ignore"):
                t = cr / den
            t = np.where(ok & (np.abs(den) > 1e-9) & (t > 0), t, 0.0)
            R = np.maximum(R, np.roll(t, m, axis=1))
    return R


def drape(P1, sel, src, p0, u, fwd, a_min, a_max, fall, Lmax, nphi=144, sig_phi=2.0, sig_a=2.0, da=0.5):
    """casca de pano em volta de um eixo (p0 + a·u, a cresce para baixo / para a ponta do membro).
    P1: pele já afastada pela normal; src: nós que formam o contorno; sel: nós que recebem o resultado.
    fall = quanto o pano pode fechar por cm que desce (pano pendurado). Devolve, para os nós sel, quanto o pano fica
    para fora deles na direção radial (cm) e essa direção."""
    u = u / np.linalg.norm(u)
    e1 = fwd - np.dot(fwd, u) * u
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(u, e1)

    def polar(X):
        X = X - p0
        a = X @ u
        R3 = X - a[:, None] * u
        rho = np.linalg.norm(R3, axis=1)
        phi = np.arctan2(R3 @ e2, R3 @ e1)
        return a, rho, phi

    a, rho, phi = polar(P1[src])
    na = int(np.ceil((a_max - a_min) / da)) + 1
    ia = np.clip(np.round((a - a_min) / da).astype(int), 0, na - 1)
    ip = np.round((phi + np.pi) / (2 * np.pi) * nphi).astype(int) % nphi
    G = np.full((na, nphi), -np.inf)
    np.maximum.at(G, (ia, ip), rho)
    valid_row = np.zeros(na, bool)
    for r in range(na):
        ok = np.isfinite(G[r])
        if ok.sum() >= max(6, nphi // 12):
            xs = np.where(ok)[0]
            G[r] = np.interp(np.arange(nphi), np.concatenate([xs - nphi, xs, xs + nphi]),
                             np.concatenate([G[r, xs]] * 3))
            valid_row[r] = True
    a_s, rho_s, phi_s = polar(P1[sel])
    if not valid_row.any():
        return np.zeros((len(a_s), 2)), np.zeros((len(a_s), 3))
    rows = np.where(valid_row)[0]
    for r in range(na):
        if not valid_row[r]:
            G[r] = G[rows[np.argmin(np.abs(rows - r))]]
    H = local_hull(G, Lmax)
    R = H.copy()
    if np.ndim(fall) > 0:       # (frente, costas): o pano pode cair diferente na frente e atrás
        phis = np.arange(nphi) / nphi * 2 * np.pi - np.pi
        fall = fall[1] + (fall[0] - fall[1]) * 0.5 * (1.0 + np.cos(phis))
    if np.any(np.asarray(fall) > 0):
        for r in range(1, na):
            R[r] = np.maximum(R[r], R[r - 1] - fall * da)
    R = blur1(blur1(R, sig_phi, 1, True), sig_a, 0, False)
    R = np.maximum(R, H)
    Hb = np.maximum(blur1(blur1(H, sig_phi, 1, True), sig_a, 0, False), H)
    fa = np.clip((a_s - a_min) / da, 0, na - 1.001)
    a0 = np.floor(fa).astype(int)
    ta = fa - a0
    fp = (phi_s + np.pi) / (2 * np.pi) * nphi
    p0i = np.floor(fp).astype(int) % nphi
    tp = fp - np.floor(fp)
    p1i = (p0i + 1) % nphi
    def bil(M):
        return ((1 - ta) * ((1 - tp) * M[a0, p0i] + tp * M[a0, p1i]) + ta * ((1 - tp) * M[a0 + 1, p0i] + tp * M[a0 + 1, p1i]))
    Rv = bil(R)
    Hv = np.maximum(bil(Hb), rho_s)
    dirr = (np.cos(phi_s)[:, None] * e1 + np.sin(phi_s)[:, None] * e2)
    return np.stack([Hv - rho_s, np.maximum(0.0, Rv - Hv)], 1), dirr


DBG = {}
HULL = {}           # contorno guardado por push_out (keep=nome): nós, ponto mínimo do pano e direção


def push_out(c, P1, sel, ex2, dirr, up, cap, keep=None):
    """aplica o empurrão radial (ponte sobre os vãos + pano pendurado, este no máximo cap cm): não em cima de superfícies
    viradas para cima (o pano está apoiado) e parando antes de chegar em outra parte do corpo. A pele do mesmo contorno
    (sel) não segura: o elástico já passa por cima dela (o lado de dentro de uma nádega não prende o pano no rego)"""
    DBG.setdefault("raw", np.zeros(c.nn))[sel] = ex2.sum(1)
    if np.ndim(cap) > 0:        # (frente, costas)
        k = 0.5 * (1.0 - dirr[:, 1])
        cap = cap[1] + (cap[0] - cap[1]) * k
    nup = c.NN[sel] @ up
    k_up = 1.0 - ss(0.3, 0.65, nup)
    extra = (ex2[:, 0] + np.minimum(ex2[:, 1], cap)) * k_up
    ponte = ex2[:, 0] * k_up
    need = extra > 0.2
    if need.any():
        O = P1[sel][need]
        t = c.raycast(O, dirr[need], extra[need] + 0.3, skip=sel[c.ntri].all(1))
        lim = np.where(np.isfinite(t), np.maximum(0.0, 0.5 * t - 0.15), np.inf)
        ex = extra[need]
        extra[need] = np.minimum(ex, lim)
        ponte[need] = np.minimum(ponte[need], lim)
    DBG.setdefault("ext", np.zeros(c.nn))[sel] = extra
    if keep:
        HULL[keep] = (np.where(sel)[0], P1[sel] + dirr * ponte[:, None], dirr)
    return P1[sel] + dirr * extra[:, None]


def smooth_disp(c, D, region, it=10, lam=0.5, off_min=None):
    """alisa o deslocamento (emendas entre tronco e manga, coxa e quadril) sem deixar o pano entrar na pele"""
    e = c.edges
    m = region[e[:, 0]] & region[e[:, 1]]
    e = e[m]
    deg = np.zeros(c.nn)
    np.add.at(deg, e[:, 0], 1)
    np.add.at(deg, e[:, 1], 1)
    has = deg > 0
    if off_min is None:
        off_min = C["off_n"]
    off_min = np.broadcast_to(np.asarray(off_min, float), (c.nn,))
    for _ in range(it):
        s = np.zeros_like(D)
        np.add.at(s, e[:, 0], D[e[:, 1]])
        np.add.at(s, e[:, 1], D[e[:, 0]])
        avg = np.where(has[:, None], s / np.maximum(deg, 1)[:, None], D)
        Dn = np.where(region[:, None], (1 - lam) * D + lam * avg, D)
        d = np.einsum("ij,ij->i", Dn, c.NN)
        push = np.where(region, np.maximum(0.0, off_min - d), 0.0)
        D = Dn + push[:, None] * c.NN
    return D


def keep_hull(c, D, nome, zmax=None, costas=False):
    """depois de alisar: o pano volta a passar por cima dos vãos estreitos (o alisamento puxava o pano para dentro do
    rego). Só nos nós do contorno guardado abaixo de zmax (medidas de referência); costas: só atrás e empurrando para
    trás (perto do eixo, no períneo, a direção do empurrão não vale nada)"""
    idx, tgt, dirr = HULL[nome]
    m = np.ones(len(idx), bool)
    if zmax is not None:
        m &= c.NQ[idx, 2] < zmax
    if costas:
        m &= (c.NP[idx, 1] > 0.5) & (dirr[:, 1] > 0.5)
    idx, tgt, dirr = idx[m], tgt[m], dirr[m]
    s = np.einsum("ij,ij->i", c.NP[idx] + D[idx] - tgt, dirr)
    D = D.copy()
    D[idx] += dirr * np.maximum(0.0, -s)[:, None]
    DBG["ponte_" + nome] = float(np.maximum(0.0, -s).max()) if len(s) else 0.0
    return D


def axis_fit(pts):
    """reta pelos centros das fatias (tronco): ponto e direção apontando para baixo"""
    cc = pts.mean(0)
    _, _, vt = np.linalg.svd(pts - cc)
    u = vt[0]
    if u[2] > 0:
        u = -u
    return cc, u


def cloth_normals(c, X, extra=None):
    """normais do pano (da própria superfície deslocada: a luz não mostra os músculos de baixo). extra: quanto cada nó
    alisa a mais (0 a 1): na barra da camiseta o pano passa por cima do volume da cueca do modelo e a luz de borda
    desenhava esse contorno"""
    T = c.ntri
    fnr = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])
    if C["dobras"]:
        # sem os triângulos do avesso (a pele dobrada copiada no pano): eles invertiam a luz em volta
        Ns = normais_lisas(c)
        fb = np.cross(c.NP[T[:, 1]] - c.NP[T[:, 0]], c.NP[T[:, 2]] - c.NP[T[:, 0]])
        sg = 1.0 if np.einsum("ij,ij->i", fb, Ns[T].sum(1)).sum() > 0 else -1.0
        fnr = np.where((sg * np.einsum("ij,ij->i", fnr, Ns[T].sum(1)) < 0.0)[:, None], 0.0, fnr)
    acc = np.zeros((c.nn, 3))
    for k in range(3):
        np.add.at(acc, T[:, k], fnr)
    N = nz(acc)
    if np.sum(np.einsum("ij,ij->i", N, c.NN)) < 0:
        N = -N
    if C["dobras"]:
        bad = np.einsum("ij,ij->i", N, Ns) < 0.05
        N[bad] = Ns[bad]
    else:
        bad = np.einsum("ij,ij->i", N, c.NN) < 0.05
        N[bad] = c.NN[bad]
    # alisa um pouco (sem quina de luz onde o pano muda de curva)
    e = c.edges
    deg = np.zeros(c.nn)
    np.add.at(deg, e[:, 0], 1)
    np.add.at(deg, e[:, 1], 1)
    for _ in range(3):
        sm = np.zeros_like(N)
        np.add.at(sm, e[:, 0], N[e[:, 1]])
        np.add.at(sm, e[:, 1], N[e[:, 0]])
        N = nz(N + sm / np.maximum(deg, 1)[:, None])
    if C["dobras"]:
        # e bem alisada em volta das dobras
        z = dobras(c, np.ones(c.nn, bool), 3)
        for _ in range(12):
            sm = np.zeros_like(N)
            np.add.at(sm, e[:, 0], N[e[:, 1]])
            np.add.at(sm, e[:, 1], N[e[:, 0]])
            N = np.where(z[:, None], nz(N + sm / np.maximum(deg, 1)[:, None]), N)
    if extra is not None:
        for _ in range(24):
            sm = np.zeros_like(N)
            np.add.at(sm, e[:, 0], N[e[:, 1]])
            np.add.at(sm, e[:, 1], N[e[:, 0]])
            avg = nz(sm / np.maximum(deg, 1)[:, None])
            N = nz(N + (0.8 * extra)[:, None] * (avg - N))
    return N


# ---------------------------------------------------------------- camiseta
def shirt_fn(q, b, P):
    """igual ao outfit.gd _shirt_fn: (dentro, posição na manga, é manga, gola) ou None fora da camiseta; P = corte_cam()
    (barra, gola, sem manga; recorte: arco no meio da barra de trás)"""
    slv = P["slv"]
    # o antebraço entra quando a manga chega perto do cotovelo (a mesma regra do outfit.gd: manga de 28)
    is_arm = b.endswith("Arm") and (slv > 22.0 or not b.endswith("ForeArm"))
    if not is_arm and b not in TORSO:
        return None
    sgn = np.sign(q[0]) if q[0] != 0 else 1.0
    d = np.array([21.0 * sgn, -1.0, -20.0])
    t = float(np.dot(q - np.array([19.0 * sgn, 1.0, 141.0]), d / np.linalg.norm(d)))
    sleeve = is_arm or (abs(q[0]) > 17.0 and q[2] > 128.0)
    collar = gola_z(q, P)
    f = min(q[2] - P["barra"] - (hem_rego(q) if P["recorte"] else 0.0), collar - q[2])
    if slv <= 0.0:
        f = min(f, cava(q, b, t))
    elif sleeve:
        # na manga a barra não corta (cropped de manga comprida: o braço desce abaixo dela; a mesma regra do outfit.gd)
        f = min(collar - q[2], slv - t) if t > 0.0 else min(f, slv - t)
    return f, t, sleeve, collar


def hem_rego(q):
    """igual ao outfit.gd _hem_rego, só nas camisetas com recorte: a barra sobe num arco no meio das costas"""
    return 2.5 * float(ss(-1.0, 3.0, q[1])) * float(np.exp(-(q[0] / 3.0) ** 2))


def camiseta(c, P, gap, under):
    """P = corte_cam() da chave (manga, barra, gola, ajuste, recorte no meio da barra de trás); under: afastamento (pela
    normal) que a camiseta precisa vencer em cada nó (calças por baixo)"""
    global C
    aj = C.get("ajuste", {}).get(P["ajuste"])
    if aj:
        # justa/solta: o caimento desta peça com os números do ajuste (volta ao de sempre no fim)
        C0 = C
        C = dict(C0, **aj)
        try:
            return camiseta(c, dict(P, ajuste=""), gap, under)
        finally:
            C = C0
    slv = P["slv"]
    hem = P["barra"]
    rec = P["recorte"]
    n = c.nn
    F = np.full(n, -9.0)
    hide = np.zeros(n, bool)
    part = np.full(n, -1)          # 0 tronco, 1 manga esquerda (x > 0), 2 manga direita
    off = np.zeros(n)
    for i in range(n):
        r = shirt_fn(c.NQ[i], c.Nbone[i], P)
        if r is None:
            continue
        f, t, sleeve, collar = r
        F[i] = f
        q = c.NQ[i]
        lb = c.limb[i]
        if lb in (1, 2) or (abs(q[0]) > 17.0 and q[2] > 128.0):
            part[i] = 1 if c.NP[i, 0] > 0 else 2
            # manga: abre para a ponta (a comprida fecha no punho); sem manga, só o ombro
            tt = max(t, 0.0)
            o = 0.55 + (C.get("manga_abre", 0.6) * float(ss(0.0, min(slv, 22.0), tt)) if slv > 0.0 else 0.0)
            if slv > 30.0:
                o -= 0.55 * float(ss(slv - 8.0, slv, tt))
            off[i] = o + C["manga_off"]
        else:
            part[i] = 0
            z = q[2]
            off[i] = 0.5 + 0.15 * float(ss(146.0, 132.0, z)) + 0.15 * float(ss(120.0, 100.0, z)) + 0.15 * float(ss(hem + 8.0, hem, z))
            off[i] += C["cam_off"]
            # perto da gola um pouco mais solta: o pescoço que dobra (agachado, olhando para baixo) não passa por ela
            off[i] += 0.6 * float(ss(collar - 8.0, collar - 1.5, z))
        # pele escondida: bem por dentro da camiseta. Onde o pano balança (barra e ponta da manga curta, com ossos de pano
        # em tools/pano_rig.gd) a pele fica: o pano se afasta e não pode aparecer buraco por baixo. Até 8 cm da gola também
        # fica: pela abertura da gola a pele escondida apareceria como buracos (dentes) no pescoço e no peito
        fh = min(q[2] - hem - (hem_rego(q) if rec else 0.0) - 6.0, collar - q[2] - 8.0)
        sg = 1.0 if q[0] >= 0 else -1.0
        dd = q - np.array([19.0 * sg, 1.0, 141.0])
        da = np.array([21.0 * sg, -1.0, -20.0]) / np.linalg.norm([21.0, -1.0, -20.0])
        rperp = float(np.linalg.norm(dd - da * float(np.dot(dd, da))))
        if sleeve and slv > 0.0 and (slv > 30.0 or rperp < 6.5 or lb in (1, 2)):
            if slv > 30.0 and t > 0.0:
                # manga comprida: a barra não conta (no cropped o antebraço desce abaixo dela e fica dentro da manga)
                fh = collar - q[2] - 8.0
            fh = min(fh, slv - t - 4.0)
            # manga curta: a ponta balança, então por baixo dela a pele fica (sem buraco quando ela abre)
            if slv < 30.0:
                fh = min(fh, 0.35 * slv - 1.0 - t)
        else:
            # tronco (e o lado do tronco debaixo da manga, no sovaco; sem manga também o ombro): a barra balança, então
            # só bem acima dela (15 cm)
            fh = min(fh, q[2] - (hem + 15.0))
        # e nunca fora da camiseta (o braço depois da manga fica sempre); perto da gola fica a faixa de 8 cm de cima
        fh = min(fh, f - (8.0 if f >= collar - q[2] - 1e-6 else 3.0))
        hide[i] = fh > 0.0
    region = part >= 0
    lim = np.minimum(C["off_n"], 0.45 * gap)
    under = np.minimum(under, np.maximum(0.45 * gap, lim))
    off = np.maximum(np.minimum(off, 0.45 * gap), under)
    P1 = c.NP + c.NN * off[:, None]
    NEW = P1.copy()
    # tronco: eixo pelos centros das fatias
    ti = np.where(part == 0)[0]
    cen = []
    for z in np.arange(C["eixo_z"][0], C["eixo_z"][1], 5.0):
        m = (np.abs(P1[ti, 2] - z) < 1.0) & (np.abs(P1[ti, 0]) < 14.0)
        if m.sum() > 6:
            pp = P1[ti[m]]
            cen.append([0.0, 0.5 * (pp[:, 1].min() + pp[:, 1].max()), z])
    p0, u = axis_fit(np.array(cen))
    p0 = p0 + u * ((C["topo"] - p0[2]) / u[2])        # a = 0 em z = 160 (acima do pescoço)
    sel = part == 0
    ex, dr = drape(P1, sel, sel, p0, u, np.array([0.0, -1.0, 0.0]), 0.0, 95.0, C["queda"], C["ponte"], nphi=180,
                   sig_phi=2.5, sig_a=C["sig_a"])
    NEW[sel] = push_out(c, P1, sel, ex, dr, -u, C["teto"], keep="tronco")
    # mangas: em volta do braço (e do antebraço na comprida), do ombro para a ponta
    for side, pre in ((1, "Left"), (2, "Right")):
        J0 = c.J[pre + "Arm"]
        J1 = c.J[pre + "ForeArm"]
        J2 = c.J[pre + "Hand"]
        bn = c.Nbone.astype(str)
        fore = np.char.endswith(bn, "ForeArm") | (np.char.find(bn, "Hand") >= 0)
        up = (part == side) & ~fore
        fo = (part == side) & fore
        L1 = np.linalg.norm(J1 - J0)
        if up.any():
            uu = (J1 - J0) / L1
            ex, dr = drape(P1, up, up, J0, uu, np.array([0.0, -1.0, 0.0]), -12.0, L1 + 4.0, C["manga"][0], 5.0, nphi=72,
                           sig_phi=1.5, sig_a=2.0)
            NEW[up] = push_out(c, P1, up, ex, dr, -uu, C["manga"][1])
        if fo.any():
            uf = (J2 - J1) / np.linalg.norm(J2 - J1)
            ex, dr = drape(P1, fo, fo | up, J1, uf, np.array([0.0, -1.0, 0.0]), -6.0, 30.0, C["manga"][2], 5.0, nphi=72,
                           sig_phi=1.5, sig_a=2.0)
            NEW[fo] = push_out(c, P1, fo, ex, dr, -uf, C["manga"][3])
    D = np.where(region[:, None], NEW - c.NP, 0.0)
    D = smooth_disp(c, D, region, it=24, off_min=np.maximum(lim, under))
    D = keep_hull(c, D, "tronco", zmax=100.0, costas=True)     # barra de trás por cima do rego
    if C["cortina"]:
        D = cortina(c, D, part == 0, C["cortina"])
    if C["dobras"]:
        D = alisa_dobras(c, D, part == 0)      # só no tronco (as dobras são do sutiã; no punho alisar rasgava o corte)
    return D, F, hide, region


def cortina(c, D, tronco, cfg, dx=0.5):
    """feminina: a frente da blusa cai do busto como pano solto. Num mapa da frente (altura z x largura x, o y mais
    para a frente do pano em cada ponto) o pano atravessa reto os vãos entre os seios (até cfg["ponte"] cm) e, descendo,
    só volta para o corpo cfg["queda"] cm por cm: não entra debaixo dos seios nem marca o sutiã. Os nós do tronco virados
    para a frente que ficam atrás desse mapa vão para a frente (só em y), no máximo cfg["teto"] cm na frente da pele"""
    X = c.NP + D
    T = c.ntri[tronco[c.ntri].all(1)]
    # pontos espalhados em cada triângulo do pano (o mapa sem buracos)
    W = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1], [1, 1, 1], [2, 1, 1], [1, 2, 1], [1, 1, 2], [1, 1, 0], [0, 1, 1],
                  [1, 0, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4]], float)
    W /= W.sum(1, keepdims=True)
    S = np.einsum("wk,tkd->twd", W, X[T]).reshape(-1, 3)
    x0, z0 = -26.0, 70.0
    nx = int(52.0 / dx) + 1
    nzr = int(90.0 / dx) + 1
    ix = np.clip(np.round((S[:, 0] - x0) / dx).astype(int), 0, nx - 1)
    iz = np.clip(np.round((S[:, 2] - z0) / dx).astype(int), 0, nzr - 1)
    Y = np.full((nzr, nx), np.inf)
    np.minimum.at(Y, (iz, ix), S[:, 1])
    ok = np.isfinite(Y)
    # vãos do mapa dentro de cada linha (entre o primeiro e o último ponto com pano)
    for r in range(nzr):
        xs = np.where(ok[r])[0]
        if len(xs) >= 2:
            seg = np.arange(xs[0], xs[-1] + 1)
            Y[r, seg] = np.interp(seg, xs, Y[r, xs])
    ok = np.isfinite(Y)
    # reto por cima dos vãos estreitos de cada linha (o pano esticado de um seio ao outro)
    kmax = int(cfg["ponte"] / dx)
    Yb = np.where(ok, Y, 1e9)
    for k in range(2, kmax + 1):
        a = Yb[:, :nx - k]
        b = Yb[:, k:]
        both = (a < 1e8) & (b < 1e8)
        for m in range(1, k):
            ln = a + (b - a) * (m / k)
            seg = Yb[:, m:nx - k + m]
            Yb[:, m:nx - k + m] = np.where(both, np.minimum(seg, ln), seg)
    Y = np.where(ok, Yb, np.inf)
    # descendo, o pano pendurado só volta para o corpo devagar
    for r in range(nzr - 2, -1, -1):
        Y[r] = np.where(ok[r], np.minimum(Y[r], Y[r + 1] + cfg["queda"] * dx), np.inf)
    # alisado (só para a frente)
    Ym = np.where(ok, Y, 0.0)
    Wm = ok.astype(float)
    sig = 1.2 / dx
    Ys = blur1(blur1(Ym, sig, 1, False), sig, 0, False)
    Ws = blur1(blur1(Wm, sig, 1, False), sig, 0, False)
    Y = np.where(ok & (Ws > 0.5), np.minimum(Y, Ys / np.maximum(Ws, 1e-6)), Y)
    # cada nó do tronco virado para a frente que ficou atrás do mapa
    idx = np.where(tronco)[0]
    fx = np.clip((X[idx, 0] - x0) / dx, 0, nx - 1.001)
    fz = np.clip((X[idx, 2] - z0) / dx, 0, nzr - 1.001)
    i0 = np.floor(fx).astype(int)
    k0 = np.floor(fz).astype(int)
    tx = fx - i0
    tz = fz - k0
    Yp = np.where(np.isfinite(Y), Y, 1e9)
    yt = ((1 - tz) * ((1 - tx) * Yp[k0, i0] + tx * Yp[k0, i0 + 1]) + tz * ((1 - tx) * Yp[k0 + 1, i0] + tx * Yp[k0 + 1, i0 + 1]))
    # a frente do tronco vai toda (também os pedaços virados para dentro: a dobra debaixo do bojo do sutiã, que depois
    # desembaraca() estica junto com o resto); nos lados, aos poucos, só o que está virado para a frente
    ax = np.abs(c.NP[idx, 0])
    frente = c.NP[idx, 1] < -4.0
    dentro = frente & (ax < 12.0) & (c.NN[idx, 1] > 0.25)
    need = np.where(yt < 1e8, X[idx, 1] - yt, 0.0)
    wn = ss(0.3, 0.8, -c.NN[idx, 1])
    # nas costas nada: a pele dobrada do fecho e das alças do sutiã e o vinco da coluna também ficam virados para a
    # frente, e o pano ia até 10 cm para dentro do corpo (pontos escuros da pele atravessando no meio das costas)
    w = np.where(frente, np.maximum(ss(13.5, 10.0, ax), wn), wn * ss(4.0, 2.0, c.NP[idx, 1]))
    room = np.where(dentro, 99.0, np.maximum(0.0, cfg["teto"] - (c.NP[idx, 1] - X[idx, 1])))
    push = np.clip(need, 0.0, None)
    push = np.minimum(push, room) * w
    D = D.copy()
    D[idx, 1] -= push
    DBG["cortina"] = float(push.max()) if len(push) else 0.0
    return D


def normais_lisas(c, it=20):
    """normal da pele alisada na vizinhança (o lado de fora geral, sem as dobras pequenas)"""
    e = c.edges
    N = c.NN.copy()
    deg = np.zeros(c.nn)
    np.add.at(deg, e[:, 0], 1)
    np.add.at(deg, e[:, 1], 1)
    for _ in range(it):
        sm = np.zeros_like(N)
        np.add.at(sm, e[:, 0], N[e[:, 1]])
        np.add.at(sm, e[:, 1], N[e[:, 0]])
        N = nz(N + sm / np.maximum(deg, 1)[:, None])
    return N


def dobras(c, region, k=2):
    """nós da pele dobrada (a normal contra a normal lisa da vizinhança: bordas e alças do sutiã, a dobra debaixo do
    bojo, o fecho atrás) e mais k voltas de vizinhos"""
    Ns = normais_lisas(c)
    z = region & (np.einsum("ij,ij->i", c.NN, Ns) < 0.3)
    e = c.edges[region[c.edges].all(1)]
    for _ in range(k):
        g = z.copy()
        g[e[z[e[:, 1]], 0]] = True
        g[e[z[e[:, 0]], 1]] = True
        z = g & region
    return z


def alisa_dobras(c, D, region, it=15):
    """feminina: em volta da pele dobrada o pano é alisado na posição (a dobra copiada no pano virava um degrau e um
    rasgo escuro). O pano ali fica a mais de 1 cm da pele: alisar não o leva para dentro do corpo"""
    z = dobras(c, region)
    e = c.edges[region[c.edges].all(1)]
    deg = np.zeros(c.nn)
    np.add.at(deg, e[:, 0], 1)
    np.add.at(deg, e[:, 1], 1)
    X = c.NP + D
    for _ in range(it):
        sm = np.zeros_like(X)
        np.add.at(sm, e[:, 0], X[e[:, 1]])
        np.add.at(sm, e[:, 1], X[e[:, 0]])
        X = np.where(z[:, None], 0.5 * X + 0.5 * sm / np.maximum(deg, 1)[:, None], X)
    DBG["dobras"] = int(z.sum())
    return X - c.NP


# ---------------------------------------------------------------- calça
def pants_fn(q, b, P):
    """igual ao outfit.gd _pants_fn: dentro da calça (> 0) ou None fora; P = corte_cal() (cós e barra)"""
    if b not in LEGS:
        return None
    return min(P["cos"] + 2.5 * float(ss(0.0, 8.0, q[1])) - q[2], q[2] - P["cuff"])


def calca(c, P, gap):
    """P = corte_cal() da chave: barra, solta, dentro do cano, cós, tipo (justa/larga) e flare"""
    global C
    tp = C.get("tipo", {}).get(P["tipo"])
    if tp:
        # legging/pantalona: o caimento desta peça com os números do tipo (volta ao de sempre no fim)
        C0 = C
        C = dict(C0, **tp)
        try:
            return calca(c, dict(P, tipo="", justa=P["tipo"] == "j", larga=P["tipo"] == "l"), gap)
        finally:
            C = C0
    cuff = P["cuff"]
    solta = P["solta"]
    dentro = P["dentro"]
    cos = P["cos"]
    justa = P.get("justa", False)
    larga = P.get("larga", False)
    flare = 0.0 if dentro else P["flare"]       # por dentro do cano: do joelho para baixo é a regra do cano
    curta = cuff > 45.0         # short/bermuda (a barra balança); a capri (26-35) segue a calça comprida
    folga = C.get("cal_folga", 1.0)
    n = c.nn
    F = np.full(n, -9.0)
    hide = np.zeros(n, bool)
    region = np.zeros(n, bool)
    off = np.zeros(n)
    for i in range(n):
        f = pants_fn(c.NQ[i], c.Nbone[i], P)
        if f is None:
            continue
        F[i] = f
        region[i] = True
        q = c.NQ[i]
        z = q[2]
        fh = min(cos - z - 4.0, z - cuff - (5.0 if not curta else 6.0))
        if curta:
            fh = min(fh, z - 72.0)          # bermuda: a barra balança (ossos de pano), a coxa fica por baixo
        hide[i] = fh > 0.0
        if folga == 1.0:
            o = 0.5 + 0.3 * float(ss(104.0, 92.0, z)) + 0.25 * float(ss(92.0, 76.0, z))
        else:
            o = 0.5 + folga * (0.3 * float(ss(104.0, 92.0, z)) + 0.25 * float(ss(92.0, 76.0, z)))
        if not justa:
            # mais solta da coxa para baixo e abrindo na barra (na capri a abertura começa 14 cm acima da barra)
            zb = 32.0 if curta else max(32.0, cuff + 14.0)
            o += 0.35 * solta * float(ss(52.0, 44.0, z)) + 0.6 * solta * float(ss(zb, cuff + 2.0, z))
        if curta:
            o += 0.4 * float(ss(cuff + 10.0, cuff, z))          # bermuda: a barra abre um pouco
        if solta < 0.5:
            o += (0.45 - o) * float(ss(cuff + 7.0, cuff + 2.0, z))   # jogger: punho fecha no tornozelo
        o += C["cal_off"] * float(ss(cos - 1.0, cos - 6.0, z))     # mais solta (o cós continua justo)
        if flare > 0.0:
            # flare: abre do joelho até a barra (no short, nos últimos 10 cm)
            o += flare * float(ss(cuff + 10.0 if curta else 50.0, cuff, z))
        if dentro:
            # por dentro do coturno: um pouco estufada logo acima do cano (a legging não) e justa dentro dele
            zc = C.get("cano") if not justa else None
            if zc:
                # solta: justa como a skinny até a boca do cano mais alto e só estufa acima dela
                o += 0.5 * float(ss(zc + 7.0, zc + 2.0, z))
                o += (0.3 - o) * float(ss(zc + 1.0, zc - 2.0, z))
            else:
                if not justa:
                    o += 0.5 * float(ss(31.0, 24.0, z))
                o += (0.3 - o) * float(ss(23.5, 20.5, z))
        off[i] = o
    lim = np.minimum(C["off_n"], 0.45 * gap)
    if dentro:
        zl = C.get("cano") if not justa and C.get("cano") else 23.5
        lim = np.where(region & (c.NQ[:, 2] < zl), np.minimum(lim, 0.3), lim)
    off = np.minimum(off, 0.45 * gap)
    P1 = c.NP + c.NN * off[:, None]
    NEW = P1.copy()
    zc = 80.0           # abaixo disto as pernas se separam (posição de descanso)
    leg = (c.limb == 3) | (c.limb == 4)
    pel = region & ((~leg) | (c.NP[:, 2] > zc + 2.0))
    # quadril: um tubo só (atravessa o rego e a frente da cueca)
    ti = np.where(pel)[0]
    cen = []
    for z in np.arange(84.0, 108.0, 4.0):
        m = np.abs(P1[ti, 2] - z) < 1.0
        if m.sum() > 6:
            pp = P1[ti[m]]
            cen.append([0.5 * (pp[:, 0].min() + pp[:, 0].max()), 0.5 * (pp[:, 1].min() + pp[:, 1].max()), z])
    cen = np.array(cen)
    # o tubo começa 2 cm acima do cós (cós alto: mais em cima; as fatias acima dele cairiam todas na primeira e o cós
    # ficaria largo como as costelas)
    zt = 112.0 + max(0.0, cos - WAIST)
    p0 = np.array([0.0, cen[:, 1].mean(), zt])
    up = np.array([0.0, 0.0, 1.0])
    ex, dr = drape(P1, pel, pel, p0, -up, np.array([0.0, -1.0, 0.0]), 0.0, 36.0 + (zt - 112.0), 0.12, 7.0, nphi=180,
                   sig_phi=3.0, sig_a=2.5)
    ex[:, 1] *= ss(cos - 2.0, cos - 9.0, c.NQ[pel, 2])        # cós justo: o pano só cai do bumbum para baixo
    NEW[pel] = push_out(c, P1, pel, ex, dr, up, C["quadril_teto"])
    # pernas: um tubo em volta da linha quadril -> tornozelo, de cada lado (o bumbum e a virilha daquele lado entram no
    # contorno: o pano que cai do bumbum continua caindo pela coxa)
    for pre, sgn, lb in (("Left", 1.0, 3), ("Right", -1.0, 4)):
        sel = region & ~pel & (c.limb == lb)
        if not sel.any():
            continue
        src = sel | (pel & (np.sign(c.NP[:, 0]) == sgn) & (np.abs(c.NP[:, 0]) > 2.0) & (c.NP[:, 2] < 96.0))
        J0 = c.J[pre + "UpLeg"]
        J2 = c.J[pre + "Foot"]
        ul = (J2 - J0) / np.linalg.norm(J2 - J0)
        L = np.linalg.norm(J2 - J0)
        ex, dr = drape(P1, sel, src, J0, ul, np.array([0.0, -1.0, 0.0]), -10.0, L + 4.0, C["perna_queda"], 5.0, nphi=96,
                       sig_phi=1.8, sig_a=2.5)
        if dentro:
            if larga:
                # pantalona por dentro do cano: do joelho para baixo vira calça comum (e depois a regra do cano)
                ex[:, 1] *= ss(30.0, 48.0, c.NQ[sel, 2])
            if C.get("cano") and not justa:
                # solta: nada pendurado até 1 cm acima da boca do cano mais alto
                ex = ex * ss(C["cano"] - 1.0, C["cano"] + 3.0, c.NQ[sel, 2])[:, None]
            else:
                ex = ex * (1.0 - ss(23.5, 20.5, c.NQ[sel, 2]))[:, None]
        NEW[sel] = push_out(c, P1, sel, ex, dr, -ul, C["perna_teto"])
    D = np.where(region[:, None], NEW - c.NP, 0.0)
    D = smooth_disp(c, D, region, it=12, off_min=lim)
    if C.get("boca_pele") and not justa:
        # boca larga: perto da barra a pele que fica longe do pano não some (no short até 10 cm acima da barra e abaixo
        # do tubo do quadril: agachada, a coxa aponta para a frente e pela boca aparecia o fim serrilhado da pele escondida)
        longe = np.linalg.norm(D, axis=1) > C["boca_pele"]
        hide = hide & ~(region & longe & (c.NQ[:, 2] < (min(cuff + 10.0, 80.0) if curta else cuff + 14.0)))
    if C.get("apara"):
        hide = apara(c, F, hide, C["apara"])
    return D, F, hide, region


def apara(c, F, hide, margem):
    """o jogo (outfit.gd _cut_feet) tira da pele o triângulo com dois ou três cantos escondidos; se o outro canto fica fora
    do pano ou a menos de margem cm da borda do corte, o buraco chega na borda e aparece quando o corpo dobra (agachada, a
    barriga sobe no cós alto: pontas pretas em cima do cós). Os cantos escondidos desses triângulos voltam a aparecer"""
    T = c.node[c.tri]
    h = hide[T]
    ruim = (h.sum(axis=1) >= 2) & (F[T].min(axis=1) < margem)
    out = hide.copy()
    out[np.unique(T[ruim][h[ruim]])] = False
    return out


# ---------------------------------------------------------------- saída
def per_vertex(c, D, hide, nsm=None):
    """deslocamento, normal do pano e lista de escondidos por superfície (índices de vértice da malha do corpo)"""
    N = cloth_normals(c, c.NP + D, nsm)
    out = []
    o = 0
    for cnt in c.counts:
        nodes = c.node[o:o + cnt]
        h = np.where(hide[nodes])[0]
        out.append({"disp": np.round(D[nodes], 4).ravel().tolist(), "nrm": np.round(N[nodes], 4).ravel().tolist(),
                    "hide": h.tolist()})
        o += cnt
    return out


PANTS_CUTS = [  # (cuff, solta, dentro) de todas as calças do outfit.gd (com e sem coturno)
    (9.5, 1.0, False), (17.0, 1.0, True), (54.0, 1.0, False), (52.0, 1.0, False),
    (9.5, 0.25, False), (17.0, 0.25, True), (9.5, 0.6, False), (17.0, 0.6, True),
]


def stats(name, D, region, hide):
    mag = np.linalg.norm(D[region], axis=1)
    print("%s: nós %d, afastamento médio %.2f cm, máx %.2f, pele escondida %d" % (name, region.sum(), mag.mean(), mag.max(),
                                                                                hide.sum()))


def lista_chaves(path):
    """chaves de um JSON: lista, ou objeto com listas (como plano/chaves_f.json)"""
    d = json.load(open(path))
    if isinstance(d, dict):
        d = [k for v in d.values() for k in (v if isinstance(v, list) else [v])]
    return [str(k) for k in d]


def main():
    global C
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    chaves = None
    for a in sys.argv[1:]:
        if a.startswith("--ch="):
            C = CFG[a[5:]]
        elif a.startswith("--chaves="):
            chaves = lista_chaves(a[len("--chaves="):])
    c = Corpo(args[0])
    if chaves is None:
        chaves = c.chaves
    if chaves:
        # as peças da lista (feminina: as do catálogo, tools/export_corpo.gd), sem repetir
        chaves = list(dict.fromkeys(chaves))
        calcas = [k for k in chaves if k.startswith("calca_")]
        camisetas = [k for k in chaves if k.startswith("camiseta_")]
        outras = [k for k in chaves if k not in calcas and k not in camisetas]
        if outras:
            sys.exit("chave que não é camiseta_ nem calca_: %s" % ", ".join(outras))
    else:
        calcas = ["calca_%.1f_%.2f_%d" % (cuff, solta, int(dentro)) for cuff, solta, dentro in (C["calcas"] or PANTS_CUTS)]
        camisetas = ["camiseta_%d%s" % (int(slv), "_recorte" if rec else "") for slv, rec in C["camisetas"]]
    print("peças: %d calças, %d camisetas" % (len(calcas), len(camisetas)))
    if C["sem_cabelo"]:
        # conferência (corpo novo, pesos do cabelo refeitos): o cabelo tem de sair da conta dos vãos
        nh = int((~c.ray_ok).sum())
        print("cabelo (ossos DZH*) fora dos vãos: %d triângulos%s" % (nh, "" if nh else "  << AVISO: nenhum; o cabelo vai empurrar o pano"))
    # vão na frente de cada nó da pele (até a próxima pele na direção da normal)
    gap = c.raycast(c.NP + c.NN * 0.02, c.NN, np.full(c.nn, 12.0))
    gap = np.where(np.isfinite(gap), gap, 99.0)
    res = {}
    under = np.zeros(c.nn)
    cos_max = WAIST
    for key in calcas:
        P = corte_cal(key)
        cos_max = max(cos_max, P["cos"])
        D, F, hide, region = calca(c, P, gap)
        stats(key, D, region, hide)
        res[key] = per_vertex(c, D, hide)
        # a camiseta passa por fora da calça (mais 0,6 cm) onde as duas se encontram
        dn = np.einsum("ij,ij->i", D, c.NN)
        under = np.where(region & (F > -4.0), np.maximum(under, dn + 0.6), under)
    # e vai saindo de cima da calça aos poucos (sem degrau no cós)
    e = c.edges
    deg = np.zeros(c.nn)
    np.add.at(deg, e[:, 0], 1)
    np.add.at(deg, e[:, 1], 1)
    u0 = under.copy()
    for _ in range(8):
        sm = np.zeros(c.nn)
        np.add.at(sm, e[:, 0], under[e[:, 1]])
        np.add.at(sm, e[:, 1], under[e[:, 0]])
        under = np.maximum(u0, 0.85 * sm / np.maximum(deg, 1))
    # sem copiar as quinas da calça (cós, rego): alisado, no máximo 0,3 cm mais perto que o limite
    u1 = under.copy()
    for _ in range(12):
        sm = np.zeros(c.nn)
        np.add.at(sm, e[:, 0], under[e[:, 1]])
        np.add.at(sm, e[:, 1], under[e[:, 0]])
        under = 0.5 * under + 0.5 * sm / np.maximum(deg, 1)
    under = np.maximum(under, u1 - 0.3)
    # luz alisada a mais onde a camiseta passa por cima do cós (do cós mais alto das calças desta rodada; 110 = o de
    # sempre, faixa 104-114)
    nsm = ss(cos_max + 4.0, cos_max - 6.0, c.NQ[:, 2])
    # cada camiseta (no masculino: manga curta e comprida, sem e com o recorte no meio da barra de trás)
    for key in camisetas:
        D, F, hide, region = camiseta(c, corte_cam(key), gap, under)
        stats(key, D, region, hide)
        res[key] = per_vertex(c, D, hide, nsm)
    json.dump(res, open(args[1], "w"))


if __name__ == "__main__":
    main()
