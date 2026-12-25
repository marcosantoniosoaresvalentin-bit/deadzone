#!/usr/bin/env python3
# ÍCONES DOS GESTOS (2/2): gera assets/emotes/<id>.png (256x256 RGBA, fundo transparente) para os 10 gestos novos,
# no estilo do ícone aprovado do "Vem!" (assets/emotes/vem.png): boneco branco liso e brilhante, sem rosto, cabeça de
# ovo, mãos com dedos simples e pés de sapatinho, na pose do gesto, com arcos de movimento perto da parte que mexe,
# sombra escura suave atrás e recorte quadrado com margem (arcos, borda, sombra e recorte são os do gerador do Vem!,
# tools/emotes/gen_icone_vem.py, com os mesmos valores).
# A pose vem do jogo: tools/emotes/poses/<id>.json, exportado por tools/emotes/pose_icone.gd (posições das
# articulações no tempo ICONE de scripts/gestos/<id>.gd). O boneco é um SDF (cápsulas afinando entre as articulações,
# com curva lisa no cotovelo e no joelho, tronco e quadril com união suave, cabeça ovo, mão em luva + dedos,
# sapatinho) desenhado por ray marching em numpy, com luz de cima/frente, preenchimento, oclusão de ambiente, sombra
# suave e brilho especular.
# O objeto do gesto (pistola, katana, troféu, bandeira, guitarra) também vira SDF branco, no lugar que o jogo põe.
#
# Uso (na pasta godot/):
#   python3 tools/emotes/gen_icones_gestos.py [ids...] [--folha=/caminho/folha.jpg] [--grande=/pasta] [--proc=N]
#     ids        só esses gestos (padrão: os 10)
#     --folha    também grava uma folha de conferência JPEG (os ícones sobre amarelo-escuro e sobre escuro)
#     --grande   também grava o render grande (antes do recorte) de cada um nessa pasta, para conferir
#     --proc     quantos processos em paralelo (padrão: até 4)
# Quando as animações mudarem: rode antes tools/emotes/pose_icone.gd (uso no topo dele) para atualizar os JSON.
import json
import math
import os
import sys
import time

import numpy as np
from PIL import Image, ImageFilter

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
sys.dont_write_bytecode = True   # não deixa __pycache__ em tools/emotes
import gen_icone_vem as VEM  # noqa: E402  (arcos, borda cinza, sombra e recorte: as mesmas funções e valores)

POSES = os.path.join(AQUI, "poses")
PASTA = os.path.normpath(os.path.join(AQUI, "..", "..", "assets", "emotes"))
IDS = ["esperando", "chora_nao", "gargalhada", "pistoleiro", "samurai", "campeao", "bandeira", "passinho", "robo",
       "guitarra"]

# ---------------------------------------------------------------- por gesto
# Câmera: yaw = giro em volta do boneco (graus; 0 = de frente, positivo = vai para a esquerda dele, a direita de
# quem olha), pitch = de cima (graus), fov = abertura (graus). obj = escala do objeto (lê melhor pequeno), em volta
# de obj_piv (ponto do objeto, em metros no espaço dele; padrão a origem: a pegada da mão). mao = escala das mãos
# (padrão ESC_MAO; menor quando a mão encosta no corpo, como mãos na cintura).
# Arcos: (âncora, dx, dy, raio, ângulo inicial, ângulo final, espessura), em pixels da tela grande (o boneco ocupa
# ALVO_PX, como na fonte do Vem!); a âncora é um osso projetado (ex. "RightHand") ou um ponto do objeto
# ("obj:x,y,z", em metros no espaço dele), ou "mao_R"/"mao_L"/"cabeca" (o meio da mão/cabeça desenhada);
# 0° = direita, -90° = cima, como em gen_icone_vem.py.
def par(anc, ang, r=80, dx=0, dy=0, abre=38, grosso=1.0):
    """dois arcos do lado de fora de uma parte (como os das mãos do Vem!): ang = para onde abrem (graus, 0 = direita,
    -90 = cima), r = raio do arco de dentro (o de fora é 36 px maior); grosso = espessura (vezes a padrão, para os
    ícones em que o conjunto fica mais largo e tudo diminui no recorte)"""
    g = float(grosso)
    return [(anc, dx, dy, r, ang - abre, ang + abre, 32 * g),
            (anc, dx, dy, r + 36 * g, ang - abre + 8, ang + abre - 8, 28 * g)]


CFG = {
    "esperando": dict(yaw=20, pitch=12, fov=34, arcos=par("RightToe_End", -125, r=62, dx=12, dy=-4)),
    "chora_nao": dict(yaw=15, pitch=12, fov=34,
                      arcos=par("mao_R", 180, r=62, dx=-8) + par("mao_L", 0, r=90)),
    "gargalhada": dict(yaw=-40, pitch=12, fov=34,
                       arcos=par("cabeca", -32, r=108, abre=32) + par("mao_L", 10, r=78, abre=34)),
    "pistoleiro": dict(yaw=15, pitch=12, fov=34, obj=1.5,
                       arcos=par("obj:0,0.0,0.05", -165, r=96)),
    "samurai": dict(yaw=-30, pitch=12, fov=34, obj=1.0,
                    arcos=[("RightArm", 0, 0, 580, 141, 181, 46), ("RightArm", 0, 0, 530, 147, 175, 38)]),
    "campeao": dict(yaw=-70, pitch=0, fov=34, obj=1.25,
                    arcos=par("obj:0,0.06,0", -150, r=104, abre=30) + par("obj:0,0.06,0", -10, r=100)),
    "bandeira": dict(yaw=-20, pitch=12, fov=34, obj=1.0, obj_piv=(0, -0.55, 0), mao=1.2,   # fincada (pé da haste)
                     arcos=par("obj:0.83,0.86,0", 0, r=92, dx=-30, grosso=1.2)),
    "passinho": dict(yaw=30, pitch=12, fov=34,
                     arcos=par("RightFoot", 180, r=104, dx=-37, dy=30) + par("RightFoot", 0, r=104, dx=-37, dy=30)),
    "robo": dict(yaw=-10, pitch=12, fov=34, arcos=par("mao_R", 180, r=85) + par("mao_L", 0, r=85)),
    "guitarra": dict(yaw=-20, pitch=12, fov=34, obj=1.0,
                     arcos=par("mao_R", 180, r=80, dy=-30) + par("mao_R", 0, r=80, dy=-30)),
}

TELA = 1400           # tela grande (quadrada) do render
ALVO_PX = 1100        # maior lado do boneco na tela grande (~ o da fonte do Vem!, 1254 px com margem)
LADO = VEM.LADO       # 256

# ---------------------------------------------------------------- luz e material (direções no espaço da câmera:
# x = direita de quem olha, y = cima, z = para a câmera)
LUZ = np.array([-0.3, 0.45, 0.84])         # principal: da frente, um pouco de cima e da esquerda
LUZ2 = np.array([0.75, 0.05, 0.45])        # preenchimento: da direita, mais baixa
FORCA = dict(chave=0.75, enche=0.12, amb=0.3, expo=3.6, espec=0.25, brilho=40.0, borda=0.06, embrulha=0.2,
             piso_ao=0.45, sombra=0.6, perfil=0.5, ceu0=0.75, ao_gama=1.6)


# ================================================================ SDF: peças (pontos em x, y, z separados)
def _nrm(v):
    v = np.asarray(v, float)
    n = float(np.linalg.norm(v))
    return v / n if n > 1e-12 else v


def _orto(v, ref):
    v = np.asarray(v, float)
    return _nrm(v - ref * float(np.dot(v, ref)))


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


class Esfera:
    def __init__(s, c, r):
        s.c = np.asarray(c, float)
        s.r = float(r)

    def d(s, x, y, z):
        return np.sqrt((x - s.c[0]) ** 2 + (y - s.c[1]) ** 2 + (z - s.c[2]) ** 2) - s.r

    def esfera(s):
        return s.c, s.r

    def amostras(s):
        return [(s.c, s.r)]


class Cone:
    """cápsula afinando (round cone): esfera de raio r1 em a, esfera de raio r2 em b, ligadas pelas tangentes"""

    def __init__(s, a, b, r1, r2=None):
        s.a = np.asarray(a, float)
        s.b = np.asarray(b, float)
        s.r1 = float(r1)
        s.r2 = float(r1 if r2 is None else r2)
        ba = s.b - s.a
        s.ba = ba
        s.l2 = float(ba @ ba)
        s.rr = s.r1 - s.r2
        s.tipo = 0
        if s.l2 < 1e-12 or abs(s.rr) >= math.sqrt(s.l2) - 1e-6:
            s.tipo = 2                        # uma esfera engole a outra
            if s.r2 > s.r1:
                s.a, s.r1 = s.b, s.r2
        elif abs(s.rr) < 1e-5:
            s.tipo = 1                        # cápsula reta (mais barata)
        s.a2 = s.l2 - s.rr * s.rr
        s.il2 = 1.0 / max(s.l2, 1e-12)

    def d(s, x, y, z):
        a = s.a
        if s.tipo == 2:
            return np.sqrt((x - a[0]) ** 2 + (y - a[1]) ** 2 + (z - a[2]) ** 2) - s.r1
        ba = s.ba
        px, py, pz = x - a[0], y - a[1], z - a[2]
        yv = px * ba[0] + py * ba[1] + pz * ba[2]
        if s.tipo == 1:
            h = np.clip(yv * s.il2, 0.0, 1.0)
            return np.sqrt((px - ba[0] * h) ** 2 + (py - ba[1] * h) ** 2 + (pz - ba[2] * h) ** 2) - s.r1
        l2 = s.l2
        qx, qy, qz = px * l2 - ba[0] * yv, py * l2 - ba[1] * yv, pz * l2 - ba[2] * yv
        x2 = qx * qx + qy * qy + qz * qz
        zv = yv - l2
        y2 = yv * yv * l2
        z2 = zv * zv * l2
        k = math.copysign(1.0, s.rr) * s.rr * s.rr * x2
        d_b = np.sqrt(x2 + z2) * s.il2 - s.r2
        d_a = np.sqrt(x2 + y2) * s.il2 - s.r1
        d_m = (np.sqrt(np.maximum(x2 * s.a2 * s.il2, 0.0)) + yv * s.rr) * s.il2 - s.r1
        return np.where(np.sign(zv) * s.a2 * z2 > k, d_b, np.where(np.sign(yv) * s.a2 * y2 < k, d_a, d_m))

    def esfera(s):
        if s.tipo == 2:
            return s.a, s.r1
        return (s.a + s.b) * 0.5, math.sqrt(s.l2) * 0.5 + max(s.r1, s.r2)

    def amostras(s):
        if s.tipo == 2:
            return [(s.a, s.r1)]
        return [(s.a + s.ba * t, s.r1 + (s.r2 - s.r1) * t) for t in np.linspace(0, 1, 6)]


class _Local:
    """peça com centro e eixos próprios (linhas de R: eixos unitários no mundo)"""

    def _loc(s, x, y, z):
        c, R = s.c, s.R
        px, py, pz = x - c[0], y - c[1], z - c[2]
        return (px * R[0, 0] + py * R[0, 1] + pz * R[0, 2], px * R[1, 0] + py * R[1, 1] + pz * R[1, 2],
                px * R[2, 0] + py * R[2, 1] + pz * R[2, 2])

    def amostras(s):
        c, r = s.esfera()
        return [(c, r)]


class Elipsoide(_Local):
    def __init__(s, c, R, rad):
        s.c = np.asarray(c, float)
        s.R = np.asarray(R, float)
        s.rad = np.asarray(rad, float)

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        r = s.rad
        u0, v0, w0 = u / r[0], v / r[1], w / r[2]
        k0 = np.sqrt(u0 * u0 + v0 * v0 + w0 * w0)
        k1 = np.sqrt((u0 / r[0]) ** 2 + (v0 / r[1]) ** 2 + (w0 / r[2]) ** 2)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)

    def esfera(s):
        return s.c, float(s.rad.max())


class CaixaR(_Local):
    """caixa de cantos arredondados: meias medidas h (com a borda), raio da borda r"""

    def __init__(s, c, R, h, r):
        s.c = np.asarray(c, float)
        s.R = np.asarray(R, float)
        s.h = np.asarray(h, float)
        s.r = float(r)

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        qx = np.abs(u) - (s.h[0] - s.r)
        qy = np.abs(v) - (s.h[1] - s.r)
        qz = np.abs(w) - (s.h[2] - s.r)
        fora = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2)
        return fora + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0.0) - s.r

    def esfera(s):
        return s.c, float(np.linalg.norm(s.h))


class Toro(_Local):
    """anel no plano dos eixos 0 e 1 (em volta do eixo 2)"""

    def __init__(s, c, R, ra, rt):
        s.c = np.asarray(c, float)
        s.R = np.asarray(R, float)
        s.ra = float(ra)
        s.rt = float(rt)

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        q = np.sqrt(u * u + v * v) - s.ra
        return np.sqrt(q * q + w * w) - s.rt

    def esfera(s):
        return s.c, s.ra + s.rt


class CilindroR(_Local):
    """cilindro de bordas arredondadas em volta do eixo 1 (y local), de meia altura hh e raio ra"""

    def __init__(s, c, R, ra, hh, r=0.002):
        s.c = np.asarray(c, float)
        s.R = np.asarray(R, float)
        s.ra = float(ra)
        s.hh = float(hh)
        s.r = float(r)

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        dx = np.sqrt(u * u + w * w) - (s.ra - s.r)
        dy = np.abs(v) - (s.hh - s.r)
        return np.minimum(np.maximum(dx, dy), 0.0) + np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2) - s.r

    def esfera(s):
        return s.c, math.hypot(s.ra, s.hh)


class Prisma(_Local):
    """polígono no plano xy local (metros), com espessura 2*hz em z e borda arredondada r"""

    def __init__(s, c, R, poly, hz, r=0.003):
        s.c = np.asarray(c, float)
        s.R = np.asarray(R, float)
        s.v = np.asarray(poly, float)
        s.hz = float(hz)
        s.r = float(r)

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        V = s.v
        n = len(V)
        dd = (u - V[0, 0]) ** 2 + (v - V[0, 1]) ** 2
        sg = np.ones_like(u)
        j = n - 1
        for i in range(n):
            ex, ey = V[j, 0] - V[i, 0], V[j, 1] - V[i, 1]
            wx, wy = u - V[i, 0], v - V[i, 1]
            t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0.0, 1.0)
            bx, by = wx - ex * t, wy - ey * t
            dd = np.minimum(dd, bx * bx + by * by)
            c1 = v >= V[i, 1]
            c2 = v < V[j, 1]
            c3 = ex * wy > ey * wx
            troca = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
            sg = np.where(troca, -sg, sg)
            j = i
        d2 = sg * np.sqrt(dd) + s.r
        dz = np.abs(w) - (s.hz - s.r)
        return np.minimum(np.maximum(d2, dz), 0.0) + np.sqrt(np.maximum(d2, 0) ** 2 + np.maximum(dz, 0) ** 2) - s.r

    def esfera(s):
        return s.c, float(np.sqrt((s.v ** 2).sum(1)).max()) + s.hz


class Estrela(_Local):
    """estrela de 5 pontas no plano xy local (raio re, fundo das pontas rf*re), espessura 2*hz"""

    def __init__(s, c, R, re, rf, hz, r=0.002):
        s.c = np.asarray(c, float)
        s.R = np.asarray(R, float)
        s.re = float(re)
        s.rf = float(rf)
        s.hz = float(hz)
        s.r = float(r)

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        k1x, k1y = 0.809016994375, -0.587785252292
        k2x, k2y = -k1x, k1y
        px, py = np.abs(u), v
        t = np.maximum(k1x * px + k1y * py, 0.0) * 2.0
        px, py = px - t * k1x, py - t * k1y
        t = np.maximum(k2x * px + k2y * py, 0.0) * 2.0
        px, py = px - t * k2x, py - t * k2y
        px = np.abs(px)
        py = py - s.re
        bax, bay = s.rf * (-k1y), s.rf * k1x - 1.0
        h = np.clip((px * bax + py * bay) / (bax * bax + bay * bay), 0.0, s.re)
        qx, qy = px - bax * h, py - bay * h
        d2 = np.sqrt(qx * qx + qy * qy) * np.sign(py * bax - px * bay) + s.r
        dz = np.abs(w) - (s.hz - s.r)
        return np.minimum(np.maximum(d2, dz), 0.0) + np.sqrt(np.maximum(d2, 0) ** 2 + np.maximum(dz, 0) ** 2) - s.r

    def esfera(s):
        return s.c, s.re + s.hz


class Lamina(_Local):
    """lâmina da katana: de y0 a y1 (local), largura (em z) de w0 a w1, espessura 2*hx, curva para -z (curva*k²),
    ponta afinando nos últimos 'ponta' metros"""

    def __init__(s, c, R, y0, y1, w0, w1, hx, curva, ponta, esc=1.0):
        s.c = np.asarray(c, float)
        s.R = np.asarray(R, float)
        s.y0, s.y1, s.w0, s.w1, s.hx, s.curva, s.ponta = y0 * esc, y1 * esc, w0 * esc, w1 * esc, hx * esc, \
            curva * esc, ponta * esc

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        L = s.y1 - s.y0
        k = np.clip((v - s.y0) / L, 0.0, 1.0)
        zc = -s.curva * k * k
        hw = 0.5 * (s.w0 + (s.w1 - s.w0) * k)
        fim = np.clip((v - (s.y1 - s.ponta)) / s.ponta, 0.0, 1.0)
        hw = hw * (1.0 - 0.85 * fim)
        qx = np.abs(u) - s.hx
        qy = np.abs(v - (s.y0 + s.y1) * 0.5) - L * 0.5
        qz = np.abs(w - zc) - hw
        fora = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2)
        return (fora + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0.0)) * 0.9 - 0.0012

    def esfera(s):
        return s.c + s.R[1] * (s.y0 + s.y1) * 0.5, (s.y1 - s.y0) * 0.5 + s.w0 + s.curva


class Pano(_Local):
    """pano da bandeira ondulando: retângulo x0..x0+w, y0..y0+h (local), espessura 2*hz, onda em z"""

    def __init__(s, c, R, x0, w, y0, h, hz, fase=0.0, esc=1.0):
        s.c = np.asarray(c, float)
        s.R = np.asarray(R, float)
        s.x0, s.w, s.y0, s.h, s.hz, s.fase, s.esc = x0 * esc, w * esc, y0 * esc, h * esc, hz * esc, fase, esc

    def onda(s, u, v):
        e = s.esc
        uu, vv = u / e, v / e
        k = np.clip((uu - s.x0 / e) / (s.w / e), 0.0, 1.0)
        ph = uu * 8.0 - s.fase * 7.5
        ph2 = uu * 13.0 + vv * 5.0 - s.fase * 10.5
        dz = (np.sin(ph) * 0.055 + np.sin(ph2) * 0.018) * k
        dy = -(k * k * 0.035 + np.sin(ph * 0.5) * 0.01 * k)
        return dz * e, dy * e

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        dz, dy = s.onda(u, v)
        v2 = v - dy
        w2 = w - dz
        qx = np.abs(u - (s.x0 + s.w * 0.5)) - s.w * 0.5
        qy = np.abs(v2 - (s.y0 + s.h * 0.5)) - s.h * 0.5
        qz = np.abs(w2) - s.hz
        fora = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2)
        return (fora + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0.0)) * 0.72 - 0.002

    def esfera(s):
        cl = np.array([s.x0 + s.w * 0.5, s.y0 + s.h * 0.5, 0.0])
        return s.c + s.R.T @ cl, math.hypot(s.w, s.h) * 0.5 + 0.1 * s.esc


class Corte:
    """peça cortada por um plano (fica do lado de dentro: n.(p - p0) <= 0), canto suave k"""

    def __init__(s, peca, n, p0, k=0.004):
        s.peca = peca
        s.n = _nrm(n)
        s.p0 = np.asarray(p0, float)
        s.k = k

    def d(s, x, y, z):
        a = s.peca.d(x, y, z)
        b = (x - s.p0[0]) * s.n[0] + (y - s.p0[1]) * s.n[1] + (z - s.p0[2]) * s.n[2]
        return -smin(-a, -b, s.k)

    def esfera(s):
        return s.peca.esfera()

    def amostras(s):
        return s.peca.amostras()


# ================================================================ SDF: grupos (união com recorte por esfera)
CULL = [0.07]          # longe disso da esfera de um grupo, usa a distância até a esfera (é um limite por baixo)


class Grupo:
    """itens: [(peça ou grupo, k, local)]: k = união suave com o que já está junto (0 = união seca);
    local = (centro, r0, r1): a união suave só vale perto do centro (k inteiro até r0, some em r1)"""

    def __init__(s, nome, itens):
        s.nome = nome
        s.itens = [(p, k, lc) for p, k, lc in itens if p is not None]
        es = [p.esfera() for p, _, _ in s.itens]
        lo = np.min([c - r for c, r in es], 0)
        hi = np.max([c + r for c, r in es], 0)
        s.c = (lo + hi) * 0.5
        s.R = max(float(np.linalg.norm(c - s.c)) + r for c, r in es)

    def esfera(s):
        return s.c, s.R

    def amostras(s):
        out = []
        for p, _, _ in s.itens:
            out += p.amostras()
        return out

    def folhas(s):
        out = []
        for p, _, _ in s.itens:
            out += p.folhas() if isinstance(p, Grupo) else [p]
        return out

    def d(s, x, y, z):
        acc = None
        for p, k, lc in s.itens:
            di = _avalia(p, x, y, z)
            if acc is None:
                acc = di
            elif k <= 0:
                acc = np.minimum(acc, di)
            elif lc is None:
                acc = smin(acc, di, k)
            else:
                c, r0, r1 = lc
                dist = np.sqrt((x - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2)
                wgt = np.clip((r1 - dist) / (r1 - r0), 0.0, 1.0)
                acc = smin(acc, di, np.maximum(k * wgt * wgt * (3.0 - 2.0 * wgt), 1e-5))
        return acc


def _avalia(p, x, y, z):
    if not isinstance(p, Grupo) or x.size < 256:
        return p.d(x, y, z)
    c, R = p.esfera()
    db = np.sqrt((x - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2) - R
    perto = db < CULL[0]
    n = int(np.count_nonzero(perto))
    if n == 0:
        return db
    if n == x.size:
        return p.d(x, y, z)
    idx = np.flatnonzero(perto)
    db[idx] = p.d(x[idx], y[idx], z[idx])
    return db


# ================================================================ o boneco
def carrega(gid):
    with open(os.path.join(POSES, gid + ".json")) as f:
        J = json.load(f)
    P = {k: np.array(v["p"], float) for k, v in J["ossos"].items()}
    B = {k: np.array([v["x"], v["y"], v["z"]], float) for k, v in J["ossos"].items()}
    for k, v in J["pontas"].items():
        P[k] = np.array(v, float)
    return J, P, B


def _eixos(esq, cima):
    """linhas (esquerda, cima, frente) ortonormais (frente = esquerda x cima)"""
    cima = _nrm(cima)
    esq = _orto(esq, cima)
    return np.array([esq, cima, np.cross(esq, cima)])


ESC_CAB = 1.28        # cabeça, mãos e pés um pouco maiores (estilizado: lê melhor pequeno, como no Vem!)
ESC_MAO = 1.45
ESC_PE = 1.12
GROSSO_BRACO = 1.15   # braços e pernas mais grossos que os do esqueleto (o boneco do Vem! é mais cheinho)
GROSSO_PERNA = 1.08
LARG_CINTURA = 1.27   # largura da cintura (vezes a profundidade) e meia largura do quadril (m)
LARG_QUADRIL = 0.145


def boneco(P, B, esc_mao=None):
    """grupos do corpo e as junções (união suave só perto da articulação: braço cruzado não gruda no peito)"""
    hips, sp, sp1, sp2, neck, head = (P[n] for n in ("Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"))
    Rp = _eixos(P["LeftUpLeg"] - P["RightUpLeg"], sp1 - hips)          # quadril (esquerda, cima, frente)
    Ra = _eixos(B["Spine1"][2], sp2 - sp)                              # cintura
    Rc = _eixos(B["Spine2"][2], neck - sp1)                            # peito
    le_h = _nrm(P["Bip01_LEye"] - P["Bip01_REye"])
    up_h = _orto(B["Head"][0], le_h)
    Rh = np.array([le_h, up_h, np.cross(le_h, up_h)])                  # cabeça
    fw_c = Rc[2]
    # ---- tronco: quadril (elipsoide), cintura e caixa do peito (cápsulas de seção elíptica), pescoço e ombros
    pelve = Elipsoide(hips + Rp[1] * 0.005 - Rp[2] * 0.004, Rp, (LARG_QUADRIL, 0.1, 0.112))
    cintura = ConeEl(sp + Ra[2] * 0.008, sp1 + Ra[2] * 0.006, 0.096, 0.097, Ra, LARG_CINTURA)
    peito = ConeEl(sp + (sp1 - sp) * 0.35 + Rc[2] * 0.004, sp2 + Rc[1] * 0.055 + Rc[2] * 0.002, 0.084, 0.108, Rc, 1.52)
    pescoco = Cone(neck - Rc[1] * 0.04 - fw_c * 0.008, head + up_h * 0.045, 0.058, 0.051)
    itens = [(pelve, 0, None), (cintura, 0.06, None), (peito, 0.03, None), (pescoco, 0.04, None)]
    for s, sg in (("Left", 1.0), ("Right", -1.0)):
        ombro = P[s + "Arm"]
        a = neck + Rc[0] * sg * 0.03 - Rc[1] * 0.01 - fw_c * 0.015
        b = ombro - Rc[0] * sg * 0.02 + Rc[1] * 0.012 - fw_c * 0.008
        itens.append((Cone(a, b, 0.055, 0.05), 0.08, None))           # trapézio
        nadega = Esfera(P[s + "UpLeg"] - Rp[2] * 0.04 - Rp[1] * 0.03 - Rp[0] * sg * 0.012, 0.062)
        itens.append((nadega, 0.05, None))
    tronco = Grupo("tronco", itens)
    # ---- cabeça: ovo (queixo para a frente e para baixo, crânio maior em cima; mais estreita dos lados)
    E = ESC_CAB
    queixo = head + (up_h * 0.022 + Rh[2] * 0.05) * E
    cranio = head + (up_h * 0.13 - Rh[2] * 0.004) * E
    cabeca = Grupo("cabeca", [(ConeEl(queixo, cranio, 0.05 * E, 0.091 * E, Rh, 0.92), 0, None)])
    corpo = [(tronco, 0, None), (cabeca, 0.03, (head + up_h * 0.01, 0.03, 0.09))]
    info = {"Rh": Rh}
    for s, sg in (("Left", 1.0), ("Right", -1.0)):
        ombro, cot, pun = P[s + "Arm"], P[s + "ForeArm"], P[s + "Hand"]
        g = GROSSO_BRACO
        delt = Esfera(ombro + Rc[1] * 0.004, 0.06 * g)
        segs = membro(ombro, cot, pun, 0.057 * g, 0.046 * g, 0.032 * g, CURVA_COTOVELO)
        gb = Grupo("braco_" + s, [(delt, 0, None), (segs[0], 0.05, None)] + [(c, 0, None) for c in segs[1:]]
                   + [(mao(P, s, sg, esc_mao), 0.014, (pun, 0.015, 0.05))])
        corpo.append((gb, 0.055, (ombro, 0.06, 0.16)))
    for s, sg in (("Left", 1.0), ("Right", -1.0)):
        quad, joe, tor = P[s + "UpLeg"], P[s + "Leg"], P[s + "Foot"]
        g = GROSSO_PERNA
        segs = membro(quad + (joe - quad) * 0.06 - Rp[0] * sg * 0.02, joe, tor, 0.094 * g, 0.063 * g, 0.037 * g,
                      CURVA_JOELHO)
        gp = Grupo("perna_" + s, [(segs[0], 0, None)] + [(c, 0, None) for c in segs[1:]]
                   + [(pe(P, B, s), 0.02, (tor, 0.03, 0.08))])
        corpo.append((gp, 0.075, (quad, 0.1, 0.24)))
    return corpo, info


CURVA_COTOVELO = 0.065   # comprimento (m) da curva lisa no cotovelo e no joelho (boneco de borracha, sem bolinha
CURVA_JOELHO = 0.085     # de articulação aparecendo)


def membro(a, k, f, ra, rk, rf, curva, n=4):
    """braço/perna: a -> k -> f (ombro, cotovelo, punho ou quadril, joelho, tornozelo), raio ra -> rk -> rf.
    Perto da articulação o eixo vira uma curva (Bézier com ponta em k) feita de n cápsulas curtas, com o mesmo raio
    onde se encontram: a dobra fica lisa e redonda em vez de duas cápsulas e uma bola. Reto, é uma linha só."""
    la, lf = float(np.linalg.norm(a - k)), float(np.linalg.norm(f - k))
    u1, u2 = min(curva / max(la, 1e-6), 0.45), min(curva / max(lf, 1e-6), 0.45)
    k1, k2 = k + (a - k) * u1, k + (f - k) * u2
    r1, r2 = rk + (ra - rk) * u1, rk + (rf - rk) * u2
    pts, rs = [], []
    for i in range(n + 1):
        t = i / n
        pts.append(k1 * (1 - t) ** 2 + k * 2 * (1 - t) * t + k2 * t * t)
        rs.append(r1 * (1 - t) ** 2 + rk * 2 * (1 - t) * t + r2 * t * t)
    out = [Cone(a, k1, ra, r1)]
    out += [Cone(pts[i], pts[i + 1], rs[i], rs[i + 1]) for i in range(n)]
    out.append(Cone(k2, f, r2, rf))
    return out


class ConeEl(_Local):
    """cápsula afinando de a (r1) a b (r2) com seção elíptica: no quadro R (linhas), o eixo 0 fica 'fator' vezes
    a medida dos outros (largura do tronco, cabeça mais estreita dos lados)"""

    def __init__(s, a, b, r1, r2, R, fator):
        s.c = (np.asarray(a, float) + np.asarray(b, float)) * 0.5
        s.R = np.asarray(R, float)
        s.f = float(fator)
        la = s.R @ (np.asarray(a, float) - s.c)
        lb = s.R @ (np.asarray(b, float) - s.c)
        la[0] /= s.f
        lb[0] /= s.f
        s.cone = Cone(la, lb, r1, r2)
        s.raio = (float(np.linalg.norm(la - lb)) * 0.5 + max(r1, r2)) * max(1.0, s.f)

    def d(s, x, y, z):
        u, v, w = s._loc(x, y, z)
        return s.cone.d(u / s.f, v, w) * min(1.0, s.f)

    def esfera(s):
        return s.c, s.raio


def mao(P, s, sg, esc=None):
    """palma (4 cápsulas dos ossos da mão unidas), dedos de 3 falanges e polegar; um pouco maior (ESC_MAO)"""
    W = P[s + "Hand"]
    E = ESC_MAO if esc is None else esc

    def q(n):
        return W + (P[n] - W) * E

    dedos = ["Index", "Middle", "Ring", "Pinky"]
    K = {d: q(s + "Hand" + d + "1") for d in dedos}
    km = K["Middle"]
    raio = {"Index": 0.0108, "Middle": 0.0112, "Ring": 0.0106, "Pinky": 0.0095}
    itens = []
    for d in dedos:
        base = W + (km - W) * 0.16 + (K[d] - km) * 0.62
        itens.append((Cone(base, K[d], 0.0175 * E, raio[d] * 1.25 * E), 0.012 * E if itens else 0, None))
    # punho (liga com o antebraço)
    itens.append((Cone(W - (km - W) * 0.05, W + (km - W) * 0.2, 0.025 * E, 0.022 * E), 0.012, None))
    for d in dedos:
        r = raio[d] * E
        f1, f2, f3, f4 = K[d], q(s + "Hand" + d + "2"), q(s + "Hand" + d + "3"), q(s + "Hand" + d + "4")
        f4 = f4 - _nrm(f4 - f3) * r * 0.78
        g = Grupo("dedo", [(Cone(f1, f2, r, r * 0.93), 0, None), (Cone(f2, f3, r * 0.93, r * 0.86), 0.002, None),
                           (Cone(f3, f4, r * 0.86, r * 0.78), 0.002, None)])
        itens.append((g, 0.009 * E, (K[d], 0.012 * E, 0.03 * E)))
    t1, t2, t3, t4 = (q(s + "HandThumb%d" % i) for i in (1, 2, 3, 4))
    t4 = t4 - _nrm(t4 - t3) * 0.0105 * E * 0.8
    tenar = Cone(W + (t1 - W) * 0.4 + (km - W) * 0.12, t2, 0.019 * E, 0.0145 * E)
    itens.append((tenar, 0.014, None))
    gp = Grupo("polegar", [(Cone(t2, t3, 0.0138 * E, 0.0122 * E), 0, None),
                           (Cone(t3, t4, 0.0122 * E, 0.0105 * E), 0.002, None)])
    itens.append((gp, 0.008 * E, (t2, 0.01 * E, 0.028 * E)))
    return Grupo("mao_" + s, itens)


def pe(P, B, s):
    """sapatinho arredondado: calcanhar, peito do pé e bico, sola achatada"""
    tor, bola, ponta = P[s + "Foot"], P[s + "ToeBase"], P[s + "Toe_End"]
    fw_t = _nrm(ponta - bola)
    up_t = _orto(B[s + "ToeBase"][1], fw_t)
    if up_t[1] < -0.2:
        up_t = -up_t
    fw_f = _nrm(bola - tor)
    up_f = _orto(up_t, fw_f)
    E = ESC_PE
    sola = bola - up_t * 0.019
    calc = tor - fw_f * 0.03 * E - up_f * 0.06
    c_bola = sola + up_t * 0.039 * E
    c_bico = sola + fw_t * 0.058 * E + up_t * 0.035 * E
    itens = [(Cone(calc, c_bola, 0.037 * E, 0.041 * E), 0, None),
             (Cone(c_bola, c_bico, 0.041 * E, 0.031 * E), 0.02, None),
             (Cone(tor + up_f * 0.01, c_bola + up_t * 0.012, 0.034, 0.03 * E), 0.025, None)]
    g = Grupo("pe_" + s, itens)
    return Corte(g, -up_t, sola, 0.012)


# ================================================================ objetos (formas simples que lembram as malhas
# de scripts/gesto_malhas.gd; origem e eixos do nó GestoObj; e = escala para ler melhor pequeno)
class Quadro:
    """espaço do objeto (como o jogo põe) com escala e em volta do ponto piv (do objeto; padrão a origem)"""

    def __init__(s, o, e, piv=None):
        s.M = np.array([o["x"], o["y"], o["z"]], float).T       # colunas = eixos do objeto no mundo
        s.e = e
        c = np.zeros(3) if piv is None else np.asarray(piv, float)
        s.O = np.array(o["origem"], float) + s.M @ (c * (1.0 - e))   # escalar em volta de piv = mudar a origem

    def p(s, v):
        return s.O + s.M @ (np.asarray(v, float) * s.e)

    def R(s, rx=0.0, rz=0.0):
        """linhas = eixos (no mundo) de uma peça girada rx graus em X ou rz graus em Z no espaço do objeto"""
        a, b = math.radians(rx), math.radians(rz)
        Rx = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
        Rz = np.array([[math.cos(b), -math.sin(b), 0], [math.sin(b), math.cos(b), 0], [0, 0, 1]])
        return (s.M @ Rx @ Rz).T

    def caixa(s, tam, pos, rx=0.0, r=0.003):
        h = np.asarray(tam, float) * 0.5 * s.e
        return CaixaR(s.p(pos), s.R(rx), h, min(r * s.e, float(h.min()) * 0.95))


def objeto(o, e, piv=None):
    Q = Quadro(o, e, piv)
    tipo = o["tipo"]
    it = []
    if tipo == "pistola":
        it = [Q.caixa((0.034, 0.042, 0.19), (0, 0.046, 0.047), r=0.006),               # ferrolho
              Q.caixa((0.028, 0.014, 0.05), (0, 0.07, 0.0), r=0.005),                   # alça
              Q.caixa((0.028, 0.024, 0.1), (0, 0.017, 0.078), r=0.005),                 # armação
              Q.caixa((0.032, 0.108, 0.046), (0, -0.022, -0.012), rx=16, r=0.008),      # punho (inclinado p/ trás)
              Q.caixa((0.036, 0.014, 0.052), (0, -0.075, -0.027), rx=16, r=0.005),      # base do punho
              Q.caixa((0.012, 0.008, 0.054), (0, -0.012, 0.042), r=0.003),              # guarda-mato
              Q.caixa((0.012, 0.032, 0.008), (0, 0.002, 0.066), r=0.003),
              CilindroR(Q.p((0, 0.046, 0.16)), Q.R(rx=90), 0.0095 * e, 0.024 * e),      # cano
              Toro(Q.p((0, 0.046, 0.177)), Q.R(), 0.0125 * e, 0.0045 * e)]              # anel emissor
    elif tipo == "katana":
        it = [CilindroR(Q.p((0, -0.0125, 0)), Q.R(), 0.0165 * e, 0.1375 * e, 0.004 * e),  # cabo
              CilindroR(Q.p((0, 0.131, 0)), Q.R(), 0.045 * e, 0.0075 * e, 0.003 * e),      # guarda
              Q.caixa((0.014, 0.03, 0.034), (0, 0.15, 0), r=0.003),                       # colar
              Lamina(Q.O, Q.R(), 0.14, 0.93, 0.034, 0.027, 0.0045, 0.042, 0.11, esc=e)]
    elif tipo == "trofeu":
        it = [Q.caixa((0.15, 0.045, 0.15), (0, -0.268, 0), r=0.008),
              Q.caixa((0.115, 0.032, 0.115), (0, -0.231, 0), r=0.006),
              Cone(Q.p((0, -0.216, 0)), Q.p((0, -0.08, 0)), 0.022 * e, 0.015 * e),
              Esfera(Q.p((0, -0.115, 0)), 0.025 * e),
              Corte(Elipsoide(Q.p((0, 0.04, 0)), Q.R(), np.array((0.114, 0.118, 0.114)) * e),
                    Q.M[:, 1], Q.p((0, 0.098, 0)), 0.006 * e),
              Toro(Q.p((0.105, 0.015, 0)), Q.R(), 0.045 * e, 0.0095 * e),
              Toro(Q.p((-0.105, 0.015, 0)), Q.R(), 0.045 * e, 0.0095 * e),
              Estrela(Q.p((0, 0.178, 0)), Q.R(), 0.055 * e, 0.45, 0.011 * e)]
    elif tipo == "bandeira":
        it = [CilindroR(Q.p((0, 0.3, 0)), Q.R(), 0.0145 * e, 0.85 * e, 0.004 * e),
              Esfera(Q.p((0, 1.175, 0)), 0.03 * e),
              Pano(Q.O, Q.R(), 0.012, 0.82, 0.61, 0.52, 0.006, fase=0.35, esc=e)]
    elif tipo == "guitarra":
        corpo = [(-0.25, 0.0), (-0.236, 0.09), (-0.19, 0.145), (-0.12, 0.165), (-0.05, 0.15), (0.0, 0.115),
                 (0.04, 0.1), (0.09, 0.115), (0.15, 0.135), (0.19, 0.12), (0.17, 0.08), (0.11, 0.055), (0.08, 0.03),
                 (0.08, -0.035), (0.1, -0.06), (0.14, -0.085), (0.15, -0.11), (0.11, -0.125), (0.05, -0.115),
                 (0.0, -0.125), (-0.06, -0.155), (-0.13, -0.165), (-0.2, -0.14), (-0.24, -0.085)]
        cab = [(0.0, -0.026), (0.17, -0.034), (0.19, 0.0), (0.175, 0.045), (0.06, 0.05), (0.0, 0.026)]
        it = [Prisma(Q.O, Q.R(), np.array(corpo) * e, 0.022 * e, 0.008 * e),
              Q.caixa((0.5, 0.046, 0.022), (0.31, 0.0, 0.012), r=0.006),
              Prisma(Q.p((0.555, 0.0, 0.008)), Q.R(rz=4), np.array(cab) * e, 0.009 * e, 0.004 * e),
              Q.caixa((0.024, 0.078, 0.014), (-0.15, 0.0, 0.026), r=0.004),
              Q.caixa((0.028, 0.08, 0.01), (-0.07, 0.0, 0.025), r=0.003),
              Q.caixa((0.028, 0.08, 0.01), (0.01, 0.0, 0.025), r=0.003)]
    if not it:
        return None
    return Grupo("obj", [(p, 0, None) for p in it])


# ================================================================ câmera e render
class Camera:
    def __init__(s, alvo, yaw, pitch, dist):
        a, b = math.radians(yaw), math.radians(pitch)
        dv = np.array([math.sin(a) * math.cos(b), math.sin(b), math.cos(a) * math.cos(b)])
        s.pos = np.asarray(alvo, float) + dv * dist
        s.fw = -dv
        s.rt = _nrm(np.cross(s.fw, [0.0, 1.0, 0.0]))
        s.up = np.cross(s.rt, s.fw)
        s.f, s.cx, s.cy = 1.0, 0.0, 0.0

    def proj(s, p):
        q = np.asarray(p, float) - s.pos
        zc = q @ s.fw
        return np.array([s.cx + s.f * (q @ s.rt) / zc, s.cy - s.f * (q @ s.up) / zc]), zc

    def raios(s, px, py):
        dx = s.fw[0] + (s.rt[0] * (px - s.cx) - s.up[0] * (py - s.cy)) / s.f
        dy = s.fw[1] + (s.rt[1] * (px - s.cx) - s.up[1] * (py - s.cy)) / s.f
        dz = s.fw[2] + (s.rt[2] * (px - s.cx) - s.up[2] * (py - s.cy)) / s.f
        n = np.sqrt(dx * dx + dy * dy + dz * dz)
        return dx / n, dy / n, dz / n


def _marcha(raiz, cam, dx, dy, dz, t0, t1, passos=200):
    """sphere tracing com compactação dos raios ativos. Devolve t do acerto (inf = errou) e a menor distância
    relativa ao tamanho do pixel (para a borda lisa) com o t dela"""
    n = dx.size
    O = cam.pos
    t = t0.astype(np.float64)
    acerto = np.zeros(n, bool)
    rmin = np.full(n, np.inf)
    tmin = t0.astype(np.float64).copy()
    at = np.flatnonzero(t1 > t0)
    pix = 1.0 / cam.f
    for _ in range(passos):
        if at.size == 0:
            break
        ta = t[at]
        x = O[0] + dx[at] * ta
        y = O[1] + dy[at] * ta
        z = O[2] + dz[at] * ta
        d = raiz.d(x, y, z)
        rel = d / (ta * pix)
        melhor = rel < rmin[at]
        if melhor.any():
            im = at[melhor]
            rmin[im] = rel[melhor]
            tmin[im] = ta[melhor]
        bateu = rel < 0.2
        acerto[at[bateu]] = True
        t[at] = ta + np.where(bateu, 0.0, d * 0.88)
        saiu = t[at] > t1[at]
        at = at[~(bateu | saiu)]
    if at.size:                                   # sem passos: conta como acerto se ficou bem perto
        perto = rmin[at] < 1.0
        acerto[at[perto]] = True
    t = np.where(acerto, t, np.inf)
    return t, rmin, tmin


def _normal(raiz, x, y, z, h=0.0005):
    k = ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1))
    nx = np.zeros_like(x)
    ny = np.zeros_like(x)
    nz = np.zeros_like(x)
    for a, b, c in k:
        d = raiz.d(x + a * h, y + b * h, z + c * h)
        nx += a * d
        ny += b * d
        nz += c * d
    n = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-12
    return nx / n, ny / n, nz / n


def _ao(raiz, x, y, z, nx, ny, nz):
    occ = np.zeros_like(x)
    sca = 1.0
    for i in range(5):
        h = 0.012 + 0.028 * i
        d = raiz.d(x + nx * h, y + ny * h, z + nz * h)
        occ += (h - d) * sca
        sca *= 0.7
    return np.clip(1.0 - 2.2 * occ, 0.0, 1.0)


def _sombra(raiz, x, y, z, lx, ly, lz, k=5.0, passos=48):
    n = x.size
    res = np.ones(n)
    t = np.full(n, 0.012)
    at = np.arange(n)
    for _ in range(passos):
        if at.size == 0:
            break
        ta = t[at]
        d = raiz.d(x[at] + lx * ta, y[at] + ly * ta, z[at] + lz * ta)
        res[at] = np.minimum(res[at], k * d / ta)
        t[at] = ta + np.clip(d, 0.006, 0.12)
        fim = (res[at] < 0.02) | (t[at] > 1.2)
        at = at[~fim]
    res = np.clip(res, 0.0, 1.0)
    return res * res * (3.0 - 2.0 * res)


def _intervalo(folhas, cam, dx, dy, dz):
    """para cada raio, onde ele entra e sai das esferas das peças (só marcha dentro)"""
    O = cam.pos
    n = dx.size
    t0 = np.full(n, np.inf)
    t1 = np.zeros(n)
    for f in folhas:
        c, r = f.esfera()
        r = r + 0.02
        ox, oy, oz = O - c
        b = ox * dx + oy * dy + oz * dz
        cc = ox * ox + oy * oy + oz * oz - r * r
        disc = b * b - cc
        ok = disc > 0
        sq = np.sqrt(np.where(ok, disc, 0.0))
        e0 = np.where(ok, -b - sq, np.inf)
        e1 = np.where(ok, -b + sq, 0.0)
        t0 = np.minimum(t0, e0)
        t1 = np.maximum(t1, e1)
    t0 = np.maximum(t0, 0.05)
    return t0, t1


def _cena(gid, cfg):
    J, P, B = carrega(gid)
    corpo, info = boneco(P, B, cfg.get("mao"))
    o = J.get("obj")
    if o and o.get("visivel", True):
        g = objeto(o, float(cfg.get("obj", 1.0)), cfg.get("obj_piv"))
        if g is not None:
            corpo.append((g, 0, None))
    raiz = Grupo("boneco", corpo)
    return J, P, B, raiz


def _enquadra(raiz, cfg, tela, alvo_px):
    am = raiz.amostras()
    cs = np.array([c for c, _ in am])
    rs = np.array([r for _, r in am])
    lo = (cs - rs[:, None]).min(0)
    hi = (cs + rs[:, None]).max(0)
    centro = (lo + hi) * 0.5
    tam = float(np.max(hi - lo))
    fov = float(cfg.get("fov", 26))
    dist = tam * 0.62 / math.tan(math.radians(fov) * 0.5) + 0.5
    cam = Camera(centro, float(cfg.get("yaw", 0)), float(cfg.get("pitch", 5)), dist)
    # limites na tela (normalizados) pelas amostras
    us, vs = [], []
    for c, r in am:
        q = c - cam.pos
        zc = q @ cam.fw
        u, v = (q @ cam.rt) / zc, (q @ cam.up) / zc
        rr = r / zc
        us += [u - rr, u + rr]
        vs += [v - rr, v + rr]
    u0, u1, v0, v1 = min(us), max(us), min(vs), max(vs)
    cam.f = alvo_px / max(u1 - u0, v1 - v0)
    cam.cx = tela * 0.5 - cam.f * (u0 + u1) * 0.5
    cam.cy = tela * 0.5 + cam.f * (v0 + v1) * 0.5
    return cam


def _traca(raiz, folhas, cam, px, py):
    dx, dy, dz = cam.raios(px, py)
    t0, t1 = _intervalo(folhas, cam, dx, dy, dz)
    t, rmin, tmin = _marcha(raiz, cam, dx, dy, dz, t0, t1)
    return dx, dy, dz, t, rmin, tmin


def render(gid, cfg, tela=TELA, alvo_px=ALVO_PX, log=None):
    t_ini = time.time()
    J, P, B, raiz = _cena(gid, cfg)
    folhas = raiz.folhas()
    cam = _enquadra(raiz, cfg, tela, alvo_px)
    # 1) prévia pequena: acha o contorno de verdade e reenquadra
    n0 = 200
    s0 = tela / n0
    yy, xx = np.mgrid[0:n0, 0:n0]
    px = (xx.ravel() + 0.5) * s0
    py = (yy.ravel() + 0.5) * s0
    _, _, _, t, rmin, _ = _traca(raiz, folhas, cam, px, py)
    m = np.isfinite(t) | (rmin < 2.0)
    if m.any():
        x0, x1 = px[m].min() - s0, px[m].max() + s0
        y0, y1 = py[m].min() - s0, py[m].max() + s0
        k = alvo_px / max(x1 - x0, y1 - y0)
        cam.f *= k
        cam.cx = tela * 0.5 + (cam.cx - (x0 + x1) * 0.5) * k
        cam.cy = tela * 0.5 + (cam.cy - (y0 + y1) * 0.5) * k
    # 2) prévia média (máscara de onde há boneco) e render grande só ali
    n1 = 350
    s1 = tela / n1
    yy, xx = np.mgrid[0:n1, 0:n1]
    px = (xx.ravel() + 0.5) * s1
    py = (yy.ravel() + 0.5) * s1
    _, _, _, t, rmin, _ = _traca(raiz, folhas, cam, px, py)
    mm = (np.isfinite(t) | (rmin < 3.0)).reshape(n1, n1)
    mi = Image.fromarray((mm * 255).astype(np.uint8)).resize((tela, tela), Image.NEAREST)
    mi = mi.filter(ImageFilter.MaxFilter(int(s1 * 2) | 1))
    mascara = np.asarray(mi) > 0
    iy, ix = np.nonzero(mascara)
    px = ix + 0.5
    py = iy + 0.5
    dx, dy, dz, t, rmin, tmin = _traca(raiz, folhas, cam, px, py)
    hit = np.isfinite(t)
    alfa = np.where(hit, 1.0, np.clip(0.5 - 0.5 * (rmin - 0.2), 0.0, 1.0))
    usa = alfa > 0.0
    tt = np.where(hit, t, tmin)[usa]
    ddx, ddy, ddz = dx[usa], dy[usa], dz[usa]
    x = cam.pos[0] + ddx * tt
    y = cam.pos[1] + ddy * tt
    z = cam.pos[2] + ddz * tt
    nx, ny, nz = _normal(raiz, x, y, z)
    CULL[0] = 0.16
    ao = _ao(raiz, x, y, z, nx, ny, nz)
    # luzes no espaço da câmera -> mundo
    M = np.array([cam.rt, cam.up, -cam.fw]).T
    L1 = _nrm(M @ LUZ)
    L2 = _nrm(M @ LUZ2)
    sh = _sombra(raiz, x + nx * 0.004, y + ny * 0.004, z + nz * 0.004, L1[0], L1[1], L1[2])
    CULL[0] = 0.07
    buf = dict(tela=tela, jj=iy[usa], ii=ix[usa], alfa=alfa[usa], n=(nx, ny, nz), v=(-ddx, -ddy, -ddz), ao=ao,
               sh=sh, L1=L1, L2=L2, cam_up=cam.up)
    if log is not None:
        log.append("%s: %d raios, %.1f s" % (gid, px.size, time.time() - t_ini))
    return buf, cam, J, P


def pinta(buf):
    """material branco nos pontos do render -> imagem RGBA 0..1"""
    cor = _material(*buf["n"], *buf["v"], buf["L1"], buf["L2"], buf["ao"], buf["sh"])
    tela = buf["tela"]
    img = np.zeros((tela, tela, 4), np.float32)
    jj, ii = buf["jj"], buf["ii"]
    img[jj, ii, 0] = cor
    img[jj, ii, 1] = cor
    img[jj, ii, 2] = cor * 1.004
    img[jj, ii, 3] = buf["alfa"]
    img[..., :3] = np.clip(img[..., :3], 0, 1)
    return img


def _material(nx, ny, nz, vx, vy, vz, L1, L2, ao, sh):
    """branco de estúdio: luz principal forte (o que está de frente para ela estoura no branco), céu e
    preenchimento com oclusão (com piso), cinza só no que vira para longe da luz e nas dobras"""
    F = FORCA
    ndl = nx * L1[0] + ny * L1[1] + nz * L1[2]
    dif = np.clip((ndl + F["embrulha"]) / (1.0 + F["embrulha"]), 0.0, 1.0)
    enche = np.clip(nx * L2[0] + ny * L2[1] + nz * L2[2], 0.0, 1.0)
    ceu = F["ceu0"] + (1.0 - F["ceu0"]) * ny
    ndv = np.clip(nx * vx + ny * vy + nz * vz, 0.0, 1.0)
    hx, hy, hz = L1[0] + vx, L1[1] + vy, L1[2] + vz
    hn = np.sqrt(hx * hx + hy * hy + hz * hz) + 1e-9
    ndh = np.clip((nx * hx + ny * hy + nz * hz) / hn, 0.0, 1.0)
    luz_sh = 1.0 - F["sombra"] * (1.0 - sh)
    aoq = F["piso_ao"] + (1.0 - F["piso_ao"]) * ao ** F["ao_gama"]
    x = F["chave"] * dif * luz_sh + (F["enche"] * enche + F["amb"] * ceu) * aoq
    x = x * (F["perfil"] + (1.0 - F["perfil"]) * ndv) + F["borda"] * (1.0 - ndv) ** 3 * aoq
    c = 1.0 - np.exp(-F["expo"] * x)
    return c + F["espec"] * ndh ** F["brilho"] * luz_sh * (1.0 - c) * 4.0


# ================================================================ arcos, sombra e recorte (os do Vem!)
def _ponto(nome, P, J, cfg):
    if nome in ("mao_R", "mao_L"):            # meio da mão (já maior, como no desenho)
        s = "Right" if nome == "mao_R" else "Left"
        w = P[s + "Hand"]
        return w + (P[s + "HandMiddle1"] - w) * 0.75 * float(cfg.get("mao", ESC_MAO))
    if nome == "cabeca":                      # meio da cabeça (já maior)
        return P["Head"] + np.asarray(J["ossos"]["Head"]["x"], float) * 0.085 * ESC_CAB
    if nome.startswith("obj:"):
        o = J.get("obj")
        if not o or not o.get("visivel", True):   # objeto fora da pose (sumiu nesse tempo): arco vai na mão
            print("aviso %s: arco preso no objeto, mas a pose não tem objeto (usei a mão direita)" % J.get("id"))
            return _ponto("mao_R", P, J, cfg)
        Q = Quadro(o, float(cfg.get("obj", 1.0)), cfg.get("obj_piv"))
        return Q.p([float(v) for v in nome[4:].split(",")])
    return P[nome]


def arcos_px(cfg, cam, P, J):
    out = []
    for anc, dx, dy, r, a0, a1, esp in cfg.get("arcos", []):
        (u, v), _ = cam.proj(_ponto(anc, P, J, cfg))
        out.append((u + dx, v + dy, r, a0, a1, esp))
    return out


def compoe(img, arcos):
    """img: RGBA 0..1 (não pré-multiplicado) -> PIL RGBA com os arcos (como gen_icone_vem.compoe)"""
    h, w = img.shape[:2]
    rgb, a = img[..., :3], img[..., 3:4]
    if arcos:
        fora = VEM.mascara((w, h), arcos, VEM.CONTORNO)[..., None]
        dentro = VEM.mascara((w, h), arcos)[..., None]
        cor = np.array(VEM.COR_CONTORNO, np.float32)[None, None, :] / 255.0
        rgb = rgb * a * (1 - fora) + cor * fora
        a = a + fora * (1 - a)
        rgb = rgb * (1 - dentro) + dentro
        a = a + dentro * (1 - a)
        rgb = np.where(a > 1e-4, rgb / np.maximum(a, 1e-4), 0.0)
    out = np.concatenate([rgb, a], 2)
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def gera(gid, grande=None):
    cfg = CFG.get(gid, {})
    log = []
    buf, cam, J, P = render(gid, cfg, log=log)
    im = compoe(pinta(buf), arcos_px(cfg, cam, P, J))
    if grande:
        im.save(os.path.join(grande, gid + "_grande.png"))
    final = VEM.quadrado(VEM.sombra(im))
    saida = os.path.join(PASTA, gid + ".png")
    final.save(saida, optimize=True)
    return "%s  (t=%.2f s, %s)  %s" % (os.path.relpath(saida), float(J["t"]), J.get("fonte_t", ""), log[0])


def folha(ids, arq):
    """os ícones lado a lado sobre amarelo-escuro (a roda de gestos) e sobre escuro, em 256 e em 90 px (o primeiro
    é o do Vem!, para comparar)"""
    ids = ["vem"] + list(ids)
    n = len(ids)
    pad = 12
    W = pad + n * (LADO + pad)
    H = 2 * (LADO + pad) + 2 * (90 + pad) + pad
    F = Image.new("RGB", (W, H), (40, 42, 48))
    fundos = [(196, 150, 22), (30, 32, 38)]
    for i, gid in enumerate(ids):
        im = Image.open(os.path.join(PASTA, gid + ".png")).convert("RGBA")
        pq = im.resize((90, 90), Image.LANCZOS)
        for j, cor in enumerate(fundos):
            x = pad + i * (LADO + pad)
            y = pad + j * (LADO + pad)
            bg = Image.new("RGBA", (LADO, LADO), cor + (255,))
            F.paste(Image.alpha_composite(bg, im).convert("RGB"), (x, y))
            y2 = pad + 2 * (LADO + pad) + j * (90 + pad)
            bg2 = Image.new("RGBA", (90, 90), cor + (255,))
            F.paste(Image.alpha_composite(bg2, pq).convert("RGB"), (x + (LADO - 90) // 2, y2))
    F.save(arq, quality=90)
    return arq


def _um(args):
    gid, grande = args
    return gera(gid, grande)


def main(argv):
    ids, arq_folha, grande, nproc = [], None, None, 4
    for a in argv:
        if a.startswith("--folha="):
            arq_folha = a.split("=", 1)[1]
        elif a.startswith("--grande="):
            grande = a.split("=", 1)[1]
            os.makedirs(grande, exist_ok=True)
        elif a.startswith("--proc="):
            nproc = max(1, int(a.split("=", 1)[1]))
        elif a in IDS:
            ids.append(a)
        else:
            print("gesto desconhecido:", a)
            return 1
    ids = ids or list(IDS)
    for g in ids:
        if not os.path.exists(os.path.join(POSES, g + ".json")):
            print("sem pose (rode antes tools/emotes/pose_icone.gd):", g)
    ids = [g for g in ids if os.path.exists(os.path.join(POSES, g + ".json"))]
    t0 = time.time()
    if nproc > 1 and len(ids) > 1:
        from concurrent.futures import ProcessPoolExecutor
        with ProcessPoolExecutor(min(nproc, len(ids))) as ex:
            for r in ex.map(_um, [(g, grande) for g in ids]):
                print("ok", r)
    else:
        for g in ids:
            print("ok", gera(g, grande))
    if arq_folha:
        todos = [g for g in IDS if os.path.exists(os.path.join(PASTA, g + ".png"))]
        print("folha", folha(todos, arq_folha))
    print("pronto em %.0f s" % (time.time() - t0))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
