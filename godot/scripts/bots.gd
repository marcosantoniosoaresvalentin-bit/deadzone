## Bots de teste: andam e correm pelo mapa (sem física: seguem a altura do chão), com as mesmas animações.
## Longe da câmera não são desenhados (economiza).
class_name DZBots
extends Node3D

var world: Node3D
var center := Vector2.ZERO
var list: Array = []

func spawn(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k in n:
		var b := DZChar.make()
		add_child(b)
		var p := center + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
		b.position = Vector3(p.x, world.ground(p.x, p.y), p.y)
		for mi in b.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).visibility_range_end = 140.0
		var ap: AnimationPlayer = b.get_node_or_null("DZAnim")
		list.append({"n": b, "ap": ap, "t": Vector2.ZERO, "wait": rng.randf_range(0, 3), "run": rng.randf() < 0.5, "anim": ""})

func _process(dt: float) -> void:
	for b in list:
		var n: Node3D = b.n
		var p := Vector2(n.position.x, n.position.z)
		b.wait -= dt
		if b.wait > 0.0:
			_anim(b, "Idle")
			if b.ap:
				(b.ap as AnimationPlayer).speed_scale = 1.0
			continue
		if p.distance_to(b.t as Vector2) < 1.5 or b.t == Vector2.ZERO:
			b.t = center + Vector2(randf_range(-80, 80), randf_range(-80, 80))
			b.run = randf() < 0.6
			b.wait = randf_range(0.0, 2.0)
			continue
		var tgt: Vector2 = b.t
		var d: Vector2 = (tgt - p).normalized()
		var sp: float = 5.5 if b.run else 1.8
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
		(b.ap as AnimationPlayer).play(a, 0.2)
