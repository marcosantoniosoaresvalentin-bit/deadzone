# Texturas da ADRENALINA (caneta autoinjetora, modelo de tools/build_adrenalina.gd), feitas em código: cor e
# aspereza (canal G; R = oclusão = 1, B = metal = 0), 1024 px, no mesmo mapa de UV do modelo:
#   rótulo em cima (v de 0 a 0,8125): u = ao longo da caneta (0 = lado da ponta transparente, 1 = lado da tampa
#   laranja), v = volta (0,40625 = frente, onde fica o desenho principal; 0 e 0,8125 = costas);
#   embaixo, quadradinhos de cor lisa (com um grão bem leve) para as outras peças: plástico preto, cinza da pegada,
#   cinza do colar, laranja da tampa, cartucho, protetor laranja da agulha, mecanismo escuro e branco.
# Desenho próprio no estilo da foto de referência do dono do jogo: rótulo branco com a cruz vermelha, EPINEFRINA,
# Auto-Injetor, 0,3 mg, Uso intramuscular, a seta laranja, a faixa preta com "Uso de emergência", o triângulo de
# aviso, os dois desenhos de como usar (caneta na coxa -> coxa) e a faixa laranja no fim; nas costas, lote, validade,
# avisos e código de barras.
# Letras: Roboto (assets/fonts, licença Apache, já no jogo).
#   python3 tools/make_adrenalina_tex.py [pasta de saída (padrão assets/items)] [prévia.png]
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

N = 1024
LABEL_V = 0.8125                      # o rótulo ocupa v de 0 a 0,8125
SW = 8                                # quadradinhos de cor embaixo (lado a lado)
HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, '..', 'assets', 'fonts', 'Roboto.ttf')
rng = np.random.default_rng(3091)

# medidas da foto de referência (px): o rótulo vai de x 640 a 1797, raio 150,5, meio na linha 354
X0, X1 = 640.0, 1797.0
RP = 150.5
YC = 354.0
CW = int(round(X1 - X0))              # rótulo desenrolado: 1157 x 946 (volta inteira)
CH = int(round(2.0 * math.pi * RP))
SS = 2                                # desenha em dobro e reduz (bordas lisas)

# cores das peças (r, g, b) e aspereza
SWATCH = [
    ((22, 22, 24), 0.55),      # 0 plástico preto (anel com os ressaltos)
    ((58, 60, 64), 0.5),       # 1 cinza escuro (anel de pegada e haste da agulha)
    ((44, 45, 48), 0.45),      # 2 colar e ponta sem a tampa
    ((236, 74, 12), 0.42),     # 3 tampa laranja
    ((178, 192, 206), 0.18),   # 4 cartucho (vidro com o remédio, visto pela janela)
    ((244, 98, 18), 0.38),     # 5 protetor laranja da agulha
    ((14, 15, 18), 0.6),       # 6 mecanismo escuro (dentro da ponta)
    ((232, 232, 228), 0.5),    # 7 branco
]


def font(sz, w='Bold'):
    f = ImageFont.truetype(FONT, int(sz * SS))
    try:
        f.set_variation_by_name(w)
    except Exception:
        pass
    return f


def U(y):
    """linha da foto -> linha do rótulo desenrolado (a frente da caneta é a linha 354 da foto)"""
    s = max(-1.0, min(1.0, (y - YC) / RP))
    return CH * 0.5 + RP * math.asin(s)


def P(x, y):
    return ((x - X0) * SS, U(y) * SS)


def rect(x1, y1, x2, y2):
    a = P(x1, y1)
    b = P(x2, y2)
    return [a[0], a[1], b[0], b[1]]


def text_c(d, cx, y_top, s, f, fill):
    """texto com o meio em cx (foto) e o alto das letras maiúsculas em y_top (linha da foto)"""
    l, t, r, b = d.textbbox((0, 0), s, font=f)
    x = (cx - X0) * SS - (l + r) * 0.5
    y = U(y_top) * SS - t
    d.text((x, y), s, font=f, fill=fill)


def text_l(d, x_left, y_top, s, f, fill):
    l, t, r, b = d.textbbox((0, 0), s, font=f)
    d.text(((x_left - X0) * SS - l, U(y_top) * SS - t), s, font=f, fill=fill)


def text_fit(d, x_left, y_top, x_right, s, f_size, w, fill):
    """texto que cabe entre x_left e x_right (encolhe a letra se precisar)"""
    sz = f_size
    while sz > 8:
        f = font(sz, w)
        l, t, r, b = d.textbbox((0, 0), s, font=f)
        if r - l <= (x_right - x_left) * SS:
            break
        sz -= 1
    text_l(d, x_left, y_top, s, f, fill)


WHITE = (246, 246, 244)
BLACK = (18, 18, 20)
DARK = (34, 34, 36)
RED = (214, 30, 18)
ORANGE = (236, 96, 14)
ORANGE2 = (226, 84, 8)


def chevron_x(Y):
    """onde acaba o branco (a seta aponta para a tampa); Y = linha do rótulo desenrolado"""
    apex = U(302.0)
    up = 0.45 * min(apex - Y, 170.0) if Y < apex else None
    dn = 0.62 * min(Y - apex, 170.0) if Y >= apex else None
    xa = 1398.0
    if Y < apex:
        if apex - Y <= 170.0:
            return xa - up
        # costas: vai de um braço da seta ao outro
        x_up = xa - 0.45 * 170.0
        x_dn = xa - 0.62 * 170.0
        k = (apex - 170.0 - Y) / (apex - 170.0 + (CH - (apex + 170.0)))
        return x_up + (x_dn - x_up) * k
    if Y - apex <= 170.0:
        return xa - dn
    x_up = xa - 0.45 * 170.0
    x_dn = xa - 0.62 * 170.0
    k = (Y - apex - 170.0) / ((CH - (apex + 170.0)) + (apex - 170.0))
    return x_dn + (x_up - x_dn) * k


def label():
    W, H = CW * SS, CH * SS
    im = Image.new('RGB', (W, H), WHITE)
    d = ImageDraw.Draw(im)
    # seta laranja e a parte preta (do fim da seta até a faixa laranja do fim)
    band = 62.0
    pts_w, pts_o = [], []
    for k in range(0, CH + 1, 2):
        xw = chevron_x(float(k))
        pts_w.append(((xw - X0) * SS, k * SS))
        pts_o.append(((xw + band - X0) * SS, k * SS))
    # preto do fim da seta até o fim
    poly_black = pts_o + [((X1 - X0) * SS, CH * SS), ((X1 - X0) * SS, 0)]
    d.polygon(poly_black, fill=BLACK)
    poly_orange = pts_w + pts_o[::-1]
    d.polygon(poly_orange, fill=ORANGE)
    # faixa laranja no fim do rótulo (junto do anel cinza)
    d.rectangle([(1762 - X0) * SS, 0, W, H], fill=ORANGE2)

    # caixa da cruz vermelha (borda arredondada) e a cruz
    d.rounded_rectangle(rect(670, 242, 852, 430), radius=13 * SS, outline=RED, width=int(7.5 * SS))
    cx, cy = 760.0, 337.0
    arm, half = 22.0, 68.0
    d.rectangle(rect(cx - arm, cy - half - 4, cx + arm, cy + half + 4), fill=RED)
    d.rectangle(rect(cx - half, cy - arm, cx + half, cy + arm), fill=RED)

    # textos da frente
    text_fit(d, 878, 254, 1318, 'EPINEFRINA', 62, 'Black', BLACK)
    text_fit(d, 880, 321, 1200, 'Auto-Injetor', 44, 'SemiBold', DARK)
    d.rounded_rectangle(rect(878, 378, 1145, 424), radius=11 * SS, fill=ORANGE)
    text_c(d, 1011.5, 386, '0,3 mg', font(34, 'Bold'), WHITE)
    text_fit(d, 880, 451, 1200, 'Uso intramuscular', 27, 'Medium', DARK)

    # parte preta: "Uso / de emergência" e o triângulo de aviso
    text_c(d, 1582, 258, 'Uso', font(27, 'SemiBold'), WHITE)
    text_c(d, 1589, 290, 'de emergência', font(27, 'SemiBold'), WHITE)
    tri = [P(1692, 214), P(1731, 276), P(1653, 276)]
    d.polygon(tri, outline=WHITE, width=int(5 * SS))
    d.line([P(1692, 230), P(1692, 257)], fill=WHITE, width=int(6 * SS))
    ex, ey = P(1692, 266)
    d.ellipse([ex - 3.5 * SS, ey - 3.5 * SS, ex + 3.5 * SS, ey + 3.5 * SS], fill=WHITE)

    # quadro branco embaixo com os dois desenhos e a seta
    d.rounded_rectangle(rect(1418, 352, 1756, 492), radius=14 * SS, fill=WHITE)
    pic(d, 1428, 360, 1556, 484, 1)
    # seta
    ax, ay = 1584.0, 420.0
    d.rectangle(rect(ax - 16, ay - 4, ax + 2, ay + 4), fill=BLACK)
    d.polygon([P(ax + 2, ay - 11), P(ax + 16, ay), P(ax + 2, ay + 11)], fill=BLACK)
    pic(d, 1612, 360, 1744, 484, 2)

    # costas do rótulo (de onde a foto não mostra): lote, validade, avisos e código de barras
    back(d)
    im = im.resize((N, int(round(N * LABEL_V))), Image.LANCZOS)
    return im


def pic(d, x1, y1, x2, y2, kind):
    """desenho de como usar: 1 = a mão segurando a caneta encostada na coxa; 2 = a coxa com o ponto da injeção"""
    d.rounded_rectangle(rect(x1, y1, x2, y2), radius=9 * SS, outline=BLACK, width=int(3.5 * SS))
    lw = int(3 * SS)

    def L(pts):
        d.line([P(x, y) for x, y in pts], fill=BLACK, width=lw, joint='curve')

    if kind == 1:
        # contorno da coxa
        L([(x1 + 22, y1 + 6), (x1 + 30, y1 + 30), (x1 + 34, y1 + 62), (x1 + 30, y2 - 6)])
        L([(x2 - 20, y1 + 6), (x2 - 14, y1 + 40), (x2 - 18, y2 - 6)])
        # caneta inclinada: corpo preto, ponta da agulha (laranja) encostada na coxa
        a = np.array([x1 + 32.0, y1 + 76.0])
        b = np.array([x1 + 92.0, y1 + 14.0])
        ax_ = (b - a) / np.linalg.norm(b - a)
        nx_ = np.array([ax_[1], -ax_[0]])
        if nx_[0] < 0:
            nx_ = -nx_                       # para o lado de baixo/direita (de onde vem o braço)
        d.line([P(*a), P(*b)], fill=BLACK, width=int(12 * SS))
        tip = a + ax_ * 9.0
        d.line([P(*a), P(*tip)], fill=ORANGE, width=int(12 * SS))
        # punho fechado na caneta: contorno arredondado com os nós dos dedos e o polegar por cima
        c = (a + b) * 0.5 + ax_ * 4.0 + nx_ * 3.0
        poly = []
        for k in range(28):
            t = k / 28.0 * 2.0 * math.pi
            ct, st_ = math.cos(t), math.sin(t)
            e = 2.0 / 3.2
            px = math.copysign(abs(ct) ** e, ct) * 17.0
            py = math.copysign(abs(st_) ** e, st_) * 13.0
            q = c + ax_ * px + nx_ * py
            poly.append(P(q[0], q[1]))
        d.polygon(poly, fill=WHITE, outline=BLACK, width=int(3 * SS))
        for k in (-8.0, 0.0, 8.0):
            p0 = c + ax_ * k + nx_ * 2.0
            p1 = c + ax_ * k + nx_ * 12.0
            d.line([P(*p0), P(*p1)], fill=BLACK, width=int(2.5 * SS))
        th0 = c + ax_ * 14.0 - nx_ * 4.0
        th1 = c + ax_ * 24.0 - nx_ * 9.0
        d.line([P(*th0), P(*th1)], fill=BLACK, width=int(3 * SS))
        # antebraço indo para o canto de baixo
        f0 = c + nx_ * 12.0 - ax_ * 8.0
        f1 = c + nx_ * 12.0 + ax_ * 10.0
        L([(f0[0], f0[1]), (x2 - 30, y2 - 6)])
        L([(f1[0], f1[1]), (x2 - 6, y2 - 22)])
    else:
        # quadril e coxas (vista de frente)
        L([(x1 + 22, y1 + 6), (x1 + 26, y1 + 40), (x1 + 34, y1 + 80), (x1 + 30, y2 - 6)])
        L([(x2 - 22, y1 + 6), (x2 - 18, y1 + 44), (x2 - 24, y2 - 6)])
        L([(x1 + 58, y1 + 56), (x1 + 66, y1 + 74), (x1 + 70, y2 - 8)])
        L([(x1 + 84, y1 + 54), (x1 + 72, y1 + 72)])
        # ponto da injeção (lado de fora da coxa)
        cx, cy = P(x1 + 42, y1 + 72)
        d.ellipse([cx - 4.5 * SS, cy - 4.5 * SS, cx + 4.5 * SS, cy + 4.5 * SS], fill=RED)


def back(d):
    """costas: faixa de textos pequenos, lote/validade e o código de barras (tudo entre as linhas 0 e U(204) e
    entre U(504) e o fim, que a foto não mostra)"""
    top = U(204.0)       # alto da frente
    bot = U(504.0)       # baixo da frente
    # o meio das costas fica em CH (= 0); usa a faixa depois de "bot" (vai até o fim) e antes de "top"
    span0 = bot + 14.0
    f1 = font(22, 'SemiBold')
    f2 = font(19, 'Regular')
    f3 = font(17, 'Medium')
    x = 690.0

    def T(xl, yy, s, f, fill=DARK):
        l, t, r, b = d.textbbox((0, 0), s, font=f)
        d.text(((xl - X0) * SS - l, yy * SS - t), s, font=f, fill=fill)

    y = span0
    T(x, y, 'EPINEFRINA 0,3 mg/0,3 mL', f1, BLACK)
    T(x, y + 32, 'Solução injetável - dose única', f2)
    T(x, y + 58, 'Aplicar na parte de fora da coxa', f2)
    T(x, y + 84, 'Pode ser aplicada por cima da roupa', f2)
    T(x, y + 110, 'Segure por 3 segundos e retire', f2)
    # código de barras e lote (antes de "top", do outro lado das costas)
    y2 = 26.0
    T(x, y2, 'Lote: DZ-2412   Val.: 12/2028', f3)
    T(x, y2 + 26, 'Manter fora do alcance de crianças', f3)
    T(x, y2 + 52, 'Conservar entre 15 °C e 30 °C', f3)
    # código de barras
    bx = 1060.0
    by0, by1 = y2 - 2.0, y2 + 66.0
    r2 = np.random.default_rng(77)
    xx = bx
    while xx < bx + 190.0:
        w = float(r2.choice([1.6, 1.6, 2.4, 3.4]))
        if r2.random() > 0.42:
            d.rectangle([(xx - X0) * SS, by0 * SS, (xx + w - X0) * SS, by1 * SS], fill=BLACK)
        xx += w + float(r2.choice([1.6, 2.4]))
    T(bx + 14, by1 + 6, '7 891234 567893', font(15, 'Medium'))
    # risco laranja fininho separando, nas costas, como nos rótulos de remédio
    d.rectangle([(690 - X0) * SS, (span0 - 8) * SS, (1240 - X0) * SS, (span0 - 5) * SS], fill=ORANGE)


def swatches():
    h = N - int(round(N * LABEL_V))
    im = np.zeros((h, N, 3), dtype=np.float64)
    rough = np.zeros((h, N), dtype=np.float64)
    w = N // SW
    for i, (c, r) in enumerate(SWATCH):
        g = rng.normal(0.0, 1.0, (h, w))
        g = np.array(Image.fromarray(((g * 0.5 + 0.5).clip(0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))) / 255.0 - 0.5
        col = np.array(c, dtype=np.float64)[None, None, :] / 255.0
        im[:, i * w:(i + 1) * w, :] = (col * (1.0 + g[:, :, None] * 0.08)).clip(0, 1)
        rough[:, i * w:(i + 1) * w] = (r + g * 0.06).clip(0, 1)
    return (im * 255).astype(np.uint8), rough


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'assets', 'items')
    lab = label()
    sw, sr = swatches()
    cor = Image.new('RGB', (N, N))
    cor.paste(lab, (0, 0))
    cor.paste(Image.fromarray(sw), (0, lab.size[1]))
    # aspereza: rótulo plastificado (brilha um pouco), partes laranja e preta iguais ao resto
    rough = np.full((N, N), 0.34)
    rough[lab.size[1]:, :] = sr
    orm = np.zeros((N, N, 3), dtype=np.uint8)
    orm[:, :, 0] = 255
    orm[:, :, 1] = (rough * 255).astype(np.uint8)
    orm[:, :, 2] = 0
    cor.save(os.path.join(out, 'adrenalina_cor.png'), optimize=True)
    Image.fromarray(orm).save(os.path.join(out, 'adrenalina_orm.png'), optimize=True)
    if len(sys.argv) > 2:
        cor.save(sys.argv[2])
    print('ok', os.path.join(out, 'adrenalina_cor.png'))


if __name__ == '__main__':
    main()
