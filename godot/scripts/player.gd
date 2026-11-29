## Jogador: corpo com física, três posturas (em pé, agachado, deitado), câmera em 3ª pessoa no ombro e animações.
## Deitado: o corpo desce (ajoelha, apoia as mãos e deita), rasteja devagar com o som de arrastar no chão
## a cada puxada do cotovelo e vira o corpo aos poucos (como uma pessoa deitada de verdade).
class_name DZPlayer
extends CharacterBody3D

const SPEED := 6.2          # correndo (estilo Free Fire: ágil)
const CROUCH_SPEED := 2.8
const CRAWL_SPEED := 0.95   # rastejando
const CRAWL_TURN := 2.2     # rad/s: deitado o corpo gira devagar
const JUMP := 5.2
const GRAVITY := 19.0
const T_DOWN := 1.0         # tempo para deitar (GoProne)
const T_UP := 0.85          # tempo para levantar (GetUp)

enum Stance { STAND, CROUCH, PRONE }

var move_in := Vector2.ZERO  # joystick (x = lado, y = frente)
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
var _cur_anim := ""
var _crawl_sounds: Array = []
var _last_ph := 0.0
var _last_crawl := -1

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
	add_child(sfx)
	for i in 6:
		_crawl_sounds.append(load("res://assets/sfx/crawl_%d.wav" % i))

func look(dx: float, dy: float) -> void:
	yaw -= dx * 0.0042
	pitch = clampf(pitch - dy * 0.0032, -1.1, 0.7)

func jump() -> void:
	if busy > 0.0:
		return
	if stance == Stance.PRONE:
		set_stance(Stance.CROUCH)    # pular deitado = levantar para agachado
		return
	if stance == Stance.CROUCH:
		set_stance(Stance.STAND)
		return
	if is_on_floor():
		velocity.y = JUMP

func toggle_crouch() -> void:
	if busy > 0.0:
		return
	set_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH)

func toggle_prone() -> void:
	if busy > 0.0:
		return
	set_stance(Stance.CROUCH if stance == Stance.PRONE else Stance.PRONE)

func set_stance(s: Stance) -> void:
	if s == stance:
		return
	var was := stance
	stance = s
	crouch = s == Stance.CROUCH
	if s == Stance.PRONE:
		busy = T_DOWN
		_force_anim("GoProne", 0.15)
		_play_sfx(load("res://assets/sfx/prone_down.wav"), 0.0)
	elif was == Stance.PRONE:
		busy = T_UP
		_force_anim("GetUp", 0.1)
		_play_sfx(load("res://assets/sfx/prone_up.wav"), 0.0)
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
	var dir := (r * move_in.x + f * move_in.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	busy = maxf(0.0, busy - dt)
	var sp := SPEED
	if stance == Stance.CROUCH:
		sp = CROUCH_SPEED
	elif stance == Stance.PRONE:
		sp = CRAWL_SPEED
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
	move_and_slide()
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

func _animate(moving: bool, amount: float, dt: float) -> void:
	if ap == null:
		return
	if busy > 0.0:
		return   # GoProne / GetUp tocando
	ap.speed_scale = 1.0
	match stance:
		Stance.PRONE:
			if moving:
				_play("ProneCrawl", 0.25)
				var v := Vector2(velocity.x, velocity.z).length()
				ap.speed_scale = clampf(v / CRAWL_SPEED, 0.35, 1.3)
				_crawl_steps()
			else:
				_play("ProneIdle", 0.3)
		Stance.CROUCH:
			_play("Walk" if moving else "Idle")
		_:
			_play(("Walk" if amount < 0.55 else "Run") if moving else "Idle")
	var sy: float = DZChar.S * (0.72 if stance == Stance.CROUCH else 1.0)
	model.scale.y = lerpf(model.scale.y, sy, minf(1.0, dt * 10.0))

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
			var k := randi() % _crawl_sounds.size()
			if k == _last_crawl:
				k = (k + 1) % _crawl_sounds.size()
			_last_crawl = k
			_play_sfx(_crawl_sounds[k], randf_range(-0.05, 0.05))
	_last_ph = ph

func _play_sfx(st: AudioStream, pitch_var: float) -> void:
	if st == null:
		return
	sfx.stream = st
	sfx.pitch_scale = 1.0 + pitch_var
	sfx.volume_db = randf_range(-3.0, 0.0)
	sfx.play()

func _play(n: String, blend := 0.18) -> void:
	if ap == null or n == _cur_anim or not ap.has_animation(n):
		return
	_cur_anim = n
	ap.play(n, blend)

func _force_anim(n: String, blend: float) -> void:
	if ap == null or not ap.has_animation(n):
		return
	model.scale.y = DZChar.S
	_cur_anim = n
	ap.speed_scale = 1.0
	ap.play(n, blend)
