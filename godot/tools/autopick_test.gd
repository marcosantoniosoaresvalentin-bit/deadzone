## teste da coleta automática (só no computador)
extends Node
func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout
func _ready() -> void:
	var main = get_parent()
	await _w(2.5)
	var p = main.player
	var L = main.loot
	Game.settings.auto_pick_on = true
	Game.settings.auto_pick = {"bandagem": 3, "ammo:a556": 60, "granada": 0, "moedas": 9900}
	var at: Vector3 = p.global_position + Vector3(0.8, 0, 0.3)
	at.y = main.world.ground(at.x, at.z, at.y + 2.0)
	var ib: int = L.add("bandagem", 5, at)
	var ia: int = L.add("ammo:a556", 90, at + Vector3(0.3, 0, 0))
	var ig: int = L.add("granada", 1, at + Vector3(-0.3, 0, 0))
	var im: int = L.add("moedas", 120, at + Vector3(0, 0, 0.4))
	var ih: int = L.add("capacete2", 1, at + Vector3(0, 0, -0.4))
	await _w(1.0)
	print("AP mochila: bandagem=%d (limite 3)  5,56=%d (limite 60)  granada=%d (limite 0)  moedas=%d  capacete=%s" % [p.inv.count("bandagem"), p.inv.count("ammo:a556"), p.inv.count("granada"), p.inv.count("moedas"), p.inv.helmet])
	print("AP no chão ficou: bandagem=%s  5,56=%s  granada=%s" % [L.items[ib].n if L.items.has(ib) else 0, L.items[ia].n if L.items.has(ia) else 0, L.items[ig].n if L.items.has(ig) else 0])
	# mochila cheia: sem mochila a capacidade é 150
	Game.settings.auto_pick = {"ammo:a762": 300}
	var i2: int = L.add("ammo:a762", 300, at)
	await _w(1.0)
	print("AP espaço: usado %.0f de %.0f, 7,62 pegou %d, ficou no chão %s" % [p.inv.used(), p.inv.cap(), p.inv.count("ammo:a762"), L.items[i2].n if L.items.has(i2) else 0])
	Game.settings.auto_pick_on = false
	var i3: int = L.add("bandagem", 5, at)
	await _w(1.0)
	print("AP desligado: bandagem continua no chão=%s" % L.items.has(i3))
	Game.settings.auto_pick_on = true
	Game.settings.auto_pick = {}
	get_tree().quit()
