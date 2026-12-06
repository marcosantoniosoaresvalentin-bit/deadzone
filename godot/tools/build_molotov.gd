## Ferramenta (roda no computador, não vai no jogo): garrafa molotov a partir do modelo do dono do jogo.
## O modelo veio com a garrafa e o pano grudados numa malha só e com a textura borrada. Aqui:
##  - a garrafa é refeita no formato do modelo (corpo achatado, ombro, gargalo e boca) com vidro verde de
##    verdade (meio transparente, com reflexo) e o combustível âmbar dentro até pouco mais da metade;
##  - o pano é o do modelo (o que fica para fora do vidro), com cor de algodão sujo.
## Grava res://assets/items/molotov.res (malha com os materiais, 1,9 de altura, centrada na origem).
## O modelo original (molotov_src.glb) não fica no projeto: para rodar de novo, coloque-o em SRC. O pano usa as
## texturas molotov_src_item_0.jpg e _2.jpg, que ficam.
## uso: godot --headless --path . -s res://tools/build_molotov.gd
extends SceneTree

const SRC := "res://assets/items/molotov_src.glb"
const OUT := "res://assets/items/molotov.res"
const FILL_Y := -0.12          # altura do combustível
const SEG := 40

## perfil da garrafa: [altura, raio em x, raio em z]
const CX := 0.18               # o eixo da garrafa no modelo original (o resultado sai centrado)
const PROF := [
	[-0.95, 0.27, 0.27], [-0.935, 0.3, 0.3], [-0.9, 0.31, 0.31], [0.02, 0.31, 0.31], [0.1, 0.275, 0.275],
	[0.18, 0.205, 0.205], [0.28, 0.165, 0.165], [0.4, 0.146, 0.146], [0.84, 0.14, 0.14],
	[0.85, 0.165, 0.165], [0.93, 0.165, 0.165], [0.945, 0.14, 0.14],
]

static func rad(y: float) -> Vector2:
	for i in PROF.size() - 1:
		var a: Array = PROF[i]
		var b: Array = PROF[i + 1]
		if y >= a[0] and y <= b[0]:
			var t: float = (y - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-5)
			return Vector2(lerpf(a[1], b[1], t), lerpf(a[2], b[2], t))
	return Vector2(0.0, 0.0)

## casca de revolução (oval) do perfil P, de dentro (inset) e até a altura y_top
static func lathe(P: Array, inset: float, flip: bool) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in P.size() - 1:
		var a: Array = P[i]
		var b: Array = P[i + 1]
		for s in SEG:
			var t0 := TAU * s / SEG
			var t1 := TAU * (s + 1) / SEG
			var q := [
				Vector3(cos(t0) * (a[1] - inset), a[0], sin(t0) * (a[2] - inset)),
				Vector3(cos(t1) * (a[1] - inset), a[0], sin(t1) * (a[2] - inset)),
				Vector3(cos(t1) * (b[1] - inset), b[0], sin(t1) * (b[2] - inset)),
				Vector3(cos(t0) * (b[1] - inset), b[0], sin(t0) * (b[2] - inset)),
			]
			var uv := [Vector2(float(s) / SEG, 1.0 - (a[0] + 0.95) / 1.9), Vector2(float(s + 1) / SEG, 1.0 - (a[0] + 0.95) / 1.9),
				Vector2(float(s + 1) / SEG, 1.0 - (b[0] + 0.95) / 1.9), Vector2(float(s) / SEG, 1.0 - (b[0] + 0.95) / 1.9)]
			var tri := [0, 2, 1, 0, 3, 2] if not flip else [0, 1, 2, 0, 2, 3]
			for k in tri:
				st.set_uv(uv[k])
				st.add_vertex(q[k])
	return st

## tampa plana (fundo da garrafa ou topo do combustível)
static func cap(st: SurfaceTool, y: float, rx: float, rz: float, up: bool) -> void:
	for s in SEG:
		var t0 := TAU * s / SEG
		var t1 := TAU * (s + 1) / SEG
		var p := [Vector3(0, y, 0), Vector3(cos(t0) * rx, y, sin(t0) * rz), Vector3(cos(t1) * rx, y, sin(t1) * rz)]
		var tri := [0, 1, 2] if up else [0, 2, 1]
		for k in tri:
			st.set_uv(Vector2(0.5 + p[k].x, 0.5 + p[k].z))
			st.add_vertex(p[k])

func _init() -> void:
	var n: Node3D = load(SRC).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var src_mat: Material = mi.mesh.surface_get_material(0)
	var a: Array = mi.mesh.surface_get_arrays(0)
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var UV: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	# pano: os triângulos do modelo que ficam para fora do vidro (do ombro para cima)
	var rag_ix := PackedInt32Array()
	for q in range(0, I.size(), 3):
		var c := (V[I[q]] + V[I[q + 1]] + V[I[q + 2]]) / 3.0
		if c.y < 0.1:
			continue
		var r := rad(clampf(c.y, -0.95, 0.935))
		var rn := Vector2((c.x - CX) / maxf(r.x, 0.01), c.z / maxf(r.y, 0.01)).length() if r.x > 0.0 else 9.0
		if c.y > 0.945 or rn > (1.1 if c.y > 0.45 else 1.22) or (c.y > 0.62 and rn < 0.88):        # para fora, ou enfiado no gargalo
			rag_ix.append(I[q]); rag_ix.append(I[q + 1]); rag_ix.append(I[q + 2])
	var out := ArrayMesh.new()
	var rag: StandardMaterial3D = (src_mat as StandardMaterial3D).duplicate() if src_mat is StandardMaterial3D else StandardMaterial3D.new()
	rag.albedo_color = Color(0.9, 0.84, 0.74)
	rag.metallic = 0.0
	rag.roughness = 1.0
	rag.metallic_texture = null
	rag.roughness_texture = null
	rag.cull_mode = BaseMaterial3D.CULL_DISABLED
	var VC := PackedVector3Array(V)
	for i in VC.size():
		VC[i].x -= CX
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = VC
	o[Mesh.ARRAY_NORMAL] = N
	o[Mesh.ARRAY_TEX_UV] = UV
	o[Mesh.ARRAY_INDEX] = rag_ix
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	out.surface_set_material(0, rag)
	out.surface_set_name(0, "pano")
	print("pano triângulos ", rag_ix.size() / 3)
	# combustível: por dentro do vidro até FILL_Y, com a superfície plana
	var FP := []
	for p in PROF:
		if p[0] < FILL_Y:
			FP.append(p)
	var rf := rad(FILL_Y)
	FP.append([FILL_Y, rf.x, rf.y])
	var sf := lathe(FP, 0.025, false)
	cap(sf, FILL_Y, rf.x - 0.025, rf.y - 0.025, true)
	cap(sf, -0.925, 0.27, 0.27, false)
	sf.generate_normals()
	var fuel := StandardMaterial3D.new()
	fuel.albedo_color = Color(0.82, 0.44, 0.07)
	fuel.cull_mode = BaseMaterial3D.CULL_DISABLED
	fuel.roughness = 0.08
	fuel.metallic_specular = 1.0
	fuel.clearcoat_enabled = true
	fuel.clearcoat = 1.0
	fuel.clearcoat_roughness = 0.05
	fuel.rim_enabled = true
	fuel.rim = 0.4
	fuel.emission_enabled = true
	fuel.emission = Color(0.4, 0.15, 0.0)
	fuel.emission_energy_multiplier = 0.15
	sf.set_material(fuel)
	sf.commit(out)
	out.surface_set_name(out.get_surface_count() - 1, "combustivel")
	# vidro verde por fora (transparente, por último)
	var sg := lathe(PROF, 0.0, false)
	cap(sg, -0.95, 0.27, 0.27, false)
	sg.generate_normals()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.1, 0.3, 0.14, 0.5)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.25
	glass.metallic_specular = 1.0
	glass.roughness = 0.04
	glass.rim_enabled = true
	glass.rim = 0.7
	glass.rim_tint = 0.2
	glass.clearcoat_enabled = true
	glass.clearcoat = 1.0
	glass.clearcoat_roughness = 0.05
	sg.set_material(glass)
	sg.commit(out)
	out.surface_set_name(out.get_surface_count() - 1, "vidro")
	print("salvo ", ResourceSaver.save(out, OUT, ResourceSaver.FLAG_COMPRESS))
	n.free()
	quit()
