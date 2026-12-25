#!/usr/bin/env python3
"""Gargalhada (provocação, 4,2 s): SEM música. Só a risada (a estrela) e os sons do corpo, tudo de gravações
reais CC0 do Freesound (créditos no fim deste texto), cortadas e recolocadas nos tempos da animação
(kit.TEMPOS["gargalhada"]). Uma voz só do começo ao fim (um homem rindo de verdade, gravado seco em estúdio):
cada "HA" é uma sílaba da gravação, cortada de vale a vale e com o pico no tempo do "ha" da animação.

Momento a momento:
  - 0 - 0,16 "hã?": o braço arma (roupa leve).
  - aponta (0,05 - 0,33): o braço dispara para a frente: whoosh rápido (vara cortando o ar + vento sintetizado)
    que para num estalo de pano em 0,32; "HA!" forte quando o dedo chega (0,33).
  - 0,44 / 0,62: as mãos vão para a barriga (tapinhas de pano).
  - 0,63 - 1,83: explode de rir, dobrado para a frente: 7 "HA" seguidos (5 por segundo), o 1º é o estouro da
    rajada e os outros vêm de uma mesma rajada da gravação, cada vez um pouco mais fracos.
  - puxa (1,9 - 2,05): puxa o ar (inspiração da própria gravação, entre duas rajadas).
  - tras (1,95 - 2,15): joga o corpo para trás: whoosh grave + pano forte, chegando lá atrás em 2,1.
  - 2,10 - 2,90: "HA! HA!" mais abertos e mais agudos (cabeça para cima); nos tapas (2,30 e 2,70) os dois "HA"
    mais fortes da gravação (começo de rajada) junto com tapas fortes e estalados na coxa: estalo de pele de um
    tapa de verdade na coxa + o corpo de outro tapa na coxa + um pouco de tapa sintetizado (médio, para o
    celular) + o pano do short; um "fwip" da mão descendo logo antes e o pano do corpo balançando depois.
  - 3,10 - 3,50: a risada morre ("ha... ha..."); lagrima (3,15 - 3,4): o braço sobe, fungada no lugar do "ha"
    de 3,30 (ela termina no 3,30) e o dedo esfregando o canto do olho.
  - solta / volta (3,6 - 4,15): duas risadinhas fracas (o fim natural da gravação) balançando a cabeça, solta o
    ar ("hhhaa") e o braço desce (roupa) até a pose parada.
O volume da voz segue a força de cada "ha" em TEMPOS. Nos tapas o "HA" mais forte e o estalo caem juntos: é o
auge (a voz abaixa só nos 15 ms do estalo, que cobre, para os dois picos não se somarem). Cada "ha" passa por EQ
(menos ronco grave, mais "a" e presença: soa no celular), compressor e limitador próprios, para a risada ficar
alta e cheia sem o limitador final esmagar nada.

Gravações (todas Creative Commons 0, prévias de 128 kbps do Freesound, em tools/emotes/fontes):
  freesound_611480_male_laugh.mp3       "Male Laugh", cchenail              https://freesound.org/people/cchenail/sounds/611480/
  freesound_636490_thigh_slap.mp3       "Thigh Slap.mp3", PersonNo.8097648  https://freesound.org/people/PersonNo.8097648/sounds/636490/
  freesound_860386_thigh_slap_hard.mp3  "Thigh Slap Percussion - Hard (One-shot)", Pipira_Piraco
                                                                            https://freesound.org/people/Pipira_Piraco/sounds/860386/
  freesound_67167_sniff.mp3             "sniff.wav", jrssandoval            https://freesound.org/people/jrssandoval/sounds/67167/
  freesound_852785_fabric_fight.mp3     "Fabric movement in a fight", Wigglesworth
                                                                            https://freesound.org/people/Wigglesworth/sounds/852785/
  freesound_427979_short_whoosh.mp3     "Short Whoosh, 13x", Kinoton        https://freesound.org/people/Kinoton/sounds/427979/
Saída: assets/sfx/emotes/gargalhada.ogg
"""
import sys
import os
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
import kit  # noqa: E402
fx = kit.fx
SR = kit.SR

T = kit.TEMPOS["gargalhada"]
L = T["LEN"]

RISO = "freesound_611480_male_laugh.mp3"        # homem rindo, seco, várias rajadas "HA ha ha ha" com inspirações
TAPA = "freesound_636490_thigh_slap.mp3"        # tapas na coxa (estalo de pele, sem distorção)
TAPA_C = "freesound_860386_thigh_slap_hard.mp3" # tapa forte na coxa (corpo, o "tum" da carne)
FUNGA = "freesound_67167_sniff.mp3"             # fungadas
PANO = "freesound_852785_fabric_fight.mp3"      # roupa se mexendo (estalos e roçadas de pano)
VARA = "freesound_427979_short_whoosh.mp3"      # vara de bambu cortando o ar (whoosh curto, sem chiado)

# sílaba da gravação para cada "ha" de TEMPOS (na mesma ordem): (pico, vale antes, vale depois) em segundos.
# Medidos na gravação: os vales ficam 40-55 dB abaixo do pico, o corte nunca pega o meio de um "ha".
SILABAS = [
    (22.542, 22.440, 22.620),   # 0,33 "HA!" do dedo: começo de rajada (grave e cheio)
    (17.296, 17.194, 17.405),   # 0,63 o estouro: começo de outra rajada
    (12.264, 12.204, 12.351),   # 0,83 ... 1,83: uma rajada inteira, "ha" atrás de "ha", sem cair muito
    (12.414, 12.351, 12.510),
    (12.584, 12.510, 12.692),
    (12.776, 12.692, 12.872),
    (12.970, 12.872, 13.077),
    (13.180, 13.077, 13.291),
    (7.142, 7.075, 7.266),      # 2,10 jogado para trás: começo de rajada logo depois da inspiração
    (4.284, 4.225, 4.406),      # 2,30 tapa: o "HA" mais forte de outra rajada
    (4.482, 4.406, 4.613),      # 2,50
    (2.312, 2.262, 2.447),      # 2,70 tapa: começo da 1ª rajada da gravação...
    (2.502, 2.447, 2.594),      # 2,90 ...e ela continua até morrer:
    (2.674, 2.594, 2.740),      # 3,10 (cortada mais cedo: a fungada entra logo depois)
    None,                       # 3,30: no lugar deste "ha" (força 0,32) entra a fungada da lágrima
    (3.002, 2.935, 3.140),      # 3,50
]
INSPIRA = (19.29, 19.43)        # inspiração antes da 8ª rajada (o miolo dela: cabe no buraco entre os "ha")
RISINHOS = [(23.416, 23.337, 23.505), (23.626, 23.505, 23.763)]   # o fim da gravação: "ha... haa" bem fracos
SOPRO = (6.72, 6.98)            # ar saindo antes de uma rajada ("hhhaa"): vira o "solta o ar" do fim


# ---------------------------------------------------------------------------------------------------------
# utilidades
# ---------------------------------------------------------------------------------------------------------
def ataque(x, frac=0.3):
    """índice do começo do golpe: 1ª amostra acima de frac x o pico"""
    a = np.abs(x)
    return int(np.argmax(a >= frac * a.max()))


def pico_voz(x):
    """índice do pico de uma sílaba (envelope de 8 ms na faixa da voz, 300-3000 Hz)"""
    v = fx.pf(x, 300, 3000, 2)
    w = int(0.008 * SR)
    e = np.convolve(v ** 2, np.ones(w) / w, "same")
    return int(np.argmax(e))


def rms(x):
    return np.sqrt(np.mean(np.asarray(x) ** 2)) + 1e-12


def poe(y, t, x, k, g_db=0.0):
    """soma x em y com a amostra k de x caindo exatamente no tempo t (s)"""
    return kit.mix(y, t - k / SR, x, g_db)


def cauda(x, k, segura=0.02, tau=0.05):
    """encurta a cauda (a sala da gravação): mantém o golpe e depois cai exponencialmente"""
    t = (np.arange(len(x)) - k) / SR
    e = np.where(t < segura, 1.0, np.exp(-np.maximum(t - segura, 0.0) / tau))
    return x * e


def silaba(arq, pk, a, b):
    """um "ha" da gravação: refina os vales (o ponto mais baixo perto de cada um), corta com fades curtos e
    devolve (áudio, índice do pico)"""
    g = fx.gravacao(arq)
    a = fx.vale(g, a, 0.012) - 0.004
    b = fx.vale(g, b, 0.012) + 0.006
    x = fx.trecho(arq, a, b, 0.006, 0.03)
    x = x - np.mean(x)
    return x, pico_voz(x)


def eq_voz(x):
    """EQ da voz: a gravação é de uma voz grave, com muito ronco em 150-300 Hz (o celular não toca e o volume
    médio gasta ali); tira o ronco e enche o "a" do "ha" (800 Hz - 1,5 kHz) e a presença (3,2 kHz)"""
    x = fx.pa(x, 120, 2)
    x = fx.eq(x, 300, -7.0, 0.7, "graves")
    x = fx.eq(x, 800, 2.0, 1.0)
    x = fx.eq(x, 1500, 4.0, 0.8)
    return fx.eq(x, 3200, 3.0, 0.9)


def ha(src):
    """um "ha" pronto para a mistura: EQ da voz, compressor rápido e limitador na sílaba sozinha (os pulsos da
    voz grave dão picos soltos; assim o "ha" fica denso e alto sem o limitador final esmagar a mistura) e nível
    do miolo = 1. Tratado antes da força, a força da animação fica intacta."""
    x, k = silaba(RISO, *src)
    x = eq_voz(x)
    x = fx.comp(x / np.max(np.abs(x)), -28.0, 8.0, 0.001, 0.025, 8.0)
    x = fx.limita(x / np.max(np.abs(x)), -6.0, 0.002, 0.03)
    x = fx.satura(x / np.max(np.abs(x)), 1.3)               # saturação leve: arredonda o que sobrou dos picos
    k = pico_voz(x)
    x = x / miolo(x, k)
    # pico no máximo 7 dB acima do miolo: todos os "ha" com a mesma pegada, nenhum pulso solto estoura
    return fx.limita(x * fx.db(-7.0), 0.0, 0.001, 0.02) * fx.db(7.0), k


def miolo(x, k):
    """nível do miolo do "ha" (60 ms em volta do pico, na faixa da voz): referência para a força"""
    v = fx.pf(x, 200, 4000, 2)
    return rms(v[max(0, k - int(0.03 * SR)):k + int(0.03 * SR)])


# ---------------------------------------------------------------------------------------------------------
# a voz: risada, inspiração, risadinhas e o ar saindo no fim
# ---------------------------------------------------------------------------------------------------------
def voz():
    y = kit.vazio(L)
    for (tp, forca), src in zip(T["has"], SILABAS):
        if src is None:
            continue
        x, k = ha(src)
        poe(y, tp, x * 0.1 * forca, k)
    # puxa o ar (1,9 - 2,05): a inspiração da gravação, terminando seca logo antes do "HA" de 2,10
    a, b = T["puxa"]
    ins = fx.trecho(RISO, INSPIRA[0], INSPIRA[1], 0.025, 0.02)
    ins = fx.eq(fx.pa(ins, 250, 2), 3200, 2.5, 0.9)
    kit.mix(y, a - 0.005, ins / rms(ins) * 0.1 * 0.3)
    # risadinhas fracas balançando a cabeça (solta, 3,6 - 4,1) e o ar saindo até a pose parada
    a, b = T["solta"]
    for src, tp, f in zip(RISINHOS, (a + 0.07, a + 0.30), (0.5, 0.33)):
        x, k = ha(src)
        poe(y, tp, x * 0.1 * f, k)
    so = fx.trecho(RISO, SOPRO[0], SOPRO[1], 0.05, 0.15)
    so = fx.eq(fx.pa(so, 200, 2), 3200, 2.5, 0.9)
    kit.mix(y, a + 0.29, so / rms(so) * 0.1 * 0.22)
    y = fx.sala(y, 0.26, 0.09)
    # embaixo do estalo de cada tapa a voz abaixa por um instante (o estalo cobre): os dois picos não se somam
    y = kit.abaixa(y, [(tc - 0.003, tc + 0.012) for tc in T["tapas"]], -8.0, 0.006)
    return 0.5 * y / np.max(np.abs(y))


# ---------------------------------------------------------------------------------------------------------
# tapas na coxa
# ---------------------------------------------------------------------------------------------------------
def tapa_coxa(i):
    """um tapa forte na coxa (palma no short), montado em camadas alinhadas no ataque; i escolhe a variação"""
    d = 0.4
    y = np.zeros(int(d * SR))
    t0 = 0.02                                               # onde fica o ataque dentro do pedaço
    src = (3.573, 9.329)[i % 2]
    pele = fx.trecho(TAPA, src - 0.012, src + 0.3, 0.002, 0.08)
    k = ataque(pele)
    pele = cauda(pele, k, 0.012, 0.045)                     # estalo seco, sem a sala da gravação
    poe(y, t0, pele / np.max(np.abs(pele)), k, 0.0)
    corpo = fx.trecho(TAPA_C, 0.0, 0.2, 0.0005, 0.05)
    k = ataque(corpo)
    poe(y, t0 + 0.001, corpo / np.max(np.abs(corpo)), k, -4.0)
    sint = fx.tapa(1.0)                                     # médio da carne e do pano (para o celular)
    poe(y, t0, fx.pa(sint, 300, 2), ataque(sint), -9.0)
    short = fx.trecho(PANO, 10.515, 10.60, 0.002, 0.04)     # estalo do pano do short
    poe(y, t0 + 0.003, short / np.max(np.abs(short)), ataque(short), -10.0)
    y = fx.eq(y, 2200, 3.0, 0.9)                            # o estalo da palma
    y = fx.eq(y, 650, 2.0, 1.0)                             # o "tapa" que o celular ainda toca
    y = fx.pb(y, 11000, 2)
    y = fx.satura(y / np.max(np.abs(y)), 1.6)               # golpe mais encorpado, pico mais redondo
    return y, int(t0 * SR)


def tapas():
    y = kit.vazio(L)
    for i, tc in enumerate(T["tapas"]):
        x, k = tapa_coxa(i)
        poe(y, tc, x, k, -0.5 * i)
        # "fwip" da mão descendo logo antes (45 ms): só a subida de um whoosh, cortado na batida
        w = fx.trecho(VARA, 0.30, 0.345, 0.01, 0.004)
        w = fx.pf(w, 400, 5000, 2)
        kit.mix(y, tc - len(w) / SR, w / np.max(np.abs(w)), -20.0)
    y = fx.sala(y, 0.22, 0.07)
    # limitador rápido só no estalo: apara a ponta do golpe (6 dB) e o corpo do tapa sobe junto com o canal,
    # em vez do limitador final esmagar o tapa e a risada por cima dele
    return fx.limita(y / np.max(np.abs(y)), -6.0, 0.001, 0.012)


# ---------------------------------------------------------------------------------------------------------
# whooshes (braço apontando, corpo jogado para trás)
# ---------------------------------------------------------------------------------------------------------
def whooshes():
    y = kit.vazio(L)
    # aponta: o braço dispara entre 0,16 e 0,32; o ar corta mais forte perto de 0,27
    w = fx.trecho(VARA, 2.32, 2.50, 0.006, 0.05)
    w = fx.pb(fx.pa(w, 300, 2), 6500, 2)
    poe(y, 0.275, w / np.max(np.abs(w)), int(0.06 * SR), -2.0)
    kit.mix(y, 0.125, fx.whoosh(0.24, 0.6, 450, 3200, 2.0, peso=0.25), -8.0)
    # tras: o tronco vai para trás (1,95 - 2,15), mais grave e mais largo, chegando em 2,1
    a, b = T["tras"]
    w = fx.trecho(VARA, 3.46, 3.66, 0.008, 0.07)
    w = fx.pb(fx.pa(w, 200, 2), 4500, 2)
    poe(y, a + 0.1, w / np.max(np.abs(w)), int(0.05 * SR), -4.0)
    kit.mix(y, a - 0.03, fx.whoosh(0.26, 0.6, 300, 1800, 1.6, peso=0.5), -10.0)
    # a vara tem um estalo de ar bem no pico: o limitador apara só esse pico (o corpo do whoosh fica)
    return fx.limita(y / np.max(np.abs(y)), -4.0, 0.002, 0.04)


# ---------------------------------------------------------------------------------------------------------
# roupa
# ---------------------------------------------------------------------------------------------------------
def pano(de, ate, fi=0.01, fo=0.04):
    x = fx.trecho(PANO, de, ate, fi, fo)
    x = fx.pa(x, 180, 2)
    return x / (np.max(np.abs(x)) + 1e-12)


def roupa():
    y = kit.vazio(L)
    kit.mix(y, 0.03, pano(2.45, 2.56), -9.0)                        # "hã?": o braço arma
    s = pano(10.46, 10.62, 0.004, 0.05)                             # aponta: o pano estala quando o braço para
    poe(y, 0.322, s, int(0.07 * SR), -4.0)
    kit.mix(y, 0.40, pano(9.58, 9.70), -13.0)                       # mão esquerda vai à barriga
    kit.mix(y, 0.58, pano(9.84, 9.98), -11.0)                       # as duas mãos seguram a barriga
    a, b = T["tras"]                                                # joga o corpo para trás
    r = pano(11.48, 11.74, 0.02, 0.06)
    poe(y, a + 0.13, r, int(0.13 * SR), -1.0)
    for tc in T["tapas"]:                                           # o corpo balança a cada tapa
        kit.mix(y, tc + 0.02, pano(9.86, 10.02), -9.0)
        kit.mix(y, tc + 0.16, pano(9.58, 9.72), -14.0)              # e volta para trás
    a, b = T["lagrima"]
    kit.mix(y, a - 0.16, pano(4.90, 5.10), -12.0)                   # o braço sobe até o olho
    a, b = T["volta"]
    v = pano(7.48, 8.10, 0.03, 0.2)                                 # a mão desce e volta à pose parada
    kit.mix(y, a + 0.02, v, -8.0)
    return fx.sala(y, 0.24, 0.08)


# ---------------------------------------------------------------------------------------------------------
# lágrima: fungada e o dedo no canto do olho
# ---------------------------------------------------------------------------------------------------------
def lagrima():
    y = kit.vazio(L)
    f = fx.trecho(FUNGA, 1.47, 1.68, 0.03, 0.015)
    f = fx.pa(f, 300, 2)
    fim = int((1.66 - 1.47) * SR)                                   # onde a fungada para (o ar trava)
    poe(y, 3.30, f / np.max(np.abs(f)), fim, 0.0)
    a, b = T["lagrima"]                                             # o dedo esfregando embaixo do olho
    kit.mix(y, a + 0.03, fx.pf(fx.roupa(b - a - 0.03, 0.7, 1.6, pico=0.45, grao=2.5), 1200, 7000, 2), -10.0)
    return y


# volume de cada parte na mistura (dB) e nomes para o relatório
GANHOS = {0: 0.0, 1: -1.0, 2: -9.0, 3: -7.0, 4: -13.0}
NOMES = {0: "risada", 1: "tapas", 2: "whooshes", 3: "roupa", 4: "fungada"}
ALVO = -16.3                    # volume médio final (dB)

# janelas dos acontecimentos (para conferir no filtro de celular)
JANELAS = [("aponta", 0.12, 0.31, (2, 3)), ("HA! 0,33", 0.26, 0.45, (0, 2)),
           ("dobrado", 0.56, 1.93, (0,)), ("puxa+tras", 1.88, 2.15, (0, 2, 3)),
           ("tapa 2,30", 2.28, 2.42, (1, 0)), ("tapa 2,70", 2.68, 2.82, (1, 0)),
           ("lagrima", 3.12, 3.32, (4, 0)), ("solta", 3.6, 3.95, (0, 3)), ("volta", 3.95, 4.15, (0, 3))]


def curto(x, a, b, w=0.1):
    """nível do trecho mais forte de w segundos entre a e b (dB): quanto o acontecimento soa"""
    s = np.concatenate([[0.0], np.cumsum(np.asarray(x[int(a * SR):int(b * SR)]) ** 2)])
    n = min(int(w * SR), len(s) - 1)
    return 10 * np.log10(((s[n:] - s[:-n]) / n).max() + 1e-12)


def janelas(can, y, alvo):
    """cada acontecimento no filtro de celular, no volume final (o mesmo master de kit.grava): a média da janela
    e o trecho mais forte de 100 ms da mistura e de cada parte que soa ali"""
    z, gr = fx.master(y, alvo, -1.2, 0.12)
    g = fx.db(alvo + gr - fx.rms_db(fx.pb(fx.pa(y, 68, 4), 15500, 2)))      # ganho antes do limitador
    print("  janelas (celular, dB no volume final; média da janela / mais forte em 100 ms):")
    yc = kit.celular(z)
    cc = {c: kit.celular(a * fx.db(GANHOS.get(c, 0.0)) * g) for c, a in can.items()}
    for nome, a, b, quem in JANELAS:
        i, j = int(a * SR), int(b * SR)
        partes = "  ".join("%s %6.1f" % (NOMES[c], curto(cc[c], a, b)) for c in quem)
        print("    %-11s %4.2f-%4.2f  mistura %6.1f / %6.1f   %s" % (nome, a, b, kit.nivel(yc[i:j]), curto(yc, a, b), partes))


def main():
    can = {0: voz(), 1: tapas(), 2: whooshes(), 3: roupa(), 4: lagrima()}
    y = kit.soma(can, GANHOS)
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
        janelas(can, y, ALVO)
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "gargalhada")
    kit.grava("gargalhada", y, alvo=ALVO)


if __name__ == "__main__":
    main()
