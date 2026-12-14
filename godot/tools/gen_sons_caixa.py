"""Sons da caixa que abre (caixa_tela.gd), feitos do zero (síntese em código, nada gravado nem baixado).
  caixa_cai     a caixa de metal caindo no chão: baque grave, a chapa e as cantoneiras batendo, a tampa quicando
  caixa_bate    a tampa pulando por dentro (alguma coisa lá dentro quer sair): pancada oca e a tampa chacoalhando
  caixa_trava   as duas travas da frente abrindo (dois estalos de metal) e a tampa soltando
  caixa_abre    a tampa subindo na dobradiça: rangido da dobradiça, o ar e a tampa parando lá atrás
  caixa_brilho  a luz saindo de dentro: estouro grave, brilho subindo e o acorde cintilante que fica no ar
uso: python3 tools/gen_sons_caixa.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import os, sys, subprocess, tempfile, wave
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gen_sons_remedio as R
from gen_sons_remedio import SR, t_axis, band, modes, click, env_ad

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "ui")
rng = np.random.default_rng(71)
R.rng = rng

def save(name, y, peak=0.9):
    y = y - np.mean(y)
    fade = min(len(y), int(0.02 * SR))
    y[-fade:] *= np.linspace(1, 0, fade)
    y = y / (np.max(np.abs(y)) + 1e-9) * peak
    pcm = (y * 32767).astype(np.int16)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    out = os.path.abspath(os.path.join(OUT, name + ".ogg"))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", out], check=True)
    os.remove(tmp)
    print(name, round(len(y) / SR, 2), "s ->", out)

def sala(y, tam=0.22, mix=0.18):
    """um pouco de sala (eco curto e abafado) para não soar seco"""
    n = int(tam * SR)
    ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / (n * 0.22))
    ir = band(ir, 120, 5000)
    ir[0] = 0
    w = np.convolve(y, ir)[: len(y)]
    w = w / (np.max(np.abs(w)) + 1e-9) * np.max(np.abs(y))
    return y + w * mix

def grave(D, at, f0, f1, tau, a):
    """baque grave: senoide que cai de tom"""
    t = t_axis(D)
    y = np.zeros_like(t)
    m = t >= at
    tt = t[m] - at
    f = f1 + (f0 - f1) * np.exp(-tt / 0.06)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y[m] = a * np.sin(ph) * (1 - np.exp(-tt / 0.0015)) * np.exp(-tt / tau)
    return y

CHAPA = [523, 1178, 1834, 2711, 3620]

def chapa(D, at, a, base=1.0, tau=0.16):
    """a chapa de metal da caixa ressoando (inarmônico, como caixa de ferramentas)"""
    fr = [f * base * rng.uniform(0.985, 1.015) for f in CHAPA]
    return modes(D, at, fr, [tau, tau * 0.8, tau * 0.6, tau * 0.45, tau * 0.3],
                 [a * 0.5, a * 0.35, a * 0.25, a * 0.16, a * 0.1])

# ---------------- caindo no chão ----------------
def caixa_cai():
    D = 1.1
    t = t_axis(D)
    n = len(t)
    y = grave(D, 0.0, 95, 48, 0.16, 1.0)
    y += grave(D, 0.0, 190, 110, 0.05, 0.35)
    y += band(rng.normal(0, 1, n), 60, 1400) * env_ad(t, 0.0, 0.002, 0.05) * 0.9
    y += click(D, 0.0, 0.002, 0.6, 900, 9000)
    y += chapa(D, 0.004, 0.35, 1.0, 0.18)
    # as cantoneiras e as travas batendo
    for at, a in [(0.012, 0.25), (0.03, 0.14)]:
        y += click(D, at, 0.001, a, 2500, 12000)
        y += modes(D, at, [2900, 4300, 6100], [0.02, 0.015, 0.01], [a * 0.3, a * 0.2, a * 0.1], 0.02)
    # a tampa quica e fecha de novo (estalo menor)
    y += grave(D, 0.15, 150, 90, 0.04, 0.35)
    y += chapa(D, 0.15, 0.16, 1.12, 0.08)
    y += click(D, 0.15, 0.0012, 0.25, 1500, 9000)
    y += grave(D, 0.24, 140, 90, 0.03, 0.15)
    y += click(D, 0.24, 0.001, 0.1, 1500, 9000)
    save("caixa_cai", sala(y, 0.3, 0.2), 0.92)

# ---------------- a tampa pulando ----------------
def caixa_bate():
    D = 0.45
    t = t_axis(D)
    n = len(t)
    y = grave(D, 0.0, 170, 105, 0.045, 0.8)
    y += modes(D, 0.0, [205, 430, 790, 1340], [0.05, 0.035, 0.025, 0.015], [0.4, 0.3, 0.2, 0.1], 0.03)
    y += click(D, 0.0, 0.0015, 0.5, 800, 8000)
    y += band(rng.normal(0, 1, n), 150, 2200) * env_ad(t, 0.0, 0.001, 0.02) * 0.4
    # a tampa assentando: dois toquinhos
    for at, a in [(0.045, 0.35), (0.075, 0.18)]:
        y += click(D, at, 0.001, a, 1200, 9000)
        y += chapa(D, at, a * 0.4, 1.2, 0.05)
    save("caixa_bate", sala(y, 0.2, 0.15), 0.85)

# ---------------- as travas abrindo ----------------
def caixa_trava():
    D = 0.55
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    for at, b, a in [(0.0, 1.0, 1.0), (0.1, 1.07, 0.85)]:
        y += click(D, at, 0.0012, a * 0.9, 2000, 14000)
        y += modes(D, at, [2800 * b, 4150 * b, 5650 * b, 7300 * b], [0.03, 0.022, 0.015, 0.01],
                   [a * 0.4, a * 0.28, a * 0.18, a * 0.1], 0.01)
        # a mola da trava
        y += modes(D, at + 0.004, [1150 * b, 1720 * b], [0.06, 0.04], [a * 0.12, a * 0.08])
    # a tampa solta (um "tum" abafado)
    y += grave(D, 0.17, 120, 80, 0.05, 0.5)
    y += band(rng.normal(0, 1, n), 200, 3000) * env_ad(t, 0.17, 0.002, 0.03) * 0.2
    save("caixa_trava", sala(y, 0.2, 0.15), 0.85)

# ---------------- a tampa abrindo na dobradiça ----------------
def caixa_abre():
    D = 1.25
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # rangido: atrito "gruda e solta" com o tom subindo, passando pelas ressonâncias da chapa
    tt = 0.02
    while tt < 0.5:
        k = (tt - 0.02) / 0.48
        per = 1.0 / (150 + 260 * k + rng.uniform(-12, 12))
        a = 0.5 * np.sin(np.pi * min(1.0, k * 1.15)) + 0.12
        i = int(tt * SR)
        L = int(0.006 * SR)
        if i + L < n:
            y[i:i + L] += rng.normal(0, 1, L) * np.exp(-np.arange(L) / (L * 0.25)) * a
        tt += per
    y = band(y, 500, 4200) * 1.4
    y += modes(D, 0.02, [880, 1620, 2450], [0.5, 0.4, 0.3], [0.03, 0.02, 0.015])
    # o ar com a tampa subindo (ruído que sobe e passa)
    sw = np.zeros(n)
    no = rng.normal(0, 1, n)
    for lo, hi, w in [(250, 700, 0.5), (600, 1500, 0.7), (1300, 3200, 0.5), (2800, 6000, 0.25)]:
        sw += band(no, lo, hi) * w * np.exp(-((t - (0.18 + lo / 9000.0)) / 0.16) ** 2)
    y += sw * 0.6
    # a tampa para lá atrás (bate no batente da dobradiça)
    y += grave(D, 0.52, 135, 85, 0.06, 0.55)
    y += chapa(D, 0.52, 0.22, 1.05, 0.12)
    y += click(D, 0.52, 0.0012, 0.3, 1200, 9000)
    y += grave(D, 0.68, 120, 85, 0.04, 0.15)
    save("caixa_abre", sala(y, 0.3, 0.2), 0.85)

# ---------------- a luz saindo ----------------
def caixa_brilho():
    D = 2.6
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    # estouro grave
    y += grave(D, 0.0, 120, 42, 0.35, 0.9)
    y += band(rng.normal(0, 1, n), 40, 900) * env_ad(t, 0.0, 0.004, 0.12) * 0.5
    # brilho subindo (ruído com faixa que sobe)
    no = rng.normal(0, 1, n)
    for k in range(10):
        c = 900 * (1.32 ** k)
        at = 0.015 * k
        y += band(no, c * 0.8, c * 1.25) * np.exp(-((t - at - 0.06) / 0.06) ** 2) * 0.18
    # acorde cintilante (sinos): dó maior com nona, várias oitavas, ataque suave e cauda longa
    notas = [523.25, 659.25, 783.99, 1046.5, 1174.66, 1318.5, 1567.98]
    for i, f in enumerate(notas):
        at = 0.02 + 0.045 * i
        for h, ah, dh in [(1.0, 1.0, 1.0), (2.76, 0.35, 0.45), (5.4, 0.15, 0.25)]:
            for det in (-0.004, 0.004):
                fr = f * h * (1 + det)
                tt = np.clip(t - at, 0, None)
                env = np.where(t < at, 0, (1 - np.exp(-tt / 0.012)) * np.exp(-tt / (1.1 * dh)))
                y += np.sin(2 * np.pi * fr * tt + rng.uniform(0, 6.28)) * env * ah * 0.07 * (1.0 - i * 0.06)
    # faíscas: tiques agudos espalhados
    for _ in range(26):
        at = rng.uniform(0.05, 1.4)
        f = rng.uniform(3000, 7000)
        y += modes(D, at, [f, f * 1.5], [0.04, 0.025], [0.05 * (1.5 - at), 0.03 * (1.5 - at)])
    save("caixa_brilho", sala(y, 0.6, 0.3), 0.9)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    caixa_cai()
    caixa_bate()
    caixa_trava()
    caixa_abre()
    caixa_brilho()
