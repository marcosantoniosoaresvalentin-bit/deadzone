## Controles de toque (analógico à esquerda, arrastar à direita para mirar, botões). O FPS fica no Overlay.
## O analógico só faz andar. Em cima dele fica o botão de correr (parte do analógico): arrastando o dedo
## até ele, a corrida trava e o personagem corre para onde a câmera olha, mesmo soltando o dedo; tocar no
## analógico de novo (ou agachar/deitar) destrava.
## Todos os botões são só ícones desenhados (sem nomes), como nos jogos de battle royale: pular, agachar,
## deitar, saltar do avião, abrir o paraquedas e sair. No canto de cima à esquerda fica o mapa (minimap.gd). No avião só aparece o de saltar; em queda
## livre, o de abrir o paraquedas; agachado/deitado o botão daquela postura fica aceso.
## Os botões funcionam com vários dedos ao mesmo tempo (andar com o analógico e atirar/pular/pegar loot).
class_name DZHud
extends CanvasLayer

const HL := preload("res://scripts/hud_layout.gd")

var player: DZPlayer
var main: Node
var b_jump: Button
var b_run: Button             # corrida (modo Manual)
var b_crouch: Button
var b_prone: Button
var b_lean_l: Button               # inclinar para os lados (espiar da quina, player.lean)
var b_lean_r: Button
var b_swim_up: Button         # natação: subir / mergulhar (segurar)
var b_swim_dn: Button
var b_leap: Button
var b_chute: Button
var alt_ui: Control         # altímetro na queda (queda livre, paraquedas, asa): altura do chão e velocidade
var _alt_m := -1            # altura mostrada (m)
var _alt_v := -1            # velocidade mostrada (km/h)
var _alt_t := 0.0           # próxima olhada no chão embaixo
var _alt_gy := 0.0          # altura do chão embaixo (y do mundo)
var b_eye: Button            # olhadinha: segura e arrasta para os lados (só a câmera vira)
var _eye_p0 := Vector2.INF
var _eye_y0 := 0.0
var b_exit: Button
var b_settings: Button
var settings_layer: CanvasLayer   # configurações abertas na partida: os toques são só delas
var _fps0 := []
var _lit := {}
var _held := {}               # botão com um dedo em cima (fica amarelo enquanto segura)
var _tb: Array = []           # botões de toque (funcionam com vários dedos ao mesmo tempo)
var _touch := {}              # dedo -> {"e": botão, "p0": onde começou}
var combat: Control           # HUD de combate (armas, mochila, curas, chão)
var drive: Control            # botões dos veículos (entrar, dirigir, pilotar, corda)
var minimap: Control          # minimapa, parceiros numerados e mapa grande com marcação
var zonas: Control            # avisos da zona azul e da zona vermelha (zonas_hud.gd)
var modal: Control            # mapa grande aberto: os toques são só dele
var last_up := Vector2(-1, -1)
var ui_block := false         # mochila aberta: toque fora dos botões não anda nem gira a câmera
var stick_base: Control
var stick_knob: Control
var lock_btn: Control         # botão de correr do analógico
var _lock_show := 0.0
var _push_up := 0.0
var _lock_k := -2.0           # o que o botão de correr mostra (-1 = correndo travado, senão _push_up); -2 = nada ainda
var _stick_id := -1
var _stick_c := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
var _look_tiro := false       # o dedo que gira a câmera começou no botão de atirar
var _lay: Array = []          # botões do Editar HUD: [chave, nó, distância do canto da peça, lugar padrão]
const R := 70.0
const LOCK_UP := 150.0        # do centro do analógico até o botão de correr
const LOCK_R := 38.0

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.modulate.a = [1.0, 0.78, 0.55][clampi(int(Game.settings.get("btn_alpha", 0)), 0, 2)]   # transparência dos botões
	# canto de cima à direita: minimapa (minimap.gd) e, à esquerda dele, configurações e sair
	# (na ilha de espera não tem minimapa: os dois vão para o canto e sair = sair da fila)
	var isl: bool = main != null and main.get("island") == true
	b_settings = _ibtn(root, "settings", 52.0)
	_corner(b_settings, 1, 0, Vector2(-72 if isl else -288, 14))
	lay(b_settings, "settings")
	tb(b_settings, {"tap": open_settings})
	b_exit = _ibtn(root, "exit", 52.0)
	_corner(b_exit, 1, 0, Vector2(-134 if isl else -350, 14))
	lay(b_exit, "exit")
	# na Ranqueada, sair vivo conta como abandono: main.sair_pedido() pergunta antes (fora dela sai direto, como sempre)
	tb(b_exit, {"tap": func():
		if isl:
			main.call("leave")
		elif main.has_method("sair_pedido"):
			main.call("sair_pedido")
		else:
			Game.go_lobby()})
	_move_fps(true)
	stick_base = _circle(root, R * 2, Color(1, 1, 1, 0.12))
	stick_knob = _circle(root, 56, Color(1, 1, 1, 0.35))
	stick_base.visible = false
	stick_knob.visible = false
	lock_btn = Control.new()
	lock_btn.size = Vector2(LOCK_R * 2.0 + 8.0, LOCK_R * 2.0 + 40.0)
	lock_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_btn.visible = false
	lock_btn.draw.connect(_draw_lock)
	root.add_child(lock_btn)
	# corrida no modo Manual: botão separado do analógico
	b_run = _ibtn(root, "run", 84.0)
	_corner(b_run, 0, 1, Vector2(40, -318))
	lay(b_run, "run")
	tb(b_run, {"down": func(): player.set_sprint(not player.sprint)})
	b_run.visible = false
	b_jump = _ibtn(root, "jump", 108.0)
	_corner(b_jump, 1, 1, Vector2(-146, -160))
	lay(b_jump, "jump")
	tb(b_jump, {"down": func(): player.jump()})
	b_crouch = _ibtn(root, "crouch", 82.0)
	_corner(b_crouch, 1, 1, Vector2(-262, -112))
	lay(b_crouch, "crouch")
	tb(b_crouch, {"down": _crouch_down, "up": _crouch_up})
	# natação: segurar para subir (lugar do pulo) e para mergulhar (lugar do agachar)
	b_swim_up = _ibtn(root, "swim_up", 108.0)
	_corner(b_swim_up, 1, 1, Vector2(-146, -160))
	lay(b_swim_up, "jump", true)
	tb(b_swim_up, {"down": func(): _swim_hold(true, true), "up": func(): _swim_hold(true, false)})
	b_swim_dn = _ibtn(root, "swim_down", 96.0)
	_corner(b_swim_dn, 1, 1, Vector2(-268, -118))
	lay(b_swim_dn, "crouch", true)
	tb(b_swim_dn, {"down": func(): _swim_hold(false, true), "up": func(): _swim_hold(false, false)})
	b_swim_up.visible = false
	b_swim_dn.visible = false
	b_prone = _ibtn(root, "prone", 82.0)
	_corner(b_prone, 1, 1, Vector2(-236, -214))
	lay(b_prone, "prone")
	tb(b_prone, {"down": func(): player.toggle_prone()})
	# inclinar: no lado esquerdo, embaixo da lista da equipe (perto do polegar que anda)
	b_lean_l = _ibtn(root, "lean_left", 70.0)
	_corner(b_lean_l, 0, 0.5, Vector2(40, -124))
	lay(b_lean_l, "lean_l")
	tb(b_lean_l, {"down": func(): _lean_btn(-1, true), "up": func(): _lean_btn(-1, false)})
	b_lean_r = _ibtn(root, "lean_right", 70.0)
	_corner(b_lean_r, 0, 0.5, Vector2(128, -124))
	lay(b_lean_r, "lean_r")
	tb(b_lean_r, {"down": func(): _lean_btn(1, true), "up": func(): _lean_btn(1, false)})
	# no avião e em queda livre o botão grande vira saltar / abrir o paraquedas
	b_leap = _ibtn(root, "leap", 118.0)
	_corner(b_leap, 1, 1, Vector2(-156, -170))
	lay(b_leap, "jump", true)
	tb(b_leap, {"down": func(): player.leap()})
	b_chute = _ibtn(root, "chute", 118.0)
	_corner(b_chute, 1, 1, Vector2(-156, -170))
	lay(b_chute, "jump", true)
	tb(b_chute, {"down": func(): player.open_chute()})
	# altímetro: embaixo do minimapa, alinhado com a beira esquerda dele, ao lado da olhadinha (não recebe toques)
	alt_ui = Control.new()
	alt_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alt_ui.size = Vector2(72, 236)
	alt_ui.visible = false
	root.add_child(alt_ui)
	_corner(alt_ui, 1, 0, Vector2(-226, 262))
	alt_ui.draw.connect(_alt_draw)
	b_eye = _ibtn(root, "eye", 74.0)
	_corner(b_eye, 1, 0, Vector2(-120, 300))
	lay(b_eye, "eye")
	tb(b_eye, {"down": func():
		_eye_p0 = Vector2.INF
		player.free_on = true,
		"drag": func(p: Vector2):
		if _eye_p0 == Vector2.INF:
			_eye_p0 = p
			_eye_y0 = player.free_yaw
		player.free_yaw = clampf(_eye_y0 - (p.x - _eye_p0.x) * 0.0075, -DZPlayer.FREE_MAX, DZPlayer.FREE_MAX),
		"up": func(): player.free_on = false})
	# armas, mochila, curas e o que está no chão
	if player.gun:
		combat = load("res://scripts/hud_combat.gd").new()
		root.add_child(combat)
		combat.call("setup", player, self)
	if main and main.get("training") != true and not isl:
		minimap = load("res://scripts/minimap.gd").new()
		root.add_child(minimap)
		minimap.call("setup", player, main, self)
		# avisos da zona azul e da zona vermelha (só onde elas existem: Clássico e Ranqueada)
		if main.get("azul") != null or main.get("bomba") != null:
			zonas = load("res://scripts/zonas_hud.gd").new()
			root.add_child(zonas)
			zonas.call("setup", main, player)
	if main and main.get("vehicles") != null:
		drive = load("res://scripts/hud_drive.gd").new()
		root.add_child(drive)
		drive.call("setup", player, self, main.vehicles)
	add_to_group("dz_hud")
	apply_layout()

## botão do Editar HUD (hud_layout.gd): vai para o lugar salvo e fica com a visibilidade escolhida.
## member: botão que anda junto com a peça (o X da sniper em cima do atirar, subir/descer da natação no lugar do
## pular/agachar, saltar e paraquedas no do pular, as três armas, a cura e a granada com a setinha)
func lay(c: Control, key: String, member := false) -> void:
	var dd := Vector2.ZERO
	if member:
		var it: Array = HL.ITEMS[key]
		dd = Vector2(c.offset_left - float(it[4]), c.offset_top - float(it[5]))
	_lay.append([key, c, dd, [c.anchor_left, c.anchor_top, c.offset_left, c.offset_top]])

## põe cada botão no lugar, com a visibilidade e o tamanho do Editar HUD (sem nada salvo: o padrão do jogo).
## Chamado ao montar o HUD e ao salvar o editor (até no meio da partida). Tamanho: a peça inteira cresce em volta
## do meio dela (o pivô de cada parte da peça é o meio da peça), então as partes de uma peça (as 3 armas, a setinha
## e o quadrado da cura) continuam juntas; o toque acompanha (get_global_rect já vem com a escala)
func apply_layout() -> void:
	var L: Dictionary = Game.settings.get("hud", {}) if Game.settings.get("hud", {}) is Dictionary else {}
	for it in _lay:
		var c: Control = it[1]
		if not is_instance_valid(c):
			continue
		var key: String = it[0]
		var e := HL.entry(key, L)
		if e.has("x"):
			_corner(c, float(e.ax), float(e.ay), Vector2(float(e.x), float(e.y)) + (it[2] as Vector2))
		else:
			var d: Array = it[3]
			_corner(c, d[0], d[1], Vector2(d[2], d[3]))
		c.modulate.a = HL.alpha(key, L)
		var sc := HL.scale_of(key, L)
		var it8: Array = HL.ITEMS[key]
		c.pivot_offset = Vector2(float(it8[6]), float(it8[7])) * 0.5 - (it[2] as Vector2)
		c.scale = Vector2(sc, sc)
		if c.has_meta("ox"):
			c.remove_meta("ox")          # o lugar de antes de abrir a mochila (bag_layout) mudou
	if minimap:
		minimap.call("relayout", L)
	if combat and combat.get("bag_panel") != null and combat.bag_panel.is_open():
		bag_layout(true)

## botão de toque: o Godot só aperta botões com o primeiro dedo, então os toques são tratados aqui
## (dá para atirar ou pular segurando o analógico). opts: "down" (ao encostar), "up" (ao soltar),
## "tap" (soltou sem arrastar), "look" (arrastar em cima dele também gira a câmera, como no botão de atirar),
## "down_at"/"up_at" (com o lugar do dedo) e "drag" (o dedo andando: barras de volume, mochila)
func tb(c: Control, opts: Dictionary) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := opts.duplicate()
	e["c"] = c
	_tb.append(e)

## tira um botão de toque que vai sumir (painel refeito, como o do líder do salto)
func untb(c: Control) -> void:
	for i in range(_tb.size() - 1, -1, -1):
		if (_tb[i] as Dictionary).c == c:
			_tb.remove_at(i)
	for k in _touch.keys():
		if ((_touch[k] as Dictionary).e as Dictionary).get("c") == c:
			_touch.erase(k)
	_held.erase(c)

## o que está embaixo do dedo: menus abertos por cima de tudo ("prio": o da voz), depois os botões do combate e as
## listas, depois os botões de sempre
func _hit(pos: Vector2) -> Dictionary:
	var rp := _hit_tb(pos, true)
	if not rp.is_empty():
		return rp
	if combat:
		var r: Dictionary = combat.call("hit", pos)
		if not r.is_empty():
			return r
	return _hit_tb(pos, false)

func _hit_tb(pos: Vector2, prio: bool) -> Dictionary:
	for i in range(_tb.size() - 1, -1, -1):
		var e: Dictionary = _tb[i]
		if bool(e.get("prio", false)) != prio:
			continue
		var c: Control = e.c
		if not c.is_visible_in_tree():
			continue
		var rc := c.get_global_rect()
		if c.has_meta("round"):
			if pos.distance_to(rc.get_center()) <= rc.size.x * 0.5 + 8.0:
				return e
		elif rc.grow(4.0).has_point(pos):
			return e
	return {}

func _hold(c: Control, on: bool) -> void:
	if on:
		_held[c] = true
	else:
		_held.erase(c)
	_vis(c)

## prende o botão num canto da tela (ax/ay: 0 = esquerda/topo, 1 = direita/baixo), a "pos" conta a partir do canto
## configurações (a mesma tela do lobby) por cima da partida; o jogo continua rodando por trás
func open_settings() -> void:
	if is_instance_valid(settings_layer):
		return
	release_all()
	settings_layer = load("res://scripts/settings_screen.gd").new()
	get_parent().add_child(settings_layer)

## solta tudo o que estava apertado (andar, olhar, atirar): o jogador fica parado
func _swim_hold(up: bool, on: bool) -> void:
	if player.swim == null:
		return
	if up:
		player.swim.up_held = on
	else:
		player.swim.down_held = on

func release_all() -> void:
	if player and player.swim:
		player.swim.up_held = false
		player.swim.down_held = false
	_touch.clear()
	_held.clear()
	_stick_id = -1
	_look_id = -1
	player.move_in = Vector2.ZERO
	stick_base.visible = false
	stick_knob.visible = false
	if combat:
		combat.get("gun").trigger = false

## marcador de FPS: na partida vai para o lado dos botões de cima (o meio é da bússola); volta ao sair
func _move_fps(on: bool) -> void:
	var ov := get_tree().root.get_node_or_null("Overlay")
	if ov == null or ov.get("pill") == null:
		return
	var pl: Control = ov.pill
	if on:
		_fps0 = [pl.anchor_left, pl.anchor_right, pl.offset_left, pl.offset_right]
		pl.anchor_left = 1.0
		pl.anchor_right = 1.0
		pl.offset_left = -488.0
		pl.offset_right = -364.0
	elif _fps0.size() == 4:
		pl.anchor_left = _fps0[0]
		pl.anchor_right = _fps0[1]
		pl.offset_left = _fps0[2]
		pl.offset_right = _fps0[3]

func _exit_tree() -> void:
	_move_fps(false)

## mochila aberta: os botões do canto direito (atirar, mirar, recarregar, pular, agachar...) vão para
## a esquerda do painel, para dar para lutar e andar com ela aberta; ao fechar voltam para o lugar
var _bag_esc: Array = []

func bag_layout(on: bool) -> void:
	var vs := get_viewport().get_visible_rect().size
	var pw := minf(720.0, vs.x - 500.0)
	var dx := 128.0 - pw if on else 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for par in [self, combat]:
		if par == null:
			continue
		for ch in (par as Node).get_children():
			var c := ch as Control
			if c == null or c.anchor_left != 1.0 or c.anchor_top < 0.5 or c == combat.get("pick_box"):
				continue
			if not c.has_meta("ox"):
				c.set_meta("ox", Vector2(c.offset_left, c.offset_right))
			var o: Vector2 = c.get_meta("ox")
			tw.tween_property(c, "offset_left", o.x + dx, 0.22)
			tw.tween_property(c, "offset_right", o.y + dx, 0.22)
	# os botões que ficariam embaixo do painel da mochila (pular, agachar, deitar, olhar...) somem enquanto
	# ela está aberta: não aparecem por trás da lista nem pegam o toque que era do painel
	for par2 in _bag_esc:
		if is_instance_valid(par2[0]):
			(par2[0] as Control).visible = bool(par2[1])      # volta como estava (os do dia a dia se acertam no quadro seguinte)
	_bag_esc.clear()
	if on:
		var area := Rect2(vs.x - 12.0 - pw, 58.0, pw, vs.y - 68.0)
		for e in _tb:
			var c2 = (e as Dictionary).get("c")
			if c2 is Control and is_instance_valid(c2) and not (c2 as Control).has_meta("ox") and (c2 as Control).get_global_rect().intersects(area):
				_bag_esc.append([c2, (c2 as Control).visible])
				(c2 as Control).visible = false

## altímetro: olha o chão embaixo a cada 0,15 s; redesenha só quando a altura ou a velocidade mostrada muda
func _alt_tick(dt: float, on: bool) -> void:
	if on != alt_ui.visible:
		alt_ui.visible = on
		_alt_t = 0.0
		_alt_m = -1
	if not on:
		return
	_alt_place()
	var pp: Vector3 = player.global_position
	_alt_t -= dt
	if _alt_t <= 0.0:
		_alt_t = 0.15
		var q := PhysicsRayQueryParameters3D.create(pp, pp - Vector3(0, 3000, 0))
		q.exclude = [player.get_rid()]
		var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
		_alt_gy = maxf((hit.position as Vector3).y, 0.0) if not hit.is_empty() else 0.0
	var m := maxi(0, int(pp.y - _alt_gy))
	var v := int(round((player.velocity as Vector3).length() * 3.6))
	if m != _alt_m or v != _alt_v:
		_alt_m = m
		_alt_v = v
		alt_ui.queue_redraw()

## altímetro embaixo do minimapa (depois do relógio da zona), alinhado com a beira esquerda dele; com o mapa em
## outro lugar ou maior (Editar HUD), vai junto; sem espaço embaixo, fica do lado do mapa
func _alt_place() -> void:
	if minimap == null or not minimap.has_method("mini_rect"):
		return
	var vs := get_viewport().get_visible_rect().size
	var r: Rect2 = minimap.mini_rect()
	var sz := alt_ui.size
	var p := Vector2(r.position.x, r.end.y + 40.0)
	if p.y + sz.y > vs.y - 8.0:
		p = Vector2(r.position.x - sz.x - 12.0, r.position.y)
		if p.x < 8.0:
			p.x = r.end.x + 12.0
	p = p.clamp(Vector2(4.0, 4.0), (vs - sz - Vector2(4.0, 4.0)).max(Vector2(4.0, 4.0)))
	if not alt_ui.position.is_equal_approx(p):
		alt_ui.position = p

## o altímetro (no estilo do painel do veículo): placa escura chanfrada; em cima a altura do chão em metros;
## no meio a régua (chão embaixo, a altura do avião em cima) com a marca âmbar onde o paraquedas abre sozinho
## e a setinha amarela da altura; embaixo a velocidade da queda
func _alt_draw() -> void:
	var ci := alt_ui
	var big: Font = Game.font_title if Game.font_title else ThemeDB.fallback_font
	var small: Font = Game.font_body if Game.font_body else ThemeDB.fallback_font
	var w := ci.size.x
	var h := ci.size.y
	var bg := PackedVector2Array([Vector2(14, 0), Vector2(w, 0), Vector2(w, h - 14), Vector2(w - 14, h), Vector2(0, h), Vector2(0, 14)])
	ci.draw_colored_polygon(bg, Color(0.035, 0.045, 0.06, 0.6))
	var edge := bg.duplicate()
	edge.append(bg[0])
	ci.draw_polyline(edge, Color(1, 1, 1, 0.2), 1.5, true)
	# altura
	ci.draw_string(big, Vector2(0, 31), str(maxi(_alt_m, 0)), HORIZONTAL_ALIGNMENT_CENTER, w, 25, Color(1, 1, 1, 0.97))
	ci.draw_string(small, Vector2(0, 46), "m", HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(1, 1, 1, 0.55))
	# régua
	var top := maxf(700.0, float(_alt_m))
	var y0 := 60.0
	var y1 := h - 58.0
	var tx := w * 0.5 - 6.0
	ci.draw_rect(Rect2(tx - 2.0, y0, 4.0, y1 - y0), Color(1, 1, 1, 0.14))
	for i in range(0, int(top) + 1, 100):
		var ty := lerpf(y1, y0, float(i) / top)
		ci.draw_line(Vector2(tx - 9.0, ty), Vector2(tx - 4.0, ty), Color(1, 1, 1, 0.4), 1.0)
	var my := lerpf(y1, y0, clampf(float(_alt_m) / top, 0.0, 1.0))
	ci.draw_rect(Rect2(tx - 2.0, my, 4.0, y1 - my), Color(1, 1, 1, 0.85))
	var cy := lerpf(y1, y0, DZPlayer.CHUTE_AT / top)
	ci.draw_line(Vector2(tx - 9.0, cy), Vector2(tx + 9.0, cy), Color(1.0, 0.7, 0.18, 0.95), 2.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(tx + 5.0, my), Vector2(tx + 17.0, my - 7.0), Vector2(tx + 17.0, my + 7.0)]), DZUI.YEL)
	# velocidade
	ci.draw_line(Vector2(10, h - 47), Vector2(w - 10, h - 47), Color(1, 1, 1, 0.16), 1.5)
	ci.draw_string(big, Vector2(0, h - 20), str(maxi(_alt_v, 0)), HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(1, 1, 1, 0.97))
	ci.draw_string(small, Vector2(0, h - 6), "km/h", HORIZONTAL_ALIGNMENT_CENTER, w, 11, Color(1, 1, 1, 0.55))

func _corner(c: Control, ax: float, ay: float, pos: Vector2) -> void:
	var sz := c.size
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + sz.x
	c.offset_bottom = pos.y + sz.y

## botão redondo só com o ícone (desenho branco); apertado fica amarelo com o ícone escuro
func _ibtn(parent: Control, icon: String, d: float) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(d, d)
	b.icon = load("res://assets/icons/hud/%s.svg" % icon)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.11, 0.5)
	sb.border_color = Color(1, 1, 1, 0.42)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(d))
	sb.set_content_margin_all(d * 0.2)
	sb.anti_aliasing = true
	var sp: StyleBoxFlat = sb.duplicate()
	sp.bg_color = Color(1.0, 0.79, 0.2, 0.9)
	sp.border_color = Color(1, 1, 1, 0.9)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("focus", sb)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("hover_pressed", sp)
	b.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.95))
	b.add_theme_color_override("icon_hover_color", Color(1, 1, 1, 0.95))
	b.add_theme_color_override("icon_pressed_color", Color(0.1, 0.09, 0.06))
	b.add_theme_color_override("icon_hover_pressed_color", Color(0.1, 0.09, 0.06))
	b.set_meta("sb", sb)
	b.set_meta("sp", sp)
	b.set_meta("round", true)
	parent.add_child(b)
	return b

## ícone de um botão do HUD (assets/icons/hud/*.svg, desenho branco)
static func ico_tex(name: String) -> Texture2D:
	return load("res://assets/icons/hud/%s.svg" % name)

## troca o desenho de um botão (o estilo continua o mesmo)
func ico(b: Button, name: String) -> void:
	b.icon = ico_tex(name)

## pedal do veículo (acelerador, ré): o mesmo botão escuro com o ícone, mas retangular com os cantos redondos
func pedal(b: Button, sz: Vector2) -> void:
	var c := b.position + b.size * 0.5
	b.size = sz
	b.position = c - sz * 0.5
	b.remove_meta("round")
	var m := minf(sz.x, sz.y)
	for k in ["sb", "sp"]:
		var st: StyleBoxFlat = b.get_meta(k)
		st.set_corner_radius_all(int(m * 0.24))
		st.set_content_margin_all(m * 0.2)

## botão aceso (postura ativa, mira ligada): fica amarelo como se estivesse apertado
func _light(b: Control, on: bool) -> void:
	if bool(_lit.get(b, false)) == on:
		return
	_lit[b] = on
	_vis(b)

## amarelo = aceso ou com o dedo em cima
func _vis(c: Control) -> void:
	if not is_instance_valid(c) or not c.has_meta("sb"):
		return
	var on: bool = bool(_lit.get(c, false)) or _held.has(c)
	if bool(c.get_meta("shown", false)) == on and c.has_meta("shown"):
		return
	c.set_meta("shown", on)
	var st: StyleBox = c.get_meta("sp") if on else c.get_meta("sb")
	c.add_theme_stylebox_override("normal", st)
	c.add_theme_stylebox_override("hover", st)
	if c is Button:
		var ic := Color(0.1, 0.09, 0.06) if on else Color(1, 1, 1, 0.95)
		c.add_theme_color_override("icon_normal_color", ic)
		c.add_theme_color_override("icon_hover_color", ic)

func _circle(parent: Control, d: float, c: Color) -> Panel:
	var p := Panel.new()
	p.size = Vector2(d, d)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(d))
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

func _input(e: InputEvent) -> void:
	if modal != null and modal.visible:
		return
	if is_instance_valid(settings_layer):
		return
	var half := get_viewport().get_visible_rect().size.x * 0.5
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			var hb := _hit(t.position)
			if not hb.is_empty():
				# encostou num botão: aperta (esse dedo não anda nem gira a câmera, menos no de atirar)
				_touch[t.index] = {"e": hb, "p0": t.position}
				_hold(hb.c, true)
				var dn: Callable = hb.get("down", Callable())
				if dn.is_valid():
					dn.call()
				var dna: Callable = hb.get("down_at", Callable())
				if dna.is_valid():
					dna.call(t.position)
				if hb.get("look", false) and _look_id < 0:
					_look_id = t.index
					_look_last = t.position
					_look_tiro = not hb.get("cam", false)    # arrastar o botão de atirar: sensibilidade "atirando"
				return
			if ui_block:
				return
			var rm := run_mode()
			if rm == 2 and _stick_id < 0 and lock_btn.visible and t.position.distance_to(_lock_center()) < LOCK_R + 12.0 and _stick_ok():
				# Misto: tocar direto no botão de correr liga/desliga a corrida travada
				player.set_sprint(not player.sprint)
				if player.sprint:
					stick_base.visible = true
					stick_knob.visible = true
					stick_base.modulate.a = 0.5
					stick_base.position = _stick_c - stick_base.size * 0.5
					stick_knob.position = _lock_center() - stick_knob.size * 0.5
				return
			if t.position.x < half and _stick_id < 0 and _stick_ok():
				if player.sprint and rm != 0:
					player.set_sprint(false)      # tocou no analógico de novo: destrava a corrida
				_stick_id = t.index
				_stick_c = t.position
				_push_up = 0.0
				stick_base.visible = true
				stick_knob.visible = true
				stick_base.modulate.a = 1.0
				stick_base.position = _stick_c - stick_base.size * 0.5
				stick_knob.position = _stick_c - stick_knob.size * 0.5
				_place_lock()
			elif t.position.x >= half and _look_id < 0:
				_look_id = t.index
				_look_last = t.position
				_look_tiro = false
		else:
			if _touch.has(t.index):
				var tt: Dictionary = _touch[t.index]
				_touch.erase(t.index)
				var hb: Dictionary = tt.e
				_hold(hb.c, false)
				last_up = t.position                 # onde o dedo soltou (cancelar o tiro da sniper arrastando até o X)
				var upc: Callable = hb.get("up", Callable())
				if upc.is_valid():
					upc.call()
				var upa: Callable = hb.get("up_at", Callable())
				if upa.is_valid():
					upa.call(t.position)
				var tap: Callable = hb.get("tap", Callable())
				if tap.is_valid() and t.position.distance_to(tt.p0) < 24.0:
					tap.call()
				if t.index == _look_id:
					_look_id = -1
				return
			if t.index == _stick_id:
				_stick_id = -1
				player.move_in = Vector2.ZERO
				if player.sprint and run_mode() != 0:
					# corrida travada: o analógico fica parado com o botão de correr aceso
					stick_base.modulate.a = 0.5
					stick_knob.position = _lock_center() - stick_knob.size * 0.5
				else:
					stick_base.visible = false
					stick_knob.visible = false
			elif t.index == _look_id:
				_look_id = -1
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if _touch.has(d.index):
			# dedo que começou num painel que segue o arraste (mochila: arrastar item, rolar a lista)
			var dg: Callable = (_touch[d.index].e as Dictionary).get("drag", Callable())
			if dg.is_valid():
				dg.call(d.position)
				return
		if d.index == _stick_id:
			var lc := _lock_center()
			var dist := d.position.distance_to(lc)
			var integrated := run_mode() != 0
			if integrated and dist < LOCK_R + 12.0:
				player.set_sprint(true)           # chegou no botão de correr: trava a corrida
			elif integrated and player.sprint and dist > LOCK_R + 46.0:
				player.set_sprint(false)          # voltou o dedo: destrava
			var v := (d.position - _stick_c).limit_length(R)
			_push_up = clampf(-(d.position.y - _stick_c.y) / LOCK_UP, 0.0, 1.0)
			if player.sprint and integrated:
				stick_knob.position = lc - stick_knob.size * 0.5
			else:
				stick_knob.position = _stick_c + v - stick_knob.size * 0.5
			player.move_in = Vector2(v.x / R, -v.y / R)
		elif d.index == _look_id:
			# sniper focando: arrastar o dedo até o X não gira a câmera (o X acende)
			if combat and combat.call("snipe_drag", d.position):
				_look_last = d.position
				return
			player.look(d.position.x - _look_last.x, d.position.y - _look_last.y, _look_tiro)
			_look_last = d.position

func _process_dz(dt: float) -> void:
	# botões de cada fase: no avião só saltar; em queda livre só abrir o paraquedas; no chão os de sempre
	var a: int = player.air
	var ground := a == DZPlayer.Air.NONE and player.veh == null and player.rope.is_empty()
	# seguindo o líder do salto (salto_lider.gd): salta e abre o paraquedas junto com ele
	var sl = main.get("salto") if main else null
	b_leap.visible = a == DZPlayer.Air.PLANE and not (sl != null and sl.segue())
	b_chute.visible = a == DZPlayer.Air.FALL and player.air_t > 1.0 and not player.follow_on
	_alt_tick(dt, (a == DZPlayer.Air.FALL or a == DZPlayer.Air.CHUTE or a == DZPlayer.Air.WING) and not player.dead)
	var up_ok: bool = ground and not player.downed and player.reviving == null
	var sw: bool = player.swimming()
	var sat: bool = not player.seat.is_empty()        # sentado no banco da ilha: só pular (levanta)
	b_jump.visible = up_ok and not sw
	b_crouch.visible = up_ok and not sw and not sat
	b_prone.visible = up_ok and not sw and not sat
	b_lean_l.visible = up_ok and not sw and not sat
	b_lean_r.visible = b_lean_l.visible
	if b_lean_l.visible:
		# deitado não inclina: o botão fica apagado (o lugar continua o mesmo)
		var lk := 1.0 if player.stance != DZPlayer.Stance.PRONE else 0.4
		b_lean_l.self_modulate.a = lk
		b_lean_r.self_modulate.a = lk
		_light(b_lean_l, player.lean_in < 0)
		_light(b_lean_r, player.lean_in > 0)
	b_swim_up.visible = up_ok and sw
	b_swim_dn.visible = up_ok and sw
	if sw:
		_light(b_swim_up, player.swim.up_held)
		_light(b_swim_dn, player.swim.down_held)
	b_eye.visible = not player.dead
	if not b_eye.visible:
		player.free_on = false
	_light(b_crouch, player.stance == DZPlayer.Stance.CROUCH)
	_light(b_prone, player.stance == DZPlayer.Stance.PRONE)
	var active := _stick_id >= 0
	var rm := run_mode()
	if not active and (not player.sprint or rm == 0) and stick_base.visible:
		stick_base.visible = false          # a corrida foi destravada (agachou/deitou)
		stick_knob.visible = false
	b_run.visible = rm == 0 and up_ok and _stick_ok()
	_light(b_run, player.sprint)
	# Misto: o botão de correr fica sempre na tela (em cima do lugar do analógico quando ele está solto)
	if rm == 2 and not active and not player.sprint:
		_stick_c = Vector2(200, get_viewport().get_visible_rect().size.y - 175)
		_place_lock()
	var want := 0.0
	if rm == 1:
		want = 1.0 if ((active and ground) or player.sprint) else 0.0
	elif rm == 2:
		want = 1.0 if (ground and _stick_ok()) else 0.0
	_lock_show = move_toward(_lock_show, want, dt * 6.0)
	lock_btn.visible = _lock_show > 0.01
	lock_btn.modulate.a = _lock_show
	for par2 in _bag_esc:                   # mochila aberta: os botões de baixo dela continuam escondidos
		if is_instance_valid(par2[0]):
			(par2[0] as Control).visible = false
	if lock_btn.visible:
		_lock_chk.call_deferred()           # confere no fim do quadro (a corrida pode mudar depois deste _process)

## o desenho do botão de correr só depende de correr travado e de quanto o dedo subiu (a transparência é o
## modulate; tamanho novo e voltar a aparecer já redesenham sozinhos): só redesenha quando um dos dois muda
func _lock_chk() -> void:
	if not is_instance_valid(lock_btn) or not lock_btn.visible:
		return
	var lk: float = -1.0 if (player != null and player.sprint) else _push_up
	if lk != _lock_k:
		_lock_k = lk
		lock_btn.queue_redraw()

## modo de agachamento (configurações): 0 Tocar (liga/desliga), 1 Segurar (agachado só enquanto segura),
## 2 Misto (toque rápido liga/desliga; segurar agacha e soltar levanta)
const CROUCH_HOLD := 0.3
var _cr_t := 0
var _cr_was := false
func _crouch_down() -> void:
	var m := clampi(int(Game.settings.get("crouch_mode", 0)), 0, 2)
	_cr_t = Time.get_ticks_msec()
	_cr_was = player.stance == DZPlayer.Stance.CROUCH
	if m == 0:
		player.toggle_crouch()
	elif not _cr_was:
		player.toggle_crouch()               # Segurar / Misto: agacha ao encostar

func _crouch_up() -> void:
	var m := clampi(int(Game.settings.get("crouch_mode", 0)), 0, 2)
	var held := (Time.get_ticks_msec() - _cr_t) / 1000.0 >= CROUCH_HOLD
	var crouched := player.stance == DZPlayer.Stance.CROUCH
	if m == 1:
		if crouched:
			player.toggle_crouch()           # soltou: levanta
	elif m == 2 and crouched:
		if _cr_was or held:
			player.toggle_crouch()           # estava agachado (toque levanta) ou segurou (soltou levanta)

## modo de inclinação (configurações): 0 Tocar (inclina e outro toque volta; tocar o outro lado troca), 1 Segurar
## (inclinado só enquanto segura)
func _lean_btn(d: int, down: bool) -> void:
	if clampi(int(Game.settings.get("lean_mode", 0)), 0, 1) == 1:
		if down:
			player.hold_lean(d)
		elif player.lean_in == d:
			player.hold_lean(0)
	elif down:
		player.toggle_lean(d)

## modo de corrida (configurações): 0 Manual, 1 Automático, 2 Misto
func run_mode() -> int:
	return clampi(int(Game.settings.get("run_mode", 1)), 0, 2)

## analógico: a pé e no helicóptero; no buggy as setas viram e na corda não anda; no veículo com a mochila aberta também
## não (quem dirige fica sem os comandos: hud_drive.gd)
func _stick_ok() -> bool:
	if not player.rope.is_empty():
		return false
	if player.veh != null and combat != null and combat.bag_panel.is_open():
		return false
	return player.veh == null or player.veh.uses_stick()

func _lock_center() -> Vector2:
	return _stick_c + Vector2(0, -LOCK_UP)

func _place_lock() -> void:
	lock_btn.position = _lock_center() - Vector2(lock_btn.size.x * 0.5, LOCK_R + 4.0)

## botão de correr: círculo com um corredor desenhado e uma setinha embaixo (arrastar para cima)
func _draw_lock() -> void:
	var c := Vector2(lock_btn.size.x * 0.5, LOCK_R + 4.0)
	var on := player != null and player.sprint
	var p := 0.0 if on else _push_up
	var bg := Color(1.0, 0.79, 0.2, 0.92) if on else Color(0.08, 0.1, 0.12, 0.45 + 0.3 * p)
	var br := Color(1, 1, 1, 0.95) if on else Color(1, 1, 1, 0.4 + 0.5 * p)
	lock_btn.draw_circle(c, LOCK_R, bg)
	lock_btn.draw_arc(c, LOCK_R, 0.0, TAU, 48, br, 2.0, true)
	_runner(c + Vector2(0, 1), 1.15, Color(0.12, 0.1, 0.06) if on else Color(1, 1, 1, 0.75 + 0.25 * p))
	if not on:
		var a := c + Vector2(0, LOCK_R + 12.0)
		var col := Color(1, 1, 1, 0.35 + 0.55 * p)
		lock_btn.draw_line(a + Vector2(-9, 7), a, col, 3.0, true)
		lock_btn.draw_line(a, a + Vector2(9, 7), col, 3.0, true)

## bonequinho correndo (linhas grossas com juntas redondas)
const RUN_PTS := {"head": Vector2(5, -17), "sh": Vector2(2, -10), "hip": Vector2(-3, 2),
	"e1": Vector2(9, -5), "h1": Vector2(14, -11), "e2": Vector2(-5, -6), "h2": Vector2(-10, -1),
	"k1": Vector2(6, 9), "f1": Vector2(3, 18), "k2": Vector2(-9, 9), "f2": Vector2(-16, 7)}
const RUN_SEGS := [["sh", "hip"], ["sh", "e1"], ["e1", "h1"], ["sh", "e2"], ["e2", "h2"], ["hip", "k1"], ["k1", "f1"], ["hip", "k2"], ["k2", "f2"]]
const RUN_JOINTS := ["sh", "hip", "e1", "e2", "k1", "k2", "h1", "h2", "f1", "f2"]
func _runner(c: Vector2, s: float, col: Color) -> void:
	var pts := RUN_PTS
	var w := 4.2 * s
	lock_btn.draw_circle(c + (pts.head as Vector2) * s, 4.6 * s, col)
	for seg in RUN_SEGS:
		lock_btn.draw_line(c + (pts[seg[0]] as Vector2) * s, c + (pts[seg[1]] as Vector2) * s, col, w, true)
	for k in RUN_JOINTS:
		lock_btn.draw_circle(c + (pts[k] as Vector2) * s, w * 0.5, col)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("hud", t0)
