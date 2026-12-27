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
var _neck := -1
var _spine2 := -1
var _omb := [-1, -1, -1, -1]     # LeftShoulder, LeftArm, RightShoulder, RightArm
var _cot := [-1, -1, -1, -1]     # LeftForeArm, RightForeArm (cotovelos), LeftHand, RightHand (pulsos)
var _legs := {}

static var _wt := 0.0        # relógio do vento (compartilhado: o vento é o mesmo para todos)
static var _wframe := -1

const HAIR := {"stiff": 9.0, "damp": 0.86, "grav": 2.5, "wind": 1.8, "maxa": 0.6, "follow": 0.35}
## cabelo da personagem nova (modelo de mola, igual em qualquer FPS): cada ponto tem inércia de verdade (continua
## andando quando a cabeça para ou vira), mola "w" (rad/s) puxando para a pose da animação, amortecimento "c" (1/s) do
## balanço em relação à cabeça e arrasto do ar "ar" (o cabelo vai um pouco para trás correndo).
## Rabo de cavalo (DZH0): balança bem ao correr, parar e virar; mechas da frente (DZH1, DZH2): mais firmes e com ângulo
## menor, para não entrarem no rosto
const HAIR_RABO := {"w": 11.0, "c": 3.2, "grav": 1.5, "ar": 0.6, "wind": 1.8, "maxa": 0.8}
const HAIR_MECHA := {"w": 15.0, "c": 5.5, "grav": 1.0, "ar": 0.4, "wind": 1.2, "maxa": 0.45}
## colisão do cabelo (metros): esfera da cabeça, pescoço (Neck -> Head), alto das costas (Spine2 -> Neck) e ombros
## (Shoulder -> Arm, para as mechas não entrarem no trapézio). Só o rabo de cavalo tem também o "piso" das costas:
## deitada de bruços ou olhando para cima ele encosta na blusa e fica D_COSTAS atrás da linha da coluna. Os raios já
## contam a grossura do cabelo e a blusa inicial (solta, ~3 cm das costas). A ponta da malha passa um pouco do último
## ponto (TIP_EXT)
const R_PESCOCO := 0.08
const R_PESCOCO_RABO := 0.096
const R_COSTAS := 0.1
const R_OMBRO := 0.09
const R_BRACO := 0.08             # braço (ombro -> cotovelo) com a manga: o braço levantado empurra o cabelo
const R_ANTEBRACO := 0.07         # antebraço (cotovelo -> pulso): braço passando na frente do rosto
const D_COSTAS_BAIXO := 0.147     # até 66% da coluna (meio das costas)
const D_COSTAS_ALTO := 0.118      # na base do pescoço; some até 30% acima dela
const TIP_EXT := 0.005
const STRAP := {"stiff": 7.0, "damp": 0.88, "grav": 9.8, "wind": 2.2, "maxa": 0.45, "follow": 0.65}

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_head = sk.find_bone("Head")
	_neck = sk.find_bone("Neck")
	_spine2 = sk.find_bone("Spine2")
	_omb = [sk.find_bone("LeftShoulder"), sk.find_bone("LeftArm"), sk.find_bone("RightShoulder"), sk.find_bone("RightArm")]
	_cot = [sk.find_bone("LeftForeArm"), sk.find_bone("RightForeArm"), sk.find_bone("LeftHand"), sk.find_bone("RightHand")]
	_legs = {"L": [sk.find_bone("LeftUpLeg"), sk.find_bone("LeftLeg")], "R": [sk.find_bone("RightUpLeg"), sk.find_bone("RightLeg")]}
	for pre in ["DZH", "DZT"]:
		var k := 0
		while true:
			var b0 := sk.find_bone("%s%d_0" % [pre, k])
			if b0 < 0:
				break
			var b := [b0, sk.find_bone("%s%d_1" % [pre, k]), sk.find_bone("%s%d_2" % [pre, k])]
			var cfg: Dictionary = STRAP
			var rabo := false
			if pre == "DZH":
				var c3 := sk.find_bone("DZH0_0") >= 0 and sk.find_bone("DZH2_0") >= 0
				cfg = HAIR if not c3 else (HAIR_RABO if k == 0 else HAIR_MECHA)
				rabo = c3 and k == 0
			var colb := []
			if pre == "DZT":
				var par := sk.get_bone_parent(b0)
				colb = _legs["L"] if par == _legs["L"][0] else _legs["R"]
			chains.append({"b": b, "p": [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], "pp": [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO],
				"cfg": cfg, "col": colb, "ph": randf() * TAU, "tl": [Vector3.INF, Vector3.INF, Vector3.INF], "rabo": rabo})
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
	# chamado de novo no mesmo instante (o esqueleto refeito duas vezes no quadro): só repõe os ossos, sem andar a física
	var anda := dt >= 0.0005 or _t0 == 0
	if anda:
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
	var cp := {}
	if _head >= 0:
		var ho := gt * sk.get_bone_global_pose(_head).origin
		var no := gt * sk.get_bone_global_pose(sk.get_bone_parent(_head)).origin
		cp = _corpo(sk, gt, ho + (ho - no).normalized() * 0.075)
	for ch in chains:
		var b: Array = ch.b
		var cfg: Dictionary = ch.cfg
		var p: Array = ch.p
		var pp: Array = ch.pp
		var T := [gt * sk.get_bone_global_pose(b[0]).origin, gt * sk.get_bone_global_pose(b[1]).origin, gt * sk.get_bone_global_pose(b[2]).origin]
		var l1: float = (T[1] - T[0]).length()
		var l2: float = (T[2] - T[1]).length()
		var tl: Array = ch.tl
		var mola: bool = cfg.has("w")
		if l1 < 0.0001:
			# cabeça encolhida (1ª pessoa): o cabelo some junto; quando ela volta, começa na pose da animação
			ch["rs"] = true
			continue
		# pulo grande da raiz (renasceu, entrou num veículo, boneco do saguão mudou de lugar): começa de novo
		var pulo: bool = mola and tl[0] != Vector3.INF and (T[0] - tl[0]).length_squared() > 0.25
		if reset or pulo or ch.get("rs", false):
			ch["rs"] = false
			for i in 3:
				p[i] = T[i]
				pp[i] = T[i]
				tl[i] = T[i]
			continue
		if not anda:
			pass
		elif mola:
			p[0] = T[0]
			tl[0] = T[0]
			var w2: float = float(cfg.w) * float(cfg.w)
			var dmp := exp(-float(cfg.c) * dt)
			var arr: float = float(cfg.ar) / maxf(dt, 0.001)
			var acc0: Vector3 = Vector3(0, -cfg.grav, 0) + wind * cfg.wind * (0.8 + 0.4 * sin(_wt * 3.7 + float(ch.ph)))
			for i in [1, 2]:
				var vt: Vector3 = (T[i] - tl[i]) if tl[i] != Vector3.INF else Vector3.ZERO
				tl[i] = T[i]
				# a velocidade própria continua (inércia); só a diferença para a da cabeça é amortecida
				var vv: Vector3 = p[i] - pp[i]
				vv = vt + (vv - vt) * dmp
				var pred: Vector3 = p[i] + vv
				var a: Vector3 = (T[i] - pred) * w2 + acc0 - vv * arr
				pp[i] = p[i]
				p[i] = pred + a * dt * dt
		else:
			p[0] = T[0]
			# parte do movimento do corpo é herdada (tecido/cabelo presos não ficam totalmente para trás)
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
		# colisão: cabelo não entra na cabeça, no pescoço, nas costas nem nos ombros; tira não entra na coxa
		if ch.col.is_empty():
			if _head >= 0:
				var rabo: bool = ch.get("rabo", false)
				_colide(p, cp, rabo)
				p[1] = _limit(T[0], T[1] - T[0], p[1], l1, cfg.maxa)
				p[2] = _limit(p[1], T[2] - T[1], p[2], l2, cfg.maxa)
				# a colisão tem a última palavra (o limite de ângulo podia puxar a ponta de volta para dentro;
				# os ossos só usam a direção, então um pouco a mais de comprimento não aparece)
				_colide(p, cp, rabo)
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

## pontos do corpo usados na colisão do cabelo (mundo), uma vez por quadro
func _corpo(sk: Skeleton3D, gt: Transform3D, hc: Vector3) -> Dictionary:
	var c := {"hc": hc}
	if _neck >= 0 and _spine2 >= 0:
		c["pn"] = gt * sk.get_bone_global_pose(_neck).origin
		c["ph"] = gt * sk.get_bone_global_pose(_head).origin
		c["ps"] = gt * sk.get_bone_global_pose(_spine2).origin
	if not _omb.has(-1):
		c["ls"] = gt * sk.get_bone_global_pose(_omb[0]).origin
		c["la"] = gt * sk.get_bone_global_pose(_omb[1]).origin
		c["rs"] = gt * sk.get_bone_global_pose(_omb[2]).origin
		c["ra"] = gt * sk.get_bone_global_pose(_omb[3]).origin
		if not _cot.has(-1):
			c["lc"] = gt * sk.get_bone_global_pose(_cot[0]).origin
			c["rc"] = gt * sk.get_bone_global_pose(_cot[1]).origin
			c["lp"] = gt * sk.get_bone_global_pose(_cot[2]).origin
			c["rp"] = gt * sk.get_bone_global_pose(_cot[3]).origin
		if c.has("pn"):
			var lat: Vector3 = c["ra"] - c["la"]
			var bk: Vector3 = lat.cross(c["pn"] - c["ps"])
			if lat.length_squared() > 1e-8 and bk.length_squared() > 1e-10:
				c["lat"] = lat.normalized()
				c["back"] = bk.normalized()      # para as costas, segue o tronco em qualquer pose
	return c

## empurra os pontos 1 e 2 de uma mecha para fora da cabeça, pescoço, costas e ombros (a ponta conta com TIP_EXT)
func _colide(p: Array, c: Dictionary, rabo: bool) -> void:
	if c.is_empty():
		return
	var hc: Vector3 = c["hc"]
	for i in [1, 2]:
		var ext := Vector3.ZERO
		if i == 2:
			var dd: Vector3 = p[2] - p[1]
			if dd.length_squared() > 1e-10:
				ext = dd.normalized() * TIP_EXT
		var y: Vector3 = p[i] + ext
		var d: Vector3 = y - hc
		if d.length() < 0.1 and d.length() > 1e-6:
			y = hc + d.normalized() * 0.1
		if c.has("pn"):
			y = _capsula(y, c["pn"], c["ph"], R_PESCOCO_RABO if rabo else R_PESCOCO)
			y = _capsula(y, c["ps"], c["pn"], R_COSTAS)
		if c.has("ls"):
			y = _capsula(y, c["ls"], c["la"], R_OMBRO)
			y = _capsula(y, c["rs"], c["ra"], R_OMBRO)
			if c.has("lc"):
				y = _capsula(y, c["la"], c["lc"], R_BRACO)
				y = _capsula(y, c["ra"], c["rc"], R_BRACO)
				y = _capsula(y, c["lc"], c["lp"], R_ANTEBRACO)
				y = _capsula(y, c["rc"], c["rp"], R_ANTEBRACO)
		if rabo and c.has("back"):
			y = _costas(y, c)
		p[i] = y - ext

## rabo encostado nas costas: atrás da coluna (entre Spine2 e Neck) fica pelo menos D_COSTAS para trás.
## Só age em quem já está atrás da linha da coluna e na largura dos ombros (nunca puxa nada da frente para trás)
func _costas(x: Vector3, c: Dictionary) -> Vector3:
	var a: Vector3 = c["ps"]
	var ab: Vector3 = c["pn"] - a
	var l2 := ab.length_squared()
	if l2 < 1e-8:
		return x
	var t := (x - a).dot(ab) / l2
	if t < 0.0 or t >= 1.3:
		return x
	var o: Vector3 = x - (a + ab * t)
	var lat: Vector3 = c["lat"]
	if absf(o.dot(lat)) > 0.14:
		return x
	var bk: Vector3 = c["back"]
	var ob: float = o.dot(bk)
	var dmin := lerpf(D_COSTAS_BAIXO, D_COSTAS_ALTO, clampf((t - 0.66) / 0.34, 0.0, 1.0))
	if t > 1.0:
		dmin *= 1.0 - (t - 1.0) / 0.3      # acima da base do pescoço o piso some aos poucos (sem pulo)
	if ob <= 0.0 or ob >= dmin:
		return x
	return x + bk * (dmin - ob)

## empurra o ponto x para fora da cápsula a-b de raio r
func _capsula(x: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-10:
		return x
	var t := clampf((x - a).dot(ab) / l2, 0.0, 1.0)
	var q := a + ab * t
	var d := x - q
	var dl := d.length()
	if dl >= r or dl < 1e-6:
		return x
	return q + d / dl * r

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
