"""Som do manejo do ferrolho da KSVK (fuzil de ferrolho), feito do zero em código.
  ferrolho_manejo   dedos pegando a bola da alavanca, a alavanca levantando (os ressaltos destravam em 0,07 s),
                    o ferrolho puxado até o fim (o estojo vazio bate na janela em 0,245 s e o ferrolho bate atrás em
                    0,26 s), empurrado de volta tirando o cartucho do pente (estalo dos lábios em 0,35 s), chegando
                    na frente em 0,44 s e a alavanca abaixando até travar em 0,52 s (0,62 s no total; começa quando a
                    mão pega a alavanca)
uso: python3 tools/gen_sons_ferrolho.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np
from gen_sons_aa12 import t_axis, click, thump, modes, slide, save


def aco(D, at, amp, f0=170.0, ring=1.0):
    """peça grossa de aço parando de vez: estalo, a batida grave e as ressonâncias curtas"""
    y = click(D, at, 0.002, amp, 600, 12000)
    y += thump(D, at, f0, 0.03, amp * 0.6)
    y += modes(D, at, [560, 1180, 2050, 3300, 4900], [0.03 * ring, 0.02 * ring, 0.013 * ring, 0.009 * ring, 0.006 * ring],
               [amp * 0.22, amp * 0.2, amp * 0.15, amp * 0.1, amp * 0.06], 0.02)
    return y


def latao(D, at, amp, pitch=1.0):
    """estojo de latão batendo: tique curtinho e o tilintar agudo que soa um pouco"""
    y = click(D, at, 0.0009, amp * 0.8, 2500, 14000)
    y += modes(D, at, [3900 * pitch, 6150 * pitch, 8600 * pitch, 11200 * pitch], [0.06, 0.04, 0.025, 0.015],
               [amp * 0.5, amp * 0.34, amp * 0.2, amp * 0.1], 0.03)
    return y


def ferrolho_manejo():
    D = 0.62
    y = np.zeros(len(t_axis(D)))
    # dedos na bola de polímero
    y += click(D, 0.0, 0.0012, 0.12, 1200, 7000)
    # alavanca levantando: o came raspa e os ressaltos destravam
    y += slide(D, 0.015, 0.095, 900, 5500, 0.08, grit=0.7)
    y += aco(D, 0.07, 0.45, 210.0, 0.8)
    # ferrolho puxado para trás (aço no aço, com o estojo vindo junto)
    y += slide(D, 0.10, 0.255, 650, 5200, 0.2, grit=0.8)
    # o estojo vazio sai e bate na borda da janela
    y += latao(D, 0.245, 0.35)
    # ferrolho batendo no fim do curso
    y += aco(D, 0.26, 0.8, 160.0)
    y += click(D, 0.272, 0.0012, 0.15, 2000, 10000)
    # empurrando para a frente: raspa mais pesado (o cartucho saindo do pente)
    y += slide(D, 0.30, 0.435, 600, 4800, 0.22, grit=0.9)
    y += click(D, 0.35, 0.0015, 0.3, 1800, 11000)
    y += modes(D, 0.35, [2900, 4700], [0.012, 0.008], [0.1, 0.06], 0.03)
    # ferrolho chegando na frente (o cartucho entra na câmara)
    y += aco(D, 0.44, 0.75, 150.0, 1.2)
    # alavanca abaixando: o came gira e trava firme
    y += slide(D, 0.45, 0.515, 900, 5000, 0.07, grit=0.6)
    y += aco(D, 0.52, 0.9, 135.0, 1.4)
    y += click(D, 0.533, 0.0012, 0.12, 2200, 10000)
    save("ferrolho_manejo", y, 0.9)


if __name__ == "__main__":
    ferrolho_manejo()
