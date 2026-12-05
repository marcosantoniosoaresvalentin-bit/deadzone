## CAIXA DE LOOT: quando alguém morre de vez (não quando só cai), o corpo some e no lugar fica uma caixa
## militar com tudo o que ele carregava — armas (com as balas do pente e os acessórios encaixados), munição de cada
## calibre, kits, bebidas, granadas, acessórios soltos, capacete e colete (com a condição) e a mochila.
##
## Os itens da caixa são entradas do loot (loot.gd) marcadas com "box": a mesma função de pegar do jogador
## (player.receive) serve para o chão e para a caixa. Elas não ficam soltas no chão: só aparecem na tela da caixa.
##
## Partida online (match_net.gd): quem roda os bots é a autoridade da caixa. Retirar um item é um pedido para ela;
## ela desconta a quantidade e avisa todo mundo (quanto sobrou e quem levou). Dois pedidos ao mesmo tempo nunca
## levam mais do que tinha. Sozinho (sem rede) este aparelho é a autoridade.
## A caixa some quando fica vazia ou quando passa o tempo dela (TTL).
extends Node3D

const DZItems = preload("res://scripts/items.gd")
const MODEL := "res://assets/items/lootbox.glb"
const TTL := 300.0              # segundos que a caixa fica no mapa (ajuste aqui)
const REACH := 2.6              # distância para aparecer o botão ABRIR CAIXA
const KEEP_OPEN := 3.6          # andou mais que isso com a caixa aberta: fecha
const SHOW := 140.0             # desenha a caixa até essa distância da câmera
const EMPTY_GRACE := 1.2        # caixa vazia some depois disso (dá tempo da troca devolver a arma antiga)
const PENDING_MAX := 2500       # pedido sem resposta (quem roda a caixa caiu): libera o item na tela (ms)
const SCALE := 0.92

var loot                        # loot.gd
var player                      # o jogador deste aparelho
var net                         # match_net.gd (null = sem rede)
var boxes := {}                 # id -> {pos, rot, nm, ids: [], node, t0, empty_t}
var pending := {}               # id do item -> quando pedi (ms)
var on_change: Callable         # alguma caixa mudou (a tela da caixa se redesenha)
var _scene: PackedScene
var _t := 0.0

# ---------------- criar ----------------
## morreu: põe a caixa no chão com o que tinha. entries = [{key, n, x: {mag, att, hp}}]. Devolve o id da caixa.
func spawn(nm: String, at: Vector3, entries: Array) -> int:
	if loot == null or entries.is_empty():
		return -1
	var bid: int = loot.next_id
	loot.next_id += 1
	var rot := randf() * TAU
	var pos := _place(at, rot)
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
func _place(at: Vector3, rot: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var ex: Array = []
	if player:
		ex.append(player.get_rid())
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.62, 0.55, 0.92) * SCALE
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
		sq.transform = Transform3D(Basis(Vector3.UP, rot), g + Vector3(0, 0.33 * SCALE + 0.04, 0))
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
	boxes[bid] = {"pos": pos, "rot": rot, "nm": nm, "ids": ids, "node": null, "t0": Time.get_ticks_msec(), "empty_t": -1.0}
	_changed()

func _put_entry(bid: int, iid: int, key: String, n: int, x: Dictionary, pos: Vector3) -> void:
	var it := {"key": key, "n": n, "pos": pos, "rot": 0.0, "node": null, "box": bid}
	for k in x:
		it[k] = x[k]
	loot.items[iid] = it           # fora da grade do chão: não aparece solto nem é pego sozinho

# ---------------- consultar ----------------
func is_auth() -> bool:
	return net == null or bool(net.is_host)

## caixa mais perto (ou -1)
func near(p: Vector3, r := REACH) -> int:
	var best := -1
	var bd := r
	for bid in boxes:
		var b: Dictionary = boxes[bid]
		if (b.ids as Array).is_empty():
			continue
		var q: Vector3 = b.pos
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < bd and absf(q.y - p.y) < 1.8:
			bd = d
			best = int(bid)
	return best

func dist(bid: int, p: Vector3) -> float:
	if not boxes.has(bid):
		return INF
	var q: Vector3 = boxes[bid].pos
	return Vector2(q.x - p.x, q.z - p.z).length() + maxf(0.0, absf(q.y - p.y) - 1.8)

## itens da caixa na ordem da tela: armas, munição, acessórios, kits, bebidas, granadas, capacete, colete, mochila, resto
const ORDER := {"w": 0, "ammo": 1, "att": 2, "heal": 3, "boost": 4, "throw": 5, "helmet": 6, "vest": 7, "bag": 8}
func contents(bid: int) -> Array:
	if not boxes.has(bid):
		return []
	var L: Array = (boxes[bid].ids as Array).filter(func(i): return loot.items.has(i))
	L.sort_custom(func(a, b): return _rank(a) < _rank(b))
	return L

func _rank(iid: int) -> int:
	var k := String(loot.items[iid].key)
	var c := "w" if DZItems.WEAPONS.has(k) else ("ammo" if k.begins_with("ammo:") else String(DZItems.ITEMS.get(k, {}).get("type", "")))
	return int(ORDER.get(c, 9)) * 1000000 + (iid % 1000000)

func name_of(bid: int) -> String:
	return String(boxes[bid].nm) if boxes.has(bid) else ""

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

## pedido de retirada (o botão Pegar, arrastar para a arma/mochila, Pegar tudo). n < 0 = o máximo que couber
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

## pegar tudo o que couber (armas só em lugar vazio; capacete/colete/mochila só se for melhor ou se não tiver)
func take_all(bid: int) -> int:
	var inv = player.inv
	var room: float = inv.room()
	var free := [inv.slots[0] == null, inv.slots[1] == null, inv.slots[2] == null]
	var asked := 0
	for iid in contents(bid):
		var it: Dictionary = loot.items[iid]
		var k := String(it.key)
		if DZItems.WEAPONS.has(k):
			var pistol: bool = DZItems.WEAPONS[k].kind == "pistol"
			var s := -1
			if pistol and free[2]:
				s = 2
			elif not pistol:
				s = 0 if free[0] else (1 if free[1] else -1)
			if s >= 0 and request(iid, s):
				free[s] = false
				asked += 1
			continue
		var tp := "ammo" if k.begins_with("ammo:") else String(DZItems.ITEMS.get(k, {}).get("type", ""))
		if tp in ["helmet", "vest", "bag"]:
			var lv := int(DZItems.ITEMS[k].lv)
			var have := 0
			if tp == "helmet" and inv.helmet != "":
				have = int(DZItems.ITEMS[inv.helmet].lv)
			elif tp == "vest" and inv.vest != "":
				have = int(DZItems.ITEMS[inv.vest].lv)
			elif tp == "bag":
				have = int(inv.bag)
			if lv > have and request(iid):
				asked += 1
				if tp == "bag":
					room += DZItems.BAG_CAP[lv] - DZItems.BAG_CAP[have]
			continue
		# o espaço vai acabando conforme os pedidos (a resposta chega depois): conta aqui
		var sz := DZItems.AMMO_SIZE if tp == "ammo" else DZItems.size_of(k)
		var n := int(it.n) if sz <= 0.0 else mini(int(it.n), int(floor((room + 0.001) / sz)))
		if n > 0 and request(iid, -1, n):
			room -= sz * n
			asked += 1
	return asked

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
	if b.node and is_instance_valid(b.node):
		(b.node as Node).queue_free()
	boxes.erase(bid)
	_changed()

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
func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.25
	var now := Time.get_ticks_msec()
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else Vector3.ZERO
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
		if d < SHOW and b.node == null:
			b.node = _node(b)
		elif d > SHOW + 20.0 and b.node != null:
			(b.node as Node).queue_free()
			b.node = null
	for iid in pending.keys():
		if now - int(pending[iid]) > PENDING_MAX:
			pending.erase(iid)

## o modelo: caixa militar + faixa de luz fraca subindo (vê de longe que tem loot ali) + nome de quem era
func _node(b: Dictionary) -> Node3D:
	if _scene == null:
		_scene = load(MODEL)
	var root := Node3D.new()
	add_child(root)
	root.global_transform = Transform3D(Basis(Vector3.UP, float(b.rot)), b.pos)
	var m: Node3D = _scene.instantiate()
	m.scale = Vector3.ONE * SCALE
	m.position.y = 0.33 * SCALE
	root.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# faixa de luz (só cor, sem luz de verdade: leve no celular)
	var beam := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.16
	cy.bottom_radius = 0.24
	cy.height = 7.0
	cy.radial_segments = 12
	cy.rings = 1
	cy.cap_top = false
	cy.cap_bottom = false
	beam.mesh = cy
	beam.position.y = 0.6 + 3.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never;\nvarying float hy;\nvoid vertex() { hy = VERTEX.y / 7.0 + 0.5; }\nvoid fragment() {\n\tfloat f = (1.0 - hy) * (1.0 - hy) * 0.4;\n\tfloat edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);\n\tALBEDO = vec3(1.0, 0.72, 0.2);\n\tALPHA = f * (0.35 + 0.65 * (1.0 - edge));\n}\n"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	beam.material_override = mat
	root.add_child(beam)
	var lb := Label3D.new()
	lb.text = String(b.nm)
	lb.font_size = 40
	lb.pixel_size = 0.004
	lb.outline_size = 10
	lb.modulate = Color(1, 0.85, 0.45)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = false
	lb.position.y = 1.05
	lb.visibility_range_end = 22.0
	if Game.font_title:
		lb.font = Game.font_title
	root.add_child(lb)
	return root

func _changed() -> void:
	if on_change.is_valid():
		on_change.call()
