## COMUNICAÇÃO TÁTICA DA EQUIPE (sem chat de texto):
##  - botão de marcar (HUD): tocar marca onde a mira aponta — inimigo (se tiver um na mira), item (se a
##    mira estiver num item do chão) ou o lugar; segurar abre a roda com as mensagens táticas
##  - mensagens: Inimigo aqui, Vamos para lá, Cuidado, Saque aqui, Defender aqui (no lugar da mira) e
##    Preciso de munição, Preciso de cura, Entendido (sobre o próprio jogador)
##  - tudo vai para os parceiros online, aparece no mundo (ícone, texto, quem e distância), no minimapa,
##    no mapa grande e numa linha de recado embaixo do chat de abates
## MARCAR ITENS PARA A EQUIPE: na lista do chão cada item tem um botãozinho de marcação. Tocar marca
## exatamente aquele item (pelo número dele no chão, igual para todos da partida): a marcação vai para os
## parceiros e aparece em cima do item (ícone, nome, quem marcou e a distância), no minimapa e no mapa
## grande. Tocar de novo desmarca. Some quando alguém pega o item ou depois de um tempo.
extends Node

const LIFE := 45.0            # segundos que uma marcação fica
const PER_PLAYER := 3         # marcações de cada jogador ao mesmo tempo (a mais velha sai)

var main
var list: Array = []          # [{id, key, pos, by, mine, t, type}] (type "" = item do chão)
var msgs: Array = []           # recados recentes [{by, text, mine, t}]
## tipos de marcação: [texto, ícone, no lugar da mira?, dura (s)]
const TYPES := {
	"here": ["Aqui", "res://assets/icons/hud/pin.svg", true, 30.0],
	"enemy": ["Inimigo aqui", "res://assets/icons/aim.svg", true, 20.0],
	"go": ["Vamos para lá", "res://assets/icons/run.svg", true, 40.0],
	"danger": ["Cuidado", "res://assets/icons/alert.svg", true, 25.0],
	"loot": ["Saque aqui", "res://assets/icons/hud/bag.svg", true, 40.0],
	"defend": ["Defender aqui", "res://assets/icons/helmet.svg", true, 40.0],
	"ammo": ["Preciso de munição", "res://assets/icons/loot/ammo_a556.png", false, 15.0],
	"heal": ["Preciso de cura", "res://assets/icons/loot/bandagem.png", false, 15.0],
	"ok": ["Entendido", "res://assets/icons/check.svg", false, 0.0],
}
const WHEEL := ["enemy", "go", "danger", "loot", "defend", "ammo", "heal", "ok"]

func setup(m) -> void:
	main = m

func is_marked(id: int) -> bool:
	for e in list:
		if int(e.id) == id and e.mine:
			return true
	return false

## tocar no botão de marcação de um item do chão
func toggle(id: int) -> void:
	var L = main.loot
	if L == null or not L.items.has(id):
		return
	for e in list:
		if int(e.id) == id and e.mine:
			list.erase(e)
			_send({"k": "unping", "id": id})
			return
	var it: Dictionary = L.items[id]
	var pos: Vector3 = it.pos
	_add(id, String(it.key), pos, String(Game.profile.name), true)
	_send({"k": "ping", "id": id, "key": String(it.key), "p": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)], "by": String(Game.profile.name)})

## marcação tática do jogador: no lugar da mira (ou sobre ele mesmo)
func tactical(type: String, pos: Vector3) -> void:
	if not TYPES.has(type):
		return
	var by := String(Game.profile.name)
	_tadd(type, pos, by, true)
	_send({"k": "tping", "type": type, "p": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)]})

func _tadd(type: String, pos: Vector3, by: String, mine: bool) -> void:
	var T: Array = TYPES[type]
	msgs.push_front({"by": by, "text": String(T[0]), "mine": mine, "t": Time.get_ticks_msec(), "type": type})
	while msgs.size() > 4:
		msgs.pop_back()
	if float(T[3]) > 0.0:
		# a marcação anterior do mesmo jogador e do mesmo tipo sai (não empilha)
		for e in list.duplicate():
			if String(e.get("type", "")) == type and String(e.by) == by:
				list.erase(e)
		list.append({"id": -1, "key": "", "pos": pos, "by": by, "mine": mine, "t": Time.get_ticks_msec(), "type": type, "life": float(T[3])})
	_beep(1.25 if type == "enemy" else 1.45)

func _beep(pitch: float) -> void:
	var a := AudioStreamPlayer.new()
	a.stream = load("res://assets/sfx/armas/pegar.ogg")
	a.pitch_scale = pitch
	a.volume_db = -7.0
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)

## para onde a mira aponta: {pos, enemy (bot ou null), item (id ou -1)}
func aim_target() -> Dictionary:
	var p = main.player
	var cam: Camera3D = p.cam
	var o: Vector3 = cam.global_position
	var d: Vector3 = -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 450.0)
	# no veículo a câmera fica atrás dele: a linha da mira passa pelo próprio veículo (senão marca a lataria)
	var ex: Array[RID] = [p.get_rid()]
	if p.veh is CollisionObject3D:
		ex.append((p.veh as CollisionObject3D).get_rid())
	q.exclude = ex
	var h: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	var hit: Vector3 = h.position if not h.is_empty() else o + d * 150.0
	var maxd := o.distance_to(hit) + 1.0
	# inimigo perto da linha da mira (e mais perto que a parede)
	var best = null
	var bd := 1.6
	if main.bots:
		for b in main.bots.list:
			if b.dead or (main.bots.team_size > 1 and int(b.team) == 0):
				continue
			var bp: Vector3 = (b.n as Node3D).global_position + Vector3(0, 1.0, 0)
			var t := (bp - o).dot(d)
			if t < 2.0 or t > maxd:
				continue
			var off := (o + d * t).distance_to(bp)
			if off < bd * (1.0 + t / 120.0):
				bd = off / (1.0 + t / 120.0)
				best = b
	if best != null:
		return {"pos": (best.n as Node3D).global_position, "enemy": best, "item": -1}
	# item do chão no ponto da mira
	var item := -1
	if main.loot:
		var near: Array = main.loot.nearby(hit, 1.3, false)
		if not near.is_empty():
			item = int(near[0])
	return {"pos": hit, "enemy": null, "item": item}

## toque rápido no botão: inimigo na mira, item na mira ou o lugar
func quick() -> void:
	var A := aim_target()
	if A.enemy != null:
		tactical("enemy", A.pos)
	elif int(A.item) >= 0:
		toggle(int(A.item))
	else:
		tactical("here", A.pos)

## escolha da roda
func wheel_pick(type: String) -> void:
	if not TYPES.has(type):
		return
	if bool(TYPES[type][2]):
		tactical(type, aim_target().pos)
	else:
		tactical(type, main.player.global_position)

func _add(id: int, key: String, pos: Vector3, by: String, mine: bool) -> void:
	for e in list.duplicate():
		if int(e.id) == id and String(e.by) == by:
			list.erase(e)
	var n := 0
	for e in list:
		if String(e.by) == by and String(e.get("type", "")) == "":
			n += 1
	if n >= PER_PLAYER:
		for e in list:
			if String(e.by) == by and String(e.get("type", "")) == "":
				list.erase(e)
				break
	list.append({"id": id, "key": key, "pos": pos, "by": by, "mine": mine, "t": Time.get_ticks_msec(), "type": ""})
	msgs.push_front({"by": by, "text": "Marcou " + String(load("res://scripts/items.gd").label(key)), "mine": mine, "t": Time.get_ticks_msec(), "type": ""})
	while msgs.size() > 4:
		msgs.pop_back()
	var a := AudioStreamPlayer.new()
	a.stream = load("res://assets/sfx/armas/pegar.ogg")
	a.pitch_scale = 1.6
	a.volume_db = -8.0
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)

## partida online: marcação de um parceiro
func remote(d: Dictionary) -> void:
	match String(d.get("k", "")):
		"ping":
			var p: Array = d.get("p", [0, 0, 0])
			_add(int(d.id), String(d.key), Vector3(p[0], p[1], p[2]), String(d.get("by", "?")), false)
		"tping":
			var tp: Array = d.get("p", [0, 0, 0])
			if TYPES.has(String(d.get("type", ""))):
				_tadd(String(d.type), Vector3(tp[0], tp[1], tp[2]), String(d.get("by", "?")), false)
		"unping":
			for e in list.duplicate():
				if int(e.id) == int(d.id) and String(e.by) == String(d.get("by", "")):
					list.erase(e)

func _send(d: Dictionary) -> void:
	d["by"] = String(Game.profile.name)
	var mn = main.get("mnet")
	if mn and mn.has_method("send_ping"):
		mn.send_ping(d)

func _process_dz(_dt: float) -> void:
	if list.is_empty() and msgs.is_empty():
		return                                 # nada marcado nem recado: não copia a lista à toa
	var now := Time.get_ticks_msec()
	var L = main.loot
	for e in list.duplicate():
		var life: float = float(e.get("life", LIFE))
		var gone: bool = String(e.get("type", "")) == "" and L != null and not L.items.has(int(e.id))
		if now - int(e.t) > life * 1000.0 or gone:
			list.erase(e)
	while not msgs.is_empty() and now - int(msgs[msgs.size() - 1].t) > 7000:
		msgs.pop_back()

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("hud", t0)
