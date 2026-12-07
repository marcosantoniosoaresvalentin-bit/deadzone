## Lata vazia do energético jogada no chão. Quica e rola com física de verdade; quem passa andando ou
## correndo perto chuta (o jogador, os bots e os jogadores online); carro, moto, helicóptero ou planador
## passando por cima amassa e arremessa (vehicles.gd avisa em crush()). Fica LIFE segundos e some
## encolhendo. No máximo MAX latas no mapa (a mais velha some antes).
extends RigidBody3D

const DZModels = preload("res://scripts/models.gd")
const SND_CHAO = preload("res://assets/sfx/armas/lata_chao.ogg")
const SND_AMASSAR = preload("res://assets/sfx/armas/lata_amassar.ogg")
const LIFE := 60.0
const MAX := 14
const R := 0.0394                # raio da lata (m)
const H := 0.167                 # altura (m)
const PEN := 0.009               # a física deixa afundar quase 1 cm: a forma é um pouco maior que o desenho
const KICK_R := 0.42             # do pé de quem passa até a lata (m)
static var all: Array = []
var main                         # a partida: jogador, bots, jogadores online
var thrower: Node3D = null       # quem jogou (não esbarra nela logo que sai da mão)
var _t := 0.0
var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _snd: AudioStreamPlayer3D
var _crushed := false
var _scale := Vector3.ONE        # escala do modelo (amassada muda)
var _vprev := Vector3.ZERO
var _snd_cd := 0.0
var _ro := 0                     # último atropelamento (ms)
var _cd := {}                    # quem chutou -> tempo até poder chutar de novo
var _seen := {}                  # posição e velocidade (suavizada) de bots e jogadores online perto

## furo aberto na tampa (o lacre puxado): mancha escura no lugar marcado na tampa
static func furo() -> MeshInstance3D:
	var f := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 14
	cm.rings = 1
	f.mesh = cm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.035, 0.03, 0.025)
	mt.roughness = 0.35
	f.material_override = mt
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.transform = Transform3D(Basis.from_scale(Vector3(0.0064, 0.0012, 0.0042)), Vector3(0, 0.1636, 0.0128))
	return f

func _ready() -> void:
	mass = 0.05
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.38
	pm.friction = 0.6
	physics_material_override = pm
	continuous_cd = true
	linear_damp = 0.3
	angular_damp = 1.0
	# ninguém tromba nela (o jogador e os carros passam); ela é que bate no chão, nas paredes e nas pessoas
	collision_layer = 0
	collision_mask = 1
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body)
	_shape = CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = R + PEN
	cy.height = H + PEN * 2.0
	_shape.shape = cy
	add_child(_shape)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = DZModels.item("energetico")
	_mesh.position = Vector3(0, -H * 0.5, 0)
	add_child(_mesh)
	_mesh.add_child(furo())
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 4.0
	_snd.max_distance = 45.0
	_snd.max_polyphony = 3
	add_child(_snd)
	if thrower is PhysicsBody3D:
		add_collision_exception_with(thrower)
		_cd["me"] = 0.6
	all.append(self)
	while all.size() > MAX:
		var o = all.pop_front()
		if is_instance_valid(o):
			o.queue_free()

func _exit_tree() -> void:
	all.erase(self)

func _physics_process(dt: float) -> void:
	_t += dt
	_snd_cd -= dt
	if thrower is PhysicsBody3D and _t > 0.5:
		remove_collision_exception_with(thrower)
		thrower = null
	if _t > LIFE or global_position.y < -60.0:
		# some encolhendo (1 s)
		var k := clampf((_t - LIFE) / 1.0, 0.0, 1.0)
		_mesh.scale = _scale * maxf(0.001, 1.0 - k)
		if k >= 1.0 or global_position.y < -60.0:
			queue_free()
		return
	_kicks(dt)
	_vprev = linear_velocity

# ---------------- chutes ----------------
func _kicks(dt: float) -> void:
	for k in _cd.keys():
		_cd[k] = float(_cd[k]) - dt
		if float(_cd[k]) <= 0.0:
			_cd.erase(k)
	if main == null:
		return
	var p := global_position
	var pl = main.get("player")
	if pl and not pl.dead and pl.veh == null:
		_foot("me", pl.global_position, pl.velocity)
	var bt = main.get("bots")
	if bt:
		for b in bt.list:
			if b.dead:
				continue
			var n: Node3D = b.n
			_near("b%d" % int(b.i), n.global_position, p, dt)
	var mn = main.get("mnet")
	if mn:
		for dct in [mn.get("peers"), mn.get("foes")]:
			if dct == null:
				continue
			for pid in dct:
				var e: Dictionary = dct[pid]
				if e.get("dead", false) or int(e.get("vh", -1)) >= 0:
					continue
				var md = e.get("model")
				if md is Node3D and is_instance_valid(md):
					_near("p" + str(pid), (md as Node3D).global_position, p, dt)

## bots e jogadores online: a velocidade sai da posição de um quadro para o outro (suavizada)
func _near(id: String, at: Vector3, p: Vector3, dt: float) -> void:
	if absf(at.x - p.x) > 2.5 or absf(at.z - p.z) > 2.5 or absf(at.y - p.y) > 2.5:
		_seen.erase(id)
		return
	var v := Vector3.ZERO
	if _seen.has(id):
		var s: Array = _seen[id]
		v = (s[1] as Vector3).lerp((at - (s[0] as Vector3)) / maxf(dt, 0.001), 0.35)
	_seen[id] = [at, v]
	_foot(id, at, v)

## pé de alguém perto: andando/correndo na direção dela chuta; parado em cima só empurra para fora
func _foot(id: String, fp: Vector3, v: Vector3) -> void:
	var p := global_position
	var dy := p.y - fp.y
	if dy < -0.5 or dy > 0.9:
		return
	var d := Vector3(p.x - fp.x, 0, p.z - fp.z)
	var dist := d.length()
	if dist > KICK_R or _cd.has(id):
		return
	var dn := d / dist if dist > 0.01 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var hv := Vector3(v.x, 0, v.z)
	var sp := hv.length()
	if sp < 0.7 or hv.normalized().dot(dn) < -0.25:
		if dist < 0.24:
			sleeping = false
			linear_velocity += dn * 0.5
			_cd[id] = 0.25
		return
	# chute: vai para a frente de quem passa e um pouco para o lado em que ela estava
	var dir := (hv / sp * 0.75 + dn * 0.45).normalized()
	var spd := clampf(sp * randf_range(0.75, 1.2), 1.2, 6.5)
	sleeping = false
	linear_velocity = dir * spd + Vector3.UP * randf_range(0.6, 1.6) * clampf(sp / 4.0, 0.35, 1.1)
	angular_velocity = dir.cross(Vector3.UP) * -spd * 5.0 + Vector3(randf_range(-4, 4), randf_range(-6, 6), randf_range(-4, 4))
	_cd[id] = 0.45
	_clank(clampf(spd / 5.0, 0.35, 1.0))

# ---------------- veículo por cima ----------------
## chamado por vehicles.crush() a cada quadro de cada veículo andando: "inside" diz se um ponto está embaixo
## ou dentro dele; sv é a velocidade do veículo
func run_over(src: Node3D, inside: Callable, sv: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _ro < 350 or global_position.distance_squared_to(src.global_position) > 30.0:
		return
	if not inside.call(global_position + Vector3(0, 0.45, 0)):
		return
	_ro = now
	if sv.length() > 2.0 and not _crushed:
		_crush()
	var lx := (src.global_transform.affine_inverse() * global_position).x
	var side := src.global_transform.basis.x * (signf(lx) if absf(lx) > 0.02 else (1.0 if randf() < 0.5 else -1.0))
	sleeping = false
	linear_velocity = sv * randf_range(0.5, 0.85) + side * randf_range(1.0, 2.5) + Vector3.UP * randf_range(1.2, 2.8)
	angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 16.0

## amassada: em pé achata de cima para baixo; deitada achata o lado de cima (vira uma lata chata)
func _crush() -> void:
	_crushed = true
	_snd.stream = SND_AMASSAR
	_snd.volume_db = -3.0
	_snd.pitch_scale = randf_range(0.9, 1.1)
	_snd.play()
	_snd_cd = 0.15
	var ax := global_transform.basis.orthonormalized().y
	if absf(ax.y) > 0.7:
		_scale = Vector3(1.15, 0.3, 1.15)
		_mesh.scale = _scale
		_mesh.position = Vector3(0, -H * 0.5 * 0.3, 0)
		var cy := CylinderShape3D.new()
		cy.radius = R * 1.12 + PEN
		cy.height = H * 0.3 + PEN * 2.0
		_shape.shape = cy
	else:
		var z := (Vector3.UP - ax * ax.y).normalized()
		global_transform = Transform3D(Basis(ax.cross(z).normalized(), ax, z), global_position)
		_scale = Vector3(1.28, 1.0, 0.28)
		_mesh.scale = _scale
		var bx := BoxShape3D.new()
		bx.size = Vector3(R * 2.56 + PEN * 2.0, H + PEN * 2.0, R * 0.56 + PEN * 2.0)
		_shape.shape = bx

# ---------------- som ----------------
func _on_body(_b: Node) -> void:
	var s := _vprev.length()
	if s > 0.9:
		_clank(clampf(s / 6.0, 0.12, 1.0))

func _clank(k: float) -> void:
	if _snd_cd > 0.0:
		return
	_snd_cd = 0.07
	_snd.stream = SND_CHAO
	_snd.volume_db = linear_to_db(k) - 5.0
	_snd.pitch_scale = randf_range(0.9, 1.15) * (0.8 if _crushed else 1.0)
	_snd.play()
