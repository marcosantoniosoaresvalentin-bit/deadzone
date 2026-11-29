## Controles de toque (analógico à esquerda, arrastar à direita para mirar, botões). O FPS fica no Overlay.
## O analógico só faz andar. Em cima dele fica o botão de correr (parte do analógico): arrastando o dedo
## até ele, a corrida trava e o personagem corre para onde a câmera olha, mesmo soltando o dedo; tocar no
## analógico de novo (ou agachar/deitar) destrava.
class_name DZHud
extends CanvasLayer

var player: DZPlayer
var main: Node
var q_btn: Button
var stick_base: Control
var stick_knob: Control
var lock_btn: Control         # botão de correr do analógico
var _lock_show := 0.0
var _push_up := 0.0
var _stick_id := -1
var _stick_c := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
const R := 70.0
const LOCK_UP := 150.0        # do centro do analógico até o botão de correr
const LOCK_R := 38.0

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	q_btn = _btn(root, "Qualidade", Vector2(14, 14), Vector2(170, 44))
	q_btn.pressed.connect(func(): main.cycle_quality())
	var ex := _btn(root, "SAIR", Vector2.ZERO, Vector2(110, 44))
	_corner(ex, 1, 0, Vector2(-130, 14))
	ex.pressed.connect(func(): Game.go_lobby())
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
	var jb := _btn(root, "PULAR", Vector2.ZERO, Vector2(120, 120))
	_corner(jb, 1, 1, Vector2(-150, -170))
	jb.button_down.connect(func(): player.jump())
	var cb := _btn(root, "AGACHAR", Vector2.ZERO, Vector2(120, 80))
	_corner(cb, 1, 1, Vector2(-290, -110))
	cb.button_down.connect(func(): player.toggle_crouch())
	var pb := _btn(root, "DEITAR", Vector2.ZERO, Vector2(120, 80))
	_corner(pb, 1, 1, Vector2(-290, -205))
	pb.button_down.connect(func(): player.toggle_prone())

## prende o botão num canto da tela (ax/ay: 0 = esquerda/topo, 1 = direita/baixo), a "pos" conta a partir do canto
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

func _btn(parent: Control, t: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = t
	b.position = pos
	b.size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.12, 0.55)
	sb.border_color = Color(1, 1, 1, 0.45)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(60)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	var sp := sb.duplicate()
	sp.bg_color = Color(1, 0.79, 0.2, 0.55)
	b.add_theme_stylebox_override("pressed", sp)
	parent.add_child(b)
	return b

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
	var half := get_viewport().get_visible_rect().size.x * 0.5
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			if t.position.x < half and _stick_id < 0:
				if player.sprint:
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
		else:
			if t.index == _stick_id:
				_stick_id = -1
				player.move_in = Vector2.ZERO
				if player.sprint:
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
		if d.index == _stick_id:
			var lc := _lock_center()
			var dist := d.position.distance_to(lc)
			if dist < LOCK_R + 12.0:
				player.set_sprint(true)           # chegou no botão de correr: trava a corrida
			elif player.sprint and dist > LOCK_R + 46.0:
				player.set_sprint(false)          # voltou o dedo: destrava
			var v := (d.position - _stick_c).limit_length(R)
			_push_up = clampf(-(d.position.y - _stick_c.y) / LOCK_UP, 0.0, 1.0)
			if player.sprint:
				stick_knob.position = lc - stick_knob.size * 0.5
			else:
				stick_knob.position = _stick_c + v - stick_knob.size * 0.5
			player.move_in = Vector2(v.x / R, -v.y / R)
		elif d.index == _look_id:
			player.look(d.position.x - _look_last.x, d.position.y - _look_last.y)
			_look_last = d.position

func _process(dt: float) -> void:
	q_btn.text = "Gráficos: " + main.quality_name()
	var active := _stick_id >= 0
	if not active and not player.sprint and stick_base.visible:
		stick_base.visible = false          # a corrida foi destravada (agachou/deitou)
		stick_knob.visible = false
	_lock_show = move_toward(_lock_show, 1.0 if (active or player.sprint) else 0.0, dt * 6.0)
	lock_btn.visible = _lock_show > 0.01
	lock_btn.modulate.a = _lock_show
	if lock_btn.visible:
		lock_btn.queue_redraw()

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
func _runner(c: Vector2, s: float, col: Color) -> void:
	var pts := {"head": Vector2(5, -17), "sh": Vector2(2, -10), "hip": Vector2(-3, 2),
		"e1": Vector2(9, -5), "h1": Vector2(14, -11), "e2": Vector2(-5, -6), "h2": Vector2(-10, -1),
		"k1": Vector2(6, 9), "f1": Vector2(3, 18), "k2": Vector2(-9, 9), "f2": Vector2(-16, 7)}
	var w := 4.2 * s
	lock_btn.draw_circle(c + (pts.head as Vector2) * s, 4.6 * s, col)
	for seg in [["sh", "hip"], ["sh", "e1"], ["e1", "h1"], ["sh", "e2"], ["e2", "h2"], ["hip", "k1"], ["k1", "f1"], ["hip", "k2"], ["k2", "f2"]]:
		lock_btn.draw_line(c + (pts[seg[0]] as Vector2) * s, c + (pts[seg[1]] as Vector2) * s, col, w, true)
	for k in ["sh", "hip", "e1", "e2", "k1", "k2", "h1", "h2", "f1", "f2"]:
		lock_btn.draw_circle(c + (pts[k] as Vector2) * s, w * 0.5, col)
