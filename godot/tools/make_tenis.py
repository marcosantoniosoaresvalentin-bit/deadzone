# Ferramenta (roda no computador, não vai no jogo): tênis feitos do zero em código, no mesmo caminho do coturno
# (tools/make_coturno.py + tools/build_coturno.gd). Duas formas e quatro cores, desenho próprio:
#   "baixo": tênis de quadra de cano baixo (tenis_baixo.res): sola de copo com lateral aparente e espinha de peixe embaixo,
#            biqueira, gáspea, palmilhas dos ilhoses, lingueta acolchoada, colarinho acolchoado, contraforte e aba
#            do calcanhar. A meia (até 12 cm) sai da própria pele da canela em tools/build_tenis.gd (--meia=12).
#            Cores: "branco" (couro branco, sola cor de mel, meia branca) e "grafite" (preto respingado de neon).
#   "alto":  tênis de basquete de cano alto (tenis_alto.res): colarinho acolchoado alto, cadarço até em cima, tira
#            no tornozelo, sola de copo grossa; a calça comprida entra no cano (cano largo de 17 a 22 cm).
#            Cores: "rubro" (couro vermelho, preto e branco) e "neon" (lendário, assets/outfit/tenis_neon.gdshader:
#            preto fosco com tubos de neon grossos nas bordas das peças e uma faixa de luz na sola por onde corre a
#            onda; na folha ORM o R é o que acende e o B a posição ao longo do pé, para a fase da luz, sem metal).
# Cada forma: malha de UM pé no quadro do pé (cm; X para fora, Y para a frente, Z para cima, origem no chão embaixo
# da junta do tornozelo, que fica a 8,45 cm) + grade de distância (esconde a pele de dentro), num JSON; e as texturas
# de cada cor (1024 px: _cor, _relevo = mapa de normais, _orm = G aspereza, B metal, R luz do lendário). A região da
# meia (cano baixo) tem embaixo a faixa do forro, a cor da parede de dentro da meia (build_tenis.gd).
#   python3 tools/make_tenis.py assets/outfit /tmp            (as duas formas e as quatro cores)
#   python3 tools/make_tenis.py assets/outfit /tmp baixo      (só uma forma; --sem-textura = só o JSON)
# Depois o encaixe nos dois pés do personagem (pesos dos ossos, espelho do pé esquerdo):
#   godot --headless --path . -s res://tools/build_tenis.gd -- --base=/tmp/tenis_baixo_base.json \
#         --out=res://assets/outfit/tenis_baixo.res --zpele=10.0 --meia=12.0
#   godot --headless --path . -s res://tools/build_tenis.gd -- --base=/tmp/tenis_alto_base.json \
#         --out=res://assets/outfit/tenis_alto.res --zpele=17.0
import json, sys
import numpy as np

TEX = 1024


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def pchip(xk, yk, x):
    """interpolação cúbica monótona (passa pelos pontos, sem ondas)"""
    xk = np.asarray(xk, float); yk = np.asarray(yk, float); x = np.asarray(x, float)
    h = np.diff(xk); d = np.diff(yk) / h
    m = np.zeros_like(yk)
    for i in range(1, len(xk) - 1):
        if d[i - 1] * d[i] > 0:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    m[0], m[-1] = d[0], d[-1]
    i = np.clip(np.searchsorted(xk, x) - 1, 0, len(xk) - 2)
    t = np.clip((x - xk[i]) / h[i], 0, 1)
    h00, h10, h01, h11 = 2*t**3 - 3*t**2 + 1, t**3 - 2*t**2 + t, -2*t**3 + 3*t**2, t**3 - t**2
    return h00 * yk[i] + h10 * h[i] * m[i] + h01 * yk[i + 1] + h11 * h[i] * m[i + 1]


def _arc(pts):
    return np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]


# ======================= perna do personagem =======================
# corte da pele da canela/tornozelo (medido no personagem masculino, quadro do pé): por altura Z, centro (X, Y) e o
# raio em 24 direções (0 = para trás, 6 = para fora, 12 = para a frente, 18 = para dentro). Serve para o colarinho
# acolchoado e o cano não entrarem na perna (a meia fica a 0,3 cm da pele).
PERNA = {
    5: (0.54, 3.90, [10.9, 9.1, 6.5, 5.0, 4.3, 4.1, 4.2, 4.6, 5.1, 6.1, 7.4, 8.6, 9.0, 8.3, 6.0, 4.7, 4.0, 3.7, 3.6, 3.8, 4.4, 5.6, 7.5, 10.2]),
    6: (0.28, 2.11, [9.0, 7.7, 5.9, 4.7, 4.1, 3.8, 3.9, 4.1, 4.8, 5.8, 7.2, 8.8, 9.2, 7.2, 5.7, 4.6, 4.0, 3.6, 3.6, 3.8, 4.2, 5.1, 6.3, 8.3]),
    7: (0.13, 1.15, [7.8, 6.9, 5.4, 4.4, 3.9, 3.6, 3.6, 3.9, 4.4, 5.5, 6.9, 8.2, 8.7, 6.9, 5.6, 4.5, 3.9, 3.6, 3.5, 3.6, 4.0, 4.7, 5.5, 7.0]),
    8: (0.15, 0.49, [7.0, 6.1, 4.9, 4.3, 3.8, 3.6, 3.4, 3.4, 3.9, 4.9, 6.4, 7.7, 8.1, 7.0, 5.8, 4.6, 3.9, 3.6, 3.5, 3.7, 4.0, 4.4, 5.0, 6.2]),
    9: (0.26, -0.53, [5.8, 5.0, 4.2, 3.9, 3.8, 3.7, 3.4, 3.4, 3.6, 4.2, 5.7, 7.2, 8.0, 7.2, 6.0, 4.8, 4.1, 3.8, 3.6, 3.7, 3.8, 3.9, 4.4, 5.4]),
    10: (0.18, -0.76, [5.5, 4.8, 4.0, 3.9, 3.9, 3.9, 3.7, 3.5, 3.5, 3.9, 5.0, 6.2, 6.9, 6.4, 5.2, 4.4, 4.0, 3.8, 3.6, 3.6, 3.6, 3.7, 4.0, 4.9]),
    11: (0.09, -0.90, [5.3, 4.8, 4.0, 4.0, 4.0, 4.0, 3.8, 3.6, 3.5, 3.7, 4.2, 5.1, 5.8, 5.5, 4.5, 4.0, 3.8, 3.7, 3.6, 3.5, 3.4, 3.5, 3.8, 4.6]),
    12: (0.10, -1.07, [5.1, 4.6, 4.0, 3.9, 3.9, 3.9, 3.7, 3.5, 3.4, 3.4, 3.7, 4.3, 4.9, 4.9, 4.2, 3.8, 3.7, 3.6, 3.5, 3.4, 3.3, 3.3, 3.6, 4.5]),
    13: (0.11, -1.54, [4.7, 4.3, 3.8, 3.5, 3.6, 3.6, 3.7, 3.5, 3.6, 3.5, 3.8, 4.3, 4.8, 4.8, 4.2, 3.8, 3.5, 3.4, 3.2, 3.1, 3.0, 3.0, 3.4, 4.1]),
    14: (0.21, -1.68, [4.5, 4.2, 3.7, 3.4, 3.4, 3.5, 3.5, 3.4, 3.4, 3.5, 3.7, 4.1, 4.5, 4.5, 4.0, 3.6, 3.4, 3.2, 3.0, 3.0, 3.0, 3.0, 3.4, 4.0]),
    15: (0.29, -2.03, [4.1, 3.9, 3.5, 3.3, 3.2, 3.3, 3.3, 3.3, 3.4, 3.5, 3.8, 4.3, 4.6, 4.5, 4.0, 3.5, 3.2, 3.0, 2.9, 2.9, 2.8, 2.9, 3.3, 3.8]),
    16: (0.54, -2.32, [3.8, 3.6, 3.3, 3.0, 2.9, 3.0, 3.0, 3.2, 3.2, 3.4, 3.8, 4.3, 4.6, 4.6, 4.1, 3.7, 3.2, 3.0, 3.1, 2.9, 2.9, 3.1, 3.4, 3.7]),
    17: (0.75, -2.57, [3.7, 3.4, 3.1, 2.9, 2.8, 2.8, 2.9, 3.1, 3.1, 3.4, 3.8, 4.4, 4.7, 4.7, 4.2, 3.7, 3.3, 3.2, 3.1, 3.0, 3.0, 3.3, 3.5, 3.6]),
    18: (1.02, -2.41, [3.9, 3.6, 3.3, 3.0, 2.8, 2.7, 2.8, 2.8, 3.0, 3.2, 3.6, 4.2, 4.4, 4.5, 4.1, 3.6, 3.4, 3.4, 3.4, 3.3, 3.4, 3.8, 3.9, 4.0]),
    19: (0.98, -2.64, [3.8, 3.6, 3.3, 3.1, 3.0, 2.9, 2.9, 3.0, 3.2, 3.5, 3.9, 4.6, 4.7, 4.6, 4.0, 3.6, 3.5, 3.3, 3.2, 3.3, 3.4, 3.7, 3.8, 3.9]),
    20: (0.96, -2.67, [3.9, 3.7, 3.5, 3.4, 3.2, 3.1, 3.1, 3.2, 3.4, 3.7, 4.2, 4.7, 4.7, 4.5, 4.0, 3.6, 3.5, 3.4, 3.3, 3.4, 3.4, 3.7, 3.9, 3.9]),
    21: (1.01, -2.50, [4.2, 4.1, 3.8, 3.6, 3.5, 3.4, 3.3, 3.3, 3.5, 3.7, 4.2, 4.5, 4.5, 4.4, 4.0, 3.6, 3.5, 3.4, 3.5, 3.6, 3.7, 4.0, 4.1, 4.2]),
    22: (1.09, -2.46, [4.4, 4.2, 4.0, 3.8, 3.6, 3.5, 3.4, 3.4, 3.5, 3.8, 4.2, 4.6, 4.5, 4.4, 4.0, 3.7, 3.6, 3.7, 3.7, 3.8, 3.9, 4.2, 4.3, 4.4]),
}


def perna_poly(z):
    """contorno da pele (24 pontos XY) na altura z (interpolado entre as fatias)"""
    zs = sorted(PERNA)
    z = float(np.clip(z, zs[0], zs[-1]))
    k = min(int(np.floor(z)), zs[-2])
    f = z - k
    out = []
    for kk, w in ((k, 1 - f), (k + 1, f)):
        cx, cy, r = PERNA[kk]
        a = 2 * np.pi * np.arange(24) / 24
        out.append(np.stack([cx + np.asarray(r) * np.sin(a), cy - np.asarray(r) * np.cos(a)], 1) * w)
    return out[0] + out[1]


def perna_dist(p):
    """distância horizontal (cm) do ponto até a pele da perna na mesma altura (negativa dentro da perna)"""
    poly = perna_poly(p[2])
    q = np.asarray(p[:2], float)
    A = poly; B = np.roll(poly, -1, 0)
    ab = B - A
    t = np.clip(((q - A) * ab).sum(1) / (ab * ab).sum(1), 0, 1)
    d = np.linalg.norm(q - (A + ab * t[:, None]), axis=1).min()
    ins = False
    for a, b in zip(A, B):
        if (a[1] > q[1]) != (b[1] > q[1]):
            if q[0] < a[0] + (q[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
                ins = not ins
    return -d if ins else d


# ======================= forma =======================
# fôrma do pé (comum às duas formas): centro em X e meias larguras (fora, dentro) por Y, sem o arredondamento do
# calcanhar e da ponta. O pé do personagem é largo do lado de fora na altura dos dedos (até X = 7,2)
FY_ = [-8, -6, -4, -2, 0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22]
XC_ = [0.15, 0.15, 0.2, 0.3, 0.45, 0.7, 0.95, 1.25, 1.55, 1.8, 1.9, 1.85, 1.75, 1.4, 1.1, 0.85]
WL_ = [3.75, 3.9, 4.15, 4.5, 4.75, 4.9, 5.05, 5.25, 5.45, 5.7, 5.7, 5.55, 5.12, 4.56, 3.6, 3.2]
WM_ = [3.75, 3.9, 4.15, 4.4, 4.55, 4.65, 4.75, 4.85, 5.05, 5.35, 5.55, 5.5, 4.75, 4.56, 3.6, 3.2]

MODELOS = {
    # cano baixo: o laço de cima (v = 1) é a borda do colarinho, que desce dos lados (abaixo do osso do tornozelo)
    "baixo": dict(
        VK=[0.0, 0.06, 0.13, 0.21, 0.30, 0.40, 0.50, 0.60, 0.70, 0.80, 0.90, 1.0],
        BY=[-8.05, -8.25, -8.35, -8.38, -8.32, -8.22, -8.1, -7.98, -7.9, -7.84, -7.8, -7.78],
        BZ=[2.95, 3.4, 3.85, 4.3, 4.75, 5.2, 5.7, 6.2, 6.7, 7.2, 7.65, 8.1],
        FY=[21.65, 21.97, 21.86, 21.3, 20.2, 18.6, 16.75, 14.9, 13.0, 11.0, 8.7, 6.2],
        FZ=[3.45, 4.05, 4.68, 5.18, 5.58, 5.9, 6.15, 6.48, 6.98, 7.8, 9.1, 10.6],
        # sola: espessura no salto e na frente, ponta levantada, ressalto da biqueira de borracha
        SALTO=2.9, FRENTE=2.2, PONTA=1.05, BIQ=0.45,
        # colarinho: altura do lado (em Y = -1) e o laço onde começa a descer
        COL_LADO=7.15, COL_V0=0.55, COL_Y=-0.8,
        NU=48, NV=20,
        EYE_V=None, N_EYE=6, EYE_A=13.6, EYE_B=7.35, EYE_OFF=2.15, GAP=1.1,
        LING=1.5,              # quanto a lingueta sobe acima do colarinho na frente
        CANO=False,
    ),
    # cano alto: o laço de cima é o colarinho alto (19,4 cm atrás); do meio para cima o laço vira o cano redondo
    "alto": dict(
        VK=[0.0, 0.04, 0.09, 0.14, 0.20, 0.27, 0.34, 0.42, 0.50, 0.58, 0.66, 0.74, 0.82, 0.91, 1.0],
        BY=[-8.05, -8.25, -8.35, -8.32, -8.2, -8.02, -7.84, -7.7, -7.62, -7.6, -7.62, -7.68, -7.76, -7.86, -7.95],
        BZ=[3.3, 3.8, 4.4, 5.1, 5.9, 6.9, 8.0, 9.2, 10.5, 11.8, 13.1, 14.5, 16.0, 17.7, 19.4],
        FY=[21.65, 21.85, 21.75, 21.25, 20.1, 18.4, 16.5, 14.4, 12.3, 10.3, 8.5, 6.95, 5.6, 4.35, 3.3],
        FZ=[3.6, 4.0, 4.4, 4.75, 5.1, 5.45, 5.85, 6.4, 7.25, 8.4, 9.75, 11.3, 13.2, 15.6, 18.4],
        SALTO=3.3, FRENTE=2.45, PONTA=1.05, BIQ=0.5,
        COL_LADO=18.55, COL_V0=0.8, COL_Y=-1.5,
        NU=48, NV=23,
        EYE_V=None, N_EYE=8, EYE_A=13.2, EYE_B=4.15, EYE_OFF=1.95, GAP=1.0,
        LING=1.4,
        CANO=True, CANO_V=(0.5, 0.86),
        STRAP_V=(0.78, 0.9), STRAP_SPAN=7.3,
    ),
}

# regiões da folha (pixels: x0, y0, largura, altura); as duas formas usam a mesma divisão
R_UP = (0, 0, 1024, 576)        # cabedal: u -> x (0 = atrás, 0,25 = fora, 0,5 = frente), v -> y (colarinho em cima)
R_COL = (0, 576, 1024, 72)      # colarinho acolchoado e forro
R_LADO = (0, 648, 1024, 80)     # borda e lateral da sola de copo
R_FUNDO = (0, 728, 640, 296)    # fundo da sola (vista de baixo)
R_CAD = (640, 728, 384, 40)     # cadarço (x = comprimento corrido do cadarço inteiro)
R_MET = (640, 768, 128, 40)     # ilhoses
R_ALCA = (768, 768, 256, 40)    # aba do calcanhar
R_LING = (640, 808, 192, 216)   # topo da lingueta (frente e forro)
R_EXTRA = (832, 808, 192, 216)  # meia (cano baixo) ou tira do tornozelo (cano alto)
PAD = 2.0                       # margem dentro de cada região (o filtro não puxa a cor da vizinha)
MEIA_U = 1.125                  # a meia repete em u (período: meia volta da perna): a emenda usa u até 1,125
MEIA_Z0, MEIA_Z1 = 2.0, 12.4    # alturas (cm) da meia nas bordas de baixo e de cima da região
MEIA_TOPO = 12.0                # borda de cima da meia (build_tenis.gd --meia=12)
# faixa de baixo da região da meia (alturas, cm: essa parte da meia fica escondida dentro do tênis): forro escuro, a cor
# da parede de dentro da meia (build_tenis.gd). Sem a perna (ícone) a boca da meia mostra o forro, mais escuro no fundo
MEIA_FORRO = (2.05, 2.75)


def rx(region, f):
    return region[0] + PAD + np.asarray(f, float) * (region[2] - 2 * PAD)


def ry(region, f):
    return region[1] + PAD + np.asarray(f, float) * (region[3] - 2 * PAD)


# densidade das colunas em volta do laço: mais na frente (bico, cadarço) e um pouco atrás (calcanhar)
_XS = np.linspace(0, 1, 2001)
_RHO = 1 + 1.25 * np.exp(-((1 - _XS) / 0.2) ** 2) + 0.35 * np.exp(-(_XS / 0.14) ** 2)
_CUM = np.r_[0, np.cumsum((_RHO[1:] + _RHO[:-1]) / 2)]
_CUM /= _CUM[-1]


def u_to_arc(p):
    """parâmetro da coluna (0..1, metade do laço) -> fração do comprimento (0 = atrás, 1 = frente)"""
    return np.interp(p, _CUM, _XS)


def arc_to_u(x):
    return np.interp(x, _XS, _CUM)


class Mesh:
    def __init__(self):
        self.P = []; self.N = []; self.UV = []; self.F = []; self.part = []

    def add_grid(self, G, UV, part, closed=False, flip=False, normals=None):
        """grade (nv, nu, 3) com UV (nv, nu, 2) em pixels da folha; closed = liga a última coluna na primeira"""
        nv, nu, _ = G.shape
        base = sum(len(p) for p in self.P)
        V = G.reshape(-1, 3)
        F = []
        for j in range(nv - 1):
            for i in range(nu - 1 if not closed else nu):
                i2 = (i + 1) % nu
                a, b, c, d = j * nu + i, j * nu + i2, (j + 1) * nu + i2, (j + 1) * nu + i
                F += [(a, b, c), (a, c, d)] if not flip else [(a, c, b), (a, d, c)]
        F = np.array(F)
        N = normals.reshape(-1, 3) if normals is not None else vert_normals(V, F)
        self.P.append(V); self.N.append(N); self.UV.append(UV.reshape(-1, 2)); self.F.append(F + base)
        self.part.append(np.full(len(V), part))

    def arrays(self):
        return (np.vstack(self.P), np.vstack(self.N), np.vstack(self.UV), np.vstack(self.F), np.concatenate(self.part))


def vert_normals(V, F):
    N = np.zeros_like(V)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    for k in range(3):
        np.add.at(N, F[:, k], fn)
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)


def grid_normals(G, closed=True):
    """normais por vértice de uma grade (nv, nu, 3), média das faces vizinhas (sem sinal definido)"""
    nv, nu, _ = G.shape
    if closed:
        du = np.roll(G, -1, 1) - np.roll(G, 1, 1)
    else:
        p = np.pad(G, ((0, 0), (1, 1), (0, 0)), mode='edge')
        du = p[:, 2:] - p[:, :-2]
    p = np.pad(G, ((1, 1), (0, 0), (0, 0)), mode='edge')
    dv = p[2:] - p[:-2]
    n = np.cross(du, dv)
    return n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-12)


class Tenis:
    def __init__(self, nome):
        self.nome = nome
        for k, v in MODELOS[nome].items():
            setattr(self, k, v)
        self._ld = {}
        self.eyes = None

    # ---------- sola ----------
    def sole_bot(self, Y):
        """fundo da sola: ponta levantada e chanfro do salto"""
        Y = np.asarray(Y, float)
        return self.PONTA * ss(12.5, 22.2, Y) ** 1.6 + 0.32 * ss(-6.7, -8.7, Y)

    def sole_top(self, Y):
        """topo da sola de copo (onde o cabedal entra nela): grossa no salto, ressalto da borracha na ponta"""
        Y = np.asarray(Y, float)
        base = self.PONTA * ss(12.5, 22.2, Y) ** 1.6
        esp = self.FRENTE + (self.SALTO - self.FRENTE) * (1 - ss(-1.5, 8.0, Y)) - 0.3 * ss(16.0, 21.7, Y)
        return base + esp + self.BIQ * ss(17.0, 21.3, Y)

    # ---------- perfis ----------
    def prof(self, k, v):
        return pchip(self.VK, getattr(self, k), v)

    def ztop(self, Y):
        """altura da linha do meio de cima (biqueira, gáspea, lingueta) em cada Y"""
        fy = np.array(self.FY[1:])[::-1]; fz = np.array(self.FZ[1:])[::-1]
        return pchip(fy, fz, np.clip(Y, fy[0], fy[-1]))

    def beta(self, v):
        """0 = forma do pé, 1 = cano redondo (só no cano alto)"""
        if not self.CANO:
            return 0.0 * np.asarray(v, float)
        return ss(self.CANO_V[0], self.CANO_V[1], v)

    def shaft(self, v):
        """centro em X e meia largura do cano redondo (cano alto), a partir da perna mais a folga da calça"""
        z = self.prof('BZ', v)
        xc = 0.35 + 0.5 * ss(11.0, 17.0, z)
        w = 4.6 - 0.15 * ss(14.0, 19.0, z)
        return xc, w

    def dip(self, v, Y):
        """quanto o laço v desce dos lados (borda do colarinho mais baixa que atrás e que na frente)"""
        Yb, Zb, Yf, Zf = self.prof('BY', v), self.prof('BZ', v), self.prof('FY', v), self.prof('FZ', v)
        z_lado = Zb + (self.COL_Y - Yb) * (Zf - Zb) / (Yf - Yb)
        # altura do lado que o laço deveria ter: sobe suave até a borda do colarinho
        v0 = self.COL_V0
        Yb0, Zb0, Yf0, Zf0 = (self.prof(k, v0) for k in ('BY', 'BZ', 'FY', 'FZ'))
        z0 = Zb0 + (self.COL_Y - Yb0) * (Zf0 - Zb0) / (Yf0 - Yb0)
        w = np.clip((v - v0) / (1 - v0), 0, 1)
        alvo = z0 + (self.COL_LADO - z0) * (1 - (1 - w) ** 1.6) if v > v0 else z_lado
        d = max(0.0, float(z_lado - alvo))
        # forma ao longo de Y: zero atrás e perto da frente, máximo no lado
        ya, yb = Yb + 0.6, Yf - 1.6
        t = np.clip((np.asarray(Y, float) - ya) / max(yb - ya, 1e-6), 0, 1)
        tc = np.clip((self.COL_Y - ya) / (yb - ya), 0.05, 0.95)
        bump = np.where(t < tc, np.sin(0.5 * np.pi * t / tc), np.cos(0.5 * np.pi * (t - tc) / (1 - tc)))
        return d * np.clip(bump, 0, 1) ** 1.3

    def loop_dense(self, v):
        """laço na altura v, denso: (metade de fora costas->frente, metade de dentro costas->frente)"""
        key = round(float(v), 6)
        if key in self._ld:
            return self._ld[key]
        Yb, Zb, Yf, Zf = self.prof('BY', v), self.prof('BZ', v), self.prof('FY', v), self.prof('FZ', v)
        beta = float(self.beta(v))
        L = Yf - Yb
        s = np.linspace(0, 1, 801)
        Y = Yb + L * (1 - np.cos(np.pi * s)) / 2
        Z = Zb + (Y - Yb) * (Zf - Zb) / L
        Yb0, Zb0, Yf0, Zf0 = (self.prof(k, 0.0) for k in ('BY', 'BZ', 'FY', 'FZ'))
        Z = Z + (1 - ss(0.0, 0.2, v)) * (self.sole_top(Y) - 0.12 - (Zb0 + (Y - Yb0) * (Zf0 - Zb0) / (Yf0 - Yb0)))
        Z = Z - self.dip(v, Y)
        Rb = (1 - beta) * 4.2 + beta * L / 2
        Rf = (1 - beta) * (6.5 + 1.2 * ss(0.3, 0.6, v)) + beta * L / 2
        nb = 2.3 - 0.3 * beta
        nf = 2.0
        tb = np.clip((Yb + Rb - Y) / Rb, 0, 1); Eb = (1 - tb ** nb) ** (1 / nb)
        tf = np.clip((Y - (Yf - Rf)) / Rf, 0, 1); Ef = (1 - tf ** nf) ** (1 / nf)
        # na gáspea o corte é um arco (cheio embaixo, estreitando até a linha de cima), como numa fôrma
        zs = self.sole_top(Y)
        t = np.clip((Z - zs) / np.maximum(self.ztop(Y) - zs, 0.5), 0.0, 1.0)
        S = (1 - t ** 2.4) ** (1 / 2.4)
        k = ss(5.5, 9.5, Y) * (1 - beta) * ss(0.16, 0.4, v)
        Ef = Ef ** (1 - k)
        f = 1 - k * (1 - S)
        wl0, wm0, xc0 = pchip(FY_, WL_, Y), pchip(FY_, WM_, Y), pchip(FY_, XC_, Y)
        if beta > 0:
            sxc, sw = self.shaft(v)
        else:
            sxc, sw = 0.0, 0.0
        wl = ((1 - beta) * wl0 + beta * sw) * Eb * Ef * f
        wm = ((1 - beta) * wm0 + beta * sw) * Eb * Ef * f
        xc = (1 - beta) * xc0 + beta * sxc
        out = (np.stack([xc + wl, Y, Z], 1), np.stack([xc - wm, Y, Z], 1))
        self._ld[key] = out
        return out

    def loop_at(self, v, u):
        """pontos do laço v nos parâmetros u (0 = costas, 0,25 = lado de fora, 0,5 = frente, 0,75 = lado de dentro)"""
        lat, med = self.loop_dense(v)
        u = np.asarray(u, float) % 1.0
        out = np.zeros((len(u), 3))
        for half, pts, sel in [(0, lat, u <= 0.5), (1, med, u > 0.5)]:
            d = _arc(pts)
            p = (u[sel] * 2) if half == 0 else ((1 - u[sel]) * 2)
            x = u_to_arc(p)
            out[sel] = np.stack([np.interp(x * d[-1], d, pts[:, k]) for k in range(3)], 1)
        return out

    def u_at_offset(self, v, off):
        """u na frente do laço v cuja distância (comprimento sobre o laço) da linha do meio é off (+ = fora)"""
        lat, med = self.loop_dense(v)
        pts = lat if off > 0 else med
        d = _arc(pts)
        x = (d[-1] - abs(off)) / d[-1]
        p = arc_to_u(x)
        return p / 2 if off > 0 else 1 - p / 2

    def eyelets(self):
        """ilhoses: (v, u de fora, u de dentro) do de baixo até o de cima"""
        if self.eyes is None:
            vs = np.linspace(0, 1, 801)
            fy = self.prof('FY', vs)
            ys = np.linspace(self.EYE_A, self.EYE_B, self.N_EYE)
            # espaçamento igual no comprimento da linha da frente
            fz = self.prof('FZ', vs)
            arc = _arc(np.stack([fy, fz], 1))
            a0 = np.interp(-self.EYE_A, -fy, arc); a1 = np.interp(-self.EYE_B, -fy, arc)
            ev = np.interp(np.linspace(a0, a1, self.N_EYE), arc, vs)
            self.eyes = [(float(v), self.u_at_offset(v, self.EYE_OFF), self.u_at_offset(v, -self.EYE_OFF)) for v in ev]
        return self.eyes

    def upper_grid(self, nv=None, nu=None):
        nv = nv or self.NV; nu = nu or self.NU
        us = np.linspace(0, 1, nu + 1)
        vs = np.linspace(0, 1, nv)
        return np.stack([self.loop_at(v, us) for v in vs]), us, vs


# ======================= malha =======================
def outward(V, N, center):
    d = V - center
    d[:, 2] = 0
    return np.sign((N * d).sum(1).mean())


NU_SOLA = 56


def build(T):
    M = Mesh()
    G, us, vs = T.upper_grid()
    UV = np.zeros(G.shape[:2] + (2,))
    UV[..., 0] = rx(R_UP, us[None, :])
    UV[..., 1] = ry(R_UP, 1 - vs[:, None])
    Gc = G[:, :-1]
    Ng = grid_normals(Gc)
    sgn = np.sign((Ng[len(vs) // 2] * (Gc[len(vs) // 2] - Gc[len(vs) // 2].mean(0))).sum(-1).mean())
    Ng = Ng * sgn
    Ngf = np.concatenate([Ng, Ng[:, :1]], 1)
    t = Mesh(); t.add_grid(Gc, UV[:, :-1], 0, closed=True)
    Vt, Nt, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]])
    flip = (fn * Ng.reshape(-1, 3)[Ft[:, 0]]).sum() < 0
    M.add_grid(G, UV, 0, flip=flip, normals=Ngf)
    T.Gc, T.Ng = Gc, Ng
    add_collar(M, T)
    add_sole(M, T)
    add_tongue(M, T)
    add_laces(M, T)
    add_heel_tab(M, T)
    if T.CANO:
        add_strap(M, T)
    return M


def surf_frame(T, u, v):
    """ponto, normal e direções (u e v) do cabedal em (u, v), exato no laço (normal pela vizinhança)"""
    e = 1e-3
    p = T.loop_at(v, [u])[0]
    pu = T.loop_at(v, [u + e])[0] - T.loop_at(v, [u - e])[0]
    v1, v0 = min(v + e, 1.0), max(v - e, 0.0)
    pv = T.loop_at(v1, [u])[0] - T.loop_at(v0, [u])[0]
    n = np.cross(pu, pv)
    n /= np.linalg.norm(n)
    # para fora: longe do eixo do pé
    c = np.array([1.0, 6.0, 3.0]) if v < 0.5 or not T.CANO else np.array([0.8, -2.0, p[2]])
    if np.dot(n, p - c) < 0 and v < 0.97:
        n = -n
    return p, n, pu / np.linalg.norm(pu), pv / np.linalg.norm(pv)


# colarinho: perfil do rolo (para fora, para cima, em cm, a partir da borda do cabedal); "dentro" é escalado pela
# folga até a pele (a meia fica a 0,3 cm da pele: o forro não pode entrar nela)
CPROF_BAIXO = [(0.0, 0.0), (0.13, 0.36), (0.1, 0.76), (-0.12, 1.02), (-0.46, 1.04), (-0.73, 0.78), (-0.85, 0.3),
               (-0.85, -0.55)]
CPROF_ALTO = [(0.0, 0.0), (0.18, 0.42), (0.14, 0.92), (-0.14, 1.24), (-0.52, 1.26), (-0.82, 0.98), (-0.95, 0.4),
              (-0.95, -0.65)]
FORRO_K = [3, 6]


def _front_dist(T, v, u):
    """distância (comprimento sobre o laço v) do ponto u até a linha do meio da frente (+ = lado de fora)"""
    lat, med = T.loop_dense(v)
    u = u % 1.0
    pts = lat if u <= 0.5 else med
    d = _arc(pts)
    p = u * 2 if u <= 0.5 else (1 - u) * 2
    x = u_to_arc(p)
    return (d[-1] - x * d[-1]) * (1 if u <= 0.5 else -1)


def add_collar(M, T):
    Gc, Ng = T.Gc, T.Ng
    nv = Gc.shape[0]
    prof = CPROF_ALTO if T.CANO else CPROF_BAIXO
    top = Gc[-1]; below = Gc[-2]
    n_out = Ng[-1].copy(); n_out[:, 2] = 0; n_out /= np.linalg.norm(n_out, axis=1, keepdims=True)
    up = top - below; up /= np.linalg.norm(up, axis=1, keepdims=True)
    # folga para dentro: até a pele na altura do rolo, menos a meia (0,3) e uma margem
    folga = np.array([perna_dist(p + np.array([0, 0, 0.5])) for p in top])
    din = np.clip((folga - 0.75) / 0.95, 0.2, 1.0)
    T.col_folga = folga
    # na frente o rolo some (a lingueta sai ali, entre as palmilhas dos ilhoses)
    lat, med = T.loop_dense(1.0)
    us_top = np.linspace(0, 1, Gc.shape[1] + 1)[:-1]
    lf = np.array([_front_dist(T, 1.0, u) for u in us_top])
    fr = 0.12 + 0.88 * ss(1.6, 3.6, np.abs(lf))
    T.col_front = fr
    rings = []
    for a, b in prof:
        s = np.where(a < 0, din, 1.0) * fr
        rings.append(top + n_out * (a * s)[:, None] + up * (b * fr)[:, None])
    for k in FORRO_K:
        Gk = Gc[nv - 1 - k]
        nk = Ng[nv - 1 - k].copy(); nk[:, 2] = 0; nk /= np.linalg.norm(nk, axis=1, keepdims=True)
        dk = np.array([perna_dist(p) for p in Gk])
        rings.append(Gk - nk * np.clip(dk - 0.7, 0.1, 0.62)[:, None])
    C = np.stack(rings)
    C = np.concatenate([C, C[:, :1]], 1)
    us = np.linspace(0, 1, C.shape[1])
    UVc = np.zeros(C.shape[:2] + (2,))
    UVc[..., 0] = rx(R_COL, us[None, :])
    UVc[..., 1] = ry(R_COL, np.linspace(0, 1, len(rings))[:, None])
    Ncg = grid_normals(C[:, :-1])
    # o rolo de fora aponta para fora (anel 2), o forro para dentro: a ordem dos anéis já cuida disso
    sg = np.sign((Ncg[2] * n_out).sum(1).mean())
    Ncg = Ncg * sg
    t = Mesh(); t.add_grid(C[:, :-1], UVc[:, :-1], 1, closed=True)
    Vt, _, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]])
    flip = (fn * Ncg.reshape(-1, 3)[Ft[:, 0]]).sum() < 0
    M.add_grid(C, UVc, 1, flip=flip, normals=np.concatenate([Ncg, Ncg[:, :1]], 1))
    T.collar_rings = C


# sola de copo: anéis (para fora a partir do pé do cabedal, altura: "t" = em relação ao topo, "b" = ao fundo)
SOLA_BORDA = [(-0.45, 't', -0.05), (0.04, 't', 0.14), (0.32, 't', 0.12)]
SOLA_LADO = [(0.32, 't', 0.12), (0.48, 't', -0.1), (0.52, 't', -0.45), (0.5, 'b', 0.62), (0.58, 'b', 0.48),
             (0.58, 'b', 0.2), (0.4, 'b', 0.0)]
SOLA_ANEIS = SOLA_BORDA + SOLA_LADO[1:]
K_ARO = 1.5                     # entre os anéis 1 e 2: o alto do aro que abraça o cabedal
K_SOLADO = [r[1] for r in SOLA_ANEIS].index('b')     # primeiro anel do solado (borracha de baixo)


def add_sole(M, T):
    us = np.linspace(0, 1, NU_SOLA + 1)[:-1]
    L0 = T.loop_at(0.0, us)
    # normal horizontal para fora do contorno
    tg = np.roll(L0, -1, 0) - np.roll(L0, 1, 0)
    n2 = np.stack([tg[:, 1], -tg[:, 0], np.zeros(len(L0))], 1)
    n2 /= np.linalg.norm(n2, axis=1, keepdims=True)
    c = L0.mean(0)
    if ((L0 - c) * n2).sum() < 0:
        n2 = -n2
    T.sole_L0, T.sole_n2 = L0, n2
    Y = L0[:, 1]

    def ring(off, ref, dz):
        p = L0 + n2 * off
        yy = p[:, 1]
        zt, zb = T.sole_top(yy), T.sole_bot(yy)
        z = {'t': zt, 'b': zb, 'm': 0.5 * (zt - 0.45 + zb + 0.62)}[ref] + dz
        p = p.copy(); p[:, 2] = z
        return p

    def strip(rings, region, part, vmode='uv'):
        S = np.stack(rings)
        S = np.concatenate([S, S[:, :1]], 1)
        UVs = np.zeros(S.shape[:2] + (2,))
        uu = np.linspace(0, 1, S.shape[1])
        UVs[..., 0] = rx(region, uu[None, :])
        dv = np.linalg.norm(np.diff(S[:, :-1], axis=0), axis=-1).mean(1)
        vv = np.concatenate([[0.0], np.cumsum(dv)]) / dv.sum()
        T.sole_v = vv
        UVs[..., 1] = ry(region, vv[:, None])
        Ns = grid_normals(S[:, :-1])
        sg = outward(S[:, :-1].reshape(-1, 3), Ns.reshape(-1, 3), np.array([1.0, 7.0, 0.0]))
        Ns *= sg
        t = Mesh(); t.add_grid(S[:, :-1], UVs[:, :-1], part, closed=True)
        Vt, _, _, Ft, _ = t.arrays()
        fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]])
        flip = (fn * Ns.reshape(-1, 3)[Ft[:, 0]]).sum() < 0
        M.add_grid(S, UVs, part, flip=flip, normals=np.concatenate([Ns, Ns[:, :1]], 1))

    rings = [ring(*r) for r in SOLA_ANEIS]
    # borda + lateral numa faixa só (R_LADO), v proporcional ao índice do anel
    strip(rings, R_LADO, 3)
    T.sole_rings = rings
    # fundo: projeção de baixo (X, Y) na região do fundo
    last = rings[-1]
    fr = [last]
    for sh in (0.62, 0.2):
        p = last.copy()
        xc = pchip(FY_, XC_, p[:, 1])
        yc = 6.5
        p[:, 0] = xc + (p[:, 0] - xc) * sh
        p[:, 1] = yc + (p[:, 1] - yc) * (0.35 + 0.65 * sh)
        p[:, 2] = T.sole_bot(p[:, 1])
        fr.append(p)
    S = np.stack(fr)
    S = np.concatenate([S, S[:, :1]], 1)
    UVf = np.zeros(S.shape[:2] + (2,))
    UVf[..., 0] = rx(R_FUNDO, (S[..., 1] + 9.0) / 31.5)
    UVf[..., 1] = ry(R_FUNDO, (S[..., 0] + 5.5) / 14.0)
    Nf = grid_normals(S[:, :-1])
    Nf = Nf * -np.sign(Nf[..., 2].mean())
    t = Mesh(); t.add_grid(S[:, :-1], UVf[:, :-1], 4, closed=True)
    Vt, _, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]])
    flip = (fn * Nf.reshape(-1, 3)[Ft[:, 0]]).sum() < 0
    M.add_grid(S, UVf, 4, flip=flip, normals=np.concatenate([Nf, Nf[:, :1]], 1))
    # tampa do meio do fundo (leque até o centro)
    T.sole_fundo = S


def tube(path, rad_a, rad_b, sides, region, part, M, up_hint=None, uv_x=None):
    """tubo achatado ao longo do caminho (pontos (n, 3)); rad_a = meia largura, rad_b = meia espessura"""
    path = np.asarray(path, float)
    n = len(path)
    Tg = np.gradient(path, axis=0); Tg /= np.linalg.norm(Tg, axis=1, keepdims=True)
    ref = np.asarray(up_hint, float) if up_hint is not None else np.array([0, 0, 1.0])
    if ref.ndim == 1:
        ref = np.tile(ref, (n, 1))
    Nn = ref - Tg * (ref * Tg).sum(1, keepdims=True); Nn /= np.linalg.norm(Nn, axis=1, keepdims=True)
    Bn = np.cross(Tg, Nn)
    ang = np.linspace(0, 2 * np.pi, sides + 1)
    G = np.zeros((n, sides + 1, 3)); NN = np.zeros_like(G)
    ra = np.broadcast_to(np.asarray(rad_a, float), (n,))
    rb = np.broadcast_to(np.asarray(rad_b, float), (n,))
    for k, a in enumerate(ang):
        G[:, k] = path + Bn * (ra * np.cos(a))[:, None] + Nn * (rb * np.sin(a))[:, None]
        nn = Bn * (np.cos(a) / ra)[:, None] + Nn * (np.sin(a) / rb)[:, None]
        NN[:, k] = nn / np.linalg.norm(nn, axis=1, keepdims=True)
    ln = _arc(path)
    UV = np.zeros((n, sides + 1, 2))
    fx = ln / max(ln[-1], 1e-6) if uv_x is None else np.interp(ln / max(ln[-1], 1e-6), [0, 1], uv_x)
    UV[..., 0] = rx(region, fx[:, None])
    UV[..., 1] = ry(region, (ang / (2 * np.pi))[None, :])
    # a frente do triângulo: confere com a normal
    t = Mesh(); t.add_grid(G, UV, part, normals=NN)
    Vt, _, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]])
    flip = (fn * NN.reshape(-1, 3)[Ft[:, 0]]).sum() < 0
    M.add_grid(G, UV, part, flip=flip, normals=NN)


def ring_mesh(M, c, n, r_out, r_in, region, sides, part=6, solid=False, h=0.05):
    """argola achatada (ilhós) ou disco (nó) centrado em c, virado para n"""
    n = n / np.linalg.norm(n)
    a = np.cross(n, [0, 0, 1.0])
    if np.linalg.norm(a) < 1e-3:
        a = np.cross(n, [1.0, 0, 0])
    a /= np.linalg.norm(a); b = np.cross(n, a)
    ang = np.linspace(0, 2 * np.pi, sides + 1)
    outer = np.array([c + (a * np.cos(t) + b * np.sin(t)) * r_out for t in ang])
    if solid:
        inner = np.array([c + n * 0.12 for _ in ang])
    else:
        inner = np.array([c + n * h + (a * np.cos(t) + b * np.sin(t)) * r_in for t in ang])
    G = np.stack([outer, inner])
    UV = np.zeros((2, sides + 1, 2))
    UV[..., 0] = rx(region, (ang / (2 * np.pi))[None])
    UV[0, :, 1] = ry(region, 0.15); UV[1, :, 1] = ry(region, 0.85)
    NN = np.tile(n, (2, sides + 1, 1))
    t = Mesh(); t.add_grid(G, UV, part, normals=NN)
    Vt, _, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[0, 1]] - Vt[Ft[0, 0]], Vt[Ft[0, 2]] - Vt[Ft[0, 0]])
    M.add_grid(G, UV, part, flip=np.dot(fn, n) < 0, normals=NN)


def add_laces(M, T):
    E = T.eyelets()
    pts = []
    for (v, ul, um) in E:
        pl, nl, _, _ = surf_frame(T, ul, v)
        pm, nm, _, _ = surf_frame(T, um, v)
        pts.append((pl, nl, pm, nm))
        for p, n in [(pl, nl), (pm, nm)]:
            ring_mesh(M, p + n * 0.05, n, 0.27, 0.14, R_MET, 6)
    T.eye_pts = pts
    # cadarço: barra embaixo e cruzado subindo (um por cima do outro no cruzamento); o comprimento corrido do
    # cadarço inteiro vai em x da textura (o desenho do cadarço continua de um trecho para o outro)
    segs = [(pts[0][0], pts[0][1], pts[0][2], pts[0][3], 0.0)]
    for k in range(len(pts) - 1):
        segs.append((pts[k][0], pts[k][1], pts[k + 1][2], pts[k + 1][3], 0.12))
        segs.append((pts[k][2], pts[k][3], pts[k + 1][0], pts[k + 1][1], -0.04))
    strap_v = getattr(T, 'strap_v', None)
    paths = []
    for a, na, b, nb, hh in segs:
        tt = np.linspace(0, 1, 5)[:, None]
        n = na * (1 - tt) + nb * tt
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        path = a * (1 - tt) + b * tt + n * (0.2 + (0.16 + hh) * np.sin(np.pi * tt))
        paths.append((path, n))
    T.lace_paths = [p for p, _ in paths]
    tot = sum(_arc(p)[-1] for p, _ in paths)
    acc = 0.0
    for path, n in paths:
        ln = _arc(path)[-1]
        x0, x1 = acc / tot * 0.82, (acc + ln) / tot * 0.82
        acc += ln
        tube(path, 0.27, 0.06, 4, R_CAD, 5, M, up_hint=n, uv_x=(x0, x1))
    # laço (nó) em cima: duas orelhas e duas pontas caindo
    (pl, nl, pm, nm) = pts[-1]
    c = (pl + pm) / 2
    nc = nl + nm; nc /= np.linalg.norm(nc)
    side = pl - pm; side /= np.linalg.norm(side)
    upv = np.cross(nc, side); upv *= np.sign(upv[2]) if upv[2] != 0 else 1
    knot = c + nc * 0.42
    xs = 0.82
    for sgn in [1, -1]:
        ang = np.linspace(0, 2 * np.pi, 9)
        loop = np.array([knot + side * sgn * (1.5 * (1 - np.cos(a)) / 2 + 0.05) + upv * (0.45 * np.sin(a) - 0.25 * (1 - np.cos(a)) / 2)
                         + nc * (0.12 * np.sin(a / 2) - 0.2 * (1 - np.cos(a)) / 2) for a in ang])
        tube(loop, 0.25, 0.055, 4, R_CAD, 5, M, up_hint=nc, uv_x=(xs, xs + 0.06))
        tail = np.array([knot + side * sgn * (0.25 + 0.5 * t) - upv * (0.2 + 2.6 * t) + nc * (0.1 + 0.25 * np.sin(np.pi * t)) for t in np.linspace(0, 1, 5)])
        tube(tail, 0.25, 0.055, 4, R_CAD, 5, M, up_hint=nc, uv_x=(xs + 0.06, xs + 0.12))
        xs += 0.06
    ring_mesh(M, knot, nc, 0.36, 0.0, R_CAD, 6, part=5, solid=True)


def add_tongue(M, T):
    """topo da lingueta: painel acolchoado que sai de dentro do colarinho, entre as palmilhas, e sobe acima dele na
    frente (quadro do meio da frente: atravessado em X, curvado de leve em volta do tornozelo)"""
    ncol = 9
    half = 2.55
    c, n_c, _, _ = surf_frame(T, 0.5, 1.0)
    pin = T.loop_at(0.95, [0.5])[0]
    up_c = c - pin; up_c -= n_c * np.dot(up_c, n_c); up_c /= np.linalg.norm(up_c)
    side = np.cross(up_c, n_c); side /= np.linalg.norm(side)
    if side[0] < 0:
        side = -side
    lift = T.LING
    rows, nrm = [], []
    for h, o in [(-1.4, 0.05), (-0.4, 0.22), (0.35, 0.36), (lift * 0.6, 0.46), (lift * 0.93, 0.52), (lift * 1.1, 0.42)]:
        row = []; rn = []
        for i, ofs in enumerate(np.linspace(half, -half, ncol)):
            w = ofs / half
            hh = h * (1 - 0.3 * w ** 4) if h > 0 else h
            # curva em volta do tornozelo (os lados vão para trás) e estufado no meio
            # cano alto: a parte de cima encosta na canela (a calça por dentro do cano não aparece pela fresta)
            puxa = 0.62 * ss(0.0, lift * 1.1, hh) if T.CANO else 0.0
            p = c + side * ofs + up_c * hh + n_c * (o + 0.14 * (1 - w * w) - 0.2 * w * w - puxa)
            nn = n_c + side * (0.35 * w)
            row.append(p); rn.append(nn / np.linalg.norm(nn))
        rows.append(row); nrm.append(rn)
    G = np.array(rows); NN = np.array(nrm)
    UV = np.zeros(G.shape[:2] + (2,))
    UV[..., 0] = rx(R_LING, np.linspace(0, 1, ncol)[None] * 0.5)
    UV[..., 1] = ry(R_LING, (1 - np.linspace(0, 1, len(rows)))[:, None])
    t = Mesh(); t.add_grid(G, UV, 7, normals=NN)
    Vt, _, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]]).sum(0)
    fl = np.dot(fn, NN.reshape(-1, 3).mean(0)) < 0
    M.add_grid(G, UV, 7, flip=fl, normals=NN)
    # costas da aba (forro), um pouco para dentro; a borda de cima fecha com uma faixa
    G2 = G - NN * 0.24
    UV2 = UV.copy(); UV2[..., 0] = rx(R_LING, 0.5 + np.linspace(0, 1, ncol)[None] * 0.5)
    M.add_grid(G2, UV2, 7, flip=not fl, normals=-NN)
    E = np.stack([G[-1], G2[-1]])
    UVe = np.zeros(E.shape[:2] + (2,)); UVe[..., 0] = rx(R_LING, np.linspace(0, 1, ncol)[None] * 0.5)
    UVe[..., 1] = ry(R_LING, np.array([0.0, 0.03])[:, None])
    Ne = np.tile(up_c, E.shape[:2] + (1,))
    t = Mesh(); t.add_grid(E, UVe, 7, normals=Ne)
    Vt, _, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]]).sum(0)
    M.add_grid(E, UVe, 7, flip=np.dot(fn, up_c) < 0, normals=Ne)
    T.tongue = G


def add_heel_tab(M, T):
    """aba do calcanhar: tira de couro no meio de trás, por fora do contraforte e do colarinho, passando um pouco
    acima dele (ponta arredondada e fechada)"""
    C = T.collar_rings
    ktop = int(np.argmax(C[:, 0, 2]))
    pts = []
    for v in (0.62, 0.78, 0.92, 1.0):
        p, n, _, _ = surf_frame(T, 0.0, v)
        pts.append(p + n * 0.1)
    p1, n1, du, dv = surf_frame(T, 0.0, 1.0)
    side = du - n1 * np.dot(du, n1); side /= np.linalg.norm(side)
    nb = n1.copy(); nb[2] = 0; nb /= np.linalg.norm(nb)
    for k in range(1, ktop + 1):
        pts.append(C[k, 0] + nb * 0.1)
    top = C[ktop, 0] + nb * 0.1
    rise = 1.05 if not T.CANO else 1.25
    for t in (0.45, 0.8, 1.0):
        pts.append(top + np.array([0, 0, rise * t]) + nb * (0.12 * t * t))
    pts = np.array(pts)
    n = len(pts)
    ra = np.full(n, 1.2); rb = np.full(n, 0.1)
    ra[-1] = 0.75; rb[-1] = 0.02          # ponta arredondada
    ra[-2] = 1.12
    hint = np.tile(nb, (n, 1))
    tube(pts, ra, rb, 6, R_ALCA, 8, M, up_hint=hint)


def add_strap(M, T):
    """tira do tornozelo (cano alto): faixa larga por cima do cadarço, de um lado ao outro do cano"""
    v0, v1 = T.STRAP_V
    nr, nc = 5, 15
    rows = np.linspace(v0, v1, nr)
    span = T.STRAP_SPAN
    G = np.zeros((nr, nc, 3)); NN = np.zeros_like(G)
    for j, v in enumerate(rows):
        for i, o in enumerate(np.linspace(span, -span, nc)):
            u = T.u_at_offset(v, o) if abs(o) > 0.01 else 0.5
            p, n, _, _ = surf_frame(T, u, v)
            w = abs(o) / span
            G[j, i] = p + n * (0.52 - 0.3 * ss(0.85, 1.0, w))
            NN[j, i] = n
    UV = np.zeros(G.shape[:2] + (2,))
    UV[..., 0] = rx(R_EXTRA, np.linspace(0, 1, nc)[None])
    UV[..., 1] = ry(R_EXTRA, 0.1 + 0.8 * (1 - np.linspace(0, 1, nr))[:, None])
    t = Mesh(); t.add_grid(G, UV, 9, normals=NN)
    Vt, _, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]]).sum(0)
    fl = np.dot(fn, NN.reshape(-1, 3).mean(0)) < 0
    M.add_grid(G, UV, 9, flip=fl, normals=NN)
    # bordas de cima e de baixo (descem até o cabedal)
    for j, sgn in ((0, -1), (nr - 1, 1)):
        top = G[j]; base = top - NN[j] * 0.36
        dvv = (G[min(j + 1, nr - 1)] - G[max(j - 1, 0)]); dvv /= np.linalg.norm(dvv, axis=1, keepdims=True)
        E = np.stack([top, base]) if sgn > 0 else np.stack([base, top])
        UVe = np.zeros(E.shape[:2] + (2,))
        UVe[..., 0] = rx(R_EXTRA, np.linspace(0, 1, nc)[None])
        UVe[..., 1] = ry(R_EXTRA, np.array([0.02, 0.08])[:, None] if sgn < 0 else np.array([0.92, 0.98])[:, None])
        Ne = np.tile((dvv * sgn)[None], (2, 1, 1))
        t = Mesh(); t.add_grid(E, UVe, 9, normals=Ne)
        Vt, _, _, Ft, _ = t.arrays()
        fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]]).sum(0)
        M.add_grid(E, UVe, 9, flip=np.dot(fn, Ne.reshape(-1, 3).mean(0)) < 0, normals=Ne)
    T.strap = G


# ======================= direções do relevo (tangentes) =======================
def tangents(P, N, UV, F):
    """tangente (para +x da textura) e sinal da bitangente (para cima na textura = -y), por vértice"""
    t1 = np.zeros_like(P); t2 = np.zeros_like(P)
    v0, v1, v2 = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]
    w0, w1, w2 = UV[F[:, 0]], UV[F[:, 1]], UV[F[:, 2]]
    e1, e2 = v1 - v0, v2 - v0
    d1, d2 = w1 - w0, w2 - w0
    r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(r) < 1e-12, 1e-12, r)
    sdir = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / r[:, None]
    tdir = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / r[:, None]
    for k in range(3):
        np.add.at(t1, F[:, k], sdir); np.add.at(t2, F[:, k], tdir)
    Tt = t1 - N * (N * t1).sum(1, keepdims=True)
    # canto sem direção na textura (ponta do cadarço): qualquer direção do plano (tangente nula vira NaN no shader)
    nula = np.linalg.norm(Tt, axis=1) < 1e-6
    if nula.any():
        alt = np.where(np.abs(N[nula, 2:3]) < 0.9, np.array([[0, 0, 1.0]]), np.array([[1.0, 0, 0]]))
        Tt[nula] = np.cross(N[nula], alt)
    Tt /= np.linalg.norm(Tt, axis=1, keepdims=True) + 1e-12
    up = -t2
    s = np.sign((np.cross(N, Tt) * up).sum(1))
    s[s == 0] = 1
    return Tt, s


def sdf_grid(T, step=0.5):
    """distância (cm, negativa dentro) até o cabedal numa grade do quadro do pé: esconde a pele de dentro do tênis.
    Fatias em Z: em cada coluna u acha onde o cabedal cruza a altura; abaixo do cabedal vale o contorno de baixo
    (sola); acima do colarinho fica fora"""
    xs = np.arange(-8.0, 10.01, step); ys = np.arange(-10.5, 25.01, step); zs = np.arange(-1.0, 24.01, step)
    us = np.linspace(0, 1, 241)[:-1]; vs = np.linspace(0, 1, 121)
    G = np.stack([T.loop_at(v, us) for v in vs])
    gx, gy = np.meshgrid(xs, ys)
    q = np.stack([gx.ravel(), gy.ravel()], 1)
    out = np.full((len(zs), len(ys), len(xs)), 9.0)
    zmax = G[-1, :, 2].max()
    for k, zc in enumerate(zs):
        if zc < -0.5 or zc > zmax - 0.2:
            continue
        poly = np.zeros((len(us), 2))
        for i in range(len(us)):
            zcol = G[:, i, 2]
            if zc <= zcol[0]:
                poly[i] = G[0, i, :2]
            elif zc >= zcol[-1]:
                poly[i] = G[-1, i, :2]       # acima da borda do colarinho (cano baixo): a meia cobre
            else:
                j = min(int(np.searchsorted(zcol, zc)), len(zcol) - 1)
                f = (zc - zcol[j - 1]) / max(zcol[j] - zcol[j - 1], 1e-9)
                poly[i] = G[j - 1, i, :2] * (1 - f) + G[j, i, :2] * f
        A = poly; B = np.roll(poly, -1, 0)
        dmin = np.full(len(q), 1e9); ins = np.zeros(len(q), bool)
        for i in range(len(A)):
            a, b = A[i], B[i]; ab = b - a
            tt = np.clip(((q - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
            dmin = np.minimum(dmin, np.linalg.norm(q - (a + tt[:, None] * ab), axis=1))
            cond = (a[1] > q[:, 1]) != (b[1] > q[:, 1])
            xint = a[0] + (q[:, 1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1] + 1e-12)
            ins ^= cond & (q[:, 0] < xint)
        out[k] = np.where(ins, -dmin, dmin).reshape(gx.shape)
    return {"min": [float(xs[0]), float(ys[0]), float(zs[0])], "step": step,
            "dims": [len(xs), len(ys), len(zs)], "data": np.round(out, 2).ravel().tolist()}


def write_base(T, path):
    M = build(T)
    P, N, UV, F, part = M.arrays()
    Tt, S = tangents(P, N, UV, F)
    base = {"pos": np.round(P, 4).ravel().tolist(), "nrm": np.round(N, 4).ravel().tolist(),
            "uv": np.round(UV / TEX, 5).ravel().tolist(), "tan": np.round(np.c_[Tt, S], 4).ravel().tolist(),
            "idx": F.ravel().tolist(), "part": part.tolist(), "sdf": sdf_grid(T),
            "meia_uv": [R_EXTRA[0] / TEX, R_EXTRA[1] / TEX, R_EXTRA[2] / TEX, R_EXTRA[3] / TEX, PAD / TEX, MEIA_U,
                        MEIA_Z0, MEIA_Z1, MEIA_FORRO[0], MEIA_FORRO[1]],
            "meia_c": [0.2, -0.7]}
    json.dump(base, open(path, 'w'))
    print(T.nome, 'vértices', len(P), 'triângulos', len(F))
    return M



# ======================= texturas =======================
# Cada região da folha é pintada a partir da forma 3D (a mesma conta da malha): biqueira, palmilhas dos ilhoses,
# contraforte, costuras, furinhos e respingos caem no lugar certo. Relevo: alturas em cm convertidas com o tamanho
# real do texel (verde = para cima na textura, vermelho = +u).
AA = 0.05          # largura do antisserrilhado das bordas (cm)


def rgb(*c):
    return np.array(c, float) / 255.0


_MUL = [np.uint64(0x9E3779B1), np.uint64(0x85EBCA77), np.uint64(0xC2B2AE3D)]


def _hash(ix, iy, iz, seed):
    m = np.uint64(0xFFFFFFFF)
    h = np.full(np.shape(ix), (seed * 2654435761 + 12345) & 0xFFFFFFFF, dtype=np.uint64)
    for k, v in enumerate((ix, iy, iz)):
        v = np.asarray(v).astype(np.int64).astype(np.uint64)
        h = (h ^ ((v * _MUL[k]) & m)) & m
        h = (h * np.uint64(0x27D4EB2F)) & m
        h = h ^ (h >> np.uint64(15))
    return (h & np.uint64(0xFFFFFF)).astype(np.float64) / float(0xFFFFFF)


def vnoise3(P, freq, seed):
    Q = P * freq
    i = np.floor(Q)
    f = Q - i
    u = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = ((u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) *
                     (u[..., 2] if dz else 1 - u[..., 2]))
                out = out + w * _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out


def fbm3(P, freq, octaves, seed):
    tot, amp, s = 0.0, 1.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise3(P, freq * (2.03 ** o), seed + 17 * o)
        s += amp
        amp *= 0.5
    return tot / s


def fbm2(a, b, freq, octaves, seed):
    return fbm3(np.stack([a, b, np.zeros_like(a)], -1), freq, octaves, seed)


def box_blur(h, r):
    p = np.pad(h, r + 1, mode='edge')
    c = p.cumsum(0).cumsum(1)
    k = 2 * r + 1
    s = c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]
    return s[:h.shape[0], :h.shape[1]] / (k * k)


def inside(d, aa=AA):
    """máscara 0..1 de uma distância com sinal (negativa dentro)"""
    return np.clip(0.5 - d / aa, 0.0, 1.0)


def stitch(d, along, at, period=0.32, duty=0.62, width=0.07):
    """pontos de costura a 'at' cm para dentro de uma borda (d negativa dentro); along = posição ao longo da borda"""
    across = 1.0 - ss(width * 0.45, width, np.abs(d + at))
    ph = np.mod(along / period, 1.0)
    dash = ss(0.0, 0.1, ph) * (1.0 - ss(duty - 0.1, duty, ph))
    return across * dash


# luz do lendário (cor "neon", assets/outfit/tenis_neon.gdshader): R da folha _orm = o que acende; B = posição ao longo
# do pé (do calcanhar à ponta) para a fase da luz: até FASE_LINHA nas linhas, de FASE_SOLA a 1 na faixa da sola (onda)
HALO = 0.3                      # força do halo em volta dos tubos (o núcleo vale 1)
FASE_LINHA, FASE_SOLA = 0.45, 0.55
Y_FASE = (-8.7, 22.3)           # Y (cm) do calcanhar e da ponta da sola (0 e 1 da fase)


def neon(d, w=0.15, halo=0.5):
    """tubo de neon numa borda (d = distância com sinal até ela, cm): núcleo de meia largura w e o halo que acende o
    couro em volta até w + halo cm. Devolve (núcleo, halo), 0..1"""
    ad = np.abs(d)
    return 1 - ss(w * 0.55, w, ad), (1 - ss(w * 0.5, w + halo, ad)) ** 2


def fase(Y, sola=False):
    """B da folha _orm: posição ao longo do pé (0 = calcanhar, 1 = ponta) codificada para o shader"""
    f = np.clip((np.asarray(Y, float) - Y_FASE[0]) / (Y_FASE[1] - Y_FASE[0]), 0.0, 1.0)
    return FASE_SOLA + (1 - FASE_SOLA) * f if sola else FASE_LINHA * f


def to_normal(h, sx, sy, wrap_x=False):
    """alturas (cm) -> normais no espaço da textura; sx, sy = cm por pixel; y da imagem para baixo, verde = para cima"""
    if wrap_x:
        hl, hr = np.roll(h, 1, 1), np.roll(h, -1, 1)
    else:
        p = np.pad(h, ((0, 0), (1, 1)), mode='edge')
        hl, hr = p[:, :-2], p[:, 2:]
    p = np.pad(h, ((1, 1), (0, 0)), mode='edge')
    hu, hd = p[:-2], p[2:]
    gx = (hr - hl) / (2 * np.maximum(sx, 1e-3))
    gup = (hu - hd) / (2 * np.maximum(sy, 1e-3))
    n = np.stack([-gx, -gup, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def region_f(region):
    x0, y0, w, h = region
    fx = (np.arange(w) + 0.5 - PAD) / (w - 2 * PAD)
    fy = (np.arange(h) + 0.5 - PAD) / (h - 2 * PAD)
    return fx, fy


def smin(a, b, k=0.35):
    hh = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - hh) + a * hh - k * hh * (1 - hh)


def mix(a, b, m):
    """a -> b pela máscara m (cores (..., 3) ou escalares)"""
    m = np.asarray(m, float)
    if np.ndim(a) == m.ndim + 1 or np.ndim(b) == m.ndim + 1:
        m = m[..., None]
    return a * (1 - m) + b * m


# ---------- cores ----------
# cada cor: paleta + escolhas de desenho (furinhos na biqueira, sela do lado, respingos, painéis em blocos, luz)
CORES = {
    "branco": dict(
        BASE=(222, 220, 213), CAP=(229, 227, 221), OLHAL=(232, 230, 224), CALC=(229, 227, 221), DEBRUM=(234, 232, 226),
        QUARTO=(230, 228, 222), FAIXA=(227, 225, 219),
        LING=(234, 232, 226), LINHA=(222, 212, 186), COLAR=(236, 234, 229), FORRO=(214, 196, 160), ETIQ=(172, 110, 48),
        SOLA=(186, 120, 52), SOLA2=(160, 98, 38), FUNDO=(150, 92, 36), CAD=(240, 238, 232), CAD2=(240, 238, 232),
        ILHOS=(236, 234, 229), ALCA=(172, 110, 48), MEIA=(236, 236, 233), MEIA2=(214, 214, 210), MEIA_IN=(66, 66, 64),
        rough_couro=0.5, furos=True, sela=False, respingo=False, emis=False, metal_ilhos=0.0, sujo=0.25),
    "grafite": dict(
        BASE=(26, 26, 28), CAP=(30, 30, 32), OLHAL=(22, 22, 24), CALC=(30, 30, 33), DEBRUM=(20, 20, 22),
        QUARTO=(33, 33, 36), FAIXA=(30, 30, 33),
        LING=(28, 28, 30), LINHA=(70, 70, 74), COLAR=(24, 24, 26), FORRO=(36, 36, 40), ETIQ=(255, 40, 160),
        SOLA=(238, 238, 234), SOLA2=(226, 226, 222), FUNDO=(216, 216, 212), CAD=(255, 40, 160), CAD2=(60, 240, 90),
        ILHOS=(30, 30, 32), ALCA=(60, 240, 90), MEIA=(24, 24, 26), MEIA2=(40, 40, 44), MEIA_IN=(13, 13, 14),
        rough_couro=0.55, furos=False, sela=False, respingo=True, emis=False, metal_ilhos=0.0, sujo=0.1,
        multicor=True),
    "rubro": dict(
        BASE=(168, 20, 28), CAP=(236, 234, 230), OLHAL=(236, 234, 230), CALC=(22, 22, 24), DEBRUM=(22, 22, 24),
        LING=(168, 20, 28), LINHA=(226, 222, 212), COLAR=(22, 22, 24), FORRO=(30, 30, 34), ETIQ=(236, 234, 230),
        SOLA=(238, 236, 232), SOLA2=(30, 30, 32), FUNDO=(26, 26, 28), CAD=(22, 22, 24), CAD2=(22, 22, 24),
        ILHOS=(200, 200, 204), ALCA=(168, 20, 28), TIRA=(22, 22, 24), CANO=(22, 22, 24),
        rough_couro=0.42, furos=False, sela=False, respingo=False, emis=False, metal_ilhos=0.6, sujo=0.12,
        blocos=True),
    "neon": dict(
        BASE=(20, 20, 22), CAP=(24, 24, 26), OLHAL=(17, 17, 19), CALC=(24, 24, 26), DEBRUM=(15, 15, 17),
        LING=(22, 22, 24), LINHA=(44, 44, 48), COLAR=(18, 18, 20), FORRO=(26, 26, 30), ETIQ=(34, 14, 28),
        SOLA=(26, 26, 28), SOLA2=(22, 22, 24), FUNDO=(16, 16, 18), CAD=(22, 22, 24), CAD2=(22, 22, 24),
        ILHOS=(255, 200, 238), ALCA=(24, 24, 26), TIRA=(20, 20, 22), CANO=(22, 22, 24), LUZ=(120, 10, 70),
        LUZ2=(8, 96, 120),
        rough_couro=0.82, furos=False, sela=False, respingo=False, emis=True, metal_ilhos=0.0, sujo=0.0,
        blocos=True),
}
CORES_DA_FORMA = {"baixo": ["branco", "grafite"], "alto": ["rubro", "neon"]}
NEON = [rgb(255, 40, 160), rgb(70, 245, 90), rgb(250, 236, 40), rgb(40, 225, 255)]


class Pintor:
    def __init__(self, T, nome):
        self.T = T
        self.nome = nome
        self.C = {k: (rgb(*v) if isinstance(v, tuple) else v) for k, v in CORES[nome].items()}
        self.EMIS = {}
        self.FASE = {}          # B da folha _orm (cor "neon"): fase da luz por região
        self._drops = None

    # ---------- respingos de tinta (grafite): gotas no espaço 3D, contínuas entre as regiões da folha ----------
    def drops(self):
        if self._drops is None:
            rng = np.random.default_rng(7)
            T = self.T
            G, _, _ = T.upper_grid(40, 96)
            pts = G[:, :-1].reshape(-1, 3)
            out = []
            # gotas grandes com respingos em volta, médias e muitas pequenas
            for n, r0, r1, sat in ((14, 0.5, 0.95, 8), (46, 0.2, 0.42, 4), (320, 0.04, 0.13, 0)):
                for _ in range(n):
                    c = pts[rng.integers(len(pts))] + rng.normal(0, 0.3, 3)
                    r = rng.uniform(r0, r1)
                    col = rng.integers(4)
                    d = rng.normal(0, 1, 3); d /= np.linalg.norm(d)
                    el = rng.uniform(1.0, 2.6) if r > 0.3 else rng.uniform(1.0, 1.6)
                    out.append((c, r, col, d, el))
                    for _k in range(sat):
                        cc = c + d * rng.uniform(0.6, 2.4) * r * el + rng.normal(0, 0.5 * r, 3)
                        out.append((cc, r * rng.uniform(0.1, 0.3), col, d, 1.0))
            self._drops = out
        return self._drops

    def splat(self, P):
        """máscara (0..1) e cor dos respingos nos pontos P (..., 3)"""
        shp = P.shape[:-1]
        Pf = P.reshape(-1, 3)
        m = np.zeros(len(Pf)); col = np.zeros((len(Pf), 3)); hgt = np.zeros(len(Pf))
        edge = fbm3(Pf, 3.2, 2, 91) - 0.5
        for (c, r, ci, d, el) in self.drops():
            q = Pf - c
            near = np.abs(q).max(1) < r * el * 1.6 + 0.3
            if not near.any():
                continue
            qq = q[near]
            along = qq @ d
            dist = np.sqrt(np.maximum((qq * qq).sum(1) - along ** 2, 0) + (along / el) ** 2)
            dd = dist - r * (1 + 0.35 * edge[near])
            mm = inside(dd, 0.025)
            upd = mm > m[near]
            idx = np.nonzero(near)[0][upd]
            m[idx] = mm[upd]
            col[idx] = NEON[ci]
            hgt[idx] = np.maximum(hgt[idx], 0.012 * ss(0.0, 0.08, -dd[upd]))
        return m.reshape(shp), col.reshape(shp + (3,)), hgt.reshape(shp)

    # ---------- cabedal ----------
    def upper_coords(self):
        T = self.T
        x0, y0, w, h = R_UP
        fx, fy = region_f(R_UP)
        u = np.mod(fx, 1.0)
        vs = np.clip(1.0 - fy, 0.0, 1.0)
        P = np.stack([T.loop_at(v, u) for v in vs])
        X, Y, Z = P[..., 0], P[..., 1], P[..., 2]
        s = np.zeros((h, w)); Lh = np.zeros(h); Stot = np.zeros(h)
        lat_half = u <= 0.5
        for j, v in enumerate(vs):
            lat, med = T.loop_dense(v)
            L1, L2 = _arc(lat)[-1], _arc(med)[-1]
            xa = np.where(lat_half, u_to_arc(u * 2), u_to_arc((1 - u) * 2))
            s[j] = np.where(lat_half, xa * L1, L1 + (1 - xa) * L2)
            Lh[j] = L1; Stot[j] = L1 + L2
        dv = np.linalg.norm(P[:-1] - P[1:], axis=-1)
        t = np.zeros((h, w))
        t[:-1] = np.cumsum(dv[::-1], 0)[::-1]
        sx = np.linalg.norm(np.roll(P, -1, 1) - np.roll(P, 1, 1), axis=-1) / 2
        pp = np.pad(P, ((1, 1), (0, 0), (0, 0)), mode='edge')
        sy = np.linalg.norm(pp[:-2] - pp[2:], axis=-1) / 2
        lf = Lh[:, None] - s
        lb = np.where(s < Stot[:, None] / 2, s, s - Stot[:, None])
        # comprimento a partir do meio de trás, negativo do lado de dentro (troca de lado no meio da frente): o passo das
        # costuras de trás. Com s, do lado de dentro o tracejado vira hachura fina (s muda de uma fileira para a outra
        # junto com o comprimento do laço) e aparece como uma linha cinza contínua cruzando o calcanhar
        sb = np.where(lat_half[None, :], s, s - Stot[:, None])
        return dict(P=P, X=X, Y=Y, Z=Z, s=s, t=t, td=t[0][None, :] - t, lf=lf, lb=lb, sb=sb, sx=sx, sy=sy, u=u,
                    vs=vs, hz=Z - T.sole_top(Y), dXf=X - pchip(FY_, XC_, Y))

    def paint_upper(self):
        T, C = self.T, self.C
        k = self.upper_coords()
        self.k_up = k
        P, X, Y, Z, s, t, td, lf, lb, sb, hz, dXf = (k[n] for n in ('P', 'X', 'Y', 'Z', 's', 't', 'td', 'lf', 'lb', 'sb',
                                                                   'hz', 'dXf'))
        vs, u = k['vs'], k['u']
        h, w = Y.shape
        # ---------- garganta: palmilhas dos ilhoses e a lingueta que aparece entre elas ----------
        E = T.eyelets()
        v_th = E[0][0] - 0.035
        jth = int(np.argmin(np.abs(vs - v_th)))
        ifr = int(np.argmin(np.abs(u - 0.5)))
        t_th = t[jth, ifr]
        r_th = np.where(t >= t_th, np.abs(lf), np.sqrt(lf ** 2 + ((t_th - t) * 1.25) ** 2))
        r_gap = np.where(t >= t_th, np.abs(lf), np.sqrt(lf ** 2 + ((t_th - t) * 2.2) ** 2))
        larg = T.GAP + 2.3
        d_olhal = np.maximum(r_th - larg, -(r_gap - T.GAP))
        d_ling = r_gap - T.GAP
        # ---------- peças ----------
        d_cap = (16.5 - 0.075 * dXf ** 2) - Y                       # biqueira (furada no branco)
        d_calc = hz - (5.0 - 0.07 * lb ** 2) if not T.CANO else hz - (6.2 - 0.05 * lb ** 2)   # contraforte
        d_bind = td - 0.42                                           # debrum do colarinho
        d_mud = hz - 1.25                                            # faixa de baixo (cano alto: em blocos)
        # sela: faixa do meio do pé que desce das palmilhas até a sola (um pouco inclinada para trás)
        ys = 8.4 - 0.55 * hz
        d_sela = np.abs(Y - ys) - 1.45
        d_sela = np.maximum(d_sela, -(r_th - larg + 0.05))
        m_cap, m_calc, m_bind, m_olhal, m_ling = inside(d_cap), inside(d_calc), inside(d_bind), inside(d_olhal), inside(d_ling)
        m_sela = inside(d_sela) * (1 - m_olhal) if C['sela'] else 0 * Y
        m_mud = inside(d_mud) if C.get('blocos') else 0 * Y
        # cano baixo: painel de trás do lado (da frente inclinada até o contraforte) e faixa de baixo (biqueira a calcanhar)
        quarto = not T.CANO
        if quarto:
            yq = 10.6 - 0.62 * hz + 0.25 * np.sin(hz * 0.9)
            d_q = np.maximum(Y - yq, 1.35 - td)
            d_q = np.maximum(d_q, -(r_th - larg + 0.02))
            m_q = inside(d_q) * (1 - m_olhal)
            d_f = hz - 1.0
            m_f = inside(d_f) * (1 - m_cap)
        else:
            d_q = d_f = 9 + 0 * Y
            m_q = m_f = 0 * Y
        # cano alto: painel de cima do cano (acima do tornozelo) de outra cor
        if T.CANO:
            d_cano = (10.2 + 0.14 * np.abs(lb)) - Z                  # borda de baixo reta, subindo para a frente
            d_cano = np.maximum(d_cano, -(r_th - larg - 0.3))
            m_cano = inside(d_cano)
        else:
            d_cano = 9 + 0 * Y
            m_cano = 0 * Y
        # ---------- relevo (cm) ----------
        grain = fbm3(P, 5.0, 3, 23)
        soft = fbm3(P, 0.5, 3, 11)
        H = 0.005 * grain + 0.02 * soft

        def lift(d):
            return ss(0.0, 0.09, -d)
        over = np.maximum.reduce([lift(d_cap), lift(d_calc), lift(d_olhal)])
        if C['sela']:
            over = np.maximum(over, lift(d_sela) * (1 - m_olhal))
        if C.get('blocos'):
            over = np.maximum(over, lift(smin(d_mud, d_cap)))
        if T.CANO:
            over = np.maximum(over, lift(d_cano))
        if quarto:
            over = np.maximum(over, np.maximum(lift(d_q) * (1 - m_olhal), lift(d_f)))
        H += 0.045 * over + 0.025 * lift(d_bind)
        # lingueta mais funda entre as palmilhas + acolchoado
        H -= 0.06 * m_ling
        # vincos de dobra na gáspea, atrás da biqueira
        cre = np.zeros((h, w))
        for i, yk in enumerate([14.7, 15.45]):
            wav = Y - yk - 0.35 * np.sin(X * 0.8 + i * 1.7) - 0.2 * (fbm3(P, 0.8, 2, 51 + i) - 0.5)
            cre += np.exp(-(wav / 0.1) ** 2) * (1 - ss(1.5, 3.8, np.abs(dXf))) * ss(2.4, 3.4, hz) * (1 - m_cap) * (1 - inside(d_olhal))
        H -= 0.018 * cre
        # furinhos da biqueira (fileiras em quincôncio)
        if C['furos']:
            a = s / 0.42; b = t / 0.36
            bb = np.round(b)
            aa = np.round(a - 0.5 * (np.mod(bb, 2))) + 0.5 * np.mod(bb, 2)
            dh = np.sqrt(((a - aa) * 0.42) ** 2 + ((b - bb) * 0.36) ** 2) - 0.062
            zona = inside(d_cap + 0.55, 0.05) * ss(0.9, 1.25, hz) * (1 - m_ling)
            m_furo = inside(dh, 0.03) * zona
            H -= 0.03 * m_furo
        else:
            m_furo = 0 * Y
        # costuras duplas nas bordas das peças
        st = (stitch(d_cap, s, 0.14) + stitch(d_cap, s, 0.3)) * ss(0.4, 0.7, hz)
        st += (stitch(d_calc, sb, 0.14) + stitch(d_calc, sb, 0.3)) * (1 - m_bind)
        st += (stitch(d_olhal, t + np.abs(lf) * 0.8, 0.14) + stitch(d_olhal, t + np.abs(lf) * 0.8, 0.3)) * (1 - m_bind)
        st += stitch(d_bind, sb, 0.17)
        if C['sela']:
            st += (stitch(d_sela, t, 0.14) + stitch(d_sela, t, 0.3)) * (1 - m_olhal) * ss(0.3, 0.6, hz)
        if C.get('blocos'):
            dm = smin(d_mud, d_cap)
            st += (stitch(dm, sb, 0.14) + stitch(dm, sb, 0.3)) * ss(0.3, 0.6, hz) * (1 - m_cap)
        if T.CANO:
            st += (stitch(d_cano, sb, 0.14) + stitch(d_cano, sb, 0.3)) * (1 - m_olhal) * (1 - m_bind)
        if quarto:
            sq = t + np.abs(sb)
            st += (stitch(d_q, sq, 0.14) + stitch(d_q, sq, 0.3)) * (1 - m_olhal) * (1 - m_calc) * ss(0.6, 0.9, hz)
            st += stitch(d_f, sb, 0.16) * (1 - m_cap) * (1 - m_calc)
        st = np.clip(st, 0, 1) * (1 - m_ling)
        H += 0.014 * st
        # ilhoses: furo escuro e sombra de assento
        ao = np.ones((h, w)); m_hole = np.zeros((h, w))
        for (v, ul, um) in E:
            for ue in (ul, um):
                e = T.loop_at(v, [ue])[0]
                r = np.linalg.norm(P - e, axis=-1)
                ao *= 1 - 0.25 * (1 - ss(0.26, 0.42, r))
                m_hole = np.maximum(m_hole, inside(r - 0.13, 0.03))
        # sombra do cadarço na lingueta e nas palmilhas
        lace_sh = np.zeros((h, w))
        if hasattr(T, 'lace_paths'):
            zona = (np.abs(lf) < 4.5) & (t > t_th - 2.5)
            Pz = P[zona]
            dmin = np.full(len(Pz), 9.0)
            for path in T.lace_paths:
                for a3, b3 in zip(path[:-1], path[1:]):
                    ab = b3 - a3
                    tt = np.clip(((Pz - a3) @ ab) / (ab @ ab), 0, 1)
                    dmin = np.minimum(dmin, np.linalg.norm(Pz - (a3 + tt[:, None] * ab), axis=1))
            sh = np.zeros((h, w)); sh[zona] = np.exp(-((dmin - 0.15) / 0.3).clip(0) ** 2)
            lace_sh = sh
        # ---------- cor ----------
        mott = fbm3(P, 1.1, 3, 5)
        col = C['BASE'][None, None] * (0.95 + 0.06 * grain + 0.06 * (mott - 0.5))[..., None]
        if T.CANO:
            col = mix(col, C['CANO'][None, None] * (0.95 + 0.06 * grain)[..., None], m_cano)
        col = mix(col, C['CAP'][None, None] * (0.95 + 0.06 * grain)[..., None], m_cap)
        if C.get('blocos'):
            col = mix(col, C['CAP'][None, None] * (0.95 + 0.06 * grain)[..., None], m_mud)
        if C['sela']:
            col = mix(col, C['OLHAL'][None, None] * (0.95 + 0.06 * grain)[..., None], m_sela)
        if quarto:
            col = mix(col, C['QUARTO'][None, None] * (0.95 + 0.06 * grain)[..., None], m_q)
            col = mix(col, C['FAIXA'][None, None] * (0.95 + 0.06 * grain)[..., None], m_f)
        col = mix(col, C['CALC'][None, None] * (0.95 + 0.06 * grain)[..., None], m_calc)
        col = mix(col, C['OLHAL'][None, None] * (0.95 + 0.06 * grain)[..., None], m_olhal)
        ling = C['LING'][None, None] * (0.9 + 0.08 * fbm3(P, 6.0, 2, 37))[..., None]
        col = mix(col, ling, m_ling)
        col = mix(col, C['DEBRUM'][None, None] * (0.96 + 0.05 * grain)[..., None], m_bind)
        # sombra fina das peças de cima sobre as de baixo
        sh = np.zeros((h, w))
        for d, m in ((d_cap, 1), (d_calc, 1), (d_olhal, 1), (d_bind, 1)):
            sh = np.maximum(sh, (1 - ss(0.0, 0.14, d)) * ss(-0.02, 0.0, d))
        if C['sela']:
            sh = np.maximum(sh, (1 - ss(0.0, 0.14, d_sela)) * ss(-0.02, 0.0, d_sela) * (1 - m_olhal))
        if quarto:
            for d in (d_q, d_f):
                sh = np.maximum(sh, (1 - ss(0.0, 0.14, d)) * ss(-0.02, 0.0, d) * (1 - m_olhal) * (1 - m_calc) * (1 - m_cap))
        col *= (1 - 0.3 * sh - 0.12 * cre)[..., None]
        col *= (1 - 0.42 * m_furo)[..., None]
        col = mix(col, C['LINHA'][None, None], st * 0.92)
        col *= ao[..., None]
        col *= (1 - 0.3 * lace_sh)[..., None]
        col = mix(col, rgb(18, 16, 14)[None, None], m_hole * 0.85)
        # sujeira leve perto da sola
        if C['sujo'] > 0:
            po = (1 - ss(0.1, 1.6, hz)) * (0.4 + 0.6 * fbm3(P, 1.8, 2, 31))
            col = mix(col, rgb(150, 132, 108)[None, None], C['sujo'] * po)
        # ---------- aspereza e metal ----------
        rc = C['rough_couro']
        rough = rc + 0.06 * (grain - 0.5) + 0.0 * Y
        rough = mix(rough, 0.78, m_ling)
        rough = mix(rough, 0.85, st)
        metal = np.zeros((h, w))
        # ---------- respingos (grafite) ----------
        if C['respingo']:
            ms, cs, hs = self.splat(P)
            col = mix(col, cs * (0.92 + 0.08 * grain[..., None]), ms)
            rough = mix(rough, 0.35, ms)
            H += hs
        # ---------- luz (neon): tubos grossos nas bordas das peças, com halo ----------
        # biqueira, faixa de baixo, painel do cano, contraforte e a borda de fora das palmilhas dos ilhoses
        if C['emis']:
            tubos = [(neon(d_cap, 0.16), ss(0.25, 0.5, hz)),
                     (neon(d_calc, 0.16), 1 - m_bind),
                     (neon(r_th - larg, 0.13, 0.4), ss(0.05, 0.35, r_gap - T.GAP) * (1 - m_bind))]
            if C.get('blocos'):
                tubos.append((neon(smin(d_mud, d_cap), 0.16), ss(0.25, 0.5, hz) * (1 - m_cap)))
            if T.CANO:
                tubos.append((neon(d_cano, 0.16), (1 - m_olhal) * (1 - m_bind)))
            nuc = np.maximum.reduce([n * g for (n, _), g in tubos]) * (1 - m_ling)
            hal = np.maximum.reduce([hh * g for (_, hh), g in tubos]) * (1 - m_ling)
            self.EMIS['up'] = np.maximum(nuc, HALO * hal)
            self.FASE['up'] = fase(Y)
            col = mix(col, C['LUZ'][None, None], nuc)
            rough = mix(rough, 0.35, nuc)
        self.m_up = dict(cap=m_cap, olhal=m_olhal, ling=m_ling, calc=m_calc)
        return col, H, rough, metal, k['sx'], k['sy'], True

    # ---------- colarinho acolchoado e forro ----------
    def paint_collar(self):
        T, C = self.T, self.C
        x0, y0, w, h = R_COL
        fx, fy = region_f(R_COL)
        fy = np.clip(fy, 0, 1)
        Cr = T.collar_rings[:, :-1]
        nr = Cr.shape[0]
        # pontos 3D de cada texel: anel interpolado (para os respingos) e comprimentos para as costuras
        us = np.mod(fx, 1.0)
        ncol = Cr.shape[1]
        ci = us * ncol
        i0 = np.floor(ci).astype(int) % ncol; i1 = (i0 + 1) % ncol; fc = (ci - np.floor(ci))[None, :, None]
        ri = fy * (nr - 1)
        j0 = np.clip(np.floor(ri).astype(int), 0, nr - 2); fr = (ri - j0)[:, None, None]
        A = Cr[j0][:, i0] * (1 - fc) + Cr[j0][:, i1] * fc
        B = Cr[j0 + 1][:, i0] * (1 - fc) + Cr[j0 + 1][:, i1] * fc
        P = A * (1 - fr) + B * fr
        sx = np.linalg.norm(np.roll(P, -1, 1) - np.roll(P, 1, 1), axis=-1) / 2
        pp = np.pad(P, ((1, 1), (0, 0), (0, 0)), mode='edge')
        sy = np.maximum(np.linalg.norm(pp[:-2] - pp[2:], axis=-1) / 2, 1e-3)
        seg = np.linalg.norm(np.diff(P, axis=1), axis=-1)
        a = np.concatenate([np.zeros((h, 1)), np.cumsum(seg, 1)], 1)
        prof = CPROF_ALTO if T.CANO else CPROF_BAIXO
        ktop = int(np.argmax(np.array(prof)[:, 1]))
        f_top = (ktop + 0.5) / (nr - 1)
        m_roll = 1 - ss(f_top, f_top + 0.05, fy)[:, None] + 0 * a
        grain = fbm3(P, 8.0, 2, 41)
        tela = np.abs(np.sin(2 * np.pi * a / 0.24) * np.sin(2 * np.pi * (fy[:, None] * 6.0) / 0.24 * 0.1 + 0 * a))
        H = 0.006 * grain * m_roll + 0.01 * tela * (1 - m_roll)
        # costura em cima do rolo, perto da borda do cabedal
        b = fy[:, None] * (nr - 1) + 0 * a
        st = (1 - ss(0.04, 0.08, np.abs(b - 0.55))) * (np.mod(a / 0.32, 1) < 0.6)
        H += 0.012 * st
        col = C['COLAR'][None, None] * (0.94 + 0.08 * grain)[..., None]
        top = ss(f_top - 0.25, f_top - 0.05, fy)[:, None] * (1 - ss(f_top, f_top + 0.05, fy))[:, None]
        col = col * (1 + 0.08 * top[..., None])
        forro = C['FORRO'][None, None] * (0.85 + 0.2 * tela[..., None])
        col = mix(forro, col, m_roll)
        col = mix(col, C['LINHA'][None, None], 0.9 * st)
        rough = 0.55 * m_roll + 0.9 * (1 - m_roll)
        if C['respingo']:
            ms, cs, hs = self.splat(P)
            ms = ms * m_roll
            col = mix(col, cs, ms); H += hs * m_roll
        if C['emis']:
            # filete de luz no alto do rolo (contorna a boca do tênis)
            df = np.abs(fy - f_top * 0.92)[:, None] + 0 * a
            nuc = 1 - ss(0.035, 0.06, df)
            hal = (1 - ss(0.03, 0.16, df)) ** 2
            self.EMIS['col'] = np.maximum(nuc, HALO * hal)
            self.FASE['col'] = fase(P[..., 1])
            col = mix(col, C['LUZ'][None, None], nuc)
        return col, H, rough, np.zeros_like(H), sx, sy, True

    # ---------- sola de copo: borda e lateral ----------
    def paint_lado(self):
        T, C = self.T, self.C
        x0, y0, w, h = R_LADO
        fx, fy = region_f(R_LADO)
        fy = np.clip(fy, 0, 1)
        rings = np.stack(T.sole_rings)      # (nr, ncol, 3)
        nr, ncol = rings.shape[:2]
        us = np.mod(fx, 1.0)
        ci = us * ncol
        i0 = np.floor(ci).astype(int) % ncol; i1 = (i0 + 1) % ncol; fc = (ci - np.floor(ci))[None, :, None]
        ri = np.interp(fy, T.sole_v, np.arange(nr))
        j0 = np.clip(np.floor(ri).astype(int), 0, nr - 2); fr = (ri - j0)[:, None, None]
        A = rings[j0][:, i0] * (1 - fc) + rings[j0][:, i1] * fc
        B = rings[j0 + 1][:, i0] * (1 - fc) + rings[j0 + 1][:, i1] * fc
        P = A * (1 - fr) + B * fr
        sx = np.linalg.norm(np.roll(P, -1, 1) - np.roll(P, 1, 1), axis=-1) / 2
        pp = np.pad(P, ((1, 1), (0, 0), (0, 0)), mode='edge')
        sy = np.maximum(np.linalg.norm(pp[:-2] - pp[2:], axis=-1) / 2, 1e-3)
        seg = np.linalg.norm(np.diff(P, axis=1), axis=-1)
        a = np.concatenate([np.zeros((h, 1)), np.cumsum(seg, 1)], 1)
        zt = T.sole_top(P[..., 1]); zb = T.sole_bot(P[..., 1])
        Z = P[..., 2]
        b = ri[:, None] + 0 * a                              # índice do anel (0..nr-1)
        n1 = fbm3(P, 3.0, 3, 61)
        wall = ss(2.6, 3.0, b) * (1 - ss(K_SOLADO - 0.2, K_SOLADO, b))       # parede lisa do copo
        m_out = ss(K_SOLADO - 0.15, K_SOLADO + 0.15, b)                      # solado (borracha de baixo)
        groove = (1 - ss(0.025, 0.06, np.abs(Z - (zt - 1.3)))) * wall
        st_line = (1 - ss(0.03, 0.06, np.abs(Z - (zt - 0.72)))) * (np.mod(a / 0.38, 1) < 0.58) * wall
        rib = (np.mod(a / 0.55, 1.0) < 0.42) * ss(K_SOLADO + 1.3, K_SOLADO + 1.8, b)
        H = 0.01 * n1 - 0.035 * groove + 0.012 * st_line - 0.05 * rib
        H += 0.004 * fbm3(P, 14.0, 1, 63)
        col = C['SOLA'][None, None] * (0.96 + 0.07 * (n1[..., None] - 0.5))
        col = mix(col, C['SOLA2'][None, None] * (0.95 + 0.08 * n1[..., None]), m_out)
        col *= (1 - 0.28 * groove)[..., None]
        col = mix(col, C['LINHA'][None, None] * 0.95 if not C['respingo'] else rgb(60, 60, 64)[None, None], 0.85 * st_line)
        col *= (1 - 0.25 * rib)[..., None]
        sujo = ss(K_SOLADO - 1.0, K_SOLADO + 2.0, b) * (0.3 + 0.6 * n1) * (0.6 + C['sujo'])
        col = mix(col, rgb(120, 108, 92)[None, None], 0.22 * sujo)
        rough = 0.62 + 0.2 * m_out + 0 * a
        if C['respingo']:
            ms, cs, hs = self.splat(P)
            ms = ms * (1 - ss(K_SOLADO, K_SOLADO + 2, b)) * 0.9
            col = mix(col, cs, ms); H += hs
        if C['emis']:
            # faixa de luz em volta da sola, num canal fundo de 0,4 cm (a onda corre por ela, do calcanhar à ponta)
            nuc, hal = neon(Z - (zt - 1.3), 0.33, 0.35)
            nuc = nuc * wall; hal = hal * wall
            self.EMIS['lado'] = np.maximum(nuc, HALO * hal)
            self.FASE['lado'] = fase(P[..., 1], sola=True)
            col = mix(col, C['LUZ2'][None, None], nuc)
            H -= 0.03 * nuc
            rough = mix(rough, 0.35, nuc)
        return col, H, rough, np.zeros_like(H), sx, sy, True

    # ---------- fundo da sola: espinha de peixe, círculo de giro na planta e no salto ----------
    def paint_fundo(self):
        T, C = self.T, self.C
        x0, y0, w, h = R_FUNDO
        fx, fy = region_f(R_FUNDO)
        Yg = (fx * 31.5 - 9.0)[None, :] + 0 * fy[:, None]
        Xg = (fy * 14.0 - 5.5)[:, None] + 0 * fx[None, :]
        last = T.sole_rings[-1]
        poly = np.stack([last[:, 1], last[:, 0]], 1)
        A = poly; B = np.roll(poly, -1, 0)
        q = np.stack([Yg.ravel(), Xg.ravel()], 1)
        dmin = np.full(len(q), 1e9); ins = np.zeros(len(q), bool)
        for i in range(len(A)):
            a, b = A[i], B[i]
            ab = b - a
            tt = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
            dmin = np.minimum(dmin, np.linalg.norm(q - (a + tt[:, None] * ab), axis=1))
            cond = ((a[0] > q[:, 0]) != (b[0] > q[:, 0]))
            xint = a[1] + (q[:, 0] - a[0]) * (b[1] - a[1]) / (b[0] - a[0] + 1e-12)
            ins ^= cond & (q[:, 1] < xint)
        de = np.where(ins, dmin, -dmin).reshape(Yg.shape)
        xc = pchip(FY_, XC_, Yg)
        ax = Xg - xc
        # espinha de peixe
        hb = np.mod((Yg + np.abs(ax) * 0.9) / 0.62, 1.0)
        herr = (hb < 0.55).astype(float)
        mid = (np.abs(ax) < 0.12).astype(float)
        # círculos de giro (planta e salto)
        def circ(yc_, xc_, r1):
            rr = np.sqrt((Yg - yc_) ** 2 + (Xg - xc_) ** 2)
            ringp = (np.mod(rr / 0.55, 1.0) < 0.5).astype(float)
            return inside(rr - r1, 0.05), ringp
        mc1, rc1 = circ(13.0, 2.2, 2.6)
        mc2, rc2 = circ(-4.5, 0.25, 2.2)
        pat = herr * (1 - mc1) * (1 - mc2) + rc1 * mc1 + rc2 * mc2
        pat = pat * (1 - mid)
        borda = 1 - ss(0.55, 0.7, de)                         # aro liso perto da borda
        alto = np.maximum(pat * ss(0.7, 0.85, de), borda)
        alto = box_blur(alto, 1)
        H = 0.16 * alto
        n1 = fbm2(Yg, Xg, 2.5, 3, 71)
        col = C['FUNDO'][None, None] * (0.88 + 0.15 * n1[..., None])
        gasto = alto * (0.5 + 0.5 * n1) * ss(0.0, 1.0, de)
        col = col * (1 + 0.12 * gasto[..., None])
        sujo = (1 - alto) * (0.3 + 0.5 * n1)
        col = mix(col, rgb(110, 98, 84)[None, None], 0.3 * sujo)
        rough = 0.9 - 0.1 * alto
        sx = 31.5 / (w - 2 * PAD) + 0 * H
        sy = 14.0 / (h - 2 * PAD) + 0 * H
        if C['emis']:
            self.EMIS['fundo'] = 0 * H
        return col, H, rough, np.zeros_like(H), sx, sy, False

    # ---------- cadarço chato ----------
    def paint_cadarco(self):
        C = self.C
        x0, y0, w, h = R_CAD
        fx, fy = region_f(R_CAD)
        a = np.clip(fx, 0, 1)[None, :] + 0 * fy[:, None]
        b = np.mod(fy, 1.0)[:, None] + 0 * fx[None, :]
        L = 60.0 * a                                           # cm aproximados ao longo do cadarço
        tr = 0.5 + 0.25 * (np.cos(2 * np.pi * (L / 0.16 + b * 4)) + np.cos(2 * np.pi * (L / 0.16 - b * 4)))
        H = 0.01 * tr + 0.02 * np.sin(np.pi * np.clip(b * 2, 0, 1)) ** 0.5 * 0
        if C.get('multicor'):
            # cadarço colorido: trechos neon que mudam ao longo do comprimento, com pintinhas
            seg = np.floor(L / 3.2).astype(int)
            idx = np.mod(seg * 7 + 3, 4)
            base = np.stack([NEON[i] for i in range(4)])[idx]
            nxt = np.stack([NEON[i] for i in range(4)])[np.mod(idx + 1, 4)]
            f = ss(0.75, 1.0, np.mod(L / 3.2, 1.0))
            col = mix(base, nxt, f)
            sp = (fbm2(L * 3.0, b * 3.0, 1.0, 2, 77) > 0.68).astype(float)
            col = mix(col, rgb(250, 250, 250)[None, None], 0.6 * sp)
        else:
            col = np.broadcast_to(C['CAD'][None, None], (h, w, 3)).copy()
        col = col * (0.82 + 0.25 * tr[..., None])
        rough = 0.85 + 0 * H
        if C['emis']:
            self.EMIS['cad'] = 0 * H
        return col, H, rough, np.zeros_like(H), 60.0 / w + 0 * H, 0.6 / h + 0 * H, False

    def paint_ilhos(self):
        C = self.C
        x0, y0, w, h = R_MET
        fx, fy = region_f(R_MET)
        b = np.clip(fy, 0, 1)[:, None] + 0 * fx[None, :]
        lip = np.sin(np.pi * np.clip((b - 0.15) / 0.7, 0, 1))
        H = 0.008 * lip
        col = C['ILHOS'][None, None] * (0.85 + 0.25 * lip[..., None])
        rough = 0.35 + 0.3 * (1 - C['metal_ilhos']) + 0 * H
        metal = C['metal_ilhos'] + 0 * H
        if C['emis']:
            self.EMIS['met'] = 1.0 + 0 * H
            self.FASE['met'] = fase(12.0) + 0 * H
            col = C['LUZ'][None, None] * (0.9 + 0.1 * lip[..., None])
        return col, H, rough, metal, 1.7 / w + 0 * H, 0.13 / h + 0 * H, True

    def paint_alca(self):
        C = self.C
        x0, y0, w, h = R_ALCA
        fx, fy = region_f(R_ALCA)
        L = 4.2
        a = np.clip(fx, 0, 1)[None, :] * L + 0 * fy[:, None]
        b = np.mod(fy, 1.0)[:, None] + 0 * fx[None, :]
        # costura em volta da aba (os dois lados do tubo achatado)
        edge = np.minimum(np.abs(b - 0.25), np.abs(b - 0.75))
        side = np.minimum(b, 1 - b)
        # b: volta do tubo achatado (0 e 0,5 = bordas, 0,25 e 0,75 = faces); costura perto das bordas, nas duas faces
        de = np.minimum(np.abs(np.mod(b, 0.5)), np.abs(0.5 - np.mod(b, 0.5)))
        st = (1 - ss(0.02, 0.035, np.abs(de - 0.07))) * (np.mod(a / 0.3, 1) < 0.6) * ss(0.4, 0.8, a) * (1 - ss(L - 0.7, L - 0.4, a))
        n1 = fbm2(a, b * 3, 4.0, 2, 81)
        H = 0.006 * n1 + 0.012 * st
        col = C['ALCA'][None, None] * (0.9 + 0.15 * n1[..., None])
        col = mix(col, C['LINHA'][None, None] if not C.get('multicor') else rgb(240, 240, 240)[None, None], 0.85 * st)
        rough = 0.75 + 0 * H
        if C['emis']:
            dl = np.abs(np.abs(b - 0.5) - 0.18)
            nuc = (1 - ss(0.035, 0.065, dl)) * ss(0.4, 0.8, a)
            self.EMIS['alca'] = np.maximum(nuc, HALO * (1 - ss(0.03, 0.14, dl)) ** 2 * ss(0.4, 0.8, a))
            self.FASE['alca'] = fase(-8.5) + 0 * H
            col = mix(col, C['LUZ'][None, None], nuc)
        return col, H, rough, np.zeros_like(H), L / w + 0 * H, 2.4 / h + 0 * H, False

    def paint_lingueta(self):
        C = self.C
        x0, y0, w, h = R_LING
        fx, fy = region_f(R_LING)
        fx = np.clip(fx, 0, 1); fy = np.clip(fy, 0, 1)
        front = (fx < 0.5)[None, :] + 0 * fy[:, None]
        a = np.where(fx < 0.5, fx * 2, (fx - 0.5) * 2)[None, :] * 4.8 + 0 * fy[:, None]
        b = fy[:, None] * 3.0 + 0 * fx[None, :]
        d = np.minimum(np.minimum(b, a), 4.8 - a) - 0.32
        m_b = inside(d)
        weave = 0.5 + 0.5 * np.sin(2 * np.pi * a / 0.2) * np.sin(2 * np.pi * b / 0.2)
        puff = np.sin(np.pi * np.clip(a / 4.8, 0, 1))
        st = stitch(d, a + b, 0.16)
        # etiqueta (emblema próprio: losango com um ponto) na frente
        ea, eb = a - 2.4, b - 1.15
        d_et = np.maximum(np.abs(ea) - 0.85, np.abs(eb) - 0.42)
        m_et = inside(d_et) * front
        dia = (np.abs(ea) / 0.5 + np.abs(eb) / 0.3) - 1.0
        m_dia = inside(dia * 0.2, 0.02) * m_et * (1 - inside((np.abs(ea) / 0.22 + np.abs(eb) / 0.13 - 1) * 0.1, 0.02))
        H = 0.01 * weave * (1 - m_b) + 0.1 * puff + 0.025 * ss(0.0, 0.08, -d) + 0.012 * st + 0.02 * m_et + 0.01 * m_dia
        col = C['LING'][None, None] * (0.92 + 0.08 * weave[..., None])
        col = mix(col, C['DEBRUM'][None, None], m_b)
        forro = C['FORRO'][None, None] * (0.85 + 0.15 * weave[..., None])
        col = np.where(front[..., None], col, forro)
        col = mix(col, C['ETIQ'][None, None], m_et)
        col = mix(col, C['LING'][None, None] if not C['emis'] else C['LUZ'][None, None], m_dia)
        col = mix(col, C['LINHA'][None, None], 0.9 * st * front)
        rough = 0.8 * (1 - m_b) + 0.55 * m_b
        if C['respingo']:
            # a lingueta pega uns pingos também (posição aproximada: frente do pé)
            P = np.stack([a - 2.4 + 1.2, 6.5 + 0 * a, 10.5 + b * 0.5], -1)
            ms, cs, hs = self.splat(P)
            col = mix(col, cs, ms * front * 0.9)
        if C['emis']:
            self.EMIS['ling'] = m_dia * front
            self.FASE['ling'] = fase(8.0) + 0 * H
        return col, H, rough, np.zeros_like(H), 4.8 / (w / 2) + 0 * H, 3.0 / h + 0 * H, False

    def paint_extra(self):
        if self.T.CANO:
            return self.paint_tira()
        return self.paint_meia()

    def paint_meia(self):
        """meia de malha: punho canelado em cima; u = volta da perna (período 1: a emenda de trás não aparece)"""
        C = self.C
        x0, y0, w, h = R_EXTRA
        fx, fy = region_f(R_EXTRA)
        u = (fx * MEIA_U)[None, :] + 0 * fy[:, None]
        z = MEIA_Z1 - fy[:, None] * (MEIA_Z1 - MEIA_Z0) + 0 * fx[None, :]
        volta = 24.0                                          # cm em volta da perna
        cuff = ss(MEIA_TOPO - 2.4, MEIA_TOPO - 2.2, z)
        rib = 0.5 + 0.5 * np.cos(2 * np.pi * u * 40)
        ang = 2 * np.pi * u
        P3 = np.stack([np.cos(ang) * 4.0, np.sin(ang) * 4.0, z], -1)    # malha contínua na volta (ruído no cilindro)
        knit = fbm3(P3, 4.0, 2, 101)
        H = 0.025 * rib * cuff + 0.01 * knit * (1 - cuff)
        H += 0.02 * ss(MEIA_TOPO - 0.3, MEIA_TOPO - 0.05, z)
        col = C['MEIA'][None, None] * (0.9 + 0.1 * (rib * cuff + knit * (1 - cuff)))[..., None]
        col = mix(col, C['MEIA2'][None, None], 0.6 * (1 - ss(MEIA_TOPO - 2.6, MEIA_TOPO - 2.4, z)) * ss(MEIA_TOPO - 2.9, MEIA_TOPO - 2.7, z))
        col *= (1 - 0.3 * (1 - ss(6.0, 9.0, z)))[..., None]
        # forro (parede de dentro): escuro, mais ainda no fundo (embaixo da faixa = fundo da meia, em cima = boca)
        f0, f1 = MEIA_FORRO
        m_forro = 1 - ss(f1 - 0.04, f1 + 0.04, z)
        fundo = np.clip((z - f0) / (f1 - f0), 0, 1)
        forro = C['MEIA_IN'][None, None] * (0.45 + 0.55 * fundo + 0.12 * (knit - 0.5))[..., None]
        col = mix(col, forro, m_forro)
        H = H * (1 - m_forro) + 0.004 * knit * m_forro
        rough = 0.95 + 0 * H
        sx = volta * MEIA_U / (w - 2 * PAD) + 0 * H
        sy = (MEIA_Z1 - MEIA_Z0) / (h - 2 * PAD) + 0 * H
        return col, H, rough, np.zeros_like(H), sx, sy, False

    def paint_tira(self):
        """tira do tornozelo (velcro por baixo, couro por cima com costura e borda)"""
        T, C = self.T, self.C
        x0, y0, w, h = R_EXTRA
        fx, fy = region_f(R_EXTRA)
        L = 2 * T.STRAP_SPAN
        a = np.clip(fx, 0, 1)[None, :] * L + 0 * fy[:, None]
        b = np.clip(fy, 0, 1)[:, None] * 3.6 + 0 * fx[None, :]
        top = (fy > 0.1)[:, None] & (fy < 0.9)[:, None]
        d = np.minimum(np.minimum(b - 0.36, 3.24 - b), np.minimum(a, L - a)) - 0.3
        n1 = fbm2(a, b, 7.0, 2, 93)
        st = stitch(d, a + b, 0.0)
        # emblema próprio no meio da tira: anel com um ponto no meio
        ea, eb = a - L / 2, b - 1.8
        rr = np.sqrt(ea ** 2 + eb ** 2)
        bars = np.maximum(inside(np.abs(rr - 0.62) - 0.1, 0.03), inside(rr - 0.2, 0.03))
        H = 0.006 * n1 + 0.03 * ss(0.0, 0.1, d + 0.3) + 0.012 * st + 0.015 * bars
        col = C['TIRA'][None, None] * (0.92 + 0.1 * n1[..., None])
        col = mix(col, C['LINHA'][None, None] if not C['emis'] else C['TIRA'][None, None] * 1.6, 0.85 * st)
        emb = C['ETIQ'] if not C['emis'] else C['LUZ']
        col = mix(col, emb[None, None], bars)
        rough = C['rough_couro'] + 0 * H
        if C['emis']:
            nuc = np.maximum(1 - ss(0.06, 0.1, np.abs(d + 0.08)), bars)
            nuc = np.maximum(nuc, (1 - top) * 1.0)
            hal = (1 - ss(0.05, 0.3, np.abs(d + 0.08))) ** 2
            self.EMIS['tira'] = np.maximum(nuc, HALO * hal)
            self.FASE['tira'] = fase(4.0) + 0 * H
            col = mix(col, C['LUZ'][None, None], nuc)
        return col, H, rough, np.zeros_like(H), L / w + 0 * H, 3.6 / h + 0 * H, False

    def make(self, out_dir):
        from PIL import Image
        cor = np.zeros((TEX, TEX, 3)); nrm = np.zeros((TEX, TEX, 3)); orm = np.zeros((TEX, TEX, 3))
        nrm[..., 2] = 1.0
        orm[..., 0] = 0.0 if self.C['emis'] else 1.0
        orm[..., 1] = 0.8
        for region, fn, key in [(R_UP, self.paint_upper, 'up'), (R_COL, self.paint_collar, 'col'),
                                (R_LADO, self.paint_lado, 'lado'), (R_FUNDO, self.paint_fundo, 'fundo'),
                                (R_CAD, self.paint_cadarco, 'cad'), (R_MET, self.paint_ilhos, 'met'),
                                (R_ALCA, self.paint_alca, 'alca'), (R_LING, self.paint_lingueta, 'ling'),
                                (R_EXTRA, self.paint_extra, 'tira')]:
            x0, y0, w, h = region
            col, H, rough, metal, sx, sy, wrap = fn()
            cav = np.clip((box_blur(H, 3) - H) / 0.03, 0, 1)
            col = col * (1 - 0.3 * cav[..., None])
            cor[y0:y0 + h, x0:x0 + w] = np.clip(col, 0, 1)
            nrm[y0:y0 + h, x0:x0 + w] = to_normal(H, sx, sy, wrap_x=wrap)
            orm[y0:y0 + h, x0:x0 + w, 1] = np.clip(rough, 0.05, 1)
            orm[y0:y0 + h, x0:x0 + w, 2] = np.clip(metal, 0, 1)
            if self.C['emis']:
                orm[y0:y0 + h, x0:x0 + w, 0] = np.clip(self.EMIS.get(key, 0.0 * H), 0, 1)
                orm[y0:y0 + h, x0:x0 + w, 2] = np.clip(self.FASE.get(key, 0.0 * H), 0, 1)     # sem metal
        nome = 'tenis_' + self.nome
        Image.fromarray((cor * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_cor.png', optimize=True)
        Image.fromarray(((nrm * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_relevo.png', optimize=True)
        Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_orm.png', optimize=True)
        print('texturas', nome, 'gravadas em', out_dir)


def make_textures(T, cor, out_dir):
    if not hasattr(T, 'Gc'):
        build(T)
    Pintor(T, cor).make(out_dir)


if __name__ == '__main__':
    out_dir = sys.argv[1] if len(sys.argv) > 1 else '.'
    tmp = sys.argv[2] if len(sys.argv) > 2 else '.'
    formas = [a for a in sys.argv[3:] if a in MODELOS] or list(MODELOS)
    for nome in formas:
        T = Tenis(nome)
        write_base(T, '%s/tenis_%s_base.json' % (tmp, nome))
        if '--sem-textura' in sys.argv:
            continue
        for cor in CORES_DA_FORMA[nome]:
            make_textures(T, cor, out_dir)
