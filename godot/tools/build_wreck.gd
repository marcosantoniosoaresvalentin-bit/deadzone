## Ferramenta (roda no computador, não vai no jogo): destroços do avião (o mesmo modelo do salto) para a
## Base Militar. Corta o avião em pedaços (frente com a asa esquerda caída, cauda solta, ponta da asa
## direita arrancada), queima as cores e grava res://assets/vehicles/plane_wreck.scn já montado:
## origem no chão, no centro do acidente. Cada pedaço leva caixas de colisão.
## uso: godot --headless --path . -s res://tools/build_wreck.gd
extends SceneTree

const OUT := "res://assets/vehicles/plane_wreck.scn"
const BREAK_Z := 5.0       # fuselagem partida atrás da asa
const WING_X := 7.0        # asa direita arrancada aqui

var mats := {}

func _init() -> void:
	var src: Node3D = load("res://assets/vehicles/plane.glb").instantiate()
	# pedaços: nome -> planos de corte [eixo, valor, lado (+1 guarda >=, -1 guarda <=)]
	var pieces := {
		"frente": [[2, BREAK_Z, -1.0], [0, WING_X, -1.0]],
		"cauda": [[2, BREAK_Z, 1.0]],
		"asa": [[2, BREAK_Z, -1.0], [0, WING_X, 1.0]],
	}
	# como cada pedaço ficou depois do acidente (no espaço do avião: x direita, y cima, nariz para -z)
	var place := {
		# barriga no chão (trem quebrado), nariz um pouco para baixo, tombado para a esquerda (asa no chão)
		"frente": _at(Vector3.ZERO, Basis.from_euler(Vector3(deg_to_rad(-2.5), 0.0, deg_to_rad(9.0))), Vector3(0, -0.35, 0)),
		# cauda solta logo atrás, torta e tombada para o lado
		"cauda": _at(Vector3(0, 0.3, BREAK_Z), Basis(Vector3.UP, deg_to_rad(-22.0)) * Basis(Vector3.BACK, deg_to_rad(14.0)), Vector3(-1.5, 0.1, BREAK_Z + 2.5)),
		# ponta da asa direita arrancada, jogada no chão à frente e à esquerda
		"asa": _at(Vector3(WING_X, 3.5, 0), Basis(Vector3.UP, deg_to_rad(150.0)) * Basis(Vector3.BACK, deg_to_rad(-5.0)), Vector3(-6.0, 1.15, -11.0)),
	}
	var root := Node3D.new()
	root.name = "destrocos"
	for pn in pieces:
		var holder := Node3D.new()
		holder.name = pn
		root.add_child(holder)
		holder.owner = root
		holder.transform = place[pn]
		var body := StaticBody3D.new()
		body.name = "col"
		holder.add_child(body)
		body.owner = root
		for mi in src.find_children("*", "MeshInstance3D", true, false):
			var T := _rel(src, mi)
			var res := _cut(mi.mesh, T, pieces[pn])
			if res == null:
				continue
			var m := MeshInstance3D.new()
			m.name = String(mi.name)
			m.mesh = res
			holder.add_child(m)
			m.owner = root
			# caixas de colisão só nas partes grandes (fuselagem, asa, cauda, motores)
			var ab: AABB = res.get_aabb()
			if ab.size.length() > 2.5:
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = ab.size.max(Vector3.ONE * 0.2)
				cs.shape = bs
				cs.position = ab.get_center()
				body.add_child(cs)
				cs.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print("salvo ", ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS))
	root.free()
	src.free()
	quit()

## o ponto "pivot" do avião vai para "pos", girado por R
func _at(pivot: Vector3, R: Basis, pos: Vector3) -> Transform3D:
	return Transform3D(R, pos) * Transform3D(Basis(), -pivot)

func _rel(root: Node, n: Node) -> Transform3D:
	var T := Transform3D()
	var c: Node = n
	while c != root:
		T = (c as Node3D).transform * T
		c = c.get_parent()
	return T

## material queimado (cópia escurecida, sem brilho)
func _burnt(m: Material) -> Material:
	if m == null:
		return null
	if mats.has(m):
		return mats[m]
	var d: Material = m.duplicate()
	if d is BaseMaterial3D:
		var b := d as BaseMaterial3D
		var glass := b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or String(m.resource_name).to_lower().contains("glass")
		if glass:
			b.albedo_color = Color(0.08, 0.08, 0.08, 0.85)
		else:
			b.albedo_color = Color(b.albedo_color.r * 0.34, b.albedo_color.g * 0.31, b.albedo_color.b * 0.28, b.albedo_color.a)
		b.metallic = 0.0
		b.roughness = 1.0
	mats[m] = d
	return d

## a malha (já no espaço do avião) recortada pelos planos; null se não sobrar nada
func _cut(mesh: Mesh, T: Transform3D, planes: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		# leva tudo para o espaço do avião
		for i in V.size():
			V[i] = T * V[i]
		arr[Mesh.ARRAY_VERTEX] = V
		if arr[Mesh.ARRAY_NORMAL] != null:
			var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in N.size():
				N[i] = (T.basis * N[i]).normalized()
			arr[Mesh.ARRAY_NORMAL] = N
		var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
		var keys := []
		for k in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if arr[k] != null and arr[k].size() == V.size():
				keys.append(k)
		var NI := PackedInt32Array()
		for q in range(0, I.size(), 3):
			var poly := [I[q], I[q + 1], I[q + 2]]
			for pl in planes:
				if poly.size() < 3:
					break
				poly = _clip(arr, keys, poly, pl[0], pl[1], pl[2])
			for k in range(1, poly.size() - 1):
				NI.append(poly[0]); NI.append(poly[k]); NI.append(poly[k + 1])
		if NI.size() == 0:
			continue
		var o := []
		o.resize(Mesh.ARRAY_MAX)
		o[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
		for k in keys:
			o[k] = arr[k]
		o[Mesh.ARRAY_INDEX] = NI
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
		out.surface_set_material(out.get_surface_count() - 1, _burnt(mesh.surface_get_material(si)))
	return out if out.get_surface_count() > 0 else null

func _clip(arr: Array, keys: Array, poly: Array, axis: int, val: float, sign: float) -> Array:
	var res := []
	var n := poly.size()
	for i in n:
		var a: int = poly[i]
		var b: int = poly[(i + 1) % n]
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var da: float = sign * (V[a][axis] - val)
		var db: float = sign * (V[b][axis] - val)
		if da >= 0.0:
			res.append(a)
		if (da >= 0.0) != (db >= 0.0):
			res.append(_lerp_vert(arr, keys, a, b, da / (da - db)))
	return res

func _lerp_vert(arr: Array, keys: Array, a: int, b: int, t: float) -> int:
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	V.append(V[a].lerp(V[b], t))
	arr[Mesh.ARRAY_VERTEX] = V
	for k in keys:
		var X = arr[k]
		if k == Mesh.ARRAY_NORMAL:
			X.append(X[a].lerp(X[b], t).normalized())
		else:
			X.append(X[a].lerp(X[b], t))
		arr[k] = X
	return V.size() - 1
