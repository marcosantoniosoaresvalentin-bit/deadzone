## Construções da ilha de espera (montadas pelo tools/build_ilha.gd; nada baixado, tudo feito aqui em código):
## praça de pedra com a rosa dos ventos, palco do Top 3 com o arco de pedra coberto de buganvília, farol
## listrado com escada em caracol por fora (dá para subir até a varanda), casa do faroleiro, píer com bote e
## veleiro, praia (quiosque de palha, guarda-sóis, espreguiçadeiras, vôlei, fogueira, rede entre coqueiros,
## castelo de areia, caiaques, pranchas, bola), área de diversão (camas elásticas, mirante com prancha de
## pular, troncos), balões, mirante no alto da cachoeira, gaivotas e golfinhos.
## O que fica parado entra nas malhas por região do construtor; o que mexe (balões, barcos, facho do farol,
## gaivotas, golfinhos, fogo, bola) vira nó próprio, com marcas (meta) que o espera.gd lê para animar.
extends RefCounted

const GEO := preload("res://tools/ilha_geo.gd")
const PC := Vector2(0, -1.5)          # centro da praça
const PR := 13.5                      # raio da praça
const PY := 2.02                      # piso da praça
const SZ0 := -12.6                    # frente do palco
const SZ1 := -20.6                    # fundo do palco
const SW := 8.5                       # meia largura do palco
const SY := 2.7                       # piso do palco
const AC := Vector3(0, 5.3, -18.9)    # centro do arco do palco
const ARI := 5.0                      # raio de dentro do arco
const ARO := 5.9                      # raio de fora
const LHT := Vector2(66.0, -34.5)     # pé do farol
const LHY := 7.0
const PIER0 := Vector2(24.0, 58.5)    # começo do píer (na areia)
const PIER_L := 24.0                  # comprimento até a cabeça em T
const DECK_Y := 1.3
const KIOSK := Vector2(-37.5, 51.5)
const FUN_Y := 2.2
const BALAO := Vector2(44.0, 12.0)
const MIR := Vector2(3.2, -51.4)      # mirante no alto da cachoeira

# cores (tingem as texturas)
const C_PEDRA := Color(0.93, 0.9, 0.84)
const C_ARCO := Color(1.0, 0.95, 0.86)
const C_MEIOFIO := Color(0.8, 0.77, 0.72)
const C_TERRA := Color(0.8, 0.42, 0.28)
const C_CREME := Color(1.0, 0.96, 0.86)
const C_ESC := Color(0.34, 0.32, 0.31)
const C_FERRO := Color(0.11, 0.19, 0.16)
const C_BRANCO := Color(0.96, 0.96, 0.94)
const C_VERM := Color(0.74, 0.12, 0.1)
const C_MAD := Color(1, 1, 1)
const C_MAD_ESC := Color(0.6, 0.5, 0.42)
const C_AZUL := Color(0.1, 0.36, 0.42)
const ALEGRES := [Color(0.95, 0.33, 0.28), Color(1.0, 0.76, 0.18), Color(0.12, 0.6, 0.66), Color(0.97, 0.96, 0.93), Color(0.42, 0.7, 0.28), Color(0.95, 0.5, 0.62)]

var b                                  # o construtor
var g                                  # malhas por região (do construtor)
var rng := RandomNumberGenerator.new()
var gaps: Array = []                   # aberturas do meio-fio da praça: Vector2(ângulo, meia abertura)
var fogos: Node3D
var n_fogo := 0
var beach := {}                        # lugares na areia (calculados no plan)

# ================================================================ planejamento (antes do chão)
func plan(builder) -> void:
	b = builder
	g = b.geo
	rng.seed = 77
	# praça (o piso de pedra cobre o chão) e palco
	b.holes.append(Vector3(PC.x, PC.y, PR + 0.15))
	b.add_excl(PC.x, PC.y, PR + 1.0)
	b.paint_kind(PC.x, PC.y, PR + 0.3, 1)
	for z: float in [-13.0, -16.5, -20.0, -22.0]:
		for x: float in [-6.0, 0.0, 6.0]:
			b.add_excl(x, z, 4.6)
	# coqueiros dos lados do palco (inclinados para fora)
	b.palm(Vector3(-11.2, PY - 0.07, -17.2), atan2(-1.0, 0.35), 1, 0.95)
	b.palm(Vector3(11.2, PY - 0.07, -17.2), atan2(1.0, 0.35), 1, 0.95)
	# farol e casa do faroleiro
	b.add_excl(LHT.x, LHT.y, 5.5)
	b.add_excl(66.0, -26.0, 5.0)
	b.paint_kind(66.0, -26.0, 6.0, 9)
	# píer, quiosque, área de diversão, campo do balão, mirante
	b.add_excl(PIER0.x, PIER0.y, 3.5)
	b.add_excl(KIOSK.x, KIOSK.y, 6.5)
	b.add_excl(-41.0, -9.5, 3.2)
	b.add_excl(-35.5, -9.5, 3.0)
	b.add_excl(-31.0, -9.5, 2.5)
	b.add_excl(-47.5, -2.5, 2.6)
	b.add_excl(-46.0, 3.8, 2.6)
	b.add_excl(BALAO.x, BALAO.y, 6.0)
	b.add_excl(MIR.x, MIR.y - 1.0, 4.0)
	# praia: guarda-sóis, vôlei, castelo, fogueira, rede, caiaques (pontos pela linha da costa)
	beach["volei"] = _areia(3.2, 8.5)
	beach["sol"] = [_areia(2.93, 11.0), _areia(3.02, 11.5), _areia(3.4, 11.0), _areia(3.5, 11.5), _areia(3.6, 10.5)]
	beach["castelo"] = _areia(3.3, 6.0)
	beach["fogueira"] = _areia(4.32, 12.5)
	beach["rede"] = _areia(1.98, 12.5)
	beach["caiaque"] = _areia(2.6, 6.5)
	beach["bola"] = _areia(3.12, 7.0)
	b.add_excl(beach.volei.x, beach.volei.y, 8.5)
	for p in beach.sol:
		b.add_excl(p.x, p.y, 3.2)
	b.add_excl(beach.castelo.x, beach.castelo.y, 1.6)
	b.add_excl(beach.fogueira.x, beach.fogueira.y, 4.0)
	b.add_excl(beach.caiaque.x, beach.caiaque.y, 3.0)
	# pedras da fogueira (entram com as outras pedras da ilha)
	var fc: Vector2 = beach.fogueira
	for k in 9:
		var a := TAU * k / 9.0
		var x := fc.x + sin(a) * 0.95
		var z := fc.y + cos(a) * 0.95
		b.rock(Vector3(x, b.ground(x, z) - 0.08, z), Vector3(0.3, 0.22, 0.26), a * 2.3)
	# rede de dormir: dois coqueiros perto um do outro, inclinados para fora
	var rc: Vector2 = beach.rede
	var ta := _tangente(1.98)
	for s: float in [-1.0, 1.0]:
		var p: Vector2 = rc + ta * s * 2.0
		b.palm(Vector3(p.x, b.ground(p.x, p.y) - 0.05, p.y), atan2(ta.x * s, ta.y * s), 1, 0.92)
	b.add_excl(rc.x, rc.y, 3.5)

## ponto na areia: ângulo em volta da ilha (0 = norte, PI = sul) e quantos metros para dentro da costa
func _areia(a: float, d: float) -> Vector2:
	var r: float = b.coast_r(a) - d
	return Vector2(sin(a) * r, -cos(a) * r)

func _tangente(a: float) -> Vector2:
	return Vector2(cos(a), sin(a))

# ================================================================ construção
func build(builder) -> void:
	b = builder
	g = b.geo
	rng.seed = 78
	fogos = Node3D.new()
	fogos.name = "Fogos"
	b.isle.add_child(fogos)
	_praca()
	_palco()
	_farol()
	_casa_faroleiro()
	_pier()
	_barcos()
	_quiosque()
	_praia()
	_volei()
	_fogueira()
	_rede_dormir()
	_castelo()
	_caiaques()
	_diversao()
	_baloes()
	_mirante()
	_gaivotas()
	_golfinhos()
	_bola()

# ---------------------------------------------------------------- ajudas
func _reg(x: float, z: float) -> void:
	g.reg = b.region(x, z)

func gy(x: float, z: float) -> float:
	return b.ground(x, z)

func _xf(yaw: float, p: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), p)

## caixa apoiada: p é o meio da base
func blk(mat: String, p: Vector3, size: Vector3, yaw := 0.0, col := Color.WHITE, tile := Vector2.ONE, opts := {}) -> void:
	g.box(mat, Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, size.y * 0.5, 0)), size, col, tile, opts)

func cblk(kind: String, p: Vector3, size: Vector3, yaw := 0.0) -> void:
	b.col_box(kind, Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, size.y * 0.5, 0)), size)

func _in_gap(th: float, extra: float) -> bool:
	for gp in gaps:
		if absf(wrapf(th - gp.x, -PI, PI)) < gp.y + extra:
			return true
	return false

## placa de folhagem solta (orientada por "bas"): folhas da buganvília, flores
func _carta(mat: String, c: Vector3, size: Vector2, bas: Basis, cell := -1, sway := 0.3, shade := 0.5) -> void:
	var gr = g.grp(mat)
	var u0 := Vector2.ZERO
	var us := Vector2.ONE
	if cell >= 0:
		u0 = Vector2(cell % 2, cell / 2) * 0.5
		us = Vector2(0.5, 0.5)
	var dx := bas.x.normalized() * size.x * 0.5
	var dy := bas.y.normalized() * size.y * 0.5
	var n := bas.z.normalized()
	var t := dx.normalized()
	var cb := Color(sway * 0.4, shade, 0)
	var ct := Color(sway, shade, 0)
	var i0: int = g.vtx(gr, c - dx - dy, n, t, u0 + Vector2(0, us.y), cb)
	var i1: int = g.vtx(gr, c + dx - dy, n, t, u0 + us, cb)
	var i2: int = g.vtx(gr, c + dx + dy, n, t, u0 + Vector2(us.x, 0), ct)
	var i3: int = g.vtx(gr, c - dx + dy, n, t, u0, ct)
	g.quad(gr, i0, i1, i2, i3)

## tufo em pé (duas placas cruzadas)
func _tufo(mat: String, pos: Vector3, size: Vector2, cell: int, yaw: float, shade := 0.5) -> void:
	for k in 2:
		var bas := Basis(Vector3.UP, yaw + k * PI * 0.5)
		_carta(mat, pos + Vector3(0, size.y * 0.5, 0), size, bas, cell, 1.0, shade)

func _rnd3(r: float) -> Vector3:
	return Vector3(rng.randf_range(-r, r), rng.randf_range(-r, r), rng.randf_range(-r, r))

func _rbasis() -> Basis:
	return Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-1.2, 1.2)) * Basis(Vector3.FORWARD, rng.randf_range(-0.8, 0.8))

## chama (placa que olha para a câmera; o fogo.gdshader anima)
func _fogo(at: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Fogo%d" % n_fogo
	n_fogo += 1
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = b.mats["fogo"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := maxf(size.x, size.y) * 0.5
	mi.custom_aabb = AABB(Vector3(-s, -s, -s), Vector3(s, s, s) * 2.0)
	mi.position = at
	fogos.add_child(mi)

## malha própria (nó que mexe) a partir de uma geo separada
func _malha(tg) -> ArrayMesh:
	var out: Dictionary = tg.commit()
	var am := ArrayMesh.new()
	for r in out:
		var keys: Array = (out[r] as Dictionary).keys()
		keys.sort()
		for k in keys:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out[r][k])
			am.surface_set_material(am.get_surface_count() - 1, b.mats[k])
	return am

func _node(parent: Node, name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	parent.add_child(n)
	return n

# ================================================================ praça
func _praca() -> void:
	_reg(PC.x, PC.y)
	var c := Vector3(PC.x, PY, PC.y)
	g.disk("pedra", c, PR, 72, C_PEDRA, Vector2(2.6, 2.6), 7)
	# rosa dos ventos no meio
	g.disk("pedra", c + Vector3(0, 0.004, 0), 4.4, 64, C_TERRA, Vector2(1.6, 1.6), 1, 3.85)
	g.disk("pedra", c + Vector3(0, 0.004, 0), 3.85, 64, C_CREME, Vector2(1.6, 1.6), 2)
	_rosa(c + Vector3(0, 0.008, 0))
	# meio-fio com aberturas onde os caminhos chegam (e embaixo do palco)
	gaps = [Vector2(PI, asin(7.9 / PR))]
	for pth in b.paths:
		var pts: PackedVector2Array = pth.p
		var hit := false
		for i in pts.size() - 1:
			var a := pts[i]
			var d := pts[i + 1] - a
			var n := maxi(1, int(ceil(d.length() / 0.05)))
			for s in n + 1:
				var p := a + d * (float(s) / n)
				if absf(p.distance_to(PC) - PR) < 0.04:
					gaps.append(Vector2(atan2(p.x - PC.x, p.y - PC.y), (float(pth.w) + 1.0) / PR))
					hit = true
					break
			if hit:
				break
	var N := 180
	var free: Array[bool] = []
	for k in N:
		free.append(not _in_gap(-PI + TAU * (k + 0.5) / N, 0.0))
	var k0 := free.find(false)
	var prof := PackedVector2Array([Vector2(PR + 0.34, 1.5), Vector2(PR + 0.34, PY + 0.14), Vector2(PR, PY + 0.14), Vector2(PR, PY - 0.02)])
	var run := -1
	for j in N + 1:
		var ok := j < N and free[(k0 + j) % N]
		if ok and run < 0:
			run = k0 + j
		elif not ok and run >= 0:
			var a0 := -PI + TAU * float(run) / N
			var a1 := -PI + TAU * float(k0 + j) / N
			g.lathe("pedra", Transform3D(Basis(), Vector3(PC.x, 0, PC.y)), prof, maxi(2, (k0 + j - run) / 2), C_MEIOFIO, Vector2(1.1, 1.1), {"a0": a0, "a1": a1, "smooth": 20.0})
			for a: float in [a0, a1]:
				var pp := Vector3(PC.x + sin(a) * (PR + 0.17), (1.5 + PY + 0.14) * 0.5, PC.y + cos(a) * (PR + 0.17))
				g.box("pedra", Transform3D(Basis(Vector3.UP, a), pp), Vector3(0.03, PY + 0.14 - 1.5, 0.34), C_MEIOFIO, Vector2(1.1, 1.1))
			run = -1
	# bancos virados para o meio, com floreiras entre eles
	for k in 14:
		var th := -PI + TAU * (k + 0.5) / 14.0
		if _in_gap(th, 0.16):
			continue
		var r := PR - 1.5
		var p := Vector3(PC.x + sin(th) * r, PY, PC.y + cos(th) * r)
		if k % 2 == 0:
			_banco(p, th)
		else:
			_floreira(p, 0.7)
	# postes dos dois lados de cada entrada e bandeirolas de um poste ao outro
	var lamps: Array = []
	for gp in gaps:
		if absf(wrapf(gp.x - PI, -PI, PI)) < 0.01:
			continue
		for s: float in [-1.0, 1.0]:
			var th: float = gp.x + s * (gp.y + 0.07)
			lamps.append([wrapf(th, -PI, PI), Vector3(PC.x + sin(th) * (PR - 0.45), PY, PC.y + cos(th) * (PR - 0.45))])
	lamps.sort_custom(func(a, c2): return float(a[0]) < float(c2[0]))
	for k in lamps.size():
		_poste(lamps[k][1])
	for k in lamps.size():
		var a: Vector3 = lamps[k][1]
		var c2: Vector3 = lamps[(k + 1) % lamps.size()][1]
		var mid := (a + c2) * 0.5
		if mid.z < SZ0 + 2.0 and absf(mid.x) < SW + 1.5:
			continue                   # não atravessa o palco
		_bandeirolas(a + Vector3(0, 3.5, 0), c2 + Vector3(0, 3.5, 0), 0.35 + a.distance_to(c2) * 0.04)

## rosa dos ventos de pedras coloridas (a ponta do norte, para o palco, é vermelha)
func _rosa(c: Vector3) -> void:
	var gr = g.grp("pedra")
	var tl := Vector2(1.6, 1.6)
	for ps in 2:
		for k in 4:
			var th := k * PI * 0.5 + (PI * 0.25 if ps == 0 else 0.0)
			var L := 2.35 if ps == 0 else 3.6
			var wb := 0.5 if ps == 0 else 0.72
			var o := c + Vector3(0, ps * 0.002, 0)
			var dir := Vector3(sin(th), 0, cos(th))
			var side := Vector3(cos(th), 0, -sin(th))
			var tip := o + dir * L
			for s: float in [-1.0, 1.0]:
				var col: Color
				if ps == 1:
					if k == 2:
						col = Color(0.66, 0.14, 0.1) if s < 0 else Color(0.88, 0.3, 0.22)
					else:
						col = C_ESC if s < 0 else Color(0.66, 0.64, 0.6)
				else:
					col = Color(0.72, 0.53, 0.3) if s < 0 else Color(0.9, 0.74, 0.47)
				var bs := o + side * s * wb
				var i0: int = g.vtx(gr, o, Vector3.UP, Vector3.RIGHT, Vector2(o.x, o.z) / tl, col)
				var i1: int = g.vtx(gr, tip, Vector3.UP, Vector3.RIGHT, Vector2(tip.x, tip.z) / tl, col)
				var i2: int = g.vtx(gr, bs, Vector3.UP, Vector3.RIGHT, Vector2(bs.x, bs.z) / tl, col)
				g.tri(gr, i0, i1, i2)
	g.disk("pedra", c + Vector3(0, 0.005, 0), 0.5, 24, C_ESC, tl, 1)
	g.disk("metal", c + Vector3(0, 0.007, 0), 0.24, 20, Color(1.0, 0.78, 0.35), Vector2.ONE, 1)

## banco de ripas com pés de ferro (as pessoas sentam olhando para -Z local)
func _banco(p: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var L := 1.9
	var bk := bs * Basis(Vector3.RIGHT, 0.26)
	for s: float in [-1.0, 1.0]:
		var x: float = s * (L * 0.5 - 0.14)
		# lateral de ferro: dois pés levemente abertos, travessa embaixo, apoio do assento e braço
		for zf: float in [-0.21, 0.21]:
			var lb := bs * Basis(Vector3.RIGHT, -signf(zf) * 0.12)
			g.box("metal", Transform3D(lb, p + bs * Vector3(x, 0.22, zf)), Vector3(0.05, 0.45, 0.05), C_FERRO)
		g.box("metal", Transform3D(bs, p + bs * Vector3(x, 0.1, 0.0)), Vector3(0.04, 0.035, 0.46), C_FERRO)
		g.box("metal", Transform3D(bk, p + bs * Vector3(x, 0.72, 0.31)), Vector3(0.05, 0.56, 0.05), C_FERRO)
		g.box("metal", Transform3D(bs, p + bs * Vector3(x, 0.43, 0.0)), Vector3(0.06, 0.04, 0.56), C_FERRO)
		g.box("metal", Transform3D(bs, p + bs * Vector3(x, 0.66, -0.02)), Vector3(0.06, 0.04, 0.5), C_FERRO)
		g.box("metal", Transform3D(bs, p + bs * Vector3(x, 0.55, -0.24)), Vector3(0.04, 0.22, 0.04), C_FERRO)
	for i in 4:
		g.box("madeira", Transform3D(bs, p + bs * Vector3(0, 0.47, -0.19 + i * 0.125)), Vector3(L, 0.035, 0.1), C_MAD, Vector2(3.2, 0.8))
	for i in 3:
		g.box("madeira", Transform3D(bk, p + bs * Vector3(0, 0.6 + i * 0.135, 0.3 + i * 0.036)), Vector3(L, 0.1, 0.03), C_MAD, Vector2(3.2, 0.8))
	b.col_box("madeira", Transform3D(bs, p + bs * Vector3(0, 0.25, 0)), Vector3(L, 0.5, 0.52))
	_assento(p, yaw, 0.45, 0.05, 0.0)

## lugar para sentar (o jogo lê o nó "Bancos"): marcador no chão embaixo do meio do assento, olhando para
## onde a pessoa olha sentada (-Z local); dois lugares, um de cada lado (w); "back" puxa o quadril para o
## encosto; "dy" acerta a altura do corpo quando o assento não tem a altura de um banco de praça
var _bancos: Node3D
func _assento(p: Vector3, yaw: float, w: float, back: float, dy: float, sai := 1.0) -> void:
	if _bancos == null:
		_bancos = Node3D.new()
		_bancos.name = "Bancos"
		b.isle.add_child(_bancos)
	var mk := Marker3D.new()
	mk.name = "Banco%d" % _bancos.get_child_count()
	mk.transform = Transform3D(Basis(Vector3.UP, yaw), p)
	mk.set_meta("w", w)
	mk.set_meta("back", back)
	mk.set_meta("dy", dy)
	mk.set_meta("sai", sai)           # para que lado levanta: 1 = na frente, -1 = atrás (troncos da fogueira)
	_bancos.add_child(mk)

## floreira redonda de pedra cheia de flores
func _floreira(p: Vector3, r: float, cell := -1) -> void:
	var prof := PackedVector2Array([Vector2(0, 0), Vector2(r * 0.8, 0), Vector2(r * 0.88, 0.08), Vector2(r, 0.48), Vector2(r * 1.07, 0.5), Vector2(r * 1.07, 0.6), Vector2(r * 0.9, 0.6), Vector2(r * 0.9, 0.5)])
	g.lathe("pedra", Transform3D(Basis(), p), prof, 20, Color(0.86, 0.81, 0.75), Vector2(0.9, 0.9), {"smooth": 25.0})
	g.disk("areia", p + Vector3(0, 0.5, 0), r * 0.9, 16, Color(0.36, 0.26, 0.19), Vector2(1, 1), 1)
	var c := cell if cell >= 0 else rng.randi_range(0, 3)
	for i in 8:
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * r * 0.62
		_tufo("flores_fixas", p + Vector3(sin(a) * rr, 0.46, cos(a) * rr), Vector2(0.55, 0.5) * rng.randf_range(0.85, 1.15), c if rng.randf() < 0.8 else rng.randi_range(0, 3), rng.randf() * PI)
	b.col_cyl("duro", p, r * 1.05, 0.6)

## poste de ferro com lanterna de quatro vidros
func _poste(p: Vector3) -> void:
	var prof := PackedVector2Array([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.08), Vector2(0.14, 0.14), Vector2(0.12, 0.5), Vector2(0.075, 0.62), Vector2(0.065, 3.2), Vector2(0.11, 3.28), Vector2(0.11, 3.34), Vector2(0, 3.34)])
	g.lathe("metal", Transform3D(Basis(), p), prof, 12, C_FERRO, Vector2.ONE, {"smooth": 40.0})
	var y := p.y + 3.34
	var r45 := Basis(Vector3.UP, PI / 4.0)
	g.lathe("metal", Transform3D(r45, Vector3(p.x, y, p.z)), PackedVector2Array([Vector2(0, 0), Vector2(0.14, 0), Vector2(0.21, 0.05), Vector2(0.21, 0.07), Vector2(0, 0.07)]), 4, C_FERRO, Vector2.ONE, {"flat": true})
	g.lathe("luz", Transform3D(r45, Vector3(p.x, y + 0.07, p.z)), PackedVector2Array([Vector2(0.16, 0), Vector2(0.2, 0.42)]), 4, Color(1.0, 0.92, 0.7), Vector2.ONE, {"flat": true})
	for k in 4:
		var a := PI / 4.0 + k * PI * 0.5
		g.beam("metal", Vector3(p.x + sin(a) * 0.19, y + 0.06, p.z + cos(a) * 0.19), Vector3(p.x + sin(a) * 0.215, y + 0.5, p.z + cos(a) * 0.215), 0.03, 0.03, C_FERRO)
	g.lathe("metal", Transform3D(r45, Vector3(p.x, y + 0.49, p.z)), PackedVector2Array([Vector2(0, -0.02), Vector2(0.3, 0.0), Vector2(0.06, 0.2), Vector2(0.04, 0.3), Vector2(0.0, 0.36)]), 4, C_FERRO, Vector2.ONE, {"flat": true})
	b.col_cyl("metal", p, 0.14, 3.4)

## fio de bandeirolas (triângulos coloridos pendurados), com barriga no meio
func _bandeirolas(a: Vector3, c: Vector3, sag: float) -> void:
	var L := a.distance_to(c)
	var n := maxi(2, int(L / 0.42))
	var gr = g.grp("tecido")
	var d := (c - a)
	d.y = 0.0
	d = d.normalized()
	var nrm := d.cross(Vector3.UP).normalized()
	var prev := a
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(c, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		if i > 0:
			g.beam("metal", prev, p, 0.014, 0.014, Color(0.3, 0.3, 0.3))
			if i < n + 1:
				var col: Color = ALEGRES[(i + int(absf(a.x) * 3.0)) % ALEGRES.size()]
				var m := (prev + p) * 0.5
				var p0 := m - d * 0.15
				var p1 := m + d * 0.15
				var p2 := m - Vector3(0, 0.33, 0) + nrm * 0.03
				var i0: int = g.vtx(gr, p0, nrm, d, Vector2(0, 0), col)
				var i1: int = g.vtx(gr, p1, nrm, d, Vector2(0.3, 0), col)
				var i2: int = g.vtx(gr, p2, nrm, d, Vector2(0.15, 0.33), col)
				g.tri(gr, i0, i1, i2)
		prev = p

# ================================================================ palco do Top 3
func _palco() -> void:
	_reg(0, -16)
	var node := _node(b.isle, "Palco")
	var zc := (SZ0 + SZ1) * 0.5
	var dep := SZ0 - SZ1
	# base de pedra e tablado de madeira por cima (beirada saindo um pouco)
	g.box("pedra", Transform3D(Basis(), Vector3(0, (1.6 + SY - 0.06) * 0.5, zc)), Vector3(SW * 2, SY - 0.06 - 1.6, dep), C_PEDRA, Vector2(2.2, 2.2), {"wuv": true, "skip": GEO.F_PY})
	g.box("madeira", Transform3D(Basis(), Vector3(0, SY - 0.045, zc)), Vector3(SW * 2 + 0.16, 0.09, dep + 0.16), Color(0.95, 0.88, 0.8), Vector2(6.4, 1.6))
	b.col_box("madeira", Transform3D(Basis(), Vector3(0, (1.6 + SY) * 0.5, zc)), Vector3(SW * 2 + 0.16, SY - 1.6, dep + 0.16))
	# degraus de pedra na frente
	for k in 2:
		var top := PY + (SY - PY) * (k + 1) / 3.0
		var z := SZ0 + 0.42 * (2 - k) - 0.21 + 0.08
		var size := Vector3(9.0 + (1 - k) * 0.6, top - 1.7, 0.42 + 0.16)
		g.box("pedra", Transform3D(Basis(), Vector3(0, (top + 1.7) * 0.5, z)), size, Color(0.97, 0.94, 0.88), Vector2(1.8, 1.8), {"wuv": true})
		b.col_box("duro", Transform3D(Basis(), Vector3(0, (top + 1.7) * 0.5, z)), size)
	# pedestais do 1º, 2º e 3º (pedra clara com faixa de metal dourado, prateado, bronze)
	var podios := [[Vector2(0, -15.6), 1.5, Color(1.0, 0.78, 0.3)], [Vector2(-3.1, -15.0), 1.1, Color(0.84, 0.87, 0.92)], [Vector2(3.1, -15.0), 0.8, Color(0.86, 0.54, 0.3)]]
	for i in 3:
		var d: Array = podios[i]
		var p2: Vector2 = d[0]
		var h: float = d[1]
		var mc: Color = d[2]
		var base := Vector3(p2.x, SY, p2.y)
		var prof := PackedVector2Array([Vector2(0, 0), Vector2(1.2, 0), Vector2(1.2, 0.1), Vector2(1.08, 0.16), Vector2(1.0, 0.22), Vector2(1.0, h - 0.18), Vector2(1.1, h - 0.1), Vector2(1.13, h - 0.02), Vector2(1.13, h), Vector2(0, h)])
		g.lathe("reboco", Transform3D(Basis(), base), prof, 36, Color(0.98, 0.97, 0.94), Vector2(1.4, 1.4), {"smooth": 30.0})
		# faixa de metal logo abaixo do topo (a parte lisa embaixo dela fica para o número, posto no jogo)
		g.lathe("metal", Transform3D(Basis(), base + Vector3(0, h - 0.3, 0)), PackedVector2Array([Vector2(1.012, 0), Vector2(1.012, 0.1)]), 36, mc, Vector2.ONE)
		g.disk("pedra", base + Vector3(0, h + 0.004, 0), 0.96, 36, Color(0.55, 0.52, 0.5), Vector2(1.4, 1.4), 1)
		b.col_cyl("duro", base, 1.13, h)
		var mk := Marker3D.new()
		mk.name = "Podio%d" % (i + 1)
		mk.position = base + Vector3(0, h, 0)
		mk.set_meta("h", h)
		mk.set_meta("r", 1.0)
		mk.set_meta("cor", mc)
		mk.set_meta("num", Vector2((0.22 + h - 0.3) * 0.5 - h, h - 0.52))     # centro do número (y) e altura livre
		node.add_child(mk)
	# arco de pedra (o 1º lugar fica emoldurado por ele, com a cachoeira lá atrás)
	for s: float in [-1.0, 1.0]:
		var x: float = s * (ARI + ARO) * 0.5
		var w := ARO - ARI
		g.box("pedra", Transform3D(Basis(), Vector3(x, (SY + AC.y) * 0.5, AC.z)), Vector3(w, AC.y - SY, 0.9), C_ARCO, Vector2(1.3, 1.3), {"wuv": true})
		g.box("pedra", Transform3D(Basis(), Vector3(x, SY + 0.28, AC.z)), Vector3(w + 0.34, 0.56, 1.24), Color(0.9, 0.86, 0.79), Vector2(1.3, 1.3), {"wuv": true})
		g.box("pedra", Transform3D(Basis(), Vector3(x, AC.y - 0.13, AC.z)), Vector3(w + 0.28, 0.26, 1.18), Color(0.9, 0.86, 0.79), Vector2(1.3, 1.3), {"wuv": true})
		b.col_box("duro", Transform3D(Basis(), Vector3(x, (SY + AC.y) * 0.5, AC.z)), Vector3(w + 0.34, AC.y - SY, 1.24))
	var axf := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), AC)
	g.lathe("pedra", axf, PackedVector2Array([Vector2(ARI, -0.45), Vector2(ARO, -0.45), Vector2(ARO, 0.45), Vector2(ARI, 0.45), Vector2(ARI, -0.45)]), 30, C_ARCO, Vector2(1.3, 1.3), {"a0": -PI * 0.5, "a1": PI * 0.5, "smooth": 10.0})
	# aduelas salientes (linhas das pedras do arco) e a pedra-chave
	for k in 9:
		var th := -PI * 0.5 + PI * (k + 0.5) / 9.0
		var dir := Vector3(sin(th), cos(th), 0)
		if k == 4:
			g.box("pedra", Transform3D(Basis(Vector3(0, 0, 1), -th), AC + dir * (ARI + ARO) * 0.5), Vector3(0.62, ARO - ARI + 0.3, 1.06), Color(0.95, 0.9, 0.8), Vector2(1.3, 1.3))
		else:
			g.box("pedra", Transform3D(Basis(Vector3(0, 0, 1), -th), AC + dir * (ARI + ARO) * 0.5), Vector3(0.05, ARO - ARI + 0.02, 0.92), Color(0.78, 0.74, 0.68), Vector2(1.3, 1.3))
	for k in 12:
		var th := -PI * 0.5 + PI * (k + 0.5) / 12.0
		var dir := Vector3(sin(th), cos(th), 0)
		b.col_box("duro", Transform3D(Basis(Vector3(0, 0, 1), -th), AC + dir * (ARI + ARO) * 0.5), Vector3(PI * ARO / 12.0, ARO - ARI, 0.9))
	# buganvília subindo pelo pilar da esquerda e cobrindo o arco até o outro lado
	var pts: Array[Vector3] = []
	for i in 12:
		var y := SY + 0.4 + i * (AC.y - SY - 0.3) / 11.0
		pts.append(Vector3(-ARO - 0.05 + rng.randf_range(-0.1, 0.25), y, AC.z + rng.randf_range(-0.55, 0.55)))
	for i in 34:
		var th := lerpf(-PI * 0.5, PI * 0.34, float(i) / 33.0)
		var rr := ARO + rng.randf_range(-0.2, 0.3)
		pts.append(AC + Vector3(sin(th) * rr, cos(th) * rr, rng.randf_range(-0.55, 0.55)))
	for i in 5:     # cachos pendurados do lado de dentro
		var th := lerpf(-0.9, 0.5, float(i) / 4.0)
		pts.append(AC + Vector3(sin(th) * (ARI + 0.1), cos(th) * (ARI + 0.1) - 0.25, rng.randf_range(-0.3, 0.3)))
	for p in pts:
		for k in 3:
			_carta("moita", p + _rnd3(0.32), Vector2(0.75, 0.75) * rng.randf_range(0.8, 1.2), _rbasis(), -1, 0.15, rng.randf_range(0.3, 0.7))
		for k in 3:
			_carta("buganvilia", p + _rnd3(0.4) + Vector3(0, 0.05, 0), Vector2(0.55, 0.5) * rng.randf_range(0.8, 1.25), _rbasis(), 2 if rng.randf() < 0.65 else 3, 0.2, rng.randf_range(0.35, 0.75))
	# floreiras grandes no fundo do palco e tochas na frente
	for s: float in [-1.0, 1.0]:
		_floreira(Vector3(s * 7.4, SY, -19.6), 0.8, 0)
		_floreira(Vector3(s * 3.0, SY, -19.9), 0.6, 3)
		_tocha(Vector3(s * 8.0, SY, SZ0 - 0.35), 1.9)
		_tocha(Vector3(s * 5.2, PY, SZ0 + 1.6), 2.1)

## tocha de bambu com chama
func _tocha(p: Vector3, h: float) -> void:
	g.cyl("tronco", Transform3D(Basis(), p), 0.07, 0.055, h, 8, Color(0.9, 0.78, 0.55), Vector2(0.5, 0.6), 2)
	for k in 3:
		g.cyl("vime", Transform3D(Basis(), p + Vector3(0, 0.4 + k * 0.6, 0)), 0.075, 0.075, 0.06, 8, Color(0.5, 0.36, 0.22), Vector2(0.3, 0.3), 0)
	g.lathe("metal", Transform3D(Basis(), p + Vector3(0, h, 0)), PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.06, -0.02), Vector2(0.15, 0.1), Vector2(0.18, 0.2), Vector2(0.15, 0.2), Vector2(0.0, 0.14)]), 12, Color(0.2, 0.17, 0.15))
	_fogo(p + Vector3(0, h + 0.5, 0), Vector2(0.42, 0.78))
	b.col_cyl("madeira", p, 0.1, h)

# ================================================================ farol
const LH_H0 := 0.5                    # rodapé de pedra
const LH_HT := 15.0                   # piso da varanda (acima do pé)
const LH_R0 := 2.4                    # raio embaixo
const LH_R1 := 2.0                    # raio em cima
const LH_RG := 3.6                    # raio da varanda
const ST_N := 52                      # degraus da escada em caracol
const ST_DA := 0.27                   # giro por degrau
const ST_A0 := 0.75                   # onde a escada começa (ao lado da porta)

func _lh_r(y: float) -> float:
	return lerpf(LH_R0, LH_R1, clampf((y - LH_H0) / (LH_HT - 0.25 - LH_H0), 0.0, 1.0))

func _farol() -> void:
	var o := Vector3(LHT.x, LHY, LHT.y)
	_reg(o.x, o.z)
	var node := _node(b.isle, "Farol")
	node.position = o
	# rodapé de pedra (8 lados) e o corpo listrado de branco e vermelho
	g.lathe("pedra", Transform3D(Basis(Vector3.UP, PI / 8.0), o), PackedVector2Array([Vector2(0, -0.8), Vector2(LH_R0 + 0.1, -0.8), Vector2(LH_R0 + 0.1, LH_H0 - 0.06), Vector2(LH_R0 + 0.02, LH_H0), Vector2(0, LH_H0)]), 8, Color(0.78, 0.76, 0.72), Vector2(1.4, 1.4), {"flat": true})
	var hs := [LH_H0, 3.4, 5.6, 9.0, 11.2, LH_HT - 0.25]
	var prof := PackedVector2Array()
	var cols := []
	for h in hs:
		prof.append(Vector2(_lh_r(h), h))
	for i in hs.size() - 1:
		cols.append(C_BRANCO if i % 2 == 0 else C_VERM)
	g.lathe("pintado", Transform3D(Basis(), o), prof, 32, C_BRANCO, Vector2(2.4, 2.4), {"cols": cols, "smooth": 10.0})
	# porta (para o lado da casa) e janelinhas
	var dyaw := 0.0
	var bd := Basis(Vector3.UP, dyaw)
	g.box("pedra", Transform3D(bd, o + bd * Vector3(0, LH_H0 + 1.15, LH_R0 - 0.02)), Vector3(1.4, 2.3, 0.14), Color(0.85, 0.82, 0.76), Vector2(1.2, 1.2))
	g.box("madeira", Transform3D(bd, o + bd * Vector3(0, LH_H0 + 1.05, LH_R0 + 0.03)), Vector3(1.0, 2.1, 0.1), Color(0.35, 0.62, 0.66), Vector2(1.0, 1.0), {"rot": true})
	g.box("metal", Transform3D(bd, o + bd * Vector3(0.33, LH_H0 + 1.05, LH_R0 + 0.1)), Vector3(0.06, 0.06, 0.06), Color(0.85, 0.7, 0.35))
	for w in [[6.6, 1.3], [10.2, -0.9], [13.1, 2.5], [4.0, -2.3]]:
		var y: float = w[0]
		var bw := Basis(Vector3.UP, float(w[1]))
		var r := _lh_r(y)
		g.box("pintado", Transform3D(bw, o + bw * Vector3(0, y, r - 0.02)), Vector3(0.62, 0.92, 0.1), C_BRANCO)
		g.box("vidro", Transform3D(bw, o + bw * Vector3(0, y, r + 0.02)), Vector3(0.44, 0.72, 0.06), Color(0.2, 0.3, 0.36))
	# escada em caracol por fora: degraus de madeira, mão-francesa de ferro, corrimão
	var gr_rail := PackedVector3Array()
	var gr_mid := PackedVector3Array()
	for k in ST_N - 1:
		var top := (k + 1) * LH_HT / ST_N
		var a := ST_A0 + k * ST_DA
		var ri := _lh_r(top) + 0.12
		var rm := ri + 0.52
		var bs := Basis(Vector3.UP, a)
		var arc := rm * ST_DA + 0.05
		var ctr := o + bs * Vector3(0, top - 0.045, rm)
		g.box("madeira", Transform3D(bs, ctr), Vector3(arc, 0.09, 1.04), Color(0.8, 0.68, 0.56), Vector2(3.2, 0.8))
		g.beam("metal", o + bs * Vector3(0, top - 0.6, ri - 0.12), o + bs * Vector3(0, top - 0.1, ri + 0.9), 0.05, 0.05, C_FERRO)
		b.col_box("madeira", Transform3D(bs, o + bs * Vector3(0, top - 0.16, rm)), Vector3(arc + 0.04, 0.32, 1.04))
		var po := o + bs * Vector3(0, top, ri + 1.0)
		g.beam("metal", po, po + Vector3(0, 1.0, 0), 0.035, 0.035, C_FERRO)
		gr_rail.append(po + Vector3(0, 1.0, 0))
		gr_mid.append(po + Vector3(0, 0.5, 0))
		b.col_box("metal", Transform3D(bs, o + bs * Vector3(0, top + 0.55, ri + 1.0)), Vector3(arc + 0.05, 1.1, 0.07))
	var rr := PackedFloat32Array()
	var rm2 := PackedFloat32Array()
	for i in gr_rail.size():
		rr.append(0.035)
		rm2.append(0.018)
	g.tube("metal", gr_rail, rr, 6, C_FERRO)
	g.tube("metal", gr_mid, rm2, 5, C_FERRO)
	# varanda: piso com o vão da escada, mãos-francesas embaixo, guarda-corpo
	var a_open0 := ST_A0 + 42.5 * ST_DA
	var a_open1 := ST_A0 + (ST_N - 1.5) * ST_DA
	var gp := PackedVector2Array([Vector2(LH_R1 + 0.1, LH_HT - 0.22), Vector2(LH_RG, LH_HT - 0.22), Vector2(LH_RG, LH_HT), Vector2(LH_R1 + 0.1, LH_HT)])
	g.lathe("pedra", Transform3D(Basis(), o), gp, 30, Color(0.7, 0.7, 0.68), Vector2(1.2, 1.2), {"a0": a_open1, "a1": a_open0 + TAU, "smooth": 10.0})
	g.disk("pedra", o + Vector3(0, LH_HT, 0), LH_R1 + 0.14, 28, Color(0.7, 0.7, 0.68), Vector2(1.2, 1.2), 1)
	for a: float in [a_open1, a_open0]:
		g.box("pedra", Transform3D(Basis(Vector3.UP, a), o + Basis(Vector3.UP, a) * Vector3(0, LH_HT - 0.11, (LH_R1 + LH_RG) * 0.5)), Vector3(0.03, 0.22, LH_RG - LH_R1), Color(0.7, 0.7, 0.68))
	var segs := 24
	for k in segs:
		var a := TAU * (k + 0.5) / segs
		var bs := Basis(Vector3.UP, a)
		var inside := wrapf(a - a_open0 + 0.3, 0.0, TAU) < wrapf(a_open1 - a_open0, 0.0, TAU) + 0.6
		if not inside:
			g.beam("metal", o + bs * Vector3(0, LH_HT - 1.1, _lh_r(LH_HT - 1.1)), o + bs * Vector3(0, LH_HT - 0.22, LH_RG - 0.25), 0.07, 0.09, C_FERRO)
			b.col_box("duro", Transform3D(bs, o + bs * Vector3(0, LH_HT - 0.15, (LH_R1 + LH_RG) * 0.5)), Vector3(LH_RG * TAU / segs + 0.1, 0.3, LH_RG - LH_R1))
		var pa := o + bs * Vector3(0, LH_HT, LH_RG - 0.06)
		g.beam("metal", pa, pa + Vector3(0, 1.05, 0), 0.04, 0.04, C_FERRO)
		b.col_box("metal", Transform3D(bs, o + bs * Vector3(0, LH_HT + 0.55, LH_RG - 0.06)), Vector3(LH_RG * TAU / segs + 0.12, 1.1, 0.08))
	b.col_cyl("duro", o + Vector3(0, LH_HT - 0.3, 0), LH_R1 + 0.1, 0.3)
	for hh: float in [1.05, 0.55]:
		var ring := PackedVector3Array()
		var rad := PackedFloat32Array()
		for k in 41:
			var a := TAU * k / 40.0
			ring.append(o + Vector3(sin(a) * (LH_RG - 0.06), LH_HT + hh, cos(a) * (LH_RG - 0.06)))
			rad.append(0.04 if hh > 1.0 else 0.02)
		g.tube("metal", ring, rad, 6, C_FERRO)
	# casa da lâmpada: mureta, vidros, montantes, cúpula vermelha, bola e para-raios
	var yl := LH_HT
	g.lathe("pintado", Transform3D(Basis(), o + Vector3(0, yl, 0)), PackedVector2Array([Vector2(1.62, 0), Vector2(1.62, 0.7), Vector2(1.5, 0.74), Vector2(0, 0.74)]), 24, C_BRANCO, Vector2(2, 2), {"smooth": 10.0})
	g.lathe("vidro_t", Transform3D(Basis(Vector3.UP, PI / 12.0), o + Vector3(0, yl + 0.74, 0)), PackedVector2Array([Vector2(1.48, 0), Vector2(1.48, 1.9)]), 12, Color.WHITE, Vector2.ONE, {"flat": true})
	for k in 12:
		var a := PI / 12.0 + TAU * k / 12.0
		var p := o + Vector3(sin(a) * 1.5, yl + 0.74, cos(a) * 1.5)
		g.beam("metal", p, p + Vector3(0, 1.9, 0), 0.06, 0.06, Color(0.15, 0.15, 0.16))
	g.lathe("metal", Transform3D(Basis(), o + Vector3(0, yl + 2.62, 0)), PackedVector2Array([Vector2(1.56, 0), Vector2(1.62, 0.04), Vector2(1.62, 0.16), Vector2(1.5, 0.2)]), 24, Color(0.15, 0.15, 0.16))
	var dome := PackedVector2Array()
	for k in 9:
		var t := float(k) / 8.0
		dome.append(Vector2(1.72 * cos(t * PI * 0.5) * (1.0 - 0.15 * t), yl + 2.8 + 1.25 * sin(t * PI * 0.5)))
	dome.insert(0, Vector2(1.0, yl + 2.8))
	g.lathe("pintado", Transform3D(Basis(), o), dome, 24, C_VERM, Vector2(2, 2), {"smooth": 40.0})
	var ball = GEO.icosphere(1)
	g.blob("metal", Transform3D(Basis.from_scale(Vector3.ONE * 0.24), o + Vector3(0, yl + 4.2, 0)), ball.v, ball.f, Color(0.2, 0.2, 0.22))
	g.beam("metal", o + Vector3(0, yl + 4.3, 0), o + Vector3(0, yl + 5.3, 0), 0.04, 0.04, Color(0.2, 0.2, 0.22))
	b.col_cyl("metal", o + Vector3(0, yl, 0), 1.65, 4.1)
	# lâmpada acesa (aparece pelos vidros) e o facho que gira (nó próprio)
	g.blob("luz", Transform3D(Basis.from_scale(Vector3(0.42, 0.5, 0.42)), o + Vector3(0, yl + 1.65, 0)), ball.v, ball.f, Color(1.0, 0.93, 0.62))
	var tg = GEO.new()
	for side in [1.0, -1.0]:
		for k in 3:
			var rot := Basis(Vector3.RIGHT, k * PI / 3.0)
			var gr = tg.grp("facho")
			var L := 46.0
			var q := [Vector3(0.3 * side, 0, -0.25), Vector3(L * side, 0, -4.5), Vector3(L * side, 0, 4.5), Vector3(0.3 * side, 0, 0.25)]
			var uvs := [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]
			var ids := []
			for i in 4:
				ids.append(tg.vtx(gr, rot * (q[i] as Vector3), rot * Vector3.UP, Vector3.RIGHT, uvs[i], Color.WHITE))
			tg.quad(gr, ids[0], ids[1], ids[2], ids[3])
	var beam_mi := MeshInstance3D.new()
	beam_mi.name = "Facho"
	beam_mi.mesh = _malha(tg)
	beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_mi.position = Vector3(0, yl + 1.65, 0)
	beam_mi.set_meta("giro", 0.55)
	node.add_child(beam_mi)
	# colisão do corpo (tronco de cone)
	var pts := PackedVector3Array()
	for k in 16:
		var a := TAU * k / 16.0
		pts.append(o + Vector3(sin(a) * (LH_R0 + 0.1), -0.8, cos(a) * (LH_R0 + 0.1)))
		pts.append(o + Vector3(sin(a) * LH_R1, LH_HT - 0.25, cos(a) * LH_R1))
	b.col_convex("duro", pts)
	node.set_meta("varanda", LH_HT)

# ---------------------------------------------------------------- casa do faroleiro
func _casa_faroleiro() -> void:
	var c := Vector3(66.0, LHY, -26.2)
	_reg(c.x, c.z)
	var W := 6.0
	var D := 4.6
	var Hw := 2.7
	var y0 := c.y + 0.3
	g.box("pedra", Transform3D(Basis(), c + Vector3(0, -0.15, 0)), Vector3(W + 0.24, 0.9, D + 0.24), Color(0.75, 0.73, 0.7), Vector2(1.4, 1.4), {"wuv": true})
	g.box("reboco", Transform3D(Basis(), Vector3(c.x, y0 + Hw * 0.5, c.z)), Vector3(W, Hw, D), C_BRANCO, Vector2(2.0, 2.0), {"wuv": true, "skip": GEO.F_PY | GEO.F_NY})
	# empenas (triângulos nas pontas) e telhado de duas águas com a cumeeira ao longo de X
	var rh := 1.55
	var gr = g.grp("reboco")
	for s: float in [-1.0, 1.0]:
		var x: float = c.x + s * W * 0.5
		var n := Vector3(s, 0, 0)
		var i0: int = g.vtx(gr, Vector3(x, y0 + Hw, c.z - D * 0.5), n, Vector3(0, 0, -s), Vector2(c.z - D * 0.5, -(y0 + Hw)) / 2.0, C_BRANCO)
		var i1: int = g.vtx(gr, Vector3(x, y0 + Hw, c.z + D * 0.5), n, Vector3(0, 0, -s), Vector2(c.z + D * 0.5, -(y0 + Hw)) / 2.0, C_BRANCO)
		var i2: int = g.vtx(gr, Vector3(x, y0 + Hw + rh, c.z), n, Vector3(0, 0, -s), Vector2(c.z, -(y0 + Hw + rh)) / 2.0, C_BRANCO)
		g.tri(gr, i0, i1, i2)
	var slope := atan2(rh, D * 0.5)
	var Lr := sqrt(rh * rh + D * D * 0.25) + 0.55
	var ridge := Vector3(c.x, y0 + Hw + rh, c.z)
	for s: float in [-1.0, 1.0]:
		var bs := Basis(Vector3.RIGHT, s * slope)
		var down := Vector3(0, -sin(slope), s * cos(slope))
		var ctr := ridge + down * (Lr * 0.5) + bs * Vector3(0, 0.06, 0)
		g.box("telha", Transform3D(bs, ctr), Vector3(W + 0.8, 0.1, Lr), Color(0.95, 0.9, 0.86), Vector2(1.6, 1.6))
		b.col_box("duro", Transform3D(bs, ctr), Vector3(W + 0.8, 0.1, Lr))
	g.box("telha", Transform3D(Basis(), Vector3(c.x, y0 + Hw + rh + 0.12, c.z)), Vector3(W + 0.85, 0.14, 0.32), Color(0.8, 0.5, 0.4), Vector2(1.6, 1.6))
	# chaminé
	g.box("pedra", Transform3D(Basis(), Vector3(c.x + 1.6, y0 + Hw + rh, c.z - 0.9)), Vector3(0.6, 1.6, 0.6), Color(0.8, 0.76, 0.7), Vector2(1.2, 1.2), {"wuv": true})
	g.box("pedra", Transform3D(Basis(), Vector3(c.x + 1.6, y0 + Hw + rh + 0.85, c.z - 0.9)), Vector3(0.72, 0.12, 0.72), Color(0.6, 0.58, 0.55), Vector2(1.2, 1.2))
	# porta, janelas com venezianas azuis e floreiras
	var fz := c.z + D * 0.5
	g.box("madeira", Transform3D(Basis(), Vector3(c.x - 1.2, y0 + 1.02, fz + 0.04)), Vector3(0.95, 2.04, 0.08), C_AZUL * Color(1.6, 1.6, 1.6), Vector2(1, 1), {"rot": true})
	g.box("pintado", Transform3D(Basis(), Vector3(c.x - 1.2, y0 + 1.05, fz + 0.02)), Vector3(1.15, 2.2, 0.06), C_BRANCO)
	g.box("pedra", Transform3D(Basis(), Vector3(c.x - 1.2, y0 - 0.06, fz + 0.4)), Vector3(1.3, 0.18, 0.8), Color(0.75, 0.73, 0.7), Vector2(1.2, 1.2))
	for wx: float in [1.0, 2.25]:
		_janela(Vector3(c.x + wx, y0 + 1.45, fz), Basis(), 0.8, 1.0)
	_janela(Vector3(c.x + W * 0.5, y0 + 1.45, c.z), Basis(Vector3.UP, PI * 0.5), 0.8, 1.0)
	_janela(Vector3(c.x - W * 0.5, y0 + 1.45, c.z + 0.6), Basis(Vector3.UP, -PI * 0.5), 0.8, 1.0)
	b.col_box("duro", Transform3D(Basis(), Vector3(c.x, y0 + Hw * 0.5 - 0.2, c.z)), Vector3(W, Hw + 0.4, D))
	# banco na frente, barris e caixotes
	_banco(Vector3(c.x + 1.7, c.y, fz + 1.1), PI)            # no chão, na frente da soleira
	for p in [Vector3(c.x - 3.4, y0 - 0.1, c.z + 1.8), Vector3(c.x - 3.5, y0 - 0.1, c.z + 0.9)]:
		_barril(p)
	blk("madeira", Vector3(c.x - 3.3, y0 - 0.1, c.z - 0.6), Vector3(0.7, 0.6, 0.7), 0.3, C_MAD_ESC, Vector2(1.6, 0.4), {"rot": true})
	cblk("madeira", Vector3(c.x - 3.3, y0 - 0.1, c.z - 0.6), Vector3(0.7, 0.6, 0.7), 0.3)

## janela com moldura branca, vidro e venezianas abertas; "bs" vira a frente para +Z
func _janela(p: Vector3, bs: Basis, w: float, h: float) -> void:
	g.box("pintado", Transform3D(bs, p + bs * Vector3(0, 0, 0.03)), Vector3(w + 0.16, h + 0.16, 0.06), C_BRANCO)
	g.box("vidro", Transform3D(bs, p + bs * Vector3(0, 0, 0.065)), Vector3(w, h, 0.02), Color(0.18, 0.27, 0.33))
	g.box("pintado", Transform3D(bs, p + bs * Vector3(0, 0, 0.08)), Vector3(0.04, h, 0.02), C_BRANCO)
	g.box("pintado", Transform3D(bs, p + bs * Vector3(0, 0, 0.08)), Vector3(w, 0.04, 0.02), C_BRANCO)
	for s: float in [-1.0, 1.0]:
		var sb := bs * Basis(Vector3.UP, s * 0.55)
		g.box("madeira", Transform3D(sb, p + bs * Vector3(s * (w * 0.5 + 0.08 + w * 0.22), 0, 0.15)), Vector3(w * 0.48, h + 0.06, 0.04), Color(0.38, 0.68, 0.72), Vector2(1, 1), {"rot": true})
	# floreira embaixo
	g.box("madeira", Transform3D(bs, p + bs * Vector3(0, -h * 0.5 - 0.15, 0.16)), Vector3(w + 0.2, 0.2, 0.24), C_MAD_ESC, Vector2(1.6, 0.4))
	for k in 4:
		var q: Vector3 = p + bs * Vector3(-w * 0.4 + k * w * 0.27, -h * 0.5 - 0.06, 0.16)
		_tufo("flores_fixas", q, Vector2(0.34, 0.3), [0, 3, 1, 0][k], rng.randf() * PI)

func _barril(p: Vector3) -> void:
	var prof := PackedVector2Array([Vector2(0, 0), Vector2(0.3, 0), Vector2(0.35, 0.22), Vector2(0.37, 0.45), Vector2(0.35, 0.68), Vector2(0.3, 0.9), Vector2(0, 0.9)])
	g.lathe("madeira", Transform3D(Basis(Vector3.FORWARD, 0.0), p), prof, 14, C_MAD_ESC, Vector2(0.9, 0.9), {"smooth": 40.0})
	for y: float in [0.12, 0.78]:
		g.cyl("metal", Transform3D(Basis(), p + Vector3(0, y, 0)), 0.335, 0.335, 0.05, 14, Color(0.25, 0.24, 0.24), Vector2.ONE, 0)
	b.col_cyl("madeira", p, 0.36, 0.9)

# ================================================================ píer
func _pier_dir() -> Vector2:
	return Vector2(0.398, 0.917).normalized()

func _pier() -> void:
	var d := _pier_dir()
	var yaw := atan2(d.x, d.y)
	var bs := Basis(Vector3.UP, yaw)
	var o := Vector3(PIER0.x, 0, PIER0.y)
	_reg(o.x + d.x * 12.0, o.z + d.y * 12.0)
	var head0 := PIER_L
	var head1 := PIER_L + 5.5
	# tábuas atravessadas (um pouco diferentes umas das outras)
	var z := 0.0
	while z < head1:
		var w := 3.0 if z < head0 else 9.0
		var col := C_MAD.lerp(C_MAD_ESC, rng.randf_range(0.0, 0.4))
		var pz := z + 0.12
		g.box("madeira", Transform3D(bs * Basis(Vector3.UP, rng.randf_range(-0.01, 0.01)), o + bs * Vector3(rng.randf_range(-0.03, 0.03), DECK_Y - 0.03 + rng.randf_range(-0.006, 0.006), pz)), Vector3(w + rng.randf_range(-0.06, 0.06), 0.06, 0.235), col, Vector2(3.2, 0.8), {"off": Vector2(rng.randf(), rng.randf())})
		z += 0.26
	# vigas embaixo e estacas (escuras e com limo perto da água)
	for x: float in [-1.2, 0.0, 1.2]:
		g.beam("madeira", o + bs * Vector3(x, DECK_Y - 0.16, 0.0), o + bs * Vector3(x, DECK_Y - 0.16, head1), 0.14, 0.2, C_MAD_ESC, Vector2(3.2, 0.8))
	for x: float in [-4.3, -2.2, 2.2, 4.3]:
		g.beam("madeira", o + bs * Vector3(x, DECK_Y - 0.16, head0), o + bs * Vector3(x, DECK_Y - 0.16, head1), 0.14, 0.2, C_MAD_ESC, Vector2(3.2, 0.8))
	var posts: Array = []
	var zz := 1.5
	while zz < head0 + 0.1:
		posts.append(Vector2(-1.4, zz))
		posts.append(Vector2(1.4, zz))
		zz += 3.0
	for x: float in [-4.3, -1.4, 1.4, 4.3]:
		for zq: float in [head0 + 0.2, head1 - 0.2]:
			posts.append(Vector2(x, zq))
	for q in posts:
		var w: Vector3 = o + bs * Vector3(q.x, 0, q.y)
		var yb := gy(w.x, w.z) - 0.5
		var top := DECK_Y + (0.35 if absf(q.x) > 1.0 else 0.0)
		var prof := PackedVector2Array([Vector2(0, yb), Vector2(0.14, yb), Vector2(0.14, 0.2), Vector2(0.14, top), Vector2(0.0, top)])
		g.lathe("tronco", Transform3D(Basis(), Vector3(w.x, 0, w.z)), prof, 8, Color.WHITE, Vector2(0.6, 0.8), {"cols": [Color(0.32, 0.36, 0.28), Color(0.32, 0.36, 0.28), Color(0.62, 0.52, 0.42), Color(0.62, 0.52, 0.42)], "smooth": 50.0})
		b.col_cyl("madeira", Vector3(w.x, yb, w.z), 0.15, top - yb)
	# travas em X entre as estacas
	zz = 1.5
	while zz < head0 - 2.0:
		var a := o + bs * Vector3(-1.4, 0.15, zz)
		var c := o + bs * Vector3(1.4, DECK_Y - 0.3, zz + 3.0)
		g.beam("madeira", a, c, 0.08, 0.14, C_MAD_ESC, Vector2(3.2, 0.8))
		zz += 3.0
	b.col_box("madeira", Transform3D(bs, o + bs * Vector3(0, DECK_Y - 0.2, head0 * 0.5)), Vector3(3.0, 0.4, head0))
	b.col_box("madeira", Transform3D(bs, o + bs * Vector3(0, DECK_Y - 0.2, (head0 + head1) * 0.5)), Vector3(9.0, 0.4, head1 - head0))
	# cabeça do píer: bancos virados para o mar, postes, cabeços, boia e escada para a água
	_banco(o + bs * Vector3(-2.3, DECK_Y, head1 - 1.0), yaw + PI)
	_banco(o + bs * Vector3(2.3, DECK_Y, head1 - 1.0), yaw + PI)
	_poste(o + bs * Vector3(-4.1, DECK_Y, head0 + 0.4))
	_poste(o + bs * Vector3(4.1, DECK_Y, head1 - 0.4))
	for q in [Vector2(-4.2, head1 - 0.35), Vector2(4.25, head0 + 2.8), Vector2(-1.2, head0 - 6.0), Vector2(1.2, head0 - 12.0)]:
		var w: Vector3 = o + bs * Vector3(q.x, DECK_Y, q.y)
		g.lathe("metal", Transform3D(Basis(), w), PackedVector2Array([Vector2(0, 0), Vector2(0.16, 0), Vector2(0.11, 0.08), Vector2(0.1, 0.32), Vector2(0.15, 0.36), Vector2(0.15, 0.42), Vector2(0, 0.42)]), 10, Color(0.16, 0.16, 0.17), Vector2.ONE, {"smooth": 40.0})
	# boia salva-vidas presa num poste
	var bp := o + bs * Vector3(-1.45, DECK_Y + 0.55, head0 - 3.0)
	var ring := PackedVector3Array()
	var rad := PackedFloat32Array()
	var bcols := []
	var bb := bs * Basis(Vector3.UP, PI * 0.5)
	for k in 25:
		var a := TAU * k / 24.0
		ring.append(bp + bb * Vector3(sin(a) * 0.3, cos(a) * 0.3, -0.1))
		rad.append(0.085)
		bcols.append(Color(0.97, 0.42, 0.12) if (k / 3) % 2 == 0 else C_BRANCO)
	g.tube("pintado", ring, rad, 8, C_BRANCO, Vector2.ONE, {"cols": bcols})
	# escada de ferro descendo para a água (lado de fora da cabeça)
	for s: float in [-1.0, 1.0]:
		var top := o + bs * Vector3(4.5 + 0.02, DECK_Y + 0.6, head0 + 2.0 + s * 0.25)
		g.beam("metal", top, top - Vector3(0, DECK_Y + 1.8, 0), 0.05, 0.05, Color(0.6, 0.62, 0.64))
	for k in 6:
		var y := DECK_Y - 0.25 - k * 0.32
		g.beam("metal", o + bs * Vector3(4.52, y, head0 + 1.75), o + bs * Vector3(4.52, y, head0 + 2.25), 0.035, 0.035, Color(0.6, 0.62, 0.64))
	# rolo de corda
	var coil := PackedVector3Array()
	var crad := PackedFloat32Array()
	var cc := o + bs * Vector3(3.2, DECK_Y + 0.03, head0 + 1.2)
	for k in 60:
		var a := k * 0.42
		var r := 0.12 + k * 0.004
		coil.append(cc + Vector3(sin(a) * r, 0.03 + (k / 15) * 0.045, cos(a) * r))
		crad.append(0.025)
	g.tube("tecido", coil, crad, 5, Color(0.8, 0.7, 0.5))

# ================================================================ barcos (nós próprios: balançam na água)
func _barcos() -> void:
	var root := _node(b.isle, "Barcos")
	var d := _pier_dir()
	var yaw := atan2(d.x, d.y)
	var bs := Basis(Vector3.UP, yaw)
	# bote amarrado na cabeça do píer
	var tg = GEO.new()
	_casco(tg, Transform3D(), 3.7, 1.35, 0.55, C_BRANCO, Color(0.1, 0.42, 0.55), true)
	for k in 2:
		tg.box("madeira", Transform3D(Basis(), Vector3(0, -0.2, -0.5 + k * 1.1)), Vector3(1.15, 0.05, 0.26), C_MAD, Vector2(3.2, 0.8))
	for s: float in [-1.0, 1.0]:
		tg.beam("madeira", Vector3(s * 0.3, -0.12, -1.3), Vector3(s * 0.2, -0.05, 1.0), 0.04, 0.04, C_MAD_ESC, Vector2(3.2, 0.8))
		tg.box("madeira", Transform3D(Basis(Vector3.UP, s * 0.1), Vector3(s * 0.33, -0.13, -1.45)), Vector3(0.14, 0.02, 0.45), C_MAD_ESC, Vector2(3.2, 0.8))
	var bote := MeshInstance3D.new()
	bote.name = "Bote"
	bote.mesh = _malha(tg)
	var bp := Vector3(PIER0.x, 0.0, PIER0.y) + bs * Vector3(-6.2, 0, PIER_L + 2.2)
	bote.position = bp + Vector3(0, 0.12, 0)
	bote.rotation.y = yaw + 0.25
	bote.set_meta("boia", Vector3(0.08, 0.05, 1.3))
	root.add_child(bote)
	# corda do bote até o cabeço
	_reg(bp.x, bp.z)
	g.beam("tecido", bp + Vector3(0, 0.45, 0) + Basis(Vector3.UP, yaw + 0.25) * Vector3(0, 0, 1.7), Vector3(PIER0.x, DECK_Y + 0.35, PIER0.y) + bs * Vector3(-4.2, 0, PIER_L + 5.15), 0.03, 0.03, Color(0.8, 0.7, 0.5))
	# veleiro ancorado mais para fora
	var tv = GEO.new()
	_casco(tv, Transform3D(), 7.6, 2.5, 1.05, C_BRANCO, Color(0.08, 0.18, 0.36), false)
	tv.box("pintado", Transform3D(Basis(), Vector3(0, 0.22, -0.4)), Vector3(1.6, 0.5, 2.4), C_BRANCO)
	tv.box("vidro", Transform3D(Basis(), Vector3(0, 0.27, -0.4)), Vector3(1.62, 0.16, 1.9), Color(0.12, 0.18, 0.24))
	tv.cyl("metal", Transform3D(Basis(), Vector3(0, 0.0, 0.55)), 0.07, 0.05, 9.5, 8, Color(0.9, 0.9, 0.92), Vector2.ONE, 2)
	tv.beam("metal", Vector3(0, 1.1, 0.55), Vector3(0, 1.0, -2.9), 0.07, 0.07, Color(0.9, 0.9, 0.92))
	_vela(tv, [Vector3(0, 1.2, 0.48), Vector3(0, 9.3, 0.48), Vector3(0, 1.15, -2.8)], 0.45, [C_BRANCO, C_BRANCO, Color(0.1, 0.45, 0.6)])
	_vela(tv, [Vector3(0, 1.0, 1.0), Vector3(0, 8.2, 0.62), Vector3(0, 0.85, 3.55)], -0.3, [C_BRANCO, C_BRANCO, Color(0.95, 0.4, 0.3)])
	tv.beam("metal", Vector3(0, 9.4, 0.55), Vector3(0, 0.6, 3.75), 0.02, 0.02, Color(0.3, 0.3, 0.3))
	tv.beam("metal", Vector3(0, 9.4, 0.55), Vector3(0, 0.6, -3.6), 0.02, 0.02, Color(0.3, 0.3, 0.3))
	var vel := MeshInstance3D.new()
	vel.name = "Veleiro"
	vel.mesh = _malha(tv)
	vel.position = Vector3(50.0, 0.25, 70.0)
	vel.rotation.y = 2.4
	vel.set_meta("boia", Vector3(0.12, 0.04, 0.8))
	root.add_child(vel)

## casco de barco ao longo de Z (proa em +Z): por fora pintado (faixa perto da borda), por dentro madeira
## ou convés liso (aberto = bote)
func _casco(tg, xf: Transform3D, L: float, W: float, D: float, c_out: Color, c_stripe: Color, aberto: bool) -> void:
	var n := 16
	var m := 10
	var P: Array = []
	for i in n + 1:
		var t := float(i) / n
		var hw: float
		if t < 0.42:
			hw = W * 0.5 * (0.78 + 0.22 * sin(t / 0.42 * PI * 0.5))
		else:
			hw = W * 0.5 * (1.0 - pow((t - 0.42) / 0.58, 2.1))
		hw = maxf(hw, 0.004)
		var top := 0.08 * pow(2.0 * t - 1.0, 2.0) + 0.1 * pow(maxf(0.0, t - 0.6) / 0.4, 2.0)
		var bot := -D * (1.0 - 0.55 * pow(maxf(0.0, t - 0.55) / 0.45, 1.6)) * (0.88 + 0.12 * sin(minf(t / 0.2, 1.0) * PI * 0.5))
		var z := (t - 0.5) * L
		var row := []
		for j in m + 1:
			var ph := PI * j / m
			var x := -hw * cos(ph)
			var y := top - (top - bot) * pow(sin(ph), 0.65)
			row.append(Vector3(x, y, z))
		P.append(row)
	var gro = tg.grp("pintado")
	var gri = tg.grp("madeira")
	var ids := []
	for i in n + 1:
		var r := []
		for j in m + 1:
			var p: Vector3 = P[i][j]
			var pi_: Vector3 = P[mini(i + 1, n)][j] - P[maxi(i - 1, 0)][j]
			var pj: Vector3 = P[i][mini(j + 1, m)] - P[i][maxi(j - 1, 0)]
			var nr := pj.cross(pi_).normalized()
			var mid := Vector3(0, (P[i][0] as Vector3).y * 0.5 + (P[i][m / 2] as Vector3).y * 0.5, p.z)
			if nr.dot(p - mid) < 0.0:
				nr = -nr
			var col := c_stripe if p.y > (P[i][0] as Vector3).y - 0.13 else c_out
			if p.y < -D * 0.62:
				col = Color(0.55, 0.15, 0.12)
			r.append(tg.vtx(gro, xf * p, (xf.basis * nr).normalized(), (xf.basis * Vector3(0, 0, 1)).normalized(), Vector2(p.z, p.y), col))
		ids.append(r)
	for i in n:
		for j in m:
			tg.quad(gro, ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1])
	# popa (espelho)
	var c0: Vector3 = (P[0][0] + P[0][m]) * 0.5
	var ci: int = tg.vtx(gro, xf * c0, xf.basis * Vector3(0, 0, -1), xf.basis * Vector3(1, 0, 0), Vector2.ZERO, c_out)
	var e := []
	for j in m + 1:
		e.append(tg.vtx(gro, xf * (P[0][j] as Vector3), xf.basis * Vector3(0, 0, -1), xf.basis * Vector3(1, 0, 0), Vector2.ZERO, c_stripe if j == 0 or j == m else c_out))
	for j in m:
		tg.tri(gro, ci, e[j], e[j + 1])
	if aberto:
		# por dentro (madeira) um pouco menor, com as normais para dentro
		var ids2 := []
		for i in n + 1:
			var r := []
			for j in m + 1:
				var p: Vector3 = P[i][j]
				var q := Vector3(p.x * 0.93, lerpf(p.y, (P[i][0] as Vector3).y, 0.04) + 0.03, p.z * 0.97)
				var nr := Vector3(-p.x, 1.0, 0).normalized()
				r.append(tg.vtx(gri, xf * q, (xf.basis * nr).normalized(), xf.basis * Vector3(0, 0, 1), Vector2(q.z, q.x) / Vector2(3.2, 0.8), C_MAD))
			ids2.append(r)
		for i in n:
			for j in m:
				tg.quad(gri, ids2[i][j], ids2[i][j + 1], ids2[i + 1][j + 1], ids2[i + 1][j])
		# borda (alcatrate)
		for s: float in [0, m]:
			var pts := PackedVector3Array()
			var rr := PackedFloat32Array()
			for i in n + 1:
				pts.append(xf * ((P[i][s] as Vector3) + Vector3(0, 0.02, 0)))
				rr.append(0.035)
			tg.tube("madeira", pts, rr, 5, C_MAD_ESC, Vector2(3.2, 0.8))
	else:
		# convés de madeira (leque pela linha do meio)
		var gd = tg.grp("madeira")
		for i in n:
			var a0: Vector3 = P[i][0]
			var a1: Vector3 = P[i][m]
			var b0: Vector3 = P[i + 1][0]
			var b1: Vector3 = P[i + 1][m]
			var q := [a0, a1, b1, b0]
			var k := []
			for p in q:
				k.append(tg.vtx(gd, xf * (p as Vector3), xf.basis * Vector3.UP, xf.basis * Vector3(1, 0, 0), Vector2((p as Vector3).x, (p as Vector3).z) / Vector2(3.2, 0.8), Color(0.95, 0.85, 0.72)))
			tg.quad(gd, k[0], k[1], k[2], k[3])

## vela triangular com barriga (curva para "bojo" do lado de x); cols = cor de cada canto (a 3ª é a faixa de baixo)
func _vela(tg, c: Array, bojo: float, cols: Array) -> void:
	var gr = tg.grp("tecido")
	var n := 8
	var A: Vector3 = c[0]
	var B: Vector3 = c[1]
	var C: Vector3 = c[2]
	var ids := []
	for i in n + 1:
		var row := []
		for j in n + 1 - i:
			var u := float(i) / n
			var v := float(j) / n
			var p := A + (B - A) * u + (C - A) * v
			var w := 1.0 - u - v
			p.x += bojo * 4.0 * u * v * 1.5 + bojo * 2.0 * w * v
			var col: Color = (cols[2] as Color) if u < 0.12 else (cols[0] as Color)
			row.append(tg.vtx(gr, p, Vector3(1, 0, 0), (C - A).normalized(), Vector2(v, u), col))
		ids.append(row)
	for i in n:
		for j in n - i:
			tg.tri(gr, ids[i][j], ids[i + 1][j], ids[i][j + 1])
			if j < n - i - 1:
				tg.tri(gr, ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1])

# ================================================================ praia
func _quiosque() -> void:
	var c2 := KIOSK
	var hmax := -10.0
	for k in 9:
		var a := TAU * k / 8.0
		var r := 0.0 if k == 8 else 4.0
		hmax = maxf(hmax, gy(c2.x + sin(a) * r, c2.y + cos(a) * r))
	var fy := hmax + 0.22
	var c := Vector3(c2.x, fy, c2.y)
	_reg(c.x, c.z)
	# assoalho de oito lados sobre pés
	g.disk("madeira", c, 4.1, 8, Color(0.92, 0.84, 0.74), Vector2(3.2, 0.8), 1)
	g.lathe("madeira", Transform3D(Basis(), Vector3(c.x, 0, c.z)), PackedVector2Array([Vector2(4.1, fy - 0.9), Vector2(4.1, fy)]), 8, C_MAD_ESC, Vector2(3.2, 0.8), {"flat": true})
	b.col_cyl("madeira", Vector3(c.x, fy - 1.0, c.z), 4.1, 1.0)
	# esteios (troncos), telhado de palha com beiral e acabamento no topo
	for k in 8:
		var a := PI / 8.0 + TAU * k / 8.0
		var p := c + Vector3(sin(a) * 3.55, 0, cos(a) * 3.55)
		g.cyl("tronco", Transform3D(Basis(), p), 0.13, 0.11, 2.75, 8, Color(0.85, 0.75, 0.6), Vector2(0.6, 0.8), 0)
		b.col_cyl("madeira", p, 0.14, 2.7)
	var roof := PackedVector2Array([Vector2(4.85, 2.42), Vector2(3.9, 3.0), Vector2(2.6, 3.8), Vector2(1.3, 4.55), Vector2(0.35, 5.1), Vector2(0.0, 5.2)])
	g.lathe("palha", Transform3D(Basis(), c), roof, 20, Color(1.0, 0.95, 0.85), Vector2(1.6, 1.0), {"smooth": 40.0})
	g.lathe("palha", Transform3D(Basis(), c + Vector3(0, -0.03, 0)), PackedVector2Array([Vector2(4.95, 2.18), Vector2(4.85, 2.44)]), 20, Color(0.9, 0.82, 0.68), Vector2(1.0, 0.5))
	g.lathe("vime", Transform3D(Basis(), c + Vector3(0, 5.05, 0)), PackedVector2Array([Vector2(0.42, 0), Vector2(0.32, 0.3), Vector2(0.05, 0.55), Vector2(0, 0.58)]), 10, Color(0.75, 0.6, 0.42), Vector2(0.5, 0.5))
	for k in 8:
		var a := PI / 8.0 + TAU * k / 8.0
		g.beam("tronco", c + Vector3(sin(a) * 3.55, 2.7, cos(a) * 3.55), c + Vector3(0, 4.9, 0), 0.09, 0.09, Color(0.7, 0.6, 0.48), Vector2(0.6, 0.8))
	# balcão redondo (frente de vime, tampo de madeira) com abertura atrás, banquetas
	var bal := PackedVector2Array([Vector2(1.85, 0), Vector2(2.25, 0), Vector2(2.25, 1.0), Vector2(2.42, 1.02), Vector2(2.42, 1.1), Vector2(1.75, 1.1), Vector2(1.75, 1.0), Vector2(1.85, 1.0), Vector2(1.85, 0)])
	g.lathe("vime", Transform3D(Basis(), c), bal, 24, Color(0.95, 0.82, 0.62), Vector2(0.6, 0.6), {"a0": 0.6, "a1": TAU - 0.6, "smooth": 10.0})
	g.lathe("madeira", Transform3D(Basis(), c + Vector3(0, 1.0, 0)), PackedVector2Array([Vector2(2.43, 0.0), Vector2(2.43, 0.11), Vector2(1.74, 0.11)]), 24, C_MAD_ESC, Vector2(3.2, 0.8), {"a0": 0.6, "a1": TAU - 0.6, "smooth": 10.0})
	for k in 10:
		var a := 0.6 + (TAU - 1.2) * (k + 0.5) / 10.0
		b.col_box("madeira", Transform3D(Basis(Vector3.UP, a), c + Vector3(sin(a) * 2.05, 0.55, cos(a) * 2.05)), Vector3(1.0, 1.1, 0.5))
	for k in 6:
		var a := 0.95 + (TAU - 1.9) * k / 5.0
		var p := c + Vector3(sin(a) * 2.85, 0, cos(a) * 2.85)
		g.cyl("metal", Transform3D(Basis(), p), 0.16, 0.04, 0.72, 8, Color(0.75, 0.75, 0.76), Vector2.ONE, 1)
		g.cyl("madeira", Transform3D(Basis(), p + Vector3(0, 0.72, 0)), 0.21, 0.21, 0.07, 12, C_MAD_ESC, Vector2(3.2, 0.8), 3)
		b.col_cyl("madeira", p, 0.22, 0.79)
	# prateleira no meio com garrafas coloridas e cocos com canudo no balcão
	g.cyl("madeira", Transform3D(Basis(), c), 0.5, 0.5, 1.6, 10, C_MAD_ESC, Vector2(3.2, 0.8), 3)
	var ico = GEO.icosphere(1)
	for k in 12:
		var a := TAU * k / 12.0
		var p := c + Vector3(sin(a) * 0.42, 1.6, cos(a) * 0.42)
		var col: Color = [Color(0.2, 0.55, 0.3), Color(0.6, 0.35, 0.12), Color(0.25, 0.45, 0.7), Color(0.75, 0.2, 0.2)][k % 4]
		g.cyl("vidro", Transform3D(Basis(), p), 0.05, 0.05, 0.22, 6, col, Vector2.ONE, 2)
		g.cyl("vidro", Transform3D(Basis(), p + Vector3(0, 0.22, 0)), 0.05, 0.02, 0.1, 6, col, Vector2.ONE, 2)
	for k in 4:
		var a := 1.3 + k * 1.15
		var p := c + Vector3(sin(a) * 2.1, 1.22, cos(a) * 2.1)
		g.blob("tronco", Transform3D(Basis.from_scale(Vector3(0.13, 0.12, 0.13)), p), ico.v, ico.f, Color(0.45, 0.32, 0.2))
		g.beam("pintado", p + Vector3(0, 0.08, 0), p + Vector3(0.04, 0.28, 0.03), 0.012, 0.012, ALEGRES[k % ALEGRES.size()])
	# lanternas de papel penduradas no beiral
	for k in 6:
		var a := TAU * k / 6.0
		var p := c + Vector3(sin(a) * 4.0, 2.05, cos(a) * 4.0)
		g.beam("metal", p + Vector3(0, 0.25, 0), p + Vector3(0, 0.5, 0), 0.01, 0.01, Color(0.2, 0.2, 0.2))
		g.blob("luz", Transform3D(Basis.from_scale(Vector3(0.17, 0.22, 0.17)), p), ico.v, ico.f, [Color(1.0, 0.55, 0.35), Color(1.0, 0.85, 0.45), Color(0.6, 0.85, 1.0)][k % 3])
	# pranchas de surfe encostadas num cavalete ao lado
	var rk := c + Vector3(4.9, 0, 1.6)
	rk.y = gy(rk.x, rk.z)
	g.beam("madeira", rk + Vector3(0, 1.0, -1.3), rk + Vector3(0, 1.0, 1.3), 0.1, 0.1, C_MAD_ESC, Vector2(3.2, 0.8))
	for s: float in [-1.0, 1.0]:
		g.beam("madeira", rk + Vector3(-0.4, -0.1, s * 1.2), rk + Vector3(0, 1.05, s * 1.2), 0.08, 0.08, C_MAD_ESC, Vector2(3.2, 0.8))
		g.beam("madeira", rk + Vector3(0.4, -0.1, s * 1.2), rk + Vector3(0, 1.05, s * 1.2), 0.08, 0.08, C_MAD_ESC, Vector2(3.2, 0.8))
	for k in 3:
		var p := rk + Vector3(-0.55, 0.95, -0.8 + k * 0.8)
		_prancha(p, Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -1.15), [Color(0.95, 0.45, 0.25), Color(0.15, 0.6, 0.7), Color(1.0, 0.82, 0.25)][k])
	b.col_box("madeira", Transform3D(Basis(), rk + Vector3(0, 0.55, 0)), Vector3(1.3, 1.1, 2.6))

## prancha de surfe (elipsoide achatado, com faixa no meio)
func _prancha(p: Vector3, bs: Basis, col: Color) -> void:
	var ico = GEO.icosphere(2)
	var V: Array = []
	var cols: Array = []
	for v in ico.v:
		var q: Vector3 = v
		var w := sqrt(maxf(0.02, 1.0 - pow(absf(q.z), 2.4)))
		V.append(Vector3(q.x * 0.27 * w, q.y * 0.035, q.z * 1.05))
		cols.append(C_BRANCO if absf(q.x) < 0.12 else col)
	g.blob("pintado", Transform3D(bs, p), V, ico.f, col, Vector2.ONE, cols)

func _praia() -> void:
	var cores := [[Color(0.95, 0.35, 0.3), C_BRANCO], [Color(0.12, 0.58, 0.66), C_BRANCO], [Color(1.0, 0.78, 0.22), C_BRANCO], [Color(0.12, 0.58, 0.66), Color(1.0, 0.78, 0.22)], [Color(0.95, 0.5, 0.62), C_BRANCO]]
	var k := 0
	for p2 in beach.sol:
		var c: Vector2 = p2
		var sea := c.normalized()                 # para o mar
		var side := Vector2(-sea.y, sea.x)
		_reg(c.x, c.y)
		var cs: Array = cores[k % cores.size()]
		_guarda_sol(Vector3(c.x, gy(c.x, c.y), c.y), cs[0], cs[1], atan2(sea.x, sea.y))
		for s: float in [-1.0, 1.0]:
			var q: Vector2 = c + side * s * 1.0 + sea * 0.6
			_espreguicadeira(Vector3(q.x, gy(q.x, q.y), q.y), atan2(-sea.x, -sea.y), cs[0])
		if k % 2 == 0:
			var t: Vector2 = c - sea * 1.8 + side * 0.4
			_toalha(Vector3(t.x, gy(t.x, t.y), t.y), atan2(side.x, side.y) + rng.randf_range(-0.2, 0.2), ALEGRES[(k + 2) % ALEGRES.size()], ALEGRES[(k + 4) % ALEGRES.size()])
		k += 1

## guarda-sol: haste, lona de gomos coloridos com babado, varetas por baixo
func _guarda_sol(p: Vector3, c1: Color, c2: Color, tilt_dir: float) -> void:
	var tb := Basis(Vector3.UP, tilt_dir) * Basis(Vector3.RIGHT, 0.12)
	var top := p + tb * Vector3(0, 2.45, 0)
	g.beam("metal", p - Vector3(0, 0.4, 0), top + tb * Vector3(0, 0.12, 0), 0.045, 0.045, C_BRANCO)
	var prof := PackedVector2Array([Vector2(1.7, -0.36), Vector2(1.62, -0.22), Vector2(1.15, 0.0), Vector2(0.55, 0.17), Vector2(0.0, 0.24)])
	var gores := []
	for i in 16:
		gores.append(c1 if i % 2 == 0 else c2)
	g.lathe("tecido", Transform3D(tb, top - tb * Vector3(0, 0.1, 0)), prof, 16, Color.WHITE, Vector2(1, 1), {"gores": gores, "smooth": 60.0})
	for i in 8:
		var a := TAU * i / 8.0
		g.beam("metal", top - tb * Vector3(0, 0.15, 0), top + tb * Vector3(sin(a) * 1.55, -0.3, cos(a) * 1.55), 0.015, 0.015, Color(0.85, 0.85, 0.85))
	g.blob("pintado", Transform3D(tb * Basis.from_scale(Vector3.ONE * 0.06), top + tb * Vector3(0, 0.17, 0)), GEO.icosphere(1).v, GEO.icosphere(1).f, c1)
	b.col_capsule("metal", p, top, 0.06)

## espreguiçadeira (os pés viram para "yaw": -Z local aponta para o mar)
func _espreguicadeira(p: Vector3, yaw: float, col: Color) -> void:
	var bs := Basis(Vector3.UP, yaw)
	for s: float in [-1.0, 1.0]:
		for zz in [-0.75, 0.75]:
			g.box("pintado", Transform3D(bs, p + bs * Vector3(s * 0.28, 0.13, zz)), Vector3(0.05, 0.3, 0.05), C_BRANCO)
		g.box("pintado", Transform3D(bs, p + bs * Vector3(s * 0.29, 0.28, 0.0)), Vector3(0.05, 0.05, 1.8), C_BRANCO)
	g.box("tecido", Transform3D(bs, p + bs * Vector3(0, 0.31, -0.25)), Vector3(0.56, 0.07, 1.25), col)
	var back := bs * Basis(Vector3.RIGHT, 0.75)
	g.box("tecido", Transform3D(back, p + bs * Vector3(0, 0.55, 0.62)), Vector3(0.56, 0.07, 0.72), col)
	g.box("pintado", Transform3D(back, p + bs * Vector3(0, 0.5, 0.66)), Vector3(0.6, 0.04, 0.76), C_BRANCO)
	b.col_box("madeira", Transform3D(bs, p + bs * Vector3(0, 0.2, 0)), Vector3(0.62, 0.4, 1.85))

func _toalha(p: Vector3, yaw: float, c1: Color, c2: Color) -> void:
	var bs := Basis(Vector3.UP, yaw)
	for i in 5:
		g.box("tecido", Transform3D(bs, p + bs * Vector3(0, 0.03, -0.72 + i * 0.36)), Vector3(0.9, 0.012, 0.36), c1 if i % 2 == 0 else c2)

func _volei() -> void:
	var c: Vector2 = beach.volei
	var sea := c.normalized()
	var along := Vector2(-sea.y, sea.x)           # quadra comprida ao longo da praia, rede atravessada
	var yaw := atan2(along.x, along.y)
	var bs := Basis(Vector3.UP, yaw)
	_reg(c.x, c.y)
	var o := Vector3(c.x, 0, c.y)
	# linhas (fitas na areia), seguindo o chão
	var Lz := 7.0
	var Lx := 3.6
	var lines := [[Vector2(-Lx, -Lz), Vector2(Lx, -Lz)], [Vector2(-Lx, Lz), Vector2(Lx, Lz)], [Vector2(-Lx, -Lz), Vector2(-Lx, Lz)], [Vector2(Lx, -Lz), Vector2(Lx, Lz)]]
	for ln in lines:
		var a: Vector2 = ln[0]
		var e: Vector2 = ln[1]
		var n := int(a.distance_to(e) / 1.0)
		for i in n:
			var p0: Vector3 = o + bs * Vector3(lerpf(a.x, e.x, float(i) / n), 0, lerpf(a.y, e.y, float(i) / n))
			var p1: Vector3 = o + bs * Vector3(lerpf(a.x, e.x, float(i + 1) / n), 0, lerpf(a.y, e.y, float(i + 1) / n))
			p0.y = gy(p0.x, p0.z) + 0.012
			p1.y = gy(p1.x, p1.z) + 0.012
			g.beam("tecido", p0, p1, 0.06, 0.012, Color(0.2, 0.45, 0.85))
	# postes e rede
	var tops: Array[Vector3] = []
	for s: float in [-1.0, 1.0]:
		var p: Vector3 = o + bs * Vector3(s * (Lx + 0.6), 0, 0)
		p.y = gy(p.x, p.z)
		g.cyl("metal", Transform3D(Basis(), p - Vector3(0, 0.3, 0)), 0.055, 0.055, 2.85, 10, Color(0.92, 0.92, 0.94), Vector2.ONE, 2)
		g.cyl("pintado", Transform3D(Basis(), p + Vector3(0, 0.0, 0)), 0.065, 0.065, 1.1, 10, Color(0.2, 0.45, 0.85), Vector2.ONE, 0)
		b.col_cyl("metal", p, 0.07, 2.55)
		tops.append(p + Vector3(0, 2.43, 0))
	var gr = g.grp("rede")
	var nrm := bs * Vector3(0, 0, 1)
	var t := (tops[1] - tops[0]).normalized()
	var W := tops[0].distance_to(tops[1])
	var q := [tops[0] - Vector3(0, 0.9, 0), tops[1] - Vector3(0, 0.9, 0), tops[1], tops[0]]
	var uv := [Vector2(0, 0.9 / 0.11), Vector2(W / 0.11, 0.9 / 0.11), Vector2(W / 0.11, 0), Vector2(0, 0)]
	var ids := []
	for i in 4:
		ids.append(g.vtx(gr, q[i], nrm, t, uv[i] / 7.0, C_BRANCO))
	g.quad(gr, ids[0], ids[1], ids[2], ids[3])
	g.beam("tecido", tops[0] - Vector3(0, 0.03, 0), tops[1] - Vector3(0, 0.03, 0), 0.02, 0.07, C_BRANCO)
	g.beam("tecido", tops[0] - Vector3(0, 0.9, 0), tops[1] - Vector3(0, 0.9, 0), 0.012, 0.012, C_BRANCO)

func _fogueira() -> void:
	var c2: Vector2 = beach.fogueira
	var c := Vector3(c2.x, gy(c2.x, c2.y), c2.y)
	_reg(c.x, c.z)
	# lenha cruzada, carvão e as chamas
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var foot := c + Vector3(sin(a) * 0.55, 0.02, cos(a) * 0.55)
		g.beam("tronco", foot, c + Vector3(0, 0.62, 0), 0.11, 0.11, Color(0.42, 0.33, 0.26), Vector2(0.6, 0.8))
	var ico = GEO.icosphere(1)
	for k in 7:
		var a := rng.randf() * TAU
		g.blob("rocha", Transform3D(Basis.from_scale(Vector3(0.12, 0.06, 0.1)), c + Vector3(sin(a) * 0.3, 0.03, cos(a) * 0.3)), ico.v, ico.f, Color(0.12, 0.1, 0.09))
	_fogo(c + Vector3(0, 0.95, 0), Vector2(1.25, 1.9))
	_fogo(c + Vector3(0.15, 0.7, 0.1), Vector2(0.9, 1.3))
	var sp := CPUParticles3D.new()
	sp.name = "Faiscas"
	sp.amount = 18
	sp.lifetime = 1.6
	sp.position = c + Vector3(0, 0.6, 0)
	sp.direction = Vector3.UP
	sp.spread = 18.0
	sp.initial_velocity_min = 0.8
	sp.initial_velocity_max = 1.8
	sp.gravity = Vector3(0, 0.6, 0)
	sp.scale_amount_min = 0.5
	sp.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.035, 0.035)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_color = Color(1.0, 0.55, 0.15)
	sm.vertex_color_use_as_albedo = true
	qm.material = sm
	sp.mesh = qm
	var cr := Gradient.new()
	cr.set_color(0, Color(1.0, 0.8, 0.3, 1.0))
	cr.set_color(1, Color(0.8, 0.2, 0.05, 0.0))
	sp.color_ramp = cr
	fogos.add_child(sp)
	var som := Marker3D.new()
	som.name = "SomFogueira"
	som.position = c + Vector3(0, 0.5, 0)
	fogos.add_child(som)
	# bancos de tronco em volta
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var m := c + Vector3(sin(a) * 2.5, 0, cos(a) * 2.5)
		var t := Vector3(cos(a), 0, -sin(a)) * 0.95
		var a0 := m - t
		var a1 := m + t
		a0.y = gy(a0.x, a0.z) + 0.2
		a1.y = gy(a1.x, a1.z) + 0.2
		var pts := PackedVector3Array([a0, a1])
		g.tube("tronco", pts, PackedFloat32Array([0.22, 0.22]), 10, Color(0.75, 0.62, 0.5), Vector2(0.6, 0.8), {"cap0": true, "cap1": true})
		b.col_capsule("madeira", a0, a1, 0.22)
		var to := c - m
		var top := (a0.y + a1.y) * 0.5 + 0.22
		_assento(Vector3(m.x, top - 0.4875 + 0.02, m.z), atan2(-to.x, -to.z), 0.42, -0.02, 0.0, -1.0)

func _rede_dormir() -> void:
	var c: Vector2 = beach.rede
	var ta := _tangente(1.98)
	var pa: Array[Vector3] = []
	for s: float in [-1.0, 1.0]:
		var p: Vector2 = c + ta * s * 2.0
		var lean := atan2(ta.x * s, ta.y * s)
		var base := Vector3(p.x, gy(p.x, p.y) - 0.05, p.y)
		var t := 1.6 / (6.6 * 0.92)
		pa.append(base + Basis(Vector3.UP, lean) * Vector3(0, 1.6, 1.1 * 0.92 * (2.0 * t - t * t)))
	_reg(c.x, c.y)
	var A := pa[0]
	var B := pa[1]
	var dir := (B - A)
	var L := dir.length()
	dir /= L
	var side := dir.cross(Vector3.UP).normalized()
	var gr = g.grp("tecido")
	var n := 14
	var m := 6
	var ids := []
	var e0 := A + dir * 0.75 - Vector3(0, 0.35, 0)
	var e1 := B - dir * 0.75 - Vector3(0, 0.35, 0)
	for i in n + 1:
		var u := float(i) / n
		var row := []
		for j in m + 1:
			var v := float(j) / m - 0.5
			var wdt := 0.55 * sin(PI * clampf(u * 1.05 - 0.025, 0.0, 1.0)) + 0.08
			var p := e0.lerp(e1, u) - Vector3(0, 0.75 * sin(PI * u), 0) + side * v * wdt * 2.0 + Vector3(0, absf(v) * absf(v) * 0.9 * sin(PI * u), 0)
			var col: Color = ALEGRES[j % ALEGRES.size()]
			row.append(g.vtx(gr, p, Vector3.UP, dir, Vector2(u, v), col))
		ids.append(row)
	for i in n:
		for j in m:
			g.quad(gr, ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1])
	for k in 4:
		var v := float(k) / 3.0 - 0.5
		g.beam("tecido", A, e0 + side * v * 0.16, 0.012, 0.012, Color(0.85, 0.8, 0.7))
		g.beam("tecido", B, e1 + side * v * 0.16, 0.012, 0.012, Color(0.85, 0.8, 0.7))
	for p in [A, B]:
		var ring := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 13:
			var a := TAU * k / 12.0
			ring.append(p + Vector3(sin(a) * 0.2, -0.03, cos(a) * 0.2))
			rr.append(0.03)
		g.tube("tecido", ring, rr, 4, Color(0.85, 0.8, 0.7))

func _castelo() -> void:
	var c2: Vector2 = beach.castelo
	var c := Vector3(c2.x, gy(c2.x, c2.y) - 0.04, c2.y)
	_reg(c.x, c.z)
	var ar := Color(0.9, 0.8, 0.62)
	g.disk("areia", c + Vector3(0, 0.045, 0), 1.3, 24, Color(0.72, 0.62, 0.48), Vector2(1, 1), 1, 1.0)
	g.lathe("areia", Transform3D(Basis(), c), PackedVector2Array([Vector2(1.0, 0), Vector2(0.92, 0.18), Vector2(0.86, 0.22), Vector2(0, 0.22)]), 16, ar, Vector2(1, 1))
	for k in 4:
		var a := PI / 4.0 + k * PI * 0.5
		var p := c + Vector3(sin(a) * 0.55, 0.2, cos(a) * 0.55)
		g.cyl("areia", Transform3D(Basis(), p), 0.17, 0.15, 0.42, 10, ar, Vector2(1, 1), 2)
		for j in 5:
			var b2 := TAU * j / 5.0
			g.box("areia", Transform3D(Basis(Vector3.UP, b2), p + Vector3(sin(b2) * 0.12, 0.46, cos(b2) * 0.12)), Vector3(0.06, 0.07, 0.05), ar)
		var q := c + Vector3(sin(a + PI * 0.5) * 0.55, 0.2, cos(a + PI * 0.5) * 0.55)
		g.beam("areia", p + Vector3(0, 0.13, 0), q + Vector3(0, 0.13, 0), 0.08, 0.26, ar, Vector2(1, 1))
	g.cyl("areia", Transform3D(Basis(), c + Vector3(0, 0.2, 0)), 0.3, 0.26, 0.62, 12, ar, Vector2(1, 1), 0)
	g.lathe("areia", Transform3D(Basis(), c + Vector3(0, 0.82, 0)), PackedVector2Array([Vector2(0.3, 0), Vector2(0.0, 0.42)]), 12, ar, Vector2(1, 1))
	g.beam("madeira", c + Vector3(0, 1.2, 0), c + Vector3(0, 1.45, 0), 0.015, 0.015, C_MAD_ESC, Vector2(3.2, 0.8))
	# baldinho e pá
	var bp := c + Vector3(1.4, 0.0, 0.5)
	bp.y = gy(bp.x, bp.z)
	g.lathe("pintado", Transform3D(Basis(Vector3.FORWARD, 0.0), bp), PackedVector2Array([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.17, 0.24), Vector2(0.155, 0.24), Vector2(0.115, 0.02), Vector2(0, 0.02)]), 14, Color(0.95, 0.3, 0.25))
	g.box("pintado", Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -1.45), bp + Vector3(0.35, 0.03, -0.2)), Vector3(0.05, 0.45, 0.02), Color(0.2, 0.5, 0.9))
	g.box("pintado", Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -1.45), bp + Vector3(0.48, 0.03, -0.38)), Vector3(0.14, 0.16, 0.02), Color(0.2, 0.5, 0.9))

func _caiaques() -> void:
	var c: Vector2 = beach.caiaque
	var sea := c.normalized()
	for k in 2:
		var p2: Vector2 = c + Vector2(-sea.y, sea.x) * (k * 1.1 - 0.55)
		var p := Vector3(p2.x, gy(p2.x, p2.y) + 0.14, p2.y)
		_reg(p.x, p.z)
		var yaw := atan2(sea.x, sea.y) + rng.randf_range(-0.15, 0.15)
		var col: Color = [Color(1.0, 0.62, 0.12), Color(0.9, 0.2, 0.22)][k]
		var ico = GEO.icosphere(2)
		var V: Array = []
		for v in ico.v:
			var q: Vector3 = v
			var w := sqrt(maxf(0.0, 1.0 - q.z * q.z)) * (1.0 - 0.15 * q.z * q.z)
			V.append(Vector3(q.x * 0.36 * w, q.y * (0.18 if q.y > 0.0 else 0.15), q.z * 1.75))
		g.blob("pintado", Transform3D(Basis(Vector3.UP, yaw), p), V, ico.f, col)
		g.blob("pintado", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(0.24, 0.04, 0.42)), p + Vector3(0, 0.155, 0)), GEO.icosphere(1).v, GEO.icosphere(1).f, Color(0.08, 0.08, 0.09))
		var bs := Basis(Vector3.UP, yaw + 0.25)
		g.beam("metal", p + bs * Vector3(0.55, 0.0, -1.0), p + bs * Vector3(0.55, 0.0, 1.0), 0.03, 0.03, Color(0.2, 0.2, 0.22))
		for s: float in [-1.0, 1.0]:
			g.box("pintado", Transform3D(bs, p + bs * Vector3(0.55, 0.0, s * 1.08)), Vector3(0.17, 0.015, 0.4), col)
		b.col_box("madeira", Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0.7, 0.3, 3.3))

# ================================================================ área de diversão
func _diversao() -> void:
	var y := FUN_Y
	_reg(-42, -2)
	_cama(Vector3(-41.0, y, -9.5), 2.3, 0)
	_cama(Vector3(-47.5, y, -2.5), 1.8, 1)
	_cama(Vector3(-46.0, y, 3.8), 1.8, 2)
	_torre(Vector3(-35.5, y, -9.5))
	# troncos de pular (cada um mais alto) terminando perto de uma cama elástica
	var tr := [[Vector2(-37.5, 6.5), 0.45], [Vector2(-39.3, 7.6), 0.75], [Vector2(-41.3, 8.1), 1.05], [Vector2(-43.3, 7.7), 1.35], [Vector2(-44.6, 6.3), 1.05]]
	for t in tr:
		var p2: Vector2 = t[0]
		var h: float = t[1]
		var p := Vector3(p2.x, gy(p2.x, p2.y) - 0.3, p2.y)
		g.cyl("tronco", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p), 0.42, 0.38, h + 0.3, 12, Color(0.8, 0.66, 0.5), Vector2(0.8, 0.8), 0)
		g.disk("madeira", p + Vector3(0, h + 0.3, 0), 0.38, 12, Color(0.95, 0.82, 0.64), Vector2(0.8, 0.8), 1)
		b.col_cyl("madeira", p, 0.4, h + 0.3)
	# tronco de equilíbrio
	var a0 := Vector3(-35.5, y + 0.55, -1.5)
	var a1 := Vector3(-35.5, y + 0.55, 3.5)
	g.tube("tronco", PackedVector3Array([a0, a1]), PackedFloat32Array([0.16, 0.16]), 10, Color(0.8, 0.66, 0.5), Vector2(0.6, 0.8), {"cap0": true, "cap1": true})
	for q in [a0 + Vector3(0, 0, 0.4), a1 - Vector3(0, 0, 0.4)]:
		blk("madeira", Vector3(q.x, y - 0.1, q.z), Vector3(0.5, 0.5, 0.18), 0.0, C_MAD_ESC, Vector2(3.2, 0.8))
	b.col_capsule("madeira", a0, a1, 0.16)

## cama elástica: armação de ferro, lona preta afundada no meio, molas, proteção azul; o corpo marca
## "pulo" (velocidade para cima quando alguém cai nela)
func _cama(c: Vector3, r: float, k: int) -> void:
	var top := 0.85
	var ring := PackedVector3Array()
	var rr := PackedFloat32Array()
	var ring2 := PackedVector3Array()
	for i in 33:
		var a := TAU * i / 32.0
		ring.append(c + Vector3(sin(a) * r, top, cos(a) * r))
		ring2.append(c + Vector3(sin(a) * r, 0.05, cos(a) * r))
		rr.append(0.05)
	g.tube("metal", ring, rr, 8, Color(0.72, 0.74, 0.76))
	g.tube("metal", ring2, rr, 6, Color(0.72, 0.74, 0.76))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := c + Vector3(sin(a) * r, 0, cos(a) * r)
		g.beam("metal", p + Vector3(0, 0.05, 0), p + Vector3(0, top, 0), 0.06, 0.06, Color(0.72, 0.74, 0.76))
	# proteção (anel acolchoado) e lona
	var col: Color = [Color(0.15, 0.5, 0.9), Color(0.95, 0.35, 0.3), Color(0.25, 0.7, 0.35)][k % 3]
	g.lathe("pintado", Transform3D(Basis(), c), PackedVector2Array([Vector2(r - 0.42, top + 0.02), Vector2(r + 0.08, top + 0.02), Vector2(r + 0.1, top + 0.1), Vector2(r - 0.4, top + 0.1), Vector2(r - 0.42, top + 0.02)]), 32, col, Vector2.ONE, {"smooth": 30.0})
	g.lathe("tecido", Transform3D(Basis(), c), PackedVector2Array([Vector2(r - 0.4, top + 0.04), Vector2(r * 0.5, top - 0.04), Vector2(0.0, top - 0.07)]), 32, Color(0.07, 0.07, 0.08), Vector2(0.6, 0.6), {"smooth": 40.0})
	var sb := StaticBody3D.new()
	sb.name = "Cama%d" % k
	sb.set_meta("piso", "cama")
	sb.set_meta("pulo", 12.5 if r > 2.0 else 11.0)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r + 0.1
	cyl.height = top + 0.05
	cs.shape = cyl
	cs.position = c + Vector3(0, (top + 0.05) * 0.5, 0)
	sb.add_child(cs)
	b.isle.add_child(sb)

## mirante de madeira: escada reta subindo do leste, plataforma com guarda-corpo, telhado de palha e
## a prancha de pular (oeste) por cima da cama elástica grande
func _torre(c: Vector3) -> void:
	var H := 4.4
	var hw := 1.7
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := c + Vector3(sx * hw, -0.3, sz * hw)
			g.box("madeira", Transform3D(Basis(), p + Vector3(0, 3.95, 0)), Vector3(0.2, 7.9, 0.2), C_MAD_ESC, Vector2(3.2, 0.8), {"rot": true})
			b.col_box("madeira", Transform3D(Basis(), p + Vector3(0, 3.95, 0)), Vector3(0.22, 7.9, 0.22))
	# travas em X dos lados (menos o da escada)
	for s: float in [-1.0, 1.0]:
		g.beam("madeira", c + Vector3(-hw, 0.2, s * hw), c + Vector3(hw, H - 0.4, s * hw), 0.09, 0.14, C_MAD_ESC, Vector2(3.2, 0.8))
		g.beam("madeira", c + Vector3(hw, 0.2, s * hw), c + Vector3(-hw, H - 0.4, s * hw), 0.09, 0.14, C_MAD_ESC, Vector2(3.2, 0.8))
	g.beam("madeira", c + Vector3(-hw, 0.2, -hw), c + Vector3(-hw, H - 0.4, hw), 0.09, 0.14, C_MAD_ESC, Vector2(3.2, 0.8))
	# plataforma
	g.box("madeira", Transform3D(Basis(), c + Vector3(0, H - 0.08, 0)), Vector3(hw * 2 + 0.3, 0.16, hw * 2 + 0.3), C_MAD, Vector2(3.2, 0.8))
	b.col_box("madeira", Transform3D(Basis(), c + Vector3(0, H - 0.15, 0)), Vector3(hw * 2 + 0.3, 0.3, hw * 2 + 0.3))
	# guarda-corpo (norte, sul e leste menos a chegada da escada)
	var rails := [[Vector3(-hw, 0, -hw), Vector3(hw, 0, -hw)], [Vector3(-hw, 0, hw), Vector3(hw, 0, hw)], [Vector3(hw, 0, -hw), Vector3(hw, 0, -0.6)], [Vector3(hw, 0, 0.6), Vector3(hw, 0, hw)]]
	for rl in rails:
		var a: Vector3 = c + (rl[0] as Vector3) + Vector3(0, H, 0)
		var e: Vector3 = c + (rl[1] as Vector3) + Vector3(0, H, 0)
		g.beam("madeira", a + Vector3(0, 1.0, 0), e + Vector3(0, 1.0, 0), 0.1, 0.08, C_MAD, Vector2(3.2, 0.8))
		g.beam("madeira", a + Vector3(0, 0.5, 0), e + Vector3(0, 0.5, 0), 0.06, 0.06, C_MAD, Vector2(3.2, 0.8))
		var n := int(a.distance_to(e) / 0.5)
		for i in n + 1:
			var p := a.lerp(e, float(i) / maxf(1, n))
			g.box("madeira", Transform3D(Basis(), p + Vector3(0, 0.5, 0)), Vector3(0.05, 1.0, 0.05), C_MAD, Vector2(3.2, 0.8), {"rot": true})
		var mid := (a + e) * 0.5 + Vector3(0, 0.55, 0)
		var dd := e - a
		b.col_box("madeira", Transform3D(Basis(Vector3.UP, atan2(dd.x, dd.z)), mid), Vector3(0.1, 1.1, dd.length() + 0.1))
	# telhado de palha (pirâmide) em cima dos postes
	g.lathe("palha", Transform3D(Basis(Vector3.UP, PI / 4.0), c + Vector3(0, 7.4, 0)), PackedVector2Array([Vector2(3.3, -0.25), Vector2(3.15, 0.0), Vector2(0.0, 1.9)]), 4, Color(1.0, 0.95, 0.85), Vector2(1.6, 1.0), {"flat": true})
	# prancha de pular (para o oeste, por cima da cama grande)
	var pl0 := c + Vector3(-hw - 0.1, H - 0.02, 0)
	g.box("madeira", Transform3D(Basis(), pl0 + Vector3(-1.4, -0.04, 0)), Vector3(2.8, 0.09, 0.62), Color(0.95, 0.88, 0.75), Vector2(3.2, 0.8))
	g.beam("metal", pl0 + Vector3(-0.2, -0.1, 0), c + Vector3(-hw, H - 1.3, 0), 0.07, 0.07, C_FERRO)
	b.col_box("madeira", Transform3D(Basis(), pl0 + Vector3(-1.4, -0.08, 0)), Vector3(2.8, 0.16, 0.62))
	# escada reta subindo do leste
	var n := 16
	var rise := H / n
	var run := 0.3
	var x0 := c.x + hw + 0.15
	for i in n - 1:
		var top := c.y + (i + 1) * rise
		var x := x0 + (n - 1 - i) * run - run * 0.5
		g.box("madeira", Transform3D(Basis(), Vector3(x, top - 0.04, c.z)), Vector3(run + 0.04, 0.08, 1.1), C_MAD, Vector2(3.2, 0.8), {"rot": true})
		b.col_box("madeira", Transform3D(Basis(), Vector3(x, top - 0.2, c.z)), Vector3(run + 0.04, 0.4, 1.1))
	var xb := x0 + (n - 1) * run
	for s: float in [-1.0, 1.0]:
		g.beam("madeira", Vector3(xb + 0.2, c.y - 0.05, c.z + s * 0.6), Vector3(x0 - 0.1, c.y + H, c.z + s * 0.6), 0.07, 0.26, C_MAD_ESC, Vector2(3.2, 0.8))
		g.beam("madeira", Vector3(xb + 0.1, c.y + 1.0, c.z + s * 0.62), Vector3(x0 - 0.1, c.y + H + 1.0, c.z + s * 0.62), 0.06, 0.06, C_MAD, Vector2(3.2, 0.8))
		g.box("madeira", Transform3D(Basis(), Vector3(xb + 0.1, c.y + 0.5, c.z + s * 0.62)), Vector3(0.07, 1.0, 0.07), C_MAD, Vector2(3.2, 0.8), {"rot": true})
		var mid := Vector3((xb + x0) * 0.5, c.y + H * 0.5 + 0.55, c.z + s * 0.66)
		b.col_box("madeira", Transform3D(Basis(Vector3.FORWARD, atan2(H, xb - x0 + 0.2)), mid), Vector3(xb - x0 + 0.4, 1.1, 0.08))

# ================================================================ balões
const BALAO_PROF := [Vector2(0.75, 0.0), Vector2(1.6, 1.4), Vector2(3.1, 3.6), Vector2(4.25, 6.0), Vector2(4.75, 8.2), Vector2(4.65, 10.0), Vector2(4.0, 11.6), Vector2(2.8, 12.85), Vector2(1.4, 13.5), Vector2(0.0, 13.7)]

func _balao_malha(gores: Array) -> ArrayMesh:
	var tg = GEO.new()
	tg.lathe("tecido", Transform3D(Basis(), Vector3(0, 4.2, 0)), PackedVector2Array(BALAO_PROF), 24, Color.WHITE, Vector2(2, 2), {"gores": gores, "smooth": 50.0})
	tg.box("vime", Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(1.3, 1.0, 1.3), Color(0.95, 0.8, 0.58), Vector2(0.7, 0.7), {"skip": GEO.F_PY})
	tg.box("vime", Transform3D(Basis(), Vector3(0, 0.97, 0)), Vector3(1.26, 0.04, 1.26), Color(0.3, 0.22, 0.15), Vector2(0.7, 0.7), {"skip": GEO.F_NY})
	for sx: float in [-1.0, 1.0]:
		tg.box("madeira", Transform3D(Basis(), Vector3(0, 1.02, sx * 0.66)), Vector3(1.4, 0.08, 0.08), Color(0.4, 0.26, 0.16), Vector2(3.2, 0.8))
		tg.box("madeira", Transform3D(Basis(), Vector3(sx * 0.66, 1.02, 0)), Vector3(0.08, 0.08, 1.4), Color(0.4, 0.26, 0.16), Vector2(3.2, 0.8))
		for sz: float in [-1.0, 1.0]:
			tg.beam("metal", Vector3(sx * 0.6, 1.0, sz * 0.6), Vector3(sx * 0.3, 2.75, sz * 0.3), 0.03, 0.03, Color(0.6, 0.6, 0.62))
	tg.cyl("metal", Transform3D(Basis(), Vector3(0, 2.6, 0)), 0.34, 0.3, 0.32, 12, Color(0.7, 0.7, 0.72), Vector2.ONE, 3)
	for k in 8:
		var a := TAU * k / 8.0
		tg.beam("metal", Vector3(sin(a) * 0.32, 2.9, cos(a) * 0.32), Vector3(sin(a) * 0.75, 4.2, cos(a) * 0.75), 0.015, 0.015, Color(0.3, 0.3, 0.3))
	var ico = GEO.icosphere(1)
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		tg.blob("tecido", Transform3D(Basis.from_scale(Vector3(0.13, 0.17, 0.11)), Vector3(sin(a) * 0.7, 0.55, cos(a) * 0.7)), ico.v, ico.f, Color(0.82, 0.74, 0.58))
	return _malha(tg)

func _baloes() -> void:
	var root := _node(b.isle, "Baloes")
	var R := Color(0.86, 0.12, 0.12)
	var Y := Color(1.0, 0.78, 0.15)
	var W := C_BRANCO
	var T := Color(0.1, 0.58, 0.66)
	var O := Color(0.98, 0.5, 0.15)
	var P := Color(0.5, 0.25, 0.65)
	var G := Color(0.3, 0.66, 0.3)
	var B := Color(0.15, 0.32, 0.75)
	var looks := [[R, R, Y, W, Y, R], [T, W, T, O, T, W], [P, Y, P, Y], [G, W, B, W]]
	# o balão preso no campo (balança devagar, sobe e desce um pouco)
	var c := Vector3(BALAO.x, gy(BALAO.x, BALAO.y), BALAO.y)
	var m0 := MeshInstance3D.new()
	m0.name = "Balao0"
	m0.mesh = _balao_malha(looks[0])
	m0.position = c
	m0.set_meta("preso", true)
	root.add_child(m0)
	b.col_box("madeira", Transform3D(Basis(), c + Vector3(0, 0.5, 0)), Vector3(1.4, 1.0, 1.4))
	_reg(c.x, c.z)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var stake := c + Vector3(sx * 4.2, 0, sz * 4.2)
			stake.y = gy(stake.x, stake.z)
			g.beam("madeira", stake - Vector3(0, 0.2, 0), stake + Vector3(0, 0.35, 0), 0.08, 0.08, C_MAD_ESC, Vector2(3.2, 0.8))
			g.beam("tecido", stake + Vector3(0, 0.3, 0), c + Vector3(sx * 0.62, 1.0, sz * 0.62), 0.025, 0.025, Color(0.85, 0.78, 0.62))
	# cilindros de gás e caixote ao lado
	for k in 3:
		var p := c + Vector3(-2.2 + k * 0.4, 0, 2.0)
		p.y = gy(p.x, p.z)
		g.cyl("pintado", Transform3D(Basis(), p), 0.16, 0.16, 0.85, 10, [Color(0.8, 0.15, 0.12), Color(0.75, 0.75, 0.78), Color(0.8, 0.15, 0.12)][k], Vector2.ONE, 2)
		g.lathe("pintado", Transform3D(Basis(), p + Vector3(0, 0.85, 0)), PackedVector2Array([Vector2(0.16, 0), Vector2(0.1, 0.1), Vector2(0.03, 0.14), Vector2(0, 0.14)]), 10, Color(0.7, 0.7, 0.72))
	blk("madeira", c + Vector3(2.3, gy(c.x + 2.3, c.z + 1.6) - c.y - 0.05, 1.6), Vector3(0.8, 0.6, 0.6), 0.4, C_MAD_ESC, Vector2(3.2, 0.8), {"rot": true})
	cblk("madeira", c + Vector3(2.3, gy(c.x + 2.3, c.z + 1.6) - c.y - 0.05, 1.6), Vector3(0.8, 0.6, 0.6), 0.4)
	# os que voam em volta da ilha (centro do giro, raio, altura, velocidade, fase)
	var voos := [[Vector3(5, 0, -5), 72.0, 44.0, 0.018, 0.4], [Vector3(-15, 0, 15), 58.0, 56.0, -0.014, 2.4], [Vector3(25, 0, -35), 46.0, 33.0, 0.022, 4.3]]
	for i in voos.size():
		var v: Array = voos[i]
		var mi := MeshInstance3D.new()
		mi.name = "Balao%d" % (i + 1)
		mi.mesh = _balao_malha(looks[i + 1])
		mi.set_meta("voo", v)
		var ctr: Vector3 = v[0]
		var a: float = v[4]
		mi.position = ctr + Vector3(sin(a) * float(v[1]), float(v[2]), cos(a) * float(v[1]))
		root.add_child(mi)

# ================================================================ mirante no alto da cachoeira
func _mirante() -> void:
	var c2 := MIR
	var x0 := c2.x - 2.3
	var x1 := c2.x + 2.3
	var z0 := c2.y + 1.6      # beirada (para a lagoa)
	var z1 := c2.y - 2.6
	var top := -10.0
	for k in 25:
		var x := lerpf(x0, x1, float(k % 5) / 4.0)
		var z := lerpf(z1, z0 - 1.6, float(k / 5) / 4.0)
		top = maxf(top, gy(x, z))
	top += 0.25
	var c := Vector3(c2.x, top, (z0 + z1) * 0.5)
	_reg(c.x, c.z)
	var W := x1 - x0
	var D := z0 - z1
	g.box("madeira", Transform3D(Basis(), c - Vector3(0, 0.07, 0)), Vector3(W, 0.14, D), C_MAD, Vector2(3.2, 0.8))
	b.col_box("madeira", Transform3D(Basis(), c - Vector3(0, 0.2, 0)), Vector3(W, 0.4, D))
	for x: float in [x0 + 0.15, c.x, x1 - 0.15]:
		g.beam("madeira", Vector3(x, top - 0.2, z0 - 0.1), Vector3(x, top - 0.2, z1), 0.12, 0.22, C_MAD_ESC, Vector2(3.2, 0.8))
	# esteios até o chão e mãos-francesas no paredão
	for q in [Vector2(x0 + 0.15, z1 + 0.15), Vector2(x1 - 0.15, z1 + 0.15), Vector2(x0 + 0.15, c.z), Vector2(x1 - 0.15, c.z)]:
		var yb := gy(q.x, q.y) - 0.3
		g.box("madeira", Transform3D(Basis(), Vector3(q.x, (yb + top) * 0.5, q.y)), Vector3(0.18, top - yb, 0.18), C_MAD_ESC, Vector2(3.2, 0.8), {"rot": true})
	for x: float in [x0 + 0.15, x1 - 0.15]:
		g.beam("madeira", Vector3(x, top - 0.25, z0 - 0.2), Vector3(x, top - 2.6, z0 - 2.2), 0.12, 0.12, C_MAD_ESC, Vector2(3.2, 0.8))
	# guarda-corpo (dá para pular por cima: a lagoa funda fica embaixo)
	var rails := [[Vector3(x0, 0, z0), Vector3(x1, 0, z0)], [Vector3(x0, 0, z0), Vector3(x0, 0, z1 + 0.8)], [Vector3(x1, 0, z0), Vector3(x1, 0, z1 + 0.8)]]
	for rl in rails:
		var a: Vector3 = (rl[0] as Vector3) + Vector3(0, top, 0)
		var e: Vector3 = (rl[1] as Vector3) + Vector3(0, top, 0)
		g.beam("madeira", a + Vector3(0, 1.0, 0), e + Vector3(0, 1.0, 0), 0.1, 0.08, C_MAD, Vector2(3.2, 0.8))
		g.beam("madeira", a + Vector3(0, 0.5, 0), e + Vector3(0, 0.5, 0), 0.06, 0.06, C_MAD, Vector2(3.2, 0.8))
		var n := int(a.distance_to(e) / 0.9)
		for i in n + 1:
			var p := a.lerp(e, float(i) / maxf(1, n))
			g.box("madeira", Transform3D(Basis(), p + Vector3(0, 0.5, 0)), Vector3(0.07, 1.0, 0.07), C_MAD, Vector2(3.2, 0.8), {"rot": true})
		var mid := (a + e) * 0.5 + Vector3(0, 0.5, 0)
		var dd := e - a
		b.col_box("madeira", Transform3D(Basis(Vector3.UP, atan2(dd.x, dd.z)), mid), Vector3(0.1, 1.0, dd.length() + 0.1))
	# luneta de moedas olhando para a praça
	var lp := Vector3(c.x + 1.2, top, z0 - 0.6)
	g.cyl("metal", Transform3D(Basis(), lp), 0.12, 0.07, 1.0, 10, Color(0.15, 0.4, 0.42), Vector2.ONE, 2)
	var lb := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.12)
	g.box("metal", Transform3D(lb, lp + Vector3(0, 1.15, 0)), Vector3(0.36, 0.26, 0.5), Color(0.15, 0.4, 0.42))
	for s: float in [-1.0, 1.0]:
		g.cyl("metal", Transform3D(lb * Basis(Vector3.RIGHT, PI * 0.5), lp + Vector3(s * 0.09, 1.17, 0.25)), 0.07, 0.07, 0.2, 10, Color(0.1, 0.1, 0.1), Vector2.ONE, 3)
	b.col_cyl("metal", lp, 0.15, 1.3)
	var lu := Marker3D.new()
	lu.name = "Luneta"                # o jogo põe aqui o botão de olhar (a pessoa fica atrás, olhando para +Z)
	lu.position = lp
	b.isle.add_child(lu)
	_banco(Vector3(c.x - 1.0, top, z1 + 0.6), PI)
	var mk := Marker3D.new()
	mk.name = "Mirante"
	mk.position = c
	b.isle.add_child(mk)

# ================================================================ gaivotas e golfinhos
func _gaivota_malha() -> ArrayMesh:
	var tg = GEO.new()
	var ico = GEO.icosphere(1)
	tg.blob("gaivota", Transform3D(Basis.from_scale(Vector3(0.065, 0.06, 0.24)), Vector3(0, 0, 0)), ico.v, ico.f, Color(0, 0, 0))
	tg.blob("gaivota", Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 0.06)), Vector3(0, 0.03, -0.24)), ico.v, ico.f, Color(0, 0, 0))
	var gr = tg.grp("gaivota")
	# cauda
	var t0: int = tg.vtx(gr, Vector3(-0.05, 0.0, 0.18), Vector3.UP, Vector3.RIGHT, Vector2.ZERO, Color(0, 0, 0))
	var t1: int = tg.vtx(gr, Vector3(0.05, 0.0, 0.18), Vector3.UP, Vector3.RIGHT, Vector2.ZERO, Color(0, 0, 0))
	var t2: int = tg.vtx(gr, Vector3(0.0, 0.0, 0.36), Vector3.UP, Vector3.RIGHT, Vector2.ZERO, Color(0, 0, 0))
	tg.tri(gr, t0, t1, t2)
	# asas (cor .r = quanto é asa: o shader bate de acordo)
	for s: float in [-1.0, 1.0]:
		var pts := [Vector3(s * 0.05, 0.0, -0.07), Vector3(s * 0.05, 0.0, 0.12), Vector3(s * 0.33, 0.025, -0.05), Vector3(s * 0.33, 0.025, 0.15), Vector3(s * 0.64, -0.02, 0.17)]
		var ids := []
		for p in pts:
			var w: float = absf((p as Vector3).x) / 0.64
			ids.append(tg.vtx(gr, p, Vector3.UP, Vector3.RIGHT, Vector2.ZERO, Color(w, 1.0 if s > 0 else 0.0, 0)))
		tg.quad(gr, ids[0], ids[2], ids[3], ids[1])
		tg.tri(gr, ids[2], ids[4], ids[3])
	return _malha(tg)

func _gaivotas() -> void:
	var mesh := _gaivota_malha()
	var root := _node(b.isle, "Gaivotas")
	var grupos := [[Vector3(5, 24, 66), 4, 9.0], [Vector3(66, 30, -30), 3, 7.0], [Vector3(-42, 21, 42), 3, 11.0], [Vector3(-12, 33, -58), 3, 8.0], [Vector3(38, 18, 84), 2, 6.5]]
	for gi in grupos.size():
		var gd: Array = grupos[gi]
		var n: int = gd[1]
		var R: float = gd[2]
		var sgn := 1.0 if gi % 2 == 0 else -1.0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = n
		for i in n:
			var r := R * rng.randf_range(0.75, 1.25)
			var ph := TAU * i / n + rng.randf_range(-0.35, 0.35)
			var h := rng.randf_range(-2.0, 2.0)
			var bas := Basis(Vector3.UP, ph + (0.0 if sgn > 0.0 else PI)) * Basis(Vector3(0, 0, 1), 0.22 * sgn)
			mm.set_instance_transform(i, Transform3D(bas, Basis(Vector3.UP, ph) * Vector3(r, h, 0)))
			mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
		var mi := MultiMeshInstance3D.new()
		mi.name = "Bando%d" % gi
		mi.multimesh = mm
		mi.position = gd[0]
		mi.set_meta("giro", rng.randf_range(0.28, 0.42) * sgn)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

func _golfinho_malha() -> ArrayMesh:
	var tg = GEO.new()
	var zs := [-1.08, -1.0, -0.9, -0.78, -0.62, -0.42, -0.15, 0.15, 0.42, 0.66, 0.86, 1.0, 1.08]
	var rs := [0.0, 0.045, 0.06, 0.085, 0.18, 0.25, 0.29, 0.28, 0.22, 0.14, 0.08, 0.055, 0.03]
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	for i in zs.size():
		pts.append(Vector3(0, 0.0 if i > 4 else 0.04 * (4 - i) / 4.0 - 0.03, zs[i]))
		rad.append(maxf(0.004, rs[i]))
	tg.tube("pintado", pts, rad, 12, Color.WHITE, Vector2.ONE, {"cap1": true})
	# nadadeira de cima, rabo (horizontal) e as do peito
	_aleta(tg, [Vector3(0, 0.26, -0.18), Vector3(0, 0.52, 0.2), Vector3(0, 0.24, 0.34)], 0.03)
	for s: float in [-1.0, 1.0]:
		_aleta(tg, [Vector3(0, 0.0, 1.0), Vector3(s * 0.4, 0.0, 1.28), Vector3(s * 0.14, 0.0, 1.18)], 0.025, true)
		_aleta(tg, [Vector3(s * 0.16, -0.12, -0.42), Vector3(s * 0.4, -0.3, -0.18), Vector3(s * 0.17, -0.14, -0.22)], 0.02, true)
	# barriga clara, costas cinza-azuladas (pela normal)
	for k in tg.G:
		var gr = tg.G[k]
		for i in gr.v.size():
			var ny: float = gr.n[i].y
			gr.c[i] = Color(0.78, 0.8, 0.82).lerp(Color(0.3, 0.36, 0.44), clampf((ny + 0.25) / 0.6, 0.0, 1.0))
	return _malha(tg)

## aleta (prisma fino de 3 pontos)
func _aleta(tg, p: Array, th: float, deitada := false) -> void:
	var gr = tg.grp("pintado")
	var off := Vector3(0, th, 0) if deitada else Vector3(th, 0, 0)
	var n := Vector3.UP if deitada else Vector3.RIGHT
	for s: float in [-1.0, 1.0]:
		var ids := []
		for q in p:
			ids.append(tg.vtx(gr, (q as Vector3) + off * s, n * s, Vector3(0, 0, 1), Vector2.ZERO, Color.WHITE))
		tg.tri(gr, ids[0], ids[1], ids[2])
	for e in 3:
		var a: Vector3 = p[e]
		var c: Vector3 = p[(e + 1) % 3]
		var en := (c - a).cross(n).normalized()
		var i0: int = tg.vtx(gr, a + off, en, (c - a).normalized(), Vector2.ZERO, Color.WHITE)
		var i1: int = tg.vtx(gr, c + off, en, (c - a).normalized(), Vector2.ZERO, Color.WHITE)
		var i2: int = tg.vtx(gr, c - off, en, (c - a).normalized(), Vector2.ZERO, Color.WHITE)
		var i3: int = tg.vtx(gr, a - off, en, (c - a).normalized(), Vector2.ZERO, Color.WHITE)
		tg.quad(gr, i0, i1, i2, i3)

func _golfinhos() -> void:
	var mesh := _golfinho_malha()
	var root := _node(b.isle, "Golfinhos")
	var spots := [[Vector3(-30, 0, 88), 0.9, 9.0, 0.0], [Vector3(-26, 0, 90), 1.0, 9.0, 0.35], [Vector3(72, 0, 52), -2.2, 12.0, 3.0], [Vector3(-80, 0, -20), 2.6, 14.0, 6.5]]
	for i in spots.size():
		var s: Array = spots[i]
		var mi := MeshInstance3D.new()
		mi.name = "Golfinho%d" % i
		mi.mesh = mesh
		mi.position = (s[0] as Vector3) + Vector3(0, -4.0, 0)
		mi.set_meta("salto", s)
		root.add_child(mi)

# ================================================================ bola de praia (física; o espera.gd chuta)
func _bola() -> void:
	var p2: Vector2 = beach.bola
	var rb := RigidBody3D.new()
	rb.name = "Bola"
	rb.mass = 0.25
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.55
	pm.friction = 0.7
	rb.physics_material_override = pm
	rb.linear_damp = 0.3
	rb.angular_damp = 0.8
	rb.collision_layer = 0
	rb.collision_mask = 1
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.32
	cs.shape = sp
	rb.add_child(cs)
	var tg = GEO.new()
	var prof := PackedVector2Array()
	for k in 13:
		var ph := PI * k / 12.0
		prof.append(Vector2(0.32 * sin(ph), -0.32 * cos(ph)))
	tg.lathe("pintado", Transform3D(), prof, 24, Color.WHITE, Vector2.ONE, {"gores": [Color(0.9, 0.15, 0.15), Color(0.9, 0.15, 0.15), Color(0.9, 0.15, 0.15), Color(0.98, 0.98, 0.96), Color(0.98, 0.98, 0.96), Color(0.98, 0.98, 0.96), Color(0.15, 0.4, 0.9), Color(0.15, 0.4, 0.9), Color(0.15, 0.4, 0.9), Color(1.0, 0.82, 0.15), Color(1.0, 0.82, 0.15), Color(1.0, 0.82, 0.15)], "smooth": 60.0})
	var mi := MeshInstance3D.new()
	mi.name = "Malha"
	mi.mesh = _malha(tg)
	rb.add_child(mi)
	rb.position = Vector3(p2.x, gy(p2.x, p2.y) + 0.5, p2.y)
	b.isle.add_child(rb)
