"""Som da entrada "Teletransporte" (entrada_tele.gd), feito do zero em código (síntese, nada gravado nem baixado).
Segue a linha do tempo do efeito (2,95 s):
  0,00  raio caindo do céu: zumbido que desce de tom + vento cortando
  0,28  impacto no chão: baque grave, estalos elétricos e um "ping" de metal
  0,28  feixe abrindo: "vuuum" que cresce
  0,55  holograma montando dos pés à cabeça: zumbido de energia, brilho que sobe de tom tremendo e bipes digitais
  1,90  falha do holograma: o som picota
  2,02  vira de verdade: subida de ruído, estouro grave e acorde brilhante que fica no ar
uso: python3 tools/gen_som_teleporte.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import os, sys, subprocess, tempfile, wave
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gen_sons_remedio as R
from gen_sons_remedio import SR, t_axis, band, modes, env_ad

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "entradas")
rng = np.random.default_rng(568)
R.rng = rng

D = 2.95
T_IMPACTO = 0.28
T_ABERTO = 0.55
T_MONTADO = 1.9
T_CLARAO = 2.02


def save(name, y, peak=0.9):
    y = y - np.mean(y)
    fade = min(len(y), int(0.03 * SR))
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


def sala(y, tam=0.5, mix=0.25):
    """eco curto e abafado para não soar seco"""
    n = int(tam * SR)
    ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / (n * 0.25))
    ir = band(ir, 150, 6000)
    ir[0] = 0
    w = np.convolve(y, ir)[: len(y)]
    w = w / (np.max(np.abs(w)) + 1e-9) * np.max(np.abs(y))
    return y + w * mix


def janela(t, a, b, sa=0.01, sb=0.01):
    """1 entre a e b, com bordas suaves"""
    return np.clip((t - a) / sa, 0, 1) * np.clip((b - t) / sb, 0, 1)


def varre(t, f0, f1, a, b, curva=1.0):
    """frequência que vai de f0 a f1 entre a e b (exponencial)"""
    k = np.clip((t - a) / (b - a), 0, 1) ** curva
    return f0 * (f1 / f0) ** k


def fase(f):
    return 2 * np.pi * np.cumsum(f) / SR


def grave(t, at, f0, f1, tau, a):
    y = np.zeros_like(t)
    m = t >= at
    tt = t[m] - at
    f = f1 + (f0 - f1) * np.exp(-tt / 0.07)
    y[m] = a * np.sin(fase(f)) * (1 - np.exp(-tt / 0.002)) * np.exp(-tt / tau)
    return y


def teleporte():
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    ruido = rng.normal(0, 1, n)

    # 1) raio caindo: zumbido que desce de tom (com o 2º harmônico e um tremido rápido) + vento cortando
    f = varre(t, 2600, 260, 0.0, T_IMPACTO, 0.8)
    trem = 1 + 0.012 * np.sin(2 * np.pi * 38 * t)
    ph = fase(f * trem)
    cresce = np.clip(t / T_IMPACTO, 0, 1) ** 1.6
    env = cresce * janela(t, -1, T_IMPACTO + 0.02, 0.01, 0.03)
    y += (np.sin(ph) * 0.5 + np.sin(2 * ph) * 0.18 + np.sign(np.sin(ph)) * 0.05) * env * 0.55
    for k in range(6):
        c = 5200 * (0.7 ** k)
        at = T_IMPACTO * (k / 6.0)
        y += band(ruido, c * 0.7, c * 1.3) * np.exp(-((t - at - 0.03) / 0.045) ** 2) * 0.10 * (0.5 + k / 10)

    # 2) impacto: baque grave, estalos elétricos e ping de metal
    y += grave(t, T_IMPACTO, 130, 42, 0.32, 1.0)
    y += band(ruido, 50, 700) * env_ad(t, T_IMPACTO, 0.002, 0.09) * 0.55
    estalo = band(rng.normal(0, 1, n), 2500, 9000)
    porta = (rng.uniform(0, 1, n // 220 + 1) > 0.55).repeat(220)[:n]
    y += estalo * porta * env_ad(t, T_IMPACTO, 0.001, 0.12) * 0.42
    y += modes(D, T_IMPACTO + 0.004, [1460, 2290, 3410], [0.18, 0.12, 0.08], [0.10, 0.06, 0.035])

    # 3) feixe abrindo: "vuuum" que cresce (onda com harmônicos passando por um filtro que abre)
    f = varre(t, 120, 210, T_IMPACTO, T_ABERTO + 0.25, 1.0)
    ph = fase(f)
    serra = sum(np.sin(k * ph) / k for k in range(1, 9))
    env = janela(t, T_IMPACTO + 0.02, T_MONTADO, 0.18, 0.15)
    y += band(serra, 80, 1800) * env * 0.16

    # 4) montando: zumbido de energia grave, brilho subindo de tom tremendo e bipes digitais
    hum = np.sin(2 * np.pi * 110 * t) + 0.5 * np.sin(2 * np.pi * 220.7 * t) + 0.25 * np.sin(2 * np.pi * 331 * t)
    env_m = janela(t, T_ABERTO - 0.1, T_CLARAO + 0.05, 0.2, 0.05)
    y += hum * env_m * 0.07
    brilho = np.zeros(n)
    for i, (f0, f1) in enumerate([(480, 1320), (604, 1660), (720, 1980), (962, 2640)]):
        for det in (-0.006, 0.006):
            f = varre(t, f0, f1, T_ABERTO, T_MONTADO, 0.9) * (1 + det)
            brilho += np.sin(fase(f) + rng.uniform(0, 6.28)) * (0.9 - 0.15 * i)
    tremido = 0.55 + 0.45 * np.sin(2 * np.pi * 21 * t) ** 2
    sobe = np.clip((t - T_ABERTO) / (T_MONTADO - T_ABERTO), 0, 1)
    env_b = janela(t, T_ABERTO, T_CLARAO, 0.25, 0.02) * (0.4 + 0.6 * sobe)
    # falha do holograma: picota entre o montado e o clarão
    pic = np.ones(n)
    m = (t > T_MONTADO) & (t < T_CLARAO)
    pic[m] = (np.sin(2 * np.pi * 26 * (t[m] - T_MONTADO)) > 0).astype(float)
    y += brilho * tremido * env_b * pic * 0.05
    for _ in range(34):
        at = rng.uniform(T_ABERTO, T_MONTADO)
        fb = rng.choice([1760, 2350, 2960, 3520, 4400])
        dur = rng.uniform(0.012, 0.03)
        tt = t - at
        mb = (tt >= 0) & (tt < dur)
        y[mb] += np.sign(np.sin(2 * np.pi * fb * tt[mb])) * 0.035 * (0.5 + (at - T_ABERTO))
    for _ in range(3):
        at = rng.uniform(T_MONTADO, T_CLARAO - 0.02)
        tt = t - at
        mb = (tt >= 0) & (tt < 0.025)
        y[mb] += np.round(np.sin(2 * np.pi * 900 * tt[mb]) * 3) / 3 * 0.12

    # 5) vira de verdade: ruído subindo até o clarão, estouro grave e acorde brilhante
    sobe_r = np.clip((t - (T_CLARAO - 0.35)) / 0.35, 0, 1) ** 2.5 * (t < T_CLARAO)
    for k in range(8):
        c = 700 * (1.35 ** k)
        y += band(ruido, c * 0.8, c * 1.25) * sobe_r * 0.05
    y += grave(t, T_CLARAO, 105, 36, 0.45, 1.05)
    y += band(ruido, 40, 900) * env_ad(t, T_CLARAO, 0.003, 0.14) * 0.5
    y += band(ruido, 3000, 12000) * env_ad(t, T_CLARAO, 0.002, 0.25) * 0.16
    notas = [587.33, 739.99, 880.0, 1174.66, 1479.98, 1760.0]
    for i, fn in enumerate(notas):
        at = T_CLARAO + 0.006 + 0.022 * i
        for h, ah, dh in [(1.0, 1.0, 1.0), (2.76, 0.3, 0.4), (5.4, 0.12, 0.22)]:
            for det in (-0.004, 0.004):
                fr = fn * h * (1 + det)
                tt = np.clip(t - at, 0, None)
                env = np.where(t < at, 0, (1 - np.exp(-tt / 0.01)) * np.exp(-tt / (0.75 * dh)))
                y += np.sin(2 * np.pi * fr * tt + rng.uniform(0, 6.28)) * env * ah * 0.06 * (1.0 - i * 0.07)
    for _ in range(18):
        at = rng.uniform(T_CLARAO, D - 0.3)
        fz = rng.uniform(3200, 7500)
        y += modes(D, at, [fz, fz * 1.5], [0.035, 0.02], [0.035 * (D - at), 0.02 * (D - at)])
    return sala(y, 0.55, 0.28)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    save("teleporte", teleporte(), 0.92)
