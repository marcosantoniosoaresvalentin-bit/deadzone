## Teste (só no computador, sem janela): BOTS ANDANDO no mapa próprio do Contra Squad (res://map_cs1/).
##   godot --headless --path . -s res://tools/cs1_bots_test.gd -- --contra --csmapa=cs1 --perfil=teste_p6 [--dur=75] [--semnav]
##       [--desarmados] [--jogador=x,z,y]
## Abre uma partida 4 x 4 (você + 3 bots contra 4 bots), deixa você imortal parado no quadrado e mede só o tempo de
## luta (sem a compra), por --dur segundos de jogo:
##  - quantos bots chegam a menos de 25 m de um inimigo (em cada rodada) e em quanto tempo;
##  - quantas vezes um bot ficou preso: andando (sem alvo, sem esperar, sem reanimar) e sem sair do lugar por mais de 3 s;
##  - quantos saíram da área jogável (mais de 0,5 m para fora do polígono da borda) ou caíram embaixo do chão;
##  - o custo do código do caminho por quadro (bots.gd csn_*: média e pico, em µs) e o dos bots inteiros (prof_us).
## --semnav: os bots ignoram a malha do mapa (o andar antigo, em linha reta), para comparar.
## --desarmados: ninguém pega arma (ninguém para para lutar): só o andar, todo mundo vai atrás do inimigo mais perto.
## --jogador=x,z,y: na luta você fica nesse lugar (o chão logo abaixo de y; ex.: no andar de cima de um prédio) e conta
##   quantos bots inimigos chegam a menos de 4 m de você (com a altura: tem que subir a escada).
extends SceneTree

const PERFIL = preload("res://scripts/mapa_perfil.gd")
const PERTO := 25.0
const PRESO_S := 3.0

var dur := 75.0
var semnav := false
var desarmados := false
var jog := Vector3.INF       # --jogador
var chegou_jog := {}         # rodada -> {bot inimigo -> tempo de luta até chegar a 4 m de você}
var t := 0.0                 # tempo de jogo desde que a cena abriu
var luta := 0.0              # tempo de luta medido
var pronto := false
var rodada := -1
var r_ini := 0.0             # tempo de luta em que a rodada atual começou
var meio := 100.0
var y0 := 20.0
var perto := {}              # rodada -> {bot -> tempo de luta até chegar perto}
var vivos_r := {}            # rodada -> bots que lutaram nela
var presos := 0
var presos_onde: Array = []
var fora := {}               # "rodada:bot" -> onde
var ult := {}                # bot -> [posição, tempo de luta]
var preso_ja := {}           # bot -> já contado neste episódio
var andou := {}              # bot -> metros andados
var subiu := {}              # bot -> chegou ao andar de cima (3 m acima do chão do mapa: subiu uma escada)
var ant := {}                # bot -> posição anterior
var prof_s := 0.0
var prof_n := 0
var abates0 := 0
var fim_r := []              # rodadas que acabaram: [rodada, quem venceu, tempo de luta da rodada]
var _est := ""
var viu := {}                # rodada -> {bot -> tempo de luta até ter um alvo (achou inimigo à vista)}
var mortes := 0              # bots que caíram mortos na luta
var _morto := {}             # bot -> já estava morto no quadro anterior
var custos: Array = []       # custo do caminho em cada quadro de luta (µs, pela diferença do csn_us)
var custos_nav: Array = []   # só as consultas à malha
var custos_sem_mv: Array = []  # o código do caminho sem o _move (os raios de sempre)
var _cus0 := -1
var _nav0 := 0
var _mv0 := 0
var _ped0 := 0
var caros: Array = []        # quadros caros: [µs, µs na malha, µs no _move, caminhos pedidos]

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dur="):
			dur = float(a.substr(6))
		elif a == "--semnav":
			semnav = true
		elif a == "--desarmados":
			desarmados = true
		elif a.begins_with("--jogador="):
			var q := a.substr(10).split(",")
			jog = Vector3(float(q[0]), float(q[2]) if q.size() > 2 else 30.0, float(q[1]))
	create_timer(dur * 2.0 + 240.0).timeout.connect(func():
		print("CS1BOTS tempo esgotado (estado %s)" % _est)
		_relata()
		quit(2))
	Game.init()
	Game.settings.show_fps = false
	Game.sel.tab = "sq"
	Game.sel.map = PERFIL.CS1
	Game.sel.team = "squad"
	Game.carry = {}
	change_scene_to_file("res://scenes/Match.tscn")

func _process(dt: float) -> bool:
	t += dt
	var sc = current_scene
	if sc == null or sc.get("contra") == null or sc.get("bots") == null or sc.get("player") == null:
		return false
	var c = sc.contra
	var B = sc.bots
	var pl = sc.player
	if not pronto:
		pronto = true
		pl.immortal = true
		pl.protegido = true
		var info: Dictionary = PERFIL.cs_info()
		meio = float(info.get("meio", 100.0))
		y0 = float(info.get("y0", 20.0))
		print("CS1BOTS partida aberta: cs1=%s bots=%d equipe=%d malha=%s" % [str(PERFIL.cs1()), B.list.size(), int(B.team_size),
			str(B.get("_csn")) if B.get("_csn") != null else "(código antigo)"])
	if semnav and B.get("_csn") != null and int(B.get("_csn")) != -1:
		B.set("_csn", -1)                  # comparar: sem a malha (o andar antigo)
	var st := String(c.state)
	if st != _est:
		_est = st
		print("CS1BOTS %.1fs estado %s rodada %d placar %s" % [t, st, int(c.round_n), str(c.score)])
		if st == "end" and rodada >= 0:
			fim_r.append([rodada, int(c.get("last_win")), luta - r_ini])
	if st != "fight":
		return false
	if int(c.round_n) != rodada:
		rodada = int(c.round_n)
		r_ini = luta
		perto[rodada] = {}
		chegou_jog[rodada] = {}
		viu[rodada] = {}
		vivos_r[rodada] = {}
		ult.clear()
		preso_ja.clear()
		ant.clear()
		if jog.is_finite():
			var q := PhysicsRayQueryParameters3D.create(jog + Vector3(0, 0.5, 0), jog - Vector3(0, 6.0, 0))
			q.exclude = [pl.get_rid()]
			var hit: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(q)
			var at: Vector3 = (hit.position as Vector3) + Vector3(0, 0.05, 0) if not hit.is_empty() else jog
			pl.global_position = at
			pl.velocity = Vector3.ZERO
			pl.tp_n += 1
			print("CS1BOTS você foi para (%.1f, %.2f, %.1f)" % [at.x, at.y, at.z])
	if desarmados:
		for b in B.list:
			b.w = ""
			b.arm_t = 1e9
			b.tgt = null
	luta += dt
	prof_s += float(B.prof_us)
	prof_n += 1
	if B.get("csn_us") != null:
		var cu := int(B.csn_us)
		var cn := int(B.csn_nav_us)
		var cpd := int(B.csn_pedidos)
		var cm := int(B.csn_mv_us)
		if _cus0 >= 0:
			custos.append(cu - _cus0)
			custos_nav.append(cn - _nav0)
			custos_sem_mv.append((cu - _cus0) - (cm - _mv0))
			if cu - _cus0 > 1000:
				caros.append([cu - _cus0, cn - _nav0, cm - _mv0, cpd - _ped0])
		_cus0 = cu
		_nav0 = cn
		_mv0 = cm
		_ped0 = cpd
	# inimigos de cada equipe (o jogador é da equipe 0)
	var pos := {0: [], 1: []}
	if not pl.dead:
		pos[0].append(pl.global_position)
	for b in B.list:
		if not b.dead:
			pos[0 if int(b.team) == 0 else 1].append((b.n as Node3D).global_position)
	for b in B.list:
		var i := int(b.i)
		if b.dead:
			if not _morto.get(i, true):
				mortes += 1
			_morto[i] = true
			continue
		_morto[i] = false
		if b.tgt != null and not (viu[rodada] as Dictionary).has(i):
			viu[rodada][i] = luta - r_ini
		var tm := 0 if int(b.team) == 0 else 1
		var me: Vector3 = (b.n as Node3D).global_position
		vivos_r[rodada][i] = true
		if ant.has(i):
			andou[i] = float(andou.get(i, 0.0)) + Vector2(me.x - ant[i].x, me.z - ant[i].z).length()
		if me.y > y0 + 3.0 and not subiu.has(i):
			subiu[i] = luta - r_ini
		ant[i] = me
		if jog.is_finite() and tm == 1 and not pl.dead and me.distance_to(pl.global_position) < 4.0 \
				and not (chegou_jog[rodada] as Dictionary).has(i):
			chegou_jog[rodada][i] = luta - r_ini
		if not (perto[rodada] as Dictionary).has(i):
			for q in pos[1 - tm]:
				if Vector2(q.x - me.x, q.z - me.z).length() < PERTO:
					perto[rodada][i] = luta - r_ini
					break
		if _fora(me):
			var k := "%d:%d" % [rodada, i]
			if not fora.has(k):
				fora[k] = "(%.1f, %.1f, %.1f)" % [me.x, me.y, me.z]
				print("CS1BOTS FORA bot %d em %s" % [i, fora[k]])
		# preso: querendo andar (sem alvo, sem esperar, sem reanimar, de pé) e sem sair do lugar
		var anda: bool = String(b.st) == "ground" and b.tgt == null and float(b.wait) <= 0.0 and float(b.rev_t) <= 0.0 and not B.frozen \
			and float(b.get("blind", 0.0)) <= 0.0
		if not anda or not ult.has(i):
			ult[i] = [me, luta]
			preso_ja.erase(i)
			continue
		var u: Array = ult[i]
		if Vector2(me.x - u[0].x, me.z - u[0].z).length() > 0.5:
			ult[i] = [me, luta]
			preso_ja.erase(i)
		elif luta - float(u[1]) > PRESO_S and not preso_ja.has(i):
			preso_ja[i] = true
			presos += 1
			var bt: Vector2 = b.t
			presos_onde.append("bot%d(%.0f,%.0f->%.0f,%.0f)" % [i, me.x, me.z, bt.x, bt.y])
	if luta >= dur:
		_relata()
		quit(0)
		return true
	return false

func _relata() -> void:
	var sc = current_scene
	var B = sc.bots if sc != null else null
	var n_br := 0
	var n_p := 0
	var tempos: Array = []
	var por_r: Array = []
	for r in perto:
		var nv: int = (vivos_r.get(r, {}) as Dictionary).size()
		var np: int = (perto[r] as Dictionary).size()
		n_br += nv
		n_p += np
		por_r.append("r%d:%d/%d" % [r, np, nv])
		for v in (perto[r] as Dictionary).values():
			tempos.append(float(v))
	tempos.sort()
	var med := 0.0
	for v in tempos:
		med += float(v)
	med = med / tempos.size() if not tempos.is_empty() else 0.0
	var anda_m := 0.0
	for v in andou.values():
		anda_m += float(v)
	anda_m = anda_m / maxf(1.0, float(andou.size()))
	print("CS1BOTS ================ resultado %s%s%s" % ["(SEM malha) " if semnav else "", "(desarmados) " if desarmados else "",
		"(você em %s)" % str(jog) if jog.is_finite() else ""])
	print("CS1BOTS luta medida %.1f s · rodadas %s · fim de rodada %s" % [luta, str(perto.keys()), str(fim_r)])
	print("CS1BOTS perto (<%d m de um inimigo): %d de %d bots-rodada (%s) · tempo até chegar: média %.1f s, 1º %.1f s" % [
		int(PERTO), n_p, n_br, " ".join(PackedStringArray(por_r)), med, tempos[0] if not tempos.is_empty() else -1.0])
	var n_v := 0
	var tv: Array = []
	for r in viu:
		n_v += (viu[r] as Dictionary).size()
		for v in (viu[r] as Dictionary).values():
			tv.append(float(v))
	var mv := 0.0
	for v in tv:
		mv += float(v)
	mv = mv / tv.size() if not tv.is_empty() else 0.0
	print("CS1BOTS acharam inimigo à vista (alvo): %d de %d bots-rodada · tempo até achar: média %.1f s · mortes na luta %d" % [n_v, n_br, mv, mortes])
	print("CS1BOTS presos (>%.0f s sem andar querendo andar): %d %s" % [PRESO_S, presos, " ".join(PackedStringArray(presos_onde.slice(0, 12)))])
	if jog.is_finite():
		var cj: Array = []
		for r in chegou_jog:
			for k in chegou_jog[r]:
				cj.append("r%d bot%d %.1fs" % [r, k, float(chegou_jog[r][k])])
		print("CS1BOTS inimigos que chegaram a < 4 m de você (subindo até lá): %d %s" % [cj.size(), " ".join(PackedStringArray(cj))])
	print("CS1BOTS fora da área: %d %s" % [fora.size(), str(fora.values())])
	print("CS1BOTS andou em média %.0f m por bot · subiram a um andar de cima: %d bots %s" % [anda_m, subiu.size(), str(subiu.keys())])
	if B != null:
		var cus = B.get("csn_us")
		var pico = B.get("csn_pico")
		var nq = B.get("csn_q")
		var ped = B.get("csn_pedidos")
		if cus != null and int(nq) > 0:
			print("CS1BOTS custo do caminho: média %.1f µs/quadro · pico %d µs · %d quadros · %d caminhos pedidos (%.2f por quadro)" % [
				float(cus) / float(nq), int(pico), int(nq), int(ped), float(ped) / float(nq)])
			print("CS1BOTS   só as consultas à malha: média %.1f µs/quadro · pico %d µs" % [float(B.csn_nav_us) / float(nq), int(B.csn_nav_pico)])
			var cs2 := custos.duplicate()
			cs2.sort()
			if not cs2.is_empty():
				var p50: int = cs2[cs2.size() / 2]
				var p99: int = cs2[mini(cs2.size() - 1, int(cs2.size() * 0.99))]
				var m1 := 0
				for v in cs2:
					m1 += 1 if int(v) > 1000 else 0
				print("CS1BOTS   por quadro (medido aqui): mediana %d µs · 99%% %d µs · máx %d µs · quadros > 1 ms: %d de %d" % [p50, p99, int(cs2[cs2.size() - 1]), m1, cs2.size()])
				caros.sort_custom(func(x, y): return int(x[0]) > int(y[0]))
				print("CS1BOTS   quadros mais caros [µs, µs malha, µs _move, caminhos]: %s" % str(caros.slice(0, 8)))
			var sm := custos_sem_mv.duplicate()
			sm.sort()
			if not sm.is_empty():
				var tot := 0
				for v in sm:
					tot += int(v)
				print("CS1BOTS   código do caminho SEM o _move (raios de sempre): média %.1f µs/quadro · 99%% %d µs · máx %d µs · _move: média %.1f µs/quadro" % [
					float(tot) / sm.size(), int(sm[mini(sm.size() - 1, int(sm.size() * 0.99))]), int(sm[sm.size() - 1]), float(B.csn_mv_us) / float(nq)])
		else:
			print("CS1BOTS custo do caminho: (sem o código novo)")
		print("CS1BOTS bots inteiros (prof_us): média %.0f µs/quadro" % (prof_s / maxf(1.0, float(prof_n))))

## fora da área jogável (mais de 0,5 m para fora do polígono da borda) ou embaixo do chão?
func _fora(me: Vector3) -> bool:
	return me.y < y0 - 5.0 or not PERFIL.cs_dentro(Vector2(me.x, me.z), 0.5)
