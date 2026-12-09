# Ferramenta (roda no computador, não vai no jogo): Coturno Mata Fechada, feito do zero em código.
# Desenho próprio de coturno militar de cano médio: cabedal de nylon verde-oliva, biqueira, contraforte, palmilhas
# dos ilhoses e debrum de couro verde escuro, entressola cor de areia, solado escuro de cravos, cadarço areia,
# colarinho acolchoado, lingueta, alça de puxar com listra vermelha e emblema da mira no lado de fora.
# Gera a malha de UM pé no quadro do pé (cm; X para fora, Y para a frente, Z para cima, origem no chão embaixo da
# junta do tornozelo, que fica a 9,4 cm) e as texturas (cor, relevo e aspereza, 1024 px, uma folha para tudo).
#   python3 tools/make_coturno.py assets/outfit /tmp/coturno_base.json
# Depois o encaixe nos dois pés do personagem (pesos dos ossos, espelho do pé direito):
#   godot --headless --path . -s res://tools/build_coturno.gd -- --base=/tmp/coturno_base.json
import json, sys, zlib, struct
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

# ======================= forma =======================
# o cabedal é uma pilha de laços (v = 0 na sola ... 1 no colarinho); cada laço fica num plano inclinado que passa
# pelo ponto das costas (B) e pelo da frente (F): embaixo contorna o pé inteiro, em cima vira o anel do cano
VK = [0.0, 0.12, 0.25, 0.38, 0.5, 0.62, 0.75, 0.87, 1.0]
PR = dict(
    BY=[-7.2, -7.55, -7.5, -7.05, -6.7, -6.6, -6.7, -6.95, -7.25],   # costas: calcanhar, tendão, colarinho
    BZ=[3.2, 5.2, 7.2, 9.2, 11.0, 12.85, 14.75, 16.65, 18.6],
    FY=[21.5, 21.9, 21.0, 18.6, 15.5, 12.2, 9.4, 7.3, 5.9],          # frente: ponta, biqueira, gáspea, peito do pé, cano
    FZ=[3.1, 4.25, 5.55, 6.45, 7.15, 8.35, 10.6, 13.9, 17.6],
)

def prof(k, v):
    return pchip(VK, PR[k], v)

def shaft_xc(v):
    return 0.55 + 0.65 * ss(0.62, 1.0, v)

def shaft_w(v):
    return 4.55 + 0.8 * ss(0.7, 1.0, v)

# meias larguras da fôrma por Y (lado de fora e de dentro, sem o arredondamento das pontas)
FY_ = [-8, -5, -2, 1, 4, 7, 10, 13, 16, 19, 23]
WL_ = [4.35, 4.5, 4.7, 4.95, 5.2, 5.55, 5.9, 6.1, 6.0, 5.6, 5.2]
WM_ = [4.05, 4.25, 4.75, 4.75, 4.7, 5.0, 5.45, 5.75, 5.85, 5.6, 5.2]

def ztop(Y):
    """altura da linha do meio de cima (biqueira, gáspea e peito do pé) em cada Y"""
    fy = np.array(PR['FY'][1:])[::-1]; fz = np.array(PR['FZ'][1:])[::-1]
    return pchip(fy, fz, np.clip(Y, fy[0], fy[-1]))

def foot_xc(Y):
    return 0.45 - 1.35 * ss(11.0, 22.5, Y)

# sola: embaixo (ponta levantada, chanfro do salto, vão do arco) e em cima
def sole_bot(Y, arco=True):
    z = 1.05 * ss(14.0, 22.6, Y) ** 1.35 + 0.4 * ss(-5.8, -7.9, Y)
    if arco:
        z = z + 0.42 * (ss(0.6, 1.4, Y) - ss(6.6, 8.4, Y))
    return z

def sole_top(Y):
    return sole_bot(Y, False) + 2.35 + 0.85 * (1 - ss(-0.5, 7.0, Y))

def loop_dense(v):
    """laço na altura v, denso: (metade de fora costas->frente, metade de dentro costas->frente)"""
    Yb, Zb, Yf, Zf = prof('BY', v), prof('BZ', v), prof('FY', v), prof('FZ', v)
    beta = ss(0.5, 0.82, v)                       # 0 = forma do pé, 1 = cano redondo
    L = Yf - Yb
    s = np.linspace(0, 1, 801)
    Y = Yb + L * (1 - np.cos(np.pi * s)) / 2
    Z = Zb + (Y - Yb) * (Zf - Zb) / L
    Yb0, Zb0, Yf0, Zf0 = prof('BY', 0.0), prof('BZ', 0.0), prof('FY', 0.0), prof('FZ', 0.0)
    Z = Z + (1 - ss(0.0, 0.22, v)) * (sole_top(Y) - 0.12 - (Zb0 + (Y - Yb0) * (Zf0 - Zb0) / (Yf0 - Yb0)))
    Rb = (1 - beta) * 3.9 + beta * L / 2
    Rf = (1 - beta) * (5.6 + 2.0 * ss(0.3, 0.6, v)) + beta * L / 2
    nb = 2.3 - 0.3 * beta
    nf = 2.25 - 0.25 * beta
    tb = np.clip((Yb + Rb - Y) / Rb, 0, 1); Eb = (1 - tb ** nb) ** (1 / nb)
    tf = np.clip((Y - (Yf - Rf)) / Rf, 0, 1); Ef = (1 - tf ** nf) ** (1 / nf)
    # na frente o corte é um arco (cheio embaixo, estreitando até a linha de cima), como uma fôrma de calçado
    zs = sole_top(Y)
    t = np.clip((Z - zs) / np.maximum(ztop(Y) - zs, 0.5), 0.0, 1.0)
    S = (1 - t ** 2.2) ** (1 / 2.2)
    k = ss(6.5, 10.5, Y) * (1 - beta) * ss(0.2, 0.42, v)     # laços baixos contornam a ponta: só o arredondamento de cima
    Ef = Ef ** (1 - k)
    f = 1 - k * (1 - S)
    wl = ((1 - beta) * pchip(FY_, WL_, Y) + beta * shaft_w(v)) * Eb * Ef * f
    wm = ((1 - beta) * pchip(FY_, WM_, Y) + beta * shaft_w(v)) * Eb * Ef * f
    xc = (1 - beta) * foot_xc(Y) + beta * shaft_xc(v)
    return np.stack([xc + wl, Y, Z], 1), np.stack([xc - wm, Y, Z], 1)

def _arc(pts):
    return np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]

def loop_at(v, u):
    """pontos do laço v nos parâmetros u (0 = costas, 0,25 = lado de fora, 0,5 = frente, 0,75 = lado de dentro)"""
    lat, med = loop_dense(v)
    u = np.asarray(u, float) % 1.0
    out = np.zeros((len(u), 3))
    for half, pts, sel in [(0, lat, u <= 0.5), (1, med, u > 0.5)]:
        d = _arc(pts)
        t = (u[sel] * 2) if half == 0 else ((1 - u[sel]) * 2)
        out[sel] = np.stack([np.interp(t * d[-1], d, pts[:, k]) for k in range(3)], 1)
    return out

def xc_at(v):
    """centro em X da frente do laço v (a linha do meio da lingueta)"""
    return loop_at(v, [0.5])[0, 0]

# ======================= malha =======================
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
    def add(self, V, N, UV, F, part):
        base = sum(len(p) for p in self.P)
        self.P.append(np.asarray(V, float)); self.N.append(np.asarray(N, float)); self.UV.append(np.asarray(UV, float))
        self.F.append(np.asarray(F) + base); self.part.append(np.full(len(V), part))
    def arrays(self):
        return (np.vstack(self.P), np.vstack(self.N), np.vstack(self.UV), np.vstack(self.F), np.concatenate(self.part))

def vert_normals(V, F):
    N = np.zeros_like(V)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    for k in range(3):
        np.add.at(N, F[:, k], fn)
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)

def outward(V, N, center):
    """vira as normais para fora (em relação ao eixo vertical que passa por center)"""
    d = V - center
    d[:, 2] = 0
    return np.sign((N * d).sum(1).mean())

# regiões da folha (pixels: x0, y0, largura, altura)
R_UP = (0, 0, 1024, 600)        # cabedal: u -> x, v -> y (colarinho em cima)
R_COL = (0, 600, 1024, 64)      # colarinho acolchoado e forro
R_LADO = (0, 664, 1024, 64)     # lado da sola
R_VIRA = (0, 728, 1024, 16)     # vira (topo da sola, em volta do cabedal)
R_FUNDO = (0, 744, 640, 280)    # fundo da sola (vista de baixo)
R_CAD = (640, 744, 384, 32)     # cadarço
R_MET = (640, 776, 128, 64)     # ilhoses (metal)
R_ALCA = (768, 776, 256, 64)    # alça de puxar
R_LING = (640, 840, 384, 184)   # topo da lingueta
PAD = 2.0                       # margem dentro de cada região (o filtro e os mipmaps não puxam a cor da vizinha)

def rx(region, f):
    return region[0] + PAD + np.asarray(f, float) * (region[2] - 2 * PAD)

def ry(region, f):
    return region[1] + PAD + np.asarray(f, float) * (region[3] - 2 * PAD)

NU, NV = 40, 20
# perfil do rolo do colarinho (para fora, para cima, em cm, a partir do topo do cabedal) e fileiras do forro
CPROF = [(0.0, 0.0), (0.18, 0.42), (0.12, 0.86), (-0.2, 1.05), (-0.52, 0.85), (-0.66, 0.35), (-0.66, -0.4)]
FORRO_K = [3, 6]

def build():
    M = Mesh()
    us = np.linspace(0, 1, NU + 1)
    vs = np.linspace(0, 1, NV)
    G = np.stack([loop_at(v, us) for v in vs])             # (NV, NU+1, 3): a última coluna repete a primeira (emenda)
    UV = np.zeros(G.shape[:2] + (2,))
    UV[..., 0] = rx(R_UP, us[None, :])
    UV[..., 1] = ry(R_UP, 1 - vs[:, None])
    # normais lisas na emenda: calcula na grade fechada e copia
    Gc = G[:, :-1]
    tmp = Mesh(); tmp.add_grid(Gc, UV[:, :-1], 0, closed=True)
    Vt, Nt, _, Ft, _ = tmp.arrays()
    sgn = outward(Vt, Nt, np.array([0.6, 4.0, 0.0]))
    Nt = Nt * sgn
    Ng = Nt.reshape(Gc.shape)
    Ng = np.concatenate([Ng, Ng[:, :1]], 1)
    M.add_grid(G, UV, 0, flip=sgn < 0, normals=Ng)
    upper_grid = G
    # ---------- colarinho acolchoado + forro ----------
    top = Gc[-1]; below = Gc[-2]
    n_out = Ng[-1, :-1].copy(); n_out[:, 2] = 0; n_out /= np.linalg.norm(n_out, axis=1, keepdims=True)
    up = top - below; up /= np.linalg.norm(up, axis=1, keepdims=True)
    rings = [top + n_out * a + up * b for a, b in CPROF]
    for k in FORRO_K:
        Gk = Gc[NV - 1 - k]
        nk = Ng[NV - 1 - k, :-1].copy(); nk[:, 2] = 0; nk /= np.linalg.norm(nk, axis=1, keepdims=True)
        rings.append(Gk - nk * 0.62)
    C = np.stack(rings)
    C = np.concatenate([C, C[:, :1]], 1)
    UVc = np.zeros(C.shape[:2] + (2,))
    UVc[..., 0] = rx(R_COL, us[None, :])
    UVc[..., 1] = ry(R_COL, np.linspace(0, 1, len(rings))[:, None])
    tmp = Mesh(); tmp.add_grid(C[:, :-1], UVc[:, :-1], 1, closed=True)
    Vc, Nc, _, _, _ = tmp.arrays()
    # normais: a parte de fora do rolo para fora, o forro para dentro do cano (a ordem dos anéis já cuida disso)
    sg = np.sign((Nc.reshape(C[:, :-1].shape)[2] * n_out).sum(1).mean())
    Ncg = (Nc * sg).reshape(C[:, :-1].shape)
    Ncg = np.concatenate([Ncg, Ncg[:, :1]], 1)
    M.add_grid(C, UVc, 1, flip=sg < 0, normals=Ncg)
    # ---------- sola ----------
    L0 = Gc[0]
    n2 = Ng[0, :-1].copy(); n2[:, 2] = 0; n2 /= np.linalg.norm(n2, axis=1, keepdims=True)
    Y = L0[:, 1]
    zt = sole_top(Y); zb = sole_bot(Y)
    def ring(off, z, shrink=None):
        p = L0.copy(); p[:, :2] += n2[:, :2] * off; p[:, 2] = z
        if shrink is not None:
            xc = foot_xc(p[:, 1]); p[:, 0] = xc + (p[:, 0] - xc) * shrink
        return np.concatenate([p, p[:1]], 0)
    def strip(rings, region, part, down=False, up_=False):
        S = np.stack(rings)
        UVs = np.zeros(S.shape[:2] + (2,))
        UVs[..., 0] = rx(region, us[None, :])
        UVs[..., 1] = ry(region, np.linspace(0, 1, len(rings))[:, None])
        t = Mesh(); t.add_grid(S[:, :-1], UVs[:, :-1], part, closed=True)
        Vs, Ns, _, _, _ = t.arrays()
        if down:
            sg = -np.sign(Ns[:, 2].mean())
        elif up_:
            sg = np.sign(Ns[:, 2].mean())
        else:
            sg = outward(Vs, Ns, np.array([0.6, 7.0, 0.0]))
        Ns = (Ns * sg).reshape(S[:, :-1].shape)
        Ns = np.concatenate([Ns, Ns[:, :1]], 1)
        M.add_grid(S, UVs, part, flip=sg < 0, normals=Ns)
    strip([ring(-0.7, zt), ring(0.0, zt), ring(0.55, zt)], R_VIRA, 2, up_=True)
    strip([ring(0.55, zt), ring(0.63, zt - 0.3), ring(0.6, zt - 0.62), ring(0.56, zb + 1.28), ring(0.5, zb + 0.34), ring(0.2, zb)], R_LADO, 3)
    # fundo: projeção de baixo (X, Y) na região do fundo
    fr = [ring(0.2, zb), ring(0.2, zb, 0.6), ring(0.2, zb, 0.15)]
    S = np.stack(fr)
    UVf = np.zeros(S.shape[:2] + (2,))
    UVf[..., 0] = rx(R_FUNDO, (S[..., 1] + 8.0) / 31.5)
    UVf[..., 1] = ry(R_FUNDO, (S[..., 0] + 7.0) / 14.0)
    Nf = np.tile([0, 0, -1.0], S.shape[:2] + (1,))
    t = Mesh(); t.add_grid(S[:, :-1], UVf[:, :-1], 4, closed=True)
    _, Nt2, _, _, _ = t.arrays()
    M.add_grid(S, UVf, 4, flip=Nt2[:, 2].mean() > 0, normals=Nf)
    # ---------- lingueta (sobe um pouco acima do colarinho na frente) ----------
    add_tongue(M, Gc, Ng)
    # ---------- ilhoses e cadarço ----------
    add_laces(M, Gc, Ng)
    # ---------- alça de puxar atrás ----------
    add_pull(M, Gc, Ng)
    return M, upper_grid

def surf_frame(Gc, Ng, u, v):
    """ponto, normal e direções (u e v) do cabedal em (u, v) por interpolação na grade"""
    nv, nu, _ = Gc.shape
    x = (u % 1.0) * nu; y = v * (nv - 1)
    i0 = int(np.floor(x)) % nu; j0 = min(int(np.floor(y)), nv - 2)
    fx, fy = x - np.floor(x), y - j0
    def at(A, j, i):
        return A[j, i % nu]
    def bil(A):
        return (at(A, j0, i0) * (1 - fx) * (1 - fy) + at(A, j0, i0 + 1) * fx * (1 - fy) +
                at(A, j0 + 1, i0) * (1 - fx) * fy + at(A, j0 + 1, i0 + 1) * fx * fy)
    p = bil(Gc); n = bil(Ng[:, :-1]); n /= np.linalg.norm(n)
    du = (at(Gc, j0, i0 + 1) - at(Gc, j0, i0)) * (1 - fy) + (at(Gc, j0 + 1, i0 + 1) - at(Gc, j0 + 1, i0)) * fy
    dv = (at(Gc, j0 + 1, i0) - at(Gc, j0, i0)) * (1 - fx) + (at(Gc, j0 + 1, i0 + 1) - at(Gc, j0, i0 + 1)) * fx
    return p, n, du / np.linalg.norm(du), dv / np.linalg.norm(dv)

def u_at_offset(v, off):
    """u na frente do laço v cuja distância (em X) da linha do meio é off (positivo = lado de fora)"""
    xs = loop_at(v, np.linspace(0.30, 0.70, 401))
    xc = xs[200, 0]
    us = np.linspace(0.30, 0.70, 401)
    if off > 0:
        sel = us <= 0.5
        return float(np.interp(off, (xs[sel, 0] - xc)[::-1], us[sel][::-1]))
    sel = us >= 0.5
    return float(np.interp(-off, (xc - xs[sel, 0]), us[sel]))

# ilhoses: alturas (v) e distância da linha do meio (cm)
EYE_V = [0.62, 0.68, 0.74, 0.8, 0.86, 0.92]
EYE_OFF = 1.85
GAP = 1.05       # meia largura da lingueta que aparece entre as palmilhas dos ilhoses

def eyelets():
    out = []
    for v in EYE_V:
        out.append((v, u_at_offset(v, EYE_OFF), u_at_offset(v, -EYE_OFF)))
    return out

def tube(path, rad_a, rad_b, sides, region, part, M, up_hint=None):
    """tubo achatado ao longo do caminho (pontos (n, 3)); rad_a = meia largura, rad_b = meia espessura"""
    path = np.asarray(path, float)
    n = len(path)
    T = np.gradient(path, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True)
    ref = np.asarray(up_hint, float) if up_hint is not None else np.array([0, 0, 1.0])
    if ref.ndim == 1:
        ref = np.tile(ref, (n, 1))
    Nn = ref - T * (ref * T).sum(1, keepdims=True); Nn /= np.linalg.norm(Nn, axis=1, keepdims=True)
    Bn = np.cross(T, Nn)
    ang = np.linspace(0, 2 * np.pi, sides + 1)
    G = np.zeros((n, sides + 1, 3)); NN = np.zeros_like(G)
    for k, a in enumerate(ang):
        G[:, k] = path + Bn * (rad_a * np.cos(a))[None] + Nn * (rad_b * np.sin(a))[None]
        nn = Bn * (np.cos(a) / rad_a) + Nn * (np.sin(a) / rad_b)
        NN[:, k] = nn / np.linalg.norm(nn, axis=1, keepdims=True)
    ln = _arc(path)
    UV = np.zeros((n, sides + 1, 2))
    UV[..., 0] = rx(region, ln[:, None] / max(ln[-1], 1e-6))
    UV[..., 1] = ry(region, (ang / (2 * np.pi))[None, :])
    M.add_grid(G, UV, part, normals=NN)

def add_laces(M, Gc, Ng):
    E = eyelets()
    pts = []
    for (v, ul, um) in E:
        pl, nl, _, _ = surf_frame(Gc, Ng, ul, v)
        pm, nm, _, _ = surf_frame(Gc, Ng, um, v)
        pts.append((pl, nl, pm, nm))
        for p, n in [(pl, nl), (pm, nm)]:
            ring_mesh(M, p + n * 0.06, n, 0.3, 0.16, R_MET, 6)
    # cadarço: barra embaixo e cruzado subindo; fica 0,22 cm acima do couro e faz um arco leve
    segs = [(pts[0][0], pts[0][1], pts[0][2], pts[0][3])]
    for k in range(len(pts) - 1):
        segs.append((pts[k][0], pts[k][1], pts[k + 1][2], pts[k + 1][3]))
        segs.append((pts[k][2], pts[k][3], pts[k + 1][0], pts[k + 1][1]))
    for a, na, b, nb in segs:
        tt = np.linspace(0, 1, 4)[:, None]
        n = na * (1 - tt) + nb * tt
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        path = a * (1 - tt) + b * tt + n * (0.2 + 0.18 * np.sin(np.pi * tt))
        tube(path, 0.16, 0.075, 4, R_CAD, 5, M, up_hint=n)
    # laço (nó) em cima: duas orelhas e duas pontas caindo
    (pl, nl, pm, nm) = pts[-1]
    c = (pl + pm) / 2
    nc = nl + nm; nc /= np.linalg.norm(nc)
    side = pl - pm; side /= np.linalg.norm(side)
    upv = np.cross(nc, side); upv *= np.sign(upv[2]) if upv[2] != 0 else 1
    knot = c + nc * 0.45
    for sgn in [1, -1]:
        ang = np.linspace(0, 2 * np.pi, 9)
        loop = np.array([knot + side * sgn * (1.25 * (1 - np.cos(a)) / 2 + 0.05) + upv * (0.38 * np.sin(a) - 0.3 * (1 - np.cos(a)) / 2)
                         + nc * (0.12 * np.sin(a / 2) - 0.25 * (1 - np.cos(a)) / 2) for a in ang])
        tube(loop, 0.15, 0.07, 4, R_CAD, 5, M, up_hint=nc)
        tail = np.array([knot + side * sgn * (0.2 + 0.35 * t) - upv * (0.15 + 2.2 * t) + nc * (0.12 + 0.15 * np.sin(np.pi * t)) for t in np.linspace(0, 1, 4)])
        tube(tail, 0.15, 0.07, 4, R_CAD, 5, M, up_hint=nc)
    # nó do meio
    ring_mesh(M, knot, nc, 0.32, 0.0, R_CAD, 6, solid=True)

def ring_mesh(M, c, n, r_out, r_in, region, sides, solid=False):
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
        inner = np.array([c + n * 0.05 + (a * np.cos(t) + b * np.sin(t)) * r_in for t in ang])
    G = np.stack([outer, inner])
    UV = np.zeros((2, sides + 1, 2))
    UV[..., 0] = rx(region, (ang / (2 * np.pi))[None])
    UV[0, :, 1] = ry(region, 0.15); UV[1, :, 1] = ry(region, 0.85)
    NN = np.tile(n, (2, sides + 1, 1))
    t = Mesh(); t.add_grid(G, UV, 6, normals=NN)
    Vt, _, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[0, 1]] - Vt[Ft[0, 0]], Vt[Ft[0, 2]] - Vt[Ft[0, 0]])
    M.add_grid(G, UV, 6, flip=np.dot(fn, n) < 0, normals=NN)

def add_tongue(M, Gc, Ng):
    """topo da lingueta: aba acolchoada que sai de dentro do colarinho e sobe 1,3 cm acima dele na frente"""
    ncol = 7
    us = np.linspace(0.5 - 0.07, 0.5 + 0.07, ncol)
    rows = []
    nrm = []
    for k, (h, o) in enumerate([(-0.9, 0.07), (0.3, 0.27), (1.1, 0.4), (2.0, 0.6), (2.55, 0.6)]):
        row = []; rn = []
        for u in us:
            p, n, du, dv = surf_frame(Gc, Ng, u, 1.0)
            pin, _, _, _ = surf_frame(Gc, Ng, u, 0.97)
            d = p - pin; d /= np.linalg.norm(d)
            w = (u - 0.5) / 0.07
            lift = h * (1 - 0.3 * w ** 4) if h > 0 else h
            row.append(p + d * lift + n * (o + 0.1 * (1 - w * w)))
            rn.append(n)
        rows.append(row); nrm.append(rn)
    G = np.array(rows); NN = np.array(nrm)
    UV = np.zeros(G.shape[:2] + (2,))
    UV[..., 0] = rx(R_LING, np.linspace(0, 1, ncol)[None])
    UV[..., 1] = ry(R_LING, (1 - np.linspace(0, 1, len(rows)))[:, None])
    t = Mesh(); t.add_grid(G, UV, 7, normals=NN)
    Vt, Nt, _, Ft, _ = t.arrays()
    fn = np.cross(Vt[Ft[:, 1]] - Vt[Ft[:, 0]], Vt[Ft[:, 2]] - Vt[Ft[:, 0]]).sum(0)
    fl = np.dot(fn, NN.reshape(-1, 3).mean(0)) < 0
    M.add_grid(G, UV, 7, flip=fl, normals=NN)
    # costas da aba (forro), um pouco para dentro
    M.add_grid(G - NN * 0.14, UV, 7, flip=not fl, normals=-NN)

def add_pull(M, Gc, Ng):
    """alça de puxar no meio das costas: fita que sai de dentro do colarinho, sobe 2,2 cm e desce por fora"""
    p0, n0, du, dv = surf_frame(Gc, Ng, 0.0, 1.0)
    side = du - n0 * np.dot(du, n0); side /= np.linalg.norm(side)
    pts = []
    for t in np.linspace(0, 1, 8):
        a = np.pi * t
        pts.append(p0 + dv * (-0.9 + 3.0 * np.sin(a) ** 0.8 - 0.5 * t) + n0 * (-0.75 + 0.35 * np.sin(a) ** 2 + 1.0 * t))
    pts = np.array(pts)
    T = np.gradient(pts, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True)
    tube(pts, 0.7, 0.08, 4, R_ALCA, 8, M, up_hint=np.cross(np.tile(side, (len(pts), 1)), T))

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
    sdir = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / r[:, None]      # d P / d x
    tdir = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / r[:, None]      # d P / d y (y para baixo)
    for k in range(3):
        np.add.at(t1, F[:, k], sdir); np.add.at(t2, F[:, k], tdir)
    T = t1 - N * (N * t1).sum(1, keepdims=True)
    T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-12
    up = -t2
    s = np.sign((np.cross(N, T) * up).sum(1))
    s[s == 0] = 1
    return T, s

def sdf_grid(step=0.5):
    """distância (cm, negativa dentro) até o cabedal numa grade do quadro do pé; serve para esconder a pele que fica
    dentro do coturno. Fatias em Z: em cada coluna u acha onde o cabedal cruza a altura; abaixo do cabedal vale o
    contorno de baixo (sola); acima do colarinho fica fora"""
    xs = np.arange(-8.0, 9.01, step); ys = np.arange(-10.0, 25.01, step); zs = np.arange(-1.0, 22.01, step)
    us = np.linspace(0, 1, 241)[:-1]; vs = np.linspace(0, 1, 121)
    G = np.stack([loop_at(v, us) for v in vs])
    gx, gy = np.meshgrid(xs, ys)
    q = np.stack([gx.ravel(), gy.ravel()], 1)
    out = np.full((len(zs), len(ys), len(xs)), 9.0)
    zmax = G[-1, :, 2].min()
    for k, zc in enumerate(zs):
        if zc < -0.5 or zc > zmax - 0.2:
            continue
        poly = np.zeros((len(us), 2))
        for i in range(len(us)):
            zcol = G[:, i, 2]
            if zc <= zcol[0]:
                poly[i] = G[0, i, :2]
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

if __name__ == '__main__':
    out_dir = sys.argv[1] if len(sys.argv) > 1 else '.'
    base_json = sys.argv[2] if len(sys.argv) > 2 else 'coturno_base.json'
    M, G = build()
    P, N, UV, F, part = M.arrays()
    T, S = tangents(P, N, UV, F)
    base = {"pos": np.round(P, 4).ravel().tolist(), "nrm": np.round(N, 4).ravel().tolist(),
            "uv": np.round(UV / TEX, 5).ravel().tolist(), "tan": np.round(np.c_[T, S], 4).ravel().tolist(),
            "idx": F.ravel().tolist(), "part": part.tolist(), "sdf": sdf_grid()}
    json.dump(base, open(base_json, 'w'))
    print('vertices', len(P), 'triangulos', len(F))
    if len(sys.argv) > 3 and sys.argv[3] == '--sem-textura':
        sys.exit(0)
    from coturno_tex import make_textures
    make_textures(out_dir)
