## Ferramenta (roda no computador, não vai no jogo): árvore leve a partir do modelo do dono do jogo.
## O original (~5 milhões de vértices, 286 MB) não fica no projeto. Passos:
##  1. godot --headless -s res://tools/build_arvore.gd -- dados <arvore.glb> <pasta>
##       reduz no Godot e grava <pasta>/raw.bin (+ lod4.res para as fotos)
##  2. python3 tools/arvore_prep.py <pasta> <textura albedo do glb>       (tronco, tufos de folhas)
##  3. godot --path . -s res://tools/build_arvore.gd -- fotos <pasta>     (com tela: fotografa tufos e a árvore inteira)
##  4. python3 tools/arvore_atlas.py <pasta> <textura albedo do glb>       (monta folhas.png e casca.png)
##  5. godot --headless --path . --import
##  6. godot --headless -s res://tools/build_arvore.gd -- malhas <pasta>  (grava os modelos)
## Resultado em res://assets/props/arvore/: perto.res (tronco ~1200 triângulos + 170 tufos de placas),
## meio.res (tronco ~350 + 55 tufos), longe.res (duas placas cruzadas com a foto da árvore), materiais e texturas.
## Medidas: metros, base do tronco na origem, ~10 m de altura (o mapa ainda escala cada pé).
extends SceneTree

const OUT := "res://assets/props/arvore/"
const HEIGHT := 10.0
const IMP := 512

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	match a[0]:
		"dados": _dados(a[1], a[2])
		"fotos": await _fotos(a[1])
		"malhas": _malhas(a[1])
	quit()

# ---------------- 1. reduzir ----------------
func _dados(glb: String, dir: String) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(glb, st)
	var im: ImporterMesh = (st.get_meshes()[0] as GLTFMesh).mesh
	var arr := im.get_surface_arrays(0)
	im.generate_lods(25.0, 60.0, [])
	var idx := im.get_surface_lod_indices(0, im.get_surface_lod_count(0) - 1)
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var UV: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var f := FileAccess.open(dir + "/raw.bin", FileAccess.WRITE)
	f.store_32(V.size()); f.store_32(idx.size())
	f.store_buffer(V.to_byte_array()); f.store_buffer(UV.to_byte_array()); f.store_buffer(idx.to_byte_array())
	f.close()
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, im.get_surface_material(0))
	ResourceSaver.save(m, dir + "/lod4.res")

static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var nv := f.get_32()
	var ni := f.get_32()
	var V := f.get_buffer(nv * 12).to_float32_array()
	var UV := f.get_buffer(nv * 8).to_float32_array()
	var I := f.get_buffer(ni * 4).to_int32_array()
	var pv := PackedVector3Array()
	var pu := PackedVector2Array()
	for i in nv:
		pv.append(Vector3(V[i * 3], V[i * 3 + 1], V[i * 3 + 2]))
		pu.append(Vector2(UV[i * 2], UV[i * 2 + 1]))
	return {"V": pv, "UV": pu, "I": I}

# ---------------- 3. fotos ----------------
func _fotos(dir: String) -> void:
	var img := Image.load_from_file(dir + "/albedo_1k.png")
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	var shots := []
	for tag in ["a", "b"]:
		var d := _read(dir + "/card_%s.bin" % tag)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = d.V
		arr[Mesh.ARRAY_TEX_UV] = d.UV
		arr[Mesh.ARRAY_INDEX] = d.I
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.generate_normals()
		var m := st.commit()
		m.surface_set_material(0, mat)
		shots.append([m, Transform3D.IDENTITY, 2.0, Vector3(0, 0, 3), "card_" + tag])
	var tree: Mesh = load(dir + "/lod4.res")
	tree.surface_set_material(0, mat)
	var bb := tree.get_aabb()
	var size := maxf(bb.size.x, bb.size.y) * 1.02
	var c := bb.get_center()
	shots.append([tree, Transform3D(Basis.IDENTITY, -c), size, Vector3(0, 0, 3), "imp_frente"])
	shots.append([tree, Transform3D(Basis.IDENTITY, -c), maxf(bb.size.z, bb.size.y) * 1.02, Vector3(3, 0, 0), "imp_lado"])
	for s in shots:
		var vp := SubViewport.new()
		vp.size = Vector2i(IMP, IMP)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_CLEAR_COLOR
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(1, 1, 1)
		env.environment.ambient_light_energy = 0.75
		vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.light_energy = 0.55
		vp.add_child(sun)
		sun.look_at_from_position((s[3] as Vector3) + Vector3(0, 2.5, 0), Vector3.ZERO)
		var mi := MeshInstance3D.new()
		mi.mesh = s[0]
		mi.transform = s[1]
		vp.add_child(mi)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = s[2]
		vp.add_child(cam)
		cam.look_at_from_position(s[3], Vector3.ZERO)
		for k in 8:
			await process_frame
		var im := vp.get_texture().get_image()
		im.save_png(dir + "/%s.png" % s[4])
		vp.queue_free()
	var info := JSON.parse_string(FileAccess.get_file_as_string(dir + "/info.json")) as Dictionary
	info["imp"] = {"c": [c.x, c.y, c.z], "w": size, "wz": maxf(bb.size.z, bb.size.y) * 1.02}
	FileAccess.open(dir + "/info.json", FileAccess.WRITE).store_string(JSON.stringify(info))

# ---------------- 6. malhas ----------------
var info: Dictionary
var sc := 1.0
var base := Vector3.ZERO

func _p(v: Vector3) -> Vector3:
	return (v - base) * sc

func _malhas(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	info = JSON.parse_string(FileAccess.get_file_as_string(dir + "/info.json"))
	base = Vector3(info.base[0], info.base[1], info.base[2])
	sc = HEIGHT / (float(info.top) - base.y)
	var cards: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/cards.json"))
	# materiais
	var casca := ShaderMaterial.new()
	casca.shader = load(OUT + "casca.gdshader")
	casca.set_shader_parameter("tex", load(OUT + "casca.png"))
	casca.resource_name = "casca"
	ResourceSaver.save(casca, OUT + "casca.tres")
	var folhas := ShaderMaterial.new()
	folhas.shader = load(OUT + "folhas.gdshader")
	folhas.set_shader_parameter("tex", load(OUT + "folhas.png"))
	folhas.resource_name = "folhas"
	ResourceSaver.save(folhas, OUT + "folhas.tres")
	casca = load(OUT + "casca.tres")
	folhas = load(OUT + "folhas.tres")
	# tronco: o Godot reduz a casca em níveis; escolhe o mais perto do alvo
	var bd := _read(dir + "/bark.bin")
	var barr := []
	barr.resize(Mesh.ARRAY_MAX)
	# tronco sem juntar vértices (juntar estragava as UVs e a redução virava uma ponta)
	var bv := PackedVector3Array()
	for v in bd.V:
		bv.append(_p(v))
	barr[Mesh.ARRAY_VERTEX] = bv
	barr[Mesh.ARRAY_TEX_UV] = bd.UV
	barr[Mesh.ARRAY_INDEX] = bd.I
	var bst := SurfaceTool.new()
	bst.create_from_arrays(barr)
	bst.index()
	bst.generate_normals()
	barr = bst.commit_to_arrays()
	var crown := Vector3(0, 0, 0)
	var n0 := 0
	for c in cards.lod0:
		crown += _p(Vector3(c.c[0], c.c[1], c.c[2]))
		n0 += 1
	crown /= maxi(n0, 1)
	for lv in [["perto", 0, cards.lod0, 3], ["meio", 330, cards.lod1, 2]]:
		var target: int = lv[1]
		# perto: tronco inteiro; meio: só abaixo de target/100 metros
		var rs := SurfaceTool.new()
		rs.create_from_arrays(barr)
		rs.index()
		var best: PackedInt32Array = barr[Mesh.ARRAY_INDEX]
		if target > 0:
			# de longe só aparece o tronco grosso: fica a parte de baixo (os galhos de cima ficam na copa)
			var BV: PackedVector3Array = barr[Mesh.ARRAY_VERTEX]
			var low := PackedInt32Array()
			for t in range(0, best.size(), 3):
				if (BV[best[t]].y + BV[best[t + 1]].y + BV[best[t + 2]].y) / 3.0 < float(target) / 100.0:
					low.append_array([best[t], best[t + 1], best[t + 2]])
			best = low
		var a2 := barr.duplicate()
		a2[Mesh.ARRAY_INDEX] = best
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
		mesh.surface_set_material(0, casca)
		mesh.surface_set_name(0, "casca")
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _cards(lv[2], int(lv[3]), crown))
		mesh.surface_set_material(1, folhas)
		mesh.surface_set_name(1, "folhas")
		print(lv[0], ": tronco ", best.size() / 3, " + folhas ", (lv[2] as Array).size() * int(lv[3]) * 2, " triângulos, aabb ", mesh.get_aabb())
		ResourceSaver.save(mesh, OUT + "%s.res" % lv[0], ResourceSaver.FLAG_COMPRESS)
	# longe: duas placas cruzadas com as fotos (frente e lado)
	var imp: Dictionary = info.imp
	var ic := _p(Vector3(imp.c[0], imp.c[1], imp.c[2]))
	var w := float(imp.w) * sc
	var wz := float(imp.wz) * sc
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# normais para cima: as duas placas iluminam igual (sem a faixa escura no meio)
	var below := ic - Vector3(0, 1000, 0)
	_quad(st, ic, Vector3(w * 0.5, 0, 0), Vector3(0, w * 0.5, 0), Rect2(0.5, 0.0, 0.5, 0.5), below)
	_quad(st, ic, Vector3(0, 0, -wz * 0.5), Vector3(0, wz * 0.5, 0), Rect2(0.5, 0.5, 0.5, 0.5), below)
	var lm := ArrayMesh.new()
	st.commit(lm)
	lm.surface_set_material(0, folhas)
	ResourceSaver.save(lm, OUT + "longe.res", ResourceSaver.FLAG_COMPRESS)
	print("longe: ", lm.get_aabb())

## redução por grade (só para o nível do meio): vértices na mesma célula viram um; somem os triângulos que fecham
func _cluster(arr: Array, idx: PackedInt32Array, cell: float) -> PackedInt32Array:
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var rep := {}
	var cid := PackedInt32Array()
	for i in V.size():
		var k := Vector3i(floori(V[i].x / cell), floori(V[i].y / cell), floori(V[i].z / cell))
		if not rep.has(k):
			rep[k] = i
		cid.append(rep[k])
	var out := PackedInt32Array()
	var seen := {}
	for t in range(0, idx.size(), 3):
		var a := cid[idx[t]]
		var b := cid[idx[t + 1]]
		var c := cid[idx[t + 2]]
		if a == b or b == c or a == c:
			continue
		var key := Vector3i(mini(a, mini(b, c)), a + b + c, maxi(a, maxi(b, c)))
		if seen.has(key):
			continue
		seen[key] = true
		out.append_array([a, b, c])
	return out

## placa (dupla face pelo material): centro, meio-eixo u, meio-eixo v, região do atlas; normal "para fora da copa"
func _quad(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, r: Rect2, crown: Vector3) -> void:
	var P := [c - u - v, c + u - v, c + u + v, c - u + v]
	var T := [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.position.y)]
	for k in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = P[k]
		var n := ((p - crown) * Vector3(1, 0.6, 1)).normalized() * 0.75 + Vector3.UP * 0.45
		st.set_normal(n.normalized())
		st.set_uv(T[k])
		st.set_color(Color(1, 1, 1, clampf(p.y / (HEIGHT * 0.9), 0.0, 1.0)))   # alfa = quanto balança no vento
		st.add_vertex(p)

## tufos: cada um vira "per" placas quadradas cruzadas no plano do tufo, com uma das duas fotos de folhas girada
func _cards(list: Array, per: int, crown: Vector3) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for c in list:
		var ctr := _p(Vector3(c.c[0], c.c[1], c.c[2]))
		var e1 := Vector3(c.e1[0], c.e1[1], c.e1[2])
		var e2 := Vector3(c.e2[0], c.e2[1], c.e2[2])
		var e3 := Vector3(c.e3[0], c.e3[1], c.e3[2])
		var h := float(c.s) * sc * 0.5 * (1.7 if per >= 3 else 2.1)
		var frames := [[e1, e2], [e1, e3], [e2, e3]]
		for k in per:
			var f: Array = frames[k]
			var ang := rng.randf() * TAU
			var u: Vector3 = ((f[0] as Vector3) * cos(ang) + (f[1] as Vector3) * sin(ang)) * h
			var v: Vector3 = ((f[1] as Vector3) * cos(ang) - (f[0] as Vector3) * sin(ang)) * h
			var r := Rect2(0.0, 0.0 if rng.randf() < 0.5 else 0.5, 0.5, 0.5)
			_quad(st, ctr, u, v, r, crown)
	return st.commit_to_arrays()
