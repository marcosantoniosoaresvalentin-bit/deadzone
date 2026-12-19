# DZ Painel: arte do app feita em código (emblema, ícones do Android, letras DZ e fundo).
# python3 tools/gen_arte.py  (precisa de Pillow e numpy; roda no computador, o resultado vai para assets/arte)
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops

AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.join(AQUI, "..", "assets", "arte")
os.makedirs(SAIDA, exist_ok=True)
SS = 4  # desenha 4x maior e reduz (bordas lisas)

VERMELHO = (226, 26, 31)
VERMELHO_ESC = (120, 8, 12)
PRATA_CLARA = (236, 239, 243)
PRATA = (170, 176, 186)
PRATA_ESC = (78, 83, 92)


def mascara(tam, poligonos, borra=0):
    """máscara L (0..255) dos polígonos (lista de listas de pontos em 0..1)"""
    w, h = tam
    m = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(m)
    for p in poligonos:
        d.polygon([(x * w * SS, y * h * SS) for x, y in p], fill=255)
    m = m.resize((w, h), Image.LANCZOS)
    if borra:
        m = m.filter(ImageFilter.GaussianBlur(borra))
    return m


def gradiente(tam, c0, c1, angulo=90.0, curva=1.0):
    """imagem RGB com gradiente linear de c0 a c1 (ângulo em graus, 90 = de cima para baixo)"""
    w, h = tam
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    a = math.radians(angulo)
    t = (x / max(w - 1, 1)) * math.cos(a) + (y / max(h - 1, 1)) * math.sin(a)
    t = (t - t.min()) / max(t.max() - t.min(), 1e-6)
    t = t ** curva
    c0 = np.array(c0, np.float32)
    c1 = np.array(c1, np.float32)
    rgb = c0[None, None, :] * (1 - t[..., None]) + c1[None, None, :] * t[..., None]
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def metal(tam, claro, escuro, faixas=True, semente=1):
    """metal escovado: gradiente de cima para baixo com uma faixa de brilho e riscos finos"""
    w, h = tam
    rng = np.random.default_rng(semente)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    t = y / max(h - 1, 1)
    base = 0.55 + 0.45 * np.cos(t * math.pi * 1.15)            # claro em cima, escuro embaixo
    if faixas:
        base += 0.35 * np.exp(-((t - 0.38) / 0.06) ** 2)       # faixa de brilho
        base -= 0.18 * np.exp(-((t - 0.62) / 0.10) ** 2)
    riscos = rng.normal(0, 1, (1, w)).astype(np.float32)
    riscos = np.repeat(riscos, h, 0)
    base += 0.04 * riscos + 0.03 * rng.normal(0, 1, (h, w)).astype(np.float32)
    base = np.clip(base, 0, 1.25)
    c0 = np.array(escuro, np.float32)
    c1 = np.array(claro, np.float32)
    rgb = c0 + (c1 - c0) * np.clip(base, 0, 1)[..., None]
    rgb += np.clip(base - 1, 0, 1)[..., None] * 120
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def colar(fundo, cor_img, m, desloc=(0, 0)):
    camada = Image.new("RGBA", fundo.size, (0, 0, 0, 0))
    ci = cor_img.convert("RGBA")
    ci.putalpha(m)
    camada.paste(ci, desloc, ci)
    return Image.alpha_composite(fundo, camada)


def brilho(fundo, m, cor, raio, forca=1.0):
    g = m.filter(ImageFilter.GaussianBlur(raio))
    g = g.point(lambda v: min(255, int(v * forca)))
    camada = Image.new("RGBA", fundo.size, cor + (0,))
    camada.putalpha(g)
    return Image.alpha_composite(fundo, camada)


def contorno(m, px):
    return m.filter(ImageFilter.MaxFilter(px * 2 + 1))


# ---------------- formas (coordenadas 0..1 no quadrado do emblema) ----------------
def engrenagem(cx, cy, r_ext, r_int, dentes=10, largura=0.5, giro=0.0):
    pts = []
    passo = 2 * math.pi / dentes
    for i in range(dentes):
        a0 = giro + i * passo
        # dente trapezoidal: base larga em r_int, topo mais estreito em r_ext
        a_base = passo * largura * 0.5
        a_topo = passo * largura * 0.34
        for a, r in ((a0 - passo * 0.5 + 0.0001, r_int), (a0 - a_base, r_int), (a0 - a_topo, r_ext), (a0 + a_topo, r_ext),
                     (a0 + a_base, r_int)):
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def circulo(cx, cy, r, n=96):
    return [(cx + math.cos(i * 2 * math.pi / n) * r, cy + math.sin(i * 2 * math.pi / n) * r) for i in range(n)]


def letra_z(x0, y0, w, h, esp, incl):
    """Z inclinado, cantos cortados (polígono único)"""
    c = esp * 0.45
    # contorno: barra de cima, diagonal, barra de baixo
    p = [
        (x0 + c, y0), (x0 + w, y0), (x0 + w, y0 + esp * 0.9),
        (x0 + esp * 1.25, y0 + h - esp),
        (x0 + w - c * 0.3, y0 + h - esp), (x0 + w - c * 1.2, y0 + h),
        (x0, y0 + h), (x0, y0 + h - esp * 0.9),
        (x0 + w - esp * 1.25, y0 + esp),
        (x0 + c * 0.3, y0 + esp),
    ]
    return [(x + (y0 + h - y) * incl, y) for x, y in p]


def letra_d(x0, y0, w, h, esp, incl):
    """D anguloso (cantos da direita cortados) para as letras DZ"""
    c = h * 0.34
    fora = [(x0, y0), (x0 + w - c, y0), (x0 + w, y0 + c), (x0 + w, y0 + h - c), (x0 + w - c, y0 + h), (x0, y0 + h)]
    ci = max(c - esp * 0.41, esp * 0.2)
    dentro = [(x0 + esp, y0 + esp), (x0 + w - esp - ci, y0 + esp), (x0 + w - esp, y0 + esp + ci),
              (x0 + w - esp, y0 + h - esp - ci), (x0 + w - esp - ci, y0 + h - esp), (x0 + esp, y0 + h - esp)]
    f = lambda pts: [(x + (y0 + h - y) * incl, y) for x, y in pts]
    return f(fora), f(dentro)


def coroa(cx, base_y, larg, alt):
    """coroa baixa e larga: 3 pontas altas com losango na ponta e 2 baixas entre elas"""
    x0 = cx - larg / 2
    x1 = cx + larg / 2
    b = base_y
    faixa = alt * 0.26
    topo = b - alt
    meio = b - alt * 0.55
    p = [
        (x0, b), (x0 - larg * 0.03, b - faixa - alt * 0.10),
        (x0 + larg * 0.06, topo + alt * 0.18),              # ponta esquerda
        (x0 + larg * 0.24, meio),
        (cx - larg * 0.12, b - alt * 0.62),
        (cx, topo),                                         # ponta do meio
        (cx + larg * 0.12, b - alt * 0.62),
        (x1 - larg * 0.24, meio),
        (x1 - larg * 0.06, topo + alt * 0.18),              # ponta direita
        (x1 + larg * 0.03, b - faixa - alt * 0.10),
        (x1, b),
    ]
    pontas = [(x0 + larg * 0.06, topo + alt * 0.18), (cx, topo), (x1 - larg * 0.06, topo + alt * 0.18)]
    return p, pontas, faixa


def losango(cx, cy, r):
    return [(cx, cy - r), (cx + r * 0.72, cy), (cx, cy + r), (cx - r * 0.72, cy)]


# ---------------- emblema: engrenagem + Z + coroa ----------------
def emblema(N=1024, camadas=False):
    tam = (N, N)
    vazio = Image.new("RGBA", tam, (0, 0, 0, 0))
    cx, cy = 0.5, 0.56
    # engrenagem
    g_ext = engrenagem(cx, cy, 0.36, 0.305, dentes=12, largura=0.52, giro=math.pi / 12)
    g_furo = circulo(cx, cy, 0.215)
    m_g = mascara(tam, [g_ext])
    m_furo = mascara(tam, [g_furo])
    m_g = ImageChops.subtract(m_g, m_furo)
    eng = vazio.copy()
    eng = brilho(eng, m_g, VERMELHO, N * 0.018, 0.9)
    eng = colar(eng, metal(tam, (92, 98, 108), (22, 24, 28), semente=3), m_g)
    # aro vermelho por dentro do furo
    m_aro = ImageChops.subtract(mascara(tam, [circulo(cx, cy, 0.232)]), m_furo)
    eng = colar(eng, gradiente(tam, (255, 70, 60), (150, 10, 14)), m_aro)
    eng = brilho(eng, m_aro, (255, 40, 40), N * 0.012, 0.8)
    # fio de luz na borda de cima da engrenagem
    m_luz = ImageChops.subtract(m_g, mascara(tam, [[(x, y + 0.006) for x, y in g_ext]]))
    eng = colar(eng, Image.new("RGB", tam, (205, 212, 222)), m_luz.point(lambda v: v * 0.8))
    # disco escuro dentro (fundo do Z)
    m_disco = mascara(tam, [circulo(cx, cy, 0.214)])
    disco = vazio.copy()
    disco = colar(disco, gradiente(tam, (26, 8, 10), (6, 6, 8), 90), m_disco)

    # Z
    zw, zh, esp = 0.34, 0.33, 0.085
    zp = letra_z(cx - zw / 2 - 0.035, cy - zh / 2 + 0.005, zw, zh, esp, 0.20)
    m_z = mascara(tam, [zp])
    z = vazio.copy()
    sombra = m_z.filter(ImageFilter.GaussianBlur(N * 0.012))
    camada = Image.new("RGBA", tam, (0, 0, 0, 0))
    camada.putalpha(sombra.point(lambda v: int(v * 0.85)))
    z = Image.alpha_composite(z, camada.transform(tam, Image.AFFINE, (1, 0, -N * 0.01, 0, 1, -N * 0.016)))
    z = colar(z, contorno(m_z, 3).point(lambda v: v) and gradiente(tam, (40, 4, 6), (40, 4, 6)), contorno(m_z, max(2, N // 170)))
    z = colar(z, gradiente(tam, (255, 74, 62), (168, 10, 16), 75, 0.9), m_z)
    # chanfro claro nas bordas de cima/esquerda do Z
    m_chanf = ImageChops.subtract(m_z, mascara(tam, [[(x + 0.006, y + 0.008) for x, y in zp]]))
    z = colar(z, Image.new("RGB", tam, (255, 178, 166)), m_chanf.point(lambda v: int(v * 0.9)))
    # riscos de desgaste no Z (bem leves)
    rng = np.random.default_rng(7)
    risco = Image.new("L", tam, 0)
    d = ImageDraw.Draw(risco)
    for _ in range(26):
        x = rng.uniform(0.3, 0.7) * N
        y = rng.uniform(0.4, 0.72) * N
        l = rng.uniform(0.02, 0.07) * N
        d.line([(x, y), (x + l, y - l * 0.35)], fill=int(rng.uniform(40, 90)), width=max(1, N // 400))
    risco = ImageChops.multiply(risco, m_z)
    z = colar(z, Image.new("RGB", tam, (60, 4, 6)), risco)

    # coroa
    cp, pontas, faixa = coroa(cx, cy - 0.318, 0.31, 0.20)
    m_c = mascara(tam, [cp] + [losango(px, py - 0.008, 0.026) for px, py in pontas])
    cor = vazio.copy()
    cor = brilho(cor, m_c, (255, 60, 50), N * 0.02, 0.55)
    cor = colar(cor, gradiente(tam, (22, 24, 28), (22, 24, 28)), contorno(m_c, max(3, N // 140)))
    cor = colar(cor, metal(tam, (246, 248, 252), (70, 75, 84), semente=5), m_c)
    # sombra embaixo das pontas (dá volume)
    m_sc = ImageChops.subtract(m_c, mascara(tam, [[(x, y - 0.012) for x, y in cp]]))
    cor = colar(cor, Image.new("RGB", tam, (52, 56, 64)), m_sc.point(lambda v: int(v * 0.85)))
    # faixa da coroa (linha escura) e pedra vermelha no meio
    by = cy - 0.318
    m_faixa = mascara(tam, [[(cx - 0.15, by - faixa * 0.55), (cx + 0.15, by - faixa * 0.55),
                             (cx + 0.155, by - faixa * 0.42), (cx - 0.155, by - faixa * 0.42)]])
    cor = colar(cor, Image.new("RGB", tam, (40, 42, 48)), ImageChops.multiply(m_faixa, m_c))
    m_pedra = mascara(tam, [losango(cx, by - faixa * 0.95, 0.03)])
    cor = brilho(cor, m_pedra, (255, 40, 40), N * 0.012, 1.0)
    cor = colar(cor, gradiente(tam, (255, 120, 110), (150, 0, 10), 60), m_pedra)
    for px, py in pontas:
        m_p = mascara(tam, [losango(px, py - 0.008, 0.016)])
        cor = colar(cor, gradiente(tam, (255, 90, 80), (170, 8, 14), 60), m_p)

    if camadas:
        return {"engrenagem": Image.alpha_composite(eng, Image.new("RGBA", tam, (0, 0, 0, 0))), "disco": disco, "z": z,
                "coroa": cor}
    out = Image.alpha_composite(eng, disco)
    out = Image.alpha_composite(out, z)
    out = Image.alpha_composite(out, cor)
    return out


def fundo_icone(N):
    """fundo do ícone: preto com luz vermelha embaixo e linhas diagonais finas"""
    y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N
    r = np.sqrt((x - 0.5) ** 2 + (y - 0.62) ** 2)
    luz = np.exp(-(r / 0.42) ** 2)
    rgb = np.zeros((N, N, 3), np.float32)
    rgb[..., 0] = 10 + 70 * luz
    rgb[..., 1] = 10 + 6 * luz
    rgb[..., 2] = 12 + 8 * luz
    linhas = (np.sin((x + y) * N * 0.20) > 0.93).astype(np.float32) * 6
    rgb += linhas[..., None]
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def letras_dz(W=640, H=300):
    """letras DZ do topo do app: D prata, Z vermelho, inclinadas (medidas em pixels: traço igual em todo lado)"""
    tam = (W, H)
    out = Image.new("RGBA", tam, (0, 0, 0, 0))
    altura = H * 0.74
    topo = H * 0.13
    esp = altura * 0.24
    incl = 0.20
    px = lambda pts: [(x / W, y / H) for x, y in pts]
    fora, dentro = letra_d(W * 0.05, topo, altura * 1.0, altura, esp, incl)
    m_d = ImageChops.subtract(mascara(tam, [px(fora)]), mascara(tam, [px(dentro)]))
    zp = letra_z(W * 0.05 + altura * 1.0 + esp * 0.35, topo, altura * 1.02, altura, esp, incl)
    m_z = mascara(tam, [px(zp)])
    tudo = ImageChops.lighter(m_d, m_z)
    out = brilho(out, m_z, (255, 40, 40), W * 0.02, 0.7)
    out = colar(out, Image.new("RGB", tam, (14, 14, 16)), contorno(tudo, 4))
    out = colar(out, metal(tam, (250, 251, 253), (104, 110, 120), semente=11), m_d)
    m_chd = ImageChops.subtract(m_d, mascara(tam, [px([(x + 2.5, y + 3.5) for x, y in fora])]))
    out = colar(out, Image.new("RGB", tam, (255, 255, 255)), m_chd.point(lambda v: int(v * 0.7)))
    out = colar(out, gradiente(tam, (255, 80, 66), (165, 10, 16), 80), m_z)
    m_ch = ImageChops.subtract(m_z, mascara(tam, [px([(x + 2.5, y + 3.5) for x, y in zp])]))
    out = colar(out, Image.new("RGB", tam, (255, 185, 175)), m_ch)
    bb = tudo.getbbox()
    return out.crop((max(0, bb[0] - 14), 0, min(W, bb[2] + 14), H))


def fundo_app(W=1280, H=720, semente=2):
    """fundo das telas: quase preto, metal escovado bem leve, faixas diagonais e luz vermelha nos cantos"""
    rng = np.random.default_rng(semente)
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    u = x / W
    v = y / H
    base = 11 + 4 * np.cos(v * math.pi)                           # mais claro em cima
    escov = rng.normal(0, 1, (1, W)).astype(np.float32)
    escov = np.repeat(escov, H, 0) * 1.4
    ruido = rng.normal(0, 1, (H, W)).astype(np.float32) * 1.2
    # placas diagonais (linhas de 45 graus muito apagadas)
    d = (x + y) / 26.0
    faixas = (np.abs((d % 8.0) - 4.0) < 0.06).astype(np.float32) * 5
    # luz vermelha: canto de cima à direita e de baixo à esquerda
    l1 = np.exp(-(((u - 1.0) / 0.35) ** 2 + ((v - 0.0) / 0.45) ** 2))
    l2 = np.exp(-(((u - 0.0) / 0.30) ** 2 + ((v - 1.0) / 0.40) ** 2))
    vinheta = 1 - 0.35 * (((u - 0.5) * 1.6) ** 2 + ((v - 0.5) * 1.6) ** 2)
    g = (base + escov + ruido + faixas) * vinheta
    rgb = np.stack([g + 46 * l1 + 38 * l2, g + 2 * l1, g + 3 * l1 + 2 * l2], -1)
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def main():
    e = emblema(1024)
    e.save(os.path.join(SAIDA, "emblema.png"))
    cam = emblema(768, camadas=True)
    for k, im in cam.items():
        im.save(os.path.join(SAIDA, "emblema_%s.png" % k))
    # ícone do Android (192) e ícone adaptável (432: frente com o emblema na área segura + fundo)
    f = fundo_icone(192)
    ic = Image.alpha_composite(f, e.resize((172, 172), Image.LANCZOS).crop((0, 0, 172, 172)).resize((172, 172)).
                               transform((192, 192), Image.AFFINE, (1, 0, -10, 0, 1, -6)))
    ic.save(os.path.join(SAIDA, "icone192.png"))
    frente = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    em = e.resize((264, 264), Image.LANCZOS)
    frente.paste(em, (84, 76), em)
    frente.save(os.path.join(SAIDA, "icone_frente.png"))
    fundo_icone(432).save(os.path.join(SAIDA, "icone_fundo.png"))
    letras_dz().save(os.path.join(SAIDA, "dz.png"))
    fundo_app().save(os.path.join(SAIDA, "fundo.jpg"), quality=90)
    print("arte pronta em", os.path.abspath(SAIDA))


if __name__ == "__main__":
    main()
