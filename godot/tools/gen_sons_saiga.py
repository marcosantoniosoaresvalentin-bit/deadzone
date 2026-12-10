"""Sons da troca de pente da Saiga (escopeta de pente), feitos do zero em código.
  saiga_solta       dedo na alavanca da trava, o pente soltando e saindo do poço (0,36 s; solta em 0,10 s)
  saiga_bolsa       mão na bolsa da cintura: pano, um pente batendo no outro e o novo saindo (0,5 s)
  saiga_encaixa     bico do pente entrando no poço, pente basculando e o estalo da trava (0,45 s; estalo em 0,24 s)
  saiga_manivela    manivela puxada até o fim (o ferrolho bate atrás em 0,18 s) e solta: o ferrolho volta batendo
                    em 0,215 s
  saiga_pente_chao  pente vazio de polímero batendo no chão e quicando (0,4 s)
uso: python3 tools/gen_sons_saiga.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np, subprocess, os, wave, tempfile

SR = 44100
rng = np.random.default_rng(47)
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
    """ressonâncias amortecidas (metal ou plástico vibrando) a partir do instante "at" """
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

def thump(dur, at, f0, decay, amp):
    """batida grave e curta (peça parando de vez): seno que cai de tom"""
    t = t_axis(dur)
    y = np.zeros_like(t)
    m = t >= at
    tt = t[m] - at
    f = f0 * (1.0 + 0.6 * np.exp(-tt / 0.006))
    ph = 2 * np.pi * np.cumsum(f) / SR
    y[m] = np.sin(ph) * np.exp(-tt / decay) * amp
    return y

def slide(dur, a, b, lo, hi, amp, grit=0.0):
    """atrito escorregando de a até b (s): chiado com envelope suave e aspereza"""
    t = t_axis(dur)
    n = rng.normal(0, 1, len(t))
    if grit > 0:
        g = np.abs(band(rng.normal(0, 1, len(t)), 30, 160))
        n *= 1.0 + grit * (g / (np.max(g) + 1e-9) * 3.0 - 1.0)
    u = np.clip((t - a) / (b - a), 0, 1)
    env = np.sin(np.pi * u) ** 1.5 * ((t >= a) & (t <= b))
    return band(n, lo, hi) * env * amp

def pano(D, a, b, amp):
    """mão mexendo na bolsa: pano roçando (chiado grave e irregular)"""
    t = t_axis(D)
    n = band(rng.normal(0, 1, len(t)), 250, 2600)
    g = np.abs(band(rng.normal(0, 1, len(t)), 4, 18))
    g = g / (np.max(g) + 1e-9)
    u = np.clip((t - a) / (b - a), 0, 1)
    env = np.sin(np.pi * u) ** 1.2 * ((t >= a) & (t <= b))
    return n * env * (0.4 + 0.6 * g) * amp

def chocalho(D, a, b, n, amp):
    """cartuchos (ou a mola do pente) batendo dentro do pente: tiques curtos e agudos espalhados entre a e b"""
    y = np.zeros(len(t_axis(D)))
    for k in range(n):
        at = rng.uniform(a, b)
        s = amp * rng.uniform(0.5, 1.0)
        y += click(D, at, 0.0012, s, 1800, 9000)
        y += modes(D, at, [2600 + rng.uniform(-300, 300), 4300], [0.008, 0.005], [s * 0.3, s * 0.15])
    return y

def bate_plastico(D, at, amp, pitch=1.0):
    """polímero batendo em alguma coisa: oco e seco"""
    y = click(D, at, 0.002, amp, 500, 6000)
    y += thump(D, at, 280 * pitch, 0.016, amp * 0.6)
    y += modes(D, at, [720 * pitch, 1530 * pitch, 2650 * pitch], [0.018, 0.011, 0.007], [amp * 0.28, amp * 0.16, amp * 0.08], 0.03)
    return y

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

# ---------------- soltar o pente ----------------
def saiga_solta():
    D = 0.36
    y = np.zeros(len(t_axis(D)))
    # dedo empurrando a alavanca da trava (aço com mola)
    y += click(D, 0.0, 0.0015, 0.35, 1800, 11000)
    y += modes(D, 0.0, [3100, 5200], [0.008, 0.005], [0.12, 0.07], 0.03)
    y += click(D, 0.03, 0.0012, 0.18, 2500, 11000)
    # o dente de trás do pente sai da trava: estalo seco de polímero no aço
    at = 0.10
    y += click(D, at, 0.0025, 0.75, 700, 9000)
    y += thump(D, at, 240, 0.02, 0.45)
    y += modes(D, at, [880, 1800, 3300], [0.02, 0.012, 0.007], [0.2, 0.14, 0.07], 0.02)
    # pente escorregando para fora do poço (polímero raspando no aço) e os cartuchos mexendo dentro
    y += slide(D, 0.11, 0.30, 900, 5200, 0.16, grit=0.6)
    y += chocalho(D, 0.12, 0.28, 4, 0.12)
    save("saiga_solta", y, 0.8)

# ---------------- bolsa da cintura ----------------
def saiga_bolsa():
    D = 0.5
    y = np.zeros(len(t_axis(D)))
    y += pano(D, 0.0, 0.46, 0.12)
    # um pente bate no outro dentro da bolsa (polímero com polímero, abafado pelo pano)
    y += bate_plastico(D, 0.11, 0.35)
    y += chocalho(D, 0.12, 0.2, 3, 0.08)
    # o novo saindo da bolsa: roça e bate de leve na borda
    y += slide(D, 0.24, 0.38, 500, 3000, 0.05)
    y += bate_plastico(D, 0.31, 0.18, 1.15)
    save("saiga_bolsa", y, 0.6)

# ---------------- encaixar o pente ----------------
def saiga_encaixa():
    D = 0.45
    y = np.zeros(len(t_axis(D)))
    # bico do pente entrando no poço (raspa) e o dente da frente encostando
    y += slide(D, 0.0, 0.12, 1000, 6000, 0.13, grit=0.4)
    y += click(D, 0.12, 0.002, 0.35, 900, 8000)
    y += modes(D, 0.12, [1100, 2400, 4100], [0.015, 0.009, 0.006], [0.12, 0.08, 0.04], 0.03)
    # pente basculando para trás até a trava
    y += slide(D, 0.13, 0.235, 800, 4500, 0.07, grit=0.5)
    # estalo da trava: aço da alavanca voltando pela mola + o polímero assentando
    at = 0.24
    y += click(D, at, 0.002, 1.0, 800, 13000)
    y += thump(D, at, 195, 0.03, 0.7)
    y += modes(D, at, [690, 1350, 2480, 3900, 6100], [0.03, 0.02, 0.013, 0.009, 0.006], [0.26, 0.24, 0.18, 0.12, 0.07], 0.02)
    y += click(D, at + 0.009, 0.0015, 0.45, 2200, 12000)
    y += modes(D, at + 0.009, [3300, 5200, 7600], [0.014, 0.009, 0.006], [0.14, 0.09, 0.05], 0.02)
    y += chocalho(D, at + 0.004, at + 0.05, 3, 0.07)
    save("saiga_encaixa", y, 0.9)

# ---------------- manivela ----------------
def saiga_manivela():
    D = 0.5
    y = np.zeros(len(t_axis(D)))
    # dedos pegando a pá
    y += click(D, 0.02, 0.0012, 0.15, 1500, 8000)
    # ferrolho indo para trás contra a mola: raspado de aço e o cão sendo armado no meio
    y += slide(D, 0.03, 0.18, 700, 5200, 0.17, grit=0.8)
    y += click(D, 0.10, 0.0015, 0.35, 2500, 12000)
    y += modes(D, 0.10, [3300, 5100], [0.01, 0.006], [0.12, 0.07], 0.03)
    # ferrolho batendo atrás
    at = 0.18
    y += click(D, at, 0.002, 0.45, 600, 9000)
    y += thump(D, at, 165, 0.025, 0.4)
    y += modes(D, at, [620, 1250, 2150], [0.02, 0.013, 0.008], [0.12, 0.09, 0.05], 0.02)
    # solta: o ferrolho volta com tudo e fecha (o barulho forte)
    at = 0.215
    y += click(D, at, 0.0025, 1.0, 500, 12500)
    y += thump(D, at, 140, 0.05, 0.9)
    y += modes(D, at, [480, 950, 1750, 2900, 4400], [0.06, 0.04, 0.025, 0.015, 0.009], [0.3, 0.27, 0.22, 0.14, 0.08], 0.02)
    # a manivela chacoalhando no rasgo e a mola zumbindo um pouco
    y += click(D, at + 0.013, 0.0012, 0.25, 2000, 10000)
    y += click(D, at + 0.027, 0.0012, 0.12, 2000, 10000)
    y += modes(D, at + 0.005, [2240], [0.07], [0.04])
    save("saiga_manivela", y, 0.9)

# ---------------- pente no chão ----------------
def saiga_pente_chao():
    D = 0.4
    y = np.zeros(len(t_axis(D)))
    # caixa de polímero batendo no chão (oca) e a mola/transportador lá dentro
    at = 0.004
    y += click(D, at, 0.003, 0.7, 300, 4500)
    y += thump(D, at, 175, 0.03, 0.8)
    y += modes(D, at, [420, 980, 1700], [0.03, 0.02, 0.012], [0.25, 0.16, 0.08], 0.03)
    y += modes(D, at + 0.002, [2400, 3650], [0.05, 0.035], [0.05, 0.03], 0.03)
    # quique e assentando de lado
    y += bate_plastico(D, 0.095, 0.3, 1.1)
    y += bate_plastico(D, 0.16, 0.1, 1.2)
    y += click(D, 0.19, 0.0015, 0.06, 600, 5000)
    save("saiga_pente_chao", y, 0.8)

if __name__ == "__main__":
    saiga_solta()
    saiga_bolsa()
    saiga_encaixa()
    saiga_manivela()
    saiga_pente_chao()
