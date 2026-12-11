# Texturas do colete (tools/make_equip.py), feitas em código (numpy): cor, relevo (mapa de normais) e
# oclusão/aspereza/metal (R/G/B), uma folha de 1024 px para os dois personagens.
# As regiões da folha e o contorno das placas vêm do próprio make_equip.py (ATLAS, MARGEM, FORMA, contorno_norm),
# então debrum, costuras, velcro, cortes a laser, zíperes e alças de reforço ficam no lugar certo da malha.
# Desenho próprio: lona coyote, debrum na beirada de tudo, painel de velcro no peito, fileiras de cortes a laser,
# dois zíperes de engate nas costas (para painéis), porta-carregadores com elástico e puxador emborrachado.
#   python3 tools/make_equip_tex.py <pasta de saída> [prévia.png]
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_equip as me  # noqa: E402

TEX = me.TEX_PX
MG = me.MARGEM * TEX
AA = 0.05          # antisserrilhado das bordas (cm)

# medidas médias das peças (cm): a mesma folha serve para os dois corpos
MED = {
    "frente": (28.0, 29.5),
    "costas": (28.5, 30.5),
    "faixa": (26.0, 13.5),     # comprimento da volta, altura da face de fora
    "alca": (44.0, 4.4),
    "bolsa": (7.8, 10.5, 2.95),
    "pente": (6.3, 5.85, 1.95),
    "debrum": (13.0, 2.96),
}


def rgb(*c):
    return np.array(c, float) / 255.0


COYOTE = rgb(114, 94, 69)
DEBRUM = rgb(97, 80, 59)
LINHA = rgb(150, 130, 100)
VELCRO = rgb(116, 98, 76)
ELASTICO = rgb(88, 74, 57)
BORRACHA = rgb(52, 48, 43)
POLIMERO = rgb(37, 37, 36)
FIVELA = rgb(30, 30, 29)
DENTE = rgb(48, 43, 36)
METAL = rgb(112, 108, 100)
FORRO = rgb(48, 45, 40)
POEIRA = rgb(150, 136, 112)


# ======================= ruído =======================
_MUL = [np.uint64(0x9E3779B1), np.uint64(0x85EBCA77), np.uint64(0xC2B2AE3D)]


def _hash(ix, iy, iz, seed):
    m = np.uint64(0xFFFFFFFF)
    h = np.full(np.shape(ix), (seed * 2654435761 + 12345) & 0xFFFFFFFF, dtype=np.uint64)
    for k, v in enumerate((ix, iy, iz)):
        v = np.asarray(v).astype(np.int64).astype(np.uint64)
        h = (h ^ ((v * _MUL[k]) & m)) & m
        h = (h * np.uint64(0x27D4EB2F)) & m
        h = h ^ (h >> np.uint64(15))
    return (h & np.uint64(0xFFFFFF)).astype(np.float64) / float(0xFFFFFF)


def vnoise(a, b, freq, seed):
    qa, qb = a * freq, b * freq
    ia, ib = np.floor(qa), np.floor(qb)
    fa, fb = qa - ia, qb - ib
    ua, ub = fa * fa * (3 - 2 * fa), fb * fb * (3 - 2 * fb)
    out = 0.0
    for da in (0, 1):
        for db in (0, 1):
            w = (ua if da else 1 - ua) * (ub if db else 1 - ub)
            out = out + w * _hash(ia + da, ib + db, 0, seed)
    return out


def fbm(a, b, freq, octaves, seed):
    tot, amp, s = 0.0, 1.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise(a, b, freq * (2.03 ** o), seed + 17 * o)
        s += amp
        amp *= 0.5
    return tot / s


def box_blur(h, r):
    p = np.pad(h, r + 1, mode="edge")
    c = p.cumsum(0).cumsum(1)
    k = 2 * r + 1
    s = c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]
    return s[:h.shape[0], :h.shape[1]] / (k * k)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def dentro(d, aa=AA):
    """máscara 0..1 de uma distância com sinal (negativa dentro)"""
    return np.clip(0.5 - d / aa, 0.0, 1.0)


def to_normal(h, sx, sy):
    """alturas (cm) -> normais; sx, sy = cm por pixel; y da imagem para baixo, verde = para cima"""
    p = np.pad(h, 1, mode="edge")
    gx = (p[1:-1, 2:] - p[1:-1, :-2]) / (2 * sx)
    gup = (p[:-2, 1:-1] - p[2:, 1:-1]) / (2 * sy)
    n = np.stack([-gx, -gup, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


# ======================= formas =======================
def ret_redondo(x, z, cx, cz, hx, hz, r):
    """distância com sinal a um retângulo de cantos redondos (centro, meias medidas, raio)"""
    qx = np.abs(x - cx) - (hx - r)
    qz = np.abs(z - cz) - (hz - r)
    fora = np.hypot(np.maximum(qx, 0), np.maximum(qz, 0))
    return fora + np.minimum(np.maximum(qx, qz), 0) - r


def polilinha(x, z, P, fechada=False):
    """distância (sem sinal) até a polilinha P e a posição ao longo dela (cm)"""
    Q = np.vstack([P, P[:1]]) if fechada else P
    best = np.full(x.shape, np.inf)
    along = np.zeros(x.shape)
    acc = 0.0
    for i in range(len(Q) - 1):
        a, b = Q[i], Q[i + 1]
        ab = b - a
        L2 = max(ab.dot(ab), 1e-12)
        t = np.clip(((x - a[0]) * ab[0] + (z - a[1]) * ab[1]) / L2, 0, 1)
        dx = x - (a[0] + t * ab[0])
        dz = z - (a[1] + t * ab[1])
        d = np.hypot(dx, dz)
        m = d < best
        best = np.where(m, d, best)
        along = np.where(m, acc + t * math.sqrt(L2), along)
        acc += math.sqrt(L2)
    return best, along


def poligono_sdf(x, z, P):
    """distância com sinal (negativa dentro) ao polígono fechado P e a posição ao longo da beirada"""
    d, along = polilinha(x, z, P, fechada=True)
    Q = np.vstack([P, P[:1]])
    ins = np.zeros(x.shape, bool)
    for i in range(len(Q) - 1):
        a, b = Q[i], Q[i + 1]
        cruza = ((a[1] > z) != (b[1] > z))
        xi = a[0] + (z - a[1]) * (b[0] - a[0]) / (b[1] - a[1] + 1e-12)
        ins ^= cruza & (x < xi)
    return np.where(ins, -d, d), along


def costura(d, along, at, period=0.36, duty=0.62, width=0.08):
    """pontos de costura a 'at' cm para dentro de uma borda (d negativa dentro); along = posição ao longo da borda"""
    across = 1.0 - ss(width * 0.45, width, np.abs(d + at))
    ph = np.mod(along / period, 1.0)
    dash = ss(0.0, 0.1, ph) * (1.0 - ss(duty - 0.1, duty, ph))
    return across * dash


def costura_reta(dist, along, period=0.36, duty=0.62, width=0.08):
    across = 1.0 - ss(width * 0.45, width, np.abs(dist))
    ph = np.mod(along / period, 1.0)
    return across * ss(0.0, 0.1, ph) * (1.0 - ss(duty - 0.1, duty, ph))


# ======================= camadas de pintura =======================
class Tela:
    """pintura de uma região: cor, altura (cm), aspereza e metal; x, z em cm (z para cima)"""

    def __init__(self, x, z):
        self.x, self.z = x, z
        self.col = np.zeros(x.shape + (3,))
        self.h = np.zeros(x.shape)
        self.r = np.full(x.shape, 0.85)
        self.m = np.zeros(x.shape)

    def poe(self, mask, col=None, h=None, r=None, m=None, soma_h=False):
        mk = np.clip(mask, 0, 1)
        if col is not None:
            c = np.asarray(col, float)
            c = c if c.ndim == 3 else c[None, None, :]
            self.col = self.col * (1 - mk[..., None]) + c * mk[..., None]
        if h is not None:
            self.h = self.h + h * mk if soma_h else self.h * (1 - mk) + h * mk
        if r is not None:
            self.r = self.r * (1 - mk) + r * mk
        if m is not None:
            self.m = self.m * (1 - mk) + m * mk


def lona(x, z, seed, cor=COYOTE, passo=0.27, amp=0.016):
    """lona de nylon: trama de fios (relevo), manchas largas e fibras"""
    fx, fz = x / passo, z / passo
    ix, iz = np.floor(fx), np.floor(fz)
    tx, tz = fx - ix, fz - iz
    par = np.mod(ix + iz, 2)
    px = np.sqrt(np.clip(1 - (2 * tx - 1) ** 2, 0, 1))
    pz = np.sqrt(np.clip(1 - (2 * tz - 1) ** 2, 0, 1))
    tr = np.where(par == 0, px * (0.55 + 0.45 * np.sin(np.pi * tz)), pz * (0.55 + 0.45 * np.sin(np.pi * tx)))
    fib = fbm(x, z, 7.0, 2, seed)
    h = tr * amp + (fib - 0.5) * amp * 0.5
    manch = fbm(x, z, 0.16, 4, seed + 3)
    fio = 0.95 + 0.08 * tr
    col = cor[None, None, :] * ((0.92 + 0.14 * manch) * fio)[..., None]
    # um pouco de variação de tom (fios mais claros e mais escuros)
    col = col * (1 + 0.04 * (fbm(x * 3.1, z * 0.4, 2.0, 2, seed + 9) - 0.5))[..., None]
    return col, h


def debrum_fita(t, d, along, larg, seed):
    """fita de debrum (gorgorão) de 'larg' cm na beirada: d negativa dentro; along ao longo da beirada"""
    mask = ss(-larg - AA, -larg + AA, d)                    # na fita: d > -larg (e fora da placa também)
    k = np.clip((-d) / larg, 0, 1)                         # 0 na beirada, 1 na costura da fita
    perfil = np.sqrt(np.clip(1 - (1 - k) ** 2, 0, 1)) * (1 - ss(0.85, 1.0, k) * 0.5)
    nerv = 0.5 + 0.5 * np.cos(2 * np.pi * along / 0.2)
    h = 0.05 + 0.03 * perfil + 0.006 * nerv
    manch = fbm(along * 0.5, d, 0.3, 3, seed)
    col = DEBRUM[None, None, :] * (0.9 + 0.14 * manch + 0.04 * nerv)[..., None]
    gasto = ss(0.55, 0.8, fbm(along, d * 4, 0.7, 3, seed + 5)) * (1 - k)
    col = col * (1 - 0.35 * gasto[..., None]) + POEIRA[None, None, :] * 0.35 * gasto[..., None]
    t.poe(mask, col=col, h=h, r=0.8)
    # costura da fita
    cs = costura(d, along, larg - 0.28)
    t.poe(cs * mask, col=LINHA, h=h + 0.025, r=0.65)
    return mask


def cortes_laser(t, cols, rows, L=2.4, A=0.62, seed=0, area=None):
    """fileiras de cortes a laser (fendas de pontas redondas); cols, rows = listas de centros (cm)"""
    x, z = t.x, t.z
    cols = np.asarray(cols)
    rows = np.asarray(rows)
    # centro mais próximo
    ic = np.clip(np.searchsorted(cols, x) - 1, 0, len(cols) - 1)
    ic2 = np.clip(ic + 1, 0, len(cols) - 1)
    cx = np.where(np.abs(x - cols[ic]) < np.abs(x - cols[ic2]), cols[ic], cols[ic2])
    ir = np.clip(np.searchsorted(rows, z) - 1, 0, len(rows) - 1)
    ir2 = np.clip(ir + 1, 0, len(rows) - 1)
    cz = np.where(np.abs(z - rows[ir]) < np.abs(z - rows[ir2]), rows[ir], rows[ir2])
    dx = np.maximum(np.abs(x - cx) - (L - A) / 2, 0)
    d = np.hypot(dx, z - cz) - A / 2
    if area is not None:
        d = np.where(area, d, 9.0)
    fenda = dentro(d, 0.06)
    borda = (1 - ss(0.0, 0.12, np.abs(d))) * (1 - fenda)
    fundo = COYOTE * 0.3 + rgb(20, 18, 15) * 0.3
    t.poe(fenda, col=fundo, h=t.h - 0.16, r=0.9)
    t.poe(borda * 0.6, col=t.col * 0.82)
    t.h = t.h + 0.012 * borda
    return d


def velcro_painel(t, cx, cz, hx, hz, r, seed):
    """painel de velcro (lado felpudo) com debrum de 0,5 cm e costura na volta"""
    x, z = t.x, t.z
    d = ret_redondo(x, z, cx, cz, hx, hz, r)
    m = dentro(d)
    felpa = fbm(x * 1.0, z * 1.0, 9.0, 3, seed)
    felpa2 = fbm(x, z, 2.5, 2, seed + 1)
    col = VELCRO[None, None, :] * (0.9 + 0.12 * felpa + 0.06 * felpa2)[..., None]
    t.poe(m, col=col, h=0.07 + 0.025 * felpa, r=0.96)
    # debrum fino do painel
    ed = dentro(d) * (1 - ss(-0.55, -0.45, d))
    _, along = polilinha(x, z, np.array([[cx - hx, cz - hz], [cx + hx, cz - hz], [cx + hx, cz + hz], [cx - hx, cz + hz]]),
                         fechada=True)
    t.poe(ed, col=DEBRUM * 0.95, h=0.1, r=0.8)
    t.poe(costura(d, along, 0.3) * m, col=LINHA, h=0.12, r=0.65)
    return d


def costura_dupla(t, P, afasta=0.3, fechada=False, vinco=True):
    """costura dupla ao longo de uma polilinha (com vinco no meio)"""
    d, along = polilinha(t.x, t.z, P, fechada)
    if vinco:
        t.h = t.h - 0.03 * (1 - ss(0.0, 0.12, d))
        t.col = t.col * (1 - 0.12 * (1 - ss(0.0, 0.1, d)))[..., None]
    c = costura_reta(np.abs(d) - afasta / 2, along)
    t.poe(c, col=LINHA, h=t.h + 0.03, r=0.65)


def travete(t, cx, cz, hx, hz):
    """travete (reforço de costura bem apertada)"""
    d = ret_redondo(t.x, t.z, cx, cz, hx, hz, min(hx, hz) * 0.9)
    m = dentro(d, 0.03)
    zz = 0.5 + 0.5 * np.cos(2 * np.pi * (t.x if hz > hx else t.z) / 0.07)
    t.poe(m, col=LINHA * (0.9 + 0.1 * zz)[..., None], h=t.h + 0.04 + 0.01 * zz, r=0.6)


def caixa_x(t, cx, cz, a):
    """reforço quadrado com X costurado (onde a alça de resgate é presa)"""
    P = np.array([[cx - a, cz - a], [cx + a, cz - a], [cx + a, cz + a], [cx - a, cz + a]])
    d, al = polilinha(t.x, t.z, P, fechada=True)
    t.poe(costura_reta(d, al), col=LINHA, h=t.h + 0.03, r=0.65)
    for P2 in (np.array([[cx - a, cz - a], [cx + a, cz + a]]), np.array([[cx + a, cz - a], [cx - a, cz + a]])):
        d, al = polilinha(t.x, t.z, P2)
        t.poe(costura_reta(d, al), col=LINHA, h=t.h + 0.03, r=0.65)


def ziper(t, xc, z0, z1, seed):
    """zíper de engate vertical: fita escura, dentes de plástico e o cursor com puxador de metal em cima"""
    x, z = t.x, t.z
    fita = dentro(np.maximum(np.abs(x - xc) - 0.75, np.maximum(z0 - z, z - z1)))
    col, h = lona(x, z, seed, cor=DEBRUM * 0.82, passo=0.2, amp=0.01)
    t.poe(fita, col=col, h=0.04 + h, r=0.8)
    for s in (-1, 1):
        dd = np.abs(x - (xc + s * 0.62))
        t.poe(costura_reta(dd, z) * fita, col=LINHA * 0.9, h=0.07, r=0.65)
    # dentes: barrinhas dos dois lados, desencontradas meio passo, que se encaixam no meio
    ph = np.mod(z / 0.25 + np.where(x < xc, 0.0, 0.5), 1.0)
    dente = (1 - ss(0.26, 0.34, np.abs(x - xc))) * (1 - ss(0.26, 0.36, np.abs(ph - 0.5))) * (z > z0 + 0.3) * (z < z1 - 2.2)
    t.poe(dente, col=DENTE, h=0.11, r=0.45)
    t.poe((1 - ss(0.02, 0.05, np.abs(x - xc))) * (z > z0 + 0.3) * (z < z1 - 2.2), col=DENTE * 0.6, h=0.08)
    # cursor e puxador
    cur = dentro(ret_redondo(x, z, xc, z1 - 1.4, 0.42, 0.55, 0.2))
    t.poe(cur, col=METAL * 0.8, h=0.2, r=0.38, m=0.85)
    pux = dentro(ret_redondo(x, z, xc, z1 - 2.6, 0.32, 0.85, 0.3))
    furo = dentro(ret_redondo(x, z, xc, z1 - 3.0, 0.12, 0.25, 0.11))
    t.poe(pux * (1 - furo), col=METAL, h=0.17, r=0.32, m=0.9)
    t.poe(furo * pux, col=DEBRUM * 0.4, h=0.05, r=0.8, m=0.0)


# ======================= regiões =======================
def grade(nome):
    """pixels da região: (fatia y, fatia x, lu, lv) com lu, lv de 0 a 1 no miolo (a margem fica fora)"""
    u0, v0, u1, v1 = me.ATLAS[nome]
    x0, x1 = int(round(u0 * TEX)), int(round(u1 * TEX))
    y0, y1 = int(round(v0 * TEX)), int(round(v1 * TEX))
    w, h = x1 - x0, y1 - y0
    lu = (np.arange(w) + 0.5 - MG) / (w - 2 * MG)
    lv = (np.arange(h) + 0.5 - MG) / (h - 2 * MG)
    LU, LV = np.meshgrid(lu, lv)
    return slice(y0, y1), slice(x0, x1), LU, LV, (w - 2 * MG, h - 2 * MG)


def contorno_cm(nome, W, H):
    Cn = me.contorno_norm(nome, H / W)
    return np.stack([Cn[:, 0] * W, Cn[:, 1] * H], 1)


def placa_base(nome, seed):
    W, H = MED[nome]
    sy, sx, LU, LV, (pw, ph) = grade(nome)
    x = LU * W
    z = (1 - LV) * H
    t = Tela(x, z)
    col, h = lona(x, z, seed)
    t.poe(np.ones_like(x), col=col, h=h, r=0.86)
    P = contorno_cm(nome, W, H)
    d, along = poligono_sdf(x, z, P)
    return t, d, along, (W, H), (sy, sx), (W / pw, H / ph)


def pinta_frente():
    t, d, along, (W, H), fat, esc = placa_base("frente", 11)
    xc = W / 2
    # cortes a laser na faixa do meio (atrás dos porta-carregadores continuam, escondidos)
    cols = xc + 3.8 * np.arange(-4, 5)
    rows = np.array([3.2, 6.0, 8.8, 11.6, 14.4, 17.2])
    area = (d < -2.6) & (np.abs(t.x - xc) < W / 2 - 2.4)
    cortes_laser(t, cols, rows, seed=3, area=area)
    # costura dupla separando o painel de cima
    zs = H - 10.6
    costura_dupla(t, np.array([[0.0, zs], [W, zs]]))
    # painel de velcro no peito (trapézio de cantos redondos seguindo o corte dos ombros)
    velcro_painel(t, xc, H - 6.2, 6.4, 3.1, 0.7, 21)
    debrum_fita(t, d, along, 1.3, 31)
    return t, fat, esc


def pinta_costas():
    t, d, along, (W, H), fat, esc = placa_base("costas", 12)
    xc = W / 2
    cols = xc + 3.8 * np.arange(-3, 4)
    rows = np.array([4.0, 7.0, 10.0, 13.0, 16.0, 19.0])
    area = (d < -2.6) & (np.abs(t.x - xc) < W / 2 - 4.8)
    cortes_laser(t, cols, rows, seed=4, area=area)
    # zíperes de engate dos dois lados
    f = me.FORMA["costas"]
    ztop = H * (1 - f["corte"]) - 1.2
    for s in (-1, 1):
        ziper(t, xc + s * (W / 2 - 3.0), 2.4, ztop, 40 + s)
    # costura dupla em cima dos cortes e velcro de identificação
    costura_dupla(t, np.array([[0.0, 21.6], [W, 21.6]]))
    velcro_painel(t, xc, H - 8.4, 4.6, 1.7, 0.5, 22)
    # reforços onde a alça de resgate é presa (z da alça: topo - 2,6 cm)
    for s in (-1, 1):
        caixa_x(t, xc + s * 5.0, H - 2.6, 0.9)
    debrum_fita(t, d, along, 1.3, 32)
    return t, fat, esc


def pinta_faixa():
    L, Hf = MED["faixa"]
    sy, sx, LU, LV, (pw, ph) = grade("faixa")
    # v da textura: 0 em cima (tampa de cima), 0,06..0,94 a face de fora, 1 embaixo
    b = 1 - LV
    x = LU * L
    z = (b - 0.06) / 0.88 * Hf
    t = Tela(x, z)
    col, h = lona(x, z, 13)
    t.poe(np.ones_like(x), col=col, h=h, r=0.86)
    rows = np.array([Hf * 0.25, Hf * 0.5, Hf * 0.75])
    cols = 1.9 + 3.8 * np.arange(0, 8)
    cortes_laser(t, cols, rows, seed=5, area=(z > 1.6) & (z < Hf - 1.6) & (x > 0.6) & (x < L - 0.6))
    # debrum em cima e embaixo (passa pelas tampas)
    for borda in (0, 1):
        dd = -z if borda == 0 else z - Hf
        debrum_fita(t, dd, x, 1.0, 33 + borda)
    # costura vertical perto das pontas (onde entra embaixo das placas)
    for xs in (1.2, L - 1.2):
        dd = np.abs(x - xs)
        t.poe(costura_reta(dd, z), col=LINHA, h=t.h + 0.03, r=0.65)
    return t, (sy, sx), (L / pw, Hf / 0.88 / ph)


def pinta_alca():
    L, Wd = MED["alca"]
    sy, sx, LU, LV, (pw, ph) = grade("alca")
    x = LU * L
    y = (LV - 0.5) / 0.46 * (Wd / 2)          # através da alça, -w/2..w/2 (0,04..0,96 da região)
    t = Tela(x, y)
    col, h = lona(x, y, 14)
    t.poe(np.ones_like(x), col=col, h=h + 0.02 * np.cos(np.clip(y / (Wd / 2), -1, 1) * np.pi / 2), r=0.86)
    # fita do meio (2,5 cm) com nervuras ao comprido e travetes a cada 5 cm
    meio = dentro(np.abs(y) - 1.25)
    nerv = 0.5 + 0.5 * np.cos(2 * np.pi * y / 0.16)
    colf = DEBRUM[None, None, :] * (0.93 + 0.08 * nerv + 0.06 * fbm(x, y, 0.4, 2, 7))[..., None]
    t.poe(meio * (x > 2.5) * (x < L - 2.5), col=colf, h=0.07 + 0.008 * nerv, r=0.78)
    for k in range(1, int(L / 5.0)):
        xt = 2.5 + 5.0 * k
        if xt < L - 2.5:
            travete(t, xt, 0.0, 0.12, 1.15)
    # beiradas: debrum e costura
    for s in (-1, 1):
        dd = s * y - Wd / 2
        debrum_fita(t, dd, x, 0.45, 35 + s)
    # pontas (presas nas placas por velcro): mais escuras
    for pt in (dentro(x - 2.5), dentro(L - 2.5 - x)):
        t.poe(pt * 0.6, col=t.col * 0.8)
    return t, (sy, sx), (L / pw, Wd / 0.92 / ph)


def pinta_bolsa():
    w, hb, pr = MED["bolsa"]
    sy, sx, LU, LV, (pw, ph) = grade("bolsa")
    t = Tela(LU * 10, LV * 10)
    # frente do porta-carregador: u 0,02..0,72, v 0,02..0,98 (v para baixo)
    x = (LU - 0.02) / 0.7 * w
    z = (1 - (LV - 0.02) / 0.96) * hb
    col, h = lona(x, z, 15)
    t.x, t.z = x, z
    t.poe(np.ones_like(x), col=col, h=h, r=0.86)
    frente = LU < 0.74
    # elástico com o puxador emborrachado no meio
    el = dentro(np.abs(z - (hb - 2.9)) - 1.05) * frente
    nerv = 0.5 + 0.5 * np.cos(2 * np.pi * z / 0.2)
    t.poe(el, col=ELASTICO[None, None, :] * (0.9 + 0.12 * nerv)[..., None], h=0.08 + 0.012 * nerv, r=0.82)
    for xs in (0.35, w - 0.35):
        travete(t, xs, hb - 2.9, 0.12, 0.95)
    pux = dentro(ret_redondo(x, z, w / 2, hb - 2.0, 0.8, 1.9, 0.35)) * frente
    rib = 0.5 + 0.5 * np.cos(2 * np.pi * z / 0.45)
    t.poe(pux, col=BORRACHA[None, None, :] * (0.9 + 0.15 * rib)[..., None], h=0.16 + 0.03 * rib, r=0.72)
    # costuras das laterais e ilhós de dreno embaixo
    for xs in (0.3, w - 0.3):
        t.poe(costura_reta(np.abs(x - xs), z) * frente * (z < hb - 1.0), col=LINHA, h=t.h + 0.03, r=0.65)
    rr = np.hypot(x - w / 2, z - 1.0)
    anel = dentro(rr - 0.34) * (1 - dentro(rr - 0.17)) * frente
    t.poe(anel, col=METAL * 0.7, h=0.1, r=0.4, m=0.85)
    t.poe(dentro(rr - 0.17) * frente, col=rgb(25, 22, 18), h=-0.05, r=0.9)
    # debrum em cima
    debrum_fita(t, z - hb, x, 0.9, 36)
    # laterais e fundo (u 0,76..0,96): lona lisa com costura no meio
    lado = LU >= 0.74
    xl = (LU - 0.76) / 0.2 * pr
    t.poe(lado * costura_reta(np.abs(xl - pr / 2), z), col=LINHA, h=t.h + 0.03, r=0.65)
    return t, (sy, sx), (w / 0.7 / pw, hb / 0.96 / ph)


def pinta_pente():
    w, hp, pr = MED["pente"]
    sy, sx, LU, LV, (pw, ph) = grade("pente")
    # frente/trás: u 0..0,7 na largura; lados: u 0,75..0,95 na espessura; v de cima (0) para baixo (1)
    x = np.where(LU < 0.72, LU / 0.7 * w, (LU - 0.75) / 0.2 * pr)
    z = (1 - LV) * hp
    t = Tela(x, z)
    ruido = fbm(x, z, 3.0, 3, 50)
    t.poe(np.ones_like(x), col=POLIMERO[None, None, :] * (0.92 + 0.12 * ruido)[..., None], h=0.01 * ruido, r=0.55)
    # nervuras de pega e a "boca" (lábios) em cima
    for zr in (hp - 1.2, hp - 1.6, hp - 2.0):
        t.poe((1 - ss(0.04, 0.08, np.abs(z - zr))) * (LU < 0.72), col=POLIMERO * 1.25, h=0.06, r=0.5)
    labio = dentro(hp - 0.45 - z, 0.04)
    t.poe(labio, col=POLIMERO * 0.7, h=0.03, r=0.45)
    # lados: canal ao comprido
    t.poe((1 - ss(0.05, 0.1, np.abs(x - pr / 2))) * (LU >= 0.72), col=POLIMERO * 0.75, h=-0.04, r=0.55)
    return t, (sy, sx), (w / 0.7 / pw, hp / ph)


def pinta_fivela():
    sy, sx, LU, LV, (pw, ph) = grade("fivela")
    x = LU * 5.3
    z = (1 - LV) * 3.0
    t = Tela(x, z)
    ruido = fbm(x, z, 3.0, 2, 60)
    t.poe(np.ones_like(x), col=FIVELA[None, None, :] * (0.92 + 0.12 * ruido)[..., None], h=0.0, r=0.5)
    for zr in (1.0, 2.0):
        t.poe(1 - ss(0.08, 0.14, np.abs(z - zr)), col=FIVELA * 0.5, h=-0.05, r=0.6)
    borda = 1 - ss(0.0, 0.25, np.minimum(np.minimum(x, 5.3 - x), np.minimum(z, 3.0 - z)))
    t.poe(borda * 0.5, col=FIVELA * 1.5)
    return t, (sy, sx), (5.3 / pw, 3.0 / ph)


def pinta_debrum():
    L, Wd = MED["debrum"]
    sy, sx, LU, LV, (pw, ph) = grade("debrum")
    x = LU * L
    y = (LV - 0.5) / 0.45 * (Wd / 2)
    t = Tela(x, y)
    nerv = 0.5 + 0.5 * np.cos(2 * np.pi * y / 0.16)
    t.poe(np.ones_like(x), col=DEBRUM[None, None, :] * (0.92 + 0.08 * nerv + 0.06 * fbm(x, y, 0.5, 2, 8))[..., None],
          h=0.01 * nerv, r=0.8)
    for s in (-1, 1):
        t.poe(costura_reta(np.abs(s * y - (Wd / 2 - 0.3)), x), col=LINHA, h=0.03, r=0.65)
    # luva emborrachada no meio (pega)
    luva = dentro(np.abs(x - L / 2) - L * 0.2)
    rib = 0.5 + 0.5 * np.cos(2 * np.pi * x / 0.5)
    t.poe(luva, col=BORRACHA[None, None, :] * (0.88 + 0.16 * rib)[..., None], h=0.12 + 0.04 * rib, r=0.72)
    return t, (sy, sx), (L / pw, Wd / 0.9 / ph)


def pinta_forro():
    sy, sx, LU, LV, (pw, ph) = grade("forro")
    per = 110.0
    x = LU * per
    dd = LV * me.FORRO_DMAX                 # distância da beirada (cm)
    t = Tela(x, dd)
    # tela espaçadora escura em losangos
    a = np.mod((x + dd) / 0.55, 1.0) - 0.5
    b = np.mod((x - dd) / 0.55, 1.0) - 0.5
    fio = np.minimum(np.abs(a), np.abs(b))
    furo = ss(0.08, 0.2, fio)
    col = FORRO[None, None, :] * (1.0 - 0.45 * furo + 0.08 * fbm(x, dd, 0.3, 2, 9))[..., None]
    t.poe(np.ones_like(x), col=col, h=0.05 * (1 - furo), r=0.92)
    # o debrum que dá a volta na beirada (o mesmo da face de fora)
    debrum_fita(t, -dd, x, 1.3, 37)
    return t, (sy, sx), (per / pw, me.FORRO_DMAX / ph)


def acabamento(t):
    """sombra das cavidades, poeira e desgaste leve"""
    H = t.h
    cav = np.clip((box_blur(H, 3) - H) / 0.04, 0, 1)
    col = t.col * (1 - 0.32 * cav[..., None])
    po = ss(0.62, 0.85, fbm(t.x, t.z, 0.25, 4, 77)) * 0.18
    col = col * (1 - po[..., None]) + POEIRA[None, None, :] * po[..., None]
    ao = 1 - 0.55 * cav
    return np.clip(col, 0, 1), ao


def faz(out_dir, previa=None):
    cor = np.zeros((TEX, TEX, 3))
    cor[:] = COYOTE
    nrm = np.zeros((TEX, TEX, 3))
    nrm[..., 2] = 1.0
    orm = np.zeros((TEX, TEX, 3))
    orm[..., 0] = 1.0
    orm[..., 1] = 0.85
    for fn in (pinta_frente, pinta_costas, pinta_faixa, pinta_alca, pinta_bolsa, pinta_pente, pinta_fivela,
               pinta_debrum, pinta_forro):
        t, (sy, sx), (ex, ez) = fn()
        col, ao = acabamento(t)
        cor[sy, sx] = col
        nrm[sy, sx] = to_normal(t.h, ex, ez)
        orm[sy, sx, 0] = ao
        orm[sy, sx, 1] = np.clip(t.r, 0.05, 1)
        orm[sy, sx, 2] = np.clip(t.m, 0, 1)
        print("  ", fn.__name__, "ok")
    os.makedirs(out_dir, exist_ok=True)
    Image.fromarray((cor * 255 + 0.5).astype(np.uint8)).save(out_dir + "/colete_cor.png", optimize=True)
    Image.fromarray(((nrm * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(out_dir + "/colete_relevo.png", optimize=True)
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).save(out_dir + "/colete_orm.png", optimize=True)
    if previa:
        a = Image.fromarray((cor * 255 + 0.5).astype(np.uint8))
        b = Image.fromarray(((nrm * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8))
        im = Image.new("RGB", (TEX * 2, TEX))
        im.paste(a, (0, 0))
        im.paste(b, (TEX, 0))
        im.save(previa)
    print("texturas do colete gravadas em", out_dir)


if __name__ == "__main__":
    faz(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)
