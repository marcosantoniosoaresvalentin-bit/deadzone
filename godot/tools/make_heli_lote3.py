"""Texturas das skins do helicóptero do lote 3 (feitas em código, sem nada baixado):
  heli_pop_lado.png   arte da lateral do Pop Art (estilo história em quadrinhos, sem letras): explosão grande de
                      quadrinho atrás das janelas (branca, vermelha e amarela com contorno preto grosso), traços de
                      impacto em volta, estrelinhas, explosão pequena na deriva e as linhas de velocidade no cone de
                      cauda. Projetada de lado pelo shader (heli_pop_art.gdshader), igual nos dois lados (o bico fica
                      sempre à esquerda da imagem)
uso: python3 tools/make_heli_lote3.py [nomes]"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

GD = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(GD, 'assets/vehicles/skins/')

# projeção de lado: z 6,83 (bico) na borda esquerda, 150 px/m; y 0 na borda de baixo (2048 x 640)
W, H = 2048, 640
K = 150.0
Z0 = 6.83
SS = 2                  # desenha em 2x e reduz (bordas lisas)

PRETO = (12, 10, 14)
BRANCO = (250, 248, 240)
AMARELO = (255, 220, 30)
VERMELHO = (236, 28, 84)
CIANO = (0, 168, 234)


def px(z, y):
    return ((Z0 - z) * K * SS, (H / K - y) * K * SS)


def estrela(cx, cy, r_ext, r_int, n, rng, giro=0.0, var=0.18):
    """explosão de quadrinho: pontas irregulares (comprimento e ângulo variando um pouco)"""
    pts = []
    for i in range(2 * n):
        a = giro + math.pi * i / n + rng.uniform(-0.12, 0.12) * math.pi / n
        if i % 2 == 0:
            r = r_ext * (1.0 + rng.uniform(-var, var))
        else:
            r = r_int * (1.0 + rng.uniform(-var * 0.5, var * 0.5))
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r * 0.92))
    return pts


def poligono(d, pts, cor, contorno, larg):
    zz = [px(z, y) for z, y in pts]
    d.polygon(zz, fill=cor)
    d.line(zz + [zz[0]], fill=contorno, width=int(larg * K * SS), joint='curve')


def faisca(d, cz, cy, r, cor):
    """estrelinha de 4 pontas (brilho de quadrinho) com contorno"""
    pts = []
    for i in range(8):
        a = math.pi * i / 4
        rr = r if i % 2 == 0 else r * 0.28
        pts.append((cz + math.cos(a) * rr, cy + math.sin(a) * rr))
    poligono(d, pts, cor, PRETO, 0.022)


def pop_lado():
    rng = np.random.default_rng(31)
    im = Image.new('RGBA', (W * SS, H * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # explosão grande atrás das janelas (painel liso da cabine)
    cz, cy = 0.62, 1.68
    # traços de impacto em volta (cunhas pretas finas apontando para o centro)
    for i in range(34):
        a = i / 34 * 2 * math.pi + rng.uniform(-0.05, 0.05)
        r0 = 1.06 + rng.uniform(0.0, 0.12)
        r1 = r0 + rng.uniform(0.22, 0.5)
        w = rng.uniform(0.012, 0.03)
        ca, sa = math.cos(a), math.sin(a)
        pts = [(cz + ca * r0, cy + sa * r0 * 0.92), (cz + ca * r1 - sa * w, cy + (sa * r1 + ca * w) * 0.92),
               (cz + ca * r1 + sa * w, cy + (sa * r1 - ca * w) * 0.92)]
        d.polygon([px(*p) for p in pts], fill=PRETO)
    poligono(d, estrela(cz, cy, 1.02, 0.66, 13, rng, 0.1), BRANCO, PRETO, 0.05)
    poligono(d, estrela(cz, cy, 0.7, 0.44, 11, rng, 0.35), VERMELHO, PRETO, 0.042)
    poligono(d, estrela(cz, cy, 0.42, 0.24, 9, rng, 0.2, 0.12), AMARELO, PRETO, 0.036)
    faisca(d, cz, cy, 0.17, BRANCO)
    # estrelinhas em volta
    for z, y, r in ((1.75, 2.32, 0.13), (-0.55, 2.38, 0.1), (1.9, 1.0, 0.09), (-0.6, 1.02, 0.12)):
        faisca(d, z, y, r, BRANCO)
    # explosão pequena na deriva
    poligono(d, estrela(-5.98, 3.42, 0.42, 0.27, 9, rng, 0.0), BRANCO, PRETO, 0.034)
    poligono(d, estrela(-5.98, 3.42, 0.24, 0.15, 7, rng, 0.3, 0.1), CIANO, PRETO, 0.028)
    # linhas de velocidade no cone de cauda (traços pretos afinando nas pontas)
    for i in range(16):
        y = 1.32 + i * 0.058 + rng.uniform(-0.012, 0.012)
        z1 = -1.25 - rng.uniform(0.0, 1.1)
        comp = rng.uniform(0.9, 2.6)
        z2 = max(z1 - comp, -4.65)
        e = rng.uniform(0.012, 0.022)
        n = 24
        top, bot = [], []
        for k in range(n + 1):
            f = k / n
            z = z1 + (z2 - z1) * f
            w = e * math.sin(math.pi * min(1.0, f * 1.25)) ** 0.6
            top.append(px(z, y + w))
            bot.append(px(z, y - w))
        d.polygon(top + bot[::-1], fill=PRETO)
    im = im.resize((W, H), Image.LANCZOS)
    im.save(OUT + 'heli_pop_lado.png', optimize=True)


JOBS = {'pop_lado': pop_lado}

if __name__ == '__main__':
    for nome in (sys.argv[1:] or list(JOBS)):
        JOBS[nome]()
        print('ok', nome)
