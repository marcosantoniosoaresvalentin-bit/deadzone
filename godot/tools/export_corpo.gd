## Ferramenta (roda no computador, não vai no jogo): grava a pele do personagem (masculino ou, com --ch=f, a feminina) em
## JSON para o cálculo do caimento das roupas (tools/make_roupas.py). Por vértice: posição e normal de descanso (cm), ossos
## e pesos, osso principal, posição e normal nas medidas de referência (as mesmas do outfit.gd, onde ficam cortes e estampas).
## Na feminina vai junto a lista das peças a fazer ("chaves", ver chaves()): tools/make_roupas.py faz o caimento de cada uma.
##   godot --headless --path . -s res://tools/export_corpo.gd -- --out=/tmp/corpo.json [--ch=f]
extends SceneTree

func _init() -> void:
	var out := ""
	var kind := "m"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--ch="):
			kind = a.substr(5)
	var ch: Node3D = load("res://scripts/char.gd").make(kind)
	if String(ch.get_meta("ch", "m")) != kind:
		push_error("personagem %s não existe (DZChar.KINDS)" % kind)
		quit(1)
		return
	get_root().add_child(ch)
	var OF = load("res://scripts/outfit.gd")
	var body: MeshInstance3D = null
	for n in ch.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			body = n
	var sk: Skin = body.skin
	var s3: Skeleton3D = OF.skel(body)
	var names := []
	var joints := {}
	for i in sk.get_bind_count():
		var nm := String(sk.get_bind_name(i))
		if nm == "":
			nm = s3.get_bone_name(sk.get_bind_bone(i))
		names.append(nm)
		var o: Vector3 = sk.get_bind_pose(i).affine_inverse().origin
		joints[nm] = [o.x, o.y, o.z]
	var xf: Array = OF._ref_xf(body)
	var surfs := []
	var src: Mesh = body.get_meta("malha_orig", body.mesh)
	for si in src.get_surface_count():
		var a: Array = src.surface_get_arrays(si)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var B = a[Mesh.ARRAY_BONES]
		var W = a[Mesh.ARRAY_WEIGHTS]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var nb: int = B.size() / V.size()
		var pos := []; var nrm := []; var bon := []; var wei := []; var dom := []; var pr := []; var nr := []
		for i in V.size():
			pos.append_array([V[i].x, V[i].y, V[i].z])
			nrm.append_array([N[i].x, N[i].y, N[i].z])
			var bi := 0
			var bw := -1.0
			var q := Vector3.ZERO
			var qn := Vector3.ZERO
			var ws := 0.0
			for k in nb:
				var w := float(W[i * nb + k])
				var b := int(B[i * nb + k])
				bon.append(b)
				wei.append(w)
				if w > bw:
					bw = w
					bi = b
				if w > 0.0:
					var x: Array = xf[b]
					q += w * ((x[0] as Basis) * (V[i] - (x[1] as Vector3)) + (x[2] as Vector3))
					qn += w * ((x[0] as Basis) * N[i])
					ws += w
			dom.append(bi)
			if ws > 0.0:
				q /= ws
				qn = qn.normalized()
			else:
				q = V[i]
				qn = N[i]
			pr.append_array([q.x, q.y, q.z])
			nr.append_array([qn.x, qn.y, qn.z])
		surfs.append({"pos": pos, "nrm": nrm, "bones": bon, "weights": wei, "nb": nb, "dom": dom, "ref": pr, "ref_nrm": nr,
			"idx": Array(I)})
	var f := FileAccess.open(out, FileAccess.WRITE)
	var dados := {"names": names, "joints": joints, "ref_joints": _ref(OF), "surfaces": surfs}
	if kind != "m":
		dados["ch"] = kind
		# o masculino continua com a lista de sempre (no próprio tools/make_roupas.py)
		dados["chaves"] = Array(chaves(OF, kind))
	f.store_string(JSON.stringify(dados))
	f.close()
	print("gravado ", out, ": ", surfs.size(), " superfícies, ", names.size(), " ossos",
		(", %d peças" % (dados["chaves"] as Array).size()) if dados.has("chaves") else "")
	quit()

## malhas prontas de um personagem (nomes dos arquivos sem ".res"): cada camiseta e calça do catálogo com "g" == ch (as
## partes dos conjuntos também) pelo "corte" (sem ele, a chave de sempre: manga e recorte, barra e folga); e de cada calça
## comprida (barra abaixo de 30) a variante por dentro do cano do calçado alto (barra 17 e dentro 1, o resto do corte
## igual: a mesma troca do outfit.gd vestir_calca). tools/confere_roupas_f.gd confere a mesma lista
static func chaves(OF, ch: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id in OF.SHIRTS:
		var it: Dictionary = OF.SHIRTS[id]
		if String(it.get("g", "m")) != ch:
			continue
		var suf := String(it.corte) if it.has("corte") else "%d%s" % [int(it.get("sleeve", OF.SLEEVE)), "_recorte" if bool(it.get("recorte", false)) else ""]
		if not out.has("camiseta_" + suf):
			out.append("camiseta_" + suf)
	for id in OF.PANTS:
		var it: Dictionary = OF.PANTS[id]
		if String(it.get("g", "m")) != ch:
			continue
		var suf := String(it.corte) if it.has("corte") else "%.1f_%.2f_%d" % [float(it.get("cuff", OF.CUFF)), float(it.get("solta", 1.0)), 0]
		var tk := suf.split("_")
		if not out.has("calca_" + suf):
			out.append("calca_" + suf)
		if tk.size() >= 3 and tk[0].to_float() < 30.0:
			tk[0] = "17.0"
			tk[2] = "1"
			if not out.has("calca_" + "_".join(tk)):
				out.append("calca_" + "_".join(tk))
	return out

func _ref(OF) -> Dictionary:
	var d := {}
	for k in OF.REF_J:
		var v: Vector3 = OF.REF_J[k]
		d[k] = [v.x, v.y, v.z]
	return d
