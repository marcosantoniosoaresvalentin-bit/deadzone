"""Sons da troca de tambor da AA-12 (escopeta de tambor), feitos do zero em código.
  aa12_solta       dedo na pá do retém, o tambor soltando (mais pesado que um pente) e saindo do poço com os cartuchos
                   chacoalhando (0,42 s; solta em 0,11 s)
  aa12_bolsa       mão na bolsa da frente: pano, o tambor raspando na borda e saindo (0,55 s)
  aa12_encaixa     torre do tambor entrando no poço, o tambor basculando e o estalo da trava com o tambor oco
                   ressoando (0,5 s; estalo em 0,24 s)
  aa12_manivela    manivela puxada até o fim (o ferrolho grande bate atrás em 0,228 s) e solta: o ferrolho volta
                   batendo em 0,263 s (tempos da Saiga esticados 30%)
  aa12_pente_chao  tambor de polímero batendo no chão: oco e pesado, os cartuchos lá dentro (0,5 s)
uso: python3 tools/gen_sons_aa12.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np, subprocess, os, wave, tempfile

SR = 44100
rng = np.random.default_rng(1212)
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

# ---------------- soltar o tambor ----------------
def aa12_solta():
    D = 0.42
    y = np.zeros(len(t_axis(D)))
    # dedo empurrando a pá do retém (polímero com a mola de aço)
    y += click(D, 0.0, 0.0018, 0.3, 1200, 9000)
    y += modes(D, 0.0, [2300, 4100], [0.009, 0.006], [0.1, 0.06], 0.03)
    y += click(D, 0.035, 0.0012, 0.15, 2200, 10000)
    # a torre do tambor sai da trava: estalo seco e o corpo oco do tambor respondendo grave
    at = 0.11
    y += click(D, at, 0.003, 0.75, 500, 8000)
    y += thump(D, at, 170, 0.035, 0.6)
    y += modes(D, at, [330, 610, 1250, 2600], [0.05, 0.03, 0.016, 0.008], [0.16, 0.14, 0.1, 0.05], 0.02)
    # tambor escorregando para fora do poço e os vinte cartuchos mexendo dentro
    y += slide(D, 0.12, 0.34, 700, 4500, 0.15, grit=0.7)
    y += chocalho(D, 0.12, 0.36, 9, 0.11)
    save("aa12_solta", y, 0.8)

# ---------------- bolsa da frente ----------------
def aa12_bolsa():
    D = 0.55
    y = np.zeros(len(t_axis(D)))
    y += pano(D, 0.0, 0.5, 0.13)
    # o tambor raspando na borda da bolsa e batendo de leve na fivela
    y += slide(D, 0.14, 0.36, 400, 2600, 0.07, grit=0.5)
    y += bate_plastico(D, 0.2, 0.25, 0.75)
    y += chocalho(D, 0.21, 0.32, 5, 0.07)
    y += bate_plastico(D, 0.37, 0.12, 0.85)
    save("aa12_bolsa", y, 0.6)

# ---------------- encaixar o tambor ----------------
def aa12_encaixa():
    D = 0.5
    y = np.zeros(len(t_axis(D)))
    # torre entrando no poço (raspa) e a frente dela encostando
    y += slide(D, 0.0, 0.13, 800, 5200, 0.12, grit=0.5)
    y += click(D, 0.13, 0.0025, 0.35, 700, 7000)
    y += modes(D, 0.13, [800, 1900, 3500], [0.02, 0.011, 0.007], [0.12, 0.08, 0.04], 0.03)
    # o tambor basculando para trás até a trava
    y += slide(D, 0.14, 0.235, 600, 3800, 0.07, grit=0.5)
    # estalo da trava: aço da trava voltando pela mola + o tambor assentando, oco e pesado
    at = 0.24
    y += click(D, at, 0.0022, 1.0, 700, 12500)
    y += thump(D, at, 150, 0.045, 0.85)
    y += modes(D, at, [290, 560, 1180, 2300, 3800], [0.06, 0.04, 0.02, 0.012, 0.008], [0.22, 0.24, 0.18, 0.12, 0.07], 0.02)
    y += click(D, at + 0.01, 0.0015, 0.4, 2200, 12000)
    y += modes(D, at + 0.01, [3100, 5000, 7300], [0.014, 0.009, 0.006], [0.13, 0.08, 0.05], 0.02)
    y += chocalho(D, at + 0.004, at + 0.07, 6, 0.07)
    save("aa12_encaixa", y, 0.9)

# ---------------- manivela ----------------
def aa12_manivela():
    D = 0.55
    y = np.zeros(len(t_axis(D)))
    # dedos pegando o botão da manivela
    y += click(D, 0.02, 0.0012, 0.15, 1500, 8000)
    # ferrolho grande indo para trás contra a mola: raspado de aço mais longo e o cão armando no meio
    y += slide(D, 0.03, 0.228, 600, 4800, 0.17, grit=0.9)
    y += click(D, 0.125, 0.0015, 0.32, 2400, 12000)
    y += modes(D, 0.125, [3000, 4800], [0.01, 0.006], [0.11, 0.06], 0.03)
    # ferrolho batendo atrás
    at = 0.228
    y += click(D, at, 0.0022, 0.5, 500, 9000)
    y += thump(D, at, 140, 0.03, 0.45)
    y += modes(D, at, [540, 1100, 1950], [0.022, 0.014, 0.009], [0.12, 0.09, 0.05], 0.02)
    # solta: o ferrolho volta com tudo e fecha (o barulho forte, mais grave que o da Saiga)
    at = 0.263
    y += click(D, at, 0.003, 1.0, 400, 12000)
    y += thump(D, at, 118, 0.06, 0.95)
    y += modes(D, at, [410, 820, 1550, 2650, 4100], [0.07, 0.045, 0.028, 0.016, 0.01], [0.3, 0.28, 0.22, 0.14, 0.08], 0.02)
    # a manivela chacoalhando no rasgo e a mola zumbindo um pouco
    y += click(D, at + 0.014, 0.0012, 0.24, 2000, 10000)
    y += click(D, at + 0.03, 0.0012, 0.11, 2000, 10000)
    y += modes(D, at + 0.006, [1980], [0.08], [0.045])
    save("aa12_manivela", y, 0.9)

# ---------------- tambor no chão ----------------
def aa12_pente_chao():
    D = 0.5
    y = np.zeros(len(t_axis(D)))
    # tambor de polímero batendo no chão: caixa oca grande, o baque grave e os cartuchos lá dentro
    at = 0.004
    y += click(D, at, 0.0035, 0.75, 250, 4000)
    y += thump(D, at, 120, 0.05, 0.95)
    y += modes(D, at, [260, 540, 1050, 1800], [0.06, 0.035, 0.02, 0.012], [0.3, 0.2, 0.12, 0.06], 0.03)
    y += chocalho(D, at + 0.003, at + 0.08, 8, 0.1)
    # um quique pequeno (pesado) e assentando na face
    y += bate_plastico(D, 0.085, 0.28, 0.8)
    y += chocalho(D, 0.088, 0.14, 4, 0.05)
    y += bate_plastico(D, 0.14, 0.09, 0.9)
    y += click(D, 0.17, 0.0015, 0.05, 500, 4500)
    save("aa12_pente_chao", y, 0.8)

if __name__ == "__main__":
    aa12_solta()
    aa12_bolsa()
    aa12_encaixa()
    aa12_manivela()
    aa12_pente_chao()
