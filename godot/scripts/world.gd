## Mapa de teste (ilha pequena ~700 m): terreno com relevo, mar, uma cidade e uma vila, estradas e árvores.
## Feito para ser LEVE no celular: o terreno é 1 malha, todas as casas são 1 malha, todas as estradas são 1 malha,
## e as árvores são desenhadas por instância (MultiMesh). Poucos "desenhos" por quadro.
class_name DZWorld
extends Node3D

const SIZE := 700.0          # lado do terreno (m)
const STEP := 4.0            # distância entre os pontos do terreno (m)
const N := int(SIZE / STEP) + 1
const TOWN := Vector2(0, 0)  # centro da cidade (chão plano)
const VILLAGE := Vector2(-170, 150)
const FLAT_H := 6.0

var noise := FastNoiseLite.new()
var heights := PackedFloat32Array()
var colliders: Node3D

func _init() -> void:
	noise.seed = 20251129
	noise.frequency = 0.004
	noise.fractal_octaves = 4

## altura "crua" do relevo (antes de achatar cidade/vila)
func _raw(x: float, z: float) -> float:
	var d := Vector2(x, z).length() / (SIZE * 0.5)
	var island := clampf(1.0 - pow(d, 3.0), 0.0, 1.0)          # borda vai para o mar
	var h := 3.0 + noise.get_noise_2d(x, z) * 22.0 + 10.0
	return lerpf(-8.0, h, island)

func _flat_k(x: float, z: float, c: Vector2, r: float) -> float:
	var d := Vector2(x, z).distance_to(c)
	return 1.0 - smoothstep(r, r + 40.0, d)

## altura do chão em qualquer ponto (igual à malha desenhada no centro de cada quadrado)
func height(x: float, z: float) -> float:
	var h := _raw(x, z)
	var k := maxf(_flat_k(x, z, TOWN, 95.0), _flat_k(x, z, VILLAGE, 45.0))
	return lerpf(h, FLAT_H, k)

## altura interpolada da grade (bate certinho com a malha)
func ground(x: float, z: float) -> float:
	var fx := (x + SIZE * 0.5) / STEP
	var fz := (z + SIZE * 0.5) / STEP
	var i := clampi(int(floor(fx)), 0, N - 2)
	var j := clampi(int(floor(fz)), 0, N - 2)
	var u := clampf(fx - i, 0.0, 1.0)
	var v := clampf(fz - j, 0.0, 1.0)
	var a := heights[j * N + i]
	var b := heights[j * N + i + 1]
	var c := heights[(j + 1) * N + i]
	var d := heights[(j + 1) * N + i + 1]
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)

func build() -> void:
	colliders = Node3D.new()
	add_child(colliders)
	heights.resize(N * N)
	for j in N:
		for i in N:
			var x := -SIZE * 0.5 + i * STEP
			var z := -SIZE * 0.5 + j * STEP
			heights[j * N + i] = height(x, z)
	_terrain()
	_sea()
	_town()
	_trees()

# ---------------- terreno ----------------
func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass := Color(0.36, 0.52, 0.24)
	var grass2 := Color(0.44, 0.56, 0.27)
	var sand := Color(0.82, 0.76, 0.57)
	var rock := Color(0.50, 0.49, 0.45)
	var dirt := Color(0.47, 0.39, 0.27)
	for j in N:
		for i in N:
			var x := -SIZE * 0.5 + i * STEP
			var z := -SIZE * 0.5 + j * STEP
			var h := heights[j * N + i]
			var hx := heights[j * N + mini(i + 1, N - 1)] - heights[j * N + maxi(i - 1, 0)]
			var hz := heights[mini(j + 1, N - 1) * N + i] - heights[maxi(j - 1, 0) * N + i]
			var slope := Vector2(hx, hz).length() / (2.0 * STEP)
			var c := grass.lerp(grass2, clampf(noise.get_noise_2d(x * 3.0, z * 3.0) * 0.5 + 0.5, 0.0, 1.0))
			if h < 1.6:
				c = sand
			elif slope > 0.55:
				c = rock
			elif _flat_k(x, z, TOWN, 95.0) > 0.9 or _flat_k(x, z, VILLAGE, 45.0) > 0.9:
				c = c.lerp(dirt, 0.25)
			st.set_color(c)
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, h, z))
	for j in N - 1:
		for i in N - 1:
			var a := j * N + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + N)
			st.add_index(a + 1); st.add_index(a + N + 1); st.add_index(a + N)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	mi.material_override = m
	add_child(mi)
	# chão sólido (física): mapa de alturas na mesma grade
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = N
	hm.map_depth = N
	hm.map_data = heights
	cs.shape = hm
	cs.scale = Vector3(STEP, 1.0, STEP)
	body.add_child(cs)
	colliders.add_child(body)

func _sea() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.36, 0.55)
	m.roughness = 0.15
	m.metallic = 0.3
	mi.material_override = m
	mi.position.y = 0.6
	add_child(mi)

# ---------------- cidade, vila e estradas (tudo numa malha só) ----------------
var _st: SurfaceTool
var _boxes: Array = []

func _box(c: Vector3, s: Vector3, col: Color, solid := true) -> void:
	var h := s * 0.5
	var p := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]
	var shade := [0.92, 0.92, 0.84, 0.84, 1.0, 0.6]
	for f in 6:
		var q: Array = faces[f]
		_st.set_color(col * shade[f])
		for k in [0, 1, 2, 0, 2, 3]:
			_st.add_vertex(c + p[q[k]])
	if solid:
		_boxes.append([c, s])

func _roof(c: Vector3, w: float, d: float, hh: float, col: Color) -> void:
	# telhado de duas águas ao longo de x
	var a := c + Vector3(-w * 0.5, 0, -d * 0.5)
	var b := c + Vector3(w * 0.5, 0, -d * 0.5)
	var e := c + Vector3(w * 0.5, 0, d * 0.5)
	var f := c + Vector3(-w * 0.5, 0, d * 0.5)
	var r1 := c + Vector3(-w * 0.5, hh, 0)
	var r2 := c + Vector3(w * 0.5, hh, 0)
	_st.set_color(col)
	for v in [a, r1, r2, a, r2, b, f, e, r2, f, r2, r1]:
		_st.add_vertex(v)
	_st.set_color(col * 0.8)
	for v in [a, f, r1, b, r2, e]:
		_st.add_vertex(v)

func _house(x: float, z: float, w: float, d: float, floors: int, wall: Color) -> void:
	var y := ground(x, z)
	var hh := 3.1 * floors
	_box(Vector3(x, y + hh * 0.5, z), Vector3(w, hh, d), wall)
	# janelas escuras (faixas)
	for fl in floors:
		var wy := y + 1.3 + fl * 3.1
		_box(Vector3(x, wy + 0.2, z - d * 0.5 - 0.02), Vector3(w * 0.7, 1.0, 0.05), Color(0.16, 0.2, 0.24), false)
		_box(Vector3(x, wy + 0.2, z + d * 0.5 + 0.02), Vector3(w * 0.7, 1.0, 0.05), Color(0.16, 0.2, 0.24), false)
	_box(Vector3(x, y + 1.05, z - d * 0.5 - 0.03), Vector3(1.0, 2.1, 0.06), Color(0.35, 0.24, 0.16), false)
	_roof(Vector3(x, y + hh, z), w + 0.6, d + 0.6, 1.8, Color(0.62, 0.27, 0.19))

func _road(pts: PackedVector2Array, width: float, col: Color) -> void:
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var dir := (b - a).normalized()
		var n := Vector2(-dir.y, dir.x) * width * 0.5
		var segs := maxi(1, int(a.distance_to(b) / 3.0))
		for s in segs:
			var p0 := a.lerp(b, float(s) / segs)
			var p1 := a.lerp(b, float(s + 1) / segs)
			var q := [p0 - n, p0 + n, p1 + n, p1 - n]
			var v := []
			for p in q:
				v.append(Vector3(p.x, ground(p.x, p.y) + 0.06, p.y))   # colada no chão em cada ponto
			_st.set_color(col)
			for i in [0, 2, 1, 0, 3, 2]:
				_st.add_vertex(v[i])

func _town() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_smooth_group(-1)   # faces retas (parede não fica com sombra borrada)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	var walls := [Color(0.85, 0.81, 0.74), Color(0.78, 0.72, 0.64), Color(0.72, 0.76, 0.74), Color(0.62, 0.32, 0.25), Color(0.88, 0.84, 0.72)]
	# ruas da cidade (grade) e estrada até a vila (terra)
	var asph := Color(0.23, 0.24, 0.26)
	for k in range(-2, 3):
		_road(PackedVector2Array([Vector2(-80, k * 36), Vector2(80, k * 36)]), 7.0, asph)
		_road(PackedVector2Array([Vector2(k * 36, -80), Vector2(k * 36, 80)]), 7.0, asph)
	_road(PackedVector2Array([Vector2(-80, 36), Vector2(-110, 70), Vector2(-150, 120), Vector2(-170, 150)]), 6.0, Color(0.52, 0.41, 0.28))
	# casas da cidade: um lote em cada quarteirão (sem encostar nas ruas)
	for i in range(-2, 2):
		for j in range(-2, 2):
			var cx := i * 36 + 18.0
			var cz := j * 36 + 18.0
			for sx in [-1, 1]:
				var w := rng.randf_range(9, 12)
				var d := rng.randf_range(8, 11)
				_house(cx + sx * 7.5, cz, w * 0.95 if w < 12 else 11.0, d, rng.randi_range(1, 2), walls[rng.randi() % walls.size()])
	# vila: casinhas em volta
	for k in 9:
		var a := k * TAU / 9.0 + rng.randf() * 0.3
		var r := rng.randf_range(18, 34)
		_house(VILLAGE.x + cos(a) * r, VILLAGE.y + sin(a) * r, rng.randf_range(8, 10), rng.randf_range(7, 9), 1, walls[rng.randi() % walls.size()])
	var mi := MeshInstance3D.new()
	_st.generate_normals()
	mi.mesh = _st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)
	# paredes sólidas
	var body := StaticBody3D.new()
	for bx in _boxes:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bx[1]
		cs.shape = sh
		cs.position = bx[0]
		body.add_child(cs)
	colliders.add_child(body)

# ---------------- árvores (por instância) ----------------
func _trees() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18; trunk.bottom_radius = 0.28; trunk.height = 3.0; trunk.radial_segments = 6
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0; crown.bottom_radius = 2.2; crown.height = 6.0; crown.radial_segments = 7
	var am := ArrayMesh.new()
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.33, 0.24, 0.16); mt.roughness = 1.0
	var mc := StandardMaterial3D.new(); mc.albedo_color = Color(0.2, 0.38, 0.17); mc.roughness = 1.0
	for pair in [[trunk, Transform3D(Basis(), Vector3(0, 1.5, 0)), mt], [crown, Transform3D(Basis(), Vector3(0, 5.5, 0)), mc]]:
		var s2 := SurfaceTool.new()
		s2.create_from(pair[0], 0)
		var arr := s2.commit_to_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var tr: Transform3D = pair[1]
		for v in verts.size():
			verts[v] = tr * verts[v]
		arr[Mesh.ARRAY_VERTEX] = verts
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, pair[2])
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var xs: Array = []
	for k in 6000:
		if xs.size() >= 1400:
			break
		var x := rng.randf_range(-SIZE * 0.45, SIZE * 0.45)
		var z := rng.randf_range(-SIZE * 0.45, SIZE * 0.45)
		var h := ground(x, z)
		if h < 2.2: continue
		if _flat_k(x, z, TOWN, 95.0) > 0.05 or _flat_k(x, z, VILLAGE, 45.0) > 0.05: continue
		if noise.get_noise_2d(x * 0.7 + 300, z * 0.7) < -0.05: continue   # clareiras
		var s := rng.randf_range(0.8, 1.35)
		xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, h - 0.2, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = am
	mm.instance_count = xs.size()
	for k in xs.size():
		mm.set_instance_transform(k, xs[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)
