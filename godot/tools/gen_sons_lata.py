"""Sons da lata do energético, feitos do zero (síntese em código, nada gravado nem baixado).
  lata_abrir   estalo do lacre + chiado do gás + bolhinhas estourando
  lata_gole    gole (glup) baixinho
  lata_chao    lata de alumínio vazia batendo no chão (toque oco e metálico)
  lata_amassar lata esmagada (pneu passando por cima)
uso: python3 tools/gen_sons_lata.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np, subprocess, os, wave, tempfile

SR = 44100
rng = np.random.default_rng(7)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx", "armas")

def t_axis(dur):
    return np.arange(int(dur * SR)) / SR

def band(x, lo, hi):
    """filtro passa-faixa pela FFT (bordas suaves)"""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = np.clip((f - lo * 0.8) / (lo * 0.2 + 1e-9), 0, 1) * np.clip((hi * 1.2 - f) / (hi * 0.2), 0, 1)
    return np.fft.irfft(X * g, len(x))

def modes(dur, at, freqs, decays, amps, jitter=0.0):
    """ressonâncias amortecidas (o metal vibrando) a partir do instante "at" """
    t = t_axis(dur)
    y = np.zeros_like(t)
    m = t >= at
    tt = t[m] - at
    for f, d, a in zip(freqs, decays, amps):
        f2 = f * (1 + rng.uniform(-jitter, jitter))
        y[m] += a * np.sin(2 * np.pi * f2 * tt + rng.uniform(0, 6.28)) * np.exp(-tt / d)
    return y

def click(dur, at, width, amp, lo=1500, hi=12000):
    t = t_axis(dur)
    y = np.zeros_like(t)
    i = int(at * SR)
    n = max(4, int(width * SR))
    if i + n < len(y):
        y[i:i + n] = rng.normal(0, 1, n) * np.exp(-np.arange(n) / (n * 0.3)) * amp
    return band(y, lo, hi) if hi > lo else y

def save(name, y, peak=0.9):
    y = y - np.mean(y)
    fade = min(len(y), int(0.01 * SR))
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

# ---------------- abrir a lata ----------------
def lata_abrir():
    D = 1.5
    t = t_axis(D)
    y = np.zeros_like(t)
    # dedo encaixando no anel do lacre (tique bem leve)
    y += click(D, 0.0, 0.0012, 0.12, 2500, 9000)
    y += modes(D, 0.0, [3100, 5200], [0.006, 0.004], [0.05, 0.03])
    # o lacre rompe: estalo seco + o alumínio tinindo um instante
    at = 0.06
    y += click(D, at, 0.0018, 1.0, 900, 14000)
    y += modes(D, at, [1720, 2950, 4380, 6150, 8300], [0.022, 0.016, 0.011, 0.008, 0.005], [0.35, 0.3, 0.22, 0.15, 0.1], 0.02)
    # o gás saindo: chiado forte que cai rápido
    g = rng.normal(0, 1, len(t))
    env = np.where(t < at, 0, (1 - np.exp(-(t - at) / 0.004)) * np.exp(-(t - at) / 0.085))
    y += band(g, 2200, 11000) * env * 0.55
    # chiado mais fraco que continua (o espumante subindo)
    env2 = np.where(t < at, 0, (1 - np.exp(-(t - at) / 0.03)) * np.exp(-(t - at) / 0.55))
    y += band(rng.normal(0, 1, len(t)), 4000, 12000) * env2 * 0.09
    # bolhinhas estourando: estalinhos aleatórios cada vez mais raros
    n = 0
    tt = at + 0.03
    while tt < D - 0.02:
        rate = 260 * np.exp(-(tt - at) / 0.45) + 12
        tt += rng.exponential(1 / rate)
        if tt >= D - 0.02:
            break
        i = int(tt * SR)
        k = rng.integers(8, 22)
        a = rng.uniform(0.02, 0.1) * np.exp(-(tt - at) / 0.8)
        f = rng.uniform(5000, 11000)
        blip = np.sin(2 * np.pi * f * np.arange(k) / SR) * np.exp(-np.arange(k) / (k * 0.25)) * a
        y[i:i + k] += blip[: len(y) - i]
        n += 1
    # o anel do lacre voltando (tique de metal)
    y += click(D, 0.2, 0.001, 0.18, 2500, 12000)
    y += modes(D, 0.2, [3600, 5900], [0.007, 0.005], [0.07, 0.04])
    save("lata_abrir", y, 0.85)

# ---------------- gole ----------------
def lata_gole():
    D = 0.5
    t = t_axis(D)
    y = np.zeros_like(t)
    # a garganta descendo (tum grave e curto)
    at = 0.03
    tt = np.clip(t - at, 0, None)
    f = 135 - 40 * np.clip(tt / 0.08, 0, 1)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y += np.sin(ph) * np.where(t < at, 0, (1 - np.exp(-tt / 0.008)) * np.exp(-tt / 0.07)) * 0.9
    # o líquido: bolha que sobe o tom (glup)
    at2 = 0.075
    tt2 = np.clip(t - at2, 0, None)
    f2 = 360 + 260 * np.clip(tt2 / 0.06, 0, 1)
    ph2 = 2 * np.pi * np.cumsum(f2) / SR
    y += np.sin(ph2) * np.where(t < at2, 0, (1 - np.exp(-tt2 / 0.004)) * np.exp(-tt2 / 0.045)) * 0.45
    # boca/líquido (ruído abafado)
    env = np.where(t < 0.01, 0, np.exp(-np.abs(t - 0.09) / 0.06))
    y += band(rng.normal(0, 1, len(t)), 300, 1800) * env * 0.12
    save("lata_gole", y, 0.8)

# ---------------- lata vazia no chão ----------------
def lata_chao():
    D = 0.6
    t = t_axis(D)
    y = np.zeros_like(t)
    y += click(D, 0.0, 0.0015, 0.9, 700, 13000)
    # paredes finas de alumínio (tim) + o ar de dentro (tom oco)
    y += modes(D, 0.0, [1180, 1930, 2870, 3980, 5450, 7600], [0.05, 0.04, 0.03, 0.022, 0.015, 0.009],
               [0.5, 0.35, 0.3, 0.22, 0.15, 0.08], 0.03)
    y += modes(D, 0.0, [420, 610], [0.035, 0.025], [0.35, 0.15])
    # quique pequeno logo depois
    y += click(D, 0.13, 0.001, 0.3, 900, 12000)
    y += modes(D, 0.13, [1200, 2900, 5400], [0.03, 0.02, 0.01], [0.16, 0.1, 0.05], 0.03)
    y += modes(D, 0.2, [1190, 2880], [0.02, 0.012], [0.07, 0.04], 0.03)
    save("lata_chao", y, 0.8)

# ---------------- lata esmagada ----------------
def lata_amassar():
    D = 0.55
    t = t_axis(D)
    y = np.zeros_like(t)
    tt = 0.0
    while tt < 0.28:
        tt += rng.exponential(0.012)
        a = rng.uniform(0.25, 1.0) * (1.0 - tt / 0.34)
        y += click(D, tt, rng.uniform(0.0006, 0.002), a, 600, 12000)
        if rng.random() < 0.35:
            y += modes(D, tt, [rng.uniform(900, 1600), rng.uniform(2400, 3600), rng.uniform(4500, 6500)],
                       [0.012, 0.009, 0.006], [0.25 * a, 0.18 * a, 0.1 * a])
    env = np.where(t < 0.3, 1 - t / 0.3, 0) ** 1.5
    y += band(rng.normal(0, 1, len(t)), 300, 3000) * env * 0.25
    save("lata_amassar", y, 0.8)

if __name__ == "__main__":
    lata_abrir(); lata_gole(); lata_chao(); lata_amassar()
