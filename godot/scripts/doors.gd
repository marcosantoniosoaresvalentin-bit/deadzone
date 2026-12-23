## Portas do mapa (3.054 em casas e prédios): abrem, fecham e quebram, como nos battle royales.
##  - Abrir/fechar: o botão da porta aparece perto de uma; andando contra uma porta fechada ela abre
##    sozinha. Abre para o lado contrário de quem abriu (gira na dobradiça), com rangido e batida.
##  - Quebrar: tiro (cada bala tira vida da porta: escopeta e sniper quebram rápido), granada (perto
##    arrebenta; um pouco mais longe escancara a porta) e soco. A porta quebrada vira tábuas que voam
##    com a física, lascas e poeira; o vão fica livre.
##  - O mapa convertido tinha as folhas "assadas" fechadas: aqui o desenho fixo delas é escondido e cada
##    porta vira uma folha de verdade. A colisão da porta fechada é a caixa que já existia no mapa
##    (desligada com a porta aberta ou quebrada).
##  - Desenho leve: todas as portas de entrada num desenho só (aparecem de longe também) e as portas de
##    dentro perto do jogador noutro (4 chamadas de desenho para o mapa inteiro).
extends Node3D

const HP_MAX := 100.0
const OPEN := 1.62          # quanto abre (rad)
const SPEED := 5.5          # velocidade da folha (rad/s)
## portas de dentro: desenha as que estão até show_r e larga as que passam de hide_r (distancias.gd PORTA_DENTRO)
const DIST = preload("res://scripts/distancias.gd")
const VFX = preload("res://scripts/veh_fx.gd")   # quadrado e material das partículas de poeira (os mesmos das explosões)
var show_r := 40.0
var hide_r := 55.0
const POOL := 192           # portas de dentro desenhadas ao mesmo tempo (no máximo)
const CELL := 16.0
const H := 2.2              # altura da folha
const T := 0.05             # espessura da folha
const MAX_DEBRIS := 48
const LEAF_POOL := 32        # folhas abertas com colisão ao mesmo tempo (as perto do jogador)
const LEAF_NEAR := 30.0

var n := 0
var cen := PackedVector3Array()    # centro do vão, no chão
var ax := PackedByteArray()        # 0 = parede ao longo de X; 1 = ao longo de Z
var wid := PackedFloat32Array()
var hs := PackedFloat32Array()     # +1: dobradiça na ponta de menor coordenada
var outd := PackedByteArray()      # 1 = porta de entrada (vista de fora, de longe)
var far_idx := PackedInt32Array()  # porta de entrada -> posição no desenho das entradas (-1 nas de dentro)
var slot := PackedInt32Array()     # porta de dentro -> posição no desenho de perto (-1 = não desenhada)
var mm_out: MultiMesh              # todas as portas de entrada
var mm_in: MultiMesh               # portas de dentro perto do jogador
var free_slots: Array = []
var ang := PackedFloat32Array()    # quanto está aberta agora (rad, com sinal); só muda por _set_ang (open_cell junto)
var tgt := PackedFloat32Array()    # para onde vai (0 = fechada)
var hp := PackedFloat32Array()
var broken := PackedByteArray()    # só muda em _break (open_cell junto)
var open_cell := {}                # célula -> quantas portas inteiras com |ang| >= 0,05 (as únicas que o ray_leaf testa)
var ver := 0                       # sobe a cada colisão de porta ligada/desligada (loot.gd confere de novo o que ela escondia)
const VER_N := 8
var ver_at := PackedVector3Array() # centro da porta de cada uma das últimas VER_N mudanças (posição ver % VER_N)
var ver_r := 0.0                   # maior distância do centro de uma porta a um ponto da colisão dela (caixa ou folha)
var _vmax := 0.0                   # maior distância do centro da porta a um ponto da caixa de colisão do mapa
var _rl_seen := {}                 # células já vistas no ray_leaf (reaproveitado a cada chamada)
var _rmax := 0.0                   # maior distância (no chão) do centro da porta a um ponto da folha (ray_leaf)
var shapes: Array = []             # caixa de colisão (porta fechada) de cada porta
var hole_piv: Array = []           # porta com marcas de tiro: nó que gira junto com a folha
var grid := {}
var shown := {}
var moving := {}
var pending_close := {}            # fechou com alguém no vão: a colisão volta quando sair
var player
var near_id := -1                  # porta mais perto do jogador (botão)
var registered := 0                # portas com a colisão achada no mapa
var auto := true                   # andando contra uma porta fechada ela abre sozinha
var setup_ms := 0
var _t := 0.0
var _near_t := 0.0
var _meshes := {}
var _hidden: ShaderMaterial
var _sfx := {}
var _debris: Array = []
var m_door: Material
var m_knob: Material
var m_hole: StandardMaterial3D
var _hole_qm: QuadMesh               # quadrado das marcas de bala (o mesmo para todas)
var _leaf_body: StaticBody3D
var _leaf_free: Array = []          # colisões de folha livres
var _leaf_of := {}                  # porta -> colisão da folha aberta

func _ready() -> void:
	add_to_group("dz_dist")
	aplicar_dist()

func aplicar_dist() -> void:
	show_r = DIST.por_q(DIST.PORTA_DENTRO)
	hide_r = show_r + DIST.OBJETO_MARGEM

func setup(world: Node3D, p) -> void:
	var t0 := Time.get_ticks_msec()
	player = p
	ver_at.resize(VER_N)
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	m_door = load(PERFIL.mat_porta())
	m_knob = load(PERFIL.mat_macaneta())
	var res: Resource = load(PERFIL.pasta() + "doors.res")
	if res == null:
		return
	var a: PackedFloat32Array = res.get_meta("d", PackedFloat32Array())
	var k: int = int(res.get_meta("n", 6))
	n = a.size() / k
	cen.resize(n)
	ax.resize(n)
	wid.resize(n)
	hs.resize(n)
	ang.resize(n)
	tgt.resize(n)
	hp.resize(n)
	broken.resize(n)
	shapes.resize(n)
	hole_piv.resize(n)
	outd.resize(n)
	far_idx.resize(n)
	slot.resize(n)
	var keys := {}
	var nfar := 0
	for i in n:
		var o := i * k
		cen[i] = Vector3(a[o], a[o + 2], a[o + 1])
		ax[i] = int(a[o + 3])
		wid[i] = a[o + 4]
		hs[i] = a[o + 5]
		_rmax = maxf(_rmax, absf(hs[i]) * wid[i] * 0.5 + wid[i] + 0.06)   # centro -> dobradiça -> ponta da folha
		outd[i] = int(a[o + 6]) if k > 6 else 0
		far_idx[i] = -1
		slot[i] = -1
		if outd[i]:
			far_idx[i] = nfar
			nfar += 1
		hp[i] = HP_MAX
		var c := _cell(cen[i])
		if not grid.has(c):
			grid[c] = []
		(grid[c] as Array).append(i)
		keys[_key(cen[i] + Vector3(0, H * 0.5, 0))] = i
	_take_over(world, keys)
	# folha aberta: até _rmax no chão e H de altura; caixa da porta fechada: medida em _take_over
	ver_r = maxf(_vmax, sqrt(_rmax * _rmax + H * H)) + 0.05
	_far_build(nfar)
	_leaf_pool()
	setup_ms = Time.get_ticks_msec() - t0

## desenho: as entradas todas num MultiMesh (sempre); as de dentro noutro, só as perto
func _far_build(count: int) -> void:
	mm_out = MultiMesh.new()
	mm_out.transform_format = MultiMesh.TRANSFORM_3D
	mm_out.mesh = _leaf_mesh(1.2)
	mm_out.instance_count = maxi(count, 1)
	var a := MultiMeshInstance3D.new()
	a.multimesh = mm_out
	# sem faixa de distância: o Godot mede até o CENTRO da caixa, e a caixa deste desenho é o mapa inteiro (com 1500 m,
	# perto da beira do mapa as portas de entrada sumiam todas, até as do lado do jogador)
	add_child(a)
	mm_in = MultiMesh.new()
	mm_in.transform_format = MultiMesh.TRANSFORM_3D
	mm_in.mesh = _leaf_mesh(1.0)
	mm_in.instance_count = POOL
	var b := MultiMeshInstance3D.new()
	b.multimesh = mm_in
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)
	var zero := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	for i in POOL:
		mm_in.set_instance_transform(i, zero)
		free_slots.append(POOL - 1 - i)
	for id in n:
		if far_idx[id] >= 0:
			_draw(id)

func _xf(id: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _phi(id) + ang[id]), _hinge(id))

## põe a folha onde ela está (aberta/fechada) ou some com ela (quebrada)
func _draw(id: int) -> void:
	var xf := Transform3D(Basis().scaled(Vector3.ZERO), cen[id]) if broken[id] else _xf(id)
	if far_idx[id] >= 0:
		mm_out.set_instance_transform(far_idx[id], xf)
	elif slot[id] >= 0:
		mm_in.set_instance_transform(slot[id], xf)
	var hpv = hole_piv[id]
	if hpv and is_instance_valid(hpv):
		(hpv as Node3D).global_transform = _xf(id)

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

## ang[] só muda aqui (e o ray_leaf só olha as células com porta inteira aberta: open_cell)
func _set_ang(id: int, a: float) -> void:
	var era := not (absf(ang[id]) < 0.05)
	ang[id] = a
	if broken[id]:
		return
	var fica := not (absf(ang[id]) < 0.05)       # lido de volta (float32), igual ao teste do ray_leaf
	if era != fica:
		_open_n(id, 1 if fica else -1)

func _open_n(id: int, d: int) -> void:
	var c := _cell(cen[id])
	var k: int = int(open_cell.get(c, 0)) + d
	if k > 0:
		open_cell[c] = k
	else:
		open_cell.erase(c)

func _key(v: Vector3) -> Vector3i:
	return Vector3i(roundi(v.x * 20.0), roundi(v.y * 20.0), roundi(v.z * 20.0))

## esconde as folhas e maçanetas "assadas" no mapa e pega a caixa de colisão de cada porta
func _take_over(world: Node3D, keys: Dictionary) -> void:
	_hidden = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled;\nvoid vertex() { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }\n"
	_hidden.shader = sh
	for tile in world.get_children():
		for c in tile.get_children():
			if c is MeshInstance3D and (c.name == "predios" or c.name == "predios_det" or c.name == "interior"):
				var mi := c as MeshInstance3D
				var m := mi.mesh
				if m == null:
					continue
				var hid := 0
				for s in m.get_surface_count():
					var mat := m.surface_get_material(s)
					if mat == m_door or mat == m_knob:
						mi.set_surface_override_material(s, _hidden)
						hid += 1
				if hid == m.get_surface_count():
					mi.visible = false          # só tinha folha e maçaneta: nem desenha (menos chamadas de desenho)
			elif c is StaticBody3D and c.name == "colisao":
				for cs in c.get_children():
					var col := cs as CollisionShape3D
					if col == null:
						continue
					var bs := col.shape as BoxShape3D
					if bs == null or absf(bs.size.y - H) > 0.03:
						continue
					var id = keys.get(_key(col.global_position))
					if id != null:
						shapes[id] = col
						var sc := col.global_transform.basis.get_scale().abs()
						_vmax = maxf(_vmax, col.global_position.distance_to(cen[id]) + bs.size.length() * 0.5 * maxf(sc.x, maxf(sc.y, sc.z)))
						col.set_meta("door", id)
						registered += 1

# ---------------- desenho (só perto) ----------------
func _dir(id: int) -> Vector3:
	return Vector3(hs[id], 0, 0) if ax[id] == 0 else Vector3(0, 0, hs[id])

func _phi(id: int) -> float:
	var d := _dir(id)
	return atan2(-d.z, d.x)

func _hinge(id: int) -> Vector3:
	return cen[id] - _dir(id) * (wid[id] * 0.5)

## caixa com a textura inteira em cada face (como a folha original)
static func _box(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var faces := [
		[Vector3(0, 0, 1), [Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]],
		[Vector3(0, 0, -1), [Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z)]],
		[Vector3(1, 0, 0), [Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z)]],
		[Vector3(-1, 0, 0), [Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z)]],
		[Vector3(0, 1, 0), [Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)]],
		[Vector3(0, -1, 0), [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)]],
	]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for f in faces:
		var nrm: Vector3 = f[0]
		var q: Array = f[1]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(nrm)
			st.set_uv(uv[i])
			st.add_vertex(q[i])

func _leaf_mesh(w: float) -> ArrayMesh:
	var key := int(round(w * 100.0))
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 0.0, -T * 0.5), Vector3(w, H, T * 0.5))
	st.set_material(m_door)
	var m := st.commit()
	var sk := SurfaceTool.new()
	sk.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(sk, Vector3(w - 0.16, 0.98, -0.07), Vector3(w - 0.04, 1.02, 0.07))
	sk.set_material(m_knob)
	sk.commit(m)
	_meshes[key] = m
	return m

func _assign(id: int) -> void:
	if free_slots.is_empty():
		return
	slot[id] = int(free_slots.pop_back())
	shown[id] = true
	_draw(id)

func _release(id: int) -> void:
	var sl: int = slot[id]
	if sl < 0:
		return
	mm_in.set_instance_transform(sl, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	free_slots.append(sl)
	slot[id] = -1
	shown.erase(id)

## portas de dentro: desenha as perto e larga as que ficaram longe
func _stream() -> void:
	var p: Vector3 = player.global_position
	if p.y > 300.0:
		return
	for id in shown.keys():
		if broken[id] or (cen[id] as Vector3).distance_to(p) > hide_r:
			_release(id)
	var c := _cell(p)
	var r := int(ceil(show_r / CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var cc := c + Vector2i(dx, dz)
			if not grid.has(cc):
				continue
			for id in grid[cc]:
				if far_idx[id] < 0 and slot[id] < 0 and not broken[id] and (cen[id] as Vector3).distance_to(p) < show_r:
					_assign(id)

# ---------------- abrir e fechar ----------------
## porta mais perto (mesmo andar), ou -1
func nearest(p: Vector3, maxd: float) -> int:
	var best := -1
	var bd := maxd
	var c := _cell(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cc := c + Vector2i(dx, dz)
			if not grid.has(cc):
				continue
			for id in grid[cc]:
				if broken[id]:
					continue
				var q: Vector3 = cen[id]
				if absf(q.y - p.y) > 1.3:
					continue
				var d := Vector2(q.x - p.x, q.z - p.z).length()
				if d < bd:
					bd = d
					best = id
	return best

func is_open(id: int) -> bool:
	return id >= 0 and absf(tgt[id]) > 0.01

func toggle(id: int, from: Vector3) -> void:
	if id < 0 or broken[id]:
		return
	if is_open(id):
		close(id)
	else:
		open(id, from)

## abre para o lado contrário de "from"
func open(id: int, from: Vector3, hard := false) -> void:
	if broken[id] or is_open(id):
		return
	var d := _dir(id)
	var swing := Vector3(d.z, 0, -d.x)          # para onde a ponta vai girando para +
	var v: Vector3 = from - cen[id]
	tgt[id] = OPEN * (-1.0 if v.dot(swing) > 0.0 else 1.0)
	moving[id] = true
	pending_close.erase(id)
	_collide(id, false)
	_leaf_off(id)
	if not hard:
		_sound(cen[id], "porta_abre_%d" % (1 + randi() % 2), -2.0)

func close(id: int) -> void:
	if broken[id] or not is_open(id):
		return
	tgt[id] = 0.0
	moving[id] = true
	_leaf_off(id)

func _collide(id: int, on: bool) -> void:
	var cs = shapes[id]
	if cs and is_instance_valid(cs):
		(cs as CollisionShape3D).set_deferred("disabled", not on)
		_ver_sobe(id)

## mais uma colisão de porta ligada/desligada: conta e guarda onde (loot.gd só confere de novo os itens escondidos
## que esta porta pode estar tampando)
func _ver_sobe(id: int) -> void:
	ver_at[ver % VER_N] = cen[id]
	ver += 1

## alguém no vão? (a colisão só volta quando estiver livre)
func _blocked(id: int) -> bool:
	var p: Vector3 = player.global_position
	var q: Vector3 = cen[id]
	if absf(p.y - q.y) > 2.0:
		return false
	var hw: float = wid[id] * 0.5 + 0.35
	var ht := 0.1 + 0.35
	var dx := absf(p.x - q.x)
	var dz := absf(p.z - q.z)
	return (dx < hw and dz < ht) if ax[id] == 0 else (dz < hw and dx < ht)

func _animate(id: int, dt: float) -> void:
	var a: float = ang[id]
	var t: float = tgt[id]
	a = move_toward(a, t, SPEED * dt)
	_set_ang(id, a)
	_draw(id)
	if a == t:
		moving.erase(id)
		if absf(t) < 0.001:
			_sound(cen[id], "porta_fecha_%d" % (1 + randi() % 2), -2.0)
			pending_close[id] = true
		elif player and (cen[id] as Vector3).distance_to(player.global_position) < LEAF_NEAR:
			_leaf_on(id)

func _auto_open() -> void:
	if not auto or near_id < 0 or player.air != DZPlayer.Air.NONE or player.dead or is_open(near_id):
		return
	var dir: Vector3 = player.intent_dir()
	if dir.length() < 0.3:
		return
	var to: Vector3 = cen[near_id] - player.global_position
	to.y = 0.0
	if to.length() > 1.25 or to.length() < 0.01:
		return
	if to.normalized().dot(dir.normalized()) > 0.5:
		open(near_id, player.global_position)

func _process_dz(dt: float) -> void:
	if n == 0 or player == null:
		return
	_t -= dt
	if _t <= 0.0:
		_t = 0.25
		_stream()
		_leaf_stream()
	_near_t -= dt
	if _near_t <= 0.0:
		_near_t = 0.1
		near_id = nearest(player.global_position, 2.2) if player.air == DZPlayer.Air.NONE and not player.dead else -1
		_auto_open()
	for id in moving.keys():
		_animate(id, dt)
	for id in pending_close.keys():
		if broken[id]:
			pending_close.erase(id)
		elif not _blocked(id):
			_collide(id, true)
			pending_close.erase(id)

# ---------------- folha aberta com colisão ----------------
## a caixa da porta fechada fica desligada com ela aberta: a folha aberta ganha a sua própria colisão
## (só nas portas perto do jogador e só parada; abrindo/fechando ela não empurra ninguém)
func _leaf_pool() -> void:
	_leaf_body = StaticBody3D.new()
	_leaf_body.name = "folhas_abertas"
	add_child(_leaf_body)
	for i in LEAF_POOL:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1, H, 0.1)
		cs.shape = bs
		cs.disabled = true
		_leaf_body.add_child(cs)
		_leaf_free.append(cs)

func _leaf_off(id: int) -> void:
	var cs = _leaf_of.get(id)
	if cs == null:
		return
	_leaf_of.erase(id)
	_ver_sobe(id)
	(cs as CollisionShape3D).set_deferred("disabled", true)
	(cs as CollisionShape3D).remove_meta("door")
	_leaf_free.append(cs)

func _leaf_on(id: int) -> void:
	if _leaf_of.has(id) or _leaf_free.is_empty():
		return
	var xf := _xf(id)
	# o jogador em cima da folha: espera ele sair (senão a colisão nasce dentro dele)
	var lp: Vector3 = xf.affine_inverse() * player.global_position
	if lp.x > -0.4 and lp.x < wid[id] + 0.4 and absf(lp.z) < 0.45 and lp.y > -1.0 and lp.y < H:
		return
	var cs: CollisionShape3D = _leaf_free.pop_back()
	(cs.shape as BoxShape3D).size = Vector3(wid[id] - 0.04, H, 0.1)
	cs.global_transform = xf * Transform3D(Basis(), Vector3(wid[id] * 0.5, H * 0.5, 0))
	cs.set_meta("door", id)
	cs.set_deferred("disabled", false)
	_leaf_of[id] = cs
	_ver_sobe(id)

func _leaf_stream() -> void:
	var p: Vector3 = player.global_position
	for id in _leaf_of.keys():
		if broken[id] or not is_open(id) or moving.has(id) or (cen[id] as Vector3).distance_to(p) > LEAF_NEAR + 5.0:
			_leaf_off(id)
	var c := _cell(p)
	var r := int(ceil(LEAF_NEAR / CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var cc := c + Vector2i(dx, dz)
			if not grid.has(cc):
				continue
			for id in grid[cc]:
				if not broken[id] and is_open(id) and not moving.has(id) and not _leaf_of.has(id) \
						and (cen[id] as Vector3).distance_to(p) < LEAF_NEAR:
					_leaf_on(id)

# ---------------- tiro, granada, soco ----------------
## porta atingida por um raio (resultado de intersect_ray), ou -1
func door_of(hit: Dictionary) -> int:
	if hit.is_empty():
		return -1
	var co := hit.get("collider") as CollisionObject3D
	if co == null:
		return -1
	var owner_id := co.shape_find_owner(int(hit.get("shape", 0)))
	var nd = co.shape_owner_get_owner(owner_id)
	if nd and (nd as Object).has_meta("door"):
		return int((nd as Object).get_meta("door"))
	return -1

## folha de porta ABERTA (ou abrindo) no caminho de um raio: a porta aberta não tem colisão, então o tiro
## é testado contra a caixa da folha onde ela está. Devolve {id, t, pos} ou {}.
func ray_leaf(o: Vector3, d: Vector3, maxd: float) -> Dictionary:
	if open_cell.is_empty():
		return {}                                  # nenhuma porta inteira aberta no mapa
	var best := {}
	var bt := minf(maxd, 250.0)
	var seen := _rl_seen
	seen.clear()
	# o centro da porta acertada fica a menos de 8|d| + _rmax (no chão) da última amostra antes do acerto: se isso
	# cabe numa célula, o 3x3 dessa amostra já tem a porta e as amostras depois de bt não acham nada mais perto
	var extra := 0.0 if CELL * 0.5 * d.length() + _rmax + 0.1 < CELL else CELL
	var s := 0.0
	while s <= bt + extra:
		var c := _cell(o + d * s)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var cc := c + Vector2i(dx, dz)
				if seen.has(cc) or not open_cell.has(cc):
					continue
				seen[cc] = true
				for id in grid[cc]:
					if broken[id] or absf(ang[id]) < 0.05:
						continue
					var xi := _xf(id).affine_inverse()
					var lo := xi * o
					var ld := xi.basis * d
					var t := _slab(lo, ld, Vector3(0.0, 0.0, -0.06), Vector3(wid[id], H, 0.06))
					if t >= 0.0 and t < bt:
						bt = t
						best = {"id": id, "t": t, "pos": o + d * t}
		s += CELL * 0.5
	return best

static func _slab(o: Vector3, d: Vector3, a: Vector3, b: Vector3) -> float:
	var t0 := 0.0
	var t1 := 1e9
	for k in 3:
		if absf(d[k]) < 1e-6:
			if o[k] < a[k] or o[k] > b[k]:
				return -1.0
			continue
		var ta := (a[k] - o[k]) / d[k]
		var tb := (b[k] - o[k]) / d[k]
		if ta > tb:
			var x := ta
			ta = tb
			tb = x
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return -1.0
	return t0

## dano na porta (tiro/soco): marca, lascas, som; sem vida, quebra
func damage(id: int, amount: float, at: Vector3, dir: Vector3, mark := true, snd := "") -> void:
	if id < 0 or broken[id]:
		return
	hp[id] -= amount
	_splinters(at, -dir, 5, 0.6)
	_sound(at, snd if snd != "" else "madeira_tiro_%d" % (1 + randi() % 3), -3.0)
	if hp[id] <= 0.0:
		_break(id, dir, false)
		return
	if mark:
		_add_hole(id, at)

## explosão: perto quebra; mais longe escancara a porta (parede no meio protege)
func blast(p: Vector3, R: float, power: float) -> void:
	var c := _cell(p)
	var rc := int(ceil(R / CELL))
	var space := get_world_3d().direct_space_state
	for dx in range(-rc, rc + 1):
		for dz in range(-rc, rc + 1):
			var cc := c + Vector2i(dx, dz)
			if not grid.has(cc):
				continue
			for id in grid[cc]:
				if broken[id]:
					continue
				var q: Vector3 = cen[id] + Vector3(0, 1.1, 0)
				var d := q.distance_to(p)
				if d >= R:
					continue
				var dmg := power * (1.0 - d / R)
				var qr := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), q)
				var ex: Array[RID] = []
				if player:
					ex.append(player.get_rid())
				qr.exclude = ex
				var h := space.intersect_ray(qr)
				if not h.is_empty() and door_of(h) != id:
					dmg *= 0.25                            # parede no meio
				var dir := (q - p).normalized()
				if dmg >= hp[id]:
					_break(id, dir, true)
				else:
					hp[id] -= dmg
					if not is_open(id):
						open(id, p, true)
						_set_ang(id, tgt[id] * 0.6)       # o tranco escancara na hora

func _break(id: int, dir: Vector3, strong: bool) -> void:
	if not broken[id] and not (absf(ang[id]) < 0.05):
		_open_n(id, -1)
	broken[id] = 1
	hp[id] = 0.0
	tgt[id] = 0.0
	moving.erase(id)
	pending_close.erase(id)
	_collide(id, false)
	_leaf_off(id)
	var xf := _xf(id)
	_draw(id)
	_release(id)
	var hpv = hole_piv[id]
	if hpv and is_instance_valid(hpv):
		(hpv as Node).queue_free()
	hole_piv[id] = null
	var mid := xf * Vector3(wid[id] * 0.5, 1.1, 0)
	_planks(id, xf, dir, strong)
	_splinters(mid, dir, 26, 1.6)
	_dust(mid)
	_sound(mid, "porta_quebra", 2.0)

## tábuas da porta quebrada voando com a física (somem depois)
func _planks(id: int, xf: Transform3D, dir: Vector3, strong: bool) -> void:
	var w: float = wid[id]
	var cols := 4
	var pw := w / cols
	var push := dir
	push.y = 0.0
	if push.length() < 0.1:
		push = xf.basis.z
	push = push.normalized()
	for i in cols:
		# cada coluna da porta sai inteira ou partida em dois pedaços
		var cut := randf_range(0.7, 1.5) if randf() < 0.6 else H
		for part in [[0.0, cut], [cut, H]]:
			var y0: float = part[0]
			var y1: float = part[1]
			if y1 - y0 < 0.05:
				continue
			var size := Vector3(pw * randf_range(0.85, 1.0), y1 - y0, T)
			var local := Vector3(pw * (i + 0.5), (y0 + y1) * 0.5, 0.0)
			var rb := RigidBody3D.new()
			rb.mass = 2.5
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = size
			cs.shape = bs
			rb.add_child(cs)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = size
			bm.material = m_door
			mi.mesh = bm
			rb.add_child(mi)
			get_tree().current_scene.add_child(rb)
			rb.global_transform = Transform3D(xf.basis.rotated(Vector3.UP, randf_range(-0.05, 0.05)), xf * local)
			var sp := randf_range(2.0, 4.0) * (2.0 if strong else 1.0)
			rb.linear_velocity = push * sp + Vector3(0, randf_range(0.5, 2.5) * (1.6 if strong else 1.0), 0)
			rb.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
			_debris.append(rb)
			get_tree().create_timer(randf_range(7.0, 9.0)).timeout.connect(_free_node.bind(rb))
	while _debris.size() > MAX_DEBRIS:
		var o = _debris.pop_front()
		if is_instance_valid(o):
			(o as Node).queue_free()

func _free_node(nd) -> void:
	if is_instance_valid(nd):
		(nd as Node).queue_free()

## lascas e poeira: malha e material iguais em todas, feitos uma vez (antes cada tiro na porta criava material
## e malha novos; o material compilava no primeiro tiro). Ninguém muda depois de prontos
static var _lasca_q: BoxMesh
static var _lasca_m: StandardMaterial3D

static func lasca_mat() -> StandardMaterial3D:
	if _lasca_m == null:
		_lasca_m = StandardMaterial3D.new()
		_lasca_m.albedo_color = Color(0.5, 0.33, 0.19)
		_lasca_m.roughness = 1.0
	return _lasca_m

## aquecer.gd: os shaders das lascas e da poeira (partículas desenhadas em multimesh) montados no carregamento
## (a poeira é o mesmo material das explosões dos veículos: o aquecer junta os repetidos)
static func aquecer_mats() -> Array:
	return [[lasca_mat(), true], [VFX.fx_mat(), true]]

func _splinters(p: Vector3, dir: Vector3, amount: int, spd: float) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.amount = amount
	ps.lifetime = 0.9
	ps.explosiveness = 0.95
	ps.direction = dir
	ps.spread = 50.0
	ps.initial_velocity_min = 1.0 * spd
	ps.initial_velocity_max = 4.0 * spd
	ps.gravity = Vector3(0, -9.0, 0)
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	ps.angular_velocity_min = -400.0
	ps.angular_velocity_max = 400.0
	ps.scale_amount_min = 0.5
	ps.scale_amount_max = 1.3
	if _lasca_q == null:
		_lasca_q = BoxMesh.new()
		_lasca_q.size = Vector3(0.025, 0.09, 0.012)
	ps.mesh = _lasca_q
	ps.material_override = lasca_mat()
	get_tree().current_scene.add_child(ps)
	ps.global_position = p
	ps.emitting = true
	get_tree().create_timer(1.3).timeout.connect(ps.queue_free)

func _dust(p: Vector3) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.amount = 14
	ps.lifetime = 1.6
	ps.explosiveness = 0.9
	ps.direction = Vector3.UP
	ps.spread = 180.0
	ps.initial_velocity_min = 0.5
	ps.initial_velocity_max = 1.6
	ps.gravity = Vector3(0, 0.2, 0)
	ps.damping_min = 1.0
	ps.damping_max = 2.0
	ps.scale_amount_min = 0.8
	ps.scale_amount_max = 1.6
	# quadrado 1x1 e material de partícula (billboard com escala, alfa, cor do vértice, sem luz, bola radial branca)
	# iguais aos das explosões (veh_fx.gd): prontos uma vez e aquecidos no carregamento
	ps.mesh = VFX.fx_quad()
	ps.material_override = VFX.fx_mat()
	var cr := Gradient.new()
	cr.set_color(0, Color(0.55, 0.47, 0.38, 0.6))
	cr.set_color(1, Color(0.55, 0.47, 0.38, 0.0))
	ps.color_ramp = cr
	get_tree().current_scene.add_child(ps)
	ps.global_position = p
	ps.emitting = true
	get_tree().create_timer(2.0).timeout.connect(ps.queue_free)

## marca de bala na folha (acompanha a porta quando ela abre)
func _add_hole(id: int, at: Vector3) -> void:
	var hpv = hole_piv[id]
	if hpv == null or not is_instance_valid(hpv):
		hpv = Node3D.new()
		add_child(hpv)
		hole_piv[id] = hpv
	var piv := hpv as Node3D
	piv.global_transform = _xf(id)
	var lp := piv.global_transform.affine_inverse() * at
	var side := 1.0 if lp.z >= 0.0 else -1.0
	if m_hole == null:
		m_hole = StandardMaterial3D.new()
		m_hole.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(0.06, 0.04, 0.03, 0.95))
		gr.add_point(0.45, Color(0.2, 0.13, 0.08, 0.9))
		gr.set_color(gr.get_point_count() - 1, Color(0.6, 0.45, 0.3, 0.0))
		gt.gradient = gr
		m_hole.albedo_texture = gt
	if _hole_qm == null:
		_hole_qm = QuadMesh.new()
		_hole_qm.size = Vector2(0.07, 0.07)
	var q := MeshInstance3D.new()
	q.mesh = _hole_qm
	q.material_override = m_hole
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piv.add_child(q)
	q.position = Vector3(lp.x, lp.y, side * (T * 0.5 + 0.004))
	q.rotation = Vector3(0, 0.0 if side > 0.0 else PI, 0)
	if piv.get_child_count() > 14:
		piv.get_child(0).queue_free()

# ---------------- som ----------------
func _sound(p: Vector3, name: String, vol := 0.0) -> void:
	if not _sfx.has(name):
		_sfx[name] = load("res://assets/sfx/portas/%s.ogg" % name)
	var st: AudioStream = _sfx[name]
	if st == null:
		return
	# longe da câmera do próprio jogador (vivo): o som (até 120 m) não chega nem andando o som inteiro (350 m: folga
	# até 100 m/s), então nem cria o nó. Morto, espectador ou outra câmera: sempre cria, como antes
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam != null and is_instance_valid(player) and cam == player.get("cam") and not player.get("dead") \
			and cam.global_position.distance_squared_to(p) > 122500.0:
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = st
	a.volume_db = vol
	a.unit_size = 6.0
	a.max_distance = 120.0
	a.pitch_scale = randf_range(0.95, 1.05)
	get_tree().current_scene.add_child(a)
	a.global_position = p
	a.play()
	a.finished.connect(a.queue_free)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("portas", t0)
