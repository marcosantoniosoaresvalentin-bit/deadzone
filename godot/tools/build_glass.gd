## Gera res://map/glass.res: cada vidraça das janelas do mapa (malhas de vidro dos blocos) separada,
## para o jogo quebrar uma por uma (scripts/glass.gd). Roda no computador, com vídeo (as malhas precisam
## do renderizador para devolver os vértices):
##   xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/build_glass.gd
extends SceneTree

func _init() -> void:
	var mats := [load("res://map/mats/m_13.tres"), load("res://map/mats/m_52.tres")]
	var V := PackedVector3Array()
	var O := PackedInt32Array()
	var M := PackedByteArray()
	for k in JSON.parse_string(FileAccess.get_file_as_string("res://map/tiles.json")):
		var tile: Node3D = load("res://map/tiles/t_%s.scn" % k).instantiate()
		for c in tile.get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var xf := tile.transform * mi.transform
			for s in mi.mesh.get_surface_count():
				var mid := mats.find(mi.mesh.surface_get_material(s))
				if mid < 0:
					continue
				var a := mi.mesh.surface_get_arrays(s)
				var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ii: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				if ii.is_empty():
					ii.resize(vv.size())
					for i in vv.size():
						ii[i] = i
				for comp in _panes(vv, ii):
					O.append(V.size())
					M.append(mid)
					for t in comp:
						for j in 3:
							V.append(xf * vv[ii[t * 3 + j]])
		tile.free()
	O.append(V.size())
	var r := Resource.new()
	r.set_meta("v", V)
	r.set_meta("o", O)
	r.set_meta("m", M)
	ResourceSaver.save(r, "res://map/glass.res", ResourceSaver.FLAG_COMPRESS)
	print("vidracas: ", M.size(), " triangulos: ", V.size() / 3)
	quit()

## triângulos ligados por vértice (mesmo índice ou mesma posição) = uma vidraça
func _panes(vv: PackedVector3Array, ii: PackedInt32Array) -> Array:
	var par := PackedInt32Array()
	par.resize(vv.size())
	for i in vv.size():
		par[i] = i
	var bypos := {}
	for i in vv.size():
		var key := Vector3i((vv[i] * 1000.0).round())
		if bypos.has(key):
			_union(par, i, bypos[key])
		else:
			bypos[key] = i
	var nt := ii.size() / 3
	for t in nt:
		_union(par, ii[t * 3], ii[t * 3 + 1])
		_union(par, ii[t * 3], ii[t * 3 + 2])
	var groups := {}
	for t in nt:
		var r := _find(par, ii[t * 3])
		if not groups.has(r):
			groups[r] = []
		(groups[r] as Array).append(t)
	return groups.values()

func _find(par: PackedInt32Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x

func _union(par: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(par, a)
	var rb := _find(par, b)
	if ra != rb:
		par[rb] = ra
