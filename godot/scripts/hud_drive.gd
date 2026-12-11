## Botões dos veículos (só ícones):
##  - a pé, perto de um veículo/corda: botão de entrar no buggy, no helicóptero ou de pegar a corda, e o
##    botão de entrar como passageiro (banco); dentro: botão de trocar de banco
##  - passageiro: só sair e trocar de banco (quem dirige é o parceiro)
##  - no BUGGY: setas para virar (esquerda), acelerador, freio e ré (direita), sair
##  - na MOTO: os mesmos do buggy (a ré é o piloto empurrando com os pés) e o botão de empinar (segurar)
##  - no HELICÓPTERO: o analógico inclina para a frente/trás e gira; subir e descer (direita), sair
##  - no ULTRALEVE: os pedais do buggy (acelerador e freio/ré); o analógico levanta/abaixa o nariz e vira
## Os botões funcionam segurando (soltou, para de acelerar/frear/subir) e com vários dedos ao mesmo tempo.
extends Control

var player
var hud
var vehicles
var b_act: Button
var b_out: Button
var b_pas: Button
var b_seat: Button
var b_left: Button
var b_right: Button
var b_gas: Button
var b_brake: Button
var b_rev: Button
var b_up: Button
var b_down: Button
var b_wheelie: Button
var _act_icon := ""
var _tex := {}
var _l := 0.0
var _r := 0.0

func setup(p, h, v) -> void:
	player = p
	hud = h
	vehicles = v
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["car", "heli", "rope", "moto", "ultralight"]:
		_tex[k] = load("res://assets/icons/hud/%s.svg" % k)
	b_act = hud._ibtn(self, "car", 88.0)
	hud._corner(b_act, 1, 0.5, Vector2(-330, -150))
	hud.lay(b_act, "car")
	hud.tb(b_act, {"down": func(): vehicles.act()})
	b_pas = hud._ibtn(self, "seat", 74.0)
	hud._corner(b_pas, 1, 0.5, Vector2(-432, -143))
	hud.lay(b_pas, "seat_in")
	hud.tb(b_pas, {"down": func(): vehicles.enter(vehicles.near_pas)})
	b_seat = hud._ibtn(self, "swap", 74.0)
	hud._corner(b_seat, 1, 0.5, Vector2(-120, -150))
	hud.lay(b_seat, "veh_seat")
	hud.tb(b_seat, {"down": func(): vehicles.swap_seat()})
	b_out = hud._ibtn(self, "veh_exit", 74.0)
	hud._corner(b_out, 1, 0.5, Vector2(-120, -250))
	hud.lay(b_out, "veh_out")
	hud.tb(b_out, {"down": func(): vehicles.get_out()})
	# buggy
	b_left = hud._ibtn(self, "left", 118.0)
	hud._corner(b_left, 0, 1, Vector2(48, -215))
	hud.lay(b_left, "left")
	hud.tb(b_left, {"down": func(): _l = 1.0, "up": func(): _l = 0.0})
	b_right = hud._ibtn(self, "right", 118.0)
	hud._corner(b_right, 0, 1, Vector2(196, -215))
	hud.lay(b_right, "right")
	hud.tb(b_right, {"down": func(): _r = 1.0, "up": func(): _r = 0.0})
	# pedais: acelerador no canto direito (só acelera); ré ao lado dele (freia até quase parar e então dá ré);
	# freio (roda) em cima: só freia, até parar de vez
	b_gas = hud._ibtn(self, "gas", 128.0)
	hud.img(b_gas, "acelerador", Vector2(100, 150))
	hud._corner(b_gas, 1, 1, Vector2(-150, -250))
	hud.lay(b_gas, "gas")
	hud.tb(b_gas, {"down": func(): _vset("gas", 1.0), "up": func(): _vset("gas", 0.0)})
	b_rev = hud._ibtn(self, "reverse", 86.0)
	hud.img(b_rev, "re", Vector2(150, 100))
	hud._corner(b_rev, 1, 1, Vector2(-330, -180))
	hud.lay(b_rev, "rev")
	hud.tb(b_rev, {"down": func(): _vset("rev", 1.0), "up": func(): _vset("rev", 0.0)})
	b_brake = hud._ibtn(self, "brake", 104.0)
	hud.img(b_brake, "freio")
	hud._corner(b_brake, 1, 1, Vector2(-300, -330))
	hud.lay(b_brake, "brake")
	hud.tb(b_brake, {"down": func(): _vset("brk", 1.0), "up": func(): _vset("brk", 0.0)})
	# moto: empinar (segurando), em cima do acelerador
	b_wheelie = hud._ibtn(self, "wheelie", 96.0)
	hud._corner(b_wheelie, 1, 1, Vector2(-140, -360))
	hud.lay(b_wheelie, "wheelie")
	hud.tb(b_wheelie, {"down": func(): _vset("wheelie", 1.0), "up": func(): _vset("wheelie", 0.0)})
	# helicóptero
	b_up = hud._ibtn(self, "up", 112.0)
	hud._corner(b_up, 1, 1, Vector2(-160, -330))
	hud.lay(b_up, "up")
	hud.tb(b_up, {"down": func(): _vset("up_in", 1.0), "up": func(): _vset("up_in", 0.0)})
	b_down = hud._ibtn(self, "down", 112.0)
	hud._corner(b_down, 1, 1, Vector2(-160, -190))
	hud.lay(b_down, "down")
	hud.tb(b_down, {"down": func(): _vset("up_in", -1.0), "up": func(): _vset("up_in", 0.0)})

func _vset(k: String, val: float) -> void:
	if player.veh != null:
		player.veh.set(k, val)

func _process_dz(_dt: float) -> void:
	if player == null or vehicles == null:
		return
	var v = player.veh
	var drv: bool = v != null and player.veh_seat == 0 and v.rdrv == ""
	var buggy: bool = drv and (v.KIND == "buggy" or v.KIND == "moto")
	var moto: bool = drv and v.KIND == "moto"
	var heli: bool = drv and v.KIND == "heli"
	var glider: bool = drv and v.KIND == "glider"
	for b in [b_left, b_right, b_brake]:
		(b as Control).visible = buggy
	b_gas.visible = buggy or glider
	b_rev.visible = buggy or glider
	b_wheelie.visible = moto
	b_up.visible = heli
	b_down.visible = heli
	b_out.visible = v != null and v.can_exit()
	b_seat.visible = v != null and vehicles.can_swap()
	if buggy:
		v.steer_in = _r - _l
		hud._light(b_gas, v.gas > 0.0)
		hud._light(b_brake, v.brk > 0.0)
		hud._light(b_rev, v.rev > 0.0)
		if moto:
			hud._light(b_wheelie, v.wheelie > 0.0)
	elif glider:
		v.stick = player.move_in
		hud._light(b_gas, v.gas > 0.0)
		hud._light(b_rev, v.rev > 0.0)
	elif heli:
		v.stick = player.move_in
		hud._light(b_up, v.up_in > 0.0)
		hud._light(b_down, v.up_in < 0.0)
	# botão de entrar / corda
	var ic := ""
	if v == null and vehicles.near != null and vehicles.near_drv:
		ic = {"heli": "heli", "moto": "moto", "glider": "ultralight"}.get(vehicles.near.KIND, "car")
	elif v == null and not vehicles.near_rope.is_empty():
		ic = "rope"
	b_act.visible = ic != ""
	b_pas.visible = v == null and vehicles.near != null and vehicles.near_pas >= 0
	if ic != "" and ic != _act_icon:
		_act_icon = ic
		b_act.icon = _tex[ic]

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("hud", t0)
