## Deadzone (Godot) — TESTE DE DESEMPENHO (etapa 1)
## Mapa pequeno, seu personagem com animações, 20 bots andando e controles de toque.
## Serve para medir o FPS no celular antes de passar o resto do jogo.
extends Node3D

var world: DZWorld
var player: DZPlayer
var bots: DZBots
var hud: DZHud
var sun: DirectionalLight3D
var env: Environment
var quality := 1   # 0 Baixa · 1 Média · 2 Alta
const QN := ["Baixa", "Média", "Alta"]

func _ready() -> void:
	_environment()
	world = DZWorld.new()
	add_child(world)
	world.build()
	player = DZPlayer.new()
	add_child(player)
	player.global_position = Vector3(0, world.ground(0, 18) + 1.0, 18)
	bots = DZBots.new()
	bots.world = world
	add_child(bots)
	bots.spawn(20)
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
	sun.directional_shadow_max_distance = 60.0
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
	player.cam.far = [220.0, 350.0, 550.0][quality]
	env.fog_density = [0.008, 0.005, 0.0032][quality]

