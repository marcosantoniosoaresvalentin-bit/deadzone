"""assobio do vento do Mortal no Ar (a águia dá uma volta inteira no ar): ruído filtrado numa banda que sobe e desce
(o ar passando pelas penas), com um 'vupt' grave das asas no começo. Procedural (numpy/scipy), sem música."""
import numpy as np, scipy.signal as ss, subprocess, sys
SR = 44100
rng = np.random.default_rng(7)
D = 0.82
n = int(SR * D)
t = np.arange(n) / SR
# camada principal: ruído com banda que sobe e desce (STFT com uma janela gaussiana em log-frequência)
x = rng.standard_normal(n)
f, tt, Z = ss.stft(x, SR, nperseg=1024, noverlap=768)
def fc_at(tc):
    u = np.clip(tc / D, 0, 1)
    return 300 * (1 - u) ** 2 + 1050 * 2 * u * (1 - u) * 1.15 + 420 * u ** 2
lf = np.log(np.maximum(f, 20))
for j, tc in enumerate(tt):
    fc = fc_at(tc)
    bw = 0.42 + 0.18 * np.sin(np.pi * np.clip(tc / D, 0, 1))
    g = np.exp(-0.5 * ((lf - np.log(fc)) / bw) ** 2)
    Z[:, j] *= g
_, y = ss.istft(Z, SR, nperseg=1024, noverlap=768)
y = y[:n]
# segunda camada mais aguda e fraca (o chiado das pontas das penas)
x2 = rng.standard_normal(n)
f, tt, Z2 = ss.stft(x2, SR, nperseg=512, noverlap=384)
for j, tc in enumerate(tt):
    fc = fc_at(tc) * 2.0
    g = np.exp(-0.5 * ((lf[:len(f)] if len(lf) == len(f) else np.log(np.maximum(f, 20))) - np.log(fc)) ** 2 / 0.35 ** 2)
    Z2[:, j] *= g
_, y2 = ss.istft(Z2, SR, nperseg=512, noverlap=384)
y2 = y2[:n]
# envelope: sobe curvo até ~0,42 s e cai
u = t / D
env = np.where(u < 0.5, np.sin(np.pi * u) ** 1.6, np.sin(np.pi * u) ** 1.1)
env *= np.clip(t / 0.03, 0, 1) * np.clip((D - t) / 0.06, 0, 1)
y = y / (np.abs(y).max() + 1e-9) * env + 0.14 * y2 / (np.abs(y2).max() + 1e-9) * env ** 1.5
# 'vupt' das asas no começo (o empurrão de ar quando recolhe as asas): seno grave que cai + ruído grave
w = np.zeros(n)
k = t < 0.16
ph = 2 * np.pi * np.cumsum(np.where(k, 95 - 35 * t / 0.16, 0)) / SR
w[k] = np.sin(ph[k]) * np.exp(-t[k] / 0.045) * np.clip(t[k] / 0.004, 0, 1)
b, a = ss.butter(2, 260 / (SR / 2))
w += 0.6 * ss.lfilter(b, a, rng.standard_normal(n)) * np.exp(-t / 0.05) * (t < 0.2)
y = y + 0.55 * w / (np.abs(w).max() + 1e-9)
y = y / np.abs(y).max() * 0.70
wav = sys.argv[1] if len(sys.argv) > 1 else 'ag_mortal.wav'
import wave
with wave.open(wav, 'wb') as fh:
    fh.setnchannels(1); fh.setsampwidth(2); fh.setframerate(SR)
    fh.writeframes((y * 32767).astype(np.int16).tobytes())
print('ok', wav, round(D, 2), 's')
