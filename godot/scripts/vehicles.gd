## Veículos da partida (Battle Royale):
##  - BUGGIES em 16 pontos escolhidos: na saída de cada cidade (a Nova Esperança, que é grande, tem 2) e
##    nos locais afastados (Base Militar, Presídio, Pedreira, Usina, Porto, Fazenda) e na Ilha Zênite perto
##    da ponte (para sair da ilha). Estacionados no acostamento, de frente para fora da cidade. Nem demais
##    nem de menos: vão chegar outros tipos de veículo depois.
##  - HELICÓPTERO: só um, no heliponto do topo da Torre Zênite. Só dá para entrar estando lá em cima
##    (perto dele e na altura da laje); lá embaixo do prédio não aparece nada.
##  - CORDAS: nos dois poços do saguão da torre; segura e sobe até a casinha do topo (ou desce).
## Mostra o botão certo (entrar no buggy/helicóptero, subir/descer a corda, sair) e passa os comandos da
## tela para o veículo.
extends Node3D

const BUGGY := [
	[310.2, -328.0, 0.594],    # Nova Esperança (norte)
	[363.1, -441.0, 1.772],    # Nova Esperança (leste)
	[412.5, -799.6, -1.723],   # Presídio
	[-203.1, -955.3, -0.708],  # Base Militar
	[-654.0, -504.9, -0.262],  # São Jorge
	[-857.6, -688.1, 0.201],   # Pedreira
	[-661.7, -117.9, 1.430],   # Campo Belo
	[-172.3, 359.8, 0.090],    # Rio Claro
	[-253.4, 817.6, -1.192],   # Vila Serena
	[-523.0, 835.3, -2.889],   # Fazenda
	[-1001.6, 277.1, -1.044],  # Recanto
	[-1452.5, 399.2, 1.348],   # Ilha Zênite (perto da ponte)
	[767.5, 805.1, -0.877],    # Cerro Azul
	[850.7, 190.8, 0.828],     # Monte Alto
	[1027.3, 361.1, -0.306],   # Usina
	[414.5, 1253.8, 2.593],    # Porto
]
const HELI_AT := Vector3(-1530.6, 84.06, 420.0)
const HELI_YAW := PI * 0.5                      # nariz para o leste (entre as duas casinhas das cordas)
const ROPE_X := -1534.6
const ROPE_Y0 := 6.13                           # piso do saguão
const ROPE_Y1 := 84.06                          # laje do topo
const ROPES := [[410.0, 1.0], [430.0, -1.0]]    # z da corda, lado aberto do poço (para o centro)
const REACH := 3.4                              # distância para entrar no buggy
const HELI_REACH := 5.5

var main
var player
var bots
var list := []
var heli = null
var ropes := []              # {a, b, out_top, out_bot, face}
var near = null              # veículo perto (para entrar)
var near_rope := {}          # corda perto: {r, up}
var _t := 0.0

func setup(m) -> void:
	main = m
	player = m.player
	bots = m.bots
	var ss := get_world_3d().direct_space_state
	for s in BUGGY:
		var x: float = s[0]
		var z: float = s[1]
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -50, z))
		var h := ss.intersect_ray(q)
		var y: float = (h.position as Vector3).y if not h.is_empty() else 0.0
		var b: VehicleBody3D = load("res://scripts/buggy.gd").new()
		b.vehicles = self
		add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.UP, float(s[2])), Vector3(x, y + 0.35, z))
		list.append(b)
	heli = load("res://scripts/heli.gd").new()
	heli.vehicles = self
	add_child(heli)
	heli.place(HELI_AT + Vector3(0, 0.05, 0), HELI_YAW)
	list.append(heli)
	for r in ROPES:
		var z: float = r[0]
		var sg: float = r[1]
		ropes.append({"a": Vector3(ROPE_X, ROPE_Y0, z), "b": Vector3(ROPE_X, ROPE_Y1, z),
			"out_bot": Vector3(ROPE_X, ROPE_Y0 + 0.05, z + sg * 2.2), "out_top": Vector3(ROPE_X, ROPE_Y1 + 0.05, z + sg * 1.2),
			"face": atan2(0.0, -sg), "sg": sg})

## veículo morreu: quem estava dentro sai (a explosão já machucou)
func vehicle_died(v) -> void:
	if player and player.veh == v:
		force_out()

func last_hit_by_player(v) -> bool:
	return v.driver != null or bool(v.get_meta("shot_by_player", false))

func _physics_process(dt: float) -> void:
	if player == null:
		return
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.1
	near = null
	near_rope = {}
	if player.dead or player.downed or player.veh != null or not player.rope.is_empty() or player.air != DZPlayer.Air.NONE:
		return
	var pp: Vector3 = player.global_position
	var best := 1e9
	for v in list:
		if v.dead or v.driver != null:
			continue
		var vp: Vector3 = (v as Node3D).global_position
		if v.KIND == "heli":
			# só lá em cima, do lado dele e na altura da laje (embaixo do prédio nunca)
			var d := Vector2(pp.x - vp.x, pp.z - vp.z).length()
			if d < HELI_REACH and absf(pp.y - vp.y) < 1.6 and d < best:
				best = d
				near = v
		else:
			var dp := pp.distance_to(v.seat().origin)
			if dp < REACH and dp < best:
				best = dp
				near = v
	if near:
		return
	for r in ropes:
		var a: Vector3 = r.a
		var b: Vector3 = r.b
		var sg: float = r.sg
		var spot := Vector2(a.x, a.z + sg * 0.8)
		var d2 := Vector2(pp.x, pp.z).distance_to(spot)
		if d2 < 1.7:
			if absf(pp.y - a.y) < 1.2:
				near_rope = {"r": r, "up": true}
			elif absf(pp.y - b.y) < 1.2:
				near_rope = {"r": r, "up": false}

## botão de ação: entrar no veículo ou pegar a corda
func act() -> void:
	if player.veh != null:
		get_out()
		return
	if near != null and not near.dead:
		near.get_in(player)
		player.enter_vehicle(near)
		near = null
		return
	if not near_rope.is_empty():
		player.climb_rope(near_rope.r, near_rope.up)
		near_rope = {}

func can_exit() -> bool:
	return player.veh != null and player.veh.can_exit()

## sair: pelo lado do motorista; se estiver bloqueado, pelo outro; do helicóptero bem alto, de paraquedas
func get_out() -> void:
	var v = player.veh
	if v == null or not v.can_exit():
		return
	var vb: Basis = v.global_transform.basis
	var face := atan2(vb.z.x, vb.z.z)
	if v.KIND == "heli" and not v.dead and v.height() > 18.0:
		var hv: Vector3 = v.velocity
		var at: Vector3 = v.global_transform * Vector3(-2.5, 0.5, 3.0)
		v.get_out()
		player.exit_vehicle(at, face, true, hv * 0.8 + Vector3(0, -2, 0))
		return
	var spot := _free_spot(v)
	var spd: float = v.speed()
	v.get_out()
	player.exit_vehicle(spot, face)
	if spd > 6.0:
		player.hurt((spd - 6.0) * 4.0)          # pulou com o carro andando

## morreu/caiu ferido dentro do veículo: o corpo vai para o lado dele
func force_out() -> void:
	var v = player.veh
	if v == null:
		return
	var vb: Basis = v.global_transform.basis
	var spot := _free_spot(v)
	v.get_out()
	player.exit_vehicle(spot, atan2(vb.z.x, vb.z.z))

func _free_spot(v) -> Vector3:
	var ss := get_world_3d().direct_space_state
	var e: Vector3 = v.EXIT
	for side in [1.0, -1.0]:
		var p: Vector3 = v.global_transform * Vector3(e.x * side, 1.0, e.z)
		var from: Vector3 = v.global_transform * Vector3(0, 1.0, e.z)
		var q := PhysicsRayQueryParameters3D.create(from, p)
		q.exclude = [v.get_rid(), player.get_rid()]
		if ss.intersect_ray(q).is_empty():
			var dq := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 6, 0))
			dq.exclude = [v.get_rid(), player.get_rid()]
			var h := ss.intersect_ray(dq)
			return ((h.position as Vector3) + Vector3(0, 0.05, 0)) if not h.is_empty() else p
	return (v as Node3D).global_position + Vector3(0, 2.5, 0)    # cercado: sai por cima
