## Fica por cima de todas as telas: o MARCADOR DE FPS (pílula escura no alto, à direita do meio,
## número grande e bolinha verde/amarela/vermelha) e as ferramentas de teste no computador.
extends CanvasLayer

var pill: Panel
var dot: Panel
var num: Label
var _acc := 0.0
var _frames := 0
## tocar no marcador de FPS mostra (ou esconde) os detalhes do desempenho embaixo dele: tempo do processador
## (scripts e animação), da física, da placa de vídeo, quantos desenhos e triângulos por quadro
var info: Label
var _cpu := 0.0
var _phy := 0.0
var _gpu := 0.0
var _rcpu := 0.0
var _worst := 0.0
var _tap_ms := -1000
var _ema := 16.7          # tempo médio do quadro (ms), para achar os engasgos
var _hitch := 0           # quadros bem mais lentos que a média (desde a última atualização do painel)
var _reask := 0           # voltou de segundo plano: pede de novo a taxa da tela daqui a uns quadros
const PERF = preload("res://scripts/perf.gd")
const DIST = preload("res://scripts/distancias.gd")
const GRAF = preload("res://scripts/graficos.gd")
const MEM = preload("res://scripts/memoria.gd")

func _ready() -> void:
	layer = 100
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	pill = Panel.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.62)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	pill.add_theme_stylebox_override("panel", sb)
	pill.anchor_left = 0.5
	pill.anchor_right = 0.5
	pill.offset_left = 150      # um pouco à direita do meio (no lobby não cobre a cabeça do personagem)
	pill.offset_right = 274
	pill.offset_top = 6 + _safe_top()
	pill.offset_bottom = pill.offset_top + 34
	root.add_child(pill)
	dot = Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color("3ddc84")
	ds.set_corner_radius_all(6)
	dot.add_theme_stylebox_override("panel", ds)
	dot.position = Vector2(14, 11)
	dot.size = Vector2(12, 12)
	pill.add_child(dot)
	num = Label.new()
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num.position = Vector2(32, 1)
	num.size = Vector2(84, 32)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fv := FontVariation.new()
	fv.base_font = Game.font_body
	fv.variation_opentype = {"wght": 800}
	num.add_theme_font_override("font", fv)
	num.add_theme_font_size_override("font_size", 21)
	num.add_theme_color_override("font_color", Color.WHITE)
	num.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	num.add_theme_constant_override("outline_size", 4)
	num.text = "-- FPS"
	pill.add_child(num)
	info = Label.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.anchor_left = 0.5
	info.anchor_right = 0.5
	info.offset_left = -60
	info.offset_right = 420
	info.offset_top = pill.offset_bottom + 4
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", Color.WHITE)
	info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	info.add_theme_constant_override("outline_size", 4)
	info.visible = false
	root.add_child(info)
	_cena = self      # força olhar a cena no primeiro quadro

# ---------------- lugar do marcador nas telas fora da partida ----------------
## Na partida o marcador fica sempre no mesmo lugar (à direita da bússola). Nas telas do saguão (loja,
## missões, perfil, personagens...) ele procura um vão livre na faixa de cima, o mais perto possível do
## lugar de sempre, para não cobrir dinheiro, títulos e botões. Só recalcula quando uma tela abre ou fecha
## (nó de tela entra/sai da árvore) ou o tamanho da tela muda: nada roda a cada quadro.
const PW := 124.0
const PH := 34.0
var _cena: Node = null
var _na_partida := false
var _cobre := false        # partida: tela cheia aberta (loja, tela final, espectador): o marcador procura um vão
var _ligado := false
var _sujo_ms := 0
var _passes := 0
var _vp_ult := Vector2.ZERO
var n_arruma := 0          # quantas vezes recalculou (testes)
var ult_us := 0            # quanto tempo levou a última conta (testes)

func _liga(on: bool) -> void:
	if on == _ligado:
		return
	_ligado = on
	var t := get_tree()
	if on:
		t.node_added.connect(_mudou)
		t.node_removed.connect(_mudou)
	else:
		t.node_added.disconnect(_mudou)
		t.node_removed.disconnect(_mudou)

func _mudou(n: Node) -> void:
	if n is CanvasItem or n is CanvasLayer:
		_sujo_ms = Time.get_ticks_msec()
		_passes = 2

func _pos_padrao() -> void:
	pill.anchor_left = 0.5
	pill.anchor_right = 0.5
	pill.offset_left = 150
	pill.offset_right = 274
	pill.offset_top = 6 + _safe_top()
	pill.offset_bottom = pill.offset_top + PH
	info.anchor_left = 0.5
	info.anchor_right = 0.5
	info.offset_left = -60
	info.offset_right = 420
	info.offset_top = pill.offset_bottom + 4

func _olha_lugar() -> void:
	var cs := get_tree().current_scene
	if cs != _cena:
		_cena = cs
		# partida: o marcador fica no lugar dele (à direita da bússola). Na ilha de espera o relógio grande fica em
		# cima no meio: lá ele procura um vão como nas telas do saguão
		_na_partida = cs != null and String(cs.scene_file_path).ends_with("Match.tscn")
		_liga(not _na_partida)
		_pos_padrao()
		_cobre = false
		_sujo_ms = Time.get_ticks_msec()
		_passes = 0 if _na_partida else 2
	if _na_partida:
		# só olha se o HUD sumiu ou se abriu uma tela cheia por cima dele (loja, tela final, espectador):
		# aí procura um vão como nas telas do saguão (3 contas e para); fechou, volta para o lugar de sempre
		var h = cs.get("hud") if cs != null else null
		var cobre := false
		if h is CanvasLayer and is_instance_valid(h):         # (DZHud é uma CanvasLayer)
			var md = (h as CanvasLayer).get("modal")
			cobre = not (h as CanvasLayer).visible or (md is CanvasItem and is_instance_valid(md) and (md as CanvasItem).is_visible_in_tree())
		if cobre != _cobre:
			_cobre = cobre
			_sujo_ms = Time.get_ticks_msec()
			_passes = 3 if cobre else 0
			if not cobre:
				_pos_padrao()
		if not _cobre:
			return
	if not pill.visible:
		return
	var vs := get_viewport().get_visible_rect().size
	if vs != _vp_ult:
		_vp_ult = vs
		_sujo_ms = Time.get_ticks_msec()
		_passes = 2
	# 0,3 s depois da última mudança (a tela já montou) e de novo aos 0,9 s (telas que entram deslizando)
	if _passes > 0 and Time.get_ticks_msec() - _sujo_ms >= _espera_passe():
		_passes -= 1
		var t0 := Time.get_ticks_usec()
		_arruma(vs)
		ult_us = Time.get_ticks_usec() - t0
		n_arruma += 1

## quando fazer a próxima conta (ms depois da mudança): telas do saguão aos 0,3 e 0,9 s; tela cheia na partida
## aos 0,3, 0,9 e 2 s (a tela final entra devagar)
func _espera_passe() -> int:
	if _na_partida:
		return [2000, 900, 300][clampi(_passes - 1, 0, 2)]
	return 300 if _passes >= 2 else 900

func _arruma(vs: Vector2) -> void:
	var top := 6.0 + _safe_top()
	var x := _vao(vs, top)
	if x < 0.0:
		var top2 := vs.y - PH - 8.0         # sem vão em cima: tenta a faixa de baixo
		var x2 := _vao(vs, top2)
		if x2 >= 0.0:
			x = x2
			top = top2
	if x < 0.0:
		_pos_padrao()
		return
	pill.anchor_left = 0.0
	pill.anchor_right = 0.0
	pill.offset_left = x
	pill.offset_right = x + PW
	pill.offset_top = top
	pill.offset_bottom = top + PH
	info.anchor_left = 0.0
	info.anchor_right = 0.0
	var ix := clampf(x - 210.0, 8.0, maxf(8.0, vs.x - 488.0))
	info.offset_left = ix
	info.offset_right = ix + 480.0
	info.offset_top = top + PH + 4.0 if top < vs.y * 0.5 else top - 70.0

## melhor x livre para o marcador na faixa [top, top+PH] (ou -1): junta o que aparece na faixa
## (textos, botões, ícones, caixinhas) da tela de cima — o que está atrás de uma tela cheia não conta
func _vao(vs: Vector2, top: float) -> float:
	var faixa := Rect2(0.0, top - 3.0, vs.x, PH + 6.0)
	var itens: Array = []
	var capa := [-1, -1]             # [camada, ordem] da tela cheia mais de cima
	var ordem := [0]
	_junta(get_tree().root, 0, 1.0, faixa, vs, itens, capa, ordem)
	var ocup: Array = []
	for it in itens:
		var cam: int = it[0]
		var ord: int = it[1]
		if cam < capa[0] or (cam == capa[0] and ord < capa[1]):
			continue                     # atrás da tela cheia
		var r: Rect2 = it[2]
		ocup.append(Vector2(r.position.x - 10.0, r.end.x + 10.0))
	# saguão sem tela por cima: o personagem fica no meio da tela; o marcador não fica em cima da cabeça dele
	if capa[0] < 0 and _cena != null and String(_cena.scene_file_path).ends_with("Lobby.tscn"):
		ocup.append(Vector2(vs.x * 0.5 - 80.0, vs.x * 0.5 + 80.0))
	ocup.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var pref := vs.x * 0.5 + 150.0
	var melhor := -1.0
	var dist := INF
	var x0 := 12.0
	var lim := vs.x - 12.0
	for i in ocup.size() + 1:
		var x1: float = lim if i == ocup.size() else minf((ocup[i] as Vector2).x, lim)
		if x1 - x0 >= PW:
			var x: float
			if pref >= x0 and pref + PW <= x1:
				x = pref
			elif x1 - x0 < PW * 2.0 + 40.0:
				x = (x0 + x1 - PW) * 0.5             # vão pequeno: no meio dele
			elif pref < x0:
				x = x0 + 16.0                        # vão grande: na beira mais perto do lugar de sempre
			else:
				x = x1 - PW - 16.0
			var d := absf(x - pref)
			if d < dist:
				dist = d
				melhor = x
		if i < ocup.size():
			x0 = maxf(x0, (ocup[i] as Vector2).y)
	return melhor

## prof: quantos nós 3D já entrou (até 2)
func _junta(n: Node, cam: int, alfa: float, faixa: Rect2, vs: Vector2, itens: Array, capa: Array, ordem: Array, prof := 0) -> void:
	for ch in n.get_children():
		_junta_um(ch, cam, alfa, faixa, vs, itens, capa, ordem, prof)

func _junta_um(ch: Node, cam: int, alfa: float, faixa: Rect2, vs: Vector2, itens: Array, capa: Array, ordem: Array, prof := 0) -> void:
	if ch == self or ch is Viewport:
		return                           # janela ou SubViewport (o que tem dentro não fica na tela como está)
	if ch is Node3D:
		# cena 3D (saguão e partida são Node3D): as telas ficam penduradas nela (CanvasLayer/Control) ou num
		# filho 3D dela (a loja do Contra Squad fica dentro do nó do modo, a lojinha do mapa dentro do nó das
		# lojinhas): entra só 2 nós 3D, sem descer no mundo 3D (personagem, cenário, bots)
		if prof >= 2:
			return
		_junta(ch, cam, alfa, faixa, vs, itens, capa, ordem, prof + 1)
		return
	if ch is CanvasLayer:
		if (ch as CanvasLayer).visible:
			_junta(ch, (ch as CanvasLayer).layer, 1.0, faixa, vs, itens, capa, ordem, prof)
		return
	if not ch is CanvasItem:
		if ch.get_child_count() > 0:
			_junta(ch, cam, alfa, faixa, vs, itens, capa, ordem, prof)
		return
	var ci := ch as CanvasItem
	if not ci.visible:
		return
	var a := alfa * ci.modulate.a
	if a < 0.1:
		return
	ordem[0] += 1
	var c := ci as Control
	if c != null:
		var t := c.get_global_transform_with_canvas()
		var r := Rect2(t.origin, c.size * t.get_scale())
		var cheia := r.size.x >= vs.x * 0.95 and r.size.y >= vs.y * 0.95 and r.position.x <= vs.x * 0.03 and r.position.y <= vs.y * 0.03
		if cheia and a * c.self_modulate.a >= 0.85 and _opaco(c):
			if cam > capa[0] or (cam == capa[0] and ordem[0] > capa[1]):
				capa[0] = cam
				capa[1] = ordem[0]
		elif r.intersects(faixa) and a * c.self_modulate.a >= 0.1:
			var rr := _ocupa(c, r, vs)
			if rr.size.x > 0.0 and rr.intersects(faixa):
				itens.append([cam, ordem[0], rr])
	if ch.get_child_count() > 0:
		_junta(ch, cam, a, faixa, vs, itens, capa, ordem, prof)

## o pedaço do controle que "ocupa" a faixa (texto de verdade nos rótulos; caixas pequenas inteiras)
func _ocupa(c: Control, r: Rect2, vs: Vector2) -> Rect2:
	if c is Label:
		var l := c as Label
		if l.text.strip_edges() == "":
			return Rect2()
		var f := l.get_theme_font("font")
		if f == null:
			return r
		var fs := l.get_theme_font_size("font_size")
		var w := 0.0
		for linha in l.text.split("\n"):
			w = maxf(w, f.get_string_size(linha, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		w = minf(w * (r.size.x / maxf(1.0, l.size.x)), r.size.x)
		var x := r.position.x
		if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			x += (r.size.x - w) * 0.5
		elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x = r.end.x - w
		return Rect2(x, r.position.y, w, r.size.y)
	if c.has_meta("ocupa"):
		return r                         # desenho próprio (placa do relógio da ilha): marcado pela tela
	if r.size.x > vs.x * 0.5:
		return Rect2()                   # faixas e fundos largos: o marcador pode ficar por cima
	if c is BaseButton or c is LineEdit or c is Range or c is RichTextLabel:
		return r
	if c is TextureRect:
		return r if (c as TextureRect).texture != null else Rect2()
	if c is ColorRect:
		return r if (c as ColorRect).color.a > 0.2 else Rect2()
	if c is Panel or c is PanelContainer:
		var sb := c.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			return r if (sb as StyleBoxFlat).bg_color.a > 0.2 or (sb as StyleBoxFlat).border_width_top > 0 else Rect2()
		return r if sb != null and not sb is StyleBoxEmpty else Rect2()
	return Rect2()

func _opaco(c: Control) -> bool:
	if c is ColorRect:
		return (c as ColorRect).color.a >= 0.85
	if c is TextureRect:
		return (c as TextureRect).texture != null
	if c is Panel or c is PanelContainer:
		var sb := c.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			return (sb as StyleBoxFlat).bg_color.a >= 0.85
		return sb is StyleBoxTexture
	return false

## distância do topo que o recorte da câmera/arredondado da tela ocupa
func _safe_top() -> float:
	var safe := DisplayServer.get_display_safe_area()
	var scr := DisplayServer.screen_get_size()
	if safe.size.y <= 0 or scr.y <= 0:
		return 0.0
	var vp := get_viewport().get_visible_rect().size
	return float(safe.position.y) * vp.y / float(scr.y)

func _input(e: InputEvent) -> void:
	if not pill.visible:
		return
	var at := Vector2(-1, -1)
	if e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed:
		at = (e as InputEventScreenTouch).position
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		at = (e as InputEventMouseButton).position
	# o mesmo toque pode chegar também como clique (toque imitando mouse): conta uma vez só
	if at.x >= 0.0 and pill.get_global_rect().grow(10.0).has_point(at) and Time.get_ticks_msec() - _tap_ms > 250:
		_tap_ms = Time.get_ticks_msec()
		info.visible = not info.visible
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), info.visible)
		PERF.on = info.visible
		PERF.acc.clear()

## voltou do segundo plano: a tela do jogo é recriada e o pedido da taxa da tela se perde
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_reask = 30

func _process(dt: float) -> void:
	pill.visible = bool(Game.settings.get("show_fps", true))
	info.visible = info.visible and pill.visible
	_olha_lugar()
	_acc += dt
	_frames += 1
	Game.pace_tick()
	if _reask > 0:
		_reask -= 1
		if _reask == 0:
			Game.apply_fps()
	var fms := dt * 1000.0
	if fms > maxf(_ema * 1.8, _ema + 8.0):
		_hitch += 1
	_ema = lerpf(_ema, minf(fms, 100.0), 0.05)
	if info.visible:
		var vr := get_viewport().get_viewport_rid()
		_cpu += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		_phy += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vr)
		_rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vr)
		_worst = maxf(_worst, dt * 1000.0)
	if _acc >= 0.5 and info.visible:
		var n := float(maxi(1, _frames))
		info.text = "quadro %.0f ms (pior %.0f) | engasgos %d | processo %.1f | física %.1f x%d | desenho %.1f | vídeo %.1f\n%d desenhos | %d mil triângulos | %d objetos | qualidade %s%s | tela %d Hz" % [
			_acc * 1000.0 / n, _worst, _hitch, _cpu / n, _phy / n, Engine.physics_ticks_per_second / maxi(1, roundi(n / _acc)) if _acc > 0.0 else 0,
			_rcpu / n, _gpu / n,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), (GRAF.nome(int(get_tree().current_scene.get("quality"))) if get_tree().current_scene and get_tree().current_scene.get("quality") != null else GRAF.nome()),
			(" auto %d" % DIST.nivel) if DIST.nivel > 0 else "", Game.screen_hz]
		# limite de quadros (na Automática: 30 quando a partida decidiu que o aparelho não segura 60)
		info.text += " | limite %d%s" % [Game.fps_cap(), " auto" if Game.fps_escolha() <= 0 else ""]
		# quanto do quadro é trabalho de verdade (sem a espera do limitador): 90% dos quadros ficam abaixo disso
		var vs = get_tree().current_scene.get("visao") if get_tree().current_scene else null
		if vs is Node and float(vs.get("ocup_ult")) > 0.0:
			info.text += " | ocupado %.0f ms" % float(vs.get("ocup_ult"))
		# memória de vídeo e setores do mapa com os detalhes dos prédios na memória (scripts/setores.gd)
		info.text += " | memória de vídeo %d MB" % int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		# memória do processo e nós soltos fora da árvore (vazamento); última troca de tela medida (memoria.gd)
		var rss := MEM.rss_mb()
		if rss > 0.0:
			info.text += " | memória %d MB" % int(rss)
		info.text += " | nós soltos %d" % int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		if not MEM.fotos.is_empty():
			var ft: Dictionary = MEM.fotos[-1]
			info.text += " | ao entrar em %s: %d MB" % [String(ft.c), int(ft.rss if float(ft.rss) > 0.0 else ft.est)]
		var cs = get_tree().current_scene
		var wd = cs.get("world") if cs else null
		var se: Node = (wd as Node).get_node_or_null("Setores") if wd is Node else null
		if se and se.has_method("vivos"):
			var dv: Array = (se.vivos() as Dictionary).get("det", [0, 0])
			info.text += " | setores %d/%d" % [dv[0], dv[1]]
		# sistemas que mais pesam (ms por quadro); "resto" é o motor: animação dos bonecos, interface, etc.
		var ks: Array = PERF.acc.keys()
		ks.sort_custom(func(a, b): return PERF.acc[a] > PERF.acc[b])
		var line := ""
		var sum := 0.0
		for k in ks:
			var ms := float(PERF.acc[k]) / 1000.0 / n
			if not String(k).ends_with("(f)"):
				sum += ms
		for k in ks.slice(0, 7):
			line += "%s %.1f | " % [k, float(PERF.acc[k]) / 1000.0 / n]
		info.text += "\n" + line + "resto %.1f" % maxf(0.0, _cpu / n - sum)
		PERF.acc.clear()
		_cpu = 0.0; _phy = 0.0; _gpu = 0.0; _rcpu = 0.0; _worst = 0.0; _hitch = 0
	if _acc >= 0.5:
		var fps := roundi(_frames / _acc)
		_acc = 0.0
		_frames = 0
		_hitch = 0
		num.text = "%d FPS" % fps
		var c := Color("3ddc84") if fps >= 50 else (Color("ffc933") if fps >= 30 else Color("ff4d4d"))
		(dot.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = c
	_test_tools()

# teste automático no computador: godot -- --shot=arquivo.png [--at=150] [--click=x,y]
func _test_tools() -> void:
	var f := Engine.get_process_frames()
	for a in Game.args():
		if a.begins_with("--shot="):
			var at := 150
			for b in Game.args():
				if b.begins_with("--at="):
					at = int(b.substr(5))
				if b.begins_with("--click=") and f == at - 40:
					var xy := b.substr(8).split(",")
					for pressed in [true, false]:
						var ev := InputEventMouseButton.new()
						ev.button_index = MOUSE_BUTTON_LEFT
						ev.pressed = pressed
						ev.position = Vector2(float(xy[0]), float(xy[1]))
						Input.parse_input_event(ev)
			if f == at:
				get_viewport().get_texture().get_image().save_png(a.substr(7))
				print("FPS ", Engine.get_frames_per_second())
				get_tree().quit()
