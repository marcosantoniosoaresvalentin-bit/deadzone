## Paraquedas: velame retangular (asa "ram-air") com as linhas — modelo "paraglider-red-ridge" da
## SwissAirfields (CC0), o mesmo do jogo antigo. O tecido mexe no shader (canopy.gdshader):
##  - open(): sai amassado e estreito, infla e dá um tranco até abrir de vez (1,6 s);
##  - update(): segue o jogador; inclina para o lado da curva (o lado de dentro abaixa o bordo de fuga,
##    como quem puxa o freio), arfa ao mergulhar/frear e acompanha a direção com atraso de mola;
##  - collapse(): ao pousar o velame murcha, cai para a frente e some.
extends Node3D

const SCENE := "res://assets/vehicles/parachute.glb"
const SHADER := preload("res://assets/vehicles/canopy.gdshader")
static var _mesh: Mesh = null
static var _tex := []

var mats: Array = []
var state := 0          # 0 guardado, 1 aberto, 2 murchando
var t := 0.0
var opening := 0.0
var gone := 0.0
var roll := 0.0
var rv := 0.0
var pitch := 0.6
var pv := 0.0
var yaw_ := 0.0
var turn := 0.0
var dive := 0.0
var _drift := Vector3.ZERO
## travadas (0.99.183): nomes prontos (texto virava nome novo a cada chamada), o "aberto" só vai até encher e o
## resto só é mandado quando muda ou quando o velame está perto e na tela (bots longe: só a posição)
const U_T := &"uT"
const U_OPEN := &"uOpen"
const U_TURN := &"uTurn"
const U_DIVE := &"uDive"
var _cheio := false       # já encheu: "uOpen" ficou em 1 e não precisa mais ir
var _env := false         # uT/uTurn/uDive estão em dia no material (perto); longe deixa de mandar
var _turn_env := 0.0
var _dive_env := 0.0
var solto := false        # ninguém guarda mais este velame: se apaga sozinho quando acabar de murchar

func _ready() -> void:
	if _mesh == null:
		var ps: PackedScene = load(SCENE)
		if ps:
			var n := ps.instantiate()
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				_mesh = (mi as MeshInstance3D).mesh
				break
			if _mesh:
				for i in _mesh.get_surface_count():
					var m := _mesh.surface_get_material(i)
					_tex.append((m as BaseMaterial3D).albedo_texture if m is BaseMaterial3D else null)
			n.free()
	if _mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	# o modelo vem com a frente em -X e a origem no topo: gira e põe a origem onde as linhas se encontram
	var R := Basis(Vector3.UP, PI * 0.5)
	mi.transform = Transform3D(R, -(R * Vector3(-0.196, -6.485, 0.0)))
	mi.extra_cull_margin = 6.0        # o shader mexe nos vértices: não some da tela antes da hora
	for i in _mesh.get_surface_count():
		var sm := ShaderMaterial.new()
		sm.shader = SHADER
		if i < _tex.size() and _tex[i]:
			sm.set_shader_parameter("tex", _tex[i])
		sm.set_shader_parameter("lines", i > 0)
		mi.set_surface_override_material(i, sm)
		mats.append(sm)
	add_child(mi)
	visible = false
	set_process(false)        # só anima sozinho murchando (collapse liga, o fim desliga)

## cores do velame (a = faixas, b = fundo)
func colors(a: Color, b: Color) -> void:
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("colA", a)
		(m as ShaderMaterial).set_shader_parameter("colB", b)

## skin do inventário (veh_skin.gd, tipo "paraquedas"); "" = cores normais
func skin(id: String) -> void:
	var tex: Texture2D = null
	var lc := Color(0, 0, 0)
	var VS = preload("res://scripts/veh_skin.gd")
	var cc: Array = VS.CHUTE.get(id, []) if VS.baixada("paraquedas", id) else []      # não baixada: cores normais
	if cc.size() > 0:
		tex = load("res://assets/vehicles/skins/chute_%s.png" % id)
		lc = cc[0]
	for m in mats:
		if cc.size() > 0:
			(m as ShaderMaterial).set_shader_parameter("under_mid", cc[1])
			(m as ShaderMaterial).set_shader_parameter("under_edge", cc[2])
		(m as ShaderMaterial).set_shader_parameter("skinned", tex != null)
		(m as ShaderMaterial).set_shader_parameter("skin_tex", tex)
		(m as ShaderMaterial).set_shader_parameter("line_col", lc)
		(m as ShaderMaterial).set_shader_parameter("fx", float(VS.CHUTE_FX.get(id, 0.0)))

func _param(n: StringName, v: float) -> void:
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter(n, v)

## bots: o velame some de longe (lá ele já é um ou dois pontos na tela; o boneco some bem antes)
func alcance(fim: float) -> void:
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visibility_range_end = fim
			(c as MeshInstance3D).visibility_range_end_margin = 60.0

## quem criou não guarda mais este velame: murcha e se apaga sozinho no fim (antes ficava na cena até acabar a partida)
func soltar() -> void:
	solto = true
	collapse()
	if state == 0:
		queue_free()

func open(heading: float) -> void:
	state = 1
	opening = 0.0
	roll = 0.0
	rv = 0.0
	pitch = 0.6
	pv = 0.0
	yaw_ = heading
	visible = true
	_cheio = false
	_env = false
	_param(U_OPEN, 0.0)

## pousou: o velame murcha e cai para a frente
func collapse() -> void:
	if state != 1:
		return
	state = 2
	gone = 0.0
	_drift = Basis(Vector3.UP, yaw_) * Vector3(0, -2.2, 3.0)
	set_process(true)

## murchando (depois de pousar): anima sozinho
func _process(dt: float) -> void:
	if state != 2:
		return
	t += dt
	gone += dt
	_param(U_T, t)
	_param(U_OPEN, maxf(0.0, 1.0 - gone * 1.3))
	global_position += _drift * dt
	rotation.x = lerpf(rotation.x, 1.2, minf(1.0, dt * 1.8))
	if gone > 1.1:
		state = 0
		visible = false
		set_process(false)
		if solto:
			queue_free()

## pos = ombro do jogador; heading = para onde ele vai; side/fwd = analógico (-1..1)
## lite = velame longe ou fora da tela (bots): segue e inclina igual, só não manda o balanço do tecido ao material
func update(dt: float, pos: Vector3, heading: float, side: float, fwd: float, lite := false) -> void:
	if state != 1:
		return
	t += dt
	opening += dt
	if not _cheio:
		# enchendo (1,6 s): vai sempre, perto ou longe; cheio fica em 1 e não precisa mandar de novo
		var o := 1.0 - exp(-opening * 3.2) * cos(opening * 7.5) if opening < 1.6 else 1.0
		_param(U_OPEN, maxf(0.0, o))
		_cheio = opening >= 1.6
	# molas: inclinação lateral (curva), arfagem (mergulho/freio) e direção com atraso
	var tr := side * 0.5
	var tp := 0.14 * maxf(fwd, 0.0) - 0.18 * maxf(-fwd, 0.0)
	rv += ((tr - roll) * 22.0 - rv * 5.5) * dt
	roll += rv * dt
	pv += ((tp - pitch) * 18.0 - pv * 5.0) * dt
	pitch += pv * dt
	yaw_ += angle_difference(yaw_, heading) * minf(1.0, dt * 3.5)
	turn += (-side - turn) * minf(1.0, dt * 4.0)      # o lado de dentro da curva freia (no velame, +X é a esquerda)
	dive += (maxf(fwd, 0.0) - dive) * minf(1.0, dt * 3.0)
	if lite:
		_env = false
	else:
		_param(U_T, t)
		if not _env or absf(turn - _turn_env) > 0.002:
			_param(U_TURN, turn)
			_turn_env = turn
		if not _env or absf(dive - _dive_env) > 0.002:
			_param(U_DIVE, dive)
			_dive_env = dive
		_env = true
	global_position = pos
	rotation = Vector3(pitch, yaw_, roll)
