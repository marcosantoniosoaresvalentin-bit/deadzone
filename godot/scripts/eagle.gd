## ÁGUIA DE RECONHECIMENTO: o pet que acompanha o jogador a partida inteira.
##  - o dono anda: ela voa perto (atrás e ao lado), bate as asas quando precisa subir ou acelerar e plana
##    no resto; inclina nas curvas;
##  - o dono para: ela escolhe um lugar livre do lado dele (no chão, ou em cima do telhado se ele estiver
##    debaixo de um), desce planando, freia batendo forte as asas com as pernas para a frente e pousa;
##    no chão dobra as asas, fica em pé e olha em volta; de vez em quando ajeita as penas;
##  - o dono volta a andar: ela pula, bate as asas forte e sobe de novo;
##  - reconhecimento (recon): decola (se estiver pousada), sobe uns 32 m e acompanha o dono lá de cima
##    por 10 s, depois desce e volta ao normal.
## O modelo tem esqueleto (assets/pet/aguia_rig.glb, 24 ossos) e as animações são clipes feitos no kit da águia
## (assets/pet/aguia_anim.json): bater e planar, freada do pouso, pernas recolhidas/esticadas, curva, planeio alto do
## reconhecimento, e pousada com respiração e gestos (sacudir as penas, espreguiçar, inclinar a cabeça, rabo, passo,
## ajeitar as asas). aguia_rig.gd mistura tudo a partir do estado daqui (amp, fase, fold, pernas, freada, curva, olhar).
extends Node3D

const RIG := preload("res://scripts/aguia_rig.gd")
const S := 2.0                 # escala do modelo: envergadura ~2 m, como uma águia de verdade
const STAND := 0.0             # corpo inclinado quando pousada (rad): a postura em pé vem do clipe "perch"
const TUCK := 0.0              # pernas recolhidas no voo (nível das pernas: 0 recolhidas, 1 esticadas, 2 em pé)
const LEG_UP := 2.0            # pousada: em pé
## gestos da pousada e o peso de cada um no sorteio
## gestos que a pousada faz sozinha (peso do sorteio). Sem "stretch" (perna e asa esticadas para trás: parecia o pé
## flutuando e a asa quebrada) e sem "shake" (sacudir: as penas pareciam bugadas). Os gestos comprados da águia
## (aguia_gestos.gd: Mortal no Ar e Voo Real) são voos no saguão (aguia_pousada.gd), pela roda dela
const GESTOS := {"tilt": 3.0, "tail": 2.0, "shrug": 2.0}
const RECON_TIME := 10.0
const RECON_H := 32.0
enum St { HIDDEN, FLY, LAND, PERCH, TAKEOFF, RECON }

var src: Callable              # () -> {pos: Vector3 (pés do dono), mode: 0 some / 1 normal, yaw: float}
var st := St.HIDDEN
var recon_t := 0.0             # segundos de reconhecimento que faltam
var vel := Vector3.ZERO
var body: Node3D
var mesh: MeshInstance3D
var mat: ShaderMaterial
var sk: Skeleton3D
var rig: RefCounted            # aguia_rig.gd
var _pes_pousada := 0.0        # pés abaixo do centro, em pé (já na escala S)
var flare_ := 0.0              # freada do pouso (0..1)
var _t := 0.0                  # relógio dos clipes em laço
var _g := ""                   # gesto tocando
var _g_t := 0.0
var _g_dur := 0.0
var _g_esp := false            # gesto espelhado (lado direito)
var _g_ult := ""
var _g_next := 6.0
var _g_k := 1.0                 # peso do gesto (cai para 0 em 0,3 s quando o gesto é cortado)
var _g_corte := false
var _vit := false              # vitrine (perfil/vestuário): só pousada, sem dono
var _vit_chao := 0.0
var yaw_ := 0.0
var pitch_ := 0.0
var roll_ := 0.0
var bank_rig := 1.0            # quanto da pose de curva do esqueleto vai junto com a inclinação do corpo (1 = toda)
var phase := 0.0
var fase_alvo := -1.0          # >= 0: a batida vai até essa fase e para nela (o pouso perto do chão: asas no alto)
var amp := 0.0
var fold_ := 1.0
var leg_ := TUCK
var head_ := 0.0
var _head_to := 0.0
var _head_t := 0.0
var _beat := true
var _beat_t := 0.0
var _o_pos := Vector3.INF
var _o_vel := Vector3.ZERO
var _o_yaw := 0.0
var _still := 0.0
var _path := {}
var _land_at := Vector3.ZERO   # onde o dono estava quando ela pousou
var _ray_t := 0.0
var _top := 0.0                # chão/telhado embaixo do lugar onde ela quer voar
var _floor_here := -1e9        # chão embaixo dela
var _sfx: AudioStreamPlayer3D
var _wing: AudioStreamPlayer3D
var _orbit := 0.0
var _recon_cry := false
var _visible := true
var skin := ""                 # visual: "" a águia de sempre · "fogo" a Águia de Fogo (pets.gd SKIN). Definir antes do
                               # add_child, ou trocar depois com set_skin()
var _fx: Node3D = null         # o visual da skin (aguia_fogo.gd: material, peças presas nos ossos, chamas, brasas, luz)

func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	var sc: Node3D = load("res://assets/pet/aguia_rig.glb").instantiate()
	sc.rotation.y = PI * 0.5              # bico do modelo (+X) para a frente do nó (-Z)
	sc.scale = Vector3.ONE * S
	body.add_child(sc)
	sk = _find(sc, "Skeleton3D")
	mesh = _find(sc, "MeshInstance3D")
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/pet/aguia_pele.gdshader")
	mat.set_shader_parameter("tex_albedo", load("res://assets/pet/aguia_aguia_0.jpg"))
	mat.set_shader_parameter("tex_orm", load("res://assets/pet/aguia_aguia_1.jpg"))
	mat.set_shader_parameter("tex_normal", load("res://assets/pet/aguia_aguia_2.jpg"))
	if mesh:
		mesh.material_override = mat
		mesh.extra_cull_margin = 0.5      # asas abertas e pernas esticadas saem um pouco da caixa do modelo
	rig = RIG.new()
	if sk == null or not rig.setup(sk):
		rig = null
	if rig:
		rig.update({"fold": 1.0, "legs": LEG_UP, "t": 0.0})
		_pes_pousada = _feet_y()
	_sfx = _player3d(-2.0, 30.0)
	_wing = _player3d(-9.0, 8.0)
	_wing.stream = load("res://assets/sfx/pet/asa.ogg")
	if skin != "":
		_skin_aplicar()
	visible = false

## troca o visual sem recriar a águia (equipar a outra no Inventário > PET, o cartão de um parceiro que mudou)
func set_skin(s: String) -> void:
	if s == skin and (s == "" or _fx != null):
		return
	skin = s
	if is_node_ready():
		_skin_aplicar()

func _skin_aplicar() -> void:
	if _fx and is_instance_valid(_fx):
		if _fx.has_method("desmontar"):
			_fx.call("desmontar")
		_fx.queue_free()
	_fx = null
	if mesh:
		mesh.material_override = mat
	if skin == "fogo":
		_fx = load("res://scripts/aguia_fogo.gd").new()
		add_child(_fx)
		_fx.call("montar", self)

func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r:
			return r
	return null

func _player3d(db: float, unit: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.volume_db = db
	a.unit_size = unit
	a.max_distance = unit * 9.0
	a.bus = "Master"
	add_child(a)
	return a

func _play(snd: String, pitch := 1.0) -> void:
	_sfx.stream = load("res://assets/sfx/pet/%s.ogg" % snd)
	_sfx.pitch_scale = pitch * randf_range(0.96, 1.04)
	_sfx.play()

## prévia de um gesto da águia na vitrine (Inventário > PET): os dois são voos (o Mortal no Ar sobe e gira no ar; o
## Voo Real dá a volta no dono) e só dá para ver no saguão: a águia para o gesto que estiver fazendo e devolve false
func emote_vitrine(_gid: String) -> bool:
	if not _vit or st != St.PERCH or rig == null:
		return false
	cortar_gesto()
	return false

## para o gesto que está tocando (volta suave para a pousada)
func cortar_gesto() -> void:
	if _g != "":
		_g_corte = true

## botão de reconhecimento (ou o parceiro ligou o dele)
func start_recon() -> void:
	recon_t = RECON_TIME
	_recon_cry = false
	_orbit = randf() * TAU
	_play("grito")
	if st == St.PERCH:
		_takeoff()
	elif st != St.TAKEOFF and st != St.HIDDEN:
		st = St.RECON

func _process_dz(dt: float) -> void:
	if not src.is_valid():
		return
	var o: Dictionary = src.call()
	var op: Vector3 = o.get("pos", Vector3.ZERO)
	var mode := int(o.get("mode", 0))
	_o_yaw = float(o.get("yaw", _o_yaw))
	# velocidade do dono (suavizada)
	if _o_pos == Vector3.INF:
		_o_pos = op
	var ov := (op - _o_pos) / maxf(dt, 0.001)
	if ov.length() > 80.0:
		ov = Vector3.ZERO                 # teletransporte (renasceu, entrou no veículo...)
	_o_vel = _o_vel.lerp(ov, minf(1.0, dt * 4.0))
	_o_pos = op
	var hs := Vector2(_o_vel.x, _o_vel.z).length()
	_still = _still + dt if hs < 0.5 else 0.0
	if recon_t > 0.0:
		recon_t = maxf(0.0, recon_t - dt)
	# some no avião, na queda e no paraquedas; volta chegando do alto
	if mode == 0:
		if st != St.HIDDEN:
			st = St.HIDDEN
			visible = false
		return
	if st == St.HIDDEN or global_position.distance_to(op) > 170.0:
		_arrive(op)
	_ray_t -= dt
	if _ray_t <= 0.0:
		_ray_t = 0.2
		_probe(op)
	match st:
		St.FLY, St.RECON:
			_fly(dt, op)
		St.LAND, St.TAKEOFF:
			_follow_path(dt, op)
		St.PERCH:
			_perch(dt, op)
	_animate(dt)

## aparece vindo do alto, atrás do dono
func _arrive(op: Vector3) -> void:
	var back := Vector3(sin(_o_yaw), 0, cos(_o_yaw))
	global_position = op + back * 14.0 + Vector3(0, 22, 0)
	vel = -back * 10.0 + Vector3(0, -3, 0)
	yaw_ = _o_yaw
	fold_ = 0.0
	leg_ = TUCK
	pitch_ = 0.0
	st = St.RECON if recon_t > 0.0 else St.FLY
	visible = true

## chão ou telhado embaixo de um ponto (do alto para baixo; gente e veículos não contam)
func _down(x: float, z: float, from_y: float, to_y: float) -> float:
	var w := get_world_3d()
	var rq := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, to_y, z), 1)
	var ex: Array[RID] = []
	for i in 3:
		rq.exclude = ex
		var h := w.direct_space_state.intersect_ray(rq)
		if h.is_empty():
			return -1e9
		if h.collider is StaticBody3D:
			return (h.position as Vector3).y
		ex.append(h.rid)
	return -1e9

func _clear(a: Vector3, b: Vector3) -> bool:
	var rq := PhysicsRayQueryParameters3D.create(a, b, 1)
	var ex: Array[RID] = []
	for i in 3:
		rq.exclude = ex
		var h := get_world_3d().direct_space_state.intersect_ray(rq)
		if h.is_empty():
			return true
		if h.collider is StaticBody3D:
			return false
		ex.append(h.rid)
	return true

## altura do que tem embaixo (para voar por cima das casas e dos morros)
func _probe(op: Vector3) -> void:
	var t := _target(op)
	var a := _down(t.x, t.z, op.y + 60.0, op.y - 30.0)
	var p := global_position
	var ahead := p + Vector3(vel.x, 0, vel.z) * 0.8
	var b := _down(ahead.x, ahead.z, maxf(p.y, op.y) + 60.0, op.y - 40.0)
	_floor_here = _down(p.x, p.z, p.y + 2.0, p.y - 80.0)
	_top = maxf(maxf(a, b), op.y)

## para onde ela quer ir no voo
func _target(op: Vector3) -> Vector3:
	var hs := Vector2(_o_vel.x, _o_vel.z)
	var f := Vector3(-sin(_o_yaw), 0, -cos(_o_yaw))
	if hs.length() > 1.0:
		f = Vector3(hs.x, 0, hs.y).normalized()
	var r := f.cross(Vector3.UP)
	if st == St.RECON:
		return op + Vector3(cos(_orbit), 0, sin(_orbit)) * 10.0
	return op + r * 2.4 - f * 2.0 + _o_vel * 0.35

func _fly(dt: float, op: Vector3) -> void:
	var recon := st == St.RECON
	if recon and recon_t <= 0.0:
		st = St.FLY
		recon = false
	elif not recon and recon_t > 0.0:
		st = St.RECON
		recon = true
	var t := _target(op)
	if recon:
		_orbit += dt * 0.32
		t.y = _top + RECON_H
		if not _recon_cry and global_position.y > _top + RECON_H - 6.0:
			_recon_cry = true
			_play("grito", 0.94)
	else:
		t.y = _top + 3.3
	var p := global_position
	var d := t - p
	var maxs := maxf(14.0, Vector2(_o_vel.x, _o_vel.z).length() + 12.0)
	if recon:
		maxs = maxf(maxs, 22.0)
	var want := d * 1.4 + Vector3(_o_vel.x, 0, _o_vel.z)
	if want.length() > maxs:
		want = want.normalized() * maxs
	var acc := 16.0 if d.length() < 40.0 else 40.0
	var old := vel
	vel = vel.move_toward(want, acc * dt)
	p += vel * dt
	# nunca entra no chão
	if _floor_here > -1e8 and p.y < _floor_here + 1.2:
		p.y = _floor_here + 1.2
		vel.y = maxf(vel.y, 0.0)
	global_position = p
	_orient(dt, old, 1.0)
	# esforço das asas: subir, acelerar e voar devagar cansam; o resto é planado
	var hsp := Vector2(vel.x, vel.z).length()
	var need := 0.3 + clampf(vel.y * 0.12, -0.4, 0.6) + clampf((8.0 - hsp) * 0.06, 0.0, 0.45) + clampf((vel - old).length() / dt * 0.02, 0.0, 0.3)
	_beat_t -= dt
	if _beat_t <= 0.0:
		_beat = not _beat if need < 0.62 else true
		_beat_t = randf_range(1.0, 1.7) if _beat else randf_range(1.4, 3.0)
	var a_to := clampf(need, 0.45, 1.0) if _beat or need >= 0.62 else 0.0
	amp = move_toward(amp, a_to, dt * 2.5)
	fold_ = move_toward(fold_, 0.0, dt * 3.0)
	leg_ = move_toward(leg_, TUCK, dt * 2.0)
	flare_ = move_toward(flare_, 0.0, dt * 3.0)
	head_ = lerpf(head_, 0.0, minf(1.0, dt * 3.0))
	# dono parado: desce para pousar do lado dele
	if not recon and _still > 1.0:
		_land(op)

## gira para onde voa, inclina nas curvas e aponta o bico para cima/baixo conforme sobe/desce
func _orient(dt: float, old: Vector3, k: float) -> void:
	var h := Vector2(vel.x, vel.z)
	var ny := yaw_
	if h.length() > 0.6:
		ny = atan2(-vel.x, -vel.z)
	var turn := wrapf(ny - yaw_, -PI, PI)
	yaw_ = lerp_angle(yaw_, ny, minf(1.0, dt * 3.5))
	var rate := turn * 3.5
	var p_to := clampf(atan2(vel.y, maxf(h.length(), 2.0)) * 0.6, -0.45, 0.4)
	pitch_ = lerpf(pitch_, p_to * k, minf(1.0, dt * 3.0))
	var r_to := clampf(rate * h.length() * 0.05, -0.75, 0.75)    # >0: curva para a esquerda, asa esquerda baixa
	roll_ = lerpf(roll_, r_to * k, minf(1.0, dt * 3.0))

## lugar para pousar do lado do dono: chão livre (com céu aberto em cima) ou o telhado em cima dele
func _land_spot(op: Vector3) -> Vector3:
	var f := Vector3(-sin(_o_yaw), 0, -cos(_o_yaw))
	var r := f.cross(Vector3.UP)
	var chest := op + Vector3(0, 1.2, 0)
	var roof := not _clear(chest + Vector3(0, 0.6, 0), chest + Vector3(0, 40, 0))
	for off in [r * 1.7 - f * 0.9, -r * 1.7 - f * 0.9, -f * 2.0, r * 2.2, -r * 2.2, f * 2.0]:
		var q: Vector3 = op + off
		if roof:
			var y := _down(q.x, q.z, op.y + 45.0, op.y + 2.0)
			if y > -1e8:
				return Vector3(q.x, y, q.z)
			continue
		var g := _down(q.x, q.z, op.y + 1.5, op.y - 3.0)
		if g < -1e8 or absf(g - op.y) > 1.2:
			continue
		var gp := Vector3(q.x, g, q.z)
		if _clear(chest, gp + Vector3(0, 0.5, 0)) and _clear(gp + Vector3(0, 0.4, 0), gp + Vector3(0, 25, 0)):
			return gp
	return Vector3.INF

func _land(op: Vector3) -> void:
	var g := _land_spot(op)
	if g == Vector3.INF:
		return
	# vira para o mesmo lado do dono, um pouco para fora
	var f := Vector3(-sin(_o_yaw), 0, -cos(_o_yaw))
	var face := (f + (g - op).normalized() * 0.6)
	face.y = 0.0
	var end_yaw := atan2(-face.x, -face.z)
	var p1 := g + Vector3(0, -_pes_pousada, 0)
	var dist := global_position.distance_to(p1)
	var T := clampf(dist / 6.5, 1.4, 3.6)
	var v1 := Vector3(-sin(end_yaw), 0, -cos(end_yaw)) * 0.8 + Vector3(0, -0.4, 0)
	_path = {"p0": global_position, "v0": vel, "p1": p1, "v1": v1, "T": T, "t": 0.0, "land": true, "yaw": end_yaw, "snd": false, "g": g}
	_land_at = op
	st = St.LAND

func _takeoff() -> void:
	var to := Vector3(-sin(yaw_), 0, -cos(yaw_))
	var hv := Vector3(_o_vel.x, 0, _o_vel.z)
	if hv.length() > 1.0:
		to = (to + hv.normalized() * 1.5).normalized()
	var p0 := global_position
	var p1 := p0 + to * 3.2 + Vector3(0, 3.0, 0)
	_path = {"p0": p0, "v0": Vector3(0, 4.0, 0) + to * 1.0, "p1": p1, "v1": to * 6.0 + Vector3(0, 2.5, 0), "T": 0.9, "t": 0.0, "land": false}
	st = St.TAKEOFF
	_play("decolar")

## pouso e decolagem: curva suave (Hermite) do ponto de saída ao de chegada
func _follow_path(dt: float, op: Vector3) -> void:
	var P := _path
	P.t = float(P.t) + dt
	var T: float = P.T
	var u := clampf(float(P.t) / T, 0.0, 1.0)
	var u2 := u * u
	var u3 := u2 * u
	var p0: Vector3 = P.p0
	var p1: Vector3 = P.p1
	var v0: Vector3 = P.v0
	var v1: Vector3 = P.v1
	var pos := p0 * (2 * u3 - 3 * u2 + 1) + v0 * T * (u3 - 2 * u2 + u) + p1 * (-2 * u3 + 3 * u2) + v1 * T * (u3 - u2)
	var old := vel
	vel = (p0 * (6 * u2 - 6 * u) + v0 * T * (3 * u2 - 4 * u + 1) + p1 * (-6 * u2 + 6 * u) + v1 * T * (3 * u2 - 2 * u)) / T
	global_position = pos
	if bool(P.land):
		# planando, depois freia: bico para cima, asas fortes e rápidas, pernas para a frente
		var flare := smoothstep(0.55, 0.9, u)
		_orient(dt, old, 1.0 - flare)
		yaw_ = lerp_angle(yaw_, float(P.yaw), flare * minf(1.0, dt * 4.0))
		pitch_ = lerpf(pitch_, 0.85, flare * minf(1.0, dt * 6.0))
		roll_ = lerpf(roll_, 0.0, flare)
		amp = move_toward(amp, 0.3 + flare * 0.75, dt * 3.0)
		flare_ = flare
		if bool(P.get("hop", false)):
			leg_ = lerpf(LEG_UP, 1.0, sin(PI * u))          # pulinho no saguão: as pernas só esticam e voltam
		else:
			leg_ = smoothstep(0.45, 0.85, u)                 # recolhidas -> esticadas para a frente
		fold_ = move_toward(fold_, 0.0, dt * 6.0)
		if not bool(P.snd) and float(P.t) > T - 0.62:
			P.snd = true
			_play("pousar")
		# o dono saiu andando antes dela pousar: desiste e volta a voar
		if u < 0.85 and _still <= 0.0 and Vector2(_o_vel.x, _o_vel.z).length() > 2.0:
			st = St.FLY
			return
		if u >= 1.0:
			st = St.PERCH
			vel = Vector3.ZERO
			_head_t = 0.8
			_g_next = randf_range(4.0, 8.0)
			# (sem o gesto de ajeitar as asas ao chegar: com a forma corrigida das asas dobradas ele espetava penas)
	else:
		# decolagem: pula, abre as asas e bate forte subindo; as pernas recolhem
		_orient(dt, old, 1.0)
		pitch_ = lerpf(STAND, 0.25, smoothstep(0.0, 0.6, u))
		fold_ = move_toward(fold_, 0.0, dt * 5.0)
		amp = move_toward(amp, 1.0, dt * 8.0)
		flare_ = 0.0
		leg_ = LEG_UP * (1.0 - smoothstep(0.1, 0.8, u))     # em pé -> empurra o chão -> recolhidas
		if u >= 1.0:
			st = St.RECON if recon_t > 0.0 else St.FLY
			_beat = true
			_beat_t = 1.2

## pousada: asas dobradas, em pé, olhando em volta; de vez em quando um gesto
func _perch(dt: float, op: Vector3) -> void:
	_pousada_tick(dt, op)
	# fica de pé no chão (o corpo se ajeita, os pés ficam no lugar)
	var p := global_position
	p.y = lerpf(p.y, _path.get("g", p).y - _feet_y(), minf(1.0, dt * 30.0)) if _path.has("g") else p.y
	global_position = p
	if recon_t > 0.0 or op.distance_to(_land_at) > 2.0 or Vector2(_o_vel.x, _o_vel.z).length() > 1.8:
		_takeoff()

## o que a pousada faz em qualquer lugar (partida, saguão, vitrine): asas fecham, corpo em pé, olhar e gestos.
## alvo: para onde às vezes olha (o dono); INF = ninguém
func _pousada_tick(dt: float, alvo: Vector3) -> void:
	amp = move_toward(amp, 0.0, dt * 4.0)
	# rápido, e mais ainda no meio: meio dobradas as penas amassam (a forma "dobrada" só vale no fim)
	fold_ = move_toward(fold_, 1.0, dt * (8.0 if fold_ > 0.25 and fold_ < 0.85 else 3.5))
	pitch_ = move_toward(pitch_, STAND, dt * 1.9)        # a freada vinha inclinada: endireita junto com as asas
	roll_ = lerpf(roll_, 0.0, minf(1.0, dt * 5.0))
	leg_ = move_toward(leg_, LEG_UP, dt * 4.0)
	flare_ = move_toward(flare_, 0.0, dt * 4.0)
	# olhar: vira rápido e segura (como as aves de rapina), às vezes para o dono
	_head_t -= dt
	if _head_t <= 0.0:
		_head_t = randf_range(1.0, 3.8)
		var lado := -1.0 if _head_to > 0.0 else 1.0
		_head_to = clampf(_head_to * 0.3 + lado * randf_range(0.3, 1.0), -1.0, 1.0) if randf() < 0.75 else randf_range(-0.3, 0.3)
		if alvo != Vector3.INF and randf() < 0.35:
			var to := alvo - global_position
			_head_to = clampf(wrapf(atan2(-to.x, -to.z) - yaw_, -PI, PI), -1.0, 1.0)
	head_ = lerpf(head_, _head_to, minf(1.0, dt * 9.0))
	# gestos
	if _g == "" and fold_ > 0.97 and leg_ > 1.95:
		_g_next -= dt
		if _g_next <= 0.0:
			_g_next = randf_range(5.0, 11.0)
			var tot := 0.0
			var opc := []
			for k in GESTOS:
				if k != _g_ult and RIG.duracao(k) > 0.0:
					opc.append(k)
					tot += float(GESTOS[k])
			var r := randf() * tot
			for k in opc:
				r -= float(GESTOS[k])
				if r <= 0.0:
					_gesto(k)
					break

func _gesto(nm: String) -> void:
	if rig == null:
		return
	var d: float = RIG.duracao(nm)
	if d <= 0.0:
		return
	_g = nm
	_g_t = 0.0
	_g_dur = d
	_g_k = 1.0
	_g_corte = false
	_g_esp = (nm == "stretch" or nm == "step") and randf() < 0.5
	_g_ult = nm

## altura dos pés (ponta dos dedos mais baixa) em relação ao centro do nó, agora, sem a escala do nó
func _feet_y() -> float:
	if rig == null:
		return -0.45
	var y := INF
	var bb := body.basis
	for k in 2:
		var p: Vector3 = rig.pe(k)
		var q := bb * (Vector3(p.z, p.y, -p.x) * S)   # modelo -> nó: o modelo está girado 90° (bico para -Z)
		y = minf(y, q.y)
	return y

## vitrine do perfil e do vestuário: pousada parada num lugar (pos = no chão), olhando em volta e fazendo gestos
func vitrine(pos: Vector3, olhar_yaw: float, esc: float) -> void:
	_vit = true
	_vit_chao = pos.y
	scale = Vector3.ONE * esc
	st = St.PERCH
	amp = 0.0
	fold_ = 1.0
	leg_ = LEG_UP
	pitch_ = STAND
	roll_ = 0.0
	yaw_ = olhar_yaw
	_head_t = randf_range(0.4, 1.2)
	_g_next = randf_range(2.0, 4.0)
	visible = true
	position = Vector3(pos.x, pos.y - _pes_pousada * esc, pos.z)
	_animate(0.0)

func _vitrine(dt: float) -> void:
	_pousada_tick(dt, Vector3.INF)
	position.y = lerpf(position.y, _vit_chao - _feet_y() * scale.y, minf(1.0, dt * 10.0))
	_animate(dt)

func _animate(dt: float) -> void:
	# (parada ou pousada nada muda: sem reescrever a mesma rotação)
	var br := Vector3(pitch_, 0, roll_)
	if body.rotation != br:
		body.rotation = br
	var ry := Vector3(0, yaw_, 0)
	if rotation != ry:
		rotation = ry
	var cam := get_viewport().get_camera_3d()
	var far := cam != null and cam.global_position.distance_to(global_position) > 220.0
	if mesh:
		mesh.visible = not far
	if _fx and _fx.visible == far:
		_fx.visible = not far             # o visual da skin some junto (longe não desenha nem solta brasas)
	if far or rig == null:
		return
	# batida (fase 0..1; 0 = asas no alto, começo da descida): mais rápida quanto mais força
	var freq := 2.3 + amp * 0.9          # batidas por segundo (águia de verdade: ~2,3 a 3,2)
	var ph0 := phase
	var bateu := false
	if fase_alvo >= 0.0:
		# (o pouso perto do chão: a batida para com as asas no alto, pelo caminho mais curto — sem descer nelas)
		var falta := wrapf(fase_alvo - phase, -0.5, 0.5)
		phase = fposmod(phase + clampf(falta, -dt * freq, dt * freq), 1.0)
	else:
		phase = fposmod(phase + dt * freq, 1.0)
		bateu = phase < ph0
	_t += dt
	var gn := ""
	if _g != "":
		_g_t += dt
		if _g_corte:
			_g_k -= dt / 0.3
		if _g_t >= _g_dur or _g_k <= 0.0:
			_g = ""
			_g_k = 1.0
			_g_corte = false
		else:
			gn = _g
	rig.update({"gk": _g_k, "amp": amp, "phase": phase, "fold": fold_, "legs": leg_, "flare": flare_, "bank": roll_ * bank_rig if fold_ < 1.0 else 0.0,
		"head_yaw": head_, "t": _t, "recon": st == St.RECON, "takeoff": st == St.TAKEOFF,
		"gesto": gn, "tg": _g_t, "espelho": _g_esp})
	_dobrada(dt, gn)
	# barulho das asas a cada batida forte (no alto da batida, quando começa a descer)
	if bateu and amp > 0.55 and st != St.TAKEOFF and not (st == St.LAND and _path.get("snd", false)):
		_wing.pitch_scale = randf_range(0.92, 1.08)
		_wing.volume_db = -14.0 + amp * 6.0
		_wing.play()

## a forma corretiva "dobrada" da malha (assets/pet/aguia_rig.glb): com ela as asas dobradas assentam lisas no corpo
## (sem as penas amassadas e a "asa na cintura" da dobra só pelos ossos). Só vale com as asas (quase) todas dobradas:
## liga no fim da dobra (fold 0,8 -> 1), seguindo a dobra sem atraso (a dobra já é macia; com atraso a asa ficava
## dobrada sem a forma por uns quadros, com penas soltas), e some em 0,2 s nos gestos que abrem as asas pousada
const DOBRADA_ABRE := ["em_grito", "stretch"]
var _db_i := -2                # índice da forma (-1: a malha não tem; -2: ainda não procurou)
var _db_w := -1.0
var _db_g := 1.0               # 1 = sem gesto que abre as asas
func _dobrada(dt: float, gn: String) -> void:
	if _db_i == -2:
		_db_i = mesh.find_blend_shape_by_name(&"dobrada") if mesh else -1
	if _db_i < 0:
		return
	_db_g = move_toward(_db_g, 0.0 if gn in DOBRADA_ABRE else 1.0, dt * 5.0)
	var w := smoothstep(0.8, 1.0, fold_) * _db_g
	if absf(w - _db_w) > 0.001:
		_db_w = w
		mesh.set_blend_shape_value(_db_i, w)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	if _vit:
		_vitrine(dt)
	else:
		_process_dz(dt)
	preload("res://scripts/perf.gd").add("aguia", t0)
