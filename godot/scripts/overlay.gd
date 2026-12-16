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
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), ["Baixa", "Média", "Alta", "?"][clampi(int(get_tree().current_scene.get("quality")) if get_tree().current_scene and get_tree().current_scene.get("quality") != null else 3, 0, 3)],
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
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			var at := 150
			for b in OS.get_cmdline_user_args():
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
