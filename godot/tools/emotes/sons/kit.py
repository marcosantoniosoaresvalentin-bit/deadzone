#!/usr/bin/env python3
"""Kit dos sons dos gestos (emotes): música com instrumentos de verdade + efeitos, tudo escrito em código.

Música: as notas são escritas aqui (classe Musica) -> arquivo MIDI (mido) -> FluidSynth com o banco
FluidR3_GM (licença MIT, pacote fluid-soundfont-gm) -> áudio. Efeitos (holograma, whoosh, pano, tiros, roupa,
pés...): as funções de tools/emotes/gen_sons_gestos.py, que este kit importa como `fx`.

Precisa: numpy, scipy, mido (pip), fluidsynth e ffmpeg no PATH e /usr/share/sounds/sf2/FluidR3_GM.sf2
(apt-get install fluidsynth fluid-soundfont-gm).

Cada gesto tem o seu gerador em tools/emotes/sons/<id>.py, que monta o som e chama grava(<id>, y).
Os tempos dos acontecimentos de cada animação estão em TEMPOS (= fx.TEMPOS).
"""
import os
import sys
import subprocess
import tempfile
import warnings
import numpy as np
from scipy.io import wavfile
import mido

SR = 44100
AQUI = os.path.dirname(os.path.abspath(__file__))
EMOTES = os.path.normpath(os.path.join(AQUI, ".."))
SAIDA = os.path.normpath(os.path.join(AQUI, "..", "..", "..", "assets", "sfx", "emotes"))
SF2 = os.environ.get("DZ_SF2", "/usr/share/sounds/sf2/FluidR3_GM.sf2")
sys.dont_write_bytecode = True
sys.path.insert(0, EMOTES)
import gen_sons_gestos as fx  # noqa: E402  efeitos e utilidades (whoosh, holo_liga, pew, roupa, sala, comp...)

TEMPOS = fx.TEMPOS

# ---------------------------------------------------------------------------------------------------------
# notas e bateria
# ---------------------------------------------------------------------------------------------------------
_NOMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def nota(n):
    """'C4' = 60 (dó central), 'F#3', 'Bb2'; número passa direto"""
    if isinstance(n, (int, np.integer)):
        return int(n)
    s = n.strip()
    v = _NOMES[s[0].upper()]
    i = 1
    while i < len(s) and s[i] in "#b":
        v += 1 if s[i] == "#" else -1
        i += 1
    return 12 * (int(s[i:]) + 1) + v


# percussão GM (canal 9): nome -> nota
BAT = {"bumbo": 36, "bumbo2": 35, "aro": 37, "caixa": 38, "palma": 39, "caixa2": 40, "tom_grave": 41,
       "chimbal": 42, "tom_baixo": 43, "chimbal_pe": 44, "tom_medio": 45, "chimbal_aberto": 46, "tom_medio2": 47,
       "tom_alto": 48, "prato": 49, "tom_agudo": 50, "conducao": 51, "china": 52, "sino_conducao": 53,
       "pandeiro": 54, "splash": 55, "cowbell": 56, "prato2": 57, "vibraslap": 58, "conducao2": 59,
       "bongo_alto": 60, "bongo_baixo": 61, "conga_abafada": 62, "conga_alta": 63, "conga_baixa": 64,
       "timbal_alto": 65, "timbal_baixo": 66, "agogo_alto": 67, "agogo_baixo": 68, "cabasa": 69, "maracas": 70,
       "apito_curto": 71, "apito_longo": 72, "guiro_curto": 73, "guiro_longo": 74, "claves": 75,
       "bloco_alto": 76, "bloco_baixo": 77, "cuica_abafada": 78, "cuica_aberta": 79, "triangulo_abafado": 80,
       "triangulo": 81}
# kits de bateria do banco (programa no canal 9)
KITS = {"padrao": 0, "sala": 8, "power": 16, "eletronico": 24, "tr808": 25, "jazz": 32, "vassourinha": 40,
        "orquestra": 48}

# alguns instrumentos (programa GM, banco). Lista completa: 128 programas GM no banco 0; variações no banco 8
INS = {
    "piano": (0, 0), "piano_eletrico": (4, 0), "vibrafone": (11, 0), "marimba": (12, 0), "xilofone": (13, 0),
    "sinos": (14, 0), "orgao": (16, 0), "acordeao": (21, 0), "gaita": (22, 0),
    "violao_nylon": (24, 0), "violao_aco": (25, 0), "guitarra_jazz": (26, 0), "guitarra_limpa": (27, 0),
    "guitarra_abafada": (28, 0), "guitarra_overdrive": (29, 0), "guitarra_distorcida": (30, 0),
    "guitarra_harmonicos": (31, 0), "ukulele": (24, 8), "guitarra_funk": (28, 8), "guitarra_microfonia": (30, 8),
    "baixo_acustico": (32, 0), "baixo_dedo": (33, 0), "baixo_palheta": (34, 0), "baixo_fretless": (35, 0),
    "baixo_slap": (36, 0), "baixo_synth": (38, 0), "baixo_synth2": (39, 0), "baixo_synth3": (38, 8),
    "violino": (40, 0), "violino_lento": (40, 8), "viola": (41, 0), "violoncelo": (42, 0), "contrabaixo": (43, 0),
    "cordas_tremolo": (44, 0), "pizzicato": (45, 0), "harpa": (46, 0), "timpano": (47, 0),
    "cordas": (48, 0), "cordas_lentas": (49, 0), "cordas_synth": (50, 0), "coro_ah": (52, 0), "coro_uh": (53, 0),
    "voz_synth": (54, 0), "orquestra_hit": (55, 0),
    "trompete": (56, 0), "trombone": (57, 0), "tuba": (58, 0), "trompete_surdina": (59, 0), "trompas": (60, 0),
    "metais": (61, 0), "metais2": (61, 8), "metais_synth": (62, 0), "metais_synth2": (63, 0),
    "sax_soprano": (64, 0), "sax_alto": (65, 0), "sax_tenor": (66, 0), "sax_baritono": (67, 0),
    "oboe": (68, 0), "fagote": (70, 0), "clarinete": (71, 0), "flautim": (72, 0), "flauta": (73, 0),
    "flauta_doce": (74, 0), "flauta_pa": (75, 0), "garrafa": (76, 0), "shakuhachi": (77, 0), "assobio": (78, 0),
    "ocarina": (79, 0), "lead_quadrada": (80, 0), "lead_serra": (81, 0), "lead_calliope": (82, 0),
    "lead_chiff": (83, 0), "lead_charang": (84, 0), "lead_voz": (85, 0), "lead_quintas": (86, 0),
    "lead_baixo": (87, 0), "pad_new_age": (88, 0), "pad_quente": (89, 0), "pad_poly": (90, 0),
    "banjo": (105, 0), "shamisen": (106, 0), "koto": (107, 0), "kalimba": (108, 0), "gaita_foles": (109, 0),
    "steel_drum": (114, 0), "bloco": (115, 0), "taiko": (116, 0), "tom_melodico": (117, 0),
    "tambor_synth": (118, 0), "prato_reverso": (119, 0), "castanholas": (115, 8), "bumbo_concerto": (116, 8),
    "tom_808": (118, 8),
}


class Musica:
    """Música escrita nota por nota. Tempos em segundos; m.t(b) converte batidas (0 = começo) em segundos.
    Canais 0-15, o canal 9 é a bateria (m.bateria(kit) escolhe o kit; m.bat(t, 'caixa') toca uma peça).

        m = Musica(bpm=128)
        m.instrumento(0, "baixo_synth")            # nome de INS ou (programa, banco)
        m.bateria("tr808")
        for i in range(8):
            m.bat(m.t(i), "bumbo", 120)
        m.n(0, m.t(0), m.t(1) - m.t(0), "E2", 110)
        y = m.render(LEN)                          # np.ndarray mono, LEN segundos
    """

    def __init__(self, bpm=120.0, inicio=0.0):
        self.bpm = float(bpm)
        self.inicio = float(inicio)
        self.ev = []        # (t, prioridade, mensagem)

    # ---- tempo ----
    def t(self, batida):
        """batida (pode ser fracionária) -> segundos"""
        return self.inicio + float(batida) * 60.0 / self.bpm

    def dur(self, batidas):
        return float(batidas) * 60.0 / self.bpm

    # ---- configuração dos canais ----
    def instrumento(self, canal, ins, volume=100, pan=64, reverb=40, chorus=0, t=0.0):
        prog, banco = INS[ins] if isinstance(ins, str) else ins
        self._msg(t, 0, "control_change", canal, control=0, value=banco)
        self._msg(t, 0, "control_change", canal, control=32, value=0)
        self._msg(t, 1, "program_change", canal, program=prog)
        self.cc(canal, t, 7, volume, pri=1)
        self.cc(canal, t, 10, pan, pri=1)
        self.cc(canal, t, 91, reverb, pri=1)
        self.cc(canal, t, 93, chorus, pri=1)
        self.cc(canal, t, 11, 127, pri=1)

    def bateria(self, kit="padrao", volume=110, reverb=30, pan=64, t=0.0):
        self._msg(t, 1, "program_change", 9, program=KITS.get(kit, kit) if isinstance(kit, str) else kit)
        self.cc(9, t, 7, volume, pri=1)
        self.cc(9, t, 10, pan, pri=1)
        self.cc(9, t, 91, reverb, pri=1)

    # ---- notas ----
    def n(self, canal, t, dur, n_, vel=100):
        """uma nota: canal, começo (s), duração (s), nota ('C4' ou número), força 1-127"""
        k = nota(n_)
        v = int(np.clip(vel, 1, 127))
        self._msg(t, 3, "note_on", canal, note=k, velocity=v)
        self._msg(t + max(0.01, dur), 2, "note_off", canal, note=k, velocity=0)

    def acorde(self, canal, t, dur, notas, vel=95, arpejo=0.0):
        """várias notas juntas; arpejo = atraso entre uma e outra (batida de violão: 0,01-0,03)"""
        for i, k in enumerate(notas):
            self.n(canal, t + i * arpejo, dur - i * arpejo, k, vel)

    def bat(self, t, peca, vel=100, dur=0.12):
        """peça da bateria no canal 9: nome de BAT ou número GM"""
        self.n(9, t, dur, BAT.get(peca, peca) if isinstance(peca, str) else peca, vel)

    # ---- controles ----
    def cc(self, canal, t, num, val, pri=2):
        self._msg(t, pri, "control_change", canal, control=int(num), value=int(np.clip(val, 0, 127)))

    def bend(self, canal, t, val):
        """pitch bend -8192..8191 (faixa padrão: ±2 semitons)"""
        self._msg(t, 2, "pitchwheel", canal, pitch=int(np.clip(val, -8192, 8191)))

    def bend_curva(self, canal, t0, t1, v0, v1, passos=24, forma="linear"):
        for i in range(passos + 1):
            u = i / passos
            if forma == "suave":
                u = u * u * (3 - 2 * u)
            self.bend(canal, t0 + (t1 - t0) * i / passos, v0 + (v1 - v0) * u)

    def vibrato(self, canal, t0, t1, prof=350, freq=5.5, entra=0.15):
        """vibrato pelo pitch bend (prof 350 ≈ 0,09 semitom)"""
        n = max(2, int((t1 - t0) * 60))
        for i in range(n + 1):
            tt = t0 + (t1 - t0) * i / n
            a = min(1.0, (tt - t0) / max(entra, 1e-3))
            self.bend(canal, tt, prof * a * np.sin(2 * np.pi * freq * (tt - t0)))
        self.bend(canal, t1 + 0.005, 0)

    def expressao(self, canal, t0, t1, v0, v1, passos=16):
        """crescendo/diminuendo pelo CC11 (0-127)"""
        for i in range(passos + 1):
            self.cc(canal, t0 + (t1 - t0) * i / passos, 11, v0 + (v1 - v0) * i / passos)

    def _msg(self, t, pri, tipo, canal, **kw):
        self.ev.append((max(0.0, float(t)), pri, mido.Message(tipo, channel=canal, **kw)))

    # ---- áudio ----
    def render(self, dur, ganho=0.5, reverb=True, chorus=True, sala=0.45, lado=None):
        """toca tudo no FluidSynth e devolve o áudio mono (float64) com exatamente `dur` segundos.
        lado="esq": fica só com o lado esquerdo. Alguns timbres do FluidR3 (Square Lead, Synth Brass) têm duas
        camadas um pouco desafinadas, uma de cada lado: na média mono elas se cancelam e a nota "bate" (vales de
        até 20 dB no meio da nota). Um lado só é uma camada e o volume fica estável"""
        tps = 960                                   # 480 ticks por batida a 120 bpm = 960 ticks por segundo
        mid = mido.MidiFile(ticks_per_beat=480)
        tr = mido.MidiTrack()
        mid.tracks.append(tr)
        tr.append(mido.MetaMessage("set_tempo", tempo=500000, time=0))
        ultimo = 0
        for t, _, msg in sorted(self.ev, key=lambda e: (round(e[0] * tps), e[1])):
            tk = int(round(t * tps))
            tr.append(msg.copy(time=tk - ultimo))
            ultimo = tk
        fim = int(round((dur + 1.5) * tps))         # 1,5 s de folga para as caudas (cortadas depois)
        tr.append(mido.MetaMessage("end_of_track", time=max(0, fim - ultimo)))
        with tempfile.TemporaryDirectory() as d:
            pm = os.path.join(d, "m.mid")
            pw = os.path.join(d, "m.wav")
            mid.save(pm)
            cmd = ["fluidsynth", "-ni", "-q", "-g", str(ganho), "-r", str(SR), "-O", "float", "-T", "wav",
                   "-o", "synth.reverb.active=%d" % int(reverb), "-o", "synth.chorus.active=%d" % int(chorus),
                   "-o", "synth.reverb.room-size=%.2f" % sala, "-o", "synth.reverb.damp=0.35",
                   "-o", "synth.reverb.level=0.6", "-o", "synth.polyphony=384",
                   "-F", pw, SF2, pm]
            subprocess.run(cmd, check=True, capture_output=True)
            with warnings.catch_warnings():
                warnings.simplefilter("ignore")       # o FluidSynth grava um bloco extra que o scipy pula
                _, a = wavfile.read(pw)
        a = np.asarray(a, np.float64)
        if a.ndim == 2:
            a = a[:, 0] if lado == "esq" else a.mean(axis=1)
        n = int(round(dur * SR))
        return np.pad(a, (0, max(0, n - len(a))))[:n]


    def render_canais(self, dur, canais=None, **kw):
        """cada canal tocado sozinho: {canal: áudio}. Serve para acertar o volume de cada instrumento em dB
        e tratar cada um (ex.: harmonicos() no baixo) antes de somar. canais=None: todos os que têm notas"""
        usados = sorted({e[2].channel for e in self.ev if e[2].type == "note_on"})
        out = {}
        for c in (usados if canais is None else canais):
            m = Musica(self.bpm, self.inicio)
            m.ev = [e for e in self.ev if getattr(e[2], "channel", -1) == c]
            out[c] = m.render(dur, **kw)
        return out


# ---------------------------------------------------------------------------------------------------------
# mistura e saída
# ---------------------------------------------------------------------------------------------------------
def soma(canais, ganhos=None):
    """soma {canal: áudio} com ganhos em dB por canal ({canal: dB}; o que faltar = 0 dB)"""
    ganhos = ganhos or {}
    y = None
    for c, a in canais.items():
        z = a * fx.db(ganhos.get(c, 0.0))
        y = z if y is None else y + z
    return y


def harmonicos(x, drive=3.0, mistura=0.6, corte=160.0):
    """faz o grave aparecer no alto-falante do celular (que quase não toca abaixo de ~300 Hz): distorce só a
    parte grave e soma os harmônicos dela (faixa ~250 Hz - 3 kHz) com o volume do grave original x mistura"""
    g = fx.pb(x, corte, 4)
    rg = np.sqrt(np.mean(g ** 2)) + 1e-12
    h = np.tanh(drive * g / (np.max(np.abs(g)) + 1e-9))
    h = fx.pf(h, corte * 1.6, 3000.0, 2)
    return x + mistura * h * rg / (np.sqrt(np.mean(h ** 2)) + 1e-12)


def celular(x):
    """o que sobra num alto-falante de celular (corta abaixo de ~320 Hz): para conferir o equilíbrio"""
    return fx.pa(x, 320, 4)


def nivel(x):
    """média em dB (como o volumedetect do ffmpeg)"""
    return 10 * np.log10(np.mean(np.asarray(x, np.float64) ** 2) + 1e-20)


def relatorio(canais, ganhos=None, nomes=None):
    """imprime o nível de cada canal já com o ganho: cheio e no celular. Regra prática: no celular a melodia
    principal fica no máximo ~4-6 dB abaixo da bateria, e nada importante some (> 12 dB abaixo)"""
    ganhos = ganhos or {}
    nomes = nomes or {}
    for c, a in canais.items():
        z = a * fx.db(ganhos.get(c, 0.0))
        print("  canal %2d %-14s cheio %6.1f dB   celular %6.1f dB" % (c, nomes.get(c, ""), nivel(z), nivel(celular(z))))
def vazio(dur):
    return np.zeros(int(round(dur * SR)))


def mix(y, t0, s, g_db=0.0):
    """soma o som s em y a partir de t0 segundos, com ganho em dB (corta o que passar do fim)"""
    return fx.mix(y, t0, s, fx.db(g_db))


def abaixa(y, trechos, quanto_db=-6.0, rampa=0.05):
    """abaixa y (a música) durante os trechos [(a, b), ...]: deixa uma risada, um tiro ou uma fala passar"""
    t = np.arange(len(y)) / SR
    g = np.zeros(len(y))
    for a, b in trechos:
        g = np.maximum(g, np.clip(np.minimum((t - a + rampa) / rampa, (b + rampa - t) / rampa), 0, 1))
    return y * fx.db(quanto_db * g)


def medir(x):
    """(pico dBFS, média dB como o volumedetect do ffmpeg)"""
    pk = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
    md = 10 * np.log10(np.mean(np.asarray(x, np.float64) ** 2) + 1e-20)
    return pk, md


def grava(nome, y, alvo=-15.0, teto=-1.2, fim=0.12, q=5):
    """acerta o volume médio (alvo, dB) limitando os picos (teto), suaviza o fim e grava
    assets/sfx/emotes/<nome>.ogg (Ogg Vorbis mono 44,1 kHz) com a duração LEN do gesto. Depois de codificar
    confere o pico (o Vorbis passa um pouco): se passar de teto+0,3 dB, limita de novo mais baixo."""
    L = TEMPOS[nome]["LEN"]
    n = int(round(L * SR))
    y = np.pad(np.asarray(y, np.float64), (0, max(0, n - len(y))))[:n]
    os.makedirs(SAIDA, exist_ok=True)
    out = os.path.join(SAIDA, nome + ".ogg")
    tt = teto
    for _ in range(6):
        z, gr = fx.master(y, alvo, tt, fim)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", str(q), "-ac", "1", "-ar", str(SR),
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", "-map_metadata", "-1", out],
                       input=np.asarray(z, np.float32).tobytes(), check=True)
        x = fx.ler_ogg(out)
        pk, md = medir(x)
        if pk <= teto + 0.3:
            break
        tt -= pk - teto + 0.05
    print("%-11s %.2f s  pico %5.1f dBFS  média %5.1f dB  (limitador %.1f dB) -> %s"
          % (nome, len(x) / SR, pk, md, gr, os.path.relpath(out, os.getcwd())))
    return out


def espectro(y, arq, titulo=""):
    """salva uma imagem do espectrograma (para conferir de olho onde estão as coisas)"""
    from PIL import Image, ImageDraw
    from scipy import signal
    f, t, S = signal.stft(y, SR, nperseg=2048, noverlap=2048 - 256)
    S = 20 * np.log10(np.abs(S) + 1e-9)
    S = S[f <= 12000]
    S = np.clip((S - (S.max() - 80)) / 80, 0, 1)[::-1]
    img = Image.fromarray((S * 255).astype(np.uint8)).resize((1200, 360))
    img = Image.merge("RGB", (img, img.point(lambda v: v * 0.7), img.point(lambda v: 255 - v if v > 10 else 0)))
    d = ImageDraw.Draw(img)
    dur = len(y) / SR
    for s in range(int(dur) + 1):
        x = int(1200 * s / dur)
        d.line([(x, 0), (x, 360)], fill=(255, 255, 255))
        d.text((x + 3, 3), "%ds" % s, fill=(255, 255, 0))
    d.text((60, 3), titulo, fill=(255, 255, 0))
    img.save(arq, quality=88)
