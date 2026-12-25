#!/usr/bin/env python3
"""Pistoleiro: só efeitos, sem música (o jogador pediu música só onde faz falta). Sons de verdade (gravações CC0)
com um toque de exagero de provocação, cada um no tempo exato da animação (kit.TEMPOS["pistoleiro"]):
  - 0-0,12 estufa o peito (o couro range baixinho); 0,05-0,4 a mão desce até o coldre (roupa) e bate no couro
    (0,4); 0,4-0,5 aperta o cabo (couro rangendo)
  - 0,5 saque: o revólver escapa do coldre de couro ("tchák"), o braço sobe num whoosh e a pistola holográfica
    materializa (0,5-0,78, curto e brilhante); 0,76 chega na mira: o cão engatilha ("tric-TRAC") + trava de energia
  - 0,92-1,0 engancha o indicador no guarda-mato (cliquezinho)
  - 1,0-2,0 duas voltas no dedo: em cada volta um whoosh rápido e metálico e um clique leve do guarda-mato no dedo,
    os dois na meia volta (1,285 e 1,715, a mesma curva de velocidade da animação); por baixo o zumbido da arma de
    luz girando
  - 2,05 pega o cabo: estalo firme (tapa da mão no cabo + metal)
  - 2,07-2,3 aponta para cima (roupa); 2,37 o dedo puxa o gatilho (clique) e a carga sobe até o tiro
  - 2,45 TIRO, o som mais forte de todos: o estalo seco e o soco de uma pistola de verdade + o corpo e a cauda de
    um revólver .38 + a cauda de um tiro ao ar livre (floresta), saturados juntos, e dois ecos voltando dos morros;
    por cima um brilho de energia que pisca na cauda (a pistola é holográfica) e por baixo um grave que aparece no
    celular; 2,48 coice (a arma chacoalha na mão); 2,75 ricochete assobiando longe
  - 2,8-3,05 cano até a boca (roupa); 3,22-3,6 sopro de verdade no cano (pico em 3,41) com o "uuu" do tubo
  - 3,87-4,2 giro rápido (whoosh + clique na meia volta, 4,035); 4,23 pega de novo (estalo)
  - 4,42 guarda: o revólver desliza e encaixa no coldre de couro (clique + couro); 4,42-4,62 o holograma some
  - 4,6-5,2 pose de confiança: o couro range, roupa leve até parar
Cada som entra com o volume que se ouve no celular (norm: o trecho de 50 ms mais forte acima de ~320 Hz vale
0 dB) e o número de cada poe() é esse volume em dB, com o tiro em 0 dB. Depois do volume e do limitador de
kit.grava os movimentos ficam ~5-13 dB abaixo do tiro no celular (--relatorio mostra cada acontecimento).
Gravações (Freesound, licença CC0 1.0, conferida na página de cada uma) em tools/emotes/fontes/, recortadas e
alinhadas aqui no código; a lista está nas constantes logo abaixo (id, título, autor). O resto (holograma, zumbido,
carga, brilho do tiro, grave, roupa) é sintetizado com kit.fx.
Saída: assets/sfx/emotes/pistoleiro.ogg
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

T = kit.TEMPOS["pistoleiro"]
L = T["LEN"]
SR = kit.SR

# gravações CC0 do Freesound (tools/emotes/fontes): id no nome do arquivo, título, autor
REVOLVER = "freesound_346905_revolver38.mp3"       # "Revolver calibre 38 - dois disparos", reishugo
MAKAROV = "freesound_569174_makarov.mp3"           # "Makarov Shoot.wav", coolabc
FLORESTA = "freesound_563015_tiro_floresta.mp3"    # "a loud gunshot in the woods", florianreichelt
RICOCHETE = "freesound_392975_ricochete.mp3"       # "Ricochet 2.wav", morganpurkis
SAQUE = "freesound_239959_saque_coldre.mp3"        # "Gun draw holster.wav", huddwink
GUARDA = "freesound_388819_guarda_coldre.mp3"      # "Holster Pistol", nioczkus
# "EQUIPTact_Leather Revolver Holster Equip_HvD_OwSFX", Hano_van_Dalen
COURO = "freesound_767308_coldre_couro.mp3"
ENGATILHA = "freesound_111676_engatilha.mp3"       # "revolvercock1.wav", Dredile
GATILHO = "freesound_842748_gatilho.mp3"           # "Glock 17 Trigger Pull", qubodup
CLIQUES = "freesound_677159_cliques_revolver.mp3"  # "22lr revolver handling clicking foley", serøutōnin--deprivəd
CHACOALHA = "freesound_844191_chacoalha.mp3"       # "G17 Handling 08", qubodup
SWISH = "freesound_463763_swish.mp3"               # "throw swish x12 HZA 07-03-2019.wav", hz37
SOPRO = "freesound_671503_sopro.mp3"               # "short_hard_blow.wav", Mikes-MultiMedia
RANGE = "freesound_501015_couro_range.mp3"         # "Leather Stress 1 (Short)", Crinkem


# ---------------------------------------------------------------------------------------------------------
# utilidades
# ---------------------------------------------------------------------------------------------------------
def grav(arq, de, ate, fi=0.002, fo=0.03):
    """pedaço [de, ate] (s) de uma gravação, com fade curto nas pontas"""
    return fx.trecho(arq, de, ate, fi, fo)


def norm(x):
    """volume que se ouve no celular: o trecho de 50 ms mais forte acima de ~320 Hz fica em 0 dB"""
    c = kit.celular(x)
    w = int(0.05 * SR)
    return x / (np.sqrt(np.max(np.convolve(c ** 2, np.ones(w) / w, "same"))) + 1e-12)


def doma(x, crista=10.0):
    """amacia os picos (tanh) que passam de crista dB acima do volume (trecho de 50 ms mais forte): o estalo
    continua seco, mas não espeta lá em cima (senão o limitador da gravação abaixa tudo)"""
    w = int(0.05 * SR)
    c = np.sqrt(np.max(np.convolve(x ** 2, np.ones(w) / w, "same"))) * fx.db(crista)
    return c * np.tanh(x / c)


def pico_em(x, a, b):
    """amostra do maior pico de x entre a e b segundos (contados do começo de x)"""
    i = int(a * SR)
    return i + int(np.argmax(np.abs(x[i:int(b * SR)])))


def ataque(x, lim=-20.0):
    """amostra em que o som estoura: a primeira acima de lim dB do pico do pedaço"""
    m = np.max(np.abs(x))
    return int(np.argmax(np.abs(x) > m * fx.db(lim)))


def pico_env(x, jan=0.02):
    """amostra do pico do envelope (média em janelas de jan s)"""
    w = max(1, int(jan * SR))
    return int(np.argmax(np.convolve(x ** 2, np.ones(w) / w, "same")))


def poe(y, t, s, g_db=0.0, ref=0):
    """soma s em y com a amostra ref de s caindo exatamente em t (s)"""
    return kit.mix(y, t - ref / SR, s, g_db)


def acelera(x, fator):
    """toca fator vezes mais rápido (como fita): mais curto e mais agudo; fator < 1 = mais lento e mais grave"""
    fr = Fraction(fator).limit_denominator(48)
    return signal.resample_poly(x, fr.denominator, fr.numerator)


def curva(n, pts):
    """ganho por pontos [(s, ganho), ...] para n amostras"""
    return fx.linhas(np.arange(n) / SR, pts)


def molda(x, a, b, pts):
    """pedaço [a, b] (s) de x com a curva de ganho pts (tempos contados do começo do pedaço)"""
    z = x[int(a * SR):int(b * SR)]
    return z * curva(len(z), pts)


def meias_voltas(t0, t1, voltas):
    """instantes em que a pistola passa da meia volta em cada volta, com a curva de velocidade da animação
    (sai já rodando, acelera até o meio e desacelera): ângulo = 360*voltas*(0,6k + 0,4(3k² - 2k³))"""
    k = np.linspace(0.0, 1.0, 20001)
    ang = 360.0 * voltas * (0.6 * k + 0.4 * (3 * k * k - 2 * k ** 3))
    return [t0 + (t1 - t0) * float(k[np.argmin(np.abs(ang - (180.0 + 360.0 * j)))]) for j in range(voltas)]


G0, G1 = T["giros"][0][0], T["giros"][-1][1]
MEIAS = meias_voltas(G0, G1, len(T["giros"]))      # 1,285 e 1,715
GF0, GFM, GF1 = T["giro_final"]


# ---------------------------------------------------------------------------------------------------------
# cada camada (stem) do som, do tamanho de LEN; o número de cada poe() é o volume no celular (dB, tiro = 0)
# ---------------------------------------------------------------------------------------------------------
def tiro():
    """o tiro (2,45), o som mais forte: três gravações com o estouro alinhado na mesma amostra (estalo e soco da
    Makarov, só os primeiros ~50 ms; corpo e cauda do revólver .38, 1º disparo; eco ao ar livre do tiro na
    floresta) + um soco grave sintetizado (o revólver gravado é magro embaixo; kit.harmonicos faz ele aparecer no
    celular), tudo saturado junto (os picos achatam e o corpo engorda: soa mais alto sem o limitador da gravação
    esmagar o tiro), com a cauda baixando aos poucos para não cobrir o ricochete e o sopro; por cima, limpos, os
    ecos voltando de longe e o brilho de energia da pistola holográfica"""
    y = kit.vazio(L)
    t0 = T["tiro"]
    x = grav(MAKAROV, 0.06, 0.40)
    i = ataque(x)
    a = i / SR
    x = x * curva(len(x), [(0.0, 1.0), (a + 0.045, 1.0), (a + 0.11, 0.15), (a + 0.3, 0.0), (1.0, 0.0)])
    poe(y, t0, fx.p1(x), 0.0, i)
    x = grav(REVOLVER, 0.45, 2.0, fo=0.5)              # o 2º disparo (2,39) fica de fora
    poe(y, t0, fx.p1(x), -2.0, ataque(x))
    x = fx.pa(grav(FLORESTA, 0.62, 3.3, fo=0.8), 70, 2)
    poe(y, t0, fx.p1(x), -5.0, ataque(x))
    y = fx.p1(y)
    d = 0.45                                           # soco grave: seno caindo de ~170 para ~55 Hz
    t = fx.eixo(d)
    s = np.sin(fx.fase(55.0 + 115.0 * np.exp(-t / 0.03))) * np.exp(-t / 0.1) * fx.suave(t / 0.0015)
    s = kit.harmonicos(fx.satura(s, 1.6) * fx.suave((d - t) / 0.1), drive=3.0, mistura=0.9)
    poe(y, t0, fx.p1(s), GRAVE_DB)
    y = fx.satura(fx.p1(fx.pa(y, CORTE, 4)), SATURA)
    # saturar achata os picos em platôs, e um passa-alta depois (o de 68 Hz de kit.grava) faz eles voltarem mais
    # altos; então: corta o grave que o platô criou, amacia de novo, algumas vezes (aí o corte de 68 Hz não mexe)
    for _ in range(PASSES):
        y = doma(fx.pa(y, CORTE, 4), CRISTA_TIRO)
    y *= curva(len(y), [(0.0, 1.0)] + [(t0 + dt, g) for dt, g in CAUDA] + [(L, 0.0)])
    y = norm(y)
    e = fx.pb(fx.pa(y, 200, 2), 2800, 2)              # ecos do tiro voltando de longe (morros)
    for atraso, g in ECOS:
        poe(y, atraso, e, g)
    poe(y, t0, norm(brilho()), BRILHO_DB)             # brilho de energia (a pistola é holográfica)
    return y


def brilho(d=0.7):
    """brilho de energia do tiro: um zap curto despencando de tom e faíscas agudas que continuam piscando na cauda
    (dá para ouvir quando o estouro baixa), com ataque macio (o estalo é o do tiro de verdade) e eco curto"""
    t = fx.eixo(d)
    ph = fx.fase(380.0 + 2600.0 * np.exp(-t / 0.05))
    zap = (0.7 * np.sin(ph + 1.2 * np.sin(1.5 * ph)) + 0.3 * np.tanh(3 * np.sin(ph))) * fx.suave(t / 0.004) \
        * np.exp(-t / 0.07)
    y = fx.p1(zap)
    for _ in range(22):
        ti = fx.rng.uniform(0.03, 0.55)
        tt = np.maximum(t - ti, 0)
        f, dec, amp = fx.rng.uniform(2800, 7500), fx.rng.uniform(0.02, 0.05), fx.rng.uniform(0.25, 0.5)
        y += (t >= ti) * np.sin(2 * np.pi * f * tt) * np.exp(-tt / dec) * amp * fx.suave(tt / 0.002) * np.exp(-ti / 0.3)
    return fx.p1(fx.eco(fx.p1(y * fx.suave((d - t) / 0.15)), 0.085, 0.35, 2, 3500))


def ricochete():
    """a bala bate longe e sai assobiando (ricochete de desenho animado), quando o estouro já baixou"""
    y = kit.vazio(L)
    x = grav(RICOCHETE, 0.0, 0.62, fi=0.0005, fo=0.12)
    poe(y, T["tiro"] + 0.30, norm(doma(x, 10.0)), -6.5)
    return y


def holograma():
    """a pistola de luz: materializa, trava na mira, zumbe enquanto existe (e gira junto nas voltas), carga do
    gatilho ao tiro e some quando é guardada"""
    y = kit.vazio(L)
    n = len(y)
    t = np.arange(n) / SR
    m0, m1 = T["materializa"]
    poe(y, m0, norm(fx.holo_liga(m1 - m0, 320.0, 3400.0, 0.25, 12, peso=0.25)), -13.0)
    poe(y, T["mira"], norm(fx.trava_energia()), -13.0)
    off0, off1 = T["desliga"]
    # zumbido baixinho da arma de luz enquanto ela existe
    zh = (np.sin(fx.fase(1046.5, n)) * (0.6 + 0.4 * np.sin(2 * np.pi * 5.1 * t))
          + 0.6 * np.sin(fx.fase(1571.0, n)) * (0.6 + 0.4 * np.sin(2 * np.pi * 3.7 * t + 1)))
    y += norm(zh) * fx.db(-24.0) * fx.janela(t, m1, off0, 0.2, 0.08)

    def zunido(g0, g1, voltas, f0, f1):              # o tom sobe com a velocidade e oscila a cada volta
        u = np.clip((t - g0) / (g1 - g0), 0, 1)
        ang = voltas * (0.6 * u + 0.4 * (3 * u * u - 2 * u ** 3))
        vel = 0.6 + 2.4 * u * (1 - u)                # velocidade relativa à média (0,6 nas pontas, 1,2 no meio)
        ph = fx.fase((f0 + (f1 - f0) * (vel - 0.6) / 0.6) * (1 + 0.06 * np.sin(2 * np.pi * ang)))
        zz = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * (0.5 + 0.5 * np.cos(np.pi * ang) ** 2)
        return norm(zz * fx.janela(t, g0, g1, 0.06, 0.06))
    y += zunido(G0, G1, len(T["giros"]), 480.0, 760.0) * fx.db(-17.0)
    y += zunido(GF0, GF1, 1, 620.0, 980.0) * fx.db(-17.0)
    # carga subindo do gatilho até o tiro
    tg, tt = T["gatilho"], T["tiro"]
    tc = fx.eixo(tt - tg)
    u = tc / tc[-1]
    poe(y, tg, norm(np.sin(fx.fase(900.0 * 2 ** (1.3 * u))) * u ** 1.5), -15.0)
    poe(y, off0 + 0.01, norm(fx.holo_desliga(off1 - off0, 3200.0, 260.0, 0.5)), -12.5)
    return y


def coldre():
    """couro: a mão bate no coldre, o saque (o revólver escapa do couro) e a guarda (desliza e encaixa)"""
    y = kit.vazio(L)
    x = fx.pa(grav(COURO, 4.33, 4.70, fo=0.08), 150, 2)      # a mão encosta no coldre
    poe(y, T["coldre"][1], norm(doma(x)), -10.0, ataque(x))
    x = grav(SAQUE, 0.69, 0.95, fo=0.06)                    # saque: "tchák" seco que esvai
    poe(y, T["saque"][0], norm(doma(x)), -9.0, ataque(x))
    x = grav(GUARDA, 0.15, 0.50, fi=0.04, fo=0.06)          # guarda: o estalo mais forte cai em 4,42
    poe(y, T["guarda"], norm(doma(x)), -10.0, int(np.argmax(np.abs(x))))
    x = fx.pa(grav(COURO, 7.26, 7.60, fo=0.08), 150, 2)      # + o couro abafado do coldre
    poe(y, T["guarda"], norm(doma(x)), -12.5, ataque(x))
    return y


def cliques():
    """metal pequeno: cão engatilhando na mira, indicador enganchando, guarda-mato nas voltas, pegadas no cabo,
    gatilho, a arma chacoalhando no coice, encaixe no coldre"""
    y = kit.vazio(L)
    x = grav(ENGATILHA, 0.09, 0.30, fo=0.05)                # "tric-TRAC": o 2º estalo cai na mira
    poe(y, T["mira"], norm(doma(x)), -10.0, pico_em(x, 0.05, 0.09))
    x = grav(CLIQUES, 0.07, 0.14, fo=0.02)                  # engancha o indicador
    poe(y, T["engancha"][1] - 0.02, norm(doma(x)), -12.0, ataque(x))
    clq = grav(CLIQUES, 0.315, 0.40, fo=0.03)               # clique curto (2º estalo da gravação)
    for tm in MEIAS:                                        # guarda-mato batendo no dedo, uma vez por volta
        c = acelera(clq, 1.25)
        poe(y, tm, norm(doma(c)), -13.0, ataque(c))
    c = acelera(clq, 1.35)
    poe(y, GFM, norm(doma(c)), -13.0, ataque(c))
    x = grav(CLIQUES, 0.27, 0.45, fo=0.05)                  # pega o cabo: estalo firme
    poe(y, T["pega"], norm(doma(x)), -8.0, ataque(x))
    poe(y, T["pega"], norm(doma(fx.tapa(1.0))), -11.0)
    poe(y, T["pega_final"], norm(doma(x)), -9.0, ataque(x))
    poe(y, T["pega_final"], norm(doma(fx.tapa(0.8))), -13.0)
    x = grav(GATILHO, 0.0, 0.12, fo=0.04)                   # o dedo puxa o gatilho
    poe(y, T["gatilho"], norm(doma(x)), -9.0, ataque(x))
    x = grav(CHACOALHA, 0.0, 0.085, fo=0.015)               # coice: a arma chacoalha na mão
    poe(y, T["coice"], norm(doma(x)), -10.0, ataque(x))
    poe(y, T["guarda"], norm(doma(fx.clique(1900.0, 0.7, 1.5))), -13.0)   # encaixe metálico no coldre
    return y


def assobio_metal(d, pico, f_lo, f_hi):
    """assobio metálico da volta: o ar passa por ressonâncias estreitas e inarmônicas (o metal da arma) que sobem e
    descem junto com a força do giro"""
    u = fx.eixo(d) / d
    env = np.where(u < pico, fx.suave(u / pico) ** 1.5, fx.suave((1 - u) / (1 - pico)) ** 1.2)
    fc = f_lo * (f_hi / f_lo) ** env
    src = fx.ruido(len(u))
    y = sum(a * fx.svf(src, fc * r, 28.0, "pf") for r, a in ((1.0, 1.0), (1.47, 0.7), (2.12, 0.5), (2.93, 0.35)))
    return fx.p1(y * env)


def giros():
    """whooshes: o braço subindo no saque, cada volta no dedo (swish de verdade + um assobio metálico que segue a
    varrida) e o giro final, mais rápido e mais agudo"""
    y = kit.vazio(L)
    swishes = [(0.30, 0.70), (2.11, 2.52), (3.77, 4.17), (6.15, 6.53), (7.86, 8.27)]

    def sw(k, fator):
        x = fx.pa(acelera(grav(SWISH, *swishes[k], fi=0.01, fo=0.06), fator), 250, 2)
        return norm(x), pico_env(x, 0.03)
    x, p = sw(0, 1.1)                                       # saque: o braço sobe até a mira
    poe(y, T["mira"] - 0.06, x, -14.0, p)
    for k, tm in enumerate(MEIAS):                          # as duas voltas
        x, p = sw(1 + k, 1.2)
        poe(y, tm, x, -10.0, p)
        d = 0.32
        poe(y, tm - 0.55 * d, norm(assobio_metal(d, 0.55, 900.0, 2600.0)), -15.0)
    x, p = sw(3, 1.45)                                      # giro final
    poe(y, GFM, x, -9.0, p)
    d = GF1 - GF0
    poe(y, GF0, norm(assobio_metal(d, (GFM - GF0) / d, 1100.0, 3200.0)), -14.0)
    return y


def sopro():
    """sopro de verdade no cano (o pico cai em 3,41) e, baixinho, o "uuu" do tubo"""
    y = kit.vazio(L)
    a, m, b = T["sopro"]
    x = acelera(fx.pa(grav(SOPRO, 0.74, 1.17, fi=0.01, fo=0.06), 150, 2), 1 / 1.15)   # 15% mais lento
    poe(y, m, norm(x), -11.0, pico_env(x, 0.06))
    poe(y, a, norm(fx.sopro(b - a, (m - a) / (b - a))), -16.0)
    return y


def roupa():
    """roupa e couro do corpo: peito estufando, mão descendo ao coldre, apertando o cabo, apontando, coice, cano
    até a boca e a pose de confiança no fim"""
    y = kit.vazio(L)
    rg = fx.pa(grav(RANGE, 0.42, 1.25, fo=0.06), 200, 2)    # couro rangendo
    poe(y, 0.0, norm(doma(molda(rg, 0.2, 0.42, [(0, 0), (0.03, 1), (0.14, 0.6), (0.22, 0)]))), -14.0)
    a, b = T["coldre"]
    poe(y, a + 0.06, norm(doma(fx.roupa(b - a - 0.06, 0.8, pico=0.75))), -12.0)
    poe(y, b + 0.02, norm(doma(molda(rg, 0.2, 0.32, [(0, 0), (0.02, 1), (0.08, 0.7), (0.12, 0)]))), -13.0)
    a, b = T["aponta"]
    poe(y, a, norm(doma(fx.roupa(b - a + 0.05, 0.9, 1.1, pico=0.4))), -12.0)
    poe(y, T["coice"], norm(doma(fx.roupa(0.16, 1.0, 1.2, pico=0.2))), -12.0)
    a, b = T["boca"]
    poe(y, a, norm(doma(fx.roupa(b - a, 0.7, pico=0.5))), -12.0)
    a, b = T["volta"]
    poe(y, a, norm(doma(fx.roupa(b - a - 0.08, 0.7, pico=0.35))), -14.0)
    poe(y, a + 0.05, norm(doma(molda(rg, 0.45, 0.8, [(0, 0), (0.05, 1), (0.25, 0.5), (0.35, 0)]))), -15.0)
    return y


# ajuste fino de cada camada na mistura (dB) e nomes para o relatório
GANHOS = {0: 0.0, 1: -2.5, 2: -2.5, 3: -2.5, 4: -2.5, 5: -2.5, 6: -2.5, 7: -2.5}
NOMES = {0: "tiro", 1: "ricochete", 2: "holograma", 3: "coldre", 4: "cliques", 5: "giros", 6: "sopro", 7: "roupa"}

# janelas de cada acontecimento (para conferir no celular): nome, de, até, camada que faz o som
EVENTOS = [("peito", 0.0, 0.12, 7), ("mão coldre", 0.12, 0.36, 7), ("bate coldre", 0.38, 0.47, 3),
           ("saque", 0.48, 0.62, 3), ("materializa", 0.5, 0.74, 2), ("mira", 0.72, 0.84, 4),
           ("engancha", 0.93, 1.02, 4), ("volta 1", 1.1, 1.45, 5), ("volta 2", 1.55, 1.9, 5),
           ("pega", 2.03, 2.12, 4), ("aponta", 2.1, 2.33, 7), ("gatilho", 2.36, 2.42, 4), ("tiro", 2.44, 2.6, 0),
           ("coice", 2.47, 2.56, 4), ("ricochete", 2.75, 3.2, 1), ("boca", 2.8, 3.08, 7), ("sopro", 3.22, 3.62, 6),
           ("giro final", 3.87, 4.21, 5), ("pega final", 4.22, 4.3, 4), ("guarda", 4.36, 4.5, 3),
           ("desliga", 4.44, 4.66, 2), ("volta", 4.62, 5.2, 7)]

ALVO = -17.0         # volume médio da gravação (dB)
SATURA = 3.0         # quanto o tiro é saturado (tanh)
GRAVE_DB = -6.0      # soco grave do tiro, relativo às gravações
CORTE = 100.0        # passa-alta do tiro (Hz)
PASSES = 5           # vezes que o tiro é filtrado e amaciado de novo
CRISTA_TIRO = 3.0    # pico máximo do tiro acima do volume de 50 ms (dB)
BRILHO_DB = -7.0     # brilho de energia sobre o tiro (no celular, relativo ao tiro)
CAUDA = [(0.04, 1.0), (0.15, 0.7), (0.35, 0.5), (0.7, 0.27), (1.1, 0.13), (1.7, 0.05), (2.4, 0.0)]   # cauda (s, ganho)
ECOS = [(0.24, -9.0), (0.49, -14.0)]                        # ecos do tiro: (s depois do tiro, dB)


def camadas():
    fx.semente("pistoleiro")
    return {0: tiro(), 1: ricochete(), 2: holograma(), 3: coldre(), 4: cliques(), 5: giros(), 6: sopro(), 7: roupa()}


def relatorio_eventos(can):
    """volume no celular (dB, janela de 100 ms) de cada acontecimento depois do volume e do limitador (como
    kit.grava faz), relativo ao tiro: a camada principal dele sozinha e a mistura toda na janela"""
    n = int(round(L * SR))
    w = int(0.1 * SR)

    def prep(x):                      # o mesmo filtro e as mesmas pontas de fx.master
        x = fx.pb(fx.pa(np.pad(x, (0, max(0, n - len(x))))[:n], 68, 4), 15500, 2)
        x = x - np.mean(x)
        a, b = fx.ns(0.004), fx.ns(0.12)
        x[:a] *= fx.suave(np.linspace(0, 1, a))
        x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
        return x

    def env(x):
        return 10 * np.log10(np.convolve(kit.celular(x) ** 2, np.ones(w) / w, "same") + 1e-20)
    y = kit.soma(can, GANHOS)
    z, perda = fx.master(np.pad(y, (0, max(0, n - len(y))))[:n], ALVO, -1.2, 0.12)
    yh = prep(y)
    ok = np.abs(yh) > 1e-7
    g = np.interp(np.arange(n), np.flatnonzero(ok), z[ok] / yh[ok])      # ganho do volume + limitador
    tudo = env(z)
    sozinho = {c: env(prep(a * fx.db(GANHOS.get(c, 0.0))) * g) for c, a in can.items()}
    i0 = int(T["tiro"] * SR)
    ref = np.max(tudo[i0:i0 + int(0.2 * SR)])
    print("  tiro no celular %.1f dBFS (100 ms); limitador antes do Vorbis %.1f dB" % (ref, perda))
    for nome, a, b, c in EVENTOS:
        i, j = int(a * SR), int(b * SR)
        print("  %-12s %4.2f-%4.2f  sozinho %6.1f dB   mistura %6.1f dB" % (nome, a, b, np.max(sozinho[c][i:j]) - ref,
              np.max(tudo[i:j]) - ref))


def main():
    can = camadas()
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
        relatorio_eventos(can)
    y = kit.soma(can, GANHOS)
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "pistoleiro")
    kit.grava("pistoleiro", y, alvo=ALVO)


if __name__ == "__main__":
    main()
