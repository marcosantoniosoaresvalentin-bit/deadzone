## Avião de lançamento — C-130 ("YC-130" de KOG_THORNS, CC-BY 4.0), o mesmo do jogo antigo.
## No começo da partida todos estão dentro dele. Ele cruza a ilha numa reta sorteada, a 700 m de altura,
## com as 4 hélices girando e o ronco dos motores (som 3D: fica mais baixo conforme você se afasta).
## O jogador salta quando quiser (botão de saltar) e, se não saltar, é jogado para fora no fim da ilha.
## Os bots saltam um a um ao longo do caminho (cada um escolhe a hora).
extends Node3D

const PLANE_SCENE := "res://assets/vehicles/plane.glb"
const ALT := 700.0                       # altura do voo (m)
const SPEED := 90.0                      # m/s
## ilha recortada (0.99.183): o avião cruza só a ilha que sobrou, sem ficar voando sobre o mar
## (o Deserto Rubro, menor, troca estes no setup: mapa_perfil.gd VOO_DESERTO)
var CENTER := Vector2(-60.0, 60.0)       # meio da terra que sobrou
var RADIUS := 1350.0                     # raio da ilha (o continente vai até ~1400 m daqui)
var MARGIN := 200.0                      # começa e termina sobre o mar
var speed := SPEED                       # velocidade deste voo (o airdrop usa SPEED, supply.gd)
const OFFSET := 0.30                     # quanto a reta pode passar fora do meio (fração do raio)

var dir := Vector2(0, 1)                 # direção do voo (x, z)
var start := Vector2.ZERO
var t := 0.0
var total := 0.0
var model: Node3D
var props: Array = []
var engine: AudioStreamPlayer3D
var player
var player_in := false
var alt := ALT                           # altura do voo (o airdrop passa mais baixo)
var skin := ""                           # skin do avião (veh_skin.gd); vazio = pintura original
## eixo de cada hélice já calculado (malha da hélice -> [transformação, centro]): o airdrop monta o mesmo avião de novo
## e o cálculo lia os vértices da placa de vídeo no meio da partida (memoria.gd solta na volta ao saguão)
static var _hubs := {}

## tela de carregamento (aquecer.gd): os materiais originais do avião. Com skin no avião da partida eles não aparecem
## no começo, e o airdrop (sempre com a pintura original) montava esses shaders no meio da partida
static func aquecer_mats() -> Array:
	var out: Array = []
	var ps: PackedScene = load(PLANE_SCENE)
	if ps == null:
		return out
	var m := ps.instantiate()
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var me: Mesh = (mi as MeshInstance3D).mesh
		if me:
			for i in me.get_surface_count():
				if me.surface_get_material(i):
					out.append(me.surface_get_material(i))
	m.free()
	return out

## sorteia o caminho e põe o jogador dentro
func setup(p, seed := -1) -> void:
	player = p
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	if PERFIL.deserto():
		var vd: Dictionary = PERFIL.VOO_DESERTO
		CENTER = vd.c
		RADIUS = float(vd.raio)
		MARGIN = float(vd.margem)
		speed = float(vd.vel)
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	var ang := rng.randf() * TAU
	dir = Vector2(sin(ang), cos(ang))
	var perp := Vector2(-dir.y, dir.x)
	start = CENTER - dir * (RADIUS + MARGIN) + perp * rng.randf_range(-OFFSET, OFFSET) * RADIUS
	total = 2.0 * (RADIUS + MARGIN) / speed
	_build()
	if player:
		player_in = true
		player.board(self)

## airdrop (supply.gd): o mesmo avião, sem ninguém dentro, numa reta escolhida e mais baixo
func cargo(st: Vector2, d: Vector2, a: float, length: float) -> void:
	start = st
	dir = d
	alt = a
	total = length
	_build()

func pos() -> Vector3:
	return pos_at(t)

func pos_at(tt: float) -> Vector3:
	return Vector3(start.x + dir.x * speed * tt, alt, start.y + dir.y * speed * tt)

func forward() -> Vector3:
	return Vector3(dir.x, 0, dir.y)

## quanto do caminho já passou por cima da ilha (0 = entrando, 1 = saindo)
func over_island(tt: float) -> float:
	var p := Vector2(start.x + dir.x * speed * tt, start.y + dir.y * speed * tt)
	return clampf(((p - CENTER).dot(dir) + RADIUS) / (2.0 * RADIUS), 0.0, 1.0)

func _build() -> void:
	process_physics_priority = -10     # anda antes do jogador (que vai preso nele)
	model = Node3D.new()
	add_child(model)
	var ps: PackedScene = load(PLANE_SCENE)
	if ps:
		var m: Node3D = ps.instantiate()
		model.add_child(m)
		# nariz para -Z (a "frente" de um Node3D); centro da fuselagem na origem
		m.position = Vector3(-0.06, -2.81, -3.29)
		if skin != "":
			load("res://scripts/veh_skin.gd").apply_plane(m, skin)
		for mi in m.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# hélices: cada uma ganha um pivô no centro para girar
		for nm in ["Wings_001", "Wings_002", "Wings_003", "Wings_004"]:
			var holder := m.find_child(nm, true, false)
			if holder == null:
				continue
			for c in holder.get_children():
				if c is MeshInstance3D:
					var mi := c as MeshInstance3D
					var gt := _xform(mi, model)
					var center: Vector3 = _hub(mi.mesh, gt)
					var pivot := Node3D.new()
					model.add_child(pivot)
					pivot.position = center
					var keep := Transform3D(Basis(), -center) * gt
					mi.get_parent().remove_child(mi)
					pivot.add_child(mi)
					mi.transform = keep
					props.append(pivot)
	engine = AudioStreamPlayer3D.new()
	var st: AudioStream = load("res://assets/sfx/ar/aviao.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	engine.stream = st
	engine.unit_size = 70.0
	engine.max_distance = 2600.0
	engine.volume_db = 2.0
	engine.max_db = 3.0
	add_child(engine)
	engine.play()
	_place()

## eixo da hélice (no espaço do avião, girando em Z): centro do círculo que passa pelas pontas das pás.
## A média dos vértices ficava ~3,5 cm fora (o miolo não é simétrico) e a hélice girava torta; o centro da
## caixa (AABB) é pior ainda (3 pás não fazem uma caixa centrada).
func _hub(mesh: Mesh, xf: Transform3D) -> Vector3:
	var c = _hubs.get(mesh)
	if c is Array and (c[0] as Transform3D).is_equal_approx(xf):
		return c[1]
	var r := _hub_calc(mesh, xf)
	_hubs[mesh] = [xf, r]
	return r

func _hub_calc(mesh: Mesh, xf: Transform3D) -> Vector3:
	var P := PackedVector3Array()
	for si in mesh.get_surface_count():
		for p in mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			P.append(xf * p)
	if P.is_empty():
		return xf * mesh.get_aabb().get_center()
	var bb := AABB(P[0], Vector3.ZERO)
	var zs := 0.0
	for p in P:
		bb = bb.expand(p)
		zs += p.z
	var c := Vector2(bb.get_center().x, bb.get_center().y)
	for it in 5:
		# pontas: os pontos mais longe do centro atual; círculo pelos mínimos quadrados (2cx·x + 2cy·y + k = x² + y²)
		var rmax := 0.0
		for p in P:
			rmax = maxf(rmax, Vector2(p.x, p.y).distance_to(c))
		var s := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # sxx sxy sx syy sy n bx by b1
		for p in P:
			var q := Vector2(p.x, p.y)
			if q.distance_to(c) < rmax * 0.88:
				continue
			var x := 2.0 * q.x
			var y := 2.0 * q.y
			var b := q.length_squared()
			s[0] += x * x; s[1] += x * y; s[2] += x; s[3] += y * y; s[4] += y; s[5] += 1.0
			s[6] += x * b; s[7] += y * b; s[8] += b
		var M := Basis(Vector3(s[0], s[1], s[2]), Vector3(s[1], s[3], s[4]), Vector3(s[2], s[4], s[5]))
		if absf(M.determinant()) < 1e-12:
			break
		var sol: Vector3 = M.inverse() * Vector3(s[6], s[7], s[8])
		c = Vector2(sol.x, sol.y)
	return Vector3(c.x, c.y, zs / P.size())

## transformação de um nó em relação a um ancestral (sem depender da árvore estar pronta)
func _xform(n: Node, anc: Node) -> Transform3D:
	var tr := Transform3D.IDENTITY
	var x: Node = n
	while x != null and x != anc:
		if x is Node3D:
			tr = (x as Node3D).transform * tr
		x = x.get_parent()
	return tr

## voo: balança de leve com a turbulência (sobe/desce um pouco, inclina devagar), como um avião de verdade
func _sway(tt: float) -> Vector3:
	return Vector3(0.012 * sin(tt * 0.41) + 0.008 * sin(tt * 1.13 + 1.0),       # roll (rad)
		0.006 * sin(tt * 0.53 + 2.0) + 0.004 * sin(tt * 1.7),                    # pitch (rad)
		1.2 * sin(tt * 0.33) + 0.5 * sin(tt * 0.9 + 0.5))                        # altura (m)

func _place() -> void:
	var p := pos()
	var sw := _sway(t)
	p.y += sw.z
	var yaw := atan2(-dir.x, -dir.y)
	var B := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, sw.y) * Basis(Vector3.BACK, sw.x)
	engine.global_position = p
	# visto do chão, o avião pode estar além do alcance da câmera (ela desenha até 900-1800 m):
	# desenha uma cópia reduzida na mesma direção, mais perto — na tela fica igual, sem sumir nem picotar
	# (a escala vai direto na transformação: escrever model.scale antes avisava os ~57 nós do avião à toa)
	var k := 1.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam and not player_in:
		var c := cam.global_position
		var d := p.distance_to(c)
		var lim := cam.far * 0.8
		if d > lim:
			k = lim / d
			p = c + (p - c) * k
	model.global_transform = Transform3D(B.scaled(Vector3.ONE * k), p)

## anda no relógio da física (o mesmo do jogador e da câmera que vão dentro dele): sem trancos
func _physics_process(dt: float) -> void:
	t += dt
	_place()

func _process(dt: float) -> void:
	for pv in props:
		(pv as Node3D).rotate_object_local(Vector3(0, 0, 1), dt * 42.0)
	# se não saltou, é jogado para fora no fim da ilha
	if player_in and over_island(t) > 0.93:
		player.leap()
	if t > total + 6.0:
		queue_free()

## o jogador saiu do avião
func left() -> void:
	player_in = false
