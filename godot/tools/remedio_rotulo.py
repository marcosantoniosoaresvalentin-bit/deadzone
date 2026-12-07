"""Rótulo do frasco de remédio: recorta a frente (REMÉDIO) e o lado da composição da lateral desenrolada pelo
tools/build_remedio.gd (passo "fotos") e salva em assets/items/remedio_rotulo.png. O resto do rótulo (atrás)
fica de fora: ali o frasco é vidro transparente e dá para ver os comprimidos.
uso: python3 tools/remedio_rotulo.py <pasta das fotos>
"""
import sys, os, json
from PIL import Image

A0, A1 = -7.5, 142.5          # ângulos do rótulo (graus, em volta do eixo; a frente "REMÉDIO" fica em +90)
ROW0, ROW1 = 376, 906         # linhas da foto (de 1024): da faixa vermelha de cima até a borda de baixo do rótulo

d = sys.argv[1]
im = Image.open(os.path.join(d, "lado.png")).convert("RGB")
W, H = im.size
x0 = (A0 + 180.0) / 360.0 * W
x1 = (A1 + 180.0) / 360.0 * W
r0 = ROW0 * H / 1024.0
r1 = ROW1 * H / 1024.0
# a foto sai espelhada (o ângulo cresce para a esquerda de quem olha o rótulo): vira na horizontal
out = im.transform((1024, 640), Image.EXTENT, (x0, r0, x1, r1), Image.BICUBIC).transpose(Image.FLIP_LEFT_RIGHT)
dst = os.path.join(os.path.dirname(__file__), "..", "assets", "items", "remedio_rotulo.png")
out.save(os.path.abspath(dst))
m = json.load(open(os.path.join(d, "medidas.json")))
y0, y1 = m["y0"], m["y1"]
S = 0.072 / (y1 - y0)
ya = (y1 - ROW1 / 1024.0 * (y1 - y0) - y0) * S
yb = (y1 - ROW0 / 1024.0 * (y1 - y0) - y0) * S
print("rótulo salvo:", os.path.abspath(dst), "altura de %.5f a %.5f m" % (ya, yb))
