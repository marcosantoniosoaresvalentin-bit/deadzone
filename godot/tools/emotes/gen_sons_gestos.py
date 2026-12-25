#!/usr/bin/env python3
"""Base dos sons dos 10 gestos (emotes) do Deadzone: TEMPOS de cada gesto + ferramentas de síntese (numpy/scipy).

OS SONS QUE ESTÃO NO JOGO SÃO FEITOS POR tools/emotes/sons/<id>.py (um script por gesto, que importa este arquivo
para usar TEMPOS e as ferramentas). Rodar este arquivo direto só refaz a 1ª versão (antiga) dos sons, e só com
--antigo, para não apagar os sons novos sem querer:
uso:   python3 tools/emotes/gen_sons_gestos.py --antigo [ids...]        (sem ids = todos)
saída: assets/sfx/emotes/<id>.ogg  (Ogg Vorbis, mono, 44,1 kHz, duração = LEN do gesto)
precisa de numpy, scipy e do ffmpeg no PATH. Gravações em tools/emotes/fontes/ (créditos em fontes/CREDITOS.txt).

Se a animação mudar, ajuste os tempos em TEMPOS (segundos desde o começo do clipe) e rode de novo: cada som é
montado em cima desses tempos. Tudo que é aleatório usa semente fixa por gesto (sai igual toda vez).
"""
import os
import sys
import zlib
import subprocess
import numpy as np
from scipy import signal
from numpy.lib.stride_tricks import sliding_window_view

# ============================================================================================================
# TEMPOS (s) de cada acontecimento de cada gesto. (a, b) = de a até b.
# ============================================================================================================
TEMPOS = {
    "esperando": {                      # "Tô Esperando" (provocação; tempos da animação pronta)
        "LEN": 5.0,
        "cruza": (0.0, 0.5),            # cruza os braços (roupa)
        "pe": [0.91, 1.21, 1.51],       # ponta do pé bate no chão (calcanhar apoiado)
        "pe_leve": 4.75,                # última batidinha leve do pé
        "dedos": (0.64, 1.6),           # dedos tamborilando no braço junto com o pé (bem baixinho)
        "suspiro": (1.52, 1.8, 2.12),   # enche o peito até o meio, solta o ar até o fim (só ar)
        "pulso": (2.2, 2.84),           # descruza e ergue o pulso (roupa); a cabeça chega no relógio no fim
        "dedo": [3.03, 3.25],           # indicador bate no relógio (toque seco)
        "abre": (3.62, 3.75),           # mãos abrem num estalo: começo, pico (roupa + whoosh curto)
        "sacode": (3.95, 4.3),          # segunda sacudida (roupa)
        "volta": (4.5, 4.95),           # volta à pose parada (roupa leve)
        "tique": (0.33, 0.5, 4.83),     # relógio de fundo: primeiro tique, intervalo, último (longe dos toques)
    },
    "chora_nao": {                      # "Chora Não" (provocação; tempos da animação pronta)
        "LEN": 4.6,
        "puxa": (0.0, 0.12),            # puxa o ar (fungada)
        "punhos": (0.05, 0.33),         # punhos vão aos olhos (roupa) e encostam no fim
        "solucos": [[0.46, 0.58, 0.70], [1.60, 1.71, 1.82]],   # soluços: notas curtas do trombone, descendo
        "buaa": [(0.82, 1.05), (1.93, 2.2)],   # "BUÁÁ" de cabeça para cima: nota longa (o 4º soluço, 1,93, já é
                                        # o começo do 2º; a última nota tem vibrato e "uá-uá")
        "birra": (1.05, 1.6),           # birra (roupa sacudindo)
        "pe": 1.36,                     # pé batendo no chão (com um "bomp" do trombone)
        "para": 2.2,                    # o choro corta seco (silêncio)
        "susto": (2.2, 2.3),            # mãos saltam do rosto ("surpresa!"), roupa curtinha
        "aponta": 2.62,                 # braço chega apontando o inimigo
        "cutuca": [2.6, 2.8],           # cutucadas no ar
        "risada": [(2.6, 3.35), (3.4, 4.05)],  # 2 levas de "rá-rá-rá" (laugh7); a 2ª começa jogando a cabeça
        "volta": (4.1, 4.6),            # volta ao parado (roupa leve)
    },
    "gargalhada": {                     # "Gargalhada" (provocação; tempos da animação pronta)
        "LEN": 4.2,
        "aponta": (0.05, 0.33),         # dedo aponta (roupa)
        "has": [(0.33, 0.7),            # cada "HA": (pico, força 0..1); começa ~67 ms antes do pico, dura ~0,2 s
                (0.63, 1.0), (0.83, 0.95), (1.03, 0.9), (1.23, 0.9), (1.43, 0.85), (1.63, 0.8), (1.83, 0.75),
                (2.10, 0.85), (2.30, 1.0), (2.50, 0.85), (2.70, 1.0), (2.90, 0.7),     # jogado para trás
                (3.10, 0.45), (3.30, 0.32), (3.50, 0.2)],                              # fracos, limpando a lágrima
        "puxa": (1.9, 2.05),            # puxa o ar (fôlego da gravação)
        "tras": (1.95, 2.15),           # joga o corpo para trás (roupa)
        "tapas": [2.30, 2.70],          # tapas na coxa (palma no short), junto com um "HA"
        "lagrima": (3.15, 3.4),         # limpa a lágrima (roupa leve)
        "solta": (3.6, 4.1),            # solta o ar / "ai, ai" (sopro + murmúrio da gravação)
        "volta": (3.6, 4.15),           # volta ao parado (roupa)
    },
    "pistoleiro": {                     # "Pistoleiro" (provocação, pistola holográfica ciano; animação pronta)
        "LEN": 5.2,
        "coldre": (0.05, 0.4),          # mão vai ao coldre (roupa) e encosta no fim
        "saque": (0.5, 0.9),            # saque (whoosh)
        "materializa": (0.5, 0.78),     # pistola materializa (holograma ligando)
        "mira": 0.76,                   # chega na mira: trava de energia (zap + clique)
        "engancha": (0.92, 1.0),        # solta o cabo e engancha o indicador (cliquezinho)
        "giros": [(1.0, 1.5), (1.5, 2.0)],  # voltas no dedo, acelerando (whoosh por volta + zunido)
        "pega": 2.05,                   # pega o cabo (estalo)
        "aponta": (2.07, 2.3),          # aponta para cima (roupa)
        "gatilho": 2.37,                # dedo puxa o gatilho (clique + carga subindo até o tiro)
        "tiro": 2.45,                   # tiro de energia ("pew" com eco curto)
        "coice": 2.48,                  # coice (roupa)
        "boca": (2.8, 3.05),            # traz o cano até a boca (roupa)
        "sopro": (3.22, 3.41, 3.6),     # sopro no cano: começo, pico, fim
        "giro_final": (3.87, 4.035, 4.2),   # giro rápido: começo, meia volta, fim
        "pega_final": 4.23,             # pega de novo (clique)
        "guarda": 4.42,                 # guarda no coldre (clique + couro)
        "desliga": (4.42, 4.62),        # pistola some (holograma desligando)
        "volta": (4.6, 5.2),            # pose de confiança e volta ao parado (roupa leve)
    },
    "samurai": {                        # "Samurai" (estilo, katana de energia vermelha; animação pronta)
        "LEN": 5.0,
        "respira": 0.14,                # respira (fungada curtinha)
        "pe": (0.05, 0.32),             # pé direito à frente (roupa + pisada leve)
        "mao": 0.42,                    # mão no cabo (couro)
        "aparece": (0.5, 0.58),         # o cabo holográfico acende
        "saque": (0.6, 0.84),           # lâmina sai da bainha: raspada subindo + acende; "shing" quando a ponta sai
        "corte0": (0.82, 0.90, 1.0),    # corte horizontal do saque: começo, pico, fim
        "giro": (1.13, 1.23, 1.43),     # giro da katana (swoosh leve): começo, pico, fim
        "alta": (1.46, 1.6),            # postura alta (roupa)
        "cortes": [(1.72, 1.80, 1.98), (2.52, 2.60, 2.79)],   # cortes fortes (swoosh pesado): começo, pico, fim
        "param": [1.08, 2.03, 2.86],    # o golpe para (o corpo trava)
        "subida": (2.33, 2.47),         # subida rápida (swoosh curto)
        "varre": (2.93, 3.13),          # varrida leve até a pose final
        "impacto": 3.13,                # pose final: tom grave de impacto, o zumbido baixa
        "pausa": (3.18, 3.9),           # pausa: respira fundo, só o zumbido baixo
        "embainha": (3.9, 4.3, 4.48),   # movimento, entra na bainha (raspada descendo), clique do encaixe
        "some": (3.98, 4.65),           # a lâmina some da ponta para o cabo (o zumbido cai); o cabo some no fim
        "volta": (4.5, 5.0),            # volta ao parado (roupa)
    },
    "campeao": {                        # "Campeão" (comemoração, troféu holográfico dourado; animação pronta)
        "LEN": 4.8,
        "junta": (0.0, 0.45),           # junta as mãos na frente do peito (roupa leve)
        "liga": (0.5, 0.9),             # troféu materializa de baixo para cima (holograma subindo, brilhos)
        "alcas": [0.66, 0.76],          # as mãos fecham nas alças (toquinhos de vidro)
        "peso": 0.86,                   # o troféu "pesa" (baque grave curto)
        "impulso": (0.86, 1.02),        # impulso para baixo (roupa)
        "ergue": (1.02, 1.35),          # ergue (tercinas dos metais subindo); lá em cima em 1,35: ataque dos
                                        # metais, prato, tímpano e a torcida explode
        "sacode": [1.76, 2.16],         # sacudidas: acentos (cada uma com nota de impulso na descida, 0,26 s antes)
        "vibra": (1.45, 2.5),           # o corpo vibra lá em cima (acordes tremendo)
        "desce": (2.42, 2.82),          # desce até o peito (arpejo descendo)
        "vira": [3.02, 3.3],            # mostra para a frente: vira para um lado e para o outro (acentos)
        "troca": (3.3, 3.5, 3.55),      # direita sai da alça, fecha na haste, esquerda solta (toquinhos)
        "so_direita": (3.56, 3.84),     # ergue só com a direita (escalinha dos metais subindo)
        "punho": [3.74, 3.98],          # puxadas do punho: "tã-dãã" final (o 2º longo, com prato)
        "desliga": (4.1, 4.38),         # troféu some de cima para baixo (holograma descendo)
        "volta": (4.3, 4.8),            # volta ao parado (roupa leve)
        "torcida": (1.33, 4.6),         # torcida gravada: explode no alto, volta a crescer no final, some
    },
    "bandeira": {                       # "Bandeira" (comemoração, bandeira de pano)
        "LEN": 5.4,
        "liga": (0.4, 0.9),             # bandeira materializa (holograma curto)
        "ergue": (1.04, 1.32),          # ergue com as duas mãos (a esquerda pega a haste em 1,0)
        "arcos": [(1.52, 1.88), (1.88, 2.22), (2.22, 2.56), (2.56, 2.90)],  # 4 arcos acima da cabeça (whoosh + pano forte)
        "viradas": [1.91, 2.25, 2.59, 2.93],  # o pano estala ao virar de lado
        "finca": 3.38,                  # golpe 3,26-3,38: baque na terra + pedrinhas + vinheta heroica
        "tremula": (3.5, 4.7),          # solta em 3,5: tremulando sozinha (pano leve)
        "desliga": (4.7, 5.0),          # some (holograma desligando)
    },
    "passinho": {                       # "Passinho" (dança; tempos da animação pronta)
        "LEN": 6.4,
        "bpm": 120,
        "inicio": 0.3,                  # batida 1 (batidas em 0,3 + 0,5*k; os joelhos quicam em todas)
        "batidas": 12,                  # a 12ª (5,8) é o acento final: parada seca, depois some até LEN
        "pisa": [0.8, 1.8, 2.8, 5.3, 6.34],  # pés pisando
        "ponta": [1.3, 2.3],            # toques de ponta
        "joelho": 2.55,                 # joelho alto
        "calcanhar": [0.3, 3.3, 3.55, 3.8, 4.05],  # calcanhar estalando (nas batidas 7-8 a cada 0,25 s)
        "giros": [4.3, 4.8],            # giros do tronco (varrida)
        "afunda": 5.3,                  # afundada antes da pose final
    },
    "robo": {                           # "Robô" (dança; tempos da animação pronta)
        "LEN": 6.0,
        "bpm": 120,
        "inicio": 0.3,                  # batida 1 (batidas em 0,3 + 0,5*k)
        "estalos": [0.3, 0.8, 1.3, 1.8, 2.3, 2.8, 3.3, 3.8, 4.3, 4.8],   # estalos fortes: pose trava (servo)
        "contra": [1.05, 1.55, 2.05, 2.55, 3.05, 3.55, 4.05, 4.55],      # estalos menores (contratempos)
        "adianta": 0.015,               # os contratempos caem um pouco antes na animação
        "treme": 0.2,                   # tremida depois de cada estalo (motor freando)
        "passos": [4.05, 4.55],         # marcha: pé metálico pisando
        "engasgo": 4.83,                # desligar: engasgo
        "cai": (4.87, 5.07),            # cabeça e tronco caem (motor caindo de tom), baque no fim
        "espasmo": 5.13,                # espasmo; braços soltos até "soltos"
        "soltos": 5.25,
        "religa": 5.3,                  # tranco do religar (subida + bipe): o acento mais forte
        "treme_forte": 5.57,            # treme forte até aqui
        "final": 5.7,                   # estalo final de volta à pose parada; depois silêncio
    },
    "guitarra": {                       # "Solo de Guitarra" (dança, guitarra holográfica roxa; animação pronta)
        "LEN": 6.0,
        "agacha": 0.22,                 # agacha (roupa)
        "pulo": (0.36, 0.62, 0.8),      # pula, aterrissa pela ponta, agacha fundo até o fim
        "liga": (0.4, 0.7),             # guitarra aparece (holograma subindo junto com o pulo)
        "bpm": 120,
        "base": 0.7,                    # 1ª palhetada forte; batidas em 0,7 + 0,5*k
        "cruza": 0.01,                  # a palheta cruza as cordas ~0,01 s depois do tempo
        "troca": [1.7, 2.2],            # o acorde sobe em 1,7 e volta em 2,2
        "deslize": (2.55, 2.72),        # deslize para o agudo
        "solo": 2.7,                    # solo agudo
        "trinado": (3.0, 4.0),          # trinado (8 Hz) com vibrato (6 Hz)
        "acentos": [3.2, 3.7],          # acentos do solo (palhetada forte, o trinado sobe)
        "moinho": (4.2, 4.3, 4.42, 4.52, 4.6),   # moinho do braço: começo, embaixo, atrás, no alto, na frente
        "acorde": 4.7,                  # acorde final, o golpe mais forte (+ prato), soa até a guitarra sumir
        "desliga": (5.2, 5.54),         # guitarra some (o acorde cai junto); a música acaba até 5,6
        "passos": [(5.52, 5.7), (5.72, 5.89)],   # fecha as pernas: passos bem leves
    },
}

# volume médio (dB, como o mean_volume do ffmpeg) de cada som; o pico fica em -2 dBFS
ALVO = {"esperando": -21.0, "chora_nao": -19.5, "gargalhada": -19.5, "pistoleiro": -19.5, "samurai": -19.0,
        "campeao": -18.5, "bandeira": -19.0, "passinho": -18.0, "robo": -18.0, "guitarra": -18.0}

SR = 44100
AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.normpath(os.path.join(AQUI, "..", "..", "assets", "sfx", "emotes"))
FONTES = os.path.join(AQUI, "fontes")
rng = np.random.default_rng(0)


# ============================================================================================================
# ferramentas comuns
# ============================================================================================================
def semente(nome):
    """gerador aleatório com semente fixa por gesto"""
    global rng
    rng = np.random.default_rng(zlib.crc32(nome.encode("utf-8")))


def db(x):
    return 10.0 ** (x / 20.0)


def ns(d):
    return max(0, int(round(d * SR)))


def eixo(d):
    return np.arange(ns(d)) / SR


def ruido(n):
    return rng.standard_normal(n)


def mix(y, t0, s, g=1.0):
    """soma o som s na faixa y a partir de t0 (s)"""
    i = int(round(t0 * SR))
    a = max(0, -i)
    i = max(0, i)
    n = min(len(s) - a, len(y) - i)
    if n > 0:
        y[i:i + n] += g * s[a:a + n]
    return y


def p1(x):
    """pico em 1"""
    m = np.max(np.abs(x)) if len(x) else 0.0
    return x / m if m > 0 else x


def rms_db(x):
    return 20 * np.log10(np.sqrt(np.mean(np.square(x))) + 1e-12)


def hz(nome):
    """nome de nota -> Hz ("A4" = 440, "C#3", "Bb2")"""
    s = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}[nome[0].upper()]
    r = nome[1:]
    while r and r[0] in "#b":
        s += 1 if r[0] == "#" else -1
        r = r[1:]
    return 440.0 * 2 ** ((s + 12 * (int(r) - 4)) / 12)


# ---------- envelopes ----------
def suave(u):
    """0..1 com tangente zero nas pontas"""
    u = np.clip(u, 0.0, 1.0)
    return u * u * (3 - 2 * u)


def janela(t, a, b, sa=0.01, sb=0.01):
    """1 entre a e b, bordas suaves (sa entrando, sb saindo)"""
    return suave((t - a) / max(sa, 1e-6)) * suave((b - t) / max(sb, 1e-6))


def ad(t, t0, a, dec):
    """ataque suave (a s) a partir de t0 e queda exponencial (constante dec)"""
    tt = t - t0
    e = np.where(tt < a, suave(tt / max(a, 1e-6)), np.exp(-np.maximum(tt - a, 0) / dec))
    return np.where(tt < 0, 0.0, e)


def linhas(t, pts):
    """envelope por pontos [(t, v), ...]"""
    p = np.asarray(pts, float)
    return np.interp(t, p[:, 0], p[:, 1])


def lento(n, fc, amp=1.0):
    """ruído lento (variação orgânica), média 0, pico ~amp"""
    return p1(pb(ruido(n + ns(0.3)), fc, 2)[ns(0.3):]) * amp


# ---------- filtros ----------
def _sos(f, tipo, o):
    return signal.butter(o, f, tipo, fs=SR, output="sos")


def pb(x, f, o=2):
    return signal.sosfilt(_sos(min(f, SR * 0.49), "lowpass", o), x)


def pa(x, f, o=2):
    return signal.sosfilt(_sos(f, "highpass", o), x)


def pf(x, f1, f2, o=2):
    return signal.sosfilt(_sos([f1, min(f2, SR * 0.49)], "bandpass", o), x)


def eq(x, f, g_db, q=1.0, tipo="pico"):
    """equalizador (biquad): "pico", "graves" (prateleira) ou "agudos" (prateleira)"""
    A = 10 ** (g_db / 40)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    c = np.cos(w)
    if tipo == "pico":
        b = [1 + al * A, -2 * c, 1 - al * A]
        a = [1 + al / A, -2 * c, 1 - al / A]
    else:
        s = 2 * np.sqrt(A) * al
        if tipo == "graves":
            b = [A * ((A + 1) - (A - 1) * c + s), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - s)]
            a = [(A + 1) + (A - 1) * c + s, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - s]
        else:
            b = [A * ((A + 1) + (A - 1) * c + s), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - s)]
            a = [(A + 1) - (A - 1) * c + s, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - s]
    return signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], x)


def svf(x, fc, q=0.7, modo="pb"):
    """filtro de estado variável com corte (e Q) mudando a cada amostra: "pb", "pf" (ganho 1 no centro), "pa" """
    n = len(x)
    fc = np.clip(np.broadcast_to(np.asarray(fc, float), (n,)), 15.0, SR * 0.45)
    k = 1.0 / np.broadcast_to(np.asarray(q, float), (n,))
    g = np.tan(np.pi * fc / SR)
    a1 = 1.0 / (1.0 + g * (g + k))
    a2 = g * a1
    a3 = g * a2
    xs, A1, A2, A3 = x.tolist(), a1.tolist(), a2.tolist(), a3.tolist()
    lo = [0.0] * n
    ba = [0.0] * n
    s1 = s2 = 0.0
    for i in range(n):
        v3 = xs[i] - s2
        v1 = A1[i] * s1 + A2[i] * v3
        v2 = s2 + A2[i] * s1 + A3[i] * v3
        s1 = 2.0 * v1 - s1
        s2 = 2.0 * v2 - s2
        lo[i] = v2
        ba[i] = v1
    lo = np.array(lo)
    ba = np.array(ba)
    if modo == "pb":
        return lo
    if modo == "pf":
        return ba * k
    return x - k * ba - lo


# ---------- osciladores ----------
def fase(f, n=None):
    """fase (rad) de uma frequência fixa (com n) ou que muda a cada amostra"""
    if np.isscalar(f):
        return 2 * np.pi * f * np.arange(n) / SR
    return 2 * np.pi * np.cumsum(f) / SR


def _blep(p, dt):
    y = np.zeros_like(p)
    m = p < dt
    u = p[m] / dt[m]
    y[m] = u + u - u * u - 1.0
    m = p > 1.0 - dt
    u = (p[m] - 1.0) / dt[m]
    y[m] = u * u + u + u + 1.0
    return y


def serra(f, n, p0=None):
    """dente de serra sem serrilhado (polyBLEP)"""
    dt = np.broadcast_to(np.asarray(f, float), (n,)) / SR
    p = ((rng.random() if p0 is None else p0) + np.cumsum(dt)) % 1.0
    return 2.0 * p - 1.0 - _blep(p, dt)


def quadrada(f, n, pw=0.5, p0=None):
    """onda quadrada/pulso sem serrilhado (pw = largura do pulso)"""
    dt = np.broadcast_to(np.asarray(f, float), (n,)) / SR
    p = ((rng.random() if p0 is None else p0) + np.cumsum(dt)) % 1.0
    q = (p + 1.0 - pw) % 1.0
    return (2 * p - _blep(p, dt)) - (2 * q - _blep(q, dt))


def aditivo(ph, amps):
    """soma de harmônicos k*ph; amps[k-1] (número ou vetor) = amplitude do harmônico k"""
    y = np.zeros(len(ph))
    for k, a in enumerate(amps, 1):
        y += a * np.sin(k * ph)
    return y


def modos(d, fs, taus, amps, jit=0.0):
    """ressonâncias amortecidas (metal, vidro, madeira)"""
    t = eixo(d)
    y = np.zeros(len(t))
    for f, tau, a in zip(fs, taus, amps):
        f2 = f * (1 + rng.uniform(-jit, jit))
        if f2 < SR * 0.45:
            y += a * np.sin(2 * np.pi * f2 * t + rng.uniform(0, 2 * np.pi)) * np.exp(-t / tau)
    return y * suave(t / 0.0004)


# ---------- efeitos ----------
def ir_sala(rt=0.35, pre=0.005, escuro=1.0):
    """resposta de uma sala pequena (ruído decaindo, agudos morrem antes, primeiras reflexões)"""
    d = rt * 1.25
    t = eixo(d)
    n = len(t)
    ir = np.zeros(n)
    for lo, hi, k in ((60, 500, 1.15), (500, 3200, 1.0), (3200, 14000, 0.55 / escuro)):
        ir += pf(ruido(n), lo, hi, 2) * np.exp(-6.9 * t / (rt * k))
    ref = np.max(np.abs(ir[:ns(0.03)]))
    for _ in range(9):
        tr = rng.uniform(0.002, 0.024)
        ir[ns(tr)] += rng.choice([-1.0, 1.0]) * rng.uniform(0.4, 1.0) * ref * 2.5 * np.exp(-tr / 0.02)
    ir *= suave(t / 0.003)
    ir = np.concatenate([np.zeros(ns(pre)), ir])
    return ir / np.sqrt(np.sum(ir ** 2))


def sala(x, rt=0.35, mix_=0.18, pre=0.005, lo=160, hi=7500, escuro=1.0):
    """reverberação curta de sala pequena (mix_ = quanto do som molhado entra)"""
    w = signal.fftconvolve(x, ir_sala(rt, pre, escuro))[:len(x)]
    return x + mix_ * pf(w, lo, hi, 2)


def eco(x, atraso=0.11, ganho=0.35, n=3, corte=3500):
    """ecos curtos que vão ficando abafados"""
    y = x.copy()
    s = x
    for i in range(1, n + 1):
        s = pb(s, corte, 1)
        mix(y, atraso * i, s, ganho ** i)
    return y


def satura(x, k=2.0):
    return np.tanh(k * x) / np.tanh(k)


def comp(x, limiar=-18.0, razao=3.0, ataque=0.004, solta=0.12, joelho=6.0):
    """compressor simples (detector RMS em blocos de 32 amostras)"""
    B = 32
    nb = (len(x) + B - 1) // B
    xp = np.pad(x, (0, nb * B - len(x)))
    lv = 10 * np.log10(np.mean(xp.reshape(nb, B) ** 2, axis=1) + 1e-12)
    ca = np.exp(-B / (SR * ataque))
    cr = np.exp(-B / (SR * solta))
    e = np.empty(nb)
    v = lv[0]
    for i, l in enumerate(lv.tolist()):
        c = ca if l > v else cr
        v = c * v + (1 - c) * l
        e[i] = v
    ov = e - limiar
    gr = np.where(ov <= -joelho / 2, 0.0,
                  np.where(ov >= joelho / 2, ov * (1 - 1 / razao), (1 - 1 / razao) * (ov + joelho / 2) ** 2 / (2 * joelho)))
    g = np.interp(np.arange(len(x)), np.arange(nb) * B + B / 2, db(-gr))
    return x * g


def limita(x, teto_db=-2.0, olha=0.002, solta=0.06):
    """limitador com antecipação: o ganho já está baixo quando o pico chega (nada passa do teto)"""
    teto = db(teto_db)
    L = max(1, ns(olha))
    g = np.minimum(1.0, teto / np.maximum(np.abs(x), 1e-12))
    h = sliding_window_view(np.concatenate([g, np.ones(L - 1)]), L).min(axis=1)
    c = 1.0 - np.exp(-1.0 / (SR * solta))
    r = h.tolist()
    v = 1.0
    for i in range(len(r)):
        v += (1.0 - v) * c
        if r[i] < v:
            v = r[i]
        r[i] = v
    s = np.convolve(np.concatenate([np.ones(L - 1), r]), np.ones(L) / L, mode="valid")
    return np.clip(x * s, -teto, teto)


# ---------- gravações (CC0) ----------
_grav = {}


def gravacao(arq):
    """lê a gravação inteira (mono, 44,1 kHz) pelo ffmpeg"""
    if arq not in _grav:
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(FONTES, arq), "-f", "f32le", "-ac", "1",
                              "-ar", str(SR), "-"], capture_output=True, check=True).stdout
        _grav[arq] = np.frombuffer(raw, np.float32).astype(np.float64)
    return _grav[arq]


def trecho(arq, de, ate, fi=0.01, fo=0.04):
    """pedaço [de, ate] da gravação com fade nas pontas"""
    x = gravacao(arq)[ns(de):ns(ate)].copy()
    a, b = ns(fi), ns(fo)
    if a:
        x[:a] *= suave(np.linspace(0, 1, a))
    if b:
        x[-b:] *= suave(np.linspace(1, 0, b))
    return x


# ---------- fim: corte de graves, fade, volume e gravação ----------
def master(y, alvo, teto=-2.0, fim=0.06):
    """corta abaixo de ~70 Hz, tira estalos nas pontas e acerta o volume médio (limitando os picos no teto)"""
    y = pb(pa(y, 68, 4), 15500, 2)
    y = y - np.mean(y)
    a = ns(0.004)
    y[:a] *= suave(np.linspace(0, 1, a))
    b = ns(fim)
    y[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    g = db(alvo - rms_db(y))
    for _ in range(8):
        z = limita(y * g, teto)
        e = alvo - rms_db(z)
        if abs(e) < 0.03:
            break
        g *= db(e)
    return z, rms_db(y * g) - rms_db(z)


def ler_ogg(arq):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", arq, "-f", "f32le", "-ac", "1", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def grava(nome, y, alvo):
    """volume + Ogg Vorbis mono 44,1 kHz; confere o pico depois de codificar (o Vorbis passa um pouco dos picos
    originais): se passar de -1,6 dBFS, limita de novo com o teto mais baixo, sem mudar a média"""
    os.makedirs(SAIDA, exist_ok=True)
    out = os.path.join(SAIDA, nome + ".ogg")
    teto = -2.0
    for _ in range(6):
        z, gr = master(y, alvo, teto)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "4", "-ac", "1", "-ar", str(SR),
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", "-map_metadata", "-1", out],   # arquivo igual
                       input=np.asarray(z, np.float32).tobytes(), check=True)
        x = ler_ogg(out)
        pk = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
        if pk <= -1.6:
            break
        teto -= pk + 1.65
    return out, len(x) / SR, pk, rms_db(x), gr


# ============================================================================================================
# sons de corpo (roupa, pé, mãos, respiração)
# ============================================================================================================
def roupa(d, forca=1.0, brilho=1.0, pico=0.4, grao=1.0):
    """tecido roçando: chiado em faixa com grãos de atrito, sobe e desce com o movimento"""
    n = ns(d)
    u = eixo(d) / d
    env = np.where(u < pico, suave(u / pico), suave((1 - u) / (1 - pico))) ** 1.4
    sw = pa(pf(ruido(n), 500 * brilho, 5500 * brilho, 2), 300, 2) * (0.6 + 0.4 * lento(n, 16))
    cr = pf((rng.random(n) < 260 * grao * env / SR) * ruido(n), 1400, 7000, 2)
    fofo = pf(ruido(n), 160, 500, 2)
    return p1(p1(sw * env) + 0.55 * p1(cr) * env + 0.16 * p1(fofo * env ** 2)) * forca


def tique(tock=False):
    """tique-taque de relógio mecânico: estalo duplo do escape + ressonâncias da caixa"""
    d = 0.09
    n = ns(d)
    t = eixo(d)
    k = 0.78 if tock else 1.0
    cl = pf(ruido(n), 2500, 11000, 2) * (np.exp(-t / 0.0007) + 0.45 * ad(t, 0.011, 0.0002, 0.0006))
    corpo = modos(d, np.array([2150, 3480, 5160, 1230]) * k, [0.011, 0.007, 0.0045, 0.018], [1.0, 0.55, 0.3, 0.45], 0.01)
    mad = np.sin(2 * np.pi * 540 * k * t) * np.exp(-t / 0.009) * suave(t / 0.0005)
    return p1(0.8 * p1(cl) + p1(corpo) + 0.35 * mad)


def toque_pe(forca=1.0):
    """ponta do sapato batendo no chão: baque curto + estalo da sola"""
    d = 0.22
    n = ns(d)
    t = eixo(d)
    baque = np.sin(fase(135 + 120 * np.exp(-t / 0.008))) * np.exp(-t / 0.03) * suave(t / 0.0008)
    sola = pf(ruido(n), 1000, 5500, 2) * np.exp(-t / 0.005)
    corpo = pf(ruido(n), 300, 1100, 2) * np.exp(-t / 0.018)
    return p1(p1(baque) + 0.55 * p1(sola) + 0.45 * p1(corpo)) * forca


def toque_relogio(forca=1.0):
    """dedo batendo no vidro do relógio de pulso"""
    d = 0.08
    n = ns(d)
    t = eixo(d)
    vidro = modos(d, [3100, 4700, 6900], [0.006, 0.004, 0.003], [1, 0.6, 0.35], 0.03)
    dedo = np.sin(2 * np.pi * 260 * t) * np.exp(-t / 0.012) * suave(t / 0.001)
    cl = pf(ruido(n), 2500, 9000, 2) * np.exp(-t / 0.0012)
    return p1(0.8 * p1(vidro) + 0.7 * p1(dedo) + 0.5 * p1(cl)) * forca


def suspiro(t_in=0.3, t_out=0.8):
    """suspiro (só ar, sem voz): puxa o ar pelo nariz e solta pela boca ("haaah" com formantes descendo)"""
    d = t_in + t_out + 0.05
    n = ns(d)
    t = eixo(d)
    ins = pf(ruido(n), 1600, 7000, 2) * janela(t, 0.0, t_in, t_in * 0.7, 0.04) * (0.8 + 0.2 * lento(n, 12))
    u = np.clip((t - t_in) / t_out, 0, 1)
    e = np.where(t < t_in, 0.0, suave((t - t_in) / 0.06) * (1 - u) ** 1.7) * (0.85 + 0.15 * lento(n, 10))
    src = ruido(n)
    ex = (svf(src, 720 - 240 * u, 4, "pf") + 0.7 * svf(src, 1250 - 330 * u, 6, "pf")
          + 0.35 * svf(src, 2600 - 300 * u, 8, "pf") + 0.1 * pa(src, 4000, 2))
    return p1(0.28 * p1(ins) + p1(ex * e))


def tapa(forca=1.0):
    """tapa na coxa: estalo da pele + baque da carne + pano da calça"""
    d = 0.3
    n = ns(d)
    t = eixo(d)
    pele = pf(ruido(n), 900, 8000, 2) * np.exp(-t / 0.006)
    carne = np.sin(fase(115 + 90 * np.exp(-t / 0.006))) * np.exp(-t / 0.045)
    pano = pf(ruido(n), 250, 1800, 2) * np.exp(-t / 0.025)
    return p1((p1(pele) + 0.75 * p1(carne) + 0.5 * p1(pano)) * suave(t / 0.0004)) * forca


def whoosh(d, pico=0.55, f_lo=300.0, f_hi=2500.0, q=2.0, peso=0.0, tom=0.0):
    """deslocamento de ar: ruído com filtro que sobe e desce junto com a força (pico = fração do tempo)"""
    n = ns(d)
    u = eixo(d) / d
    env = np.where(u < pico, suave(u / pico) ** 1.5, suave((1 - u) / (1 - pico)) ** 1.2)
    fc = f_lo * (f_hi / f_lo) ** env
    src = ruido(n)
    y = svf(src, fc, q, "pf") * env
    if peso:
        y = p1(y) + peso * p1(pf(src, 100, 420, 2) * env ** 1.5)
    if tom:
        y = p1(y) + tom * p1(svf(ruido(n), fc * 1.7, 12, "pf") * env)
    return p1(y)


# ============================================================================================================
# holograma, armas de energia, cliques
# ============================================================================================================
def _picote(n, d, de, ate, bloco=0.011):
    """porta liga/desliga em blocos (textura digital), chance de ligado indo de "de" até "ate" em d segundos"""
    B = max(1, ns(bloco))
    nb = n // B + 1
    pr = np.clip(de + (ate - de) * np.arange(nb) * B / SR / d, 0, 1)
    return pb((rng.random(nb) < pr).repeat(B)[:n].astype(float), 250, 1)


def holo_liga(d=0.4, f0=180.0, f1=2200.0, cauda=0.6, nbrilho=14, notas=None, peso=1.0):
    """holograma materializando: varredura subindo com textura digital picotada, chiado, brilhos e um "tim" final"""
    T = d + cauda
    n = ns(T)
    t = eixo(T)
    u = np.clip(t / d, 0, 1)
    f = f0 * (f1 / f0) ** (u ** 0.8)
    ph = fase(f)
    tom = (np.sin(ph) + 0.5 * np.sin(2 * ph + 0.4) + 0.3 * np.sin(3 * ph + 1.1) + 0.15 * np.sin(5 * ph)) \
        * (1 + 0.4 * np.sin(2 * np.pi * 33 * t))
    et = suave(t / (0.7 * d)) * janela(t, -1, d + 0.02, 0.01, 0.05)
    gate = _picote(n, d, 0.3, 1.2)
    ch = svf(ruido(n), f * 1.3, 1.6, "pf")
    y = (0.55 * p1(tom) * gate + 0.5 * p1(ch) * (0.4 + 0.6 * gate)) * et
    y += 0.45 * peso * np.sin(fase(75 + 70 * u)) * suave(t / d) * np.exp(-np.maximum(t - d, 0) / 0.1)
    for _ in range(nbrilho):
        ti = rng.uniform(0.35, 1.25) * d
        fi = rng.uniform(2600, 7500) if notas is None else rng.choice(notas) * 2 ** rng.integers(1, 3)
        tt = np.maximum(t - ti, 0)
        y += (t >= ti) * np.sin(2 * np.pi * fi * tt) * np.exp(-tt / rng.uniform(0.03, 0.1)) \
            * rng.uniform(0.06, 0.16) * suave(tt / 0.002)
    fins = [f1 * 1.5, f1 * 2.25, f1 * 3.0] if notas is None else [x * 4 for x in notas[:4]]
    tt = np.maximum(t - d, 0)
    for i, fi in enumerate(fins):
        y += (t >= d) * np.sin(2 * np.pi * fi * tt + i) * np.exp(-tt / 0.3) * 0.11 * suave(tt / 0.004)
    return p1(y * suave((T - t) / (0.5 * cauda)))


def holo_desliga(d=0.35, f0=2000.0, f1=150.0, peso=1.0, nfaisca=8):
    """holograma sumindo: varredura descendo, picote cada vez mais falhado, faíscas e um "blip" final"""
    T = d + 0.25
    n = ns(T)
    t = eixo(T)
    u = np.clip(t / d, 0, 1)
    f = f0 * (f1 / f0) ** (u ** 1.2)
    ph = fase(f)
    tom = (np.sin(ph) + 0.5 * np.sin(2 * ph + 0.4) + 0.3 * np.sin(3 * ph + 1.1)) * (1 + 0.4 * np.sin(2 * np.pi * 29 * t))
    et = suave(t / 0.012) * (1 - u) ** 0.7 * (t < d)
    gate = _picote(n, d, 1.1, 0.15)
    ch = svf(ruido(n), f * 1.3, 1.6, "pf")
    y = (0.55 * p1(tom) * gate + 0.5 * p1(ch) * (0.4 + 0.6 * gate)) * et
    y += 0.35 * peso * np.sin(fase(150 - 70 * u)) * suave(t / 0.02) * (1 - u) ** 2 * (t < d)
    for _ in range(nfaisca):
        ti = rng.uniform(0.0, 0.7) * d
        tt = np.maximum(t - ti, 0)
        y += (t >= ti) * pf(ruido(n), 3000, 10000, 2) * np.exp(-tt / 0.004) * rng.uniform(0.1, 0.3)
    tt = np.maximum(t - d, 0)
    y += (t >= d) * np.sin(2 * np.pi * 1250 * tt) * np.exp(-tt / 0.018) * suave(tt / 0.002) * 0.25
    return p1(y)


def pew():
    """tiro de energia: zap que despenca de tom (FM), estalo no ataque, peso grave; eco curto"""
    d = 0.4
    n = ns(d)
    t = eixo(d)
    ph = fase(300 + 2400 * np.exp(-t / 0.04))
    zap = 0.7 * np.sin(ph + 1.4 * np.sin(1.5 * ph)) + 0.35 * np.tanh(3 * np.sin(ph))
    env = suave(t / 0.0015) * np.exp(-t / 0.075)
    at = pf(ruido(n), 2500, 11000, 2) * np.exp(-t / 0.006)
    grave = np.sin(fase(100 + 160 * np.exp(-t / 0.03))) * np.exp(-t / 0.07) * suave(t / 0.002)
    y = p1(zap * env) + 0.4 * p1(at) + 0.55 * p1(grave)
    return p1(eco(p1(y), 0.085, 0.38, 3, 3000))


def sopro(d=0.5, pico=0.3):
    """sopro de ar no cano: ruído com ressonância de tubo, cresce até o pico (fração de d) e some"""
    n = ns(d)
    t = eixo(d)
    tp = pico * d
    env = np.where(t < tp, suave(t / tp) ** 0.6, suave((d - t) / (d - tp)) ** 1.3) * (0.85 + 0.15 * lento(n, 9))
    src = ruido(n)
    ar = (p1(pf(src, 450, 4500, 2)) + 0.9 * p1(svf(src, 1650, 5, "pf")) + 0.45 * p1(svf(src, 3300, 6, "pf"))
          + 0.2 * p1(pa(src, 6000, 2)))
    return p1(ar * env)


def clique(f=3200.0, grave=0.35, dec=1.0):
    """clique mecânico pequeno (metal/plástico)"""
    d = 0.12
    n = ns(d)
    t = eixo(d)
    m = modos(d, [f, f * 1.47, f * 2.12, f * 2.93], np.array([0.012, 0.008, 0.005, 0.0035]) * dec,
              [1, 0.6, 0.4, 0.25], 0.02)
    c = pf(ruido(n), 2000, 12000, 2) * np.exp(-t / 0.0006)
    k = np.sin(2 * np.pi * f * 0.2 * t) * np.exp(-t / 0.008) * suave(t / 0.0005)
    return p1(p1(m) + 0.7 * p1(c) + grave * k)


def trava_energia(f=1800.0):
    """trava de energia (a arma holográfica fica pronta): clique + "bip" curtinho subindo + chiado elétrico"""
    d = 0.2
    n = ns(d)
    t = eixo(d)
    ph = fase(f * (0.55 + 0.45 * suave(t / 0.035)))
    b = (np.sin(ph) + 0.35 * np.sin(2 * ph + 0.5)) * np.exp(-t / 0.045) * suave(t / 0.002)
    z = pf(ruido(n), 3000, 11000, 2) * np.exp(-t / 0.015) * (np.sin(2 * np.pi * 120 * t) > 0)
    y = np.zeros(n)
    mix(y, 0, clique(f * 1.7, 0.3), 1.0)
    return p1(y + 0.8 * p1(b) + 0.35 * p1(z))


def coldre_couro(forca=1.0):
    """arma encostando no coldre de couro: baque curto e abafado + roçar do couro"""
    d = 0.15
    n = ns(d)
    t = eixo(d)
    bq = np.sin(fase(170 + 130 * np.exp(-t / 0.008))) * np.exp(-t / 0.03) * suave(t / 0.001)
    r = pf(ruido(n), 500, 3500, 2) * np.exp(-t / 0.02)
    return p1(p1(bq) + 0.6 * p1(r)) * forca


# ============================================================================================================
# bateria
# ============================================================================================================
_HH = [205.3, 304.4, 369.6, 522.7, 540.0, 800.0]   # osciladores do chimbal (metálico, inarmônico)


def bumbo(corpo=90.0, ini=230.0, dec=0.11, clique_=1.0, drive=1.4, d=0.5):
    """bumbo: corpo com o tom caindo (grave entre 80 e 200 Hz) + "toc" médio e clique do batedor (é o que se ouve
    no alto-falante do celular); a saturação engorda o ataque e o decaimento vem depois dela (não embola)"""
    n = ns(d)
    t = eixo(d)
    f = corpo + (ini - corpo) * np.exp(-t / 0.025)
    e = np.exp(-t / (2 * dec))
    c = satura(np.sin(fase(f)) * e * suave(t / 0.0006), drive) * e
    toc = pf(ruido(n), 700, 2600, 2) * np.exp(-t / 0.008)
    k = (pf(ruido(n), 1800, 8000, 2) * np.exp(-t / 0.0022) + 0.8 * np.sin(2 * np.pi * 3200 * t) * np.exp(-t / 0.0012))
    return p1((p1(c) + 0.22 * p1(toc) + 0.35 * clique_ * p1(k)) * suave((d - t) / 0.1))


def caixa(tom=185.0, dec=0.15, d=0.45):
    """caixa: pele (2 modos com o tom caindo) + esteira (ruído em camadas) + estalo"""
    n = ns(d)
    t = eixo(d)
    pele = (np.sin(fase(tom * (1 + 0.25 * np.exp(-t / 0.008)))) * np.exp(-t / 0.055)
            + 0.5 * np.sin(fase(tom * 1.62 * (1 + 0.2 * np.exp(-t / 0.006)))) * np.exp(-t / 0.035))
    r = ruido(n)
    corpo = pf(r, 1000, 5000, 2) * np.exp(-t / (dec * 0.6))
    est = pa(r, 5500, 2) * np.exp(-t / dec)
    crack = pf(ruido(n), 1800, 9000, 2) * np.exp(-t / 0.0018)
    y = 0.75 * p1(pele) + 0.9 * p1(corpo) + 0.45 * p1(est) + 0.5 * p1(crack)
    return p1(satura(p1(y), 1.3) * suave(t / 0.0004) * suave((d - t) / 0.12))


def palmas(d=0.4):
    """palmas: 4 estalos rapidinhos (as mãos não batem juntas) + cauda de ruído filtrado"""
    n = ns(d)
    t = eixo(d)
    y = np.zeros(n)
    off = 0.0
    for _ in range(4):
        tt = np.maximum(t - off, 0)
        y += (t >= off) * pf(ruido(n), 900, 3200, 2) * np.exp(-tt / 0.0035) * rng.uniform(0.7, 1.0)
        off += rng.uniform(0.006, 0.011)
    tt = np.maximum(t - off + 0.008, 0)
    cauda = pf(ruido(n), 800, 2800, 2) * np.exp(-tt / 0.07) * (t >= off - 0.008)
    return p1((p1(y) + 0.55 * p1(cauda)) * suave((d - t) / 0.03))


def chimbal(aberto=False):
    """chimbal: osciladores quadrados inarmônicos + ruído agudo; fechado curto, aberto longo"""
    d = 0.5 if aberto else 0.12
    n = ns(d)
    t = eixo(d)
    met = pa(pf(sum(quadrada(f * 1.3, n) for f in _HH), 6500, 13500, 4), 5000, 4)
    r = pa(ruido(n), 7000, 2)
    env = np.exp(-t / (0.3 if aberto else 0.036)) * suave(t / 0.0005)
    return p1((0.5 * p1(met) + 0.7 * p1(r)) * env * suave((d - t) / (0.15 if aberto else 0.03)))


def prato(d=1.8, brilho=1.0):
    """prato de ataque: parciais metálicos densos + ruído, cauda longa"""
    n = ns(d)
    t = eixo(d)
    met = pa(pf(sum(quadrada(f * m, n) for f in _HH for m in (1.0, 1.43, 2.11)), 3500 * brilho, 14000, 4), 2500, 4)
    r = pf(ruido(n), 3000 * brilho, 15000, 2)
    env = (0.6 * np.exp(-t / 0.08) + 0.4 * np.exp(-t / (0.5 * d))) * suave(t / 0.001)
    y = (0.45 * p1(met) + 0.75 * p1(r)) * env + 0.3 * p1(pf(ruido(n), 800, 4000, 2)) * np.exp(-t / 0.03)
    return p1(y * suave((d - t) / (0.3 * d)))


def tom_bat(f=140.0, dec=0.16, d=0.7):
    """tom de bateria"""
    n = ns(d)
    t = eixo(d)
    b = np.sin(fase(f * (1 + 0.35 * np.exp(-t / 0.02)))) * np.exp(-t / dec) * suave(t / 0.0005)
    s = pf(ruido(n), 200, 3000, 2) * np.exp(-t / 0.02)
    return p1(satura(p1(b) + 0.35 * p1(s), 1.3) * suave((d - t) / 0.2))


def taiko(f=95.0, d=1.6):
    """tambor grande: pele grave com o tom caindo + baque + estalo da baqueta"""
    n = ns(d)
    t = eixo(d)
    b = (np.sin(fase(f * (1 + 0.5 * np.exp(-t / 0.015)))) * np.exp(-t / 0.26)
         + 0.4 * np.sin(fase(f * 1.59 * (1 + 0.3 * np.exp(-t / 0.01)))) * np.exp(-t / 0.15))
    s = pf(ruido(n), 150, 1500, 2) * np.exp(-t / 0.03)
    c = pf(ruido(n), 2000, 6000, 2) * np.exp(-t / 0.002)
    return p1(satura(p1(b) + 0.4 * p1(s) + 0.2 * p1(c), 1.3) * suave(t / 0.0006) * suave((d - t) / 0.4))


# ============================================================================================================
# sintetizadores
# ============================================================================================================
def env_nota(t, d, a=0.003, dec=0.1, sus=0.7, rel=0.05):
    """ataque, queda até sus, segura até d e solta em rel"""
    e = suave(t / a) * (sus + (1 - sus) * np.exp(-np.maximum(t - a, 0) / dec))
    return e * suave((d + rel - t) / rel)


def baixo_synth(f, d, corte=650.0, q=1.5, drive=1.8):
    """baixo de sintetizador (grave entre 80 e 200 Hz): serra + quadrada, filtro que abre no ataque"""
    T = d + 0.04
    n = ns(T)
    t = eixo(T)
    o = serra(f, n) + 0.6 * quadrada(f, n) + 0.4 * np.sin(fase(f, n))
    y = svf(o, corte * (1 + 3.5 * np.exp(-t / 0.05)), q, "pb")
    return p1(satura(p1(y) * env_nota(t, d, 0.003, 0.09, 0.7, 0.04), drive))


def stab(fs, d, brilho=3500.0, dec=0.25, voz=3, det=0.12, rel=0.12):
    """acorde curto de sintetizador (serras desafinadas), filtro com envelope rápido"""
    T = d + rel
    n = ns(T)
    t = eixo(T)
    o = np.zeros(n)
    for f in fs:
        for v in range(voz):
            dv = 0.0 if voz == 1 else (2 * v / (voz - 1) - 1) * det
            o += serra(f * 2 ** (dv / 12), n)
    y = svf(o, 450 + brilho * np.exp(-t / 0.07), 1.1, "pb")
    return p1(y * suave(t / 0.002) * np.exp(-t / dec) * suave((T - t) / rel))


def bipe(f, d=0.06, pw=0.5, desliza=0.0):
    """bipe eletrônico (pulso), com deslize de tom opcional (oitavas)"""
    T = d + 0.01
    n = ns(T)
    t = eixo(T)
    ff = f * 2 ** (desliza * np.clip(t / d, 0, 1))
    y = pb(quadrada(ff, n, pw), 6000, 2) * suave(t / 0.002) * suave((T - t) / 0.012)
    return p1(y)


# ============================================================================================================
# guitarra (Karplus-Strong + distorção + caixa do amplificador)
# ============================================================================================================
def corda(f, d, brilho=0.5, abafa=0.0, forca=1.0, pos=0.17, t60=None):
    """corda pinçada (Karplus-Strong com atraso fracionário): f pode mudar no tempo (bend, vibrato);
    abafa = mão abafando (palm mute), 0..1"""
    n = ns(d)
    f = np.broadcast_to(np.asarray(f, float), (n,))
    P = SR / f
    p0 = int(P[0])
    ex = rng.uniform(-1, 1, p0)
    ex = ex - 0.9 * np.roll(ex, max(1, int(pos * p0)))
    ex = pb(ex, 1200 + 6500 * brilho * (1 - 0.7 * abafa), 1) * forca
    E = np.zeros(n)
    E[:p0] = ex[:n]
    if t60 is None:
        t60 = (3.0 - 2.75 * abafa) * (110.0 / f[0]) ** 0.4
    rho = 10 ** (-3.0 / (f[0] * t60))
    dmp = (0.2 + 0.4 * (1 - brilho) + 0.3 * abafa) * min(1.0, (300.0 / f[0]) ** 0.7)   # notas agudas sustentam
    Pc = (P - dmp / (1 - dmp)).tolist()
    E = E.tolist()
    y = [0.0] * n
    lp = 0.0
    for i in range(n):
        rp = i - Pc[i]
        if rp >= 0:
            j = int(rp)
            v = y[j] + (rp - j) * (y[j + 1] - y[j])
        else:
            v = 0.0
        lp = v + dmp * (lp - v)
        y[i] = E[i] + rho * lp
    return np.array(y)


def distorce(x, ganho=25.0, assim=0.15, meio=900.0):
    """distorção de amplificador: realça os médios antes, satura assimétrico (4x a taxa, sem serrilhado)"""
    x = eq(pa(x, 100, 1), meio, 7.0, 0.7)
    u = signal.resample_poly(x, 4, 1)
    u = np.tanh(1.6 * (np.tanh(ganho * u + assim) - np.tanh(assim)))
    return signal.resample_poly(u, 1, 4)


def caixa_amp(x, presenca=4.0):
    """caixa do amplificador: corta graves e agudos (sem chiado de distorção), realça a presença"""
    x = eq(pa(x, 85, 2), 120, 2.5, 0.9)
    x = eq(x, 420, -3.0, 1.0)
    x = eq(x, 2200, presenca, 1.1)
    return eq(pb(x, 5200, 4), 7000, -6.0, 0.7)


# ============================================================================================================
# metais (harmônicos com o "filtro" abrindo no ataque)
# ============================================================================================================
def timbre_metal(f, A, brilho=1.0, formante=1300.0):
    """timbre de metal a partir das curvas de tom (f, Hz) e de força (A, 0..1): os harmônicos agudos crescem com
    a força (o som "abre" no ataque) e a campana realça a região do formante"""
    ph = fase(f)
    f0 = float(np.median(f))
    alfa = 1.0 / (0.7 + 5.0 * brilho * A)
    y = np.zeros(len(f))
    for k in range(1, int(min(40, 15000 / f0)) + 1):
        form = 1.0 + 1.2 * np.exp(-(np.log(f0 * k / formante) / 0.6) ** 2)
        y += A * np.exp(-(k - 1) * alfa) * form * np.sin(k * ph)
    return y


def metal(f, d, forca=1.0, brilho=1.0, vib=0.0, scoop=1.0, formante=1300.0, voz=1, det=6.0, ataque=0.03,
          rel=0.09, sopro_=0.05):
    """nota de metal: subida de tom no começo, excesso no ataque, vibrato nas notas longas (vib = 0..1), sopro no
    ataque; voz = quantos instrumentos juntos (desafinados em det cents, entradas um pouco desencontradas)"""
    T = d + rel
    n = ns(T)
    t = eixo(T)
    y = np.zeros(n)
    for v in range(voz):
        dv = 0.0 if voz == 1 else (2 * v / (voz - 1) - 1) * det
        atr = 0.0 if v == 0 else rng.uniform(0.004, 0.018)
        tt = np.maximum(t - atr, 0)
        c = (dv - 45 * scoop * np.exp(-tt / 0.03) + 4 * lento(n, 3)
             + vib * 22 * np.sin(2 * np.pi * (5.3 + 0.25 * v) * tt + v) * suave((tt - 0.16) / 0.25))
        A = suave(tt / ataque) * (0.82 + 0.25 * np.exp(-tt / 0.07)) * suave((d + rel - tt) / rel) * (t >= atr)
        b = forca * (0.55 + 0.45 * np.exp(-tt / 0.12))
        y += timbre_metal(f * 2 ** (c / 1200), A, brilho * b, formante)
        y += sopro_ * pf(ruido(n), min(f * 3, 4000), min(f * 12, 14000), 2) * np.exp(-tt / 0.03) * (t >= atr) * forca
    return y / voz


# ============================================================================================================
# pano e terra
# ============================================================================================================
def pano_bandeira(d, forca_t, ritmo=10.0):
    """bandeira de pano tremulando: estalos de tecido (dobra e estica) em ritmo irregular + tremular contínuo;
    forca_t = intensidade no tempo (vetor 0..1 do tamanho de d)"""
    n = ns(d)
    t = eixo(d)
    y = np.zeros(n)
    tt = 0.0
    while tt < d:
        k = forca_t[min(ns(tt), n - 1)]
        if k > 0.02:
            nb = ns(rng.uniform(0.05, 0.1))
            s = np.arange(nb) / SR
            b = pf(ruido(nb), rng.uniform(220, 520), rng.uniform(2200, 2600 + 3500 * k), 2) \
                * np.exp(-s / rng.uniform(0.012, 0.03)) * suave(s / 0.002)
            mix(y, tt, p1(b) * k * rng.uniform(0.5, 1.0))
        tt += rng.uniform(0.6, 1.4) / (ritmo * (0.6 + 0.8 * k))
    trem = pf(ruido(n), 150, 1200, 2) * (0.6 + 0.4 * np.sin(2 * np.pi * ritmo * t + 3 * lento(n, 3))) * forca_t
    return p1(p1(y) + 0.35 * p1(trem))


def baque_terra():
    """haste fincada na terra: baque surdo + terra esmagando + toque da madeira"""
    d = 0.5
    n = ns(d)
    t = eixo(d)
    baque = np.sin(fase(105 + 80 * np.exp(-t / 0.018))) * np.exp(-t / 0.09) * suave(t / 0.001)
    abafo = pb(ruido(n), 500, 2) * np.exp(-t / 0.05)
    grao = (rng.random(n) < 0.25) * ruido(n)
    terra = pf(grao, 600, 4500, 2) * np.exp(-t / 0.045)
    mad = modos(d, [380, 910, 1720], [0.06, 0.03, 0.015], [1, 0.5, 0.25], 0.02)
    return p1(p1(baque) + 0.6 * p1(abafo) + 0.5 * p1(terra) + 0.3 * p1(mad))


def pedrinhas(d=0.6, n_=12):
    """pedrinhas pulando e caindo em volta (cada vez mais espaçadas e fracas)"""
    n = ns(d)
    y = np.zeros(n)
    tt = 0.02
    a = 1.0
    for _ in range(n_):
        if tt >= d - 0.02:
            break
        m = ns(0.02)
        s = np.arange(m) / SR
        f = rng.uniform(2200, 6000)
        p = (np.sin(2 * np.pi * f * s) * np.exp(-s / 0.003) + pf(ruido(m), 2000, 9000, 2) * np.exp(-s / 0.0015))
        mix(y, tt, p1(p) * a * rng.uniform(0.5, 1.0))
        tt += rng.uniform(0.015, 0.06) * (1 + 0.15 * _)
        a *= 0.86
    return p1(y)


def vale(x, alvo, raio=0.1):
    """instante (s) de menor volume perto de alvo (para cortar gravação entre dois "ha", nunca no meio)"""
    e = np.sqrt(np.convolve(x ** 2, np.ones(ns(0.02)) / ns(0.02), "same"))
    a, b = max(0, ns(alvo - raio)), min(len(x), ns(alvo + raio))
    return (a + int(np.argmin(e[a:b]))) / SR


def trombone_choro(eventos, fim):
    """trombone com surdina imitando choro (deboche); eventos = (início, fim, nota, tipo):
    "soluco" = nota curtinha que entra acima e cai ("hic"), "buaa" = nota longa que abre "uá" e cai no fim,
    "ultimo" = nota longa com vibrato e a surdina abrindo e fechando ("uá-uá"), cortada seca em fim,
    "bomp" = nota curta e grave (pé batendo)"""
    n = ns(fim)
    t = eixo(fim)
    def _f(nm):                                             # nome de nota ou Hz
        return float(nm) if isinstance(nm, (int, float)) else hz(nm)

    lf = np.full(n, np.log(_f(eventos[0][2])))
    A = np.zeros(n)
    fc = np.full(n, 380.0)
    for t0, t1, nm, tipo in sorted(eventos):
        d = t1 - t0
        tt = t - t0
        m = (t >= t0 - 0.005) & (t < t1 + 0.05)
        l = np.full(n, np.log(_f(nm)))
        if tipo == "soluco":
            l = l + 0.045 * np.exp(-np.maximum(tt, 0) / 0.02) - 0.05 * suave((tt - 0.03) / 0.05)
            a_ = suave(tt / 0.008) * suave((t1 - t) / 0.03) * 0.8
            f_n = (380 + 1500 * suave(tt / 0.03)) * (1 - 0.6 * suave((tt - 0.04) / 0.04))
        elif tipo == "bomp":
            l = l - 0.03 * suave((tt - 0.06) / 0.08)
            a_ = suave(tt / 0.01) * suave((t1 - t) / 0.05) * 0.6
            f_n = (380 + 900 * suave(tt / 0.02)) * (1 - 0.5 * suave((tt - 0.05) / 0.08))
        elif tipo == "buaa":
            l = (l - 0.035 * np.exp(-np.maximum(tt, 0) / 0.035) - 0.06 * suave((tt - (d - 0.12)) / 0.12)
                 + 0.012 * np.sin(2 * np.pi * 5.5 * tt) * suave((tt - 0.08) / 0.1))
            a_ = suave(tt / 0.02) * suave((t1 - t) / 0.04) * 0.95
            f_n = (380 + 1500 * suave(tt / 0.1)) * (1 - 0.45 * suave((tt - (d - 0.1)) / 0.1))
        else:                                               # "ultimo"
            l = l - 0.035 * np.exp(-np.maximum(tt, 0) / 0.035) + 0.026 * np.sin(2 * np.pi * 5.6 * tt) * suave((tt - 0.06) / 0.1)
            a_ = suave(tt / 0.02) * 0.95
            f_n = (380 + 1500 * suave(tt / 0.08)) * (1 + 0.4 * suave((tt - 0.06) / 0.06)
                                                     * np.sin(2 * np.pi * 6.0 * np.maximum(tt - 0.08, 0) - np.pi / 2))
        lf = np.where(m, l, lf)
        A += np.where(m, a_, 0.0)
        fc = np.where(m, np.maximum(fc, f_n), fc)
    f = np.exp(lf) * (1 + 0.002 * lento(n, 5))
    x = timbre_metal(f, np.clip(A, 0, 1), 0.9, 650.0)
    x += 0.04 * pf(ruido(n), 500, 4000, 2) * np.clip(A, 0, 1)                 # ar passando pela surdina
    return 0.75 * svf(x, fc, 2.6, "pb") + 0.45 * svf(x, fc * 1.4, 3.0, "pf")


def arfada(d=0.09):
    """puxada de ar rápida pela boca (entre duas levas de risada)"""
    n = ns(d)
    t = eixo(d)
    src = ruido(n)
    ar = p1(pf(src, 700, 5000, 2)) + 0.7 * p1(svf(src, 1300, 4, "pf")) + 0.5 * p1(svf(src, 2300, 5, "pf"))
    return p1(ar * suave(t / (0.7 * d)) * suave((d - t) / 0.015))


def fungada(d=0.12):
    """fungada (puxa o ar pelo nariz): chiado de ar com ressonância nasal, sobe rápido e corta"""
    n = ns(d)
    t = eixo(d)
    src = ruido(n)
    ar = p1(pf(src, 1200, 6000, 2)) + 0.8 * p1(svf(src, 2600, 4, "pf")) + 0.4 * p1(svf(src, 4800, 5, "pf"))
    return p1(ar * suave(t / (0.6 * d)) * suave((d - t) / 0.02))


# ============================================================================================================
# os 10 gestos (cada função devolve o som inteiro, do tamanho de LEN)
# ============================================================================================================
def esperando(T):
    """tique-taque de relógio o tempo todo, roupa nos movimentos grandes, ponta do pé batendo, dedos tamborilando,
    suspiro (ar), 2 batidinhas no relógio de pulso, mãos abrindo num estalo"""
    y = np.zeros(ns(T["LEN"]))
    ef = np.zeros_like(y)                       # efeitos (vão para a sala)
    t0, passo, t1 = T["tique"]
    k = 0
    while t0 + k * passo <= t1 + 1e-6:
        tk = t0 + k * passo
        olha = T["pulso"][1] - 0.1 <= tk <= T["abre"][0] + 0.05      # olhando o relógio: tique mais presente
        mix(ef, tk, tique(k % 2 == 1), db(-8 if not olha else -4.5) * rng.uniform(0.9, 1.0))
        k += 1
    a, b = T["cruza"]
    mix(ef, a + 0.03, roupa(b - a, pico=0.45), db(-7))
    a, b = T["pulso"]
    mix(ef, a, roupa(b - a, pico=0.4), db(-9.5))
    a, b = T["abre"]                                        # mãos abrem num estalo
    mix(ef, a, roupa(0.3, 1.0, 1.15, pico=(b - a) / 0.3), db(-7))
    mix(ef, a, whoosh(0.28, (b - a) / 0.28, 500, 3000, 2.2), db(-13))
    a, b = T["sacode"]
    mix(ef, a, roupa(b - a, 0.9, 1.1, pico=0.35), db(-10))
    a, b = T["volta"]
    mix(ef, a, roupa(b - a, pico=0.5), db(-13))
    for i, tp in enumerate(T["pe"]):
        mix(ef, tp - 0.07, roupa(0.1, 0.6, 1.2, pico=0.6), db(-24))   # a ponta sobe
        mix(ef, tp, toque_pe(), db([-2.5, -1.5, -2.0][i % 3]))
    mix(ef, T["pe_leve"], toque_pe(0.6), db(-9))
    a, b = T["dedos"]                                       # dedos tamborilando no braço (rolinhos de 4 dedos)
    tt = a
    while tt < b - 0.1:
        for j in range(4):
            d = 0.05
            s_ = eixo(d)
            dedo = pf(ruido(ns(d)), 300, 2500, 2) * np.exp(-s_ / 0.006) + 0.6 * np.sin(2 * np.pi * 210 * s_) * np.exp(-s_ / 0.01)
            mix(ef, tt + j * 0.045 + rng.uniform(-0.004, 0.004), p1(dedo * suave(s_ / 0.001)), db(-25 + 1.5 * j))
        tt += 0.3
    a, m, b = T["suspiro"]
    mix(y, a, suspiro(m - a, (b - m) + 0.18), db(-6.5))
    for tp in T["dedo"]:
        mix(ef, tp, toque_relogio(), db(-4.5))
    return sala(ef, 0.3, 0.17) + sala(y, 0.3, 0.1)


def chora_nao(T):
    """choro fingido: fungada, soluços e "BUÁÁ" feitos por um trombone com surdina (deboche), birra com o pé
    batendo, corte seco (silêncio), susto, aponta e ri em 2 levas (gravação laugh7)"""
    L = T["LEN"]
    n = ns(L)
    y = np.zeros(n)
    a, b = T["puxa"]
    mix(y, a, fungada(b - a), db(-12))
    a, b = T["punhos"]
    mix(y, a, roupa(b - a, 0.8, pico=0.6), db(-11))
    tt = eixo(0.06)
    mix(y, b, p1(pb(ruido(len(tt)), 900, 2) * np.exp(-tt / 0.008)), db(-20))   # punhos encostam nos olhos
    fim = T["para"]
    ev = []
    for grupo, nota0 in zip(T["solucos"], ("Bb3", "F3")):   # cada grupo desce de semitom em semitom (original)
        for k, ts in enumerate(grupo):
            ev.append((ts, ts + 0.085, hz(nota0) * 2 ** (-k / 12), "soluco"))
    (b0, b1), (u0, u1) = T["buaa"]
    ev.append((b0, b1, "G3", "buaa"))
    ev.append((u0, min(u1, fim), "D3", "ultimo"))
    ev.append((T["pe"], T["pe"] + 0.14, "C3", "bomp"))
    mix(y, 0, p1(trombone_choro(ev, fim)), db(-4))
    for ts in T["solucos"][0] + T["solucos"][1]:            # punhos esfregando os olhos a cada soluço
        mix(y, ts - 0.03, roupa(0.16, 0.5, 1.3, pico=0.5, grao=2.0), db(-22))
    a, b = T["birra"]
    tb = eixo(b - a)
    mix(y, a, roupa(b - a, 1.0, 1.1, pico=0.5) * (0.55 + 0.45 * np.sin(2 * np.pi * 7.0 * tb) ** 2), db(-12))
    mix(y, T["pe"], passo_tenis(1.0), db(-4))               # pé batendo no chão
    y = sala(y, 0.3, 0.14)
    k = ns(fim)                                             # corta seco: sem cauda de sala
    f = ns(0.008)
    y[k - f:k] *= np.linspace(1, 0, f)
    y[k:] = 0.0
    # aponta e ri em 2 levas: laugh7 do 1º "ha" até um vale perto de 0,8 s; a 2ª leva continua dali, com o
    # "HA" mais forte da gravação (0,9 s) caindo quando a cabeça vai para trás
    arq = "freesound_207797_laugh7.mp3"
    g = gravacao(arq)
    (r0, r1), (r2, r3) = T["risada"]
    v1 = vale(g, 0.80, 0.05)
    v2 = vale(g, v1 + (r3 - r2) + 0.08, 0.06)
    for de, ate, t0, fi, fo in ((0.10, v1, r0 - 0.03, 0.006, 0.04), (v1, v2, r2 - 0.08, 0.015, 0.14)):
        ri = pa(trecho(arq, de, ate, fi, fo), 110, 2)
        ri = p1(comp(p1(ri), -16.0, 3.0, 0.003, 0.08))      # risada mais cheia (menos diferença entre os "ha")
        mix(y, t0, ri, db(-1))
    fim1 = r0 - 0.03 + (v1 - 0.10)
    mix(y, fim1 - 0.02, arfada(r2 - 0.08 - fim1 + 0.04), db(-16))   # puxa o ar entre as levas
    ef = np.zeros(n)
    a, b = T["susto"]
    mix(ef, a, roupa(b - a + 0.06, 1.0, 1.3, pico=0.3), db(-13))            # mãos saltam do rosto
    mix(ef, T["aponta"] - 0.16, whoosh(0.2, 0.75, 400, 2600, 2.0), db(-16))  # braço vai apontar
    for tc in T["cutuca"]:
        mix(ef, tc - 0.03, roupa(0.1, 0.9, 1.3, pico=0.4), db(-15))
    a, b = T["volta"]
    mix(ef, a, roupa(b - a, 0.7, pico=0.5), db(-15))
    return y + sala(ef, 0.3, 0.15)


def ai_sussurro(d=0.22):
    """sussurro "ai" (soltando o ar): sopro com formantes indo de a para i"""
    n = ns(d)
    t = eixo(d)
    u = suave(t / d)
    src = ruido(n)
    ar = svf(src, 750 - 400 * u, 4, "pf") + 0.8 * svf(src, 1200 + 1000 * u, 5, "pf") + 0.4 * svf(src, 2700, 6, "pf")
    return p1(ar * suave(t / 0.03) * (1 - t / d) ** 1.2)


def gargalhada(T):
    """cada "HA" é uma sílaba de risada gravada (laugh3 / laugh7) com o pico no tempo da animação e o volume pela
    força; fôlego no meio, tapas na coxa, roupa; no fim solta o ar ("ai, ai": sopro + murmúrio da gravação)"""
    L = T["LEN"]
    n = ns(L)
    a3, a7 = "freesound_171116_laugh3.mp3", "freesound_207797_laugh7.mp3"
    # picos (s) dos "HA" escolhidos nas gravações, na ordem dos "HA" da animação: laugh3 para o começo e o
    # dobrado de rir (seguidos, cada vez mais fracos), laugh7 para o jogado para trás, a cauda fraca do laugh3 no fim
    fontes = [(a3, 0.434),
              (a3, 0.668), (a3, 0.838), (a3, 1.073), (a3, 1.317), (a3, 1.601), (a3, 1.851), (a3, 2.305),
              (a7, 0.683), (a7, 0.898), (a7, 1.083), (a7, 1.287), (a7, 1.921),
              (a3, 3.901), (a3, 4.121), (a3, 4.335)]
    voz = np.zeros(n)
    for i, (tp, forca) in enumerate(T["has"]):               # se a animação tiver mais "HA", as sílabas repetem
        arq, pk = fontes[i % len(fontes)]
        g = gravacao(arq)
        a = vale(g, pk - 0.06, 0.03) - 0.005                # do vale antes do pico...
        b = vale(g, pk + 0.09, 0.05) + 0.01                 # ...ao vale depois (nunca no meio de um "ha")
        sil = trecho(arq, a, b, 0.012, 0.045)
        c = ns(pk - a)
        ref = np.sqrt(np.mean(sil[max(0, c - ns(0.03)):c + ns(0.03)] ** 2)) + 1e-9
        mix(voz, tp - (pk - a), sil / ref * 0.1 * forca)
    a, b = T["puxa"]
    fol = trecho(a3, 2.76, 2.76 + (b - a) + 0.02, 0.03, 0.04)               # puxa o ar
    mix(voz, a - 0.01, fol / (np.sqrt(np.mean(fol ** 2)) + 1e-9) * 0.1 * 0.3)
    a, b = T["solta"]
    mur = trecho(a3, 4.52, 4.52 + (b - a), 0.05, 0.2)                       # murmúrio cansado no fim da gravação
    mix(voz, a, mur / (np.sqrt(np.mean(mur ** 2)) + 1e-9) * 0.1 * 0.22)
    voz = eq(pa(voz, 110, 2), 3000, 2.0, 0.8)               # tira o ronco grave da gravação, um pouco de clareza
    voz = p1(comp(p1(voz), -18.0, 2.0, 0.003, 0.1))
    mix(voz, a + 0.02, ai_sussurro(0.22), db(-17))                          # "ai, ai" soltando o ar
    mix(voz, a + 0.28, ai_sussurro(0.2), db(-19))
    ef = np.zeros(n)
    a, b = T["aponta"]
    mix(ef, a, roupa(b - a, 0.8, pico=0.6), db(-11))
    a, b = T["tras"]
    mix(ef, a, roupa(b - a, pico=0.45), db(-10))
    for i, tp in enumerate(T["tapas"]):
        mix(ef, tp, tapa(), db(-1.0 * i))
    a, b = T["lagrima"]
    mix(ef, a, roupa(b - a, 0.6, 1.2, pico=0.5), db(-17))
    a, b = T["volta"]
    mix(ef, a, roupa(b - a, 0.8, pico=0.5), db(-13))
    return sala(voz, 0.3, 0.12) + sala(ef, 0.3, 0.16)


def shing(d=1.0):
    """"shing" metálico-energético: raspada curta + anel metálico inarmônico + brilho elétrico subindo"""
    n = ns(d)
    t = eixo(d)
    rasp = pa(ruido(n), 3000, 2) * janela(t, 0, 0.09, 0.004, 0.06) * (0.6 + 0.4 * lento(n, 60))
    fs = np.array([2340, 3710, 5120, 6890, 8930])
    anel = modos(d, fs, [0.42, 0.3, 0.2, 0.14, 0.09], [1, 0.8, 0.6, 0.4, 0.25], 0.01) \
        + modos(d, fs * 1.004, [0.42, 0.3, 0.2, 0.14, 0.09], [0.7, 0.6, 0.4, 0.3, 0.2], 0.01)
    el = np.sin(fase(1500 * 2 ** (2 * np.clip(t / 0.15, 0, 1)))) * ad(t, 0, 0.004, 0.1)
    return p1((0.6 * p1(rasp) + p1(anel) + 0.3 * p1(el)) * suave((d - t) / 0.3))


def impacto(d=1.5):
    """tom grave de impacto dramático: baque com o tom caindo até ~95 Hz + acorde grave de metais que incha e morre"""
    n = ns(d)
    t = eixo(d)
    boom = satura(1.4 * np.sin(fase(105 + 130 * np.exp(-t / 0.03))) * np.exp(-t / 0.17) * suave(t / 0.002), 1.3)
    golpe = pf(ruido(n), 120, 3000, 2) * np.exp(-t / 0.03)
    A = suave(t / 0.05) * np.exp(-t / 0.38) * suave((d - t) / 0.4)
    nota = sum(timbre_metal(hz(nm) * (1 + 0.002 * lento(n, 3)), A, 0.8, 550.0) for nm in ("A2", "E3", "A3"))
    return p1(pa(p1(boom) + 0.5 * p1(golpe) + 0.7 * p1(pa(nota, 160, 2)), 90, 2))


def pistoleiro(T):
    """pistola holográfica: saque com o holograma materializando e a trava de energia na mira, voltas no dedo
    (zunido + whoosh por volta, acelerando) e estalo ao pegar, tiro de energia com eco curto, sopro no cano,
    giro rápido, guarda no coldre (clique + couro) e o holograma sumindo"""
    L = T["LEN"]
    n = ns(L)
    t = eixo(L)
    y = np.zeros(n)

    def zunido(g0, g1, f0, f1, voltas):                 # zunido giratório: tom sobe com a velocidade, oscila por volta
        u = np.clip((t - g0) / (g1 - g0), 0, 1)
        tt = u * voltas
        ph = fase((f0 + (f1 - f0) * u) * (1 + 0.07 * np.sin(2 * np.pi * tt)))
        zz = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * (0.6 + 0.4 * np.cos(2 * np.pi * tt) ** 2)
        return zz * janela(t, g0, g1, 0.06, 0.05)

    a, b = T["coldre"]
    mix(y, a, roupa(b - a, 0.8, pico=0.75), db(-13))                       # mão vai ao coldre
    mix(y, b - 0.01, coldre_couro(0.6), db(-16))
    s0, s1 = T["saque"]
    m0, m1 = T["materializa"]
    tm = T["mira"]
    mix(y, m0, holo_liga(tm - m0, 320, 3400, 0.45, 12, peso=0.25), db(-5))  # materializa (ciano: agudo, rápido)
    mix(y, s0 + 0.03, whoosh(s1 - s0, 0.4, 500, 3500, 2.2), db(-11))      # saque
    mix(y, tm, trava_energia(), db(-6))                                    # chega na mira
    e0, e1 = T["engancha"]
    mix(y, e1 - 0.02, clique(3600, 0.3, 0.7), db(-17))                     # engancha o indicador
    off0, off1 = T["desliga"]
    zh = (np.sin(fase(1046.5, n)) * (0.6 + 0.4 * np.sin(2 * np.pi * 5.1 * t))
          + 0.6 * np.sin(fase(1571.0, n)) * (0.6 + 0.4 * np.sin(2 * np.pi * 3.7 * t + 1)))
    y += zh * janela(t, m1, off0, 0.2, 0.08) * db(-38)                    # brilho baixinho da arma de luz
    for i, (g0, g1) in enumerate(T["giros"]):                              # voltas no dedo, cada vez mais rápidas
        mix(y, g0, whoosh(g1 - g0, 0.55 + 0.05 * i, 350, 2600 + 800 * i, 2.4, tom=0.25), db(-10 + 3 * i))
    y += zunido(T["giros"][0][0], T["giros"][-1][1], 470, 720, len(T["giros"])) * db(-19)
    tp = T["pega"]
    mix(y, tp, clique(3400, 0.4), db(-6))                                  # pega o cabo
    mix(y, tp, tapa(0.4), db(-20))
    a, b = T["aponta"]
    mix(y, a, roupa(b - a, 0.7, 1.1, pico=0.4), db(-15))                  # aponta para cima
    tg = T["gatilho"]
    mix(y, tg, clique(4200, 0.2, 0.6), db(-16))                            # dedo no gatilho
    tc = eixo(T["tiro"] - tg)
    carga = np.sin(fase(900 * 2 ** (1.2 * tc / tc[-1]))) * (tc / tc[-1]) ** 2   # carga subindo até o tiro
    mix(y, tg, p1(carga), db(-21))
    mix(y, T["tiro"], pew(), db(0))
    mix(y, T["coice"], roupa(0.15, 1.0, 1.2, pico=0.2), db(-14))           # coice
    cr = pa((rng.random(n) < 90 / SR) * ruido(n), 3500, 2)                 # o cano esfriando: estalinhos
    y += p1(cr) * janela(t, T["tiro"] + 0.12, T["tiro"] + 0.7, 0.05, 0.3) * db(-22)
    a, b = T["boca"]
    mix(y, a, roupa(b - a, 0.6, pico=0.5), db(-16))                       # cano até a boca
    a, m, b = T["sopro"]
    mix(y, a, sopro(b - a, (m - a) / (b - a)), db(-8))
    g0, gm, g1 = T["giro_final"]                                            # giro rápido (pico na meia volta)
    mix(y, g0, whoosh(g1 - g0 + 0.04, min(0.8, (gm - g0) / (g1 - g0) + 0.1), 450, 3600, 2.2, tom=0.3), db(-7))
    y += zunido(g0, g1, 640, 980, 1) * db(-20)
    mix(y, T["pega_final"], clique(3000, 0.4), db(-8))
    tgu = T["guarda"]
    mix(y, tgu, clique(1900, 0.7, 1.5), db(-6))                            # guarda no coldre
    mix(y, tgu, coldre_couro(), db(-10))
    mix(y, off0 + 0.01, holo_desliga(off1 - off0, 3200, 260, 0.5), db(-6))   # pistola some
    a, b = T["volta"]
    mix(y, a, roupa(b - a, 0.7, pico=0.4), db(-16))
    return sala(y, 0.32, 0.18)


def samurai(T):
    """katana de energia: postura (respira, pé, mão no cabo), o cabo acende, saque com raspada + "shing" e corte
    horizontal, zumbido vivo (sobe e brilha nos golpes), giro leve, 2 cortes pesados, varrida e tom grave de impacto
    na pose (o zumbido baixa, respiração funda), a lâmina some recolhendo, entra na bainha e clique do encaixe"""
    L = T["LEN"]
    n = ns(L)
    t = eixo(L)
    y = np.zeros(n)
    mix(y, T["respira"] - 0.06, fungada(0.2), db(-21))                     # respira
    a, b = T["pe"]
    mix(y, a, roupa(b - a, 0.9, pico=0.6), db(-12))                       # pé direito à frente
    mix(y, b - 0.02, passo_tenis(0.5), db(-17))
    mix(y, T["mao"], coldre_couro(0.6), db(-15))                           # mão no cabo
    a, b = T["aparece"]
    mix(y, a, holo_liga(b - a, 400, 2600, 0.12, 4, peso=0.0), db(-13))     # o cabo acende
    s0, s1 = T["saque"]
    c0, cp, c1 = T["corte0"]
    g0, gp, g1 = T["giro"]
    sb0, sb1 = T["subida"]
    v0, v1 = T["varre"]
    imp = T["impacto"]
    e0, e_entra, e_clique = T["embainha"]
    so0, so1 = T["some"]

    def golpe(tp, larg, h=1.0):
        return h * np.exp(-((t - tp) / larg) ** 2)

    mov = golpe(cp, 0.06, 0.8) + golpe(gp, 0.09, 0.5) + golpe((sb0 + sb1) / 2, 0.05, 0.35) \
        + golpe((v0 + v1) / 2, 0.08, 0.35) + golpe((e0 + e_entra) / 2, 0.12, 0.25)
    for k0, kp, k1 in T["cortes"]:
        mov += golpe(kp, 0.07)
    vivo = suave((t - s0) / 0.2) * (1 - suave((t - so0) / (e_entra + 0.1 - so0)))   # acende no saque, some recolhendo
    nivel = vivo * (1 - 0.45 * suave((t - imp) / 0.4)) * (0.55 + 0.6 * mov)
    f = 98 * (0.4 + 0.6 * vivo) * (1 + 0.22 * mov)                          # sobe ao acender e nos golpes, cai ao sumir
    hum = (serra(f, n) + 0.8 * serra(f * 1.0065, n) + 0.45 * serra(f * 2.01, n) + 0.3 * np.sin(fase(f * 3.0))) \
        * (1 + 0.08 * np.sin(2 * np.pi * 11 * t))
    hum = pa(svf(hum, 950 + 2600 * mov + 900 * np.exp(-((t - s0 - 0.12) / 0.08) ** 2), 1.4, "pb"), 165, 4)
    crep = pa((rng.random(n) < (40 + 400 * mov) / SR) * ruido(n), 2500, 2)  # estalidos de energia
    y += (p1(hum * nivel) + 0.25 * p1(crep * vivo)) * db(-9)
    tt = eixo(s1 - s0)                                                      # saque: raspada subindo pela bainha
    rasp = svf(ruido(len(tt)), 2500 * 2 ** (1.3 * tt / tt[-1]), 3.0, "pf") * suave(tt / 0.03) * (0.5 + 0.5 * tt / tt[-1])
    mix(y, s0, p1(rasp) * suave((tt[-1] - tt) / 0.02), db(-12))
    mix(y, s0, whoosh(0.3, 0.6, 200, 2500, 1.5), db(-11))                  # "fuum" acendendo
    mix(y, s1 - 0.04, shing(1.2), db(-3))                                  # a ponta sai: "shing"
    d = c1 - c0 + 0.1
    mix(y, c0 - 0.05, whoosh(d, (cp - c0 + 0.05) / d, 250, 3400, 1.6, peso=0.4, tom=0.2), db(-6))   # corte do saque
    mix(y, g0, whoosh(g1 - g0, (gp - g0) / (g1 - g0), 300, 2500, 2.0, tom=0.15), db(-11))          # giro leve
    a, b = T["alta"]
    mix(y, a, roupa(b - a, 0.8, pico=0.4), db(-14))
    for k0, kp, k1 in T["cortes"]:                                          # cortes pesados
        d = k1 - k0 + 0.08
        mix(y, k0, whoosh(d, (kp - k0) / d, 220, 3600, 1.6, peso=0.6, tom=0.2), db(-3))
        mix(y, kp - 0.02, p1(pa(ruido(ns(0.09)), 4000, 2) * np.exp(-eixo(0.09) / 0.02)), db(-15))
    for tp in T["param"]:
        mix(y, tp - 0.05, roupa(0.12, 0.9, pico=0.4), db(-16))             # o golpe para
    mix(y, sb0, whoosh(sb1 - sb0 + 0.04, 0.55, 400, 3000, 2.0, tom=0.15), db(-10))   # subida rápida
    mix(y, v0, whoosh(v1 - v0 + 0.05, 0.5, 300, 2400, 2.0, tom=0.1), db(-12))        # varrida leve
    ef = np.zeros(n)
    mix(ef, imp, impacto(), db(-2))                                         # pose final
    p0, p1_ = T["pausa"]
    mix(y, p0 + 0.02, suspiro(0.3, p1_ - p0 - 0.35), db(-19))              # respira fundo
    mix(y, e0, whoosh(e_entra - e0, 0.5, 300, 2200, 2.0), db(-14))         # movimento de embainhar
    tt = eixo(e_entra + 0.12 - so0)                                         # a lâmina recolhendo: tom descendo
    u = tt / tt[-1]
    rec = np.sin(fase(900 * 2 ** (-2.2 * u))) * (1 - u) ** 1.5 * suave(tt / 0.03) + 0.3 * ruido(len(tt)) * (1 - u) ** 2
    mix(y, so0, p1(svf(rec, 1600, 1.2, "pb")), db(-16))
    tt = eixo(e_clique - e_entra)                                           # entra na bainha: raspada descendo
    rasp = svf(ruido(len(tt)), 4500 * 2 ** (-tt / tt[-1]), 3.0, "pf") * suave(tt / 0.02) * suave((tt[-1] - tt) / 0.015)
    mix(y, e_entra, p1(rasp), db(-14))
    mix(y, e_clique, clique(2300, 0.8, 2.5), db(-4))                       # clique do encaixe
    mix(y, e_clique + 0.01, holo_desliga(so1 - e_clique - 0.01, 1800, 300, 0.2, 4), db(-16))    # o cabo some
    a, b = T["volta"]
    mix(y, a, roupa(b - a, 0.7, pico=0.5), db(-14))
    return sala(y, 0.32, 0.16) + sala(ef, 0.8, 0.25, 0.01)


def fanfarra(T, n):
    """fanfarra de metais original (si bemol maior): tercinas subindo enquanto ergue, ataque lá em cima, nota de
    impulso em cada descida e acento em cada sacudida (os acordes tremem com o corpo), arpejo descendo até o
    peito, acentos nas viradas, suspense na troca de mão, escalinha subindo e o "tã-dãã" final nas puxadas do punho.
    Devolve (melodia, acordes)."""
    t = eixo(n / SR)
    e1 = T["ergue"][1]
    s1, s2 = T["sacode"]
    d0, d1 = T["desce"]
    w1, w2 = T["vira"]
    q1, q2 = T["punho"]
    r0 = T["so_direita"][0]
    q = 0.085                                           # tercina
    passo = (d1 - d0) / 3
    melodia = [(e1 - 3 * q, 0.07, "F4"), (e1 - 2 * q, 0.07, "Bb4"), (e1 - q, 0.075, "D5"),
               (e1, 0.13, "F5"), (s1 - 0.26, 0.1, "D5"), (s1, 0.13, "G5"), (s2 - 0.26, 0.1, "F5"),
               (s2, d0 - s2 - 0.03, "A5"),
               (d0, 0.11, "Bb5"), (d0 + passo, 0.11, "F5"), (d0 + 2 * passo, 0.11, "D5"), (d1, 0.17, "Bb4"),
               (w1, 0.2, "Eb5"), (w2, 0.2, "F5"),
               (r0, 0.05, "F5"), (r0 + 0.06, 0.05, "G5"), (r0 + 0.12, 0.05, "A5"),
               (q1, q2 - q1 - 0.05, "Bb5"), (q2, 0.4, "Bb5")]
    acordes = [(e1, s1 - e1 - 0.04, ["Bb2", "F3", "Bb3", "D4"]), (s1, s2 - s1 - 0.04, ["Eb3", "G3", "Bb3"]),
               (s2, d0 - s2 - 0.04, ["F3", "A3", "C4"]), (d0, d1 - d0 - 0.04, ["Bb2", "F3", "D4"]),
               (d1, 0.16, ["Bb2", "F3", "Bb3"]), (w1, 0.24, ["Eb3", "G3", "Bb3"]),
               (w2, q1 - w2 - 0.03, ["F2", "C3", "Eb3", "A3"]),
               (q1, q2 - q1 - 0.05, ["Bb2", "F3", "Bb3", "D4"]), (q2, 0.42, ["Bb2", "F3", "Bb3", "D4", "F4"])]
    mel = np.zeros(n)
    for t0, d, nm in melodia:
        curta = d < 0.1
        mix(mel, t0, metal(hz(nm), d, 1.0, 1.0, vib=1.0 if d > 0.3 else 0.0, formante=1300, voz=2,
                           ataque=0.012 if curta else 0.025, rel=0.06 if curta else 0.09), 1.0)
        mix(mel, t0, metal(hz(nm) / 2, d, 0.8, 0.6, formante=450, voz=1, rel=0.12,
                           ataque=0.015 if curta else 0.03), 0.35)                 # trompa uma oitava abaixo
    aco = np.zeros(n)
    for t0, d, nomes in acordes:
        c = np.zeros(n)
        for nm in nomes:
            mix(c, t0 + 0.005, metal(hz(nm), d, 0.85, 0.8, formante=600, voz=2, rel=0.12), 0.32)
        if abs(t0 - w2) < 1e-6:                          # suspense: o acorde cresce até o final
            c *= 0.35 + 0.65 * np.clip((t - t0) / d, 0, 1) ** 1.5
        aco += c
    v0, v1 = T["vibra"]
    aco *= 1 - 0.28 * janela(t, v0, v1, 0.1, 0.1) * (0.5 + 0.5 * np.sin(2 * np.pi * 9.0 * t))   # treme com o corpo
    return mel, aco


def campeao(T):
    """troféu holográfico dourado: materializa subindo, fanfarra de metais com tímpanos, caixa e pratos,
    torcida gravada (explode no alto e volta a crescer no final), roupa nos movimentos, troféu some descendo"""
    L = T["LEN"]
    n = ns(L)
    t = eixo(L)
    y = np.zeros(n)
    a, b = T["liga"]
    ouro = [hz(x) for x in ("Bb5", "D6", "F6", "Bb6")]
    mix(y, a, holo_liga(b - a, 200, 2400, 0.6, 16, notas=ouro, peso=0.3), db(-6))   # sobe de baixo para cima
    for ta in T["alcas"]:
        mix(y, ta, clique(2900, 0.15, 3.0), db(-17))                       # mãos fecham nas alças
    tt = eixo(0.3)
    peso = np.sin(fase(95 + 120 * np.exp(-tt / 0.03))) * np.exp(-tt / 0.08) * suave(tt / 0.004)
    mix(y, T["peso"], p1(peso), db(-10))                                   # o troféu fica sólido
    mel, aco = fanfarra(T, n)
    e1 = T["ergue"][1]
    s1, s2 = T["sacode"]
    d1 = T["desce"][1]
    w1, w2 = T["vira"]
    q1, q2 = T["punho"]
    bat = np.zeros(n)
    for tb, f, g in ((e1, "Bb2", 0), (s1 - 0.26, "F2", -10), (s1, "F2", -4), (s2 - 0.26, "F2", -10),
                     (s2, "Bb2", -3), (d1, "Bb2", -9), (w1, "F2", -7), (w2, "F2", -6), (q1, "Bb2", -2),
                     (q2, "Bb2", 0)):
        mix(bat, tb, taiko(hz(f), 1.2 if tb < q2 else 0.8), db(g - 3))
    k = 0
    r0, r1 = w2 + 0.06, q1 - 0.02
    while r0 + k * 0.045 < r1:                                              # rufo de tímpano crescendo
        mix(bat, r0 + k * 0.045, taiko(hz("F2"), 0.4), db(-17 + 13 * (k * 0.045) / (r1 - r0)))
        k += 1
    for tb in (s1, s2, w1, w2, q1):
        mix(bat, tb, caixa(240, 0.1), db(-15))
    mix(bat, e1, prato(2.0), db(-9))
    mix(bat, q1, prato(0.8, 1.3), db(-16))
    mix(bat, q2, prato(2.0), db(-8))
    mus = sala(p1(mel + aco) + p1(bat) * db(-2), 0.5, 0.22)
    y += mus * db(-1)
    # torcida: explode no alto (o trecho que cresce rápido) e volta a crescer no final (o trecho mais cheio)
    c0, c1 = T["torcida"]
    arq = "freesound_728540_acclaim.mp3"
    pa_ = q1 - 0.2
    tor = np.zeros(n)
    mix(tor, c0, trecho(arq, 5.2, 5.2 + (pa_ + 0.3 - c0), 0.03, 0.3), 1.0)
    mix(tor, pa_, trecho(arq, 5.45, 5.45 + (c1 - pa_), 0.25, 0.5), 1.0)
    tor = eq(pa(tor, 160, 2), 900, -3.0, 0.8)                               # abre espaço para os metais
    y += p1(tor) * db(-9)
    # roupa e movimentos
    ef = np.zeros(n)
    a, b = T["junta"]
    mix(ef, a + 0.02, roupa(b - a, 0.7, pico=0.6), db(-12))
    a, b = T["impulso"]
    mix(ef, a, roupa(b - a + 0.05, 0.9, pico=0.5), db(-11))
    a, b = T["ergue"]
    mix(ef, a, roupa(b - a, 1.0, pico=0.6), db(-11))
    mix(ef, a, whoosh(b - a + 0.05, 0.6, 300, 2400, 2.0), db(-12))
    v0, v1 = T["vibra"]
    tv = eixo(v1 - v0)
    mix(ef, v0, roupa(v1 - v0, 0.6, 1.0, pico=0.5) * (0.6 + 0.4 * np.sin(2 * np.pi * 9.0 * tv)), db(-20))
    for ts in T["sacode"]:
        mix(ef, ts - 0.26, roupa(0.2, 0.7, pico=0.6), db(-16))
        mix(ef, ts - 0.04, roupa(0.18, 1.0, 1.2, pico=0.3), db(-12))
    a, b = T["desce"]
    mix(ef, a, roupa(b - a, 0.8, pico=0.5), db(-13))
    for tw in T["vira"]:
        mix(ef, tw - 0.12, whoosh(0.24, 0.5, 400, 2600, 2.0), db(-16))
    t_sai, t_haste, t_solta = T["troca"]
    mix(ef, t_sai, clique(3300, 0.1, 2.0), db(-22))
    mix(ef, t_haste, clique(2700, 0.15, 3.0), db(-15))
    mix(ef, t_solta, clique(3500, 0.1, 2.0), db(-22))
    a, b = T["so_direita"]
    mix(ef, a, whoosh(b - a, 0.7, 300, 2600, 2.0), db(-13))
    for tq in T["punho"]:
        mix(ef, tq - 0.12, roupa(0.2, 1.1, 1.2, pico=0.6), db(-11))
    a, b = T["desliga"]
    mix(ef, a, holo_desliga(b - a, 2400, 200, 0.5), db(-8))               # some de cima para baixo
    a, b = T["volta"]
    mix(ef, a, roupa(b - a, 0.7, pico=0.4), db(-15))
    return y + sala(ef, 0.3, 0.15)


def bandeira(T):
    """bandeira de pano: holograma curto, ergue, arcos acima da cabeça (whoosh + pano forte, estalo na virada), finca
    (baque na terra + pedrinhas + vinheta heroica), tremula leve, some"""
    L = T["LEN"]
    n = ns(L)
    t = eixo(L)
    y = np.zeros(n)
    a, b = T["liga"]
    mix(y, a + 0.05, holo_liga(max(0.15, b - a - 0.15), 220, 2600, 0.35, 8, peso=0.4), db(-7))
    e0, e1 = T["ergue"]
    arcos = T["arcos"]
    tr0, tr1 = T["tremula"]
    d0, d1 = T["desliga"]
    k_forte = 0.3 * suave((t - e0) / (e1 - e0)) * (1 - suave((t - arcos[-1][1]) / 0.3))
    for a1, b1 in arcos:
        k_forte = np.maximum(k_forte, (0.35 + 0.65 * np.sin(np.pi * np.clip((t - a1) / (b1 - a1), 0, 1)) ** 1.5)
                             * ((t >= a1) & (t <= b1)))
    k_forte *= (t < arcos[-1][1] + 0.35)
    k_leve = 0.38 * janela(t, tr0 - 0.3, d0 + 0.1, 0.4, 0.25)
    pano = pano_bandeira(L, k_forte, 8.0) + 0.55 * pano_bandeira(L, k_leve, 13.0)
    y += pano * db(-5)
    for a1, b1 in arcos:
        mix(y, a1, whoosh(b1 - a1, 0.5, 220, 1800, 1.5, peso=0.5), db(-7))
        mix(y, a1 - 0.05, roupa(0.4, 0.9, pico=0.4), db(-15))
    for tv in T.get("viradas", [b1 - 0.03 for _, b1 in arcos]):
        m = ns(0.12)
        s = eixo(0.12)
        estalo = pf(ruido(m), 300, 5000, 2) * np.exp(-s / 0.008) + 0.6 * pf(ruido(m), 120, 450, 2) * np.exp(-s / 0.03)
        mix(y, tv, p1(estalo * suave(s / 0.0008)), db(-5))                 # o pano estala na virada
    mix(y, e0, roupa(e1 - e0, 0.8, pico=0.5), db(-14))
    tf = T["finca"]
    mix(y, tf, baque_terra(), db(-1))
    mix(y, tf + 0.02, pedrinhas(0.6, 12), db(-13))
    vin = np.zeros(n)                                                          # vinheta heroica
    mix(vin, tf - 0.24, taiko(110, 0.6), db(-8))
    mix(vin, tf - 0.12, taiko(123, 0.6), db(-6))
    mix(vin, tf, taiko(92, 1.6), db(-2))
    for nm, fo, g in (("D3", 600, 0.3), ("A3", 600, 0.3), ("D4", 700, 0.28), ("F#4", 1300, 0.3), ("A4", 1300, 0.3),
                      ("D5", 1300, 0.25)):
        mix(vin, tf + 0.01, metal(hz(nm), 0.55, 1.0, 0.9, formante=fo, voz=2, rel=0.5), g)
    y += sala(p1(vin), 0.6, 0.25) * db(-3)
    mix(y, d0, holo_desliga(d1 - d0, 2400, 220, 0.4), db(-7))
    return sala(y, 0.32, 0.15)


def estalo_calcanhar():
    """calcanhar estalando no chão (dança): estalo seco de madeira/borracha"""
    d = 0.12
    n = ns(d)
    t = eixo(d)
    m = modos(d, [1750, 2900, 4300], [0.018, 0.01, 0.006], [1, 0.6, 0.35], 0.03)
    c = pf(ruido(n), 1500, 9000, 2) * np.exp(-t / 0.002)
    k = np.sin(fase(240 + 200 * np.exp(-t / 0.004))) * np.exp(-t / 0.012) * suave(t / 0.0005)
    return p1(p1(m) + 0.8 * p1(c) + 0.5 * k)


def passo_tenis(forca=1.0):
    """pisada de tênis: baque abafado + rangido curtinho da borracha"""
    d = 0.2
    n = ns(d)
    t = eixo(d)
    baque = np.sin(fase(110 + 60 * np.exp(-t / 0.01))) * np.exp(-t / 0.04) * suave(t / 0.001)
    sola = pf(ruido(n), 400, 3000, 2) * np.exp(-t / 0.015)
    rang = np.sin(fase(2300 + 500 * t / d)) * janela(t, 0.01, 0.06, 0.005, 0.02) * (0.7 + 0.3 * np.sin(2 * np.pi * 90 * t))
    return p1(p1(baque) + 0.5 * p1(sola) + 0.12 * rang) * forca


def passinho(T):
    """batida original de funk/hip-hop em 120 BPM: bumbo em todas as batidas (os joelhos quicam nelas), palmas e
    caixa nos tempos 2 e 4, chimbal, baixo grave, acordes curtos e um riff de sintetizador; estalos de calcanhar,
    pisadas, varridas nos giros, afundada e uma pancada final com parada seca"""
    L = T["LEN"]
    n = ns(L)
    t = eixo(L)
    bt = 60.0 / T["bpm"]
    st = bt / 4
    b0 = T["inicio"]
    fim = b0 + (T["batidas"] - 1) * bt                  # 5,8: pancada final

    def pos(c, k):                                      # compasso c, semicolcheia k
        return b0 + c * 4 * bt + k * st

    bat = np.zeros(n)
    bx = np.zeros(n)
    har = np.zeros(n)
    fx = np.zeros(n)
    nb = int(round((fim - b0) / bt))
    for k in range(nb):                                 # bumbo em todas as batidas até antes do final
        mix(bat, b0 + k * bt, bumbo(92, 240, 0.1, 1.0, 1.5), db(-1))
    for c in range(2):                                  # bumbos fantasmas (suingue)
        for k in (3, 11):
            mix(bat, pos(c, k), bumbo(98, 200, 0.06, 0.4, 1.2), db(-10))
    for k in range(1, nb, 2):                           # palmas + caixa nos tempos 2 e 4
        mix(bat, b0 + k * bt, palmas(), db(0))
        mix(bat, b0 + k * bt, caixa(205, 0.12), db(-5))
    j = 0
    while b0 + j * bt / 2 < fim - 0.05:                 # chimbal em colcheias (acento no contratempo)
        tj = b0 + j * bt / 2
        mix(bat, tj, chimbal(abs(tj - pos(0, 14)) < 0.01), db(-7 if j % 2 else -12))
        if j % 4 == 3 and tj + st < fim - 0.05:
            mix(bat, tj + st, chimbal(), db(-16))        # semicolcheia fantasma
        j += 1
    for tc in T["calcanhar"]:
        mix(bat, tc, estalo_calcanhar(), db(-6))
    # baixo (lá menor, notas entre 87 e 196 Hz)
    linha = [(0, [(0, "A2", 2), (3, "A2", 1), (6, "C3", 1), (8, "A2", 2), (11, "G2", 1), (12, "A2", 1), (14, "C3", 1),
                  (15, "D3", 1)]),
             (1, [(0, "F2", 2), (3, "F2", 1), (6, "A2", 1), (8, "G2", 2), (11, "G2", 1), (12, "B2", 1), (14, "D3", 1),
                  (15, "E3", 1)]),
             (2, [(0, "A2", 2), (3, "A2", 1), (6, "C3", 1)])]
    for c, notas in linha:
        for k, nm, dur in notas:
            if pos(c, k) < fim - 0.1:
                mix(bx, pos(c, k), baixo_synth(hz(nm), dur * st * 0.85, 900), db(-3))
    a = T["afunda"]                                     # afundada: o baixo escorrega para baixo
    tt = eixo(fim - a - 0.04)
    f = hz("A3") * 2 ** (-np.clip(tt / 0.35, 0, 1))
    deslize = svf(serra(f, len(tt)) + 0.6 * quadrada(f, len(tt)), 900, 1.2, "pb") * suave(tt / 0.004) * suave((tt[-1] - tt) / 0.03)
    mix(bx, a, p1(satura(p1(deslize), 1.8)), db(-4))
    # acordes curtos no contratempo (o do joelho alto, em 2,55, mais forte) e um riff no fim do 1º compasso
    am7 = ["A3", "C4", "E4", "G4"]
    fmaj7 = ["F3", "A3", "C4", "E4"]
    sol = ["G3", "B3", "D4", "G4"]
    acordes = [(0, 2, am7), (0, 6, am7), (0, 10, am7), (1, 2, fmaj7), (1, 6, fmaj7), (1, 10, sol), (1, 14, sol),
               (2, 2, am7), (2, 6, am7)]
    for c, k, ac in acordes:
        forte = abs(pos(c, k) - T["joelho"]) < 0.03
        mix(har, pos(c, k), stab([hz(x) for x in ac], 0.11, 5500 if forte else 4200, 0.2), db(-3 if forte else -6))
    for k, nm in ((13, "E5"), (14, "G5"), (15, "A5")):
        mix(har, pos(0, k), stab([hz(nm)], 0.1, 5000, 0.15, 2, 0.08), db(-10))
    # pés e corpo
    for tp in T["pisa"]:
        if tp < fim:
            mix(fx, tp, passo_tenis(), db(-12))
    for tp in T["ponta"]:
        mix(fx, tp, passo_tenis(0.5), db(-17))
    for tg in T["giros"]:                               # varrida no giro do tronco
        mix(fx, tg - 0.1, whoosh(0.36, 0.4, 400, 3600, 2.0, tom=0.2), db(-7))
    sub = eixo(fim - a)
    subida = svf(ruido(len(sub)), 400 * 2 ** (3.2 * sub / sub[-1]), 2.5, "pf") * (sub / sub[-1]) ** 2
    mix(fx, a + 0.02, p1(subida) * suave((sub[-1] - sub) / 0.02), db(-12))    # sobe até a pancada
    # pancada final (o acento mais forte) e parada seca
    fin = np.zeros(n)
    mix(fin, fim, bumbo(90, 260, 0.12, 1.2, 1.6), db(0))
    mix(fin, fim, palmas(), db(-1))
    mix(fin, fim, caixa(200, 0.14), db(-4))
    pr = prato(1.2)
    pr *= suave((0.5 - eixo(1.2)) / 0.25)               # prato segurado (parada seca)
    mix(fin, fim, pr, db(-8))
    mix(fin, fim, stab([hz(x) for x in ("A3", "E4", "G4", "B4", "C5")], 0.22, 4500, 0.3), db(-4))
    mix(fin, fim, baixo_synth(hz("A2"), 0.26), db(-2))
    corte = (t < fim - 0.004) * 1.0 + (t >= fim - 0.004) * suave((fim - t) / 0.004 + 1)
    mus = (p1(bat) * db(-1) + p1(pa(bx, 90, 2)) * db(-5) + p1(har) * db(-5)) * corte
    mus = comp(mus + p1(fin) * db(-0.5) + p1(fx) * db(-4), -14.0, 2.5, 0.003, 0.1)
    return sala(mus, 0.28, 0.1)


def estalo_robo(f=440.0, forte=True):
    """pose de robô travando: tranco seco (metal + clique) no instante e o servo freando (zumbido que treme e morre
    em ~0,2 s, ou menos no estalo pequeno)"""
    d = 0.4
    n = ns(d)
    t = eixo(d)
    tr = modos(d, [1500, 2600, 3900, 5200], [0.016, 0.011, 0.007, 0.005], [1, 0.7, 0.5, 0.3], 0.03)
    cl = pf(ruido(n), 2000, 10000, 2) * np.exp(-t / 0.0015)
    bq = np.sin(fase(150 + 160 * np.exp(-t / 0.006))) * np.exp(-t / 0.02) * suave(t / 0.0005)
    ph = fase(f * (1 + 0.35 * np.exp(-t / 0.03)) * (1 + 0.04 * np.sin(2 * np.pi * 26 * t)))
    zz = np.tanh(2.2 * np.sin(ph)) + 0.35 * np.sin(3 * ph + 0.5)
    zz = pf(zz, 250, 6000, 2) * (1 + 0.6 * np.sin(2 * np.pi * 24 * t)) * suave(t / 0.004)
    zz *= np.exp(-t / (0.07 if forte else 0.04)) * suave((d - t) / 0.1)
    g = pf(ruido(n), 1500, 6000, 2) * (np.sin(2 * np.pi * f * 0.25 * t) > 0.3) * np.exp(-t / (0.05 if forte else 0.03))
    y = p1(tr) + 0.7 * p1(cl) + (0.8 if forte else 0.4) * p1(bq) + (0.55 if forte else 0.4) * p1(zz) + 0.15 * p1(g)
    return p1(y) * (1.0 if forte else 0.6)


def pisada_metal():
    """pé de robô pisando: baque + chapa de metal soando"""
    d = 0.5
    n = ns(d)
    t = eixo(d)
    bq = np.sin(fase(120 + 90 * np.exp(-t / 0.008))) * np.exp(-t / 0.05) * suave(t / 0.001)
    ch = modos(d, [430, 1130, 2210, 3400, 4870], [0.14, 0.08, 0.05, 0.03, 0.02], [0.6, 1, 0.7, 0.45, 0.3], 0.02)
    r = pf(ruido(n), 800, 6000, 2) * np.exp(-t / 0.01)
    return p1(p1(bq) + 0.55 * p1(ch) + 0.4 * p1(r))


def para_fita(x, a, b):
    """a partir de a, a música desacelera até parar em b (o tom cai junto, como motor desligando)"""
    n = len(x)
    t = np.arange(n) / SR
    vel = np.where(t < a, 1.0, np.clip(1 - (t - a) / (b - a), 0, 1) ** 1.3)
    pos = np.cumsum(vel)
    pos = pos - pos[ns(a)] + ns(a)
    y = np.interp(np.where(t < a, np.arange(n), pos), np.arange(n), x)
    return y * np.where(t < b, 1.0, 0.0) * suave((b - t) / 0.03 + 0.0)


def robo(T):
    """batida eletrônica de 120 BPM com bipes; cada pose trava num tranco seco + servo freando; marcha com pé de
    metal; desliga (engasgo, motor caindo, baque, espasmo, braços soltos), religa (subida + bipe, o acento mais
    forte, treme forte) e estalo final"""
    L = T["LEN"]
    n = ns(L)
    t = eixo(L)
    bt = 60.0 / T["bpm"]
    st = bt / 4
    b0 = T["inicio"]
    eng = T["engasgo"]
    c0, c1 = T["cai"]
    mus = np.zeros(n)
    nb = int((eng - b0) / bt) + 1                    # batidas até o engasgo
    for k in range(nb):
        mix(mus, b0 + k * bt, bumbo(95, 260, 0.09, 1.2, 1.5), db(-2))
        if k % 2 == 1:
            mix(mus, b0 + k * bt, palmas(), db(-3))
            mix(mus, b0 + k * bt, caixa(230, 0.1), db(-9))
    j = 0
    while b0 + j * st < eng - 0.02:                  # chimbal: contratempo forte, semicolcheias fracas
        mix(mus, b0 + j * st, chimbal(), db(-6 if j % 4 == 2 else -15))
        j += 1
    raizes = ["G2", "Bb2", "C3"]                     # sol, si bemol, dó (sobe a cada compasso)
    j = 0
    while b0 + j * bt / 2 < eng - 0.05:
        c = min(2, int(j / 8))
        f = hz(raizes[c]) * (2 if j % 2 else 1)
        mix(mus, b0 + j * bt / 2, baixo_synth(f, bt / 2 * 0.55, 800, 1.8, 2.2), db(-6))
        j += 1
    esc = [hz(x) for x in ("G5", "Bb5", "C6", "D6", "F6", "G6")]
    padrao = [0, None, 3, 0, 4, None, 3, 2, 0, None, 1, 0, 3, None, 2, 5]     # bipes em semicolcheias
    bip = np.zeros(n)
    j = 0
    while b0 + j * st < eng - 0.02:
        i = padrao[j % 16]
        if i is not None:
            sobe = 1 if (j // 16) == 1 and i < 3 else 0
            mix(bip, b0 + j * st, bipe(esc[i + sobe], 0.045, 0.25), db(-2 if j % 4 == 0 else -5))
        j += 1
    mus += p1(eco(bip, 3 * st, 0.3, 2, 2500)) * db(-10)
    # engasgo: repete um pedacinho duas vezes, depois a música cai junto com o motor
    a = ns(eng)
    w = ns(0.022)
    pedaco = mus[a - w:a].copy() * np.hanning(w) ** 0.3
    for r_ in range(2):
        mus[a + r_ * w:a + (r_ + 1) * w] = pedaco
    mus = para_fita(mus, c0 - 0.02, c1)
    y = mus * db(-1)
    sons = [440.0, 392.0, 523.3, 466.2, 587.3]       # servos afinados na escala
    for i, te in enumerate(T["estalos"]):
        mix(y, te, estalo_robo(sons[i % 5], True), db(-2))
    for i, te in enumerate(T["contra"]):
        mix(y, te - T["adianta"], estalo_robo(sons[(i + 2) % 5] * 1.5, False), db(-5))
    for tp in T["passos"]:
        mix(y, tp, pisada_metal(), db(-3))
    # desligar
    mix(y, eng, p1(pa(ruido(ns(0.05)), 2000, 2) * np.exp(-eixo(0.05) / 0.012)), db(-12))    # chiado do engasgo
    dc = c1 - c0
    tt = eixo(dc + 0.05)
    fm = 620 * (60 / 620) ** np.clip(tt / dc, 0, 1)
    ph = fase(fm)
    mot = (np.tanh(2 * np.sin(ph)) + 0.4 * np.sin(2 * ph)) * (1 - 0.6 * np.clip(tt / dc, 0, 1)) * suave((dc + 0.05 - tt) / 0.06)
    mot += 0.5 * pf(ruido(len(tt)), 800, 5000, 2) * (np.sin(fase(fm * 0.25)) > 0.5) * (1 - np.clip(tt / dc, 0, 1))
    mix(y, c0, p1(pf(mot, 120, 7000, 2)), db(-6))                                         # motor caindo de tom
    mix(y, c1, pisada_metal(), db(-2))                                                    # baque (cai)
    mix(y, c1, bumbo(85, 180, 0.08, 0.3, 1.3), db(-5))
    es = T["espasmo"]
    tt = eixo(0.07)
    zap = np.tanh(3 * np.sin(fase(np.repeat(rng.uniform(300, 1400, 7), ns(0.01))[:len(tt)]))) * janela(tt, 0, 0.07, 0.003, 0.02)
    mix(y, es, p1(zap), db(-9))                                                           # espasmo elétrico
    mix(y, es, estalo_robo(330.0, False), db(-8))
    for k, tk in enumerate(np.linspace(es + 0.03, T["soltos"] - 0.01, 3)):              # braços soltos
        mix(y, tk, p1(modos(0.15, [1250 + 300 * k, 2300, 3700], [0.03, 0.02, 0.012], [1, 0.6, 0.3], 0.05)), db(-16 - 3 * k))
    # religar: subida até o tranco, bipe de ligar e o acento mais forte; treme forte
    rl = T["religa"]
    tt = eixo(0.11)
    sub = np.sin(fase(90 * (1300 / 90) ** (tt / 0.11) ** 1.6)) * suave(tt / 0.02)
    mix(y, rl - 0.11, p1(sub), db(-9))
    mix(y, rl, bumbo(95, 300, 0.08, 1.5, 1.7), db(0))
    mix(y, rl, palmas(), db(-3))
    mix(y, rl, p1(pf(ruido(ns(0.3)), 2500, 12000, 2) * np.exp(-eixo(0.3) / 0.06)), db(-9))
    mix(y, rl, estalo_robo(587.3, True), db(0))
    mix(y, rl + 0.01, bipe(hz("A5"), 0.05, 0.5), db(-7))
    mix(y, rl + 0.07, bipe(hz("E6"), 0.09, 0.5), db(-7))
    dt = T["treme_forte"] - rl
    tt = eixo(dt + 0.05)
    ph = fase(520 * (1 + 0.05 * np.sin(2 * np.pi * 21 * tt)))
    tr = (np.tanh(2 * np.sin(ph)) + 0.3 * np.sin(3 * ph)) * (1 + 0.7 * np.sin(2 * np.pi * 21 * tt)) * np.exp(-tt / (dt / 2.5))
    mix(y, rl + 0.02, p1(pf(tr, 250, 6000, 2) * suave(tt / 0.01) * suave((dt + 0.05 - tt) / 0.05)), db(-7))
    k = 0
    while rl + 0.03 + k / 24.0 < T["treme_forte"]:                 # chapas chacoalhando enquanto treme
        tk = rl + 0.03 + k / 24.0
        ch = modos(0.06, [1900 + rng.uniform(-250, 250), 3100, 4700], [0.012, 0.008, 0.005], [1, 0.6, 0.3], 0.05)
        mix(y, tk + rng.uniform(-0.004, 0.004), p1(ch), db(-11 - 14 * (tk - rl) / dt))
        k += 1
    mix(y, T["final"], estalo_robo(392.0, True), db(-1))
    return sala(y, 0.25, 0.1)


def baixo_corda(f, d):
    """baixo elétrico palhetado (Karplus-Strong escuro + um pouco de saturação), grave entre 80 e 200 Hz"""
    c = corda(f, d + 0.03, 0.35, 0.25, 1.0, 0.12)
    return p1(satura(p1(c * suave((d + 0.03 - eixo(d + 0.03)) / 0.03)), 1.6))


def palhetada(fs, d, baixo=True, forca=1.0, abafa=0.0, brilho=0.6, espalha=0.012, t60=None):
    """palhetada num acorde: as cordas soam uma depois da outra (a palheta cruza em "espalha" s); dura d e é
    abafada no fim (a próxima palhetada)"""
    ordem = list(fs) if baixo else list(fs)[::-1]
    y = np.zeros(ns(d + espalha + 0.02))
    for i, f in enumerate(ordem):
        ti = espalha * i / max(1, len(ordem) - 1)
        di = max(0.03, d - ti)
        c = corda(f, di, brilho, abafa, forca * (1 - 0.08 * i), t60=t60)
        mix(y, ti, c * suave((di - eixo(di)) / 0.01))
    return y


def trinado(t, fa, fb, taxa=8.0, vib=0.3):
    """curva de tom (Hz) de um trinado entre fa e fb (taxa = ciclos por segundo) com vibrato de 6 Hz entrando"""
    sq = 0.5 + 0.5 * np.tanh(6.0 * np.sin(2 * np.pi * taxa * t - 0.3))
    v = vib * suave(t / 0.25) * np.sin(2 * np.pi * 6.0 * t)
    return fa * (fb / fa) ** sq * 2 ** (v / 12)


def guitarra(T):
    """guitarra holográfica: aparece no pulo, base de rock (power chords palhetados em semicolcheias com acentos
    nas batidas, abafados no meio, troca de acorde, deslize para o agudo), bateria e baixo; solo agudo com trinado
    e vibrato e acentos; moinho com virada de bateria e microfonia subindo; acorde final com prato, que cai junto
    com o holograma; passos leves no fim"""
    L = T["LEN"]
    n = ns(L)
    t = eixo(L)
    bt = 60.0 / T["bpm"]
    b0 = T["base"]
    cz = T["cruza"]
    E5 = [hz("E2"), hz("B2"), hz("E3")]
    G5 = [hz("G2"), hz("D3"), hz("G3")]
    t1, t2 = T["troca"]
    dz0, dz1 = T["deslize"]
    so = T["solo"]
    tr0, tr1 = T["trinado"]
    ac1, ac2 = T["acentos"]
    m0, m_baixo, m_tras, m_alto, m_frente = T["moinho"]
    fa = T["acorde"]
    d0, d1 = T["desliga"]
    # ---------- base (guitarra de base): baixo em cada colcheia, cima no meio ----------
    base = np.zeros(n)
    vel = np.zeros(n)
    palheta = np.zeros(n)
    golpe = np.zeros(n)
    ev = []
    k = 0
    while b0 + k * bt / 2 < dz0 - 0.01:
        tk = b0 + k * bt / 2
        ac = E5 if (tk < t1 - 1e-6 or tk >= t2 - 1e-6) else G5
        forte = k % 2 == 0                                   # acento nas batidas
        ev.append((tk, ac, True, forte))
        tu = tk + bt / 4
        if tu < dz0 - 0.05:
            ev.append((tu, ac, False, forte))
        k += 1
    for i, (tk, ac, baixo, forte) in enumerate(ev):
        prox = ev[i + 1][0] if i + 1 < len(ev) else dz0
        d = prox - tk - 0.004                                # a próxima palhetada abafa as cordas antes de soar
        if baixo and forte:                                  # acento: acorde aberto
            x = palhetada(ac, d, True, 1.0, 0.0, 0.65, 0.012)
            v = 1.0
        elif baixo:                                          # colcheia abafada (palm mute)
            x = palhetada(ac, d, True, 0.8, 0.9, 0.5, 0.01, t60=0.2)
            v = 0.72
        else:                                                # para cima, mais fraca e abafada (só as cordas de cima)
            x = palhetada(ac[1:], d, False, 0.55, 0.9, 0.55, 0.006, t60=0.09)
            v = 0.55
        mix(base, tk + cz * 0.5, x)
        vel = np.where(t >= tk + cz * 0.5 - 0.002, v, vel)
        mix(golpe, tk + cz * 0.5, 0.3 * v * np.exp(-eixo(0.1) / 0.02))   # o ataque passa da distorção
        tp = eixo(0.02)                                      # a palheta raspando as cordas (ataque nítido)
        mix(palheta, tk + cz * 0.3, pf(ruido(len(tp)), 1800, 8000, 2) * np.exp(-tp / 0.003) * (v if baixo else 0.6 * v))
    vel = pb(vel, 150, 1) + golpe
    base = caixa_amp(distorce(base * 0.6, 22.0, 0.15, 900), 4.0) * vel + p1(palheta) * db(-16)
    # ---------- solo (guitarra solo: mais ganho, eco) ----------
    solo = np.zeros(n)
    tt = eixo(so + 0.16 - dz0)                               # deslize para o agudo e segura o mi com vibrato
    u = np.clip(tt / (dz1 - dz0), 0, 1)
    f = hz("B3") * (hz("E5") / hz("B3")) ** suave(u) * 2 ** (0.3 * suave((tt - 0.2) / 0.1) * np.sin(2 * np.pi * 6 * tt) / 12)
    mix(solo, dz0, corda(f, len(tt) / SR, 0.75, 0, 0.9) * suave((tt[-1] - tt) / 0.01))
    corrida = [("G5", 0.05), ("A5", 0.045), ("B5", 0.045)]
    tc = so + 0.16
    for nm, d in corrida:                                    # subidinha ligada até o trinado
        mix(solo, tc, corda(hz(nm), d + 0.01, 0.75, 0, 0.6) * suave((d + 0.01 - eixo(d + 0.01)) / 0.006))
        tc += d
    trechos = [(tr0, ac1, "B5", "D6", 0.75, None), (ac1, ac2, "E6", "D6", 1.0, "D6"), (ac2, tr1, "F#6", "E6", 1.0, None)]
    for a, b, n1, n2, fz, dobra in trechos:                  # trinado (8 Hz) com vibrato (6 Hz); acento repalhetado
        tt = eixo(b - a + 0.01)
        f = trinado(tt, hz(n1), hz(n2), 8.0, 0.35 if b < tr1 else 0.6)
        if dobra:                                            # o acento entra com a nota puxada de baixo (bend)
            f = f * (hz(dobra) / hz(n1)) ** (1 - suave(tt / 0.07))
        mix(solo, a, corda(f, len(tt) / SR, 0.8, 0, fz) * suave((tt[-1] - tt) / 0.006))
    desce = ["E6", "D6", "B5", "A5", "G5", "E5"]             # descida rápida até o moinho
    dd = (m0 - tr1) / len(desce)
    for i, nm in enumerate(desce):
        d = dd + (0.25 if i == len(desce) - 1 else 0.008)
        mix(solo, tr1 + i * dd, corda(hz(nm), d, 0.75, 0, 0.55 if i else 0.8) * suave((d - eixo(d)) / 0.01))
    solo = p1(comp(p1(solo), -36.0, 6.0, 0.002, 0.06))       # compressor antes do pedal: as notas agudas sustentam
    solo = caixa_amp(distorce(solo * 0.8, 40.0, 0.2, 1100), 5.0)
    tt = eixo(fa - m0)                                       # microfonia subindo durante o moinho
    mic = np.sin(fase(hz("E6") * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * tt)))) + 0.3 * np.sin(fase(hz("E5") + 0 * tt))
    mic = caixa_amp(distorce(0.05 * mic, 20.0, 0.1, 1200), 3.0) * suave((tt - 0.05) / (fa - m0 - 0.05)) ** 2
    mix(solo, m0, mic * suave((tt[-1] - tt) / 0.01), db(-6))
    solo = solo + eco(solo, 0.19, 0.22, 2, 3200)
    # ---------- acorde final: soa até o holograma levar (o tom cai) ----------
    fin = np.zeros(n)
    tt = eixo(d1 - fa + 0.02)
    queda = 1 - 0.45 * suave((tt - (d0 - fa)) / (d1 - d0)) ** 1.5
    cheio = [hz(x) for x in ("E2", "B2", "E3", "B3", "E4")]
    for i, f0 in enumerate(cheio):
        ti = 0.02 * i / (len(cheio) - 1) + cz
        di = len(tt) / SR - ti
        mix(fin, fa + ti, corda(f0 * queda[:ns(di)], di, 0.7, 0, 1.0 - 0.06 * i, t60=3.0))
    fin = caixa_amp(distorce(fin * 0.6, 26.0, 0.15, 900), 4.0)
    fin *= 1 - suave((t - d0) / (d1 - d0))
    # ---------- bateria e baixo ----------
    bat = np.zeros(n)
    for tk in (b0, b0 + 1.5 * bt, b0 + 2 * bt, b0 + 4 * bt, b0 + 5.5 * bt, b0 + 6 * bt):
        mix(bat, tk, bumbo(88, 230, 0.1, 1.2, 1.5), db(-1))
    for tk in (b0 + bt, b0 + 3 * bt, b0 + 5 * bt):
        mix(bat, tk, caixa(200, 0.14), db(-1))
    j = 0
    while b0 + j * bt / 2 < m0 - 0.01:
        mix(bat, b0 + j * bt / 2, chimbal(j == 7), db(-9 if j % 2 else -12))
        j += 1
    for tk, g in ((b0, -6), (so, -8), (ac2, -8)):
        mix(bat, tk, prato(1.4), db(g))
    for tk, f, g in ((m0, None, -2), (m0 + bt / 4, 190, -2), (m0 + bt / 2, 150, -1), (m0 + 3 * bt / 4, 115, 0),
                     (m0 + 7 * bt / 8, 115, -2)):
        mix(bat, tk, caixa(210, 0.12) if f is None else tom_bat(f, 0.2, 0.5), db(g))   # virada no moinho
    mix(bat, fa, bumbo(85, 260, 0.14, 1.4, 1.7), db(1))
    pr = prato(2.0)
    mix(bat, fa, pr * (1 - suave((eixo(2.0) - (d0 - fa)) / (d1 - d0 + 0.05))), db(-4))
    bx = np.zeros(n)
    linha = [(b0 + i * bt / 2, "E2" if (b0 + i * bt / 2 < t1 - 1e-6 or b0 + i * bt / 2 >= t2 - 1e-6) else "G2") for i in range(8)]
    linha += [(so, "E2"), (so + bt / 2, "E2"), (ac1, "C3"), (ac1 + bt / 2, "C3"), (ac2, "D3"), (ac2 + bt / 2, "D3"),
              (m0, "D3")]
    for tk, nm in linha:
        mix(bx, tk + 0.005, baixo_corda(hz(nm), bt / 2 * 0.85), 1.0)
    db_ = baixo_corda(hz("E2"), d0 - fa + 0.1)
    mix(bx, fa + 0.005, db_ * (1 - suave((eixo(len(db_) / SR) - (d0 - fa - 0.2)) / 0.3)), 1.0)
    # ---------- corpo e holograma ----------
    fx = np.zeros(n)
    ta = T["agacha"]
    mix(fx, ta - 0.1, roupa(0.16, 0.8, pico=0.6), db(-13))
    p0, pt, pf_ = T["pulo"]
    mix(fx, p0, whoosh(pt - p0, 0.4, 300, 2400, 2.0), db(-13))
    mix(fx, pt, passo_tenis(0.8), db(-10))                   # aterrissa pela ponta
    mix(fx, pt + 0.018, passo_tenis(0.6), db(-12))
    mix(fx, pt, roupa(pf_ - pt, 0.9, pico=0.3), db(-14))
    a, b = T["liga"]
    roxo = [hz(x) for x in ("E5", "B5", "E6", "G6")]
    mix(fx, a, holo_liga(b - a, 150, 1800, 0.35, 10, notas=roxo, peso=0.3), db(-7))
    mix(fx, m0, whoosh(fa - m0 - 0.02, (m_alto - m0) / (fa - m0), 250, 3000, 1.8, peso=0.3), db(-9))   # braço no moinho
    mix(fx, d0, holo_desliga(d1 - d0, 1800, 160, 0.5), db(-8))
    for a, b in T["passos"]:
        mix(fx, a, roupa(b - a, 0.6, pico=0.7), db(-21))
        mix(fx, b - 0.02, passo_tenis(0.4), db(-21))
    mus = base * db(-1) + p1(solo) * db(-2) + p1(fin) * db(0) + sala(p1(bat), 0.3, 0.12) * db(-3) + p1(bx) * db(-3)
    return comp(mus, -12.0, 2.0, 0.005, 0.12) + sala(fx, 0.3, 0.12)


# ============================================================================================================
def main(ids):
    if "--antigo" not in ids:
        print("Os sons dos gestos agora são feitos por tools/emotes/sons/<id>.py (ex.: python3 tools/emotes/sons/"
              "passinho.py). Este arquivo só refaz a versão antiga, e só com --antigo.")
        return
    ids = [i for i in ids if i != "--antigo"]
    for nome in ids or list(TEMPOS):
        if nome not in TEMPOS or nome not in globals():
            print("gesto desconhecido:", nome)
            continue
        T = TEMPOS[nome]
        semente(nome)
        y = globals()[nome](T)
        y = np.pad(y, (0, max(0, ns(T["LEN"]) - len(y))))[:ns(T["LEN"])]
        out, dur, pk, mean, gr = grava(nome, y, ALVO[nome])
        print(f"{nome:11s} {dur:.2f} s  pico {pk:5.1f} dBFS  média {mean:5.1f} dB  (limitador tirou {gr:.1f} dB)"
              f"  -> {os.path.relpath(out, os.getcwd())}")


if __name__ == "__main__":
    main(sys.argv[1:])
