# Ferramenta (não vai no jogo): monta as texturas da árvore leve.
#  folhas.png (1024, com transparência): [0..512, 0..512] e [0..512, 512..1024] = dois tufos de folhas desenhados aqui
#  com as cores das folhas da árvore original; [512.., 0..512] = foto da árvore de frente; [512.., 512..] = de lado.
#  casca.png: a textura original reduzida (o tronco usa as UVs originais).
# uso: python3 tools/arvore_atlas.py <pasta com imp_frente.png/imp_lado.png> <textura albedo original> <saída>
import numpy as np, sys, os, math
from PIL import Image, ImageDraw, ImageFilter
Image.MAX_IMAGE_PIXELS = None
D, TEX, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
alb = Image.open(TEX).convert('RGB')
small = np.asarray(alb.resize((512, 512))).astype(np.float32) / 255
px = small.reshape(-1, 3)
leafpx = px[(px[:, 1] > px[:, 0] * 1.12) & (px[:, 1] > px[:, 2] * 1.25)]
rng = np.random.default_rng(11)

def tuft(seed):
    r = np.random.default_rng(seed)
    S = 1024                        # desenha em 2x e reduz (bordas lisas)
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    n = 1300
    pts = []
    for i in range(n):
        # mais folhas no meio, contorno irregular (vários "lóbulos")
        a = r.uniform(0, 2 * math.pi)
        lob = 0.86 + 0.1 * math.sin(a * 5 + seed) + 0.06 * math.sin(a * 11 + seed * 2)
        d = math.sqrt(r.uniform(0, 1)) * 0.46 * lob
        pts.append((0.5 + d * math.cos(a), 0.5 + d * math.sin(a), d / 0.46))
    pts.sort(key=lambda p: p[1])     # de cima para baixo: as de baixo por cima (luz vem de cima)
    for x, y, dd in pts:
        c = leafpx[r.integers(len(leafpx))]
        shade = 1.12 - 0.45 * y + 0.12 * (1 - dd) + r.normal(0, 0.06)
        col = np.clip(c * shade * np.array([0.95, 1.0, 0.85]), 0, 1)
        L = r.uniform(0.028, 0.05) * S
        Wd = L * r.uniform(0.42, 0.6)
        ang = r.uniform(0, 2 * math.pi)
        ca, sa = math.cos(ang), math.sin(ang)
        poly = []
        for k in range(14):        # folha: elipse com ponta
            t = 2 * math.pi * k / 14
            lx = math.cos(t) * L * 0.5
            ly = math.sin(t) * Wd * 0.5 * (1 - 0.35 * max(0, math.cos(t)))
            poly.append((x * S + lx * ca - ly * sa, y * S + lx * sa + ly * ca))
        dr.polygon(poly, fill=tuple(int(v * 255) for v in col) + (255,))
        dk = tuple(int(v * 255 * 0.72) for v in col) + (255,)
        dr.line([(x * S - L * 0.45 * ca, y * S - L * 0.45 * sa), (x * S + L * 0.45 * ca, y * S + L * 0.45 * sa)], fill=dk, width=2)
    return img.resize((512, 512), Image.LANCZOS)

def dilate(im):
    # preenche o fundo transparente com a cor da borda (sem halo escuro nos mipmaps)
    a = np.asarray(im).astype(np.float32)
    rgb, al = a[..., :3], a[..., 3] > 8
    out = rgb.copy(); filled = al.copy()
    for _ in range(24):
        acc = np.zeros_like(rgb); cnt = np.zeros(al.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(out, dy, 0), dx, 1); sf = np.roll(np.roll(filled, dy, 0), dx, 1)
            acc += sh * sf[..., None]; cnt += sf
        new = (~filled) & (cnt > 0)
        out[new] = acc[new] / cnt[new][:, None]; filled |= new
    out[~filled] = rgb[al].mean(0) if al.any() else 0
    return Image.fromarray(np.dstack([out, a[..., 3]]).astype(np.uint8), 'RGBA')

atlas = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
atlas.paste(dilate(tuft(1)), (0, 0))
atlas.paste(dilate(tuft(2)), (0, 512))
for name, pos in (('imp_frente', (512, 0)), ('imp_lado', (512, 512))):
    atlas.paste(dilate(Image.open(os.path.join(D, name + '.png')).convert('RGBA').resize((512, 512))), pos)
atlas.save(os.path.join(OUT, 'folhas.png'))
alb.resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, 'casca.png'))
print('ok')
