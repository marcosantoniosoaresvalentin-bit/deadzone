"""Som da entrada "Portal" (entrada_portal.gd), feito do zero em código (síntese, nada gravado nem baixado).
Segue a linha do tempo do efeito (3,1 s):
  0,04  o rasgo de luz: estalo elétrico seco, chiado picotado e um zumbido agudo que sobe enquanto a linha cresce
  0,28  o portal abre: "vuuum" grave que incha com o tranco da abertura e um sopro de ar que passa
  0,74  redemoinho aberto: ronco grave pulsando, vento girando, brilho agudo e arcos elétricos na borda
  0,92  o personagem atravessa: "vump" grave com uma gota que desce de tom e um sopro curto
  1,95  o portal fecha: tudo é sugado (ruído subindo de tom e de volume, o ronco acelerando)
  2,23  vira uma linha e um ponto: assobio subindo
  2,38  estouro: baque grave, estalo brilhante e um acorde cintilante que fica no ar
uso: python3 tools/gen_som_portal.py  (precisa de numpy e do ffmpeg para gravar em .ogg)
"""
import os, sys, subprocess, tempfile, wave
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gen_sons_remedio as R
from gen_sons_remedio import SR, t_axis, band, modes, env_ad

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "entradas")
rng = np.random.default_rng(571)
R.rng = rng

D = 3.1
T_RASGO = 0.04
T_RASGADO = 0.28
T_ABERTO = 0.74
T_TOCA = 0.92
T_FECHA = 1.95
T_LINHA = 2.23
T_ESTOURO = 2.38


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


def vento(ruido, fc, larg=0.32, lo=110, hi=9000, nb=16):
    """ruído passando por um filtro cujo centro (fc, um valor por amostra) anda: o vento girando, a sucção"""
    out = np.zeros_like(ruido)
    lfc = np.log(np.maximum(fc, 1.0))
    for c in np.geomspace(lo, hi, nb):
        w = np.exp(-((np.log(c) - lfc) / larg) ** 2)
        out += band(ruido, c / 1.17, c * 1.17) * w
    return out


def picote(n, bloco, chance):
    """porta liga/desliga em blocos (estalos elétricos)"""
    return (rng.uniform(0, 1, n // bloco + 1) < chance).repeat(bloco)[:n].astype(float)


def portal():
    t = t_axis(D)
    n = len(t)
    y = np.zeros(n)
    ruido = rng.normal(0, 1, n)

    # 1) o rasgo: estalo seco + baque curto, chiado elétrico picotado e um zumbido agudo que sobe com a linha
    y += band(ruido, 2200, 12000) * env_ad(t, T_RASGO, 0.0008, 0.035) * 0.55
    y += grave(t, T_RASGO, 240, 80, 0.10, 0.45)
    chiado = band(rng.normal(0, 1, n), 1800, 9500) * picote(n, 170, 0.42)
    y += chiado * janela(t, T_RASGO, T_RASGADO + 0.08, 0.004, 0.08) * 0.34
    f = varre(t, 820, 2500, T_RASGO, T_RASGADO + 0.04, 0.85)
    ph = fase(f * (1 + 0.012 * np.sin(2 * np.pi * 47 * t)))
    y += (np.sin(ph) + 0.35 * np.sin(2 * ph)) * janela(t, T_RASGO + 0.01, T_RASGADO + 0.1, 0.03, 0.1) * 0.1

    # 2) o portal abre: "vuuum" grave (onda cheia de harmônicos subindo de tom) que incha no tranco da abertura
    # (o mesmo ronco segue aberto e, quando o portal fecha, sobe de tom acelerando até o estouro)
    kf = np.clip((t - T_FECHA) / (T_ESTOURO - T_FECHA), 0, 1)
    f = np.where(t < T_FECHA, varre(t, 42, 92, T_RASGADO, T_ABERTO, 0.7), varre(t, 92, 300, T_FECHA, T_ESTOURO, 1.7))
    ph = fase(f)
    serra = sum(np.sin(k * ph) / k for k in range(1, 11))
    tranco = 1 + 0.9 * np.exp(-((t - (T_RASGADO + 0.2)) / 0.11) ** 2)
    y += band(serra, 38, 1500) * janela(t, T_RASGADO, T_ESTOURO, 0.1, 0.006) * tranco * (1 + 0.8 * kf) * 0.2
    # sopro de ar que passa: o filtro sobe rápido e volta
    fc = 260 + 2600 * np.exp(-((t - (T_RASGADO + 0.17)) / 0.13) ** 2)
    y += vento(ruido, fc) * janela(t, T_RASGADO - 0.02, T_ABERTO + 0.1, 0.08, 0.25) * 0.5
    y += grave(t, T_RASGADO + 0.02, 120, 40, 0.35, 0.7)

    # 3) redemoinho aberto: ronco grave pulsando, vento girando em volta, brilho agudo e arcos elétricos
    env_r = janela(t, T_RASGADO + 0.15, T_FECHA + 0.22, 0.3, 0.25)   # continua um pouco enquanto a sucção cresce
    giro = 2 * np.pi * np.cumsum(0.9 + 0.0 * t) / SR       # uma volta por ~1,1 s
    oscila = 1 + 0.018 * np.sin(2 * np.pi * 0.8 * t)
    ph = fase(55 * oscila)
    ronco = np.sin(ph) + 0.6 * np.sin(2 * ph + 0.4) + 0.25 * np.sin(3 * ph + 1.1)
    pulso = 0.7 + 0.3 * np.sin(2 * np.pi * 3.1 * t) ** 2
    y += ronco * env_r * pulso * 0.19
    fc = 650 * np.exp(0.85 * np.sin(giro))                  # o vento dá voltas: grave, agudo, grave...
    y += vento(rng.normal(0, 1, n), fc, 0.4) * env_r * (0.75 + 0.25 * np.sin(giro + 1.0)) * 0.42
    brilho = np.zeros(n)
    for i, f0 in enumerate([1568.0, 1975.5, 2349.3, 3136.0]):
        for det in (-0.005, 0.005):
            brilho += np.sin(2 * np.pi * f0 * (1 + det) * t + rng.uniform(0, 6.28)) * (1.0 - 0.18 * i)
    y += brilho * (0.55 + 0.45 * np.sin(2 * np.pi * 5.3 * t) ** 2) * env_r * 0.011
    arco = band(rng.normal(0, 1, n), 2400, 9000)
    at = T_ABERTO - 0.05
    while at < T_FECHA - 0.05:
        dur = rng.uniform(0.02, 0.07)
        m = janela(t, at, at + dur, 0.002, 0.012) * picote(n, 90, 0.6)
        y += arco * m * rng.uniform(0.12, 0.24)
        at += rng.uniform(0.09, 0.22)

    # 4) o personagem atravessa: "vump" grave, uma gota que desce de tom (a superfície mexendo) e um sopro curto
    y += grave(t, T_TOCA, 150, 46, 0.3, 0.85)
    f = varre(t, 760, 230, T_TOCA, T_TOCA + 0.16, 0.6) * (1 + 0.02 * np.sin(2 * np.pi * 28 * t))
    y += np.sin(fase(f)) * janela(t, T_TOCA, T_TOCA + 0.2, 0.006, 0.07) * 0.16
    fc = 2200 * np.exp(-np.clip(t - T_TOCA, 0, None) / 0.18) + 300
    y += vento(ruido, fc, 0.35) * env_ad(t, T_TOCA, 0.03, 0.18) * 0.55
    for _ in range(8):
        a0 = rng.uniform(T_TOCA, T_TOCA + 0.5)
        fz = rng.uniform(3000, 6200)
        y += modes(D, a0, [fz, fz * 1.51], [0.07, 0.04], [0.04, 0.02])

    # 5) o portal fecha: tudo é sugado (o filtro do ruído sobe e o volume cresce), o ronco acelera e sobe de tom
    k = np.clip((t - T_FECHA) / (T_ESTOURO - T_FECHA), 0, 1)
    suga = (0.22 + 0.78 * k ** 1.8) * np.clip((t - T_FECHA) / 0.06, 0, 1) * (t < T_ESTOURO)
    fc = varre(t, 300, 7000, T_FECHA, T_ESTOURO, 1.6)
    y += vento(rng.normal(0, 1, n), fc, 0.3) * suga * 0.95
    ph = fase(varre(t, 55, 230, T_FECHA, T_ESTOURO, 1.8))
    trem = 0.6 + 0.4 * np.sin(fase(varre(t, 3.0, 22.0, T_FECHA, T_ESTOURO, 1.4))) ** 2
    y += (np.sin(ph) + 0.5 * np.sin(2 * ph)) * janela(t, T_FECHA, T_ESTOURO, 0.05, 0.005) * trem * (0.4 + 0.6 * k) * 0.22
    f = varre(t, 1900, 5200, T_LINHA, T_ESTOURO, 1.3)
    y += np.sin(fase(f)) * janela(t, T_LINHA, T_ESTOURO, 0.06, 0.004) * 0.07

    # 6) estouro: baque grave, estalo brilhante, sopro saindo e um acorde cintilante que fica no ar
    y += grave(t, T_ESTOURO, 115, 36, 0.42, 1.15)
    y += band(ruido, 40, 900) * env_ad(t, T_ESTOURO, 0.002, 0.12) * 0.55
    y += band(ruido, 2800, 13000) * env_ad(t, T_ESTOURO, 0.001, 0.09) * 0.32
    y += vento(rng.normal(0, 1, n), 5200 * np.exp(-np.clip(t - T_ESTOURO, 0, None) / 0.12) + 400, 0.4) \
        * env_ad(t, T_ESTOURO, 0.004, 0.22) * 0.3
    notas = [659.25, 830.61, 987.77, 1318.51, 1661.22, 1975.53]
    for i, fn in enumerate(notas):
        a0 = T_ESTOURO + 0.008 + 0.028 * i
        for h, ah, dh in [(1.0, 1.0, 1.0), (2.76, 0.28, 0.4), (5.4, 0.1, 0.2)]:
            for det in (-0.004, 0.004):
                fr = fn * h * (1 + det)
                tt = np.clip(t - a0, 0, None)
                env = np.where(t < a0, 0, (1 - np.exp(-tt / 0.01)) * np.exp(-tt / (0.55 * dh)))
                y += np.sin(2 * np.pi * fr * tt + rng.uniform(0, 6.28)) * env * ah * 0.055 * (1.0 - i * 0.08)
    for _ in range(16):
        a0 = rng.uniform(T_ESTOURO + 0.03, D - 0.25)
        fz = rng.uniform(3400, 7800)
        y += modes(D, a0, [fz, fz * 1.5], [0.04, 0.025], [0.03 * (D - a0), 0.017 * (D - a0)])
    return sala(y, 0.55, 0.3)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    save("portal", portal(), 0.92)
