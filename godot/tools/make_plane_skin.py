"""Grafite das laterais do avião (skin "Aurora") — roda no computador, não vai no jogo.

Gera res://assets/vehicles/skins/aviao_grafite.png (2048 x 416, fundo transparente), sem nome escrito:
boca de tubarão com dentes e olho no nariz (lado direito da imagem) e três faixas de tinta neon (ciano,
magenta e dourado) que saem da boca e correm até a cauda, com contorno preto, brilho, escorridos, nuvens de
spray, estrelas e respingos. O jogo projeta a imagem nas duas laterais da fuselagem (scripts/veh_skin.gd):
1 m de avião = ~71 px; a imagem cobre z 17,6 (cauda, esquerda) até -11,2 (nariz, direita) e y 6,0 a 0,2 m.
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


def shark(img):
    """boca de tubarão aberta no nariz (direita da imagem) e olho bravo acima"""
    d = ImageDraw.Draw(img, "RGBA")
    xa, ya = px(-6.0, 1.35)          # canto de trás da boca
    xt, yt = px(-10.9, 1.9)          # ponta da frente (de cima)
    xb, yb = px(-10.5, 0.55)         # ponta da frente (de baixo)
    up = [(xa, ya)]
    lo = [(xa, ya)]
    for i in range(1, 21):
        f = i / 20
        up.append((xa + (xt - xa) * f, ya + (yt - ya) * f - math.sin(f * math.pi) * 34))
        lo.append((xa + (xb - xa) * f, ya + (yb - ya) * f + math.sin(f * math.pi) * 52))
    mouth = up + lo[::-1]
    d.polygon([(x + 6, y + 8) for x, y in mouth], fill=(0, 0, 0, 140))
    d.polygon(mouth, fill=BLACK + (255,))
    inner = [(x + (xa - x) * 0.0, y) for x, y in mouth]
    # garganta vermelha escura com degradê para o fundo
    cx = sum(p[0] for p in mouth) / len(mouth)
    cy = sum(p[1] for p in mouth) / len(mouth)
    sh = [(cx + (x - cx) * 0.9, cy + (y - cy) * 0.86) for x, y in mouth]
    d.polygon(sh, fill=(150, 0, 30, 255))
    sh2 = [(cx + (x - cx) * 0.55 + 10, cy + (y - cy) * 0.5) for x, y in mouth]
    d.polygon(sh2, fill=(70, 0, 20, 255))
    # dentes: triângulos brancos nas duas bordas
    for edge, sgn in ((up, 1), (lo, -1)):
        for i in range(2, len(edge) - 1, 2):
            (x0, y0), (x1, y1) = edge[i - 1], edge[i + 1]
            mx, my = (x0 + x1) / 2, (y0 + y1) / 2
            ln = 26 + 10 * math.sin(i / len(edge) * math.pi)
            tri = [(x0, y0 + sgn * 3), (x1, y1 + sgn * 3), (mx + 2, my + sgn * ln)]
            d.polygon(tri, fill=WHITE + (255,), outline=BLACK + (255,), width=3)
    # olho bravo
    ex, ey = px(-8.6, 2.75)
    d.polygon([(ex - 52, ey - 6), (ex + 50, ey - 30), (ex + 58, ey + 18), (ex - 40, ey + 24)], fill=BLACK + (255,))
    d.ellipse((ex - 36, ey - 18, ex + 44, ey + 22), fill=WHITE + (255,), outline=BLACK + (255,), width=5)
    d.ellipse((ex - 4, ey - 12, ex + 26, ey + 18), fill=(255, 120, 0, 255))
    d.ellipse((ex + 4, ey - 4, ex + 18, ey + 10), fill=BLACK + (255,))
    d.ellipse((ex + 12, ey - 8, ex + 18, ey - 2), fill=(255, 255, 255, 255))
    d.polygon([(ex - 56, ey - 22), (ex + 60, ey - 50), (ex + 62, ey - 30), (ex - 50, ey - 8)], fill=BLACK + (255,))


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
    img.save(os.path.join(OUT, "aviao_grafite.png"), optimize=True)
    print("ok")


if __name__ == "__main__":
    main()
