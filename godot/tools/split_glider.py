"""Ferramenta (roda no computador, não vai no jogo): primeira etapa do ULTRALEVE.
Lê o planador.glb enviado pelo dono do jogo (uma malha só, nariz em -X), separa as pás da hélice (atrás,
dentro da gaiola) do resto, gira o nariz para +Z, põe em metros (escala 4) com os pneus no y = 0 e grava
cada parte em arquivos crus (<parte>_p/_n/_uv/_i.bin) para tools/build_glider.gd simplificar.
As texturas vão reduzidas (cor 2048, metal/rugosidade e normal 1024) para assets/vehicles/glider_0/1/2.jpg.
uso: python3 tools/split_glider.py planador.glb <pasta de saída>
"""
import io, json, struct, sys
import numpy as np
from PIL import Image

S = 4.0
src, out = sys.argv[1], sys.argv[2]
f = open(src, 'rb'); f.read(12)
l, _ = struct.unpack('<II', f.read(8)); j = json.loads(f.read(l))
l2, _ = struct.unpack('<II', f.read(8)); b = f.read(l2)

def acc(i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
    dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a['componentType']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    o = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    r = np.frombuffer(b, dt, a['count'] * n, o)
    return r.reshape(a['count'], n) if n > 1 else r

pr = j['meshes'][0]['primitives'][0]
P = acc(pr['attributes']['POSITION']).astype(np.float64)
N = acc(pr['attributes']['NORMAL']).astype(np.float64)
UV = acc(pr['attributes']['TEXCOORD_0'])
I = acc(pr['indices']).astype(np.int64).reshape(-1, 3)
# pás: triângulos entre os dois aros da gaiola (x 0,603..0,66) e dentro do raio das pás
C = P[I].mean(1)
r = np.hypot(C[:, 1] - 0.017, C[:, 2])
prop = (C[:, 0] > 0.603) & (C[:, 0] < 0.66) & (r < 0.235)
hx = C[prop, 0].mean()
xf = lambda p: np.stack([p[:, 2], p[:, 1], -p[:, 0]], 1)
lo = P[:, 1].min()
for name, mask in (('body', ~prop), ('prop', prop)):
    tri = I[mask]; u, inv = np.unique(tri.ravel(), return_inverse=True)
    p = xf(P[u]); p[:, 1] -= lo; p *= S
    if name == 'prop':
        c = xf(np.array([[hx, 0.017, 0.0]])); c[:, 1] -= lo; c *= S; p -= c
    p.astype('<f4').tofile(f'{out}/{name}_p.bin'); xf(N[u]).astype('<f4').tofile(f'{out}/{name}_n.bin')
    UV[u].astype('<f4').tofile(f'{out}/{name}_uv.bin'); inv.astype('<i4').tofile(f'{out}/{name}_i.bin')
for k, im in enumerate(j['images']):
    v = j['bufferViews'][im['bufferView']]; o = v.get('byteOffset', 0)
    m = Image.open(io.BytesIO(b[o:o + v['byteLength']])).convert('RGB')
    sz = 2048 if k == 0 else 1024
    m.resize((sz, sz), Image.LANCZOS).save(f'assets/vehicles/glider_{k}.jpg', quality=88)
