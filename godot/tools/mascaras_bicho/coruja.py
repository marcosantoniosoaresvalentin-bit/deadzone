"""Máscara Coruja: disco do rosto em coração (creme no meio, ferrugem na beira) com a gola de penas escuras em relevo
em volta, sobrancelhas brancas em V, olhos grandes cor de âmbar com pálpebra escura, bico curvo e tufos de pena em cima;
penas marrons pintadas em camadas na testa e nos lados.

O relevo (gola, pálpebras, testa) é medido por cima da membrana do casco: a cabeça vem do 1º argumento do gerador
(tools/make_mascaras_bicho.py cabeca.json ...), a mesma que ele usa. Plano do desenho: (s, y), s = ângulo em volta do
eixo da cabeça × S_R (≈ cm no rosto, positivo para a esquerda do personagem)."""
import json
import math
import sys

import numpy as np

S_R = 8.5            # cm por radiano em volta do eixo da cabeça
EMENDA = 0.15        # emenda da membrana com o sólido (o relevo já vem liso)
OLHO = (3.19, 0.0)   # centro do olho no plano (s, y)

# contorno da máscara (ângulo°, y) do lado esquerdo, de cima no meio até embaixo no meio (sobe na raiz do tufo)
CONTORNO = [(0, 7.0), (13, 7.4), (25, 8.2), (34, 9.0), (41, 9.3), (48, 8.95), (56, 7.8), (65, 6.1), (76, 3.7),
            (85, 1.0), (90, -1.8), (89, -4.8), (83, -7.5), (71, -9.5), (52, -10.8), (28, -11.6), (0, -12.2)]

# disco do rosto em coração (s, y) do lado esquerdo: do bico (entre as sobrancelhas) até o queixo
CORACAO = [(0.0, 1.0), (1.2, 2.25), (2.4, 3.5), (3.6, 4.3), (4.9, 4.3), (6.2, 3.45), (7.15, 1.75), (7.6, -0.4),
           (7.45, -2.7), (6.85, -4.7), (5.65, -6.7), (4.05, -8.4), (2.0, -9.6), (0.0, -10.1)]

# bico em tenda: crista arredondada com os lados a ~60° (sem parede em pé nem degrau, a pintura não estica), a altura
# acima do casco ao longo do meio (y, cm) e a inclinação dos lados (mais em pé na ponta)
BICO_ALTURA = [(1.7, -1.0), (0.95, 0.0), (0.4, 0.95), (-0.5, 1.4), (-1.5, 1.57), (-2.4, 1.56), (-3.2, 1.42),
               (-3.85, 1.15), (-4.35, 0.8), (-4.65, 0.45), (-4.9, 0.0), (-5.6, -1.0)]
BICO_LADO = [(0.5, 1.35), (-2.0, 1.45), (-3.6, 1.85), (-4.8, 2.4)]
BICO_CRISTA = 0.42   # raio da crista

# cores (sRGB 0-1)
CREME = np.array([0.99, 0.94, 0.84])
FERRUGEM = np.array([0.88, 0.55, 0.28])
GOLA = np.array([0.2, 0.11, 0.055])
MARROM = np.array([0.52, 0.32, 0.16])
MARROM_ESC = np.array([0.25, 0.14, 0.065])
CAMURCA = np.array([0.84, 0.66, 0.42])
DAMASCO = np.array([0.97, 0.8, 0.58])
BRANCO = np.array([1.0, 0.98, 0.94])
BICO = np.array([0.2, 0.19, 0.21])
BICO_CLARO = np.array([0.5, 0.5, 0.55])
IRIS_DENTRO = np.array([1.0, 0.86, 0.28])
IRIS = np.array([1.0, 0.64, 0.08])
IRIS_FORA = np.array([0.9, 0.4, 0.04])
PALPEBRA = np.array([0.09, 0.06, 0.045])

_CACHE = {}


def _membrana(L, folga):
    """o casco sem o bicho (L.Casco com a cabeça do gerador): r0(a, y) = raio da membrana"""
    chave = ("membrana", folga)
    if chave not in _CACHE:
        cab = _CACHE.get("cabeca")
        if cab is None:
            cab = L.A.Cabeca(json.load(open(sys.argv[1]))["m"], "m")
            _CACHE["cabeca"] = cab
        _CACHE[chave] = L.Casco(cab, {"folga": folga})
    return _CACHE[chave]


def _fechada(L, pts, n=10):
    """curva lisa fechada pelos pontos de controle do lado esquerdo (espelhados para o outro lado)"""
    pc = np.asarray(pts, float)
    lado = np.vstack([pc, (pc * [-1, 1])[::-1][1:-1]])
    ctrl = np.vstack([lado[-1:], lado, lado[:2]])
    return L.A.catmull(ctrl, n)[n:-n]


def _campo(curva, X, Y):
    """distância com sinal (cm, negativa dentro) até a curva fechada e o comprimento ao longo dela do ponto mais perto,
    contado a partir do primeiro ponto da curva para os dois lados (igual dos dois lados do rosto)"""
    import shapely
    from shapely.geometry import Polygon
    pol = Polygon(curva).buffer(0)
    pts = shapely.points(np.ravel(X), np.ravel(Y))
    d = shapely.distance(pol.boundary, pts)
    dentro = shapely.contains_xy(pol, np.ravel(X), np.ravel(Y))
    anel = pol.exterior
    l0 = shapely.line_locate_point(anel, shapely.points(curva[0][0], curva[0][1]))
    rel = np.mod(shapely.line_locate_point(anel, pts) - l0, anel.length)
    ao_longo = np.minimum(rel, anel.length - rel)
    shp = np.shape(X)
    return np.where(dentro, -d, d).reshape(shp), ao_longo.reshape(shp)


def _h(L, a, b, c, seed):
    return L._hash(np.asarray(a, np.int64), np.asarray(b, np.int64), np.full(np.shape(a), c, np.int64), seed)


def _escamas(L, s, t, ds, dt, seed):
    """penas em camadas com a ponta redonda para +t (fileiras desencontradas, as de cima por cima): para cada ponto a
    pena que aparece. Devolve (id -1..1, lx -1..1 na largura, e = cm acima da ponta, som = cm abaixo da beira da pena
    de cima)"""
    n = len(s)
    k0 = np.floor(t / dt).astype(np.int64)
    linhas = []
    for dk in (-2, -1, 0, 1, 2):
        m = k0 + dk
        off = 0.5 * (m & 1)
        ic = np.round(s / ds - off).astype(np.int64)
        be = np.full(n, -1e9)
        bl = np.zeros(n)
        bid = np.zeros(n)
        for di in (-1, 0, 1):
            i = ic + di
            sc = (i + off) * ds + 0.16 * ds * _h(L, m, i, 1, seed)
            tt = (m + 1) * dt + 0.22 * dt * _h(L, m, i, 2, seed)
            R = 0.55 * ds * (1.0 + 0.1 * _h(L, m, i, 3, seed))
            ls = s - sc
            e = tt - 0.8 * (R - np.sqrt(np.maximum(R * R - ls * ls, 0.0))) - t
            e = np.where(np.abs(ls) < R, e, -1e9)
            mel = e > be
            be = np.where(mel, e, be)
            bl = np.where(mel, ls / R, bl)
            bid = np.where(mel, _h(L, m, i, 4, seed), bid)
        linhas.append((be, bl, bid))
    e = np.full(n, -1e9)
    lx = np.zeros(n)
    pid = np.zeros(n)
    som = np.full(n, 9.0)
    achou = np.zeros(n, bool)
    for j in range(1, 5):
        be, bl, bid = linhas[j]
        novo = (~achou) & (be > 0)
        e = np.where(novo, be, e)
        lx = np.where(novo, bl, lx)
        pid = np.where(novo, bid, pid)
        som = np.where(novo, np.maximum(-linhas[j - 1][0], 0.0), som)
        achou |= novo
    return pid, lx, np.maximum(e, 0.0), np.minimum(som, 9.0)


def _pinta_penas(L, base, s, t, ds, dt, seed, franja, escuro, gota=0.5, ru=None, luz=0.38, raq=0.45, faixa=0.0):
    """cor das penas em camadas: base (N,3) com variação por pena, luz macia na ponta (desfiada), a pena mais escura
    em cima, onde a de cima a cobre, raque escura em parte delas e a sombra curta embaixo da ponta da pena de cima"""
    if ru is not None:
        s = s + 0.22 * ds * ru[0]
        t = t + 0.25 * dt * ru[1]
    pid, lx, e, som = _escamas(L, s, t, ds, dt, seed)
    alto = e / dt
    cor = base * (1.0 + 0.08 * pid)[:, None]
    cor = L.mix(cor, cor * np.array([1.07, 0.97, 0.87]), np.clip(pid, 0, 1) * 0.7)
    cor = cor * (1.0 - 0.1 * L.smooth(0.35, 1.2, alto))[:, None]
    cor = cor * (1.0 - faixa * np.exp(-((alto - 0.42) / 0.12) ** 2))[:, None]
    desfia = 0.7 + 0.3 * np.sin(lx * 11.0 + 6.0 * pid)
    cor = L.mix(cor, franja, L.smooth(0.42, 0.0, alto) ** 1.5 * luz * desfia)
    tem = (pid > 1.0 - 2 * gota).astype(float)
    larg = 0.05 + 0.1 * L.smooth(0.3, 1.0, alto) * tem
    raque = L.smooth(larg + 0.08, larg, np.abs(lx)) * L.smooth(0.2, 0.55, alto) * (0.35 + 0.65 * tem)
    cor = L.mix(cor, escuro, raque * raq)
    cor = cor * (1.0 - 0.2 * np.exp(-som / 0.07))[:, None]
    return cor


def bicho(L):
    folga = 0.55
    C0 = _membrana(L, folga)
    coracao = _fechada(L, CORACAO)

    # ---------------------------------------------------------------- relevo por cima da membrana, numa grade (a, y)
    ga = np.radians(np.arange(-102.0, 102.001, 0.5))
    gy = np.arange(12.0, -16.0001, -0.05)
    GA, GY = np.meshgrid(ga, gy, indexing="ij")
    GS = GA * S_R
    AS = np.abs(GS)
    dc, _ = _campo(coracao, GS, GY)
    # gola: crista na beira do coração (mais alta em cima, nas sobrancelhas), parede de dentro mais em pé, por fora
    # desce devagar até o nível da testa
    pico = 0.2
    alt = 0.8 + 0.45 * L.smooth(-2.0, 2.0, GY)
    gola = np.where(dc < pico, alt * L.smooth(-0.8, pico, dc), 0.36 + (alt - 0.36) * L.smooth(pico + 1.8, pico, dc))
    # a testa e os lados de fora do coração ficam um pouco mais altos que o disco (o disco parece fundo) e voltam ao
    # nível da membrana perto dos lados da cabeça
    gola = gola * (1.0 - 0.6 * L.smooth(9.0, 12.5, AS) * (dc > pico))
    # olhos: pálpebra (anel) e o olho abaulado por dentro dela
    do = np.hypot(AS - OLHO[0], GY - OLHO[1])
    palp = 0.4 * np.exp(-((do - 2.04) / 0.27) ** 2)
    olho = 0.3 * L.smooth(2.0, 1.2, do)
    H = np.maximum(gola, palp + olho * (1 - L.smooth(-0.3, 0.2, dc)))
    # monte de penas na raiz de cada tufo
    H = H + 0.35 * np.exp(-((AS - 6.0) / 1.6) ** 2 - ((GY - 8.5) / 1.1) ** 2)
    R0 = C0.r0(GA, GY)
    G = R0 + H - EMENDA
    # o casco sem o bico (a membrana unida ao relevo pela emenda): o bico é o que passa disto
    g = H - 2 * EMENDA
    REL = R0 + np.where(g > EMENDA, g, np.where(g < -EMENDA, 0.0, (EMENDA + g) ** 2 / (4 * EMENDA)))
    a0, da = ga[0], ga[1] - ga[0]
    y0, dy = gy[0], gy[1] - gy[0]

    def relevo(p):
        a = np.arctan2(p[:, 0], p[:, 2] - L.ZA)
        r = np.hypot(p[:, 0], p[:, 2] - L.ZA)
        return r - L.A.bilinear(G, (a - a0) / da, (p[:, 1] - y0) / dy)

    yb = np.array([q[0] for q in BICO_ALTURA])[::-1]
    hb = np.array([q[1] for q in BICO_ALTURA])[::-1]
    yl = np.array([q[0] for q in BICO_LADO])[::-1]
    kl = np.array([q[1] for q in BICO_LADO])[::-1]
    ia0 = (0.0 - a0) / da
    REL0 = L.A.bilinear(REL, np.full(len(gy), ia0), np.arange(len(gy)))       # casco no meio (a = 0) em cada y

    def bico(p):
        """tenda do bico por cima do casco: crista em x = 0, lados descendo até o rosto"""
        y = p[:, 1]
        topo = L.ZA + np.interp((y - y0) / dy, np.arange(len(gy)), REL0) + np.interp(y, yb, hb)
        k = np.interp(y, yl, kl)
        lado = np.sqrt(p[:, 0] ** 2 + BICO_CRISTA ** 2) - BICO_CRISTA
        return (p[:, 2] - topo + k * lado) / np.sqrt(1.0 + k * k)

    def excesso(P):
        """quanto o ponto está acima do casco sem o bico (cm)"""
        a = np.arctan2(P[:, 0], P[:, 2] - L.ZA)
        r = np.hypot(P[:, 0], P[:, 2] - L.ZA)
        return r - L.A.bilinear(REL, (a - a0) / da, (P[:, 1] - y0) / dy)

    def perto_bico(p):
        return (np.abs(p[:, 0]) < 2.0) & (p[:, 1] < 1.8) & (p[:, 1] > -5.8) & (p[:, 2] > 3.0)

    def solido(p):
        f = relevo(p)
        pb = perto_bico(p)
        if pb.any():
            fb = np.full(len(p), 9.0)
            fb[pb] = bico(p[pb])
            f = L.smin(f, fb, 0.3)
        return f

    # ---------------------------------------------------------------- pintura
    def campos(c):
        """medidas de cada ponto da textura (guardadas no ctx: a pintura, as pinceladas e os detalhes usam)"""
        if getattr(c, "_coruja", None) is None:
            a = np.arctan2(c.x, c.z - L.ZA)
            s = a * S_R
            d, ao_longo = _campo(coracao, s, c.y)
            do = np.hypot(np.abs(s) - OLHO[0], c.y - OLHO[1])
            mb = np.zeros(c.N)
            pb = perto_bico(c.P)
            q = c.P[pb]
            ex = excesso(q)
            # escuro só na parte alta da tenda (o pé, com a beira em zigue-zague da malha, fica com a cor do disco),
            # mas descendo até a ponta embaixo
            lim = 0.48 - 0.36 * L.smooth(-3.6, -4.4, q[:, 1])
            mb[pb] = L.smooth(lim, lim + 0.14, ex)
            pe = np.zeros(c.N)
            pe[pb] = L.smooth(0.03, 0.12, ex)
            c._coruja = dict(s=s, d=d, ao_longo=ao_longo, do=do, bico=mb, pe=pe, ru=L.fbm(c.P, 0.8, 3, 21),
                             rs=L.ruido(c.P, 0.45, 41), rt=L.ruido(c.P, 0.45, 43))
        return c._coruja

    def sobrancelha(s, y, d, do):
        """sobrancelha branca: faixa entre a gola do V (e de cima do olho) e a pálpebra, do bico até a beira de fora"""
        ax = np.abs(s)
        perto = L.smooth(-1.7, -1.05, d)
        cima = L.smooth(-0.2, 0.45, y - 0.62 * (ax - 0.2))
        return perto * cima * L.smooth(6.3, 5.0, ax) * L.smooth(2.2, 2.38, do)

    def queixo(s, y, d):
        """penas claras embaixo do bico (o meio mais branco)"""
        return L.smooth(-4.6, -5.6, y) * L.smooth(2.6, 1.0, np.abs(s) - 0.22 * (y + 5.0)) * L.smooth(-0.3, -1.0, d)

    def pintura(c):
        K = campos(c)
        s, y, d, do, ru = K["s"], c.y, K["d"], K["do"], K["ru"]
        ax = np.abs(s)
        # fora do coração: penas marrons em camadas, mais escuras no alto e no V entre as sobrancelhas
        base = L.mix(MARROM, MARROM * 0.82, L.smooth(3.0, 9.0, y + 0.5 * ru))
        base = L.mix(base, MARROM_ESC * 1.3, L.smooth(1.4, 0.2, ax) * L.smooth(-0.5, 2.5, y) * 0.55)
        base = base * (1.0 + 0.1 * ru)[:, None]
        # fileiras em volta do coração (paralelas à gola), as pontas para fora: as penas saem do disco
        fora = _pinta_penas(L, base, K["ao_longo"], d, 1.3, 0.58, 11, CAMURCA, MARROM_ESC, ru=(K["rs"], K["rt"]),
                            luz=0.5, faixa=0.12)
        # disco: damasco no meio, ferrugem perto da gola, creme em volta de cada olho, raios finos
        disco = L.mix(DAMASCO, FERRUGEM, L.smooth(-2.2, -0.25, d + 0.25 * ru))
        disco = L.mix(disco, CREME, L.smooth(3.15, 2.35, do + 0.2 * ru))
        ang = np.arctan2(y - OLHO[1], ax - OLHO[0])
        raio = 0.5 + 0.5 * np.sin(ang * 46 + 2.5 * ru + 0.6 * np.sin(do * 3.0))
        disco = disco * (1.0 - 0.11 * L.smooth(0.5, 1.0, raio) * L.smooth(2.1, 2.6, do))[:, None]
        disco = L.mix(disco, BRANCO, sobrancelha(s, y, d, do))
        disco = L.mix(disco, CREME, queixo(s, y, d) * 0.6)
        disco = L.mix(disco, DAMASCO * 0.97, L.smooth(-7.6, -9.6, y) * 0.5)
        cor = L.mix(fora, disco, L.smooth(0.02, -0.04, d))
        # gola: penas miúdas escuras com a ponta clara virada para o disco
        gs = _pinta_penas(L, np.broadcast_to(GOLA, (c.N, 3)), K["ao_longo"], 0.62 - d, 0.3, 0.13, 13,
                          FERRUGEM * 0.85, GOLA * 0.6, gota=0.0, luz=0.6, raq=0.0)
        gol = L.smooth(-0.32, -0.22, d) * L.smooth(0.72, 0.5, d)
        cor = L.mix(cor, gs, gol)
        cor = L.mix(cor, BICO, K["bico"])
        cor = _cerdas(c, K, cor)
        return {"cor": cor}

    def _cerdas(c, K, cor):
        """sombra macia em volta do bico (o pé dele fica na sombra) e cerdas claras (pinceladas) na raiz dele"""
        from scipy.ndimage import gaussian_filter
        W, Hh = L.TEX, L.HC
        mb = K["bico"].reshape(W, Hh)
        pe = K["pe"].reshape(W, Hh)
        cm = (2 * C0.amax * 7.6 / W)                      # cm por texel (aprox.)
        borra = gaussian_filter(mb, 0.1 / cm)
        sombra = np.clip(borra - mb, 0, 1) * 1.5 + 0.35 * pe * (1 - mb)
        img = (cor * (1.0 - 0.25 * np.clip(sombra, 0, 0.6)).ravel()[:, None]).reshape(W, Hh, 3)
        P = c.P.reshape(W, Hh, 3)
        Nn = c.n.reshape(W, Hh, 3)
        y = c.y.reshape(W, Hh)
        ax = np.abs(c.x).reshape(W, Hh)
        raiz = L.smooth(1.2, 0.7, ax) * L.smooth(-0.9, -0.2, y) * L.smooth(1.25, 0.85, y)
        onde = np.clip(raiz, 0, 1)

        def dire(Q):
            o = np.stack([np.zeros(len(Q)), np.full(len(Q), 2.2), Q[:, 2] + 0.6], 1)
            return Q - o

        prm = dict(fluxo=dire, n=3000, comp=(0.2, 0.45), larg=(0.02, 0.034), alfa=(0.4, 0.8), escuro=0.15,
                   f_escuro=(0.85, 0.95), f_claro=(1.0, 1.06), curva=0.1, densidade=onde)
        L._pinceladas(img, P, Nn, onde > 0.05, prm, np.random.default_rng(77),
                      L.mix(cor, CREME, 0.6).reshape(W, Hh, 3))
        return img.reshape(-1, 3)

    def densidade(c):
        K = campos(c)
        return (0.3 + 0.7 * L.smooth(0.05, -0.3, K["d"])) * (1.0 - K["bico"])

    def fluxo(P):
        a = np.arctan2(P[:, 0], P[:, 2] - L.ZA)
        s = a * S_R
        d, _ = _campo(coracao, s, P[:, 1])
        lado = np.sign(P[:, 0])
        # disco: para fora a partir do olho (embaixo do bico, para baixo); fora: para baixo e um pouco para fora
        olho3 = np.stack([lado * OLHO[0], np.full(len(P), OLHO[1]), np.full(len(P), 2.2)], 1)
        radial = P - olho3
        radial = radial / (np.linalg.norm(radial, axis=1, keepdims=True) + 1e-6)
        baixo = np.stack([lado * 0.3, -np.ones(len(P)), np.zeros(len(P))], 1)
        sob = np.stack([lado * 0.9, 0.45 * np.ones(len(P)), np.zeros(len(P))], 1)
        w = L.smooth(-0.3, 0.3, d)[:, None]
        q = queixo(s, P[:, 1], d)[:, None]
        do = np.hypot(np.abs(s) - OLHO[0], P[:, 1] - OLHO[1])
        sb = sobrancelha(s, P[:, 1], d, do)[:, None]
        dentro = radial * (1 - q) + baixo * q
        dentro = dentro * (1 - sb) + sob * sb
        return dentro * (1 - w) + baixo * w

    def detalhe(c):
        K = campos(c)
        s, y, d, do = K["s"], c.y, K["d"], K["do"]
        ax = np.abs(s)
        out = []
        # bico: ardósia com a crista clara, os lados mais escuros perto da beira, a ponta de chifre e veios finos
        mb = K["bico"]
        ex = np.clip(mb, 0, 1)
        crista = L.smooth(0.55, 0.0, np.abs(c.x))
        tom = L.mix(BICO * 0.72, BICO * 1.05, crista)
        tom = L.mix(tom, BICO_CLARO, L.smooth(0.34, 0.0, np.abs(c.x)) ** 1.5 * L.smooth(-0.4, -1.4, y) * 0.42)
        tom = L.mix(tom, BICO_CLARO * 1.12, L.smooth(-3.7, -4.6, y) * 0.5)
        veio = 0.5 + 0.5 * np.sin(c.x * 34.0 + 2.0 * L.ruido(c.P, 1.5, 51))
        tom = tom * (1.0 + 0.06 * (veio - 0.5))[:, None]
        tom = tom * (0.82 + 0.18 * L.smooth(0.0, 0.6, ex))[:, None]
        out.append((tom, mb))
        # olho: íris âmbar com raios, aro escuro, borda da pupila; pálpebra escura; brilho na íris
        dol = c.d_olho
        iris = L.mix(IRIS_DENTRO, IRIS, L.smooth(0.0, 0.4, dol))
        iris = L.mix(iris, IRIS_FORA, L.smooth(0.35, 0.78, dol))
        ang = np.arctan2(y - OLHO[1], ax - OLHO[0])
        fib = 0.5 + 0.5 * np.sin(ang * 38 + 3.0 * L.ruido(c.P, 3.0, 5))
        iris = iris * (1.0 + 0.1 * (fib - 0.5))[:, None]
        # olho de vidro: a parte de cima na sombra da pálpebra, um crescente de luz embaixo (luz atravessando)
        oy = y - OLHO[1]
        iris = iris * (1.0 - 0.22 * L.smooth(0.25, 1.15, oy))[:, None]
        iris = L.mix(iris, IRIS_DENTRO * 1.02, L.smooth(-0.35, -1.05, oy) * L.smooth(0.2, 0.45, dol)
                     * L.smooth(0.72, 0.55, dol) * 0.45)
        iris = L.mix(iris, IRIS_FORA * 0.45, L.smooth(0.66, 0.82, dol))
        m_iris = L.smooth(0.86, 0.8, dol)
        out.append((iris, m_iris))
        out.append((PALPEBRA, L.smooth(0.07, 0.02, dol)))
        out.append((PALPEBRA, L.smooth(0.8, 0.86, dol) * L.smooth(1.1, 1.02, dol)))
        brilho = np.hypot((s - np.sign(s) * OLHO[0]) + 0.86, (y - OLHO[1]) - 1.12)
        out.append((np.array([1.0, 1.0, 0.97]), L.smooth(0.2, 0.13, brilho) * m_iris * 0.95))
        # linha fina escura na beira de dentro da gola (o disco termina limpo)
        out.append((GOLA * 0.7, L.smooth(0.07, 0.0, np.abs(d + 0.27)) * 0.7))
        return out

    # ---------------------------------------------------------------- tufos de pena (orelhas): 4 penas cada
    # tufo: uma pena larga na frente, com a beira de fora recortada em pontas de pena, e três atrás abrindo em leque
    PENAS = [  # (para fora, para a frente, altura, largura, abre°, para trás°, curva p/ fora, grossura, dentes, ns, nt)
        (0.1, 0.0, 5.2, 3.0, 2.0, 0.0, 0.7, 0.5, 2, 5, 12),
        (-0.35, 0.1, 4.0, 2.3, -6.0, -2.0, 0.3, 0.42, 0, 4, 9),
        (0.6, -0.18, 4.5, 2.2, 8.0, 4.0, 0.6, 0.38, 0, 4, 9),
        (0.0, -0.32, 4.6, 2.1, 0.0, 9.0, 0.5, 0.36, 0, 4, 9)]

    def tufo(o, lado, base, up, frente):
        sup = L.Superficie()
        fora_ = L.nz(np.cross(up, frente)) * lado
        afunda = o.get("afunda", 1.0)
        for k, (dout, dfr, h, w, abre, tras, curva, gro, dentes, ns, nt) in enumerate(PENAS):
            S, T = np.meshgrid(np.linspace(0, 1, ns), np.linspace(0, 1, nt), indexing="ij")
            ab, tr = math.radians(abre), math.radians(tras)
            u = L.nz(up * math.cos(ab) + fora_ * math.sin(ab))
            u = L.nz(u * math.cos(tr) - frente * math.sin(tr))
            f = L.nz(frente - u * (frente @ u))
            sd = L.nz(np.cross(u, f)) * lado                 # + = para fora do rosto
            b = base + fora_ * dout + frente * dfr
            # a parte enterrada afina (não sai pelas beiradas do casco); a ponta é cheia, não de agulha
            t0 = afunda / (h + afunda)
            perfil = (0.5 * w * (1 - T) ** 0.62 * (1 + 0.25 * np.sin(np.pi * T)) * (0.4 + 0.6 * L.smooth(0.0, t0, T))
                      + 0.012)
            if dentes:
                t0 = afunda / (h + afunda)
                tv = np.clip((T - t0) / (1 - t0), 0, 1)
                serra = (tv * dentes + 0.4) % 1.0
                lf = perfil * (0.78 + 0.22 * serra ** 1.4)
                ld = perfil * (0.93 + 0.07 * ((tv * 2 + 0.7) % 1.0))
            else:
                lf = ld = perfil
            X = -ld + S * (ld + lf) + curva * T ** 2
            Y = T * (h + afunda) - afunda
            meio = np.sqrt(np.clip(1 - (2 * S - 1) ** 2, 0, 1))
            # a lâmina fecha nas beiradas e na ponta, e embaixo (dentro do casco) uma tampa liga a frente ao verso:
            # o avesso escuro não aparece em lugar nenhum
            esp = gro * (1 - 0.7 * T) * (1 - T ** 6)
            # a raiz (parte enterrada) entorta para dentro da cabeça: nunca fica por cima do casco
            dentro = L.nz(np.array([-b[0], 0.0, -(b[2] - L.ZA)]))
            raiz = 1.1 * np.clip((t0 - T) / t0, 0, 1) ** 2
            fundo = []
            for lado_k, sinal in ((0, 1.0), (1, -1.0)):
                Z = sinal * 0.5 * esp * meio - 0.3 * curva * T ** 2
                PP = (b[None, None, :] + sd[None, None, :] * X[..., None] + u[None, None, :] * Y[..., None]
                      + f[None, None, :] * Z[..., None] + dentro[None, None, :] * raiz[..., None])
                Ng = L.A.normais_grade(PP, np.broadcast_to(f * sinal, PP.shape))
                uu = 0.004 + 0.492 * S + (0.5 if lado_k == 1 else 0.0)
                vv = (L.HC + 2 + (L.TEX - L.HC - 4) * (1 - T)) / L.TEX
                Vv, Nv, UVv, I = L.A.grade(PP, Ng, np.stack([uu, vv], -1), False)
                I = L.orienta_fora(Vv, I, Nv)
                cc = np.clip(0.72 + 0.28 * np.clip((T.ravel() * (h + afunda) - afunda) / 1.4 + 0.25, 0, 1), 0, 1)
                cc = cc * (1.0 if k == 0 else 0.86)
                sup.add(Vv, Nv, UVv, cc, I)
                fundo.append((PP[:, 0], np.stack([uu[:, 0], vv[:, 0]], -1)))
            PT = np.stack([fundo[0][0], fundo[1][0]], 1)
            UT = np.stack([fundo[0][1], fundo[0][1]], 1)
            NT = np.broadcast_to(-u, PT.shape)
            Vv, Nv, UVv, I = L.A.grade(PT, NT, UT, False)
            I = L.orienta_fora(Vv, I, Nv)
            sup.add(Vv, Nv, UVv, 0.72, I)
        return sup

    def tufo_pintura(S, T, k):
        """pena do tufo: marrom escuro com barbas ferrugem em diagonal, raque escura, beira camurça fina e a ponta
        quase preta; a base com a cor da testa"""
        Tf, lf = T.ravel(), np.abs(2 * S - 1).ravel()
        flat = np.broadcast_to(MARROM * (0.7 if k == 0 else 0.58), (len(Tf), 3)).copy()
        barbas = 0.5 + 0.5 * np.sin((Tf * 11.0 - lf * 2.6) * 2 * np.pi)
        flat = L.mix(flat, FERRUGEM * 0.75, L.smooth(0.55, 0.95, barbas) * 0.28 * L.smooth(0.1, 0.4, lf))
        flat = L.mix(flat, CAMURCA * 0.9, L.smooth(0.8, 0.98, lf) * (0.4 if k == 0 else 0.2))
        flat = L.mix(flat, MARROM_ESC * 0.6, L.smooth(0.12, 0.04, lf) * 0.85)
        flat = L.mix(flat, MARROM_ESC * 0.45, L.smooth(0.5, 0.85, Tf) * 0.9)
        flat = L.mix(flat, MARROM * 0.85, L.smooth(0.24, 0.12, Tf))
        return flat.reshape(S.shape + (3,))

    return dict(nome="mascara_coruja", solido=solido, emenda=EMENDA, contorno=CONTORNO, folga=folga,
                olho="redondo", olho_w=1.15, olho_h=1.15, olho_incl=0.0, olho_prof=0.6,
                pintura=pintura, detalhe=detalhe, sombra=0.3,
                pelo=dict(fluxo=fluxo, n=18000, comp=(0.2, 0.5), larg=(0.025, 0.05), alfa=(0.22, 0.45),
                          densidade=densidade, f_escuro=(0.8, 0.92), f_claro=(1.06, 1.18)),
                orelha=dict(tipo="tufo", a=41.0, w=3.0, h=4.9, abre=20.0, tras=10.0, gira=26.0, desce=0.9,
                            enterra=0.2, afunda=1.3, malha=tufo, pintura=tufo_pintura))
