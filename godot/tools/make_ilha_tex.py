#!/usr/bin/env python3
"""Texturas da ILHA DE ESPERA, todas feitas aqui em código (numpy + PIL), nada baixado.

    python3 tools/make_ilha_tex.py            (de dentro da pasta godot/)

Saída em assets/ilha/tex/: cor (*_c.jpg / *_c.png com alfa) e relevo (*_n.png, normal no padrão do Godot: verde = para cima).
Todas repetem sem emenda (as bordas casam), menos as que têm alfa (folha, capim, flores).
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ilha", "tex")
os.makedirs(OUT, exist_ok=True)


# ---------------------------------------------------------------- ruídos que repetem
def spec(size, beta, rng, lo=1.0, hi=None, aspect=(1.0, 1.0)):
    """ruído espectral (1/f^beta) que repete nas bordas; lo/hi = faixa de frequências (ciclos por textura)"""
    h, w = (size, size) if isinstance(size, int) else size
    wn = rng.normal(size=(h, w))
    F = np.fft.fft2(wn)
    ky = np.fft.fftfreq(h)[:, None] * h * aspect[1]
    kx = np.fft.fftfreq(w)[None, :] * w * aspect[0]
    k = np.sqrt(kx * kx + ky * ky)
    filt = np.zeros_like(k)
    m = k >= lo
    if hi is not None:
        m &= k <= hi
    filt[m] = k[m] ** (-beta / 2.0)
    n = np.real(np.fft.ifft2(F * filt))
    n -= n.mean()
    s = n.std()
    return n / (s if s > 0 else 1.0)


def norm01(a, lo=None, hi=None):
    lo = a.min() if lo is None else lo
    hi = a.max() if hi is None else hi
    return np.clip((a - lo) / max(hi - lo, 1e-9), 0.0, 1.0)


def blur(a, r):
    """desfoque gaussiano que repete (FFT)"""
    h, w = a.shape
    ky = np.fft.fftfreq(h)[:, None]
    kx = np.fft.fftfreq(w)[None, :]
    g = np.exp(-2.0 * (np.pi ** 2) * (r ** 2) * (kx * kx + ky * ky))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def voronoi(size, n, rng, jitter=0.9, aspect=1.0):
    """células (repete): n x n células com um ponto cada. Devolve F1, F2 (em células) e o número da célula."""
    h, w = (size, size) if isinstance(size, int) else size
    ny, nx = n if isinstance(n, tuple) else (n, n)
    px = (np.arange(nx)[None, :] + 0.5 + (rng.random((ny, nx)) - 0.5) * jitter)
    py = (np.arange(ny)[:, None] + 0.5 + (rng.random((ny, nx)) - 0.5) * jitter)
    ys = (np.arange(h) + 0.5) / h * ny
    xs = (np.arange(w) + 0.5) / w * nx
    Y, X = np.meshgrid(ys, xs, indexing="ij")
    cy = np.floor(Y).astype(int)
    cx = np.floor(X).astype(int)
    f1 = np.full((h, w), 1e9)
    f2 = np.full((h, w), 1e9)
    idv = np.zeros((h, w), dtype=np.int64)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            gy = cy + dy
            gx = cx + dx
            wy = gy % ny
            wx = gx % nx
            qx = px[wy, wx] + (gx - wx)
            qy = py[wy, wx] + (gy - wy)
            d = np.sqrt(((X - qx) * aspect) ** 2 + (Y - qy) ** 2)
            nid = wy * nx + wx
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d))
            idv = np.where(closer, nid, idv)
            f1 = np.where(closer, d, f1)
    return f1, f2, idv


def voronoi_xy(X, Y, nx, ny, rng, jitter=0.9):
    """células em coordenadas dadas (em células, repetem a cada nx x ny): F1, F2, número da célula"""
    px = (np.arange(nx)[None, :] + 0.5 + (rng.random((ny, nx)) - 0.5) * jitter)
    py = (np.arange(ny)[:, None] + 0.5 + (rng.random((ny, nx)) - 0.5) * jitter)
    cy = np.floor(Y).astype(int)
    cx = np.floor(X).astype(int)
    f1 = np.full(X.shape, 1e9)
    f2 = np.full(X.shape, 1e9)
    idv = np.zeros(X.shape, dtype=np.int64)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            gy = cy + dy
            gx = cx + dx
            wy = gy % ny
            wx = gx % nx
            qx = px[wy, wx] + (gx - wx)
            qy = py[wy, wx] + (gy - wy)
            d = np.sqrt((X - qx) ** 2 + (Y - qy) ** 2)
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d))
            idv = np.where(closer, wy * nx + wx, idv)
            f1 = np.where(closer, d, f1)
    return f1, f2, idv


def normal_map(hgt, strength):
    """altura (0..1, repete) -> normal (padrão OpenGL/Godot: verde para cima)"""
    dx = (np.roll(hgt, -1, axis=1) - np.roll(hgt, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(hgt, -1, axis=0) - np.roll(hgt, 1, axis=0)) * 0.5 * strength
    n = np.dstack([-dx, dy, np.ones_like(hgt)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * 0.5 + 0.5)


def save_rgb(name, rgb, jpg=True):
    a = (np.clip(rgb, 0, 1) * 255.0 + 0.5).astype(np.uint8)
    p = os.path.join(OUT, name)
    if jpg:
        Image.fromarray(a, "RGB").save(p, quality=90, subsampling=0)
    else:
        Image.fromarray(a, "RGB").save(p, optimize=True)
    print("  ", name, a.shape)


def save_rgba(name, rgba):
    a = (np.clip(rgba, 0, 1) * 255.0 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGBA").save(os.path.join(OUT, name), optimize=True)
    print("  ", name, a.shape)


def mixc(c0, c1, t):
    c0 = np.asarray(c0, float)
    c1 = np.asarray(c1, float)
    return c0 + (c1 - c0) * t[..., None]


def lum(rgb):
    return rgb @ np.array([0.299, 0.587, 0.114])


# ---------------------------------------------------------------- areia
def areia(rng, S=1024):
    # 4 m por textura: ondinhas do vento a cada ~9 cm, grãos, conchinhas
    low = spec(S, 3.2, rng, 1, 12)
    mid = spec(S, 2.0, rng, 6, 60)
    grain = spec(S, 0.0, rng, 200, None)
    warp = spec(S, 3.0, rng, 1, 8)
    yy, xx = np.mgrid[0:S, 0:S] / S
    # ondinhas assimétricas (lado do vento suave, outro lado mais em pé), somem em alguns lugares
    ph = (xx * 34 + yy * 20 + warp * 1.7 + low * 0.25) % 1.0
    rip = np.where(ph < 0.72, ph / 0.72, (1.0 - ph) / 0.28)
    rip = rip * rip * (3 - 2 * rip)
    ramp = norm01(spec(S, 3.0, rng, 1, 6), -1.2, 1.6)
    hgt = rip * 0.55 * ramp + mid * 0.08 + grain * 0.05
    # conchinhas e pedrinhas (poucas)
    f1, f2, cid = voronoi(S, 46, rng)
    pick = (np.sin(cid * 12.9898) * 43758.5453) % 1.0
    shell = (f1 < 0.12) & (pick > 0.94)
    hgt = hgt + shell * (0.13 - f1) * 3.0
    base = mixc([0.80, 0.71, 0.55], [0.90, 0.83, 0.67], norm01(low, -2, 2))
    col = base * (1.0 + mid[..., None] * 0.035 + grain[..., None] * 0.05)
    col = col * (0.93 + 0.11 * rip * ramp)[..., None]          # crista mais clara, vale com sombra
    sc = np.where((pick % 0.5) > 0.25, 1.0, 0.0)
    shellc = mixc([0.97, 0.94, 0.88], [0.93, 0.82, 0.76], sc)
    col = np.where(shell[..., None], shellc * (0.85 + 0.15 * np.clip((0.13 - f1) * 8, 0, 1))[..., None], col)
    # grãos escuros soltos
    gn = spec(S, 0.0, rng, 260, None)
    col = np.where((gn > 3.3)[..., None], col * 0.88, col)
    col = np.where((gn < -3.0)[..., None], np.minimum(col * 1.12, 1.0), col)
    save_rgb("areia_c.jpg", col)
    save_rgb("areia_n.png", normal_map(norm01(blur(hgt, 0.7)), 18.0), False)


# ---------------------------------------------------------------- grama (gramado visto de cima)
def grama(rng, S=1024):
    # 3 m por textura: fundo de palha/terra, milhares de folhinhas por cima (repete: desenha com volta)
    big = 2
    W = S * big
    low = spec(S, 3.2, rng, 1, 10)
    dry = norm01(spec(S, 3.0, rng, 1, 7), 0.7, 2.6)          # manchas secas (poucas)
    soil = mixc([0.23, 0.20, 0.12], [0.33, 0.29, 0.17], norm01(spec(S, 1.5, rng, 8, 120)))
    img = Image.fromarray((np.clip(soil, 0, 1) * 255).astype(np.uint8), "RGB").resize((W, W), Image.BILINEAR)
    hmap = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(img)
    dh = ImageDraw.Draw(hmap)
    lowr = np.array(Image.fromarray(((norm01(low, -2.5, 2.5)) * 255).astype(np.uint8)).resize((W, W), Image.BILINEAR)) / 255.0
    dryr = np.array(Image.fromarray((dry * 255).astype(np.uint8)).resize((W, W), Image.BILINEAR)) / 255.0
    greens = np.array([[0.20, 0.38, 0.10], [0.26, 0.46, 0.12], [0.33, 0.52, 0.15], [0.16, 0.31, 0.08],
                       [0.38, 0.55, 0.20], [0.29, 0.43, 0.14]])
    dryc = np.array([[0.62, 0.58, 0.30], [0.55, 0.50, 0.26], [0.70, 0.64, 0.38]])
    N = 95000
    xs = rng.random(N) * W
    ys = rng.random(N) * W
    ang = rng.normal(-np.pi / 2, 0.75, N)
    ln = rng.uniform(10, 26, N) * big * 0.75
    order = np.argsort(rng.random(N))
    for i in order:
        x0, y0 = xs[i], ys[i]
        ix, iy = int(x0) % W, int(y0) % W
        t = rng.random()
        if rng.random() < dryr[iy, ix] * 0.42:
            c = dryc[int(t * len(dryc)) % len(dryc)]
        else:
            c = greens[int(t * len(greens)) % len(greens)]
        sh = 0.75 + 0.5 * lowr[iy, ix] + rng.uniform(-0.12, 0.12)
        c = np.clip(c * sh, 0, 1)
        a = ang[i]
        L = ln[i]
        x1 = x0 + np.cos(a) * L
        y1 = y0 + np.sin(a) * L
        col = tuple(int(v * 255) for v in c)
        hv = int(120 + rng.random() * 135)
        wd = big + (1 if rng.random() < 0.3 else 0)
        for ox in (0, -W, W):
            for oy in (0, -W, W):
                if (ox and min(x0, x1) + ox > W) or (oy and min(y0, y1) + oy > W):
                    continue
                if ox == 0 and oy == 0 or (-L < x0 + ox < W + L and -L < y0 + oy < W + L):
                    d.line([(x0 + ox, y0 + oy), (x1 + ox, y1 + oy)], fill=col, width=wd)
                    dh.line([(x0 + ox, y0 + oy), (x1 + ox, y1 + oy)], fill=hv, width=wd)
    img = img.resize((S, S), Image.LANCZOS)
    hmap = hmap.resize((S, S), Image.LANCZOS)
    col = np.asarray(img) / 255.0
    hgt = np.asarray(hmap) / 255.0
    col = col * (0.82 + 0.18 * hgt)[..., None]              # o fundo entre as folhas fica na sombra
    save_rgb("grama_c.jpg", col)
    save_rgb("grama_n.png", normal_map(blur(hgt, 0.6), 7.0), False)


# ---------------------------------------------------------------- rocha
def rocha(rng, S=1024):
    # 6 m por textura (usada de três lados): rocha natural; trincas tortas (células deformadas), relevo
    # rugoso, cavidades mais escuras, quinas mais claras, grãos minerais e um pouco de líquen
    yy, xx = np.mgrid[0:S, 0:S] / S
    wx = spec(S, 3.2, rng, 1, 10)
    wy = spec(S, 3.2, rng, 1, 10)
    n1 = 5
    X = (xx + wx * 0.05) * n1
    Y = (yy + wy * 0.05) * n1
    f1, f2, cid = voronoi_xy(X % n1, Y % n1, n1, n1, rng)
    big = np.exp(-((f2 - f1) / 0.05) ** 2) * norm01(spec(S, 2.8, rng, 1, 8), -0.3, 1.2)
    n2 = 13
    f1b, f2b, _ = voronoi_xy(((xx + wy * 0.03) * n2) % n2, ((yy + wx * 0.03) * n2) % n2, n2, n2, rng)
    small = np.exp(-((f2b - f1b) / 0.06) ** 2) * norm01(spec(S, 2.5, rng, 2, 16), 0.2, 1.6)
    fb = spec(S, 2.3, rng, 1, 300)
    rid = norm01(1.0 - np.abs(spec(S, 2.2, rng, 3, 120)), 0.2, 1.0) ** 2
    strata = np.sin((yy * 9 + wx * 0.35) * 2 * np.pi) * 0.5 + 0.5
    face = (np.sin(cid * 78.233) * 43758.5453) % 1.0
    hgt = fb * 0.22 + rid * 0.28 + strata * 0.08 + face * 0.12 - big * 0.55 - small * 0.22
    hgt = norm01(hgt, np.percentile(hgt, 0.5), np.percentile(hgt, 99.5))
    cav = hgt - norm01(blur(hgt, 10.0), 0, 1)
    t = norm01(fb * 0.6 + face * 0.8 + strata * 0.3, -1.5, 2.2)
    col = mixc([0.40, 0.38, 0.35], [0.63, 0.60, 0.55], t)
    warm = norm01(spec(S, 3.0, rng, 1, 9), 0.4, 2.2)
    col = col * (1.0 - warm[..., None] * 0.3) + np.array([0.56, 0.46, 0.34]) * warm[..., None] * 0.3
    col = col * np.clip(0.95 + cav * 1.6, 0.55, 1.25)[..., None]
    col = col * (1.0 - big[..., None] * 0.6 - small[..., None] * 0.35)
    gr = spec(S, 0.0, rng, 300, None)
    col = col * (1.0 + np.clip(gr, -2, 2)[..., None] * 0.035)
    lich = norm01(spec(S, 2.0, rng, 6, 120), 0.9, 2.2) * norm01(spec(S, 3.0, rng, 1, 8), 0.4, 1.8) * (hgt > 0.5)
    col = col * (1 - lich[..., None] * 0.5) + np.array([0.55, 0.56, 0.36]) * lich[..., None] * 0.5
    save_rgb("rocha_c.jpg", col)
    save_rgb("rocha_n.png", normal_map(blur(hgt, 0.7), 16.0), False)


# ---------------------------------------------------------------- terra batida (trilhas)
def terra(rng, S=512):
    low = spec(S, 3.0, rng, 1, 10)
    mid = spec(S, 1.8, rng, 6, 120)
    hgt = mid * 0.12 + low * 0.05
    col = mixc([0.34, 0.26, 0.18], [0.50, 0.40, 0.28], norm01(low + mid * 0.4, -2.5, 2.5))
    yy, xx = np.mgrid[0:S, 0:S] / S
    for n, frac, rmax in ((22, 0.16, 0.34), (48, 0.22, 0.30)):
        wx = spec(S, 3.0, rng, 4, 40) * 0.25 / n
        wy = spec(S, 3.0, rng, 4, 40) * 0.25 / n
        f1, f2, cid = voronoi_xy(((xx + wx) * n) % n, ((yy + wy) * n) % n, n, n, rng)
        pick = (np.sin(cid * 91.7) * 1000.0) % 1.0
        r = rmax * (0.5 + 0.5 * ((pick * 7.31) % 1.0))
        peb = (f1 < r) & (pick < frac)
        ph = np.clip((r - f1) / r, 0, 1)
        ph = np.clip(ph * 2.5, 0, 1) * peb
        hgt = np.where(peb, np.maximum(hgt, ph * 0.9), hgt)
        pc = mixc([0.40, 0.35, 0.29], [0.62, 0.56, 0.48], (pick * 3.7) % 1.0)
        col = np.where(peb[..., None], pc, col)
    hb = blur(hgt, 0.8)
    lit = np.clip((np.roll(hb, 2, axis=0) - np.roll(hb, -2, axis=0)) * 1.5 + (np.roll(hb, 2, axis=1) - np.roll(hb, -2, axis=1)) * 1.5, -0.5, 0.5)
    col = col * (1.0 + lit[..., None] * 0.25) * (0.9 + 0.12 * norm01(hb))[..., None]
    save_rgb("terra_c.jpg", col)
    save_rgb("terra_n.png", normal_map(norm01(hb), 10.0), False)


# ---------------------------------------------------------------- pedra do pátio (lajotas de arenito, juntas)
def pedra(rng, S=1024):
    # 2,4 m por textura; fileiras de 30 cm; peças de 30 a 90 cm (cada fileira fecha 240 cm: repete)
    rows = 8
    rh = S // rows
    lens_opt = [30, 45, 60, 60, 75, 90]
    hgt = np.zeros((S, S))
    col = np.zeros((S, S, 3))
    pores = spec(S, 0.5, rng, 60, 500)
    fine = spec(S, 1.5, rng, 20, 300)
    stain = spec(S, 3.0, rng, 1, 10)
    palette = np.array([[0.80, 0.72, 0.58], [0.74, 0.66, 0.53], [0.86, 0.80, 0.68], [0.70, 0.64, 0.56],
                        [0.78, 0.68, 0.52], [0.66, 0.60, 0.52]])
    yy, xx = np.mgrid[0:S, 0:S]
    grout = 0.0045 * S / 2.4 * 2.4            # ~1 cm
    gw = 3.0
    for r in range(rows):
        tot = 0
        lens = []
        while tot < 240:
            L = lens_opt[rng.integers(len(lens_opt))]
            if tot + L > 240:
                L = 240 - tot
            if L < 30 and lens:
                lens[-1] += L
                tot += L
                break
            lens.append(L)
            tot += L
        off = rng.integers(0, 240) / 240.0 * S
        x = 0.0
        y0 = r * rh
        y1 = y0 + rh
        for L in lens:
            w = L / 240.0 * S
            c = palette[rng.integers(len(palette))] * rng.uniform(0.93, 1.06)
            tilt = rng.uniform(-0.04, 0.04, 2)
            lift = rng.uniform(0.0, 0.12)
            xs0 = x + off
            for wrap in (0, -S):
                X0 = xs0 + wrap
                X1 = X0 + w
                a0 = int(max(0, np.floor(X0)))
                a1 = int(min(S, np.ceil(X1)))
                if a1 <= a0:
                    continue
                sl = (slice(y0, y1), slice(a0, a1))
                px = xx[sl] + 0.5
                py = yy[sl] + 0.5
                ex = np.minimum(px - X0, X1 - px)
                ey = np.minimum(py - y0, y1 - py)
                e = np.minimum(ex, ey)
                inside = e > gw * 0.5
                bev = np.clip((e - gw * 0.5) / 6.0, 0, 1)
                bev = bev * bev * (3 - 2 * bev)
                u = (px - X0) / max(w, 1) - 0.5
                v = (py - y0) / rh - 0.5
                hh = (0.55 + lift + tilt[0] * u + tilt[1] * v) * bev
                hgt[sl] = np.where(inside, hh, hgt[sl])
                cc = c[None, None, :] * (1.0 + fine[sl][..., None] * 0.03)
                col[sl] = np.where(inside[..., None], cc, col[sl])
            x += w
    st = (hgt > 0.01)
    # juntas: escuras, com sujeira e um pouco de musgo
    moss = norm01(spec(S, 2.5, rng, 2, 30), 0.3, 2.0)
    gcol = mixc([0.30, 0.27, 0.22], [0.25, 0.30, 0.16], moss)
    col = np.where(st[..., None], col, gcol * (0.9 + 0.15 * fine[..., None] * 0.3))
    # poros do travertino e manchas
    pore = st & (pores > 2.2)
    col = np.where(pore[..., None], col * 0.72, col)
    hgt = np.where(pore, hgt - 0.08, hgt)
    col = col * (1.0 - norm01(stain, 0.6, 2.4)[..., None] * 0.18)
    col = col * (0.86 + 0.18 * norm01(hgt, 0, 0.7))[..., None]
    hgt = hgt + fine * 0.012
    save_rgb("pedra_c.jpg", col)
    save_rgb("pedra_n.png", normal_map(blur(hgt, 0.6), 22.0), False)


# ---------------------------------------------------------------- tábuas de madeira (píer, deque, quiosque)
def madeira(rng, W=2048, H=512):
    # 4,48 m x 1,12 m: 8 tábuas de 14 cm ao longo do U, emendas em lugares sorteados, pregos perto das emendas
    planks = 8
    ph = H // planks
    yy, xx = np.mgrid[0:H, 0:W]
    grain = spec((H, W), 1.6, rng, 2, 400, aspect=(0.06, 1.0))
    grain2 = spec((H, W), 0.8, rng, 30, 900, aspect=(0.03, 1.0))
    low = spec((H, W), 3.0, rng, 1, 12)
    col = np.zeros((H, W, 3))
    hgt = np.zeros((H, W))
    gap = 3.0
    pal = np.array([[0.55, 0.40, 0.27], [0.62, 0.47, 0.31], [0.50, 0.38, 0.27], [0.58, 0.50, 0.40], [0.66, 0.55, 0.42]])
    for p in range(planks):
        y0 = p * ph
        y1 = y0 + ph
        joints = sorted(rng.uniform(0, W, rng.integers(1, 3)))
        seg_c = [pal[rng.integers(len(pal))] * rng.uniform(0.9, 1.08) for _ in range(len(joints) + 1)]
        sl = slice(y0, y1)
        py = yy[sl] + 0.5
        px = xx[sl] + 0.5
        ey = np.minimum(py - y0, y1 - py)
        # distância até a emenda mais perto (com volta)
        ej = np.full(px.shape, 1e9)
        segi = np.zeros(px.shape, dtype=int)
        for j, jx in enumerate(joints):
            dj = np.abs(((px - jx) + W / 2) % W - W / 2)
            ej = np.minimum(ej, dj)
            segi += (px >= jx).astype(int)
        segi = segi % len(joints)
        e = np.minimum(ey, ej)
        inside = e > gap * 0.5
        bev = np.clip((e - gap * 0.5) / 5.0, 0, 1)
        g = grain[sl] * 0.6 + grain2[sl] * 0.4
        cc = np.zeros(px.shape + (3,))
        for k, c in enumerate(seg_c[:len(joints)]):
            cc = np.where((segi == k)[..., None], c[None, None, :], cc)
        cc = cc * (1.0 + g[..., None] * 0.09) * (1.0 + low[sl][..., None] * 0.05)
        # nós da madeira (poucos)
        for _ in range(rng.integers(0, 2)):
            kx = rng.uniform(0, W)
            ky = rng.uniform(y0 + ph * 0.3, y1 - ph * 0.3)
            dkx = (((px - kx) + W / 2) % W - W / 2) / 2.6
            dk = np.sqrt(dkx ** 2 + (py - ky) ** 2)
            ring = np.exp(-(dk / 6.0) ** 2) * 0.6 + np.exp(-((dk - 10) / 3.0) ** 2) * 0.2
            cc = cc * (1.0 - ring[..., None] * 0.55)
        col[sl] = np.where(inside[..., None], cc, np.array([0.10, 0.08, 0.06]))
        hgt[sl] = np.where(inside, 0.6 * bev + g * 0.03, 0.0)
        # pregos perto das emendas
        for jx in joints:
            for side in (-14, 14):
                for fy in (0.3, 0.7):
                    nx_ = (jx + side) % W
                    ny_ = y0 + ph * fy
                    dn = np.sqrt((((px - nx_) + W / 2) % W - W / 2) ** 2 + (py - ny_) ** 2)
                    nail = dn < 2.6
                    col[sl] = np.where(nail[..., None], np.array([0.22, 0.20, 0.19]), col[sl])
                    hgt[sl] = np.where(nail, hgt[sl] - 0.1, hgt[sl])
    # sol e sal: tábuas acinzentadas nos lugares mais expostos
    wx = norm01(spec((H, W), 3.0, rng, 1, 10), 0.0, 2.0)
    gl = lum(col)[..., None]
    col = col * (1 - wx[..., None] * 0.45) + (gl * np.array([1.02, 1.0, 0.97])) * wx[..., None] * 0.45
    save_rgb("madeira_c.jpg", col)
    save_rgb("madeira_n.png", normal_map(blur(hgt, 0.6), 10.0), False)


# ---------------------------------------------------------------- palha (teto do quiosque)
def palha(rng, S=512):
    big = 2
    W = S * big
    img = Image.new("RGB", (W, W), (60, 48, 30))
    hm = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(img)
    dh = ImageDraw.Draw(hm)
    layers = 6
    lh = W / layers
    for L in range(layers):
        ytop = L * lh - lh * 0.35
        for _ in range(2600):
            x = rng.uniform(0, W)
            y = ytop + rng.uniform(0, lh * 0.6) + np.sin(x / W * 2 * np.pi * 3 + L) * lh * 0.08
            ln = rng.uniform(lh * 0.8, lh * 1.4)
            a = np.pi / 2 + rng.normal(0, 0.08)
            x1 = x + np.cos(a) * ln
            y1 = y + np.sin(a) * ln
            t = rng.random()
            c = np.array([0.72, 0.60, 0.36]) * (0.6 + 0.5 * t) if rng.random() > 0.25 else np.array([0.55, 0.52, 0.46]) * (0.6 + 0.5 * t)
            sh = 0.55 + 0.45 * ((y - ytop) / (lh * 1.4))
            col = tuple(int(v * 255) for v in np.clip(c * (0.75 + 0.35 * (1 - sh * 0.3)), 0, 1))
            w = rng.integers(1, 3) * big // 1
            for ox in (0, -W, W):
                for oy in (0, -W, W):
                    d.line([(x + ox, y + oy), (x1 + ox, y1 + oy)], fill=col, width=int(w))
                    dh.line([(x + ox, y + oy), (x1 + ox, y1 + oy)], fill=int(90 + 165 * ((y1 - ytop) / (lh * 2.0)) % 255), width=int(w))
    img = img.resize((S, S), Image.LANCZOS)
    hm = hm.resize((S, S), Image.LANCZOS)
    col = np.asarray(img) / 255.0
    hgt = np.asarray(hm) / 255.0
    yy = (np.mgrid[0:S, 0:S][0] / S * layers) % 1.0
    col = col * (0.62 + 0.38 * yy)[..., None]      # sombra embaixo de cada camada
    save_rgb("palha_c.jpg", col)
    save_rgb("palha_n.png", normal_map(blur(hgt * 0.6 + yy * 0.4, 0.7), 6.0), False)


# ---------------------------------------------------------------- reboco branco (farol, casinha)
def reboco(rng, S=512):
    low = spec(S, 3.0, rng, 1, 12)
    mid = spec(S, 1.6, rng, 10, 200)
    pits = spec(S, 0.0, rng, 150, None) > 2.7
    yy = np.mgrid[0:S, 0:S][0] / S
    streak = norm01(spec((S, S), 2.0, rng, 2, 60, aspect=(1.0, 0.08)), 0.5, 2.5)
    hgt = mid * 0.06 + low * 0.04 - pits * 0.15
    col = np.ones((S, S, 3)) * np.array([0.92, 0.91, 0.87])
    col = col * (1.0 + mid[..., None] * 0.02 + low[..., None] * 0.025)
    col = col * (1.0 - streak[..., None] * 0.10 * np.array([1.0, 1.02, 1.08]))
    col = np.where(pits[..., None], col * 0.8, col)
    save_rgb("reboco_c.jpg", col)
    save_rgb("reboco_n.png", normal_map(norm01(blur(hgt, 0.6)), 5.0), False)


# ---------------------------------------------------------------- telhas de barro (casinha do farol)
def telha(rng, S=512):
    rows = 8
    cols_ = 6
    yy, xx = np.mgrid[0:S, 0:S] + 0.5
    rh = S / rows
    cw = S / cols_
    r = np.floor(yy / rh)
    off = (r % 2) * cw * 0.5
    u = ((xx + off) % cw) / cw
    v = (yy % rh) / rh
    prof = np.sin(u * np.pi)                    # telha curva (capa e canal)
    shadow = np.clip(1.0 - v * 1.4, 0, 1) ** 2   # sombra da fileira de cima
    cid = (np.floor((xx + off) / cw) + r * 31).astype(int)
    tint = (np.sin(cid * 12.9898) * 43758.5453) % 1.0
    low = spec(S, 2.5, rng, 2, 60)
    col = mixc([0.62, 0.30, 0.18], [0.78, 0.42, 0.25], tint)
    col = col * (0.75 + 0.3 * prof)[..., None] * (1.0 - shadow[..., None] * 0.45) * (1.0 + low[..., None] * 0.05)
    moss = (norm01(spec(S, 2.0, rng, 2, 40)) > 0.72) & (v < 0.25)
    col = np.where(moss[..., None], col * 0.6 + np.array([0.30, 0.34, 0.20]) * 0.4, col)
    hgt = prof * 0.5 + (1 - v) * 0.4 + low * 0.03
    save_rgb("telha_c.jpg", col)
    save_rgb("telha_n.png", normal_map(norm01(hgt), 9.0), False)


# ---------------------------------------------------------------- casca do coqueiro
def casca_coqueiro(rng, S=512):
    # U = volta do tronco, V = altura (1 m); anéis a cada ~9 cm (cicatrizes das folhas), fibras em pé
    yy, xx = np.mgrid[0:S, 0:S] / S
    warp = spec(S, 3.0, rng, 1, 8)
    rings = ((yy * 11 + warp * 0.12 + np.sin(xx * 2 * np.pi) * 0.05) % 1.0)
    ridge = np.exp(-((rings - 0.08) / 0.035) ** 2) + 0.5 * np.exp(-((rings - 0.15) / 0.03) ** 2)
    ridge = ridge * (0.7 + 0.3 * norm01(spec(S, 2.0, rng, 2, 40)))
    fib = spec(S, 1.2, rng, 20, 600, aspect=(1.0, 0.05))
    low = spec(S, 3.0, rng, 1, 10)
    hgt = -ridge * 0.6 + fib * 0.05 + rings * 0.15
    col = mixc([0.38, 0.33, 0.27], [0.58, 0.52, 0.44], norm01(low + fib * 0.4, -2.5, 2.5))
    col = col * (1.0 - ridge[..., None] * 0.45) * (0.9 + 0.2 * rings)[..., None]
    save_rgb("coqueiro_c.jpg", col)
    save_rgb("coqueiro_n.png", normal_map(norm01(blur(hgt, 0.6)), 8.0), False)


# ---------------------------------------------------------------- folha de coqueiro (com alfa)
def folha_coqueiro(rng, W=512, H=1024):
    # talo no meio (de baixo = base para cima = ponta); folíolos compridos e finos dos dois lados, inclinados para a
    # ponta e um pouco curvos; uns faltando (rasgados) e umas pontas secas
    big = 2
    Wb, Hb = W * big, H * big
    img = Image.new("RGBA", (Wb, Hb), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = Wb / 2
    n = 64
    for side in (-1, 1):
        for i in range(n):
            if rng.random() < 0.07:
                continue
            t = (i + rng.uniform(0.2, 0.8)) / n
            y = Hb * (0.97 - t * 0.94)
            L = Wb * 0.49 * (0.30 + 0.70 * np.sin(np.pi * (0.10 + 0.88 * t)) ** 0.6) * rng.uniform(0.86, 1.02)
            a = np.radians(rng.uniform(30, 44) + t * 12)
            w0 = Wb * 0.020 * (1.0 - 0.45 * t)
            g = rng.uniform(0.78, 1.12)
            base = np.array([62, 112, 34]) * g
            pts_l = []
            pts_r = []
            mid = []
            for k in range(10):
                u = k / 9
                aa = a - 0.25 * u * u                 # curva: a ponta desce um pouco
                px = cx + side * L * u * np.cos(aa)
                py = y - L * u * np.sin(aa) + L * 0.10 * u * u
                ww = w0 * np.sin(np.pi * min(1.0, 0.15 + u * 0.95)) ** 0.8 + 0.6
                nxp, nyp = -np.sin(aa) * side, -np.cos(aa)
                pts_l.append((px + nxp * ww, py + nyp * ww))
                pts_r.append((px - nxp * ww, py - nyp * ww))
                mid.append((px, py))
            d.polygon(pts_l + pts_r[::-1], fill=tuple(int(v) for v in base) + (255,))
            d.line(mid, fill=(int(120 * g), int(150 * g), int(62 * g), 255), width=1)
            if rng.random() < 0.18:
                k0 = rng.integers(5, 8)
                d.polygon(pts_l[k0:] + pts_r[k0:][::-1], fill=(int(160 * g), int(140 * g), int(72 * g), 255))
    d.polygon([(cx - Wb * 0.016, Hb), (cx + Wb * 0.016, Hb), (cx + Wb * 0.004, Hb * 0.02), (cx - Wb * 0.004, Hb * 0.02)], fill=(160, 158, 92, 255))
    img = img.resize((W, H), Image.LANCZOS)
    a = np.asarray(img).astype(float) / 255.0
    rgb = a[..., :3]
    al = a[..., 3:4]
    rgb = np.where(al > 0.01, rgb / np.maximum(al, 0.01), 0)
    rgbi = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), "RGB")
    for _ in range(8):
        b = rgbi.filter(ImageFilter.MaxFilter(3))
        m = (al[..., 0] < 0.05)
        rgb = np.where(m[..., None], np.asarray(b) / 255.0, rgb)
        rgbi = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), "RGB")
    yy = np.mgrid[0:H, 0:W][0] / H
    rgb = rgb * (0.85 + 0.2 * (1 - yy))[..., None]
    save_rgba("folha_coqueiro_c.png", np.dstack([rgb, al]))


# ---------------------------------------------------------------- capim em tufo (com alfa) e flores
def capim(rng, S=512):
    big = 2
    W = S * big
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for _ in range(90):
        x0 = W * 0.5 + rng.normal(0, W * 0.08)
        a = -np.pi / 2 + rng.normal(0, 0.38)
        L = W * rng.uniform(0.45, 0.95)
        bend = rng.normal(0, 0.35)
        g = rng.uniform(0.75, 1.15)
        dry = rng.random() < 0.15
        c = (int(150 * g), int(140 * g), int(70 * g), 255) if dry else (int(62 * g), int(110 * g), int(32 * g), 255)
        pts = []
        w0 = W * 0.012
        for k in range(9):
            t = k / 8
            aa = a + bend * t * t
            px = x0 + np.cos(aa) * L * t + bend * L * 0.15 * t * t
            py = W - 2 + np.sin(aa) * L * t
            pts.append((px, py, w0 * (1 - t) + 0.5))
        left = [(p[0] - p[2], p[1]) for p in pts]
        right = [(p[0] + p[2], p[1]) for p in pts[::-1]]
        d.polygon(left + right, fill=c)
    img = img.resize((S, S), Image.LANCZOS)
    a = np.asarray(img).astype(float) / 255.0
    rgb = np.where(a[..., 3:4] > 0.01, a[..., :3] / np.maximum(a[..., 3:4], 0.01), np.array([0.25, 0.42, 0.13]))
    yy = np.mgrid[0:S, 0:S][0] / S
    rgb = rgb * (0.55 + 0.45 * (1 - yy))[..., None]          # base mais escura
    save_rgba("capim_c.png", np.dstack([rgb, a[..., 3]]))


def _petal(d, cx, cy, ang, ln, wd, c0, c1, steps=6):
    """pétala com degradê (do miolo mais escuro para a ponta clara)"""
    for k in range(steps):
        t = k / (steps - 1)
        s_ = 1.0 - t * 0.55
        c = tuple(int(c0[j] + (c1[j] - c0[j]) * t) for j in range(3)) + (255,)
        L = ln * s_
        Wd = wd * s_
        ox = cx + np.cos(ang) * ln * 0.5 * (1 - s_ * 0.3)
        oy = cy + np.sin(ang) * ln * 0.5 * (1 - s_ * 0.3)
        pts = []
        for q in range(14):
            th = 2 * np.pi * q / 14
            px = np.cos(th) * L * 0.5
            py = np.sin(th) * Wd * 0.5
            pts.append((ox + px * np.cos(ang) - py * np.sin(ang), oy + px * np.sin(ang) + py * np.cos(ang)))
        d.polygon(pts, fill=c)


def flores(rng, S=512):
    # 2 x 2: hibisco vermelho, flor amarela, margarida branca e flor lilás; folhas com sombra embaixo
    big = 2
    C = S * big // 2
    img = Image.new("RGBA", (S * big, S * big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    kinds = [((120, 10, 25), (215, 45, 55), (245, 215, 120), 5, 0.24, 0.55),
             ((170, 110, 10), (245, 200, 60), (120, 70, 20), 8, 0.13, 0.35),
             ((190, 190, 180), (250, 250, 244), (235, 180, 40), 14, 0.12, 0.18),
             ((90, 50, 130), (185, 140, 215), (250, 225, 140), 6, 0.15, 0.45)]
    for k, (c0, c1, cc, npet, pr, pw) in enumerate(kinds):
        ox = (k % 2) * C
        oy = (k // 2) * C
        for _ in range(22):
            x = ox + C * 0.5 + rng.normal(0, C * 0.16)
            y = oy + C * rng.uniform(0.5, 0.97)
            L = C * rng.uniform(0.10, 0.22)
            a = rng.uniform(-np.pi, 0) if rng.random() < 0.7 else rng.uniform(0, np.pi)
            g = rng.uniform(0.65, 1.05)
            _petal(d, x, y, a, L, L * 0.42, (int(25 * g), int(60 * g), int(20 * g)), (int(70 * g), int(125 * g), int(45 * g)), 4)
        for _ in range(5 if npet < 10 else 7):
            fx = ox + C * 0.5 + rng.normal(0, C * 0.17)
            fy = oy + C * rng.uniform(0.22, 0.58)
            R = C * pr * rng.uniform(0.8, 1.15)
            d.line([(fx, fy), (fx + rng.normal(0, 5), oy + C * 0.92)], fill=(45, 90, 32, 255), width=big * 2)
            a0 = rng.uniform(0, 2 * np.pi)
            for p in range(npet):
                a = a0 + 2 * np.pi * p / npet + rng.uniform(-0.08, 0.08)
                _petal(d, fx, fy, a, R, R * pw, c0, c1)
            cr = R * (0.16 if npet < 10 else 0.24)
            d.ellipse([fx - cr, fy - cr, fx + cr, fy + cr], fill=cc + (255,))
            if npet == 5:
                d.line([(fx, fy), (fx + np.cos(a0) * R * 0.7, fy + np.sin(a0) * R * 0.7 - R * 0.2)], fill=(250, 220, 120, 255), width=big * 2)
    img = img.resize((S, S), Image.LANCZOS)
    a = np.asarray(img).astype(float) / 255.0
    rgb = np.where(a[..., 3:4] > 0.01, a[..., :3] / np.maximum(a[..., 3:4], 0.01), np.array([0.2, 0.4, 0.15]))
    save_rgba("flores_c.png", np.dstack([rgb, a[..., 3]]))


# ---------------------------------------------------------------- tecido (guarda-sóis, balões, toalhas), vime
def tecido(rng, S=256):
    yy, xx = np.mgrid[0:S, 0:S]
    k = 64
    wx = np.sin(xx / S * k * np.pi * 2) * 0.5 + 0.5
    wy = np.sin(yy / S * k * np.pi * 2) * 0.5 + 0.5
    over = ((xx // (S // k) + yy // (S // k)) % 2).astype(float)
    hgt = np.where(over > 0.5, wx, wy) * 0.6 + spec(S, 1.0, rng, 10, 100) * 0.05
    g = 0.88 + 0.12 * hgt
    col = np.dstack([g, g, g])
    save_rgb("tecido_c.jpg", col)
    save_rgb("tecido_n.png", normal_map(norm01(hgt), 3.0), False)


def vime(rng, S=256):
    yy, xx = np.mgrid[0:S, 0:S] + 0.5
    n = 12
    cw = S / n
    row = np.floor(yy / cw)
    u = (xx / cw + row * 0.5) % 1.0
    v = (yy / cw) % 1.0
    strand = np.sin(u * np.pi) * (0.7 + 0.3 * np.sin(v * np.pi))
    vert = np.abs(((xx / cw) % 1.0) - 0.5) < 0.09
    hgt = np.where(vert, 0.3, strand)
    col = mixc([0.45, 0.32, 0.18], [0.78, 0.62, 0.38], norm01(hgt + spec(S, 1.0, rng, 10, 100) * 0.1))
    save_rgb("vime_c.jpg", col)
    save_rgb("vime_n.png", normal_map(norm01(hgt), 6.0), False)


# ---------------------------------------------------------------- água (relevo das ondinhas) e espuma
def agua(rng, S=512):
    yy, xx = np.mgrid[0:S, 0:S] / S
    h = np.zeros((S, S))
    for _ in range(9):
        kx, ky = rng.integers(-7, 8), rng.integers(-7, 8)
        if kx == 0 and ky == 0:
            continue
        h += np.sin(2 * np.pi * (kx * xx + ky * yy) + rng.uniform(0, 6.28)) / np.hypot(kx, ky)
    h = h * 0.6 + spec(S, 2.4, rng, 3, 120) * 0.5
    save_rgb("agua_n.png", normal_map(norm01(h), 12.0), False)
    f = norm01(spec(S, 1.6, rng, 4, 200), 0.0, 2.4)
    f2 = norm01(spec(S, 2.2, rng, 2, 40), -0.5, 2.0)
    foam = np.clip(f * f2 * 1.6, 0, 1)
    save_rgb("espuma_c.png", np.dstack([foam, foam, foam]), False)


# ---------------------------------------------------------------- luz no fundo do mar (cáusticas) e rede
def causticas(rng, S=256):
    """desenho que a luz do sol faz no fundo raso: rede de linhas claras e tortas (repete)"""
    yy, xx = np.mgrid[0:S, 0:S] / S
    acc = np.zeros((S, S))
    for cells, wgt in ((6, 1.0), (9, 0.6)):
        wx = spec(S, 2.8, rng, 1, 6) * 0.05
        wy = spec(S, 2.8, rng, 1, 6) * 0.05
        f1, f2, _ = voronoi_xy((xx + wx) % 1.0 * cells, (yy + wy) % 1.0 * cells, cells, cells, rng)
        e = f2 - f1
        acc += np.exp(-e / 0.07) * wgt
    c = norm01(acc, 0.05, 1.25) ** 1.6
    save_rgb("causticas_c.png", np.dstack([c, c, c]), False)


def rede(rng, S=128):
    """rede de vôlei: malha quadrada de corda (8 x 8 quadrados por textura), fundo transparente"""
    yy, xx = np.mgrid[0:S, 0:S] + 0.5
    cell = S / 8
    dx = np.abs(((xx + cell / 2) % cell) - cell / 2)
    dy = np.abs(((yy + cell / 2) % cell) - cell / 2)
    d = np.minimum(dx, dy)
    a = np.clip(1.6 - d, 0.0, 1.0)
    knot = np.clip(3.2 - np.hypot(dx, dy), 0.0, 1.0)
    a = np.maximum(a, knot)
    shade = 0.86 + 0.1 * np.clip(1.0 - d / 1.6, 0, 1)
    rgb = np.dstack([shade * 0.95, shade * 0.95, shade * 0.92])
    save_rgba("rede_c.png", np.dstack([rgb, a]))


def main():
    rng = np.random.default_rng(4242)
    print("texturas da ilha em", os.path.normpath(OUT))
    for f in (areia, grama, rocha, terra, pedra, madeira, palha, reboco, telha, casca_coqueiro, folha_coqueiro,
              capim, flores, tecido, vime, agua, causticas, rede):
        f(np.random.default_rng(rng.integers(1 << 30)))


if __name__ == "__main__":
    main()
