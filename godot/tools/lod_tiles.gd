## Versões simplificadas de longe (LOD) para os blocos do mapa (roda no computador, não vai no jogo):
## em cada res://map/tiles/t_*.scn, as malhas grandes (terreno, prédios, interiores, objetos) ganham
## níveis de detalhe automáticos; o Godot troca sozinho pela versão leve conforme o tamanho na tela.
## Os prédios por fora também são divididos em duas malhas: paredes/telhados (vistos de longe) e os
## detalhes finos (molduras das janelas, beiradas, grades, peças por dentro), que só aparecem até
## DET_RANGE metros — de longe eles somem na tela mas custavam mais da metade dos triângulos do mapa.
## Rodar de novo depois de tools/build_map.gd (que grava os blocos sem LOD e sem a divisão).
## uso: godot --headless --path . -s res://tools/lod_tiles.gd [-- só=x_z,x_z]
extends SceneTree

const MIN_TRIS := 600
const DET_MATS := ["m_2.tres", "m_5.tres", "m_8.tres", "m_9.tres"]
const DET_RANGE := 200.0
const KEEP_FLAGS := (1 << 29) | (0xFFF << 13)     # atributos comprimidos + formatos dos canais extras

func _init() -> void:
	var only := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("só="):
			for k in a.substr(3).split(","):
				only["t_" + k] = true
	var before := 0
	var meshes := 0
	for f in DirAccess.get_files_at("res://map/tiles"):
		if not f.ends_with(".scn") or (not only.is_empty() and not only.has(f.get_basename())):
			continue
		var p := "res://map/tiles/" + f
		var root: Node = load(p).instantiate()
		for g in root.find_children("predios*", "MeshInstance3D", true, false):
			_split(g as MeshInstance3D, root)
		var done := {}
		for g in root.find_children("*", "GeometryInstance3D", true, false):
			var mi: MeshInstance3D = g as MeshInstance3D
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh if g is MultiMeshInstance3D else null
			var am: ArrayMesh = (mi.mesh if mi else (mm.mesh if mm else null)) as ArrayMesh
			if am == null or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			if done.has(am):
				_assign(g, done[am])
				continue
			var tris := _tris(am)
			if tris < MIN_TRIS:
				continue
			var im := ImporterMesh.new()
			for s in am.get_surface_count():
				im.add_surface(am.surface_get_primitive_type(s), am.surface_get_arrays(s), [], {}, am.surface_get_material(s),
					am.surface_get_name(s), am.surface_get_format(s) & KEEP_FLAGS)
			im.generate_lods(25.0, 60.0, [])
			var nm := im.get_mesh()
			done[am] = nm
			_assign(g, nm)
			before += tris
			meshes += 1
		var ps := PackedScene.new()
		ps.pack(root)
		ResourceSaver.save(ps, p, ResourceSaver.FLAG_COMPRESS)
		root.free()
		print("bloco ", f, " ok")
	print("LOD em ", meshes, " malhas (", before, " triângulos no detalhe máximo)")
	quit()

## prédios: tira as superfícies de detalhe para um irmão "predios_det" com alcance curto
func _split(mi: MeshInstance3D, root: Node) -> void:
	var am: ArrayMesh = mi.mesh
	var keep := ArrayMesh.new()
	var det := ArrayMesh.new()
	for s in am.get_surface_count():
		var mat := am.surface_get_material(s)
		var to: ArrayMesh = det if mat and DET_MATS.has(mat.resource_path.get_file()) else keep
		to.add_surface_from_arrays(am.surface_get_primitive_type(s), am.surface_get_arrays(s), [], {}, am.surface_get_format(s) & KEEP_FLAGS)
		to.surface_set_material(to.get_surface_count() - 1, mat)
	if det.get_surface_count() == 0:
		return
	mi.mesh = keep
	var d := MeshInstance3D.new()
	d.name = "predios_det"
	d.mesh = det
	d.transform = mi.transform
	d.cast_shadow = mi.cast_shadow
	d.visibility_range_end = DET_RANGE
	d.visibility_range_end_margin = 20.0
	mi.get_parent().add_child(d)
	d.owner = root

func _assign(g: GeometryInstance3D, m: ArrayMesh) -> void:
	if g is MeshInstance3D:
		(g as MeshInstance3D).mesh = m
	else:
		(g as MultiMeshInstance3D).multimesh.mesh = m

static func _tris(m: ArrayMesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		n += ((idx as PackedInt32Array).size() if idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty() else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n
