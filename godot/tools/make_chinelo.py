# Ferramenta (roda no computador, não vai no jogo): Chinelo de Dedo, Slide Esportivo e Slide com Meia, feitos do zero
# em código. Desenhos próprios:
#  - chinelo de dedo: sola lisa de borracha em duas camadas (verde em cima, amarela embaixo, as duas aparecem na borda),
#    palmilha de bolinhas, cravos embaixo e a tira em Y azul: o pino sobe da sola ENTRE o dedão e o segundo dedo (achado
#    na pele de verdade) e as duas tiras descem por cima do pé até os lados da sola no meio do pé, com os botões;
#  - slide: sola grossa e macia moldada (palmilha com borda, apoio do arco e ressalto dos dedos) e a faixa larga
#    acolchoada de lado a lado do peito do pé, preta com friso branco nas bordas; os dedos aparecem na frente;
#  - slide com meia: a mesma forma em vermelho e a meia branca de cano alto com listras (cobre os dedos como meia de
#    verdade e esconde a pele que fica por baixo).
# O pé de verdade continua aparecendo: o jogo sobe o pé pela grossura da sola ("pele_ergue") e a sola, as tiras e a meia
# são feitas contra a pele JÁ ERGUIDA de cada pé (os dois pés do boneco não são iguais: um chinelo para cada lado).
# Quadro do pé (cm): X para fora, Y para a frente, Z para cima, origem no chão embaixo da junta do tornozelo.
#   godot --headless --path . -s res://tools/build_chinelo.gd -- --pe=/tmp/chinelo_pe.json
#   python3 tools/make_chinelo.py --pe=/tmp/chinelo_pe.json --item=dedo --tex=assets/outfit --base=/tmp/chinelo_dedo.json
#   python3 tools/make_chinelo.py --pe=/tmp/chinelo_pe.json --item=slide --tex=assets/outfit --base=/tmp/chinelo_slide.json
#   python3 tools/make_chinelo.py --pe=/tmp/chinelo_pe.json --item=meia --tex=assets/outfit --base=/tmp/chinelo_meia.json
#   godot --headless --path . --import            (só quando aparece PNG novo)
#   godot --headless --path . -s res://tools/build_chinelo.gd -- --base=/tmp/chinelo_dedo.json --out=res://assets/outfit/chinelo_dedo.res
#   godot --headless --path . -s res://tools/build_chinelo.gd -- --base=/tmp/chinelo_slide.json --out=res://assets/outfit/slide.res
#   godot --headless --path . -s res://tools/build_chinelo.gd -- --base=/tmp/chinelo_meia.json --out=res://assets/outfit/slide_meia.res
# Texturas (assets/outfit, _cor/_relevo/_orm): chinelo_dedo_*, slide_esportivo_*, slide_meia_*. --sem-textura pula as
# texturas. O primeiro passo (a pele) só precisa rodar de novo se a malha do corpo mudar.
import json, sys
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage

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


def nrmz(v):
    v = np.asarray(v, float)
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)


# ======================= o pé (pele do boneco) =======================
def _quat_slerp_id(q, t):
    """Quaternion.IDENTITY.slerp(q, t) do Godot (q de giro pequeno)"""
    w = float(np.clip(q[3], -1, 1)); ang = np.arccos(w)
    if ang < 1e-9:
        return np.array([0, 0, 0, 1.0])
    s = np.sin(ang)
    a = np.sin((1 - t) * ang) / s; b = np.sin(t * ang) / s
    r = np.array([b * q[0], b * q[1], b * q[2], a + b * q[3]])
    return r / np.linalg.norm(r)


def _qrot(q, v):
    u = np.array(q[:3]); w = q[3]
    return v + 2 * np.cross(u, np.cross(u, v) + w * v)


class Pe:
    """pele do pé e da canela de um lado no quadro do pé (de build_chinelo.gd --pe), soldada nas emendas de UV"""
    def __init__(self, dados, side):
        S = dados['sides'][side]
        self.side = side
        v = np.array(S['v'], float)
        self.si = v[:, 0].astype(int); self.vi = v[:, 1].astype(int)
        self.pm = v[:, 2:5]                   # posição na malha do corpo
        self.pc = v[:, 5:8]                   # posição no quadro do pé
        self.nc = nrmz(v[:, 8:11])
        self.w = v[:, 11:14]                  # pesos: perna, pé, dedos
        self.A = np.array(S['A']); self.O = np.array(S['O']); self.g = float(S['g'])
        self.q = np.array(S['q']); self.X = np.array(S['X']); self.F = np.array(S['F'])
        self.U = np.array([0, 0, 1.0])
        self.espelho = bool(S['espelho'])
        key = np.round(self.pm / 1e-3).astype(np.int64)
        _, inv = np.unique(key, axis=0, return_inverse=True)
        self.weld = inv.ravel()                # vértice da lista -> vértice soldado
        self.nw = self.weld.max() + 1
        self.T = self.weld[np.array(S['t'])]
        self.t_raw = np.array(S['t'], int).reshape(-1, 3)
        self.t_lod = np.array(S.get('t_lod', []), int).reshape(-1, 3)    # -1 = canto fora da lista
        self.ergue(0.0)

    def canon(self, pm, wl):
        """posição da malha -> quadro do pé (como build_chinelo.gd/_canon)"""
        out = np.zeros_like(pm)
        for k in range(len(pm)):
            S = _quat_slerp_id(self.q, wl[k])
            Si = np.array([-S[0], -S[1], -S[2], S[3]])
            r = self.A + _qrot(Si, pm[k] - self.A) - self.O
            out[k] = [r @ self.X, r @ self.F, r @ self.U]
        return out

    def ergue(self, h, z0=4.5, z1=14.0):
        """o pé sobe h cm (inteiro abaixo de z0, some até z1, na vertical do corpo); self.P = pele erguida (soldada)"""
        self.h = h; self.z0 = z0; self.z1 = z1
        zr = self.pm[:, 2] - self.g
        e = h * (1 - ss(z0, z1, zr))
        self.dm = np.zeros_like(self.pm); self.dm[:, 2] = e      # deslocamento no espaço da malha
        if h > 0:
            pr = self.canon(self.pm + self.dm, self.w[:, 0])
        else:
            pr = self.pc.copy()
        P = np.zeros((self.nw, 3)); P[self.weld] = pr
        N = np.zeros((self.nw, 3)); N[self.weld] = self.nc
        self.P = P; self.Nv = nrmz(N)
        self.pr = pr                                             # por vértice da lista (não soldado)

    def samples(self, step=0.06, zmax=30.0):
        """pontos densos na superfície (triângulos abaixo de zmax) com a normal de fora"""
        P = self.P; T = self.T
        keep = P[T][:, :, 2].max(1) < zmax
        T = T[keep]
        a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        fn = np.cross(b - a, c - a)
        # a ordem dos triângulos do Godot é horária: a normal da face aponta para dentro; confere com a dos vértices
        nv = self.Nv[T].sum(1)
        sg = np.sign((fn * nv).sum(1)); sg[sg == 0] = 1
        fn = nrmz(fn * sg[:, None])
        area = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
        pts = []; nrs = []
        for k in range(len(T)):
            n = max(1, int(np.ceil(np.sqrt(2 * area[k]) / step)))
            i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
            m = i + j <= n
            u = i[m] / n; v = j[m] / n
            pts.append(a[k] + u[:, None] * (b[k] - a[k]) + v[:, None] * (c[k] - a[k]))
            nrs.append(np.repeat(fn[k][None], len(u), 0))
        return np.vstack(pts), np.vstack(nrs)


class SDF:
    """distância com sinal (cm, negativa dentro) da pele erguida numa grade do quadro do pé; longe da pele (mais de BAND)
    fica só +BAND (fora) ou -BAND (dentro, pela ligação com a borda da grade)"""
    BAND = 2.5

    def __init__(self, pe, step=0.2, lo=(-9.0, -11.0, -1.0), hi=(10.0, 24.0, 24.0)):
        pts, nrs = pe.samples(step=0.08, zmax=hi[2] + 4)
        self.tree = cKDTree(pts); self.pts = pts; self.nrs = nrs
        self.step = step; self.lo = np.array(lo)
        self.xs = np.arange(lo[0], hi[0] + 1e-6, step)
        self.ys = np.arange(lo[1], hi[1] + 1e-6, step)
        self.zs = np.arange(lo[2], hi[2] + 1e-6, step)
        sh = (len(self.xs), len(self.ys), len(self.zs))
        G = np.stack(np.meshgrid(self.xs, self.ys, self.zs, indexing='ij'), -1).reshape(-1, 3)
        d, i = self.tree.query(G, workers=-1, distance_upper_bound=self.BAND)
        near = np.isfinite(d)
        D = np.full(len(G), self.BAND)
        s = np.sign(((G[near] - pts[i[near]]) * nrs[i[near]]).sum(1)); s[s == 0] = 1
        D[near] = d[near] * s
        far = (~near).reshape(sh)
        lab, n = ndimage.label(far)
        # a face de cima da grade não conta: a canela continua acima dela (o oco da perna não é "fora")
        borda = np.unique(np.concatenate([lab[0].ravel(), lab[-1].ravel(), lab[:, 0].ravel(), lab[:, -1].ravel(),
                                          lab[:, :, 0].ravel()]))
        borda = borda[borda > 0]
        dentro = far & ~np.isin(lab, borda)
        D = D.reshape(sh)
        D[dentro] = -self.BAND
        self.D = D

    def com(self, D):
        """outra grade com a mesma geometria (ex.: a pele com os dedos fechados para a meia)"""
        import copy
        o = copy.copy(self)
        o.D = D
        return o

    def __call__(self, Q):
        """trilinear na grade"""
        Q = np.atleast_2d(np.asarray(Q, float))
        g = (Q - self.lo) / self.step
        sh = np.array(self.D.shape)
        g = np.clip(g, 0, sh - 1.001)
        i = np.floor(g).astype(int); f = g - i
        out = 0.0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                    out = out + w * self.D[i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz]
        return out

    def grad(self, Q, e=0.05):
        Q = np.atleast_2d(np.asarray(Q, float))
        g = np.zeros_like(Q)
        for k in range(3):
            d = np.zeros(3); d[k] = e
            g[:, k] = (self(Q + d) - self(Q - d)) / (2 * e)
        return g

    def column_low(self, X, Y, zmax=8.0):
        """altura da sola do pé (primeira entrada na pele subindo) em (X, Y); sem pé = nan"""
        X = np.asarray(X, float); Y = np.asarray(Y, float)
        zs = np.arange(-0.5, zmax, 0.05)
        Q = np.stack([np.repeat(X.ravel()[:, None], len(zs), 1), np.repeat(Y.ravel()[:, None], len(zs), 1),
                      np.repeat(zs[None], X.size, 0)], -1).reshape(-1, 3)
        d = self(Q).reshape(X.size, len(zs))
        ins = d < 0
        has = ins.any(1)
        k = np.argmax(ins, 1)
        k0 = np.maximum(k - 1, 0)
        d0 = d[np.arange(X.size), k0]; d1 = d[np.arange(X.size), k]
        z = zs[k0] + (zs[k] - zs[k0]) * d0 / np.where(np.abs(d0 - d1) < 1e-9, 1, d0 - d1)
        z = np.where(has, z, np.nan)
        return z.reshape(X.shape)

    def column_high(self, X, Y, zmin=-0.5, zmax=12.0):
        """altura de cima do pé (última saída da pele subindo) em (X, Y); sem pé = nan"""
        X = np.asarray(X, float); Y = np.asarray(Y, float)
        zs = np.arange(zmax, zmin, -0.05)
        Q = np.stack([np.repeat(X.ravel()[:, None], len(zs), 1), np.repeat(Y.ravel()[:, None], len(zs), 1),
                      np.repeat(zs[None], X.size, 0)], -1).reshape(-1, 3)
        d = self(Q).reshape(X.size, len(zs))
        ins = d < 0
        has = ins.any(1)
        k = np.argmax(ins, 1)
        k0 = np.maximum(k - 1, 0)
        d0 = d[np.arange(X.size), k0]; d1 = d[np.arange(X.size), k]
        z = zs[k0] + (zs[k] - zs[k0]) * d0 / np.where(np.abs(d0 - d1) < 1e-9, 1, d0 - d1)
        z = np.where(has, z, np.nan)
        return z.reshape(X.shape)


# ======================= malha =======================
class Mesh:
    """vértices, normais, UV (pixels da folha), triângulos (anti-horário visto de fora)"""
    def __init__(self):
        self.P = []; self.N = []; self.UV = []; self.F = []; self.part = []
        self.nv = 0

    def add(self, V, N, UV, F, part=0):
        V = np.asarray(V, float).reshape(-1, 3)
        self.P.append(V); self.N.append(nrmz(np.asarray(N, float).reshape(-1, 3)))
        self.UV.append(np.asarray(UV, float).reshape(-1, 2))
        self.F.append(np.asarray(F, int).reshape(-1, 3) + self.nv); self.part.append(np.full(len(V), part))
        self.nv += len(V)

    def add_grid(self, G, UV, N=None, closed=False, part=0, out_hint=None):
        """grade (nv, nu, 3); closed = liga a última coluna na primeira. Sem N: normais da própria grade, viradas para o
        lado de out_hint (vetor fixo ou função do ponto). Os triângulos são virados para a frente bater com as normais"""
        G = np.asarray(G, float); nv_, nu, _ = G.shape
        F = []
        for j in range(nv_ - 1):
            for i in range(nu if closed else nu - 1):
                i2 = (i + 1) % nu
                a, b, c, d = j * nu + i, j * nu + i2, (j + 1) * nu + i2, (j + 1) * nu + i
                F += [(a, b, c), (a, c, d)]
        F = np.array(F)
        V = G.reshape(-1, 3)
        fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        if N is None:
            Nv = np.zeros_like(V)
            for k in range(3):
                np.add.at(Nv, F[:, k], fn)
            Nv = nrmz(Nv)
            if out_hint is not None:
                hint = out_hint(V) if callable(out_hint) else np.broadcast_to(np.asarray(out_hint, float), V.shape)
                if (Nv * hint).sum() < 0:
                    Nv = -Nv
            N = Nv
        N = np.asarray(N, float).reshape(-1, 3)
        # vira os triângulos se a frente (anti-horário) não bate com as normais
        if (fn * N[F].sum(1)).sum() < 0:
            F = F[:, [0, 2, 1]]
        self.add(V, N, np.asarray(UV, float).reshape(-1, 2), F, part)

    def arrays(self):
        return (np.vstack(self.P), np.vstack(self.N), np.vstack(self.UV), np.vstack(self.F), np.concatenate(self.part))


def grid_normals(G, closed=False, hint=None):
    """normais lisas de uma grade (nv, nu, 3) pelas diferenças centrais"""
    if closed:
        du = np.roll(G, -1, 1) - np.roll(G, 1, 1)
    else:
        du = np.gradient(G, axis=1)
    dv = np.gradient(G, axis=0)
    N = nrmz(np.cross(du, dv))
    if hint is not None:
        h = hint(G) if callable(hint) else np.broadcast_to(np.asarray(hint, float), G.shape)
        if (N * h).sum() < 0:
            N = -N
    return N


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
    T = t1 - N * (N * t1).sum(1, keepdims=True)
    bad = np.linalg.norm(T, axis=1) < 1e-9
    if bad.any():           # vértice sem direção de textura: qualquer tangente no plano
        alt = np.cross(N[bad], [0, 0, 1.0]); alt[np.linalg.norm(alt, axis=1) < 1e-6] = [1, 0, 0]
        T[bad] = alt
    T = nrmz(T)
    up = -t2
    s = np.sign((np.cross(N, T) * up).sum(1))
    s[s == 0] = 1
    return T, s


# regiões da folha (pixels: x0, y0, largura, altura); PAD = margem dentro de cada região (o filtro e os mipmaps não
# puxam a cor da vizinha)
PAD = 3.0


def rx(region, f):
    return region[0] + PAD + np.asarray(f, float) * (region[2] - 2 * PAD)


def ry(region, f):
    return region[1] + PAD + np.asarray(f, float) * (region[3] - 2 * PAD)


# palmilha e fundo: projeção de cima (X, Y) com a mesma escala nos dois pés
PX0, PX1, PY0, PY1 = -7.0, 10.0, -10.5, 23.5


def uv_plano(region, X, Y):
    return np.stack([rx(region, (np.asarray(X) - PX0) / (PX1 - PX0)), ry(region, (PY1 - np.asarray(Y)) / (PY1 - PY0))], -1)


# ======================= sola =======================
def _hull_radius(pts, c, ang):
    """raio do fecho convexo de pts (vistos de c) em cada ângulo"""
    from scipy.spatial import ConvexHull
    H = pts[ConvexHull(pts).vertices]
    H = np.vstack([H, H[:1]])
    out = np.zeros(len(ang))
    for k, a in enumerate(ang):
        d = np.array([np.cos(a), np.sin(a)])
        best = 0.0
        for i in range(len(H) - 1):
            p, q = H[i] - c, H[i + 1] - c
            e = q - p
            den = d[0] * (-e[1]) - d[1] * (-e[0])
            if abs(den) < 1e-12:
                continue
            r = (p[0] * (-e[1]) - p[1] * (-e[0])) / den
            u = (d[0] * p[1] - d[1] * p[0]) / den
            if r > 0 and -1e-9 <= u <= 1 + 1e-9:
                best = max(best, r)
        out[k] = best
    return out


class Sola:
    """contorno da sola (um pouco maior que o pé erguido) e os anéis que encolhem até o eixo do meio"""
    def __init__(self, pe, sdf, h, n=48, lado=0.6, frente=1.2, tras=0.9, zsil=3.5, suave=0.7, bojo=None, inflar=0.0):
        self.h = h
        xs, ys, zs = sdf.xs, sdf.ys, sdf.zs
        kz = (zs > h - 0.4) & (zs < h + zsil)
        mask = (sdf.D[:, :, kz] < inflar).any(2)                # silhueta do pé visto de cima (até zsil acima da sola)
        st = sdf.step
        sd2 = (ndimage.distance_transform_edt(~mask) - ndimage.distance_transform_edt(mask)) * st
        sd2 = ndimage.gaussian_filter(sd2, suave / st)
        self.mask = mask; self.sd2 = sd2
        Xg, Yg = np.meshgrid(xs, ys, indexing='ij')
        Ym = Yg[mask]
        self.ymin, self.ymax = Ym.min(), Ym.max()
        def margem(Y):
            m = lado + (frente - lado) * ss(self.ymax - 8.0, self.ymax - 1.0, Y) + (tras - lado) * ss(self.ymin + 6.0, self.ymin + 1.0, Y)
            if bojo is not None:            # (Y do meio, largura, quanto a mais)
                m = m + bojo[2] * np.exp(-((Y - bojo[0]) / bojo[1]) ** 2)
            return m
        self.margem = margem
        def f(Q):
            gi = (Q[:, 0] - xs[0]) / st; gj = (Q[:, 1] - ys[0]) / st
            return ndimage.map_coordinates(sd2, [gi, gj], order=1, mode='nearest') - margem(Q[:, 1])
        c = np.array([Xg[mask].mean(), Ym.mean()])
        ang = np.linspace(-np.pi / 2, 1.5 * np.pi, 1440, endpoint=False)    # começa atrás (-Y) e vai pelo lado de fora (+X)
        rs = np.arange(0.0, 26.0, 0.02)
        pts = []
        for a in ang:
            d = np.array([np.cos(a), np.sin(a)])
            Q = c[None] + rs[:, None] * d[None]
            v = f(Q)
            k = int(np.argmax(v > 0))
            r = rs[k - 1] + (rs[k] - rs[k - 1]) * (-v[k - 1]) / (v[k] - v[k - 1])
            pts.append(c + r * d)
        dense = np.array(pts)
        # na frente o contorno fica convexo (sem o dente entre o dedão e os outros dedos)
        rr = np.linalg.norm(dense - c, axis=1)
        hull = _hull_radius(dense, c, ang)
        wf = ss(self.ymax - 7.0, self.ymax - 3.0, dense[:, 1])
        rr = rr + wf * np.maximum(hull - rr, 0)
        dense = c + rr[:, None] * np.stack([np.cos(ang), np.sin(ang)], 1)
        self.dense = dense
        # reamostra pelo comprimento (um pouco mais denso nas curvas da ponta e do calcanhar)
        seg = np.linalg.norm(np.roll(dense, -1, 0) - dense, axis=1)
        tng = nrmz(np.roll(dense, -1, 0) - np.roll(dense, 1, 0))
        curv = np.linalg.norm(np.roll(tng, -1, 0) - np.roll(tng, 1, 0), axis=1) / (2 * seg + 1e-9)
        wgt = seg * (1 + 2.5 * ndimage.gaussian_filter1d(curv, 12, mode='wrap') / (curv.mean() + 1e-9) * 0.25)
        cum = np.r_[0, np.cumsum(wgt)]
        t = np.linspace(0, cum[-1], n, endpoint=False)
        # o primeiro ponto fica exatamente atrás (o meio do calcanhar)
        ii = np.searchsorted(cum, t, side='right') - 1
        fr = (t - cum[ii]) / (cum[ii + 1] - cum[ii])
        nxt = (ii + 1) % len(dense)
        self.out = dense[ii] * (1 - fr[:, None]) + dense[nxt] * fr[:, None]       # (n, 2) anti-horário visto de cima
        self.n = n
        # normal para fora no plano (anti-horário: a direita da tangente)
        tg = nrmz(np.roll(self.out, -1, 0) - np.roll(self.out, 1, 0))
        self.nout = np.stack([tg[:, 1], -tg[:, 0]], 1)
        # comprimento ao longo do contorno (0..1) para a textura do lado
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([self.out, self.out[:1]]), axis=0), axis=1))]
        self.s = L[:-1] / L[-1]; self.perim = L[-1]
        # eixo do meio: do centro do calcanhar ao centro da ponta (para onde os anéis encolhem)
        def meio(y0):
            k = np.argsort(np.abs(self.out[:, 1] - y0))
            lat = self.out[(self.out[:, 1] > y0 - 1.5) & (self.out[:, 1] < y0 + 1.5)]
            return np.array([0.5 * (lat[:, 0].min() + lat[:, 0].max()), y0])
        y_out = self.out[:, 1]
        self.e0 = meio(y_out.min() + 3.6)
        self.e1 = meio(y_out.max() - 4.6)

    def axis_point(self, P2):
        """ponto do eixo do meio mais perto de cada ponto (n, 2)"""
        ab = self.e1 - self.e0
        t = np.clip(((P2 - self.e0) @ ab) / (ab @ ab), 0, 1)
        return self.e0 + t[:, None] * ab

    def ring(self, sigma, off=0.0):
        """anel: o contorno empurrado off cm para fora e encolhido sigma em direção ao eixo"""
        p = self.out + self.nout * off
        m = self.axis_point(self.out)
        return m + (p - m) * sigma

    def ponto(self, y0, lado, recuo=0.0):
        """ponto do contorno na altura y0 (lado +1 = de fora, -1 = de dentro), recuado para dentro"""
        P = self.out; Nn = self.nout
        xm = self.axis_point(np.array([[0.0, y0]]))[0, 0]
        best = None
        for i in range(self.n):
            a, b = P[i], P[(i + 1) % self.n]
            if (a[1] - y0) * (b[1] - y0) <= 0 and a[1] != b[1]:
                t = (y0 - a[1]) / (b[1] - a[1])
                q = a + t * (b - a)
                if np.sign(q[0] - xm) == lado:
                    nn = nrmz(Nn[i] * (1 - t) + Nn[(i + 1) % self.n] * t)
                    best = q - nn * recuo
        return best

    def silhueta_x(self, sdf, y0, lado, zsil=3.5):
        """X da borda da silhueta do pé (lado +1 = de fora, -1 = de dentro) na altura y0"""
        j = int(round((y0 - sdf.ys[0]) / sdf.step))
        col = self.mask[:, j]
        xs = sdf.xs[col]
        return xs.max() + sdf.step / 2 if lado > 0 else xs.min() - sdf.step / 2


def _disk(r):
    y, x = np.mgrid[-r:r + 1, -r:r + 1]
    return x * x + y * y <= r * r


class Palmilha:
    """altura de cima da palmilha em (X, Y): uma superfície lisa (polinômio de grau 2) encostada por baixo na sola do pé
    erguido (calcanhar, bola do pé e as pontas dos dedos ficam apoiados), nunca acima da pele; extra(X, Y) = relevo do
    desenho (borda, ressalto dos dedos, apoio do arco), que também não passa da pele"""
    def __init__(self, sdf, so, h, folga=0.02, extra=None, lim=(-0.15, 0.6), macio=0.0):
        st = 0.1
        self.xs = np.arange(PX0, PX1 + 1e-6, st); self.ys = np.arange(PY0, PY1 + 1e-6, st)
        X, Y = np.meshgrid(self.xs, self.ys, indexing='ij')
        zl = sdf.column_low(X, Y, zmax=h + 7.0)
        D = np.where(np.isnan(zl), 9.0, zl - h)
        self.D = D
        # pontos da pegada (o miolo: na borda do pé a sola dele já sobe)
        core = ndimage.binary_erosion(D < 1.2, structure=_disk(int(round(0.4 / st))))
        x, y, z = X[core], Y[core], D[core]
        # a superfície mais alta (na média da pegada) que fica embaixo de todos os pontos: um plano inclinado com uma
        # curva suave no comprimento (programação linear: encosta no calcanhar, na bola do pé e nos dedos)
        from scipy.optimize import linprog
        def base(x, y):
            yy = (y - 6.0) / 10.0
            return np.stack([np.ones_like(x), x / 10.0, yy, yy * yy], -1)
        Aq = base(x, y)
        res = linprog(-Aq.mean(0), A_ub=Aq, b_ub=z - folga, bounds=[(None, None)] * Aq.shape[1], method='highs')
        c = res.x
        P = base(X, Y) @ c
        P = np.clip(P, lim[0], lim[1])
        if extra is not None:
            P = P + extra(X, Y)
            if macio > 0:
                # onde o relevo bate na pele ele afunda devagar em volta (sem degrau na borda perto dos dedos)
                E = np.clip(P - (D - folga), 0, None)
                E = ndimage.maximum_filter(E, footprint=_disk(int(round(0.6 * macio / st))))
                P = P - ndimage.gaussian_filter(E, macio / st)
        B = np.minimum(P, D - folga)
        self.B = ndimage.gaussian_filter(B, 0.05 / st)
        self.B = np.minimum(self.B, D - folga)
        self.h = h; self.coef = c

    def __call__(self, X, Y):
        X = np.asarray(X, float); Y = np.asarray(Y, float)
        gi = (X - self.xs[0]) / 0.1; gj = (Y - self.ys[0]) / 0.1
        return self.h + ndimage.map_coordinates(self.B, [gi.ravel(), gj.ravel()], order=1, mode='nearest').reshape(X.shape)

    def normal(self, X, Y, e=0.08):
        dzx = (self(X + e, Y) - self(X - e, Y)) / (2 * e)
        dzy = (self(X, Y + e) - self(X, Y - e)) / (2 * e)
        return nrmz(np.stack([-dzx, -dzy, np.ones_like(dzx)], -1))


def sola_mesh(M, so, palm, perfil, R_top, R_lado, R_fundo, sig_top=(1.0, 0.86, 0.66, 0.42, 0.18, 0.0),
              sig_fundo=(0.55, 0.0), z_fundo=None, part=(0, 1, 2)):
    """sola: palmilha (anéis encolhendo até o eixo), parede (perfil [(afastamento para fora, z ou função de zt)] de cima
    para baixo) e fundo plano. perfil[0] = borda da palmilha"""
    n = so.n
    off0 = perfil[0][0]
    # ----- palmilha -----
    G = []
    for k, sg in enumerate(sig_top):
        p2 = so.ring(sg, off=off0 if k == 0 else 0.0) if sg > 0 else so.axis_point(so.out)
        if 0 < sg < 1:
            # anéis de dentro: encolhe o contorno já recuado pela borda
            m = so.axis_point(so.out)
            p2 = m + (so.out + so.nout * off0 - m) * sg
        z = palm(p2[:, 0], p2[:, 1])
        G.append(np.c_[p2, z])
    G = np.array(G)
    Nt = palm.normal(G[..., 0], G[..., 1])
    M.add_grid(G, uv_plano(R_top, G[..., 0], G[..., 1]), N=Nt, closed=True, part=part[0])
    zt = G[0, :, 2]
    # ----- parede (com emenda da textura: a última coluna repete a primeira) -----
    W = []
    for (off, zf) in perfil:
        p2 = so.out + so.nout * off
        z = zf(zt) if callable(zf) else np.full(n, zf)
        W.append(np.c_[p2, z])
    W = np.array(W)
    Wc = np.concatenate([W, W[:, :1]], 1)
    # normais: no plano, para fora, inclinadas pelo perfil
    Nw = grid_normals(W, closed=True)
    if (Nw[..., :2] * so.nout[None]).sum() < 0:
        Nw = -Nw
    Nw = np.concatenate([Nw, Nw[:, :1]], 1)
    plen = np.r_[0, np.cumsum(np.linalg.norm(np.diff(W, axis=0), axis=2).mean(1))]
    UVw = np.zeros(Wc.shape[:2] + (2,))
    UVw[..., 0] = rx(R_lado, np.r_[so.s, 1.0][None, :])
    UVw[..., 1] = ry(R_lado, (plen / plen[-1])[:, None])
    M.add_grid(Wc, UVw, N=Nw, part=part[1])
    # ----- fundo -----
    offb = perfil[-1][0]
    F = []
    for k, sg in enumerate((1.0,) + tuple(sig_fundo)):
        m = so.axis_point(so.out)
        p2 = m + (so.out + so.nout * offb - m) * sg
        z = z_fundo(p2[:, 0], p2[:, 1]) if z_fundo is not None else np.zeros(n)
        F.append(np.c_[p2, z])
    F = np.array(F)
    Nf = np.zeros_like(F); Nf[..., 2] = -1
    M.add_grid(F, uv_plano(R_fundo, F[..., 0], F[..., 1]), N=Nf, closed=True, part=part[2])
    return G, W, F, plen / plen[-1]


def relaxa_tira(sdf, A, B, dist, lift, n=40, iters=500, tens=0.35, plano=None, off=0.0, abraca=0.0):
    """tira esticada de A até B por cima da pele: começa por fora (levantada por lift) e a tensão puxa contra a pele,
    que empurra para ficar a dist cm dela (off = quanto a pele está inflada: a meia). plano = (normal, ponto): a tira
    fica nesse plano"""
    t = np.linspace(0, 1, n)
    P = A[None] * (1 - t[:, None]) + B[None] * t[:, None] + np.asarray(lift)[None] * np.sin(np.pi * t)[:, None]
    def proj(P):
        if plano is None:
            return P
        nn, p0 = plano
        return P - nn[None] * ((P - p0) @ nn)[:, None]
    P = proj(P)
    for it in range(iters):
        Q = P.copy()
        Q[1:-1] = P[1:-1] + tens * (0.5 * (P[:-2] + P[2:]) - P[1:-1])
        P = Q
        d = sdf(P) - off; g = sdf.grad(P)
        if plano is not None:
            g = g - plano[0][None] * (g @ plano[0])[:, None]
        g = nrmz(g)
        bad = d < dist
        P[bad] += g[bad] * (dist - d[bad])[:, None]
        if abraca > 0:                  # faixa acolchoada: chega perto da pele (sem passar da distância)
            far = (~bad) & (d < dist + 2.5)
            P[far] -= g[far] * (abraca * (d[far] - dist))[:, None]
        P = proj(P)
        P[0] = A; P[-1] = B
        if it % 5 == 4:
            P = resample(P, n)
    return P


def resample(P, n):
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    t = np.linspace(0, L[-1], n)
    return np.stack([np.interp(t, L, P[:, k]) for k in range(3)], 1)


def resample_curva(P, n, k=1.2):
    """reamostra com mais pontos nas curvas: parâmetro = comprimento + k * ângulo de giro (cm por radiano)"""
    d = np.diff(P, axis=0)
    L = np.linalg.norm(d, axis=1)
    T = d / (L[:, None] + 1e-12)
    ang = np.r_[0, np.arccos(np.clip((T[1:] * T[:-1]).sum(1), -1, 1))]
    ang = np.convolve(ang, [0.25, 0.5, 0.25], mode='same')
    s = np.r_[0, np.cumsum(L + k * ang)]
    t = np.linspace(0, s[-1], n)
    return np.stack([np.interp(t, s, P[:, j]) for j in range(3)], 1)


def tubo(M, path, nrm, half_w, half_t, region, part, perfil=None, u0=0.0, u1=1.0, folga_sdf=None):
    """fita/tubo achatado ao longo de path (n, 3); nrm (n, 3) = direção da grossura; half_w/half_t por ponto ou fixos.
    perfil = pontos (a, b) do corte (a = largura, b = grossura, de -1 a 1), fechado"""
    path = np.asarray(path, float); n = len(path)
    T = nrmz(np.gradient(path, axis=0))
    Nn = nrmz(nrm - T * (nrm * T).sum(1, keepdims=True))
    Bn = np.cross(T, Nn)
    if perfil is None:
        ang = np.linspace(0, 2 * np.pi, 9)[:-1]
        perfil = np.stack([np.cos(ang), np.sin(ang)], 1)
    perfil = np.asarray(perfil, float)
    k = len(perfil)
    hw = np.broadcast_to(np.asarray(half_w, float), (n,)); ht = np.broadcast_to(np.asarray(half_t, float), (n,))
    G = np.zeros((n, k + 1, 3)); NN = np.zeros_like(G)
    for j in range(k + 1):
        a, b = perfil[j % k]
        G[:, j] = path + Bn * (a * hw)[:, None] + Nn * (b * ht)[:, None]
        # normal da elipse/superelipse do corte (aprox.: gradiente de (a/hw)^2 + (b/ht)^2)
        nn = Bn * (a / hw)[:, None] + Nn * (b / ht)[:, None]
        NN[:, j] = nrmz(nn)
    if folga_sdf is not None:
        sdf, fmin = folga_sdf
        flat = G.reshape(-1, 3)
        for _ in range(3):
            d = sdf(flat); g = nrmz(sdf.grad(flat))
            bad = d < fmin
            flat[bad] += g[bad] * (fmin - d[bad])[:, None]
        G = flat.reshape(G.shape)
    ln = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    UV = np.zeros((n, k + 1, 2))
    UV[..., 0] = rx(region, (u0 + (u1 - u0) * ln / max(ln[-1], 1e-6))[:, None])
    UV[..., 1] = ry(region, (np.arange(k + 1) / k)[None, :])
    M.add_grid(G, UV, N=NN, part=part)
    return G


def elipsoide(M, c, ax, region, part, nu=10, nv=7, folga_sdf=None):
    """elipsoide centrado em c com semi-eixos ax (3 vetores); folga_sdf = (sdf, d): achata onde chega perto da pele"""
    ax = [np.asarray(a, float) for a in ax]
    us = np.linspace(0, 2 * np.pi, nu + 1); vs = np.linspace(-np.pi / 2, np.pi / 2, nv)
    G = np.zeros((nv, nu + 1, 3)); NN = np.zeros_like(G)
    la = [np.linalg.norm(a) for a in ax]; ea = [a / l for a, l in zip(ax, la)]
    for j, v in enumerate(vs):
        for i, u in enumerate(us):
            x, y, z = np.cos(v) * np.cos(u), np.cos(v) * np.sin(u), np.sin(v)
            G[j, i] = c + ax[0] * x + ax[1] * y + ax[2] * z
            NN[j, i] = nrmz(ea[0] * x / la[0] + ea[1] * y / la[1] + ea[2] * z / la[2])
    if folga_sdf is not None:
        sdf, fmin = folga_sdf
        flat = G.reshape(-1, 3)
        for _ in range(4):
            d = sdf(flat); g = nrmz(sdf.grad(flat))
            bad = d < fmin
            flat[bad] += g[bad] * (fmin - d[bad])[:, None]
        G = flat.reshape(G.shape)                    # (as normais ficam as do elipsoide: o achatado fica embaixo)
    UV = np.zeros((nv, nu + 1, 2))
    UV[..., 0] = rx(region, (us / (2 * np.pi))[None, :])
    UV[..., 1] = ry(region, ((vs + np.pi / 2) / np.pi)[:, None])
    M.add_grid(G, UV, N=NN, part=part)


def botao(M, c, nrm, r, hgt, region, part, nu=10):
    """botão arredondado (a tira entra na sola) apoiado em c, virado para nrm"""
    n = nrmz(nrm)
    a = nrmz(np.cross(n, [0, 1.0, 0])); b = np.cross(n, a)
    prof = [(r, -0.12), (r, 0.45 * hgt), (0.72 * r, 0.94 * hgt), (0.0, hgt)]
    us = np.linspace(0, 2 * np.pi, nu + 1)
    G = np.zeros((len(prof), nu + 1, 3))
    for j, (rr, zz) in enumerate(prof):
        for i, u in enumerate(us):
            G[j, i] = c + (a * np.cos(u) + b * np.sin(u)) * max(rr, 1e-4) + n * zz
    NN = grid_normals(G[:, :-1], closed=True, hint=lambda Q: Q - c + n * 0.3 * r)
    NN = np.concatenate([NN, NN[:, :1]], 1)
    NN[-1] = n
    UV = np.zeros(G.shape[:2] + (2,))
    UV[..., 0] = rx(region, (us / (2 * np.pi))[None, :])
    UV[..., 1] = ry(region, np.linspace(0, 1, len(prof))[:, None])
    M.add_grid(G, UV, N=NN, part=part)


# ======================= chinelo de dedo =======================
H_DEDO = 1.45           # grossura da sola embaixo da bola do pé (o pé sobe isso)
CAMADA = 0.6            # camada verde de cima (a amarela embaixo fica com o resto)
T_TIRA = 0.34           # grossura das tiras
FOLGA = 0.25            # folga mínima entre as tiras e a pele erguida
# regiões da folha do chinelo de dedo
D_TOPO = (0, 0, 420, 860)
D_FUNDO = (432, 0, 420, 860)
D_LADO = (0, 872, 1024, 40)
D_TIRA = (0, 916, 1024, 48)
D_PINO = (0, 968, 400, 56)
D_BOTAO = (404, 968, 300, 56)
D_NO = (708, 968, 316, 56)
# corte da tira (largura, grossura de -1 a 1): fita de bordas redondas com o meio um pouco mais alto
PERFIL_TIRA = [(1.0, 0.0), (0.78, 0.84), (0.0, 1.06), (-0.78, 0.84), (-1.0, 0.0), (-0.78, -0.84), (0.0, -1.0),
               (0.78, -0.84)]


def sulco_dedao(sdf, h):
    """vão entre o dedão e o segundo dedo, achado na pele: a linha mais funda entre os dois em cima (X = a + b Y)"""
    ys = np.arange(14.8, 18.61, 0.2)
    xs = np.arange(-1.0, 3.01, 0.05)
    X, Y = np.meshgrid(xs, ys)
    zh = sdf.column_high(X, Y, zmin=h - 0.5, zmax=h + 7.0)
    pts = []
    for j, y in enumerate(ys):
        row = zh[j]
        cand = [i for i in range(3, len(xs) - 3) if np.isfinite(row[i]) and row[i] <= row[i - 1] and row[i] <= row[i + 1]
                and row[i] < min(row[i - 3], row[i + 3])]
        if not cand:
            continue
        esper = 0.8 + 0.2 * (y - 15.0)
        i = min(cand, key=lambda i: abs(xs[i] - esper))
        if abs(xs[i] - esper) < 0.9:
            pts.append((y, xs[i], row[i]))
    pts = np.array(pts)
    b, a = np.polyfit(pts[:, 0], pts[:, 1], 1)
    return a, b, pts


def item_dedo(pe):
    h = H_DEDO
    pe.ergue(h)
    sdf = SDF(pe)
    so = Sola(pe, sdf, h, lado=0.62, frente=1.15, tras=0.85, bojo=(5.3, 3.2, 0.42))
    palm = Palmilha(sdf, so, h)
    M = Mesh()
    rt, rb = 0.16, 0.2
    perfil = [(-rt, lambda zt: zt), (-0.045, lambda zt: zt - 0.05), (-0.03, lambda zt: zt - CAMADA + 0.02),
              (0.0, lambda zt: zt - CAMADA - 0.02), (0.0, rb), (-0.06, 0.06), (-rb, 0.0)]
    G, Wl, Fd, vprof = sola_mesh(M, so, palm, perfil, D_TOPO, D_LADO, D_FUNDO)
    # ----- pino entre o dedão e o segundo dedo -----
    a, b, sulco = sulco_dedao(sdf, h)
    Xg = lambda y: a + b * y
    Yj, Yp = 14.55, 15.75
    dist = FOLGA + T_TIRA / 2 + 0.03
    zsk = sdf.column_high(np.array([Xg(Yj)]), np.array([Yj]), zmin=h - 0.5, zmax=h + 8.0)[0]
    J = np.array([Xg(Yj), Yj, zsk + dist])
    nJ = nrmz(sdf.grad(J)[0])
    P0 = np.array([Xg(Yp), Yp, palm(np.array([Xg(Yp)]), np.array([Yp]))[0] - 0.15])
    C = np.array([P0[0], P0[1] - 0.1, J[2] - 1.1])
    tt = np.linspace(0, 1, 8)[:, None]
    post = (1 - tt) ** 2 * P0 + 2 * (1 - tt) * tt * C + tt ** 2 * J
    tubo(M, post, np.tile([1.0, 0, 0], (len(post), 1)), 0.29 - 0.05 * tt[:, 0], 0.2 - 0.03 * tt[:, 0], D_PINO, 4)
    # ----- tiras: do alto do pino, por cima do pé, até os lados da sola -----
    hb = 0.26
    pontas = []
    for lado, y0 in [(-1, 5.4), (1, 5.0)]:
        xe = so.silhueta_x(sdf, y0, lado)
        x = xe + lado * (FOLGA + T_TIRA / 2 + 0.12)
        zb = palm(np.array([x]), np.array([y0]))[0]
        base = np.array([x, y0, zb - 0.02])
        fim = base + np.array([0, 0, hb * 0.8])
        path = relaxa_tira(sdf, J, fim, dist, lift=(2.0 * lado, -1.0, 6.0))
        path = resample(path, 15)
        nr = nrmz(sdf.grad(path))
        tq = np.linspace(0, 1, len(path))
        half_w = 0.48 + 0.24 * ss(0.0, 0.35, tq) - 0.08 * ss(0.8, 1.0, tq)
        tubo(M, path, nr, half_w, T_TIRA / 2, D_TIRA, 3, perfil=PERFIL_TIRA, folga_sdf=(sdf, FOLGA))
        botao(M, base, [0, 0, 1.0], 0.56, hb, D_BOTAO, 5, nu=8)
        pontas.append(path)
    # ----- nó em cima (o pino e as duas tiras saem dele) -----
    fy = nrmz(np.array([0, 1.0, 0]) - nJ * nJ[1])
    fx = np.cross(fy, nJ)
    elipsoide(M, J - nJ * 0.02, [fy * 0.5, fx * 0.56, nJ * 0.22], D_NO, 6, nu=8, nv=6, folga_sdf=(sdf, 0.2))
    info = {"sulco": sulco.tolist(), "J": J.tolist(), "h": h, "perim": so.perim,
            "v_camada": float(0.5 * (vprof[2] + vprof[3])),
            "pegada": {"m": (1 - ss(0.04, 0.45, palm.D)).tolist(), "x0": PX0, "y0": PY0, "st": 0.1}}
    return M, sdf, info


# ======================= slides =======================
H_SLIDE = 2.4           # sola embaixo da bola do pé (o pé sobe isso)
T_MEIA = 0.2            # grossura da meia: o contorno e a faixa dos dois slides são feitos contra o pé de meia (a
                        # mesma forma nos dois; sem meia a faixa fica só um pouco mais folgada)
S_TOPO = (0, 0, 280, 560)
S_FUNDO = (284, 0, 280, 560)
S_MEIA = (568, 0, 456, 700)
S_LADO = (0, 704, 1024, 56)
S_FAIXA = (0, 764, 640, 200)
S_FORRO = (644, 764, 380, 120)
S_FRISO = (644, 888, 380, 40)
FAIXA_Y = (5.7, 13.3)   # costas e frente da faixa (Y embaixo, na sola)
FAIXA_DEITA = (5.0, 11.0)   # quanto os cortes da faixa deitam para trás no alto (graus): costas e frente
R_FRISO = 0.23          # raio do friso das bordas da faixa
FOLGA_FAIXA = 0.3       # folga da faixa por cima do pé de meia


def dobra_dedos(palm):
    """linha da dobra entre a bola do pé e as pontas dos dedos (por baixo): Y = a + b X"""
    D = ndimage.gaussian_filter(np.minimum(palm.D, 2.0), 2)
    pts = []
    for i, x in enumerate(palm.xs):
        if not -1.5 < x < 6.0:
            continue
        sel = (palm.ys > 12.5) & (palm.ys < 18.5)
        col = D[i, sel]
        if np.all(col > 1.9):
            continue
        pts.append((x, palm.ys[sel][np.argmax(col)]))
    pts = np.array(pts)
    b, a = np.polyfit(pts[:, 0], pts[:, 1], 1)
    return a, b


def item_slide(pe, meia=False):
    h = H_SLIDE
    pe.ergue(h)
    sdf = SDF(pe)
    so = Sola(pe, sdf, h, n=50, lado=0.72, frente=1.3, tras=0.95, inflar=T_MEIA, suave=1.1)
    palm0 = Palmilha(sdf, so, h)
    ca, cb = dobra_dedos(palm0)
    def relevo(X, Y):
        din = -dist_poly(X, Y, so.out)
        borda = 0.55 * ss(1.9, 0.42, din) * (1 + 0.3 * ss(so.ymin + 6.0, so.ymin + 1.0, Y))
        miolo = ss(1.0, 2.2, din)                      # ressalto e arco só no miolo: a borda fica com altura igual
        ress = 0.34 * np.exp(-((Y - (ca + cb * X)) / 0.62) ** 2) * miolo
        arco = 0.8 * np.exp(-((X + 1.7) / 1.5) ** 2 - ((Y - 3.8) / 3.6) ** 2) * miolo
        return borda + ress + arco
    palm = Palmilha(sdf, so, h, extra=relevo, lim=(-0.1, 0.5), macio=0.45)
    M = Mesh()
    rr = 0.38
    perfil = [(-rr, lambda zt: zt), (-0.11, lambda zt: zt - 0.1), (0.03, lambda zt: zt - rr - 0.05),
              (0.13, 0.6), (0.07, 0.14), (-0.1, 0.0)]
    G, Wl, Fd, vprof = sola_mesh(M, so, palm, perfil, S_TOPO, S_LADO, S_FUNDO,
                                 sig_top=(1.0, 0.94, 0.84, 0.6, 0.0) if meia else (1.0, 0.94, 0.84, 0.64, 0.34, 0.0),
                                 sig_fundo=(0.6, 0.0))
    # ----- faixa: arcos esticados por cima do pé de meia, um em cada corte (planos que deitam um pouco para trás no
    # alto, acompanhando o peito do pé), da borda de dentro à de fora -----
    K, NS = 7, 17
    tw = lambda w: 0.34 + 0.66 * np.sin(np.pi * w) ** 0.55
    mids = []; nrs = []; pls = []
    for k, y0 in enumerate(np.linspace(FAIXA_Y[0], FAIXA_Y[1], K)):
        w = k / (K - 1)
        al_ = np.radians(FAIXA_DEITA[0] + (FAIXA_DEITA[1] - FAIXA_DEITA[0]) * w)
        pn = np.array([0.0, np.cos(al_), np.sin(al_)])
        am = so.ponto(y0, -1, 0.4); al = so.ponto(y0, 1, 0.4)
        A = np.array([am[0], y0, palm(np.array([am[0]]), np.array([y0]))[0] - 0.25])
        B = np.array([al[0], y0, palm(np.array([al[0]]), np.array([y0]))[0] - 0.25])
        # o plano passa pelo meio das duas pontas
        p0 = 0.5 * (A + B)
        arc = relaxa_tira(sdf, A, B, FOLGA_FAIXA + tw(w) / 2, lift=(0, 0, 7.0), plano=(pn, p0), off=T_MEIA, n=48,
                          abraca=0.08)
        arc = resample_curva(arc, NS)
        T = nrmz(np.gradient(arc, axis=0))
        nn = nrmz(np.cross(T, pn))
        if (nn * sdf.grad(arc)).sum() < 0:
            nn = -nn
        mids.append(arc); nrs.append(nn); pls.append(pn)
    mids = np.array(mids); nrs = np.array(nrs)
    ws = np.linspace(0, 1, K)
    t2 = (tw(ws) / 2)[:, None, None]
    fora = mids + nrs * t2
    dentro = mids - nrs * t2
    s_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(mids[K // 2], axis=0), axis=1))]
    s_ /= s_[-1]
    UV = np.zeros((K, NS, 2))
    UV[..., 0] = rx(S_FAIXA, s_[None, :]); UV[..., 1] = ry(S_FAIXA, ws[:, None])
    Nf = grid_normals(fora, hint=nrs)
    M.add_grid(fora, UV, N=Nf, part=3)
    UV2 = np.zeros((K, NS, 2))
    UV2[..., 0] = rx(S_FORRO, s_[None, :]); UV2[..., 1] = ry(S_FORRO, ws[:, None])
    Nd = grid_normals(dentro, hint=-nrs)
    M.add_grid(dentro, UV2, N=Nd, part=4)
    # friso branco nas duas bordas da faixa (cobre a borda do acolchoado)
    for k, sg in [(0, -1.0), (K - 1, 1.0)]:
        e0 = mids[k] + pls[k] * sg * 0.07
        # o friso segue a faixa (os mesmos pontos, que já ficam mais juntos nas curvas) menos os mais retos
        curv = np.r_[0, np.linalg.norm(np.diff(e0, 2, axis=0), axis=1), 0]
        drop = np.argsort(curv[1:-1])[:NS - 15] + 1             # tira os pontos mais retos (fica com 15)
        keep = np.array([i for i in range(NS) if i not in set(drop)])
        edge = e0[keep]
        ne = nrs[k][keep]
        ang = np.linspace(0, 2 * np.pi, 7)[:-1]
        tubo(M, edge, ne, R_FRISO, R_FRISO, S_FRISO, 5, perfil=np.stack([np.cos(ang), np.sin(ang)], 1))
    info = {"h": h, "perim": so.perim, "v_sola": float(vprof[3] + 0.1 * (vprof[4] - vprof[3])), "dentro": [],
            "pegada": {"m": (1 - ss(0.04, 0.45, palm.D)).tolist(), "x0": PX0, "y0": PY0, "st": 0.1}}
    if meia:
        dentro, im = meia_mesh(M, pe, sdf, so, h)
        info['dentro'] = dentro
        info.update(im)
    return M, sdf, info


# ======================= meia (slide com meia) =======================
MEIA_Z = 17.0           # altura da boca da meia (cm do chão, no pé erguido)
MEIA_RETA = 12.0        # acima disso as voltas da meia são horizontais
NU_MEIA, NV_MEIA = 26, 12


def contorno_2d(F, xs, ys, nivel):
    """linhas de nível (marching squares) de F (len(xs), len(ys)); devolve as polilinhas (n, 2) ligadas"""
    segs = []
    G = F - nivel
    for i in range(len(xs) - 1):
        for j in range(len(ys) - 1):
            c = [G[i, j], G[i + 1, j], G[i + 1, j + 1], G[i, j + 1]]
            if (min(c) > 0) or (max(c) < 0):
                continue
            pts = [(xs[i], ys[j]), (xs[i + 1], ys[j]), (xs[i + 1], ys[j + 1]), (xs[i], ys[j + 1])]
            cr = []
            for a in range(4):
                b = (a + 1) % 4
                if (c[a] < 0) != (c[b] < 0):
                    t = c[a] / (c[a] - c[b])
                    cr.append((pts[a][0] + t * (pts[b][0] - pts[a][0]), pts[a][1] + t * (pts[b][1] - pts[a][1])))
            if len(cr) == 2:
                segs.append((cr[0], cr[1]))
            elif len(cr) == 4:
                segs.append((cr[0], cr[1])); segs.append((cr[2], cr[3]))
    # liga os segmentos pelas pontas
    key = lambda p: (round(p[0], 5), round(p[1], 5))
    adj = {}
    for k, (a, b) in enumerate(segs):
        adj.setdefault(key(a), []).append((k, b)); adj.setdefault(key(b), []).append((k, a))
    usado = np.zeros(len(segs), bool)
    linhas = []
    for k0 in range(len(segs)):
        if usado[k0]:
            continue
        usado[k0] = True
        a, b = segs[k0]
        linha = [a, b]
        for sentido in (0, 1):
            while True:
                cauda = linha[-1] if sentido == 0 else linha[0]
                nxt = None
                for (k, o) in adj.get(key(cauda), []):
                    if not usado[k]:
                        nxt = (k, o); break
                if nxt is None:
                    break
                usado[nxt[0]] = True
                if sentido == 0:
                    linha.append(nxt[1])
                else:
                    linha.insert(0, nxt[1])
        linhas.append(np.array(linha))
    return linhas


def meia_mesh(M, pe, sdf, so, h):
    """meia: superfície a T_MEIA da pele com os vãos dos dedos fechados, em laços de planos inclinados (como o cano de
    uma bota) do pé até a boca; embaixo desce reta para dentro da palmilha; em cima a borda dobra para dentro"""
    st = sdf.step
    ins = sdf.D < 0
    r = int(round(0.6 / st))
    z_, y_, x_ = np.mgrid[-r:r + 1, -r:r + 1, -r:r + 1]
    bola = x_ * x_ + y_ * y_ + z_ * z_ <= r * r
    fech = ndimage.binary_closing(np.pad(ins, r + 1, mode='edge'), structure=bola)[r + 1:-r - 1, r + 1:-r - 1, r + 1:-r - 1]
    dc = (ndimage.distance_transform_edt(~fech) - ndimage.distance_transform_edt(fech)) * st
    Ds = ndimage.gaussian_filter(np.minimum(sdf.D, dc), 0.22 / st)
    ms = sdf.com(Ds)
    tm = T_MEIA
    zb0 = h + 1.2
    # ----- perfil do meio (plano X = xc): costas (calcanhar e canela) e frente (ponta, peito do pé, canela) -----
    xc = 0.5 * (so.e0[0] + so.e1[0])
    ix = (xc - sdf.xs[0]) / st
    sl = np.array([[ms(np.array([[xc, y, z]]))[0] for z in sdf.zs] for y in sdf.ys])
    linhas = contorno_2d(sl, sdf.ys, sdf.zs, tm)
    lin = max(linhas, key=len)                           # o contorno de fora
    # corta nas alturas: só o que está entre zb0 e MEIA_Z, separado em costas (Y menor) e frente
    def ramo(lin, frente):
        # pontos da linha com z entre zb0 e MEIA_Z; a linha é fechada (ou quase): acha o trecho contínuo do lado certo
        z = lin[:, 1]; y = lin[:, 0]
        ok = (z >= zb0) & (z <= MEIA_Z)
        idx = np.where(ok)[0]
        # quebra em trechos contínuos
        tr = np.split(idx, np.where(np.diff(idx) > 1)[0] + 1)
        # junta o primeiro e o último se a linha for fechada
        if len(tr) > 1 and np.linalg.norm(lin[0] - lin[-1]) < 1e-3 and tr[0][0] == 0 and tr[-1][-1] == len(lin) - 1:
            tr = [np.r_[tr[-1], tr[0]]] + tr[1:-1]
        cands = []
        for t in tr:
            seg = lin[t]
            cands.append((seg[:, 0].mean(), seg))
        cands.sort(key=lambda c: c[0])
        seg = cands[-1][1] if frente else cands[0][1]
        if seg[0, 1] > seg[-1, 1]:
            seg = seg[::-1]                              # de baixo para cima
        return seg
    Fp = ramo(lin, True); Bp = ramo(lin, False)
    def ao_longo(seg, n):
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(seg, axis=0), axis=1))]
        t = np.linspace(0, 1, n) ** 1.3 * L[-1]          # mais voltas embaixo (ponta dos dedos e calcanhar)
        return np.stack([np.interp(t, L, seg[:, 0]), np.interp(t, L, seg[:, 1])], 1)
    Fv = ao_longo(Fp, NV_MEIA); Bv = ao_longo(Bp, NV_MEIA)
    Fv[-1, 1] = MEIA_Z; Bv[-1, 1] = MEIA_Z
    # em cima (canela) as voltas ficam retas: a mesma altura atrás e na frente (as listras ficam na horizontal)
    def y_em_z(seg, z):
        k = np.where(seg[:, 1] < MEIA_RETA - 0.5)[0]
        k0 = k[-1] + 1 if len(k) else 0
        zz = np.maximum.accumulate(seg[k0:, 1])
        return np.interp(z, zz + np.arange(len(zz)) * 1e-6, seg[k0:, 0])
    kr = [k for k in range(NV_MEIA) if min(Fv[k, 1], Bv[k, 1]) > MEIA_RETA]
    if kr:
        k0 = kr[0]
        z0 = 0.5 * (Fv[k0, 1] + Bv[k0, 1])
        for k in kr:
            zk = z0 + (MEIA_Z - z0) * (k - k0) / max(1, NV_MEIA - 1 - k0)
            Fv[k] = (y_em_z(Fp, zk), zk); Bv[k] = (y_em_z(Bp, zk), zk)
    ex = np.array([1.0, 0, 0])
    loops = []
    for k in range(NV_MEIA):
        Bk = np.array([xc, Bv[k, 0], Bv[k, 1]]); Fk = np.array([xc, Fv[k, 0], Fv[k, 1]])
        e2 = nrmz(Fk - Bk)
        C = 0.5 * (Bk + Fk)
        loops.append(_laco(ms, tm, C, ex, e2, Bk, Fk))
    # ----- saia: desce reta da primeira volta até dentro da palmilha (cobre as pontas dos dedos e o calcanhar) -----
    L0 = loops[0]
    c0 = L0.mean(0)
    saia = []
    for zz in (h - 0.2,):
        Ls = L0.copy(); Ls[:, 2] = zz
        d2 = nrmz((Ls - c0) * np.array([1, 1, 0]))
        for _ in range(40):
            dd = np.minimum(ms(np.c_[Ls[:, :2], np.full(len(Ls), h + 0.8)]), ms(np.c_[Ls[:, :2], np.full(len(Ls), h + 0.3)]))
            bad = dd < tm
            if not bad.any():
                break
            Ls[bad] += d2[bad] * 0.05
        saia.append(Ls)
    # ----- boca: a borda dobra para dentro, até um pouco dentro da pele -----
    Lt = loops[-1]
    ct = Lt.mean(0)
    lab = Lt - nrmz((Lt - ct) * np.array([1, 1, 0])) * (tm + 0.12) + np.array([0, 0, -0.3])
    rows = [saia[0]] + loops + [Lt + np.array([0, 0, 0.12]) - nrmz((Lt - ct) * np.array([1, 1, 0])) * 0.06, lab]
    G = np.array(rows)                                   # (nv, NU, 3)
    # as faces planas não podem cortar a pele (no tendão de trás a curva é fechada): empurra para fora os vértices
    # das voltas onde o meio das arestas e das faces fica perto da pele
    G[1:len(loops) + 1] = afasta_grade(G[1:len(loops) + 1], sdf, 0.14)
    nv = len(rows)
    Gc = np.concatenate([G, G[:, :1]], 1)
    N0 = grid_normals(G, closed=True)
    out_ = (G - G.mean(1, keepdims=True)) * np.array([1, 1, 0])
    if (N0 * out_).sum() < 0:
        N0 = -N0
    Nc = np.concatenate([N0, N0[:, :1]], 1)
    # textura: u em volta (0 = costas), v pelo comprimento (de baixo até a boca)
    lv = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G, axis=0), axis=2).mean(1))]
    UV = np.zeros(Gc.shape[:2] + (2,))
    UV[..., 0] = rx(S_MEIA, np.linspace(0, 1, NU_MEIA + 1)[None, :])
    UV[..., 1] = ry(S_MEIA, (1 - lv / lv[-1])[:, None])
    M.add_grid(Gc, UV, N=Nc, part=6)
    # pele escondida: a do pé e da canela debaixo da meia (abaixo da boca, com folga)
    hid = pele_escondida(pe, MEIA_Z - 1.0, MEIA_Z - 0.5)
    dentro = [[int(pe.si[k]), int(pe.vi[k])] for k in np.where(hid)[0]]
    zrow = [float(np.mean(r[:, 2])) for r in rows]
    return dentro, {"v_boca": float(lv[-3] / lv[-1]), "comp": float(lv[-1]), "lv": (lv / lv[-1]).tolist(), "zrow": zrow,
                    "perim_boca": float(np.linalg.norm(np.diff(np.vstack([Lt, Lt[:1]]), axis=0), axis=1).sum())}


def afasta_grade(G, sdf, dmin, iters=30):
    """grade fechada em u (nv, nu, 3): empurra os vértices para fora (normal da grade) até que os meios das arestas e
    os centros das faces fiquem a dmin da pele"""
    G = G.copy()
    for _ in range(iters):
        N = grid_normals(G, closed=True)
        out_ = (G - G.mean(1, keepdims=True)) * np.array([1, 1, 0])
        if (N * out_).sum() < 0:
            N = -N
        R = np.roll(G, -1, 1)
        # pontos de teste: meio da aresta em u, em v e centro da face (cada um empurra os seus cantos)
        mid_u = 0.5 * (G + R)
        mid_v = 0.5 * (G[:-1] + G[1:])
        cen = 0.25 * (G[:-1] + R[:-1] + G[1:] + R[1:])
        push = np.zeros(G.shape[:2])
        du = np.clip(dmin - sdf(mid_u.reshape(-1, 3)).reshape(G.shape[:2]), 0, None)
        push = np.maximum(push, du); push = np.maximum(push, np.roll(du, 1, 1))
        dv = np.clip(dmin - sdf(mid_v.reshape(-1, 3)).reshape(mid_v.shape[:2]), 0, None)
        push[:-1] = np.maximum(push[:-1], dv); push[1:] = np.maximum(push[1:], dv)
        dc = np.clip(dmin - sdf(cen.reshape(-1, 3)).reshape(cen.shape[:2]), 0, None)
        for a, b in [(slice(None, -1), 0), (slice(None, -1), 1), (slice(1, None), 0), (slice(1, None), 1)]:
            push[a] = np.maximum(push[a], np.roll(dc, b, 1))
        if push.max() < 1e-3:
            break
        G += N * (push * 0.6)[..., None]
    return G


def pele_escondida(pe, z_esc, z_max):
    """vértices da pele (lista do pé) escondidos: abaixo de z_esc (pé erguido), menos os cantos de triângulos (do corpo e
    dos níveis de detalhe) que o jogo tiraria (dois cantos escondidos) e que passam de z_max (o buraco apareceria acima
    da boca da meia)"""
    z = pe.pr[:, 2]
    hw = np.ones(pe.nw, bool)
    hw[pe.weld[z >= z_esc]] = False                      # soldado: as cópias da emenda de UV andam juntas
    zw = np.full(pe.nw, -99.0); np.maximum.at(zw, pe.weld, z)
    tris = [T for T in (pe.t_raw, pe.t_lod) if len(T)]
    for _ in range(200):
        mudou = False
        for T in tris:
            ok = T >= 0
            W = np.where(ok, pe.weld[np.maximum(T, 0)], 0)
            zc = np.where(ok, zw[W], 99.0)
            hc = ok & hw[W]
            bad = (hc.sum(1) >= 2) & (zc.max(1) > z_max)
            if bad.any():
                j = np.argmax(np.where(hc, zc, -99.0), 1)
                hw[W[bad, j[bad]]] = False
                mudou = True
        if not mudou:
            break
    return hw[pe.weld]


def _laco(ms, tm, C, ex, e2, Bk, Fk, nang=720):
    """volta da meia no plano (C, ex, e2): raios a partir de C até a superfície; reamostrada pelo comprimento em duas
    metades (costas -> lado de fora -> frente, frente -> lado de dentro -> costas)"""
    ang = np.linspace(0, 2 * np.pi, nang, endpoint=False)
    dirs = -np.cos(ang)[:, None] * e2[None] + np.sin(ang)[:, None] * ex[None]
    rs = np.arange(0.0, 22.0, 0.03)
    pts = np.zeros((nang, 3))
    for a in range(nang):
        Q = C[None] + rs[:, None] * dirs[a][None]
        v = ms(Q) - tm
        k = int(np.argmax(v > 0))
        if k == 0:
            k = 1
        r = rs[k - 1] + (rs[k] - rs[k - 1]) * (-v[k - 1]) / (v[k] - v[k - 1] + 1e-12)
        pts[a] = C + r * dirs[a]
    # metade de fora (ângulo 0 -> pi) e de dentro (pi -> 2 pi)
    half = NU_MEIA // 2
    out = []
    for a0, a1 in [(0, nang // 2), (nang // 2, nang)]:
        seg = pts[a0:a1 + 1] if a1 < nang else np.vstack([pts[a0:], pts[:1]])
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(seg, axis=0), axis=1))]
        t = np.linspace(0, L[-1], half + 1)[:-1]
        out.append(np.stack([np.interp(t, L, seg[:, k]) for k in range(3)], 1))
    return np.vstack(out)


def item_slide_meia(pe):
    return item_slide(pe, meia=True)


ITENS = {"dedo": item_dedo, "slide": item_slide, "meia": item_slide_meia}


def main():
    args = {}
    for a in sys.argv[1:]:
        if a.startswith('--') and '=' in a:
            k, v = a[2:].split('=', 1)
            args[k] = v
    dados = json.load(open(args['pe']))
    item = args.get('item', 'dedo')
    out = {"item": item, "sides": {}, "ergue": {}, "dentro": {}, "info": {}}
    infos = []
    for side in ['Left', 'Right']:
        pe = Pe(dados, side)
        M, sdf, info = ITENS[item](pe)
        P, N, UV, F, part = M.arrays()
        T, S = tangents(P, N, UV, F)
        out['sides'][side] = {"pos": np.round(P, 4).ravel().tolist(), "nrm": np.round(N, 4).ravel().tolist(),
                              "uv": np.round(UV / TEX, 5).ravel().tolist(), "tan": np.round(np.c_[T, S], 4).ravel().tolist(),
                              "idx": F.ravel().tolist(), "part": part.tolist()}
        er = [[int(pe.si[k]), int(pe.vi[k]), 0.0, 0.0, round(float(pe.dm[k, 2]), 4)] for k in range(len(pe.si)) if pe.dm[k, 2] > 1e-4]
        out['ergue'][side] = er
        out['dentro'][side] = info.pop('dentro', [])
        infos.append(info)
        out['info'][side] = {k: v for k, v in info.items() if k in ('J', 'h', 'sulco')}
        print(side, 'vértices', len(P), 'triângulos', len(F), 'pele erguida', len(er))
    json.dump(out, open(args['base'], 'w'))
    print('gravado', args['base'])
    if '--sem-textura' not in sys.argv:
        TEXTURAS[item](args.get('tex', '.'), infos)



# ======================= texturas (numpy) =======================
# Relevo: verde = para cima na textura (+v), vermelho = +u; alturas em cm convertidas pelo tamanho real do texel.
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


def fbm2(a, b, freq, octaves, seed):
    P = np.stack([a, b, np.zeros_like(a)], -1)
    tot, amp, s = 0.0, 1.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise3(P, freq * (2.03 ** o), seed + 17 * o)
        s += amp
        amp *= 0.5
    return tot / s


def fbm_cil(u, b, per, freq, octaves, seed):
    """ruído num cilindro (u de 0 a 1 em volta, perímetro per cm; b ao longo): sem emenda em u = 0/1"""
    R = per / (2 * np.pi)
    P = np.stack([R * np.cos(2 * np.pi * u), R * np.sin(2 * np.pi * u), b], -1)
    tot, amp, s = 0.0, 1.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise3(P, freq * (2.03 ** o), seed + 17 * o)
        s += amp
        amp *= 0.5
    return tot / s


def box_blur(h, r):
    """média numa janela (2r+1)^2, com as bordas repetidas"""
    p = np.pad(h, r + 1, mode='edge')
    c = p.cumsum(0).cumsum(1)
    k = 2 * r + 1
    s = c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]
    return s[:h.shape[0], :h.shape[1]] / (k * k)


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


def rgb(*c):
    return np.array(c, float) / 255.0


def region_f(region):
    """coordenadas 0..1 (dentro da margem) de cada pixel da região"""
    x0, y0, w, h = region
    fx = (np.arange(w) + 0.5 - PAD) / (w - 2 * PAD)
    fy = (np.arange(h) + 0.5 - PAD) / (h - 2 * PAD)
    return np.meshgrid(fx, fy)


def region_plano(region):
    """X, Y (cm) de cada pixel de uma região de projeção de cima (palmilha, fundo) e o tamanho do pixel"""
    fx, fy = region_f(region)
    X = PX0 + fx * (PX1 - PX0); Y = PY1 - fy * (PY1 - PY0)
    sx = (PX1 - PX0) / (region[2] - 2 * PAD); sy = (PY1 - PY0) / (region[3] - 2 * PAD)
    return X, Y, sx, sy


def dist_poly(X, Y, poly):
    """distância com sinal (negativa dentro) de cada (X, Y) até o polígono fechado poly (n, 2)"""
    q = np.stack([X.ravel(), Y.ravel()], 1)
    A = poly; Bp = np.roll(poly, -1, 0)
    dmin = np.full(len(q), 1e9); ins = np.zeros(len(q), bool)
    for i in range(len(A)):
        a, b = A[i], Bp[i]; ab = b - a
        tt = np.clip(((q - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
        dmin = np.minimum(dmin, np.linalg.norm(q - (a + tt[:, None] * ab), axis=1))
        cond = (a[1] > q[:, 1]) != (b[1] > q[:, 1])
        xint = a[0] + (q[:, 1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1] + 1e-12)
        ins ^= cond & (q[:, 0] < xint)
    return np.where(ins, -dmin, dmin).reshape(X.shape)


class Folha:
    """folha de 1024 px: cor, relevo e aspereza/metal"""
    def __init__(self):
        self.cor = np.zeros((TEX, TEX, 3)); self.nrm = np.zeros((TEX, TEX, 3)); self.orm = np.zeros((TEX, TEX, 3))
        self.nrm[..., 2] = 1.0
        self.orm[..., 0] = 1.0; self.orm[..., 1] = 0.8

    def pinta(self, region, col, H, rough, sx, sy, wrap=False, metal=None, cav=0.35):
        x0, y0, w, h = region
        c = np.clip((box_blur(H, 3) - H) / 0.03, 0, 1)            # sombra das cavidades
        col = col * (1 - cav * c[..., None])
        self.cor[y0:y0 + h, x0:x0 + w] = np.clip(col, 0, 1)
        self.nrm[y0:y0 + h, x0:x0 + w] = to_normal(H, sx, sy, wrap_x=wrap)
        self.orm[y0:y0 + h, x0:x0 + w, 1] = np.clip(rough, 0.05, 1)
        self.orm[y0:y0 + h, x0:x0 + w, 2] = 0.0 if metal is None else np.clip(metal, 0, 1)

    def grava(self, out_dir, nome):
        from PIL import Image
        Image.fromarray((self.cor * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_cor.png', optimize=True)
        Image.fromarray(((self.nrm * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_relevo.png', optimize=True)
        Image.fromarray((self.orm * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_orm.png', optimize=True)
        print('texturas gravadas:', out_dir + '/' + nome + '_{cor,relevo,orm}.png')


# ----- chinelo de dedo -----
VERDE = rgb(38, 132, 74)
VERDE_ESC = rgb(24, 98, 52)
AMARELO = rgb(246, 200, 40)
AZUL = rgb(28, 84, 190)
AZUL_ESC = rgb(16, 52, 132)


def tex_dedo(out_dir, infos):
    fo = Folha()
    # ----- palmilha: borracha verde com bolinhas, a pegada do pé um pouco mais lisa e escura -----
    X, Y, sx, sy = region_plano(D_TOPO)
    n1 = fbm2(X, Y, 1.3, 3, 3)
    # bolinhas em fileiras desencontradas (0,36 cm)
    per = 0.36
    r_ = (Y / (per * 0.866))
    row = np.floor(r_)
    xo = X / per + 0.5 * (row % 2)
    fx_ = xo - np.floor(xo) - 0.5; fy_ = r_ - row - 0.5
    rr = np.sqrt((fx_ * per) ** 2 + (fy_ * per * 0.866) ** 2)
    bump = np.clip(1 - (rr / 0.11) ** 2, 0, 1) ** 0.5
    gasto = np.zeros_like(X)
    for inf in infos:
        if 'pegada' in inf:
            pg = inf['pegada']
            gasto = np.maximum(gasto, ndimage.map_coordinates(np.array(pg['m']), [(X - pg['x0']) / pg['st'], (Y - pg['y0']) / pg['st']], order=1, mode='constant'))
    gasto = np.clip(gasto, 0, 1)
    H = 0.022 * bump * (1 - 0.6 * gasto) + 0.004 * n1
    col = VERDE[None, None] * (0.95 + 0.1 * (n1 - 0.5))[..., None]
    col = col * (1 - 0.18 * gasto[..., None])
    rough = 0.78 - 0.12 * gasto
    fo.pinta(D_TOPO, col, H, rough, sx, sy)
    # ----- fundo: borracha amarela com cravos (losangos) -----
    X, Y, sx, sy = region_plano(D_FUNDO)
    n1 = fbm2(X, Y, 1.1, 3, 7)
    a_ = (X + Y * 0.55) / 0.9; b_ = (X - Y * 0.55) / 0.9
    lz = np.minimum(np.abs(a_ - np.round(a_)), np.abs(b_ - np.round(b_)))
    sulco = 1 - ss(0.05, 0.11, lz)
    H = -0.05 * sulco + 0.006 * n1
    col = AMARELO[None, None] * (0.93 + 0.12 * (n1 - 0.5))[..., None]
    col = col * (1 - 0.25 * sulco[..., None])
    fo.pinta(D_FUNDO, col, H, 0.82 + 0 * H, sx, sy)
    # ----- lado da sola: verde em cima, amarelo embaixo -----
    fx, fy = region_f(D_LADO)
    vs = infos[0]['v_camada']
    a = fx * infos[0]['perim']; b = fy
    n1 = fbm2(a, b * 3, 2.0, 2, 11)
    verde = 1 - ss(vs - 0.015, vs + 0.015, fy)
    col = VERDE[None, None] * verde[..., None] + AMARELO[None, None] * (1 - verde[..., None])
    col = col * (0.95 + 0.08 * (n1 - 0.5))[..., None]
    H = -0.015 * (1 - ss(0.0, 0.02, np.abs(fy - vs)))
    sx = infos[0]['perim'] / (D_LADO[2] - 2 * PAD); sy = 1.6 / (D_LADO[3] - 2 * PAD)
    fo.pinta(D_LADO, col, H, 0.8 + 0 * H, sx, sy, wrap=True)
    # ----- tiras, pino, botões e nó: borracha azul -----
    for R, L_, W_ in [(D_TIRA, 12.0, 3.4), (D_PINO, 4.5, 1.7), (D_BOTAO, 3.5, 1.0), (D_NO, 3.6, 2.0)]:
        fx, fy = region_f(R)
        a = fx * L_; b = fy * W_
        n1 = fbm2(a, b, 3.0, 2, 19)
        col = AZUL[None, None] * (0.95 + 0.08 * (n1 - 0.5))[..., None]
        H = 0.003 * n1
        if R is D_TIRA:
            # dois frisos finos ao longo da tira, em cima perto das bordas
            fr = np.exp(-((fy - 0.12) / 0.025) ** 2) + np.exp(-((fy - 0.38) / 0.025) ** 2)
            H = H - 0.01 * fr
        fo.pinta(R, col, H, 0.5 + 0 * H, L_ / (R[2] - 2 * PAD), W_ / (R[3] - 2 * PAD))
    fo.grava(out_dir, 'chinelo_dedo')


# ----- slides -----
PAL_SLIDE = {
    "slide": dict(TOPO=rgb(30, 30, 33), LADO=rgb(222, 222, 218), FUNDO=rgb(28, 28, 30), FAIXA=rgb(22, 22, 25),
                  FORRO=rgb(46, 46, 50), FRISO=rgb(240, 240, 236), LINHA=rgb(70, 70, 74), nome="slide_esportivo"),
    "meia": dict(TOPO=rgb(150, 22, 28), LADO=rgb(190, 30, 36), FUNDO=rgb(30, 28, 28), FAIXA=rgb(196, 26, 34),
                 FORRO=rgb(120, 18, 24), FRISO=rgb(240, 240, 236), LINHA=rgb(150, 20, 26), nome="slide_meia"),
}


def tex_slide(out_dir, infos, pal="slide"):
    C = PAL_SLIDE[pal]
    fo = Folha()
    # ----- palmilha: EVA com pontinhos de massagem e a pegada um pouco mais lisa -----
    X, Y, sx, sy = region_plano(S_TOPO)
    n1 = fbm2(X, Y, 1.2, 3, 5)
    per = 0.55
    r_ = Y / (per * 0.866); row = np.floor(r_)
    xo = X / per + 0.5 * (row % 2)
    fx_ = xo - np.floor(xo) - 0.5; fy_ = r_ - row - 0.5
    rr = np.sqrt((fx_ * per) ** 2 + (fy_ * per * 0.866) ** 2)
    nub = np.clip(1 - (rr / 0.13) ** 2, 0, 1) ** 0.6
    gasto = np.zeros_like(X)
    for inf in infos:
        pg = inf['pegada']
        gasto = np.maximum(gasto, ndimage.map_coordinates(np.array(pg['m']), [(X - pg['x0']) / pg['st'], (Y - pg['y0']) / pg['st']], order=1, mode='constant'))
    H = 0.025 * nub * (1 - 0.5 * gasto) + 0.006 * n1
    col = C['TOPO'][None, None] * (0.94 + 0.12 * (n1 - 0.5))[..., None] * (1 - 0.1 * gasto[..., None])
    fo.pinta(S_TOPO, col, H, 0.72 - 0.15 * gasto, sx, sy)
    # ----- fundo: borracha com sulcos em ondas -----
    X, Y, sx, sy = region_plano(S_FUNDO)
    n1 = fbm2(X, Y, 1.0, 3, 9)
    onda = np.sin(2 * np.pi * (Y / 0.9 + 0.25 * np.sin(X * 0.9)))
    sulco = 1 - ss(-0.75, -0.45, onda)
    H = -0.06 * sulco + 0.005 * n1
    col = C['FUNDO'][None, None] * (0.92 + 0.15 * (n1 - 0.5))[..., None] * (1 - 0.3 * sulco[..., None])
    fo.pinta(S_FUNDO, col, H, 0.86 + 0 * H, sx, sy)
    # ----- lado da sola: EVA com um friso no meio, solado embaixo -----
    fx, fy = region_f(S_LADO)
    perim = infos[0]['perim']; vs = infos[0]['v_sola']
    a = fx * perim
    n1 = fbm2(a, fy * 4, 2.0, 2, 13)
    sola = ss(vs - 0.01, vs + 0.01, fy)
    friso = np.exp(-((fy - 0.5 * vs) / 0.012) ** 2)
    H = -0.02 * friso - 0.015 * np.exp(-((fy - vs) / 0.01) ** 2)
    col = C['LADO'][None, None] * (0.96 + 0.06 * (n1 - 0.5))[..., None]
    col = col * (1 - 0.12 * friso[..., None])
    col = col * (1 - sola[..., None]) + C['FUNDO'][None, None] * sola[..., None]
    fo.pinta(S_LADO, col, H, 0.7 + 0.15 * sola, perim / (S_LADO[2] - 2 * PAD), 3.6 / (S_LADO[3] - 2 * PAD), wrap=True)
    # ----- faixa acolchoada: couro sintético com granulado, costura perto das bordas e gomos do acolchoado -----
    fx, fy = region_f(S_FAIXA)
    L_, W_ = 20.0, 7.5
    a = fx * L_; b = fy * W_
    n1 = fbm2(a, b, 6.0, 3, 21)
    n2 = fbm2(a, b, 0.8, 2, 23)
    gomo = 0.5 - 0.5 * np.cos(2 * np.pi * np.clip((b - 0.55) / (W_ - 1.1), 0, 1) * 3)
    cost = np.zeros_like(a)
    for bb in (0.42, W_ - 0.42):
        cost += (1 - ss(0.025, 0.05, np.abs(b - bb))) * (np.mod(a / 0.32, 1.0) < 0.62)
    for bb in (0.55 + (W_ - 1.1) / 3, 0.55 + 2 * (W_ - 1.1) / 3):
        cost += (1 - ss(0.02, 0.045, np.abs(b - bb))) * (np.mod(a / 0.32, 1.0) < 0.62)
    cost = np.clip(cost, 0, 1)
    H = 0.06 * gomo + 0.004 * n1 - 0.02 * cost
    col = C['FAIXA'][None, None] * (0.95 + 0.1 * (n1 - 0.5) + 0.08 * (n2 - 0.5))[..., None]
    col = col * (1 - cost[..., None]) + C['LINHA'][None, None] * cost[..., None]
    fo.pinta(S_FAIXA, col, H, 0.55 + 0.08 * n1, L_ / (S_FAIXA[2] - 2 * PAD), W_ / (S_FAIXA[3] - 2 * PAD), cav=0.5)
    # ----- forro (dentro da faixa): tecido -----
    fx, fy = region_f(S_FORRO)
    a = fx * 20.0; b = fy * 7.5
    tela = 0.5 + 0.5 * np.sin(2 * np.pi * a / 0.22) * np.sin(2 * np.pi * b / 0.22)
    col = C['FORRO'][None, None] * (0.9 + 0.15 * tela)[..., None]
    fo.pinta(S_FORRO, col, 0.006 * tela, 0.9 + 0 * tela, 20.0 / (S_FORRO[2] - 2 * PAD), 7.5 / (S_FORRO[3] - 2 * PAD))
    # ----- friso -----
    fx, fy = region_f(S_FRISO)
    a = fx * 20.0; b = fy * 1.3
    tw_ = 0.5 + 0.5 * np.sin(2 * np.pi * (a + b) / 0.18)
    col = C['FRISO'][None, None] * (0.93 + 0.07 * tw_)[..., None]
    fo.pinta(S_FRISO, col, 0.004 * tw_, 0.6 + 0 * tw_, 20.0 / (S_FRISO[2] - 2 * PAD), 1.3 / (S_FRISO[3] - 2 * PAD))
    if pal == "meia":
        tex_meia(fo, infos)
    fo.grava(out_dir, C['nome'])


MEIA_BRANCO = rgb(238, 238, 234)
MEIA_CINZA = rgb(205, 205, 204)
LISTRA_1 = rgb(196, 26, 34)        # vermelho (o mesmo do slide)
LISTRA_2 = rgb(26, 38, 92)         # azul-marinho


def tex_meia(fo, infos):
    """meia branca de malha: punho canelado com duas listras, calcanhar e ponta um pouco mais acinzentados"""
    inf = infos[0]
    fx, fy = region_f(S_MEIA)
    lv = np.array(inf['lv']); zr = np.array(inf['zrow'])
    v = 1 - fy                                   # 0 embaixo (saia) .. 1 na dobra de dentro da boca
    comp = inf['comp']
    L = v * comp                                 # cm ao longo da meia
    u = fx                                       # 0 = costas, 0.5 = frente
    per_u = 26.0                                 # volta média da meia (cm): só a escala do relevo
    a = u * per_u
    N_COL, N_CAN = 160, 62                       # colunas da malha e do canelado na volta (inteiros: sem emenda)
    # altura (cm) de cada linha da textura: só vale em cima, onde as voltas são horizontais
    k_top = int(np.searchsorted(lv, inf['v_boca'] - 1e-6))
    z = np.interp(v, lv, zr)
    z = np.where(v >= lv[k_top], MEIA_Z + (v - lv[k_top]) / max(1e-6, 1 - lv[k_top]) * 0.5, z)
    acima = np.interp(v, lv[:k_top + 1], zr[:k_top + 1])
    zt = np.where(v <= lv[k_top], acima, MEIA_Z)            # altura até a boca
    d_boca = MEIA_Z - zt                                    # cm abaixo da boca (0 na boca)
    dobra = v > lv[k_top]                                   # a dobra para dentro
    n1 = fbm_cil(u, L, per_u, 3.0, 3, 31)
    n2 = fbm_cil(u, L, per_u, 0.6, 2, 33)
    # malha: pontos em V bem miúdos (meia-malha) e, no punho, canelado vertical
    pv = 0.13
    cu = np.mod(u * N_COL, 1.0) - 0.5; cv = np.mod(L / pv + 0.5 * np.floor(u * N_COL), 1.0) - 0.5
    ponto = np.clip(1 - (cu / 0.48) ** 2, 0, 1) * np.clip(1 - (np.abs(cv) / 0.55) ** 2, 0, 1)
    punho = ss(4.8, 4.2, d_boca)
    can = 0.5 + 0.5 * np.cos(2 * np.pi * u * N_CAN)
    H = (1 - punho) * 0.012 * ponto + punho * (0.03 * can + 0.004 * ponto) + 0.004 * n1
    col = MEIA_BRANCO[None, None] * (0.965 + 0.05 * (n1 - 0.5) + 0.04 * (n2 - 0.5))[..., None]
    col = col * (1 - 0.06 * punho * (1 - can))[..., None]
    # calcanhar e ponta: reforço um pouco mais cinza (na metade de baixo da meia)
    du = np.minimum(np.abs(u - 0.0), np.abs(u - 1.0))
    calc = ss(0.22, 0.12, du) * ss(9.5, 7.5, zt) * (1 - dobra)
    frente = ss(0.25, 0.15, np.abs(u - 0.5)) * ss(0.30, 0.16, v)
    reforco = np.clip(calc + frente, 0, 1)
    col = col * (1 - reforco[..., None]) + (MEIA_CINZA[None, None] * (0.97 + 0.06 * (n1 - 0.5))[..., None]) * reforco[..., None]
    # listras do punho
    for (z0, z1, c) in [(1.0, 1.7, LISTRA_1), (2.15, 2.6, LISTRA_2)]:
        m = ss(z0 - 0.04, z0 + 0.04, d_boca) * ss(z1 + 0.04, z1 - 0.04, d_boca) * (1 - dobra)
        c2 = c[None, None] * (0.95 + 0.08 * (n1 - 0.5))[..., None] * (1 - 0.08 * (1 - can))[..., None]
        col = col * (1 - m[..., None]) + c2 * m[..., None]
    col = col * (1 - 0.12 * dobra[..., None])
    sx = per_u / (S_MEIA[2] - 2 * PAD); sy = comp / (S_MEIA[3] - 2 * PAD)
    fo.pinta(S_MEIA, col, H, 0.92 + 0 * H, sx, sy, wrap=True, cav=0.25)


TEXTURAS = {"dedo": tex_dedo, "slide": tex_slide, "meia": lambda d, i: tex_slide(d, i, "meia")}

if __name__ == '__main__':
    main()
