"""Sons da zona vermelha (bombardeio.gd), feitos do zero (síntese em código, nada gravado nem baixado).
  sirene         sirene de alerta de bombardeio (~12,5 s): sobe, segura, cai, sobe de novo e morre no fim;
                 duas sirenes um pouco desafinadas uma da outra e o eco da cidade (toca para quem está na área
                 durante o aviso; quem entra no meio ouve dali em diante)
  bomba_assobio  assobio da bomba caindo (~2,3 s): agudo que vai descendo e crescendo até o chão (a explosão é a
                 mesma da granada/veículo: armas/explosao.ogg e explosao_longe.ogg)
  zona_alerta    três bipes de rádio quando a área vermelha aparece no mapa (todos ouvem, baixinho)
uso: python3 tools/gen_sons_bombardeio.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import numpy as np, subprocess, os, wave, tempfile

SR = 44100
rng = np.random.default_rng(23)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx", "zona")


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def band(x, lo, hi):
    """filtro passa-faixa pela FFT (bordas suaves)"""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = np.clip((f - lo * 0.8) / (lo * 0.2 + 1e-9), 0, 1) * np.clip((hi * 1.2 - f) / (hi * 0.2), 0, 1)
    return np.fft.irfft(X * g, len(x))


def smooth_curve(pts, dur):
    """curva suave (cosseno entre os pontos) de [(tempo, valor), ...] amostrada no tempo da faixa"""
    t = t_axis(dur)
    y = np.zeros_like(t)
    for (t0, v0), (t1, v1) in zip(pts[:-1], pts[1:]):
        m = (t >= t0) & (t < t1)
        k = (t[m] - t0) / max(1e-6, t1 - t0)
        y[m] = v0 + (v1 - v0) * (0.5 - 0.5 * np.cos(np.pi * k))
    y[t >= pts[-1][0]] = pts[-1][1]
    return y


def rotor(freq, harm_amp):
    """tom de sirene de rotor: fase integrada da frequência que muda + harmônicos (som oco, meio quadrado)"""
    ph = 2 * np.pi * np.cumsum(freq) / SR
    y = np.zeros_like(freq)
    for n, a in harm_amp:
        # some o harmônico que passaria de 9 kHz (sem chiado de serrilhado)
        lim = np.clip((9000 - freq * n) / 1500, 0, 1)
        y += a * lim * np.sin(n * ph + rng.uniform(0, 6.28))
    return y


def echo(y, taps):
    out = y.copy()
    for dt, g, lp in taps:
        d = int(dt * SR)
        e = np.zeros_like(y)
        e[d:] = y[:-d] * g
        out += band(e, 80, lp)
    return out


def save(name, y, peak=0.9):
    y = y - np.mean(y)
    fade = min(len(y), int(0.02 * SR))
    y[-fade:] *= np.linspace(1, 0, fade)
    y = y / (np.max(np.abs(y)) + 1e-9) * peak
    pcm = (y * 32767).astype(np.int16)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    os.makedirs(os.path.abspath(OUT), exist_ok=True)
    out = os.path.abspath(os.path.join(OUT, name + ".ogg"))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", out], check=True)
    os.remove(tmp)
    print(name, round(len(y) / SR, 2), "s ->", out)


# ---------------- sirene ----------------
def sirene():
    D = 12.6
    t = t_axis(D)
    # sobe devagar, segura com um tremido leve, cai até a metade, sobe de novo, segura e morre no fim
    pts = [(0.0, 150), (2.4, 610), (4.6, 615), (6.2, 390), (7.7, 620), (10.0, 615), (12.6, 140)]
    f = smooth_curve(pts, D)
    f *= 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t)
    H = [(1, 1.0), (2, 0.22), (3, 0.42), (4, 0.08), (5, 0.2), (6, 0.04), (7, 0.11), (9, 0.06), (11, 0.03)]
    a = rotor(f, H)
    b = rotor(f * 1.017, H)            # a segunda sirene, um pouco mais aguda (batimento de ar de cidade)
    y = a + 0.75 * b
    # volume: entra rápido, cresce com a rotação e morre no fim
    vol = smooth_curve([(0.0, 0.0), (0.25, 0.55), (2.4, 1.0), (10.6, 1.0), (12.6, 0.0)], D)
    y *= vol
    y = band(y, 120, 7000)
    y = echo(y, [(0.11, 0.35, 4000), (0.23, 0.25, 3000), (0.41, 0.18, 2200), (0.67, 0.12, 1600)])
    # ar/rua por baixo (bem fraco)
    y += band(rng.normal(0, 1, len(t)), 150, 900) * 0.015 * vol
    return y


# ---------------- assobio da bomba ----------------
def assobio():
    D = 2.35
    t = t_axis(D)
    k = t / D
    f = 2300 * (1 - k) ** 1.35 + 640 * k       # desce de ~2,3 kHz até ~640 Hz
    f *= 1 + 0.012 * np.sin(2 * np.pi * 7.0 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.18 * np.sin(2 * ph + 0.7) + 0.06 * np.sin(3 * ph + 1.9)
    # vento: ruído em volta do tom (cada pedaço filtrado na faixa do tom daquela hora)
    air = np.zeros_like(t)
    seg = int(0.05 * SR)
    noise = rng.normal(0, 1, len(t) + seg)
    for i in range(0, len(t), seg):
        fc = f[min(i, len(f) - 1)]
        chunk = band(noise[i:i + seg * 2], fc * 0.7, fc * 1.4)[:min(seg, len(t) - i)]
        w = np.hanning(len(chunk) * 2)[:len(chunk)] if i == 0 else 1.0
        air[i:i + len(chunk)] += chunk * w
    vol = (0.08 + 0.92 * k ** 1.6) * smooth_curve([(0, 0.0), (0.12, 1.0), (D, 1.0)], D)
    y = (tone * 0.8 + air * 0.5) * vol
    return band(y, 300, 9000)


# ---------------- alerta (três bipes) ----------------
def alerta():
    D = 1.05
    t = t_axis(D)
    y = np.zeros_like(t)
    for i, at in enumerate([0.0, 0.3, 0.6]):
        m = (t >= at) & (t < at + 0.2)
        tt = t[m] - at
        env = np.minimum(1, tt / 0.006) * np.minimum(1, (0.2 - tt) / 0.03)
        fr = 1180 if i < 2 else 1480
        y[m] += env * (np.sin(2 * np.pi * fr * tt) + 0.35 * np.sin(2 * np.pi * fr * 2 * tt) + 0.12 * np.sin(2 * np.pi * fr * 3 * tt))
    y = echo(y, [(0.08, 0.25, 3500), (0.17, 0.12, 2500)])
    return band(y, 300, 8000)


if __name__ == "__main__":
    save("sirene", sirene(), 0.85)
    save("bomba_assobio", assobio(), 0.85)
    save("zona_alerta", alerta(), 0.8)
