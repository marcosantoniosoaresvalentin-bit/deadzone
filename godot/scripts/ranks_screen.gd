## TELA DAS PATENTES: as 50 patentes (10 linhas com I a V), a atual em destaque, XP que falta e o XP de cada uma.
## Abre por cima de tudo (perfil ou lobby): add_child(load("res://scripts/ranks_screen.gd").new()).
extends CanvasLayer

const RANKS := preload("res://scripts/ranks.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const RH := 140.0                 # altura de cada linha (5 patentes)
const RGAP := 8.0

var root: Control
var _list: Control
var _clip: Control
var _y := 0.0
var _vel := 0.0
var _drag := false
var _moved := 0.0

func _ready() -> void:
	layer = 21
	var vs := get_viewport().get_visible_rect().size
	var P: Dictionary = Game.profile
	var lv := RANKS.clamp_lv(int(P.get("level", 1)))
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = TEMA.tema()
	add_child(root)
	# fundo neutro (segura o toque: nada passa para a tela de baixo)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.add_theme_stylebox_override("panel", _caixa_fundo())
	root.add_child(bg)
	var cab := TEMA.cabecalho(root, "PATENTE", close)
	cab.raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var area := TEMA.area_util(root, 16.0)
	var x0 := area.position.x
	var w := area.size.x
	var col_lv := RANKS.color(lv)
	# ---- a patente atual: emblema grande, nome na cor dela, barra e o XP que falta ----
	var hy := TEMA.ALT_CABECALHO + 10.0
	var hd := TEMA.painel(root, Vector2(x0, hy), Vector2(w, 116), "destaque")
	hd.add_theme_stylebox_override("panel", TEMA.caixa_painel("destaque", {"faixa": 4.0, "cor_faixa": col_lv,
		"brilho_cor": Color(col_lv, 0.1)}))
	var big := _img(hd, lv, Vector2(18, 6), 104)
	big.pivot_offset = Vector2(52, 52)
	big.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(big, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tl := TEMA.rotulo(hd, "", "titulo_tela", col_lv.lightened(0.12))
	tl.position = Vector2(142, 6)
	tl.add_theme_font_size_override("font_size", 38)
	tl.text = RANKS.title(lv).to_upper()
	TEMA.caber(tl, w - 160)
	var pr := RANKS.progress(P)
	var bw := minf(520.0, w - 142 - 40)
	var info := "PATENTE MÁXIMA" if lv >= RANKS.MAX else Game.t("%s / %s XP  ·  faltam %s para %s") % [_num(pr[0]), _num(pr[1]),
		_num(int(pr[1]) - int(pr[0])), RANKS.title(lv + 1)]
	var il := TEMA.rotulo(hd, "", "corpo_medio", TEMA.TEXTO_2)
	il.position = Vector2(142, 60)
	il.size = Vector2(w - 160, 24)
	il.text = info
	TEMA.caber(il, w - 160)
	var bar := Panel.new()
	bar.position = Vector2(142, 92)
	bar.size = Vector2(bw, 12)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", TEMA.caixa_barra_fundo())
	hd.add_child(bar)
	var fill := Panel.new()
	fill.size = Vector2(maxf(10.0, bw * float(pr[2])), 12)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", TEMA.caixa_barra_cheia(col_lv))
	bar.add_child(fill)
	# ---- lista: uma linha por patente ----
	_clip = Control.new()
	_clip.position = Vector2(x0, hy + 116 + 10)
	_clip.size = Vector2(w, vs.y - _clip.position.y - 10)
	_clip.clip_contents = true
	root.add_child(_clip)
	_list = Control.new()
	_clip.add_child(_list)
	var rw := _clip.size.x
	var lw := 178.0
	var cw := (rw - lw) / 5.0
	var rh := RH
	for t in RANKS.TIERS.size():
		var y := t * (rh + RGAP)
		var col: Color = RANKS.COLS[t]
		var reached: bool = lv > t * 5
		var row := TEMA.painel(_list, Vector2(0, y), Vector2(rw, rh), "normal")
		row.add_theme_stylebox_override("panel", TEMA.caixa_painel("normal", {"faixa_lado": SIDE_LEFT, "faixa": 4.0,
			"cor_faixa": col if reached else Color(col, 0.3), "sombra": 0.0}))
		var tn := TEMA.rotulo(row, "", "titulo_secao", col.lightened(0.1) if reached else TEMA.TEXTO_3)
		tn.add_theme_font_size_override("font_size", 26)
		tn.position = Vector2(22, 28)
		tn.size = Vector2(lw - 34, 64)
		tn.autowrap_mode = TextServer.AUTOWRAP_WORD
		tn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tn.text = String(RANKS.TIERS[t]).to_upper()
		DZUI.cabe_bloco(tn, 64, 0.7)
		_palavra_cabe(tn, 0.5)
		var rl := TEMA.rotulo(row, "", "legenda", TEMA.TEXTO_2)
		rl.position = Vector2(22, 94)
		rl.text = "%d - %d" % [t * 5 + 1, t * 5 + 5]
		# divisória entre o nome e as patentes
		var dv := ColorRect.new()
		dv.color = Color(TEMA.METAL, 0.22)
		dv.position = Vector2(lw - 6, 16)
		dv.size = Vector2(1, rh - 32)
		dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dv)
		for k in 5:
			var n := t * 5 + k + 1
			var cx := lw + k * cw
			if n == lv:
				# a patente atual: o selecionado do jogo (borda verde e as cantoneiras respirando)
				var hl := TEMA.painel(row, Vector2(cx + 4, 6), Vector2(cw - 8, rh - 12), "normal")
				hl.add_theme_stylebox_override("panel", TEMA.caixa_card("selecionado", col, {"cantoneira": 0.0, "sombra": 0.0}))
				TEMA.marca_selecao(hl, TEMA.VERDE_CLARO, true, 5.0, [12, 0, 12, 0])
			var s := minf(cw - 24, 80.0)
			var im := _img(row, n, Vector2(cx + (cw - s) * 0.5, 8), s)
			if n > lv:
				im.modulate = Color(0.45, 0.45, 0.5, 0.8)
			var nl := TEMA.rotulo(row, "", "titulo_secao", TEMA.TEXTO if n <= lv else TEMA.TEXTO_2)
			nl.add_theme_font_size_override("font_size", 20)
			nl.position = Vector2(cx, 86)
			nl.size = Vector2(cw, 26)
			nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.text = String(RANKS.ROMAN[k])
			var tot := 0
			for j in range(1, n):
				tot += RANKS.need(j)
			var xl := TEMA.rotulo(row, "", "legenda", TEMA.VERDE_CLARO if n == lv else TEMA.TEXTO_2)
			xl.position = Vector2(cx, 112)
			xl.size = Vector2(cw, 20)
			xl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			xl.text = (Game.t("%s XP") % _num(tot)) if n > 1 else "INÍCIO"
			TEMA.caber(xl, cw - 8)
	_list.size = Vector2(rw, RANKS.TIERS.size() * (rh + RGAP))
	# degradê embaixo: mostra que a lista continua (não segura o toque)
	var fade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(TEMA.GRAFITE, 0.0))
	gr.set_color(1, Color(TEMA.GRAFITE, 0.92))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 32
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.position = Vector2(x0, vs.y - 10 - 30)
	fade.size = Vector2(w, 30)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	# começa mostrando a linha da patente atual
	_y = -clampf(RANKS.tier(lv) * (rh + RGAP) - 20.0, 0.0, maxf(0.0, _list.size.y - _clip.size.y))
	_list.position.y = _y
	TEMA.entrar(self, Vector2(0, 12))

## fundo neutro das telas de progressão: grafite com degradê e uma textura de chapa bem fraca
## sem quebrar no meio da palavra (outras línguas): diminui a letra até a palavra mais comprida caber na largura
static func _palavra_cabe(l: Label, minimo: float) -> void:
	var f := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var lim := maxi(13, int(round(fs * minimo)))
	var t := l.atr(l.text) if l.can_auto_translate() else l.text
	while fs > lim:
		var w := 0.0
		for p in t.split(" ", false):
			w = maxf(w, f.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		if w <= l.size.x:
			break
		fs -= 1
	l.add_theme_font_size_override("font_size", fs)

static func _caixa_fundo() -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0], "borda": 0.0, "cor_topo": Color("161b1e"),
		"cor_base": Color("0b0d0f"), "hachura": 11.0, "hachura_larg": 1.0, "cor_hachura": Color(1, 1, 1, 0.016),
		"brilho_cor": Color(0.43, 0.49, 0.25, 0.06), "brilho_alt": 0.55, "margens": [0, 0]})

func _img(parent: Control, n: int, pos: Vector2, s: float) -> TextureRect:
	var im := TextureRect.new()
	im.texture = RANKS.icon(n)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.position = pos
	im.size = Vector2(s, s)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(im)
	return im

static func _num(v) -> String:
	var s := str(int(v))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# rolagem com o dedo (com inércia)
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed and _clip.get_global_rect().has_point(e.position)
		_moved = 0.0
	elif e is InputEventMouseMotion and _drag:
		_y += e.relative.y
		_moved += absf(e.relative.y)
		_vel = e.relative.y / maxf(get_process_delta_time(), 0.001)
		_fix()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_y += 80.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -80.0
		_fix()

func _process(dt: float) -> void:
	if not _drag and absf(_vel) > 5.0:
		_y += _vel * dt
		_vel = lerpf(_vel, 0.0, minf(1.0, dt * 4.0))
		_fix()

func _fix() -> void:
	var lo := minf(0.0, _clip.size.y - _list.size.y)
	_y = clampf(_y, lo, 0.0)
	if _y == lo or _y == 0.0:
		_vel = 0.0
	_list.position.y = _y

func close() -> void:
	set_process_input(false)
	TEMA.sair(self, queue_free)
