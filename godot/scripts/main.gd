## Deadzone (Godot) — PARTIDA: o mapa real de 4 × 4 km, você e 99 bots (100 jogadores) e controles de toque.
## Começa dentro do avião: todos saltam de paraquedas e pousam na ilha. A zona segura fecha em 5 fases;
## quem sobra por último vence (tela de fim de partida com colocação, abates, dano, tempo, distância e prêmios). Nos prédios tem loot
## (armas, munição, kits, granadas, capacetes, coletes, mochilas e acessórios) e as portas abrem e quebram.
## Testes no computador: --spawn=x,z[,giro] começa no chão (sem avião); --plane=semente fixa o caminho;
## --loot=semente fixa o loot.
extends Node3D

var world                    # a ilha (DZMap) ou o campo de treino (training.gd)
var training := false
var net                      # Vila de Treino online (net.gd)
const SPAWN := Vector2(250, -400)   # Nova Esperança
var player: DZPlayer
var bots: DZBots
var hud: DZHud
var drop: Node3D
var loot: Node3D             # itens do chão (loot.gd)
var gun: Node3D              # armas do jogador (gun.gd)
var doors: Node3D            # portas do mapa (doors.gd)
var _air_view := false
var zone: Node3D             # zona segura (zone.gd)
const BOTS_N := 99           # 99 bots + você = 100
var match_t := 0.0           # tempo de partida
var alive_t := 0.0           # quanto tempo você ficou vivo
var walked := 0.0            # distância percorrida no chão (m)
var _last_p := Vector3.INF
var ended := false
var _vic_t := 0.0
var sun: DirectionalLight3D
var env: Environment
var quality := 1   # 0 Baixa · 1 Média · 2 Alta
const QN := ["Baixa", "Média", "Alta"]

func _ready() -> void:
	Game.init()
	if Game.music:
		Game.music.stop()     # a partida começou: a música some devagar
	_environment()
	training = Game.sel.tab == "tr" or "--treino" in OS.get_cmdline_user_args()
	if training:
		world = load("res://scripts/training.gd").new()
		world.zone = String(Game.sel.get("train_zone", "campo"))
		if "--vila" in OS.get_cmdline_user_args():
			world.zone = "vila"
	else:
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
	# loot nos prédios e as armas do jogador
	loot = load("res://scripts/loot.gd").new()
	add_child(loot)
	player.loot = loot
	bots.loot = loot
	gun = load("res://scripts/gun.gd").new()
	add_child(gun)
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
	var in_plane := true
	var seed := -1
	var loot_seed := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--spawn=") or a == "--noplane":
			in_plane = false
		if a.begins_with("--plane="):
			seed = int(a.substr(8))
		if a.begins_with("--loot="):
			loot_seed = int(a.substr(7))
	if training:
		# campo de treino: sem avião, sem bots, sem loot do mapa; itens nas mesas
		loot.call("setup_empty", player)
		gun.call("setup", player, bots, loot)
		player.gun = gun
		world.player = player
		_carry_in()
		if world.zone == "vila":
			# Vila online: todo mundo se vê e troca tiro; morreu, volta em 3 s
			net = load("res://scripts/net.gd").new()
			add_child(net)
			net.call("setup", player, gun)
			gun.net = net
			player.respawn_cb = func(): player.revive(world.spawns[randi() % world.spawns.size()])
			var to: Vector3 = -world.start
			player.yaw = atan2(-to.x, -to.z)
			player.model.rotation.y = atan2(to.x, to.z)
		else:
			player.immortal = true
			world.stock(loot)
			player.yaw = 0.0
			player.model.rotation.y = PI
		player.inv.infinite = true       # treino: munição da bolsa infinita (o pente acaba e recarrega)
		player.global_position = world.start
		player.pitch = -0.05
		in_plane = false
	else:
		loot.call("setup", player, loot_seed)
		gun.call("setup", player, bots, loot)
		player.gun = gun
		# portas: abrem, fecham e quebram
		doors = load("res://scripts/doors.gd").new()
		add_child(doors)
		doors.call("setup", world, player)
		player.doors = doors
		gun.doors = doors
	if training:
		pass
	elif in_plane:
		# todo mundo no avião
		drop = load("res://scripts/drop.gd").new()
		add_child(drop)
		drop.call("setup", player, seed)
		bots.spawn_in_plane(BOTS_N, drop)
	else:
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
		if a == "--combate":
			add_child(load("res://tools/combat_test.gd").new())
		if a.begins_with("--vilateste="):
			add_child(load("res://tools/vila_test.gd").new())
		if a == "--treinoteste":
			add_child(load("res://tools/training_test.gd").new())
		if a == "--botluta":
			add_child(load("res://tools/bot_fight_test.gd").new())
		if a.begins_with("--brteste"):
			add_child(load("res://tools/br_test.gd").new())
		if a == "--aviaoteste":
			add_child(load("res://tools/plane_smooth_test.gd").new())
		if a == "--andarmirando":
			add_child(load("res://tools/aim_walk_test.gd").new())
		if a == "--tecido":
			add_child(load("res://tools/cloth_test.gd").new())
		if a == "--portas":
			add_child(load("res://tools/door_test.gd").new())
	if not training:
		bots.player = player
		bots.gun = gun
		zone = load("res://scripts/zone.gd").new()
		add_child(zone)
		zone.setup(seed if in_plane else -1)
		bots.zone = zone
		player.death_cb = _on_dead
		bots.on_player_kill = func(nm: String): _feed(nm, true)
	hud = DZHud.new()
	hud.player = player
	hud.main = self
	add_child(hud)
	quality = Game.quality()
	apply_quality()

## treino: o que o jogador tinha volta com ele (armas, munição, itens, equipamento)
func _carry_in() -> void:
	var c: Dictionary = Game.carry
	var inv = player.inv
	if not c.is_empty():
		inv.slots = (c.slots as Array).duplicate(true)
		inv.ammo = (c.ammo as Dictionary).duplicate()
		inv.items = (c.items as Dictionary).duplicate()
		inv.helmet = c.helmet
		inv.helmet_hp = c.helmet_hp
		inv.vest = c.vest
		inv.vest_hp = c.vest_hp
		inv.bag = c.bag
		inv.hand = -1
		if int(c.hand) >= 0 and inv.slots[int(c.hand)] != null:
			gun.equip(int(c.hand))
	elif world.zone == "vila":
		# chegou sem nada: um fuzil e uma pistola com munição para poder treinar
		inv.slots[0] = {"id": "rifle_assault_west", "mag": 30, "att": {}}
		inv.slots[2] = {"id": "pistol_full_west", "mag": 15, "att": {}}
		inv.ammo = {"a556": 150, "a9": 60}
		gun.equip(0)

## passar pela porta do treino: leva o que tem e carrega o outro lugar
func go_zone(z: String) -> void:
	var inv = player.inv
	Game.carry = {"slots": inv.slots.duplicate(true), "ammo": inv.ammo.duplicate(), "items": inv.items.duplicate(), "helmet": inv.helmet,
		"helmet_hp": inv.helmet_hp, "vest": inv.vest, "vest_hp": inv.vest_hp, "bag": inv.bag, "hand": inv.hand}
	Game.sel["train_zone"] = z
	Game.sel.map = "Vila de Treino" if z == "vila" else "Campo de Treino"
	if net:
		net.leave()
	Game.go_match()

func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.52, 0.82)
	sm.sky_horizon_color = Color(0.72, 0.8, 0.9)
	sm.ground_horizon_color = Color(0.62, 0.74, 0.84)
	sm.ground_bottom_color = Color(0.11, 0.3, 0.45)      # de cima do avião, além do mar, o "chão" do céu é mar
	sm.ground_curve = 0.08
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

## no ar a câmera enxerga a ilha inteira (longe e quase sem neblina); no chão volta ao normal.
## Lá no alto (acima de 300 m) as árvores e objetos pequenos não são desenhados (de lá são pontinhos
## e pesariam no celular); aparecem de novo na descida.
var _props_on := true
func _process(_dt: float) -> void:
	if player == null:
		return
	if zone and not ended:
		_match_tick(_dt)
	var a: bool = player.air != DZPlayer.Air.NONE
	if a != _air_view:
		_air_view = a
		if a:
			player.cam.far = 3800.0
			env.fog_density = 0.00022
		else:
			apply_quality()
	var high: bool = a and player.cam.global_position.y > (280.0 if not _props_on else 320.0)
	if high == _props_on:
		_props_on = not high
		for mm in world.find_children("*", "MultiMeshInstance3D", true, false):
			(mm as MultiMeshInstance3D).visible = _props_on

## partida: zona machuca, conta tempo e distância, vê se acabou (vitória)
func _match_tick(dt: float) -> void:
	match_t += dt
	if not player.dead:
		alive_t = match_t
		if player.air == DZPlayer.Air.NONE:
			if zone.outside(player.global_position):
				player.zone_hurt(zone.dps() * dt)
			var p := player.global_position
			if _last_p != Vector3.INF:
				var d := Vector2(p.x - _last_p.x, p.z - _last_p.z).length()
				if d < 15.0:
					walked += d
			_last_p = p
		else:
			_last_p = Vector3.INF
		# vitória: só você sobrou (depois que todos já saíram do avião)
		if bots.alive <= 0 and player.air != DZPlayer.Air.PLANE:
			_vic_t += dt
			if _vic_t > 1.2:
				_end(true)

func _on_dead() -> void:
	if ended:
		return
	var k := String(player.killer)
	if k != "" and k != "zona":
		_feed(k.split("|")[0], false)
	get_tree().create_timer(2.6).timeout.connect(func(): _end(false))

func _feed(nm: String, mine: bool) -> void:
	if hud and hud.combat:
		hud.combat._feed.append([nm, mine, Time.get_ticks_msec()])

## fim de partida: colocação, estatísticas e prêmios; salva no perfil
func _end(win: bool) -> void:
	if ended:
		return
	ended = true
	var place := 1 if win else bots.alive + 1
	var st := {"win": win, "place": place, "total": BOTS_N + 1, "kills": bots.kills, "dmg": bots.dmg_by_player,
		"time": alive_t, "dist": walked, "killer": player.killer}
	var me = load("res://scripts/match_end.gd").new()
	add_child(me)
	me.show_result(st)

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
	if not _air_view:
		player.cam.far = [900.0, 1300.0, 1800.0][quality]
		env.fog_density = [0.0018, 0.0012, 0.0008][quality]

