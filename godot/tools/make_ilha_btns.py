"""Botões da ilha (mesmo estilo dos outros botões desenhados: disco preto com aro claro e o desenho branco):
  sentar.png     pessoa sentada num banco (aparece perto de um banco livre)
  levantar.png   pessoa em pé com a seta para cima (sentado: levanta)
  luneta.png     luneta de moedas do mirante, de frente (aparece perto dela: olhar)
  conversar.png  balão de conversa com três pontinhos (Ilha de Passeio: abre o chat)
  enviar.png     aviãozinho de papel (manda a mensagem do chat)
Gera res://assets/icons/btn/*.png (256 x 256). uso: python3 tools/make_ilha_btns.py
"""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "icons", "btn")
S = 1024
INK = (22, 22, 24, 255)
WH = (244, 244, 247, 255)


def base():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((4, 4, S - 4, S - 4), fill=(30, 30, 32, 240))
    d.ellipse((18, 18, S - 18, S - 18), fill=(236, 236, 240, 255))
    d.ellipse((60, 60, S - 60, S - 60), fill=INK)
    return img, d


def seg(d, a, b, w, col=WH):
    """traço grosso com as pontas redondas"""
    d.line([a, b], fill=col, width=int(w))
    r = w / 2
    for p in (a, b):
        d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=col)


def person_sit(d, col, grow):
    g = grow
    d.ellipse((392 - g, 214 - g, 512 + g, 334 + g), fill=col)          # cabeça
    seg(d, (446, 372), (470, 590), 104 + 2 * g, col)                    # tronco
    seg(d, (470, 590), (668, 600), 92 + 2 * g, col)                     # coxa
    seg(d, (668, 600), (684, 790), 78 + 2 * g, col)                     # canela
    seg(d, (684, 800), (752, 800), 54 + 2 * g, col)                     # pé
    seg(d, (468, 420), (586, 556), 58 + 2 * g, col)                     # braço na coxa


def sentar():
    img, d = base()
    # banco: assento, encosto e pés
    d.rounded_rectangle((300, 648, 742, 694), radius=18, fill=WH)
    d.rounded_rectangle((300, 380, 342, 694), radius=18, fill=WH)
    for x in (330, 712):
        seg(d, (x, 690), (x, 828), 40)
    person_sit(d, INK, 26)          # contorno escuro separa a pessoa do banco
    person_sit(d, WH, 0)
    return img


def levantar():
    img, d = base()
    d.ellipse((330, 206, 450, 326), fill=WH)
    seg(d, (390, 380), (390, 590), 116)
    seg(d, (362, 600), (342, 820), 74)
    seg(d, (418, 600), (438, 820), 74)
    seg(d, (334, 400), (300, 580), 56)
    seg(d, (446, 400), (480, 580), 56)
    # seta para cima
    cx, tip = 676, 250
    d.polygon([(cx, tip), (cx - 120, tip + 130), (cx + 120, tip + 130)], fill=WH)
    d.rounded_rectangle((cx - 40, tip + 110, cx + 40, 760), radius=20, fill=WH)
    return img


def luneta():
    img, d = base()
    # corpo com as duas lentes, pescoço e pé
    d.rounded_rectangle((262, 262, 762, 520), radius=90, fill=WH)
    for x in (392, 632):
        d.ellipse((x - 96, 296, x + 96, 488), fill=INK)
        d.ellipse((x - 64, 328, x + 64, 456), fill=WH)
        d.ellipse((x - 40, 352, x + 40, 432), fill=INK)
        d.ellipse((x - 30, 360, x - 6, 384), fill=WH)              # brilho no vidro
    d.rounded_rectangle((470, 510, 554, 790), radius=20, fill=WH)
    d.rounded_rectangle((364, 772, 660, 832), radius=26, fill=WH)
    return img


def conversar():
    img, d = base()
    d.rounded_rectangle((222, 250, 802, 664), radius=150, fill=WH)
    d.polygon([(330, 600), (282, 826), (500, 650)], fill=WH)
    for x in (378, 512, 646):
        d.ellipse((x - 48, 410, x + 48, 506), fill=INK)
    return img


def enviar():
    img, d = base()
    d.polygon([(250, 286), (806, 512), (250, 738), (338, 512)], fill=WH)
    d.polygon([(338, 512), (560, 512), (250, 738)], fill=(200, 200, 206, 255))
    return img


if __name__ == "__main__":
    for name, fn in (("sentar", sentar), ("levantar", levantar), ("luneta", luneta), ("conversar", conversar), ("enviar", enviar)):
        fn().resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, name + ".png"), optimize=True)
    print("ok")
