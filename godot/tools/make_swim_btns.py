"""Botões da natação (SUBIR e DESCER), no estilo do botão do carrinho: disco preto com aro claro e o desenho
branco — onda do mar no meio e a seta (para cima: subir para a superfície; para baixo: mergulhar).
Gera res://assets/icons/btn/subir.png e descer.png (256 x 256). uso: python3 tools/make_swim_btns.py
"""
import math
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "icons", "btn")
S = 1024
INK = (22, 22, 24, 255)
WH = (244, 244, 247, 255)


def wave(d, y, x0, x1, amp, per, w):
    r = w / 2
    for x in range(int(x0), int(x1) + 1):
        yy = y + amp * math.sin((x - x0) / per * math.tau)
        d.ellipse((x - r, yy - r, x + r, yy + r), fill=WH)


def arrow(d, cx, tip, base, up):
    s = 1 if up else -1
    head = 150
    d.polygon([(cx, tip), (cx - head, tip + s * head), (cx + head, tip + s * head)], fill=WH)
    w = 92
    y0, y1 = sorted([tip + s * (head - 10), base])
    d.rounded_rectangle((cx - w / 2, y0, cx + w / 2, y1), radius=20, fill=WH)


def make(up):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((4, 4, S - 4, S - 4), fill=(30, 30, 32, 240))
    d.ellipse((18, 18, S - 18, S - 18), fill=(236, 236, 240, 255))
    d.ellipse((60, 60, S - 60, S - 60), fill=INK)
    cx = S / 2
    if up:
        arrow(d, cx, 175, 520, True)
        wave(d, 640, 250, 774, 26, 175, 46)
        wave(d, 760, 290, 734, 22, 150, 40)
    else:
        wave(d, 290, 250, 774, 26, 175, 46)
        wave(d, 400, 290, 734, 22, 150, 40)
        arrow(d, cx, 850, 500, False)
    return img.resize((256, 256), Image.LANCZOS)


if __name__ == "__main__":
    make(True).save(os.path.join(OUT, "subir.png"), optimize=True)
    make(False).save(os.path.join(OUT, "descer.png"), optimize=True)
    print("ok")
