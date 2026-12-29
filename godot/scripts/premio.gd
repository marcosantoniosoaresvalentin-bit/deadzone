## VOCÊ GANHOU: o item aparece no meio da tela com clarão, raios girando na cor da raridade, brilho e confete.
##  - Skin: EQUIPAR ou OK. Os dois guardam a skin no inventário (tela ARMAS); EQUIPAR já coloca na arma. Dá para
##    equipar e tirar depois, a qualquer hora.
##  - Outros itens (dinheiro, Moedas DZ, caixa, cartão): só OK; dinheiro e moedas sobem contando.
##  - Fecha só pelos botões (os botões aparecem depois da animação, para um toque perdido não fechar sem ver).
## Uso: load("res://scripts/premio.gd").mostrar(tela, item, func(acao): ...)  (item como em presentes.gd;
## acao = "equipar" ou "ok")
extends CanvasLayer

const PR = preload("res://scripts/presentes.gd")
const GS = preload("res://scripts/gun_skin.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const YEL := Color("f5c96a")            # TEMA.AMBAR_CLARO
const INK := Color("1a1308")            # TEMA.TINTA
const AMBAR := Color("e0a33c")          # TEMA.AMBAR

var item := {}
var on_fim := Callable()
var root: Control
var _vs := Vector2(1280, 720)
var _fechando := false

static func mostrar(host: Node, it: Dictionary, fim := Callable()) -> CanvasLayer:
	var p = load("res://scripts/premio.gd").new()
	p.item = it
	p.on_fim = fim
	host.add_child(p)
	return p

func _ready() -> void:
	layer = 24
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()
	add_child(root)
	_monta()

func _lbl(parent: Control, t: String, pos: Vector2, sz: int, col: Color, title := true, w := 0.0) -> Label:
	var l := DZUI.label(parent, t, pos, sz, col, title, not title)
	if title:
		l.add_theme_font_override("font", TEMA.fonte_titulo(1))     # a letra de título do jogo (Anton reta)
	if w > 0.0:
		l.size.x = w
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _pill(parent: Control, t: String, cx: float, y: float, bg: Color, fg: Color, border: Color) -> Panel:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", TEMA.fonte_corpo(800, 1))
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", fg)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := l.get_minimum_size().x + 28
	# etiqueta do tema: cor da etiqueta bem escura por dentro, o contorno na cor e a ponta cortada (bg fica de lado)
	var p := Panel.new()
	p.position = Vector2(cx - w * 0.5, y)
	p.size = Vector2(w, 32)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_tag(Color(border.r, border.g, border.b).darkened(0.6),
		{"borda": 1.0, "cor_borda": Color(border.r, border.g, border.b, 0.85), "chanfros": [8, 0, 8, 0], "margens": [0, 0]}))
	parent.add_child(p)
	p.add_child(l)
	l.size = Vector2(w, 32)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p

func _monta() -> void:
	var col := PR.cor(item)
	var c := _vs * 0.5 + Vector2(0, -36)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	# brilho redondo na cor da raridade
	var glow := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(col.r, col.g, col.b, 0.55))
	gr.set_color(1, Color(col.r, col.g, col.b, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	glow.texture = gt
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var gs := Vector2(720, 560)
	glow.size = gs
	glow.position = c - gs * 0.5
	glow.pivot_offset = gs * 0.5
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(glow)
	# raios girando devagar
	var rays := Control.new()
	rays.position = c
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rays)
	rays.draw.connect(func():
		for k in 18:
			var a := TAU * k / 18.0
			var w := 0.07 if k % 2 == 0 else 0.04
			rays.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a - w), sin(a - w)) * 760.0,
				Vector2(cos(a + w), sin(a + w)) * 760.0]), Color(col.r, col.g, col.b, 0.11 if k % 2 == 0 else 0.06)))
	rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 40.0).from(0.0)
	# estrelinhas piscando em volta do item
	var stars := Control.new()
	stars.position = c
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stars)
	var pts := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 14:
		var a := rng.randf() * TAU
		pts.append([Vector2(cos(a) * rng.randf_range(200, 330), sin(a) * rng.randf_range(110, 200)), rng.randf_range(5, 11), rng.randf() * TAU])
	stars.draw.connect(func():
		var t := Time.get_ticks_msec() / 1000.0
		for s in pts:
			var a := 0.5 + 0.5 * sin(t * 2.6 + float(s[2]))
			var r: float = float(s[1]) * (0.6 + 0.4 * a)
			var p: Vector2 = s[0]
			var cc := Color(1, 0.96, 0.8, 0.85 * a)
			stars.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.22, -r * 0.22), p + Vector2(r, 0),
				p + Vector2(r * 0.22, r * 0.22), p + Vector2(0, r), p + Vector2(-r * 0.22, r * 0.22), p + Vector2(-r, 0),
				p + Vector2(-r * 0.22, -r * 0.22)]), cc))
	var tk := Timer.new()
	tk.wait_time = 0.05
	tk.autostart = true
	tk.timeout.connect(stars.queue_redraw)
	stars.add_child(tk)
	# título
	var tt := _lbl(root, "VOCÊ GANHOU!", Vector2(0, c.y - 268), 58, YEL, true, _vs.x)
	tt.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.01, 0.95))
	tt.add_theme_constant_override("outline_size", 12)
	tt.pivot_offset = Vector2(_vs.x * 0.5, 36)
	# o item
	var im := TextureRect.new()
	var path := PR.icone(item)
	if path != "" and ResourceLoader.exists(path):
		im.texture = load(path)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tipo := String(item.get("tipo", ""))
	var box := Vector2(560, 250) if tipo == "arma" else (Vector2(440, 260) if tipo == "cartao" else Vector2(250, 250))
	if tipo == "cartao":
		im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	im.size = box
	im.position = c - box * 0.5
	im.pivot_offset = box * 0.5
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(im)
	# nome, raridade, tipo e tempo
	var ny := c.y + box.y * 0.5 + 6
	var nm := _lbl(root, PR.nome(item), Vector2(0, ny), 40, Color.WHITE, true, _vs.x)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	nm.add_theme_constant_override("outline_size", 8)
	var info := Control.new()
	info.position = Vector2(0, ny + 56)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info)
	var chips := []
	var rr := PR.rar(item)
	if String(item.get("tipo", "")) in ["arma", "caixa", "cartao", "pet"]:
		var rc := TEMA.cor_raridade(rr)
		chips.append([String(PR.RAR_NOME.get(rr, "")), Color(rc, 0.22), rc.lightened(0.45), rc])
	var tn := PR.tipo_nome(item)
	if tn != "" and String(item.get("tipo", "")) != "din":
		chips.append([tn, Color(1, 1, 1, 0.1), TEMA.TEXTO, TEMA.METAL])
	if String(item.get("tipo", "")) == "arma":
		var d := PR.dias(item)
		if GS.bought(PR.skin(item)) or d <= 0:
			chips.append(["PARA SEMPRE", Color(0.25, 0.75, 0.4, 0.22), TEMA.VERDE_CLARO.lightened(0.35), TEMA.VERDE_CLARO])
		else:
			chips.append([Game.t("VALE POR %d DIAS") % d, Color(AMBAR.r, AMBAR.g, AMBAR.b, 0.2), AMBAR.lightened(0.25), AMBAR])
		# exclusiva de passe (gun_skin.gd "excl"): a faixa vermelha
		var ex := GS.excl_tag(PR.skin(item))
		if ex != "":
			chips.append([ex, Color(0.75, 0.06, 0.05, 0.35), TEMA.VERMELHO_CLARO.lightened(0.3), TEMA.VERMELHO_CLARO])
	elif tipo == "pet":
		# a do passe é temporária (quem já comprou na loja fica com ela para sempre)
		var dp := PR.dias(item)
		if dp > 0 and not load("res://scripts/pets.gd").comprada(String(item.get("id", ""))):
			chips.append([Game.t("VALE POR %d DIAS") % dp, Color(AMBAR.r, AMBAR.g, AMBAR.b, 0.2), AMBAR.lightened(0.25), AMBAR])
		else:
			chips.append(["PARA SEMPRE", Color(0.25, 0.75, 0.4, 0.22), TEMA.VERDE_CLARO.lightened(0.35), TEMA.VERDE_CLARO])
	elif tipo == "cartao" and PR.dias(item) > 0:
		chips.append([Game.t("VALE POR %d DIAS") % PR.dias(item), Color(AMBAR.r, AMBAR.g, AMBAR.b, 0.2), AMBAR.lightened(0.25), AMBAR])
	# os chips lado a lado, centralizados
	var made := []
	var total := 0.0
	for ch in chips:
		var p := _pill(info, String(ch[0]), 0, 0, ch[1], ch[2], ch[3])
		made.append(p)
		total += p.size.x + 10
	var x := (_vs.x - (total - 10)) * 0.5
	for p in made:
		p.position.x = x
		x += p.size.x + 10
	# valor subindo (dinheiro e moedas)
	var val: Label = null
	if String(item.get("tipo", "")) in ["din", "dz"]:
		nm.text = "+ 0"
		val = nm
	# botões
	var btns := Control.new()
	btns.position = Vector2(0, _vs.y - 112)
	btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(btns)
	var sk := PR.skin(item)
	if sk != "" and GS.owned(sk):
		var w := String(GS.info(sk).get("w", ""))
		var ja := GS.equipped(w) == sk
		_btn(btns, Vector2(_vs.x * 0.5 - 290, 0), Vector2(270, 72), "EQUIPADA" if ja else "EQUIPAR", true,
			func(): _fim("equipar"))
		_btn(btns, Vector2(_vs.x * 0.5 + 20, 0), Vector2(270, 72), "OK", false, func(): _fim("ok"))
	else:
		_btn(btns, Vector2(_vs.x * 0.5 - 150, 0), Vector2(300, 72), "OK", true, func(): _fim("ok"))
	btns.modulate.a = 0.0
	btns.visible = false
	# confete caindo do alto
	var conf := CPUParticles2D.new()
	conf.position = Vector2(_vs.x * 0.5, -20)
	conf.amount = 110
	conf.lifetime = 3.2
	conf.one_shot = true
	conf.explosiveness = 0.85
	conf.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	conf.emission_rect_extents = Vector2(_vs.x * 0.45, 10)
	conf.direction = Vector2(0, 1)
	conf.spread = 25.0
	conf.gravity = Vector2(0, 260)
	conf.initial_velocity_min = 90.0
	conf.initial_velocity_max = 260.0
	conf.angular_velocity_min = -360.0
	conf.angular_velocity_max = 360.0
	conf.angle_min = 0.0
	conf.angle_max = 360.0
	conf.scale_amount_min = 6.0
	conf.scale_amount_max = 12.0
	var cr := Gradient.new()
	cr.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	cr.colors = PackedColorArray([Color("ff3b3b"), YEL, Color.WHITE, col, Color("39d98a")])
	conf.color_initial_ramp = cr
	conf.emitting = false
	root.add_child(conf)
	# clarão
	var fl := ColorRect.new()
	fl.color = Color(1, 1, 1, 0.0)
	fl.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fl)
	# animação: escurece, o item salta com o clarão, o título cai, o confete estoura e os botões aparecem
	rays.scale = Vector2.ONE * 0.2
	rays.modulate.a = 0.0
	glow.scale = Vector2.ONE * 0.3
	im.scale = Vector2.ONE * 0.15
	im.modulate.a = 0.0
	tt.scale = Vector2.ONE * 1.8
	tt.modulate.a = 0.0
	nm.modulate.a = 0.0
	info.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dim, "color:a", 0.84, 0.22)
	tw.tween_property(rays, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(rays, "modulate:a", 1.0, 0.4)
	tw.tween_property(glow, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(im, "modulate:a", 1.0, 0.15).set_delay(0.12)
	tw.tween_property(im, "scale", Vector2.ONE * 1.12, 0.32).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(im, "scale", Vector2.ONE, 0.18).set_delay(0.44)
	tw.tween_property(fl, "color:a", 0.65, 0.08).set_delay(0.12)
	tw.tween_property(fl, "color:a", 0.0, 0.45).set_delay(0.2)
	tw.tween_property(tt, "scale", Vector2.ONE, 0.35).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(tt, "modulate:a", 1.0, 0.2).set_delay(0.3)
	tw.tween_property(nm, "modulate:a", 1.0, 0.25).set_delay(0.5)
	tw.tween_property(info, "modulate:a", 1.0, 0.25).set_delay(0.6)
	tw.tween_callback(func(): conf.emitting = true).set_delay(0.14)
	if val:
		var alvo := float(item.get("n", 0))
		var pre := "+ $ " if String(item.get("tipo", "")) == "din" else "+ "
		var pos := "" if String(item.get("tipo", "")) == "din" else " MOEDAS DZ"
		tw.tween_method(func(v: float): val.text = pre + preload("res://scripts/battle_pass.gd")._num(int(v)) + pos,
			0.0, alvo, 0.7).set_delay(0.5)
	tw.tween_callback(func():
		btns.visible = true
		create_tween().tween_property(btns, "modulate:a", 1.0, 0.25)).set_delay(0.85)
	# depois: o item flutua de leve e o brilho respira
	var fl2 := create_tween().set_loops()
	fl2.tween_property(im, "position:y", im.position.y - 8, 1.4).set_trans(Tween.TRANS_SINE).set_delay(0.9)
	fl2.tween_property(im, "position:y", im.position.y, 1.4).set_trans(Tween.TRANS_SINE)
	var gl2 := create_tween().set_loops()
	gl2.tween_property(glow, "modulate:a", 0.7, 1.6).set_trans(Tween.TRANS_SINE).set_delay(0.9)
	gl2.tween_property(glow, "modulate:a", 1.0, 1.6).set_trans(Tween.TRANS_SINE)

func _btn(parent: Control, pos: Vector2, sz: Vector2, txt: String, hot: bool, cb: Callable) -> void:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	parent.add_child(b)
	# botão do tema: âmbar (a ação certa) ou escuro com a borda metálica
	var tipo := "principal" if hot else "secundario"
	var l := DZUI.label(b, txt, Vector2.ZERO, 34, TEMA.TINTA if hot else TEMA.TEXTO, true)
	l.add_theme_font_override("font", TEMA.fonte_titulo(1))
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, sz.x - 36.0, 0.6)
	var h := DZUI.hit(b, cb, "confirmar")
	TEMA.estados_hit(h, b, TEMA.caixa_botao(tipo, "normal"), TEMA.caixa_botao(tipo, "pressed"))

func _fim(acao: String) -> void:
	if _fechando:
		return
	_fechando = true
	if acao == "equipar":
		var sk := PR.skin(item)
		if sk != "" and GS.owned(sk):
			GS.equip(String(GS.info(sk).get("w", "")), sk)
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func():
		if on_fim.is_valid():
			on_fim.call(acao)
		queue_free())
