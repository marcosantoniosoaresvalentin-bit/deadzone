## Muros que ficaram no ar (0.99.78 baixou 40 cm o terreno das cidades para a terra não atravessar os pisos):
## sobe o chão só em volta deles, até 2 cm abaixo da base do desenho do muro, para o muro assentar no chão e
## dar para pular de novo (mureta fica com no máximo 1,24 m acima do chão; o pulo sobe até 1,35 m).
## As alturas novas dos pontos da grade do terreno (4 m) estão em res://tools/muros_chao.json ({"gi_gj": altura},
## gi = (x - 3,4027) / 4, gj = z / 4), calculadas fora do jogo a partir dos muros do mapa: só sobe, nunca desce,
## e nada que estava à vista (piso, calçada, escada, estrada) fica coberto.
## Em cada bloco mexido: altura e normal da malha do terreno (refaz os níveis de detalhe como tools/lod_tiles.gd)
## e o mapa de alturas da colisão. Leva junto o loot (res://map/loot.res) e as árvores (res://map/arvores.json)
## que estavam no chão onde ele subiu.
## uso: godot --headless --path . -s res://tools/fix_muros.gd [-- só_conferir]
extends SceneTree

const X0 := 3.4027
const S := 4.0
const DATA := "res://tools/muros_chao.json"
const KEEP_FLAGS := (1 << 29) | (0xFFF << 13)

var G := {}     # Vector2i -> altura de hoje (grade inteira)
var NEW := {}   # Vector2i -> altura nova (só os pontos que sobem)

func _init() -> void:
	var check := OS.get_cmdline_user_args().has("só_conferir")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	for k in raw:
		var p: PackedStringArray = (k as String).split("_")
		NEW[Vector2i(int(p[0]), int(p[1]))] = float(raw[k])
	var keys: Array = JSON.parse_string(FileAccess.get_file_as_string("res://map/tiles.json"))
	# 1) grade de hoje (todos os blocos) e quais blocos têm ponto que muda
	var mexe := []
	var info := {}
	for k in keys:
		var s: Node = load("res://map/tiles/t_%s.scn" % k).instantiate()
		var g := _grade(s)
		if g.is_empty():
			s.free()
			continue
		var hs: HeightMapShape3D = g.hs
		var md := hs.map_data
		var achou := false
		for j in hs.map_depth:
			for i in hs.map_width:
				var p := Vector2i(g.gi0 + i, g.gj0 + j)
				G[p] = md[j * hs.map_width + i] * S
				if NEW.has(p):
					achou = true
		if achou:
			mexe.append(k)
		s.free()
	print("pontos da grade: ", G.size(), "  pontos que sobem: ", NEW.size(), "  blocos mexidos: ", mexe)
	for p in NEW:
		if not G.has(p):
			push_error("ponto fora do mapa: %s" % p)
			quit(1)
			return
		if NEW[p] < G[p] - 1e-4:
			push_error("ponto que desceria: %s %.3f -> %.3f" % [p, G[p], NEW[p]])
			quit(1)
			return
	# 2) blocos mexidos: malha + colisão
	var nv_total := 0
	var maxdev := 0.0
	for k in mexe:
		var path := "res://map/tiles/t_%s.scn" % k
		var s: Node = load(path).instantiate()
		var g := _grade(s)
		var t: MeshInstance3D = g.t
		var hs: HeightMapShape3D = g.hs
		var md := hs.map_data
		var npts := 0
		for j in hs.map_depth:
			for i in hs.map_width:
				var p := Vector2i(g.gi0 + i, g.gj0 + j)
				if NEW.has(p):
					md[j * hs.map_width + i] = NEW[p] / S
					npts += 1
		hs.map_data = md
		var am: ArrayMesh = t.mesh
		var a := am.surface_get_arrays(0)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var TG = a[Mesh.ARRAY_TANGENT]
		var nv := 0
		for vi in V.size():
			var wx := t.position.x + V[vi].x
			var wz := t.position.z + V[vi].z
			var p := Vector2i(roundi((wx - X0) / S), roundi(wz / S))
			if absf(wx - (X0 + p.x * S)) > 0.02 or absf(wz - p.y * S) > 0.02:
				continue
			# confere a fórmula da normal nos vértices que não mudam (mesma conta do tools/build_map.gd)
			var near := NEW.has(p) or NEW.has(p + Vector2i(1, 0)) or NEW.has(p - Vector2i(1, 0)) or NEW.has(p + Vector2i(0, 1)) or NEW.has(p - Vector2i(0, 1))
			if not near:
				if vi % 37 == 0 and G.has(p - Vector2i(1, 0)) and G.has(p + Vector2i(1, 0)) and G.has(p - Vector2i(0, 1)) and G.has(p + Vector2i(0, 1)):
					maxdev = maxf(maxdev, (_normal(p, G) - N[vi]).length())
				continue
			V[vi].y = _h(p, true)
			var n := _normal(p, null)
			N[vi] = n
			if TG != null:
				var tv := Vector3(-n.y, n.x, 0.0).normalized()
				TG[vi * 4] = tv.x
				TG[vi * 4 + 1] = tv.y
				TG[vi * 4 + 2] = tv.z
				TG[vi * 4 + 3] = 1.0
			nv += 1
		a[Mesh.ARRAY_VERTEX] = V
		a[Mesh.ARRAY_NORMAL] = N
		if TG != null:
			a[Mesh.ARRAY_TANGENT] = TG
		var im := ImporterMesh.new()
		im.add_surface(am.surface_get_primitive_type(0), a, [], {}, am.surface_get_material(0), am.surface_get_name(0),
			am.surface_get_format(0) & KEEP_FLAGS)
		im.generate_lods(25.0, 60.0, [])
		t.mesh = im.get_mesh()
		nv_total += nv
		print("bloco ", k, ": ", npts, " pontos da colisão, ", nv, " vértices da malha")
		if not check:
			var ps := PackedScene.new()
			ps.pack(s)
			var e := ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS)
			if e != OK:
				push_error("falhou ao salvar %s: %d" % [path, e])
		s.free()
	print("vértices mudados: ", nv_total, "  desvio máx. da normal nos que não mudam: %.4f" % maxdev)
	# 3) loot no chão que subiu
	var res: Resource = load("res://map/loot.res")
	var pts: PackedFloat32Array = res.get_meta("pts", PackedFloat32Array())
	var nl := 0
	for i in range(0, pts.size(), 3):
		var d := _sobe(pts[i], pts[i + 1], pts[i + 2], 0.3)
		if d > 0.0:
			pts[i + 1] += d
			nl += 1
	print("loot que subiu junto: ", nl, " de ", pts.size() / 3)
	if not check and nl > 0:
		res.set_meta("pts", pts)
		print("loot salvo ", ResourceSaver.save(res, "res://map/loot.res", ResourceSaver.FLAG_COMPRESS))
	# 4) árvores no chão que subiu (x, y, z, giro, escala)
	var arv: Array = JSON.parse_string(FileAccess.get_file_as_string("res://map/arvores.json"))
	var na := 0
	for i in range(0, arv.size(), 5):
		var d := _sobe(arv[i], arv[i + 1], arv[i + 2], 0.4)
		if d > 0.0:
			arv[i + 1] = snappedf(float(arv[i + 1]) + d, 0.01)
			na += 1
	print("árvores que subiram junto: ", na, " de ", arv.size() / 5)
	if not check and na > 0:
		var txt := PackedStringArray()
		for v in arv:
			txt.append(_num(float(v)))
		var f := FileAccess.open("res://map/arvores.json", FileAccess.WRITE)
		f.store_string("[" + ",".join(txt) + "]")
		f.close()
	# 5) portas perto do chão que subiu (só aviso)
	var dr: Resource = load("res://map/doors.res")
	var da: PackedFloat32Array = dr.get_meta("d", PackedFloat32Array())
	var dk: int = int(dr.get_meta("n", 6))
	for i in range(0, da.size(), dk):
		var x := da[i]
		var z := da[i + 1]
		var y := da[i + 2]
		var t1 := _terreno(x, z, true)
		if t1 > _terreno(x, z, false) + 0.005 and y < t1 + 0.02:
			print("  aviso: porta com a base (%.1f, %.2f, %.1f) abaixo do chão novo %.2f" % [x, y, z, t1])
	quit()

## quanto o chão subiu embaixo de (x, z), se a coisa estava no chão (até tol acima/abaixo dele)
func _sobe(x: float, y: float, z: float, tol: float) -> float:
	var t0 := _terreno(x, z, false)
	var t1 := _terreno(x, z, true)
	if t1 > t0 + 0.005 and absf(y - t0) < tol:
		return t1 - t0
	return 0.0

func _h(p: Vector2i, novo: bool) -> float:
	if novo and NEW.has(p):
		return NEW[p]
	return G.get(p, 0.0)

## normal como no tools/build_map.gd (vizinhos fora do mapa usam o próprio ponto)
func _normal(p: Vector2i, D) -> Vector3:
	var f := func(q: Vector2i) -> float:
		if D != null:
			return D.get(q, D[p])
		return _h(q, true) if G.has(q) else _h(p, true)
	return Vector3(f.call(p - Vector2i(1, 0)) - f.call(p + Vector2i(1, 0)), 2.0 * S,
		f.call(p - Vector2i(0, 1)) - f.call(p + Vector2i(0, 1))).normalized()

## altura do terreno em (x, z) com os mesmos triângulos da malha (diagonal do (i+1, j) ao (i, j+1))
func _terreno(x: float, z: float, novo: bool) -> float:
	var fx := (x - X0) / S
	var fz := z / S
	var ci := floori(fx)
	var cj := floori(fz)
	var u := fx - ci
	var v := fz - cj
	var a := _h(Vector2i(ci, cj), novo)
	var b := _h(Vector2i(ci + 1, cj), novo)
	var c := _h(Vector2i(ci, cj + 1), novo)
	var e := _h(Vector2i(ci + 1, cj + 1), novo)
	if u + v <= 1.0:
		return a + (b - a) * u + (c - a) * v
	return e + (c - e) * (1.0 - u) + (b - e) * (1.0 - v)

## número com 2 casas no formato do arquivo (1.0, 5.1, -1622.89)
func _num(v: float) -> String:
	var s := String.num(v, 2)
	if not s.contains("."):
		return s + ".0"
	return s

## terreno do bloco: malha, forma da colisão e o canto (gi0, gj0) da grade
func _grade(s: Node) -> Dictionary:
	var t := s.get_node_or_null("terreno") as MeshInstance3D
	if t == null:
		return {}
	var cs := t.get_node("chao").get_child(0) as CollisionShape3D
	var hs := cs.shape as HeightMapShape3D
	var ox := t.position.x + cs.position.x - (hs.map_width - 1) * 0.5 * S
	var oz := t.position.z + cs.position.z - (hs.map_depth - 1) * 0.5 * S
	return {"t": t, "hs": hs, "gi0": roundi((ox - X0) / S), "gj0": roundi(oz / S)}
