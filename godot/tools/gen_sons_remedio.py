"""Sons do frasco de remédio (analgésico), feitos do zero (síntese em código, nada gravado nem baixado).
  remedio_pegar      tira o frasco do bolso (pano + comprimidos mexendo dentro do vidro)
  remedio_tampa      gira a tampa de rosca (atrito do plástico na rosca de vidro, tiquinhos das ranhuras)
  remedio_destampa   a tampa solta da rosca (estalo do plástico + o vidro tinindo de leve)
  remedio_chacoalhar chacoalhada do frasco (comprimidos batendo uns nos outros e no vidro)
  remedio_palma      comprimidos caindo na palma da mão (toques abafados)
  remedio_vidro      frasco de vidro batendo no chão (com os comprimidos dentro)
  remedio_tampa_chao tampa de plástico batendo no chão
  vidro_quebrar      frasco esmagado (vidro estourando e caquinhos)
uso: python3 tools/gen_sons_remedio.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np, subprocess, os, wave, tempfile

SR = 44100
rng = np.random.default_rng(11)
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
    """ressonâncias amortecidas (vidro ou plástico vibrando) a partir do instante "at" """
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
    if 0 <= i and i + n < len(y):
        y[i:i + n] = rng.normal(0, 1, n) * np.exp(-np.arange(n) / (n * 0.3)) * amp
    return band(y, lo, hi) if hi > lo else y

def env_ad(t, at, a, d):
    """ataque e queda exponenciais a partir de "at" """
    tt = np.clip(t - at, 0, None)
    return np.where(t < at, 0, (1 - np.exp(-tt / a)) * np.exp(-tt / d))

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

# um comprimido batendo no vidro ou em outro comprimido: tique curto e agudo com um "tim" do vidro
GLASS = [2650, 3900, 5350, 7100, 9200]
def pill_tick(D, at, a, glass=0.6):
    y = click(D, at, rng.uniform(0.0004, 0.0009), a, 2500, 14000)
    if glass > 0:
        fr = [f * rng.uniform(0.97, 1.03) for f in GLASS]
        y += modes(D, at, fr, [0.012, 0.009, 0.007, 0.005, 0.004], [x * a * glass for x in [0.18, 0.14, 0.1, 0.07, 0.05]])
    return y

def rattle(D, at, n, span, a0, glass=0.6):
    """punhado de comprimidos mexendo: n tiques cada vez mais raros e fracos durante "span" """
    y = np.zeros(int(D * SR))
    for k in range(n):
        tt = at + span * (rng.random() ** 1.8)
        a = a0 * rng.uniform(0.3, 1.0) * (1.0 - 0.7 * (tt - at) / span)
        y += pill_tick(D, tt, a, glass)
    return y

# ---------------- tirar o frasco do bolso ----------------
def remedio_pegar():
    D = 0.45
    t = t_axis(D)
    y = np.zeros_like(t)
    # pano do bolso roçando
    y += band(rng.normal(0, 1, len(t)), 700, 5000) * env_ad(t, 0.0, 0.03, 0.09) * 0.25
    # os comprimidos escorregam dentro do vidro quando o frasco sobe
    y += rattle(D, 0.07, 14, 0.16, 0.5, 0.5)
    y += rattle(D, 0.24, 6, 0.1, 0.25, 0.5)
    save("remedio_pegar", y, 0.7)

# ---------------- girar a tampa ----------------
def remedio_tampa():
    D = 0.5
    t = t_axis(D)
    y = np.zeros_like(t)
    # atrito plástico na rosca: chiado áspero que vai e vem (gruda e solta, "stick-slip")
    turn = np.clip(t / 0.04, 0, 1) * np.clip((0.4 - t) / 0.08, 0, 1)
    ss = np.zeros_like(t)
    tt = 0.0
    while tt < 0.42:
        tt += rng.uniform(0.008, 0.02)
        i = int(tt * SR)
        n = int(0.006 * SR)
        if i + n < len(ss):
            ss[i:i + n] += np.exp(-np.arange(n) / (n * 0.35)) * rng.uniform(0.5, 1.0)
    rough = band(rng.normal(0, 1, len(t)), 1800, 7000) * (0.35 + ss) * turn
    y += rough * 0.28
    # tiquinhos das ranhuras / da rosca passando
    tt = 0.03
    while tt < 0.4:
        tt += rng.uniform(0.025, 0.06)
        y += click(D, tt, 0.0007, rng.uniform(0.15, 0.35), 2000, 9000)
        y += modes(D, tt, [rng.uniform(2400, 3200), rng.uniform(4300, 5200)], [0.006, 0.004], [0.06, 0.03])
    # o vidro do frasco ressoa baixinho com o atrito
    y += band(rough, 2500, 4200) * 0.15
    save("remedio_tampa", y, 0.65)

# ---------------- a tampa sai ----------------
def remedio_destampa():
    D = 0.4
    t = t_axis(D)
    y = np.zeros_like(t)
    # última volta da rosca (raspadinha curta)
    y += band(rng.normal(0, 1, len(t)), 2000, 7000) * env_ad(t, 0.0, 0.01, 0.035) * 0.2
    # estalo do plástico soltando
    at = 0.05
    y += click(D, at, 0.0012, 1.0, 900, 11000)
    y += modes(D, at, [1450, 2380, 3720, 5300], [0.014, 0.01, 0.007, 0.005], [0.3, 0.22, 0.14, 0.08], 0.02)
    # o ar entrando (ffft fraco)
    y += band(rng.normal(0, 1, len(t)), 1500, 6000) * env_ad(t, at, 0.004, 0.03) * 0.12
    # a borda da tampa raspa na boca do vidro: tim fino
    y += modes(D, at + 0.03, [4100, 6300, 8700], [0.05, 0.035, 0.022], [0.07, 0.05, 0.03], 0.01)
    # um comprimido mexe lá dentro
    y += pill_tick(D, 0.17, 0.15, 0.5)
    save("remedio_destampa", y, 0.75)

# ---------------- chacoalhar ----------------
def remedio_chacoalhar():
    D = 0.32
    t = t_axis(D)
    y = np.zeros_like(t)
    # tranco: o punhado inteiro bate no vidro de uma vez e depois vai assentando
    y += rattle(D, 0.0, 34, 0.15, 0.9, 0.7)
    y += rattle(D, 0.14, 10, 0.12, 0.35, 0.6)
    # o vidro todo ressoa com o tranco
    y += modes(D, 0.004, [1830, 2900, 4450], [0.03, 0.022, 0.015], [0.1, 0.08, 0.05], 0.01)
    save("remedio_chacoalhar", y, 0.8)

# ---------------- na palma ----------------
def remedio_palma():
    D = 0.25
    t = t_axis(D)
    y = np.zeros_like(t)
    # comprimido caindo na pele: toque abafado (sem brilho) e às vezes batendo no outro (tique seco)
    for at, a in [(0.0, 1.0), (0.035, 0.55)]:
        y += click(D, at, 0.0025, a, 250, 2600)
        y += modes(D, at, [380, 720], [0.006, 0.004], [0.12 * a, 0.06 * a])
    y += click(D, 0.05, 0.0005, 0.25, 3000, 9000)
    y += click(D, 0.09, 0.0006, 0.12, 3000, 9000)
    save("remedio_palma", y, 0.7)

# ---------------- frasco no chão ----------------
def remedio_vidro():
    D = 0.7
    t = t_axis(D)
    y = np.zeros_like(t)
    # vidro grosso batendo: toque seco + o frasco tinindo (mais agudo e mais longo que a lata)
    y += click(D, 0.0, 0.0012, 1.0, 600, 14000)
    y += modes(D, 0.0, [1620, 2710, 3980, 5440, 7210, 9300], [0.09, 0.07, 0.05, 0.035, 0.025, 0.015],
               [0.4, 0.33, 0.25, 0.18, 0.12, 0.07], 0.02)
    y += band(rng.normal(0, 1, len(t)), 150, 900) * env_ad(t, 0.0, 0.002, 0.02) * 0.3
    # os comprimidos de dentro pulam
    y += rattle(D, 0.006, 22, 0.16, 0.45, 0.6)
    # quique pequeno
    y += click(D, 0.15, 0.0008, 0.35, 900, 14000)
    y += modes(D, 0.15, [1630, 3990, 7200], [0.05, 0.03, 0.015], [0.15, 0.1, 0.05], 0.02)
    y += rattle(D, 0.152, 8, 0.1, 0.2, 0.5)
    save("remedio_vidro", y, 0.8)

# ---------------- tampa no chão ----------------
def remedio_tampa_chao():
    D = 0.35
    t = t_axis(D)
    y = np.zeros_like(t)
    # plástico leve e oco: toque curto com ressonâncias que somem rápido
    y += click(D, 0.0, 0.0009, 1.0, 700, 12000)
    y += modes(D, 0.0, [1180, 2050, 3300, 4800], [0.012, 0.009, 0.006, 0.004], [0.35, 0.25, 0.15, 0.08], 0.03)
    for at, a in [(0.07, 0.45), (0.12, 0.25), (0.15, 0.12)]:
        y += click(D, at, 0.0007, a, 900, 12000)
        y += modes(D, at, [1200, 3300], [0.008, 0.005], [0.2 * a, 0.1 * a], 0.03)
    # rodando no chão até parar (zumbidinho)
    y += band(rng.normal(0, 1, len(t)), 1500, 5000) * np.where(t > 0.16, np.exp(-(t - 0.16) / 0.06), 0) * 0.05
    save("remedio_tampa_chao", y, 0.7)

# ---------------- frasco esmagado ----------------
def vidro_quebrar():
    D = 1.0
    t = t_axis(D)
    y = np.zeros_like(t)
    # o vidro estoura: estalo forte e chiado largo
    y += click(D, 0.0, 0.003, 1.0, 400, 15000)
    y += band(rng.normal(0, 1, len(t)), 1500, 13000) * env_ad(t, 0.0, 0.001, 0.05) * 0.6
    y += band(rng.normal(0, 1, len(t)), 100, 700) * env_ad(t, 0.0, 0.002, 0.03) * 0.4
    # caquinhos tinindo e espalhando (cada um com o seu tim)
    tt = 0.004
    while tt < 0.6:
        tt += rng.exponential(0.018) * (1 + 3 * tt)
        if tt >= 0.6:
            break
        a = rng.uniform(0.1, 0.5) * np.exp(-tt / 0.3)
        f0 = rng.uniform(3000, 9500)
        y += click(D, tt, 0.0005, a, 2500, 15000)
        y += modes(D, tt, [f0, f0 * rng.uniform(1.4, 1.7), f0 * rng.uniform(2.1, 2.5)],
                   [rng.uniform(0.01, 0.04), 0.012, 0.008], [a * 0.5, a * 0.3, a * 0.15])
    # os comprimidos esparramando
    y += rattle(D, 0.02, 16, 0.3, 0.3, 0.0)
    save("vidro_quebrar", y, 0.85)

if __name__ == "__main__":
    remedio_pegar(); remedio_tampa(); remedio_destampa(); remedio_chacoalhar(); remedio_palma()
    remedio_vidro(); remedio_tampa_chao(); vidro_quebrar()
