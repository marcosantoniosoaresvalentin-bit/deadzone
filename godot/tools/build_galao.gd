## Ferramenta (roda no computador, não vai no jogo): GALÃO DE COMBUSTÍVEL a partir do modelo do dono do jogo
## (vem comprimido com meshopt, que o Godot não lê: tools/galao_glb.py abre o arquivo e grava as listas cruas
## e as texturas reduzidas).
## Aqui: medidas de verdade (galão de 20 L: 46 cm de altura), base no chão (y = 0), centrado, simplificado
## (meshoptimizer do Godot) e gravado com níveis de detalhe (de longe o Godot desenha uma versão mais leve):
##   res://assets/items/galao.res (cheio) e galao_vazio.res (o vazio jogado no chão: só o nível leve)
##   texturas: galao_cor.jpg, galao_orm.jpg (oclusão, rugosidade, metal) e galao_normal.jpg
## uso:
##  1. python3 -I tools/galao_glb.py <galao.glb> <pasta>
##  2. copiar <pasta>/cor.jpg, orm.jpg e normal.jpg para assets/items/galao_*.jpg; godot --headless --path . --import
##  3. godot --headless --path . -s res://tools/build_galao.gd -- <pasta>
extends SceneTree

const OUT := "res://assets/items/galao"
const HT := 0.46              # altura (m)
const TRIS := 6000            # triângulos do modelo de perto
const TRIS_LO := 1600         # o vazio jogado no chão

func _init() -> void:
	var dir := "."
	for a in OS.get_cmdline_user_args():
		dir = a
	var P := _v3(FileAccess.get_file_as_bytes(dir + "/p.bin").to_float32_array())
	var N := _v3(FileAccess.get_file_as_bytes(dir + "/n.bin").to_float32_array())
	var uvf := FileAccess.get_file_as_bytes(dir + "/uv.bin").to_float32_array()
	var UV := PackedVector2Array()
	UV.resize(uvf.size() / 2)
	for i in UV.size():
		UV[i] = Vector2(uvf[i * 2], uvf[i * 2 + 1])
	var I := FileAccess.get_file_as_bytes(dir + "/i.bin").to_int32_array()
	# o Godot desenha os triângulos na ordem contrária à do glTF
	for t in I.size() / 3:
		var s := I[t * 3 + 1]
		I[t * 3 + 1] = I[t * 3 + 2]
		I[t * 3 + 2] = s
	var bb := AABB(P[0], Vector3.ZERO)
	for p in P:
		bb = bb.expand(p)
	var k := HT / bb.size.y
	var c := bb.get_center()
	for i in P.size():
		P[i] = Vector3((P[i].x - c.x) * k, (P[i].y - bb.position.y) * k, (P[i].z - c.z) * k)
	print("original: ", P.size(), " vértices, ", I.size() / 3, " triângulos, caixa ", bb.size * k)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "galao"
	mat.albedo_texture = load(OUT + "_cor.jpg")
	mat.metallic = 1.0
	mat.roughness = 1.0
	mat.metallic_texture = load(OUT + "_orm.jpg")
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.roughness_texture = load(OUT + "_orm.jpg")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.ao_enabled = true
	mat.ao_texture = load(OUT + "_orm.jpg")
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = load(OUT + "_normal.jpg")
	var full := _reduce(P, N, UV, I, TRIS)
	_save(full, mat, OUT + ".res", true)
	var lo := _reduce(P, N, UV, I, TRIS_LO)
	_save(lo, mat, OUT + "_vazio.res", false)
	quit()

## simplifica para perto de "want" triângulos: devolve as listas só com os vértices usados
func _reduce(P: PackedVector3Array, N: PackedVector3Array, UV: PackedVector2Array, I: PackedInt32Array, want: int) -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = UV
	arr[Mesh.ARRAY_INDEX] = I
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	var best := I
	var info := []
	for l in im.get_surface_lod_count(0):
		var li := im.get_surface_lod_indices(0, l)
		info.append(li.size() / 3)
		if absi(li.size() / 3 - want) < absi(best.size() / 3 - want):
			best = li
	# a geração junta vértices iguais: os índices dos níveis apontam para as listas novas da superfície
	var na := im.get_surface_arrays(0)
	var SP: PackedVector3Array = na[Mesh.ARRAY_VERTEX]
	var SN: PackedVector3Array = na[Mesh.ARRAY_NORMAL]
	var SU: PackedVector2Array = na[Mesh.ARRAY_TEX_UV]
	print("  níveis ", info, " escolhido ", best.size() / 3)
	var remap := PackedInt32Array()
	remap.resize(SP.size())
	remap.fill(-1)
	var VP := PackedVector3Array()
	var VN := PackedVector3Array()
	var VU := PackedVector2Array()
	var VI := PackedInt32Array()
	VI.resize(best.size())
	for j in best.size():
		var v := best[j]
		if remap[v] < 0:
			remap[v] = VP.size()
			VP.append(SP[v])
			VN.append(SN[v])
			VU.append(SU[v])
		VI[j] = remap[v]
	return [VP, VN, VU, VI]

## grava com tangentes (relevo) e, no de perto, os níveis de detalhe para longe
func _save(L: Array, mat: Material, path: String, lods: bool) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = L[0]
	a[Mesh.ARRAY_NORMAL] = L[1]
	a[Mesh.ARRAY_TEX_UV] = L[2]
	a[Mesh.ARRAY_INDEX] = L[3]
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.generate_tangents()
	var am: ArrayMesh
	if lods:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mat, "galao")
		im.generate_lods(25.0, 60.0, [])
		var info := []
		for l in im.get_surface_lod_count(0):
			info.append(im.get_surface_lod_indices(0, l).size() / 3)
		print("  níveis de longe ", info)
		am = im.get_mesh()
	else:
		am = st.commit()
		am.surface_set_material(0, mat)
		am.surface_set_name(0, "galao")
	print(path, " ", ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS), " — ", (L[0] as PackedVector3Array).size(),
		" vértices, ", (L[3] as PackedInt32Array).size() / 3, " triângulos, caixa ", am.get_aabb())

static func _v3(f: PackedFloat32Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(f.size() / 3)
	for i in o.size():
		o[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return o
