#!/usr/bin/env python3
"""Lote 3 de roupas: estampas, padrões e tecidos feitos em código.

    cd godot && PYTHONDONTWRITEBYTECODE=1 python3 tools/make_roupas_lote3.py [nome ...]      (sem nome: gera tudo)

Conjunto Oficina (macacão azul de mecânico), conjunto Arte de Rua (jeans grafitado), camisetas Marinheiro e Tigre
Bordado, calças Cargo Chumbo e Camuflada Ártica. Mesmo formato de tools/make_roupas_lote2.py (usa as ferramentas dele):
  <nome>_estampa.png  2048 x 1024, frente à esquerda e costas à direita, alfa = tinta (camiseta.gdshader "estampa")
  tecido_<nome>.png   repete nos dois sentidos (camiseta.gdshader "padrao" e calca.gdshader "camo")
As medidas dos desenhos são em cm do corpo (scripts/outfit.gd): x de quem olha (frente e costas) e z = altura.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_roupas_lote2 as L2                      # noqa: E402
from make_roupas_lote2 import (P, K, arr, img, grow, fill, over, shape, gblur, fbm, pnoise, warp, weave,  # noqa: E402
                               save_tile, splat, drip, bubble_word, camo, denim, smooth, save_print)


# ---------------------------------------------------------------- painel em cm
class Pn:
    """painel da estampa (frente ou costas, P x P) que cobre S cm a partir do topo zt; x em cm de quem olha"""

    def __init__(self, S, zt):
        self.S, self.zt = float(S), float(zt)
        self.im = L2.panel()

    def x(self, xv):
        return (xv / self.S + 0.5) * P

    def y(self, z):
        return (self.zt - z) / self.S * P

    def p(self, xv, z):
        return (self.x(xv), self.y(z))

    def c(self, cm):
        return cm / self.S * P

    def pts(self, L):
        return [self.p(a, b) for a, b in L]

    def mask(self):
        return Image.new("L", (P, P), 0)


def catmull(pts, n=10, closed=False):
    """curva lisa passando pelos pontos"""
    pts = [np.array(p, float) for p in pts]
    if closed:
        ext = [pts[-1]] + pts + [pts[0], pts[1]]
    else:
        ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    if not closed:
        out.append(pts[-1])
    return [tuple(p) for p in out]


def taper(pts, w0, w1, n=10, cap=True):
    """faixa que afina de w0 até w1 ao longo da curva (listra de tigre, chama): polígono"""
    c = np.array(catmull(pts, n))
    d = np.gradient(c, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    nr = np.stack([-d[:, 1], d[:, 0]], 1)
    t = np.linspace(0, 1, len(c))[:, None]
    w = (w0 * (1 - t) + w1 * t) * 0.5
    if cap:
        w = w * np.sqrt(np.clip(np.minimum(t * 6.0, 1.0), 0.15, 1.0))
    L = c + nr * w
    R = c - nr * w
    return [tuple(p) for p in np.vstack([L, R[::-1]])]


def stitches(d, pts, color, w, dash, gap):
    """pesponto: traços ao longo da linha (px)"""
    pts = np.array(pts, float)
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    tot = seg.sum()
    s = 0.0
    on = True
    while s < tot:
        e = min(tot, s + (dash if on else gap))
        if on:
            a = _at(pts, seg, s)
            b = _at(pts, seg, e)
            d.line([a, b], fill=color, width=max(1, int(round(w))))
        s = e
        on = not on


def _at(pts, seg, s):
    i = 0
    while i < len(seg) - 1 and s > seg[i]:
        s -= seg[i]
        i += 1
    t = 0.0 if seg[i] <= 0 else min(1.0, s / seg[i])
    return tuple(pts[i] + (pts[i + 1] - pts[i]) * t)


def rrect(d, box, r, **kw):
    if len(box) == 2:
        box = [box[0][0], box[0][1], box[1][0], box[1][1]]
    d.rounded_rectangle([min(box[0], box[2]), min(box[1], box[3]), max(box[0], box[2]), max(box[1], box[3])], radius=r, **kw)


def soft_shadow(pn, mask, alpha, blur, dy=0.0):
    """sombra (preto transparente) de uma forma, um pouco para baixo"""
    m = mask.filter(ImageFilter.GaussianBlur(blur))
    sh = Image.new("RGBA", (P, P), (0, 0, 0, 0))
    sh.putalpha(m.point(lambda v: int(v * alpha)))
    over(pn.im, sh, (0, int(dy)))


def metal_disc(pn, cx, cz, r, base=(196, 128, 72), dark=(96, 56, 30)):
    """botão / rebite de metal: disco com brilho em cima, borda escura e furinho no meio"""
    d = ImageDraw.Draw(pn.im)
    x, y = pn.p(cx, cz)
    R = pn.c(r)
    d.ellipse([x - R * 1.08, y - R * 1.0, x + R * 1.08, y + R * 1.16], fill=dark + (230,))
    n = 24
    for i in range(n):
        t = i / (n - 1)
        rr = R * (1.0 - 0.75 * t)
        c = tuple(int(base[k] * (0.78 + 0.5 * t)) for k in range(3))
        d.ellipse([x - rr - R * 0.1 * t, y - rr - R * 0.2 * t, x + rr - R * 0.1 * t, y + rr - R * 0.2 * t], fill=(min(c[0], 255), min(c[1], 255), min(c[2], 255), 255))
    d.ellipse([x - R * 0.22, y - R * 0.22, x + R * 0.22, y + R * 0.22], fill=dark + (255,))


# ---------------------------------------------------------------- conjunto Oficina (comum): macacão azul de mecânico
AZUL_OF = (40, 62, 108)


def tecido_oficina():
    """sarja azul de macacão com graxa: manchas escuras de óleo, dedos limpos no pano e gotas"""
    n = 1024
    col = np.zeros((n, n, 3), np.float32) + np.array(AZUL_OF, np.float32)
    col *= (0.92 + 0.12 * fbm(n, 70.0, 301, 3))[..., None]
    # desbotado de lavagem (mais claro em manchas grandes)
    wash = fbm(n, 160.0, 309, 3)
    col = col + (np.array([84, 104, 142], np.float32) - col) * (0.35 * smooth(0.55, 0.85, wash))[..., None]
    # graxa: poucas manchas grandes e borradas (centro mais escuro, borda que some)
    g = fbm(n, 110.0, 303, 4)
    g = warp(g, (fbm(n, 60.0, 304) - 0.5) * 80, (fbm(n, 60.0, 305) - 0.5) * 80)
    m = smooth(0.7, 0.8, g) * 0.8 + smooth(0.8, 0.86, g) * 0.2
    # dedos e pano: riscos curtos e largos que escorregam (desenhados em volta das 9 cópias: emenda)
    rnd = random.Random(306)
    st = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(st)
    for _ in range(9):                        # dedos limpos no pano: borrões compridos e macios
        x, y = rnd.uniform(0, n), rnd.uniform(0, n)
        a = rnd.uniform(0, math.tau)
        for j in range(rnd.randint(2, 4)):
            ox = math.cos(a + 1.57) * (j - 1.5) * 11 + rnd.uniform(-3, 3)
            oy = math.sin(a + 1.57) * (j - 1.5) * 11 + rnd.uniform(-3, 3)
            L = rnd.uniform(18, 46)
            for t in np.linspace(0, 1, 12):
                cx = x + ox + math.cos(a) * L * t
                cy = y + oy + math.sin(a) * L * t
                r = 5.0 * (1.0 - 0.6 * t)
                for dx in (-n, 0, n):
                    for dy in (-n, 0, n):
                        d.ellipse([cx - r + dx, cy - r + dy, cx + r + dx, cy + r + dy], fill=int(150 * (1.0 - 0.7 * t)))
    for _ in range(26):                       # gotas de óleo
        x, y = rnd.uniform(0, n), rnd.uniform(0, n)
        r = rnd.uniform(2.5, 7)
        for dx in (-n, 0, n):
            for dy in (-n, 0, n):
                d.ellipse([x - r + dx, y - r * 0.85 + dy, x + r + dx, y + r * 0.85 + dy], fill=230)
    st = arr(st.filter(ImageFilter.GaussianBlur(4.5)))
    m = np.clip(m * 0.7 + st * 0.6, 0.0, 1.0)
    grease = np.array([20, 22, 26], np.float32)
    col = col * (1.0 - 0.62 * m[..., None]) + grease * 0.62 * m[..., None]
    col *= weave(n, 302, 0.08)[..., None]
    save_tile("tecido_oficina.png", col)


def print_oficina():
    """frente: zíper do macacão com a carcela, bolso do peito com lapela e caneta, emblema bordado da oficina
    (chave inglesa cruzando a engrenagem); costas: pala com pesponto e a engrenagem grande em silk gasto"""
    fr = Pn(60, 152)                            # fr = (0, 152, 60)
    d = ImageDraw.Draw(fr.im)
    fio = (150, 168, 200, 255)                  # linha da costura (azul-claro)
    esc = (14, 22, 40)
    # carcela do zíper: faixa mais escura, costura dupla dos dois lados, dentes e o cursor em cima
    top = 146.2
    m = fr.mask()
    ImageDraw.Draw(m).rectangle([fr.x(-1.9), fr.y(top), fr.x(1.9), fr.y(95.8)], fill=255)
    over(fr.im, fill(m.point(lambda v: v * 70 // 255), esc))
    for s in (-1, 1):
        for o in (1.55, 2.05):
            stitches(d, [fr.p(s * o, top - 0.3), fr.p(s * o, 96.2)], fio, fr.c(0.13), fr.c(0.42), fr.c(0.22))
        d.line([fr.p(s * 1.9, top), fr.p(s * 1.9, 95.8)], fill=(12, 18, 32, 200), width=int(fr.c(0.12)))
    d.rectangle([fr.x(-0.32), fr.y(top), fr.x(0.32), fr.y(96.0)], fill=(70, 74, 82, 255))
    for z in np.arange(top - 0.2, 96.2, -0.28):
        d.rectangle([fr.x(-0.28), fr.y(z), fr.x(0.28), fr.y(z - 0.12)], fill=(160, 164, 170, 255))
    rrect(d, fr.pts([(-0.75, 145.4), (0.75, 141.4)]), fr.c(0.35), fill=(110, 114, 122, 255))
    rrect(d, fr.pts([(-0.55, 145.1), (0.55, 141.8)]), fr.c(0.3), fill=(188, 192, 198, 255))
    d.ellipse([fr.x(-0.3), fr.y(142.8), fr.x(0.3), fr.y(142.2)], fill=(80, 84, 92, 255))
    # bolso do peito (lado esquerdo do personagem = direita de quem olha)
    x0, x1, zt, zb = 4.6, 15.4, 136.0, 121.5
    sh = fr.mask()
    ImageDraw.Draw(sh).rectangle([fr.x(x0), fr.y(zt), fr.x(x1), fr.y(zb)], fill=255)
    soft_shadow(fr, sh, 0.12, fr.c(0.25), fr.c(0.12))
    d.rectangle([fr.x(x0), fr.y(zt), fr.x(x1), fr.y(zb)], outline=(16, 24, 44, 180), width=int(fr.c(0.12)))
    for o in (0.35, 0.8):
        stitches(d, fr.pts([(x0 + o, zt - 4.6), (x0 + o, zb + o), (x1 - o, zb + o), (x1 - o, zt - 4.6)]), fio, fr.c(0.12), fr.c(0.4), fr.c(0.2))
    # caneta presa no bolso (antes da lapela: a lapela passa por cima)
    rrect(d, fr.pts([(12.1, 138.8), (13.3, 132.0)]), fr.c(0.5), fill=(200, 40, 36, 255))
    rrect(d, fr.pts([(12.35, 138.6), (12.75, 133.0)]), fr.c(0.2), fill=(240, 120, 110, 255))
    d.rectangle([fr.x(12.55), fr.y(138.2), fr.x(12.85), fr.y(132.5)], fill=(196, 200, 206, 255))
    # lapela com pressão
    lap = fr.mask()
    rrect(ImageDraw.Draw(lap), fr.pts([(x0 - 0.3, zt + 0.2), (x1 + 0.3, zt - 4.4)]), fr.c(0.6), fill=255)
    soft_shadow(fr, lap, 0.5, fr.c(0.35), fr.c(0.3))
    over(fr.im, fill(lap, (36, 56, 98)))
    rrect(d, fr.pts([(x0 - 0.3, zt + 0.2), (x1 + 0.3, zt - 4.4)]), fr.c(0.6), outline=(14, 22, 40, 200), width=int(fr.c(0.12)))
    stitches(d, fr.pts([(x0 + 0.15, zt - 3.9), (x1 - 0.15, zt - 3.9)]), fio, fr.c(0.12), fr.c(0.4), fr.c(0.2))
    metal_disc(fr, (x0 + x1) / 2, zt - 2.3, 0.62, base=(188, 190, 196), dark=(70, 72, 78))
    # emblema bordado (oval branco, borda vermelha, chave inglesa cruzando a engrenagem)
    ex, ez = -10.2, 131.0
    emb = Image.new("RGBA", (int(fr.c(10.5)), int(fr.c(7.4))), (0, 0, 0, 0))
    _emblema(emb)
    over(fr.im, emb, (int(fr.x(ex) - emb.width / 2), int(fr.y(ez) - emb.height / 2)))
    # costas: pala com costura dupla e a engrenagem grande
    bk = Pn(54, 152)
    d = ImageDraw.Draw(bk.im)
    pala = [(x, 140.0 - 0.004 * x * x) for x in np.linspace(-27, 27, 60)]
    d.line(bk.pts(pala), fill=(14, 22, 40, 170), width=int(bk.c(0.14)))
    for o in (0.45, 0.95):
        stitches(d, bk.pts([(x, z - o) for x, z in pala]), fio, bk.c(0.13), bk.c(0.42), bk.c(0.22))
    g = Image.new("RGBA", (int(bk.c(25)), int(bk.c(25))), (0, 0, 0, 0))
    _engrenagem(g, (226, 228, 222))
    g = L2.worn(g, 311, 0.06)
    over(bk.im, g, (int(bk.x(0) - g.width / 2), int(bk.y(124.5) - g.height / 2)))
    return fr.im, bk.im


def _wrench(d, cx, cy, ang, L, w, color):
    """chave inglesa de boca aberta nas duas pontas (cabo reto)"""
    ca, sa = math.cos(ang), math.sin(ang)

    def R(px, py):
        return (cx + px * ca - py * sa, cy + px * sa + py * ca)

    d.polygon([R(-L * 0.36, -w * 0.5), R(L * 0.36, -w * 0.5), R(L * 0.36, w * 0.5), R(-L * 0.36, w * 0.5)], fill=color)
    for s in (-1, 1):
        hx = s * L * 0.42
        pts = []
        for t in np.linspace(0, math.tau, 40, endpoint=False):
            pts.append(R(hx + math.cos(t) * w * 1.25, math.sin(t) * w * 1.25))
        d.polygon(pts, fill=color)
        # boca aberta (recorte para fora)
        d.polygon([R(hx + s * w * 0.2, -w * 0.48), R(hx + s * w * 1.6, -w * 0.62), R(hx + s * w * 1.6, w * 0.62), R(hx + s * w * 0.2, w * 0.48)], fill=0 if isinstance(color, int) else (0, 0, 0, 0))


def _engrenagem(im, color, dentes=12, furo=0.34):
    """engrenagem com a chave inglesa por cima (silk): desenha no meio de im"""
    W = im.width
    S2 = W * 2
    m = Image.new("L", (S2, S2), 0)
    d = ImageDraw.Draw(m)
    c = S2 / 2
    R1, R2 = S2 * 0.47, S2 * 0.38
    pts = []
    for i in range(dentes * 4):
        a = i / (dentes * 4) * math.tau
        r = R1 if (i % 4) in (1, 2) else R2
        pts.append((c + math.cos(a) * r, c + math.sin(a) * r))
    d.polygon(pts, fill=255)
    d.ellipse([c - S2 * furo, c - S2 * furo, c + S2 * furo, c + S2 * furo], fill=0)
    d.ellipse([c - S2 * 0.27, c - S2 * 0.27, c + S2 * 0.27, c + S2 * 0.27], fill=255)
    d.ellipse([c - S2 * 0.21, c - S2 * 0.21, c + S2 * 0.21, c + S2 * 0.21], fill=0)
    # chave inglesa atravessando (com contorno vazado em volta)
    k = Image.new("L", (S2, S2), 0)
    _wrench(ImageDraw.Draw(k), c, c, -0.7, S2 * 0.95, S2 * 0.085, 255)
    gap = grow(k, int(S2 * 0.025))
    m = Image.fromarray(np.maximum(np.asarray(m) * (1 - np.asarray(gap) / 255.0), np.asarray(k)).astype(np.uint8), "L")
    m = m.resize((W, W), Image.LANCZOS)
    over(im, fill(m, color))


def _emblema(im):
    """emblema bordado oval: fundo branco, borda vermelha, engrenagem azul e chave inglesa"""
    w, h = im.size
    S2 = 2
    big = Image.new("RGBA", (w * S2, h * S2), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    W, H = big.size
    d.ellipse([0, 0, W - 1, H - 1], fill=(170, 22, 28, 255))
    b = int(min(W, H) * 0.09)
    d.ellipse([b, b, W - 1 - b, H - 1 - b], fill=(238, 236, 228, 255))
    g = Image.new("RGBA", (int(H * 0.78), int(H * 0.78)), (0, 0, 0, 0))
    _engrenagem(g, (30, 52, 104))
    over(big, g, (int(W / 2 - g.width / 2), int(H / 2 - g.height / 2)))
    # trama do bordado: listrinhas finas na diagonal
    a = np.asarray(big, np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    t = 0.93 + 0.1 * np.sin((xx * 0.8 + yy) * 1.3)
    a[..., :3] *= t[..., None]
    big = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    over(im, big.resize((w, h), Image.LANCZOS))


# ---------------------------------------------------------------- conjunto Arte de Rua (raro): jeans grafitado
SPRAY = [(255, 62, 156), (255, 212, 36), (36, 214, 244), (132, 232, 58), (255, 128, 28), (250, 250, 248), (164, 92, 255)]


def _star(cx, cy, r, ang=0.0, k=0.45, n=5):
    return [(cx + math.cos(ang + i * math.pi / n - math.pi / 2) * (r if i % 2 == 0 else r * k),
             cy + math.sin(ang + i * math.pi / n - math.pi / 2) * (r if i % 2 == 0 else r * k)) for i in range(2 * n)]


def _spray_shape(rnd, kind, s):
    """forma de grafite (máscara L s x s): estrela, raio, coração, coroa, seta, círculo, zigue-zague"""
    m = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(m)
    c = s / 2
    if kind == "estrela":
        d.polygon(_star(c, c, s * 0.46, rnd.uniform(-0.3, 0.3)), fill=255)
    elif kind == "raio":
        d.polygon([(s * 0.58, s * 0.02), (s * 0.18, s * 0.56), (s * 0.46, s * 0.56), (s * 0.34, s * 0.98), (s * 0.84, s * 0.38),
                   (s * 0.54, s * 0.38), (s * 0.7, s * 0.02)], fill=255)
    elif kind == "coracao":
        d.ellipse([s * 0.08, s * 0.14, s * 0.54, s * 0.6], fill=255)
        d.ellipse([s * 0.46, s * 0.14, s * 0.92, s * 0.6], fill=255)
        d.polygon([(s * 0.1, s * 0.44), (s * 0.9, s * 0.44), (s * 0.5, s * 0.92)], fill=255)
    elif kind == "coroa":
        d.polygon([(s * 0.1, s * 0.78), (s * 0.06, s * 0.26), (s * 0.3, s * 0.5), (s * 0.5, s * 0.14), (s * 0.7, s * 0.5),
                   (s * 0.94, s * 0.26), (s * 0.9, s * 0.78)], fill=255)
        for x in (0.06, 0.5, 0.94):
            d.ellipse([s * (x - 0.06), s * 0.08 if x == 0.5 else s * 0.2, s * (x + 0.06), s * 0.2 if x == 0.5 else s * 0.32], fill=255)
    elif kind == "seta":
        d.polygon([(s * 0.04, s * 0.42), (s * 0.6, s * 0.42), (s * 0.6, s * 0.22), (s * 0.96, s * 0.5), (s * 0.6, s * 0.78),
                   (s * 0.6, s * 0.58), (s * 0.04, s * 0.58)], fill=255)
    elif kind == "circulo":
        d.ellipse([s * 0.08, s * 0.08, s * 0.92, s * 0.92], fill=255)
        d.ellipse([s * 0.3, s * 0.3, s * 0.7, s * 0.7], fill=0)
    else:   # zigue-zague
        pts = [(s * (0.05 + 0.15 * i), s * (0.35 if i % 2 == 0 else 0.65)) for i in range(7)]
        d.line(pts, fill=255, width=int(s * 0.12), joint="curve")
    return m.rotate(rnd.uniform(-30, 30), resample=Image.BICUBIC)


def _spray_layer(n, seed, count=16, splats=10, smin=60, smax=150, contorno=4, extrusao=0, nuvens=0, pontos=900):
    """camada de grafite que repete: nuvens grandes de spray, formas com contorno e sombra 3D, névoa de spray em
    volta, respingos e escorridos"""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    for _ in range(nuvens):                   # nuvens de spray (fundo colorido macio, emenda certa nas bordas)
        c = rnd.choice(SPRAY)
        r = rnd.uniform(90, 170)
        x, y = rnd.uniform(0, n), rnd.uniform(0, n)
        parts = [(rnd.uniform(-0.7, 0.7) * r, rnd.uniform(-0.5, 0.5) * r, rnd.uniform(0.35, 0.75) * r) for _ in range(6)]
        m3 = Image.new("L", (3 * n, 3 * n), 0)
        d3 = ImageDraw.Draw(m3)
        for ox in (0, n, 2 * n):
            for oy in (0, n, 2 * n):
                for px, py, pr in parts:
                    d3.ellipse([x + ox + px - pr, y + oy + py - pr * 0.8, x + ox + px + pr, y + oy + py + pr * 0.8], fill=255)
        m3 = m3.filter(ImageFilter.GaussianBlur(34)).crop((n, n, 2 * n, 2 * n)).point(lambda v: int(v * 0.38))
        over(im, fill(m3, c))
    kinds = ["estrela", "raio", "coracao", "coroa", "seta", "circulo", "zigue"]
    items = []
    gx = max(1, int(round(math.sqrt(count * 1.3))))
    gy = max(1, int(math.ceil(count * 1.2 / gx)))
    cel = [(i, j) for i in range(gx) for j in range(gy)]
    rnd.shuffle(cel)
    for i in range(count):
        kind = kinds[i % len(kinds)]
        s = int(rnd.uniform(smin, smax))
        m = _spray_shape(rnd, kind, s)
        c = rnd.choice(SPRAY)
        line = rnd.random() < 0.6
        lc = K if rnd.random() < 0.7 else rnd.choice(SPRAY)
        lay = Image.new("RGBA", (s + 40, s + 40), (0, 0, 0, 0))
        mm = Image.new("L", lay.size, 0)
        mm.paste(m, (20, 20))
        # névoa (spray que passou da borda)
        neb = mm.filter(ImageFilter.GaussianBlur(max(7, s * 0.05))).point(lambda v: int(v * 0.4))
        over(lay, fill(neb, c))
        if extrusao:
            sb = grow(mm, contorno if line else 0).transform(mm.size, Image.AFFINE, (1, 0, -extrusao, 0, 1, -extrusao))
            over(lay, fill(sb, tuple(int(v * 0.3) for v in c)))
        if line:
            over(lay, fill(grow(mm, contorno), lc))
        over(lay, fill(mm, c))
        # brilho de spray (luz em cima, à esquerda)
        hl = mm.filter(ImageFilter.GaussianBlur(2)).transform(mm.size, Image.AFFINE, (1, 0, 5, 0, 1, 6))
        hl = Image.fromarray((np.asarray(mm, np.float32) * (1 - np.asarray(hl, np.float32) / 255.0) * 0.5).astype(np.uint8), "L")
        over(lay, fill(hl, (255, 255, 255)))
        dr = [(rnd.uniform(0.25, 0.75), rnd.uniform(0.3, 1.2) * min(1.0, 110.0 / s)) for _ in range(rnd.randint(0, 2))]
        ci, cj = cel[i % len(cel)]
        items.append((lay, (ci + rnd.uniform(0.15, 0.85)) * n / gx, (cj + rnd.uniform(0.15, 0.85)) * n / gy, c, s, dr))
    for lay, x, y, c, s, dr in items:
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                X, Y = int(x + ox - lay.width / 2), int(y + oy - lay.height / 2)
                over(im, lay, (X, Y))
                d = ImageDraw.Draw(im)
                for fx, L in dr:
                    drip(d, X + 20 + fx * s, Y + 20 + s * 0.72, L * s * 0.6, max(2, s * 0.05), c)
    for i in range(splats):
        c = rnd.choice(SPRAY)
        r = rnd.uniform(10, 22)
        sd = rnd.randint(0, 9999)
        x, y = rnd.uniform(0, n), rnd.uniform(0, n)
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                splat(im, x + ox, y + oy, r, c, sd, drops=10)
    # salpicado fino do spray (pontinhos soltos)
    d = ImageDraw.Draw(im)
    for i in range(pontos):
        c = rnd.choice(SPRAY)
        x, y = rnd.uniform(0, n), rnd.uniform(0, n)
        r = rnd.uniform(0.6, 1.6)
        d.ellipse([x - r, y - r, x + r, y + r], fill=c + (rnd.randint(120, 230),))
    return im


def tecido_arte_rua():
    """jeans índigo médio todo grafitado (o mesmo pano na jaqueta e na calça)"""
    n = 1024
    base = denim(n, (40, 62, 112), (92, 120, 172), 401, 0.55)
    bg = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    bg.alpha_composite(_spray_layer(n, 402, count=10, splats=12, smin=150, smax=270, contorno=6, extrusao=8, nuvens=5, pontos=650))
    col = np.asarray(bg.convert("RGB"), np.float32)
    # a tinta pega a trama do jeans (fica um pouco mais escura nos fios fundos)
    col *= weave(n, 403, 0.05)[..., None]
    save_tile("tecido_arte_rua.png", col)


def print_arte_rua():
    """frente: jaqueta jeans (carcela de botões de cobre, dois bolsos de lapela pontuda, pala e costuras com linha
    laranja); costas: pala pontuda e o grafite grande RUA (letras gordas com escorrido, sombra e estrelas)"""
    fr = Pn(60, 152)
    d = ImageDraw.Draw(fr.im)
    lar = (226, 140, 46, 255)                    # linha laranja de jeans
    esc = (10, 16, 34)
    # carcela: borda da aba que fecha por cima (direita de quem olha) e costura dupla
    d.line([fr.p(1.7, 146.0), fr.p(1.7, 96.0)], fill=esc + (190,), width=int(fr.c(0.16)))
    m = fr.mask()
    ImageDraw.Draw(m).rectangle([fr.x(1.7), fr.y(146.0), fr.x(2.3), fr.y(96.0)], fill=255)
    soft_shadow(fr, m, 0.35, fr.c(0.2))
    for o in (0.9, 1.35):
        stitches(d, [fr.p(1.7 - o, 145.6), fr.p(1.7 - o, 96.4)], lar, fr.c(0.13), fr.c(0.45), fr.c(0.2))
    # pala da frente
    for s in (-1, 1):
        xs = [s * x for x in (2.0, 21.0)]
        d.line([fr.p(xs[0], 138.4), fr.p(xs[1], 139.6)], fill=esc + (170,), width=int(fr.c(0.14)))
        for o in (0.35, 0.8):
            stitches(d, [fr.p(xs[0], 138.4 - o), fr.p(xs[1], 139.6 - o)], lar, fr.c(0.12), fr.c(0.42), fr.c(0.2))
        # costura vertical do bolso até a barra
        for o in (-0.25, 0.25):
            stitches(d, [fr.p(s * (9.0 + o), 124.0), fr.p(s * (9.4 + o), 99.0)], lar, fr.c(0.12), fr.c(0.42), fr.c(0.2))
        d.line([fr.p(s * 9.0, 124.0), fr.p(s * 9.4, 99.0)], fill=esc + (120,), width=int(fr.c(0.1)))
        # bolso com lapela pontuda
        x0, x1 = s * 4.4, s * 13.8
        zt, zb = 137.2, 124.0
        pk = [(x0, zt), (x1, zt), (x1, zb + 1.2), ((x0 + x1) / 2, zb), (x0, zb + 1.2)]
        d.polygon(fr.pts(pk), outline=esc + (150,))
        for o in (0.35, 0.8):
            q = [(x0 + s * o, zt - 4.0), (x0 + s * o, zb + 1.2 + o * 0.4), ((x0 + x1) / 2, zb + o), (x1 - s * o, zb + 1.2 + o * 0.4), (x1 - s * o, zt - 4.0)]
            stitches(d, fr.pts(q), lar, fr.c(0.12), fr.c(0.42), fr.c(0.2))
        lap = fr.mask()
        lp = [(x0 - s * 0.3, zt + 0.3), (x1 + s * 0.3, zt + 0.3), (x1 + s * 0.3, zt - 3.0), ((x0 + x1) / 2, zt - 5.0), (x0 - s * 0.3, zt - 3.0)]
        ImageDraw.Draw(lap).polygon(fr.pts(lp), fill=255)
        soft_shadow(fr, lap, 0.55, fr.c(0.35), fr.c(0.3))
        over(fr.im, fill(lap.point(lambda v: v * 60 // 255), (0, 0, 0)))
        d.polygon(fr.pts(lp), outline=esc + (200,))
        for o in (0.35,):
            q = [(x0 + s * o, zt - 0.1), (x0 + s * o, zt - 2.8), ((x0 + x1) / 2, zt - 4.6), (x1 - s * o, zt - 2.8), (x1 - s * o, zt - 0.1)]
            stitches(d, fr.pts(q), lar, fr.c(0.12), fr.c(0.42), fr.c(0.2))
        metal_disc(fr, (x0 + x1) / 2, zt - 3.6, 0.6)
    # botões da carcela e da barra
    for z in (141.6, 132.2, 122.8, 113.4, 104.0):
        metal_disc(fr, 0.85, z, 0.62)
    # costas: pala pontuda, costuras e o grafite RUA
    bk = Pn(56, 153)
    d = ImageDraw.Draw(bk.im)
    pala = [(-28, 139.0), (0, 133.5), (28, 139.0)]
    d.line(bk.pts(pala), fill=esc + (180,), width=int(bk.c(0.15)))
    for o in (0.4, 0.85):
        stitches(d, bk.pts([(x, z - o) for x, z in pala]), lar, bk.c(0.12), bk.c(0.42), bk.c(0.2))
    for s in (-1, 1):
        for o in (-0.25, 0.25):
            stitches(d, [bk.p(s * (10.5 + o), 133.0 + 0.0), bk.p(s * (11.5 + o), 99.0)], lar, bk.c(0.12), bk.c(0.42), bk.c(0.2))
    piece = Image.new("RGBA", (int(bk.c(36)), int(bk.c(30))), (0, 0, 0, 0))
    _peca_rua(piece)
    over(bk.im, piece, (int(bk.x(0) - piece.width / 2), int(bk.y(118.5) - piece.height / 2)))
    return fr.im, bk.im


def _peca_rua(im):
    """o grafite das costas: nuvem de spray ciano, RUA em letras gordas rosa e amarelo com contorno, sombra roxa,
    escorridos e estrelas brancas"""
    W, H = im.size
    rnd = random.Random(411)
    # nuvem de fundo (spray ciano e roxo bem borrado)
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    for i in range(14):
        x, y = rnd.uniform(W * 0.12, W * 0.88), rnd.uniform(H * 0.22, H * 0.78)
        r = rnd.uniform(W * 0.12, W * 0.2)
        d.ellipse([x - r, y - r * 0.8, x + r, y + r * 0.8], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(W * 0.03))
    over(im, fill(m.point(lambda v: int(v * 0.85)), (30, 196, 236)))
    m2 = m.filter(ImageFilter.GaussianBlur(W * 0.05)).point(lambda v: int(max(0, v - 120) * 1.4))
    over(im, fill(m2, (150, 80, 250)))
    # letras
    w = bubble_word("RUA", H * 0.52, (255, 64, 158), line=K, shadow=(96, 34, 170), shine=True, seed=7, tilt=8.0, depth=0.12,
                    drips=0)
    w = w.crop(w.getchannel("A").getbbox())
    sc = min(W * 0.84 / w.width, H * 0.56 / w.height)
    w = w.resize((int(w.width * sc), int(w.height * sc)), Image.LANCZOS)
    # amarelo na metade de baixo das letras (degradê de spray)
    a = np.asarray(w, np.float32)
    yy = np.linspace(0, 1, a.shape[0])[:, None]
    pink = (np.abs(a[..., 0] - 255) < 40) & (np.abs(a[..., 1] - 64) < 60) & (np.abs(a[..., 2] - 158) < 60)
    t = smooth(0.45, 0.75, yy) * pink
    a[..., 0] = a[..., 0] * (1 - t) + 255 * t
    a[..., 1] = a[..., 1] * (1 - t) + 214 * t
    a[..., 2] = a[..., 2] * (1 - t) + 40 * t
    w = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    over(im, w, (int(W / 2 - w.width / 2), int(H * 0.5 - w.height / 2)))
    d = ImageDraw.Draw(im)
    # escorridos de tinta saindo de baixo das letras (amarelo)
    for fx, L in ((0.24, 0.16), (0.41, 0.09), (0.58, 0.2), (0.74, 0.12)):
        x0 = W * fx
        y0 = H * 0.5 + w.height * 0.4
        ww = W * 0.014
        d.rounded_rectangle([x0 - ww, y0 - ww, x0 + ww, y0 + H * L], radius=ww, fill=(255, 214, 40, 255))
        d.ellipse([x0 - ww * 1.6, y0 + H * L - ww * 1.2, x0 + ww * 1.6, y0 + H * L + ww * 2.0], fill=(255, 214, 40, 255))
    for x, y, r in ((0.1, 0.16, 0.06), (0.9, 0.22, 0.05), (0.84, 0.86, 0.045), (0.16, 0.82, 0.04), (0.5, 0.08, 0.035)):
        st = _star(W * x, H * y, W * r, rnd.uniform(-0.3, 0.3), 0.4)
        d.polygon(st, fill=K + (255,))
        st2 = _star(W * x, H * y, W * r * 0.72, 0.0, 0.4)
        d.polygon(_star(W * x, H * y, W * r * 0.7, 0.0, 0.4), fill=(250, 250, 248, 255))
        del st2


# ---------------------------------------------------------------- camiseta Marinheiro (comum): gola de marinheiro
def print_marinheiro():
    """frente: gola em V azul-marinho com dois frisos brancos e o lenço vermelho com nó; costas: gola quadrada caída
    nas costas, frisos brancos e estrelinhas brancas nos cantos"""
    NAVY = (20, 30, 72, 255)
    BR = (244, 244, 240, 255)
    RED = (196, 26, 34, 255)
    fr = Pn(56, 158)
    d = ImageDraw.Draw(fr.im)
    vz = 126.0                                    # ponta do V
    for s in (-1, 1):
        # lapela: do ombro (perto da gola) até a ponta do V, 5,5 cm de largura
        outer = [(s * 12.5, 160.0), (s * 11.5, 149.4), (s * 7.0, 140.0), (0.0, vz)]
        inner = [(s * 5.6, 149.0), (s * 4.8, 160.0)]
        inner = [(s * 4.8, 160.0), (s * 5.6, 149.0), (s * 2.6, 140.6), (0.0, vz + 5.6)]
        poly = outer + inner[::-1]
        sh = fr.mask()
        ImageDraw.Draw(sh).polygon(fr.pts(poly), fill=255)
        soft_shadow(fr, sh, 0.4, fr.c(0.3), fr.c(0.25))
        d.polygon(fr.pts(poly), fill=NAVY)
        for f in (0.7, 1.4):                      # frisos brancos perto da borda de fora
            q = [(s * (12.4 - f * 1.05), 160.0), (s * (11.5 - f * 1.05), 149.4), (s * (7.0 - f * 0.95), 140.0 - f * 0.1), (0.0, vz + f * 1.25)]
            d.line(fr.pts(q), fill=BR, width=int(fr.c(0.32)), joint="curve")
    # recorta o que passou do decote da frente (embaixo da gola canelada)
    cut = fr.mask()
    ImageDraw.Draw(cut).polygon(fr.pts([(-20, 170)] + [(x, 145.6 + 0.085 * x * x) for x in np.linspace(-20, 20, 50)] + [(20, 170)]), fill=255)
    a = np.asarray(fr.im, np.float32)
    a[..., 3] *= 1.0 - np.asarray(cut, np.float32) / 255.0
    fr.im = Image.fromarray(a.astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(fr.im)
    # lenço: duas pontas caindo e o nó
    for s in (-1, 1):
        tail = [(s * 0.6, vz + 0.6), (s * 2.6, vz - 4.5), (s * 1.6, vz - 8.6), (s * 0.4, vz - 8.0), (s * -0.4, vz - 1.0)]
        sh = fr.mask()
        ImageDraw.Draw(sh).polygon(fr.pts(tail), fill=255)
        soft_shadow(fr, sh, 0.35, fr.c(0.3), fr.c(0.25))
        d.polygon(fr.pts(tail), fill=RED)
        d.line(fr.pts([(s * 0.9, vz - 0.4), (s * 1.9, vz - 5.0), (s * 1.3, vz - 7.6)]), fill=(140, 14, 22, 255), width=int(fr.c(0.22)))
        d.polygon(fr.pts([(s * 1.6, vz - 8.6), (s * 0.4, vz - 8.0), (s * 1.1, vz - 7.4)]), fill=(150, 16, 24, 255))
    kn = fr.mask()
    rrect(ImageDraw.Draw(kn), fr.pts([(-1.9, vz + 2.0), (1.9, vz - 1.4)]), fr.c(1.0), fill=255)
    soft_shadow(fr, kn, 0.45, fr.c(0.3), fr.c(0.2))
    rrect(d, fr.pts([(-1.9, vz + 2.0), (1.9, vz - 1.4)]), fr.c(1.0), fill=RED)
    for x in (-0.9, 0.0, 0.9):
        d.line([fr.p(x, vz + 1.7), fr.p(x * 0.8, vz - 1.1)], fill=(150, 16, 24, 255), width=int(fr.c(0.16)))
    # costas: gola quadrada (acompanha a curva do decote em cima)
    bk = Pn(40, 151)
    d = ImageDraw.Draw(bk.im)
    zb = 127.0
    topo = [(x, 148.4 + 0.085 * x * x) for x in np.linspace(-15.0, 15.0, 40)]
    poly = [(-15.0, zb)] + topo + [(15.0, zb)]
    sh = bk.mask()
    ImageDraw.Draw(sh).polygon(bk.pts(poly), fill=255)
    soft_shadow(bk, sh, 0.45, bk.c(0.35), bk.c(0.35))
    d.polygon(bk.pts(poly), fill=NAVY)
    for f in (1.3, 2.4):
        q = [(-15.0 + f, 150.0), (-15.0 + f, zb + f), (15.0 - f, zb + f), (15.0 - f, 150.0)]
        d.line(bk.pts(q), fill=BR, width=int(bk.c(0.34)), joint="curve")
    for s in (-1, 1):
        d.polygon(_star(bk.x(s * 11.2), bk.y(zb + 4.3), bk.c(1.25), 0.0, 0.42), fill=BR)
    # recorta o que passou do decote
    cut = bk.mask()
    ImageDraw.Draw(cut).polygon(bk.pts([(-20, 160)] + [(x, 148.4 + 0.085 * x * x) for x in np.linspace(-20, 20, 50)] + [(20, 160)]), fill=255)
    a = np.asarray(bk.im, np.float32)
    a[..., 3] *= 1.0 - np.asarray(cut, np.float32) / 255.0
    bk.im = Image.fromarray(a.astype(np.uint8), "RGBA")
    return fr.im, bk.im


# ---------------------------------------------------------------- bordado (pontos de linha)
class Bordado:
    """desenho bordado num quadro de 0 a 100 unidades (y para baixo). As regiões são cobertas de pontos de linha curtos
    que seguem uma direção (o pelo), as listras e contornos levam ponto cheio atravessado, e cada ponto tem o brilho
    da linha. size = px do quadro, cm = tamanho real (pontos de ~3 mm, como num bordado de verdade)"""

    def __init__(self, size, cm, seed=0):
        self.S = int(size)
        self.k = self.S / 100.0
        self.ucm = 100.0 / cm
        self.im = Image.new("RGBA", (self.S, self.S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.rnd = np.random.default_rng(seed)
        self.W = max(0.055 * self.ucm * self.k, 1.2)          # largura da linha (px)

    def T(self, pts):
        return [(x * self.k, y * self.k) for x, y in pts]

    def mask(self, *polys):
        m = Image.new("L", (self.S, self.S), 0)
        dm = ImageDraw.Draw(m)
        for p in polys:
            dm.polygon(self.T(p), fill=255)
        return m

    def elipse(self, cx, cy, rx, ry, ang=0.0, n=48):
        ca, sa = math.cos(ang), math.sin(ang)
        return [(cx + math.cos(t) * rx * ca - math.sin(t) * ry * sa, cy + math.cos(t) * rx * sa + math.sin(t) * ry * ca)
                for t in np.linspace(0, math.tau, n, endpoint=False)]

    def preenche(self, mk, cor, dirf, comp=0.3, var=0.05, dens=2.6, fofo=1.0):
        """cobre a máscara mk (L) com pontos de comp cm. cor(x, y) -> (N, 3) 0..255, dirf(x, y) -> (dx, dy), em unidades.
        fofo: perto da borda da região a linha afunda (fica mais escura), em unidades"""
        bb = mk.getbbox()
        if not bb:
            return
        x0, y0, x1, y1 = bb
        k = self.k
        L = max(comp * self.ucm * k, 3.0)
        W = self.W
        m = np.asarray(mk, np.float32) / 255.0
        n = int(float(m[y0:y1, x0:x1].sum()) / (L * W) * dens) + 1
        px = self.rnd.uniform(x0, x1, n)
        py = self.rnd.uniform(y0, y1, n)
        ix = px.astype(int).clip(0, self.S - 1)
        iy = py.astype(int).clip(0, self.S - 1)
        keep = m[iy, ix] > 0.02
        px, py, ix, iy = px[keep], py[keep], ix[keep], iy[keep]
        n = len(px)
        if n == 0:
            return
        ux, uy = px / k, py / k
        dx, dy = dirf(ux, uy)
        dx = np.broadcast_to(np.asarray(dx, float), ux.shape).copy()
        dy = np.broadcast_to(np.asarray(dy, float), ux.shape).copy()
        nn = np.hypot(dx, dy) + 1e-9
        dx, dy = dx / nn, dy / nn
        ang = self.rnd.normal(0.0, 0.12, n)
        ca, sa = np.cos(ang), np.sin(ang)
        dx, dy = dx * ca - dy * sa, dx * sa + dy * ca
        ln = L * self.rnd.uniform(0.7, 1.25, n) * 0.5
        c = np.asarray(cor(ux, uy), np.float32).reshape(-1, 3)
        if len(c) == 1:
            c = np.repeat(c, n, 0)
        c = c * (1.0 + self.rnd.normal(0.0, var, n))[:, None]
        if fofo > 0:
            bl = np.asarray(mk.filter(ImageFilter.GaussianBlur(fofo * k)), np.float32) / 255.0
            b = bl[iy, ix]
            c = c * (0.72 + 0.28 * np.clip((b - 0.45) / 0.5, 0.0, 1.0))[:, None]
        # luz de cima à esquerda: o brilho fica do lado da linha virado para ela
        ox, oy = -dy, dx
        flip = (ox * -1.0 + oy * -1.0) < 0
        ox[flip], oy[flip] = -ox[flip], -oy[flip]
        ox, oy = ox * W * 0.22, oy * W * 0.22
        cols = np.clip(c, 0, 255).astype(int).tolist()
        hcs = np.clip(c * 1.2 + 20.0, 0, 255).astype(int).tolist()
        base = tuple(int(v) for v in np.median(c, 0) * 0.72)
        lay = Image.new("RGB", (x1 - x0, y1 - y0), base)
        dl = ImageDraw.Draw(lay)
        wi = max(1, int(round(W)))
        wh = max(1, int(round(W * 0.4)))
        qx, qy = px - x0, py - y0
        ex, ey = dx * ln, dy * ln
        for i in self.rnd.permutation(n).tolist():
            cx, cy, a, b2 = qx[i], qy[i], ex[i], ey[i]
            dl.line([(cx - a, cy - b2), (cx + a, cy + b2)], fill=tuple(cols[i]), width=wi)
            dl.line([(cx - a * 0.75 + ox[i], cy - b2 * 0.75 + oy[i]), (cx + a * 0.75 + ox[i], cy + b2 * 0.75 + oy[i])],
                    fill=tuple(hcs[i]), width=wh)
        self.im.paste(lay, (x0, y0), mk.crop(bb))

    def listra(self, pts, larg, cor, perfil="ponta", slant=0.35, suave=True):
        """faixa de ponto cheio ao longo da curva (unidades); perfil ponta = grossa no começo e fina no fim,
        meio = fina nas duas pontas, reto = mesma largura"""
        k = self.k
        c = np.array(catmull(pts, 12) if (suave and len(pts) > 2) else pts, float) * k
        if len(c) == 2:
            c = np.linspace(c[0], c[1], 12)
        seg = np.linalg.norm(np.diff(c, axis=0), axis=1)
        s = np.concatenate([[0.0], np.cumsum(seg)])
        tot = s[-1]
        W = self.W
        n = max(int(tot / (W * 0.75)), 3)
        ss = np.linspace(0, tot, n)
        p = np.stack([np.interp(ss, s, c[:, 0]), np.interp(ss, s, c[:, 1])], 1)
        tg = np.gradient(p, axis=0)
        tg /= np.linalg.norm(tg, axis=1, keepdims=True) + 1e-9
        nr = np.stack([-tg[:, 1], tg[:, 0]], 1)
        t = ss / max(tot, 1e-6)
        if perfil == "ponta":
            w = (1.0 - t) ** 0.85 * np.sqrt(np.clip(t * 7.0, 0.2, 1.0))
        elif perfil == "meio":
            w = np.sin(np.pi * t) ** 0.7
        else:
            w = np.ones_like(t)
        w = np.maximum(w * larg * k * 0.5, W * 0.35)
        col = np.asarray(cor, float)
        lp = p + nr * w[:, None]
        rp = p - nr * w[:, None]
        self.d.polygon([tuple(q) for q in np.vstack([lp, rp[::-1]])], fill=tuple(int(v) for v in col * 0.5) + (255,))
        var = 1.0 + self.rnd.normal(0.0, 0.06, n)
        wi = max(1, int(round(W * 1.15)))
        wh = max(1, int(round(W * 0.45)))
        for i in range(n):
            o = tg[i] * slant * w[i]
            a = p[i] + nr[i] * w[i] + o
            b = p[i] - nr[i] * w[i] - o
            cc = tuple(int(v) for v in np.clip(col * var[i], 0, 255)) + (255,)
            self.d.line([tuple(a), tuple(b)], fill=cc, width=wi)
            hc = tuple(int(v) for v in np.clip(col * var[i] * 1.25 + 24.0, 0, 255)) + (255,)
            self.d.line([tuple(p[i] + (a - p[i]) * 0.55), tuple(p[i] - (a - p[i]) * 0.05)], fill=hc, width=wh)

    def pronto(self, sombra=0.16):
        """volume: um pouco mais escuro para as bordas do desenho"""
        a = np.asarray(self.im, np.float32).copy()
        yy, xx = np.mgrid[0:self.S, 0:self.S] / self.k
        r2 = ((xx - 50.0) / 50.0) ** 2 + ((yy - 50.0) / 52.0) ** 2
        a[..., :3] *= np.clip(1.04 - sombra * r2, 0.7, 1.1)[..., None]
        return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def _esp(pts):
    """espelha no meio (x -> 100 - x)"""
    return [(100.0 - x, y) for x, y in pts]


def _bez(a, b, bulge, n=8, longe=(50.0, 55.0)):
    """curva de a até b que estufa para longe do ponto longe (bulge > 0) ou para perto (bulge < 0)"""
    a = np.array(a, float)
    b = np.array(b, float)
    m = (a + b) * 0.5
    d = b - a
    L = float(np.linalg.norm(d))
    nr = np.array([-d[1], d[0]]) / max(L, 1e-6)
    if np.dot(nr, m - np.array(longe)) < 0:
        nr = -nr
    c = m + nr * bulge * L
    t = np.linspace(0, 1, n)[:, None]
    return [tuple(q) for q in (1 - t) ** 2 * a + 2 * (1 - t) * t * c + t ** 2 * b]


def _escala(pts, f, c):
    return [((x - c[0]) * f + c[0], (y - c[1]) * f + c[1]) for x, y in pts]


# ---------------------------------------------------------------- camiseta Tigre Bordado (rara)
def _tigre(size, cm):
    """cabeça de tigre rosnando, de frente, bordada (desenho próprio): pelo laranja que clareia no meio da testa e no
    cano do nariz, bochechas brancas de tufos pontudos, listras de ponto cheio, olhos âmbar bravos, presas à mostra"""
    B = Bordado(size, cm, seed=17)
    PRETO = (24, 19, 17)
    BRANCO = (246, 240, 226)
    FERR = (128, 52, 16)
    # ---- contorno da cabeça (metade esquerda, de cima até o queixo) com os tufos das bochechas
    topo = catmull([(50, 13.0), (41, 13.6), (33, 15.6), (25.5, 19.2), (19, 24.5), (14.5, 31.0), (11.8, 37.5), (10.6, 42.0)], 6)
    tufos = [(10.6, 42.0), (3.2, 50.5), (9.2, 52.8), (1.2, 60.8), (8.2, 63.0), (2.6, 71.0), (9.8, 72.0), (6.6, 80.0),
             (14.4, 80.2), (13.6, 87.6), (21.4, 86.6), (24.2, 92.4), (30.8, 91.6)]
    meia = list(topo)
    for i in range(len(tufos) - 1):
        meia += _bez(tufos[i], tufos[i + 1], 0.14 if i % 2 == 0 else -0.08)[1:]
    meia += catmull([(30.8, 91.6), (37.5, 94.6), (44, 96.2), (50, 96.8)], 6)[1:]
    cabeca = meia + _esp(meia)[::-1]
    orelha = catmull([(15.8, 28.0), (12.4, 19.5), (13.6, 11.0), (19.0, 6.0), (26.0, 6.4), (31.6, 10.6), (34.0, 16.8), (27.0, 21.0)], 8, closed=True)
    # ---- orelhas (borda ferrugem, faixa laranja, pelo branco dentro)
    for e, sx in ((orelha, 1), (_esp(orelha), -1)):
        cx = 22.8 if sx == 1 else 77.2
        B.preenche(B.mask(e), lambda x, y: [FERR], lambda x, y, cx=cx: (x - cx, y - 26.0), fofo=0.8)
        B.preenche(B.mask(_escala(e, 0.8, (cx, 15.0))), lambda x, y: [(214, 116, 32)], lambda x, y, cx=cx: (x - cx, y - 26.0), fofo=0.8)
        ci = 23.2 if sx == 1 else 76.8
        B.preenche(B.mask(_escala(e, 0.56, (ci, 16.5))), lambda x, y: [BRANCO], lambda x, y, ci=ci: (x - (ci + 2.0 * sx), y - 26.0),
                   comp=0.36, fofo=1.0)
    # ---- pelo laranja: dourado no meio da testa, no cano do nariz e nas maçãs; mais fundo nas bordas
    OR_D, OR_M, OR_L = np.array((186, 80, 18.0)), np.array((228, 126, 32.0)), np.array((248, 180, 72.0))

    def cor_laranja(x, y):
        fm = np.exp(-((x - 50.0) / 8.5) ** 2) * np.clip((y - 12.0) / 8.0, 0, 1) * np.clip((60.0 - y) / 6.0, 0, 1)
        fc = 0.6 * np.exp(-(((np.abs(x - 50.0) - 20.0) / 7.0) ** 2 + ((y - 47.0) / 6.0) ** 2))
        fe = np.clip((np.hypot((x - 50.0) / 46.0, (y - 50.0) / 50.0) - 0.55) / 0.45, 0, 1)
        c = OR_M[None] + (OR_L - OR_M)[None] * np.clip(fm + fc, 0, 1)[:, None]
        return c + (OR_D - OR_M)[None] * fe[:, None]

    def pelo(x, y):
        return (x - 50.0, y - 57.0)

    cab = B.mask(cabeca)
    B.preenche(cab, cor_laranja, pelo, fofo=1.4)
    # ---- branco: focinho, queixo e bochechas de baixo (até os tufos)
    lim = [(50, 63.0), (46.2, 60.5), (43.6, 56.0), (40.5, 50.8), (35.5, 48.8), (29.0, 48.6), (22.5, 50.4), (16.0, 54.0),
           (9.0, 57.0), (0.0, 58.5)]
    lc = catmull(lim, 6)
    branco = lc + [(0.0, 100.0), (100.0, 100.0)] + _esp(lc)[::-1]
    mb = Image.fromarray((np.asarray(B.mask(branco), np.float32) * np.asarray(cab, np.float32) / 255.0).astype(np.uint8), "L")

    def cor_branco(x, y):
        fe = np.clip((np.hypot((x - 50.0) / 46.0, (y - 58.0) / 40.0) - 0.45) / 0.55, 0, 1)
        return np.array(BRANCO, float)[None] - np.array((38.0, 44.0, 56.0))[None] * fe[:, None]

    B.preenche(mb, cor_branco, lambda x, y: (x - 50.0, y - 61.0), fofo=1.2)
    # manchas brancas acima dos olhos e faixa branca embaixo deles
    for sx in (1, -1):
        X = (lambda v: v) if sx == 1 else (lambda v: 100.0 - v)
        B.preenche(B.mask(B.elipse(X(32.5), 30.8, 5.4, 2.2, math.radians(14 * sx))), lambda x, y: [BRANCO],
                   lambda x, y, X=X: (x - X(50.0), (y - 40.0) * 0.4), fofo=0.7)
        B.listra([(X(28.6), 43.2), (X(32.4), 46.6), (X(37.2), 48.8), (X(41.6), 49.0)], 1.6, (236, 228, 210), "meio")
    # ---- listras (ponto cheio preto): testa, têmporas, bochechas e forquilhas
    L = [([(47.2, 17.0), (43.0, 16.6), (38.0, 18.4)], 2.2), ([(46.8, 21.8), (41.8, 21.6), (36.0, 24.0)], 2.5),
         ([(46.2, 26.8), (42.2, 27.0), (38.8, 28.6)], 2.0), ([(29.5, 19.6), (30.8, 23.6), (33.6, 26.2)], 2.2),
         ([(23.0, 24.6), (26.0, 28.0), (30.0, 29.2)], 2.3), ([(16.5, 32.0), (20.6, 33.4), (24.8, 33.8)], 2.2),
         ([(46.8, 31.6), (45.9, 34.6)], 1.2),
         ([(12.0, 43.5), (17.5, 45.0), (23.5, 45.4)], 2.6), ([(10.6, 51.0), (16.5, 51.6), (22.0, 53.8)], 2.8),
         ([(5.2, 60.4), (12.0, 61.2), (19.5, 64.0)], 2.9), ([(5.8, 70.0), (12.8, 70.2), (19.0, 72.6)], 2.6),
         ([(10.6, 78.6), (16.4, 78.6), (21.5, 80.6)], 2.2),
         ([(14.0, 51.4), (17.8, 49.0), (20.6, 48.6)], 1.3), ([(9.5, 60.8), (13.5, 58.3), (17.0, 57.9)], 1.4)]
    for pts, w in L:
        B.listra(pts, w, PRETO)
        B.listra(_esp(pts), w, PRETO)
    B.listra([(50, 14.4), (50, 19.6), (50, 25.2)], 2.4, PRETO, "meio")
    # ---- olhos bravos: sobrancelha preta descendo para o nariz, delineado com asa e lágrima, íris âmbar
    for sx in (1, -1):
        X = (lambda v: v) if sx == 1 else (lambda v: 100.0 - v)
        cima = [(44.0, 44.0), (40.0, 38.9), (35.0, 37.2), (30.0, 37.5), (26.8, 38.6)]
        baixo = [(30.5, 41.8), (35.5, 44.4), (40.5, 45.4)]
        olho = catmull([(X(a), b) for a, b in cima + baixo], 8, closed=True)
        cx, cy = X(35.2), 41.0
        B.listra([(X(44.6), 38.4), (X(39.5), 35.2), (X(32.5), 33.9), (X(25.5), 35.4)], 2.1, PRETO, "meio")
        delin = _escala(olho, 1.0, (cx, cy))
        md = B.mask(*[_escala(delin, f, (cx, cy)) for f in (1.24,)])
        B.preenche(md, lambda x, y: [PRETO], lambda x, y, cx=cx, cy=cy: (-(y - cy), x - cx), fofo=0.0)
        B.listra([(X(27.4), 38.5), (X(25.0), 37.6), (X(22.6), 37.0)], 1.5, PRETO)
        B.listra([(X(44.2), 44.2), (X(45.4), 48.4), (X(45.6), 52.4), (X(44.6), 56.4)], 1.6, PRETO)
        mo = B.mask(olho)
        mi = Image.fromarray((np.asarray(mo, np.float32) * np.asarray(B.mask(B.elipse(cx, cy, 5.0, 5.0)), np.float32) / 255.0).astype(np.uint8), "L")

        def cor_iris(x, y, cx=cx, cy=cy):
            r = np.clip(np.hypot(x - cx, y - cy) / 5.0, 0, 1)
            return np.array((252.0, 218.0, 70.0))[None] * (1 - r[:, None]) + np.array((214.0, 128.0, 26.0))[None] * r[:, None]

        # fundo do olho (canto sem íris) escuro, depois a íris com fios saindo da pupila
        B.preenche(mo, lambda x, y: [(176, 96, 20)], lambda x, y: (1.0, 0.2), fofo=0.6)
        B.preenche(mi, cor_iris, lambda x, y, cx=cx, cy=cy: (x - cx, y - cy), comp=0.12, fofo=0.6)
        B.preenche(B.mask(B.elipse(X(35.4), 41.2, 1.45, 1.6)), lambda x, y: [PRETO], lambda x, y: (0.0, 1.0), comp=0.1, fofo=0.0)
        B.d.ellipse(B.T([(X(35.4) - 1.75 - 0.0, 39.0)])[0] + B.T([(X(35.4) - 0.65, 40.1)])[0], fill=(255, 255, 250, 255))
        B.d.ellipse(B.T([(X(35.4) + 0.9, 42.2)])[0] + B.T([(X(35.4) + 1.45, 42.75)])[0], fill=(255, 246, 220, 255))
    # ---- nariz
    nariz = catmull([(50, 54.6), (45.0, 54.8), (42.0, 55.8), (41.8, 57.6), (44.2, 60.2), (47.2, 62.6), (50, 63.6),
                     (52.8, 62.6), (55.8, 60.2), (58.2, 57.6), (58.0, 55.8), (55.0, 54.8)], 8, closed=True)
    B.preenche(B.mask(_escala(nariz, 1.16, (50, 58.6))), lambda x, y: [PRETO], lambda x, y: (1.0, 0.0), fofo=0.0)

    def cor_nariz(x, y):
        f = np.clip((y - 55.0) / 7.0, 0, 1)
        return np.array((236.0, 160.0, 150.0))[None] * (1 - f[:, None]) + np.array((176.0, 88.0, 86.0))[None] * f[:, None]

    B.preenche(B.mask(nariz), cor_nariz, lambda x, y: (1.0, (y - 58.0) * 0.05), comp=0.18, fofo=0.6)
    for sx in (1, -1):
        X = (lambda v: v) if sx == 1 else (lambda v: 100.0 - v)
        B.listra([(X(44.2), 58.2), (X(46.2), 59.8), (X(48.2), 60.6)], 1.1, PRETO)
    # ---- boca aberta rosnando: lábio preto, boca vinho, língua, dentinhos e presas
    boca_m = [(50, 68.8), (46.0, 70.4), (41.5, 70.6), (37.4, 71.6), (35.4, 72.6), (37.0, 76.0), (40.5, 79.8), (45.0, 82.2), (50, 83.0)]
    boca = catmull(boca_m + _esp(boca_m)[::-1][1:-1], 8, closed=True)
    B.preenche(B.mask(_escala(boca, 1.1, (50, 75.5))), lambda x, y: [PRETO], lambda x, y: (1.0, 0.0), fofo=0.0)

    def cor_boca(x, y):
        f = np.clip((y - 70.0) / 12.0, 0, 1)
        return np.array((44.0, 8.0, 12.0))[None] * (1 - f[:, None]) + np.array((118.0, 30.0, 38.0))[None] * f[:, None]

    mbo = B.mask(boca)
    B.preenche(mbo, cor_boca, lambda x, y: (0.0, 1.0), comp=0.2, fofo=0.8)
    ml = Image.fromarray((np.asarray(mbo, np.float32) * np.asarray(B.mask(B.elipse(50, 80.4, 7.0, 3.8)), np.float32) / 255.0).astype(np.uint8), "L")
    B.preenche(ml, lambda x, y: [(212, 100, 114)], lambda x, y: (1.0, (x - 50.0) * 0.08), comp=0.18, fofo=0.8)
    B.listra([(50, 77.6), (50, 80.6), (50, 82.4)], 0.6, (150, 52, 64), "meio")
    MARFIM = (246, 238, 216)
    dentes = [(45.0, 70.6), (50, 69.9), (55.0, 70.6), (55.0, 72.0), (52.5, 72.5), (50, 72.1), (47.5, 72.5), (45.0, 72.0)]
    B.preenche(B.mask(dentes), lambda x, y: [MARFIM], lambda x, y: (0.0, 1.0), comp=0.12, fofo=0.4)
    for xd in (47.5, 50.0, 52.5):
        B.listra([(xd, 70.4), (xd, 72.2)], 0.35, (90, 60, 50), "reto")
    for sx in (1, -1):
        X = (lambda v: v) if sx == 1 else (lambda v: 100.0 - v)
        cima = [(X(39.8), 70.7)] + _bez((X(39.8), 70.7), (X(42.6), 78.0), 0.12, longe=(X(44), 70))[1:] + \
            _bez((X(42.6), 78.0), (X(44.6), 70.4), 0.05, longe=(X(40), 70))[1:]
        B.preenche(B.mask(_escala(cima, 1.12, (X(42.4), 73.0))), lambda x, y: [PRETO], lambda x, y: (0.0, 1.0), fofo=0.0)
        B.preenche(B.mask(cima), lambda x, y: np.array(MARFIM, float)[None] * (1.0 - 0.25 * np.clip((x * sx - X(41.0) * sx) / 4.0, 0, 1))[:, None],
                   lambda x, y: (0.15 * sx, 1.0), comp=0.15, fofo=0.5)
        baixo = [(X(43.2), 81.6)] + _bez((X(43.2), 81.6), (X(44.8), 76.4), 0.1, longe=(X(47), 82))[1:] + \
            _bez((X(44.8), 76.4), (X(46.6), 82.0), 0.04, longe=(X(42), 82))[1:]
        B.preenche(B.mask(_escala(baixo, 1.14, (X(45.0), 79.6))), lambda x, y: [PRETO], lambda x, y: (0.0, 1.0), fofo=0.0)
        B.preenche(B.mask(baixo), lambda x, y: [MARFIM], lambda x, y: (0.0, 1.0), comp=0.12, fofo=0.5)
    # filtro e linha do lábio de cima (por cima do branco do focinho)
    B.listra([(50, 63.4), (50, 67.6)], 1.0, PRETO, "reto")
    # ---- pintas dos bigodes e bigodes brancos
    for sx in (1, -1):
        X = (lambda v: v) if sx == 1 else (lambda v: 100.0 - v)
        for x, y in ((44.8, 63.4), (42.2, 63.7), (39.6, 64.3), (44.0, 65.6), (41.4, 66.0), (38.8, 66.6), (40.4, 68.0), (37.8, 68.4)):
            B.d.ellipse(B.T([(X(x) - 0.55, y - 0.55)])[0] + B.T([(X(x) + 0.55, y + 0.55)])[0], fill=PRETO + (255,))
        for (x0, y0), (x1, y1) in (((38.0, 65.2), (10.0, 60.6)), ((38.2, 66.8), (9.0, 67.4)), ((38.8, 68.3), (11.5, 74.0))):
            B.listra(_bez((X(x0), y0), (X(x1), y1), 0.05, n=10, longe=(50, 40)), 0.55, (250, 248, 240), "ponta", slant=0.0, suave=False)
    # ---- acabamento: borda de ponto cheio ferrugem em volta de tudo (cabeça e orelhas)
    tudo = B.mask(cabeca, orelha, _esp(orelha))
    inv = Image.fromarray(255 - np.asarray(tudo), "L")
    borda = Image.fromarray(np.clip(np.asarray(tudo, np.int32) - (255 - np.asarray(grow(inv, 0.95 * B.k), np.int32)), 0, 255).astype(np.uint8), "L")
    g = np.asarray(tudo.filter(ImageFilter.GaussianBlur(1.5 * B.k)), np.float32)
    gy, gx = np.gradient(g)

    def dir_borda(x, y):
        ix = (x * B.k).astype(int).clip(0, B.S - 1)
        iy = (y * B.k).astype(int).clip(0, B.S - 1)
        return gx[iy, ix], gy[iy, ix]

    B.preenche(borda, lambda x, y: [FERR], dir_borda, comp=0.14, dens=2.2, fofo=0.0)
    return B.pronto()


def print_tigre():
    fr = Pn(50, 150)
    t = _tigre(int(fr.c(8.6)), 8.6)
    over(fr.im, t, (int(fr.x(9.6) - t.width / 2), int(fr.y(134.5) - t.height / 2)))
    bk = Pn(40, 150)
    t = _tigre(int(bk.c(29.0)), 29.0)
    over(bk.im, t, (int(bk.x(0) - t.width / 2), int(bk.y(125.0) - t.height / 2)))
    return fr.im, bk.im


# ---------------------------------------------------------------- calças
def tecido_chumbo():
    """ripstop cinza-chumbo (quadriculado de fio mais grosso a cada ~6 mm)"""
    n = 512
    col = np.zeros((n, n, 3), np.float32) + np.array([62, 64, 68], np.float32)
    col *= (0.93 + 0.1 * fbm(n, 50.0, 501, 3))[..., None]
    yy, xx = np.mgrid[0:n, 0:n]
    per = 16
    g = (np.minimum(xx % per, per - xx % per) <= 0) | (np.minimum(yy % per, per - yy % per) <= 0)
    col *= np.where(g, 1.16, 1.0)[..., None]
    col = gblur(col, 0.5)
    save_tile("tecido_chumbo.png", col * weave(n, 502, 0.06)[..., None])


def tecido_artico():
    """camuflado do gelo: branco, cinza-claro, azul-gelo e grafite em manchas recortadas"""
    n = 512
    col = camo(n, (226, 230, 234), [((176, 186, 198), 0.48), ((138, 160, 186), 0.56), ((88, 96, 108), 0.63), ((244, 246, 248), 0.7)], 511, 64.0)
    save_tile("tecido_artico.png", col * weave(n, 512, 0.05)[..., None])


# ---------------------------------------------------------------- máscara Demônio Rubro (acessório)
def tex_demonio():
    """pintura da máscara Demônio Rubro (acess/demonio.png, 24 x 24 cm: x = arco a partir do meio do rosto + 12,
    y = 4 - altura; a boca fica em y = -6). Laca vermelha mais escura nos lados, chamas pretas que sobem do queixo
    pelas bochechas e acabam enroladas nas maçãs, filete de ouro em volta de todo o preto, rugas do rosnado no nariz,
    lábios pretos e uma chama de cavanhaque no queixo"""
    N = 2048
    cm = N / 24.0

    def q(sx, y):
        return ((sx + 12.0) * cm, (4.0 - y) * cm)
    preto = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(preto)

    def chama(pts, w0, w1=0.0, n=12):
        for lado in (1, -1):
            d.polygon(taper([q(lado * a, b) for a, b in pts], w0 * cm, w1 * cm, n, cap=False), fill=255)
    # línguas de fogo de cada lado subindo da beira do queixo (da maior para a menor), as pontas enroladas nas maçãs
    chama([(1.6, -12.0), (2.7, -9.8), (3.9, -8.1), (4.4, -6.3), (4.1, -4.7), (3.4, -4.0)], 1.6)
    chama([(3.6, -12.0), (5.2, -9.8), (6.4, -7.9), (6.9, -5.8), (6.6, -4.1), (5.8, -3.3), (5.0, -3.5), (4.9, -4.1)], 1.8)
    chama([(5.8, -11.6), (7.5, -9.7), (8.7, -7.9), (9.4, -6.2), (10.3, -5.1), (11.2, -4.9)], 1.6)
    chama([(8.2, -11.0), (9.6, -9.6), (10.8, -8.8), (11.9, -8.7)], 1.2)
    # chama do queixo, subindo pelo meio até perto da boca
    d.polygon(taper([q(0, -12.0), q(0.0, -10.6), q(0.3, -9.4), q(-0.1, -8.3)], 1.5 * cm, 0.0, 12, cap=False), fill=255)
    # lábios pretos em volta da boca (o lábio em relevo pega essa cor): a mesma careta de tools/make_acessorios.py
    t = np.linspace(-1, 1, 41)
    MW, yb = 3.1, -6.0
    cima = yb + 0.62 - 0.32 * t ** 2 - 0.3 * np.abs(t) ** 4
    baixo = yb - 0.55 - 0.45 * (1 - t ** 2)
    boca = Image.new("L", (N, N), 0)
    ImageDraw.Draw(boca).polygon([q(a * MW, b) for a, b in zip(t, cima)] + [q(a * MW, b) for a, b in zip(t[::-1], baixo[::-1])], fill=255)
    preto = ImageChops.lighter(preto, grow(boca, int(0.3 * cm)))
    # rugas do rosnado no nariz: três dobras que afinam nas pontas
    rugas = Image.new("L", (N, N), 0)
    dr = ImageDraw.Draw(rugas)
    for y0, hw, arc in ((-1.35, 1.0, 0.18), (-2.05, 1.45, 0.24), (-2.8, 1.9, 0.3)):
        xs_ = np.linspace(-hw, hw, 25)
        cen = [q(x, y0 + arc * (1 - (x / hw) ** 2)) for x in xs_]
        w = 0.32 * cm * np.sin(np.linspace(0, math.pi, 25)) ** 0.7
        c = np.array(cen)
        dd = np.gradient(c, axis=0)
        dd /= np.maximum(np.linalg.norm(dd, axis=1, keepdims=True), 1e-9)
        nr = np.stack([-dd[:, 1], dd[:, 0]], 1)
        dr.polygon([tuple(p) for p in np.vstack([c + nr * w[:, None] / 2, (c - nr * w[:, None] / 2)[::-1]])], fill=255)
    preto = ImageChops.lighter(preto, rugas)
    preto = preto.filter(ImageFilter.GaussianBlur(1.2))
    ouro = ImageChops.subtract(grow(preto, int(0.13 * cm)), preto)
    # cores: laca (vermelho fundo, mais escuro longe do meio), ouro com um brilho que varia, preto de verniz
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    sx = xx / cm - 12.0
    Y = 4.0 - yy / cm
    r = np.sqrt((sx / 11.0) ** 2 + ((Y + 5.0) / 8.0) ** 2)
    nz1 = fbm(N, 140, 31) - 0.5
    nz2 = fbm(N, 22, 37) - 0.5
    laca = np.array([164, 18, 22], np.float32)[None, None] * (1.08 - 0.42 * np.clip(r, 0, 1.25) ** 2)[..., None]
    laca *= (1.0 + 0.1 * nz1 + 0.04 * nz2)[..., None]
    dourado = np.array([222, 168, 64], np.float32)[None, None] * (1.0 + 0.25 * nz1 + 0.12 * nz2)[..., None]
    negro = np.array([16, 11, 11], np.float32)[None, None] * (1.0 + 0.3 * nz2)[..., None]
    a_p = arr(preto)[..., None]
    a_o = arr(ouro)[..., None]
    rgb = laca * (1 - a_p) + negro * a_p
    rgb = rgb * (1 - a_o) + dourado * a_o
    im = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").resize((1024, 1024), Image.LANCZOS)
    im.save(L2.OUT + "acess/demonio.png", optimize=True)
    print("textura acess/demonio.png")


# ---------------------------------------------------------------- mochila Muro (skin rara)
def tex_mochila_muro():
    """grafite da mochila Muro (assets/items/mochila_muro_grafite.png, 512 x 512, repete; alfa = tinta): formas
    grandes com contorno e sombra 3D, nuvens de spray e escorridos, por cima dos tijolos do shader"""
    im = _spray_layer(1024, 611, count=6, splats=8, smin=200, smax=330, contorno=7, extrusao=9, nuvens=3, pontos=420)
    im = im.resize((512, 512), Image.LANCZOS)
    L2.bleed(im).save("assets/items/mochila_muro_grafite.png", optimize=True)
    print("textura items/mochila_muro_grafite.png")


ESTAMPAS = {
    "oficina": (print_oficina, 301, 0.0),
    "arte_rua": (print_arte_rua, 401, 0.02),
    "marinheiro": (print_marinheiro, 601, 0.0),
    "tigre": (print_tigre, 701, 0.0),
}
TEXTURAS = {
    "tecido_oficina": tecido_oficina,
    "tecido_arte_rua": tecido_arte_rua,
    "tecido_chumbo": tecido_chumbo,
    "tecido_artico": tecido_artico,
    "demonio": tex_demonio,
    "mochila_muro": tex_mochila_muro,
}


def main(names):
    for n in names or (list(ESTAMPAS) + list(TEXTURAS)):
        if n in ESTAMPAS:
            fn, seed, wear = ESTAMPAS[n]
            fr, bk = fn()
            save_print(n, fr, bk, seed, wear) if wear > 0 else _save_clean(n, fr, bk)
        elif n in TEXTURAS:
            TEXTURAS[n]()
        else:
            sys.exit("não conheço: " + n)


def _save_clean(name, front, back):
    """estampa sem o silk gasto (bordado, peças de tecido e costuras)"""
    atlas = Image.new("RGBA", (P * 2, P), (0, 0, 0, 0))
    atlas.paste(front, (0, 0))
    atlas.paste(back, (P, 0))
    atlas = atlas.resize((2048, 1024), Image.LANCZOS)
    L2.bleed(atlas).save(L2.OUT + name + "_estampa.png", optimize=True)
    print("estampa", name)


if __name__ == "__main__":
    main(sys.argv[1:])
