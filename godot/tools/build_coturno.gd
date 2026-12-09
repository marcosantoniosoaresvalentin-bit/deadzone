## Ferramenta (roda no computador, não vai no jogo): encaixa o Coturno Mata Fechada nos dois pés do personagem masculino.
## Entrada: a malha de um pé feita em código (tools/make_coturno.py -> JSON no quadro do pé: X para fora, Y para a frente,
## Z para cima, origem no chão embaixo do tornozelo). Para cada lado:
##  - acha o quadro do pé pelas juntas do esqueleto (tornozelo, dedos, joelho); o pé esquerdo é o espelho do direito
##    (vira a ordem dos triângulos e o sinal da bitangente);
##  - a canela do boneco é um pouco inclinada na pose de descanso: o cano do coturno inclina junto (pelo peso da perna);
##  - copia os pesos (perna, pé, dedos) da pele mais próxima, então o coturno dobra igual ao pé em qualquer animação;
##  - marca os vértices da pele que ficam dentro do coturno (o jogo tira esses triângulos quando ele está calçado).
## Grava res://assets/outfit/coturno.res (as duas botas numa superfície, com níveis de detalhe).
##   godot --headless --path . -s res://tools/build_coturno.gd -- --base=/tmp/coturno_base.json
extends SceneTree

const OUT := "res://assets/outfit/coturno.res"
const SIGMA := 1.6          # raio (cm) da mistura de pesos copiados da pele
const Z_PELE := 16.0        # acima disso a pele continua (fica dentro do cano, mas aparece pela folga do colarinho)
const FOLGA := 1.2          # pele até esta distância (cm) fora do coturno também é escondida (o pé novo é um pouco
                            # mais largo do lado de fora, perto do dedo mínimo: o coturno cobre)

var sdf: PackedFloat32Array
var s_min := Vector3.ZERO
var s_step := 0.5
var s_dims := Vector3i.ZERO

func _init() -> void:
	var base_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--base="):
			base_path = a.substr(7)
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_path))
	var sd: Dictionary = base.sdf
	sdf = PackedFloat32Array(sd.data)
	s_min = Vector3(sd.min[0], sd.min[1], sd.min[2])
	s_step = float(sd.step)
	s_dims = Vector3i(int(sd.dims[0]), int(sd.dims[1]), int(sd.dims[2]))
	var bp := PackedFloat32Array(base.pos)
	var bn := PackedFloat32Array(base.nrm)
	var buv := PackedFloat32Array(base.uv)
	var bt := PackedFloat32Array(base.tan)
	var bi := PackedInt32Array(base.idx)
	var nv := bp.size() / 3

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
	var name_of := {}
	for i in sk.get_bind_count():
		var nm := String(sk.get_bind_name(i))
		if nm == "":
			nm = s3.get_bone_name(sk.get_bind_bone(i))
		jn[nm] = sk.get_bind_pose(i).affine_inverse().origin
		bind_of[nm] = i
		name_of[i] = nm

	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array()
	var UV := PackedVector2Array(); var B := PackedInt32Array(); var W := PackedFloat32Array()
	var C0 := PackedFloat32Array(); var C1 := PackedFloat32Array(); var I := PackedInt32Array()
	var dentro := []          # por superfície do corpo: vértices escondidos pelo coturno
	for si in body.mesh.get_surface_count():
		dentro.append({})

	for side in ["Left", "Right"]:
		var A: Vector3 = jn[side + "Foot"]
		var TB: Vector3 = jn[side + "ToeBase"]
		var K: Vector3 = jn[side + "Leg"]
		var U := Vector3(0, 0, 1)
		var F := Vector3(TB.x - A.x, TB.y - A.y, 0).normalized()
		var X := U.cross(F) if side == "Left" else -U.cross(F)
		var q := Quaternion(U, (K - A).normalized())
		var espelho := X.cross(F).dot(U) < 0.0
		var b_leg: int = bind_of[side + "Leg"]
		var b_foot: int = bind_of[side + "Foot"]
		var b_toe: int = bind_of[side + "ToeBase"]
		# pele do pé e da canela no quadro canônico (canela em pé)
		var cand := []            # [posição canônica, wl, wf, wt, superfície, vértice]
		var g := 1e9
		for si in body.mesh.get_surface_count():
			var a: Array = body.mesh.surface_get_arrays(si)
			var PV: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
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
				var r := p - A
				var pc := A + Quaternion.IDENTITY.slerp(q, wl).inverse() * r
				cand.append([pc, wl, wf, wt, si, v])
		var O := Vector3(A.x, A.y, g)
		var pts := PackedVector3Array()
		for e in cand:
			var r: Vector3 = (e[0] as Vector3) - O
			pts.append(Vector3(r.dot(X), r.dot(F), r.dot(U)))
		# pele escondida: abaixo de Z_PELE e dentro do coturno (ou até FOLGA cm fora: um ponto da pele que encosta na
		# superfície por fora apareceria como uma pinta; sem ele o triângulo some e fica o coturno por cima)
		var n_in := 0
		for k in cand.size():
			var c: Vector3 = pts[k]
			if c.z < Z_PELE and _sdf(c) < FOLGA:
				(dentro[int(cand[k][4])] as Dictionary)[int(cand[k][5])] = true
				n_in += 1
		# vértices do coturno
		var base_i := V.size()
		var wl_min := 1.0; var wl_max := 0.0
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
				wsum += w; wl += w * float(cand[k][1]); wf += w * float(cand[k][2]); wt += w * float(cand[k][3])
			if wsum < 1e-4:
				wl = cand[bk][1]; wf = cand[bk][2]; wt = cand[bk][3]; wsum = wl + wf + wt
			wl /= wsum; wf /= wsum; wt /= wsum
			var s := wl + wf + wt
			wl /= s; wf /= s; wt /= s
			wl_min = minf(wl_min, wl); wl_max = maxf(wl_max, wl)
			var qq := Quaternion.IDENTITY.slerp(q, wl)
			var pu := O + X * c.x + F * c.y + U * c.z
			V.append(A + qq * (pu - A))
			var n := qq * (X * bn[v * 3] + F * bn[v * 3 + 1] + U * bn[v * 3 + 2])
			var t := qq * (X * bt[v * 4] + F * bt[v * 4 + 1] + U * bt[v * 4 + 2])
			var sg := bt[v * 4 + 3] * (-1.0 if espelho else 1.0)
			N.append(n.normalized())
			T.append_array([t.x, t.y, t.z, sg])
			UV.append(Vector2(buv[v * 2], buv[v * 2 + 1]))
			B.append_array([b_leg, b_foot, b_toe, b_leg])
			W.append_array([wl, wf, wt, 0.0])
			C0.append_array([t.x, t.y, t.z, n.x])
			C1.append_array([n.y, n.z, sg, 0.0])
		# o Godot desenha a frente do triângulo no sentido horário (a malha do JSON está no anti-horário): o pé espelhado
		# já fica certo, o outro vira
		for f in range(0, bi.size(), 3):
			if not espelho:
				I.append_array([base_i + bi[f], base_i + bi[f + 2], base_i + bi[f + 1]])
			else:
				I.append_array([base_i + bi[f], base_i + bi[f + 1], base_i + bi[f + 2]])
		# diagnóstico: pele abaixo do cano que fica fora (ou quase na superfície) do coturno
		var fora := []
		for k in cand.size():
			var c: Vector3 = pts[k]
			var d := _sdf(c)
			if c.z < Z_PELE and d >= FOLGA:
				fora.append([snappedf(c.x, 0.1), snappedf(c.y, 0.1), snappedf(c.z, 0.1), snappedf(d, 0.01), int(cand[k][4])])
		if OS.get_environment("DZ_DIAG") != "":
			var fd := FileAccess.open(OS.get_environment("DZ_DIAG") + "_" + side + ".json", FileAccess.WRITE)
			fd.store_string(JSON.stringify(fora))
		print(side, ": pele fora do coturno abaixo do cano ", fora.size())
		print(side, ": inclinação da canela ", snappedf(rad_to_deg(U.angle_to((K - A).normalized())), 0.1),
			"°, espelho ", espelho, ", pele escondida ", n_in, " de ", cand.size(), ", peso da perna ", snappedf(wl_min, 0.01), "..", snappedf(wl_max, 0.01))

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
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "coturno", fl)
	im.generate_lods(25.0, 60.0, [])
	var m: ArrayMesh = im.get_mesh()
	var masks := []
	for si in dentro.size():
		var ks := PackedInt32Array((dentro[si] as Dictionary).keys())
		ks.sort()
		masks.append(ks)
	m.set_meta("pele_dentro", masks)
	m.set_meta("binds", PackedStringArray(["LeftLeg", "LeftFoot", "LeftToeBase", "RightLeg", "RightFoot", "RightToeBase"]))
	m.set_meta("bind_idx", PackedInt32Array([bind_of["LeftLeg"], bind_of["LeftFoot"], bind_of["LeftToeBase"],
		bind_of["RightLeg"], bind_of["RightFoot"], bind_of["RightToeBase"]]))
	var lods: Array = RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", [])
	print("vértices ", V.size(), ", triângulos ", I.size() / 3, ", níveis de detalhe ", lods.size(),
		", formato ", m.surface_get_format(0))
	var e := ResourceSaver.save(m, OUT, ResourceSaver.FLAG_COMPRESS)
	print("gravado ", OUT, " (", e, ")")
	quit()

## distância (cm, negativa dentro do coturno) por interpolação na grade do quadro do pé
func _sdf(c: Vector3) -> float:
	var g := (c - s_min) / s_step
	if g.x < 0.0 or g.y < 0.0 or g.z < 0.0 or g.x >= s_dims.x - 1 or g.y >= s_dims.y - 1 or g.z >= s_dims.z - 1:
		return 9.0
	var i := Vector3i(floori(g.x), floori(g.y), floori(g.z))
	var f := g - Vector3(i)
	var out := 0.0
	for dz in 2:
		for dy in 2:
			for dx in 2:
				var w := (f.x if dx else 1.0 - f.x) * (f.y if dy else 1.0 - f.y) * (f.z if dz else 1.0 - f.z)
				out += w * sdf[((i.z + dz) * s_dims.y + (i.y + dy)) * s_dims.x + (i.x + dx)]
	return out
