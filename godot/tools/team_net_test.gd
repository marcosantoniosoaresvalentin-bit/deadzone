## teste da partida online da equipe com dois jogadores (só no computador):
##   godot res://scenes/Match.tscn -- --perfil=a --broker=ws://127.0.0.1:8885 --mi=IDA,IDB,semente,t0 --tnt=a --actshot=prefixo
extends Node
var main
var who := ""
var t := 0.0
var step := 0
var shot_bot := -1
var seq_a := [[4.0, "salta"], [5.0, "rel"], [45.0, "rel"], [48.0, "pega"], [52.0, "cai"], [53.0, "rel"], [70.0, "rel"], [76.0, "fim"]]
var seq_b := [[4.0, "salta"], [5.0, "rel"], [40.0, "shot:t01_b_bots"], [45.0, "rel"], [46.0, "atira_bot"], [50.0, "rel"], [54.0, "vai"], [55.0, "shot:t02_b_ve_caido"],
	[55.5, "segura"], [58.5, "shot:t03_b_reanimando"], [63.0, "solta"], [64.0, "rel"], [65.0, "shot:t04_b_depois"], [70.0, "rel"], [76.0, "fim"]]
func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tnt="):
			who = a.substr(6)
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	var p = main.player
	if p == null or main.mnet == null:
		return
	t += dt
	p.immortal = false
	var seq: Array = seq_a if who == "a" else seq_b
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		var mn = main.mnet
		match a:
			"salta":
				if p.air == DZPlayer.Air.PLANE:
					p.leap()
			"rel":
				var st := {}
				for b in main.bots.list:
					st[b.st] = int(st.get(b.st, 0)) + (0 if b.dead else 1)
				var pe := []
				for id in mn.peers:
					var e: Dictionary = mn.peers[id]
					pe.append("%s ar=%d caído=%s pos=%s" % [e.n, e.air, e.downed, str((e.pos as Vector3).snapped(Vector3.ONE))])
				var hurt := []
				for b in main.bots.list:
					if not b.dead and float(b.hp) < 100.0 and b.st == "ground":
						hurt.append("%d:%d" % [int(b.i), int(b.hp)])
				print("TN %s feridos=%s" % [who, str(hurt)])
				print("TN %s %.0fs dono=%s conectado=%s eu ar=%d caído=%s vida=%d | bots vivos=%d %s | parceiros=%s | loot=%d" % [who, t, mn.is_host, mn.mq.connected,
					p.air, p.downed, int(p.hp), main.bots.alive, str(st), str(pe), main.loot.items.size()])
			"atira_bot":
				# acerta o bot mais perto (como se fosse tiro): vai para o dono aplicar
				var best = null
				var bd := 1e9
				for b in main.bots.list:
					if not b.dead and b.st == "ground" and b.team != 0:
						var d: float = (b.n as Node3D).global_position.distance_to(p.global_position)
						if d < bd:
							bd = d
							best = b
				if best:
					shot_bot = int(best.i)
					main.bots.damage(best, 40.0, false, "player")
					print("TN b acertou o bot %d (%s) hp no b=%d" % [shot_bot, best.name, int(best.hp)])
			"pega":
				var ids: Array = main.loot.items.keys()
				ids.sort()
				var id: int = ids[0]
				main.loot.remove(id)
				print("TN a pegou o item %d" % id)
			"cai":
				p.killer = "Teste|rifle_assault_west"
				p.hurt(300.0)
				print("TN a caiu: caído=%s morto=%s (parceiros de pé=%d)" % [p.downed, p.dead, main.bots.standing_mates()])
			"vai":
				for id in mn.peers:
					var e: Dictionary = mn.peers[id]
					if e.downed:
						p.global_position = (e.pos as Vector3) + Vector3(1.0, 0.5, 0.4)
						p.velocity = Vector3.ZERO
						print("TN b foi até o parceiro caído %s" % e.n)
			"segura":
				print("TN b alvo para reanimar=%s" % str(main.revive_target()))
				main.start_revive()
			"solta":
				main.stop_revive()
			"fim":
				get_tree().quit()
