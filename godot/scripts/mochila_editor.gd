## EDITAR MOCHILA (Inventário > ACESSÓRIOS > CHAVEIROS): a mochila grande no meio, girando com o dedo, os 3 locais
## (lateral esquerda, lateral direita e zíper da frente, 2 lugares em cada) à esquerda e os chaveiros do jogador à
## direita. Toque num lugar (na lista ou no ponto em cima da mochila), escolha o chaveiro (ele já aparece pendurado,
## balançando) e toque em EQUIPAR. O X do lugar tira o chaveiro. NV1/NV2/NV3 mostram a mochila de cada nível com a
## skin vestida (os chaveiros vão nos três).
## Grava em chaveiros.gd (Game.profile["chav_eq"]); ao fechar, o vestuário (wardrobe.gd) pendura de novo no personagem.
## Uso: var ed = preload("res://scripts/mochila_editor.gd").new(); ed.wd = vestuário; ed.lobby = lobby; ed.pre = id
extends CanvasLayer

const CAT = preload("res://scripts/chaveiros.gd")
const ChavFis = preload("res://scripts/chav_fis.gd")
const MO = preload("res://scripts/mochila.gd")
const Outfit = preload("res://scripts/outfit.gd")
const RED := Color(0.86, 0.12, 0.12)
const INK := Color(0.035, 0.04, 0.05, 0.94)
const LINE := Color(1, 1, 1, 0.1)
const YEL := Color("ffc933")
const RAR := {
	"lendario": ["LENDÁRIO", Color(1.0, 0.6, 0.12)],
	"epico": ["ÉPICO", Color(0.66, 0.32, 1.0)],
	"raro": ["RARO", Color(0.22, 0.58, 1.0)],
	"comum": ["COMUM", Color(0.6, 0.65, 0.68)],
}
const ORDEM := ["lendario", "epico", "raro", "comum"]
const ESC := [0.85, 1.0, 1.05]     # tamanho dos chaveiros em cada nível (o mesmo de mochila_fis.gd)
const PITCH := 0.2                 # a câmera olha um pouco de cima
const FOV := 30.0
const LEFT_W := 300.0
const RIGHT_W := 392.0

signal fechou

var wd                             # wardrobe.gd (some enquanto o editor está aberto)
var lobby                          # lobby.gd (LOJA)
var pre := ""                      # chaveiro já escolhido (veio do vestuário)
var lv := 2

var root: Control
var _vs := Vector2.ZERO
var vp: SubViewport
var cam: Camera3D
var _bag: Node3D                   # pivô no meio da mochila (gira e balança)
var _mi: MeshInstance3D            # a mochila
var _base: MeshInstance3D          # plataforma embaixo
var _anel: MeshInstance3D
var _ganchos: Array = []
var chav = null                    # chav_fis.gd
var _eq: Array = []                # os 6 lugares gravados
var _k := -1                       # lugar escolhido (0..5; -1 = nenhum)
var _sel := ""                     # chaveiro escolhido (aparece pendurado como prévia)
var _da_lista := false             # _sel foi escolhido na lista (segue para o lugar tocado depois)
var _yaw := 0.5
var _yaw_to := 0.5
var _yv := 0.0
var _zoom := 0.0                   # 0 = a mochila inteira, 1 = perto do local escolhido
var _zoom_to := 0.0
var _loc := -1                     # local da câmera de perto (0..2)
var _tgt := Vector3.ZERO
var _dist := 1.6
var _t := 0.0
var _drag := -1
var _drag_px := 0.0
var _h := 0.4                      # altura da mochila (m)
var _left: Control
var _right: Control
var _foot: Control
var _pins: Control
var _pin_loc: Array = []           # 3 marcadores (de longe: um por local)
var _pin_k: Array = []             # 6 marcadores (de perto: um por lugar)
var _lv_btns: Array = []
var _n_meus := -1
var _poll := 0.0
var _closing := false
var _cx := 0.0                     # meio do espaço livre entre os painéis (px)

func _ready() -> void:
	layer = 21                                 # por cima do vestuário (19) e das janelas dele (20)
	_vs = get_viewport().get_visible_rect().size
	_cx = (LEFT_W + 18.0 + (_vs.x - RIGHT_W - 18.0)) * 0.5
	_eq = CAT.equipados()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP        # nada passa para o vestuário embaixo
	add_child(root)
	_cena()
	_mochila()
	_moldura()
	_header()
	_left = Control.new()
	_left.position = Vector2(18, 96)
	_left.size = Vector2(LEFT_W, _vs.y - 200)
	root.add_child(_left)
	_right = Control.new()
	_right.position = Vector2(_vs.x - RIGHT_W - 18, 96)
	_right.size = Vector2(RIGHT_W, _vs.y - 200)
	root.add_child(_right)
	_foot = Control.new()
	_foot.position = Vector2(LEFT_W + 40, _vs.y - 92)
	_foot.size = Vector2(_vs.x - LEFT_W - 58, 80)
	root.add_child(_foot)
	_pins = Control.new()
	_pins.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_pins)
	_niveis()
	_fazer_pins()
	if wd and wd.get("show") and wd.show.vp:
		wd.show.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED     # a vitrine do vestuário fica parada
	if pre != "" and CAT.tem(pre):
		_escolher(pre)
	else:
		_tudo()
	_tgt = _alvo()
	_dist = _distancia()
	_camera()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

# ---------------- cena 3D: fundo escuro de estúdio, luzes, plataforma e a mochila ----------------
func _cena() -> void:
	var box := SubViewportContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(_vs)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.05, 0.06, 0.09)
	sm.sky_horizon_color = Color(0.2, 0.15, 0.16)
	sm.ground_horizon_color = Color(0.16, 0.12, 0.13)
	sm.ground_bottom_color = Color(0.03, 0.03, 0.04)
	sm.sun_angle_max = 1.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.66)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 28, 0)
	key.light_color = Color(1.0, 0.9, 0.78)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 6.0
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 205, 0)
	rim.light_color = Color(0.55, 0.7, 1.0)
	rim.light_energy = 0.8
	vp.add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-8, -60, 0)
	fill.light_color = Color(1.0, 0.7, 0.62)
	fill.light_energy = 0.35
	vp.add_child(fill)
	# brilho redondo atrás da mochila (dá fundo à cena)
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5.0, 5.0)
	glow.mesh = q
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.16, 0.14, 0.55))
	g.set_color(1, Color(0, 0, 0, 0))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 256
	gt.height = 256
	gm.albedo_texture = gt
	glow.material_override = gm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = Vector3(0, 0.05, -1.6)
	vp.add_child(glow)
	# plataforma redonda escura com o anel vermelho aceso (como a vitrine do vestuário)
	_base = MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.34
	cy.bottom_radius = 0.36
	cy.height = 0.04
	cy.radial_segments = 64
	_base.mesh = cy
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.08, 0.08, 0.09)
	pm.metallic = 0.7
	pm.roughness = 0.32
	_base.material_override = pm
	vp.add_child(_base)
	_anel = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.33
	tm.outer_radius = 0.345
	tm.rings = 64
	_anel.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.9, 0.1, 0.1)
	rm.emission_enabled = true
	rm.emission = Color(1.0, 0.12, 0.1)
	rm.emission_energy_multiplier = 2.2
	_anel.material_override = rm
	_anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp.add_child(_anel)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.02
	cam.far = 30.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	vp.add_child(cam)
	cam.make_current()
	_bag = Node3D.new()
	vp.add_child(_bag)

## a mochila do nível escolhido com a skin vestida; os ganchos vêm do corpo (tools/build_mochila.gd)
func _mochila() -> void:
	if _mi and is_instance_valid(_mi):
		_mi.queue_free()
	if chav:
		chav.limpar()
	var m: ArrayMesh = MO.mesh(lv, "")
	var cm: ArrayMesh = MO.mesh(lv, "_corpo")
	_ganchos = cm.get_meta("ganchos", []) if cm else []
	_mi = MeshInstance3D.new()
	_mi.mesh = m
	var bb := m.get_aabb()
	_h = bb.size.y
	_mi.position = -bb.get_center()
	_bag.add_child(_mi)
	var skin := Outfit.bag_skin(lv)
	if skin != "":
		MO.paint(_mi, skin, lv)
	var y0 := -bb.size.y * 0.5 - 0.11
	_base.position.y = y0 - 0.02
	_anel.position.y = y0
	if chav == null:
		chav = ChavFis.new()
	chav.montar(_bag, _ganchos, _ids(), ESC[clampi(lv, 1, 3) - 1])

## os 6 lugares como aparecem agora: os gravados com a prévia do chaveiro escolhido no lugar escolhido
func _ids() -> Array:
	var L := _eq.duplicate()
	if _k >= 0 and _sel != "":
		for i in L.size():
			if String(L[i]) == _sel:
				L[i] = ""
		L[_k] = _sel
	return L

# ---------------- tela: escurecer os lados, topo, níveis ----------------
func _moldura() -> void:
	for side in 2:
		var tr := TextureRect.new()
		var gt := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(0.02, 0.02, 0.03, 0.9))
		g.set_color(1, Color(0.02, 0.02, 0.03, 0.0))
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if side == 0 else Vector2(1, 0)
		gt.fill_to = Vector2(1, 0) if side == 0 else Vector2(0, 0)
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := LEFT_W + 120.0 if side == 0 else RIGHT_W + 140.0
		tr.size = Vector2(w, _vs.y)
		tr.position = Vector2(0 if side == 0 else _vs.x - w, 0)
		root.add_child(tr)
	var bar := Polygon2D.new()
	bar.polygon = PackedVector2Array([Vector2(0, _vs.y - 6), Vector2(_vs.x * 0.3, _vs.y - 6), Vector2(_vs.x * 0.3 + 6, _vs.y), Vector2(0, _vs.y)])
	bar.color = RED
	root.add_child(bar)

func _header() -> void:
	var tw := 470.0
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(0, 0), Vector2(tw, 0), Vector2(tw - 40, 74), Vector2(0, 74)])
	top.color = INK
	root.add_child(top)
	var red := Polygon2D.new()
	red.polygon = PackedVector2Array([Vector2(tw, 0), Vector2(tw + 12, 0), Vector2(tw - 28, 74), Vector2(tw - 40, 74)])
	red.color = RED
	root.add_child(red)
	# voltar (seta) + título
	var bk := Panel.new()
	bk.position = Vector2(14, 10)
	bk.size = Vector2(64, 54)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.skew = Vector2(0.18, 0)
	sb.border_color = RED
	sb.border_width_bottom = 3
	bk.add_theme_stylebox_override("panel", sb)
	root.add_child(bk)
	DZUI.icon(bk, "back", Vector2(16, 11), 32)
	DZUI.hit(bk, fechar, "fechar")
	DZUI.icon(root, "chaveiro", Vector2(94, 17), 40, YEL)
	var t := DZUI.label(root, "EDITAR MOCHILA", Vector2(146, 8), 42, Color.WHITE, true)
	t.size = Vector2(tw - 180, 60)
	DZUI.cabe(t, tw - 190)
	# loja (aba CHAVEIROS)
	var lj := Panel.new()
	lj.position = Vector2(_vs.x - 222, 12)
	lj.size = Vector2(200, 50)
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(0.05, 0.05, 0.07, 0.92)
	ls.skew = Vector2(0.18, 0)
	ls.border_color = YEL
	ls.border_width_bottom = 3
	ls.border_width_top = 1
	lj.add_theme_stylebox_override("panel", ls)
	root.add_child(lj)
	DZUI.icon(lj, "shop", Vector2(18, 11), 28, YEL)
	var ll := DZUI.label(lj, "LOJA", Vector2(56, 0), 26, Color.WHITE, true)
	ll.size = Vector2(136, 50)
	ll.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(lj, _loja, "abrir")

## NV1 / NV2 / NV3 em cima da mochila (a mesma skin nos três tamanhos)
func _niveis() -> void:
	var w := 74.0
	var x0 := _cx - (w * 3 + 16) * 0.5
	for i in 3:
		var p := Panel.new()
		p.position = Vector2(x0 + i * (w + 8), 90)
		p.size = Vector2(w, 40)
		root.add_child(p)
		var l := DZUI.label(p, (Game.t("Nv.%d") % (i + 1)).to_upper(), Vector2.ZERO, 20, Color.WHITE, true)
		l.size = p.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var n := i + 1
		DZUI.hit(p, func(): _nivel(n), "aba")
		_lv_btns.append(p)
	_pintar_niveis()

func _pintar_niveis() -> void:
	for i in _lv_btns.size():
		var on := i + 1 == lv
		var sb := StyleBoxFlat.new()
		sb.bg_color = RED if on else Color(0.04, 0.045, 0.06, 0.88)
		sb.border_color = Color(1, 0.5, 0.45, 0.9) if on else LINE
		sb.set_border_width_all(1)
		sb.border_width_bottom = 3 if on else 1
		sb.set_corner_radius_all(6)
		(_lv_btns[i] as Panel).add_theme_stylebox_override("panel", sb)

func _nivel(n: int) -> void:
	if n == lv:
		return
	lv = n
	_pintar_niveis()
	_mochila()
	_yv += 1.2

# ---------------- esquerda: os 3 locais com os 2 lugares de cada ----------------
func _draw_left() -> void:
	for c in _left.get_children():
		c.queue_free()
	var hh := minf(150.0, (_left.size.y - 24.0) / 3.0)
	var ts := minf(104.0, hh - 46.0)
	var ids := _ids()
	for L in 3:
		var y := L * (hh + 12.0)
		var lit := _k >= 0 and int(_k / 2) == L
		var p := Panel.new()
		p.position = Vector2(0, y)
		p.size = Vector2(LEFT_W, hh)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.3, 0.05, 0.06, 0.9) if lit else INK
		sb.border_color = Color(1, 0.4, 0.35, 0.8) if lit else LINE
		sb.set_border_width_all(1)
		sb.border_width_left = 4
		p.add_theme_stylebox_override("panel", sb)
		_left.add_child(p)
		var nome := Game.t(String(CAT.LOCAIS[L][1])).to_upper()
		var l := DZUI.label(p, nome, Vector2(16, 6), 19, Color.WHITE, true)
		l.size = Vector2(LEFT_W - 90, 30)
		DZUI.cabe(l, LEFT_W - 96)
		var n := 0
		for kk in CAT.LOCAIS[L][2]:
			if String(_eq[int(kk)]) != "":
				n += 1
		var cnt := DZUI.label(p, "%d/2" % n, Vector2(LEFT_W - 64, 8), 17, YEL if n > 0 else Color(1, 1, 1, 0.4), false, true)
		cnt.size = Vector2(50, 26)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var lb := Control.new()
		lb.position = Vector2.ZERO
		lb.size = Vector2(LEFT_W, 40)
		p.add_child(lb)
		var loc := L
		DZUI.hit(lb, func(): _local(loc), "aba")
		for j in 2:
			var k := int(CAT.LOCAIS[L][2][j])
			_lugar_tile(p, Vector2(16 + j * (ts + 16), 40), ts, k, String(ids[k]))

## um lugar: o ícone do chaveiro (ou +), o número e o X para tirar
func _lugar_tile(parent: Control, pos: Vector2, s: float, k: int, id: String) -> void:
	var on := k == _k
	var prev := id != "" and id != String(_eq[k])
	var t := Panel.new()
	t.position = pos
	t.size = Vector2(s, s)
	var sb := StyleBoxFlat.new()
	var col: Color = RAR[String(CAT.info(id).get("rar", "comum"))][1] if id != "" else Color(1, 1, 1, 0.3)
	sb.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.95) if id != "" else Color(0.06, 0.065, 0.08, 0.9)
	sb.border_color = YEL if on else (Color(col.r, col.g, col.b, 0.7) if id != "" else Color(1, 1, 1, 0.16))
	sb.set_border_width_all(3 if on else 1)
	sb.set_corner_radius_all(8)
	if on:
		sb.shadow_color = Color(YEL.r, YEL.g, YEL.b, 0.35)
		sb.shadow_size = 8
	t.add_theme_stylebox_override("panel", sb)
	parent.add_child(t)
	if id == "":
		DZUI.icon(t, "plus", Vector2(s * 0.32, s * 0.32), s * 0.36, Color(1, 1, 1, 0.45 if not on else 0.9))
	else:
		var img := TextureRect.new()
		var ic := CAT.icone(id)
		if ResourceLoader.exists(ic):
			img.texture = load(ic)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.position = Vector2(6, 6)
		img.size = Vector2(s - 12, s - 12)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.modulate.a = 0.6 if prev else 1.0
		t.add_child(img)
	var nl := DZUI.label(t, str(k % 2 + 1), Vector2(7, s - 26), 16, Color(1, 1, 1, 0.75), false, true)
	nl.size = Vector2(20, 22)
	var kk := k
	DZUI.hit(t, func(): _lugar(kk), "toque")
	if id != "" and not prev:
		var x := Panel.new()
		x.position = Vector2(s - 30, -6)
		x.size = Vector2(36, 36)
		var xs := StyleBoxFlat.new()
		xs.bg_color = Color(0.1, 0.1, 0.12, 0.96)
		xs.border_color = Color(1, 0.45, 0.4, 0.9)
		xs.set_border_width_all(2)
		xs.set_corner_radius_all(18)
		x.add_theme_stylebox_override("panel", xs)
		t.add_child(x)
		DZUI.icon(x, "close", Vector2(9, 9), 18)
		DZUI.hit(x, func(): _tirar(kk), "fechar")

# ---------------- direita: os chaveiros do jogador ----------------
func _draw_right() -> void:
	for c in _right.get_children():
		c.queue_free()
	var meus := CAT.meus()
	_n_meus = meus.size()
	var hd := DZUI.label(_right, Game.t("MEUS CHAVEIROS") + "  (%d)" % meus.size(), Vector2(4, 0), 24, Color.WHITE, true)
	hd.size = Vector2(RIGHT_W - 8, 36)
	var ln := ColorRect.new()
	ln.color = Color(RED.r, RED.g, RED.b, 0.8)
	ln.position = Vector2(4, 38)
	ln.size = Vector2(RIGHT_W - 8, 2)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(ln)
	if meus.is_empty():
		var p := DZUI.panel(_right, Vector2(0, 52), Vector2(RIGHT_W, _right.size.y - 52), Color(0.03, 0.035, 0.045, 0.85), 10, LINE)
		DZUI.icon(p, "chaveiro", Vector2((RIGHT_W - 84) * 0.5, 40), 84, Color(1, 1, 1, 0.2))
		var l := DZUI.label(p, "VOCÊ AINDA NÃO TEM CHAVEIROS", Vector2(16, 140), 22, Color(1, 1, 1, 0.75), true)
		l.size = Vector2(RIGHT_W - 32, 70)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var b := Panel.new()
		b.position = Vector2(40, 236)
		b.size = Vector2(RIGHT_W - 80, 62)
		var sb := StyleBoxFlat.new()
		sb.bg_color = RED
		sb.skew = Vector2(0.18, 0)
		sb.border_color = Color(1, 0.55, 0.5)
		sb.border_width_bottom = 4
		b.add_theme_stylebox_override("panel", sb)
		p.add_child(b)
		var bl := DZUI.label(b, "IR PARA A LOJA", Vector2.ZERO, 26, Color.WHITE, true)
		bl.size = b.size
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(bl, b.size.x - 20)
		DZUI.hit(b, _loja, "abrir")
		return
	meus.sort_custom(func(a, b):
		var ra := ORDEM.find(String(CAT.info(a).get("rar", "comum")))
		var rb := ORDEM.find(String(CAT.info(b).get("rar", "comum")))
		return ra < rb or (ra == rb and String(CAT.info(a).name) < String(CAT.info(b).name)))
	var sc := ScrollContainer.new()
	sc.position = Vector2(0, 50)
	sc.size = Vector2(RIGHT_W, _right.size.y - 50)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right.add_child(sc)
	var gr := GridContainer.new()
	gr.columns = 3
	gr.add_theme_constant_override("h_separation", 8)
	gr.add_theme_constant_override("v_separation", 8)
	sc.add_child(gr)
	var cw := floorf((RIGHT_W - 2 * 8.0 - 10.0) / 3.0)
	for id in meus:
		_card(gr, String(id), Vector2(cw, cw * 1.16))

func _card(parent: Control, id: String, sz: Vector2) -> void:
	var it := CAT.info(id)
	var col: Color = RAR[String(it.get("rar", "comum"))][1]
	var on := id == _sel
	var onde := _eq.find(id)
	var c := Panel.new()
	c.custom_minimum_size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 0.95).lerp(Color(col.r, col.g, col.b, 0.95), 0.16)
	sb.border_color = YEL if on else Color(col.r, col.g, col.b, 0.55)
	sb.set_border_width_all(3 if on else 1)
	sb.set_corner_radius_all(8)
	c.add_theme_stylebox_override("panel", sb)
	c.clip_contents = true
	parent.add_child(c)
	var img := TextureRect.new()
	var ic := CAT.icone(id)
	if ResourceLoader.exists(ic):
		img.texture = load(ic)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(8, 6)
	img.size = Vector2(sz.x - 16, sz.y - 40)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(img)
	var band := ColorRect.new()
	band.color = Color(0, 0, 0, 0.5)
	band.position = Vector2(0, sz.y - 32)
	band.size = Vector2(sz.x, 32)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(band)
	var nm := DZUI.label(c, String(it.name), Vector2(6, sz.y - 31), 13, Color.WHITE, false, true)
	nm.size = Vector2(sz.x - 12, 28)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	DZUI.cabe(nm, sz.x - 12, 0.7)
	var rb := ColorRect.new()
	rb.color = col
	rb.position = Vector2(0, sz.y - 3)
	rb.size = Vector2(sz.x, 3)
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(rb)
	if onde >= 0:
		# já pendurado: o lugar onde está
		var et := DZUI.panel(c, Vector2(4, 4), Vector2(10, 22), Color(0.05, 0.3, 0.1, 0.92), 5, Color(0.5, 1, 0.55, 0.6))
		var el := DZUI.label(et, _curto(onde), Vector2(6, 1), 12, Color(0.75, 1, 0.8), false, true)
		et.size.x = el.get_minimum_size().x + 12
	DZUI.hit(c, func(): _escolher(id), "toque")

## "ESQ 1", "DIR 2", "FRENTE 1"...
func _curto(k: int) -> String:
	var L := int(k / 2)
	var nomes := ["ESQ", "DIR", "FRENTE"]
	return "%s %d" % [Game.t(nomes[L]), k % 2 + 1]

# ---------------- rodapé: o que está escolhido + EQUIPAR / REMOVER ----------------
func _draw_foot() -> void:
	for c in _foot.get_children():
		c.queue_free()
	var w := _foot.size.x
	var info := Panel.new()
	info.size = Vector2(w - 300, 76)
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	var col := YEL
	if _sel != "":
		col = RAR[String(CAT.info(_sel).get("rar", "comum"))][1]
	sb.border_color = col
	sb.border_width_left = 5
	info.add_theme_stylebox_override("panel", sb)
	info.clip_contents = true
	_foot.add_child(info)
	if _k < 0 or _sel == "":
		var dica := "Toque num lugar da mochila e escolha o chaveiro." if _k < 0 else "Escolha um chaveiro para este lugar."
		if _k >= 0:
			var ln := DZUI.label(info, Game.t(String(CAT.LOCAIS[int(_k / 2)][1])).to_upper() + " · %d" % (_k % 2 + 1), Vector2(16, 6), 22, YEL, true)
			ln.size = Vector2(info.size.x - 24, 32)
		var d := DZUI.label(info, dica, Vector2(16, 40 if _k >= 0 else 22), 17 if _k >= 0 else 20, Color(1, 1, 1, 0.75))
		d.size = Vector2(info.size.x - 24, 30)
		DZUI.cabe(d, info.size.x - 30, 0.7)
		if _k >= 0 and String(_eq[_k]) != "":
			_btn(Vector2(w - 284, 0), Vector2(284, 76), "REMOVER", false, func(): _tirar(_k), "fechar")
		return
	var it := CAT.info(_sel)
	var nm := DZUI.label(info, String(it.name), Vector2(16, 6), 24, Color.WHITE, true)
	nm.size = Vector2(info.size.x - 24, 34)
	DZUI.cabe(nm, info.size.x - 30)
	DZUI.icon(info, "rarity", Vector2(16, 46), 14, col)
	var rl := DZUI.label(info, String(RAR[String(it.get("rar", "comum"))][0]), Vector2(36, 42), 15, col, false, true)
	var x := 36.0 + rl.get_minimum_size().x + 18.0
	var onde := Game.t(String(CAT.LOCAIS[int(_k / 2)][1])).to_upper() + " · %d" % (_k % 2 + 1)
	var ol := DZUI.label(info, onde, Vector2(x, 42), 15, YEL, false, true)
	ol.size = Vector2(info.size.x - x - 12, 24)
	ol.clip_text = true
	if String(_eq[_k]) == _sel:
		_btn(Vector2(w - 284, 0), Vector2(284, 76), "REMOVER", false, func(): _tirar(_k), "fechar")
	else:
		_btn(Vector2(w - 284, 0), Vector2(284, 76), "EQUIPAR", true, _equipar, "confirmar")

func _btn(pos: Vector2, size: Vector2, text: String, hot: bool, cb: Callable, som := "toque") -> void:
	var b := Panel.new()
	b.position = pos
	b.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if hot else Color(0.12, 0.13, 0.15, 0.95)
	sb.skew = Vector2(0.22, 0)
	sb.border_color = Color(1, 0.55, 0.5) if hot else Color(1, 1, 1, 0.3)
	sb.border_width_top = 2
	sb.border_width_bottom = 4
	sb.shadow_color = Color(0.9, 0.1, 0.1, 0.4) if hot else Color(0, 0, 0, 0.3)
	sb.shadow_size = 10
	b.add_theme_stylebox_override("panel", sb)
	_foot.add_child(b)
	var l := DZUI.label(b, text, Vector2.ZERO, 34, Color.WHITE, true)
	l.size = size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, size.x - 24)
	DZUI.hit(b, cb, som)

# ---------------- marcadores em cima da mochila ----------------
func _fazer_pins() -> void:
	for L in 3:
		var p := _pin(46.0, "plus")
		var loc := L
		DZUI.hit(p, func(): _local(loc), "toque")
		_pin_loc.append(p)
	for k in 6:
		var p := _pin(34.0, "")
		var l := DZUI.label(p, str(k % 2 + 1), Vector2.ZERO, 18, Color.WHITE, true)
		l.size = p.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.name = "n"
		var kk := k
		DZUI.hit(p, func(): _lugar(kk), "toque")
		_pin_k.append(p)

func _pin(s: float, ic: String) -> Panel:
	var p := Panel.new()
	p.size = Vector2(s, s)
	p.pivot_offset = p.size * 0.5
	p.visible = false
	_pins.add_child(p)
	if ic != "":
		DZUI.icon(p, ic, Vector2(s * 0.27, s * 0.27), s * 0.46)
	return p

func _pin_estilo(p: Panel, cor: Color, cheio: bool) -> void:
	var st := "%s%s" % [cor.to_html(), cheio]
	if String(p.get_meta("st", "")) == st:
		return
	p.set_meta("st", st)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(cor.r, cor.g, cor.b, 0.85) if cheio else Color(0.03, 0.03, 0.05, 0.6)
	sb.border_color = cor
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(p.size.x * 0.5))
	sb.shadow_color = Color(cor.r, cor.g, cor.b, 0.4)
	sb.shadow_size = 6
	p.add_theme_stylebox_override("panel", sb)

## posição na tela de um ponto da malha da mochila e se ele está virado para a câmera
func _na_tela(pm: Vector3, nm: Vector3) -> Array:
	var T := _mi.global_transform
	var pw: Vector3 = T * pm
	var nw: Vector3 = (T.basis * nm).normalized()
	var vis := nw.dot((cam.global_position - pw).normalized()) > 0.2 and not cam.is_position_behind(pw)
	return [cam.unproject_position(pw), vis]

func _mexer_pins() -> void:
	if _ganchos.size() < 6:
		for p in _pin_loc + _pin_k:
			(p as Control).visible = false
		return
	var perto := _zoom_to > 0.5 and _loc >= 0
	var girando := _drag >= 0 and _drag_px > 14.0
	var pulso := 1.0 + 0.08 * sin(_t * 5.0)
	var ids := _ids()
	for L in 3:
		var p: Panel = _pin_loc[L]
		var ks: Array = CAT.LOCAIS[L][2]
		var g0: Dictionary = _ganchos[int(ks[0])]
		var g1: Dictionary = _ganchos[int(ks[1])]
		var r := _na_tela(((g0.p as Vector3) + (g1.p as Vector3)) * 0.5 + Vector3(0, 0.035, 0), ((g0.n as Vector3) + (g1.n as Vector3)) * 0.5)
		p.visible = not perto and bool(r[1]) and not girando
		if p.visible:
			var cheio := String(ids[int(ks[0])]) != "" and String(ids[int(ks[1])]) != ""
			_pin_estilo(p, YEL if (_k >= 0 and int(_k / 2) == L) else Color(1, 1, 1, 0.9), false)
			p.position = (r[0] as Vector2) - p.size * 0.5
			p.scale = Vector2.ONE * (pulso if not cheio else 1.0)
	for k in 6:
		var p: Panel = _pin_k[k]
		var g: Dictionary = _ganchos[k]
		var r := _na_tela((g.p as Vector3) + Vector3(0, 0.022, 0), g.n)
		p.visible = perto and int(k / 2) == _loc and bool(r[1]) and not girando
		if p.visible:
			var on := k == _k
			_pin_estilo(p, YEL if on else Color(1, 1, 1, 0.85), on)
			if bool(p.get_meta("on", false)) != on:
				p.set_meta("on", on)
				(p.get_node("n") as Label).add_theme_color_override("font_color", Color(0.1, 0.08, 0.02) if on else Color.WHITE)
			p.position = (r[0] as Vector2) - p.size * 0.5
			p.scale = Vector2.ONE * (pulso if on else 1.0)

# ---------------- ações ----------------
func _tudo() -> void:
	_draw_left()
	_draw_right()
	_draw_foot()

## tocou num local (nome na lista ou marcador na mochila): o primeiro lugar vazio dele (ou o 1)
func _local(L: int) -> void:
	var ks: Array = CAT.LOCAIS[L][2]
	var k := int(ks[0])
	if String(_eq[k]) != "" and String(_eq[int(ks[1])]) == "":
		k = int(ks[1])
	_lugar(k)

## escolheu um lugar: a mochila vira para ele e a câmera chega perto; o chaveiro escolhido aparece ali (prévia)
func _lugar(k: int) -> void:
	_k = k
	if not _da_lista or _sel == "":
		_sel = String(_eq[k])             # mostra o que está pendurado ali (ou nada)
		_da_lista = false
	_foco(int(k / 2))
	_prever()
	_tudo()

## escolheu um chaveiro na lista: vai para o lugar escolhido (sem lugar: onde ele já está, ou o primeiro vazio)
func _escolher(id: String) -> void:
	if not CAT.tem(id):
		return
	_sel = id
	_da_lista = true
	if _k < 0:
		var onde := _eq.find(id)
		if onde < 0:
			onde = _eq.find("")
		_k = maxi(onde, 0)
		_foco(int(_k / 2))
	_prever()
	_tudo()
	_yv += 0.6

func _equipar() -> void:
	if _k < 0 or _sel == "" or not CAT.tem(_sel):
		return
	CAT.equipar(_k, _sel)
	_eq = CAT.equipados()
	_da_lista = false
	_prever()
	_tudo()
	_yv += 1.4                             # a mochila dá um tranquinho e os chaveiros balançam
	DZUI.som("confirmar")

func _tirar(k: int) -> void:
	if k < 0:
		return
	CAT.equipar(k, "")
	_eq = CAT.equipados()
	if _k == k:
		_sel = ""
		_da_lista = false
	_prever()
	_tudo()
	_yv -= 0.8

func _prever() -> void:
	if chav:
		chav.atualizar(_ids())

## vira a mochila para o local L (um pouco de lado, para ver a forma) e chega perto
func _foco(L: int) -> void:
	if _ganchos.size() < 6:
		return
	var ks: Array = CAT.LOCAIS[L][2]
	var n: Vector3 = ((_ganchos[int(ks[0])].n as Vector3) + (_ganchos[int(ks[1])].n as Vector3))
	var a := atan2(-n.x, n.z)
	a += -0.35 * signf(a) if absf(a) > 0.5 else 0.3
	# o caminho mais curto até lá
	_yaw_to = _yaw + wrapf(a - _yaw, -PI, PI)
	_loc = L
	_zoom_to = 1.0

func _loja() -> void:
	if lobby and is_instance_valid(lobby) and lobby.has_method("_shop"):
		lobby._shop("chav")

func fechar() -> void:
	if _closing:
		return
	_closing = true
	if wd and is_instance_valid(wd):
		if wd.get("show") and wd.show.vp:
			wd.show.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if wd.has_method("chav_mudou"):
			wd.chav_mudou()
	fechou.emit()
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)

# ---------------- girar com o dedo ----------------
func _input(e: InputEvent) -> void:
	if _closing:
		return
	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		var dentro := st.position.x > LEFT_W + 30.0 and st.position.x < _vs.x - RIGHT_W - 30.0 and st.position.y > 140.0 and st.position.y < _vs.y - 100.0
		if st.pressed and dentro and _drag < 0:
			_drag = st.index
			_drag_px = 0.0
		elif not st.pressed and st.index == _drag:
			_drag = -1
	elif e is InputEventScreenDrag and _drag >= 0:
		var sd := e as InputEventScreenDrag
		if sd.index != _drag:
			return
		_drag_px += absf(sd.relative.x)
		_yaw_to += sd.relative.x * 0.012
		if _drag_px > 14.0:
			_zoom_to = 0.0                  # girando: a câmera se afasta para ver a mochila inteira

# ---------------- a cada quadro: giro com mola, balanço leve, câmera e física dos chaveiros ----------------
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	# giro: mola um pouco solta (passa um tiquinho e volta), os chaveiros sentem
	var K := 34.0
	var D := 2.0 * 0.62 * sqrt(K)
	_yv += ((_yaw_to - _yaw) * K - _yv * D) * dt
	_yaw += _yv * dt
	# parada, a mochila respira de leve (os chaveiros nunca ficam duros)
	var bob := sin(_t * 2.4) * 0.004
	var rx := sin(_t * 1.9) * 0.018
	var rz := sin(_t * 1.3 + 0.7) * 0.022
	_bag.transform = Transform3D(Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, rx) * Basis(Vector3.BACK, rz), Vector3(0, bob, 0))
	_zoom = lerpf(_zoom, _zoom_to, 1.0 - exp(-5.0 * dt))
	var k := 1.0 - exp(-6.0 * dt)
	_tgt = _tgt.lerp(_alvo(), k)
	_dist = lerpf(_dist, _distancia(), k)
	_camera()
	if chav:
		chav.passo(_mi.global_transform, dt, true)
	_mexer_pins()
	# comprou na loja (aberta daqui): a lista se atualiza
	_poll -= dt
	if _poll <= 0.0:
		_poll = 0.5
		if CAT.meus().size() != _n_meus:
			_draw_right()

## para onde a câmera olha: o meio da mochila (um pouco abaixo, os chaveiros pendem) ou o local escolhido
func _alvo() -> Vector3:
	var c := Vector3(0, -0.04, 0)
	if _loc < 0 or _ganchos.size() < 6 or _zoom < 0.01:
		return c
	var ks: Array = CAT.LOCAIS[_loc][2]
	var pm := ((_ganchos[int(ks[0])].p as Vector3) + (_ganchos[int(ks[1])].p as Vector3)) * 0.5 - Vector3(0, 0.045, 0)
	return c.lerp(_mi.global_transform * pm, _zoom)

func _distancia() -> float:
	var longe := (_h + 0.34) / (2.0 * tan(deg_to_rad(FOV * 0.5))) / 0.8
	return lerpf(longe, 0.8, _zoom)

## câmera: atrás do alvo, um pouco de cima, deslocada para a mochila ficar no meio do espaço entre os painéis
func _camera() -> void:
	var d := Vector3(0, sin(PITCH), cos(PITCH))
	cam.position = _tgt + d * _dist
	cam.look_at(_tgt, Vector3.UP)
	var upp := 2.0 * _dist * tan(deg_to_rad(FOV * 0.5)) / _vs.y
	cam.h_offset = -(_cx - _vs.x * 0.5) * upp
