"""Ferramenta (roda no computador, não vai no jogo): arte da skin de paraquedas "Fúria do Dragão".
Velame visto de cima, esticado: x = envergadura (ponta esquerda -> direita), y = corda (bordo de ataque em
cima). Fundo preto que vai para vermelho escuro nas pontas e no bordo de fuga, com as costuras das células.
Dragão visto de cima, de asas abertas acompanhando a asa do paraquedas: cabeça para a frente, cauda enrolada
atrás. Pintado com relevo: as formas viram um mapa de altura (desfoques em camadas), daí sai a direção da
superfície e a luz (difusa + brilho metálico no dourado), escamas em fileiras, ossos das asas em relevo,
membranas vermelhas com veias e mais claras no meio dos painéis, sombra no tecido e contorno escuro.
Gera assets/vehicles/skins/chute_dragao.png (2048 x 576). Só usa numpy e PIL.
uso: python3 tools/make_chute_dragon.py
"""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SS = 2
W0, H0 = 2048, 576
W, H = W0 * SS, H0 * SS
OUT = "assets/vehicles/skins/chute_dragao.png"
CX = W0 / 2


def S(p):
    return (p[0] * SS, p[1] * SS)


def bez(pts, n=60):
    """curva suave (Catmull-Rom) pelos pontos"""
    out = []
    P = [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in range(2)))
    out.append(pts[-1])
    return out


def tube(path, w0, w1, prof=None):
    """polígono de um tubo ao longo do caminho com largura de w0 a w1"""
    L, R = [], []
    n = len(path)
    for i, p in enumerate(path):
        a = path[max(0, i - 1)]
        b = path[min(n - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy) or 1
        nx, ny = -dy / ln, dx / ln
        t = i / (n - 1)
        w = (prof(t) if prof else (w0 + (w1 - w0) * t)) * 0.5
        L.append((p[0] + nx * w, p[1] + ny * w))
        R.append((p[0] - nx * w, p[1] - ny * w))
    return L + R[::-1]


def mask(draw_fn):
    im = Image.new("L", (W, H), 0)
    draw_fn(ImageDraw.Draw(im))
    return im


def arr(im):
    return np.asarray(im, dtype=np.float32) / 255.0


def _box(a, r, ax):
    if r < 1:
        return a
    c = np.cumsum(np.pad(a, [(r + 1, r) if i == ax else (0, 0) for i in range(2)], mode="edge"), axis=ax, dtype=np.float64)
    n = a.shape[ax]
    hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=ax)
    lo = np.take(c, np.arange(0, n), axis=ax)
    return ((hi - lo) / (2 * r + 1)).astype(np.float32)


def blur(a, r):
    """desfoque quase gaussiano (3 caixas) em ponto flutuante, sem degraus"""
    b = max(1, int(round(r * SS * 1.15)))
    for _ in range(3):
        a = _box(_box(a, b, 0), b, 1)
    return a


# ---------------- formas (coordenadas da imagem final 2048 x 576) ----------------
MOUTH = 104
spine = bez([(CX, MOUTH), (CX, 150), (CX + 2, 200), (CX - 2, 250), (CX, 310), (CX + 2, 370), (CX + 10, 420),
             (CX + 45, 478), (CX + 110, 522), (CX + 190, 534), (CX + 245, 505), (CX + 258, 460), (CX + 232, 432)], 24)
NSP = len(spine)


def body_w(t):
    # focinho fino, cabeça, pescoço, peito largo, quadril, cauda afinando
    keys = [(0.0, 26), (0.03, 44), (0.065, 62), (0.095, 74), (0.13, 46), (0.2, 50), (0.29, 86), (0.37, 104),
            (0.45, 94), (0.53, 76), (0.62, 54), (0.75, 30), (0.88, 14), (1.0, 4)]
    for (a, wa), (b, wb) in zip(keys, keys[1:]):
        if a <= t <= b:
            k = (t - a) / (b - a)
            k = k * k * (3 - 2 * k)
            return wa + (wb - wa) * k
    return 4


body_poly = [S(p) for p in tube(spine, 0, 0, body_w)]


def sp_at(t):
    return spine[min(NSP - 1, int(t * (NSP - 1)))]


SH = sp_at(0.35)          # ombros
HP = sp_at(0.55)          # quadril


def wing(side):
    sx = side
    sh = (CX + sx * 34, SH[1] - 6)
    elbow = (CX + sx * 225, 175)
    wrist = (CX + sx * 480, 112)
    tips = [(CX + sx * 1004, 70), (CX + sx * 940, 300), (CX + sx * 775, 458), (CX + sx * 565, 524)]
    root = (CX + sx * 44, HP[1] - 4)
    # membrana: braço na frente, pontas dos dedos e bordas recortadas (côncavas) entre elas
    edge = [sh, (CX + sx * 125, 196), elbow, (CX + sx * 350, 126), wrist, (CX + sx * 770, 76), tips[0]]
    pts = list(edge)
    prev = tips[0]
    for tp in tips[1:] + [root]:
        mid = ((prev[0] + tp[0]) / 2, (prev[1] + tp[1]) / 2)
        # puxa o meio da borda para dentro (em direção ao pulso)
        pull = 0.22 if tp != root else 0.12
        ctrl = (mid[0] + (wrist[0] - mid[0]) * pull, mid[1] + (wrist[1] - mid[1]) * pull)
        for k in range(1, 13):
            t = k / 12
            x = (1 - t) ** 2 * prev[0] + 2 * (1 - t) * t * ctrl[0] + t * t * tp[0]
            y = (1 - t) ** 2 * prev[1] + 2 * (1 - t) * t * ctrl[1] + t * t * tp[1]
            pts.append((x, y))
        prev = tp
    bones = [bez([sh, (CX + sx * 125, 200), elbow], 20), bez([elbow, (CX + sx * 350, 132), wrist], 20)]
    for tp in tips:
        mid = ((wrist[0] + tp[0]) / 2, (wrist[1] + tp[1]) / 2 - 10)
        bones.append(bez([wrist, mid, tp], 24))
    return pts, bones, wrist, tips


wings = [wing(-1), wing(1)]

# patas articuladas (vistas de cima): ombro/quadril -> cotovelo/joelho -> pulso/tornozelo, e a mão/pé
legs = []
for sx in (-1, 1):
    legs.append(bez([(CX + sx * 38, SH[1] + 34), (CX + sx * 90, SH[1] + 50), (CX + sx * 110, SH[1] + 12)], 16))
    legs.append(bez([(CX + sx * 34, HP[1] + 2), (CX + sx * 92, HP[1] - 14), (CX + sx * 112, HP[1] + 38)], 16))

# braço da asa: sai das costas (escápula) por cima do corpo e vai até o cotovelo da asa
arms = []
for w, sx in zip(wings, (-1, 1)):
    el = w[1][1][0]
    arms.append(bez([(CX + sx * 8, SH[1] + 4), (CX + sx * 46, SH[1] - 22), (CX + sx * 120, 214), el], 20))

# chifres
horns = []
for sx in (-1, 1):
    horns.append(bez([(CX + sx * 24, 138), (CX + sx * 44, 158), (CX + sx * 58, 188), (CX + sx * 60, 218)], 14))
    horns.append(bez([(CX + sx * 30, 128), (CX + sx * 58, 140), (CX + sx * 76, 160)], 10))

# ---------------- máscaras ----------------
m_body = arr(mask(lambda d: d.polygon(body_poly, fill=255)))
def _limb_end(l):
    x, y = l[-1]
    return x, y, math.atan2(y - l[-4][1], x - l[-4][0])


def draw_legs(d):
    for l in legs:
        d.polygon([S(p) for p in tube(l, 30, 16)], fill=255)
        x, y, a = _limb_end(l)
        # palma / pé
        px, py = x + math.cos(a) * 6, y + math.sin(a) * 6
        d.ellipse([S((px - 13, py - 13)), S((px + 13, py + 13))], fill=255)
        # dedos abertos
        for da in (-0.75, -0.25, 0.25, 0.75):
            b = a + da
            f0 = (px + math.cos(b) * 8, py + math.sin(b) * 8)
            fm = (px + math.cos(b) * 20 + math.cos(b + 1.57) * da * 3, py + math.sin(b) * 20 + math.sin(b + 1.57) * da * 3)
            f1 = (px + math.cos(b) * 30, py + math.sin(b) * 30)
            d.polygon([S(p) for p in tube(bez([f0, fm, f1], 6), 9, 5)], fill=255)


def draw_claws(d):
    for l in legs:
        x, y, a = _limb_end(l)
        px, py = x + math.cos(a) * 6, y + math.sin(a) * 6
        for da in (-0.75, -0.25, 0.25, 0.75):
            b = a + da
            bx, by = px + math.cos(b) * 28, py + math.sin(b) * 28
            c = b + da * 0.35
            tip = (bx + math.cos(c) * 15, by + math.sin(c) * 15)
            p0 = (bx + math.cos(c + 1.57) * 3.2, by + math.sin(c + 1.57) * 3.2)
            p1 = (bx - math.cos(c + 1.57) * 3.2, by - math.sin(c + 1.57) * 3.2)
            d.polygon([S(p0), S(tip), S(p1)], fill=255)


def draw_arms(d):
    for l in arms:
        d.polygon([S(p) for p in tube(l, 0, 0, lambda t: 34 - 16 * t if t > 0.12 else 22 + 100 * t)], fill=255)
        # músculo do ombro
        x, y = l[5]
        d.ellipse([S((x - 26, y - 18)), S((x + 26, y + 18))], fill=255)


m_arm = arr(mask(draw_arms))
m_legs = arr(mask(draw_legs))
m_claw = arr(mask(draw_claws))
m_horn = arr(mask(lambda d: [d.polygon([S(p) for p in tube(h, 14, 2)], fill=255) for h in horns]))
m_wing = arr(mask(lambda d: [d.polygon([S(p) for p in w[0]], fill=255) for w in wings]))


def draw_bones(d):
    for w in wings:
        for i, b in enumerate(w[1]):
            w0 = 20 if i < 2 else 13
            w1 = 13 if i < 2 else 3
            d.polygon([S(p) for p in tube(b, w0, w1)], fill=255)


m_bone = arr(mask(draw_bones))


# veias: galhos finos saindo dos ossos dos dedos para a borda
def draw_veins(d):
    rng = np.random.default_rng(7)
    for w in wings:
        for b in w[1][2:]:
            for k in range(3, len(b) - 2, 3):
                x, y = b[k]
                ang = math.atan2(b[k + 1][1] - y, b[k + 1][0] - x)
                for sgn in (-1, 1):
                    a = ang + sgn * (0.7 + rng.random() * 0.5)
                    ln = 30 + rng.random() * 55
                    pts = [(x, y)]
                    cx, cy = x, y
                    for j in range(6):
                        a += (rng.random() - 0.5) * 0.5
                        cx += math.cos(a) * ln / 6
                        cy += math.sin(a) * ln / 6
                        pts.append((cx, cy))
                    d.line([S(p) for p in pts], fill=200, width=int(1.6 * SS))


m_vein = arr(mask(draw_veins)) * m_wing

# espinhos das costas (fileira no meio, do pescoço até a cauda)
def draw_spikes(d):
    for i in range(int(NSP * 0.1), NSP - 6, 4):
        t = i / (NSP - 1)
        x, y = spine[i]
        a = spine[i + 1]
        ang = math.atan2(a[1] - y, a[0] - x)
        ln = 9 + 9 * math.sin(min(1.0, t * 1.6) * math.pi) + 4
        wd = ln * 0.45
        tip = (x - math.cos(ang) * ln, y - math.sin(ang) * ln)
        p0 = (x + math.sin(ang) * wd, y - math.cos(ang) * wd)
        p1 = (x - math.sin(ang) * wd, y + math.cos(ang) * wd)
        d.polygon([S(p0), S(tip), S(p1)], fill=255)


m_spk = arr(mask(draw_spikes))

solid = np.clip(m_body + m_legs + m_horn + m_arm, 0, 1)
solid = np.clip(solid + m_claw, 0, 1)
allm = np.clip(solid + m_wing + m_bone, 0, 1)

# ---------------- relevo ----------------
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
# escamas: fileiras de "telhas" redondas (mais altas no meio de cada uma)
sc = 9.0 * SS
R = 0.78 * sc
scale = np.zeros((H, W), np.float32)
tint = np.zeros((H, W), np.float32)
ry = np.floor(yy / sc)
for kk in (2, 1, 0, -1):
    r = ry + kk
    off = (r % 2) * 0.5 * sc
    col = np.round((xx - off) / sc)
    cxs = col * sc + off
    d = np.sqrt((xx - cxs) ** 2 + ((yy - r * sc) * 1.15) ** 2)
    inside = d < R
    # telha: mais alta perto da ponta (embaixo), borda escura
    hgt = np.clip(1 - d / R, 0, 1) ** 0.6 * (0.6 + 0.4 * np.clip((yy - r * sc) / R + 0.5, 0, 1))
    scale = np.where(inside, hgt, scale)
    hs = np.sin(r * 12.9898 + col * 78.233) * 43758.5453
    tint = np.where(inside, hs - np.floor(hs), tint)
h_body = (blur(solid, 3) * 0.25 + blur(solid, 8) * 0.35 + blur(solid, 18) * 0.4) * solid
h_body = h_body / max(1e-3, h_body.max())
h_body = np.sqrt(np.clip(h_body, 0, 1))
h_bone = (blur(m_bone, 1.5) * 0.5 + blur(m_bone, 4) * 0.5) * m_bone
membrane_sag = 1.0 - blur(m_bone, 26) * 2.2
h_wing = m_wing * (0.12 + 0.08 * blur(m_wing, 10) - 0.06 * np.clip(membrane_sag, 0, 1))
Hh = np.maximum(h_body * 1.0 + scale * 0.06 * solid, h_wing + h_bone * 0.45 + m_vein * 0.025)
Hh = Hh + m_spk * 0.25 + blur(m_spk, 1) * 0.15
limbs = np.clip(m_arm + m_legs, 0, 1)
Hh = Hh + (blur(m_arm, 5) * m_arm) * 0.35 + (blur(m_legs, 3) * m_legs) * 0.2

gy, gx = np.gradient(blur(Hh, 0.6))
k = 70.0
nx, ny, nz = -gx * k, -gy * k, np.ones_like(gx)
nl = np.sqrt(nx * nx + ny * ny + nz * nz)
nx, ny, nz = nx / nl, ny / nl, nz / nl
L = np.array([-0.45, -0.6, 0.66])
L = L / np.linalg.norm(L)
diff = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
Hv = L + np.array([0, 0, 1.0])
Hv = Hv / np.linalg.norm(Hv)
spec = np.clip(nx * Hv[0] + ny * Hv[1] + nz * Hv[2], 0, 1) ** 28

# ---------------- cores ----------------
def C(r, g, b):
    return np.array([r, g, b], np.float32) / 255.0


gold_dk, gold, gold_hi = C(92, 52, 12), C(200, 142, 40), C(255, 222, 130)
# dourado: escuro nos vãos das escamas, claro no meio delas, mais escuro nas bordas do corpo
g = np.clip(0.25 + 0.75 * scale + (tint - 0.5) * 0.35, 0, 1)[..., None]
edge_dark = np.clip(h_body * 1.6, 0, 1)[..., None]
col_body = (gold_dk * (1 - g) + gold * g) * (0.55 + 0.45 * edge_dark)
# faixa mais escura e avermelhada no meio das costas
mid = blur(arr(mask(lambda d: d.line([S(p) for p in spine], fill=255, width=int(16 * SS)))), 5)
col_body = col_body * (1 - 0.45 * mid[..., None]) + C(70, 30, 10) * 0.45 * mid[..., None]
# membranas: vermelho escuro perto dos ossos, mais claro e "transparente" no meio dos painéis
near_bone = np.clip(blur(m_bone, 22) * 2.0, 0, 1)[..., None]
wn = arr(Image.effect_noise((W // 48, H // 48), 40).resize((W, H), Image.BICUBIC))
inner = np.clip(blur(m_wing, 30) * 1.3, 0, 1)[..., None]
col_wing = C(70, 8, 10) * (1 - inner) + C(160, 30, 20) * inner
col_wing = col_wing * (0.93 + 0.14 * wn[..., None])
col_wing = col_wing * (1 - near_bone * 0.6) + C(50, 6, 8) * near_bone * 0.6
col_wing = col_wing * (1 - 0.55 * m_vein[..., None]) + C(40, 4, 6) * 0.55 * m_vein[..., None]
col_bone = C(170, 112, 34)
col_spk = C(70, 22, 10)
col_horn = C(230, 214, 176)

base = np.zeros((H, W, 3), np.float32)
base = np.where(m_wing[..., None] > 0.5, col_wing, base)
bm = np.clip(h_bone * 3, 0, 1)[..., None]
base = base * (1 - bm) + col_bone * bm
base = np.where(solid[..., None] > 0.5, col_body, base)
tipk = np.clip(1 - blur(m_body, 10) * 3, 0, 1)[..., None]
base = np.where(m_horn[..., None] > 0.5, (col_horn * (1 - tipk) + C(40, 30, 24) * tipk), base)
base = base * (1 - m_claw[..., None]) + C(38, 28, 22) * m_claw[..., None]
base = base * (1 - m_spk[..., None]) + col_spk * m_spk[..., None]

metal = np.clip(solid + bm[..., 0] * 0.7, 0, 1)
lit = base * (0.32 + 0.9 * diff[..., None]) + (spec * (0.55 * metal + 0.12))[..., None] * C(255, 236, 170)
# olhos vermelhos brilhando e narinas
eyes = mask(lambda d: [d.ellipse([S((CX + sx * 21 - 6, 126))[0], S((0, 126))[1], S((CX + sx * 21 + 6, 0))[0], S((0, 132))[1]], fill=255) for sx in (-1, 1)])
e = blur(arr(eyes), 0.6)
lit = lit * (1 - e[..., None]) + C(255, 170, 30) * e[..., None] + blur(arr(eyes), 3)[..., None] * C(255, 120, 20) * 0.5
slit = arr(mask(lambda d: [d.line([S((CX + sx * 21, 126)), S((CX + sx * 21, 132))], fill=255, width=SS * 2) for sx in (-1, 1)]))
lit = lit * (1 - 0.85 * slit[..., None])
nost = arr(mask(lambda d: [d.ellipse([S((CX + sx * 7 - 3, 108))[0], S((0, 108))[1], S((CX + sx * 7 + 3, 0))[0], S((0, 116))[1]], fill=255) for sx in (-1, 1)]))
lit = lit * (1 - 0.8 * nost[..., None])
# contorno escuro fino
outline = np.clip(blur(allm, 1.2) - allm * 0.0, 0, 1) * (1 - allm)
# sombra de contato onde o braço da asa e as patas passam por cima do corpo
occ = blur(limbs, 4) * (1 - limbs) * solid
lit = lit * (1 - 0.7 * occ[..., None])
lit = np.clip(lit, 0, 1)

# ---------------- fundo ----------------
u = xx / (W - 1)
v = yy / (H - 1)
edge = np.clip(np.abs(u - 0.5) * 2.0 - 0.45, 0, None) / 0.55
trail = np.clip(v - 0.55, 0, None) / 0.45
kbg = np.clip(edge * edge * 0.9 + trail * trail * 0.55, 0, 1)[..., None]
bg = C(14, 10, 12) * (1 - kbg) + C(120, 14, 16) * kbg
seam = np.zeros((H, W), np.float32)
for i in range(1, 24):
    x = int(W * i / 24)
    seam[:, max(0, x - 2):x + 2] = 1
bg = bg * (1 - 0.6 * seam[..., None])
bg[: 10 * SS] = C(150, 18, 18)
noise = arr(Image.effect_noise((W // 4, H // 4), 30).resize((W, H), Image.BILINEAR))
bg = bg * (0.92 + 0.16 * noise[..., None])
# sombra do dragão no tecido (deslocada para baixo e para a direita)
shadow = blur(np.roll(np.roll(allm, 14 * SS, axis=0), 10 * SS, axis=1), 9)
bg = bg * (1 - 0.65 * shadow[..., None])
# brilho quente em volta (o dragão "acende" o tecido)
glow = blur(allm, 28) * 0.35
bg = bg + glow[..., None] * C(255, 110, 30) * 0.5
bg = bg * (1 - 0.85 * outline[..., None])

out = bg * (1 - allm[..., None]) + lit * allm[..., None]
# fogo saindo da boca para a frente (cone que abre até o bordo de ataque), turbulento
fy0 = MOUTH * SS
tt = np.clip((fy0 - yy) / fy0, 0, 1)
n1 = arr(Image.effect_noise((W // 24, H // 24), 60).resize((W, H), Image.BICUBIC))
n2 = arr(Image.effect_noise((W // 8, H // 8), 60).resize((W, H), Image.BICUBIC))
wob = (n1 - 0.5) * 60 * SS * tt + (n2 - 0.5) * 18 * SS * tt
half = (10 + 230 * tt ** 1.3) * SS
dx = np.abs(xx - CX * SS + wob)
fire = np.clip(1 - dx / half, 0, 1) * (yy < fy0) * (0.55 + 0.6 * n2) * (1 - 0.35 * tt)
fire = blur(np.clip(fire * 1.6, 0, 1), 3)
core = np.clip(fire * 1.8 - 0.8, 0, 1)
fcol = C(190, 30, 8) * (1 - fire[..., None]) + C(255, 140, 20) * fire[..., None]
fcol = fcol * (1 - core[..., None]) + C(255, 245, 190) * core[..., None]
fa = np.clip(fire * 1.4, 0, 1)[..., None]
out = out * (1 - fa) + fcol * fa + blur(fire, 20)[..., None] * C(255, 90, 10) * 0.35
img = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
img = img.resize((W0, H0), Image.LANCZOS)
img.save(OUT)
print("ok", OUT, img.size)
