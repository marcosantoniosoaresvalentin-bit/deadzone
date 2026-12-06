## teste do social com dois jogadores (só no computador), cada um com seu perfil:
##   A: godot res://scenes/Lobby.tscn -- --perfil=a --broker=ws://127.0.0.1:8885 --socialteste=a --actshot=prefixo
##   B: o mesmo com --perfil=b --socialteste=b
## B pede amizade a A; A aceita; A convida B para a equipe; B aceita; os dois se veem no lobby; fotos.
extends Node
var lobby
var who := ""
var t := 0.0
var step := 0
var other := ""
var seq_a := [[2.0, "nome"], [9.0, "aceita"], [11.0, "convida"], [17.0, "shot:s_a1_equipe"], [17.5, "cartao_b"], [18.5, "shot:s_a2_cartao"],
	[19.0, "fecha"], [19.5, "amigos"], [20.5, "shot:s_a3_amigos"], [21.0, "relata"], [24.0, "fim"]]
var seq_b := [[2.0, "nome"], [6.0, "pede"], [13.5, "caixa"], [14.3, "shot:s_b1_caixa"], [14.6, "aceita"], [17.0, "shot:s_b2_equipe"],
	[17.5, "cartao_a"], [18.5, "shot:s_b3_cartao"], [21.0, "relata"], [24.0, "fim"]]
func _ready() -> void:
	lobby = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--socialteste="):
			who = a.substr(14)
func _shot(nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	t += dt
	var seq: Array = seq_a if who == "a" else seq_b
	var s = lobby.social.soc
	while step < seq.size() and t >= seq[step][0]:
		var a: String = seq[step][1]
		step += 1
		if a.begins_with("shot:"):
			_shot(a.substr(5))
			continue
		match a:
			"nome":
				Game.profile.name = "Teste " + who.to_upper()
				Game.profile.kills = 37 if who == "a" else 12
				Game.profile.wins = 4 if who == "a" else 1
				Game.profile.matches = 20 if who == "a" else 9
				Game.profile.level = 7 if who == "a" else 3
				Game.profile.rank_pts = 420 if who == "a" else 60
				Game.profile["outfit"] = {"shirt": "camiseta_deadzone" if who == "b" else "", "shoes": "tenis_dz_low"}
				Game.save()
				s.publish_card()
				lobby._refresh()
				print("ST %s id=%s conectado=%s" % [who, s.me, s.mq.connected])
				# o ID do outro vem do arquivo do outro perfil
				var f := "user://perfil_" + ("b" if who == "a" else "a") + ".json"
				var d = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
				if d is Dictionary:
					other = String(d.profile.id)
			"pede":
				s.add_friend(other)
				print("ST b pediu amizade a %s" % other)
			"aceita":
				for e in s.requests.duplicate():
					s.accept_req(String(e.from))
					print("ST %s aceitou amizade de %s" % [who, e.n])
				for e in s.inbox.duplicate():
					s.accept(e)
					print("ST %s aceitou %s de %s" % [who, e.k, e.n])
			"convida":
				s.invite(other)
				print("ST a convidou %s (amigo=%s online=%s)" % [other, s.is_friend(other), s.online.get(other, false)])
			"caixa":
				lobby._mail()
			"cartao_b", "cartao_a":
				lobby.social.open_card(other)
			"fecha":
				lobby.social.close_card()
			"amigos":
				lobby._friends()
			"relata":
				print("ST %s amigos=%s equipe=%s dono=%s caixa=%d" % [who, str(s.friends().keys()), str(s.members()), s.leader(), s.inbox.size()])
			"fim":
				s.leave_team()
				await get_tree().create_timer(0.5).timeout
				get_tree().quit()
