## Ferramenta (roda no computador, não vai no jogo): depois de tirar a tampa das guaritas (fix_guaritas.gd),
## tira também da colisão antiga ("predios_col") as faces dessa tampa e as bordas finas dela, que ficam
## na altura da cabeça em cima da entrada e não deixam o jogador entrar na cabine pela escada.
## As guaritas são achadas pelas escadas delas em res://map/ramps.json (lance de 7,4 m subindo 5,95 m).
## uso: godot --headless --path . -s res://tools/fix_guaritas_col.gd
extends SceneTree

func _init() -> void:
	var cabins := []
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://map/ramps.json")):
		var run: float = absf(float(r[6]) - float(r[5]))
		var rise: float = absf(float(r[8]) - float(r[7]))
		if absf(run - 7.4) > 0.05 or absf(rise - 5.95) > 0.05:
			continue
		var top_a: float = r[5] if r[7] > r[8] else r[6]
		var bot_a: float = r[6] if r[7] > r[8] else r[5]
		var dir := signf(top_a - bot_a)
		var c_al := top_a + dir * 2.1
		var c_ac: float = (r[2] + r[3]) * 0.5 if int(r[4]) == 0 else (r[0] + r[1]) * 0.5
		var floor_y := maxf(r[7], r[8])
		var c := Vector3(c_al, floor_y, c_ac) if int(r[4]) == 0 else Vector3(c_ac, floor_y, c_al)
		cabins.append(c)
	print("guaritas: ", cabins.size())
	for k in JSON.parse_string(FileAccess.get_file_as_string("res://map/tiles.json")):
		var path := "res://map/tiles/t_%s.scn" % k
		var s: Node3D = load(path).instantiate()
		var pc := s.get_node_or_null("predios_col")
		var removed := 0
		if pc:
			var PT := _rel(s, pc)
			for c in pc.get_children():
				if not (c is CollisionShape3D and c.shape is ConcavePolygonShape3D):
					continue
				var CT: Transform3D = PT * (c as Node3D).transform
				var F: PackedVector3Array = (c.shape as ConcavePolygonShape3D).get_faces()
				var out := PackedVector3Array()
				for i in range(0, F.size(), 3):
					var A: Vector3 = CT * F[i]
					var B: Vector3 = CT * F[i + 1]
					var C: Vector3 = CT * F[i + 2]
					var mn := A.min(B).min(C)
					var mx := A.max(B).max(C)
					var drop := false
					for cb in cabins:
						# tampa: na altura de 1,0 a 1,25 m acima do piso da cabine, dentro do quadrado dela, fina
						if mn.y > cb.y + 0.95 and mx.y < cb.y + 1.25 and mx.y - mn.y < 0.1 \
								and absf((mn.x + mx.x) * 0.5 - cb.x) < 2.4 and absf((mn.z + mx.z) * 0.5 - cb.z) < 2.4:
							drop = true
							break
					if drop:
						removed += 1
					else:
						out.append(F[i]); out.append(F[i + 1]); out.append(F[i + 2])
				if removed > 0:
					var ns := ConcavePolygonShape3D.new()
					ns.backface_collision = (c.shape as ConcavePolygonShape3D).backface_collision
					ns.set_faces(out)
					c.shape = ns
		if removed > 0:
			var ps := PackedScene.new()
			ps.pack(s)
			print(k, " faces tiradas ", removed, " salvo ", ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS))
		s.free()
	quit()

func _rel(r: Node, n: Node) -> Transform3D:
	var T := Transform3D()
	var c: Node = n
	while c != r:
		T = (c as Node3D).transform * T
		c = c.get_parent()
	return T
