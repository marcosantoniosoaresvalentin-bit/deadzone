"""Arte da skin "Soberano do Caos" do helicóptero — roda no computador, não vai no jogo.

Gera em res://assets/vehicles/skins/ (fundo transparente):
  heli_caveira.png  1024 x 1152  caveira de osso com coroa prateada (olhos com brilho vermelho, contorno preto)
  heli_coroa.png     512 x 384   coroa sozinha (leme)
  heli_rajadas.png  2048 x 612   rajadas vermelhas e brancas em ângulo para as laterais (nariz à esquerda:
                                 x = 0 é z +7,2 e x = 2048 é z -7,2; y = 0 é 4,3 m e y = 612 é o chão)
O jogo projeta isso no helicóptero (scripts/veh_skin.gd).
uso: python3 tools/make_heli_skin.py
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "vehicles", "skins")
K = 4  # desenha em 4x e reduz
BONE = (236, 232, 222)
BONE_D = (168, 160, 150)
BONE_DD = (104, 98, 92)
INK = (8, 8, 10)
RED = (225, 18, 28)
RED_D = (120, 6, 12)
SILVER = (226, 228, 234)
SILVER_D = (130, 134, 146)
WHITE = (246, 246, 246)


def bez(p0, p1, p2, p3, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t * t
        d = t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def mirror(pts, cx):
    """lado esquerdo desenhado -> fecha com o espelho do lado direito"""
    return pts + [(2 * cx - x, y) for x, y in reversed(pts)]


def dilate(m, r):
    """engorda a máscara r px (desfoque + corte: rápido mesmo com raio grande)"""
    return m.filter(ImageFilter.GaussianBlur(r * 0.5)).point(lambda v: 255 if v > 24 else 0)


def erode(m, r):
    return m.filter(ImageFilter.GaussianBlur(r * 0.5)).point(lambda v: 255 if v > 231 else 0)


def mask_of(size, polys, grow=0):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    for p in polys:
        d.polygon(p, fill=255)
    if grow > 0:
        m = dilate(m, grow)
    return m


def fill(img, mask, col):
    img.paste(Image.new("RGBA", img.size, col + (255,)), (0, 0), mask)


def shade_v(img, mask, top, bot, y0, y1):
    """degradê vertical dentro da máscara"""
    w, h = img.size
    g = Image.new("RGBA", (1, h))
    for y in range(h):
        t = min(1, max(0, (y - y0) / max(1, y1 - y0)))
        g.putpixel((0, y), tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (255,))
    img.paste(g.resize((w, h)), (0, 0), mask)


def skull_and_crown(S, skull=True):
    """caveira com coroa em S x (S*1.125); coordenadas pensadas em 1000 x 1125. skull=False: só a coroa"""
    W, H = S, int(S * 1.125)
    f = S / 1000.0
    P = lambda x, y: (x * f, y * f)
    cx = 500 * f
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if skull:
        _skull(img, f, P, cx)
    d = ImageDraw.Draw(img)
    # ---------- coroa ----------
    band_top, band_bot = 400, 485
    # pontas: 5 (meio mais alta)
    tips = [(255, 215), (378, 150), (500, 70), (622, 150), (745, 215)]
    valleys = [(316, 330), (440, 300), (560, 300), (684, 330)]
    crown = [P(225, band_bot), P(232, band_top), P(*tips[0])]
    for i in range(4):
        crown += [P(*valleys[i]), P(*tips[i + 1])]
    crown += [P(768, band_top), P(775, band_bot)]
    # base curva acompanhando o crânio
    crown += bez(P(775, band_bot), P(650, band_bot + 40), P(350, band_bot + 40), P(225, band_bot))[1:]
    m_cr = mask_of((W, H), [crown])
    fill(img, dilate(m_cr, 15 * f), INK)
    for x, y in tips:
        r = 34
        d.ellipse(((x - r - 13) * f, (y - r - 13) * f, (x + r + 13) * f, (y + r + 13) * f), fill=INK)
    shade_v(img, m_cr, SILVER, SILVER_D, 120 * f, 520 * f)
    d = ImageDraw.Draw(img)
    # meio de cada ponta mais escuro (facetas)
    for i, (x, y) in enumerate(tips):
        vl = valleys[i - 1] if i > 0 else (232, band_top)
        d.polygon([P(x, y + 20), P(vl[0] + (x - vl[0]) * 0.55, band_top - 10), P(x, band_top - 10)], fill=SILVER_D + (180,))
    # faixa da coroa
    band = [P(232, band_top)] + bez(P(232, band_top), P(350, band_top + 30), P(650, band_top + 30), P(768, band_top))[1:] \
        + [P(775, band_bot)] + bez(P(775, band_bot), P(650, band_bot + 40), P(350, band_bot + 40), P(225, band_bot))[1:]
    d.polygon(band, fill=(196, 200, 210, 255))
    d.line(bez(P(232, band_top), P(350, band_top + 30), P(650, band_top + 30), P(768, band_top)), fill=INK + (255,), width=int(9 * f))
    # bolas das pontas
    for x, y in tips:
        r = 34
        d.ellipse(((x - r) * f, (y - r) * f, (x + r) * f, (y + r) * f), fill=SILVER + (255,))
        d.ellipse(((x - r * 0.45 - 8) * f, (y - r * 0.6) * f, (x - 4) * f, (y - 4) * f), fill=(255, 255, 255, 255))
    # joias na faixa: losango vermelho no meio, redondas nos lados
    gy = (band_top + band_bot) / 2 + 22
    d.polygon([P(500, gy - 40), P(532, gy), P(500, gy + 40), P(468, gy)], fill=INK)
    d.polygon([P(500, gy - 30), P(522, gy), P(500, gy + 30), P(478, gy)], fill=RED + (255,))
    d.polygon([P(500, gy - 30), P(512, gy - 6), P(492, gy - 6)], fill=(255, 140, 140, 255))
    for gx in (330, 415, 585, 670):
        yy = gy - 8 + abs(gx - 500) * -0.02
        d.ellipse(((gx - 20) * f, (yy - 20) * f, (gx + 20) * f, (yy + 20) * f), fill=INK)
        d.ellipse(((gx - 13) * f, (yy - 13) * f, (gx + 13) * f, (yy + 13) * f), fill=RED_D + (255,))
        d.ellipse(((gx - 7) * f, (yy - 9) * f, (gx + 1) * f, (yy - 1) * f), fill=(255, 90, 90, 255))
    return img


def _skull(img, f, P, cx):
    W, H = img.size
    # crânio + maxilar (lado esquerdo, do topo até o meio embaixo dos dentes de cima)
    left = (bez(P(500, 330), P(320, 330), P(192, 430), P(190, 590))
            + bez(P(190, 590), P(188, 650), P(214, 690), P(238, 712))       # têmpora (entra)
            + bez(P(238, 712), P(214, 752), P(208, 800), P(246, 828))        # maçã do rosto (sai)
            + bez(P(246, 828), P(282, 852), P(318, 862), P(338, 880))        # embaixo da maçã
            + bez(P(338, 880), P(344, 905), P(352, 925), P(372, 942))
            + [P(500, 946)])
    cran = mirror(left, cx)
    # mandíbula (separada, com o vão escuro entre as duas)
    jl = (bez(P(500, 1072), P(430, 1070), P(372, 1050), P(340, 1012))
          + bez(P(340, 1012), P(318, 985), P(300, 950), P(292, 905))         # ângulo da mandíbula
          + bez(P(292, 905), P(318, 915), P(350, 950), P(385, 958))
          + [P(500, 962)])
    jaw = mirror(jl, cx)
    m_cr = mask_of((W, H), [cran])
    m_jw = mask_of((W, H), [jaw])
    m_all = ImageChops.lighter(m_cr, m_jw)
    fill(img, dilate(m_all, 16 * f), INK)
    shade_v(img, m_cr, BONE, BONE_D, 380 * f, 960 * f)
    shade_v(img, m_jw, BONE_D, BONE_DD, 900 * f, 1080 * f)
    # volume: bordas mais escuras
    for m in (m_cr, m_jw):
        edge = ImageChops.subtract(m, erode(m, 36 * f)).filter(ImageFilter.GaussianBlur(16 * f))
        img.paste(Image.new("RGBA", (W, H), BONE_DD + (255,)), (0, 0), ImageChops.multiply(edge, m).point(lambda v: int(v * 0.7)))
    hl = Image.new("L", (W, H), 0)
    ImageDraw.Draw(hl).ellipse((350 * f, 370 * f, 650 * f, 530 * f), fill=120)
    img.paste(Image.new("RGBA", (W, H), (255, 255, 252, 255)), (0, 0), ImageChops.multiply(hl.filter(ImageFilter.GaussianBlur(40 * f)), m_cr))
    d = ImageDraw.Draw(img)
    # linha do vão entre maxilar e mandíbula
    d.line(bez(P(300, 905), P(340, 938), P(380, 950), P(500, 952)) + bez(P(500, 952), P(620, 950), P(660, 938), P(700, 905)),
           fill=INK + (255,), width=int(10 * f), joint="curve")
    # órbitas bravas (canto de dentro mais baixo, sobrancelha pesada)
    eye_l = (bez(P(478, 655), P(430, 596), P(320, 576), P(262, 606))
             + bez(P(262, 606), P(246, 680), P(292, 760), P(372, 766))
             + bez(P(372, 766), P(446, 770), P(488, 720), P(478, 655)))
    eye_r = [(2 * cx - x, y) for x, y in eye_l]
    brow = Image.new("L", (W, H), 0)
    bd = ImageDraw.Draw(brow)
    for e in (eye_l, eye_r):
        bd.polygon([(x, y - 34 * f) for x, y in e], fill=170)
        bd.polygon([(x, y + 30 * f) for x, y in e], fill=120)
    img.paste(Image.new("RGBA", (W, H), BONE_DD + (255,)), (0, 0), ImageChops.multiply(brow.filter(ImageFilter.GaussianBlur(12 * f)), m_cr))
    d = ImageDraw.Draw(img)
    for e in (eye_l, eye_r):
        d.polygon(e, fill=INK)
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for ex in (378, 622):
        gd.ellipse((ex * f - 58 * f, 650 * f, ex * f + 58 * f, 738 * f), fill=RED + (255,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(18 * f)))
    d = ImageDraw.Draw(img)
    for ex in (378, 622):
        d.ellipse((ex * f - 22 * f, 680 * f, ex * f + 22 * f, 712 * f), fill=(255, 130, 100, 255))
    # nariz
    nose = (bez(P(500, 772), P(468, 792), P(440, 850), P(450, 878))
            + bez(P(450, 878), P(470, 886), P(488, 878), P(500, 864)))
    d.polygon(mirror(nose, cx), fill=INK)
    # sombra embaixo das maçãs do rosto
    for s in (1, -1):
        pts = bez(P(500 - s * 252, 826), P(500 - s * 215, 868), P(500 - s * 170, 878), P(500 - s * 128, 872))
        d.line(pts, fill=BONE_DD + (255,), width=int(12 * f), joint="curve")
        d.line(bez(P(500 - s * 290, 520), P(500 - s * 300, 600), P(500 - s * 280, 660), P(500 - s * 250, 700)),
               fill=BONE_DD + (200,), width=int(8 * f), joint="curve")
    # dentes de cima (compridos, afinando) e de baixo, com vãos pretos
    d.rounded_rectangle((352 * f, 880 * f, 648 * f, 948 * f), radius=int(10 * f), fill=INK)
    xs = [356, 392, 428, 464, 500, 536, 572, 608, 644]
    for i in range(len(xs) - 1):
        x0, x1 = xs[i] + 3, xs[i + 1] - 3
        mid = (x0 + x1) / 2
        lng = 62 if 2 <= i <= 5 else 54
        d.polygon([P(x0, 884), P(x1, 884), P(x1 - 2, 884 + lng - 10), P(mid, 884 + lng), P(x0 + 2, 884 + lng - 10)], fill=BONE + (255,))
        d.line([P(mid, 892), P(mid, 884 + lng - 16)], fill=(255, 255, 255, 120), width=int(3 * f))
    d.rounded_rectangle((372 * f, 956 * f, 628 * f, 1010 * f), radius=int(10 * f), fill=INK)
    xs2 = [376, 418, 460, 500, 540, 582, 624]
    for i in range(len(xs2) - 1):
        x0, x1 = xs2[i] + 3, xs2[i + 1] - 3
        mid = (x0 + x1) / 2
        d.polygon([P(x0 + 2, 1006), P(x0, 966), P(mid, 958), P(x1, 966), P(x1 - 2, 1006)], fill=BONE_D + (255,))
    # rachadura na testa
    d.line([P(565, 430), P(550, 478), P(578, 508), P(556, 566), P(572, 596)], fill=INK + (255,), width=int(9 * f), joint="curve")
    d.line([P(578, 508), P(616, 528)], fill=INK + (255,), width=int(7 * f))




def crown_only(S):
    full = skull_and_crown(S * 1000 // 680, skull=False)
    f = full.size[0] / 1000.0
    return full.crop((int(160 * f), int(20 * f), int(840 * f), int(530 * f)))


def jag(p0, p1, w, rng, teeth=3):
    """rajada: faixa de p0 a p1 com largura w, ponta afiada e bordas serrilhadas (raio)"""
    (x0, y0), (x1, y1) = p0, p1
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    up, dn = [], []
    n = teeth * 2 + 2
    for i in range(n + 1):
        t = i / n
        ww = w * (0.35 + 0.65 * math.sin(math.pi * min(1, t * 1.25)) ** 0.6) * (1 - t) ** 0.35
        off = (rng.uniform(0.15, 0.45) * w) if i % 2 else 0
        cxp, cyp = x0 + dx * t, y0 + dy * t
        up.append((cxp + nx * (ww * 0.5 + off), cyp + ny * (ww * 0.5 + off)))
        dn.append((cxp - nx * (ww * 0.5 - off * 0.6) + ux * w * 0.3, cyp - ny * (ww * 0.5 - off * 0.6) + uy * w * 0.3))
    return [(x0 - ux * w * 0.4, y0 - uy * w * 0.4)] + up + [(x1 + ux * w * 0.3, y1 + uy * w * 0.3)] + list(reversed(dn))


def rajadas(Wd=2048, Hd=612):
    W, H = Wd * K, Hd * K
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(7)
    pm = Wd / 14.4 * K   # px por metro

    def Z(z, y):
        return ((7.2 - z) * pm, (4.3 - y) * pm)

    # (z0, y0) -> (z1, y1) em metros, largura em metros, cor; varrem para trás e para cima
    red = [
        ((7.0, 0.85), (4.2, 1.55), 0.42),     # nariz, embaixo
        ((6.6, 1.25), (4.9, 1.75), 0.18),
        ((4.4, 0.95), (2.2, 1.55), 0.34),     # embaixo das portas
        ((3.2, 2.95), (1.6, 3.35), 0.22),     # teto da cabine
        ((2.1, 0.95), (-0.4, 1.3), 0.26),
        ((-1.2, 1.15), (-3.6, 2.2), 0.40),    # cone de cauda
        ((-2.0, 2.45), (-4.4, 2.35), 0.20),
        ((-3.9, 1.35), (-5.9, 2.0), 0.28),
        ((-5.2, 3.0), (-7.0, 4.1), 0.30),     # leme
        ((1.8, 3.1), (-0.8, 3.45), 0.20),     # carenagem do motor
    ]
    white = [
        ((5.6, 1.05), (3.8, 1.42), 0.14),
        ((3.0, 1.15), (1.4, 1.42), 0.12),
        ((-1.9, 1.75), (-3.9, 2.6), 0.13),
        ((-4.5, 1.6), (-5.7, 1.95), 0.10),
    ]
    for (a, b, w) in red:
        p = jag(Z(*a), Z(*b), w * 1.35 * pm, rng)
        d.polygon(p, fill=INK + (255,))
    for (a, b, w) in red:
        p = jag(Z(*a), Z(*b), w * 1.35 * pm * 0.86, rng)
        d.polygon(p, fill=RED + (255,))
    for (a, b, w) in white:
        p = jag(Z(*a), Z(*b), w * 1.3 * pm, rng)
        d.polygon(p, fill=WHITE + (255,))
    # respingos (tinta) perto das rajadas
    for _ in range(90):
        z = rng.uniform(-6.5, 6.8)
        y = rng.uniform(0.8, 3.3)
        r = rng.uniform(0.012, 0.035) * pm
        x, yy = Z(z, y)
        d.ellipse((x - r, yy - r, x + r, yy + r), fill=(RED if rng.random() < 0.75 else WHITE) + (230,))
    return img.resize((Wd, Hd), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    sk = skull_and_crown(1024 * K)
    sk.resize((1024, 1152), Image.LANCZOS).save(os.path.join(OUT, "heli_caveira.png"), optimize=True)
    cr = crown_only(512 * K)
    cr.resize((512, 384), Image.LANCZOS).save(os.path.join(OUT, "heli_coroa.png"), optimize=True)
    rajadas().save(os.path.join(OUT, "heli_rajadas.png"), optimize=True)
    print("ok")


if __name__ == "__main__":
    main()
