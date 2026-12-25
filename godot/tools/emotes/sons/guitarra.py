#!/usr/bin/env python3
"""Solo de Guitarra: rock de verdade com bateria Power, guitarra distorcida de base, baixo palhetado dobrando o riff,
guitarra overdrive no solo e microfonia no acorde final. Riff e solo originais, em mi menor, 120 BPM (batida 0 na
1ª palhetada, 0,7 s; batidas em 0,7 + 0,5*k). Momento a momento:
  - 0 - 0,36: as mãos vão para a guitarra e os joelhos dobram (roupa), bumbo leve e pedal do chimbal no
    agachamento (0,22); quase silêncio de expectativa
  - pulo (0,36 - 0,62): a guitarra aparece (holograma) e a microfonia do amplificador cresce subindo de si para
    mi; a caixa e os tons fazem a virada de entrada em quiálteras (a última batida cai no toque dos pés, 0,62); a
    microfonia some 10 ms antes da pancada (respiro, para a pancada saltar)
  - 0,7: PANCADA de entrada: power chord de mi aberto + bumbo + prato + baixo
  - riff (0,7 - 2,7): acorde aberto e acentuado em cada batida (a cabeça bate junto), colcheias abafadas
    (palm mute) no meio, com galope de semicolcheias; o baixo sobe mi-fá# e o acorde sobe para sol em 1,7
    (troca, prato 2), que soa com um tremido de alavanca, desce por fá# e volta ao mi em 2,2; virada curta de
    caixa até o solo
  - deslize (2,55 - 2,72): a guitarra solo desliza de casa em casa até o ré e, em 2,7 (solo, prato), palheta o ré
    e puxa a corda até o mi (bend) com vibrato
  - trinado (3,0 - 4,0): trinado de verdade em fusas (16 notas por segundo, palhetada alternada) com vibrato;
    nos acentos (3,2 / 3,7) palhetada forte, o trinado sobe uma terça (mi-fá#, sol-lá, si-dó) e a banda bate
    junto (bumbo + caixa + prato); a base só dá golpes curtos nas batidas (mi - dó - ré) e abafadas no
    contratempo, deixando o solo na frente
  - 4,0 - 4,2: descida rápida lá-sol-mi-ré (a mão esquerda volta pelo braço)
  - moinho (4,2 - 4,6): um power chord em cada ponto do moinho (sol, lá, si, dó, ré, subindo em crescendo,
    palhetados com arpejo de 0,015 s), baixo dobrando, bumbo e tons descendo em cada golpe
  - 4,7: ACORDE FINAL de mi cheio (o golpe mais forte): dois pratos, dois bumbos, caixa, baixo; a microfonia bate
    junto, recua e cresce de dentro do acorde até o chifrinho (5,0), onde ela e o acorde ganham vibrato
  - desliga (5,2 - 5,54): o holograma some e leva a música junto: acorde, baixo e microfonia caem uma oitava
    (como uma alavanca descendo) e se apagam; o prato é abafado
  - passos (5,52 - 5,89): pés fechando, bem leves (toque no chão em 5,7 e 5,89)
Saída: assets/sfx/emotes/guitarra.ogg
"""
import sys
import os
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
import kit  # noqa: E402
fx = kit.fx

T = kit.TEMPOS["guitarra"]
L = T["LEN"]                          # 6,0 s
B0 = T["base"]                        # 0,7: 1ª palhetada forte (batida 0)
BT = 60.0 / T["bpm"]                  # 0,5 s
ST = BT / 4                           # semicolcheia (0,125 s)
FUSA = BT / 8                         # fusa (0,0625 s): nota do trinado
CRUZA = T["cruza"]                    # a palheta cruza as cordas em ~0,01 s
AGACHA = T["agacha"]                  # 0,22
P0, PCHAO, PFUNDO = T["pulo"]         # 0,36 sai do chão, 0,62 toca o chão, 0,8 fundo
LIGA0, LIGA1 = T["liga"]              # 0,4 - 0,7 guitarra aparece
SOBE, VOLTA = T["troca"]              # 1,7 acorde sobe, 2,2 volta
DZ0, DZ1 = T["deslize"]               # 2,55 - 2,72
SOLO = T["solo"]                      # 2,7
TR0, TR1 = T["trinado"]               # 3,0 - 4,0
AC1, AC2 = T["acentos"]               # 3,2 / 3,7
MOINHO = T["moinho"]                  # 4,2 começo, 4,3 embaixo, 4,42 atrás, 4,52 no alto, 4,6 na frente
FINAL = T["acorde"]                   # 4,7
DS0, DS1 = T["desliga"]               # 5,2 - 5,54

# canais
GB, GM, S1, S2, BX, MF, BAT = 0, 1, 2, 3, 4, 5, 9
BUMBO = 10                            # rótulo do stem do bumbo (tocado à parte, no canal 9 de outro Musica)
FAIXA = 12                            # faixa do pitch bend (semitons) nos canais com alavanca/deslize
SEMI = 8192 / FAIXA                   # unidades de bend por semitom

# power chords (tônica, quinta, oitava) e o mi cheio do final
E5 = ["E2", "B2", "E3"]
G5 = ["G2", "D3", "G3"]
A5 = ["A2", "E3", "A3"]
B5 = ["B2", "F#3", "B3"]
C5 = ["C3", "G3", "C4"]
D5 = ["D3", "A3", "D4"]
E5_CHEIO = ["E2", "B2", "E3", "B3", "E4"]

# atraso do ataque das amostras do baixo palhetado (ms até -12 dB do pico, medido nota por nota no FluidR3): o
# baixo entra adiantado por (atraso - 12 ms) para o ataque cair junto com o bumbo e a guitarra
ATRASO_BX = {"E1": 19, "F1": 27, "F#1": 25, "G1": 27, "G#1": 25, "A1": 48, "A#1": 46, "B1": 29, "C2": 28,
             "C#2": 26, "D2": 39, "D#2": 37, "E2": 29}

rng = np.random.default_rng(20260517)


def pos(c, k):
    """compasso c (0, 1, 2), semicolcheia k (0-15)"""
    return B0 + c * 4 * BT + k * ST


def hum(t, ms=6.0):
    """humaniza o tempo de uma nota que não é acento de sincronia (± ms)"""
    return t + rng.uniform(-ms, ms) / 1000.0


def hv(v, d=6):
    return int(np.clip(v + rng.integers(-d, d + 1), 1, 127))


def faixa_bend(m, canal, semitons=FAIXA, t=0.0):
    """faixa do pitch bend (RPN 0) em semitons"""
    for num, val in ((101, 0), (100, 0), (6, semitons), (38, 0), (101, 127), (100, 127)):
        m.cc(canal, t, num, val, pri=1)


def palhetada(m, canal, t, dur, notas, vel, arpejo=0.01, desce=True):
    """acorde palhetado: as cordas soam uma depois da outra (para baixo: grave -> agudo), a última corda um pouco
    mais fraca; todas param juntas em t + dur (a próxima palhetada abafa)"""
    ordem = list(notas) if desce else list(notas)[::-1]
    for i, k in enumerate(ordem):
        ti = t + i * arpejo
        m.n(canal, ti, max(0.02, t + dur - ti), k, vel - 3 * i)


def baixo(m, t, dur, nm, vel):
    """nota do baixo com o adiantamento da amostra (ver ATRASO_BX)"""
    adi = max(0.0, ATRASO_BX.get(nm, 25) - 12) / 1000.0
    m.n(BX, t - adi, dur + adi, nm, vel)


def bend_st(m, canal, t, st):
    m.bend(canal, t, st * SEMI)


def grade(a, b, passo=FUSA, folga=0.6):
    """tempos das notas de a até b: a primeira exatamente em a, as outras na grade de fusas presa às batidas
    (nenhuma nota mais curta que folga*passo)"""
    ts = [a]
    t = B0 + np.ceil((a + folga * passo - B0) / passo - 1e-9) * passo
    while t < b - 0.3 * passo:
        ts.append(t)
        t += passo
    return ts


def perto(t, ts, tol=1e-6):
    return any(abs(t - x) < tol for x in ts)


def deslize(m, canal, t0, t1, ate):
    """deslize de casa em casa: o bend sobe um semitom por vez (0 -> ate) entre t0 e t1, acelerando"""
    for i in range(1, ate + 1):
        u = i / ate
        bend_st(m, canal, t0 + (t1 - t0) * u ** 0.8, i)


def vibrato_em(m, canal, t0, t1, base, prof, freq=6.0, entra=0.08, solta=False):
    """vibrato de guitarra em volta de 'base' semitons: a corda é empurrada para cima (prof semitons) ou, numa
    nota puxada (solta=True), solta um pouco e volta"""
    n = max(2, int((t1 - t0) * 120))
    for i in range(n + 1):
        tt = t0 + (t1 - t0) * i / n
        a = min(1.0, (tt - t0) / max(entra, 1e-3))
        w = 0.5 - 0.5 * np.cos(2 * np.pi * freq * (tt - t0))
        bend_st(m, canal, tt, base - prof * a * w if solta else base + prof * a * w)


def queda(m, canal):
    """o holograma desliga: a alavanca desce uma oitava acelerando e o som se apaga (segura um pouco e some)"""
    n = 32
    for i in range(n + 1):
        u = i / n
        bend_st(m, canal, DS0 + (DS1 - DS0) * u, -FAIXA * u ** 1.7)
    m.expressao(canal, DS0, DS0 + 0.4 * (DS1 - DS0), 127, 104, passos=8)
    m.expressao(canal, DS0 + 0.42 * (DS1 - DS0), DS1, 104, 0, passos=14)


def musica():
    m = kit.Musica(bpm=T["bpm"], inicio=B0)
    m.bateria("power", volume=112, reverb=24)
    m.instrumento(GB, "guitarra_distorcida", volume=104, reverb=26, pan=64)
    m.instrumento(GM, "guitarra_distorcida", volume=104, reverb=14, pan=64)
    m.instrumento(S1, "guitarra_overdrive", volume=110, reverb=44, chorus=10)
    m.instrumento(S2, "guitarra_overdrive", volume=110, reverb=44, chorus=10)
    m.instrumento(BX, "baixo_palheta", volume=112, reverb=10)
    m.instrumento(MF, "guitarra_microfonia", volume=104, reverb=40)
    for c in (GB, S1, S2, BX, MF):
        faixa_bend(m, c)

    # ---------- entrada: microfonia subindo durante o pulo (si -> mi); some 10 ms antes da pancada (respiro) ----
    m.cc(MF, 0.0, 11, 0)
    m.n(MF, P0, B0 - P0 - 0.008, "E5", 112)
    bend_st(m, MF, P0, -5)
    m.bend_curva(MF, P0 + 0.06, B0 - 0.045, -5 * SEMI, 0, passos=30, forma="suave")
    m.expressao(MF, P0, P0 + 0.12, 0, 88, passos=10)
    m.expressao(MF, P0 + 0.13, B0 - 0.04, 88, 116, passos=12)
    m.expressao(MF, B0 - 0.035, B0 - 0.01, 116, 0, passos=5)

    # ---------- riff (compasso 0): acento aberto em cada batida, abafadas no meio ----------
    # (semicolcheia, aberto?, notas, força)
    riff = [(0, True, E5, 127), (2, False, ["E2", "B2"], 104), (3, False, ["E2", "B2"], 96),
            (4, True, E5, 120), (6, False, ["E2", "B2"], 104), (7, False, ["F#2"], 100),
            (8, True, G5, 127), (11, False, ["F#2"], 100),
            (12, True, E5, 122), (14, False, ["E2", "B2"], 104), (15, False, ["E2", "B2"], 110)]
    for i, (k, aberto, notas, v) in enumerate(riff):
        t = pos(0, k)
        prox = pos(0, riff[i + 1][0]) if i + 1 < len(riff) else SOLO
        if aberto:
            palhetada(m, GB, t, prox - t - 0.006, notas, v, arpejo=CRUZA / 2)
        else:
            palhetada(m, GM, hum(t, 4), 0.1, notas, hv(v, 4), arpejo=0.004)
    # baixo dobrando o riff
    for k, nm, d, v in [(0, "E1", 2, 122), (2, "E1", 1, 104), (3, "E1", 1, 98), (4, "E1", 2, 118),
                        (6, "E1", 1, 104), (7, "F#1", 1, 104), (8, "G1", 3, 124), (11, "F#1", 1, 104),
                        (12, "E1", 2, 120), (14, "E1", 1, 104), (15, "E1", 1, 110)]:
        t = pos(0, k)
        baixo(m, t if k % 4 == 0 else hum(t, 4), d * ST * 0.9, nm, v if k % 4 == 0 else hv(v, 4))

    # ---------- compasso 1 (solo): golpe curto em cada batida (forte nos acentos), abafada no contratempo e
    # espaço para o solo; baixo em colcheias ----------
    for t, ac, mu, v in ((SOLO, E5, ["E2", "B2"], 118), (AC1, C5, ["C3", "G3"], 127), (AC2, D5, ["D3", "A3"], 127)):
        palhetada(m, GB, t, BT / 2 - 0.03, ac, v, arpejo=CRUZA / 2)
        palhetada(m, GM, hum(t + BT / 2, 4), 0.1, mu, hv(98, 4), arpejo=0.004)
    # troca: o sol soando ganha um tremido de alavanca antes de voltar ao mi
    vibrato_em(m, GB, SOBE + 0.12, SOBE + 0.36, 0.0, 0.2, freq=6.5, entra=0.1)
    bend_st(m, GB, SOBE + 0.375, 0)
    for t, nm, v in ((SOLO, "E1", 122), (SOLO + BT / 2, "E1", 104), (AC1, "C2", 126), (AC1 + BT / 2, "C2", 106),
                     (AC2, "D2", 126), (AC2 + BT / 2, "D2", 106)):
        baixo(m, t, BT / 2 * 0.88, nm, v)

    # ---------- moinho: um power chord em cada ponto, subindo (sol lá si dó ré) ----------
    for i, (t, ac, nb) in enumerate(zip(MOINHO, (G5, A5, B5, C5, D5), ("G1", "A1", "B1", "C2", "D2"))):
        prox = MOINHO[i + 1] if i + 1 < len(MOINHO) else FINAL
        palhetada(m, GB, t, min(0.085, prox - t - 0.012), ac, (104, 108, 112, 116, 121)[i], arpejo=0.015)
        baixo(m, t, prox - t - 0.012, nb, (108, 111, 114, 118, 122)[i])

    # ---------- acorde final + microfonia; o holograma leva tudo (alavanca descendo) ----------
    palhetada(m, GB, FINAL, DS1 - FINAL + 0.02, E5_CHEIO, 127, arpejo=0.008)
    baixo(m, FINAL, DS1 - FINAL + 0.02, "E1", 127)
    m.cc(MF, FINAL - 0.01, 11, 118)                    # a nota de cima do acorde, que vira microfonia:
    m.n(MF, FINAL, DS1 - FINAL + 0.01, "E5", 122)      # bate junto, recua e cresce até o chifrinho (5,0)
    m.expressao(MF, FINAL + 0.02, FINAL + 0.1, 118, 84, passos=6)
    m.expressao(MF, FINAL + 0.12, 5.0, 84, 127, passos=20)
    vibrato_em(m, MF, 5.0, DS0, 0.0, 0.35, freq=5.5, entra=0.12)
    vibrato_em(m, GB, 5.0, DS0, 0.0, 0.22, freq=6.0, entra=0.1)     # chifrinho: tremido de alavanca no acorde
    for c in (GB, BX, MF):
        queda(m, c)
    m.expressao(BAT, DS0, DS1, 127, 0, passos=20)       # o prato é abafado junto

    # ---------- solo ----------
    # deslize de casa em casa (lá -> ré) e, no solo, ré palhetado e puxado até o mi, com vibrato
    m.n(S1, DZ0, SOLO - DZ0, "A4", 96)
    deslize(m, S1, DZ0 + 0.015, SOLO - 0.02, 5)
    m.expressao(S1, DZ0 + 0.02, SOLO - 0.005, 112, 80, passos=10)   # a corda perde força no deslize
    bend_st(m, S1, SOLO + 0.15, 0)                     # volta a alavanca depois da cauda do deslize
    m.cc(S1, SOLO + 0.16, 11, 127)
    m.n(S2, SOLO, TR0 - SOLO, "D5", 124)
    m.bend_curva(S2, SOLO + 0.015, SOLO + 0.1, 0, 2 * SEMI, passos=16, forma="suave")
    vibrato_em(m, S2, SOLO + 0.12, TR0 - 0.005, 2.0, 0.4, freq=6.0, entra=0.06, solta=True)
    bend_st(m, S2, AC2, 0)
    # trinado em fusas (palhetada alternada), vibrato de 6 Hz, sobe uma terça em cada acento
    trechos = [(TR0, AC1, "E5", "F#5"), (AC1, AC2, "G5", "A5"), (AC2, TR1, "B5", "C6")]
    for a, b, n1, n2 in trechos:
        notas = grade(a, b)
        acentuado = perto(a, (AC1, AC2))
        for i, t in enumerate(notas):
            fim = notas[i + 1] if i + 1 < len(notas) else b
            desce = (i % 2 == 0)                       # palhetada para baixo: nota de baixo do trinado, mais forte
            v = 127 if (i == 0 and acentuado) else hv(108 if desce else 94, 4)
            m.n(S1, t if i == 0 else hum(t, 2.5), fim - t + 0.004, n1 if desce else n2, v)
        if acentuado:                                  # o acento entra puxado de meio tom abaixo
            bend_st(m, S1, a - 0.002, -1)
            m.bend_curva(S1, a + 0.004, a + 0.045, -SEMI, 0, passos=8, forma="suave")
            vibrato_em(m, S1, a + 0.05, b - 0.01, 0.0, 0.28, freq=6.0, entra=0.2)
        else:
            vibrato_em(m, S1, a + 0.02, b - 0.01, 0.0, 0.22, freq=6.0, entra=0.15)
    bend_st(m, S1, TR1 + 0.002, 0)
    # descida rápida até o moinho
    for i, nm in enumerate(("A5", "G5", "E5", "D5")):
        t = TR1 + i * 0.05
        m.n(S2, t if i == 0 else hum(t, 2), 0.055, nm, 112 - 4 * i)

    # ---------- bateria (kit Power); o bumbo vai num Musica à parte para virar um stem só dele ----------
    mb = kit.Musica(bpm=T["bpm"], inicio=B0)
    mb.bateria("power", volume=112, reverb=12)
    # agacha: bumbo leve e pedal do chimbal (o corpo carrega o pulo)
    mb.bat(AGACHA, "bumbo", 80)
    m.bat(AGACHA, "chimbal_pe", 70)
    # virada de entrada em quiálteras: do pulo (0,36) até o toque dos pés (0,62)
    for i, (peca, v) in enumerate((("caixa", 70), ("caixa", 84), ("tom_alto", 98), ("tom_grave", 112))):
        m.bat(P0 + i * (PCHAO - P0) / 3, peca, v, dur=0.06)
    mb.bat(PCHAO, "bumbo", 86, dur=0.06)
    # compasso 0: rock reto, chimbal em colcheias
    mb.bat(B0, "bumbo", 127)
    m.bat(B0, "prato", 118, dur=1.2)
    for k in range(0, 16, 2):
        t = pos(0, k)
        if k in (4, 12):
            m.bat(t, "caixa", 120)
        if k in (6, 8, 10):
            mb.bat(t, "bumbo", 120 if k == 8 else 108)
        if k not in (0, 8):
            m.bat(t, "chimbal", hv(96 if k % 4 == 0 else 80, 5))
    m.bat(SOBE, "prato2", 104, dur=1.0)                # troca: o acorde sobe
    mb.bat(pos(0, 3), "bumbo", 100)                    # galope
    m.bat(pos(0, 14), "caixa", 100)                    # virada curta até o solo
    m.bat(pos(0, 15), "caixa", 112)
    # compasso 1 (solo): bumbo nas colcheias fortes, chimbal em semicolcheias, acentos com a banda
    mb.bat(SOLO, "bumbo", 127)
    m.bat(SOLO, "prato", 116, dur=AC1 - SOLO - 0.01)
    for k in range(1, 12):
        t = pos(1, k)
        if perto(t, (AC1, AC2)):
            continue
        m.bat(t, "chimbal", hv(92 if k % 2 == 0 else 66, 5))
        if k in (2, 6, 10):
            mb.bat(t, "bumbo", 106)
    for t in (AC1, AC2):
        mb.bat(t, "bumbo", 127)
        m.bat(t, "caixa", 122)
        m.bat(t, "prato" if t == AC1 else "prato2", 116, dur=0.9)
    # moinho: caixa no começo, depois bumbo + tons descendo em cada golpe (crescendo)
    m.bat(MOINHO[0], "caixa", 116)
    mb.bat(MOINHO[0], "bumbo", 112, dur=0.06)
    for t, tom, v in zip(MOINHO[1:], ("tom_agudo", "tom_alto", "tom_medio", "tom_grave"), (110, 114, 119, 124)):
        m.bat(t, tom, v, dur=0.06)
        mb.bat(t, "bumbo", v, dur=0.06)
    # acorde final: dois pratos, dois bumbos e caixa
    mb.bat(FINAL, "bumbo", 127)
    mb.bat(FINAL, "bumbo2", 120)
    m.bat(FINAL, "caixa", 118)
    m.bat(FINAL, "prato", 124, dur=1.0)
    m.bat(FINAL, "prato2", 116, dur=1.0)
    can = m.render_canais(L, ganho=0.55)
    can[BUMBO] = mb.render(L, ganho=0.55)
    return can


# volume de cada canal na mistura (dB) e nomes para o relatório
GANHOS = {GB: 0.0, GM: 8.0, S1: 6.0, BX: 1.0, MF: -1.0, BAT: 1.0, BUMBO: 2.0}
NOMES = {GB: "guitarra base", GM: "base abafada", S1: "solo", BX: "baixo", MF: "microfonia", BAT: "bateria",
         BUMBO: "bumbo"}


def efeitos():
    fx.semente("guitarra")                     # ruídos dos efeitos sempre iguais
    y = kit.vazio(L)
    kit.mix(y, 0.02, fx.roupa(0.24, 0.8, pico=0.8), -12)                       # mãos na guitarra, agacha
    kit.mix(y, P0 - 0.02, fx.whoosh(PCHAO - P0 + 0.04, 0.45, 300, 2200, 2.0), -15)   # pulo
    roxo = [fx.hz(x) for x in ("E5", "B5", "E6", "G6")]
    kit.mix(y, LIGA0, fx.holo_liga(LIGA1 - LIGA0, 160, 1900, 0.35, 10, notas=roxo, peso=0.3), -13)
    kit.mix(y, PCHAO - 0.003, fx.passo_tenis(0.8), -14)                        # toca o chão pela ponta
    kit.mix(y, PCHAO + 0.015, fx.passo_tenis(0.6), -16)
    kit.mix(y, PCHAO, fx.roupa(PFUNDO - PCHAO + 0.05, 0.8, pico=0.3), -17)
    m0, alto = MOINHO[0], MOINHO[3]                                             # braço dando a volta
    kit.mix(y, m0, fx.whoosh(FINAL - m0, (alto - m0) / (FINAL - m0), 280, 2800, 1.8, peso=0.3), -10)
    kit.mix(y, DS0, fx.holo_desliga(DS1 - DS0, 1800, 160, 0.5), -6)
    for a, b in T["passos"]:                                                    # fecha as pernas: pé sobe e desce
        kit.mix(y, a, fx.roupa(b - a, 0.6, pico=0.7), -14)
        kit.mix(y, b - 0.003, fx.passo_tenis(0.5), -10)
    return fx.sala(y, 0.3, 0.12)                                                # mesma sala da banda


def main():
    can = musica()
    can[GM] = fx.eq(fx.pb(can[GM], 2600, 2), 140, -3.0, 0.7, "graves")   # palm mute: a mão abafa os agudos
    solo = can[S1] + can.pop(S2)                             # as duas metades do solo (mesma guitarra)
    can[S1] = fx.eco(solo, BT / 2, 0.22, 2, 3000)            # eco em colcheia, baixinho: solo de palco
    # baixo e bumbo: primeiro os harmônicos (o que o celular toca), depois menos grave puro (o subgrave gastava o
    # volume da mistura sem aparecer no alto-falante do celular)
    can[BX] = fx.eq(kit.harmonicos(can[BX], drive=3.0, mistura=1.1), 160, -5.0, 0.7, "graves")
    can[BAT] = kit.harmonicos(can[BAT], drive=2.0, mistura=0.4)   # tons com corpo no celular
    can[BUMBO] = fx.eq(fx.eq(kit.harmonicos(can[BUMBO], drive=3.0, mistura=0.9), 120, -7.0, 0.7, "graves"),
                       2800, 4.0, 1.0)                           # soco + batedor
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
    y = kit.soma(can, GANHOS) + efeitos()
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "guitarra")
    kit.grava("guitarra", y, alvo=-15.0)


if __name__ == "__main__":
    main()
