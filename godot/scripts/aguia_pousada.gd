## ÁGUIA POUSADA NO SAGUÃO: a águia equipada (pets.gd) fica no chão do lado do dono — o meu personagem (lobby.gd) ou
## o de um parceiro (lobby_social.gd, pelo "pet" do cartão da equipe). Em pé, com as asas dobradas, olhando em volta e
## às vezes para o dono, e de vez em quando ajeita as penas: o mesmo "pousada" da partida (eagle.gd _perch), sem a
## física (o saguão não tem chão de colisão). Quando o dono chega com uma entrada (ou a águia acabou de ser equipada),
## ela aparece voando lá do alto e pousa do lado dele (a mesma curva de pouso da partida, _follow_path).
##  - dono: () -> Node3D, o personagem (o meu troca na tela PERSONAGENS);
##  - entrada: () -> bool, a entrada do dono tocando (ou ele escondido esperando ela): some e depois chega voando;
##  - espera: () -> bool, tela cheia por cima do saguão: a chegada voando espera para ser vista;
##  - off: onde ela fica, em relação aos pés do dono; olhar: para onde fica virada. Se o lugar muda com ela pousada
##    (a equipe mudou e o dono trocou de vaga, ou o lugar dela mudou), ela vai com um pulo curto batendo as asas.
extends "res://scripts/eagle.gd"

const ESC := 0.8               # o mesmo tamanho do vestuário e do perfil (cabe do lado do personagem na câmera)

var dono: Callable
var entrada: Callable
var espera: Callable
var off := Vector3(0.5, 0.0, -0.7)   # a minha: do lado direito, um pouco atrás (medido na tela: não cobre ninguém nem a interface)
var olhar := 2.35              # de frente para a câmera, virada um pouco para o dono (que fica à esquerda dela)
var chegar := false            # a próxima vez que aparecer vem voando (senão já aparece pousada)

func _ready() -> void:
	super()
	scale = Vector3.ONE * ESC
	_sfx.max_db = -8.0                 # no saguão o grito e o pouso ficam baixinhos (a música está tocando)
	_wing.max_db = -14.0
	st = St.HIDDEN
	visible = false

func _lugar(d: Node3D) -> Vector3:
	return d.global_position + off

func _esconder() -> void:
	if st != St.HIDDEN or visible:
		st = St.HIDDEN
		visible = false

## já pousada no lugar (o saguão abriu, ou voltou de uma tela cheia)
func _pousada(d: Node3D) -> void:
	st = St.PERCH
	amp = 0.0
	fold_ = 1.0
	pitch_ = STAND
	roll_ = 0.0
	leg_ = LEG_UP
	yaw_ = olhar
	vel = Vector3.ZERO
	_path = {}
	_head_t = randf_range(0.5, 2.0)
	_g_next = randf_range(3.0, 9.0)
	global_position = _lugar(d) + Vector3(0, -_pes_pousada * ESC, 0)
	visible = true

## chega voando: sai lá do alto, atrás e do lado de fora da tela, plana até o dono, freia batendo as asas e pousa
func _chegada(d: Node3D) -> void:
	var g := _lugar(d)
	var p1 := g + Vector3(0, -_pes_pousada * ESC, 0)
	# vem do alto e do lado dela (fora da tela), passando na frente dos parceiros que ficam atrás
	var lado := 1.0 if off.x >= 0.0 else -1.0
	var p0 := g + Vector3(5.0 * lado, 6.0, -3.0)
	var dist := p0.distance_to(p1)
	var T := clampf(dist / 6.5, 1.4, 3.6)
	vel = (p1 - p0).normalized() * 7.0
	var v1 := Vector3(-sin(olhar), 0, -cos(olhar)) * 0.8 + Vector3(0, -0.4, 0)
	global_position = p0
	yaw_ = atan2(-vel.x, -vel.z)
	pitch_ = 0.0
	roll_ = 0.0
	fold_ = 0.0
	leg_ = TUCK
	amp = 0.5
	_path = {"p0": p0, "v0": vel, "p1": p1, "v1": v1, "T": T, "t": 0.0, "land": true, "yaw": olhar, "snd": false}
	_land_at = d.global_position
	st = St.LAND
	visible = true

## o lugar mudou com ela pousada: um pulo curto, batendo as asas, até o lugar novo (a mesma curva do pouso)
func _pulo(g: Vector3) -> void:
	var p0 := global_position
	var p1 := g + Vector3(0, -_pes_pousada * ESC, 0)
	var h := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var dist := h.length()
	var dir := h / maxf(dist, 0.001)
	var T := clampf(0.45 + dist * 0.25, 0.55, 1.4)
	vel = Vector3(0, 2.6 + dist * 0.6, 0) + dir * minf(dist / T, 4.0)
	amp = 0.7
	_path = {"p0": p0, "v0": vel, "p1": p1, "v1": dir * 0.6 + Vector3(0, -1.2, 0), "T": T, "t": 0.0, "land": true, "yaw": olhar, "snd": false, "hop": true}
	st = St.LAND

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var d: Node3D = dono.call() if dono.is_valid() else null
	if d == null or not is_instance_valid(d) or not d.is_inside_tree():
		_esconder()
		return
	if entrada.is_valid() and bool(entrada.call()):
		chegar = true                  # a entrada do dono: ela some e chega voando depois
		_esconder()
		return
	if not d.is_visible_in_tree():
		_esconder()                    # o dono escondido por outro motivo: volta pousada, sem voar
		return
	if st == St.HIDDEN:
		if chegar:
			if espera.is_valid() and bool(espera.call()):
				return                 # tela cheia por cima: a chegada espera para ser vista
			chegar = false
			_chegada(d)
		else:
			_pousada(d)
	var op := d.global_position
	_land_at = op                      # (a pousada da partida decola se o dono se afastar; aqui nunca)
	_o_vel = Vector3.ZERO
	recon_t = 0.0
	if st == St.LAND:
		_follow_path(dt, op)
	elif st == St.PERCH:
		var p := _lugar(d)
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() > 0.15:
			_pulo(p)
			_follow_path(dt, op)
		else:
			_perch(dt, op)
			# os pés ficam no chão enquanto o corpo se ajeita (logo depois do pouso o corpo ainda está inclinado)
			var y := lerpf(global_position.y, p.y - _feet_y() * ESC, minf(1.0, dt * 30.0))   # rápido: o pé não afunda enquanto o corpo endireita
			global_position = Vector3(p.x, y, p.z)
	else:
		_pousada(d)                    # (decolar/voar não existe no saguão)
	_animate(dt)
	preload("res://scripts/perf.gd").add("aguia", t0)
