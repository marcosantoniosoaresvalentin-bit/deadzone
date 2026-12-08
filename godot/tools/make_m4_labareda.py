## Texturas da M4 LABAREDA (skin lendária de fogo da M4), todas feitas aqui com numpy (desenho próprio):
##   m4lab_d.png  vista de lado da arma inteira (12 px por cm, x de -27 a 59 cm e y de -22,5 a 8,5 cm do desenho
##                de tools/build_m4.gd): R = distância até a borda das chamas pintadas (0,5 = borda, 1 cm de cada lado),
##                G = calor da chama (1 = base quente, 0 = ponta), B = distância até a rachadura de lava (0,6 cm),
##                A = largura da rachadura (0 = sem rachadura)
##   m4lab_t.png  repete a cada 5 cm (faces de cima e de baixo): R/G = rachaduras (como B/A acima), B e A = ruídos
##                suaves (tremor do brilho e das chamas)
##   m4lab_mira.png  retículo da mira especial "Coroa de Brasa": duas labaredas formando o anel, losango no centro
## uso: python3 tools/make_m4_labareda.py
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "weapons")
rng = np.random.default_rng(20261208)

PX = 12.0
XMIN, XMAX = -27.0, 59.0
YMIN, YMAX = -22.5, 8.5
W = int(round((XMAX - XMIN) * PX))
H = int(round((YMAX - YMIN) * PX))
X, Y = np.meshgrid(XMIN + (np.arange(W) + 0.5) / PX, YMAX - (np.arange(H) + 0.5) / PX)


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def wob(x, y, freqs, seed):
    r = np.random.default_rng(seed)
    out = np.zeros_like(x)
    for f in freqs:
        a = r.uniform(0, 2 * np.pi)
        out += np.sin((x * np.cos(a) + y * np.sin(a)) * f + r.uniform(0, 2 * np.pi))
    return out / len(freqs)


SS = 4                                                       # desenho com 4x mais pontos (bordas exatas)


def to_px(x, y):
    return ((x - XMIN) * PX * SS, (YMAX - y) * PX * SS)


def tongue(bx, by, ang, length, width, curl, phase=0.0, n=48):
    """língua de fogo: linha do meio em S saindo da base (bx, by) na direção ang (graus), afinando até a ponta.
    Devolve as faixas [(t, quadrilátero em pixels)] para a máscara e para o calor (1 na base, 0 na ponta)."""
    a = np.radians(ang)
    D = np.array([np.cos(a), np.sin(a)])
    Nn = np.array([-D[1], D[0]])
    ts = np.linspace(0.0, 1.0, n + 1)
    C = [np.array([bx, by]) + D * length * t + Nn * (curl * length * np.sin(np.pi * (1.15 * t + phase)) * t) for t in ts]
    out = []
    left = []
    right = []
    for i, t in enumerate(ts):
        tg = C[min(i + 1, n)] - C[max(i - 1, 0)]
        tg = tg / (np.linalg.norm(tg) + 1e-9)
        nr = np.array([-tg[1], tg[0]])
        hw = 0.5 * width * (1.0 - t) ** 0.72 * (1.0 + 0.12 * np.sin(t * 9.0 + phase * 5.0) * t)
        left.append(to_px(*(C[i] + nr * hw)))
        right.append(to_px(*(C[i] - nr * hw)))
    for i in range(n):
        out.append((ts[i], [left[i], left[i + 1], right[i + 1], right[i]]))
    return out


def jfa_dist(seed):
    """distância (em pixels) até o ponto-semente mais perto (Jump Flooding)"""
    Hh, Ww = seed.shape
    yy, xx = np.mgrid[0:Hh, 0:Ww].astype(np.int32)
    ny = np.where(seed, yy, -1).astype(np.int32)
    nx = np.where(seed, xx, -1).astype(np.int32)
    big = np.int64(1) << 40

    def dist2(cy, cx):
        d2 = (yy.astype(np.int64) - cy) ** 2 + (xx.astype(np.int64) - cx) ** 2
        return np.where(cy >= 0, d2, big)

    step = 1 << int(np.ceil(np.log2(max(Hh, Ww))))
    steps = []
    while step >= 1:
        step //= 2
        if step >= 1:
            steps.append(step)
    steps += [2, 1]
    for st in steps:
        cur = dist2(ny, nx)
        for dy in (-st, 0, st):
            for dx in (-st, 0, st):
                if (dy == 0 and dx == 0) or abs(dy) >= Hh or abs(dx) >= Ww:
                    continue
                cy = np.full_like(ny, -1)
                cx = np.full_like(nx, -1)
                ys0, ys1 = max(0, -dy), Hh - max(0, dy)
                xs0, xs1 = max(0, -dx), Ww - max(0, dx)
                cy[ys0:ys1, xs0:xs1] = ny[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx]
                cx[ys0:ys1, xs0:xs1] = nx[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx]
                dc = dist2(cy, cx)
                bt = dc < cur
                ny = np.where(bt, cy, ny)
                nx = np.where(bt, cx, nx)
                cur = np.where(bt, dc, cur)
    return np.sqrt(cur.astype(np.float64))


# ---------------- chamas pintadas ----------------
fills = []                                                   # regiões cheias (calor 1): onde o fogo nasce
flames = []                                                  # línguas
# guarda-mão: labaredas subindo da borda de baixo e correndo para trás (perto do cano são mais altas)
fills.append([(17.0, -3.2), (49.0, -3.2), (49.0, -1.45), (17.0, -1.75)])
for i, (bx, ln, wd) in enumerate([(24.4, 5.6, 1.9), (29.0, 7.0, 2.1), (33.6, 8.0, 2.25), (38.2, 8.8, 2.4), (42.8, 9.3, 2.5), (47.2, 9.3, 2.6)]):
    flames.append(tongue(bx, -1.7, 157.0, ln, wd, 0.08 if i % 2 else -0.06, (i * 0.37) % 1.0))
# pente: chamas subindo do fundo, inclinadas para trás como a curva do pente
fills.append([(9.0, -24.0), (23.0, -24.0), (23.0, -21.3), (20.6, -21.1), (12.3, -19.9), (9.0, -19.4)])
for bx, ln, wd, cu, ph in [(12.7, 6.8, 2.0, 0.06, 0.2), (14.3, 10.8, 2.2, -0.05, 0.6), (15.9, 7.6, 2.0, 0.06, 0.1),
		(17.5, 12.2, 2.2, -0.05, 0.8), (19.1, 8.2, 2.0, 0.06, 0.4), (20.6, 9.8, 1.8, -0.06, 0.3)]:
    yb = -20.4 + (bx - 12.3) * (-1.25 / 8.3)
    flames.append(tongue(bx, yb + 0.2, 106.0 + (bx - 16.0) * 0.8, ln, wd, cu, ph))
# coronha: chamas subindo da borda de baixo, inclinadas para trás
fills.append([(-27.0, -11.2), (-24.6, -9.75), (-15.3, -1.85), (-10.3, -1.85), (-10.3, -14.0), (-27.0, -14.0)])
for bx, ln, wd, cu, ph in [(-23.7, 4.2, 1.75, 0.07, 0.3), (-21.9, 6.6, 1.95, -0.06, 0.7), (-20.0, 5.0, 1.8, 0.06, 0.2),
		(-18.1, 7.2, 1.95, -0.06, 0.5), (-16.2, 4.8, 1.7, 0.07, 0.9), (-14.0, 4.0, 1.6, -0.06, 0.4), (-11.9, 3.0, 1.4, 0.06, 0.1)]:
    yb = -10.25 + (bx + 24.4) * 0.883 if bx < -15.4 else -2.25
    flames.append(tongue(bx, yb + 0.25, 118.0, ln, wd, cu, ph))
# punho: três línguas pequenas subindo do fundo
fills.append([(-4.5, -16.0), (2.0, -16.0), (2.0, -14.1), (-4.5, -14.1)])
for bx, ln, wd, cu, ph in [(-2.3, 3.6, 1.5, 0.07, 0.3), (-0.85, 5.2, 1.6, -0.06, 0.6), (0.55, 3.9, 1.45, 0.07, 0.1)]:
    flames.append(tongue(bx, -14.0, 80.0, ln, wd, cu, ph))

mimg = Image.new("L", (W * SS, H * SS), 0)
md = ImageDraw.Draw(mimg)
heat_ss = np.zeros((H * SS, W * SS), np.uint8)
for poly in fills:
    md.polygon([to_px(x, y) for x, y in poly], fill=255)
    tmp = Image.new("L", (W * SS, H * SS), 0)
    ImageDraw.Draw(tmp).polygon([to_px(x, y) for x, y in poly], fill=255)
    heat_ss = np.maximum(heat_ss, np.asarray(tmp))
for fl in flames:
    tmp = Image.new("L", (W * SS, H * SS), 0)
    td = ImageDraw.Draw(tmp)
    for t, q in fl:
        md.polygon(q, fill=255)
        td.polygon(q, fill=int(round((1.0 - t) * 255)))
    heat_ss = np.maximum(heat_ss, np.asarray(tmp))
# brasão no rebaixo do alojamento do pente: chama em gota
emb = tongue(13.45, -5.0, 100.0, 2.4, 1.35, 0.06, 0.4, 32)
for t, q in emb:
    md.polygon(q, fill=255)
tmp = Image.new("L", (W * SS, H * SS), 0)
td = ImageDraw.Draw(tmp)
for t, q in emb:
    td.polygon(q, fill=int(round((1.0 - t * 0.6) * 255)))
heat_ss = np.maximum(heat_ss, np.asarray(tmp))

m = np.asarray(mimg) > 127
Yss = YMAX - (np.arange(H * SS) + 0.5) / (PX * SS)
Xss = XMIN + (np.arange(W * SS) + 0.5) / (PX * SS)
m[np.ix_(Yss > 2.02, (Xss > 17.0) & (Xss < 49.0))] = False   # não sobe no trilho
# distância com sinal até a borda (feita com 4x mais pontos e depois reduzida)
edge_px = m ^ np.pad(m, 1, mode="edge")[1:-1, 2:] | m ^ np.pad(m, 1, mode="edge")[2:, 1:-1]
dpx = jfa_dist(edge_px)
sd = np.where(m, dpx + 0.5, -(dpx + 0.5)) / (PX * SS)
dfull = np.clip(sd, -8.0, 8.0).reshape(H, SS, W, SS).mean(axis=(1, 3))
d = np.clip(dfull, -1.0, 1.0)
heat = (heat_ss.astype(float) / 255.0).reshape(H, SS, W, SS).mean(axis=(1, 3))
heat = np.asarray(Image.fromarray((heat * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), float) / 255.0
heat = np.clip(heat + 0.05 * wob(X, Y, [1.3, 2.1, 3.4], 7), 0.0, 1.0)

# ---------------- rachaduras de lava (Voronoi: distância até a divisa entre as duas sementes mais perto) ----------------
def cracks(Xc, Yc, cs, ncx, ncy, x0, y0, seed, periodic, dens):
    r = np.random.default_rng(seed)
    jit = r.uniform(0.12, 0.88, (ncy, ncx, 2))
    hsh = r.uniform(0.0, 1.0, (ncy * ncx, 4))
    gx = np.floor((Xc - x0) / cs).astype(int)
    gy = np.floor((Yc - y0) / cs).astype(int)
    d1 = np.full(Xc.shape, 1e9)
    d2 = np.full(Xc.shape, 1e9)
    p1 = np.zeros(Xc.shape + (2,))
    p2 = np.zeros(Xc.shape + (2,))
    i1 = np.zeros(Xc.shape, int)
    i2 = np.zeros(Xc.shape, int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx_ = gx + dx
            cy_ = gy + dy
            if periodic:
                kx = cx_ % ncx
                ky = cy_ % ncy
            else:
                kx = np.clip(cx_, 0, ncx - 1)
                ky = np.clip(cy_, 0, ncy - 1)
            px = x0 + (cx_ + jit[ky, kx, 0]) * cs
            py = y0 + (cy_ + jit[ky, kx, 1]) * cs
            dd = (Xc - px) ** 2 + (Yc - py) ** 2
            idx = ky * ncx + kx
            n1 = dd < d1
            n2 = (~n1) & (dd < d2)
            d2 = np.where(n1, d1, np.where(n2, dd, d2))
            i2 = np.where(n1, i1, np.where(n2, idx, i2))
            p2 = np.where(n1[..., None], p1, np.where(n2[..., None], np.dstack([px, py]), p2))
            d1 = np.where(n1, dd, d1)
            i1 = np.where(n1, idx, i1)
            p1 = np.where(n1[..., None], np.dstack([px, py]), p1)
    sep = np.maximum(np.linalg.norm(p2 - p1, axis=-1), 1e-6)
    edge = (d2 - d1) / (2.0 * sep)
    lo = np.minimum(i1, i2)
    hi = np.maximum(i1, i2)
    hp = (hsh[lo, 0] * 0.618 + hsh[hi, 1] * 0.382 + hsh[lo, 2] * hsh[hi, 3]) % 1.0
    keep = hp < dens
    width = (0.32 + 0.68 * ((hp * 7.31) % 1.0)) * keep
    return edge, width


CS = 1.8
ncx = int(np.ceil((XMAX - XMIN + 2.0) / CS)) + 2
ncy = int(np.ceil((YMAX - YMIN + 2.0) / CS)) + 2
dens = np.clip(0.06 + 0.72 * sstep(-3.2, -0.3, dfull) + 0.1 * wob(X, Y, [0.5, 0.9], 11), 0.0, 0.85)
Xw = X + 0.22 * wob(X, Y, [2.3, 3.7, 5.9], 21) + 0.08 * wob(X, Y, [9.0, 13.0], 22)
Yw = Y + 0.22 * wob(X, Y, [2.1, 3.9, 6.3], 23) + 0.08 * wob(X, Y, [8.0, 14.0], 24)
edge, cw = cracks(Xw, Yw, CS, ncx, ncy, XMIN - 1.0, YMIN - 1.0, 31, False, dens)
cw *= np.clip(0.75 + 0.35 * wob(X, Y, [1.7, 2.9, 4.1], 13), 0.0, 1.0)
cw *= 1.0 - sstep(-0.2, 0.25, d)                              # nada de rachadura em cima da pintura

img = np.dstack([np.clip(0.5 + 0.5 * d, 0, 1), heat, np.clip(1.0 - edge / 0.6, 0, 1), np.clip(cw, 0, 1)])
Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "m4lab_d.png"))

# ---------------- textura que repete (faces de cima e de baixo): 256 px = 5 cm ----------------
N = 256
tx, ty = np.meshgrid((np.arange(N) + 0.5) / N * 5.0, (np.arange(N) + 0.5) / N * 5.0)
te, tw = cracks(tx, ty, 1.25, 4, 4, 0.0, 0.0, 47, True, np.full(tx.shape, 0.22))
fx = np.fft.fftfreq(N)[:, None]
fy = np.fft.fftfreq(N)[None, :]
fr = np.sqrt(fx * fx + fy * fy)


def pnoise(cut, seed):
    r = np.random.default_rng(seed)
    out = np.real(np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * np.exp(-(fr / cut) ** 2)))
    out -= out.mean()
    return np.clip(0.5 + 0.18 * out / (out.std() + 1e-9), 0.0, 1.0)


tw *= np.clip(0.7 + 0.4 * (pnoise(0.03, 5) - 0.5) * 3.0, 0.0, 1.0)
tex_t = np.dstack([np.clip(1.0 - te / 0.6, 0, 1), np.clip(tw, 0, 1), pnoise(0.02, 3), 0.6 * pnoise(0.035, 9) + 0.4 * pnoise(0.09, 10)])
Image.fromarray((tex_t * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "m4lab_t.png"))

# ---------------- retículo "Coroa de Brasa" (somado à cena: preto = transparente) ----------------
S = 1024
C = S / 2.0
R = 300.0
hot = np.zeros((S, S))
yy, xx = np.mgrid[0:S, 0:S].astype(float)
layer = Image.new("L", (S, S), 0)
dr = ImageDraw.Draw(layer)


def lick(t, c, w, a):
    """língua de fogo saindo para fora do anel: sobe devagar e cai de repente (aponta para a ponta da labareda)"""
    if t <= c:
        return a * max(0.0, (t - c + w) / w) ** 1.6
    return a * max(0.0, 1.0 - (t - c) / (0.22 * w))


def arc_poly(sign):
    """labareda que sobe pelo lado (sign -1 esquerda, +1 direita): grossa embaixo, ponta fina em cima virando para dentro"""
    outer = []
    inner = []
    n = 160
    a0 = np.radians(262.0)
    a1 = np.radians(112.0)
    for k in range(n + 1):
        t = k / n
        a = a0 + (a1 - a0) * t
        th = 36.0 * (1.0 - t) ** 0.85
        ex = lick(t, 0.36, 0.16, 26.0) + lick(t, 0.63, 0.14, 20.0) + lick(t, 0.86, 0.1, 12.0)
        rr = R - 46.0 * t ** 3
        cxp = C - sign * np.cos(a) * rr
        cyp = C - np.sin(a) * rr
        nx = -sign * np.cos(a)
        ny = -np.sin(a)
        outer.append((cxp + nx * (th * 0.6 + ex), cyp + ny * (th * 0.6 + ex)))
        inner.append((cxp - nx * th * 0.4, cyp - ny * th * 0.4))
    return outer + inner[::-1]


for sg in (-1, 1):
    dr.polygon(arc_poly(sg), fill=255)
# base: gota apontando para baixo onde as duas labaredas se encontram
dr.polygon([(C - 46, C + R - 14), (C + 46, C + R - 14), (C + 14, C + R + 30), (C, C + R + 62), (C - 14, C + R + 30)], fill=255)
ring = np.asarray(layer, float) / 255.0

# losango do centro e os riscos dos lados
core = Image.new("L", (S, S), 0)
dc = ImageDraw.Draw(core)
dc.polygon([(C, C - 30), (C + 22, C), (C, C + 30), (C - 22, C)], fill=255)
marks = Image.new("L", (S, S), 0)
dm = ImageDraw.Draw(marks)
for sg in (-1, 1):
    dm.polygon([(C + sg * 92, C - 7), (C + sg * 178, C - 4), (C + sg * 190, C), (C + sg * 178, C + 4), (C + sg * 92, C + 7)], fill=255)
    dm.polygon([(C + sg * 60, C - 3), (C + sg * 74, C - 3), (C + sg * 74, C + 3), (C + sg * 60, C + 3)], fill=255)
core = np.asarray(core, float) / 255.0
marks = np.asarray(marks, float) / 255.0

# cor: base vermelha, meio laranja, pontas amarelas (pela altura); losango branco-amarelado
hgt = np.clip((C + R + 60 - yy) / (2 * R + 60), 0, 1)
col_ring = np.dstack([np.ones_like(hgt), 0.22 + 0.68 * hgt ** 1.2, 0.05 + 0.35 * hgt ** 2.5])
col = col_ring * ring[..., None] + np.array([1.0, 0.95, 0.72]) * core[..., None] + np.array([1.0, 0.55, 0.12]) * marks[..., None]
alpha = np.clip(ring + core + marks, 0, 1)
base = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGB")
glow = base.filter(ImageFilter.GaussianBlur(22))
glow2 = base.filter(ImageFilter.GaussianBlur(7))
out = np.clip(np.asarray(base, float) / 255.0 + 0.55 * np.asarray(glow2, float) / 255.0 + 0.6 * np.asarray(glow, float) / 255.0, 0, 1)
im = Image.fromarray((out * 255).astype(np.uint8), "RGB").resize((256, 256), Image.LANCZOS)
im.save(os.path.join(OUT, "m4lab_mira.png"))
print("texturas da M4 LABAREDA prontas:", W, "x", H)
