## Texturas da KAR98 GLACIAL (skin lendária de gelo da Kar98), todas feitas aqui com numpy (desenho próprio):
##   kar98gelo_d.png  vista de lado da coronha e do guarda-mão (16 px por cm, x de -1 a 99 cm e y de -18,5 a 3 cm do
##                    desenho de tools/build_kar98.gd): veios de água gelada que nascem na soleira e correm para a
##                    frente, galhando como raio. R = perto do veio (1 = no meio, 0 = a 0,4 cm ou mais), G/B = seno e
##                    cosseno da fase da água (uma volta a cada 6 cm de veio, crescendo no sentido em que ela corre),
##                    A = grossura do veio mais perto (1 tronco, 0,6 galho, 0,35 ponta)
##   kar98gelo_t.png  repete a cada 5 cm: R/G = inclinação de cada faceta do gelo (células), B = trinca na borda das
##                    células, A = ruído suave (geada, névoa)
##   kar98gelo_mira.png  retículo da mira especial "Floco Polar": floco de seis braços com galhinhos, ponto
##                       sextavado no meio e o sextavado quebrado em volta (soma na cena: fundo preto)
##   kar98gelo_neve.png  quatro flocos de neve (2 x 2) para os flocos que soltam da arma (cinza = quanto aparece)
## uso: python3 tools/make_kar98_gelo.py [pasta para as prévias]
import os
import sys
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "weapons")
PREV = sys.argv[1] if len(sys.argv) > 1 else ""

# perfil da coronha (o mesmo de tools/build_kar98.gd)
P_BOT = [(0.0, -17.62), (0.5, -17.46), (4.5, -16.27), (9.5, -14.45), (14.5, -12.61), (17.5, -11.49), (19.5, -10.8), (20.6, -10.88),
	(21.5, -11.17), (22.5, -11.67), (23.5, -11.88), (24.5, -11.93), (25.5, -11.72), (26.5, -10.7), (27.5, -9.1), (28.5, -7.88), (29.5, -7.01),
	(30.5, -6.49), (31.5, -6.15), (33.0, -5.78), (36.0, -5.58), (39.6, -5.5), (44.0, -5.32), (48.0, -5.13), (52.0, -4.9), (56.0, -4.74),
	(60.0, -4.58), (70.0, -4.22), (80.0, -3.88), (81.0, -3.86), (82.6, -3.6), (84.0, -3.55), (93.6, -3.5), (94.6, -3.5)]
P_TOP = [(0.0, -2.47), (5.0, -2.14), (10.0, -1.73), (15.0, -1.39), (18.5, -1.16), (19.9, -1.08), (20.7, -1.12), (21.5, -1.36), (22.5, -1.9),
	(23.5, -2.25), (24.5, -2.33), (25.5, -2.2), (26.5, -1.98), (27.5, -1.66), (28.5, -1.33), (29.5, -1.04), (30.5, -0.78), (31.6, -0.45),
	(33.0, -0.12), (35.0, 0.12), (81.0, 0.15), (81.6, 0.15), (82.6, -0.3), (94.6, -0.3)]
HG_X0, HG_X1, HG_BOT, HG_TOP = 69.5, 81.3, 0.12, 2.35


def cr(pts, x):
	"""curva suave pelos pontos (Hermite com tangentes de Catmull-Rom), igual a _cr de build_kar98.gd"""
	n = len(pts)
	if x <= pts[0][0]:
		return pts[0][1]
	if x >= pts[-1][0]:
		return pts[-1][1]
	i = 0
	while i < n - 2 and x > pts[i + 1][0]:
		i += 1
	p1, p2 = pts[i], pts[i + 1]
	p0 = pts[i - 1] if i > 0 else (2 * p1[0] - p2[0], 2 * p1[1] - p2[1])
	p3 = pts[i + 2] if i + 2 < n else (2 * p2[0] - p1[0], 2 * p2[1] - p1[1])
	h = p2[0] - p1[0]
	t = (x - p1[0]) / h
	m1 = (p2[1] - p0[1]) / (p2[0] - p0[0]) * h
	m2 = (p3[1] - p1[1]) / (p3[0] - p1[0]) * h
	t2 = t * t
	t3 = t2 * t
	return (2 * t3 - 3 * t2 + 1) * p1[1] + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2[1] + (t3 - t2) * m2


def top(x):
	return cr(P_TOP, x)


def bot(x):
	return cr(P_BOT, x)


def inside(x, y, m=0.3):
	"""dentro da coronha ou do guarda-mão de cima (vistos de lado), com folga m da borda"""
	if 0.4 + m <= x <= 94.4 - m and bot(x) + m <= y <= top(x) - m:
		return True
	return HG_X0 + m <= x <= HG_X1 - m and HG_BOT <= y <= HG_TOP - m


def sstep(a, b, x):
	t = np.clip((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ---------------- veios ----------------
SEGS = []          # (x0, y0, x1, y1, s0, s1, w0, w1): trechos de veio (cm), fase s (cm de água) e grossura
rv = np.random.default_rng(98121)


def add_path(pts, w0, w1):
	"""pts = [(x, y, s)]: guarda os trechos com a grossura indo de w0 a w1"""
	n = len(pts)
	for i in range(n - 1):
		a, b = pts[i], pts[i + 1]
		f0 = i / max(n - 1, 1)
		f1 = (i + 1) / max(n - 1, 1)
		SEGS.append((a[0], a[1], b[0], b[1], a[2], b[2], w0 + (w1 - w0) * f0, w0 + (w1 - w0) * f1))


def branch(x, y, ang, s, length, w, level):
	"""galho livre: anda tremendo (raio) até o comprimento ou até sair da peça; solta galhinhos"""
	pts = [(x, y, s)]
	step = 0.28
	walked = 0.0
	nxt = rv.uniform(0.8, 1.6)
	while walked < length:
		ang += rv.normal(0.0, 0.32)
		nx = x + math.cos(ang) * step
		ny = y + math.sin(ang) * step
		if not inside(nx, ny, 0.25):
			break
		x, y = nx, ny
		s += step
		walked += step
		pts.append((x, y, s))
		if level < 2 and walked > nxt and walked < length * 0.8:
			nxt = walked + rv.uniform(1.0, 2.2)
			if rv.random() < 0.3:
				sd = 1.0 if rv.random() < 0.5 else -1.0
				branch(x, y, ang + sd * rv.uniform(0.5, 0.95), s, rv.uniform(0.5, 1.6), 0.35, level + 1)
	if len(pts) > 2:
		add_path(pts, w, w * 0.55)


def trunk(x0, x1, guide, s0, w=1.0, seed=0, gap=(4.0, 7.0), steer=0.22):
	"""tronco que segue a altura guide(x) tremendo como raio, do x0 ao x1, soltando galhos para os dois lados"""
	r = np.random.default_rng(seed)
	x = x0
	y = guide(x0)
	ang = 0.0
	s = s0
	pts = [(x, y, s)]
	step = 0.32
	nxt = x0 + r.uniform(*gap)
	while x < x1:
		want = math.atan2(guide(x + 2.5) - y, 2.5)
		ang = ang + (want - ang) * steer + r.normal(0.0, 0.3)
		ang = max(-1.1, min(1.1, ang))
		nx = x + math.cos(ang) * step
		ny = y + math.sin(ang) * step
		if not inside(nx, ny, 0.3):
			ang = want
			nx = x + math.cos(ang) * step
			ny = y + math.sin(ang) * step
			if not inside(nx, ny, 0.15):
				break
		x, y = nx, ny
		s += step
		pts.append((x, y, s))
		if x > nxt and x < x1 - 1.5:
			nxt = x + r.uniform(*gap)
			for sd in (1.0, -1.0):
				if r.random() < 0.5:
					branch(x, y, ang + sd * r.uniform(0.45, 1.0), s, r.uniform(1.2, 3.6), 0.62, 1)
	add_path(pts, w, w * 0.8)


def rel(f, fx=None):
	"""guia na altura relativa f (0 = embaixo, 1 = em cima) da coronha, ondulando devagar"""
	def g(x):
		ff = f + (fx(x) if fx else 0.0)
		return bot(x) + ff * (top(x) - bot(x))
	return g


def wave(a, k, ph):
	return lambda x: a * math.sin(x * k + ph)


# troncos da soleira para a frente (a água nasce atrás e corre para o cano)
trunk(0.9, 27.0, rel(0.8, wave(0.05, 0.35, 0.3)), 0.0, 1.0, 11)
trunk(0.9, 93.6, lambda x: rel(0.5, wave(0.07, 0.21, 1.1))(x) if x < 33.0 else rel(0.56, wave(0.1, 0.17, 2.0))(x), 0.0, 1.0, 12)
trunk(1.1, 24.5, rel(0.2, wave(0.05, 0.3, 2.4)), 0.0, 0.9, 13)
# guarda-mão e a frente da coronha
trunk(49.5, 93.0, rel(0.17, wave(0.05, 0.25, 0.7)), 49.5, 0.9, 15)
trunk(70.0, 80.6, lambda x: 1.9 + 0.12 * math.sin(x * 0.9), 70.0, 0.7, 16, gap=(3.0, 5.0))

PX = 16.0
XMIN, XMAX = -1.0, 99.0
YMIN, YMAX = -18.5, 3.0
W = int(round((XMAX - XMIN) * PX))
H = int(round((YMAX - YMIN) * PX))
RANGE = 0.4                                # cm: até onde o R guarda a distância
WL = 6.0                                   # cm de veio por volta da fase


def raster():
	D = np.full((H, W), 1e9, np.float32)
	S = np.zeros((H, W), np.float32)
	WD = np.zeros((H, W), np.float32)
	for (x0, y0, x1, y1, s0, s1, w0, w1) in SEGS:
		lo_x = min(x0, x1) - RANGE
		hi_x = max(x0, x1) + RANGE
		lo_y = min(y0, y1) - RANGE
		hi_y = max(y0, y1) + RANGE
		i0 = max(0, int((lo_x - XMIN) * PX))
		i1 = min(W, int((hi_x - XMIN) * PX) + 2)
		j0 = max(0, int((YMAX - hi_y) * PX))
		j1 = min(H, int((YMAX - lo_y) * PX) + 2)
		if i0 >= i1 or j0 >= j1:
			continue
		xs = XMIN + (np.arange(i0, i1) + 0.5) / PX
		ys = YMAX - (np.arange(j0, j1) + 0.5) / PX
		XX, YY = np.meshgrid(xs, ys)
		dx, dy = x1 - x0, y1 - y0
		L2 = dx * dx + dy * dy
		t = np.clip(((XX - x0) * dx + (YY - y0) * dy) / max(L2, 1e-9), 0.0, 1.0)
		px = x0 + dx * t
		py = y0 + dy * t
		d = np.sqrt((XX - px) ** 2 + (YY - py) ** 2)
		sub = D[j0:j1, i0:i1]
		m = d < sub
		sub[m] = d[m]
		S[j0:j1, i0:i1][m] = (s0 + (s1 - s0) * t)[m]
		WD[j0:j1, i0:i1][m] = (w0 + (w1 - w0) * t)[m]
	r = np.clip(1.0 - D / RANGE, 0.0, 1.0)
	ph = S / WL * 2.0 * np.pi
	img = np.stack([r, 0.5 + 0.5 * np.sin(ph), 0.5 + 0.5 * np.cos(ph), np.where(r > 0.0, WD, 0.0)], -1)
	return img, D


vein, DIST = raster()
Image.fromarray((np.clip(vein, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "kar98gelo_d.png"))
print("veios:", len(SEGS), "trechos;", W, "x", H)

if PREV:
	# prévia: silhueta azul com os veios acesos (só para olhar)
	XX, YY = np.meshgrid(XMIN + (np.arange(W) + 0.5) / PX, YMAX - (np.arange(H) + 0.5) / PX)
	tb = np.vectorize(top)(XX[0])
	bb = np.vectorize(bot)(XX[0])
	sil = ((YY <= tb[None, :]) & (YY >= bb[None, :]) & (XX >= 0.0) & (XX <= 94.6)) | ((XX >= HG_X0) & (XX <= HG_X1) & (YY >= HG_BOT) & (YY <= HG_TOP))
	core = 1.0 - sstep(0.05 + 0.07 * vein[..., 3] - 0.03, 0.05 + 0.07 * vein[..., 3] + 0.03, DIST)
	glow = np.exp(-np.maximum(DIST - 0.08, 0.0) / 0.12) * (DIST < RANGE)
	base = np.where(sil[..., None], np.array([0.25, 0.5, 0.66]), np.array([0.08, 0.08, 0.1]))
	col = base + glow[..., None] * np.array([0.1, 0.5, 0.6]) + core[..., None] * np.array([0.6, 0.5, 0.4])
	Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(os.path.join(PREV, "veios_previa.png"))

# ---------------- facetas, trincas e ruído (repete) ----------------
N = 256
rt = np.random.default_rng(5521)
NP = 13
pts = rt.random((NP, 2))
tilt = rt.normal(0.0, 1.0, (NP, 2))
tilt = tilt / np.linalg.norm(tilt, axis=1, keepdims=True) * rt.uniform(0.18, 0.6, (NP, 1))
yy, xx = np.mgrid[0:N, 0:N]
u = (xx + 0.5) / N
v = (yy + 0.5) / N
F1 = np.full((N, N), 9.0)
F2 = np.full((N, N), 9.0)
ID = np.zeros((N, N), int)
for i in range(NP):
	for ox in (-1, 0, 1):
		for oy in (-1, 0, 1):
			d = np.sqrt((u - pts[i, 0] - ox) ** 2 + (v - pts[i, 1] - oy) ** 2)
			c1 = d < F1
			F2 = np.where(c1, F1, np.minimum(F2, d))
			ID = np.where(c1, i, ID)
			F1 = np.where(c1, d, F1)
edge = F2 - F1
crack = 1.0 - sstep(0.0, 2.2 / N, edge)


def pnoise(beta, seed):
	"""ruído que repete (FFT): 1/f^beta, de 0 a 1"""
	r = np.random.default_rng(seed)
	f = np.fft.fft2(r.normal(0, 1, (N, N)))
	ky = np.fft.fftfreq(N)[:, None]
	kx = np.fft.fftfreq(N)[None, :]
	k = np.sqrt(kx * kx + ky * ky)
	k[0, 0] = 1.0
	n = np.real(np.fft.ifft2(f / k ** beta))
	n -= n.min()
	return n / n.max()


nz = pnoise(1.5, 77)
tex_t = np.stack([0.5 + 0.5 * tilt[ID, 0], 0.5 + 0.5 * tilt[ID, 1], crack, nz], -1)
Image.fromarray((np.clip(tex_t, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "kar98gelo_t.png"))

# ---------------- mira especial "Floco Polar" ----------------
S4 = 1024
C = S4 / 2
R = S4 / 2


def arm_pts(a, r):
	return (C + math.cos(a) * r * R, C - math.sin(a) * r * R)


lines = Image.new("L", (S4, S4), 0)
dl = ImageDraw.Draw(lines)
for k in range(6):
	a = math.radians(90 + 60 * k)
	dl.line([arm_pts(a, 0.17), arm_pts(a, 0.6)], fill=255, width=7)
	# galhinhos abrindo para fora, dois pares
	for (rr, ll) in ((0.3, 0.095), (0.44, 0.075)):
		for sd in (1, -1):
			b = a + sd * math.radians(55)
			p0 = arm_pts(a, rr)
			dl.line([p0, (p0[0] + math.cos(b) * ll * R, p0[1] - math.sin(b) * ll * R)], fill=255, width=6)
	# ponta: cristal em losango
	tip = arm_pts(a, 0.64)
	ca, sa = math.cos(a), -math.sin(a)
	cb, sb = -sa, ca
	q = [(tip[0] + ca * 0.05 * R, tip[1] + sa * 0.05 * R), (tip[0] + cb * 0.022 * R, tip[1] + sb * 0.022 * R),
		(tip[0] - ca * 0.045 * R, tip[1] - sa * 0.045 * R), (tip[0] - cb * 0.022 * R, tip[1] - sb * 0.022 * R)]
	dl.polygon(q, fill=255)
	# sextavado quebrado em volta: cada lado com um vão no meio (onde o braço aponta)
	v0 = arm_pts(math.radians(60 * k + 60), 0.82)
	v1 = arm_pts(math.radians(60 * k + 120), 0.82)
	for (f0, f1) in ((0.0, 0.34), (0.66, 1.0)):
		dl.line([(v0[0] + (v1[0] - v0[0]) * f0, v0[1] + (v1[1] - v0[1]) * f0), (v0[0] + (v1[0] - v0[0]) * f1, v0[1] + (v1[1] - v0[1]) * f1)],
			fill=170, width=5)
# ponto sextavado no meio
dl.polygon([arm_pts(math.radians(30 + 60 * k), 0.03) for k in range(6)], fill=255)
lin = np.asarray(lines, np.float32) / 255.0
glow = np.asarray(lines.filter(ImageFilter.GaussianBlur(14)), np.float32) / 255.0
mira = lin[..., None] * np.array([0.88, 0.98, 1.0]) + glow[..., None] * np.array([0.12, 0.62, 0.95]) * 1.6
mi = Image.fromarray((np.clip(mira, 0, 1) * 255).astype(np.uint8), "RGB").resize((256, 256), Image.LANCZOS)
mi.save(os.path.join(OUT, "kar98gelo_mira.png"))

# ---------------- flocos de neve (2 x 2) ----------------
F4 = 256
sheet = Image.new("L", (2 * F4, 2 * F4), 0)


def flake(kind, seed):
	r = np.random.default_rng(seed)
	im = Image.new("L", (F4, F4), 0)
	d = ImageDraw.Draw(im)
	c = F4 / 2
	L = F4 * 0.44
	for k in range(6):
		a = math.radians(60 * k + 90)
		ca, sa = math.cos(a), -math.sin(a)
		d.line([(c, c), (c + ca * L, c + sa * L)], fill=255, width=12 if kind != 2 else 16)
		if kind == 0:          # galhos em pares ao longo do braço
			for rr, ll in ((0.35, 0.32), (0.6, 0.24), (0.82, 0.13)):
				for sd in (1, -1):
					b = a + sd * math.radians(60)
					p = (c + ca * L * rr, c + sa * L * rr)
					d.line([p, (p[0] + math.cos(b) * L * ll, p[1] - math.sin(b) * L * ll)], fill=255, width=9)
		elif kind == 1:        # placa sextavada no meio e pontas em losango
			p = (c + ca * L * 0.85, c + sa * L * 0.85)
			d.ellipse([p[0] - 14, p[1] - 14, p[0] + 14, p[1] + 14], fill=255)
		elif kind == 2:        # estrela grossa com galhos curtos perto da ponta
			for sd in (1, -1):
				b = a + sd * math.radians(55)
				p = (c + ca * L * 0.62, c + sa * L * 0.62)
				d.line([p, (p[0] + math.cos(b) * L * 0.22, p[1] - math.sin(b) * L * 0.22)], fill=255, width=11)
		else:                  # samambaia: muitos galhinhos finos
			for i in range(5):
				rr = 0.25 + 0.15 * i
				for sd in (1, -1):
					b = a + sd * math.radians(58)
					p = (c + ca * L * rr, c + sa * L * rr)
					ll = 0.2 * (1.0 - i * 0.15) * r.uniform(0.85, 1.1)
					d.line([p, (p[0] + math.cos(b) * L * ll, p[1] - math.sin(b) * L * ll)], fill=255, width=7)
	if kind == 1:
		d.polygon([(c + math.cos(math.radians(30 + 60 * k)) * L * 0.3, c - math.sin(math.radians(30 + 60 * k)) * L * 0.3) for k in range(6)], fill=255)
	return im.filter(ImageFilter.GaussianBlur(2.2))


for i in range(4):
	sheet.paste(flake(i, 40 + i), ((i % 2) * F4, (i // 2) * F4))
sheet.resize((128, 128), Image.LANCZOS).save(os.path.join(OUT, "kar98gelo_neve.png"))
print("texturas da KAR98 GLACIAL prontas")
