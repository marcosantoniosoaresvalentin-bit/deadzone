#!/usr/bin/env python3
# Ferramenta (não vai no jogo): dados do visual da ÁGUIA DE FOGO (scripts/aguia_fogo.gd), tirados da malha da águia
# (assets/pet/aguia_rig.glb, na pose de repouso). Determinístico (sementes fixas). Saídas em assets/pet/:
#  aguia_fogo_mascara.png  512x512 RGBA no UV da águia (o atlas dela é picado em centenas de ilhas, por isso o que é
#                          de lugar é calculado na posição 3D da pose de repouso e pintado nos triângulos do UV: os dois
#                          lados de cada costura recebem o mesmo valor e não aparece emenda entre as ilhas):
#                            R = ponta: 0 no corpo -> 1 nas pontas das asas e do rabo; a borda de trás das asas (as
#                                pontas das penas) também acende. Na cabeça (onde não há ponta) é o degradê do bico:
#                                0 na base -> 1 na ponta do gancho
#                            G = desenho das penas: passa-alta da luminância da textura de sempre feito dentro de cada
#                                ilha (sem o claro/escuro de cada ilha): 0,5 neutro, >0,5 a pena, <0,5 o sulco entre
#                                as penas (onde a brasa acende)
#                            B = ruído 3D suave (variação do brilho e o tremor da brasa)
#                            A = olhos: distância ao centro de cada olho (1 no centro -> 0 a 9 mm), lida no shader como
#                                um campo de distância (pupila, íris, aro e pálpebra com borda nítida)
#                          Fora das ilhas o valor da borda é espalhado uns pixels (o filtro e os mipmaps não puxam preto).
#  aguia_fogo_ruido.png    128x128 RGBA que repete: ruído das chamas (R grosso, G fino, B e A outras sementes)
#  aguia_fogo_chamas.json  as chamas presas na pele: juba (atrás dos olhos, nuca e pescoço), borda de trás e pontas das
#                          asas, ponta do rabo e (só voando) as costas. Grupos: 0 juba, 1 asa, 2 rabo, 3 costas. Cada uma: grupo, ponto e direção na pose de repouso, largura e
#                          altura (unidades do modelo), posição na borda, ossos e pesos do vértice da pele onde ela nasce
#                          e o deslocamento desse vértice na forma "dobrada" (as asas dobradas). E os pontos de onde saem
#                          as brasas do rastro (no espaço do osso).
# uso: python3 tools/make_aguia_fogo.py   (numpy, scipy e PIL)
import json
import os
import struct

import numpy as np
from PIL import Image
from scipy import ndimage

AQUI = os.path.dirname(os.path.abspath(__file__))
PET = os.path.join(AQUI, '..', 'assets', 'pet')
GLB = os.path.join(PET, 'aguia_rig.glb')
TAM = 512                 # lado da máscara
SS = 2                    # supersample do raster (pinta em 1024, o tamanho da textura da águia, e reduz)
ALB = os.path.join(PET, 'aguia_aguia_0.jpg')
RAIO_OLHO = 0.009         # alcance do campo de distância dos olhos (unidades do modelo)

# ossos na ordem da pele (glTF joints = índices do Skin no Godot)
OSSOS = ['root', 'chest', 'neck1', 'neck2', 'head', 'tail1', 'tail2_L', 'tail2_R', 'wing1_L', 'wing2_L', 'wing3_L',
         'wing4_L', 'wing1_R', 'wing2_R', 'wing3_R', 'wing4_R', 'thigh_L', 'shin_L', 'foot_L', 'toes_L', 'thigh_R',
         'shin_R', 'foot_R', 'toes_R']
OI = {n: i for i, n in enumerate(OSSOS)}
# centro dos olhos (pose de repouso; medido na textura: a íris em volta da pupila)
OLHOS = np.array([[0.2018, 0.0066, -0.0249], [0.2040, 0.0071, 0.0048]])


# ------------------------------------------------------------------------------------------------ leitura do glb
def ler_glb(p):
    b = open(p, 'rb').read()
    off = 12
    ch = []
    while off < len(b):
        cl, ct = struct.unpack('<II', b[off:off + 8])
        ch.append(b[off + 8:off + 8 + cl])
        off += 8 + cl
    js = json.loads(ch[0])
    bn = ch[1]
    CT = {5126: ('f', 4), 5123: ('H', 2), 5125: ('I', 4), 5121: ('B', 1)}
    NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}

    def acc(i):
        a = js['accessors'][i]
        bv = js['bufferViews'][a['bufferView']]
        t, sz = CT[a['componentType']]
        n = NC[a['type']]
        o = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        st = bv.get('byteStride', sz * n)
        dt = np.dtype('<' + t)
        if st == sz * n:
            r = np.frombuffer(bn, dtype=dt, count=a['count'] * n, offset=o).reshape(a['count'], n)
        else:
            r = np.zeros((a['count'], n), dt)
            for k in range(a['count']):
                r[k] = np.frombuffer(bn, dtype=dt, count=n, offset=o + k * st)
        if a.get('normalized') and t in 'BH':
            r = r.astype(float) / (255.0 if t == 'B' else 65535.0)
        return r

    sk = js['skins'][0]
    nomes = [js['nodes'][j]['name'] for j in sk['joints']]
    assert nomes == OSSOS, nomes
    ibm = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)   # glTF é coluna-maior
    pr = js['meshes'][0]['primitives'][0]
    A = pr['attributes']
    m = {
        'P': acc(A['POSITION']).astype(float), 'N': acc(A['NORMAL']).astype(float),
        'UV': acc(A['TEXCOORD_0']).astype(float), 'J': acc(A['JOINTS_0']).astype(np.int64),
        'W': acc(A['WEIGHTS_0']).astype(float), 'F': acc(pr['indices']).reshape(-1, 3).astype(np.int64),
        'D': acc(pr['targets'][0]['POSITION']).astype(float), 'IBM': ibm,
    }
    m['W'] = m['W'] / np.maximum(m['W'].sum(1, keepdims=True), 1e-9)
    return m


# ------------------------------------------------------------------------------------------------ raster no UV
def raster(sx, sy, F, W, H):
    """triângulo e baricêntricas de cada pixel (sem profundidade: no UV as ilhas não se sobrepõem)"""
    tx = sx[F]
    ty = sy[F]
    x0 = np.floor(tx.min(1)).astype(np.int64)
    x1 = np.ceil(tx.max(1)).astype(np.int64)
    y0 = np.floor(ty.min(1)).astype(np.int64)
    y1 = np.ceil(ty.max(1)).astype(np.int64)
    area = (tx[:, 1] - tx[:, 0]) * (ty[:, 2] - ty[:, 0]) - (tx[:, 2] - tx[:, 0]) * (ty[:, 1] - ty[:, 0])
    ok = np.abs(area) > 1e-12
    x0 = np.clip(x0, 0, W - 1)
    y0 = np.clip(y0, 0, H - 1)
    x1 = np.clip(x1, 0, W - 1)
    y1 = np.clip(y1, 0, H - 1)
    sz = np.maximum(x1 - x0, y1 - y0) + 1
    tid = np.full(W * H, -1, np.int64)
    bb1 = np.zeros(W * H)
    bb2 = np.zeros(W * H)
    prev = 0
    for K in [1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 1024, 2048]:
        sel = np.where(ok & (sz <= K) & (sz > prev))[0]
        prev = K
        if len(sel) == 0:
            continue
        step = max(1, 3_000_000 // (K * K))
        gx, gy = np.meshgrid(np.arange(K), np.arange(K))
        gx = gx.reshape(-1)
        gy = gy.reshape(-1)
        for s0 in range(0, len(sel), step):
            ss = sel[s0:s0 + step]
            px = x0[ss][:, None] + gx[None, :]
            py = y0[ss][:, None] + gy[None, :]
            inb = (px <= x1[ss][:, None]) & (py <= y1[ss][:, None])
            cx = px + 0.5
            cy = py + 0.5
            ax, ay = tx[ss, 0][:, None], ty[ss, 0][:, None]
            bx, by = tx[ss, 1][:, None], ty[ss, 1][:, None]
            qx, qy = tx[ss, 2][:, None], ty[ss, 2][:, None]
            ar = area[ss][:, None]
            w1 = ((cx - ax) * (qy - ay) - (qx - ax) * (cy - ay)) / ar
            w2 = ((bx - ax) * (cy - ay) - (cx - ax) * (by - ay)) / ar
            w0 = 1 - w1 - w2
            e = -1e-4
            ins = inb & (w0 >= e) & (w1 >= e) & (w2 >= e)
            idx = (py * W + px)[ins]
            tid[idx] = np.broadcast_to(ss[:, None], px.shape)[ins]
            bb1[idx] = w1[ins]
            bb2[idx] = w2[ins]
    return tid.reshape(H, W), bb1.reshape(H, W), bb2.reshape(H, W)


def interp(attr, F, tid, b1, b2):
    H, W = tid.shape
    out = np.zeros((H, W) + attr.shape[1:])
    m = tid >= 0
    t = tid[m]
    B1 = b1[m]
    B2 = b2[m]
    sh = (-1,) + (1,) * (attr.ndim - 1)
    out[m] = attr[F[t, 0]] * (1 - B1 - B2).reshape(sh) + attr[F[t, 1]] * B1.reshape(sh) + attr[F[t, 2]] * B2.reshape(sh)
    return out


# ------------------------------------------------------------------------------------------------ ruídos 3D
def _hash3(ix, iy, iz, s):
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (s * 2654435761)
    h = h & 0xFFFFFFFF
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    h = h ^ (h >> 16)
    return h


def _rnd(ix, iy, iz, s):
    return (_hash3(ix, iy, iz, s) & 0xFFFFFF) / float(0xFFFFFF)


def valor3(q, s):
    """ruído de valor 3D suave (0..1)"""
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    r = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                r = r + w * _rnd(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, s)
    return r


def celulas3(q, s):
    """distâncias às duas sementes mais próximas (Voronoi 3D com uma semente por célula)"""
    i = np.floor(q).astype(np.int64)
    f1 = np.full(len(q), 9.0)
    f2 = np.full(len(q), 9.0)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                cx = i[:, 0] + dx
                cy = i[:, 1] + dy
                cz = i[:, 2] + dz
                p = np.stack([cx + _rnd(cx, cy, cz, s), cy + _rnd(cx, cy, cz, s + 1), cz + _rnd(cx, cy, cz, s + 2)], 1)
                d = np.sqrt(((p - q) ** 2).sum(1))
                f2 = np.where(d < f1, f1, np.minimum(f2, d))
                f1 = np.minimum(f1, d)
    return f1, f2


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------------------------------------ regiões
def pesos_grupo(m, nomes):
    w = np.zeros(len(m['P']))
    for n in nomes:
        for k in range(4):
            w += m['W'][:, k] * (m['J'][:, k] == OI[n])
    return w


def atributos(m):
    P = m['P']
    asa = pesos_grupo(m, [n for n in OSSOS if n.startswith('wing')])
    rabo = pesos_grupo(m, ['tail1', 'tail2_L', 'tail2_R'])
    cab = pesos_grupo(m, ['head']) + 0.8 * pesos_grupo(m, ['neck2']) + 0.45 * pesos_grupo(m, ['neck1'])
    # asas: envergadura (0 no ombro, 1 na ponta) e corda (0 na borda da frente, 1 na ponta das penas de trás)
    az = np.abs(P[:, 2])
    env = np.clip((az - 0.07) / (0.49 - 0.07), 0, 1)
    em_asa = asa > 0.3
    nb = 40
    bins = np.clip((env * nb).astype(int), 0, nb - 1)
    frente = np.zeros(nb)
    tras = np.zeros(nb)
    for b in range(nb):
        s = em_asa & (bins == b)
        if s.sum() < 5:
            s = em_asa & (np.abs(bins - b) <= 2)
        frente[b] = np.percentile(P[s, 0], 97)
        tras[b] = P[s, 0].min()
    # (suaviza o contorno: os pedaços de penas soltas não fazem degrau)
    k = np.array([1, 2, 3, 2, 1], float) / 9
    frente = np.convolve(np.pad(frente, 2, mode='edge'), k, mode='valid')
    tras = np.convolve(np.pad(tras, 2, mode='edge'), k, mode='valid')
    corda = np.clip((frente[bins] - P[:, 0]) / np.maximum(frente[bins] - tras[bins], 1e-3), 0, 1)
    p_asa = np.maximum(env ** 1.45, smooth(0.5, 1.0, corda) * (0.32 + 0.5 * env))
    p_asa = np.clip(p_asa + 0.08 * smooth(0.7, 1.0, env), 0, 1)
    # rabo: da base (junto do corpo) até a ponta das penas
    t = np.clip((-0.075 - P[:, 0]) / (0.253 - 0.075), 0, 1)
    p_rabo = smooth(0.05, 1.0, t) ** 0.85
    soma = np.maximum(asa + rabo, 1.0)
    ponta = (asa * p_asa + rabo * p_rabo) / soma
    return {'asa': asa, 'rabo': rabo, 'cab': np.clip(cab, 0, 1), 'ponta': np.clip(ponta, 0, 1), 'env': env, 'corda': corda}


# ------------------------------------------------------------------------------------------------ máscara
def dilatar(img, cob, passos=24):
    """espalha o valor das ilhas para os pixels vazios em volta (média dos vizinhos já pintados)"""
    img = img.copy()
    cob = cob.copy()
    for _ in range(passos):
        if cob.all():
            break
        soma = np.zeros_like(img)
        n = np.zeros(cob.shape)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                c = np.roll(np.roll(cob, dy, 0), dx, 1)
                v = np.roll(np.roll(img, dy, 0), dx, 1)
                soma += v * c[..., None]
                n += c
        novo = (~cob) & (n > 0)
        img[novo] = soma[novo] / n[novo][:, None]
        cob = cob | novo
    img[~cob] = img[cob].mean(0)
    return img


def desenho_penas(tid, cob):
    """passa-alta da luminância da textura de sempre (1024, o tamanho do raster), dentro de cada ilha do UV: o desenho
    das penas (traços claros e sulcos escuros) sem o claro/escuro geral de cada ilha (que viraria retalhos)"""
    alb = np.asarray(Image.open(ALB).convert('RGB')).astype(float) / 255.0
    assert alb.shape[:2] == cob.shape, alb.shape
    lum = np.sqrt((alb * np.array([0.3, 0.59, 0.11])).sum(2))
    lab, n = ndimage.label(cob)
    media = np.zeros_like(lum)
    for i, sl in enumerate(ndimage.find_objects(lab)):
        if sl is None:
            continue
        y0, y1 = max(sl[0].start - 12, 0), min(sl[0].stop + 12, cob.shape[0])
        x0, x1 = max(sl[1].start - 12, 0), min(sl[1].stop + 12, cob.shape[1])
        mk = lab[y0:y1, x0:x1] == i + 1
        L = lum[y0:y1, x0:x1]
        num = ndimage.gaussian_filter(L * mk, 2.5)
        den = ndimage.gaussian_filter(mk.astype(float), 2.5)
        media[y0:y1, x0:x1][mk] = (num / np.maximum(den, 1e-4))[mk]
    hp = (lum - media) * cob
    # um pouco de suavização (o JPEG da textura tem ruído de bloco que o passa-alta realçaria)
    hp = ndimage.gaussian_filter(hp, 0.6)
    print('desenho das penas: %d ilhas, passa-alta p5..p95 = %.3f..%.3f' % (n, np.percentile(hp[cob], 5), np.percentile(hp[cob], 95)))
    return hp


def mascara(m, at):
    S = TAM * SS
    UV = m['UV']
    F = m['F']
    tid, b1, b2 = raster(UV[:, 0] * S, UV[:, 1] * S, F, S, S)
    cob = tid >= 0
    print('máscara: cobertura do UV %.1f%%' % (100 * cob.mean()))
    P = interp(m['P'], F, tid, b1, b2)[cob]
    ponta = interp(at['ponta'][:, None], F, tid, b1, b2)[cob][:, 0]
    cab = interp(at['cab'][:, None], F, tid, b1, b2)[cob][:, 0]
    # R: ponta das asas e do rabo; na cabeça, o degradê do bico (da base, x~0,203, à ponta do gancho, x~0,253)
    bico = np.clip((P[:, 0] - 0.203) / (0.2527 - 0.203), 0.0, 1.0) ** 1.2
    r = np.where(cab > 0.5, bico, ponta)
    # G: desenho das penas (0,5 neutro)
    hp = desenho_penas(tid, cob)[cob]
    g = 0.5 + hp / 0.08
    # cabeça e papo: penas em escama (fileiras do bico para trás, meia escama de deslocamento a cada fileira; a borda
    # solta é redonda e clara, o vão logo atrás dela escuro) por cima de um pouco do desenho da textura de sempre.
    # Fileiras de ~4 texels (a cabeça tem ~450 texels por unidade): o shader lê G como o claro/escuro da pena
    Ls, NV = 0.0095, 14
    s_ = (0.262 - P[:, 0]) / Ls
    ang = np.arctan2(P[:, 2] - (-0.0087), P[:, 1] - 0.008)
    fil = np.floor(s_)
    fs = s_ - fil
    tt = ang / (2 * np.pi) * NV + 0.5 * (fil % 2)
    ft = tt - np.floor(tt) - 0.5
    e = 0.6 + 0.4 * (1.0 - (2.0 * ft) ** 2)
    v = np.where(fs < e, -0.32 + 0.74 * np.clip(fs / e, 0, 1) ** 2, -0.45 + 0.25 * np.clip((fs - e) / np.maximum(1.0 - e, 1e-3), 0, 1))
    kc = smooth(0.35, 0.7, cab)
    g = (1.0 - kc) * g + kc * (0.5 + 0.5 * (v + 0.6 * hp / 0.08))
    # B: ruído suave (variação do brilho)
    rs = 0.65 * valor3(P * 14.0, 307) + 0.35 * valor3(P * 31.0, 419)
    # A: campo de distância dos olhos (só na cabeça)
    d = np.min(np.sqrt(((P[:, None, :] - OLHOS[None, :, :]) ** 2).sum(2)), 1)
    olho = np.clip(1.0 - d / RAIO_OLHO, 0.0, 1.0) * (cab > 0.6)
    img = np.zeros((S, S, 4))
    img[cob] = np.stack([r, g, rs, olho], 1)
    # reduz (média só dos subpixels pintados) e espalha a borda
    c4 = cob.reshape(TAM, SS, TAM, SS).sum((1, 3)).astype(float)
    v4 = (img * cob[..., None]).reshape(TAM, SS, TAM, SS, 4).sum((1, 3))
    c2 = c4 > 0
    red = np.zeros((TAM, TAM, 4))
    red[c2] = v4[c2] / c4[c2][:, None]
    red = dilatar(red, c2)
    out = Image.fromarray((np.clip(red, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    out.save(os.path.join(PET, 'aguia_fogo_mascara.png'), optimize=True)
    print('máscara: aguia_fogo_mascara.png', out.size)
    return cab


# ------------------------------------------------------------------------------------------------ ruído das chamas
def ruido_tile(n, cel, s):
    """ruído de valor 2D que repete (cel células por lado)"""
    rng = np.random.default_rng(s)
    g = rng.random((cel, cel))
    y, x = np.mgrid[0:n, 0:n] / n * cel
    i = np.floor(x).astype(int)
    j = np.floor(y).astype(int)
    fx = x - i
    fy = y - j
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    a = g[j % cel, i % cel]
    b = g[j % cel, (i + 1) % cel]
    c = g[(j + 1) % cel, i % cel]
    d = g[(j + 1) % cel, (i + 1) % cel]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def ruido_chamas():
    n = 128
    ch = []
    for k, (cs, s) in enumerate([((4, 8, 16), 5), ((8, 16, 32), 7), ((4, 8, 16), 9), ((8, 16, 32), 13)]):
        v = sum(ruido_tile(n, c, s + i) * (0.5 ** i) for i, c in enumerate(cs))
        v = (v - v.min()) / (v.max() - v.min())
        ch.append(v)
    img = np.stack(ch, 2)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(PET, 'aguia_fogo_ruido.png'), optimize=True)
    print('ruído: aguia_fogo_ruido.png', img.shape)


# ------------------------------------------------------------------------------------------------ chamas na pele
def chamas(m, at):
    P = m['P']
    N = m['N']
    J = m['J']
    W = m['W']
    D = m['D']
    L = []
    rng = np.random.default_rng(1207)

    def add(g, vi, d, w, h, a, lite, recuo=0.004, pela_normal=False):
        d = np.asarray(d, float)
        d = d / np.linalg.norm(d)
        # nasce um pouco para dentro da pena (sem ficar solta na borda): as da borda recuam contra a direção delas, as
        # deitadas sobre a cabeça (a crista) afundam pela normal da pele
        if pela_normal:
            p = P[vi] - N[vi] / max(np.linalg.norm(N[vi]), 1e-6) * recuo
        else:
            p = P[vi] - d * recuo
        L.append({'g': g, 'p': [round(float(x), 5) for x in p], 'd': [round(float(x), 4) for x in d],
                  'w': round(float(w), 4), 'h': round(float(h), 4), 'a': round(float(a), 3), 'lite': int(lite),
                  'j': [int(x) for x in J[vi]], 'k': [round(float(x), 4) for x in W[vi]],
                  'b': [round(float(x), 5) for x in D[vi]]})

    def perto(sel, alvo):
        d = np.sqrt(((P - np.asarray(alvo)) ** 2).sum(1))
        d[~sel] = 9.0
        return int(np.argmin(d))

    def gira(d, ang):
        """a direção d girada de leve em volta de um eixo sorteado (nenhuma chama igual à vizinha)"""
        d = np.asarray(d, float)
        d = d / np.linalg.norm(d)
        e = np.cross(d, rng.normal(size=3))
        e = e / max(np.linalg.norm(e), 1e-6)
        return d * np.cos(ang) + e * np.sin(ang)

    # JUBA de fogo: começa atrás do olho e fica colada na nuca, escorrendo para trás e para baixo pelo pescoço (nada
    # na sobrancelha nem em pé no alto da cabeça: nenhuma passa de ~1/4 da altura da cabeça acima do crânio). Vista
    # de frente ela some atrás da cabeça (o shader apaga a chama vista pela ponta): nunca forma crista
    cab2 = pesos_grupo(m, ['head', 'neck2'])
    n2 = pesos_grupo(m, ['neck2', 'neck1'])
    sel_c = cab2 > 0.5
    zc = -0.0087
    for sd, zo in ((-1, OLHOS[0][2]), (1, OLHOS[1][2])):
        # logo atrás do olho
        vi = perto(sel_c, (0.186, 0.014, zo + 0.006 * sd))
        add(0, vi, [-1.0, -0.18, 0.16 * sd], 0.026, 0.08, 0.1, False, 0.003, True)
        # atrás da cabeça, do lado
        vi = perto(sel_c, (0.171, 0.024, zc + 0.02 * sd))
        add(0, vi, [-1.0, -0.26, 0.24 * sd], 0.028, 0.1, 0.35, True, 0.003, True)
        # lado do pescoço (a juba descendo)
        vi = perto(n2 > 0.5, (0.14, 0.028, zc + 0.022 * sd))
        add(0, vi, [-1.0, -0.5, 0.32 * sd], 0.028, 0.1, 0.75, True, 0.003, True)
    # meio: nuca e alto do pescoço, deitadas para trás e para baixo
    for x, dy, w, h, a, lite in ((0.157, -0.3, 0.028, 0.105, 0.5, True), (0.132, -0.45, 0.03, 0.11, 0.9, False)):
        vi = perto(sel_c | (n2 > 0.5), (x, 0.041, zc))
        add(0, vi, [-1.0, dy, 0.0], w, h, a, lite, 0.003, True)
    # ASAS: a borda de trás (as pontas das penas) do ombro até a ponta, e o contorno da ponta. As chamas se encostam
    # (largura maior que o espaço entre elas) e cada uma tem tamanho, inclinação e lugar um pouco sorteados: uma
    # franja de fogo contínua, nunca um pente de chamas iguais. Na Baixa vai uma sim, uma não, e a malha leve as
    # alarga (scripts/aguia_fogo.gd)
    for sd in (-1, 1):
        lado = 'L' if sd < 0 else 'R'
        ossos_asa = ['wing1_' + lado, 'wing2_' + lado, 'wing3_' + lado, 'wing4_' + lado]
        wa = pesos_grupo(m, ossos_asa)
        sel = (wa > 0.6) & (P[:, 2] * sd > 0.07)
        env = at['env']
        nb = 20
        e0, e1 = 0.1, 0.88
        # o tamanho sobe e desce em ondas ao longo da borda (línguas compridas no meio de chamas curtas), cada lado com
        # o seu desenho, mais um sorteio por chama
        fo = rng.uniform(0.0, 6.28)
        for b in range(nb):
            u = b / (nb - 1)
            e = e0 + (e1 - e0) * (u + rng.uniform(-0.42, 0.42) / (nb - 1))
            s = sel & (np.abs(env - e) < 0.5 * (e1 - e0) / (nb - 1))
            if not s.any():
                s = sel & (np.abs(env - e) < (e1 - e0) / (nb - 1))
            vi = int(np.where(s)[0][np.argmin(P[s, 0])])
            d = gira([-1.0, -0.05, 0.25 * u * sd], rng.uniform(0.12, 0.42))
            onda = 0.5 + 0.5 * np.sin(u * np.pi * 3.4 + fo)
            k = (0.45 + 1.0 * onda) * rng.uniform(0.8, 1.2)
            w = (0.056 + 0.018 * u) * rng.uniform(0.9, 1.2) * (0.9 + 0.2 * onda)
            h = (0.06 + 0.055 * u) * k
            add(1, vi, d, w, h, u * 0.85, b % 2 == 0)
        # contorno da ponta: frente, meio e trás das primárias mais compridas
        ponta = sel & (env > 0.9)
        xp = P[ponta, 0]
        for k, fr in enumerate([0.8, 0.5, 0.2]):
            x = np.percentile(xp, fr * 100)
            s = ponta & (np.abs(P[:, 0] - x) < 0.012)
            vi = int(np.where(s)[0][np.argmax(np.abs(P[s, 2]))])
            d = gira([-0.35 - 0.3 * (1 - fr), 0.0, sd], rng.uniform(0.05, 0.2))
            add(1, vi, d, 0.055, 0.11 * rng.uniform(0.85, 1.2), 1.0, k != 1)
    # RABO: 4 línguas finas e compridas saindo das pontas das penas, seguindo o rabo para trás e um pouco para baixo
    # (o shader as encurta com ela pousada e nunca as deixa subir): nada de tufo nem de rabo de galo
    wr = pesos_grupo(m, ['tail2_L', 'tail2_R'])
    sel = wr > 0.6
    zs = P[sel, 2]
    z0, z1 = np.percentile(zs, 3), np.percentile(zs, 97)
    # (comprimentos bem diferentes e mais largas: nenhuma vira um risco reto e fino)
    for u, hh, ww in ((0.14, 0.12, 0.036), (0.4, 0.152, 0.04), (0.62, 0.122, 0.038), (0.88, 0.092, 0.033)):
        z = z0 + (z1 - z0) * u
        s = sel & (np.abs(P[:, 2] - z) < 0.06 * (z1 - z0))
        vi = int(np.where(s)[0][np.argmin(P[s, 0])])
        zz = (u - 0.5) * 2
        d = gira([-1.0, -0.14, 0.3 * zz], rng.uniform(0.03, 0.08))
        add(2, vi, d, ww, hh * rng.uniform(0.95, 1.05), 1.0 - abs(zz) * 0.3, True)
    # COSTAS (só voando): a linha do meio das costas, entre as asas
    usados = set()

    def pega(sel, x, chave, tol=0.004):
        """vértice de sel perto de x (no eixo do modelo) no alto do contorno ali (maior chave), sem repetir"""
        s = sel & (np.abs(P[:, 0] - x) < max(tol, 0.004) * 5.0)
        idx = np.where(s)[0]
        topo = chave[idx].max()
        idx = idx[chave[idx] > topo - 0.012]
        chaves = [tuple(np.round(P[i], 4)) for i in idx]
        nota = chave[idx] - 6.0 * np.abs(P[idx, 0] - x) - np.array([1.0 if k in usados else 0.0 for k in chaves])
        j = int(np.argmax(nota))
        usados.add(chaves[j])
        return int(idx[j])
    wc = pesos_grupo(m, ['chest', 'root'])
    meio = (wc > 0.7) & (np.abs(P[:, 2]) < 0.01)
    for i, x in enumerate([0.07, 0.04, 0.01, -0.02]):
        vi = pega(meio, x, P[:, 1], 0.008)
        add(3, vi, [-0.4, 1.0, 0.0], 0.045, 0.075, i / 3.0, False)

    # pontos do rastro: no espaço do osso (ponto da pele na pose de repouso -> osso)
    def no_osso(vi, osso):
        q = m['IBM'][OI[osso]] @ np.append(P[vi], 1.0)
        return [round(float(x), 5) for x in q[:3]]
    emis = []
    for sd in (-1, 1):
        lado = 'L' if sd < 0 else 'R'
        wa = pesos_grupo(m, ['wing4_' + lado])
        s = wa > 0.8
        vi = int(np.where(s)[0][np.argmax(np.abs(P[s, 2]))])
        emis.append({'osso': 'wing4_' + lado, 'p': no_osso(vi, 'wing4_' + lado), 'tipo': 'ponta'})
        wa = pesos_grupo(m, ['wing3_' + lado])
        s = wa > 0.8
        vi = int(np.where(s)[0][np.argmin(P[s, 0])])
        emis.append({'osso': 'wing3_' + lado, 'p': no_osso(vi, 'wing3_' + lado), 'tipo': 'borda'})
        wt = pesos_grupo(m, ['tail2_' + lado])
        s = wt > 0.8
        vi = int(np.where(s)[0][np.argmin(P[s, 0])])
        emis.append({'osso': 'tail2_' + lado, 'p': no_osso(vi, 'tail2_' + lado), 'tipo': 'rabo'})
    # o meio da ponta do rabo (a fita de fogo do rabo): no osso da base do rabo
    wt = pesos_grupo(m, ['tail1', 'tail2_L', 'tail2_R'])
    s = (wt > 0.8) & (np.abs(P[:, 2]) < 0.012)
    vi = int(np.where(s)[0][np.argmin(P[s, 0])])
    emis.append({'osso': 'tail1', 'p': no_osso(vi, 'tail1'), 'tipo': 'cauda'})
    out = {'versao': 2, 'chamas': L, 'emissores': emis}
    with open(os.path.join(PET, 'aguia_fogo_chamas.json'), 'w') as f:
        json.dump(out, f, separators=(',', ':'))
    print('chamas: %d (%d na leve)' % (len(L), sum(c['lite'] for c in L)), ' emissores:', len(emis))
    for c in L:
        print('  g%d %s a=%.2f w=%.3f h=%.3f' % (c['g'], dom_nome(c), c['a'], c['w'], c['h']))


def dom_nome(c):
    return OSSOS[c['j'][int(np.argmax(c['k']))]]


if __name__ == '__main__':
    m = ler_glb(GLB)
    at = atributos(m)
    mascara(m, at)
    ruido_chamas()
    chamas(m, at)
