"""Decalques das skins do avião do lote 3 (feitos em código, sem nada baixado):
  aviao_grafite_voador_lado.png  grafite das laterais da fuselagem e do leme (bolhas, flechas, estrelas, avião de papel)
  aviao_grafite_voador_asa.png   grafite em cima das asas (faixa em zigue-zague, flechas para as pontas, respingos)
  aviao_tormenta_lado.png        raios das laterais e do leme (dados: miolo, halo, fase de cada grupo)
  aviao_tormenta_asa.png         raios em cima das asas, da raiz até as pontas (dados)
  aviao_tormenta_topo.png        raio da espinha, no dorso (dados)
  aviao_tormenta_nuvem.png       nuvem de tempestade que emenda nos quatro lados (dados: densidade, luz, detalhe)
Lateral: z -11,2 (nariz, esquerda da imagem) a 17,8 (cauda), y 0 (embaixo) a 11,82 (topo do leme).
Asa (vista de cima): x -20 a 20, z 4,5 (borda de fuga, em cima da imagem) a -3,3 (bordo de ataque).
uso: python3 tools/make_aviao_lote3.py [nomes]"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

GD = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(GD, 'assets/vehicles/skins/')
SS = 2

# ---------------- lateral ----------------
LW, LH = 2048, 832
Z0, Z1, YT = -11.2, 17.8, 11.82
KL = LW * SS / (Z1 - Z0)              # pixels por metro (os dois eixos ficam quase iguais)


def L(z, y):
    return ((z - Z0) * KL, (YT - y) / YT * LH * SS)


# ---------------- asa ----------------
AW, AH = 2048, 400
X0, X1, ZA1, ZA0 = -20.0, 20.0, 4.5, -3.3
KA = AW * SS / (X1 - X0)


def A(x, z):
    return ((x - X0) * KA, (ZA1 - z) / (ZA1 - ZA0) * AH * SS)


def fus_bot(z):
    return 0.12 if z < 7 else (0.12 + (z - 7) * 0.81 if z < 10 else 2.55 + (z - 10) * 0.235)


PAL = {'rosa': (255, 46, 136), 'laranja': (255, 138, 0), 'amarelo': (255, 212, 0), 'lima': (140, 224, 30),
       'ciano': (0, 194, 240), 'azul': (47, 91, 255), 'roxo': (123, 47, 208), 'preto': (17, 15, 20), 'branco': (255, 255, 255)}


def rgba(c, a=255):
    return tuple(c[:3]) + (a,)


# ---------------- curvas e traços ----------------
def catmull(pts, n=16):
    pts = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = [np.array(p, float) for p in pts[i - 1:i + 3]]
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(np.array(pts[-2], float))
    return np.array(out)


def faixa(pts, larg, conv, n=16, ponta=True):
    """polígono de um traço que segue a curva pts (metros) com a largura larg(t) (t 0..1); conv = metros -> pixels"""
    c = catmull(pts, n)
    d = np.gradient(c, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
    nr = np.stack([-d[:, 1], d[:, 0]], 1)
    t = np.linspace(0, 1, len(c))
    w = np.array([larg(tt) for tt in t])[:, None] * 0.5
    a = c + nr * w
    b = c - nr * w
    poly = [conv(*p) for p in a] + [conv(*p) for p in b[::-1]]
    return poly


def chama_larg(w0, w1, pico=0.35):
    """largura de pena/labareda: cresce rápido e afina até a ponta"""
    def f(t):
        if t < pico:
            return w0 + (w1 - w0) * math.sin(t / pico * math.pi / 2)
        return w1 * math.cos((t - pico) / (1 - pico) * math.pi / 2) ** 0.9 + 0.004
    return f


def estrela4(cx, cy, r, ri=0.28, rot=0.0):
    pts = []
    for k in range(8):
        a = rot + k * math.pi / 4
        rr = r if k % 2 == 0 else r * ri
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def degrade(size, c0, c1, ang=90.0, p0=0.0, p1=1.0):
    """imagem RGBA com degradê linear de c0 a c1 na direção ang (graus; 90 = de cima para baixo)"""
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    a = math.radians(ang)
    t = (xx * math.cos(a) + yy * math.sin(a))
    t = (t - t.min()) / max(1e-6, t.max() - t.min())
    t = np.clip((t - p0) / max(1e-6, p1 - p0), 0, 1)[..., None]
    c = np.array(c0[:3], np.float32) * (1 - t) + np.array(c1[:3], np.float32) * t
    return Image.fromarray(np.dstack([c, np.full((h, w), 255, np.float32)]).astype(np.uint8), 'RGBA')


def pintar(im, mask, fill):
    """fill = cor ou imagem RGBA do tamanho de im; mask = L"""
    if isinstance(fill, Image.Image):
        im.paste(fill, (0, 0), mask)
    else:
        im.paste(Image.new('RGBA', im.size, rgba(fill)), (0, 0), mask)


def salvar(im, nome, size):
    im = im.resize(size, Image.LANCZOS)
    im.save(OUT + nome)
    print('ok:', OUT + nome)


# =====================================================================================================
# GRAFITE VOADOR
# =====================================================================================================
def bolhas(im, circ, c_top, c_bot, conv, k, sombra=(0.24, -0.2), cs=(70, 24, 110), contorno=0.11, rasto=None, rng=None):
    """grupo de bolhas (círculos em metros) com contorno preto, volume (extrusão) e brilho; rasto = respingos
    soprados para trás (z) a partir das bolhas de baixo"""
    dr = ImageDraw.Draw(im)
    def circ_px(z, y, r):
        cx, cy = conv(z, y)
        return [cx - r * k, cy - r * k, cx + r * k, cy + r * k]
    passos = 7
    for i in range(passos + 1):
        f = i / passos
        for (z, y, r) in circ:
            dr.ellipse(circ_px(z + sombra[0] * f, y + sombra[1] * f, r + contorno), fill=rgba(PAL['preto']))
    for i in range(passos + 1):
        f = i / passos
        for (z, y, r) in circ:
            dr.ellipse(circ_px(z + sombra[0] * f, y + sombra[1] * f, r), fill=rgba(cs))
    for (z, y, r) in circ:
        dr.ellipse(circ_px(z, y, r + contorno), fill=rgba(PAL['preto']))
    # rastos (tinta soprada para trás)
    if rasto:
        for (z, y, comp, esp, cor) in rasto:
            x0, y0 = conv(z, y + esp / 2)
            x1, y1 = conv(z + comp, y - esp / 2)
            dr.rounded_rectangle([x0 - contorno * k, y0 - contorno * k, x1 + contorno * k, y1 + contorno * k], radius=(esp / 2 + contorno) * k, fill=rgba(PAL['preto']))
            dr.ellipse(circ_px(z + comp, y, esp * 0.85 + contorno), fill=rgba(PAL['preto']))
    m = Image.new('L', im.size, 0)
    dm = ImageDraw.Draw(m)
    for (z, y, r) in circ:
        dm.ellipse(circ_px(z, y, r), fill=255)
    ys = [conv(z, y + r)[1] for (z, y, r) in circ] + [conv(z, y - r)[1] for (z, y, r) in circ]
    y0, y1 = min(ys), max(ys)
    g = degrade(im.size, c_top, c_bot, 90, y0 / im.size[1], y1 / im.size[1])
    pintar(im, m, g)
    if rasto:
        for (z, y, comp, esp, cor) in rasto:
            x0, y0_ = conv(z, y + esp / 2)
            x1, y1_ = conv(z + comp, y - esp / 2)
            dr.rounded_rectangle([x0, y0_, x1, y1_], radius=esp / 2 * k, fill=rgba(cor))
            dr.ellipse(circ_px(z + comp, y, esp * 0.85), fill=rgba(cor))
    # brilhos
    for (z, y, r) in circ:
        cx, cy = conv(z - r * 0.38, y + r * 0.42)
        dr.ellipse([cx - r * 0.26 * k, cy - r * 0.12 * k, cx + r * 0.26 * k, cy + r * 0.12 * k], fill=(255, 255, 255, 235))
        cx2, cy2 = conv(z - r * 0.02, y + r * 0.6)
        dr.ellipse([cx2 - r * 0.07 * k, cy2 - r * 0.07 * k, cx2 + r * 0.07 * k, cy2 + r * 0.07 * k], fill=(255, 255, 255, 235))


def flecha(im, pts, larg, cor_a, cor_b, conv, k, contorno=0.1, cab=1.0, sombra=(0.2, -0.16), cs=(30, 20, 60)):
    """flecha grossa em curva (metros), contorno preto, volume e cabeça no fim"""
    dr = ImageDraw.Draw(im)
    c = catmull(pts, 16)
    d = c[-1] - c[-2]
    d /= np.linalg.norm(d) + 1e-9
    nr = np.array([-d[1], d[0]])
    tip = c[-1] + d * cab * 1.1
    def cabeca(e, off=(0, 0)):
        o = np.array(off)
        b = c[-1] + o
        return [conv(*(b + nr * (larg * 0.5 + cab * 0.55 + e))), conv(*(tip + o + d * e * 1.6)), conv(*(b - nr * (larg * 0.5 + cab * 0.55 + e)))]
    def corpo(e, off=(0, 0)):
        pp = [(p[0] + off[0], p[1] + off[1]) for p in pts]
        return faixa(pp, lambda t: larg + 2 * e, conv)
    for i in range(7):
        f = i / 6
        off = (sombra[0] * f, sombra[1] * f)
        dr.polygon(corpo(contorno, off), fill=rgba(PAL['preto']))
        dr.polygon(cabeca(contorno, off), fill=rgba(PAL['preto']))
    for i in range(7):
        f = i / 6
        off = (sombra[0] * f, sombra[1] * f)
        dr.polygon(corpo(0, off), fill=rgba(cs))
        dr.polygon(cabeca(0, off), fill=rgba(cs))
    dr.polygon(corpo(contorno), fill=rgba(PAL['preto']))
    dr.polygon(cabeca(contorno), fill=rgba(PAL['preto']))
    m = Image.new('L', im.size, 0)
    dm = ImageDraw.Draw(m)
    dm.polygon(corpo(0), fill=255)
    dm.polygon(cabeca(0), fill=255)
    xs = [conv(*p)[0] for p in c]
    g = degrade(im.size, cor_a, cor_b, 0, min(xs) / im.size[0], max(xs) / im.size[0])
    pintar(im, m, g)
    # filete de brilho no meio do corpo
    dr.line([conv(*(p + nr * larg * 0.22)) for p in c[2:-2]], fill=(255, 255, 255, 200), width=max(2, int(larg * 0.12 * k)))


def respingos(im, cx, cy, raio, n, cores, conv, k, rng, rmin=0.025, rmax=0.09):
    dr = ImageDraw.Draw(im)
    for _ in range(n):
        a = rng.uniform(0, 2 * math.pi)
        d = raio * math.sqrt(rng.uniform(0, 1))
        r = rng.uniform(rmin, rmax) * (1.2 - d / raio * 0.7)
        x, y = conv(cx + math.cos(a) * d, cy + math.sin(a) * d)
        c = cores[rng.integers(len(cores))]
        dr.ellipse([x - r * k, y - r * k, x + r * k, y + r * k], fill=rgba(c))


def brilho4(im, cx, cy, r, conv, k, cor=(255, 255, 255), contorno=0.05, rot=0.0):
    dr = ImageDraw.Draw(im)
    p = [conv(*q) for q in estrela4(cx, cy, r + contorno * 1.8, 0.3, rot)]
    dr.polygon(p, fill=rgba(PAL['preto']))
    p = [conv(*q) for q in estrela4(cx, cy, r, 0.26, rot)]
    dr.polygon(p, fill=rgba(cor))


def aviao_papel(im, cx, cy, s, conv, k, rng):
    """avião de papel (grafite) voando para o nariz e para cima, com o rastro tracejado em laço"""
    dr = ImageDraw.Draw(im)
    # rastro tracejado (laço) saindo de trás
    t = np.linspace(0, 1, 160)
    zz = cx + s * 0.55 + t * s * 1.0 + np.sin(t * math.pi * 2.0) * s * 0.35
    yy = cy - s * 0.25 - t * s * 1.25 + (1 - np.cos(t * math.pi * 2.0)) * s * 0.28
    pts = [conv(a, b) for a, b in zip(zz, yy)]
    for i in range(0, len(pts) - 6, 10):
        dr.line(pts[i:i + 6], fill=rgba(PAL['preto']), width=int(0.16 * k))
    for i in range(0, len(pts) - 6, 10):
        dr.line(pts[i:i + 6], fill=rgba(PAL['rosa']), width=int(0.09 * k))
    # o avião: ponta para a frente (z menor) e para cima
    ang = math.radians(28)
    def R(u, v):
        return conv(cx + (u * math.cos(ang) - v * math.sin(ang)) * s * -1, cy + (u * math.sin(ang) + v * math.cos(ang)) * s)
    nariz = (0.95, 0.0)
    asa_c = [(-0.6, 0.55), nariz, (-0.35, 0.02)]
    asa_b = [(-0.6, -0.15), nariz, (-0.35, 0.02)]
    quilha = [(-0.35, 0.02), nariz, (-0.5, -0.42)]
    for poly, cor in ((asa_c, (250, 250, 252)), (quilha, (176, 196, 230)), (asa_b, (214, 226, 246))):
        dr.polygon([R(*p) for p in poly], fill=rgba(cor), outline=rgba(PAL['preto']))
    for poly in (asa_c, quilha, asa_b):
        q = [R(*p) for p in poly] + [R(*poly[0])]
        dr.line(q, fill=rgba(PAL['preto']), width=int(0.09 * k), joint='curve')
    brilho4(im, cx - s * 1.05, cy + s * 0.55, 0.32, conv, k, PAL['amarelo'])
    brilho4(im, cx + s * 0.2, cy + s * 0.95, 0.2, conv, k, PAL['ciano'])


def mural_fundo(im, k, rng):
    """fundo do mural: faixa de spray do roxo (nariz) ao laranja (cauda), com a borda de cima em nuvem e contorno
    branco, pingos brancos escorrendo e névoa de spray na borda"""
    W_, H_ = im.size
    zs = np.linspace(-10.6, 15.6, 400)
    def topo(z):
        return min(4.55, 3.45 + 0.32 * math.sin(z * 0.95) + 0.14 * math.sin(z * 2.4 + 1.0) + max(0.0, z - 8.0) * 0.12)
    def fundo(z):
        return fus_bot(z) - 0.3
    m = Image.new('L', im.size, 0)
    dm = ImageDraw.Draw(m)
    up = [L(z, topo(z)) for z in zs]
    dn = [L(z, fundo(z)) for z in zs[::-1]]
    # pontas arredondadas (nariz e cauda)
    dm.polygon(up + dn, fill=255)
    for z in (zs[0], zs[-1]):
        y0, y1 = fundo(z), topo(z)
        x, ya = L(z, y1)
        _, yb = L(z, y0)
        r = (yb - ya) / 2
        dm.ellipse([x - r * 0.6, ya, x + r * 0.6, yb], fill=255)
    # contorno branco (nuvem) por baixo de tudo
    mo = m.filter(ImageFilter.MaxFilter(int(0.09 * k) | 1))
    pintar(im, mo, (255, 255, 255))
    # degradê ao longo do avião
    xx = np.arange(W_, dtype=np.float32) / W_
    stops = [(0.0, (74, 26, 168)), (0.32, (150, 36, 190)), (0.55, (226, 38, 140)), (0.8, (255, 98, 52)), (1.0, (255, 150, 30))]
    cols = np.zeros((W_, 3), np.float32)
    for (a, ca), (b, cb) in zip(stops[:-1], stops[1:]):
        sel = (xx >= a) & (xx <= b)
        t = ((xx[sel] - a) / (b - a))[:, None]
        cols[sel] = np.array(ca) * (1 - t) + np.array(cb) * t
    # luz de spray: mais claro no meio da faixa (de cima para baixo)
    yy = np.arange(H_, dtype=np.float32)[:, None, None]
    ymid = L(0, 2.3)[1]
    luz = 1.0 + 0.16 * np.exp(-((yy - ymid) / (1.3 * k)) ** 2)
    g = np.clip(cols[None] * luz, 0, 255)
    gi = Image.fromarray(np.dstack([g, np.full(g.shape[:2], 255, np.float32)]).astype(np.uint8), 'RGBA')
    pintar(im, m, gi)
    # névoa de spray fora da borda (pontinhos)
    dr = ImageDraw.Draw(im)
    for _ in range(1800):
        z = rng.uniform(-10.4, 15.4)
        y = topo(z) + abs(rng.normal(0, 0.18)) + 0.06
        r = rng.uniform(0.008, 0.03)
        x, yv = L(z, y)
        t = (z + 10.6) / 26.2
        c = stops[min(4, int(t * 4.999))][1]
        dr.ellipse([x - r * k, yv - r * k, x + r * k, yv + r * k], fill=rgba(c))
    # pingos brancos escorrendo da borda de cima (para dentro da faixa)
    for _ in range(26):
        z = rng.uniform(-9.8, 14.5)
        y = topo(z) - 0.02
        comp = rng.uniform(0.25, 0.9)
        e = rng.uniform(0.05, 0.09)
        x, y0 = L(z, y)
        _, y1 = L(z, y - comp)
        dr.rounded_rectangle([x - e * k / 2, y0, x + e * k / 2, y1], radius=e * k / 2, fill=(255, 255, 255, 255))
        dr.ellipse([x - e * 0.8 * k, y1 - e * 0.8 * k, x + e * 0.8 * k, y1 + e * 0.8 * k], fill=(255, 255, 255, 255))
    return topo


def grafite_lado():
    rng = np.random.default_rng(7)
    im = Image.new('RGBA', (LW * SS, LH * SS), (0, 0, 0, 0))
    k = KL
    mural_fundo(im, k, rng)
    # estrelinhas e pontos de luz no fundo
    for _ in range(40):
        z = rng.uniform(-10, 14)
        lo = fus_bot(z) + 0.25
        y = rng.uniform(lo, max(lo + 0.1, 3.3 + max(0.0, z - 8.0) * 0.12))
        brilho4(im, z, y, rng.uniform(0.07, 0.14), L, k, (255, 255, 255), contorno=0.0, rot=rng.uniform(0, 1))
    # flecha comprida de velocidade: do nariz até a cauda, subindo com a fuselagem
    flecha(im, [(-9.3, 0.95), (-3.0, 0.85), (3.0, 0.9), (7.3, 1.3), (10.2, 2.95), (12.9, 3.6)], 0.55,
           PAL['ciano'], (40, 120, 255), L, k, cab=1.0)
    respingos(im, -2.0, 2.4, 3.4, 120, [PAL['amarelo'], PAL['ciano'], PAL['lima'], PAL['branco']], L, k, rng)
    respingos(im, 8.0, 2.6, 2.4, 80, [PAL['amarelo'], PAL['ciano'], PAL['branco']], L, k, rng)
    # bolhas grandes (sem letras) com volume, brilho e tinta soprada para trás
    bolhas(im, [(-7.4, 2.35, 1.0), (-6.2, 2.95, 0.82), (-6.25, 1.75, 0.72), (-5.05, 2.4, 0.95), (-4.0, 2.95, 0.66), (-3.95, 1.8, 0.6)],
           PAL['amarelo'], (255, 150, 0), L, k, cs=(40, 10, 70),
           rasto=[(-3.6, 1.45, 2.6, 0.24, (255, 150, 0)), (-3.0, 2.4, 1.8, 0.17, (255, 150, 0))])
    bolhas(im, [(0.0, 2.5, 1.05), (1.3, 3.0, 0.8), (1.25, 1.85, 0.74), (2.5, 2.45, 0.95), (3.55, 2.0, 0.62), (3.5, 2.95, 0.55)],
           (120, 240, 255), (30, 110, 255), L, k, cs=(20, 10, 60),
           rasto=[(3.8, 1.62, 2.6, 0.24, (30, 110, 255)), (4.0, 2.55, 1.6, 0.16, (30, 110, 255))])
    bolhas(im, [(6.5, 2.75, 0.82), (7.55, 3.15, 0.66), (7.5, 2.4, 0.6), (8.6, 2.95, 0.7), (9.5, 3.35, 0.5)],
           (200, 255, 90), (40, 170, 60), L, k, cs=(10, 50, 30),
           rasto=[(9.6, 2.75, 2.0, 0.2, (40, 170, 60))])
    for (z, y, r, c) in ((-9.0, 3.1, 0.42, PAL['branco']), (-1.4, 3.7, 0.38, PAL['amarelo']), (4.8, 3.6, 0.44, PAL['branco']),
                         (-8.3, 1.25, 0.3, PAL['ciano']), (11.0, 3.95, 0.32, PAL['branco']), (-1.9, 1.05, 0.32, PAL['amarelo']),
                         (5.6, 1.25, 0.28, PAL['lima'])):
        brilho4(im, z, y, r, L, k, c, rot=rng.uniform(-0.2, 0.2))
    # leme: nuvem de spray ciano com o avião de papel e o rastro em laço
    dr = ImageDraw.Draw(im)
    nv = Image.new('L', im.size, 0)
    dn = ImageDraw.Draw(nv)
    for (z, y, r) in ((14.4, 8.4, 1.45), (15.6, 7.4, 1.2), (13.6, 7.0, 1.0), (15.3, 9.6, 1.0), (14.0, 9.8, 0.8)):
        x, yy = L(z, y)
        dn.ellipse([x - r * k, yy - r * k, x + r * k, yy + r * k], fill=255)
    pintar(im, nv.filter(ImageFilter.MaxFilter(int(0.09 * k) | 1)), (17, 15, 20))
    pintar(im, nv, degrade(im.size, (0, 200, 245), (60, 70, 220), 90, L(0, 10.8)[1] / im.size[1], L(0, 6.0)[1] / im.size[1]))
    aviao_papel(im, 14.5, 8.5, 1.55, L, k, rng)
    respingos(im, 14.6, 6.0, 1.2, 40, [PAL['amarelo'], PAL['branco'], PAL['rosa']], L, k, rng, 0.02, 0.06)
    salvar(im, 'aviao_grafite_voador_lado.png', (LW, LH))


def grafite_asa():
    """em cima das asas: faixa de spray do roxo (raiz) ao laranja (ponta) com contorno branco e névoa, o raio
    amarelo correndo no meio, a flecha ciano na faixa branca do bordo de fuga e respingos"""
    rng = np.random.default_rng(11)
    im = Image.new('RGBA', (AW * SS, AH * SS), (0, 0, 0, 0))
    k = KA
    W_, H_ = im.size
    stops = [(0.0, (74, 26, 168)), (0.35, (150, 36, 190)), (0.6, (226, 38, 140)), (0.85, (255, 98, 52)), (1.0, (255, 150, 30))]

    def fuga(x):          # bordo de fuga (a asa afina para a ponta)
        return 4.11 - 0.095 * max(0.0, abs(x) - 2.2)

    def za(x):            # borda da faixa no lado do bordo de ataque
        return -0.2 + 0.08 * math.sin(abs(x) * 1.7)

    def zb(x):            # borda de trás em nuvem
        return za(x) + (fuga(x) - za(x)) * 0.66 + 0.22 * math.sin(abs(x) * 0.9 + 1.0) + 0.1 * math.sin(abs(x) * 2.3)

    m = Image.new('L', im.size, 0)
    dm = ImageDraw.Draw(m)
    for side in (-1, 1):
        xs = np.linspace(2.4, 19.0, 160)
        up = [A(side * x, za(x)) for x in xs]
        dn = [A(side * x, zb(x)) for x in xs[::-1]]
        dm.polygon(up + dn, fill=255)
        # ponta arredondada
        xp = side * 19.0
        a_, b_ = A(xp, za(19.0)), A(xp, zb(19.0))
        y0_, y1_ = sorted((a_[1], b_[1]))
        r = (y1_ - y0_) / 2
        dm.ellipse([a_[0] - r * 0.7, y0_, a_[0] + r * 0.7, y1_], fill=255)
    mo = m.filter(ImageFilter.MaxFilter(int(0.1 * k) | 1))
    pintar(im, mo, (255, 255, 255))
    xx = np.abs(np.arange(W_, dtype=np.float32) / W_ * (X1 - X0) + X0)
    t = np.clip((xx - 2.4) / (19.4 - 2.4), 0, 1)
    cols = np.zeros((W_, 3), np.float32)
    for (a, ca), (b, cb) in zip(stops[:-1], stops[1:]):
        sel = (t >= a) & (t <= b)
        u = ((t[sel] - a) / (b - a))[:, None]
        cols[sel] = np.array(ca) * (1 - u) + np.array(cb) * u
    yy = np.arange(H_, dtype=np.float32)[:, None, None]
    ymid = A(0, 1.0)[1]
    luz = 1.0 + 0.14 * np.exp(-((yy - ymid) / (0.9 * k)) ** 2)
    g = np.clip(cols[None] * luz, 0, 255)
    gi = Image.fromarray(np.dstack([g, np.full(g.shape[:2], 255, np.float32)]).astype(np.uint8), 'RGBA')
    pintar(im, m, gi)
    dr = ImageDraw.Draw(im)
    # névoa de spray atrás da borda em nuvem
    for _ in range(2400):
        x = rng.uniform(2.6, 19.2)
        side = 1 if rng.uniform() < 0.5 else -1
        z = zb(x) + abs(rng.normal(0, 0.16)) + 0.05
        if z > fuga(x) - 0.05:
            continue
        r = rng.uniform(0.008, 0.028)
        px, pz = A(side * x, z)
        tt = (x - 2.4) / 17.0
        c = stops[min(4, int(tt * 4.999))][1]
        dr.ellipse([px - r * k, pz - r * k, px + r * k, pz + r * k], fill=rgba(c))
    for side in (-1, 1):
        # raio amarelo no meio da faixa
        pts = []
        for i in range(17):
            x = 3.3 + i * 0.96
            zc = (za(x) + zb(x)) / 2
            amp = (zb(x) - za(x)) * 0.26
            pts.append((side * x, zc + (amp if i % 2 else -amp)))
        for w, c in ((0.5, PAL['preto']), (0.3, PAL['amarelo'])):
            dr.line([A(*p) for p in pts], fill=rgba(c), width=int(w * k), joint='curve')
        # flecha ciano na faixa branca de trás, apontando para a ponta
        zf = [(fuga(x) + zb(x)) / 2 + 0.06 for x in (4.0, 9.0, 13.5)]
        flecha(im, [(side * 4.0, zf[0]), (side * 9.0, zf[1]), (side * 13.5, zf[2])], 0.34, PAL['ciano'], PAL['azul'], A, k,
               cab=0.62, sombra=(0.0, 0.1), contorno=0.07)
        respingos(im, side * 16.2, 3.0, 1.1, 50, [PAL['rosa'], PAL['amarelo'], PAL['lima'], PAL['ciano']], A, k, rng, 0.03, 0.1)
        brilho4(im, side * 7.6, (za(7.6) + zb(7.6)) / 2 + 0.55, 0.26, A, k, PAL['branco'], contorno=0.0)
        brilho4(im, side * 14.8, (za(14.8) + zb(14.8)) / 2 - 0.45, 0.22, A, k, PAL['amarelo'])
        brilho4(im, side * 18.2, (za(18.2) + zb(18.2)) / 2 + 0.3, 0.2, A, k, PAL['branco'], contorno=0.0)
    salvar(im, 'aviao_grafite_voador_asa.png', (AW, AH))


# =====================================================================================================
# TORMENTA
# =====================================================================================================
# Os raios ficam em texturas de dados (sem compressão, com mipmaps, 1/4 da resolução de desenho):
#   R = miolo do raio, G = halo (o brilho em volta, que também acende a nuvem),
#   B = fase: cada grupo de raios acende no seu tempo (grupo g começa em g/6) e, dentro do grupo, a fase cresce
#       um pouco da origem para as pontas (o clarão corre pelo raio).
# A nuvem é uma textura de dados 512 x 512 que emenda nos quatro lados: R = densidade, G = luz vinda de cima
# (0,5 = neutro), B = detalhe fino. O shader (aviao_tormenta.gdshader) faz a nuvem correr e acende os raios.
NGRUPOS = 6
VEL_FASE = 0.0022      # fase por metro de raio (o clarão leva uns 0,15 s da origem até a ponta)

# ---------------- dorso (vista de cima) ----------------
TW, TH = 256, 1536
TX0, TX1, TZ0, TZ1 = -2.4, 2.4, -11.2, 17.8
KT = TW * SS / (TX1 - TX0)


def T(x, z):
    return ((x - TX0) * KT, (z - TZ0) / (TZ1 - TZ0) * TH * SS)


def caixa(a, r, eixo):
    n = a.shape[eixo]
    pad = [(0, 0)] * a.ndim
    pad[eixo] = (r + 1, r)
    c = np.cumsum(np.pad(a, pad), axis=eixo)
    return (np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=eixo) - np.take(c, np.arange(n), axis=eixo)) / (2 * r + 1)


def borrar(a, s):
    """borrão quase gaussiano (3 caixas) com sigma s em pixels; fora da imagem conta como zero"""
    r = max(1, int(round(s - 0.5)))
    for _ in range(3):
        a = caixa(caixa(a, r, 0), r, 1)
    return a


def reduzir(a, f):
    h, w = a.shape
    return a.reshape(h // f, f, w // f, f).mean(axis=(1, 3))


def zigue(p0, p1, rng, nivel=7, desl=0.2):
    """caminho de raio por deslocamento do ponto médio (metros): cada nível quebra os segmentos ao meio e empurra o
    meio para o lado, proporcional ao tamanho do segmento (nos dois primeiros níveis empurra menos: o raio comprido
    não sai serpenteando)"""
    pts = [np.array(p0, float), np.array(p1, float)]
    for nv in range(nivel):
        dd = desl * (0.2, 0.45, 0.8)[nv] if nv < 3 else desl
        novo = [pts[0]]
        for a, b in zip(pts[:-1], pts[1:]):
            d = b - a
            novo += [(a + b) / 2 + np.array([-d[1], d[0]]) * rng.normal(0.0, dd), b]
        pts = novo
    return np.array(pts)


def apertar(pts, eixo, lo, hi):
    """espreme o caminho para dentro da faixa lo(u)..hi(u) (u = a outra coordenada) sem achatar o zigue-zague"""
    pts = pts.copy()
    u = pts[:, 1 - eixo]
    a = np.array([lo(x) for x in u])
    b = np.array([hi(x) for x in u])
    m, h = (a + b) / 2, (b - a) / 2
    pts[:, eixo] = m + h * np.tanh((pts[:, eixo] - m) / h)
    return pts


class Raios:
    """raios de vários grupos desenhados em alta resolução (metros -> pixels por conv; k = pixels por metro) e
    reduzidos 4x para a textura de dados"""

    def __init__(self, size, conv, k, rng):
        self.W, self.H = size
        self.conv, self.k, self.rng = conv, k, rng
        self.mi, self.fa = {}, {}

    def _dr(self, g):
        if g not in self.mi:
            self.mi[g] = Image.new('L', (self.W, self.H), 0)
            self.fa[g] = Image.new('L', (self.W, self.H), 0)
        return ImageDraw.Draw(self.mi[g]), ImageDraw.Draw(self.fa[g])

    def _traco(self, g, pts, w0, w1, i0, i1, fs):
        dm, df = self._dr(g)
        n = len(pts) - 1
        for i in range(n):
            t = i / max(1, n - 1)
            w = max(1.0, (w0 + (w1 - w0) * t) * self.k)
            iv = int(255 * (i0 + (i1 - i0) * t))
            fv = int(round(255 * fs[i]))
            a, b = self.conv(*pts[i]), self.conv(*pts[i + 1])
            r = w / 2
            for d, v in ((dm, iv), (df, fv)):
                d.line([a, b], fill=v, width=int(round(w)))
                d.ellipse([b[0] - r, b[1] - r, b[0] + r, b[1] + r], fill=v)

    def raio(self, g, p0, p1, w=0.13, ramos=6, nivel=7, desl=0.2, fase=None, i0=1.0, i1=0.8, abre=(0.35, 0.95), comp=(0.22, 0.5),
             faixa=None, cmax=99.0):
        """tronco de p0 a p1 com ramos (que têm seus raminhos); fase = fase na origem (None = começo do grupo);
        faixa = (eixo, lo, hi): o caminho fica dentro dela (asa, lateral); cmax = ramo mais comprido (metros)"""
        rng = self.rng
        pts = zigue(p0, p1, rng, nivel, desl)
        if faixa:
            pts = apertar(pts, *faixa)
        s = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
        fs = (g / NGRUPOS + 0.01 if fase is None else fase) + s * VEL_FASE
        n = len(pts) - 1
        sg = 1 if rng.uniform() < 0.5 else -1
        for b in range(ramos):
            i = int((0.06 + 0.74 * (b + rng.uniform(0.15, 0.85)) / ramos) * n)
            d = pts[min(n, i + 4)] - pts[max(0, i - 4)]
            ang = math.atan2(d[1], d[0]) + sg * rng.uniform(*abre)
            sg = -sg
            c = min(cmax, (s[-1] - s[i]) * rng.uniform(*comp) + 0.3)
            q1 = pts[i] + c * np.array([math.cos(ang), math.sin(ang)])
            self.raio(g, pts[i], q1, w * 0.5, ramos=ramos // 3, nivel=max(3, nivel - 2), desl=desl * 1.1, fase=fs[i],
                      i0=i0 * 0.8, i1=i1 * 0.5, abre=abre, comp=comp, cmax=cmax * 0.5)
        self._traco(g, pts, w, w * 0.45, i0, i1, fs)

    def salvar(self, nome, s1=0.1, s2=0.42, sf=0.7):
        """s1/s2: sigma do halo perto e longe, sf: sigma do espalhamento da fase (metros)"""
        kb = self.k / 4
        R = G = B = melhor = None
        for g in sorted(self.mi):
            m = np.asarray(self.mi[g], np.float32) / 255
            f = np.asarray(self.fa[g], np.float32) / 255
            c = reduzir(m, 4)
            cf = reduzir(m * f, 4)
            if R is None:
                R, G, B, melhor = (np.zeros_like(c) for _ in range(4))
            R = np.maximum(R, c)
            h1 = borrar(c, s1 * kb)
            h2 = borrar(c, s2 * kb)
            G = np.maximum(G, 0.55 * h1 / max(1e-6, float(np.percentile(h1, 99.9))) + 0.45 * h2 / max(1e-6, float(np.percentile(h2, 99.9))))
            den = borrar(c, sf * kb)
            num = borrar(cf, sf * kb)
            usa = den > melhor
            B = np.where(usa, num / np.maximum(den, 1e-6), B)
            melhor = np.maximum(melhor, den)
        G = np.clip(G, 0, 1) ** 0.85
        im = np.dstack([np.clip(R, 0, 1), G, np.clip(B, 0, 1)]) * 255
        Image.fromarray(np.round(im).astype(np.uint8), 'RGB').save(OUT + nome)
        print('ok:', OUT + nome)


def tormenta_lado():
    """laterais: um raio correndo pela fuselagem da cabine até o meio (grupo 2), outro do meio até a cauda subindo
    para o leme (grupo 5) e uma descarga caindo do topo do leme (grupo 3)"""
    R = Raios((LW * SS, LH * SS), L, KL, np.random.default_rng(31))
    R.raio(2, (-7.6, 3.0), (4.4, 2.5), w=0.14, ramos=6, abre=(0.5, 1.0), comp=(0.15, 0.3), cmax=3.2,
           faixa=(1, lambda z: 0.9, lambda z: 3.9))
    R.raio(5, (6.0, 2.2), (11.4, 4.7), w=0.12, ramos=3, abre=(0.5, 1.0), comp=(0.2, 0.4), cmax=2.2,
           faixa=(1, lambda z: fus_bot(z) + 0.6, lambda z: 4.1 + max(0.0, z - 9.0) * 0.45))
    R.raio(3, (15.0, 11.3), (12.6, 5.0), w=0.14, ramos=4, abre=(0.4, 0.8), comp=(0.2, 0.4), cmax=2.4,
           faixa=(0, lambda y: 10.1 + (y - 5.0) * 0.62 + 0.35, lambda y: 16.9 - (y - 5.5) * 0.2 - 0.35))
    R.salvar('aviao_tormenta_lado.png')


def tormenta_asa():
    """em cima das asas: um raio de cada lado correndo da raiz até a ponta, com ramos para o bordo de ataque e o de
    fuga (grupos 0 e 1)"""
    R = Raios((AW * SS, AH * SS), A, KA, np.random.default_rng(37))

    def fuga(x):
        return 4.11 - 0.095 * max(0.0, abs(x) - 2.2)

    def ataque(x):
        return -0.45 + 0.005 * max(0.0, abs(x) - 2.2)

    fx = (1, lambda x: ataque(x) + 0.45, lambda x: fuga(x) - 0.45)
    R.raio(0, (-2.5, 1.9), (-19.2, 1.0), w=0.15, ramos=8, abre=(0.6, 1.2), comp=(0.1, 0.25), cmax=2.6, faixa=fx)
    R.raio(1, (2.5, 1.7), (19.2, 1.05), w=0.15, ramos=8, abre=(0.6, 1.2), comp=(0.1, 0.25), cmax=2.6, faixa=fx)
    R.salvar('aviao_tormenta_asa.png')


def tormenta_topo():
    """no dorso: um raio pela espinha da cabine até a cauda (grupo 4)"""
    R = Raios((TW * SS, TH * SS), T, KT, np.random.default_rng(41))
    R.raio(4, (0.15, -7.2), (-0.1, 13.8), w=0.13, ramos=7, desl=0.16, abre=(0.7, 1.2), comp=(0.05, 0.1), cmax=1.3,
           faixa=(0, lambda z: -0.75, lambda z: 0.75))
    R.salvar('aviao_tormenta_topo.png')


def banda(n, f0, f1, beta, seed):
    """ruído que emenda nos quatro lados, só com as frequências entre f0 e f1 (ciclos por pixel), média 0 e desvio 1"""
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    f = np.sqrt(fx ** 2 + fy ** 2)
    w = np.random.default_rng(seed).normal(size=(n, n))
    filt = np.where(f > 0, np.maximum(f, 1.0 / n) ** -beta, 0.0) * np.exp(-(f / f1) ** 2) * (1 - np.exp(-(f / f0) ** 2))
    r = np.fft.ifft2(np.fft.fft2(w) * filt).real
    return (r - r.mean()) / r.std()


def rolar(a, dy, dx):
    return np.roll(np.roll(a, dy, 0), dx, 1)


def tormenta_nuvem():
    """nuvens de tempestade: massas grandes (ruído suave) cheias de rolos (ruído 'billow', |n|, que faz bolotas
    redondas com vincos entre elas); a luz vem de cima (linha maior = mais alto no avião)"""
    n = 512
    massa = banda(n, 1.0 / n, 3.0 / n, 1.0, 1)
    rolo = 0.7 * np.abs(banda(n, 2.0 / n, 6.0 / n, 1.0, 2)) + 0.3 * np.abs(banda(n, 4.8 / n, 14.4 / n, 1.0, 3))
    rolo = (rolo - rolo.mean()) / rolo.std()
    d = massa * 0.9 + rolo * 0.75
    d = np.clip((d + 1.0) / 2.8, 0, 1)
    d = d * d * (3 - 2 * d)
    f = np.sqrt(np.fft.fftfreq(n)[:, None] ** 2 + np.fft.fftfreq(n)[None, :] ** 2)
    # luz: diferença com a densidade um pouco acima (em cima da bolota acende, embaixo fica a sombra), suavizada
    luz = 0.55 * (d - rolar(d, -10, 0)) + 0.45 * (d - rolar(d, -26, 0))
    luz = np.real(np.fft.ifft2(np.fft.fft2(luz) * np.exp(-(f / 0.045) ** 2)))
    luz = np.clip(0.5 + luz / (3.0 * luz.std()), 0, 1)
    det = banda(n, 20.0 / n, 90.0 / n, 0.6, 5)
    det = np.clip(0.5 + det / 5.0, 0, 1)
    im = np.dstack([d, luz, det]) * 255
    Image.fromarray(np.round(im).astype(np.uint8), 'RGB').save(OUT + 'aviao_tormenta_nuvem.png')
    print('ok:', OUT + 'aviao_tormenta_nuvem.png')


JOBS = {'grafite_lado': grafite_lado, 'grafite_asa': grafite_asa, 'tormenta_lado': tormenta_lado, 'tormenta_asa': tormenta_asa,
        'tormenta_topo': tormenta_topo, 'tormenta_nuvem': tormenta_nuvem}


if __name__ == '__main__':
    for nm in (sys.argv[1:] or list(JOBS)):
        JOBS[nm]()
