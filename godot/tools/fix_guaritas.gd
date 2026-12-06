## Ferramenta (roda no computador, não vai no jogo): guaritas com uma tampa escura (m_20) inteira em cima
## da mureta (m_44) da cabine. Vista de cima ela parece o piso; por dentro vira um teto na altura da cintura.
## Tira essa tampa (fica a mureta com a borda) em todos os blocos.
## uso: godot --headless --path . -s res://tools/fix_guaritas.gd
extends SceneTree

func _init() -> void:
	var total := 0
	for k in JSON.parse_string(FileAccess.get_file_as_string("res://map/tiles.json")):
		var path := "res://map/tiles/t_%s.scn" % k
		var s: Node3D = load(path).instantiate()
		# topos das muretas (m_44, faces em pé)
		var tops := []
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.name == "terreno":
				continue
			var T := _rel(s, mi)
			for si in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(si)
				if mat == null or mat.resource_path.get_file().get_basename() != "m_44":
					continue
				var a: Array = mi.mesh.surface_get_arrays(si)
				var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var I = a[Mesh.ARRAY_INDEX]
				for q in range(0, I.size(), 3):
					var A: Vector3 = T * V[I[q]]
					var B: Vector3 = T * V[I[q + 1]]
					var C: Vector3 = T * V[I[q + 2]]
					var n := (B - A).cross(C - A)
					if n.length() < 1e-6 or absf(n.normalized().y) > 0.2:
						continue
					var c := (A + B + C) / 3.0
					tops.append(Vector3(c.x, maxf(A.y, maxf(B.y, C.y)), c.z))
		if tops.is_empty():
			s.free()
			continue
		var n_tile := 0
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.name == "terreno":
				continue
			var T := _rel(s, mi)
			var nm := ArrayMesh.new()
			var changed := false
			for si in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(si)
				var a: Array = mi.mesh.surface_get_arrays(si)
				var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var I = a[Mesh.ARRAY_INDEX]
				var NI := PackedInt32Array()
				var is20: bool = mat != null and mat.resource_path.get_file().get_basename() == "m_20"
				for q in range(0, I.size(), 3):
					var A: Vector3 = T * V[I[q]]
					var B: Vector3 = T * V[I[q + 1]]
					var C: Vector3 = T * V[I[q + 2]]
					var drop := false
					if is20:
						var n := (B - A).cross(C - A)
						if n.length() > 1e-6 and absf(n.normalized().y) > 0.95:
							var mn := A.min(B).min(C)
							var mx := A.max(B).max(C)
							var sx := mx.x - mn.x
							var sz := mx.z - mn.z
							if sx > 3.0 and sx < 6.5 and sz > 3.0 and sz < 6.5:
								# tem mureta embaixo, com o topo colado na tampa?
								for t in tops:
									if t.x > mn.x and t.x < mx.x and t.z > mn.z and t.z < mx.z and t.y > mn.y - 0.12 and t.y < mn.y + 0.03:
										drop = true
										break
					if drop:
						changed = true
						n_tile += 1
					else:
						NI.append(I[q]); NI.append(I[q + 1]); NI.append(I[q + 2])
				if NI.is_empty():
					continue
				var o := []
				o.resize(Mesh.ARRAY_MAX)
				for kk in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
					o[kk] = a[kk]
				o[Mesh.ARRAY_INDEX] = NI
				nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
				nm.surface_set_material(nm.get_surface_count() - 1, mat)
				nm.surface_set_name(nm.get_surface_count() - 1, mi.mesh.surface_get_name(si))
			if changed:
				mi.mesh = nm
		if n_tile > 0:
			total += n_tile
			var ps := PackedScene.new()
			ps.pack(s)
			print(k, " tampas tiradas (triângulos): ", n_tile, " salvo ", ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS))
		s.free()
	print("TOTAL ", total)
	quit()

func _rel(r: Node, n: Node) -> Transform3D:
	var T := Transform3D()
	var c: Node = n
	while c != r:
		T = (c as Node3D).transform * T
		c = c.get_parent()
	return T
