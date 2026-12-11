"""Ferramenta (roda no computador, não vai no jogo): artes dos paraquedas vendidos na loja por dinheiro.
Mesmo formato do Marco Zero (tools/make_chute_marco.py): velame visto de cima, esticado; x = envergadura (ponta
esquerda -> direita), y = corda (bordo de ataque em cima). Tudo desenhado aqui (numpy + PIL), desenho próprio:
  - amor, paz, esperanca, uniao: grafites de muro sem letras, com símbolos de significado bom (coração em 3D;
    símbolo da paz com arco-íris e flores; sol nascendo e broto rompendo o concreto; gente de todas as cores de
    mãos dadas em volta do mundo);
  - nebulosa: espaço com nuvem de gás colorida, estrelas, planeta com anel, lua e cometa;
  - magma: placas de rocha preta com rachaduras e rios de lava brilhando, faíscas;
  - bandeirada: quadriculado de chegada balançando nas pontas, faixas de velocidade e o número 77;
  - folia: roxo de carnaval com lantejoulas douradas, serpentinas, confete e máscara com plumas.
Gera assets/vehicles/skins/chute_<id>.png (2048 x 576).
uso: python3 tools/make_chutes_loja.py [id ...]   (sem id: todos)
"""
import math
import random
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SS = 2
W0, H0 = 2048, 576
W, H = W0 * SS, H0 * SS
OUT = "assets/vehicles/skins/chute_%s.png"
FONT = "assets/fonts/Anton-Regular.ttf"

INK = (10, 10, 14)
WHITE = (250, 250, 248)

yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
X = xx / SS
Y = yy / SS
U = X / (W0 - 1)
V = Y / (H0 - 1)


# ---------------- utilidades (as mesmas do Marco Zero) ----------------
def L(a):
    return Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))


def A(im):
    return np.asarray(im, dtype=np.float32) / 255.0


def C(c):
    return np.array(c, np.float32) / 255.0 if max(c) > 1.0 else np.array(c, np.float32)


def grow(m, r):
    if r <= 0:
        return m
    b = A(L(m).filter(ImageFilter.GaussianBlur(r * SS * 0.5)))
    return np.clip((b - 0.02) * 30, 0, 1)


def shrink(m, r):
    return 1 - grow(1 - m, r)


def soft(m, r):
    return A(L(m).filter(ImageFilter.GaussianBlur(r * SS)))


def shift(m, dx, dy):
    return np.roll(np.roll(m, int(round(dy * SS)), axis=0), int(round(dx * SS)), axis=1)


def paint(img, m, col):
    a = np.clip(m, 0, 1)[..., None]
    img[:] = img * (1 - a) + (C(col) if not isinstance(col, np.ndarray) else col) * a


def add(img, m, col):
    img[:] = img + np.clip(m, 0, None)[..., None] * (C(col) if not isinstance(col, np.ndarray) else col)


def mask_draw(fn):
    im = Image.new("L", (W, H), 0)
    fn(ImageDraw.Draw(im))
    return A(im)


def P(x, y):
    return (x * SS, y * SS)


def mix(a, b, t):
    t = np.clip(t, 0, 1)
    if isinstance(t, np.ndarray) and t.ndim == 2:
        t = t[..., None]
    return C(a) * (1 - t) + C(b) * t


def noise(cells_x, seed, aspect=1.0):
    """ruído suave (0..1): grade aleatória pequena ampliada (bicúbico)"""
    r = np.random.default_rng(seed)
    cy = max(2, int(cells_x * H0 / W0 * aspect))
    g = r.random((cy, cells_x)).astype(np.float32)
    return A(L(g).resize((W, H), Image.BICUBIC))


def fbm(cells_x, seed, octaves=5, aspect=1.0):
    s = np.zeros((H, W), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        s += noise(cells_x * 2 ** o, seed + o * 31, aspect) * amp
        tot += amp
        amp *= 0.5
    return s / tot


def bez(pts, n=40):
    out = []
    Q = [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(Q) - 2):
        p0, p1, p2, p3 = Q[i - 1], Q[i], Q[i + 1], Q[i + 2]
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t ** 3) for j in range(2)))
    out.append(pts[-1])
    return out


def tube(path, w0, w1, prof=None):
    Lp, R = [], []
    n = len(path)
    for i, p in enumerate(path):
        a = path[max(0, i - 1)]
        b = path[min(n - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy) or 1
        nx, ny = -dy / ln, dx / ln
        t = i / (n - 1)
        w = (prof(t) if prof else w0 + (w1 - w0) * t) * 0.5
        Lp.append((p[0] + nx * w, p[1] + ny * w))
        R.append((p[0] - nx * w, p[1] - ny * w))
    return Lp + R[::-1]


def star5(d, x, y, r, fill=255, rot=0.0):
    pts = []
    for i in range(10):
        a = i * math.pi / 5 - math.pi / 2 + rot
        rr = r if i % 2 == 0 else r * 0.45
        pts.append(P(x + math.cos(a) * rr, y + math.sin(a) * rr))
    d.polygon(pts, fill=fill)


def sparkle(d, x, y, r, fill=255):
    pts = []
    for i in range(8):
        a = i * math.pi / 4 - math.pi / 2
        rr = r if i % 2 == 0 else r * 0.2
        pts.append(P(x + math.cos(a) * rr, y + math.sin(a) * rr))
    d.polygon(pts, fill=fill)


def blob(d, x, y, rx, ry, rng, k=9, jit=0.3, rot=0.0, fill=255):
    """mancha irregular (pinta de onça, respingo)"""
    pts = []
    ph = rng.random() * 6.28
    for i in range(k * 3):
        a = i / (k * 3) * 2 * math.pi
        r = 1.0 + jit * (0.6 * math.sin(a * 2 + ph) + 0.4 * math.sin(a * 3 + ph * 1.7)) + rng.uniform(-jit, jit) * 0.35
        px, py = math.cos(a) * rx * r, math.sin(a) * ry * r
        pts.append(P(x + px * math.cos(rot) - py * math.sin(rot), y + px * math.sin(rot) + py * math.cos(rot)))
    d.polygon(pts, fill=fill)


def finish(img, name, edge=None, seam=0.12):
    """costuras das células (24) e o bordo de ataque; reduz e salva"""
    if seam > 0:
        s = np.zeros((H, W), np.float32)
        for i in range(1, 24):
            x = int(W * i / 24)
            s[:, max(0, x - 2):x + 2] = 1
        img *= (1 - seam * s[..., None])
    if edge is not None:
        img[: 10 * SS] = C(edge) * 0.9
        img[10 * SS: 13 * SS] = C(INK)
    out = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((W0, H0), Image.LANCZOS)
    out.save(OUT % name)
    print("ok", OUT % name, out.size)


# =====================================================================================================
# NEBULOSA: espaço escuro com uma nuvem de gás (magenta, roxo e ciano) atravessando o velame, faixas de poeira,
# estrelas (pontinhos, médias com brilho e algumas com cruz), planeta listrado com anel, lua e cometa
# =====================================================================================================
def nebulosa():
    rng = random.Random(23)
    img = np.zeros((H, W, 3), np.float32)
    yc = 300 + 110 * np.sin(U * math.pi * 1.35 + 0.4) - 40 * V
    band = np.exp(-((Y - yc) / 190.0) ** 2 * 1.4)
    img[:] = mix((5, 5, 16), (20, 12, 46), band * 0.8)
    n1 = fbm(5, 101, 6)
    dens = np.clip((n1 - 0.36) * 2.4, 0, 1) * band
    n2 = fbm(4, 202, 4)
    n3 = fbm(6, 303, 4)
    col = mix((235, 52, 170), (118, 58, 235), n2)
    col = col * (1 - np.clip((n3 - 0.55) * 4, 0, 1)[..., None]) + C((40, 196, 246)) * np.clip((n3 - 0.55) * 4, 0, 1)[..., None]
    lanes = np.exp(-((fbm(9, 404, 4) - 0.5) / 0.035) ** 2) * band
    glow = dens ** 1.4 * (1 - 0.7 * lanes)
    img[:] = img + col * glow[..., None] * 1.05
    add(img, soft(dens ** 3, 6) * 0.5, (255, 220, 250))
    # estrelas
    def stars(d, n, rmin, rmax):
        for _ in range(n):
            x, y = rng.uniform(0, W0), rng.uniform(14, H0)
            r = rng.uniform(rmin, rmax)
            d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=int(255 * rng.uniform(0.35, 1.0)))
    tiny = mask_draw(lambda d: stars(d, 2600, 0.5, 1.1))
    add(img, tiny * 0.95, (235, 240, 255))
    med = mask_draw(lambda d: stars(d, 140, 1.4, 2.6))
    add(img, soft(med, 3) * 0.8, (150, 190, 255))
    add(img, med, (255, 255, 255))
    for _ in range(16):
        x, y = rng.uniform(40, W0 - 40), rng.uniform(40, H0 - 30)
        r = rng.uniform(14, 30)
        sk = mask_draw(lambda d: sparkle(d, x, y, r))
        add(img, soft(sk, 2) * 0.9 + sk, (200, 225, 255) if rng.random() < 0.6 else (255, 210, 240))
        gl = mask_draw(lambda d: d.ellipse([P(x - 4, y - 4), P(x + 4, y + 4)], fill=255))
        add(img, soft(gl, 6) * 1.2, (190, 215, 255))
    # planeta com anel (o anel passa atrás em cima e na frente embaixo)
    pcx, pcy, pr = 380.0, 330.0, 104.0
    ca, sa = math.cos(-0.32), math.sin(-0.32)
    lx, ly = (X - pcx) * ca - (Y - pcy) * sa, (X - pcx) * sa + (Y - pcy) * ca
    re = np.sqrt((lx / (pr * 2.15)) ** 2 + (ly / (pr * 2.15 * 0.26)) ** 2)
    ringm = np.clip((re - 0.62) * 60, 0, 1) * np.clip((1.0 - re) * 60, 0, 1)
    rb = 0.55 + 0.45 * np.sin(re * 70)
    ringm *= np.clip(rb * 1.3, 0, 1) * (1 - 0.8 * np.exp(-((re - 0.8) / 0.015) ** 2))
    ring_col = mix((232, 214, 176), (180, 150, 110), np.clip((re - 0.62) / 0.38, 0, 1))
    back = ringm * (ly < 0)
    front = ringm * (ly >= 0)
    paint(img, back * 0.85, ring_col)
    dx, dy = (X - pcx) / pr, (Y - pcy) / pr
    dd = dx * dx + dy * dy
    inside = np.clip((1 - dd) * 40, 0, 1)
    nz = np.sqrt(np.clip(1 - dd, 0, 1))
    shade = np.clip(0.45 * dx * 0 + (-0.55 * dx - 0.35 * dy + 0.75 * nz) * 0.9 + 0.15, 0.06, 1.1)
    lat = dy + 0.08 * (fbm(30, 505, 3) - 0.5)
    bands = 0.5 + 0.5 * np.sin(lat * 15 + 0.6 * np.sin(lat * 5))
    pcol = mix((236, 206, 150), (214, 126, 62), bands)
    pcol = pcol * (1 - np.clip((np.abs(lat - 0.25) - 0.0) * -20 + 1, 0, 1)[..., None] * 0.3)
    paint(img, inside, pcol * shade[..., None])
    rim = np.clip(1 - np.abs(np.sqrt(dd) - 1) * 18, 0, 1)
    add(img, soft(rim, 3) * 0.5, (255, 190, 120))
    paint(img, front * 0.9, ring_col * (0.75 + 0.25 * np.clip(-lx / (pr * 2), 0, 1))[..., None])
    # lua com crateras
    mcx, mcy, mr = 1668.0, 168.0, 40.0
    dx, dy = (X - mcx) / mr, (Y - mcy) / mr
    dd = dx * dx + dy * dy
    m_in = np.clip((1 - dd) * 30, 0, 1)
    nz = np.sqrt(np.clip(1 - dd, 0, 1))
    msh = np.clip(-0.5 * dx - 0.3 * dy + 0.8 * nz, 0.05, 1)
    mcol = C((190, 190, 200)) * (0.85 + 0.25 * fbm(80, 606, 3))[..., None]
    cr = mask_draw(lambda d: [d.ellipse([P(mcx + ox - rr, mcy + oy - rr), P(mcx + ox + rr, mcy + oy + rr)], fill=255) for ox, oy, rr in
                              [(-12, -8, 9), (14, 10, 7), (4, -20, 5), (-18, 16, 6), (20, -12, 4), (-2, 6, 4)]])
    mcol = mcol * (1 - 0.3 * cr[..., None])
    paint(img, m_in, mcol * msh[..., None])
    # cometa: cabeça brilhante e duas caudas
    hx, hy = 1290.0, 248.0
    tail = bez([(hx, hy), (hx + 180, hy - 70), (hx + 420, hy - 150), (hx + 640, hy - 210)], 30)
    tm = mask_draw(lambda d: d.polygon([P(*p) for p in tube(tail, 0, 0, lambda t: 6 + 70 * t ** 0.8)], fill=255))
    along = np.clip((X - hx) / 640, 0, 1)
    add(img, soft(tm, 6) * (1 - along) ** 1.3 * 0.9, (190, 230, 255))
    tail2 = bez([(hx, hy), (hx + 220, hy - 40), (hx + 520, hy - 60)], 30)
    tm2 = mask_draw(lambda d: d.polygon([P(*p) for p in tube(tail2, 0, 0, lambda t: 4 + 26 * t)], fill=255))
    add(img, soft(tm2, 4) * (1 - np.clip((X - hx) / 520, 0, 1)) * 0.7, (90, 150, 255))
    hd = mask_draw(lambda d: d.ellipse([P(hx - 9, hy - 9), P(hx + 9, hy + 9)], fill=255))
    add(img, soft(hd, 10) * 1.6 + hd, (230, 250, 255))
    # galáxia espiral pequena embaixo à direita
    gx, gy = 1820.0, 452.0
    dx, dy = (X - gx), (Y - gy) / 0.45
    rr = np.sqrt(dx * dx + dy * dy)
    th = np.arctan2(dy, dx)
    arms = (0.5 + 0.5 * np.cos(2 * th - rr / 9.0)) * np.exp(-rr / 34)
    add(img, arms * 0.9 + np.exp(-rr / 7) * 0.9, (200, 180, 255))
    finish(img, "nebulosa", edge=(40, 196, 246), seam=0.1)


# =====================================================================================================
# MAGMA: placas de rocha vulcânica (células) separadas por rachaduras de lava; dois rios de lava descendo do bordo de
# ataque, crosta escura boiando, calor avermelhado perto da lava e faíscas
# =====================================================================================================
def magma():
    rng = random.Random(31)
    r_np = np.random.default_rng(31)
    img = np.zeros((H, W, 3), np.float32)
    cs = 118.0
    nx, ny = int(W0 / cs) + 4, int(H0 / cs) + 4
    jit = r_np.random((ny, nx, 2)).astype(np.float32)
    gx = np.floor(X / cs).astype(np.int32)
    gy = np.floor(Y / cs).astype(np.int32)
    F1 = np.full((H, W), 1e9, np.float32)
    F2 = np.full((H, W), 1e9, np.float32)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cx_ = gx + ox
            cy_ = gy + oy
            jx = jit[np.clip(cy_ + 1, 0, ny - 1), np.clip(cx_ + 1, 0, nx - 1), 0]
            jy = jit[np.clip(cy_ + 1, 0, ny - 1), np.clip(cx_ + 1, 0, nx - 1), 1]
            px = (cx_ + 0.15 + 0.7 * jx) * cs
            py = (cy_ + 0.15 + 0.7 * jy) * cs
            d = np.sqrt((X - px) ** 2 + (Y - py) ** 2)
            F2 = np.where(d < F1, F1, np.minimum(F2, d))
            F1 = np.minimum(F1, d)
    wob = (fbm(60, 707, 3) - 0.5) * 14
    e = F2 - F1 + wob
    wc = 2.5 + 4.5 * fbm(20, 808, 2)
    core = np.clip((wc - e) / 2.0, 0, 1)
    halo = np.exp(-np.clip(e, 0, None) / 16.0)
    rock = C((34, 27, 25)) * (0.75 + 0.4 * fbm(140, 909, 3))[..., None]
    rock = rock * (0.8 + 0.3 * np.clip(1 - F1 / (cs * 0.62), 0, 1))[..., None]
    img[:] = rock
    paint(img, halo * 0.75, (130, 22, 6))
    # rios de lava
    def river(d, pts, w):
        pth = bez(pts, 30)
        d.polygon([P(*p) for p in tube(pth, 0, 0, lambda t: w * (0.55 + 0.45 * math.sin(math.pi * min(1, t * 1.1)) ** 0.5))], fill=255)
    rv = mask_draw(lambda d: (river(d, [(1010, -10), (980, 120), (900, 230), (760, 330), (620, 470), (560, 590)], 46),
                              river(d, [(1030, -10), (1070, 140), (1180, 250), (1330, 350), (1460, 480), (1510, 590)], 40),
                              river(d, [(905, 225), (820, 300), (700, 330), (520, 360), (360, 420)], 24),
                              river(d, [(1190, 258), (1280, 300), (1420, 300), (1580, 330), (1740, 400)], 22)))
    rv = np.clip(soft(rv, 1.5) * 1.1 + (fbm(90, 111, 2) - 0.5) * 0.25, 0, 1)
    rv = np.clip((rv - 0.35) * 4, 0, 1)
    halo2 = soft(rv, 14)
    paint(img, np.clip(halo2 * 1.4, 0, 1) * 0.85, (150, 26, 6))
    lav = np.maximum(core, rv)
    heat = 0.35 + 0.65 * fbm(9, 1234, 3)
    flow = fbm(70, 222, 3, aspect=0.6)
    hot_c = core * np.clip(1 - e / 6, 0, 1) * heat
    mid = shrink(rv, 7)
    hot_r = rv * (0.42 + 0.28 * flow) + mid * (0.18 + 0.3 * np.clip((flow - 0.45) * 3, 0, 1))
    hot = np.clip(np.maximum(hot_c, hot_r), 0, 1)

    def ramp(t):
        stops = [(0.0, (120, 14, 4)), (0.35, (236, 70, 10)), (0.62, (255, 140, 22)), (0.85, (255, 214, 90)), (1.0, (255, 246, 196))]
        out = np.zeros(t.shape + (3,), np.float32)
        for (t0, c0), (t1, c1) in zip(stops[:-1], stops[1:]):
            k = np.clip((t - t0) / (t1 - t0), 0, 1)[..., None]
            seg = ((t >= t0) & (t <= t1))[..., None]
            out = np.where(seg, C(c0) * (1 - k) + C(c1) * k, out)
        return out
    paint(img, lav, ramp(hot))
    # crosta escura boiando nos rios
    crust = np.clip((fbm(110, 333, 3) - 0.6) * 8, 0, 1) * shrink(rv, 3)
    paint(img, crust * 0.85, (40, 22, 18))
    add(img, soft(lav, 5) * 0.45, (255, 90, 20))
    # faíscas
    sp = mask_draw(lambda d: [d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=255) for x, y, r in
                              [(rng.uniform(300, 1750), rng.uniform(20, 560), rng.uniform(1.2, 3.2)) for _ in range(260)]])
    near = np.clip(halo2 * 3 + halo * 0.6, 0, 1)
    add(img, (soft(sp, 3) * 1.4 + sp) * near, (255, 170, 60))
    img[: 18 * SS] = C((20, 14, 12))
    img[13 * SS: 16 * SS] = C((255, 120, 20))
    finish(img, "magma", edge=None, seam=0.1)


# =====================================================================================================
# BANDEIRADA: branco com o quadriculado de chegada balançando nas pontas (os quadrados vão se soltando e sumindo
# para o meio), faixas de velocidade em diagonal e o número 77 num círculo
# =====================================================================================================
def bandeirada():
    rng = random.Random(61)
    r_np = np.random.default_rng(61)
    img = np.zeros((H, W, 3), np.float32)
    img[:] = C((240, 240, 236)) * (0.96 + 0.05 * fbm(40, 71, 3))[..., None]
    sq = 58.0
    for side in (-1, 1):
        xl = X if side < 0 else (W0 - X)
        fx = xl + 16 * np.sin(Y * 0.021 + xl * 0.006)
        fy = Y + 12 * np.sin(xl * 0.017 + 0.7)
        ix = np.floor(fx / sq).astype(np.int32)
        iy = np.floor(fy / sq).astype(np.int32)
        rnd = r_np.random((64, 64)).astype(np.float32)
        rv = rnd[np.clip(iy + 4, 0, 63), np.clip(ix + 4, 0, 63)]
        fade = np.clip((660 - xl) / 360, 0, 1)
        size = np.clip(fade * 1.6 - rv * 0.75, 0, 1) * (fade < 0.999) + (fade >= 0.999)
        lx = fx / sq - ix - 0.5
        ly = fy / sq - iy - 0.5
        half = 0.5 * size
        sqm = np.clip((half - np.maximum(np.abs(lx), np.abs(ly))) * sq * SS * 0.6, 0, 1)
        black = ((ix + iy) % 2 == 0)
        fold = 0.82 + 0.18 * np.cos(Y * 0.021 + xl * 0.006 + 1.2)
        m = sqm * black * (size > 0.02)
        paint(img, m, C((16, 16, 18)) * fold[..., None])
        img *= (1 - (1 - fold[..., None]) * 0.5 * np.clip(fade * 1.5 - 0.2, 0, 1)[..., None])
    # faixas de velocidade
    def stripe(d, off, w):
        a = math.radians(-14)
        ca, sa = math.cos(a), math.sin(a)
        cx, cy = 1024, 300 + off
        L_ = 760
        pts = [(cx - ca * L_ - sa * w / 2, cy - sa * L_ + ca * w / 2), (cx + ca * L_ - sa * w / 2, cy + sa * L_ + ca * w / 2),
               (cx + ca * L_ + sa * w / 2, cy + sa * L_ - ca * w / 2), (cx - ca * L_ + sa * w / 2, cy - sa * L_ - ca * w / 2)]
        d.polygon([P(*p) for p in pts], fill=255)
    taper = np.clip(1 - (np.abs(X - 1024) - 420) / 360, 0, 1)
    s1 = mask_draw(lambda d: stripe(d, -70, 74)) * taper
    s2 = mask_draw(lambda d: stripe(d, 8, 40)) * taper
    s3 = mask_draw(lambda d: stripe(d, 58, 18)) * taper
    paint(img, soft(shift(np.maximum(np.maximum(s1, s2), s3), 4, 6), 3) * 0.3, (0, 0, 0))
    paint(img, s1, (222, 30, 32))
    paint(img, s2, (18, 18, 20))
    paint(img, s3, (222, 30, 32))
    # riscos de movimento
    def lines(d):
        for _ in range(26):
            y = rng.uniform(80, 520)
            x0 = rng.uniform(380, 900)
            ln = rng.uniform(120, 320)
            d.polygon([P(x0, y - 2.2), P(x0 + ln, y - 0.4), P(x0 + ln, y + 0.4), P(x0, y + 2.2)], fill=255)
            x1 = rng.uniform(1150, 1650)
            d.polygon([P(x1 + ln, y - 2.2), P(x1, y - 0.4), P(x1, y + 0.4), P(x1 + ln, y + 2.2)], fill=255)
    paint(img, mask_draw(lines) * 0.55, (30, 30, 34))
    # número no círculo
    cx, cy, R = 1024.0, 292.0, 132.0
    ring = mask_draw(lambda d: d.ellipse([P(cx - R - 16, cy - R - 16), P(cx + R + 16, cy + R + 16)], fill=255))
    paint(img, soft(shift(ring, 5, 8), 4) * 0.4, (0, 0, 0))
    paint(img, ring, (222, 30, 32))
    paint(img, mask_draw(lambda d: d.ellipse([P(cx - R - 4, cy - R - 4), P(cx + R + 4, cy + R + 4)], fill=255)), (18, 18, 20))
    paint(img, mask_draw(lambda d: d.ellipse([P(cx - R + 6, cy - R + 6), P(cx + R - 6, cy + R - 6)], fill=255)), (246, 246, 242))
    font = ImageFont.truetype(FONT, int(196 * SS))
    t = Image.new("L", (W, H), 0)
    td = ImageDraw.Draw(t)
    bb = td.textbbox((0, 0), "77", font=font)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    td.text((cx * SS - tw / 2 - bb[0], cy * SS - th / 2 - bb[1]), "77", font=font, fill=255)
    sh = 0.22
    t = t.transform((W, H), Image.AFFINE, (1, sh, -sh * cy * SS, 0, 1, 0), resample=Image.BICUBIC)
    tm = A(t)
    paint(img, shift(tm, 4, 5) * 0.9, (222, 30, 32))
    paint(img, tm, (18, 18, 20))
    img[: 10 * SS] = C((18, 18, 20))
    img[10 * SS: 14 * SS] = C((222, 30, 32))
    finish(img, "bandeirada", edge=None, seam=0.1)


# =====================================================================================================
# FOLIA: roxo para magenta com luzes, faixa de lantejoulas douradas no bordo de ataque, serpentinas em espiral,
# confete e, no meio, uma máscara dourada com plumas coloridas
# =====================================================================================================
def folia():
    rng = random.Random(71)
    img = np.zeros((H, W, 3), np.float32)
    img[:] = mix((58, 14, 104), (176, 26, 132), np.clip(U * 0.7 + V * 0.5 - 0.1, 0, 1))
    for (hx, hy, rx, ry, k) in [(0.25, 0.5, 0.22, 0.6, 0.25), (0.75, 0.45, 0.2, 0.6, 0.25), (0.5, 0.55, 0.16, 0.5, 0.3)]:
        add(img, np.exp(-(((U - hx) / rx) ** 2 + ((V - hy) / ry) ** 2) * 2.5) * k, (255, 120, 220))
    glit = (r := np.random.default_rng(72)).random((H, W)).astype(np.float32)
    add(img, np.clip((glit - 0.985) * 40, 0, 1) * 0.5, (255, 220, 255))
    lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    pal = [(60, 220, 110), (255, 214, 40), (40, 210, 240), (255, 120, 30), (250, 250, 250), (255, 70, 150)]
    # serpentinas: fitas soltas em ondas e laçadas largas; a fita fica fina e escura quando vira de lado
    spots = [(170, 150), (420, 420), (640, 120), (250, 330), (1380, 110), (1560, 400), (1840, 200), (1250, 470),
             (880, 500), (1900, 470), (90, 470), (1700, 90)]
    for i, (x0, y0) in enumerate(spots):
        x0 += rng.uniform(-40, 40)
        y0 += rng.uniform(-30, 30)
        a0 = rng.uniform(0, 6.28)
        L_ = rng.uniform(260, 420)
        loops = rng.choice([1, 2, 2, 3])
        R_ = rng.uniform(18, 30)
        base = pal[i % len(pal)]
        N = 220
        pts = []
        for j in range(N + 1):
            t = j / N
            ang = a0 + math.sin(t * 3.0 + i) * 0.6
            ox = x0 + math.cos(ang) * L_ * (t - 0.5)
            oy = y0 + math.sin(ang) * L_ * (t - 0.5) * 0.5
            th = t * loops * 6.2832 + i
            env = math.sin(math.pi * t) ** 0.6
            pts.append((ox + math.cos(th) * R_ * env, oy + math.sin(th) * R_ * 0.8 * env))
        for j in range(N):
            (ax, ay), (bx, by) = pts[j], pts[j + 1]
            tw = math.cos(j / N * (loops * 2 + 3) * 3.1416 + i)
            wd = 2.0 + 4.0 * abs(tw)
            sh = 0.62 + 0.38 * abs(tw)
            c = tuple(int(min(255, v * sh)) for v in base) + (255,)
            ln = math.hypot(bx - ax, by - ay) or 1
            nx, ny = -(by - ay) / ln * wd, (bx - ax) / ln * wd
            d.polygon([P(ax + nx, ay + ny), P(bx + nx, by + ny), P(bx - nx, by - ny), P(ax - nx, ay - ny)], fill=c)
    # confete
    for _ in range(520):
        x, y = rng.uniform(0, W0), rng.uniform(20, H0)
        c = pal[rng.randrange(len(pal))] + (255,)
        if rng.random() < 0.5:
            r_ = rng.uniform(3.5, 6.5)
            d.ellipse([P(x - r_, y - r_), P(x + r_, y + r_)], fill=c)
        else:
            a = rng.uniform(0, 3.14)
            s_ = rng.uniform(4, 7)
            d.polygon([P(x + math.cos(a + q * 1.5708) * s_, y + math.sin(a + q * 1.5708) * s_) for q in range(4)], fill=c)
    la = np.asarray(lay, np.float32) / 255.0
    paint(img, soft(shift(la[..., 3], 2, 3), 1.5) * 0.35, (20, 0, 30))
    paint(img, la[..., 3], la[..., :3])
    # máscara dourada no meio, com plumas saindo do lado direito para cima
    cx, cy = 1024.0, 300.0
    def plume(d2, ang, ln, w):
        ex, ey = cx + 150 + math.cos(ang) * ln, cy - 40 + math.sin(ang) * ln
        mx, my = cx + 150 + math.cos(ang) * ln * 0.5 + 18, cy - 40 + math.sin(ang) * ln * 0.5
        pts = bez([(cx + 150, cy - 40), (mx, my), (ex, ey)], 20)
        d2.polygon([P(*p) for p in tube(pts, 0, 0, lambda t: w * (0.3 + 0.7 * math.sin(math.pi * min(1, t * 1.05)) ** 0.7))], fill=255)
        return ex, ey
    pcol = [(40, 200, 110), (150, 60, 230), (30, 190, 220), (40, 200, 110), (150, 60, 230), (30, 190, 220), (255, 200, 40)]
    for i, ang_d in enumerate([-120, -100, -80, -62, -44, -28, -12]):
        ang = math.radians(ang_d)
        ln = 250 - abs(ang_d + 66) * 1.3
        holder = {}
        pm = mask_draw(lambda d2: holder.setdefault("e", plume(d2, ang, ln, 52)))
        ex, ey = holder["e"]
        paint(img, grow(pm, 2.5), (30, 8, 40))
        paint(img, pm, pcol[i])
        # barbas e olho da pluma
        paint(img, pm * (1 - shift(pm, 2, 2)) * 0.6, (255, 255, 255))
        eye = mask_draw(lambda d2: d2.ellipse([P(ex - 16, ey - 13), P(ex + 16, ey + 13)], fill=255))
        paint(img, eye * pm, (255, 210, 60))
        eye2 = mask_draw(lambda d2: d2.ellipse([P(ex - 9, ey - 8), P(ex + 9, ey + 8)], fill=255))
        paint(img, eye2 * pm, (20, 40, 120))
    def mask_shape(d2):
        top = bez([(cx - 230, cy - 70), (cx - 150, cy - 40), (cx - 60, cy - 46), (cx, cy - 20), (cx + 60, cy - 46), (cx + 150, cy - 40), (cx + 230, cy - 70)], 16)
        bot = bez([(cx + 230, cy - 70), (cx + 200, cy + 40), (cx + 110, cy + 70), (cx + 30, cy + 50), (cx, cy + 20), (cx - 30, cy + 50), (cx - 110, cy + 70), (cx - 200, cy + 40), (cx - 230, cy - 70)], 16)
        d2.polygon([P(*p) for p in top + bot], fill=255)
    mk = mask_draw(mask_shape)
    def eyes(d2):
        for sd in (-1, 1):
            ex = cx + sd * 100
            pts = []
            for j in range(40):
                a = j / 40 * 6.28
                pts.append((ex + math.cos(a) * 52, cy + 4 + math.sin(a) * 24 - sd * math.cos(a) * 8))
            d2.polygon([P(*p) for p in pts], fill=255)
    ey_m = mask_draw(eyes)
    paint(img, soft(shift(mk, 6, 9), 5) * 0.5, (20, 0, 30))
    paint(img, grow(mk, 4), (30, 10, 20))
    gg = np.clip((Y - (cy - 70)) / 140, 0, 1)
    paint(img, mk, mix((255, 226, 110), (196, 120, 24), gg))
    rim_in = shrink(mk, 9) * (1 - shrink(mk, 12))
    paint(img, soft(rim_in, 1) * 0.55, (160, 90, 12))
    for sd in (-1, 1):
        gem = mask_draw(lambda d2: d2.ellipse([P(cx + sd * 178 - 9, cy - 36 - 9), P(cx + sd * 178 + 9, cy - 36 + 9)], fill=255))
        paint(img, grow(gem, 2), (60, 20, 10))
        paint(img, gem, (40, 210, 240))
        paint(img, gem * (1 - shift(gem, -3, -3)), (220, 255, 255))
    gem = mask_draw(lambda d2: d2.polygon([P(cx, cy - 12), P(cx + 11, cy + 4), P(cx, cy + 16), P(cx - 11, cy + 4)], fill=255))
    paint(img, grow(gem, 2), (60, 20, 10))
    paint(img, gem, (255, 70, 150))
    paint(img, gem * (1 - shift(gem, -3, -3)), (255, 220, 240))
    paint(img, mk * (1 - shift(mk, 3, 4)) * 0.8, (255, 250, 220))
    paint(img, grow(ey_m, 4) * mk, (30, 10, 20))
    paint(img, ey_m, mix((58, 14, 104), (120, 20, 120), 0.5))
    # brilhos
    sk = mask_draw(lambda d2: [sparkle(d2, rng.uniform(40, 2000), rng.uniform(70, 560), rng.uniform(8, 16)) for _ in range(30)])
    add(img, soft(sk, 2) * 0.6 + sk, (255, 240, 200))
    # lantejoulas douradas no bordo de ataque
    r0 = 9.0
    rowi = np.floor((Y - 2) / 13).astype(np.int32)
    ok = (rowi >= 0) & (rowi < 4)
    cyy = 8 + rowi * 13
    off = (rowi % 2) * r0
    cxx = np.round((X - off) / (2 * r0)) * 2 * r0 + off
    dd = np.sqrt((X - cxx) ** 2 + (Y - cyy) ** 2)
    seq = np.clip((r0 - dd) * 1.2, 0, 1) * ok
    shade = np.clip(1 - np.sqrt((X - cxx + 3) ** 2 + (Y - cyy + 3) ** 2) / (r0 * 1.4), 0, 1)
    rnd = (np.sin(cxx * 12.9898 + cyy * 78.233) * 43758.5453) % 1.0
    band = (Y < 58).astype(np.float32)
    paint(img, band, (60, 30, 8))
    gold = mix((170, 110, 20), (255, 236, 150), shade * 0.8 + rnd * 0.4)
    paint(img, seq, gold)
    img[58 * SS: 61 * SS] = C((255, 214, 90))
    finish(img, "folia", edge=None, seam=0.1)


# =====================================================================================================
# GRAFITES (desenhos, sem letras): símbolos de significado bom pintados como grafite de muro — contorno preto e
# branco grosso, bloco 3D, escorridos, brilhos, respingos, setas e névoa de spray. Tudo desenhado aqui.
# =====================================================================================================
def grad(t, cols):
    """cores em sequência ao longo de t (0..1)"""
    t = np.clip(t, 0, 1)
    xs = np.linspace(0, 1, len(cols))
    cs = np.array(cols, np.float32) / 255.0
    return np.stack([np.interp(t, xs, cs[:, j]) for j in range(3)], -1).astype(np.float32)


def extrude(m, dx, dy, n):
    """bloco 3D: a máscara arrastada n passos de (dx, dy), sem a própria máscara"""
    e = np.zeros_like(m)
    for k in range(1, n + 1):
        e = np.maximum(e, shift(m, dx * k, dy * k))
    return np.clip(e - m, 0, 1)


def outl(img, m, rs=(13, 10, 4), cols=(INK, WHITE, INK), shadow=0.55, sd=(8, 10)):
    """contornos de grafite (de fora para dentro) com sombra no muro"""
    if shadow:
        paint(img, soft(shift(grow(m, rs[0]), sd[0], sd[1]), 6) * shadow, (0, 0, 0))
    for r, c in zip(rs, cols):
        paint(img, grow(m, r), c)


def gloss(img, m, r=8, k=0.9, dx=6, dy=8):
    """brilho em meia-lua do lado de cima/esquerda"""
    s = shrink(m, r)
    paint(img, soft(s * (1 - shift(s, dx, dy)), 0.8) * k, WHITE)


def drips_at(m, xs, rng, ln=(20, 70), wd=(8, 13)):
    """escorridos de tinta saindo do pé da forma, nas colunas xs"""
    def f(d):
        for x in xs:
            ys = np.nonzero(m[:, int(x * SS)] > 0.5)[0]
            if len(ys) == 0:
                continue
            bot = ys.max() / SS
            l_, w_ = rng.uniform(*ln), rng.uniform(*wd)
            d.rounded_rectangle([P(x - w_ / 2, bot - 10), P(x + w_ / 2, bot + l_)], radius=int(w_ * SS / 2), fill=255)
            d.ellipse([P(x - w_ * 0.85, bot + l_ - w_ * 0.7), P(x + w_ * 0.85, bot + l_ + w_)], fill=255)
    return mask_draw(f)


def mist(img, hx, hy, r, col, k, glow=False):
    """névoa de spray redonda (hx, hy em 0..1)"""
    d = ((U - hx) / r) ** 2 + ((V - hy) * 0.28 / r) ** 2
    (add if glow else paint)(img, np.exp(-d * 2.0) * k, col)


def splats(rng, n, area=(0, 0, W0, H0), rmax=7.0):
    """respingos de tinta"""
    def f(d):
        for _ in range(n):
            x, y = rng.uniform(area[0], area[2]), rng.uniform(area[1], area[3])
            r = rng.random() ** 3 * rmax + 1.2
            d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=255)
    return mask_draw(f)


def grain(sigma=50):
    return A(Image.effect_noise((W // 2, H // 2), sigma).resize((W, H), Image.BILINEAR))


def bricks(img, bh=30, bw=78, k=0.25):
    """muro de tijolos discreto"""
    row = np.floor(Y / bh)
    bx = (X + (row % 2) * bw / 2) % bw
    mortar = (((Y % bh) < 3) | (bx < 3)).astype(np.float32)
    bid = row * 97 + np.floor((X + (row % 2) * bw / 2) / bw)
    tone = (np.sin(bid * 12.9898) * 43758.5453) % 1.0
    img *= (0.9 + 0.12 * tone[..., None]) * (1 - k * mortar[..., None])


def halftone(cell, amount):
    """retícula de pontinhos (amount 0..1 = tamanho do ponto)"""
    gx = (X % cell) - cell / 2
    gy = ((Y + (np.floor(X / cell) % 2) * cell / 2) % cell) - cell / 2
    return np.clip(amount * cell * 0.4 - np.sqrt(gx * gx + gy * gy) + 0.5, 0, 1)


def brush(img, path, w, col, alpha=0.9):
    """pincelada larga de spray, com estrias"""
    pts = bez(path, 30)
    m = mask_draw(lambda d: d.polygon([P(*p) for p in tube(pts, 0, 0, lambda t: w * (0.35 + 0.65 * math.sin(math.pi * min(1, t * 1.15)) ** 0.5))], fill=255))
    streak = A(Image.effect_noise((W // 40, H // 2), 60).resize((W, H), Image.BICUBIC))
    m = soft(m, 1.5) * (0.72 + 0.28 * streak)
    paint(img, shift(m, 6, 7) * 0.4, INK)
    paint(img, m * alpha, col)


def arrow_mask(path, w):
    """seta de grafite: corpo afinando e ponta triangular"""
    def f(d):
        pts = bez(path, 20)
        d.polygon([P(*p) for p in tube(pts, w, w * 0.75)], fill=255)
        ex, ey = pts[-1]
        a = math.atan2(ey - pts[-4][1], ex - pts[-4][0])
        tip = (ex + math.cos(a) * w * 1.7, ey + math.sin(a) * w * 1.7)
        l = (ex + math.cos(a + 1.57) * w * 1.3 - math.cos(a) * w * 0.3, ey + math.sin(a + 1.57) * w * 1.3 - math.sin(a) * w * 0.3)
        r = (ex - math.cos(a + 1.57) * w * 1.3 - math.cos(a) * w * 0.3, ey - math.sin(a + 1.57) * w * 1.3 - math.sin(a) * w * 0.3)
        d.polygon([P(*tip), P(*l), P(*r)], fill=255)
    return mask_draw(f)


def capsule(d, p0, p1, w, fill=255):
    """traço de ponta redonda (p0, p1 já em pixels da imagem grande)"""
    r = w * SS / 2
    d.line([p0, p1], fill=fill, width=max(1, int(w * SS)))
    for (x, y) in (p0, p1):
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def heart(d, x, y, r, rot=0.0, fill=255):
    pts = []
    for k in range(72):
        t = k / 72 * 2 * math.pi
        hx = math.sin(t) ** 3 * r
        hy = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16 * r - r * 0.15
        pts.append(P(x + hx * math.cos(rot) - hy * math.sin(rot), y + hx * math.sin(rot) + hy * math.cos(rot)))
    d.polygon(pts, fill=fill)


def cloud(d, x, y, w, h, rng, fill=255):
    """nuvem de desenho: base achatada e bolotas em cima"""
    d.ellipse([P(x - w / 2, y - h * 0.3), P(x + w / 2, y + h * 0.3)], fill=fill)
    nb = max(3, int(w / h * 1.6))
    for i in range(nb):
        t = (i + 0.5) / nb
        r = h * (0.3 + 0.38 * math.sin(math.pi * t) ** 0.7) * rng.uniform(0.85, 1.12)
        bx, by = x - w / 2 + w * (0.1 + 0.8 * t), y - h * 0.05 - r * 0.55
        d.ellipse([P(bx - r, by - r), P(bx + r, by + r)], fill=fill)


def leaf(d, x, y, ln, wd, ang, fill=255):
    """folha (pontuda nas duas pontas) saindo de (x, y)"""
    ca, sa = math.cos(ang), math.sin(ang)
    side = [(t * ln, wd * 0.5 * math.sin(math.pi * t) ** 0.75) for t in np.linspace(0, 1, 30)]
    pts = side + [(px, -py) for px, py in side[::-1]]
    d.polygon([P(x + px * ca - py * sa, y + px * sa + py * ca) for px, py in pts], fill=fill)


def paint_flower(img, cx, cy, r, n, col, ccol, rot=0.0, pw=0.34):
    """flor de grafite: pétalas com contorno, riscos entre elas e miolo"""
    def f(d):
        for i in range(n):
            a = rot + i / n * 2 * math.pi
            ca, sa = math.cos(a), math.sin(a)
            pts = []
            for k in range(28):
                t = k / 28 * 2 * math.pi
                ex, ey = r * 0.55 + r * 0.45 * math.cos(t), r * pw * math.sin(t)
                pts.append(P(cx + ex * ca - ey * sa, cy + ex * sa + ey * ca))
            d.polygon(pts, fill=255)
    pet = mask_draw(f)
    ctr = mask_draw(lambda d: d.ellipse([P(cx - r * 0.3, cy - r * 0.3), P(cx + r * 0.3, cy + r * 0.3)], fill=255))
    paint(img, soft(shift(grow(pet, 4), 5, 7), 4) * 0.45, (0, 0, 0))
    paint(img, grow(pet, 4), INK)
    c = np.array(col, np.float32)
    light = tuple(int(v) for v in c + (255 - c) * 0.55)
    paint(img, pet, mix(light, col, np.clip(np.hypot(X - cx, Y - cy) / r, 0, 1)))
    sep = mask_draw(lambda d: [d.line([P(cx, cy), P(cx + math.cos(rot + (i + 0.5) / n * 2 * math.pi) * r * 0.62,
                                                     cy + math.sin(rot + (i + 0.5) / n * 2 * math.pi) * r * 0.62)],
                                      fill=255, width=int(max(2, r * 0.05) * SS)) for i in range(n)])
    paint(img, sep * pet, INK)
    paint(img, pet * (1 - shift(pet, 3, 4)) * 0.5, WHITE)
    paint(img, grow(ctr, 3), INK)
    paint(img, ctr, ccol)
    paint(img, ctr * (1 - shift(ctr, 3, 3)) * 0.6, WHITE)


def peace(cx, cy, R):
    """símbolo da paz: (disco inteiro, símbolo)"""
    dx, dy = X - cx, Y - cy
    dist = np.hypot(dx, dy)
    t = 0.17 * R
    disc = np.clip((R - dist) * SS * 0.5, 0, 1)
    ring = disc * np.clip((dist - (R - t)) * SS * 0.5, 0, 1)
    inner = np.clip((R - t * 0.5 - dist) * SS * 0.5, 0, 1)
    s2 = math.sqrt(0.5)
    vline = np.clip((t / 2 - np.abs(dx)) * SS * 0.5, 0, 1)
    d1 = np.clip((t / 2 - np.abs(dx + dy) * s2) * SS * 0.5, 0, 1) * ((dy - dx) > 0)
    d2 = np.clip((t / 2 - np.abs(dx - dy) * s2) * SS * 0.5, 0, 1) * ((dx + dy) > 0)
    return disc, np.maximum(ring, np.maximum(vline, np.maximum(d1, d2)) * inner)


def person(d, x, yb, dress=False, fill=255):
    """pessoa de mãos dadas (boneco de papel): x = meio, yb = pés; mãos em x-64 e x+64"""
    d.ellipse([P(x - 28, yb - 274), P(x + 28, yb - 218)], fill=fill)
    d.polygon([P(x - 30, yb - 210), P(x + 30, yb - 210), P(x + 24, yb - 128), P(x - 24, yb - 128)], fill=fill)
    for s in (-1, 1):
        d.ellipse([P(x + s * 24 - 12, yb - 216), P(x + s * 24 + 12, yb - 192)], fill=fill)
        capsule(d, P(x + s * 24, yb - 204), P(x + s * 64, yb - 170), 20, fill)
        d.ellipse([P(x + s * 64 - 12, yb - 182), P(x + s * 64 + 12, yb - 158)], fill=fill)
        capsule(d, P(x + s * 12, yb - 134), P(x + s * 22, yb - 14), 22, fill)
        d.ellipse([P(x + s * 26 - 15, yb - 17), P(x + s * 26 + 15, yb + 1)], fill=fill)
    if dress:
        d.polygon([P(x - 24, yb - 150), P(x + 24, yb - 150), P(x + 46, yb - 62), P(x - 46, yb - 62)], fill=fill)


# ---------------------------------------------------------------------------------------------------
# AMOR: muro de tijolos roxo com raios saindo do meio; coração gordo em 3D (rosa -> vermelho, brilho, escorridos)
# em cima de uma explosão amarela, setas ciano saindo para os lados e setinhas rosa subindo; coraçõezinhos
# voando; nas pontas, dois corações juntos. Sem letras.
# ---------------------------------------------------------------------------------------------------
def amor():
    rng = random.Random(301)
    PINK, PINK_L, RED, RED_D = (255, 96, 156), (255, 186, 212), (236, 30, 72), (140, 8, 48)
    PURP, PURP_D, CYAN, CYAN_D = (122, 46, 184), (44, 12, 78), (30, 220, 240), (10, 120, 160)
    YEL, ORA = (255, 224, 46), (255, 140, 30)
    CX, CY = 1024, 286
    img = np.zeros((H, W, 3), np.float32)
    img[:] = mix((24, 16, 38), (54, 34, 74), fbm(60, 303, 4) * 1.3 - 0.15)
    bricks(img)
    img *= (0.9 + 0.2 * grain(50)[..., None])
    ang = np.arctan2(Y - CY, X - CX)
    rays = (np.sin(ang * 14) > 0.15).astype(np.float32)
    fall = np.clip(1 - np.hypot(X - CX, (Y - CY) * 1.6) / 900, 0, 1)
    paint(img, soft(rays, 1) * fall * 0.35, (100, 38, 156))
    for hx, hy, r, col, k in [(0.5, 0.5, 0.2, (255, 60, 150), 0.25), (0.22, 0.6, 0.15, CYAN, 0.16),
                              (0.78, 0.6, 0.15, CYAN, 0.16), (0.07, 0.45, 0.1, (255, 60, 150), 0.3),
                              (0.93, 0.45, 0.1, (255, 60, 150), 0.3)]:
        mist(img, hx, hy, r, col, k)
    paint(img, halftone(13, np.clip((np.abs(U - 0.5) - 0.28) / 0.2, 0, 1)) * 0.35, PINK)
    for col in (PINK, CYAN, YEL, WHITE):
        paint(img, splats(rng, 30) * 0.8, col)
    sp = mask_draw(lambda d: [sparkle(d, rng.uniform(40, 2000), rng.uniform(30, 550), rng.uniform(5, 12)) for _ in range(24)])
    paint(img, sp * 0.9, WHITE)

    # explosão atrás do coração (duas camadas)
    def burst(d, r0, r1, n, ys, rot):
        pts = []
        for i in range(n * 2):
            a = rot + i / (n * 2) * 2 * math.pi
            r = (r1 if i % 2 == 0 else r0) * (1 + 0.08 * math.sin(i * 2.3))
            pts.append(P(CX + math.cos(a) * r, CY + 8 + math.sin(a) * r * ys))
        d.polygon(pts, fill=255)
    b1 = mask_draw(lambda d: burst(d, 186, 280, 16, 0.84, 0.1))
    b2 = mask_draw(lambda d: burst(d, 150, 214, 16, 0.84, 0.3))
    outl(img, b1, (6,), (INK,), 0.5)
    rd = np.clip(np.hypot(X - CX, (Y - CY) / 0.84) / 280, 0, 1)
    paint(img, b1, grad(rd, [YEL, YEL, ORA]))
    paint(img, halftone(11, np.clip(rd * 1.4 - 0.5, 0, 1)) * b1 * 0.45, (230, 90, 20))
    paint(img, grow(b2, 3) * (1 - b2) * 0.8, ORA)
    paint(img, b2, grad(rd, [(255, 250, 210), (255, 238, 120)]))

    # setas (atrás do coração)
    big = np.maximum(arrow_mask([(CX - 110, CY + 70), (CX - 300, CY + 150), (CX - 470, CY + 100), (CX - 560, CY - 10),
                                 (CX - 640, CY - 60)], 30),
                     arrow_mask([(CX + 110, CY - 50), (CX + 300, CY - 150), (CX + 470, CY - 100), (CX + 560, CY + 10),
                                 (CX + 640, CY + 60)], 30))
    small = np.maximum(arrow_mask([(CX - 70, CY - 90), (CX - 130, CY - 170), (CX - 220, CY - 196)], 17),
                       arrow_mask([(CX + 80, CY - 100), (CX + 150, CY - 170), (CX + 240, CY - 186)], 17))
    arr = np.maximum(big, small)
    outl(img, arr, (11, 8, 3))
    paint(img, big, grad((np.abs(X - CX) - 100) / 600, [CYAN, (120, 240, 255), CYAN, CYAN_D]))
    paint(img, small, PINK)
    gloss(img, arr, 3, 0.8, 3, 4)

    # coraçõezinhos voando
    for x, y, r, col, rot in [(560, 120, 34, PINK, -0.3), (690, 502, 26, RED, 0.2), (1450, 72, 30, CYAN, 0.25),
                              (1500, 476, 36, PINK, -0.2), (440, 56, 18, WHITE, 0.1), (1236, 520, 20, YEL, -0.1),
                              (420, 480, 22, YEL, 0.3), (1640, 150, 24, WHITE, -0.3), (330, 110, 16, PINK, 0.2),
                              (1720, 470, 18, YEL, -0.2), (1350, 420, 18, WHITE, 0.2), (700, 210, 16, YEL, -0.2)]:
        m = mask_draw(lambda d: heart(d, x, y, r, rot))
        outl(img, m, (4,), (INK,), 0.45, (4, 6))
        paint(img, m, col)
        paint(img, m * (1 - shift(m, 3, 4)) * 0.7, WHITE)

    # coração principal
    hm = mask_draw(lambda d: heart(d, CX, CY, 150, rot=-0.08))
    dr = drips_at(hm, [CX - 96, CX - 50, CX + 6, CX + 44, CX + 92], rng, (26, 84), (10, 15))
    fillm = np.clip(hm + dr, 0, 1)
    ext = np.clip(extrude(hm, 0.6, 1.0, 20) - fillm, 0, 1)
    allp = np.clip(fillm + ext, 0, 1)
    outl(img, allp)
    eg = np.clip((Y - (CY - 140)) / 320, 0, 1)
    paint(img, ext, mix(PURP, PURP_D, eg))
    paint(img, ext * (1 - shift(ext, -2.5, -2.5)) * 0.6, INK)
    paint(img, grow(fillm, 3) * (1 - fillm), INK)
    paint(img, dr * (1 - hm), RED)
    sh = np.clip((soft(hm, 22) - 0.4) * 1.9, 0, 1)
    paint(img, hm, grad(sh, [RED_D, RED, (250, 66, 124), PINK]))
    bub = mask_draw(lambda d: [d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=255) for x, y, r in
                               [(rng.uniform(CX - 140, CX + 140), rng.uniform(CY + 20, CY + 140), rng.uniform(4, 11)) for _ in range(60)]])
    paint(img, bub * shrink(hm, 6) * 0.45, PINK_L)
    paint(img, shrink(hm, 9) * (1 - shrink(hm, 12)) * 0.75, PINK_L)
    gloss(img, hm, 16, 0.9, 16, 20)
    dots = mask_draw(lambda d: [d.ellipse([P(CX - 92, CY - 92), P(CX - 70, CY - 70)], fill=255),
                                d.ellipse([P(CX - 64, CY - 104), P(CX - 54, CY - 94)], fill=255)])
    paint(img, dots, WHITE)
    sk = mask_draw(lambda d: [sparkle(d, CX + 110, CY - 92, 30), sparkle(d, CX - 150, CY + 30, 22), sparkle(d, CX + 40, CY + 120, 18)])
    outl(img, sk, (3,), (INK,), 0)
    paint(img, sk, WHITE)

    # pontas: dois corações juntos, estrelas
    def pair(cx, cy, flip):
        a = mask_draw(lambda d: heart(d, cx - 34 * flip, cy - 14, 76, -0.3 * flip))
        b = mask_draw(lambda d: heart(d, cx + 44 * flip, cy + 26, 64, 0.28 * flip))
        for m, col, dark in [(a, CYAN, CYAN_D), (b, PINK, RED_D)]:
            e = np.clip(extrude(m, 0.5, 0.9, 12) - m, 0, 1)
            outl(img, np.maximum(m, e), (11, 8, 3))
            paint(img, e, dark)
            sh_ = np.clip((soft(m, 14) - 0.4) * 1.9, 0, 1)
            c = np.array(col, np.float32)
            paint(img, m, grad(sh_, [tuple(int(v) for v in c * 0.6), col, tuple(int(v) for v in c + (255 - c) * 0.5)]))
            gloss(img, m, 9, 0.85, 9, 11)
        st = mask_draw(lambda d: [star5(d, cx + dx * flip, cy + dy, rr) for dx, dy, rr in
                                  [(-120, -150, 16), (130, -110, 12), (-140, 130, 13), (110, 160, 10)]])
        outl(img, st, (3,), (INK,), 0)
        paint(img, st, YEL)
    pair(196, 300, 1)
    pair(1852, 300, -1)
    finish(img, "amor", edge=PINK)


# ---------------------------------------------------------------------------------------------------
# PAZ: céu de spray (azul -> lilás) com arco-íris atrás; no meio, o símbolo da paz branco num disco azul-marinho
# com estrelas, bloco 3D e escorridos; nuvens nos pés do arco-íris e flores (margaridas, rosas e laranjas) na
# frente; nas pontas, símbolo da paz pequeno com flores e nuvens. Sem letras.
# ---------------------------------------------------------------------------------------------------
def paz():
    rng = random.Random(311)
    NAVY, BLUE, BLUE_D, ICE = (16, 24, 80), (44, 118, 230), (22, 58, 150), (214, 240, 255)
    RAIN = [(236, 40, 56), (255, 140, 24), (255, 216, 40), (60, 190, 80), (40, 140, 236), (130, 70, 210)]
    YEL, PINK, ORA, GRN, GRN_D = (255, 216, 40), (255, 110, 170), (255, 150, 40), (60, 186, 80), (20, 100, 50)
    CX, CY = 1024, 280
    img = grad(V + (fbm(30, 313, 3) - 0.5) * 0.2, [(92, 164, 248), (146, 194, 255), (204, 184, 250)])
    img *= (0.95 + 0.1 * grain(40)[..., None])
    bricks(img, k=0.12)
    paint(img, halftone(14, np.clip((np.abs(U - 0.5) - 0.3) / 0.2, 0, 1)) * 0.3, WHITE)
    sp = mask_draw(lambda d: [sparkle(d, rng.uniform(30, 2010), rng.uniform(30, 300), rng.uniform(5, 12)) for _ in range(26)])
    paint(img, sp * 0.9, WHITE)
    paint(img, splats(rng, 60, (0, 20, W0, 560), 5) * 0.6, WHITE)
    for col in RAIN:
        paint(img, splats(rng, 10, (0, 20, W0, 560), 5) * 0.7, col)

    # arco-íris (centro embaixo), com contorno e brilho
    RX, RY = CX, 540
    rr = np.hypot(X - RX, Y - RY)
    bw_, r_out = 36, 480
    r_in = r_out - bw_ * len(RAIN)
    arc_all = np.clip((r_out - rr) * SS * 0.5, 0, 1) * np.clip((rr - r_in) * SS * 0.5, 0, 1)
    outl(img, arc_all, (12, 9, 4), (INK, WHITE, INK), 0.45)
    for i, col in enumerate(RAIN):
        ro = r_out - i * bw_
        m = np.clip((ro - rr) * SS * 0.5, 0, 1) * np.clip((rr - (ro - bw_)) * SS * 0.5, 0, 1)
        paint(img, m, col)
        paint(img, m * np.clip((rr - (ro - 9)) * SS * 0.5, 0, 1) * 0.35, WHITE)
    paint(img, arc_all * np.clip(grain(30) - 0.5, 0, 1) * 0.25, (0, 0, 0))

    # símbolo da paz
    disc, sym = peace(CX, CY, 150)
    dr = drips_at(disc, [CX - 70, CX - 22, CX + 30, CX + 80], rng, (24, 76), (10, 14))
    fillm = np.clip(disc + dr, 0, 1)
    ext = np.clip(extrude(disc, 0.6, 1.0, 18) - fillm, 0, 1)
    outl(img, np.clip(fillm + ext, 0, 1))
    paint(img, ext, mix(BLUE, NAVY, np.clip((Y - (CY - 150)) / 330, 0, 1)))
    paint(img, ext * (1 - shift(ext, -2.5, -2.5)) * 0.6, INK)
    paint(img, grow(fillm, 3) * (1 - fillm), INK)
    paint(img, dr * (1 - disc), BLUE)
    lt = np.clip(np.hypot(X - (CX - 50), Y - (CY - 60)) / 210, 0, 1)
    paint(img, disc, grad(lt, [(60, 90, 200), (30, 44, 140), NAVY]))
    st = mask_draw(lambda d: [sparkle(d, CX + rng.uniform(-120, 120), CY + rng.uniform(-120, 120), rng.uniform(4, 9)) for _ in range(18)])
    paint(img, st * shrink(disc, 6) * 0.9, WHITE)
    paint(img, grow(sym, 3) * disc, INK)
    sg = np.clip((Y - (CY - 150)) / 300, 0, 1)
    paint(img, sym, grad(sg, [WHITE, WHITE, ICE, (150, 206, 255)]))
    paint(img, sym * (1 - shift(sym, 4, 5)) * 0.9, WHITE)
    paint(img, shrink(sym, 6) * (1 - shrink(sym, 8)) * (Y > CY + 40) * 0.6, (120, 180, 255))
    gloss(img, disc, 4, 0.5, 5, 6)
    sk = mask_draw(lambda d: [sparkle(d, CX + 122, CY - 118, 30), sparkle(d, CX - 160, CY + 60, 20)])
    outl(img, sk, (3,), (INK,), 0)
    paint(img, sk, WHITE)

    # nuvens nos pés do arco-íris
    def cloud_paint(m):
        outl(img, m, (5,), (NAVY,), 0.35, (8, 12))
        paint(img, m, WHITE)
        paint(img, m * (1 - shift(m, 0, -16)) * 0.85, (170, 200, 240))
        paint(img, m * (1 - shift(m, -4, 6)) * 0.6, ICE)
    cl = mask_draw(lambda d: [cloud(d, x, y, w, h, rng) for x, y, w, h in
                              [(560, 520, 330, 130), (1488, 520, 330, 130), (420, 110, 200, 66), (1630, 96, 190, 62)]])
    cloud_paint(cl)

    # flores na frente
    lv = mask_draw(lambda d: [leaf(d, x, y, ln, wd, a) for x, y, ln, wd, a in
                              [(CX - 150, 470, 90, 40, math.pi + 0.5), (CX - 130, 480, 80, 36, -0.3), (CX + 140, 474, 90, 40, -0.5),
                               (CX + 160, 486, 80, 36, math.pi + 0.3), (640, 470, 80, 36, -0.6), (1410, 470, 80, 36, math.pi + 0.6)]])
    outl(img, lv, (4,), (INK,), 0.45, (5, 7))
    paint(img, lv, mix((120, 220, 80), GRN, np.clip((Y - 440) / 60, 0, 1)))
    paint(img, lv * (1 - shift(lv, 3, -4)) * 0.5, WHITE)
    for x, y, r, n, col, cc, rot in [(CX - 150, 486, 46, 10, WHITE, YEL, 0.1), (CX + 150, 490, 42, 6, PINK, YEL, 0.3),
                                     (CX - 60, 520, 30, 6, ORA, (255, 236, 150), 0.0), (CX + 66, 526, 30, 10, WHITE, YEL, 0.2),
                                     (660, 470, 38, 6, PINK, YEL, 0.4), (470, 470, 30, 10, WHITE, ORA, 0.0),
                                     (1390, 468, 38, 6, ORA, (255, 236, 150), 0.2), (1580, 472, 30, 10, WHITE, YEL, 0.3)]:
        paint_flower(img, x, y, r, n, col, cc, rot, 0.34 if n > 6 else 0.46)

    # pontas: símbolo pequeno, flores, nuvem
    def tip(cx, flip):
        disc_, sym_ = peace(cx, 246, 64)
        ext_ = np.clip(extrude(disc_, 0.5, 0.9, 10) - disc_, 0, 1)
        outl(img, np.maximum(disc_, ext_), (11, 8, 3))
        paint(img, ext_, BLUE_D)
        paint(img, disc_, grad(np.clip(np.hypot(X - cx + 20, Y - 226) / 90, 0, 1), [(60, 90, 200), NAVY]))
        paint(img, grow(sym_, 2) * disc_, INK)
        paint(img, sym_, WHITE)
        gloss(img, disc_, 3, 0.5, 3, 4)
        m = mask_draw(lambda d: cloud(d, cx + 10 * flip, 470, 300, 110, rng))
        cloud_paint(m)
        for dx, dy, r, n, col, cc in [(-70, 410, 40, 10, WHITE, YEL), (60, 400, 36, 6, PINK, YEL), (0, 470, 30, 6, ORA, (255, 236, 150))]:
            paint_flower(img, cx + dx * flip, dy, r, n, col, cc, 0.2 * flip, 0.34 if n > 6 else 0.46)
        st = mask_draw(lambda d: [star5(d, cx + dx * flip, dy, rr) for dx, dy, rr in [(-100, 120, 16), (110, 160, 12), (96, 300, 11)]])
        outl(img, st, (3,), (INK,), 0)
        paint(img, st, YEL)
    tip(190, 1)
    tip(1858, -1)
    finish(img, "paz", edge=BLUE)


# ---------------------------------------------------------------------------------------------------
# ESPERANÇA: muro de concreto com um amanhecer pintado no meio (céu laranja -> rosa -> roxo); sol de grafite com raios
# pontudos, bloco 3D e escorridos; na frente, um broto com duas folhas grandes saindo de uma rachadura do concreto;
# nas pontas, plantas rompendo o concreto com uma flor no alto. Sem letras.
# ---------------------------------------------------------------------------------------------------
def esperanca():
    rng = random.Random(321)
    LIME, GRN, GRN_D, GRN_DD = (178, 246, 56), (46, 178, 70), (16, 92, 48), (8, 52, 30)
    SUN1, SUN2, SUN3, SUN4 = (255, 250, 200), (255, 222, 60), (255, 160, 36), (236, 92, 40)
    CX, CY = 1024, 250
    img = np.zeros((H, W, 3), np.float32)
    img[:] = mix((110, 112, 112), (166, 168, 164), fbm(70, 323, 4) * 1.3 - 0.15)
    img *= (0.9 + 0.2 * grain(45)[..., None])
    # mural do amanhecer
    dd = np.hypot(X - CX, (Y - CY) * 1.6)
    sky = grad(dd / 820, [(255, 240, 170), (255, 190, 100), (250, 128, 116), (176, 82, 150), (84, 56, 128)])
    ang = np.arctan2(Y - CY, X - CX)
    sky = sky * (1 + 0.07 * (np.sin(ang * 18) > 0)[..., None])
    mural = np.clip((790 - np.abs(X - CX) + (fbm(40, 325, 3) - 0.5) * 170) / 36, 0, 1)
    paint(img, mural * 0.96, sky)
    img *= (0.94 + 0.12 * grain(30)[..., None])
    sp = mask_draw(lambda d: [sparkle(d, rng.uniform(300, 1750), rng.uniform(30, 520), rng.uniform(5, 12)) for _ in range(24)])
    paint(img, sp * mural * 0.9, WHITE)
    for col in (SUN2, WHITE, (255, 120, 160)):
        paint(img, splats(rng, 26, (300, 20, 1750, 560), 6) * 0.7 * mural, col)


    # raios pontudos do sol (horizontais mais compridos)
    R = 118

    def rays(d, grow_=0.0):
        for i in range(16):
            a = i / 16 * 2 * math.pi + 0.1
            L = (120 if i % 2 == 0 else 72) * (0.55 + 0.45 * abs(math.cos(a)))
            r0 = R + 14
            half = 0.11 if i % 2 == 0 else 0.08
            tip = (CX + math.cos(a) * (r0 + L), CY + math.sin(a) * (r0 + L))
            l = (CX + math.cos(a - half) * r0, CY + math.sin(a - half) * r0)
            r = (CX + math.cos(a + half) * r0, CY + math.sin(a + half) * r0)
            d.polygon([P(*tip), P(*l), P(*r)], fill=255)
    rm = mask_draw(rays)
    outl(img, rm, (6,), (INK,), 0.5)
    paint(img, rm, grad(np.clip((np.hypot(X - CX, Y - CY) - R) / 140, 0, 1), [SUN2, SUN3, SUN4]))
    paint(img, rm * (1 - shift(rm, 3, 4)) * 0.6, WHITE)

    # sol
    dist = np.hypot(X - CX, Y - CY)
    sun = np.clip((R - dist) * SS * 0.5, 0, 1)
    dr = np.zeros_like(sun)
    fillm = np.clip(sun + dr, 0, 1)
    ext = np.clip(extrude(sun, 0.6, 1.0, 16) - fillm, 0, 1)
    outl(img, np.clip(fillm + ext, 0, 1))
    paint(img, ext, mix(SUN4, (140, 40, 30), np.clip((Y - (CY - R)) / (2 * R + 30), 0, 1)))
    paint(img, ext * (1 - shift(ext, -2.5, -2.5)) * 0.6, INK)
    paint(img, grow(fillm, 3) * (1 - fillm), INK)
    paint(img, dr * (1 - sun), SUN3)
    lt = np.clip(np.hypot(X - (CX - 36), Y - (CY - 40)) / (R * 1.5), 0, 1)
    paint(img, sun, grad(lt, [SUN1, SUN2, SUN2, SUN3]))
    paint(img, np.clip((R - 26 - dist) * SS * 0.5, 0, 1) * np.clip((dist - (R - 34)) * SS * 0.5, 0, 1) * 0.6, SUN1)
    gloss(img, sun, 12, 0.85, 12, 15)
    sk = mask_draw(lambda d: [sparkle(d, CX + 100, CY - 100, 30), sparkle(d, CX - 140, CY + 40, 20)])
    outl(img, sk, (3,), (INK,), 0)
    paint(img, sk, WHITE)

    # rachadura no concreto embaixo do meio e o broto
    def crack(d, x, y, n, a0, ln, wmax=9):
        pts = [(x, y)]
        a = a0
        for _ in range(n):
            a += rng.uniform(-0.5, 0.5)
            x, y = x + math.cos(a) * ln, y + math.sin(a) * ln
            pts.append((x, y))
            if rng.random() < 0.35:
                bx, by = x, y
                ba = a + rng.choice((-1, 1)) * rng.uniform(0.6, 1.1)
                for _ in range(rng.randint(2, 4)):
                    nx, ny = bx + math.cos(ba) * ln * 0.7, by + math.sin(ba) * ln * 0.7
                    d.line([P(bx, by), P(nx, ny)], fill=255, width=int(3 * SS))
                    bx, by = nx, ny
                    ba += rng.uniform(-0.4, 0.4)
        for k, (a_, b_) in enumerate(zip(pts[:-1], pts[1:])):
            d.line([P(*a_), P(*b_)], fill=255, width=int(max(2, wmax - k) * SS))

    def crack_paint(cx, cy):
        cr = mask_draw(lambda d: [crack(d, cx, cy, 8, math.pi + 0.2, 22), crack(d, cx, cy, 8, -0.2, 22),
                                  crack(d, cx, cy, 5, -math.pi / 2 - 0.6, 18, 6), crack(d, cx, cy, 5, -math.pi / 2 + 0.6, 18, 6)])
        paint(img, shift(cr, 1.5, 2) * 0.5, WHITE)
        paint(img, cr, (34, 30, 32))
        hole = mask_draw(lambda d: blob(d, cx, cy, 42, 16, rng, k=7, jit=0.35))
        paint(img, grow(hole, 3), (70, 66, 66))
        paint(img, hole, (22, 18, 16))

    def plant(cx, yb, top, leaves, s=1.0):
        stem = bez([(cx, yb), (cx + 10 * s, (yb + top) / 2 + 30), (cx - 8 * s, (yb + top) / 2 - 20), (cx, top)], 20)
        sm = mask_draw(lambda d: d.polygon([P(*p) for p in tube(stem, 18 * s, 10 * s)], fill=255))
        lv = mask_draw(lambda d: [leaf(d, cx, y, ln, wd, a) for y, ln, wd, a in leaves])
        vein = mask_draw(lambda d: [d.line([P(cx, y), P(cx + math.cos(a) * ln * 0.85, y + math.sin(a) * ln * 0.85)],
                                           fill=255, width=int(4 * SS)) for y, ln, wd, a in leaves])
        pm = np.maximum(sm, lv)
        outl(img, pm, (12, 9, 4))
        paint(img, sm, mix(GRN, GRN_D, np.clip((Y - top) / (yb - top), 0, 1)))
        paint(img, lv, mix(LIME, GRN, np.clip((Y - (top - 60)) / (yb - top + 60), 0, 1)))
        paint(img, lv * (1 - shift(lv, -4, 5)) * 0.55, GRN_D)
        paint(img, vein * lv * 0.7, GRN_D)
        gloss(img, lv, 3, 0.7, 4, 5)

    crack_paint(CX, 560)
    plant(CX, 560, 360, [(392, 190, 92, math.pi + 0.42), (378, 206, 98, -0.42)], 1.2)
    sk2 = mask_draw(lambda d: [sparkle(d, CX - 210, 330, 18), sparkle(d, CX + 226, 318, 22)])
    outl(img, sk2, (3,), (INK,), 0)
    paint(img, sk2, WHITE)

    # pontas: planta rompendo o concreto com flor no alto
    def tip(cx, flip):
        crack_paint(cx, 486)
        plant(cx, 486, 160, [(420, 120, 56, (-0.35 if flip > 0 else math.pi + 0.35)),
                             (372, 110, 52, (math.pi + 0.45 if flip > 0 else -0.45)),
                             (300, 104, 48, (-0.55 if flip > 0 else math.pi + 0.55)),
                             (252, 96, 44, (math.pi + 0.6 if flip > 0 else -0.6)),
                             (200, 76, 36, (-0.8 if flip > 0 else math.pi + 0.8))], 0.9)
        paint_flower(img, cx, 150, 46, 6, (255, 120, 170), SUN2, 0.3 * flip, 0.46)
        st = mask_draw(lambda d: [sparkle(d, cx + dx * flip, dy, rr) for dx, dy, rr in [(-90, 90, 18), (96, 210, 14), (-100, 340, 12)]])
        outl(img, st, (3,), (INK,), 0)
        paint(img, st, SUN2)
    tip(186, 1)
    tip(1862, -1)
    finish(img, "esperanca", edge=GRN)


# ---------------------------------------------------------------------------------------------------
# UNIÃO: parede branca com tinta de todas as cores escorrendo do bordo de ataque; uma corrente de pessoas de todas
# as cores de mãos dadas atravessando o velame de ponta a ponta, em volta do mundo no meio (com um coração em
# cima); faixa de arco-íris embaixo dos pés, respingos e estrelas. Sem letras.
# ---------------------------------------------------------------------------------------------------
def uniao():
    rng = random.Random(331)
    PAL = [(236, 40, 72), (255, 148, 20), (250, 212, 30), (40, 184, 84), (30, 134, 238), (142, 64, 214), (255, 100, 170)]
    NAVY = (30, 26, 70)
    CX = 1024
    img = np.zeros((H, W, 3), np.float32)
    img[:] = mix((206, 202, 194), (246, 244, 238), fbm(70, 333, 4) * 1.3 - 0.15)
    img *= (0.94 + 0.12 * grain(40)[..., None])
    for hx, hy, r, col in [(0.25, 0.5, 0.14, PAL[4]), (0.75, 0.5, 0.14, PAL[0]), (0.5, 0.45, 0.16, PAL[2]),
                           (0.08, 0.6, 0.1, PAL[3]), (0.92, 0.6, 0.1, PAL[5])]:
        mist(img, hx, hy, r, col, 0.2)
    for col in PAL:
        paint(img, splats(rng, 18, (0, 60, W0, 576), 6) * 0.8, col)

    # tinta escorrendo do bordo de ataque (uma cor por faixa)
    seg = W0 / 16

    def topband(i):
        def f(d):
            x0, x1 = i * seg, (i + 1) * seg
            yb = 24 + 5 * math.sin(i * 1.7)
            d.rectangle([P(x0, 0), P(x1 + 1, yb)], fill=255)
            for _ in range(rng.randint(2, 3)):
                x = rng.uniform(x0 + 10, x1 - 10)
                l_, w_ = rng.uniform(20, 80), rng.uniform(9, 16)
                d.rounded_rectangle([P(x - w_ / 2, yb - 6), P(x + w_ / 2, yb + l_)], radius=int(w_ * SS / 2), fill=255)
                d.ellipse([P(x - w_ * 0.8, yb + l_ - w_ * 0.6), P(x + w_ * 0.8, yb + l_ + w_)], fill=255)
        return mask_draw(f)
    for i in range(16):
        m = topband(i)
        paint(img, soft(shift(m, 3, 4), 2) * 0.25, (0, 0, 0))
        paint(img, m, PAL[i % len(PAL)])
        paint(img, m * (1 - shift(m, -3, 0)) * 0.35, WHITE)

    # faixa de arco-íris embaixo dos pés
    YB = 446
    path = bez([(20, YB + 22), (520, YB + 6), (1024, YB + 26), (1530, YB + 6), (2028, YB + 22)], 30)
    st = mask_draw(lambda d: d.polygon([P(*p) for p in tube(path, 34, 34)], fill=255))
    st = st * (0.82 + 0.18 * A(Image.effect_noise((W // 40, H // 2), 60).resize((W, H), Image.BICUBIC)))
    paint(img, soft(shift(st, 4, 6), 3) * 0.25, (0, 0, 0))
    paint(img, st, grad(U * 2 % 1.0, PAL))
    paint(img, st * (1 - shift(st, 0, 5)) * 0.4, WHITE)

    # o mundo no meio
    R, GX, GY = 122, CX, 286
    dist = np.hypot(X - GX, Y - GY)
    disc = np.clip((R - dist) * SS * 0.5, 0, 1)

    # corrente de pessoas (as de dentro seguram o mundo)
    xs = [CX - 174 - 128 * k for k in range(7)] + [CX + 174 + 128 * k for k in range(7)]
    people = []
    for k, x in enumerate(xs):
        people.append(mask_draw(lambda d: person(d, x, YB, dress=(k % 2 == 1))))
    allp = np.max(np.stack(people), axis=0)
    paint(img, soft(shift(grow(allp, 5), 8, 10), 6) * 0.35, (0, 0, 0))
    for k, m in enumerate(people):
        col = PAL[(k * 3) % len(PAL)]
        c = np.array(col, np.float32)
        paint(img, grow(m, 5), INK)
        paint(img, m, grad(np.clip((Y - (YB - 280)) / 290, 0, 1),
                           [tuple(int(v) for v in c + (255 - c) * 0.4), col, tuple(int(v) for v in c * 0.7)]))
        paint(img, m * (1 - shift(m, 4, 5)) * 0.7, WHITE)
        paint(img, m * (1 - shift(m, -4, -5)) * 0.3, (0, 0, 0))

    # mundo: oceano com luz em cima, continentes, linhas, brilho, escorridos
    dr = drips_at(disc, [GX - 50, GX + 4, GX + 56], rng, (20, 60), (9, 13))
    outl(img, np.clip(disc + dr, 0, 1))
    paint(img, grow(np.clip(disc + dr, 0, 1), 3) * (1 - np.clip(disc + dr, 0, 1)), INK)
    paint(img, dr * (1 - disc), (30, 110, 220))
    lt = np.clip(1 - np.hypot((X - GX + R * 0.35) / R, (Y - GY + R * 0.4) / R) * 0.7, 0, 1)
    paint(img, disc, grad(lt, [(10, 44, 130), (24, 106, 216), (100, 196, 255)]))
    land = np.clip((fbm(26, 361, 4) - 0.5) * 22, 0, 1) * shrink(disc, 4)
    paint(img, grow(land, 2) * disc, (12, 70, 40))
    paint(img, land, grad(lt, [(20, 110, 50), (60, 180, 70), (170, 236, 90)]))
    lines = mask_draw(lambda d: [d.ellipse([P(GX - R, GY - R * 0.26), P(GX + R, GY + R * 0.26)], outline=255, width=int(3 * SS)),
                                 d.ellipse([P(GX - R * 0.42, GY - R), P(GX + R * 0.42, GY + R)], outline=255, width=int(3 * SS)),
                                 d.ellipse([P(GX - R * 0.8, GY - R), P(GX + R * 0.8, GY + R)], outline=255, width=int(3 * SS))])
    paint(img, lines * shrink(disc, 2) * 0.3, WHITE)
    gloss(img, disc, 12, 0.85, 12, 15)
    dots = mask_draw(lambda d: [d.ellipse([P(GX - 76, GY - 82), P(GX - 56, GY - 62)], fill=255)])
    paint(img, dots, WHITE)

    # coração em cima do mundo, estrelas
    hm = mask_draw(lambda d: heart(d, GX, GY - R - 64, 40))
    outl(img, hm, (11, 8, 3))
    paint(img, hm, grad(np.clip((Y - (GY - R - 104)) / 80, 0, 1), [(255, 110, 140), PAL[0], (170, 20, 50)]))
    gloss(img, hm, 5, 0.9, 5, 6)
    stx = mask_draw(lambda d: [star5(d, x, y, r) for x, y, r in [(GX - 190, 130, 14), (GX + 196, 120, 16), (GX - 250, 520, 12),
                                                                (GX + 260, 530, 12), (600, 140, 12), (1450, 150, 12),
                                                                (330, 140, 11), (1720, 140, 11)]])
    outl(img, stx, (3,), (INK,), 0)
    paint(img, stx, PAL[2])
    sk = mask_draw(lambda d: [sparkle(d, GX + 110, GY - 104, 26), sparkle(d, GX - 132, GY + 96, 18)])
    outl(img, sk, (3,), (INK,), 0)
    paint(img, sk, WHITE)
    finish(img, "uniao", edge=None)


SKINS = {"amor": amor, "paz": paz, "esperanca": esperanca, "uniao": uniao,
         "bandeirada": bandeirada, "folia": folia, "nebulosa": nebulosa, "magma": magma}

if __name__ == "__main__":
    names = sys.argv[1:] or list(SKINS)
    for nm in names:
        SKINS[nm]()
