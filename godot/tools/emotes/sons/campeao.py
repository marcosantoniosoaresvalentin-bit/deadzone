#!/usr/bin/env python3
"""Campeão (comemoração com troféu holográfico dourado): SÓ EFEITOS, sem música (o jogador pediu música só onde
faz falta). Sons de verdade (gravações CC0) com um pouco de síntese, cada um no tempo exato da animação
(kit.TEMPOS["campeao"]):
  - 0-0,45 junta as mãos na frente do peito (roupa de verdade, leve)
  - 0,5-0,9 o troféu materializa de baixo para cima: holograma subindo (varredura, picote digital, brilhos
    dourados) e um sino de brilho gravado; 0,66 / 0,76 as mãos fecham nas alças: tinidos de metal (um tom para
    cada mão)
  - 0,86 o troféu pesa: baque metálico oco e pesado (baque fundo + tigela de metal mais grave + soco grave)
  - 0,86-1,35 impulso e ergue: whoosh com brilho subindo junto (o pico quando o troféu passa pela frente) e o
    arranque forte (whoosh de bastão) + roupa; a torcida começa a gritar no ergue (1,05) e vai crescendo
  - 1,35 lá em cima, o grande momento: estouram o canhão e o lança-confete, explosão de brilho, um baque grave,
    a torcida explode (grito + assobios, as palmas entram logo depois) e o papel picado voa e chove
  - 1,45-2,5 o corpo vibra: zumbido de energia cintilando no ritmo do tremor (5 Hz); 1,76 / 2,16 sacudidas:
    chocalho de metal (um golpe na descida, o mais forte na batida lá em cima) + roupa
  - 2,42-2,82 desce até o peito (whoosh grave descendo + roupa); 3,02 / 3,3 vira para um lado e para o outro
    (roupa + whoosh curto); a torcida assenta um pouco para esses movimentos aparecerem
  - 3,3-3,55 troca de mão: roupa e a direita fecha na haste (tinido pequeno); 3,56-3,84 ergue só com a direita
    (whoosh subindo)
  - 3,74 / 3,98 puxadas do punho: whooshes de soco fortes + roupa estalando; a torcida cresce ("êêê") e chega no
    máximo no 2º punho (3,98)
  - 4,1-4,38 o troféu some de cima para baixo (holograma descendo + poeira de brilho) e a torcida abaixa para ele
    aparecer; 4,3-4,8 volta ao parado (roupa) e a torcida vai sumindo
Cada som entra com o volume que se ouve no celular (norm: os 50 ms mais fortes acima de ~320 Hz valem 0 dB; a
torcida, contínua, pela média do segundo mais forte): o número de cada poe() é esse volume em dB. Os estouros
têm a pontinha dos picos arredondada (doma), e a soma também: assim o limitador do master quase não trabalha e
os grandes momentos (1,35 e 3,98) ficam ~6-8 dB acima dos movimentos leves também no arquivo final.
Gravações (Freesound, licença CC0 1.0, conferida na página de cada uma) em tools/emotes/fontes/, recortadas e
alinhadas aqui no código pelo ataque/pico medido de cada uma (constantes logo abaixo: id, título, autor).
O holograma, o zumbido da vibração, o whoosh da descida e os graves são sintetizados com kit.fx.
Saída: assets/sfx/emotes/campeao.ogg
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

T = kit.TEMPOS["campeao"]
L = T["LEN"]
SR = kit.SR

# gravações CC0 do Freesound (tools/emotes/fontes): id no nome do arquivo, título, autor
GRITO = "freesound_763829_torcida_grito.mp3"         # "CRWDCheer_Cheering, Whistling, No Clapping_...", ShangusBurger
ASSOBIOS = "freesound_763915_torcida_assobios.mp3"   # "WHSTMisc_Crowd Whistling With Pitch Movement_...", ShangusBurger
PALMAS = "freesound_221568_torcida_palmas.mp3"       # "cheering and clapping crowd 1", AlaskaRobotics
ACLAMA = "freesound_728540_acclaim.mp3"              # "acclaim", ondrosik (já usada pelo som antigo)
CANHAO = "freesound_458398_canhao_confete.mp3"       # "Balloon Pop / Christmas cracker / Confetti Cannon", Breviceps
LANCA = "freesound_26349_lanca_confete.mp3"          # "partypopper.flac", Streety
PAPEL = "freesound_389442_papel_jogado.mp3"          # "Paper Throw Into Air(fuller) 2.wav", RossBell
EXPLOSAO = "freesound_880771_brilho_explosao.mp3"    # "Sparkle Burst", Qvantor
SINO = "freesound_879797_brilho_sino.mp3"            # "Shine Chime", Qvantor
SOME = "freesound_880778_brilho_some.mp3"            # "Magic Vanish Disappear", Qvantor
WBRILHO = "freesound_877981_whoosh_brilho.mp3"       # "Whoosh Magic Sparkle", Qvantor
WHOOSHES = "freesound_875462_whooshes.mp3"           # "Whooshes", IENBA
WFORTE = "freesound_422513_bastao_whoosh.mp3"         # "Swinging staff whoosh (strong) 04.wav", Nightflame
TINIDO = "freesound_682154_metal_tinido.mp3"         # "Metallic Clink 3.wav", HenKonen
BAQUE = "freesound_406493_metal_baque.mp3"           # "hit - metallic - deep hollow thunk.wav", Anthousai
TIGELA = "freesound_424983_tigela_metal.mp3"         # "mixing_bowl_clunk.wav", StarTowerStudio
CHOCALHO = "freesound_104371_metal_chocalho.mp3"     # "Metal Thing Medium-Heavy Rattling.aif", RutgerMuller
JAQUETA = "freesound_555307_jaqueta.mp3"       # "Foley_Cloth_Movement_Jacket_96khz.wav", Nox_Sound
RUFLADA = "freesound_641383_roupa_sacode.mp3"        # "Clothing Ruffle 01.wav", WhiteFire43


# ---------------------------------------------------------------------------------------------------------
# utilidades
# ---------------------------------------------------------------------------------------------------------
def grav(arq, de, ate, fi=0.002, fo=0.03):
    """pedaço [de, ate] (s) de uma gravação, com fade curto nas pontas"""
    return fx.trecho(arq, de, ate, fi, fo)


def _janelas(x, jan):
    w = max(1, int(jan * SR))
    return np.convolve(kit.celular(x) ** 2, np.ones(w) / w, "same")


def norm(x):
    """volume que se ouve no celular: os 50 ms mais fortes acima de ~320 Hz ficam em 0 dB"""
    return x / (np.sqrt(np.max(_janelas(x, 0.05))) + 1e-12)


def norm_media(x):
    """para sons contínuos (torcida): a média do segundo mais forte acima de ~320 Hz fica em 0 dB"""
    return x / (np.sqrt(np.max(_janelas(x, 1.0))) + 1e-12)


def doma(x, crista=10.0, joelho=0.5):
    """arredonda só a pontinha dos picos: nada passa de crista dB acima dos 50 ms mais fortes e abaixo de
    joelho x esse teto não mexe (saturação suave no meio). Um estouro de poucos milissegundos não soa mais alto,
    só gasta a folga do limitador do master, que aí abaixa todo o resto junto"""
    w = int(0.05 * SR)
    teto = np.sqrt(np.max(np.convolve(x ** 2, np.ones(w) / w, "same"))) * fx.db(crista) + 1e-12
    j = joelho * teto
    a = np.abs(x)
    return np.where(a <= j, x, np.sign(x) * (j + (teto - j) * np.tanh((a - j) / (teto - j))))


def ataque(x, lim=-20.0):
    """amostra em que o som estoura: a primeira acima de lim dB do pico"""
    return int(np.argmax(np.abs(x) > np.max(np.abs(x)) * fx.db(lim)))


def pico(x, jan=0.02):
    """amostra do pico do envelope (média em janelas de jan s)"""
    w = max(1, int(jan * SR))
    return int(np.argmax(np.convolve(x ** 2, np.ones(w) / w, "same")))


def poe(y, t, s, g_db=0.0, ref=0):
    """soma s em y com a amostra ref de s caindo exatamente em t (s)"""
    return kit.mix(y, t - ref / SR, s, g_db)


def acelera(x, fator):
    """toca fator vezes mais rápido (como fita): mais curto e mais agudo; fator < 1 = mais lento e mais grave"""
    fr = Fraction(fator).limit_denominator(64)
    return signal.resample_poly(x, fr.denominator, fr.numerator)


def curva(n, pts):
    """ganho por pontos [(s, ganho), ...] para n amostras"""
    return fx.linhas(np.arange(n) / SR, pts)


def molde(x, pico_rel=0.5, exp=1.2):
    """dá a forma de um movimento (sobe até pico_rel do tamanho e desce) a um pedaço de textura"""
    u = np.arange(len(x)) / max(1, len(x) - 1)
    e = np.where(u < pico_rel, fx.suave(u / pico_rel), fx.suave((1 - u) / (1 - pico_rel))) ** exp
    return x * e


def grave_soco(d=0.45, f0=120.0, f1=52.0, dec=0.11):
    """soco grave curto (tom caindo, saturado): dá peso no fone e na caixa de som; no celular, que quase não toca
    abaixo de ~300 Hz, aparece pelos harmônicos (kit.harmonicos). Volta com os 50 ms mais fortes em 0 dB (som
    cheio, não no celular: o número do poe() dele é o volume cheio)"""
    n = int(d * SR)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / 0.035)
    b = np.sin(fx.fase(f)) * np.exp(-t / dec) * fx.suave(t / 0.0015)
    b = fx.satura(1.6 * b, 1.6) * fx.suave((d - t) / 0.08)
    b = kit.harmonicos(b, drive=2.5, mistura=0.7)
    w = int(0.05 * SR)
    return doma(b / np.sqrt(np.max(np.convolve(b ** 2, np.ones(w) / w, "same"))), 6.0)


# ---------------------------------------------------------------------------------------------------------
# camadas (stems), cada uma do tamanho de LEN; o número de cada poe() é o volume no celular (dB)
# ---------------------------------------------------------------------------------------------------------
def torcida():
    """torcida de verdade. O grito (sem palmas) e os assobios são da mesma sessão de gravação e começam juntos
    (0,90 s das gravações): entram em 1,05 (o troféu subindo) e a subida íngreme chega no alto em 1,35. O grito
    com palmas do ginásio vem logo atrás (as palmas enchem por volta de 2 s). O "êêê" da aclamação cresce de 3,33
    até o 2º punho (3,98). Por cima, a curva geral: cresce baixinho durante o ergue e explode no alto junto com o
    confete (+8 dB em 50 ms), assenta durante a descida, as viradas e a troca de mão, volta a crescer até o
    máximo no 2º punho (3,98) e vai sumindo; abaixa um pouco em cada movimento para ele aparecer, e bem mais
    quando o troféu some."""
    y = kit.vazio(L)
    x = fx.pa(grav(GRITO, 0.85, 0.85 + 3.95, 0.01, 0.3), 160, 2)
    poe(y, 1.0, norm_media(x), -11.0)
    x = fx.pa(grav(ASSOBIOS, 0.85, 0.85 + 3.95, 0.01, 0.3), 400, 2)
    poe(y, 1.0, norm_media(x), -17.0)
    x = fx.pa(grav(PALMAS, 0.95, 0.95 + 3.65, 0.06, 0.3), 160, 2)
    poe(y, 1.20, norm_media(x), -13.0)
    x = fx.pa(grav(ACLAMA, 4.4, 4.4 + 1.9, 0.25, 0.3), 160, 2)
    poe(y, 4.4 - 1.47, norm_media(x), -12.0)
    t = np.arange(len(y)) / SR
    y *= fx.db(fx.linhas(t, [(0.0, -12.0), (1.0, -12.0), (1.33, -6.0), (1.38, 2.0), (1.6, -0.5), (2.0, -3.5),
                              (2.4, -5.0), (2.7, -7.0), (3.3, -7.5), (3.6, -4.0), (3.98, 3.0), (4.08, 1.0),
                              (4.25, -4.0), (4.45, -6.0), (4.6, -10.0), (4.8, -18.0)]))
    s1, s2 = T["sacode"]
    w1, w2 = T["vira"]
    y = kit.abaixa(y, [(s1 - 0.04, s1 + 0.06), (s2 - 0.04, s2 + 0.06)], -2.5, 0.03)
    y = kit.abaixa(y, [(w1 - 0.06, w1 + 0.05), (w2 - 0.06, w2 + 0.05), (T["troca"][1] - 0.04, T["troca"][2])],
                   -3.0, 0.04)
    y = kit.abaixa(y, [(T["desce"][0], T["desce"][1] - 0.05), (T["so_direita"][0], T["punho"][0] - 0.04)],
                   -2.0, 0.06)
    a, b = T["desliga"]
    y = kit.abaixa(y, [(a, b)], -5.0, 0.05)
    return y


def metal():
    """metal do troféu: tinidos das mãos nas alças, o baque pesado, o chocalho das sacudidas e o tinido da haste"""
    y = kit.vazio(L)
    c = fx.pa(grav(TINIDO, 0.06, 0.62, 0.001, 0.3), 500, 2)          # golpe em ~0,078 s da gravação
    for ta, fator, g in ((T["alcas"][0], 1.09, -10.0), (T["alcas"][1], 0.95, -9.0)):
        x = acelera(c, fator)
        poe(y, ta, doma(norm(x), 12.0), g, ataque(x))
    # peso (0,86): baque oco e fundo + a tigela de metal 4 semitons abaixo (maior, mais pesada) + soco grave
    tp = T["peso"]
    x = fx.pa(grav(BAQUE, 0.0, 0.7, 0.0005, 0.3), 80, 2)
    poe(y, tp, doma(norm(x), 8.0), -8.0, ataque(x))
    x = acelera(grav(TIGELA, 0.11, 0.39, 0.001, 0.12), 2 ** (-4 / 12))
    poe(y, tp, doma(norm(x), 8.0), -11.0, ataque(x))
    poe(y, tp, grave_soco(0.4, 130.0, 60.0, 0.08), -14.0, 0)
    # sacudidas: chocalho de metal; o golpe mais forte de cada pedaço cai na batida lá em cima e os outros no
    # fundo da descida (0,12 s antes) e no repique depois (pedaços diferentes da gravação para não repetir); cada
    # pedaço entra suave porque o metal ainda vibra do golpe anterior
    for ts, de, ate, golpe, g in ((T["sacode"][0], 7.60, 8.00, 7.778, -4.0),
                                  (T["sacode"][1], 8.08, 8.50, 8.291, -3.0)):
        x = fx.pa(grav(CHOCALHO, de, ate, 0.03, 0.08), 350, 2)
        poe(y, ts, doma(norm(x), 8.0), g, int((golpe - de) * SR))
    # troca (3,5): a direita fecha na haste: tinido pequeno, mais agudo e curto
    x = acelera(c, 1.32)[: int(0.22 * SR)]
    x = x * curva(len(x), [(0.0, 1.0), (0.12, 0.5), (0.22, 0.0)])
    poe(y, T["troca"][1], norm(x), -11.0, ataque(x))
    return fx.sala(y, 0.25, 0.1)


def energia_vibra():
    """o troféu lá em cima vibrando com o corpo (1,45-2,5): zumbido de energia de holograma (harmônicos com um
    tremulado rápido) e um cintilar (chiado agudo, estalinhos e brilhos) que pulsa a cada meia volta do tremor
    (o corpo treme a 5 Hz na animação: sin(2π·5·(t − 1,45)))"""
    v0, v1 = T["vibra"]
    d = v1 - v0 + 0.3
    n = int(d * SR)
    t = np.arange(n) / SR
    v = np.sin(2 * np.pi * 5.0 * t)
    pul = 0.3 + 0.7 * np.abs(v) ** 1.5
    env = fx.janela(t, 0.0, v1 - v0, 0.12, 0.3)
    ph = fx.fase(330.0 * (1 + 0.012 * v))
    zz = sum(a * np.sin(k * ph + 0.7 * k) for k, a in enumerate((1, 0.7, 0.55, 0.45, 0.35, 0.3, 0.25, 0.2), 1))
    zz = fx.pf(zz * (1 + 0.45 * np.sin(2 * np.pi * 37 * t)), 700, 6000, 2)
    chi = fx.pf(fx.ruido(n), 3500, 11000, 2)
    est = fx.pa((fx.rng.random(n) < (50 + 450 * np.abs(v) ** 2) / SR) * fx.ruido(n), 2500, 2)
    br = np.zeros(n)
    notas = [fx.hz(x) for x in ("E7", "G#7", "B7", "E8", "C#8")]
    for _ in range(46):
        ti = fx.rng.uniform(0.0, v1 - v0 - 0.05)
        k = int(ti * SR)
        tt = np.arange(n - k) / SR
        br[k:] += (np.sin(2 * np.pi * fx.rng.choice(notas) * tt) * np.exp(-tt / fx.rng.uniform(0.025, 0.07))
                   * fx.suave(tt / 0.002) * (0.4 + 0.6 * abs(np.sin(2 * np.pi * 5.0 * ti))))
    y = (0.55 * fx.p1(zz) * (0.6 + 0.4 * pul) + 0.35 * fx.p1(chi) * pul + 0.35 * fx.p1(est) + 0.4 * fx.p1(br)) * env
    return doma(y, 9.0), v0


def brilho():
    """holograma e brilhos: materializa (liga), explosão de brilho no alto, zumbido da vibração, some (desliga)"""
    y = kit.vazio(L)
    a, b = T["liga"]
    ouro = [fx.hz(x) for x in ("E6", "G#6", "B6", "E7")]
    x = fx.holo_liga(b - a, 260.0, 3000.0, 0.5, 18, notas=ouro, peso=0.25)
    poe(y, a, norm(x), -9.0, 0)
    x = fx.pa(grav(SINO, 0.0, 2.3, 0.001, 0.8), 1500, 2)
    poe(y, a + 0.03, norm(x), -13.0, ataque(x))
    # lá em cima (1,35): explosão de brilho
    x = fx.pa(grav(EXPLOSAO, 0.0, 2.5, 0.001, 0.9), 1200, 2)
    poe(y, T["ergue"][1], doma(norm(x), 8.0), -4.0, ataque(x))
    # vibração
    x, v0 = energia_vibra()
    poe(y, v0, norm(x), -9.0, 0)
    # some de cima para baixo (4,1-4,38): holograma descendo + poeira de brilho
    a, b = T["desliga"]
    x = fx.holo_desliga(b - a, 2600.0, 220.0, 0.5, 8)
    poe(y, a, norm(x), -7.0, 0)
    x = fx.pa(grav(SOME, 0.0, 0.7, 0.001, 0.4), 1800, 2)
    poe(y, a + 0.02, norm(x), -18.0, ataque(x))
    return y


def movimentos():
    """whooshes: impulso e ergue, descida, viradas, ergue com a direita e os socos do punho"""
    y = kit.vazio(L)
    # impulso + ergue: whoosh com brilho subindo; o pico (0,52 s da gravação) no fim do arranque forte (1,16),
    # quando o troféu passa pela frente do rosto
    x = grav(WBRILHO, 0.10, 1.6, 0.06, 0.5)
    poe(y, 1.16, norm(x), -9.0, pico(x, 0.04))
    # arranque forte do ergue (1,02): whoosh de bastão, pico logo depois
    x = grav(WFORTE, 0.0, 0.31, 0.001, 0.05)
    poe(y, T["ergue"][0] + 0.08, doma(norm(x), 8.0), -10.0, pico(x))
    # desce até o peito (2,42-2,82): whoosh grave descendo
    a, b = T["desce"]
    x = fx.whoosh(b - a + 0.08, 0.4, 2400.0, 380.0, 1.5, peso=0.5)
    poe(y, a, norm(x), -12.0, 0)
    # viradas (3,02 / 3,3): whooshes curtos e leves
    for tw, de, ate, g in ((T["vira"][0], 1.11, 1.30, -13.0), (T["vira"][1], 2.08, 2.30, -14.0)):
        x = grav(WHOOSHES, de, ate, 0.002, 0.05)
        poe(y, tw - 0.05, norm(x), g, pico(x))
    # ergue só com a direita (3,56-3,84): whoosh subindo
    a, b = T["so_direita"]
    x = fx.whoosh(b - a, 0.45, 450.0, 3200.0, 2.0)
    poe(y, a, norm(x), -13.0, 0)
    # punho (3,74 / 3,98): socos no ar, o pico um tiquinho antes da parada; o 2º com o whoosh de bastão junto
    q1, q2 = T["punho"]
    x = grav(WHOOSHES, 3.02, 3.26, 0.002, 0.04)
    poe(y, q1 - 0.01, doma(norm(x), 7.0), -5.0, pico(x))
    x = grav(WHOOSHES, 4.00, 4.26, 0.002, 0.04)
    poe(y, q2 - 0.01, doma(norm(x), 7.0), 0.0, pico(x))
    x = grav(WFORTE, 0.0, 0.31, 0.001, 0.05)
    poe(y, q2 - 0.01, doma(norm(x), 7.0), -3.0, pico(x))
    return y


def roupa():
    """roupa de verdade (jaqueta e camiseta): texturas de roçar com a forma de cada movimento e rufladas curtas"""
    y = kit.vazio(L)

    def pano(t0, d, de, pico_rel, g):
        x = fx.pa(grav(JAQUETA, de, de + d, 0.0, 0.0), 300, 2)
        poe(y, t0, norm(molde(x, pico_rel)), g, 0)

    def rufla(t, de, ate, g):
        x = fx.pa(grav(RUFLADA, de, ate, 0.002, 0.03), 300, 2)
        poe(y, t, doma(norm(x), 10.0), g, pico(x))

    # junta as mãos (0-0,45): dois movimentos da animação (0-0,2 e 0,2-0,45), o segundo maior
    a, b = T["junta"]
    x = fx.pa(grav(JAQUETA, 14.3, 14.3 + b - a + 0.02, 0.0, 0.0), 300, 2)
    x = x * curva(len(x), [(0.0, 0.0), (0.11, 0.55), (0.2, 0.3), (0.33, 1.0), (b - a + 0.02, 0.0)]) ** 1.3
    poe(y, a, norm(x), -9.0, 0)
    rufla(T["impulso"][0] + 0.08, 4.50, 4.70, -10.0)          # impulso para baixo
    a, b = T["ergue"]
    pano(a, b - a, 15.0, 0.4, -9.0)                          # braços subindo
    for ts, (de, ate) in zip(T["sacode"], ((5.62, 5.80), (5.90, 6.07))):
        rufla(ts - 0.12, de, ate, -10.0)                      # a descida de cada sacudida
    a, b = T["desce"]
    pano(a, b - a, 15.5, 0.5, -9.0)                          # desce até o peito
    x = fx.pa(grav(JAQUETA, 4.58, 5.0, 0.01, 0.05), 300, 2)   # vira para um lado: jaqueta "fuup"
    poe(y, T["vira"][0], norm(x), -7.0, pico(x))
    rufla(T["vira"][1], 5.05, 5.25, -8.0)                    # ...e para o outro
    t_sai, t_haste, t_solta = T["troca"]
    pano(t_sai, t_solta - t_sai, 16.05, 0.5, -11.0)           # troca de mão
    a, b = T["so_direita"]
    pano(a, b - a, 16.3, 0.55, -10.0)                         # ergue só com a direita
    for tq, (de, ate), g in zip(T["punho"], ((4.77, 4.95), (6.30, 6.48)), (-8.0, -6.0)):
        rufla(tq - 0.02, de, ate, g)                          # o punho puxando: a manga estala
    a, b = T["volta"]
    pano(a, b - a, 12.95, 0.35, -9.0)                        # volta ao parado
    return fx.sala(y, 0.22, 0.08)


def topo():
    """o grande momento lá em cima (1,35): dois canhões de confete, baque grave e o papel picado chovendo"""
    y = kit.vazio(L)
    t0 = T["ergue"][1]
    x = fx.pa(grav(CANHAO, 0.0, 0.35, 0.0005, 0.1), 150, 2)
    poe(y, t0, doma(norm(x), 6.0), 2.0, ataque(x))
    x = fx.pa(grav(LANCA, 0.03, 0.6, 0.001, 0.15), 250, 2)
    poe(y, t0 + 0.07, doma(norm(x), 6.0), -1.0, ataque(x))
    poe(y, t0, grave_soco(0.55, 115.0, 48.0, 0.13), -7.0, 0)
    # papel jogado para o alto (0,28-0,6 s da gravação: o papel voando) e caindo aos pedacinhos até ~2,3 s (some
    # antes de descer o troféu); o compressor traz os pedacinhos caindo para perto do volume do arremesso
    x = fx.p1(fx.pa(grav(PAPEL, 0.28, 1.25, 0.02, 0.35), 1200, 2))
    x = fx.comp(x, -26.0, 4.0, 0.004, 0.15)
    poe(y, t0 + 0.04, norm(x), -12.0, 0)
    return y


# volume de cada camada (dB) e nomes para o relatório
GANHOS = {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.0, 4: 0.0, 5: 0.0}
NOMES = {0: "torcida", 1: "metal", 2: "brilho/holo", 3: "whooshes", 4: "roupa", 5: "topo/confete"}

EVENTOS = [("junta", 0.0, 0.45), ("liga", 0.5, 0.66), ("alças", 0.64, 0.84), ("peso", 0.84, 0.98),
           ("ergue", 1.0, 1.33), ("topo", 1.33, 1.55), ("vibra", 1.45, 1.70), ("sacode1", 1.70, 1.86),
           ("sacode2", 2.10, 2.26), ("desce", 2.42, 2.82), ("vira1", 2.94, 3.10), ("vira2", 3.22, 3.36),
           ("troca", 3.36, 3.56), ("direita", 3.56, 3.70), ("punho1", 3.68, 3.80), ("punho2", 3.92, 4.08),
           ("desliga", 4.10, 4.38), ("volta", 4.38, 4.80)]


def relatorio_eventos(can):
    """o trecho de 50 ms mais forte de cada camada em cada acontecimento, no celular (dB)"""
    w = int(0.05 * SR)
    z = {c: np.convolve(kit.celular(a * fx.db(GANHOS.get(c, 0.0))) ** 2, np.ones(w) / w, "same")
         for c, a in can.items()}
    zm = np.convolve(kit.celular(kit.soma(can, GANHOS)) ** 2, np.ones(w) / w, "same")
    print("  %-9s" % "celular" + "".join("%12s" % NOMES[c][:11] for c in can) + "     mistura")
    for nome, a, b in EVENTOS:
        i, j = int(a * SR), int(b * SR)
        print("  %-9s" % nome + "".join("%12.1f" % (10 * np.log10(np.max(z[c][i:j]) + 1e-12)) for c in can)
              + "%11.1f" % (10 * np.log10(np.max(zm[i:j]) + 1e-12)))


def camadas():
    fx.semente("campeao")
    return {0: torcida(), 1: metal(), 2: brilho(), 3: movimentos(), 4: roupa(), 5: topo()}


def main():
    can = camadas()
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
        relatorio_eventos(can)
    # soma e arredonda os picos da soma (o estouro do confete e o soco do 2º punho somados à torcida): o
    # limitador do master quase não precisa trabalhar e os grandes momentos ficam ~6-8 dB acima dos movimentos
    # leves também depois dele
    y = doma(kit.soma(can, GANHOS), 6.0, 0.6)
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "campeao")
    kit.grava("campeao", y, alvo=-16.0)


if __name__ == "__main__":
    main()
