## teste (só no computador): POSIÇÃO ONLINE e TIRO ATRÁS DO MURO com dois jogos inimigos no Contra Squad (broker local,
## de preferência com atraso: wsmqtt_lag.py porta atraso_ms variação_ms).
##   godot res://scenes/Match.tscn -- --perfil=a --contra --csmi=IDA,IDB,semente,1 --pst=a --pstdir=pasta/ --broker=ws://127.0.0.1:8885
## Numa plataforma no alto (longe dos prédios e dos bots), com um muro entre os dois:
##  - "a" corre de verdade (analógico + corrida travada) do aberto para trás do muro, espera lá, volta, ...;
##  - "b" fica parado e atira como o gun.gd (raio no mundo + ray_hit no boneco) sempre que vê o boneco de "a";
##  - "a" grava a posição real e cada tiro que chega: se valeu e há quanto tempo ele já estava atrás do muro na tela dele;
##  - "b" grava onde o boneco de "a" aparece (tools/pos_net_analisa.py compara com a posição real: erro e atraso).
extends Node

const XB := -12.0           # b fica parado aqui (x a partir do centro da plataforma)
const XA := 10.0            # linha onde a corre
const XM := 6.0             # o muro (0,6 m de espessura, 4 m de altura) vai de z = ZM0 a z = ZM1
const ZM0 := 1.0
const ZM1 := 11.0
const Z_ABERTO := -8.0
const Z_MURO := 6.5
const DUR := 70.0           # segundos de teste depois que os dois estão no lugar

var who := ""
var dir := ""
var main
var other := ""
var base := Vector3.ZERO     # centro da plataforma (em cima dela)
var _rodando := false
var _t := 0.0                # tempo de teste
var _fpos: FileAccess
var _fev: FileAccess
var _vis_ms := 0             # (a) última vez que b me via, na minha tela
var _ac := {}                # (a) contas dos tiros: chave -> quantos
var _tiros := 0              # (b)
var _bloq := 0
var _tiro_t := 0.0
var _fase := 0               # (a) 0 parado no aberto, 1 indo para o muro, 2 parado atrás do muro, 3 voltando
var _fase_t := 0.0
var _voltas := 0
var _rg_n := 0
var _rg_log := 0

func _ready() -> void:
	process_physics_priority = 100              # depois do jogador (lê a posição já andada)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pst="):
			who = a.substr(6)
		if a.begins_with("--pstdir="):
			dir = a.substr(9)
	main = get_parent()
	for id in main.minfo.get("m", []):
		if String(id) != String(Game.profile.id):
			other = String(id)
	_go()

func _ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0

func _ate(f: Callable, lim: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < lim * 1000.0:
		if f.call():
			return true
		await get_tree().process_frame
	return false

func _cs():
	return main.get("contra")

func _tp(p, at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.tp_n += 1                  # mudança de lugar de propósito

func _caixa(c: Vector3, s: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = s
	cs.shape = bx
	sb.add_child(cs)
	main.add_child(sb)
	sb.global_position = c

func _go() -> void:
	if not await _ate(func(): return _cs() != null and main.mnet != null and main.player != null, 90.0):
		print("PST %s sem partida" % who)
		get_tree().quit()
		return
	if not await _ate(func(): return _cs().state == "fight", 150.0):
		print("PST %s a luta não começou" % who)
		get_tree().quit()
		return
	var c = _cs()
	var gy: float = main.world.ground(c.center.x, c.center.y, 600.0)
	base = Vector3(c.center.x, gy + 70.0, c.center.y)
	_caixa(base + Vector3(0, -0.5, 0), Vector3(70, 1, 70))
	_caixa(base + Vector3(XM, 2.0, (ZM0 + ZM1) * 0.5), Vector3(0.6, 4.0, ZM1 - ZM0))
	var p = main.player
	_tp(p, base + Vector3(XB if who == "b" else XA, 0.3, 0.0 if who == "b" else Z_ABERTO))
	p.yaw = -PI * 0.5 if who == "b" else 0.0
	_fpos = FileAccess.open(dir + who + "_pos.csv", FileAccess.WRITE)
	_fev = FileAccess.open(dir + who + "_ev.csv", FileAccess.WRITE)
	if who == "a":
		var mn = main.mnet
		var orig: Callable = mn.mq.on_message
		mn.mq.on_message = func(topic: String, d: Dictionary) -> void:
			var eu := String(Game.profile.id)
			var pvp: bool = topic.ends_with("/e") and String(d.get("k", "")) == "pvp" and String(d.get("to", "")) == eu
			var hp0: float = main.player.hp
			orig.call(topic, d)
			if pvp:
				_tiro_chegou(d, main.player.hp < hp0 - 0.01)
	print("PST %s no lugar: base=%s (%s r%d)" % [who, str(base), String(c.state), int(c.round_n)])
	await get_tree().create_timer(3.0).timeout
	_rodando = true

## (a) chegou um tiro de b: valeu? há quanto tempo eu já estava atrás do muro (na minha tela)?
func _tiro_chegou(d: Dictionary, valeu: bool) -> void:
	var now := Time.get_ticks_msec()
	var pl = main.player
	var q := PhysicsRayQueryParameters3D.create(base + Vector3(XB, 1.5, 0.0), pl.global_position + Vector3(0, 1.1, 0))
	q.exclude = [pl.get_rid()]
	if pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		_vis_ms = now
	var cob := now - _vis_ms
	var z: float = main.player.global_position.z - base.z
	if _fev:
		if _fev:
			_fev.store_line("%.1f,%d,%d,%.2f" % [_ms(), 1 if valeu else 0, cob, z])
	var faixa := "0" if cob == 0 else ("1-100" if cob <= 100 else ("101-200" if cob <= 200 else ("201-300" if cob <= 300 else ("301-500" if cob <= 500 else ">500"))))
	var k := ("valeu " if valeu else "recusado ") + faixa
	_ac[k] = int(_ac.get(k, 0)) + 1
	if valeu and main.player.hp < 35.0:
		main.player.hp = 100.0                     # (teste) a não cai (a vida desce de verdade: a vigia de b vê)

func _physics_process(dt: float) -> void:
	if not _rodando:
		return
	var p = main.player
	var mn = main.mnet
	_t += dt
	# (teste) bots parados e sem gás: só os dois jogadores
	for b in main.bots.list:
		b.blind = 60.0
	main.zone.set_process(false)
	# o que a vigia anotou (mostra cada coisa nova)
	if mn.vigia:
		var rg: Array = mn.vigia.registro
		while _rg_n < rg.size():
			var r: Dictionary = rg[_rg_n]
			_rg_n += 1
			if _rg_log < 80:
				_rg_log += 1
				print("PST %s VIGIA %.1fs %s %s %s" % [who, _t, String(r.tipo), String(r.id), String(r.get("info", ""))])
		if rg.size() >= 300 and _rg_n >= 300:
			_rg_n = rg.size()
	if who == "a":
		if mn.vigia:
			mn.vigia.pontos.erase(other)            # (teste) os tiros atrás do muro não somam pontos até tirar b da partida
		_corre(p, dt)
		# b me vê? (da posição real dele, no meu mundo)
		var eb := base + Vector3(XB, 1.5, 0.0)
		var q := PhysicsRayQueryParameters3D.create(eb, p.global_position + Vector3(0, 1.1, 0))
		q.exclude = [p.get_rid()]
		if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			_vis_ms = Time.get_ticks_msec()
		var gp: Vector3 = p.global_position - base
		_fpos.store_line("%.1f,%.3f,%.3f,%.3f" % [_ms(), gp.x, gp.y, gp.z])
	else:
		var e: Dictionary = mn.foes.get(other, {})
		if e.is_empty():
			return
		var md: Node3D = e.model
		var bp: Vector3 = md.global_position - base
		_fpos.store_line("%.1f,%.3f,%.3f,%.3f" % [_ms(), bp.x, bp.y, bp.z])
		_tiro_t -= dt
		if _tiro_t <= 0.0 and absf(bp.y) < 2.0:
			_tiro_t = 0.12
			# como o gun.gd: o raio no mundo para no muro; ray_hit só acha o boneco antes dele
			var o: Vector3 = p.global_position + Vector3(0, 1.5, 0)
			var alvo: Vector3 = md.global_position + Vector3(0, 1.1, 0)
			var d := (alvo - o).normalized()
			var q := PhysicsRayQueryParameters3D.create(o, o + d * 200.0)
			q.exclude = [p.get_rid()]
			var h: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
			var dist := 200.0 if h.is_empty() else o.distance_to(h.position)
			var nh: Dictionary = mn.ray_hit(o, d, dist)
			if nh.is_empty():
				_bloq += 1
				_fev.store_line("%.1f,0,%.2f" % [_ms(), bp.z])
			else:
				_tiros += 1
				mn.damage(String(nh.id), 22.0, false, "rifle_assault_west")
				_fev.store_line("%.1f,1,%.2f" % [_ms(), bp.z])
	if _t >= DUR:
		_rodando = false
		_fim()

## (a) corre do aberto para trás do muro, espera, volta (o boneco dele faz o mesmo na tela de b)
func _corre(p, dt: float) -> void:
	_fase_t += dt
	var z: float = p.global_position.z - base.z
	match _fase:
		0:
			if _fase_t >= 1.0:
				_fase = 1
				_fase_t = 0.0
				p.yaw = PI                          # para +z (o muro)
				p.set_sprint(true)
				p.move_in = Vector2(0, 1)
		1:
			if z >= Z_MURO:
				p.move_in = Vector2.ZERO
				p.set_sprint(false)
				_fase = 2
				_fase_t = 0.0
		2:
			if _fase_t >= 1.4:
				_fase = 3
				_fase_t = 0.0
				p.yaw = 0.0                         # volta para -z (o aberto)
				p.set_sprint(true)
				p.move_in = Vector2(0, 1)
		3:
			if z <= Z_ABERTO:
				p.move_in = Vector2.ZERO
				p.set_sprint(false)
				_fase = 0
				_fase_t = 0.0
				_voltas += 1
	# continua na linha (x fixo)
	var gp: Vector3 = p.global_position
	if absf(gp.x - (base.x + XA)) > 0.3:
		p.global_position = Vector3(base.x + XA, gp.y, gp.z)

func _fim() -> void:
	if who == "a":
		var ks: Array = _ac.keys()
		ks.sort()
		var tx := []
		for k in ks:
			tx.append("%s=%d" % [k, int(_ac[k])])
		var fo = main.mnet.get("foes")
		var se: Dictionary = fo.get(other, {}) if fo is Dictionary else {}
		var jan = main.mnet.call("_janela", se) if main.mnet.has_method("_janela") else -1
		print("PST a RESUMO voltas=%d tiros_recebidos: %s vetos=%s eco=%s janela=%s" % [_voltas, ", ".join(tx), str(main.mnet.get("vetos")), str(main.mnet.get("_eco_ms")), str(jan)])
	else:
		var fb = main.mnet.get("foes")
		var ea: Dictionary = fb.get(other, {}) if fb is Dictionary else {}
		print("PST b RESUMO tiros_mandados=%d bloqueados_pelo_muro=%d eco=%s adianta=%s demora=%s" % [_tiros, _bloq, str(main.mnet.get("_eco_ms")), str(ea.get("dr_av", -1)), str(ea.get("dr_j", -1))])
	if _fpos:
		_fpos.close()
		_fpos = null
	if _fev:
		_fev.close()
		_fev = null
	var fx := FileAccess.open(dir + who + "_fim.txt", FileAccess.WRITE)
	fx.store_string("ok")
	fx.close()
	await get_tree().create_timer(2.0).timeout
	get_tree().quit()
