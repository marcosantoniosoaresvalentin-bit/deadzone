## Avião de lançamento — C-130 ("YC-130" de KOG_THORNS, CC-BY 4.0), o mesmo do jogo antigo.
## No começo da partida todos estão dentro dele. Ele cruza a ilha numa reta sorteada, a 700 m de altura,
## com as 4 hélices girando e o ronco dos motores (som 3D: fica mais baixo conforme você se afasta).
## O jogador salta quando quiser (botão de saltar) e, se não saltar, é jogado para fora no fim da ilha.
## Os bots saltam um a um ao longo do caminho (cada um escolhe a hora).
extends Node3D

const PLANE_SCENE := "res://assets/vehicles/plane.glb"
const ALT := 700.0                       # altura do voo (m)
const SPEED := 90.0                      # m/s
const CENTER := Vector2(-19.0, -31.0)    # centro da ilha
const RADIUS := 1650.0                   # raio da ilha
const MARGIN := 300.0                    # começa e termina sobre o mar

var dir := Vector2(0, 1)                 # direção do voo (x, z)
var start := Vector2.ZERO
var t := 0.0
var total := 0.0
var model: Node3D
var props: Array = []
var engine: AudioStreamPlayer3D
var player
var player_in := false

## sorteia o caminho e põe o jogador dentro
func setup(p, seed := -1) -> void:
	player = p
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	var ang := rng.randf() * TAU
	dir = Vector2(sin(ang), cos(ang))
	var perp := Vector2(-dir.y, dir.x)
	start = CENTER - dir * (RADIUS + MARGIN) + perp * rng.randf_range(-0.35, 0.35) * RADIUS
	total = 2.0 * (RADIUS + MARGIN) / SPEED
	_build()
	if player:
		player_in = true
		player.board(self)

func pos() -> Vector3:
	return pos_at(t)

func pos_at(tt: float) -> Vector3:
	return Vector3(start.x + dir.x * SPEED * tt, ALT, start.y + dir.y * SPEED * tt)

func forward() -> Vector3:
	return Vector3(dir.x, 0, dir.y)

## quanto do caminho já passou por cima da ilha (0 = entrando, 1 = saindo)
func over_island(tt: float) -> float:
	var p := Vector2(start.x + dir.x * SPEED * tt, start.y + dir.y * SPEED * tt)
	return clampf(((p - CENTER).dot(dir) + RADIUS) / (2.0 * RADIUS), 0.0, 1.0)

func _build() -> void:
	model = Node3D.new()
	add_child(model)
	var ps: PackedScene = load(PLANE_SCENE)
	if ps:
		var m: Node3D = ps.instantiate()
		model.add_child(m)
		# nariz para -Z (a "frente" de um Node3D); centro da fuselagem na origem
		m.position = Vector3(-0.06, -2.81, -3.29)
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
					var center: Vector3 = gt * mi.mesh.get_aabb().get_center()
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

## transformação de um nó em relação a um ancestral (sem depender da árvore estar pronta)
func _xform(n: Node, anc: Node) -> Transform3D:
	var tr := Transform3D.IDENTITY
	var x: Node = n
	while x != null and x != anc:
		if x is Node3D:
			tr = (x as Node3D).transform * tr
		x = x.get_parent()
	return tr

func _place() -> void:
	var p := pos()
	model.global_position = p
	model.rotation = Vector3(0, atan2(-dir.x, -dir.y), 0)
	engine.global_position = p

func _process(dt: float) -> void:
	t += dt
	_place()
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
