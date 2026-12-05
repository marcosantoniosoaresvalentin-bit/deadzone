## teste: marcação de item chegando no parceiro online (só no computador)
extends Node
var who := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pnt="):
			who = a.substr(6)
	var main = get_parent()
	await get_tree().create_timer(8.0).timeout
	var L = main.loot
	var ids: Array = L.items.keys()
	ids.sort()
	var id: int = ids[40]
	if who == "a":
		main.pings.toggle(id)
		main.pings.tactical("go", Vector3(10, 20, 30))
		print("PN A marcou id=%d item=%s e mandou Vamos para lá" % [id, L.items[id].key])
	await get_tree().create_timer(6.0).timeout
	if who == "b":
		for e in main.pings.list:
			print("PN B recebeu: id=%d item=%s quem=%s pos=%s  (item %d no chão de B: %s)" % [e.id, e.key, e.by, e.pos, e.id, L.items[int(e.id)].key if L.items.has(int(e.id)) else "não existe"])
		print("PN B total=%d  tipos=%s  recados=%s" % [main.pings.list.size(), main.pings.list.map(func(e): return e.type), main.pings.msgs.map(func(m): return m.by + ": " + m.text)])
	get_tree().quit()
