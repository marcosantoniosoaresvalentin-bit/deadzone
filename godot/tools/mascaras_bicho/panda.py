"""Máscara Panda: rosto redondo branco-marfim, manchas pretas em gota caídas para fora em volta dos olhos, focinho
curto e fofo com nariz preto brilhante e boquinha em "w", bochechas cheias com um rosado leve e orelhas pretas
redondas e grossas (de pelúcia) presas no alto da máscara."""
import math

import numpy as np

# contorno (ângulo em graus em volta da cabeça, y em cm) do lado esquerdo, de cima no meio até embaixo no meio:
# testa em arco, lados redondos descendo pelas bochechas e queixo largo
CONTORNO = [(0, 8.5), (12, 8.3), (24, 7.8), (35, 7.05), (46, 6.1), (57, 4.85), (68, 3.4), (78, 1.6), (86, -0.6),
            (90, -3.0), (89, -5.6), (84, -7.8), (75, -9.4), (62, -10.5), (46, -11.35), (26, -11.95), (0, -12.25)]

BRANCO = np.array([0.91, 0.895, 0.86])        # marfim quente
CINZA = np.array([0.74, 0.75, 0.78])          # sombra fria pintada (beira, cantos)
PRETO = np.array([0.075, 0.07, 0.082])
PRETO_LUZ = np.array([0.2, 0.195, 0.215])
ORELHA_MIOLO = np.array([0.23, 0.205, 0.205])
ROSA = np.array([0.96, 0.58, 0.6])
IRIS = np.array([0.17, 0.11, 0.08])
NARIZ = np.array([0.0, -4.15, 7.15])            # centro do nariz esculpido
BOCA_Y = -5.68          # onde o risco do nariz encontra o "w" da boca
BOCA_R = 0.86           # raio de cada metade do "w"
NARIZ_R = np.array([1.2, 0.74, 0.62])

# mancha dos olhos: gota que desce para fora (sentido do eixo, a partir do olho), com o olho na parte de cima
MANCHA_ANG = math.radians(-52.0)
MANCHA_DESL = 0.75      # centro da gota a partir do olho, ao longo do eixo (cm)
MANCHA_A = 3.0          # meio comprimento (cm)
MANCHA_B = 1.95         # meia largura (cm)
MANCHA_OVO = 0.2        # mais larga embaixo


def mancha_d(c, olho_x=3.19, olho_y=0.0):
    """< 1 dentro da mancha (gota), medida normalizada"""
    ax = np.abs(c.x)
    d = np.array([math.cos(MANCHA_ANG), math.sin(MANCHA_ANG)])
    n = np.array([-d[1], d[0]])
    cx, cy = olho_x + MANCHA_DESL * d[0], olho_y + MANCHA_DESL * d[1]
    px, py = ax - cx, c.y - cy
    s = px * d[0] + py * d[1]
    w = px * n[0] + py * n[1]
    larg = MANCHA_B * (1 + MANCHA_OVO * np.clip(s / MANCHA_A, -1, 1))
    return np.hypot(s / MANCHA_A, w / larg), s / MANCHA_A, w / larg


def nariz_d(c):
    """< 1 dentro do nariz: triângulo arredondado (mais largo em cima) visto de frente"""
    qy = c.y - NARIZ[1]
    k = 1.0 + 0.28 * np.clip(qy / NARIZ_R[1], -1.2, 1.2)
    d = np.hypot(c.x / k / (NARIZ_R[0] + 0.04), qy / (NARIZ_R[1] + 0.04))
    return np.where(c.z > NARIZ[2] - 1.0, d, 9.0)


def orelha_malha(L):
    """orelha de pelúcia: disco grosso de beira redonda (frente com concha rasa, costas abauladas), fechado; a parte
    de baixo fica enterrada no casco. UV plano na faixa de baixo da textura (frente à esquerda, costas à direita)"""
    TEX, HC = L.TEX, L.HC

    def malha(o, lado, base, up, frente):
        R = o["w"] * 0.5
        sx = o.get("larg", 1.0)
        fora = L.nz(np.cross(up, frente)) * lado
        cen = base + up * (R * o.get("centro", 0.55))
        nr, nf = o.get("nr", 4), o.get("nf", 26)
        th = np.concatenate([[0.0], np.linspace(0, math.pi / 2, nr + 1)[1:]])
        th = math.pi / 2 * np.sin(th / (math.pi / 2) * math.pi / 2) ** 0.9     # mais anéis perto da beira
        ph = np.linspace(0, 2 * math.pi, nf, endpoint=False)
        TH, PH = np.meshgrid(th, ph, indexing="ij")
        sup = L.Superficie()

        def pos(TH, PH, k):
            rho = np.sin(TH)
            X = R * sx * rho * np.cos(PH)
            Y = R * rho * np.sin(PH)
            if k == 0:
                Z = o.get("frente_g", 0.5) * np.cos(TH) - o.get("concha", 0.7) * np.cos(TH) ** 2
            else:
                Z = -o.get("grossura", 0.95) * np.cos(TH)
            # a orelha deita um pouco para trás em cima (acompanha a cabeça)
            Z = Z - o.get("curva", 0.25) * (Y / R) ** 2 * (Y > 0)
            return (cen[None, None, :] + fora[None, None, :] * X[..., None] + up[None, None, :] * Y[..., None]
                    + frente[None, None, :] * Z[..., None]), X, Y

        for k in (0, 1):
            P, X, Y = pos(TH, PH, k)
            # normal pelas derivadas (theta, phi), virada para fora (frente na frente, trás atrás)
            e = 1e-3
            Pt = pos(TH + e, PH, k)[0] - pos(np.maximum(TH - e, 0), PH, k)[0]
            Pp = pos(np.maximum(TH, 0.02), PH + e, k)[0] - pos(np.maximum(TH, 0.02), PH - e, k)[0]
            Nn = L.nz(np.cross(Pt, Pp))
            ref = frente if k == 0 else -frente
            radial = L.nz(fora[None, None, :] * X[..., None] + up[None, None, :] * Y[..., None] + 1e-6)
            refv = ref[None, None, :] * np.cos(TH)[..., None] + radial * np.sin(TH)[..., None]
            vira = np.einsum("ijk,ijk->ij", Nn, refv) < 0
            Nn[vira] *= -1
            Nn[0] = ref
            S = 0.5 + 0.5 * X / (R * sx)
            T = 0.5 + 0.5 * Y / R
            uu = 0.006 + 0.488 * (S if k == 0 else 1 - S) + (0.5 if k == 1 else 0.0)
            vv = (HC + 3 + (TEX - HC - 6) * (1 - T)) / TEX
            # vértices: o centro uma vez só, depois os anéis
            V = np.concatenate([P[0, :1], P[1:].reshape(-1, 3)])
            N = np.concatenate([Nn[0, :1], Nn[1:].reshape(-1, 3)])
            UV = np.concatenate([np.stack([uu[0, :1], vv[0, :1]], -1), np.stack([uu[1:], vv[1:]], -1).reshape(-1, 2)])
            I = []
            for j in range(nf):
                I.append([0, 1 + j, 1 + (j + 1) % nf])
            for r in range(nr - 1):
                o0, o1 = 1 + r * nf, 1 + (r + 1) * nf
                for j in range(nf):
                    j1 = (j + 1) % nf
                    I.append([o0 + j, o1 + j, o1 + j1])
                    I.append([o0 + j, o1 + j1, o0 + j1])
            I = np.array(I)
            I = L.orienta_fora(V, I, N)
            Tv = np.concatenate([T[0, :1], T[1:].ravel()])
            cc = 0.72 + 0.28 * L.smooth(0.05, 0.5, Tv)
            sup.add(V, N, UV, cc, I)
        return sup
    return malha


def orelha_pintura(L):
    def pin(S, T, k):
        X, Y = 2 * S - 1, 2 * T - 1
        rho = np.hypot(X, Y)
        ru = L.fbm(np.stack([S * 9.0, T * 9.0, np.full_like(S, 3.0 + k)], -1), 1.0, 3, 21 + k)
        cor = np.broadcast_to(PRETO, S.shape + (3,)).copy().reshape(-1, 3)
        if k == 0:
            # miolo um pouco mais claro (concha)
            m = L.smooth(0.8, 0.4, rho + 0.06 * ru)
            cor = L.mix(cor, ORELHA_MIOLO, (m * 0.9).ravel())
        else:
            cor = L.mix(cor, PRETO_LUZ * 0.7, (L.smooth(0.2, 1.0, Y) * 0.3).ravel())
        # beira da orelha pega luz (pelo da borda)
        cor = L.mix(cor, PRETO_LUZ * 0.85, (L.smooth(0.8, 0.97, rho) * L.smooth(-0.6, 0.6, Y) * 0.6).ravel())
        return cor.reshape(S.shape + (3,))
    return pin


def sombra_orelha(L, c, o):
    """0..1: sombra de contato no casco em volta de onde a orelha encosta (as mesmas contas de posição da biblioteca:
    base na beira de cima perto do ângulo da orelha, desce e enterra; disco no plano (fora, up), normal frente)"""
    pc = np.array(CONTORNO, float)
    lado_c = np.vstack([pc, (pc * [-1, 1])[::-1][1:-1]])
    ctrl = np.vstack([lado_c[-1:], lado_c, lado_c[:2]])
    cur = L.A.catmull(ctrl, 8)[8:-8]
    a_c, y_c = np.radians(cur[:, 0]), cur[:, 1]
    ang = np.arctan2(c.x, c.z - L.ZA)
    out = np.zeros(c.N)
    R = o["w"] * 0.5
    for lado in (1, -1):
        a = math.radians(o["a"]) * lado
        yb = float(y_c[np.abs(a_c - a) < math.radians(4)].max()) - o.get("desce", 1.2)
        i = np.argmin((ang - a) ** 2 * 60.0 + (c.y - yb) ** 2 + 50.0 * (c.d_beira <= 0))
        rad = np.array([math.sin(a), 0.0, math.cos(a)])
        base = c.P[i] - rad * o.get("enterra", 0.3)
        ab = math.radians(o["abre"]) * lado
        tr = math.radians(o["tras"])
        up = np.array([math.sin(ab), math.cos(ab), 0.0])
        up = L.nz(up * math.cos(tr) + np.array([0, 0, -1.0]) * math.sin(tr))
        gi = math.radians(o["gira"]) * lado
        fr = np.array([math.sin(gi), 0.0, math.cos(gi)])
        fr = L.nz(fr - up * fr.dot(up))
        fora = L.nz(np.cross(up, fr)) * lado
        cen = base + up * (R * o.get("centro", 0.55))
        q = c.P - cen
        X, Y, H = q @ fora, q @ up, q @ fr
        rho = np.hypot(X / o.get("larg", 1.0), Y) / R
        s = L.smooth(1.3, 0.99, rho) ** 1.3 * L.smooth(1.0, 0.2, np.abs(H)) * L.smooth(0.25, -0.3, Y / R)
        out = np.maximum(out, s)
    return out


def bicho(L):
    orelha = dict(tipo="redonda", a=38.0, w=5.8, h=4.6, abre=24.0, tras=14.0, gira=26.0,
                  desce=1.2, enterra=-0.25, centro=0.48, larg=1.0, concha=0.6, frente_g=1.0,
                  grossura=1.4, curva=0.25, fora=PRETO, dentro=PRETO_LUZ, ponta=PRETO,
                  malha=orelha_malha(L), pintura=orelha_pintura(L))

    def solido(p):
        # testa redonda (por cima dos calombos da testa) e o rosto de baixo cheio, bochechas e papada numa forma só
        f = L.sd_elip(p, (0, 7.0, -2.0), (7.0, 5.0, 8.0))
        f = L.smin(f, L.sd_elip(p, (0, -5.0, -2.0), (7.0, 6.0, 7.0)), 1.5)
        f = L.smin(f, L.espelha(lambda q: L.sd_elip(q, (4.0, -6.0, -2.0), (3.5, 3.5, 3.5)))(p), 1.5)
        # maçãs das bochechas (onde vai o rosado)
        f = L.smin(f, L.espelha(lambda q: L.sd_elip(q, (4.1, -4.9, 2.55), (2.2, 1.9, 1.6)))(p), 1.4)
        # focinho curto: corpo redondo, ponte suave vindo de entre os olhos, almofadas dos bigodes e o nariz por cima
        g = L.sd_elip(p, (0, -5.0, 4.3), (3.1, 2.5, 2.75))
        g = L.smin(g, L.sd_capsula(p, (0, -0.6, 3.4), (0, -3.6, 5.6), 1.1), 1.2)
        g = L.smin(g, L.espelha(lambda q: L.sd_elip(q, (1.35, -5.75, 5.35), (1.65, 1.35, 1.45)))(p), 0.6)
        # nariz em triângulo arredondado (mais largo em cima)
        q = p - NARIZ
        k = 1.0 + 0.28 * np.clip(q[:, 1] / NARIZ_R[1], -1.2, 1.2)
        q = np.stack([q[:, 0] / k, q[:, 1], q[:, 2]], 1)
        g = L.smin(g, L.sd_elip(q, (0, 0, 0), NARIZ_R), 0.35)
        # queixinho e o queixo redondo embaixo (esconde a ponta do queixo de gente)
        g = L.smin(g, L.sd_elip(p, (0, -8.1, 2.9), (2.2, 1.5, 1.5)), 0.9)
        f = L.smin(f, L.sd_elip(p, (0, -8.6, 0.5), (4.6, 3.2, 3.0)), 1.2)
        return L.smin(f, g, 1.3)

    def pintura(c):
        y = c.y
        ru = L.fbm(c.P, 1.0, 3, 7)
        ru2 = L.fbm(c.P, 3.1, 2, 13)
        cor = np.tile(BRANCO, (c.N, 1))
        # sombra fria pintada perto da beira e no alto da testa
        cor = L.mix(cor, CINZA, L.smooth(1.6, 0.0, c.d_beira) * 0.45)
        cor = L.mix(cor, CINZA, L.smooth(5.5, 9.0, y) * 0.18)
        # embaixo do queixo vai ficando na sombra (o rosto parece mais curto e redondo)
        cor = L.mix(cor, CINZA * 0.95, L.smooth(-7.8, -11.8, y) * 0.5)
        # mancha dos olhos (gota) com a beira de pelo e um brilho fosco no pelo (em cima, para fora)
        md, ms, mw = mancha_d(c)
        m = md + 0.05 * ru + 0.035 * ru2
        brilho = L.smooth(0.2, 0.9, mw - 0.35 * ms) * L.smooth(0.98, 0.6, md) * 0.55
        preto = L.mix(np.tile(PRETO, (c.N, 1)), PRETO_LUZ, brilho)
        cor = L.mix(cor, preto, L.smooth(1.03, 0.96, m))
        # sombra de contato embaixo das orelhas
        cor = L.mix(cor, CINZA * 0.62, sombra_orelha(L, c, orelha) * 0.6)
        return {"cor": cor}

    def detalhe(c):
        x, y, z = c.x, c.y, c.z
        ax = np.abs(x)
        out = []
        # rosado das bochechas
        bl = np.hypot((ax - 4.3) / 1.3, (y + 4.75) / 0.85)
        out.append((ROSA, L.smooth(1.0, 0.1, bl) * 0.48 * L.smooth(1.2, 2.2, z)))
        # olho: íris castanha bem escura em volta do furo, contorno preto e o brilho em cima, para dentro
        de = np.hypot(ax - 3.19, y)
        out.append((IRIS, L.smooth(1.44, 1.33, de) * L.smooth(0.0, 0.12, c.d_olho) * 0.9))
        out.append((PRETO * 0.5, L.smooth(0.07, 0.0, np.abs(de - 1.42)) * 0.9))
        g = np.hypot(ax - (3.19 - 0.72), y - 0.95) / 0.19
        out.append((np.array([0.98, 0.98, 1.0]), L.smooth(1.0, 0.55, g)))
        g2 = np.hypot(ax - (3.19 + 1.0), y + 0.92) / 0.09
        out.append((np.array([0.9, 0.9, 0.95]), L.smooth(1.0, 0.4, g2) * 0.8))
        # nariz preto com brilho pintado (desenhado de frente, em x e y: a beira fica lisa)
        dn = nariz_d(c)
        out.append((PRETO * 0.8, L.smooth(1.0, 0.93, dn)))
        hl = np.hypot((x + 0.3) / 0.38, (y - NARIZ[1] - 0.42) / 0.17)
        out.append((np.array([0.8, 0.8, 0.85]), L.smooth(1.0, 0.25, hl) * 0.8 * L.smooth(0.92, 0.75, dn)))
        hl2 = np.hypot((x - 0.42) / 0.16, (y - NARIZ[1] - 0.44) / 0.1)
        out.append((np.array([0.7, 0.7, 0.75]), L.smooth(1.0, 0.3, hl2) * 0.5 * L.smooth(0.92, 0.75, dn)))
        # boca: risco do nariz para baixo e o "w"
        pe = NARIZ[1] - NARIZ_R[1] + 0.05
        risco = L.smooth(0.1, 0.045, ax) * L.smooth(pe + 0.05, pe - 0.1, y) * L.smooth(BOCA_Y - 0.15, BOCA_Y, y)
        dw = np.hypot(ax - BOCA_R, y - BOCA_Y)
        # traço de pincel: mais grosso embaixo do arco, afinando nas pontas
        larg = 0.06 + 0.05 * L.smooth(BOCA_Y - 0.2, BOCA_Y - BOCA_R, y)
        arco = L.smooth(larg, larg - 0.055, np.abs(dw - BOCA_R)) * L.smooth(BOCA_Y + 0.1, BOCA_Y - 0.15, y) * \
            L.smooth(2 * BOCA_R + 0.17, 2 * BOCA_R + 0.02, ax)
        boca = np.maximum(risco, arco) * L.smooth(4.5, 5.5, z)
        out.append((PRETO * 1.3, boca * 0.92))
        return out

    def densidade(c):
        # sem pinceladas no nariz (fica liso e brilhante)
        return L.smooth(1.0, 1.35, nariz_d(c))

    def fluxo(P):
        d = P - np.array([0.0, -4.6, 9.0])
        d[:, 2] *= 0.3
        return d

    return dict(nome="mascara_panda", solido=solido, emenda=1.2, contorno=CONTORNO, folga=0.6,
                olho="redondo", olho_w=1.02, olho_h=0.98, olho_incl=0.0, sombra=0.36, tris=3700,
                pintura=pintura, detalhe=detalhe,
                pelo=dict(fluxo=fluxo, n=16000, densidade=densidade, comp=(0.45, 1.0), larg=(0.035, 0.065),
                          alfa=(0.25, 0.5), escuro=0.55, f_escuro=(0.84, 0.94), f_claro=(1.03, 1.1), curva=0.1),
                orelha=orelha)
