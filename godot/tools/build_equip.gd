extends SceneTree
## Colete e capacetes: lê o JSON de tools/make_equip.py e grava res://assets/equip/<peça>.res (colete_m, colete_f,
## capacete1_m ...). Colete: vértices no espaço da malha do corpo (cm) com os ossos do Skin do corpo (o mesmo índice
## das ligações do Skin: a peça usa o Skin do próprio corpo, como as camisetas). Capacetes: todos no osso 0 do Skin
## que scripts/equip.gd monta só com a cabeça (viram junto com ela e somem com ela na 1ª pessoa).
##   godot --headless --path . -s res://tools/build_equip.gd -- --json=/caminho/equip.json [--ch=f] [--out=pasta]
## --ch=m|f: grava só as peças desse personagem (as do chão são do masculino: só sem --ch ou com --ch=m);
## --out: outra pasta (conferência: comparar com as que estão no jogo sem mexer nelas)

var OUT := "res://assets/equip"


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
		push_error("sem o JSON do equipamento: " + path)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	for nome in D.pecas:
		var k := String((D.pecas[nome] as Dictionary).get("kind", ""))
		if ch != "" and k != ch and not (ch == "m" and k == "chao"):
			continue
		_grava(String(nome), D.pecas[nome])
	quit()


func _grava(nome: String, md: Dictionary) -> void:
	var im := ImporterMesh.new()
	var tris := 0
	for S in md.surfaces:
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var UV := PackedVector2Array()
		var B := PackedInt32Array()
		var W := PackedFloat32Array()
		var I := PackedInt32Array()
		var pv: Array = S.V
		var pn: Array = S.N
		for i in range(0, pv.size(), 3):
			V.append(Vector3(pv[i], pv[i + 1], pv[i + 2]))
			N.append(Vector3(pn[i], pn[i + 1], pn[i + 2]).normalized())
		var pu: Array = S.UV
		for i in range(0, pu.size(), 2):
			UV.append(Vector2(pu[i], pu[i + 1]))
		if S.has("B"):
			for x in S.B:
				B.append(int(x))
			for x in S.W:
				W.append(float(x))
		else:
			for i in V.size():
				B.append_array([0, 0, 0, 0])
				W.append_array([1.0, 0.0, 0.0, 0.0])
		# o Godot desenha a frente do triângulo no sentido horário (o JSON está no anti-horário)
		var pi: Array = S.I
		for i in range(0, pi.size(), 3):
			I.append_array([int(pi[i]), int(pi[i + 2]), int(pi[i + 1])])
		tris += I.size() / 3
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_TEX_UV] = UV
		arr[Mesh.ARRAY_BONES] = B
		arr[Mesh.ARRAY_WEIGHTS] = W
		arr[Mesh.ARRAY_INDEX] = I
		# tangentes para o relevo da textura (antes dos níveis de detalhe, que usam os mesmos índices)
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.generate_tangents()
		var arrs := st.commit_to_arrays()
		# a tangente e a normal de descanso vão também em CUSTOM0/CUSTOM1: no modo compatibilidade o Godot não
		# anima a tangente de malha com esqueleto (assets/equip/equip.gdshader gira a tangente junto com a normal)
		var tg: PackedFloat32Array = arrs[Mesh.ARRAY_TANGENT]
		var nn: PackedVector3Array = arrs[Mesh.ARRAY_NORMAL]
		var C0 := PackedFloat32Array()
		var C1 := PackedFloat32Array()
		for i in nn.size():
			C0.append_array([tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2], nn[i].x])
			C1.append_array([nn[i].y, nn[i].z, tg[i * 4 + 3], 0.0])
		arrs[Mesh.ARRAY_CUSTOM0] = C0
		arrs[Mesh.ARRAY_CUSTOM1] = C1
		var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrs, [], {}, null, String(S.name), fl)
	im.generate_lods(25.0, 60.0, [])
	var m: ArrayMesh = im.get_mesh()
	# dados extras da peça (ex.: capacete da personagem: como apertar o cabelo para dentro do casco)
	if md.has("meta"):
		for k in md.meta:
			m.set_meta(StringName(k), md.meta[k])
	var out := "%s/%s.res" % [OUT, nome]
	var e := ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS)
	print(nome, ": ", tris, " triângulos, ", m.get_surface_count(), " superfícies -> ", out, " (", e, ")")
