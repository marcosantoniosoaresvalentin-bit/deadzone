"""Grafite das laterais do buggy (skin "Inferno Candy") — roda no computador, não vai no jogo.

Gera res://assets/vehicles/skins/buggy_grafite.png (800 x 260, fundo transparente): DEADZONE pichado
(DEAD branco, ZONE dourado, contorno preto, sombra 3D, escorridos), com nuvem de spray ciano e magenta
atrás e respingos. O jogo projeta essa imagem nas duas laterais da carroceria (scripts/veh_skin.gd).
uso: python3 tools/make_buggy_skin.py
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "vehicles", "skins")
FONT = os.path.join(HERE, "..", "assets", "fonts", "Anton-Regular.ttf")
W, H = 1024, 320
rng = random.Random(41)
WHITE = (248, 248, 244)
GOLD = (255, 200, 40)
BLACK = (10, 10, 12)


def blob(img, x, y, r, col, a):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse((x - r, y - r, x + r * 1.6, y + r), fill=col + (a,))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(r * 0.4)))


def main():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # nuvens de spray atrás do nome
    for x, y, r, c in [(220, 170, 120, (0, 220, 255)), (520, 150, 140, (255, 40, 200)), (820, 170, 120, (0, 220, 255))]:
        blob(img, x, y, r, c, 150)
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(60):
        x, y = rng.uniform(30, W - 30), rng.uniform(25, H - 25)
        r = rng.uniform(2, 6)
        c = rng.choice([(0, 230, 255), (255, 60, 210), WHITE, GOLD])
        d.ellipse((x - r, y - r, x + r, y + r), fill=c + (230,))
    font = ImageFont.truetype(FONT, 190)
    words = [("DEAD", WHITE), ("ZONE", GOLD)]
    boxes = [d.textbbox((0, 0), w, font=font) for w, _ in words]
    total = sum(b[2] - b[0] for b in boxes) + 16
    top = min(b[1] for b in boxes)
    bot = max(b[3] for b in boxes)
    x = (W - total) / 2 - 30
    yb = H / 2 - (top + bot) / 2 - 10
    txt = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    td = ImageDraw.Draw(txt)
    for (word, col), b in zip(words, boxes):
        for k in range(12, 0, -1):
            c = (120, 0, 90, 255) if k > 6 else (255, 40, 200, 255)
            td.text((x + k * 1.4, yb + k * 1.2), word, font=font, fill=c, stroke_width=10, stroke_fill=c if k > 1 else BLACK + (255,))
        td.text((x, yb), word, font=font, fill=col + (255,), stroke_width=10, stroke_fill=BLACK + (255,))
        # brilho na parte de cima das letras
        hl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(hl).text((x, yb), word, font=font, fill=(255, 255, 255, 80))
        m = Image.new("L", (W, H), 0)
        ImageDraw.Draw(m).rectangle((0, yb + top, W, yb + top + (bot - top) * 0.3), fill=255)
        txt.alpha_composite(Image.composite(hl, Image.new("RGBA", (W, H), 0), m))
        x += b[2] - b[0] + 16
    txt = txt.transform(txt.size, Image.AFFINE, (1, 0.24, -0.24 * H * 0.5, 0, 1, 0), resample=Image.BICUBIC)
    img.alpha_composite(txt)
    d = ImageDraw.Draw(img, "RGBA")
    ybot = int(yb + bot) - 4
    for x0, x1, c in [(150, 520, WHITE), (560, 900, GOLD)]:
        for _ in range(8):
            xx = rng.uniform(x0, x1)
            ln = rng.uniform(10, 34)
            w = rng.uniform(3, 6)
            d.rounded_rectangle((xx - w / 2, ybot - 4, xx + w / 2, ybot + ln), radius=w / 2, fill=c + (240,))
            d.ellipse((xx - w * 0.8, ybot + ln - w * 0.6, xx + w * 0.8, ybot + ln + w), fill=c + (240,))
    os.makedirs(OUT, exist_ok=True)
    # recorte justo no nome: a lateral lisa do buggy (abaixo da abertura da porta) é baixa e comprida
    img = img.crop((95, 30, 895, 290))
    img.save(os.path.join(OUT, "buggy_grafite.png"), optimize=True)
    print("ok")


if __name__ == "__main__":
    main()
