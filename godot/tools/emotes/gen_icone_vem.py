# Gera assets/emotes/vem.png (256x256, fundo transparente) para o emote "Vem!": boneco branco chamando (vem_fonte.png)
# + arcos de movimento ao lado das mãos, simulando o gesto de chamar.
# Uso (na pasta godot/): python3 tools/emotes/gen_icone_vem.py
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

AQUI = os.path.dirname(os.path.abspath(__file__))
FONTE = os.path.join(AQUI, "vem_fonte.png")
SAIDA = os.path.join(AQUI, "..", "..", "assets", "emotes", "vem.png")

# (centro x, centro y, raio, ângulo inicial, ângulo final, espessura) em pixels da fonte (1254x1254); 0° = direita,
# -90° = cima. Dois arcos do lado de fora de cada mão.
ARCOS = [
    (818, 352, 78, -38, 38, 32), (818, 352, 114, -30, 30, 28),
    (450, 360, 112, 148, 212, 32), (450, 360, 150, 152, 208, 28),
]
CONTORNO = 7.0                      # borda cinza dos arcos (aparece quando passam por cima do corpo)
COR_CONTORNO = (118, 122, 130)
SOMBRA_RAIO = 14.0                  # sombra escura suave atrás do boneco (lê bem no botão amarelo da roda)
SOMBRA_DY = 8
SOMBRA_FORCA = 0.6
SOMBRA_COR = (16, 14, 24)
LADO = 256
MARGEM = 0.05


def mascara(size, arcos, extra=0.0, k=4):
    """Arcos afinando nas pontas, desenhados 4x maiores e reduzidos (borda lisa). Devolve 0..1."""
    w, h = size
    m = Image.new("L", (w * k, h * k), 0)
    d = ImageDraw.Draw(m)
    for cx, cy, r, a0, a1, esp in arcos:
        n = max(24, int(abs(a1 - a0) * r / 3))
        for i in range(n + 1):
            t = i / n
            a = math.radians(a0 + (a1 - a0) * t)
            x, y = cx + r * math.cos(a), cy + r * math.sin(a)
            rr = esp * (0.35 + 0.65 * math.sin(math.pi * t) ** 0.6) / 2 + extra
            d.ellipse([(x - rr) * k, (y - rr) * k, (x + rr) * k, (y + rr) * k], fill=255)
    return np.asarray(m.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255.0


def compoe():
    im = np.asarray(Image.open(FONTE).convert("RGBA")).astype(np.float32) / 255.0
    h, w = im.shape[:2]
    fora = mascara((w, h), ARCOS, CONTORNO)[..., None]
    dentro = mascara((w, h), ARCOS)[..., None]
    rgb, a = im[..., :3], im[..., 3:4]
    cor = np.array(COR_CONTORNO, np.float32)[None, None, :] / 255.0
    rgb = rgb * a * (1 - fora) + cor * fora          # pré-multiplicado
    a = a + fora * (1 - a)
    rgb = rgb * (1 - dentro) + dentro                 # arco branco por cima
    a = a + dentro * (1 - a)
    out = np.concatenate([np.where(a > 1e-4, rgb / np.maximum(a, 1e-4), 0.0), a], 2)
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def sombra(im):
    a = im.getchannel("A").filter(ImageFilter.GaussianBlur(SOMBRA_RAIO))
    desl = Image.new("L", im.size, 0)
    desl.paste(a, (0, SOMBRA_DY))
    desl = desl.point(lambda v: int(v * SOMBRA_FORCA + 0.5))
    fundo = Image.new("RGBA", im.size, SOMBRA_COR + (0,))
    fundo.putalpha(desl)
    return Image.alpha_composite(fundo, im)


def quadrado(im):
    a = np.asarray(im)[..., 3]
    ys, xs = np.nonzero(a > 8)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    lado = int(max(x1 - x0, y1 - y0) * (1 + 2 * MARGEM))
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    e, t = int(cx - lado / 2), int(cy - lado / 2)
    return im.crop((e, t, e + lado, t + lado)).convert("RGBa").resize((LADO, LADO), Image.LANCZOS).convert("RGBA")


if __name__ == "__main__":
    quadrado(sombra(compoe())).save(SAIDA, optimize=True)
    print("ok", os.path.normpath(SAIDA))
