#!/usr/bin/env python3
"""Robô: electro de 120 BPM (lá menor) com bateria 808, baixo de sintetizador, tema de onda quadrada dobrado por
uma serra, bipes de robô e servos sintetizados em cada estalo. A música é a dança: cada pose que trava tem um
acento, e o desligar/religar é feito na própria música (batida 0 em 0,3 s; contratempos 0,015 s antes, como na
animação):
  - 0 - 0,3: liga: três bipes subindo em fusas e o servo zunindo até a primeira pose
  - 0,3: pancada de partida (bumbo, prato, acorde de metais) e começa o tema; bumbo em toda batida, palmas no 2 e
    no 4, chimbal no contratempo; o tema acompanha os braços (nota aguda no braço que sobe, grave no que desce,
    um "eco" de semicolcheia depois de cada estalo do tronco, com o cowbell)
  - 1,8 - 3,55: a onda dos braços vira um arpejo em colcheias que sobe até os ombros e desce até a outra mão
    (fá - sol), dobrado por bipes uma oitava acima
  - 3,8 - 4,55: marcha: pé de metal pisando nos contratempos com bumbo e baixo; em 4,3 o tema volta do começo
  - 4,8: último estalo (acorde segurado); 4,83 engasga (a música repete um pedacinho do acorde, como disco
    riscado) e de 4,87 a 5,07 desliga como fita parando (tom e velocidade caem a zero) junto com o motor; baque
  - 5,07 - 5,3: silêncio, só o espasmo elétrico e os braços soltos chacoalhando; a carga sobe até o religar
  - 5,3: religa: o acento mais forte (bumbo, palmas, orquestra, acorde de mi tremendo com o corpo até 5,57) e um
    arpejo de bipes subindo de quadro em quadro (1/15 s) com a caixa crescendo até a pose final
  - 5,7: pancada final em lá menor (bumbo, prato, orquestra, metais, bipe agudo) e o último servo; fim seco
Saída: assets/sfx/emotes/robo.ogg
"""
import sys
import os
import subprocess
import tempfile
import warnings
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
import mido  # noqa: E402
from scipy.io import wavfile  # noqa: E402
import kit  # noqa: E402
fx = kit.fx
SR = kit.SR

T = kit.TEMPOS["robo"]
L = T["LEN"]
B0 = T["inicio"]                      # batida 0 (0,3 s)
BT = 60.0 / T["bpm"]                  # 0,5 s
ST = BT / 4                           # semicolcheia
ADI = T["adianta"]                    # na animação os contratempos caem um quadro antes (1,033 em vez de 1,05)
ENG = T["engasgo"]                    # 4,83
C0, C1 = T["cai"]                     # 4,87 - 5,07
ESP = T["espasmo"]                    # 5,13
SOLTOS = T["soltos"]                  # 5,25
REL = T["religa"]                     # 5,3
TF = T["treme_forte"]                 # 5,57
FIM = T["final"]                      # 5,7
ULT = T["estalos"][-1]                # 4,8: último estalo antes de desligar
QUADRO = 1.0 / 30.0                   # a animação anda em quadros de 1/30 s

# tremida depois de cada estalo (T["treme"] = 0,2 s = 6 quadros), por quadro (a mesma tabela de
# scripts/gestos/robo.gd): passa do ponto e volta
TREME = (1.0, -0.55, 0.35, -0.2, 0.1, -0.04, 0.0)
TRANCO = (1.0, -0.65, 0.5, -0.38, 0.27, -0.18, 0.1, -0.05, 0.0)      # tremida forte do religar (até 5,57)
# duração do estalo (s) e quanto passa do ponto, das chaves da animação; o resto: (0,1, 0,14)
MOV = {0.3: (0.12, 0.10), 0.8: (0.13, 0.10), 1.3: (0.13, 0.10), 1.8: (0.13, 0.09), 3.8: (0.12, 0.12),
       4.3: (0.12, 0.12), 4.05: (0.1, 0.12), 4.55: (0.1, 0.12), 1.05: (0.1, 0.16)}


def g(c, k):
    """semicolcheia k (0-15) do compasso c (0, 1, 2); os contratempos (k = 2, 6, 10, 14) caem ADI antes"""
    t = B0 + c * 4 * BT + k * ST
    return t - ADI if k % 4 == 2 else t


def em(t):
    """instante real de um acontecimento de TEMPOS: os contratempos chegam ADI antes"""
    return t - ADI if abs(((t - B0) / BT) % 1.0 - 0.5) < 0.01 else t


# ---------------------------------------------------------------------------------------------------------
# música
# ---------------------------------------------------------------------------------------------------------
def canais(m):
    m.bateria("tr808", volume=118, reverb=14)
    m.instrumento(0, "lead_baixo", volume=112, reverb=6)            # baixo
    m.instrumento(1, "lead_quadrada", volume=110, reverb=28)        # tema (onda quadrada)
    m.instrumento(2, "lead_serra", volume=96, reverb=28)            # serra dobrando o tema
    m.instrumento(3, "metais_synth", volume=104, reverb=36)         # acordes curtos
    m.instrumento(4, "orquestra_hit", volume=110, reverb=50)        # pancadas do religar e do final


ESQUERDO = (1, 3)                     # quadrada e metais: só o lado esquerdo do FluidSynth (ver render_esquerdo)


def render_esquerdo(ev, dur, ganho=0.55, sala=0.45):
    """como kit.Musica.render (sem chorus), mas fica só com o lado esquerdo do FluidSynth. A quadrada (Square Lead)
    e os metais têm duas camadas um pouco desafinadas, uma de cada lado: somadas em mono elas se cancelam aos
    poucos e cada nota "bate" (vales de até 20 dB no meio da nota, em lugares que mudam com a altura). Um lado só
    é uma camada: o nível fica estável do começo ao fim da nota"""
    tps = 960                                        # ticks por segundo (480 por batida a 120 bpm), como na kit
    mid = mido.MidiFile(ticks_per_beat=480)
    tr = mido.MidiTrack()
    mid.tracks.append(tr)
    tr.append(mido.MetaMessage("set_tempo", tempo=500000, time=0))
    ultimo = 0
    for t, _, msg in sorted(ev, key=lambda e: (round(e[0] * tps), e[1])):
        tk = int(round(t * tps))
        tr.append(msg.copy(time=tk - ultimo))
        ultimo = tk
    tr.append(mido.MetaMessage("end_of_track", time=max(0, int(round((dur + 1.5) * tps)) - ultimo)))
    with tempfile.TemporaryDirectory() as d:
        pm, pw = os.path.join(d, "m.mid"), os.path.join(d, "m.wav")
        mid.save(pm)
        subprocess.run(["fluidsynth", "-ni", "-q", "-g", str(ganho), "-r", str(SR), "-O", "float", "-T", "wav",
                        "-o", "synth.reverb.active=1", "-o", "synth.chorus.active=0",
                        "-o", "synth.reverb.room-size=%.2f" % sala, "-o", "synth.reverb.damp=0.35",
                        "-o", "synth.reverb.level=0.6", "-o", "synth.polyphony=384", "-F", pw, kit.SF2, pm],
                       check=True, capture_output=True)
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            _, a = wavfile.read(pw)
    a = np.asarray(a, np.float64)
    if a.ndim == 2:
        a = a[:, 0]
    n = int(round(dur * SR))
    return np.pad(a, (0, max(0, n - len(a))))[:n]


def toca(m):
    """cada canal tocado sozinho (kit.Musica.render_canais, sem chorus: o chorus do FluidSynth tem um LFO que corre
    solto e, em mono, deixa cada nota com um volume diferente); quadrada e metais por render_esquerdo"""
    usados = sorted({e[2].channel for e in m.ev if e[2].type == "note_on"})
    out = m.render_canais(L, [c for c in usados if c not in ESQUERDO], ganho=0.55, chorus=False)
    for c in usados:
        if c in ESQUERDO:
            out[c] = render_esquerdo([e for e in m.ev if getattr(e[2], "channel", -1) == c], L)
    return out


def groove():
    """do começo até o último estalo (4,8): é este trecho que engasga e desliga"""
    rng = np.random.default_rng(11)
    m = kit.Musica(bpm=T["bpm"], inicio=B0)
    canais(m)

    def h(v, d=6):                                   # força com variação (só no que não é acento)
        return int(v + rng.integers(-d, d + 1))

    # ---------- bateria ----------
    for c in range(3):
        for k in range(16):
            t = g(c, k)
            if t > ULT - 1e-6:                      # o último estalo (4,8) vem depois, mais forte
                break
            if k % 4 == 0:
                m.bat(t, "bumbo", 124 if k in (0, 8) else 116)
            if k in (4, 12):
                m.bat(t, "palma", 118)
                m.bat(t, "caixa", 86)
            if k % 4 == 2:
                m.bat(t, "chimbal_pe", 66 if t > 1.0 else 84)      # contratempo: quem marca é o servo
            else:
                m.bat(t, "chimbal", 78 if k % 4 == 0 else h(56))
    m.bat(B0, "prato", 112, dur=1.0)
    for t in (1.05, 1.55):                           # estalos do tronco: cowbell
        m.bat(em(t), "cowbell", 104)
    m.bat(g(1, 11), "caixa", 92)                     # puxada para a marcha
    for t in T["passos"]:                            # pé de metal: bumbo e tom grave no contratempo
        m.bat(em(t), "bumbo", 127)
        m.bat(em(t), "tom_grave", 112)
    m.bat(ULT, "bumbo", 120)                         # último estalo
    m.bat(ULT, "palma", 118)
    m.bat(ULT, "caixa", 90)

    # ---------- baixo: tresillo (3-3-2) com oitavas ----------
    linha = [(0, [(0, "A1", 2), (3, "A1", 1), (6, "A2", 1), (8, "A1", 2), (11, "A1", 1), (14, "A2", 1),
                  (15, "G2", 1)]),
             (1, [(0, "F1", 2), (3, "F1", 1), (6, "F2", 1), (8, "G1", 2), (11, "G1", 1), (14, "G2", 1),
                  (15, "B1", 1)]),
             (2, [(0, "A1", 2), (2, "A2", 1), (3, "A1", 1)])]
    for c, notas in linha:
        for k, nm, d in notas:
            acento = k % 2 == 0
            m.n(0, g(c, k), d * ST * 0.82, nm, 118 if acento else h(104))
    m.n(0, ULT, 0.4, "A1", 116)                      # segura no desligar (a fita derruba)

    # ---------- tema (quadrada + serra em uníssono) ----------
    tema = [(0, 0, "A4", 1.7, 118), (0, 3, "E5", 0.8, 104), (0, 4, "A5", 1.5, 122),      # liga, braço sobe
            (0, 6, "G5", 0.8, 116), (0, 7, "E5", 0.8, 100),                             # tronco + eco
            (0, 8, "A4", 1.5, 118), (0, 10, "C5", 0.8, 114), (0, 11, "D5", 0.8, 100),   # braço desce, tronco
            # onda: sobe até os ombros e desce até a outra mão
            (0, 12, "E5", 1.2, 118), (0, 14, "G5", 1.1, 108), (1, 0, "A5", 1.2, 116), (1, 2, "C6", 1.1, 112),
            (1, 4, "A5", 1.2, 116), (1, 6, "F5", 1.1, 108), (1, 8, "D5", 1.2, 114), (1, 10, "B4", 1.1, 106),
            # marcha
            (1, 12, "G4", 1.6, 118), (1, 14, "B4", 0.8, 110), (1, 15, "D5", 0.8, 100),
            # o tema volta do começo e morre no último estalo
            (2, 0, "A4", 1.7, 118), (2, 3, "E5", 0.8, 104)]
    for c, k, nm, d, v in tema:
        m.n(1, g(c, k), d * ST * 0.9, nm, v)
        m.n(2, g(c, k), d * ST * 0.9, nm, v - 14)
    m.n(1, ULT, 0.4, "A5", 116)
    m.n(2, ULT, 0.4, "A5", 102)

    # ---------- acordes de metais (curtos) ----------
    am = ["A3", "C4", "E4"]
    fa = ["A3", "C4", "F4"]
    sol = ["B3", "D4", "G4"]
    for t, ac, v in ((B0, am, 118), (1.8, am, 108), (2.3, fa, 108), (3.3, sol, 104), (3.8, sol, 112),
                     (4.3, am, 112)):
        m.acorde(3, t, ST * 1.2, ac, v)
    m.acorde(3, ULT, 0.4, am + ["A4"], 110)
    return toca(m)


def religar():
    """do religar ao fim: tranco em mi (dominante), arpejo de bipes de quadro em quadro e pancada final em lá"""
    m = kit.Musica(bpm=T["bpm"], inicio=B0)
    canais(m)
    passo = (FIM - REL) / 6.0                        # 1/15 s: dois quadros, o ritmo da tremida forte
    # bateria: bumbo no tranco, caixa crescendo nos quatro últimos passos, pancada final
    m.bat(REL, "bumbo", 127)
    m.bat(REL, "palma", 127)
    m.bat(REL, "caixa", 118)
    for i, v in zip(range(2, 6), (70, 86, 100, 116)):
        m.bat(REL + i * passo, "caixa", v)
    m.bat(FIM, "bumbo", 127)
    m.bat(FIM, "palma", 112)
    m.bat(FIM, "caixa", 100)
    m.bat(FIM, "prato", 127, dur=1.0)
    # baixo
    m.n(0, REL, FIM - REL - 0.02, "E1", 124)
    m.n(0, FIM, 0.32, "A1", 127)
    # arpejo do religar (mi maior subindo) na quadrada; a serra dá o tranco em quinta (mi + si), tremendo
    for i, nm in enumerate(("E4", "G#4", "B4", "E5", "G#5", "B5")):
        m.n(1, REL + i * passo, passo * 0.8, nm, 108 + 3 * i)
    m.acorde(2, REL, 0.26, ["E5", "B5"], 124)
    m.n(1, FIM, 0.32, "A5", 122)
    m.n(2, FIM, 0.32, "A5", 110)
    # acorde de mi tremendo junto com o corpo (pitch bend seguindo a tremida forte), depois lá menor
    m.acorde(3, REL, FIM - REL - 0.02, ["B3", "E4", "G#4"], 124)
    curva_tremida(m, 3, REL, TRANCO, 1600)
    curva_tremida(m, 2, REL, TRANCO, 1200)
    m.acorde(3, FIM, 0.32, ["A3", "C4", "E4", "A4"], 124)
    # orquestra
    m.n(4, REL, 0.3, "E4", 127)
    m.n(4, FIM, 0.32, "A4", 127)
    return toca(m)


def curva_tremida(m, canal, t0, tab, prof):
    """pitch bend seguindo a tremida da animação quadro a quadro (interpolada)"""
    nq = len(tab) - 1
    for j in range(nq * 4 + 1):
        q = j / 4.0
        i = min(int(q), nq - 1)
        v = tab[i] + (tab[i + 1] - tab[i]) * (q - i)
        m.bend(canal, t0 + q * QUADRO, prof * v)
    m.bend(canal, t0 + nq * QUADRO + 0.01, 0)


def desliga(x):
    """engasgo e queda: até 4,83 normal; de 4,83 a 4,87 a "fita" volta duas vezes ao começo do último estalo
    (pedaço de 20 ms, disco riscado); de 4,87 a 5,07 continua dali com a velocidade caindo a zero (o tom cai
    junto, fita parando); depois, nada"""
    n = len(x)
    t = np.arange(n) / SR
    fat = (C0 - ENG) / 2.0                           # 20 ms
    p = t.copy()
    m = (t >= ENG) & (t < C0)
    p[m] = ULT + np.mod(t[m] - ENG, fat)
    m = t >= C0
    u = np.clip((t[m] - C0) / (C1 - C0), 0.0, 1.0)
    v = (1.0 - u) ** 1.3
    p[m] = ULT + fat + np.cumsum(v) / SR
    y = np.interp(p, t, x)
    # emendas sem estalo (3 ms de vale em cada pulo da fita) e o fim: o som some com a velocidade
    for tj in (ENG, ENG + fat):
        y *= fx.suave(np.abs(t - tj) / 0.0015)
    vel = np.ones(n)
    vel[m] = v
    return y * vel ** 0.35 * (t < C1)


def musica():
    """canais da música: o groove passa pelo engasgo e pela queda; o religar entra por cima"""
    a = groove()
    b = religar()
    out = {}
    for c in sorted(set(a) | set(b)):
        y = kit.vazio(L)
        if c in a:
            y = y + desliga(a[c])
        if c in b:
            y = y + b[c]
        out[c] = y
    return out


# ---------------------------------------------------------------------------------------------------------
# bipes (sintetizados, parte da música)
# ---------------------------------------------------------------------------------------------------------
def bipes():
    y = kit.vazio(L)

    def b(t, nm, d=0.035, g_db=0.0, pw=0.33):
        kit.mix(y, t, fx.bipe(fx.hz(nm), d, pw), g_db)

    # liga: três bipes subindo em fusas até a primeira pose
    for i, nm in enumerate(("A5", "C6", "E6")):
        b(B0 - 0.25 + i * ST / 2, nm, 0.04 if i < 2 else 0.06, -4 + 1.5 * i)
    # resposta do robô no único contratempo sem pose (0,55)
    b(g(0, 2), "E6", 0.03, -3)
    b(g(0, 2) + ST / 2, "A6", 0.03, -5)
    # a onda, uma oitava acima do tema
    onda = [(0, 12, "E6"), (0, 14, "G6"), (1, 0, "A6"), (1, 2, "C7"), (1, 4, "A6"), (1, 6, "F6"), (1, 8, "D6"),
            (1, 10, "B5")]
    for c, k, nm in onda:
        b(g(c, k), nm, 0.03, -3)
    y = fx.eco(y, 3 * ST, 0.22, 2, 3000)             # eco de colcheia pontuada (só nesta parte)
    # religar: o arpejo uma oitava acima e o "pronto!" agudo no final
    passo = (FIM - REL) / 6.0
    for i, nm in enumerate(("E5", "G#5", "B5", "E6", "G#6", "B6")):
        b(REL + i * passo, nm, 0.035, -5 + i)
    b(FIM, "A6", 0.16, -11, 0.5)
    return y


# ---------------------------------------------------------------------------------------------------------
# servos (sintetizados): cada estalo com o mesmo movimento da animação
# ---------------------------------------------------------------------------------------------------------
def zumbido(f, vel):
    """motor do servo: tom áspero + ruído de engrenagem; vel = velocidade (0..1) a cada amostra: o tom e a
    força acompanham"""
    n = len(vel)
    ff = f * (0.6 + 0.4 * vel)
    ph = fx.fase(ff)
    tom = np.tanh(2.2 * np.sin(ph)) + 0.35 * np.sin(2 * ph + 0.6) + 0.2 * np.sin(3 * ph + 1.3)
    eng = fx.pf(fx.ruido(n), 1800, 7500, 2) * (0.5 + 0.5 * np.sin(0.25 * ph))
    y = 0.55 * fx.p1(fx.pf(tom, 400, 7000, 2)) + 0.6 * fx.p1(eng)
    return y * np.clip(vel, 0, 1.5) ** 0.8


def trava(forca=1.0, brilho=1.0):
    """pose travando: tranco metálico + clique + baque curto"""
    d = 0.2
    n = fx.ns(d)
    t = fx.eixo(d)
    tr = fx.modos(d, np.array([1500, 2600, 3900, 5200]) * brilho, [0.016, 0.011, 0.007, 0.005],
                  [1, 0.7, 0.5, 0.3], 0.03)
    cl = fx.pf(fx.ruido(n), 2000, 10000, 2) * np.exp(-t / 0.0015)
    bq = np.sin(fx.fase(150 + 160 * np.exp(-t / 0.006))) * np.exp(-t / 0.02) * fx.suave(t / 0.0005)
    return fx.p1(fx.p1(tr) + 0.7 * fx.p1(cl) + 0.8 * forca * fx.p1(bq))


def servo(dm, f, amp, forca=1.0, tab=TREME, zune=0.38, brilho=1.0):
    """um estalo inteiro: o motor zune durante o movimento (dm s, velocidade constante), trava num clique em
    dm e treme: vai e volta a cada quadro seguindo a tabela, o zumbido com a velocidade de cada ida e volta
    (cai de tom e de força, some em cada virada) e um tique da folga das engrenagens em cada virada.
    Mixar em (instante da pose - dm)."""
    nq = len(tab) - 1
    d = dm + nq * QUADRO + 0.05
    n = fx.ns(d)
    t = fx.eixo(d)
    a = fx.ns(dm)
    vel = np.zeros(n)
    vel[:a] = fx.suave(t[:a] / 0.008) * (0.85 + 0.15 * t[:a] / dm)
    tq = t[a:] - dm
    q = np.minimum((tq / QUADRO).astype(int), nq - 1)
    dv = np.abs(np.diff(tab))
    r = np.minimum(1.0, amp * dv[q] * dm / QUADRO)          # velocidade de cada ida e volta (a do estalo = 1)
    fr = tq / QUADRO - q
    vira = fx.suave(fr / 0.15) * fx.suave((1 - fr) / 0.15)
    vel[a:] = np.where(tq < nq * QUADRO, r * vira, 0.0)
    y = zune * zumbido(f, vel)
    kit.mix(y, dm, trava(forca, brilho), 0.0)
    for i in range(1, nq):                                   # folga das engrenagens em cada virada
        k = amp * dv[i - 1] * dm / QUADRO
        if k > 0.03:
            kit.mix(y, dm + i * QUADRO, fx.clique(3300 * brilho, 0.1, 0.6), 20 * np.log10(0.35 * min(1.0, k)))
    return fx.pb(y, 7000, 2) * forca


def servos():
    y = kit.vazio(L)
    grandes = (0.3, 1.8, 3.8, 4.3)
    for te in T["estalos"]:
        if te >= ULT - 1e-6:
            continue
        dm, amp = MOV.get(te, (0.1, 0.14))
        forca = 1.0 if te in grandes else (0.85 if te < 1.8 else 0.7)
        kit.mix(y, te - dm, servo(dm, fx.hz("E6"), amp, forca), -2 if te in grandes else -4)
    for tc in T["contra"]:
        dm, amp = MOV.get(tc, (0.1, 0.14))
        forca = 0.8 if tc < 1.8 else (0.7 if tc in T["passos"] else 0.55)
        kit.mix(y, em(tc) - dm, servo(dm, fx.hz("A6"), amp, forca, brilho=1.25), -3)
    # 4,8: o relé corta (só a trava, sem movimento)
    kit.mix(y, ULT, trava(1.0, 0.8), -3)
    # religar: tranco com a tremida forte; final: estalo de volta à pose parada
    kit.mix(y, REL - 0.08, servo(0.08, fx.hz("E6"), 0.14, 1.0, TRANCO, zune=0.2), 0)
    kit.mix(y, FIM - 0.12, servo(0.12, fx.hz("E6"), 0.08, 1.0), -1)
    return y


# ---------------------------------------------------------------------------------------------------------
# efeitos do desligar/religar e dos passos
# ---------------------------------------------------------------------------------------------------------
def faisca(d, f_lo=300.0, f_hi=1400.0, bloco=0.01):
    """espasmo elétrico: blocos curtos de onda quadrada saturada, cada um num tom ao acaso"""
    n = fx.ns(d)
    B = max(1, fx.ns(bloco))
    nb = n // B + 1
    fs = np.repeat(fx.rng.uniform(f_lo, f_hi, nb), B)[:n]
    z = np.tanh(3 * np.sin(fx.fase(fs)))
    liga = np.repeat(fx.rng.random(nb) < 0.8, B)[:n]
    return fx.p1(fx.pf(z * liga, 250, 7000, 2) * fx.janela(fx.eixo(d), 0, d, 0.002, 0.015))


def motor_caindo():
    """o motor desligando de 4,87 a 5,07: zumbido que cai de tom junto com a fita (mesma curva de velocidade)"""
    dc = C1 - C0
    d = dc + 0.02
    t = fx.eixo(d)
    u = np.clip(t / dc, 0, 1)
    v = (1 - u) ** 1.3
    ff = 40 + 900 * v
    ph = fx.fase(ff)
    z = np.tanh(2 * np.sin(ph)) + 0.4 * np.sin(2 * ph)
    z += 0.5 * fx.pf(fx.ruido(len(t)), 800, 5000, 2) * (np.sin(0.25 * ph) > 0.3) * v
    return fx.p1(fx.pf(z, 120, 7000, 2) * v ** 0.6 * fx.suave(t / 0.005) * (t < dc))


def subida():
    """carga do religar: varredura subindo até o tranco (corta seco em 5,3)"""
    d = 0.11
    n = fx.ns(d)
    t = fx.eixo(d)
    u = t / d
    f = 110 * (1500 / 110) ** (u ** 1.5)
    s = fx.svf(fx.serra(f, n), f * 3, 1.8, "pb")
    r = fx.pf(fx.ruido(n), 2500, 9000, 2) * u ** 2
    return fx.p1((fx.p1(s) + 0.35 * fx.p1(r)) * fx.suave(t / 0.015) * (0.35 + 0.65 * u) * fx.suave((d - t) / 0.002))


def chacoalha(t0, t1, tab, forca=1.0):
    """chapas chacoalhando a cada quadro enquanto o corpo treme (força seguindo a tabela)"""
    y = kit.vazio(t1 - t0 + 0.1)
    dv = np.abs(np.diff(tab))
    for i in range(len(tab) - 1):
        k = dv[i] / dv[0]
        ch = fx.modos(0.06, [1900 + fx.rng.uniform(-250, 250), 3100, 4700], [0.012, 0.008, 0.005], [1, 0.6, 0.3],
                      0.05)
        kit.mix(y, i * QUADRO + fx.rng.uniform(-0.003, 0.003), fx.p1(ch) * k * forca)
    return y


def efeitos():
    y = kit.vazio(L)
    # passos da marcha: pé de metal
    for tp in T["passos"]:
        kit.mix(y, em(tp), fx.pisada_metal(), 3)
    # engasgo: chiado elétrico curtinho
    kit.mix(y, ENG, faisca(0.04, 600, 3000, 0.005), -6)
    # queda: motor caindo de tom e baque no fim
    kit.mix(y, C0, motor_caindo(), -6)
    kit.mix(y, C1, fx.pisada_metal(), -3)
    kit.mix(y, C1, fx.bumbo(85, 180, 0.08, 0.3, 1.3), -6)
    # espasmo e braços soltos
    kit.mix(y, ESP, faisca(0.07), -10)
    for k, tk in enumerate(np.linspace(ESP + 0.03, SOLTOS - 0.01, 3)):
        mm = fx.modos(0.15, [1250 + 300 * k, 2300, 3700], [0.03, 0.02, 0.012], [1, 0.6, 0.3], 0.05)
        kit.mix(y, tk, fx.p1(mm), -16 - 3 * k)
    # religar: carga subindo, descarga no tranco, chapas chacoalhando até 5,57
    kit.mix(y, REL - 0.11, subida(), -9)
    kit.mix(y, REL, fx.p1(fx.pf(fx.ruido(fx.ns(0.3)), 2500, 12000, 2) * np.exp(-fx.eixo(0.3) / 0.05)), 0)
    kit.mix(y, REL + 0.01, chacoalha(REL, TF, TRANCO), 0)
    return y


def satura_808(x, limiar=0.5, corte=3500.0):
    """saturação suave da bateria: o ataque do bumbo 808 (que varre de ~270 Hz a 54 Hz nos primeiros 15 ms) passa
    a no máximo ~limiar do pico original e vira harmônicos; chimbal, palmas e caixa (mais baixos) quase não mudam.
    O que a saturação acrescenta passa por um passa-baixa (corte), para não ficar áspero no agudo"""
    k = limiar * np.max(np.abs(x)) + 1e-12
    return x + fx.pb(k * np.tanh(x / k) - x, corte, 2)


# volume de cada canal na mistura (dB) e nomes para o relatório
GANHOS = {0: 3.0, 1: 5.0, 2: 2.0, 3: 3.0, 4: 6.0, 9: 1.5, 20: -6.0, 21: 4.5, 22: -3.0}
NOMES = {0: "baixo", 1: "tema quadrada", 2: "tema serra", 3: "metais", 4: "orquestra", 9: "bateria 808",
         20: "bipes", 21: "servos", 22: "efeitos"}


def main():
    fx.semente("robo")
    can = musica()
    # baixo e bumbo 808 com harmônicos para aparecerem no celular; a bateria ainda passa por uma saturação suave
    # (sem ela o ataque do bumbo acionaria o limitador em toda batida)
    can[0] = kit.harmonicos(can[0], drive=3.0, mistura=1.0)
    can[9] = satura_808(kit.harmonicos(can[9], drive=2.0, mistura=0.5), 0.5)
    can[20] = bipes()
    can[21] = servos()
    can[22] = efeitos()
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
    y = kit.soma(can, GANHOS)
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "robo")
    kit.grava("robo", y, alvo=-15.0)


if __name__ == "__main__":
    main()
