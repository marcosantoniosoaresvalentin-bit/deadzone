"""Skin GRAFITE do escudo de campo (roda no computador, não vai no jogo).

Gera duas texturas em res://assets/shield/:
  grafite_frente.png  mural de 5 placas (1280 x 512) visto por quem está NA FRENTE do escudo (o inimigo),
                      da esquerda para a direita: DEADZONE pichado (DEAD branco, ZONE vermelho, contorno preto,
                      sombra amarela), coroa, estrelas, respingos, escorridos e faixa de aviso vermelha embaixo
  grafite_costas.png  lado de dentro (onde o jogador se esconde): só pintura (vermelho-escuro com spray), sem desenho
uso: python3 tools/make_shield_skin.py
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "shield")
FONT = os.path.join(HERE, "..", "assets", "fonts", "Anton-Regular.ttf")
PW, H = 256, 512           # uma placa
N = 5
W = PW * N
RED = (214, 28, 32)
RED_D = (120, 10, 16)
YEL = (255, 196, 32)
WHITE = (246, 246, 240)
BLACK = (12, 12, 14)
# janela de tiro da placa do meio (em pixels da textura): x -0,15..0,15 m, y 1,35..1,8 m de 1,9 m
WIN = (PW * 2 + int((0.5 - 0.15 / 0.9) * PW), int((1 - 1.8 / 1.9) * H), PW * 2 + int((0.5 + 0.15 / 0.9) * PW), int((1 - 1.35 / 1.9) * H))

rng = random.Random(23)


def spray(img, x, y, r, col, alpha, n=900):
    """nuvem de spray: pontinhos mais densos no meio"""
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(n):
        a = rng.random() * math.tau
        rr = r * math.sqrt(rng.random()) * (0.4 + 0.6 * rng.random())
        px, py = x + math.cos(a) * rr, y + math.sin(a) * rr
        s = rng.choice([1, 1, 2, 2, 3])
        d.ellipse((px - s, py - s, px + s, py + s), fill=col + (int(alpha * (1 - rr / r) + 10),))


def soft_blob(img, x, y, r, col, alpha):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse((x - r, y - r, x + r, y + r), fill=col + (alpha,))
    layer = layer.filter(ImageFilter.GaussianBlur(r * 0.45))
    img.alpha_composite(layer)


def drips(d, x0, x1, y, col, count, max_len):
    for _ in range(count):
        x = rng.uniform(x0, x1)
        ln = rng.uniform(10, max_len)
        w = rng.uniform(2.5, 6)
        d.rounded_rectangle((x - w / 2, y - 4, x + w / 2, y + ln), radius=w / 2, fill=col)
        d.ellipse((x - w * 0.8, y + ln - w * 0.6, x + w * 0.8, y + ln + w), fill=col)


def splats(d, x0, y0, x1, y1, col, count):
    for _ in range(count):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        r = rng.uniform(2, 7)
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)
        for _ in range(rng.randint(3, 7)):
            a = rng.random() * math.tau
            dd = r + rng.uniform(3, 14)
            s = rng.uniform(1, 2.6)
            d.ellipse((x + math.cos(a) * dd - s, y + math.sin(a) * dd - s, x + math.cos(a) * dd + s, y + math.sin(a) * dd + s), fill=col)


def star(d, cx, cy, r, col, outline=None, ow=0):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    if outline:
        d.polygon(pts, fill=col, outline=outline, width=ow)
    else:
        d.polygon(pts, fill=col)


def crown(d, cx, cy, s, col, out):
    pts = [(-1.0, 0.45), (-1.0, -0.35), (-0.5, 0.05), (0.0, -0.6), (0.5, 0.05), (1.0, -0.35), (1.0, 0.45)]
    P = [(cx + x * s, cy + y * s) for x, y in pts]
    d.polygon(P, fill=col, outline=out, width=max(3, int(s * 0.09)))
    for x, y in [(-1.0, -0.35), (0.0, -0.6), (1.0, -0.35)]:
        r = s * 0.13
        d.ellipse((cx + x * s - r, cy + y * s - r * 1.6, cx + x * s + r, cy + y * s + r * 0.4), fill=col, outline=out, width=max(2, int(s * 0.06)))
    d.rectangle((cx - s, cy + s * 0.5, cx + s, cy + s * 0.68), fill=col, outline=out, width=max(3, int(s * 0.07)))


def base_paint(w, h, c0, c1, seed):
    """pintura de fundo: degradê com manchas de spray e textura de metal pintado"""
    r = random.Random(seed)
    img = Image.new("RGBA", (w, h), c0 + (255,))
    g = Image.linear_gradient("L").resize((w, h))
    top = Image.new("RGBA", (w, h), c1 + (255,))
    img = Image.composite(img, top, g)
    noise = Image.effect_noise((w, h), 22).convert("L")
    img = Image.blend(img, Image.merge("RGBA", (noise, noise, noise, Image.new("L", (w, h), 255))), 0.07)
    return img


def front():
    img = base_paint(W, H, (22, 20, 24), (40, 14, 18), 1)
    # nuvens de cor ao fundo (vermelho, laranja e amarelo do jogo + um roxo escuro)
    for x, y, r, c, a in [(140, 300, 230, RED, 120), (420, 190, 200, (255, 120, 20), 90), (700, 330, 260, RED_D, 150),
                          (980, 200, 220, YEL, 70), (1180, 330, 210, RED, 120), (640, 120, 180, (90, 20, 110), 90)]:
        soft_blob(img, x, y, r, c, a)
    for _ in range(14):
        spray(img, rng.uniform(0, W), rng.uniform(40, H - 80), rng.uniform(40, 90), rng.choice([RED, YEL, WHITE, (255, 120, 20)]), 70, 700)
    d = ImageDraw.Draw(img, "RGBA")
    # marcas e respingos espalhados
    splats(d, 20, 30, W - 20, H - 90, (255, 255, 255, 120), 26)
    splats(d, 20, 30, W - 20, H - 90, RED + (200,), 22)
    splats(d, 20, 30, W - 20, H - 90, YEL + (190,), 16)
    # estrelas e setas de spray
    for x, y, r in [(70, 90, 26), (330, 70, 18), (900, 80, 22), (1210, 110, 28), (1060, 440, 16), (180, 430, 14)]:
        star(d, x, y, r, YEL + (235,), BLACK + (255,), 4)
    # coroa grande pichada em cima do DEAD
    crown(d, 300, 118, 70, YEL + (255,), BLACK + (255,))
    # ---- DEADZONE ----
    font = ImageFont.truetype(FONT, 215)
    words = [("DEAD", WHITE), ("ZONE", RED)]
    sizes = [d.textbbox((0, 0), w, font=font) for w, _ in words]
    gap = 18
    total = sum(b[2] - b[0] for b in sizes) + gap
    x = (W - total) / 2 - 20
    top = min(b[1] for b in sizes)
    bot = max(b[3] for b in sizes)
    ybase = 292 - (top + bot) / 2         # meio das letras a ~0,85 m do chão
    txt = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    td = ImageDraw.Draw(txt)
    for (word, col), b in zip(words, sizes):
        # sombra 3D amarela/laranja, contorno preto grosso, a letra e o brilho
        for k in range(16, 0, -1):
            c = (190, 90, 8, 255) if k > 9 else YEL + (255,)
            td.text((x + k * 1.5, ybase + k * 1.3), word, font=font, fill=c, stroke_width=12, stroke_fill=c if k > 1 else BLACK + (255,))
        td.text((x + 25, ybase + 22), word, font=font, fill=(0, 0, 0, 0), stroke_width=4, stroke_fill=BLACK + (255,))
        td.text((x, ybase), word, font=font, fill=col + (255,), stroke_width=12, stroke_fill=BLACK + (255,))
        hl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(hl).text((x, ybase), word, font=font, fill=(255, 255, 255, 60))
        mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mask).rectangle((0, ybase + top, W, ybase + top + (bot - top) * 0.3), fill=255)
        txt.alpha_composite(Image.composite(hl, Image.new("RGBA", (W, H), 0), mask))
        x += b[2] - b[0] + gap
    # inclina (itálico de pichação) e escorridos de tinta embaixo das letras
    txt = txt.transform(txt.size, Image.AFFINE, (1, 0.22, -0.22 * 330, 0, 1, 0), resample=Image.BICUBIC)
    img.alpha_composite(txt)
    d = ImageDraw.Draw(img, "RGBA")
    yb = int(ybase + bot) - 6
    drips(d, 170, 600, yb, WHITE + (235,), 9, 34)
    drips(d, 700, 1110, yb, RED + (245,), 10, 38)
    # contorno de spray por fora das letras
    # faixa de aviso vermelha e preta embaixo
    for yy in range(H - 46, H - 10):
        for xx in range(0, W):
            band = int(math.floor((xx + (yy - (H - 46)) * 0.6) / 15.0)) % 2
            img.putpixel((xx, yy), (RED if band == 0 else BLACK) + (255,))
    # placas: linha escura e rebites nas beiradas de cada uma
    d = ImageDraw.Draw(img, "RGBA")
    for i in range(N):
        x0 = i * PW
        d.rectangle((x0, 0, x0 + PW - 1, H - 1), outline=(8, 8, 10, 255), width=5)
        for ry in (16, H - 60):
            for rx in range(x0 + 20, x0 + PW - 10, 54):
                d.ellipse((rx - 4, ry - 4, rx + 4, ry + 4), fill=(40, 40, 44, 255))
                d.ellipse((rx - 2, ry - 3, rx + 1, ry), fill=(150, 150, 160, 255))
    # janela de tiro: moldura amarela pintada em volta (o buraco em si é aberto no jogo)
    d.rectangle((WIN[0] - 8, WIN[1] - 8, WIN[2] + 8, WIN[3] + 8), outline=YEL + (255,), width=6)
    return img.convert("RGB")


def back():
    img = base_paint(PW, H, (78, 16, 22), (40, 30, 36), 2)
    for _ in range(5):
        spray(img, rng.uniform(0, PW), rng.uniform(0, H), rng.uniform(50, 90), RED, 45, 500)
    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle((0, 0, PW - 1, H - 1), outline=(8, 8, 10, 255), width=5)
    d.rectangle((6, 6, PW - 7, H - 7), outline=RED + (255,), width=3)
    for ry in (16, H - 60):
        for rx in range(20, PW - 10, 54):
            d.ellipse((rx - 4, ry - 4, rx + 4, ry + 4), fill=(40, 40, 44, 255))
            d.ellipse((rx - 2, ry - 3, rx + 1, ry), fill=(150, 150, 160, 255))
    return img.convert("RGB")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    front().save(os.path.join(OUT, "grafite_frente.png"), optimize=True)
    back().save(os.path.join(OUT, "grafite_costas.png"), optimize=True)
    print("ok")
