extends SceneTree
## Acessórios do rosto: lê o JSON de tools/make_acessorios.py e grava res://assets/outfit/acess/<modelo>_<m|f>.res,
## uma superfície por material, com o nome dela (armacao, lente, ponteira, pano, elastico, borracha, filtro, detalhe,
## tira). Os vértices ficam no espaço da malha do corpo (cm), todos no osso 0 do Skin que scripts/outfit.gd monta para
## o acessório (só o osso da cabeça): a peça vira junto com a cabeça e some com ela na 1ª pessoa.
## Superfície com "C" (RGBA linear por vértice) grava a cor nos vértices (máscaras facetadas).
## Máscara: metadado "sobre" = {modelo de óculos: Vector3}, quanto cada óculos anda para ficar apoiado por cima dela.
##   godot --headless --path . -s res://tools/build_acessorios.gd -- --json=/caminho/acessorios.json [--ch=f] [--out=pasta]
## --ch=m|f: só as peças desse personagem; --out: outra pasta (conferência, sem mexer nas que estão no jogo)

var OUT := "res://assets/outfit/acess"


func _initialize() -> void:
	var path := ""
	var ch := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--json="):
			path = a.substr(7)
		elif a.begins_with("--ch="):
			ch = a.substr(5)
		elif a.begins_with("--out="):
			OUT = a.substr(6)
	var D = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (D is Dictionary):
		push_error("sem o JSON dos acessórios: " + path)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	for kind in D:
		if ch != "" and String(kind) != ch:
			continue
		var K: Dictionary = D[kind]
		for nome in K.modelos:
			_grava(String(nome), String(kind), K.modelos[nome])
	quit()


func _grava(nome: String, kind: String, md: Dictionary) -> void:
	var im := ImporterMesh.new()
	var tris := 0
	for S in md.surfaces:
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var UV := PackedVector2Array()
		var UV2 := PackedVector2Array()
		var B := PackedInt32Array()
		var W := PackedFloat32Array()
		var I := PackedInt32Array()
		var pv: Array = S.V
		var pn: Array = S.N
		for i in range(0, pv.size(), 3):
			V.append(Vector3(pv[i], pv[i + 1], pv[i + 2]))
			N.append(Vector3(pn[i], pn[i + 1], pn[i + 2]).normalized())
			B.append_array([0, 0, 0, 0])
			W.append_array([1.0, 0.0, 0.0, 0.0])
		var pu: Array = S.get("UV", [])
		for i in range(0, pu.size(), 2):
			UV.append(Vector2(pu[i], pu[i + 1]))
		var pu2: Array = S.get("UV2", [])
		for i in range(0, pu2.size(), 2):
			UV2.append(Vector2(pu2[i], pu2[i + 1]))
		# cor de cada vértice (RGBA linear): as máscaras facetadas (tools/make_mascaras_rosto.py) pintam cada faceta assim
		var C := PackedColorArray()
		var pc: Array = S.get("C", [])
		for i in range(0, pc.size(), 4):
			C.append(Color(pc[i], pc[i + 1], pc[i + 2], pc[i + 3]))
		# o Godot desenha a frente do triângulo no sentido horário (o JSON está no anti-horário)
		var pi: Array = S.I
		for i in range(0, pi.size(), 3):
			I.append_array([int(pi[i]), int(pi[i + 2]), int(pi[i + 1])])
		tris += I.size() / 3
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		if UV.size() == V.size():
			arr[Mesh.ARRAY_TEX_UV] = UV
		if UV2.size() == V.size():
			arr[Mesh.ARRAY_TEX_UV2] = UV2
		if C.size() == V.size():
			arr[Mesh.ARRAY_COLOR] = C
		arr[Mesh.ARRAY_BONES] = B
		arr[Mesh.ARRAY_WEIGHTS] = W
		arr[Mesh.ARRAY_INDEX] = I
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, String(S.name), 0)
	im.generate_lods(25.0, 60.0, [])
	var m: ArrayMesh = im.get_mesh()
	if md.has("sobre"):
		var sob := {}
		for g in md.sobre:
			var v: Array = md.sobre[g]
			sob[String(g)] = Vector3(v[0], v[1], v[2])
		m.set_meta("sobre", sob)
	var out := "%s/%s_%s.res" % [OUT, nome, kind]
	var e := ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS)
	var nl := []
	for si in m.get_surface_count():
		nl.append("%s(%d)" % [m.surface_get_name(si), RenderingServer.mesh_get_surface(m.get_rid(), si).get("lods", []).size()])
	print("%s: %d triângulos, %s -> %s (%d)" % [nome + "_" + kind, tris, " ".join(nl), out, e])
