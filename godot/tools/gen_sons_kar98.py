"""Sons da recarga da Kar98 (fuzil de ferrolho com carregador de 5), feitos do zero em código.
  kar_abre        dedos na bola de aço, a alavanca levantando (os ressaltos destravam em 0,06 s) e o ferrolho
                  puxado até o fim (bate atrás em 0,25 s); 0,34 s
  kar_bolso       mão abrindo a bolsa de couro do cinto: aba, couro roçando e os carregadores de aço batendo um
                  no outro (0,42 s)
  kar_clip        carregador entrando na guia em cima da caixa: aço raspando e o estalo quando assenta (0,2 s;
                  estalo em 0,09 s)
  kar_cartucho    um cartucho empurrado pelo polegar escorregando para o depósito: latão no aço e o estalo da
                  mola do transportador (0,12 s; estalo em 0,07 s)
  kar_fecha       ferrolho empurrado para a frente (o carregador vazio pula da guia com um tinido em 0,04 s), chega
                  na frente em 0,17 s e a alavanca abaixa até travar em 0,25 s; 0,34 s
  kar_clip_chao   carregador vazio de chapa de aço caindo no chão e quicando (0,35 s)
uso: python3 tools/gen_sons_kar98.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np
from gen_sons_aa12 import t_axis, click, thump, modes, slide, pano, save
from gen_sons_ferrolho import aco, latao

rng = np.random.default_rng(98)


def chapa(D, at, amp, pitch=1.0):
    """chapa fina de aço com mola (o carregador): tinido agudo que soa um pouco"""
    y = click(D, at, 0.001, amp * 0.7, 2000, 13000)
    y += modes(D, at, [2350 * pitch, 3900 * pitch, 5600 * pitch, 7900 * pitch], [0.05, 0.035, 0.022, 0.014],
               [amp * 0.45, amp * 0.32, amp * 0.2, amp * 0.1], 0.03)
    return y


def kar_abre():
    D = 0.34
    y = np.zeros(len(t_axis(D)))
    y += click(D, 0.0, 0.0012, 0.14, 1500, 9000)
    y += slide(D, 0.012, 0.08, 900, 5500, 0.08, grit=0.7)
    y += aco(D, 0.06, 0.5, 205.0, 0.8)
    y += slide(D, 0.09, 0.245, 650, 5200, 0.2, grit=0.8)
    y += aco(D, 0.25, 0.8, 160.0)
    y += click(D, 0.262, 0.0012, 0.14, 2000, 10000)
    save("kar_abre", y, 0.85)


def kar_bolso():
    D = 0.42
    y = np.zeros(len(t_axis(D)))
    # aba de couro abrindo (estalo abafado) e a mão entrando
    y += click(D, 0.02, 0.004, 0.25, 250, 2500)
    y += thump(D, 0.02, 190.0, 0.02, 0.18)
    y += pano(D, 0.03, 0.4, 0.1)
    # carregadores de aço batendo um no outro, abafados pelo couro
    for at, a in [(0.15, 0.3), (0.19, 0.16), (0.3, 0.2)]:
        y += chapa(D, at, a, rng.uniform(0.9, 1.1))
        y += latao(D, at + 0.004, a * 0.4, 1.1)
    y += slide(D, 0.27, 0.38, 600, 3500, 0.05)
    save("kar_bolso", y, 0.55)


def kar_clip():
    D = 0.2
    y = np.zeros(len(t_axis(D)))
    y += slide(D, 0.0, 0.09, 1200, 7000, 0.12, grit=0.5)
    y += aco(D, 0.09, 0.35, 260.0, 0.6)
    y += chapa(D, 0.09, 0.3)
    save("kar_clip", y, 0.75)


def kar_cartucho():
    D = 0.12
    y = np.zeros(len(t_axis(D)))
    # latão escorregando na borda do carregador e no aço da caixa
    y += slide(D, 0.0, 0.07, 1600, 8000, 0.1, grit=0.4)
    # o cartucho passa pelos lábios e a mola do transportador cede: estalo seco
    y += click(D, 0.07, 0.0015, 0.5, 1500, 11000)
    y += modes(D, 0.07, [1900, 3400, 5200], [0.012, 0.008, 0.005], [0.16, 0.1, 0.05], 0.03)
    y += latao(D, 0.072, 0.12, 0.9)
    save("kar_cartucho", y, 0.7)


def kar_fecha():
    D = 0.34
    y = np.zeros(len(t_axis(D)))
    # ferrolho para a frente: o carregador vazio pula da guia
    y += slide(D, 0.0, 0.165, 600, 4800, 0.2, grit=0.9)
    y += chapa(D, 0.04, 0.35, 1.05)
    y += click(D, 0.06, 0.0015, 0.2, 1800, 11000)
    y += aco(D, 0.17, 0.75, 150.0, 1.2)
    # alavanca abaixando até travar
    y += slide(D, 0.18, 0.245, 900, 5000, 0.07, grit=0.6)
    y += aco(D, 0.25, 0.9, 135.0, 1.4)
    y += click(D, 0.262, 0.0012, 0.12, 2200, 10000)
    save("kar_fecha", y, 0.9)


def kar_clip_chao():
    D = 0.35
    y = np.zeros(len(t_axis(D)))
    for at, a, p in [(0.0, 0.6, 1.0), (0.11, 0.3, 1.04), (0.19, 0.16, 0.97), (0.245, 0.08, 1.02)]:
        y += chapa(D, at, a, p)
        y += thump(D, at, 330.0, 0.008, a * 0.3)
    save("kar_clip_chao", y, 0.6)


if __name__ == "__main__":
    kar_abre()
    kar_bolso()
    kar_clip()
    kar_cartucho()
    kar_fecha()
    kar_clip_chao()
