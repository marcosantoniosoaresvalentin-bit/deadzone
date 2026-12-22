## teste (só no computador): PARTIDA DE SALA PERSONALIZADA (Cartão Criar Sala) com dois jogos em lados opostos.
##   godot res://scenes/Match.tscn -- --perfil=a --contra --csmi=IDA,IDB,semente,1 --cssala=TESTE1 --sst=a --broker=ws://127.0.0.1:8885
## "a" é o dono (lado VERMELHO, roda as rodadas); "b" é o outro lado. Confere:
##  - é partida de sala: sem bots, 1 x 1, escudo de campo na loja da rodada (aba ESPECIAIS) e voz ligada no canal da sala;
##  - a compra e monta o escudo na preparação e b vê o escudo de a;
##  - b morre na luta: rodada nova; os escudos da rodada passada somem nos dois aparelhos;
##  - a chega a 5 rodadas: fim da partida nos dois, sem dinheiro/XP e sem o botão JOGAR NOVAMENTE.
extends Node
var who := ""
var main
var t0 := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sst="):
			who = a.substr(6)
	main = get_parent()
	t0 = Time.get_ticks_msec()
	_run()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ate(f: Callable, lim: float) -> bool:
	var ini := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ini < lim * 1000.0:
		if f.call():
			return true
		await get_tree().process_frame
	return false

func _cs():
	return main.get("contra")

func _st() -> String:
	var c = _cs()
	return "%s r%d t%.1f %s" % [c.state, int(c.round_n), float(c.t), str(c.score)] if c else "-"

func _p(s: String) -> void:
	print("SST %s %.1fs %s" % [who, (Time.get_ticks_msec() - t0) / 1000.0, s])

func _escudos() -> int:
	var sh = main.get("shields")
	return (sh.list as Array).size() if sh else -1

func _fim():
	for n in main.get_children():
		var s = n.get_script()
		if s and String(s.resource_path).ends_with("match_end.gd"):
			return n
	return null

func _run() -> void:
	await _ate(func(): return _cs() != null and main.mnet != null, 90.0)
	var p = main.player
	p.immortal = true
	var coins0 := int(Game.profile.get("coins", 0))
	var xp0 := int(Game.profile.get("xp", 0))
	_p("SALA sala=%s bots=%d escudos=%s voz=%s team=%s S=%d host=%s (%s)" % [str(main.sala()), (main.bots.list as Array).size(),
		str(main.get("shields") != null), str(main.get("voz") != null), String(Game.sel.get("team", "")), int(_cs().S),
		str(main.mnet.is_host), _st()])
	var sh = _cs().shop
	var keys := []
	for e in sh._list("esp"):
		keys.append(String(e.key))
	_p("LOJA esp=%s preco_escudo=%d" % [str(keys), int(sh._cs_price("escudo"))])
	var vz = main.get("voz")
	if vz:
		_p("VOZ na_partida=%s mic=%s mic_alvo=%s som_de=%s pode_mic=%s hud=%s" % [str(vz.get("na_partida")), str(vz.get("mic")),
			str(vz.get("mic_alvo")), str(vz.get("som_de")), str(vz.call("pode_mic")), str(main.hud.get_node_or_null("VozHud") != null)])
	# 1) preparação: a segura a preparação até b entrar, compra e monta o escudo; b tem que ver (mesmo chegando atrasado)
	if who == "a":
		var ini := Time.get_ticks_msec()
		while main.mnet.peers.is_empty() and (main.mnet.get("foes") as Dictionary).is_empty() and Time.get_ticks_msec() - ini < 120000:
			_cs().t = 0.0
			await get_tree().process_frame
		_p("B ENTROU peers=%s foes=%s (%s)" % [str(main.mnet.peers.keys()), str((main.mnet.get("foes") as Dictionary).keys()), _st()])
		sh._give("escudo")
		_p("ESCUDO comprado: mochila=%d" % int(p.inv.count("escudo")))
		var ok := false
		for k in 8:
			p.yaw = TAU * k / 8.0
			if main.shields.deploy_mine(p, float(p.yaw)):
				ok = true
				break
		_p("ESCUDO montado=%s escudos=%d (%s)" % [str(ok), _escudos(), _st()])
	else:
		await _ate(func(): return int(_cs().round_n) >= 1 and _cs().state in ["prep", "fight"], 120.0)
		_p("ENTREI na rodada (%s)" % _st())
		var viu := await _ate(func(): return _escudos() > 0, 15.0)
		_p("ESCUDO_REMOTO viu=%s escudos=%d (%s)" % [str(viu), _escudos(), _st()])
	# 2) luta: b morre; rodada nova limpa os escudos (e o reenvio da rodada passada não traz de volta)
	await _ate(func(): return _cs().state == "fight", 90.0)
	_p("LUTA começou escudos=%d (%s)" % [_escudos(), _st()])
	if who == "b" and DisplayServer.get_name() != "headless":
		await _wait(2.0)
		var vh = main.hud.get_node_or_null("VozHud")
		_p("VOZHUD %s pos=%s tam=%s" % [str(vh != null), str(vh.global_position) if vh else "-", str(vh.size) if vh else "-"])
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SST_FOTO") if OS.get_environment("SST_FOTO") != "" else "user://sst_hud.png")
		_p("FOTO salva")
	if who == "b":
		await _wait(1.5)
		p.immortal = false
		p.hurt(2000.0, false, false, true)
		_p("MORRI dead=%s downed=%s (%s)" % [str(p.dead), str(p.get("downed")), _st()])
	var nova := await _ate(func(): return int(_cs().round_n) >= 2 and _cs().state == "prep", 60.0)
	_p("RODADA2 nova=%s escudos=%d (%s)" % [str(nova), _escudos(), _st()])
	await _wait(4.0)
	_p("RODADA2+4s escudos=%d vivo=%s (%s)" % [_escudos(), str(not p.dead), _st()])
	p.immortal = true
	# 3) a chega a 5: fim da partida (b morre de novo)
	if who == "a":
		_cs().score = [4, int(_cs().score[1])]
	await _ate(func(): return _cs().state == "fight", 90.0)
	if who == "b":
		await _wait(1.5)
		p.immortal = false
		p.hurt(2000.0, false, false, true)
		_p("MORRI2 dead=%s (%s)" % [str(p.dead), _st()])
	var acabou := await _ate(func(): return _fim() != null, 90.0)
	await _wait(3.0)
	var me = _fim()
	if me:
		var res: Dictionary = me.get("res") if me.get("res") is Dictionary else {}
		var bt = me.get("_btn_go")
		_p("FIM acabou=%s sala=%s venceu=%s botao_jogar=%s moedas %d->%d xp %d->%d (%s)" % [str(acabou), str(res.get("sala", false)),
			str(me.get("win")), str(bt.visible) if bt else "-", coins0, int(Game.profile.get("coins", 0)), xp0, int(Game.profile.get("xp", 0)), _st()])
	else:
		_p("FIM não chegou (%s)" % _st())
	await _wait(2.0)
	_p("SAINDO")
	get_tree().quit()
