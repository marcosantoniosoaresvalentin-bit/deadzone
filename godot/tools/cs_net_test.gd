## teste (só no computador): CONTRA SQUAD ONLINE com dois jogos na mesma equipe (broker local).
##   godot res://scenes/Match.tscn -- --perfil=a --csmi=IDA,IDB,semente,0 --cst=a --cstdir=pasta/ --broker=ws://127.0.0.1:8885
## "a" cria a partida (roda os bots e as rodadas); "b" é o parceiro. Confere:
##  - b não cai do céu no começo (altura de b nos primeiros segundos) e ninguém vem "voando" até o quadrado
##    (bonecos dos outros aparelhos: passos grandes seguidos = voando; um pulo só = apareceu direto no lugar);
##  - a reanima b (b cai na preparação, a chega perto e segura REANIMAR);
##  - um bot parceiro caído na luta é reanimado pelo outro bot mesmo com inimigo à vista (longe);
##  - b (que não roda os bots) reanima um bot parceiro;
##  - o chat de abates de b mostra os abates que aconteceram no aparelho de a;
##  - o fim da partida chega a b mesmo perdendo as mensagens do fim (--cstperde=1), e o MVP é o mesmo nos dois.
extends Node
var who := ""
var dir := ""
var perde := false
var main
var other := ""
var t := 0.0
var _log_t := 0.0
var _feed_n := 0
var _feed_seen := {}
var _ult := {}          # boneco -> última posição (para ver quem vem voando)
var _voo := {}          # boneco -> quadros andando mais de 1,5 m (voando)
var _salto := {}        # boneco -> pulos de mais de 25 m num quadro (apareceu direto)
var _mov_log := 0
var _era_host = null    # este aparelho roda os bots? (mostra quando muda)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cst="):
			who = a.substr(6)
		if a.begins_with("--cstdir="):
			dir = a.substr(9)
		if a == "--cstperde=1":
			perde = true
	main = get_parent()
	for id in main.minfo.get("m", []):
		if String(id) != String(Game.profile.id):
			other = String(id)
	if who == "a":
		_a()
	else:
		_b()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ate(f: Callable, lim: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < lim * 1000.0:
		if f.call():
			return true
		await get_tree().process_frame
	return false

func _cs():
	return main.get("contra")

func _st() -> String:
	var c = _cs()
	return "%s r%d t%.1f %s" % [c.state, int(c.round_n), float(c.t), str(c.score)] if c else "-"

func _tp(p, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.tp_n += 1                  # mudança de lugar de propósito (a vigia dos outros não conta como trapaça)

# ---------------- todo quadro: chat de abates, altura nos primeiros segundos e bonecos voando ----------------
func _process(dt: float) -> void:
	t += dt
	var p = main.player
	if p == null:
		return
	var mnh = main.get("mnet")
	if mnh and (_era_host == null or bool(mnh.is_host) != bool(_era_host)):
		_era_host = bool(mnh.is_host)
		print("CST %s HOST roda_bots=%s dono=%s ep=%d (%s)" % [who, str(mnh.is_host), String(mnh.host), int(mnh.epoch), _st()])
	var fd = main.get("feed")
	if fd:
		for e in fd.list:
			var key := "%d|%s|%s|%s" % [int(e.t), String((e.k as Dictionary).get("n", "")), String((e.v as Dictionary).get("n", "")), str(e.knock)]
			if not _feed_seen.has(key):
				_feed_seen[key] = true
				_feed_n += 1
				print("CST %s FEED %.1fs %s %s -> %s (%s)%s" % [who, t, "caiu" if e.knock else "matou", String((e.k as Dictionary).get("n", "?")),
					String((e.v as Dictionary).get("n", "?")), String(e.w), " [eu]" if bool((e.v as Dictionary).get("me", false)) or bool((e.k as Dictionary).get("me", false)) else ""])
	_log_t -= dt
	if t < 30.0 and _log_t <= 0.0:
		_log_t = 0.5
		var gp: Vector3 = p.global_position
		print("CST %s ALT %.1fs %s y=%.2f air=%d piso=%s vy=%.1f" % [who, t, _st(), gp.y, int(p.air), str(p.is_on_floor()), p.velocity.y])
	# bonecos dos outros aparelhos (bots marionetes em b, o parceiro de verdade nos dois)
	var bon := {}
	var B = main.bots
	if B and B.puppet:
		for b in B.list:
			if not b.dead and b.n:
				bon["bot " + String(b.name)] = (b.n as Node3D).global_position
	var mn = main.get("mnet")
	if mn:
		for pid in mn.peers:
			var e: Dictionary = mn.peers[pid]
			if e.has("pos") and not e.dead:
				bon["jogador " + String(e.get("n", pid))] = e.pos
	for k in bon:
		var np: Vector3 = bon[k]
		if _ult.has(k):
			var dd: float = (_ult[k] as Vector3).distance_to(np)
			if dd > 25.0:
				_salto[k] = int(_salto.get(k, 0)) + 1
			elif dd > 1.5:
				_voo[k] = int(_voo.get(k, 0)) + 1
				if _mov_log < 60:
					_mov_log += 1
					print("CST %s VOO %.1fs %s andou %.1f m num quadro (y %.1f -> %.1f) %s" % [who, t, k, dd, (_ult[k] as Vector3).y, np.y, _st()])
		_ult[k] = np

## (teste) ninguém luta: todos os bots parados ("cegos"); os bots parceiros levantam e ficam com vida cheia
func _calma(B, exceto: Array) -> void:
	for b in B.list:
		if b.dead or exceto.has(b):
			continue
		b.blind = 1.0
		if int(b.team) == 0:
			if String(b.st) == "down":
				B.revive(b)
			b.hp = 100.0

func _voos() -> void:
	print("CST %s VOOS quadros_voando=%s saltos_diretos=%s" % [who, str(_voo), str(_salto)])

# ---------------- a (cria a partida) ----------------
func _a() -> void:
	var p = main.player
	await _ate(func(): return _cs() != null and main.mnet != null, 60.0)
	p.immortal = true
	# 1) b cai na preparação: a vai até ele e reanima
	if not await _ate(func(): return main.mnet.peers.has(other) and bool(main.mnet.peers[other].downed), 90.0):
		print("CST a REANIMAR b não caiu (%s)" % _st())
	else:
		var e: Dictionary = main.mnet.peers[other]
		var bp: Vector3 = e.pos
		_tp(p, bp + Vector3(1.0, 0.3, 0.0))
		await _wait(0.4)
		print("CST a REANIMAR perto de b: d=%.2f alvo=%s (%s)" % [p.global_position.distance_to(e.pos), str(main.revive_target() != null), _st()])
		main.start_revive()
		var t0 := Time.get_ticks_msec()
		await _ate(func(): return main._rev_b == null, 12.0)
		print("CST a REANIMAR terminou em %.1fs, b caído=%s" % [(Time.get_ticks_msec() - t0) / 1000.0, str(main.mnet.peers[other].downed)])
	# 2) luta: um bot parceiro cai e outro bot tem que reanimar, com um inimigo à vista (longe, sem atirar)
	if not await _ate(func(): return _cs().state == "fight", 120.0):
		print("CST a LUTA não começou (%s)" % _st())
	main.zone.set_process(false)          # (teste) o gás não fecha: ninguém morre no gás enquanto testa
	var B = main.bots
	# (teste) ninguém luta até o teste começar: senão os bots parceiros já caem antes e o teste fica sem bot de pé
	while _cs().state == "fight" and float(_cs().t) < 12.0:
		_calma(B, [])
		await _wait(0.3)
	_calma(B, [])
	for b in B.list:
		if int(b.team) == 0:
			b.blind = 0.0                     # os parceiros voltam a agir (quem reanima precisa andar)
	var vit = null
	for b in B.list:
		if int(b.team) == 0 and not b.dead and String(b.st) != "down":
			vit = b
			break
	var inimigo = null
	for b in B.list:
		if int(b.team) == 1 and not b.dead:
			b.blind = 60.0                    # (teste) inimigos não atiram enquanto testa
			if inimigo == null:
				inimigo = b
	if vit != null:
		B._knock(vit, null)
		var vp: Vector3 = (vit.n as Node3D).global_position
		# inimigo à vista a uns 30 m do caído (procura um lugar aberto em volta)
		if inimigo != null:
			for k in 16:
				var a := TAU * k / 16.0
				var c := vp + Vector3(sin(a), 0, cos(a)) * 30.0
				c.y = main.world.ground(c.x, c.z, vp.y + 8.0)
				var q := PhysicsRayQueryParameters3D.create(vp + Vector3(0, 1.5, 0), c + Vector3(0, 1.5, 0))
				q.exclude = [p.get_rid()]
				if absf(c.y - vp.y) < 3.0 and main.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
					(inimigo.n as Node3D).global_position = c
					break
		print("CST a BOTREV derrubei %s; inimigo %s a %.1f m (%s)" % [String(vit.name), String(inimigo.name) if inimigo else "-",
			(inimigo.n as Node3D).global_position.distance_to(vp) if inimigo else -1.0, _st()])
		var ok := false
		var reinicios := 0
		var last_p := 0.0
		var viu := 0
		for k in 50:
			await _wait(0.5)
			if inimigo != null:
				inimigo.hp = 100.0              # (teste) o inimigo à vista não morre
				inimigo.blind = 60.0
			if vit.dead:
				print("CST a BOTREV %s morreu caído (%.1fs, reinícios=%d)" % [String(vit.name), k * 0.5, reinicios])
				break
			if String(vit.st) != "down":
				ok = true
				print("CST a BOTREV %s levantou em %.1fs (reinícios=%d, quadros com inimigo à vista=%d)" % [String(vit.name), k * 0.5, reinicios, viu])
				break
			var rp := float(vit.get("rev_p", 0.0))
			if rp < last_p - 0.05:
				reinicios += 1
			last_p = rp
			var quem := []
			for b in B.list:
				if int(b.team) == 0 and not b.dead and b != vit:
					if b.tgt != null:
						viu += 1
					quem.append("%s st=%s alvo=%s rev_t=%.1f" % [String(b.name), String(b.st), str(b.tgt != null), float(b.get("rev_t", 0.0))])
			if k % 4 == 0:
				print("CST a BOTREV %.1fs rev_p=%.2f %s" % [k * 0.5, rp, str(quem)])
		if not ok and not vit.dead:
			print("CST a BOTREV %s NÃO levantou em 25 s (reinícios=%d)" % [String(vit.name), reinicios])
	# 3) b (que não roda os bots) reanima um bot parceiro: os outros bots ficam parados para não ajudar
	_calma(B, [])
	await _wait(1.2)
	var vit2 = null
	for b in B.list:
		if int(b.team) == 0 and not b.dead and String(b.st) != "down" and b != vit:
			vit2 = b
			break
	if vit2 == null:
		for b in B.list:
			if int(b.team) == 0 and not b.dead and String(b.st) != "down":
				vit2 = b
				break
	if vit2 == null:
		print("CST a RBOT sem bot parceiro de pé")
		var fx := FileAccess.open(dir + "rb.txt", FileAccess.WRITE)
		fx.store_string("-1")
		fx.close()
	else:
		for b in B.list:
			if int(b.team) == 0 and b != vit2 and not b.dead:
				b.blind = 30.0
		B._knock(vit2, null)
		var f := FileAccess.open(dir + "rb.txt", FileAccess.WRITE)
		f.store_string(str(int(vit2.i)))
		f.close()
		print("CST a RBOT derrubei %s (i=%d) para b reanimar (%s)" % [String(vit2.name), int(vit2.i), _st()])
		var ok2 := false
		var chegou := false
		for k in 60:
			await _wait(0.5)
			if main.mnet._rb.has(int(vit2.i)):
				chegou = true
			if vit2.dead:
				print("CST a RBOT %s morreu caído" % String(vit2.name))
				break
			if String(vit2.st) != "down":
				ok2 = true
				print("CST a RBOT %s levantou em %.1fs (progresso de b chegou=%s)" % [String(vit2.name), k * 0.5, str(chegou)])
				break
			if k % 4 == 0:
				print("CST a RBOT %.1fs rev_p=%.2f progresso_de_b=%s" % [k * 0.5, float(vit2.rev_p), str(main.mnet._rb.has(int(vit2.i)))])
		if not ok2 and not vit2.dead:
			print("CST a RBOT %s NÃO levantou (progresso de b chegou=%s)" % [String(vit2.name), str(chegou)])
		for b in B.list:
			b.blind = 0.0
	# 4) rodada nova (troca de cidade): ninguém pode vir voando até o quadrado novo
	await _wait(1.0)
	var r0 := int(_cs().round_n)
	for b in B.list:
		if int(b.team) == 1 and not b.dead:
			b.hp = 0.0
			B._die(b, "player")
	print("CST a RODADA fim da 1ª (%s)" % _st())
	await _ate(func(): return int(_cs().round_n) > r0 and _cs().state == "prep" and float(_cs().t) > 3.0, 40.0)
	print("CST a RODADA nova (%s)" % _st())
	await _ate(func(): return _cs().state == "fight" and float(_cs().t) > 2.0, 40.0)
	main.zone.set_process(false)
	# 5) fim da partida: placar no fim e a rodada acaba (os bots inimigos caem)
	var c = _cs()
	c.score[0] = c.WIN - 1
	var f2 := FileAccess.open(dir + "fim.txt", FileAccess.WRITE)
	f2.store_string(str(Time.get_unix_time_from_system()))
	f2.close()
	for b in B.list:
		if int(b.team) == 1 and not b.dead:
			b.hp = 0.0
			B._die(b, "player")
	print("CST a FIM forçado (%s)" % _st())
	await _ate(func(): return main.ended, 30.0)
	print("CST a FIM tela=%s (%s)" % [str(main.ended), _st()])
	await _wait(6.0)
	_mvp()
	await _wait(4.0)
	_mvp()
	_voos()
	print("CST a FEEDTOTAL %d" % _feed_n)
	get_tree().quit()

# ---------------- b (parceiro) ----------------
func _b() -> void:
	var p = main.player
	await _ate(func(): return _cs() != null and main.mnet != null, 60.0)
	p.immortal = true
	await _ate(func(): return _cs().state == "prep" and float(_cs().t) > 6.0, 90.0)
	p.immortal = false
	p.hp = 30.0
	print("CST b CAI agora (%s) mates=%d" % [_st(), int(main.bots.standing_mates())])
	p._knock()
	var t0 := Time.get_ticks_msec()
	var up := await _ate(func(): return not p.downed or p.dead, 25.0)
	print("CST b REANIMADO=%s em %.1fs morto=%s revive_p=%.2f (%s)" % [str(up and not p.dead), (Time.get_ticks_msec() - t0) / 1000.0, str(p.dead), float(p.revive_p), _st()])
	p.immortal = true
	# reanima o bot que a derrubou (os bots rodam no aparelho de a)
	if await _ate(func(): return FileAccess.file_exists(dir + "rb.txt"), 200.0):
		await _wait(0.3)
		var bi := int(FileAccess.get_file_as_string(dir + "rb.txt"))
		var bb = null
		for b in main.bots.list:
			if int(b.i) == bi:
				bb = b
		if bi < 0:
			print("CST b RBOT pulado (a não tinha bot de pé)")
		elif bb == null:
			print("CST b RBOT bot %d não existe aqui" % bi)
		else:
			await _ate(func(): return String(bb.st) == "down", 5.0)
			await _wait(0.6)
			var bp: Vector3 = (bb.n as Node3D).global_position
			_tp(p, bp + Vector3(1.1, 0.3, 0.0))
			await _wait(0.5)
			print("CST b RBOT perto de %s: d=%.2f st=%s alvo=%s (%s)" % [String(bb.name), p.global_position.distance_to((bb.n as Node3D).global_position),
				String(bb.st), str(main.revive_target() != null), _st()])
			main.start_revive()
			var t1 := Time.get_ticks_msec()
			var ini := main._rev_b != null
			await _ate(func(): return main._rev_b == null, 12.0)
			print("CST b RBOT reanimação começou=%s terminou em %.1fs" % [str(ini), (Time.get_ticks_msec() - t1) / 1000.0])
			await _wait(2.5)
			print("CST b RBOT %s aqui st=%s (o dono manda)" % [String(bb.name), String(bb.st)])
	# fim: perde as mensagens das rodadas por um tempo (a mensagem do fim não chega)
	await _ate(func(): return FileAccess.file_exists(dir + "fim.txt"), 200.0)
	if perde:
		await _wait(1.5)
		var mn = main.mnet
		print("CST b perdendo as mensagens das rodadas (%s)" % _st())
		mn.contra = null
		await _wait(5.5)
		mn.contra = _cs()
		print("CST b voltou a receber (%s)" % _st())
	var fim := await _ate(func(): return main.ended, 40.0)
	print("CST b FIM tela=%s (%s)" % [str(fim), _st()])
	await _wait(6.0)
	_mvp()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + "b_fim.png")
	await _wait(4.0)
	_mvp()
	_voos()
	print("CST b FEEDTOTAL %d" % _feed_n)
	get_tree().quit()

func _mvp() -> void:
	var mn = main.get("mnet")
	if mn:
		print("CST %s MVPNET roda_bots=%s dono=%s ep=%d match_t=%.1f ai=%s" % [who, str(mn.is_host), String(mn.host), int(mn.epoch), float(main.match_t), JSON.stringify(mn.results.get("ai", {}))])
	for c in main.get_children():
		var s = c.get_script()
		if s and String(s.resource_path).ends_with("match_end.gd"):
			var R: Array = c.MR.ranked(c.MR.members(main)) if c.get("MR") != null else []
			print("CST %s MVP=%s eu=%s lista=%s" % [who, String(c._mvp), String(Game.profile.id), str(R.map(func(r): return "%s:%s:k%d:as%d:d%d:t%d:v%s:s%d" % [String(r.get("id", "")), String(r.get("n", "")), int(r.get("kills", 0)), int(r.get("as", 0)), int(r.get("dmg", 0)), int(r.get("time", 0)), str(r.get("alive", false)), int(c.MR.score(r)) if c.MR.has_method("score") else -1]))])
			return
	print("CST %s MVP sem tela final" % who)
