## Internet caiu no meio da partida (net_watch.gd): esta capa cobre a tela com "SEM CONEXÃO" e bloqueia os
## toques, mas a partida NÃO para: os bots, a zona e os parceiros continuam, e o personagem fica parado onde
## estava. Quando a internet volta:
##  - a partida já acabou para o jogador (morreu sozinho, ou a equipe venceu/perdeu): a capa some e fica a
##    tela de vitória/derrota que abriu por baixo;
##  - ainda vivo, ou (em equipe) com algum parceiro vivo, mesmo caído ou morto: escolhe CONTINUAR (volta a
##    jogar / assistir a equipe) ou DESISTIR (sai da partida como eliminado);
##  - morto sozinho mas a tela final ainda não abriu (alguns segundos): espera ela abrir e some.
extends CanvasLayer

var main
var cap: Label
var choice: Control
var online := false

func setup(m) -> void:
	main = m
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/load0.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var gr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.8))
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	gr.texture = gt
	gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gr.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	gr.offset_top = -220
	gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(gr)
	var vp := root.get_viewport().get_visible_rect().size
	var lg := HBoxContainer.new()
	lg.position = Vector2(40, vp.y - 110)
	lg.add_theme_constant_override("separation", 2)
	root.add_child(lg)
	DZUI.label(lg, "DEAD", Vector2.ZERO, 46, Color.WHITE, true)
	DZUI.label(lg, "ZONE", Vector2.ZERO, 46, DZUI.YEL, true)
	cap = DZUI.label(root, "SEM CONEXÃO", Vector2(vp.x - 360, vp.y - 44), 15, Color(1, 0.35, 0.3), false, true)
	cap.size = Vector2(320, 22)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# escolha (aparece quando a internet volta e ainda dá para voltar à partida)
	choice = Control.new()
	choice.set_anchors_preset(Control.PRESET_FULL_RECT)
	choice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choice.visible = false
	root.add_child(choice)
	var t := DZUI.label(choice, "PARTIDA EM ANDAMENTO", Vector2(vp.x - 560, vp.y - 176), 30, Color.WHITE, true)
	t.size = Vector2(520, 44)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_btn(choice, "DESISTIR", Vector2(vp.x - 560, vp.y - 120), Color(0.1, 0.12, 0.15, 0.92), Color.WHITE, _give_up)
	_btn(choice, "CONTINUAR", Vector2(vp.x - 290, vp.y - 120), DZUI.YEL, Color(0.08, 0.08, 0.08), _resume)
	_hold()

func _btn(parent: Control, text: String, pos: Vector2, bg: Color, fg: Color, cb: Callable) -> void:
	var p := DZUI.panel(parent, pos, Vector2(250, 60), bg, 8, Color(1, 1, 1, 0.25))
	var l := DZUI.label(p, text, Vector2.ZERO, 26, fg, true)
	l.size = Vector2(250, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(p, cb)

## solta os controles: o personagem fica parado (não sai andando nem atirando sozinho)
func _hold() -> void:
	var h = main.get("hud")
	if h and is_instance_valid(h) and h.has_method("release_all"):
		h.release_all()
	var p = main.get("player")
	if p:
		p.move_in = Vector2.ZERO

func _process(_dt: float) -> void:
	if not online:
		var p = main.get("player")
		if p:
			p.move_in = Vector2.ZERO
		return
	if main.ended:
		queue_free()                      # a tela de vitória/derrota (ou o lobby) já está por baixo
		return
	if not choice.visible and _can_return():
		choice.visible = true
		cap.text = ""

## ainda dá para voltar: vivo, ou em equipe com algum parceiro (bot ou de verdade) ainda de pé
func _can_return() -> bool:
	var p = main.get("player")
	if p and not p.dead:
		return true
	var b = main.get("bots")
	return b != null and int(b.team_size) > 1 and main.team_alive()

func net_lost() -> void:
	online = false
	choice.visible = false
	cap.text = "SEM CONEXÃO"
	_hold()

func net_back() -> void:
	online = true
	if not choice.visible:
		cap.text = "CONECTANDO"

func _resume() -> void:
	queue_free()

func _give_up() -> void:
	set_process(false)
	main.leave_to_lobby()
