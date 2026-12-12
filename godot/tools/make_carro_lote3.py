"""Texturas das skins do carro (buggy) do lote 3 (feitas em código, sem nada baixado):
  carro_fliperama.png   estampa geométrica dos anos 80 que emenda nos quatro lados (1 m de lado no carro): triângulos
                        turquesa com sombra preta, círculos coral, meias-luas amarelas, anéis violeta, zigue-zagues,
                        rabiscos ondulados, grades de bolinhas, quadrados riscados e confete. Fundo transparente: o
                        shader (carro_fliperama.gdshader) pinta o creme por baixo e projeta a estampa de lado, de cima
                        e de frente
uso: python3 tools/make_carro_lote3.py [nomes]"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

GD = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(GD, 'assets/vehicles/skins/')

T = 1024            # lado da textura (emenda nos quatro lados)
SS = 2              # desenha em 2x e reduz (bordas lisas)

PRETO = (16, 14, 20, 255)
TURQUESA = (0, 178, 178, 255)
CORAL = (255, 92, 104, 255)
AMARELO = (255, 204, 26, 255)
VIOLETA = (118, 72, 222, 255)
CORES_CONFETE = [TURQUESA, CORAL, AMARELO, VIOLETA, PRETO]


def emendado(d, fn):
    """desenha a forma e as cópias deslocadas de um lado da textura (para emendar nas bordas)"""
    L = T * SS
    for ox in (-L, 0, L):
        for oy in (-L, 0, L):
            fn(d, ox, oy)


def rot(pts, cx, cy, a):
    c, s = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in pts]


def triangulo(d, cx, cy, lado, a, cor, sombra=True):
    r = lado / math.sqrt(3.0)
    pts = [(cx + r * math.cos(a + k * 2 * math.pi / 3), cy + r * math.sin(a + k * 2 * math.pi / 3)) for k in range(3)]
    def f(dd, ox, oy):
        if sombra:
            dd.polygon([(x + ox + 9 * SS, y + oy + 9 * SS) for x, y in pts], fill=PRETO)
        dd.polygon([(x + ox, y + oy) for x, y in pts], fill=cor)
    emendado(d, f)


def circulo(d, cx, cy, r, cor):
    emendado(d, lambda dd, ox, oy: dd.ellipse([cx - r + ox, cy - r + oy, cx + r + ox, cy + r + oy], fill=cor))


def anel(d, cx, cy, r, w, cor):
    emendado(d, lambda dd, ox, oy: dd.ellipse([cx - r + ox, cy - r + oy, cx + r + ox, cy + r + oy], outline=cor, width=int(w)))


def meia_lua(d, cx, cy, r, a, cor):
    n = 40
    pts = [(cx + r * math.cos(a + math.pi * k / n), cy + r * math.sin(a + math.pi * k / n)) for k in range(n + 1)]
    emendado(d, lambda dd, ox, oy: dd.polygon([(x + ox, y + oy) for x, y in pts], fill=cor))


def traco(d, pts, w, cor):
    """linha grossa com pontas e cantos redondos"""
    def f(dd, ox, oy):
        q = [(x + ox, y + oy) for x, y in pts]
        dd.line(q, fill=cor, width=int(w))
        for x, y in q:
            dd.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=cor)
    emendado(d, f)


def zigue(d, cx, cy, comp, alt, n, a, w, cor):
    pts = []
    for k in range(n + 1):
        x = cx - comp / 2 + comp * k / n
        y = cy + (alt / 2 if k % 2 else -alt / 2)
        pts.append((x, y))
    traco(d, rot(pts, cx, cy, a), w, cor)


def onda(d, cx, cy, comp, amp, ciclos, a, w, cor):
    pts = []
    for k in range(61):
        t = k / 60.0
        pts.append((cx - comp / 2 + comp * t, cy + amp * math.sin(t * ciclos * 2 * math.pi)))
    traco(d, rot(pts, cx, cy, a), w, cor)


def bolinhas(d, cx, cy, nx, ny, esp, r, a, cor):
    for i in range(nx):
        for j in range(ny):
            x, y = cx + (i - (nx - 1) / 2) * esp, cy + (j - (ny - 1) / 2) * esp
            x, y = rot([(x, y)], cx, cy, a)[0]
            circulo(d, x, y, r, cor)


def riscado(d, cx, cy, lado, a, cor_fundo, w):
    """quadrado com listras pretas na diagonal"""
    h = lado / 2
    canto = rot([(cx - h, cy - h), (cx + h, cy - h), (cx + h, cy + h), (cx - h, cy + h)], cx, cy, a)
    emendado(d, lambda dd, ox, oy: dd.polygon([(x + ox, y + oy) for x, y in canto], fill=cor_fundo))
    # listras: diagonais x + y = c dentro do quadrado [-h, h]² (no espaço do quadrado, depois giradas)
    n = 6
    for k in range(1, n):
        c = -lado + 2 * lado * k / n
        pts = []
        for x in (-h, h):
            y = c - x
            if -h <= y <= h:
                pts.append((x, y))
        for y in (-h, h):
            x = c - y
            if -h <= x <= h:
                pts.append((x, y))
        pts = sorted(set(pts))
        if len(pts) >= 2:
            seg = [(cx + pts[0][0], cy + pts[0][1]), (cx + pts[-1][0], cy + pts[-1][1])]
            seg = rot(seg, cx, cy, a)
            emendado(d, lambda dd, ox, oy, s=seg: dd.line([(x + ox, y + oy) for x, y in s], fill=PRETO, width=int(w)))


def fliperama():
    L = T * SS
    im = Image.new('RGBA', (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rng = random.Random(1987)
    s = SS
    # formas grandes num arranjo solto (posições escolhidas à mão em 1024, com giro e tamanho sorteados)
    grandes = [
        ('tri', 150, 170, TURQUESA), ('circ', 470, 120, CORAL), ('lua', 800, 210, AMARELO), ('anel', 640, 400, VIOLETA),
        ('tri', 300, 520, CORAL), ('circ', 880, 560, TURQUESA), ('lua', 120, 760, VIOLETA), ('riscado', 520, 760, AMARELO),
        ('tri', 820, 880, AMARELO), ('anel', 330, 930, TURQUESA), ('circ', 660, 620, AMARELO), ('riscado', 70, 420, TURQUESA),
    ]
    for tipo, x, y, cor in grandes:
        x, y = x * s, y * s
        a = rng.uniform(0, 2 * math.pi)
        if tipo == 'tri':
            triangulo(d, x, y, rng.uniform(150, 190) * s, a, cor)
        elif tipo == 'circ':
            circulo(d, x, y, rng.uniform(52, 70) * s, cor)
        elif tipo == 'lua':
            meia_lua(d, x, y, rng.uniform(66, 82) * s, a, cor)
        elif tipo == 'anel':
            anel(d, x, y, rng.uniform(52, 64) * s, 17 * s, cor)
        elif tipo == 'riscado':
            riscado(d, x, y, rng.uniform(100, 120) * s, a, cor, 7 * s)
    # traços por cima: zigue-zagues, rabiscos ondulados e grades de bolinhas
    tracos = [('zig', 640, 200, PRETO), ('onda', 230, 340, PRETO), ('bol', 470, 330, PRETO), ('zig', 120, 600, CORAL),
              ('onda', 760, 740, VIOLETA), ('bol', 900, 380, PRETO), ('onda', 470, 470, PRETO), ('zig', 560, 960, PRETO),
              ('bol', 220, 70, PRETO), ('onda', 960, 960, CORAL), ('bol', 700, 820, PRETO), ('zig', 900, 60, TURQUESA)]
    for tipo, x, y, cor in tracos:
        x, y = x * s, y * s
        a = rng.uniform(-0.6, 0.6) + (math.pi / 2 if rng.random() < 0.35 else 0.0)
        if tipo == 'zig':
            zigue(d, x, y, rng.uniform(170, 210) * s, 38 * s, 6, a, 13 * s, cor)
        elif tipo == 'onda':
            onda(d, x, y, rng.uniform(190, 230) * s, 18 * s, 2.0, a, 11 * s, cor)
        elif tipo == 'bol':
            bolinhas(d, x, y, 4, 3, 27 * s, 6.5 * s, a, cor)
    # confete: tracinhos soltos nos vãos (longe das formas grandes)
    usados = [(x, y) for _, x, y, _ in grandes] + [(x, y) for _, x, y, _ in tracos]
    n = 0
    tent = 0
    while n < 46 and tent < 4000:
        tent += 1
        x, y = rng.uniform(0, T), rng.uniform(0, T)
        def dist(p):
            dx = abs(p[0] - x)
            dy = abs(p[1] - y)
            dx, dy = min(dx, T - dx), min(dy, T - dy)
            return math.hypot(dx, dy)
        if min(dist(p) for p in usados) < 78:
            continue
        usados.append((x, y))
        a = rng.uniform(0, math.pi)
        cor = rng.choice(CORES_CONFETE)
        if rng.random() < 0.7:
            c = 16 * s
            traco(d, rot([(x * s - c, y * s), (x * s + c, y * s)], x * s, y * s, a), 10 * s, cor)
        else:
            triangulo(d, x * s, y * s, 34 * s, a, cor, sombra=False)
        n += 1
    im = im.resize((T, T), Image.LANCZOS)
    im.save(OUT + 'carro_fliperama.png', optimize=True)
    print('carro_fliperama.png', im.size)


ALL = {'fliperama': fliperama}

if __name__ == '__main__':
    for nm in (sys.argv[1:] or list(ALL)):
        ALL[nm]()
