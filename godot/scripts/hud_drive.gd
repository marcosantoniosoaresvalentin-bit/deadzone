## Botões dos veículos (só ícones):
##  - a pé, perto de um veículo/corda: botão de entrar no buggy, no helicóptero ou de pegar a corda, e o
##    botão de entrar como passageiro (banco); dentro: botão de trocar de banco
##  - passageiro: só sair e trocar de banco (quem dirige é o parceiro)
##  - no BUGGY: setas para virar (esquerda), acelerador, freio e ré (direita), sair
##  - na MOTO: os mesmos do buggy (a ré é o piloto empurrando com os pés) e o botão de empinar (segurar)
##  - no HELICÓPTERO: o analógico inclina para a frente/trás e gira; subir e descer (direita), sair
##  - no ULTRALEVE: os pedais do buggy (acelerador e freio/ré); o analógico levanta/abaixa o nariz e vira
##  - dentro de qualquer veículo: o painel com a velocidade (km/h), o combustível e a lataria (draw_dash)
##  - com galão na mochila: botão de abastecer perto de um veículo (a pé) ou dentro dele parado
##  - com pneu na mochila: botão de trocar o pneu perto de uma roda furada (a pé, carro parado), em cima e à esquerda
##    do de abastecer (os dois podem aparecer juntos)
##  - armas nos veículos (player.gd): no CARRO, o passageiro tem o botão de pôr o corpo para fora da janela (com alguma
##    arma; pega a arma) e, fora, o de voltar (guarda a arma e senta de novo), um de cada vez no lugar do entrar como
##    passageiro; no HELICÓPTERO, os bancos de trás têm o de abrir e o de fechar a porta do próprio lado, um de cada vez
##    no lugar do botão de porta
##  - mochila aberta ou mapa grande aberto: quem dirige fica sem os comandos (o veículo não acelera nem vira sozinho);
##    com o mapa aberto estes botões somem (ficariam por cima dele)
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
var b_fuel: Button           # a pé, perto de um veículo: abastecer com o galão
var b_vfuel: Button          # dentro do veículo parado: abastecer com o galão
var b_pneu: Button           # a pé, perto de uma roda furada: trocar o pneu
var b_vout: Button           # carro, passageiro: pôr o corpo para fora da janela (pega a arma)
var b_vin: Button            # carro, com o corpo para fora: voltar para dentro (guarda a arma)
var b_vopen: Button          # helicóptero, banco de trás: abrir a porta do próprio lado (pega a arma)
var b_vshut: Button          # helicóptero, porta aberta: fechar (guarda a arma)
var _pneu_on := false
var dash: Control            # painel do veículo
var _fuel_t := 0.0
var _fuel_on := false
var _kmh := 0.0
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
	for k in ["car", "heli", "rope", "moto", "ultralight", "fuel", "pneu"]:
		_tex[k] = load("res://assets/icons/hud/%s.svg" % k)
	# painel do veículo (velocidade, combustível, lataria): em cima das setas de virar
	dash = Control.new()
	dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash.size = Vector2(DASH_W, DASH_H)
	dash.visible = false
	add_child(dash)
	hud._corner(dash, 0, 1, Vector2(48, -318))
	hud.lay(dash, "veh_dash")
	dash.draw.connect(_dash_draw)
	# abastecer: a pé (perto do botão de entrar) e dentro do veículo (perto do trocar de banco)
	b_fuel = hud._ibtn(self, "fuel", 74.0)
	hud._corner(b_fuel, 1, 0.5, Vector2(-450, -310))         # em cima da lista do chão, ao lado do pneu
	hud.lay(b_fuel, "fuel")
	hud.tb(b_fuel, {"down": func(): player.use_item("galao")})
	b_vfuel = hud._ibtn(self, "fuel", 74.0)
	hud._corner(b_vfuel, 0, 1, Vector2(362, -317))         # do lado do painel
	hud.lay(b_vfuel, "veh_fuel")
	hud.tb(b_vfuel, {"down": func(): player.use_item("galao")})
	b_pneu = hud._ibtn(self, "pneu", 74.0)
	hud._corner(b_pneu, 1, 0.5, Vector2(-530, -310))
	hud.lay(b_pneu, "pneu")
	hud.tb(b_pneu, {"down": func(): player.use_item("pneu")})
	b_act = hud._ibtn(self, "car", 72.0)
	hud._corner(b_act, 1, 0.5, Vector2(-369, -217))          # coluna de ações: entrar e, embaixo, passageiro
	hud.lay(b_act, "car")
	hud.tb(b_act, {"down": func(): vehicles.act()})
	b_pas = hud._ibtn(self, "seat", 64.0)
	hud._corner(b_pas, 1, 0.5, Vector2(-365, -138))
	hud.lay(b_pas, "seat_in")
	hud.tb(b_pas, {"down": func(): vehicles.enter(vehicles.near_pas)})
	b_seat = hud._ibtn(self, "swap", 74.0)
	hud._corner(b_seat, 1, 0, Vector2(-306, 162))           # à esquerda do minimapa (sem tampar o mapa)
	hud.lay(b_seat, "veh_seat")
	hud.tb(b_seat, {"down": func(): vehicles.swap_seat()})
	b_out = hud._ibtn(self, "veh_exit", 74.0)
	hud._corner(b_out, 1, 0, Vector2(-306, 78))
	hud.lay(b_out, "veh_out")
	hud.tb(b_out, {"down": func(): vehicles.get_out()})
	# armas nos veículos: carro (pôr o corpo para fora da janela / voltar) no lugar do entrar como passageiro e
	# helicóptero (abrir / fechar a porta do banco de trás) no lugar do botão de porta; cada par mostra um de cada vez
	# e anda junto com a peça no Editar HUD
	b_vout = hud._ibtn(self, "lean_right", 64.0)
	hud._corner(b_vout, 1, 0.5, Vector2(-365, -138))
	hud.lay(b_vout, "seat_in", true)
	hud.tb(b_vout, {"down": func(): player.set_veh_out(true)})
	b_vin = hud._ibtn(self, "sit", 64.0)
	hud._corner(b_vin, 1, 0.5, Vector2(-365, -138))
	hud.lay(b_vin, "seat_in", true)
	hud.tb(b_vin, {"down": func(): player.set_veh_out(false)})
	b_vopen = hud._ibtn(self, "door_open", 64.0)
	hud._corner(b_vopen, 1, 0.5, Vector2(-365, -67))
	hud.lay(b_vopen, "door", true)
	hud.tb(b_vopen, {"down": func(): player.set_veh_door(true)})
	b_vshut = hud._ibtn(self, "door_close", 64.0)
	hud._corner(b_vshut, 1, 0.5, Vector2(-365, -67))
	hud.lay(b_vshut, "door", true)
	hud.tb(b_vshut, {"down": func(): player.set_veh_door(false)})
	for b in [b_vout, b_vin, b_vopen, b_vshut]:
		(b as Control).visible = false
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
	hud.pedal(b_gas, Vector2(100, 150))
	hud._corner(b_gas, 1, 1, Vector2(-150, -250))
	hud.lay(b_gas, "gas")
	hud.tb(b_gas, {"down": func(): _vset("gas", 1.0), "up": func(): _vset("gas", 0.0)})
	b_rev = hud._ibtn(self, "reverse", 86.0)
	hud.pedal(b_rev, Vector2(150, 100))
	hud._corner(b_rev, 1, 1, Vector2(-330, -180))
	hud.lay(b_rev, "rev")
	hud.tb(b_rev, {"down": func(): _vset("rev", 1.0), "up": func(): _vset("rev", 0.0)})
	b_brake = hud._ibtn(self, "brake", 104.0)
	hud._corner(b_brake, 1, 1, Vector2(-300, -330))
	hud.lay(b_brake, "brake")
	hud.tb(b_brake, {"down": func(): _vset("brk", 1.0), "up": func(): _vset("brk", 0.0)})
	# moto: empinar (segurando), em cima do acelerador
	b_wheelie = hud._ibtn(self, "wheelie", 86.0)
	hud._corner(b_wheelie, 1, 1, Vector2(-145, -342))       # entre a olhadinha e o acelerador, sem encostar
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

var _dt := 0.0
func _process_dz(dt: float) -> void:
	_dt = dt
	if player == null or vehicles == null:
		return
	var v = player.veh
	var drv: bool = v != null and player.veh_seat == 0 and v.rdrv == ""
	# mapa grande aberto: estes botões somem (ficariam por cima dele; os toques são só do mapa). Mapa ou mochila aberta:
	# quem dirige fica sem os comandos e o que estava apertado é solto (o veículo não acelera nem vira sozinho)
	var modal: bool = hud.modal != null and hud.modal.visible
	var bag: bool = hud.combat != null and hud.combat.bag_panel.is_open()
	visible = not modal
	if modal:
		_solta_toques()
	if drv and (modal or bag):
		_drive_off(v)
		drv = false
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
	# armas nos veículos: carro (passageiro) pôr o corpo para fora (só com alguma arma) / voltar; helicóptero (banco de
	# trás) abrir / fechar a porta. Com a mochila aberta somem (ficam embaixo do painel)
	var lean: bool = v != null and not bag and player.veh_can_lean_out()
	b_vin.visible = lean and player.veh_out
	b_vout.visible = lean and not player.veh_out and _tem_arma()
	var door: bool = v != null and not bag and player.veh_door_seat()
	b_vopen.visible = door and not player.veh_door
	b_vshut.visible = door and player.veh_door
	if b_vshut.visible:
		# pino da granada puxado: só fecha depois de jogar (player.set_veh_door); o botão fica apagado
		b_vshut.self_modulate.a = 0.4 if player.gun != null and player.gun.cook_t >= 0.0 else 1.0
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
	# galão: tem na mochila e um veículo para abastecer (checa 10x por segundo)
	_fuel_t -= _dt
	if _fuel_t <= 0.0:
		_fuel_t = 0.1
		_fuel_on = player.using == "" and player.inv.count("galao") > 0 and vehicles.fuel_target() != null
		_pneu_on = player.using == "" and player.inv.count("pneu") > 0 and not vehicles.tire_target().is_empty()
	b_fuel.visible = _fuel_on and v == null
	b_vfuel.visible = _fuel_on and v != null
	b_pneu.visible = _pneu_on and v == null
	# painel: velocidade, combustível e lataria de quem está dentro (motorista ou passageiro)
	dash.visible = v != null and not v.dead
	if dash.visible:
		_kmh = lerpf(_kmh, float(v.speed()) * 3.6, minf(1.0, _dt * 8.0))
		dash.queue_redraw()
	else:
		_kmh = 0.0
	for par2 in hud._bag_esc:               # mochila aberta: os botões de baixo dela continuam escondidos (como no hud.gd)
		if is_instance_valid(par2[0]):
			(par2[0] as Control).visible = false

## tem alguma arma nos três lugares (pôr o corpo para fora da janela só serve para atirar)
func _tem_arma() -> bool:
	for i in 3:
		if player.inv.slots[i] != null:
			return true
	return false

## mapa grande aberto: os toques são só dele (o hud.gd descarta até o soltar); o dedo que estava num botão daqui é
## esquecido, senão o botão continuava aceso (apertado) depois de fechar o mapa
func _solta_toques() -> void:
	for k in hud._touch.keys():
		var c = ((hud._touch[k] as Dictionary).get("e", {}) as Dictionary).get("c")
		if c is Control and is_instance_valid(c) and (c as Control).get_parent() == self:
			hud._touch.erase(k)
			hud._hold(c, false)

## mochila ou mapa grande aberto: solta os pedais, a direção e o analógico de quem dirige
func _drive_off(v) -> void:
	_l = 0.0
	_r = 0.0
	for k in ["gas", "brk", "rev", "wheelie", "up_in"]:
		if v.get(k) != null:
			v.set(k, 0.0)
	if v.get("steer_in") != null:
		v.steer_in = 0.0
	if v.get("stick") != null:
		v.stick = Vector2.ZERO

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("hud", t0)

# ---------------- painel do veículo ----------------
const DASH_W := 300.0
const DASH_H := 76.0
const AMBER := Color(1.0, 0.7, 0.18)
const LOW := Color(0.96, 0.26, 0.2)
const VICON := {"buggy": "car", "moto": "moto", "heli": "heli", "glider": "ultralight"}

func _dash_draw() -> void:
	var v = player.veh
	if v == null:
		return
	draw_dash(dash, Rect2(Vector2.ZERO, dash.size), _kmh, float(v.fuel) / 100.0, float(v.hp) / float(v.HP),
		_tex.get(VICON.get(v.KIND, "car")), _tex.fuel, Time.get_ticks_msec() / 1000.0)

## o painel (desenho próprio do jogo): placa escura com o canto chanfrado; à esquerda a velocidade grande (km/h);
## à direita o combustível em 10 gomos (âmbar; na reserva fica vermelho piscando) e a lataria numa barra (branca,
## amarela quando amassada, vermelha piscando perto de explodir), cada um com o ícone e a porcentagem.
## O editor do HUD usa o mesmo desenho com números de exemplo
static func draw_dash(ci: CanvasItem, r: Rect2, kmh: float, fuel: float, body: float, vtex: Texture2D, ftex: Texture2D, t: float) -> void:
	var big: Font = Game.font_title if Game.font_title else ThemeDB.fallback_font
	var small: Font = Game.font_body if Game.font_body else ThemeDB.fallback_font
	var p := r.position
	var w := r.size.x
	var h := r.size.y
	var bg := PackedVector2Array([p + Vector2(16, 0), p + Vector2(w, 0), p + Vector2(w, h - 16), p + Vector2(w - 16, h), p + Vector2(0, h), p + Vector2(0, 16)])
	ci.draw_colored_polygon(bg, Color(0.035, 0.045, 0.06, 0.6))
	var edge := bg.duplicate()
	edge.append(bg[0])
	ci.draw_polyline(edge, Color(1, 1, 1, 0.2), 1.5, true)
	# velocidade
	ci.draw_string(big, p + Vector2(6, 47), str(int(round(maxf(kmh, 0.0)))), HORIZONTAL_ALIGNMENT_CENTER, 96, 42, Color(1, 1, 1, 0.97))
	ci.draw_string(small, p + Vector2(6, 66), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color(1, 1, 1, 0.55))
	ci.draw_line(p + Vector2(108, 12), p + Vector2(108, h - 12), Color(1, 1, 1, 0.16), 1.5)
	var blink := 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 9.0))
	var x0 := p.x + 148.0
	var bw := w - 148.0 - 50.0
	# combustível: 10 gomos
	var fk := clampf(fuel, 0.0, 1.0)
	var fc := AMBER if fk > 0.2 else Color(LOW.r, LOW.g, LOW.b, blink)
	if ftex:
		ci.draw_texture_rect(ftex, Rect2(p.x + 116, p.y + 10, 24, 24), false, Color(fc.r, fc.g, fc.b, 0.95 if fk > 0.2 else blink))
	var gap := 3.0
	var sw := (bw - gap * 9.0) / 10.0
	for i in 10:
		var sx := x0 + i * (sw + gap)
		var sr := Rect2(sx, p.y + 16, sw, 12)
		ci.draw_rect(sr, Color(1, 1, 1, 0.12))
		var part := clampf(fk * 10.0 - i, 0.0, 1.0)
		if part > 0.0:
			ci.draw_rect(Rect2(sx, p.y + 16, sw * part, 12), fc)
	ci.draw_string(small, Vector2(p.x + w - 46, p.y + 28), "%d%%" % int(ceil(fk * 100.0 - 0.001)), HORIZONTAL_ALIGNMENT_RIGHT, 40, 14, Color(1, 1, 1, 0.85))
	# lataria
	var bk := clampf(body, 0.0, 1.0)
	var bc := Color(0.92, 0.95, 1.0) if bk > 0.6 else (Color(1.0, 0.79, 0.2) if bk > 0.3 else Color(LOW.r, LOW.g, LOW.b, blink))
	if vtex:
		ci.draw_texture_rect(vtex, Rect2(p.x + 114, p.y + 40, 28, 28), false, Color(bc.r, bc.g, bc.b, 0.95 if bk > 0.3 else blink))
	ci.draw_rect(Rect2(x0, p.y + 49, bw, 10), Color(1, 1, 1, 0.12))
	ci.draw_rect(Rect2(x0, p.y + 49, bw * bk, 10), bc)
	ci.draw_string(small, Vector2(p.x + w - 46, p.y + 60), "%d%%" % int(ceil(bk * 100.0 - 0.001)), HORIZONTAL_ALIGNMENT_RIGHT, 40, 14, Color(1, 1, 1, 0.85))
