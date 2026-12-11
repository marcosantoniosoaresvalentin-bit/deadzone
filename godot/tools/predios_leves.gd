## Prédios mais leves para celular fraco (roda no computador, não vai no jogo). Rodar depois de tools/lod_tiles.gd:
##   godot --headless --path . -s res://tools/predios_leves.gd -- textura     (Texture2DArray das texturas dos prédios)
##   godot --headless --path . --import
##   godot --headless --path . -s res://tools/predios_leves.gd [-- só=x_z,x_z]
## O que muda em cada res://map/tiles/t_*.scn:
## 1) Materiais juntos: cada bloco tinha 13 a 20 materiais nos prédios (uma chamada de desenho cada). As texturas
##    (todas de até 256 px) vão para uma Texture2DArray (map/tex/predios_array.png) e cada vértice diz a camada, a
##    aspereza, o metal e o empurrão de profundidade das superfícies deitadas (map/shaders/predios.gdshaderinc).
##    Os de dois lados viram triângulos duplicados virados. Sobra 1 chamada (+1 nas grades com recorte).
## 2) Folhas/maçanetas das portas e o vidro que vinham "assados" saem das malhas: doors.gd e glass.gd já os
##    escondiam (desenhando fora da tela, mas gastando chamada de desenho) e desenham os de verdade.
## 3) Níveis de longe (LOD): os do próprio Godot (ImporterMesh.generate_lods, como tools/lod_tiles.gd já fazia por
##    material). Ele só solda vértices com a mesma UV/normal, então as emendas de textura ficam inteiras e a troca
##    de nível só acontece bem longe (avião, paraquedas). Simplificar ignorando as emendas tirava mais triângulos,
##    mas de longe a textura ficava esticada/riscada; respeitando as emendas, perto não sobra o que tirar (as
##    paredes já são caixas). De perto quem tira peso são as faixas de distância de main.gd (detalhes, paredes de
##    dentro e interiores) e as mipmaps da Texture2DArray (as texturas soltas não tinham).
extends SceneTree

const DROP := ["m_0.tres", "m_1.tres", "m_13.tres", "m_52.tres"]
const CAMADA := ["camada.gdshader", "camada_2l.gdshader"]
const ARR_PNG := "res://map/tex/predios_array.png"
const ARR_JSON := "res://map/tex/predios_array.json"
const MAT_OP := "res://map/mats/predios.tres"
const MAT_SC := "res://map/mats/predios_recorte.tres"
const LADO := 256
const MIN_TRIS := 600               # igual a tools/lod_tiles.gd
const KEEP_FLAGS := (1 << 29) | (0xFFF << 13)     # atributos comprimidos + formatos dos canais extras (lod_tiles.gd)

var layers := {}
var infos := {}
var mat_op: Material
var mat_sc: Material
var stats := {"antes": 0, "depois": 0, "lod": 0, "draw_antes": 0, "draw_depois": 0}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("textura"):
		_textura()
		quit()
		return
	var only := {}
	for a in args:
		if a.begins_with("só="):
			for k in a.substr(3).split(","):
				only["t_" + k] = true
	layers = JSON.parse_string(FileAccess.get_file_as_string(ARR_JSON))
	_materiais()
	var t0 := Time.get_ticks_msec()
	for f in DirAccess.get_files_at("res://map/tiles"):
		if not f.ends_with(".scn") or (not only.is_empty() and not only.has(f.get_basename())):
			continue
		var p := "res://map/tiles/" + f
		var root: Node = load(p).instantiate()
		var pr := root.get_node_or_null("predios") as MeshInstance3D
		if pr and pr.mesh and pr.mesh.get_surface_count() > 0 and pr.mesh.surface_get_material(0) and pr.mesh.surface_get_material(0).resource_path == MAT_OP:
			print("bloco ", f, " já feito (volte o arquivo pelo git para refazer)")
			root.free()
			continue
		_bloco(root)
		var ps := PackedScene.new()
		ps.pack(root)
		ResourceSaver.save(ps, p, ResourceSaver.FLAG_COMPRESS)
		root.free()
		print("bloco ", f, " ok")
	print("prédios: ", stats.antes, " triângulos -> ", stats.depois, " (nível mais leve: ", stats.lod, "); superfícies ", stats.draw_antes, " -> ", stats.draw_depois, " (", (Time.get_ticks_msec() - t0) / 1000, " s)")
	quit()

# ---------------- textura e materiais ----------------
func _alvo(nm: String) -> bool:
	return nm == "predios" or nm.begins_with("predios_det") or nm.begins_with("predios_par")

func _textura() -> void:
	var texs := {}
	for f in DirAccess.get_files_at("res://map/tiles"):
		if not f.ends_with(".scn"):
			continue
		var root: Node = load("res://map/tiles/" + f).instantiate()
		for c in root.get_children():
			if c is MeshInstance3D and _alvo(String(c.name)):
				var m: Mesh = (c as MeshInstance3D).mesh
				for s in m.get_surface_count():
					var inf := _info(m.surface_get_material(s))
					if (inf.kind == "op" or inf.kind == "sc") and inf.tex != "":
						texs[inf.tex] = true
		root.free()
	var lista: Array = texs.keys()
	lista.sort_custom(func(a, b): return String(a).naturalnocasecmp_to(b) < 0)
	var img := Image.create(LADO, LADO * (lista.size() + 1), false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(0, 0, LADO, LADO), Color.WHITE)
	var d := {}
	for i in lista.size():
		var src := Image.load_from_file(ProjectSettings.globalize_path(lista[i]))
		src.convert(Image.FORMAT_RGBA8)
		if src.get_width() != LADO or src.get_height() != LADO:
			src.resize(LADO, LADO, Image.INTERPOLATE_BILINEAR)
		img.blit_rect(src, Rect2i(0, 0, LADO, LADO), Vector2i(0, LADO * (i + 1)))
		d[lista[i]] = i + 1
	img.save_png(ProjectSettings.globalize_path(ARR_PNG))
	var f := FileAccess.open(ARR_PNG + ".import", FileAccess.WRITE)
	f.store_string("[remap]\n\nimporter=\"2d_array_texture\"\ntype=\"CompressedTexture2DArray\"\n\n[params]\n\n"
		+ "compress/mode=0\ncompress/high_quality=false\ncompress/lossy_quality=0.7\ncompress/hdr_compression=1\n"
		+ "compress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nslices/horizontal=1\nslices/vertical=%d\n" % (lista.size() + 1))
	f.close()
	var j := FileAccess.open(ARR_JSON, FileAccess.WRITE)
	j.store_string(JSON.stringify(d, "\t", true))
	j.close()
	print("textura: ", lista.size() + 1, " camadas ", lista)

func _materiais() -> void:
	var arr: Texture = load(ARR_PNG)
	for pr in [[MAT_OP, "res://map/shaders/predios.gdshader"], [MAT_SC, "res://map/shaders/predios_recorte.gdshader"]]:
		var m := ShaderMaterial.new()
		m.shader = load(pr[1])
		m.set_shader_parameter("tex", arr)
		ResourceSaver.save(m, pr[0])
	mat_op = load(MAT_OP)
	mat_sc = load(MAT_SC)

## o que fazer com cada material: drop (sai), op (junta no opaco), sc (junta no recorte) ou keep (fica como está)
func _info(mat: Material) -> Dictionary:
	if infos.has(mat):
		return infos[mat]
	var inf := {"kind": "keep"}
	var nome := mat.resource_path.get_file() if mat else ""
	if mat == null:
		pass
	elif DROP.has(nome):
		inf = {"kind": "drop"}
	elif mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		var t := sm.albedo_texture
		var simples: bool = (not sm.emission_enabled and not sm.normal_enabled and not sm.uv1_triplanar
			and sm.uv1_scale == Vector3.ONE and sm.uv1_offset == Vector3.ZERO and sm.roughness_texture == null
			and sm.metallic_texture == null and sm.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL
			and sm.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and sm.cull_mode != BaseMaterial3D.CULL_FRONT
			and not sm.vertex_color_is_srgb and is_equal_approx(sm.metallic_specular, 0.5)
			and (t == null or (t.get_width() <= LADO and t.get_height() <= LADO)))
		var k := ""
		if simples and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			k = "op"
		elif simples and sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and is_equal_approx(sm.alpha_scissor_threshold, 0.5):
			k = "sc"
		if k != "":
			inf = {"kind": k, "tex": t.resource_path if t else "", "alb": sm.albedo_color.srgb_to_linear(),
				"vcol": sm.vertex_color_use_as_albedo, "rough": sm.roughness, "metal": sm.metallic, "deg": 0,
				"dup": sm.cull_mode == BaseMaterial3D.CULL_DISABLED and k == "op", "orient": false}
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader and CAMADA.has((mat as ShaderMaterial).shader.resource_path.get_file()):
		var shm := mat as ShaderMaterial
		var t = shm.get_shader_parameter("tex")
		inf = {"kind": "op", "tex": (t as Texture2D).resource_path if t else "",
			"alb": (shm.get_shader_parameter("albedo") as Color).srgb_to_linear(), "vcol": bool(shm.get_shader_parameter("use_vcol")),
			"rough": float(shm.get_shader_parameter("roughness")), "metal": 0.0, "deg": roundi(float(shm.get_shader_parameter("degraus"))),
			"dup": false, "orient": shm.shader.resource_path.get_file() == "camada_2l.gdshader"}
	inf["id"] = infos.size()
	if inf.kind == "op" or inf.kind == "sc":
		inf["layer"] = int(layers.get(inf.tex, 0)) if inf.tex != "" else 0
		if inf.tex != "" and not layers.is_empty() and not layers.has(inf.tex):
			push_error("textura fora da Texture2DArray: " + inf.tex)
	infos[mat] = inf
	return inf

# ---------------- grupos de triângulos (arrays juntos) ----------------
func _grupo() -> Dictionary:
	return {"p": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray(),
		"uv2": PackedVector2Array(), "k": PackedInt32Array(), "i": PackedInt32Array()}

## põe uma superfície no grupo, já com a cor/atributos do material nos vértices
func _add(G: Dictionary, a: Array, inf: Dictionary) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nv := v.size()
	var nn = a[Mesh.ARRAY_NORMAL]
	var uvs = a[Mesh.ARRAY_TEX_UV]
	var cols = a[Mesh.ARRAY_COLOR]
	var idx = a[Mesh.ARRAY_INDEX]
	var has_n: bool = nn is PackedVector3Array and (nn as PackedVector3Array).size() == nv
	var has_uv: bool = uvs is PackedVector2Array and (uvs as PackedVector2Array).size() == nv
	var has_c: bool = inf.vcol and cols is PackedColorArray and (cols as PackedColorArray).size() == nv
	var I := PackedInt32Array()
	if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
		I = idx
	else:
		I.resize(nv)
		for j in nv:
			I[j] = j
	var alb: Color = inf.alb
	var cc := PackedColorArray()
	cc.resize(nv)
	for j in nv:
		var c: Color = (cols as PackedColorArray)[j] if has_c else Color.WHITE
		var s := Color(alb.r * c.r, alb.g * c.g, alb.b * c.b).linear_to_srgb()
		s.a = alb.a * c.a
		cc[j] = s
	# UV2 = (camada + degraus x 64, aspereza x 255 + metal x 255 / 256): o CUSTOM0 em 8 bits chega errado no
	# shader do modo de compatibilidade (aspereza e metal viravam 0 e a parede refletia o céu)
	var uv2 := Vector2(float(int(inf.layer) + clampi(int(inf.deg), 0, 63) * 64),
		float(clampi(roundi(float(inf.rough) * 255.0), 0, 255)) + float(clampi(roundi(float(inf.metal) * 255.0), 0, 255)) / 256.0)
	# frente (como veio) e verso (cópia virada, normal ao contrário)
	# (estradas em pontes e rampas são vistas por baixo: as de dois lados ficam sempre com os dois lados)
	var frente := I
	var verso := I if (inf.dup or inf.orient) else PackedInt32Array()
	for lado in 2:
		var tri := frente if lado == 0 else verso
		if tri.is_empty():
			continue
		var base: int = G.p.size()
		var key: int = int(inf.id) * 2 + lado
		for j in nv:
			G.p.append(v[j])
			var n: Vector3 = (nn as PackedVector3Array)[j] if has_n else Vector3.UP
			G.n.append(-n if lado == 1 else n)
			G.uv.append((uvs as PackedVector2Array)[j] if has_uv else Vector2.ZERO)
			G.c.append(cc[j])
			G.uv2.append(uv2)
			G.k.append(key)
		for t in range(0, tri.size(), 3):
			if lado == 0:
				G.i.append_array([base + tri[t], base + tri[t + 1], base + tri[t + 2]])
			else:
				G.i.append_array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])

## grupo novo só com os triângulos desta lista de índices (vértices compactados)
func _sub_idx(G: Dictionary, idx: PackedInt32Array) -> Dictionary:
	var S := _grupo()
	var mp := PackedInt32Array()
	mp.resize(G.p.size())
	mp.fill(-1)
	for j in idx:
		if mp[j] < 0:
			mp[j] = S.p.size()
			S.p.append(G.p[j])
			S.n.append(G.n[j])
			S.uv.append(G.uv[j])
			S.c.append(G.c[j])
			S.uv2.append(G.uv2[j])
			S.k.append(G.k[j])
		S.i.append(mp[j])
	return S

func _mesh(im: ImporterMesh, G: Dictionary, mat: Material) -> void:
	if G.i.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = G.p
	arr[Mesh.ARRAY_NORMAL] = G.n
	arr[Mesh.ARRAY_TEX_UV] = G.uv
	arr[Mesh.ARRAY_COLOR] = G.c
	arr[Mesh.ARRAY_TEX_UV2] = G.uv2
	arr[Mesh.ARRAY_INDEX] = G.i
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat)

# ---------------- blocos ----------------
func _bloco(root: Node) -> void:
	for c in root.get_children():
		if not (c is MeshInstance3D):
			continue
		var mi := c as MeshInstance3D
		var nm := String(mi.name)
		if _alvo(nm):
			_junta(mi)
		elif nm.begins_with("sombra"):
			_sem_vidro(mi)

## separa as superfícies de uma malha: opaco, recorte e as que ficam como estão
func _separa(am: ArrayMesh) -> Array:
	var op := _grupo()
	var sc := _grupo()
	var keep := []
	for s in am.get_surface_count():
		var mat := am.surface_get_material(s)
		var inf := _info(mat)
		stats.draw_antes += 1
		match inf.kind:
			"drop":
				pass
			"op":
				_add(op, am.surface_get_arrays(s), inf)
			"sc":
				_add(sc, am.surface_get_arrays(s), inf)
			_:
				keep.append([am.surface_get_arrays(s), mat, am.surface_get_format(s), am.surface_get_name(s)])
	return [_sub_idx(op, op.i), _sub_idx(sc, sc.i), keep]

static func _tris(G: Dictionary) -> int:
	return G.i.size() / 3

## prédios por fora, detalhes e paredes de dentro (pedaços de 64 m): uma superfície opaca + uma de recorte
## + as que ficam como estão
func _junta(mi: MeshInstance3D) -> void:
	var r := _separa(mi.mesh as ArrayMesh)
	var im := ImporterMesh.new()
	_mesh(im, r[0], mat_op)
	_mesh(im, r[1], mat_sc)
	for kp in r[2]:
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, kp[0], [], {}, kp[1], "", int(kp[2]) & KEEP_FLAGS)
	# níveis de longe do próprio Godot (como tools/lod_tiles.gd fazia por material): só solda vértice com a mesma
	# UV/UV2/normal, então as emendas de textura ficam inteiras; o erro guardado é folgado e a troca só acontece
	# bem longe (vista do avião e do paraquedas), não no chão
	if _tris(r[0]) + _tris(r[1]) >= MIN_TRIS:
		im.generate_lods(25.0, 60.0, [])
	for s in mini(im.get_surface_count(), 2):
		var nl := im.get_surface_lod_count(s)
		stats.lod += (im.get_surface_lod_indices(s, nl - 1).size() if nl > 0 else (im.get_surface_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()) / 3
	var am := im.get_mesh()
	stats.draw_depois += am.get_surface_count()
	stats.antes += _tris_mesh(mi.mesh as ArrayMesh)
	stats.depois += _tris(r[0]) + _tris(r[1])
	mi.mesh = am

## malhas só de sombra: o vidro (escondido por glass.gd) sai
func _sem_vidro(mi: MeshInstance3D) -> void:
	var src := mi.mesh as ArrayMesh
	var am := ArrayMesh.new()
	for s in src.get_surface_count():
		var mat := src.surface_get_material(s)
		if mat and DROP.has(mat.resource_path.get_file()):
			continue
		am.add_surface_from_arrays(src.surface_get_primitive_type(s), src.surface_get_arrays(s), [], {}, src.surface_get_format(s) & KEEP_FLAGS)
		am.surface_set_material(am.get_surface_count() - 1, mat)
	if am.get_surface_count() > 0:
		mi.mesh = am

static func _tris_mesh(am: ArrayMesh) -> int:
	var n := 0
	for s in am.get_surface_count():
		var a := am.surface_get_arrays(s)
		var ix = a[Mesh.ARRAY_INDEX]
		n += ((ix as PackedInt32Array).size() if ix is PackedInt32Array and (ix as PackedInt32Array).size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n

