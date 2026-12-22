"""CÂNION RUBRO: onde fica cada prédio e cada objeto (lido por terreno.py).

Prédio = dict(id, tipo, lugar, x, z, k, w, d, n, y, est, seed, ...):
  x, z   centro no mundo; k = giro (0: frente para +z/sul, 1: +x/leste, 2: -z/norte, 3: -x/oeste)
  w      largura da frente (eixo x local), d profundidade (eixo z local), n andares
  y      altura do piso térreo (o chão em volta é aplainado um pouco abaixo)
Objetos = [tipo, x, z, giro(rad), escala] (a altura vem do chão no build_deserto.gd).
"""
import math

import numpy as np

S = 4.0
EXT = 1280.0
N = int(round(2 * EXT / S)) + 1
XS = np.linspace(-EXT, EXT, N)
X, Z = np.meshgrid(XS, XS)

# frente (eixo z local) para cada giro
FRENTE = {0: (0.0, 1.0), 1: (1.0, 0.0), 2: (0.0, -1.0), 3: (-1.0, 0.0)}


def sstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def hgt(H, x, z):
    fx = (x + EXT) / S
    fz = (z + EXT) / S
    i0 = int(np.clip(math.floor(fx), 0, N - 2))
    j0 = int(np.clip(math.floor(fz), 0, N - 2))
    u = fx - i0
    v = fz - j0
    return float(H[j0, i0] * (1 - u) * (1 - v) + H[j0, i0 + 1] * u * (1 - v) + H[j0 + 1, i0] * (1 - u) * v + H[j0 + 1, i0 + 1] * u * v)


def meias(b):
    """meias medidas no mundo (x, z) do retângulo do prédio, contando varanda e folga"""
    w = b['w'] * 0.5 + b.get('folga_l', 0.0)
    d = b['d'] * 0.5
    fr = b.get('varanda', 0.0)
    if b['k'] % 2 == 0:
        return w, d + fr * 0.5, fr
    return d + fr * 0.5, w, fr


def retangulo(b, extra=0.0):
    hx, hz, fr = meias(b)
    fx, fz = FRENTE[b['k']]
    cx = b['x'] + fx * fr * 0.5
    cz = b['z'] + fz * fr * 0.5
    return cx - hx - extra, cx + hx + extra, cz - hz - extra, cz + hz + extra


class Planta:
    def __init__(self, H, roads, rail, info, rng):
        self.H = H
        self.rng = rng
        self.info = info
        self.rail = rail
        self.predios = []
        self.objetos = []
        self.rects = []
        self.livres = []          # áreas sem prédio (praça, heliponto, pista)
        pts = []
        wid = []
        for r in roads:
            p = np.array(r['p'])
            pts.append(p)
            wid.append(np.full(len(p), r['w'] * 0.5))
        p = np.array(rail['p'])
        pts.append(p)
        wid.append(np.full(len(p), 3.4))
        from scipy.spatial import cKDTree
        self.rp = np.concatenate(pts)
        self.rw = np.concatenate(wid)
        self.rtree = cKDTree(self.rp)
        self.canyon_d = info['canyon_d']
        self.canyon_wb = info['canyon_wb']

    def dist_estrada(self, x0, x1, z0, z1):
        """menor folga entre o retângulo e a beira de qualquer estrada/ferrovia"""
        cx = (x0 + x1) * 0.5
        cz = (z0 + z1) * 0.5
        R = math.hypot(x1 - x0, z1 - z0) * 0.5 + 12.0
        idx = self.rtree.query_ball_point([cx, cz], R)
        best = 99.0
        for i in idx:
            px, pz = self.rp[i]
            dx = max(x0 - px, 0.0, px - x1)
            dz = max(z0 - pz, 0.0, pz - z1)
            best = min(best, math.hypot(dx, dz) - self.rw[i])
        return best

    def via_mexe(self, x0, x1, z0, z1, extra=5.2):
        """quanto o barranco de uma via ainda puxaria o chão em volta do retângulo (m): prédio colado no barranco de
        uma estrada bem mais alta/baixa ficaria num buraco ou num degrau de terra"""
        vp = self.info.get('via_peso')
        vh = self.info.get('via_h')
        if vp is None or vh is None:
            return 0.0
        i0 = int(max(0, math.floor((x0 - extra + EXT) / S)))
        i1 = int(min(N - 1, math.ceil((x1 + extra + EXT) / S)))
        j0 = int(max(0, math.floor((z0 - extra + EXT) / S)))
        j1 = int(min(N - 1, math.ceil((z1 + extra + EXT) / S)))
        sub = vp[j0:j1 + 1, i0:i1 + 1] * np.abs(vh[j0:j1 + 1, i0:i1 + 1] - self.H[j0:j1 + 1, i0:i1 + 1])
        return float(sub.max()) if sub.size else 0.0

    def no_canyon(self, x0, x1, z0, z1):
        for x in (x0, (x0 + x1) * 0.5, x1):
            for z in (z0, (z0 + z1) * 0.5, z1):
                i = int(round((x + EXT) / S))
                j = int(round((z + EXT) / S))
                if self.canyon_d[j, i] < self.canyon_wb[j, i] + 34.0:
                    return True
        return False

    def borda(self, x, z):
        return (abs(x) ** 8 + abs(z) ** 8) ** 0.125

    def cabe(self, b, folga=2.5, estrada=2.0):
        x0, x1, z0, z1 = retangulo(b)
        for (a0, a1, c0, c1) in self.rects + self.livres:
            if x0 - folga < a1 and x1 + folga > a0 and z0 - folga < c1 and z1 + folga > c0:
                return False
        if self.dist_estrada(x0, x1, z0, z1) < estrada:
            return False
        if self.no_canyon(x0, x1, z0, z1):
            return False
        if self.via_mexe(x0, x1, z0, z1) > 0.8:
            return False
        if self.borda(x0, z0) > 900 or self.borda(x1, z1) > 900 or self.borda(x0, z1) > 900 or self.borda(x1, z0) > 900:
            return False
        return True

    def add(self, tipo, lugar, x, z, k, w, d, n=1, est='adobe', forcar=False, folga=2.5, estrada=2.0, **kw):
        b = dict(tipo=tipo, lugar=lugar, x=round(float(x), 2), z=round(float(z), 2), k=int(k) % 4, w=round(float(w), 2),
                 d=round(float(d), 2), n=int(n), est=est, seed=int(self.rng.integers(1, 1 << 30)))
        b.update(kw)
        if not forcar and not self.cabe(b, folga, estrada):
            return None
        b['id'] = len(self.predios)
        self.predios.append(b)
        self.rects.append(retangulo(b))
        return b

    def obj(self, tipo, x, z, rot=None, esc=1.0):
        if rot is None:
            rot = float(self.rng.random() * math.tau)
        self.objetos.append([tipo, round(float(x), 2), round(float(z), 2), round(float(rot), 3), round(float(esc), 3)])

    def livre(self, x0, x1, z0, z1):
        self.livres.append((x0, x1, z0, z1))

    # ---------------- aplainar o chão dos prédios
    def aplainar(self):
        H = self.H
        for b in self.predios:
            x0, x1, z0, z1 = retangulo(b)
            pad = b.get('pad', 1.2)
            i0 = int(max(0, math.floor((x0 - pad + EXT) / S)))
            i1 = int(min(N - 1, math.ceil((x1 + pad + EXT) / S)))
            j0 = int(max(0, math.floor((z0 - pad + EXT) / S)))
            j1 = int(min(N - 1, math.ceil((z1 + pad + EXT) / S)))
            amostra = H[j0:j1 + 1, i0:i1 + 1]
            if b.get('y_chao') is not None:
                lvl = b['y_chao']
            else:
                lvl = float(np.median(amostra))
                # morro: não enterra o lado baixo demais nem deixa o alto voando (sobra vira alicerce)
                lvl = min(lvl, float(amostra.min()) + 1.6)
            b['y'] = round(lvl + b.get('alicerce', 0.35), 3)
            b['y_chao'] = round(lvl, 3)
            dx = np.maximum(np.maximum(x0 - X, X - x1), 0.0)
            dz = np.maximum(np.maximum(z0 - Z, Z - z1), 0.0)
            dd = np.sqrt(dx * dx + dz * dz)
            fall = b.get('rampa', 9.0)
            w = 1.0 - sstep(pad, pad + fall, dd)
            H[:] = H * (1 - w) + (lvl - 0.05) * w
        return H


def chao_dos_predios(P):
    """1 no chão aplainado de cada prédio (retângulo + pad), 0 fora: a 2ª passada das estradas (terreno.assentar) não
    mexe nele"""
    M = np.zeros(P.H.shape)
    for b in P.predios:
        x0, x1, z0, z1 = retangulo(b)
        pad = b.get('pad', 1.2)
        i0 = int(max(0, math.floor((x0 - pad + EXT) / S)))
        i1 = int(min(N - 1, math.ceil((x1 + pad + EXT) / S)))
        j0 = int(max(0, math.floor((z0 - pad + EXT) / S)))
        j1 = int(min(N - 1, math.ceil((z1 + pad + EXT) / S)))
        M[j0:j1 + 1, i0:i1 + 1] = 1.0
    return M


# ---------------------------------------------------------------- tipos sorteados
def sorteia_vila(rng):
    r = rng.random()
    if r < 0.40:
        return 'casa', 1, rng.uniform(9, 13), rng.uniform(8, 11)
    if r < 0.66:
        return 'casa', 2, rng.uniform(9, 12), rng.uniform(8, 10)
    if r < 0.82:
        return 'loja', 1, rng.uniform(10, 14), rng.uniform(9, 12)
    if r < 0.90:
        return 'sobrado', 3, rng.uniform(11, 14), rng.uniform(10, 12)
    if r < 0.95:
        return 'galpao', 1, rng.uniform(12, 16), rng.uniform(10, 14)
    return 'ruina', 1, rng.uniform(8, 12), rng.uniform(7, 10)


EST_VILA = ['adobe', 'adobe', 'adobe', 'reboco', 'reboco', 'tijolo']


def frente_rua(P, lugar, ax, c0, a0, a1, lado, meia_rua, rng, ocupa=0.8, recuo=(2.5, 4.5)):
    """casas viradas para uma rua reta: ax 'z' = rua no sentido norte-sul em x=c0 (a = z), 'x' = rua leste-oeste em z=c0"""
    t = a0 + rng.uniform(0, 6)
    while t < a1:
        tipo, n, w, d = sorteia_vila(rng)
        if rng.random() > ocupa:
            t += w + rng.uniform(3, 8)
            continue
        rec = rng.uniform(*recuo)
        off = meia_rua + rec + d * 0.5
        if ax == 'z':
            x = c0 + lado * off
            z = t + w * 0.5
            k = 3 if lado > 0 else 1
        else:
            x = t + w * 0.5
            z = c0 + lado * off
            k = 2 if lado > 0 else 0
        est = EST_VILA[int(rng.integers(len(EST_VILA)))] if tipo != 'galpao' else 'metal'
        kw = {}
        if tipo == 'loja' or (tipo == 'casa' and rng.random() < 0.35):
            kw['varanda'] = round(float(rng.uniform(2.4, 3.2)), 2)
        if tipo == 'casa' and n == 1 and rng.random() < 0.45:
            kw['escada_fora'] = 1          # escada de fora até a laje
        b = P.add(tipo, lugar, x, z, k, w, d, n, est, **kw)
        t += w + rng.uniform(2.5, 7.0) if b else 2.0


def vila(P, rng):
    L = 'vila'
    # praça (sem prédios) e a quadra dos prédios grandes
    P.livre(-510, -452, -10, 52)
    P.add('prefeitura', L, -441, 21, 3, 18, 13, 2, 'reboco', forcar=True, torre=1, varanda=2.6)
    P.add('hotel', L, -536, 22, 1, 15, 12, 3, 'reboco', forcar=True, varanda=2.6)
    P.add('banco', L, -481, 70.5, 2, 13, 10, 2, 'tijolo', forcar=True)
    P.add('mercado', L, -449, 73, 2, 18, 13, 1, 'reboco', forcar=True, varanda=3.0)
    P.obj('caixa_agua', -460, 44, 0.0, 1.0)
    P.obj('poco', -481, 21, 0.0, 1.0)
    for (x, z) in [(-500, 0), (-462, 0), (-500, 42), (-470, 42)]:
        P.obj('palmeira', x, z, None, float(rng.uniform(0.9, 1.15)))
    for (x, z) in [(-492, 10), (-470, 10), (-492, 32), (-470, 32)]:
        P.obj('banco_praca', x, z, 0.0 if x < -480 else math.pi, 1.0)
    P.obj('coreto', -481, 40, 0.0, 1.0)
    # ruas: principal (x=-520) e as três transversais
    frente_rua(P, L, 'z', -520, -110, 220, -1, 4.5, rng)
    frente_rua(P, L, 'z', -520, -110, 220, 1, 4.5, rng)
    for zr in (-20, 60, 140):
        frente_rua(P, L, 'x', zr, -660, -530, -1, 3.0, rng)
        frente_rua(P, L, 'x', zr, -660, -530, 1, 3.0, rng)
        frente_rua(P, L, 'x', zr, -510, -380, -1, 3.0, rng)
        frente_rua(P, L, 'x', zr, -510, -380, 1, 3.0, rng)
    # fundos: galpões e casinhas soltas
    for _ in range(14):
        x = rng.uniform(-650, -390)
        z = rng.uniform(-120, 210)
        tipo = 'barraco' if rng.random() < 0.6 else 'galpao'
        w = rng.uniform(5, 7) if tipo == 'barraco' else rng.uniform(10, 14)
        d = rng.uniform(4, 6) if tipo == 'barraco' else rng.uniform(8, 11)
        P.add(tipo, L, x, z, int(rng.integers(4)), w, d, 1, 'madeira' if tipo == 'barraco' else 'metal', folga=4.0)


def posto(P, rng):
    L = 'posto'
    P.add('posto_cobertura', L, 380, -321, 0, 26, 14, 1, 'concreto', forcar=True, alicerce=0.15)
    P.add('loja_posto', L, 380, -343, 0, 16, 10, 1, 'reboco', forcar=True)
    P.add('oficina', L, 344, -338, 0, 15, 12, 1, 'metal', forcar=True)
    P.add('lanchonete', L, 345, -283.5, 2, 17, 10, 1, 'reboco', forcar=True, varanda=2.6)
    P.add('motel', L, 444, -282.5, 2, 33, 9, 2, 'reboco', forcar=True, varanda=2.4)
    P.obj('placa_posto', 412, -313, 0.0, 1.0)
    P.obj('outdoor', 300, -313, 0.0, 1.0)
    P.obj('outdoor', 500, -289, math.pi, 1.0)
    P.obj('tanque_comb', 402, -350, 0.0, 1.0)
    for i in range(4):
        P.obj('carro_velho', 330 + i * 7.5, -357, math.pi * 0.5 + rng.uniform(-0.2, 0.2), 1.0)


def mina(P, rng):
    L = 'mina'
    P.add('usina', L, 500, -712, 1, 30, 20, 1, 'metal', forcar=True, alto=11.0)
    P.add('escritorio', L, 566, -612, 0, 15, 10, 2, 'reboco', forcar=True)
    for i, x in enumerate((650, 676, 702)):
        P.add('alojamento', L, x, -606, 0, 20, 8, 1, 'madeira', forcar=True)
    P.add('galpao', L, 724, -676, 3, 16, 12, 1, 'metal', forcar=True)
    P.add('galpao', L, 512, -640, 0, 12, 10, 1, 'metal')
    P.obj('torre_mina', 536, -770, 0.0, 1.0)
    P.obj('esteira', 520, -735, 0.0, 1.0)
    for (x, z) in [(560, -800), (680, -820), (720, -740)]:
        P.obj('monte_minerio', x, z, None, float(rng.uniform(0.8, 1.3)))
    for (x, z) in [(600, -650), (612, -652)]:
        P.obj('tanque_comb', x, z, 0.0, 1.0)
    for i in range(5):
        P.obj('vagonete', 520 + i * 4.0, -750, 0.0, 1.0)     # no plano (antes os últimos ficavam na beira da cava)


def estacao(P, rng):
    L = 'estacao'
    # trilho plano na estação (terreno.nivelar_estacao): plataforma 0,6 m acima dele e o prédio no nível da plataforma
    # (a porta da frente dá na plataforma; antes ficava 2,2 m acima dela, com a ponta da plataforma voando)
    rp = np.array(P.rail['p'])
    rh = np.array(P.rail['h'])
    m = (rp[:, 0] >= 400) & (rp[:, 0] <= 490) & (np.abs(rp[:, 1] - 141.0) < 20.0)
    kw_e = {}
    kw_p = {'alicerce': 0.0, 'rampa': 4.0}
    if m.any():
        nivel = round(float(rh[m].mean()) + 0.6, 3)
        kw_e['y_chao'] = nivel
        kw_p['y_chao'] = nivel
    P.add('estacao', L, 450, 157, 2, 24, 12, 2, 'tijolo', forcar=True, **kw_e)
    P.add('plataforma', L, 445, 146.5, 2, 90, 6, 1, 'concreto', forcar=True, **kw_p)
    P.add('armazem', L, 420, 116, 0, 26, 14, 1, 'metal', forcar=True)
    P.add('armazem', L, 490, 116, 0, 26, 14, 1, 'metal', forcar=True)
    P.add('casa', L, 520, 168, 2, 10, 9, 1, 'tijolo')
    P.add('casa', L, 370, 174, 2, 10, 8, 2, 'tijolo')
    P.obj('caixa_agua', 536, 160, 0.0, 1.1)          # no plano atrás da casa (antes no barranco, pé enterrado)
    for x in (300, 313.5, 327, 580, 593.5, 607, 620.5):
        P.obj('vagao', x, 140, 0.0, 1.0)


def base(P, rng):
    L = 'base'
    x0, x1, z0, z1 = 520, 720, 606, 770
    P.livre(545, 600, 680, 725)          # pátio / heliponto
    P.obj('muro_base', (x0 + x1) * 0.5, (z0 + z1) * 0.5, 0.0, 1.0)
    P.add('qg', L, 612, 640, 0, 22, 14, 3, 'concreto', forcar=True)
    for z in (652, 682, 712):
        P.add('quartel', L, 694, z, 3, 26, 9, 1, 'concreto', forcar=True)
    P.add('hangar', L, 586, 748, 2, 32, 24, 1, 'metal', forcar=True, alto=10.0)
    P.add('galpao', L, 652, 750, 2, 20, 12, 1, 'metal', forcar=True)
    P.add('bunker', L, 548, 636, 0, 9, 7, 1, 'concreto', forcar=True)
    P.add('bunker', L, 650, 704, 1, 9, 7, 1, 'concreto', forcar=True)
    for (x, z) in [(x0 + 6, z0 + 6), (x1 - 6, z0 + 6), (x0 + 6, z1 - 6), (x1 - 6, z1 - 6)]:
        P.add('torre_vigia', L, x, z, 0, 4.4, 4.4, 1, 'concreto', forcar=True)
    P.obj('heliponto', 572, 702, 0.0, 1.0)
    P.obj('torre_radio', 706, 742, 0.0, 1.0)
    for i in range(6):
        P.obj('conteiner', 540 + i * 3.0, 768 - 4.0, math.pi * 0.5, 1.0)
    for (x, z, r) in [(530, 700, 0.0), (530, 724, 0.0), (630, 615, math.pi * 0.5), (650, 615, math.pi * 0.5)]:
        P.obj('sacos', x, z, r, 1.0)


def avioes(P, rng):
    L = 'avioes'
    P.add('hangar', L, -650, 556, 0, 30, 24, 1, 'metal', forcar=True, alto=9.0)
    P.add('torre_controle', L, -598, 548, 0, 7, 7, 4, 'concreto', forcar=True)
    P.add('escritorio', L, -560, 548, 0, 14, 9, 1, 'reboco', forcar=True)
    P.livre(-720, -400, 585, 740)
    k = 0
    for row, zz in enumerate((612, 664, 716)):
        x = -700 + rng.uniform(0, 20)
        while x < -420:
            big = rng.random() < 0.4
            tipo = 'aviao_grande' if big else 'aviao_pequeno'
            P.obj(tipo, x, zz + rng.uniform(-6, 6), math.pi * 0.5 + rng.uniform(-0.5, 0.5) + (math.pi if row == 1 else 0.0), 1.0)
            x += (44 if big else 26) + rng.uniform(4, 18)
            k += 1


def oasis(P, rng):
    L = 'oasis'
    P.add('pousada', L, -700, -566, 1, 15, 11, 2, 'adobe', forcar=True, varanda=2.6)
    P.add('casa', L, -575, -560, 3, 10, 9, 1, 'adobe', forcar=True)
    P.add('casa', L, -720, -625, 1, 9, 8, 1, 'adobe')
    P.add('ruina', L, -585, -650, 2, 12, 9, 1, 'adobe')
    P.add('ruina', L, -690, -672, 0, 10, 8, 1, 'adobe')
    for (x, z) in [(-618, -555), (-632, -555), (-646, -555)]:
        P.obj('tenda', x, z, 0.0, 1.0)
    P.obj('poco', -665, -552, 0.0, 1.0)
    (cx, cz), (ax, az) = (-640, -612), (44.0, 28.0)
    for i in range(34):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(1.15, 1.9)
        x = cx + math.cos(a) * ax * r
        z = cz + math.sin(a) * az * r
        P.obj('palmeira', x, z, None, float(rng.uniform(0.8, 1.25)))


def fazenda(P, rng):
    L = 'fazenda'
    P.add('casa_fazenda', L, 52, 636, 0, 15, 11, 2, 'madeira', forcar=True, varanda=2.6)
    P.add('celeiro', L, 104, 628, 0, 22, 15, 1, 'madeira', forcar=True, alto=8.5)
    P.add('galpao', L, 98, 690, 2, 12, 9, 1, 'metal', forcar=True)
    P.add('casa', L, 10, 688, 2, 9, 8, 1, 'madeira')
    for (x, z) in [(140, 612), (147, 624), (154, 612)]:
        P.obj('silo', x, z, 0.0, 1.0)
    P.obj('cata_vento', 22, 620, 0.0, 1.0)
    P.obj('caixa_agua', 34, 610, 0.0, 0.9)
    for i in range(14):
        P.obj('feno', 120 + rng.uniform(-14, 14), 655 - rng.uniform(4, 10) - 10, None, 1.0)
    P.obj('trator', 80, 672, 0.4, 1.0)
    # cercas da roça (ao sul da estrada)
    P.obj('cerca_roca', 70, 712, 0.0, 1.0)


def observatorio(P, rng):
    """observatório no alto da mesa: a rampa chega no portão do oeste; o acesso passa pelo estacionamento (laboratório
    ao norte) e acaba na praça da cúpula grande. Cúpulas pequenas e torre ao sul, radiotelescópios a leste, painéis
    solares, caixa d'água, postes, placa e a cerca de alambrado perto da beira (portões pequenos e buracos para quem
    sobe pelos lados)"""
    L = 'observatorio'
    cx, cz = -70.0, -130.0
    za = -151.0                                     # eixo do acesso (portão -> cúpula)
    P.add('observatorio', L, -60, za, 3, 22, 22, 1, 'reboco', forcar=True, alicerce=0.3, parte='cupula')
    P.add('observatorio', L, -112, -173.5, 0, 18, 10, 2, 'reboco', forcar=True, alicerce=0.3, parte='lab')
    P.add('observatorio', L, -96, -101, 2, 8, 8, 1, 'reboco', forcar=True, alicerce=0.25, parte='cupula_p', fenda=-35, elev=52)
    P.add('observatorio', L, -80, -96, 2, 8, 8, 1, 'reboco', forcar=True, alicerce=0.25, parte='cupula_p', fenda=140, elev=36)

    def piso(x, z, rot, w, d, tipo):
        P.objetos.append(['piso_obs', round(x, 2), round(z, 2), round(rot, 3), 1.0, w, d, tipo])
        hx, hz = (w, d) if abs(math.sin(rot)) < 0.5 else (d, w)
        P.rects.append((x - hx * 0.5 - 0.5, x + hx * 0.5 + 0.5, z - hz * 0.5 - 0.5, z + hz * 0.5 + 0.5))
    piso(-137.0, za, 0.0, 18.0, 6.5, 'asfalto')
    piso(-114.0, za, 0.0, 28.0, 15.0, 'vagas')
    piso(-90.0, za, 0.0, 20.0, 6.5, 'asfalto')
    piso(-76.2, za, 0.0, 7.6, 12.0, 'calcada')
    piso(-112.0, -163.6, math.pi * 0.5, 9.8, 3.5, 'calcada')
    # postes de luz (o braço vira para o asfalto)
    for (x, z, r) in [(-143, za + 4.6, math.pi), (-130, za + 4.6, math.pi), (-121, za + 8.8, math.pi), (-107, za + 8.8, math.pi),
                      (-121, za - 8.8, 0.0), (-98, za + 4.6, math.pi), (-84, za - 4.6, 0.0)]:
        P.obj('poste_obs', x, z, r, 1.0)
    obj_area(P, 'placa_obs', -141.0, za + 7.5, math.pi * 0.5, 1.0, 2.8)
    obj_area(P, 'caixa_agua', -128.5, -176.0, 0.3, 1.0, 2.5)
    obj_area(P, 'antena', -98.5, -171.0, 0.0, 1.0, 1.2)
    obj_area(P, 'antena', -98.5, -176.0, 0.15, 1.0, 1.2)
    # radiotelescópios: o grande no nordeste do topo, o pequeno a leste
    for (x, z, rot, esc, el) in [(-28.0, -182.0, 2.5, 1.0, 52.0), (-22.0, -126.0, 1.3, 0.6, 32.0)]:
        P.objetos.append(['radiotelescopio', x, z, rot, esc, el])
        r = 9.0 * esc
        P.rects.append((x - r, x + r, z - r, z + r))
    obj_area(P, 'torre_radio', -120.0, -112.0, 0.4, 1.0, 6.0)
    for i in range(3):
        obj_area(P, 'solar_obs', -48.0, -98.0 + i * 5.2, 0.0, 1.0, 3.2)
    # cerca ~7 m para dentro da beira; no acesso ela entra (corda reta no x do portão, longe da rampa)
    top = hgt(P.H, cx, cz)
    pol = []
    for k in range(32):
        a = math.tau * k / 32
        r = 0.0
        while r < 130.0 and hgt(P.H, cx + math.sin(a) * r, cz + math.cos(a) * r) > top - 1.5:
            r += 0.5
        pol.append((a, cx + math.sin(a) * (r - 7.0), cz + math.cos(a) * (r - 7.0)))
    xg = -146.0
    c0 = (xg, za - 12.5)
    c1 = (xg, za + 9.5)
    a0 = math.atan2(c0[0] - cx, c0[1] - cz) % math.tau
    a1 = math.atan2(c1[0] - cx, c1[1] - cz) % math.tau
    pts = []
    for (a, x, z) in pol:
        if a0 - 0.08 < a < a1 + 0.08:
            continue
        if a > a1 and not any(abs(p[0] - c0[0]) < 0.01 and abs(p[1] - c0[1]) < 0.01 for p in pts):
            pts.append(c0)
            pts.append(c1)
        pts.append((x, z))
    pts = [[round(x, 2), round(z, 2)] for (x, z) in pts]
    # portões [x, z, largura, tipo]: 0 = portão (o grande é de correr), 1 = buraco (tela caída no chão)
    gates = [[xg, za, 8.0, 0]]
    n = len(pts)
    for (ang, tp) in [(0.0, 0), (95.0, 0), (180.0, 0), (45.0, 1), (215.0, 1), (305.0, 1)]:
        best = None
        for i in range(n):
            x = (pts[i][0] + pts[(i + 1) % n][0]) * 0.5
            z = (pts[i][1] + pts[(i + 1) % n][1]) * 0.5
            d = abs((math.atan2(x - cx, z - cz) - math.radians(ang) + math.pi) % math.tau - math.pi)
            if best is None or d < best[0]:
                best = (d, x, z)
        gates.append([round(best[1], 2), round(best[2], 2), 1.6 if tp == 0 else 3.4, tp])
    P.objetos.append(['cerca_obs', cx, cz, 0.0, 1.0, pts, gates])


# ---------------------------------------------------------------- lugares novos (0.99.206)
def obj_area(P, tipo, x, z, rot, esc, r):
    """objeto grande: também ocupa um quadrado (nada de prédio, cacto ou pedra em cima dele)"""
    P.obj(tipo, x, z, rot, esc)
    P.rects.append((x - r, x + r, z - r, z + r))


def tenta(P, tipo, lugar, x, z, k, w, d, n, est, rng, giro=6.0, **kw):
    """põe o prédio no ponto ou, se não couber, em até 10 pontos perto (sem forçar: nunca em cima de estrada,
    ferrovia ou outro prédio)"""
    b = P.add(tipo, lugar, x, z, k, w, d, n, est, **kw)
    t = 0
    while b is None and t < 10:
        t += 1
        b = P.add(tipo, lugar, x + rng.uniform(-giro, giro), z + rng.uniform(-giro, giro), k, w, d, n, est, **kw)
    return b


def parada(P, rng):
    """Parada 47: parada de caminhões na ponta oeste da rodovia (lanchonete, motel, oficina, galpão)"""
    L = 'parada'
    tenta(P, 'lanchonete', L, -800, -323, 0, 17, 10, 1, 'reboco', rng, varanda=2.6)
    tenta(P, 'motel', L, -756, -329, 0, 28, 9, 2, 'reboco', rng, varanda=2.4)
    tenta(P, 'oficina', L, -830, -275, 2, 15, 12, 1, 'metal', rng)
    tenta(P, 'galpao', L, -800, -262, 2, 14, 11, 1, 'metal', rng)
    tenta(P, 'trailer', L, -742, -272, 1, 9, 3.4, 1, 'metal', rng)
    tenta(P, 'trailer', L, -741, -256, 1, 9, 3.4, 1, 'metal', rng)
    tenta(P, 'barraco', L, -846, -330, 0, 6, 5, 1, 'madeira', rng)
    obj_area(P, 'outdoor', -716, -318, 0.0, 1.0, 3.0)
    obj_area(P, 'tanque_comb', -826, -348, 0.0, 1.0, 3.0)
    for i in range(3):
        obj_area(P, 'carro_velho', -818 + i * 8.0, -287.5, math.pi * 0.5 + rng.uniform(-0.15, 0.15), 1.0, 3.0)
    for i in range(2):
        obj_area(P, 'conteiner', -780 + i * 3.0, -246, math.pi * 0.5, 1.0, 4.0)


def ferro_velho(P, rng):
    """Ferro-Velho: pátio de sucata na ponta leste da rodovia (carros velhos, contêineres, galpão e oficina)"""
    L = 'ferro_velho'
    tenta(P, 'galpao', L, 800, -277, 0, 16, 12, 1, 'metal', rng)
    tenta(P, 'oficina', L, 834, -281, 0, 13, 10, 1, 'metal', rng)
    tenta(P, 'barraco', L, 772, -226, 2, 6, 5, 1, 'madeira', rng)
    tenta(P, 'trailer', L, 762, -283, 1, 9, 3.4, 1, 'metal', rng)
    for i in range(14):
        x = 792 + (i % 7) * 6.5 + rng.uniform(-0.8, 0.8)
        z = -214 + (i // 7) * 9.0 + rng.uniform(-0.8, 0.8)
        obj_area(P, 'carro_velho', x, z, float(rng.uniform(0, math.tau)), 1.0, 3.0)
    for i in range(3):
        obj_area(P, 'conteiner', 764 + i * 3.0, -196, math.pi * 0.5, 1.0, 4.0)
    obj_area(P, 'tanque_comb', 852, -302, 0.0, 1.0, 3.0)
    obj_area(P, 'outdoor', 716, -238, math.pi, 1.0, 3.0)


def patio(P, rng):
    """Pátio de Trens: fim da linha a oeste (armazém, depósito de locomotivas, escritório e vagões parados)"""
    L = 'patio'
    tenta(P, 'armazem', L, -800, 331, 2, 26, 14, 1, 'metal', rng)
    tenta(P, 'galpao', L, -752, 329, 2, 16, 12, 1, 'metal', rng, alto=8.0)
    tenta(P, 'escritorio', L, -836, 268, 0, 14, 9, 1, 'tijolo', rng)
    tenta(P, 'casa', L, -742, 266, 0, 10, 8, 1, 'tijolo', rng)
    tenta(P, 'barraco', L, -812, 262, 0, 6, 5, 1, 'madeira', rng)
    obj_area(P, 'caixa_agua', -826, 244, 0.0, 1.1, 4.0)
    for x in (-858.0, -844.5, -831.0):
        P.obj('vagao', x, 300, 0.0, 1.0)
    for i in range(4):
        obj_area(P, 'conteiner', -781 + i * 3.0, 354, math.pi * 0.5, 1.0, 4.0)


def pedreira(P, rng):
    """Pedreira: britador, galpão, escritório e montes de pedra no fim leste da ferrovia"""
    L = 'pedreira'
    tenta(P, 'usina', L, 832, 67, 0, 22, 14, 1, 'metal', rng, alto=9.0)
    tenta(P, 'galpao', L, 776, 80, 0, 14, 10, 1, 'metal', rng)
    tenta(P, 'escritorio', L, 842, 143, 2, 12, 8, 1, 'reboco', rng)
    tenta(P, 'barraco', L, 790, 152, 2, 6, 5, 1, 'madeira', rng)
    for (x, z, e) in [(774, 60, 1.2), (800, 60, 1.0), (856, 36, 1.1), (764, 136, 0.9)]:   # no chão plano, longe do paredão
        obj_area(P, 'monte_minerio', x, z, None, e, 8.0)
    obj_area(P, 'trator', 812, 52, 0.6, 1.0, 3.5)
    obj_area(P, 'tanque_comb', 760, 66, 0.0, 1.0, 3.0)
    # vagões parados na ponta da linha (a ferrovia desce de (800, 108) para (876, 96))
    rot = math.atan2(12.0, 76.0)
    for x in (828.0, 841.5, 855.0):
        P.obj('vagao', x, 108.0 - 12.0 * (x - 800.0) / 76.0, rot, 1.0)


def encruzilhada(P, rng):
    """Encruzilhada: povoado onde a estrada da vila cruza a ferrovia (passagem de nível)"""
    L = 'encruzilhada'
    cx, cz = -84.0, 203.0
    ux, uz = 0.814, 0.581            # direção da estrada vila -> fazenda
    nx, nz = -uz, ux
    lista = [('loja', 1, 13, 10, 'reboco', {'varanda': 2.8}), ('casa', 2, 11, 9, 'tijolo', {}),
             ('casa', 1, 10, 9, 'adobe', {'escada_fora': 1}), ('casa', 1, 10, 8, 'reboco', {'varanda': 2.6}),
             ('galpao', 1, 14, 10, 'metal', {}), ('sobrado', 2, 12, 10, 'reboco', {}), ('ruina', 1, 10, 8, 'adobe', {}),
             ('casa', 1, 9, 8, 'adobe', {}), ('casa', 2, 10, 9, 'reboco', {})]
    vagas = [(s, lado) for s in (-84, -64, -44, -26, 30, 48, 66, 84) for lado in (-1, 1)]
    ordem = rng.permutation(len(vagas))
    i = 0
    for j in ordem:
        if i >= len(lista):
            break
        s, lado = vagas[int(j)]
        tipo, n, w, d, est, kw = lista[i]
        off = 3.0 + float(rng.uniform(4.0, 7.0)) + max(w, d) * 0.5
        x = cx + ux * s + nx * lado * off
        z = cz + uz * s + nz * lado * off
        ang = math.atan2(-nx * lado, -nz * lado)
        k = int(round(ang / (math.pi * 0.5))) % 4
        if P.add(tipo, L, x, z, k, w, d, n, est, folga=4.0, **kw):
            i += 1
    # casinha do guarda da passagem de nível
    for (s, lado) in ((-16, -1), (-16, 1), (14, 1), (14, -1)):
        x = cx + ux * s + nx * lado * 9.0
        z = cz + uz * s + nz * lado * 9.0
        if P.add('barraco', L, x, z, 0, 5, 4.5, 1, 'madeira', folga=2.0, estrada=1.5):
            break
    for (x, z, tipo, r) in [(-60, 250, 'caixa_agua', 4.0), (-128, 170, 'poco', 2.5), (-30, 236, 'outdoor', 3.0),
                            (-146, 150, 'carro_velho', 3.0)]:
        if P.cabe({'x': x, 'z': z, 'k': 0, 'w': 2 * r, 'd': 2 * r}, 1.0, 2.0):
            obj_area(P, tipo, x, z, None if tipo != 'outdoor' else 0.6, 1.0, r)


def espalhados(P, rng, roads):
    """casinhas e barracos soltos perto das estradas, fora dos locais"""
    lug = P.info['lugares']
    n = 0
    tent = 0
    while n < 26 and tent < 3000:
        tent += 1
        r = roads[int(rng.integers(len(roads)))]
        p = np.array(r['p'])
        i = int(rng.integers(len(p)))
        if i == 0 or i >= len(p) - 1:
            continue
        x, z = p[i]
        tx, tz = p[i + 1] - p[i - 1]
        L = math.hypot(tx, tz) + 1e-6
        nx, nz = -tz / L, tx / L
        side = 1 if rng.random() < 0.5 else -1
        off = r['w'] * 0.5 + rng.uniform(9, 22)
        x += nx * side * off
        z += nz * side * off
        if any(math.hypot(x - v['c'][0], z - v['c'][1]) < v['r'] + 40 for v in lug.values()):
            continue
        # vira para a estrada (giro mais perto da direção)
        ang = math.atan2(-nx * side, -nz * side)
        k = int(round(ang / (math.pi * 0.5))) % 4
        k = {0: 0, 1: 1, 2: 2, 3: 3}[k]
        tipo = ['barraco', 'barraco', 'casa', 'casa', 'galpao', 'ruina', 'trailer'][int(rng.integers(7))]
        dims = {'barraco': (6, 5), 'casa': (10, 9), 'galpao': (13, 10), 'ruina': (10, 8), 'trailer': (9, 3.4)}[tipo]
        est = {'barraco': 'madeira', 'casa': 'adobe', 'galpao': 'metal', 'ruina': 'adobe', 'trailer': 'metal'}[tipo]
        b = P.add(tipo, 'solto', x, z, k, dims[0] * rng.uniform(0.9, 1.15), dims[1] * rng.uniform(0.9, 1.15), 1, est, folga=8.0)
        if b:
            n += 1


def decoracao(P, rng, H, info):
    """cactos, arbustos, pedras e árvores secas espalhados (não nas estradas, prédios, cânion fundo ou lago)"""
    gz, gx = np.gradient(H, S)
    slope = np.sqrt(gx * gx + gz * gz)
    lug = info['lugares']

    def ok(x, z, folga=3.0):
        if P.borda(x, z) > 960:
            return False
        for (a0, a1, c0, c1) in P.rects:
            if a0 - folga < x < a1 + folga and c0 - folga < z < c1 + folga:
                return False
        if P.dist_estrada(x, x, z, z) < 2.5:
            return False
        lx, lz = info['lago']['c']
        if ((x - lx) / 44.0) ** 2 + ((z - lz) / 28.0) ** 2 < 1.3:
            return False
        return True

    def sl(x, z):
        i = int(round((x + EXT) / S))
        j = int(round((z + EXT) / S))
        return slope[j, i]

    cont = {}
    for tipo, alvo, smax, esc in [('cacto', 900, 0.45, (0.7, 1.35)), ('cacto_bola', 700, 0.5, (0.7, 1.3)),
                                  ('arbusto', 3200, 0.7, (0.6, 1.4)), ('pedra', 1100, 1.2, (0.5, 2.6)),
                                  ('arvore_seca', 160, 0.4, (0.8, 1.3)), ('pedra_grande', 120, 0.5, (0.9, 1.6))]:
        k = 0
        t = 0
        while k < alvo and t < alvo * 30:
            t += 1
            x = rng.uniform(-1000, 1000)
            z = rng.uniform(-1000, 1000)
            if sl(x, z) > smax:
                continue
            # dentro dos locais: menos plantas (só nas beiradas)
            dentro = False
            for v in lug.values():
                d = math.hypot(x - v['c'][0], z - v['c'][1])
                if d < v['r'] * 0.8:
                    dentro = True
            if dentro and rng.random() < 0.85:
                continue
            if not ok(x, z, 2.0 if tipo in ('arbusto', 'pedra') else 4.0):
                continue
            P.obj(tipo, x, z, None, float(rng.uniform(*esc)))
            k += 1
        cont[tipo] = k
    # pedras na beira do cânion e nas encostas (fora do mapa jogável também: dá volume às montanhas de perto)
    k = 0
    t = 0
    while k < 500 and t < 20000:
        t += 1
        x = rng.uniform(-1000, 1000)
        z = rng.uniform(-1000, 1000)
        i = int(round((x + EXT) / S))
        j = int(round((z + EXT) / S))
        if info['canyon_d'][j, i] > info['canyon_wb'][j, i] + 40.0 or slope[j, i] > 1.3:
            continue
        if not ok(x, z):
            continue
        P.obj('pedra', x, z, None, float(rng.uniform(0.8, 3.0)))
        k += 1
    cont['pedra_canyon'] = k
    return cont


def montar(H, info, roads, rail):
    rng = np.random.default_rng(12)
    P = Planta(H, roads, rail, info, rng)
    vila(P, rng)
    posto(P, rng)
    mina(P, rng)
    estacao(P, rng)
    base(P, rng)
    avioes(P, rng)
    oasis(P, rng)
    fazenda(P, rng)
    observatorio(P, rng)
    parada(P, rng)
    ferro_velho(P, rng)
    patio(P, rng)
    pedreira(P, rng)
    encruzilhada(P, rng)
    espalhados(P, rng, roads)
    H = P.aplainar()
    return H, P
