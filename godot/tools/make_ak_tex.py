## Textura de detalhe da madeira da AK do Deadzone (repete sem emenda), feita aqui com numpy:
##   akdz_w.png: R = fibras compridas ao longo do veio, G = poros (risquinhos ao longo do veio),
##               B = ondulação lenta (entorta os anéis), A = variação média de tom (manchas e "chamas")
## No shader o eixo x da textura fica ao longo do veio da madeira.
## uso: python3 tools/make_ak_tex.py
import os
import numpy as np
from PIL import Image

N = 256
rng = np.random.default_rng(20261209)
fx = np.fft.fftfreq(N)[None, :]
fy = np.fft.fftfreq(N)[:, None]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "weapons")


def noise(cx, cy):
    """ruído periódico com detalhe até cx ciclos/pixel ao longo do veio (x) e cy através (y)"""
    F = np.fft.fft2(rng.standard_normal((N, N)))
    filt = np.exp(-(fx / cx) ** 2 - (fy / cy) ** 2)
    out = np.real(np.fft.ifft2(F * filt))
    out -= out.mean()
    return out / (out.std() + 1e-9)


def blur_aniso(img, sx, sy):
    g = np.exp(-2.0 * (np.pi ** 2) * ((sx * fx) ** 2 + (sy * fy) ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(img) * g))


# fibras: riscas longas e finas ao longo do veio, com duas escalas
fib = 0.65 * noise(0.010, 0.20) + 0.35 * noise(0.025, 0.42)
fib = np.clip(0.5 + 0.2 * fib, 0.0, 1.0)

# poros: risquinhos curtos espalhados (escuros na madeira), mais juntos em faixas
band = 0.5 + 0.5 * np.tanh(noise(0.004, 0.05) * 1.2)
imp = np.zeros((N, N))
for _ in range(1700):
    y, x = rng.integers(0, N, 2)
    if rng.random() < 0.35 + 0.65 * band[y, x]:
        imp[y, x] += rng.uniform(0.6, 1.4)
pore = blur_aniso(imp, 4.2, 0.5)
pore = np.clip(pore / np.percentile(pore, 99.7), 0.0, 1.0) ** 0.8

# ondulação lenta dos anéis
warp = np.clip(0.5 + 0.24 * noise(0.006, 0.012), 0.0, 1.0)

# tom: manchas médias e faixas leves através do veio ("chamas" da madeira)
flame = noise(0.03, 0.006)
tone = np.clip(0.5 + 0.16 * noise(0.02, 0.05) + 0.12 * flame, 0.0, 1.0)

tex = np.dstack([fib, pore, warp, tone])
Image.fromarray((tex * 255.0 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "akdz_w.png"))
print("ok", tex.shape, [round(float(tex[..., k].mean()), 3) for k in range(4)])
