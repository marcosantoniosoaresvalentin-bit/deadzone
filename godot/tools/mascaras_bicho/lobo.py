"""Máscara Lobo: lobo cinzento nobre. Focinho longo que sai reto da testa e afina até a ponta bege, trufa preta grande
(com brilho pintado), lábio preto nítido ao longo do focinho (reto, com o canto subindo um pouco: calmo, confiante),
mandíbula rente à maxila; testa cinza com a faixa do meio mais escura, sobrancelhas creme, olhos puxados com contorno
preto; bochechas secas e brancas, queixo branco e garganta cinza; juba cinza dos lados em tufos (serrilha no contorno
e manchas com a beira em pontas de pelo) e orelhas em pé que nascem da testa.

O casco é um campo de altura em volta do eixo vertical (UV cilíndrico): as paredes do focinho, que correm quase na
direção dos raios, ficam com poucos texels ao longo dele. Por isso o focinho nunca alarga para a ponta (nem o nariz
passa da largura dele), a pintura ali muda devagar e quase não leva pinceladas, e o que é medido no plano do rosto
(contorno dos olhos, sobrancelhas) apaga antes de chegar nessas paredes."""
import numpy as np

# contorno (ângulo em graus em volta da cabeça, y em cm) do lado esquerdo, de cima no meio até embaixo no meio; as
# pontas dos lados são os tufos da bochecha (os mesmos de TUFOS)
CONTORNO = [(0, 10.05), (8, 9.85), (16, 9.6), (24, 9.65), (32, 9.85), (44, 9.8), (51, 9.45), (57, 8.8), (63, 7.6),
            (69, 6.0), (80, 3.3), (88, 0.6),
            (93, -1.6), (98.8, -3.9), (89.5, -4.6), (98.6, -6.7), (88.5, -7.4), (95.5, -9.4), (84, -9.85),
            (74, -10.2), (64, -10.75), (55, -10.85), (46, -11.55), (36, -11.3), (24, -12.0), (13, -11.75),
            (0, -12.2)]

CINZA = np.array([0.47, 0.51, 0.57])
CINZA_CLARO = np.array([0.66, 0.69, 0.74])
CINZA_ESC = np.array([0.18, 0.2, 0.24])
BRANCO = np.array([0.86, 0.865, 0.86])
CREME = np.array([0.9, 0.86, 0.79])
PRETO = np.array([0.045, 0.045, 0.05])
CANELA = np.array([0.66, 0.57, 0.47])       # bege quente do alto do focinho
CANELA_CLARO = np.array([0.84, 0.77, 0.67])  # bege claro da ponta do focinho

# perfil do focinho de cima (maxila) em cada z: o alto (dorso, reto da testa até o nariz), o baixo (beira do lábio,
# sobe para a ponta), a meia largura em cima e embaixo (o lado abre perto do lábio) e os cantos (em cima / embaixo).
# Em cima ele é estreito (entre os olhos não pode passar de ~1,6 cm: o furo do olho cairia no focinho) e embaixo afina
# para a ponta; nenhuma largura cresce para a frente (a textura esticaria em riscos)
F_Z = np.array([3.5, 5.5, 7.5, 9.5, 11.5, 13.0])
F_YT = np.array([2.35, 1.75, 1.15, 0.55, -0.05, -0.5])
F_YB = np.array([-4.52, -4.5, -4.45, -4.37, -4.25, -4.12])
F_WT = np.array([1.3, 1.38, 1.42, 1.42, 1.4, 1.38])
F_WB = np.array([3.05, 2.8, 2.5, 2.22, 1.96, 1.8])
F_RT = np.array([0.9, 0.88, 0.85, 0.82, 0.8, 0.78])
F_RB = np.array([0.5, 0.48, 0.45, 0.42, 0.4, 0.4])
F_FRENTE = 12.95            # frente do focinho (no meio da altura)
# queixo de baixo (mandíbula): quase da largura do baixo da maxila e quase tão comprido (rente: visto de baixo, no
# saguão, um degrau embaixo do lábio vira uma boca escura aberta); o baixo sobe para a frente
Q_Z = np.array([3.0, 4.3, 5.5, 7.0, 9.0, 11.0, 12.2])
Q_YT = np.array([-4.9, -4.8, -4.7, -4.58, -4.42, -4.28, -4.2])
Q_YB = np.array([-9.2, -8.45, -7.85, -7.2, -6.45, -5.75, -5.3])
Q_W = np.array([2.85, 2.68, 2.48, 2.24, 2.0, 1.8, 1.68])
Q_R = np.array([1.0, 0.92, 0.82, 0.7, 0.62, 0.56, 0.52])
Q_FRENTE = 12.3
# linha da boca (beira do lábio de cima), y em função de z: quase reta ao longo do focinho e subindo no canto. Uma
# linha reta num focinho comprido parece descer nos cantos visto de baixo (saguão) e subir visto de cima (ícone); assim
# ela fica calma nos dois
B_Z = np.array([3.9, 4.4, 5.0, 6.0, 8.0, 10.0, 12.0, 12.6])
B_Y = np.array([-3.45, -3.72, -3.9, -4.0, -4.06, -4.08, -4.07, -4.05])

# raio da membrana (pele + folga) dos lados do rosto em função de y (quase igual de 50° a 100°)
RB_Y = np.array([-12, -11, -10, -9, -8, -7, -6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4], float)
RB_R = np.array([2.2, 3.2, 4.2, 5.2, 6.0, 6.5, 6.9, 7.2, 7.5, 7.73, 7.87, 7.96, 8.06, 8.15, 8.21, 8.27, 8.35])
# tufos da juba: ponta (ângulo°, y) na beira, comprimento (cm, para cima) e altura (cm); cada tufo cresce de cima
# para baixo até a ponta e cai de repente embaixo dela (as pontas aparecem no contorno de frente)
TUFOS = [(98.8, -3.9, 2.4, 1.1), (98.6, -6.7, 2.6, 1.25), (95.5, -9.4, 2.4, 1.1)]
ARCO = 7.5          # cm por radiano em volta da cabeça na altura das bochechas
# olho vazado: amêndoa levemente puxada (o canto de fora mais alto)
OLHO = dict(olho="amendoa", olho_w=1.6, olho_h=0.68, olho_incl=17.0, olho_dx=0.0, olho_dy=0.0)


def une_redondo(a, b, r):
    """união com filete redondo de raio r"""
    ua = np.maximum(r - a, 0.0)
    ub = np.maximum(r - b, 0.0)
    return np.maximum(r, np.minimum(a, b)) - np.sqrt(ua * ua + ub * ub)


def corta_redondo(a, b, r):
    """interseção com a aresta arredondada (raio r)"""
    ua = np.maximum(a + r, 0.0)
    ub = np.maximum(b + r, 0.0)
    return np.minimum(-r, np.maximum(a, b)) + np.sqrt(ua * ua + ub * ub)


def sd_trapezio(px, py, wt, wb, yt, yb):
    """distância com sinal a um trapézio simétrico em x: topo em yt (meia largura wt), base em yb (meia largura wb)"""
    x = np.abs(px)

    def seg(ax, ay, bx, by):
        ex, ey = bx - ax, by - ay
        t = np.clip(((x - ax) * ex + (py - ay) * ey) / (ex * ex + ey * ey + 1e-12), 0, 1)
        return np.hypot(x - (ax + t * ex), py - (ay + t * ey))

    d = np.minimum(np.minimum(seg(0 * wt, yt, wt, yt), seg(wt, yt, wb, yb)), seg(wb, yb, 0 * wb, yb))
    lado = (wb - wt) * (py - yt) - (yb - yt) * (x - wt)
    dentro = (py <= yt) & (py >= yb) & (lado <= 0)
    return np.where(dentro, -d, d)


def L_smooth(e0, e1, x):
    """smoothstep (o mesmo do L.smooth, para as formas que não recebem a biblioteca)"""
    t = np.clip((np.asarray(x, float) - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def secao(x, y, yt, yb, wt, wb, rt, rb, p=2.2):
    """corte do focinho: alto yt, baixo yb, meia largura wt em cima e wb embaixo; o lado abre devagar em cima e mais
    perto do baixo (p > 1); cantos redondos rt em cima e rb embaixo (a beira do lábio fica marcada)"""
    h = np.maximum(yt - yb, 1e-6)
    s = np.clip((yt - y) / h, 0.0, 1.0)
    w = wt + (wb - wt) * s ** p
    dw = (wb - wt) * p * np.maximum(s, 1e-6) ** (p - 1) / h
    lado = (np.abs(x) - w) / np.sqrt(1.0 + dw * dw)
    d = corta_redondo(lado, y - yt, rt)
    return corta_redondo(d, yb - y, rb)


def focinho(p):
    """maxila: comprida, afina para a ponta; dorso reto, beira do lábio marcada, frente redonda"""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    yt, yb = np.interp(z, F_Z, F_YT), np.interp(z, F_Z, F_YB)
    wt, wb = np.interp(z, F_Z, F_WT), np.interp(z, F_Z, F_WB)
    rt, rb = np.interp(z, F_Z, F_RT), np.interp(z, F_Z, F_RB)
    # o lábio de cima sobe um pouco no meio da frente (embaixo do nariz)
    yb = yb + 0.28 * np.exp(-(x / 0.55) ** 2) * L_smooth(10.8, 12.4, z)
    d = secao(x, y, yt, yb, wt, wb, rt, rb)
    # a frente: o lábio de cima recua um pouco para baixo
    frente = z - (F_FRENTE + 0.12 * (y + 2.0) - 0.04 * x * x)
    d = corta_redondo(d, frente, 0.95)
    return np.maximum(d, 3.0 - z)


def queixo(p):
    """mandíbula: um pouco mais estreita e mais curta que a maxila, o baixo sobe para a frente e a frente é redonda"""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    yt, yb = np.interp(z, Q_Z, Q_YT), np.interp(z, Q_Z, Q_YB)
    w, r = np.interp(z, Q_Z, Q_W), np.interp(z, Q_Z, Q_R)
    d = sd_trapezio(x, y, w - r, np.maximum(0.62 * w - r, 0.05), yt - r, yb + r) - r
    frente = (z - (Q_FRENTE + 0.4 * (y + 4.0))) * 0.93
    d = corta_redondo(d, frente, 0.7)
    return np.maximum(d, 2.2 - z)


def trufa(p):
    """nariz grande: trapézio arredondado (largo em cima), a frente abaulada, na ponta do focinho (não mais largo que
    ele: o lado do nariz cobriria o lado do focinho na textura)"""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    d = sd_trapezio(x, y, 0.78, 0.32, -1.15, -2.1) - 0.65
    frente = z - (13.6 - 0.1 * (y + 1.55) ** 2 - 0.07 * x * x)
    d = corta_redondo(d, frente, 0.62)
    return np.maximum(d, 11.2 - z)


def no_focinho(L, x, y, z):
    """fração da altura no focinho (0 no dorso, 1 na beira do lábio) e o peso (0..1) de estar no focinho"""
    yt, yb = np.interp(z, F_Z, F_YT), np.interp(z, F_Z, F_YB)
    wb = np.interp(z, F_Z, F_WB)
    s = (yt - y) / (yt - yb)
    mf = L.smooth(4.6, 5.8, z) * L.smooth(wb + 0.6, wb + 0.1, np.abs(x)) * L.smooth(1.25, 1.0, s) * L.smooth(-0.5, -0.2, s)
    return s, mf


def dist_dentro_olho(L, ax, y, e):
    """distância (cm, no plano do rosto) até a beira do furo do olho, para os pontos de dentro dele (fora: grande)"""
    import shapely
    from shapely.geometry import Polygon
    poli = Polygon(L.olho_contorno(OLHO) + np.array([abs(e[0]), e[1]]))
    out = np.full(len(ax), 99.0)
    perto = (np.abs(ax - abs(e[0])) < 2.2) & (np.abs(y - e[1]) < 1.4)
    pts = shapely.points(ax[perto], y[perto])
    d = shapely.distance(poli.boundary, pts)
    out[perto] = np.where(shapely.contains(poli, pts), d, 99.0)
    return out


def testa(L, p):
    """testa: cunha larga e baixa que sobe do alto do focinho para trás (o dorso sai reto da testa, sem degrau)"""
    q = L.esc_x(p, 2.1)
    return L.sd_cone(q, (0.0, 1.55, 5.35), (0.0, 6.6, 3.75), 1.05, 0.85)


def acelera(f, lo=(-13.5, -14.5, -8.0), hi=(13.5, 11.0, 16.0), passo=0.5, limite=2.6):
    """o mesmo sólido, mais rápido: numa grade grossa se vê onde ele está longe (mais de 'limite' cm, onde a emenda com a
    membrana já não muda nada) e lá vale a grade; perto, a conta inteira"""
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

def tufos_h(L, adeg, y, so_queda=False):
    """altura (cm) da juba sobre a membrana dos lados em cada (ângulo°, y): um volume liso que sobe para trás (fica de
    frente para quem olha o rosto) mais os tufos em serrilha. so_queda: só o tamanho da queda embaixo de cada ponta
    (para a pintura escurecer)"""
    lado = L.smooth(66.0, 98.0, adeg) ** 1.3
    alto = L.smooth(0.5, -3.0, y) * L.smooth(-11.5, -7.8, y)
    h = 1.5 * lado * alto
    melhor = np.zeros_like(h)
    queda = np.zeros_like(h)
    for (a1, y1, comp, alt) in TUFOS:
        s = np.radians(adeg - a1) * ARCO
        yy = y - (y1 - 0.7 * s)
        sobe = np.clip(1 - yy / comp, 0, 1) ** 1.2
        cai = np.clip(1 + yy / 0.7, 0, 1) ** 1.5
        peso = L.smooth(-3.2, -0.6, s)
        melhor = np.maximum(melhor, alt * np.where(yy >= 0, sobe, cai) * peso)
        queda = np.maximum(queda, (yy < 0) * cai * peso)
    return queda if so_queda else h + melhor


def juba(L, p):
    """juba: altura sobre a membrana dos lados (raio em volta do eixo da cabeça)"""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    a = np.degrees(np.arctan2(np.abs(x), z + 5.0))
    r = np.hypot(x, z + 5.0)
    h = tufos_h(L, a, y)
    w = L.smooth(0.02, 0.3, h)
    return r - np.interp(y, RB_Y, RB_R) - h + 0.3 + 3.0 * (1 - w)


def riscos(L, P, k_ang=34.0, k_rad=1.6, seed=0):
    """ruído esticado no sentido do pelo (sai do nariz): serve para a beira das manchas virar pontas de pelo"""
    v = P - np.array([0.0, -3.0, 11.0])
    v[:, 2] *= 0.35
    ang = np.arctan2(v[:, 1], np.abs(v[:, 0]) + 1e-6)
    rad = np.linalg.norm(v, axis=1)
    Q = np.stack([ang * k_ang, rad * k_rad, np.zeros_like(ang)], 1)
    return 0.65 * L.ruido(Q, 1.0, seed) + 0.35 * L.ruido(Q * 2.03, 1.0, seed + 1)


def pontas(L, s, passo, seed, ponta=1.8, pico=0.5):
    """serrilha de pontas de pelo (0..1) ao longo de s (cm): pontas finas, vales largos; pico < 0.5 deita as pontas
    para o lado de s menor. O passo e a altura de cada ponta variam, e entre as pontas grandes vem uma menor"""
    q = np.stack([s * 0.41, np.full_like(s, seed * 1.37), np.zeros_like(s)], 1)
    t = s / passo + 0.3 * L.ruido(q, 1.0, seed)
    out = 0.0
    for esc, peso in ((1.0, 1.0), (2.0, 0.38)):
        tt = t * esc + 0.5 * (esc - 1.0)
        k = np.floor(tt)
        u = tt - k
        g = np.where(u < pico, u / pico, (1.0 - u) / (1.0 - pico))
        h = np.sin(k * 12.9898 + seed * 78.233 + esc) * 43758.5453
        alt = 0.55 + 0.45 * (h - np.floor(h))
        out = np.maximum(out, peso * alt * g ** ponta)
    return out


def fluxo_pelo(P):
    """sentido do pelo: sai do nariz (no rosto) e desce para trás na juba"""
    d = P - np.array([0.0, -1.6, 13.8])
    d[:, 2] *= 0.35
    lado = np.clip((np.abs(P[:, 0]) - 4.5) / 2.0, 0, 1) * (P[:, 1] < -1.5)
    d[:, 1] -= lado * 2.5
    return d


def orelha_lobo(L, o, lado, base, up, frente, nt=11):
    """orelha grossa de lobo: frente com concha funda e beira redonda, costas abauladas; cada corte é uma volta
    fechada (frente, beira de fora, costas, beira de dentro). UV como a da biblioteca: frente na metade esquerda da
    faixa de baixo, costas na direita"""
    side = L.nz(np.cross(up, frente)) * -lado
    h, afunda = o["h"], o.get("afunda", 1.0)
    T = np.linspace(0.0, 1.0, nt)
    # meia largura: base larga, lados abaulados, ponta um pouco redonda
    hw = 0.5 * o["w"] * (1 - T ** 1.7) ** 0.75 * (1 + 0.1 * np.sin(np.pi * T)) + 0.12 * T
    Y = T * (h + afunda) - afunda
    # o pé (escondido atrás da testa) afina para não sair da beira da máscara
    hw = hw * (0.7 + 0.3 * np.clip((Y + afunda) / afunda, 0, 1) ** 0.7)
    nf, nb = 7, 5                                   # pontos da frente e das costas (sem as beiras)
    sf = np.linspace(-1, 1, nf)                     # frente: de um lado ao outro
    sb = np.linspace(1, -1, nb + 2)[1:-1]           # costas: volta
    grosso = 0.42 * (1 - T) + 0.14                  # espessura na beira
    cup = o.get("concha", 0.55) * np.sin(np.pi * np.clip(T * 1.08, 0, 1)) ** 0.6
    bojo = 0.35 * (1 - T) ** 0.8 + 0.1
    torto = o.get("torto", 0.0) * T ** 2 * lado
    curva = o.get("curva", 0.0) * T ** 2
    t0 = afunda / (h + afunda)
    abraca = 1.0 - L.smooth(t0 - 0.02, t0 + 0.3, T)
    aneis, uvs, cores = [], [], []
    for i in range(nt):
        pts = []
        uv = []
        cc = []
        vv = (L.HC + 2 + (L.TEX - L.HC - 4) * (1 - T[i])) / L.TEX
        for k, q in enumerate(sf):                  # frente (concha)
            X = q * hw[i]
            Z = -cup[i] * (1 - q * q) ** 1.1
            pts.append((X, Z))
            uv.append((0.004 + 0.492 * (q + 1) / 2, vv))
            cc.append(1.0 - 0.3 * (1 - q * q) * np.sin(np.pi * T[i]) ** 0.5)
        for ang in (0.6, 1.25):                     # beira de fora (lado +)
            pts.append((hw[i] + 0.5 * grosso[i] * np.sin(ang * 1.6) * 0.9, -grosso[i] * (1 - np.cos(ang * 1.6)) / 2 * 1.4))
            uv.append((0.496, vv))
            cc.append(0.95)
        for q in sb:                                # costas
            X = q * hw[i]
            Z = -grosso[i] - bojo[i] * (1 - q * q) ** 0.6
            pts.append((X, Z))
            uv.append((0.504 + 0.492 * (1 - (q + 1) / 2), vv))
            cc.append(1.0)
        for ang in (1.25, 0.6):                     # beira de dentro (lado -)
            pts.append((-hw[i] - 0.5 * grosso[i] * np.sin(ang * 1.6) * 0.9, -grosso[i] * (1 - np.cos(ang * 1.6)) / 2 * 1.4))
            uv.append((0.004, vv))
            cc.append(0.95)
        pts = np.array(pts)
        # o pé abraça a cabeça: os lados vão para trás como a testa (some atrás da máscara)
        pts[:, 1] -= abraca[i] * pts[:, 0] ** 2 / (2.0 * 8.5)
        P3 = (base[None, :] + side[None, :] * (pts[:, 0:1] + torto[i]) + up[None, :] * Y[i]
              + frente[None, :] * (pts[:, 1:2] + curva[i]))
        aneis.append(P3)
        uvs.append(np.array(uv))
        brilho = np.clip(0.78 + 0.22 * np.clip((Y[i] + 0.3) / 1.5, 0, 1), 0, 1)
        cores.append(np.array(cc) * brilho)
    V = np.concatenate(aneis)
    UV = np.concatenate(uvs)
    Cc = np.concatenate(cores)
    k = len(aneis[0])
    I = []
    for r in range(nt - 1):
        o0, o1 = r * k, (r + 1) * k
        for i in range(k):
            j = (i + 1) % k
            I.append([o0 + i, o0 + j, o1 + j])
            I.append([o0 + i, o1 + j, o1 + i])
    # ponta: leque fechando o último anel
    ponta = aneis[-1].mean(0) + up * 0.12
    V = np.vstack([V, ponta[None]])
    UV = np.vstack([UV, [[0.25, (L.HC + 2) / L.TEX]]])
    Cc = np.append(Cc, 1.0)
    ip = len(V) - 1
    o0 = (nt - 1) * k
    for i in range(k):
        I.append([o0 + i, o0 + (i + 1) % k, ip])
    I = np.array(I)
    # a volta é feita sempre no mesmo sentido: do lado esquerdo as faces ficam viradas para dentro
    if lado == 1:
        I = I[:, [0, 2, 1]]
    a_, b_, c_ = V[I[:, 0]], V[I[:, 1]], V[I[:, 2]]
    fn = np.cross(b_ - a_, c_ - a_)
    N = np.zeros_like(V)
    for q in range(3):
        np.add.at(N, I[:, q], fn)
    N = L.nz(N)
    sup = L.Superficie()
    sup.add(V, N, UV, Cc, I)
    return sup


def pinta_orelha(L, S, T, k):
    """faixa da orelha: frente (k=0) com a beira escura, o miolo creme e o fundo cinza claro; costas (k=1) cinza
    escuro com a ponta mais escura"""
    lado = np.abs(2 * S - 1)
    if k == 0:
        cor = np.broadcast_to(CINZA_ESC * 1.25, S.shape + (3,)).copy()
        lim = 0.8 * (1 - T ** 1.3)
        miolo = L.smooth(lim, lim - 0.14, lado) * L.smooth(0.98, 0.86, T)
        fundo = L.smooth(0.55, 0.15, lado) * L.smooth(0.05, 0.3, T) * L.smooth(0.85, 0.55, T)
        dentro = L.mix(np.array([0.86, 0.83, 0.79]).reshape(1, 3), np.array([0.66, 0.66, 0.69]), fundo.ravel())
        cor = (cor.reshape(-1, 3) * (1 - miolo.ravel()[:, None]) + dentro * miolo.ravel()[:, None]).reshape(cor.shape)
        # pé da orelha: o cinza da testa sobe em pontas de pelo
        tb = 0.2 + 0.13 * pontas(L, (S * 6.0).ravel(), 0.55, 23).reshape(S.shape)
        pe = L.smooth(tb + 0.03, tb - 0.03, T).ravel()
        cor = L.mix(cor.reshape(-1, 3), CINZA * 0.72, pe).reshape(cor.shape)
    else:
        cor = np.broadcast_to(CINZA * 0.85, S.shape + (3,)).copy()
        cor = L.mix(cor.reshape(-1, 3), CINZA_ESC * 1.1, (L.smooth(0.55, 0.95, lado) * 0.6).ravel()).reshape(cor.shape)
    pt = L.smooth(0.7, 0.86, T + 0.04 * np.sin(S * 23.0))
    cor = L.mix(cor.reshape(-1, 3), CINZA_ESC * 0.85, pt.ravel()).reshape(cor.shape)
    return cor


def bicho(L):
    def forma(p):
        f = focinho(p)
        # queixo rente embaixo do focinho (a boca é a linha pintada; o vinco entre os dois fica raso)
        f = une_redondo(f, queixo(p), 0.4)
        # nariz grande na ponta
        f = une_redondo(f, trufa(p), 0.3)
        # testa: o dorso do focinho sobe reto para a testa
        f = une_redondo(f, testa(L, p), 1.3)
        # sobrancelhas: crista baixa inclinada (o lado de dentro mais baixo e mais à frente)
        f = une_redondo(f, L.espelha(lambda q: L.sd_cone(q, (1.55, 1.2, 4.35), (4.7, 1.85, 3.2), 0.55, 0.45))(p), 1.0)
        # tufos de pelo dos lados (bochechas) em camadas
        return une_redondo(f, juba(L, p), 0.6)

    solido = acelera(forma)

    def pintura(c):
        x, y, z = c.x, c.y, c.z
        ax = np.abs(x)
        ru = L.fbm(c.P, 0.9, 3, 5)
        ri = riscos(L, c.P, seed=21)
        a = np.degrees(np.arctan2(ax, z + 5.0))
        s, mf = no_focinho(L, x, y, z)
        liso = 1.0 - mf                 # no focinho a pintura fica lisa (lá a textura estica ao longo dele)
        ru_l, ri_l = ru * liso, ri * liso
        # base: cinza azulado, mais claro embaixo, escuro em cima (o alto da cabeça)
        cor = L.mix(CINZA_CLARO, CINZA, L.smooth(-3.0, 2.5, y + 0.6 * ru_l))
        cor = L.mix(cor, CINZA_ESC, L.smooth(3.0, 8.0, y - 0.2 * ax + 0.8 * ru + 0.5 * ri) * 0.9)
        # testa: o meio mais escuro, em ponta para baixo até o começo do focinho (a beira em pontas de pelo)
        larg = 0.65 + 0.3 * np.maximum(y - 1.0, 0) + 0.2 * ru + 0.35 * ri
        faixa = L.smooth(larg + 0.25, larg - 0.25, ax) * L.smooth(0.9, 2.2, y + 0.3 * ri) * L.smooth(6.6, 5.6, z)
        cor = L.mix(cor, CINZA_ESC * 1.1, faixa * 0.75)
        # dorso do focinho: cinza da testa que esquenta para canela e clareia na ponta (bege)
        dorso = L.smooth(0.42, 0.22, s) * L.smooth(4.8, 6.2, z) * mf
        tom = L.mix(CINZA * 0.95, CANELA, L.smooth(6.0, 10.0, z))
        tom = L.mix(tom, CANELA_CLARO, L.smooth(10.0, 12.6, z))
        cor = L.mix(cor, tom, dorso)
        # lado do focinho: do bege do dorso para o branco do lábio (beira lisa)
        lim_s = np.interp(z, [5.0, 8.0, 12.5], [0.62, 0.58, 0.52])
        lado_f = L.smooth(lim_s - 0.12, lim_s + 0.06, s) * mf
        # o lado do focinho em cima do branco: bege acinzentado (o mesmo tom do dorso, mais claro)
        tom_l = L.mix(L.mix(CINZA_CLARO, CANELA, 0.35), CANELA_CLARO, L.smooth(8.0, 12.0, z))
        cor = L.mix(cor, tom_l, L.smooth(0.18, 0.3, s) * L.smooth(lim_s, lim_s - 0.15, s) * mf)
        # sobrancelhas claras (creme), em cima da crista
        eb = (ax - 3.2) / 1.38
        sob = np.hypot(eb, (y - 1.74 - 0.04 * (ax - 3.2) + 0.14 * eb * eb) / (0.38 - 0.08 * np.clip(eb, -1, 1))) + 0.1 * ri
        cor = L.mix(cor, CREME * 0.97, L.smooth(1.06, 0.88, sob) * 0.88 * L.smooth(6.0, 5.0, z))
        # branco: o lábio de cima, a maçã embaixo dos olhos e atrás deles até as têmporas (a beira vira pontas de pelo;
        # no focinho fica lisa)
        lim_r = np.interp(ax, [0.0, 2.4, 3.4, 4.6, 6.0, 7.4, 9.0], [-2.3, -1.9, -1.4, -1.15, -0.5, 0.6, 1.0])
        lim = lim_r + 0.15 * ru_l + 0.85 * pontas(L, np.radians(a) * ARCO, 1.25, 7, pico=0.62) * liso - 0.3
        bran = np.maximum(L.smooth(lim + 0.06, lim - 0.06, y) * liso, lado_f)
        # o lábio de baixo e o queixo também (a mandíbula)
        bran = np.maximum(bran, L.smooth(0.3, -0.2, queixo(c.P)) * L.smooth(4.0, 5.0, z))
        cor = L.mix(cor, BRANCO, bran)
        # olhos: mancha escura em volta, puxada para o canto de fora
        mo = L.smooth(0.75, 0.2, c.d_olho + 0.25 * ri) * L.smooth(2.6, 4.2, ax) * (c.d_olho > 1e-6)
        cor = L.mix(cor, CINZA_ESC, mo * 0.55)
        # bochecha de baixo (atrás do canto da boca) cinza claro: o branco fica no focinho, no queixo, na garganta e na
        # faixa embaixo dos olhos que vai até a juba
        sa = np.radians(a) * ARCO
        yb = (np.interp(a, [24.0, 36.0, 50.0, 64.0, 80.0, 95.0], [-8.6, -6.9, -5.6, -4.5, -3.7, -3.2])
              - 0.75 * pontas(L, sa, 1.15, 11, pico=0.65) + 0.3)
        af = 36.0 + 6.0 * pontas(L, y, 1.0, 13, pico=0.6)
        baixo = L.smooth(af - 0.6, af + 0.6, a) * L.smooth(yb + 0.06, yb - 0.06, y)
        cor = L.mix(cor, L.mix(BRANCO, CINZA_CLARO, 0.85) * 0.95, baixo)
        # juba: a camada de fora cinzenta (pontas do pelo), o miolo branco
        juba_w = L.smooth(62, 76, a) * L.smooth(-0.8, -2.4, y)
        af2 = 78.0 + 9.0 * pontas(L, y + 20.0, 1.2, 19, pico=0.65)
        fora = L.smooth(af2 - 0.6, af2 + 0.6, a) * juba_w
        cor = L.mix(cor, CINZA * 1.1, fora * 0.75)
        # garganta (embaixo do queixo, onde fica o queixo de quem usa): cinza do pescoço, o queixo branco se destaca;
        # a beira em pontas de pelo que descem
        dq = queixo(c.P)
        lim_g = 0.35 + 0.55 * pontas(L, x * 1.0 + 30.0, 0.95, 29, pico=0.5)
        garg = L.smooth(lim_g - 0.12, lim_g + 0.12, dq) * L.smooth(-5.6, -6.6, y) * L.smooth(52.0, 40.0, a)
        tom_g = L.mix(CINZA_CLARO, CINZA * 1.04, L.smooth(-8.5, -11.5, y + 0.4 * ru))
        cor = L.mix(cor, tom_g, garg * 0.92)
        cor = cor * (1 - 0.22 * tufos_h(L, a, y, so_queda=True))[:, None]
        # luz pintada: o que olha para cima mais claro, embaixo do queixo mais escuro
        luz = 1.0 + 0.09 * c.n[:, 1] - 0.16 * L.smooth(-8.8, -11.2, y) * L.smooth(66, 40, a)
        cor = cor * luz[:, None]
        return {"cor": cor}

    def densidade_pelo(c):
        # no focinho a textura estica ao longo dele: lá vão poucas pinceladas (não risca)
        s, mf = no_focinho(L, c.x, c.y, c.z)
        # (o dorso, deitado, também estica: lá vão só umas poucas, perto da testa)
        return 1.0 - mf * (1.0 - 0.25 * L.smooth(0.3, 0.1, s) * L.smooth(8.0, 6.0, c.z))

    def detalhe(c):
        x, y, z = c.x, c.y, c.z
        ax = np.abs(x)
        out = []
        # nariz preto com brilho pintado em cima, as narinas e o risco do meio que desce até a boca
        dn = trufa(c.P)
        tr = L.smooth(0.07, 0.0, dn) * L.smooth(11.6, 12.1, z)
        out.append((PRETO, tr))
        bri = np.hypot(x / 0.95, (y + 0.72) / 0.2)
        frente_n = L.smooth(0.55, 0.85, c.n[:, 2])
        out.append((np.array([0.6, 0.62, 0.68]), L.smooth(1.0, 0.2, bri) * tr * 0.7 * frente_n))
        bri2 = np.hypot((ax - 0.75) / 0.35, (y + 0.95) / 0.16)
        out.append((np.array([0.42, 0.44, 0.5]), L.smooth(1.0, 0.3, bri2) * tr * 0.45 * frente_n))
        nar = np.hypot((ax - 0.78 + 0.3 * (y + 1.75)) / 0.4, (y + 1.75) / 0.24)
        out.append((np.array([0.0, 0.0, 0.0]), L.smooth(1.0, 0.65, nar) * tr))
        filtro = L.smooth(0.07, 0.025, ax) * L.smooth(-2.6, -2.9, y) * L.smooth(-3.85, -3.6, y) * L.smooth(11.8, 12.4, z)
        out.append((PRETO * 1.4, np.maximum(filtro * 0.45, L.smooth(0.06, 0.02, ax) * tr * L.smooth(-1.9, -2.2, y))))
        # contorno escuro dos olhos, mais grosso em cima e puxado no canto de fora; dentro do furo a textura fica da cor
        # de volta (o fundo do olho é escuro pela cor dos vértices) e o preto não escorre no mipmap para o focinho
        e = c.olhos[0]
        ex, ey = ax - abs(e[0]), y - e[1]
        canto = L.smooth(0.45, 0.15, np.hypot((ex - 1.75) / 0.65, (ey - 0.62 - 0.18 * (ex - 1.75)) / 0.13)) * (ex > 1.2)
        dentro_olho = dist_dentro_olho(L, ax, y, e)
        lado_dentro = L.smooth(-0.6, -1.3, ex)
        fora_olho = L.smooth(0.24 - 0.1 * lado_dentro, 0.15 - 0.1 * lado_dentro, c.d_olho - 0.06 * (ey > 0.1)) * (c.d_olho > 1e-6)
        # (o contorno é medido no plano do rosto: na parede do focinho, que corre em z, ele escorreria para a frente)
        parede = L.smooth(5.1, 4.75, z)
        out.append((PRETO * 1.3, np.maximum(np.maximum(fora_olho, canto) * parede, L.smooth(0.2, 0.08, dentro_olho) * (c.d_olho <= 1e-6))))
        # boca: lábio preto na beira do lábio de cima (acompanha o focinho e sobe no canto) e na beira do de baixo
        yb = np.interp(z, B_Z, B_Y)
        boca = L.smooth(0.24, 0.11, y - yb) * L.smooth(-0.17, -0.07, y - yb) * L.smooth(3.7, 4.2, z)
        # (só no lado e na frente do lábio: embaixo dele, visto de baixo, o preto engrossaria a boca)
        out.append((PRETO * 1.3, boca * L.smooth(3.5, 2.6, ax) * L.smooth(-0.92, -0.65, c.n[:, 1])))
        # pontinhos dos bigodes nos lados do focinho
        bz = np.array([8.6, 9.5, 10.4, 9.0, 9.9, 10.8])
        bs = np.array([0.72, 0.7, 0.68, 0.84, 0.82, 0.8])
        pts = np.zeros(c.N)
        s, mf = no_focinho(L, x, y, z)
        for zz, ss in zip(bz, bs):
            pts = np.maximum(pts, L.smooth(0.075, 0.03, np.hypot((z - zz) * 0.9, (s - ss) * 4.0)) * mf)
        out.append((CINZA_ESC, pts * 0.75))
        return out

    return dict(nome="mascara_lobo", solido=solido, emenda=1.1, contorno=CONTORNO, folga=0.55,
                **OLHO,
                pintura=pintura, detalhe=detalhe, sombra=0.12,
                pelo=dict(fluxo=fluxo_pelo, n=20000, densidade=densidade_pelo, comp=(0.45, 1.05), larg=(0.035, 0.075), alfa=(0.15, 0.34),
                          f_escuro=(0.78, 0.9), f_claro=(1.05, 1.16)),
                orelha=dict(tipo="ponta", a=30.0, w=6.4, h=5.5, abre=23.0, tras=-8.0, gira=26.0, concha=0.55,
                            curva=-0.4, desce=2.0, enterra=0.0, afunda=1.3,
                            malha=lambda o, lado, base, up, frente: orelha_lobo(L, o, lado, base, up, frente),
                            pintura=lambda S, T, k: pinta_orelha(L, S, T, k)))
