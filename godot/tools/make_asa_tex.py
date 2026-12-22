"""Tecido da asa de planar (asa.gd), feito do zero em código: náilon grafite com trama ripstop, costuras das
nervuras (saem do sovaco / do meio das pernas em leque até a borda de trás), reforço escuro nas bordas presas no
braço e no corpo, uma faixa laranja perto da ponta e o debrum laranja na borda de trás (a que fica solta no vento).
  u (0..1) = do braço (0) até o corpo (1)  /  da perna esquerda (0) até a direita (1)
  v (0..1) = do sovaco ou do meio das pernas (0) até a borda de trás (1)
uso: python3 tools/make_asa_tex.py  ->  assets/asa/tecido.png (256 x 256)
"""
import os
import numpy as np
from PIL import Image

N = 256
rng = np.random.default_rng(7)
v, u = np.mgrid[0:N, 0:N].astype(np.float32) / (N - 1)

def hexc(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)], np.float32)

base = hexc("#2a2f37")
cel2 = hexc("#2f3540")
laranja = hexc("#ff6d12")
laranja_esc = hexc("#c9521a")
costura = hexc("#16191e")
linha = hexc("#5a6270")

img = np.zeros((N, N, 3), np.float32)
# células alternadas (6 gomos em leque)
cel = np.floor(u * 6).astype(int)
img[:] = base
img[(cel % 2) == 1] = cel2
# tecido: um pouco mais claro esticado perto da borda de trás, ruído fino da trama
img *= (0.92 + 0.12 * v)[..., None]
img *= (1.0 + rng.normal(0, 0.025, (N, N)))[..., None]
# ripstop: grade fina a cada 8 px
gx = (np.arange(N) % 8 == 0)
grid = gx[None, :] | gx[:, None]
img[grid] *= 1.09
# costuras das nervuras (u = k/6): linha escura de 2 px e o pesponto claro ao lado
for k in range(1, 6):
    c = int(round(k / 6 * (N - 1)))
    img[:, c - 1:c + 1] = costura
    pesp = (np.arange(N) // 4) % 2 == 0
    img[pesp, c + 2] = img[pesp, c + 2] * 0.4 + linha * 0.6
# reforço escuro nas bordas presas (braço / corpo)
borda = np.clip(1 - np.minimum(u, 1 - u) / 0.05, 0, 1)
img *= (1 - 0.35 * borda)[..., None]
# faixa laranja perto da ponta e o debrum laranja na borda de trás (com a costura escura em cima)
fx = (v > 0.775) & (v < 0.815)
img[fx] = laranja_esc * (0.95 + 0.05 * rng.random((fx.sum(), 1)))
deb = v > 0.93
img[deb] = laranja * (0.93 + 0.07 * rng.random((deb.sum(), 1)))
img[(v > 0.915) & (v <= 0.93)] = costura
pesp2 = ((np.arange(N) // 4) % 2 == 0)
row = int(0.955 * (N - 1))
img[row, pesp2] = img[row, pesp2] * 0.5 + np.array([1.0, 0.85, 0.7]) * 0.5
img = np.clip(img, 0, 1)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "asa", "tecido.png")
Image.fromarray((img * 255).astype(np.uint8)).save(out)
print("ok", os.path.abspath(out))
