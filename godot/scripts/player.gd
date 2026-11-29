## Jogador: corpo com física (anda, corre, pula, agacha), câmera em 3ª pessoa no ombro e animações.
class_name DZPlayer
extends CharacterBody3D

const SPEED := 6.2          # correndo (estilo Free Fire: ágil)
const CROUCH_SPEED := 2.8
const JUMP := 5.2
const GRAVITY := 19.0

var move_in := Vector2.ZERO  # joystick (x = lado, y = frente)
var yaw := 0.0
var pitch := -0.18
var crouch := false
var model: Node3D
var ap: AnimationPlayer
var cam: Camera3D
var arm: SpringArm3D
var _cur_anim := ""

func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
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

func look(dx: float, dy: float) -> void:
	yaw -= dx * 0.0042
	pitch = clampf(pitch - dy * 0.0032, -1.1, 0.7)

func jump() -> void:
	if is_on_floor():
		velocity.y = JUMP
		crouch = false

func toggle_crouch() -> void:
	crouch = not crouch

func _physics_process(dt: float) -> void:
	arm.rotation = Vector3(pitch, yaw, 0)
	var f := Vector3(sin(yaw), 0, cos(yaw)) * -1.0
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var dir := (r * move_in.x + f * move_in.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var sp := CROUCH_SPEED if crouch else SPEED
	velocity.x = dir.x * sp
	velocity.z = dir.z * sp
	if not is_on_floor():
		velocity.y -= GRAVITY * dt
	move_and_slide()
	# corpo vira para onde anda (ou para a câmera quando parado)
	if dir.length() > 0.1:
		var target := atan2(dir.x, dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, minf(1.0, dt * 12.0))
	# animação
	var a := "Idle"
	if dir.length() > 0.1:
		a = "Walk" if crouch or dir.length() < 0.55 else "Run"
	_play(a)
	model.scale.y = lerpf(model.scale.y, DZChar.S * (0.72 if crouch else 1.0), minf(1.0, dt * 10.0))
	# não deixa cair no mar para sempre
	if global_position.y < -20:
		global_position = Vector3(0, 30, 0)
		velocity = Vector3.ZERO

func _play(n: String) -> void:
	if ap == null or n == _cur_anim or not ap.has_animation(n):
		return
	_cur_anim = n
	ap.play(n, 0.18)
