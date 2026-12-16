## SCAR OSSUÁRIO (skin lendária exclusiva do 1º passe de batalha): peças de osso esculpidas e texturas, tudo feito
## aqui com numpy (desenho próprio, nada copiado).
##
## PEÇAS: cada peça é um campo de distância (esferas, elipsoides, cones arredondados, caixas arredondadas e os perfis da
## própria SCAR de tools/build_scar.gd, juntados com uniões suaves). O campo vira malha densa por "surface nets" numa
## grade fina; os vértices vão para cima da superfície pelo gradiente e levam a normal do campo, o material, o quanto
## o lugar é convexo (quina polida) ou côncavo e a oclusão própria. tools/build_scar_ossuario.gd simplifica cada peça
## até o número de triângulos dela, junta tudo na SCAR (que não muda) e grava scar_oss.res e scar_oss_f.res.
## Coordenadas do desenho da SCAR (cm): x para a frente (0 = traseira da caixa de cima), y para cima (0 = eixo do
## cano), s para a direita.
##
## uso: python3 tools/make_scar_ossuario.py pecas <saida.bin> [nome ...]   (só essas peças, se der nomes)
##      python3 tools/make_scar_ossuario.py texturas                        (assets/weapons/scar_oss_*.png)
import math
import os
import struct
import sys
import time

import numpy as np

# materiais (COLOR.r = código / 15; assets/weapons/scar_oss.gdshader)
OSSO = 10       # marfim
OSSO_V = 11     # marfim com rachaduras acesas de vermelho
BRASA = 12      # brasa: olhos e núcleos acesos
CAVO = 13       # fundo das cavidades (olhos, nariz, boca): escuro com o vermelho vindo de dentro
DENTE = 14      # dentes e presas (mais claro e polido)
CHIFRE = 15     # chifre: osso escurecendo até a ponta quase preta
LEITO = 6       # chapa escura embaixo do relevo: ferro preto fosco; o vermelho só sai de debaixo dos ossos (o 6 é a
                # bolinha da massa de mira, que esta arma não tem)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


# ================================================================ campos de distância
def smin(a, b, k):
	if k <= 0.0:
		return np.minimum(a, b)
	h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return b + (a - b) * h - k * h * (1.0 - h)


def smax(a, b, k):
	return -smin(-a, -b, k)


def _len(q):
	return np.sqrt(np.einsum("ij,ij->i", q, q))


def rot(ax, ang):
	"""matriz de rotação (colunas = eixos locais no mundo) em volta do eixo ax"""
	ax = np.asarray(ax, float)
	ax = ax / np.linalg.norm(ax)
	c, s = math.cos(ang), math.sin(ang)
	x, y, z = ax
	return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
		[y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
		[z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


def frame(fwd, up):
	"""base com Z = fwd e Y o mais perto de up (colunas X, Y, Z)"""
	z = np.asarray(fwd, float)
	z = z / np.linalg.norm(z)
	x = np.cross(np.asarray(up, float), z)
	x = x / np.linalg.norm(x)
	y = np.cross(z, x)
	return np.stack([x, y, z], 1)


class N:
	"""nó do campo: d(P) = distância (negativa dentro), m(P) = material; lo/hi = caixa que contém a peça"""
	lo = None
	hi = None

	def d(self, P):
		raise NotImplementedError

	def m(self, P):
		raise NotImplementedError

	def bound(self, P):
		"""limite de baixo da distância: o quanto o ponto está fora da caixa"""
		if self.lo is None:
			return np.full(len(P), -1e9)
		q = np.maximum(self.lo - P, 0.0) + np.maximum(P - self.hi, 0.0)
		return _len(q)


class Prim(N):
	def __init__(self, f, mat, lo, hi):
		self.f = f
		self.mat = mat
		self.lo = np.asarray(lo, float)
		self.hi = np.asarray(hi, float)

	def d(self, P):
		return self.f(P)

	def m(self, P):
		return np.full(len(P), self.mat, np.int32)


class U(N):
	"""união suave (k) de vários nós; o material é o do mais perto"""
	def __init__(self, *items, k=0.0):
		self.items = [i for i in items if i is not None]
		self.k = k
		los = [i.lo for i in self.items if i.lo is not None]
		if len(los) == len(self.items) and los:
			self.lo = np.min(los, 0) - k
			self.hi = np.max([i.hi for i in self.items], 0) + k

	def d(self, P):
		d = self.items[0].d(P).copy()
		for it in self.items[1:]:
			sel = it.bound(P) < d + self.k + 1e-4
			if sel.any():
				d[sel] = smin(d[sel], it.d(P[sel]), self.k)
		return d

	def m(self, P):
		best = self.items[0].d(P).copy()
		mat = self.items[0].m(P).copy()
		for it in self.items[1:]:
			sel = it.bound(P) < best + 1e-4
			if sel.any():
				di = it.d(P[sel])
				w = di < best[sel]
				idx = np.nonzero(sel)[0][w]
				best[idx] = di[w]
				mat[idx] = it.m(P[idx])
		return mat


class Sub(N):
	"""a menos b (suave k); paint = material das paredes do corte"""
	def __init__(self, a, b, k=0.0, paint=None):
		self.a, self.b, self.k, self.paint = a, b, k, paint
		self.lo, self.hi = a.lo, a.hi

	def d(self, P):
		da = self.a.d(P)
		sel = self.b.bound(P) < -da + self.k + 1e-4
		out = da.copy()
		if sel.any():
			out[sel] = smax(da[sel], -self.b.d(P[sel]), self.k)
		return out

	def m(self, P):
		ma = self.a.m(P)
		if self.paint is None:
			return ma
		da = self.a.d(P)
		db = -self.b.d(P)
		return np.where(db > da - 0.25 * self.k, self.paint, ma).astype(np.int32)


class I(N):
	"""a recortado por b (interseção suave k)"""
	def __init__(self, a, b, k=0.0):
		self.a, self.b, self.k = a, b, k
		self.lo, self.hi = a.lo, a.hi

	def d(self, P):
		return smax(self.a.d(P), self.b.d(P), self.k)

	def m(self, P):
		return self.a.m(P)


class Xf(N):
	"""nó num lugar novo: p_mundo = R @ (s * p_local) + t (R com as colunas = eixos locais)"""
	def __init__(self, node, R=None, t=(0, 0, 0), s=1.0):
		self.node = node
		self.R = np.eye(3) if R is None else np.asarray(R, float)
		self.t = np.asarray(t, float)
		self.s = float(s)
		if node.lo is not None:
			c = np.array([[x, y, z] for x in (node.lo[0], node.hi[0]) for y in (node.lo[1], node.hi[1])
				for z in (node.lo[2], node.hi[2])])
			w = (c * self.s) @ self.R.T + self.t
			self.lo, self.hi = w.min(0), w.max(0)

	def _loc(self, P):
		return ((P - self.t) @ self.R) / self.s

	def d(self, P):
		return self.node.d(self._loc(P)) * self.s

	def m(self, P):
		return self.node.m(self._loc(P))


class Esc(N):
	"""escala diferente em cada eixo local (distância aproximada: vezes a menor escala)"""
	def __init__(self, node, sc):
		self.node = node
		self.sc = np.asarray(sc, float)
		if node.lo is not None:
			a, b = node.lo * self.sc, node.hi * self.sc
			self.lo, self.hi = np.minimum(a, b), np.maximum(a, b)

	def d(self, P):
		return self.node.d(P / self.sc) * float(self.sc.min())

	def m(self, P):
		return self.node.m(P / self.sc)


class Esp(N):
	"""espelho: o lado negativo do eixo vê o positivo"""
	def __init__(self, node, ax=2):
		self.node, self.ax = node, ax
		if node.lo is not None:
			self.lo, self.hi = node.lo.copy(), node.hi.copy()
			m = max(abs(self.lo[ax]), abs(self.hi[ax]))
			self.lo[ax], self.hi[ax] = -m, m

	def _p(self, P):
		Q = P.copy()
		Q[:, self.ax] = np.abs(Q[:, self.ax])
		return Q

	def d(self, P):
		return self.node.d(self._p(P))

	def m(self, P):
		return self.node.m(self._p(P))


class Desl(N):
	"""superfície deslocada por f(P) (cm, positivo = afunda)"""
	def __init__(self, node, f, amp):
		self.node, self.f = node, f
		if node.lo is not None:
			self.lo, self.hi = node.lo - amp, node.hi + amp

	def d(self, P):
		return self.node.d(P) + self.f(P)

	def m(self, P):
		return self.node.m(P)


class Pinta(N):
	"""mesmo campo, material trocado por f(P, mat) -> mat"""
	def __init__(self, node, f):
		self.node, self.f = node, f
		self.lo, self.hi = node.lo, node.hi

	def d(self, P):
		return self.node.d(P)

	def m(self, P):
		return self.f(P, self.node.m(P)).astype(np.int32)


class Afunila(N):
	"""estreita o eixo X embaixo: em y abaixo de y0 a largura cai (1 + k*(y0 - y)) vezes"""
	def __init__(self, node, y0, k):
		self.node, self.y0, self.k = node, y0, k
		self.lo, self.hi = node.lo, node.hi

	def _p(self, P):
		f = 1.0 + self.k * np.maximum(self.y0 - P[:, 1], 0.0)
		Q = P.copy()
		Q[:, 0] *= f
		return Q, f

	def d(self, P):
		Q, f = self._p(P)
		return self.node.d(Q) / f

	def m(self, P):
		return self.node.m(self._p(P)[0])


# ---------------------------------------------------------------- primitivas (cm)
def esfera(c, r, mat=OSSO):
	c = np.asarray(c, float)
	return Prim(lambda P: _len(P - c) - r, mat, c - r, c + r)


def elipsoide(c, r, mat=OSSO, R=None):
	c = np.asarray(c, float)
	r = np.asarray(r, float)
	Rm = np.eye(3) if R is None else np.asarray(R, float)

	def f(P):
		q = (P - c) @ Rm
		k0 = _len(q / r)
		k1 = _len(q / (r * r))
		return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)
	e = float(r.max())
	return Prim(f, mat, c - e, c + e)


def cone(a, b, ra, rb, mat=OSSO):
	"""cone arredondado de a (raio ra) até b (raio rb)"""
	a = np.asarray(a, float)
	b = np.asarray(b, float)
	ba = b - a
	l2 = float(ba @ ba)
	rr = ra - rb
	a2 = l2 - rr * rr
	il2 = 1.0 / l2

	def f(P):
		pa = P - a
		y = pa @ ba
		z = y - l2
		q = pa * l2 - np.outer(y, ba)
		x2 = np.einsum("ij,ij->i", q, q)
		y2 = y * y * l2
		z2 = z * z * l2
		k = np.sign(rr) * rr * rr * x2
		d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0.0)) + y * rr) * il2 - ra
		d1 = np.sqrt(x2 + z2) * il2 - rb
		d2 = np.sqrt(x2 + y2) * il2 - ra
		out = np.where(np.sign(y) * a2 * y2 < k, d2, d3)
		return np.where(np.sign(z) * a2 * z2 > k, d1, out)
	m = max(ra, rb)
	return Prim(f, mat, np.minimum(a, b) - m, np.maximum(a, b) + m)


def caixa(c, meia, mat=OSSO, R=None, r=0.0):
	"""caixa de meias-medidas meia, cantos arredondados r"""
	c = np.asarray(c, float)
	meia = np.asarray(meia, float)
	Rm = np.eye(3) if R is None else np.asarray(R, float)
	b = meia - r

	def f(P):
		q = np.abs((P - c) @ Rm) - b
		return _len(np.maximum(q, 0.0)) + np.minimum(q.max(1), 0.0) - r
	e = np.abs(Rm) @ meia
	return Prim(f, mat, c - e, c + e)


def tubo(pts, raios, mat=OSSO, k=0.0):
	"""varredura: cones arredondados de ponto em ponto (raio de cada ponto)"""
	pts = [np.asarray(p, float) for p in pts]
	segs = [cone(pts[i], pts[i + 1], raios[i], raios[i + 1], mat) for i in range(len(pts) - 1)]
	return U(*segs, k=k) if len(segs) > 1 else segs[0]


def bez(p0, p1, p2, n):
	p0, p1, p2 = (np.asarray(p, float) for p in (p0, p1, p2))
	return [p0 * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + p2 * t * t for t in np.linspace(0.0, 1.0, n)]


def bez3(p0, p1, p2, p3, n):
	p0, p1, p2, p3 = (np.asarray(p, float) for p in (p0, p1, p2, p3))
	return [p0 * (1 - t) ** 3 + p1 * 3 * t * (1 - t) ** 2 + p2 * 3 * t * t * (1 - t) + p3 * t ** 3 for t in np.linspace(0.0, 1.0, n)]


def semiespaco(c, n, mat=OSSO):
	"""tudo atrás do plano (n aponta para fora)"""
	c = np.asarray(c, float)
	n = np.asarray(n, float)
	n = n / np.linalg.norm(n)
	return Prim(lambda P: (P - c) @ n, mat, np.full(3, -1e3), np.full(3, 1e3))


def poli2(pts):
	"""distância com sinal até o polígono 2D (lista de (u, v)); devolve f(u, v)"""
	V = np.asarray(pts, float)

	def f(u, v):
		p = np.stack([u, v], 1)
		d = ((p - V[0]) ** 2).sum(1)
		s = np.ones(len(p))
		n = len(V)
		j = n - 1
		for i in range(n):
			e = V[j] - V[i]
			w = p - V[i]
			t = np.clip((w @ e) / float(e @ e), 0.0, 1.0)
			b = w - np.outer(t, e)
			d = np.minimum(d, (b * b).sum(1))
			c1 = p[:, 1] >= V[i, 1]
			c2 = p[:, 1] < V[j, 1]
			c3 = e[0] * w[:, 1] > e[1] * w[:, 0]
			flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
			s = np.where(flip, -s, s)
			j = i
		return s * np.sqrt(d)
	return f


def perfil(pts, eixos=(2, 1), meia=1.0, mat=OSSO, centro=0.0, r=0.0):
	"""polígono 2D nos eixos (u, v) extrudado no terceiro eixo (de centro-meia a centro+meia), quinas arredondadas r"""
	f2 = poli2(pts)
	u, v = eixos
	w = 3 - u - v
	V = np.asarray(pts, float)

	def f(P):
		d2 = f2(P[:, u], P[:, v]) + r
		dz = np.abs(P[:, w] - centro) - meia + r
		q = np.stack([np.maximum(d2, 0.0), np.maximum(dz, 0.0)], 1)
		return np.minimum(np.maximum(d2, dz), 0.0) + np.sqrt((q * q).sum(1)) - r
	lo = np.zeros(3)
	hi = np.zeros(3)
	lo[u], hi[u] = V[:, 0].min(), V[:, 0].max()
	lo[v], hi[v] = V[:, 1].min(), V[:, 1].max()
	lo[w], hi[w] = centro - meia, centro + meia
	return Prim(f, mat, lo, hi)


def parede(pts, meia, eixos=(0, 2), mat=OSSO, lim=None):
	"""parede curva: distância (nos eixos dados) até a linha pts menos meia grossura; o outro eixo é infinito (lim =
	(min, max) da caixa nesse eixo)"""
	V = np.asarray(pts, float)
	u, v = eixos
	w = 3 - u - v

	def f(P):
		p = P[:, [u, v]]
		d = np.full(len(P), 1e9)
		for i in range(len(V) - 1):
			a = V[i]
			e = V[i + 1] - a
			t = np.clip(((p - a) @ e) / float(e @ e), 0.0, 1.0)
			q = p - a - np.outer(t, e)
			d = np.minimum(d, (q * q).sum(1))
		return np.sqrt(d) - meia
	lo = np.zeros(3)
	hi = np.zeros(3)
	lo[u], hi[u] = V[:, 0].min() - meia, V[:, 0].max() + meia
	lo[v], hi[v] = V[:, 1].min() - meia, V[:, 1].max() + meia
	lo[w], hi[w] = (-1e3, 1e3) if lim is None else lim
	return Prim(f, mat, lo, hi)


# ================================================================ malha: surface nets
def grade(node, lo, hi, h, bloco=400000):
	lo = np.asarray(lo, float)
	hi = np.asarray(hi, float)
	n = np.ceil((hi - lo) / h).astype(int) + 1
	xs = lo[0] + np.arange(n[0]) * h
	ys = lo[1] + np.arange(n[1]) * h
	zs = lo[2] + np.arange(n[2]) * h
	F = np.empty(n, np.float32)
	fatia = max(1, bloco // int(n[1] * n[2]))
	for i0 in range(0, n[0], fatia):
		X, Y, Z = np.meshgrid(xs[i0:i0 + fatia], ys, zs, indexing="ij")
		P = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
		F[i0:i0 + fatia] = node.d(P).reshape(X.shape)
	return F


_CANTOS = np.array([(0, 0, 0), (1, 0, 0), (0, 1, 0), (1, 1, 0), (0, 0, 1), (1, 0, 1), (0, 1, 1), (1, 1, 1)], float)
_ARESTAS = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)]


def surface_nets(F, lo, h):
	"""vértices (V,3) e triângulos (T,3) com a frente para fora (sentido anti-horário visto de fora)"""
	s = F < 0.0
	nx, ny, nz = F.shape
	cnt = np.zeros((nx - 1, ny - 1, nz - 1), np.int8)
	for (a, b, c) in _CANTOS.astype(int):
		cnt += s[a:nx - 1 + a, b:ny - 1 + b, c:nz - 1 + c]
	ativo = (cnt > 0) & (cnt < 8)
	ai = np.argwhere(ativo)
	vid = np.full(ativo.shape, -1, np.int64)
	vid[tuple(ai.T)] = np.arange(len(ai))
	i, j, k = ai[:, 0], ai[:, 1], ai[:, 2]
	Fc = np.stack([F[i + a, j + b, k + c] for (a, b, c) in _CANTOS.astype(int)], 1).astype(np.float64)
	acc = np.zeros((len(ai), 3))
	num = np.zeros(len(ai))
	for (e0, e1) in _ARESTAS:
		f0 = Fc[:, e0]
		f1 = Fc[:, e1]
		cr = (f0 < 0) != (f1 < 0)
		t = np.where(cr, f0 / np.where(cr, f0 - f1, 1.0), 0.0)
		p = _CANTOS[e0][None] + t[:, None] * (_CANTOS[e1] - _CANTOS[e0])[None]
		acc[cr] += p[cr]
		num[cr] += 1
	V = np.asarray(lo, float) + (ai + acc / num[:, None]) * h
	quads = []
	# arestas em x: células (i, j-1..j, k-1..k)
	ex = s[:-1, :, :] != s[1:, :, :]
	ex[:, 0, :] = False
	ex[:, -1, :] = False
	ex[:, :, 0] = False
	ex[:, :, -1] = False
	a, b, c = np.nonzero(ex)
	q = np.stack([vid[a, b - 1, c - 1], vid[a, b, c - 1], vid[a, b, c], vid[a, b - 1, c]], 1)
	quads.append(np.where(s[a, b, c][:, None], q, q[:, ::-1]))
	# arestas em y: células (i-1..i, j, k-1..k)
	ey = s[:, :-1, :] != s[:, 1:, :]
	ey[0, :, :] = False
	ey[-1, :, :] = False
	ey[:, :, 0] = False
	ey[:, :, -1] = False
	a, b, c = np.nonzero(ey)
	q = np.stack([vid[a - 1, b, c - 1], vid[a - 1, b, c], vid[a, b, c], vid[a, b, c - 1]], 1)
	quads.append(np.where(s[a, b, c][:, None], q, q[:, ::-1]))
	# arestas em z: células (i-1..i, j-1..j, k)
	ez = s[:, :, :-1] != s[:, :, 1:]
	ez[0, :, :] = False
	ez[-1, :, :] = False
	ez[:, 0, :] = False
	ez[:, -1, :] = False
	a, b, c = np.nonzero(ez)
	q = np.stack([vid[a - 1, b - 1, c], vid[a, b - 1, c], vid[a, b, c], vid[a - 1, b, c]], 1)
	quads.append(np.where(s[a, b, c][:, None], q, q[:, ::-1]))
	Q = np.concatenate(quads, 0)
	Q = Q[(Q >= 0).all(1)]
	# quadrado em dois triângulos pela diagonal mais curta
	d02 = ((V[Q[:, 0]] - V[Q[:, 2]]) ** 2).sum(1)
	d13 = ((V[Q[:, 1]] - V[Q[:, 3]]) ** 2).sum(1)
	A = np.where((d02 <= d13)[:, None], Q[:, [0, 1, 2]], Q[:, [0, 1, 3]])
	B = np.where((d02 <= d13)[:, None], Q[:, [0, 2, 3]], Q[:, [1, 2, 3]])
	return V, np.concatenate([A, B], 0)


def gradiente(node, P, e):
	g = np.zeros_like(P)
	for ax in range(3):
		o = np.zeros(3)
		o[ax] = e
		g[:, ax] = node.d(P + o) - node.d(P - o)
	return g / (2.0 * e)


def malha(node, lo, hi, h, nome="", campo=None):
	"""campo -> malha densa com normal, material, convexidade e oclusão própria por vértice; campo = outro campo para
	a convexidade e a oclusão (a peça junto com as vizinhas, para as frestas entre elas escurecerem)"""
	t0 = time.time()
	F = grade(node, lo, hi, h)
	V, T = surface_nets(F, lo, h)
	if len(V) == 0:
		raise SystemExit("peça vazia: " + nome)
	# para cima da superfície (duas passadas de Newton, sem andar mais que meia célula)
	for _ in range(2):
		d = node.d(V)
		g = gradiente(node, V, h * 0.5)
		gl = np.maximum((g * g).sum(1), 1e-12)
		mv = -(d / gl)[:, None] * g
		ml = np.sqrt((mv * mv).sum(1))
		mv *= np.minimum(1.0, (0.5 * h) / np.maximum(ml, 1e-12))[:, None]
		V = V + mv
	g = gradiente(node, V, h * 0.5)
	Nn = g / np.maximum(np.sqrt((g * g).sum(1)), 1e-12)[:, None]
	mat = node.m(V)
	cp = node if campo is None else campo
	# convexidade (laplaciano do campo numa escala de ~1 mm): + quina, - vinco
	e = 0.1
	lap = -6.0 * cp.d(V)
	for ax in range(3):
		o = np.zeros(3)
		o[ax] = e
		lap += cp.d(V + o) + cp.d(V - o)
	lap /= e * e
	conv = np.clip(lap * 0.12, -1.0, 1.0)
	# oclusão própria (amostras ao longo da normal, até 0,6 cm)
	occ = np.zeros(len(V))
	sc = 1.0
	for i in range(5):
		hh = 0.03 + 0.6 * (i + 1) / 5.0
		occ += (hh - np.minimum(cp.d(V + Nn * hh), hh)) * sc
		sc *= 0.6
	ao = np.clip(1.0 - occ * 0.9, 0.05, 1.0)
	# triângulos degenerados fora
	a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
	ar = np.sqrt((np.cross(b - a, c - a) ** 2).sum(1))
	T = T[ar > 1e-10]
	print("  %-16s %7d vértices %7d triângulos  (%.1f s, grade %s)" % (nome, len(V), len(T), time.time() - t0, "x".join(map(str, F.shape))))
	return {"V": V, "N": Nn, "mat": mat, "conv": conv, "ao": ao, "T": T}


def espelhar(m):
	"""cópia do outro lado (s -> -s) com os triângulos virados"""
	V = m["V"].copy()
	V[:, 2] *= -1.0
	Nn = m["N"].copy()
	Nn[:, 2] *= -1.0
	return {"V": V, "N": Nn, "mat": m["mat"], "conv": m["conv"], "ao": m["ao"], "T": m["T"][:, ::-1].copy()}


def juntar(*ms):
	out = {"V": [], "N": [], "mat": [], "conv": [], "ao": [], "T": []}
	b = 0
	for m in ms:
		for k in ("V", "N", "mat", "conv", "ao"):
			out[k].append(m[k])
		out["T"].append(m["T"] + b)
		b += len(m["V"])
	return {k: np.concatenate(v, 0) for k, v in out.items()}


def gravar(path, pecas):
	"""OSS2, n; por peça: nome, alvo de triângulos, nv, nt, V (f32 x3), N (f32 x3), A (f32 x4: material, convexidade,
	oclusão, 0), T (i32 x3)"""
	with open(path, "wb") as f:
		f.write(b"OSS2")
		f.write(struct.pack("<I", len(pecas)))
		for nome, alvo, m in pecas:
			nb = nome.encode("utf-8")
			f.write(struct.pack("<I", len(nb)))
			f.write(nb)
			f.write(struct.pack("<III", int(alvo), len(m["V"]), len(m["T"])))
			f.write(m["V"].astype("<f4").tobytes())
			f.write(m["N"].astype("<f4").tobytes())
			A = np.stack([m["mat"].astype(float), m["conv"], m["ao"], np.zeros(len(m["V"]))], 1)
			f.write(A.astype("<f4").tobytes())
			f.write(m["T"].astype("<i4").tobytes())


# ================================================================ a caveira
def caveira(chifres=False, queixo=True, brasas=True, rachas=False):
	"""caveira de desenho próprio em unidades da altura (do queixo -0,54 ao alto da cabeça +0,52): X para a direita
	dela, Y para cima, Z para a frente (para onde olha). Órbitas quadradas de cantos redondos e um pouco bravas (o
	canto de dentro mais baixo) debaixo de uma sobrancelha óssea grossa, nariz em pera virada, maçãs e arcos que
	correm para a orelha, têmporas fundas, dentes separados (caninos mais compridos), mandíbula maciça com o queixo para
	a frente; brasa no fundo de cada olho e rachaduras acesas na testa"""
	cranio = elipsoide((0.0, 0.15, -0.1), (0.355, 0.375, 0.45))
	testa = elipsoide((0.0, 0.14, 0.08), (0.31, 0.3, 0.3))
	cab = U(cranio, testa, k=0.1)
	# frente das órbitas e maxila (estreita embaixo, onde nascem os dentes)
	cab = U(cab, caixa((0.0, -0.05, 0.22), (0.27, 0.12, 0.12), r=0.08), k=0.08)
	cab = U(cab, caixa((0.0, -0.245, 0.215), (0.175, 0.1, 0.125), r=0.07), k=0.08)
	cab = U(cab, elipsoide((0.235, -0.15, 0.2), (0.085, 0.07, 0.1)), elipsoide((-0.235, -0.15, 0.2), (0.085, 0.07, 0.1)), k=0.05)
	# arcos (da maçã para a orelha), soltos por baixo
	cab = U(cab, cone((0.262, -0.15, 0.13), (0.3, -0.13, -0.03), 0.034, 0.03), cone((-0.262, -0.15, 0.13), (-0.3, -0.13, -0.03), 0.034, 0.03), k=0.06)
	# têmporas fundas
	cab = Sub(cab, U(elipsoide((0.415, 0.0, -0.03), (0.08, 0.15, 0.19)), elipsoide((-0.415, 0.0, -0.03), (0.08, 0.15, 0.19))), k=0.07)
	# sobrancelha óssea em "V" (bravo): mais baixa no meio
	cab = U(cab, cone((0.0, 0.022, 0.37), (0.27, 0.08, 0.275), 0.046, 0.04), cone((0.0, 0.022, 0.37), (-0.27, 0.08, 0.275), 0.046, 0.04), k=0.045)
	# órbitas: caixas de cantos redondos inclinadas (canto de dentro mais baixo) e o funil para o fundo
	olhos = U(caixa((0.137, -0.045, 0.36), (0.098, 0.082, 0.2), R=rot((0, 0, 1), 0.24), r=0.065),
		caixa((-0.137, -0.045, 0.36), (0.098, 0.082, 0.2), R=rot((0, 0, 1), -0.24), r=0.065),
		elipsoide((0.13, -0.05, 0.17), (0.075, 0.065, 0.16)), elipsoide((-0.13, -0.05, 0.17), (0.075, 0.065, 0.16)), k=0.03)
	cab = Sub(cab, olhos, k=0.028, paint=CAVO)
	# nariz: dois gomos inclinados que se juntam em cima (pera virada)
	nariz = U(elipsoide((0.027, -0.205, 0.42), (0.034, 0.068, 0.13), R=rot((0, 0, 1), -0.3)),
		elipsoide((-0.027, -0.205, 0.42), (0.034, 0.068, 0.13), R=rot((0, 0, 1), 0.3)), k=0.012)
	cab = Sub(cab, nariz, k=0.018, paint=CAVO)
	partes = [cab]
	# dentes de cima: dez no arco da arcada, caninos mais compridos e pontudos
	for i in range(10):
		x = -0.162 + i * 0.036
		z = 0.335 - 1.6 * x * x
		canino = i in (2, 7)
		alto = 0.05 if canino else (0.042 if 3 <= i <= 6 else 0.036)
		R = rot((0, 1, 0), math.atan2(-3.2 * x, 1.0) * 0.85)
		yc = -0.348 - (0.008 if canino else 0.0)
		partes.append(caixa((x, yc, z), (0.0155, alto, 0.03), mat=DENTE, R=R, r=0.013 if not canino else 0.015))
	if queixo:
		# mandíbula: o perfil de lado (corpo alto debaixo dos dentes, ângulo, ramo subindo até a orelha) cortado pela
		# ferradura vista de cima (casca de 0,1 de grossura seguindo o arco dos dentes)
		lado = perfil([(0.33, -0.395), (0.345, -0.47), (0.32, -0.535), (0.25, -0.565), (0.08, -0.548), (-0.06, -0.52),
			(-0.115, -0.48), (-0.13, -0.41), (-0.125, -0.22), (-0.09, -0.16), (0.0, -0.17), (0.05, -0.3), (0.08, -0.39),
			(0.2, -0.395)], eixos=(2, 1), meia=0.6, r=0.02)
		arco = [(-0.232, -0.43, -0.17)]
		for t in np.linspace(-0.5 * math.pi, 0.5 * math.pi, 13):
			arco.append((0.226 * math.sin(t), -0.43, -0.07 + 0.37 * math.cos(t)))
		arco.append((0.232, -0.43, -0.17))
		ferr = parede([(q[0], q[2]) for q in arco], 0.042, lim=(-0.62, -0.1))
		mand = Afunila(I(lado, ferr, k=0.015), -0.42, 0.9)
		mand = U(mand, elipsoide((0.0, -0.51, 0.3), (0.085, 0.045, 0.045)), k=0.03)
		partes.append(mand)
		for i in range(10):
			x = -0.15 + i * 0.0333
			z = 0.3 - 1.7 * x * x
			canino = i in (2, 7)
			R = rot((0, 1, 0), math.atan2(-3.4 * x, 1.0) * 0.85)
			partes.append(caixa((x, -0.416 + (0.006 if canino else 0.0), z), (0.0145, 0.04 if canino else 0.033, 0.028), mat=DENTE, R=R, r=0.012))
	sk = U(*partes, k=0.006)
	if rachas:
		# rachaduras: sulcos com brasa no fundo, da coroa para a testa
		r1 = [(0.03, 0.535, -0.12), (0.07, 0.5, 0.0), (0.05, 0.44, 0.12), (0.1, 0.36, 0.22), (0.07, 0.26, 0.3), (0.12, 0.17, 0.35), (0.1, 0.11, 0.37)]
		r2 = [(0.05, 0.44, 0.12), (0.15, 0.41, 0.1), (0.22, 0.38, 0.06), (0.3, 0.3, 0.05)]
		r3 = [(0.1, 0.36, 0.22), (0.17, 0.3, 0.26), (0.2, 0.22, 0.27)]
		r4 = [(-0.08, 0.52, -0.1), (-0.15, 0.45, 0.02), (-0.13, 0.36, 0.17), (-0.19, 0.28, 0.24)]
		sulcos = U(tubo(r1, [0.011, 0.013, 0.014, 0.013, 0.012, 0.01, 0.006], mat=BRASA),
			tubo(r2, [0.011, 0.01, 0.009, 0.005], mat=BRASA), tubo(r3, [0.01, 0.009, 0.005], mat=BRASA),
			tubo(r4, [0.01, 0.012, 0.011, 0.005], mat=BRASA))
		sk = Sub(sk, sulcos, k=0.008, paint=BRASA)
	if brasas:
		sk = U(sk, esfera((0.13, -0.05, 0.19), 0.05, BRASA), esfera((-0.13, -0.05, 0.19), 0.05, BRASA), k=0.0)
	if chifres:
		for sd in (1.0, -1.0):
			pts = bez3((0.25 * sd, 0.3, 0.05), (0.48 * sd, 0.42, 0.0), (0.56 * sd, 0.68, 0.02), (0.46 * sd, 0.9, 0.12), 10)
			sk = U(sk, tubo(pts, list(np.linspace(0.075, 0.006, 10)), mat=CHIFRE), k=0.04)
	return sk


# ================================================================ a SCAR (tools/build_scar.gd), cm do desenho
# seções (s, y) da caixa de cima: culatra, guarda-mão e nariz
U_REC = [(-1.95, -1.7), (1.95, -1.7), (2.05, -1.55), (2.05, 1.4), (1.75, 2.2), (1.15, 2.55), (-1.15, 2.55), (-1.75, 2.2), (-2.05, 1.4), (-2.05, -1.55)]
U_HG = [(-1.3, -2.75), (1.3, -2.75), (2.0, -2.05), (2.0, 1.4), (1.75, 2.2), (1.15, 2.55), (-1.15, 2.55), (-1.75, 2.2), (-2.0, 1.4), (-2.0, -2.05)]
U_NOSE = [(-1.05, -1.8), (1.05, -1.8), (1.8, -1.25), (1.9, 1.35), (1.68, 2.15), (1.12, 2.55), (-1.12, 2.55), (-1.68, 2.15), (-1.9, 1.35), (-1.8, -1.25)]
# coronha: contorno (x, y) e as duas janelas
STK_OUT = [(-1.4, 2.05), (-23.4, 2.05), (-23.4, -9.6), (-23.0, -10.15), (-22.2, -10.3), (-21.2, -9.9), (-19.01, -8.77), (-16.74, -7.73),
	(-14.38, -6.78), (-11.95, -5.92), (-9.43, -5.16), (-6.84, -4.48), (-4.16, -3.9), (-1.4, -3.4)]


def _poli_d(p, V):
	"""distância com sinal de p (n, 2) até o polígono V ((k, 2), ou (n, k, 2): um polígono por ponto)"""
	V = np.asarray(V, float)
	if V.ndim == 2:
		V = np.broadcast_to(V[None], (len(p),) + V.shape)
	k = V.shape[1]
	d = ((p - V[:, 0]) ** 2).sum(1)
	s = np.ones(len(p))
	j = k - 1
	for i in range(k):
		e = V[:, j] - V[:, i]
		w = p - V[:, i]
		t = np.clip((w * e).sum(1) / np.maximum((e * e).sum(1), 1e-12), 0.0, 1.0)
		b = w - e * t[:, None]
		d = np.minimum(d, (b * b).sum(1))
		c1 = p[:, 1] >= V[:, i, 1]
		c2 = p[:, 1] < V[:, j, 1]
		c3 = e[:, 0] * w[:, 1] > e[:, 1] * w[:, 0]
		flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
		s = np.where(flip, -s, s)
		j = i
	return s * np.sqrt(d)


def sec_caixa(x):
	"""seção (s, y) da caixa de cima em cada x: (n, 10, 2)"""
	A = np.array(U_REC)
	B = np.array(U_HG)
	C = np.array(U_NOSE)
	t1 = np.clip((x - 19.0) / 2.2, 0.0, 1.0)[:, None, None]
	t2 = np.clip((x - 43.6) / 2.15, 0.0, 1.0)[:, None, None]
	S = A[None] * (1.0 - t1) + B[None] * t1
	return S * (1.0 - t2) + C[None] * t2


def d_caixa(P):
	"""distância (aproximada) até a caixa de cima da SCAR (sem rebaixos nem respiros)"""
	x = P[:, 0]
	d2 = _poli_d(P[:, [2, 1]], sec_caixa(x))
	dx = np.maximum(-x, x - 45.9)
	q = np.stack([np.maximum(d2, 0.0), np.maximum(dx, 0.0)], 1)
	return np.minimum(np.maximum(d2, dx), 0.0) + np.sqrt((q * q).sum(1))


def costela(pts, w, t, c, lo_s=1.0, mat=OSSO):
	"""osso chato deitado em cima da caixa da SCAR, no lado +s: linha pts (x, y) com meia largura w (ao longo da
	superfície), meia grossura t e centro a c da superfície, por ponto (vão mudando ao longo da linha)"""
	V = np.asarray(pts, float)
	W = np.asarray(w, float)
	T = np.asarray(t, float)
	Cc = np.asarray(c, float)

	def f(P):
		dh = d_caixa(P)
		p = P[:, :2]
		out = np.full(len(P), 1e9)
		for i in range(len(V) - 1):
			a = V[i]
			e = V[i + 1] - a
			tt = np.clip(((p - a) @ e) / float(e @ e), 0.0, 1.0)
			q = p - a - np.outer(tt, e)
			dl = np.sqrt((q * q).sum(1))
			wi = W[i] + (W[i + 1] - W[i]) * tt
			ti = T[i] + (T[i + 1] - T[i]) * tt
			ci = Cc[i] + (Cc[i + 1] - Cc[i]) * tt
			e1 = np.sqrt((dl / wi) ** 2 + ((dh - ci) / ti) ** 2) - 1.0
			out = np.minimum(out, e1 * np.minimum(wi, ti))
		return np.maximum(out, lo_s - P[:, 2])
	m = float(W.max())
	lo = np.array([V[:, 0].min() - m, V[:, 1].min() - m, lo_s - 0.05])
	hi = np.array([V[:, 0].max() + m, V[:, 1].max() + m, 2.15 + float((Cc + T).max())])
	return Prim(f, mat, lo, hi)


def vertebra(hl=0.6, hy=0.7, hs=1.0, espinho=1.0, transv=0.5, mat=OSSO, lamina=1.0):
	"""vértebra de desenho próprio, eixo da coluna em X (para a frente = +X), espinho para baixo e para trás (-Y, -X),
	lados em Z: corpo com cintura (as duas bordas mais largas), espinho, processos dos lados e duas articulações em cima;
	lamina < 1 achata o espinho dos lados (vira lâmina, mais larga na base)"""
	r = min(hy, hs) * 0.55
	corpo = caixa((0, 0, 0), (hl * 0.92, hy * 0.9, hs * 0.9), r=r)
	borda = U(caixa((hl * 0.72, 0, 0), (hl * 0.26, hy, hs), r=min(hl * 0.25, r)), caixa((-hl * 0.72, 0, 0), (hl * 0.26, hy, hs), r=min(hl * 0.25, r)))
	b = U(corpo, borda, k=0.12)
	partes = [b]
	if espinho > 0:
		pts = bez((hl * 0.2, -hy * 0.6, 0), (-hl * 0.1, -hy - espinho * 0.45, 0), (-hl * 0.9 - espinho * 0.25, -hy - espinho, 0), 6)
		if lamina < 1.0:
			esp = tubo(pts, list(np.linspace(min(hl * 0.8, 0.55), 0.06, 6)))
			partes.append(Esc(esp, (1.0, 1.0, lamina)))
		else:
			partes.append(tubo(pts, list(np.linspace(min(hl * 0.55, 0.36), 0.05, 6))))
	if transv > 0:
		for sd in (1.0, -1.0):
			pts = bez((0, -hy * 0.15, hs * 0.7 * sd), (-hl * 0.1, -hy * 0.3, (hs + transv * 0.6) * sd), (-hl * 0.45, -hy * 0.55, (hs + transv) * sd), 5)
			partes.append(tubo(pts, list(np.linspace(min(hl * 0.42, 0.26), 0.05, 5))))
	return U(*partes, k=0.08)


def osso_longo(a, b, r=0.28, cab=0.36, mat=OSSO):
	"""osso comprido (tipo fêmur) de a até b: haste um pouco mais fina no meio e as duas pontas com dois nós"""
	a = np.asarray(a, float)
	b = np.asarray(b, float)
	d = (b - a) / np.linalg.norm(b - a)
	up = np.array([0.0, 0.0, 1.0]) if abs(d[2]) < 0.9 else np.array([0.0, 1.0, 0.0])
	n = np.cross(d, up)
	n = n / np.linalg.norm(n)
	m = (a + b) * 0.5
	haste = tubo([a + d * cab * 0.6, m, b - d * cab * 0.6], [r, r * 0.82, r], k=0.0)
	nos = []
	for p, sg in ((a, 1.0), (b, -1.0)):
		for o in (1.0, -1.0):
			nos.append(esfera(p + n * cab * 0.55 * o + d * cab * 0.15 * sg, cab * 0.72))
	return U(haste, *nos, k=0.22)


# ================================================================ texturas (repetem nas bordas)
def _ruido(n, oitavas, rng, base=4):
	"""ruído suave que repete (soma de oitavas de ruído de valor interpolado), 0..1"""
	acc = np.zeros((n, n))
	amp = 1.0
	tot = 0.0
	for o in range(oitavas):
		g = base * 2 ** o
		v = rng.random((g, g))
		x = np.arange(n) * g / n
		i0 = np.floor(x).astype(int)
		f = x - i0
		f = f * f * (3 - 2 * f)
		i1 = (i0 + 1) % g
		a = v[i0][:, i0] * (1 - f)[None, :] + v[i0][:, i1] * f[None, :]
		b = v[i1][:, i0] * (1 - f)[None, :] + v[i1][:, i1] * f[None, :]
		acc += (a * (1 - f)[:, None] + b * f[:, None]) * amp
		tot += amp
		amp *= 0.5
	return acc / tot


def _voronoi_bordas(n, pts, warp=None):
	"""distância até a borda entre células (F2 - F1) com as células repetindo; pts em 0..1; warp = deslocamento (2, n, n)"""
	yy, xx = np.mgrid[0:n, 0:n] / float(n)
	if warp is not None:
		xx = xx + warp[0]
		yy = yy + warp[1]
	f1 = np.full((n, n), 9.0)
	f2 = np.full((n, n), 9.0)
	for (px, py) in pts:
		dx = np.abs(((xx - px) + 0.5) % 1.0 - 0.5)
		dy = np.abs(((yy - py) + 0.5) % 1.0 - 0.5)
		d = np.sqrt(dx * dx + dy * dy)
		m = d < f1
		f2 = np.where(m, f1, np.minimum(f2, d))
		f1 = np.where(m, d, f1)
	return f2 - f1


def textura_osso(n=512, seed=4417):
	"""R poros (claro = alto), G trincas finas, B veios grossos (as rachaduras acesas), A manchas"""
	rng = np.random.default_rng(seed)
	# poros: ruído fino + covinhas escuras espalhadas
	por = _ruido(n, 4, rng, base=16) * 0.55 + _ruido(n, 3, rng, base=64) * 0.45
	cov = np.zeros((n, n))
	yy, xx = np.mgrid[0:n, 0:n]
	for _ in range(900):
		cx, cy = rng.random(2) * n
		r = rng.uniform(0.8, 2.2)
		dx = np.abs(((xx - cx) + n / 2) % n - n / 2)
		dy = np.abs(((yy - cy) + n / 2) % n - n / 2)
		sel = (dx < 4) & (dy < 4)
		d = np.sqrt(dx[sel] ** 2 + dy[sel] ** 2)
		cov[sel] = np.maximum(cov[sel], np.clip(1.0 - d / r, 0.0, 1.0))
	R = np.clip(por * 1.1 - cov * 0.55 + 0.05, 0.0, 1.0)
	# trincas finas: bordas de células pequenas entortadas, só em parte
	warp = np.stack([_ruido(n, 3, rng, base=4) - 0.5, _ruido(n, 3, rng, base=4) - 0.5]) * 0.09
	e = _voronoi_bordas(n, rng.random((70, 2)), warp)
	linha = np.clip(1.0 - e / 0.006, 0.0, 1.0) ** 1.5
	quebra = np.clip((_ruido(n, 3, rng, base=6) - 0.45) * 4.0, 0.0, 1.0)
	G = linha * quebra
	# veios: células grandes, linha mais grossa que afina, em boa parte da textura
	warp2 = np.stack([_ruido(n, 4, rng, base=3) - 0.5, _ruido(n, 4, rng, base=3) - 0.5]) * 0.14
	e2 = _voronoi_bordas(n, rng.random((13, 2)), warp2)
	larg = 0.004 + 0.007 * _ruido(n, 2, rng, base=5)
	veio = np.clip(1.0 - e2 / larg, 0.0, 1.0)
	halo = np.clip(1.0 - e2 / (larg * 3.5), 0.0, 1.0) ** 2 * 0.45
	q2 = np.clip((_ruido(n, 3, rng, base=4) - 0.35) * 3.0, 0.0, 1.0)
	B = np.maximum(veio, halo) * q2
	# manchas: ruído grosso
	A = np.clip((_ruido(n, 5, rng, base=3) - 0.5) * 1.8 + 0.5, 0.0, 1.0)
	img = np.stack([R, G, B, A], 2)
	return (np.clip(img, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)


def gravar_png(path, arr):
	"""PNG sem dependências (zlib), 8 bits RGBA ou RGB"""
	import zlib
	h, w, c = arr.shape
	tipo = {3: 2, 4: 6}[c]
	cru = b"".join(b"\x00" + arr[y].tobytes() for y in range(h))

	def bloco(t, d):
		return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
	with open(path, "wb") as f:
		f.write(b"\x89PNG\r\n\x1a\n")
		f.write(bloco(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, tipo, 0, 0, 0)))
		f.write(bloco(b"IDAT", zlib.compress(cru, 9)))
		f.write(bloco(b"IEND", b""))


# ================================================================ peças
def _m(node, h, nome, pad=0.1, campo=None):
	return malha(node, node.lo - pad, node.hi + pad, h, nome, campo=campo)


def peca_caveira_teste():
	"""caveira sozinha (para ver de perto), 4,4 cm de altura"""
	sk = Xf(caveira(), s=4.4)
	return [("caveira_teste", 6000, malha(sk, sk.lo - 0.1, sk.hi + 0.1, 0.035, "caveira_teste"))]


def peca_caveira_encaixe():
	"""caveira grande dos lados do encaixe do pente (olhando para fora, saindo 1,3 cm do metal) com dois ossos
	cruzados atrás"""
	sk = Xf(caveira(), R=frame((0, 0, 1), (0, 1, 0)), t=(15.25, -4.05, 1.55), s=3.85)
	ossos = U(osso_longo((11.75, -2.5, 2.2), (18.8, -5.92, 2.38), r=0.24, cab=0.34),
		osso_longo((11.75, -5.92, 2.38), (18.8, -2.5, 2.2), r=0.24, cab=0.34), k=0.0)
	node = I(U(sk, ossos, k=0.05), semiespaco((0, 0, 1.72), (0, 0, -1)))
	lo = np.minimum(sk.lo, ossos.lo)
	hi = np.maximum(sk.hi, ossos.hi)
	lo[2] = 1.62
	m = malha(node, lo - 0.08, hi + 0.08, 0.035, "caveira_encaixe")
	return [("caveira_encaixe", 6200, juntar(m, espelhar(m)))]


COSTELAS = [34.2, 36.3, 38.4, 40.5, 42.6]
# quanto cada ponta desce para trás (as do meio um pouco mais) antes de entrar no esterno
COSTELAS_RECUO = [1.05, 1.25, 1.35, 1.25, 1.05]
Y_ESTERNO = -1.74


def peca_costelas():
	"""caixa de costelas no guarda-mão: cada costela nasce na beira do trilho (cabeça redonda), desce curvando para trás
	por cima dos respiros acesos, larga no meio e mais fina na ponta, e entra no esterno, um osso chato deitado na faixa
	de baixo do lado do guarda-mão, em gomos (onde fica a mão de apoio não tem nada)"""
	ms = []
	for i, x0 in enumerate(COSTELAS):
		xb = x0 - COSTELAS_RECUO[i]
		pts = [(q[0], q[1]) for q in bez3((x0, 2.62, 0), (x0 + 0.12, 1.5, 0), (x0 - 0.2, -0.1, 0), (xb, Y_ESTERNO + 0.05, 0), 8)]
		w = [0.2, 0.26, 0.31, 0.33, 0.31, 0.27, 0.22, 0.19]
		t = [0.16, 0.16, 0.15, 0.14, 0.13, 0.12, 0.11, 0.1]
		c = [0.13, 0.13, 0.12, 0.11, 0.1, 0.09, 0.08, 0.08]
		rib = costela(pts, w, t, c, lo_s=1.05, mat=OSSO_V)
		node = U(rib, esfera((x0 + 0.02, 2.6, 1.42), 0.24), k=0.14)
		ms.append(_m(node, 0.035, "costela%d" % i))
	# esterno: osso chato com as pontas arredondadas, em gomos (sulcos escuros entre eles)
	x0e = COSTELAS[0] - COSTELAS_RECUO[0] - 0.55
	x1e = COSTELAS[-1] - COSTELAS_RECUO[-1] + 0.75
	est = costela([(x0e, Y_ESTERNO), (x1e, Y_ESTERNO)], [0.24, 0.24], [0.12, 0.12], [0.1, 0.1], lo_s=1.05, mat=OSSO)
	gomos = []
	for i in range(len(COSTELAS) - 1):
		xm = (COSTELAS[i] - COSTELAS_RECUO[i] + COSTELAS[i + 1] - COSTELAS_RECUO[i + 1]) * 0.5
		gomos.append(elipsoide((xm, Y_ESTERNO, 2.22), (0.05, 0.35, 0.09), mat=CAVO))
	est = Sub(est, U(*gomos, k=0.0), k=0.03, paint=CAVO)
	ms.append(_m(est, 0.03, "esterno"))
	m = juntar(*ms)
	return [("costelas", 2400, juntar(m, espelhar(m)))]


def anel_nariz(xc, off, r0, r1):
	"""lábio de osso em volta da ponta do nariz (x = xc), off para fora do contorno; raio r0 em cima/embaixo e r1 nos
	lados"""
	C = np.array(U_NOSE, float)

	def f(P):
		dp = _poli_d(P[:, [2, 1]], C) - off
		r = r0 + (r1 - r0) * np.clip(np.abs(P[:, 2]) / 1.9, 0.0, 1.0) ** 2
		return np.sqrt((P[:, 0] - xc) ** 2 + dp ** 2) - r
	e = off + max(r0, r1)
	return Prim(f, OSSO, (xc - e, -1.8 - e, -1.9 - e), (xc + e, 2.55 + e, 1.9 + e))


def peca_mandibula():
	"""coroa de presas na boca do guarda-mão: lábio de osso em volta da ponta e quatro presas de cada lado apontando
	para a frente e fechando em volta do cano (as de cima maiores)"""
	labio = anel_nariz(45.68, 0.1, 0.22, 0.3)
	presas = []
	for sd in (1.0, -1.0):
		for base, meio, ponta, r in [((45.75, 2.6, 1.3), (47.1, 2.62, 1.22), (48.35, 1.62, 0.98), 0.27),
				((45.8, 1.25, 1.98), (46.9, 1.15, 1.95), (47.75, 0.55, 1.55), 0.22),
				((45.8, -0.55, 1.95), (46.8, -0.65, 1.92), (47.55, -0.35, 1.5), 0.2),
				((45.75, -1.9, 1.22), (46.8, -2.0, 1.25), (47.65, -1.3, 1.18), 0.22)]:
			pts = bez((base[0], base[1], base[2] * sd), (meio[0], meio[1], meio[2] * sd), (ponta[0], ponta[1], ponta[2] * sd), 8)
			presas.append(tubo(pts, list(r * (1.0 - np.linspace(0.0, 1.0, 8) ** 1.3) + 0.02), mat=DENTE))
	node = U(labio, *presas, k=0.12)
	return [("mandibula", 2100, _m(node, 0.03, "mandibula"))]


def _no_comprimento(L, a):
	"""posição e direção (unitária) no comprimento a da linha L ((n, 2), em (x, y))"""
	seg = np.sqrt(((L[1:] - L[:-1]) ** 2).sum(1))
	acc = np.concatenate([[0.0], np.cumsum(seg)])
	i = int(np.clip(np.searchsorted(acc, a) - 1, 0, len(seg) - 1))
	t = (a - acc[i]) / seg[i]
	return L[i] + (L[i + 1] - L[i]) * t, (L[i + 1] - L[i]) / seg[i]


def coluna_perfil(L, s0, Ls, Hs, Ps, t=0.36, gap=0.2, a0=0.0, costas=1.0, clava=0.0, giro=0.0, esp_z=0.8, semente=7):
	"""coluna de vértebras de perfil (vertebra_perfil) deitada no plano s = s0, com o meio dos corpos na linha L ((x, y),
	da cabeça para o rabo); Ls/Hs/Ps por vértebra, da cabeça para o rabo; a primeira começa no comprimento a0 da linha.
	Os espinhos ficam à esquerda de quem anda do rabo para a cabeça (costas = -1: do outro lado, por espelho).
	clava/esp_z: ver vertebra_perfil; giro: cada espinho gira um sorteio de -giro a +giro (e o comprimento varia junto,
	para a coluna não ficar mecânica). Devolve (vértebras, discos escuros entre elas)"""
	L = np.asarray(L, float)
	rng = np.random.default_rng(semente)
	if np.isscalar(gap):
		gap = [gap] * len(Ls)
	vs = []
	ds = []
	a = a0 + Ls[0] * 0.5
	prev = None
	for i in range(len(Ls)):
		if i:
			a += (Ls[i - 1] + Ls[i]) * 0.5 + gap[i - 1]
		p, d = _no_comprimento(L, a)
		fw = np.array([-d[0], -d[1], 0.0])                  # para a cabeça
		up = np.array([-fw[1], fw[0], 0.0]) * costas        # costas (espinhos)
		R = np.stack([fw, up, np.array([0.0, 0.0, 1.0])], 1)
		c = np.array([p[0], p[1], s0])
		g = float(rng.uniform(-giro, giro)) if giro else 0.0
		pv = Ps[i] * (float(rng.uniform(0.92, 1.06)) if giro else 1.0)
		vs.append(Xf(vertebra_perfil(L=Ls[i], H=Hs[i], P=pv, t=t, clava=clava, giro=g, esp_z=esp_z), R=R, t=c))
		if prev is not None:
			pc, Rp, Hp = prev
			m = (pc + c) * 0.5
			ds.append(elipsoide((m[0], m[1], s0 + 0.08), (0.17, min(Hp, Hs[i]) * 0.36, 0.12), mat=CAVO, R=R))
		prev = (c, R, Hs[i])
	print("    coluna: %d vértebras até %s" % (len(Ls), np.round(_no_comprimento(L, a + Ls[-1] * 0.5)[0], 2)))
	return vs, ds


def relevo_lado(ossos, discos, s0, nome, h=0.03, dil=0.12, lados="ambos", clip=None, h_cama=0.035, base=None):
	"""relevo no plano s = s0 (lado +s): ossos (lista de nós), discos escuros e a chapa escura em volta (contorno
	alargado dil, de base até 0,045 acima de s0), cada um numa malha com a oclusão e a convexidade do conjunto; clip = nó
	que recorta a chapa (para não passar da parte reta da peça). lados: "ambos" (+s e -s), "esq" (só -s) ou "dir" (só
	+s)"""
	if base is None:
		base = s0 - 0.05
	col = U(*ossos, k=0.0)
	cama = leito(col, s0 + 0.12, dil, base, s0 + 0.045, mat=LEITO)
	if clip is not None:
		cama = I(cama, clip)
	partes = [col, cama]
	if discos:
		dsc = U(*discos, k=0.0)
		partes.insert(1, dsc)
	tudo = U(*partes, k=0.02)
	corte = semiespaco((0, 0, base), (0, 0, -1))
	ms = [_m(I(col, corte), h, nome + "_ossos", campo=tudo)]
	if discos:
		ms.append(_m(I(dsc, corte), 0.03, nome + "_discos", campo=tudo))
	ms.append(_m(I(cama, corte), h_cama, nome + "_chapa", campo=tudo))
	m = juntar(*ms)
	if lados == "esq":
		return espelhar(m)
	if lados == "dir":
		return m
	return juntar(m, espelhar(m))


def _xat(L, y):
	"""x da linha L ((x, y) descendo) na altura y"""
	L = np.asarray(L, float)
	for i in range(len(L) - 1):
		y0, y1 = L[i, 1], L[i + 1, 1]
		if min(y0, y1) <= y <= max(y0, y1):
			t = (y - y0) / (y1 - y0)
			return L[i, 0] + (L[i + 1, 0] - L[i, 0]) * t
	return L[-1, 0] if y < L[-1, 1] else L[0, 0]


# frente e traseira do pente (tools/build_scar.gd mag())
PENTE_FR = [(18.25, -1.9), (18.25, -6.0), (18.4, -9.0), (18.65, -12.0), (19.0, -15.0), (19.3, -16.8)]
PENTE_TR = [(12.15, -1.9), (12.15, -6.0), (12.25, -9.0), (12.45, -12.0), (12.75, -15.0), (12.94, -17.86)]


def _meio_painel(y):
	"""meio do painel pontilhado do lado do pente (rebaixo de mag(): da frente - 0,72 até a traseira + 2,05)"""
	return (_xat(PENTE_FR, y) - 0.72 + _xat(PENTE_TR, y) + 2.05) * 0.5


def peca_pente():
	"""coluna de vértebras de perfil descendo pelos dois lados do pente logo abaixo da caveira do encaixe (continuando
	ela), os espinhos para trás, e uma caveira pequena pendurada no fim, no painel pontilhado; tudo numa chapa escura
	fosca com o vermelho saindo de debaixo dos ossos e das frestas. A chapa desce até o fundo do painel (1,28) e fica
	rente ao lado do pente (1,45) em cima dele"""
	s0 = 1.45
	ys = np.linspace(-6.45, -14.0, 10)
	L = np.array([(_meio_painel(y) + 0.27, y) for y in ys])
	n = 7
	f = np.linspace(1.0, 0.84, n)
	Ls = 0.86 * f
	gap = 0.09 * f
	vs, ds = coluna_perfil(L, s0, list(Ls), list(0.9 * (0.9 + 0.1 * f)), list(0.62 * f), t=0.36, gap=list(gap))
	fim = 6.45 + float(np.sum(Ls) + np.sum(gap[:-1]))
	yc = -fim - 0.18 - 0.52 * 1.75
	sk = Xf(caveira(), R=frame((0, 0, 1), (0, 1, 0)), t=(_meio_painel(yc), yc, 1.33), s=1.75)
	print("    caveira pequena em y %.2f" % yc)
	return [("pente", 2600, relevo_lado(vs + [sk], ds, s0, "pente", h=0.028, base=1.28))]


# coronha (tools/build_scar.gd stock()): lado em s = 1,7; a viga de cima é reta de y 0,44 (chanfro da janela) a 1,63
# (chanfro de fora); a nervura inclinada entre as janelas vai de (-11,0, 0,3) a (-12,65, -4,93)
def peca_coronha():
	"""coluna de vértebras de perfil na viga de cima da coronha (da dobradiça até a soleira, afinando para trás como um
	rabo, os espinhos para trás) e um fêmur deitado na nervura inclinada, os dois lados, na chapa escura"""
	s0 = 1.7
	n = 18
	f = np.linspace(1.0, 0.5, n)
	L = np.array([(-3.15, 0.86), (-23.0, 0.86)])
	vs, ds = coluna_perfil(L, s0, list(1.12 * f), list(0.74 * (0.8 + 0.2 * f)), list(0.45 * f), t=0.36, gap=list(0.12 * f),
		clava=0.075, giro=0.08, esp_z=0.66, semente=11)
	top = np.array([-11.0, 0.3])
	d = np.array([-12.645, -4.93]) - top
	d /= np.linalg.norm(d)
	a = top + d * 0.55
	b = top + d * 5.0
	femur = Xf(Esc(osso_longo((a[0], a[1], 0.0), (b[0], b[1], 0.0), r=0.2, cab=0.3), (1.0, 1.0, 0.62)), t=(0.0, 0.0, s0 + 0.12))
	clip = I(semiespaco((0, 1.62, 0), (0, 1, 0)), semiespaco((0, 0.46, 0), (0, -1, 0)))
	viga = relevo_lado(vs, ds, s0, "coronha", h=0.03, clip=clip)
	nerv = relevo_lado([femur], [], s0, "femur", h=0.03, dil=0.1)
	return [("coronha", 3200, juntar(viga, nerv))]


def vertebra_perfil(L=1.4, H=0.66, P=0.75, t=0.34, clava=0.0, giro=0.0, esp_z=0.8):
	"""vértebra de perfil em relevo (para a coluna deitada na caixa): eixo da coluna em X (cabeça para +X), costas para
	+Y, para fora em +Z, base em Z = 0. Corpo em carretel (as bordas mais altas que a cintura), arco atrás, espinho
	deitando para trás, articulação subindo na frente e o processo do lado como um nó para fora. clava > 0: o espinho
	termina numa ponta redonda desse raio (osso, não dente de serra); giro: o espinho gira (radianos) em volta da base;
	esp_z: altura do espinho em relação à espessura (mais baixo = mais embutido)"""
	hz = t * 0.5
	corpo = caixa((0, 0, hz), (L * 0.5, H * 0.4, hz), r=min(H * 0.38, hz) * 0.95)
	bordas = U(caixa((L * 0.5 - 0.11, 0, hz), (0.11, H * 0.5, hz * 0.92), r=0.09),
		caixa((-L * 0.5 + 0.11, 0, hz), (0.11, H * 0.5, hz * 0.92), r=0.09))
	b = U(corpo, bordas, k=0.08)
	y0 = H * 0.36
	base = np.array([L * 0.05, y0])
	meio = np.array([-L * 0.2, y0 + P * 0.45])
	fim = np.array([-L * 0.45 - P * 0.3, y0 + P])
	if giro:
		c, s_ = np.cos(giro), np.sin(giro)
		Rg = np.array([[c, -s_], [s_, c]])
		meio = base + Rg @ (meio - base)
		fim = base + Rg @ (fim - base)
	if clava > 0.0:
		raios = [min(L * 0.22, 0.28), 0.18, 0.14, 0.11, clava * 0.85, clava * 0.8]
	else:
		raios = [min(L * 0.22, 0.28), 0.19, 0.15, 0.115, 0.085, 0.05]
	esp = tubo(bez((base[0], base[1], hz * esp_z), (meio[0], meio[1], hz * (esp_z + 0.05)), (fim[0], fim[1], hz * (esp_z - 0.1)), 6), raios)
	partes = [b, esp]
	if clava > 0.0:
		partes.append(esfera((fim[0], fim[1], hz * (esp_z - 0.1)), clava * 1.2))
	partes.append(cone((L * 0.2, y0 + 0.04, hz * 0.8), (L * 0.44, y0 + 0.3, hz * 0.7), 0.12, 0.065 if clava <= 0.0 else 0.08))
	partes.append(elipsoide((-L * 0.06, y0 + 0.1, hz * 1.45), (0.2, 0.13, 0.12)))
	return U(*partes, k=0.07)


def leito(node, s_mid, dil, s0, s1, mat=CAVO):
	"""chapa escura sob o relevo: o contorno da peça (visto de fora, no plano s_mid) alargado dil, de s0 a s1"""
	def f(P):
		Q = P.copy()
		Q[:, 2] = s_mid
		return np.maximum(node.d(Q) - dil, np.maximum(s0 - P[:, 2], P[:, 2] - s1))
	lo = node.lo.copy() - dil
	hi = node.hi.copy() + dil
	lo[2], hi[2] = s0, s1
	return Prim(f, mat, lo, hi)


def coluna_caixa(x_cabeca, n, f0, f1, lados, nome):
	"""coluna de vértebras de perfil deitada no lado da caixa de cima, embaixo do canal do manejo (os corpos apoiados em
	y -1,42, os espinhos subindo para trás): cabeça em x_cabeca, n vértebras de tamanho f0 (cabeça) a f1 (rabo, para a
	coronha), discos com brasa nas frestas e a chapa escura em volta"""
	f = np.linspace(f0, f1, n)
	L = np.array([(x_cabeca, -1.035), (x_cabeca - 30.0, -1.035)])
	vs, ds = coluna_perfil(L, 2.05, list(1.0 * f), list(0.8 * (0.88 + 0.12 * f)), list(0.6 * f), t=0.38, gap=list(0.12 * f),
		clava=0.085, giro=0.09, esp_z=0.66)
	return relevo_lado(vs, ds, 2.05, nome, h=0.03, lados=lados)


def peca_relevo():
	"""coluna na esquerda da caixa de cima (da caveira do encaixe até a traseira, crescendo para a coronha) e um pedaço
	dela na direita, atrás da janela de ejeção"""
	esq = coluna_caixa(16.15, 15, 0.8, 1.0, "esq", "coluna_esq")
	dir_ = coluna_caixa(6.45, 6, 0.9, 1.0, "dir", "coluna_dir")
	return [("relevo", 3200, juntar(esq, dir_))]


TRILHO = [(-0.8, 2.45), (0.8, 2.45), (0.8, 2.97), (1.06, 2.97), (1.06, 3.47), (-1.06, 3.47), (-1.06, 2.97), (-0.8, 2.97)]


def sela_trilho(x0, x1, folga=0.04, grossura=0.15, y_min=2.8, mat=OSSO):
	"""casca de osso de x0 a x1 em volta do trilho (seção TRILHO em (s, y)), a folga dele, pontas arredondadas"""
	f2 = poli2(TRILHO)
	xm = (x0 + x1) * 0.5
	hx = (x1 - x0) * 0.5

	def f(P):
		d2 = f2(P[:, 2], P[:, 1])
		casca = np.abs(d2 - folga - grossura * 0.5) - grossura * 0.5
		dx = np.abs(P[:, 0] - xm) - hx
		return smax(smax(casca, dx, 0.12), y_min - P[:, 1], 0.05)
	e = folga + grossura + 0.05
	return Prim(f, mat, (x0 - 0.05, y_min - 0.05, -1.06 - e), (x1 + 0.05, 3.47 + e, 1.06 + e))


def peca_mira(sem_chifres=False):
	"""mira especial: caveira de chifres no fim do trilho, olhando para quem mira, sentada numa sela fina de osso que
	abraça o trilho (em cima, nos lados e embaixo da aba); uma vértebra atrás segura a nuca; o ponto fica entre os
	chifres"""
	sk = Xf(caveira(chifres=not sem_chifres), R=frame((-1, 0, 0), (0, 1, 0)), t=(42.05, 4.78, 0.0), s=2.15)
	partes = [sk]
	# sela fina de osso abraçando o trilho (encosta em cima e nos lados e entra embaixo da aba)
	partes.append(sela_trilho(41.15, 42.95))
	partes.append(elipsoide((42.75, 3.85, 0.0), (0.4, 0.3, 0.45)))
	node = U(*partes, k=0.1)
	return [("mira", 1700, _m(node, 0.025, "mira"))]


PECAS = {
	"caveira_teste": peca_caveira_teste,
	"caveira_encaixe": peca_caveira_encaixe,
	"costelas": peca_costelas,
	"mandibula": peca_mandibula,
	"pente": peca_pente,
	"coronha": peca_coronha,
	"relevo": peca_relevo,
	"mira": peca_mira,
}


def main():
	if len(sys.argv) >= 3 and sys.argv[1] == "pecas":
		quais = sys.argv[3:] or [q for q in PECAS if q != "caveira_teste"]
		out = []
		for q in quais:
			out += PECAS[q]()
		gravar(sys.argv[2], out)
		print("gravado", sys.argv[2], len(out), "peças")
		return
	if len(sys.argv) >= 2 and sys.argv[1] == "texturas":
		t0 = time.time()
		gravar_png(os.path.join(ROOT, "assets/weapons/scar_oss_t.png"), textura_osso())
		print("scar_oss_t.png em %.1f s" % (time.time() - t0))
		return
	print(__doc__ if __doc__ else "uso: make_scar_ossuario.py pecas <saida.bin> [nomes] | texturas")


if __name__ == "__main__":
	main()
