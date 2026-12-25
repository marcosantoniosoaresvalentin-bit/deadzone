## Ferramenta (roda no computador, não vai no jogo): encaixa os chinelos (Chinelo de Dedo, Slide Esportivo e Slide com
## Meia) nos dois pés do personagem masculino. Diferente do coturno, o pé de verdade (com os dedos) continua aparecendo e
## fica EM CIMA da sola: a malha leva "pele_ergue" (o jogo sobe o pé pela grossura da sola, scripts/outfit.gd).
## Três passos (tools/make_chinelo.py faz a forma no meio):
##  1) --pe=ARQ: grava a pele do pé e da canela de cada lado no quadro do pé (como em tools/build_coturno.gd: X para fora,
##     Y para a frente, Z para cima, origem no chão embaixo do tornozelo; a canela inclinada fica em pé) com os pesos;
##  2) python3 tools/make_chinelo.py faz cada chinelo contra a pele já erguida, um para cada pé (os dois pés do boneco não
##     são iguais), e as texturas;
##  3) --base=ARQ --out=res://...: volta cada lado para o espaço da malha (o pé esquerdo é espelhado: vira a ordem dos
##     triângulos e o sinal da bitangente), copia os pesos (perna, pé, dedos) da pele erguida mais próxima (a frente da
##     sola dobra com os dedos), grava a tangente de descanso em CUSTOM0/CUSTOM1 (assets/outfit/coturno.gdshader), a pele
##     escondida ("pele_dentro": só a da meia) e a subida do pé ("pele_ergue"), gera os níveis de detalhe e salva o .res.
##   godot --headless --path . -s res://tools/build_chinelo.gd -- --pe=/tmp/chinelo_pe.json
##   godot --headless --path . -s res://tools/build_chinelo.gd -- --base=/tmp/chinelo_dedo.json --out=res://assets/outfit/chinelo_dedo.res
extends SceneTree

const SIGMA := 1.6          # raio (cm) da mistura de pesos copiados da pele

func _init() -> void:
	var pe_path := ""
	var base_path := ""
	var out_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pe="):
			pe_path = a.substr(5)
		elif a.begins_with("--base="):
			base_path = a.substr(7)
		elif a.begins_with("--out="):
			out_path = a.substr(6)
	var ch: Node3D = load("res://scripts/char.gd").make("m")
	get_root().add_child(ch)
	var body: MeshInstance3D = null
	for n in ch.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			body = n
	var sk: Skin = body.skin
	var s3: Skeleton3D = load("res://scripts/outfit.gd").skel(body)
	var jn := {}
	var bind_of := {}
	for i in sk.get_bind_count():
		var nm := String(sk.get_bind_name(i))
		if nm == "":
			nm = s3.get_bone_name(sk.get_bind_bone(i))
		jn[nm] = sk.get_bind_pose(i).affine_inverse().origin
		bind_of[nm] = i
	var lados := {}
	for side in ["Left", "Right"]:
		lados[side] = _lado(body, jn, bind_of, side)
	if pe_path != "":
		_grava_pe(body, lados, bind_of, pe_path)
	if base_path != "":
		_monta(body, lados, bind_of, base_path, out_path)
	quit()

## quadro do pé de um lado e a pele (perna, pé e dedos) nele
func _lado(body: MeshInstance3D, jn: Dictionary, bind_of: Dictionary, side: String) -> Dictionary:
	var A: Vector3 = jn[side + "Foot"]
	var TB: Vector3 = jn[side + "ToeBase"]
	var K: Vector3 = jn[side + "Leg"]
	var U := Vector3(0, 0, 1)
	var F := Vector3(TB.x - A.x, TB.y - A.y, 0).normalized()
	var X := U.cross(F) if side == "Left" else -U.cross(F)
	var q := Quaternion(U, (K - A).normalized())
	var b_leg: int = bind_of[side + "Leg"]
	var b_foot: int = bind_of[side + "Foot"]
	var b_toe: int = bind_of[side + "ToeBase"]
	var cand := []            # [superfície, vértice, posição na malha, normal, wl, wf, wt]
	var g := 1e9
	for si in body.mesh.get_surface_count():
		var a: Array = body.mesh.surface_get_arrays(si)
		var PV: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var PN: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var PB = a[Mesh.ARRAY_BONES]
		var PW = a[Mesh.ARRAY_WEIGHTS]
		var nb: int = PB.size() / PV.size()
		for v in PV.size():
			var wl := 0.0; var wf := 0.0; var wt := 0.0
			for k in nb:
				var w := float(PW[v * nb + k])
				var b := int(PB[v * nb + k])
				if b == b_leg: wl += w
				elif b == b_foot: wf += w
				elif b == b_toe: wt += w
			if wl + wf + wt < 0.5:
				continue
			var p: Vector3 = PV[v]
			if wf + wt > 0.5:
				g = minf(g, p.z)
			cand.append([si, v, p, PN[v], wl, wf, wt])
	var O := Vector3(A.x, A.y, g)
	return {"A": A, "TB": TB, "K": K, "U": U, "F": F, "X": X, "q": q, "O": O, "g": g,
		"espelho": X.cross(F).dot(U) < 0.0, "cand": cand, "b_leg": b_leg, "b_foot": b_foot, "b_toe": b_toe}

## posição da malha -> quadro canônico do pé (desfaz a inclinação da canela pelo peso da perna)
func _canon(L: Dictionary, p: Vector3, wl: float) -> Vector3:
	var A: Vector3 = L.A
	var pc: Vector3 = A + Quaternion.IDENTITY.slerp(L.q, wl).inverse() * (p - A)
	var r: Vector3 = pc - (L.O as Vector3)
	return Vector3(r.dot(L.X), r.dot(L.F), r.dot(L.U))

func _grava_pe(body: MeshInstance3D, lados: Dictionary, bind_of: Dictionary, path: String) -> void:
	var out := {"surfaces": body.mesh.get_surface_count(), "sides": {}}
	for side in lados:
		var L: Dictionary = lados[side]
		var vs := []
		var key := {}
		for k in (L.cand as Array).size():
			var e: Array = L.cand[k]
			var p: Vector3 = e[2]
			var n: Vector3 = e[3]
			var c := _canon(L, p, float(e[4]))
			var nc: Vector3 = Quaternion.IDENTITY.slerp(L.q, float(e[4])).inverse() * n
			nc = Vector3(nc.dot(L.X), nc.dot(L.F), nc.dot(L.U))
			vs.append([e[0], e[1], p.x, p.y, p.z, c.x, c.y, c.z, nc.x, nc.y, nc.z, e[4], e[5], e[6]])
			key[Vector2i(int(e[0]), int(e[1]))] = k
		# triângulos da pele com os três cantos no pé/canela (índices da lista acima)
		var tris := []
		for si in body.mesh.get_surface_count():
			var I: PackedInt32Array = body.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX]
			for f in range(0, I.size(), 3):
				var a := Vector2i(si, I[f]); var b := Vector2i(si, I[f + 1]); var c := Vector2i(si, I[f + 2])
				if key.has(a) and key.has(b) and key.has(c):
					tris.append([key[a], key[b], key[c]])
		# triângulos dos níveis de detalhe do corpo com dois ou mais cantos no pé/canela (-1 = canto fora da lista): o jogo
		# tira o triângulo com dois cantos escondidos, então a meia não pode esconder canto de triângulo que sai por cima dela
		var tlod := []
		for si in body.mesh.get_surface_count():
			var nv: int = (body.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for l in RenderingServer.mesh_get_surface(body.mesh.get_rid(), si).get("lods", []):
				var raw: PackedByteArray = l.get("index_data", PackedByteArray())
				var idx := PackedInt32Array()
				if nv <= 65536:
					idx.resize(raw.size() / 2)
					for k in idx.size():
						idx[k] = raw.decode_u16(k * 2)
				else:
					idx = raw.to_int32_array()
				for f in range(0, idx.size(), 3):
					var tt := []
					var nin := 0
					for j in 3:
						var kk := Vector2i(si, idx[f + j])
						if key.has(kk):
							tt.append(key[kk]); nin += 1
						else:
							tt.append(-1)
					if nin >= 2:
						tlod.append(tt)
		var A: Vector3 = L.A
		var O: Vector3 = L.O
		var q: Quaternion = L.q
		out.sides[side] = {"A": [A.x, A.y, A.z], "O": [O.x, O.y, O.z], "g": L.g, "q": [q.x, q.y, q.z, q.w],
			"X": [L.X.x, L.X.y, L.X.z], "F": [L.F.x, L.F.y, L.F.z], "espelho": L.espelho,
			"bones": [L.b_leg, L.b_foot, L.b_toe], "v": vs, "t": tris, "t_lod": tlod}
		print(side, ": pele ", vs.size(), " vértices, ", tris.size(), " triângulos (", tlod.size(), " nos níveis de detalhe), chão ", snappedf(float(L.g), 0.001))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("gravado ", path)

func _monta(body: MeshInstance3D, lados: Dictionary, bind_of: Dictionary, base_path: String, out_path: String) -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_path))
	var nome := String(base.get("item", "chinelo"))
	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array()
	var UV := PackedVector2Array(); var B := PackedInt32Array(); var W := PackedFloat32Array()
	var C0 := PackedFloat32Array(); var C1 := PackedFloat32Array(); var I := PackedInt32Array()
	var ns: int = body.mesh.get_surface_count()
	var ergue := []           # por superfície do corpo: vértice -> deslocamento (o pé sobe pela grossura da sola)
	var dentro := []          # por superfície: vértices escondidos (debaixo da meia)
	for si in ns:
		ergue.append({})
		dentro.append({})
	for side in ["Left", "Right"]:
		var L: Dictionary = lados[side]
		var S: Dictionary = base.sides[side]
		var dm := {}
		for e in base.ergue[side]:
			var d := Vector3(float(e[2]), float(e[3]), float(e[4]))
			dm[Vector2i(int(e[0]), int(e[1]))] = d
			(ergue[int(e[0])] as Dictionary)[int(e[1])] = d
		for e in base.dentro[side]:
			(dentro[int(e[0])] as Dictionary)[int(e[1])] = true
		# pele já erguida, no quadro do pé (os pesos saem dela: a sola fica com os pesos do pé que está em cima dela)
		var pts := PackedVector3Array()
		var cw := []
		for e in L.cand:
			var p: Vector3 = (e[2] as Vector3) + dm.get(Vector2i(int(e[0]), int(e[1])), Vector3.ZERO)
			pts.append(_canon(L, p, float(e[4])))
			cw.append([float(e[4]), float(e[5]), float(e[6])])
		var bp := PackedFloat32Array(S.pos)
		var bn := PackedFloat32Array(S.nrm)
		var buv := PackedFloat32Array(S.uv)
		var bt := PackedFloat32Array(S.tan)
		var bi := PackedInt32Array(S.idx)
		var nv := bp.size() / 3
		var A: Vector3 = L.A
		var O: Vector3 = L.O
		var X: Vector3 = L.X
		var F: Vector3 = L.F
		var U: Vector3 = L.U
		var q: Quaternion = L.q
		var espelho: bool = L.espelho
		var base_i := V.size()
		var wt_max := 0.0
		for v in nv:
			var c := Vector3(bp[v * 3], bp[v * 3 + 1], bp[v * 3 + 2])
			var wsum := 0.0; var wl := 0.0; var wf := 0.0; var wt := 0.0
			var best := 1e9; var bk := 0
			for k in pts.size():
				var d2 := c.distance_squared_to(pts[k])
				if d2 < best:
					best = d2; bk = k
				var w := exp(-d2 / (2.0 * SIGMA * SIGMA))
				if w < 1e-6:
					continue
				wsum += w; wl += w * float(cw[k][0]); wf += w * float(cw[k][1]); wt += w * float(cw[k][2])
			if wsum < 1e-4:
				wl = cw[bk][0]; wf = cw[bk][1]; wt = cw[bk][2]
			var s := wl + wf + wt
			wl /= s; wf /= s; wt /= s
			wt_max = maxf(wt_max, wt)
			var qq := Quaternion.IDENTITY.slerp(q, wl)
			var pu := O + X * c.x + F * c.y + U * c.z
			V.append(A + qq * (pu - A))
			var n := qq * (X * bn[v * 3] + F * bn[v * 3 + 1] + U * bn[v * 3 + 2])
			var t := qq * (X * bt[v * 4] + F * bt[v * 4 + 1] + U * bt[v * 4 + 2])
			var sg := bt[v * 4 + 3] * (-1.0 if espelho else 1.0)
			n = n.normalized()
			N.append(n)
			T.append_array([t.x, t.y, t.z, sg])
			UV.append(Vector2(buv[v * 2], buv[v * 2 + 1]))
			B.append_array([L.b_leg, L.b_foot, L.b_toe, L.b_leg])
			W.append_array([wl, wf, wt, 0.0])
			C0.append_array([t.x, t.y, t.z, n.x])
			C1.append_array([n.y, n.z, sg, 0.0])
		# o Godot desenha a frente no sentido horário (o JSON está no anti-horário): o pé espelhado já fica certo
		for f in range(0, bi.size(), 3):
			if not espelho:
				I.append_array([base_i + bi[f], base_i + bi[f + 2], base_i + bi[f + 1]])
			else:
				I.append_array([base_i + bi[f], base_i + bi[f + 1], base_i + bi[f + 2]])
		print(side, ": ", nv, " vértices, pele erguida ", (base.ergue[side] as Array).size(), ", escondida ",
			(base.dentro[side] as Array).size(), ", peso máximo dos dedos ", snappedf(wt_max, 0.01))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TANGENT] = T
	arr[Mesh.ARRAY_TEX_UV] = UV
	arr[Mesh.ARRAY_BONES] = B
	arr[Mesh.ARRAY_WEIGHTS] = W
	arr[Mesh.ARRAY_CUSTOM0] = C0
	arr[Mesh.ARRAY_CUSTOM1] = C1
	arr[Mesh.ARRAY_INDEX] = I
	var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, nome, fl)
	im.generate_lods(25.0, 60.0, [])
	var m: ArrayMesh = im.get_mesh()
	# subida do pé: por superfície do corpo [vértices, deslocamentos] (ou [] se nada sobe nela)
	var er := []
	for si in ns:
		var dd: Dictionary = ergue[si]
		if dd.is_empty():
			er.append([])
			continue
		var ks := PackedInt32Array(dd.keys())
		ks.sort()
		var ds := PackedVector3Array()
		for k in ks:
			ds.append(dd[k])
		er.append([ks, ds])
	m.set_meta("pele_ergue", er)
	var tem_dentro := false
	var masks := []
	for si in ns:
		var ks := PackedInt32Array((dentro[si] as Dictionary).keys())
		ks.sort()
		masks.append(ks)
		tem_dentro = tem_dentro or ks.size() > 0
	if tem_dentro:
		m.set_meta("pele_dentro", masks)
	m.set_meta("binds", PackedStringArray(["LeftLeg", "LeftFoot", "LeftToeBase", "RightLeg", "RightFoot", "RightToeBase"]))
	m.set_meta("bind_idx", PackedInt32Array([bind_of["LeftLeg"], bind_of["LeftFoot"], bind_of["LeftToeBase"],
		bind_of["RightLeg"], bind_of["RightFoot"], bind_of["RightToeBase"]]))
	var lods: Array = RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", [])
	print("vértices ", V.size(), ", triângulos ", I.size() / 3, ", níveis de detalhe ", lods.size(),
		", formato ", m.surface_get_format(0))
	var e := ResourceSaver.save(m, out_path, ResourceSaver.FLAG_COMPRESS)
	print("gravado ", out_path, " (", e, ")")
