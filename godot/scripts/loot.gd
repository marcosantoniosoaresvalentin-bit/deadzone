## Loot no chão: armas, munição, kits, bebidas, granadas, capacetes, coletes, mochilas, acessórios, galões, pneus e escudos
## espalhados pelos pisos de casas e prédios (4.835 pontos medidos no mapa, só onde tem teto em cima). Cada partida sorteia o que
## nasce em cada ponto (nem todo ponto tem algo; arma sempre vem com munição do calibre dela do lado).
## Só os itens perto do jogador viram objetos 3D (o resto fica só nos dados): leve no celular.
## DISTÂNCIAS (scripts/distancias.gd, LOOT_*): longe o item nem existe como objeto; entra numa distância média (conforme a
## qualidade) já com o modelo leve, que vai melhorando sozinho chegando perto (níveis feitos por tools/loot_lod.gd) até o
## modelo original de perto. Andando ou dirigindo, o que está à frente entra antes (como se você já estivesse um pouco
## adiante), poucos por quadro e os mais perto primeiro: nada "nasce" na cara do jogador e nunca entra uma leva de uma vez.
extends Node3D

const DZItems = preload("res://scripts/items.gd")
const DZModels = preload("res://scripts/models.gd")
const MONEY = preload("res://scripts/money_bag.gd")
const D = preload("res://scripts/distancias.gd")
const CELL := 24.0
var show_r := 55.0       # vira objeto 3D (D.LOOT_APARECE)
var hide_r := 70.0       # some (com a margem: não fica piscando na fronteira)
var orig_r := 6.0        # modelo original sempre (D.LOOT_ORIGINAL)

var items := {}          # id -> {"key", "n", "pos", "rot", "node", "mag", "att"}
var grid := {}           # célula -> [ids]
var next_id := 1
var on_add: Callable      # partida online: item novo no chão (vai para os outros)
var on_take: Callable     # partida online: item saiu do chão (some para os outros)
var player: Node3D
var _t := 0.0
var shown := {}          # ids com objeto 3D agora
var _vis_ids: Array = []  # fila da checagem "a câmera enxerga?"
var _vis_i := 0
var _w_total := 0.0
var _w_azul := 0.0
var azul = null           # zona azul da partida (zona_azul.gd), posta pelo main.gd antes do setup
## criar dezenas de objetos 3D de uma vez (pousar numa cidade) travava o quadro: os itens que entram no raio vão para
## uma fila (os mais perto primeiro) e saem poucos por quadro; os que somem de longe ficam guardados para reaproveitar
var _pend: Array = []        # [distância, id], o mais perto no fim
var _pool: Array = []        # objetos 3D de itens que sumiram (escondidos, prontos para outro item)
var _ocultos := {}           # id -> true: atrás de parede agora (conferidos de novo bem mais vezes)
var _quase := {}             # id -> true: deu atrás da parede uma vez (mais uma e esconde)
var _perto := {}             # id -> true: está com o modelo original (perto do jogador)
var _oc_ids: Array = []
var _oc_i := 0
var _rq: PhysicsRayQueryParameters3D   # a consulta dos raios da oclusão (uma só, reaproveitada a cada quadro)
var _rq_rid := RID()
var _volta_cam := Transform3D()        # câmera no começo da última volta nos itens à mostra
var _volta_ms := -100000
## o que decide se um item continua atrás da parede: a câmera (lugar, giro, zoom), o item (parado) e a colisão do
## cenário. Sem nada disso mudar a resposta é a mesma, então a volta nos escondidos não precisa emendar uma na outra
var _oc_cam := Transform3D()           # câmera (com deslocamento) na última mudança vista
var _oc_cp := Vector3.INF              # de onde saem os raios (câmera) na última mudança vista
var _oc_pj := Projection()             # zoom/proporção da câmera na última mudança vista
var _oc_cam_id := 0
var _oc_vp := -1                       # mudanças de colisão das portas já vistas (doors.ver)
var _oc_vc := -1                       # cactos quebrados já vistos
var _oc_ve := -1                       # mudanças dos escudos já vistas (shield.gd ver, se tiver)
var _oc_mud := -100000                 # ms: última mudança de câmera, zoom ou colisão que pode mexer num escondido
var _oc_volta := -100000               # ms: começo da última volta nos escondidos
const ESCUDO_R := 3.5                  # do pé do escudo de campo até o pedaço mais longe dele (placas abertas: ~3,1 m)
var _last_p := Vector3.INF   # posição na última varredura (velocidade para adiantar o que está à frente)
var _vel := Vector3.ZERO

func _ready() -> void:
	add_to_group("dz_dist")
	aplicar_dist()

## distâncias da qualidade atual (distancias.gd): no começo e quando a qualidade muda
func aplicar_dist() -> void:
	show_r = D.por_q(D.LOOT_APARECE)
	hide_r = show_r + D.LOOT_MARGEM
	orig_r = D.por_q(D.LOOT_ORIGINAL)
	_t = 0.0

## sem o loot do mapa (campo de treino: os itens ficam nas mesas)
func setup_empty(p: Node3D) -> void:
	player = p
	_warm_all()

const PERFIL = preload("res://scripts/mapa_perfil.gd")
func setup(p: Node3D, seed := -1) -> void:
	player = p
	var res: Resource = load(PERFIL.pasta() + "loot.res")
	if res == null:
		return
	var pts: PackedFloat32Array = res.get_meta("pts", PackedFloat32Array())
	if PERFIL.deserto():
		_posto_deserto(pts)
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	for e in DZItems.LOOT:
		_w_total += float(e[1])
	for e in DZItems.LOOT_AZUL:
		_w_azul += float(e[1])
	# zona azul (zona_azul.gd): os pontos dentro dela têm sorteio próprio (todo ponto tem item, mais coisas e melhores);
	# o resto do mapa sai igual ao de antes com a mesma semente
	var ra := RandomNumberGenerator.new()
	var dentro: Array = []
	if azul != null and azul.centro != Vector2.INF:
		ra.seed = int(azul.semente) + 3
	for i in range(0, pts.size(), 3):
		var q := Vector3(pts[i], pts[i + 1], pts[i + 2])
		if azul != null and azul.dentro(q):
			dentro.append(q)
			_spot_azul(q, ra)
			continue
		if rng.randf() > 0.95:
			continue
		_spot(q, rng)
	# nível 3 garantido mesmo num lugar pequeno
	if not dentro.is_empty():
		for key in azul.garantidos():
			var g: Vector3 = dentro[ra.randi() % dentro.size()]
			add(String(key), 1, g + Vector3(ra.randf_range(-0.8, 0.8), 0, ra.randf_range(-0.8, 0.8)), ra.randf() * TAU)
	_posto(rng)
	_warm_all()

## posto de gasolina (o "Posto" do mapa): sempre um galão perto das bombas e outro dentro da loja
## de conveniência, às vezes mais um nas bombas; quase sempre um pneu na loja e às vezes outro nas bombas.
## No resto do mapa o galão e o pneu são raros (DZItems.LOOT) e alguns carros estacionados têm um galão do lado
## (vehicles.gd)
const POSTO_BOMBAS := [Vector3(415.5, 22.62, -84.4), Vector3(415.5, 22.62, -81.6), Vector3(411.7, 22.62, -84.6), Vector3(419.3, 22.62, -81.4)]
const POSTO_LOJA := [Vector3(424.2, 22.62, -73.0), Vector3(427.2, 22.62, -75.5), Vector3(424.4, 22.62, -77.2)]
var _bombas: Array = POSTO_BOMBAS
var _loja: Array = POSTO_LOJA
## Posto Miragem (Deserto): os pontos de loot que caem embaixo da cobertura das bombas e dentro da loja de
## conveniência (mapa_perfil.gd) viram os lugares do galão e do pneu
func _posto_deserto(pts: PackedFloat32Array) -> void:
	var rb: Array = PERFIL.POSTO_BOMBAS_DESERTO
	var rl: Array = PERFIL.POSTO_LOJA_DESERTO
	var b: Array = []
	var l: Array = []
	for i in range(0, pts.size(), 3):
		var x := pts[i]
		var z := pts[i + 2]
		var q := Vector3(x, pts[i + 1], z)
		if x >= float(rb[0]) and x <= float(rb[2]) and z >= float(rb[1]) and z <= float(rb[3]):
			b.append(q)
		elif x >= float(rl[0]) and x <= float(rl[2]) and z >= float(rl[1]) and z <= float(rl[3]):
			l.append(q)
	_bombas = b
	_loja = l

func _posto(rng: RandomNumberGenerator) -> void:
	if _bombas.size() < 2 or _loja.size() < 2:
		return
	var bi := rng.randi() % _bombas.size()
	add("galao", 1, _bombas[bi], rng.randf() * TAU)
	var li := rng.randi() % _loja.size()
	add("galao", 1, _loja[li], rng.randf() * TAU)
	var usadas := [bi]
	if rng.randf() < 0.5:
		var b2: int = (bi + 1 + rng.randi() % (_bombas.size() - 1)) % _bombas.size()
		add("galao", 1, _bombas[b2], rng.randf() * TAU)
		usadas.append(b2)
	# pneu do carro: no resto do mapa é bem raro (DZItems.LOOT); aqui quase sempre tem um na loja e às vezes outro
	# nas bombas (a lojinha do mapa sempre vende)
	if rng.randf() < 0.8:
		add("pneu", 1, _loja[(li + 1 + rng.randi() % (_loja.size() - 1)) % _loja.size()], rng.randf() * TAU)
	if rng.randf() < 0.35:
		var livres: Array = range(_bombas.size()).filter(func(i): return not usadas.has(i))
		if not livres.is_empty():
			add("pneu", 1, _bombas[int(livres[rng.randi() % livres.size()])], rng.randf() * TAU)

func _roll(rng: RandomNumberGenerator) -> String:
	var r := rng.randf() * _w_total
	for e in DZItems.LOOT:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return "bandagem"

func _roll_azul(rng: RandomNumberGenerator) -> String:
	var r := rng.randf() * _w_azul
	for e in DZItems.LOOT_AZUL:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return "socorros"

## quantas moedas vêm num saco (cada saco é diferente)
static func money_amount(rng: RandomNumberGenerator) -> int:
	var tot := 0.0
	for e in DZItems.MONEY_BAGS:
		tot += float(e[2])
	var r := rng.randf() * tot
	for e in DZItems.MONEY_BAGS:
		r -= float(e[2])
		if r <= 0.0:
			return rng.randi_range(int(e[0]), int(e[1]))
	return 20

## um ponto de loot: 1 a 3 coisas espalhadas em volta
func _spot(p: Vector3, rng: RandomNumberGenerator) -> void:
	if rng.randf() < DZItems.MONEY_CHANCE:
		add("moedas", money_amount(rng), p + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)), rng.randf() * TAU)
	var rolls := 1 + (1 if rng.randf() < 0.45 else 0)
	for k in rolls:
		var t := _roll(rng)
		var off := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) if k > 0 else Vector3.ZERO
		_drop(t, p + off, rng)

## ponto de loot dentro da zona azul: sempre tem item, 2 ou 3 coisas da tabela boa (DZItems.LOOT_AZUL), mais
## dinheiro e arma com 2 caixas de munição
func _spot_azul(p: Vector3, rng: RandomNumberGenerator) -> void:
	if rng.randf() < DZItems.MONEY_CHANCE_AZUL:
		add("moedas", money_amount(rng), p + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)), rng.randf() * TAU)
	var rolls := 2 + (1 if rng.randf() < 0.4 else 0)
	for k in rolls:
		var t := _roll_azul(rng)
		var off := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)) if k > 0 else Vector3.ZERO
		_drop(t, p + off, rng, true)

## um item sorteado no chão (arma vem com munição dela; "ammo" é uma caixa de um calibre qualquer).
## Snipers .50 (DZItems.SNIPER_DROP) nunca saem no chão: são só do airdrop do pager
func _drop(t: String, at: Vector3, rng: RandomNumberGenerator, bom := false) -> void:
	if t.begins_with("w:"):
		var L := DZItems.weapons_loot(t.substr(2))
		var w: String = L[rng.randi() % L.size()]
		add(w, 1, at, rng.randf() * TAU)
		var cal: String = DZItems.WEAPONS[w].cal
		var nb := 2 if bom else 1 + (1 if rng.randf() < 0.55 else 0)
		for j in nb:
			add("ammo:" + cal, int(DZItems.CAL[cal].box), at + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(0.3, 0.7) * (1 if j == 0 else -1)), rng.randf() * TAU)
	elif t == "ammo":
		var cals := DZItems.CAL.keys()
		var c: String = cals[rng.randi() % cals.size()]
		add("ammo:" + c, int(DZItems.CAL[c].box), at, rng.randf() * TAU)
	else:
		var n := 1
		if t == "bandagem":
			n = 5
		add(t, n, at, rng.randf() * TAU)

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

## põe um item no chão (n = quantidade; armas guardam as balas do pente e os acessórios)
func add(key: String, n: int, pos: Vector3, rot := 0.0, extra := {}) -> int:
	var id := next_id
	next_id += 1
	_put(id, key, n, pos, rot, extra)
	if on_add.is_valid():
		on_add.call(id, items[id])
	return id

## item que veio de outro jogador (mesmo número em todos)
func add_id(id: int, key: String, n: int, pos: Vector3, rot := 0.0, extra := {}) -> void:
	if not items.has(id):
		_put(id, key, n, pos, rot, extra)

func remove_silent(id: int) -> void:
	var cb := on_take
	on_take = Callable()
	remove(id)
	on_take = cb

func _put(id: int, key: String, n: int, pos: Vector3, rot: float, extra: Dictionary) -> int:
	var it := {"key": key, "n": n, "pos": pos, "rot": rot, "node": null}
	for k in extra:
		it[k] = extra[k]
	items[id] = it
	var c := _cell(pos)
	if not grid.has(c):
		grid[c] = []
	(grid[c] as Array).append(id)
	if player and player.global_position.distance_to(pos) < show_r:
		_show(id)
	return id

func remove(id: int) -> Dictionary:
	if not items.has(id):
		return {}
	if on_take.is_valid():
		on_take.call(id)
	var it: Dictionary = items[id]
	items.erase(id)
	shown.erase(id)
	_esquece(id)
	var c := _cell(it.pos)
	if grid.has(c):
		(grid[c] as Array).erase(id)
	if it.node and is_instance_valid(it.node):
		_drop_node(it.node)
	return it

func _esquece(id) -> void:
	_ocultos.erase(id)
	_quase.erase(id)
	_perto.erase(id)

## objeto 3D que saiu: guarda (escondido) para o próximo item; o saco de moedas é outro tipo e vai embora
func _drop_node(nd: Node) -> void:
	if nd is MeshInstance3D and _pool.size() < 96:
		(nd as MeshInstance3D).visible = false
		_pool.append(nd)
	else:
		nd.queue_free()

## itens perto de um ponto (mesmo andar e à vista: parede, piso e porta fechada no meio escondem),
## do mais perto para o mais longe
func nearby(p: Vector3, r := 2.4, los := true) -> Array:
	var out := []
	var c := _cell(p)
	# só as células que o raio toca (nunca além das 3x3 de antes; 1 cm de folga para o arredondamento): a coleta
	# automática e a lista do HUD perguntam várias vezes por segundo e antes liam os ~70 itens das 9 células
	var x0 := maxi(c.x - 1, floori((p.x - r - 0.01) / CELL))
	var x1 := mini(c.x + 1, floori((p.x + r + 0.01) / CELL))
	var z0 := maxi(c.y - 1, floori((p.z - r - 0.01) / CELL))
	var z1 := mini(c.y + 1, floori((p.z + r + 0.01) / CELL))
	for gx in range(x0, x1 + 1):
		for gz in range(z0, z1 + 1):
			var cc := Vector2i(gx, gz)
			if not grid.has(cc):
				continue
			for id in grid[cc]:
				var it: Dictionary = items[id]
				var q: Vector3 = it.pos
				if absf(q.y - p.y) < 1.5 and Vector2(q.x - p.x, q.z - p.z).length() < r:
					if los and not _seen(p, q):
						continue
					out.append(id)
	out.sort_custom(func(a, b): return (items[a].pos as Vector3).distance_to(p) < (items[b].pos as Vector3).distance_to(p))
	return out

## linha livre do peito do jogador até o item (só cenário: paredes, pisos, tetos, portas)
func _seen(p: Vector3, q: Vector3) -> bool:
	var w := get_world_3d()
	if w == null:
		return true
	var a := p + Vector3(0, 1.1, 0)
	var b := q + Vector3(0, 0.25, 0)
	var rq := PhysicsRayQueryParameters3D.create(a, b, 1)
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	for i in 4:
		rq.exclude = ex
		var h := w.direct_space_state.intersect_ray(rq)
		if h.is_empty() or (h.position as Vector3).distance_to(b) < 0.3:
			return true
		if h.collider is StaticBody3D:
			return false
		ex.append(h.rid)          # gente e veículos não escondem o item
	return true

## a câmera enxerga o item? Atrás de parede, piso, teto ou porta fechada ele nem é desenhado (o que
## aparece na tela é igual; dentro das casas quase todo o loot fica escondido da rua e pesava muito).
## Uns itens por quadro (todos em poucos quadros); fora da tela fica ligado (virar a câmera não pisca).
## Sem item "nascendo" na frente: perto (D.LOOT_OCULTA_DE) fica sempre desenhado; só some depois de duas conferidas
## seguidas atrás da parede, aparece na primeira que enxergar, e os escondidos são conferidos bem mais vezes.
func _occlude() -> void:
	if shown.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var ss := get_world_3d().direct_space_state
	if _rq == null:
		_rq = PhysicsRayQueryParameters3D.new()
		_rq.collision_mask = 1
	var rid := (player as CollisionObject3D).get_rid() if player is CollisionObject3D else RID()
	if rid != _rq_rid:
		_rq_rid = rid
		_rq.exclude = [rid] if rid.is_valid() else []
	var rq := _rq
	# escondidos: até 16 por quadro (aparecem logo que a parede sai da frente). Com a câmera mexendo ou uma colisão
	# mudando entre ela e um escondido as voltas emendam como sempre, até uma volta inteira começar 0,25 s depois da
	# última mudança (a colisão nova entra no quadro de física seguinte); tudo parado dá a mesma resposta: uma volta a
	# cada 0,5 s (segurança)
	if not _ocultos.is_empty():
		var now := Time.get_ticks_msec()
		_mudou(cam, cp, now)
		if _oc_i >= _oc_ids.size() and (_oc_volta < _oc_mud + 250 or now - _oc_volta >= 500):
			_oc_ids = _ocultos.keys()
			_oc_i = 0
			_oc_volta = now
		var m := 16
		while m > 0 and _oc_i < _oc_ids.size():
			var oid = _oc_ids[_oc_i]
			_oc_i += 1
			m -= 1
			_confere(oid, cam, cp, ss, rq)
	if _vis_i >= _vis_ids.size():
		# volta inteira feita: com a câmera parada desde o começo dela (menos de 0,3 m e 2°) a resposta é a mesma, e a
		# próxima volta espera a câmera mexer (ou 0,5 s: uma porta que abriu, alguém que largou um item)
		var ct := cam.global_transform
		var now := Time.get_ticks_msec()
		if now - _volta_ms < 500 and ct.origin.distance_squared_to(_volta_cam.origin) < 0.09 \
				and ct.basis.z.dot(_volta_cam.basis.z) > 0.99939:
			return
		_volta_cam = ct
		_volta_ms = now
		_vis_ids = shown.keys()
		_vis_i = 0
	var n := clampi(_vis_ids.size() / 12 + 1, 8, 32)
	while n > 0 and _vis_i < _vis_ids.size():
		var id = _vis_ids[_vis_i]
		_vis_i += 1
		n -= 1
		if not _ocultos.has(id):
			_confere(id, cam, cp, ss, rq)

## marca a hora (_oc_mud) em que mudou o que decide se um escondido continua escondido: a câmera (qual é, lugar, giro,
## zoom) ou uma colisão do cenário que pode estar entre ela e um escondido (porta, cacto quebrado, escudo, alvo do treino)
func _mudou(cam: Camera3D, cp: Vector3, now: int) -> void:
	var ct := cam.get_camera_transform()
	var pj := cam.get_camera_projection()
	var cid := cam.get_instance_id()
	if cid != _oc_cam_id or pj != _oc_pj or cp.distance_squared_to(_oc_cp) > 0.000004 \
			or ct.origin.distance_squared_to(_oc_cam.origin) > 0.000004 \
			or ct.basis.z.dot(_oc_cam.basis.z) < 0.999999 or ct.basis.x.dot(_oc_cam.basis.x) < 0.999999:
		_oc_cam = ct
		_oc_cp = cp
		_oc_pj = pj
		_oc_cam_id = cid
		_oc_mud = now
	var pm := get_parent()
	if pm == null:
		return
	if pm.get(&"training"):
		_oc_mud = now                      # treino: alvos com colisão andam e caem
		return
	var alc := -1.0                        # até onde vão os raios (só calcula quando precisa)
	# portas: com a câmera parada há 0,25 s só conta a que pode estar entre ela e um escondido (na dúvida, conta)
	var dr = pm.get(&"doors")
	if is_instance_valid(dr):
		var v: int = int(dr.get(&"ver"))
		if v != _oc_vp:
			var perto := true
			var va = dr.get(&"ver_at")
			if now - _oc_mud >= 250 and _oc_vp >= 0 and v > _oc_vp and va is PackedVector3Array \
					and v - _oc_vp <= (va as PackedVector3Array).size():
				var pa := va as PackedVector3Array
				alc = _oc_alcance(cp)
				var r := alc + float(dr.get(&"ver_r"))
				perto = false
				for k in range(_oc_vp, v):
					if pa[k % pa.size()].distance_squared_to(cp) < r * r:
						perto = true
						break
			if perto:
				_oc_mud = now
			_oc_vp = v
	# cacto quebrado: qualquer um conta
	var ca = pm.get(&"cactos")
	if is_instance_valid(ca):
		var bn = ca.get(&"broken_n")
		if bn is int and int(bn) != _oc_vc:
			_oc_vc = int(bn)
			_oc_mud = now
	# escudos: pedaço arrancado (shield.gd ver); sem esse contador, um escudo perto dos raios conta sempre
	var sh = pm.get(&"shields")
	if is_instance_valid(sh):
		var sv = sh.get(&"ver")
		if sv is int:
			if int(sv) != _oc_ve:
				_oc_ve = int(sv)
				_oc_mud = now
		else:
			var sl = sh.get(&"list")
			if sl is Array and not (sl as Array).is_empty():
				if alc < 0.0:
					alc = _oc_alcance(cp)
				for S in sl:
					var rt = (S as Dictionary).get("root") if S is Dictionary else null
					if is_instance_valid(rt) and rt is Node3D and (rt as Node3D).global_position.distance_to(cp) < alc + ESCUDO_R:
						_oc_mud = now
						break

## até onde vão os raios da oclusão: da câmera ao item escondido (ou quase) mais longe, mais o raio mais alto (0,8 m)
func _oc_alcance(cp: Vector3) -> float:
	var r2 := 0.0
	for oid in _ocultos:
		var it = items.get(oid)
		if it is Dictionary:
			var q: Vector3 = (it as Dictionary).pos
			r2 = maxf(r2, cp.distance_squared_to(q))
	for oid in _quase:
		var it = items.get(oid)
		if it is Dictionary:
			var q: Vector3 = (it as Dictionary).pos
			r2 = maxf(r2, cp.distance_squared_to(q))
	return sqrt(r2) + 0.8

func _confere(id, cam: Camera3D, cp: Vector3, ss: PhysicsDirectSpaceState3D, rq: PhysicsRayQueryParameters3D) -> void:
	if not items.has(id):
		_esquece(id)
		return
	var it: Dictionary = items[id]
	var nd = it.node
	if nd == null or not is_instance_valid(nd):
		_esquece(id)
		return
	var q: Vector3 = it.pos
	var see := true
	if q.distance_to(cp) > D.LOOT_OCULTA_DE and cam.is_position_in_frustum(q + Vector3(0, 0.2, 0)):
		see = false
		for h in [0.15, 0.45, 0.8]:
			rq.from = cp
			rq.to = q + Vector3(0, h, 0)
			var r := ss.intersect_ray(rq)
			if r.is_empty() or (r.position as Vector3).distance_to(rq.to) < 0.35 or not (r.collider is StaticBody3D):
				see = true
				break
	if see:
		_quase.erase(id)
		_ocultos.erase(id)
		(nd as Node3D).visible = true
	elif _quase.has(id):
		_ocultos[id] = true
		(nd as Node3D).visible = false
	else:
		_quase[id] = true           # primeira vez atrás da parede: confere de novo antes de esconder

func _show(id: int) -> void:
	var it: Dictionary = items[id]
	if it.node:
		return
	var key: String = it.key
	if key == "moedas":
		var mb: Node3D = MONEY.new()
		add_child(mb)
		mb.global_transform = Transform3D(Basis(Vector3.UP, it.rot), it.pos)
		it.node = mb
		shown[id] = true
		return
	var mi: MeshInstance3D = null
	while mi == null and not _pool.is_empty():
		mi = _pool.pop_back()
		if not is_instance_valid(mi):
			mi = null
	if mi == null:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	mi.mesh = DZModels.item(key)
	# de longe o Godot usa os níveis leves do modelo (tools/loot_lod.gd); perto, o original (_lod)
	mi.lod_bias = 1.0
	_esquece(id)
	var b := Basis(Vector3.UP, it.rot)
	if DZItems.WEAPONS.has(key):
		b = b * Basis(Vector3(0, 0, 1), PI * 0.5)    # arma deitada de lado
	var a: AABB = Transform3D(b, Vector3.ZERO) * mi.mesh.get_aabb()
	mi.global_transform = Transform3D(b, it.pos - Vector3(0, a.position.y - 0.005, 0))
	mi.visible = true
	it.node = mi
	shown[id] = true

## os modelos das armas e itens são preparados no carregamento da partida (os prontos de assets/baked):
## preparar na hora que o item aparecia travava o jogo ao pousar, e preparar no avião travava o voo no celular
func _warm_all() -> void:
	for k in chaves_modelos():
		DZModels.item(String(k))
	MONEY.warm()

## modelos que a partida pode mostrar no chão: os itens espalhados e todas as armas (aquecer.gd monta os shaders deles)
func chaves_modelos() -> Array:
	var seen := {}
	for id in items:
		seen[String(items[id].key)] = true
	for k in DZItems.WEAPONS:
		seen[String(k)] = true
	seen.erase("moedas")
	return seen.keys()

## perto do jogador o modelo original (lod_bias alto segura o nível cheio); mais longe o nível que o Godot escolher
func _lod(id, it: Dictionary, d: float) -> void:
	var nd = it.node
	if not (nd is MeshInstance3D):
		return
	var perto := _perto.has(id)
	if not perto and d < orig_r:
		_perto[id] = true
		(nd as MeshInstance3D).lod_bias = 100.0
	elif perto and d > orig_r + 1.5:
		_perto.erase(id)
		(nd as MeshInstance3D).lod_bias = 1.0

func _process_dz(dt: float) -> void:
	if player == null:
		return
	_occlude()
	var k := D.LOOT_POR_QUADRO
	while k > 0 and not _pend.is_empty():
		var e: Array = _pend.pop_back()
		var pid: int = e[1]
		if items.has(pid) and items[pid].node == null:
			_show(pid)
			_lod(pid, items[pid], (items[pid].pos as Vector3).distance_to(player.global_position))
			k -= 1
	_t -= dt
	if _t > 0.0:
		return
	var passo := 0.3 - _t if _t > -1.0 else 0.3
	_t = 0.3
	var p := player.global_position
	# para onde está indo: o loot à frente entra como se o jogador já estivesse D.LOOT_ANTECIPA segundos adiante
	if _last_p != Vector3.INF and passo > 0.0:
		var v := (p - _last_p) / passo
		_vel = Vector3.ZERO if v.length() > 120.0 else _vel.lerp(v, 0.6)     # teleporte não conta
	_last_p = p
	var f := p + _vel * D.LOOT_ANTECIPA
	# longe: some (todos os que estão desenhados, não só os da vizinhança: quem andou/voou deixa para trás)
	for id in shown.keys():
		var it: Dictionary = items[id]
		var d := minf((it.pos as Vector3).distance_to(p), (it.pos as Vector3).distance_to(f))
		if d > hide_r and it.node:
			_drop_node(it.node)
			it.node = null
			shown.erase(id)
			_esquece(id)
		elif it.node:
			_lod(id, it, (it.pos as Vector3).distance_to(p))
	_pend.clear()
	if p.y > 250.0:
		return          # no avião / bem alto: não precisa
	var c := _cell((p + f) * 0.5)
	var R := int(ceil((show_r + p.distance_to(f) * 0.5) / CELL)) + 1
	for dx in range(-R, R + 1):
		for dz in range(-R, R + 1):
			var cc := c + Vector2i(dx, dz)
			if not grid.has(cc):
				continue
			for id in grid[cc]:
				var it: Dictionary = items[id]
				if it.node != null:
					continue
				var d := minf((it.pos as Vector3).distance_to(p), (it.pos as Vector3).distance_to(f))
				if d < show_r:
					_pend.append([d, id])
	_pend.sort_custom(func(x, y): return x[0] > y[0])

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("loot", t0)

# ---------------- volta para a partida (match_net "vq" / "vsy", partida_viva.gd) ----------------
## o chão agora, para quem voltou: os itens do mapa (1 até base - 1, iguais em todos pela semente) que ainda estão
## (1 bit cada) e o que foi largado depois (bots, jogadores). Os itens das caixas vão com as caixas (deathbox.gd)
func net_snapshot(base: int) -> Dictionary:
	var bits := PackedByteArray()
	bits.resize(maxi(1, (base + 7) / 8))
	bits.fill(0)
	var soltos := []
	for id in items:
		var i := int(id)
		var it: Dictionary = items[id]
		if it.has("box"):
			continue
		if i < base:
			if i >= 0:
				bits[i >> 3] = bits[i >> 3] | (1 << (i & 7))
		else:
			var p: Vector3 = it.pos
			var x := {}
			for k in ["mag", "att", "hp"]:
				if it.has(k):
					x[k] = it[k]
			soltos.append([i, String(it.key), int(it.n), snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01),
				snappedf(float(it.rot), 0.01), x])
	return {"base": base, "bits": Marshalls.raw_to_base64(bits), "soltos": soltos}

## aplica o chão de quem roda os bots: tira o que já foi pego, põe o que foi largado e tira o largado que não existe
## mais. vivos/levados: o que chegou ao vivo depois do pedido (vale mais que o pacote, que é de um instante antes)
func net_restore(base: int, bits_b64: String, soltos: Array, vivos: Dictionary, levados: Dictionary) -> void:
	var bits := Marshalls.base64_to_raw(bits_b64)
	if bits.size() < (base + 7) / 8:
		return
	for id in items.keys():
		var i := int(id)
		var it: Dictionary = items[id]
		if i >= 0 and i < base and not it.has("box") and ((bits[i >> 3] >> (i & 7)) & 1) == 0 and not vivos.has(i):
			remove_silent(i)
	var tem := {}
	for e in soltos:
		if not (e is Array) or (e as Array).size() < 7:
			continue
		var i := int(e[0])
		tem[i] = true
		if levados.has(i) or items.has(i) or i < base:
			continue
		var x: Dictionary = e[7] if (e as Array).size() > 7 and e[7] is Dictionary else {}
		if x.has("mag"):
			x["mag"] = int(x.mag)
		add_id(i, String(e[1]), maxi(1, int(e[2])), Vector3(float(e[3]), float(e[4]), float(e[5])), float(e[6]), x)
	for id in items.keys():
		var i := int(id)
		if i >= base and not (items[id] as Dictionary).has("box") and not tem.has(i) and not vivos.has(i):
			remove_silent(i)
