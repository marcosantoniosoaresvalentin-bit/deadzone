## MAPA da partida (canto de cima à esquerda):
##  - minimapa: o pedaço da ilha em volta do jogador (norte para cima), com a zona segura (atual e a próxima),
##    os parceiros (bolinha com o número de cada um), a marcação e a seta do jogador (para onde a câmera olha)
##  - embaixo do mapa: os parceiros em ordem (2, 3, 4 — o 1 é você, que não aparece na lista), cada um com o
##    número na frente, o nome e a vida
##  - tocar no minimapa abre o mapa grande da ilha inteira, com os nomes dos lugares; tocar num lugar marca
##    ali (só uma marcação: marcar em outro lugar tira a de antes) e a lixeira apaga a marcação
##  - a marcação também aparece no meio da tela, em cima do lugar, com a distância
extends Control

const HL := preload("res://scripts/hud_layout.gd")
const LG := preload("res://scripts/lang.gd")
const TIROS := preload("res://scripts/tiros.gd")
const TEX := "res://assets/ui/mapa_ilha.jpg"
var HALF := 2100.0                         # a imagem cobre de -2100 a 2100 m em x e z (norte = -Z em cima); Deserto: 1280
var BIG_HALF := 0.0                        # mapa grande: quanto mostra em volta do centro (0 = a imagem inteira)
const MINI := 210.0                        # tamanho do minimapa na tela
var MINI_R := 320.0                        # metros do centro até a borda do minimapa (mapa próprio do Contra Squad: menor)
var POS := Vector2(16, 12)                 # canto de cima à direita (calculado com o tamanho da tela)
const TL := Vector2(16, 72)                # lista da equipe: canto de cima à esquerda, embaixo de vivos/abates
const ROW_H := 36.0
const YEL := Color(1.0, 0.79, 0.2)
const NUM_COL := [Color(1.0, 0.79, 0.2), Color(0.35, 0.7, 1.0), Color(0.45, 0.88, 0.45), Color(1.0, 0.55, 0.25)]
var PLACES := [
	["Nova Esperança", 250, -420], ["Vila Serena", -150, 780], ["Cerro Azul", 854, 737], ["Zênite", -1535, 420],
	["Monte Alto", 780, 120], ["Recanto", -922, 235], ["São Jorge", -620, -620], ["Rio Claro", -180, 240],
	["Lagoa Seca", 654, -471], ["Campo Belo", -760, -137], ["Base Militar", -145, -1018], ["Escola", 420, 520],
	["Porto", 380, 1303], ["Galpões", -700, 450], ["Posto", 420, -80], ["Fazenda", -510, 894],
	["Pedreira", -866, -748], ["Praia", -480, 1316], ["Usina", 1048, 310], ["Presídio", 486, -784], ["Hospital", -420, -120]]

var player
var main
var hud
var tex: Texture2D
var font: Font
var mark := Vector3.INF                    # a marcação (INF = nenhuma)
var big: Control                           # mapa grande (fundo, foto e nomes dos lugares)
var big_dyn: Control                       # o que muda no mapa grande (zona, lojinhas, marcações, parceiros, seta)
var _big_k: Array = []                     # tela e língua do último desenho do big (fundo/nomes só mudam com elas)
var b_close: Button
var b_trash: Button
var _pin: Texture2D
var _ic_bag: Texture2D                      # zona azul (loot bom)
var _ic_bomba: Texture2D                    # zona vermelha (bombardeio)
const AZUL_FILL := Color(0.25, 0.62, 1.0, 0.26)
const AZUL_LINE := Color(0.55, 0.86, 1.0, 0.95)
const VERM_FILL := Color(0.95, 0.14, 0.1, 0.22)
const VERM_LINE := Color(1.0, 0.3, 0.22, 0.95)
var _cart: Texture2D                       # lojinhas do mapa (map_shops.gd)
var mini_hit: Control                      # área de toque do minimapa
var mini_c: Control                        # o quadrado do minimapa (desenhado à parte: tem visibilidade própria)
var _ci: CanvasItem = self                 # onde os desenhos de apoio (pino, losango, número, seta) vão
var _ma := Vector2(1.0, 0.0)               # Editar HUD: ponto da tela em que o minimapa fica preso
var _mo := Vector2(-16.0 - MINI, 12.0)     # e a distância dele até o canto de cima à esquerda do mapa
var _ms := 1.0                             # e o tamanho (1 = normal): cresce em volta do meio do minimapa

## lojinha no mapa: o botão escuro do HUD em miniatura (borda branca) com o carrinho branco
func _draw_cart(ci: CanvasItem, c: Vector2, d: float) -> void:
	ci.draw_circle(c, d * 0.5, Color(0.07, 0.09, 0.11, 0.78))
	ci.draw_arc(c, d * 0.5 - 0.75, 0.0, TAU, 28, Color(1, 1, 1, 0.85), 1.5, true)
	var s := d * 0.66
	ci.draw_texture_rect(_cart, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false)

func setup(p, m, h) -> void:
	player = p
	main = m
	hud = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex = load(TEX)
	var PERFIL = load("res://scripts/mapa_perfil.gd")
	if PERFIL.deserto():
		# Deserto Rubro: a foto de cima dele (fica no APK, como a da ilha) e os lugares dele
		if ResourceLoader.exists(PERFIL.MINI_TEX_DESERTO):
			tex = load(PERFIL.MINI_TEX_DESERTO)
		HALF = PERFIL.MINI_HALF_DESERTO
		PLACES = []
		for l in PERFIL.LUGARES_DESERTO:
			PLACES.append([l[0], l[1], l[2]])
	elif PERFIL.cs1():
		# mapa próprio do Contra Squad: a foto de cima dele, o minimapa mais perto (o mapa é pequeno) e os lugares dele
		if ResourceLoader.exists(PERFIL.MINI_TEX_CS1):
			tex = load(PERFIL.MINI_TEX_CS1)
			HALF = PERFIL.MINI_HALF_CS1
			BIG_HALF = PERFIL.big_half_cs1()   # o mapa grande mostra só a área de jogo (a foto tem folga para o minimapa)
		MINI_R = PERFIL.MINI_R_CS1
		PLACES = []
		for l in PERFIL.cs_lugares():
			PLACES.append([l[0], l[1], l[2]])
	_pin = load("res://assets/icons/hud/pin.svg")
	_cart = load("res://assets/icons/hud/cart.svg")
	_ic_bag = load("res://assets/icons/hud/bag.svg")
	_ic_bomba = load("res://assets/icons/hud/bomba.svg")
	font = Game.font_body if Game.font_body else ThemeDB.fallback_font
	mini_hit = Control.new()
	mini_hit.position = POS
	mini_hit.size = Vector2(MINI, MINI)
	mini_hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mini_hit)
	hud.tb(mini_hit, {"tap": func(): open(true)})
	mini_c = Control.new()
	mini_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mini_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_c.draw.connect(_draw_mini)
	add_child(mini_c)
	# mapa grande (por cima de tudo)
	big = Control.new()
	big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big.visible = false
	big.draw.connect(_draw_big)
	add_child(big)
	# o que muda no mapa grande: desenhado à parte (todo quadro com ele aberto), por cima do fundo/foto/nomes e
	# por baixo dos botões (1º filho do big)
	big_dyn = Control.new()
	big_dyn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_dyn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_dyn.draw.connect(_draw_big_dyn)
	big.add_child(big_dyn)
	b_close = hud._ibtn(big, "close", 70.0)
	b_trash = hud._ibtn(big, "trash", 70.0)

## lugar, visibilidade e tamanho do minimapa (Editar HUD; sem nada salvo: canto de cima à direita)
func relayout(L: Dictionary) -> void:
	var e := HL.entry("map", L)
	if e.has("x"):
		_ma = Vector2(float(e.ax), float(e.ay))
		_mo = Vector2(float(e.x), float(e.y))
	else:
		_ma = Vector2(1.0, 0.0)
		_mo = Vector2(-16.0 - MINI, 12.0)
	_ms = HL.scale_of("map", L)
	mini_c.modulate.a = HL.alpha("map", L)

## onde o minimapa aparece na tela (lugar e tamanho do Editar HUD): o relógio da zona e o altímetro ficam embaixo
func mini_rect() -> Rect2:
	var m := MINI * _ms
	return Rect2(POS + Vector2(MINI - m, MINI - m) * 0.5, Vector2(m, m))

# ---------------- coordenadas ----------------
## mundo (x, z) -> fração da imagem (0..1)
func uv(x: float, z: float) -> Vector2:
	return Vector2((x + HALF) / (HALF * 2.0), (z + HALF) / (HALF * 2.0))

## mapa grande: metade do lado mostrado (m) e mundo (x, z) -> fração do quadro do mapa grande (0..1)
func _bh() -> float:
	return BIG_HALF if BIG_HALF > 0.0 else HALF

func uvb(x: float, z: float) -> Vector2:
	var h := _bh()
	return Vector2((x + h) / (h * 2.0), (z + h) / (h * 2.0))

func _big_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var s := vs.y - 36.0
	return Rect2(Vector2((vs.x - s) * 0.5, 18.0), Vector2(s, s))

## mapa grande aberto/fechado: com ele aberto os toques são só dele (o resto da tela não anda nem atira)
func open(on: bool) -> void:
	if on and (player.dead or main.get("ended")):
		return
	big.visible = on
	hud.modal = big if on else null
	if on:
		var r := _big_rect()
		b_close.position = r.position + Vector2(r.size.x + 14.0, 0.0)
		b_trash.position = r.position + Vector2(r.size.x + 14.0, 86.0)
		player.move_in = Vector2.ZERO
		player.set_sprint(false)
		if player.gun:
			player.gun.trigger = false
	big.queue_redraw()
	big_dyn.queue_redraw()

func set_mark(w: Vector3) -> void:
	mark = w                                   # só uma marcação: a nova substitui a de antes
	big_dyn.queue_redraw()

func clear_mark() -> void:
	mark = Vector3.INF
	big_dyn.queue_redraw()

## toque com o mapa grande aberto: fechar, lixeira ou marcar no lugar tocado
func _input(e: InputEvent) -> void:
	if not big.visible:
		return
	var pos := Vector2.ZERO
	if e is InputEventScreenTouch and e.pressed:
		pos = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position
	else:
		return
	get_viewport().set_input_as_handled()
	tap_big(pos)

func tap_big(pos: Vector2) -> void:
	if b_close.get_global_rect().grow(6.0).has_point(pos):
		open(false)
		return
	if b_trash.get_global_rect().grow(6.0).has_point(pos):
		clear_mark()
		return
	var r := _big_rect()
	if r.has_point(pos):
		var f := (pos - r.position) / r.size
		var h := _bh()
		var x := f.x * h * 2.0 - h
		var z := f.y * h * 2.0 - h
		var y := 0.0
		if main.world and main.world.has_method("ground"):
			y = main.world.ground(x, z)
		set_mark(Vector3(x, y, z))

# ---------------- todo quadro ----------------
func _process_dz(_dt: float) -> void:
	if player == null:
		return
	var show: bool = not big.visible
	var vs := get_viewport_rect().size
	POS = Vector2(_ma.x * vs.x + _mo.x, _ma.y * vs.y + _mo.y)
	if mini_hit.position != POS:
		mini_hit.position = POS
	# tamanho do Editar HUD: o desenho do minimapa (e o toque nele) crescem em volta do meio
	var piv := POS + Vector2(MINI, MINI) * 0.5
	if mini_c.pivot_offset != piv or mini_c.scale.x != _ms:
		mini_c.pivot_offset = piv
		mini_c.scale = Vector2(_ms, _ms)
		mini_hit.pivot_offset = Vector2(MINI, MINI) * 0.5
		mini_hit.scale = Vector2(_ms, _ms)
	mini_hit.visible = show
	_redraw_self.call_deferred()               # equipe, chat de abates e recados: no fim do quadro, só se mudou
	mini_c.queue_redraw()
	if big.visible:
		if [vs, LG.atual, LG.nomes.size()] != _big_k:
			big.queue_redraw()                 # fundo, foto e nomes dos lugares: só com a tela ou a língua mudando
		big_dyn.queue_redraw()
		if player.dead:
			open(false)

## raiz do minimapa (lista da equipe, chat de abates, recados, quadros dos itens marcados e alfinete): roda no
## flush do fim do quadro (depois de todos os _process, onde o redesenho rodava antes) e redesenha se o que ela
## mostra mudou desde o último desenho; o redesenho pedido daqui sai no mesmo flush
var _sig_last: Array = [null]              # o que o último desenho da raiz mostrou (_sig_now na hora do desenho)
func _redraw_self() -> void:
	if player == null:
		return
	var s := _sig_now()
	if s.is_empty() or s != _sig_last:
		queue_redraw()

## o que a raiz mostra agora. [] = muda a cada quadro (alfinete e quadros dos itens marcados seguem a câmera;
## linha do chat entrando ou sumindo; recado sumindo)
func _sig_now() -> Array:
	if mark != Vector3.INF:
		return []
	if big.visible:
		return [true]                          # mapa grande aberto e sem marcação: a raiz não desenha nada
	var P = main.get("pings")
	if P and not (P.list as Array).is_empty():
		return []
	var now := Time.get_ticks_msec()
	var s := [false, LG.atual, LG.nomes.size()]
	var F = main.get("feed")
	if F and not (F.list as Array).is_empty():
		var L: Array = F.list
		if now - int(L[0].t) < 250 or now - int(L[L.size() - 1].t) > int(F.KEEP * 1000.0) - 1300:
			return []                          # linha entrando (0,18 s) ou a mais velha sumindo (último 1,2 s)
		s.append_array(["f", L.size()])
		s.append_array(L)                      # as próprias linhas (não mudam depois de entrar)
	if P and not (P.msgs as Array).is_empty():
		var MS: Array = P.msgs
		for m in MS:
			if now - int(m.t) > 5900:
				return []                      # recado sumindo (de 6 a 7 s)
		s.append_array(["m", MS.size()])
		s.append_array(MS)                     # os próprios recados (não mudam depois de entrar)
	for e in _mates():
		s.append_array([String(e.name), bool(e.dead), bool(e.down), bool(e.get("off", false)), float(e.hp)])
	s.append(_tat_rect())
	return s

## a roda de zoom da luneta tática (hud_combat.gd) aberta: em tela mais estreita ela fica na altura do chat de abates,
## então enquanto ela está aberta as linhas (e os recados) que passariam por cima dela não aparecem (voltam quando a
## mira fecha). Rect2() = fechada
func _tat_rect() -> Rect2:
	var hc = hud.get("combat") if hud else null
	if hc == null or not is_instance_valid(hc) or not hc.has_method("_tat_open") or not hc._tat_open():
		return Rect2()
	var bx: Rect2 = hc._tat_box
	if bx.size.x <= 0.0:
		return Rect2()
	return Rect2(bx.position + (hc as Control).global_position - global_position, bx.size).grow(6.0)

## parceiros: [{n, name, pos, dead, down, hp}] (o número 1 é o jogador). Feito uma vez por quadro (o minimapa,
## os recados, as marcações e a bússola pedem a mesma lista)
var _mates_f := -1
var _mates_c: Array = []
var _mb: Array = []           # bots da minha equipe (refeito só quando a lista de bots muda de tamanho)
var _mb_n := -1
func _mates() -> Array:
	var f := Engine.get_process_frames()
	if f != _mates_f:
		_mates_f = f
		_mates_c = _mates_calc()
	return _mates_c

func _mates_calc() -> Array:
	var out := []
	var bt = main.get("bots")
	if bt == null or int(bt.team_size) <= 1:
		return out
	var mnt = main.get("mnet")
	if mnt:
		for pid in mnt.peers:
			var e: Dictionary = mnt.peers[pid]
			var mp: Vector3 = (e.model as Node3D).global_position if e.get("model") else Vector3.INF
			var off: bool = Time.get_ticks_msec() - int(e.get("last", 0)) > 6000     # sem notícias há 6 s: desconectado
			# sumiu (sem notícia há 15 s): sem sinal, não morto (antes aparecia o X de morto com ele vivo na partida)
			out.append({"name": e.n, "dead": e.dead and not bool(e.get("sumiu", false)), "down": e.downed, "off": off, "hp": float(e.dhp) if e.downed else float(e.hp), "pos": mp})
	var bl: Array = bt.list
	if bl.size() != _mb_n:
		_mb_n = bl.size()
		_mb = bl.filter(func(b): return b.team == 0)
	for b in _mb:
		var down: bool = b.st == "down"
		out.append({"name": b.name, "dead": b.dead, "down": down, "hp": float(b.dhp) if down else float(b.hp), "pos": (b.n as Node3D).global_position})
	for i in out.size():
		out[i]["n"] = i + 2
	return out

func _draw_dz() -> void:
	_ci = self
	if player != null:
		_sig_last = _sig_now()                 # o que este desenho mostra (o _redraw_self compara com isto)
	if player == null or big.visible:
		_draw_mark3d()
		return
	_draw_pings3d()
	var M := _mates()
	# equipe (canto de cima à esquerda): número, nome, vida e estado (caído em vermelho, morto apagado)
	var y := TL.y
	for e in M:
		var dead: bool = e.dead
		var down: bool = e.down
		draw_rect(Rect2(TL.x, y, MINI, ROW_H - 4.0), Color(0.05, 0.06, 0.08, 0.5))
		_num_dot(Vector2(TL.x + 16, y + (ROW_H - 4.0) * 0.5), int(e.n), 11.0, down, dead)
		var off: bool = bool(e.get("off", false)) and not dead
		var ncol := Color(0.55, 0.55, 0.55) if dead or off else (Color(1, 0.45, 0.38) if down else Color(1, 1, 1, 0.95))
		draw_string(font, Vector2(TL.x + 34, y + 16), String(e.name), HORIZONTAL_ALIGNMENT_LEFT, MINI - 90.0, 15, ncol)
		# estado à direita do nome: caído (cruz vermelha), morto (X) ou desconectado (sinal cortado)
		var sx := TL.x + MINI - 14.0
		var sy := y + 11.0
		if dead:
			draw_line(Vector2(sx - 6, sy - 6), Vector2(sx + 6, sy + 6), Color(0.7, 0.7, 0.7), 2.5)
			draw_line(Vector2(sx + 6, sy - 6), Vector2(sx - 6, sy + 6), Color(0.7, 0.7, 0.7), 2.5)
		elif off:
			for kk in 3:
				draw_rect(Rect2(sx - 8 + kk * 6, sy + 5 - kk * 4, 4, 2 + kk * 4), Color(0.6, 0.6, 0.6))
			draw_line(Vector2(sx - 9, sy + 7), Vector2(sx + 9, sy - 8), Color(0.95, 0.3, 0.25), 2.0)
		elif down:
			draw_rect(Rect2(sx - 2, sy - 7, 4, 14), Color(0.95, 0.25, 0.2))
			draw_rect(Rect2(sx - 7, sy - 2, 14, 4), Color(0.95, 0.25, 0.2))
		var hk: float = 0.0 if dead else clampf(float(e.hp) / 100.0, 0.0, 1.0)
		draw_rect(Rect2(TL.x + 34, y + 22, MINI - 44.0, 4), Color(1, 1, 1, 0.15))
		draw_rect(Rect2(TL.x + 34, y + 22, (MINI - 44.0) * hk, 4), Color(0.85, 0.15, 0.12) if down else Color(0.95, 0.95, 0.95))
		y += ROW_H
	var fy := _draw_feed(Vector2(TL.x, y + 6.0))
	_draw_comms(Vector2(TL.x, fy + 4.0))
	_draw_mark3d()

## o quadrado do minimapa (no mini_c, por cima do resto): o pedaço da ilha em volta, a zona, as lojinhas, a
## marcação, os itens marcados, os parceiros e a seta do jogador
func _draw_mini() -> void:
	if player == null or big.visible:
		return
	_ci = mini_c
	var p: Vector3 = player.global_position
	var r := Rect2(POS, Vector2(MINI, MINI))
	# pedaço da imagem em volta do jogador
	var tsz := Vector2(tex.get_width(), tex.get_height())
	var c := uv(p.x, p.z) * tsz
	var half_px := MINI_R / (HALF * 2.0) * tsz.x
	_ci.draw_rect(r.grow(3.0), Color(0, 0, 0, 0.55))
	_ci.draw_texture_rect_region(tex, r, Rect2(c - Vector2(half_px, half_px), Vector2(half_px, half_px) * 2.0))
	var k := MINI / (MINI_R * 2.0)            # px por metro
	var ctr := r.get_center()                 # mundo (x, z) -> tela: ctr + Vector2(x - p.x, z - p.z) * k (a conta direta)
	# zona azul (loot bom) e zona vermelha (bombardeio): círculo cheio por baixo da zona segura
	_zonas_mini(r, ctr, p, k)
	# zona (atual branca/azul e a próxima branca fina), cortada na borda do minimapa
	var zn = main.get("zone")
	if zn:
		_clip_circle(r, ctr + Vector2(zn.center.x - p.x, zn.center.y - p.z) * k, float(zn.radius) * k, Color(0.3, 0.62, 1.0, 0.95), 2.5)
		var nc: Vector2 = zn.next_center()
		_clip_circle(r, ctr + Vector2(nc.x - p.x, nc.y - p.z) * k, zn.next_radius() * k, Color(1, 1, 1, 0.9), 1.5)
	# caminho do avião (no avião e na queda)
	_draw_route(_ci, func(x: float, z: float) -> Vector2: return ctr + Vector2(x - p.x, z - p.z) * k, r.grow(-2.0), 9.0)
	# lojinhas (carrinho) que estão dentro do minimapa
	var rin := r.grow(-9.0)
	for sp in _shop_pts():
		var qs: Vector2 = ctr + Vector2(sp.x - p.x, sp.z - p.z) * k
		if rin.has_point(qs):
			_draw_cart(_ci, qs, 22.0)
	# marcação
	if mark != Vector3.INF:
		var mp: Vector2 = ctr + Vector2(mark.x - p.x, mark.z - p.z) * k
		_draw_pin(mp.clamp(r.position + Vector2(8, 8), r.end - Vector2(8, 8)), 26.0)
	# itens marcados pela equipe (losango na cor de quem marcou)
	var M := _mates()
	for pg in _pings():
		var pp: Vector3 = pg.pos
		var q0: Vector2 = ctr + Vector2(pp.x - p.x, pp.z - p.z) * k
		var dc := Color(0.95, 0.22, 0.2) if String(pg.get("type", "")) == "enemy" else _ping_col(pg, M)
		_diamond(q0.clamp(r.position + Vector2(7, 7), r.end - Vector2(7, 7)), 7.0, dc)
	# tiros ouvidos (tiros.gd): o clarão na cor do tiro, com um anel abrindo quando aparece; fora do minimapa, na borda
	var tr = main.get("tiros") if main else null
	if tr != null and is_instance_valid(tr):
		for m in tr.marcas():
			var tp: Vector3 = m.p
			var q3: Vector2 = ctr + Vector2(tp.x - p.x, tp.z - p.z) * k
			var q3c := q3.clamp(r.position + Vector2(9, 9), r.end - Vector2(9, 9))
			var pu := float(m.pu)
			if pu >= 0.0:
				var cor: Color = TIROS.COR_SIL if bool(m.sil) else TIROS.COR
				_clip_circle(r, q3c, lerpf(7.0, 24.0, pu), Color(cor, (1.0 - pu) * 0.9), 2.5)
			TIROS.icone(_ci, q3c, 7.0 if q3c != q3 else 8.5, m)
	# parceiros (bolinha com o número)
	for e in M:
		if e.dead or e.pos == Vector3.INF:
			continue
		var ep: Vector3 = e.pos
		var q: Vector2 = ctr + Vector2(ep.x - p.x, ep.z - p.z) * k
		q = q.clamp(r.position + Vector2(7, 7), r.end - Vector2(7, 7))
		_num_dot(q, int(e.n), 8.0, e.down)
	# o jogador: seta amarela para onde a câmera olha
	_arrow(r.get_center(), Vector2(-sin(player.yaw), -cos(player.yaw)), 11.0)
	_ci.draw_rect(r, Color(1, 1, 1, 0.55), false, 2.0)
	# norte
	_ci.draw_string(font, Vector2(r.get_center().x - 5, r.position.y + 17), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9))
	_ci = self

## zona azul (zona_azul.gd) e zona vermelha (bombardeio.gd) no minimapa: disco translúcido cortado no quadrado, borda e
## o ícone no meio (mochila / bomba) quando o meio está dentro do minimapa
func _zonas_mini(r: Rect2, ctr: Vector2, p: Vector3, k: float) -> void:
	var az = main.get("azul") if main else null
	if az != null and is_instance_valid(az) and az.call("ativa"):
		var fa := float(az.forca)
		var ca: Vector2 = ctr + Vector2(az.centro.x - p.x, az.centro.y - p.z) * k
		var ra := float(az.raio) * k
		_disco(r, ca, ra, Color(AZUL_FILL, AZUL_FILL.a * fa))
		_clip_circle(r, ca, ra, Color(AZUL_LINE, AZUL_LINE.a * fa), 2.0)
		if r.grow(-9.0).has_point(ca) and _ic_bag:
			_ci.draw_texture_rect(_ic_bag, Rect2(ca - Vector2(8, 8), Vector2(16, 16)), false, Color(0.75, 0.92, 1.0, fa))
	var bm = main.get("bomba") if main else null
	if bm != null and is_instance_valid(bm) and bm.call("ativa"):
		var pul := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
		var cb: Vector2 = ctr + Vector2(bm.centro.x - p.x, bm.centro.y - p.z) * k
		var rb := float(bm.raio) * k
		_disco(r, cb, rb, Color(VERM_FILL, VERM_FILL.a * pul * float(bm.forca)))
		_clip_circle(r, cb, rb, Color(VERM_LINE, VERM_LINE.a * float(bm.forca)), 2.0)
		if r.grow(-9.0).has_point(cb) and _ic_bomba:
			_ci.draw_texture_rect(_ic_bomba, Rect2(cb - Vector2(8, 8), Vector2(16, 16)), false, Color(1, 0.55, 0.5, float(bm.forca)))

## disco cheio cortado no quadrado r (os pontos do círculo presos na borda formam a parte de dentro)
func _disco(r: Rect2, c: Vector2, rad: float, col: Color) -> void:
	if rad < 1.0 or col.a <= 0.005:
		return
	var nx := clampf(c.x, r.position.x, r.end.x)
	var ny := clampf(c.y, r.position.y, r.end.y)
	if Vector2(nx, ny).distance_to(c) > rad - 1.0:
		return                                   # o disco nem encosta no quadrado
	if c.x - rad > r.position.x and c.x + rad < r.end.x and c.y - rad > r.position.y and c.y + rad < r.end.y:
		_ci.draw_circle(c, rad, col)
		return
	if _unit.is_empty():
		_unit.resize(96)
		for i in 96:
			var a := TAU * i / 96
			_unit[i] = Vector2(cos(a), sin(a))
	var pts := PackedVector2Array()
	var last := Vector2.INF
	for i in range(0, 96, 2):
		var q: Vector2 = (c + _unit[i] * rad).clamp(r.position, r.end)
		if q.distance_squared_to(last) > 0.25:
			pts.append(q)
			last = q
	if pts.size() >= 2 and pts[0].distance_squared_to(pts[pts.size() - 1]) <= 0.25:
		pts.remove_at(pts.size() - 1)
	if pts.size() >= 3:
		_ci.draw_colored_polygon(pts, col)

## zona azul e vermelha no mapa grande: disco, borda e o nome embaixo
func _zonas_big(to: Callable, k: float, cima := false) -> void:
	# cima = false: só o disco (embaixo das lojinhas e da zona); cima = true: borda, selo com o ícone e o nome
	# (por cima das lojinhas: a zona azul fica no meio de uma cidade, onde também tem lojinha)
	var az = main.get("azul") if main else null
	if az != null and is_instance_valid(az) and az.call("ativa"):
		var fa := float(az.forca)
		var ca: Vector2 = to.call(az.centro.x, az.centro.y)
		var ra := maxf(16.0, float(az.raio) * k)
		if not cima:
			big_dyn.draw_circle(ca, ra, Color(AZUL_FILL, AZUL_FILL.a * 1.5 * fa))
		else:
			var pul := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
			big_dyn.draw_arc(ca, ra + 2.0 + 3.0 * pul, 0, TAU, 64, Color(AZUL_LINE, 0.35 * (1.0 - pul) * fa), 2.0, true)
			big_dyn.draw_arc(ca, ra, 0, TAU, 64, Color(AZUL_LINE, AZUL_LINE.a * fa), 2.5, true)
			# a zona azul fica no meio de uma cidade, onde o nome dela é escrito: o selo sobe acima do nome,
			# com a ponta de alfinete apontando para a zona
			var sa := ca + Vector2(0, -maxf(ra, 38.0))
			if sa.y < ca.y - ra - 1.0:
				big_dyn.draw_colored_polygon(PackedVector2Array([sa + Vector2(-5, 9), sa + Vector2(5, 9), sa + Vector2(0, 17)]), Color(0.16, 0.5, 0.95, fa))
			_selo(sa, _ic_bag, Color(0.16, 0.5, 0.95, fa), fa)
			var ta := Game.t("ZONA AZUL")
			big_dyn.draw_string_outline(font, ca + Vector2(-90, ra + 17), ta, HORIZONTAL_ALIGNMENT_CENTER, 180, 14, 4, Color(0, 0, 0, 0.85 * fa))
			big_dyn.draw_string(font, ca + Vector2(-90, ra + 17), ta, HORIZONTAL_ALIGNMENT_CENTER, 180, 14, Color(0.62, 0.88, 1.0, fa))
	var bm = main.get("bomba") if main else null
	if bm != null and is_instance_valid(bm) and bm.call("ativa"):
		var fb := float(bm.forca)
		var cb: Vector2 = to.call(bm.centro.x, bm.centro.y)
		var rb := maxf(16.0, float(bm.raio) * k)
		if not cima:
			var pul2 := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
			big_dyn.draw_circle(cb, rb, Color(VERM_FILL, VERM_FILL.a * pul2 * fb))
		else:
			big_dyn.draw_arc(cb, rb, 0, TAU, 64, Color(VERM_LINE, VERM_LINE.a * fb), 2.5, true)
			_selo(cb + Vector2(0, -rb), _ic_bomba, Color(0.86, 0.16, 0.12, fb), fb)
			var tb := Game.t("ZONA VERMELHA")
			big_dyn.draw_string_outline(font, cb + Vector2(-90, rb + 17), tb, HORIZONTAL_ALIGNMENT_CENTER, 180, 14, 4, Color(0, 0, 0, 0.85 * fb))
			big_dyn.draw_string(font, cb + Vector2(-90, rb + 17), tb, HORIZONTAL_ALIGNMENT_CENTER, 180, 14, Color(1, 0.45, 0.4, fb))

## selo redondo com o ícone da zona, em cima da borda do círculo no mapa grande
func _selo(q: Vector2, ic: Texture2D, cor: Color, a: float) -> void:
	big_dyn.draw_circle(q, 13.0, Color(0, 0, 0, 0.55 * a))
	big_dyn.draw_circle(q, 11.5, cor)
	big_dyn.draw_arc(q, 11.5, 0, TAU, 32, Color(1, 1, 1, 0.9 * a), 1.5, true)
	if ic:
		big_dyn.draw_texture_rect(ic, Rect2(q - Vector2(8, 8), Vector2(16, 16)), false, Color(1, 1, 1, a))

## chat de abates: [foto] quem fez  arma  caveira/derrubado  [foto] quem caiu
func _draw_feed(at: Vector2) -> float:
	var F = main.get("feed")
	if F == null or F.list.is_empty():
		return at.y
	if _skull == null:
		_skull = load("res://assets/icons/hud/skull.svg")
		_downed = load("res://assets/icons/hud/downed.svg")
	var now := Time.get_ticks_msec()
	var y := at.y
	var tr := _tat_rect()
	for e in F.list:
		var age := float(now - int(e.t)) / 1000.0
		var a := clampf((F.KEEP - age) / 1.2, 0.0, 1.0) * clampf(age / 0.18, 0.0, 1.0)
		var k: Dictionary = e.k
		var v: Dictionary = e.v
		var mine: bool = k.get("me", false) or v.get("me", false)
		var team: bool = k.get("mate", false) or v.get("mate", false)
		var h := 30.0
		var x := at.x + 6.0
		var row := Rect2(at.x, y, 0, h)
		# partes da linha e as larguras: montadas uma vez (a linha não muda; só vai sumindo)
		if not e.has("lay"):
			var ps := []
			if k.has("n"):
				ps.append(["pic", int(k.pic)])
				ps.append(["name", String(k.n), _who_col(k)])
			if e.has("as"):
				var aw: Dictionary = e["as"]
				ps.append(["ass", "+ " + String(aw.n), _who_col(aw)])     # quem só finalizou: assistência
			var wt: Texture2D = F.weapon_icon(String(e.w))
			if String(e.w) == "zona":
				ps.append(["zone"])
			elif String(e.w) == "bombardeio":
				ps.append(["bomb"])
			elif wt:
				ps.append(["tex", wt])
			ps.append(["icon", _downed if e.knock else _skull, e.knock])
			ps.append(["pic", int(v.pic)])
			ps.append(["name", String(v.n), _who_col(v)])
			var W0 := 8.0
			for p in ps:
				p.append(_part_w(p))
				W0 += float(p[p.size() - 1]) + 6.0
			e["lay"] = [ps, W0]
		var parts: Array = e.lay[0]
		row.size.x = float(e.lay[1])
		if tr.size.x > 0.0 and row.intersects(tr):
			y += h + 4.0                       # passaria por cima da roda da luneta tática: volta quando a mira fechar
			continue
		var bg := Color(0.05, 0.06, 0.08, 0.62)
		draw_rect(row, Color(bg.r, bg.g, bg.b, bg.a * a))
		var acc := YEL if mine else (Color(0.4, 0.78, 1.0) if team else Color(1, 1, 1, 0.0))
		if acc.a > 0.0:
			draw_rect(Rect2(row.position, Vector2(3, h)), Color(acc.r, acc.g, acc.b, a))
		for p in parts:
			var pw: float = p[p.size() - 1]
			match String(p[0]):
				"pic":
					var r := Rect2(x, y + 2, 26, 26)
					draw_rect(r.grow(1.0), Color(1, 1, 1, 0.55 * a))
					draw_texture_rect(F.pic(int(p[1])), r, false, Color(1, 1, 1, a))
				"name":
					var c: Color = p[2]
					draw_string(font, Vector2(x, y + 20), String(p[1]), HORIZONTAL_ALIGNMENT_LEFT, pw, 14, Color(c.r, c.g, c.b, a))
				"ass":
					var c2: Color = p[2]
					draw_string(font, Vector2(x, y + 19), String(p[1]), HORIZONTAL_ALIGNMENT_LEFT, pw, 12, Color(c2.r, c2.g, c2.b, 0.78 * a))
				"tex":
					var t: Texture2D = p[1]
					var sz := _tex_sz(t)
					draw_texture_rect(t, Rect2(Vector2(x, y + (h - sz.y) * 0.5), sz), false, Color(1, 1, 1, 0.95 * a))
				"zone":
					draw_arc(Vector2(x + 9, y + h * 0.5), 7.5, 0, TAU, 20, Color(0.3, 0.62, 1.0, a), 2.4, true)
				"bomb":
					if _ic_bomba:
						draw_texture_rect(_ic_bomba, Rect2(x, y + 5, 20, 20), false, Color(1.0, 0.45, 0.38, a))
				"icon":
					var ic: Texture2D = p[1]
					var col := Color(1, 0.5, 0.42, a) if p[2] else Color(1, 1, 1, a)
					if ic:
						draw_texture_rect(ic, Rect2(x, y + 5, 20, 20), false, col)
			x += pw + 6.0
		y += h + 4.0
	return y

var _skull: Texture2D
var _downed: Texture2D

## largura de um texto (medir a fonte a cada quadro pesava; os textos se repetem)
var _tws := {}
func _tw(t: String, sz: int) -> float:
	var d: Dictionary
	if _tws.has(sz):
		d = _tws[sz]
	else:
		d = {}
		_tws[sz] = d
	var w = d.get(t)
	if w == null:
		w = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		d[t] = w
	return w

func _who_col(w: Dictionary) -> Color:
	if w.get("me", false):
		return YEL
	if w.get("mate", false):
		return Color(0.45, 0.8, 1.0)
	return Color(1, 1, 1, 0.95)

func _tex_sz(t: Texture2D) -> Vector2:
	var s := Vector2(t.get_width(), t.get_height())
	var k := minf(18.0 / maxf(1.0, s.y), 54.0 / maxf(1.0, s.x))
	return s * k

func _part_w(p: Array) -> float:
	match String(p[0]):
		"pic":
			return 26.0
		"name":
			return minf(110.0, _tw(String(p[1]), 14) + 2.0)
		"ass":
			return minf(96.0, _tw(String(p[1]), 12) + 2.0)
		"tex":
			return _tex_sz(p[1]).x
		"zone":
			return 18.0
		"bomb":
			return 20.0
		"icon":
			return 20.0
	return 0.0

## recados da equipe (mensagens táticas e marcações): "Nome: Preciso de cura", na cor de quem mandou
func _draw_comms(at: Vector2) -> void:
	var P = main.get("pings")
	if P == null or P.msgs.is_empty():
		return
	var M := _mates()
	var now := Time.get_ticks_msec()
	var y := at.y
	var tr := _tat_rect()
	for m in P.msgs:
		var age := float(now - int(m.t)) / 1000.0
		var a := clampf((7.0 - age) / 1.0, 0.0, 1.0)
		var col := _ping_col({"mine": m.mine, "by": m.by}, M)
		var who := Game.t("Você") if m.mine else String(m.by)
		var txt := Game.t(String(m.text))
		var tex := _ptex(String(m.get("type", "")))
		var w := 34.0 + _tw(who + ": " + txt, 14) + 10.0
		if tr.size.x > 0.0 and Rect2(at.x, y, w, 26).intersects(tr):
			y += 30.0                          # passaria por cima da roda da luneta tática
			continue
		draw_rect(Rect2(at.x, y, w, 26), Color(0.04, 0.05, 0.07, 0.6 * a))
		draw_rect(Rect2(at.x, y, 3, 26), Color(col.r, col.g, col.b, a))
		if tex:
			draw_texture_rect(tex, Rect2(at.x + 8, y + 3, 20, 20), false, Color(1, 1, 1, a))
		draw_string(font, Vector2(at.x + 34, y + 18), who + ":", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col.r, col.g, col.b, a))
		var ww := _tw(who + ": ", 14)
		draw_string(font, Vector2(at.x + 34 + ww, y + 18), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, a))
		y += 30.0

var _ptexs := {}
func _ptex(type: String) -> Texture2D:
	var path := ""
	if type == "":
		path = "res://assets/icons/hud/pin.svg"
	else:
		var P = main.get("pings")
		path = String(P.TYPES[type][1]) if P and P.TYPES.has(type) else ""
	if path == "":
		return null
	if not _ptexs.has(path):
		_ptexs[path] = load(path) if ResourceLoader.exists(path) else null
	return _ptexs[path]

# ---------------- itens marcados para a equipe ----------------
func _pings() -> Array:
	var P = main.get("pings")
	return P.list if P else []

## cor de quem marcou: o número dele na equipe (1 = você)
func _ping_col(pg: Dictionary, M: Array) -> Color:
	if pg.mine:
		return NUM_COL[0]
	for e in M:
		if String(e.name) == String(pg.by):
			return NUM_COL[(int(e.n) - 1) % NUM_COL.size()]
	return NUM_COL[1]

func _diamond(at: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)])
	_ci.draw_colored_polygon(pts, col)
	_ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.7), 1.5, true)

## em cima do item: quadro com o ícone, o nome do item, quem marcou e a distância
var _pi := {}                              # item ("#" + chave) ou tipo -> [ícone, nome traduzido, largura do nome (15)]
var _pi_l: Array = []                      # língua e nomes de jogadores dos nomes guardados no _pi
func _draw_pings3d() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or player == null:
		return
	var F = main.get("feed")
	var M := _mates()
	var vs := get_viewport_rect().size
	var lk := [LG.atual, LG.nomes.size()]
	if lk != _pi_l:
		_pi_l = lk
		_pi.clear()                            # língua (ou nomes de jogadores) mudou: nomes traduzidos de novo
	for pg in _pings():
		var pos: Vector3 = pg.pos
		var w := pos + Vector3(0, 1.1, 0)
		if cam.is_position_behind(w):
			continue
		var sp := cam.unproject_position(w).clamp(Vector2(90, 70), vs - Vector2(90, 120))
		var col := _ping_col(pg, M)
		var key := String(pg.key)
		var ptype := String(pg.get("type", ""))
		# ícone, nome e largura do nome: os mesmos para o mesmo item/tipo (feitos uma vez)
		var ck := ptype if ptype != "" else "#" + key
		var info: Array = _pi.get(ck, [])
		if info.is_empty():
			var t2: Texture2D = null
			var nm := ""
			if ptype == "":
				var ip := "res://assets/icons/loot/%s.png" % key.replace(":", "_")
				t2 = load(ip) if ResourceLoader.exists(ip) else null
				nm = Game.t(load("res://scripts/items.gd").label(key))
			else:
				t2 = _ptex(ptype)
				nm = Game.t(String(main.pings.TYPES[ptype][0]))
			info = [t2, nm, font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x]
			_pi[ck] = info
		var tex: Texture2D = info[0]
		var iname: String = info[1]
		if ptype == "enemy":
			col = Color(0.95, 0.22, 0.2)
		var d: float = (player.global_position as Vector3).distance_to(pos)
		var sub := "%s · %s" % [Game.t("Você") if pg.mine else String(pg.by), Game.dist(d, 1)]
		var tw := maxf(float(info[2]), font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
		var box := Rect2(sp + Vector2(-(48 + tw) * 0.5 - 6, -50), Vector2(48 + tw + 16, 44))
		draw_rect(box, Color(0.04, 0.05, 0.06, 0.78))
		draw_rect(Rect2(box.position, Vector2(4, box.size.y)), col)
		draw_rect(box, Color(col.r, col.g, col.b, 0.9), false, 1.5)
		if tex:
			draw_texture_rect(tex, Rect2(box.position + Vector2(8, 4), Vector2(36, 36)), false)
		draw_string(font, box.position + Vector2(50, 19), iname, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		draw_string(font, box.position + Vector2(50, 36), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		# pontinha apontando para o item
		draw_colored_polygon(PackedVector2Array([sp + Vector2(-7, -6), sp + Vector2(7, -6), sp + Vector2(0, 4)]), col)

## marcação no meio do mundo: alfinete em cima do lugar e a distância
func _draw_mark3d() -> void:
	if mark == Vector3.INF or player == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var w := mark + Vector3(0, 2.0, 0)
	if cam.is_position_behind(w):
		return
	var sp := cam.unproject_position(w)
	var vs := get_viewport_rect().size
	sp = sp.clamp(Vector2(30, 60), vs - Vector2(30, 60))
	_draw_pin(sp, 34.0)
	var d: float = (player.global_position as Vector3).distance_to(mark)
	var txt := ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else ("%d m" % int(d))
	draw_string(font, sp + Vector2(-30, 26), txt, HORIZONTAL_ALIGNMENT_CENTER, 60, 15, YEL)

func _draw_pin(at: Vector2, s: float) -> void:
	if _pin:
		_ci.draw_texture_rect(_pin, Rect2(at - Vector2(s * 0.5, s), Vector2(s, s)), false, YEL)
	else:
		_ci.draw_circle(at, s * 0.25, YEL)

func num_col(n: int) -> Color:
	return NUM_COL[(n - 1) % NUM_COL.size()]

func _num_dot(at: Vector2, n: int, rad: float, down := false, dead := false) -> void:
	var col: Color = NUM_COL[(n - 1) % NUM_COL.size()]
	if dead:
		col = Color(0.45, 0.45, 0.45)
	_ci.draw_circle(at, rad + 1.5, Color(0, 0, 0, 0.6))
	_ci.draw_circle(at, rad, col)
	if down:
		_ci.draw_arc(at, rad + 3.0, 0, TAU, 24, Color(1, 0.3, 0.25), 2.0, true)
	_ci.draw_string(font, at + Vector2(-rad, rad * 0.55), str(n), HORIZONTAL_ALIGNMENT_CENTER, rad * 2.0, int(rad * 1.45), Color(0.06, 0.06, 0.06))

func _arrow(at: Vector2, d: Vector2, s: float) -> void:
	var dn := d.normalized()
	var sd := Vector2(-dn.y, dn.x)
	var pts := PackedVector2Array([at + dn * s, at - dn * s * 0.7 + sd * s * 0.75, at - dn * s * 0.3, at - dn * s * 0.7 - sd * s * 0.75])
	_ci.draw_colored_polygon(pts, YEL)
	_ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.7), 1.5, true)

## círculo só na parte que fica dentro do minimapa
var _unit := PackedVector2Array()          # (cos, sin) dos 96 pontos do círculo, feitos uma vez (os mesmos valores)
func _clip_circle(r: Rect2, c: Vector2, rad: float, col: Color, w: float) -> void:
	# cada trecho contínuo do círculo que fica dentro do minimapa vira UM draw_polyline
	# (antes eram até 96 draw_line com antialias por círculo, a cada quadro)
	if rad < 1.0:
		return
	var n := 96
	# anel que não cruza o quadrado (todo fora dele, ou o quadrado todo dentro do anel): nenhum ponto cai dentro e
	# nada seria desenhado (1 px de folga; o arredondamento dos pontos é de ~0,0001 px)
	var nx := clampf(c.x, r.position.x, r.end.x) - c.x
	var ny := clampf(c.y, r.position.y, r.end.y) - c.y
	var fx := maxf(absf(c.x - r.position.x), absf(c.x - r.end.x))
	var fy := maxf(absf(c.y - r.position.y), absf(c.y - r.end.y))
	if rad + 1.0 < sqrt(nx * nx + ny * ny) or rad - 1.0 > sqrt(fx * fx + fy * fy):
		return
	if _unit.is_empty():
		_unit.resize(n)
		for i in n:
			var a := TAU * i / n
			_unit[i] = Vector2(cos(a), sin(a))
	var pts := PackedVector2Array()
	pts.resize(n)
	# anel todo dentro do quadrado (1 px de folga): todos os pontos dentro, a mesma linha fechada de sempre
	if c.x - rad - 1.0 > r.position.x and c.x + rad + 1.0 < r.end.x and c.y - rad - 1.0 > r.position.y and c.y + rad + 1.0 < r.end.y:
		for i in n:
			pts[i] = c + _unit[i] * rad
		pts.append(pts[0])
		_ci.draw_polyline(pts, col, w, true)
		return
	var k := -1                 # primeiro ponto fora do minimapa (o trecho começa depois dele)
	for i in n:
		pts[i] = c + _unit[i] * rad
		if k < 0 and not r.has_point(pts[i]):
			k = i
	if k < 0:                   # círculo inteiro dentro: uma linha fechada só
		pts.append(pts[0])
		_ci.draw_polyline(pts, col, w, true)
		return
	var run := PackedVector2Array()
	for j in range(1, n + 1):   # termina em pts[k], que está fora: o último trecho sempre fecha
		var q := pts[(k + j) % n]
		if r.has_point(q):
			run.append(q)
		elif not run.is_empty():
			if run.size() >= 2:
				_ci.draw_polyline(run, col, w, true)
			run.clear()

var _shop_c: Array = []
var _shop_n := -1
func _shop_pts() -> Array:
	var ms = main.get("shops") if main else null
	if not ms:
		return []
	var n: int = (ms.shops as Array).size()
	if n != _shop_n:                           # lojas só entram no setup e não andam: a mesma lista até o número mudar
		_shop_n = n
		_shop_c = ms.points()
	return _shop_c

# ---------------- mapa grande ----------------
## fundo, foto e nomes dos lugares (só mudam com o tamanho da tela e a língua: _big_k)
func _draw_big() -> void:
	var vs := get_viewport_rect().size
	_big_k = [vs, LG.atual, LG.nomes.size()]
	big.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.03, 0.04, 0.82))
	var r := _big_rect()
	if BIG_HALF > 0.0:
		var tsz := tex.get_size()
		var a := uv(-BIG_HALF, -BIG_HALF) * tsz
		big.draw_texture_rect_region(tex, r, Rect2(a, uv(BIG_HALF, BIG_HALF) * tsz - a))
	else:
		big.draw_texture_rect(tex, r, false)
	var to := func(x: float, z: float) -> Vector2: return r.position + uvb(x, z) * r.size
	# nomes dos lugares
	for pl in PLACES:
		var q: Vector2 = to.call(float(pl[1]), float(pl[2]))
		var nm: String = Game.t(pl[0])
		big.draw_string_outline(font, q + Vector2(-80, -8), nm, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 4, Color(0, 0, 0, 0.75))
		big.draw_string(font, q + Vector2(-80, -8), nm, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color(1, 1, 1, 0.95))

## o que muda no mapa grande (big_dyn, por cima do desenho do big): zona, lojinhas, marcação, itens marcados,
## parceiros, a seta do jogador e a moldura
func _draw_big_dyn() -> void:
	var r := _big_rect()
	var to := func(x: float, z: float) -> Vector2: return r.position + uvb(x, z) * r.size
	var k := r.size.x / (_bh() * 2.0)
	# zona azul (loot bom) e zona vermelha (bombardeio)
	_zonas_big(to, k)
	# zona
	var zn = main.get("zone")
	if zn:
		big_dyn.draw_arc(to.call(zn.center.x, zn.center.y), float(zn.radius) * k, 0, TAU, 128, Color(0.3, 0.62, 1.0, 0.95), 2.5, true)
		var nc: Vector2 = zn.next_center()
		big_dyn.draw_arc(to.call(nc.x, nc.y), zn.next_radius() * k, 0, TAU, 128, Color(1, 1, 1, 0.9), 1.5, true)
	# caminho do avião (no avião e na queda)
	_draw_route(big_dyn, to, r, 15.0)
	# lojinhas
	for sp in _shop_pts():
		var qs: Vector2 = to.call(sp.x, sp.z)
		_draw_cart(big_dyn, qs, 32.0)
	_zonas_big(to, k, true)
	# marcação
	if mark != Vector3.INF:
		var mp: Vector2 = to.call(mark.x, mark.z)
		if _pin:
			big_dyn.draw_texture_rect(_pin, Rect2(mp - Vector2(17, 34), Vector2(34, 34)), false, YEL)
	# itens marcados
	var MM := _mates()
	for pg in _pings():
		var q1: Vector2 = to.call((pg.pos as Vector3).x, (pg.pos as Vector3).z)
		var c1 := Color(0.95, 0.22, 0.2) if String(pg.get("type", "")) == "enemy" else _ping_col(pg, MM)
		big_dyn.draw_colored_polygon(PackedVector2Array([q1 + Vector2(0, -9), q1 + Vector2(9, 0), q1 + Vector2(0, 9), q1 + Vector2(-9, 0)]), c1)
	# tiros ouvidos (tiros.gd); de longe, um círculo fraco mostra a área onde pode estar quem atirou
	var tr = main.get("tiros") if main else null
	if tr != null and is_instance_valid(tr):
		for m in tr.marcas():
			var tp: Vector3 = m.p
			var q3: Vector2 = to.call(tp.x, tp.z)
			var a3 := float(m.a)
			var cor: Color = TIROS.COR_SIL if bool(m.sil) else TIROS.COR
			if float(m.d) > TIROS.EXATO:
				var ra := float(m.d) * TIROS.ERRO * k
				if ra > 13.0:
					big_dyn.draw_circle(q3, ra, Color(cor, 0.13 * a3))
					big_dyn.draw_arc(q3, ra, 0, TAU, 48, Color(cor, 0.5 * a3), 1.5, true)
			TIROS.anel(big_dyn, q3, 11.0, 36.0, m)
			TIROS.icone(big_dyn, q3, 10.0, m)
	# parceiros e o jogador
	for e in _mates():
		if e.dead or e.pos == Vector3.INF:
			continue
		var q2: Vector2 = to.call(e.pos.x, e.pos.z)
		var col: Color = NUM_COL[(int(e.n) - 1) % NUM_COL.size()]
		big_dyn.draw_circle(q2, 10.0, Color(0, 0, 0, 0.6))
		big_dyn.draw_circle(q2, 8.5, col)
		big_dyn.draw_string(font, q2 + Vector2(-9, 5), str(int(e.n)), HORIZONTAL_ALIGNMENT_CENTER, 18, 12, Color(0.06, 0.06, 0.06))
	var p: Vector3 = player.global_position
	var pp: Vector2 = to.call(p.x, p.z)
	var dn := Vector2(-sin(player.yaw), -cos(player.yaw))
	var sd := Vector2(-dn.y, dn.x)
	var s := 13.0
	var pts := PackedVector2Array([pp + dn * s, pp - dn * s * 0.7 + sd * s * 0.75, pp - dn * s * 0.3, pp - dn * s * 0.7 - sd * s * 0.75])
	big_dyn.draw_colored_polygon(pts, YEL)
	big_dyn.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.8), 1.5, true)
	big_dyn.draw_rect(r, Color(1, 1, 1, 0.5), false, 2.0)

## caminho do avião: tracejado do começo ao fim (o que ele já passou fica apagado) e, depois do salto, o aviãozinho
## onde ele está. Aparece enquanto o jogador está no avião ou caindo; pôs o pé no chão, some
func _draw_route(ci: CanvasItem, to: Callable, r: Rect2, s: float) -> void:
	var dr = main.get("drop") if main else null
	if dr == null or not is_instance_valid(dr):
		return
	var dentro := bool(dr.get("player_in"))
	if not dentro and (player.dead or player.is_on_floor()):
		return
	var a: Vector2 = dr.start
	var d: Vector2 = dr.dir
	var b: Vector2 = a + d * float(dr.speed) * float(dr.total)
	var cp: Vector3 = dr.pos()
	var qa: Vector2 = to.call(a.x, a.y)
	var qb: Vector2 = to.call(b.x, b.y)
	var qc: Vector2 = to.call(cp.x, cp.z)
	var s1 := _clip_seg(qa, qc, r)
	if s1.size() == 2:
		ci.draw_dashed_line(s1[0], s1[1], Color(1, 1, 1, 0.35), 2.0, 8.0)
	var s2 := _clip_seg(qc, qb, r)
	if s2.size() == 2:
		ci.draw_dashed_line(s2[0], s2[1], Color(1, 1, 1, 0.95), 3.0, 12.0)
	if not dentro and r.grow(-s * 0.5).has_point(qc):
		var sd := Vector2(-d.y, d.x)
		var pts := PackedVector2Array([qc + d * s, qc - d * s * 0.55 + sd * s * 0.9, qc - d * s * 0.25, qc - d * s * 0.55 - sd * s * 0.9])
		ci.draw_colored_polygon(pts, Color(1, 1, 1))
		ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.7), 1.2, true)

## pedaço do segmento p0-p1 que fica dentro do retângulo ([] se nada fica)
func _clip_seg(p0: Vector2, p1: Vector2, r: Rect2) -> PackedVector2Array:
	var t0 := 0.0
	var t1 := 1.0
	var d := p1 - p0
	for e in [[-d.x, p0.x - r.position.x], [d.x, r.end.x - p0.x], [-d.y, p0.y - r.position.y], [d.y, r.end.y - p0.y]]:
		var pp: float = e[0]
		var qq: float = e[1]
		if absf(pp) < 0.000001:
			if qq < 0.0:
				return PackedVector2Array()
		else:
			var tt := qq / pp
			if pp < 0.0:
				t0 = maxf(t0, tt)
			else:
				t1 = minf(t1, tt)
			if t0 > t1:
				return PackedVector2Array()
	return PackedVector2Array([p0 + d * t0, p0 + d * t1])

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("minimapa", t0)

func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	_draw_dz()
	preload("res://scripts/perf.gd").add("minimapa desenho", t0)
