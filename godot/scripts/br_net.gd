## BATTLE ROYALE ONLINE COM VÁRIAS EQUIPES DE VERDADE: a partida da equipe (match_net.gd) com inimigos de verdade.
##  - todos os jogadores reais que se juntaram na ilha de espera (espera.gd) ficam na mesma sala; "side" diz a
##    equipe de cada um (0, 1, 2...). Os bots completam os 100 jogadores;
##  - parceiros de verdade ficam em "peers" (como antes: minimapa, espectador, reanimar, marcações);
##    inimigos de verdade ficam em "foes" (aparecem no avião/paraquedas/chão/veículos, levam tiro e matam,
##    sem nome em cima da cabeça). Marcações, águia e reanimar de outra equipe não chegam aqui;
##  - um aparelho roda os bots; se ele sair, o próximo da partida (na ordem de "all_ids", igual em todos) assume;
##  - tiro em inimigo de verdade: quem atira manda o dano para ele; quem morre avisa quem matou (abate).
## Sem dado pessoal: nome do jogo, ID do jogo e números da partida.
extends "res://scripts/match_net.gd"

const FOE_T := 1000         # time dos inimigos de verdade para os bots (longe dos números das equipes de bots)

var side := {}           # id -> equipe (0, 1, 2...)
var my_side := 0
var all_ids: Array = []
var foes := {}
# (quem me acertou por último e o aviso do abate ficam em match_net.gd: abate_acerto / abate_credito)
const TEAM_ONLY := ["ping", "unping", "tping", "egm", "rv", "sq", "sa", "sd", "jlp", "jlr", "jln"]

func setup(m, info: Dictionary) -> void:
	side = (info.get("side", {}) as Dictionary).duplicate()
	all_ids = (info.get("m", []) as Array).duplicate()
	var my_id := String(Game.profile.id)
	my_side = int(side.get(my_id, 0))
	var mine := []
	for id in all_ids:
		if int(side.get(String(id), 0)) == my_side:
			mine.append(String(id))
	var inf := info.duplicate()
	inf["m"] = mine                   # "members" = só a minha equipe (espectador, minimapa, resultado)
	super.setup(m, inf)
	# (o mesmo que peers.get(id, foes.get(id, {})), sem montar um {} a cada chamada)
	bots.remote_player = func(id: String): return peers[id] if peers.has(id) else (foes[id] if foes.has(id) else {})
	bots.remote_ids = func(): return peers.keys() + foes.keys()
	pre_bonecos(all_ids.size() - 1)                  # match_net.gd: os bonecos dos inimigos de verdade também

func is_foe(id: String) -> bool:
	return int(side.get(id, my_side)) != my_side

## equipes inimigas de verdade que ainda têm alguém (vivo ou caído) na partida
func foe_teams_alive() -> int:
	var t := {}
	var now := Time.get_ticks_msec()
	for pid in foes:
		var e: Dictionary = foes[pid]
		if not e.dead and not _gone.has(pid) and now - int(e.last) < 15000:
			t[int(side.get(String(pid), -1))] = true
	return t.size()

func foes_alive() -> int:
	var n := 0
	for pid in foes:
		if not foes[pid].dead and not _gone.has(pid):
			n += 1
	return n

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

func _elect() -> void:
	if is_host or (em_volta and not _vb_ok) or _acabou():
		return                                      # (voltando para a partida ou partida acabada: ninguém assume)
	if _dono_vivo():
		return
	if not _minha_rede_ok():
		return                                      # (a minha internet parada: não viro um segundo host)
	for id in all_ids:
		if String(id) == host:
			continue
		if _present(String(id)):
			if String(id) == me:
				_take_over()
			return

# ---------------- receber ----------------
func _peer_state(pid: String, m: Dictionary) -> void:
	if not is_foe(pid):
		super._peer_state(pid, m)
		if peers.has(pid):
			peers[pid]["team"] = 0
		return
	# inimigo: usa o mesmo caminho dos parceiros (avião, paraquedas, veículo, roupa) e guarda à parte
	if foes.has(pid):
		peers[pid] = foes[pid]
	super._peer_state(pid, m)
	if peers.has(pid):
		var e: Dictionary = peers[pid]
		peers.erase(pid)
		foes[pid] = e
		e["team"] = FOE_T + int(side.get(pid, 0))
		e["foe"] = true

func _event(d: Dictionary) -> void:
	var k := String(d.get("k", ""))
	var from := String(d.get("from", ""))
	if k in TEAM_ONLY and is_foe(from):
		return                                      # coisa de equipe (marcação, águia, reanimar, pager) de outra equipe
	if vigia and not vigia.simples(from):
		return                                      # de fora da partida (ou banido)
	var to := String(d.get("to", ""))
	match k:
		"pvp":                                      # um inimigo de verdade me acertou (a vigia confere antes)
			if to == me and _pvp_ok(d):
				_pvp_vale(d)                        # match_net.gd (o que ficou na fila do _escondido vale depois, lá)
		"pk", "pk2":                                # derrubei de vez um inimigo de verdade (ele avisa, assinado; "pk2" = de novo)
			if _pk_rx(d, from):                     # match_net.gd: confere, confirma e conta uma vez só
				if gun:
					gun.kill_confirmed("p:" + from)
				bots.kills += 1
				if bool(d.get("hs", false)):
					bots.hs_kills += 1
				if bots.on_player_kill.is_valid():
					bots.on_player_kill.call(String(d.get("n", "")))
				# (o chat de abates vem de quem morreu: "kf", para todos da partida — antes saía aqui também e
				# quem matou via a mesma linha duas vezes)
		"pa":                                       # finalizei quem outro derrubou: ASSISTÊNCIA (quem morreu avisa, assinado)
			if _pk_rx(d, from):                     # match_net.gd: confere, confirma e conta uma vez só
				bots.p_assists += 1
				if gun:
					gun.kill_confirmed("p:" + from, "assist")
		_:
			super._event(d)

# ---------------- todo quadro ----------------
func _process(dt: float) -> void:
	_ler_rede()                                     # match_net.gd: antes de juntar (parceiro novo fica em peers)
	# os inimigos andam/aparecem pelo mesmo código dos parceiros, só sem o nome em cima da cabeça
	var mine := peers
	var all := peers.duplicate()
	all.merge(foes)
	peers = all
	super._process(dt)
	peers = mine
	for pid in foes:
		var e: Dictionary = foes[pid]
		(e.tag as Node3D).visible = false
	if mq == null:
		return
	_abate_tick()                                   # match_net.gd: abate de quem me matou (e manda de novo até confirmar)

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
		if e.has("vsb"):
			# sentado num veículo: o corpo do quadril ao alto da cabeça como aparece na tela (tronco virado para a mira,
			# para fora da janela do carro: remote_arms.gd). A lataria continua parando a bala antes (o raio do tiro)
			var sb: Array = RA.seat_body(e)
			if sb.size() == 2:
				var a3: Vector3 = sb[0]
				var b3: Vector3 = sb[1]
				var t3: float = DZBots._ray_capsule(o, d, a3, b3, 0.28)
				if t3 >= 0.0 and t3 < bd:
					bd = t3
					var hp3 := o + d * t3
					best = {"id": pid, "point": hp3, "head": (hp3 - a3).dot((b3 - a3).normalized()) > a3.distance_to(b3) - 0.2}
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

func count() -> int:
	return 1 + peers.size() + foes.size()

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
