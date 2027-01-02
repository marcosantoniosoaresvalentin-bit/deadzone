## Central de Suprimentos (pedidos feitos pelo pager): AIRDROP e VEÍCULO pagos com as Moedas DZ da partida.
##  - Quem pede reserva as moedas (saem do saldo) e manda o pedido. Quem roda a partida (o dono, ou o próprio
##    aparelho fora do online) confere recarga, limite e lugar livre e responde: aceito = as moedas reservadas
##    ficam gastas; recusado ou sem resposta = as moedas voltam. Cada pedido tem um número: resposta repetida
##    não cobra duas vezes e o mesmo pedido não é entregue duas vezes.
##  - AIRDROP: o mesmo C-130 do começo da partida passa baixo por cima de onde o jogador estava e solta a caixa de
##    suprimentos (airdrop_caixa.gd), que desce num paraquedas redondo de carga (drop_chute.gd). Tudo segue o relógio
##    do pedido (todos os aparelhos veem o avião e a caixa no mesmo lugar). Ao tocar o chão (poeira e o baque) o
##    paraquedas murcha e deita do lado, a caixa vira a caixa de loot do drop (itens na lista do chão, para todos; as
##    tampas abrem quando alguém pega o primeiro item) e solta fumaça vermelha até ser esvaziada.
##  - VEÍCULO: o buggy da partida aparece num lugar livre perto do jogador (chão plano, céu aberto, sem parede).
##  - MOTOCICLETA: a moto aparece do mesmo jeito (conta no mesmo limite de veículos pedidos).
extends Node3D

const DZDrop = preload("res://scripts/drop.gd")
const DZDropChute = preload("res://scripts/drop_chute.gd")   # paraquedas redondo de carga do airdrop
const ADC = preload("res://scripts/airdrop_caixa.gd")          # a caixa do airdrop (a mesma que fica no chão)
const DZItems = preload("res://scripts/items.gd")
const NADE = preload("res://scripts/nade.gd")                    # material da fumaça (rolos da granada de fumaça)
const DIST = preload("res://scripts/distancias.gd")

const PRICE := {"air": 2000, "car": 1200, "moto": 900}   # preços (Moedas DZ da partida)
const COOLDOWN := 90.0          # segundos entre um pedido aceito e o próximo (por jogador)
const MAX_CARS := 6             # veículos pedidos por partida (todos juntos)
const MAX_AIR := 2              # airdrops no ar ao mesmo tempo
const WAIT := 8.0               # pedido sem resposta: as moedas voltam (s)
const APPROACH := 1500.0        # o avião vem de 1,5 km de distância
const HEIGHT := 230.0           # altura do voo do airdrop acima de onde cai
const LEAD := 60.0              # a caixa ainda anda para a frente depois de solta (m)
const FREE_FALL := 1.3          # segundos em queda livre antes do paraquedas abrir
const SINK := 7.0               # velocidade de descida com o paraquedas (m/s)
const OPEN_TAU := 0.45          # s: o paraquedas abrindo freia a caixa da queda livre até SINK (o tranco da abertura)
## SALVAR parceiro eliminado: até 2 vezes por parceiro na partida (a 1ª custa 2.000, a 2ª 5.000), com um tempo
## de espera entre a 1ª e a 2ª; ele volta caindo do céu (altura do avião) em cima de quem salvou
const REV_PRICE := [2000, 5000]
const REV_MAX := 2
const REV_WAIT := 120.0         # segundos depois do 1º salvamento até poder salvar o mesmo parceiro de novo
const REV_ALT := 700.0          # altura do avião da partida (drop.gd ALT)

var main
var player
var net                         # match_net.gd (null = fora do online)
var on_result: Callable         # pager: (ok: bool, motivo: String)
var busy := ""                  # pedido esperando resposta ("air" / "car")
var rid := 0                    # número do pedido em espera
var held := 0                   # moedas reservadas
var sent_ms := 0
var cd_until := 0.0             # minha recarga (relógio do sistema)
var drops := []                 # airdrops em andamento
var _late := {}                 # pedidos que passaram do tempo: rid -> preço (se o aceite chegar depois, cobra)
var _seen := {}                 # entregas já feitas (id)
var _served := {}               # (dono) respostas já dadas: "id" -> resposta
var _host_cd := {}              # (dono) recarga de cada jogador
var _cars := 0
var revs := {}                  # salvamentos da partida: id do parceiro -> {"n": vezes, "t": hora do último}
var on_revive: Callable         # main.gd: (id do parceiro, posição no céu) — entrega de um salvamento
var on_dead_mate: Callable      # main.gd (dono): (id) -> é parceiro da equipe, eliminado e ainda na partida?
var _beep: AudioStreamWAV

func setup(m) -> void:
	main = m
	player = m.player

## bateria do pager (0..100): descarrega com o relógio da zona (igual em todos os aparelhos) e acaba quando a
## 4ª zona termina de fechar — o fim da partida é decidido no que cada um juntou, sem pedido de última hora
const DRAIN_T := 830.0          # segundos de partida até 0% (START + 4 esperas + 4 fechamentos da zona)
const LOW := 15                 # bateria fraca (aviso)
func battery() -> int:
	var z = main.get("zone") if main else null
	var t: float = float(z.t) if z else 0.0
	return clampi(int(ceil(100.0 * (1.0 - t / DRAIN_T))), 0, 100)

func price(kind: String) -> int:
	return int(PRICE.get(kind, 0))

func coins() -> int:
	return player.inv.count("moedas") if player else 0

func cooldown_left() -> float:
	return maxf(0.0, cd_until - preload("res://scripts/banimento.gd").hora_partida())

static func available(kind: String) -> bool:
	return kind in ["air", "car", "moto"]

## salvamentos de um parceiro: quantos já, preço do próximo (-1 = acabou) e quanto falta de espera
func rev_count(id: String) -> int:
	return int((revs.get(id, {}) as Dictionary).get("n", 0))

func rev_price(id: String) -> int:
	var n := rev_count(id)
	return int(REV_PRICE[n]) if n < REV_MAX else -1

func rev_wait(id: String) -> float:
	var e: Dictionary = revs.get(id, {})
	if e.is_empty():
		return 0.0
	return maxf(0.0, float(e.t) + REV_WAIT - preload("res://scripts/banimento.gd").hora_partida())

## por que este parceiro não pode ser salvo agora ("" = pode)
func rev_block(id: String) -> String:
	if rev_count(id) >= REV_MAX:
		return "LIMITE"
	if rev_wait(id) > 0.0:
		return "ESPERA"
	return ""

## pede: devolve "" se o pedido saiu, ou o motivo de não ter saído (salvar: kind "rev" e o id do parceiro)
func request(kind: String, target := "") -> String:
	if battery() <= 0:
		return "SEM BATERIA"
	if kind != "rev" and not available(kind):
		return "INDISPONIVEL"
	if busy != "":
		return "AGUARDE"
	if kind == "rev":
		var why := rev_block(target)
		if why != "":
			return why
	elif cooldown_left() > 0.0:
		return "RECARGA"
	var pr := rev_price(target) if kind == "rev" else price(kind)
	if coins() < pr:
		return "SALDO"
	held = player.inv.take("moedas", pr)
	busy = kind
	rid = randi() % 1000000000
	sent_ms = Time.get_ticks_msec()
	var p: Vector3 = player.global_position
	var d := {"k": "sq", "kind": kind, "rid": rid, "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "nm": String(Game.profile.name)}
	if kind == "rev":
		d["tg"] = target
		d["pr"] = pr
	if _auth():
		d["from"] = _me()
		_serve(d)
	else:
		net.send_ping(d)
	return ""

func _auth() -> bool:
	return net == null or bool(net.is_host)

func _me() -> String:
	return String(Game.profile.id)

# ---------------- dono da partida ----------------
func _serve(d: Dictionary) -> void:
	var from := String(d.get("from", ""))
	var key := "%s:%d" % [from, int(d.get("rid", 0))]
	if _served.has(key):
		_answer(_served[key])               # pedido repetido: mesma resposta, nada novo
		return
	var kind := String(d.get("kind", ""))
	var pa: Array = d.get("p", [0, 0, 0])
	var p := Vector3(pa[0], pa[1], pa[2])
	var now := preload("res://scripts/banimento.gd").hora_partida()
	var why := ""
	var out := {}
	if kind == "rev":
		var tg := String(d.get("tg", ""))
		if battery() <= 0:
			why = "SEM SINAL"
		elif rev_block(tg) != "":
			why = rev_block(tg)
		elif int(d.get("pr", -1)) != rev_price(tg):
			why = "PRECO"                   # o preço mudou (outro parceiro salvou antes): as moedas voltam
		elif not (on_dead_mate.is_valid() and bool(on_dead_mate.call(tg))):
			why = "VIVO"                    # já voltou, saiu da partida ou não é da equipe
		else:
			out = {"k": "sd", "kind": "rev", "id": key, "tg": tg, "p": [snappedf(p.x, 0.01), snappedf(maxf(REV_ALT, p.y + 300.0), 0.01), snappedf(p.z, 0.01)],
				"c": rev_count(tg) + 1, "t": snappedf(now, 0.01), "nm": String(d.get("nm", ""))}
	elif not available(kind):
		why = "INDISPONIVEL"
	elif battery() <= 0:
		why = "SEM SINAL"                   # (dono) o relógio da zona é o mesmo: pager de todos já acabou
	elif float(_host_cd.get(from, 0.0)) > now:
		why = "RECARGA"
	elif kind == "car" or kind == "moto":
		if _cars >= MAX_CARS:
			why = "ESGOTADO"
		else:
			var s := _car_spot(p)
			if s.is_empty():
				why = "SEM LUGAR"
			else:
				var v = main.get("vehicles")
				out = {"k": "sd", "kind": kind, "id": key, "p": s[0], "r": s[1], "i": (v.list as Array).size() if v else -1}
	elif kind == "air":
		var n := 0
		for a in drops:
			if not a.landed:
				n += 1
		if n >= MAX_AIR:
			why = "AGUARDE"
		else:
			var land := _air_spot(p)
			var ang := randf() * TAU
			out = {"k": "sd", "kind": "air", "id": key, "p": [snappedf(land.x, 0.01), snappedf(land.y, 0.01), snappedf(land.z, 0.01)],
				"a": snappedf(ang, 0.001), "t0": snappedf(now, 0.01), "nm": String(d.get("nm", ""))}
	var ans := {"k": "sa", "to": from, "rid": int(d.get("rid", 0)), "ok": why == "", "why": why, "kind": kind}
	if why == "" and kind != "rev":
		_host_cd[from] = now + COOLDOWN
		if kind == "car" or kind == "moto":
			_cars += 1
	_served[key] = ans
	if net:
		net.send_ping(ans.duplicate())
		if not out.is_empty():
			net.send_ping(out.duplicate())
	_answer(ans)
	if not out.is_empty():
		_deliver(out)

## buggy: lugar plano, livre e a céu aberto perto do jogador (de frente para fora)
func _car_spot(p: Vector3) -> Array:
	var ss := get_world_3d().direct_space_state
	var ex := [player.get_rid()] if player else []
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 1.5, 4.2)
	var a0 := randf() * TAU
	for ring in [5.5, 8.0, 11.0, 15.0, 20.0]:
		for k in 12:
			var a := a0 + k * TAU / 12.0
			var c: Vector3 = p + Vector3(sin(a), 0, cos(a)) * ring
			var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 25, 0), c - Vector3(0, 30, 0))
			q.exclude = ex
			var h := ss.intersect_ray(q)
			if h.is_empty():
				continue
			var g: Vector3 = h.position
			if absf(g.y - p.y) > 3.5 or (h.normal as Vector3).y < 0.9:
				continue                     # telhado, buraco ou ladeira
			if g.y < 0.6:
				continue                     # água
			# a céu aberto (o raio de cima bateu no chão, não num telhado: confere de novo de baixo para cima)
			var up := PhysicsRayQueryParameters3D.create(g + Vector3(0, 0.4, 0), g + Vector3(0, 18, 0))
			up.exclude = ex
			if not ss.intersect_ray(up).is_empty():
				continue
			var yaw := a                     # de frente para fora (o jogador fica atrás)
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = shape
			sq.exclude = ex
			sq.transform = Transform3D(Basis(Vector3.UP, yaw), g + Vector3(0, 1.0, 0))
			if not ss.intersect_shape(sq, 1).is_empty():
				continue
			# caminho livre até lá (não fica do outro lado de um muro)
			var lq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), g + Vector3(0, 1.0, 0))
			lq.exclude = ex
			if not ss.intersect_ray(lq).is_empty():
				continue
			return [[snappedf(g.x, 0.01), snappedf(g.y, 0.01), snappedf(g.z, 0.01)], snappedf(yaw, 0.001)]
	return []

## airdrop: cai a céu aberto perto do jogador (não em cima de um telhado se der para evitar)
func _air_spot(p: Vector3) -> Vector3:
	var ss := get_world_3d().direct_space_state
	var ex := [player.get_rid()] if player else []
	var a0 := randf() * TAU
	var first := Vector3.INF
	for ring in [0.0, 6.0, 12.0, 20.0, 30.0]:
		for k in (1 if ring == 0.0 else 8):
			var a := a0 + k * TAU / 8.0
			var c: Vector3 = p + Vector3(sin(a), 0, cos(a)) * ring
			var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 300, 0), c - Vector3(0, 40, 0))
			q.exclude = ex
			var h := ss.intersect_ray(q)
			if h.is_empty():
				continue
			var g: Vector3 = h.position
			if first == Vector3.INF:
				first = g
			if absf(g.y - p.y) < 2.5 and (h.normal as Vector3).y > 0.8 and g.y > 0.6:
				return g
	return first if first != Vector3.INF else p

# ---------------- respostas e entregas ----------------
func _answer(d: Dictionary) -> void:
	if String(d.get("to", "")) != _me():
		return
	var r := int(d.get("rid", 0))
	var ok := bool(d.get("ok", false))
	if busy != "" and r == rid:
		if ok:
			held = 0                             # as moedas reservadas foram gastas
			if String(d.get("kind", "")) != "rev":
				cd_until = preload("res://scripts/banimento.gd").hora_partida() + COOLDOWN
		else:
			player.inv.add("moedas", held)       # recusado: devolve
			held = 0
		busy = ""
		_result(ok, "OK_" + String(d.get("kind", "")) if ok else String(d.get("why", "")))
	elif _late.has(r):
		# a resposta chegou depois do tempo (as moedas já tinham voltado): aceito = cobra agora
		if ok:
			player.inv.take("moedas", int(_late[r]))
			if String(d.get("kind", "")) != "rev":
				cd_until = preload("res://scripts/banimento.gd").hora_partida() + COOLDOWN
			_result(true, "OK_" + String(d.get("kind", "")))
		_late.erase(r)

func _result(ok: bool, why: String) -> void:
	if on_result.is_valid():
		on_result.call(ok, why)

func _deliver(d: Dictionary) -> void:
	var id := String(d.get("id", ""))
	if id == "" or _seen.has(id):
		return
	_seen[id] = true
	var pa: Array = d.get("p", [0, 0, 0])
	var p := Vector3(pa[0], pa[1], pa[2])
	match String(d.get("kind", "")):
		"car":
			var v = main.get("vehicles")
			if v and v.has_method("add_buggy"):
				v.add_buggy(p, float(d.get("r", 0.0)))
				_puff(p)
		"moto":
			var vm = main.get("vehicles")
			if vm and vm.has_method("add_moto"):
				vm.add_moto(p, float(d.get("r", 0.0)))
				_puff(p)
		"air":
			_start_air(p, float(d.get("a", 0.0)), float(d.get("t0", preload("res://scripts/banimento.gd").hora_partida())))
		"rev":
			var tg := String(d.get("tg", ""))
			revs[tg] = {"n": maxi(rev_count(tg), int(d.get("c", 1))), "t": float(d.get("t", preload("res://scripts/banimento.gd").hora_partida()))}
			if on_revive.is_valid():
				on_revive.call(tg, p, String(d.get("nm", "")))

func net_event(d: Dictionary) -> void:
	match String(d.get("k", "")):
		"sq":
			if _auth():
				_serve(d)
		"sa":
			_answer(d)
		"sd":
			_deliver(d)

# ---------------- airdrop ----------------
func _start_air(land: Vector3, ang: float, t0: float) -> void:
	var dir := Vector2(sin(ang), cos(ang))
	var rel := Vector2(land.x, land.z) - dir * LEAD
	var alt := land.y + HEIGHT
	var plane = DZDrop.new()
	add_child(plane)
	plane.cargo(rel - dir * APPROACH, dir, alt, 2.0 * APPROACH / DZDrop.SPEED)
	var a := {"land": land, "dir": dir, "rel": rel, "alt": alt, "t0": t0, "t_rel": APPROACH / DZDrop.SPEED,
		"plane": plane, "crate": null, "chute": null, "smoke": null, "landed": false, "land_t": 0.0, "seen_box": false,
		"spawned": false, "done": false}
	a["t_land"] = float(a.t_rel) + FREE_FALL + maxf(0.0, alt - 0.5 * 9.8 * FREE_FALL * FREE_FALL \
		- (9.8 * FREE_FALL - SINK) * OPEN_TAU - land.y) / SINK
	drops.append(a)

## posição da caixa no tempo tt depois de solta
func _crate_at(a: Dictionary, tt: float) -> Vector3:
	var dir: Vector2 = a.dir
	var h := Vector2(a.rel) + dir * LEAD * (1.0 - exp(-tt * DZDrop.SPEED / LEAD))
	var y: float = a.alt
	if tt < FREE_FALL:
		y -= 0.5 * 9.8 * tt * tt
	else:
		# o paraquedas abre: a velocidade da queda livre cai até SINK em ~1 s (sem o pulo de velocidade de antes)
		var s := tt - FREE_FALL
		y -= 0.5 * 9.8 * FREE_FALL * FREE_FALL + s * SINK + (9.8 * FREE_FALL - SINK) * OPEN_TAU * (1.0 - exp(-s / OPEN_TAU))
	return Vector3(h.x, maxf(y, (a.land as Vector3).y), h.y)

func _process_dz(dt: float) -> void:
	if busy != "" and Time.get_ticks_msec() - sent_ms > int(WAIT * 1000.0):
		player.inv.add("moedas", held)           # sem resposta: devolve e lembra (se o aceite chegar depois, cobra)
		_late[rid] = held
		held = 0
		busy = ""
		_result(false, "SEM SINAL")
	if drops.is_empty():
		return
	var now := preload("res://scripts/banimento.gd").hora_partida()
	for a in drops.duplicate():
		var t: float = now - float(a.t0)
		if is_instance_valid(a.plane):
			(a.plane as Node3D).set("t", t)
		var tt: float = t - float(a.t_rel)
		if tt < 0.0:
			continue
		if not a.landed:
			if a.crate == null:
				a.crate = _crate_node()
				a.chute = DZDropChute.new()
				add_child(a.chute)
			var p := _crate_at(a, tt)
			var yaw := atan2(-(a.dir as Vector2).x, -(a.dir as Vector2).y)
			# sai do avião ainda inclinada (endireita na queda livre); embaixo do paraquedas balança de leve, e o
			# balanço some no último segundo e meio para ela assentar reta no chão
			var amp := clampf((float(a.t_land) - t) / 1.5, 0.0, 1.0)
			var lean := 0.32 * (1.0 - tt / FREE_FALL) if tt < FREE_FALL else 0.0
			var bas := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean + amp * 0.06 * sin(tt * 1.7)) \
				* Basis(Vector3.BACK, amp * 0.04 * sin(tt * 1.13 + 0.6))
			var falta := float(a.t_land) - t
			if falta < POUSO_INCL:
				# no morro: nos últimos centímetros ela já vai deitando na rampa (encosta inclinada, sem virar de uma vez)
				var w := 1.0 - falta / POUSO_INCL
				bas = bas.slerp(_base_chao(a), w * w * (3.0 - 2.0 * w))
			(a.crate as Node3D).global_transform = Transform3D(bas, p)
			if tt >= FREE_FALL and a.chute.state == 0:
				a.chute.open()
			a.chute.update(dt, Transform3D(bas, p + bas * Vector3(0, ADC.ENGATE, 0)))
			if t >= float(a.t_land):           # t_land conta desde o pedido (já inclui o voo até a soltura)
				_landed(a)
		else:
			_after_land(a, t)
	for i in range(drops.size() - 1, -1, -1):     # tira os que acabaram (sem copiar a lista a cada quadro)
		if drops[i].done:
			drops.remove_at(i)

## no morro a caixa deita na rampa (a mesma conta da caixa do chão, deathbox.gd: a troca não mexe nada); feita uma vez
const POUSO_INCL := 0.3            # s antes do pouso em que ela começa a deitar na rampa
func _base_chao(a: Dictionary) -> Basis:
	if not a.has("bc"):
		var d2: Vector2 = a.dir
		var yaw := atan2(-d2.x, -d2.y)
		var ex := [player.get_rid()] if player else []
		a["bc"] = ADC.base_no_chao(ADC.chao_normal(get_world_3d().direct_space_state, a.land, yaw, ex), yaw)
	return a.bc

func _landed(a: Dictionary) -> void:
	a.landed = true
	a.land_t = preload("res://scripts/banimento.gd").hora_partida()
	var land: Vector3 = a.land
	var d2: Vector2 = a.dir
	var yaw := atan2(-d2.x, -d2.y)
	var bas := _base_chao(a)
	if a.chute and is_instance_valid(a.chute):
		# o velame murcha e deita no chão a favor do vento (para onde o avião ia, um pouco de lado) e some sozinho;
		# antes, as fitas vão para as manilhas da caixa já assentada no chão
		a.chute.update(0.0, Transform3D(bas, land + bas * Vector3(0, ADC.ENGATE, 0)))
		a.chute.collapse(land.y, Vector3(d2.x, 0.0, d2.y).rotated(Vector3.UP, 0.5).normalized())
	a.chute = null
	(a.crate as Node3D).global_transform = Transform3D(bas, land)
	a.smoke = _red_smoke(land)
	_dust_ring(land)
	ADC.som_em(self, ADC.SOM_CAI, to_local(land + Vector3(0, 0.4, 0)), 3.0)   # o baque da caixa no chão (fica aqui: a caixa que desceu sai logo)
	var bx = main.get("boxes")
	if bx and bx.is_auth() and not a.spawned:
		a.spawned = true
		bx.spawn("AIRDROP", land, _loot(), yaw)

## no chão: a caixa caindo dá lugar à caixa de loot (quando ela aparece aqui); a fumaça vai até a caixa sumir
func _after_land(a: Dictionary, t: float) -> void:
	var bx = main.get("boxes")
	var has := false
	if bx:
		var bxs: Dictionary = bx.boxes
		var b0 = a.get("bid")
		var b0d = bxs.get(b0) if b0 != null else null
		if b0d is Dictionary and ((b0d as Dictionary).pos as Vector3).distance_to(a.land) < 3.5 and String((b0d as Dictionary).nm) == "AIRDROP":
			has = true           # a mesma caixa já achada, conferida com a mesma regra da busca (resposta igual)
		else:
			for bid in bxs:
				var bb: Dictionary = bxs[bid]
				if (bb.pos as Vector3).distance_to(a.land) < 3.5 and String(bb.nm) == "AIRDROP":
					has = true
					a["bid"] = bid
					break
	var since: float = preload("res://scripts/banimento.gd").hora_partida() - float(a.land_t)
	if has:
		a.seen_box = true
	# a caixa que desceu sai quando a do chão já está desenhada no mesmo lugar (mesmo modelo: a troca não aparece)
	var drawn := false
	if has and bx:
		var bd = (bx.boxes as Dictionary).get(a.get("bid"))
		drawn = bd is Dictionary and (bd as Dictionary).get("node") != null and is_instance_valid((bd as Dictionary).node)
	if a.crate and (drawn or since > 5.0):
		(a.crate as Node).queue_free()
		a.crate = null
	# o dono caiu bem na hora: quem assumiu a partida põe a caixa
	if not has and not a.seen_box and since > 3.0 and not a.spawned and bx and bx.is_auth():
		a.spawned = true
		bx.spawn("AIRDROP", a.land, _loot(), atan2(-(a.dir as Vector2).x, -(a.dir as Vector2).y))
	if (a.seen_box and not has) or since > 330.0:
		if a.smoke and is_instance_valid(a.smoke):
			(a.smoke as CPUParticles3D).emitting = false
			get_tree().create_timer(9.0).timeout.connect((a.smoke as Node).queue_free)
		a.smoke = null
		if a.crate:
			(a.crate as Node).queue_free()
			a.crate = null
		a.done = true

## loot do airdrop: melhor que o do chão (arma forte com luneta, munição, nível 3, kit médico).
##  - arma: sniper .50 (M82/KSVK, só existem aqui) em DROP_50 dos airdrops; sniper comum em DROP_SNIPER; senão fuzil
##  - luneta tática (só encaixa em sniper): na sniper em DROP_TAT delas; com fuzil às vezes vem solta na caixa.
##    No total ~4 airdrops em 10 trazem uma (no chão do mapa ela é quase impossível)
const DROP_50 := 0.2
const DROP_SNIPER := 0.4
const DROP_TAT := 0.5
const DROP_TAT_SOLTA := 0.25
const DROP_SNIPERS := ["sniper_rifle_west", "sniper_rifle_east", "sniper_bolt_west"]
const DROP_RIFLES := [["rifle_battle_west", "luneta6"], ["rifle_assault_east", "luneta4"], ["rifle_assault_west", "luneta4"],
	["rifle_battle_east", "luneta3"]]
func _loot() -> Array:
	var r := randf()
	var wk := ""
	var sc := ""
	var solta := false
	if r < DROP_50 + DROP_SNIPER:
		wk = String(DZItems.SNIPER_DROP[randi() % DZItems.SNIPER_DROP.size()]) if r < DROP_50 else String(DROP_SNIPERS[randi() % DROP_SNIPERS.size()])
		sc = "luneta_tat" if randf() < DROP_TAT else "luneta8"
	else:
		var pr: Array = DROP_RIFLES[randi() % DROP_RIFLES.size()]
		wk = String(pr[0])
		sc = String(pr[1])
		solta = randf() < DROP_TAT_SOLTA
	var W: Dictionary = DZItems.WEAPONS[wk]
	var att := {"scope": sc}
	if randf() < 0.6:
		att["muzzle"] = "silenciador"
	var out := [{"key": wk, "n": 1, "x": {"mag": int(W.mag), "att": att}}]
	var box := int((DZItems.CAL.get(String(W.cal), {}) as Dictionary).get("box", 30))
	out.append({"key": "ammo:" + String(W.cal), "n": box * 3})
	if solta:
		out.append({"key": "luneta_tat", "n": 1})
	out.append({"key": "capacete3", "n": 1, "x": {"hp": 230.0}})
	out.append({"key": "colete3", "n": 1, "x": {"hp": 250.0}})
	if randf() < 0.5:
		out.append({"key": "mochila3", "n": 1})
	out.append({"key": "socorros", "n": 2})
	if randf() < 0.4:
		out.append({"key": "adrenalina", "n": 1})
	out.append({"key": "energetico", "n": 2})
	out.append({"key": "granada", "n": 2})
	return out

func _crate_node() -> Node3D:
	var root := ADC.montar(false)
	add_child(root)
	return root

## Fumaça do airdrop e poeira do pouso: o mesmo material dos rolos da granada de fumaça (nade.gd; o shader já fica
## pronto na tela de carregamento): textura de algodão com a borda recortada, que some perto da câmera
static var _fq: QuadMesh            # quadrado de partícula com o meio no centro (fumaça)
static var _fq_chao: QuadMesh       # com a base no ponto (poeira): cresce para cima e não corta o chão numa linha reta
static func _fum_quad(chao: bool) -> QuadMesh:
	if _fq == null:
		_fq = QuadMesh.new()
		_fq_chao = QuadMesh.new()
		_fq_chao.center_offset = Vector3(0, 0.5, 0)
	return _fq_chao if chao else _fq

## fumaça vermelha de sinalização saindo do alto da caixa: densa e bem vermelha já na boca, sobe numa coluna que o
## vento leva de lado e abre (de longe dá para ver onde a caixa caiu). Um sopro forte no começo e depois contínua.
func _red_smoke(at: Vector3) -> CPUParticles3D:
	var boca := at + Vector3(0, ADC.TAM.y + 0.05, 0)
	# mais rolos e mais largos com a idade: a coluna fica cheia e contínua (não uma fila de bolas)
	var ps := _fum_ps(64 if DIST.q == 0 else 96, 9.0, false)
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 0.25
	ps.direction = Vector3.UP
	ps.spread = 18.0
	ps.initial_velocity_min = 2.2
	ps.initial_velocity_max = 3.4
	ps.damping_min = 0.35
	ps.damping_max = 0.6
	ps.gravity = Vector3(0.55, 0.5, 0.25)          # sobe e o vento leva de lado
	ps.scale_amount_min = 1.3
	ps.scale_amount_max = 1.9
	ps.scale_amount_curve = _curva([Vector2(0, 0.5), Vector2(0.2, 1.0), Vector2(1, 2.8)])
	ps.color_ramp = _rampa_vermelha()
	ps.color_initial_ramp = _variacao_vermelha()
	ps.global_position = boca
	# o sopro do começo: a fumaça já sai cheia da caixa no pouso
	var sp := _fum_ps(8 if DIST.q == 0 else 12, 4.5, false)
	sp.one_shot = true
	sp.explosiveness = 0.85
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 0.3
	sp.direction = Vector3.UP
	sp.spread = 35.0
	sp.initial_velocity_min = 2.5
	sp.initial_velocity_max = 4.5
	sp.damping_min = 0.9
	sp.damping_max = 1.4
	sp.gravity = Vector3(0.55, 0.5, 0.25)
	sp.scale_amount_min = 1.4
	sp.scale_amount_max = 2.0
	sp.scale_amount_curve = _curva([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 1.9)])
	sp.color_ramp = _rampa_vermelha()
	sp.color_initial_ramp = _variacao_vermelha()
	sp.global_position = boca
	get_tree().create_timer(5.5).timeout.connect(sp.queue_free)
	return ps

## vermelho de sinalização puxado para o carmim (o material clareia 60%: com o verde alto saía laranja de fogo):
## nasce vermelho escuro e denso, abre e clareia para um rosado transparente na ponta
static var _rv: Gradient
static func _rampa_vermelha() -> Gradient:
	if _rv == null:
		_rv = Gradient.new()
		_rv.set_color(0, Color(0.56, 0.035, 0.06, 0.0))
		_rv.add_point(0.02, Color(0.56, 0.035, 0.06, 0.88))
		_rv.add_point(0.3, Color(0.62, 0.07, 0.09, 0.74))
		_rv.add_point(0.55, Color(0.63, 0.13, 0.15, 0.52))
		_rv.add_point(0.8, Color(0.64, 0.25, 0.27, 0.2))
		_rv.set_color(_rv.get_point_count() - 1, Color(0.62, 0.33, 0.34, 0.0))
	return _rv

## cada rolo nasce um pouco mais claro ou mais escuro que o outro: a coluna ganha volume (não fica uma mancha chapada)
static var _rv_var: Gradient
static func _variacao_vermelha() -> Gradient:
	if _rv_var == null:
		_rv_var = Gradient.new()
		_rv_var.set_color(0, Color(0.72, 0.72, 0.72))
		_rv_var.set_color(1, Color(1.0, 1.0, 1.0))
	return _rv_var

static func _curva(pts: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 3.0
	for p in pts:
		c.add_point(p)
	return c

## partículas da fumaça do airdrop / poeira (material dos rolos da granada de fumaça)
func _fum_ps(n: int, life: float, chao: bool) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.amount = n
	ps.lifetime = life
	ps.randomness = 0.5
	ps.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	ps.angle_min = -14.0 if chao else 0.0
	ps.angle_max = 14.0 if chao else 360.0
	ps.angular_velocity_min = -4.0 if chao else -10.0
	ps.angular_velocity_max = 4.0 if chao else 10.0
	ps.mesh = _fum_quad(chao)
	ps.material_override = NADE._rolo_mat()
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ps)
	ps.emitting = true
	return ps

## poeira do pouso da caixa: um anel de poeira que sai de baixo dela e corre rente ao chão para os lados, abrindo e
## subindo um pouco antes de assentar (as partículas crescem para cima a partir do chão: sem linha reta cortando)
static var _anel_p: PackedVector3Array
static var _anel_n: PackedVector3Array
func _dust_ring(at: Vector3) -> void:
	if _anel_p.is_empty():
		for i in 14:
			var a := TAU * i / 14.0
			_anel_p.append(Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.62))
			_anel_n.append(Vector3(cos(a), 0.1, sin(a)).normalized())
	var ps := _fum_ps(16 if DIST.q == 0 else 24, 2.6, true)
	ps.one_shot = true
	ps.explosiveness = 0.92
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	ps.emission_points = _anel_p
	ps.emission_normals = _anel_n
	ps.direction = Vector3(0, 0, 1)    # com pontos dirigidos o +z vira a normal do ponto (para fora da caixa)
	ps.spread = 22.0
	ps.initial_velocity_min = 3.5
	ps.initial_velocity_max = 5.5
	ps.damping_min = 3.6
	ps.damping_max = 5.0
	ps.gravity = Vector3(0, 0.3, 0)
	ps.scale_amount_min = 1.0
	ps.scale_amount_max = 1.5
	ps.scale_amount_curve = _curva([Vector2(0, 0.55), Vector2(0.35, 1.05), Vector2(1, 1.5)])
	var cr := Gradient.new()
	cr.set_color(0, Color(0.56, 0.51, 0.45, 0.0))
	cr.add_point(0.04, Color(0.56, 0.51, 0.45, 0.6))
	cr.add_point(0.45, Color(0.58, 0.54, 0.48, 0.38))
	cr.set_color(cr.get_point_count() - 1, Color(0.6, 0.56, 0.5, 0.0))
	ps.color_ramp = cr
	ps.global_position = at + Vector3(0, 0.22, 0)
	get_tree().create_timer(3.4).timeout.connect(ps.queue_free)

## poeira quando o veículo aparece
func _puff(at: Vector3) -> void:
	var ps := _smoke(18, 2.4, Color(0.7, 0.66, 0.6), Vector2(1.2, 2.4), 0.55)
	ps.one_shot = true
	ps.explosiveness = 0.9
	ps.initial_velocity_min = 2.0
	ps.initial_velocity_max = 4.0
	ps.global_position = at + Vector3(0, 0.6, 0)
	get_tree().create_timer(3.5).timeout.connect(ps.queue_free)

func _smoke(n: int, life: float, col: Color, size: Vector2, alpha: float) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.amount = n
	ps.lifetime = life
	ps.direction = Vector3.UP
	ps.spread = 18.0
	ps.damping_min = 0.3
	ps.damping_max = 0.6
	ps.scale_amount_min = size.x
	ps.scale_amount_max = size.y
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 0.25
	ps.angle_max = 360.0
	ps.mesh = QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_receive_shadows = true
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.add_point(0.55, Color(1, 1, 1, 0.7))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0))
	gt.gradient = gr
	m.albedo_texture = gt
	ps.material_override = m
	var cr := Gradient.new()
	cr.set_color(0, Color(col.r, col.g, col.b, 0.0))
	cr.add_point(0.08, Color(col.r, col.g, col.b, alpha))
	cr.add_point(0.6, Color(lerpf(col.r, 0.8, 0.5), lerpf(col.g, 0.78, 0.5), lerpf(col.b, 0.78, 0.5), alpha * 0.7))
	cr.set_color(cr.get_point_count() - 1, Color(0.8, 0.78, 0.78, 0.0))
	ps.color_ramp = cr
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(0.3, 0.9))
	sc.add_point(Vector2(1, 1.6))
	ps.scale_amount_curve = sc
	add_child(ps)
	ps.emitting = true
	return ps

## bipe curto do pager (gerado aqui, sem arquivo de som)
func beep(hi := true) -> void:
	if _beep == null:
		_beep = AudioStreamWAV.new()
		_beep.format = AudioStreamWAV.FORMAT_8_BITS
		_beep.mix_rate = 22050
		var n := int(22050 * 0.06)
		var data := PackedByteArray()
		data.resize(n)
		for i in n:
			var env := minf(1.0, float(n - i) / 200.0) * minf(1.0, float(i) / 40.0)
			var s := (1.0 if fmod(float(i) * 2900.0 / 22050.0, 1.0) < 0.5 else -1.0) * env * 0.35
			data[i] = int(clampf(s, -1.0, 1.0) * 127.0) & 0xFF
		_beep.data = data
	var ap := AudioStreamPlayer.new()
	ap.stream = _beep
	ap.pitch_scale = 1.0 if hi else 0.7
	ap.volume_db = -10.0
	add_child(ap)
	ap.play()
	ap.finished.connect(ap.queue_free)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("suprimentos", t0)
