"""Skin FÊNIX INFERNAL do escudo de campo (roda no computador, não vai no jogo).

Gera em res://assets/shield/:
  fenix_frente.png      mural das 5 placas (1280 x 512) visto por quem está NA FRENTE (o inimigo): pedra vulcânica
                        preta rachada, asas de fogo abertas de ponta a ponta, rubi lapidado com moldura de ouro no
                        meio, chamas, brasas e acabamento dourado
  fenix_frente_luz.png  o que brilha (rachaduras de magma, fogo das asas, rubi, brasas): o jogo pulsa e faz o fogo
                        correr por dentro das rachaduras
  fenix_costas.png      lado de dentro: só a pedra escura com borda dourada, sem desenho
  fenix_costas_luz.png  rachaduras fracas do lado de dentro
uso: python3 tools/make_shield_phoenix.py
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "shield")
PW, H = 256, 512
N = 5
W = PW * N
GOLD = (236, 176, 52)
GOLD_D = (120, 74, 14)
WIN = (PW * 2 + int((0.5 - 0.15 / 0.9) * PW), int((1 - 1.8 / 1.9) * H), PW * 2 + int((0.5 + 0.15 / 0.9) * PW), int((1 - 1.35 / 1.9) * H))
rng = random.Random(5)


def cracks(w, h, n, seed):
    """rachaduras: bordas de Voronoi (0 longe, 1 em cima da rachadura)"""
    r = np.random.default_rng(seed)
    pts = r.uniform([0, 0], [w, h], (n, 2))
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d1 = np.full((h, w), 1e9, np.float32)
    d2 = np.full((h, w), 1e9, np.float32)
    for px, py in pts:
        d = np.hypot(xx - px, (yy - py) * 1.1)
        m = d < d1
        d2 = np.where(m, d1, np.minimum(d2, d))
        d1 = np.where(m, d, d1)
    e = d2 - d1
    return np.clip(1.0 - e / 5.0, 0, 1) ** 1.6, np.clip(1.0 - e / 16.0, 0, 1)


def stone(w, h, seed):
    """pedra vulcânica: preto com veios cinza-azulados"""
    r = np.random.default_rng(seed)
    base = np.zeros((h, w), np.float32)
    for s, a in [(64, 0.5), (24, 0.3), (8, 0.2)]:
        small = r.random((h // s + 2, w // s + 2)).astype(np.float32)
        im = Image.fromarray((small * 255).astype(np.uint8)).resize((w + s, h + s), Image.BICUBIC).crop((0, 0, w, h))
        base += np.asarray(im, np.float32) / 255.0 * a
    base += r.normal(0, 0.04, (h, w))
    v = 14 + base * 30
    rgb = np.stack([v * 1.0, v * 0.92, v * 1.05], -1)
    return rgb


def feather(d, base, ang, length, width, fill_top, fill_base, outline):
    """pena: folha comprida da base até a ponta, com o meio claro"""
    ca, sa = math.cos(ang), math.sin(ang)
    nx, ny = -sa, ca
    pts_l, pts_r = [], []
    steps = 14
    for i in range(steps + 1):
        t = i / steps
        wv = width * math.sin(math.pi * min(1.0, t * 1.15)) * (1 - t * 0.35)
        cx, cy = base[0] + ca * length * t, base[1] + sa * length * t
        pts_l.append((cx + nx * wv, cy + ny * wv))
        pts_r.append((cx - nx * wv, cy - ny * wv))
    poly = pts_l + pts_r[::-1]
    d.polygon(poly, fill=fill_base, outline=outline, width=3)
    # miolo claro (vai clareando para a ponta)
    inner = []
    for i in range(steps + 1):
        t = i / steps
        wv = width * 0.45 * math.sin(math.pi * min(1.0, t * 1.15)) * (1 - t * 0.35)
        cx, cy = base[0] + ca * length * (0.15 + t * 0.85), base[1] + sa * length * (0.15 + t * 0.85)
        inner.append((cx + nx * wv, cy + ny * wv, cx - nx * wv, cy - ny * wv))
    d.polygon([(a, b) for a, b, _, _ in inner] + [(c, e) for _, _, c, e in inner[::-1]], fill=fill_top)
    # haste dourada
    d.line([base, (base[0] + ca * length * 0.92, base[1] + sa * length * 0.92)], fill=outline, width=2)


def wings(img, glow, cx, cy):
    """asas abertas: o braço da asa sobe para fora e as penas pendem dele em 3 camadas
    (as compridas por baixo, as curtas e claras por cima)"""
    d = ImageDraw.Draw(img, "RGBA")
    g = ImageDraw.Draw(glow)
    layers = [  # (penas, t inicial, comprimento base, extra na ponta, largura, cor ponta, cor base, brilho)
        (16, 0.25, 150, 300, 30, (255, 110, 16, 255), (120, 12, 6, 255), 120),
        (14, 0.08, 110, 170, 32, (255, 165, 40, 255), (175, 28, 8, 255), 170),
        (12, 0.0, 60, 80, 30, (255, 228, 120, 255), (215, 70, 12, 255), 235),
    ]
    for side in (-1, 1):
        for n, t0, L0, L1, wd, ct, cb, gl in layers:
            for i in range(n):
                t = t0 + (1.0 - t0) * i / (n - 1)
                ax = cx + side * (46 + 520 * t)
                ay = cy - 8 - 225 * (t ** 0.85)
                ang = math.radians(78 - 95 * t)          # perto do corpo aponta para baixo; na ponta, para fora
                if side < 0:
                    ang = math.pi - ang
                ll = (L0 + L1 * t) * rng.uniform(0.94, 1.06)
                feather(d, (ax, ay), ang, ll, wd, ct, cb, GOLD + (255,))
                feather(g, (ax, ay), ang, ll, wd, gl, int(gl * 0.45), int(gl * 0.6))
        # o braço da asa: faixa dourada
        arm = [(cx + side * (46 + 520 * t), cy - 8 - 225 * (t ** 0.85)) for t in [k / 20 for k in range(21)]]
        d.line(arm, fill=GOLD + (255,), width=9, joint="curve")
        d.line(arm, fill=(255, 230, 150, 255), width=3, joint="curve")
        g.line(arm, fill=200, width=6)


def flame(d, g, cx, by, w, h, col, glow_v):
    """chama: línguas pontudas e curvas (a do meio mais alta)"""
    for k in range(5):
        u = (k - 2) / 2.0
        x0 = cx + u * w * 0.38
        hh = h * (1.0 - 0.32 * abs(u)) * rng.uniform(0.9, 1.05)
        ww = w * 0.34
        lean = u * w * 0.18 + rng.uniform(-6, 6)
        pts = []
        for i in range(13):
            t = i / 12
            pts.append((x0 - ww * (1 - t) ** 1.4 * 0.5 + lean * t * t, by - hh * t))
        for i in range(12, -1, -1):
            t = i / 12
            pts.append((x0 + ww * (1 - t) ** 1.4 * 0.5 + lean * t * t + math.sin(t * 7) * 3, by - hh * t))
        d.polygon(pts, fill=col)
        g.polygon(pts, fill=glow_v)


def ruby(d, g, cx, cy, s):
    # moldura de ouro (losango com pontas) e o rubi lapidado
    frame = [(cx, cy - s * 1.45), (cx + s * 1.15, cy), (cx, cy + s * 1.45), (cx - s * 1.15, cy)]
    d.polygon(frame, fill=GOLD + (255,), outline=(60, 34, 4, 255), width=4)
    for k, c in [(1.28, GOLD_D), (1.18, (255, 216, 120))]:
        d.polygon([(cx, cy - s * k), (cx + s * k * 0.8, cy), (cx, cy + s * k), (cx - s * k * 0.8, cy)], outline=c + (255,), width=3)
    gem = [(cx, cy - s), (cx + s * 0.75, cy), (cx, cy + s), (cx - s * 0.75, cy)]
    d.polygon(gem, fill=(150, 6, 20, 255))
    # facetas
    tops = [(cx, cy - s), (cx + s * 0.75, cy), (cx, cy + s), (cx - s * 0.75, cy)]
    mid = (cx, cy - s * 0.1)
    shades = [(230, 40, 60), (120, 0, 14), (90, 0, 10), (200, 20, 40)]
    for i in range(4):
        d.polygon([tops[i], tops[(i + 1) % 4], mid], fill=shades[i] + (255,))
    d.polygon([(cx - s * 0.25, cy - s * 0.55), (cx, cy - s * 0.8), (cx + s * 0.1, cy - s * 0.45)], fill=(255, 190, 200, 230))
    g.polygon(gem, fill=255)
    g.polygon(frame, outline=110, width=4)


def front():
    rgb = stone(W, H, 3)
    cr, halo = cracks(W, H, 70, 9)
    # magma nas rachaduras (laranja no meio, vermelho na borda)
    mag = np.stack([255 * np.ones_like(cr), 90 + 120 * cr, 20 + 40 * cr], -1)
    rgb = rgb * (1 - halo[..., None] * 0.55) + np.stack([90 * halo, 12 * halo, 4 * halo], -1)
    rgb = rgb * (1 - cr[..., None]) + mag * cr[..., None]
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).convert("RGBA")
    glow = Image.fromarray((np.clip(cr * 0.85 + halo * 0.15, 0, 1) * 255).astype(np.uint8))
    # brilho quente atrás do centro
    hot = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(hot).ellipse((640 - 300, 280 - 190, 640 + 300, 280 + 190), fill=(255, 70, 10, 120))
    img.alpha_composite(hot.filter(ImageFilter.GaussianBlur(90)))
    d = ImageDraw.Draw(img, "RGBA")
    g = ImageDraw.Draw(glow)
    # chamas subindo atrás do rubi
    for k, (w, h, c, gv) in enumerate([(190, 190, (200, 30, 6, 255), 150), (130, 150, (255, 120, 20, 255), 200), (70, 100, (255, 220, 110, 255), 255)]):
        flame(d, g, 640, 345, w, h, c, gv)
    wings(img, glow, 640, 330)
    d = ImageDraw.Draw(img, "RGBA")
    g = ImageDraw.Draw(glow)
    ruby(d, g, 640, 320, 46)
    # brasas subindo
    for _ in range(140):
        x, y = rng.uniform(10, W - 10), rng.uniform(30, H - 70)
        r = rng.choice([1.2, 1.6, 2.2, 3.0])
        c = rng.choice([(255, 200, 80), (255, 130, 30), (255, 240, 170)])
        d.ellipse((x - r, y - r, x + r, y + r), fill=c + (255,))
        g.ellipse((x - r - 1, y - r - 1, x + r + 1, y + r + 1), fill=230)
    # faixa de baixo: ouro com uma linha de magma
    d.rectangle((0, H - 50, W, H - 8), fill=(20, 16, 14, 255))
    d.rectangle((0, H - 50, W, H - 44), fill=GOLD + (255,))
    d.rectangle((0, H - 14, W, H - 8), fill=GOLD + (255,))
    d.rectangle((0, H - 31, W, H - 27), fill=(255, 120, 20, 255))
    g.rectangle((0, H - 31, W, H - 27), fill=255)
    for x in range(20, W, 40):
        d.polygon([(x, H - 38), (x + 8, H - 29), (x, H - 20), (x - 8, H - 29)], fill=GOLD + (255,), outline=GOLD_D + (255,))
    # placas: moldura dourada e rebites
    for i in range(N):
        x0 = i * PW
        d.rectangle((x0 + 1, 1, x0 + PW - 2, H - 2), outline=GOLD + (255,), width=5)
        d.rectangle((x0 + 6, 6, x0 + PW - 7, H - 7), outline=(40, 24, 6, 255), width=2)
        for ry in (16,):
            for rx in range(x0 + 22, x0 + PW - 10, 52):
                d.ellipse((rx - 5, ry - 5, rx + 5, ry + 5), fill=GOLD_D + (255,))
                d.ellipse((rx - 3, ry - 4, rx + 2, ry + 1), fill=(255, 226, 140, 255))
    # janela: moldura dourada
    d.rectangle((WIN[0] - 9, WIN[1] - 9, WIN[2] + 9, WIN[3] + 9), outline=GOLD + (255,), width=7)
    g.rectangle((WIN[0] - 4, WIN[1] - 4, WIN[2] + 4, WIN[3] + 4), outline=120, width=2)
    return img.convert("RGB"), glow.filter(ImageFilter.GaussianBlur(0.8))


def back():
    rgb = stone(PW, H, 4) * 0.9
    cr, halo = cracks(PW, H, 14, 2)
    mag = np.stack([200 * np.ones_like(cr), 50 + 60 * cr, 10 + 10 * cr], -1)
    rgb = rgb * (1 - cr[..., None] * 0.7) + mag * cr[..., None] * 0.7
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).convert("RGBA")
    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle((1, 1, PW - 2, H - 2), outline=GOLD + (255,), width=5)
    d.rectangle((6, 6, PW - 7, H - 7), outline=(40, 24, 6, 255), width=2)
    for rx in range(22, PW - 10, 52):
        for ry in (16, H - 18):
            d.ellipse((rx - 5, ry - 5, rx + 5, ry + 5), fill=GOLD_D + (255,))
            d.ellipse((rx - 3, ry - 4, rx + 2, ry + 1), fill=(255, 226, 140, 255))
    glow = Image.fromarray((cr * 0.45 * 255).astype(np.uint8))
    return img.convert("RGB"), glow


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    f, fg = front()
    b, bg = back()
    f.save(os.path.join(OUT, "fenix_frente.png"), optimize=True)
    fg.save(os.path.join(OUT, "fenix_frente_luz.png"), optimize=True)
    b.save(os.path.join(OUT, "fenix_costas.png"), optimize=True)
    bg.save(os.path.join(OUT, "fenix_costas_luz.png"), optimize=True)
    print("ok")
