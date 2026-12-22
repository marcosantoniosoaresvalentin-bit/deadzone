#!/usr/bin/env python3
"""Lote 2 de roupas comuns (loja, dinheiro): estampas, padrões corridos e tecidos, tudo desenhado em código.

    cd godot && python3 tools/make_roupas_lote2.py [nome ...]      (sem nome: gera tudo)

Saída em assets/outfit/:
  <nome>_estampa.png  2048 x 1024, frente à esquerda e costas à direita, alfa = tinta (camiseta.gdshader "estampa")
  padrao_<nome>.png   camiseta inteira, repete nos dois sentidos (camiseta.gdshader "padrao", a cada "pesc" cm)
  tecido_<nome>.png   calças e bermudas, repete nos dois sentidos (calca.gdshader "camo", a cada "esc" cm)
Os desenhos são próprios (traço grosso de adesivo, cores chapadas); as letras usam a fonte Anton do jogo.
"""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

OUT = "assets/outfit/"
ANTON = "assets/fonts/Anton-Regular.ttf"
SS = 2                  # desenha no dobro e reduz (bordas lisas)
P = 1024 * SS           # cada painel da estampa (frente ou costas)
K = (12, 12, 14)        # preto do traço


# ---------------------------------------------------------------- base
def font(sz):
    return ImageFont.truetype(ANTON, max(8, int(sz)))


def panel():
    return Image.new("RGBA", (P, P), (0, 0, 0, 0))


def arr(im):
    return np.asarray(im, dtype=np.float32) / 255.0


def img(a, mode="L"):
    return Image.fromarray(np.clip(np.asarray(a) * 255.0 + 0.5, 0, 255).astype(np.uint8), mode)


def grow(mask, r):
    """máscara L dilatada ~r px, borda lisa (desfoque + limiar): contorno grosso de adesivo em volta de formas cheias"""
    if r <= 0:
        return mask
    s = r / 1.645
    b = arr(mask.filter(ImageFilter.GaussianBlur(s)))
    return img(np.clip((b - 0.05) * max(s / 0.15, 12.0) + 0.5, 0.0, 1.0))     # longe da forma fica 0 mesmo com r pequeno


def fill(mask, color, size=None):
    """camada RGBA de uma cor na forma da máscara"""
    lay = Image.new("RGBA", mask.size, tuple(color[:3]) + (0,))
    lay.putalpha(mask)
    return lay


def over(dst, src, at=(0, 0)):
    """compõe src (RGBA) por cima de dst em at (pode sair da borda)"""
    x, y = at
    if x >= dst.width or y >= dst.height or x + src.width <= 0 or y + src.height <= 0:
        return
    cx0, cy0 = max(0, -x), max(0, -y)
    cx1, cy1 = min(src.width, dst.width - x), min(src.height, dst.height - y)
    dst.alpha_composite(src.crop((cx0, cy0, cx1, cy1)), (x + cx0, y + cy0))


def shape(draw_fn, size=(P, P)):
    m = Image.new("L", size, 0)
    draw_fn(ImageDraw.Draw(m))
    return m


def sticker(dst, mask, color, line=K, w=0, at=(0, 0)):
    """forma cheia com contorno preto de w px (por fora)"""
    if w > 0:
        over(dst, fill(grow(mask, w), line), at)
    over(dst, fill(mask, color), at)


def gradient_v(size, stops):
    """degradê vertical: stops = [(0..1, (r, g, b)), ...]"""
    w, h = size
    t = np.linspace(0.0, 1.0, h)[:, None]
    out = np.zeros((h, 1, 3), np.float32)
    xs = [s[0] for s in stops]
    for c in range(3):
        out[:, 0, c] = np.interp(t[:, 0], xs, [s[1][c] for s in stops])
    return Image.fromarray(np.repeat(out, w, axis=1).astype(np.uint8), "RGB")


def paint(dst, mask, rgb_img):
    """pinta a imagem RGB na forma da máscara"""
    lay = rgb_img.convert("RGBA")
    lay.putalpha(mask)
    over(dst, lay)


def worn(im, seed, frac=0.05):
    """silk gasto: furinhos e rachaduras na tinta (só no alfa); frac = parte da tinta que saiu"""
    rnd = random.Random(seed)
    n = Image.effect_noise((im.width // 24, im.height // 24), 70).resize(im.size, Image.BICUBIC)
    n2 = Image.effect_noise((im.width // 6, im.height // 6), 60).resize(im.size, Image.BICUBIC)
    m = np.asarray(ImageChops.add(n, n2, scale=2.0), np.float32)
    holes = img((m >= np.percentile(m, frac * 100.0)).astype(np.float32)).filter(ImageFilter.MinFilter(3))
    cr = Image.new("L", im.size, 255)
    d = ImageDraw.Draw(cr)
    for _ in range(int(34 * frac / 0.05)):
        x, y = rnd.uniform(0, im.width), rnd.uniform(0, im.height)
        a = rnd.uniform(0, math.tau)
        pts = [(x, y)]
        for _ in range(rnd.randint(3, 6)):
            a += rnd.uniform(-0.7, 0.7)
            L = rnd.uniform(5, 18)
            x += math.cos(a) * L
            y += math.sin(a) * L
            pts.append((x, y))
        d.line(pts, fill=0, width=1)
    a = im.getchannel("A")
    im.putalpha(ImageChops.multiply(a, ImageChops.multiply(holes, cr)))
    return im


def gblur(x, s):
    """desfoque gaussiano (numpy, pela FFT; as bordas dão a volta, aqui só há margem transparente)"""
    h, w = x.shape[:2]
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    g = np.exp(-2.0 * (math.pi * s) ** 2 * (fx * fx + fy * fy))
    if x.ndim == 2:
        return np.real(np.fft.ifft2(np.fft.fft2(x) * g))
    return np.stack([np.real(np.fft.ifft2(np.fft.fft2(x[..., c]) * g)) for c in range(x.shape[2])], axis=-1)


def bleed(im):
    """a cor da tinta se espalha pelo transparente em volta (o filtro da textura não puxa preto para a borda)"""
    a = np.asarray(im, dtype=np.float32)
    al = a[..., 3] / 255.0
    rgb = a[..., :3].copy()
    vazio = al < 0.5 / 255.0
    acc = a[..., :3] * al[..., None]
    for s in (64.0, 24.0, 8.0, 3.0):
        bw = gblur(al, s)
        est = gblur(acc, s) / np.maximum(bw, 1e-6)[..., None]
        ok = vazio & (bw > 1e-3)
        rgb[ok] = est[ok]
    out = np.concatenate([np.clip(rgb, 0, 255), a[..., 3:4]], axis=-1)
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def save_print(name, front, back, seed=1, wear=0.05):
    """junta frente e costas (2048 x 1024) com o silk gasto"""
    atlas = Image.new("RGBA", (P * 2, P), (0, 0, 0, 0))
    atlas.paste(front, (0, 0))
    atlas.paste(back, (P, 0))
    atlas = atlas.resize((2048, 1024), Image.LANCZOS)
    atlas = worn(atlas, seed, wear)
    bleed(atlas).save(OUT + name + "_estampa.png", optimize=True)
    print("estampa", name)


# ---------------------------------------------------------------- ruído que repete (para padrões e tecidos)
def pnoise(n, scale, seed):
    """ruído liso periódico (n x n, 0..1); scale = tamanho das manchas em px"""
    rng = np.random.default_rng(seed)
    F = np.fft.fft2(rng.standard_normal((n, n)))
    fx = np.fft.fftfreq(n)[:, None]
    fy = np.fft.fftfreq(n)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    r = np.real(np.fft.ifft2(F * np.exp(-(f * scale) ** 2 * 4.0)))
    r -= r.min()
    return r / max(r.max(), 1e-9)


def fbm(n, scale, seed, oct=4):
    a = np.zeros((n, n))
    amp = 1.0
    tot = 0.0
    for o in range(oct):
        a += amp * pnoise(n, scale / (2 ** o), seed + o * 17)
        tot += amp
        amp *= 0.5
    return a / tot


def warp(field, dx, dy):
    """desloca o campo (periódico) pelos campos dx, dy (px)"""
    n = field.shape[0]
    yy, xx = np.mgrid[0:n, 0:n]
    xs = (xx + dx).astype(int) % n
    ys = (yy + dy).astype(int) % n
    return field[ys, xs]


def weave(n, seed, amt=0.06):
    """trama do tecido: sarja diagonal fina + ruído (multiplicador perto de 1)"""
    yy, xx = np.mgrid[0:n, 0:n]
    tw = 0.5 + 0.5 * np.sin((xx + yy) * (2 * math.pi / 4.0))
    rng = np.random.default_rng(seed)
    nz = rng.standard_normal((n, n)) * 0.5
    return 1.0 + amt * (tw - 0.5) + amt * 0.6 * nz


def save_tile(path, rgb):
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").save(OUT + path, optimize=True)
    print("textura", path)


def tiled_draw(n, bg, items):
    """desenha os itens (função(draw, x, y)) em volta das 9 cópias da tela: as bordas emendam"""
    im = Image.new("RGBA", (n, n), bg)
    for fn, x, y in items:
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                fn(im, x + ox, y + oy)
    return im


# ---------------------------------------------------------------- pichação, respingo e escorrido
def splat(im, x, y, r, color, seed, drops=14):
    """mancha de tinta: miolo irregular, braços para fora e gotinhas"""
    rnd = random.Random(seed)
    d = ImageDraw.Draw(im)
    pts = []
    nb = 22
    for k in range(nb):
        a = k / nb * math.tau
        rr = r * (0.75 + 0.35 * rnd.random())
        if rnd.random() < 0.3:
            rr *= 1.35
        pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
    d.polygon(pts, fill=color)
    for k in range(drops):
        a = rnd.uniform(0, math.tau)
        dist = r * rnd.uniform(1.1, 2.4)
        s = r * rnd.uniform(0.05, 0.2) * (1.6 - dist / (2.4 * r))
        cx, cy = x + math.cos(a) * dist, y + math.sin(a) * dist
        d.ellipse([cx - s, cy - s, cx + s, cy + s], fill=color)
        if rnd.random() < 0.5:     # braço ligando a gota ao miolo
            w = max(1, int(s * 0.9))
            d.line([(x + math.cos(a) * r * 0.8, y + math.sin(a) * r * 0.8), (cx, cy)], fill=color, width=w)


def drip(d, x, y, length, w, color):
    """escorrido: risco para baixo com a gota redonda na ponta"""
    d.line([(x, y), (x, y + length)], fill=color, width=int(w))
    r = w * 0.85
    d.ellipse([x - r, y + length - r * 0.6, x + r, y + length + r * 1.3], fill=color)


def pixo_word(d, x, y, h, n, color, seed, w=None):
    """palavra de pichação: letras altas e retas feitas de traço chato (vertical grosso, horizontal fino), pontas em
    corte de faca; fica ilegível como as de verdade (letras inventadas)"""
    rnd = random.Random(seed)
    w = w or max(2, h * 0.09)
    cw = h * 0.42
    for i in range(n):
        x0 = x + i * cw * 1.08
        kind = rnd.randint(0, 6)
        top = y + rnd.uniform(-0.04, 0.04) * h
        bot = top + h
        def vline(xx, y0, y1, slant=0.0):
            d.polygon([(xx - w / 2, y0 + slant), (xx + w / 2, y0 - slant), (xx + w / 2, y1), (xx - w / 2, y1)], fill=color)
        def hline(xa, xb, yy):
            d.line([(xa, yy), (xb, yy)], fill=color, width=max(1, int(w * 0.38)))
        def dline(xa, ya, xb, yb):
            d.line([(xa, ya), (xb, yb)], fill=color, width=max(1, int(w * 0.6)))
        if kind == 0:       # tipo A pontudo
            d.polygon([(x0, bot), (x0 + cw * 0.5, top - h * 0.12), (x0 + cw, bot), (x0 + cw - w, bot), (x0 + cw * 0.5, top + h * 0.15), (x0 + w, bot)], fill=color)
            hline(x0 + cw * 0.2, x0 + cw * 0.8, top + h * 0.6)
        elif kind == 1:     # duas hastes com travessa
            vline(x0, top, bot, w * 0.6)
            vline(x0 + cw, top - h * 0.1, bot, -w * 0.6)
            hline(x0, x0 + cw, top + h * rnd.uniform(0.3, 0.6))
        elif kind == 2:     # haste com bandeira
            vline(x0 + cw * 0.3, top - h * 0.08, bot, w)
            d.polygon([(x0 + cw * 0.3, top), (x0 + cw, top + h * 0.12), (x0 + cw * 0.3, top + h * 0.3)], fill=color)
            hline(x0, x0 + cw * 0.9, bot - h * 0.15)
        elif kind == 3:     # tipo M
            vline(x0, top, bot)
            vline(x0 + cw, top, bot)
            dline(x0, top, x0 + cw * 0.5, top + h * 0.45)
            dline(x0 + cw * 0.5, top + h * 0.45, x0 + cw, top)
        elif kind == 4:     # tipo R/K
            vline(x0, top - h * 0.06, bot)
            dline(x0, top + h * 0.45, x0 + cw, top)
            dline(x0, top + h * 0.45, x0 + cw, bot)
        elif kind == 5:     # caixa aberta
            vline(x0, top, bot)
            vline(x0 + cw, top, bot - h * 0.3)
            hline(x0, x0 + cw, top)
            hline(x0, x0 + cw * 0.7, top + h * 0.5)
        else:               # raio alto
            d.polygon([(x0 + cw * 0.7, top - h * 0.1), (x0 + cw * 0.15, top + h * 0.55), (x0 + cw * 0.55, top + h * 0.5),
                       (x0 + cw * 0.25, bot + h * 0.05), (x0 + cw * 0.95, top + h * 0.38), (x0 + cw * 0.5, top + h * 0.42)], fill=color)
    # sublinhado com seta
    if rnd.random() < 0.6:
        ux = x + n * cw * 1.08
        d.line([(x - cw * 0.2, y + h * 1.12), (ux, y + h * 1.12)], fill=color, width=max(1, int(w * 0.35)))
        d.polygon([(ux, y + h * 1.12 - w), (ux + w * 2.2, y + h * 1.12), (ux, y + h * 1.12 + w)], fill=color)


def tag_curve(d, x, y, size, color, seed, w=None):
    """assinatura de spray (tag): uma linha corrida cheia de laçadas, com o risco no fim"""
    rnd = random.Random(seed)
    w = w or max(2, size * 0.07)
    pts = []
    cx = x
    n = rnd.randint(4, 6)
    for i in range(n):
        # cada "letra" é uma laçada (elipse percorrida) que avança para a direita
        ax = size * rnd.uniform(0.22, 0.36)
        ay = size * rnd.uniform(0.3, 0.55)
        ph = rnd.uniform(0, math.tau)
        for k in range(14):
            t = ph + k / 13 * math.tau * rnd.uniform(0.8, 1.15)
            pts.append((cx + ax * math.cos(t) + k * ax * 0.06, y + ay * math.sin(t) - k * size * 0.004))
        cx += ax * 1.5
    # suaviza (Chaikin)
    for _ in range(2):
        q = []
        for i in range(len(pts) - 1):
            p0, p1 = pts[i], pts[i + 1]
            q.append((0.75 * p0[0] + 0.25 * p1[0], 0.75 * p0[1] + 0.25 * p1[1]))
            q.append((0.25 * p0[0] + 0.75 * p1[0], 0.25 * p0[1] + 0.75 * p1[1]))
        pts = q
    d.line(pts, fill=color, width=int(w), joint="curve")
    # risco por baixo e o pingo
    d.line([(x - size * 0.1, y + size * 0.62), (cx + size * 0.2, y + size * 0.48)], fill=color, width=max(1, int(w * 0.8)))
    d.ellipse([cx + size * 0.32 - w, y - size * 0.3 - w, cx + size * 0.32 + w, y - size * 0.3 + w], fill=color)


def bubble_word(word, size, fillc, line=K, shadow=None, shine=True, seed=3, tilt=6.0, depth=0.1, drips=0, dripc=None):
    """palavra de grafite em letras gordas: cada letra torta, arredondada, com contorno preto, bloco 3D e brilho.
    Devolve a imagem RGBA (fundo transparente) do tamanho certo."""
    rnd = random.Random(seed)
    f = font(size)
    letters = []
    x = 0.0
    for ch in word:
        if ch == " ":
            x += size * 0.25
            continue
        bb = f.getbbox(ch)
        cw, chh = bb[2] - bb[0], bb[3] - bb[1]
        pad = int(size * 0.45)
        m = Image.new("L", (cw + pad * 2, chh + pad * 2), 0)
        ImageDraw.Draw(m).text((pad - bb[0], pad - bb[1]), ch, font=f, fill=255)
        # gorda e redonda
        m = grow(m, size * 0.012)
        m = img(np.clip((arr(m.filter(ImageFilter.GaussianBlur(size * 0.018))) - 0.45) * 8.0 + 0.5, 0, 1))
        m = m.rotate(rnd.uniform(-tilt, tilt), resample=Image.BICUBIC, expand=True)
        sc = rnd.uniform(0.92, 1.1)
        m = m.resize((int(m.width * sc), int(m.height * sc)), Image.BICUBIC)
        dy = rnd.uniform(-0.06, 0.06) * size
        letters.append((m, x, dy))
        x += cw * sc * 0.96 + size * 0.03
    W = int(x + size * 1.2)
    H = int(size * 2.4)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ox, oy = int(size * 0.3), int(size * 0.2)
    ow = max(2, int(size * 0.055))
    dep = int(size * depth)
    sh = shadow or tuple(int(c * 0.45) for c in fillc[:3])
    for m, lx, dy in letters:
        at = (int(ox + lx - m.width * 0.08), int(oy + dy))
        outer = grow(m, ow)
        # bloco 3D: a forma de fora empurrada para baixo e para a direita
        for k in range(dep, 0, -max(1, dep // 12)):
            over(out, fill(outer, line), (at[0] + k, at[1] + k))
        over(out, fill(grow(m, ow * 0.55), sh), (at[0] + dep, at[1] + dep))
        over(out, fill(outer, line), at)
        # recheio com degradê e o brilho
        g = gradient_v(m.size, [(0.0, tuple(min(255, int(c * 1.0 + 70)) for c in fillc[:3])), (0.55, fillc[:3]),
                                (1.0, tuple(int(c * 0.7) for c in fillc[:3]))]).convert("RGBA")
        g.putalpha(m)
        over(out, g, at)
        if shine:
            sm = Image.new("L", m.size, 0)
            sd = ImageDraw.Draw(sm)
            sw = m.width
            sd.ellipse([sw * 0.22, m.height * 0.2, sw * 0.42, m.height * 0.3], fill=255)
            sd.ellipse([sw * 0.46, m.height * 0.21, sw * 0.52, m.height * 0.26], fill=255)
            over(out, fill(ImageChops.multiply(sm, m.filter(ImageFilter.MinFilter(9))), (255, 255, 255)), at)
    if drips:
        d = ImageDraw.Draw(out)
        a = np.asarray(out.getchannel("A"))
        for k in range(drips):
            xx = int(rnd.uniform(0.12, 0.9) * W)
            col = a[:, max(0, min(W - 1, xx))]
            ys = np.nonzero(col > 200)[0]
            if len(ys) == 0:
                continue
            y0 = ys.max() - size * 0.08
            L = rnd.uniform(0.12, 0.45) * size
            wdt = rnd.uniform(0.035, 0.06) * size
            drip(d, xx, y0, L, wdt + ow * 1.6, line)
            drip(d, xx, y0, L, wdt, dripc or fillc[:3])
    return out


# ---------------------------------------------------------------- padrões corridos (camisetas) e tecidos (calças)
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def tiedye(n, pal, seed, freq=3.0, scale=90.0):
    """tie-dye amassado: manchas de cor que sangram umas nas outras e veias brancas do pano amarrado"""
    v = warp(fbm(n, scale, seed), (fbm(n, scale * 0.6, seed + 5) - 0.5) * n * 0.25, (fbm(n, scale * 0.6, seed + 9) - 0.5) * n * 0.25)
    pal = np.array(pal, np.float32)
    t = (v * freq) % 1.0 * len(pal)
    i0 = np.floor(t).astype(int) % len(pal)
    i1 = (i0 + 1) % len(pal)
    f = smooth(0.3, 0.7, t - np.floor(t))[..., None]
    col = pal[i0] * (1.0 - f) + pal[i1] * f
    # veias brancas (onde o pano ficou dobrado e a tinta não entrou)
    r = 1.0 - np.abs(2.0 * warp(fbm(n, scale * 0.35, seed + 13), (v - 0.5) * 40.0, (v - 0.5) * 40.0) - 1.0)
    vein = np.clip((r - 0.86) / 0.14, 0.0, 1.0) ** 1.5
    col = col + (np.array([250, 248, 245], np.float32) - col) * (0.75 * vein)[..., None]
    # tinta mais forte e mais fraca
    col *= (0.9 + 0.16 * fbm(n, 40.0, seed + 21))[..., None]
    return col


def camo(n, base, layers, seed, scale=70.0):
    """camuflado: camadas de manchas recortadas de ruído (borda de 1 px)"""
    col = np.zeros((n, n, 3), np.float32) + np.array(base, np.float32)
    for i, (c, th) in enumerate(layers):
        f = fbm(n, scale, seed + i * 7, oct=3)
        f = warp(f, (fbm(n, scale, seed + 50 + i) - 0.5) * 30, (fbm(n, scale, seed + 70 + i) - 0.5) * 30)
        m = np.clip((f - th) * 40.0 + 0.5, 0.0, 1.0)[..., None]
        col = col * (1.0 - m) + np.array(c, np.float32) * m
    return col


def padrao_tiedye():
    n = 512
    col = tiedye(n, [(255, 92, 168), (255, 158, 84), (255, 226, 92), (112, 218, 172), (92, 168, 246), (178, 120, 236)], 11)
    save_tile("padrao_tiedye.png", col * weave(n, 1, 0.04)[..., None])


def padrao_camo_rosa():
    n = 512
    col = camo(n, (246, 172, 204), [((232, 92, 164), 0.52), ((152, 82, 192), 0.58), ((255, 238, 246), 0.62), ((92, 42, 122), 0.66)], 41)
    save_tile("padrao_camo_rosa.png", col * weave(n, 2, 0.05)[..., None])


def padrao_xadrez():
    """xadrez de lenhador vermelho e preto (2 quadrados por repetição), flanela"""
    n = 512
    yy, xx = np.mgrid[0:n, 0:n]
    bx = ((xx // (n // 2)) % 2).astype(np.float32)
    by = ((yy // (n // 2)) % 2).astype(np.float32)
    red = np.array([176, 22, 30], np.float32)
    blk = np.array([24, 18, 22], np.float32)
    tw = (((xx + yy) // 3) % 2).astype(np.float32)          # sarja: fio do urdume ou da trama
    warpc = np.where(bx[..., None] > 0.5, blk, red)
    weftc = np.where(by[..., None] > 0.5, blk, red)
    col = np.where(tw[..., None] > 0.5, warpc, weftc)
    col = gblur(col, 1.2)
    fuzz = 1.0 + 0.1 * (fbm(n, 6.0, 5, oct=2) - 0.5) + 0.05 * (np.random.default_rng(3).standard_normal((n, n)))
    save_tile("padrao_xadrez.png", col * fuzz[..., None])


def _rand_doodle(rnd, im, x, y, s, color):
    d = ImageDraw.Draw(im)
    k = rnd.randint(0, 4)
    w = max(2, int(s * 0.1))
    if k == 0:      # coroa
        d.line([(x, y + s * 0.6), (x, y), (x + s * 0.3, y + s * 0.35), (x + s * 0.5, y - s * 0.1), (x + s * 0.7, y + s * 0.35),
                (x + s, y), (x + s, y + s * 0.6), (x, y + s * 0.6)], fill=color, width=w, joint="curve")
    elif k == 1:    # estrela
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = s * (0.5 if i % 2 == 0 else 0.22)
            pts.append((x + s * 0.5 + math.cos(a) * r, y + s * 0.5 + math.sin(a) * r))
        d.line(pts + [pts[0]], fill=color, width=w, joint="curve")
    elif k == 2:    # seta
        d.line([(x, y + s * 0.5), (x + s, y + s * 0.5)], fill=color, width=w)
        d.line([(x + s * 0.65, y + s * 0.2), (x + s, y + s * 0.5), (x + s * 0.65, y + s * 0.8)], fill=color, width=w, joint="curve")
    elif k == 3:    # coração
        pts = []
        for i in range(40):
            t = i / 40 * math.tau
            px = 16 * math.sin(t) ** 3
            py = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
            pts.append((x + s * 0.5 + px * s / 34, y + s * 0.45 + py * s / 34))
        d.line(pts + [pts[0]], fill=color, width=w, joint="curve")
    else:           # carinha
        d.ellipse([x, y, x + s, y + s], outline=color, width=w)
        d.ellipse([x + s * 0.28, y + s * 0.3, x + s * 0.38, y + s * 0.45], fill=color)
        d.ellipse([x + s * 0.62, y + s * 0.3, x + s * 0.72, y + s * 0.45], fill=color)
        d.arc([x + s * 0.22, y + s * 0.35, x + s * 0.78, y + s * 0.8], 20, 160, fill=color, width=w)


def wall_of_tags(n, bg, seed, ink, colors, words=8, tags=7, splats=9, bubbles=4, doodles=8, scale=1.0):
    """pano todo pichado (repete): palavras de pichação, tags, respingos com escorrido, letrinhas gordas e rabiscos"""
    rnd = random.Random(seed)
    items = []

    def add(layer_fn, x, y):
        items.append((layer_fn, x, y))

    for i in range(splats):
        c = rnd.choice(colors)
        r = rnd.uniform(14, 34) * scale
        sd = rnd.randint(0, 9999)
        dl = [(rnd.uniform(-0.6, 0.6), rnd.uniform(1.5, 4.0)) for _ in range(rnd.randint(0, 3))]
        def lay(im, x, y, c=c, r=r, sd=sd, dl=dl):
            splat(im, x, y, r, c, sd)
            d = ImageDraw.Draw(im)
            for ox, L in dl:
                drip(d, x + ox * r, y, L * r, max(2, r * 0.16), c)
        add(lay, rnd.uniform(0, n), rnd.uniform(0, n))
    for i in range(words):
        c = ink if rnd.random() < 0.75 else rnd.choice(colors)
        h = rnd.uniform(46, 84) * scale
        nl = rnd.randint(3, 6)
        sd = rnd.randint(0, 9999)
        add(lambda im, x, y, c=c, h=h, nl=nl, sd=sd: pixo_word(ImageDraw.Draw(im), x, y, h, nl, c, sd), rnd.uniform(0, n), rnd.uniform(0, n))
    for i in range(tags):
        c = rnd.choice(colors + [ink])
        s = rnd.uniform(34, 58) * scale
        sd = rnd.randint(0, 9999)
        add(lambda im, x, y, c=c, s=s, sd=sd: tag_curve(ImageDraw.Draw(im), x, y, s, c, sd), rnd.uniform(0, n), rnd.uniform(0, n))
    for i in range(doodles):
        c = rnd.choice(colors + [ink])
        s = rnd.uniform(26, 44) * scale
        sd = rnd.randint(0, 9999)
        add(lambda im, x, y, c=c, s=s, sd=sd: _rand_doodle(random.Random(sd), im, x, y, s, c), rnd.uniform(0, n), rnd.uniform(0, n))
    words2 = ["OI", "UAU", "DZ", "ZAP", "TOP", "VAI"]
    for i in range(bubbles):
        c = rnd.choice(colors)
        wimg = bubble_word(rnd.choice(words2), 64 * scale, c, seed=rnd.randint(0, 999), tilt=10, depth=0.08, shine=True)
        add(lambda im, x, y, wimg=wimg: over(im, wimg, (int(x), int(y))), rnd.uniform(0, n), rnd.uniform(0, n))
    rnd.shuffle(items)
    return tiled_draw(n, bg, items)


def padrao_pichado():
    n = 1024
    im = wall_of_tags(n, (236, 232, 222, 255), 77, (18, 18, 22),
                      [(236, 52, 140), (40, 190, 90), (40, 120, 230), (250, 150, 30), (140, 70, 220), (230, 40, 40)],
                      words=17, tags=13, splats=15, bubbles=7, doodles=16, scale=1.12)
    col = np.asarray(im.convert("RGB"), np.float32)
    save_tile("padrao_pichado.png", col * weave(n, 4, 0.04)[..., None])


def denim(n, base, light, seed, fade=0.5):
    """sarja de algodão (jeans): urdume azul e trama clara na diagonal, fios irregulares e manchas de lavagem"""
    yy, xx = np.mgrid[0:n, 0:n]
    tw = (((xx + yy) // 2) % 3 == 0).astype(np.float32)
    slub = pnoise(n, 3.0, seed)[:, :1].repeat(n, 1).T * 0.6 + pnoise(n, 2.0, seed + 1) * 0.4    # fios mais grossos (verticais)
    wash = fbm(n, 90.0, seed + 2, oct=3)
    base = np.array(base, np.float32)
    light = np.array(light, np.float32)
    k = np.clip(fade * smooth(0.35, 0.8, wash) + 0.22 * (slub - 0.5), 0.0, 1.0)[..., None]
    col = base * (1.0 - k) + light * k
    weft = np.array([228, 230, 235], np.float32)
    col = col * (1.0 - 0.28 * tw[..., None]) + weft * 0.28 * tw[..., None]
    return gblur(col, 0.6)


def tecido_jeans_claro():
    save_tile("tecido_jeans_claro.png", denim(512, (104, 138, 186), (156, 184, 220), 31, 0.38))


def tecido_respingo():
    n = 512
    base = denim(n, (108, 142, 190), (178, 202, 230), 61, 0.8)
    im = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    rnd = random.Random(8)
    cols = [(240, 60, 150), (255, 214, 40), (60, 200, 100), (250, 120, 30), (250, 250, 250), (150, 80, 230)]
    items = []
    for i in range(15):
        c = rnd.choice(cols)
        r = rnd.uniform(10, 25)
        sd = rnd.randint(0, 9999)
        items.append((lambda im2, x, y, c=c, r=r, sd=sd: splat(im2, x, y, r, c, sd, drops=10), rnd.uniform(0, n), rnd.uniform(0, n)))
    for i in range(36):        # gotinhas soltas
        c = rnd.choice(cols)
        r = rnd.uniform(1.6, 4.2)
        items.append((lambda im2, x, y, c=c, r=r: ImageDraw.Draw(im2).ellipse([x - r, y - r, x + r, y + r], fill=c), rnd.uniform(0, n), rnd.uniform(0, n)))
    for fn, x, y in items:
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                fn(im, x + ox, y + oy)
    save_tile("tecido_respingo.png", np.asarray(im.convert("RGB"), np.float32))


def tecido_camo_urbano():
    n = 512
    col = camo(n, (132, 136, 142), [((92, 104, 126), 0.5), ((64, 68, 76), 0.57), ((176, 178, 182), 0.62), ((36, 38, 44), 0.68)], 91, 60.0)
    save_tile("tecido_camo_urbano.png", col * weave(n, 5, 0.06)[..., None])


def tecido_xadrez_madras():
    """xadrez colorido de bermuda (listras de larguras diferentes nos dois sentidos, sarja misturando as cores)"""
    n = 512
    seq = [((32, 48, 104), 40), ((236, 236, 228), 8), ((192, 42, 48), 26), ((242, 200, 62), 10), ((192, 42, 48), 26),
           ((236, 236, 228), 8), ((32, 48, 104), 40), ((44, 124, 84), 22), ((242, 200, 62), 6), ((44, 124, 84), 22)]
    tot = sum(w for _, w in seq)
    line = []
    for c, w in seq:
        line += [c] * w
    line = np.array(line, np.float32)
    idx = (np.arange(n) * tot // n) % tot
    warpc = line[idx][None, :, :].repeat(n, 0)
    weftc = line[idx][:, None, :].repeat(n, 1)
    yy, xx = np.mgrid[0:n, 0:n]
    tw = ((((xx + yy) // 2) % 2) == 0)[..., None]
    col = np.where(tw, warpc, weftc) * 0.55 + (warpc + weftc) * 0.225
    col = gblur(col, 0.8)
    save_tile("tecido_xadrez_madras.png", col * weave(n, 6, 0.05)[..., None])


def tecido_liso(name, c, seed):
    n = 256
    col = np.zeros((n, n, 3), np.float32) + np.array(c, np.float32)
    col *= (0.94 + 0.08 * fbm(n, 30.0, seed, oct=3))[..., None]
    save_tile(name, col * weave(n, seed, 0.05)[..., None])


def tecido_tiedye_azul():
    n = 512
    col = tiedye(n, [(40, 70, 190), (90, 160, 240), (120, 60, 200), (30, 170, 190), (200, 220, 250)], 23, 2.6, 80.0)
    save_tile("tecido_tiedye_azul.png", col * weave(n, 7, 0.05)[..., None])


def tecido_pichado():
    n = 1024
    base = denim(n, (34, 34, 40), (62, 62, 70), 71, 0.6)
    bg = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    im = wall_of_tags(n, (0, 0, 0, 0), 99, (236, 236, 232),
                      [(255, 70, 160), (90, 230, 120), (70, 170, 255), (255, 200, 40)],
                      words=10, tags=8, splats=8, bubbles=3, doodles=10, scale=1.1)
    bg.alpha_composite(im)
    save_tile("tecido_pichado.png", np.asarray(bg.convert("RGB"), np.float32))


# ---------------------------------------------------------------- estampas (desenhos de adesivo, traço preto grosso)
U = P / 100.0           # 1 % do painel
OWL = 0.9 * U           # contorno


def q(x, y):
    return (x * U, y * U)


def Q(L):
    return [q(x, y) for x, y in L]


def box(x0, y0, x1, y1):
    return [x0 * U, y0 * U, x1 * U, y1 * U]


def ell(d, x, y, rx, ry=None, **kw):
    ry = rx if ry is None else ry
    d.ellipse(box(x - rx, y - ry, x + rx, y + ry), **kw)


def cap(d, a, b, r, fill=255):
    """cápsula (traço grosso com pontas redondas) de a até b, raio r (%)"""
    d.line([q(*a), q(*b)], fill=fill, width=int(2 * r * U))
    ell(d, a[0], a[1], r, fill=fill)
    ell(d, b[0], b[1], r, fill=fill)


def lens(root, ang, L, W, n=16):
    """pena/folha: forma de lente da raiz até a ponta (graus, comprimento e largura em %)"""
    a = math.radians(ang)
    dx, dy = math.cos(a), math.sin(a)
    nx, ny = -dy, dx
    top, bot = [], []
    for i in range(n + 1):
        t = i / n
        w = W * math.sin(math.pi * t) ** 0.8 * (1.0 - 0.35 * t)
        cx, cy = root[0] + dx * L * t, root[1] + dy * L * t
        top.append((cx + nx * w, cy + ny * w))
        bot.append((cx - nx * w, cy - ny * w))
    return Q(top + bot[::-1])


def star4(d, x, y, r, fill):
    d.polygon(Q([(x, y - r), (x + r * 0.22, y - r * 0.22), (x + r, y), (x + r * 0.22, y + r * 0.22), (x, y + r),
                 (x - r * 0.22, y + r * 0.22), (x - r, y), (x - r * 0.22, y - r * 0.22)]), fill=fill)


def star5(x, y, r, rot=0.0):
    pts = []
    for i in range(10):
        a = math.radians(-90 + rot) + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
    return pts


def text_img(txt, size, color, stroke=0, stroke_color=K, spacing=0.0):
    f = font(size)
    d0 = ImageDraw.Draw(Image.new("L", (1, 1)))
    ws = [d0.textlength(ch, font=f) for ch in txt]
    W = int(sum(ws) + spacing * size * (len(txt) - 1) + stroke * 2 + size * 0.2)
    bb = f.getbbox(txt)
    H = int(bb[3] + stroke * 2 + size * 0.2)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x = stroke + size * 0.1
    for ch, w in zip(txt, ws):
        d.text((x, stroke), ch, font=f, fill=color, stroke_width=int(stroke), stroke_fill=stroke_color)
        x += w + spacing * size
    return im.crop(im.getbbox())


def centered(dst, im, cx, cy):
    over(dst, im, (int(cx * U - im.width / 2), int(cy * U - im.height / 2)))


# ---- 1. Spray Neon
def print_spray_neon():
    fr = panel()
    halo = shape(lambda d: d.ellipse(box(8, 16, 92, 74), fill=255)).filter(ImageFilter.GaussianBlur(6 * U))
    over(fr, fill(img(arr(halo) * 0.55), (255, 46, 166)))
    w = bubble_word("ZONA", 32 * U, (158, 255, 44), shadow=(255, 38, 150), seed=5, tilt=7, depth=0.13, drips=9)
    k = 90 * U / w.width
    w = w.resize((int(w.width * k), int(w.height * k)), Image.LANCZOS)
    # coroa amarela torta em cima do Z
    cr = panel()
    cm = shape(lambda d: d.polygon(Q([(10, 22), (11, 9), (15.5, 15), (19, 5.5), (22.5, 15), (27, 9), (28, 22)]), fill=255))
    sticker(cr, cm, (255, 214, 40), K, OWL)
    for cx, cy in ((11, 9), (19, 5.5), (27, 9)):
        m = shape(lambda dd, cx=cx, cy=cy: ell(dd, cx, cy, 1.6, fill=255))
        sticker(cr, m, (255, 255, 255), K, OWL * 0.6)
    cr = cr.rotate(14, resample=Image.BICUBIC, center=q(19, 15))
    over(fr, cr, (0, int(4 * U)))
    over(fr, w, (int((P - w.width) / 2), int(20 * U)))
    splat(fr, 88 * U, 80 * U, 3.6 * U, (255, 46, 166), 3)
    splat(fr, 10 * U, 84 * U, 2.8 * U, (60, 220, 255), 4)
    splat(fr, 84 * U, 16 * U, 2.2 * U, (60, 220, 255), 5)
    d = ImageDraw.Draw(fr)
    for x, y, r in ((6, 30, 2.2), (93, 46, 2.8), (70, 8, 1.8)):
        star4(d, x, y, r, (255, 255, 255))
    bk = panel()
    t = bubble_word("DZ", 11 * U, (255, 46, 166), shadow=(40, 200, 255), seed=8, tilt=6, depth=0.12, drips=3)
    centered(bk, t, 50, 15)
    return fr, bk


# ---- 2. Gato no Espaço
def print_gato_espaco():
    fr = panel()
    d = ImageDraw.Draw(fr)
    rnd = random.Random(12)
    for x, y, r in ((12, 14, 2.6), (24, 6, 1.6), (90, 46, 2.2), (8, 50, 1.8), (92, 72, 2.6), (70, 4, 1.4), (10, 78, 1.4), (36, 4, 1.0)):
        star4(d, x, y, r, (255, 236, 140))
    for _ in range(26):
        x, y = rnd.uniform(3, 97), rnd.uniform(3, 97)
        if 26 < x < 76 and 14 < y < 96:
            continue
        ell(d, x, y, rnd.uniform(0.3, 0.6), fill=(255, 255, 255))
    # planeta com anel
    ring = lambda dd, w: dd.ellipse(box(66, 14.5, 94, 25.5), outline=255, width=int(w * U))
    rb = shape(lambda dd: ring(dd, 1.6))
    over(fr, fill(grow(rb, OWL * 0.6), K))
    over(fr, fill(rb, (255, 226, 150)))
    pm = shape(lambda dd: ell(dd, 80, 20, 7.2, fill=255))
    sticker(fr, pm, (240, 132, 60), K, OWL * 0.7)
    band = shape(lambda dd: dd.rectangle(box(70, 18.6, 90, 21.4), fill=255))
    over(fr, fill(ImageChops.multiply(band, pm), (200, 92, 46)))
    front_ring = shape(lambda dd: dd.rectangle(box(60, 20, 100, 30), fill=255))
    rf = ImageChops.multiply(rb, front_ring)
    over(fr, fill(grow(rf, OWL * 0.6), K))
    over(fr, fill(rf, (255, 226, 150)))
    # cabo de segurança (atrás)
    pts = [(36, 78), (28, 84), (20, 82), (14, 88), (8, 94)]
    tm = shape(lambda dd: dd.line(Q(pts), fill=255, width=int(1.4 * U), joint="curve"))
    sticker(fr, tm, (236, 238, 244), K, OWL * 0.6)
    white, gray, orange = (238, 240, 246), (186, 192, 204), (246, 138, 52)
    # braços, pernas e luvas/botas
    for a, b in (((39, 66), (24, 55)), ((61, 66), (74, 74))):
        sticker(fr, shape(lambda dd, a=a, b=b: cap(dd, a, b, 3.8)), white, K, OWL)
    for a, b in (((45, 82), (41, 92)), ((55, 82), (60, 91))):
        sticker(fr, shape(lambda dd, a=a, b=b: cap(dd, a, b, 4.0)), white, K, OWL)
    for x, y, r in ((23.5, 53.5, 3.6), (75, 75, 3.6)):
        sticker(fr, shape(lambda dd, x=x, y=y, r=r: ell(dd, x, y, r, fill=255)), orange, K, OWL)
    for x, y in ((40.5, 93.5), (60.5, 92.5)):
        sticker(fr, shape(lambda dd, x=x, y=y: ell(dd, x, y, 4.6, 2.8, fill=255)), orange, K, OWL)
    # corpo do traje com o painel
    bm = shape(lambda dd: dd.rounded_rectangle(box(35, 59, 65, 86), radius=int(7 * U), fill=255))
    sticker(fr, bm, white, K, OWL)
    sh = shape(lambda dd: dd.rectangle(box(56, 59, 66, 87), fill=255))
    over(fr, fill(img(arr(ImageChops.multiply(sh, bm)) * 0.5), gray))
    pn = shape(lambda dd: dd.rounded_rectangle(box(43, 67, 57, 76), radius=int(1.6 * U), fill=255))
    sticker(fr, pn, (96, 108, 128), K, OWL * 0.5)
    for x, c in ((46.5, (240, 60, 60)), (50, (255, 214, 40)), (53.5, (70, 210, 120))):
        ell(d, x, 71.5, 1.3, fill=c)
    # gola do capacete
    cm = shape(lambda dd: dd.ellipse(box(32, 55, 68, 65), fill=255))
    sticker(fr, cm, gray, K, OWL)
    # capacete (vidro) e o gato dentro
    hm = shape(lambda dd: ell(dd, 50, 39, 22.5, fill=255))
    sticker(fr, hm, (168, 214, 250), K, OWL)
    cat = (250, 150, 62)
    head = Image.new("L", (P, P), 0)
    hd = ImageDraw.Draw(head)
    hd.polygon(Q([(36, 38), (38, 20), (48, 31)]), fill=255)
    hd.polygon(Q([(52, 31), (62, 20), (64, 38)]), fill=255)
    ell(hd, 50, 42, 15.5, 13.0, fill=255)
    head = ImageChops.multiply(head, hm)
    sticker(fr, head, cat, K, OWL * 0.8)
    d = ImageDraw.Draw(fr)
    d.polygon(Q([(39, 34), (39.8, 24.5), (45.5, 31)]), fill=(255, 170, 190))
    d.polygon(Q([(54.5, 31), (60.2, 24.5), (61, 34)]), fill=(255, 170, 190))
    for x in (46, 50, 54):     # listras na testa
        d.line(Q([(x, 30.5), (x + (x - 50) * 0.15, 34.5)]), fill=(206, 104, 36), width=int(1.1 * U))
    ell(d, 50, 48.5, 6.4, 4.2, fill=(255, 244, 232))
    for sx in (-1, 1):
        ell(d, 50 + sx * 5.6, 42, 2.6, 3.4, fill=K)
        ell(d, 50 + sx * 5.6 + 0.8, 40.8, 0.95, fill=(255, 255, 255))
        ell(d, 50 + sx * 9.6, 47.6, 2.0, 1.3, fill=(255, 140, 160))
        for k in range(3):
            d.line(Q([(50 + sx * 7.0, 48.2 + k * 1.3), (50 + sx * 16.5, 46.6 + k * 2.4)]), fill=K, width=int(0.45 * U))
    d.polygon(Q([(48.5, 46.2), (51.5, 46.2), (50, 48.0)]), fill=(240, 96, 130))
    d.arc(box(46.6, 46.8, 50.1, 50.6), 20, 160, fill=K, width=int(0.5 * U))
    d.arc(box(49.9, 46.8, 53.4, 50.6), 20, 160, fill=K, width=int(0.5 * U))
    # brilho do vidro
    gl = shape(lambda dd: dd.arc(box(31, 20, 69, 58), 200, 250, fill=255, width=int(2.0 * U)))
    over(fr, fill(img(arr(gl) * 0.85), (255, 255, 255)))
    ell(d, 63, 25, 1.4, fill=(255, 255, 255))
    bk = panel()
    b = ImageDraw.Draw(bk)
    rb2 = shape(lambda dd: dd.ellipse(box(38, 9.5, 62, 18.5), outline=255, width=int(1.4 * U)))
    over(bk, fill(grow(rb2, OWL * 0.5), K))
    over(bk, fill(rb2, (255, 226, 150)))
    pm2 = shape(lambda dd: ell(dd, 50, 14, 6, fill=255))
    sticker(bk, pm2, (240, 132, 60), K, OWL * 0.6)
    rf2 = ImageChops.multiply(rb2, shape(lambda dd: dd.rectangle(box(30, 14, 70, 22), fill=255)))
    over(bk, fill(grow(rf2, OWL * 0.5), K))
    over(bk, fill(rf2, (255, 226, 150)))
    for x, y, r in ((30, 8, 1.8), (70, 20, 1.4), (34, 22, 1.0), (66, 5, 1.2)):
        star4(b, x, y, r, (255, 236, 140))
    return fr, bk


def palm(d, base, top, wb, wt, fronds, color):
    """coqueiro em silhueta: tronco curvo afinando e folhas caídas com recortes"""
    bx, by = base
    tx, ty = top
    mx, my = (bx + tx) / 2 + (ty - by) * 0.12, (by + ty) / 2
    left, right = [], []
    for i in range(21):
        t = i / 20
        x = (1 - t) ** 2 * bx + 2 * (1 - t) * t * mx + t * t * tx
        y = (1 - t) ** 2 * by + 2 * (1 - t) * t * my + t * t * ty
        w = wb + (wt - wb) * t
        left.append((x - w, y))
        right.append((x + w, y))
    d.polygon(Q(left + right[::-1]), fill=color)
    for ang, L, droop in fronds:
        a = math.radians(ang)
        pts_t, pts_b = [], []
        for i in range(19):
            t = i / 18
            x = tx + math.cos(a) * L * t
            y = ty + math.sin(a) * L * t + droop * t * t
            w = 3.4 * math.sin(math.pi * min(1.0, t * 1.15)) ** 0.7 * (1 - 0.55 * t)
            dxn, dyn = -math.sin(a), math.cos(a)
            notch = 0.55 if i % 2 else 1.0
            pts_t.append((x + dxn * w * notch, y + dyn * w * notch))
            pts_b.append((x - dxn * w * notch, y - dyn * w * notch))
        d.polygon(Q(pts_t + pts_b[::-1]), fill=color)


# ---- 3. Verão Eterno (pôr do sol)
def print_por_do_sol():
    fr = panel()
    sun = shape(lambda d: ell(d, 50, 44, 31, fill=255))
    cut = Image.new("L", (P, P), 255)
    cd = ImageDraw.Draw(cut)
    for i in range(6):
        y = 49 + i * 5.4
        h = 0.7 + i * 0.55
        cd.rectangle(box(0, y, 100, y + h), fill=0)
    sunm = ImageChops.multiply(sun, cut)
    g = gradient_v((P, P), [(0.12, (255, 236, 96)), (0.34, (255, 170, 70)), (0.6, (244, 84, 120)), (0.76, (190, 50, 150))])
    paint(fr, sunm, g)
    d = ImageDraw.Draw(fr)
    for j in range(6):
        y = 77 + j * 2.3
        hw = 27 - j * 4.2
        c = (255, 150, 90) if j % 2 == 0 else (240, 80, 130)
        d.line(Q([(50 - hw, y), (50 + hw, y)]), fill=c, width=int(0.9 * U))
    plum = (48, 16, 58)
    palm(d, (13, 92), (25, 33), 2.6, 1.3, [(-178, 20, 7), (-150, 19, 9), (-118, 14, 6), (-72, 16, 7), (-30, 21, 10), (2, 20, 12), (155, 15, 10)], plum)
    palm(d, (91, 90), (80, 47), 2.2, 1.1, [(-172, 16, 6), (-135, 14, 7), (-88, 12, 5), (-40, 16, 8), (-5, 16, 10), (30, 12, 9)], plum)
    for x, y in ((25.5, 34.5), (23.6, 35.2), (27.2, 35.6), (80.5, 48.4), (78.8, 49.0)):      # cocos
        ell(d, x, y, 1.3, fill=plum)
    t = text_img("VERÃO ETERNO", 9.6 * U, (255, 228, 90), stroke=int(0.5 * U), stroke_color=plum, spacing=0.04)
    sh = text_img("VERÃO ETERNO", 9.6 * U, (236, 64, 132), stroke=int(0.5 * U), stroke_color=(236, 64, 132), spacing=0.04)
    centered(fr, sh, 50.7, 92.6)
    centered(fr, t, 50, 92)
    bk = panel()
    s2 = ImageChops.multiply(shape(lambda dd: ell(dd, 50, 14, 9, fill=255)),
                             shape(lambda dd: [dd.rectangle(box(0, 0, 100, 100), fill=255)] + [dd.rectangle(box(0, 15.5 + i * 2.2, 100, 16.2 + i * 2.6), fill=0) for i in range(4)]))
    paint(bk, s2, gradient_v((P, P), [(0.05, (255, 236, 96)), (0.13, (255, 160, 70)), (0.22, (236, 70, 130))]))
    return fr, bk


# ---- 4. Pizza Voadora
def print_pizza():
    fr = panel()
    wings = Image.new("L", (P, P), 0)
    wd = ImageDraw.Draw(wings)
    for sx in (-1, 1):
        root = (50 + sx * 25, 29)
        for i, (ang, L, W) in enumerate(((-150, 25, 5.2), (-168, 22, 4.8), (176, 18, 4.2), (160, 13, 3.6))):
            a = ang if sx < 0 else 180 - ang
            wd.polygon(lens(root, a, L, W), fill=255)
    sticker(fr, wings, (250, 250, 252), K, OWL)
    d = ImageDraw.Draw(fr)
    for sx in (-1, 1):
        root = (50 + sx * 25, 29)
        for ang, L in ((-159, 18), (172, 16), (168, 11)):
            a = math.radians(ang if sx < 0 else 180 - ang)
            d.line(Q([(root[0] + math.cos(a) * 4, root[1] + math.sin(a) * 4), (root[0] + math.cos(a) * L, root[1] + math.sin(a) * L)]),
                   fill=(170, 176, 190), width=int(0.5 * U))
    cheese = Image.new("L", (P, P), 0)
    cd = ImageDraw.Draw(cheese)
    cd.polygon(Q([(24, 30), (76, 30), (63, 60), (50, 91), (37, 60)]), fill=255)
    for x, y, L in ((30, 40, 9), (35, 52, 6), (70, 40, 8), (65, 52, 7)):     # queijo escorrendo
        cap(cd, (x, y), (x, y + L), 2.1)
    sticker(fr, cheese, (255, 204, 58), K, OWL)
    shade = shape(lambda dd: dd.polygon(Q([(60, 30), (76, 30), (63, 60), (50, 91)]), fill=255))
    over(fr, fill(img(arr(ImageChops.multiply(shade, cheese)) * 0.35), (240, 140, 30)))
    for x, y, r in ((41, 43, 5.4), (58, 47, 5.0), (49, 62, 4.4), (51, 77, 3.0), (36, 33.5, 2.6), (64, 33.5, 2.6)):
        pm = shape(lambda dd, x=x, y=y, r=r: ell(dd, x, y, r, fill=255))
        sticker(fr, pm, (206, 44, 40), K, OWL * 0.55)
        for k in range(3):
            a = k * 2.1 + x
            ell(d, x + math.cos(a) * r * 0.45, y + math.sin(a) * r * 0.45, r * 0.15, fill=(150, 24, 28))
    for x, y, a in ((45, 54, 30), (56, 66, -20), (40, 37, 70)):
        lm = shape(lambda dd, x=x, y=y, a=a: dd.polygon(lens((x, y), a, 4.2, 1.4, 8), fill=255))
        sticker(fr, lm, (70, 160, 70), K, OWL * 0.4)
    crust = shape(lambda dd: dd.rounded_rectangle(box(21, 24, 79, 33), radius=int(4.5 * U), fill=255))
    sticker(fr, crust, (196, 116, 52), K, OWL)
    hl = shape(lambda dd: dd.rounded_rectangle(box(24, 25.2, 76, 28.0), radius=int(1.4 * U), fill=255))
    over(fr, fill(hl, (232, 160, 88)))
    for x in (30, 40, 60, 70):
        ell(d, x, 30.2, 0.6, fill=(150, 80, 36))
    for y in (70, 76, 82):          # riscos de velocidade
        d.line(Q([(14 + (y - 70) * 0.4, y), (28 + (y - 70) * 0.4, y - 4)]), fill=(255, 255, 255), width=int(1.0 * U))
        d.line(Q([(72 - (y - 70) * 0.4, y - 4), (86 - (y - 70) * 0.4, y)]), fill=(255, 255, 255), width=int(1.0 * U))
    for x, y, r in ((12, 18, 2.4), (88, 16, 2.0), (90, 60, 1.6)):
        star4(d, x, y, r, (255, 255, 255))
    bk = panel()
    c2 = shape(lambda dd: dd.polygon(Q([(43, 8), (57, 8), (50, 24)]), fill=255))
    sticker(bk, c2, (255, 204, 58), K, OWL * 0.6)
    k2 = shape(lambda dd: dd.rounded_rectangle(box(42, 6, 58, 9.5), radius=int(1.5 * U), fill=255))
    sticker(bk, k2, (196, 116, 52), K, OWL * 0.6)
    b = ImageDraw.Draw(bk)
    ell(b, 48.5, 12.5, 1.6, fill=(206, 44, 40))
    ell(b, 51.5, 16.5, 1.3, fill=(206, 44, 40))
    return fr, bk


# ---- 5. Dino no Skate
def print_dino():
    fr = panel()
    d = ImageDraw.Draw(fr)
    for y in (64, 70, 76):
        d.line(Q([(1, y), (9, y)]), fill=(255, 255, 255), width=int(1.0 * U))
    deck = shape(lambda dd: dd.polygon(Q([(12, 80), (16, 83), (84, 83), (88, 80), (90, 81.2), (86, 86.4), (14, 86.4), (10, 81.2)]), fill=255))
    for x in (28, 72):
        sticker(fr, shape(lambda dd, x=x: dd.polygon(Q([(x - 3.6, 86), (x + 3.6, 86), (x + 2.2, 89.4), (x - 2.2, 89.4)]), fill=255)), (150, 154, 162), K, OWL * 0.5)
        sticker(fr, shape(lambda dd, x=x: ell(dd, x, 91.2, 3.4, fill=255)), (244, 232, 196), K, OWL * 0.7)
        ell(d, x, 91.2, 1.2, fill=(150, 154, 162))
    sticker(fr, deck, (58, 60, 70), K, OWL)
    over(fr, fill(shape(lambda dd: dd.rectangle(box(22, 84.2, 78, 85.4), fill=255)), (246, 72, 60)))
    green, dark, belly, spike = (98, 198, 96), (58, 148, 70), (196, 232, 144), (252, 196, 52)
    sp = Image.new("L", (P, P), 0)
    sd = ImageDraw.Draw(sp)
    for x, y, a in ((19, 55, 200), (26, 49, 215), (33, 44.5, 235), (41, 41.5, 250), (49, 41, 265), (57, 39, 290), (62, 31.5, 300)):
        r = math.radians(a)
        sd.polygon(Q([(x + math.cos(r + 1.4) * 3.0, y + math.sin(r + 1.4) * 3.0), (x + math.cos(r) * 5.0, y + math.sin(r) * 5.0),
                      (x + math.cos(r - 1.4) * 3.0, y + math.sin(r - 1.4) * 3.0)]), fill=255)
    sticker(fr, sp, spike, K, OWL * 0.8)
    for a, b in (((38, 66), (36.5, 78.5)), ((54, 67), (57, 78.5))):
        sticker(fr, shape(lambda dd, a=a, b=b: cap(dd, a, b, 4.3)), dark, K, OWL)
    for x in (36.5, 57.5):
        sticker(fr, shape(lambda dd, x=x: ell(dd, x, 80.2, 5.2, 2.4, fill=255)), dark, K, OWL * 0.8)
    body = Image.new("L", (P, P), 0)
    bd = ImageDraw.Draw(body)
    ell(bd, 46, 58, 20.5, 14.5, fill=255)
    bd.polygon(Q([(29, 51), (19, 55), (10, 60), (4, 64), (9, 65.6), (18, 66.4), (28, 69), (34, 66)]), fill=255)
    bd.polygon(Q([(55, 47), (61, 35), (71, 37), (66, 53)]), fill=255)
    ell(bd, 68, 31, 12, 9.6, fill=255)
    ell(bd, 78.5, 33.5, 8.4, 6.2, fill=255)
    sticker(fr, body, green, K, OWL)
    bl = shape(lambda dd: ell(dd, 50, 62, 12.5, 9.5, fill=255))
    over(fr, fill(ImageChops.multiply(bl, body), belly))
    d = ImageDraw.Draw(fr)
    for k in range(4):
        d.arc(box(39, 55 + k * 3.0, 61, 69 + k * 3.0), 200, 340, fill=(150, 196, 110), width=int(0.5 * U))
    for x, y, r in ((40, 54, 1.4), (35, 59, 1.0), (60, 56, 1.1), (24, 61, 0.9)):
        ell(d, x, y, r, fill=dark)
    # boca aberta, dentes, olho, narina
    jaw = shape(lambda dd: ell(dd, 75, 40.5, 8.6, 4.4, fill=255))
    sticker(fr, jaw, green, K, OWL * 0.8)
    mouth = shape(lambda dd: dd.polygon(Q([(65.5, 37.6), (86.2, 36.4), (84, 39.8), (68, 40.6)]), fill=255))
    sticker(fr, mouth, (150, 30, 40), K, OWL * 0.5)
    d = ImageDraw.Draw(fr)
    for i in range(6):
        x = 68 + i * 2.9
        d.polygon(Q([(x, 37.4 - i * 0.05), (x + 1.8, 37.3 - i * 0.05), (x + 0.9, 39.0)]), fill=(255, 255, 255))
    for i in range(3):
        x = 71 + i * 3.6
        d.polygon(Q([(x, 40.4), (x + 1.6, 40.3), (x + 0.8, 38.9)]), fill=(255, 255, 255))
    ell(d, 67.5, 28.5, 3.3, fill=K)
    ell(d, 67.5, 28.5, 2.7, fill=(255, 255, 255))
    ell(d, 68.4, 29.0, 1.5, fill=K)
    ell(d, 68.9, 28.4, 0.5, fill=(255, 255, 255))
    ell(d, 84, 31.4, 0.8, 0.55, fill=K)
    # bracinho
    sticker(fr, shape(lambda dd: cap(dd, (60, 52), (65.5, 55.5), 1.7)), green, K, OWL * 0.6)
    # boné virado para trás
    capm = ImageChops.multiply(shape(lambda dd: ell(dd, 66, 24.5, 9.5, 6.2, fill=255)),
                               shape(lambda dd: dd.rectangle(box(0, 0, 100, 25.5), fill=255)))
    brim = shape(lambda dd: dd.polygon(Q([(58.5, 23.5), (48.5, 26.0), (48.8, 27.6), (59.5, 26.2)]), fill=255))
    sticker(fr, brim, (196, 30, 36), K, OWL * 0.6)
    sticker(fr, capm, (226, 42, 46), K, OWL * 0.8)
    ell(ImageDraw.Draw(fr), 66, 18.6, 1.1, fill=(255, 255, 255))
    bk = panel()
    dk = shape(lambda dd: dd.polygon(Q([(32, 12), (34, 14), (66, 14), (68, 12), (69, 12.8), (67, 16), (33, 16), (31, 12.8)]), fill=255))
    sticker(bk, dk, (58, 60, 70), K, OWL * 0.6)
    for x in (40, 60):
        sticker(bk, shape(lambda dd, x=x: ell(dd, x, 18.4, 1.9, fill=255)), (244, 232, 196), K, OWL * 0.5)
    return fr, bk


# ---- 6. Raio
def print_raio():
    fr = panel()
    bolt = [(60, 6), (26, 54), (46, 54), (33, 95), (76, 40), (55, 40), (72, 6)]
    bm = shape(lambda d: d.polygon(Q(bolt), fill=255))
    sm = shape(lambda d: d.polygon(Q([(x + 3.0, y + 2.4) for x, y in bolt]), fill=255))
    sticker(fr, sm, (236, 110, 30), K, OWL)
    sticker(fr, bm, (255, 214, 36), K, OWL)
    hl = shape(lambda d: d.polygon(Q([(60.5, 9), (31, 51.5), (35, 51.5), (63, 9)]), fill=255))
    over(fr, fill(ImageChops.multiply(hl, bm.filter(ImageFilter.MinFilter(5))), (255, 250, 210)))
    d = ImageDraw.Draw(fr)
    for x0, y0, x1, y1 in ((20, 40, 12, 36), (18, 48, 9, 49), (40, 96, 46, 100), (80, 36, 89, 31), (82, 44, 91, 46), (76, 6, 84, 2)):
        d.line(Q([(x0, y0), (x1, y1)]), fill=(255, 214, 36), width=int(1.2 * U))
    for x, y, r in ((12, 20, 2.6), (88, 64, 2.2), (22, 82, 1.8)):
        star4(d, x, y, r, (255, 240, 170))
    bk = panel()
    b2 = [(x * 0.24 + 38, y * 0.24 + 3) for x, y in bolt]
    sticker(bk, shape(lambda dd: dd.polygon(Q([(x + 0.8, y + 0.6) for x, y in b2]), fill=255)), (236, 110, 30), K, OWL * 0.5)
    sticker(bk, shape(lambda dd: dd.polygon(Q(b2), fill=255)), (255, 214, 36), K, OWL * 0.5)
    return fr, bk


# ---- 7. Olho que Pinga
def eye_mask(cx, cy, w, h):
    pts = []
    for i in range(41):
        t = i / 40
        x = cx - w + 2 * w * t
        pts.append((x, cy - h * math.sin(math.pi * t) ** 0.9))
    for i in range(41):
        t = 1 - i / 40
        x = cx - w + 2 * w * t
        pts.append((x, cy + h * 0.8 * math.sin(math.pi * t) ** 0.9))
    return pts


def print_olho():
    fr = panel()
    halo = shape(lambda d: ell(d, 50, 44, 42, 30, fill=255)).filter(ImageFilter.GaussianBlur(5 * U))
    over(fr, fill(img(arr(halo) * 0.7), (120, 230, 60)))
    rnd = random.Random(21)
    d = ImageDraw.Draw(fr)
    purple = (138, 52, 214)
    for x, L in ((36, 26), (44, 38), (53, 20), (60, 32), (66, 16)):        # tinta escorrendo de baixo do olho
        drip(d, x * U, 52 * U, L * U, 1.5 * U + OWL * 1.6, K)
    for x, L in ((36, 26), (44, 38), (53, 20), (60, 32), (66, 16)):
        drip(d, x * U, 52 * U, L * U, 1.5 * U, purple)
    em = shape(lambda dd: dd.polygon(Q(eye_mask(50, 44, 38, 22)), fill=255))
    sticker(fr, em, (252, 252, 250), K, OWL * 1.2)
    iris = shape(lambda dd: ell(dd, 50, 44, 15.5, fill=255))
    iris = ImageChops.multiply(iris, em)
    yy, xx = np.mgrid[0:P, 0:P]
    rr = np.sqrt((xx - 50 * U) ** 2 + (yy - 44 * U) ** 2) / (15.5 * U)
    ang = np.arctan2(yy - 44 * U, xx - 50 * U)
    streak = 0.5 + 0.5 * np.sin(ang * 23.0 + np.sin(ang * 7.0) * 2.0)
    c0 = np.array([196, 120, 255], np.float32)
    c1 = np.array([70, 18, 130], np.float32)
    t = np.clip(rr, 0, 1)[..., None]
    col = c0 * (1 - t) + c1 * t
    col = col * (0.82 + 0.3 * streak[..., None] * (0.3 + 0.7 * t))
    col = np.where(rr[..., None] > 0.9, np.array([40, 8, 80], np.float32), col)
    paint(fr, iris, Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), "RGB"))
    d = ImageDraw.Draw(fr)
    ell(d, 50, 44, 6.8, fill=K)
    ell(d, 45.0, 38.5, 3.4, fill=(255, 255, 255))
    ell(d, 55.5, 49.5, 1.6, fill=(255, 255, 255))
    for i in range(8):           # cílios
        t = 0.1 + i * 0.8 / 7
        x = 50 - 38 + 76 * t
        y = 44 - 22 * math.sin(math.pi * t) ** 0.9
        a = math.radians(-90 + (t - 0.5) * 110)
        d.line(Q([(x, y), (x + math.cos(a) * 7.5, y + math.sin(a) * 7.5)]), fill=K, width=int(1.6 * U))
    for x, y, r, c in ((10, 80, 3.0, (120, 230, 60)), (90, 76, 2.6, purple), (86, 12, 2.0, (120, 230, 60)), (14, 14, 1.6, purple)):
        splat(fr, x * U, y * U, r * U, c, rnd.randint(0, 99))
    bk = panel()
    e2 = shape(lambda dd: dd.polygon(Q(eye_mask(50, 13, 11, 6.4)), fill=255))
    sticker(bk, e2, (252, 252, 250), K, OWL * 0.6)
    b = ImageDraw.Draw(bk)
    ell(b, 50, 13, 4.4, fill=purple)
    ell(b, 50, 13, 2.0, fill=K)
    ell(b, 48.6, 11.6, 0.9, fill=(255, 255, 255))
    drip(b, 47 * U, 17 * U, 7 * U, 0.8 * U, purple)
    drip(b, 52.5 * U, 17 * U, 4 * U, 0.8 * U, purple)
    return fr, bk


# ---- 8. Fita K7
def print_k7():
    fr = panel()
    brown, cream = (96, 58, 36), (240, 232, 210)
    # fita solta (atrás e na frente)
    rib = [(46, 72), (44, 80), (36, 86), (26, 84), (24, 90), (34, 96), (52, 92), (64, 86), (76, 90), (86, 96)]
    def smooth_pts(pts, it=3):
        for _ in range(it):
            q2 = [pts[0]]
            for i in range(len(pts) - 1):
                p0, p1 = pts[i], pts[i + 1]
                q2.append((0.75 * p0[0] + 0.25 * p1[0], 0.75 * p0[1] + 0.25 * p1[1]))
                q2.append((0.25 * p0[0] + 0.75 * p1[0], 0.25 * p0[1] + 0.75 * p1[1]))
            q2.append(pts[-1])
            pts = q2
        return pts
    rm = shape(lambda d: d.line(Q(smooth_pts(rib)), fill=255, width=int(1.6 * U), joint="curve"))
    sticker(fr, rm, brown, K, OWL * 0.6)
    body = shape(lambda d: d.rounded_rectangle(box(10, 22, 90, 74), radius=int(4 * U), fill=255))
    sticker(fr, body, cream, K, OWL)
    d = ImageDraw.Draw(fr)
    lab = shape(lambda dd: dd.rounded_rectangle(box(16, 27, 84, 52), radius=int(1.6 * U), fill=255))
    sticker(fr, lab, (252, 250, 244), K, OWL * 0.4)
    d.rectangle(box(16.5, 27.5, 83.5, 31.5), fill=(246, 140, 50))
    d.rectangle(box(16.5, 31.5, 83.5, 34.0), fill=(40, 168, 170))
    t = text_img("MIXTAPE", 8.6 * U, K, spacing=0.05)
    centered(fr, t, 50, 41.2)
    d = ImageDraw.Draw(fr)
    d.line(Q([(22, 48.5), (78, 48.5)]), fill=(200, 196, 190), width=int(0.4 * U))
    win = shape(lambda dd: dd.rounded_rectangle(box(28, 53, 72, 66), radius=int(4 * U), fill=255))
    sticker(fr, win, (44, 38, 44), K, OWL * 0.5)
    d.rectangle(box(36, 56.5, 64, 62.5), fill=brown)
    for cx in (37, 63):
        ell(d, cx, 59.5, 5.2, fill=K)
        ell(d, cx, 59.5, 4.4, fill=(250, 250, 248))
        ell(d, cx, 59.5, 2.0, fill=K)
        for k in range(6):
            a = k * math.pi / 3
            d.polygon(Q([(cx + math.cos(a - 0.25) * 1.9, 59.5 + math.sin(a - 0.25) * 1.9), (cx + math.cos(a) * 2.7, 59.5 + math.sin(a) * 2.7),
                         (cx + math.cos(a + 0.25) * 1.9, 59.5 + math.sin(a + 0.25) * 1.9)]), fill=(250, 250, 248))
    bot = shape(lambda dd: dd.polygon(Q([(26, 74), (30, 67), (70, 67), (74, 74)]), fill=255))
    sticker(fr, bot, (214, 206, 186), K, OWL * 0.5)
    d = ImageDraw.Draw(fr)
    for x in (35, 43, 57, 65):
        ell(d, x, 70.8, 1.1, fill=K)
    for x, y in ((14, 25.5), (86, 25.5), (14, 70.5), (86, 70.5), (50, 70.8)):
        ell(d, x, y, 1.3, fill=(170, 166, 156))
        d.line(Q([(x - 0.9, y), (x + 0.9, y)]), fill=K, width=int(0.35 * U))
    for x, y, r in ((8, 10, 2.2), (92, 12, 1.8), (90, 84, 2.0)):
        star4(d, x, y, r, (255, 236, 200))
    bk = panel()
    t2 = text_img("LADO B", 8 * U, cream, spacing=0.08)
    centered(bk, t2, 50, 13)
    return fr, bk


# ---- 9. Bora!
def print_bora():
    fr = panel()
    bub = Image.new("L", (P, P), 0)
    bd = ImageDraw.Draw(bub)
    bd.rounded_rectangle(box(12, 26, 88, 66), radius=int(14 * U), fill=255)
    bd.polygon(Q([(28, 60), (18, 80), (42, 63)]), fill=255)
    sticker(fr, bub, (252, 252, 250), K, OWL * 1.1)
    t = text_img("BORA!", 26 * U, K, spacing=0.03)
    t = t.rotate(5, resample=Image.BICUBIC, expand=True)
    centered(fr, t, 50, 45.5)
    for x, y, r, a in ((88, 22, 6.0, 10), (10, 30, 4.0, -12), (84, 74, 3.2, 20)):
        sm = shape(lambda dd, x=x, y=y, r=r, a=a: dd.polygon(Q(star5(x, y, r, a)), fill=255))
        sticker(fr, sm, (255, 214, 40), K, OWL * 0.8)
    return fr, panel()


# ---------------------------------------------------------------- o que gerar
ESTAMPAS = {            # nome -> (desenho, semente do desgaste, quanto gasta)
    "spray_neon": (print_spray_neon, 101, 0.04),
    "gato_espaco": (print_gato_espaco, 102, 0.03),
    "por_do_sol": (print_por_do_sol, 103, 0.04),
    "pizza": (print_pizza, 104, 0.03),
    "dino": (print_dino, 105, 0.03),
    "raio": (print_raio, 106, 0.04),
    "olho": (print_olho, 107, 0.035),
    "k7": (print_k7, 108, 0.035),
    "bora": (print_bora, 109, 0.03),
}
TEXTURAS = {
    "padrao_tiedye": padrao_tiedye,
    "padrao_camo_rosa": padrao_camo_rosa,
    "padrao_xadrez": padrao_xadrez,
    "padrao_pichado": padrao_pichado,
    "tecido_jeans_claro": tecido_jeans_claro,
    "tecido_respingo": tecido_respingo,
    "tecido_camo_urbano": tecido_camo_urbano,
    "tecido_xadrez_madras": tecido_xadrez_madras,
    "tecido_vermelho": lambda: tecido_liso("tecido_vermelho.png", (186, 30, 36), 81),
    "tecido_limao": lambda: tecido_liso("tecido_limao.png", (186, 226, 44), 83),
    # roupa de iniciante (scripts/outfit.gd BASE_PANTS): bermuda lisa azul-marinho
    "tecido_basico": lambda: tecido_liso("tecido_basico.png", (40, 50, 80), 85),
    "tecido_tiedye_azul": tecido_tiedye_azul,
    "tecido_pichado": tecido_pichado,
}


def main(names):
    for n in names or (list(ESTAMPAS) + list(TEXTURAS)):
        if n in ESTAMPAS:
            fn, seed, wear = ESTAMPAS[n]
            fr, bk = fn()
            save_print(n, fr, bk, seed, wear)
        elif n in TEXTURAS:
            TEXTURAS[n]()
        else:
            sys.exit("não conheço: " + n)


if __name__ == "__main__":
    main(sys.argv[1:])
