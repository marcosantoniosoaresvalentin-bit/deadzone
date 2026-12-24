## EDITAR HUD (Configurações > Controles, nas abas Básico e Avançado): o HUD da partida em tela cheia para
## arrastar cada botão, o mapa e as listas para onde o jogador quiser. Tocar numa peça abre no alto, no meio, a
## barra só dela: VISIBILIDADE (0 = invisível, 100 = normal; invisível, o toque continua valendo) e TAMANHO
## (50% a 200%: a peça cresce e diminui em volta do meio dela e não sai da tela; na partida o toque acompanha).
## Se a peça escolhida estiver embaixo da barra, a barra vai para baixo da tela.
## RESTAURAR volta tudo para o padrão do jogo, CANCELAR sai sem gravar e SALVAR grava e sai (vale na hora, até
## no meio da partida). Páginas: A PÉ, VEÍCULO (buggy, moto e ultraleve) e HELICÓPTERO.
## Peças uma em cima da outra: tocar de novo na escolhida (sem arrastar) passa para a de baixo.
## As peças não entram no alto do meio (na partida é a bússola; aqui, os botões e a barra) nem no canto de cima
## à esquerda (na partida é a lista da equipe; aqui, as páginas).
## Os lugares e os desenhos de cada peça vêm do hud_layout.gd (o mesmo que a partida usa).
extends CanvasLayer

const HL := preload("res://scripts/hud_layout.gd")
const DZItems := preload("res://scripts/items.gd")
const RED := Color(0.88, 0.1, 0.12)
const YEL := Color(1.0, 0.79, 0.2)
const CYAN := Color(0.25, 0.85, 0.95)
const INK := Color(0.07, 0.075, 0.09, 0.95)

var work: Dictionary = {}       # o que está sendo mexido (vai para Game.settings só no SALVAR)
var page := "pe"
var sel := ""                   # peça escolhida (a barra de visibilidade é dela)
var els := {}                   # chave -> nó da peça (as da página aberta)
var vs := Vector2(1280, 720)
var ga := 1.0                   # "Transparência dos botões" (Avançado) vale junto, como na partida
var area: Control               # fundo e peças; recebe os toques
var marks: Control              # contorno de cada peça e o da escolhida (por cima das peças)
var top: Control                # páginas, botões e a barra (ficam apagados enquanto arrasta)
var bar: Panel
var bar_name: Label
var bar_sl: HSlider
var bar_num: Label
var bar_sz: HSlider             # tamanho da peça escolhida (50 a 200%)
var bar_sz_num: Label
const BAR_H := 112.0            # barra da peça: duas linhas (visibilidade e tamanho)
const BAR_Y := 70.0
var _tabs := {}
var _drag := ""
var _grab := Vector2.ZERO
var _p0 := Vector2.ZERO
var _moved := false
var _hits: Array = []           # peças embaixo do dedo ao encostar (a de cima primeiro)
var _again := false             # encostou na que já estava escolhida
var _ov: CanvasLayer            # marcador de FPS (fica por cima de tudo): escondido enquanto edita
var tool_w := 564.0             # largura dos botões do alto e da barra
var font_b: FontVariation
var _sil: ShaderMaterial

func _ready() -> void:
	layer = 27
	vs = get_viewport().get_visible_rect().size
	work = HL.saved_copy()
	ga = [1.0, 0.78, 0.55][clampi(int(Game.settings.get("btn_alpha", 0)), 0, 2)]
	font_b = FontVariation.new()
	font_b.base_font = Game.font_body
	font_b.variation_opentype = {"wght": 700}
	# armas nos lugares de baixo: silhueta branca (como na partida)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() { COLOR = vec4(1.0, 1.0, 1.0, texture(TEXTURE, UV).a * 0.92); }"
	_sil = ShaderMaterial.new()
	_sil.shader = sh
	area = Control.new()
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	area.mouse_filter = Control.MOUSE_FILTER_STOP
	area.draw.connect(_draw_bg)
	area.gui_input.connect(_on_input)
	add_child(area)
	marks = Control.new()
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks)
	add_child(marks)
	top = Control.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_build_top()
	_build_page()
	_ov = get_tree().root.get_node_or_null("Overlay") as CanvasLayer
	if _ov:
		_ov.visible = false
		_ov.set_process_input(false)

func _exit_tree() -> void:
	if is_instance_valid(_ov):
		_ov.visible = true
		_ov.set_process_input(true)

# ---------------- parte de cima ----------------
func _build_top() -> void:
	# páginas (canto de cima à esquerda, onde na partida ficam só a lista da equipe e o chat de abates)
	var y := 12.0
	for pg in HL.PAGES:
		var k: String = pg[0]
		var b := Panel.new()
		b.position = Vector2(12, y)
		b.size = Vector2(176, 46)
		top.add_child(b)
		var l := _lbl(b, String(pg[1]), 20, Color.WHITE)
		l.size = b.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.hit(b, func(): _set_page(k), "aba")
		_tabs[k] = b
		y += 52.0
	_paint_tabs()
	# RESTAURAR, CANCELAR e SALVAR no alto, no meio
	var W := [200.0, 172.0, 172.0]
	var x: float = (vs.x - tool_w) * 0.5
	var br := _btn("RESTAURAR", Vector2(x, 12), W[0], Color(0.04, 0.04, 0.05, 0.95), RED, _restore)
	DZUI.icon(br, "restore", Vector2(16, 12), 28)
	var bl := br.get_child(0) as Label
	bl.position.x = 34.0
	bl.size.x = W[0] - 40.0
	x += W[0] + 10.0
	_btn("CANCELAR", Vector2(x, 12), W[1], Color(0.03, 0.035, 0.045, 0.95), Color(1, 1, 1, 0.3), _cancel, "fechar")
	x += W[1] + 10.0
	_btn("SALVAR", Vector2(x, 12), W[2], RED, Color(1, 0.6, 0.55), _save, "confirmar")
	# barra de visibilidade da peça escolhida (como a da sensibilidade): aparece ao tocar numa peça
	bar = Panel.new()
	bar.size = Vector2(tool_w, BAR_H)
	bar.position = Vector2((vs.x - bar.size.x) * 0.5, BAR_Y)
	var sb := _box(INK, Color(RED.r, RED.g, RED.b, 0.85), 6)
	sb.border_width_top = 4
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 10
	bar.add_theme_stylebox_override("panel", sb)
	top.add_child(bar)
	bar_name = _lbl(bar, "", 20, Color.WHITE)
	bar_name.position = Vector2(16, 0)
	bar_name.size = Vector2(164, BAR_H)
	bar_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sep := ColorRect.new()                # linha fina entre visibilidade e tamanho
	sep.color = Color(1, 1, 1, 0.1)
	sep.position = Vector2(188, BAR_H * 0.5)
	sep.size = Vector2(tool_w - 204.0, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(sep)
	# 1ª linha: visibilidade
	DZUI.icon(bar, "eye", Vector2(190, 14), 28, Color(0.92, 0.94, 0.96))
	var cap := _lbl(bar, "Visibilidade", 14, Color(0.75, 0.78, 0.82))
	cap.position = Vector2(232, 2)
	bar_sl = _slider(Vector2(228, 22), Vector2(238, 28))
	bar.add_child(bar_sl)
	bar_num = _num_lbl(Vector2(470, 7))
	bar_sl.value_changed.connect(func(v: float):
		if sel == "":
			return
		HL.set_alpha(sel, v / 100.0, work)
		bar_num.text = str(int(v))
		(els[sel] as Control).modulate.a = HL.alpha(sel, work) * ga)
	# 2ª linha: tamanho (a peça muda na hora, em volta do meio dela)
	var y2 := BAR_H * 0.5
	DZUI.icon(bar, "tamanho", Vector2(190, y2 + 14), 28, Color(0.92, 0.94, 0.96))
	var cap2 := _lbl(bar, "Tamanho", 14, Color(0.75, 0.78, 0.82))
	cap2.position = Vector2(232, y2 + 2)
	bar_sz = _slider(Vector2(228, y2 + 22), Vector2(238, 28), HL.S_MIN * 100.0, HL.S_MAX * 100.0, 5.0)
	bar.add_child(bar_sz)
	bar_sz_num = _num_lbl(Vector2(470, y2 + 7))
	bar_sz.value_changed.connect(func(v: float):
		if sel == "":
			return
		var got := roundi(_resize(sel, v / 100.0) * 100.0)
		if got != roundi(v):
			bar_sz.set_value_no_signal(got)       # maior que a tela: fica no maior que cabe
		bar_sz_num.text = "%d%%" % got)
	bar.visible = false

## número grande à direita de cada linha da barra (visibilidade / tamanho)
func _num_lbl(pos: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", Game.font_title)
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", CYAN)
	l.position = pos
	l.size = Vector2(78, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(l)
	return l

func _paint_tabs() -> void:
	for k in _tabs:
		var sb := StyleBoxFlat.new()
		sb.skew = Vector2(-0.2, 0)
		sb.set_corner_radius_all(3)
		sb.set_border_width_all(2)
		if k == page:
			sb.bg_color = RED
			sb.border_color = Color(1, 0.6, 0.55)
			sb.shadow_color = Color(RED.r, RED.g, RED.b, 0.5)
			sb.shadow_size = 8
		else:
			sb.bg_color = Color(0.03, 0.035, 0.045, 0.92)
			sb.border_color = Color(1, 1, 1, 0.16)
		(_tabs[k] as Panel).add_theme_stylebox_override("panel", sb)

func _set_page(k: String) -> void:
	if k == page:
		return
	page = k
	_select("")
	_paint_tabs()
	_build_page()

func _restore() -> void:
	work.clear()
	_select("")
	_build_page()

func _cancel() -> void:
	queue_free()

func _save() -> void:
	Game.settings["hud"] = HL.clean(work)
	Game.save()
	get_tree().call_group("dz_hud", "apply_layout")       # partida aberta por trás: já muda
	queue_free()

# ---------------- peças ----------------
func _build_page() -> void:
	for c in area.get_children():
		area.remove_child(c)
		c.queue_free()
	els.clear()
	# nas páginas dos veículos, o que continua na tela dirigindo aparece apagado (só para ver onde está)
	for k in HL.REFS.get(page, []):
		var rn := _make(k)
		rn.modulate.a = 0.2 * HL.alpha(k, work) * ga
	for k in HL.ITEMS:
		if HL.on_page(k, page):
			var n := _make(k)
			n.modulate.a = HL.alpha(k, work) * ga
			els[k] = n
	marks.queue_redraw()
	area.queue_redraw()

func _make(key: String) -> Control:
	var it: Array = HL.ITEMS[key]
	var r := HL.rect(key, vs, work)
	var n := Control.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.position = r.position
	n.size = r.size
	n.pivot_offset = r.size * 0.5             # tamanho: cresce/diminui em volta do meio
	var sc := HL.scale_of(key, work)
	n.scale = Vector2(sc, sc)
	area.add_child(n)
	var look: String = it[8]
	if look.begins_with("svg:"):
		_round(n, look.substr(4), r.size)
	elif look == "map":
		_map(n)
	elif look == "slots":
		_slots(n)
	elif look.begins_with("sel:"):
		_selector(n, look.substr(4))
	elif look == "loot":
		_loot(n)
	elif look == "voz":
		_voz(n)
	elif look == "dash":
		var vt: Texture2D = load("res://assets/icons/hud/car.svg")
		var ft: Texture2D = load("res://assets/icons/hud/fuel.svg")
		n.draw.connect(func(): preload("res://scripts/hud_drive.gd").draw_dash(n, Rect2(Vector2.ZERO, n.size), 72.0, 0.64, 0.82, vt, ft, 0.0))
		n.queue_redraw()
	return n

## botão redondo do HUD: fundo escuro, borda clara e o ícone branco (como o _ibtn do hud.gd)
## botão do HUD: redondo, ou de cantos redondos quando não é quadrado (pedais); o ícone no meio (como no hud.gd)
func _round(n: Control, icon: String, sz: Vector2) -> void:
	var m := minf(sz.x, sz.y)
	var round := is_equal_approx(sz.x, sz.y)
	var p := Panel.new()
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := _box(Color(0.07, 0.09, 0.11, 0.5), Color(1, 1, 1, 0.42), int(m) if round else int(m * 0.24))
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	n.add_child(p)
	var isz := Vector2(m, m) * 0.6
	_tex(n, load("res://assets/icons/hud/%s.svg" % icon), Rect2((sz - isz) * 0.5, isz), Color(1, 1, 1, 0.95))

## botões da voz (voz_hud.gd): MICROFONE e SOM redondos com a escolha escrita embaixo
func _voz(n: Control) -> void:
	var d := 52.0
	var vao := 18.0
	var f: Font = Game.font_body if Game.font_body else ThemeDB.fallback_font
	for i in 2:
		var x := float(i) * (d + vao)
		var p := Panel.new()
		p.position = Vector2(x, 0.0)
		p.size = Vector2(d, d)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := _box(Color(0.07, 0.09, 0.11, 0.5), Color(1, 1, 1, 0.42), int(d))
		sb.anti_aliasing = true
		p.add_theme_stylebox_override("panel", sb)
		n.add_child(p)
		var isz := Vector2(d, d) * 0.56
		_tex(n, load("res://assets/icons/%s.svg" % ("mic" if i == 0 else "volume")), Rect2(Vector2(x, 0.0) + (Vector2(d, d) - isz) * 0.5, isz), Color(1, 1, 1, 0.95))
	var txt := Game.t("EQUIPE")
	n.draw.connect(func():
		for i in 2:
			var x := float(i) * (d + vao) - vao * 0.5
			n.draw_string_outline(f, Vector2(x, d + 15.0), txt, HORIZONTAL_ALIGNMENT_CENTER, d + vao, 12, 4, Color(0, 0, 0, 0.85))
			n.draw_string(f, Vector2(x, d + 15.0), txt, HORIZONTAL_ALIGNMENT_CENTER, d + vao, 12, Color.WHITE))
	n.queue_redraw()

## minimapa: um pedaço da ilha com a borda, o N e a seta do jogador
func _map(n: Control) -> void:
	var t: Texture2D = load("res://assets/ui/mapa_ilha.jpg")
	var at := AtlasTexture.new()
	at.atlas = t
	var tsz := Vector2(t.get_width(), t.get_height())
	var half := 320.0 / 4200.0 * tsz.x
	var c := Vector2((-180.0 + 2100.0) / 4200.0, (240.0 + 2100.0) / 4200.0) * tsz      # perto de Rio Claro
	at.region = Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
	var f: Font = Game.font_body if Game.font_body else ThemeDB.fallback_font
	n.draw.connect(func():
		var r := Rect2(Vector2.ZERO, n.size)
		n.draw_rect(r.grow(3.0), Color(0, 0, 0, 0.55))
		n.draw_texture_rect(at, r, false)
		var m := r.get_center()
		var pts := PackedVector2Array([m + Vector2(0, -11), m + Vector2(8.2, 7.7), m + Vector2(0, 3.3), m + Vector2(-8.2, 7.7)])
		n.draw_colored_polygon(pts, YEL)
		n.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.7), 1.5, true)
		n.draw_rect(r, Color(1, 1, 1, 0.55), false, 2.0)
		n.draw_string(f, Vector2(m.x - 5, 17), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9)))
	n.queue_redraw()

## as três armas (a da mão com a borda amarela)
func _slots(n: Control) -> void:
	var X := [0.0, 158.0, 316.0]
	var W := [150.0, 150.0, 110.0]
	var ids := ["rifle_assault_west", "smg_full_west", "pistol_full_west"]
	var txt := ["30 / 120", "25 / 90", "15 / 45"]
	for i in 3:
		var b := Panel.new()
		b.position = Vector2(X[i], 0)
		b.size = Vector2(W[i], 64)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var on := i == 0
		b.add_theme_stylebox_override("panel", _box(Color(0.2, 0.17, 0.08, 0.6) if on else Color(0.07, 0.09, 0.11, 0.5),
			Color(YEL.r, YEL.g, YEL.b, 0.95) if on else Color(1, 1, 1, 0.3), 10))
		n.add_child(b)
		_tex(b, _icon(ids[i]), Rect2(8, 0, W[i] - 16.0, 46), Color.WHITE, _sil)
		var l := _lbl(b, txt[i], 15, Color(1, 1, 1, 0.95), false, Game.font_body)
		l.position = Vector2(8, 41)
		l.size = Vector2(W[i] - 16.0, 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## cura ou granada: a setinha que abre a lista e o botão com o item e quantos tem
func _selector(n: Control, item: String) -> void:
	var a := Panel.new()
	a.size = Vector2(72, 26)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.add_theme_stylebox_override("panel", _box(Color(0.07, 0.09, 0.11, 0.5), Color(1, 1, 1, 0.3), 8))
	n.add_child(a)
	_tex(a, load("res://assets/icons/hud/up.svg"), Rect2(3, 3, 66, 20))
	var b := Panel.new()
	b.position = Vector2(0, 32)
	b.size = Vector2(72, 64)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", _box(Color(0.07, 0.09, 0.11, 0.5), Color(1, 1, 1, 0.3), 10))
	n.add_child(b)
	_tex(b, _icon(item), Rect2(6, 4, 60, 42))
	var l := _lbl(b, "2", 14, Color(1, 1, 1, 0.95), false, Game.font_body)
	l.position = Vector2(4, 44)
	l.size = Vector2(64, 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## lista do que está no chão perto (três itens de exemplo)
func _loot(n: Control) -> void:
	var rows := [["ammo:a556", "  x60"], ["colete2", ""], ["bandagem", "  x5"]]
	for i in rows.size():
		var k: String = rows[i][0]
		var r := Panel.new()
		r.position = Vector2(0, i * 58.0)
		r.size = Vector2(268, 52)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_theme_stylebox_override("panel", _box(Color(0.06, 0.08, 0.1, 0.62), Color(1, 1, 1, 0.18), 8))
		n.add_child(r)
		_tex(r, _icon(k), Rect2(4, 2, 66, 48))
		var l := _lbl(r, DZItems.label(k) + String(rows[i][1]), 15, Color(1, 1, 1, 0.95), false, Game.font_body)
		l.position = Vector2(76, 14)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size = Vector2(186, 24)

func _icon(key: String) -> Texture2D:
	var path := "res://assets/icons/loot/%s.png" % key.replace(":", "_")
	return load(path) if ResourceLoader.exists(path) else null

# ---------------- toques ----------------
## encostou numa peça: escolhe (a barra de cima mostra a visibilidade dela) e arrasta; fora das peças: nenhuma
func _on_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_hits = _pick_all(mb.position)
			var k := ""
			if sel != "" and _hits.has(sel):
				k = sel                               # a escolhida ganha (mesmo embaixo de outra)
			elif not _hits.is_empty():
				k = _hits[0]
			_again = k != "" and k == sel
			_select(k)
			_drag = k
			if k != "":
				var n: Control = els[k]
				_grab = mb.position - n.position
				_p0 = mb.position
				_moved = false
		elif _drag != "":
			if _moved:
				HL.put(_drag, vs, (els[_drag] as Control).position, work)
				_place_bar()
			elif _again and _hits.size() > 1:
				_select(_hits[(_hits.find(_drag) + 1) % _hits.size()])     # tocou de novo: a de baixo
			_drag = ""
			top.modulate.a = 1.0
			marks.queue_redraw()
	elif ev is InputEventMouseMotion and _drag != "":
		var mm := ev as InputEventMouseMotion
		if not _moved and mm.position.distance_to(_p0) < 8.0:
			return
		var n: Control = els[_drag]
		if not _moved:
			_moved = true
			top.modulate.a = 0.25                   # dá para ver as peças embaixo da barra
			area.move_child(n, -1)                  # a que está mexendo fica por cima das outras
		var off := n.size * (1.0 - n.scale.x) * 0.5      # do canto da peça ao canto do que aparece (tamanho)
		n.position = _fit(mm.position - _grab + off, n.size * n.scale.x) - off
		marks.queue_redraw()
		if _drag == "map":
			area.queue_redraw()

## as peças embaixo do dedo, a de cima primeiro
func _pick_all(pos: Vector2) -> Array:
	var hits := []
	for k in els:
		var r := _vrect(k)
		var hit := false
		if _is_round(k):
			hit = pos.distance_to(r.get_center()) <= r.size.x * 0.5 + 8.0
		else:
			hit = r.grow(6.0).has_point(pos)
		if hit:
			hits.append(k)
	hits.sort_custom(func(a, b): return (els[a] as Control).get_index() > (els[b] as Control).get_index())
	return hits

## lugares sem peças: o alto do meio (os botões e a barra; na partida, a bússola) e o canto de cima à esquerda
## (as páginas; na partida, a lista da equipe)
func _zones() -> Array:
	return [Rect2((vs.x - tool_w) * 0.5 - 8.0, 0, tool_w + 16.0, 138), Rect2(0, 0, 204, 168)]

## onde a peça pode ficar: dentro da tela (com a margem mg) e fora das áreas acima (o menor empurrão: para baixo ou
## para os lados)
func _fit(p: Vector2, sz: Vector2, mg := 0.0) -> Vector2:
	var m0 := Vector2(mg, mg)
	var lim := (vs - sz - m0).max(m0)
	p = p.clamp(m0, lim)
	for _i in 3:
		var ok := true
		for z in _zones():
			var zr: Rect2 = z
			if not Rect2(p, sz).intersects(zr):
				continue
			ok = false
			var best := Vector2(p.x, zr.end.y)
			for o in [Vector2(zr.position.x - sz.x, p.y), Vector2(zr.end.x, p.y)]:
				var ov: Vector2 = o
				if ov.x >= mg and ov.x <= lim.x and ov.distance_to(p) < best.distance_to(p):
					best = ov
			p = best
		if ok:
			break
	return p.clamp(m0, lim)

func _select(k: String) -> void:
	sel = k
	bar.visible = k != ""
	if k != "":
		bar_name.text = String(HL.ITEMS[k][0])
		var v := roundi(HL.alpha(k, work) * 100.0)
		bar_sl.set_value_no_signal(v)
		bar_num.text = str(v)
		var v2 := roundi(HL.scale_of(k, work) * 100.0)
		bar_sz.set_value_no_signal(v2)
		bar_sz_num.text = "%d%%" % v2
		_place_bar()
	marks.queue_redraw()

## onde a peça aparece na tela (com o tamanho escolhido)
func _vrect(k: String) -> Rect2:
	var n: Control = els[k]
	var s := n.scale.x
	return Rect2(n.position + n.size * (1.0 - s) * 0.5, n.size * s)

## tamanho novo da peça escolhida: cresce/diminui em volta do meio; se passar da beira da tela (ou entrar nas
## áreas sem peças), anda o mínimo para caber. Devolve o tamanho que ficou (nunca maior que a tela)
func _resize(k: String, sc: float) -> float:
	var n: Control = els[k]
	var mx := minf((vs.x - 16.0) / maxf(n.size.x, 1.0), (vs.y - 16.0) / maxf(n.size.y, 1.0))
	if sc > mx:
		sc = floorf(mx * 20.0) / 20.0
	HL.set_scale(k, sc, work)
	var s := HL.scale_of(k, work)
	n.pivot_offset = n.size * 0.5
	n.scale = Vector2(s, s)
	var v := _vrect(k)
	var mg := 0.0 if Rect2(Vector2.ZERO, vs).encloses(v) else 8.0     # passou da beira: fica um pouco para dentro
	var p := _fit(v.position, v.size, mg)
	if not p.is_equal_approx(v.position):
		n.position += p - v.position
		HL.put(k, vs, n.position, work)
	marks.queue_redraw()
	area.queue_redraw()                       # o relógio da zona acompanha o minimapa
	return s

## a barra da peça fica no alto; se a escolhida estiver embaixo dela, vai para baixo da tela (dá para ver a peça
## mudando de tamanho e de visibilidade)
func _place_bar() -> void:
	var x := (vs.x - bar.size.x) * 0.5
	var y := BAR_Y
	if sel != "" and els.has(sel) and _vrect(sel).grow(8.0).intersects(Rect2(x, BAR_Y, bar.size.x, bar.size.y)):
		y = vs.y - bar.size.y - 12.0
	bar.position = Vector2(x, y)

func _is_round(k: String) -> bool:
	var it: Array = HL.ITEMS[k]
	var look: String = it[8]
	return look.begins_with("svg:") and is_equal_approx(float(it[6]), float(it[7]))

# ---------------- desenho ----------------
## fundo: céu escuro em cima e chão embaixo, a grade fraquinha para alinhar e a mira no meio da tela
func _draw_bg() -> void:
	var w := vs.x
	var h := vs.y
	var c0 := Color(0.17, 0.21, 0.26)
	var c1 := Color(0.11, 0.13, 0.15)
	var c2 := Color(0.07, 0.075, 0.085)
	area.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.55), Vector2(0, h * 0.55)]),
		PackedColorArray([c0, c0, c1, c1]))
	area.draw_polygon(PackedVector2Array([Vector2(0, h * 0.55), Vector2(w, h * 0.55), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([c1, c1, c2, c2]))
	var g := Color(1, 1, 1, 0.035)
	var x := 40.0
	while x < w:
		area.draw_line(Vector2(x, 0), Vector2(x, h), g, 1.0)
		x += 40.0
	var y := 40.0
	while y < h:
		area.draw_line(Vector2(0, y), Vector2(w, y), g, 1.0)
		y += 40.0
	area.draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, h), Color(1, 1, 1, 0.07), 1.0)
	area.draw_line(Vector2(0, h * 0.5), Vector2(w, h * 0.5), Color(1, 1, 1, 0.07), 1.0)
	var m := Vector2(w, h) * 0.5
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		area.draw_line(m + d * 6.0, m + d * 16.0, Color(1, 1, 1, 0.35), 2.0)
	# relógio da zona: na partida fica embaixo do minimapa e vai junto quando o mapa muda de lugar ou de tamanho
	# (a mesma conta do hud_combat._draw_zone); aqui só para ver onde vai ficar
	if els.has("map"):
		var mr := _vrect("map")
		var zx := clampf(mr.get_center().x - 105.0, 4.0, maxf(4.0, w - 214.0))
		var zy := mr.end.y + 20.0
		if zy + 20.0 > h:
			zy = mr.position.y - 20.0
		area.draw_rect(Rect2(zx, zy - 16, 210, 32), Color(0.05, 0.06, 0.08, 0.5))
		area.draw_arc(Vector2(zx + 18, zy), 10.0, 0, TAU, 28, Color(0.25, 0.6, 1.0), 2.6, true)
		var f: Font = Game.font_body if Game.font_body else ThemeDB.fallback_font
		area.draw_string(f, Vector2(zx + 36, zy + 8), "2:30", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.95))

## contorno tracejado em todas as peças (até as invisíveis dá para achar) e o amarelo na escolhida
func _draw_marks() -> void:
	for k in els:
		if k == sel:
			continue
		var r := _vrect(k)
		if _is_round(k):
			_dash_circle(r.get_center(), r.size.x * 0.5 + 3.0, Color(1, 1, 1, 0.3))
		else:
			_dash_rect(r.grow(3.0), Color(1, 1, 1, 0.3))
	if sel != "" and els.has(sel):
		var r := _vrect(sel)
		if _is_round(sel):
			marks.draw_arc(r.get_center(), r.size.x * 0.5 + 5.0, 0.0, TAU, 72, Color(YEL.r, YEL.g, YEL.b, 0.25), 9.0, true)
			marks.draw_arc(r.get_center(), r.size.x * 0.5 + 5.0, 0.0, TAU, 72, YEL, 3.0, true)
		else:
			marks.draw_rect(r.grow(5.0), Color(YEL.r, YEL.g, YEL.b, 0.25), false, 9.0)
			marks.draw_rect(r.grow(5.0), YEL, false, 3.0)

func _dash_rect(r: Rect2, col: Color) -> void:
	var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		marks.draw_dashed_line(p[i], p[(i + 1) % 4], col, 1.5, 6.0)

func _dash_circle(c: Vector2, rad: float, col: Color) -> void:
	var n := maxi(12, int(rad * TAU / 12.0))
	for i in n:
		if i % 2 == 0:
			marks.draw_arc(c, rad, TAU * i / n, TAU * (i + 1) / n, 4, col, 1.5, true)

# ---------------- peças da tela ----------------
func _box(bg: Color, border: Color, rad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(rad)
	return sb

func _lbl(parent: Control, txt: String, sz: int, col: Color, title := false, f: Font = null) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", f if f else (Game.font_title if title else font_b))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _tex(parent: Control, t: Texture2D, r: Rect2, col := Color.WHITE, mat: Material = null) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.position = r.position
	tr.size = r.size
	tr.modulate = col
	tr.material = mat
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr

func _btn(txt: String, pos: Vector2, w: float, bg: Color, border: Color, cb: Callable, som := "toque") -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = Vector2(w, 52)
	var sb := _box(bg, border, 4)
	sb.set_border_width_all(2)
	b.add_theme_stylebox_override("panel", sb)
	top.add_child(b)
	var l := _lbl(b, txt, 28, Color.WHITE, true)
	l.size = Vector2(w, 52)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(b, cb, som)
	return b

## barra (de 0 a 100, ou de mn a mx com o passo st) no visual da sensibilidade (trilho claro, parte cheia vermelha,
## bolinha vermelha com anel branco)
func _slider(pos: Vector2, size: Vector2, mn := 0.0, mx := 100.0, st := 1.0) -> HSlider:
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = st
	sl.position = pos
	sl.size = size
	sl.focus_mode = Control.FOCUS_NONE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	track.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = RED
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	fill.set_corner_radius_all(3)
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var gimg := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	for y in 28:
		for x in 28:
			var d := Vector2(x - 13.5, y - 13.5).length()
			gimg.set_pixel(x, y, Color(1, 1, 1, clampf(13.0 - d, 0.0, 1.0)) if d > 8.0 else Color(RED.r, RED.g, RED.b, 1.0))
	var gt := ImageTexture.create_from_image(gimg)
	sl.add_theme_icon_override("grabber", gt)
	sl.add_theme_icon_override("grabber_highlight", gt)
	return sl
