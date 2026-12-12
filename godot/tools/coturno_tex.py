# Texturas do Coturno Mata Fechada, feitas em código (numpy): cor, relevo (mapa de normais) e aspereza/metal.
# Uma folha de 1024 px para o par. Cada região da folha é pintada a partir da forma 3D do coturno (make_coturno.py),
# então biqueira, contraforte, palmilhas dos ilhoses, costuras e emblema ficam no lugar certo da malha.
# Relevo: verde = para cima na textura (+v), vermelho = +u; alturas em cm convertidas com o tamanho real do texel.
import numpy as np
from PIL import Image
import make_coturno as mc

TEX = mc.TEX
AA = 0.05          # largura do antisserrilhado das bordas (cm)


def ss(a, b, x):
    return mc.ss(a, b, x)


def rgb(*c):
    return np.array(c, float) / 255.0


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


def vnoise3(P, freq, seed):
    Q = P * freq
    i = np.floor(Q)
    f = Q - i
    u = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = ((u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) *
                     (u[..., 2] if dz else 1 - u[..., 2]))
                out = out + w * _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out


def fbm3(P, freq, octaves, seed):
    tot, amp, s = 0.0, 1.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise3(P, freq * (2.03 ** o), seed + 17 * o)
        s += amp
        amp *= 0.5
    return tot / s


def fbm2(a, b, freq, octaves, seed):
    P = np.stack([a, b, np.zeros_like(a)], -1)
    return fbm3(P, freq, octaves, seed)


def box_blur(h, r):
    """média numa janela (2r+1)^2, com as bordas repetidas"""
    p = np.pad(h, r + 1, mode='edge')
    c = p.cumsum(0).cumsum(1)
    k = 2 * r + 1
    s = c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]
    return s[:h.shape[0], :h.shape[1]] / (k * k)


def inside(d, aa=AA):
    """máscara 0..1 de uma distância com sinal (negativa dentro)"""
    return np.clip(0.5 - d / aa, 0.0, 1.0)


def stitch(d, along, at, period=0.34, duty=0.6, width=0.075):
    """pontos de costura a 'at' cm para dentro de uma borda (d negativa dentro); along = posição ao longo da borda"""
    across = 1.0 - ss(width * 0.45, width, np.abs(d + at))
    ph = np.mod(along / period, 1.0)
    dash = ss(0.0, 0.1, ph) * (1.0 - ss(duty - 0.1, duty, ph))
    return across * dash


def to_normal(h, sx, sy, wrap_x=False):
    """alturas (cm) -> normais no espaço da textura; sx, sy = cm por pixel; y da imagem para baixo, verde = para cima"""
    if wrap_x:
        hl, hr = np.roll(h, 1, 1), np.roll(h, -1, 1)
    else:
        p = np.pad(h, ((0, 0), (1, 1)), mode='edge')
        hl, hr = p[:, :-2], p[:, 2:]
    p = np.pad(h, ((1, 1), (0, 0)), mode='edge')
    hu, hd = p[:-2], p[2:]
    gx = (hr - hl) / (2 * np.maximum(sx, 1e-3))
    gup = (hu - hd) / (2 * np.maximum(sy, 1e-3))
    n = np.stack([-gx, -gup, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def region_f(region):
    x0, y0, w, h = region
    fx = (np.arange(w) + 0.5 - mc.PAD) / (w - 2 * mc.PAD)
    fy = (np.arange(h) + 0.5 - mc.PAD) / (h - 2 * mc.PAD)
    return fx, fy


# ======================= cores =======================
# Paletas do mesmo calçado (python3 tools/coturno_tex.py <paleta> <pasta>): "mata" = Coturno Mata Fechada,
# "duna" = Bota Duna (camurça areia, couro caramelo, cadarço vermelho, ilhoses de latão, sola de borracha mel),
# "lunar" = Bota Lunar (branca acolchoada de astronauta, sola azul-marinho com faixa que acende: o canal R da folha
# ORM vira a máscara da luz, usada por coturno_lunar.gdshader)
PALETAS = {
    "mata": dict(NYLON=(79, 86, 48), NYLON_LING=(70, 77, 41), COURO=(68, 63, 41), DEBRUM=(45, 47, 31), LINHA=(182, 156, 106),
                 CADARCO=(182, 156, 106), AREIA=(170, 147, 106), BORRACHA=(43, 40, 36), POEIRA=(118, 104, 80),
                 EMBLEMA=(186, 162, 112), FORRO=(33, 35, 28), PATCH=(57, 61, 37), COLAR=(55, 59, 37), VIRA=(60, 56, 37),
                 ILHOS=(66, 68, 70), ALCA=(76, 82, 45), LISTA=(158, 36, 30)),
    "duna": dict(NYLON=(178, 142, 96), NYLON_LING=(168, 132, 88), COURO=(128, 86, 50), DEBRUM=(84, 54, 34), LINHA=(232, 214, 178),
                 CADARCO=(178, 30, 34), AREIA=(222, 204, 168), BORRACHA=(132, 82, 40), POEIRA=(196, 168, 126),
                 EMBLEMA=(110, 74, 44), FORRO=(70, 48, 32), PATCH=(150, 112, 70), COLAR=(96, 64, 40), VIRA=(112, 76, 46),
                 ILHOS=(186, 146, 72), ALCA=(120, 82, 48), LISTA=(178, 30, 34)),
    "lunar": dict(NYLON=(230, 233, 238), NYLON_LING=(214, 220, 230), COURO=(188, 196, 208), DEBRUM=(112, 132, 166), LINHA=(140, 170, 214),
                  CADARCO=(206, 222, 244), AREIA=(206, 214, 228), BORRACHA=(22, 28, 48), POEIRA=(176, 176, 182),
                  EMBLEMA=(56, 146, 255), FORRO=(36, 44, 66), PATCH=(204, 210, 220), COLAR=(150, 166, 196), VIRA=(170, 182, 204),
                  ILHOS=(196, 200, 208), ALCA=(40, 62, 124), LISTA=(60, 160, 255), emis=True),
}
EMIS = {}       # máscara da luz por região (só na paleta "lunar")


def paleta(nome):
    g = globals()
    for k, v in PALETAS[nome].items():
        g[k] = rgb(*v) if isinstance(v, tuple) else v
    g["PAL"] = nome


paleta("mata")


def paint_upper():
    """cabedal: nylon verde-oliva, peças de couro, costuras, emblema da mira no lado de fora"""
    x0, y0, w, h = mc.R_UP
    fx, fy = region_f(mc.R_UP)
    u = np.mod(fx, 1.0)
    vs = np.clip(1.0 - fy, 0.0, 1.0)
    P = np.stack([mc.loop_at(v, u) for v in vs])                 # (h, w, 3)
    X, Y, Z = P[..., 0], P[..., 1], P[..., 2]
    # comprimento ao longo do laço (s, de trás pelo lado de fora até a frente e pelo de dentro de volta) e para cima (t)
    s = np.zeros((h, w)); Lh = np.zeros(h); Stot = np.zeros(h)
    for j, v in enumerate(vs):
        lat, med = mc.loop_dense(v)
        L1, L2 = mc._arc(lat)[-1], mc._arc(med)[-1]
        s[j] = np.where(u <= 0.5, u * 2 * L1, L1 + (u - 0.5) * 2 * L2)
        Lh[j] = L1; Stot[j] = L1 + L2
    dv = np.linalg.norm(P[:-1] - P[1:], axis=-1)
    t = np.zeros((h, w))
    t[:-1] = np.cumsum(dv[::-1], 0)[::-1]
    sx = np.linalg.norm(np.roll(P, -1, 1) - np.roll(P, 1, 1), axis=-1) / 2
    pp = np.pad(P, ((1, 1), (0, 0), (0, 0)), mode='edge')
    sy = np.linalg.norm(pp[:-2] - pp[2:], axis=-1) / 2
    lf = Lh[:, None] - s                                           # da linha do meio da frente (+ = lado de fora)
    lb = np.where(s < Stot[:, None] / 2, s, s - Stot[:, None])     # da linha do meio de trás (+ = lado de fora)
    Ttot = t[0][None, :]
    hz = Z - mc.sole_top(Y)
    dXf = X - mc.foot_xc(Y)

    # ---------- peças ----------
    d_mud = hz - 1.55                                              # faixa de couro em volta, logo acima da sola
    d_cap = (15.8 + 0.08 * dXf ** 2) - Y                           # biqueira
    d_heel = hz - (7.4 - 0.36 * (Y + 7.4) ** 2)                    # contraforte do calcanhar
    k = 0.35                                                       # união suave (couro de baixo numa peça só)
    def smin(a, b):
        hh = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
        return b * (1 - hh) + a * hh - k * hh * (1 - hh)
    d_low = smin(smin(d_mud, d_cap), d_heel)
    d_stay = np.abs(lb) - 1.25                                     # tira de couro atrás, até o colarinho
    # palmilhas dos ilhoses (em volta da abertura do cadarço) e a lingueta que aparece entre elas
    jth = int(np.argmin(np.abs(vs - 0.6)))
    ifr = int(np.argmin(np.abs(u - 0.5)))
    t_th = t[jth, ifr]
    r_th = np.where(t >= t_th, np.abs(lf), np.sqrt(lf ** 2 + ((t_th - t) * 1.6) ** 2))
    r_gap = np.where(t >= t_th, np.abs(lf), np.sqrt(lf ** 2 + ((t_th - t) * 2.6) ** 2))
    d_face = np.maximum(r_th - 3.1, -(r_gap - mc.GAP))
    d_ling = r_gap - mc.GAP
    d_bind = (Ttot - t) - 0.5                                      # debrum do colarinho

    m_low, m_stay, m_face = inside(d_low), inside(d_stay), inside(d_face)
    m_bind, m_ling = inside(d_bind), inside(d_ling)
    m_couro = np.maximum(np.maximum(m_low, m_stay), m_face)
    m_couro = np.maximum(m_couro, m_bind)

    # ---------- emblema (mira) no cano, lado de fora ----------
    alvo = np.array([4.6, -0.7, 13.4])
    dd = np.linalg.norm(P - alvo, axis=-1) + (np.abs(u - 0.25) > 0.16) * 100
    je, ie = np.unravel_index(np.argmin(dd), dd.shape)
    # quadro local no centro do emblema (no plano da superfície), para ele sair redondo no coturno
    E = P[je, ie]
    eu = P[je, ie + 1] - P[je, ie - 1]; eu /= np.linalg.norm(eu)
    et = P[je - 1, ie] - P[je + 1, ie]
    nn = np.cross(eu, et); nn /= np.linalg.norm(nn)
    ev = np.cross(nn, eu); ev *= np.sign(np.dot(ev, et))
    ea = (P - E) @ eu; eb = (P - E) @ ev
    er = np.sqrt(ea ** 2 + eb ** 2)
    # remendo emborrachado quadrado de cantos redondos
    d_patch = np.sqrt(np.maximum(np.abs(ea) - 1.1, 0) ** 2 + np.maximum(np.abs(eb) - 1.1, 0) ** 2) - 0.35
    ring1 = np.abs(er - 1.0) - 0.11
    ring2 = np.abs(er - 0.52) - 0.06
    ticks = np.minimum(np.maximum(np.abs(ea) - 0.07, np.abs(np.abs(eb) - 0.95) - 0.33),
                       np.maximum(np.abs(eb) - 0.07, np.abs(np.abs(ea) - 0.95) - 0.33))
    dot = er - 0.13
    d_emb = np.minimum(np.minimum(ring1, ring2), np.minimum(ticks, dot))
    m_patch = inside(d_patch) * (1 - m_couro)
    m_emb = inside(d_emb) * m_patch

    # ---------- ilhoses (sombra de assento em volta de cada um) ----------
    ao_eye = np.ones((h, w))
    for (v, ul, um) in mc.eyelets():
        for ue in (ul, um):
            e = mc.loop_at(v, [ue])[0]
            r = np.linalg.norm(P - e, axis=-1)
            ao_eye *= 1 - 0.32 * (1 - ss(0.3, 0.5, r))

    # ---------- relevo (cm) ----------
    weave = 0.5 + 0.5 * np.sin(2 * np.pi * s / 0.26) * np.sin(2 * np.pi * t / 0.26)
    soft = fbm3(P, 0.45, 3, 11)
    grain = fbm3(P, 7.0, 2, 23)
    H = 0.012 * weave * (1 - m_couro) + 0.035 * soft
    # vincos de dobra na gáspea (entre a biqueira e a garganta)
    cre = np.zeros((h, w))
    for i, yk in enumerate([13.0, 13.75, 14.45]):
        wav = Y - yk - 0.22 * np.sin(X * 0.95 + i * 1.7) - 0.05 * dXf ** 2 * 0.1
        cre += np.exp(-(wav / 0.16) ** 2) * (1 - ss(2.2, 4.0, np.abs(dXf))) * ss(2.3, 3.4, hz)
    H -= 0.03 * cre * (1 - m_couro)
    # couro por cima do nylon: degrau com chanfro
    def lift(d):
        return ss(0.0, 0.09, -d)
    H += 0.05 * np.maximum(np.maximum(lift(d_low), lift(d_stay)), lift(d_face)) + 0.03 * lift(d_bind)
    H += 0.007 * grain * m_couro
    # costuras duplas (linha areia) nas bordas das peças
    st = (stitch(d_low, s, 0.14) + stitch(d_low, s, 0.31)) * (1 - m_bind)
    st += (stitch(d_stay, t, 0.14) + stitch(d_stay, t, 0.31)) * ss(0.0, 0.1, d_low) * (1 - m_bind)
    st += (stitch(d_face, t + np.abs(lf) * 0.7, 0.14) + stitch(d_face, t + np.abs(lf) * 0.7, 0.31)) * (1 - m_bind)
    st += stitch(d_bind, s, 0.16) * 1.0
    st += stitch(d_patch, ea + eb, 0.16) * m_patch
    st = np.clip(st, 0, 1)
    H += 0.018 * st
    H += 0.03 * m_patch + 0.035 * m_emb

    # ---------- cor ----------
    mott = fbm3(P, 0.9, 3, 5)
    col = NYLON[None, None] * (0.92 + 0.1 * weave + 0.12 * (mott - 0.5))[..., None]
    col = col * (1 - m_ling[..., None]) + (NYLON_LING[None, None] * (0.92 + 0.1 * weave)[..., None]) * m_ling[..., None]
    cour = COURO[None, None] * (0.9 + 0.16 * grain + 0.1 * (mott - 0.5))[..., None]
    # couro gasto (mais claro) na ponta da biqueira e no calcanhar
    gasto = ss(19.5, 21.8, Y) * ss(1.0, 3.0, hz) + ss(-6.4, -7.4, Y) * (1 - ss(4.0, 7.0, hz))
    cour = cour * (1 + 0.22 * gasto[..., None] * (0.6 + 0.8 * grain[..., None]))
    col = col * (1 - m_couro[..., None]) + cour * m_couro[..., None]
    col = col * (1 - m_bind[..., None]) + (DEBRUM[None, None] * (0.95 + 0.1 * grain[..., None])) * m_bind[..., None]
    # sombra fina do couro sobre o nylon
    sh = (1 - ss(0.0, 0.16, d_low)) * ss(-0.02, 0.0, d_low)
    for d in (d_stay, d_face):
        sh = np.maximum(sh, (1 - ss(0.0, 0.16, d)) * ss(-0.02, 0.0, d))
    col *= (1 - 0.28 * sh)[..., None]
    col *= (1 - 0.1 * cre * (1 - m_couro))[..., None]
    col = col * (1 - m_patch[..., None]) + PATCH[None, None] * m_patch[..., None]
    EMIS['up'] = np.clip(m_emb + 0.7 * st, 0, 1)
    col = col * (1 - m_emb[..., None]) + EMBLEMA[None, None] * m_emb[..., None]
    col = col * (1 - st[..., None] * 0.9) + LINHA[None, None] * (st[..., None] * 0.9)
    # poeira perto da sola
    po = (1 - ss(0.2, 2.6, hz)) * (0.5 + 0.5 * fbm3(P, 1.6, 2, 31))
    col = col * (1 - 0.3 * po[..., None]) + POEIRA[None, None] * (0.3 * po[..., None])
    col *= ao_eye[..., None]
    # ---------- aspereza e metal ----------
    rough = 0.84 * (1 - m_couro) + (0.56 + 0.1 * grain) * m_couro
    rough = rough * (1 - m_patch) + 0.72 * m_patch
    rough = rough * (1 - st) + 0.88 * st
    metal = np.zeros((h, w))
    return col, H, rough, metal, sx, sy, True


def paint_collar():
    """colarinho acolchoado (por fora) e forro de tela (por dentro)"""
    x0, y0, w, h = mc.R_COL
    fx, fy = region_f(mc.R_COL)
    fy = np.clip(fy, 0, 1)
    a = np.mod(fx, 1.0)[None, :] * 37.0 + 0 * fy[:, None]
    # comprimento real em cada faixa (perfil do rolo e, no forro, as duas descidas até as fileiras de dentro)
    cp = np.array(mc.CPROF)
    seg = np.r_[np.linalg.norm(np.diff(cp, axis=0), axis=1), 2.9, 3.9]
    nseg = len(seg)
    cum = np.r_[0, np.cumsum(seg)]
    b = np.interp(fy * nseg, np.arange(nseg + 1), cum)[:, None] + 0 * a
    sy = np.interp(fy * nseg, np.arange(nseg) + 0.5, seg)[:, None] / ((h - 2 * mc.PAD) / nseg) + 0 * a
    sx = 37.0 / (w - 2 * mc.PAD) + 0 * a
    # fim do rolo de fora: o anel mais alto do perfil (dali para dentro é forro)
    ktop = int(np.argmax(cp[:, 1]))
    f_top = (ktop + 0.4) / nseg
    m_roll = 1 - ss(f_top, f_top + 0.06, fy)[:, None] + 0 * a
    grain = fbm2(a, b, 6.0, 2, 41)
    tela = np.abs(np.sin(2 * np.pi * (a + b) / 0.3) * np.sin(2 * np.pi * (a - b) / 0.3))
    H = 0.006 * grain * m_roll + 0.012 * tela * (1 - m_roll)
    st = (1 - ss(0.03, 0.06, np.abs(b - 0.14))) * (np.mod(a / 0.34, 1) < 0.6)
    H += 0.015 * st
    col = COLAR[None, None] * (0.92 + 0.14 * grain)[..., None]
    top = ss(f_top - 0.2, f_top - 0.05, fy)[:, None] * (1 - ss(f_top, f_top + 0.06, fy))[:, None]
    col = col * (1 + 0.15 * top[..., None])
    col = col * m_roll[..., None] + FORRO[None, None] * (0.85 + 0.25 * tela[..., None]) * (1 - m_roll[..., None])
    col = col * (1 - 0.9 * st[..., None]) + LINHA[None, None] * 0.9 * st[..., None]
    rough = 0.62 * m_roll + 0.92 * (1 - m_roll)
    return col, H, rough, np.zeros_like(H), sx, sy, True


def paint_vira():
    """vira: tira de couro em cima da sola, com costura"""
    x0, y0, w, h = mc.R_VIRA
    fx, fy = region_f(mc.R_VIRA)
    fy = np.clip(fy, 0, 1)
    a = np.mod(fx, 1.0)[None, :] * 66.0 + 0 * fy[:, None]
    b = (fy * 1.25)[:, None] + 0 * a
    sx = 66.0 / (w - 2 * mc.PAD) + 0 * a
    sy = 1.25 / (h - 2 * mc.PAD) + 0 * a
    grain = fbm2(a, b, 6.0, 2, 51)
    st = (1 - ss(0.05, 0.09, np.abs(b - 0.97))) * (np.mod(a / 0.36, 1) < 0.62)
    H = 0.006 * grain + 0.02 * st - 0.03 * (1 - ss(0.0, 0.08, np.abs(b - 1.2)))
    col = VIRA[None, None] * (0.9 + 0.16 * grain)[..., None]
    EMIS['vira'] = st
    col = col * (1 - 0.9 * st[..., None]) + LINHA[None, None] * 0.9 * st[..., None]
    rough = 0.6 + 0.0 * a
    return col, H, rough, np.zeros_like(H), sx, sy, True


def paint_lado():
    """lado da sola: entressola cor de areia em cima, solado escuro com os dentes dos cravos embaixo"""
    x0, y0, w, h = mc.R_LADO
    fx, fy = region_f(mc.R_LADO)
    fy = np.clip(fy, 0, 1)
    a = np.mod(fx, 1.0)[None, :] * 67.0 + 0 * fy[:, None]
    b = (fy * 3.0)[:, None] + 0 * a
    sx = 67.0 / (w - 2 * mc.PAD) + 0 * a
    sy = 3.0 / (h - 2 * mc.PAD) + 0 * a
    m_mid = 1 - ss(0.58, 0.62, fy)[:, None] + 0 * a
    n1 = fbm2(a, b, 3.0, 3, 61)
    linhas = 0.5 + 0.5 * np.sin(2 * np.pi * b / 0.16)
    groove = 1 - ss(0.03, 0.07, np.abs(fy - 0.4))[:, None]
    dente = (np.mod(a / 1.25, 1.0) < 0.3) * ss(0.74, 0.8, fy)[:, None]
    H = 0.006 * linhas * m_mid - 0.04 * groove - 0.08 * dente + 0.01 * n1
    col = AREIA[None, None] * (0.9 + 0.08 * linhas + 0.12 * (n1 - 0.5))[..., None]
    sujo = ss(0.25, 0.58, fy)[:, None] * (0.4 + 0.6 * n1)
    col = col * (1 - 0.25 * sujo[..., None]) + POEIRA[None, None] * 0.25 * sujo[..., None]
    col *= (1 - 0.35 * groove)[..., None]
    rub = BORRACHA[None, None] * (0.9 + 0.2 * n1[..., None]) * (1 - 0.3 * dente[..., None])
    col = col * m_mid[..., None] + rub * (1 - m_mid[..., None])
    EMIS['lado'] = groove + 0 * a
    rough = 0.72 * m_mid + 0.88 * (1 - m_mid)
    return col, H, rough, np.zeros_like(H), sx, sy, True


def _sole_outline():
    """contorno do fundo da sola (Y, X), no sentido do laço"""
    us = np.linspace(0, 1, 361)[:-1]
    L0 = mc.loop_at(0.0, us)
    tng = np.roll(L0, -1, 0) - np.roll(L0, 1, 0)
    n = np.stack([tng[:, 1], -tng[:, 0]], 1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    c = L0[:, :2].mean(0)
    if ((L0[:, :2] - c) * n).sum() < 0:
        n = -n
    pts = L0[:, :2] + n * 0.2
    return np.stack([pts[:, 1], pts[:, 0]], 1)          # (Y, X)


def paint_fundo():
    """fundo da sola: cravos em V (para a frente na ponta, para trás no salto), blocos na borda e o arco liso"""
    x0, y0, w, h = mc.R_FUNDO
    fx, fy = region_f(mc.R_FUNDO)
    Yg = (fx * 31.5 - 8.0)[None, :] + 0 * fy[:, None]
    Xg = (fy * 14.0 - 7.0)[:, None] + 0 * fx[None, :]
    poly = _sole_outline()
    A = poly; B = np.roll(poly, -1, 0)
    q = np.stack([Yg.ravel(), Xg.ravel()], 1)
    dmin = np.full(len(q), 1e9); seg_i = np.zeros(len(q), int); seg_t = np.zeros(len(q))
    inside_ = np.zeros(len(q), bool)
    for i in range(len(A)):
        a, b = A[i], B[i]
        ab = b - a
        tt = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
        d = np.linalg.norm(q - (a + tt[:, None] * ab), axis=1)
        better = d < dmin
        dmin[better] = d[better]; seg_i[better] = i; seg_t[better] = tt[better]
        # cruzamentos de um raio em +X (paridade)
        cond = ((a[0] > q[:, 0]) != (b[0] > q[:, 0]))
        xint = a[1] + (q[:, 0] - a[0]) * (b[1] - a[1]) / (b[0] - a[0] + 1e-12)
        inside_ ^= cond & (q[:, 1] < xint)
    segl = np.linalg.norm(B - A, axis=1)
    cum = np.r_[0, np.cumsum(segl)][:-1]
    per = (cum[seg_i] + seg_t * segl[seg_i]).reshape(Yg.shape)
    de = (np.where(inside_, dmin, -dmin)).reshape(Yg.shape)     # distância até a borda (+ dentro)
    xc = mc.foot_xc(Yg)
    ax = np.abs(Xg - xc)
    # blocos da borda
    borda = ss(0.15, 0.3, de) * (1 - ss(1.25, 1.4, de))
    blocos = borda * ss(0.04, 0.12, np.abs(np.mod(per / 1.5, 1.0) - 0.5) * 1.5 - 0.0) * \
        (np.abs(np.mod(per / 1.5, 1.0) - 0.13) > 0.12)
    meio = ss(1.55, 1.7, de)
    frente = ss(8.4, 8.8, Yg)
    salto = 1 - ss(0.2, 0.6, Yg)
    cyf = Yg - 0.55 * ax
    cyb = Yg + 0.55 * ax
    lf_ = (np.mod(cyf / 1.7, 1.0) < 0.58).astype(float)
    lb_ = (np.mod(cyb / 1.6, 1.0) < 0.58).astype(float)
    centro = ss(0.18, 0.3, ax)
    lugs = meio * centro * (frente * lf_ + salto * lb_)
    arco = meio * (1 - frente) * (1 - salto) * (np.mod(Yg / 0.55, 1.0) < 0.35)
    alto = np.clip(blocos + lugs, 0, 1)
    alto = box_blur(alto, 1)
    H = 0.22 * alto + 0.04 * arco
    n1 = fbm2(Yg, Xg, 2.5, 3, 71)
    col = BORRACHA[None, None] * (0.85 + 0.2 * n1[..., None])
    gasto = alto * (0.6 + 0.4 * n1)
    col = col * (1 + 0.35 * gasto[..., None])
    sujo = (1 - alto) * (0.3 + 0.5 * n1)
    col = col * (1 - 0.3 * sujo[..., None]) + POEIRA[None, None] * 0.3 * sujo[..., None]
    rough = 0.9 - 0.08 * alto
    sx = 31.5 / (w - 2 * mc.PAD) + 0 * H
    sy = 14.0 / (h - 2 * mc.PAD) + 0 * H
    return col, H, rough, np.zeros_like(H), sx, sy, False


def paint_cadarco():
    x0, y0, w, h = mc.R_CAD
    fx, fy = region_f(mc.R_CAD)
    a = fx[None, :] + 0 * fy[:, None]
    b = fy[:, None] + 0 * fx[None, :]
    tr = 0.5 + 0.25 * (np.cos(2 * np.pi * (a * 26 + b * 3)) + np.cos(2 * np.pi * (a * 26 - b * 3)))
    H = 0.012 * tr
    col = CADARCO[None, None] * (0.78 + 0.3 * tr[..., None])
    rough = 0.9 + 0 * H
    return col, H, rough, np.zeros_like(H), 3.0 / w + 0 * H, 0.75 / h + 0 * H, False


def paint_ilhos():
    x0, y0, w, h = mc.R_MET
    fx, fy = region_f(mc.R_MET)
    b = np.clip(fy, 0, 1)[:, None] + 0 * fx[None, :]
    lip = np.sin(np.pi * np.clip((b - 0.15) / 0.7, 0, 1))
    H = 0.008 * lip
    col = ILHOS[None, None] * (0.8 + 0.5 * lip[..., None])
    rough = 0.38 + 0 * H
    metal = 0.85 + 0 * H
    return col, H, rough, metal, 1.9 / w + 0 * H, 0.14 / h + 0 * H, True


def paint_alca():
    x0, y0, w, h = mc.R_ALCA
    fx, fy = region_f(mc.R_ALCA)
    a = fx[None, :] * 5.6 + 0 * fy[:, None]
    b = np.mod(fy, 1.0)[:, None] + 0 * fx[None, :]
    lista = np.maximum(1 - ss(0.05, 0.07, np.abs(b - 0.25)), 1 - ss(0.05, 0.07, np.abs(b - 0.75)))
    rib = 0.5 + 0.5 * np.sin(2 * np.pi * a / 0.12)
    H = 0.008 * rib
    EMIS['alca'] = lista
    col = ALCA[None, None] * (0.88 + 0.16 * rib[..., None])
    col = col * (1 - lista[..., None]) + LISTA[None, None] * (0.9 + 0.12 * rib[..., None]) * lista[..., None]
    rough = 0.86 + 0 * H
    return col, H, rough, np.zeros_like(H), 5.6 / w + 0 * H, 2.9 / h + 0 * H, False


def paint_lingueta():
    x0, y0, w, h = mc.R_LING
    fx, fy = region_f(mc.R_LING)
    a = np.clip(fx, 0, 1)[None, :] * 5.0 + 0 * fy[:, None]
    b = np.clip(fy, 0, 1)[:, None] * 3.4 + 0 * fx[None, :]
    d = np.minimum(np.minimum(b, a), 5.0 - a) - 0.38                  # debrum em cima e nos lados (d < 0 dentro)
    m_b = inside(d)
    weave = 0.5 + 0.5 * np.sin(2 * np.pi * a / 0.26) * np.sin(2 * np.pi * b / 0.26)
    puff = np.sin(np.pi * np.clip(a / 5.0, 0, 1))
    st = stitch(d, a + b, 0.17)
    H = 0.012 * weave * (1 - m_b) + 0.12 * puff + 0.03 * ss(0.0, 0.08, -d) + 0.015 * st
    col = NYLON_LING[None, None] * (0.92 + 0.1 * weave[..., None])
    col = col * (1 - m_b[..., None]) + DEBRUM[None, None] * m_b[..., None]
    col = col * (1 - 0.9 * st[..., None]) + LINHA[None, None] * 0.9 * st[..., None]
    rough = 0.84 * (1 - m_b) + 0.6 * m_b
    return col, H, rough, np.zeros_like(H), 5.0 / w + 0 * H, 3.4 / h + 0 * H, False


def make_textures(out_dir, nome='coturno'):
    cor = np.zeros((TEX, TEX, 3)); nrm = np.zeros((TEX, TEX, 3)); orm = np.zeros((TEX, TEX, 3))
    nrm[..., 2] = 1.0
    orm[..., 0] = 1.0
    for region, fn in [(mc.R_UP, paint_upper), (mc.R_COL, paint_collar), (mc.R_VIRA, paint_vira),
                       (mc.R_LADO, paint_lado), (mc.R_FUNDO, paint_fundo), (mc.R_CAD, paint_cadarco),
                       (mc.R_MET, paint_ilhos), (mc.R_ALCA, paint_alca), (mc.R_LING, paint_lingueta)]:
        x0, y0, w, h = region
        col, H, rough, metal, sx, sy, wrap = fn()
        # sombra das cavidades (costuras, vincos, sulcos dos cravos)
        cav = np.clip((box_blur(H, 3) - H) / 0.03, 0, 1)
        col = col * (1 - 0.35 * cav[..., None])
        cor[y0:y0 + h, x0:x0 + w] = np.clip(col, 0, 1)
        nrm[y0:y0 + h, x0:x0 + w] = to_normal(H, sx, sy, wrap_x=wrap)
        orm[y0:y0 + h, x0:x0 + w, 1] = np.clip(rough, 0.05, 1)
        orm[y0:y0 + h, x0:x0 + w, 2] = np.clip(metal, 0, 1)
        if PALETAS[PAL].get("emis"):
            k = {paint_upper: 'up', paint_vira: 'vira', paint_lado: 'lado', paint_alca: 'alca'}.get(fn)
            orm[y0:y0 + h, x0:x0 + w, 0] = np.clip(EMIS[k], 0, 1) if k else 0.0
        print('  região', region, 'ok')
    Image.fromarray((cor * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_cor.png', optimize=True)
    Image.fromarray(((nrm * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_relevo.png', optimize=True)
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).save(out_dir + '/' + nome + '_orm.png', optimize=True)
    print('texturas gravadas em', out_dir)


if __name__ == '__main__':
    # python3 tools/coturno_tex.py <paleta> <pasta> <nome>: só as texturas (a malha é a mesma do coturno)
    import sys
    paleta(sys.argv[1])
    make_textures(sys.argv[2], sys.argv[3])
