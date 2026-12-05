## MARCAR ITENS PARA A EQUIPE: na lista do chão cada item tem um botãozinho de marcação. Tocar marca
## exatamente aquele item (pelo número dele no chão, igual para todos da partida): a marcação vai para os
## parceiros e aparece em cima do item (ícone, nome, quem marcou e a distância), no minimapa e no mapa
## grande. Tocar de novo desmarca. Some quando alguém pega o item ou depois de um tempo.
extends Node

const LIFE := 45.0            # segundos que uma marcação fica
const PER_PLAYER := 3         # marcações de cada jogador ao mesmo tempo (a mais velha sai)

var main
var list: Array = []          # [{id, key, pos, by, mine, t}]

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

func _add(id: int, key: String, pos: Vector3, by: String, mine: bool) -> void:
	for e in list.duplicate():
		if int(e.id) == id and String(e.by) == by:
			list.erase(e)
	var n := 0
	for e in list:
		if String(e.by) == by:
			n += 1
	if n >= PER_PLAYER:
		for e in list:
			if String(e.by) == by:
				list.erase(e)
				break
	list.append({"id": id, "key": key, "pos": pos, "by": by, "mine": mine, "t": Time.get_ticks_msec()})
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
		"unping":
			for e in list.duplicate():
				if int(e.id) == int(d.id) and String(e.by) == String(d.get("by", "")):
					list.erase(e)

func _send(d: Dictionary) -> void:
	d["by"] = String(Game.profile.name)
	var mn = main.get("mnet")
	if mn and mn.has_method("send_ping"):
		mn.send_ping(d)

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	var L = main.loot
	for e in list.duplicate():
		if now - int(e.t) > LIFE * 1000.0 or (L and not L.items.has(int(e.id))):
			list.erase(e)
