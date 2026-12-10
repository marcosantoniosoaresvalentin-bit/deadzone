"""Sons da recarga da Serrada (escopeta de dois canos que abre na dobradiça), feitos do zero em código.
  serrada_abre     trava empurrada pelo polegar, canos descendo na dobradiça, batente e os extratores
                   jogando os dois vazios para fora (0,5 s; o batente em 0,20 s, os extratores em 0,26 s)
  serrada_carrega  mão no bolso (pano e os cartuchos batendo um no outro) e os dois cartuchos escorregando
                   juntos para dentro dos canos (1,0 s; as bases encostam em 0,74 s)
  serrada_fecha    canos subindo e o estalo da trava fechando (0,45 s; o estalo em 0,17 s)
  serrada_vazio    cartucho vazio batendo no chão (plástico oco e a base de latão; 0,3 s)
uso: python3 tools/gen_sons_serrada.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np, subprocess, os, wave, tempfile

SR = 44100
rng = np.random.default_rng(31)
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

def thump(dur, at, f0, decay, amp):
    """batida grave e curta (peça pesada parando): seno que cai de tom"""
    t = t_axis(dur)
    y = np.zeros_like(t)
    m = t >= at
    tt = t[m] - at
    f = f0 * (1.0 + 0.6 * np.exp(-tt / 0.006))
    ph = 2 * np.pi * np.cumsum(f) / SR
    y[m] = np.sin(ph) * np.exp(-tt / decay) * amp
    return y

def slide(dur, a, b, lo, hi, amp, grit=0.0):
    """atrito de metal escorregando de a até b (s): chiado com envelope suave e aspereza"""
    t = t_axis(dur)
    n = rng.normal(0, 1, len(t))
    if grit > 0:
        # aspereza: pulsos rápidos e irregulares (as peças raspando)
        g = np.abs(band(rng.normal(0, 1, len(t)), 30, 160))
        n *= 1.0 + grit * (g / (np.max(g) + 1e-9) * 3.0 - 1.0)
    u = np.clip((t - a) / (b - a), 0, 1)
    env = np.sin(np.pi * u) ** 1.5 * ((t >= a) & (t <= b))
    return band(n, lo, hi) * env * amp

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

# ---------------- abrir ----------------
def serrada_abre():
    D = 0.5
    y = np.zeros(len(t_axis(D)))
    # polegar empurra a trava: tique seco + a mola da trava vibrando
    y += click(D, 0.0, 0.0015, 0.55, 1800, 12000)
    y += modes(D, 0.0, [2650, 4100, 6900], [0.010, 0.007, 0.004], [0.22, 0.15, 0.08], 0.02)
    # trava abrindo de vez (segundo tique, mais grave)
    y += click(D, 0.035, 0.002, 0.45, 900, 7000)
    y += modes(D, 0.035, [1350, 2300], [0.012, 0.008], [0.14, 0.08])
    # canos girando na dobradiça: raspado do metal
    y += slide(D, 0.05, 0.21, 700, 5200, 0.16, grit=0.7)
    # batente: o monobloco bate no fim da abertura (pesado e metálico)
    at = 0.20
    y += thump(D, at, 145, 0.045, 0.9)
    y += click(D, at, 0.0025, 1.0, 500, 9000)
    y += modes(D, at, [520, 980, 1830, 3150, 4700], [0.05, 0.03, 0.018, 0.011, 0.007], [0.30, 0.26, 0.2, 0.13, 0.08], 0.02)
    # extratores: as molas soltam e jogam os dois vazios para fora (dois estalos secos quase juntos)
    for k, at in enumerate([0.262, 0.271]):
        y += click(D, at, 0.0018, 0.5 - 0.08 * k, 1200, 9000)
        y += modes(D, at, [1900 + 300 * k, 3400 + 200 * k, 5600], [0.012, 0.008, 0.005], [0.12, 0.08, 0.05], 0.03)
    # o plástico raspando na câmara ao sair (curto)
    y += slide(D, 0.255, 0.30, 1500, 7000, 0.07)
    save("serrada_abre", y, 0.85)

# ---------------- carregar dois cartuchos ----------------
def cartucho(D, at, pitch):
    """um cartucho entrando no cano: plástico escorregando no aço e a base de latão encostando"""
    y = np.zeros(len(t_axis(D)))
    y += slide(D, at - 0.075, at, 1300 * pitch, 6500 * pitch, 0.18)
    # base batendo no fim (oco: plástico + latão)
    y += click(D, at, 0.0025, 0.55, 600, 6000)
    y += thump(D, at, 210 * pitch, 0.025, 0.45)
    y += modes(D, at, [620 * pitch, 1480 * pitch, 2900 * pitch], [0.025, 0.014, 0.008], [0.20, 0.12, 0.06], 0.02)
    # dedo empurrando de leve (atrito da pele, bem baixo)
    y += slide(D, at + 0.005, at + 0.06, 400, 2200, 0.04)
    return y

def pano(D, a, b, amp):
    """mão mexendo no bolso: pano roçando (chiado grave e irregular)"""
    t = t_axis(D)
    n = band(rng.normal(0, 1, len(t)), 250, 2600)
    g = np.abs(band(rng.normal(0, 1, len(t)), 4, 18))
    g = g / (np.max(g) + 1e-9)
    u = np.clip((t - a) / (b - a), 0, 1)
    env = np.sin(np.pi * u) ** 1.2 * ((t >= a) & (t <= b))
    return n * env * (0.4 + 0.6 * g) * amp

def serrada_carrega():
    D = 1.0
    y = np.zeros(len(t_axis(D)))
    # mão no bolso: pano e os dois cartuchos batendo um no outro (plástico e latão)
    y += pano(D, 0.0, 0.32, 0.10)
    for at, amp in [(0.09, 0.16), (0.155, 0.12), (0.24, 0.09)]:
        y += click(D, at, 0.0015, amp, 1800, 9000)
        y += modes(D, at, [2700, 4400, 6900], [0.012, 0.008, 0.005], [amp * 0.4, amp * 0.25, amp * 0.12], 0.05)
    # os dois entram juntos (as bases encostam em 0,74 s e 0,752 s)
    y += cartucho(D, 0.74, 1.0) + cartucho(D, 0.752, 1.07) * 0.8
    save("serrada_carrega", y, 0.8)

def serrada_vazio():
    """cartucho vazio caindo no chão: o tubo de plástico oco e a base de latão tinindo"""
    D = 0.3
    y = np.zeros(len(t_axis(D)))
    y += click(D, 0.004, 0.002, 0.6, 400, 5000)
    y += thump(D, 0.004, 330, 0.018, 0.5)
    y += modes(D, 0.004, [780, 1650, 2900], [0.02, 0.012, 0.007], [0.2, 0.1, 0.05], 0.03)
    # latão
    y += modes(D, 0.006, [4300, 6100, 8800], [0.045, 0.03, 0.02], [0.10, 0.07, 0.04], 0.03)
    # quique pequeno
    y += click(D, 0.075, 0.0015, 0.18, 600, 6000)
    y += modes(D, 0.075, [820, 4500], [0.012, 0.025], [0.06, 0.04], 0.03)
    save("serrada_vazio", y, 0.8)

# ---------------- fechar ----------------
def serrada_fecha():
    D = 0.46
    y = np.zeros(len(t_axis(D)))
    # canos subindo (raspado curto)
    y += slide(D, 0.03, 0.16, 800, 4800, 0.12, grit=0.5)
    # estalo de fechar: aço com aço + a trava voltando pela mola
    at = 0.17
    y += click(D, at, 0.002, 1.0, 700, 13000)
    y += thump(D, at, 175, 0.035, 0.8)
    y += modes(D, at, [610, 1240, 2380, 3720, 5600], [0.035, 0.022, 0.014, 0.009, 0.006], [0.28, 0.25, 0.2, 0.13, 0.08], 0.02)
    y += click(D, at + 0.012, 0.0015, 0.5, 2000, 12000)
    y += modes(D, at + 0.012, [2950, 4550, 7300], [0.016, 0.01, 0.006], [0.16, 0.11, 0.06], 0.02)
    save("serrada_fecha", y, 0.9)

if __name__ == "__main__":
    serrada_abre()
    serrada_carrega()
    serrada_fecha()
    serrada_vazio()
