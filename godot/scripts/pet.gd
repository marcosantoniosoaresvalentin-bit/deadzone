## PET – ÁGUIA DE RECONHECIMENTO (comprada na LOJA > ITENS, pets.gd; ligada desde o começo da partida). Só no Clássico
## e no Ranqueado: main.gd não cria isto no Contra Squad, nas salas nem no treino. Sem águia o nó existe do mesmo jeito
## (mostra as águias dos parceiros que têm e recebe os marcadores deles), só não tem a sua nem o botão
##  - a sua águia e as dos parceiros online (cada aparelho anima a águia de cada parceiro a partir da
##    posição dele; só o "está em reconhecimento" vai pela rede);
##  - botão de reconhecimento: 10 s com a águia no alto; nesse tempo todo inimigo (bot ou jogador de outra
##    equipe) a até 100 m de você vira um marcador vermelho no mundo, no ponto exato onde foi visto. O
##    marcador fica parado ali (não segue o inimigo) e some 20 s depois. Um inimigo parado não gera
##    marcadores repetidos; se ele andar, a próxima detecção marca o lugar novo;
##  - os marcadores vão para os parceiros da equipe (só eles); não aparecem no minimapa nem no mapa grande;
##  - recarga de 120 s depois que o reconhecimento termina (o botão mostra o tempo que falta).
extends Node3D

const EAGLE := preload("res://scripts/eagle.gd")
const RANGE := 100.0
const MARK_LIFE := 20.0
const COOLDOWN := 120.0
const SCAN := 0.25             # de quanto em quanto tempo a águia olha em volta
const MOVED := 8.0             # inimigo andou isso desde o último marcador dele: marca de novo
const GAP := 3000              # ms: no mínimo isso entre dois marcadores do mesmo inimigo
const MAX_MARKS := 48

var main
var mine: Node3D               # a sua águia
var others := {}               # parceiro -> águia
var marks: Array = []          # [{pos, t, node, key}]
var cd_end := 0                # ms: quando o botão volta
var _scan_t := 0.0
var _last := {}                # inimigo -> [posição, ms] do último marcador
var _out: Array = []           # marcadores para mandar aos parceiros
var _send_t := 0.0
var _beam_mesh: Mesh
var _ring_mesh: Mesh
var _tip_mesh: Mesh
var _beam_mat: Material
var _tip_mat: Material

func setup(m) -> void:
	main = m
	if not load("res://scripts/pets.gd").equipada():
		return                 # sem águia (ou tirada no inventário): sem a sua e sem o botão (hud_combat.gd olha tem_aguia)
	mine = EAGLE.new()
	mine.skin = load("res://scripts/pets.gd").skin()   # a equipada: a comum ou a de fogo (aguia_fogo.gd)
	add_child(mine)
	mine.src = _me

## você tem a águia nesta partida (o botão de reconhecimento só aparece assim)
func tem_aguia() -> bool:
	return mine != null and is_instance_valid(mine)

## o visual da sua águia nesta partida ("" a comum, "fogo" a Águia de Fogo): vai no estado para os parceiros (match_net.gd "ags")
func skin_aguia() -> String:
	return String(mine.skin) if tem_aguia() else ""

func _me() -> Dictionary:
	var p = main.player
	var mode := 1
	if p.air != DZPlayer.Air.NONE:
		mode = 0
	return {"pos": p.global_position, "mode": mode, "yaw": float(p.model.rotation.y) + PI}

# ---------------- botão ----------------
func recon_left() -> float:
	return mine.recon_t if mine else 0.0

func cooldown_left() -> float:
	if recon_left() > 0.0:
		return 0.0
	return maxf(0.0, float(cd_end - Time.get_ticks_msec()) / 1000.0)

func can_recon() -> bool:
	var p = main.player
	return mine != null and not p.dead and not p.downed and p.air == DZPlayer.Air.NONE and recon_left() <= 0.0 and cooldown_left() <= 0.0

func recon() -> void:
	if not can_recon():
		return
	mine.start_recon()
	cd_end = Time.get_ticks_msec() + int((EAGLE.RECON_TIME + COOLDOWN) * 1000.0)
	_scan_t = 0.0
	_last.clear()

# ---------------- todo quadro ----------------
func _process_dz(dt: float) -> void:
	_remote_eagles()
	if recon_left() > 0.0:
		_scan_t -= dt
		if _scan_t <= 0.0:
			_scan_t = SCAN
			_scan()
	_send_t -= dt
	if not _out.is_empty() and _send_t <= 0.0:
		_send_t = 0.3
		var mn = main.get("mnet")
		if mn and mn.has_method("send_ping"):
			mn.send_ping({"k": "egm", "p": _out.duplicate()})
		_out.clear()
	# marcadores: somem 20 s depois de cada detecção (encolhem no fim)
	var now := Time.get_ticks_msec()
	var i := marks.size() - 1
	while i >= 0:
		var mk: Dictionary = marks[i]
		var age := float(now - int(mk.t)) / 1000.0
		var nd: Node3D = mk.node
		if age >= MARK_LIFE:
			nd.queue_free()
			marks.remove_at(i)
		else:
			var k := 1.0
			if age < 0.3:
				k = age / 0.3
			elif age > MARK_LIFE - 0.8:
				k = (MARK_LIFE - age) / 0.8
			var pulse := 1.0 + 0.12 * sin(age * 6.0)
			(nd.get_child(0) as Node3D).scale = Vector3(1, maxf(k, 0.01), 1)
			(nd.get_child(1) as Node3D).scale = Vector3.ONE * maxf(k * pulse, 0.01)
			(nd.get_child(2) as Node3D).scale = Vector3.ONE * maxf(k, 0.01)
		i -= 1

## a águia olha em volta: inimigos a até 100 m de você
func _scan() -> void:
	var me: Vector3 = main.player.global_position
	var B = main.bots
	if B == null:
		return
	var team_mode: bool = B.team_size > 1
	for i in B.list.size():
		var b = B.list[i]
		if b.dead or (team_mode and int(b.team) == 0):
			continue
		var n: Node3D = b.n
		if n == null:
			continue
		var bp := n.global_position
		if bp.distance_to(me) > RANGE:
			continue
		_detect("b%d" % i, bp)

func _detect(key: String, pos: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if _last.has(key):
		var L: Array = _last[key]
		if (L[0] as Vector3).distance_to(pos) < MOVED or now - int(L[1]) < GAP:
			return
	_last[key] = [pos, now]
	add_mark(pos, key)
	_out.append([snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)])

## marcadores de um parceiro (a águia dele viu)
func remote(d: Dictionary) -> void:
	for a in d.get("p", []):
		if a is Array and (a as Array).size() == 3:
			var p := Vector3(float(a[0]), float(a[1]), float(a[2]))
			var dup := false
			for mk in marks:
				if (mk.pos as Vector3).distance_to(p) < 1.0 and Time.get_ticks_msec() - int(mk.t) < 3000:
					dup = true
					break
			if not dup:
				add_mark(p, "")

func add_mark(pos: Vector3, key: String) -> void:
	if marks.size() >= MAX_MARKS:
		(marks[0].node as Node).queue_free()
		marks.remove_at(0)
	_materials()
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos
	# coluna vermelha fina do chão até acima da cabeça
	var beam := MeshInstance3D.new()
	beam.mesh = _beam_mesh
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	# anel no chão
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.material_override = _beam_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.06
	root.add_child(ring)
	# losango no alto (visto de longe e através das paredes)
	var tip := MeshInstance3D.new()
	tip.mesh = _tip_mesh
	tip.material_override = _tip_mat
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tip.position.y = 2.9
	root.add_child(tip)
	marks.append({"pos": pos, "t": Time.get_ticks_msec(), "node": root, "key": key})

func _materials() -> void:
	if _beam_mesh:
		return
	var c := CylinderMesh.new()
	c.top_radius = 0.035
	c.bottom_radius = 0.035
	c.height = 2.6
	c.radial_segments = 6
	c.rings = 1
	var cm := c.get_mesh_arrays()
	var am := ArrayMesh.new()
	# a coluna começa no chão
	var v: PackedVector3Array = cm[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i].y += 1.3
	cm[Mesh.ARRAY_VERTEX] = v
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cm)
	_beam_mesh = am
	var r := TorusMesh.new()
	r.inner_radius = 0.42
	r.outer_radius = 0.5
	r.rings = 24
	r.ring_segments = 4
	_ring_mesh = r
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.12, 0.08, 0.75)
	_beam_mat = bm
	var q := QuadMesh.new()
	q.size = Vector2(0.065, 0.065)
	_tip_mesh = q
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	tm.fixed_size = true
	tm.no_depth_test = true
	tm.render_priority = 2
	tm.albedo_texture = _diamond()
	_tip_mat = tm

## losango vermelho com borda branca (desenhado aqui; sem arquivo)
func _diamond() -> Texture2D:
	var N := 64
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := absf(x - N * 0.5 + 0.5) + absf(y - N * 0.5 + 0.5) * 1.25
			var col := Color(0, 0, 0, 0)
			if d < N * 0.36:
				col = Color(1.0, 0.13, 0.08, 1.0)
			elif d < N * 0.45:
				col = Color(1, 1, 1, 0.95)
			elif d < N * 0.48:
				col = Color(1, 1, 1, (N * 0.48 - d) / (N * 0.03))
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------------- águias dos parceiros ----------------
func _remote_eagles() -> void:
	var mn = main.get("mnet")
	if mn == null:
		return
	for pid in mn.peers.keys():
		var tem := bool((mn.peers[pid] as Dictionary).get("ag", false))   # o parceiro tem a águia (match_net.gd)
		if not tem:
			if others.has(pid):
				if is_instance_valid(others[pid]):
					(others[pid] as Node).queue_free()
				others.erase(pid)
			continue
		var sk := String((mn.peers[pid] as Dictionary).get("ags", ""))   # o visual da águia dele
		if not others.has(pid):
			var e: Node3D = EAGLE.new()
			e.skin = sk
			add_child(e)
			var id: String = pid
			e.src = func() -> Dictionary: return _peer_src(id)
			others[pid] = e
		var pe: Dictionary = mn.peers[pid]
		var eg: Node3D = others[pid]
		if String(eg.skin) != sk:
			eg.call("set_skin", sk)
		var on := bool(pe.get("eg", false))
		if on and not bool(pe.get("_eg_was", false)):
			eg.call("start_recon")
		pe["_eg_was"] = on

func _peer_src(pid: String) -> Dictionary:
	var mn = main.get("mnet")
	if mn == null or not mn.peers.has(pid):
		return {"pos": Vector3.ZERO, "mode": 0}
	var e: Dictionary = mn.peers[pid]
	var gone: bool = mn._gone.has(pid) or Time.get_ticks_msec() - int(e.last) > 5000
	var mode := 0 if gone or int(e.air) != 0 else 1
	return {"pos": e.pos, "mode": mode, "yaw": float(e.rot) + PI}

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("pet", t0)
