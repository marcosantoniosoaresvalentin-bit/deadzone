## Física leve do cabelo e das tiras da calça (ossos DZH* e DZT* da personagem feminina).
## Cada mecha/tira é uma corrente de 3 pontos: a raiz segue a animação e os outros dois são
## partículas (inércia, gravidade, vento, mola que volta para a forma original e colisão simples).
## Só simula perto da câmera; longe, os ossos ficam na pose da animação.
extends SkeletonModifier3D

const NEAR := 28.0           # metros até a câmera para simular

var chains: Array = []       # [{b, p, pp, cfg, col}]
var _t0 := 0
var _sleep := true
var _head := -1
var _legs := {}

static var _wt := 0.0        # relógio do vento (compartilhado: o vento é o mesmo para todos)
static var _wframe := -1

const HAIR := {"stiff": 9.0, "damp": 0.86, "grav": 2.5, "wind": 1.8, "maxa": 0.6, "follow": 0.35}
const STRAP := {"stiff": 7.0, "damp": 0.88, "grav": 9.8, "wind": 2.2, "maxa": 0.45, "follow": 0.65}

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_head = sk.find_bone("Head")
	_legs = {"L": [sk.find_bone("LeftUpLeg"), sk.find_bone("LeftLeg")], "R": [sk.find_bone("RightUpLeg"), sk.find_bone("RightLeg")]}
	for pre in ["DZH", "DZT"]:
		var k := 0
		while true:
			var b0 := sk.find_bone("%s%d_0" % [pre, k])
			if b0 < 0:
				break
			var b := [b0, sk.find_bone("%s%d_1" % [pre, k]), sk.find_bone("%s%d_2" % [pre, k])]
			var cfg: Dictionary = HAIR if pre == "DZH" else STRAP
			var colb := []
			if pre == "DZT":
				var par := sk.get_bone_parent(b0)
				colb = _legs["L"] if par == _legs["L"][0] else _legs["R"]
			chains.append({"b": b, "p": [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], "pp": [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO],
				"cfg": cfg, "col": colb, "ph": randf() * TAU, "tl": [Vector3.INF, Vector3.INF, Vector3.INF]})
			k += 1

func _wind(dt: float) -> Vector3:
	var f := Engine.get_process_frames()
	if f != _wframe:
		_wframe = f
		_wt += dt
	var t := _wt
	var d := Vector3(sin(t * 0.13), 0.0, cos(t * 0.11)).normalized()
	var g := 0.55 + 0.45 * sin(t * 0.9) + 0.25 * sin(t * 2.3 + 1.0) + 0.15 * sin(t * 5.1)
	return d * maxf(g, 0.0) * 2.2

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or chains.is_empty():
		return
	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _t0) / 1000000.0, 0.0, 0.05) if _t0 > 0 else 0.016
	_t0 = now
	var gt := sk.global_transform
	var cam := sk.get_viewport().get_camera_3d() if sk.is_inside_tree() else null
	if cam and cam.global_position.distance_to(gt.origin) > NEAR:
		_sleep = true
		return
	var gti := gt.affine_inverse()
	var wind := _wind(dt)
	var reset := _sleep
	_sleep = false
	var hc := Vector3.ZERO
	if _head >= 0:
		var ho := gt * sk.get_bone_global_pose(_head).origin
		var no := gt * sk.get_bone_global_pose(sk.get_bone_parent(_head)).origin
		hc = ho + (ho - no).normalized() * 0.075
	for ch in chains:
		var b: Array = ch.b
		var cfg: Dictionary = ch.cfg
		var p: Array = ch.p
		var pp: Array = ch.pp
		var T := [gt * sk.get_bone_global_pose(b[0]).origin, gt * sk.get_bone_global_pose(b[1]).origin, gt * sk.get_bone_global_pose(b[2]).origin]
		var l1: float = (T[1] - T[0]).length()
		var l2: float = (T[2] - T[1]).length()
		if reset or l1 < 0.0001:
			for i in 3:
				p[i] = T[i]
				pp[i] = T[i]
				ch.tl[i] = T[i]
			continue
		p[0] = T[0]
		# parte do movimento do corpo é herdada (tecido/cabelo presos não ficam totalmente para trás)
		var tl: Array = ch.tl
		for i in [1, 2]:
			if tl[i] != Vector3.INF:
				var mv: Vector3 = (T[i] - tl[i]) * float(cfg.follow)
				p[i] += mv
				pp[i] += mv
			tl[i] = T[i]
		var acc: Vector3 = Vector3(0, -cfg.grav, 0) + wind * cfg.wind * (0.8 + 0.4 * sin(_wt * 3.7 + float(ch.ph)))
		var k := 1.0 - exp(-float(cfg.stiff) * dt)
		for i in [1, 2]:
			var v: Vector3 = (p[i] - pp[i]) * float(cfg.damp)
			pp[i] = p[i]
			p[i] = p[i] + v + acc * dt * dt
			p[i] = p[i].lerp(T[i], k)
		# comprimento fixo e ângulo máximo em relação à pose animada
		p[1] = _limit(T[0], T[1] - T[0], p[1], l1, cfg.maxa)
		p[2] = _limit(p[1], T[2] - T[1], p[2], l2, cfg.maxa)
		# colisão: cabelo não entra na cabeça; tira não entra na coxa
		if ch.col.is_empty():
			if _head >= 0:
				for i in [1, 2]:
					var r := 0.1
					var d: Vector3 = p[i] - hc
					if d.length() < r:
						p[i] = hc + d.normalized() * r
		else:
			var a := gt * sk.get_bone_global_pose(ch.col[0]).origin
			var c := gt * sk.get_bone_global_pose(ch.col[1]).origin
			for i in [1, 2]:
				var ab := c - a
				var t := clampf((p[i] - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var q := a + ab * t
				var d: Vector3 = p[i] - q
				var rr := 0.085
				if d.length() < rr:
					p[i] = q + d.normalized() * rr
			p[1] = _limit(T[0], T[1] - T[0], p[1], l1, cfg.maxa)
			p[2] = _limit(p[1], T[2] - T[1], p[2], l2, cfg.maxa)
		# gira os ossos para apontarem para as partículas (espaço do esqueleto)
		for s in 2:
			var g := sk.get_bone_global_pose(b[s])
			var gc := sk.get_bone_global_pose(b[s + 1])
			var rest: Vector3 = gc.origin - g.origin
			var want: Vector3 = gti * p[s + 1] - g.origin
			if rest.length_squared() < 1e-10 or want.length_squared() < 1e-10:
				continue
			var q := Quaternion(rest.normalized(), want.normalized())
			sk.set_bone_global_pose(b[s], Transform3D(Basis(q) * g.basis, g.origin))

## mantém o ponto a distância L de o, sem passar de maxa radianos da direção de repouso
func _limit(o: Vector3, rest: Vector3, x: Vector3, L: float, maxa: float) -> Vector3:
	var d := x - o
	if d.length_squared() < 1e-12:
		return o + rest.normalized() * L
	var rn := rest.normalized()
	var dn := d.normalized()
	var a := rn.angle_to(dn)
	if a > maxa:
		var ax := rn.cross(dn)
		if ax.length_squared() < 1e-12:
			ax = rn.cross(Vector3.UP if absf(rn.y) < 0.9 else Vector3.RIGHT)
		dn = rn.rotated(ax.normalized(), maxa)
	return o + dn * L
