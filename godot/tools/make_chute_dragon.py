"""Ferramenta (roda no computador, não vai no jogo): arte da skin de paraquedas "Fúria do Dragão".
Velame visto de cima, esticado: x = envergadura (ponta esquerda -> direita), y = corda (bordo de ataque em
cima). Fundo preto que vai para vermelho escuro nas pontas e no bordo de fuga, costuras das células, e um
dragão dourado comprido (corpo em onda pela asa inteira, escamas, espinhos vermelhos, quatro patas com
garras, chifres, bigodes) cuspindo fogo para a ponta direita.
Gera assets/vehicles/skins/chute_dragao.png (2048 x 576).
uso: python3 tools/make_chute_dragon.py
"""
import math
from PIL import Image, ImageDraw, ImageFilter, ImageChops

SS = 2
W, H = 2048 * SS, 576 * SS
OUT = "assets/vehicles/skins/chute_dragao.png"

GOLD = (236, 178, 52)
GOLD_HI = (255, 226, 120)
GOLD_DK = (150, 92, 18)
OUTL = (28, 12, 6)
RED = (196, 28, 22)
RED_DK = (110, 10, 12)


def lerp(a, b, t):
    return a + (b - a) * t


def lerpc(a, b, t):
    return tuple(int(lerp(a[i], b[i], t)) for i in range(3))


# ---------------- fundo ----------------
bg = Image.new("RGB", (W, H))
px = bg.load()
for y in range(H):
    for x in range(0, W):
        u = x / (W - 1)
        v = y / (H - 1)
        edge = max(0.0, abs(u - 0.5) * 2.0 - 0.45) / 0.55       # pontas da asa
        trail = max(0.0, v - 0.55) / 0.45                         # bordo de fuga
        k = min(1.0, edge * edge * 0.9 + trail * trail * 0.55)
        c = lerpc((14, 10, 12), (120, 14, 16), k)
        px[x, y] = c
d = ImageDraw.Draw(bg)
# costuras das células (linhas finas ao longo da corda) e faixa no bordo de ataque
for i in range(1, 24):
    x = int(W * i / 24)
    d.line([(x, 0), (x, H)], fill=(0, 0, 0), width=3 * SS)
d.rectangle([0, 0, W, 10 * SS], fill=(150, 18, 18))
d.rectangle([0, H - 8 * SS, W, H], fill=(60, 6, 8))

# ---------------- dragão ----------------
# espinha: da cauda (esquerda) até a nuca (direita), em onda
def spine(t):
    x = lerp(0.07, 0.68, t) * W
    y = H * (0.52 + 0.24 * math.sin(t * math.pi * 2.6 + 0.6) * (0.55 + 0.45 * t))
    return x, y


N = 400
pts = [spine(i / (N - 1)) for i in range(N)]


def normal(i):
    a = pts[max(0, i - 1)]
    b = pts[min(N - 1, i + 1)]
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dy) or 1.0
    return -dy / ln, dx / ln, dx / ln, dy / ln


def thick(t):
    return SS * lerp(6.0, 46.0, min(1.0, t * 1.25) ** 0.8)


lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ld = ImageDraw.Draw(lay)

# chamas que saem da boca (desenhadas antes da cabeça)
hx, hy = pts[-1]


def flame(ox, oy, ang, ln, wd, cols):
    for k, c in enumerate(cols):
        s = 1.0 - k * 0.24
        poly = []
        for j in range(25):
            t = j / 24
            r = wd * s * math.sin(math.pi * min(1.0, t * 1.15)) * (1.0 - t * 0.6)
            wob = math.sin(t * 9 + k) * wd * 0.18 * t
            ax = ox + math.cos(ang) * ln * s * t
            ay = oy + math.sin(ang) * ln * s * t
            poly.append((ax - math.sin(ang) * (r + wob), ay + math.cos(ang) * (r + wob)))
        for j in range(24, -1, -1):
            t = j / 24
            r = wd * s * math.sin(math.pi * min(1.0, t * 1.15)) * (1.0 - t * 0.6)
            wob = math.sin(t * 7 + k * 2) * wd * 0.18 * t
            ax = ox + math.cos(ang) * ln * s * t
            ay = oy + math.sin(ang) * ln * s * t
            poly.append((ax + math.sin(ang) * (r - wob), ay - math.cos(ang) * (r - wob)))
        ld.polygon(poly, fill=c)


mouth = (hx + 120 * SS * 1.6, hy + 18 * SS * 1.6)
for a, ln, wd in [(-0.18, 330, 70), (0.12, 380, 80), (0.32, 300, 60), (-0.4, 240, 46)]:
    flame(mouth[0], mouth[1], a, ln * SS, wd * SS, [(200, 40, 10, 235), (245, 110, 20, 240), (255, 190, 50, 245), (255, 245, 190, 250)])

# espinhos vermelhos nas costas (lado de cima do corpo)
for i in range(12, N - 10, 9):
    t = i / (N - 1)
    nx, ny, tx, ty = normal(i)
    if ny > 0:
        nx, ny = -nx, -ny
    x, y = pts[i]
    r = thick(t)
    hgt = r * 0.9 + 6 * SS
    base = r * 0.45
    p0 = (x + nx * r * 0.8 - tx * base, y + ny * r * 0.8 - ty * base)
    p1 = (x + nx * r * 0.8 + tx * base, y + ny * r * 0.8 + ty * base)
    tip = (x + nx * (r + hgt) - tx * base * 1.2, y + ny * (r + hgt) - ty * base * 1.2)
    ld.polygon([p0, tip, p1], fill=OUTL)
    sh = 0.72
    ld.polygon([(lerp(p0[0], tip[0], 0.1), lerp(p0[1], tip[1], 0.1) + 2), (lerp(p0[0], tip[0], sh) + 0, lerp(p0[1], tip[1], sh)),
                (lerp(p1[0], tip[0], 0.2), lerp(p1[1], tip[1], 0.2))], fill=RED)


# patas com garras (duas da frente e duas de trás)
def leg(i, side, reach):
    t = i / (N - 1)
    nx, ny, tx, ty = normal(i)
    if ny * side < 0:
        nx, ny = -nx, -ny
    x, y = pts[i]
    r = thick(t)
    kx, ky = x + nx * (r + reach * 0.55) + tx * reach * 0.25, y + ny * (r + reach * 0.55) + ty * reach * 0.25
    fx, fy = kx + nx * reach * 0.45 + tx * reach * 0.5, ky + ny * reach * 0.45 + ty * reach * 0.5
    w = r * 0.55
    for (a, b, ww) in [((x, y), (kx, ky), w), ((kx, ky), (fx, fy), w * 0.75)]:
        ld.line([a, b], fill=OUTL, width=int(ww * 2 + 6 * SS))
        ld.line([a, b], fill=GOLD, width=int(ww * 2))
        ld.ellipse([b[0] - ww, b[1] - ww, b[0] + ww, b[1] + ww], fill=GOLD, outline=OUTL, width=3 * SS)
    # garras
    for g in (-0.6, 0.0, 0.6):
        ang = math.atan2(fy - ky, fx - kx) + g
        cx, cy = fx + math.cos(ang) * w * 1.6, fy + math.sin(ang) * w * 1.6
        ld.line([(fx, fy), (cx, cy)], fill=OUTL, width=int(w * 0.7 + 4 * SS))
        ld.polygon([(cx - math.sin(ang) * w * 0.3, cy + math.cos(ang) * w * 0.3),
                    (cx + math.cos(ang + 0.5) * w * 0.9, cy + math.sin(ang + 0.5) * w * 0.9),
                    (cx + math.sin(ang) * w * 0.3, cy - math.cos(ang) * w * 0.3)], fill=(245, 240, 225))


for (i, s, rc) in [(int(N * 0.83), 1, 46), (int(N * 0.74), -1, 46), (int(N * 0.42), 1, 38), (int(N * 0.34), -1, 36)]:
    leg(i, s, rc * SS)

# corpo: contorno escuro, dourado, faixa da barriga clara e escamas
for i in range(N):
    t = i / (N - 1)
    x, y = pts[i]
    r = thick(t) + 4 * SS
    ld.ellipse([x - r, y - r, x + r, y + r], fill=OUTL)
for i in range(N):
    t = i / (N - 1)
    x, y = pts[i]
    r = thick(t)
    ld.ellipse([x - r, y - r, x + r, y + r], fill=GOLD_DK)
for i in range(N):
    t = i / (N - 1)
    x, y = pts[i]
    nx, ny, tx, ty = normal(i)
    if ny > 0:
        nx, ny = -nx, -ny
    r = thick(t) * 0.78
    ox, oy = x + nx * thick(t) * 0.18, y + ny * thick(t) * 0.18
    ld.ellipse([ox - r, oy - r, ox + r, oy + r], fill=GOLD)
# barriga (lado de baixo): placas claras
for i in range(10, N, 6):
    t = i / (N - 1)
    x, y = pts[i]
    nx, ny, tx, ty = normal(i)
    if ny < 0:
        nx, ny = -nx, -ny
    r = thick(t)
    cx, cy = x + nx * r * 0.55, y + ny * r * 0.55
    a = r * 0.42
    ld.ellipse([cx - a, cy - a * 0.7, cx + a, cy + a * 0.7], fill=(250, 214, 140), outline=GOLD_DK, width=2 * SS)
# escamas: arcos em fileiras ao longo do corpo
for i in range(6, N - 4, 5):
    t = i / (N - 1)
    x, y = pts[i]
    nx, ny, tx, ty = normal(i)
    r = thick(t)
    for row in (-0.45, 0.0, 0.42):
        cx, cy = x + nx * r * row, y + ny * r * row
        s = r * 0.32
        ang = math.degrees(math.atan2(ty, tx))
        ld.arc([cx - s, cy - s, cx + s, cy + s], ang + 90, ang + 270, fill=GOLD_DK, width=max(2, int(SS * 2.2)))
        ld.arc([cx - s + SS, cy - s + SS, cx + s - SS, cy + s - SS], ang + 120, ang + 200, fill=GOLD_HI, width=SS)

# ponta da cauda: tufo de fogo
tx0, ty0 = pts[0]
flame(tx0 + 4 * SS, ty0, math.pi + 0.35, 110 * SS, 30 * SS, [(170, 20, 10, 255), (230, 80, 20, 255), (255, 170, 50, 255)])
flame(tx0 + 4 * SS, ty0, math.pi - 0.45, 90 * SS, 24 * SS, [(170, 20, 10, 255), (230, 80, 20, 255), (255, 170, 50, 255)])

# ---------------- cabeça (de perfil, olhando para a direita) ----------------
HS = 1.6                 # tamanho da cabeça


def P(x, y):
    return (hx + x * SS * HS, hy + y * SS * HS)


# chifres para trás
for (a, b, c) in [((-10, -36), (-120, -96), (-30, -22)), ((-2, -30), (-90, -112), (-18, -16))]:
    ld.polygon([P(*a), P(*b), P(*c)], fill=OUTL)
    ld.polygon([P(a[0] - 2, a[1] + 3), P(b[0] + 8, b[1] + 6), P(c[0] - 2, c[1] - 2)], fill=(235, 225, 200))
# juba vermelha atrás da cabeça
for k in range(9):
    ang = math.pi * (0.5 + k * 0.125)
    ld.polygon([P(-30, 0), P(-30 + math.cos(ang) * 120, math.sin(ang) * 95 - 8), P(-10 + math.cos(ang + 0.3) * 40, math.sin(ang + 0.3) * 40)],
               fill=RED if k % 2 else RED_DK, outline=OUTL)
# crânio + focinho + mandíbula de cima
head = [P(-40, -34), P(0, -46), P(48, -40), P(98, -26), P(132, -14), P(138, 2), P(120, 8), P(70, 8), P(30, 18), P(-30, 30), P(-48, 6)]
ld.polygon(head, fill=GOLD, outline=OUTL, width=4 * SS)
# mandíbula de baixo (boca aberta)
jaw = [P(-20, 26), P(30, 22), P(76, 30), P(118, 48), P(110, 60), P(60, 52), P(6, 46)]
ld.polygon(jaw, fill=GOLD_DK, outline=OUTL, width=4 * SS)
# boca por dentro e dentes
ld.polygon([P(30, 18), P(120, 8), P(118, 46), P(76, 30), P(30, 22)], fill=(90, 8, 10))
for k in range(6):
    x0 = 44 + k * 14
    ld.polygon([P(x0, 9 - k * 0.6), P(x0 + 6, 22), P(x0 + 11, 8 - k * 0.6)], fill=(250, 248, 236))
    ld.polygon([P(x0 - 4, 30 + k * 2.4), P(x0 + 2, 18 + k * 2.4), P(x0 + 8, 31 + k * 2.4)], fill=(250, 248, 236))
# placas de cima do focinho e narina
ld.line([P(10, -36), P(60, -32), P(112, -18)], fill=GOLD_HI, width=4 * SS)
ld.ellipse([P(118, -16)[0], P(118, -16)[1], P(128, -8)[0], P(128, -8)[1]], fill=OUTL)
# sobrancelha e olho vermelho brilhando
ld.polygon([P(-6, -30), P(40, -42), P(30, -26)], fill=GOLD_DK, outline=OUTL)
ld.ellipse([P(10, -30)[0], P(10, -30)[1], P(32, -18)[0], P(32, -18)[1]], fill=(255, 40, 20), outline=OUTL, width=2 * SS)
ld.ellipse([P(20, -27)[0], P(20, -27)[1], P(25, -21)[0], P(25, -21)[1]], fill=(255, 235, 120))
# bigodes longos ondulando para trás
for side, base in [(-1, (110, -6)), (1, (104, 4))]:
    w_pts = []
    for j in range(40):
        t = j / 39
        w_pts.append(P(base[0] - t * 210, base[1] + side * (14 + t * 40) + math.sin(t * 7) * 18))
    ld.line(w_pts, fill=OUTL, width=7 * SS)
    ld.line(w_pts, fill=GOLD_HI, width=3 * SS)

# brilho em volta do dragão (dourado suave) e composição
alpha = lay.split()[3]
glow = Image.new("RGBA", (W, H), (255, 140, 30, 0))
glow.putalpha(alpha.filter(ImageFilter.GaussianBlur(18 * SS)).point(lambda a: int(a * 0.55)))
out = bg.convert("RGBA")
out = Image.alpha_composite(out, glow)
out = Image.alpha_composite(out, lay)
# textura de tecido bem leve
noise = Image.effect_noise((W // 4, H // 4), 18).resize((W, H)).convert("RGB")
out = ImageChops.multiply(out.convert("RGB"), Image.blend(Image.new("RGB", (W, H), (255, 255, 255)), noise, 0.08))
out = out.resize((W // SS, H // SS), Image.LANCZOS)
out.save(OUT)
print("ok", OUT, out.size)
