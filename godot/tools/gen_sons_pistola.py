"""Sons da troca de pente das pistolas e do estojo vazio caindo, feitos do zero em código.
  pistola_solta       polegar no botão do pente: o clique do botão, a trava soltando e o pente de aço escorregando
                      sozinho para fora do punho com os cartuchos mexendo (0,3 s)
  pistola_bolsa       mão no porta-pentes da cintura: náilon roçando e o pente saindo dele (0,4 s)
  pistola_encaixa     pente entrando no punho (raspa) e a palma batendo na base: o estalo da trava (0,4 s; estalo
                      em 0,24 s)
  pistola_manivela    palma pegando o ferrolho travado atrás, puxa um pouco (a trava solta) e solta em 0,12 s: o
                      ferrolho volta com a mola e bate na frente em 0,15 s
  pistola_pente_chao  pente de aço com a base de polímero batendo no chão: metal seco, os cartuchos e um quique
  estojo_chao         estojo de latão vazio batendo no chão: tilintar agudo que soa um pouco e dois quiques menores
uso: python3 tools/gen_sons_pistola.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np
from gen_sons_aa12 import t_axis, band, modes, click, thump, slide, pano, chocalho, bate_plastico, save

def bate_aco(D, at, amp, pitch=1.0, ring=1.0):
    """peça de aço fina (o pente) batendo: estalo claro e as ressonâncias da chapa"""
    y = click(D, at, 0.0016, amp, 900, 12000)
    y += thump(D, at, 360 * pitch, 0.01, amp * 0.35)
    y += modes(D, at, [1250 * pitch, 2180 * pitch, 3420 * pitch, 5100 * pitch, 7300 * pitch],
               [0.03 * ring, 0.022 * ring, 0.016 * ring, 0.011 * ring, 0.007 * ring],
               [amp * 0.22, amp * 0.2, amp * 0.15, amp * 0.1, amp * 0.06], 0.04)
    return y

def latao(D, at, amp, pitch=1.0):
    """estojo de latão batendo: tique curtinho e o tilintar agudo que soa um pouco"""
    y = click(D, at, 0.0009, amp * 0.8, 2500, 14000)
    y += modes(D, at, [3900 * pitch, 6150 * pitch, 8600 * pitch, 11200 * pitch], [0.06, 0.04, 0.025, 0.015],
               [amp * 0.5, amp * 0.34, amp * 0.2, amp * 0.1], 0.03)
    return y

# ---------------- soltar o pente ----------------
def pistola_solta():
    D = 0.3
    y = np.zeros(len(t_axis(D)))
    # botão de polímero afundando contra a mola e a trava de aço saindo do rasgo do pente
    y += click(D, 0.0, 0.0014, 0.32, 1400, 10000)
    y += modes(D, 0.0, [2900, 4700], [0.008, 0.005], [0.08, 0.05], 0.03)
    y += click(D, 0.012, 0.0012, 0.4, 2000, 12000)
    y += modes(D, 0.012, [3300, 5600], [0.01, 0.006], [0.1, 0.05], 0.03)
    # o pente escorregando pelo punho, mais rápido no fim, e os cartuchos mexendo dentro
    y += slide(D, 0.02, 0.19, 900, 6000, 0.12, grit=0.6)
    y += chocalho(D, 0.03, 0.2, 5, 0.06)
    save("pistola_solta", y, 0.7)

# ---------------- porta-pentes ----------------
def pistola_bolsa():
    D = 0.4
    y = np.zeros(len(t_axis(D)))
    y += pano(D, 0.0, 0.36, 0.11)
    # o pente raspando na boca do porta-pentes de náilon e saindo
    y += slide(D, 0.1, 0.26, 500, 3200, 0.07, grit=0.5)
    y += click(D, 0.11, 0.0015, 0.12, 900, 6000)
    y += chocalho(D, 0.12, 0.24, 3, 0.04)
    y += bate_plastico(D, 0.27, 0.08, 1.2)
    save("pistola_bolsa", y, 0.55)

# ---------------- encaixar o pente ----------------
def pistola_encaixa():
    D = 0.4
    y = np.zeros(len(t_axis(D)))
    # o pente entrando no poço do punho (aço raspando no alumínio)
    y += slide(D, 0.04, 0.2, 1000, 6500, 0.1, grit=0.5)
    y += chocalho(D, 0.05, 0.19, 3, 0.04)
    # a palma bate na base (polímero e carne, abafado) e a trava estala entrando no rasgo do pente
    at = 0.24
    y += thump(D, at, 190, 0.03, 0.55)
    y += bate_plastico(D, at, 0.4, 1.3)
    y += click(D, at + 0.002, 0.0016, 1.0, 1200, 12500)
    y += modes(D, at + 0.002, [2400, 3900, 6100], [0.016, 0.011, 0.007], [0.16, 0.11, 0.06], 0.02)
    y += chocalho(D, at + 0.004, at + 0.04, 3, 0.05)
    save("pistola_encaixa", y, 0.9)

# ---------------- ferrolho ----------------
def pistola_manivela():
    D = 0.42
    y = np.zeros(len(t_axis(D)))
    # a palma pegando o ferrolho (pele no aço frisado) e puxando contra a mola: a trava do ferrolho solta
    y += click(D, 0.02, 0.0016, 0.1, 600, 5000)
    y += slide(D, 0.03, 0.115, 1200, 7000, 0.08, grit=0.8)
    y += click(D, 0.1, 0.0012, 0.22, 2200, 12000)
    y += modes(D, 0.1, [3600, 5400], [0.008, 0.005], [0.07, 0.04], 0.03)
    # solta: o ferrolho corre para a frente e bate fechando (forte e metálico, mais agudo que o das escopetas)
    y += slide(D, 0.121, 0.149, 1500, 8000, 0.09, grit=0.4)
    at = 0.15
    y += click(D, at, 0.0022, 1.0, 600, 13000)
    y += thump(D, at, 210, 0.035, 0.7)
    y += modes(D, at, [720, 1450, 2600, 4200, 6300], [0.045, 0.03, 0.02, 0.012, 0.008], [0.24, 0.22, 0.17, 0.11, 0.06], 0.02)
    y += click(D, at + 0.011, 0.0012, 0.2, 2500, 12000)
    y += modes(D, at + 0.004, [2950], [0.06], [0.04])
    save("pistola_manivela", y, 0.9)

# ---------------- pente no chão ----------------
def pistola_pente_chao():
    D = 0.45
    y = np.zeros(len(t_axis(D)))
    at = 0.004
    # a base de polímero e o corpo de aço batendo no concreto, os cartuchos que restaram mexendo
    y += bate_aco(D, at, 0.8)
    y += bate_plastico(D, at + 0.003, 0.3, 1.1)
    y += chocalho(D, at + 0.004, at + 0.06, 4, 0.06)
    # um quique pequeno e deitando de lado
    y += bate_aco(D, 0.1, 0.32, 1.05, 0.7)
    y += bate_aco(D, 0.165, 0.12, 1.1, 0.5)
    y += click(D, 0.2, 0.0012, 0.05, 800, 6000)
    save("pistola_pente_chao", y, 0.75)

# ---------------- estojo no chão ----------------
def estojo_chao():
    D = 0.42
    y = np.zeros(len(t_axis(D)))
    y += latao(D, 0.004, 0.9)
    y += latao(D, 0.09, 0.45, 1.02)
    y += latao(D, 0.15, 0.2, 0.98)
    # rolando um pouquinho
    y += slide(D, 0.17, 0.3, 2500, 9000, 0.015, grit=0.8)
    save("estojo_chao", y, 0.6)

if __name__ == "__main__":
    pistola_solta()
    pistola_bolsa()
    pistola_encaixa()
    pistola_manivela()
    pistola_pente_chao()
    estojo_chao()
