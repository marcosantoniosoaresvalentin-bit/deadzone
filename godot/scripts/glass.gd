## JANELAS DE VIDRO (13.703 vidraças do mapa): quebram com tiro, soco, explosão e com o corpo passando
## (pulando pela janela). A vidraça some, voam cacos e toca o barulho de vidro do jogo antigo.
##  - res://map/glass.res (tools/build_glass.gd): os triângulos de cada vidraça, em coordenadas do mundo.
##  - O vidro "assado" nos blocos do mapa é escondido; aqui ele é desenhado em pedaços de 64 m (poucas
##    chamadas de desenho) e o pedaço é refeito quando uma vidraça dele quebra.
##  - Tiro: o vidro não tem colisão (a bala passa); o raio é testado contra as vidraças das células de 16 m
##    que ele atravessa. A bala quebra o vidro e segue.
extends Node3D

const CELL := 16.0          # células para achar vidraças (tiro, explosão, corpo)
const DRAW := 64.0          # pedaços de desenho
## até onde o vidro aparece: distancias.gd VIDRO (pela qualidade e pelo degrau da qualidade automática)
const DIST = preload("res://scripts/distancias.gd")
const MAX_FX := 10
const BLAST_SHARDS := 6     # explosão: só as vidraças mais perto soltam cacos

var n := 0
var V: PackedVector3Array   # triângulos de todas as vidraças
var O: PackedInt32Array     # vidraça i: V[O[i] .. O[i+1]]
var mat_id: PackedByteArray
var cen := PackedVector3Array()
var nrm := PackedVector3Array()
var ua := PackedVector3Array()    # eixo da largura
var va := PackedVector3Array()    # eixo da altura
var hu := PackedFloat32Array()
var hv := PackedFloat32Array()
var broken := PackedByteArray()
var grid := {}              # Vector2i -> PackedInt32Array (vidraças que tocam a célula)
var dcell := PackedInt32Array()   # vidraça -> pedaço de desenho
var draws: Array = []       # pedaço -> {ids, mi}
var mats: Array = []
var player
var broken_n := 0
var setup_ms := 0
var _snd: Array = []
var _fx := 0
var _shard_mesh: Mesh
var _shard_mat: StandardMaterial3D
var _flying: Array = []

func _ready() -> void:
	add_to_group("dz_dist")

## alcance dos pedaços de vidro (no começo e quando a qualidade muda)
func aplicar_dist() -> void:
	for dd in draws:
		var m = (dd as Dictionary).get("mi")
		if m != null and is_instance_valid(m):
			_faixa(m)

func _faixa(mi: GeometryInstance3D) -> void:
	mi.visibility_range_end = DIST.fim_godot(DIST.objeto(DIST.VIDRO), DIST.OBJETO_MARGEM)
	mi.visibility_range_end_margin = DIST.OBJETO_MARGEM

func setup(world: Node3D, p) -> void:
	var t0 := Time.get_ticks_msec()
	player = p
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	mats = []
	for mp in PERFIL.mats_vidro():
		mats.append(load(mp))
	var res: Resource = load(PERFIL.pasta() + "glass.res")
	if res == null:
		return
	V = res.get_meta("v", PackedVector3Array())
	O = res.get_meta("o", PackedInt32Array())
	mat_id = res.get_meta("m", PackedByteArray())
	n = mat_id.size()
	cen.resize(n)
	nrm.resize(n)
	ua.resize(n)
	va.resize(n)
	hu.resize(n)
	hv.resize(n)
	broken.resize(n)
	dcell.resize(n)
	var dmap := {}
	for i in n:
		var a := O[i]
		var b := O[i + 1]
		var c := Vector3.ZERO
		for k in range(a, b):
			c += V[k]
		c /= float(b - a)
		var nn := (V[a + 1] - V[a]).cross(V[a + 2] - V[a]).normalized()
		var u := nn.cross(Vector3.UP)
		u = u.normalized() if u.length() > 0.2 else Vector3.RIGHT
		var v := u.cross(nn).normalized()
		var eu := 0.0
		var ev := 0.0
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for k in range(a, b):
			var d := V[k] - c
			eu = maxf(eu, absf(d.dot(u)))
			ev = maxf(ev, absf(d.dot(v)))
			lo = Vector2(minf(lo.x, V[k].x), minf(lo.y, V[k].z))
			hi = Vector2(maxf(hi.x, V[k].x), maxf(hi.y, V[k].z))
		cen[i] = c
		nrm[i] = nn
		ua[i] = u
		va[i] = v
		hu[i] = eu
		hv[i] = ev
		for gx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
			for gz in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
				var gk := Vector2i(gx, gz)
				if not grid.has(gk):
					grid[gk] = PackedInt32Array()
				var arr: PackedInt32Array = grid[gk]
				arr.append(i)
				grid[gk] = arr
		var dk := Vector2i(floori(c.x / DRAW), floori(c.z / DRAW))
		if not dmap.has(dk):
			dmap[dk] = draws.size()
			draws.append({"ids": PackedInt32Array(), "mi": null})
		var di: int = dmap[dk]
		dcell[i] = di
		var ids: PackedInt32Array = draws[di].ids
		ids.append(i)
		draws[di].ids = ids
	_hide_baked(world)
	for di in draws.size():
		_rebuild(di)
	setup_ms = Time.get_ticks_msec() - t0

## esconde o vidro que veio pronto nas malhas dos blocos
func _hide_baked(world: Node3D) -> void:
	var hid := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled;\nvoid vertex() { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }\n"
	hid.shader = sh
	for tile in world.get_children():
		for c in tile.get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				if mats.has(mi.mesh.surface_get_material(s)):
					mi.set_surface_override_material(s, hid)

## refaz o desenho de um pedaço (só as vidraças inteiras)
func _rebuild(di: int) -> void:
	var D: Dictionary = draws[di]
	var am := ArrayMesh.new()
	for m in mats.size():
		var pv := PackedVector3Array()
		var pn := PackedVector3Array()
		for i in (D.ids as PackedInt32Array):
			if broken[i] or mat_id[i] != m:
				continue
			for k in range(O[i], O[i + 1]):
				pv.append(V[k])
				pn.append(nrm[i])
		if pv.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pv
		arr[Mesh.ARRAY_NORMAL] = pn
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, mats[m])
	var mi = D.mi
	if mi == null:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_faixa(mi)
		add_child(mi)
		D.mi = mi
	(mi as MeshInstance3D).mesh = am if am.get_surface_count() > 0 else null

# ---------------- achar vidraças ----------------
## distância até a vidraça i ao longo do raio (o, d unitário), ou -1
func _ray_pane(i: int, o: Vector3, d: Vector3) -> float:
	var dn := d.dot(nrm[i])
	if absf(dn) < 1e-4:
		return -1.0
	var t := (cen[i] - o).dot(nrm[i]) / dn
	if t <= 0.0:
		return -1.0
	var q := o + d * t - cen[i]
	if absf(q.dot(ua[i])) <= hu[i] and absf(q.dot(va[i])) <= hv[i]:
		return t
	return -1.0

## células de 16 m que um raio atravessa (no chão), em ordem
func _cells_on_ray(o: Vector3, d: Vector3, maxd: float) -> Array:
	var out := []
	var x := floori(o.x / CELL)
	var z := floori(o.z / CELL)
	var sx := 1 if d.x > 0.0 else -1
	var sz := 1 if d.z > 0.0 else -1
	var hd := Vector2(d.x, d.z)
	var hl := hd.length()
	var tdx := CELL / absf(d.x) if absf(d.x) > 1e-6 else INF
	var tdz := CELL / absf(d.z) if absf(d.z) > 1e-6 else INF
	var tmx := ((float(x + (1 if sx > 0 else 0)) * CELL) - o.x) / d.x if absf(d.x) > 1e-6 else INF
	var tmz := ((float(z + (1 if sz > 0 else 0)) * CELL) - o.z) / d.z if absf(d.z) > 1e-6 else INF
	out.append(Vector2i(x, z))
	if hl < 1e-4:
		return out
	var guard := 0
	while guard < 64:
		guard += 1
		if tmx < tmz:
			if tmx > maxd:
				break
			x += sx
			tmx += tdx
		else:
			if tmz > maxd:
				break
			z += sz
			tmz += tdz
		out.append(Vector2i(x, z))
	return out

## primeira vidraça inteira no caminho do raio até "maxd": [id, distância] ou [-1, 0]
func ray(o: Vector3, d: Vector3, maxd: float) -> Array:
	var bt := maxd
	var best := -1
	for ck in _cells_on_ray(o, d, minf(maxd, 600.0)):
		if not grid.has(ck):
			continue
		for i in (grid[ck] as PackedInt32Array):
			if broken[i]:
				continue
			var t := _ray_pane(i, o, d)
			if t > 0.0 and t < bt:
				bt = t
				best = i
		if best >= 0:
			break        # as células vêm em ordem: a mais perto já foi achada
	return [best, bt]

## tiro: quebra as vidraças no caminho (a bala atravessa o vidro); devolve quantas quebrou
func shoot(o: Vector3, d: Vector3, maxd: float) -> int:
	var cnt := 0
	var from := o
	var left := maxd
	while cnt < 3:
		var r := ray(from, d, left)
		if int(r[0]) < 0:
			break
		var t: float = r[1]
		break_pane(int(r[0]), d, from + d * t)
		cnt += 1
		from += d * (t + 0.02)
		left -= t + 0.02
	return cnt

## explosão: quebra o vidro em volta (raio R). Tudo junto: as mesmas vidraças quebram, mas cada pedaço do
## mapa é redesenhado UMA vez, toca um som só (na vidraça mais perto) e só as mais perto soltam cacos
## (antes era um redesenho, um som e uma nuvem de cacos por vidraça: tranco quando a granada caía numa fachada)
func blast(p: Vector3, R: float) -> void:
	var c0 := Vector2i(floori((p.x - R) / CELL), floori((p.z - R) / CELL))
	var c1 := Vector2i(floori((p.x + R) / CELL), floori((p.z + R) / CELL))
	var cells := {}
	var prim: Array = []        # [distância, vidraça] das que quebraram aqui (sem as grudadas nelas)
	for gx in range(c0.x, c1.x + 1):
		for gz in range(c0.y, c1.y + 1):
			var ck := Vector2i(gx, gz)
			if not grid.has(ck):
				continue
			for i in (grid[ck] as PackedInt32Array):
				if not broken[i]:
					var d := cen[i].distance_to(p)
					if d < R:
						_mark(i, cells)
						prim.append([d, i])
	if prim.is_empty():
		return
	for di in cells:
		_rebuild(di)
	prim.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for k in mini(prim.size(), BLAST_SHARDS):
		var i: int = prim[k][1]
		_shards(i, (cen[i] - p).normalized(), cen[i])
	_sound(cen[int(prim[0][1])], -2.0 + minf(3.0, float(prim.size() - 1)))

## corpo passando (pulando pela janela, encostando): quebra o vidro na frente dele
## pos = pés; dir = para onde vai
func touch(pos: Vector3, dir: Vector3, height := 1.75, reach := 0.55) -> void:
	var ck := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var k := ck + Vector2i(dx, dz)
			if not grid.has(k):
				continue
			for i in (grid[k] as PackedInt32Array):
				if broken[i]:
					continue
				var q := pos - cen[i]
				var dn := q.dot(nrm[i])
				if absf(dn) > reach or absf(q.dot(ua[i])) > hu[i] + 0.2:
					continue
				var y0 := cen[i].y - hv[i]
				var y1 := cen[i].y + hv[i]
				if pos.y + height > y0 and pos.y + 0.2 < y1:
					break_pane(i, dir, cen[i])

func break_pane(i: int, dir: Vector3, at: Vector3) -> void:
	if i < 0 or broken[i]:
		return
	var cells := {}
	_mark(i, cells)
	for di in cells:
		_rebuild(di)
	_shards(i, dir, at)
	_sound(cen[i])

## marca a vidraça i como quebrada (e as grudadas nela na mesma janela) e junta em cells os pedaços a redesenhar
func _mark(i: int, cells: Dictionary) -> void:
	broken[i] = 1
	broken_n += 1
	cells[dcell[i]] = true
	# a mesma janela pode ter mais de uma vidraça (uma em cada face da parede, ou duas sobrepostas)
	var ck := Vector2i(floori(cen[i].x / CELL), floori(cen[i].z / CELL))
	if grid.has(ck):
		for j in (grid[ck] as PackedInt32Array):
			if broken[j] or absf(nrm[j].dot(nrm[i])) < 0.9:
				continue
			var q := cen[j] - cen[i]
			if absf(q.dot(nrm[i])) < 0.4 and absf(q.dot(ua[i])) < hu[i] * 0.6 and absf(q.y) < hv[i] * 0.6:
				broken[j] = 1
				broken_n += 1
				cells[dcell[j]] = true

# ---------------- cacos e som ----------------
## cacos: um MultiMesh por quebra, animado aqui (cai com a gravidade, gira, quica no chão e some)
func _shards(i: int, dir: Vector3, at: Vector3) -> void:
	if player and is_instance_valid(player) and (player as Node3D).global_position.distance_to(cen[i]) > 90.0:
		return
	if _fx >= MAX_FX:
		return
	if _shard_mesh == null:
		var pm := PrismMesh.new()          # caco: triângulo fino
		pm.size = Vector3(0.12, 0.1, 0.004)
		pm.left_to_right = 0.3
		_shard_mesh = pm
		_shard_mat = StandardMaterial3D.new()
		_shard_mat.albedo_color = Color(0.8, 0.9, 0.95, 0.8)
		_shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shard_mat.metallic = 0.4
		_shard_mat.roughness = 0.05
		_shard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var side := 1.0 if dir.dot(nrm[i]) >= 0.0 else -1.0
	var cnt := clampi(int(hu[i] * hv[i] * 60.0), 28, 60)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _shard_mesh
	mm.instance_count = cnt
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _shard_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var floor_y := cen[i].y - hv[i] - 1.1
	var q := PhysicsRayQueryParameters3D.create(cen[i] + nrm[i] * side * 0.6, cen[i] + nrm[i] * side * 0.6 - Vector3(0, 30, 0))
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty():
		floor_y = (h.position as Vector3).y
	var P := PackedVector3Array()
	var Vv := PackedVector3Array()
	var R := PackedVector3Array()
	var W := PackedVector3Array()
	var S := PackedFloat32Array()
	for k in cnt:
		var lu := randf_range(-1.0, 1.0) * hu[i]
		var lv := randf_range(-1.0, 1.0) * hv[i]
		P.append(cen[i] + ua[i] * lu + va[i] * lv)
		var out := nrm[i] * side * randf_range(0.6, 3.0) + ua[i] * randf_range(-0.8, 0.8) + Vector3(0, randf_range(-0.2, 1.0), 0)
		Vv.append(out)
		R.append(Vector3(randf() * TAU, randf() * TAU, randf() * TAU))
		W.append(Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12)))
		S.append(randf_range(0.4, 1.5))
	_fx += 1
	_flying.append({"mi": mi, "mm": mm, "p": P, "v": Vv, "r": R, "w": W, "s": S, "t": 0.0, "fy": floor_y})

func _process_dz(dt: float) -> void:
	if _flying.is_empty():
		return
	for e in _flying.duplicate():
		e.t += dt
		var t: float = e.t
		var mm: MultiMesh = e.mm
		var P: PackedVector3Array = e.p
		var Vv: PackedVector3Array = e.v
		var R: PackedVector3Array = e.r
		var W: PackedVector3Array = e.w
		var S: PackedFloat32Array = e.s
		var fy: float = e.fy
		var fade := clampf((2.2 - t) / 0.5, 0.0, 1.0)
		for k in mm.instance_count:
			var v := Vv[k]
			v.y -= 9.8 * dt
			var p := P[k] + v * dt
			if p.y < fy + 0.01:
				p.y = fy + 0.01
				v = Vector3(v.x * 0.35, absf(v.y) * 0.2 if absf(v.y) > 1.0 else 0.0, v.z * 0.35)
				W[k] *= 0.4
			Vv[k] = v
			P[k] = p
			R[k] += W[k] * dt
			var b := Basis.from_euler(R[k]).scaled(Vector3.ONE * S[k] * fade)
			mm.set_instance_transform(k, Transform3D(b, p))
		e.p = P
		e.v = Vv
		e.r = R
		e.w = W
		if t > 2.2:
			(e.mi as Node).queue_free()
			_flying.erase(e)
			_fx -= 1

func _sound(p: Vector3, vol := -2.0) -> void:
	if _snd.is_empty():
		for k in 3:
			_snd.append(load("res://assets/sfx/vidro/quebra_%d.wav" % k))
	var a := AudioStreamPlayer3D.new()
	a.stream = _snd[randi() % _snd.size()]
	a.unit_size = 8.0
	a.max_distance = 70.0
	a.volume_db = vol
	a.pitch_scale = randf_range(0.92, 1.08)
	add_child(a)
	a.global_position = p
	a.play()
	a.finished.connect(a.queue_free)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("vidros", t0)
