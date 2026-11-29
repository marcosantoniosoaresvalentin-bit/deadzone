# Gera as texturas da camiseta preta: estampa (frente: caveira com mira; costas: DEADZONE) e a malha do tecido.
# python3 tools/make_shirt_tex.py   (roda na pasta godot)
import math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
random.seed(7)
SS = 2              # desenha em 2x e reduz (bordas lisas)
P = 1024 * SS       # cada painel

def worn(mask, seed, amount=0.33):
    """silk gasto: furinhos e rachaduras na tinta"""
    rnd = random.Random(seed)
    n = Image.effect_noise((P // 24, P // 24), 70).resize((P, P), Image.BICUBIC)
    n2 = Image.effect_noise((P // 6, P // 6), 60).resize((P, P), Image.BICUBIC)
    m = ImageChops.add(n, n2, scale=2.0)
    holes = m.point(lambda v: 0 if v < 128 - 230 * amount else 255).filter(ImageFilter.MinFilter(3))
    cr = Image.new("L", (P, P), 255)
    d = ImageDraw.Draw(cr)
    for _ in range(38):
        x, y = rnd.uniform(0, P), rnd.uniform(0, P)
        a = rnd.uniform(0, math.tau)
        pts = [(x, y)]
        for _ in range(rnd.randint(3, 7)):
            a += rnd.uniform(-0.7, 0.7)
            L = rnd.uniform(10, 40) * SS
            x += math.cos(a) * L; y += math.sin(a) * L
            pts.append((x, y))
        d.line(pts, fill=0, width=max(1, int(rnd.uniform(1.0, 2.4) * SS)))
    return ImageChops.multiply(mask, ImageChops.multiply(holes, cr))

def skull():
    m = Image.new("L", (P, P), 0)
    d = ImageDraw.Draw(m)
    s = SS
    c = (P // 2, int(P * 0.47))
    # mira atrás da caveira: anel com 4 aberturas e marcas
    R1, R2 = 455 * s, 418 * s
    d.ellipse([c[0] - R1, c[1] - R1, c[0] + R1, c[1] + R1], fill=255)
    d.ellipse([c[0] - R2, c[1] - R2, c[0] + R2, c[1] + R2], fill=0)
    for k in range(4):
        a = k * math.pi / 2
        gx, gy = math.cos(a), math.sin(a)
        w = 34 * s
        # abertura no anel
        d.polygon([(c[0] + gx * 380 * s - gy * w, c[1] + gy * 380 * s + gx * w), (c[0] + gx * 480 * s - gy * w, c[1] + gy * 480 * s + gx * w),
                   (c[0] + gx * 480 * s + gy * w, c[1] + gy * 480 * s - gx * w), (c[0] + gx * 380 * s + gy * w, c[1] + gy * 380 * s - gx * w)], fill=0)
        # marca da mira entrando
        t = 11 * s
        d.polygon([(c[0] + gx * 500 * s - gy * t, c[1] + gy * 500 * s + gx * t), (c[0] + gx * 395 * s - gy * t, c[1] + gy * 395 * s + gx * t),
                   (c[0] + gx * 395 * s + gy * t, c[1] + gy * 395 * s - gx * t), (c[0] + gx * 500 * s + gy * t, c[1] + gy * 500 * s - gx * t)], fill=255)
    # contorno escuro em volta da caveira (separa da mira)
    sk = Image.new("L", (P, P), 0)
    e = ImageDraw.Draw(sk)
    cx, cy = c
    # crânio
    e.ellipse([cx - 300 * s, cy - 330 * s, cx + 300 * s, cy + 210 * s], fill=255)
    # maçãs do rosto e maxilar
    e.polygon([(cx - 290 * s, cy + 20 * s), (cx + 290 * s, cy + 20 * s), (cx + 250 * s, cy + 200 * s), (cx + 190 * s, cy + 250 * s),
               (cx - 190 * s, cy + 250 * s), (cx - 250 * s, cy + 200 * s)], fill=255)
    e.rounded_rectangle([cx - 185 * s, cy + 200 * s, cx + 185 * s, cy + 395 * s], radius=60 * s, fill=255)
    halo = sk.filter(ImageFilter.MaxFilter(1 + 2 * (26 * s // 2)))
    m = ImageChops.subtract(m, halo)
    m = ImageChops.lighter(m, sk)
    d = ImageDraw.Draw(m)
    # olhos (bravos: canto de dentro baixo, de fora alto)
    for sg in (-1, 1):
        ex = cx + sg * 128 * s
        pts = [(ex - sg * 92 * s, cy + 22 * s), (ex + sg * 104 * s, cy - 48 * s)]
        for k in range(1, 24):
            a = k / 24 * math.pi
            pts.append((ex + sg * math.cos(a) * 100 * s, cy + 10 * s + math.sin(a) * 96 * s - (1 - k / 24) * 30 * s))
        d.polygon(pts, fill=0)
    # nariz
    d.polygon([(cx, cy + 105 * s), (cx - 46 * s, cy + 190 * s), (cx - 10 * s, cy + 200 * s), (cx, cy + 186 * s), (cx + 10 * s, cy + 200 * s), (cx + 46 * s, cy + 190 * s)], fill=0)
    # dentes: linha da boca e separações
    d.rectangle([cx - 160 * s, cy + 292 * s, cx + 160 * s, cy + 306 * s], fill=0)
    for k in range(-3, 4):
        x = cx + k * 48 * s
        d.rectangle([x - 6 * s, cy + 250 * s, x + 6 * s, cy + 348 * s], fill=0)
    # rachadura no crânio
    d.line([(cx + 70 * s, cy - 325 * s), (cx + 50 * s, cy - 250 * s), (cx + 95 * s, cy - 200 * s), (cx + 70 * s, cy - 150 * s)], fill=0, width=14 * s)
    d.line([(cx + 95 * s, cy - 200 * s), (cx + 150 * s, cy - 185 * s)], fill=0, width=10 * s)
    # sombra da têmpora
    for sg in (-1, 1):
        d.line([(cx + sg * 250 * s, cy - 40 * s), (cx + sg * 215 * s, cy + 60 * s), (cx + sg * 230 * s, cy + 150 * s)], fill=0, width=12 * s)
    return worn(m, 1, 0.28)

def back():
    m = Image.new("L", (P, P), 0)
    d = ImageDraw.Draw(m)
    f = ImageFont.truetype("assets/fonts/Anton-Regular.ttf", 300 * SS)
    txt = "DEADZONE"
    # espaçamento entre letras
    sp = 10 * SS
    ws = [d.textlength(ch, font=f) for ch in txt]
    W = sum(ws) + sp * (len(txt) - 1)
    k = min(1.0, (P * 0.94) / W)
    if k < 1.0:
        f = ImageFont.truetype("assets/fonts/Anton-Regular.ttf", int(300 * SS * k))
        ws = [d.textlength(ch, font=f) for ch in txt]
        sp = int(sp * k)
        W = sum(ws) + sp * (len(txt) - 1)
    x = (P - W) / 2
    y = int(P * 0.17)
    for ch, w in zip(txt, ws):
        d.text((x, y), ch, font=f, fill=255)
        x += w + sp
    # traço com mira no meio
    by = int(P * 0.70)
    d.rectangle([P * 0.08, by - 7 * SS, P * 0.40, by + 7 * SS], fill=255)
    d.rectangle([P * 0.60, by - 7 * SS, P * 0.92, by + 7 * SS], fill=255)
    r1, r2 = 62 * SS, 48 * SS
    d.ellipse([P / 2 - r1, by - r1, P / 2 + r1, by + r1], fill=255)
    d.ellipse([P / 2 - r2, by - r2, P / 2 + r2, by + r2], fill=0)
    d.rectangle([P / 2 - 5 * SS, by - 80 * SS, P / 2 + 5 * SS, by + 80 * SS], fill=255)
    d.rectangle([P / 2 - 80 * SS, by - 5 * SS, P / 2 + 80 * SS, by + 5 * SS], fill=255)
    return worn(m, 2, 0.24)

front = skull()
bk = back()
atlas = Image.new("L", (P * 2, P), 0)
atlas.paste(front, (0, 0))
atlas.paste(bk, (P, 0))
atlas = atlas.resize((2048, 1024), Image.LANCZOS)
out = Image.new("RGBA", atlas.size, (226, 222, 212, 255))
out.putalpha(atlas)
out.save("assets/outfit/camiseta_estampa.png", optimize=True)

# malha do tecido (tileável): altura em tons de cinza; o shader tira a normal dela
T = 256
h = Image.new("L", (T, T))
px = h.load()
for y in range(T):
    for x in range(T):
        # pontos de tricô em V (jersey): colunas de laçadas
        u = (x % 8) / 8.0
        v = ((y + (4 if (x // 8) % 2 else 0)) % 8) / 8.0
        loop = math.sin(u * math.pi) * (0.6 + 0.4 * math.sin(v * math.pi * 2 + u * 3.0))
        px[x, y] = int(110 + 100 * loop)
n = Image.effect_noise((T, T), 22)
h = ImageChops.add(h, n, scale=2.0, offset=-60).filter(ImageFilter.GaussianBlur(0.6))
h.save("assets/outfit/malha.png", optimize=True)
print("ok", out.size)
