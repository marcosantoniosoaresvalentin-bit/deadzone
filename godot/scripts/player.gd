## Jogador: corpo com física, três posturas (em pé, agachado, deitado), pulo, câmera em 3ª pessoa no ombro,
## animações e sons de verdade (gravações reais: roupa, coturno, terra, corpo no chão).
##  - Agachar: o corpo abaixa de verdade (quadril desce, joelhos dobram, pés no chão) e anda agachado;
##  - Deitar: ajoelha, apoia as mãos e deita; rasteja devagar com o som do arrasto a cada puxada do cotovelo;
##    vira o corpo aos poucos (como uma pessoa deitada de verdade); DEITAR de novo levanta e fica de pé;
##  - Pulo: impulso (pernas esticam, braços sobem), no ar (pernas encolhidas, braços equilibrando) e
##    aterrissagem que amortece; o som da queda é mais forte quanto maior a altura.
##  - Andar e correr: o analógico só faz andar (mais rápido quanto mais empurrado); para correr é preciso
##    arrastar o analógico até o botão de correr em cima dele, que trava a corrida (corre para onde a
##    câmera olha até tocar no analógico de novo, agachar ou deitar). As animações de andar/correr são
##    nossas (pés presos no chão) e o ritmo acompanha a velocidade de verdade.
##  - Passos: cada passo toca quando o pé encosta no chão, com o som do chão embaixo (asfalto, calçada,
##    piso, madeira, metal, grama, terra, cascalho, areia, água); correndo os passos são mais fortes e a
##    roupa balança junto.
class_name DZPlayer
extends CharacterBody3D

const SPEED := 6.2          # correndo (só com a corrida travada no analógico)
const WALK_MAX := 1.9       # andando com o analógico todo empurrado
const WALK_MIN := 0.75      # andando bem devagar (analógico pouco empurrado)
const CROUCH_SPEED := 1.9   # andando agachado (a animação acompanha essa velocidade)
const CRAWL_SPEED := 0.95   # rastejando
const CRAWL_TURN := 2.2     # rad/s: deitado o corpo gira devagar
const JUMP := 5.2
const GRAVITY := 19.0
const T_DOWN := 1.0         # tempo para deitar (GoProne)
const T_UP := 0.85          # tempo para levantar (GetUp)

enum Stance { STAND, CROUCH, PRONE }
const DZPoses = preload("res://scripts/poses.gd")
const DZSteps = preload("res://scripts/steps.gd")
const STEP_MARKS := {"Walk": [0.0, 0.5], "Run": [0.0, 0.5], "CrouchWalk": [0.25, 0.75]}

var move_in := Vector2.ZERO  # joystick (x = lado, y = frente)
var sprint := false          # corrida travada (botão de correr do analógico)
var yaw := 0.0
var pitch := -0.18
var stance := Stance.STAND
var crouch := false          # (compatibilidade)
var busy := 0.0              # deitando/levantando: não anda
var model: Node3D
var ap: AnimationPlayer
var cam: Camera3D
var arm: SpringArm3D
var shape: CapsuleShape3D
var col: CollisionShape3D
var sfx: AudioStreamPlayer3D
var feet: AudioStreamPlayer3D      # passos
var gear: AudioStreamPlayer3D      # roupa balançando na corrida
var _step_anim := ""
var _step_ph := 0.0
var _cur_anim := ""
var _snd := {}
var _last_ph := 0.0
var _last_crawl := -1
var _air := 0.0              # tempo no ar
var _jumped := false
var _land := 0.0             # tempo da aterrissagem ainda tocando

func _ready() -> void:
	col = CollisionShape3D.new()
	shape = CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	col.shape = shape
	col.position.y = 0.9
	add_child(col)
	model = DZChar.make()
	add_child(model)
	ap = model.get_node_or_null("DZAnim")
	# câmera atrás do ombro direito
	arm = SpringArm3D.new()
	arm.spring_length = 3.4
	arm.position = Vector3(0, 1.65, 0)
	arm.margin = 0.2
	arm.add_excluded_object(get_rid())
	add_child(arm)
	cam = Camera3D.new()
	cam.position = Vector3(0.55, 0, 0)
	cam.fov = 70.0
	cam.far = 600.0
	arm.add_child(cam)
	cam.make_current()
	sfx = AudioStreamPlayer3D.new()
	sfx.unit_size = 6.0
	sfx.max_distance = 40.0
	sfx.position.y = 0.3
	sfx.max_polyphony = 3
	add_child(sfx)
	feet = AudioStreamPlayer3D.new()
	feet.unit_size = 5.0
	feet.max_distance = 45.0
	feet.position.y = 0.05
	add_child(feet)
	gear = AudioStreamPlayer3D.new()
	gear.unit_size = 4.0
	gear.max_distance = 30.0
	gear.position.y = 1.0
	add_child(gear)
	for s in [["crawl", 6], ["crouch_down", 2], ["crouch_up", 2], ["jump", 2], ["land", 3]]:
		var L := []
		for i in s[1]:
			L.append(load("res://assets/sfx/%s_%d.wav" % [s[0], i]))
		_snd[s[0]] = L
	_snd["prone_down"] = [load("res://assets/sfx/prone_down.wav")]
	_snd["prone_up"] = [load("res://assets/sfx/prone_up.wav")]

func look(dx: float, dy: float) -> void:
	yaw -= dx * 0.0042
	pitch = clampf(pitch - dy * 0.0032, -1.1, 0.7)

func jump() -> void:
	if busy > 0.0:
		return
	if stance != Stance.STAND:
		set_stance(Stance.STAND)      # pular agachado/deitado = levantar
		return
	if is_on_floor():
		velocity.y = JUMP
		_jumped = true
		_land = 0.0
		_force_anim("JumpUp", 0.06)
		_sound("jump", -2.0)
		_footstep(-4.0, 1.0)            # o pé empurra o chão

func toggle_crouch() -> void:
	if busy > 0.0:
		return
	set_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH)

func toggle_prone() -> void:
	if busy > 0.0:
		return
	set_stance(Stance.STAND if stance == Stance.PRONE else Stance.PRONE)

## trava/destrava a corrida (botão de correr do analógico); agachado ou deitado, levanta para correr
func set_sprint(on: bool) -> void:
	if on == sprint:
		return
	sprint = on
	if on and stance != Stance.STAND:
		set_stance(Stance.STAND)
		sprint = true

func set_stance(s: Stance) -> void:
	if s == stance:
		return
	if s != Stance.STAND:
		sprint = false                 # agachar/deitar para a corrida
	var was := stance
	stance = s
	crouch = s == Stance.CROUCH
	if s == Stance.PRONE:
		busy = T_DOWN
		_force_anim("GoProne", 0.15)
		_sound("prone_down", 0.0)
	elif was == Stance.PRONE:
		busy = T_UP
		_force_anim("GetUp", 0.1)
		_sound("prone_up", 0.0)
	elif s == Stance.CROUCH:
		_sound("crouch_down", -1.0)
	else:
		_sound("crouch_up", -2.0)
	_shape_for(s)

## cápsula de colisão de cada postura (deitado fica baixa para passar embaixo de coisas)
func _shape_for(s: Stance) -> void:
	var h: float = [1.8, 1.25, 0.7][s]
	var r: float = [0.35, 0.35, 0.33][s]
	shape.radius = r
	shape.height = maxf(h, r * 2.0)
	col.position.y = shape.height * 0.5

func _physics_process(dt: float) -> void:
	arm.rotation = Vector3(pitch, yaw, 0)
	var f := Vector3(sin(yaw), 0, cos(yaw)) * -1.0
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var running := sprint and stance == Stance.STAND
	var dir := (r * move_in.x + f * move_in.y)
	if running:
		dir = f                          # corrida travada: corre para onde a câmera olha
	if dir.length() > 1.0:
		dir = dir.normalized()
	busy = maxf(0.0, busy - dt)
	var sp := SPEED
	if stance == Stance.CROUCH:
		sp = CROUCH_SPEED
	elif stance == Stance.PRONE:
		sp = CRAWL_SPEED
	elif not running:
		# andando: mais rápido quanto mais o analógico é empurrado (sem travar não corre)
		var amt := minf(move_in.length(), 1.0)
		sp = lerpf(WALK_MIN, WALK_MAX, smoothstep(0.12, 0.92, amt))
		if dir.length() > 0.05:
			dir = dir.normalized()
	if busy > 0.0:
		dir = Vector3.ZERO
	# deitado: o corpo vira aos poucos para onde vai e só rasteja bem quando já está virado
	var moving := dir.length() > 0.1
	if moving:
		var target := atan2(dir.x, dir.z)
		if stance == Stance.PRONE:
			var diff := angle_difference(model.rotation.y, target)
			model.rotation.y += clampf(diff, -CRAWL_TURN * dt, CRAWL_TURN * dt)
			sp *= clampf(1.2 - absf(diff) / 1.2, 0.15, 1.0)
		else:
			model.rotation.y = lerp_angle(model.rotation.y, target, minf(1.0, dt * 12.0))
	velocity.x = dir.x * sp
	velocity.z = dir.z * sp
	if not is_on_floor():
		velocity.y -= GRAVITY * dt
	var vy := velocity.y
	move_and_slide()
	# no ar / aterrissagem
	if is_on_floor():
		if (_jumped or _air > 0.3) and stance != Stance.PRONE:
			_landed(-vy)
		_air = 0.0
		_jumped = false
	else:
		_air += dt
	_animate(moving, dir.length(), dt)
	# câmera desce junto com o corpo
	var ch: float = [1.65, 1.2, 0.72][stance]
	var cl: float = [3.4, 3.1, 2.7][stance]
	arm.position.y = lerpf(arm.position.y, ch, minf(1.0, dt * 5.0))
	arm.spring_length = lerpf(arm.spring_length, cl, minf(1.0, dt * 5.0))
	# não deixa cair no mar para sempre
	if global_position.y < -20:
		global_position = Vector3(0, 30, 0)
		velocity = Vector3.ZERO

## tocou o chão depois de pular/cair: o corpo amortece e o som acompanha a força da queda
func _landed(speed: float) -> void:
	var keep_running := sprint and _moving_fast()      # correndo: a corrida continua sem parar para amortecer
	_land = 0.0 if keep_running else 0.32
	if stance == Stance.STAND and not keep_running:
		_force_anim("Land", 0.05)
	_sound("land", lerpf(-12.0, 0.0, clampf((speed - 2.0) / 9.0, 0.0, 1.0)))
	_footstep(lerpf(-3.0, 2.0, clampf((speed - 2.0) / 7.0, 0.0, 1.0)), 0.94)   # os dois pés no chão

func _moving_fast() -> bool:
	return Vector2(velocity.x, velocity.z).length() > 3.0

func _animate(moving: bool, amount: float, dt: float) -> void:
	if ap == null:
		return
	model.scale = Vector3.ONE * DZChar.S
	if busy > 0.0:
		return   # GoProne / GetUp tocando
	if _land > 0.0:
		_land -= dt
		if not (moving and _land < 0.16):
			return    # deixa a aterrissagem amortecer (andando, já emenda na corrida)
	if not is_on_floor() and stance == Stance.STAND:
		if _cur_anim == "JumpUp" and ap.is_playing():
			return
		if _jumped or _air > 0.25:
			ap.speed_scale = 1.0
			_play("JumpAir", 0.2)
			return
	ap.speed_scale = 1.0
	var v := Vector2(velocity.x, velocity.z).length()
	match stance:
		Stance.PRONE:
			if moving:
				_play("ProneCrawl", 0.25)
				ap.speed_scale = clampf(v / CRAWL_SPEED, 0.35, 1.3)
				_crawl_steps()
			else:
				_play("ProneIdle", 0.3)
		Stance.CROUCH:
			if moving:
				_play("CrouchWalk", 0.2)
				ap.speed_scale = clampf(v / CROUCH_SPEED, 0.4, 1.3)
			else:
				_play("CrouchIdle", 0.25)
		_:
			if moving:
				_play_gait("Run" if sprint else "Walk", v)
			else:
				_play("Idle")
	_gait_steps()

## andar/correr: troca mantendo o passo (o pé que estava no chão continua no chão) e acerta o ritmo
## da animação com a velocidade de verdade (os pés não escorregam)
func _play_gait(n: String, v: float) -> void:
	var G: Dictionary = DZPoses.GAITS.get(n, {})
	if _cur_anim != n and ap.has_animation(n):
		var ph := 0.0
		if _cur_anim in ["Walk", "Run"] and ap.is_playing():
			var a := ap.get_animation(_cur_anim)
			ph = fmod(ap.current_animation_position / a.length, 1.0)
		_cur_anim = n
		ap.play(n, 0.22)
		ap.seek(ph * ap.get_animation(n).length, true)
	if not G.is_empty():
		ap.speed_scale = clampf(v / float(G.v), 0.45, 1.6)

## passo: quando o pé encosta no chão (marcas de cada animação), toca o som do chão embaixo
func _gait_steps() -> void:
	if not STEP_MARKS.has(_cur_anim) or not ap.is_playing() or ap.current_animation != _cur_anim:
		_step_anim = ""
		return
	var a := ap.get_animation(_cur_anim)
	var ph := fmod(ap.current_animation_position / a.length, 1.0)
	if _step_anim != _cur_anim:
		_step_anim = _cur_anim
		_step_ph = ph
		return
	for mark in STEP_MARKS[_cur_anim]:
		var m: float = mark
		if (_step_ph < m and ph >= m) or (_step_ph > ph and (m <= ph or m > _step_ph)):
			match _cur_anim:
				"Run":
					_footstep(0.0, 0.96)
					_gear()
				"CrouchWalk":
					_footstep(-12.0, 1.04)
				_:
					var v := Vector2(velocity.x, velocity.z).length()
					_footstep(lerpf(-11.0, -6.0, clampf((v - WALK_MIN) / (WALK_MAX - WALK_MIN), 0.0, 1.0)), 1.0)
	_step_ph = ph

var debug_steps := false

func _footstep(vol: float, pitch: float) -> void:
	var kind := DZSteps.kind_at(get_world_3d().direct_space_state, global_position, [get_rid()])
	if debug_steps:
		print("PASSO %s %s %.1f dB v=%.2f" % [_cur_anim, kind, vol, Vector2(velocity.x, velocity.z).length()])
	var st := DZSteps.pick(kind)
	if st == null:
		return
	feet.stream = st
	feet.pitch_scale = pitch * randf_range(0.95, 1.05)
	feet.volume_db = vol + randf_range(-1.5, 0.5)
	feet.play()

func _gear() -> void:
	if randf() < 0.35:
		return
	var st := DZSteps.pick("roupa")
	if st == null:
		return
	gear.stream = st
	gear.pitch_scale = randf_range(0.9, 1.1)
	gear.volume_db = randf_range(-4.0, 0.0)
	gear.play()

## som de arrastar a cada puxada (duas por ciclo do rastejar): toca quando o cotovelo apoia no chão
## (1/4 do ciclo = esquerdo, 3/4 = direito) e o arrasto da roupa acompanha a puxada do corpo.
## Gravações reais (pano, terra, raspão, corpo no chão) montadas em 6 variações que não se repetem seguidas.
func _crawl_steps() -> void:
	var a := ap.get_animation("ProneCrawl")
	if a == null:
		return
	var ph := fmod(ap.current_animation_position / a.length, 1.0)
	for mark in [0.25, 0.75]:
		if (_last_ph < mark and ph >= mark) or (_last_ph > ph and mark <= ph):
			var L: Array = _snd["crawl"]
			var k := randi() % L.size()
			if k == _last_crawl:
				k = (k + 1) % L.size()
			_last_crawl = k
			_play_sfx(L[k], randf_range(-0.05, 0.05), randf_range(-3.0, 0.0))
	_last_ph = ph

func _sound(kind: String, vol: float) -> void:
	var L: Array = _snd.get(kind, [])
	if L.is_empty():
		return
	_play_sfx(L[randi() % L.size()], randf_range(-0.04, 0.04), vol + randf_range(-1.5, 0.0))

func _play_sfx(st: AudioStream, pitch_var: float, vol := 0.0) -> void:
	if st == null:
		return
	sfx.stream = st
	sfx.pitch_scale = 1.0 + pitch_var
	sfx.volume_db = vol
	sfx.play()

func _play(n: String, blend := 0.18) -> void:
	if ap == null or n == _cur_anim or not ap.has_animation(n):
		return
	_cur_anim = n
	ap.play(n, blend)

func _force_anim(n: String, blend: float) -> void:
	if ap == null or not ap.has_animation(n):
		return
	_cur_anim = n
	ap.speed_scale = 1.0
	ap.play(n, blend)
