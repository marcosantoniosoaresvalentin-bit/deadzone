## SCAR OSSUÁRIO (skin lendária exclusiva do 1º passe de batalha): a SCAR de sempre (as mesmas peças de
## tools/build_scar.gd, sem mexer em nenhuma; só sem a alça e a massa de mira) com as peças de osso de
## tools/make_scar_ossuario.py por cima, cada uma simplificada até o número de triângulos dela
## (tools/ossuario_pecas.gd). A oclusão é calculada de novo com a arma e os ossos juntos: o metal escurece em volta dos
## ossos e os ossos onde encostam no metal (somada à oclusão fina de cada peça, que veio do campo de distância).
## Grava scar_oss.res (com a caveira da mira especial) e scar_oss_f.res (sem ela, para luneta ou holográfica), as duas
## com versões leves para longe (LOD) e o material assets/weapons/scar_oss.gdshader.
## Cada vértice: COLOR.r = peça / 15, COLOR.g = quina (metal) ou convexidade (osso, 0,5 = plano), COLOR.b = oclusão.
##
## uso: python3 tools/make_scar_ossuario.py pecas <pecas.bin>
##      godot --headless -s tools/build_scar_ossuario.gd -- --bin=<pecas.bin>[,<outro.bin>] [--no-ao]
extends "res://tools/build_scar.gd"

const PP = preload("res://tools/ossuario_pecas.gd")
const OUT_OSS := "res://assets/weapons/scar_oss.res"
const OUT_OSS_F := "res://assets/weapons/scar_oss_f.res"
const SHADER_OSS := "res://assets/weapons/scar_oss.gdshader"
const TEX_OSS_T := "res://assets/weapons/scar_oss_t.png"
const PECA_MIRA := "mira"       # a peça que sai quando a arma tem luneta/holográfica
const ERRO_CM := 0.04           # o quanto a simplificação pode tirar a superfície do lugar (cm)
# por peça: a caveira da mira fica a um palmo do olho mirando (quase nada); a coronha nunca aparece de perto
const ERRO_PECA := {"mira": 0.03, "relevo": 0.045, "caveira_encaixe": 0.06, "pente": 0.055, "costelas": 0.065,
	"mandibula": 0.05, "coronha": 0.06}

func mat_oss() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(SHADER_OSS)
	sm.set_shader_parameter("tex_n", load(TEX_N))
	sm.set_shader_parameter("tex_v", load(TEX_V))
	sm.set_shader_parameter("tex_t", load(TEX_OSS_T))
	return sm

func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var bins := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bin="):
			bins = a.substr(6)
	if bins == "":
		push_error("falta --bin=<pecas.bin> (python3 tools/make_scar_ossuario.py pecas <pecas.bin>)")
		quit(1)
		return
	var common := Part.new()
	common.add(await upper())
	common.add(rail(0.6, 45.4))
	common.add(charging())
	common.add(await lower())
	common.add(grip())
	common.add(await mag())
	common.add(await stock())
	common.add(hinge())
	common.add(barrel())
	common.add(await muzzle())
	common.add(controls())
	var pecas := []
	var tot := 0
	for b in bins.split(",", false):
		for p in PP.ler(b):
			var s: Dictionary = PP.simplificar(p, int(p.alvo), float(ERRO_PECA.get(p.nome, ERRO_CM)))
			tot += s.T.size() / 3
			print("  peça %-16s %7d -> %5d triângulos" % [p.nome, p.T.size() / 3, s.T.size() / 3])
			pecas.append(s)
	print("SCAR sem miras ", common.t.size() / 3, " triângulos + ossos ", tot)
	var mat := mat_oss()
	var m1: ArrayMesh = await montar(common, pecas, mat)
	var sem := pecas.filter(func(q): return String(q.nome) != PECA_MIRA)
	var m2: ArrayMesh = await montar(common, sem, mat)
	var e1 := ResourceSaver.save(m1, OUT_OSS, ResourceSaver.FLAG_COMPRESS)
	var e2 := ResourceSaver.save(m2, OUT_OSS_F, ResourceSaver.FLAG_COMPRESS)
	print("SCAR OSSUÁRIO pronta (", e1, ", ", e2, "): ", m1.get_aabb(), " em ", Time.get_ticks_msec() - t0, " ms")
	quit()

## a arma (Part, cm do desenho) e as peças de osso numa malha só, com oclusão das duas juntas e LOD
func montar(p: Part, pecas: Array, mat: Material) -> ArrayMesh:
	# ---- arma: como finish() de build_scar.gd (normais suavizadas até 36°, quina pelo bit E do código)
	var nt := p.t.size() / 3
	var P := PackedVector3Array()
	var NN := PackedVector3Array()
	var COD := PackedInt32Array()       # por canto: material
	var GG := PackedFloat32Array()      # por canto: quina (arma) ou convexidade (osso)
	var AOP := PackedFloat32Array()     # por canto: oclusão fina da peça (1 na arma)
	var OSSO := PackedByteArray()       # por canto: 1 = osso
	P.resize(nt * 3)
	var FN := PackedVector3Array()
	FN.resize(nt)
	var CA := PackedFloat32Array()
	CA.resize(nt * 3)
	var ok := PackedByteArray()
	ok.resize(nt)
	for i in nt:
		for k in 3:
			P[i * 3 + k] = model(p.v[p.t[i * 3 + k]])
		var a := P[i * 3]
		var b := P[i * 3 + 1]
		var c := P[i * 3 + 2]
		var cr := (b - a).cross(c - a)
		ok[i] = 1 if cr.length() > 1e-11 else 0
		FN[i] = cr.normalized() if ok[i] == 1 else Vector3.UP
		CA[i * 3] = (b - a).angle_to(c - a)
		CA[i * 3 + 1] = (c - b).angle_to(a - b)
		CA[i * 3 + 2] = (a - c).angle_to(b - c)
	var adj := {}
	for c in nt * 3:
		if ok[c / 3] == 0:
			continue
		var kk := _key(P[c])
		if adj.has(kk):
			(adj[kk] as Array).append(c)
		else:
			adj[kk] = [c]
	NN.resize(nt * 3)
	var lim := cos(deg_to_rad(36.0))
	for c in nt * 3:
		var f := c / 3
		if ok[f] == 0:
			continue
		var acc := Vector3.ZERO
		for c2 in adj[_key(P[c])]:
			var f2: int = int(c2) / 3
			if FN[f2].dot(FN[f]) >= lim:
				acc += FN[f2] * CA[int(c2)]
		NN[c] = acc.normalized() if acc.length_squared() > 1e-20 else FN[f]
	for i in nt:
		for k in 3:
			COD.append(p.m[i] & 15)
			GG.append(1.0 if (p.m[i] & E) != 0 else 0.0)
			AOP.append(1.0)
			OSSO.append(0)
	# ---- ossos: posição e normal do campo de distância, material por triângulo, convexidade e oclusão fina
	var ntb := 0
	for s in pecas:
		var V: PackedVector3Array = s.V
		var Nn: PackedVector3Array = s.N
		var A: PackedFloat32Array = s.A
		var T: PackedInt32Array = s.T
		var M: PackedInt32Array = s.M
		for i in T.size() / 3:
			for k in 3:
				var vi := T[i * 3 + k]
				P.append(model(V[vi]))
				NN.append(Vector3(Nn[vi].z, Nn[vi].y, -Nn[vi].x).normalized())
				COD.append(M[i])
				GG.append(clampf(A[vi * 4 + 1] * 0.5 + 0.5, 0.0, 1.0))
				AOP.append(A[vi * 4 + 2])
				OSSO.append(1)
			ok.append(1)
			ntb += 1
	var ntt := nt + ntb
	# ---- oclusão: raios de 5 cm contra a arma e os ossos juntos
	var AO := PackedFloat32Array()
	AO.resize(ntt * 3)
	AO.fill(1.0)
	if not no_ao:
		var space := get_root().world_3d.space
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		var shp := PhysicsServer3D.concave_polygon_shape_create()
		PhysicsServer3D.shape_set_data(shp, {"faces": P, "backface_collision": true})
		PhysicsServer3D.body_add_shape(body, shp)
		PhysicsServer3D.body_set_space(body, space)
		await physics_frame
		await physics_frame
		var dss := PhysicsServer3D.space_get_direct_state(space)
		var q := PhysicsRayQueryParameters3D.new()
		q.hit_back_faces = true
		var NR := 28
		var dirs: Array[Vector3] = []
		for i in NR:
			var u1 := (float(i) + 0.5) / float(NR)
			var ph := float(i) * 2.39996
			dirs.append(Vector3(sqrt(u1) * cos(ph), sqrt(u1) * sin(ph), sqrt(1.0 - u1)))
		var memo := {}
		for c in ntt * 3:
			if ok[c / 3] == 0:
				continue
			# chapa embaixo do relevo (6): fica só com a oclusão dos ossos em cima dela (vem da peça), para o vermelho
			# sair de debaixo dos ossos e não da beirada dela encostada no metal
			if OSSO[c] == 1 and COD[c] == 6:
				continue
			var n := NN[c]
			var mk := "%s|%d,%d,%d" % [_key(P[c]), roundi(n.x * 40.0), roundi(n.y * 40.0), roundi(n.z * 40.0)]
			if memo.has(mk):
				AO[c] = memo[mk]
				continue
			var tx := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			var ty := n.cross(tx)
			# osso simplificado sai até ERRO_CM do lugar: o raio começa um pouco mais longe para não bater nele mesmo
			var o := P[c] + n * (0.0009 if OSSO[c] == 1 else 0.0004)
			var occ := 0.0
			for d in dirs:
				q.from = o
				q.to = o + (tx * d.x + ty * d.y + n * d.z) * 0.05
				var h := dss.intersect_ray(q)
				if not h.is_empty():
					occ += 1.0 - ((h.position as Vector3) - o).length() / 0.05
			var ao := clampf(1.0 - occ / float(NR) * 1.7, 0.08, 1.0)
			memo[mk] = ao
			AO[c] = ao
		PhysicsServer3D.free_rid(body)
		PhysicsServer3D.free_rid(shp)
	# ---- malha
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var used := 0
	for i in ntt:
		if ok[i] == 0:
			continue
		used += 1
		var fn := (P[i * 3 + 1] - P[i * 3]).cross(P[i * 3 + 2] - P[i * 3])
		var ax := absf(fn.x)
		var ay := absf(fn.y)
		var az := absf(fn.z)
		for k in [0, 2, 1]:
			var c: int = i * 3 + k
			var q3 := P[c]
			var uv := Vector2(q3.z, q3.y) if (ax >= ay and ax >= az) else (Vector2(q3.x, q3.z) if ay >= az else Vector2(q3.x, q3.y))
			var ao := AO[c] if OSSO[c] == 0 else AOP[c] * (0.4 + 0.6 * AO[c])
			st.set_color(Color(float(COD[c]) / 15.0, GG[c], ao, 1.0))
			st.set_normal(NN[c])
			st.set_uv(uv * 20.0)
			st.add_vertex(q3)
	st.index()
	st.generate_tangents()
	var arr := st.commit_to_arrays()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat, "scar_oss", 0)
	im.generate_lods(25.0, 60.0, [])
	var am: ArrayMesh = im.get_mesh()
	am.surface_set_material(0, mat)
	var lods: Array = RenderingServer.mesh_get_surface(am.get_rid(), 0).get("lods", [])
	print("  triângulos: ", used, " (arma ", nt, ", ossos ", ntb, "), LODs ", lods.size())
	return am
