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
	Engine.max_fps = 60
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
	if FileAccess.file_exists("user://q.txt"):
		quality = clampi(int(FileAccess.get_file_as_string("user://q.txt")), 0, 2)
	else:
		quality = 0 if OS.has_feature("mobile") else 2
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
	var f := FileAccess.open("user://q.txt", FileAccess.WRITE)
	if f:
		f.store_string(str(quality))
	apply_quality()

func apply_quality() -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.8, 1.0][quality]
	sun.shadow_enabled = quality == 2
	player.cam.far = [220.0, 350.0, 550.0][quality]
	env.fog_density = [0.008, 0.005, 0.0032][quality]

# teste automático (só no computador): godot -- --shot=arquivo.png
var _shot_frames := 0
func _process(_dt: float) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_frames += 1
			if _shot_frames == 40:
				player.move_in = Vector2(0, 1)
				player.yaw = 0.6
			if _shot_frames == 90:
				get_viewport().get_texture().get_image().save_png(a.substr(7))
				print("FPS ", Engine.get_frames_per_second(), " draw ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				get_tree().quit()
