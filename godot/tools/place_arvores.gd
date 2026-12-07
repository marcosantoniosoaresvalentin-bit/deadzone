## Ferramenta (roda no computador, não vai no jogo): escolhe onde fica cada árvore no mapa do clássico/ranqueado.
##   godot --headless --path . -s res://tools/place_arvores.gd
## Carrega o mapa inteiro (DZMap) e testa pontos espalhados: só fica onde
##  - o primeiro chão que o raio acha de cima é o terreno (nada de teto, ponte, laje, estrada ou calçada)
##  - está acima do mar e o chão é quase plano
##  - o solo em volta é grama (estrada de terra, rocha e areia ficam livres)
##  - não encosta em nada sólido: casa, muro, cerca, poste, rampa, pedra (tronco e copa testados separados)
##  - longe de onde aparecem os veículos e o helicóptero
## Bosques e campos abertos (ruído), ~3800 pés (9300 pesava demais no celular), distância mínima, tamanho e giro
## sorteados. Grava res://map/arvores.json: [x, y, z, giro, escala, ...] (lido por scripts/arvores.gd).
extends SceneTree

const OUT := "res://map/arvores.json"
const STEP := 7.0          # grade dos pontos testados (com sorteio dentro de cada casa)
const MIN_D := 14.0         # distância mínima entre dois pés
const SEED := 4417

var ss: PhysicsDirectSpaceState3D
var chao_rids: Array[RID] = []
var tiles := []            # [aabb global, origem, dicionário (ix, iz) -> cor]

func _init() -> void:
	var m = load("res://scripts/map.gd").new()
	root.add_child(m)
	m.build(false)
	_visual(m)
	for k in 4:
		await physics_frame
	ss = m.get_world_3d().direct_space_state
	_terrain(m)
	var V = load("res://scripts/vehicles.gd")
	var keep_out := []         # [x, z, raio]
	for b in V.BUGGY:
		keep_out.append([b[0], b[1], 16.0])
	for g in V.GLIDERS:
		keep_out.append([g[0], g[1], 25.0])
	keep_out.append([V.HELI_AT.x, V.HELI_AT.z, 40.0])
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.frequency = 0.0045
	noise.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var grid := {}             # vizinhança para a distância mínima
	var out := PackedFloat32Array()
	var tried := 0
	var why := {}
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for t in tiles:
		var bb: AABB = t[0]
		lo = Vector2(minf(lo.x, bb.position.x), minf(lo.y, bb.position.z))
		hi = Vector2(maxf(hi.x, bb.end.x), maxf(hi.y, bb.end.z))
	var x := lo.x
	while x < hi.x:
		var z := lo.y
		while z < hi.y:
			var p := Vector2(x + rng.randf() * STEP, z + rng.randf() * STEP)
			z += STEP
			var dens := clampf((noise.get_noise_2d(p.x, p.y) + 0.12) / 0.5, 0.0, 1.0)
			dens = 0.012 + 0.3 * dens * dens
			if rng.randf() > dens:
				continue
			tried += 1
			var r: Variant = _check(p, keep_out, grid)
			if r is String:
				why[r] = int(why.get(r, 0)) + 1
				continue
			var y: float = r
			var sc := rng.randf_range(0.8, 1.2)
			out.append_array([p.x, y, p.y, rng.randf() * TAU, sc])
			var cell := Vector2i(floori(p.x / MIN_D), floori(p.y / MIN_D))
			grid[cell] = (grid.get(cell, []) as Array) + [p]
		x += STEP
	var arr := []
	for v in out:
		arr.append(snappedf(v, 0.01))
	FileAccess.open(OUT, FileAccess.WRITE).store_string(JSON.stringify(arr))
	print("árvores: ", out.size() / 5, " (pontos testados ", tried, ") recusados: ", why)
	quit()

## estradas, calçadas, praças e o resto que só tem desenho (sem colisão no jogo) também contam como ocupado:
## ganham uma colisão provisória, só aqui na ferramenta
func _visual(n: Node) -> void:
	for c in n.get_children():
		_visual(c)
	if n is MeshInstance3D and n.name != "terreno" and not String(n.name).begins_with("sombra") and (n as MeshInstance3D).mesh:
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = (n as MeshInstance3D).mesh.create_trimesh_shape()
		b.add_child(cs)
		n.add_child(b)

## cor do terreno (pesos dos solos) de cada vértice, por bloco
func _terrain(m: Node) -> void:
	for t in m.get_children():
		var tr := t.get_node_or_null("terreno") as MeshInstance3D
		if tr == null:
			continue
		var ch := tr.get_node_or_null("chao") as CollisionObject3D
		if ch:
			chao_rids.append(ch.get_rid())
		var a := tr.mesh.surface_get_arrays(0)
		var Vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var xf := tr.global_transform
		var bb := xf * tr.mesh.get_aabb()
		var o := Vector2(bb.position.x, bb.position.z)
		var d := {}
		for i in Vs.size():
			var g := xf * Vs[i]
			d[Vector2i(roundi((g.x - o.x) / 4.0), roundi((g.z - o.y) / 4.0))] = C[i]
		tiles.append([bb, o, d])

## pior peso de grama nos vértices do terreno até ~6 m do ponto
func _grass(p: Vector2) -> float:
	for t in tiles:
		var bb: AABB = t[0]
		if p.x < bb.position.x or p.x > bb.end.x or p.y < bb.position.z or p.y > bb.end.z:
			continue
		var o: Vector2 = t[1]
		var d: Dictionary = t[2]
		var cx := roundi((p.x - o.x) / 4.0)
		var cz := roundi((p.y - o.y) / 4.0)
		var w := 1.0
		var n := 0
		for i in range(-1, 2):
			for j in range(-1, 2):
				var c = d.get(Vector2i(cx + i, cz + j))
				if c == null:
					continue
				var col: Color = c
				var s := col.r + col.g + col.b + col.a
				w = minf(w, col.r / maxf(s, 0.001))
				n += 1
		return w if n > 0 else 0.0
	return 0.0

var _trunk: CylinderShape3D
var _crown: CylinderShape3D

func _check(p: Vector2, keep_out: Array, grid: Dictionary) -> Variant:
	for k in keep_out:
		if p.distance_to(Vector2(k[0], k[1])) < float(k[2]):
			return "veículo"
	var cell := Vector2i(floori(p.x / MIN_D), floori(p.y / MIN_D))
	for i in range(-1, 2):
		for j in range(-1, 2):
			for q in grid.get(cell + Vector2i(i, j), []):
				if p.distance_to(q) < MIN_D:
					return "perto de outra"
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 600, p.y), Vector3(p.x, -60, p.y))
	var h := ss.intersect_ray(q)
	if h.is_empty():
		return "sem chão"
	if not chao_rids.has((h.collider as CollisionObject3D).get_rid()):
		return "coberto"
	var y: float = (h.position as Vector3).y
	if y < 2.2:
		return "praia/água"
	if (h.normal as Vector3).y < 0.9:
		return "inclinado"
	# chão em volta sem degrau (barranco, beira de rio)
	for a in 6:
		var off := Vector2(cos(a * TAU / 6.0), sin(a * TAU / 6.0)) * 3.0
		var h2 := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x + off.x, y + 30, p.y + off.y), Vector3(p.x + off.x, y - 30, p.y + off.y)))
		if h2.is_empty() or absf((h2.position as Vector3).y - y) > 1.2:
			return "degrau"
	if _grass(p) < 0.5:
		return "não é grama"
	if _trunk == null:
		_trunk = CylinderShape3D.new()
		_trunk.radius = 3.0
		_trunk.height = 4.5
		_crown = CylinderShape3D.new()
		_crown.radius = 6.0
		_crown.height = 10.0
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.exclude = chao_rids
	sq.shape = _trunk
	sq.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y + 1.75, p.y))
	if not ss.intersect_shape(sq, 1).is_empty():
		return "encosta em algo"
	sq.shape = _crown
	sq.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y + 8.5, p.y))
	if not ss.intersect_shape(sq, 1).is_empty():
		return "copa encosta em algo"
	return y
