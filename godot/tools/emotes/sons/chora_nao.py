#!/usr/bin/env python3
"""Chora Não: deboche de choro falso, só com efeitos e vozes gravadas (sem música). Tudo no tempo da animação
(TEMPOS["chora_nao"]):
  - 0,00  puxa o ar: fungada molhada (gravação de fungada)
  - 0,05-0,33  os punhos sobem até os olhos: roupa (jaqueta) e um toquinho abafado quando encostam
  - 0,42-2,20  esfrega os olhos com os punhos: roçar baixinho de pano, no vaivém dos punhos
  - 0,46 0,58 0,70  soluços "hu-UH" de um choro bobo gravado (homem fingindo choro), cada um mais grave
  - 0,82-1,05  "BUÁÁ" de cabeça para cima: o choro gravado abre ("u" -> "á"), sobe e despenca no fim
  - 1,05-1,60  birra: a roupa sacode, o joelho sobe (1,16-1,29) com um "nnnnN!" de manha subindo, e o pé
               bate em 1,36 com uma pisada pesada (duas pisadas gravadas somadas + baque grave + roupa dando o
               tranco); a manha para seca na pisada
  - 1,60 1,71 1,82  mais três soluços, descendo
  - 1,93-2,20  o 2º "BUÁÁ", maior, com vibrato e "uá-uá" (a voz ondula), cortado seco em 2,2
  - 2,20  para: silêncio; só um susto ("HAH!" puxando o ar, gravado) com as mãos saltando do rosto
  - 2,50-2,62  o braço vai apontar o inimigo: whoosh de jaqueta
  - 2,60 2,80  cutucadas no ar: "póc" de desenho animado (estalo feito com a boca, gravado) + ar
  - 2,60-4,05  risada de deboche gravada, sílaba por sílaba no sacolejo da animação (5 "rá" por segundo):
               2,7 2,9 3,1 3,3 | fôlego (puxada de ar da mesma gravação) | 3,5 (o mais forte, cabeça para
               trás) 3,7 3,9; a mão bate na barriga em 2,74
  - 4,10-4,60  volta ao parado: roupa (o braço desce e o corpo assenta)
Gravações do Freesound (licença Creative Commons 0) em tools/emotes/fontes/freesound_<id>_*.mp3: 343411 (choro),
697899 (risada), 524811 (fungada), 344407 (susto), 784295 e 462654 (pisadas), 555307 (jaqueta), 221091 (póc).
Saída: assets/sfx/emotes/chora_nao.ogg
"""
import sys
import os
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from scipy import signal  # noqa: E402
import kit  # noqa: E402
fx = kit.fx
SR = kit.SR

T = kit.TEMPOS["chora_nao"]
L = T["LEN"]
PARA = T["para"]                      # 2,2: o choro corta seco
SATURA_PE = 6.0                       # quanto a pisada é saturada (tanh)
GANHO_PE = 0.0                        # volume da pisada (dB; o pico dela fica perto do teto)

# gravações (CC0, Freesound)
CHORO = "freesound_343411_crying_male.mp3"      # "Crying Male" (choro bobo, mais manha que choro)
RISO = "freesound_697899_mocking_laugh.mp3"     # "Condescending Mocking Laugh"
FUNGA = "freesound_524811_sniff.mp3"            # fungadas
SUSTO = "freesound_344407_male_gasp.mp3"        # "Male Gasp 1"
PISA_MAD = "freesound_784295_stomp.mp3"         # pisada com os dois pés em piso de madeira
PISA_LIN = "freesound_462654_foot_stamp.mp3"    # pé batendo em piso de linóleo (seco)
JAQUETA = "freesound_555307_jaqueta.mp3"         # roupa: jaqueta (jogar, amassar, mexer)
POC = "freesound_221091_cartoon_pop.mp3"        # "póc" cômico feito com a boca


# ---------------------------------------------------------------------------------------------------------
# ferramentas
# ---------------------------------------------------------------------------------------------------------
def tom_variavel(x, curva, sobre=4):
    """lê x com velocidade variável: o tom segue curva(t) em cents (t = tempo de saída, s). A duração muda
    junto (mais agudo = mais curto). Reamostra 4x antes de interpolar (menos chiado)"""
    xu = signal.resample_poly(x, sobre, 1)
    n_max = int(len(x) * 2.5) + 10
    t = np.arange(n_max) / SR
    r = 2.0 ** (curva(t) / 1200.0)
    p = np.concatenate([[0.0], np.cumsum(r)[:-1]]) * sobre
    n = int(np.searchsorted(p, len(xu) - 2))
    return np.interp(p[:n], np.arange(len(xu)), xu)


def semitons(x, st):
    """muda o tom (e a duração) em st semitons"""
    return tom_variavel(x, lambda t: np.full(len(t), 100.0 * st))


def estica(x, dur, quadro=0.025, tol=0.006):
    """muda a duração sem mudar o tom (WSOLA): dur = nova duração / duração original"""
    N = int(round(quadro * SR))
    H = N // 2
    tl = int(round(tol * SR))
    w = np.hanning(N)
    n_out = int(round(len(x) * dur))
    xp = np.pad(x, (tl, tl + 2 * N + H))
    y = np.zeros(n_out + N)
    nm = np.zeros(n_out + N)
    prev = 0
    k = 0
    while k * H < n_out:
        c = min(int(round(k * H / dur)), len(x) - 1)
        if k == 0:
            p = 0
        else:                                   # o trecho mais parecido com a continuação natural do anterior
            cc = np.correlate(xp[c: c + 2 * tl + N], xp[prev + H + tl: prev + H + tl + N], "valid")
            p = max(0, c + int(np.argmax(cc)) - tl)
        y[k * H: k * H + N] += w * xp[p + tl: p + tl + N]
        nm[k * H: k * H + N] += w
        prev = p
        k += 1
    return (y / np.maximum(nm, 1e-3))[:n_out]


def normal(x, alvo_db=-12.0):
    """acerta o volume (RMS do trecho mais forte de 50 ms) para alvo_db"""
    w = max(1, int(0.05 * SR))
    e = np.sqrt(np.convolve(np.square(x), np.ones(w) / w, "same"))
    return x * fx.db(alvo_db) / (np.max(e) + 1e-12)


def envelope(t, pts):
    return np.interp(t, [p[0] for p in pts], [p[1] for p in pts])


def corte(y, t, rampa=0.004):
    """corta seco em t (silêncio depois)"""
    tt = np.arange(len(y)) / SR
    return y * np.clip((t - tt) / rampa, 0.0, 1.0)


def bota(y, t, s, g_db=0.0, ref=0.0):
    """soma s em y de modo que o instante ref (s, dentro de s) caia em t"""
    return kit.mix(y, t - ref, s, g_db)


def ataque(x, lim_db=-24.0):
    """instante (s) em que o som começa de verdade (passa de lim_db abaixo do máximo, janela de 2 ms)"""
    w = max(1, int(0.002 * SR))
    e = np.sqrt(np.convolve(np.square(x), np.ones(w) / w, "same"))
    return int(np.argmax(e > np.max(e) * fx.db(lim_db))) / SR


def pico(x, w_s=0.02):
    """instante (s) do máximo de energia (janela de w_s)"""
    w = max(1, int(w_s * SR))
    e = np.convolve(np.square(x), np.ones(w) / w, "same")
    return int(np.argmax(e)) / SR


def molda(x, pts, quanto=0.8, w_s=0.03):
    """troca o envelope de volume da gravação pelo desenhado em pts [(t, dB), ...]: quanto = 1 apaga o
    envelope original por completo, 0 só soma o novo"""
    w = max(1, int(w_s * SR))
    e = np.sqrt(np.convolve(np.square(x), np.ones(w) / w, "same"))
    e = np.maximum(e, np.max(e) * 0.1)
    t = np.arange(len(x)) / SR
    return x * (np.max(e) / e) ** quanto * fx.db(envelope(t, pts))


# ---------------------------------------------------------------------------------------------------------
# voz: soluços e "BUÁÁ" (corta seco em 2,2)
# ---------------------------------------------------------------------------------------------------------
# soluços da gravação ("hu" + respiro + "UH" subindo): começo e fim de cada um
SOLUCOS_FONTE = {"A": (4.010, 4.182), "B": (4.372, 4.556), "C": (4.770, 4.976)}
# para cada soluço da animação: qual gravado, força (a da animação: [tempo, força] no .gd) e tom (semitons;
# cada grupo desce)
SOLUCOS_USO = [[("B", 1.0, 1.0), ("A", 0.8, 0.0), ("C", 1.0, -1.0)],
               [("C", 0.9, 0.5), ("A", 0.8, -0.5), ("B", 1.0, -1.5)]]


def soluco(nome, st, dur=0.112):
    a, b = SOLUCOS_FONTE[nome]
    s = fx.trecho(CHORO, a, b, 0.003, 0.02)
    s = estica(s, dur / (len(s) / SR))              # o soluço inteiro em ~0,11 s (o próximo vem 0,12 s depois)
    s = semitons(s, st)
    n = len(s)
    s[-int(0.012 * SR):] *= np.linspace(1, 0, int(0.012 * SR))
    return normal(fx.pa(s, 150, 2), -12.0) * fx.suave(np.arange(n) / SR / 0.002)


def buaa(t0, t1, segundo=False):
    """o "BUÁÁ": pedaço do choro agudo da gravação (5,77-6,12 s), comprimido para caber, com o tom subindo no
    ataque ("bu" -> "Á") e despencando no fim; um filtro abre no começo (a boca abre: "u" -> "á").
    O 2º tem vibrato largo e "uá-uá" (volume e brilho ondulando) e é cortado seco (vai além de t1)"""
    d = t1 - t0
    src = fx.trecho(CHORO, 5.765, 6.125, 0.004, 0.03)
    alvo = (d + 0.10) if segundo else (d + 0.05)          # o 2º continua um pouco (o corte em 2,2 é que acaba)
    s = estica(src, alvo / (len(src) / SR))
    if segundo:
        def curva(t):
            v = np.clip((t - 0.06) / 0.05, 0, 1)            # vibrato entra depois do ataque
            return (envelope(t, [(0, -220), (0.035, 60), (0.09, 120), (0.3, 120)])
                    + 70 * v * np.sin(2 * np.pi * 7.0 * np.maximum(t - 0.06, 0)))
    else:
        def curva(t):
            return envelope(t, [(0, -250), (0.03, 80), (0.10, 140), (0.15, 100), (d + 0.05, -650)])
    s = tom_variavel(s, curva)
    n = len(s)
    tt = np.arange(n) / SR
    # boca abrindo (passa-baixa de 700 Hz até 7 kHz no ataque); no 2º, "uá-uá": abre e fecha a 7 Hz
    if segundo:
        u = np.clip((tt - 0.07) / 0.04, 0, 1)
        osc = 0.5 + 0.5 * np.cos(2 * np.pi * 7.0 * np.maximum(tt - 0.07, 0))
        fc = 700 + 6300 * fx.suave(tt / 0.05) * (1 - 0.72 * u * (1 - osc))
        am = 1 - 0.55 * u * (1 - osc)
    else:
        fc = (700 + 6300 * fx.suave(tt / 0.05)) * (1 - 0.6 * fx.suave((tt - (d - 0.06)) / 0.08))
        am = np.ones(n)
    if segundo:                                  # cresce até o fim: o corte pega o choro no auge
        s = molda(s, [(0, -2.0), (0.05, 0.0), (0.18, 1.5), (0.4, 2.0)], 0.7)
    else:                                        # mais forte com a cabeça lá em cima, morre junto com o tom
        s = molda(s, [(0, -1.0), (0.05, 0.0), (0.13, 0.0), (0.19, -4.0), (d + 0.05, -12.0)], 0.8)
    s = fx.svf(s, fc, 0.9, "pb") * am
    env = fx.suave(tt / 0.012) * (1 if segundo else fx.suave((d + 0.05 - tt) / 0.06))
    return normal(fx.pa(s * env, 150, 2), -9.0)


def manha(t0, t1):
    """birra: "nnnnN!" de manha crescendo enquanto o joelho sobe (o choro grave da gravação, a partir de 2,30 s),
    o tom sobe junto, e para seco quando o pé bate"""
    d = t1 - t0
    s = fx.trecho(CHORO, 2.30, 2.30 + d * 1.1, 0.02, 0.004)
    s = tom_variavel(s, lambda t: envelope(t, [(0, -150), (d * 0.5, 100), (d, 450)]))
    s = s[:int(d * SR)]
    tt = np.arange(len(s)) / SR
    s = molda(s, [(0, -9.0), (d * 0.6, -3.0), (d, 0.0)], 0.6)
    s = fx.svf(s, 900 + 4500 * tt / d, 0.8, "pb")
    s *= fx.suave(tt / 0.03) * fx.suave((d - tt) / 0.006)
    return normal(fx.pa(s, 150, 2), -12.0)


def voz_choro():
    y = kit.vazio(L)
    for grupo, uso in zip(T["solucos"], SOLUCOS_USO):
        for ts, (nome, forca, st) in zip(grupo, uso):
            s = soluco(nome, st)
            bota(y, ts, s, 20 * np.log10(forca), ref=ataque(s, -20))    # o "hu" começa no tempo exato
    (b0, b1), (u0, u1) = T["buaa"]
    s = buaa(b0, b1)
    bota(y, b0, s, 0.0, ref=ataque(s, -20))
    bota(y, 1.12, manha(1.12, T["pe"] - 0.004), -3.0)
    s = buaa(u0, u1, segundo=True)
    bota(y, u0, s, 1.5, ref=ataque(s, -20))
    y = fx.sala(y, 0.28, 0.10)
    return corte(y, PARA)


# ---------------------------------------------------------------------------------------------------------
# respiração: fungada (0) e susto (2,2)
# ---------------------------------------------------------------------------------------------------------
def respiracao():
    y = kit.vazio(L)
    f = fx.trecho(FUNGA, 1.945, 2.17, 0.004, 0.05)            # fungada: sobe até o pico e corta
    f = semitons(f, 2.0)                                       # um pouco mais curta e "molhada"
    bota(y, T["puxa"][0], normal(fx.pa(f, 300, 2), -16.0), 0.0, ref=0.0)
    g = fx.trecho(SUSTO, 0.17, 0.345, 0.004, 0.035)           # "HAH!" puxando o ar
    a = ataque(g, -20)
    bota(y, T["susto"][0] + 0.025, normal(fx.pa(g, 200, 2), -11.0), 0.0, ref=a)   # 25 ms de silêncio antes
    return y


# ---------------------------------------------------------------------------------------------------------
# risada de deboche: cada "rá" (sílaba da gravação, de vale a vale) com o pico no sacolejo da animação
# ---------------------------------------------------------------------------------------------------------
# sílabas da gravação: (vale antes, pico, vale depois)
SILABAS = [(0.956, 1.017, 1.147), (1.150, 1.252, 1.382), (1.411, 1.491, 1.621), (1.634, 1.710, 1.838),
           (1.863, 1.956, 2.084), (2.084, 2.157, 2.287), (2.304, 2.378, 2.504)]
# picos do sacolejo da risada no .gd (0,5 - 0,5 cos(2π·5·(t - 2,6)) = máximo em 2,7 + 0,2k), sílaba, ganho, tom
# e quanto dura depois do pico (s); o último da 1ª leva é curto para caber o fôlego antes do "HA!" de 3,5
RAS = [(2.70, 1, 0.0, 0.0, 0.115), (2.90, 2, -1.0, 0.0, 0.115), (3.10, 3, -1.5, 0.0, 0.115),
       (3.30, 4, -2.5, -0.5, 0.065), (3.50, 0, 2.0, 1.0, 0.115), (3.70, 5, -1.5, 0.5, 0.115),
       (3.90, 6, -2.5, 0.0, 0.115)]
FOLEGO = (3.27, 3.47)                 # puxada de ar da própria gravação da risada (lenta: é comprimida)


def risada():
    y = kit.vazio(L)
    for tp, k, g, st, cauda in RAS:
        a, p, b = SILABAS[k]
        b = min(b, p + cauda)                                   # cada "rá" acaba antes do próximo
        s = fx.trecho(RISO, a, b, 0.008, 0.03)
        if st:
            s = semitons(s, st)
        s = normal(fx.pa(s, 140, 2), -12.0)
        s = fx.comp(s, -22.0, 3.0, 0.002, 0.08) * fx.db(7.5)    # menos pico, mais corpo
        bota(y, tp, s, g, ref=pico(s))
    # fôlego entre as levas (3,36-3,44): a puxada de ar da gravação, comprimida para 0,08 s
    f = estica(fx.trecho(RISO, FOLEGO[0], FOLEGO[1], 0.02, 0.03), 0.08 / (FOLEGO[1] - FOLEGO[0]))
    f *= fx.suave(np.arange(len(f)) / SR / 0.015) * fx.suave((len(f) / SR - np.arange(len(f)) / SR) / 0.012)
    bota(y, 3.36, normal(fx.pa(f, 300, 2), -21.0), 0.0)
    y = fx.eq(y, 3000, 2.0, 0.8)                                 # um pouco mais de presença
    return fx.sala(y, 0.28, 0.08)


# ---------------------------------------------------------------------------------------------------------
# corpo: pisada da birra, toques (olhos, barriga), cutucadas
# ---------------------------------------------------------------------------------------------------------
def baque_grave(d=0.35):
    """peso da pisada: senoide caindo de 130 para 70 Hz (os harmônicos vêm depois, no kit.harmonicos)"""
    t = np.arange(int(d * SR)) / SR
    return np.sin(fx.fase(70 + 60 * np.exp(-t / 0.03))) * np.exp(-t / 0.07) * fx.suave(t / 0.002)


def pisada():
    """o pé batendo na birra: duas pisadas gravadas (madeira: corpo e sala; linóleo: estalo seco na frente)
    + baque grave. O grave (< 150 Hz) fica limpo; o resto é saturado (mais corpo e menos pico: aparece no
    celular sem estourar). Devolve (som, instante do impacto dentro dele)"""
    m = fx.pa(fx.trecho(PISA_MAD, 0.512, 0.86, 0.002, 0.08), 50, 2)
    v = fx.trecho(PISA_LIN, 1.925, 2.10, 0.002, 0.04)
    t0 = 0.01
    s = np.zeros(int(0.40 * SR))
    fx.mix(s, t0 - ataque(m), normal(m, -10.0))
    fx.mix(s, t0 - ataque(v), normal(v, -12.0) * fx.db(2.0))
    fx.mix(s, t0, baque_grave() * fx.db(-10.0))
    s = fx.eq(s, 420, 6.0, 1.0)                  # o "tum" do pé no chão (o que o celular toca)
    s = fx.eq(s, 2200, 4.0, 1.0)                 # o estalo da sola
    s = fx.pa(s, 68, 4)                          # o mesmo corte de graves do fim
    grave = fx.pb(s, 150, 4)                     # saturar o grave e filtrar depois criaria picos novos
    resto = fx.satura((s - grave) / np.max(np.abs(s - grave)), SATURA_PE)
    s = resto + grave / np.max(np.abs(grave)) * fx.db(-3.0)
    return s / np.max(np.abs(s)), t0


def corpo():
    y = kit.vazio(L)
    s, t0 = pisada()
    bota(y, T["pe"], s, GANHO_PE, ref=t0)
    # punhos encostando nos olhos (abafado) e mão espalmada na barriga
    bota(y, T["punhos"][1], fx.pb(fx.tapa(0.5), 1800, 2), -26.0)
    bota(y, 2.74, fx.pb(fx.tapa(0.6), 2500, 2), -24.0)
    # cutucadas: "póc" de desenho (o 2º mais agudo)
    pc = fx.trecho(POC, 0.0, 0.135, 0.001, 0.03)
    for i, tc in enumerate(T["cutuca"]):
        s = semitons(pc, 3.0 * i)
        bota(y, tc, normal(fx.pa(s, 250, 2), -14.0), -1.0 * i, ref=ataque(s))
    return y


# ---------------------------------------------------------------------------------------------------------
# roupa e whooshes
# ---------------------------------------------------------------------------------------------------------
def jaqueta(a, b, fi=0.01, fo=0.04):
    return fx.pa(fx.trecho(JAQUETA, a, b, fi, fo), 200, 2)


def roupa():
    y = kit.vazio(L)
    # punhos sobem até os olhos
    s = jaqueta(14.96, 15.27)
    bota(y, T["punhos"][0], normal(s, -16.0), 0.0)
    # esfregando os olhos (0,42-2,2): amassado leve de pano, pulsando no vaivém dos dois punhos (2 x 2,4 Hz)
    a, b = 0.42, PARA
    s = jaqueta(8.25, 8.25 + (b - a), 0.05, 0.02)
    tt = np.arange(len(s)) / SR
    s = s * (0.45 + 0.55 * np.sin(np.pi * 2.4 * tt) ** 2)
    bota(y, a, normal(s, -24.0), 0.0)
    # birra: a roupa sacode (1,05-1,6), joelho sobe (1,16), tranco no impacto (1,36)
    a, b = T["birra"]
    s = jaqueta(15.84, 15.84 + (b - a), 0.03, 0.08)
    tt = np.arange(len(s)) / SR
    # sacode a 7 Hz; quase some logo antes do pé bater (o impacto aparece mais) e volta mais fraca depois
    s = s * (0.4 + 0.6 * np.sin(np.pi * 7.0 * tt) ** 2) \
        * envelope(tt + a, [(a, 1.0), (1.27, 1.0), (1.34, 0.3), (T["pe"] + 0.04, 0.7), (b, 0.45)])
    bota(y, a, normal(s, -19.0), 0.0)
    s = jaqueta(1.93, 2.13)                                    # joelho subindo (1,16-1,29)
    bota(y, 1.25, normal(s, -18.5), 0.0, ref=pico(s, 0.03))
    pk = jaqueta(17.53, 17.76, 0.003, 0.06)
    bota(y, T["pe"], normal(pk, -18.0), 0.0, ref=ataque(pk))
    y = corte(y, PARA)
    # susto: mãos saltam do rosto
    s = jaqueta(4.74, 4.90, 0.003, 0.04)
    bota(y, T["susto"][0], normal(s, -15.0), 0.0, ref=ataque(s))
    # braço vai apontar (2,5-2,62) e as cutucadas
    s = jaqueta(0.30, 0.56)
    bota(y, T["aponta"], normal(s, -16.0), 0.0, ref=pico(s, 0.03))
    for tc in T["cutuca"]:
        s = jaqueta(3.66, 3.79, 0.003, 0.03)
        bota(y, tc - 0.01, normal(s, -20.0), 0.0, ref=pico(s, 0.01))
    # volta ao parado: o braço desce (4,1-4,32) e o corpo assenta (até 4,6)
    a, b = T["volta"]
    s = jaqueta(12.97, 13.35, 0.03, 0.12)
    bota(y, a, normal(s, -16.5), 0.0)
    s = jaqueta(15.47, 15.70, 0.02, 0.08)
    bota(y, 4.32, normal(s, -22.0), 0.0)
    return y


def whooshes():
    y = kit.vazio(L)
    ap = T["aponta"]
    bota(y, ap - 0.15, fx.whoosh(0.2, pico=0.7, f_lo=500, f_hi=3200, q=2.0), -10.0)
    for tc in T["cutuca"]:
        bota(y, tc - 0.07, fx.whoosh(0.1, pico=0.7, f_lo=900, f_hi=4000, q=2.2), -16.0)
    bota(y, 1.16, fx.whoosh(0.16, pico=0.6, f_lo=400, f_hi=2200, q=1.8), -16.0)      # joelho sobe
    return y


# ---------------------------------------------------------------------------------------------------------
def sons():
    fx.semente("chora_nao")
    return {0: voz_choro(), 1: risada(), 2: respiracao(), 3: corpo(), 4: roupa(), 5: whooshes()}


# volume de cada parte na mistura (dB) e nomes para o relatório
GANHOS = {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.0, 4: 0.0, 5: 0.0}
NOMES = {0: "choro", 1: "risada", 2: "fungada/susto", 3: "pisada/toques", 4: "roupa", 5: "whooshes"}


def main():
    can = sons()
    can[3] = kit.harmonicos(can[3], drive=2.5, mistura=0.5)    # peso da pisada aparecendo no celular
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
    y = kit.soma(can, GANHOS)
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "chora_nao")
    kit.grava("chora_nao", y, alvo=-15.0)


if __name__ == "__main__":
    main()
