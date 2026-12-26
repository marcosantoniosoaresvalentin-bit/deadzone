## CONTRA SQUAD ONLINE: a partida da equipe (match_net.gd) com os dois lados.
##  - todo mundo da partida (os dois lados) fica na mesma sala; "side" diz o lado de cada um
##    (0 = lado de quem criou a partida, 1 = o outro). Neste aparelho a minha equipe é sempre a vermelha;
##  - parceiros de verdade ficam em "peers" (como no Battle Royale: minimapa, espectador, reanimar);
##    inimigos de verdade ficam em "foes" (aparecem, levam tiro, matam, sem nome em cima da cabeça);
##  - um aparelho roda os bots e as rodadas (cidade, quadrados, compra, luta, placar); os outros seguem.
##    Se ele sair, o próximo da partida (na ordem de "all_ids", igual em todos) assume do ponto em que estava;
##  - tiro em inimigo de verdade: quem atira manda o dano para ele; quem morre avisa quem matou (abate e dinheiro).
## Sem dado pessoal: nome do jogo, ID do jogo e números da partida.
extends "res://scripts/match_net.gd"

var side := {}           # id -> 0/1
var my_side := 0
var all_ids: Array = []  # todos da partida (dos dois lados), na ordem combinada
var foes := {}           # inimigos de verdade (mesmo formato de peers)
var contra               # contra.gd (rodadas)
# (quem me acertou por último e o aviso do abate ficam em match_net.gd: abate_acerto / abate_credito)

func setup(m, info: Dictionary) -> void:
	side = (info.get("side", {}) as Dictionary).duplicate()
	all_ids = (info.get("m", []) as Array).duplicate()
	for id in all_ids:
		if not side.has(String(id)):
			side[String(id)] = 0          # sem lado na partida (equipe sem adversário achado): todos do mesmo lado
	var my_id := String(Game.profile.id)
	my_side = int(side.get(my_id, 0))
	var mine := []
	for id in all_ids:
		if int(side.get(String(id), 0)) == my_side:
			mine.append(String(id))
	var inf := info.duplicate()
	inf["m"] = mine                   # "members" = só a minha equipe (ranking, espectador, minimapa)
	super.setup(m, inf)
	# (o mesmo que peers.get(id, foes.get(id, {})), sem montar um {} a cada chamada)
	bots.remote_player = func(id: String): return peers[id] if peers.has(id) else (foes[id] if foes.has(id) else {})
	bots.remote_ids = func(): return peers.keys() + foes.keys()
	pre_bonecos(all_ids.size() - 1)                  # match_net.gd: os bonecos do outro lado também

func is_foe(id: String) -> bool:
	return int(side.get(id, my_side)) != my_side

## relógio do gás (match_net.gd _zona_acerta): no Contra Squad a zona é da rodada (contra.gd zera a cada rodada e só
## liga na luta), então só vale na luta e na mesma rodada de quem roda os bots
func _zona_rodada() -> int:
	if contra == null or String(contra.state) != "fight":
		return -1
	return maxi(1, int(contra.round_n))

## ordem de quem assume os bots e as rodadas: a mesma em todos os aparelhos
func _rank(id: String) -> int:
	var i := all_ids.find(id)
	return i if i >= 0 else 999

func _present(id: String) -> bool:
	if id == me:
		return true
	if _gone.has(id):
		return false
	var e: Dictionary = peers.get(id, foes.get(id, {}))
	return not e.is_empty() and Time.get_ticks_msec() - int(e.last) < 3500

## eu rodava as rodadas e outro já rodava antes (ele assumiu enquanto eu carregava): sigo as rodadas dele
## (contra.gd: a próxima mensagem dele vale inteira, mesmo com o número da rodada igual ao da que eu tinha começado)
func _step_down() -> void:
	super._step_down()
	if contra and is_instance_valid(contra):
		contra.seguir_outro()

func _elect() -> void:
	if is_host or _acabou():
		return
	if _dono_vivo():
		return
	if not _minha_rede_ok():
		return                                      # (a minha internet parada: não viro um segundo host)
	_assume_primeiro()

## o primeiro da partida (na ordem de all_ids, igual em todos) que ainda está aqui assume; sendo eu, assumo agora
func _assume_primeiro() -> void:
	for id in all_ids:
		if String(id) == host:
			continue
		if _present(String(id)):
			if String(id) == me:
				_take_over()
			return

func _take_over() -> void:
	super._take_over()
	if contra and is_instance_valid(contra):
		contra.vira_quem_roda()         # (estava rodando as rodadas sozinho, sem conexão: agora valem para todos)

## (contra.gd, esperando a 1ª rodada) sem conexão desde o começo e nenhuma rodada: os bots passam a pensar aqui, sem
## eu virar quem roda a partida para os outros (nada sai daqui; a época não muda). Antes ficava esperando para sempre.
## Quem assumisse sem conexão (época nova) tirava a partida de quem ficou conectado na volta da rede
func joga_sozinho() -> bool:
	if is_host or _acabou():
		return false
	bots.take_over()
	for b in bots.list:
		(b as Dictionary).erase("tp")   # (pacote velho: se eu assumir de vez depois, os bots não voltam para lá)
	return true

## (contra.gd, esperando a 1ª rodada) conectado, quem roda vivo e nenhuma rodada há tempo demais: o primeiro da partida
## que ainda está aqui assume, como se quem roda tivesse saído
func assumir_espera() -> void:
	if is_host or _acabou():
		return
	_assume_primeiro()

## a rede voltou e outro aparelho roda a partida (chegou pacote dos bots ou rodada dele): eu rodava as rodadas sozinho,
## sem conexão; os bots voltam a só mostrar o que ele manda e as rodadas passam a ser as dele
func _volta_rede(hh: String) -> void:
	if is_host or _acabou() or contra == null or not is_instance_valid(contra) or not bool(contra.get("_sozinho")):
		return
	if hh == "" or hh == me or (vigia and not vigia.participa(hh)):
		return
	print("CONTRA rede voltou: sigo %s (deixo as rodadas daqui)" % hh)
	bots.give_up()
	contra.sai_sozinho()

# ---------------- receber ----------------
func _rx(topic: String, d: Dictionary, raw := "") -> void:
	if (topic == room + "b" or topic == room + "cs") and not is_host and contra and bool(contra.get("_sozinho")):
		var hv = d.get("h")
		_volta_rede(String(hv) if hv is String else "")
	if topic == room + "cs":
		var hh := String(d.get("h", ""))
		if hh != me and contra:
			if vigia:
				if vigia.banidos.has(hh) or vigia._critico(hh, raw if raw != "" else (String(mq.raw_text) if mq else ""), d) < 0:
					return                              # rodadas de quem não roda (ou alguém se passando por ele)
				if hh != host and not vigia.participa(hh):
					return
			if hh != host:
				# só quem roda os bots manda nas rodadas (a troca vem pelo pacote dos bots, assinado e com a época):
				# antes a rodada atrasada de quem já tinha largado (ou de um segundo dono) mudava o dono aqui e
				# a rodada voltava, levando o jogador de volta para o quadrado no meio da luta
				return
			_host_seen = maxi(_host_seen, Time.get_ticks_msec())   # rodada assinada de quem roda: ele está vivo
			contra.net_apply(d)
		return
	super._rx(topic, d, raw)

func _peer_state(pid: String, m: Dictionary) -> void:
	if is_foe(pid):
		_foe_state(pid, m)
		return
	super._peer_state(pid, m)
	if peers.has(pid):
		peers[pid]["team"] = 0

## emote do outro jogador (scripts/emotes.gd): o som começa junto com o clipe e para se ele sair do emote antes do fim
func _emote_som(e: Dictionary, anim: String) -> void:
	var EM = preload("res://scripts/emotes.gd")
	var md = e.get("model")
	if not (md is Node3D) or not is_instance_valid(md):
		return
	var id: String = EM.by_clip(anim)
	if id != "":
		EM.play_sfx(id, md)
	elif String(e.get("anim", "")).begins_with("Emote_"):
		EM.stop_sfx(md)

func _foe_state(pid: String, m: Dictionary) -> void:
	if _gone.has(pid):
		return
	var e: Dictionary = foes.get(pid, {})
	if e.is_empty():
		e = _make_peer(pid, m)
		peers.erase(pid)
		foes[pid] = e
		e["team"] = 1
		(e.tag as Node3D).visible = false
	e.n = String(m.get("n", "Jogador")).substr(0, 18)
	if not _tp_peer(e, m):
		return                                      # chegou fora de ordem: o estado mais novo já valeu (match_net.gd)
	e.trot = _num(m.get("r"), 0.0)
	e.last = Time.get_ticks_msec()
	var dead := bool(m.get("d", false))
	if dead and not e.dead:
		e["dt0"] = Time.get_ticks_msec()
	elif not dead:
		e.erase("dt0")
		if e.dead:
			e.pos = e.tpos                       # voltou na rodada nova: aparece direto no quadrado
	e.dead = dead
	e.downed = bool(m.get("dn", false))
	e.air = int(m.get("air", 0))
	e.stance = int(m.get("st", 0))
	e.hp = float(m.get("hp", 100))
	e.dhp = float(m.get("dhp", 0))
	var anim: String = "Death" if e.dead else String(m.get("a", "Idle"))
	if anim != e.anim and e.ap and (e.ap as AnimationPlayer).has_animation(anim):
		_emote_som(e, anim)
		e.anim = anim
		(e.ap as AnimationPlayer).play(anim, 0.2)
	preload("res://scripts/asa.gd").rede(e, anim, self)     # asa de planar dele: aberta enquanto plana, poeira no pouso
	# arma na mão (com a skin) ou granada; levantada (mirando/atirando) e o ângulo da mira (remote_arms.gd)
	e["aim"] = int(_num(m.get("ai"), 0.0)) == 1
	e["pt"] = _num(m.get("pt"), 0.0)                # dado da rede: nulo ou lista não fecha o jogo (_num)
	e["ln"] = clampf(_num(m.get("ln"), 0.0), -1.0, 1.0)     # inclinado para o lado (inclinar.gd; sem "ln" = reto)
	RA.set_gun(e, String(m.get("w", "")), String(m.get("ws", "")), String(m.get("g", "")))
	var o := "%s|%s|%s|%s" % [m.get("o", ""), m.get("t", ""), m.get("p", ""), m.get("ac", "")]
	if o != e.look:
		e.look = o
		var OF = load("res://scripts/outfit.gd")
		OF.apply(e.model, String(m.get("o", "")))
		OF.apply_pants(e.model, String(m.get("p", "")))
		OF.apply_shoes(e.model, String(m.get("t", "")))
		OF.apply_acc_code(e.model, String(m.get("ac", "")))      # óculos e máscara
	var hl := int(m.get("hl", 0))     # capacete e colete vestidos (equip.gd): nível, 0 = sem
	var vl := int(m.get("vl", 0))
	if not preload("res://scripts/equip.gd").visivel():
		hl = 0                         # "Não mostrar" nas configurações: ninguém aparece de capacete nem de colete
		vl = 0
	if hl != int(e.get("hl", 0)) or vl != int(e.get("vl", 0)):
		if (vl > 0) != (int(e.get("vl", 0)) > 0) and int(e.get("bag", 0)) > 0:
			e["bag"] = -1                # a mochila muda de lugar (vai por cima do colete)
		e["hl"] = hl
		e["vl"] = vl
		preload("res://scripts/equip.gd").wear(e.model, hl, vl)
	var kc := String(m.get("kc", ""))  # chaveiros da mochila dele (chaveiros.gd codigo)
	if kc != String(e.get("kc", "")):
		e["kc"] = kc
		preload("res://scripts/mochila.gd").chaveiros(e.model, preload("res://scripts/chaveiros.gd").de_codigo(kc))
	var bag := int(m.get("b", 0))     # mochila nas costas (mochila.gd) e a skin dela
	var bs := String(m.get("bs", ""))
	if bag != int(e.get("bag", 0)) or bs != String(e.get("bs", "")):
		e["bag"] = bag
		e["bs"] = bs
		preload("res://scripts/mochila.gd").wear(e.model, bag, bs)

func _event(d: Dictionary) -> void:
	var to := String(d.get("to", ""))
	var from := String(d.get("from", ""))
	if vigia and not vigia.simples(from):
		return                                      # de fora da partida (ou banido)
	match String(d.get("k", "")):
		"pvp":                                      # um inimigo de verdade me acertou (a vigia confere antes)
			if to == me and _pvp_ok(d):
				_pvp_vale(d)                        # match_net.gd (o que ficou na fila do _escondido vale depois, lá)
		"pk", "pk2":                                # matei um inimigo de verdade (ele avisa, assinado; "pk2" = de novo)
			if _pk_rx(d, from):                     # match_net.gd: confere, confirma e conta uma vez só
				if gun:
					gun.kill_confirmed("p:" + from)
				bots.kills += 1
				if bool(d.get("hs", false)):
					bots.hs_kills += 1
				if bots.on_player_kill.is_valid():
					bots.on_player_kill.call(String(d.get("n", "")))
				# (o chat de abates vem de quem morreu: "kf", para todos da partida)
		"pa":                                       # finalizei quem outro derrubou: ASSISTÊNCIA (quem morreu avisa, assinado)
			if _pk_rx(d, from):                     # match_net.gd: confere, confirma e conta uma vez só
				bots.p_assists += 1
				if gun:
					gun.kill_confirmed("p:" + from, "assist")
		_:
			super._event(d)

# ---------------- todo quadro ----------------
func _process(dt: float) -> void:
	super._process(dt)
	if mq == null:
		return
	var now := Time.get_ticks_msec()
	for pid in foes.keys():
		var e: Dictionary = foes[pid]
		var md: Node3D = e.model
		_mover(e, dt, now)                          # match_net.gd: anda pela velocidade dele e corrige sem tranco
		var tf: Transform3D = Transform3D(Basis(Vector3.UP, float(e.rot)) * Basis.from_scale(Vector3.ONE * DZChar.S), e.pos)
		if md.global_transform != tf:
			md.global_transform = tf                    # parado (ou morto escondido): não avisa esqueleto e malhas de novo
		md.visible = not _gone.has(pid) and not (e.dead and now - int(e.get("dt0", now)) > 1500) and now - int(e.last) < 15000
		var hand: MeshInstance3D = e.hand
		hand.visible = hand.mesh != null and not e.dead and not e.downed and md.visible
		RA.place(e, dt, hand.visible)                # arma nas duas mãos, boca para a frente
		if now - int(e.last) > 15000:
			e.dead = true
	_abate_tick()                                   # match_net.gd: abate de quem me matou (e manda de novo até confirmar)

## rodadas (só quem roda: contra.gd chama)
func cs_send(d: Dictionary) -> void:
	if mq and mq.connected:
		d["h"] = me
		_pub_assinado(room + "cs", d)               # assinado: ninguém manda rodada no lugar de quem roda

# ---------------- tiros em inimigos de verdade (gun.gd) ----------------
func ray_hit(o: Vector3, d: Vector3, maxd: float) -> Dictionary:
	tiro_o = o                                       # match_net.gd: o acerto vai com a origem do raio ("o")
	var best := {}
	var bd := maxd
	var now := Time.get_ticks_msec()
	for pid in foes:
		var e: Dictionary = foes[pid]
		if e.dead or now - int(e.last) > ACERTO_VELHO or int(e.air) == 1 or not (e.model as Node3D).visible:
			continue
		var base: Vector3 = (e.model as Node3D).global_position
		var top: float = 0.75 if e.downed else [1.58, 1.15, 0.45][clampi(int(e.stance), 0, 2)]
		# inclinado para o lado (inclinar.gd): o tronco e a cabeça saem para o lado, como ele aparece na tela
		var hr: Dictionary = INCL.ray(o, d, base, 0.25 if top > 0.6 else 0.1, top, 0.0 if e.downed else float(e.get("lns", 0.0)),
			float(e.get("rot", 0.0)), int(e.stance) == 0 and not e.downed)
		if not hr.is_empty() and float(hr.t) < bd:
			bd = float(hr.t)
			best = {"id": pid, "point": o + d * bd, "head": bool(hr.head)}
	return best

func damage(pid: String, amount: float, head: bool, wid := "") -> void:
	_pvp_add(pid, amount, head, wid)          # match_net.gd: junta os chumbos, confere e manda assinado

## granada (ou fogo do molotov) de um inimigo de verdade me pegou (a conta foi feita aqui, nade.gd/fire.gd):
## morrendo, ele fica com o abate (como no tiro)
func nade_hit(from: String, dmg: float, fire: bool, at: Vector3) -> void:
	if player.dead:
		return
	var e: Dictionary = foes.get(from, {})
	player.killer = "%s|%s" % [String(e.get("n", "Jogador")), "molotov" if fire else "granada"]
	abate_acerto(from, player.killer, false)
	if not fire:
		player.mark_hit(at)
	player.hurt(dmg, false, not fire, fire)
