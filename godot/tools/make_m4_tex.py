## Texturas de detalhe da M4 do Deadzone (repetem sem emenda, 1 quadro = 5 cm da arma), feitas aqui com numpy:
##   m4dz_n.png: RG = relevo fino do metal anodizado, BA = pontilhado do punho e dos painéis da coronha
##   m4dz_v.png: R = manchas, G = onde a quina gasta, B = variação da rugosidade, A = riscos finos
## uso: python3 tools/make_m4_tex.py
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 256
rng = np.random.default_rng(20261208)
fx = np.fft.fftfreq(N)[:, None]
fy = np.fft.fftfreq(N)[None, :]
fr = np.sqrt(fx * fx + fy * fy)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "weapons")


def noise(cut, hp=0.0):
    F = np.fft.fft2(rng.standard_normal((N, N)))
    filt = np.exp(-(fr / cut) ** 2)
    if hp:
        filt *= 1.0 - np.exp(-(fr / hp) ** 2)
    out = np.real(np.fft.ifft2(F * filt))
    out -= out.mean()
    return out / (out.std() + 1e-9)


def blur_periodic(img, sigma):
    g = np.exp(-2.0 * (np.pi * sigma * fr) ** 2)
    return np.real(np.fft.ifft2(np.fft.fft2(img) * g))


def normal_xy(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    n = np.dstack([-dx * k, dy * k, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5


# relevo fino do anodizado (casca de laranja bem leve + granulado)
grain = 0.5 * noise(0.22) + 0.5 * noise(0.45)
gx, gy = normal_xy(grain, 0.16)

# pontilhado: bolinhas espalhadas (sem emenda) com tamanhos variados
imp = np.zeros((N, N))
for _ in range(1100):
    y, x = rng.integers(0, N, 2)
    imp[y, x] += rng.uniform(0.7, 1.3)
stip = blur_periodic(imp, 2.3)
stip = stip / stip.max()
stip = np.sqrt(np.clip(stip, 0, 1)) + 0.15 * noise(0.2)
sx, sy = normal_xy(stip, 1.6)

tex_n = np.dstack([gx, gy, sx, sy])
Image.fromarray((np.clip(tex_n, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "m4dz_n.png"))

# manchas, desgaste e rugosidade
smudge = np.clip(0.5 + 0.2 * noise(0.025) + 0.08 * noise(0.12), 0, 1)
wear = np.clip(0.5 + 0.2 * (0.6 * noise(0.06) + 0.4 * noise(0.22)), 0, 1)
rough = np.clip(0.5 + 0.18 * noise(0.04) + 0.06 * noise(0.25), 0, 1)

# riscos finos: traços retos claros, desenhados em 4x e reduzidos (sem emenda: repete nos vizinhos)
S = 4
im = Image.new("L", (N * S, N * S), 0)
dr = ImageDraw.Draw(im)
for _ in range(34):
    x0, y0 = rng.uniform(0, N * S, 2)
    ang = rng.uniform(0, np.pi)
    ln = rng.uniform(25, 110) * S
    x1, y1 = x0 + np.cos(ang) * ln, y0 + np.sin(ang) * ln
    c = int(rng.uniform(90, 230))
    for ox in (-N * S, 0, N * S):
        for oy in (-N * S, 0, N * S):
            dr.line([(x0 + ox, y0 + oy), (x1 + ox, y1 + oy)], fill=c, width=S)
scr = np.asarray(im.resize((N, N), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.4)), dtype=np.float64) / 255.0

tex_v = np.dstack([smudge, wear, rough, np.clip(scr, 0, 1)])
Image.fromarray((tex_v * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "m4dz_v.png"))
print("ok", tex_n.shape, tex_v.shape)
