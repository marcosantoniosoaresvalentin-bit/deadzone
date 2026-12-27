"""Máscara Raposa: cabeça laranja pintada à mão com pinceladas de pelo, testa em cúpula que sobe lisa por cima da cabeça
até as orelhas (sem fresta para o cabelo), focinho longo e fino com o nariz preto brilhante na ponta, sorriso de lábio
preto que sobe nos cantos, máscara branca em coração (bochechas, parte de baixo do focinho, boca, queixo e garganta),
olhos com contorno preto puxado para fora e orelhas grossas em concha (miolo creme com tufinho, beira redonda e ponta
preta)."""
import math

import numpy as np

FOLGA = 0.55
# contorno (ângulo em graus em volta da cabeça, y em cm) do lado esquerdo, de cima no meio até embaixo no meio: em cima
# a beira fica alta e reta (a cúpula de cima, superfície "orelha", continua dali por cima da cabeça), desce atrás das
# orelhas, passa pelo elástico e nos lados das bochechas faz tufinhos leves de pelo; embaixo fecha a garganta
CONTORNO = [(0, 10.35), (15, 10.35), (30, 10.33), (45, 10.25), (55, 10.05), (63, 9.6), (71, 8.6), (78, 7.1),
            (84, 5.3), (89, 3.4), (92.5, 1.5), (95, -0.4), (97.2, -2.2), (98.6, -3.7), (96.4, -4.3), (97.6, -5.5),
            (95.0, -6.3), (95.4, -7.2), (90, -8.3), (83, -9.1), (74, -9.85), (62, -10.5), (46, -11.05), (28, -11.4),
            (12, -11.58), (0, -11.62)]
# cúpula de cima (pedaço da superfície "orelha"): até onde vai dos lados e quanto sobe acima da beira do casco no meio
TOPO_A = 66.0
TOPO_H = 1.65

LARANJA = np.array([0.93, 0.44, 0.10])
LARANJA_ESC = np.array([0.64, 0.21, 0.05])
LARANJA_CLARO = np.array([1.0, 0.63, 0.26])
CREME = np.array([0.98, 0.955, 0.9])
CREME_SOMBRA = np.array([0.8, 0.78, 0.8])
PRETO = np.array([0.045, 0.035, 0.03])

FOC_A = np.array([0.0, -1.0, 1.0])          # eixo do focinho: da base (dentro da cara) até a ponta
FOC_B = np.array([0.0, -4.05, 11.3])
FOC_W = (3.9, 1.05)                         # meia largura na base e na ponta
FOC_H = (3.4, 0.85)                         # meia altura
FOC_P = (1.5, 1.25)                          # o quanto afina logo depois da base (largura, altura)
NARIZ = np.array([0.0, -3.85, 11.55])       # centro da almofada do nariz
NARIZ_R = np.array([0.98, 0.64, 0.62])
QUEIXO_A = np.array([0.0, -5.15, 2.2])       # queixo de baixo (mandíbula): cunha embaixo do focinho, até perto
QUEIXO_B = np.array([0.0, -4.6, 10.0])      # do nariz (sem vão embaixo do focinho)
CRANIO_C, CRANIO_R = (0.0, 3.4, -3.0), (8.9, 9.6, 8.9)        # cúpula da testa e do alto da cabeça
BOCH_C, BOCH_R = (4.0, -2.5, 0.5), (3.4, 3.0, 3.8)           # bochechas
GARG_C, GARG_R = (0.0, -8.0, -0.6), (4.3, 3.4, 3.5)           # garganta e queixo

_CACHE = {}


# ================================================================ cabeça
def acha_cabeca(L):
    """a cabeça que o gerador está montando (a membrana do casco e a cúpula de cima seguem ela; L.CAB_ATUAL, posta
    pelo gerador antes de chamar bicho(); sem ela, a cabeça masculina já carregada); None se não achar"""
    cab = getattr(L, "CAB_ATUAL", None)
    if cab is not None:
        cab.cilindro()
        return cab
    import gc
    for o in gc.get_objects():
        if isinstance(o, L.A.Cabeca) and getattr(o, "kind", "m") == "m":
            o.cilindro()                  # o mapa da pele em volta do eixo (o gerador só faz no Casco)
            return o
    return None


def mapa_cabeca(L, cab):
    """raio da cabeça com o cabelo (cm) no cilindro do gerador de y = 6 até o alto da cabeça, a cada 1° e 0,1 cm: o mapa
    da cabeça do gerador para em y = 8 e repete a última linha para cima (a membrana subia reta, longe do cabelo)"""
    chave = ("mapa", id(cab))
    if chave not in _CACHE:
        A = L.A
        angs = np.radians(np.arange(-180.0, 180.0, 1.0))
        ys = np.arange(6.0, 13.61, 0.1)
        Ag, Yg = np.meshgrid(angs, ys, indexing="ij")
        O = np.stack([np.zeros(Ag.size), Yg.ravel(), np.full(Ag.size, L.ZA)], 1)
        D = np.stack([np.sin(Ag.ravel()), np.zeros(Ag.size), np.cos(Ag.ravel())], 1)
        R = A.Raios(cab.TL, lambda Q: np.stack([np.arctan2(Q[:, 0], Q[:, 2] - L.ZA) * 7.0, Q[:, 1]], 1), 1.0)
        t = R.cast(O, D, np.stack([Ag.ravel() * 7.0, Yg.ravel()], 1), mais_longe=True).reshape(Ag.shape)
        _CACHE[chave] = (angs, ys, np.where(np.isfinite(t), t, 0.0))
    return _CACHE[chave]


def raio_cabeca(L, cab, a, y):
    """raio da pele/cabelo em (ângulo, y): o mapa do gerador até y = 7,9 e o mapa daqui por cima"""
    angs, ys, t = mapa_cabeca(L, cab)
    alto = L.A.bilinear(t, (np.asarray(a) - angs[0]) / (angs[1] - angs[0]), (np.asarray(y) - ys[0]) / (ys[1] - ys[0]))
    return np.where(np.asarray(y) <= 7.9, cab.cil(a, y), alto)


def folga_grade(L, cab, folga):
    """folga do casco em cada ponto da grade da membrana do gerador (ângulo de -102° a 102° a cada 1°, y de 12 a -16 a
    cada 0,1): a folga de sempre mais a diferença entre a cabeça de verdade e o mapa do gerador (que sobe reto acima de
    y = 8): a membrana passa a seguir a testa e o alto da cabeça com a mesma folga"""
    ga = np.radians(np.arange(-102.0, 102.001, 1.0))
    gy = np.arange(12.0, -16.0001, -0.1)
    Ag, Yg = np.meshgrid(ga, gy, indexing="ij")
    da = np.gradient(Ag, axis=0)
    dy = np.gradient(Yg, axis=1)
    P = raio_cabeca(L, cab, Ag, Yg)
    for fa in (-0.5, -0.25, 0.0, 0.25, 0.5):
        for fy in (-0.5, -0.25, 0.0, 0.25, 0.5):
            P = np.maximum(P, raio_cabeca(L, cab, Ag + fa * da, Yg + fy * dy))
    return folga + (P - L.A.pele_max(cab, Ag, Yg))


def cunha(L, p, a, b, w0, w1, h0, h1, k=0.4, pw=1.0, ph=1.0):
    """cone de seção elíptica que afina de a (meia largura w0, meia altura h0) até b (w1, h1), ponta lisa; pw/ph > 1
    afinam mais depressa logo depois da base (focinho elegante)"""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    ab = b - a
    comp = float(np.linalg.norm(ab))
    e = ab / comp
    ey = np.cross(e, (1.0, 0.0, 0.0))
    ey = ey / np.linalg.norm(ey)
    if ey[1] < 0:
        ey = -ey
    q = p - a
    s = q @ e
    t = np.clip(s / comp, 0, 1)
    w = w1 + (w0 - w1) * (1 - t) ** pw
    h = h1 + (h0 - h1) * (1 - t) ** ph
    lado = (np.sqrt((q[:, 0] / w) ** 2 + ((q @ ey) / h) ** 2) - 1) * np.minimum(w, h)
    return L.smax(lado, s - comp, k)


# ================================================================ cúpula de cima
def casco_do_bicho(L, B):
    """o casco (L.Casco) deste desenho, igual ao que o gerador monta (para a cúpula e as orelhas acharem a superfície)"""
    chave = ("casco", id(B))
    if chave not in _CACHE:
        cab = acha_cabeca(L)
        _CACHE[chave] = L.Casco(cab, B)
    return _CACHE[chave]


def beira_de_cima(L, C):
    """y da beira de cima do casco em cada ângulo (rad), pelo contorno do desenho"""
    cu = C.contorno_uv()
    a, y = C.ay(cu[:, 0], cu[:, 1])
    m = (a >= -1e-6) & (a <= math.radians(TOPO_A + 6.0)) & (y > 5.0)
    o = np.argsort(a[m])
    aa, yy = a[m][o], y[m][o]
    return lambda q: np.interp(np.abs(q), aa, yy)


def malha_topo(L, C):
    """cúpula de cima: a mesma superfície do casco (mesma função, 0,03 cm por fora) desde 0,55 cm abaixo da beira de
    cima do casco até TOPO_H acima dela no meio, por cima da testa e do alto da cabeça até as orelhas; a beira de cima
    dobra para dentro. A pintura é a do casco: igual na faixa em que as duas se cobrem (a emenda some) e espelhada na
    beira para cima (por distância na superfície)"""
    ye_f = beira_de_cima(L, C)
    na = 32
    s = np.linspace(-1.0, 1.0, na + 1)
    a = math.radians(TOPO_A) * s
    ye = ye_f(a)
    h = TOPO_H * np.clip(1 - s ** 4, 0, 1) ** 0.6
    faixa = np.array([-0.55, -0.27, 0.0])
    fr = np.array([0.15, 0.36, 0.57, 0.76, 0.9, 1.0])
    Y = np.concatenate([ye[:, None] + faixa[None, :], ye[:, None] + h[:, None] * fr[None, :]], 1)
    Ag = np.broadcast_to(a[:, None], Y.shape)
    uvc = C.ay_uv(Ag, Y)
    P = C.ponto_uv(uvc)
    N = C.normal_uv(uvc)
    P = P + 0.03 * N
    # textura: na faixa coberta, a mesma do casco; acima da beira, espelhada para baixo pela distância na superfície
    nb = len(faixa)
    uvt = np.stack([uvc[..., 0], uvc[..., 1] * L.HC / L.TEX], -1)
    yb = np.linspace(0.0, 6.0, 121)
    for i in range(na + 1):
        Pc = C.ponto(np.full(len(yb), a[i]), ye[i] - yb, C.raio(np.full(len(yb), a[i]), ye[i] - yb))
        sb = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(Pc, axis=0), axis=1))])
        st = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(P[i, nb - 1:], axis=0), axis=1))])[1:]
        ym = ye[i] - np.interp(st, sb, yb)
        uvm = C.ay_uv(np.full(len(ym), a[i]), ym)
        uvt[i, nb:] = np.stack([uvm[:, 0], uvm[:, 1] * L.HC / L.TEX], -1)
    V, Nv, UV, I = L.A.grade(P, N, uvt, False)
    I = L.orienta_fora(V, I, L.radial(V))
    ar = np.linalg.norm(np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]]), axis=1)
    I = I[ar > 1e-5]
    sup = L.Superficie()
    sup.add(V, Nv, UV, 1.0, I)
    # beira de cima: dobra para dentro (para o cabelo), um pouco mais grossa que a do casco
    yt = Y[:, -1]
    t1 = C.ponto_uv(C.ay_uv(a, yt + 0.05)) - C.ponto_uv(C.ay_uv(a, yt - 0.05))
    Pb, Nb, ub = P[:, -1], N[:, -1], uvt[:, -1]
    o = L.nz(t1 - Nb * np.einsum("ij,ij->i", t1, Nb)[:, None])
    rho, prof = 0.16, 0.4
    perfil = [(0.0, 0.0, 1.0), (math.sin(0.79) * rho, (math.cos(0.79) - 1) * rho, 0.92), (rho, -prof, 0.68),
              (rho - 0.18, -prof - 0.05, 0.5)]
    nors = [Nb, L.nz(o + Nb), o, L.nz(o * 0.3 - Nb)]
    Vs = [Pb + o * do + Nb * dn for do, dn, _ in perfil]
    Cs = [np.full(len(Pb), cc) for _, _, cc in perfil]
    Ir = L.tira_de_aneis(Vs, fechado=False)
    Vr = np.concatenate(Vs)
    Ir = L.orienta_fora(Vr, Ir, np.concatenate(nors))
    sup.add(Vr, np.concatenate(nors), np.tile(ub, (len(Vs), 1)), np.concatenate(Cs), Ir)
    return sup


# ================================================================ orelhas
def orelha_grossa(L, C, o, lado, base, up, frente):
    """orelha grossa: frente em concha funda (o miolo), beira redonda e gorda em volta, costas abauladas e a ponta
    arredondada; o pé entra na cabeça (os cantos de baixo ficam dentro do casco). Seção fechada em cada altura: frente
    (de um lado ao outro), beira, costas e a outra beira. UV na faixa de baixo da textura: a frente e a metade da frente
    da beira na metade esquerda, as costas e a metade de trás da beira na direita (S de um lado ao outro, T = 1 na ponta)"""
    A = L.A
    lat = L.nz(np.cross(up, frente)) * lado           # para fora (longe do meio da cabeça)
    nt = 12
    t = np.linspace(0.0, 1.0, nt)
    h, w, afunda = o["h"], o["w"], o.get("afunda", 1.4)
    Y = t * (h + afunda) - afunda
    t0 = afunda / (h + afunda)                         # onde a orelha sai da cabeça
    pe = L.smooth(t0 + 0.16, t0 - 0.04, t)               # alarga um pouco no pé (sem degrau)
    hw = 0.5 * w * (1 - t) ** 0.85 * (1 + 0.3 * np.sin(np.pi * t) ** 1.5) * (1 + 0.12 * pe) + 0.04
    th = o.get("grossura", 0.75) * (1 - 0.6 * t ** 1.2) * (1 + 0.3 * pe)        # espessura da beira (frente-trás)
    rho = 0.5 * th
    cc_ = o.get("concha", 1.1) * np.sin(np.pi * np.clip(t * 1.05, 0, 1)) ** 0.55 * (1 - 0.35 * pe)
    bojo = o.get("bojo", 0.55) * (1 - t) ** 0.8
    curva = o.get("curva", 0.0) * t ** 2
    torto = o.get("torto", 0.0) * t ** 2
    xf = np.array([-1.0, -0.6, -0.2, 0.2, 0.6, 1.0])                # frente
    xb = np.array([0.6, 0.0, -0.6])                                 # costas (de dentro, sem as pontas)
    ang = np.radians([45.0, 0.0, -45.0])                            # beira (de cima para baixo)
    # cada ponto da seção: X (lado, em meias larguras + raio da beira), Z (fundo), referência para a normal, S
    X, Z, F, Sx, parte = [], [], [], [], []
    for x in xf:                                                     # frente
        X.append(x * hw)
        Z.append(-cc_ * (1 - x * x) ** 1.15)
        F.append(("f", x))
        Sx.append(0.12 + 0.76 * (x + 1) / 2)
        parte.append(0)
    for q in ang:                                                    # beira de fora (x = +1)
        X.append(hw + rho * np.cos(q))
        Z.append(-rho + rho * np.sin(q))
        F.append(("b", 1.0, q))
        Sx.append(None)
        parte.append(2)
    parede = o.get("parede", 0.32)
    for x in xb:                                                     # costas (nunca encostam na concha da frente)
        X.append(x * hw)
        Z.append(np.minimum(-th - bojo * (1 - x * x) ** 0.8, -cc_ * (1 - x * x) ** 1.15 - parede))
        F.append(("c", x))
        Sx.append(None)
        parte.append(1)
    for q in ang[::-1]:                                              # beira de dentro (x = -1), de baixo para cima
        X.append(-hw - rho * np.cos(q))
        Z.append(-rho + rho * np.sin(q))
        F.append(("b", -1.0, q))
        Sx.append(None)
        parte.append(3)
    X = np.array(X)
    Z = np.array(Z) + curva[None, :]
    X = X + torto[None, :]
    k = len(X)
    PP = (base[None, None, :] + lat[None, None, :] * X[..., None] + up[None, None, :] * Y[None, :, None]
          + frente[None, None, :] * Z[..., None])
    # o pé fica dentro do casco (a cabeça é redonda: os cantos de baixo sairiam para fora)
    a_ = np.arctan2(PP[..., 0], PP[..., 2] - L.ZA)
    r_ = np.hypot(PP[..., 0], PP[..., 2] - L.ZA)
    w_ = L.smooth(0.9, 0.0, Y)[None, :]
    rc = C.raio(a_, PP[..., 1])
    r2 = r_ - w_ * np.maximum(0.0, r_ - (rc - 0.25))
    PP = np.stack([np.sin(a_) * r2, PP[..., 1], L.ZA + np.cos(a_) * r2], -1)
    # normais: derivadas ao longo da seção (fechada) e da altura, viradas para a referência de cada ponto
    dl = np.roll(PP, -1, 0) - np.roll(PP, 1, 0)
    dt = np.gradient(PP, axis=1)
    Nn = L.nz(np.cross(dl, dt))
    ref = np.zeros((k, 3))
    for i, f in enumerate(F):
        if f[0] == "f":
            ref[i] = frente
        elif f[0] == "c":
            ref[i] = -frente
        else:
            ref[i] = lat * f[1] * np.cos(f[2]) + frente * np.sin(f[2])
    vira = np.einsum("ijk,ik->ij", Nn, ref) < 0
    Nn[vira] *= -1
    # duas metades na textura: frente (miolo + metade da frente da beira) e costas (resto); o meio da beira (0°)
    # entra nas duas
    TEX, HC = L.TEX, L.HC
    vv = (HC + 2 + (TEX - HC - 4) * (1 - t)) / TEX
    i_bf = 6 + 1                    # beira de fora a 0°
    i_bd = k - 2                    # beira de dentro a 0°
    frente_idx = [i_bd, k - 1] + list(range(0, 6)) + [6, i_bf]
    frente_S = [0.0, 0.06] + [Sx[i] for i in range(6)] + [0.94, 1.0]
    costas_idx = [i_bf, 8] + list(range(9, 12)) + [12, i_bd]
    costas_S = [0.0, 0.06, 0.25, 0.5, 0.75, 0.94, 1.0]
    sup = L.Superficie()
    cc = np.clip(0.78 + 0.22 * L.smooth(t0 - 0.05, t0 + 0.35, t), 0, 1)        # o pé mais escuro (contato)
    for idx, Ss, metade in ((frente_idx, frente_S, 0), (costas_idx, costas_S, 1)):
        Pm = PP[idx]
        Nm = Nn[idx]
        S = np.broadcast_to(np.asarray(Ss)[:, None], Pm.shape[:2])
        uu = 0.004 + 0.492 * S + 0.5 * metade
        V, Nv, UV, I = A.grade(Pm, Nm, np.stack([uu, np.broadcast_to(vv[None, :], S.shape)], -1), False)
        I = L.orienta_fora(V, I, Nv)
        cor = np.broadcast_to(cc[None, :], S.shape).copy()
        if metade == 0:
            # fundo da concha mais escuro perto do pé
            mid = 1 - np.abs(2 * S - 1)
            cor *= 1 - 0.25 * mid * (1 - t[None, :]) ** 1.5
        sup.add(V, Nv, UV, cor.ravel(), I)
    # ponta: fecha a seção do alto num ponto
    pt = PP[:, -1].mean(0) + up * 0.06
    for idx, Ss, metade in ((frente_idx, frente_S, 0), (costas_idx, costas_S, 1)):
        ring = PP[idx, -1]
        Vt = np.vstack([pt[None], ring])
        Nt = L.nz(np.vstack([up[None], Nn[idx, -1] + up * 0.5]))
        uu = 0.004 + 0.492 * np.asarray(Ss) + 0.5 * metade
        UVt = np.vstack([[0.004 + 0.246 + 0.5 * metade, vv[-1]], np.stack([uu, np.full(len(idx), vv[-1])], 1)])
        It = np.array([[0, 1 + j, 2 + j] for j in range(len(idx) - 1)])
        It = L.orienta_fora(Vt, It, Nt)
        sup.add(Vt, Nt, UVt, 1.0, It)
    return sup


def malha_orelhas(L, B):
    """o gancho da orelha do gerador: a orelha de cada lado e, junto com a esquerda, a cúpula de cima"""
    def malha(o, lado, base, up, frente):
        C = casco_do_bicho(L, B)
        # o pé da orelha no lado de cima da cabeça (ângulo o["a"], altura o["y"]), entrando o["enterra"] na superfície
        a = math.radians(o["a"]) * lado
        r = float(C.raio(np.array([a]), np.array([o["y"]]))[0]) - o.get("enterra", 0.3)
        base = C.ponto(a, o["y"], r)
        s = orelha_grossa(L, C, o, lado, base, up, frente)
        if lado == 1:
            t = malha_topo(L, C)
            V, N, UV, Cc, I = t.arrays()
            s.add(V, N, UV, Cc, I)
        return s
    return malha


# ================================================================ desenho
def bicho(L):
    cab = acha_cabeca(L)
    folga = folga_grade(L, cab, FOLGA) if cab is not None else FOLGA

    def focinho(p):
        return cunha(L, p, FOC_A, FOC_B, FOC_W[0], FOC_W[1], FOC_H[0], FOC_H[1], 0.45, FOC_P[0], FOC_P[1])

    def queixo(p):
        """queixo de baixo: cunha fina embaixo do focinho, mais estreita, a parte de baixo subindo até o nariz"""
        return cunha(L, p, QUEIXO_A, QUEIXO_B, 2.6, 0.75, 1.4, 0.42, 0.6, 1.2, 1.0)

    def solido(p):
        # crânio: cúpula lisa da testa e do alto da cabeça (por cima da franja e da testa de quem usa)
        f = L.sd_elip(p, CRANIO_C, CRANIO_R)
        # bochechas fofas: volume suave dos lados, embaixo dos olhos (sem aba para fora)
        f = L.smin(f, L.espelha(lambda q: L.sd_elip(q, BOCH_C, BOCH_R))(p), 2.0)
        # garganta e queixo redondos (o pelo de baixo esconde o queixo de gente)
        f = L.smin(f, L.sd_elip(p, GARG_C, GARG_R), 2.0)
        # focinho longo em cunha: largo embaixo dos olhos, fino e comprido até o nariz
        f = L.smin(f, focinho(p), 2.0)
        # sobrancelhas
        f = L.smin(f, L.espelha(lambda q: L.sd_elip(q, (2.9, 1.6, 4.35), (2.1, 0.7, 0.9)))(p), 0.9)
        # queixo de baixo
        f = L.smin(f, queixo(p), 1.2)
        # almofada do nariz
        return L.smin(f, L.sd_elip(p, NARIZ, NARIZ_R), 0.3)

    def no_focinho(c):
        """posição no focinho: t (0 na base, 1 na ponta) e altura relativa na seção (-1 embaixo, 0 no eixo, 1 em cima)"""
        ab = FOC_B - FOC_A
        t = np.clip(((c.P - FOC_A) @ ab) / (ab @ ab), 0, 1)
        q = FOC_A + t[:, None] * ab
        h = FOC_H[1] + (FOC_H[0] - FOC_H[1]) * (1 - t) ** FOC_P[1]
        e = ab / np.linalg.norm(ab)
        ey = np.cross(e, (1.0, 0.0, 0.0))
        ey = ey / np.linalg.norm(ey) * (1 if np.cross(e, (1.0, 0.0, 0.0))[1] >= 0 else -1)
        return ((c.P - q) @ ey) / h, t

    # a boca, vista de lado (z, y): sai de baixo do nariz (risquinho), corre pelo lado do focinho paralela ao dorso e
    # no canto, embaixo da frente do olho, sobe (sorriso); levada de lado até a superfície e pintada por distância em 3D
    BOCA_ZY = [(11.15, -4.62), (10.5, -4.78), (9.5, -4.92), (8.5, -5.0), (7.5, -5.02), (6.5, -4.95), (5.7, -4.75),
               (5.1, -4.45), (4.7, -4.1), (4.45, -3.75)]

    def na_superficie(O, D):
        """primeiro ponto de fora do casco em cada raio O + s D (O dentro), por bisseção no raio do casco"""
        C = casco_do_bicho(L, B)
        lo = np.zeros(len(O))
        hi = np.full(len(O), 9.0)
        for _ in range(36):
            m = 0.5 * (lo + hi)
            q = O + m[:, None] * D
            fora = np.hypot(q[:, 0], q[:, 2] - L.ZA) > C.raio(np.arctan2(q[:, 0], q[:, 2] - L.ZA), q[:, 1])
            hi = np.where(fora, m, hi)
            lo = np.where(fora, lo, m)
        return O + hi[:, None] * D

    def boca_linha():
        if "boca" not in _CACHE:
            zy = np.array(BOCA_ZY)
            # mais pontos (a curva entre eles, Catmull-Rom)
            zy = L.A.catmull(zy, 6)
            O = np.stack([np.zeros(len(zy)), zy[:, 1], zy[:, 0]], 1)
            linha = na_superficie(O, np.tile([1.0, 0.0, 0.0], (len(zy), 1)))
            # o risquinho: do pé do nariz até a frente da boca
            pe = na_superficie(NARIZ[None, :], L.nz(np.array([[0.0, -1.0, -0.3]])))
            _CACHE["boca"] = np.vstack([pe, linha])
        return _CACHE["boca"]

    def boca(c):
        Pl = boca_linha()
        Q = np.stack([np.abs(c.x), c.y, c.z], 1)
        perto = (c.z > 2.0) & (c.y > -7.0) & (c.y < -1.0) & (np.abs(c.x) < 4.5)
        Qp = Q[perto]
        dmin = np.full(len(Qp), 9.0)
        smin_ = np.zeros(len(Qp))
        seg = np.linalg.norm(np.diff(Pl, axis=0), axis=1)
        acum = np.concatenate([[0.0], np.cumsum(seg)])
        for i in range(len(Pl) - 1):
            a_, b_ = Pl[i], Pl[i + 1]
            ab_ = b_ - a_
            tt = np.clip(((Qp - a_) @ ab_) / max(ab_ @ ab_, 1e-9), 0, 1)
            d = np.linalg.norm(Qp - (a_ + tt[:, None] * ab_), axis=1)
            m = d < dmin
            dmin[m] = d[m]
            smin_[m] = (acum[i] + tt[m] * seg[i]) / acum[-1]
        # mais grossa no meio, fina no risquinho e afinando no canto (com uma covinha redonda no fim)
        larg = 0.062 + 0.025 * L.smooth(0.0, 0.12, smin_) * L.smooth(1.0, 0.8, smin_) - 0.012 * L.smooth(0.85, 1.0, smin_)
        v = L.smooth(larg, larg - 0.035, dmin)
        fim = np.linalg.norm(Qp - Pl[-1], axis=1)
        v = np.maximum(v, L.smooth(0.085, 0.05, fim))
        out = np.zeros(len(c.x))
        out[perto] = v
        return out

    def coracao(c, ru):
        """0..1: a máscara branca em coração: dois lóbulos redondos que sobem até embaixo dos olhos, o laranja do dorso
        do focinho descendo entre eles até o nariz, a beira de fora em tufinhos de pelo descendo e fechando no queixo;
        a garganta embaixo do queixo também branca"""
        ang = np.degrees(np.abs(np.arctan2(c.x, c.z - L.ZA)))
        y = c.y
        # beira de cima dos lóbulos (por ângulo): funda perto do focinho, alta no canto de fora do olho
        yb = np.interp(ang, [0, 10, 16, 22, 28, 34, 40, 46, 52, 58, 64, 70],
                       [-3.4, -3.0, -2.45, -1.8, -1.3, -0.85, -0.45, -0.2, -0.2, -0.55, -1.2, -2.1])
        cima = L.smooth(yb + 0.1, yb - 0.1, y + 0.1 * ru)
        # beira de fora (ângulo máximo em cada y), com tufinhos de pelo (dentes que apontam para baixo e para dentro)
        am = np.interp(y, [-11.8, -10.6, -9.6, -8.6, -7.6, -6.6, -5.6, -4.6, -3.6, -2.4, -1.2, 0.0],
                       [0.0, 12.0, 19.0, 26.0, 33.0, 40.0, 47.0, 54.0, 60.0, 63.5, 63.0, 58.0])
        dente = 2.6 * (np.abs(((y + 0.35 * (ang - am) / 6.0) / 1.05) % 1.0 - 0.5) * 2.0) ** 1.6
        fora = L.smooth(am - dente + 1.0 + 0.8 * ru, am - dente - 1.0 + 0.8 * ru, ang)
        # garganta: embaixo do queixo, no meio, branca até a beira
        garg = L.smooth(-9.3, -10.6, y) * L.smooth(30.0, 18.0, ang)
        return np.maximum(cima * fora, garg)

    def pintura(c):
        x, y, z = c.x, c.y, c.z
        ax = np.abs(x)
        ang = np.degrees(np.abs(np.arctan2(x, z - L.ZA)))
        ru = L.fbm(c.P, 0.9, 3, 3)
        ru2 = L.fbm(c.P, 2.6, 2, 8)
        hf, tf = no_focinho(c)
        # --- laranja: o alto da cabeça num laranja ferrugem (igual em y acima de 6,5: a cúpula espelha essa faixa),
        # mais escuro para os lados e atrás; mais claro no dorso do focinho e numa chama no meio da testa
        esc = np.clip(L.smooth(3.0, 6.8, y + 0.4 * ru) * 0.3 + L.smooth(5.0, 8.4, y + 0.4 * ru) * 0.36 +
                      L.smooth(38.0, 85.0, ang + 6.0 * ru) * 0.45, 0, 1)
        cor = L.mix(LARANJA, LARANJA_ESC, esc)
        chama = L.smooth(1.3 + 0.2 * (y - 1.0), 0.3 + 0.1 * (y - 1.0), ax + 0.25 * ru2) * L.smooth(-0.5, 1.5, y) * \
            L.smooth(8.5, 4.0, y)
        cor = L.mix(cor, LARANJA_CLARO, chama * 0.55)
        luz = L.smooth(1.8, 0.2, ax + 0.25 * ru2) * L.smooth(-3.8, -1.8, y) * L.smooth(1.5, -0.5, y)
        cor = L.mix(cor, LARANJA_CLARO, luz * 0.5 * L.smooth(0.15, 0.3, tf))
        # mais escuro em volta dos olhos (máscara de raposa) e uma luz clara em cima de cada olho (sobrancelha)
        cor = L.mix(cor, LARANJA_ESC * 0.85, L.smooth(1.4, 0.25, c.d_olho + 0.15 * ru2) * 0.4)
        sob = L.smooth(1.0, 0.2, np.hypot((ax - 3.1) / 1.9, (y - 1.95 + 0.12 * (ax - 3.1)) / 0.62) + 0.15 * ru2)
        cor = L.mix(cor, LARANJA_CLARO * 1.02, sob * 0.45)
        borda = L.smooth(-0.05, 0.2, hf + 0.05 * ru2) * L.smooth(0.65, 0.2, hf + 0.05 * ru2) * \
            L.smooth(0.12, 0.25, tf) * L.smooth(0.95, 0.75, tf)
        cor = L.mix(cor, LARANJA_ESC * 0.9, borda * 0.4)
        # --- branco: o coração e a metade de baixo do focinho (a de cima laranja até o nariz)
        bran = coracao(c, ru)
        no_foc = L.smooth(0.08, 0.22, tf) * L.smooth(3.8, 2.8, ax)
        bfoc = L.smooth(-0.02, -0.22, hf + 0.06 * ru2)
        bran = bran * (1 - no_foc) + bfoc * no_foc
        # --- sombra pintada (as duas cores): embaixo do focinho e do queixo, faces viradas para baixo, um pouco ao acaso
        sh = L.smooth(-0.1, -0.85, c.n[:, 1]) * 0.35 + L.smooth(0.0, 1.0, -ru) * 0.1
        sh = sh + L.smooth(1.2, 0.0, c.d_beira) * L.smooth(-6.0, -9.0, y) * 0.25
        sh = np.clip(sh, 0, 0.7)
        cor = L.mix(cor, LARANJA_ESC * 0.8, sh * 0.5)
        branco = L.mix(CREME, CREME_SOMBRA, sh * 0.6)
        cor = L.mix(cor, branco, bran)
        _CACHE["bran"] = bran
        return {"cor": cor}

    def nariz_d(c):
        """< 1 dentro do nariz: triângulo arredondado visto de frente (mais largo em cima), só na ponta do focinho"""
        qy = c.y - NARIZ[1]
        k = 1.0 + 0.22 * np.clip(qy / NARIZ_R[1], -1.2, 1.2)
        d = np.hypot(c.x / k / (NARIZ_R[0] + 0.1), qy / (NARIZ_R[1] + 0.1))
        return np.where(c.z > NARIZ[2] - 0.75, d, 9.0)

    def detalhe(c):
        x, y, z = c.x, c.y, c.z
        ax = np.abs(x)
        out = []
        # o branco não fica cinza nos cantos fundos (embaixo do focinho, no canto da boca): clareia antes da sombra
        # de canto do gerador na mesma medida (o laranja continua com a sombra, que dá volume)
        bran = _CACHE.get("bran")
        if bran is not None and len(bran) == len(x):
            ao = np.clip(1.0 - B.get("sombra", 0.22) * np.maximum(c.fundo, 0), 0.55, 1.0)
            k_, est = 2.0, 0.93
            out.append((np.array([k_, k_, k_]), np.clip(bran * est * (1 / ao - 1) / (k_ - est), 0, 1)))
        # nariz preto brilhante: triângulo arredondado (mais largo em cima) visto de frente, por cima da almofada toda
        dn = nariz_d(c)
        out.append((PRETO, L.smooth(1.0, 0.92, dn)))
        db = np.linalg.norm((c.P - (NARIZ + np.array([0.24, 0.34, 0.32]))) / np.array([0.36, 0.14, 0.3]), axis=1)
        out.append((np.array([0.68, 0.68, 0.74]), L.smooth(1.0, 0.4, db) * 0.8 * L.smooth(0.95, 0.75, dn)))
        db2 = np.linalg.norm((c.P - (NARIZ + np.array([-0.32, 0.3, 0.36]))) / np.array([0.13, 0.08, 0.16]), axis=1)
        out.append((np.array([0.52, 0.52, 0.58]), L.smooth(1.0, 0.4, db2) * 0.6 * L.smooth(0.95, 0.75, dn)))
        # contorno preto dos olhos, mais grosso em cima, e o risco do canto de fora puxado para cima e para fora
        cima = L.smooth(-0.3, 0.5, y - 0.18 * (ax - 3.19))
        out.append((PRETO, L.smooth(0.15 + 0.1 * cima, 0.08 + 0.08 * cima, c.d_olho)))
        cx, cy = 3.19 + 1.7 * np.cos(np.radians(12.0)), 1.7 * np.sin(np.radians(12.0))
        dx, dy = ax - cx, y - cy
        an = np.radians(22.0)
        u = dx * np.cos(an) + dy * np.sin(an)
        v = -dx * np.sin(an) + dy * np.cos(an)
        larg = 0.4 * (1 - np.clip(u / 1.0, 0, 1)) ** 1.1 + 0.02
        fl = L.smooth(-0.6, -0.4, u) * L.smooth(1.0, 0.9, u) * L.smooth(larg, larg - 0.06,
                                                                        np.abs(v - 0.02 - 0.12 * u * u))
        out.append((PRETO, fl * (z > -2.0)))
        # boca: o risquinho embaixo do nariz e a linha pelos lados do focinho com o canto para cima (lábio preto fino)
        out.append((PRETO, boca(c) * 0.95))
        return out

    def densidade(c):
        """pinceladas de pelo: cheias em cima e nas bochechas, menos no nariz (fica liso e brilhante)"""
        bran = _CACHE.get("bran")
        menos = 1.0 - 0.3 * bran if bran is not None and len(bran) == len(c.y) else 1.0
        return (0.35 + 0.65 * L.smooth(-8.5, -6.0, c.y)) * L.smooth(1.0, 1.3, nariz_d(c)) * menos

    def fluxo(P):
        """o pelo sai da ponta do focinho: sobe na testa (e reto para cima perto da beira de cima, onde a pintura
        espelha na cúpula), vai para os lados nas bochechas e desce no queixo"""
        d = P - np.array([0.0, -3.6, 12.6])
        d[:, 2] *= 0.35
        d = d / np.linalg.norm(d, axis=1, keepdims=True)
        cima = L.smooth(7.5, 9.5, P[:, 1])[:, None]
        return d * (1 - cima) + np.array([0.0, 1.0, 0.0]) * cima

    def orelha_pintura(S, T, k):
        lado = np.abs(2 * S - 1)
        ru = np.sin(S * 23.0 + T * 7.0) * 0.5 + np.sin(S * 41.0 - T * 13.0) * 0.3
        cor = np.broadcast_to(LARANJA, S.shape + (3,)).copy().reshape(-1, 3)
        cor = L.mix(cor, LARANJA_ESC, (L.smooth(0.1, 0.7, T) * 0.25 + L.smooth(0.8, 1.0, lado) * 0.2).ravel())
        if k == 0:
            # miolo creme em concha: mais escuro e quente no fundo (embaixo, no meio), claro perto da beira laranja
            lim = 0.74 * (1 - T ** 1.25)
            q = lado / np.maximum(lim, 0.05)
            dentro = L.smooth(1.04, 0.9, q + 0.04 * ru) * L.smooth(0.93, 0.78, T)
            fundo = np.clip(1 - q, 0, 1) ** 0.7 * L.smooth(0.9, 0.15, T)
            miolo = L.mix(np.array([0.97, 0.91, 0.85]), np.array([0.5, 0.33, 0.29]), (fundo * 0.85).ravel())
            cor = L.mix(cor, miolo, dentro.ravel())
            # tufo de pelo branco: mechas finas que saem do pé e da beira de dentro e abrem para cima e para fora
            fase = (S - 0.5) / np.maximum(1.0 - 0.8 * T, 0.2) * 52.0 + 0.5 * np.sin(T * 11.0 + S * 7.0)
            mecha = (0.5 + 0.5 * np.cos(fase)) ** 3
            tufo = L.smooth(0.8, 0.25, T) * L.smooth(0.0, 0.1, T) * L.smooth(1.0, 0.6, q)
            cor = L.mix(cor, np.array([1.0, 0.99, 0.97]), (np.clip(tufo * (0.45 + 0.6 * mecha), 0, 1) * dentro).ravel())
            pt = L.smooth(0.74, 0.84, T + 0.05 * ru)
        else:
            # costas: escuras em cima (a ponta preta desce mais pelas costas)
            pt = L.smooth(0.5, 0.64, T + 0.04 * ru + 0.12 * L.smooth(0.6, 1.0, lado))
        cor = L.mix(cor, PRETO, pt.ravel())
        return cor.reshape(S.shape + (3,))

    B = dict(nome="mascara_raposa", solido=solido, emenda=1.1, contorno=CONTORNO, folga=folga, tris=3100,
             olho="amendoa", olho_w=1.72, olho_h=0.9, olho_incl=13.0, sombra=0.25,
             pintura=pintura, detalhe=detalhe,
             pelo=dict(fluxo=fluxo, densidade=densidade, n=19000, comp=(0.45, 1.1), larg=(0.035, 0.07),
                       alfa=(0.28, 0.55), f_escuro=(0.72, 0.9), f_claro=(1.1, 1.26)),
             orelha=dict(a=57.0, y=7.0, w=7.6, h=6.9, abre=35.0, tras=4.0, gira=22.0, concha=1.1, grossura=1.25,
                         bojo=0.75, curva=0.25, torto=0.45, afunda=1.4, desce=2.2, enterra=0.3, pintura=orelha_pintura))
    B["orelha"]["malha"] = malha_orelhas(L, B)
    return B
