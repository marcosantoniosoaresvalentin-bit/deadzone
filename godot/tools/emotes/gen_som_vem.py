# som do emote "Vem!" feito em código: roupa mexendo quando os braços sobem/abrem/descem e um "tsc tsc" (estalo de
# língua) junto com o balançar da cabeça. 3,6 s, mono, 44,1 kHz.
import numpy as np, wave, sys
from scipy.signal import butter, sosfilt
SR = 44100
L = 3.6
rng = np.random.default_rng(7)
out = np.zeros(int(SR * L))

def bp(x, lo, hi, o=4):
    return sosfilt(butter(o, [lo, hi], btype='band', fs=SR, output='sos'), x)

def hp(x, f, o=4):
    return sosfilt(butter(o, f, btype='high', fs=SR, output='sos'), x)

def add(t0, sig):
    i = int(t0 * SR)
    n = min(len(sig), len(out) - i)
    out[i:i + n] += sig[:n]

def roupa(dur, lvl, lo=350, hi=2600):
    # tecido roçando: ruído em faixa com grãos irregulares e envelope suave
    n = int(dur * SR)
    x = bp(rng.standard_normal(n), lo, hi)
    t = np.linspace(0, 1, n)
    env = np.sin(np.pi * t) ** 1.5
    grains = np.convolve(np.abs(rng.standard_normal(n)) ** 3, np.hanning(int(0.012 * SR)), 'same')
    grains /= grains.max() + 1e-9
    x *= env * (0.35 + 0.65 * grains)
    return x / (np.abs(x).max() + 1e-9) * lvl

def tsc(lvl):
    # estalo de língua: clique curto e seco (2-7 kHz) seguido de um "s" que some rápido
    n = int(0.11 * SR)
    t = np.arange(n) / SR
    clk = bp(rng.standard_normal(n), 1800, 7000) * np.exp(-t / 0.0035)
    s = hp(rng.standard_normal(n), 4200) * np.clip((t - 0.006) / 0.006, 0, 1) * np.exp(-np.clip(t - 0.012, 0, None) / 0.028)
    x = clk / (np.abs(clk).max() + 1e-9) + 0.38 * s / (np.abs(s).max() + 1e-9)
    return x / (np.abs(x).max() + 1e-9) * lvl

add(0.05, roupa(0.42, 0.20))                 # braço direito sobe
add(0.62, roupa(0.16, 0.07, 500, 3000))      # dedos chamando (bem leve)
add(1.02, roupa(0.16, 0.07, 500, 3000))
add(1.42, roupa(0.34, 0.18))                 # a esquerda junta
add(1.72, roupa(0.2, 0.11))                  # as duas mãos chamam
add(2.12, roupa(0.2, 0.11))
add(2.48, roupa(0.36, 0.22, 300, 2400))      # abre os braços
add(2.70, tsc(0.55))                         # tsc
add(2.90, tsc(0.5))                          # tsc
add(3.22, roupa(0.36, 0.17))                 # braços descem
# fim sem estalo
fade = int(0.03 * SR)
out[-fade:] *= np.linspace(1, 0, fade)
pk = np.abs(out).max()
out = out / pk * 0.6                         # pico em -4,4 dBFS
w = wave.open(sys.argv[1], 'wb')
w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
w.writeframes((out * 32767).astype(np.int16).tobytes())
w.close()
print('ok', len(out) / SR, 's')
