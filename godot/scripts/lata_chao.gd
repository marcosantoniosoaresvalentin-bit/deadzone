## Lata vazia do energético jogada no chão (e o frasco de vidro do analgésico e a tampa dele, e o galão de
## combustível vazio depois de abastecer: kind). Quica e
## rola com física de verdade; quem passa andando ou correndo perto chuta (o jogador, os bots e os jogadores
## online); carro, moto, helicóptero ou planador passando por cima amassa a lata, estoura o frasco em caquinhos
## e arremessa (vehicles.gd avisa em crush()). Fica LIFE segundos e some encolhendo. No máximo MAX no mapa (o
## mais velho some antes).
extends RigidBody3D

const DZModels = preload("res://scripts/models.gd")
const SND_CHAO = preload("res://assets/sfx/armas/lata_chao.ogg")
const SND_AMASSAR = preload("res://assets/sfx/armas/lata_amassar.ogg")
const SND_VIDRO = preload("res://assets/sfx/armas/remedio_vidro.ogg")
const SND_TAMPA = preload("res://assets/sfx/armas/remedio_tampa_chao.ogg")
const SND_QUEBRAR = preload("res://assets/sfx/armas/vidro_quebrar.ogg")
const SND_GALAO = preload("res://assets/sfx/armas/galao_chao.ogg")
const LIFE := 60.0
const MAX := 14
const R := 0.0394                # raio da lata (m)
const H := 0.167                 # altura (m)
const PEN := 0.009               # a física deixa afundar quase 1 cm: a forma é um pouco maior que o desenho
const KICK_R := 0.42             # do pé de quem passa até a lata (m)
## frasco do analgésico (de vidro, aberto, com comprimidos dentro) e a tampa dele: raio, altura, meio do desenho
## (altura no modelo), massa, quique
const KINDS := {
	"lata": [R, H, H * 0.5, 0.05, 0.38],
	"frasco": [0.0228, 0.0709, 0.0709 * 0.5, 0.1, 0.25],
	"tampa": [0.0204, 0.0127, 0.0657, 0.006, 0.45],
	# galão vazio (modelo em assets/items/galao_vazio.res): é uma caixa (GALAO_BOX), não um cilindro
	"galao": [0.2, 0.459, 0.2295, 1.4, 0.18],
	# adrenalina usada (o protetor da agulha esticado, sem a tampa) e a tampa laranja dela (adren_anim.gd)
	"caneta": [0.0122, 0.1672, 0.0698, 0.03, 0.3],
	"tampa_caneta": [0.0135, 0.0163, 0.1615, 0.004, 0.45],
}
const GALAO_BOX := Vector3(0.145, 0.459, 0.407)
static var all: Array = []
var kind := "lata"
var main                         # a partida: jogador, bots, jogadores online
var thrower: Node3D = null       # quem jogou (não esbarra nela logo que sai da mão)
var _t := 0.0
var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _snd: AudioStreamPlayer3D
var _crushed := false
var _scale := Vector3.ONE        # escala do modelo (amassada muda)
var _vprev := Vector3.ZERO
var _snd_cd := 0.0
var _ro := 0                     # último atropelamento (ms)
var _cd := {}                    # quem chutou -> tempo até poder chutar de novo
var _seen := {}                  # posição e velocidade (suavizada) de bots e jogadores online perto

## furo aberto na tampa (o lacre puxado): mancha escura no lugar marcado na tampa
static func furo() -> MeshInstance3D:
	var f := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 14
	cm.rings = 1
	f.mesh = cm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.035, 0.03, 0.025)
	mt.roughness = 0.35
	f.material_override = mt
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.transform = Transform3D(Basis.from_scale(Vector3(0.0064, 0.0012, 0.0042)), Vector3(0, 0.1636, 0.0128))
	return f

func _ready() -> void:
	var K: Array = KINDS.get(kind, KINDS.lata)
	mass = K[3]
	var pm := PhysicsMaterial.new()
	pm.bounce = K[4]
	pm.friction = 0.6
	physics_material_override = pm
	continuous_cd = true
	linear_damp = 0.3
	angular_damp = 1.0
	# ninguém tromba nela (o jogador e os carros passam); ela é que bate no chão, nas paredes e nas pessoas
	collision_layer = 0
	collision_mask = 1
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body)
	_shape = CollisionShape3D.new()
	if kind == "galao":
		var bx := BoxShape3D.new()
		bx.size = GALAO_BOX + Vector3.ONE * PEN * 2.0
		_shape.shape = bx
		linear_damp = 0.15
		angular_damp = 1.6
	else:
		var cy := CylinderShape3D.new()
		cy.radius = float(K[0]) + PEN
		cy.height = float(K[1]) + PEN * 2.0
		_shape.shape = cy
	add_child(_shape)
	_mesh = MeshInstance3D.new()
	match kind:
		"frasco":
			_mesh.mesh = load("res://assets/items/remedio_frasco.res")
		"tampa":
			_mesh.mesh = load("res://assets/items/remedio_tampa.res")
		"galao":
			_mesh.mesh = load(DZModels.GALAO_VAZIO_RES)
		"caneta":
			_mesh.mesh = load("res://assets/items/adrenalina_usada.res")
		"tampa_caneta":
			_mesh.mesh = load("res://assets/items/adrenalina_tampa.res")
		_:
			_mesh.mesh = DZModels.item("energetico")
	_mesh.position = Vector3(0, -float(K[2]), 0)
	add_child(_mesh)
	if kind == "lata":
		_mesh.add_child(furo())
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 4.0
	_snd.max_distance = 45.0
	_snd.max_polyphony = 3
	add_child(_snd)
	if thrower is PhysicsBody3D:
		add_collision_exception_with(thrower)
		_cd["me"] = 0.6
	all.append(self)
	while all.size() > MAX:
		var o = all.pop_front()
		if is_instance_valid(o):
			o.queue_free()

func _exit_tree() -> void:
	all.erase(self)

func _physics_process(dt: float) -> void:
	_t += dt
	_snd_cd -= dt
	if thrower is PhysicsBody3D and _t > 0.5:
		remove_collision_exception_with(thrower)
		thrower = null
	if _t > LIFE or global_position.y < -60.0:
		# some encolhendo (1 s)
		var k := clampf((_t - LIFE) / 1.0, 0.0, 1.0)
		_mesh.scale = _scale * maxf(0.001, 1.0 - k)
		if k >= 1.0 or global_position.y < -60.0:
			queue_free()
		return
	if not _broken:
		_kicks(dt)
	_vprev = linear_velocity

# ---------------- chutes ----------------
func _kicks(dt: float) -> void:
	if not _cd.is_empty():
		for k in _cd.keys():
			_cd[k] = float(_cd[k]) - dt
			if float(_cd[k]) <= 0.0:
				_cd.erase(k)
	if main == null:
		return
	var p := global_position
	var pl = main.get("player")
	if pl and not pl.dead and pl.veh == null:
		_foot("me", pl.global_position, pl.velocity)
	var bt = main.get("bots")
	if bt:
		if all.size() < 2:
			for b in bt.list:
				if b.dead:
					continue
				var n: Node3D = b.n
				var at := n.global_position
				if absf(at.x - p.x) > 2.5 or absf(at.z - p.z) > 2.5 or absf(at.y - p.y) > 2.5:
					# longe (quase todos): sem montar o nome do bot a cada quadro (o mesmo teste de _near)
					if not _seen.is_empty():
						_seen.erase(_bid(int(b.i)))
					continue
				_near(_bid(int(b.i)), at, p, dt)
		else:
			# várias latas: as posições dos bots saem uma vez por quadro de física para todas (a mesma ordem; "dead"
			# é olhado na hora, como antes). A foto só descarta pelo x/z; os de perto vão com a posição de agora
			# (granada derrubando o bot no meio do quadro de física muda o y dele: bots.gd _knock)
			_foto(bt)
			var L: Array = bt.list
			for k in _bp.size():
				var at := _bp[k]
				if absf(at.x - p.x) > 2.5 or absf(at.z - p.z) > 2.5:
					if not _seen.is_empty():
						var bf = L[_bj[k]]
						if not bf.dead:
							_seen.erase(_bid(int(bf.i)))
					continue
				var b = L[_bj[k]]
				if not b.dead:
					_near(_bid(int(b.i)), (b.n as Node3D).global_position, p, dt)    # (o teste do y fica no _near)
	var mn = main.get("mnet")
	if mn:
		_remotos(mn.get("peers"), p, dt)
		_remotos(mn.get("foes"), p, dt)

## jogadores online (parceiros ou inimigos) perto da lata
func _remotos(dct, p: Vector3, dt: float) -> void:
	if dct == null:
		return
	for pid in dct:
		var e: Dictionary = dct[pid]
		if e.get("dead", false) or int(e.get("vh", -1)) >= 0:
			continue
		var md = e.get("model")
		if md is Node3D and is_instance_valid(md):
			_near("p" + str(pid), (md as Node3D).global_position, p, dt)

## posição de cada bot vivo, lida uma vez por quadro de física e repartida por todas as latas: o x/z dos bots só muda
## no _process (bots.gd), então no mesmo quadro de física toda lata leria o mesmo x/z (o y é lido na hora, nos de perto)
static var _bf := -1
static var _bp := PackedVector3Array()
static var _bj := PackedInt32Array()       # índice do bot em bots.list (a lista só cresce: o índice não muda)
static func _foto(bt) -> void:
	var f := Engine.get_physics_frames()
	if f == _bf:
		return
	_bf = f
	_bp.resize(0)
	_bj.resize(0)
	var L: Array = bt.list
	for j in L.size():
		var b = L[j]
		if b.dead:
			continue
		_bp.append((b.n as Node3D).global_position)
		_bj.append(j)

## nome de cada bot ("b" + número), montado uma vez só
static var _bids := PackedStringArray()
static func _bid(i: int) -> String:
	while _bids.size() <= i:
		_bids.append("b%d" % _bids.size())
	return _bids[i]

## bots e jogadores online: a velocidade sai da posição de um quadro para o outro (suavizada)
func _near(id: String, at: Vector3, p: Vector3, dt: float) -> void:
	if absf(at.x - p.x) > 2.5 or absf(at.z - p.z) > 2.5 or absf(at.y - p.y) > 2.5:
		_seen.erase(id)
		return
	var v := Vector3.ZERO
	if _seen.has(id):
		var s: Array = _seen[id]
		v = (s[1] as Vector3).lerp((at - (s[0] as Vector3)) / maxf(dt, 0.001), 0.35)
	_seen[id] = [at, v]
	_foot(id, at, v)

## pé de alguém perto: andando/correndo na direção dela chuta; parado em cima só empurra para fora
func _foot(id: String, fp: Vector3, v: Vector3) -> void:
	var p := global_position
	var dy := p.y - fp.y
	if dy < -0.5 or dy > 0.9:
		return
	var d := Vector3(p.x - fp.x, 0, p.z - fp.z)
	var dist := d.length()
	if dist > (KICK_R + 0.12 if kind == "galao" else KICK_R) or _cd.has(id):
		return
	var dn := d / dist if dist > 0.01 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var hv := Vector3(v.x, 0, v.z)
	var sp := hv.length()
	if sp < 0.7 or hv.normalized().dot(dn) < -0.25:
		if dist < 0.24:
			sleeping = false
			linear_velocity += dn * 0.5
			_cd[id] = 0.25
		return
	# chute: vai para a frente de quem passa e um pouco para o lado em que ela estava
	var dir := (hv / sp * 0.75 + dn * 0.45).normalized()
	var spd := clampf(sp * randf_range(0.75, 1.2), 1.2, 6.5)
	if kind == "galao":
		spd *= 0.6                   # grande e pesado: vai menos longe
	sleeping = false
	linear_velocity = dir * spd + Vector3.UP * randf_range(0.6, 1.6) * clampf(sp / 4.0, 0.35, 1.1)
	angular_velocity = dir.cross(Vector3.UP) * -spd * 5.0 + Vector3(randf_range(-4, 4), randf_range(-6, 6), randf_range(-4, 4))
	_cd[id] = 0.45
	_clank(clampf(spd / 5.0, 0.35, 1.0))

# ---------------- veículo por cima ----------------
## chamado por vehicles.crush() a cada quadro de cada veículo andando: "inside" diz se um ponto está embaixo
## ou dentro dele; sv é a velocidade do veículo
func run_over(src: Node3D, inside: Callable, sv: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if _broken or now - _ro < 350 or global_position.distance_squared_to(src.global_position) > 30.0:
		return
	if not inside.call(global_position + Vector3(0, 0.45, 0)):
		return
	_ro = now
	if sv.length() > 2.0 and kind == "frasco":
		_shatter()
		return
	if sv.length() > 2.0 and not _crushed and kind == "lata":
		_crush()
	var lx := (src.global_transform.affine_inverse() * global_position).x
	var side := src.global_transform.basis.x * (signf(lx) if absf(lx) > 0.02 else (1.0 if randf() < 0.5 else -1.0))
	sleeping = false
	linear_velocity = sv * randf_range(0.5, 0.85) + side * randf_range(1.0, 2.5) + Vector3.UP * randf_range(1.2, 2.8)
	angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 16.0

## amassada: em pé achata de cima para baixo; deitada achata o lado de cima (vira uma lata chata)
func _crush() -> void:
	_crushed = true
	_snd.stream = SND_AMASSAR
	_snd.volume_db = -3.0
	_snd.pitch_scale = randf_range(0.9, 1.1)
	_snd.play()
	_snd_cd = 0.15
	var ax := global_transform.basis.orthonormalized().y
	if absf(ax.y) > 0.7:
		_scale = Vector3(1.15, 0.3, 1.15)
		_mesh.scale = _scale
		_mesh.position = Vector3(0, -H * 0.5 * 0.3, 0)
		var cy := CylinderShape3D.new()
		cy.radius = R * 1.12 + PEN
		cy.height = H * 0.3 + PEN * 2.0
		_shape.shape = cy
	else:
		var z := (Vector3.UP - ax * ax.y).normalized()
		global_transform = Transform3D(Basis(ax.cross(z).normalized(), ax, z), global_position)
		_scale = Vector3(1.28, 1.0, 0.28)
		_mesh.scale = _scale
		var bx := BoxShape3D.new()
		bx.size = Vector3(R * 2.56 + PEN * 2.0, H + PEN * 2.0, R * 0.56 + PEN * 2.0)
		_shape.shape = bx

# ---------------- som ----------------
func _on_body(_b: Node) -> void:
	var s := _vprev.length()
	if s > 0.9:
		_clank(clampf(s / 6.0, 0.12, 1.0))

func _clank(k: float) -> void:
	if _snd_cd > 0.0 or _broken:
		return
	_snd_cd = 0.07
	match kind:
		"frasco":
			_snd.stream = SND_VIDRO
			_snd.volume_db = linear_to_db(k) - 6.0
		"tampa", "tampa_caneta":
			_snd.stream = SND_TAMPA
			_snd.volume_db = linear_to_db(k) - 9.0
		"caneta":
			_snd.stream = SND_TAMPA
			_snd.volume_db = linear_to_db(k) - 6.0
			_snd.pitch_scale = randf_range(0.7, 0.8)
			_snd.play()
			return
		"galao":
			_snd.stream = SND_GALAO
			_snd.volume_db = linear_to_db(k) - 2.0
		_:
			_snd.stream = SND_CHAO
			_snd.volume_db = linear_to_db(k) - 5.0
	_snd.pitch_scale = randf_range(0.9, 1.15) * (0.8 if _crushed else 1.0)
	_snd.play()

# ---------------- frasco estourado ----------------
var _broken := false
## frasco de vidro esmagado: vira caquinhos de vidro, pedaços do rótulo e comprimidos espalhados no chão
## (param ali e somem com o tempo, como a lata)
func _shatter() -> void:
	_broken = true
	_crushed = true
	_snd.stream = SND_QUEBRAR
	_snd.volume_db = -2.0
	_snd.pitch_scale = randf_range(0.92, 1.08)
	_snd.play()
	var g := global_position
	var q := PhysicsRayQueryParameters3D.create(g + Vector3.UP * 0.4, g + Vector3.DOWN * 2.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		g = hit.position
	set_deferred("freeze", true)
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), g + Vector3.UP * 0.002)
	_mesh.mesh = _shards()
	_mesh.position = Vector3.ZERO
	_mesh.scale = Vector3.ONE
	_scale = Vector3.ONE

static var _shards_mesh: ArrayMesh
## caquinhos (um desenho só para todos os frascos estourados): triângulos de vidro quase deitados, uns pedaços
## do rótulo e os comprimidos que estavam dentro
static func _shards() -> ArrayMesh:
	if _shards_mesh != null:
		return _shards_mesh
	var src: ArrayMesh = load("res://assets/items/remedio_frasco.res")
	var mats := {}
	for i in src.get_surface_count():
		mats[src.surface_get_name(i)] = src.surface_get_material(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var out := ArrayMesh.new()
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lab := SurfaceTool.new()
	lab.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 26:
		var paper := n < 5
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (0.05 if paper else 0.09)
		var c := Vector3(cos(ang) * r, 0.0015 + rng.randf() * 0.002, sin(ang) * r)
		var sz := rng.randf_range(0.006, 0.016)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		var pts: Array = []
		var k := 4 if paper else 3
		for j in k:
			var a2 := TAU * j / k + rng.randf_range(-0.4, 0.4)
			pts.append(c + b * Vector3(cos(a2), 0, sin(a2)) * sz * rng.randf_range(0.6, 1.2))
		var st := lab if paper else gl
		var uv0 := Vector2(rng.randf_range(0.1, 0.8), rng.randf_range(0.1, 0.8))
		for tri in ([[0, 1, 2], [0, 2, 3]] if paper else [[0, 1, 2]]):
			for side in [[2, 1, 0], [0, 1, 2]]:              # os dois lados (vidro e papel finos)
				var nrm := (b * Vector3.UP) * (1.0 if side[0] == 0 else -1.0)   # horário visto de cima = de frente
				for e in side:
					var p: Vector3 = pts[tri[e]]
					st.set_normal(nrm)
					st.set_uv(uv0 + Vector2(p.x - c.x, p.z - c.z) * 6.0)
					st.add_vertex(p)
	gl.commit(out)
	out.surface_set_material(out.get_surface_count() - 1, mats.get("vidro"))
	lab.commit(out)
	out.surface_set_material(out.get_surface_count() - 1, mats.get("rotulo"))
	var ps := SurfaceTool.new()
	ps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pill: ArrayMesh = load("res://assets/items/remedio_comprimido.res")
	for n in 14:
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.12
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
		ps.append_from(pill, 0, Transform3D(b, Vector3(cos(ang) * r, 0.0021, sin(ang) * r)))
	ps.commit(out)
	out.surface_set_material(out.get_surface_count() - 1, pill.surface_get_material(0))
	_shards_mesh = out
	return out
