"""Ferramenta (roda no computador, não vai no jogo): artes dos paraquedas do lote 3. Mesmo formato dos outros
(tools/make_chutes_loja.py): velame visto de cima, esticado; x = envergadura (ponta esquerda -> direita),
y = corda (bordo de ataque em cima). Tudo desenhado aqui (numpy + PIL), desenho próprio:
  - picole (comum): três sabores (morango, manga e limão) escorrendo um no outro, só cores;
  - festa_junina (rara): chita de flores grandes com folhas e dois varais de bandeirinhas;
  - sol_nascente (lendária): sol nascendo no bordo de fuga, céu do dourado ao anil com nuvens e estrelas nas
    pontas; os raios que giram e o brilho do sol são do shader (canopy.gdshader, fx = 1).
Gera assets/vehicles/skins/chute_<id>.png (2048 x 576).
uso: python3 tools/make_chutes_lote3.py [id ...]   (sem id: todos)
"""
import math
import random
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from make_chutes_loja import (SS, W0, H0, W, H, X, Y, U, V, INK, WHITE, L, A, C, grow, shrink, soft, shift, paint,
                              add, mask_draw, P, mix, noise, fbm, bez, tube, star5, sparkle, blob, finish)


def elipse(cx, cy, rx, ry, rot=0.0, n=36):
    pts = []
    for i in range(n):
        a = i / n * 2 * math.pi
        px, py = math.cos(a) * rx, math.sin(a) * ry
        pts.append(P(cx + px * math.cos(rot) - py * math.sin(rot), cy + px * math.sin(rot) + py * math.cos(rot)))
    return pts


def folha_pts(cx, cy, comp, larg, rot, n=24):
    """folha pontuda (duas curvas que se encontram nas pontas), com o centro em (cx, cy)"""
    pts = []
    for i in range(n + 1):
        t = i / n
        x = (t - 0.5) * comp
        y = math.sin(t * math.pi) ** 0.85 * larg * 0.5
        pts.append((x, y))
    for i in range(n, -1, -1):
        t = i / n
        x = (t - 0.5) * comp
        y = -math.sin(t * math.pi) ** 1.1 * larg * 0.5
        pts.append((x, y))
    return [P(cx + x * math.cos(rot) - y * math.sin(rot), cy + x * math.sin(rot) + y * math.cos(rot)) for x, y in pts]


# =====================================================================================================
# PICOLÉ (comum): três sabores em faixas na corda (morango no bordo de ataque, manga no meio, limão atrás),
# cada um escorrendo em gotas redondas por cima do de baixo; brilho de gelo no alto de cada faixa
# =====================================================================================================
def picole():
    rng = random.Random(7)
    sab = [((246, 86, 128), (255, 150, 178)), ((255, 182, 52), (255, 216, 120)), ((112, 212, 140), (176, 240, 190))]
    img = np.zeros((H, W, 3), np.float32)
    img[:] = C(sab[2][0])
    limites = [196, 392]
    # de baixo para cima: cada sabor de cima cobre o de baixo e escorre
    for k in (1, 0):
        yb = limites[k]

        def fn(d, yb=yb, k=k):
            d.rectangle([0, 0, W, yb * SS], fill=255)
            x = rng.uniform(-30, 10)
            while x < W0 + 40:
                w = rng.uniform(26, 58)
                ln = rng.uniform(14, 74) * (1.0 if rng.random() < 0.7 else 0.35)
                # gota: corpo com a ponta redonda (um pouco mais larga)
                d.rectangle([P(x - w * 0.5, yb - 2)[0], P(x, yb - 2)[1], P(x + w * 0.5, yb)[0], P(x, yb + ln)[1]], fill=255)
                d.ellipse([P(x - w * 0.56, yb + ln - w * 0.55), P(x + w * 0.56, yb + ln + w * 0.55)], fill=255)
                x += w + rng.uniform(16, 70)
        m = soft(mask_draw(fn), 0.8)
        # meniscos: cantos côncavos entre as gotas (a calda é mole, não faz quina)
        m = np.clip(soft(m, 4.0) * 1.6 - 0.3, 0, 1) * 0.5 + m * 0.5
        m = np.clip((m - 0.35) * 3.5, 0, 1)
        tom = mix(sab[k][0], sab[k][1], np.clip(1 - (Y - (yb - 196)) / 196, 0, 1) * 0.55)
        # sombra suave do sabor de cima em cima do de baixo
        sh = np.clip(shift(soft(m, 6), 0, 7) - m, 0, 1)
        img *= (1 - 0.3 * sh[..., None])
        paint(img, m, tom)
    # faixa de cima com o mesmo degradê
    top = (Y < 1).astype(np.float32)
    # brilho de gelo: uma linha clara e larga no alto de cada faixa, ondulando de leve
    for y0 in (26, 222, 418):
        yc = y0 + 9 * np.sin(X / 160.0 + y0)
        lu = np.exp(-((Y - yc) / 9.0) ** 2) * (0.55 + 0.45 * noise(6, y0))
        add(img, lu * 0.22, (255, 255, 255))
    # gelo granulado bem fino
    gr = fbm(60, 91, 3) - 0.5
    img += gr[..., None] * 0.05
    finish(img, "picole", edge=(255, 238, 244), seam=0.1)


# =====================================================================================================
# FESTA JUNINA (rara): chita (fundo vermelho com flores grandes amarelas, azuis, brancas e rosas, folhas e
# florzinhas) e dois varais de bandeirinhas atravessando o velame
# =====================================================================================================
def flor(img, x, y, r, pal, rot, rng):
    """flor da chita: pétalas largas com contorno escuro, veios, pétalas de dentro mais claras e miolo pontilhado"""
    np_ = rng.choice([5, 6, 6, 7])

    def petalas(d, esc=1.0, rr=1.0):
        for i in range(np_):
            a = rot + i * 2 * math.pi / np_
            px, py = x + math.cos(a) * r * 0.52 * rr, y + math.sin(a) * r * 0.52 * rr
            d.polygon(elipse(px, py, r * 0.5 * esc * rr, r * 0.36 * esc * rr, a), fill=255)
    m = mask_draw(lambda d: petalas(d))
    paint(img, np.clip(grow(m, 3.2) - m, 0, 1), (40, 14, 18))            # contorno
    paint(img, m, pal[0])
    # sombra perto do miolo e veios
    cx, cy = X - x, Y - y
    rr = np.sqrt(cx * cx + cy * cy)
    paint(img, m * np.clip(1 - rr / (r * 0.95), 0, 1) * 0.45, pal[1])
    ang = np.arctan2(cy, cx) - rot
    ve = np.abs(((ang / (2 * math.pi / np_)) % 1.0) - 0.5) < 0.012 * r / np.maximum(rr, 1)
    paint(img, m * ve * (rr > r * 0.3) * (rr < r * 0.85) * 0.7, pal[1])
    # pétalas de dentro (menores, giradas meio passo)
    m2 = mask_draw(lambda d: [d.polygon(elipse(x + math.cos(rot + (i + 0.5) * 2 * math.pi / np_) * r * 0.3,
                                                y + math.sin(rot + (i + 0.5) * 2 * math.pi / np_) * r * 0.3,
                                                r * 0.27, r * 0.18, rot + (i + 0.5) * 2 * math.pi / np_), fill=255)
                              for i in range(np_)])
    paint(img, np.clip(grow(m2, 2.0) - m2, 0, 1) * 0.8, (40, 14, 18))
    paint(img, m2, pal[2])
    # miolo
    mc = np.clip((r * 0.22 - rr) * 1.0 * SS, 0, 1)
    paint(img, np.clip(grow(mc, 2.5) - mc, 0, 1), (40, 14, 18))
    paint(img, mc, pal[3])
    for i in range(10):
        a = i * 2 * math.pi / 10 + rot
        px, py = x + math.cos(a) * r * 0.13, y + math.sin(a) * r * 0.13
        paint(img, np.clip((r * 0.032 - np.sqrt((X - px) ** 2 + (Y - py) ** 2)) * SS, 0, 1), (255, 246, 220))


def festa_junina():
    rng = random.Random(624)
    img = np.zeros((H, W, 3), np.float32)
    img[:] = C((198, 26, 40))
    img *= (0.92 + 0.12 * fbm(8, 31, 3))[..., None]
    # florzinhas e bolinhas do fundo
    def miudos(d):
        for i in range(520):
            x, y = rng.uniform(0, W0), rng.uniform(0, H0)
            if rng.random() < 0.6:
                d.ellipse([P(x - 2.6, y - 2.6), P(x + 2.6, y + 2.6)], fill=255)
            else:
                for k in range(4):
                    a = k * math.pi / 2 + rng.random()
                    d.ellipse([P(x + math.cos(a) * 4 - 3, y + math.sin(a) * 4 - 3), P(x + math.cos(a) * 4 + 3, y + math.sin(a) * 4 + 3)], fill=180)
    paint(img, mask_draw(miudos) * 0.8, (255, 236, 200))
    pals = [((252, 206, 40), (214, 120, 20), (255, 240, 170), (36, 82, 196)),      # amarela, miolo azul
            ((58, 112, 224), (22, 48, 140), (176, 210, 255), (252, 206, 40)),     # azul, miolo amarelo
            ((250, 246, 236), (206, 180, 160), (255, 255, 255), (220, 40, 52)),    # branca, miolo vermelho
            ((246, 120, 168), (178, 40, 96), (255, 200, 222), (60, 150, 80))]     # rosa, miolo verde
    # posições das flores grandes (espalhadas sem encostar demais), com folhas atrás
    pos = []
    tries = 0
    while len(pos) < 30 and tries < 4000:
        tries += 1
        r = rng.uniform(52, 92)
        x, y = rng.uniform(-20, W0 + 20), rng.uniform(40, H0 - 10)
        if all(math.hypot(x - a, (y - b) * 1.0) > (r + c) * 0.95 for a, b, c in pos):
            pos.append((x, y, r))
    for (x, y, r) in pos:
        for k in range(rng.choice([2, 3])):
            a = rng.uniform(0, 2 * math.pi)
            fx, fy = x + math.cos(a) * r * 0.95, y + math.sin(a) * r * 0.95
            mf = mask_draw(lambda d: d.polygon(folha_pts(fx, fy, r * 1.05, r * 0.42, a), fill=255))
            paint(img, np.clip(grow(mf, 2.6) - mf, 0, 1), (30, 12, 16))
            paint(img, mf, mix((40, 146, 74), (96, 190, 90), noise(30, int(fx + fy)) * 0.6))
            nerv = mask_draw(lambda d: d.line([P(fx - math.cos(a) * r * 0.45, fy - math.sin(a) * r * 0.45),
                                               P(fx + math.cos(a) * r * 0.45, fy + math.sin(a) * r * 0.45)], fill=255, width=int(2.2 * SS)))
            paint(img, nerv * mf * 0.8, (170, 226, 140))
    for i, (x, y, r) in enumerate(pos):
        flor(img, x, y, r, pals[i % 4], rng.uniform(0, 6.28), rng)
    # varais de bandeirinhas (cordão escuro em arcos, bandeirinhas com a ponta em V)
    cores = [(255, 214, 40), (40, 120, 230), (60, 186, 90), (250, 250, 245), (255, 140, 30), (240, 92, 170), (140, 70, 210)]
    ci = 0
    for (y0, sag, postes) in [(30, 58, [-340, 342, 1024, 1706, 2388]), (300, 66, [0, 683, 1365, 2048])]:
        def corda_y(x):
            for a, b in zip(postes[:-1], postes[1:]):
                if a <= x <= b:
                    t = (x - a) / (b - a)
                    return y0 + sag * 4 * t * (1 - t)
            return y0
        pts = [(x, corda_y(x)) for x in range(-10, W0 + 12, 6)]
        sombra = mask_draw(lambda d: d.line([P(x + 3, y + 5) for x, y in pts], fill=255, width=int(3 * SS)))
        x = 8.0
        flags = []
        while x < W0:
            y = corda_y(x)
            dy = corda_y(x + 4) - corda_y(x - 4)
            rot = math.atan2(dy, 8) * 0.6
            flags.append((x, y, rot))
            x += 52
        for (fx, fy, rot) in flags:
            w, h = 40, 56
            cs, sn = math.cos(rot), math.sin(rot)

            def tr(px, py):
                return P(fx + px * cs - py * sn, fy + px * sn + py * cs)
            poly = [tr(-w / 2, 0), tr(w / 2, 0), tr(w / 2, h), tr(0, h * 0.72), tr(-w / 2, h)]
            mf = mask_draw(lambda d: d.polygon(poly, fill=255))
            som = shift(soft(mf, 3), 4, 6)
            img *= (1 - 0.35 * np.clip(som - mf, 0, 1))[..., None]
            col = cores[ci % len(cores)]
            ci += 1
            paint(img, np.clip(grow(mf, 1.6) - mf, 0, 1), (34, 18, 20))
            paint(img, mf, mix(col, tuple(min(255, c + 40) for c in col), np.clip((fy + 20 - Y) / 30, 0, 1) * 0.4))
        paint(img, sombra * 0.3, (30, 8, 10))
        corda = mask_draw(lambda d: d.line([P(x, y) for x, y in pts], fill=255, width=int(2.6 * SS)))
        paint(img, corda, (44, 28, 22))
    finish(img, "festa_junina", edge=(252, 206, 40), seam=0.1)


# =====================================================================================================
# SOL NASCENTE (lendária): o sol nasce no meio do bordo de fuga (meio disco), céu do dourado ao coral, magenta,
# violeta e anil nas pontas, raios largos, faixas de nuvem com a borda iluminada e estrelas sumindo perto do sol
# =====================================================================================================
SOL = (1024.0, 600.0, 150.0)     # centro x, y e raio do sol (px); o shader usa o mesmo lugar


def sol_nascente():
    rng = random.Random(1990)
    sx, sy, sr = SOL
    dx, dy = X - sx, Y - sy
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dx, -dy)
    # céu por distância do sol
    stops = [(0, (255, 248, 214)), (150, (255, 214, 120)), (260, (255, 160, 62)), (420, (240, 92, 74)),
             (600, (192, 48, 112)), (800, (104, 34, 128)), (1000, (40, 26, 96)), (1200, (14, 16, 52))]
    img = np.zeros((H, W, 3), np.float32)
    img[:] = C(stops[0][1])
    for (r0, c0), (r1, c1) in zip(stops[:-1], stops[1:]):
        t = np.clip((r - r0) / (r1 - r0), 0, 1)
        t = t * t * (3 - 2 * t)
        sel = (r >= r0)[..., None]
        img[:] = np.where(sel, mix(c0, c1, t), img)
    # raios largos (o shader faz os finos girando por cima)
    raio = np.clip(np.sin(ang * 9.0) * 0.5 + 0.5, 0, 1) ** 3 * np.clip((r - sr) / 120, 0, 1) * np.clip(1 - (r - 300) / 700, 0, 1)
    add(img, raio * 0.16, (255, 226, 150))
    # estrelas nas pontas (somem perto do sol)
    def estrelas(d):
        for i in range(700):
            x, y = rng.uniform(0, W0), rng.uniform(0, H0)
            dd = math.hypot(x - sx, y - sy)
            if dd < 760 or rng.random() > (dd - 760) / 500:
                continue
            rr = rng.choice([1.2, 1.4, 1.8, 2.4]) if rng.random() < 0.93 else 4.5
            if rr > 4:
                sparkle(d, x, y, rr * 2.4)
            else:
                d.ellipse([P(x - rr, y - rr), P(x + rr, y + rr)], fill=255)
    st = mask_draw(estrelas)
    add(img, soft(st, 1.5) * 0.6 + st * 0.8, (255, 246, 226))
    # faixas de nuvem: silhueta roxa com a borda de baixo (virada para o sol) dourada
    for (yc, amp, esp, seed) in [(470, 26, 30, 3), (520, 20, 24, 5), (380, 30, 22, 9), (300, 24, 16, 13)]:
        y_meio = yc + amp * np.sin(X / 210.0 + seed) + 18 * (noise(10, seed) - 0.5) * 2
        espes = esp * (0.55 + 0.9 * noise(14, seed + 1))
        m = np.clip((espes - np.abs(Y - y_meio)) / 3.0, 0, 1)
        m *= np.clip((np.abs(X - sx) - 60) / 140, 0, 1) * np.clip(noise(5, seed + 2) * 2.2 - 0.4, 0, 1)
        lado = np.clip((Y - y_meio) / np.maximum(espes, 1), -1, 1)
        perto = np.clip(1 - r / 1100, 0, 1)
        corpo = mix((80, 30, 92), (150, 54, 96), perto)
        paint(img, m, corpo)
        borda = m * np.clip(lado * 1.8 - 0.4, 0, 1) * (0.4 + perto)
        paint(img, np.clip(borda, 0, 1), (255, 196, 96))
    # o disco do sol (meio para fora do bordo de fuga) com um aro mais quente
    disco = np.clip((sr - r) * SS * 0.5, 0, 1)
    paint(img, disco, mix((255, 255, 236), (255, 206, 90), np.clip(r / sr, 0, 1) ** 2))
    aro = np.exp(-((r - sr) / 10.0) ** 2)
    add(img, aro * 0.35, (255, 150, 60))
    halo = np.exp(-np.clip(r - sr, 0, None) / 90.0) * (1 - disco)
    add(img, halo * 0.3, (255, 200, 120))
    finish(img, "sol_nascente", edge=(255, 196, 80), seam=0.08)


SKINS = {"picole": picole, "festa_junina": festa_junina, "sol_nascente": sol_nascente}

if __name__ == "__main__":
    names = sys.argv[1:] or list(SKINS)
    for nm in names:
        SKINS[nm]()
