## Deadzone (Godot) — PARTIDA DE TESTE (etapa 2): o mapa real de 4 × 4 km, seu personagem,
## 20 bots andando e controles de toque. Serve para andar pelo mapa e medir o FPS no celular.
extends Node3D

var world: DZMap
const SPAWN := Vector2(250, -400)   # Nova Esperança
var player: DZPlayer
var bots: DZBots
var hud: DZHud
var sun: DirectionalLight3D
var env: Environment
var quality := 1   # 0 Baixa · 1 Média · 2 Alta
const QN := ["Baixa", "Média", "Alta"]

func _ready() -> void:
	Game.init()
	if Game.music:
		Game.music.stop()     # a partida começou: a música some devagar
	_environment()
	world = DZMap.new()
	add_child(world)
	world.build()
	player = DZPlayer.new()
	add_child(player)
	player.global_position = Vector3(SPAWN.x, 120.0, SPAWN.y)
	bots = DZBots.new()
	bots.world = world
	bots.center = SPAWN
	add_child(bots)
	# a física precisa de um quadro para conhecer as colisões dos blocos
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sp := SPAWN
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--spawn="):
			var xz := a.substr(8).split(",")
			sp = Vector2(float(xz[0]), float(xz[1]))
			if xz.size() > 2:
				player.yaw = float(xz[2])
	player.global_position = Vector3(sp.x, world.ground(sp.x, sp.y) + 0.5, sp.y)
	bots.spawn(20)
	# teste no computador: --prone (deita) e --move (anda para a frente)
	for a in OS.get_cmdline_user_args():
		if a == "--prone":
			player.toggle_prone()
		if a == "--move":
			player.move_in = Vector2(0, 1)
		if a == "--crouch":
			player.toggle_crouch()
		if a.begins_with("--actest"):
			add_child(load("res://tools/actest.gd").new())
	hud = DZHud.new()
	hud.player = player
	hud.main = self
	add_child(hud)
	quality = Game.quality()
	apply_quality()

func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.52, 0.82)
	sm.sky_horizon_color = Color(0.72, 0.8, 0.9)
	sm.ground_horizon_color = Color(0.72, 0.8, 0.9)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.8, 0.9)
	env.fog_density = 0.0035
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.15
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

func quality_name() -> String:
	return QN[quality]

func cycle_quality() -> void:
	quality = (quality + 1) % 3
	Game.settings.quality = quality
	Game.save()
	apply_quality()

func apply_quality() -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.8, 1.0][quality]
	sun.shadow_enabled = quality == 2
	player.cam.far = [900.0, 1300.0, 1800.0][quality]
	env.fog_density = [0.0018, 0.0012, 0.0008][quality]

