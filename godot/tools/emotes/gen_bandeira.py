# estampa da bandeira do gesto "Bandeira" (scripts/gesto_malhas.gd): campo vermelho com faixa preta na haste, a mira
# branca no meio e DEADZONE embaixo; trama do tecido e costura na borda. 512 x 320, feita em código.
import numpy as np, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
W, H = 512, 320
rng = np.random.default_rng(11)
y, x = np.mgrid[0:H, 0:W].astype(float)
# campo vermelho com vinheta leve
base = np.zeros((H, W, 3))
base[...] = (152, 16, 24)
v = 1.0 - 0.22 * (((x - W * 0.6) / W) ** 2 + ((y - H * 0.5) / H) ** 2) * 2.2
base *= v[..., None]
# faixa preta na haste com filete branco
hb = int(W * 0.2)
base[:, :hb] = (18, 18, 20)
base[:, hb:hb + 7] = (235, 235, 232)
img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8))
d = ImageDraw.Draw(img)
# mira: anel, quatro traços e o ponto
cx, cy, R = 312, 132, 72
d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=(245, 245, 240), width=12)
for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
    d.line([cx + dx * (R - 30), cy + dy * (R - 30), cx + dx * (R + 24), cy + dy * (R + 24)], fill=(245, 245, 240), width=10)
d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=(245, 245, 240))
# DEADZONE embaixo (espaçado)
f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 40)
txt = 'DEADZONE'
esp = 6
larg = sum(d.textlength(c, font=f) for c in txt) + esp * (len(txt) - 1)
px = cx - larg / 2
for c in txt:
    d.text((px, 236), c, font=f, fill=(245, 245, 240))
    px += d.textlength(c, font=f) + esp
# no meio da faixa preta: três divisas vermelhas
for i in range(3):
    yy = 96 + i * 46
    d.polygon([(22, yy), (hb // 2 + 2, yy + 26), (hb - 22, yy), (hb - 22, yy + 14), (hb // 2 + 2, yy + 40), (22, yy + 14)], fill=(170, 22, 30))
a = np.asarray(img).astype(float)
# trama do tecido: fios finos nos dois sentidos + ruído
trama = 1.0 + 0.035 * np.sin(x * 2.1) * np.sin(y * 2.1) + 0.02 * rng.standard_normal((H, W))
a *= trama[..., None]
# costura na borda (linha mais escura a 6 px)
borda = np.zeros((H, W), bool)
borda[5:7, :] = True
borda[H - 7:H - 5, :] = True
borda[:, W - 7:W - 5] = True
a[borda] *= 0.55
img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.4))
img.save(sys.argv[1])
print('ok', img.size)
