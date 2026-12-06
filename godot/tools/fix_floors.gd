## Ferramenta (roda no computador, não vai no jogo): procura no mapa inteiro as superfícies onde se pisa
## (pisos, lajes das guaritas, degraus, telhados) que aparecem no desenho mas não têm colisão (o jogador
## atravessa) e acrescenta a colisão delas nos blocos (nó "pisos_col").
## Teste: para cada triângulo virado para cima, raios de cima para baixo em pontos espalhados nele; se o
## raio não bate em nada perto da altura do desenho, o triângulo vira colisão.
## uso: xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/fix_floors.gd [-- só_relatório]
extends SceneTree

const TOL := 0.3            # o raio tem que bater a até 30 cm do desenho
const MIN_UP := 0.45        # inclinação máxima considerada (telhados inclinados entram)
const MIN_AREA := 0.02
const MIN_WIDTH := 0.3      # triângulo mais fino que isso não entra
const LOW := 1.8           # menos que isso acima de outra coisa = móvel/degrau/mureta (fica sem)

var step := 0
var map: Node3D
var report_only := false

func _init() -> void:
	report_only = "só_relatório" in OS.get_cmdline_user_args()
	map = load("res://scripts/map.gd").new()
	root.add_child(map)
	map.build()

func _process(_d: float) -> bool:
	step += 1
	if step == 2:
		# a colisão acrescentada antes não conta: a análise começa do zero
		for n in map.find_children("pisos_col", "StaticBody3D", true, false):
			n.get_parent().remove_child(n)
			n.free()
	if step < 4:
		return false
	var space := map.get_world_3d().direct_space_state
	var tiles: Array = JSON.parse_string(FileAccess.get_file_as_string("res://map/tiles.json"))
	var total := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in tiles:
		var path := "res://map/tiles/t_%s.scn" % k
		var s: Node3D = load(path).instantiate()
		var faces := PackedVector3Array()
		var low_n := 0
		for nm in ["predios", "interior"]:
			var mi := s.get_node_or_null(nm) as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var T := _rel(s, mi)
			for si in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(si)
				var mname := mat.resource_path.get_file().get_basename() if mat else ""
				if mname in ["m_13", "m_52"]:       # vidro
					continue
				var a: Array = mi.mesh.surface_get_arrays(si)
				var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var I = a[Mesh.ARRAY_INDEX]
				var n: int = I.size() if I != null else V.size()
				for q in range(0, n, 3):
					var A: Vector3 = T * V[I[q] if I != null else q]
					var B: Vector3 = T * V[I[q + 1] if I != null else q + 1]
					var C: Vector3 = T * V[I[q + 2] if I != null else q + 2]
					var cr := (B - A).cross(C - A)
					var area := cr.length() * 0.5
					if area < MIN_AREA:
						continue
					var nrm := cr.normalized()
					# o lado de cima pode ser qualquer um dos dois (malhas com faces dos dois lados)
					if absf(nrm.y) < MIN_UP:
						continue
					# faixa estreita (borda, viga, rodapé) não é lugar de pisar e só barra a cabeça
					var longest := maxf((B - A).length(), maxf((C - B).length(), (A - C).length()))
					if 2.0 * area / longest < MIN_WIDTH:
						continue
					var ns := clampi(int(area / 1.5), 3, 24)
					var miss := 0
					var high := 0
					for j in ns:
						var u := rng.randf()
						var v := rng.randf()
						if u + v > 1.0:
							u = 1.0 - u
							v = 1.0 - v
						if j == 0:
							u = 1.0 / 3.0
							v = 1.0 / 3.0
						var p := A + (B - A) * u + (C - A) * v
						var q2 := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p - Vector3(0, TOL, 0))
						var h := space.intersect_ray(q2)
						if h.is_empty() or absf((h.position as Vector3).y - p.y) > TOL:
							miss += 1
							# o que tem embaixo: perto (móvel, degrau, mureta) não entra; longe ou nada = piso/laje/telhado
							var q3 := PhysicsRayQueryParameters3D.create(p - Vector3(0, TOL, 0), p - Vector3(0, 40.0, 0))
							var h3 := space.intersect_ray(q3)
							if h3.is_empty() or p.y - (h3.position as Vector3).y > LOW:
								high += 1
					if float(miss) / float(ns) > 0.34:
						if high * 2 >= miss:
							faces.append(A); faces.append(B); faces.append(C)
						else:
							low_n += 1
		var nf := faces.size() / 3
		if nf > 0:
			total += nf
			print(k, " sem colisão: ", nf, " triângulos (baixos ignorados: ", low_n, ")")
			if not report_only:
				var old := s.get_node_or_null("pisos_col")
				if old:
					s.remove_child(old)
					old.free()
				var body := StaticBody3D.new()
				body.name = "pisos_col"
				s.add_child(body)
				body.owner = s
				var sh := ConcavePolygonShape3D.new()
				sh.backface_collision = true
				sh.set_faces(faces)
				var cs := CollisionShape3D.new()
				cs.shape = sh
				body.add_child(cs)
				cs.owner = s
				var ps := PackedScene.new()
				ps.pack(s)
				print("  salvo ", ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS))
		s.free()
	print("TOTAL ", total)
	return true

func _rel(r: Node, n: Node) -> Transform3D:
	var T := Transform3D()
	var c: Node = n
	while c != r:
		T = (c as Node3D).transform * T
		c = c.get_parent()
	return T
