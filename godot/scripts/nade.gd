## Granada jogada: quica no chão e nas paredes (física de verdade). O pino é puxado quando o jogador aperta
## o botão: dali são 10 s até estourar, contando o tempo que ficou na mão (dá para "esquentar" e jogar no
## momento certo; segurando os 10 s inteiros ela estoura na mão). Ao estourar:
##  - fragmentação: explosão com bola de fogo, fumaça e terra subindo, clarão, estrondo (perto) ou
##    ronco abafado (longe), tremor da câmera e dano até 9 m (menor com a distância; parede no meio
##    protege; o colete segura parte);
##  - fumaça: solta uma nuvem grossa (~9 m de raio) que cresce e fica uns 30 s, com o chiado enquanto jorra;
##  - atordoante: estalo e clarão muito forte; quem está perto e olhando fica cego e com o ouvido
##    zumbindo por alguns segundos;
##  - molotov: a garrafa (com o pano em chamas) quebra quando bate em alguma coisa (ou no fim do tempo) e o
##    combustível pega fogo no chão em volta (uns 3,5 m) por 9 s; quem pisa no fogo se queima.
## Online: quem joga avisa os outros aparelhos (saiu da mão, estourou onde). Nos outros a mesma granada voa
## (cada aparelho faz a física) e estoura no ponto que chegou no aviso; o dano, a cegueira e o fogo no jogador
## daquele aparelho são contados lá, com a posição dele (inimigo de verdade; parceiro de equipe não machuca).
extends RigidBody3D

const DZModels = preload("res://scripts/models.gd")
const Fire = preload("res://scripts/fire.gd")
const DIST = preload("res://scripts/distancias.gd")
var kind := "granada"
var player
var bots
var doors                       # portas do mapa (a explosão quebra/escancara)
var glass                       # vidro das janelas (a explosão quebra)
var net                         # online: avisa os outros aparelhos (minha) / conta o dano no meu jogador (de outro)
var from := ""                  # granada de outro jogador (online): o id de quem jogou; vazio = minha
var foe := false                # a de outro jogador machuca, cega e queima o meu jogador (inimigo de verdade)
var gid := 0                    # número da minha granada (o aviso de que estourou vai com ele)
const FUSE := 10.0
const LATE := 1.5               # de outro jogador: sem o aviso de que estourou, estoura sozinha depois disso
var _hit_t := -1.0              # molotov de outro jogador: quando bateu (sem o aviso, quebra logo depois)
const BLIND_R := 18.0           # atordoante: até onde cega
const DEAF_R := 24.0            # atordoante: até onde ensurdece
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
		if from == "":
			body_entered.connect(func(_b): if _air > 0.04: _go())
		else:
			body_entered.connect(func(_b): if _air > 0.04 and _hit_t < 0.0: _hit_t = _t)
		Fire.flame(self, Vector3(0, 0.2, 0), 0.6)

func _physics_process(dt: float) -> void:
	if _done:
		return
	_t += dt
	_air += dt
	if from == "":
		if _t >= FUSE:
			_go()
	elif _t >= FUSE + LATE or (_hit_t >= 0.0 and _t - _hit_t > 0.8):
		_go()                       # de outro jogador e o aviso não chegou: estoura onde está

func _go() -> void:
	if _done:
		return
	_done = true
	# minha: os outros aparelhos estouram a deles neste ponto
	if from == "" and net and net.has_method("nade_boom"):
		net.nade_boom(gid, kind, global_position)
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
	if not DIST.luz_efeito():
		return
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
	# para 0,4 m antes do olho (não bate no corpo de quem está olhando)
	var from := global_position + Vector3(0, 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, p + (from - p).normalized() * 0.4)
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
			if from == "":
				player.call("hurt", dmg, false, true)
			elif foe and net and net.has_method("nade_hit"):
				net.nade_hit(from, dmg, false, global_position)     # de um inimigo: ele fica com o abate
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
	# outros jogadores (online): cada aparelho conta o dano no próprio jogador quando esta estoura lá (_go avisa)
	# portas perto quebram; um pouco mais longe escancaram
	if doors:
		doors.blast(global_position, 7.0, 280.0)
	if glass:
		glass.blast(global_position, 9.0)
	get_tree().call_group("explosivo", "on_blast", global_position, 7.0)
	get_tree().create_timer(4.0).timeout.connect(queue_free)

func _smoke() -> void:
	# chiado da lata soltando fumaça: dura enquanto ela jorra forte (~7 s) e some aos poucos (nunca fica repetindo)
	var hs: AudioStream = load("res://assets/sfx/armas/fumaca.ogg")
	if hs is AudioStreamOggVorbis:
		hs = hs.duplicate()
		(hs as AudioStreamOggVorbis).loop = true
	_snd.stream = hs
	_snd.volume_db = -5.0
	_snd.pitch_scale = 0.85
	_snd.play()
	var tw := _snd.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(_snd, "volume_db", -40.0, 3.5)
	tw.tween_callback(_snd.stop)
	# nuvem grossa e grande (~9 m de raio, ~5 m de altura): a lata jorra forte no começo, a fumaça rola pelo
	# chão e sobe em rolos; fica cheia uns 20 s e vai se desfazendo até os 32 s
	var at := global_position
	var burst := _smoke_ps(at, 56, 16.0, 0.8, 2.2, Vector2(4.4, 6.0), 0.97, 3.7)
	burst.explosiveness = 0.75
	var fill := _smoke_ps(at, 46, 13.0, 0.5, 1.6, Vector2(4.6, 6.4), 0.95, 3.1)
	fill.explosiveness = 0.0
	var top := _smoke_ps(at + Vector3(0, 1.2, 0), 16, 12.0, 0.4, 1.2, Vector2(4.5, 6.5), 0.75, 2.4)
	top.explosiveness = 0.0
	top.gravity = Vector3(0.1, 0.08, 0.05)
	_smoke_ps_list = [burst, fill, top]
	get_tree().create_timer(4.0).timeout.connect(func(): if is_instance_valid(burst): burst.emitting = false)
	get_tree().create_timer(19.0).timeout.connect(func():
		for ps in [fill, top]:
			if is_instance_valid(ps): ps.emitting = false)
	_smoke_at = at
	_smoke_t = 0.0
	set_process(true)
	get_tree().create_timer(34.0).timeout.connect(func():
		for ps in _smoke_ps_list:
			if is_instance_valid(ps): ps.queue_free()
		if is_instance_valid(_veil): _veil.queue_free()
		queue_free())

var _smoke_ps_list := []
var _smoke_at := Vector3.INF
var _smoke_t := -1.0
var _veil: CanvasLayer
var _veil_rect: ColorRect
static var _puff_tex: Texture2D

## dentro da nuvem as partículas passam da câmera e somem: cobre a tela de branco-acinzentado conforme
## a câmera está mais para o meio da fumaça
func _process(dt: float) -> void:
	if _smoke_t < 0.0:
		return
	_smoke_t += dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# densidade da nuvem no tempo: cresce em ~3 s, cheia até 20 s, some até 32 s
	var dens := clampf(_smoke_t / 3.0, 0.0, 1.0) * clampf((32.0 - _smoke_t) / 12.0, 0.0, 1.0)
	var rad := lerpf(3.0, 9.0, clampf(_smoke_t / 4.0, 0.0, 1.0))
	var d: Vector3 = cam.global_position - _smoke_at
	var hd := Vector2(d.x, d.z).length() / rad
	var vd := clampf((d.y - 0.5) / 5.0, 0.0, 1.5)
	var k := clampf(1.15 - sqrt(hd * hd + vd * vd), 0.0, 1.0) * dens
	if k <= 0.01:
		if _veil:
			_veil.visible = false
		return
	if _veil == null:
		_veil = CanvasLayer.new()
		_veil.layer = -1           # por cima do 3D, por baixo do HUD
		_veil_rect = ColorRect.new()
		_veil_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_veil_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_veil.add_child(_veil_rect)
		get_tree().current_scene.add_child(_veil)
	_veil.visible = true
	_veil_rect.color = Color(0.8, 0.81, 0.82, minf(0.97, k * 1.6))

## textura de um rolo de fumaça: ruído em camadas com a borda se desfazendo (feita uma vez)
static func _puff() -> Texture2D:
	if _puff_tex:
		return _puff_tex
	var N := 128
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 4
	fn.frequency = 0.035
	fn.seed = 7
	var img := Image.create(N, N, false, Image.FORMAT_LA8)
	for y in N:
		for x in N:
			var u := (x + 0.5) / N * 2.0 - 1.0
			var v := (y + 0.5) / N * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var nz := fn.get_noise_2d(x, y) * 0.5 + 0.5
			# miolo cheio, borda recortada pelo ruído (aspecto de algodão/rolo)
			var a := clampf((1.0 - r) * 1.6 + (nz - 0.5) * 1.3, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			var l := clampf(0.78 + (nz - 0.5) * 0.45 - v * 0.08, 0.0, 1.0)   # sombreado: mais escuro embaixo
			img.set_pixel(x, y, Color(l, l, l, a))
	img.generate_mipmaps()
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex

## push: empurrão para fora (m/s²) no começo da vida de cada rolo, que espalha a nuvem para os lados
func _smoke_ps(at: Vector3, n: int, life: float, vmin: float, vmax: float, size: Vector2, alpha: float, push: float) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.amount = n
	ps.lifetime = life
	ps.one_shot = false
	ps.local_coords = false
	ps.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	ps.direction = Vector3.UP
	ps.spread = 80.0                   # só para os lados e para cima (nada entra no chão)
	ps.radial_accel_min = push * 0.6
	ps.radial_accel_max = push
	var rc := Curve.new()
	rc.add_point(Vector2(0, 1))
	rc.add_point(Vector2(0.22, 0))
	rc.add_point(Vector2(1, 0))
	ps.radial_accel_curve = rc
	ps.initial_velocity_min = vmin
	ps.initial_velocity_max = vmax
	ps.gravity = Vector3(0.1, 0.03, 0.0)
	ps.damping_min = 1.2                # freia: a nuvem fica num lugar só (~9 m), sem bolas voando longe
	ps.damping_max = 1.4
	ps.scale_amount_min = size.x
	ps.scale_amount_max = size.y
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = Vector3(1.2, 0.3, 1.2)
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	ps.angular_velocity_min = -8.0
	ps.angular_velocity_max = 8.0
	var q := QuadMesh.new()
	ps.mesh = q
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true      # sem isso (gráficos de celular) o tamanho some e as partículas por nascer viram discos pretos
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_receive_shadows = true
	m.albedo_texture = _puff()
	ps.material_override = m
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cr := Gradient.new()
	cr.set_color(0, Color(0.9, 0.9, 0.91, 0.0))
	cr.add_point(0.05, Color(0.93, 0.93, 0.94, alpha))
	cr.add_point(0.7, Color(0.86, 0.87, 0.88, alpha * 0.92))
	cr.set_color(cr.get_point_count() - 1, Color(0.82, 0.83, 0.85, 0.0))
	ps.color_ramp = cr
	# tons um pouco diferentes entre os rolos
	var ci := Gradient.new()
	ci.set_color(0, Color(0.86, 0.86, 0.87))
	ci.set_color(ci.get_point_count() - 1, Color(1.0, 1.0, 1.0))
	ps.color_initial_ramp = ci
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(0.2, 0.9))
	sc.add_point(Vector2(1, 1.5))
	ps.scale_amount_curve = sc
	get_tree().current_scene.add_child(ps)
	ps.global_position = at + Vector3(0, 0.7, 0)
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
	a.bus = &"Master"            # o estouro em si se ouve inteiro (a surdez vem logo depois)
	a.global_position = global_position
	a.play()
	a.finished.connect(a.queue_free)
	# quem está perto fica cego (precisa ver o clarão; de costas pega bem menos) e surdo (parede só abafa);
	# perto: até ~7 s cego e ~10 s surdo; de longe quase nada; a partir de ~18/24 m não pega
	if player and not player.dead and (from == "" or foe):
		var eye: Vector3 = player.cam.global_position
		var d := eye.distance_to(global_position)
		var sees := _visible_from(eye)
		var look: float = (-player.cam.global_transform.basis.z).dot((global_position - eye).normalized())
		var kb := clampf(1.0 - d / BLIND_R, 0.0, 1.0) * (1.0 if look > 0.3 or d < 4.0 else 0.35) * (1.0 if sees else 0.0)
		var kd := clampf(1.0 - d / DEAF_R, 0.0, 1.0) * (1.0 if sees else 0.6)
		var bt := (1.0 + 6.0 * pow(kb, 0.8)) if kb > 0.04 else 0.0
		var dt := (1.5 + 8.5 * kd) if kd > 0.04 else 0.0
		if bt > 0.0 or dt > 0.0:
			player.call("flashed", bt, dt)
	if bots:
		for b in bots.list:
			if b.get("dead", false):
				continue
			var bn: Node3D = b.n
			var head: Vector3 = bn.global_position + Vector3(0, 1.6, 0)
			var d := head.distance_to(global_position)
			if d >= BLIND_R or not _visible_from(head):
				continue
			var fw := Vector3(sin(bn.rotation.y), 0, cos(bn.rotation.y))
			var look := fw.dot((global_position - head).normalized())
			var kb := clampf(1.0 - d / BLIND_R, 0.0, 1.0) * (1.0 if look > 0.3 or d < 4.0 else 0.35)
			if kb > 0.04:
				bots.flash(b, 1.0 + 6.0 * pow(kb, 0.8))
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
	f.from = from
	f.foe = foe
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
