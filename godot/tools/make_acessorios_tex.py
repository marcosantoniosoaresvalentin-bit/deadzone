#!/usr/bin/env python3
"""Texturas dos acessórios do rosto (óculos e máscaras), desenhadas em código.

    cd godot && python3 tools/make_acessorios_tex.py [nome ...]      (sem nome: gera tudo)

Saída em assets/outfit/acess/ (todas repetem nos dois sentidos; acess.gdshader usa a cada "tex_cm" cm pelo UV2):
  tartaruga.png        acetato casco de tartaruga (armação oval): manchas cor de mel, âmbar e marrom-escuro
  camo_tigre.png       camuflado listrado (máscara de pano): pinceladas compridas verdes, marrons e pretas
  bandana_rubra.png    vermelho com losangos de pontinhos, estrelas de quatro pontas e anéis brancos
  bandana_grafite.png  algodão preto todo pichado com tinta neon e branca
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw

import make_roupas_lote2 as L2

OUT = "assets/outfit/acess/"


def anoise(n, sx, sy, seed):
    """ruído liso periódico com manchas de sx px de largura e sy px de altura (0..1)"""
    rng = np.random.default_rng(seed)
    F = np.fft.fft2(rng.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    r = np.real(np.fft.ifft2(F * np.exp(-((fx * sx) ** 2 + (fy * sy) ** 2) * 4.0)))
    r -= r.min()
    return r / max(r.max(), 1e-9)


def save(nome, rgb):
    Image.fromarray(np.clip(rgb + 0.5, 0, 255).astype(np.uint8), "RGB").save(OUT + nome, optimize=True)
    print("textura", OUT + nome)


def mistura(t, pares, larg=0.015):
    """cor por faixas de t: pares = [(limite, cor)] em ordem; passa de uma cor para a outra em volta de cada limite"""
    col = np.zeros(t.shape + (3,), np.float32) + np.array(pares[0][1], np.float32)
    for lim, c in pares[1:]:
        k = L2.smooth(lim - larg, lim + larg, t)[..., None]
        col = col * (1 - k) + np.array(c, np.float32) * k
    return col


# ---------------------------------------------------------------- armação de tartaruga
def tartaruga():
    """acetato: manchas compridas (o bloco é laminado), a mais escura por cima, pintinhas e veios cor de mel"""
    n = 256
    t = 0.62 * anoise(n, 34, 20, 1) + 0.28 * anoise(n, 13, 8, 2) + 0.1 * anoise(n, 5, 4, 3)
    t = (t - t.min()) / (t.max() - t.min())
    col = mistura(t, [(0.0, (226, 164, 76)), (0.34, (192, 110, 38)), (0.47, (120, 50, 17)), (0.58, (58, 24, 10)),
                      (0.7, (30, 13, 7))], 0.045)
    # pintinhas escuras soltas no claro (pigmento) e o claro um pouco mais vivo onde o acetato é mais fino
    pin = anoise(n, 3, 3, 4)
    col = col * (1.0 - 0.5 * (L2.smooth(0.78, 0.84, pin) * L2.smooth(0.46, 0.36, t)))[..., None]
    col *= (0.94 + 0.1 * anoise(n, 60, 30, 6))[..., None]
    save("tartaruga.png", col)


# ---------------------------------------------------------------- máscara camuflada
def camo_tigre():
    """listras de tigre: pinceladas compridas na horizontal com a borda picotada (pincel seco)"""
    n = 512
    col = np.zeros((n, n, 3), np.float32) + np.array([128, 124, 84], np.float32)
    serra = anoise(n, 4, 2, 9) - 0.5
    for i, (c, th, sx, sy) in enumerate([((104, 76, 44), 0.56, 150, 20), ((64, 86, 46), 0.57, 130, 16),
                                         ((30, 31, 26), 0.63, 110, 11)]):
        f = anoise(n, sx, sy, 20 + i)
        f = L2.warp(f, (anoise(n, 60, 60, 40 + i) - 0.5) * 50, (anoise(n, 80, 30, 50 + i) - 0.5) * 18)
        f = f + serra * 0.09
        m = np.clip((f - th) * 60.0 + 0.5, 0.0, 1.0)[..., None]
        col = col * (1.0 - m) + np.array(c, np.float32) * m
    # tinta desigual e trama do algodão
    col *= (0.92 + 0.14 * L2.fbm(n, 40.0, 61, oct=3))[..., None]
    save("camo_tigre.png", col * L2.weave(n, 7, 0.07)[..., None])


# ---------------------------------------------------------------- bandanas
def bandana_rubra():
    """vermelho: losangos de pontinhos brancos; nos cantos dos losangos estrelas de quatro pontas e, no meio de cada
    um, um anel com ponto (desenho próprio). Desenhado no dobro e reduzido"""
    n = 512
    S = 2
    N = n * S
    cel = 128 * S
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)

    def em_volta(fn, x, y):
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                fn(x + ox, y + oy)

    def ponto(x, y, r):
        d.ellipse([x - r, y - r, x + r, y + r], fill=255)

    def estrela(x, y, r, w):
        pts = []
        for k in range(8):
            a = k * math.pi / 4 - math.pi / 2
            rr = r if k % 2 == 0 else w
            pts.append((x + rr * math.cos(a), y + rr * math.sin(a)))
        d.polygon(pts, fill=255)

    def anel(x, y, r, e):
        d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        d.ellipse([x - r + e, y - r + e, x + r - e, y + r - e], fill=0)
        ponto(x, y, e * 0.9)

    # linhas de pontinhos nas duas diagonais (losangos), sem passar por cima das estrelas e dos anéis
    passo = cel / 8.0
    for i in range(-8, 9):
        for k in range(-1, int(N / passo) + 2):
            s = k * passo
            for x, y in ((i * cel + s, s), (i * cel + s, N - s)):
                fx, fy = (x % cel) / cel, (y % cel) / cel
                perto = min(math.hypot(fx - a, fy - b) for a in (0, 0.5, 1) for b in (0, 0.5, 1)
                            if (a in (0, 1)) == (b in (0, 1)))
                if perto > 0.16:
                    em_volta(lambda X, Y: ponto(X, Y, 3.2 * S), x % N, y % N)
    for gx in range(n // 128):
        for gy in range(n // 128):
            x, y = gx * cel, gy * cel
            em_volta(lambda X, Y: estrela(X, Y, 15 * S, 4.2 * S), x, y)
            em_volta(lambda X, Y: anel(X, Y, 13 * S, 3.6 * S), x + cel / 2, y + cel / 2)
            for ox, oy in ((0.5, 0), (0, 0.5)):        # gotinha no meio de cada lado do losango
                em_volta(lambda X, Y: ponto(X, Y, 5.5 * S), x + cel * ox, y + cel * oy)
    tinta = np.asarray(im.resize((n, n), Image.LANCZOS), np.float32) / 255.0
    base = np.zeros((n, n, 3), np.float32) + np.array([170, 22, 30], np.float32)
    base *= (0.9 + 0.16 * L2.fbm(n, 60.0, 71, oct=3))[..., None]
    branco = np.array([244, 238, 226], np.float32) * (0.9 + 0.1 * L2.fbm(n, 6.0, 72, oct=2))[..., None]
    col = base * (1 - tinta[..., None]) + branco * tinta[..., None]
    save("bandana_rubra.png", col * L2.weave(n, 8, 0.07)[..., None])


def bandana_grafite():
    n = 1024
    base = np.zeros((n, n, 3), np.float32) + np.array([24, 24, 28], np.float32)
    base *= (0.9 + 0.2 * L2.fbm(n, 70.0, 81, oct=3))[..., None]
    bg = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    im = L2.wall_of_tags(n, (0, 0, 0, 0), 314, (240, 240, 236),
                         [(255, 64, 170), (80, 240, 120), (60, 190, 255), (255, 214, 40), (255, 120, 40)],
                         words=7, tags=6, splats=7, bubbles=3, doodles=6, scale=1.9)
    bg.alpha_composite(im)
    col = np.asarray(bg.convert("RGB"), np.float32)
    save("bandana_grafite.png", col * L2.weave(n, 9, 0.07)[..., None])


TODAS = {"tartaruga": tartaruga, "camo_tigre": camo_tigre, "bandana_rubra": bandana_rubra,
         "bandana_grafite": bandana_grafite}

if __name__ == "__main__":
    import os
    os.makedirs(OUT, exist_ok=True)
    for nome in (sys.argv[1:] or list(TODAS)):
        TODAS[nome]()
