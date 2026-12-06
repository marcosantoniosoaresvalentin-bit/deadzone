## Ferramenta (roda no computador, não vai no jogo): Base Militar
##  - tira o helicóptero destruído antigo (malha e colisão) do heliponto;
##  - abre os portões na cerca onde as duas estradas chegam (recorta a cerca e a colisão do muro).
## uso: godot --headless --path . -s res://tools/fix_base.gd
extends SceneTree

const TILE := "res://map/tiles/t_-1_-4.scn"
const PAD := Vector3(-108.0, 22.6, -991.0)
const HELI_R := 11.5
const HELI_MATS := ["m_45", "m_46"]
## portões: [eixo do muro (0 = muro ao longo de x, 1 = ao longo de z), posição do muro, início, fim]
const GATES := [[0, -972.0, -192.3, -183.0], [1, -83.0, -994.5, -984.0]]
const WALL_HALF := 0.7
const FLOOR_TOP := 22.45

func _init() -> void:
	var s: Node3D = load(TILE).instantiate()
	var removed := 0
	var cut := 0
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "terreno" or mi.mesh == null:
			continue
		var T := _rel(s, mi)
		var r := _fix_mesh(mi.mesh, T)
		if r[0] != null:
			mi.mesh = r[0]
			removed += r[1]
			cut += r[2]
	print("malha: tirados ", removed, " recortados ", cut)
	# colisão em caixas
	var body: Node = s.get_node("colisao")
	var BT := _rel(s, body)
	for c in body.get_children():
		if not (c is CollisionShape3D and c.shape is BoxShape3D):
			continue
		var cs := c as CollisionShape3D
		var p: Vector3 = BT * cs.position
		var e: Vector3 = (cs.shape as BoxShape3D).size
		# helicóptero
		if Vector2(p.x - PAD.x, p.z - PAD.z).length() < 2.0 and e.x < 9.0 and e.z < 9.0:
			print("tira caixa do helicóptero ", p, " ", e)
			body.remove_child(cs)
			cs.free()
			continue
		for g in GATES:
			var ax: int = g[0]
			var wall: float = g[1]
			var a0: float = g[2]
			var a1: float = g[3]
			var along: float = p.x if ax == 0 else p.z
			var across: float = p.z if ax == 0 else p.x
			var half_al: float = (e.x if ax == 0 else e.z) * 0.5
			var half_ac: float = (e.z if ax == 0 else e.x) * 0.5
			if absf(across - wall) > WALL_HALF + half_ac or along + half_al < a0 or along - half_al > a1:
				continue
			if p.y + e.y * 0.5 < FLOOR_TOP + 0.3:
				continue
			print("corta caixa ", p, " ", e)
			var lo := along - half_al
			var hi := along + half_al
			for seg in [[lo, a0], [a1, hi]]:
				if seg[1] - seg[0] < 0.05:
					continue
				var n := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				var ne := e
				var mid: float = (seg[0] + seg[1]) * 0.5
				var np := p
				if ax == 0:
					ne.x = seg[1] - seg[0]
					np.x = mid
				else:
					ne.z = seg[1] - seg[0]
					np.z = mid
				bs.size = ne
				n.shape = bs
				n.position = BT.affine_inverse() * np
				body.add_child(n)
				n.owner = s
			body.remove_child(cs)
			cs.free()
			break
	# colisão em triângulos (onde faltava): tira os do helicóptero e dos portões
	var pc := s.get_node_or_null("predios_col")
	if pc:
		var PT := _rel(s, pc)
		for c in pc.get_children():
			if c is CollisionShape3D and c.shape is ConcavePolygonShape3D:
				var sh := c.shape as ConcavePolygonShape3D
				var F := sh.get_faces()
				var out := PackedVector3Array()
				var CT: Transform3D = PT * (c as Node3D).transform
				var nrm := 0
				for i in range(0, F.size(), 3):
					var A: Vector3 = CT * F[i]
					var B: Vector3 = CT * F[i + 1]
					var C: Vector3 = CT * F[i + 2]
					var ce := (A + B + C) / 3.0
					if (_in_heli(ce) and Vector2(ce.x - PAD.x, ce.z - PAD.z).length() < 6.0) or _gate_of(A, B, C) >= 0:
						nrm += 1
						continue
					out.append(F[i]); out.append(F[i + 1]); out.append(F[i + 2])
				print("predios_col: tirados ", nrm)
				var ns := ConcavePolygonShape3D.new()
				ns.backface_collision = sh.backface_collision
				ns.set_faces(out)
				(c as CollisionShape3D).shape = ns
	var ps := PackedScene.new()
	ps.pack(s)
	print("salvo ", ResourceSaver.save(ps, TILE, ResourceSaver.FLAG_COMPRESS))
	s.free()
	quit()

func _rel(root: Node, n: Node) -> Transform3D:
	var T := Transform3D()
	var c: Node = n
	while c != root:
		T = (c as Node3D).transform * T
		c = c.get_parent()
	return T

func _in_heli(p: Vector3) -> bool:
	return Vector2(p.x - PAD.x, p.z - PAD.z).length() < HELI_R and p.y > PAD.y

## em qual portão o triângulo encosta (-1 = nenhum)
func _gate_of(A: Vector3, B: Vector3, C: Vector3) -> int:
	var mn := A.min(B).min(C)
	var mx := A.max(B).max(C)
	if mx.y < FLOOR_TOP:
		return -1
	for gi in GATES.size():
		var g: Array = GATES[gi]
		if g[0] == 0:
			if mx.z >= g[1] - WALL_HALF and mn.z <= g[1] + WALL_HALF and mx.x > g[2] and mn.x < g[3]:
				return gi
		else:
			if mx.x >= g[1] - WALL_HALF and mn.x <= g[1] + WALL_HALF and mx.z > g[2] and mn.z < g[3]:
				return gi
	return -1

## devolve [malha nova ou null, triângulos tirados, triângulos recortados]
func _fix_mesh(mesh: Mesh, T: Transform3D) -> Array:
	var nm := ArrayMesh.new()
	var changed := false
	var removed := 0
	var cut := 0
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var mat: Material = mesh.surface_get_material(si)
		var mname := mat.resource_path.get_file().get_basename() if mat else ""
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
		var keys := []
		for k in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if arr[k] != null and (arr[k].size() == V.size() or (k == Mesh.ARRAY_TANGENT and arr[k].size() == V.size() * 4)):
				keys.append(k)
		var NI := PackedInt32Array()
		var sc := false
		for q in range(0, I.size(), 3):
			var A: Vector3 = T * V[I[q]]
			var B: Vector3 = T * V[I[q + 1]]
			var C: Vector3 = T * V[I[q + 2]]
			if mname in HELI_MATS and _in_heli((A + B + C) / 3.0):
				removed += 1
				sc = true
				continue
			var gi := _gate_of(A, B, C)
			if gi < 0:
				NI.append(I[q]); NI.append(I[q + 1]); NI.append(I[q + 2])
				continue
			# recorta: fica só o que está antes do início e depois do fim do portão
			sc = true
			cut += 1
			var g: Array = GATES[gi]
			var axis := 0 if g[0] == 0 else 2
			var poly := [I[q], I[q + 1], I[q + 2]]
			for side in [[g[2], -1.0], [g[3], 1.0]]:
				var piece := _clip(arr, keys, poly, T, axis, side[0], side[1])
				for k in range(1, piece.size() - 1):
					NI.append(piece[0]); NI.append(piece[k]); NI.append(piece[k + 1])
		if sc:
			changed = true
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
		for k in keys:
			out[k] = arr[k]
		out[Mesh.ARRAY_INDEX] = NI
		if NI.size() == 0:
			continue
		nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		nm.surface_set_material(nm.get_surface_count() - 1, mat)
		nm.surface_set_name(nm.get_surface_count() - 1, mesh.surface_get_name(si))
	return [nm if changed else null, removed, cut]

## recorta um polígono (índices em arr) no plano axis = val, guardando o lado sign*(p - val) >= 0.
## os vértices novos são acrescentados em arr (com todos os atributos interpolados)
func _clip(arr: Array, keys: Array, poly: Array, T: Transform3D, axis: int, val: float, sign: float) -> Array:
	var out := []
	var n := poly.size()
	for i in n:
		var a: int = poly[i]
		var b: int = poly[(i + 1) % n]
		var da: float = sign * ((T * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)[a])[axis] - val)
		var db: float = sign * ((T * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)[b])[axis] - val)
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(_lerp_vert(arr, keys, a, b, da / (da - db)))
	return out

func _lerp_vert(arr: Array, keys: Array, a: int, b: int, t: float) -> int:
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	V.append(V[a].lerp(V[b], t))
	arr[Mesh.ARRAY_VERTEX] = V
	for k in keys:
		var X = arr[k]
		if k == Mesh.ARRAY_TANGENT:
			for j in 4:
				X.append(lerpf(X[a * 4 + j], X[b * 4 + j], t))
		elif k == Mesh.ARRAY_NORMAL:
			X.append(X[a].lerp(X[b], t).normalized())
		else:
			X.append(X[a].lerp(X[b], t))
		arr[k] = X
	return V.size() - 1
