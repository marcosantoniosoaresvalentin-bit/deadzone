# Texturas dos capacetes (tools/make_capacetes.py), feitas em código (numpy): cor, relevo (mapa de normais) e
# oclusão/aspereza/metal (R/G/B), uma folha de 1024 px para os três níveis e os dois personagens.
# O casco de cada nível é pintado ponto a ponto em cima do próprio casco (o do personagem masculino, refeito pela
# forma gravada no JSON de make_capacetes.py): costuras, faixa, velcro, frisos e desgaste ficam do tamanho certo em
# cm, sem emenda e sem esticar perto do alto.
# Desenho próprio:
#   nv1: capa de lona verde-oliva em quatro gomos costurados, botão no alto, faixa elástica canelada, beirada dobrada;
#   nv2: casco de polímero areia com pintura granulada, velcro em cima e dos lados, trilhos com rasgos e parafusos,
#        placa preta de fixação na testa, beirada de borracha;
#   nv3: casco pesado grafite com pintura texturizada, friso de borracha na testa, degraus da nuca, conchas
#        emborrachadas com anel canelado, grade e botão, pivôs serrilhados da viseira.
#   python3 tools/make_capacetes_tex.py <pasta dos dados> <cap.json> <pasta de saída> [prévia.png]
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_capacetes as mc  # noqa: E402
import make_equip as me  # noqa: E402
import make_equip_tex as mt  # noqa: E402
from make_equip_tex import Tela, ss, dentro, fbm, box_blur, costura_reta, ret_redondo, rgb  # noqa: E402

TEX = mc.TEX_PX
MG = mc.MARGEM * TEX

OLIVA = rgb(86, 90, 63)
LINHA_OLIVA = rgb(104, 106, 78)
ELASTICO = rgb(47, 46, 40)
LINHA_ESC = rgb(70, 70, 60)
AREIA = rgb(148, 131, 100)
VELCRO_AREIA = rgb(132, 117, 90)
LASCA = rgb(66, 62, 54)
GRAFITE = rgb(67, 70, 67)
BORRACHA = rgb(35, 35, 34)
POLIMERO = rgb(41, 41, 40)
FITA = rgb(50, 51, 45)
METAL = rgb(118, 116, 110)
FORRO = rgb(46, 45, 42)
FURO = rgb(12, 12, 12)


# ======================= ruído em 3D (no casco) =======================
def vnoise3(P, freq, seed):
    q = P * freq
    i = np.floor(q)
    f = q - i
    u = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = ((u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) *
                     (u[..., 2] if dz else 1 - u[..., 2]))
                out = out + w * mt._hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out


def fbm3(P, freq, octaves, seed):
    tot, amp, s = 0.0, 1.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise3(P, freq * (2.03 ** o), seed + 17 * o)
        s += amp
        amp *= 0.5
    return tot / s


def grade(nome):
    """pixels da região da folha dos capacetes: (fatia y, fatia x, lu, lv, (largura, altura úteis em px))"""
    u0, v0, u1, v1 = mc.ATLAS[nome]
    x0, x1 = int(round(u0 * TEX)), int(round(u1 * TEX))
    y0, y1 = int(round(v0 * TEX)), int(round(v1 * TEX))
    w, h = x1 - x0, y1 - y0
    lu = (np.arange(w) + 0.5 - MG) / (w - 2 * MG)
    lv = (np.arange(h) + 0.5 - MG) / (h - 2 * MG)
    LU, LV = np.meshgrid(lu, lv)
    return slice(y0, y1), slice(x0, x1), LU, LV, (w - 2 * MG, h - 2 * MG)


def regiao_cm(nome, L, Wd):
    """região de uma peça com medidas fixas: x (0..L) ao longo de u e y (0..Wd) ao longo de v, em cm"""
    sy, sx, LU, LV, (pw, ph) = grade(nome)
    return sy, sx, LU * L, LV * Wd, (L / pw, Wd / ph)


class Casca:
    """o casco de um nível amostrado nos pixels da sua região: ponto 3D, ângulo, t e coordenadas em cm"""

    def __init__(self, cs, nome):
        self.sy, self.sx, LU, LV, (pw, ph) = grade(nome)
        self.TH = np.clip(LU, 0, 1) * math.pi
        self.TT = np.clip(LV, 0, 1)
        P, N = cs.pos(self.TH, self.TT, cs.T + cs.relevo(self.TH, self.TT))
        self.P, self.N = P, N
        dr = np.linalg.norm(np.diff(P, axis=0), axis=-1)
        dc = np.linalg.norm(np.diff(P, axis=1), axis=-1)
        self.y = np.concatenate([np.zeros((1, P.shape[1])), np.cumsum(dr, 0)], 0)    # cm do alto para a borda
        self.x = np.concatenate([np.zeros((P.shape[0], 1)), np.cumsum(dc, 1)], 1)    # cm da frente para trás
        self.yb = self.y.max(0, keepdims=True) - self.y                                # cm até a borda
        # cm por radiano e por unidade de t medidos no próprio casco (vale também na margem, onde o ângulo pára)
        gth, gt = cs.metrica(self.TH, self.TT)
        self.cm_th = np.maximum(gth, 0.05)
        self.cm_t = np.maximum(gt, 0.05)
        self.ex = self.cm_th * math.pi / pw                                            # cm por pixel
        self.ez = self.cm_t / ph
        self.q = cs.fi.para_local(P)


# ======================= nv1: capa de lona =======================
def casco1(cs):
    c = Casca(cs, "casco1")
    t = Tela(c.x, c.y)
    P, TH, TT = c.P, c.TH, c.TT
    larga = fbm3(P, 0.32, 3, 11)
    fibra = fbm3(P, 5.5, 2, 12)
    # gomos: costura do meio (frente-trás por cima) e a de um lado ao outro
    d0 = np.minimum(TH, math.pi - TH) * c.cm_th
    d90 = np.abs(TH - math.pi / 2) * c.cm_th
    dcos = np.minimum(d0, d90)
    # trama de ripstop alinhada com o meio de cada gomo
    centro = np.where(TH < math.pi / 2, math.pi / 4, 3 * math.pi / 4)
    xp = (TH - centro) * c.cm_th
    lin = lambda a: 1 - ss(0.025, 0.06, np.abs(np.mod(a / 0.6 + 0.5, 1.0) - 0.5) * 0.6)  # noqa: E731
    rip = np.maximum(lin(xp), lin(c.y))
    col = OLIVA[None, None, :] * (0.9 + 0.12 * larga + 0.07 * fibra - 0.035 * rip)[..., None]
    t.poe(np.ones_like(TT), col=col, h=0.012 * fibra + 0.008 * rip, r=0.93)
    # costura: vinco no meio, tecido estufado dos dois lados e pesponto
    vinco = 1 - ss(0.0, 0.08, dcos)
    estufa = ss(0.04, 0.14, dcos) * (1 - ss(0.28, 0.55, dcos))
    t.h = t.h - 0.04 * vinco + 0.03 * estufa
    t.col = t.col * (1 - 0.25 * vinco[..., None])
    al = c.y
    t.poe(costura_reta(np.abs(dcos - 0.3), al, period=0.32), col=LINHA_OLIVA, h=0.022, r=0.8)
    # botão de pano no alto, onde os gomos se encontram
    rp = c.y
    t.poe(dentro(rp - 0.85, 0.06), col=OLIVA * 0.86, h=0.05, r=0.9)
    t.poe(costura_reta(np.abs(rp - 0.62), np.arctan2(c.q[..., 0], c.q[..., 1]) * 0.62, period=0.3), col=LINHA_OLIVA,
          h=0.02)
    # faixa elástica (a malha já tem o degrau)
    a, b = cs.sp["faixa"]
    dfx = np.maximum(a - TT, TT - b) * c.cm_t
    mf = dentro(dfx, 0.05)
    cane = 0.5 + 0.5 * np.cos(2 * np.pi * c.x / 0.3)
    colf = ELASTICO[None, None, :] * (0.88 + 0.1 * cane + 0.06 * fbm3(P, 2.0, 2, 13))[..., None]
    t.poe(mf, col=colf, h=0.03 + 0.025 * cane, r=0.82)
    for tb in (a, b):
        dd = np.abs(np.abs(TT - tb) * c.cm_t - 0.22)
        t.poe(costura_reta(dd, c.x, period=0.3) * mf, col=LINHA_ESC, h=0.02)
    # passadores da faixa de lado (pano dobrado por cima do elástico)
    for thp in (68 * mc.D2R, 132 * mc.D2R):
        xp = (TH - thp) * c.cm_th
        dp = ret_redondo(xp, (TT - (a + b) / 2) * c.cm_t, 0.0, 0.0, 0.6, (b - a) / 2 * c.cm_t + 0.15, 0.15)
        mp = dentro(dp, 0.05)
        t.poe(mp, col=OLIVA * 0.92, h=0.09, r=0.92)
        t.poe(costura_reta(np.abs(np.abs(xp) - 0.4), c.y, period=0.28) * mp, col=LINHA_OLIVA, h=0.11)
    # sol no alto e sujeira perto da borda
    t.col = t.col * (1 + 0.07 * (1 - ss(0.0, 0.55, TT)))[..., None]
    suj = ss(0.82, 1.0, TT) * (0.5 + 0.5 * fbm3(P, 0.8, 2, 14))
    t.col = t.col * (1 - 0.14 * suj)[..., None]
    return t, (c.sy, c.sx), (c.ex, c.ez)


# ======================= nv2: polímero areia =======================
def casco2(cs):
    c = Casca(cs, "casco2")
    t = Tela(c.x, c.y)
    P, TH, TT, q = c.P, c.TH, c.TT, c.q
    larga = fbm3(P, 0.3, 3, 21)
    grao = vnoise3(P, 13.0, 22)
    col = AREIA[None, None, :] * (0.92 + 0.1 * larga + 0.05 * grao)[..., None]
    t.poe(np.ones_like(TT), col=col, h=0.007 * grao, r=0.74 + 0.08 * grao)
    # velcro em cima (visto de cima, no referencial do casco)
    dv = ret_redondo(q[..., 0], q[..., 1], 0.0, -3.0, 2.1, 4.8, 0.7)
    mv = dentro(dv, 0.06) * ss(3.0, 4.0, q[..., 2])
    fuzz = fbm3(P, 9.0, 2, 23)
    t.poe(mv, col=VELCRO_AREIA[None, None, :] * (0.82 + 0.22 * fuzz)[..., None], h=0.08 + 0.025 * fuzz, r=0.97)
    t.poe((1 - ss(0.0, 0.08, np.abs(dv))) * ss(3.0, 4.0, q[..., 2]), col=VELCRO_AREIA * 0.7, h=0.05)
    # velcro dos lados, em cima dos trilhos
    ds = ret_redondo((TH - math.pi / 2) * c.cm_th, c.yb, 0.0, 4.6, 3.4, 1.35, 0.45)
    ms = dentro(ds, 0.06)
    t.poe(ms, col=VELCRO_AREIA[None, None, :] * (0.82 + 0.22 * fuzz)[..., None], h=0.08 + 0.025 * fuzz, r=0.97)
    t.poe(1 - ss(0.0, 0.08, np.abs(ds)), col=VELCRO_AREIA * 0.7, h=0.05)
    # lascas da tinta na beirada e nos cantos
    lasca = ss(0.64, 0.7, fbm3(P, 1.5, 3, 24)) * ss(0.9, 0.995, TT)
    lasca = np.maximum(lasca, ss(0.8, 0.83, fbm3(P, 2.6, 3, 25)) * 0.7 * (1 - mv) * (1 - ms))
    t.poe(lasca, col=LASCA, h=-0.012, r=0.6)
    suj = ss(0.85, 1.0, TT) * (0.5 + 0.5 * fbm3(P, 0.9, 2, 26))
    t.col = t.col * (1 - 0.12 * suj)[..., None]
    return t, (c.sy, c.sx), (c.ex, c.ez)


# ======================= nv3: grafite pesado =======================
def casco3(cs):
    c = Casca(cs, "casco3")
    t = Tela(c.x, c.y)
    P, TH, TT = c.P, c.TH, c.TT
    larga = fbm3(P, 0.35, 3, 31)
    casca = fbm3(P, 2.6, 2, 32)
    pinta = vnoise3(P, 16.0, 33)
    col = GRAFITE[None, None, :] * (0.92 + 0.08 * larga + 0.05 * casca + 0.12 * ss(0.8, 0.95, pinta))[..., None]
    t.poe(np.ones_like(TT), col=col, h=0.014 * casca, r=0.6 + 0.08 * casca)
    # friso de borracha na testa (a malha já engrossa ali)
    frente = ss(math.cos(62 * mc.D2R), math.cos(38 * mc.D2R), np.cos(TH))
    mfr = ss(0.885, 0.905, TT) * frente
    nerv = 0.5 + 0.5 * np.cos(2 * np.pi * c.yb / 0.34)
    t.poe(mfr, col=BORRACHA[None, None, :] * (0.9 + 0.12 * nerv)[..., None], h=0.02 * nerv, r=0.82)
    t.poe((1 - ss(0.0, 0.006, np.abs(TT - 0.888))) * frente, col=BORRACHA * 0.6, h=-0.03)
    # degraus da nuca: canto escuro embaixo de cada degrau, quina gasta em cima
    atras = ss(105 * mc.D2R, 140 * mc.D2R, TH)
    for t0 in (0.735, 0.865):
        canto = (1 - ss(0.0, 0.007, np.abs(TT - (t0 + 0.004)))) * atras
        t.col = t.col * (1 - 0.35 * canto)[..., None]
        quina = (1 - ss(0.0, 0.006, np.abs(TT - (t0 + 0.016)))) * atras
        t.col = t.col * (1 + 0.18 * quina)[..., None]
    # desgaste: riscos claros e quinas da borda
    risco = ss(0.86, 0.9, fbm3(P * np.array([1.0, 1.0, 3.0]), 1.2, 3, 34)) * (1 - mfr)
    t.col = t.col * (1 + 0.25 * risco)[..., None]
    gasto = ss(0.97, 1.0, TT) * ss(0.55, 0.7, fbm3(P, 1.8, 2, 35))
    t.poe(gasto * 0.6, col=GRAFITE * 1.35, r=0.45)
    suj = ss(0.85, 1.0, TT) * (0.5 + 0.5 * fbm3(P, 0.9, 2, 36))
    t.col = t.col * (1 - 0.1 * suj)[..., None]
    return t, (c.sy, c.sx), (c.ex, c.ez)


# ======================= peças =======================
def borda(nv):
    """a beirada enrolada: u ao longo da borda (meia volta), v de fora (0) para dentro (1) passando pela ponta"""
    L, Wd = 34.0, 1.9
    sy, sx, x, y, esc = regiao_cm("borda%d" % nv, L, Wd)
    t = Tela(x, y)
    ruido = fbm(x, y, 1.2, 2, 50 + nv)
    if nv == 1:
        # a capa dobra por baixo da beirada, com pesponto do lado de fora
        col = OLIVA[None, None, :] * (0.78 + 0.08 * ruido)[..., None]
        t.poe(np.ones_like(x), col=col, h=0.0, r=0.92)
        t.poe(costura_reta(np.abs(y - 0.35), x, period=0.3), col=LINHA_OLIVA, h=0.02)
    else:
        nerv = 0.5 + 0.5 * np.cos(2 * np.pi * y / 0.32)
        col = BORRACHA[None, None, :] * (0.9 + 0.08 * ruido + 0.06 * nerv)[..., None]
        t.poe(np.ones_like(x), col=col, h=0.012 * nerv, r=0.8)
    return t, (sy, sx), esc


def forro():
    """forro por dentro: almofadas de espuma em tela escura, com vãos"""
    L, Wd = 33.0, 9.0
    sy, sx, x, y, esc = regiao_cm("forro", L, Wd)
    t = Tela(x, y)
    a = np.mod((x + y) / 0.5, 1.0) - 0.5
    b = np.mod((x - y) / 0.5, 1.0) - 0.5
    fio = np.minimum(np.abs(a), np.abs(b))
    furo = ss(0.08, 0.2, fio)
    col = FORRO[None, None, :] * (1.0 - 0.4 * furo + 0.08 * fbm(x, y, 0.3, 2, 61))[..., None]
    t.poe(np.ones_like(x), col=col, h=0.04 * (1 - furo), r=0.93)
    # vãos entre as almofadas
    vx = np.abs(np.mod(x / 5.5 + 0.5, 1.0) - 0.5) * 5.5
    vao = np.maximum(1 - ss(0.1, 0.3, vx), 1 - ss(0.1, 0.3, np.abs(y - 4.2))) * ss(0.6, 1.2, y)
    t.poe(vao, col=FORRO * 0.35, h=-0.25, r=0.95)
    # debrum na beirada
    t.poe(1 - ss(0.45, 0.6, y), col=FORRO * 0.8, h=0.05, r=0.85)
    return t, (sy, sx), esc


def fita():
    """fita de náilon das jugulares: sarja em diagonal, ourela grossa nas beiradas"""
    L, Wd = 12.0, 2.2
    sy, sx, x, y, esc = regiao_cm("fita", L, Wd)
    t = Tela(x, y)
    sarja = 0.5 + 0.5 * np.cos(2 * np.pi * (x + y) / 0.26)
    ourela = 1 - ss(0.08, 0.2, np.minimum(y, Wd - y))
    col = FITA[None, None, :] * (0.88 + 0.09 * sarja + 0.07 * fbm(x, y, 0.5, 2, 71) + 0.06 * ourela)[..., None]
    t.poe(np.ones_like(x), col=col, h=0.012 * sarja + 0.03 * ourela, r=0.86)
    return t, (sy, sx), esc


def peca():
    """fivela de engate (polímero preto): duas passagens da fita e a pega canelada no meio"""
    L, Wd = 3.2, 2.7
    sy, sx, x, y, esc = regiao_cm("peca", L, Wd)
    t = Tela(x, y)
    t.poe(np.ones_like(x), col=POLIMERO[None, None, :] * (0.92 + 0.1 * fbm(x, y, 3.0, 2, 81))[..., None], r=0.45)
    for xc in (0.48, L - 0.48):
        d = ret_redondo(x, y, xc, Wd / 2, 0.13, Wd / 2 - 0.35, 0.08)
        t.poe(dentro(d, 0.04), col=FURO, h=-0.15, r=0.9)
    pega = dentro(np.abs(x - L / 2) - 0.75, 0.05) * dentro(np.abs(y - Wd / 2) - (Wd / 2 - 0.4), 0.05)
    nerv = 0.5 + 0.5 * np.cos(2 * np.pi * x / 0.22)
    t.poe(pega, col=POLIMERO[None, None, :] * (0.85 + 0.25 * nerv)[..., None], h=0.04 * nerv)
    quina = 1 - ss(0.0, 0.14, np.minimum(np.minimum(x, L - x), np.minimum(y, Wd - y)))
    t.poe(quina, h=-0.04, soma_h=True)
    t.col = t.col * (1 + 0.3 * quina)[..., None]
    return t, (sy, sx), esc


def parafuso(t, x, y, cx, cy, r, fenda="cruz"):
    d = np.hypot(x - cx, y - cy)
    m = dentro(d - r, 0.04)
    cup = np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1))
    t.poe(m, col=METAL[None, None, :] * (0.75 + 0.3 * cup)[..., None], h=0.03 + 0.04 * cup, r=0.38, m=0.85)
    if fenda == "cruz":
        f = np.minimum(np.abs(x - cx), np.abs(y - cy))
        t.poe(m * (1 - ss(0.03, 0.06, f)) * (d < r * 0.75), col=METAL * 0.3, h=0.0)
    else:
        ang = np.arctan2(y - cy, x - cx)
        hexa = d * np.cos(np.mod(ang, np.pi / 3) - np.pi / 6)
        t.poe(m * dentro(hexa - r * 0.45, 0.03), col=METAL * 0.25, h=0.0)


def trilho():
    """trilho dos lados (nv2): canal no meio com rasgos, três parafusos, quinas gastas"""
    L, Wd = 16.5, 2.1
    sy, sx, x, y, esc = regiao_cm("trilho", L, Wd)
    t = Tela(x, y)
    t.poe(np.ones_like(x), col=POLIMERO[None, None, :] * (0.95 + 0.1 * fbm(x, y, 1.0, 2, 91))[..., None], r=0.5)
    canal = dentro(np.abs(y - Wd / 2) - 0.36, 0.04)
    t.poe(canal, col=POLIMERO * 0.7, h=-0.08, r=0.55)
    passo = 1.75
    xr = np.mod(x - 0.6, passo) - passo / 2
    rasgo = dentro(ret_redondo(xr, y, 0.0, Wd / 2, 0.42, 0.2, 0.18), 0.03) * dentro(np.abs(x - L / 2) - (L / 2 - 1.2), 0.04)
    t.poe(rasgo, col=FURO, h=-0.3, r=0.9)
    for xc in (1.0, L / 2 + passo / 2, L - 1.0):
        parafuso(t, x, y, xc, Wd / 2, 0.3, "hex")
    quina = 1 - ss(0.0, 0.12, np.minimum(y, Wd - y))
    t.poe(quina, h=-0.03, soma_h=True)
    t.col = t.col * (1 + 0.35 * quina)[..., None]
    return t, (sy, sx), esc


def placa():
    """placa de fixação na testa (nv2): beirada alta, rebaixo com a abertura do engate e dois parafusos"""
    C = me.canto_redondo(np.array([[-3.6, -2.4], [3.6, -2.4], [3.6, 2.0], [-3.6, 2.0]]), [1.3, 1.3, 0.8, 0.8], 4)
    C = me.reamostra(C, 40)
    mn, mx = C.min(0), C.max(0)
    sy, sx, LU, LV, (pw, ph) = grade("placa")
    X = mn[0] + LU * (mx[0] - mn[0])
    Y = mn[1] + LV * (mx[1] - mn[1])
    t = Tela(X, Y)
    t.poe(np.ones_like(X), col=POLIMERO[None, None, :] * (0.9 + 0.12 * fbm(X, Y, 1.5, 2, 101))[..., None], r=0.5)
    d, _ = mt.poligono_sdf(X, Y, C)
    beira = ss(-0.45, -0.3, d)
    t.poe(1 - beira, h=-0.06, soma_h=True)
    t.col = t.col * (1 + 0.15 * beira * (1 - ss(-0.12, 0.0, d)))[..., None]
    ab = ret_redondo(X, Y, 0.0, 0.55, 1.6, 0.55, 0.3)
    t.poe(dentro(ab, 0.04), col=FURO, h=-0.35, r=0.9)
    t.poe(1 - ss(0.0, 0.08, np.abs(ab)), col=POLIMERO * 1.4)
    for xc in (-2.55, 2.55):
        parafuso(t, X, Y, xc, -1.25, 0.32, "hex")
    # parede da placa (fundo da região)
    t.poe((LV > 0.97).astype(float), col=POLIMERO * 0.9, h=0.0)
    return t, (sy, sx), ((mx[0] - mn[0]) / pw, (mx[1] - mn[1]) / ph)


def concha():
    """concha da orelha (nv3): emborrachada, anel canelado, grade no meio e um botão de ajuste atrás em cima"""
    Ax, Ay = 4.0, 4.6
    sy, sx, LU, LV, (pw, ph) = grade("concha")
    X = -Ax + LU * 2 * Ax
    Y = -Ay + LV * 2 * Ay
    t = Tela(X, Y)
    s = np.hypot(X / Ax, Y / Ay)
    ang = np.arctan2(Y / Ay, X / Ax)
    t.poe(np.ones_like(X), col=rgb(45, 46, 45)[None, None, :] * (0.92 + 0.1 * fbm(X, Y, 1.2, 2, 111))[..., None], r=0.62)
    anel = ss(0.78, 0.82, s)
    nerv = 0.5 + 0.5 * np.cos(ang * 48)
    t.poe(anel, col=BORRACHA[None, None, :] * (0.85 + 0.2 * nerv)[..., None], h=0.03 * nerv, r=0.85)
    t.poe(1 - ss(0.0, 0.025, np.abs(s - 0.78)), col=FURO, h=-0.06)
    # grade: furinhos em quincôncio
    gx = np.mod(X / 0.36, 1.0) - 0.5
    lin = np.floor(Y / 0.32)
    gx = np.where(np.mod(lin, 2) == 0, gx, np.mod(X / 0.36 + 0.5, 1.0) - 0.5)
    gy = np.mod(Y / 0.32, 1.0) - 0.5
    furo = dentro(np.hypot(gx * 0.36, gy * 0.32) - 0.085, 0.03) * dentro(s - 0.4, 0.02)
    t.poe(dentro(s - 0.44, 0.02), col=rgb(38, 39, 38), h=-0.04, r=0.55)
    t.poe(furo, col=FURO, h=-0.12, r=0.9)
    # botão de ajuste (serrilhado)
    db = np.hypot(X - 1.95, Y + 2.35)
    mb = dentro(db - 0.5, 0.03)
    serr = 0.5 + 0.5 * np.cos(np.arctan2(Y + 2.35, X - 1.95) * 20)
    t.poe(mb, col=POLIMERO[None, None, :] * (0.8 + 0.4 * serr * ss(0.35, 0.48, db))[..., None], h=0.1, r=0.45)
    # parede (fundo da região)
    t.poe((LV > 0.97).astype(float), col=BORRACHA, h=0.0, r=0.85)
    return t, (sy, sx), (2 * Ax / pw, 2 * Ay / ph)


def pivo():
    """pivô da viseira (nv3): disco serrilhado com parafuso no meio"""
    R = 1.7
    sy, sx, LU, LV, (pw, ph) = grade("pivo")
    X = -R + LU * 2 * R
    Y = -R + LV * 2 * R
    t = Tela(X, Y)
    r = np.hypot(X, Y)
    t.poe(np.ones_like(X), col=GRAFITE[None, None, :] * (0.7 + 0.1 * fbm(X, Y, 2.0, 2, 121))[..., None], r=0.5)
    serr = 0.5 + 0.5 * np.cos(np.arctan2(Y, X) * 40)
    t.poe(ss(1.2, 1.3, r), col=GRAFITE[None, None, :] * (0.55 + 0.35 * serr)[..., None], h=0.03 * serr)
    t.poe(1 - ss(0.0, 0.04, np.abs(r - 1.15)), col=FURO, h=-0.04)
    parafuso(t, X, Y, 0.0, 0.0, 0.45, "hex")
    t.poe((LV > 0.97).astype(float), col=GRAFITE * 0.6, h=0.0)
    return t, (sy, sx), (2 * R / pw, 2 * R / ph)


def acabamento(t, poeira=0.18):
    """sombra das cavidades e poeira leve"""
    H = t.h
    cav = np.clip((box_blur(H, 3) - H) / 0.04, 0, 1)
    col = t.col * (1 - 0.3 * cav[..., None])
    po = ss(0.62, 0.85, fbm(t.x, t.z, 0.25, 4, 77)) * poeira
    col = col * (1 - po[..., None]) + mt.POEIRA[None, None, :] * po[..., None]
    ao = 1 - 0.55 * cav
    return np.clip(col, 0, 1), ao


def cascos(D, js):
    """os três cascos do personagem masculino, refeitos pela forma gravada"""
    J = json.load(open(js))
    cab = mc.Cabeca(D, "m")
    cab.forma = mc.Forma(**J["formas"]["m"])
    return {nv: mc.Casco(cab, nv) for nv in (1, 2, 3)}


def faz(D, js, out_dir, previa=None):
    cs = cascos(D, js)
    cor = np.zeros((TEX, TEX, 3))
    cor[:] = POLIMERO
    nrm = np.zeros((TEX, TEX, 3))
    nrm[..., 2] = 1.0
    orm = np.zeros((TEX, TEX, 3))
    orm[..., 0] = 1.0
    orm[..., 1] = 0.6
    tarefas = [(casco1, (cs[1],), 0.12), (casco2, (cs[2],), 0.16), (casco3, (cs[3],), 0.1),
               (borda, (1,), 0.1), (borda, (2,), 0.1), (borda, (3,), 0.1), (forro, (), 0.0), (fita, (), 0.1),
               (peca, (), 0.05), (trilho, (), 0.08), (placa, (), 0.06), (concha, (), 0.06), (pivo, (), 0.04)]
    for fn, args, po in tarefas:
        t, (sy, sx), (ex, ez) = fn(*args)
        col, ao = acabamento(t, po)
        cor[sy, sx] = col
        nrm[sy, sx] = mt.to_normal(t.h, ex, ez)
        orm[sy, sx, 0] = ao
        orm[sy, sx, 1] = np.clip(t.r, 0.05, 1)
        orm[sy, sx, 2] = np.clip(t.m, 0, 1)
        print("  ", fn.__name__, args[0] if args and isinstance(args[0], int) else "", "ok")
    os.makedirs(out_dir, exist_ok=True)
    Image.fromarray((cor * 255 + 0.5).astype(np.uint8)).save(out_dir + "/capacete_cor.png", optimize=True)
    Image.fromarray(((nrm * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(out_dir + "/capacete_relevo.png",
                                                                          optimize=True)
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).save(out_dir + "/capacete_orm.png", optimize=True)
    if previa:
        a = Image.fromarray((cor * 255 + 0.5).astype(np.uint8))
        b = Image.fromarray(((nrm * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8))
        im = Image.new("RGB", (TEX * 2, TEX))
        im.paste(a, (0, 0))
        im.paste(b, (TEX, 0))
        im.save(previa)
    print("texturas dos capacetes gravadas em", out_dir)


if __name__ == "__main__":
    faz(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else None)
