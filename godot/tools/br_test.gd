## teste da partida inteira (só no computador): godot res://scenes/Match.tscn -- --plane=3 --brteste[=velocidade] [--actshot=prefixo]
## acelera o tempo, deixa o jogador imortal (salta e fica no chão parado), mostra zona, vivos e mortes ao longo da partida
## e tira foto da zona e da tela de fim.
extends Node
var main
var t := 0.0
var _log := 0.0
var spd := 6.0
var shots := {}
var _fps := []
func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--brteste="):
			spd = float(a.substr(10))
func _shot(nm: String) -> void:
	if shots.has(nm):
		return
	shots[nm] = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actshot="):
			get_viewport().get_texture().get_image().save_png(a.substr(10) + nm + ".png")
func _process(dt: float) -> void:
	var p = main.player
	if p == null or main.zone == null:
		return
	t += dt
	_fps.append(Engine.get_frames_per_second())
	if t > 1.0 and Engine.time_scale == 1.0 and not main.ended:
		Engine.time_scale = spd
		p.immortal = true
	if p.air == DZPlayer.Air.PLANE and main.drop and main.drop.t > 12.0:
		p.leap()
	var z = main.zone
	if main.match_t >= _log:
		_log = main.match_t + 30.0
		var st := {}
		var armed := 0
		var fighting := 0
		for b in main.bots.list:
			if b.dead:
				continue
			st[b.st] = int(st.get(b.st, 0)) + 1
			if b.w != "":
				armed += 1
			if b.tgt != null:
				fighting += 1
		print("BR %4ds  zona fase=%d %s raio=%4dm  vivos=%d %s armados=%d lutando=%d  vida=%d  fps=%d  bots=%.1fms" % [int(main.match_t), z.phase,
			"fechando" if z.closing else "espera  ", int(z.radius), main.bots.alive, str(st), armed, fighting, int(p.hp), Engine.get_frames_per_second(), main.bots.prof_us / 1000.0])
	if z.phase >= 1 and p.air == DZPlayer.Air.NONE:
		# câmera olhando para a parede da zona
		var c: Vector2 = z.center
		var to := Vector2(c.x - p.global_position.x, c.y - p.global_position.z)
		if not shots.has("z01_zona"):
			p.yaw = atan2(to.x, to.y)
			p.pitch = 0.05
			_shot("z01_zona")
	if main.ended:
		Engine.time_scale = 1.0
		await get_tree().create_timer(2.5).timeout
		_shot("z02_fim")
		print("BR fim em %ds  vivos=%d  perfil: nível=%d xp=%d moedas=%d vitórias=%d partidas=%d" % [int(main.match_t), main.bots.alive,
			Game.profile.level, Game.profile.xp, Game.profile.coins, Game.profile.wins, Game.profile.matches])
		get_tree().quit()
