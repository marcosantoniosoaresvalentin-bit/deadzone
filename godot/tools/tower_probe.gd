## teste (só no computador): mede a Torre Zênite (poços das cordas, grade no topo, heliponto)
extends Node
func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	var ss := get_viewport().get_world_3d().direct_space_state
	var pts := {"rope_s_top": Vector3(-1534.6, 120, 410), "rope_n_top": Vector3(-1534.6, 120, 430), "heli": Vector3(-1530.6, 120, 420),
		"hut_out_s": Vector3(-1534.6, 120, 413.5), "center": Vector3(-1534.6, 120, 420), "rope_s_in_lobby_down": Vector3(-1534.6, 9, 410.5),
		"lobby_front": Vector3(-1534.6, 9, 413), "east_edge": Vector3(-1522.5, 120, 420)}
	for k in pts:
		var a: Vector3 = pts[k]
		var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - Vector3(0, 200, 0)))
		print("TP %s -> %s" % [k, h.position if not h.is_empty() else "nada"])
	# poço: de cima do saguão subindo
	for z in [410.0, 430.0]:
		var a2 := Vector3(-1534.6, 8, z)
		var h2 := ss.intersect_ray(PhysicsRayQueryParameters3D.create(a2, a2 + Vector3(0, 100, 0)))
		print("TP subir z=%s -> %s" % [z, h2.position if not h2.is_empty() else "nada"])
		for dz in [1.5, 3.0]:
			var a3 := Vector3(-1534.6, 7, z)
			var s := 1.0 if z < 420 else -1.0
			var h3 := ss.intersect_ray(PhysicsRayQueryParameters3D.create(a3, a3 + Vector3(0, 0, s * dz)))
			print("TP frente do poço z=%s dz=%s -> %s" % [z, dz, h3.position if not h3.is_empty() else "livre"])
	get_tree().quit()
