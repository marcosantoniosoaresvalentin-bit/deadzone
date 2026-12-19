# Imagem de abertura do Android (assets/splash.png: a primeira coisa que aparece ao abrir o jogo, enquanto o motor
# liga). É a arte do carregamento (assets/ui/load0.jpg) com uma sombra oval no meio e o logo grande
# (assets/ui/logo_abertura.png) em cima dela. O projeto mostra a imagem "Cobrindo" a tela (boot_splash/stretch_mode=4),
# como a arte das telas de carregamento. A tela seguinte (scripts/boot.gd) começa desenhando exatamente isto e o logo
# desce para o canto de baixo, onde ele fica no carregamento do jogo: os números abaixo são os MESMOS de boot.gd
# (AB_LOGO, AB_SOMBRA_C, AB_SOMBRA_R, AB_SOMBRA). Rodar de novo sempre que a arte ou o logo mudarem:
#   cd godot && python3 -B tools/gen_abertura.py
import numpy as np
from PIL import Image

ARTE = "assets/ui/load0.jpg"
LOGO = "assets/ui/logo_abertura.png"
SAI = "assets/splash.png"

AB_LOGO = (576, 249, 768, 228)                 # x, y, largura, altura do logo (pixels da arte, 1920x864)
AB_SOMBRA_C = (960.0, 363.0)                   # centro da sombra oval
AB_SOMBRA_R = (660.0, 250.0)                   # raios da sombra oval
AB_SOMBRA = [(0.0, 0.46), (0.4, 0.38), (0.72, 0.16), (1.0, 0.0)]   # (distância 0..1 do centro, opacidade do preto)


def premult_resize(im, size):
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    pm = a.copy()
    pm[..., :3] *= pm[..., 3:4]
    ch = [np.asarray(Image.fromarray(pm[..., c]).resize(size, Image.LANCZOS)) for c in range(4)]
    return np.clip(np.stack(ch, -1), 0.0, 1.0)      # pré-multiplicado


arte = Image.open(ARTE).convert("RGB")
assert arte.size == (1920, 864), arte.size
img = np.asarray(arte).astype(np.float32) / 255.0
h, w = img.shape[:2]
# sombra oval (preto com opacidade pela distância; igual ao GradientTexture2D radial de boot.gd)
ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
d = np.sqrt(((xs + 0.5 - AB_SOMBRA_C[0]) / AB_SOMBRA_R[0]) ** 2 + ((ys + 0.5 - AB_SOMBRA_C[1]) / AB_SOMBRA_R[1]) ** 2)
al = np.interp(d, [p[0] for p in AB_SOMBRA], [p[1] for p in AB_SOMBRA], right=0.0)
img = img * (1.0 - al[..., None])
# logo
x, y, lw, lh = AB_LOGO
lg = premult_resize(Image.open(LOGO), (lw, lh))
reg = img[y:y + lh, x:x + lw]
img[y:y + lh, x:x + lw] = lg[..., :3] + reg * (1.0 - lg[..., 3:4])
out = Image.fromarray((np.clip(img, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGB")
out.save(SAI, optimize=True)
print(SAI, out.size)
