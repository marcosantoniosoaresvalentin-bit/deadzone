## Pager da Central de Suprimentos (modelo 3D enviado pelo dono do jogo). Botão do pager no HUD:
##  - o personagem guarda a arma, a câmera vai para a 1ª pessoa e o pager sobe na mão direita dele (o braço
##    do próprio personagem, gun.gd _pager_pose) até a frente
##    da câmera; a tela de cristal líquido mostra DEADZONE, CENTRAL DE SUPRIMENTOS, os pedidos com preço e o saldo.
##  - os botões do próprio aparelho são tocáveis: seta para cima, seta para baixo, OK e voltar (o vermelho).
##    Voltar no menu fecha o pager; na confirmação, desiste.
##  - aberto não dá para atirar; caiu, morreu, entrou em veículo ou corda: fecha na hora. Ao fechar a arma volta.
## A tela é desenhada numa SubViewport pequena que só redesenha quando algo muda (leve no celular).
extends Node3D

const DZSupply = preload("res://scripts/supply.gd")
const MODEL := "res://assets/pager/pager.glb"
const S := 0.17                                     # escala do modelo (fica com ~17 cm de altura)
const REST := Vector3(0.0, -0.058, -0.228)          # posição na frente da câmera (aberto)
const HIDE := Vector3(0.07, -0.36, -0.22)           # guardado (embaixo da tela)
const TILT := -0.17                                 # topo um pouco para longe (como quem segura para ler)
const LCD_C := Vector3(0.0935, 0.0137, 0.0)         # centro da tela no modelo (frente = +X)
const LCD_SZ := Vector2(0.468, 0.376)
const LCD_PX := Vector2i(512, 412)
## botões no modelo: [y, z, largura, altura] (z positivo = esquerda de quem olha)
const BTN := {"up": [-0.264, 0.1485, 0.1, 0.066], "down": [-0.338, 0.1485, 0.1, 0.066], "ok": [-0.267, -0.0055, 0.13, 0.07], "back": [-0.267, -0.165, 0.1, 0.07]}
const BTN_X := 0.119
const KINDS := ["air", "car", "moto", "rev"]
const NAMES := {"air": "AIRDROP", "car": "VEÍCULO", "moto": "MOTOCICLETA", "rev": "SALVAR"}
const ICONS := {"air": "chute", "car": "car", "moto": "moto", "rev": "revive"}
const INK := Color(0.07, 0.15, 0.08)
const LCD_BG := Color(0.6, 0.76, 0.52)

var player
var supply
var hud                            # DZHud (toques)
var layer: Control                 # onde ficam os retângulos de toque (hud_combat)
var is_open := false
var anim := 0.0                    # 0 guardado .. 1 na frente
var _pose_guardada := false        # já escondido na pose de guardar (anim = 0): a pose não muda até abrir de novo
var root: Node3D
var model: Node3D
var vp: SubViewport
var lcd: Control
var touch := {}                    # nome do botão -> Control invisível em cima dele na tela
var flash := {}                    # nome -> MeshInstance3D (sombra do botão apertado)
var flash_t := {}
var st := "menu"                   # menu, confirm, wait, msg; salvar: rev (lista), rconfirm
var rsel := 0                      # parceiro escolhido na lista do SALVAR
var rtg := {}                      # parceiro do salvamento sendo confirmado/pedido {id, n}
var msg_back := "menu"             # para onde a mensagem volta
var sel := 0
var msg: Array = []
var msg_t := 0.0
var msg_ok := false
var prev := -1                     # arma que estava na mão
var _redraw_t := 0.0
var _icons := {}
var _coin_tex: Texture2D

func setup(p, sup, h, lay: Control) -> void:
	player = p
	supply = sup
	hud = h
	layer = lay
	player.pager_node = self
	supply.on_result = _on_result
	for k in ICONS:
		_icons[k] = load("res://assets/icons/hud/%s.svg" % ICONS[k])
	_coin_tex = load("res://assets/ui/moeda_dz.png")
	# montado agora (atrás da tela de carregamento) e escondido até abrir: antes o modelo era lido e os materiais
	# montados na primeira vez que o jogador abria o pager, no meio da partida
	if player.cam != null:
		_build()

func can_open() -> bool:
	return player != null and not player.dead and not player.downed and player.veh == null and player.rope.is_empty() \
		and player.air == DZPlayer.Air.NONE and player.reviving == null and not bool(player.get_parent().get("ended"))

func toggle() -> void:
	if is_open:
		close()
	else:
		open()

func open() -> void:
	if is_open or not can_open():
		return
	if root == null:
		_build()
	if player.emote != "":
		player.stop_emote()
	if player.using != "":
		player.cancel_use()
	prev = player._holster()
	player.pager_on = true
	is_open = true
	st = "menu"
	root.visible = true
	_dirty()
	supply.beep(true)

func close(restore := true) -> void:
	if not is_open:
		return
	is_open = false
	player.pager_on = false
	if st in ["confirm", "rev", "rconfirm"]:
		st = "menu"
	for k in touch:
		(touch[k] as Control).visible = false
	if restore:
		player._unholster(prev)
	prev = -1

# ---------------- montar ----------------
func _build() -> void:
	root = Node3D.new()
	player.cam.add_child(root)
	model = (load(MODEL) as PackedScene).instantiate()
	root.add_child(model)
	model.transform.basis = Basis(Vector3.RIGHT, TILT) * Basis(Vector3.UP, -PI * 0.5) * Basis().scaled(Vector3.ONE * S)
	for mi in model.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# tela: SubViewport desenhada por cima da tela do modelo
	vp = SubViewport.new()
	vp.size = LCD_PX
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	lcd = Control.new()
	lcd.size = Vector2(LCD_PX)
	lcd.draw.connect(_draw_lcd)
	vp.add_child(lcd)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = LCD_SZ
	q.mesh = qm
	q.position = LCD_C
	q.rotation.y = PI * 0.5                          # o quad olha para +Z; a tela do modelo olha para +X
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = vp.get_texture()
	mat.albedo_color = Color(0.93, 0.95, 0.9)
	q.material_override = mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(q)
	# sombra rápida quando um botão é apertado
	for k in BTN:
		var b: Array = BTN[k]
		var f := MeshInstance3D.new()
		var fm := QuadMesh.new()
		fm.size = Vector2(float(b[2]), float(b[3]))
		f.mesh = fm
		f.position = Vector3(BTN_X + 0.004, float(b[0]), float(b[1]))
		f.rotation.y = PI * 0.5
		var m2 := StandardMaterial3D.new()
		m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m2.albedo_color = Color(1.0, 0.85, 0.3, 0.38)
		f.material_override = m2
		f.visible = false
		model.add_child(f)
		flash[k] = f
		# toque: retângulo invisível que acompanha o botão na tela
		var c := Control.new()
		c.size = Vector2(60, 40)
		c.visible = false
		layer.add_child(c)
		var key: String = k
		hud.tb(c, {"down": func(): _press(key)})
		touch[k] = c
	root.position = HIDE
	root.visible = false

func _press(k: String) -> void:
	if not is_open or anim < 0.6:
		return
	flash_t[k] = 0.14
	(flash[k] as Node3D).visible = true
	if supply.battery() <= 0:
		# sem bateria: só o voltar funciona (fecha); o resto não faz nada
		if k == "back":
			close()
		return
	supply.beep(k != "back")
	match st:
		"menu":
			match k:
				"up":
					sel = (sel + KINDS.size() - 1) % KINDS.size()
				"down":
					sel = (sel + 1) % KINDS.size()
				"ok":
					var kind: String = KINDS[sel]
					if kind == "rev":
						if _dead().is_empty():
							_msg(["NENHUM PARCEIRO", "ELIMINADO"], false)
						else:
							st = "rev"
							rsel = 0
					elif not supply.available(kind):
						_msg(["MOTOCICLETA", "INDISPONÍVEL"], false)
					elif supply.cooldown_left() > 0.0:
						_msg(["RECARGA", ""], false)
					elif supply.coins() < supply.price(kind):
						_msg(["SALDO", "INSUFICIENTE"], false)
					else:
						st = "confirm"
				"back":
					close()
					return
		"confirm":
			match k:
				"ok":
					st = "wait"                      # a resposta pode chegar na hora (fora do online ou sendo o dono)
					var why: String = supply.request(KINDS[sel])
					if why != "":
						_reason(why)
				"back":
					st = "menu"
		"rev":
			var D := _dead()
			match k:
				"up":
					if not D.is_empty():
						rsel = (rsel + D.size() - 1) % D.size()
				"down":
					if not D.is_empty():
						rsel = (rsel + 1) % D.size()
				"ok":
					if D.is_empty():
						_msg(["NENHUM PARCEIRO", "ELIMINADO"], false)
					else:
						var m: Dictionary = D[clampi(rsel, 0, D.size() - 1)]
						var why: String = supply.rev_block(String(m.id))
						if why != "":
							rtg = m
							_reason(why)
							msg_back = "rev"
						elif supply.coins() < supply.rev_price(String(m.id)):
							_msg(["SALDO", "INSUFICIENTE"], false)
							msg_back = "rev"
						else:
							rtg = m
							st = "rconfirm"
				"back":
					st = "menu"
		"rconfirm":
			match k:
				"ok":
					st = "wait"
					var why2: String = supply.request("rev", String(rtg.get("id", "")))
					if why2 != "":
						_reason(why2)
						msg_back = "rev"
				"back":
					st = "rev"
		"msg":
			if k == "back" or k == "ok":
				st = msg_back if msg_back != "rev" or not _dead().is_empty() else "menu"
		"wait":
			if k == "back":
				close()
				return
	_dirty()

func _msg(lines: Array, ok: bool) -> void:
	msg = lines
	msg_ok = ok
	msg_t = 2.6
	st = "msg"
	msg_back = "menu"
	_dirty()

## parceiros eliminados que dá para salvar (main.gd), sempre na mesma ordem
func _dead() -> Array:
	var m = supply.main if supply else null
	if m == null or not m.has_method("dead_mates"):
		return []
	return m.dead_mates()

func _reason(why: String) -> void:
	match why:
		"SALDO":
			_msg(["SALDO", "INSUFICIENTE"], false)
		"RECARGA":
			_msg(["RECARGA", ""], false)
		"AGUARDE":
			_msg(["PEDIDO EM", "ANDAMENTO"], false)
		"INDISPONIVEL":
			_msg(["MOTOCICLETA", "INDISPONÍVEL"], false)
		"SEM LUGAR":
			_msg(["SEM LUGAR LIVRE", "PARA O VEÍCULO"], false)
		"ESGOTADO":
			_msg(["VEÍCULOS", "ESGOTADOS"], false)
		"SEM SINAL":
			_msg(["SEM SINAL", "MOEDAS DEVOLVIDAS"], false)
		"SEM BATERIA":
			_dirty()
		"LIMITE":
			_msg(["LIMITE DE", "SALVAMENTOS"], false)
		"ESPERA":
			_msg(["AGUARDE", ""], false)
		"VIVO":
			_msg(["PARCEIRO NÃO ESTÁ", "MAIS ELIMINADO"], false)
		"PRECO":
			_msg(["PREÇO MUDOU", "MOEDAS DEVOLVIDAS"], false)
		"OK_rev":
			_msg(["PARCEIRO SALVO", "CAINDO DO CÉU"], true)
		"OK_air":
			_msg(["PEDIDO ACEITO", "AVIÃO A CAMINHO"], true)
		"OK_car":
			_msg(["PEDIDO ACEITO", "VEÍCULO ENTREGUE"], true)
		"OK_moto":
			_msg(["PEDIDO ACEITO", "MOTO ENTREGUE"], true)
		_:
			_msg(["PEDIDO RECUSADO", ""], false)

func _on_result(_ok: bool, why: String) -> void:
	_reason(why)

func _dirty() -> void:
	if vp:
		lcd.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE

# ---------------- todo quadro ----------------
## aviso na tela (ao lado do botão do pager) quando a bateria fica fraca e quando acaba
var _said := {}
var _note: Control
var _note_t := 0.0
func _battery_tick(dt: float) -> void:
	var b: int = supply.battery()
	var k := ""
	if b <= 0 and not _said.has("0"):
		k = "0"
	elif b <= DZSupply.LOW and b > 0 and not _said.has("low"):
		k = "low"
	if k != "":
		_said[k] = true
		if k == "0":
			_said["low"] = true
		_show_note("PAGER SEM BATERIA" if k == "0" else "BATERIA DO PAGER FRACA", b)
	if _note and _note_t > 0.0:
		_note_t -= dt
		_note.modulate.a = clampf(_note_t / 0.5, 0.0, 1.0)
		_note.visible = _note_t > 0.0

func _show_note(text: String, b: int) -> void:
	if _note == null:
		_note = Control.new()
		_note.size = Vector2(300, 46)
		_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_note)
		hud._corner(_note, 1, 0, Vector2(-290 - 312, 235))
		var bg := DZUI.panel(_note, Vector2.ZERO, _note.size, Color(0.05, 0.05, 0.06, 0.82), 6, Color(0.95, 0.3, 0.25, 0.9))
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Control.new()
		ic.position = Vector2(12, 12)
		ic.size = Vector2(40, 22)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.draw.connect(func():
			var lv: int = supply.battery()
			ic.draw_rect(Rect2(0, 0, 36, 22), Color(0.95, 0.3, 0.25), false, 2.5)
			ic.draw_rect(Rect2(36, 6, 4, 10), Color(0.95, 0.3, 0.25))
			if lv > 0:
				ic.draw_rect(Rect2(4, 4, maxf(3.0, 28.0 * lv / 100.0), 14), Color(0.95, 0.3, 0.25)))
		_note.add_child(ic)
		var lb := DZUI.label(_note, "", Vector2(62, 10), 18, Color.WHITE, false, true)
		lb.name = "t"
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_note.get_node("t") as Label).text = text
	for ch in _note.get_children():
		(ch as CanvasItem).queue_redraw()
	_note_t = 5.0
	_note.visible = true
	_note.modulate.a = 1.0
	supply.beep(false)
	_dirty()

func _process_dz(dt: float) -> void:
	_battery_tick(dt)
	if is_open and not can_open():
		close(not player.dead and not player.downed)
	if root == null:
		return
	anim = move_toward(anim, 1.0 if is_open else 0.0, dt * (3.2 if is_open else 4.5))
	# guardado e escondido: a pose seria a mesma todo quadro (HIDE e a rotação de k = 0); só refaz quando muda
	if anim > 0.0 or root.visible or not _pose_guardada:
		var k := anim * anim * (3.0 - 2.0 * anim)
		root.position = HIDE.lerp(REST, k)
		root.rotation = Vector3(-0.9 * (1.0 - k), 0.35 * (1.0 - k), 0.25 * (1.0 - k))
		# balança de leve com a respiração/andar
		var tt := Time.get_ticks_msec() / 1000.0
		var walk := minf(1.0, Vector2(player.velocity.x, player.velocity.z).length() / 3.0)
		root.position += Vector3(sin(tt * 1.3) * 0.0012 + sin(tt * 7.0) * 0.003 * walk, sin(tt * 1.7) * 0.0012 + absf(sin(tt * 7.0)) * 0.003 * walk, 0) * k
		root.visible = anim > 0.001
		_pose_guardada = anim <= 0.0 and not root.visible
	if not flash_t.is_empty():            # keys() criava uma lista nova todo quadro, mesmo vazio
		for f in flash_t.keys():
			flash_t[f] = float(flash_t[f]) - dt
			if float(flash_t[f]) <= 0.0:
				(flash[f] as Node3D).visible = false
				flash_t.erase(f)
	if st == "msg":
		msg_t -= dt
		if msg_t <= 0.0:
			st = msg_back if msg_back != "rev" or not _dead().is_empty() else "menu"
			_dirty()
	_redraw_t -= dt
	if _redraw_t <= 0.0 and is_open:
		_redraw_t = 0.2 if supply.battery() <= DZSupply.LOW else 0.5   # saldo, recarga e bateria mudam sozinhos
		_dirty()
	# toques: cada botão do aparelho ganha um retângulo na tela
	var cam: Camera3D = player.cam
	for n in touch:
		var c: Control = touch[n]
		c.visible = is_open and anim > 0.95
		if not c.visible:
			continue
		var b: Array = BTN[n]
		var hw := float(b[2]) * 0.5 + 0.02
		var hh := float(b[3]) * 0.5 + 0.02
		var r := Rect2()
		var first := true
		for o in [Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(-hw, hh), Vector2(hw, hh)]:
			var wp: Vector3 = model.global_transform * Vector3(BTN_X, float(b[0]) + o.y, float(b[1]) + o.x)
			var sp := cam.unproject_position(wp)
			if first:
				r = Rect2(sp, Vector2.ZERO)
				first = false
			else:
				r = r.expand(sp)
		c.position = r.position - layer.global_position
		c.size = r.size

# ---------------- tela ----------------
## bateria do topo: corpo preto, a carga numa cor transparente por cima e o número (sem %) em branco no meio.
## Fraca (15 ou menos) a carga pisca.
func _draw_battery(c: Control, ft: Font, r: Rect2) -> void:
	var b: int = supply.battery()
	var dead := b <= 0
	var edge := Color(0.45, 0.45, 0.42) if dead else INK
	c.draw_rect(r, Color(0.04, 0.05, 0.04))
	c.draw_rect(r, edge, false, 3.0)
	c.draw_rect(Rect2(r.end.x, r.position.y + r.size.y * 0.3, 6, r.size.y * 0.4), edge)
	var low := b <= DZSupply.LOW
	var blink := low and (Time.get_ticks_msec() / 400) % 2 == 0
	if b > 0 and not blink:
		var inner := r.grow(-5.0)
		inner.size.x *= float(b) / 100.0
		var col := Color(1.0, 0.35, 0.3, 0.45) if low else Color(0.75, 0.95, 0.7, 0.38)
		c.draw_rect(inner, col)
	var s := str(b)
	var fs := 32
	var sw := ft.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(ft, Vector2(r.position.x + (r.size.x - sw) * 0.5, r.position.y + r.size.y * 0.5 + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

## a moeda DZ da partida (a mesma do HUD; a da loja é outra)
func _coin(c: Control, at: Vector2, r: float, ink: Color) -> void:
	if _coin_tex == null:
		_coin_tex = load("res://assets/ui/moeda_dz.png")
	var rr := r * 1.25
	c.draw_texture_rect(_coin_tex, Rect2(at - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, Color(1, 1, 1, ink.a))

func _draw_lcd() -> void:
	var c := lcd
	var W := float(LCD_PX.x)
	var H := float(LCD_PX.y)
	var f: Font = Game.font_body if Game.font_body else ThemeDB.fallback_font
	var ft: Font = Game.font_title if Game.font_title else f
	if supply.battery() <= 0:
		# bateria acabou: liga, mas a tela fica preta e sem sinal
		c.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.025, 0.02))
		c.draw_string(ft, Vector2(0, H * 0.5 + 4), Game.t("SEM SINAL"), HORIZONTAL_ALIGNMENT_CENTER, W, 52, Color(0.92, 0.92, 0.9))
		_draw_battery(c, ft, Rect2(W - 146, 9, 108, 44))
		return
	c.draw_rect(Rect2(0, 0, W, H), LCD_BG)
	# leve sombreado de cristal líquido nas bordas
	for i in 6:
		c.draw_rect(Rect2(i * 2, i * 2, W - i * 4, H - i * 4), Color(0.2, 0.3, 0.18, 0.05), false, 2.0)
	# topo: logo, sinal e bateria
	c.draw_colored_polygon(PackedVector2Array([Vector2(22, 46), Vector2(36, 18), Vector2(50, 46), Vector2(44, 46), Vector2(36, 30), Vector2(28, 46)]), INK)
	c.draw_string(ft, Vector2(60, 44), "DEADZONE", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, INK)
	for i in 4:
		var bh := 6.0 + i * 5.0
		c.draw_rect(Rect2(W - 192 + i * 9, 46 - bh, 6, bh), INK)
	_draw_battery(c, ft, Rect2(W - 146, 9, 108, 44))
	c.draw_line(Vector2(14, 58), Vector2(W - 14, 58), INK, 2.0)
	c.draw_string(ft, Vector2(0, 98), Game.t("SALVAR PARCEIRO" if st in ["rev", "rconfirm"] or (st == "msg" and msg_back == "rev") else "CENTRAL DE SUPRIMENTOS"), HORIZONTAL_ALIGNMENT_CENTER, W, 30, INK)
	var bal: int = supply.coins()
	if st == "menu":
		for i in KINDS.size():
			var kind: String = KINDS[i]
			var y := 112.0 + i * 56.0
			var on := i == sel
			var ok: bool = kind == "rev" or supply.available(kind)
			var ink := INK if ok else Color(INK.r, INK.g, INK.b, 0.45)
			if on:
				c.draw_rect(Rect2(14, y, W - 28, 52), INK, false, 3.0)
				c.draw_rect(Rect2(14, y, W - 28, 52), Color(0.1, 0.2, 0.1, 0.12))
			var ic: Texture2D = _icons.get(kind)
			if ic:
				c.draw_texture_rect(ic, Rect2(26, y + 8, 38, 38), false, ink)
			c.draw_string(f, Vector2(76, y + 36), "%d. %s" % [i + 1, Game.t(NAMES[kind])], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ink)
			if kind == "rev":
				# quantos parceiros eliminados e a seta de abrir a lista
				var nd := _dead().size()
				if nd > 0:
					c.draw_string(f, Vector2(W - 210, y + 36), str(nd), HORIZONTAL_ALIGNMENT_RIGHT, 168, 25, ink)
				var ax := W - 22.0
				c.draw_polyline(PackedVector2Array([Vector2(ax - 8, y + 16), Vector2(ax, y + 26), Vector2(ax - 8, y + 36)]), ink, 3.0)
			elif ok:
				var ps := fmt(supply.price(kind))
				c.draw_string(f, Vector2(W - 210, y + 36), ps, HORIZONTAL_ALIGNMENT_RIGHT, 150, 25, ink)
				_coin(c, Vector2(W - 40, y + 27), 13.0, ink)
			else:
				c.draw_string(f, Vector2(W - 230, y + 34), Game.t("INDISPONÍVEL"), HORIZONTAL_ALIGNMENT_RIGHT, 205, 20, ink)
	elif st == "rev":
		_draw_rev(c, f, W)
	else:
		var lines: Array = []
		var big := true
		match st:
			"confirm":
				var kind2: String = KINDS[sel]
				lines = ["CONFIRMAR PEDIDO?", "%s  %s" % [Game.t(NAMES[kind2]), fmt(supply.price(kind2))]]
			"rconfirm":
				lines = [Game.t("SALVAR %s?") % String(rtg.get("n", "")).to_upper(), Game.t("VALOR  %s") % fmt(maxi(0, supply.rev_price(String(rtg.get("id", "")))))]
			"wait":
				lines = ["ENVIANDO PEDIDO", "AGUARDE..."]
			"msg":
				lines = msg.duplicate()
				if String(lines[0]) == "RECARGA":
					lines[1] = Game.t("AGUARDE %d s") % int(ceil(supply.cooldown_left()))
				elif String(lines[0]) == "AGUARDE" and not rtg.is_empty():
					lines[1] = Game.t("PARA SALVAR DE NOVO  %s") % clock(supply.rev_wait(String(rtg.id)))
		for i in lines.size():
			c.draw_string(f, Vector2(0, 170 + i * 54), Game.t(String(lines[i])), HORIZONTAL_ALIGNMENT_CENTER, W, 34 if (big and i == 0) else 28, INK)
		if st == "confirm" or st == "rconfirm":
			_coin(c, Vector2(W * 0.5 + f.get_string_size(Game.t(String(lines[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x * 0.5 + 22, 214), 12.0, INK)
		if st == "wait":
			var tt := Time.get_ticks_msec() / 250
			for i in 3:
				c.draw_circle(Vector2(W * 0.5 - 30 + i * 30, 290), 7.0 if i == tt % 3 else 4.0, INK)
	# saldo
	c.draw_line(Vector2(14, H - 70), Vector2(W - 14, H - 70), INK, 2.0)
	var sv := Game.t("Saldo: %s") % fmt(bal)
	var sw := f.get_string_size(sv, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	c.draw_string(f, Vector2((W - sw) * 0.5 - 16, H - 26), sv, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, INK)
	_coin(c, Vector2((W + sw) * 0.5 + 6, H - 36), 14.0, INK)

static func clock(sec: float) -> String:
	var t := int(ceil(sec))
	return "%d:%02d" % [t / 60, t % 60]

## lista do SALVAR: cada parceiro eliminado com o preço do próximo salvamento (2.000 o 1º, 5.000 o 2º),
## a espera entre os dois ou ESGOTADO, e as duas bolinhas de quantas vezes já foi salvo
func _draw_rev(c: Control, f: Font, W: float) -> void:
	var D := _dead()
	if D.is_empty():
		c.draw_string(f, Vector2(0, 200), Game.t("NENHUM PARCEIRO"), HORIZONTAL_ALIGNMENT_CENTER, W, 30, INK)
		c.draw_string(f, Vector2(0, 244), Game.t("ELIMINADO"), HORIZONTAL_ALIGNMENT_CENTER, W, 30, INK)
		return
	rsel = clampi(rsel, 0, D.size() - 1)
	var first := clampi(rsel - 3, 0, maxi(0, D.size() - 4))
	for j in mini(4, D.size() - first):
		var i := first + j
		var m: Dictionary = D[i]
		var id := String(m.id)
		var y := 112.0 + j * 56.0
		var why: String = supply.rev_block(id)
		var ink := INK if why == "" else Color(INK.r, INK.g, INK.b, 0.5)
		if i == rsel:
			c.draw_rect(Rect2(14, y, W - 28, 52), INK, false, 3.0)
			c.draw_rect(Rect2(14, y, W - 28, 52), Color(0.1, 0.2, 0.1, 0.12))
		# vezes já salvo (2 bolinhas)
		var n: int = supply.rev_count(id)
		for q in 2:
			var cp := Vector2(32 + q * 18, y + 26)
			if q < n:
				c.draw_circle(cp, 6.0, ink)
			else:
				c.draw_arc(cp, 6.0, 0.0, TAU, 14, ink, 2.0)
		var nm := String(m.n)
		if nm.length() > 12:
			nm = nm.substr(0, 12)
		c.draw_string(f, Vector2(70, y + 36), nm, HORIZONTAL_ALIGNMENT_LEFT, 220, 25, ink)
		if why == "LIMITE":
			c.draw_string(f, Vector2(W - 230, y + 34), Game.t("ESGOTADO"), HORIZONTAL_ALIGNMENT_RIGHT, 205, 22, ink)
		elif why == "ESPERA":
			c.draw_string(f, Vector2(W - 230, y + 35), clock(supply.rev_wait(id)), HORIZONTAL_ALIGNMENT_RIGHT, 205, 25, ink)
		else:
			c.draw_string(f, Vector2(W - 210, y + 36), fmt(supply.rev_price(id)), HORIZONTAL_ALIGNMENT_RIGHT, 150, 25, ink)
			_coin(c, Vector2(W - 40, y + 27), 13.0, ink)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("pager", t0)
