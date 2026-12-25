#!/usr/bin/env python3
"""Bandeira: só efeitos, sem música (pedido do jogador: música só em alguns gestos). Gravações reais de pano,
bandeira, terra, cascalho e metal (CC0, Freesound) recortadas e coladas nos tempos da animação, com alguns sons
sintetizados por cima (holograma, roupa, mãos, estrondo grave). Momento a momento (kit.TEMPOS["bandeira"]):
  - 0 - 0,4: antecipa, a mão vai à frente (roupa leve)
  - liga (0,4 - 0,9): a bandeira materializa (holograma subindo, brilhos); a mão fecha na haste (0,56: pegada) e
    sente o peso (baque surdo); o pano se solta aos poucos enquanto aparece; a esquerda pega a haste em 1,0
  - ergue (1,04 - 1,32): whoosh subindo (bastão cortando o ar + varredura) com o pano subindo junto e a roupa
  - 1,32 - 1,52: prepara (o topo vai para a esquerda): pano e ar leves
  - arcos (4, de 1,52 a 2,9): cada arco é uma passada pesada de pano grande (capa/vela de verdade) com o ar da
    haste cortando; o pico de cada passada cai na virada
  - viradas (1,91 / 2,25 / 2,59 / 2,93): estalo forte do pano (estalo de tecido gravado, mais lento para soar como
    pano grande, + estalo sintético curto para ficar seco e alto no celular)
  - 2,9 - 3,12: a haste escorrega pelas mãos frouxas (atrito descendo); 3,12 - 3,26 ergue (ar leve)
  - 3,26 - 3,38: golpe para baixo (whoosh rápido e grave que some um instante antes do chão: o baque fica seco)
  - finca (3,38): o golpe mais forte: baque pesado de metal na terra + "clang" da ponta de metal + estrondo grave
    (sintetizado, com harmônicos para aparecer no celular) + a haste vibrando (metal) + terra, pedra e cascalho
    espirrando e escorrendo + o pano chicoteando com o tranco + joelhos dobrando (roupa)
  - tremula (3,5 - 4,7): bandeira tremulando sozinha no vento (duas gravações: pano pesado de perto + bandeira de
    verdade ao ar livre); mãos soltam a haste (3,5) e vão à cintura (roupa)
  - desliga (4,7 - 5,0): a bandeira some (holograma descendo) e o tremular falha e se apaga junto
  - 5,0 - 5,4: volta à pose parada (roupa leve)
Gravações (tools/emotes/fontes/, todas CC0 1.0, conferidas na página de cada som):
  freesound_711122_capa_asas.mp3       "Large Wings / Superhero Cape Foley" (Cultureshock007): os 4 arcos e o tranco
  freesound_57280_pano_estalos.mp3     "RAH_Flapping_Fabric_3" (_earthbound_): estalos das viradas
  freesound_870602_bandeira_pano.mp3   "Flag Rustle 2, Foley, Med Distance" (CHallSmith): pano tremulando, ergue
  freesound_386796_bandeira_vento.mp3  "flag_flap_3.wav" (RichieMcMullen): bandeira ao vento (tremula)
  freesound_640204_baque_metal_terra.mp3 "Heavy Metal Thud on Ground" (7of9Designs): baque da finca
  freesound_244983_cano_grande.mp3     "ANI Big Pipe Hit" (ani_music): a haste de metal vibrando na finca
  freesound_513694_pedra_chao.mp3      "impact-stone-heavy.wav" (kasparsj): o "crec" de terra e pedra da finca
  freesound_336000_poste_metal.mp3     "Metal Pole Hit" (Ev-Dawg): o "clang" da ponta de metal batendo na finca
  freesound_179341_cascalho.mp3        "Gravel Impacts and Falls.wav" (lolamadeus): terra e cascalho da finca
  freesound_422513_bastao_whoosh.mp3   "Swinging staff whoosh (strong) 04.wav" (Nightflame): ar da haste
Saída: assets/sfx/emotes/bandeira.ogg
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
SR = kit.SR

T = kit.TEMPOS["bandeira"]
L = T["LEN"]
LIGA = T["liga"]                      # (0,4, 0,9)
ERGUE = T["ergue"]                    # (1,04, 1,32)
ARCOS = T["arcos"]                    # 4 x (começo, fim)
VIRADAS = T["viradas"]                # 1,91 / 2,25 / 2,59 / 2,93
FINCA = T["finca"]                    # 3,38
TREMULA = T["tremula"]                # (3,5, 4,7)
DESLIGA = T["desliga"]                # (4,7, 5,0)
PEGA_D, PEGA_E = 0.56, 1.0            # mão direita fecha na haste (0,48-0,58), esquerda pega em 1,0 (bandeira.gd)
DESCE = (2.9, 3.12)                   # desce e a haste escorrega pelas mãos frouxas
SOBE = (3.12, 3.26)                   # ergue para o golpe
GOLPE = 3.26                          # golpe para baixo até a ponta bater no chão (FINCA)
SOLTA = 3.5                           # solta a haste; mãos na cintura até 3,92
VOLTA = (5.0, 5.4)                    # volta à pose parada

CAPA = "freesound_711122_capa_asas.mp3"
ESTALO = "freesound_57280_pano_estalos.mp3"
PANO = "freesound_870602_bandeira_pano.mp3"
VENTO = "freesound_386796_bandeira_vento.mp3"
BAQUE = "freesound_640204_baque_metal_terra.mp3"
CANO = "freesound_244983_cano_grande.mp3"
CASCALHO = "freesound_179341_cascalho.mp3"
PEDRA = "freesound_513694_pedra_chao.mp3"
POSTE = "freesound_336000_poste_metal.mp3"
BASTAO = "freesound_422513_bastao_whoosh.mp3"

# passadas de capa (trechos da gravação 711122): cada uma junta ar por ~0,2-0,35 s e bate no fim
PASSADAS = [(11.74, 12.46), (14.56, 15.44), (17.52, 18.34), (9.56, 10.30)]
# estalos de pano (gravação 57280): instante do estalo (o pico do agudo fica perto daqui)
ESTALOS = [35.632, 9.592, 0.180, 29.410]


# ---------------------------------------------------------------------------------------------------------
# utilidades
# ---------------------------------------------------------------------------------------------------------
def velocidade(x, r):
    """muda a velocidade (e o tom) por reamostragem: r < 1 = mais lento e mais grave (pano maior)"""
    if abs(r - 1.0) < 1e-6:
        return np.asarray(x, float).copy()
    fr = Fraction(1.0 / r).limit_denominator(48)
    return signal.resample_poly(x, fr.numerator, fr.denominator)


def envelope(x, passo=0.004, lo=None, hi=None):
    z = x
    if lo and hi:
        z = fx.pf(x, lo, hi, 2)
    elif lo:
        z = fx.pa(x, lo, 2)
    F = max(1, int(passo * SR))
    n = len(z) // F
    return np.sqrt(np.mean(z[:n * F].reshape(n, F) ** 2, axis=1) + 1e-20)


def pico(x, lo=300.0, hi=6000.0, passo=0.004):
    """instante (s) do ponto mais forte na faixa lo-hi (o que o celular toca)"""
    return (np.argmax(envelope(x, passo, lo, hi)) + 0.5) * passo


def ataque(x, limiar=0.3, passo=0.001):
    """instante (s) em que o golpe começa de verdade: o envelope passa de `limiar` x o máximo"""
    e = envelope(x, passo)
    return int(np.argmax(e > limiar * e.max())) * passo


def coloca(y, t, s, ref=0.0, g_db=0.0):
    """soma s em y com o instante `ref` de s (s) caindo em t"""
    return kit.mix(y, t - ref, s, g_db)


def norm(x):
    return fx.p1(np.asarray(x, float))


def doma(x, reducao_db):
    """baixa só os picos (limitador com antecipação) em reducao_db: o golpe continua forte no ouvido, mas sobra
    espaço para o volume geral (estalos e baques são picos muito curtos)"""
    p = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
    return fx.limita(x, p - reducao_db, 0.002, 0.05)


def presenca(x, corte=140.0, grave=-5.0, ganho=5.0, f=2400.0, brilho=2.0):
    """equaliza para o alto-falante do celular: tira o grave que ele não toca (só embola e gasta volume), baixa a
    região de 150-300 Hz (prateleira), realça a presença (f) e um pouco do brilho do tecido"""
    x = fx.eq(fx.pa(x, corte, 2), 300.0, grave, 0.7, "graves")
    x = fx.eq(x, f, ganho, 0.7)
    return fx.eq(x, 6000.0, brilho, 0.7, "agudos")


def picota(x, t0, t1, bloco=0.012):
    """apaga x em blocos aleatórios cada vez mais frequentes entre t0 e t1 (o holograma falhando até sumir)"""
    n = len(x)
    B = fx.ns(bloco)
    nb = n // B + 1
    tb = np.arange(nb) * B / SR
    prob = np.clip((t1 - tb) / max(t1 - t0, 1e-3), 0.0, 1.0) ** 1.3
    g = (fx.rng.random(nb) < prob).astype(float)
    g[tb < t0] = 1.0
    g = fx.pb(g.repeat(B)[:n], 180, 1)
    return x * np.clip(g, 0, 1) * (1.0 - fx.suave((np.arange(n) / SR - t0) / (t1 - t0)) ** 3)


# ---------------------------------------------------------------------------------------------------------
# sons sintetizados
# ---------------------------------------------------------------------------------------------------------
def estrondo(d=1.1, f0=120.0, f1=44.0):
    """estrondo grave da finca: tom caindo de f0 a f1 com saturação (harmônicos que o celular toca) e cauda"""
    t = fx.eixo(d)
    f = f1 + (f0 - f1) * np.exp(-t / 0.07)
    c = np.sin(fx.fase(f)) * np.exp(-t / 0.3) * fx.suave(t / 0.0015)
    c = fx.satura(1.6 * c, 2.2) * np.exp(-t / 0.5)
    sopro = fx.pb(fx.ruido(len(t)), 260, 2) * np.exp(-t / 0.12)
    return norm((norm(c) + 0.35 * norm(sopro)) * fx.suave((d - t) / 0.25))


def estalo_seco(d=0.09):
    """estalo curto de tecido esticando de uma vez (deixa o estalo gravado mais seco e alto)"""
    n = fx.ns(d)
    t = fx.eixo(d)
    cr = fx.pf(fx.ruido(n), 1200, 7500, 2) * np.exp(-t / 0.006)
    corpo = fx.pf(fx.ruido(n), 350, 1600, 2) * np.exp(-t / 0.018)
    return norm((norm(cr) + 0.6 * norm(corpo)) * fx.suave(t / 0.0006))


def atrito(d):
    """mãos frouxas escorregando pela haste: chiado em faixa descendo, com o "agarra-solta" da pele"""
    n = fx.ns(d)
    t = fx.eixo(d)
    u = t / d
    src = fx.ruido(n)
    fc = 3400.0 - 1700.0 * u
    z = fx.svf(src, fc, 2.6, "pf") + 0.45 * fx.pf(src, 1800, 7000, 2)
    gruda = 0.55 + 0.45 * np.abs(fx.lento(n, 90))
    env = fx.suave(u / 0.12) * fx.suave((1 - u) / 0.3)
    return norm(z * gruda * env)


def pegada(forca=1.0):
    """mão fechando na haste: baque curto da palma + toquinho do metal"""
    y = fx.coldre_couro(forca)
    kit.mix(y, 0.002, fx.clique(2300, 0.4, 2.0)[:len(y)], -9)
    return norm(y) * forca


def peso():
    """a bandeira "pesa" na mão: baque surdo bem curto"""
    t = fx.eixo(0.25)
    b = np.sin(fx.fase(95 + 110 * np.exp(-t / 0.02))) * np.exp(-t / 0.06) * fx.suave(t / 0.003)
    return norm(fx.satura(b, 1.8))


# ---------------------------------------------------------------------------------------------------------
# partes do som
# ---------------------------------------------------------------------------------------------------------
def holograma():
    y = kit.vazio(L)
    a, b = LIGA
    branco = [fx.hz(x) for x in ("C6", "E6", "G6", "B6")]                   # brilhos frios, sem tom de música
    coloca(y, a + 0.02, fx.holo_liga(b - a - 0.08, 190, 2500, 0.45, 16, notas=branco, peso=0.3), 0, 0)
    a, b = DESLIGA
    coloca(y, a, fx.holo_desliga(b - a, 2600, 160, 0.4, 10), 0, 0)
    return y


def pano_aparece():
    """o pano se solta enquanto a bandeira materializa e sobe com o ergue"""
    y = kit.vazio(L)
    x = norm(fx.trecho(PANO, 3.20, 3.95, 0.25, 0.15))                      # duas sacudidas leves
    t = np.arange(len(x)) / SR
    coloca(y, 0.62, x * np.clip((t / 0.4), 0, 1), 0, -14)
    e0, e1 = ERGUE
    x = norm(fx.trecho(PANO, 4.38, 4.80, 0.06, 0.12))                      # o pano sobe junto
    coloca(y, e0 + 0.06, x, 0, -9)
    x = norm(fx.trecho(PANO, 6.22, 6.62, 0.03, 0.15))                      # prepara: o topo vai para a esquerda
    coloca(y, ERGUE[1] + 0.04, x, 0, -10)
    return doma(presenca(y, 160, -4.0, 4.0), 9.0)


def ar():
    """ar cortado pela haste: ergue (subindo), cada arco (no meio do arco) e o golpe final"""
    y = kit.vazio(L)
    w = norm(fx.pa(fx.trecho(BASTAO, 0.0, 0.31, 0.003, 0.05), 150, 2))
    e0, e1 = ERGUE
    lento = velocidade(w, 0.68)                                           # haste grande subindo
    coloca(y, (e0 + e1) / 2 + 0.03, lento, pico(lento), -6)
    coloca(y, e0, fx.whoosh(e1 - e0 + 0.08, 0.6, 260, 2800, 1.8, peso=0.3), 0, -10)
    for k, (a, b) in enumerate(ARCOS):
        s = velocidade(w, 0.74 - 0.03 * k)                                # passadas grandes (mais grave no fim)
        coloca(y, a + 0.55 * (b - a), s, pico(s), -8)
        coloca(y, a, fx.whoosh(b - a + 0.06, 0.62, 380, 2400 - 150 * k, 1.5, peso=0.2), 0, -12)
    a, b = SOBE
    coloca(y, a, fx.whoosh(b - a + 0.05, 0.6, 400, 2200, 2.0), 0, -12)
    g = kit.vazio(L)                                                      # golpe para baixo: rápido e pesado
    s = velocidade(w, 0.85)
    coloca(g, FINCA - 0.015, s, pico(s), -12)
    coloca(g, GOLPE - 0.02, fx.whoosh(FINCA - GOLPE + 0.03, 0.8, 1800, 220, 1.6, peso=0.4), 0, -13)
    t = np.arange(len(g)) / SR                                            # o ar some um instante antes do impacto
    y += g * np.clip((FINCA + 0.002 - t) / 0.022, 0.0, 1.0)                # (o baque fica mais seco e maior)
    return doma(y, 4.0)


def arcos():
    """as 4 passadas pesadas de pano grande; o pico de cada uma cai na virada"""
    y = kit.vazio(L)
    for k, ((a, b), tv, (de, ate)) in enumerate(zip(ARCOS, VIRADAS, PASSADAS)):
        x = norm(velocidade(fx.trecho(CAPA, de, ate, 0.03, 0.08), 0.92))
        coloca(y, tv, x, pico(x), -2 + 0.7 * k + (1.5 if k == 2 else 0.0))
    return doma(presenca(y, 150, -6.0, 8.0, 2400, 4.0), 8.0)


def estalos():
    """estalo forte do pano em cada virada; os 4 estalos são igualados pelo volume do agudo (não pelo pico)"""
    y = kit.vazio(L)
    for k, (tv, te) in enumerate(zip(VIRADAS, ESTALOS)):
        x = fx.trecho(ESTALO, te - 0.035, te + 0.2, 0.008, 0.06)
        x = velocidade(fx.pa(fx.pa(x, 380, 2), 380, 2), 0.86)               # pano maior; o grave fica com os arcos
        p = pico(x, 2000, 9000, 0.002)
        i = int(max(p - 0.01, 0.0) * SR)
        x = x * 0.06 / (np.sqrt(np.mean(fx.pa(x, 1500, 2)[i:i + fx.ns(0.07)] ** 2)) + 1e-12)
        coloca(y, tv, x, p, -1 + (2.0 if k == 2 else 0.0))                   # o 3º estalo é mais fino: +2 dB
        coloca(y, tv, estalo_seco(), 0.0005, -8)
    return doma(fx.eq(y, 3000, 2.5, 0.9), 12.0)


def finca():
    """a haste fincada na terra: o golpe mais forte do gesto. As camadas entram com poucos ms de diferença (soa
    mais natural e os picos não se somam)"""
    y = kit.vazio(L)
    x = velocidade(fx.trecho(BAQUE, 0.14, 0.75, 0.002, 0.1), 0.9)           # baque de metal na terra (mais pesado)
    x = fx.eq(fx.pa(x, 90, 2), 260, -6.0, 0.7, "graves")
    x = norm(fx.eq(fx.eq(x, 1400, 6.0, 0.8), 3500, 3.0, 1.0))
    coloca(y, FINCA, x, ataque(x), 0)
    x = norm(fx.eq(fx.pa(fx.trecho(PEDRA, 0.125, 0.80, 0.002, 0.15), 150, 2), 2000, 4.0, 0.8))  # "crec"
    coloca(y, FINCA + 0.004, x, ataque(x), -2)
    x = norm(velocidade(fx.trecho(CANO, 0.0, 1.0, 0.0005, 0.25), 0.94))  # a haste vibrando
    coloca(y, FINCA + 0.006, x, ataque(x), 0)
    x = norm(velocidade(fx.trecho(POSTE, 0.015, 0.40, 0.001, 0.12), 0.8))  # "clang" da ponta de metal
    coloca(y, FINCA + 0.002, x, ataque(x), -5)
    x = norm(fx.pa(fx.trecho(CASCALHO, 0.44, 2.05, 0.002, 0.5), 250, 2))    # terra e cascalho espirrando e escorrendo
    coloca(y, FINCA + 0.012, x, ataque(x), -2)
    coloca(y, FINCA + 0.03, fx.pedrinhas(0.7, 14), 0, -14)
    b = kit.vazio(L)                                                       # estrondo grave (com harmônicos)
    coloca(b, FINCA, estrondo(), 0.0, 0)
    b = doma(kit.harmonicos(b, drive=2.5, mistura=0.7), 4.0)
    y = fx.eq(fx.pa(y + b * fx.db(-10), 90, 2), 180, -4.0, 0.7, "graves")
    return fx.satura(norm(doma(y, 8.0)), 2.5)                             # denso e alto sem pico (soa maior)


def pano_tranco():
    """com o tranco da finca o pano chicoteia uma vez e assenta"""
    y = kit.vazio(L)
    x = norm(velocidade(fx.trecho(CAPA, 20.30, 20.78, 0.004, 0.12), 0.9))
    coloca(y, FINCA + 0.05, x, ataque(x), -6)
    return presenca(y, 140, -5.0, 5.0)


def tremula():
    """bandeira tremulando sozinha no vento, apagando junto com o holograma"""
    a, b = TREMULA
    d0, d1 = DESLIGA
    y = kit.vazio(L)
    perto = norm(fx.trecho(PANO, 4.15, 5.80, 0.15, 0.1))
    longe = norm(fx.trecho(VENTO, 4.30, 5.95, 0.15, 0.1))
    z = kit.vazio(L)
    coloca(z, a - 0.08, perto, 0, -3)
    coloca(z, a - 0.08, longe, 0, -6)
    t = np.arange(len(z)) / SR
    z *= np.clip((t - (a - 0.08)) / 0.25, 0, 1)
    z = picota(z, d0, d1)
    y += doma(presenca(z, 160, -3.0, 3.0), 6.0)
    return y


def corpo():
    """roupa, mãos e pés: cada movimento do corpo"""
    y = kit.vazio(L)
    coloca(y, 0.04, fx.roupa(0.38, 0.9, pico=0.5), 0, -9)                  # antecipa: a mão vai à frente
    coloca(y, PEGA_D, pegada(0.9), 0.004, -5)                              # direita fecha na haste
    coloca(y, PEGA_D + 0.03, peso(), 0, -12)                               # sente o peso
    coloca(y, 0.84, fx.roupa(0.2, 0.7, pico=0.6), 0, -13)                  # traz a haste para o meio
    coloca(y, PEGA_E, pegada(1.0), 0.004, -4)                              # esquerda pega a haste
    e0, e1 = ERGUE
    coloca(y, e0 - 0.03, fx.roupa(e1 - e0 + 0.06, 1.0, 1.1, pico=0.55), 0, -9)
    for a, b in ARCOS:                                                    # tronco e braços acompanham os arcos
        coloca(y, a - 0.02, fx.roupa(b - a + 0.04, 0.9, pico=0.5), 0, -13)
    a, b = DESCE
    coloca(y, a + 0.01, atrito(b - a), 0, -10)                             # a haste escorrega pelas mãos
    coloca(y, GOLPE - 0.04, fx.roupa(0.2, 1.1, 1.2, pico=0.7), 0, -13)     # golpe: o corpo vem junto
    coloca(y, FINCA + 0.01, fx.roupa(0.2, 1.0, 0.9, pico=0.15), 0, -9)     # joelhos dobram
    coloca(y, FINCA + 0.005, fx.toque_pe(1.0), 0, -14)
    coloca(y, SOLTA, fx.clique(2600, 0.3, 1.5), 0, -20)                    # solta a haste
    coloca(y, SOLTA + 0.08, fx.roupa(0.42, 0.8, pico=0.5), 0, -13)         # mãos na cintura
    coloca(y, 4.15, fx.roupa(0.3, 0.5, pico=0.5), 0, -20)                  # aceno
    a, b = VOLTA
    coloca(y, a, fx.roupa(b - a, 0.8, pico=0.4), 0, -9)                    # volta à pose parada
    return y


# volume de cada parte na mistura (dB) e nomes para o relatório
GANHOS = {0: -8.0, 1: 8.0, 2: 0.0, 3: -1.5, 4: 7.0, 5: -5.0, 6: 3.0, 7: 3.0, 8: 0.0}
NOMES = {0: "holograma", 1: "pano aparece", 2: "ar/whoosh", 3: "arcos", 4: "estalos", 5: "finca",
         6: "pano tranco", 7: "tremula", 8: "corpo"}


def partes():
    fx.semente("bandeira")
    return {0: holograma(), 1: pano_aparece(), 2: ar(), 3: arcos(), 4: estalos(), 5: finca(), 6: pano_tranco(),
            7: tremula(), 8: corpo()}


def main():
    can = partes()
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
    y = kit.soma(can, GANHOS)
    y = fx.sala(y, 0.35, 0.12)                                             # um pouco de ambiente (não fica seco)
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "bandeira")
    kit.grava("bandeira", y, alvo=-15.0)


if __name__ == "__main__":
    main()
