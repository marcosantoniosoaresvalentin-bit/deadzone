## Ferramenta (roda no computador, não vai no jogo): ULTRALEVE (planador a motor) a partir do modelo enviado
## pelo dono do jogo (uma malha só de 4,6 milhões de triângulos, nariz em -X, asa ao longo de Z).
## Um script em Python já separou as pás da hélice (dentro da gaiola, atrás) do resto, girou o nariz para +Z,
## pôs em metros (escala 4: 7,6 m de asa) com os pneus no y = 0 e gravou as duas partes em arquivos crus
## (pontos, normais, uv, índices). Aqui cada parte é simplificada (meshoptimizer do Godot) e gravada:
##  res://assets/vehicles/glider_body.res (corpo) e glider_prop.res (pás, com a origem no eixo; giram em Z).
## Mostra o centro da hélice (vai em veh_parts.gd). Texturas: glider_0/1/2.jpg (cor, metal/rugosidade, normal).
## uso: godot --headless --path . -s res://tools/build_glider.gd -- <pasta dos .bin>
extends SceneTree

const BODY_TRIS := 70000
const PROP_TRIS := 5000

func _init() -> void:
	var dir := "."
	for a in OS.get_cmdline_user_args():
		dir = a
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/vehicles/glider_0.jpg")
	mat.metallic = 1.0
	mat.roughness = 1.0
	mat.metallic_texture = load("res://assets/vehicles/glider_1.jpg")
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.roughness_texture = load("res://assets/vehicles/glider_1.jpg")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/vehicles/glider_2.jpg")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for part in [["body", BODY_TRIS], ["prop", PROP_TRIS]]:
		var nm: String = part[0]
		var P := _v3(FileAccess.get_file_as_bytes(dir + "/" + nm + "_p.bin").to_float32_array())
		var N := _v3(FileAccess.get_file_as_bytes(dir + "/" + nm + "_n.bin").to_float32_array())
		var uvf := FileAccess.get_file_as_bytes(dir + "/" + nm + "_uv.bin").to_float32_array()
		var UV := PackedVector2Array()
		UV.resize(uvf.size() / 2)
		for i in UV.size():
			UV[i] = Vector2(uvf[i * 2], uvf[i * 2 + 1])
		var I := FileAccess.get_file_as_bytes(dir + "/" + nm + "_i.bin").to_int32_array()
		# o Godot desenha os triângulos na ordem contrária à do glTF
		for t in I.size() / 3:
			var s := I[t * 3 + 1]
			I[t * 3 + 1] = I[t * 3 + 2]
			I[t * 3 + 2] = s
		var shift := Vector3.ZERO
		if nm == "prop":
			# eixo de verdade: meio da caixa das pontas das pás (6 pás: simétrico)
			var bb := AABB(P[0], Vector3.ZERO)
			for p in P:
				bb = bb.expand(p)
			shift = Vector3(bb.get_center().x, bb.get_center().y, 0.0)
			for i in P.size():
				P[i] -= shift
			print("ajuste do eixo da hélice ", shift)
		print(nm, " vértices ", P.size(), " triângulos ", I.size() / 3)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = P
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_TEX_UV] = UV
		arr[Mesh.ARRAY_INDEX] = I
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		var t0 := Time.get_ticks_msec()
		im.generate_lods(25.0, 60.0, [])
		var want: int = part[1]
		var best := I
		var info := []
		for l in im.get_surface_lod_count(0):
			var li := im.get_surface_lod_indices(0, l)
			info.append(li.size() / 3)
			if absi(li.size() / 3 - want) < absi(best.size() / 3 - want):
				best = li
		# a geração junta vértices iguais: os índices dos níveis apontam para as listas novas da superfície
		var na := im.get_surface_arrays(0)
		P = na[Mesh.ARRAY_VERTEX]
		N = na[Mesh.ARRAY_NORMAL]
		UV = na[Mesh.ARRAY_TEX_UV]
		print("  lods ", info, " (", Time.get_ticks_msec() - t0, " ms) escolhido ", best.size() / 3)
		# só os vértices usados
		var remap := PackedInt32Array()
		remap.resize(P.size())
		remap.fill(-1)
		var VP := PackedVector3Array()
		var VN := PackedVector3Array()
		var VU := PackedVector2Array()
		var VI := PackedInt32Array()
		VI.resize(best.size())
		for k in best.size():
			var v := best[k]
			if remap[v] < 0:
				remap[v] = VP.size()
				VP.append(P[v])
				VN.append(N[v])
				VU.append(UV[v])
			VI[k] = remap[v]
		var o := []
		o.resize(Mesh.ARRAY_MAX)
		o[Mesh.ARRAY_VERTEX] = VP
		o[Mesh.ARRAY_NORMAL] = VN
		o[Mesh.ARRAY_TEX_UV] = VU
		o[Mesh.ARRAY_INDEX] = VI
		var st := SurfaceTool.new()
		st.create_from_arrays(o)
		st.generate_tangents()
		var am := st.commit()
		am.surface_set_material(0, mat)
		var path := "res://assets/vehicles/glider_%s.res" % nm
		print("  ", path, " ", ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS), " vértices ", VP.size(), " aabb ", am.get_aabb())
	quit()

static func _v3(f: PackedFloat32Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(f.size() / 3)
	for i in o.size():
		o[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return o
