## Caminho dos bots por dentro dos prédios (andares, portas e escadas).
## Antes o bot só andava em linha reta (no x/z) até o parceiro caído: com o caído num andar de cima ele
## parava embaixo, no térreo, e "reanimava" pelo teto. Agora, quando o caído está em outro andar (ou o bot
## travou numa parede no caminho), monta-se na hora uma malha de navegação só em volta do caído (44 x 44 m),
## com a colisão do mapa que está ali (caixas das paredes e pisos, malhas dos prédios, rampas das escadas e o
## chão). As portas ficam de fora: o vão fica livre na malha e o bot abre a porta ao passar (bots.gd _move).
## A colisão é lida aos poucos (alguns quadros, sem engasgo), a malha é assada em outra linha de execução e as
## últimas áreas ficam guardadas para os outros bots e as próximas vezes.
## Teste (no computador, 40 prédios com escada do mapa, do chão de fora até o último andar): 40 de 40.
extends Node

const CEL := 0.15          # célula da malha (m): porta estreita (0,9 m) ainda passa com o raio abaixo
const CEL_A := 0.1         # altura da célula (m)
const RAIO := 0.3          # raio do bot na malha (2 células)
const ALTURA := 1.7        # altura livre que o bot precisa
const DEGRAU := 0.4        # degrau que ele sobe sem pular (ponta da rampa no piso, soleira)
const RAMPA := 46.0        # inclinação máxima (as escadas do mapa têm ~32°)
const MEIA := 22.0         # meia largura da área (m)
const MAX_AREAS := 3
const POR_QUADRO := 90     # formas lidas por quadro

var areas: Array = []      # {box, st ("coleta" | "assando" | "pronta" | "falhou"), nm, map, reg, uso, ...}
var _uso := 0
var _q: PhysicsShapeQueryParameters3D
var _bs: BoxShape3D
var _cubo: Array = []      # malha de uma caixa de 1 m (as caixas do mapa entram com uma chamada só, no motor)

## área (pronta ou a caminho) que cobre o alvo e a altura de quem vai até ele
func area(alvo: Vector3, de: Vector3) -> Dictionary:
	for a in areas:
		var bx: AABB = a.box
		var c := bx.get_center()
		if absf(alvo.x - c.x) < MEIA - 4.0 and absf(alvo.z - c.z) < MEIA - 4.0 \
				and alvo.y > bx.position.y + 1.0 and alvo.y < bx.end.y - 1.0 and de.y > bx.position.y + 0.5 and de.y < bx.end.y - 0.5:
			_uso += 1
			a.uso = _uso
			return a
	return _nova(alvo, de)

static func pronta(a: Dictionary) -> bool:
	return not a.is_empty() and String(a.st) == "pronta"

static func falhou(a: Dictionary) -> bool:
	return a.is_empty() or String(a.st) == "falhou"

## caminho na malha (do ponto da malha mais perto de "de" ao mais perto de "ate"); vazio se ainda não dá
func caminho(a: Dictionary, de: Vector3, ate: Vector3) -> PackedVector3Array:
	if not pronta(a) or not (a.map as RID).is_valid():
		return PackedVector3Array()
	if NavigationServer3D.map_get_iteration_id(a.map) == 0:
		return PackedVector3Array()          # a malha entra no mapa de navegação no próximo quadro de física
	return NavigationServer3D.map_get_path(a.map, de, ate, true)

## ponto da malha mais perto de "p" (INF enquanto a área não está pronta no mapa de navegação)
func perto(a: Dictionary, p: Vector3) -> Vector3:
	if not pronta(a) or not (a.map as RID).is_valid() or NavigationServer3D.map_get_iteration_id(a.map) == 0:
		return Vector3.INF
	return NavigationServer3D.map_get_closest_point(a.map, p)

func _nova(alvo: Vector3, de: Vector3) -> Dictionary:
	var lo := minf(alvo.y - 14.0, de.y - 3.0)
	var hi := maxf(alvo.y + 8.0, de.y + 3.0)
	var box := AABB(Vector3(alvo.x - MEIA, lo, alvo.z - MEIA), Vector3(MEIA * 2.0, hi - lo, MEIA * 2.0))
	_uso += 1
	var a := {"box": box, "st": "coleta", "q": 0, "res": [], "i": 0, "seen": {}, "out": PackedVector3Array(),
		"src": NavigationMeshSourceGeometryData3D.new(), "n": 0, "nm": null, "map": RID(), "reg": RID(), "uso": _uso,
		"t0": Time.get_ticks_msec(), "us": 0}
	areas.append(a)
	if areas.size() > MAX_AREAS:
		var velha: Dictionary = {}
		for o in areas:
			if o != a and String(o.st) != "assando" and (velha.is_empty() or int(o.uso) < int(velha.uso)):
				velha = o
		if not velha.is_empty():
			_solta(velha)
			areas.erase(velha)
	return a

func _process(_dt: float) -> void:
	for a in areas:
		if String(a.st) == "coleta":
			var t0 := Time.get_ticks_usec()
			_passo(a)
			var us := Time.get_ticks_usec() - t0
			a.us = int(a.us) + us
			a.pico = maxi(int(a.get("pico", 0)), us)
			return          # uma área por quadro

## um pedaço da leitura da colisão: uma consulta (um quarto da área) ou POR_QUADRO formas
func _passo(a: Dictionary) -> void:
	var vp := get_viewport()
	var w3 := vp.find_world_3d() if vp else null
	if w3 == null:
		a.st = "falhou"
		return
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new()
		_bs = BoxShape3D.new()
		_q.shape = _bs
		_q.collide_with_areas = false
		_q.collide_with_bodies = true
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		_cubo = bm.get_mesh_arrays()
	var box: AABB = a.box
	if int(a.q) < 4:
		# em 4 pedaços: uma consulta só devolveria no máximo 1024 formas (cidade densa tem centenas de caixas)
		var half := Vector3(box.size.x * 0.5, box.size.y, box.size.z * 0.5)
		var sub := AABB(box.position + Vector3((int(a.q) % 2) * half.x, 0.0, (int(a.q) / 2) * half.z), half)
		_bs.size = sub.size
		_q.transform = Transform3D(Basis(), sub.get_center())
		(a.res as Array).append_array(w3.direct_space_state.intersect_shape(_q, 1024))
		a.q = int(a.q) + 1
		return
	var res: Array = a.res
	var seen: Dictionary = a.seen
	var src: NavigationMeshSourceGeometryData3D = a.src
	var out: PackedVector3Array = a.out
	var i0 := int(a.i)
	var i1 := mini(res.size(), i0 + POR_QUADRO)
	for i in range(i0, i1):
		var r: Dictionary = res[i]
		var co := r.get("collider") as CollisionObject3D
		if co == null or not is_instance_valid(co) or not (co is StaticBody3D):
			continue            # jogador, veículos e caixas de loot não entram
		var sid := int(r.get("shape", 0))
		var k := co.get_instance_id() * 8192 + sid
		if seen.has(k):
			continue
		seen[k] = true
		var oid := co.shape_find_owner(sid)
		var nd = co.shape_owner_get_owner(oid)
		if nd is Object and (nd as Object).has_meta("door"):
			continue            # porta fechada: o vão fica livre (o bot abre a porta ao passar)
		var sh: Shape3D = co.shape_owner_get_shape(oid, 0)
		if sh == null:
			continue
		var xf: Transform3D = co.global_transform * co.shape_owner_get_transform(oid)
		a.n = int(a.n) + 1
		if sh is BoxShape3D:
			src.add_mesh_array(_cubo, xf * Transform3D(Basis.from_scale((sh as BoxShape3D).size), Vector3.ZERO))
		elif sh is ConcavePolygonShape3D:
			src.add_faces((sh as ConcavePolygonShape3D).get_faces(), xf)
		else:
			_forma(out, sh, xf, box)
	a.i = i1
	a.out = out
	if i1 < res.size():
		return
	# leu tudo: assa em outra linha de execução
	if not out.is_empty():
		src.add_faces(out, Transform3D.IDENTITY)
	a.res = []
	a.seen = {}
	a.out = PackedVector3Array()
	if int(a.n) == 0 or not src.has_data():
		a.st = "falhou"
		return
	var nm := NavigationMesh.new()
	nm.cell_size = CEL
	nm.cell_height = CEL_A
	nm.agent_radius = RAIO
	nm.agent_height = ALTURA
	nm.agent_max_climb = DEGRAU
	nm.agent_max_slope = RAMPA
	nm.region_min_size = 1.0
	# repartição em camadas: a "bacia" (padrão) junta o lance de baixo com o piso de cima numa escada em zigue-
	# zague estreita e a malha sai torta (o bot não achava a subida); em camadas não tem sobreposição
	nm.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_LAYERS
	nm.filter_baking_aabb = box
	a.nm = nm
	a.st = "assando"
	a.t1 = Time.get_ticks_msec()
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _assou_fila.bind(a))

## o aviso de "terminou" pode chegar de outra linha de execução: o resto é feito no quadro normal
func _assou_fila(a: Dictionary) -> void:
	call_deferred("_assou", a)

func _assou(a: Dictionary) -> void:
	a.src = null
	if not areas.has(a):
		return
	a.ms = Time.get_ticks_msec() - int(a.get("t1", a.t0))
	var nm: NavigationMesh = a.nm
	if nm == null or nm.get_polygon_count() == 0:
		a.st = "falhou"
		return
	var m := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(m, CEL)
	NavigationServer3D.map_set_cell_height(m, CEL_A)
	NavigationServer3D.map_set_active(m, true)
	var r := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(r, m)
	NavigationServer3D.region_set_navigation_mesh(r, nm)
	a.map = m
	a.reg = r
	a.st = "pronta"

func _solta(a: Dictionary) -> void:
	if (a.reg as RID).is_valid():
		NavigationServer3D.free_rid(a.reg)
	if (a.map as RID).is_valid():
		NavigationServer3D.free_rid(a.map)
	a.reg = RID()
	a.map = RID()
	if String(a.st) == "pronta":
		a.st = "falhou"

func _exit_tree() -> void:
	for a in areas:
		_solta(a)
	areas.clear()

# ---------------- formas que não são caixa nem malha ----------------
## triângulo dos dois lados (a malha só anda em cima do que está virado para cima)
static func _tri(out: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	out.append(a)
	out.append(b)
	out.append(c)
	out.append(a)
	out.append(c)
	out.append(b)

## hexaedro com os cantos na ordem de bits (4i + 2j + k): rampas das escadas e guias da escadinha
static func _hexa(out: PackedVector3Array, p: Array) -> void:
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		_tri(out, p[f[0]], p[f[1]], p[f[2]])
		_tri(out, p[f[0]], p[f[2]], p[f[3]])

static func _forma(out: PackedVector3Array, sh: Shape3D, xf: Transform3D, box: AABB) -> void:
	if sh is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (sh as ConvexPolygonShape3D).points
		if pts.size() == 8:
			var p := []
			for q in pts:
				p.append(xf * q)
			_hexa(out, p)
	elif sh is HeightMapShape3D:
		var hm := sh as HeightMapShape3D
		var w := hm.map_width
		var d := hm.map_depth
		var hs: PackedFloat32Array = hm.map_data
		if w < 2 or d < 2 or hs.size() < w * d:
			return
		# área em coordenadas do relevo (sem giro: só escala e posição)
		var inv := xf.affine_inverse()
		var c0 := inv * box.position
		var c1 := inv * box.end
		var ox := (w - 1) * 0.5
		var oz := (d - 1) * 0.5
		var i0 := clampi(int(floor(minf(c0.x, c1.x) + ox)) - 1, 0, w - 2)
		var i1 := clampi(int(ceil(maxf(c0.x, c1.x) + ox)) + 1, 0, w - 2)
		var j0 := clampi(int(floor(minf(c0.z, c1.z) + oz)) - 1, 0, d - 2)
		var j1 := clampi(int(ceil(maxf(c0.z, c1.z) + oz)) + 1, 0, d - 2)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var v00 := xf * Vector3(i - ox, hs[j * w + i], j - oz)
				var v10 := xf * Vector3(i + 1 - ox, hs[j * w + i + 1], j - oz)
				var v01 := xf * Vector3(i - ox, hs[(j + 1) * w + i], j + 1 - oz)
				var v11 := xf * Vector3(i + 1 - ox, hs[(j + 1) * w + i + 1], j + 1 - oz)
				_tri(out, v00, v10, v11)
				_tri(out, v00, v11, v01)
