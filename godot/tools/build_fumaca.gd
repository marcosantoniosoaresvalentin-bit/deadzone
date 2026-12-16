## Ferramenta (roda no computador, não vai no jogo): GRANADA DE FUMAÇA feita do zero em código (desenho próprio).
## Lata de chapa (bordas dobradas em cima e embaixo, tampa com os furos de saída da fumaça e fundo rebaixado),
## espoleta de aço zincado no alto (base, corpo e anel serrilhado), alavanca de chapa que passa por cima da espoleta e
## desce pela lateral, orelhas da alavanca, pino e argola. As texturas vêm de tools/make_fumaca_tex.py, no mesmo mapa
## de UV daqui (as constantes de lá: lateral, tampa, fundo, argola, alavanca e espoleta).
## Grava res://assets/items/fumaca.res: base no chão (y = 0), eixo da lata no y, alavanca do lado +x, letreiro do lado
## -x, com níveis de detalhe (de longe o Godot desenha uma versão mais leve).
## uso:
##  1. python3 tools/make_fumaca_tex.py   (grava assets/items/fumaca_cor/orm/normal.png)
##  2. godot --headless --path . --import
##  3. godot --headless --path . -s res://tools/build_fumaca.gd
extends SceneTree

const OUT := "res://assets/items/fumaca"
const SEG := 48                 # divisões na volta da lata
const SEG_F := 32               # na volta da espoleta
const R := 0.034                # raio da lata
const H := 0.118                # altura da lata
const RB := R + 0.0016          # bordas dobradas
const R_TOP := 0.0318           # raio da tampa e do fundo
const HT := H - 0.0016          # altura da tampa (rebaixada da borda)
const HB := 0.0016              # altura do fundo (rebaixado)
const FUZE_H := 0.0262          # altura da espoleta acima da tampa
# mapa de UV (igual a tools/make_fumaca_tex.py)
const BODY_V := 0.5
const TOP_C := Vector2(0.25, 0.75)
const TOP_RUV := 0.235
const BOT_C := Vector2(0.69, 0.62)
const BOT_RUV := 0.095
const RING := Rect2(0.81, 0.53, 0.18, 0.18)
const CAP_C := Vector2(0.90, 0.62)
const CAP_RUV := 0.07
const SPOON := Rect2(0.52, 0.735, 0.47, 0.07)
const FUZE := Rect2(0.52, 0.82, 0.47, 0.17)

var st := SurfaceTool.new()

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lata()
	_espoleta()
	_alavanca()
	_pino_argola()
	st.index()
	st.generate_tangents()
	var arrays := st.commit_to_arrays()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "fumaca"
	mat.albedo_texture = load(OUT + "_cor.png")
	mat.metallic = 1.0
	mat.roughness = 1.0
	mat.metallic_texture = load(OUT + "_orm.png")
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.roughness_texture = load(OUT + "_orm.png")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.ao_enabled = true
	mat.ao_texture = load(OUT + "_orm.png")
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = load(OUT + "_normal.png")
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat, "fumaca")
	im.generate_lods(25.0, 60.0, [])
	var info := []
	for l in im.get_surface_lod_count(0):
		info.append(im.get_surface_lod_indices(0, l).size() / 3)
	var am := im.get_mesh()
	var tris := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print(OUT + ".res ", ResourceSaver.save(am, OUT + ".res", ResourceSaver.FLAG_COMPRESS), " — ",
		(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), " vértices, ", tris, " triângulos, níveis ", info,
		", caixa ", am.get_aabb())
	quit()

## triângulo com a frente para "out" (o Godot desenha a face da frente no sentido horário)
func _tri(p: Array, n: Array, uv: Array, out: Vector3) -> void:
	var o := [0, 1, 2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) > 0.0:
		o = [0, 2, 1]
	for k in o:
		st.set_normal(n[k])
		st.set_uv(uv[k])
		st.add_vertex(p[k])

func _quad(p: Array, n: Array, uv: Array, out: Vector3) -> void:
	_tri([p[0], p[1], p[2]], [n[0], n[1], n[2]], [uv[0], uv[1], uv[2]], out)
	_tri([p[0], p[2], p[3]], [n[0], n[2], n[3]], [uv[0], uv[2], uv[3]], out)

## volta (u para a direita vista de fora): ângulo a -> (cos a, -sin a) no plano xz
static func _dir(a: float) -> Vector3:
	return Vector3(cos(a), 0.0, -sin(a))

## sólido de revolução do perfil P = [[r, y, quina], ...] (de baixo/dentro, por fora, até em cima/dentro).
## uvf(s 0..1 na volta, y) -> UV
func _lathe(P: Array, seg: int, uvf: Callable) -> void:
	var sn := []                                  # normal (r, y) de cada trecho
	for i in P.size() - 1:
		var d := Vector2(P[i + 1][0] - P[i][0], P[i + 1][1] - P[i][1])
		sn.append(Vector2(d.y, -d.x).normalized())
	for i in P.size() - 1:
		var na: Vector2 = sn[i]
		var nb: Vector2 = sn[i]
		if i > 0 and not P[i][2]:
			na = (sn[i - 1] + sn[i]).normalized()
		if i < P.size() - 2 and not P[i + 1][2]:
			nb = (sn[i] + sn[i + 1]).normalized()
		var ra: float = P[i][0]
		var ya: float = P[i][1]
		var rb: float = P[i + 1][0]
		var yb: float = P[i + 1][1]
		var si: Vector2 = sn[i]
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var d0 := _dir(a0)
			var d1 := _dir(a1)
			var pa0: Vector3 = d0 * ra + Vector3(0, ya, 0)
			var pa1: Vector3 = d1 * ra + Vector3(0, ya, 0)
			var pb1: Vector3 = d1 * rb + Vector3(0, yb, 0)
			var pb0: Vector3 = d0 * rb + Vector3(0, yb, 0)
			var n0a: Vector3 = (d0 * na.x + Vector3(0, na.y, 0)).normalized()
			var n1a: Vector3 = (d1 * na.x + Vector3(0, na.y, 0)).normalized()
			var n1b: Vector3 = (d1 * nb.x + Vector3(0, nb.y, 0)).normalized()
			var n0b: Vector3 = (d0 * nb.x + Vector3(0, nb.y, 0)).normalized()
			var out: Vector3 = (d0 + d1) * 0.5 * si.x + Vector3(0, si.y, 0)
			_quad([pa0, pa1, pb1, pb0], [n0a, n1a, n1b, n0b],
				[uvf.call(float(s) / seg, ya), uvf.call(float(s + 1) / seg, ya),
				uvf.call(float(s + 1) / seg, yb), uvf.call(float(s) / seg, yb)], out)

## disco plano (tampa, fundo, topo da espoleta) de raio r na altura y, virado para cima (up) ou para baixo
func _disco(r: float, y: float, up: bool, seg: int, c: Vector2, ruv: float, r_uv: float) -> void:
	var nrm := Vector3.UP if up else Vector3.DOWN
	var mid := Vector3(0, y, 0)
	for s in seg:
		var d0 := _dir(TAU * s / seg)
		var d1 := _dir(TAU * (s + 1) / seg)
		var p0 := mid + d0 * r
		var p1 := mid + d1 * r
		var uvm := c
		var uv0 := c + Vector2(p0.x, p0.z) / r_uv * ruv
		var uv1 := c + Vector2(p1.x, p1.z) / r_uv * ruv
		_tri([mid, p0, p1], [nrm, nrm, nrm], [uvm, uv0, uv1], nrm)

func _lata() -> void:
	var P := [
		[R_TOP, HB, true],
		[R - 0.0008, 0.0, true],
		[R + 0.0008, 0.0005, false],
		[RB, 0.0022, false],
		[R + 0.0008, 0.0040, false],
		[R, 0.0052, false],
		[R, H - 0.0052, false],
		[R + 0.0008, H - 0.0040, false],
		[RB, H - 0.0022, false],
		[R + 0.0008, H - 0.0005, false],
		[R - 0.0008, H, true],
		[R_TOP, HT, true],
	]
	_lathe(P, SEG, func(u: float, y: float) -> Vector2: return Vector2(u, clampf((H - y) / H, 0.0, 1.0) * BODY_V))
	_disco(R_TOP, HT, true, SEG, TOP_C, TOP_RUV, R_TOP)
	_disco(R_TOP, HB, false, SEG, BOT_C, BOT_RUV, R_TOP)

func _espoleta() -> void:
	var y := HT
	var P := [
		[0.0136, y - 0.0004, true],
		[0.0136, y + 0.0030, false],
		[0.0128, y + 0.0040, true],
		[0.0096, y + 0.0045, true],
		[0.0096, y + 0.0055, true],
		[0.0099, y + 0.0060, false],
		[0.0099, y + 0.0212, true],
		[0.0103, y + 0.0216, true],
		[0.0103, y + 0.0244, true],
		[0.0094, y + 0.0255, false],
		[0.0080, y + FUZE_H, true],
	]
	_lathe(P, SEG_F, func(u: float, yy: float) -> Vector2:
		return Vector2(FUZE.position.x + u * FUZE.size.x, FUZE.position.y + clampf((yy - HT) / FUZE_H, 0.0, 1.0) * FUZE.size.y))
	_disco(0.0080, y + FUZE_H, true, SEG_F, CAP_C, CAP_RUV, 0.0080)
	# orelhas da alavanca (dobradiça em volta do pino), dos dois lados
	for sz in [-1.0, 1.0]:
		_caixa(Vector3(0.0111, y + 0.0158, sz * 0.0058), Vector3(0.0030, 0.0056, 0.0009))

## caixa (orelhas): centro e meias-medidas, textura de aço liso
func _caixa(c: Vector3, h: Vector3) -> void:
	var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for i in 3:
		for sg in [-1.0, 1.0]:
			var n: Vector3 = ax[i] * sg
			var a: Vector3 = ax[(i + 1) % 3]
			var b: Vector3 = ax[(i + 2) % 3]
			var fc: Vector3 = c + n * h[i]
			var ea: Vector3 = a * h[(i + 1) % 3]
			var eb: Vector3 = b * h[(i + 2) % 3]
			var q := [fc - ea - eb, fc + ea - eb, fc + ea + eb, fc - ea + eb]
			var uv := [RING.position + RING.size * Vector2(0.1, 0.1), RING.position + RING.size * Vector2(0.3, 0.1),
				RING.position + RING.size * Vector2(0.3, 0.3), RING.position + RING.size * Vector2(0.1, 0.3)]
			_quad(q, [n, n, n, n], uv, n)

## alavanca: tira de chapa que deita em cima da espoleta, desce do lado +x e acompanha a lateral da lata
func _alavanca() -> void:
	var y := HT
	var K := [
		Vector2(-0.0072, y + FUZE_H + 0.0008), Vector2(0.0000, y + FUZE_H + 0.0015), Vector2(0.0072, y + FUZE_H + 0.0011),
		Vector2(0.0110, y + FUZE_H - 0.0008), Vector2(0.0121, y + FUZE_H - 0.0045), Vector2(0.0122, y + 0.0140),
		Vector2(0.0132, y + 0.0086), Vector2(0.0176, y + 0.0056), Vector2(0.0262, y + 0.0036),
		Vector2(0.0336, y + 0.0019), Vector2(0.0369, y - 0.0010), Vector2(0.0373, y - 0.0062),
		Vector2(0.0366, y - 0.0160), Vector2(0.0361, y - 0.0420),
	]
	# Catmull-Rom: 4 pedaços por trecho
	var pts: Array[Vector2] = []
	for i in K.size() - 1:
		var p0: Vector2 = K[maxi(i - 1, 0)]
		var p1: Vector2 = K[i]
		var p2: Vector2 = K[i + 1]
		var p3: Vector2 = K[mini(i + 2, K.size() - 1)]
		for k in 4:
			var t := k / 4.0
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	pts.append(K[K.size() - 1])
	var L := [0.0]
	for i in range(1, pts.size()):
		L.append(L[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total: float = L[L.size() - 1]
	var T := 0.0010
	var rows := []                                  # [fora_esq, fora_dir, dentro_esq, dentro_dir, normal, u]
	for i in pts.size():
		var tg: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var nv := Vector2(-tg.y, tg.x)                 # para fora (cima / +x)
		var f: float = L[i] / total
		var w := lerpf(0.0094, 0.0128, ss(0.45, 0.75, f)) * 0.5
		var c := pts[i]
		var o := Vector3(c.x + nv.x * T * 0.5, c.y + nv.y * T * 0.5, 0)
		var n_in := Vector3(c.x - nv.x * T * 0.5, c.y - nv.y * T * 0.5, 0)
		rows.append([o + Vector3(0, 0, -w), o + Vector3(0, 0, w), n_in + Vector3(0, 0, -w), n_in + Vector3(0, 0, w),
			Vector3(nv.x, nv.y, 0), SPOON.position.x + f * SPOON.size.x])
	var v0 := SPOON.position.y + 0.004
	var v1 := SPOON.end.y - 0.004
	for i in rows.size() - 1:
		var A: Array = rows[i]
		var B: Array = rows[i + 1]
		var na: Vector3 = A[4]
		var nb: Vector3 = B[4]
		# face de fora, de dentro e as duas beiradas
		_quad([A[0], A[1], B[1], B[0]], [na, na, nb, nb], [Vector2(A[5], v0), Vector2(A[5], v1), Vector2(B[5], v1), Vector2(B[5], v0)], (na + nb))
		_quad([A[2], A[3], B[3], B[2]], [-na, -na, -nb, -nb], [Vector2(A[5], v0), Vector2(A[5], v1), Vector2(B[5], v1), Vector2(B[5], v0)], -(na + nb))
		var sz := Vector3(0, 0, -1)
		_quad([A[0], A[2], B[2], B[0]], [sz, sz, sz, sz], [Vector2(A[5], SPOON.position.y), Vector2(A[5], SPOON.position.y + 0.002),
			Vector2(B[5], SPOON.position.y + 0.002), Vector2(B[5], SPOON.position.y)], sz)
		_quad([A[1], A[3], B[3], B[1]], [-sz, -sz, -sz, -sz], [Vector2(A[5], SPOON.end.y), Vector2(A[5], SPOON.end.y - 0.002),
			Vector2(B[5], SPOON.end.y - 0.002), Vector2(B[5], SPOON.end.y)], -sz)
	# pontas
	for e in [[rows[0], -1.0], [rows[rows.size() - 1], 1.0]]:
		var r: Array = e[0]
		var tg: Vector3 = ((r[0] + r[1]) * 0.5 - (r[2] + r[3]) * 0.5).cross(Vector3(0, 0, 1)).normalized() * float(e[1])
		if e[1] < 0.0:
			tg = Vector3(-1, 0, 0)
		var u: float = r[5]
		_quad([r[0], r[1], r[3], r[2]], [tg, tg, tg, tg], [Vector2(u, v0), Vector2(u, v1), Vector2(u, v1), Vector2(u, v0)], tg)

static func ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## tubo reto de a até b (raio r), textura de aço
func _tubo(a: Vector3, b: Vector3, r: float, seg: int) -> void:
	var ax := (b - a).normalized()
	var p := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var q := ax.cross(p)
	for s in seg:
		var a0 := TAU * s / seg
		var a1 := TAU * (s + 1) / seg
		var d0 := p * cos(a0) + q * sin(a0)
		var d1 := p * cos(a1) + q * sin(a1)
		var uv0 := RING.position + RING.size * Vector2(float(s) / seg, 0.6)
		var uv1 := RING.position + RING.size * Vector2(float(s + 1) / seg, 0.6)
		_quad([a + d0 * r, a + d1 * r, b + d1 * r, b + d0 * r], [d0, d1, d1, d0], [uv0, uv1, uv1 + Vector2(0, 0.05), uv0 + Vector2(0, 0.05)], (d0 + d1))
	for e in [[a, -ax], [b, ax]]:
		var c: Vector3 = e[0]
		var n: Vector3 = e[1]
		for s in seg:
			var d0 := p * cos(TAU * s / seg)
			var d1 := p * cos(TAU * (s + 1) / seg)
			d0 += q * sin(TAU * s / seg)
			d1 += q * sin(TAU * (s + 1) / seg)
			var uvc := RING.position + RING.size * 0.5
			_tri([c, c + d0 * r, c + d1 * r], [n, n, n], [uvc, uvc, uvc], n)

## pino (atravessa as orelhas) com a ponta dobrada e a argola de puxar, pendurada do lado -z
func _pino_argola() -> void:
	var y := HT + 0.0160
	var x := 0.0111
	var a := Vector3(x, y, -0.0082)
	var b := Vector3(x, y, 0.0090)
	_tubo(a, b, 0.0010, 10)
	_tubo(b, b + Vector3(0.0022, -0.0030, 0.0018), 0.0009, 8)
	# argola: no plano yz, pendurada 30 graus para baixo
	var RR := 0.0090
	var rr := 0.0010
	var ang := deg_to_rad(30.0)
	var c := a + Vector3(0, -sin(ang), -cos(ang)) * RR
	var SA := 28
	var SB := 8
	for i in SA:
		for j in SB:
			var pts := []
			var nrs := []
			var uvs := []
			for k in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var t: float = TAU * float(k[0]) / SA
				var s: float = TAU * float(k[1]) / SB
				var rd := Vector3(0, cos(t), sin(t))          # do centro da argola para fora, no plano yz
				var n := rd * cos(s) + Vector3(sin(s), 0, 0)
				pts.append(c + rd * RR + n * rr)
				nrs.append(n)
				uvs.append(RING.position + RING.size * Vector2(0.1 + 0.8 * float(k[0]) / SA, 0.7 + 0.25 * float(k[1]) / SB))
			_quad(pts, nrs, uvs, (nrs[0] + nrs[2]))
