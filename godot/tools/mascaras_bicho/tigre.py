"""Máscara Tigre Neon (lendária): tigre esculpido em obsidiana com listras de luz que pulsam, olhos e nariz acesos."""
import math

import numpy as np


# ================================================================ forma
def _acelera(f, lo=(-13.5, -14.0, -7.0), hi=(13.5, 10.5, 13.0), passo=0.5, limite=2.6):
    """o mesmo sólido, mais rápido: uma grade grossa diz onde o sólido está longe (mais de 'limite' cm, onde a emenda
    com a membrana já não muda nada) e lá vale a grade; perto, a conta inteira"""
    from scipy.ndimage import map_coordinates
    lo = np.asarray(lo, float)
    hi = np.asarray(hi, float)
    eixos = [np.arange(lo[k], hi[k] + 1e-6, passo) for k in range(3)]
    G = np.stack(np.meshgrid(*eixos, indexing="ij"), -1)
    grade = f(G.reshape(-1, 3)).reshape(G.shape[:3])

    def g(p):
        p = np.asarray(p, float)
        v = map_coordinates(grade, ((p - lo) / passo).T, order=1, mode="nearest")
        v = v + np.linalg.norm(np.maximum(np.maximum(lo - p, p - hi), 0.0), axis=1)
        perto = v < limite
        if perto.any():
            v[perto] = f(p[perto])
        return v
    return g


# raio da membrana (pele + folga) nos lados do rosto (de 18° a 100° em volta da cabeça, y de -11 a 3), ajustado no
# rosto do personagem (a em graus/100, y em cm/10): base da bochecha e dos tufos, que crescem por cima dela
_MEMB = [((0, 0), 9.1191), ((0, 1), -1.0421), ((0, 2), -0.968), ((0, 3), -0.1001), ((0, 4), -0.4141), ((1, 0), -0.529),
         ((1, 1), 10.0466), ((1, 2), 7.4272), ((1, 3), 4.2439), ((1, 4), -2.171), ((2, 0), -4.6898),
         ((2, 1), -15.6055), ((2, 2), -12.8929), ((2, 3), -5.4587), ((3, 0), 4.4522), ((3, 1), 7.7179),
         ((3, 2), 4.322)]


# o mesmo na metade de cima do rosto (de -62° a 62°, y de 0 a 9; simétrico): base da testa e das sobrancelhas
_MEMB_CIMA = [((0, 0), 8.8829), ((0, 1), 1.7245), ((0, 2), -14.1487), ((0, 3), 37.6801), ((0, 4), -25.6116),
              ((2, 0), -3.2144), ((2, 1), 23.9445), ((2, 2), -22.3729), ((2, 3), -60.4948), ((2, 4), 58.381),
              ((4, 0), 0.5023), ((4, 1), -114.945), ((4, 2), 199.1437), ((4, 3), -76.7186), ((6, 0), 5.7354),
              ((6, 1), 120.4358), ((6, 2), -127.3354)]


def _memb_cima(ad, y):
    a = np.clip(np.abs(ad), 0.0, 62.0) / 100.0
    yy = np.clip(y, 0.0, 9.0) / 10.0
    return sum(c * a ** i * yy ** j for (i, j), c in _MEMB_CIMA)


def _memb(ad, y):
    a = np.clip(ad, 18.0, 100.0) / 100.0
    yy = np.clip(y, -11.0, 3.0) / 10.0
    return sum(c * a ** i * yy ** j for (i, j), c in _MEMB)


def _cil(p):
    """ângulo (graus) em volta do eixo da cabeça, y e distância ao eixo"""
    dz = p[:, 2] + 5.0
    return np.degrees(np.arctan2(p[:, 0], dz)), p[:, 1], np.hypot(p[:, 0], dz)


def _seg2(px, py, a, b):
    """distância de (px, py) ao segmento a-b e a posição t (0..1) ao longo dele"""
    ex, ey = b[0] - a[0], b[1] - a[1]
    t = np.clip(((px - a[0]) * ex + (py - a[1]) * ey) / (ex * ex + ey * ey), 0, 1)
    return np.hypot(px - a[0] - t * ex, py - a[1] - t * ey), t


def _nz(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def _caixa(p, a, b, larg, alt, r, cima=(0.0, 0.0, 1.0)):
    """barra de seção retangular com cantos redondos de a até b; larg e alt (cm) de cada ponta (afina no meio do
    caminho); 'cima' diz para onde fica a face de cima (alt)"""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    e = _nz(b - a)
    lado = _nz(np.cross(cima, e))
    n = np.cross(e, lado)
    q = p - (a + b) * 0.5
    L2 = 0.5 * np.linalg.norm(b - a)
    t = q @ e
    k = np.clip(t / L2 * 0.5 + 0.5, 0, 1)
    hx = 0.5 * (larg[0] + (larg[1] - larg[0]) * k) - r
    hy = 0.5 * (alt[0] + (alt[1] - alt[0]) * k) - r
    d = np.stack([np.abs(q @ lado) - hx, np.abs(q @ n) - hy, np.abs(t) - L2], 1)
    return np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(1), 0) - r


def _tri_sd(x, y, A, B, C):
    """distância com sinal (exata) ao triângulo ABC no plano (< 0 dentro)"""
    P = np.stack([x, y], -1)
    vs = [np.asarray(v, float) for v in (A, B, C)]
    d2 = np.full(x.shape, np.inf)
    e0, e2 = vs[1] - vs[0], vs[0] - vs[2]
    s = np.sign(e0[0] * e2[1] - e0[1] * e2[0])
    lados = []
    for i in range(3):
        p0, p1 = vs[i], vs[(i + 1) % 3]
        e = p1 - p0
        v = P - p0
        t = np.clip((v @ e) / (e @ e), 0, 1)
        pq = v - t[..., None] * e
        d2 = np.minimum(d2, np.einsum("...i,...i->...", pq, pq))
        lados.append(s * (v[..., 0] * e[1] - v[..., 1] * e[0]))
    dentro = (lados[0] > 0) & (lados[1] > 0) & (lados[2] > 0)
    sinal = np.where(dentro, -1.0, 1.0)
    return sinal * np.sqrt(d2)


def _escudo_2d(x, y, w, h_cima, h_baixo, r2):
    """o feitio do escudo no plano dele (x, y; centro na origem): triângulo de cabeça para baixo (largura w em cima,
    borda de cima em h_cima, ponta em -h_baixo) com as três quinas arredondadas no raio r2 (< 0 dentro)"""
    A = (-(0.5 * w - r2), h_cima - r2)
    B = (0.5 * w - r2, h_cima - r2)
    C = (0.0, -h_baixo + r2)
    return _tri_sd(np.asarray(x, float), np.asarray(y, float), A, B, C) - r2


def _escudo(p, c, w, h_cima, h_baixo, esp, r, r2, incl):
    """nariz em escudo: triângulo de cabeça para baixo (largura w em cima, ponta h_baixo cm abaixo do centro, borda de
    cima h_cima acima) de quinas redondas r2, espessura esp com as beiradas da frente e de trás arredondadas no raio r,
    inclinado incl graus (a frente olha um pouco para baixo)"""
    q = p - np.asarray(c, float)
    ca, sa = math.cos(math.radians(incl)), math.sin(math.radians(incl))
    y = q[:, 1] * ca + q[:, 2] * sa
    z = -q[:, 1] * sa + q[:, 2] * ca
    d2 = _escudo_2d(q[:, 0], y, w, h_cima, h_baixo, r2) + r
    w2 = np.stack([d2, np.abs(z) - (0.5 * esp - r)], 1)
    return np.minimum(w2.max(1), 0) + np.linalg.norm(np.maximum(w2, 0), axis=1) - r


def _sup_exata(solido, ad, y, r0=13.6, r1=8.6, passo=0.15, iters=9):
    """ponto da superfície do sólido no raio de cada texel (ângulo ad em volta do eixo da cabeça, altura y), andando
    de fora para dentro e refinando por bisseção; nan onde o raio não bate no sólido entre r0 e r1"""
    a = np.radians(ad)
    sa_, ca_ = np.sin(a), np.cos(a)

    def pt(r_):
        return np.stack([r_ * sa_, y, -5.0 + r_ * ca_], 1)
    fora = np.full(len(a), np.nan)
    for r_ in np.arange(r0, r1, -passo):
        v = solido(pt(np.full(len(a), r_)))
        novo = np.isnan(fora) & (v < 0)
        fora[novo] = r_ + passo
    ok = ~np.isnan(fora)
    hi = np.where(ok, fora, r0)
    lo = hi - passo
    for _ in range(iters):
        mid = 0.5 * (lo + hi)
        dentro = solido(pt(mid)) < 0
        lo = np.where(dentro, mid, lo)
        hi = np.where(dentro, hi, mid)
    P = pt(0.5 * (lo + hi))
    P[~ok] = np.nan
    return P


def _nariz_d(solido, ad, y):
    """o nariz na textura, pelo ponto exato da superfície no raio de cada texel (o raio interpolado da biblioteca ondula
    nas paredes do nariz e deixa a borda serrilhada): devolve (distância 3D do ponto ao escudo, ~0 onde a superfície é
    o nariz; distância à borda do escudo no plano dele, < 0 dentro)"""
    nd = np.full(len(ad), 9.0)
    d2 = np.full(len(ad), 9.0)
    c = np.asarray(NARIZ["c"], float)
    m = (np.abs(ad) < 16.0) & (y > c[1] - 1.9) & (y < c[1] + 1.4)
    if not m.any():
        return nd, d2
    P = _sup_exata(solido, ad[m], y[m])
    ok = ~np.isnan(P[:, 0])
    P[~ok] = 0.0
    q = P - c
    ci, si = math.cos(math.radians(NARIZ["incl"])), math.sin(math.radians(NARIZ["incl"]))
    yl = q[:, 1] * ci + q[:, 2] * si
    nd[m] = np.where(ok, _escudo(P, **NARIZ), 9.0)
    d2[m] = np.where(ok, _escudo_2d(q[:, 0], yl, NARIZ["w"], NARIZ["h_cima"], NARIZ["h_baixo"], NARIZ["r2"]), 9.0)
    return nd, d2


def _arco(L, p, pts, raios, n=5):
    """tubo liso pela curva que passa pelos pontos (Catmull-Rom), com o raio passando pelos valores dados"""
    c = L.A.catmull(np.asarray(pts, float), n)
    rr = np.interp(np.linspace(0, 1, len(c)), np.linspace(0, 1, len(raios)), raios)
    d = np.full(len(p), 1e9)
    for i in range(len(c) - 1):
        d = np.minimum(d, L.sd_cone(p, c[i], c[i + 1], rr[i], rr[i + 1]))
    return d


# nariz em escudo (centro, largura, altura acima e abaixo do centro, espessura, cantos, inclinação)
NARIZ = dict(c=(0.0, -3.0, 6.4), w=3.7, h_cima=0.6, h_baixo=1.1, esp=1.5, r=0.6, r2=0.3, incl=28.0)


# arco da sobrancelha (lado esquerdo): do canto de dentro, perto do nariz, até o lado de fora do olho
SOBRANCELHA = [(0.95, 1.15, 4.2), (2.0, 1.75, 4.15), (3.4, 2.0, 3.65), (4.9, 1.65, 2.55)]


# tufos da bochecha (lado esquerdo, em graus em volta da cabeça e y): da raiz na bochecha até a ponta, que é a ponta do
# contorno; altura da crista (cm) por cima da bochecha
TUFOS = [((56.0, -2.2), (96.0, -3.5), 0.95), ((55.0, -4.7), (97.0, -6.3), 1.0), ((50.0, -7.2), (90.0, -9.0), 0.75)]


def tigre_solido(L, p):
    """cabeça de tigre por cima do rosto: testa larga, sobrancelhas marcadas, ponte larga do nariz, nariz em escudo,
    almofadas do bigode, queixo, bochechas largas que abrem para os lados em tufos de pelo"""
    esp = L.espelha
    ad, y, r = _cil(p)
    aa = np.abs(ad)
    # testa e sobrancelhas (por cima da membrana lisa): dois domos largos com um sulco no meio, como a testa do tigre
    # (cobrem as saliências da pele perto do cabelo), e o arco da sobrancelha por cima de cada olho, mais baixo perto
    # do nariz, caindo seco para o olho e subindo devagar para a testa
    dom = sum(0.8 * np.exp(-0.5 * ((ad - c) / 13.0) ** 2 - 0.5 * ((y - 6.6) / 1.9) ** 2) for c in (-25.0, 25.0))
    # (a região entra e sai da membrana devagar: perto dela a emenda incha a superfície, e um corte curto faria degrau)
    jan = L.smooth(0.6, 3.6, y) * L.smooth(64.0, 40.0, aa)
    rt = _memb_cima(aa, y) - 1.4 + (1.55 + dom) * jan
    # a marca do meio da testa é um cristal em relevo: losango comprido com uma aresta no meio (duas faces que pegam
    # o reflexo)
    t = np.clip((y - CRISTAL[0]) / (CRISTAL[1] - CRISTAL[0]), 0, 1)
    hw = CRISTAL[2] * np.sin(np.pi * t) ** 0.75 + 1e-3
    sc = np.radians(aa) * R_S
    rt = rt + CRISTAL[3] * np.clip(1 - sc / hw, 0, 1) ** 0.9 * np.sin(np.pi * t) ** 0.4 * (sc < hw)
    f = (r - rt) * 0.9
    # sobrancelhas: um arco liso por cima de cada olho (tubo que afina nas pontas), mais baixo perto do nariz
    f = L.smin(f, esp(lambda q: _arco(L, q, SOBRANCELHA, (0.42, 0.56, 0.5, 0.26)))(p), 0.8)
    # ponte do nariz: estreita entre os olhos, alargando até o nariz, de topo chato e lados que descem para as bochechas
    ponte = _caixa(p, (0, 2.4, 3.85), (0, -2.35, 5.9), (1.7, 3.1), (1.6, 1.9), 0.9, cima=(0, 0.45, 1.0))
    f = L.smin(f, ponte, 1.0)
    # base do focinho atrás do nariz (liga a ponte às almofadas, sem poço dos lados do nariz) e o nariz em escudo
    f = L.smin(f, L.sd_elip(p, (0.0, -3.45, 5.05), (2.45, 1.35, 1.4)), 0.8)
    f = L.smin(f, _escudo(p, **NARIZ), 0.55)
    # almofadas do bigode: largas e baixas, unidas no meio por um sulco suave
    alm = L.smin(L.sd_elip(p, (1.38, -4.95, 4.98), (2.05, 1.28, 1.22)),
                 L.sd_elip(p, (-1.38, -4.95, 4.98), (2.05, 1.28, 1.22)), 0.45)
    f = L.smin(f, alm, 0.9)
    # queixo e mandíbula
    f = L.smin(f, L.sd_elip(p, (0, -7.35, 3.95), (1.45, 1.0, 1.0)), 0.6)
    f = L.smin(f, L.sd_cone(L.esc_x(p, 1.75), (0, -7.1, 3.3), (0, -10.0, 1.8), 1.3, 1.2), 0.9)
    # bochechas: por cima da membrana, crescendo devagar do lado do focinho até a beira, com uma crista em cada mecha
    h = 0.1 + 1.55 * L.smooth(28.0, 92.0, aa) ** 1.4
    for raiz, ponta, alt in TUFOS:
        d, t = _seg2(aa, y, raiz, ponta)
        larg = 1.45 - 0.55 * t
        h = h + alt * L.smooth(0.05, 0.6, t) * np.clip(1 - (d / larg) ** 2, 0, 1) ** 1.3
    jan = L.smooth(0.6, -2.8, y) * L.smooth(-11.6, -8.0, y) * L.smooth(10.0, 40.0, aa)
    bo = (r - _memb(aa, y) + 1.4 - (1.4 + h) * jan) * 0.85
    f = L.smin(f, bo, 0.6)
    return f


# ================================================================ orelhas
def orelha_tigre(L, o, lado, base, up, frente, nf=8, nt=10):
    """orelha de tigre grossa e redonda: a seção é um laço fechado (a frente com a concha funda, as costas abauladas e a
    borda redonda), que afina até a ponta. Frente e costas com UV nas duas metades da faixa de baixo da textura (como
    a orelha da biblioteca); as duas metades se encontram na borda com a mesma posição e normal.
    Com o["luz_uv"]: um filete de luz em volta da borda e a pinta de luz nas costas (a pinta clara da orelha do tigre),
    finos por cima da orelha; o UV deles aponta para um texel aceso do casco (dentro do furo do olho, onde a textura
    tem a cor da luz nas duas camadas) e a cor dos vértices apaga as beiradas (o brilho some aos poucos). Com
    o["luz_uv_concha"]: brasa no fundo da concha, com o UV num texel do miolo do nariz (laranja)"""
    lado_v = L.nz(np.cross(up, frente)) * -lado
    h, w = o["h"], o["w"]
    afunda = o.get("afunda", 1.0)
    grossura = o.get("grossura", 1.0)
    concha = o.get("concha", 0.45)

    def ponto(TH, T):
        T = np.clip(T, 0.0, 1.0)
        hw = 0.5 * w * np.sqrt(np.clip(1 - T ** 2.4, 0, 1)) * (1 + 0.1 * np.sin(np.pi * T))
        esp = grossura * (1 - 0.5 * T) * np.sqrt(np.clip(1 - T ** 3, 0, 1)) + 0.02
        cup = concha * np.sin(np.pi * np.clip(T * 1.06, 0, 1)) ** 0.8 * (1 - 0.3 * T)
        s = np.sin(TH)
        D = np.where(s > 0, 0.5 * esp * s - cup * s ** 3, 0.5 * esp * s * (1.0 + 0.25 * (1 - T)))
        X = -np.cos(TH) * hw
        Y = T * (h + afunda) - afunda
        D = D + o.get("curva", 0.0) * T ** 2
        return (base + lado_v * X[..., None] + up * Y[..., None] + frente * D[..., None])

    def normal(TH, T):
        # pelas derivadas (perto da ponta, onde a seção some, vale a de um pouco antes), virada para fora do laço
        Tn = np.clip(T, 0.002, 0.985)
        dth = ponto(TH + 1e-3, Tn) - ponto(TH - 1e-3, Tn)
        dt = ponto(TH, Tn + 1e-3) - ponto(TH, Tn - 1e-3)
        Nn = L.nz(np.cross(dt, dth))
        fora = -np.cos(TH)[..., None] * lado_v + np.sin(TH)[..., None] * frente
        vira = np.einsum("...i,...i->...", Nn, fora) < 0
        Nn[vira] *= -1
        return Nn

    tt = np.sin(np.linspace(0, np.pi / 2, nt))
    sup = L.Superficie()
    for k, (t0, t1) in enumerate(((0.0, np.pi), (np.pi, 2 * np.pi))):
        th = np.linspace(t0, t1, nf + 1)
        TH, T = np.meshgrid(th, tt, indexing="ij")
        P = ponto(TH, T)
        Nn = normal(TH, T)
        S = (1 - np.cos(TH)) / 2
        uu = 0.004 + 0.492 * S + (0.5 if k == 1 else 0.0)
        vv = (L.HC + 2 + (L.TEX - L.HC - 4) * (1 - T)) / L.TEX
        V, N, UV, I = L.A.grade(P, Nn, np.stack([uu, vv], -1), False)
        I = L.orienta_fora(V, I, N)
        # cor dos vértices: o fundo da concha e o pé da orelha um pouco mais escuros
        base_c = 0.7 + 0.3 * L.smooth(0.0, 0.35, T)
        fundo = np.sin(TH) ** 2 * np.sin(np.pi * np.clip(T * 1.06, 0, 1)) if k == 0 else 0.0 * T
        sup.add(V, N, UV, (base_c * (1 - 0.3 * fundo)).ravel(), I)
    uv_luz = o.get("luz_uv")
    if uv_luz is None:
        return sup
    # brilho de brasa no fundo da concha: as mesmas células da frente, afastadas um pouco pela normal (paralelas à
    # orelha, não se cruzam com ela), com a cor dos vértices acesa no meio e apagada na volta
    th = np.linspace(0.0, np.pi, nf + 1)
    TH, T = np.meshgrid(th, tt, indexing="ij")
    S = (1 - np.cos(TH)) / 2
    peso = (np.clip(1 - ((S - 0.5) / 0.34) ** 2, 0, 1) * np.clip(1 - ((T - 0.4) / 0.3) ** 2, 0, 1)) ** 1.3
    usa = (peso[:-1, :-1] + peso[1:, :-1] + peso[:-1, 1:] + peso[1:, 1:]) > 0
    if usa.any():
        Nn = normal(TH, T)
        P = ponto(TH, T) + Nn * 0.03
        idx = np.arange(P.shape[0] * P.shape[1]).reshape(P.shape[:2])
        q = np.stack([idx[:-1, :-1][usa], idx[1:, :-1][usa], idx[1:, 1:][usa], idx[:-1, 1:][usa]], 1)
        I = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        usados = np.unique(I)
        mapa = np.full(P.shape[0] * P.shape[1], -1)
        mapa[usados] = np.arange(len(usados))
        Pv, Nv = P.reshape(-1, 3)[usados], Nn.reshape(-1, 3)[usados]
        I = L.orienta_fora(Pv, mapa[I], Nv)
        sup.add(Pv, Nv, np.tile(np.asarray(o.get("luz_uv_concha", uv_luz), float), (len(Pv), 1)),
                o.get("luz_concha", 0.4) * peso.ravel()[usados], I)
    sobe = 0.025                     # por cima da orelha (cm)
    # filete na borda: sobe por um lado, passa pela ponta e desce pelo outro; três vértices na largura (apagado,
    # aceso, apagado), o do meio em cima da borda
    tl = np.sin(np.linspace(0.18, 1.0, 10) * np.pi / 2)
    lin_th = np.concatenate([np.zeros(len(tl)), np.full(len(tl) - 1, np.pi)])
    lin_t = np.concatenate([tl, tl[::-1][1:]])
    lado_s = np.concatenate([np.ones(len(tl)), -np.ones(len(tl) - 1)])
    dl = 0.55
    TH = np.stack([lin_th + lado_s * dl, lin_th, lin_th - lado_s * dl], 1)
    T = np.stack([lin_t, lin_t, lin_t], 1)
    P = ponto(TH, T)
    Nn = normal(TH, T)
    P = P + Nn * sobe
    cor = np.tile([0.0, o.get("luz_borda", 1.0), 0.0], (len(lin_t), 1))
    V, N, UV, I = L.A.grade(P, Nn, np.broadcast_to(np.asarray(uv_luz, float), P.shape[:2] + (2,)), False)
    I = L.orienta_fora(V, I, N)
    sup.add(V, N, UV, cor.ravel(), I)
    # pinta nas costas: miolo aceso e um anel que apaga
    n = 12
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    c_th, c_t, r_th, r_t = 1.5 * np.pi, 0.42, 0.36, 0.15
    TH = np.concatenate([[c_th], c_th + 0.62 * r_th * np.cos(a), c_th + r_th * np.cos(a)])
    T = np.concatenate([[c_t], c_t + 0.62 * r_t * np.sin(a), c_t + r_t * np.sin(a)])
    P = ponto(TH, T)
    Nn = normal(TH, T)
    P = P + Nn * sobe
    cor = np.concatenate([[1.0], np.full(n, 0.9), np.zeros(n)]) * o.get("luz_pinta", 1.0)
    I = [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        I += [[1 + i, 1 + n + i, 1 + n + j], [1 + i, 1 + n + j, 1 + j]]
    I = L.orienta_fora(P, np.array(I), Nn)
    sup.add(P, Nn, np.tile(np.asarray(uv_luz, float), (len(P), 1)), cor, I)
    return sup


# ================================================================ pintura
# obsidiana quase preta com um toque frio (o pelo vem gravado em traços um pouco mais claros); a luz é âmbar: miolo
# dourado, beira laranja e um halo de brasa em volta (o brilho que vaza na pedra)
OBSID = np.array([0.034, 0.032, 0.042])
OURO = np.array([1.0, 0.82, 0.34])
LARANJA = np.array([1.0, 0.46, 0.07])
BRASA = np.array([0.95, 0.24, 0.03])
OLHO = np.array([1.0, 0.86, 0.38])
BRANCO = np.array([1.0, 0.95, 0.78])
OURO_VELHO = np.array([0.8, 0.56, 0.2])
R_S = 8.6            # cm por radiano no rosto desenrolado (s = ângulo em volta da cabeça x R_S)
CRISTAL = (2.15, 4.45, 0.33, 0.24)   # o cristal da testa: y de baixo, y de cima, meia largura e altura (cm)

# listras de luz (lado esquerdo; o direito é o espelho): pontos (s, y) do meio da listra no rosto desenrolado, largura
# máxima (cm) e o feitio: "fuso" afina nas duas pontas, "pincel" começa redondo e afina até a ponta
LISTRAS = [
    # testa: o fuso do meio (em cima do cristal) e três arcos de cada lado, do meio para as orelhas, o do meio com um
    # galho
    ([(0.0, 2.15), (0.0, 3.3), (0.0, 4.45)], 0.66, "fuso"),
    ([(0.6, 3.2), (1.5, 3.42), (2.35, 3.95), (2.85, 4.6)], 0.42, "pincel"),
    ([(0.45, 4.6), (1.7, 4.88), (2.9, 5.62), (3.55, 6.7)], 0.46, "pincel"),
    ([(2.45, 5.28), (3.25, 5.42), (4.05, 5.85)], 0.22, "pincel"),
    ([(0.7, 6.2), (1.55, 6.45), (2.35, 7.05), (2.75, 7.75)], 0.36, "pincel"),
    # chama em cima da sobrancelha
    ([(1.35, 2.15), (2.6, 2.6), (3.9, 2.65), (5.0, 2.25)], 0.42, "fuso"),
    # têmporas: do canto do olho subindo para trás
    ([(5.7, 3.4), (6.5, 4.15), (7.0, 5.0), (7.2, 5.85)], 0.5, "fuso"),
    ([(6.6, 1.45), (7.7, 1.95), (8.7, 2.9), (9.3, 4.1)], 0.56, "fuso"),
    ([(7.6, -0.45), (8.8, -0.1), (9.9, 0.65), (10.6, 1.65)], 0.5, "fuso"),
    # olho: risco do canto de fora e lágrima do canto de dentro descendo pelo lado do nariz
    ([(5.45, 0.42), (6.35, 0.72), (7.2, 1.2)], 0.3, "pincel"),
    ([(1.62, -0.55), (1.5, -1.45), (1.68, -2.35)], 0.26, "pincel"),
    # bochechas: largas na beira, afinando para o focinho
    ([(13.4, -2.3), (11.0, -2.5), (8.6, -2.05), (6.6, -1.3)], 0.82, "pincel"),
    ([(13.8, -4.7), (11.1, -4.8), (8.4, -4.2), (5.9, -3.3)], 0.88, "pincel"),
    ([(13.1, -7.2), (10.6, -7.0), (8.1, -6.25), (6.0, -5.2)], 0.78, "pincel"),
    # mandíbula
    ([(10.0, -9.2), (8.0, -8.8), (6.1, -8.05)], 0.6, "pincel"),
    ([(7.6, -9.95), (6.1, -10.2), (4.5, -9.95)], 0.42, "pincel"),
]
# boca (no plano do rosto, x e y): o sulco do meio descendo do nariz e as duas curvas embaixo das almofadas
BOCA = [(0.0, -4.12), (0.0, -4.75), (0.16, -5.4), (0.7, -5.92), (1.45, -6.12), (2.2, -6.12), (2.75, -6.02)]


def _listras_d(L, s, y, halo=0.9):
    """distância (cm) até a listra mais perto menos a meia largura dela ali (< 0 dentro da listra)"""
    best = np.full(len(s), 9.0)
    for pts, wmax, feitio in LISTRAS:
        c = L.A.catmull(np.asarray(pts, float), 10)
        t = np.linspace(0, 1, len(c))
        if feitio == "fuso":
            w = wmax * np.sin(np.pi * t) ** 0.7
        else:
            w = wmax * (1 - t) ** 0.85
        lo = c.min(0) - wmax - halo
        hi = c.max(0) + wmax + halo
        m = (s >= lo[0]) & (s <= hi[0]) & (y >= lo[1]) & (y <= hi[1])
        if not m.any():
            continue
        ss, yy = s[m], y[m]
        d = np.full(len(ss), 9.0)
        for i in range(len(c) - 1):
            di, ti = _seg2(ss, yy, c[i], c[i + 1])
            d = np.minimum(d, di - 0.5 * (w[i] + (w[i + 1] - w[i]) * ti))
        best[m] = np.minimum(best[m], d)
    return best


def bicho(L):
    solido = _acelera(lambda p: tigre_solido(L, p))

    def camadas(c):
        """o que acende (listras, olhos, nariz, boca, filete da beira): distâncias e pesos, guardados no ctx (pintura e
        detalhe)"""
        if hasattr(c, "_tigre"):
            return c._tigre
        ad = np.degrees(np.arctan2(c.x, c.z + 5.0))
        s = np.abs(np.radians(ad)) * R_S
        d = _listras_d(L, s, c.y)
        # nariz: onde a superfície exata é o escudo (borda lisa), aceso, com a beirada redonda mais forte e as narinas
        # e o sulco do meio escuros
        ax = np.abs(c.x)
        nd, d2n = _nariz_d(solido, ad, c.y)
        xn = np.abs(12.0 * np.sin(np.radians(ad)))
        narina = L.smooth(1.0, 0.8, np.hypot((xn - 0.6) / 0.34, (c.y + 3.66 + 0.3 * (xn - 0.6)) / 0.13))
        sulco = L.smooth(0.06, 0.025, xn) * L.smooth(-3.5, -3.75, c.y)
        dentro_n = L.smooth(0.07, 0.025, nd)
        nariz = dentro_n * (1 - narina) * (1 - sulco)
        borda_n = dentro_n * L.smooth(-0.42, -0.24, d2n)
        # boca: linha fina, um pouco mais grossa no meio
        cb = L.A.catmull(np.asarray(BOCA, float), 8)
        db = np.full(c.N, 9.0)
        perto = (ax < 3.4) & (c.y < -3.9) & (c.y > -6.6) & (c.z > 3.8)
        for i in range(len(cb) - 1):
            di, ti = _seg2(ax[perto], c.y[perto], cb[i], cb[i + 1])
            tt = (i + ti) / (len(cb) - 1)
            db[perto] = np.minimum(db[perto], di - 0.5 * (0.13 * (1 - tt) ** 0.6 + 0.02))
        pin = L.smooth(0.02, -0.02, db)
        olho = L.smooth(0.26, 0.17, c.d_olho)
        # filete de ouro na beira da máscara (a dobra da beira pega a cor da borda e fica dourada também)
        filete = L.smooth(0.17, 0.11, c.d_beira)
        c._tigre = dict(d=d, nariz=nariz, borda_n=borda_n, pin=pin, olho=olho, filete=filete)
        return c._tigre

    def pintura(c):
        k = camadas(c)
        ru = L.fbm(c.P, 0.7, 3, 11)
        cor = OBSID[None, :] * (1.0 + 0.22 * ru[:, None])
        d = k["d"]
        nucleo = L.smooth(0.025, -0.025, d)
        quente = L.smooth(-0.03, -0.16, d)
        halo = np.exp(-np.maximum(d, 0) / 0.3) * (d > 0)
        luz = BRASA[None, :] * (0.34 * halo)[:, None]
        cor_l = L.mix(L.mix(LARANJA, OURO, quente), BRANCO, L.smooth(-0.14, -0.3, d))
        luz = L.mix(luz, cor_l, nucleo)
        # olhos: aro aceso (a parede do furo pega a mesma cor e brilha para dentro)
        luz = L.mix(luz, OLHO, k["olho"])
        halo_o = np.exp(-np.maximum(c.d_olho - 0.2, 0) / 0.25) * (1 - k["olho"])
        luz = np.maximum(luz, BRASA[None, :] * (0.3 * halo_o)[:, None])
        # nariz aceso por inteiro, mais forte na beirada; a boca; o filete de ouro da beira, aceso de leve
        luz = L.mix(luz, LARANJA * 0.62, k["nariz"])
        luz = L.mix(luz, OURO, np.clip(k["borda_n"], 0, 1) * 0.9)
        luz = L.mix(luz, LARANJA * 0.75, k["pin"])
        luz = np.maximum(luz, OURO[None, :] * (0.3 * k["filete"])[:, None])
        # a pedra perto da luz pega um pouco da cor (vaza no brilho)
        cor = cor + BRASA[None, :] * (0.1 * np.maximum(halo, halo_o))[:, None]
        return {"cor": cor, "luz": luz}

    def detalhe(c):
        k = camadas(c)
        d = k["d"]
        nucleo = L.smooth(0.025, -0.025, d)
        quente = L.smooth(-0.03, -0.16, d)
        out = [(L.mix(L.mix(LARANJA, OURO, quente), BRANCO, L.smooth(-0.14, -0.3, d)), nucleo)]
        out.append((OLHO, k["olho"]))
        out.append((LARANJA * 0.8, k["nariz"]))
        out.append((OURO, np.clip(k["borda_n"], 0, 1) * 0.9))
        out.append((LARANJA, k["pin"]))
        out.append((OURO_VELHO, k["filete"]))
        return out

    def dens_pelo(c):
        ax = np.abs(c.x)
        focinho = L.smooth(3.6, 2.4, ax) * L.smooth(-1.2, -2.2, c.y)
        return (1 - focinho) * L.smooth(0.15, 0.6, c.d_beira) * (0.55 + 0.45 * L.smooth(3.0, 8.0, ax))

    def fluxo(P):
        d = P - np.array([0.0, -3.4, 8.0])
        d[:, 2] *= 0.3
        return d

    def orelha_pintura(S, T, k):
        cor = np.broadcast_to(OBSID, S.shape + (3,)).copy()
        if k == 0:
            lado = np.abs(2 * S - 1)
            dentro = L.smooth(0.62, 0.4, lado) * L.smooth(0.92, 0.7, T)
            cor = cor * (1 + 0.6 * dentro[..., None])
        return cor

    contorno = [(0, 9.0), (10, 8.88), (20, 8.52), (30, 7.95), (40, 7.2), (50, 6.3), (60, 5.25), (70, 3.9),
                (77, 2.4), (82, 0.5), (85, -1.4),
                (96, -3.5), (81, -4.7), (97, -6.3), (81, -7.3), (90, -9.0), (70, -9.7), (54, -10.5), (32, -11.2),
                (0, -11.8)]
    return dict(nome="mascara_tigre", solido=solido, emenda=1.1, contorno=contorno, folga=0.55,
                olho="amendoa", olho_w=1.7, olho_h=0.9, olho_incl=16.0, sombra=0.12, tris=4300,
                pintura=pintura, detalhe=detalhe,
                pelo=dict(fluxo=fluxo, n=9000, comp=(0.25, 0.6), larg=(0.025, 0.045), alfa=(0.2, 0.4), escuro=0.45,
                          f_escuro=(0.55, 0.8), f_claro=(1.45, 1.9), densidade=dens_pelo),
                orelha=dict(tipo="redonda", a=40.0, w=4.4, h=3.7, abre=27.0, tras=12.0, gira=26.0, concha=0.55,
                            grossura=1.1, curva=0.25, afunda=1.2, desce=1.2, enterra=0.35,
                            malha=lambda o, lado, base, up, frente: orelha_tigre(L, o, lado, base, up, frente),
                            # texels acesos e lisos do casco para o brilho das orelhas: o miolo do furo do olho
                            # (dourado) e o miolo do nariz (laranja); conferir se o olho ou o nariz mudarem
                            pintura=orelha_pintura, luz_uv=(0.611, 0.373),
                            luz_uv_concha=(0.4956, 0.4771), luz_concha=0.5))
