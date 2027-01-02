## CAIXA DE LOOT: quando alguém morre de vez (não quando só cai), o corpo some e no lugar fica uma caixa
## militar com tudo o que ele carregava — armas (com as balas do pente e os acessórios encaixados), munição de cada
## calibre, kits, bebidas, granadas, acessórios soltos, capacete e colete (com a condição) e a mochila.
##
## Os itens da caixa são entradas do loot (loot.gd) marcadas com "box": a mesma função de pegar do jogador
## (player.receive) serve para o chão e para a caixa. Perto da caixa, os itens dela aparecem na lista do chão
## (e na aba Chão da mochila) como qualquer loot; pegar tira da caixa. Nada fica espalhado em volta.
##
## Partida online (match_net.gd): quem roda os bots é a autoridade da caixa. Retirar um item é um pedido para ela;
## ela desconta a quantidade e avisa todo mundo (quanto sobrou e quem levou). Dois pedidos ao mesmo tempo nunca
## levam mais do que tinha. Sozinho (sem rede) este aparelho é a autoridade.
## A caixa some quando fica vazia ou quando passa o tempo dela (TTL).
extends Node3D

const DZItems = preload("res://scripts/items.gd")
const MODEL := "res://assets/items/lootbox.glb"
const TTL := 300.0              # segundos que a caixa fica no mapa (ajuste aqui)
const KEEP_OPEN := 3.6          # pegar da caixa só até essa distância dela
## desenha a caixa até show_r da câmera e larga depois de show_r + 20 m (distancias.gd CAIXA, pela qualidade)
const DIST = preload("res://scripts/distancias.gd")
var show_r := 140.0
const EMPTY_GRACE := 1.2        # caixa vazia some depois disso (dá tempo da troca devolver a arma antiga)
const PENDING_MAX := 2500       # pedido sem resposta (quem roda a caixa caiu): libera o item na tela (ms)
const SCALE := 0.92
## AIRDROP (o drop do pager): a caixa própria do drop (airdrop_caixa.gd) no lugar da caixa de loot, sólida (colisão em
## todos os aparelhos), desenhada de mais longe (é grande e marca o lugar), com as tampas que abrem quando alguém pega o
## primeiro item e, vazia, fica aberta no chão um tempo antes de afundar e sumir
const ADC = preload("res://scripts/airdrop_caixa.gd")
const AIR := "AIRDROP"
const SHOW_AIR := 450.0         # m: até onde a caixa do airdrop é desenhada
const AIR_VAZIA := 25.0         # s que a caixa do airdrop fica aberta e vazia no chão depois de sumir da lista

var loot                        # loot.gd
var player                      # o jogador deste aparelho
var net                         # match_net.gd (null = sem rede)
var boxes := {}                 # id -> {pos, rot, nm, ids: [], node, t0, empty_t}
var pending := {}               # id do item -> quando pedi (ms)
var looted := {}                 # caixas de onde peguei algo (missões): id -> nome
var on_change: Callable         # alguma caixa mudou (a tela da caixa se redesenha)
var _scene: PackedScene
var _t := 0.0

# ---------------- criar ----------------
## morreu: põe a caixa no chão com o que tinha. entries = [{key, n, x: {mag, att, hp}}]. Devolve o id da caixa.
## giro: o da caixa (o airdrop chega com o giro que desceu); INF = sorteia
func spawn(nm: String, at: Vector3, entries: Array, giro := INF) -> int:
	if loot == null or entries.is_empty():
		return -1
	var bid: int = loot.next_id
	loot.next_id += 1
	var rot := randf() * TAU if is_inf(giro) else giro
	var pos := _place(at, rot, nm == AIR)
	var list := []
	for e in entries:
		if int(e.n) <= 0:
			continue
		var iid: int = loot.next_id
		loot.next_id += 1
		list.append([iid, String(e.key), int(e.n), e.get("x", {})])
	if list.is_empty():
		return -1
	_make(bid, nm, pos, rot, list)
	if net:
		net.box_ev({"k": "box", "b": bid, "nm": nm, "p": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)], "r": snappedf(rot, 0.01), "it": list})
	return bid

## tudo o que o jogador carrega vira uma lista para a caixa, e o inventário fica vazio (nada é copiado: sai de lá)
static func take_inventory(inv) -> Array:
	var out := []
	for i in 3:
		var w = inv.slots[i]
		if w != null:
			out.append({"key": String(w.id), "n": 1, "x": {"mag": int(w.mag), "att": (w.att as Dictionary).duplicate()}})
	if not inv.infinite:
		for c in inv.ammo:
			if int(inv.ammo[c]) > 0:
				out.append({"key": "ammo:" + String(c), "n": int(inv.ammo[c])})
	for k in inv.items:
		if int(inv.items[k]) > 0:
			out.append({"key": String(k), "n": int(inv.items[k])})
	if inv.helmet != "":
		out.append({"key": inv.helmet, "n": 1, "x": {"hp": snappedf(inv.helmet_hp, 0.1)}})
	if inv.vest != "":
		out.append({"key": inv.vest, "n": 1, "x": {"hp": snappedf(inv.vest_hp, 0.1)}})
	if inv.bag > 0:
		out.append({"key": "mochila%d" % inv.bag, "n": 1})
	inv.slots = [null, null, null]
	inv.hand = -1
	inv.ammo = {}
	inv.items = {}
	inv.helmet = ""
	inv.helmet_hp = 0.0
	inv.vest = ""
	inv.vest_hp = 0.0
	inv.bag = 0
	inv.order = []
	return out

## a caixa fica no chão de verdade (piso de casa, laje, terreno), longe de parede (não atravessa nada)
## grande = a caixa do airdrop (o tamanho dela, airdrop_caixa.gd TAM)
func _place(at: Vector3, rot: float, grande := false) -> Vector3:
	var space := get_world_3d().direct_space_state
	var ex: Array = []
	if player:
		ex.append(player.get_rid())
	var shape := BoxShape3D.new()
	shape.size = ADC.TAM if grande else Vector3(0.62, 0.55, 0.92) * SCALE
	# o airdrop confere 15 cm acima do chão e já deitado na rampa (como ele fica): morro não tira a caixa do lugar
	# onde ela pousou (antes, nivelado, um canto entrava no morro e a caixa pulava até 1,4 m para o lado)
	var meio := ADC.TAM.y * 0.5 + 0.11 if grande else 0.33 * SCALE
	var tries := [Vector2.ZERO]
	for ring in [0.45, 0.9, 1.4]:
		for k in 8:
			var a := k * TAU / 8.0
			tries.append(Vector2(cos(a), sin(a)) * ring)
	var first := Vector3.INF
	for o in tries:
		var p := at + Vector3(o.x, 0, o.y)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p - Vector3(0, 6.0, 0))
		q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty():
			continue
		var g: Vector3 = h.position
		if first == Vector3.INF:
			first = g
		if absf(g.y - at.y) > 1.6:
			continue                       # caiu para outro andar
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = shape
		sq.exclude = ex
		var bas := Basis(Vector3.UP, rot)
		if grande:
			bas = ADC.base_no_chao(ADC.chao_normal(space, g, rot, ex), rot)
		sq.transform = Transform3D(bas, g + bas * Vector3(0, meio + 0.04, 0))
		if space.intersect_shape(sq, 1).is_empty():
			return g
	return first if first != Vector3.INF else at

func _make(bid: int, nm: String, pos: Vector3, rot: float, list: Array) -> void:
	if boxes.has(bid):
		return
	var ids := []
	for e in list:
		var iid := int(e[0])
		var x: Dictionary = e[3] if e.size() > 3 and e[3] is Dictionary else {}
		_put_entry(bid, iid, String(e[1]), int(e[2]), x, pos)
		ids.append(iid)
	boxes[bid] = {"pos": pos, "rot": rot, "nm": nm, "ids": ids, "node": null, "t0": Time.get_ticks_msec(), "empty_t": -1.0, "touched": false}
	if nm == AIR:
		boxes[bid]["col"] = ADC.colisao(self, pos, rot)
	_changed()

func _put_entry(bid: int, iid: int, key: String, n: int, x: Dictionary, pos: Vector3) -> void:
	var it := {"key": key, "n": n, "pos": pos, "rot": 0.0, "node": null, "box": bid}
	for k in x:
		it[k] = x[k]
	loot.items[iid] = it           # fora da grade do chão: não aparece solto nem é pego sozinho

# ---------------- consultar ----------------
func is_auth() -> bool:
	return net == null or bool(net.is_host)

## itens de todas as caixas perto (a mais perto primeiro): aparecem na lista do chão como qualquer loot
func items_near(p: Vector3, r: float) -> Array:
	var near := []
	for bid in boxes:
		var q: Vector3 = boxes[bid].pos
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < r and absf(q.y - p.y) < 1.8:
			near.append([d, int(bid)])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for e in near:
		out.append_array(contents(int(e[1])))
	return out

func dist(bid: int, p: Vector3) -> float:
	if not boxes.has(bid):
		return INF
	var q: Vector3 = boxes[bid].pos
	return Vector2(q.x - p.x, q.z - p.z).length() + maxf(0.0, absf(q.y - p.y) - 1.8)

## itens da caixa na ordem da tela: armas, munição, acessórios, kits, bebidas, granadas, capacete, colete, mochila, galão
## e pneu, resto
const ORDER := {"w": 0, "ammo": 1, "att": 2, "heal": 3, "adren": 3, "boost": 4, "throw": 5, "helmet": 6, "vest": 7, "bag": 8, "fuel": 9, "tire": 9}
func contents(bid: int) -> Array:
	if not boxes.has(bid):
		return []
	var L: Array = (boxes[bid].ids as Array).filter(func(i): return loot.items.has(i))
	L.sort_custom(func(a, b): return _rank(a) < _rank(b))
	return L

func _rank(iid: int) -> int:
	var k := String(loot.items[iid].key)
	var c := "w" if DZItems.WEAPONS.has(k) else ("ammo" if k.begins_with("ammo:") else String(DZItems.ITEMS.get(k, {}).get("type", "")))
	return int(ORDER.get(c, 10)) * 1000000 + (iid % 1000000)

func is_pending(iid: int) -> bool:
	return pending.has(iid) and Time.get_ticks_msec() - int(pending[iid]) < PENDING_MAX

# ---------------- retirar ----------------
## quanto deste item o jogador consegue receber agora (0 = não cabe / não serve)
func can_take(it: Dictionary, slot := -1) -> int:
	if player == null or player.dead:
		return 0
	var k := String(it.key)
	if DZItems.WEAPONS.has(k):
		var pistol: bool = DZItems.WEAPONS[k].kind == "pistol"
		return 0 if slot >= 0 and pistol != (slot == 2) else 1
	var tp := "ammo" if k.begins_with("ammo:") else String(DZItems.ITEMS.get(k, {}).get("type", ""))
	if tp in ["helmet", "vest", "bag"]:
		return 1
	if tp == "att" and player.can_attach(k):
		return 1
	return player.inv.fits(k, int(it.n))

## pedido de retirada (tocar no item da lista do chão, botão Pegar, arrastar para a arma/mochila). n < 0 = o máximo que couber
func request(iid: int, slot := -1, n := -1) -> bool:
	if not loot.items.has(iid) or not loot.items[iid].has("box") or is_pending(iid):
		return false
	var it: Dictionary = loot.items[iid]
	var bid := int(it.box)
	if player == null or player.dead or dist(bid, player.global_position) > KEEP_OPEN:
		return false
	var want := can_take(it, slot)
	if n > 0:
		want = mini(want, n)
	if want <= 0:
		return false
	pending[iid] = Time.get_ticks_msec()
	if is_auth():
		_serve(String(_me()), iid, want, slot)
	else:
		net.box_ev({"k": "btq", "id": iid, "n": want, "s": slot})
	_changed()
	return true

func _me() -> String:
	return String(net.me) if net else "eu"

## autoridade: atende um pedido (nunca entrega mais do que tem) e avisa todos
func _serve(from: String, iid: int, n: int, slot: int) -> void:
	var it: Dictionary = loot.items.get(iid, {})
	if it.is_empty() or not it.has("box") or n <= 0:
		_granted({"id": iid, "g": 0, "left": -1, "to": from})
		if net:
			net.box_ev({"k": "bt", "id": iid, "g": 0, "left": -1, "to": from})
		return
	var g := mini(n, int(it.n))
	var d := {"k": "bt", "id": iid, "g": g, "left": int(it.n) - g, "to": from, "s": slot, "b": int(it.box),
		"key": String(it.key), "x": _extra(it)}
	_granted(d)
	if net:
		net.box_ev(d)

static func _extra(it: Dictionary) -> Dictionary:
	var x := {}
	for k in ["mag", "att", "hp"]:
		if it.has(k):
			x[k] = it[k]
	return x

## resposta da autoridade (chega em todos): atualiza a quantidade; quem pediu recebe o item
func _granted(d: Dictionary) -> void:
	var iid := int(d.id)
	var left := int(d.get("left", -1))
	if left >= 0 and loot.items.has(iid):
		var it: Dictionary = loot.items[iid]
		if left < int(it.n):
			_touch(int(it.get("box", -1)))
		if left <= 0:
			_drop_entry(iid)
		else:
			it.n = left
	if String(d.get("to", "")) == _me():
		pending.erase(iid)
		var g := int(d.get("g", 0))
		if g > 0:
			_give(int(d.get("b", -1)), String(d.key), g, d.get("x", {}), int(d.get("s", -1)))
	_changed()

## o item chegou: entra no inventário pelas regras de sempre. O que ele tirou do lugar (arma, capacete, colete,
## mochila trocada) vai para dentro da caixa; o que não couber mais (a mochila encheu enquanto isso) volta para ela
func _give(bid: int, key: String, g: int, x: Dictionary, slot: int) -> void:
	var tmp := {"key": key, "n": g}
	for k in x:
		tmp[k] = x[k]
	player.shed_cb = func(k2: String, n2: int, x2: Dictionary): put(bid, k2, n2, x2)
	var got: int = player.receive(tmp, slot)
	player.shed_cb = Callable()
	if got > 0:
		looted[bid] = String(boxes[bid].nm) if boxes.has(bid) else ""     # missões: caixas saqueadas
	if got < g:
		put(bid, key, g - got, x)

## guarda algo na caixa (troca). Sem a caixa (sumiu): cai no chão ao lado
func put(bid: int, key: String, n: int, x: Dictionary) -> void:
	if n <= 0:
		return
	var iid: int = loot.next_id
	loot.next_id += 1
	var pos: Vector3 = boxes[bid].pos if boxes.has(bid) else player.global_position
	_put_in(bid, iid, key, n, x, pos)
	if net:
		net.box_ev({"k": "bp", "b": bid, "id": iid, "key": key, "n": n, "x": x, "p": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)]})

func _put_in(bid: int, iid: int, key: String, n: int, x: Dictionary, pos: Vector3) -> void:
	if loot.items.has(iid):
		return
	if boxes.has(bid):
		_put_entry(bid, iid, key, n, x, pos)
		(boxes[bid].ids as Array).append(iid)
		boxes[bid].empty_t = -1.0
	else:
		loot.add_id(iid, key, n, pos + Vector3(randf_range(-0.4, 0.4), 0.02, randf_range(-0.4, 0.4)), randf() * TAU, x)
	_changed()

## alguém já pegou algo da caixa: a luz apaga (em todos, porque a resposta da autoridade chega em todos)
func _touch(bid: int) -> void:
	if not boxes.has(bid) or bool(boxes[bid].touched):
		return
	boxes[bid].touched = true
	ADC.colisao_tampas(boxes[bid].get("col"))      # airdrop: as tampas abertas também são sólidas (mesmo longe do modelo)
	var nd = boxes[bid].node
	if nd and is_instance_valid(nd) and (nd as Node).has_meta("beam"):
		((nd as Node).get_meta("beam") as Node3D).visible = false
	if nd and is_instance_valid(nd) and (nd as Node).has_meta("crate"):
		ADC.abrir((nd as Node).get_meta("crate") as Node3D)     # airdrop: as tampas abrem (em todos que veem a caixa)

func _drop_entry(iid: int) -> void:
	var it: Dictionary = loot.items.get(iid, {})
	if it.is_empty():
		return
	loot.items.erase(iid)
	var bid := int(it.get("box", -1))
	if boxes.has(bid):
		(boxes[bid].ids as Array).erase(iid)

func remove_box(bid: int) -> void:
	if not boxes.has(bid):
		return
	var b: Dictionary = boxes[bid]
	for iid in b.ids:
		loot.items.erase(iid)
	var col = b.get("col")
	if b.node and is_instance_valid(b.node):
		if col != null and is_instance_valid(col) and (b.node as Node).has_meta("crate") and (b.node as Node).is_inside_tree():
			_vazia(b.node as Node3D, col as Node3D)       # airdrop: fica aberto e vazio um tempo, depois afunda
			col = null
		else:
			(b.node as Node).queue_free()
	if col != null and is_instance_valid(col):
		(col as Node).queue_free()
	boxes.erase(bid)
	_changed()

## a caixa do airdrop esvaziou (ou passou do tempo): sai da lista, mas o modelo fica aberto no chão AIR_VAZIA s, sólido,
## e depois afunda no chão e some (a colisão vai junto com o nó: se a partida acabar antes, sai tudo junto)
func _vazia(nd: Node3D, col: Node3D) -> void:
	var cr = nd.get_meta("crate") if nd.has_meta("crate") else null
	if cr is Node3D:
		ADC.abrir(cr as Node3D, false)
	ADC.colisao_tampas(col)
	if nd.has_meta("beam"):
		(nd.get_meta("beam") as Node3D).visible = false
	col.reparent(nd)
	var tw := nd.create_tween()
	tw.tween_interval(AIR_VAZIA)
	tw.tween_callback(col.queue_free)
	tw.tween_property(nd, "position:y", nd.position.y - 1.25, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(nd.queue_free)

# ---------------- rede (match_net.gd manda para cá) ----------------
func net_event(d: Dictionary) -> void:
	match String(d.get("k", "")):
		"box":
			var p: Array = d.p
			_make(int(d.b), String(d.get("nm", "")), Vector3(p[0], p[1], p[2]), float(d.get("r", 0.0)), d.get("it", []))
		"btq":
			if is_auth():
				_serve(String(d.get("from", "")), int(d.id), int(d.n), int(d.get("s", -1)))
		"bt":
			_granted(d)
		"bp":
			var p2: Array = d.p
			_put_in(int(d.b), int(d.id), String(d.key), int(d.n), d.get("x", {}), Vector3(p2[0], p2[1], p2[2]))
		"bx":
			remove_box(int(d.b))

# ---------------- todo quadro ----------------
## o modelo da caixa é carregado na entrada da partida: carregar na hora da primeira morte travava o jogo
func aplicar_dist() -> void:
	show_r = DIST.objeto(DIST.CAIXA)

func _ready() -> void:
	add_to_group("dz_dist")
	aplicar_dist()
	if _scene == null:
		_scene = load(MODEL)
	_beam_mat()
	_beam_mesh()

func _process_dz(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.25
	var now := Time.get_ticks_msec()
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else Vector3.ZERO
	var made := 0
	for bid in boxes.keys():
		var b: Dictionary = boxes[bid]
		var age := float(now - int(b.t0)) / 1000.0
		var empty := (b.ids as Array).is_empty()
		if empty and float(b.empty_t) < 0.0:
			b.empty_t = age
		# vazia ou passou do tempo: a autoridade tira de todos (os outros também tiram, um pouco depois, se o aviso não chegar)
		var late := 0.0 if is_auth() else 6.0
		if (empty and age - float(b.empty_t) > EMPTY_GRACE + late) or age > TTL + late:
			if is_auth() and net:
				net.box_ev({"k": "bx", "b": int(bid)})
			remove_box(int(bid))
			continue
		var d := (b.pos as Vector3).distance_to(cp)
		var sr := SHOW_AIR if String(b.nm) == AIR else show_r
		if d < sr and b.node == null:
			if made < 1:
				b.node = _node(b)      # uma caixa nova por quadro (várias de uma vez travavam o quadro)
				made += 1
			else:
				_t = 0.0               # faltou alguma: continua no próximo quadro
		elif d > sr + 20.0 and b.node != null:
			(b.node as Node).queue_free()
			b.node = null
			b.erase("assentada")
		elif d < 150.0 and b.node != null and not bool(b.get("assentada", false)) and is_instance_valid(b.node):
			_assentar(b, b.node as Node3D)
	for iid in pending.keys():
		if now - int(pending[iid]) > PENDING_MAX:
			pending.erase(iid)

## o modelo: caixa militar + faixa de luz fraca subindo enquanto ninguém pegou nada (sem nome em cima)
func _node(b: Dictionary) -> Node3D:
	if _scene == null:
		_scene = load(MODEL)
	var root := Node3D.new()
	add_child(root)
	root.global_transform = Transform3D(Basis(Vector3.UP, float(b.rot)), b.pos)
	var air := String(b.nm) == AIR
	if air:
		var cr := ADC.montar(bool(b.get("touched", false)))      # a caixa do drop (já aberta se alguém mexeu)
		root.add_child(cr)
		root.set_meta("crate", cr)
		_assentar(b, root)
		# sem a faixa de luz: o airdrop já tem a fumaça vermelha e a luz piscando (a faixa lavava as tampas de amarelo)
		return root
	else:
		var m: Node3D = _scene.instantiate()
		m.scale = Vector3.ONE * SCALE
		m.position.y = 0.33 * SCALE
		root.add_child(m)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# faixa de luz (só cor, sem luz de verdade: leve no celular)
	var beam := MeshInstance3D.new()
	beam.mesh = _beam_mesh()
	beam.position.y = (ADC.TAM.y if air else 0.6) + 3.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.material_override = _beam_mat()
	root.add_child(beam)
	root.set_meta("beam", beam)
	beam.visible = not bool(b.get("touched", false))
	return root

## airdrop no morro: a caixa deita na rampa (a mesma conta do pouso, supply.gd). O terreno longe pode ainda não ter
## colisão: sem chão nos 4 cantos fica nivelada e _process_dz tenta de novo quando a câmera chega mais perto
func _assentar(b: Dictionary, root: Node3D) -> void:
	if bool(b.get("assentada", false)) or not root.has_meta("crate"):
		return
	var ex: Array = []
	if player:
		ex.append(player.get_rid())
	var col = b.get("col")
	if col != null and is_instance_valid(col):
		ex.append((col as CollisionObject3D).get_rid())
	var n := ADC.chao_normal(get_world_3d().direct_space_state, b.pos, float(b.rot), ex)
	if n == Vector3.ZERO:
		return
	b["assentada"] = true
	var cr := root.get_meta("crate") as Node3D
	var nl := root.global_basis.inverse() * n
	cr.basis = Basis(Quaternion(Vector3.UP, nl.normalized())) if nl.angle_to(Vector3.UP) > 0.004 else Basis.IDENTITY
	if col != null and is_instance_valid(col) and (col as Node).get_parent() == self:
		(col as Node3D).global_transform = cr.global_transform      # a colisão deita junto (topo e lados iguais ao modelo)

## o cilindro da faixa de luz: o mesmo para todas as caixas (ninguém muda depois de pronto; antes cada caixa que
## aparecia montava o seu)
static var _beam_cy: CylinderMesh
static func _beam_mesh() -> CylinderMesh:
	if _beam_cy == null:
		_beam_cy = CylinderMesh.new()
		_beam_cy.top_radius = 0.16
		_beam_cy.bottom_radius = 0.24
		_beam_cy.height = 7.0
		_beam_cy.radial_segments = 12
		_beam_cy.rings = 1
		_beam_cy.cap_top = false
		_beam_cy.cap_bottom = false
	return _beam_cy

## um material só para todas as faixas de luz: criar um shader novo por caixa obrigava o celular a
## compilar o shader de novo a cada caixa que aparecia (travada na hora que alguém morria)
static var _beam: ShaderMaterial
static func _beam_mat() -> ShaderMaterial:
	if _beam == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never;\nvarying float hy;\nvoid vertex() { hy = VERTEX.y / 7.0 + 0.5; }\nvoid fragment() {\n\tfloat f = (1.0 - hy) * (1.0 - hy) * 0.4;\n\tfloat edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);\n\tALBEDO = vec3(1.0, 0.72, 0.2);\n\tALPHA = f * (0.35 + 0.65 * (1.0 - edge));\n}\n"
		_beam = ShaderMaterial.new()
		_beam.shader = sh
	return _beam

func _changed() -> void:
	if on_change.is_valid():
		on_change.call()

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("caixas", t0)

# ---------------- volta para a partida (match_net "vq" / "vsy", partida_viva.gd) ----------------
## as caixas como estão aqui: [id, nome, x, y, z, giro, idade (s), já mexeram, [[item, chave, n, extra], ...]]
func net_snapshot() -> Array:
	var out := []
	var now := Time.get_ticks_msec()
	for bid in boxes:
		var b: Dictionary = boxes[bid]
		var its := []
		for iid in b.ids:
			var it: Dictionary = loot.items.get(iid, {})
			if it.is_empty():
				continue
			var x := {}
			for k in ["mag", "att", "hp"]:
				if it.has(k):
					x[k] = it[k]
			its.append([int(iid), String(it.key), int(it.n), x])
		var p: Vector3 = b.pos
		out.append([int(bid), String(b.nm), snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01),
			snappedf(float(b.rot), 0.01), int((now - int(b.t0)) / 1000), bool(b.touched), its])
	return out

## quem voltou: as caixas ficam iguais às de quem roda os bots (cria as que faltam, acerta os itens, tira as que não
## existem mais). vivas/mortas: caixas que chegaram ou sumiram ao vivo depois do pedido (valem mais que o pacote)
func net_restore(list: Array, vivas: Dictionary, mortas: Dictionary) -> void:
	var seen := {}
	var now := Time.get_ticks_msec()
	for e in list:
		if not (e is Array) or (e as Array).size() < 9 or not (e[8] is Array):
			continue
		var bid := int(e[0])
		seen[bid] = true
		if mortas.has(bid):
			continue
		var pos := Vector3(float(e[2]), float(e[3]), float(e[4]))
		var its := []
		for q in e[8]:
			if q is Array and (q as Array).size() >= 3:
				var x: Dictionary = q[3] if (q as Array).size() > 3 and q[3] is Dictionary else {}
				if x.has("mag"):
					x["mag"] = int(x.mag)
				its.append([int(q[0]), String(q[1]), int(q[2]), x])
		if not boxes.has(bid):
			if its.is_empty():
				continue
			_make(bid, String(e[1]), pos, float(e[5]), its)
		else:
			var want := {}
			for q in its:
				want[int(q[0])] = q
			for iid in (boxes[bid].ids as Array).duplicate():
				if not want.has(int(iid)):
					_drop_entry(int(iid))
			for iid in want:
				var q: Array = want[iid]
				if loot.items.has(iid):
					(loot.items[iid] as Dictionary)["n"] = int(q[2])
				else:
					_put_in(bid, int(iid), String(q[1]), int(q[2]), q[3], pos)
		if boxes.has(bid):
			boxes[bid].t0 = now - int(e[6]) * 1000
			if bool(e[7]):
				_touch(bid)
	for bid in boxes.keys():
		if not seen.has(bid) and not vivas.has(bid):
			remove_box(int(bid))
	_changed()
