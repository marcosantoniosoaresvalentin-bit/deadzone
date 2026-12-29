## CAIXA GANHA: toda caixa que o jogador ganha (passe, missões, presentes, ranking) aparece aqui primeiro, com ABRIR
## ou OK. OK deixa a caixa guardada no inventário (OUTROS > CAIXAS); ABRIR abre na hora. O ABRIR do inventário
## também usa esta tela (abrir direto).
##  - A caixa é a 3D do jogo (caixa3d.gd: o modelo da caixa com a tampa de verdade, presa na dobradiça de trás),
##    pintada na cor de cada caixa. Chegando, ela cai no chão (a tampa quica com o tranco) e fica balançando de leve;
##    de vez em quando a tampa dá um pulinho e a luz escapa pela fresta.
##  - Abrindo: a caixa treme e a tampa bate por dentro três vezes, cada vez mais forte (a luz escapa pela fresta), as
##    travas estalam, a tampa sobe na dobradiça até encostar lá atrás e a luz sai de dentro (coluna de luz, faíscas,
##    clarão); depois cada item aparece no VOCÊ GANHOU (premio.gd): skin com EQUIPAR ou OK (as duas deixam a skin
##    no inventário, e dá para equipar ou tirar depois a qualquer hora).
##  - Sons feitos em código (tools/gen_sons_caixa.py): assets/sfx/ui/caixa_cai, _bate, _trava, _abre e _brilho.
##  - A caixa já está no inventário quando esta tela abre (caixas.gd add); ABRIR tira uma e entrega o que tem
##    dentro (caixas.gd abrir) antes da animação, então nada se perde se o jogo fechar no meio.
## Uso: load("res://scripts/caixa_tela.gd").ganhou(tela, "rk1", 1, func(acao): ...)    (acao: "ok" ou "abriu")
##      load("res://scripts/caixa_tela.gd").abrir(tela, "lendario", func(acao): ...)   (inventário)
##      load("res://scripts/caixa_tela.gd").fila(tela, [["raro", 2], ["m:d:0", 1]], func(acao): ...)
extends CanvasLayer

const CX = preload("res://scripts/caixas.gd")
const C3D := "res://scripts/caixa3d.gd"
const TELA := "res://scripts/caixa_tela.gd"
const SOM := "res://assets/sfx/ui/caixa_%s.ogg"
const TEMA = preload("res://scripts/ui_tema.gd")
const YEL := Color("f5c96a")            # TEMA.AMBAR_CLARO
const INK := Color("1a1308")            # TEMA.TINTA
const RAR_NOME := {"comum": "COMUM", "raro": "RARA", "epico": "ÉPICA", "lendario": "LENDÁRIA"}
# a janela 3D (em pontos da interface) e a câmera: de frente, um pouco de lado e de cima
const VP := Vector2(820, 620)
const CAM_AZ := 34.0
const CAM_EL := 21.0
const CAM_D := 3.95
const CAM_FOV := 30.0
const ALVO := Vector3(0, 0.17, 0)
const BASE := -0.33          # o pé da caixa (caixa3d.gd)
const BOCA := 0.21           # a boca da caixa (a emenda da tampa)
const DOB := -0.306          # a dobradiça (atrás)
const FRENTE := 0.315        # a frente e os lados da caixa, na altura da emenda
const LADO := 0.45
# chegando
const ALTURA := 1.8          # de onde ela cai
const QUEDA := 0.36
# abrindo: [quando, graus que a tampa pula, volume, tom] de cada batida por dentro
const BATIDAS := [[0.3, 3.5, -8.0, 1.0], [0.6, 5.5, -5.0, 1.05], [0.88, 8.5, -2.0, 1.1]]
const T_TRAVA := 1.12        # as travas estalam e a tampa solta
const T_SOM_ABRE := 1.24     # o rangido começa um pouco antes (a batida no fim cai junto com a tampa)
const T_SOBE := 1.3          # a tampa sobe
const T_TOPO := 1.76         # chega lá atrás
const T_LUZ := 1.36          # a luz sai
const T_PREMIO := 2.35       # os itens
const ABERTA := 104.0        # a tampa encostada para trás
const PICO := 8.0            # quanto ela passa antes de assentar

var k := ""                  # tipo da caixa (caixas.gd)
var n := 1                   # quantas vieram juntas
var direto := false          # abre na hora (inventário)
var on_fim := Callable()
var root: Control
var _vs := Vector2(1280, 720)
var _c := Vector2.ZERO       # o meio da caixa na tela
var _cor := Color.WHITE
var _esc := 1.0              # pixels de verdade por ponto da interface
var _sv: SubViewport
var _tr: TextureRect
var _tr0 := Vector2.ZERO
var _cam: Camera3D
var _pe: Node3D              # o pé da caixa: o tranco e o balanço giram em volta dele
var _cx: Node3D              # caixa3d.gd
var _sombra: Node2D
var _fresta: Node2D
var _coluna: Node2D
var _glow: TextureRect
var _rays: Control
var _brasas: CPUParticles2D
var _info: Control
var _btns: Control
var _tt: Label
var _itens: Array = []
var _busy := false
var _fechando := false
var _fase := ""
var _t := 0.0
var _feito := {}
var _treme := 0.0            # tremor da tela (pontos)
var _vaza := 0.0             # luz escapando pela fresta (0 a 1)
var _luz := 0.0              # coluna de luz saindo de dentro (0 a 1)
var _tex_faixa: GradientTexture2D

# ---------------- abrir a tela ----------------
## caixa nova (já guardada no inventário): ABRIR ou OK
static func ganhou(host: Node, kk: String, nn := 1, fim := Callable()) -> CanvasLayer:
	var t = load(TELA).new()
	t.k = kk
	t.n = maxi(1, nn)
	t.on_fim = fim
	host.add_child(t)
	return t

## abre uma caixa guardada (inventário)
static func abrir(host: Node, kk: String, fim := Callable()) -> CanvasLayer:
	var t = load(TELA).new()
	t.k = kk
	t.direto = true
	t.on_fim = fim
	host.add_child(t)
	return t

## várias caixas novas, uma depois da outra: L = [[tipo, quantas], ...]
static func fila(host: Node, L: Array, fim := Callable(), i := 0) -> void:
	if i >= L.size() or not is_instance_valid(host):
		if fim.is_valid():
			fim.call("ok")
		return
	var e: Array = L[i]
	ganhou(host, String(e[0]), int(e[1]), func(_a): load(TELA).fila(host, L, fim, i + 1))

## item de presente: caixa vem para cá (ABRIR ou OK); o resto vai direto para o VOCÊ GANHOU
static func mostrar_item(host: Node, it: Dictionary, fim := Callable()) -> void:
	if String(it.get("tipo", "")) == "caixa" and CX.existe(String(it.get("id", ""))):
		ganhou(host, String(it.get("id", "")), 1, fim)
	else:
		load("res://scripts/premio.gd").mostrar(host, it, fim)

func _ready() -> void:
	layer = 23
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()
	add_child(root)
	var I := CX.info(k)
	if I.is_empty():
		_fim.call_deferred("ok")
		return
	_monta(I)
	_fase = "surge" if direto else "cai"
	_t = 0.0

# ---------------- peças ----------------
func _lbl(parent: Control, t: String, pos: Vector2, sz: int, col: Color, title := true, w := 0.0) -> Label:
	var l := DZUI.label(parent, t, pos, sz, col, title, not title)
	if title:
		l.add_theme_font_override("font", TEMA.fonte_titulo(1))     # a letra de título do jogo (Anton reta)
	if w > 0.0:
		l.size.x = w
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _pill(parent: Control, t: String, bg: Color, fg: Color, border: Color) -> Panel:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", TEMA.fonte_corpo(800, 1))
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", fg)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := l.get_minimum_size().x + 28
	# etiqueta do tema: cor da etiqueta bem escura por dentro, o contorno na cor e a ponta cortada (bg fica de lado)
	var p := Panel.new()
	p.position = Vector2.ZERO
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

## brilho redondo (do meio para fora)
static func _brilho_tex(col: Color) -> GradientTexture2D:
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, col)
	gr.set_color(1, Color(col.r, col.g, col.b, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	return gt

## faixa de luz: forte no meio e sumindo dos lados (coluna e fachos)
static func _faixa_tex() -> GradientTexture2D:
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.8, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.25), Color(1, 1, 1, 1), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
	gt.gradient = gr
	gt.width = 64
	gt.height = 4
	return gt

## faísca: miolo forte e borda curta
static func _faisca_tex() -> GradientTexture2D:
	var gt := _brilho_tex(Color.WHITE)
	gt.gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gt.gradient.add_point(0.18, Color(1, 1, 1, 0.9))
	gt.gradient.add_point(0.45, Color(1, 1, 1, 0.22))
	gt.width = 64
	gt.height = 64
	return gt

func _btn(parent: Control, pos: Vector2, sz: Vector2, txt: String, hot: bool, cb: Callable, som := "toque") -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.pivot_offset = sz * 0.5
	parent.add_child(b)
	# botão do tema: âmbar (a ação certa) ou escuro com a borda metálica
	var tipo := "principal" if hot else "secundario"
	var l := DZUI.label(b, txt, Vector2.ZERO, 34, TEMA.TINTA if hot else TEMA.TEXTO, true)
	l.add_theme_font_override("font", TEMA.fonte_titulo(1))
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, sz.x - 36.0, 0.6)
	var h := DZUI.hit(b, cb, som)
	TEMA.estados_hit(h, b, TEMA.caixa_botao(tipo, "normal"), TEMA.caixa_botao(tipo, "pressed"))
	return b

func _som(nome: String, vol := 0.0, tom := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load(SOM % nome)
	p.volume_db = vol
	p.pitch_scale = tom
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

static func _add_mat() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m

## acontece uma vez só em cada animação
func _uma(nome: String) -> bool:
	if _feito.has(nome):
		return false
	_feito[nome] = true
	return true

## ponto da caixa (no espaço dela, já com o tranco e o balanço) na tela; da_caixa = false: ponto do mundo 3D
func _tela(p: Vector3, da_caixa := true) -> Vector2:
	var w := _cx.global_transform * p if da_caixa else p
	return _tr.position + _cam.unproject_position(w) / _esc

# ---------------- montar ----------------
func _monta(I: Dictionary) -> void:
	_cor = I.cor
	var col := _cor
	_c = _vs * 0.5 + Vector2(0, -40)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	# brilho e raios girando na cor da caixa
	_glow = TextureRect.new()
	_glow.texture = _brilho_tex(Color(col.r, col.g, col.b, 0.5))
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.size = Vector2(780, 580)
	_glow.position = _c - _glow.size * 0.5
	_glow.pivot_offset = _glow.size * 0.5
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_glow)
	_rays = Control.new()
	_rays.position = _c
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_rays)
	_rays.draw.connect(func():
		for i in 16:
			var a := TAU * i / 16.0
			var w := 0.08 if i % 2 == 0 else 0.045
			_rays.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a - w), sin(a - w)) * 760.0,
				Vector2(cos(a + w), sin(a + w)) * 760.0]), Color(col.r, col.g, col.b, 0.085 if i % 2 == 0 else 0.045)))
	_rays.create_tween().set_loops().tween_property(_rays, "rotation", TAU, 44.0).from(0.0)
	# sombra no chão, a caixa 3D, a luz da fresta e a coluna de luz
	_sombra = Node2D.new()
	root.add_child(_sombra)
	_sombra.draw.connect(_desenha_sombra)
	_monta_3d()
	_fresta = Node2D.new()
	_fresta.material = _add_mat()
	root.add_child(_fresta)
	_fresta.draw.connect(_desenha_fresta)
	_tex_faixa = _faixa_tex()
	_coluna = Node2D.new()
	_coluna.material = _add_mat()
	root.add_child(_coluna)
	_coluna.draw.connect(_desenha_coluna)
	# onde a caixa fechada fica na tela (para o título e o nome)
	var topo := 1e9
	var fundo := -1e9
	for x in [-0.34, 0.34]:
		for y in [BASE, 0.33]:
			for z in [-0.49, 0.49]:
				var p := _tr0 + _cam.unproject_position(Vector3(x, y, z)) / _esc
				topo = minf(topo, p.y)
				fundo = maxf(fundo, p.y)
	# título, nome, chips e o que tem dentro
	if not direto:
		_tt = _lbl(root, "NOVA CAIXA!" if n <= 1 else Game.t("%d CAIXAS NOVAS!") % n, Vector2(0, maxf(6.0, topo - 104)), 56, YEL, true, _vs.x)
		_tt.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.01, 0.95))
		_tt.add_theme_constant_override("outline_size", 12)
		_tt.pivot_offset = Vector2(_vs.x * 0.5, 36)
	_info = Control.new()
	_info.position = Vector2(0, fundo + 2)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_info)
	var nm := _lbl(_info, String(I.nome).to_upper(), Vector2.ZERO, 40, Color.WHITE, true, _vs.x)
	nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	nm.add_theme_constant_override("outline_size", 8)
	if not direto:
		var rc := TEMA.cor_raridade(String(I.rar))
		var chips := [[String(RAR_NOME.get(String(I.rar), "")), Color(rc, 0.22), rc.lightened(0.45), rc]]
		if I.has("pos"):
			chips.append([Game.t("%dº LUGAR") % int(I.pos), Color(1, 1, 1, 0.1), TEMA.TEXTO, TEMA.METAL_CLARO])
		chips.append(["CAIXA", Color(1, 1, 1, 0.1), TEMA.TEXTO, TEMA.METAL])
		if n > 1:
			chips.append([Game.t("x%d") % n, Color(YEL.r, YEL.g, YEL.b, 0.2), YEL.lightened(0.2), YEL])
		var made := []
		var total := 0.0
		for ch in chips:
			var p := _pill(_info, String(ch[0]), ch[1], ch[2], ch[3])
			made.append(p)
			total += p.size.x + 10
		var x := (_vs.x - (total - 10)) * 0.5
		for p in made:
			p.position = Vector2(x, 54)
			x += p.size.x + 10
		var ds := _lbl(_info, String(I.desc), Vector2(0, 94), 18, TEMA.TEXTO_2.lightened(0.15), false, _vs.x)
		ds.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		ds.add_theme_constant_override("outline_size", 4)
		# botões: ABRIR (abre agora) e OK (fica no inventário)
		_btns = Control.new()
		_btns.position = Vector2(0, _vs.y - 104)
		_btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_btns)
		if CX.qtd(k) > 0:
			var ab := _btn(_btns, Vector2(_vs.x * 0.5 - 290, 0), Vector2(270, 72), "ABRIR", true, _abrir)
			var pu := ab.create_tween().set_loops()
			pu.tween_property(ab, "scale", Vector2.ONE * 1.05, 0.55).set_trans(Tween.TRANS_SINE).set_delay(0.9)
			pu.tween_property(ab, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)
			_btn(_btns, Vector2(_vs.x * 0.5 + 20, 0), Vector2(270, 72), "OK", false, func(): _fim("ok"), "confirmar")
		else:
			_btn(_btns, Vector2(_vs.x * 0.5 - 150, 0), Vector2(300, 72), "OK", true, func(): _fim("ok"), "confirmar")
		_btns.modulate.a = 0.0
		_btns.visible = false
	# entrada: escurece, os raios abrem, o título desce e os botões aparecem (a caixa cai no _process)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dim, "color:a", 0.9, 0.2)
	_rays.scale = Vector2.ONE * 0.2
	_rays.modulate.a = 0.0
	_glow.scale = Vector2.ONE * 0.3
	tw.tween_property(_rays, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_rays, "modulate:a", 1.0, 0.4)
	tw.tween_property(_glow, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_info.modulate.a = 0.0
	tw.tween_property(_info, "modulate:a", 1.0, 0.25).set_delay(0.2 if direto else 0.45)
	if direto:
		return
	_tt.scale = Vector2.ONE * 1.8
	_tt.modulate.a = 0.0
	tw.tween_property(_tt, "scale", Vector2.ONE, 0.35).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_tt, "modulate:a", 1.0, 0.2).set_delay(0.3)
	tw.tween_callback(func():
		_btns.visible = true
		create_tween().tween_property(_btns, "modulate:a", 1.0, 0.25)).set_delay(0.7)

## a janela 3D com a caixa, as luzes e a câmera
func _monta_3d() -> void:
	_esc = clampf(float(DisplayServer.window_get_size().y) / maxf(_vs.y, 1.0), 1.0, 2.0)
	_sv = SubViewport.new()
	_sv.size = Vector2i(roundi(VP.x * _esc), roundi(VP.y * _esc))
	_sv.transparent_bg = true
	_sv.own_world_3d = true
	_sv.msaa_3d = Viewport.MSAA_4X
	_sv.gui_disable_input = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sv)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	# céu só para a luz ambiente e o reflexo do metal (não aparece)
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.4, 0.55)
	sm.sky_horizon_color = Color(0.78, 0.74, 0.68)
	sm.ground_horizon_color = Color(0.42, 0.39, 0.35)
	sm.ground_bottom_color = Color(0.1, 0.09, 0.08)
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 6.0
	e.tonemap_exposure = 1.1
	we.environment = e
	_sv.add_child(we)
	_luz_dir(62.0, 48.0, Color(1.0, 0.96, 0.9), 2.2)     # principal: frente, de cima
	_luz_dir(-25.0, 14.0, Color(0.75, 0.8, 1.0), 0.5)    # de lado, azulada
	_luz_dir(200.0, 38.0, Color(1, 1, 1), 0.9)           # de trás: contorno da tampa
	_cam = Camera3D.new()
	_sv.add_child(_cam)
	_cam_pos(CAM_FOV)
	_pe = Node3D.new()
	_pe.position = Vector3(0, BASE + (0.0 if direto else ALTURA), 0)
	if direto:
		_pe.scale = Vector3.ONE * 0.3
	_sv.add_child(_pe)
	_cx = load(C3D).nova(k, _cor)
	_cx.position = Vector3(0, -BASE, 0)
	_pe.add_child(_cx)
	_tr = TextureRect.new()
	_tr.texture = _sv.get_texture()
	_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tr.stretch_mode = TextureRect.STRETCH_SCALE
	_tr.size = VP
	_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := CanvasItemMaterial.new()
	pm.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_tr.material = pm
	root.add_child(_tr)
	# o meio da caixa parada fica em _c
	_tr0 = _c - _cam.unproject_position(Vector3.ZERO) / _esc
	_tr.position = _tr0

func _luz_dir(az: float, el: float, cor: Color, e: float) -> void:
	var l := DirectionalLight3D.new()
	var d := Vector3(cos(deg_to_rad(el)) * cos(deg_to_rad(az)), sin(deg_to_rad(el)), cos(deg_to_rad(el)) * sin(deg_to_rad(az)))
	l.transform = Transform3D(Basis(), d * 5.0).looking_at(Vector3.ZERO, Vector3.UP)
	l.light_color = cor
	l.light_energy = e
	_sv.add_child(l)

func _cam_pos(fov: float) -> void:
	var d := Vector3(cos(deg_to_rad(CAM_EL)) * cos(deg_to_rad(CAM_AZ)), sin(deg_to_rad(CAM_EL)), cos(deg_to_rad(CAM_EL)) * sin(deg_to_rad(CAM_AZ)))
	_cam.fov = fov
	_cam.transform = Transform3D(Basis(), ALVO + d * CAM_D).looking_at(ALVO, Vector3.UP)

# ---------------- desenhos por cima ----------------
func _desenha_sombra() -> void:
	if _cx == null:
		return
	var h := clampf(_pe.position.y - BASE, 0.0, 3.0)
	var f := 1.0 / (1.0 + h * 1.4)
	var p := _tela(Vector3(0, BASE, 0), false)
	_sombra.draw_set_transform(p, 0.0, Vector2(1.0, 0.26))
	for i in 5:
		_sombra.draw_circle(Vector2.ZERO, (190.0 - i * 21.0) * (0.55 + 0.45 * f), Color(0, 0, 0, 0.13 * f))

## luz escapando pela fresta da tampa: no meio do vão, forte na frente e sumindo para o lado da dobradiça
func _desenha_fresta() -> void:
	if _vaza <= 0.01 or _cx == null:
		return
	var lc := _cor.lightened(0.6)
	var sa := sin(deg_to_rad(clampf(_cx.tampa, 0.0, 20.0)))
	var L := [Vector3(FRENTE, 0, -LADO), Vector3(FRENTE, 0, 0.0), Vector3(FRENTE, 0, LADO), Vector3(0.0, 0, LADO),
		Vector3(DOB, 0, LADO)]
	var A := [0.8, 1.0, 0.8, 0.45, 0.0]
	var pts := PackedVector2Array()
	for p3: Vector3 in L:
		p3.y = BOCA + (p3.x - DOB) * sa * 0.5
		pts.append(_tela(p3))
	for w in [[30.0, 0.2], [12.0, 0.45], [4.0, 0.9]]:
		var cs := PackedColorArray()
		for a in A:
			cs.append(Color(lc.r, lc.g, lc.b, float(a) * float(w[1]) * _vaza))
		_fresta.draw_polyline_colors(pts, cs, float(w[0]) * (0.6 + 0.4 * _vaza), true)

## coluna de luz subindo da boca da caixa aberta (suave dos lados, sumindo para cima) e fachos em leque
func _desenha_coluna() -> void:
	if _luz <= 0.01 or _cx == null:
		return
	var x0 := 1e9
	var x1 := -1e9
	var ym := 0.0
	for p3 in [Vector3(0.27, BOCA, 0.44), Vector3(0.27, BOCA, -0.44), Vector3(-0.27, BOCA, -0.44), Vector3(-0.27, BOCA, 0.44)]:
		var p := _tela(p3)
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
		ym += p.y * 0.25
	var mx := (x0 + x1) * 0.5
	var hw := (x1 - x0) * 0.5
	var alto := 640.0
	var forca := minf(_luz, 1.4)
	var uv := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	# [largura, força, quanto clareia a cor]
	for camada in [[1.25, 0.26, 0.2], [0.62, 0.36, 0.55]]:
		var lc: Color = _cor.lightened(float(camada[2]))
		var N := 8
		for j in N:
			var h0 := float(j) / N
			var h1 := float(j + 1) / N
			var w0 := hw * float(camada[0]) * (1.0 + 0.35 * h0)
			var w1 := hw * float(camada[0]) * (1.0 + 0.35 * h1)
			var a0 := float(camada[1]) * forca * pow(1.0 - h0, 1.6)
			var a1 := float(camada[1]) * forca * pow(1.0 - h1, 1.6)
			var y0 := ym - alto * h0
			var y1 := ym - alto * h1
			var ca := Color(lc.r, lc.g, lc.b, a0)
			var cb := Color(lc.r, lc.g, lc.b, a1)
			_coluna.draw_polygon(PackedVector2Array([Vector2(mx - w0, y0), Vector2(mx + w0, y0), Vector2(mx + w1, y1),
				Vector2(mx - w1, y1)]), PackedColorArray([ca, ca, cb, cb]), uv, _tex_faixa)
	var tt := Time.get_ticks_msec() / 1000.0
	var o := Vector2(mx, ym)
	var lr := _cor.lightened(0.45)
	for i in 9:
		var ang := deg_to_rad(-90.0 + (i - 4) * 13.0 + sin(tt * 0.8 + i) * 2.0)
		var w2 := 0.05 if i % 2 == 0 else 0.03
		var c2 := Color(lr.r, lr.g, lr.b, (0.13 if i % 2 == 0 else 0.08) * forca)
		var c0 := Color(lr.r, lr.g, lr.b, 0.0)
		_coluna.draw_polygon(PackedVector2Array([o + Vector2(-hw * 0.25, 0), o + Vector2(hw * 0.25, 0),
			o + Vector2(cos(ang + w2), sin(ang + w2)) * 760.0, o + Vector2(cos(ang - w2), sin(ang - w2)) * 760.0]),
			PackedColorArray([c2, c2, c0, c0]), uv, _tex_faixa)

# ---------------- animação ----------------
func _process(dt: float) -> void:
	if _cx == null:
		return
	# um quadro demorado (o primeiro desenho da caixa) só pausa a animação, sem pular pedaços
	_t += minf(dt, 0.1)
	match _fase:
		"cai":
			_anim_cai()
		"surge":
			_anim_surge()
		"parada":
			_anim_parada()
		"abre":
			_anim_abre()
		"aberta":
			_anim_aberta()
	if _treme > 0.05:
		_tr.position = _tr0 + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _treme
		_treme = move_toward(_treme, 0.0, dt * 30.0)
	else:
		_tr.position = _tr0
	_sombra.queue_redraw()
	_fresta.queue_redraw()
	_coluna.queue_redraw()

## chegando: cai girando, bate no chão (amassa e volta) e a tampa quica com o tranco
func _anim_cai() -> void:
	var t := _t
	if t < QUEDA:
		var u := t / QUEDA
		_pe.position.y = BASE + ALTURA * (1.0 - u * u)
		_pe.rotation = Vector3(deg_to_rad(-8.0 * (1.0 - u)), deg_to_rad(-55.0 * (1.0 - u) * (1.0 - u)), deg_to_rad(9.0 * (1.0 - u)))
		return
	if _uma("chao"):
		_som("cai")
		_treme = 8.0
		_poeira()
		_pe.position.y = BASE
		_pe.rotation = Vector3.ZERO
	var s := t - QUEDA
	var sq := 1.0 - 0.15 * exp(-s / 0.09) * cos(s * 30.0)
	_pe.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
	var a := 0.0
	if s < 0.15:
		a = 9.0 * sin(PI * s / 0.15)
	elif s < 0.24:
		a = 2.5 * sin(PI * (s - 0.15) / 0.09)
	_cx.tampa = a
	_cx.brilho = a / 9.0 * 0.45
	_vaza = a / 9.0 * 0.55
	if s > 0.7:
		_pe.scale = Vector3.ONE
		_cx.tampa = 0.0
		_fase = "parada"
		_t = 0.0

## inventário: aparece crescendo e já abre
func _anim_surge() -> void:
	var u := clampf(_t / 0.32, 0.0, 1.0)
	var c1 := 1.70158
	var e := 1.0 + (c1 + 1.0) * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)
	_pe.scale = Vector3.ONE * lerpf(0.3, 1.0, e)
	if _t >= 0.45:
		_pe.scale = Vector3.ONE
		_abrir()

## parada: balança de leve e, de vez em quando, a tampa dá um pulinho com a luz escapando
func _anim_parada() -> void:
	_pe.rotation.y = deg_to_rad(5.0 * sin(_t * 0.9))
	var c := fmod(_t, 3.4)
	var a := 0.0
	if c > 2.7 and c < 2.88:
		a = 2.6 * sin(PI * (c - 2.7) / 0.18)
	_cx.tampa = a
	_vaza = a / 2.6 * 0.4
	_cx.brilho = a / 2.6 * 0.3

## abrindo: treme, a tampa bate por dentro, as travas estalam, a tampa sobe e a luz sai
func _anim_abre() -> void:
	var t := _t
	if t < T_TRAVA:
		var s := smoothstep(0.0, T_TRAVA, t)
		var tt := Time.get_ticks_msec() / 1000.0
		var a := 0.0
		var hop := 0.0
		var vz := 0.0
		for i in BATIDAS.size():
			var b: Array = BATIDAS[i]
			var t0 := float(b[0])
			if t >= t0 and _uma("bate%d" % i):
				_som("bate", float(b[2]), float(b[3]))
				_treme = 3.0 + i * 1.5
			if t >= t0 and t < t0 + 0.16:
				var u := sin(PI * (t - t0) / 0.16)
				a = maxf(a, float(b[1]) * u)
				hop = maxf(hop, 0.018 * (i + 1) * u)
				vz = maxf(vz, (0.45 + 0.25 * i) * u)
		_pe.position = Vector3(sin(tt * 61.0) * 0.007 * s, BASE + hop, cos(tt * 47.0) * 0.007 * s)
		_pe.rotation = Vector3(deg_to_rad(sin(tt * 53.0) * 1.4 * s), deg_to_rad(sin(tt * 2.7) * 3.0 * s),
			deg_to_rad(cos(tt * 41.0) * 1.6 * s))
		_cx.tampa = a
		_vaza = vz
		_cx.brilho = vz * 0.8
		_cam_pos(lerpf(CAM_FOV, CAM_FOV - 2.5, s))
		return
	if _uma("trava"):
		_som("trava")
		_pe.position = Vector3(0, BASE, 0)
		_pe.rotation = Vector3.ZERO
		_treme = 2.0
	if t >= T_SOM_ABRE and _uma("som_abre"):
		_som("abre")
	if t < T_SOBE:
		var u := clampf((t - T_TRAVA) / 0.07, 0.0, 1.0)
		_cx.tampa = 6.0 * u
		_vaza = 0.75 * u
		_cx.brilho = 0.6 * u
		return
	# a tampa sobe na dobradiça (rápida no começo, freando), passa um pouco e assenta lá atrás
	if t < T_TOPO:
		var u := (t - T_SOBE) / (T_TOPO - T_SOBE)
		_cx.tampa = 6.0 + (ABERTA + PICO - 6.0) * (1.0 - pow(1.0 - u, 3.0))
	else:
		var s2 := t - T_TOPO
		_cx.tampa = ABERTA + PICO * exp(-s2 / 0.12) * cos(s2 * 22.0)
	var us := clampf((t - T_SOBE) / 0.25, 0.0, 1.0)
	_vaza = 0.75 * (1.0 - us)
	# o corpo dá um tranco quando a tampa sai
	var sb := t - T_SOBE
	var sq := 1.0 - 0.05 * exp(-sb / 0.08) * cos(sb * 26.0)
	_pe.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
	_cam_pos(lerpf(CAM_FOV - 2.5, CAM_FOV + 1.0, smoothstep(T_SOBE, T_SOBE + 0.6, t)))
	if t >= T_LUZ:
		if _uma("luz"):
			_som("brilho")
			_estouro()
		var sl := t - T_LUZ
		_cx.brilho = 1.0 + 0.6 * exp(-sl / 0.25)
		_luz = smoothstep(0.0, 0.4, sl) * (1.0 + 0.35 * exp(-sl / 0.4))
	else:
		_cx.brilho = 0.6 + 0.4 * us
	if t >= T_PREMIO:
		_pe.scale = Vector3.ONE
		_fase = "aberta"
		_t = 0.0
		if _info and _info.modulate.a > 0.0:
			create_tween().tween_property(_info, "modulate:a", 0.0, 0.15)
		_mostra(0)

## aberta (atrás do VOCÊ GANHOU): a luz pulsa e a caixa balança de leve
func _anim_aberta() -> void:
	_cx.tampa = ABERTA + sin(_t * 1.3) * 0.8
	_cx.brilho = 1.0 + 0.12 * sin(_t * 2.4)
	_luz = 0.9 + 0.1 * sin(_t * 2.4)
	_pe.rotation.y = deg_to_rad(4.0 * sin(_t * 0.7))
	_cam_pos(CAM_FOV + 1.0)

# ---------------- efeitos ----------------
func _poeira() -> void:
	var p := CPUParticles2D.new()
	p.position = _tela(Vector3(0, BASE, 0), false)
	p.amount = 26
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(130, 8)
	p.direction = Vector2(1, -0.15)
	p.spread = 180.0
	p.gravity = Vector2(0, 60)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 180.0
	p.damping_min = 120.0
	p.damping_max = 200.0
	p.texture = _brilho_tex(Color(1, 1, 1, 1))
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.6
	var cr := Gradient.new()
	cr.set_color(0, Color(0.5, 0.46, 0.4, 0.3))
	cr.set_color(1, Color(0.5, 0.46, 0.4, 0.0))
	p.color_ramp = cr
	root.add_child(p)
	root.move_child(p, _tr.get_index())
	p.emitting = true
	p.finished.connect(p.queue_free)

## a luz sai: faíscas, onda, clarão e brilhos subindo da caixa
func _estouro() -> void:
	var boca := _tela(Vector3(0, BOCA, 0))
	_treme = 6.0
	var fa := CPUParticles2D.new()
	fa.position = boca
	fa.amount = 80
	fa.lifetime = 1.5
	fa.one_shot = true
	fa.explosiveness = 0.92
	fa.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fa.emission_rect_extents = Vector2(90, 10)
	fa.direction = Vector2(0, -1)
	fa.spread = 38.0
	fa.gravity = Vector2(0, 900)
	fa.initial_velocity_min = 480.0
	fa.initial_velocity_max = 1000.0
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 0.92, 1))
	cr.set_color(1, Color(_cor.r, _cor.g, _cor.b, 0.0))
	fa.color_ramp = cr
	fa.texture = _faisca_tex()
	fa.scale_amount_min = 0.14
	fa.scale_amount_max = 0.32
	fa.material = _add_mat()
	root.add_child(fa)
	fa.emitting = true
	fa.finished.connect(fa.queue_free)
	# brilhos subindo devagar enquanto a caixa fica aberta
	_brasas = CPUParticles2D.new()
	_brasas.position = boca
	_brasas.amount = 28
	_brasas.lifetime = 2.2
	_brasas.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_brasas.emission_rect_extents = Vector2(110, 12)
	_brasas.direction = Vector2(0, -1)
	_brasas.spread = 12.0
	_brasas.gravity = Vector2(0, -40)
	_brasas.initial_velocity_min = 40.0
	_brasas.initial_velocity_max = 110.0
	var cr2 := Gradient.new()
	cr2.set_color(0, Color(1, 1, 0.9, 0.0))
	cr2.set_color(1, Color(_cor.r, _cor.g, _cor.b, 0.0))
	cr2.add_point(0.2, Color(1, 1, 0.9, 0.9))
	_brasas.color_ramp = cr2
	_brasas.texture = _faisca_tex()
	_brasas.scale_amount_min = 0.12
	_brasas.scale_amount_max = 0.26
	_brasas.material = _add_mat()
	root.add_child(_brasas)
	_brasas.emitting = true
	# onda de luz
	var onda := Node2D.new()
	onda.position = boca
	onda.material = _add_mat()
	root.add_child(onda)
	var lc := _cor.lightened(0.5)
	onda.set_meta("r", 0.0)
	onda.draw.connect(func():
		var r := float(onda.get_meta("r"))
		onda.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
		onda.draw_arc(Vector2.ZERO, 40.0 + r * 520.0, 0.0, TAU, 64, Color(lc.r, lc.g, lc.b, 0.7 * (1.0 - r)), 14.0 * (1.0 - r) + 2.0, true))
	var to := onda.create_tween()
	to.tween_method(func(v: float):
		onda.set_meta("r", v)
		onda.queue_redraw(), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	to.tween_callback(onda.queue_free)
	# brilho redondo saindo da boca
	var bl := Sprite2D.new()
	bl.texture = _brilho_tex(Color(1, 0.97, 0.85, 0.55))
	bl.material = _add_mat()
	bl.position = boca
	bl.scale = Vector2.ONE * 0.3
	root.add_child(bl)
	var tb := bl.create_tween().set_parallel(true)
	tb.tween_property(bl, "scale", Vector2(2.6, 1.6), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tb.tween_property(bl, "modulate:a", 0.0, 0.7).set_delay(0.15)
	tb.chain().tween_callback(bl.queue_free)
	# clarão
	var fl := ColorRect.new()
	fl.color = Color(1, 0.98, 0.9, 0.0)
	fl.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fl)
	var tc := fl.create_tween()
	tc.tween_property(fl, "color:a", 0.28, 0.05)
	tc.tween_property(fl, "color:a", 0.0, 0.5)
	tc.tween_callback(fl.queue_free)
	# os raios de trás ficam mais fortes
	_rays.modulate = Color(1.6, 1.6, 1.6, 1.0)
	_glow.create_tween().tween_property(_glow, "scale", Vector2.ONE * 1.25, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------------- abrir ----------------
func _abrir() -> void:
	if _busy or _fechando:
		return
	_busy = true
	_itens = CX.abrir(k)
	if _itens.is_empty():
		_busy = false
		_fim("ok")
		return
	var tf := create_tween().set_parallel(true)
	for c in [_btns, _tt] + ([] if direto else [_info]):
		if c != null:
			tf.tween_property(c, "modulate:a", 0.0, 0.15)
	if _btns:
		_btns.visible = false
	_pe.position = Vector3(0, BASE, 0)
	_pe.rotation = Vector3.ZERO
	_pe.scale = Vector3.ONE
	_cx.tampa = 0.0
	_cx.brilho = 0.0
	_vaza = 0.0
	_feito.clear()
	_fase = "abre"
	_t = 0.0

func _mostra(i: int) -> void:
	if not is_inside_tree():
		return
	if i >= _itens.size():
		_depois()
		return
	load("res://scripts/premio.gd").mostrar(self, _itens[i], func(_a): _mostra(i + 1))

## abriu: se vieram mais caixas iguais juntas, mostra de novo (ABRIR ou OK) com as que sobraram
func _depois() -> void:
	var resto := mini(n - 1, CX.qtd(k))
	if not direto and resto > 0 and is_instance_valid(get_parent()):
		_fechando = true
		ganhou(get_parent(), k, resto, on_fim)
		queue_free()
		return
	_fim("abriu")

func _fim(acao: String) -> void:
	if _fechando:
		return
	_fechando = true
	if root == null:
		if on_fim.is_valid():
			on_fim.call(acao)
		queue_free()
		return
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _brasas:
		_brasas.emitting = false
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func():
		if on_fim.is_valid():
			on_fim.call(acao)
		queue_free())
