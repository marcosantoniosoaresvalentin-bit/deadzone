## Veículos reais do jogo no lobby (buggy e helicóptero de ataque), no tamanho certo.
class_name DZLobbyScene
extends RefCounted

static func vehicle(path: String, length: float) -> Node3D:
	var root := Node3D.new()
	var ps: PackedScene = load(path)
	if ps == null:
		return root
	var m: Node3D = ps.instantiate()
	root.add_child(m)
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		var tr := Transform3D()
		var n: Node = mi
		while n != null and n != root:
			if n is Node3D:
				tr = (n as Node3D).transform * tr
			n = n.get_parent()
		var bb: AABB = tr * mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var L := maxf(box.size.x, box.size.z)
	var s := length / L if L > 0.001 else 1.0
	m.scale = Vector3.ONE * s
	m.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * s
	# veículos de enfeite não fazem sombra (a sombra desenhava os dois modelos inteiros de novo)
	for g in m.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

