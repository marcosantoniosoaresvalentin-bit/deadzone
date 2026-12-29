## CONTRA SQUAD: equipe vermelha (a sua) contra a equipe amarela, 3 x 3 (Trio) ou 4 x 4 (Squad), completando
## com bots. Dois mapas (mapa_perfil.gd):
##  - o MAPA PRÓPRIO do modo (padrão, fechado, cheio de cobertura): as bases das equipes são fixas, longe uma da outra,
##    e as equipes trocam de lado a cada rodada; o gás é maior e fecha mais devagar (rodadas mais longas);
##  - as ARENAS DA ILHA: cada rodada acontece numa arena pequena em uma de 5 cidades da ilha, sorteada a cada rodada
##    (nunca a mesma duas vezes seguidas).
## Sem loot no chão: as armas vêm da loja (contra_shop.gd).
##  - Começo da rodada: cada equipe no seu quadrado (marcado com fogo no chão, vermelho e amarelo), parados;
##    dá para comprar na loja. Depois a luta começa e a loja ainda fica aberta por alguns segundos.
##  - O gás fecha a arena em etapas (zone.gd, arena()) e obriga as equipes a se encontrarem.
##  - A rodada acaba quando uma equipe inteira é eliminada: a vencedora ganha 1 ponto. Quem chegar a 5 vence.
##  - Quem morre acompanha a equipe (espectador) e volta na rodada seguinte; quem sobreviveu fica com o que tem.
extends Node3D

const DZItems = preload("res://scripts/items.gd")
const PERFIL = preload("res://scripts/mapa_perfil.gd")

const CITIES := [["Nova Esperança", Vector2(250, -420)], ["Vila Serena", Vector2(-150, 780)], ["Cerro Azul", Vector2(854, 737)],
	["Rio Claro", Vector2(-180, 240)], ["São Jorge", Vector2(-620, -620)]]
const WIN := 5                 # rodadas para vencer
const PREP := 15.0             # parados no quadrado comprando (s)
const PREP_FIRST := 20.0       # a primeira rodada dá mais tempo para comprar
const BUY_AFTER := 10.0        # depois que a luta começa, ainda dá para comprar por esse tempo
const END_T := 4.0             # pausa entre uma rodada e outra
const PAD := 3.6               # metade do lado do quadrado de cada equipe (m)
const PAD_D := 36.0            # distância do centro da arena até cada quadrado
const COLS := [Color(0.93, 0.2, 0.16), Color(1.0, 0.78, 0.15)]      # equipe vermelha (sua) e amarela
const NAMES := ["VERMELHA", "AMARELA"]
## gás da arena: raio inicial e cada etapa (raio, espera antes, tempo fechando, dano)
const GAS_R0 := 60.0
const GAS_RADII := [42.0, 26.0, 12.0, 0.0]
const GAS_WAIT := [28.0, 16.0, 12.0, 8.0]
const GAS_SHRINK := [14.0, 14.0, 12.0, 18.0]
const GAS_DPS := [5.0, 8.0, 12.0, 16.0, 22.0]
## dinheiro da partida (não é a moeda DZ): começo, por rodada e por abate
const CASH0 := 2000
const CASH_WIN := 1200
const CASH_LOSS := 1500
const CASH_KILL := 250
const BOT_ARMS := ["rifle", "rifle", "rifle", "smg", "smg", "shotgun", "sniper"]

var main
var player
var bots
var zone
var world
var S := 4                      # jogadores por equipe
var score := [0, 0]
var round_n := 0
var state := "prep"             # prep (comprando parados) · fight · end (rodada acabou) · over
var t := 0.0                    # tempo no estado atual
var prep_len := PREP_FIRST
var city := -1
var center := Vector2.ZERO
var pads := [Vector3.ZERO, Vector3.ZERO]
var dirs := [Vector2.ZERO, Vector2.ZERO]   # para onde cada quadrado olha (o centro da arena)
var cash := CASH0
var last_win := -1              # quem venceu a última rodada (-1 empate)
var _fx: Array = []             # quadrados de cada equipe
var _glow: Array = []           # chão colorido (some quando a luta começa)
var _fire: Array = []           # chamas (sobem quando a luta é liberada)
var _fire_m: Array = []         # material das chamas de cada quadrado
var _fire_t := -1.0             # tempo desde que as chamas subiram (-1 apagadas)
var hidden_score := 0           # linhas de visão bloqueadas entre os quadrados (teste)
var shop                        # contra_shop.gd
var net                         # contra_net.gd (partida online) ou null
var _send_t := 0.0
var _wait_pos := Vector3.INF    # (online, antes da 1ª rodada chegar) onde o jogador espera parado
const ESPERA_MAX := 30.0        # (online) s esperando todos da partida carregarem; depois a 1ª rodada começa com quem está
const ESPERA_MIN := 1.5         # (online) s conectado antes de começar: dá tempo de ouvir quem já roda a partida
## (online) s entre os estados das rodadas que quem roda manda sem mudança nenhuma (o relógio e quem perdeu a última).
## Cada mudança (rodada nova, luta, fim de rodada, fim) já sai na hora. Era a cada 0,25 s: com o limite de envio por
## conexão (mqtt.gd, ~8 por segundo) os 4 por segundo daqui (assinados: saem todos, na ordem) enchiam a fila de quem
## roda e as rodadas chegavam aos outros cada vez mais atrasadas ("Aguardando jogadores 1/2" com a partida andando)
const ENVIO_CS := 1.0
const SEM_REDE_MAX := ESPERA_MAX + 15.0   # (online) s sem rodada nenhuma e sem conexão: as rodadas começam aqui mesmo
const PRESO_MAX := ESPERA_MAX + 45.0      # (online) s conectado sem rodada nenhuma com quem roda vivo: assumo a partida
var _wait_t := 0.0              # (online) tempo nesta partida esperando a 1ª rodada
var _conn_t := 0.0              # (online) tempo conectado esperando a 1ª rodada
## (online) sem conexão desde o começo: as rodadas e os bots rodam aqui, sem mandar nada, até a rede voltar. Aí quem
## roda a partida aparece e eu passo a seguir ele (contra_net.gd _volta_rede); se ninguém roda, eu assumo de vez
var _sozinho := false
var _aviso_rede := false        # o aviso "sem conexão" já apareceu nesta partida
var _r_antes := 0               # (online) número da rodada antes de passar a seguir outro aparelho (seguir_outro)
var _chao_t := 0.0              # (online, esperando) próxima conferida do chão embaixo do jogador
var _wait_c := Vector3.INF      # (online, esperando) o ponto de entrada (meio da roda de quem espera)
var _fire_sh: Shader
var _glow_sh: Shader

func setup(m) -> void:
	main = m
	player = m.player
	bots = m.bots
	zone = m.zone
	world = m.world
	S = maxi(1, int(bots.team_size))
	bots.arena = true
	var kill0: Callable = bots.on_player_kill
	bots.on_player_kill = func(nm):
		cash += CASH_KILL
		if kill0.is_valid():
			kill0.call(nm)
	player.inv.bag = maxi(int(player.inv.bag), 1)   # mochila nível 1 (cabe o que comprar)
	_fire_sh = load("res://assets/fx/contra_fire.gdshader")
	_glow_sh = load("res://assets/fx/contra_glow.gdshader")
	shop = load("res://scripts/contra_shop.gd").new()
	add_child(shop)
	shop.setup(self)
	net = m.get("mnet")
	if net:
		net.contra = self
	if net == null:
		_start_round()
	else:
		# online: todo mundo espera, até quem roda as rodadas. Quem roda começa a 1ª quando todos da partida tiverem
		# carregado (ou depois de ESPERA_MAX); os outros esperam a 1ª chegar. Antes quem rodava começava assim que
		# carregava: quem carregou antes ficava parado esperando, e se ele demorava (celular mais lento) outro
		# assumia sem começar rodada nenhuma e a partida travava para todos
		state = "wait"
		bots.frozen = true
		zone.set_process(false)
		# cada um espera num lugar da roda em volta do ponto de entrada (antes todos ficavam um dentro do outro)
		_wait_c = player.global_position
		_wait_pos = _wait_c
		var ids: Array = net.get("all_ids") if net.get("all_ids") is Array else []
		var i := ids.find(String(net.me))
		if i >= 0 and ids.size() > 1:
			var a := TAU * float(i) / float(ids.size())
			_wait_pos += Vector3(cos(a), 0.0, sin(a)) * 1.6
		player.protegido = true              # esperando não leva dano (todos juntos no mesmo lugar)

# ---------------- online ----------------
## este aparelho decide as rodadas? (offline sempre; online quem roda os bots, ou eu sem conexão: _sozinho)
func auth() -> bool:
	return net == null or bool(net.is_host) or _sozinho

## lado absoluto <-> equipe deste aparelho (0 = a minha). Online, o lado 0 é o de quem criou a partida.
func _ab(tm: int) -> int:
	return 1 - tm if net != null and int(net.my_side) == 1 else tm

## jogadores de verdade de uma equipe (ids na ordem combinada); eles ficam com os primeiros lugares do quadrado
func _reals(tm: int) -> Array:
	if net == null:
		return [String(Game.profile.id)] if tm == 0 else []
	var out := []
	for id in net.all_ids:
		if int(net.side.get(String(id), 0)) == _ab(tm):
			out.append(String(id))
	if tm == 0 and out.is_empty():
		out.append(String(net.me))
	return out

func _my_i() -> int:
	return maxi(0, _reals(0).find(String(Game.profile.id)))

## quem roda manda o estado das rodadas (lados absolutos)
func _send_state() -> void:
	if net == null or not net.is_host:
		return
	var P := []
	var D := []
	for a in 2:
		var v: Vector3 = pads[_ab(a)]
		var dv: Vector2 = dirs[_ab(a)]
		P.append([snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)])
		D.append([snappedf(dv.x, 0.001), snappedf(dv.y, 0.001)])
	net.cs_send({"r": round_n, "c": city, "st": state, "t": snappedf(t, 0.01), "pl": prep_len, "s": [score[_ab(0)], score[_ab(1)]],
		"lw": _ab(last_win) if last_win >= 0 else -1, "p": P, "dr": D, "ce": [snappedf(center.x, 0.01), snappedf(center.y, 0.01)]})

## (os outros) chegou o estado das rodadas
func net_apply(d: Dictionary) -> void:
	if state == "over" or auth():
		return
	var r := int(d.get("r", 0))
	if round_n < 0 and r == _r_antes and _mesma_arena(d):
		round_n = r                       # o dono trocou e continuou a MESMA rodada: segue sem voltar ao quadrado
	if round_n >= 0 and r < round_n:
		return                            # rodada velha (chegou atrasada)
	if r != round_n:
		round_n = r
		city = int(d.get("c", 0))
		var ce: Array = d.ce
		center = Vector2(float(ce[0]), float(ce[1]))
		for a in 2:
			var P: Array = d.p[_ab(a)]
			var D: Array = d.dr[_ab(a)]
			pads[a] = Vector3(float(P[0]), float(P[1]), float(P[2]))
			dirs[a] = Vector2(float(D[0]), float(D[1]))
		prep_len = float(d.get("pl", PREP))
		var sh = main.get("shields")
		if sh and is_instance_valid(sh) and sh.has_method("limpar"):
			sh.limpar()                    # sala personalizada: os escudos da rodada passada somem aqui também
		_build_fx()
		_reset_player(_slot(0, _my_i()))
		_arena_gas()
		zone.set_process(false)
		_show_pads(true)
		state = "prep"
		t = 0.0
	var sc: Array = d.get("s", [0, 0])
	score = [int(sc[_ab(0)]), int(sc[_ab(1)])]
	var st := String(d.get("st", state))
	if _ordem_st(st) < _ordem_st(state):
		return                            # mesma rodada voltando atrás (luta → compra): mensagem velha, não vale
	if st != state:
		match st:
			"fight":
				_go_fight()
			"end":
				var lw := int(d.get("lw", -1))
				last_win = _ab(lw) if lw >= 0 else -1
				_end_local()
			"over":
				state = "over"
				main.call("cs_over", score[0] >= WIN)
				return
		state = st
	if absf(t - float(d.get("t", t))) > 0.4:
		t = float(d.get("t", t))

## a mensagem é da rodada que eu já tinha (mesma cidade e mesmos quadrados, sorteados a cada rodada)?
func _mesma_arena(d: Dictionary) -> bool:
	if int(d.get("c", -1)) != city:
		return false
	var pp: Variant = d.get("p")
	if not (pp is Array) or (pp as Array).size() < 2:
		return false
	for a in 2:
		var P: Variant = (pp as Array)[_ab(a)]
		if not (P is Array) or (P as Array).size() < 3:
			return false
		if Vector3(float(P[0]), float(P[1]), float(P[2])).distance_to(pads[a]) > 0.5:
			return false
	return true

## ordem das fases dentro de uma rodada (a mesma rodada só anda para a frente)
func _ordem_st(s: String) -> int:
	match s:
		"prep":
			return 1
		"fight":
			return 2
		"end":
			return 3
		"over":
			return 4
	return 0

# ---------------- rodadas ----------------
func _start_round() -> void:
	round_n += 1
	if PERFIL.cs1():
		_place_cs1()
	else:
		var prev := city
		var tries := 0
		while tries < 20:
			city = randi() % CITIES.size()
			if city != prev:
				break
			tries += 1
		_place_arena(CITIES[city][1])
	var sh = main.get("shields")
	if sh and is_instance_valid(sh) and sh.has_method("limpar"):
		sh.limpar()                        # sala personalizada: os escudos da rodada passada somem
	prep_len = PREP_FIRST if round_n == 1 else PREP
	# todo mundo de volta, cada equipe no seu quadrado (jogadores de verdade nos primeiros lugares)
	var k := [_reals(0).size(), _reals(1).size()]
	_reset_player(_slot(0, _my_i()))
	for b in bots.list:
		var tm := 0 if int(b.team) == 0 else 1
		var w: String = String(b.w)
		if b.dead or w == "":
			w = _bot_weapon()
		var pos := _slot(tm, k[tm])
		k[tm] += 1
		bots.cs_reset(b, pos, atan2(dirs[tm].x, dirs[tm].y), w)
	bots.frozen = true
	_arena_gas()
	zone.set_process(false)
	_show_pads(true)
	state = "prep"
	t = 0.0
	_send_state()

## um lugar dentro do quadrado da equipe (até 4 por quadrado, nos cantos)
func _slot(tm: int, i: int) -> Vector3:
	var d: Vector2 = dirs[tm]
	var r := Vector2(-d.y, d.x)
	var o: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 0)][i % 5] * (PAD * 0.45)
	var p: Vector3 = pads[tm]
	var q := Vector2(p.x, p.z) + r * o.x + d * o.y
	return Vector3(q.x, _chao(q.x, q.y, p.y + 3.0, p.y) + 0.05, q.y)

## chão no ponto (raio para baixo sem contar o próprio jogador). Sem chão achado (colisão ainda não pronta no celular)
## ou chão muito abaixo do quadrado, fica a altura do quadrado: nunca põe o jogador embaixo do terreno ou no ar
func _chao(x: float, z: float, de: float, ref: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, de, z), Vector3(x, -30.0, z))
	if is_instance_valid(player):
		q.exclude = [player.get_rid()]
	var r: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return ref
	var y: float = (r.position as Vector3).y
	return y if y > ref - 4.0 else ref

## (online) esperando a 1ª rodada chegar de quem roda a partida: parado no chão onde começou (antes ficava solto no
## morro do começo e, com a colisão ainda montando no celular, podia sair caindo). O chão é conferido de tempos em
## tempos sem contar o próprio jogador: ele nasce a 120 m no alto (main.gd) e o raio do mapa batia nele — quem
## esperava ficava 80 m no ar, "flutuando no céu"
func _hold_wait(dt: float) -> void:
	if not is_instance_valid(player) or player.dead or _wait_pos == Vector3.INF:
		return
	_chao_t -= dt
	if _chao_t <= 0.0:
		_chao_t = 0.5
		var g := _chao(_wait_pos.x, _wait_pos.z, 400.0, -1e9)
		if _wait_c != Vector3.INF and (_wait_pos.x != _wait_c.x or _wait_pos.z != _wait_c.z):
			var gc := _chao(_wait_c.x, _wait_c.z, 400.0, -1e9)
			if gc > -1e8 and (g < -1e8 or absf(g - gc) > 1.0):
				_wait_pos = Vector3(_wait_c.x, _wait_pos.y, _wait_c.z)   # do lado tem muro ou telhado: fica no meio
				g = gc
		if g > -1e8 and absf(_wait_pos.y - (g + 0.05)) > 0.3:
			_wait_pos.y = g + 0.05          # o chão de verdade (a colisão pode ficar pronta só depois)
	var gp: Vector3 = player.global_position
	if Vector2(gp.x - _wait_pos.x, gp.z - _wait_pos.z).length() > 2.0 or absf(gp.y - _wait_pos.y) > 6.0:
		player.tp_n += 1                    # o jogo mudou o jogador de lugar de propósito (a vigia dos outros sabe)
	player.global_position = _wait_pos
	player.velocity = Vector3.ZERO
	if player.has_method("ground_reset"):
		player.ground_reset()

## (online) esperando a 1ª rodada: quem roda a partida começa quando todos tiverem carregado (estado deles chegando),
## depois de ESPERA_MAX (quem não carregou entra no meio, como antes) ou na hora em que assumir de quem não veio.
## Conectado há pelo menos ESPERA_MIN: quem chega atrasado ouve antes se outro já roda a partida (e passa a seguir)
func _tick_wait(dt: float) -> void:
	_hold_wait(dt)
	_wait_t += dt
	var on := _conectado()
	if on:
		_conn_t += dt
	if not auth():
		_espera_outro(on)
		return
	if _conn_t >= ESPERA_MIN and (_todos_chegaram() or _wait_t >= ESPERA_MAX):
		_start_round()
	elif _wait_t >= SEM_REDE_MAX:
		_start_round()                       # sem conexão nenhuma: joga assim mesmo (ninguém chega)
	if state != "wait" and not on:
		_avisa_sem_rede()

## (online) a conexão da partida está de pé?
func _conectado() -> bool:
	if net == null:
		return false
	var m = net.get("mq")
	return m != null and is_instance_valid(m) and bool(m.get("connected"))

## (online, esperando a 1ª rodada, quem roda é outro) antes eu esperava a 1ª rodada dele para sempre: sem conexão (o
## servidor recusando a entrada) ficava em "Aguardando jogadores 1/2" a partida inteira. Agora:
##  - SEM_REDE_MAX sem rodada e sem conexão: as rodadas começam aqui, com bots, sem mandar nada (_sozinho). A rede
##    voltando, sigo quem roda a partida (as rodadas dele valem) ou, se ninguém roda, assumo de vez (contra_net.gd);
##  - conectado, com quem roda vivo e mandando os bots mas nenhuma rodada em PRESO_MAX: o primeiro da partida que
##    está aqui assume (quem roda ficou preso; quem sai ou some já é trocado em 4 s pelo _elect)
func _espera_outro(on: bool) -> void:
	if net == null or round_n != 0:
		return
	if not on:
		if _wait_t >= SEM_REDE_MAX and net.has_method("joga_sozinho") and bool(net.joga_sozinho()):
			_sozinho = true
			_start_round()
			_avisa_sem_rede()
	elif _wait_t >= PRESO_MAX and net.has_method("assumir_espera"):
		net.assumir_espera()                 # virei quem roda: o próximo quadro começa a 1ª rodada

## (contra_net.gd) a rede voltou e outro aparelho roda a partida: as rodadas daqui param e sigo as dele (a próxima
## mensagem dele vale inteira: cidade, quadrados, rodada e placar)
func sai_sozinho() -> void:
	if not _sozinho:
		return
	_sozinho = false
	seguir_outro()

## (contra_net.gd) virei quem roda a partida (sem ninguém rodando, eu assumi de vez): as rodadas continuam daqui, agora
## para todos. Se eu tinha largado as minhas para seguir outro e nenhuma dele chegou, a contagem volta a ser a minha
func vira_quem_roda() -> void:
	_sozinho = false
	if round_n < 0:
		round_n = _r_antes

## aviso no meio da tela (uma vez por partida): a 1ª rodada começou sem conexão, com bots
func _avisa_sem_rede() -> void:
	if _aviso_rede:
		return
	_aviso_rede = true
	print("CONTRA sem conexão: rodadas aqui (r%d, sozinho=%s)" % [round_n, str(_sozinho)])
	load("res://scripts/nuvem.gd").aviso(self, "Sem conexão com o servidor")

## (online) todos da partida já carregaram? (quem saiu de vez não conta)
func _todos_chegaram() -> bool:
	if net == null:
		return true
	var gone: Dictionary = net.get("_gone") if net.get("_gone") is Dictionary else {}
	for id in net.all_ids:
		if not gone.has(String(id)) and not net._present(String(id)):
			return false
	return true

## (online, esperando a 1ª rodada) para a tela: quantos da partida já carregaram
func espera_info() -> Dictionary:
	var n := 1
	var total := 1
	if net != null:
		total = maxi(1, (net.all_ids as Array).size())
		n = 0
		for id in net.all_ids:
			if net._present(String(id)):
				n += 1
	return {"n": clampi(n, 1, total), "total": total, "s": _wait_t}

## (online) eu rodava as rodadas e outro aparelho já rodava antes (ele assumiu enquanto eu carregava): passo a seguir
## as rodadas dele. A próxima mensagem dele vale inteira (cidade, quadrados, rodada), mesmo com o número da rodada
## igual ao da que eu tinha começado aqui
func seguir_outro() -> void:
	if state == "over" or state == "wait":
		return                               # esperando: a 1ª rodada dele já vale inteira quando chegar
	if round_n >= 0:
		_r_antes = round_n
	round_n = -1

## arma de quem não tem (bot que morreu ou começou agora): "compra" uma ao acaso
func _bot_weapon() -> String:
	var L: Array = DZItems.weapons_of(BOT_ARMS[randi() % BOT_ARMS.size()])
	return L[randi() % L.size()]

## volta o jogador à vida no quadrado (quem morreu perde o que tinha; sempre tem ao menos uma pistola)
func _reset_player(pos: Vector3) -> void:
	var P = player
	var inv = P.inv
	P.protegido = false                  # a rodada chegou: acabou a proteção da espera
	if P.dead:
		inv.slots = [null, null, null]
		inv.hand = -1
		inv.helmet = ""
		inv.helmet_hp = 0.0
		inv.vest = ""
		inv.vest_hp = 0.0
		inv.items = {}
		inv.ammo = {}
		inv.order = []
	P.dead = false
	P.downed = false
	P.vanished = false
	P.down_hp = 100.0
	P.knocks = 0
	P.killer = ""
	P.downer = ""
	if net and net.has_method("abate_limpa"):
		net.abate_limpa()             # rodada nova: ninguém fica com abate de quem me acertou na rodada passada
	P.reviving = null
	P.revive_p = 0.0
	P.cancel_use()
	P.col.disabled = false
	P.model.visible = true
	if P.has_method("ground_reset"):
		P.ground_reset()
	P.revive(pos)
	var d: Vector2 = dirs[0]
	P.yaw = atan2(-d.x, -d.y)
	P.model.rotation.y = atan2(d.x, d.y)
	if inv.slots[2] == null:
		inv.slots[2] = {"id": "pistol_full_west", "mag": 15, "att": {}}
		inv.add("ammo:a9", 30)
	var gun = main.gun
	if gun:
		gun.trigger = false
		gun.ads = false
		if inv.hand < 0 or inv.slots[inv.hand] == null:
			var best := 2
			for i in 2:
				if inv.slots[i] != null:
					best = i
					break
			gun.equip(best)
		gun.refresh()
	main.call("cs_back")

## arena da rodada: dois quadrados em chão aberto, de lados opostos, onde uma equipe NÃO vê a outra
## (prédios/morro no meio: testa a linha de visão entre os quadrados); o gás em volta dos dois
func _place_arena(c0: Vector2) -> void:
	var cands: Array = []
	var a0 := randf() * TAU
	for r in [24.0, 32.0, 40.0, 48.0]:
		for k in 20:
			var a: float = a0 + TAU * float(k) / 20.0 + float(r) * 0.07
			var p: Vector2 = c0 + Vector2(cos(a), sin(a)) * float(r)
			if _open(p):
				cands.append(p)
	cands.shuffle()
	var best := []
	var bs := -1
	for i in cands.size():
		for j in range(i + 1, cands.size()):
			var p1: Vector2 = cands[i]
			var p2: Vector2 = cands[j]
			var L := p1.distance_to(p2)
			if L < 55.0 or L > 98.0:
				continue
			var sc := _hidden(p1, p2)
			if sc > bs:
				bs = sc
				best = [p1, p2]
			if bs >= 10:
				break
		if bs >= 10:
			break
	if best.is_empty():
		best = [c0 + Vector2(PAD_D, 0), c0 - Vector2(PAD_D, 0)]
	hidden_score = bs
	center = ((best[0] as Vector2) + (best[1] as Vector2)) * 0.5
	for i in 2:
		var p: Vector2 = best[i]
		pads[i] = Vector3(p.x, world.ground(p.x, p.y), p.y)
		dirs[i] = (center - p).normalized()
	_build_fx()

## MAPA PRÓPRIO: as bases são fixas (pares do mapa, map_cs1/info.json). A cada rodada as equipes trocam de lado e a
## cada duas rodadas o par muda (se o mapa tiver mais de um). "city" guarda o par e o lado (par * 2 + troca): igual em
## todos os aparelhos (os outros recebem os quadrados prontos de quem roda a partida)
func _place_cs1() -> void:
	var B: Array = PERFIL.cs_bases()
	var n := maxi(1, B.size())
	var k := maxi(0, round_n - 1)
	var par := (k / 2) % n
	var troca := k % 2
	city = par * 2 + troca
	var pr: Array = B[par] if par < B.size() else [[0.0, -80.0], [0.0, 80.0]]
	var meio := Vector2.ZERO
	var y0 := float(PERFIL.cs_info().get("y0", 20.0))
	for i in 2:
		var q: Array = pr[(i + troca) % 2]
		var p := Vector2(float(q[0]), float(q[1]))
		# chão do quadrado sem contar o jogador: na 1ª rodada ele ainda está no alto, em cima do quadrado (onde todos
		# esperam), e o raio do mapa batia nele (o quadrado ia para o céu)
		pads[i] = Vector3(p.x, _chao(p.x, p.y, 400.0, y0), p.y)
		meio += p * 0.5
	center = meio
	for i in 2:
		dirs[i] = (center - Vector2(pads[i].x, pads[i].z)).normalized()
	hidden_score = 10
	_build_fx()

## gás da rodada: o do mapa próprio (maior e mais lento) ou o das arenas da ilha
func _arena_gas() -> void:
	if PERFIL.cs1():
		var g := PERFIL.cs_gas()
		zone.arena(center, float(g.r0), (g.radii as Array).duplicate(), (g.wait as Array).duplicate(),
			(g.shrink as Array).duplicate(), (g.dps as Array).duplicate())
	else:
		zone.arena(center, GAS_R0, GAS_RADII.duplicate(), GAS_WAIT.duplicate(), GAS_SHRINK.duplicate(), GAS_DPS.duplicate())

## quantas linhas de visão entre os dois quadrados estão bloqueadas (de 10): cantos e meio, na altura dos olhos
func _hidden(p1: Vector2, p2: Vector2) -> int:
	var ss: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var d := (p2 - p1).normalized()
	var r := Vector2(-d.y, d.x) * PAD
	var y1: float = world.ground(p1.x, p1.y)
	var y2: float = world.ground(p2.x, p2.y)
	var n := 0
	var tests := []
	for a in [-1.0, 0.0, 1.0]:
		for b in [-1.0, 0.0, 1.0]:
			tests.append([a, b, 1.7])
	tests.push_front([0.0, 0.0, 2.6])
	for k in tests.size():
		var e: Array = tests[k]
		var q1: Vector2 = p1 + r * float(e[0])
		var q2: Vector2 = p2 + r * float(e[1])
		var h := float(e[2])
		var rq := PhysicsRayQueryParameters3D.create(Vector3(q1.x, y1 + h, q1.y), Vector3(q2.x, y2 + h, q2.y))
		rq.exclude = [player.get_rid()]
		if not ss.intersect_ray(rq).is_empty():
			n += 1
		elif k == 0:
			return 0          # o do meio, mais alto, já enxerga: nem testa o resto
	return n

## o chão aberto mais perto (sem parede, sem telhado, fora d'água) — busca em espiral até 26 m
func _open_near(p: Vector2) -> Vector2:
	if _open(p):
		return p
	for r in [4.0, 8.0, 12.0, 16.0, 20.0, 26.0]:
		for k in 12:
			var a := TAU * float(k) / 12.0
			var q: Vector2 = p + Vector2(cos(a), sin(a)) * float(r)
			if _open(q):
				return q
	return Vector2.INF

func _open(p: Vector2) -> bool:
	const DZSteps = preload("res://scripts/steps.gd")
	if (DZSteps.code_at(p.x, p.y) & 15) == PERFIL.codigo_mar():
		return false                      # água funda (ilha) ou o lado de fora do muro (mapa próprio)
	var y: float = world.ground(p.x, p.y)
	for d in [Vector2(PAD, 0), Vector2(-PAD, 0), Vector2(0, PAD), Vector2(0, -PAD)]:
		var dv: Vector2 = d
		if absf(world.ground(p.x + dv.x, p.y + dv.y) - y) > 0.8:
			return false                  # degrau/telhado/muro no quadrado
	var sh := BoxShape3D.new()
	sh.size = Vector3(PAD * 2.0 + 1.0, 2.2, PAD * 2.0 + 1.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), Vector3(p.x, y + 1.45, p.y))
	q.exclude = [player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# ---------------- quadrados de fogo ----------------
func _build_fx() -> void:
	for f in _fx:
		(f as Node).queue_free()
	_fx.clear()
	_glow.clear()
	_fire.clear()
	_fire_m.clear()
	for i in 2:
		var n := Node3D.new()
		add_child(n)
		n.global_position = pads[i]
		var d: Vector2 = dirs[i]
		n.rotation.y = atan2(d.x, d.y)
		var fm := ShaderMaterial.new()
		fm.shader = _fire_sh
		fm.set_shader_parameter("cor", COLS[i])
		fm.set_shader_parameter("alto", 0.0)
		_fire_m.append(fm)
		var gm := ShaderMaterial.new()
		gm.shader = _glow_sh
		gm.set_shader_parameter("cor", COLS[i])
		var L := PAD * 2.0
		for s in 4:
			var a := float(s) * PI * 0.5
			var side := Vector3(sin(a), 0, cos(a)) * PAD
			# chamas: uma faixa vertical em cada lado
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(L, 2.2)
			mi.mesh = qm
			mi.material_override = fm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
			mi.position = side + Vector3(0, 1.08, 0)
			mi.rotation.y = a
			mi.visible = false
			_fire.append(mi)
			# brilho no chão ao longo da borda
			var gi := MeshInstance3D.new()
			var gq := QuadMesh.new()
			gq.size = Vector2(L + 0.5, 0.7)
			gi.mesh = gq
			gi.material_override = gm
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(gi)
			gi.position = side * 0.98 + Vector3(0, 0.06, 0)
			gi.rotation = Vector3(-PI * 0.5, a, 0)
			_glow.append(gi)
		_fx.append(n)

# ---------------- a cada quadro ----------------
var _over_t := 0.0
func _process(dt: float) -> void:
	if state == "over":
		# fim: quem roda continua mandando o placar final por um tempo (a mensagem pode se perder no caminho, e quem
		# não recebe ficava jogando sozinho sem a tela de vitória/derrota)
		if net != null and auth() and _over_t < 20.0:
			_over_t += dt
			_send_t -= dt
			if _send_t <= 0.0:
				_send_t = ENVIO_CS
				_send_state()
		return
	if state == "wait":
		_tick_wait(dt)
		return
	t += dt
	_fire_tick(dt)
	if state == "prep":
		_hold_in_pad()
	if state == "fight" and t > BUY_AFTER and shop and shop.is_open():
		shop.close()
	if not auth():
		# online: as mudanças de rodada chegam de quem roda (net_apply). Rodada final acabou e o fim não chegou
		# (mensagem perdida ou quem roda saiu): o fim acontece aqui mesmo, com o placar que já chegou
		if state == "end" and (score[0] >= WIN or score[1] >= WIN) and t >= END_T + 2.5:
			state = "over"
			main.call("cs_over", score[0] >= WIN)
		return                            # online: as mudanças de rodada chegam de quem roda (net_apply)
	bots.frozen = state != "fight"
	_send_t -= dt
	if _send_t <= 0.0:
		_send_t = ENVIO_CS
		_send_state()
	match state:
		"prep":
			if t >= prep_len:
				_go_fight()
				_send_state()
		"fight":
			var a := alive(0)
			var b := alive(1)
			if t > 1.0 and (a == 0 or b == 0):
				_round_over(-1 if a == b else (0 if b == 0 else 1))
				_send_state()
		"end":
			if t >= END_T:
				if score[0] >= WIN or score[1] >= WIN:
					state = "over"
					_send_state()
					main.call("cs_over", score[0] >= WIN)
				else:
					_start_round()

## a luta foi liberada: o chão colorido some e o fogo sobe
func _go_fight() -> void:
	state = "fight"
	t = 0.0
	bots.frozen = false
	zone.set_process(true)
	_show_pads(false)
	_fire_t = 0.0

## preparação: o fogo da equipe queima em volta do quadrado e o chão colorido marca a borda;
## na luta o chão some (o fogo sobe e depois apaga: _fire_tick)
const FIRE_PREP := 0.6          # altura do fogo na preparação (1 = a chama alta da largada)
func _show_pads(prep: bool) -> void:
	for f in _fx:
		(f as Node3D).visible = true
	for g in _glow:
		(g as Node3D).visible = prep
	if prep:
		_fire_t = -1.0
		for m in _fire:
			(m as Node3D).visible = true
		for fm in _fire_m:
			(fm as ShaderMaterial).set_shader_parameter("alto", FIRE_PREP)

## chamas: na largada sobem rápido, queimam um pouco e baixam até sumir
const FIRE_UP := 0.35
const FIRE_HOLD := 2.6
const FIRE_DOWN := 1.2
func _fire_tick(dt: float) -> void:
	if _fire_t < 0.0:
		return
	_fire_t += dt
	var k := 1.0
	if _fire_t < FIRE_UP:
		k = lerpf(FIRE_PREP, 1.0, ease(_fire_t / FIRE_UP, 0.4))
	elif _fire_t > FIRE_UP + FIRE_HOLD:
		k = 1.0 - (_fire_t - FIRE_UP - FIRE_HOLD) / FIRE_DOWN
	k = clampf(k, 0.0, 1.0)
	for m in _fire:
		(m as Node3D).visible = k > 0.0
	for fm in _fire_m:
		(fm as ShaderMaterial).set_shader_parameter("alto", k)
	if _fire_t > FIRE_UP + FIRE_HOLD + FIRE_DOWN:
		_fire_t = -1.0

## hora da compra: o jogador não sai do quadrado
func _hold_in_pad() -> void:
	if player.dead:
		return
	var p: Vector3 = player.global_position
	var c: Vector3 = pads[0]
	var d: Vector2 = dirs[0]
	var r := Vector2(-d.y, d.x)
	var rel := Vector2(p.x - c.x, p.z - c.z)
	var lx := clampf(rel.dot(r), -PAD + 0.4, PAD - 0.4)
	var ly := clampf(rel.dot(d), -PAD + 0.4, PAD - 0.4)
	var q := r * lx + d * ly
	if absf(q.x - rel.x) > 0.001 or absf(q.y - rel.y) > 0.001:
		if (q - rel).length() > 2.0:
			# estava longe do quadrado: posto nele pelo jogo, no chão (a vigia dos outros sabe: tp_n)
			player.tp_n += 1
			var nx: float = c.x + q.x
			var nz: float = c.z + q.y
			player.ground_reset()
			player.global_position = Vector3(nx, _chao(nx, nz, maxf(p.y, c.y) + 20.0, c.y) + 0.05, nz)
			player.velocity = Vector3.ZERO
			return
		player.global_position = Vector3(c.x + q.x, p.y, c.z + q.y)
		player.velocity.x = 0.0
		player.velocity.z = 0.0

func _round_over(w: int) -> void:
	last_win = w
	if w >= 0:
		score[w] += 1
	_end_local()

## fim da rodada neste aparelho: dinheiro, gás para, todos param
func _end_local() -> void:
	cash += CASH_WIN if last_win == 0 else CASH_LOSS
	state = "end"
	t = 0.0
	zone.set_process(false)
	bots.frozen = true
	if shop and shop.is_open():
		shop.close()

## jogadores de verdade (online) de uma equipe, sem contar eu: [{"st"}] — 0 de pé, 1 caído, 2 fora
func _remote_st(tm: int) -> Array:
	var out := []
	if net == null:
		return out
	var me := String(Game.profile.id)
	for id in _reals(tm):
		if id == me:
			continue
		var e: Dictionary = net.peers.get(id, net.foes.get(id, {}))
		var st := 0
		if e.is_empty():
			st = 0 if float(main.match_t) < 25.0 else 2      # ainda carregando: conta como de pé no começo
		elif bool(e.dead) or net._gone.has(id):
			st = 2                     # (antes: 3,5 s sem notícia já tirava da rodada; a internet travando um pouco
			                           # acabava a rodada e todos voltavam ao quadrado no meio da luta. Quem saiu de
			                           # vez: "bye" ou 15 s sem nada, match_net.gd)
		elif bool(e.downed):
			st = 1
		out.append(st)
	return out

## quantos ainda estão na rodada (vivos ou caídos) em cada equipe
func alive(tm: int) -> int:
	var n := 0
	for b in bots.list:
		if not b.dead and (0 if int(b.team) == 0 else 1) == tm:
			n += 1
	if tm == 0 and not player.dead:
		n += 1
	for st in _remote_st(tm):
		if int(st) < 2:
			n += 1
	return n

## estado de cada um da equipe para o placar: [{"me", "st"}] — st: 0 de pé, 1 caído, 2 fora
func roster(tm: int) -> Array:
	var out := []
	if tm == 0:
		out.append({"me": true, "st": 2 if player.dead else (1 if player.downed else 0)})
	for st in _remote_st(tm):
		out.append({"me": false, "st": int(st)})
	for b in bots.list:
		if (0 if int(b.team) == 0 else 1) != tm:
			continue
		out.append({"me": false, "st": 2 if b.dead else (1 if String(b.st) == "down" else 0)})
	return out

## dá para comprar agora? (no quadrado antes de começar, ou nos primeiros segundos da luta)
func can_buy() -> bool:
	if player.dead or player.downed:
		return false
	return state == "prep" or (state == "fight" and t <= BUY_AFTER)

## segundos que ainda dá para comprar
func buy_left() -> float:
	if state == "prep":
		return prep_len - t + BUY_AFTER
	if state == "fight":
		return maxf(0.0, BUY_AFTER - t)
	return 0.0

## tempo que aparece no placar: compra (contagem para começar) ou o gás
func clock() -> float:
	if state == "prep":
		return maxf(0.0, prep_len - t)
	if state == "fight":
		return zone.left
	return 0.0

func city_name() -> String:
	if PERFIL.cs1():
		return PERFIL.CS1
	return String(CITIES[city][0]) if city >= 0 and city < CITIES.size() else ""
