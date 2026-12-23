## Fogo do molotov no chão: manchas de chamas que seguem o terreno (uns 3,4 m em volta), chão queimado,
## fumaça escura, luz piscando e o chiado do fogo; quem pisa dentro (jogador, bots, outros jogadores
## online) se queima. Dura 9 s e a mancha queimada some devagar.
## Também: a chaminha no pano da garrafa (na mão e voando).
extends Node3D

const DIST = preload("res://scripts/distancias.gd")
const FIRE_R := 3.4            # raio do fogo no chão
const FIRE_T := 9.0            # quanto tempo o fogo dura
const FIRE_DPS := 12.0         # dano por segundo dentro do fogo

var player
var bots
var net
var from := ""                 # fogo do molotov de outro jogador (online): id de quem jogou; vazio = meu
var foe := false               # o de outro jogador queima o meu jogador (inimigo de verdade)
var spots: Array[Vector3] = []
var _t := 0.0
var _tick := 0.0
var _ps: Array[CPUParticles3D] = []
var _light: OmniLight3D
var _snd: AudioStreamPlayer3D
var _scorch: Array[MeshInstance3D] = []
# malhas, materiais e degradês do fogo feitos uma vez só e repartidos por todos os focos (antes cada foco criava os
# seus, sempre iguais: ~36 texturas, materiais e malhas no quadro em que o molotov cai)
static var _sc_mesh: PlaneMesh
static var _sc_mat: StandardMaterial3D
static var _fl_ramp: Gradient
static var _fl_quad: QuadMesh
static var _sm_quad: QuadMesh
static var _sm_ramp: Gradient

func start(at: Vector3, src: Node) -> void:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if src is CollisionObject3D:
		ex.append((src as CollisionObject3D).get_rid())
	if player:
		ex.append(player.get_rid())
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at - Vector3(0, 40, 0), 1, ex)
	var h := space.intersect_ray(q)
	var g: Vector3 = h.position if not h.is_empty() else at
	global_position = g
	var pts := [Vector2.ZERO]
	for i in 7:
		var a := TAU * float(i) / 7.0 + randf_range(-0.3, 0.3)
		pts.append(Vector2(cos(a), sin(a)) * randf_range(1.3, FIRE_R - 0.4))
	for i in 4:
		var a2 := randf() * TAU
		pts.append(Vector2(cos(a2), sin(a2)) * randf_range(0.5, 1.6))
	for p2 in pts:
		var top := g + Vector3(p2.x, 1.8, p2.y)
		var hh := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top - Vector3(0, 5.0, 0), 1, ex))
		if hh.is_empty():
			continue
		var sp: Vector3 = hh.position
		if absf(sp.y - g.y) > 1.6:
			continue
		spots.append(sp)
		_patch(sp, hh.normal)
	if DIST.luz_efeito():
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.55, 0.2)
		_light.omni_range = 9.0
		_light.light_energy = 2.4
		add_child(_light)
		_light.position = Vector3(0, 1.0, 0)
	_snd = AudioStreamPlayer3D.new()
	var st: AudioStream = load("res://assets/sfx/armas/fogo.wav")
	if st is AudioStreamWAV:
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(st as AudioStreamWAV).loop_end = (st as AudioStreamWAV).data.size() / 2
	_snd.stream = st
	_snd.unit_size = 7.0
	_snd.max_distance = 80.0
	_snd.volume_db = -2.0
	add_child(_snd)
	_snd.play()

func _patch(p: Vector3, n: Vector3) -> void:
	# chão queimado
	var sc := MeshInstance3D.new()
	sc.mesh = _scorch_mesh()
	sc.material_override = _scorch_mat()      # (desbota por foco em _process: sc.transparency, o material não muda)
	sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sc)
	var up := n.normalized() if n.length() > 0.5 else Vector3.UP
	sc.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)).rotated(up, randf() * TAU), p + up * 0.03)
	_scorch.append(sc)
	# chamas
	var ps := CPUParticles3D.new()
	ps.amount = 16
	ps.lifetime = 0.9
	ps.local_coords = false
	ps.direction = Vector3.UP
	ps.spread = 10.0
	ps.gravity = Vector3(0, 1.8, 0)
	ps.initial_velocity_min = 0.4
	ps.initial_velocity_max = 1.3
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = Vector3(0.6, 0.05, 0.6)
	ps.scale_amount_min = 0.45
	ps.scale_amount_max = 1.0
	ps.color_ramp = _flame_ramp()
	ps.mesh = _flame_quad()
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ps)
	ps.global_position = p + Vector3(0, 0.15, 0)
	_ps.append(ps)
	# fumaça escura
	var sm := CPUParticles3D.new()
	sm.amount = 4
	sm.lifetime = 2.6
	sm.local_coords = false
	sm.direction = Vector3.UP
	sm.spread = 15.0
	sm.gravity = Vector3(0.2, 0.9, 0)
	sm.initial_velocity_min = 0.6
	sm.initial_velocity_max = 1.2
	sm.scale_amount_min = 0.9
	sm.scale_amount_max = 1.6
	sm.color_ramp = _smoke_ramp()
	sm.mesh = _smoke_quad()                    # quad próprio da fumaça (mistura normal; o da chama soma a luz)
	add_child(sm)
	sm.global_position = p + Vector3(0, 1.0, 0)
	_ps.append(sm)

func _process(dt: float) -> void:
	_t += dt
	if _light:
		_light.light_energy = (2.0 + 0.6 * sin(_t * 23.0) + 0.4 * sin(_t * 37.0)) * clampf((FIRE_T + 1.0 - _t), 0.0, 1.0)
	if _t >= FIRE_T and _ps.size() > 0 and _ps[0].emitting:
		for ps in _ps:
			ps.emitting = false
		if _snd:
			var tw := _snd.create_tween()
			tw.tween_property(_snd, "volume_db", -40.0, 1.5)
	if _t >= FIRE_T + 12.0:
		queue_free()
		return
	if _t > FIRE_T:
		# a mancha queimada some devagar
		var k := clampf((FIRE_T + 12.0 - _t) / 8.0, 0.0, 1.0)
		for sc in _scorch:
			sc.transparency = 1.0 - k
		return
	_tick += dt
	if _tick < 0.25:
		return
	_tick -= 0.25
	var dmg := FIRE_DPS * 0.25
	if player and not player.dead and player.veh == null and _inside(player.global_position):
		if from == "":
			player.call("hurt", dmg, false, false, true)
		elif foe and net and net.has_method("nade_hit"):
			net.nade_hit(from, dmg, true, global_position)      # fogo de um inimigo: ele fica com o abate
	if bots:
		bots.cause = "molotov"
		for b in bots.list:
			if b.get("dead", false) or b.has("fl") or String(b.get("st", "")) in ["plane", "fall", "chute"]:
				continue
			if _inside((b.n as Node3D).global_position):
				bots.damage(b, dmg, false)
		bots.cause = ""
	# outros jogadores (online): o mesmo fogo queima lá, cada aparelho conta no próprio jogador

## pés dentro de alguma mancha de fogo
func _inside(feet: Vector3) -> bool:
	for sp in spots:
		if absf(feet.y - sp.y) < 1.4 and Vector2(feet.x - sp.x, feet.z - sp.z).length() < 1.25:
			return true
	return false

## chaminha no pano (na mão e voando)
static func flame(parent: Node3D, at: Vector3, k: float) -> Node3D:
	var n := Node3D.new()
	n.name = "chama"
	parent.add_child(n)
	n.position = at
	var ps := CPUParticles3D.new()
	ps.amount = 14
	ps.lifetime = 0.45
	ps.local_coords = false
	ps.direction = Vector3.UP
	ps.spread = 14.0
	ps.gravity = Vector3(0, 1.2, 0)
	ps.initial_velocity_min = 0.15 * k
	ps.initial_velocity_max = 0.45 * k
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 0.025 * k
	ps.scale_amount_min = 0.07 * k
	ps.scale_amount_max = 0.14 * k
	ps.color_ramp = _flame_ramp()
	ps.mesh = _flame_quad()
	n.add_child(ps)
	if DIST.luz_efeito():
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.25)
		l.light_energy = 0.9
		l.omni_range = 2.5
		n.add_child(l)
	return n

## (repartidos: ninguém pode mudar esses recursos depois de prontos)
static func _flame_ramp() -> Gradient:
	if _fl_ramp == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.95, 0.6, 0.95))
		g.set_color(1, Color(0.6, 0.1, 0.02, 0.0))
		g.add_point(0.3, Color(1.0, 0.65, 0.15, 0.9))
		g.add_point(0.7, Color(0.9, 0.3, 0.05, 0.55))
		_fl_ramp = g
	return _fl_ramp

static func _flame_quad() -> QuadMesh:
	if _fl_quad == null:
		_fl_quad = _quad_novo(BaseMaterial3D.BLEND_MODE_ADD)
	return _fl_quad

static func _smoke_quad() -> QuadMesh:
	if _sm_quad == null:
		_sm_quad = _quad_novo(BaseMaterial3D.BLEND_MODE_MIX)
	return _sm_quad

static func _smoke_ramp() -> Gradient:
	if _sm_ramp == null:
		var cr := Gradient.new()
		cr.set_color(0, Color(0.1, 0.09, 0.08, 0.0))
		cr.set_color(1, Color(0.25, 0.24, 0.23, 0.0))
		cr.add_point(0.2, Color(0.1, 0.09, 0.08, 0.5))
		_sm_ramp = cr
	return _sm_ramp

static func _scorch_mesh() -> PlaneMesh:
	if _sc_mesh == null:
		_sc_mesh = PlaneMesh.new()
		_sc_mesh.size = Vector2(2.6, 2.6)
	return _sc_mesh

static func _scorch_mat() -> StandardMaterial3D:
	if _sc_mat == null:
		var mt := StandardMaterial3D.new()
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(0.04, 0.03, 0.02, 0.85))
		gr.set_color(1, Color(0.05, 0.04, 0.03, 0.0))
		gt.gradient = gr
		mt.albedo_texture = gt
		_sc_mat = mt
	return _sc_mat

## para o aquecer.gd montar no carregamento: chama e fumaça (partículas) e o chão queimado
static func aquecer_mats() -> Array:
	return [[_flame_quad().material, true], [_smoke_quad().material, true], _scorch_mat()]

## quad de partícula com o degradê redondo (chama: soma a luz; fumaça: mistura normal)
static func _quad_novo(blend: BaseMaterial3D.BlendMode) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = blend
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.55)
	gt.fill_to = Vector2(1.0, 0.55)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.4, Color(1, 1, 1, 0.7))
	gt.gradient = gr
	m.albedo_texture = gt
	q.material = m
	return q
