## Granada jogada: quica no chão e nas paredes (física de verdade). O pino é puxado quando o jogador aperta
## o botão: dali são 10 s até estourar, contando o tempo que ficou na mão (dá para "esquentar" e jogar no
## momento certo; segurando os 10 s inteiros ela estoura na mão). Ao estourar:
##  - fragmentação: explosão com bola de fogo, fumaça e terra subindo, clarão, estrondo (perto) ou
##    ronco abafado (longe), tremor da câmera e dano até 9 m (menor com a distância; parede no meio
##    protege; o colete segura parte);
##  - fumaça: a lata chia (o jato forte uns 7 s, uma vez só) e faz uma nuvem branca fechada de uns 11 m de largura
##    e 5,5 m de altura, parada em volta dela (não dá para ver através); fica uns 30 s e se desfaz;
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
	ps.mesh = _part_quad()
	ps.material_override = _part_mat()     # (o mesmo para todas: a cor de cada uma vem da color_ramp)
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

## quad e material das partículas da explosão e do molotov: sempre iguais, feitos uma vez só e repartidos
## (antes cada _particles criava os seus, com textura nova; ninguém muda esses dois depois de prontos)
static var _pq: QuadMesh
static var _pm: StandardMaterial3D

static func _part_quad() -> QuadMesh:
	if _pq == null:
		_pq = QuadMesh.new()
		_pq.size = Vector2(1, 1)
	return _pq

static func _part_mat() -> StandardMaterial3D:
	if _pm == null:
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
		_pm = m
	return _pm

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
	# cactos do Deserto (cactos.gd): a minha avisa os outros aparelhos; a de outro jogador quebra só aqui
	get_tree().call_group("cactos", "blast", global_position, 6.0, from == "")
	get_tree().call_group("explosivo", "on_blast", global_position, 7.0)
	get_tree().create_timer(4.0).timeout.connect(queue_free)

# ---------------- fumaça ----------------
const FUMACA_S := 34.0          # a fumaça inteira: cresce em ~3 s, fica cheia até ~24 s e se desfaz até ~31 s
const NV_SHADER := preload("res://assets/fx/fumaca.gdshader")
const NV_DENS := 3.2            # fumaça por metro no meio de cada bolha (o shader do miolo usa a mesma)
const NV_NEB_MAX := 0.67        # dentro da nuvem, a neblina mais fechada (some tudo a uns 4,5 m)
const NV_PERTO := 3.0           # dentro da nuvem o miolo cobre a partir daqui (m): mais perto, só a neblina (a arma, o
                                # próprio boneco na 3ª pessoa e quem está colado aparecem apagados)
const NV_COR_NEB := Color(0.86, 0.87, 0.88)
const NV_NEB_LUZ := 2.0         # a neblina de dentro clara como a nuvem vista de fora (branca no sol)
var _nv: Node3D                 # a nuvem (miolo e rolos), solta na cena
var _nv_core: MeshInstance3D
var _nv_mat: ShaderMaterial
var _nv_rolos: CPUParticles3D
var _nv_b: Array = []           # bolhas da nuvem cheia: [centro em relação à lata, raio, fase do balanço]
var _nv_at := Vector3.ZERO      # onde a lata estourou
var _nv_t := -1.0               # tempo desde que estourou (-1: não é fumaça)
static var _puff_tex: Texture2D
static var _ruido_tex: Texture2D
static var _rolo_m: StandardMaterial3D
static var _esfera_m: SphereMesh

func _smoke() -> void:
	# chiado da lata (tools/gen_sons_fumaca.py): a espoleta estoura, a fumaça jorra forte uns 7 s e o fim engasga até
	# sumir; toca UMA vez e acaba sozinho (nada de repetir em laço). Alto perto; passando de uns 100 m não se ouve.
	_snd.stream = load("res://assets/sfx/armas/fumaca_jato.ogg")
	_snd.unit_size = 9.0
	_snd.max_distance = 110.0
	_snd.volume_db = -2.0
	_snd.pitch_scale = 1.0
	_snd.play()
	_nuvem_comeca(global_position)
	get_tree().create_timer(FUMACA_S + 0.5).timeout.connect(queue_free)

## A nuvem branca: 8 bolhas formando um monte de uns 11 m de largura e 5,5 m de altura em volta da lata.
## O miolo é um shader (assets/fx/fumaca.gdshader) que mede a fumaça no caminho de cada ponto da tela: fecha de
## verdade (de fora não dá para ver através, nem quem está dentro) e a borda fica macia. Por cima, rolos grandes e
## lentos na casca dão o contorno fofo e o movimento. Com a câmera dentro, a neblina da partida fica branca e curta.
## O desenho é sorteado a partir do lugar: sai igual em todos os aparelhos.
func _nuvem_comeca(at: Vector3) -> void:
	_nv_at = at
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(at.x), roundi(at.y), roundi(at.z)))
	_nv_b = [[Vector3(0.0, 1.3, 0.0), 3.5, rng.randf() * TAU]]
	var a0 := rng.randf() * TAU
	for i in 5:
		var a := a0 + TAU * i / 5.0 + rng.randf_range(-0.25, 0.25)
		var d := rng.randf_range(2.4, 2.9)
		_nv_b.append([Vector3(cos(a) * d, rng.randf_range(1.0, 1.5), sin(a) * d), rng.randf_range(2.4, 2.8), rng.randf() * TAU])
	for i in 2:
		var a := a0 + PI * i + rng.randf_range(0.4, 1.2)
		_nv_b.append([Vector3(cos(a) * 1.1, rng.randf_range(3.0, 3.3), sin(a) * 1.1), rng.randf_range(2.0, 2.3), rng.randf() * TAU])
	_nv = Node3D.new()
	_nv.name = "Fumaca"
	get_tree().current_scene.add_child(_nv)
	# miolo
	_nv_core = MeshInstance3D.new()
	_nv_core.mesh = _esfera()
	_nv_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nv_mat = ShaderMaterial.new()
	_nv_mat.shader = NV_SHADER
	_nv_mat.set_shader_parameter("ruido", _ruido())
	_nv_mat.set_shader_parameter("dens", NV_DENS)
	_nv_mat.set_shader_parameter("n_bolhas", _nv_b.size())
	_nv_mat.set_shader_parameter("chao", at.y)
	var sun = get_tree().current_scene.get("sun")
	if sun is DirectionalLight3D:
		_nv_mat.set_shader_parameter("sol", (sun as DirectionalLight3D).global_transform.basis.z.normalized())
	_nv_core.material_override = _nv_mat
	_nv.add_child(_nv_core)
	# rolos na casca: no espaço da própria nuvem, que cresce mudando de escala
	_nv_rolos = _rolos(rng)
	_nv.add_child(_nv_rolos)
	_nv_rolos.position = at
	_jato(at)
	_nv_t = 0.0
	_nuvem(0.0)
	set_process(true)

## a nuvem no instante t (desde que a lata estourou): cresce depressa (~3 s), rola devagar e se desfaz no fim
func _nuvem(t: float) -> void:
	if not is_instance_valid(_nv):
		return
	var s := lerpf(0.1, 1.0, 1.0 - exp(-t / 1.1)) * (1.0 + 0.08 * clampf((t - 20.0) / 12.0, 0.0, 1.0))
	# o miolo é grosso: na curva ele afina aos poucos (bordas primeiro) em vez de sumir de uma vez no último segundo
	var sumir := pow(clampf((FUMACA_S - 1.5 - t) / 10.0, 0.0, 1.0), 3.0)
	var cen := _nv_at + Vector3(0.0, 1.8 * s, 0.0)
	var cam := get_viewport().get_camera_3d()
	var olho: Vector3 = cam.global_position if cam else Vector3(1e9, 1e9, 1e9)
	var bs := PackedVector4Array()
	var rmax := 0.5
	var rho := 0.0                  # fumaça no olho (por metro)
	for b in _nv_b:
		var ph: float = b[2]
		var off: Vector3 = b[0]
		off += Vector3(sin(t * 0.31 + ph) * 0.2, sin(t * 0.23 + ph * 1.7) * 0.12, cos(t * 0.27 + ph) * 0.2)
		var c := _nv_at + off * s
		var r: float = float(b[1]) * s
		bs.append(Vector4(c.x, c.y, c.z, r))
		rmax = maxf(rmax, c.distance_to(cen) + r)
		var q := olho.distance_squared_to(c) / (r * r)
		if q < 1.0:
			rho += NV_DENS * (1.0 - q)
	rmax = rmax * 1.06 + 0.1
	rho *= sumir
	_nv_mat.set_shader_parameter("bolhas", bs)
	_nv_mat.set_shader_parameter("sumir", sumir)
	_nv_mat.set_shader_parameter("altura", 5.4 * s)
	_nv_mat.set_shader_parameter("perto", NV_PERTO * clampf(rho / (0.25 * NV_DENS), 0.0, 1.0))
	_nv_core.transform = Transform3D(Basis.from_scale(Vector3.ONE * rmax), cen)
	if is_instance_valid(_nv_rolos):
		_nv_rolos.scale = Vector3.ONE * s
		_nv_rolos.visible = rho < NV_DENS * 0.6        # bem lá dentro não aparecem (e só pesariam na tela)
		if _nv_rolos.emitting and t > FUMACA_S - 12.0:
			_nv_rolos.emitting = false                  # os últimos rolos se desfazem até ~31 s
	_neblina_fumaca(_env(), get_instance_id(), minf(rho * rho / NV_DENS, NV_NEB_MAX))

func _process(dt: float) -> void:
	if _nv_t < 0.0:
		return
	_nv_t += dt
	_nuvem(_nv_t)

func _exit_tree() -> void:
	if _nv_t < 0.0:
		return
	_nv_t = -1.0
	if is_instance_valid(_nv):
		_nv.queue_free()
	_neblina_fumaca(_env(), get_instance_id(), 0.0)

func _env() -> Environment:
	var vp := get_viewport()
	var w: World3D = vp.find_world_3d() if vp else null
	return w.environment if w else null

## rolos de fumaça na casca da nuvem: nascem perto da borda das bolhas (em cima e dos lados), crescem, saem devagar
## para fora e somem no fim da vida enquanto outros nascem (o contorno "fervendo" devagar)
func _rolos(rng: RandomNumberGenerator) -> CPUParticles3D:
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var tot := 0.0
	for b in _nv_b:
		tot += float(b[1]) * float(b[1])
	var tent := 0
	while pts.size() < 72 and tent < 3000:
		tent += 1
		var x := rng.randf() * tot
		var bi := 0
		for i in _nv_b.size():
			x -= float(_nv_b[i][1]) * float(_nv_b[i][1])
			if x <= 0.0:
				bi = i
				break
		var d := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.3, 1.0), rng.randf_range(-1.0, 1.0))
		if d.length_squared() < 0.05:
			continue
		d = d.normalized()
		var c: Vector3 = _nv_b[bi][0]
		var p := c + d * float(_nv_b[bi][1]) * rng.randf_range(0.55, 0.75)
		if p.y < 1.2:
			continue
		var fora := true                # não enterrado no meio de outra bolha
		for j in _nv_b.size():
			var cj: Vector3 = _nv_b[j][0]
			if j != bi and p.distance_to(cj) < float(_nv_b[j][1]) * 0.6:
				fora = false
				break
		if fora:
			pts.append(p)
			nrm.append(d)
	var ps := CPUParticles3D.new()
	ps.amount = 14 if DIST.q == 0 else 24
	ps.lifetime = 9.0
	ps.preprocess = 9.0
	ps.randomness = 0.6
	ps.local_coords = true
	ps.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	ps.emission_points = pts
	ps.emission_normals = nrm
	ps.direction = Vector3(0, 0, 1)    # com pontos dirigidos o +z vira a normal do ponto (para fora da bolha)
	ps.spread = 25.0
	ps.initial_velocity_min = 0.06
	ps.initial_velocity_max = 0.26
	ps.gravity = Vector3(0, 0.035, 0)
	ps.damping_min = 0.0
	ps.damping_max = 0.02
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	ps.angular_velocity_min = -7.0
	ps.angular_velocity_max = 7.0
	ps.scale_amount_min = 2.5
	ps.scale_amount_max = 3.5
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.62))
	sc.add_point(Vector2(0.45, 0.86))
	sc.add_point(Vector2(1, 1.0))
	ps.scale_amount_curve = sc
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 1, 0.0))
	cr.add_point(0.16, Color(1, 1, 1, 0.9))
	cr.add_point(0.72, Color(1, 1, 1, 0.86))
	cr.set_color(cr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	ps.color_ramp = cr
	var ci := Gradient.new()
	ci.set_color(0, Color(0.84, 0.85, 0.87))
	ci.set_color(ci.get_point_count() - 1, Color(1, 1, 1))
	ps.color_initial_ramp = ci
	ps.mesh = QuadMesh.new()
	ps.material_override = _rolo_mat()
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.sorting_offset = 3.0            # por cima do miolo (que fica no mesmo lugar)
	ps.emitting = true
	return ps

## a fumaça saindo forte da lata no primeiro segundo (antes de a nuvem fechar em volta)
func _jato(at: Vector3) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.amount = 10
	ps.lifetime = 2.6
	ps.explosiveness = 0.5
	ps.direction = Vector3.UP
	ps.spread = 60.0
	ps.initial_velocity_min = 2.5
	ps.initial_velocity_max = 5.0
	ps.damping_min = 2.2
	ps.damping_max = 3.0
	ps.gravity = Vector3(0, 0.4, 0)
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	ps.angular_velocity_min = -30.0
	ps.angular_velocity_max = 30.0
	ps.scale_amount_min = 2.2
	ps.scale_amount_max = 2.8
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.2))
	sc.add_point(Vector2(1, 1.0))
	ps.scale_amount_curve = sc
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 1, 0.9))
	cr.add_point(0.6, Color(1, 1, 1, 0.75))
	cr.set_color(cr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	ps.color_ramp = cr
	ps.mesh = QuadMesh.new()
	ps.material_override = _rolo_mat()
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.sorting_offset = 3.0
	_nv.add_child(ps)
	ps.global_position = at + Vector3(0, 0.15, 0)
	ps.emitting = true
	get_tree().create_timer(3.2).timeout.connect(ps.queue_free)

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

## material dos rolos (um só para todas as fumaças): branco no sol (o filtro de cor da tela escurece o branco puro)
## e somem de perto da câmera (um rolo cortando a câmera vira um borrão)
static func _rolo_mat() -> StandardMaterial3D:
	if _rolo_m:
		return _rolo_m
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true      # sem isso (gráficos de celular) o tamanho some e as partículas por nascer viram discos pretos
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_receive_shadows = true
	m.albedo_texture = _puff()
	m.albedo_color = Color(1.6, 1.6, 1.6)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.8
	m.distance_fade_max_distance = 3.0
	_rolo_m = m
	return m

static func _esfera() -> SphereMesh:
	if _esfera_m == null:
		_esfera_m = SphereMesh.new()
		_esfera_m.radius = 1.0
		_esfera_m.height = 2.0
		_esfera_m.radial_segments = 20
		_esfera_m.rings = 10
	return _esfera_m

## ruído que rola na borda do miolo (64 px, emenda sem costura)
static func _ruido() -> Texture2D:
	if _ruido_tex:
		return _ruido_tex
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 3
	fn.frequency = 0.05
	fn.seed = 5
	_ruido_tex = ImageTexture.create_from_image(fn.get_seamless_image(64, 64))
	return _ruido_tex

## materiais da fumaça para o aquecer.gd montar atrás da capa de carregamento (a primeira fumaça da partida não
## trava montando shader): o miolo (malha comum) e os rolos (partículas); e as partículas da explosão e do molotov
static func aquecer_mats() -> Array:
	var m := ShaderMaterial.new()
	m.shader = NV_SHADER
	m.set_shader_parameter("ruido", _ruido())
	return [[m, false], [_rolo_mat(), true], [_part_mat(), true]]

## Neblina com a câmera dentro da fumaça. Por dentro a nuvem não tem face da frente para cobrir o que está perto: a
## fumaça no olho vira a neblina por distância da partida (branca, fechando em poucos metros no meio da nuvem).
## Várias fumaças: vale a mais densa no olho. Saindo, volta a neblina normal; se ela mudou no meio (qualidade
## automática, fim da partida), volta a nova.
static var _neb := {}                 # fumaça (id) -> fumaça no olho (por metro)
static var _neb_normal: Array = []    # a neblina da partida antes da fumaça
static var _neb_posta: Array = []     # o que a fumaça pôs (se estiver diferente, alguém mudou por fora)

static func _neb_le(env: Environment) -> Array:
	return [env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve, env.fog_light_color, env.fog_light_energy, env.fog_density]

static func _neblina_fumaca(env: Environment, id: int, k: float) -> void:
	if k > 0.0005:
		_neb[id] = k
	else:
		_neb.erase(id)
	if env == null or not env.fog_enabled:
		return
	var kk := 0.0
	for v in _neb.values():
		kk = maxf(kk, float(v))
	var agora := _neb_le(env)
	if _neb_normal.is_empty():
		if kk <= 0.0:
			return
		_neb_normal = agora
	elif agora != _neb_posta:
		# alguém mudou a neblina por fora (qualidade automática, fim da partida): o que mudou vira a normal
		for i in mini(agora.size(), _neb_posta.size()):
			if agora[i] != _neb_posta[i]:
				_neb_normal[i] = agora[i]
	var n := _neb_normal
	if kk <= 0.0:
		env.fog_depth_begin = n[0]
		env.fog_depth_end = n[1]
		env.fog_depth_curve = n[2]
		env.fog_light_color = n[3]
		env.fog_light_energy = n[4]
		env.fog_density = n[5]
		_neb_normal = []
		_neb_posta = []
		return
	var c := clampf(kk * 3.0, 0.0, 1.0)
	if env.fog_mode == Environment.FOG_MODE_DEPTH:
		env.fog_depth_begin = minf(n[0], 0.3 / kk)
		env.fog_depth_end = minf(n[1], 3.0 / kk)
		env.fog_depth_curve = lerpf(n[2], 0.6, clampf(kk * 4.0, 0.0, 1.0))
	else:
		env.fog_density = maxf(n[5], kk)
	env.fog_light_color = (n[3] as Color).lerp(NV_COR_NEB, c)
	env.fog_light_energy = lerpf(n[4], NV_NEB_LUZ, c)
	_neb_posta = _neb_le(env)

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
