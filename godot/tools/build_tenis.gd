## Ferramenta (roda no computador, não vai no jogo): encaixa um tênis feito em código nos dois pés do personagem
## masculino. É a mesma conta do tools/build_coturno.gd (copiada, com argumentos):
##  - acha o quadro do pé pelas juntas do esqueleto (tornozelo, dedos, joelho); o pé esquerdo é o espelho do direito;
##  - a canela do boneco é um pouco inclinada na pose de descanso: o colarinho inclina junto (pelo peso da perna);
##  - copia os pesos (perna, pé, dedos) da pele mais próxima, então o tênis dobra igual ao pé em qualquer animação;
##  - marca os vértices da pele que ficam dentro do tênis (o jogo tira esses triângulos quando ele está calçado).
## Com --meia=Z (cm) faz também a meia: a própria pele do tornozelo, de um pouco abaixo do colarinho até a altura Z,
## afastada 2 a 3 mm para fora, com os pesos exatos de cada vértice da pele (a meia nunca atravessa a perna em nenhuma
## animação), cortada reta em Z, com uma beirada que entra na pele (não fica fresta entre a meia e a perna). A pele
## escondida para em --zpele (uns 2 cm abaixo da boca da meia: o triângulo de pele que sai fica todo por baixo dela).
## UV da meia: u = volta em torno da perna (0 atrás, 0,25 do lado de fora, 0,5 na frente), v = altura; a região da
## folha vem no JSON ("meia_uv": x, y, largura, altura, margem, u máximo, z de baixo, z de cima[, z de baixo e de cima
## da faixa do forro]). Com a faixa do forro a meia ganha a parede de dentro: a mesma pele 0,5 mm para dentro, virada
## para dentro, emendada na beirada da boca, com a cor escura do forro (mais escura para o fundo). Com a perna dentro
## ela nunca aparece (fica por dentro da pele e de costas para quem olha de fora); sem a perna (ícone, só o calçado) a
## boca da meia mostra o forro em vez de um buraco com um aro fino em volta.
##   godot --headless --path . -s res://tools/build_tenis.gd -- --base=/tmp/tenis_baixo_base.json \
##       --out=res://assets/outfit/tenis_baixo.res --zpele=10.0 --meia=12.0
##   godot --headless --path . -s res://tools/build_tenis.gd -- --base=/tmp/tenis_alto_base.json \
##       --out=res://assets/outfit/tenis_alto.res --zpele=17.0
extends SceneTree

const SIGMA := 1.6          # raio (cm) da mistura de pesos copiados da pele
const FOLGA := 1.2          # pele até esta distância (cm) fora do tênis também é escondida
const MEIA_BAIXO := 3.0     # a meia começa nesta altura (cm, centro do triângulo da pele), por dentro do tênis
const MEIA_FRENTE := 9.5    # e não passa deste Y (cm, para a frente do tornozelo): os dedos ficam só com o tênis
const MEIA_GROSSA := 0.3    # afastamento da meia (cm) no punho; mais embaixo, dentro do tênis, MEIA_FINA
const MEIA_FINA := 0.22

var OUT := "res://assets/outfit/tenis_baixo.res"
var Z_PELE := 10.0          # acima disso a pele continua (fica dentro do colarinho ou da meia)
var MEIA := 0.0             # boca da meia (cm); 0 = sem meia
var Z_LIMITE := -1.0        # nenhum triângulo de pele tirado passa desta altura (padrão: 3 mm abaixo da boca da meia,
                            # ou 1 cm acima de Z_PELE): o vértice mais alto dele volta a aparecer (fica por baixo da
                            # meia ou do colarinho)

var sdf: PackedFloat32Array
var s_min := Vector3.ZERO
var s_step := 0.5
var s_dims := Vector3i.ZERO

func _init() -> void:
	var base_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--base="):
			base_path = a.substr(7)
		elif a.begins_with("--out="):
			OUT = a.substr(6)
		elif a.begins_with("--zpele="):
			Z_PELE = float(a.substr(8))
		elif a.begins_with("--meia="):
			MEIA = float(a.substr(7))
		elif a.begins_with("--zlimite="):
			Z_LIMITE = float(a.substr(10))
	if Z_LIMITE < 0.0:
		Z_LIMITE = MEIA - 0.3 if MEIA > 0.0 else Z_PELE + 1.0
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
	var mu: Array = base.get("meia_uv", [])
	var mc: Array = base.get("meia_c", [0.2, -0.7])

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

	var surf := []            # arrays de cada superfície do corpo
	for si in body.mesh.get_surface_count():
		surf.append(body.mesh.surface_get_arrays(si))

	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array()
	var UV := PackedVector2Array(); var B := PackedInt32Array(); var W := PackedFloat32Array()
	var C0 := PackedFloat32Array(); var C1 := PackedFloat32Array(); var I := PackedInt32Array()
	var dentro := []          # por superfície do corpo: vértices escondidos pelo tênis
	for si in surf.size():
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
		for si in surf.size():
			var a: Array = surf[si]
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
		var cmap := {}
		for k in cand.size():
			var e: Array = cand[k]
			var r: Vector3 = (e[0] as Vector3) - O
			pts.append(Vector3(r.dot(X), r.dot(F), r.dot(U)))
			cmap[int(e[4]) * 1000000 + int(e[5])] = k
		# pele escondida: abaixo de Z_PELE e dentro do tênis (ou até FOLGA cm fora)
		var n_in := 0
		for k in cand.size():
			var c: Vector3 = pts[k]
			if c.z < Z_PELE and _sdf(c) < FOLGA:
				(dentro[int(cand[k][4])] as Dictionary)[int(cand[k][5])] = true
				n_in += 1
		# triângulo de pele comprido: com dois cantos escondidos ele sai inteiro; se ele passa de Z_LIMITE, o canto
		# escondido mais alto volta (senão ficava um buraco na perna acima da meia ou do colarinho)
		var n_volta := 0
		var mudou := true
		while mudou:
			mudou = false
			for si in surf.size():
				var IDX: PackedInt32Array = surf[si][Mesh.ARRAY_INDEX]
				var esc: Dictionary = dentro[si]
				for f in range(0, IDX.size(), 3):
					var ne := int(esc.has(IDX[f])) + int(esc.has(IDX[f + 1])) + int(esc.has(IDX[f + 2]))
					if ne < 2:
						continue
					# só os triângulos deste pé (os do outro pé já foram vistos na vez dele)
					var nloc := int(cmap.has(si * 1000000 + IDX[f])) + int(cmap.has(si * 1000000 + IDX[f + 1])) + int(cmap.has(si * 1000000 + IDX[f + 2]))
					if nloc < 2:
						continue
					var zmax := -99.0
					var alto := -1; var z_alto := -99.0
					for j in 3:
						var kk: int = cmap.get(si * 1000000 + IDX[f + j], -1)
						var z := 99.0 if kk < 0 else pts[kk].z
						zmax = maxf(zmax, z)
						if esc.has(IDX[f + j]) and z > z_alto:
							z_alto = z; alto = IDX[f + j]
					if zmax > Z_LIMITE and alto >= 0:
						esc.erase(alto)
						n_in -= 1
						n_volta += 1
						mudou = true
		if n_volta > 0:
			print(side, ": ", n_volta, " vértices de pele voltaram (triângulo passava de ", Z_LIMITE, " cm)")
		# vértices do tênis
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
		var n_meia := 0
		if MEIA > 0.0 and mu.size() >= 8:
			n_meia = _meia(surf, cand, cmap, pts, mu, mc, (K - A).normalized(), V, N, T, UV, B, W, C0, C1, I)
		# diagnóstico: pele abaixo do colarinho que fica fora (ou quase na superfície) do tênis
		var fora := []
		for k in cand.size():
			var c: Vector3 = pts[k]
			var d := _sdf(c)
			if c.z < Z_PELE and d >= FOLGA:
				fora.append([snappedf(c.x, 0.1), snappedf(c.y, 0.1), snappedf(c.z, 0.1), snappedf(d, 0.01), int(cand[k][4])])
		if OS.get_environment("DZ_DIAG") != "":
			var fd := FileAccess.open(OS.get_environment("DZ_DIAG") + "_" + side + ".json", FileAccess.WRITE)
			fd.store_string(JSON.stringify(fora))
		# o triângulo de pele que sai (dois cantos escondidos) vai até que altura? (tem de ficar por baixo da meia
		# ou do colarinho)
		var z_sai := -1.0
		var y_sai := 0.0
		for si in surf.size():
			var IDX: PackedInt32Array = surf[si][Mesh.ARRAY_INDEX]
			var esc: Dictionary = dentro[si]
			for f in range(0, IDX.size(), 3):
				var ne := int(esc.has(IDX[f])) + int(esc.has(IDX[f + 1])) + int(esc.has(IDX[f + 2]))
				if ne < 2:
					continue
				for j in 3:
					var kk: int = cmap.get(si * 1000000 + IDX[f + j], -1)
					if kk >= 0 and pts[kk].z > z_sai:
						z_sai = pts[kk].z
						y_sai = pts[kk].y
		print(side, ": pele fora do tênis abaixo do colarinho ", fora.size(), ", triângulo de pele tirado mais alto ",
			snappedf(z_sai, 0.01), " cm (y ", snappedf(y_sai, 0.1), "), triângulos da meia ", n_meia)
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
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "tenis", fl)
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
	var lt := []
	for l in lods:
		lt.append(int((l.get("index_data", PackedByteArray()) as PackedByteArray).size() / (2 if V.size() <= 65536 else 4) / 3))
	print("vértices ", V.size(), ", triângulos ", I.size() / 3, ", níveis de detalhe ", lods.size(), " ", lt,
		", formato ", m.surface_get_format(0))
	var e := ResourceSaver.save(m, OUT, ResourceSaver.FLAG_COMPRESS)
	print("gravado ", OUT, " (", e, ")")
	quit()

## meia feita da pele do tornozelo (ver o comentário do começo); devolve quantos triângulos fez
func _meia(surf: Array, cand: Array, cmap: Dictionary, pts: PackedVector3Array, mu: Array, mc: Array, up: Vector3,
		V: PackedVector3Array, N: PackedVector3Array, T: PackedFloat32Array, UV: PackedVector2Array,
		B: PackedInt32Array, W: PackedFloat32Array, C0: PackedFloat32Array, C1: PackedFloat32Array,
		I: PackedInt32Array) -> int:
	var lP := PackedVector3Array(); var lN := PackedVector3Array(); var lUV := PackedVector2Array()
	var lB := PackedInt32Array(); var lW := PackedFloat32Array(); var lF := PackedInt32Array()
	var idx_of := {}
	var bordas := []          # beirada de cima: [registro a, registro b] na ordem do polígono
	var forro := mu.size() >= 10              # o JSON traz a faixa do forro: faz a parede de dentro
	for si in surf.size():
		var a: Array = surf[si]
		var PV: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var PN: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var PB = a[Mesh.ARRAY_BONES]
		var PW = a[Mesh.ARRAY_WEIGHTS]
		var nb: int = PB.size() / PV.size()
		var IDX: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for f in range(0, IDX.size(), 3):
			var rec := []
			for j in 3:
				var v := IDX[f + j]
				var k: int = cmap.get(si * 1000000 + v, -1)
				if k < 0:
					break
				var w := {}
				for kb in nb:
					var ww := float(PW[v * nb + kb])
					if ww > 0.0:
						w[int(PB[v * nb + kb])] = float(w.get(int(PB[v * nb + kb]), 0.0)) + ww
				rec.append({"key": str(si) + ":" + str(v), "c": pts[k], "p": PV[v], "n": PN[v].normalized(), "w": w,
					"top": false})
			if rec.size() < 3:
				continue
			var c0: Vector3 = rec[0].c; var c1: Vector3 = rec[1].c; var c2: Vector3 = rec[2].c
			var cz := (c0.z + c1.z + c2.z) / 3.0
			var cy := (c0.y + c1.y + c2.y) / 3.0
			if cz < MEIA_BAIXO or cy > MEIA_FRENTE or minf(c0.z, minf(c1.z, c2.z)) >= MEIA:
				continue
			# corta em z = MEIA (fica a parte de baixo)
			var poly := []
			for j in 3:
				var ra: Dictionary = rec[j]; var rb: Dictionary = rec[(j + 1) % 3]
				var ain: bool = (ra.c as Vector3).z <= MEIA
				var bin: bool = (rb.c as Vector3).z <= MEIA
				if ain:
					poly.append(ra)
				if ain != bin:
					var t: float = (MEIA - (ra.c as Vector3).z) / ((rb.c as Vector3).z - (ra.c as Vector3).z)
					var w := {}
					for kb in ra.w:
						w[kb] = float(w.get(kb, 0.0)) + float(ra.w[kb]) * (1.0 - t)
					for kb in rb.w:
						w[kb] = float(w.get(kb, 0.0)) + float(rb.w[kb]) * t
					var ka: String = ra.key; var kb2: String = rb.key
					poly.append({"key": "e" + (ka + "|" + kb2 if ka < kb2 else kb2 + "|" + ka),
						"c": (ra.c as Vector3).lerp(rb.c, t), "p": (ra.p as Vector3).lerp(rb.p, t),
						"n": (ra.n as Vector3).lerp(rb.n, t).normalized(), "w": w, "top": true})
			if poly.size() < 3:
				continue
			# costura do u atrás: o triângulo que atravessa usa u + 1 nos cantos do começo
			var us := []
			var umin := 9.0; var umax := -9.0
			for r in poly:
				var u := _u_meia(r.c, mc)
				us.append(u)
				umin = minf(umin, u); umax = maxf(umax, u)
			var vi := []
			for j in poly.size():
				var u: float = us[j]
				var key: String = poly[j].key
				if umax - umin > 0.5 and u < 0.5:
					u += 1.0
					key += "+"
				if not idx_of.has(key):
					idx_of[key] = lP.size()
					_meia_vert(poly[j], u, mu, lP, lN, lUV, lB, lW, false, up)
				vi.append(idx_of[key])
			for j in range(1, poly.size() - 1):
				lF.append_array([vi[0], vi[j], vi[j + 1]])
			# parede de dentro (forro): os mesmos cantos, virada para dentro (triângulo ao contrário)
			if forro:
				var wi := []
				for j in poly.size():
					var u: float = us[j]
					var key: String = "w" + String(poly[j].key)
					if umax - umin > 0.5 and u < 0.5:
						u += 1.0
						key += "+"
					if not idx_of.has(key):
						idx_of[key] = lP.size()
						_forro_vert(poly[j], u, mu, lP, lN, lUV, lB, lW)
					wi.append(idx_of[key])
				for j in range(1, poly.size() - 1):
					lF.append_array([wi[0], wi[j + 1], wi[j]])
			for j in poly.size():
				var ra: Dictionary = poly[j]; var rb: Dictionary = poly[(j + 1) % poly.size()]
				if ra.top and rb.top:
					bordas.append([ra, rb])
	# beirada: da boca da meia para dentro da pele (o polígono anda a -> b; a beirada, do outro lado, b -> a)
	for e in bordas:
		var ra: Dictionary = e[0]; var rb: Dictionary = e[1]
		var ua := _u_meia(ra.c, mc); var ub := _u_meia(rb.c, mc)
		if absf(ua - ub) > 0.5:
			if ua < ub: ua += 1.0
			else: ub += 1.0
		var ids := []
		for pr in [[rb, ub, false], [ra, ua, false], [ra, ua, true], [rb, ub, true]]:
			var key: String = "b" + ("i" if pr[2] else "o") + String(pr[0].key) + ("+" if pr[1] >= 1.0 else "")
			if not idx_of.has(key):
				idx_of[key] = lP.size()
				_meia_vert(pr[0], pr[1], mu, lP, lN, lUV, lB, lW, true, up, pr[2])
			ids.append(idx_of[key])
		lF.append_array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]])
	# tangentes pela UV (mesma convenção do make_tenis.py: sinal da bitangente = para cima na textura)
	var t1 := PackedVector3Array(); var t2 := PackedVector3Array()
	t1.resize(lP.size()); t2.resize(lP.size())
	for f in range(0, lF.size(), 3):
		var i0 := lF[f]; var i1 := lF[f + 1]; var i2 := lF[f + 2]
		var e1 := lP[i1] - lP[i0]; var e2 := lP[i2] - lP[i0]
		var d1 := lUV[i1] - lUV[i0]; var d2 := lUV[i2] - lUV[i0]
		var r := d1.x * d2.y - d2.x * d1.y
		if absf(r) < 1e-12:
			r = 1e-12
		var sdir := (e1 * d2.y - e2 * d1.y) / r
		var tdir := (e2 * d1.x - e1 * d2.x) / r
		for i in [i0, i1, i2]:
			t1[i] += sdir; t2[i] += tdir
	var base_i := V.size()
	for i in lP.size():
		var n := lN[i]
		var t := (t1[i] - n * n.dot(t1[i]))
		if t.length() < 1e-9:
			t = n.cross(up) if absf(n.dot(up)) < 0.95 else n.cross(Vector3(1, 0, 0))
		t = t.normalized()
		var sg := 1.0 if n.cross(t).dot(-t2[i]) >= 0.0 else -1.0
		V.append(lP[i]); N.append(n); UV.append(lUV[i])
		T.append_array([t.x, t.y, t.z, sg])
		for k in 4:
			B.append(lB[i * 4 + k]); W.append(lW[i * 4 + k])
		C0.append_array([t.x, t.y, t.z, n.x])
		C1.append_array([n.y, n.z, sg, 0.0])
	for f in lF.size():
		I.append(base_i + lF[f])
	return lF.size() / 3

## u da meia: ângulo em volta do eixo da perna (0 atrás, 0,25 do lado de fora, 0,5 na frente, 0,75 do lado de dentro)
func _u_meia(c: Vector3, mc: Array) -> float:
	return fposmod(atan2(c.x - float(mc[0]), -(c.y - float(mc[1]))) / TAU, 1.0)

func _meia_vert(r: Dictionary, u: float, mu: Array, lP: PackedVector3Array, lN: PackedVector3Array,
		lUV: PackedVector2Array, lB: PackedInt32Array, lW: PackedFloat32Array, borda: bool, up: Vector3,
		dentro := false) -> void:
	var c: Vector3 = r.c
	var n: Vector3 = r.n
	var off := lerpf(MEIA_FINA, MEIA_GROSSA, smoothstep(MEIA - 2.4, MEIA - 2.0, c.z))
	if borda and dentro:
		lP.append((r.p as Vector3) - n * 0.05)
		lN.append(up)
	elif borda:
		lP.append((r.p as Vector3) + n * off)
		lN.append((n + up).normalized())
	else:
		lP.append((r.p as Vector3) + n * off)
		lN.append(n)
	var pad := float(mu[4])
	var x := float(mu[0]) + pad + u / float(mu[5]) * (float(mu[2]) - 2.0 * pad)
	# beirada: a linha de cima da região (o canto de dentro um pouco abaixo: com v igual nos dois cantos a direção do
	# relevo saía nula e a beirada ficava cinza)
	var fv := (0.015 if dentro else 0.0) if borda else clampf((float(mu[7]) - c.z) / (float(mu[7]) - float(mu[6])), 0.0, 1.0)
	var y := float(mu[1]) + pad + fv * (float(mu[3]) - 2.0 * pad)
	lUV.append(Vector2(x, y))
	_pesos(r, lB, lW)

## parede de dentro da meia (forro): a pele 0,5 mm para dentro (como o canto de dentro da beirada), virada para dentro;
## v na faixa do forro da folha, da boca (em cima da faixa) até o fundo da meia (embaixo, mais escuro)
func _forro_vert(r: Dictionary, u: float, mu: Array, lP: PackedVector3Array, lN: PackedVector3Array,
		lUV: PackedVector2Array, lB: PackedInt32Array, lW: PackedFloat32Array) -> void:
	var c: Vector3 = r.c
	var n: Vector3 = r.n
	lP.append((r.p as Vector3) - n * 0.05)
	lN.append(-n)
	var pad := float(mu[4])
	var x := float(mu[0]) + pad + u / float(mu[5]) * (float(mu[2]) - 2.0 * pad)
	var f := clampf((c.z - MEIA_BAIXO) / (MEIA - MEIA_BAIXO), 0.0, 1.0)      # 0 = fundo, 1 = boca
	var zf := lerpf(float(mu[8]) + 0.08, float(mu[9]) - 0.08, f)            # longe da borda da faixa (filtro)
	var fv := (float(mu[7]) - zf) / (float(mu[7]) - float(mu[6]))
	var y := float(mu[1]) + pad + fv * (float(mu[3]) - 2.0 * pad)
	lUV.append(Vector2(x, y))
	_pesos(r, lB, lW)

## os 4 maiores pesos da pele do vértice (normalizados)
func _pesos(r: Dictionary, lB: PackedInt32Array, lW: PackedFloat32Array) -> void:
	var ks: Array = r.w.keys()
	ks.sort_custom(func(p, q): return float(r.w[p]) > float(r.w[q]))
	var tot := 0.0
	for k in mini(4, ks.size()):
		tot += float(r.w[ks[k]])
	for k in 4:
		if k < ks.size():
			lB.append(int(ks[k])); lW.append(float(r.w[ks[k]]) / maxf(tot, 1e-6))
		else:
			lB.append(0); lW.append(0.0)

## distância (cm, negativa dentro do tênis) por interpolação na grade do quadro do pé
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
