"""Grafite das laterais do avião (skin "Aurora") — roda no computador, não vai no jogo.

Gera res://assets/vehicles/skins/aviao_grafite.png (2048 x 416, fundo transparente), sem nome escrito:
boca de tubarão com dentes e olho no nariz (lado direito da imagem) e três faixas de tinta neon (ciano,
magenta e dourado) que saem da boca e correm até a cauda, com contorno preto, brilho, escorridos, nuvens de
spray, estrelas e respingos. O jogo projeta a imagem nas duas laterais da fuselagem (scripts/veh_skin.gd):
1 m de avião = ~71 px; a imagem cobre z 17,6 (cauda, esquerda) até -11,2 (nariz, direita) e y 6,0 a 0,2 m.
Gera também aviao_boca_frente.png (1024 x 606): a boca vista de frente, para fechar o bico (projeção de frente).
uso: python3 tools/make_plane_skin.py
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "vehicles", "skins")
W, H = 2048, 416
Z1, Z0, Y1, Y0 = 17.6, -11.2, 6.0, 0.2
rng = random.Random(77)
BLACK = (10, 10, 14)
WHITE = (250, 250, 248)
CYAN = (0, 225, 255)
MAG = (255, 40, 190)
GOLD = (255, 196, 40)
LIME = (150, 255, 60)


def px(z, y):
    return ((Z1 - z) / (Z1 - Z0) * W, (Y1 - y) / (Y1 - Y0) * H)


def blob(img, x, y, rx, ry, col, a, blur):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse((x - rx, y - ry, x + rx, y + ry), fill=col + (a,))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))


def ribbon_pts(x0, x1, yc, amp, ph, w0, w1, n=120):
    """faixa ondulada: borda de cima e de baixo; fina na cauda (x0) e larga na frente (x1)"""
    top, bot = [], []
    for i in range(n + 1):
        f = i / n
        x = x0 + (x1 - x0) * f
        y = yc + math.sin(f * math.tau * 1.6 + ph) * amp * (0.4 + 0.6 * f)
        w = w0 + (w1 - w0) * (f ** 1.3)
        top.append((x, y - w / 2))
        bot.append((x, y + w / 2))
    return top, bot


def ribbon(img, x0, x1, yc, amp, ph, w0, w1, col, drips_n):
    top, bot = ribbon_pts(x0, x1, yc, amp, ph, w0, w1)
    poly = top + bot[::-1]
    d = ImageDraw.Draw(img, "RGBA")
    # sombra 3D, contorno preto, a tinta e o brilho em cima
    sh = [(x + 7, y + 9) for x, y in poly]
    d.polygon(sh, fill=(0, 0, 0, 150))
    d.polygon(poly, fill=BLACK + (255,))
    inner_t, inner_b = ribbon_pts(x0 + 6, x1 - 4, yc, amp, ph, max(1, w0 - 12), w1 - 12)
    d.polygon(inner_t + inner_b[::-1], fill=col + (255,))
    hl_b = [(x, y + (b[1] - y) * 0.32) for (x, y), b in zip(inner_t, inner_b)]
    light = tuple(min(255, c + 110) for c in col)
    d.polygon(inner_t + hl_b[::-1], fill=light + (170,))
    # pontinhos de brilho
    for i in range(8, len(inner_t) - 4, 17):
        x, y = inner_t[i]
        d.ellipse((x - 3, y + 4, x + 9, y + 9), fill=(255, 255, 255, 200))
    # escorridos saindo da borda de baixo
    for _ in range(drips_n):
        i = rng.randint(len(bot) // 5, len(bot) - 3)
        x, y = bot[i]
        ln = rng.uniform(14, 46)
        w = rng.uniform(5, 9)
        d.rounded_rectangle((x - w / 2 - 3, y - 6, x + w / 2 + 3, y + ln + 3), radius=w / 2 + 3, fill=BLACK + (255,))
        d.rounded_rectangle((x - w / 2, y - 8, x + w / 2, y + ln), radius=w / 2, fill=col + (255,))
        d.ellipse((x - w * 0.9, y + ln - w * 0.7, x + w * 0.9, y + ln + w), fill=col + (255,))


def star(d, cx, cy, r, col, out=BLACK, ow=5):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    d.polygon(pts, fill=col + (255,), outline=out + (255,), width=ow)


def sparkle(d, cx, cy, r, col):
    pts = [(cx, cy - r), (cx + r * 0.22, cy - r * 0.22), (cx + r, cy), (cx + r * 0.22, cy + r * 0.22),
           (cx, cy + r), (cx - r * 0.22, cy + r * 0.22), (cx - r, cy), (cx - r * 0.22, cy - r * 0.22)]
    d.polygon(pts, fill=col + (255,))


def _bez(p0, p1, p2, p3, n):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append((u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
                    u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]))
    return out


def _grow(pts, k):
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    return [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in pts]


def draw_mouth(big, up, lo, S, n_teeth, start, dark_dx):
    """boca entre a borda de cima (up) e a de baixo (lo), as duas na mesma direção: garganta em degradê,
    friso branco e contorno preto, dentes brancos nas duas bordas (do ponto `start` em diante)"""
    d = ImageDraw.Draw(big, "RGBA")
    mouth = up + lo[::-1]
    d.polygon([(x + 10 * S, y + 12 * S) for x, y in mouth], fill=(0, 0, 0, 110))
    d.polygon(_grow(mouth, 1.08), fill=WHITE + (255,))
    d.polygon(_grow(mouth, 1.04), fill=BLACK + (255,))
    throat = Image.new("RGBA", big.size, (185, 16, 38, 255))
    dark = Image.new("RGBA", big.size, (0, 0, 0, 0))
    cx = sum(p[0] for p in mouth) / len(mouth)
    cy = sum(p[1] for p in mouth) / len(mouth)
    ImageDraw.Draw(dark).polygon([(cx + (x - cx) * 0.55 + dark_dx * S, cy + (y - cy) * 0.45) for x, y in mouth], fill=(40, 0, 10, 255))
    throat.alpha_composite(dark.filter(ImageFilter.GaussianBlur(22 * S)))
    mm = Image.new("L", big.size, 0)
    ImageDraw.Draw(mm).polygon(mouth, fill=255)
    big.paste(throat, (0, 0), mm)
    d = ImageDraw.Draw(big, "RGBA")

    def teeth(edge, other, sgn):
        L = [0.0]
        for i in range(1, len(edge)):
            L.append(L[-1] + math.dist(edge[i], edge[i - 1]))
        tot = L[-1]

        def at(f):
            t = f * tot
            j = next(i for i in range(1, len(L)) if L[i] >= t - 1e-6)
            a = (t - L[j - 1]) / max(1e-6, L[j] - L[j - 1])
            return (edge[j - 1][0] + (edge[j][0] - edge[j - 1][0]) * a, edge[j - 1][1] + (edge[j][1] - edge[j - 1][1]) * a), j
        for k in range(n_teeth):
            f0 = start + (1 - start) * k / n_teeth
            f1 = start + (1 - start) * (k + 1) / n_teeth
            (x0, y0), _ = at(f0)
            (x1, y1), j = at(min(f1, 0.9999))
            mx, my = (x0 + x1) / 2, (y0 + y1) / 2
            gap = abs(other[min(j, len(other) - 1)][1] - edge[j][1])
            tip = (mx + (x1 - x0) * 0.12, my + sgn * gap * 0.42)
            d.polygon([(x0, y0), (x1, y1), tip], fill=(236, 232, 220, 255), outline=BLACK + (255,), width=2 * S)
            d.polygon([(mx, my), (x1, y1), tip], fill=(196, 190, 178, 255))
            d.line([(x0, y0), (x1, y1)], fill=BLACK + (255,), width=3 * S)
    teeth(up, lo, 1)
    teeth(lo, up, -1)
    d.line(up, fill=BLACK + (255,), width=7 * S, joint="curve")
    d.line(lo, fill=BLACK + (255,), width=7 * S, joint="curve")


def shark(img):
    """boca de tubarão clássica de avião na lateral: sorriso comprido que afina no canto de trás (antes da
    primeira janelinha da cabine, z -6,2) e abre no nariz (direita da imagem), e o olho amendoado com
    sobrancelha brava entre a boca e o para-brisa (que vai até z -9,0). Desenhado em 4x e reduzido."""
    S = 4
    big = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))

    def P(z, y):
        x, yy = px(z, y)
        return (x * S, yy * S)
    c = P(-6.6, 1.75)
    up = _bez(c, P(-8.0, 1.55), P(-9.8, 1.62), P(-11.2, 1.98), 60)
    lo = _bez(c, P(-7.9, 1.05), P(-9.7, 0.3), P(-11.0, 0.55), 60)
    draw_mouth(big, up, lo, S, 11, 0.10, 60)
    d = ImageDraw.Draw(big, "RGBA")
    ex, ey = P(-7.9, 2.5)
    r = 30 * S
    eye = _bez((ex - r * 1.6, ey + r * 0.15), (ex - r * 0.6, ey - r * 1.0), (ex + r * 0.8, ey - r * 0.9), (ex + r * 1.5, ey - r * 0.1), 30) + \
        _bez((ex + r * 1.5, ey - r * 0.1), (ex + r * 0.8, ey + r * 0.9), (ex - r * 0.6, ey + r * 0.8), (ex - r * 1.6, ey + r * 0.15), 30)
    d.polygon(_grow(eye, 1.22), fill=BLACK + (255,))
    d.polygon(eye, fill=WHITE + (255,))
    d.ellipse((ex - r * 0.75, ey - r * 0.75, ex + r * 0.75, ey + r * 0.75), fill=(255, 200, 20, 255))
    d.ellipse((ex - r * 0.5, ey - r * 0.5, ex + r * 0.5, ey + r * 0.5), fill=(255, 120, 0, 255))
    d.ellipse((ex - r * 0.16, ey - r * 0.62, ex + r * 0.16, ey + r * 0.62), fill=BLACK + (255,))
    d.ellipse((ex + r * 0.18, ey - r * 0.45, ex + r * 0.42, ey - r * 0.2), fill=(255, 255, 255, 230))
    # pálpebra de cima (corta o olho, cara de bravo) e sobrancelha
    lid = [(ex - r * 1.9, ey - r * 0.25), (ex + r * 1.8, ey - r * 0.75), (ex + r * 1.8, ey - r * 1.6), (ex - r * 1.9, ey - r * 1.6)]
    m = Image.new("L", big.size, 0)
    ImageDraw.Draw(m).polygon(lid, fill=255)
    big.paste((0, 0, 0, 0), (0, 0), m)
    d = ImageDraw.Draw(big, "RGBA")
    d.line([(ex - r * 1.9, ey - r * 0.25), (ex + r * 1.8, ey - r * 0.75)], fill=BLACK + (255,), width=6 * S)
    d.polygon([(ex - r * 2.1, ey - r * 0.75), (ex + r * 2.0, ey - r * 1.45), (ex + r * 2.1, ey - r * 1.0), (ex - r * 1.9, ey - r * 0.35)],
              fill=BLACK + (255,))
    img.alpha_composite(big.resize((W, H), Image.LANCZOS))


# frente do bico: a boca continua de um lado ao outro (projeção de frente, x -2,2..2,2 e y 2,8..0,2)
FW, FH = 1024, 606
FX, FY1, FY0 = 2.2, 2.8, 0.2


def front_mouth():
    S = 4
    big = Image.new("RGBA", (FW * S, FH * S), (0, 0, 0, 0))

    def P(x, y):
        return ((FX - x) / (2 * FX) * FW * S, (FY1 - y) / (FY1 - FY0) * FH * S)
    n = 80
    up = [P(-FX + 2 * FX * i / n, 1.86 + 0.1 * (1 - ((-FX + 2 * FX * i / n) / FX) ** 2)) for i in range(n + 1)]
    lo = [P(-FX + 2 * FX * i / n, 0.52 + 0.22 * (1 - ((-FX + 2 * FX * i / n) / FX) ** 2)) for i in range(n + 1)]
    draw_mouth(big, up, lo, S, 12, 0.0, 0)
    out = big.resize((FW, FH), Image.LANCZOS)
    out.save(os.path.join(OUT, "aviao_boca_frente.png"), optimize=True)


def main():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # nuvens de spray atrás das faixas
    for x, y, rx, ry, c in [(300, 220, 220, 120, MAG), (720, 200, 260, 130, CYAN), (1150, 230, 260, 130, (140, 40, 255)),
                            (1550, 210, 220, 130, MAG), (1880, 160, 160, 110, CYAN)]:
        blob(img, x, y, rx, ry, c, 120, 60)
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(140):
        x, y = rng.uniform(40, W - 40), rng.uniform(20, H - 20)
        r = rng.uniform(2, 7)
        d.ellipse((x - r, y - r, x + r, y + r), fill=rng.choice([CYAN, MAG, GOLD, WHITE, LIME]) + (220,))
    # três faixas neon saindo da boca para a cauda
    xm, ym = px(-6.4, 1.6)
    ribbon(img, 120, xm + 10, ym - 95, 40, 0.0, 10, 74, CYAN, 9)
    ribbon(img, 220, xm + 20, ym - 30, 46, 1.9, 10, 66, MAG, 10)
    ribbon(img, 340, xm + 10, ym + 32, 36, 3.6, 8, 52, GOLD, 8)
    d = ImageDraw.Draw(img, "RGBA")
    for x, y, r in [(260, 90, 30), (640, 70, 22), (980, 330, 26), (1320, 80, 30), (1610, 340, 20), (470, 350, 18)]:
        star(d, x, y, r, GOLD if r > 24 else WHITE)
    for x, y, r in [(400, 60, 22), (860, 60, 26), (1180, 360, 22), (1460, 60, 24), (90, 300, 20)]:
        sparkle(d, x, y, r, rng.choice([CYAN, MAG, WHITE]))
    shark(img)
    os.makedirs(OUT, exist_ok=True)
    front_mouth()
    img.save(os.path.join(OUT, "aviao_grafite.png"), optimize=True)
    print("ok")


if __name__ == "__main__":
    main()
