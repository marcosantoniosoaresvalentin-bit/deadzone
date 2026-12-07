# Ferramenta (não vai no jogo): prepara a árvore do dono do jogo (modelo enorme, ~5 milhões de vértices) para virar
# um modelo leve (tools/build_arvore.gd). Entrada: raw.bin (vértices, UV e triângulos já reduzidos pelo Godot)
# e a textura original. Saída na mesma pasta:
#   bark.bin        tronco e galhos (triângulos de casca, peças conectadas grandes)
#   card_a.bin/_b   dois tufos de folhas originais no espaço do tufo (para fotografar a textura das placas)
#   cards.json      tufos de folhas para os níveis de detalhe (centro, eixos, tamanho)
#   info.json       base do tronco e altura (para centralizar e escalar)
# uso: python3 tools/arvore_prep.py <pasta com raw.bin> <textura albedo>
import numpy as np, json, sys, os
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
D, TEX = sys.argv[1], sys.argv[2]
d = open(os.path.join(D, 'raw.bin'), 'rb').read()
nv, ni = np.frombuffer(d[:8], dtype=np.uint32)
o = 8
V = np.frombuffer(d[o:o + nv * 12], dtype=np.float32).reshape(-1, 3); o += nv * 12
UV = np.frombuffer(d[o:o + nv * 8], dtype=np.float32).reshape(-1, 2); o += nv * 8
I = np.frombuffer(d[o:o + ni * 4], dtype=np.int32).reshape(-1, 3)
tex = np.asarray(Image.open(TEX).convert('RGB').resize((1024, 1024))).astype(np.float32) / 255
uvc = UV[I].mean(1)
px = np.clip((uvc[:, 0] % 1) * 1024, 0, 1023).astype(int)
py = np.clip((uvc[:, 1] % 1) * 1024, 0, 1023).astype(int)
c = tex[py, px]
leaf = (c[:, 1] > c[:, 0] * 1.12) & (c[:, 1] > c[:, 2] * 1.25)

# ---- casca: peças conectadas (posições soldadas); fica a grande e as de 12+ triângulos ----
B = I[~leaf]
q = np.round(V / 2e-4).astype(np.int64)
_, wid = np.unique(q, axis=0, return_inverse=True)
wid = wid.ravel()
par = np.arange(wid.max() + 1)
def find(x):
    r = x
    while par[r] != r: r = par[r]
    while par[x] != r:
        n = par[x]; par[x] = r; x = n
    return r
for a, b, cc in wid[B]:
    ra = find(a); par[find(b)] = ra; par[find(cc)] = ra
roots = np.array([find(t[0]) for t in wid[B]])
u, cnt = np.unique(roots, return_counts=True)
keep = set(u[cnt >= 12])
bm = np.array([r in keep for r in roots])
B = B[bm]
used, inv = np.unique(B.ravel(), return_inverse=True)
bV, bUV, bI = V[used], UV[used], inv.reshape(-1, 3).astype(np.int32)
def save(path, v, uv, ii):
    with open(path, 'wb') as f:
        f.write(np.array([len(v), ii.size], dtype=np.uint32).tobytes())
        f.write(v.astype(np.float32).tobytes()); f.write(uv.astype(np.float32).tobytes()); f.write(ii.astype(np.int32).tobytes())
save(os.path.join(D, 'bark.bin'), bV, bUV, bI)
# base do tronco: centro dos pontos mais baixos da casca
ymin = bV[:, 1].min()
low = bV[bV[:, 1] < ymin + 0.03]
info = {"base": [float(low[:, 0].mean()), float(ymin), float(low[:, 2].mean())], "top": float(V[:, 1].max()),
        "bark_tris": int(len(bI))}

# ---- folhas: tufos por k-médias nos centros dos triângulos ----
L = I[leaf]
cen = V[L].mean(1)
rng = np.random.default_rng(3)
def kmeans(P, k, it=14):
    C = P[rng.choice(len(P), k, replace=False)]
    for _ in range(it):
        lab = np.empty(len(P), dtype=np.int32)
        for s in range(0, len(P), 40000):
            dd = ((P[s:s + 40000, None, :] - C[None]) ** 2).sum(-1)
            lab[s:s + 40000] = dd.argmin(1)
        for j in range(k):
            m = lab == j
            if m.any(): C[j] = P[m].mean(0)
    return C, lab
cards = {}
for name, k in (("lod0", 170), ("lod1", 55)):
    C, lab = kmeans(cen, k)
    out = []
    for j in range(k):
        P = cen[lab == j]
        if len(P) < 30: continue
        cov = np.cov((P - P.mean(0)).T)
        w, e = np.linalg.eigh(cov)
        e = e[:, ::-1]; w = w[::-1]
        out.append({"c": P.mean(0).tolist(), "e1": e[:, 0].tolist(), "e2": e[:, 1].tolist(), "e3": e[:, 2].tolist(),
                    "s": float(2.3 * np.sqrt(max(w[0], 1e-8))), "n": int(len(P))})
    cards[name] = out
    if name == "lod0":
        # dois tufos medianos viram a textura das placas: triângulos de folha dentro do quadrado do tufo
        sz = np.array([c_["s"] for c_ in out]); order = np.argsort(np.abs(sz - np.median(sz)))
        # com o índice completo (full_idx.bin, malha original sem reduzir) a foto dos tufos sai bem mais nítida
        FL, Fcen = L, cen
        fp = os.path.join(D, 'full_idx.bin')
        if os.path.exists(fp):
            FI = np.fromfile(fp, dtype=np.int32).reshape(-1, 3)
            fu = UV[FI].mean(1)
            fc = tex[np.clip((fu[:, 1] % 1) * 1024, 0, 1023).astype(int), np.clip((fu[:, 0] % 1) * 1024, 0, 1023).astype(int)]
            FL = FI[(fc[:, 1] > fc[:, 0] * 1.12) & (fc[:, 1] > fc[:, 2] * 1.25)]
            Fcen = V[FL].mean(1)
        for tag, idx in (("a", order[0]), ("b", order[3])):
            cc = out[idx]; ctr = np.array(cc["c"]); E = np.array([cc["e1"], cc["e2"], cc["e3"]])
            loc = (Fcen - ctr) @ E.T
            half = cc["s"] * 0.5
            m = (np.abs(loc[:, 0]) < half) & (np.abs(loc[:, 1]) < half) & (np.abs(loc[:, 2]) < half)
            T = FL[m]
            used2, inv2 = np.unique(T.ravel(), return_inverse=True)
            pv = (V[used2] - ctr) @ E.T / half       # quadrado -1..1
            save(os.path.join(D, 'card_%s.bin' % tag), pv, UV[used2], inv2.reshape(-1, 3))
            info["card_" + tag] = int(len(T))
json.dump(cards, open(os.path.join(D, 'cards.json'), 'w'))
json.dump(info, open(os.path.join(D, 'info.json'), 'w'))
print(info, {k: len(v) for k, v in cards.items()})
