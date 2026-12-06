## Granada jogada: quica no chão e nas paredes (física de verdade). O pino é puxado quando o jogador aperta
## o botão: dali são 10 s até estourar, contando o tempo que ficou na mão (dá para "esquentar" e jogar no
## momento certo; segurando os 10 s inteiros ela estoura na mão). Ao estourar:
##  - fragmentação: explosão com bola de fogo, fumaça e terra subindo, clarão, estrondo (perto) ou
##    ronco abafado (longe), tremor da câmera e dano até 9 m (menor com a distância; parede no meio
##    protege; o colete segura parte);
##  - fumaça: solta uma nuvem grossa que cresce e fica uns 25 s, com o chiado no começo;
##  - atordoante: estalo e clarão muito forte; quem está perto e olhando fica cego e com o ouvido
##    zumbindo por alguns segundos;
##  - molotov: a garrafa (com o pano em chamas) quebra quando bate em alguma coisa (ou no fim do tempo) e o
##    combustível pega fogo no chão em volta (uns 3,5 m) por 9 s; quem pisa no fogo se queima.
extends RigidBody3D

const DZModels = preload("res://scripts/models.gd")
const Fire = preload("res://scripts/fire.gd")
var kind := "granada"
var player
var bots
var doors                       # portas do mapa (a explosão quebra/escancara)
var glass                       # vidro das janelas (a explosão quebra)
var net                         # Vila de Treino online: a explosão fere os outros jogadores
const FUSE := 10.0
var _t := 0.0                  # tempo desde que o pino foi puxado (a mão já conta)
var _done := false
var _air := 0.0
var _snd: AudioStreamPlayer3D

func _ready() -> void:
	mass = 0.4
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.28
	pm.friction = 0.7
	physics_material_override = pm
	continuous_cd = true
	linear_damp = 0.15
	angular_damp = 1.2
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.05
	cs.shape = sp
	add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = DZModels.item(kind)
	mi.position = Vector3(0, -0.07, 0)
	add_child(mi)
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 25.0
	_snd.max_distance = 900.0
	_snd.max_polyphony = 2
	add_child(_snd)
	if player:
		add_collision_exception_with(player)
	if kind == "molotov":
		contact_monitor = true
		max_contacts_reported = 2
		body_entered.connect(func(_b): if _air > 0.04: _go())
		Fire.flame(self, Vector3(0, 0.2, 0), 0.6)

func _physics_process(dt: float) -> void:
	if _done:
		return
	_t += dt
	_air += dt
	if _t >= FUSE:
		_go()

func _go() -> void:
	if _done:
		return
	_done = true
	match kind:
		"granada":
			_explode()
		"fumaca":
			_smoke()
		"molotov":
			_molotov()
		_:
			_stun()


func _sound(name: String, vol := 0.0) -> void:
	var st: AudioStream = load("res://assets/sfx/armas/%s.ogg" % name)
	_snd.stream = st
	_snd.volume_db = vol
	_snd.play()

func _particles(n: int, life: float, vmin: float, vmax: float, col: Color, size: Vector2, grav: float, spread := 180.0, dir := Vector3.UP, start := 0.4) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.amount = n
	ps.lifetime = life
	ps.explosiveness = 0.92
	ps.direction = dir
	ps.spread = spread
	ps.initial_velocity_min = vmin
	ps.initial_velocity_max = vmax
	ps.gravity = Vector3(0, grav, 0)
	ps.damping_min = 2.0
	ps.damping_max = 4.0
	ps.scale_amount_min = size.x
	ps.scale_amount_max = size.y
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	ps.mesh = q
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true      # sem isso (gráficos de celular) o tamanho some e as partículas por nascer viram discos pretos
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	m.albedo_texture = gt
	ps.material_override = m
	var cr := Gradient.new()
	cr.set_color(0, col)
	cr.set_color(1, Color(col.r, col.g, col.b, 0.0))
	ps.color_ramp = cr
	var sc := Curve.new()
	sc.add_point(Vector2(0, start))
	sc.add_point(Vector2(1, 1.0))
	ps.scale_amount_curve = sc
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	get_tree().current_scene.add_child(ps)
	ps.global_position = global_position + Vector3(0, 0.3, 0)
	ps.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(ps.queue_free)
	return ps

func _flash_light(energy: float, rng: float, t: float, col := Color(1.0, 0.7, 0.35)) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = rng
	l.light_energy = energy
	get_tree().current_scene.add_child(l)
	l.global_position = global_position + Vector3(0, 0.5, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, t)
	tw.tween_callback(l.queue_free)

## som perto/longe: quem está longe ouve o ronco abafado
func _boom_sound() -> void:
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(global_position) if cam else 0.0
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/sfx/armas/%s.ogg" % ("explosao" if d < 140.0 else "explosao_longe"))
	a.unit_size = 40.0
	a.max_distance = 1500.0
	a.volume_db = 4.0
	get_tree().current_scene.add_child(a)
	a.global_position = global_position
	a.play()
	a.finished.connect(a.queue_free)

func _visible_from(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), p)
	var ex: Array[RID] = [get_rid()]
	if player:
		ex.append(player.get_rid())
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _explode() -> void:
	freeze = true
	visible = false
	_particles(4, 0.12, 0.0, 0.5, Color(1.0, 0.95, 0.8, 1.0), Vector2(5.0, 6.5), 0.0)              # clarão
	_particles(22, 0.5, 3.0, 9.0, Color(1.0, 0.6, 0.18, 0.95), Vector2(2.0, 3.6), 2.0, 180.0, Vector3.UP, 0.6)   # bola de fogo
	_particles(30, 3.6, 2.0, 7.0, Color(0.3, 0.27, 0.23, 0.8), Vector2(3.0, 5.5), 0.5, 180.0, Vector3.UP, 0.5)   # fumaça/poeira
	_particles(18, 2.2, 3.0, 8.0, Color(0.5, 0.42, 0.32, 0.85), Vector2(1.5, 3.0), -1.5, 75.0)    # poeira levantando do chão
	_particles(40, 1.4, 6.0, 16.0, Color(0.18, 0.15, 0.12, 1.0), Vector2(0.08, 0.2), -9.8, 60.0)  # terra e estilhaços
	_flash_light(10.0, 24.0, 0.4)
	_boom_sound()
	# dano até 9 m (menor longe; parede no meio protege)
	var R := 9.0
	if player:
		var pc: Vector3 = player.global_position + Vector3(0, 1.0, 0)
		var d := pc.distance_to(global_position)
		if d < R and _visible_from(pc):
			var dmg := 150.0 * pow(1.0 - d / R, 1.4)
			player.call("hurt", dmg, false, true)
		var cam := get_viewport().get_camera_3d()
		if cam and player.has_method("shake"):
			player.call("shake", clampf(1.0 - d / 45.0, 0.0, 1.0) * 0.9)
	if bots:
		bots.cause = "granada"
		for b in bots.list:
			if b.get("dead", false):
				continue
			var bp: Vector3 = (b.n as Node3D).global_position + Vector3(0, 1.0, 0)
			var d2 := bp.distance_to(global_position)
			if d2 < R and _visible_from(bp):
				bots.damage(b, 150.0 * pow(1.0 - d2 / R, 1.4), false)
		bots.cause = ""
	# outros jogadores (online) perto: mesmo dano que no jogador (parede no meio protege)
	if net:
		for pid in net.peers:
			var e: Dictionary = net.peers[pid]
			if e.dead:
				continue
			var ep: Vector3 = (e.model as Node3D).global_position + Vector3(0, 1.0, 0)
			var d3 := ep.distance_to(global_position)
			if d3 < R and _visible_from(ep):
				net.damage(pid, 150.0 * pow(1.0 - d3 / R, 1.4), false)
	# portas perto quebram; um pouco mais longe escancaram
	if doors:
		doors.blast(global_position, 7.0, 280.0)
	if glass:
		glass.blast(global_position, 9.0)
	get_tree().call_group("explosivo", "on_blast", global_position, 7.0)
	get_tree().create_timer(4.0).timeout.connect(queue_free)

func _smoke() -> void:
	_sound("fumaca", -4.0)
	# nuvem grossa: um estouro inicial que se espalha rápido (vira uma parede em ~3 s) e depois a lata
	# continua soltando fumaça por 16 s; tudo some devagar
	var burst := _smoke_ps(36, 14.0, 0.9, 3.4, Vector2(2.4, 3.6), 0.85)
	burst.explosiveness = 0.85
	var keep := _smoke_ps(40, 10.0, 0.4, 1.6, Vector2(2.8, 4.6), 0.8)
	keep.explosiveness = 0.0
	get_tree().create_timer(16.0).timeout.connect(func(): keep.emitting = false)
	get_tree().create_timer(28.0).timeout.connect(burst.queue_free)
	get_tree().create_timer(28.0).timeout.connect(keep.queue_free)
	get_tree().create_timer(29.0).timeout.connect(queue_free)

func _smoke_ps(n: int, life: float, vmin: float, vmax: float, size: Vector2, alpha: float) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.amount = n
	ps.lifetime = life
	ps.one_shot = false
	ps.direction = Vector3.UP
	ps.spread = 180.0
	ps.flatness = 0.55
	ps.initial_velocity_min = vmin
	ps.initial_velocity_max = vmax
	ps.gravity = Vector3(0, 0.1, 0)
	ps.damping_min = 0.6
	ps.damping_max = 1.0
	ps.scale_amount_min = size.x
	ps.scale_amount_max = size.y
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 0.8
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	var q := QuadMesh.new()
	ps.mesh = q
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true      # sem isso (gráficos de celular) o tamanho some e as partículas por nascer viram discos pretos
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_receive_shadows = true
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1.0))
	gr.add_point(0.55, Color(1, 1, 1, 0.75))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0))
	gt.gradient = gr
	m.albedo_texture = gt
	ps.material_override = m
	var cr := Gradient.new()
	cr.set_color(0, Color(0.86, 0.87, 0.88, 0.0))
	cr.add_point(0.06, Color(0.88, 0.89, 0.9, alpha))
	cr.add_point(0.75, Color(0.82, 0.83, 0.85, alpha * 0.95))
	cr.set_color(cr.get_point_count() - 1, Color(0.8, 0.81, 0.83, 0.0))
	ps.color_ramp = cr
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(0.25, 0.85))
	sc.add_point(Vector2(1, 1.25))
	ps.scale_amount_curve = sc
	get_tree().current_scene.add_child(ps)
	ps.global_position = global_position + Vector3(0, 0.9, 0)
	ps.emitting = true
	return ps

func _stun() -> void:
	freeze = true
	visible = false
	_flash_light(16.0, 22.0, 0.25, Color(1, 1, 1))
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/sfx/armas/atordoante.ogg")
	a.unit_size = 30.0
	a.max_distance = 600.0
	a.volume_db = 4.0
	get_tree().current_scene.add_child(a)
	a.global_position = global_position
	a.play()
	a.finished.connect(a.queue_free)
	if player:
		var eye: Vector3 = player.cam.global_position
		var d := eye.distance_to(global_position)
		if d < 16.0 and _visible_from(eye):
			var look: float = (-player.cam.global_transform.basis.z).dot((global_position - eye).normalized())
			var k: float = clampf(1.0 - d / 16.0, 0.0, 1.0) * (1.0 if look > 0.3 or d < 4.0 else 0.35)
			if k > 0.05:
				player.call("stunned", k)
	if bots:
		for b in bots.list:
			if not b.get("dead", false) and (b.n as Node3D).global_position.distance_to(global_position) < 10.0:
				b.wait = 3.5
	get_tree().create_timer(3.0).timeout.connect(queue_free)

# ---------------- molotov ----------------
func _molotov() -> void:
	freeze = true
	visible = false
	var at := global_position
	var w := _wav("res://assets/sfx/vidro/quebra_%d.wav" % (randi() % 3), at, -2.0, 18.0)
	w.pitch_scale = 1.15
	_wav("res://assets/sfx/armas/fogo_acende.wav", at, 2.0, 22.0)
	# cacos de vidro voando
	_particles(16, 0.7, 2.0, 5.0, Color(0.35, 0.6, 0.4, 0.9), Vector2(0.03, 0.07), -9.8, 70.0)
	_particles(10, 0.35, 1.0, 4.0, Color(1.0, 0.7, 0.25, 0.9), Vector2(0.8, 1.6), 2.0, 80.0)        # labareda
	var f: Node3D = Fire.new()
	f.player = player
	f.bots = bots
	f.net = net
	get_tree().current_scene.add_child(f)
	f.start(at, self)
	get_tree().create_timer(0.5).timeout.connect(queue_free)

func _wav(path: String, at: Vector3, vol: float, unit: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.stream = load(path)
	a.volume_db = vol
	a.unit_size = unit
	a.max_distance = 300.0
	get_tree().current_scene.add_child(a)
	a.global_position = at
	a.play()
	a.finished.connect(a.queue_free)
	return a
