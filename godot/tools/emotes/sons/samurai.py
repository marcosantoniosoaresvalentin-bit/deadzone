#!/usr/bin/env python3
"""Samurai: só efeitos, sem música. A katana holográfica é a estrela: saque com um "shiiing" metálico longo e
brilhante, cortes rápidos com fio de metal, uma pancada grave na pose final, silêncio total na pausa e o clique firme
da bainha. Gravações reais (freesound.org, licença Creative Commons 0, em tools/emotes/fontes, lista em FONTES) com
alguns toques sintetizados do kit (o holograma acendendo e apagando). Momento a momento:
  - 0,00-0,23 puxa o ar pelo nariz (fungada curta)                                             [respira]
  - 0,05-0,32 o pé direito desliza no chão (sola raspando a madeira) e firma em 0,32             [pe]
  - 0,42 a mão fecha no cabo: a luva aperta e o couro range                                      [mao]
  - 0,50-0,58 o cabo holográfico acende: brilho digital subindo e um "tim" metálico em 0,58      [aparece]
  - 0,60-0,83 saque: duas lâminas de verdade raspando para fora da bainha, crescendo e subindo de tom; quando
    a ponta sai (0,83) o anel metálico ("iiing") abre e fica soando por baixo dos golpes seguintes [saque]
  - picos em 0,90 / 1,80 / 2,60: cada corte é uma varrida rápida de faca (o fio de metal) + ar, com um estalo
    agudo bem no pico; os dois últimos um pouco mais pesados                                      [corte0, cortes]
  - 1,08 / 2,03 / 2,86 o golpe para e o corpo trava: estalo de pano                              [param]
  - pico em 1,23 giro da katana (varrida de ar + fio leve); 1,53 a roupa na postura alta         [giro, alta]
  - 2,40 subida rápida e 3,02 a varrida até a pose (varridas de ar mais leves)                   [subida, varre]
  - 3,12-3,13 pose final: o pé firma, golpe de lâmina (com uma cópia mais grave e longa por baixo) e o estrondo
    de um tambor de cinema, com o grave fundo domado para não esmagar o resto                    [impacto]
  - a pancada morre até ~3,55 e daí até 3,90 é silêncio digital (nada toca)                     [pausa]
  - 3,90-4,30 a katana sobe e cruza pela frente (varrida lenta); 4,30-4,48 desliza para dentro da bainha,
    crescendo, e encaixa com um clique firme em 4,48 (duas bainhas de verdade + o metal da guarda) [embainha]
  - 3,98-4,48 a lâmina holográfica some da ponta para o cabo (brilho descendo, picotado); 4,49-4,65 o cabo some
                                                                                                 [some]
  - 4,50-5,00 a roupa assenta e o pé direito volta ao lugar (passo leve em 4,78)                 [volta]
Volume: cada camada tem os picos de uma amostra domados (limitador rápido + clipe suave só na ponta, ver doma);
assim o master não precisa abaixar um golpe inteiro por causa de um estalo e os movimentos pequenos ficam
audíveis, uns 3-6 dB abaixo dos golpes no celular.
Saída: assets/sfx/emotes/samurai.ogg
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

T = kit.TEMPOS["samurai"]
L = T["LEN"]
SR = kit.SR

# gravações usadas (tools/emotes/fontes): "título", autor no freesound.org
FONTES = {
    "fungada": "freesound_67167_sniff.mp3",               # "sniff.wav", jrssandoval
    "deslize": "freesound_504008_shoe_slide.mp3",         # "Wood Floor Rubber Shoe Slide 1_9", Joao_Janz
    "passo": "freesound_119931_shoe_scuffle.mp3",         # "Shoe Slide and Scuffle.aif", ftpalad
    "couro": "freesound_536187_leather_creak.mp3",        # "Leather Creak / Stretching", IENBA
    "luva": "freesound_737536_hilt_grip.mp3",             # "Gripping the hilt of a weapon", Nalgotico
    "saque": "freesound_577620_sword_draw.mp3",           # "Sword Drawing 2.wav", paulfabb
    "saque2": "freesound_788532_sword_unsheathe.mp3",     # "Sword Unsheathe", SecureSubset
    "golpe1": "freesound_840716_sword_swing1.mp3",        # "Sword Swing 1", Nomagician
    "golpe3": "freesound_840717_sword_swing3.mp3",        # "Sword Swing 3", Nomagician
    "vento": "freesound_263595_swoosh.mp3",               # "swoosh.wav", PorkMuncher (4 varridas de tubo)
    "pano": "freesound_742810_tshirt_whip.mp3",           # "Whipping T-shirt", Sadiquecat (3 estalos)
    "roupa": "freesound_493505_clothes_rustle.mp3",       # "Clothes Rustling Movement 13_22", Joao_Janz
    "lamina": "freesound_442769_sword_hit.mp3",           # "Sword Hit", qubodup
    "tambor": "freesound_577408_heavy_drum.mp3",          # "crdn_cinematic_heavy_drums - 14.wav", choomaque-crispydinner
    "bainha": "freesound_776203_sword_sheath.mp3",        # "Sword Sheath", hushless
    "bainha2": "freesound_56264_sword_sheath.mp3",        # "Sword_Sheath.wav", Q.K.
}
# as 4 varridas da gravação "vento" (início, fim em segundos)
VENTO = [(0.0, 0.25), (0.49, 0.77), (1.03, 1.30), (1.47, 1.79)]

# volume de cada camada (dB; cada uma entra normalizada com pico 1, depois de domada)
G = {
    "fungada": -14, "deslize": -15, "pisada": -14, "luva": -14, "couro": -11, "holo_liga": -18, "tim": -18,
    "saque": -11.5, "saque2": -11, "chiado": -20, "shing": -18,
    "corte_lam": -10.5, "corte_ar": -14.5, "corte_estalo": -21,
    "giro_ar": -13, "giro_lam": -18, "subida": -15, "varre": -14,
    "alta": -14, "pano": -15,
    "tambor": -14, "golpe_lam": -9, "golpe_grave": -12, "pe_firma": -12,
    "mov_bainha": -16, "bainha": -10.5, "bainha2": -13, "guarda": -17,
    "some": -18, "cabo_some": -19, "volta_roupa": -12, "volta_pe": -15,
}
# quanto (dB) cada tipo de camada tem os picos domados: d_ = limitador rápido, c_ = clipe suave na ponta da onda
# (ver doma). E o estrondo: o tambor perde o grave abaixo de pa_tambor Hz, ganha corpo_tambor dB em 550 Hz (o
# "tum" que o celular toca); o grave dele (abaixo de corte_grave Hz) tem o pico domado em doma_grave dB e volta
# grave_mais dB mais forte; mistura = quanto dos harmônicos do grave entra (aparece no celular). desliza = volume
# da raspada da bainha antes do clique (o clique é 1)
P = {
    "d_suave": 3.0, "d_corpo": 8.0, "d_vento": 6.0, "d_lam": 6.0, "d_anel": 5.0, "d_estalo": 6.0, "d_tambor": 6.0,
    "d_golpe": 8.0,
    "c_suave": 0.0, "c_corpo": 8.0, "c_vento": 2.0, "c_lam": 4.0, "c_estalo": 6.0, "c_tambor": 4.0,
    "c_golpe": 5.0, "c_saque": 2.0, "d_bainha": 5.0, "c_bainha": 4.0, "desliza": 0.48,
    "pa_tambor": 70.0, "corpo_tambor": 5.0, "corte_grave": 300.0, "doma_grave": 8.0, "grave_mais": 9.0,
    "mistura": 0.7,
}


# ---------------------------------------------------------------------------------------------------------
# utilidades: trechos, ataques, alinhamento, picos
# ---------------------------------------------------------------------------------------------------------
def grav(chave, de=None, ate=None, fi=0.002, fo=0.02):
    """gravação inteira ou trecho [de, ate] (s) com fades curtos"""
    if de is None:
        return fx.gravacao(FONTES[chave]).copy()
    return fx.trecho(FONTES[chave], de, ate, fi, fo)


def ns(t):
    return int(round(t * SR))


def env(x, jan=0.005):
    """envelope RMS (janela em s)"""
    n = max(1, ns(jan))
    return np.sqrt(np.convolve(x * x, np.ones(n) / n, "same"))


def ataque(x, limiar=-20.0, jan=0.002):
    """índice do ataque: primeira amostra em que o envelope passa de (máximo + limiar dB)"""
    e = env(x, jan)
    return int(np.argmax(e >= e.max() * fx.db(limiar)))


def pico(x, jan=0.02):
    """índice do ponto mais forte do envelope (numa varrida, o meio do golpe)"""
    return int(np.argmax(env(x, jan)))


def estalo(x, de, ate, jan=0.002):
    """índice do estalo (maior subida do envelope, em dB) entre de e ate segundos"""
    e = 20 * np.log10(env(x, jan) + 1e-9)
    d = e[ns(0.003):] - e[:-ns(0.003)]
    a, b = ns(de), min(len(d), ns(ate))
    return a + int(np.argmax(d[a:b])) + ns(0.003)


def velocidade(x, fator):
    """toca mais rápido (fator > 1: mais curto e mais agudo) ou mais devagar (fator < 1), por reamostragem"""
    q = Fraction(1.0 / fator).limit_denominator(64)
    return signal.resample_poly(x, q.numerator, q.denominator)


def poe(y, t, x, ref, g_db):
    """soma x (normalizado com pico 1) em y com a amostra ref de x caindo exatamente em t segundos"""
    kit.mix(y, t - ref / SR, fx.p1(x), g_db)


def forma(x, pts):
    """multiplica x por um envelope de pontos [(t, ganho), ...] (t em s a partir do começo de x)"""
    return x * fx.linhas(np.arange(len(x)) / SR, pts)


def chiado(d, f0, f1, q=3.0):
    """raspada sintética: ruído com ressonância que vai de f0 a f1 Hz"""
    n = ns(d)
    u = np.arange(n) / max(1, n - 1)
    return fx.svf(fx.ruido(n), f0 * (f1 / f0) ** u, q, "pf")


def apara(x, dbs, joelho=1.5):
    """clipe suave amostra a amostra: só a ponta das ondas (os dbs dB de cima) é arredondada e o pico volta ao
    valor original. Num golpe de metal o pico de uma amostra fica ~10 dB acima do que se ouve em 20 ms"""
    pk = np.abs(x).max()
    if dbs <= 0 or pk <= 0:
        return x
    t = pk * fx.db(-dbs)
    c = t * fx.db(joelho)
    a = np.abs(x)
    y = np.where(a <= t, a, t + (c - t) * np.tanh((a - t) / (c - t)))
    return np.sign(x) * y * (pk / np.abs(y).max())


def doma(x, dbs=4.0, solta=0.025, corta=0.0):
    """corta os picos (limitador rápido, 1 ms de antecipação) em dbs dB, arredonda a ponta das ondas que ainda ficam
    acima (clipe suave de corta dB) e normaliza de novo: para o ouvido o som fica igual de forte (um pouco mais
    "crocante" no metal), mas o master não precisa abaixar o golpe inteiro por causa de um estalo"""
    return fx.p1(apara(fx.limita(fx.p1(x), -dbs, 0.001, solta), corta))


def varrida(y, t, x, dbs, corta, g_db):
    """soma uma varrida (já reamostrada) com o ponto mais forte dela (envelope de 30 ms, depois de domada) em t"""
    x = doma(x, dbs, corta=corta)
    poe(y, t, x, pico(x, 0.03), g_db)


def grave_sem_fase(x, f, o=2):
    """passa-baixa sem atraso de fase (filtra ida e volta): x - grave_sem_fase(x) é exatamente o resto, então dá
    para mexer só no grave e somar de volta sem cancelar nada"""
    return signal.sosfiltfilt(signal.butter(o, f, "lowpass", fs=SR, output="sos"), x)


# ---------------------------------------------------------------------------------------------------------
# cada acontecimento escreve nas faixas: voz, corpo, lâmina (metal), cortes (ar), movimentos (ar), impacto, holograma
# ---------------------------------------------------------------------------------------------------------
def respira(s):
    """fungada curta (a parte mais forte da fungada da gravação), de 0 a ~0,23"""
    x = grav("fungada", 1.47, 1.722, 0.05, 0.012)
    x = velocidade(fx.pa(x, 250, 2), 1.1)
    x = fx.eq(x, 3200, 3.0, 0.9)
    kit.mix(s["voz"], 0.0, doma(x, P["d_suave"], corta=P["c_suave"]), G["fungada"])


def pe(s):
    """o pé desliza (sola de borracha raspando a madeira) e firma no chão no fim"""
    a, b = T["pe"]
    x = grav("deslize", 0.42, 0.42 + (b - a), 0.01, 0.01)
    x = forma(fx.pa(x, 200, 2), [(0, 0.0), (0.05, 0.8), (0.16, 1.0), (b - a - 0.06, 0.7), (b - a, 0.0)])
    kit.mix(s["corpo"], a, doma(x, P["d_suave"], corta=P["c_suave"]), G["deslize"])
    p = fx.pa(grav("passo", 0.86, 1.06, 0.001, 0.08), 120, 2)
    poe(s["corpo"], b, doma(p, P["d_corpo"], corta=P["c_corpo"]), ataque(p, -15), G["pisada"])


def mao(s):
    """a mão fecha no cabo: a luva aperta + rangido curto do couro"""
    tm = T["mao"]
    lv = fx.pa(grav("luva", 12.74, 12.98, 0.002, 0.06), 300, 2)
    poe(s["corpo"], tm, doma(lv, P["d_corpo"], corta=P["c_corpo"]), ataque(lv, -14), G["luva"])
    cr = fx.pa(grav("couro", 0.325, 0.53, 0.002, 0.05), 250, 2)
    poe(s["corpo"], tm + 0.01, doma(cr, P["d_corpo"], corta=P["c_corpo"]), ataque(cr, -14), G["couro"])


def aparece(s):
    """o cabo holográfico acende: varredura digital curta subindo e um "tim" metálico no fim"""
    a, b = T["aparece"]
    h = fx.holo_liga(b - a, 700, 3600, 0.1, 6, peso=0.0)
    kit.mix(s["holo"], a, doma(h, P["d_suave"], corta=P["c_suave"]), G["holo_liga"])
    anel = fx.modos(0.7, [2965, 4130, 5470, 7150], [0.24, 0.17, 0.12, 0.08], [1.0, 0.55, 0.4, 0.25], 0.003)
    kit.mix(s["holo"], b - 0.005, doma(anel, P["d_anel"]), G["tim"])


def saque(s):
    """a lâmina sai da bainha: raspada crescendo e subindo de tom; quando a ponta sai, o "iiing" que fica soando"""
    s0, s1 = T["saque"]
    tp = s1 - 0.008                                         # a ponta sai (o corte do saque começa em 0,82)
    # espada de verdade saindo (577620): raspada que termina num estalo quando a ponta sai, depois o anel; a
    # raspada cresce até a ponta sair e o anel que fica depois sobe um pouco
    x = grav("saque")
    k = estalo(x, 0.15, 0.30)
    x = doma(x, P["d_anel"], corta=P["c_saque"])
    x = forma(x, [(0, 0.3), (k / SR - 0.03, 1.0), (k / SR, 1.0), (k / SR + 0.004, 1.35), (len(x) / SR, 1.35)])
    poe(s["lamina"], tp, x, k, G["saque"])
    # segunda lâmina (788532): raspada curta crescendo no fim do saque e o anel limpo perto de 3 kHz a partir da
    # saída da ponta
    y2 = doma(grav("saque2"), P["d_anel"], corta=P["c_saque"])
    kp = pico(y2, 0.01)
    y2 = forma(y2, [(0, 0.35), (kp / SR, 1.0), (len(y2) / SR, 1.0)])
    poe(s["lamina"], tp - 0.06, y2, kp, G["saque2"])
    # raspada sintética subindo de tom (o "shhh-iii") por baixo
    r = chiado(tp - s0, 2200, 7000, 3.5)
    r = forma(r, [(0, 0.0), (0.03, 0.4), (tp - s0 - 0.02, 1.0), (tp - s0, 0.0)])
    kit.mix(s["lamina"], s0, fx.p1(r), G["chiado"])
    # brilho de energia por cima (o "shing" sintetizado do som antigo, bem mais baixo): é uma lâmina holográfica
    kit.mix(s["holo"], tp - 0.01, doma(fx.shing(1.3), P["d_suave"], corta=P["c_suave"]), G["shing"])


def corte(s, tp, var):
    """um corte: varrida com fio de metal (faca raspando + varrida) e ar (tubo), os dois com o pico em tp, e um
    estalo agudo do fio bem no pico"""
    g = velocidade(grav(var["lam"]), var["vel"])
    varrida(s["lamina"], tp, g, P["d_lam"], P["c_lam"], G["corte_lam"] + var["mais"])
    v = velocidade(grav("vento", *VENTO[var["vento"]], 0.003, 0.02), var["vel_vento"])
    varrida(s["golpes"], tp, v, P["d_vento"], P["c_vento"], G["corte_ar"] + var["mais"])
    n = ns(0.07)
    ck = fx.pa(fx.ruido(n), 4500, 2) * np.exp(-np.arange(n) / SR / 0.012)
    kit.mix(s["golpes"], tp - 0.012, doma(ck, P["d_estalo"], corta=P["c_estalo"]), G["corte_estalo"] + var["mais"])


def golpes(s):
    """o corte do saque e os dois cortes fortes (estes um pouco mais graves e pesados)"""
    corte(s, T["corte0"][1], dict(lam="golpe1", vel=1.05, vento=0, vel_vento=1.0, mais=0))
    (_, p1, _), (_, p2, _) = T["cortes"]
    corte(s, p1, dict(lam="golpe3", vel=0.97, vento=2, vel_vento=0.9, mais=1))
    corte(s, p2, dict(lam="golpe1", vel=0.94, vento=3, vel_vento=0.88, mais=1))


def movimentos(s):
    """giro (com um fio de metal leve), subida e varrida até a pose: varridas de ar mais leves"""
    gp = T["giro"][1]
    v = velocidade(grav("vento", *VENTO[1], 0.003, 0.02), 0.85)
    varrida(s["mov"], gp, v, P["d_vento"], P["c_vento"], G["giro_ar"])
    varrida(s["mov"], gp, velocidade(grav("golpe3"), 1.15), P["d_lam"], P["c_lam"], G["giro_lam"])
    v = velocidade(grav("vento", *VENTO[0], 0.003, 0.02), 1.25)
    varrida(s["mov"], sum(T["subida"]) / 2, v, P["d_vento"], P["c_vento"], G["subida"])
    v = velocidade(grav("vento", *VENTO[2], 0.003, 0.02), 1.05)
    varrida(s["mov"], 3.02, v, P["d_vento"], P["c_vento"], G["varre"])


def roupa(s):
    """roupa na postura alta e estalos de pano quando o golpe para (o corpo trava)"""
    a, b = T["alta"]
    r = fx.pa(grav("roupa", 0.25, 0.58, 0.02, 0.05), 300, 4)       # sem o baque grave da gravação
    poe(s["corpo"], (a + b) / 2, doma(r, P["d_corpo"], corta=P["c_corpo"]), pico(r, 0.02), G["alta"])
    for tp, (de, ate), mais in zip(T["param"], ((0.19, 0.42), (1.02, 1.30), (2.12, 2.44)), (0, 4, 2)):
        x = fx.pa(grav("pano", de, ate, 0.01, 0.06), 300, 2)
        k = estalo(x, 0.03, ate - de - 0.05)
        poe(s["corpo"], tp, doma(x, P["d_corpo"], corta=P["c_corpo"]), k, G["pano"] + mais)


def impacto(s):
    """pose final: o pé firma (3,12), golpe de lâmina (com uma cópia mais grave e longa por baixo, para pesar) e o
    estrondo do tambor de cinema"""
    ti = T["impacto"]
    tb = fx.pa(grav("tambor"), P["pa_tambor"], 2)
    tb = fx.eq(tb, 550, P["corpo_tambor"], 0.8)
    poe(s["impacto"], ti, doma(tb, P["d_tambor"], 0.04, P["c_tambor"]), ataque(tb, -12), G["tambor"])
    lm = grav("lamina")
    poe(s["lamina"], ti, doma(lm, P["d_golpe"], corta=P["c_golpe"]), ataque(lm, -12), G["golpe_lam"])
    lg = velocidade(lm, 0.72)
    poe(s["lamina"], ti, doma(lg, P["d_golpe"], corta=P["c_golpe"]), ataque(lg, -12), G["golpe_grave"])
    p = fx.pa(grav("passo", 0.86, 1.06, 0.001, 0.08), 120, 2)
    poe(s["corpo"], ti - 0.01, doma(p, P["d_corpo"], corta=P["c_corpo"]), ataque(p, -15), G["pe_firma"])


def pancada(x):
    """estrondo: o grave do tambor (abaixo de ~300 Hz) tem picos enormes que o alto-falante do celular nem toca e
    que obrigariam o master a abaixar a pancada inteira; só ele é domado (o pico cai, o corpo fica) e volta mais
    forte, fundo, e os harmônicos dele são somados para aparecer no celular. O resto do tambor passa limpo"""
    gr = grave_sem_fase(x, P["corte_grave"])
    ag = x - gr
    pk = np.abs(gr).max()
    gr = doma(gr, P["doma_grave"], 0.06) * pk * fx.db(P["grave_mais"] - P["doma_grave"])
    return kit.harmonicos(ag + gr, drive=3.0, mistura=P["mistura"])


def silencio(s):
    """pausa (3,18-3,90): tudo o que veio antes some junto com a cauda da pancada (3,24-3,54) e fica em zero; o que
    vem depois (bainha, holograma sumindo, volta) é feito em faixas separadas e só começa em 3,9"""
    t = np.arange(ns(L)) / SR
    u = np.clip((t - 3.24) / 0.3, 0, 1)
    g = np.cos(0.5 * np.pi * u) ** 2
    for c in s:
        s[c] *= g


def embainha(s):
    """a katana sobe e cruza pela frente, desliza para dentro da bainha (crescendo) e encaixa com um clique firme"""
    e0, ee, ec = T["embainha"]
    v = velocidade(grav("vento", *VENTO[3], 0.003, 0.03), 0.72)
    varrida(s["mov"], 4.12, v, P["d_vento"], P["c_vento"], G["mov_bainha"])
    b = grav("bainha")
    k = estalo(b, 0.48, 0.6)                                 # o "toc" do encaixe (~0,544 s)
    b = forma(b, [(0, 0.0), (k / SR - (ec - ee) - 0.02, 0.0), (k / SR - 0.06, P["desliza"]), (k / SR - 0.004,
                  P["desliza"] * 1.3), (k / SR, 1.0), (len(b) / SR, 1.0)])
    poe(s["lamina"], ec, doma(b, P["d_bainha"], corta=P["c_bainha"]), k, G["bainha"])
    c = grav("bainha2", 0.20, 0.80, 0.03, 0.05)              # raspada laqueada + clique seco (~0,459 s)
    kc = estalo(c, 0.2, 0.3)
    poe(s["lamina"], ec, doma(c, P["d_bainha"], corta=P["c_bainha"]), kc, G["bainha2"])
    gu = doma(fx.clique(2400, 0.6, 2.0), P["d_estalo"], corta=P["c_estalo"])   # o metal da guarda batendo
    kit.mix(s["lamina"], ec, gu, G["guarda"])


def some(s):
    """a lâmina holográfica some da ponta para o cabo (brilho descendo, picotado) e o cabo some no fim"""
    a, b = T["some"]
    ec = T["embainha"][2]
    h = forma(fx.holo_desliga(ec - a, 3600, 500, 0.15, 6), [(0, 0.0), (0.006, 1.0), (ec - a, 1.0)])   # sem estalo
    kit.mix(s["holo"], a, doma(h, P["d_suave"], corta=P["c_suave"]), G["some"])
    h = fx.holo_desliga(b - ec - 0.01, 1800, 300, 0.1, 3)
    kit.mix(s["holo"], ec + 0.01, doma(h, P["d_suave"], corta=P["c_suave"]), G["cabo_some"])


def volta(s):
    """a roupa assenta até o fim e o pé direito volta ao lugar (4,46-4,78, passo leve)"""
    a, b = T["volta"]
    r = fx.pa(grav("roupa", 0.06, 0.70, 0.04, 0.12), 300, 4)
    kit.mix(s["corpo"], a, doma(r, P["d_suave"], corta=P["c_suave"]), G["volta_roupa"])
    p = fx.pa(grav("passo", 2.76, 3.06, 0.001, 0.1), 120, 2)
    poe(s["corpo"], 4.78, doma(p, P["d_corpo"], corta=P["c_corpo"]), ataque(p, -15), G["volta_pe"])


# faixas, volume de cada uma na mistura (dB) e nomes para o relatório
NOMES = {0: "voz", 1: "corpo", 2: "lâmina", 3: "cortes (ar)", 4: "movimentos (ar)", 5: "impacto", 6: "holograma"}
CHAVES = {"voz": 0, "corpo": 1, "lamina": 2, "golpes": 3, "mov": 4, "impacto": 5, "holo": 6}
GANHOS = {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.0, 4: 0.0, 5: 0.0, 6: 0.0}


def efeitos():
    fx.semente("samurai")
    # até a pose final (0 - 3,13), terminando na pausa
    s = {c: kit.vazio(L) for c in CHAVES}
    respira(s)
    pe(s)
    mao(s)
    aparece(s)
    saque(s)
    golpes(s)
    movimentos(s)
    roupa(s)
    impacto(s)
    s["impacto"] = pancada(s["impacto"])
    for c in ("corpo", "voz"):
        s[c] = fx.sala(s[c], 0.3, 0.1)
    silencio(s)
    # depois da pausa (3,9 - 5,0)
    d = {c: kit.vazio(L) for c in CHAVES}
    embainha(d)
    some(d)
    volta(d)
    d["corpo"] = fx.sala(d["corpo"], 0.3, 0.1)
    return {CHAVES[c]: s[c] + d[c] for c in CHAVES}


# janelas de cada acontecimento (para conferir o volume de cada um no celular)
JANELAS = [("respira", 0.0, 0.22), ("pe", 0.05, 0.36), ("mao", 0.40, 0.50), ("aparece", 0.50, 0.60),
           ("saque", 0.60, 0.84), ("shiiing", 0.83, 0.88), ("corte0", 0.82, 1.0), ("param1", 1.07, 1.12),
           ("giro", 1.13, 1.43), ("alta", 1.46, 1.60), ("corte1", 1.72, 1.98), ("param2", 2.02, 2.07),
           ("subida", 2.33, 2.47), ("corte2", 2.52, 2.79), ("param3", 2.85, 2.90), ("varre", 2.93, 3.10),
           ("impacto", 3.12, 3.30), ("pausa", 3.60, 3.88), ("embainha", 3.90, 4.30), ("desliza", 4.30, 4.47),
           ("clique", 4.475, 4.55), ("volta", 4.55, 5.0)]


def analise(arq):
    """lê o .ogg gravado e mostra o nível de cada acontecimento no celular (pico de 20 ms e de 100 ms, dBFS e
    relativo à pancada)"""
    yc = kit.celular(fx.ler_ogg(arq))
    niveis = {}
    for jan in (0.02, 0.1):
        n = ns(jan)
        niveis[jan] = 10 * np.log10(np.convolve(yc ** 2, np.ones(n) / n, "same") + 1e-20)
    a, b = ns(T["impacto"]), ns(T["impacto"] + 0.17)
    ref = {jan: e[a:b].max() for jan, e in niveis.items()}
    for nome, a, b in JANELAS:
        v = {jan: e[ns(a):ns(b)].max() for jan, e in niveis.items()}
        print("  %-9s %.2f-%.2f  celular: 20 ms %6.1f dBFS (%+5.1f)   100 ms %6.1f dBFS (%+5.1f)"
              % (nome, a, b, v[0.02], v[0.02] - ref[0.02], v[0.1], v[0.1] - ref[0.1]))


def main():
    can = efeitos()
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
    y = kit.soma(can, GANHOS)
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "samurai")
    arq = kit.grava("samurai", y, alvo=-16.7)
    if "--janelas" in sys.argv:
        analise(arq)


if __name__ == "__main__":
    main()
