## Bots de teste: saltam do avião junto com você (cada um na sua hora), caem de barriga, abrem o
## paraquedas e pousam espalhados perto do caminho do avião; depois andam e correm pelo mapa (sem física:
## seguem a altura do chão), com as mesmas animações. Longe da câmera não são desenhados (economiza).
class_name DZBots
extends Node3D

const DZChute = preload("res://scripts/chute.gd")
const DZSteps = preload("res://scripts/steps.gd")
const CHUTE_COLORS := [[Color(0.16, 0.44, 0.82), Color(0.95, 0.95, 0.95)], [Color(0.85, 0.16, 0.14), Color(0.12, 0.12, 0.13)],
	[Color(0.2, 0.62, 0.3), Color(0.94, 0.92, 0.86)], [Color(0.95, 0.78, 0.2), Color(0.16, 0.16, 0.18)],
	[Color(0.55, 0.3, 0.75), Color(0.95, 0.95, 0.95)], [Color(0.91, 0.455, 0.176), Color(0.95, 0.95, 0.95)]]

var world: Node3D
var center := Vector2.ZERO
var list: Array = []
var drop                    # avião (partida começando nele)

func _make(rng: RandomNumberGenerator) -> Dictionary:
	var b := DZChar.make()
	add_child(b)
	for mi in b.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = 160.0
	var ap: AnimationPlayer = b.get_node_or_null("DZAnim")
	var d := {"n": b, "ap": ap, "t": Vector2.ZERO, "wait": rng.randf_range(0, 3), "run": rng.randf() < 0.5, "anim": "",
		"st": "ground", "home": center, "vy": 0.0, "chute": null, "open_h": 160.0, "tj": 0.0, "land": Vector2.ZERO, "gy": 0.0}
	list.append(d)
	return d

## bots já no chão (teste sem avião)
func spawn(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k in n:
		var d := _make(rng)
		var p := center + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
		(d.n as Node3D).position = Vector3(p.x, world.ground(p.x, p.y), p.y)

## bots dentro do avião: cada um salta numa hora sorteada e escolhe um lugar em terra perto do caminho
func spawn_in_plane(n: int, d) -> void:
	drop = d
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for k in n:
		var b := _make(rng)
		b.st = "plane"
		(b.n as Node3D).visible = false
		var tj := 0.0
		for tries in 20:
			tj = rng.randf_range(0.08, 0.85)
			var tt: float = tj * d.total
			var p: Vector3 = d.pos_at(tt)
			var side := Vector2(-d.dir.y, d.dir.x) * rng.randf_range(-260, 260)
			var fw: Vector2 = d.dir * rng.randf_range(20, 240)
			var land := Vector2(p.x, p.z) + side + fw
			if (DZSteps.code_at(land.x, land.y) & 15) != 12:
				b.tj = tt
				b.land = land
				break
		if b.land == Vector2.ZERO:
			b.tj = rng.randf_range(0.3, 0.6) * d.total
			var p2: Vector3 = d.pos_at(b.tj)
			b.land = Vector2(p2.x, p2.z)
		b.open_h = rng.randf_range(120.0, 220.0)
		b.home = b.land
		b.chute_col = CHUTE_COLORS[k % CHUTE_COLORS.size()]

func _process(dt: float) -> void:
	for b in list:
		match b.st:
			"plane":
				if drop == null or not is_instance_valid(drop):
					b.st = "ground"
					continue
				if drop.t >= b.tj:
					var n: Node3D = b.n
					n.visible = true
					n.position = drop.pos() - drop.forward() * 15.0 + Vector3(0, -4, 0)
					b.vy = -3.0
					b.st = "fall"
					b.gy = world.ground(b.land.x, b.land.y)
					_anim(b, "FreeFall")
			"fall":
				_fall(b, dt)
			"chute":
				_glide(b, dt)
			_:
				_walk(b, dt)

func _fall(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	var to: Vector2 = b.land - p
	var dist := to.length()
	var hs := minf(30.0, dist * 0.12) if dist > 1.0 else 0.0
	var v := to.normalized() * hs if dist > 1.0 else Vector2.ZERO
	b.vy = lerpf(b.vy, -(45.0 + 18.0 * clampf(hs / 30.0, 0.0, 1.0)), minf(1.0, dt * 1.6))
	n.position += Vector3(v.x, b.vy, v.y) * dt
	if dist > 2.0:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.y), minf(1.0, dt * 2.0))
	_anim(b, "FreeDive" if hs > 22.0 else "FreeFall")
	if n.position.y - b.gy < b.open_h:
		b.st = "chute"
		var c: Node3D = DZChute.new()
		c.scale = Vector3.ONE * 0.82
		add_child(c)
		c.colors(b.chute_col[0], b.chute_col[1])
		c.open(n.rotation.y)
		b.chute = c
		_anim(b, "ChuteHang")

func _glide(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	var to: Vector2 = b.land - p
	var dist := to.length()
	var v := to.normalized() * minf(10.0, dist * 0.4) if dist > 0.5 else Vector2.ZERO
	b.vy = lerpf(b.vy, -5.5, minf(1.0, dt * 2.6))
	n.position += Vector3(v.x, b.vy, v.y) * dt
	if v.length() > 0.5:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(v.x, v.y), minf(1.0, dt * 2.0))
	var side := clampf(angle_difference(n.rotation.y, atan2(to.x, to.y)) * 0.8, -1.0, 1.0) if dist > 2.0 else 0.0
	_anim(b, "ChuteL" if side < -0.5 else ("ChuteR" if side > 0.5 else "ChuteHang"))
	if b.chute:
		(b.chute as Node3D).call("update", dt, n.position + Vector3(0, 1.55, 0), n.rotation.y, side, 0.0)
	var gy: float = world.ground(n.position.x, n.position.z, n.position.y + 1.0)
	if n.position.y <= gy + 0.02:
		n.position.y = gy
		if b.chute:
			(b.chute as Node3D).call("collapse")
		b.st = "ground"
		b.wait = randf_range(0.5, 2.0)
		_anim(b, "Land")

func _walk(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	b.wait -= dt
	if b.wait > 0.0:
		if b.anim != "Land" or b.wait < 0.3:
			_anim(b, "Idle")
		if b.ap:
			(b.ap as AnimationPlayer).speed_scale = 1.0
		return
	if p.distance_to(b.t as Vector2) < 1.5 or b.t == Vector2.ZERO:
		b.t = (b.home as Vector2) + Vector2(randf_range(-80, 80), randf_range(-80, 80))
		b.run = randf() < 0.6
		b.wait = randf_range(0.0, 2.0)
		return
	var tgt: Vector2 = b.t
	var d: Vector2 = (tgt - p).normalized()
	var sp: float = 5.5 if b.run else 1.6
	p += d * sp * dt
	n.position = Vector3(p.x, world.ground(p.x, p.y, n.position.y + 2.0), p.y)
	n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), minf(1.0, dt * 8.0))
	_anim(b, "Run" if b.run else "Walk")
	if b.ap:
		(b.ap as AnimationPlayer).speed_scale = sp / (6.2 if b.run else 1.6)   # ritmo dos passos = velocidade

func _anim(b: Dictionary, a: String) -> void:
	if b.anim == a or b.ap == null:
		return
	b.anim = a
	if (b.ap as AnimationPlayer).has_animation(a):
		(b.ap as AnimationPlayer).speed_scale = 1.0
		(b.ap as AnimationPlayer).play(a, 0.3)
