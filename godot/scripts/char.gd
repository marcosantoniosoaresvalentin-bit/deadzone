## Fábrica do personagem (human.glb) já no tamanho certo (1,8 m) e com animações.
class_name DZChar
extends RefCounted

static var S := 1.0
static var _scene: PackedScene = null
static var _scale_ok := false

static func make() -> Node3D:
	if _scene == null:
		_scene = load("res://assets/human.glb")
	var root := Node3D.new()
	var m: Node3D = _scene.instantiate()
	root.add_child(m)
	if not _scale_ok:
		_scale_ok = true
		var box := AABB()
		var first := true
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			if mesh == null:
				continue
			var tr := Transform3D()
			var n: Node = mi
			while n != null and n != m:
				if n is Node3D:
					tr = (n as Node3D).transform * tr
				n = n.get_parent()
			var bb: AABB = tr * mesh.get_aabb()
			if first:
				box = bb
				first = false
			else:
				box = box.merge(bb)
		var tall := box.size.y
		print("DZChar aabb ", box)
		S = 1.8 / tall if tall > 0.01 else 1.0
	root.scale = Vector3.ONE * S
	if not OS.get_cmdline_user_args().has("--noanim"):
		DZAnim.attach(root)
		root.add_child(load("res://scripts/emote_prop.gd").new())     # objeto dos emotes (ficha etc.)
	return root

