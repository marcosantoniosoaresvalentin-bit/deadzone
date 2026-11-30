## Conversor do mapa (roda no computador, não vai no jogo):
## lê o que foi exportado do jogo antigo (alturas, solos, malhas em blocos de 256 m, instâncias, colisões)
## e grava as cenas dos blocos em res://map/tiles/ e os materiais em res://map/mats/.
## uso: godot --headless -s res://tools/build_map.gd -- <pasta mapx> <pasta mapb> [só=x_z,x_z,...]
##   (com "só=", remonta apenas esses blocos e usa os materiais que já existem em res://map/mats)
extends SceneTree

const TILE := 256.0
var SX: String
var SB: String
var mats: Array = []
var MATS_JSON: Array
var TERR: Dictionary
var H: PackedFloat32Array
var SPL: PackedByteArray
var terr_mat: ShaderMaterial

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	SX = args[0]
	SB = args[1]
	var only := {}
	if args.size() > 2 and args[2].begins_with("só="):
		for k in args[2].substr(3).split(","):
			only[k] = true
	DirAccess.make_dir_recursive_absolute("res://map/mats")
	DirAccess.make_dir_recursive_absolute("res://map/tiles")
	MATS_JSON = _json(SX + "/mats.json")
	TERR = _json(SX + "/terr.json")
	H = FileAccess.get_file_as_bytes(SX + "/terr_h4.bin").to_float32_array()   # alturas finais (já aplainadas), grade de 4 m
	SPL = FileAccess.get_file_as_bytes(SX + "/terr_spl.bin")
	if only.is_empty():
		_materials()
	else:
		_load_materials()
	var tiles := {}
	# blocos com malha
	for f in DirAccess.get_files_at(SB):
		if f.ends_with(".json"):
			tiles[f.substr(2, f.length() - 7)] = true
	# blocos com terreno acima do fundo do mar
	var NX: int = TERR.NX4
	var NZ: int = TERR.NZ4
	for j in NZ:
		for i in NX:
			if H[j * NX + i] > -12.0:
				var x: float = TERR.OX + i * TERR.S4
				var z: float = TERR.OZ + j * TERR.S4
				tiles["%d_%d" % [floori(x / TILE), floori(z / TILE)]] = true
	# instâncias por bloco
	var inst := {}
	for it in _json(SX + "/inst.json"):
		var k: String = it[0]
		if not inst.has(k):
			inst[k] = []
		inst[k].append(it)
		tiles[k] = true
	var geos: Array = _json(SX + "/geos.json")
	var gmesh := {}
	# colisões por bloco
	var col: Dictionary = _json(SX + "/col.json")
	var cbox := {}
	for b in col.box:
		var k := "%d_%d" % [floori((b[0] + b[1]) * 0.5 / TILE), floori((b[2] + b[3]) * 0.5 / TILE)]
		if not cbox.has(k):
			cbox[k] = []
		cbox[k].append(b)
	for f in col.flr:
		if null in f:
			continue
		var k := "%d_%d" % [floori((f[0] + f[1]) * 0.5 / TILE), floori((f[2] + f[3]) * 0.5 / TILE)]
		if not cbox.has(k):
			cbox[k] = []
		cbox[k].append([f[0], f[1], f[2], f[3], f[4] - 0.25, f[4]])
	var names := []
	print("chaves ", tiles.size(), " inst ", inst.size(), " col ", cbox.size())
	var tri := 0
	if not only.is_empty():
		names = JSON.parse_string(FileAccess.get_file_as_string("res://map/tiles.json"))
	for k in tiles.keys():
		if not only.is_empty() and not only.has(k):
			continue
		if names.size() % 20 == 0:
			print("bloco ", names.size(), " ", k)
		var root := Node3D.new()
		root.name = "t_" + k
		var t := _terrain_tile(k)
		if t:
			root.add_child(t)
			t.owner = root
			for c in t.get_children():
				c.owner = root
				for cc in c.get_children():
					cc.owner = root
		if FileAccess.file_exists(SB + "/t_" + k + ".json"):
			tri += _meshes(root, k)
		if inst.has(k):
			_instances(root, inst[k], geos, gmesh)
		if cbox.has(k):
			_colliders(root, cbox[k])
		if root.get_child_count() == 0:
			root.free()
			continue
		var ps := PackedScene.new()
		ps.pack(root)
		ResourceSaver.save(ps, "res://map/tiles/t_" + k + ".scn", ResourceSaver.FLAG_COMPRESS)
		if not names.has(k):
			names.append(k)
		root.free()
	var fo := FileAccess.open("res://map/tiles.json", FileAccess.WRITE)
	fo.store_string(JSON.stringify(names))
	print("blocos ", names.size(), " triângulos ", tri)
	quit()

func _json(p: String):
	return JSON.parse_string(FileAccess.get_file_as_string(p))

## materiais já gravados (remontar só alguns blocos sem mudar os outros)
func _load_materials() -> void:
	for i in MATS_JSON.size():
		mats.append(load("res://map/mats/m_%d.tres" % i))
	terr_mat = load("res://map/mats/terrain.tres")

func _materials() -> void:
	var i := 0
	for d in MATS_JSON:
		var m := StandardMaterial3D.new()
		if d.get("color") != null:
			m.albedo_color = Color(d.get("color"))
		if int(d.get("map")) >= 0 and FileAccess.file_exists("res://map/tex/tex_%d.png" % int(d.get("map"))):
			m.albedo_texture = load("res://map/tex/tex_%d.png" % int(d.get("map")))
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = float(d.get("rough")) if d.get("rough") != null else 1.0
		m.metallic = float(d.get("metal")) if d.get("metal") != null else 0.0
		if int(d.get("vcol")) == 1:
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = false
		if int(d.get("transp")) == 1 and float(d.get("op")) < 0.99:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = float(d.get("op"))
		if d.get("alphaTest") != null and float(d.get("alphaTest")) > 0.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = float(d.get("alphaTest"))
		if int(d.get("side")) == 2:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		elif int(d.get("side")) == 1:
			m.cull_mode = BaseMaterial3D.CULL_FRONT
		if d.get("type") == "MeshBasicMaterial":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if d.get("emis") != null and d.get("emis") != "#000000" and float(d.get("emisI")) > 0.0:
			m.emission_enabled = true
			m.emission = Color(d.get("emis"))
			m.emission_energy_multiplier = float(d.get("emisI"))
		ResourceSaver.save(m, "res://map/mats/m_%d.tres" % i)
		mats.append(load("res://map/mats/m_%d.tres" % i))
		i += 1
	terr_mat = ShaderMaterial.new()
	terr_mat.shader = load("res://map/shaders/terrain.gdshader")
	var tx: Dictionary = TERR.tex
	for pair in [["t_grass", "grass"], ["t_dirt", "tDirt"], ["t_rock", "tRock"], ["t_sand", "tSand"]]:
		terr_mat.set_shader_parameter(pair[0], load("res://map/tex/tex_%d.png" % int(tx[pair[1]])))
	ResourceSaver.save(terr_mat, "res://map/mats/terrain.tres")
	terr_mat = load("res://map/mats/terrain.tres")

func _hgt(i: int, j: int) -> float:
	var NX: int = TERR.NX4
	i = clampi(i, 0, NX - 1)
	j = clampi(j, 0, int(TERR.NZ4) - 1)
	return H[j * NX + i]

## terreno do bloco: grade de 8 m com pesos dos solos na cor do vértice + colisão de altura
func _terrain_tile(k: String) -> Node3D:
	var p := k.split("_")
	var tx := int(p[0])
	var tz := int(p[1])
	var S: float = TERR.S4
	var OX: float = TERR.OX
	var OZ: float = TERR.OZ
	var i0 := int(ceil((tx * TILE - OX) / S))
	var i1 := int(floor(((tx + 1) * TILE - OX) / S))
	var j0 := int(ceil((tz * TILE - OZ) / S))
	var j1 := int(floor(((tz + 1) * TILE - OZ) / S))
	i1 = mini(i1 + 1, int(TERR.NX4) - 1)   # encosta no próximo bloco (sem fresta)
	j1 = mini(j1 + 1, int(TERR.NZ4) - 1)
	i0 = maxi(i0, 0)
	j0 = maxi(j0, 0)
	if i1 <= i0 or j1 <= j0:
		return null
	var any := false
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			if _hgt(i, j) > -12.0:
				any = true
	if not any:
		return null
	var w := i1 - i0 + 1
	var d := j1 - j0 + 1
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cols := PackedColorArray()
	var NX: int = TERR.NX
	var C := Vector3((tx + 0.5) * TILE, 0, (tz + 0.5) * TILE)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			verts.append(Vector3(OX + i * S, _hgt(i, j), OZ + j * S) - C)
			var n := Vector3(_hgt(i - 1, j) - _hgt(i + 1, j), 2.0 * S, _hgt(i, j - 1) - _hgt(i, j + 1)).normalized()
			nrm.append(n)
			var q := (clampi(j / 2, 0, int(TERR.NZ) - 1) * NX + clampi(i / 2, 0, NX - 1)) * 4
			cols.append(Color(SPL[q] / 255.0, SPL[q + 1] / 255.0, SPL[q + 2] / 255.0, SPL[q + 3] / 255.0))
	var idx := PackedInt32Array()
	for j in d - 1:
		for i in w - 1:
			var a := j * w + i
			idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, terr_mat)
	var mi := MeshInstance3D.new()
	mi.name = "terreno"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = C
	# colisão: mapa de alturas (escala 8 m: alturas divididas por 8)
	var body := StaticBody3D.new()
	body.name = "chao"
	var cs := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = w
	hs.map_depth = d
	var hd := PackedFloat32Array()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			hd.append(_hgt(i, j) / S)
	hs.map_data = hd
	cs.shape = hs
	cs.scale = Vector3(S, S, S)
	cs.position = Vector3(OX + (i0 + (w - 1) * 0.5) * S, 0, OZ + (j0 + (d - 1) * 0.5) * S) - C
	body.add_child(cs)
	mi.add_child(body)
	return mi

## prédios, estradas e objetos do bloco: uma malha "fora" (vista de longe) e uma "dentro" (só de perto)
func _meshes(root: Node3D, k: String) -> int:
	var meta: Array = _json(SB + "/t_" + k + ".json")
	var f := FileAccess.open(SB + "/t_" + k + ".bin", FileAccess.READ)
	var lay := {"out": ArrayMesh.new(), "in": ArrayMesh.new()}
	var pp := k.split("_")
	var C := Vector3((int(pp[0]) + 0.5) * TILE, 0, (int(pp[1]) + 0.5) * TILE)
	var tri := 0
	for s in meta:
		f.seek(int(s.off))
		var nv: int = s.nv
		var ni: int = s.ni
		var P := f.get_buffer(nv * 12).to_float32_array()
		var N := f.get_buffer(nv * 12).to_float32_array()
		var U := f.get_buffer(nv * 8).to_float32_array()
		var CC := f.get_buffer(nv * 12).to_float32_array()
		var I := f.get_buffer(ni * 4).to_int32_array()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var u := PackedVector2Array()
		var c := PackedColorArray()
		v.resize(nv)
		n.resize(nv)
		u.resize(nv)
		c.resize(nv)
		for q in nv:
			v[q] = Vector3(P[q * 3], P[q * 3 + 1], P[q * 3 + 2]) - C
			n[q] = Vector3(N[q * 3], N[q * 3 + 1], N[q * 3 + 2])
			u[q] = Vector2(U[q * 2], U[q * 2 + 1])
			c[q] = Color(CC[q * 3], CC[q * 3 + 1], CC[q * 3 + 2])
		# Godot desenha no sentido contrário do three.js: inverte a ordem dos triângulos
		for q in range(0, ni, 3):
			var t1 := I[q + 1]
			I[q + 1] = I[q + 2]
			I[q + 2] = t1
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = u
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = I
		var m: ArrayMesh = lay[s.lay]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		m.surface_set_material(m.get_surface_count() - 1, mats[int(s.mat)])
		tri += ni / 3
	for L in ["out", "in"]:
		var m: ArrayMesh = lay[L]
		if m.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "predios" if L == "out" else "interior"
		mi.mesh = m
		mi.position = C
		if L == "in":
			mi.visibility_range_end = 70.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.visibility_range_end = 1500.0
		root.add_child(mi)
		mi.owner = root
	return tri

## árvores, arbustos, pedras e objetos repetidos: MultiMesh (um desenho para todos)
func _instances(root: Node3D, list: Array, geos: Array, gmesh: Dictionary) -> void:
	var pp := String(list[0][0]).split("_")
	var C := Vector3((int(pp[0]) + 0.5) * TILE, 0, (int(pp[1]) + 0.5) * TILE)
	var groups := {}
	for it in list:
		var key := "%d_%d" % [int(it[1]), int(it[2])]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(it)
	for key in groups:
		var L: Array = groups[key]
		var gid := int(L[0][1])
		var mid := int(L[0][2])
		var mesh := _geo_mesh(geos, gid, mid, gmesh)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = L[0][4] != null
		mm.mesh = mesh
		mm.instance_count = L.size()
		var big := 0.0
		for q in L.size():
			var e: Array = L[q][3]
			var b := Basis(Vector3(e[0], e[1], e[2]), Vector3(e[4], e[5], e[6]), Vector3(e[8], e[9], e[10]))
			mm.set_instance_transform(q, Transform3D(b, Vector3(e[12], e[13], e[14]) - C))
			big = maxf(big, b.get_scale().y)
			if mm.use_colors:
				var cc: Array = L[q][4]
				mm.set_instance_color(q, Color(cc[0], cc[1], cc[2]))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "inst_" + key
		mmi.multimesh = mm
		mmi.position = C
		var size := mesh.get_aabb().size.length() * big
		mmi.visibility_range_end = clampf(size * 120.0, 120.0, 1100.0)
		if size < 2.0:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		mmi.owner = root

func _geo_mesh(geos: Array, gid: int, mid: int, cache: Dictionary) -> ArrayMesh:
	var key := "%d_%d" % [gid, mid]
	if cache.has(key):
		return cache[key]
	var g: Dictionary = geos[gid]
	var P: Array = g.p
	var nv := P.size() / 3
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	for q in nv:
		v.append(Vector3(P[q * 3], P[q * 3 + 1], P[q * 3 + 2]))
		if g.n.size() > 0:
			n.append(Vector3(g.n[q * 3], g.n[q * 3 + 1], g.n[q * 3 + 2]))
		if g.u.size() > 0:
			u.append(Vector2(g.u[q * 2], g.u[q * 2 + 1]))
		if g.c.size() > 0:
			c.append(Color(g.c[q * 3], g.c[q * 3 + 1], g.c[q * 3 + 2]))
	var I := PackedInt32Array(g.i)
	for q in range(0, I.size(), 3):
		var t1 := I[q + 1]
		I[q + 1] = I[q + 2]
		I[q + 2] = t1
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	if n.size() > 0:
		arr[Mesh.ARRAY_NORMAL] = n
	if u.size() > 0:
		arr[Mesh.ARRAY_TEX_UV] = u
	if c.size() > 0:
		arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mats[mid])
	cache[key] = m
	return m

## paredes, muros e pisos: caixas de colisão
func _colliders(root: Node3D, list: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "colisao"
	for b in list:
		var yb: float = b[4]
		var yt: float = minf(b[5], yb + 60.0) if b[5] < 900.0 else yb + 60.0
		if b[4] < -40.0:
			yb = -20.0
		var sz := Vector3(b[1] - b[0], yt - yb, b[3] - b[2])
		if sz.x < 0.01 or sz.y < 0.01 or sz.z < 0.01:
			continue
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		cs.position = Vector3((b[0] + b[1]) * 0.5, (yb + yt) * 0.5, (b[2] + b[3]) * 0.5)
		body.add_child(cs)
	root.add_child(body)
	body.owner = root
	for c in body.get_children():
		c.owner = root
