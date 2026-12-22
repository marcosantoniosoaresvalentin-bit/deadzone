"""Mapa do CHÃO do Deserto para os passos (scripts/steps.gd): map_deserto/chao.png, 1 pixel = 2 m, de -1280 a 1280 m.
Valor do pixel = tipo do chão embaixo (4 bits de baixo) + tipo do andar de cima dos prédios (4 bits de cima), os mesmos
códigos da ilha: 1/2 duro (asfalto, concreto), 3 piso, 4 madeira, 5 metal, 9 terra, 10 cascalho, 11 areia, 12 água e
13 = fora da área de jogo (as montanhas da borda: lá os bots não pousam e a zona não termina).
Roda depois do terreno.py (lê tools/deserto/dados)."""
import json, math, os
import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(AQUI, 'dados')
SAIDA = os.path.join(AQUI, '..', '..', 'map_deserto', 'chao.png')
CELL = 2.0

L = json.load(open(os.path.join(D, 'layout.json')))
N, S, EXT = L['N'], L['S'], L['EXT']
H = np.fromfile(os.path.join(D, 'h.bin'), dtype=np.float32).reshape(N, N)
SPL = np.fromfile(os.path.join(D, 'spl.bin'), dtype=np.uint8).reshape(N, N, 4).astype(np.float32) / 255.0
EXTRA = np.fromfile(os.path.join(D, 'ext.bin'), dtype=np.uint8).reshape(N, N, 2).astype(np.float32) / 255.0

M = int(round(2 * EXT / CELL))                     # 1280 pixels
c = -EXT + (np.arange(M) + 0.5) * CELL             # centro de cada pixel
X, Z = np.meshgrid(c, c)                           # [linha = z, coluna = x]
gi = np.clip(np.round((X + EXT) / S).astype(int), 0, N - 1)
gj = np.clip(np.round((Z + EXT) / S).astype(int), 0, N - 1)

spl = SPL[gj, gi]
ext = EXTRA[gj, gi]
alt = H[gj, gi]
# solo: chão seco e barro = terra; areia = areia; rocha = cascalho
cod = np.array([9, 11, 10, 9], dtype=np.uint8)[np.argmax(spl, axis=2)]
cod = np.where(ext[..., 0] > 0.5, 9, cod).astype(np.uint8)        # terra batida da estrada de terra e da vila


def faixa(pts, w, valor, alvo):
    p = np.asarray(pts, dtype=np.float64)
    for a, b in zip(p[:-1], p[1:]):
        x0, x1 = min(a[0], b[0]) - w, max(a[0], b[0]) + w
        z0, z1 = min(a[1], b[1]) - w, max(a[1], b[1]) + w
        i0, i1 = int(max(0, (x0 + EXT) // CELL)), int(min(M - 1, (x1 + EXT) // CELL))
        j0, j1 = int(max(0, (z0 + EXT) // CELL)), int(min(M - 1, (z1 + EXT) // CELL))
        if i1 < i0 or j1 < j0:
            continue
        xs = X[j0:j1 + 1, i0:i1 + 1]
        zs = Z[j0:j1 + 1, i0:i1 + 1]
        d = b - a
        ll = max(float(d @ d), 1e-9)
        t = np.clip(((xs - a[0]) * d[0] + (zs - a[1]) * d[1]) / ll, 0, 1)
        dist = np.hypot(xs - (a[0] + t * d[0]), zs - (a[1] + t * d[1]))
        sub = alvo[j0:j1 + 1, i0:i1 + 1]
        sub[dist <= w] = valor


for e in L['estradas']:
    faixa(e['p'], e['w'] * 0.5, 1 if e['tipo'] == 'asfalto' else 9, cod)
faixa(L['ferrovia']['p'], 2.2, 10, cod)

# prédios: piso térreo e andar de cima (metal, madeira ou piso)
cima = np.zeros_like(cod)
for p in L['predios']:
    hx, hz = (p['w'] / 2, p['d'] / 2) if p['k'] % 2 == 0 else (p['d'] / 2, p['w'] / 2)
    i0, i1 = int(max(0, (p['x'] - hx + EXT) // CELL)), int(min(M - 1, (p['x'] + hx + EXT) // CELL))
    j0, j1 = int(max(0, (p['z'] - hz + EXT) // CELL)), int(min(M - 1, (p['z'] + hz + EXT) // CELL))
    if p['tipo'] == 'ruina':
        continue                                    # ruína: sem piso, o chão é o do terreno
    if p['tipo'] in ('plataforma', 'posto_cobertura'):
        g = 2
    else:
        g = {'metal': 5, 'madeira': 4}.get(p['est'], 3)
    cod[j0:j1 + 1, i0:i1 + 1] = g
    cima[j0:j1 + 1, i0:i1 + 1] = g if g != 2 else 0

lg = L['lago']
dent = ((X - lg['c'][0]) / (lg['r'][0] + 6)) ** 2 + ((Z - lg['c'][1]) / (lg['r'][1] + 6)) ** 2 < 1
cod = np.where(dent & (alt < lg['agua']), 12, cod).astype(np.uint8)

borda = float(L['borda'])
fora = (np.abs(X) / borda) ** 8 + (np.abs(Z) / borda) ** 8 > 1.0
cod = np.where(fora, 13, cod).astype(np.uint8)

img = (cod & 15) | (cima << 4)
Image.fromarray(img.astype(np.uint8), mode='L').save(SAIDA, optimize=True)
u, n = np.unique(img & 15, return_counts=True)
print('chao.png', img.shape, dict(zip(u.tolist(), n.tolist())))

# ---- borda: alturas do terreno na beirada do mapa (a "saia" de montanhas que continua para fora, map.gd)
PASSO = 20.0
lado = int(round(2 * EXT / PASSO))
pts = []
for i in range(lado):
    pts.append((-EXT + i * PASSO, -EXT))
for i in range(lado):
    pts.append((EXT, -EXT + i * PASSO))
for i in range(lado):
    pts.append((EXT - i * PASSO, EXT))
for i in range(lado):
    pts.append((-EXT, EXT - i * PASSO))
hs = []
for (x, z) in pts:
    i = int(np.clip(round((x + EXT) / S), 0, N - 1))
    j = int(np.clip(round((z + EXT) / S), 0, N - 1))
    hs.append(round(float(H[j, i]), 2))
json.dump({'ext': EXT, 'passo': PASSO, 'p': [[round(a, 1), round(b, 1)] for a, b in pts], 'h': hs},
          open(os.path.join(AQUI, '..', '..', 'map_deserto', 'borda.json'), 'w'))
print('borda.json', len(pts), 'pontos, altura', min(hs), max(hs))
