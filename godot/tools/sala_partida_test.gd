## teste (só no computador): PARTIDA DE SALA PERSONALIZADA (Cartão Criar Sala) com dois jogos em lados opostos.
##   godot res://scenes/Match.tscn -- --perfil=a --contra --csmi=IDA,IDB,semente,1 --cssala=TESTE1 --sst=a --broker=ws://127.0.0.1:8885
## "a" é o dono (lado VERMELHO, roda as rodadas); "b" é o outro lado. Confere:
##  - é partida de sala: sem bots, 1 x 1, escudo de campo na loja da rodada (aba ESPECIAIS) e voz ligada no canal da sala;
##  - a compra e monta o escudo na preparação e b vê o escudo de a;
##  - rodada 1: a acerta b de verdade (sniper na cabeça, pela rede, conferido pela vigia de b); b morre e a fica com
##    1 abate (1 na cabeça); o aviso é confirmado ("pka") e o mesmo número mandado de novo ("pk2") não conta outra vez;
##  - rodada nova: os escudos da rodada passada somem nos dois aparelhos;
##  - rodada 2: b cai (adrenalina na mochila: no 1 x 1 só cai quem tem), fica caído mais de 10 s e morre sem ninguém
##    acabar (equipe toda caída): o abate é de quem derrubou (a = 2) e o chat de abates de a mostra a matando b;
##    um "pk" de versão antiga (sem número) ainda conta (a = 3);
##  - a chega a 5 rodadas: b morre sozinho (sem abate para ninguém); fim da partida nos dois, sem dinheiro/XP e sem o
##    botão JOGAR NOVAMENTE; a tela final de a mostra 3 abates (1 na cabeça).
## SST_SYNC=<arquivo>: os dois jogos combinam os passos por arquivo (a só atira quando b avisa que está pronto) — um
## quadro longo num dos dois (tela no llvmpipe montando shaders) não desencontra mais o roteiro.
extends Node
var who := ""
var main
var t0 := 0
var _sync := ""
var _regs := []        # (b) cada morte: quem ficou com o abate, guardado na hora (um quadro longo não perde a morte)
var _quedas := []      # (b) cada queda: quem derrubou

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sst="):
			who = a.substr(6)
	main = get_parent()
	t0 = Time.get_ticks_msec()
	_sync = OS.get_environment("SST_SYNC")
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

## espera o jogo ficar liso (20 quadros seguidos curtos): com tela, o primeiro uso de cada efeito trava uns segundos
func _liso(lim: float) -> bool:
	var ini := Time.get_ticks_msec()
	var bons := 0
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ini < lim * 1000.0:
		await get_tree().process_frame
		var agora := Time.get_ticks_msec()
		bons = bons + 1 if agora - t < 250 else 0
		t = agora
		if bons >= 20:
			return true
	return false

## avisa o outro jogo (arquivo SST_SYNC_<eu>)
func _sinal(s: String) -> void:
	if _sync == "":
		return
	var path := _sync + "_" + who
	var old := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(old + s + "\n")
		f.close()

## o outro jogo já avisou? (sem SST_SYNC: segue direto, como antes)
func _tem_sinal(s: String) -> bool:
	if _sync == "":
		return true
	var path := _sync + "_" + ("b" if who == "a" else "a")
	if not FileAccess.file_exists(path):
		return false
	return s in FileAccess.get_file_as_string(path).split("\n")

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

func _outro() -> String:
	var f: Dictionary = main.mnet.get("foes")
	return String(f.keys()[0]) if not f.is_empty() else ""

func _k() -> String:
	return "kills=%d hs=%d" % [int(main.bots.kills), int(main.bots.hs_kills)]

func _pend() -> int:
	return (main.mnet.get("_pk_pend") as Dictionary).size()

## a atira em b de verdade (o mesmo caminho do gun.gd: mnet.damage → aviso "pvp" assinado) até b cair ou morrer
func _atira_em_b(lim: float) -> int:
	var bid := _outro()
	var n := 0
	var ini := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ini < lim * 1000.0:
		var e: Dictionary = (main.mnet.get("foes") as Dictionary).get(bid, {})
		if e.is_empty() or bool(e.get("dead", false)) or bool(e.get("downed", false)):
			break
		main.mnet.damage(bid, 216.0, true, "sniper_material_west")
		n += 1
		await _wait(1.7)
	return n

func _feed_txt() -> String:
	var fd = main.get("feed")
	if fd == null:
		return "-"
	var L := []
	for it in fd.list:
		L.append("%s>%s[%s]%s" % [String((it.k as Dictionary).get("n", "?")), String((it.v as Dictionary).get("n", "?")), String(it.w),
			" caiu" if bool(it.knock) else ""])
	return ", ".join(L)

func _fim():
	for n in main.get_children():
		var s = n.get_script()
		if s and String(s.resource_path).ends_with("match_end.gd"):
			return n
	return null

func _run() -> void:
	await _ate(func(): return _cs() != null and main.mnet != null, 90.0)
	var p = main.player
	var mn = main.mnet
	p.immortal = true
	var coins0 := int(Game.profile.get("coins", 0))
	var xp0 := int(Game.profile.get("xp", 0))
	if who == "b":
		# cada morte e cada queda ficam guardadas na hora em que acontecem (o teste lê depois)
		var cb0: Callable = p.credit_cb
		p.credit_cb = func():
			if cb0.is_valid():
				cb0.call()
			_regs.append({"killer": String(p.killer), "downed": bool(p.downed), "mortes": int(mn.get("_mortes")), "pend": _pend()})
		var fb0: Callable = p.feed_cb
		p.feed_cb = func(knock: bool):
			if fb0.is_valid():
				fb0.call(knock)
			if knock:
				_quedas.append({"killer": String(p.killer), "knock_by": String(mn.get("_knock_by"))})
	_p("SALA sala=%s bots=%d escudos=%s voz=%s team=%s S=%d host=%s nome=%s (%s)" % [str(main.sala()), (main.bots.list as Array).size(),
		str(main.get("shields") != null), str(main.get("voz") != null), String(Game.sel.get("team", "")), int(_cs().S),
		str(mn.is_host), String(Game.profile.name), _st()])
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
		while mn.peers.is_empty() and (mn.get("foes") as Dictionary).is_empty() and Time.get_ticks_msec() - ini < 120000:
			_cs().t = 0.0
			await get_tree().process_frame
		_p("B ENTROU peers=%s foes=%s (%s)" % [str(mn.peers.keys()), str((mn.get("foes") as Dictionary).keys()), _st()])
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
	# 2) rodada 1: a acerta b de verdade (sniper na cabeça): 1 abate e 1 na cabeça; o mesmo aviso de novo não conta
	await _ate(func(): return _cs().state == "fight", 90.0)
	_p("LUTA começou escudos=%d (%s)" % [_escudos(), _st()])
	if who == "b" and DisplayServer.get_name() != "headless":
		await _wait(2.0)
		var vh = main.hud.get_node_or_null("VozHud")
		_p("VOZHUD %s pos=%s tam=%s" % [str(vh != null), str(vh.global_position) if vh else "-", str(vh.size) if vh else "-"])
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SST_FOTO") if OS.get_environment("SST_FOTO") != "" else "user://sst_hud.png")
		_p("FOTO salva")
	if who == "b":
		var liso := await _liso(60.0)
		p.immortal = false
		_sinal("pronto1")
		var morreu := await _ate(func(): return _regs.size() >= 1, 60.0)
		var r: Dictionary = _regs[0] if morreu else {}
		_p("MORRI1 (tiro de a) liso=%s morreu=%s killer=%s mortes=%d (%s)" % [str(liso), str(morreu), String(r.get("killer", "-")),
			int(r.get("mortes", -1)), _st()])
		var vg = mn.get("vigia")
		var regs := []
		if vg:
			for it in (vg.registro as Array).slice(-8):
				regs.append("%s:%s" % [String(it.tipo), String(it.info)])
		_p("DIAG1 vetos=%d foes=%s peers=%s fila=%d vida=%.0f imortal=%s reg=%s" % [int(mn.get("vetos")), str((mn.get("foes") as Dictionary).keys()),
			str(mn.peers.keys()), (mn.get("_veto_fila") as Array).size(), float(p.hp), str(p.immortal), str(regs)])
		var conf := await _ate(func(): return _pend() == 0, 10.0)
		_p("PK1 confirmado=%s mortes=%d" % [str(conf), int(mn.get("_mortes"))])
		# o mesmo abate de novo (como um reenvio que chegou atrasado): a não pode contar outra vez
		mn._ev({"k": "pk2", "to": _outro(), "n": String(Game.profile.name), "pic": 0, "w": "sniper_material_west",
			"kid": "%s:%d:%d" % [mn.me, int(mn.get("_pk_ses")), int(mn.get("_mortes"))], "hs": true})
		_p("PK2 repetido mandado")
		_sinal("dup1")
	else:
		var pr := await _ate(func(): return _tem_sinal("pronto1"), 120.0)
		var k0 := int(main.bots.kills)
		var tiros := await _atira_em_b(30.0)
		var ok := await _ate(func(): return int(main.bots.kills) >= k0 + 1, 40.0)
		_p("ABATE1 pronto=%s tiros=%d contou=%s %s" % [str(pr), tiros, str(ok), _k()])
		var dup := await _ate(func(): return _tem_sinal("dup1"), 60.0)
		await _wait(3.0)
		_p("ABATE1_REPETIDO aviso_de_novo=%s %s" % [str(dup), _k()])
	var nova := await _ate(func(): return int(_cs().round_n) >= 2 and _cs().state == "prep", 60.0)
	_p("RODADA2 nova=%s escudos=%d (%s)" % [str(nova), _escudos(), _st()])
	await _wait(4.0)
	_p("RODADA2+4s escudos=%d vivo=%s (%s)" % [_escudos(), str(not p.dead), _st()])
	# 3) rodada 2: b cai com o tiro de a e morre caído mais de 10 s depois (equipe toda caída): o abate é de a
	if who == "b":
		p.inv.add("adrenalina", 1)                    # (ainda na preparação: no 1 x 1 só cai quem tem adrenalina)
	await _ate(func(): return _cs().state == "fight", 90.0)
	if who == "b":
		await _liso(60.0)
		p.immortal = false
		_sinal("pronto2")
		var caiu := await _ate(func(): return _quedas.size() >= 1 or _regs.size() >= 2, 60.0)
		var q: Dictionary = _quedas[0] if not _quedas.is_empty() else {}
		_p("CAI2 caiu=%s downed=%s dead=%s downer=%s knock_by=%s" % [str(caiu), str(p.get("downed")), str(p.dead),
			String(p.get("downer")), String(q.get("knock_by", "-"))])
		await _wait(11.0)                             # mais que os 10 s de antes: o abate se perdia
		_p("CAIDO+11s downed=%s dead=%s down_hp=%.0f" % [str(p.get("downed")), str(p.dead), float(p.get("down_hp"))])
		p.inv.take("adrenalina", 1)                   # sem adrenalina e sem parceiro de pé: morre (equipe toda caída)
		var morreu2 := await _ate(func(): return _regs.size() >= 2, 10.0)
		var r2: Dictionary = _regs[1] if morreu2 else {}
		_p("MORRI2 morreu=%s killer=%s caido=%s (%s)" % [str(morreu2), String(r2.get("killer", "-")), str(r2.get("downed", "-")), _st()])
		var conf2 := await _ate(func(): return _pend() == 0, 10.0)
		_p("PK2 confirmado=%s mortes=%d" % [str(conf2), int(mn.get("_mortes"))])
		# aviso de versão antiga (sem número): ainda conta
		mn._ev({"k": "pk", "to": _outro(), "n": String(Game.profile.name), "pic": 0, "w": "legado"})
		_p("PK antigo mandado")
		_sinal("antigo")
	else:
		var pr2 := await _ate(func(): return _tem_sinal("pronto2"), 120.0)
		await _wait(0.5)
		var k1 := int(main.bots.kills)
		var tiros2 := await _atira_em_b(30.0)
		_p("DERRUBEI pronto=%s tiros=%d %s" % [str(pr2), tiros2, _k()])
		var ok2 := await _ate(func(): return int(main.bots.kills) >= k1 + 1, 40.0)
		_p("ABATE2 (sangrou/equipe caída) contou=%s %s feed=[%s]" % [str(ok2), _k(), _feed_txt()])
		var ant := await _ate(func(): return _tem_sinal("antigo"), 40.0)
		var ok3 := await _ate(func(): return int(main.bots.kills) >= k1 + 2, 15.0)
		_p("ABATE_ANTIGO aviso=%s contou=%s %s" % [str(ant), str(ok3), _k()])
	await _ate(func(): return int(_cs().round_n) >= 3 and _cs().state == "prep", 60.0)
	_p("RODADA3 (%s) %s" % [_st(), _k()])
	p.immortal = true
	# 4) a chega a 5: fim da partida (b morre sozinho: abate para ninguém)
	if who == "a":
		_cs().score = [4, int(_cs().score[1])]
	await _ate(func(): return _cs().state == "fight", 90.0)
	if who == "b":
		await _liso(30.0)
		p.immortal = false
		p.hurt(2000.0, false, false, true)
		var m3 := await _ate(func(): return _regs.size() >= 3, 10.0)
		var r3: Dictionary = _regs[2] if m3 else {}
		_p("MORRI3 sozinho morreu=%s killer=%s mortes=%d pend=%d (%s)" % [str(m3), String(r3.get("killer", "-")), int(mn.get("_mortes")),
			_pend(), _st()])
	var acabou := await _ate(func(): return _fim() != null, 90.0)
	await _wait(3.0)
	var me = _fim()
	if me:
		var res: Dictionary = me.get("res") if me.get("res") is Dictionary else {}
		var bt = me.get("_btn_go")
		_p("FIM acabou=%s sala=%s venceu=%s botao_jogar=%s moedas %d->%d xp %d->%d (%s)" % [str(acabou), str(res.get("sala", false)),
			str(me.get("win")), str(bt.visible) if bt else "-", coins0, int(Game.profile.get("coins", 0)), xp0, int(Game.profile.get("xp", 0)), _st()])
		_p("FIM_ABATES tela=%d hs=%d %s feed=[%s]" % [int(res.get("kills", -1)), int(res.get("hs", -1)), _k(), _feed_txt()])
	else:
		_p("FIM não chegou (%s)" % _st())
	await _wait(2.0)
	_p("SAINDO")
	get_tree().quit()
