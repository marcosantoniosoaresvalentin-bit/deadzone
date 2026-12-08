"""Sons da ilha de espera, feitos do zero (síntese em código, nada gravado nem baixado).
  ondas       mar quebrando na praia (volta sem emenda)
  cachoeira   queda d'água constante (volta sem emenda)
  fogueira    fogo baixo com estalos da lenha (volta sem emenda)
  gaivota_0..2 gritos de gaivota ("quió-quió")
  cama        cama elástica: lona batendo + molas
  chute       bola de borracha chutada
  espirro     espirro d'água (golfinho saltando)
Os que voltam sem emenda são filtrados pela FFT do arquivo inteiro (o filtro é circular: o fim
encaixa no começo) e as ondas/ritmos têm um número inteiro de ciclos no tamanho do arquivo.
uso: python3 tools/gen_sons_ilha.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np, subprocess, os, wave, tempfile

SR = 44100
rng = np.random.default_rng(11)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx", "ilha")

def t_axis(dur):
    return np.arange(int(dur * SR)) / SR

def band(x, lo, hi, tilt=0.0):
    """passa-faixa pela FFT (bordas suaves; circular). tilt < 0 tira agudo (ruído rosa/marrom)"""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = np.clip((f - lo * 0.8) / (lo * 0.2 + 1e-9), 0, 1) * np.clip((hi * 1.2 - f) / (hi * 0.2), 0, 1)
    if tilt != 0.0:
        g = g * (np.maximum(f, 20.0) / 1000.0) ** tilt
    return np.fft.irfft(X * g, len(x))

def norm(y):
    return y / (np.max(np.abs(y)) + 1e-9)

def circ_env(n, centers, shape):
    """envelope com eventos em volta (o que passa do fim volta no começo)"""
    e = np.zeros(n)
    for c in centers:
        seg = shape
        i0 = int(c * SR)
        idx = (np.arange(len(seg)) + i0) % n
        np.add.at(e, idx, seg)
    return e

def save(name, y, peak=0.9, loop=False, q=4):
    y = y - np.mean(y)
    if not loop:
        fade = min(len(y), int(0.01 * SR))
        y[-fade:] *= np.linspace(1, 0, fade)
    y = y / (np.max(np.abs(y)) + 1e-9) * peak
    pcm = (y * 32767).astype(np.int16)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    out = os.path.abspath(os.path.join(OUT, name + ".ogg"))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), out], check=True)
    os.remove(tmp)
    print(name, round(len(y) / SR, 2), "s ->", out, os.path.getsize(out), "bytes")

# ---------------- ondas ----------------
def ondas():
    D = 18.0
    n = int(D * SR)
    t = t_axis(D)
    # ronco grave do mar lá fora (constante, mexe devagar)
    rumble = band(rng.normal(0, 1, n), 40, 420, tilt=-0.8)
    rumble *= 0.75 + 0.25 * np.sin(2 * np.pi * t * 2 / D + 1.0)
    # cada onda: sobe o "chuá" (meio), estoura e a espuma volta chiando (agudo, cai devagar)
    crash = np.zeros(n)
    foam = np.zeros(n)
    times = [0.6, 6.4, 12.1]
    for k, c in enumerate(times):
        L = int(5.6 * SR)
        u = np.arange(L) / SR
        rise = np.clip(u / 1.1, 0, 1) ** 2.2
        e_crash = rise * np.exp(-np.maximum(u - 1.1, 0) / 0.55)
        e_foam = np.clip((u - 0.9) / 0.4, 0, 1) * np.exp(-np.maximum(u - 1.3, 0) / 1.6)
        tail = np.clip((5.6 - u) / 0.8, 0, 1)        # some suave antes da próxima onda
        e_crash *= tail
        e_foam *= tail
        amp = [1.0, 0.8, 0.92][k]
        crash += circ_env(n, [c], e_crash * amp)
        foam += circ_env(n, [c], e_foam * amp)
    mid = band(rng.normal(0, 1, n), 250, 5200, tilt=-0.35)
    hiss = band(rng.normal(0, 1, n), 1800, 11000, tilt=-0.2)
    # espuma "chiando" com bolhinhas (o ruído pisca um pouco)
    fizz = 0.6 + 0.4 * np.abs(band(rng.normal(0, 1, n), 8, 40))
    fizz = fizz / np.max(fizz)
    y = 0.55 * norm(rumble) + 1.0 * norm(mid) * crash + 0.55 * norm(hiss) * foam * fizz
    save("ondas", y, 0.8, loop=True, q=3)

# ---------------- cachoeira ----------------
def cachoeira():
    D = 8.0
    n = int(D * SR)
    t = t_axis(D)
    body = band(rng.normal(0, 1, n), 70, 2200, tilt=-0.5)
    splash = band(rng.normal(0, 1, n), 1500, 10000, tilt=-0.15)
    # a água não cai igual: tremida lenta (ciclos inteiros no arquivo)
    flut = 1.0 + 0.12 * np.sin(2 * np.pi * t * 3 / D) + 0.08 * np.sin(2 * np.pi * t * 7 / D + 2.0)
    gur = 0.7 + 0.3 * norm(np.abs(band(rng.normal(0, 1, n), 3, 25)))
    y = norm(body) * flut + 0.5 * norm(splash) * gur
    save("cachoeira", y, 0.8, loop=True, q=3)

# ---------------- fogueira ----------------
def fogueira():
    D = 10.0
    n = int(D * SR)
    t = t_axis(D)
    whoosh = band(rng.normal(0, 1, n), 60, 520, tilt=-0.6)
    whoosh *= 0.7 + 0.3 * norm(np.abs(band(rng.normal(0, 1, n), 0.5, 4)))
    hiss = band(rng.normal(0, 1, n), 2500, 9000) * 0.12
    cr = np.zeros(n)
    k = 0.0
    while True:
        k += rng.exponential(1 / 7.0)
        if k >= D - 0.02:
            break
        big = rng.random() < 0.12
        L = int(rng.uniform(0.002, 0.007 if not big else 0.02) * SR)
        burst = rng.normal(0, 1, L) * np.exp(-np.arange(L) / (L * 0.25))
        amp = rng.uniform(0.25, 0.6) * (2.2 if big else 1.0)
        i0 = int(k * SR)
        idx = (np.arange(L) + i0) % n
        np.add.at(cr, idx, burst * amp)
        # estalo grande: chuvinha de estalinhos logo depois
        if big:
            for _ in range(rng.integers(2, 6)):
                j = int((k + rng.uniform(0.01, 0.12)) * SR)
                L2 = int(rng.uniform(0.001, 0.003) * SR)
                b2 = rng.normal(0, 1, L2) * np.exp(-np.arange(L2) / (L2 * 0.3)) * rng.uniform(0.1, 0.35)
                np.add.at(cr, (np.arange(L2) + j) % n, b2)
    cr = band(cr, 900, 12000)
    y = 0.55 * norm(whoosh) + hiss + 0.9 * norm(cr)
    save("fogueira", y, 0.8, loop=True, q=3)

# ---------------- gaivotas ----------------
def nota_gaivota(dur, f0, f1, f2, rough):
    """um "quió": sobe rápido, desce no fim; voz rouca (vários harmônicos + aspereza)"""
    t = t_axis(dur)
    u = t / dur
    f = np.where(u < 0.25, f0 + (f1 - f0) * np.clip(u / 0.25, 0, 1) ** 0.7, f1 + (f2 - f1) * np.clip((u - 0.25) / 0.75, 0, 1) ** 1.4)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.zeros_like(t)
    for h, a in [(1, 1.0), (2, 0.7), (3, 0.45), (4, 0.3), (5, 0.18), (6, 0.1), (7, 0.06)]:
        y += a * np.sin(h * ph + rng.uniform(0, 6.28))
    am = 1.0 - rough * (0.5 + 0.5 * np.sin(2 * np.pi * 72 * t + 0.4 * np.sin(2 * np.pi * 9 * t)))
    y *= am
    y += rough * 0.25 * band(rng.normal(0, 1, len(t)), 1500, 6000)
    env = np.clip(u / 0.06, 0, 1) * np.clip((1 - u) / 0.22, 0, 1) ** 1.3
    return y * env

def gaivota(i):
    seqs = [
        [(0.0, 0.34, 980, 1580, 1180), (0.44, 0.3, 960, 1520, 1120), (0.84, 0.28, 940, 1450, 1060)],
        [(0.0, 0.5, 900, 1660, 1040), (0.62, 0.22, 1100, 1500, 1250), (0.92, 0.2, 1080, 1460, 1220), (1.2, 0.19, 1050, 1420, 1180)],
        [(0.0, 0.26, 1150, 1700, 1300), (0.34, 0.26, 1120, 1650, 1260)],
    ]
    seq = seqs[i]
    D = seq[-1][0] + seq[-1][1] + 0.35
    y = np.zeros(int(D * SR))
    for (st, d, a, b, c) in seq:
        s = nota_gaivota(d, a, b, c, rough=0.35 + 0.1 * i)
        j = int(st * SR)
        y[j:j + len(s)] += s
    # longe e ao ar livre: um pouco de "sala" (ecos curtinhos e fracos)
    out = y.copy()
    for dl, g in [(0.045, 0.18), (0.093, 0.1), (0.15, 0.06)]:
        k = int(dl * SR)
        out[k:] += y[:-k] * g
    save("gaivota_%d" % i, band(out, 500, 9000), 0.85)

# ---------------- cama elástica ----------------
def cama():
    D = 0.9
    t = t_axis(D)
    thump = np.sin(2 * np.pi * (75 * t - 40 * t * t)) * np.exp(-t / 0.09)
    thump += 0.5 * band(rng.normal(0, 1, len(t)), 60, 400) * np.exp(-t / 0.03)
    f = 330 * np.exp(-t * 1.1) + 150
    ph = 2 * np.pi * np.cumsum(f) / SR
    boing = (np.sin(ph) + 0.35 * np.sin(2.01 * ph) + 0.15 * np.sin(3.7 * ph)) * np.exp(-t / 0.28) * np.clip(t / 0.01, 0, 1)
    rat = np.zeros_like(t)
    for k in range(10):
        j = int(rng.uniform(0.0, 0.25) * SR)
        L = int(0.004 * SR)
        rat[j:j + L] += rng.normal(0, 1, L) * np.exp(-np.arange(L) / (L * 0.3)) * rng.uniform(0.2, 0.6)
    rat = band(rat, 2500, 7000)
    y = 1.0 * norm(thump) + 0.45 * norm(boing) + 0.25 * norm(rat)
    save("cama", y, 0.85)

# ---------------- chute na bola ----------------
def chute():
    D = 0.45
    t = t_axis(D)
    low = np.sin(2 * np.pi * (140 * t - 60 * t * t)) * np.exp(-t / 0.035)
    pock = np.sin(2 * np.pi * 430 * t) * np.exp(-t / 0.05) + 0.4 * np.sin(2 * np.pi * 860 * t + 1.0) * np.exp(-t / 0.03)
    clk = band(rng.normal(0, 1, len(t)), 1200, 6000) * np.exp(-t / 0.004)
    y = norm(low) + 0.55 * norm(pock) + 0.35 * norm(clk)
    save("chute", y, 0.85)

# ---------------- espirro d'água ----------------
def espirro():
    D = 1.6
    t = t_axis(D)
    n = len(t)
    env = np.clip(t / 0.02, 0, 1) * np.exp(-t / 0.28)
    y = band(rng.normal(0, 1, n), 400, 9000, tilt=-0.25) * env
    gl = np.zeros(n)
    for k in range(28):
        j = int(rng.uniform(0.08, 1.2) * SR)
        f = rng.uniform(900, 2600)
        L = int(0.03 * SR)
        u = np.arange(L) / SR
        if j + L < n:
            gl[j:j + L] += np.sin(2 * np.pi * (f * u + 6000 * u * u)) * np.exp(-u / 0.008) * rng.uniform(0.1, 0.4) * np.exp(-j / SR / 0.6)
    out = norm(y) + 0.5 * norm(gl)
    save("espirro", out, 0.85)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ondas()
    cachoeira()
    fogueira()
    for i in range(3):
        gaivota(i)
    cama()
    chute()
    espirro()
