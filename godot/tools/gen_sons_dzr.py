"""Sons da área DZ ROYALE (cartões, transformação, cápsula, baú e revelação), feitos do zero: síntese em código,
nada gravado nem baixado. Mesmo mundo sonoro dos sons da caixa (tools/gen_sons_caixa.py): os mesmos blocos de
tools/gen_sons_remedio.py (band, modes, click, env_ad), baques graves que caem de tom, sinos de vidro, faíscas e um
pouco de sala. A cara da área: energia violeta (zumbidos e estalos elétricos), brilho dourado (sinos e faíscas) e
mecanismos de metal (travas, pistões, motores). As notas ficam em ré maior, para os sons combinarem entre si.
  dzr_cartas_entram      os cinco cartões entrando (sopros de ar macios, um depois do outro)
  dzr_flutuar            os cartões flutuando: zumbido suave e cintilante. LAÇO de 2 s sem estalo na emenda
                         (no Godot: AudioStreamOggVorbis.loop = true, ou "Loop" ligado na importação)
  dzr_energia_liga       a energia violeta ligando os cartões: estalos e faíscas elétricas que vão crescendo
  dzr_carga              a carga: giro acelerando e tom subindo, a tensão cresce até a fusão
  dzr_fusao              a fusão: implosão, baque grave e o clarão violeta-dourado
  dzr_cartao_novo        o cartão premium aparecendo: sinos dourados cintilando
  dzr_carta_vira         um cartão virando: estalo seco de papel duro e película
  dzr_nucleo_gira        o núcleo de energia girando cada vez mais rápido (zumbido que gira e sobe de tom)
  dzr_holograma          o holograma se formando: cintilar digital
  dzr_capsula_travas     as três travas pesadas da cápsula soltando, uma depois da outra
  dzr_capsula_abre       a cápsula abrindo: alívio pneumático e as portas no motor até o batente
  dzr_plataforma         a plataforma hidráulica subindo e parando firme
  dzr_bau_energia        a energia correndo no baú e as quatro travas acendendo (tom subindo com tims)
  dzr_bau_treme          o baú tremendo de energia
  dzr_rar_comum          revelação COMUM: dedilhado curto e macio
  dzr_rar_incomum        revelação INCOMUM: dedilhado mais brilhante
  dzr_rar_raro           revelação RARA: sinos claros cintilando
  dzr_rar_epico          revelação ÉPICA: acorde cheio crescendo
  dzr_rar_lendario       revelação LENDÁRIA: grande acorde dourado com cauda de faíscas
  dzr_rar_mitico         revelação MÍTICA: do escuro ao claro, golpe enorme, coro e faíscas vermelho-douradas
  dzr_nada               "não foi desta vez": duas notas macias descendo (sem deboche)
  dzr_cartoes_ganhos     cartões recebidos: embaralhar com brilho e um sino
  dzr_transformar_botao  o botão TRANSFORMAR: aperto pesado e premium
Volume: o pico fica em no máximo 0,89 e o volume como o alto-falante do celular toca (a medida "ouvido" de
gen_sons_botoes.py) fica no alvo de cada som, dentro da faixa dos sons da caixa e dos botões (assets/sfx/ui);
o RMS e os 50 ms mais fortes também não passam dos deles. Mono, 44,1 kHz, Vorbis q4.
uso: python3 tools/gen_sons_dzr.py [nomes...] [--saida PASTA]   (precisa de numpy e do ffmpeg)
     sem nomes gera todos em assets/sfx/dzr; os nomes podem vir com ou sem o "dzr_" (ex.: fusao rar_mitico).
     No fim confere cada arquivo gravado (decodifica o .ogg): duração, pico, RMS, volume e a emenda do laço.
"""
import os, sys, argparse, subprocess, tempfile, wave
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gen_sons_remedio as R
from gen_sons_remedio import SR, t_axis, band, modes, click, env_ad

AQUI = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(AQUI, "..", "assets", "sfx", "dzr"))
PICO = 0.89          # pico de cada arquivo (o mesmo dos botões)
PICO_MAX = 0.90      # depois de codificar (o Vorbis passa um pouco do pico: se passar disto, abaixa e grava de novo)
RMS_MAX = -17.6      # dB: o RMS do arquivo não passa do mais forte dos sons da caixa (caixa_brilho)
M50_MAX = -8.0       # dB: os 50 ms mais fortes, sem ponderação (caixa_cai -8,3; caixa_brilho -7,6)
QUALIDADE = "4"      # libvorbis -q:a
rng = np.random.default_rng(1)


def semente(s):
    """cada som tem a sua semente: gerar só um deles dá o mesmo resultado que gerar todos"""
    global rng
    rng = np.random.default_rng(s)
    R.rng = rng


# ---------------- notas (ré maior) ----------------
_NOTA = {"C": -9, "C#": -8, "D": -7, "D#": -6, "Eb": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1,
         "A": 0, "Bb": 1, "B": 2}

def hz(nome):
    """'D5', 'F#6', 'Bb2' -> Hz (lá 4 = 440)"""
    return 440.0 * 2 ** ((_NOTA[nome[:-1]] + 12 * (int(nome[-1]) - 4)) / 12)


# ---------------- base ----------------
def janela(t, a, b, sa=0.01, sb=0.01):
    """1 entre a e b, com bordas suaves"""
    return np.clip((t - a) / sa, 0, 1) * np.clip((b - t) / sb, 0, 1)

def varre(t, f0, f1, a, b, curva=1.0):
    """frequência que vai de f0 a f1 entre a e b (exponencial); antes de a fica em f0, depois de b em f1"""
    k = np.clip((t - a) / (b - a), 0, 1) ** curva
    return f0 * (f1 / f0) ** k

def fase(f):
    """fase (rad) de uma frequência que muda a cada amostra"""
    return 2 * np.pi * np.cumsum(f) / SR

def grave(t, at, f0, f1, tau, a, queda=0.06):
    """baque grave: senoide que cai de tom (de f0 para f1)"""
    y = np.zeros_like(t)
    i0 = int(round(at * SR))
    tt = np.maximum(t[i0:] - at, 0)
    f = f1 + (f0 - f1) * np.exp(-tt / queda)
    y[i0:] = a * np.sin(fase(f)) * (1 - np.exp(-tt / 0.0015)) * np.exp(-tt / tau)
    return y

def picote(n, bloco, chance, suave=0):
    """porta liga/desliga em blocos (estalos elétricos, falhas digitais); chance pode mudar no tempo (uma por
    amostra); suave: rampa (em amostras) nas bordas"""
    nb = n // bloco + 1
    c = np.asarray(chance)[np.minimum(np.arange(nb) * bloco, n - 1)] if np.ndim(chance) else chance
    g = (rng.uniform(0, 1, nb) < c).repeat(bloco)[:n].astype(float)
    if suave > 1:
        g = np.convolve(g, np.ones(suave) / suave, "same")
    return g

def vento(ruido, fc, larg=0.32, lo=110, hi=9000, nb=16):
    """ruído passando por um filtro cujo centro (fc, um valor por amostra) anda: sopros, sucção, chiados"""
    X = np.fft.rfft(ruido)
    f = np.fft.rfftfreq(len(ruido), 1 / SR)
    out = np.zeros_like(ruido)
    lfc = np.log(np.maximum(fc, 1.0))
    for c in np.geomspace(lo, hi, nb):
        a, b = c / 1.17, c * 1.17
        g = np.clip((f - a * 0.8) / (a * 0.2), 0, 1) * np.clip((b * 1.2 - f) / (b * 0.2), 0, 1)
        out += np.fft.irfft(X * g, len(ruido)) * np.exp(-((np.log(c) - lfc) / larg) ** 2)
    return out

def filtro(x, lo=None, hi=None, ordem=2, laco=False, vale_db=0.0, vale_hz=3000.0):
    """passa-altas / passa-baixas (módulo do Butterworth, fase zero, pela FFT) e um vale suave opcional (amacia o
    3 kHz do alto-falante do celular). Sem laço, folga de zeros nos dois lados para a resposta não dar a volta
    no arquivo; com laço, circular (o fim continua emendando no começo)."""
    pad = 0 if laco else int(0.25 * SR)
    xx = np.concatenate([np.zeros(pad), x, np.zeros(pad)]) if pad else x
    X = np.fft.rfft(xx)
    f = np.maximum(np.fft.rfftfreq(len(xx), 1 / SR), 1e-3)
    g = np.ones_like(f)
    if lo:
        g /= np.sqrt(1 + (lo / f) ** (2 * ordem))
    if hi:
        g /= np.sqrt(1 + (f / hi) ** (2 * ordem))
    if vale_db:
        g *= 10 ** (vale_db / 20 * np.exp(-(np.log2(f / vale_hz) / 0.8) ** 2))
    out = np.fft.irfft(X * g, len(xx))
    return out[pad:pad + len(x)] if pad else out

def conv(a, b):
    n = len(a) + len(b) - 1
    L = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(a, L) * np.fft.rfft(b, L), L)[:n]

def sala(y, tam=0.3, mix=0.2, lo=200, hi=6000, laco=False):
    """um pouco de sala (eco curto e abafado) para não soar seco; laco=True: a cauda dá a volta no arquivo.
    A resposta é filtrada com folga de zeros (sem dar a volta: o começo forte não vaza para o fim dela), deixa o
    grave de fora (lo, os baques não ganham um "vum" solto na cauda) e tem o fim apagado."""
    n = int(tam * SR)
    k = np.arange(n)
    ir = rng.normal(0, 1, n) * np.exp(-k / (n * 0.22))
    ir = filtro(ir, lo, hi, 4) * np.clip((n - k) / (0.2 * n), 0, 1)
    ir[0] = 0
    if laco:
        w = np.fft.irfft(np.fft.rfft(y) * np.fft.rfft(ir, len(y)), len(y))
    else:
        w = conv(y, ir)[:len(y)]
    w = w / (np.max(np.abs(w)) + 1e-9) * np.max(np.abs(y))
    return y + w * mix


# ---------------- instrumentos ----------------
SINO = ((1.0, 1.0, 1.0), (2.76, 0.35, 0.45), (5.4, 0.15, 0.25))            # vidro (o mesmo da caixa_brilho)
OURO = ((1.0, 1.0, 1.0), (2.0, 0.3, 0.55), (2.76, 0.18, 0.4), (4.07, 0.1, 0.28), (5.4, 0.07, 0.2))   # metal dourado

def sino(t, at, f, dec, amp, parciais=SINO, det=0.004, ataque=0.006):
    """sino: parciais (razão, amplitude, fração da queda), cada um em par levemente desafinado (cintila)"""
    y = np.zeros_like(t)
    i0 = int(round(at * SR))
    if i0 >= len(t):
        return y
    tt = np.maximum(t[i0:] - at, 0)
    for h, ah, dh in parciais:
        fh = f * h
        if fh > 12000:
            continue
        env = (1 - np.exp(-tt / ataque)) * np.exp(-tt / (dec * dh))
        for d in (-det, det):
            y[i0:] += np.sin(2 * np.pi * fh * (1 + d) * tt + rng.uniform(0, 6.28)) * env * ah * 0.5
    return y * amp

def faiscas(t, qtd, t0, t1, f0, f1, amp, queda=1.0, dec=(0.025, 0.06)):
    """faíscas: tims agudos curtinhos espalhados entre t0 e t1, cada vez mais fracos (queda em s)"""
    y = np.zeros_like(t)
    for _ in range(qtd):
        at = rng.uniform(t0, t1)
        f = float(np.exp(rng.uniform(np.log(f0), np.log(f1))))
        a = amp * rng.uniform(0.35, 1.0) * np.exp(-(at - t0) / queda)
        d = rng.uniform(*dec)
        i0 = int(round(at * SR))
        i1 = min(len(t), i0 + int(d * 9 * SR))
        if i0 >= i1:
            continue
        tt = t[i0:i1] - t[i0]
        env = (1 - np.exp(-tt / 0.0008)) * np.exp(-tt / d)
        y[i0:i1] += (np.sin(2 * np.pi * f * tt + rng.uniform(0, 6.28))
                     + 0.45 * np.sin(2 * np.pi * f * 1.5 * tt + rng.uniform(0, 6.28)) * np.exp(-tt / (d * 0.6))) * env * a
    return y

def dedilhado(t, at, f, dec, amp, brilho=0.6, fmax=9000.0):
    """corda dedilhada macia: harmônicos que somem mais depressa quanto mais agudos (brilho < 1 escurece)"""
    y = np.zeros_like(t)
    i0 = int(round(at * SR))
    tt = np.maximum(t[i0:] - at, 0)
    k = 1
    while k * f < fmax and k <= 24:
        a = brilho ** (k - 1) / k
        d = dec / (1 + 0.5 * (k - 1))
        y[i0:] += a * np.sin(2 * np.pi * f * k * (1 + 0.0003 * k * k) * tt + rng.uniform(0, 6.28)) * np.exp(-tt / d)
        k += 1
    y[i0:] *= 1 - np.exp(-tt / 0.0015)
    return y * amp

def cama(t, notas, fc, vozes=3, det=0.005, fmax=9000.0, pesos=None):
    """acorde de serras desafinadas (aditivas) passando por um passa-baixas que anda (fc: um valor por amostra);
    pesos: volume de cada nota (as graves mais baixas deixam o acorde cheio sem embolar)"""
    y = np.zeros_like(t)
    ifc4 = 1.0 / np.maximum(fc, 20.0) ** 4
    for f, peso in zip(notas, pesos or [1.0] * len(notas)):
        for v in range(vozes):
            d = det * (2 * v / (vozes - 1) - 1) if vozes > 1 else 0.0
            fv = f * (1 + d)
            ph = 2 * np.pi * fv * t + rng.uniform(0, 6.28)
            k = 1
            while k * fv < fmax:
                y += np.sin(k * ph) * (peso / k) / np.sqrt(1 + (k * fv) ** 4 * ifc4)
                k += 1
    return y / (len(notas) * vozes)

AH = ((730, 90, 1.0), (1090, 110, 0.5), (2440, 170, 0.25), (3300, 230, 0.1))   # vogal "á" (centro, largura, peso)

def coro(t, notas, vozes=4, vib=5.2, fmax=6000.0):
    """coro cantando "á": cada voz com o seu vibrato e desafinação, harmônicos pesados pelas formantes da vogal"""
    y = np.zeros_like(t)
    for f in notas:
        for _ in range(vozes):
            d = rng.uniform(-0.006, 0.006)
            vr = vib * rng.uniform(0.85, 1.15)
            fv = f * (1 + d) * (1 + rng.uniform(0.003, 0.006) * np.sin(2 * np.pi * vr * t + rng.uniform(0, 6.28)))
            ph = fase(fv)
            k = 1
            while k * f < fmax:
                a = sum(g / (1 + ((k * f - F) / bw) ** 2) for F, bw, g in AH) + 0.015
                y += a / k ** 0.6 * np.sin(k * ph + rng.uniform(0, 6.28))
                k += 1
    return y / (len(notas) * vozes)

def tom_harm(ph, amps):
    """onda com harmônicos (amps[0] = fundamental)"""
    return sum(a * np.sin((k + 1) * ph) for k, a in enumerate(amps))


# ---------------- 1) os cinco cartões entrando ----------------
def cartas_entram():
    D = 1.0
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    brilhos = ["A6", "D7", "E7", "F#7", "A7"]
    for i in range(5):
        at = 0.01 + 0.105 * i + rng.uniform(-0.008, 0.008)
        dur = 0.2 + rng.uniform(-0.015, 0.015)
        k = np.clip((t - at) / dur, 0, 1) ** 0.75          # chega rápido e assenta devagar
        sino_k = np.sin(np.pi * k)
        topo = 2300 * (1 + 0.07 * i) * rng.uniform(0.95, 1.05)
        fc = 650 * (topo / 650) ** sino_k                   # o ar clareia quando o cartão passa
        tremula = 1 + 0.18 * np.sin(2 * np.pi * rng.uniform(38, 55) * t + rng.uniform(0, 6.28))   # a borda do cartão
        y += vento(rng.normal(0, 1, n), fc, 0.33, 250, 9000, 14) * sino_k ** 2 * tremula * (0.75 + 0.06 * i)
        # o cartão assenta: toque macio de papel e um brilho fino (sobe a cada cartão)
        ta = at + dur * 0.8
        y += click(D, ta, 0.0009, 0.12, 1800, 8000)
        y += sino(t, ta, hz(brilhos[i]), 0.14, 0.07, SINO, 0.003, 0.002)
    # um "vum" grave e macio por baixo (peso)
    y += np.sin(fase(varre(t, 120, 150, 0.0, 0.6))) * janela(t, 0.02, 0.7, 0.15, 0.3) * 0.03
    return sala(y, 0.35, 0.2)


# ---------------- 2) os cartões flutuando (laço) ----------------
def flutuar():
    """tudo com número inteiro de ciclos em 2 s (frequências e oscilações múltiplas de 0,5 Hz), ruído filtrado
    pela FFT (circular) e sala circular: o fim emenda no começo sem estalo"""
    D = 2.0
    n = int(round(D * SR))
    t = np.arange(n) / SR
    w = 2 * np.pi
    y = np.zeros(n)

    def osc(f, a, vib=0.0):
        # vib: vibrato de 0,5 Hz (fração da frequência); fase escrita direto (sem soma acumulada) para fechar o ciclo
        return a * np.sin(w * f * t + (vib * f / 0.5) * np.sin(w * 0.5 * t + rng.uniform(0, w)) + rng.uniform(0, w))

    # zumbido grave (ré e lá; cada um com um gêmeo 0,5 Hz acima, que faz o som respirar devagar)
    for f, a in [(146.5, 0.08), (147.0, 0.06), (220.0, 0.06), (220.5, 0.045), (293.0, 0.09), (293.5, 0.06)]:
        y += osc(f, a)
    # meio: a energia respirando
    y += (osc(587.0, 0.12) + osc(880.0, 0.09) + osc(1174.0, 0.05)) * (0.65 + 0.35 * np.sin(w * 0.5 * t + 0.8))
    # cintilar: pares batendo devagar, com vibrato lento e um tremido leve
    trem = 0.75 + 0.25 * np.sin(w * 6.0 * t)
    for f, df, a in [(1760.0, 1.5, 0.045), (2349.0, 2.5, 0.033), (2960.0, 3.0, 0.024), (3520.0, 2.0, 0.015)]:
        y += (osc(f, a, 0.0012) + osc(f + df, a, 0.0012)) * trem
    # ar agudo bem baixo
    y += band(rng.normal(0, 1, n), 2500, 8000) * (0.7 + 0.3 * np.sin(w * 0.5 * t + 2.0)) * 0.018
    return sala(y, 0.5, 0.22, laco=True)


# ---------------- 3) a energia ligando os cartões ----------------
def energia_liga():
    D = 1.4
    t = t_axis(D)
    n = len(t)
    TL = 0.86                       # ligou
    p = np.clip(t / TL, 0, 1)
    y = np.zeros(n)
    # o feixe violeta se formando: tom subindo (com a quinta), tremido cada vez mais rápido
    ph = fase(varre(t, 210, 620, 0.0, TL, 1.2))
    feixe = np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph) + 0.25 * np.sin(1.5 * ph)
    trem = 0.6 + 0.4 * np.sin(fase(varre(t, 7, 24, 0.0, TL))) ** 2
    y += feixe * trem * janela(t, 0.0, TL + 0.03, 0.12, 0.03) * (0.15 + 0.85 * p ** 1.5) * 0.14
    # arco elétrico: zumbido rasgado que liga e desliga em trechos cada vez mais juntos
    pa = fase(118 * (1 + 0.3 * p))
    arco = band(sum(np.sin(k * pa) / k for k in range(1, 40)), 250, 6500)
    crepita = band(rng.normal(0, 1, n), 1800, 9000) * picote(n, 64, 0.5, 8)
    gate = np.zeros(n)
    at = 0.03
    while at < TL:
        k = at / TL
        dur = rng.uniform(0.012, 0.05)
        gate += janela(t, at, at + dur, 0.0015, 0.008) * (0.3 + 0.7 * k) * rng.uniform(0.5, 1.0)
        at += rng.exponential(1.0 / (6 + 32 * k ** 1.5))
    y += (arco * 0.12 + crepita * 0.16) * gate
    # zaps: assobios curtíssimos descendo
    at = 0.05
    while at < TL:
        k = at / TL
        dur = rng.uniform(0.015, 0.04)
        i0 = int(at * SR)
        i1 = min(n, i0 + int(dur * SR))
        tt = t[i0:i1] - t[i0]
        fz = rng.uniform(2600, 5200) * 0.35 ** (tt / dur)
        y[i0:i1] += np.sin(fase(fz)) * np.exp(-tt / (dur * 0.5)) * (1 - np.exp(-tt / 0.0008)) \
            * (0.25 + 0.75 * k) * rng.uniform(0.5, 1.0) * 0.12
        at += rng.exponential(1.0 / (5 + 20 * k ** 1.6))
    # ligou: estalo brilhante, "tum" e tims de vidro; a energia fica ligada um instante e some
    y += band(rng.normal(0, 1, n), 2000, 11000) * env_ad(t, TL, 0.0008, 0.03) * 0.22
    y += grave(t, TL, 160, 70, 0.1, 0.4)
    y += sino(t, TL + 0.004, hz("D6"), 0.25, 0.09) + sino(t, TL + 0.012, hz("A6"), 0.22, 0.07)
    y += feixe * env_ad(t, TL, 0.005, 0.1) * 0.1
    return sala(y, 0.4, 0.22)


# ---------------- 4) a carga ----------------
def carga():
    D = 2.26
    t = t_axis(D)
    n = len(t)
    T = 2.12                        # o topo (aqui entra a fusão)
    p = np.clip(t / T, 0, 1)
    fim = janela(t, 0.0, T + 0.12, 0.06, 0.12)
    vol = (0.12 + 0.88 * p ** 1.8) * fim
    f = varre(t, 70, 560, 0.0, T, 1.7)          # sobe devagar e depois cada vez mais rápido
    ph = fase(f)
    gira = 0.5 + 0.5 * np.sin(fase(varre(t, 2.5, 30, 0.0, T, 1.4))) ** 2      # o giro acelerando
    y = band(tom_harm(ph, [1, 0.55, 0.35, 0.2, 0.12]), 50, 5000) * gira * vol * 0.3
    y += np.sin(ph * 0.5) * vol * 0.12                                        # peso (meia frequência)
    # brilho subindo: duas serras desafinadas 4x acima, entrando devagar
    for d in (-0.006, 0.006):
        p2 = fase(f * 4 * (1 + d))
        y += band(sum(np.sin(k * p2) / k for k in range(1, 8)), 300, 9000) * p ** 2.5 * fim * 0.05
    # o ar girando e subindo
    y += vento(rng.normal(0, 1, n), varre(t, 350, 6500, 0.0, T, 1.6), 0.3) * (0.1 + 0.9 * p ** 2) \
        * (0.75 + 0.25 * gira) * fim * 0.45
    # estalos de energia perto do topo
    crep = band(rng.normal(0, 1, n), 2000, 9000) * picote(n, 80, 0.3, 8)
    y += crep * np.clip((p - 0.55) / 0.45, 0, 1) ** 2 * fim * 0.12
    return sala(y, 0.4, 0.2)


# ---------------- 5) a fusão ----------------
def fusao():
    D = 1.8
    t = t_axis(D)
    n = len(t)
    TB = 0.38                       # o baque
    TV = TB - 0.025                 # começa o vácuo (silêncio curtinho antes do baque)
    ruido = rng.normal(0, 1, n)
    y = np.zeros(n)
    # implosão: tudo é sugado (ruído crescendo e clareando, tom subindo) e corta no vácuo
    suga = np.clip(t / TV, 0, 1) ** 2.6 * janela(t, 0.0, TV, 0.05, 0.006)
    y += vento(ruido, varre(t, 500, 7000, 0.0, TV, 1.3), 0.3) * suga * 0.8
    pz = fase(varre(t, 160, 1300, 0.0, TV, 1.8))
    y += (np.sin(pz) + 0.4 * np.sin(2 * pz)) * suga * 0.25
    # o baque grave e o estalo
    y += grave(t, TB, 125, 36, 0.42, 0.75)
    y += grave(t, TB, 260, 85, 0.07, 0.3)
    y += band(ruido, 30, 700) * env_ad(t, TB, 0.003, 0.14) * 0.35
    y += click(D, TB, 0.002, 0.6, 700, 9000)
    # o sopro saindo
    fc = 5200 * np.exp(-np.clip(t - TB, 0, None) / 0.14) + 350
    y += vento(rng.normal(0, 1, n), fc, 0.4) * env_ad(t, TB, 0.004, 0.25) * 0.35
    # o clarão: chiado brilhante, acorde de sinos dourados, dois tons violeta tremendo e faíscas
    y += band(ruido, 3000, 11000) * env_ad(t, TB, 0.002, 0.16) * 0.16
    for i, nm in enumerate(["D6", "F#6", "A6", "D7", "E7"]):
        y += sino(t, TB + 0.006 + 0.018 * i, hz(nm), 0.75, 0.1 * (1 - 0.1 * i), OURO)
    trem = 0.6 + 0.4 * np.sin(2 * np.pi * 7 * t) ** 2
    for f0 in (hz("A5"), hz("D6")):
        for d in (-0.003, 0.003):
            y += np.sin(2 * np.pi * f0 * (1 + d) * t) * env_ad(t, TB, 0.02, 0.45) * trem * 0.035
    y += faiscas(t, 22, TB + 0.02, 1.3, 3000, 7500, 0.055, 0.45)
    return sala(y, 0.7, 0.3)


# ---------------- 6) o cartão premium aparecendo ----------------
def cartao_novo():
    D = 1.9
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # o ar clareando
    y += vento(rng.normal(0, 1, n), varre(t, 900, 6000, 0.0, 0.22, 0.9), 0.35) * janela(t, 0.0, 0.3, 0.12, 0.12) * 0.22
    # arpejo dourado subindo
    for i, nm in enumerate(["D6", "F#6", "A6", "D7", "F#7"]):
        y += sino(t, 0.06 + 0.06 * i, hz(nm), 0.7, 0.09 * (1 - 0.08 * i), OURO)
    # cama quente por baixo
    for nm, a in [("D4", 0.05), ("A4", 0.045), ("D5", 0.04), ("F#5", 0.03)]:
        vib = 1 + 0.002 * np.sin(2 * np.pi * 5.2 * t + rng.uniform(0, 6.28))
        y += np.sin(fase(hz(nm) * vib)) * env_ad(t, 0.05, 0.18, 0.55) * a
    # cintilar agudo tremendo
    trem = 0.5 + 0.5 * np.sin(2 * np.pi * 11 * t) ** 2
    for nm in ("F#7", "A7"):
        for d in (-0.003, 0.003):
            y += np.sin(2 * np.pi * hz(nm) * (1 + d) * t + rng.uniform(0, 6.28)) * env_ad(t, 0.25, 0.1, 0.45) * trem * 0.012
    y += faiscas(t, 28, 0.08, 1.3, 3200, 8000, 0.04, 0.45)
    return sala(y, 0.6, 0.28)


# ---------------- 7) um cartão virando ----------------
def carta_vira():
    D = 0.36
    t = t_axis(D)
    n = len(t)
    TS = 0.06                       # o estalo
    y = np.zeros(n)
    # o ar do cartão virando (sopro rápido)
    y += vento(rng.normal(0, 1, n), varre(t, 1200, 5000, 0.005, TS), 0.35, 400, 10000, 14) \
        * janela(t, 0.005, TS + 0.004, 0.035, 0.006) * 0.3
    # o estalo do papel duro com película
    y += click(D, TS, 0.0012, 1.0, 1300, 11000)
    y += modes(D, TS, [1680, 2510, 3940, 5650], [0.012, 0.009, 0.006, 0.004], [0.22, 0.16, 0.1, 0.05], 0.03)
    y += grave(t, TS, 300, 180, 0.02, 0.12)
    # a película brilhando (crepitar fininho) e um brilho
    y += band(rng.normal(0, 1, n), 4500, 10000) * picote(n, 36, 0.45, 6) * env_ad(t, TS, 0.001, 0.035) * 0.16
    y += sino(t, TS + 0.002, hz("A7"), 0.08, 0.03, SINO, 0.003, 0.001)
    # assenta (toque leve)
    y += click(D, TS + 0.045, 0.0008, 0.18, 1500, 8000)
    return sala(y, 0.18, 0.12)


# ---------------- 8) o núcleo de energia girando ----------------
def nucleo_gira():
    D = 2.05
    t = t_axis(D)
    n = len(t)
    TT = 1.55                       # velocidade máxima
    p = np.clip(t / TT, 0, 1)
    env = janela(t, 0.0, D - 0.01, 0.1, 0.4)
    vol = (0.18 + 0.82 * p ** 1.3) * env
    rot = fase(varre(t, 1.5, 15.0, 0.0, TT, 1.3))                      # a volta do núcleo (rad)
    f0 = varre(t, 52, 205, 0.0, TT, 1.4) * (1 + 0.012 * np.sin(rot))   # doppler: sobe e desce a cada volta
    ph = fase(f0)
    hum = band(sum(np.sin(k * ph + 0.3 * k) / k ** 0.75 for k in range(1, 14)), 90, 4500)
    y = hum * (0.62 + 0.38 * (0.5 + 0.5 * np.cos(rot))) * vol * 0.32
    # o assobio subindo
    y += (np.sin(8 * ph) * 0.6 + np.sin(12 * ph + 1.0) * 0.3) * (0.5 + 0.5 * np.cos(rot + 0.8)) * p ** 1.5 * env * 0.09
    # "phaser": uma cópia atrasada que anda com a volta (os vales do filtro giram)
    idx = np.arange(n) - (0.0012 + 0.0008 * np.sin(rot)) * SR
    i0 = np.floor(idx).astype(int)
    fr = idx - i0
    y = y + 0.55 * (y[np.clip(i0, 0, n - 1)] * (1 - fr) + y[np.clip(i0 + 1, 0, n - 1)] * fr)
    # chiado de energia nas voltas e o peso
    y += band(rng.normal(0, 1, n), 2500, 8000) * (0.5 + 0.5 * np.cos(rot)) ** 3 * p ** 2 * env * 0.07
    y += np.sin(ph * 0.5) * vol * 0.03
    return sala(y, 0.45, 0.22)


# ---------------- 9) o holograma se formando ----------------
def holograma():
    D = 1.2
    t = t_axis(D)
    n = len(t)
    TL = 0.66                       # pronto
    y = np.zeros(n)
    # varredura subindo, picotada
    y += vento(rng.normal(0, 1, n), varre(t, 700, 7000, 0.0, TL), 0.3) * janela(t, 0.0, TL, 0.06, 0.08) \
        * (0.55 + 0.45 * picote(n, 300, 0.6, 40)) * 0.2
    # bipes digitais (pentatônica de ré) subindo
    escala = [hz(x) for x in ["D6", "E6", "F#6", "A6", "B6", "D7", "E7", "F#7", "A7"]]
    nb = 20
    for i in range(nb):
        at = 0.04 + (TL - 0.08) * i / nb + rng.uniform(-0.008, 0.008)
        f = escala[int(np.clip(i * len(escala) / nb + rng.integers(-2, 3), 0, len(escala) - 1))]
        dur = rng.uniform(0.018, 0.032)
        i0 = int(at * SR)
        i1 = min(n, i0 + int(dur * SR))
        tt = t[i0:i1] - t[i0]
        s = np.sin(2 * np.pi * f * tt)
        if 3 * f < 9000:
            s += np.sin(6 * np.pi * f * tt) / 5          # um pouco de quadrada (digital), sem passar de 9 kHz
        env = np.clip(tt / 0.003, 0, 1) * np.clip((dur - tt) / 0.008, 0, 1)
        y[i0:i1] += s * env * rng.uniform(0.5, 1.0) * 0.045 * (0.6 + 0.4 * i / nb)
    # falhas: ruído "amostrado e segurado" em rajadas curtas
    g = np.zeros(n)
    for _ in range(4):
        at = rng.uniform(0.1, TL - 0.05)
        L = int(rng.uniform(0.02, 0.045) * SR)
        hold = int(SR / rng.uniform(1800, 3500))
        i0 = int(at * SR)
        sh = np.repeat(rng.uniform(-1, 1, L // hold + 1), hold)[:L]
        g[i0:i0 + L] += sh * np.clip(np.arange(L) / (0.002 * SR), 0, 1) * np.clip((L - np.arange(L)) / (0.004 * SR), 0, 1)
    y += band(g, 800, 8000) * 0.07
    # a imagem firmando: acorde suave que treme rápido, o tremido desacelera e para
    trem = 0.5 + 0.5 * np.cos(fase(varre(t, 26, 4, 0.25, TL + 0.1)))
    firme = np.clip((t - TL) / 0.15, 0, 1)
    trem = trem * (1 - firme) + firme
    for nm, a in [("A5", 0.05), ("D6", 0.045), ("F#6", 0.035), ("A6", 0.025)]:
        for d in (-0.003, 0.003):
            y += np.sin(2 * np.pi * hz(nm) * (1 + d) * t + rng.uniform(0, 6.28)) * trem * janela(t, 0.22, D - 0.02, 0.3, 0.45) * a
    # pronto: tim digital
    y += sino(t, TL, hz("A6"), 0.2, 0.06) + sino(t, TL + 0.03, hz("E7"), 0.16, 0.04)
    y += click(D, TL, 0.0006, 0.12, 2500, 9000)
    return sala(y, 0.4, 0.22)


# ---------------- 10) as travas da cápsula ----------------
ACO = [310, 742, 1210, 1763, 2410, 3120]       # aço grosso ressoando (inarmônico)

def trava_pesada(D, t, at, a, base=1.0):
    n = len(t)
    y = np.zeros(n)
    # o motorzinho puxando o pino (zumbido curto subindo)
    ps = fase(varre(t, 330 * base, 520 * base, at - 0.07, at - 0.005))
    y += band(tom_harm(ps, [1, 0.5, 0.3]), 250, 3500) * janela(t, at - 0.07, at - 0.004, 0.02, 0.006) * 0.1 * a
    # o pino batendo no fim do curso: baque, estalo e o aço ressoando
    y += grave(t, at, 150 * base, 60 * base, 0.07, 0.55 * a)
    y += click(D, at, 0.0025, 0.9 * a, 500, 8000)
    y += band(rng.normal(0, 1, n), 60, 1200) * env_ad(t, at, 0.001, 0.03) * 0.35 * a
    y += modes(D, at, [f * base * rng.uniform(0.98, 1.02) for f in ACO], [0.22, 0.16, 0.11, 0.08, 0.055, 0.04],
               [x * a * 1.7 for x in [0.16, 0.13, 0.1, 0.07, 0.05, 0.035]])
    # a mola da trava e um alívio de ar curtinho
    y += click(D, at + 0.012, 0.0008, 0.4 * a, 2500, 11000)
    y += modes(D, at + 0.012, [2850 * base, 4200 * base], [0.025, 0.018], [0.08 * a, 0.05 * a])
    y += band(rng.normal(0, 1, n), 2500, 8000) * env_ad(t, at + 0.02, 0.006, 0.07) * 0.1 * a
    return y

def capsula_travas():
    D = 1.2
    t = t_axis(D)
    y = np.zeros(len(t))
    for at, a, b in [(0.09, 0.85, 1.04), (0.41, 0.92, 1.0), (0.73, 1.0, 0.94)]:
        y += trava_pesada(D, t, at, a, b)
    return sala(y, 0.35, 0.22)


# ---------------- 11) a cápsula abrindo ----------------
def capsula_abre():
    D = 1.45
    t = t_axis(D)
    n = len(t)
    ruido = rng.normal(0, 1, n)
    y = np.zeros(n)
    # alívio pneumático: estalo e o chiado forte que vai baixando
    y += click(D, 0.01, 0.002, 0.5, 600, 9000)
    y += grave(t, 0.01, 180, 90, 0.05, 0.35)
    y += vento(ruido, varre(t, 6500, 2800, 0.01, 0.6, 0.7), 0.5, 600, 10000, 14) * env_ad(t, 0.01, 0.004, 0.28) * 0.55
    # o apito do ar escapando (estreito, descendo)
    y += band(rng.normal(0, 1, n), 1, 180) * np.sin(fase(varre(t, 4300, 3100, 0.01, 0.4))) * env_ad(t, 0.012, 0.01, 0.12) * 0.25
    # as portas: motor (zumbido com harmônicos), engrenagem e o deslizar
    T0, T1 = 0.2, 1.06
    pm = fase(varre(t, 92, 128, T0, T1, 0.6))
    motor = band(sum(np.sin(k * pm) / k ** 1.1 for k in range(1, 26)), 70, 3000) * (1 + 0.15 * np.sin(2 * np.pi * 31 * t))
    em = janela(t, T0, T1, 0.06, 0.04)
    y += motor * em * 0.09
    y += np.sin(7.5 * pm) * em * 0.025
    y += band(rng.normal(0, 1, n), 300, 2600) * em * (0.6 + 0.4 * np.sin(2 * np.pi * 3.3 * t)) * 0.05
    # as portas param no batente
    TS = 1.08
    y += grave(t, TS, 135, 68, 0.09, 0.6)
    y += click(D, TS, 0.002, 0.45, 600, 9000)
    y += modes(D, TS, [415, 985, 1640, 2480, 3300], [0.16, 0.11, 0.08, 0.05, 0.035], [0.1, 0.08, 0.06, 0.04, 0.025], 0.02)
    y += band(ruido, 2000, 7000) * env_ad(t, TS + 0.01, 0.005, 0.06) * 0.06
    return sala(y, 0.4, 0.22)


# ---------------- 12) a plataforma hidráulica ----------------
def plataforma():
    D = 1.65
    t = t_axis(D)
    n = len(t)
    TS = 1.22                       # parada
    y = np.zeros(n)
    fm = varre(t, 46, 63, 0.0, TS, 0.8)
    fm = fm * np.where(t > TS, 0.75 + 0.25 * np.exp(-(t - TS) / 0.08), 1.0)   # o motor perde o tom quando para
    pm = fase(fm)
    em = janela(t, 0.0, TS + 0.06, 0.15, 0.06)
    motor = band(sum(np.sin(k * pm + 0.7 * k) / k for k in range(1, 40)), 150, 2400)
    y += motor * (1 + 0.18 * np.sin(2 * np.pi * 9.0 * t)) * em * 0.24         # a bomba pulsando
    # o óleo correndo e o assobio do servo subindo
    y += band(rng.normal(0, 1, n), 120, 1200) * em * (0.7 + 0.3 * np.sin(2 * np.pi * 2.2 * t)) * 0.2
    pw = fase(varre(t, 420, 600, 0.05, TS))
    y += (np.sin(pw) + 0.3 * np.sin(2 * pw)) * em * 0.05
    # os trilhos (tiquinhos)
    at = 0.12
    while at < TS - 0.05:
        y += click(D, at, 0.0007, rng.uniform(0.08, 0.16), 1500, 7000)
        at += rng.uniform(0.07, 0.13)
    # parada firme: baque, estalo, o metal grave e o alívio da pressão
    y += grave(t, TS, 112, 44, 0.12, 0.35)
    y += grave(t, TS, 230, 95, 0.05, 0.25)
    y += click(D, TS, 0.0025, 0.9, 500, 8000)
    y += band(rng.normal(0, 1, n), 80, 1500) * env_ad(t, TS, 0.002, 0.05) * 0.3
    y += modes(D, TS, [182, 456, 818, 1243, 1797, 2480], [0.25, 0.18, 0.12, 0.08, 0.05, 0.035],
               [0.26, 0.21, 0.17, 0.12, 0.07, 0.045], 0.02)
    y += band(rng.normal(0, 1, n), 1800, 8000) * env_ad(t, TS + 0.06, 0.006, 0.12) * 0.12
    return sala(y, 0.45, 0.22)


# ---------------- 13) a energia correndo no baú ----------------
def bau_energia():
    D = 1.65
    t = t_axis(D)
    n = len(t)
    TF = 0.98                       # tudo aceso
    y = np.zeros(n)
    rot = fase(varre(t, 3.0, 9.0, 0.0, TF))
    ph = fase(varre(t, 185, 440, 0.0, TF, 1.1) * (1 + 0.006 * np.sin(rot)))
    env = janela(t, 0.0, TF + 0.2, 0.15, 0.3) * (0.3 + 0.7 * np.clip(t / TF, 0, 1))
    y += band(tom_harm(ph, [1, 0.5, 0.3, 0.15]), 120, 5000) * (0.65 + 0.35 * np.cos(rot)) * env * 0.12
    y += vento(rng.normal(0, 1, n), 2600 * np.exp(0.5 * np.sin(rot)), 0.35) * env * 0.08     # o brilho correndo
    # as travas acendendo (tims subindo)
    for i, (at, nm) in enumerate([(0.16, "A5"), (0.36, "D6"), (0.56, "F#6"), (0.76, "A6")]):
        y += sino(t, at, hz(nm), 0.3, 0.16 + 0.015 * i)
        y += click(D, at, 0.0008, 0.15, 2500, 9000)
        y += band(rng.normal(0, 1, n), 3000, 9000) * env_ad(t, at, 0.0008, 0.015) * 0.06
    y += sino(t, TF, hz("D7"), 0.35, 0.12, OURO) + sino(t, TF + 0.015, hz("A6"), 0.35, 0.08, OURO)
    y += faiscas(t, 10, TF, TF + 0.3, 3500, 7500, 0.035, 0.2)
    return sala(y, 0.45, 0.25)


# ---------------- 14) o baú tremendo ----------------
def bau_treme():
    D = 0.95
    t = t_axis(D)
    n = len(t)
    forca = np.clip(t / 0.45, 0, 1) ** 1.3 * janela(t, 0.0, 0.85, 0.01, 0.35)
    y = np.zeros(n)
    # a tampa sacudindo (batidas rápidas de metal)
    at = 0.02
    while at < 0.8:
        a = float(np.interp(at, t, forca)) * rng.uniform(0.5, 1.0)
        y += click(D, at, 0.001, 0.45 * a, 900, 8000)
        y += modes(D, at, [f * rng.uniform(0.97, 1.03) for f in [780, 1460, 2310, 3350]], [0.03, 0.022, 0.015, 0.01],
                   [0.11 * a, 0.085 * a, 0.055 * a, 0.035 * a])
        y += grave(t, at, 170, 115, 0.02, 0.15 * a)
        at += rng.uniform(0.028, 0.042)
    # o zumbido de energia junto com o tremor, o ronco e faíscas elétricas
    pb = 2 * np.pi * 98 * t
    y += band(sum(np.sin(k * pb) / k for k in range(1, 30)), 150, 3500) * forca * (0.6 + 0.4 * np.sin(2 * np.pi * 32 * t) ** 2) * 0.08
    y += band(rng.normal(0, 1, n), 40, 260) * forca * 0.1
    y += band(rng.normal(0, 1, n), 2500, 9000) * picote(n, 70, 0.25, 8) * forca * 0.06
    return sala(y, 0.25, 0.15)


# ---------------- 15) revelação da raridade (cada uma maior que a anterior) ----------------
def rar_comum():
    D = 0.8
    t = t_axis(D)
    y = dedilhado(t, 0.005, hz("D5"), 0.26, 0.5, 0.5)
    y += dedilhado(t, 0.013, hz("A4"), 0.22, 0.22, 0.5)
    y += sino(t, 0.005, hz("D6"), 0.2, 0.03)                     # um fio de brilho prateado
    y += band(rng.normal(0, 1, len(t)), 1500, 6000) * env_ad(t, 0.005, 0.001, 0.01) * 0.04
    return sala(y, 0.35, 0.18)

def rar_incomum():
    D = 1.0
    t = t_axis(D)
    y = np.zeros(len(t))
    for at, nm, dec, a in [(0.005, "D5", 0.36, 0.45), (0.03, "A5", 0.34, 0.36), (0.055, "D6", 0.3, 0.28)]:
        y += dedilhado(t, at, hz(nm), dec, a, 0.7)
    y += sino(t, 0.06, hz("A6"), 0.3, 0.05)
    y += faiscas(t, 5, 0.06, 0.4, 4000, 7000, 0.02, 0.3)
    return sala(y, 0.4, 0.2)

def rar_raro():
    D = 1.4
    t = t_axis(D)
    y = np.zeros(len(t))
    for i, nm in enumerate(["D6", "F#6", "A6"]):
        y += sino(t, 0.005 + 0.045 * i, hz(nm), 0.6, 0.12)
    y += dedilhado(t, 0.005, hz("D5"), 0.4, 0.25, 0.6)
    trem = 0.5 + 0.5 * np.sin(2 * np.pi * 9 * t) ** 2
    for nm in ("D7", "F#7"):
        for d in (-0.004, 0.004):
            y += np.sin(2 * np.pi * hz(nm) * (1 + d) * t + rng.uniform(0, 6.28)) * env_ad(t, 0.12, 0.08, 0.35) * trem * 0.018
    y += faiscas(t, 12, 0.1, 0.9, 3500, 8000, 0.03, 0.4)
    return sala(y, 0.5, 0.25)

def rar_epico():
    D = 2.0
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # tranco grave
    y += grave(t, 0.01, 95, 45, 0.25, 0.4)
    y += band(rng.normal(0, 1, n), 40, 600) * env_ad(t, 0.01, 0.003, 0.08) * 0.22
    # acorde cheio crescendo, o filtro abrindo
    fc = varre(t, 500, 4200, 0.02, 0.45, 0.8)
    pad = cama(t, [hz(x) for x in ["D3", "A3", "D4", "F#4", "A4", "D5"]], fc, pesos=[0.6, 0.8, 1, 1, 1, 0.9])
    env = np.clip((t - 0.01) / 0.22, 0, 1) ** 1.5 * np.exp(-np.clip(t - 0.6, 0, None) / 0.4)
    y += pad * env * 0.9
    # sinos no começo e faíscas
    for i, nm in enumerate(["D6", "A6", "D7"]):
        y += sino(t, 0.015 + 0.05 * i, hz(nm), 0.8, 0.09, OURO)
    y += faiscas(t, 16, 0.1, 1.2, 3500, 8000, 0.03, 0.5)
    return sala(y, 0.6, 0.28)

def rar_lendario():
    D = 2.5
    t = t_axis(D)
    n = len(t)
    T0 = 0.01
    y = np.zeros(n)
    # impacto
    y += grave(t, T0, 105, 38, 0.25, 0.4)
    y += band(rng.normal(0, 1, n), 35, 800) * env_ad(t, T0, 0.003, 0.1) * 0.22
    y += band(rng.normal(0, 1, n), 2500, 11000) * env_ad(t, T0, 0.001, 0.12) * 0.16
    # grande acorde dourado (metais): o brilho abre no ataque e vai amaciando
    fc = 700 + 4200 * env_ad(t, T0, 0.03, 0.4)
    ch = cama(t, [hz(x) for x in ["D3", "A3", "D4", "F#4", "A4", "D5", "F#5", "A5"]], fc, 3, 0.004,
              pesos=[0.6, 0.7, 0.9, 1, 1, 1, 0.9, 0.8])
    y += ch * env_ad(t, T0, 0.03, 0.75) * 1.3
    # cascata de sinos, cintilar sustentado e a cauda de faíscas douradas
    for i, nm in enumerate(["D6", "F#6", "A6", "D7", "F#7", "A7"]):
        y += sino(t, T0 + 0.03 + 0.04 * i, hz(nm), 1.0, 0.11 * (1 - 0.07 * i), OURO)
    trem = 0.5 + 0.5 * np.sin(2 * np.pi * 10 * t) ** 2
    for nm in ("D7", "A7"):
        for d in (-0.003, 0.003):
            y += np.sin(2 * np.pi * hz(nm) * (1 + d) * t + rng.uniform(0, 6.28)) * env_ad(t, 0.2, 0.15, 0.8) * trem * 0.018
    y += faiscas(t, 45, 0.1, 2.0, 3000, 8000, 0.05, 0.9)
    return sala(y, 0.8, 0.3)

def rar_mitico():
    D = 3.0
    t = t_axis(D)
    n = len(t)
    TH = 0.5                        # o golpe
    y = np.zeros(n)
    # 1) escuro: acorde sombrio (ré menor com si bemol) crescendo, ar sendo sugado e um ronco bem grave
    sw = np.clip(t / TH, 0, 1) ** 2.2 * janela(t, 0.0, TH, 0.01, 0.01)
    escuro = cama(t, [hz(x) for x in ["A2", "D3", "F3", "Bb3", "D4"]], varre(t, 250, 1800, 0.0, TH, 1.5), 3, 0.006,
                  pesos=[0.6, 0.8, 1, 1, 0.8])
    y += escuro * sw * 0.55
    y += vento(rng.normal(0, 1, n), varre(t, 400, 6000, 0.0, TH, 1.6), 0.3) * np.clip(t / TH, 0, 1) ** 3 \
        * janela(t, 0.0, TH, 0.01, 0.008) * 0.3
    y += np.sin(fase(varre(t, 36, 48, 0.0, TH))) * sw * 0.1
    # 2) o golpe: baque enorme, estalo e o metal grave tinindo
    y += grave(t, TH, 100, 34, 0.32, 0.5)
    y += grave(t, TH, 210, 70, 0.08, 0.3)
    y += band(rng.normal(0, 1, n), 40, 900) * env_ad(t, TH, 0.003, 0.12) * 0.3
    y += band(rng.normal(0, 1, n), 2500, 11000) * env_ad(t, TH, 0.001, 0.15) * 0.3
    y += modes(D, TH, [220, 553, 1013, 1597, 2290], [0.9, 0.6, 0.45, 0.3, 0.2], [0.1, 0.08, 0.06, 0.04, 0.024], 0.01)
    # 3) claro: coro "á" em ré maior com nona, crescendo, e o acorde de metais no golpe
    tt = np.clip(t - TH, 0, None)
    envc = (1 - np.exp(-tt / 0.12)) * np.exp(-np.clip(tt - 0.6, 0, None) / 0.65) * (t >= TH)
    y += coro(t, [hz(x) for x in ["D3", "A3", "D4", "F#4", "A4", "E5"]]) * envc * 2.6
    sopro = sum(band(rng.normal(0, 1, n), F * 0.85, F * 1.15) * g for F, _, g in AH)    # o ar das vozes
    y += sopro * envc * 0.03
    fc = 800 + 4500 * env_ad(t, TH, 0.03, 0.45)
    y += cama(t, [hz(x) for x in ["D3", "A3", "D4", "F#4", "A4", "D5"]], fc, 3, 0.004, pesos=[0.6, 0.8, 1, 1, 1, 0.9]) \
        * env_ad(t, TH, 0.025, 0.7) * 0.8
    # sinos, faíscas vermelhas (mais graves, brasas estalando) e douradas
    for i, nm in enumerate(["D6", "F#6", "A6", "D7", "E7", "F#7"]):
        y += sino(t, TH + 0.04 + 0.05 * i, hz(nm), 1.1, 0.13 * (1 - 0.06 * i), OURO)
    y += faiscas(t, 30, TH + 0.05, 2.6, 2000, 5000, 0.06, 1.0)
    y += faiscas(t, 40, TH + 0.05, 2.7, 4000, 8000, 0.06, 1.0)
    for _ in range(14):
        y += click(D, rng.uniform(TH + 0.1, 2.5), 0.0006, rng.uniform(0.04, 0.1), 1200, 6000)
    return sala(y, 0.9, 0.32)


# ---------------- 16) não foi desta vez ----------------
def nada():
    D = 1.05
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # duas notas macias descendo uma quarta (lá, mi): "fica para a próxima", sem tristeza nem deboche
    for at, nm, a in [(0.01, "A4", 0.5), (0.2, "E4", 0.55)]:
        f = hz(nm)
        i0 = int(round(at * SR))
        tt = np.maximum(t[i0:] - at, 0)
        env = (1 - np.exp(-tt / 0.012)) * np.exp(-tt / 0.28)
        y[i0:] += (np.sin(2 * np.pi * f * tt) + 0.35 * np.sin(4 * np.pi * f * tt) + 0.1 * np.sin(6 * np.pi * f * tt)
                   + 0.05 * np.sin(2 * np.pi * 3.9 * f * tt)) * env * a
    # a energia baixando: zumbido violeta descendo e sumindo, e um suspiro de ar
    ph = fase(varre(t, 220, 160, 0.05, 0.75, 0.8))
    y += (np.sin(ph) + 0.4 * np.sin(2 * ph)) * janela(t, 0.02, 0.85, 0.08, 0.5) * 0.05
    y += vento(rng.normal(0, 1, n), varre(t, 2500, 700, 0.05, 0.7), 0.4) * janela(t, 0.03, 0.75, 0.1, 0.4) * 0.05
    return sala(y, 0.4, 0.22)


# ---------------- 17) cartões recebidos ----------------
def cartoes_ganhos():
    D = 1.3
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # embaralhar: os cartões passando um por um (estalinhos de papel, cada vez mais espaçados)
    at, gap = 0.01, 0.026
    while at < 0.34:
        a = rng.uniform(0.45, 0.85) * (1 - 0.3 * at / 0.34)
        y += click(D, at, 0.001, a, 1500, 9000)
        y += band(rng.normal(0, 1, n), 1200, 7000) * env_ad(t, at, 0.001, 0.008) * a * 0.25
        y += modes(D, at, [1700 * rng.uniform(0.95, 1.05), 2650 * rng.uniform(0.95, 1.05)], [0.008, 0.006], [0.08 * a, 0.05 * a])
        at += gap * rng.uniform(0.85, 1.15)
        gap *= 1.06
    y += faiscas(t, 12, 0.03, 0.5, 3500, 8000, 0.03, 0.4)
    # o sino de "recebido"
    for at, nm, dec, a in [(0.36, "D6", 0.45, 0.12), (0.40, "A6", 0.42, 0.1), (0.46, "D7", 0.38, 0.08)]:
        y += sino(t, at, hz(nm), dec, a, OURO)
    return sala(y, 0.4, 0.22)


# ---------------- 18) o botão TRANSFORMAR ----------------
def transformar_botao():
    D = 0.42
    t = t_axis(D)
    n = len(t)
    T0 = 0.006
    y = np.zeros(n)
    # o aperto: estalo firme com corpo (o "tum" fica no médio-grave, que o celular toca)
    y += click(D, T0, 0.0015, 0.7, 1100, 10000)
    y += modes(D, T0, [2350, 3720, 5180], [0.018, 0.012, 0.008], [0.14, 0.09, 0.045], 0.02)
    y += modes(D, T0, [640, 1150, 1720], [0.035, 0.025, 0.018], [0.25, 0.18, 0.1], 0.02)
    y += grave(t, T0, 240, 140, 0.05, 0.25)
    y += grave(t, T0, 380, 190, 0.025, 0.35)
    y += band(rng.normal(0, 1, n), 200, 1500) * env_ad(t, T0, 0.001, 0.012) * 0.4
    # a energia: "vum" curto subindo
    ph = fase(varre(t, 140, 290, T0, T0 + 0.12))
    y += band(tom_harm(ph, [1, 0.6, 0.45, 0.35, 0.25]), 180, 3500) * env_ad(t, T0, 0.004, 0.08) * 0.26
    # a trava de metal encaixando e um brilho violeta curtinho
    y += click(D, T0 + 0.032, 0.0009, 0.5, 2000, 11000)
    y += modes(D, T0 + 0.032, [2900, 4350], [0.02, 0.014], [0.08, 0.05])
    y += sino(t, T0 + 0.01, hz("A6"), 0.16, 0.07) + sino(t, T0 + 0.02, hz("D7"), 0.14, 0.05)
    return sala(y, 0.2, 0.14)


# nome, função, alvo de volume ("ouvido", dB), laço, corte de grave (Hz), apagar o fim (s; None = automático),
# limitador (dB tirados da ponta do pico; 0 = sem)
SONS = [
    ("dzr_cartas_entram", cartas_entram, -18.0, False, 60, None, 0),
    ("dzr_flutuar", flutuar, -28.0, True, 60, None, 0),
    ("dzr_energia_liga", energia_liga, -17.0, False, 40, None, 0),
    ("dzr_carga", carga, -16.5, False, 35, 0.1, 0),          # termina no topo: a fusão entra em seguida
    ("dzr_fusao", fusao, -14.5, False, 30, None, 0),
    ("dzr_cartao_novo", cartao_novo, -16.0, False, 60, None, 0),
    ("dzr_carta_vira", carta_vira, -18.0, False, 80, None, 0),
    ("dzr_nucleo_gira", nucleo_gira, -18.0, False, 35, None, 0),
    ("dzr_holograma", holograma, -18.0, False, 80, None, 0),
    ("dzr_capsula_travas", capsula_travas, -16.5, False, 35, None, -2.5),
    ("dzr_capsula_abre", capsula_abre, -17.0, False, 40, None, 0),
    ("dzr_plataforma", plataforma, -17.0, False, 30, None, -2.5),
    ("dzr_bau_energia", bau_energia, -17.0, False, 60, None, 0),
    ("dzr_bau_treme", bau_treme, -17.5, False, 35, None, 0),
    ("dzr_rar_comum", rar_comum, -19.0, False, 80, None, 0),
    ("dzr_rar_incomum", rar_incomum, -18.0, False, 80, None, 0),
    ("dzr_rar_raro", rar_raro, -17.0, False, 80, None, 0),
    ("dzr_rar_epico", rar_epico, -16.5, False, 35, None, 0),
    ("dzr_rar_lendario", rar_lendario, -15.0, False, 30, None, -2.5),
    ("dzr_rar_mitico", rar_mitico, -14.0, False, 28, None, -2.5),
    ("dzr_nada", nada, -19.5, False, 60, None, 0),
    ("dzr_cartoes_ganhos", cartoes_ganhos, -17.0, False, 80, None, 0),
    ("dzr_transformar_botao", transformar_botao, -17.5, False, 40, None, -6.5),
]
SEMENTE = 4100
RMS_LACO = -26.0     # dB: o laço toca sem parar, fica bem mais baixo que os outros


# ---------------- medidas ----------------
def ouvido(x):
    """volume como se ouve no alto-falante do celular (a mesma medida de gen_sons_botoes.py): tira abaixo de
    400 Hz, curva A do ouvido e pega o trecho de 50 ms mais forte (dB)"""
    n = len(x) + SR
    X = np.fft.rfft(x, n)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1e-3)
    f2 = f * f
    A = (12194 ** 2 * f2 ** 2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2))
    A /= A[np.argmin(np.abs(f - 1000))]
    hp = (f / 400) ** 2 / np.sqrt(1 + (f / 400) ** 4)
    y = np.fft.irfft(X * A * hp, n)[:len(x)]
    w = int(0.05 * SR)
    c = np.cumsum(np.concatenate([[0], y * y]))
    return 10 * np.log10(np.max((c[w:] - c[:-w]) / w) + 1e-12) if len(y) > w else 10 * np.log10(np.mean(y * y))

def rms(x):
    return float(np.sqrt(np.mean(x * x)))

def max50(x):
    """RMS dos 50 ms mais fortes (sem ponderação)"""
    w = int(0.05 * SR)
    c = np.cumsum(np.concatenate([[0], x * x]))
    return float(np.sqrt(np.max((c[w:] - c[:-w]) / w))) if len(x) > w else rms(x)

def db(v):
    return 20 * np.log10(max(v, 1e-12))


# ---------------- acabamento, gravar e conferir ----------------
def acabamento(y, lo, laco, fade=None):
    """corta o grave que não serve e o agudo áspero, amacia o 3 kHz, tira o nível contínuo. Nos sons de uma vez só:
    corta o silêncio do fim, abre o começo em 1 ms e apaga o fim (sem final seco): se o som ainda está soando no
    fim (último 0,1 s a menos de 30 dB abaixo do trecho mais forte), apaga devagar (até 0,35 s).
    Devolve o som e quanto o fim estava abaixo do trecho mais forte antes de apagar (dB)."""
    y = filtro(y, lo, 13000, 2, laco, -1.5, 3000)
    y = y - np.mean(y)
    if laco:
        return y, 0.0
    a = np.abs(y)
    on = np.where(a > np.max(a) * 10 ** (-70 / 20))[0]
    if len(on):
        y = y[:min(len(y), on[-1] + int(0.01 * SR))]
    m = int(0.001 * SR)
    y[:m] *= np.linspace(0, 1, m)
    fim_db = 10 * np.log10(np.mean(y[-int(0.1 * SR):] ** 2) / (max50(y) ** 2 + 1e-20) + 1e-20)
    if fade is None:
        fade = min(0.3 * len(y) / SR, 0.35) if fim_db > -30 else min(len(y) / SR / 4, 0.08)
    f = max(2, int(fade * SR))
    y[-f:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, f))
    return y, fim_db

def limita(y, lim_db, olhar=0.002, solta=0.04):
    """limitador com antecipação (como o de gen_sons_botoes.py): tira só a ponta dos picos (lim_db abaixo do pico),
    para o som ficar mais cheio no mesmo pico. O ganho desce numa rampa que termina no pico (sem degrau) e volta
    devagar (solta)."""
    if not lim_db:
        return y
    T = np.max(np.abs(y)) * 10 ** (lim_db / 20)
    g = np.minimum(1.0, T / np.maximum(np.abs(y), 1e-12))
    L = max(1, int(olhar * SR))
    um = np.ones(L)
    gm = np.min(np.lib.stride_tricks.sliding_window_view(np.concatenate([um, g, um]), 2 * L + 1), axis=1)
    gs = np.convolve(np.concatenate([um, gm, um]), np.ones(2 * L + 1) / (2 * L + 1), "valid")   # nunca acima de g
    out = np.empty_like(gs)
    a = np.exp(-1 / (solta * SR))
    v = 1.0
    for i, gi in enumerate(gs.tolist()):
        v = gi if gi < v else a * v + (1 - a) * gi
        out[i] = v
    return y * out

def ganho(y, alvo, laco):
    """o maior ganho que respeita tudo: volume alvo, pico, RMS e os 50 ms mais fortes; devolve também o que limitou"""
    op = [(10 ** ((alvo - ouvido(y)) / 20), "volume"),
          (PICO / (np.max(np.abs(y)) + 1e-12), "pico"),
          (10 ** ((RMS_LACO if laco else RMS_MAX) / 20) / (rms(y) + 1e-12), "rms"),
          (10 ** (M50_MAX / 20) / (max50(y) + 1e-12), "50ms")]
    return min(op)

def grava_ogg(caminho, y):
    pcm = np.round(np.clip(y, -1, 1) * 32767).astype(np.int16)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    try:
        with wave.open(tmp, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-map_metadata", "-1", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", QUALIDADE, caminho], check=True)
    finally:
        os.remove(tmp)

def le_ogg(caminho):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", caminho, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype=np.float32).astype(float)

def save(nome, y, alvo, saida, laco=False, lo=40, fade=None, lim=0.0):
    y, fim_db = acabamento(y, lo, laco, fade)
    y = limita(y, lim)
    g, limite = ganho(y, alvo, laco)
    y = y * g
    caminho = os.path.join(saida, nome + ".ogg")
    for _ in range(4):
        grava_ogg(caminho, y)
        d = le_ogg(caminho)
        pk = np.max(np.abs(d))
        if pk <= PICO_MAX:
            break
        y = y * (PICO / pk)                      # o Vorbis passou do pico: abaixa e grava de novo
        limite = "pico"
    return caminho, d, limite, len(y), fim_db

def confere_laco(d):
    """a emenda do laço (o fim volta para o começo), comparada com o resto do próprio som:
    salto = passo na emenda (y[0] - y[-1]); curva = 2ª diferença na emenda; incl = inclinação dos dois lados;
    chiado = energia acima de 5 kHz em volta da emenda contra a maior do resto (um estalo é um chiado curto)"""
    n = len(d)
    d1 = np.abs(np.diff(d))
    d2 = np.abs(np.diff(d, 2))
    salto = abs(d[0] - d[-1])
    curva = max(abs(d[1] - 2 * d[0] + d[-1]), abs(d[0] - 2 * d[-1] + d[-2]))
    r = np.roll(d, n // 2)                        # a emenda vai para o meio
    hf = filtro(r, 5000, None, 4, laco=True)
    w = int(0.004 * SR)
    e = np.convolve(hf ** 2, np.ones(w) / w, "same")
    meio = np.max(e[n // 2 - w:n // 2 + w])
    resto = np.max(np.concatenate([e[:n // 2 - 4 * w], e[n // 2 + 4 * w:]]))
    out = {"salto": salto, "salto_pct": 100.0 * np.mean(d1 < salto), "passo_max": float(np.max(d1)),
           "curva": curva, "curva_pct": 100.0 * np.mean(d2 < curva),
           "incl_fim": d[-1] - d[-2], "incl_ini": d[1] - d[0], "chiado_emenda": meio / (resto + 1e-20)}
    out["ok"] = out["salto_pct"] < 99.9 and out["curva_pct"] < 99.9 and out["chiado_emenda"] < 1.0
    return out

def main():
    ap = argparse.ArgumentParser(description="gera os sons da área DZ ROYALE (assets/sfx/dzr)")
    ap.add_argument("nomes", nargs="*", help="só estes sons (com ou sem o dzr_); sem nada, todos")
    ap.add_argument("--saida", default=OUT, help="pasta dos .ogg (padrão: assets/sfx/dzr)")
    a = ap.parse_args()
    nomes = {x if x.startswith("dzr_") else "dzr_" + x for x in a.nomes}
    desconhecidos = nomes - {s[0] for s in SONS}
    if desconhecidos:
        sys.exit("não conheço: " + ", ".join(sorted(desconhecidos)))
    os.makedirs(a.saida, exist_ok=True)
    print("%-22s %5s %6s %7s %7s %7s %6s %6s %6s  %s" % ("som", "s", "pico", "RMS dB", "50ms dB", "ouvido", "alvo",
                                                        "fim dB", "KB", "limitou"))
    lacos = []
    for i, (nome, fn, alvo, laco, lo, fade, lim) in enumerate(SONS):
        if nomes and nome not in nomes:
            continue
        semente(SEMENTE + i)
        caminho, d, limite, n_in, fim_db = save(nome, fn(), alvo, a.saida, laco, lo, fade, lim)
        print("%-22s %5.2f %6.3f %7.1f %7.1f %7.1f %6.1f %6s %6.1f  %s" % (
            nome, len(d) / SR, np.max(np.abs(d)), db(rms(d)), db(max50(d)), ouvido(d), alvo,
            "laço" if laco else "%.0f" % fim_db, os.path.getsize(caminho) / 1024.0, limite))
        if laco:
            lacos.append((nome, d, n_in))
    for nome, d, n_in in lacos:
        c = confere_laco(d)
        print("laço %s: %d amostras (entrou %d) | salto na emenda %.5f (%.1f%% dos passos são menores; maior passo %.5f)"
              " | 2ª diferença %.5f (%.1f%%) | inclinação fim %.5f / começo %.5f | chiado na emenda %.2f x o maior do resto"
              " -> %s" % (nome, len(d), n_in, c["salto"], c["salto_pct"], c["passo_max"], c["curva"], c["curva_pct"],
                          c["incl_fim"], c["incl_ini"], c["chiado_emenda"],
                          "emenda limpa" if c["ok"] and len(d) == n_in else "CONFERIR"))

if __name__ == "__main__":
    main()
