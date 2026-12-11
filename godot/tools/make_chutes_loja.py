"""Ferramenta (roda no computador, não vai no jogo): artes dos paraquedas vendidos na loja por dinheiro.
Mesmo formato do Marco Zero (tools/make_chute_marco.py): velame visto de cima, esticado; x = envergadura (ponta
esquerda -> direita), y = corda (bordo de ataque em cima). Tudo desenhado aqui (numpy + PIL), desenho próprio:
  - melancia: fatia de melancia (casca listrada em cima e nas pontas, polpa com caroços em anel);
  - onca: pelagem dourada com rosetas de onça-pintada (anel quebrado com pintas no meio);
  - nebulosa: espaço com nuvem de gás colorida, estrelas, planeta com anel, lua e cometa;
  - magma: placas de rocha preta com rachaduras e rios de lava brilhando, faíscas;
  - arara: duas asas de arara (penas vermelhas no bordo de ataque, amarelas e verdes no meio, azuis atrás);
  - granulado: cobertura rosa escorrendo por cima da massa dourada, com granulado colorido;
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
# MELANCIA: fatia vista de frente; a casca (listrada) faz o arco em cima e desce pelas pontas, a polpa vermelha
# enche o meio até o bordo de fuga, caroços pretos em dois anéis
# =====================================================================================================
def melancia():
    rng = random.Random(11)
    img = np.zeros((H, W, 3), np.float32)
    cx, cy = 1024.0, 640.0
    ax, by, n = 1000.0, 560.0, 2.6
    r = (np.abs((X - cx) / ax) ** n + np.abs((Y - cy) / by) ** n) ** (1.0 / n)
    # polpa: mais clara perto da casca, vermelha forte no meio
    t = np.clip((r - 0.15) / 0.85, 0, 1)
    flesh = mix((214, 22, 40), (255, 92, 104), t ** 1.6)
    grain = fbm(160, 3, 3)
    flesh *= (0.92 + 0.14 * grain[..., None])
    # fibras saindo do centro (a polpa "cristalina")
    ang = np.arctan2(Y - cy, X - cx)
    fib = 0.5 + 0.5 * np.sin(ang * 260 + fbm(40, 9, 2) * 9)
    flesh *= (0.95 + 0.07 * fib[..., None] * t[..., None])
    img[:] = flesh
    # camadas da casca: branco esverdeado, verde claro e a casca escura listrada
    paint(img, np.clip((r - 0.975) * 300, 0, 1), (236, 246, 214))
    paint(img, np.clip((r - 1.012) * 300, 0, 1), (150, 210, 90))
    rind = np.clip((r - 1.035) * 300, 0, 1)
    # listras da casca: faixas onduladas que seguem o arco (perpendiculares à borda)
    wob = fbm(30, 21, 3)
    st = 0.5 + 0.5 * np.sin(ang * 46 + wob * 10)
    dark = np.clip((st - 0.45) * 5, 0, 1)
    rc = mix((92, 160, 58), (18, 72, 26), dark)
    rc *= (0.88 + 0.2 * fbm(200, 33, 2)[..., None])
    paint(img, rind, rc)
    # brilho molhado na polpa (manchinhas claras)
    wet = np.clip((fbm(90, 41, 3) - 0.66) * 6, 0, 1) * (r < 0.97)
    paint(img, soft(wet, 1.2) * 0.2, (255, 190, 190))
    # caroços: dois anéis, apontando para o centro
    def seeds(d, rad, count, jitter, size):
        for i in range(count):
            a = math.pi + (i + 0.5) / count * math.pi + rng.uniform(-jitter, jitter)
            ca, sa = math.cos(a), math.sin(a)
            # ponto no anel (mesma superelipse da polpa)
            k = (abs(ca) ** n / ax ** n + abs(sa) ** n / by ** n) ** (-1.0 / n) * rad * rng.uniform(0.95, 1.05)
            x, y = cx + ca * k, cy + sa * k
            if y > H0 - 20:
                continue
            ln = size * rng.uniform(0.85, 1.15)
            wd = ln * 0.55
            dirx, diry = -ca, -sa           # ponta para o centro
            px, py = -diry, dirx
            pts = []
            for j in range(24):
                tt = j / 23
                s = tt * 2 - 1              # -1 (base redonda) .. 1 (ponta)
                hw = wd * 0.5 * math.sqrt(max(0.0, 1 - s * s)) * (1.15 - 0.55 * (s + 1) / 2)
                pts.append((x + dirx * s * ln * 0.5 + px * hw, y + diry * s * ln * 0.5 + py * hw))
            for j in range(23, -1, -1):
                tt = j / 23
                s = tt * 2 - 1
                hw = wd * 0.5 * math.sqrt(max(0.0, 1 - s * s)) * (1.15 - 0.55 * (s + 1) / 2)
                pts.append((x + dirx * s * ln * 0.5 - px * hw, y + diry * s * ln * 0.5 - py * hw))
            d.polygon([P(*p) for p in pts], fill=255)
    sd = mask_draw(lambda d: (seeds(d, 0.80, 26, 0.03, 30), seeds(d, 0.58, 18, 0.05, 26), seeds(d, 0.36, 9, 0.08, 22)))
    paint(img, soft(shift(sd, 2, 3), 1.5) * 0.45, (120, 0, 10))
    paint(img, sd, (24, 14, 12))
    hl = sd * (1 - shift(sd, 2.5, 3.5))
    paint(img, hl * 0.55, (150, 120, 110))
    # gotinhas e brilhos
    gl = mask_draw(lambda d: [sparkle(d, rng.uniform(150, 1900), rng.uniform(120, 560), rng.uniform(5, 11)) for _ in range(26)])
    paint(img, gl * (r < 0.95) * 0.85, WHITE)
    finish(img, "melancia", edge=(26, 80, 30))


# =====================================================================================================
# ONÇA DOURADA: pelo dourado (mais claro embaixo, no meio) com rosetas: anel quebrado de manchas pretas com o meio
# mais escuro e pintinhas dentro; pintas soltas entre elas
# =====================================================================================================
def onca():
    rng = random.Random(7)
    img = np.zeros((H, W, 3), np.float32)
    belly = np.clip(1 - (np.abs(U - 0.5) * 1.6) ** 2, 0, 1) * np.clip(V * 1.2, 0, 1)
    base = mix((196, 118, 34), (240, 196, 112), belly * 0.85)
    base *= (0.9 + 0.18 * fbm(14, 5, 3)[..., None])
    # pelo: riscos finos na direção da corda
    fur = A(Image.effect_noise((W // 2, H // 6), 70).resize((W, H), Image.BICUBIC))
    base *= (0.93 + 0.12 * fur[..., None])
    img[:] = base
    # rosetas numa grade hexagonal tremida
    sp = 138
    cents = []
    row = 0
    y = 40.0
    while y < H0 + 60:
        off = (sp / 2) if row % 2 else 0
        x = -40.0 + off
        while x < W0 + 60:
            cents.append((x + rng.uniform(-34, 34), y + rng.uniform(-26, 26)))
            x += sp * rng.uniform(0.92, 1.1)
        y += sp * 0.8
        row += 1
    ring = Image.new("L", (W, H), 0)
    inner = Image.new("L", (W, H), 0)
    dots = Image.new("L", (W, H), 0)
    dr, di, dd = ImageDraw.Draw(ring), ImageDraw.Draw(inner), ImageDraw.Draw(dots)
    for (x, y) in cents:
        tip = abs(x / W0 - 0.5) * 2
        s = rng.uniform(0.8, 1.15) * (1.0 - 0.2 * tip ** 2)
        R = 46 * s
        asp = rng.uniform(0.72, 0.95)
        rot = rng.uniform(-0.6, 0.6)
        f1, f2, k1, k2 = rng.uniform(0, 6.28), rng.uniform(0, 6.28), rng.uniform(0.08, 0.16), rng.uniform(0.04, 0.1)

        def at(aa, sc=1.0):
            rr = R * sc * (1 + k1 * math.sin(2 * aa + f1) + k2 * math.sin(3 * aa + f2))
            px, py = math.cos(aa) * rr, math.sin(aa) * rr * asp
            return (x + px * math.cos(rot) - py * math.sin(rot), y + px * math.sin(rot) + py * math.cos(rot))
        di.polygon([P(*at(q / 40 * 6.28, 0.9)) for q in range(40)], fill=255)
        # anel: 3 a 5 arcos grossos e tortos com pontas finas e falhas entre eles
        k = rng.randint(3, 5)
        a = rng.uniform(0, 6.28)
        for j in range(k):
            span = 6.28 / k * rng.uniform(0.6, 0.88)
            pts = [at(a + span * q / 15, 1.0 + rng.uniform(-0.05, 0.05)) for q in range(16)]
            wmax = R * rng.uniform(0.34, 0.46)
            ph = rng.uniform(0, 3)
            dr.polygon([P(*p) for p in tube(pts, 0, 0, lambda t: wmax * (0.2 + 0.8 * math.sin(math.pi * t) ** 0.6) * (0.85 + 0.15 * math.sin(t * 9 + ph)))], fill=255)
            a += 6.28 / k
        # pintinhas no meio: nenhuma, uma ou duas, soltas
        nd = rng.choices([0, 1, 2], [0.3, 0.45, 0.25])[0]
        for j in range(nd):
            blob(dd, x + rng.uniform(-R, R) * 0.4, y + rng.uniform(-R, R) * asp * 0.4, R * rng.uniform(0.08, 0.13), R * rng.uniform(0.07, 0.1), rng, jit=0.3, rot=rng.uniform(0, 3))
        # pintas soltas em volta
        for j in range(rng.randint(2, 4)):
            a2 = rng.uniform(0, 6.28)
            d2 = rng.uniform(1.5, 1.8)
            blob(dd, x + math.cos(a2) * R * d2, y + math.sin(a2) * R * asp * d2, R * rng.uniform(0.1, 0.18), R * rng.uniform(0.08, 0.13), rng, jit=0.4, rot=rng.uniform(0, 3))
    rough = fbm(260, 77, 2)
    ring_m = A(ring.filter(ImageFilter.GaussianBlur(2.0 * SS)))
    ring_m = np.clip((ring_m + (rough - 0.5) * 0.5 - 0.4) * 5, 0, 1)
    inner_m = soft(A(inner), 2.0)
    dots_m = np.clip((soft(A(dots), 1.0) - 0.3) * 3, 0, 1)
    paint(img, inner_m * 0.5, (160, 78, 16))
    paint(img, dots_m, (22, 14, 8))
    paint(img, ring_m, (20, 13, 8))
    # brilho dourado nas pontas do pelo (por cima de tudo, bem leve)
    img *= (0.96 + 0.08 * fur[..., None])
    # faixa preta com fio dourado no bordo de ataque
    img[: 20 * SS] = C((18, 12, 8))
    img[14 * SS: 17 * SS] = C((230, 176, 60))
    finish(img, "onca", edge=None)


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
# ARARA: as duas asas abertas, uma de cada lado do meio. Penas desenhadas uma a uma, de trás para a frente (cada
# fileira cobre a de trás): azuis compridas atrás (abrindo em leque nas pontas), amarelas com ponta verde no meio e
# penas pequenas vermelhas como escamas no bordo de ataque
# =====================================================================================================
PAD = 200


def feather(canvas, bx, by, ang, ln, wd, col, tip_col=None, outer=0.75, seed=0, shadow=0.35):
    """pena com base em (bx, by) apontando para ang (rad; 0 = +x, pi/2 = +y = para trás), em px de desenho"""
    rr = random.Random(seed)
    dx, dy = math.cos(ang), math.sin(ang)
    corners = [(bx + dx * s_ + -dy * q, by + dy * s_ + dx * q) for s_ in (0, ln) for q in (-wd, wd)]
    x0 = int(math.floor(min(c[0] for c in corners) - 8)) * SS
    y0 = int(math.floor(min(c[1] for c in corners) - 8)) * SS
    x1 = int(math.ceil(max(c[0] for c in corners) + 12)) * SS
    y1 = int(math.ceil(max(c[1] for c in corners) + 14)) * SS
    py, px = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    px = px / SS - bx
    py = py / SS - by
    s_ = px * dx + py * dy
    q = -px * dy + py * dx
    t = s_ / ln
    side = np.where(q < 0, outer, 1.0)
    prof = np.clip(t / 0.1, 0, 1) ** 0.6 * np.sqrt(np.clip(1 - np.clip((t - 0.5) / 0.5, 0, 1) ** 2, 0, 1))
    hw = wd * 0.5 * prof * side
    inside = np.clip((hw - np.abs(q)) * SS * 0.8, 0, 1) * (t >= 0) * (t <= 1)
    # cor: a da pena, a ponta puxando para outra; bordas e ponta mais escuras; haste clara; barbas finas
    c = C(col) * rr.uniform(0.92, 1.08)
    if tip_col is not None:
        k = np.clip((t - 0.55) / 0.4, 0, 1)[..., None]
        rgb = c * (1 - k) + C(tip_col) * k
    else:
        rgb = np.broadcast_to(c, t.shape + (3,)).copy()
    edge = np.clip(np.abs(q) / np.maximum(hw, 0.5), 0, 1)
    rgb = rgb * (1.0 - 0.28 * edge[..., None] ** 3) * (1.0 - 0.18 * np.clip((t - 0.75) / 0.25, 0, 1)[..., None])
    barbs = 0.5 + 0.5 * np.sin((s_ * 0.55 + np.abs(q) * 0.85) * 1.3)
    rgb = rgb * (0.94 + 0.08 * barbs[..., None])
    shaft = np.clip(1.4 - np.abs(q) * 1.1, 0, 1) * (t < 0.92)
    rgb = rgb * (1 - shaft[..., None] * 0.45) + C((250, 245, 230)) * shaft[..., None] * 0.45
    # contorno escuro
    rim = np.clip((np.abs(q) - (hw - 1.3)) * 2, 0, 1) * inside
    rgb = rgb * (1 - rim[..., None] * 0.6)
    a = inside
    if shadow > 0:
        sh = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3 * SS))
        sh = np.roll(np.asarray(sh, np.float32) / 255.0, (int(4 * SS), int(2 * SS)), axis=(0, 1)) * shadow
        shp = np.zeros(sh.shape + (4,), np.uint8)
        shp[..., 3] = (sh * 255).astype(np.uint8)
        canvas.alpha_composite(Image.fromarray(shp, "RGBA"), dest=(x0 + PAD * SS, y0 + PAD * SS))
    out = np.zeros(t.shape + (4,), np.uint8)
    out[..., :3] = (np.clip(rgb, 0, 1) * 255).astype(np.uint8)
    out[..., 3] = (a * 255).astype(np.uint8)
    canvas.alpha_composite(Image.fromarray(out, "RGBA"), dest=(x0 + PAD * SS, y0 + PAD * SS))


def arara():
    rng = random.Random(41)
    canvas = Image.new("RGBA", (W + 2 * PAD * SS, H + 2 * PAD * SS), (10, 26, 78, 255))
    n = 0

    def wing_rows(rows):
        nonlocal n
        for (ybase, ln, wd, gap, col, tip, tilt0, tilt1, drop) in rows:
            for side in (-1, 1):
                x = 1024 + side * 6
                while abs(x - 1024) < 1080:
                    f = abs(x - 1024) / 1024.0
                    tilt = math.radians(tilt0 + (tilt1 - tilt0) * f ** 1.4)
                    ang = math.pi / 2 + side * tilt
                    yb = ybase - drop * f ** 2 + rng.uniform(-4, 4)
                    cc = col(f) if callable(col) else col
                    tc = tip(f) if callable(tip) else tip
                    feather(canvas, x, yb, ang, ln * rng.uniform(0.94, 1.06) * (1 + 0.12 * f * (ln > 200)), wd, cc, tc,
                            outer=0.72, seed=n)
                    n += 1
                    x += side * gap * rng.uniform(0.9, 1.1)

    blue = lambda f: (int(30 - 12 * f), int(96 - 40 * f), int(206 - 70 * f))
    navy = lambda f: (int(14 + 6 * f), int(40 + 10 * f), int(118 - 20 * f))
    wing_rows([
        # azuis compridas (atrás de tudo), chegando ao bordo de fuga em toda a envergadura
        (372, 250, 50, 42, navy, (8, 22, 70), 6, 30, 40),
        (318, 300, 50, 40, blue, navy, 6, 34, 50),
        (262, 280, 46, 38, lambda f: (36, int(116 - 40 * f), int(214 - 60 * f)), blue, 6, 32, 50),
        # amarelas com ponta verde
        (206, 150, 40, 33, (255, 204, 32), (52, 160, 64), 5, 28, 40),
        (166, 118, 36, 30, (255, 214, 44), (110, 178, 52), 5, 26, 34),
    ])
    red = lambda f: (int(214 - 20 * f), int(30 + 6 * f), int(24 + 6 * f))
    rows = []
    for k, yb in enumerate([124, 96, 68, 42, 16, -10]):
        rows.append((yb, 74 - k * 3, 30, 23, red, (150, 14, 16), 4, 22, 26))
    wing_rows(rows)
    full = np.asarray(canvas, np.float32)[PAD * SS:PAD * SS + H, PAD * SS:PAD * SS + W, :3] / 255.0
    img = full.copy()
    finish(img, "arara", edge=(190, 22, 20), seam=0.08)


# =====================================================================================================
# GRANULADO: massa dourada embaixo, cobertura rosa brilhante por cima (escorrendo em gotas grossas) e granulado
# colorido espalhado na cobertura
# =====================================================================================================
def granulado():
    rng = random.Random(53)
    img = np.zeros((H, W, 3), np.float32)
    dough = mix((226, 152, 70), (150, 82, 32), np.clip(V * 1.1, 0, 1))
    dough *= (0.9 + 0.16 * fbm(60, 61, 4)[..., None])
    pores = np.clip((fbm(240, 62, 2) - 0.66) * 7, 0, 1)
    dough *= (1 - 0.35 * pores[..., None])
    img[:] = dough
    yb = 300 + 26 * np.sin(X * 0.011 + 0.5) + 16 * np.sin(X * 0.029 + 2.0)
    glaze = (Y < yb).astype(np.float32)

    def drips(d):
        x = rng.uniform(20, 80)
        while x < W0:
            w = rng.uniform(28, 52)
            ln = rng.uniform(40, 180)
            y0 = 300 + 26 * math.sin(x * 0.011 + 0.5) + 16 * math.sin(x * 0.029 + 2.0)
            d.rounded_rectangle([P(x - w / 2, y0 - 30), P(x + w / 2, y0 + ln)], radius=int(w * SS / 2), fill=255)
            d.ellipse([P(x - w * 0.62, y0 + ln - w * 0.7), P(x + w * 0.62, y0 + ln + w * 0.45)], fill=255)
            x += rng.uniform(70, 150)
    gl = np.maximum(glaze, mask_draw(drips))
    gl = np.clip((soft(gl, 5) - 0.5) * 8, 0, 1)
    # sombra da cobertura na massa
    paint(img, soft(shift(gl, 3, 8), 5) * (1 - gl) * 0.55, (70, 30, 10))
    gcol = mix((255, 150, 200), (246, 92, 164), np.clip(V * 1.6, 0, 1))
    inner = soft(gl, 8)
    gcol = gcol * (0.86 + 0.14 * np.clip((inner - 0.5) * 2, 0, 1))[..., None]
    paint(img, gl, gcol)
    # brilho: borda clara por dentro, faixas largas e pontos
    lip = gl * (1 - shrink(gl, 3)) * 0.0 + (shrink(gl, 4) - shrink(gl, 7)) * 0.5
    add(img, np.clip(lip, 0, 1) * 0.35, (255, 220, 240))
    streak = np.exp(-((Y - (60 + 24 * np.sin(X * 0.004))) / 14) ** 2) * 0.35 + np.exp(-((Y - (150 + 30 * np.sin(X * 0.003 + 1))) / 9) ** 2) * 0.22
    add(img, streak * shrink(gl, 6) * (0.6 + 0.4 * fbm(10, 63, 2)), (255, 235, 245))
    # granulado
    cols = [(250, 250, 245), (255, 214, 40), (90, 190, 255), (110, 230, 150), (255, 140, 40), (170, 110, 240), (240, 50, 70)]
    inside = shrink(gl, 10)
    layers = [Image.new("L", (W, H), 0) for _ in cols]
    hl = Image.new("L", (W, H), 0)
    draws = [ImageDraw.Draw(l) for l in layers]
    dh = ImageDraw.Draw(hl)
    for _ in range(900):
        x, y = rng.uniform(10, W0 - 10), rng.uniform(16, 480)
        if inside[int(y * SS), int(x * SS)] < 0.99:
            continue
        a = rng.uniform(0, math.pi)
        ln = rng.uniform(18, 27)
        w = rng.uniform(6, 7.5)
        ca, sa = math.cos(a), math.sin(a)
        p0 = (x - ca * ln / 2, y - sa * ln / 2)
        p1 = (x + ca * ln / 2, y + sa * ln / 2)
        k = rng.randrange(len(cols))
        draws[k].line([P(*p0), P(*p1)], fill=255, width=int(w * SS))
        for pp in (p0, p1):
            draws[k].ellipse([P(pp[0] - w / 2, pp[1] - w / 2), P(pp[0] + w / 2, pp[1] + w / 2)], fill=255)
    allm = np.zeros((H, W), np.float32)
    for l in layers:
        allm = np.maximum(allm, A(l))
    paint(img, soft(shift(allm, 2, 3), 1.2) * 0.45, (120, 30, 70))
    for l, c in zip(layers, cols):
        paint(img, A(l), c)
    paint(img, allm * (1 - shift(allm, 1.5, 2)) * 0.55, (255, 255, 255))
    img[: 8 * SS] = C((255, 170, 210))
    finish(img, "granulado", edge=None, seam=0.1)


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


SKINS = {"melancia": melancia, "onca": onca, "nebulosa": nebulosa, "magma": magma, "arara": arara,
         "granulado": granulado, "bandeirada": bandeirada, "folia": folia}

if __name__ == "__main__":
    names = sys.argv[1:] or list(SKINS)
    for nm in names:
        SKINS[nm]()
