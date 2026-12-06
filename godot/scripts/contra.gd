## CONTRA SQUAD: equipe vermelha (a sua) contra a equipe amarela, 3 x 3 (Trio) ou 4 x 4 (Squad), completando
## com bots. Usa o mapa da ilha, mas cada rodada acontece numa arena pequena em uma de 5 cidades, sorteada
## a cada rodada (nunca a mesma duas vezes seguidas). Sem loot no chão: as armas vêm da loja (contra_shop.gd).
##  - Começo da rodada: cada equipe no seu quadrado (marcado com fogo no chão, vermelho e amarelo), parados;
##    dá para comprar na loja. Depois a luta começa e a loja ainda fica aberta por alguns segundos.
##  - O gás fecha a arena em etapas (zone.gd, arena()) e obriga as equipes a se encontrarem.
##  - A rodada acaba quando uma equipe inteira é eliminada: a vencedora ganha 1 ponto. Quem chegar a 5 vence.
##  - Quem morre acompanha a equipe (espectador) e volta na rodada seguinte; quem sobreviveu fica com o que tem.
extends Node3D

const DZItems = preload("res://scripts/items.gd")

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
	_start_round()

# ---------------- rodadas ----------------
func _start_round() -> void:
	round_n += 1
	var prev := city
	var tries := 0
	while tries < 20:
		city = randi() % CITIES.size()
		if city != prev:
			break
		tries += 1
	_place_arena(CITIES[city][1])
	prep_len = PREP_FIRST if round_n == 1 else PREP
	# todo mundo de volta, cada equipe no seu quadrado
	var k := [0, 0]
	_reset_player(_slot(0, 0))
	k[0] = 1
	for b in bots.list:
		var tm := 0 if int(b.team) == 0 else 1
		var w: String = String(b.w)
		if b.dead or w == "":
			w = _bot_weapon()
		var pos := _slot(tm, k[tm])
		k[tm] += 1
		bots.cs_reset(b, pos, atan2(dirs[tm].x, dirs[tm].y), w)
	bots.frozen = true
	zone.arena(center, GAS_R0, GAS_RADII.duplicate(), GAS_WAIT.duplicate(), GAS_SHRINK.duplicate(), GAS_DPS.duplicate())
	zone.set_process(false)
	_show_pads(true)
	state = "prep"
	t = 0.0

## um lugar dentro do quadrado da equipe (até 4 por quadrado, nos cantos)
func _slot(tm: int, i: int) -> Vector3:
	var d: Vector2 = dirs[tm]
	var r := Vector2(-d.y, d.x)
	var o: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 0)][i % 5] * (PAD * 0.45)
	var p: Vector3 = pads[tm]
	var q := Vector2(p.x, p.z) + r * o.x + d * o.y
	return Vector3(q.x, world.ground(q.x, q.y, p.y + 3.0) + 0.05, q.y)

## arma de quem não tem (bot que morreu ou começou agora): "compra" uma ao acaso
func _bot_weapon() -> String:
	var L: Array = DZItems.weapons_of(BOT_ARMS[randi() % BOT_ARMS.size()])
	return L[randi() % L.size()]

## volta o jogador à vida no quadrado (quem morreu perde o que tinha; sempre tem ao menos uma pistola)
func _reset_player(pos: Vector3) -> void:
	var P = player
	var inv = P.inv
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
	P.reviving = null
	P.revive_p = 0.0
	P.cancel_use()
	P.col.disabled = false
	P.model.visible = true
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
	if (DZSteps.code_at(p.x, p.y) & 15) == 12:
		return false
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
func _process(dt: float) -> void:
	if state == "over":
		return
	t += dt
	_fire_tick(dt)
	match state:
		"prep":
			_hold_in_pad()
			if t >= prep_len:
				state = "fight"
				t = 0.0
				bots.frozen = false
				zone.set_process(true)
				_show_pads(false)
				_fire_t = 0.0                 # liberou: o fogo sobe
		"fight":
			if t > BUY_AFTER and shop and shop.is_open():
				shop.close()
			var a := alive(0)
			var b := alive(1)
			if a == 0 or b == 0:
				_round_over(-1 if a == b else (0 if b == 0 else 1))
		"end":
			if t >= END_T:
				if score[0] >= WIN or score[1] >= WIN:
					state = "over"
					main.call("cs_over", score[0] >= WIN)
				else:
					_start_round()

## preparação: só o chão colorido marca o quadrado (sem fogo); na luta o chão some
func _show_pads(prep: bool) -> void:
	for f in _fx:
		(f as Node3D).visible = true
	for g in _glow:
		(g as Node3D).visible = prep
	if prep:
		_fire_t = -1.0
		for m in _fire:
			(m as Node3D).visible = false

## chamas: sobem rápido na hora que libera, queimam um pouco e baixam até sumir
const FIRE_UP := 0.35
const FIRE_HOLD := 2.6
const FIRE_DOWN := 1.2
func _fire_tick(dt: float) -> void:
	if _fire_t < 0.0:
		return
	_fire_t += dt
	var k := 1.0
	if _fire_t < FIRE_UP:
		k = ease(_fire_t / FIRE_UP, 0.4)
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
		player.global_position = Vector3(c.x + q.x, p.y, c.z + q.y)
		player.velocity.x = 0.0
		player.velocity.z = 0.0

func _round_over(w: int) -> void:
	last_win = w
	if w >= 0:
		score[w] += 1
	cash += CASH_WIN if w == 0 else CASH_LOSS
	state = "end"
	t = 0.0
	zone.set_process(false)
	bots.frozen = true
	if shop and shop.is_open():
		shop.close()

## quantos ainda estão na rodada (vivos ou caídos) em cada equipe
func alive(tm: int) -> int:
	var n := 0
	for b in bots.list:
		if not b.dead and (0 if int(b.team) == 0 else 1) == tm:
			n += 1
	if tm == 0 and not player.dead:
		n += 1
	return n

## estado de cada um da equipe para o placar: [{"me", "st"}] — st: 0 de pé, 1 caído, 2 fora
func roster(tm: int) -> Array:
	var out := []
	if tm == 0:
		out.append({"me": true, "st": 2 if player.dead else (1 if player.downed else 0)})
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
	return String(CITIES[city][0]) if city >= 0 else ""
