"""Máscara Onça-Pintada: cara de felino forte e simpática (sobrancelha marcada, ponte do nariz larga, nariz rosado grande,
almofadas do bigode fofas, maçãs largas), dourada com rosetas pretas de verdade (anel quebrado em manchas, miolo mais
escuro e pintinhas dentro), pintas cheias no meio da testa e nas bochechas, focinho e queixo brancos, contorno preto dos
olhos e orelhas redondas (pretas atrás com a mancha branca, creme na frente).

As pintas e rosetas são decalques: cada uma é desenhada no plano tangente da superfície (não estica nos lados do rosto).
As rosetas ficam em lugares escolhidos (espelhados, com o desenho de cada uma sorteado), as pintas pequenas são sorteadas
sem encostar umas nas outras.
"""
import math

import numpy as np

ZA = -5.0

CONTORNO = [(0, 9.35), (12, 9.2), (24, 8.75), (36, 8.1), (46, 7.35), (55, 6.4), (64, 5.0), (73, 3.3), (81, 1.5),
            (88, -0.6), (92, -3.0), (91.5, -5.8), (86, -8.0), (75, -9.5), (60, -10.4), (40, -11.1), (20, -11.6),
            (0, -11.9)]

# cores (sRGB 0-1)
OURO = np.array([0.90, 0.575, 0.18])
OURO_CLARO = np.array([0.97, 0.8, 0.5])
OURO_ESC = np.array([0.72, 0.38, 0.09])
MIOLO = np.array([0.8, 0.45, 0.12])
CREME = np.array([0.99, 0.94, 0.82])
CREME_ESC = np.array([0.86, 0.8, 0.7])
BRANCO = np.array([0.96, 0.94, 0.895])
PRETO = np.array([0.075, 0.055, 0.05])
NARIZ = np.array([0.62, 0.3, 0.28])
NARIZ_ESC = np.array([0.33, 0.15, 0.13])
NARIZ_LUZ = np.array([0.84, 0.52, 0.47])

SOMBRA = np.array([0.24, 0.1, 0.035])
LUZ = np.array([1.0, 0.93, 0.78])

SEMENTE = 2024                                # sorteio do desenho das rosetas e das pintas

P_NARIZ = np.array([0.0, -3.25, 7.0])        # meio do couro do nariz (na frente)

# rosetas (lado esquerdo; o direito é o espelho): s = arco em volta da cabeça (cm, ~x na frente), y (cm), raio de fora
ROSETAS = [(1.9, 6.95, 0.85), (4.4, 7.05, 0.95), (6.9, 6.25, 0.9), (3.4, 4.8, 0.78), (5.9, 4.3, 0.92),
           (8.2, 3.0, 0.98), (9.7, 5.7, 0.85), (10.7, 1.5, 1.05), (12.5, 3.9, 0.9), (12.7, -0.2, 0.9),
           (9.3, -2.1, 0.9), (11.6, -3.0, 1.0), (10.3, -5.5, 0.9), (12.7, -6.0, 0.8), (8.0, -7.1, 0.7)]


# ================================================================ forma
def forma(L, p):
    q = p.copy()
    q[..., 0] = np.abs(p[..., 0])
    # ponte do nariz: larga, sobe do nariz até entre as sobrancelhas
    f = L.sd_cone(L.esc_x(p, 1.45), (0, 0.9, 3.45), (0, -2.85, 5.8), 1.1, 1.2)
    # couro do nariz: placa um pouco saltada na ponta
    f = L.smin(f, L.sd_elip(p, (0, -3.2, 6.37), (1.55, 0.88, 0.74)), 0.35)
    # almofadas do bigode (o vinco no meio fica marcado)
    f = L.smin(f, L.sd_elip(q, (1.75, -4.85, 4.95), (2.25, 1.5, 1.45)), 0.6)
    # lado do focinho: enche entre as almofadas e a bochecha (focinho largo, sem parede de lado)
    f = L.smin(f, L.sd_elip(p, (0, -4.55, 3.7), (3.9, 1.95, 2.1)), 1.0)
    # queixo pequeno atrás das almofadas e a mandíbula
    f = L.smin(f, L.sd_elip(p, (0, -7.1, 4.0), (1.5, 1.1, 1.0)), 0.8)
    f = L.smin(f, L.sd_cone(L.esc_x(p, 1.8), (0, -7.4, 3.4), (0, -10.0, 2.0), 1.3, 1.2), 0.9)
    # maçãs largas e baixas (sem bola)
    f = L.smin(f, L.sd_elip(q, (4.0, -2.6, 1.0), (2.3, 1.9, 1.7)), 1.6)
    # queixada: volume dos lados atrás da maçã (de frente o rosto alarga embaixo)
    f = L.smin(f, L.sd_elip(q, (5.8, -4.3, -0.9), (1.1, 2.4, 2.3)), 1.5)
    # sobrancelhas: crista que sobe para fora
    sob = np.minimum(L.sd_cone(q, (1.2, 1.15, 4.1), (3.05, 2.0, 3.8), 0.78, 0.7),
                     L.sd_cone(q, (3.05, 2.0, 3.8), (5.0, 1.75, 2.75), 0.7, 0.45))
    f = L.smin(f, sob, 0.8)
    return f


def orelha_malha(L, o):
    """orelha redonda com espessura: frente em concha, costas abauladas e a beira grossa ligando as duas. O quadrado
    (s, t) vira um disco (malha elíptica, sem triângulo degenerado na ponta); UV = a orelha vista de frente na faixa de
    baixo da textura (frente à esquerda, costas à direita)"""
    rx, ry, yc = o["w"] * 0.5, o["ry"], o["yc"]
    beira_g = o.get("beira", 0.12)

    def malha(o_, lado, base, up, frente, ns=10, nt=10):
        side = L.nz(np.cross(up, frente)) * -lado
        s = np.linspace(-1, 1, ns)
        t = np.linspace(-1, 1, nt)
        U, V = np.meshgrid(s, t, indexing="ij")
        xd = U * np.sqrt(1 - V ** 2 / 2)
        yd = V * np.sqrt(1 - U ** 2 / 2)
        X = xd * rx * (1 + 0.07 * yd)
        Y = yc + yd * ry
        rho2 = np.clip(xd ** 2 + yd ** 2, 0, 1)
        cup = o["concha"] * (1 - rho2) ** 0.8
        grossa = o["grossura"] * (1 - rho2) ** 0.5 + beira_g
        alto = np.clip(Y / (yc + ry), 0, 1)
        curva = o.get("curva", 0.0) * alto ** 2
        torto = o.get("torto", 0.0) * alto ** 2 * lado

        def P(prof):
            return (base[None, None, :] + side[None, None, :] * (X + torto)[..., None]
                    + up[None, None, :] * Y[..., None] + frente[None, None, :] * (prof + curva)[..., None])
        Pf = P(-cup)
        Pb = P(-cup - grossa)
        Ymin, Ymax = yc - ry, yc + ry
        S = X / (2 * rx * 1.07) + 0.5
        T = (Y - Ymin) / (Ymax - Ymin)
        HC, TEX = L.HC, L.TEX
        sup = L.Superficie()
        for k, (PP, sinal) in enumerate(((Pf, 1.0), (Pb, -1.0))):
            Ng = L.A.normais_grade(PP, np.broadcast_to(frente * sinal, PP.shape))
            uu = 0.004 + 0.492 * S + (0.5 if k == 1 else 0.0)
            vv = (HC + 2 + (TEX - HC - 4) * (1 - T)) / TEX
            Vv, Nv, UVv, I = L.A.grade(PP, Ng, np.stack([uu, vv], -1), False)
            I = L.orienta_fora(Vv, I, Nv)
            cc = np.clip(0.8 + 0.2 * np.clip(Y.ravel() / 1.2 + 0.3, 0, 1), 0, 1)
            sup.add(Vv, Nv, UVv, cc, I)
        # beira: liga a borda da frente à borda das costas (volta do quadrado)
        borda = ([(i, 0) for i in range(ns)] + [(ns - 1, j) for j in range(1, nt)] +
                 [(i, nt - 1) for i in range(ns - 2, -1, -1)] + [(0, j) for j in range(nt - 2, 0, -1)])
        bi = np.array(borda)
        ef = Pf[bi[:, 0], bi[:, 1]]
        eb = Pb[bi[:, 0], bi[:, 1]]
        k = len(bi)
        rad = L.nz(side[None, :] * X[bi[:, 0], bi[:, 1]][:, None] + up[None, :] * (Y[bi[:, 0], bi[:, 1]] - yc)[:, None])
        Vr = np.concatenate([ef, eb])
        Nr = np.concatenate([rad, rad])
        uvb = np.stack([0.004 + 0.492 * S[bi[:, 0], bi[:, 1]], (HC + 2 + (TEX - HC - 4) * (1 - T[bi[:, 0], bi[:, 1]])) / TEX], 1)
        Ir = []
        for i in range(k):
            j = (i + 1) % k
            Ir.append([i, j, k + j])
            Ir.append([i, k + j, k + i])
        Ir = L.orienta_fora(Vr, np.array(Ir), Nr)
        sup.add(Vr, Nr, np.concatenate([uvb, uvb]), 0.85, Ir)
        return sup
    return malha


# ================================================================ decalques (pintas, rosetas)
class Desenho:
    """pontos da superfície pintada e as ferramentas de decalque"""

    def __init__(self, c):
        from scipy.spatial import cKDTree
        self.c = c
        self.P = c.P
        self.n = c.n
        self.a = np.arctan2(c.x, c.z - ZA)
        self.ok = c.d_beira > 0
        self.idx_ok = np.nonzero(self.ok)[0]
        self.kd = cKDTree(self.P[self.idx_ok])
        self.kd_ay = cKDTree(np.stack([self.a[self.idx_ok] * 8.6, c.y[self.idx_ok]], 1))

    def perto(self, p, r):
        return self.idx_ok[self.kd.query_ball_point(p, r)]

    def mais_perto(self, p):
        return self.idx_ok[self.kd.query(p)[1]]

    def em_s(self, s, y):
        """ponto da superfície em (s = arco em volta da cabeça em cm, y)"""
        return self.idx_ok[self.kd_ay.query([s, y])[1]]

    def eixos(self, i0):
        n0 = self.n[i0]
        a0 = self.a[i0]
        t1 = np.array([math.cos(a0), 0.0, -math.sin(a0)])
        t1 = t1 - n0 * (t1 @ n0)
        t1 /= np.linalg.norm(t1)
        t2 = np.cross(n0, t1)
        if t2[1] < 0:
            t2 = -t2
        return t1, t2

    def local(self, i0, ids):
        """coordenadas no plano tangente em volta do ponto i0: (em volta da cabeça, para cima)"""
        n0 = self.n[i0]
        t1, t2 = self.eixos(i0)
        d = self.P[ids] - self.P[i0]
        frente = np.clip((self.n[ids] @ n0 - 0.15) / 0.3, 0, 1)
        return d @ t1, d @ t2, frente


def smooth01(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _polar(dx, dy, s):
    ca, sa = math.cos(s["rot"]), math.sin(s["rot"])
    u = (dx * ca + dy * sa) / s["ex"]
    v = (-dx * sa + dy * ca) / s["ey"]
    return np.hypot(u, v), np.arctan2(v, u)


def _raio(th, s):
    return s["r"] * (1 + s["m2"] * np.sin(2 * th + s["p2"]) + s["m3"] * np.sin(3 * th + s["p3"]))


def roseta(dx, dy, s, aa=0.022):
    """(preto, miolo): anel quebrado em 4-5 manchas grossas em forma de feijão (pontas redondas, grossura e curva
    variando) + miolo escuro + pintinha dentro"""
    rho, th = _polar(dx, dy, s)
    rr = _raio(th, s)
    ca, sa = math.cos(s["rot"]), math.sin(s["rot"])
    u = (dx * ca + dy * sa) / s["ex"]
    v = (-dx * sa + dy * ca) / s["ey"]
    sd = np.full_like(rho, 9.0)
    for (a0, la, w, dr, bojo, fa) in s["manchas"]:
        t = np.mod(th - a0, 2 * math.pi) / la
        dentro = t <= 1.0
        tt = np.clip(t, 0, 1)
        centro = rr * (1 + dr + bojo * np.sin(math.pi * tt + fa) * 0.5)
        larg = w * (0.72 + 0.28 * np.sin(math.pi * tt)) * (1 + 0.18 * np.sin(2 * math.pi * tt + 2 * fa))
        d = np.where(dentro, np.abs(rho - centro) - 0.5 * larg, 9.0)
        # pontas redondas
        for te in (0.0, 1.0):
            ang = a0 + la * te
            re = _raio(np.array(ang), s) * (1 + dr + bojo * math.sin(math.pi * te + fa) * 0.5)
            we = w * 0.72 * (1 + 0.18 * math.sin(2 * math.pi * te + 2 * fa))
            d = np.minimum(d, np.hypot(u - re * math.cos(ang), v - re * math.sin(ang)) - 0.5 * we)
        sd = np.minimum(sd, d)
    preto = smooth01(aa, -aa, sd)
    miolo = smooth01(0.04, -0.04, rho - rr * 0.95)
    for (px, py, pr) in s["pintinhas"]:
        d = np.hypot(dx - px, dy - py) - pr
        preto = np.maximum(preto, smooth01(aa, -aa, d))
    return preto, miolo


def pinta(dx, dy, s, aa=0.022):
    rho, th = _polar(dx, dy, s)
    sd = rho - _raio(th, s)
    for (ox, oy, rr) in s.get("bolhas", ()):
        sd = np.minimum(sd, np.hypot(dx - ox, dy - oy) - rr)
    return smooth01(aa, -aa, sd)


def sorteia_roseta(rng, R):
    w = R * rng.uniform(0.3, 0.38)
    r = R - 0.5 * w
    k = int(rng.choice([4, 5, 5, 6]))
    gaps = (rng.uniform(0.25, 0.75, k) * w + 0.5 * w) / r       # vão entre as manchas (em ângulo, conta as pontas)
    total = 2 * math.pi - gaps.sum()
    las = total * rng.dirichlet(np.full(k, 2.5))
    a = rng.uniform(0, 2 * math.pi)
    manchas = []
    for i in range(k):
        manchas.append((a, las[i], w * rng.uniform(0.75, 1.3), rng.uniform(-0.07, 0.07), rng.uniform(-0.16, 0.16),
                        rng.uniform(0, 6.3)))
        a += las[i] + gaps[i]
    pint = []
    sorte = rng.random()
    ri = r - 0.5 * w
    if sorte < 0.6:
        ang = rng.uniform(0, 2 * math.pi)
        rad = rng.uniform(0.1, 0.35) * ri
        pint.append((rad * math.cos(ang), rad * math.sin(ang), rng.uniform(0.1, 0.14) * R))
    return dict(r=r, ex=rng.uniform(1.0, 1.2), ey=1.0, rot=rng.uniform(0, math.pi),
                m2=rng.uniform(0.05, 0.13), m3=rng.uniform(0.04, 0.1), p2=rng.uniform(0, 6.3),
                p3=rng.uniform(0, 6.3), manchas=manchas, pintinhas=pint)


def sorteia_pinta(rng, R):
    bol = []
    for _ in range(int(rng.choice([0, 0, 1, 1, 2]))):
        ang = rng.uniform(0, 2 * math.pi)
        bol.append((math.cos(ang) * R * 0.55, math.sin(ang) * R * 0.55, R * rng.uniform(0.45, 0.65)))
    k = 1.0 / (1.0 + 0.18 * len(bol))
    return dict(r=R * k, ex=rng.uniform(1.0, 1.3), ey=1.0, rot=rng.uniform(0, math.pi),
                m2=rng.uniform(0.04, 0.14), m3=rng.uniform(0.03, 0.1), p2=rng.uniform(0, 6.3),
                p3=rng.uniform(0, 6.3), bolhas=[(ox * k, oy * k, rr * k) for ox, oy, rr in bol])


# ================================================================ o bicho
def bicho(L):
    cache = {}

    def solido(p):
        return forma(L, p)

    def zonas(c):
        if "zonas" in cache:
            return cache["zonas"]
        x, y, z = c.x, c.y, c.z
        ax = np.abs(x)
        ru = L.fbm(c.P, 1.3, 3, 21)
        ru2 = L.fbm(c.P, 3.2, 2, 33)
        # branco: almofadas do bigode (pela forma delas), o meio embaixo do nariz e o queixo
        alm = np.hypot((ax - 1.75) / 2.45, (y + 4.9) / 1.66)
        meio = np.maximum(ax - 1.2, np.abs(y + 4.6) - 0.9)
        qx = np.hypot(ax / 2.3, np.clip(-y - 7.2, 0, 9) / 1.5)
        qx = np.where(y > -5.6, 9.0, qx)
        b1 = L.smooth(0.12, -0.1, np.minimum(np.minimum(alm - 1.0, meio * 0.5), qx - 1.0) + 0.07 * ru + 0.04 * ru2)
        bran = b1
        # creme em volta dos olhos: lua embaixo e mancha em cima do canto de dentro
        creme = np.zeros(c.N)
        for o in c.olhos:
            dxo = (x - o[0]) * np.sign(o[0])
            dyo = y - o[1]
            baixo = L.smooth(1.0, 0.8, np.hypot((dxo - 0.1) / 2.0, (dyo + 0.45) / 1.1) + 0.05 * ru2)
            cima = L.smooth(1.0, 0.75, np.hypot((dxo + 0.8) / 0.62, (dyo - 1.0) / 0.4) + 0.05 * ru2) * 0.8
            creme = np.maximum(creme, np.maximum(baixo, cima))
        creme = creme * L.smooth(0.0, 0.25, c.d_olho)
        cache["zonas"] = (bran, creme, ru, ru2)
        return cache["zonas"]

    def pintura(c):
        x, y, z = c.x, c.y, c.z
        bran, creme, ru, ru2 = zonas(c)
        a = np.abs(np.arctan2(x, z - ZA))
        esc = L.smooth(2.5, 8.5, y + 0.6 * ru) * 0.65 + L.smooth(0.95, 1.55, a) * 0.3
        clar = L.smooth(-0.8, -3.6, y + 0.5 * ru) * L.smooth(1.2, 0.7, a) * 0.7
        cor = L.mix(OURO, OURO_ESC, np.clip(esc, 0, 1))
        cor = L.mix(cor, OURO_CLARO, np.clip(clar, 0, 1))
        sela = L.smooth(1.0, 0.25, np.abs(x) - 0.12 * np.clip(y - 1.0, 0, 6) + 0.15 * ru) * L.smooth(-3.0, -1.6, y) \
            * L.smooth(7.5, 4.0, y)
        cor = L.mix(cor, OURO_ESC, sela * 0.35)
        cor = L.mix(cor, OURO_ESC * 0.85, L.smooth(0.9, 0.25, c.d_olho) * 0.35)
        cor = L.mix(cor, CREME, creme)
        cor = L.mix(cor, BRANCO, bran)
        preto, miolo = manchas(c)
        cor = L.mix(cor, MIOLO, miolo * 0.6)
        cor = L.mix(cor, PRETO, preto)
        # garganta: creme dourado embaixo do queixo, clareando para a beira
        garg = L.smooth(-8.9, -10.6, y + 0.3 * ru) * L.smooth(3.9, 2.0, np.abs(x) - 0.3 * np.clip(-y - 9.5, 0, 3))
        cor = L.mix(cor, L.mix(CREME, OURO_CLARO, 0.3), garg * 0.9)
        # luz pintada: em cima mais claro, embaixo mais escuro; beira escurecendo
        ny = c.n[:, 1]
        cor = cor * (0.89 + 0.15 * L.smooth(-0.6, 0.7, ny))[:, None]
        cor = cor * (0.84 + 0.16 * L.smooth(0.0, 0.6, c.d_beira))[:, None]
        return {"cor": cor}

    def manchas(c):
        if "manchas" in cache:
            return cache["manchas"]
        D = Desenho(c)
        bran, creme, ru, ru2 = zonas(c)
        rng = np.random.default_rng(SEMENTE)
        preto = np.zeros(c.N)
        miolo = np.zeros(c.N)
        # rosetas nos lugares escolhidos (e o espelho, um pouco mexido)
        usados, raios = [], []
        for (s_, yy, R) in ROSETAS:
            for lado in (1, -1):
                ds, dy_, f = (0, 0, 1) if lado == 1 else (rng.normal(0, 0.12), rng.normal(0, 0.1), rng.uniform(0.95, 1.05))
                i = D.em_s(lado * (s_ + ds), yy + dy_)
                usados.append(i)
                raios.append(R * f)
                ids = D.perto(c.P[i], R * f * 1.3 + 0.05)
                dx, dy, fr = D.local(i, ids)
                pr, mi = roseta(dx, dy, sorteia_roseta(rng, R * f))
                preto[ids] = np.maximum(preto[ids], pr * fr)
                miolo[ids] = np.maximum(miolo[ids], mi * fr)
        # pintas cheias sorteadas sem encostar (pequenas no meio da testa, crescendo para fora; bochecha e queixo)
        x, y = c.x, c.y
        ax = np.abs(x)
        sx = np.abs(D.a) * 8.6
        livre = D.ok & (x >= -0.05) & (bran < 0.02) & (creme < 0.1) & (c.d_olho > 0.38)
        livre &= ~((ax < 1.2) & (y < 1.95))                        # ponte do nariz limpa
        testa = (y > 1.35) & (sx < 7.5) & (y < 7.9)
        bochecha = (y < -0.85) & (y > -3.6 + 0.12 * np.clip(sx - 3.0, 0, 9)) & (sx > 3.3) & (sx < 7.6)
        queixo = (y < -6.9) & (y > -9.6 + 0.25 * np.clip(sx - 3.0, 0, 9)) & (sx > 3.4) & (sx < 7.4)
        livre &= testa | bochecha | queixo
        cand = np.nonzero(livre)[0]
        cand = cand[rng.permutation(len(cand))[:30000]]
        Pr = np.array([c.P[i] for i in usados])
        Rr = np.array(raios)

        def tam(i):
            p = c.P[i]
            d = math.hypot(p[0], (p[1] - 2.0) * 0.8)
            if p[1] < -0.6:
                return min(0.2 + 0.035 * abs(p[0]), 0.34)
            return min(0.16 + 0.045 * d, 0.36)
        novos = []
        for i in cand:
            p = c.P[i]
            if p[1] > 0 and rng.random() > L.smooth(1.5, 3.1, p[1] - 0.1 * abs(D.a[i]) * 8.6 + 0.4 * ru[i]):
                continue
            R = tam(i)
            # distância medida mais curta ao longo do pelo: as pintas fazem fileiras que saem do nariz
            fl = fluxo(p[None])[0]
            fl = fl - c.n[i] * (fl @ c.n[i])
            fl /= max(np.linalg.norm(fl), 1e-9)
            d = Pr - p
            ao = d @ fl
            tr = np.linalg.norm(d - ao[:, None] * fl[None], axis=1)
            dd = np.hypot(ao * 0.78, tr * 1.22)
            gap = 0.42 if p[1] > 0 else (0.62 if p[1] > -6.5 else 0.95)
            if (dd < (Rr + R) * 1.3 + gap).any():
                continue
            if c.d_olho[i] < R + 0.22:
                continue
            novos.append((i, R, fl))
            Pr = np.vstack([Pr, p])
            Rr = np.append(Rr, R)
            if p[0] > R * 0.7:
                pm = p * np.array([-1, 1, 1]) + rng.normal(0, 0.07, 3) * np.array([1, 1, 0])
                novos.append((D.mais_perto(pm), R * rng.uniform(0.9, 1.1), fl * np.array([-1, 1, 1])))
                Pr = np.vstack([Pr, pm])
                Rr = np.append(Rr, R)
        for i, R, fl in novos:
            ids = D.perto(c.P[i], R * 1.6 + 0.05)
            dx, dy, fr = D.local(i, ids)
            sp = sorteia_pinta(rng, R)
            # alongada ao longo do pelo
            t1, t2 = D.eixos(i)
            sp["rot"] = math.atan2(fl @ t2, fl @ t1) + rng.normal(0, 0.2)
            sp["ex"] = rng.uniform(1.15, 1.45)
            preto[ids] = np.maximum(preto[ids], pinta(dx, dy, sp) * fr)
        limpa = (1 - L.smooth(0.05, 0.4, bran)) * (1 - L.smooth(0.3, 0.8, creme))
        cache["manchas"] = (preto * limpa, miolo * limpa)
        return cache["manchas"]

    def volume(c):
        """sombra nos vincos e luz nas partes altas, pelo raio da superfície borrado em duas escalas"""
        from scipy.ndimage import gaussian_filter
        W, H = len(np.unique(c.u)), len(np.unique(c.v))
        P = c.P.reshape(W, H, 3)
        R = np.hypot(P[..., 0], P[..., 2] - ZA)
        du = np.median(np.linalg.norm(np.diff(P, axis=0), axis=2))
        dv = np.median(np.linalg.norm(np.diff(P, axis=1), axis=2))
        cav1 = gaussian_filter(R, (0.45 / du, 0.45 / dv)) - R
        cav2 = gaussian_filter(R, (1.4 / du, 1.4 / dv)) - R
        cav = (0.6 * cav1 + 0.4 * cav2).ravel()
        som = np.clip(cav * 1.1, 0, 0.38) * L.smooth(0.0, 0.2, c.d_olho)
        luz = np.clip(-cav * 0.65, 0, 0.2)
        # embaixo do focinho e do queixo (virado para baixo) mais escuro
        som = np.maximum(som, L.smooth(-0.2, -0.75, c.n[:, 1]) * 0.22)
        return som, luz

    def risco(c, pts, larg):
        """risco preto que afina nas pontas, no rosto desenrolado (s = arco em volta da cabeça, y)"""
        s = np.arctan2(np.abs(c.x), c.z - ZA) * 8.6
        y = c.y
        best = np.full(c.N, 9.0)
        pts = np.asarray(pts, float)
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            e = b - a
            t = np.clip(((s - a[0]) * e[0] + (y - a[1]) * e[1]) / (e @ e), 0, 1)
            d = np.hypot(s - (a[0] + t * e[0]), y - (a[1] + t * e[1]))
            w = 0.5 * (larg[i] + (larg[i + 1] - larg[i]) * t)
            best = np.minimum(best, d - w)
        return L.smooth(0.022, -0.022, best)

    def detalhe(c):
        x, y, z = c.x, c.y, c.z
        ax = np.abs(x)
        out = []
        bran, creme, ru, ru2 = zonas(c)
        # as pintas por cima de novo, de leve: as pinceladas claras não apagam a pinta (a beira continua com pelo)
        preto, miolo = manchas(c)
        out.append((PRETO, preto * 0.6))
        # risco da bochecha: continua o contorno do olho, sai do canto de fora para trás fazendo uma curva
        r1 = risco(c, [(4.85, 0.32), (5.7, 0.0), (6.7, -0.36), (7.9, -0.56), (9.2, -0.48)],
                   [0.26, 0.4, 0.37, 0.27, 0.0])
        out.append((PRETO, r1 * (1 - L.smooth(0.1, 0.5, bran))))
        # contorno preto dos olhos: amêndoa com os cantos em ponta (o de dentro desce para o nariz, o de fora sobe)
        olho = L.smooth(0.24, 0.16, c.d_olho)
        for o in c.olhos:
            sg = np.sign(o[0])
            dxo = (x - o[0]) * sg - 0.1
            dyo = y - o[1] + 0.02
            ang = math.radians(13.0)
            u_ = dxo * math.cos(ang) + dyo * math.sin(ang)
            v_ = -dxo * math.sin(ang) + dyo * math.cos(ang)
            W = np.where(u_ > 0, 2.25, 2.05)
            H = 1.08
            lim = H * np.clip(1 - (u_ / W) ** 2, 0, 1) ** np.where(v_ > 0, 0.55, 0.8)
            amen = L.smooth(0.025, -0.025, np.abs(v_) - lim) * (np.abs(u_) < W)
            olho = np.maximum(olho, amen)
        lag = risco(c, [(1.45, -0.55), (1.75, -1.0), (2.0, -1.55)], [0.26, 0.16, 0.0])
        out.append((PRETO, np.maximum(olho, lag)))
        # nariz: triângulo de cantos redondos, beira escura, narinas e brilho
        dn = c.P - P_NARIZ
        u = dn[:, 0]
        v = dn[:, 1]
        larg = 1.55 * np.clip((v + 1.1) / 1.75, 0, 1) ** 0.58
        topo = 0.66 - 0.16 * (u / 1.55) ** 2
        tri = np.maximum(np.abs(u) - larg, np.maximum(v - topo, -1.1 - v))
        frente_n = L.smooth(5.6, 6.3, z)
        nar = L.smooth(0.03, -0.03, tri) * frente_n
        cor_n = L.mix(NARIZ, NARIZ_LUZ, L.smooth(-0.3, 0.45, v) * L.smooth(0.9, 0.2, np.abs(u)) * 0.6)
        out.append((cor_n, nar))
        out.append((NARIZ_ESC, L.smooth(0.03, -0.03, tri) * L.smooth(-0.17, -0.07, tri) * frente_n * 0.9))
        narina = L.smooth(0.03, -0.03, np.hypot((ax - 0.6) / 0.32, (v + 0.52 + 0.25 * (ax - 0.6)) / 0.14) - 1)
        out.append((NARIZ_ESC * 0.55, narina * nar))
        # boca: risco do meio descendo do nariz e o lábio embaixo das almofadas
        filtro = L.smooth(0.065, 0.03, ax) * L.smooth(-4.15, -4.3, y) * L.smooth(-5.98, -5.86, y)
        # lábio em "w": desce de cada lado acompanhando a barriga da almofada e sobe um pouco no canto
        t_l = np.clip(ax / 2.9, 0, 1)
        labio_y = -5.9 - 0.3 * np.sin(np.pi * t_l) + 0.12 * L.smooth(2.2, 3.0, ax)
        w_l = 0.075 - 0.025 * t_l
        labio = L.smooth(w_l, w_l - 0.04, np.abs(y - labio_y)) * L.smooth(3.2, 2.75, ax) * L.smooth(4.2, 5.0, z)
        out.append((PRETO, np.maximum(filtro, labio) * 0.95))
        # pintinhas do bigode em fileiras nas almofadas
        bg = np.zeros(c.N)
        for (yy, xs) in ((-4.3, (1.15, 1.75, 2.35)), (-4.8, (1.3, 1.95, 2.6)), (-5.3, (1.5, 2.15))):
            for xx in xs:
                bg = np.maximum(bg, L.smooth(0.1, 0.065, np.hypot(ax - xx, y - yy)))
        out.append((PRETO * 1.5, bg * L.smooth(5.0, 5.6, z) * 0.9))
        som, luz = volume(c)
        # sombra quente: no branco vira bege (não cinza); também a dos cantos fundos
        quente = L.mix(SOMBRA, np.array([0.6, 0.45, 0.3]), bran)
        out.append((quente, som))
        out.append((LUZ, luz))
        out.append((quente, np.clip(0.18 * np.maximum(c.fundo, 0), 0, 0.3)))
        return out

    def densidade(c):
        """menos pinceladas onde a superfície fica de lado para o raio (lá a textura estica e o risco engrossa)"""
        a = np.arctan2(c.x, c.z - ZA)
        rad = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
        k = np.einsum("ij,ij->i", c.n, rad)
        return L.smooth(0.35, 0.75, k)

    def fluxo(P):
        d = P - np.array([0.0, -3.4, 8.0])
        d[:, 2] *= 0.3
        return d

    ore = dict(tipo="redonda", a=43.5, w=4.05, ry=1.98, yc=1.2, abre=19.0, tras=12.0, gira=22.0, concha=0.55,
               grossura=0.35, beira=0.12, desce=0.4, enterra=0.3, curva=0.15,
               fora=OURO * 0.9, dentro=CREME, ponta=PRETO, ponta_frac=0.0)

    def orelha_pintura(S, T, k):
        # volta para a orelha: x no disco, y no disco
        rx, ry, yc = ore["w"] * 0.5, ore["ry"], ore["yc"]
        X = (S - 0.5) * 2 * rx * 1.07
        Y = yc - ry + T * 2 * ry
        yd = (Y - yc) / ry
        xd = X / (rx * (1 + 0.07 * yd))
        rho = np.hypot(xd, yd)
        shp = S.shape + (3,)
        f = lambda cor, al, base: L.mix(base.reshape(-1, 3), cor, np.clip(al, 0, 1).ravel()).reshape(shp)
        if k == 0:
            cor = np.broadcast_to(OURO, shp).copy()
            cor = f(OURO_ESC, L.smooth(0.45, 0.85, rho) * 0.55, cor)
            cor = f(CREME, L.smooth(0.62, 0.46, rho + 0.1 * yd), cor)
            cor = f(CREME * 0.82, L.smooth(0.4, 0.0, rho) * 0.25, cor)
            cor = f(PRETO, L.smooth(0.76, 0.86, rho) * L.smooth(-0.7, -0.25, yd), cor)
        else:
            cor = np.broadcast_to(PRETO * 1.2, shp).copy()
            cor = f(OURO * 0.95, L.smooth(-0.35, -0.6, yd), cor)
            mancha = L.smooth(1.0, 0.85, np.hypot(xd / 0.42, (yd - 0.12) / 0.36))
            cor = f(BRANCO * 0.95, mancha, cor)
        return cor

    ore["pintura"] = orelha_pintura
    ore["malha"] = orelha_malha(L, ore)

    return dict(nome="mascara_onca", solido=solido, emenda=1.0, contorno=CONTORNO, folga=0.55,
                olho="amendoa", olho_w=1.66, olho_h=0.9, olho_incl=12.0, sombra=0.14,
                pintura=pintura, detalhe=detalhe,
                pelo=dict(fluxo=fluxo, densidade=densidade, n=20000, comp=(0.3, 0.75), larg=(0.03, 0.06), alfa=(0.25, 0.5),
                          f_escuro=(0.72, 0.9), f_claro=(1.08, 1.25)),
                orelha=ore)
