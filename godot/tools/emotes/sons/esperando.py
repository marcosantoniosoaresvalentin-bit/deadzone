#!/usr/bin/env python3
"""Tô Esperando: SÓ EFEITOS (sem música), impaciência debochada e exagerada, no tempo da animação.
Gravações reais CC0 do Freesound (tools/emotes/fontes/freesound_<id>_*.mp3) + um pouco de síntese por cima:
  - 0,00-0,50 cruza os braços: roupa de jaqueta roçando (o pico quando os braços chegam, ~0,40)
  - relógio de parede antigo, "tic... tac..." em todos os `tique` (0,33 + 0,5 k até 4,83): o "tic" claro e mais
    agudo, o "tac" escuro e mais grave (exagerado, de desenho); fica mais perto e mais alto enquanto ele olha o
    relógio (2,33 / 2,83 / 3,33)
  - 0,91 / 1,21 / 1,51 a ponta da bota bate no chão (toc seco com estalo da sola); 4,75 a última batidinha leve
  - 0,76-1,51 dedos tamborilando no braço: rolinhos de 4 dedos (mínimo -> indicador, crescendo), cada dedo
    no instante em que volta a encostar no braço; o indicador cai junto com o pé
  - 1,52 suspiro exagerado: puxa o ar até 1,80 e solta um "haaah" de voz que cai de tom e termina em ar (~2,65)
  - 2,20-2,84 descruza e ergue o pulso: roupa, com a mão chegando por cima do relógio no fim
  - 3,03 / 3,25 a ponta do indicador bate duas vezes no vidro do relógio: "tic!" seco de vidro (unha) + o toque
    do dedo por baixo
  - enquanto ele olha o relógio, voz e roupa se encolhem um instante em volta de cada tique: o relógio fica
    sozinho, alto, como em desenho
  - 3,45 estalo de boca "tsc" (atitude) logo antes de abrir as mãos
  - 3,62-3,75 mãos abrem num estalo ("e aí?!"): whoosh de jaqueta enquanto elas abrem (máximo em ~3,72), estalo
    do couro quando param em 3,75 e o tranco da roupa logo atrás, com corpo (o momento mais forte)
  - 3,95-4,30 sacode a cabeça: roupa; 4,48-5,00 volta à pose parada: roupa leve
Todo som entra numa escala comum (acerta): a maior média de 50 ms no filtro de celular fica em -20 dB e o pico
no máximo `crest` dB acima; assim o ganho de cada acontecimento (dB) já é o volume que ele terá no celular.
Saída: assets/sfx/emotes/esperando.ogg
"""
import sys
import os
from fractions import Fraction
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from scipy import signal  # noqa: E402
import kit  # noqa: E402
fx = kit.fx

T = kit.TEMPOS["esperando"]
L = T["LEN"]
SR = kit.SR

# gravações (Freesound, CC0; prévias de 128 kbps). Os tempos "rec" abaixo são segundos dentro de cada arquivo
SUSPIRO = "freesound_850702_suspiro.mp3"          # "Male Inhale And Sigh" (IENBA)
RELOGIO = "freesound_790019_relogio.mp3"          # "Foley_Object_Clock_Old_Tick_Sequence_Stereo" (Nox_Sound)
PASSOS = "freesound_543685_passos.mp3"            # "Footsteps_Wood_Walk_Mono" (Nox_Sound): botas em 6,8-8,9 s
DEDOS = "freesound_547013_dedos.mp3"              # "fingers drumming on wooden table (clean)" (bouncyballblue)
VIDRO = "freesound_51038_vidro.mp3"               # "Glass Tapped By Fingernail" (RutgerMuller)
TSK = "freesound_691913_tsk.mp3"                  # "Tsk 2" (hollandm)
JAQUETA = "freesound_555307_jaqueta.mp3"          # "Foley_Cloth_Movement_Jacket_96khz" (Nox_Sound)
WHOOSH = "freesound_495390_jaqueta_whoosh.mp3"    # "Foley_Clothes_Jacket_Whoosh_Sequence_Stereo" (Nox_Sound)
COURO = "freesound_349863_jaqueta_couro.mp3"      # "Leather Jacket Wooshes" (jtnewlin13)

# relógio: começo exato de cada batida na gravação (os "tic" claros e os "tac" escuros se alternam nela)
TIC = [1.0888, 3.1317, 5.1834]
TAC = [2.0658, 4.1152, 6.1668]
# botas no chão de madeira: começo exato de 3 pisadas (cada batida do pé usa uma, para não soar repetido)
BOTAS = [6.8454, 7.8522, 8.8823]
# dedos tamborilando: 3 rolinhos de 4 dedos (começo exato de cada dedo, do mínimo ao indicador)
ROLOS = [[0.8690, 0.9402, 1.0107, 1.0771], [1.6009, 1.6624, 1.7467, 1.8151], [2.3790, 2.4662, 2.5412, 2.6079]]
# vidro: 2 toques de unha
VIDROS = [1.3890, 0.3895]
REF = 0.1                                          # -20 dB: nível de referência da escala comum


# ---------------------------------------------------------------------------------------------------------
# ferramentas
# ---------------------------------------------------------------------------------------------------------
def corta(arq, de, ate, fi=0.002, fo=0.03):
    """pedaço [de, ate] (s) da gravação, com fade de entrada fi e de saída fo"""
    return fx.trecho(arq, de, ate, fi, fo)


def poe(y, t, som, g_db):
    """som = (áudio, t0): soma o áudio em y com o começo do ataque (t0 s dentro dele, medido na gravação)
    caindo exatamente em t"""
    x, t0 = som
    kit.mix(y, t - t0, x, g_db)


def tom(x, st):
    """muda o tom em st semitons reamostrando (sobe o tom = fica mais curto)"""
    r = Fraction(2.0 ** (st / 12.0)).limit_denominator(64)
    return signal.resample_poly(x, r.denominator, r.numerator)


def cel50(x):
    """maior média (RMS) de 50 ms do som no filtro de celular"""
    c = kit.celular(x)
    w = fx.ns(0.05)
    if len(c) <= w:
        return np.sqrt(np.mean(c ** 2)) + 1e-12
    return np.sqrt(np.max(np.convolve(c ** 2, np.ones(w) / w, "valid"))) + 1e-12


def acerta(x, crest=10.0):
    """escala comum: a maior média de 50 ms no filtro de celular vai para -20 dB e o pico fica no máximo `crest` dB
    acima disso (um limitador rapidíssimo raspa só a pontinha do ataque, o corpo do som não muda)"""
    teto = REF * fx.db(crest)
    for _ in range(4):                             # raspar o pico tira um pouco do corpo: repete até assentar
        x = x * (REF / cel50(x))
        if np.max(np.abs(x)) <= teto * 1.02:
            break
        x = fx.limita(x / teto, 0.0, olha=0.0007, solta=0.012) * teto
    return x


def pano(arq, de, ate, fi=0.03, fo=0.1, crest=11.0, comprime=True, grave=170):
    """roupa (gravação): sem o grave do microfone, com o roçar do tecido na frente (2-5 kHz, que é o que se ouve
    no celular) e, no roçar, um pouco comprimida para o grão do tecido aparecer inteiro (nos estalos não)"""
    x = fx.pa(corta(arq, de, ate, fi, fo), grave, 2)
    x = fx.eq(x, 2800, 6.0, 0.7)
    x = fx.eq(x, 6500, 3.0, 0.8)
    if comprime:
        pk = np.max(np.abs(x)) + 1e-12
        x = fx.comp(x / pk, -16.0, 2.5, 0.001, 0.08) * pk
    return acerta(x, crest)


def estalo_sola():
    """estalo da ponta da sola encostando no chão (ruído curtíssimo em faixa): dá definição ao "toc" da bota"""
    t = fx.eixo(0.02)
    s = fx.pf(fx.ruido(len(t)), 1500, 7000, 2) * np.exp(-t / 0.0018) * fx.suave(t / 0.0003)
    return fx.p1(s)


# ---------------------------------------------------------------------------------------------------------
# cada som
# ---------------------------------------------------------------------------------------------------------
def bota(rec):
    """ponta da bota batendo no chão: pisada real (só o primeiro impacto: a gravação tem o calcanhar 0,12 s
    depois), sem o grave do chão, com o "toc" e a presença realçados + estalo da sola no começo do ataque"""
    x = corta(PASSOS, rec - 0.003, rec + 0.09, 0.001, 0.04)
    x = fx.pa(x, 150, 2)
    x = fx.eq(x, 1100, 4.0, 1.0)
    x = fx.eq(x, 3000, 7.0, 0.8)
    x = fx.p1(x)
    fx.mix(x, 0.003, estalo_sola(), 0.45)
    return acerta(x, 11.5), 0.003


def tique(k):
    """batida k do relógio: par = "tic" (claro, +2 semitons), ímpar = "tac" (escuro, -3 semitons)"""
    tic = k % 2 == 0
    rec = (TIC if tic else TAC)[(k // 2) % 3]
    st = 2.0 if tic else -3.0
    x = corta(RELOGIO, rec - 0.002, rec + 0.2, 0.001, 0.08)
    x = fx.eq(fx.pa(tom(x, st), 160, 2), 1700, 4.0, 0.9)
    return acerta(x, 11.5), 0.002 / 2.0 ** (st / 12.0)


def dedo(rec):
    """um dedo batendo no braço: o toque na mesa, abafado (sem o "plim" da madeira, como dedo em manga)"""
    x = corta(DEDOS, rec - 0.002, rec + 0.07, 0.001, 0.03)
    x = fx.pa(x, 220, 2)
    x = fx.eq(x, 711, -5.0, 2.0)                  # tira o ressoar da mesa
    x = fx.pb(x, 3200, 2)
    return acerta(x, 12.0), 0.002


def vidro(rec):
    """ponta do dedo no vidro do relógio: unha no vidro (um pouco mais agudo: vidro pequeno) + o toque sintetizado
    do relógio de pulso por baixo (dedo + vidro, fx.toque_relogio) para ter corpo"""
    x = corta(VIDRO, rec - 0.002, rec + 0.12, 0.001, 0.05)
    x = fx.p1(tom(fx.pa(x, 300, 2), 2.0))
    t0 = 0.002 / 2.0 ** (2.0 / 12.0)
    fx.mix(x, t0, fx.toque_relogio(), 0.45)
    return acerta(x, 12.0), t0


def whoosh_abre():
    """whoosh de jaqueta das mãos abrindo (sem o grave do microfone, com o "fff" na frente)"""
    x = fx.pa(corta(WHOOSH, 6.22, 6.62, 0.02, 0.1), 300, 2)
    return acerta(fx.eq(x, 2500, 4.0, 0.7), 8.5)


# ---------------------------------------------------------------------------------------------------------
# faixas (cada uma vira um canal do relatório). Os ganhos são o volume de cada acontecimento no celular (dB)
# ---------------------------------------------------------------------------------------------------------
def faixas():
    fx.semente("esperando")
    n = fx.ns(L)
    voz, rel, pes, ded, vid, rou, who = (np.zeros(n) for _ in range(7))

    # ---- relógio: "tic... tac..." em todos os tique; mais perto enquanto ele olha o relógio ----
    t0, passo, t1 = T["tique"]
    k = 0
    olhando = []
    while t0 + k * passo <= t1 + 1e-6:
        tk = t0 + k * passo
        olha = T["pulso"][0] <= tk <= T["abre"][0]
        poe(rel, tk, tique(k), -4.0 if olha else -8.0)
        if olha:
            olhando.append(tk)
        k += 1

    # ---- pé: 3 batidas da ponta da bota e a batidinha leve da volta ----
    for i, tp in enumerate(T["pe"]):
        poe(pes, tp, bota(BOTAS[i]), [-4.0, -3.5, -3.5][i])
    poe(pes, T["pe_leve"], bota(BOTAS[1]), -8.5)

    # ---- dedos tamborilando: cada dedo encosta 0,12 s depois de começar a subir (0,64 + 0,05 por dedo); o
    # indicador cai junto com o pé (fica por baixo dele, mais baixo) ----
    for r in range(3):
        for j in range(4):
            td = T["dedos"][0] + 0.3 * r + 0.05 * j + 0.12
            poe(ded, td, dedo(ROLOS[r][j]), [-12.0, -10.0, -8.5, -10.5][j])

    # ---- suspiro: puxa o ar (gravação 0,14) em 1,52 e solta o ar (gravação 1,02; voz 1,14-1,44) em 1,80 ----
    a, m, b = T["suspiro"]
    ins = acerta(fx.eq(corta(SUSPIRO, 0.12, 0.47, 0.02, 0.07), 4500, 3.0, 0.8), 11.0)
    kit.mix(voz, a - 0.02, ins, -9.0)
    exa = acerta(fx.eq(corta(SUSPIRO, 0.99, 1.95, 0.02, 0.18), 2600, 3.0, 0.9), 10.0)
    kit.mix(voz, m - 0.03, exa, -5.0)

    # ---- tsc de boca, logo antes de abrir as mãos ----
    poe(voz, 3.45, (acerta(corta(TSK, 0.0, 0.13, 0.002, 0.03), 12.5), 0.024), -4.0)

    # ---- vidro do relógio: 2 toques (o 2º mais forte, fecha a "bronca") ----
    for i, tv in enumerate(T["dedo"]):
        poe(vid, tv, vidro(VIDROS[i]), [-4.0, -3.0][i])

    # ---- roupa ----
    kit.mix(rou, 0.08, pano(JAQUETA, 0.10, 0.75, 0.03, 0.12), -7.0)              # cruza (pico ~0,34-0,46)
    kit.mix(rou, T["pulso"][0] - 0.02, pano(JAQUETA, 12.87, 13.63), -7.0)        # descruza e ergue o pulso
    a, b = T["abre"]
    couro = pano(COURO, 2.29, 2.50, 0.008, 0.08, 14.0, comprime=False)
    poe(rou, b, (couro, 2.3013 - 2.29), -6.0)                                      # estalo do couro no pico
    tranco = pano(JAQUETA, 4.70, 4.95, 0.05, 0.06, 8.0, comprime=False, grave=100)   # com corpo (peso)
    poe(rou, b + 0.004, (tranco, 4.806 - 4.70), -5.0)                              # tranco da roupa logo atrás
    kit.mix(rou, T["sacode"][0] - 0.02, pano(JAQUETA, 1.90, 2.36, 0.02, 0.1), -6.0)    # sacode (pico ~4,13)
    kit.mix(rou, T["volta"][0] - 0.02, pano(JAQUETA, 5.77, 6.33, 0.03, 0.15), -9.0)    # volta (leve)

    # ---- enquanto ele olha o relógio, o resto se encolhe um instante em cada tique (o relógio fica sozinho) ----
    trechos = [(tk - 0.03, tk + 0.06) for tk in olhando]
    voz[:] = kit.abaixa(voz, trechos, -7.0, 0.03)
    rou[:] = kit.abaixa(rou, trechos, -7.0, 0.03)

    # ---- whoosh das mãos abrindo: o corpo (gravação 6,34-6,45) cai em 3,63-3,74, enquanto as mãos abrem; o
    # máximo (6,43) em 3,715, logo antes do estalo do pico ----
    kit.mix(who, a - 0.115, whoosh_abre(), 0.0)

    return {0: voz, 1: rel, 2: pes, 3: ded, 4: vid, 5: rou, 6: who}


# ajuste fino por faixa na mistura (dB) e nomes para o relatório
GANHOS = {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.0, 4: 0.0, 5: 0.0, 6: 0.0}
NOMES = {0: "voz", 1: "relógio", 2: "pé", 3: "dedos", 4: "vidro", 5: "roupa", 6: "whoosh"}

# janelas de cada acontecimento (s) e as faixas que fazem o som dele: para conferir no filtro de celular
EVENTOS = ([("cruza", 0.0, 0.62, [5])]
           + [("tique %.2f" % (T["tique"][0] + 0.5 * k), T["tique"][0] + 0.5 * k - 0.005,
               T["tique"][0] + 0.5 * k + 0.08, [1]) for k in range(10)]
           + [("pé %.2f" % t, t - 0.005, t + 0.08, [2]) for t in T["pe"]]
           + [("dedos", 0.70, 1.50, [3]), ("suspiro (puxa)", 1.52, 1.80, [0]), ("suspiro (solta)", 1.80, 2.70, [0]),
              ("pulso", 2.18, 2.95, [5])]
           + [("vidro %.2f" % t, t - 0.005, t + 0.08, [4]) for t in T["dedo"]]
           + [("tsc", 3.42, 3.52, [0]), ("abre", 3.58, 3.90, [5, 6]), ("sacode", 3.93, 4.38, [5]),
              ("volta", 4.48, 5.0, [5]), ("pé leve 4.75", 4.745, 4.83, [2])])


def relatorio_eventos(can, g_final):
    """nível de cada acontecimento só com o som dele, no filtro de celular: maior média em 50 ms (dB, já com o
    ganho final do grava), comparado com o mais forte"""
    w = fx.ns(0.05)
    linhas = []
    for nome, a, b, cs in EVENTOS:
        z = sum(can[c] * fx.db(GANHOS.get(c, 0.0)) for c in cs) * g_final
        zc = kit.celular(z)[fx.ns(a):fx.ns(b)]
        e = np.convolve(zc ** 2, np.ones(w) / w, "valid") if len(zc) > w else np.array([np.mean(zc ** 2)])
        linhas.append((nome, 10 * np.log10(np.max(e) + 1e-20)))
    topo = max(v for _, v in linhas)
    for nome, v in linhas:
        print("  %-16s celular (50 ms) %6.1f dB  (%+5.1f do mais forte)" % (nome, v, v - topo))


def main():
    can = faixas()
    alvo = -15.0
    y = kit.soma(can, GANHOS)
    y = fx.sala(y, 0.25, 0.08)                     # um pouco de sala em tudo (junta as gravações no mesmo lugar)
    if "--relatorio" in sys.argv:
        g = fx.db(alvo - fx.rms_db(fx.pa(y, 68, 4)))
        kit.relatorio({c: a * g for c, a in can.items()}, GANHOS, NOMES)
        relatorio_eventos(can, g)
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "esperando")
    kit.grava("esperando", y, alvo=alvo)


if __name__ == "__main__":
    main()
