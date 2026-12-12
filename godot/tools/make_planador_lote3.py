## SKINS DO PLANADOR DO LOTE 3, feitas todas em código (mesmo método da Rei Lobo, tools/make_planador_rei_lobo.py):
##   - ceu_azul (comum): só cores. Asa azul-céu clareando para trás, bordo de ataque azul-marinho com filete branco,
##     pontas brancas; chassi, tanques e nariz brancos com faixas azuis; aros e anel da hélice azul-claros;
##   - vitral (rara): a asa vira uma vidraça vista de cima (rosácea no meio e cacos de vidro do quente ao frio, com o
##     chumbo escuro entre eles); chassi grafite, tanques rubi com faixas de ouro e losangos de vidro no nariz;
##   - arcanjo (lendária): asas brancas de penas com a borda dourada e filigrana de ouro; a luz dourada corre do meio
##     para as pontas das penas e o anel da hélice brilha como auréola (shader assets/vehicles/skins/planador_fx.gdshader;
##     o canal alfa da textura de cor diz onde brilha).
##
## A malha do planador é uma peça só com o atlas picado (fotogrametria): cada triângulo é rasterizado no espaço da
## textura para saber a posição 3D e a normal de cada texel, e as peças são achadas pela posição (iguais às da Rei Lobo).
##
## Uso (na pasta godot/):
##   godot --headless --path . -s tools/export_glider_uv.gd -- <pasta temporária>
##   python3 tools/make_planador_lote3.py <pasta temporária> assets/vehicles/skins/ [ceu_azul vitral arcanjo]
## Saída: planador_<id>_cor.png (2048; a lendária tem alfa = brilho) e planador_<id>_orm.png (1024: R oclusão,
## G aspereza, B metal). A rasterização fica guardada em <pasta temporária>/raster.npz.
import numpy as np, sys, os, time, math
from PIL import Image, ImageDraw, ImageFilter
if len(sys.argv) < 3:
    sys.exit('uso: make_planador_lote3.py <pasta da malha> <pasta de saída> [skins]')
D = sys.argv[1].rstrip('/') + '/'
OUT = sys.argv[2].rstrip('/') + '/'
GD = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
S = 2048


# ================= 1. rasterização: posição 3D, normal e peça (1 corpo, 2 hélice) de cada texel =================
def rasterize():
    pos = np.zeros((S, S, 3), np.float32); nrm = np.zeros((S, S, 3), np.float32); part = np.zeros((S, S), np.int8)

    def raster(nm, pid, tol):
        V = np.fromfile(D + nm + '_v.bin', dtype=np.float32).reshape(-1, 8)
        I = np.fromfile(D + nm + '_i.bin', dtype=np.int32).reshape(-1, 3)
        P = V[:, 0:3]; N = V[:, 3:6]; T = V[:, 6:8] * S - 0.5
        A = T[I[:, 0]]; B = T[I[:, 1]]; C = T[I[:, 2]]
        lo = np.floor(np.minimum(np.minimum(A, B), C) - tol).astype(int)
        hi = np.ceil(np.maximum(np.maximum(A, B), C) + tol).astype(int)
        lo = np.clip(lo, 0, S - 1); hi = np.clip(hi, 0, S - 1)
        ext = np.maximum(hi[:, 0] - lo[:, 0], hi[:, 1] - lo[:, 1]) + 1
        for k in [2, 4, 8, 16, 32, 64, 128, 256, 512, 2048]:
            sel = np.where((ext <= k) & (ext > (k // 2 if k > 2 else 0)))[0]
            if len(sel) == 0:
                continue
            step = max(1, 4000000 // (k * k))
            for s0 in range(0, len(sel), step):
                idx = sel[s0:s0 + step]
                gx = lo[idx, 0][:, None, None] + np.arange(k)[None, None, :]
                gy = lo[idx, 1][:, None, None] + np.arange(k)[None, :, None]
                px = gx.astype(np.float32); py = gy.astype(np.float32)
                a = A[idx][:, None, None, :]; b = B[idx][:, None, None, :]; c = C[idx][:, None, None, :]

                def edge(p0, p1):
                    ex = p1[..., 0] - p0[..., 0]; ey = p1[..., 1] - p0[..., 1]
                    Ln = np.sqrt(ex * ex + ey * ey) + 1e-9
                    w = (px - p0[..., 0]) * ey - (py - p0[..., 1]) * ex
                    return w / Ln, w
                d0, w0 = edge(b, c); d1, w1 = edge(c, a); d2, w2 = edge(a, b)
                area = w0 + w1 + w2
                sgn = np.sign(area); sgn[sgn == 0] = 1
                d0 = d0 * sgn; d1 = d1 * sgn; d2 = d2 * sgn
                ins = (d0 >= -tol) & (d1 >= -tol) & (d2 >= -tol) & (gx < S) & (gy < S) & (gx <= hi[idx, 0][:, None, None]) & (gy <= hi[idx, 1][:, None, None])
                ar = np.where(np.abs(area) < 1e-12, 1e-12, area)
                l0 = np.clip(w0 / ar, 0, 1); l1 = np.clip(w1 / ar, 0, 1); l2 = np.clip(w2 / ar, 0, 1)
                ls = l0 + l1 + l2 + 1e-9; l0 /= ls; l1 /= ls; l2 /= ls
                ti, yy, xx = np.nonzero(ins)
                X = gx[ti, 0, xx]; Y = gy[ti, yy, 0]
                if tol > 0:
                    free = part[Y, X] == 0
                    ti = ti[free]; yy = yy[free]; xx = xx[free]; X = X[free]; Y = Y[free]
                tri = idx[ti]
                L0 = l0[ti, yy, xx][:, None]; L1 = l1[ti, yy, xx][:, None]; L2 = l2[ti, yy, xx][:, None]
                pos[Y, X] = P[I[tri, 0]] * L0 + P[I[tri, 1]] * L1 + P[I[tri, 2]] * L2
                n = N[I[tri, 0]] * L0 + N[I[tri, 1]] * L1 + N[I[tri, 2]] * L2
                nrm[Y, X] = n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)
                part[Y, X] = pid
    for tol in [0.0, 0.75]:      # primeiro os texels dentro dos triângulos, depois a borda (só onde ficou vazio)
        raster('glider_body', 1, tol)
        raster('glider_prop', 2, tol)
    return pos, nrm, part


def heightfield():
    V = np.fromfile(D + 'glider_body_v.bin', dtype=np.float32).reshape(-1, 8)
    I = np.fromfile(D + 'glider_body_i.bin', dtype=np.int32).reshape(-1, 3)
    P = V[:, 0:3]
    res = 0.02
    x0, z0 = -3.85, -2.7
    W = int(7.7 / res) + 1; H = int(5.4 / res) + 1
    top = np.full((H, W), -1.0)
    A = P[I[:, 0]]; B = P[I[:, 1]]; Cc = P[I[:, 2]]
    for s in np.linspace(0, 1, 7):
        for t in np.linspace(0, 1, 7):
            if s + t > 1:
                continue
            Q = A + (B - A) * s + (Cc - A) * t
            ix = ((Q[:, 0] - x0) / res).astype(int); iz = ((Q[:, 2] - z0) / res).astype(int)
            np.maximum.at(top, (iz, ix), Q[:, 1])
    for k in range(3):
        pad = np.pad(top, 1, constant_values=-1)
        nb = np.max([pad[1 + dy:H + 1 + dy, 1 + dx:W + 1 + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)], axis=0)
        top = np.where(top < 0, nb, top)
    return top


CACHE = D + 'raster.npz'
if os.path.exists(CACHE):
    z_ = np.load(CACHE)
    pos, nrm, part, top = z_['pos'], z_['nrm'], z_['part'], z_['top']
else:
    pos, nrm, part = rasterize()
    top = heightfield()
    np.savez(CACHE, pos=pos, nrm=nrm, part=part, top=top)
print('malha pronta (%.0f s)' % (time.time() - T0))

# ================= 2. peças (as mesmas da Rei Lobo) =================
c0 = np.asarray(Image.open(GD + 'assets/vehicles/glider_0.jpg').convert('RGB')).astype(np.float32) / 255
o0 = np.asarray(Image.open(GD + 'assets/vehicles/glider_1.jpg').convert('RGB').resize((S, S), Image.BILINEAR)).astype(np.float32) / 255
x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
nx, ny, nz = nrm[..., 0], nrm[..., 1], nrm[..., 2]
body = part == 1
prop = part == 2
lum = c0 @ np.array([0.3, 0.59, 0.11], np.float32)
mx_ = c0.max(-1); mn_ = c0.min(-1); sat = (mx_ - mn_) / np.maximum(mx_, 1e-3)
orange = (c0[..., 0] > c0[..., 1] * 1.25) & (c0[..., 1] >= c0[..., 2]) & (sat > 0.4) & (mx_ > 0.25)

ix = np.clip(((x + 3.85) / 0.02).astype(int), 0, top.shape[1] - 1)
iz = np.clip(((z + 2.7) / 0.02).astype(int), 0, top.shape[0] - 1)
dtop = top[iz, ix] - y
sail = body & (y > 2.45) & (z > -1.8) & (dtop < 0.2)
wlet = body & (np.abs(x) > 3.35) & (np.abs(nx) > 0.6) & (y > 2.5)
PODS = [((-0.612, 0.855, 0.662), (0.028, -0.076, 0.997), 0.58, 0.175),
        ((0.585, 0.814, 0.691), (-0.044, 0.006, 0.999), 0.58, 0.175),
        ((-0.773, 1.163, -0.628), (0.049, -0.084, 0.995), 0.63, 0.19),
        ((0.753, 1.151, -0.601), (-0.042, -0.083, 0.996), 0.63, 0.19)]
nose = body & (x > -0.48) & (x < 0.5) & (y > 0.88) & (y < 1.36) & (z > 1.42) & (z < 2.5)
rc = np.sqrt(x ** 2 + (y - 1.944) ** 2)
cage = body & (z < -2.33) & (rc > 0.9) & (rc < 1.15)
WHEELS = [((1.65, 0.47, -1.618), 0.465, (1.40, 1.92)), ((-1.65, 0.47, -1.618), 0.465, (-1.92, -1.40)), ((0.0, 0.372, 2.235), 0.37, (-0.16, 0.16))]

# desenho da asa (vista de cima, em metros da malha)
RES = 0.004
X0, Z1, Z0 = -3.85, 1.05, -1.8
PW, PH = int(7.7 / RES), int((Z1 - Z0) / RES)
SSD = 2

zc = -2.7 + (np.arange(top.shape[0]) + 0.5) * 0.02
M_ = (top > 2.45) & (zc[:, None] > -1.8)
cols = np.where(M_.any(0))[0]
xle = -3.85 + (cols + 0.5) * 0.02
zle = np.array([zc[np.where(M_[:, c])[0]].max() for c in cols])
zte = np.array([zc[np.where(M_[:, c])[0]].min() for c in cols])
k_ = np.ones(5) / 5
zle = np.convolve(np.pad(zle, 2, mode='edge'), k_, 'valid'); zte = np.convolve(np.pad(zte, 2, mode='edge'), k_, 'valid')


def to_px(px, pz):
    return ((px - X0) / RES * SSD, (Z1 - pz) / RES * SSD)


def z_le(xq):
    return float(np.interp(xq, xle, zle))


def z_te(xq):
    return float(np.interp(xq, xle, zte))


def srgb(c):
    return np.array(c, np.float32) / 255


def sample(img, u, v):
    H_, W_ = img.shape[:2]
    u = np.clip(u, 0, W_ - 1.001); v = np.clip(v, 0, H_ - 1.001)
    u0 = np.floor(u).astype(int); v0 = np.floor(v).astype(int); fu = (u - u0)[:, None]; fv = (v - v0)[:, None]
    return (img[v0, u0] * (1 - fu) * (1 - fv) + img[v0, u0 + 1] * fu * (1 - fv) + img[v0 + 1, u0] * (1 - fu) * fv + img[v0 + 1, u0 + 1] * fu * fv)


def band(dr, z_of, a, b, fill):
    up = [to_px(xx, zz + a) for xx, zz in zip(xle, z_of)]
    dn = [to_px(xx, zz + b) for xx, zz in zip(xle, z_of)]
    dr.polygon(up + dn[::-1], fill=fill)


def canvas():
    return Image.new('RGBA', (PW * SSD, PH * SSD), (0, 0, 0, 0))


def put_design(col, rough, metal, glow, img_top, img_bot, base, rg=0.5, mt=0.04):
    """desenho da asa (RGBA, alfa = cobre a cor de base); glow: (top, bot) com o brilho em escala de cinza"""
    for i, (msk, img) in enumerate(((sail & (ny >= 0), img_top), (sail & (ny < 0), img_bot))):
        u = (x[msk] - X0) / RES; v = (Z1 - z[msk]) / RES
        s = sample(img, u, v)
        grain = 1.0 + (lum[msk] - 0.35)[:, None] * 0.12
        col[msk] = (base[None] * (1 - s[:, 3:4]) + s[:, :3] * s[:, 3:4]) * grain
        rough[msk] = rg; metal[msk] = mt
        if glow is not None and glow[i] is not None:
            glow_s = sample(glow[i][..., None], u, v)[:, 0]
            gl[msk] = np.maximum(gl[msk], glow_s)


def pods(col, rough, metal, fn):
    for (c, ax, h, Rr) in PODS:
        c = np.array(c, np.float32); ax = np.array(ax, np.float32); ax /= np.linalg.norm(ax)
        if ax[2] < 0:
            ax = -ax
        Q = pos - c
        t = Q @ ax
        q = Q - t[..., None] * ax
        rad = np.linalg.norm(q, axis=-1)
        m = body & (np.abs(t) < h + 0.06) & (rad < Rr * 1.35) & ~sail
        out_d = np.array([np.sign(c[0]), 0, 0], np.float32); out_d -= ax * (out_d @ ax); out_d /= np.linalg.norm(out_d)
        up_d = np.cross(ax, out_d)
        if up_d[1] < 0:
            up_d = -up_d
        ang = np.arctan2(q[m] @ up_d, q[m] @ out_d)
        fn(m, np.abs(t[m]), t[m], ang, h, Rr, c)


def nose_shell():
    CELL = 0.012
    m = nose
    iz_ = np.clip(((z - 1.4) / CELL).astype(int), 0, 99); iy_ = np.clip(((y - 0.85) / CELL).astype(int), 0, 49)
    sd = (x >= 0).astype(int)
    xm = np.zeros((2, 100, 50), np.float32)
    np.maximum.at(xm, (sd[m], iz_[m], iy_[m]), np.abs(x[m]))
    outer = m & (np.abs(x) > xm[sd, iz_, iy_] - 0.035) & (np.abs(nx) > 0.3)
    ix2 = np.clip(((x + 0.5) / CELL).astype(int), 0, 99); iz2 = np.clip(((z - 1.4) / CELL).astype(int), 0, 99)
    ym = np.full((100, 100), -9.0, np.float32)
    np.maximum.at(ym, (ix2[m], iz2[m]), y[m])
    mt = m & (ny > 0.45) & (y > ym[ix2, iz2] - 0.035)
    return outer, mt


NOSE_OUT, NOSE_TOP = nose_shell()
SN = 2; NW, NH = 1200, 600


def nz(zz, yy):
    return ((zz - 1.4) / 1.2 * NW * SN, (1.45 - yy) / 0.6 * NH * SN)


def nose_art(col, art):
    """arte RGBA (NW x NH depois de reduzir) projetada de lado no nariz (z 1.4..2.6, y 1.45..0.85)"""
    A_ = np.asarray(art.resize((NW, NH), Image.LANCZOS)).astype(np.float32) / 255
    u = (z[NOSE_OUT] - 1.4) / 1.2 * (NW - 1); v = (1.45 - y[NOSE_OUT]) / 0.6 * (NH - 1)
    s_ = sample(A_, u, v)
    col[NOSE_OUT] = col[NOSE_OUT] * (1 - s_[:, 3:4]) + s_[:, :3] * s_[:, 3:4]
    return s_


def wheels(col, rough, metal, rim_col, tire_k=0.9):
    for (c, Rw, (xa, xb)) in WHEELS:
        ryz = np.sqrt((y - c[1]) ** 2 + (z - c[2]) ** 2)
        slab = body & (x > xa) & (x < xb) & (ryz < Rw * 1.04)
        tire = slab & (ryz > Rw * 0.64)
        col[tire] = (lum[tire] * tire_k)[:, None] * np.ones(3, np.float32)
        rough[tire] = 0.9; metal[tire] = 0.0
        rim = slab & (ryz <= Rw * 0.64) & (ryz > Rw * 0.2)
        col[rim] = rim_col[None] * (0.5 + 1.0 * lum[rim])[:, None]
        rough[rim] = 0.3; metal[rim] = 0.4


def finish_tex(name, col, rough, metal, glow=None):
    filled = part > 0
    g = gl if glow is None else glow
    for it in range(10):
        acc = np.zeros_like(col); cnt = np.zeros((S, S), np.float32)
        accr = np.zeros((S, S), np.float32); accm = np.zeros((S, S), np.float32); accg = np.zeros((S, S), np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
            f = np.roll(np.roll(filled, dy, 0), dx, 1)
            acc += np.roll(np.roll(col, dy, 0), dx, 1) * f[..., None]
            accr += np.roll(np.roll(rough, dy, 0), dx, 1) * f
            accm += np.roll(np.roll(metal, dy, 0), dx, 1) * f
            accg += np.roll(np.roll(g, dy, 0), dx, 1) * f
            cnt += f
        new = ~filled & (cnt > 0)
        col[new] = acc[new] / cnt[new][:, None]
        rough[new] = accr[new] / cnt[new]; metal[new] = accm[new] / cnt[new]; g[new] = accg[new] / cnt[new]
        filled |= new
    col[~filled] = 0.05
    rgb = (np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8)
    if g.max() > 0:
        a = (np.clip(g, 0, 1) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(np.dstack([rgb, a]), 'RGBA').save(OUT + 'planador_%s_cor.png' % name)
    else:
        Image.fromarray(rgb).save(OUT + 'planador_%s_cor.png' % name)
    orm = np.stack([o0[..., 0], np.clip(rough, 0, 1), np.clip(metal, 0, 1)], -1)
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(OUT + 'planador_%s_orm.png' % name)
    print('ok: %splanador_%s_cor.png e _orm.png (%.0f s)' % (OUT, name, time.time() - T0))


gl = np.zeros((S, S), np.float32)


def debug_planta():
    im = canvas(); dr = ImageDraw.Draw(im)
    band(dr, zle, 0.0, -9.0, (0, 0, 0, 0))
    up = [to_px(xx, zz) for xx, zz in zip(xle, zle)]
    dn = [to_px(xx, zz) for xx, zz in zip(xle, zte)]
    dr.polygon(up + dn[::-1], fill=(120, 160, 220, 255))
    for xv in np.arange(-3.5, 3.6, 0.5):
        dr.line([to_px(xv, 1.05), to_px(xv, -1.8)], fill=(255, 255, 255, 120), width=2)
    for zv in np.arange(-1.5, 1.01, 0.5):
        dr.line([to_px(-3.85, zv), to_px(3.85, zv)], fill=(255, 255, 255, 120), width=2)
    im.resize((PW, PH)).save('/tmp/claude-0/s/104798958856/scratchpad/lote3/plan/planta.png')
    print('xle', xle[::20].round(2)); print('zle', zle[::20].round(2)); print('zte', zte[::20].round(2))


# ================= 3. penas (arcanjo) =================
def pena(bx, bz, ux, uz, L, W, t0=0.0, t1=1.0, ew=1.0, el=1.0, n=22):
    """contorno de uma pena vista de cima (pixels do desenho): base estreita, corpo cheio e ponta redonda.
    (ux, uz) unitário = para onde aponta; ew/el = escala da largura/comprimento; t0..t1 = trecho da pena"""
    px_, pz_ = -uz, ux
    left, right = [], []
    for i in range(n + 1):
        t = t0 + (t1 - t0) * i / n
        w = 0.5 * (0.5 + 0.5 * t / 0.62) if t <= 0.62 else 0.5 * math.sqrt(max(0.0, 1 - ((t - 0.62) / 0.38) ** 2))
        w *= W * ew
        tl = t * L * el
        cx_, cz_ = bx + ux * tl, bz + uz * tl
        left.append(to_px(cx_ + px_ * w, cz_ + pz_ * w)); right.append(to_px(cx_ - px_ * w, cz_ - pz_ * w))
    return left + right[::-1]


def px_w(m):
    return max(1, int(round(m / RES * SSD)))


# fileiras da asa, de trás para a frente: (nome, fração da corda na base, comprimento (k corda, + m), largura, passo,
# abertura no meio e na ponta (graus, para fora), meio passo de defasagem)
FILEIRAS = [('remige', 0.50, None, 0.34, 0.235, 8, 58, 0.0),
            ('grande', 0.29, (0.36, 0.06), 0.30, 0.20, 6, 34, 0.5),
            ('media', 0.15, (0.24, 0.06), 0.24, 0.16, 5, 26, 0.0),
            ('pequena', 0.065, (0.17, 0.05), 0.20, 0.13, 4, 20, 0.5),
            ('pequena', 0.0, (0.13, 0.05), 0.17, 0.11, 3, 16, 0.0)]


def asa_penas(P, seed, fundo, dg=None, img=None):
    """as duas meias-asas cobertas de penas. P[nome] = dict(corpo, ponta, franja, contorno, haste, barras(opcional),
    brilho_haste, brilho_contorno). dg = desenho do brilho (arcanjo)"""
    im = img or canvas(); dr = ImageDraw.Draw(im)
    up = [to_px(xx, zz + 0.2) for xx, zz in zip(xle, zle)]
    dn = [to_px(xx, zz - 0.4) for xx, zz in zip(xle, zte)]
    dr.polygon(up + dn[::-1], fill=fundo)
    rng = np.random.default_rng(seed)
    for (nm, frac, Lk, W, sp, a0, a1, off) in FILEIRAS:
        p = P[nm]
        xs = np.arange(0.1 + off * sp, 3.95, sp)
        for xv in xs[::-1]:
            for side in (-1, 1):
                xx = side * xv
                zl, zt = z_le(xx), z_te(xx)
                ch = zl - zt
                bz = zl - frac * ch + rng.uniform(-0.015, 0.015)
                k = min(1.0, xv / 3.85)
                ang = math.radians(a0 + (a1 - a0) * k ** 2.2 + rng.uniform(-2, 2))
                ux, uz = side * math.sin(ang), -math.cos(ang)
                if Lk is None:          # rêmiges: até passar 12 cm do bordo de fuga
                    L = 0.6
                    for _ in range(3):
                        L = min(1.45, max(0.35, (bz - z_te(xx + ux * L)) / max(0.2, -uz) + 0.12))
                else:
                    L = Lk[0] * ch + Lk[1]
                L *= rng.uniform(0.95, 1.05)
                Wk = W * rng.uniform(0.94, 1.06)
                dr.polygon(pena(xx, bz, ux, uz, L, Wk, ew=1.16, el=1.035), fill=p['contorno'])
                dr.polygon(pena(xx, bz, ux, uz, L, Wk), fill=p['franja'])
                dr.polygon(pena(xx, bz, ux, uz, L, Wk, ew=0.78, el=0.93), fill=p['corpo'])
                dr.polygon(pena(xx, bz, ux, uz, L, Wk, 0.55, 1.0, ew=0.78, el=0.93), fill=p['ponta'])
                for tb in p.get('barras', ()):
                    dr.polygon(pena(xx, bz, ux, uz, L, Wk, tb, tb + 0.055, ew=0.79, el=0.93, n=4), fill=p['barra'])
                h0 = to_px(xx + ux * L * 0.03, bz + uz * L * 0.03); h1 = to_px(xx + ux * L * 0.86, bz + uz * L * 0.86)
                dr.line([h0, h1], fill=p['haste'], width=px_w(0.014 if nm == 'remige' else 0.011))
                if dg is not None:
                    if p.get('brilho_contorno', 0):
                        dg.polygon(pena(xx, bz, ux, uz, L, Wk, ew=1.16, el=1.035), fill=p['brilho_contorno'])
                        dg.polygon(pena(xx, bz, ux, uz, L, Wk), fill=0)
                    dg.line([h0, h1], fill=p['brilho_haste'], width=px_w(0.02 if nm == 'remige' else 0.015))
    return im


def borda_ataque(dr, cor, filete, larg=0.09):
    band(dr, zle, 0.12, -larg, cor)
    band(dr, zle, -larg, -larg - 0.016, filete)


def to_np(im):
    return np.asarray(im.resize((PW, PH), Image.LANCZOS)).astype(np.float32) / 255


def g_np(g):
    return None if g is None else np.asarray(g.resize((PW, PH), Image.LANCZOS)).astype(np.float32) / 255


def emblema_sol(dr, dg, cx, cz, r, cor, cor2):
    """ornamento dourado no meio da asa (anéis e raios), com brilho"""
    for k in range(16):
        a = k * math.pi / 8
        L_ = r * (1.0 if k % 2 == 0 else 0.7)
        p = [to_px(cx + math.cos(a) * r * 0.42, cz + math.sin(a) * r * 0.42),
             to_px(cx + math.cos(a + 0.09) * r * 0.5, cz + math.sin(a + 0.09) * r * 0.5),
             to_px(cx + math.cos(a) * L_, cz + math.sin(a) * L_),
             to_px(cx + math.cos(a - 0.09) * r * 0.5, cz + math.sin(a - 0.09) * r * 0.5)]
        dr.polygon(p, fill=cor)
        if dg is not None:
            dg.polygon(p, fill=255)
    for rr, w, c in ((0.4, 0.035, cor), (0.3, 0.02, cor2), (0.16, 0.16, cor)):
        bb = [to_px(cx - r * rr, cz + r * rr), to_px(cx + r * rr, cz - r * rr)]
        if w >= 0.15:
            dr.ellipse(bb, fill=c)
            if dg is not None:
                dg.ellipse(bb, fill=255)
        else:
            dr.ellipse(bb, outline=c, width=int(r * w / RES * SSD))
            if dg is not None:
                dg.ellipse(bb, outline=255, width=int(r * w / RES * SSD))


# ================= 4. as skins =================
def base_chassi(col, rough, metal, cor, k_lum, cor_laranja, rg, mt):
    fr = body.copy()
    col[fr] = (k_lum[0] + k_lum[1] * lum[fr] ** 1.2)[:, None] * np.array(cor, np.float32)
    o = fr & orange
    col[o] = np.array(cor_laranja, np.float32)[None] * (0.55 + 0.9 * lum[o])[:, None]
    rough[fr] = rg; metal[fr] = mt


def helice(col, rough, metal, pa, ponta, filete):
    pa, ponta, filete = srgb(pa), srgb(ponta), srgb(filete)
    m = prop
    rp = np.sqrt((x - 0.022) ** 2 + (y - 0.058) ** 2)
    col[m] = np.array(pa, np.float32)[None] * (0.75 + 0.5 * lum[m])[:, None]
    t1 = m & (rp > 0.70)
    col[t1] = np.array(ponta, np.float32)[None] * (0.8 + 0.4 * lum[t1])[:, None]
    t2 = m & (rp > 0.655) & (rp < 0.685)
    col[t2] = np.array(filete, np.float32)[None]
    hub = m & (rp < 0.075)
    col[hub] = np.array(ponta, np.float32)[None] * 0.9
    rough[m] = 0.32; metal[m] = 0.25
    return t1


def tanques(col, rough, metal, corpo, faixa, filete, rg=0.26, mt=0.2, brilho=0.0):
    def fn(m, at, tt, ang, h, Rr, c):
        cc = np.repeat(np.array(corpo, np.float32)[None], m.sum(), 0) * (0.88 + 0.3 * lum[m])[:, None]
        bnd = (at > h - 0.20) & (at < h - 0.12)
        cc[bnd] = np.array(faixa, np.float32)[None] * (0.85 + 0.3 * lum[m][bnd])[:, None]
        pin = (at > h - 0.235) & (at < h - 0.215)
        cc[pin] = np.array(filete, np.float32)[None]
        col[m] = cc
        rough[m] = rg; metal[m] = mt
        if brilho > 0:
            gg = gl[m]; gg[bnd | pin] = brilho; gl[m] = gg
    pods(col, rough, metal, fn)


def ceu_azul():
    gl[:] = 0
    col = np.zeros((S, S, 3), np.float32); rough = np.full((S, S), 0.45, np.float32); metal = np.full((S, S), 0.5, np.float32)
    NAVY = (18, 42, 98, 255); SKY = (64, 150, 230, 255); SKY2 = (128, 196, 246, 255); WH = (246, 248, 250, 255); DEEP = (30, 98, 196, 255)
    def asa(bottom):
        im = canvas(); dr = ImageDraw.Draw(im)
        up = [to_px(xx, zz + 0.2) for xx, zz in zip(xle, zle)]
        dn = [to_px(xx, zz - 0.3) for xx, zz in zip(xle, zte)]
        dr.polygon(up + dn[::-1], fill=WH if bottom else SKY)
        if not bottom:
            # painéis em leque saindo do meio do bordo de fuga (como as velas de verdade): azul fundo, céu e claro
            cx_, cz_ = 0.0, -1.9
            angs = [-1.38, -1.18, -0.92, -0.62, -0.3, 0.0, 0.3, 0.62, 0.92, 1.18, 1.38]
            fills = [WH, SKY2, DEEP, SKY, SKY2, SKY2, SKY, DEEP, SKY2, WH]
            for a0, a1, fl in zip(angs[:-1], angs[1:], fills):
                R = 9.0
                p = [to_px(cx_, cz_), to_px(cx_ + math.sin(a0) * R, cz_ + math.cos(a0) * R), to_px(cx_ + math.sin(a1) * R, cz_ + math.cos(a1) * R)]
                dr.polygon(p, fill=fl)
            for a in angs[1:-1]:
                dr.line([to_px(cx_, cz_), to_px(cx_ + math.sin(a) * 9, cz_ + math.cos(a) * 9)], fill=NAVY, width=int(0.022 / RES * SSD))
        else:
            for side in (-1, 1):
                p = [to_px(side * 3.0, 2.0), to_px(side * 3.9, 2.0), to_px(side * 3.9, -2.0), to_px(side * 2.6, -2.0)]
                dr.polygon(p, fill=SKY)
        borda_ataque(dr, NAVY, WH, 0.085)
        band(dr, zte, -0.10, 0.03, NAVY if not bottom else SKY)
        return to_np(im)
    base_chassi(col, rough, metal, (0.93, 0.96, 1.0), (0.42, 0.5), srgb((64, 150, 230)), 0.33, 0.6)
    put_design(col, rough, metal, None, asa(False), asa(True), srgb((64, 150, 230)), rg=0.45, mt=0.05)
    m = wlet
    col[m] = srgb((246, 248, 250))[None] * (0.85 + 0.3 * lum[m])[:, None]
    col[m] = np.where((y[m] < 2.78)[:, None], srgb((18, 42, 98))[None], col[m])
    rough[m] = 0.3; metal[m] = 0.1
    tanques(col, rough, metal, srgb((240, 244, 248)), srgb((64, 150, 230)), srgb((18, 42, 98)))
    m = nose
    col[m] = srgb((240, 244, 248))[None] * (0.88 + 0.25 * lum[m])[:, None]
    rough[m] = 0.28; metal[m] = 0.12
    art = Image.new('RGBA', (NW * SN, NH * SN), (0, 0, 0, 0)); dn = ImageDraw.Draw(art)
    dn.polygon([nz(2.5, 1.02), nz(1.4, 1.20), nz(1.4, 1.05), nz(2.5, 0.92)], fill=(64, 150, 230, 255))
    dn.polygon([nz(2.5, 1.045), nz(1.4, 1.225), nz(1.4, 1.205), nz(2.5, 1.025)], fill=(18, 42, 98, 255))
    nose_art(col, art)
    m = cage
    col[m] = srgb((96, 176, 240))[None] * (0.6 + 0.8 * lum[m])[:, None]
    rough[m] = 0.3; metal[m] = 0.35
    wheels(col, rough, metal, srgb((240, 244, 248)))
    helice(col, rough, metal, (236, 240, 246), (40, 120, 220), (18, 42, 98))
    finish_tex('ceu_azul', col, rough, metal)


# ---------------- vitral ----------------
VIDROS = {'rubi': (178, 18, 46), 'ambar': (240, 150, 18), 'ouro': (236, 192, 64), 'safira': (22, 64, 186), 'turquesa': (18, 166, 190),
          'esmeralda': (16, 136, 70), 'ametista': (118, 38, 168), 'rosa': (214, 62, 124)}
CHUMBO = (30, 30, 34)


def vitral_np(rosa=True, seed=5, k_cor=1.0):
    """vidraça vista de cima (canvas inteiro, RGBA float): rosácea no meio da asa (miolo de ouro, 8 pétalas de rubi,
    anéis de safira/turquesa e ametista/esmeralda) e o resto em cacos de vidro (Voronoi) que vão do quente perto da
    rosácea ao frio nas pontas; o chumbo escuro entre os vidros e cada vidro mais claro no meio"""
    W_, H_ = PW * SSD, PH * SSD
    r_ = RES / SSD
    xx = X0 + (np.arange(W_) + 0.5) * r_
    zz = Z1 - (np.arange(H_) + 0.5) * r_
    X, Z = np.meshgrid(xx.astype(np.float32), zz.astype(np.float32))
    rng = np.random.default_rng(seed)
    # cacos: grade com sorteio, cada pixel olha as 9 células em volta (o mais perto e o segundo mais perto)
    c = 0.3
    gx = np.floor((X - X0) / c).astype(np.int32)
    gz = np.floor((Z - Z0) / c).astype(np.int32)
    NX, NZ = int(7.7 / c) + 3, int((Z1 - Z0) / c) + 3
    jit = rng.uniform(0.12, 0.88, (NZ + 2, NX + 2, 2)).astype(np.float32)
    d1 = np.full(X.shape, 1e9, np.float32)
    d2 = np.full(X.shape, 1e9, np.float32)
    s1 = np.zeros(X.shape + (2,), np.float32)
    s2 = np.zeros(X.shape + (2,), np.float32)
    id1 = np.zeros(X.shape, np.int32)
    for dz in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx = np.clip(gx + dx, -1, NX)
            cz = np.clip(gz + dz, -1, NZ)
            j_ = jit[cz + 1, cx + 1]
            sp = np.stack([X0 + (cx + j_[..., 0]) * c, Z0 + (cz + j_[..., 1]) * c], -1)
            d = (X - sp[..., 0]) ** 2 + (Z - sp[..., 1]) ** 2
            n1 = d < d1
            n2 = ~n1 & (d < d2)
            d2 = np.where(n1, d1, np.where(n2, d, d2))
            s2 = np.where(n1[..., None], s1, np.where(n2[..., None], sp, s2))
            d1 = np.where(n1, d, d1)
            s1 = np.where(n1[..., None], sp, s1)
            id1 = np.where(n1, (cz + 1) * 1000 + (cx + 1), id1)
    ab = s2 - s1
    borda = (d2 - d1) / (2 * np.sqrt((ab ** 2).sum(-1)) + 1e-6)
    # cor de cada caco: quente perto da rosácea, frio para as pontas (com sorteio)
    quentes = ['rubi', 'ambar', 'ouro', 'rosa']
    frios = ['safira', 'turquesa', 'esmeralda', 'ametista']
    h = (np.sin(id1 * 12.9898) * 43758.5453) % 1.0
    h2 = (np.sin(id1 * 78.233 + 1.7) * 23421.631) % 1.0
    dist_c = np.sqrt(s1[..., 0] ** 2 + ((s1[..., 1] + 0.3) * 1.3) ** 2)
    frio = h2 < np.clip((dist_c - 1.1) / 2.2, 0.0, 0.95)
    pal_q = np.array([VIDROS[k] for k in quentes], np.float32) / 255
    pal_f = np.array([VIDROS[k] for k in frios], np.float32) / 255
    k4 = np.minimum((h * 4).astype(int), 3)
    cor = np.where(frio[..., None], pal_f[k4], pal_q[k4])
    if rosa:
        dx_, dz_ = X, Z + 0.3
        r = np.sqrt(dx_ ** 2 + dz_ ** 2)
        a = np.arctan2(dz_, dx_)
        R = 1.05
        dentro = r < R
        for (r0, r1, n, ca, cb, rod) in ((0.0, 0.2, 1, 'ouro', 'ouro', 0.0), (0.2, 0.47, 8, 'rubi', 'rubi', 0.0),
                                         (0.47, 0.76, 16, 'safira', 'turquesa', 0.5), (0.76, R, 24, 'ametista', 'esmeralda', 0.0)):
            m = dentro & (r >= r0) & (r < r1)
            u = (a + np.pi) / (2 * np.pi) * n + rod
            setor = np.floor(u).astype(int) % n
            if n > 1:
                bd = np.minimum(np.minimum(r - r0, r1 - r), (0.5 - np.abs(u % 1.0 - 0.5)) * 2 * np.pi * r / n)
            else:
                bd = r1 - r
            ccor = np.where((setor % 2 == 0)[..., None], np.array(VIDROS[ca], np.float32) / 255, np.array(VIDROS[cb], np.float32) / 255)
            cor = np.where(m[..., None], ccor, cor)
            borda = np.where(m, bd, borda)
        # anel de chumbo grosso em volta da rosácea; os cacos de fora param nele
        fora = ~dentro
        borda = np.where(fora & (r < R + 0.045), 0.0, borda)
        borda = np.where(fora & (r >= R + 0.045), np.minimum(borda, r - R - 0.045 + 0.011), borda)
    # vidro: mais claro no meio, chumbo nas bordas, um pouco de ondulação
    meio = np.clip(borda / 0.11, 0, 1)
    tex = 1.0 + 0.06 * np.sin(X * 37.0 + np.sin(Z * 23.0) * 2.0) * np.sin(Z * 29.0 + X * 7.0)
    vid = cor * (0.62 + 0.5 * meio ** 0.7)[..., None] * tex[..., None] * k_cor
    vid = vid + (np.clip(1 - np.abs(borda - 0.035) / 0.012, 0, 1) * 0.16)[..., None]
    lw = 0.011
    chumbo = np.clip((lw + r_ - borda) / (2 * r_), 0, 1)
    out = vid * (1 - chumbo[..., None]) + (np.array(CHUMBO, np.float32) / 255) * chumbo[..., None]
    return np.dstack([np.clip(out, 0, 1), np.ones(X.shape, np.float32)])


def vitral():
    gl[:] = 0
    col = np.zeros((S, S, 3), np.float32); rough = np.full((S, S), 0.45, np.float32); metal = np.full((S, S), 0.5, np.float32)
    ims = []
    for rosa, sd, k in ((True, 5, 1.0), (False, 6, 0.8)):
        im = Image.fromarray((vitral_np(rosa, sd, k) * 255 + 0.5).astype(np.uint8), 'RGBA')
        dr = ImageDraw.Draw(im)
        borda_ataque(dr, CHUMBO + (255,), VIDROS['ouro'] + (255,), 0.075)
        band(dr, zte, -0.10, 0.025, CHUMBO + (255,))
        ims.append(to_np(im))
    base_chassi(col, rough, metal, (0.5, 0.52, 0.56), (0.1, 0.35), srgb(VIDROS['ouro']), 0.38, 0.55)
    put_design(col, rough, metal, None, ims[0], ims[1], srgb(CHUMBO), rg=0.46, mt=0.04)
    m = wlet
    col[m] = srgb(VIDROS['rubi'])[None] * (0.8 + 0.4 * lum[m])[:, None]
    col[m] = np.where((y[m] > 3.05)[:, None], srgb(VIDROS['ouro'])[None], col[m])
    rough[m] = 0.25; metal[m] = 0.2
    tanques(col, rough, metal, srgb(VIDROS['rubi']), srgb(VIDROS['ouro']), srgb((246, 236, 206)), rg=0.25, mt=0.2)
    # nariz grafite com uma fileira de losangos de vidro de cada lado
    m = nose
    col[m] = srgb((58, 60, 66))[None] * (0.8 + 0.4 * lum[m])[:, None]
    rough[m] = 0.3; metal[m] = 0.4
    art = Image.new('RGBA', (NW * SN, NH * SN), (0, 0, 0, 0)); dn_ = ImageDraw.Draw(art)
    cores = ['rubi', 'ouro', 'safira', 'esmeralda', 'ametista']
    for k in range(9):
        zc_ = 1.5 + k * 0.115
        yc_ = 1.07 + 0.012 * k
        dn_.polygon([nz(zc_ - 0.06, yc_), nz(zc_, yc_ + 0.055), nz(zc_ + 0.06, yc_), nz(zc_, yc_ - 0.055)], fill=CHUMBO + (255,))
        dn_.polygon([nz(zc_ - 0.045, yc_), nz(zc_, yc_ + 0.041), nz(zc_ + 0.045, yc_), nz(zc_, yc_ - 0.041)], fill=VIDROS[cores[k % 5]] + (255,))
    dn_.polygon([nz(2.5, 0.985), nz(1.4, 0.96), nz(1.4, 0.94), nz(2.48, 0.965)], fill=VIDROS['ouro'] + (255,))
    nose_art(col, art)
    m = cage
    col[m] = srgb(VIDROS['ouro'])[None] * (0.6 + 0.8 * lum[m])[:, None]
    rough[m] = 0.25; metal[m] = 0.85
    wheels(col, rough, metal, srgb(VIDROS['ouro']))
    helice(col, rough, metal, (58, 60, 66), VIDROS['rubi'], VIDROS['ouro'])
    finish_tex('vitral', col, rough, metal)


OURO = (214, 168, 64, 255)
ARCANJO = {'remige': dict(corpo=(244, 245, 248, 255), ponta=(196, 212, 238, 255), franja=(255, 252, 244, 255), contorno=OURO,
                         haste=(226, 182, 76, 255), brilho_haste=255),
           'grande': dict(corpo=(250, 250, 250, 255), ponta=(214, 226, 244, 255), franja=(255, 253, 248, 255), contorno=OURO,
                         haste=(230, 188, 84, 255), brilho_haste=230),
           'media': dict(corpo=(252, 251, 248, 255), ponta=(238, 240, 246, 255), franja=(255, 254, 250, 255), contorno=OURO,
                        haste=(232, 192, 90, 255), brilho_haste=170),
           'pequena': dict(corpo=(253, 252, 250, 255), ponta=(242, 243, 248, 255), franja=(255, 255, 252, 255), contorno=OURO,
                          haste=(234, 196, 96, 255), brilho_haste=120)}


def aureola(dr, dg, cx, cz, rx, rz, larg, cor, brilho=255):
    """anel de luz (auréola) deitado na asa: elipse de contorno grosso, com o brilho junto"""
    bb = [to_px(cx - rx, cz + rz), to_px(cx + rx, cz - rz)]
    w = px_w(larg)
    dr.ellipse(bb, outline=cor, width=w)
    if dg is not None:
        dg.ellipse(bb, outline=brilho, width=w)


def brasao_arcanjo(dr, dg, cx, cz):
    """brasão de luz no meio da asa: raios de ouro em volta da auréola e a estrela de quatro pontas no centro"""
    def P(r, a):
        return to_px(cx + math.sin(a) * r, cz + math.cos(a) * r)
    dr.ellipse([to_px(cx - 1.02, cz + 1.02), to_px(cx + 1.02, cz - 1.02)], fill=(255, 254, 250, 255))
    dr.ellipse([to_px(cx - 1.02, cz + 1.02), to_px(cx + 1.02, cz - 1.02)], outline=(214, 168, 64, 255), width=px_w(0.016))
    dg.ellipse([to_px(cx - 1.02, cz + 1.02), to_px(cx + 1.02, cz - 1.02)], outline=140, width=px_w(0.016))
    for k in range(32):
        a = k * math.pi / 16
        R = (0.97, 0.66, 0.82, 0.66)[k % 4]
        w = 0.085 if k % 4 == 0 else 0.06
        p = [P(0.44, a - w), P(R, a), P(0.44, a + w)]
        dr.polygon(p, fill=(222, 176, 66, 255))
        dr.line([P(0.46, a), P(R - 0.04, a)], fill=(255, 236, 170, 255), width=px_w(0.01))
        dg.polygon(p, fill=200 if k % 4 == 0 else 150)
    dr.ellipse([to_px(cx - 0.44, cz + 0.44), to_px(cx + 0.44, cz - 0.44)], fill=(255, 254, 250, 255))
    dr.ellipse([to_px(cx - 0.42, cz + 0.42), to_px(cx + 0.42, cz - 0.42)], outline=(226, 182, 72, 255), width=px_w(0.07))
    dr.ellipse([to_px(cx - 0.385, cz + 0.385), to_px(cx + 0.385, cz - 0.385)], outline=(255, 244, 200, 255), width=px_w(0.012))
    dg.ellipse([to_px(cx - 0.42, cz + 0.42), to_px(cx + 0.42, cz - 0.42)], outline=255, width=px_w(0.07))
    st = []
    for k in range(8):
        a = k * math.pi / 4
        st.append(P(0.27 if k % 2 == 0 else 0.07, a))
    dr.polygon(st, fill=(226, 182, 72, 255))
    dg.polygon(st, fill=255)
    st2 = []
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 4
        st2.append(P(0.15 if k % 2 == 0 else 0.05, a - math.pi / 4))
    dr.polygon(st2, fill=(255, 246, 214, 255))


def arcanjo():
    gl[:] = 0
    col = np.zeros((S, S, 3), np.float32); rough = np.full((S, S), 0.45, np.float32); metal = np.full((S, S), 0.5, np.float32)
    g = Image.new('L', (PW * SSD, PH * SSD), 0); dg = ImageDraw.Draw(g)
    top_im = asa_penas(ARCANJO, 77, OURO, dg)
    dr = ImageDraw.Draw(top_im)
    borda_ataque(dr, (226, 182, 72, 255), (255, 250, 236, 255), 0.07)
    band(dg, zle, 0.12, -0.07, 255)
    brasao_arcanjo(dr, dg, 0.0, -0.3)
    bot = canvas(); db = ImageDraw.Draw(bot)
    up = [to_px(xx, zz + 0.2) for xx, zz in zip(xle, zle)]
    dn = [to_px(xx, zz - 0.3) for xx, zz in zip(xle, zte)]
    db.polygon(up + dn[::-1], fill=(244, 242, 236, 255))
    gb = Image.new('L', bot.size, 0); dgb = ImageDraw.Draw(gb)
    for side in (-1, 1):
        for k in range(9):
            xv = side * (0.5 + k * 0.38)
            db.line([to_px(xv, z_le(xv) - 0.1), to_px(xv * 1.08, z_te(xv) - 0.05)], fill=(226, 182, 72, 255), width=int(0.02 / RES * SSD))
            dgb.line([to_px(xv, z_le(xv) - 0.1), to_px(xv * 1.08, z_te(xv) - 0.05)], fill=160, width=int(0.02 / RES * SSD))
    borda_ataque(db, (226, 182, 72, 255), (255, 250, 236, 255), 0.07)
    band(dgb, zle, 0.12, -0.07, 220)
    base_chassi(col, rough, metal, (1.0, 0.97, 0.92), (0.5, 0.42), srgb((226, 182, 72)), 0.3, 0.35)
    put_design(col, rough, metal, (g_np(g), g_np(gb)), to_np(top_im), to_np(bot), srgb((244, 242, 236)), rg=0.4, mt=0.08)
    m = wlet
    col[m] = srgb((226, 182, 72))[None] * (0.8 + 0.4 * lum[m])[:, None]
    rough[m] = 0.22; metal[m] = 0.85; gl[m] = 0.7
    tanques(col, rough, metal, srgb((246, 244, 240)), srgb((226, 182, 72)), srgb((255, 236, 170)), rg=0.22, mt=0.25, brilho=0.8)
    m = nose
    col[m] = srgb((246, 244, 240))[None] * (0.88 + 0.22 * lum[m])[:, None]
    rough[m] = 0.25; metal[m] = 0.1
    art = Image.new('RGBA', (NW * SN, NH * SN), (0, 0, 0, 0)); dn_ = ImageDraw.Draw(art)
    # asinha dourada de cada lado do nariz (quatro penas em leque) e o filete de baixo
    for k in range(4):
        a = 0.35 + k * 0.22
        L_ = 0.34 - k * 0.04
        b0 = (1.98, 1.1)
        tip = (b0[0] - math.cos(a) * L_, b0[1] + math.sin(a) * L_ * 0.55)
        mid = ((b0[0] + tip[0]) / 2, (b0[1] + tip[1]) / 2)
        nrm_ = (-(tip[1] - b0[1]), tip[0] - b0[0])
        ln = math.hypot(*nrm_)
        wv = 0.035
        p = [nz(*b0), nz(mid[0] + nrm_[0] / ln * wv, mid[1] + nrm_[1] / ln * wv * 0.6), nz(*tip), nz(mid[0] - nrm_[0] / ln * wv, mid[1] - nrm_[1] / ln * wv * 0.6)]
        dn_.polygon(p, fill=(232, 186, 70, 255))
    dn_.ellipse([nz(1.95, 1.13), nz(2.03, 1.07)], fill=(255, 236, 170, 255))
    dn_.polygon([nz(2.5, 0.985), nz(1.4, 0.96), nz(1.4, 0.94), nz(2.48, 0.965)], fill=(232, 186, 70, 255))
    s_ = nose_art(col, art)
    gg = gl[NOSE_OUT]; gl[NOSE_OUT] = np.maximum(gg, s_[:, 3] * 0.9)
    m = cage
    col[m] = srgb((236, 196, 90))[None] * (0.7 + 0.6 * lum[m])[:, None]
    rough[m] = 0.2; metal[m] = 0.9; gl[m] = 1.0
    wheels(col, rough, metal, srgb((226, 182, 72)))
    t1 = helice(col, rough, metal, (244, 242, 236), (226, 182, 72), (255, 250, 236))
    gl[t1] = 0.6
    finish_tex('arcanjo', col, rough, metal)


SKINS = {'ceu_azul': ceu_azul, 'vitral': vitral, 'arcanjo': arcanjo}

if __name__ == '__main__':
    names = sys.argv[3:]
    if 'planta' in names:
        debug_planta()
    else:
        for nm in (names or list(SKINS)):
            SKINS[nm]()
