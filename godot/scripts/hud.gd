## Controles de toque (analógico à esquerda, arrastar à direita para mirar, botões). O FPS fica no Overlay.
class_name DZHud
extends CanvasLayer

var player: DZPlayer
var main: Node
var q_btn: Button
var stick_base: Control
var stick_knob: Control
var _stick_id := -1
var _stick_c := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
const R := 70.0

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
				_stick_id = t.index
				_stick_c = t.position
				stick_base.visible = true
				stick_knob.visible = true
				stick_base.position = _stick_c - stick_base.size * 0.5
				stick_knob.position = _stick_c - stick_knob.size * 0.5
			elif t.position.x >= half and _look_id < 0:
				_look_id = t.index
				_look_last = t.position
		else:
			if t.index == _stick_id:
				_stick_id = -1
				player.move_in = Vector2.ZERO
				stick_base.visible = false
				stick_knob.visible = false
			elif t.index == _look_id:
				_look_id = -1
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index == _stick_id:
			var v := (d.position - _stick_c).limit_length(R)
			stick_knob.position = _stick_c + v - stick_knob.size * 0.5
			player.move_in = Vector2(v.x / R, -v.y / R)
		elif d.index == _look_id:
			player.look(d.position.x - _look_last.x, d.position.y - _look_last.y)
			_look_last = d.position

func _process(_dt: float) -> void:
	q_btn.text = "Gráficos: " + main.quality_name()
