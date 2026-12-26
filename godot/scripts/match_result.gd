## RESULTADO DA PARTIDA (só dados, sem tela): junta os números de cada membro da equipe — você, os parceiros
## de verdade (cada aparelho mede o próprio jogador e manda pela rede da partida) e os bots parceiros (quem roda
## os bots mede e manda) — e calcula a pontuação, o ranking e o MVP.
## Todos os aparelhos fazem a mesma conta com os mesmos dados, então chegam no mesmo MVP.
## Número que não foi medido fica -1 (a tela mostra "N/D"); nada é inventado.
extends RefCounted

## pontuação do MVP: abates pesam mais, mas dano, assistências e tempo vivo também contam
static func score(m: Dictionary) -> float:
	var s := 0.0
	s += maxf(0.0, float(m.get("kills", 0))) * 100.0
	s += maxf(0.0, float(m.get("as", 0))) * 45.0
	s += maxf(0.0, float(m.get("dmg", 0))) * 0.6
	s += maxf(0.0, float(m.get("time", 0))) * 0.25
	if bool(m.get("alive", false)):
		s += 60.0
	return s

## ranking: maior pontuação primeiro; empate: mais abates, mais dano, depois o ID (sempre a mesma ordem)
static func ranked(list: Array) -> Array:
	var L := list.duplicate()
	L.sort_custom(func(a, b):
		var sa := score(a)
		var sb := score(b)
		if not is_equal_approx(sa, sb):
			return sa > sb
		if int(a.get("kills", 0)) != int(b.get("kills", 0)):
			return int(a.get("kills", 0)) > int(b.get("kills", 0))
		if int(a.get("dmg", 0)) != int(b.get("dmg", 0)):
			return int(a.get("dmg", 0)) > int(b.get("dmg", 0))
		return String(a.id) < String(b.id))
	return L

## meus números (o que este aparelho mediu)
static func mine(main) -> Dictionary:
	var B = main.bots
	var G = main.gun
	var P = main.player
	var OF = load("res://scripts/outfit.gd")
	var acc := -1.0
	if G and int(G.shots_fired) > 0:
		acc = snappedf(100.0 * float(G.shots_hit) / float(G.shots_fired), 0.1)
	return {"id": String(Game.profile.id), "n": String(Game.profile.name), "pic": int(Game.profile.get("pic", 0)), "lvl": int(Game.profile.level),
		"bot": false, "kills": int(B.kills), "as": -1, "pa": int(B.p_assists), "dmg": int(B.dmg_by_player), "acc": acc, "time": int(main.alive_t),
		"dist": int(main.walked), "hs": int(B.hs_kills), "alive": not P.dead, "o": OF.equipped(), "t": OF.equipped("shoes"), "p": OF.equipped("pants"), "ac": OF.acc_code(), "c": DZChar.mine()}

## quem roda os bots: assistências de cada jogador de verdade e os números dos bots parceiros
static func host_part(main) -> Dictionary:
	var B = main.bots
	var me := String(Game.profile.id)
	var asm := {}
	for k in B.assists:
		var ks := String(k)
		if ks == "P":
			asm[me] = int(B.assists[k])
		elif ks.begins_with("R:"):
			asm[ks.substr(2)] = int(B.assists[k])
	var ai := []
	# depois do fim o relógio da partida para: o tempo de quem morreu é contado até o fim (não muda mais, e todos os
	# aparelhos chegam na mesma conta do MVP)
	var agora := Time.get_ticks_msec()
	if bool(main.get("ended")) and int(main.get("end_ms")) > 0:
		agora = int(main.get("end_ms"))
	if int(B.team_size) > 1:
		for b in B.list:
			if int(b.team) != 0:
				continue
			var t := float(main.match_t)
			if b.dead and b.has("dt_ms"):
				t = float(main.match_t) - float(agora - int(b.dt_ms)) / 1000.0
			ai.append({"id": "b%d" % int(b.i), "n": String(b.name), "bot": true, "kills": int(b.get("sk", 0)),
				"as": int(B.assists.get("b%d" % int(b.i), 0)), "dmg": int(float(b.get("sdmg", 0.0))), "acc": -1.0,
				"time": int(maxf(0.0, t)), "dist": -1, "alive": not b.dead, "lvl": 0, "pic": -1,
				"c": String((b.n as Node).get_meta("ch", "m")) if is_instance_valid(b.n) else "m"})
	return {"as": asm, "ai": ai}

## todos os membros da equipe com os números que já chegaram (quem ainda não mandou vem com "wait")
static func members(main) -> Array:
	var me := mine(main)
	var mn = main.get("mnet")
	var hp: Dictionary = {}
	if mn == null or bool(mn.is_host):
		hp = host_part(main)
	else:
		hp = mn.results.get("ai", {})
	var asm: Dictionary = hp.get("as", {})
	var have := mn == null or bool(mn.is_host) or not hp.is_empty()     # já sei as assistências de todos
	var out := []
	# assistências: as dos bots (de quem roda os bots) + as em jogadores de verdade ("pa": finalizei quem outro derrubou)
	me["as"] = (int(asm.get(me.id, 0)) + int(me.get("pa", 0))) if have else -1
	out.append(me)
	if mn:
		for id in mn.members:
			var pid := String(id)
			if pid == me.id:
				continue
			var r: Dictionary = (mn.results.get(pid, {}) as Dictionary).duplicate()
			if r.is_empty():
				var e: Dictionary = mn.peers.get(pid, {})
				r = {"id": pid, "n": String(e.get("n", pid)), "bot": false, "kills": 0, "dmg": 0, "time": 0, "acc": -1.0, "dist": -1,
					"alive": not bool(e.get("dead", true)), "wait": true, "pic": 0, "lvl": 0}
			r["id"] = pid
			r["as"] = (int(asm.get(pid, 0)) + int(r.get("pa", 0))) if have else -1
			out.append(r)
	for a in hp.get("ai", []):
		out.append(a)
	return out
