## PERSONAGENS (botão PERSONAGEM embaixo no lobby): escolher com qual personagem jogar.
##  - meio/esquerda: o personagem do lobby (a câmera desliza para ele ficar no espaço livre; arrastar gira);
##  - direita: um cartão por personagem (foto, nome). Tocar mostra no lobby (prova);
##    USAR guarda no perfil (vale para partidas, online, cartão do jogador); fechar sem usar desfaz a prova.
extends CanvasLayer

const TEMA = preload("res://scripts/ui_tema.gd")      # visual novo (grafite, verde militar, âmbar nas ações)
const IU = preload("res://scripts/inv_ui.gd")         # peças comuns do inventário, armas e mochila
const RED := Color(0.86, 0.12, 0.12)
const INK := Color(0.035, 0.04, 0.05, 0.94)
const LINE := Color(1, 1, 1, 0.1)
const YEL := Color("ffc933")
const LEFT_W := 236.0
## [id, nome, foto]
const CHARS := [
	["m", "MASCULINO", "res://assets/ui/personagens/m.png"],
	["f", "FEMININA", "res://assets/ui/personagens/f.png"],
]

var lobby                      # lobby.gd
var root: Control
var sel := "m"                 # personagem na prova
var _cards := {}
var _foot: Control
var _vs := Vector2.ZERO
var _px := 0.0
var _closing := false
var _ins := Vector4.ZERO       # recuos da área segura (entalhe da câmera)
var _marca: Control = null     # a marca do cartão escolhido

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	_ins = TEMA.recuos_seguros(self)
	_px = maxf(_vs.x * 0.5, _vs.x - 700.0 - _ins.z)
	sel = DZChar.mine()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = TEMA.tema()                    # letra e botões do visual novo
	add_child(root)
	_backdrop()
	_header()
	_build_right()
	if lobby:
		lobby.ui.visible = false
		_slide_cam(true)
	_paint()
	TEMA.entrar(self)                           # entra deslizando de leve e aparecendo

func _backdrop() -> void:
	# escurece a direita (os cartões); o meio fica claro para o personagem do saguão
	var w := _vs.x - _px + 200.0
	IU.degrade(root, Vector2(_vs.x - w, 0), Vector2(w, _vs.y), false, 0.92)

func _header() -> void:
	# o cabeçalho de todas as telas: voltar à esquerda (fecha, como o X de antes; sem usar, desfaz a prova) e o título
	var cab := TEMA.cabecalho(root, "PERSONAGENS", close)
	# sem a faixa escura da largura toda: o personagem do saguão fica no meio, com a cabeça na altura dela
	var fundo := (cab.raiz as Control).get_child(0) as Control
	if fundo is Panel:
		fundo.visible = false

func _build_right() -> void:
	var w := _vs.x - _px - 22.0 - _ins.z
	var top := TEMA.ALT_CABECALHO + 16.0
	var h := _vs.y - top - IU.ALT_ACOES - 28.0
	var gap := 16.0
	var cw := minf((w - gap) * 0.5, h * 0.78)
	var lst := CHARS.filter(func(c): return String(c[0]) in DZChar.KINDS)
	var x0 := _px + (w - (cw * lst.size() + gap * (lst.size() - 1))) * 0.5
	for i in lst.size():
		var C: Array = lst[i]
		var card := Panel.new()
		card.position = Vector2(x0 + i * (cw + gap), top)
		card.size = Vector2(cw, h)
		card.clip_contents = true
		root.add_child(card)
		var ph := TextureRect.new()
		ph.texture = load(String(C[2]))
		ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ph.position = Vector2(6, 6)
		ph.size = Vector2(cw - 12, h - 76)
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(ph)
		# faixa do nome embaixo
		var band := Panel.new()
		band.position = Vector2(6, h - 70)
		band.size = Vector2(cw - 12, 64)
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": Color(TEMA.GRAFITE_2, 0.94), "cor_base": Color(TEMA.GRAFITE, 0.96),
			"borda": 0.0, "filete": 1.0, "cor_filete": Color(TEMA.METAL_CLARO, 0.16), "chanfros": [0, 0, 8, 0]}))
		card.add_child(band)
		var nm := IU.rot(band, String(C[1]), Vector2(0, 3), "titulo_secao", 26)
		nm.size = Vector2(cw - 12, 36)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(nm, cw - 28.0, 0.72)
		var st := IU.rot(band, "", Vector2(0, 38), "corpo_forte", 15, TEMA.VERDE_CLARO)
		st.size = Vector2(cw - 12, 22)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var id: String = C[0]
		var hb := IU.hit(card, func(): _pick(id))
		card.pivot_offset = card.size * 0.5
		TEMA.animar_toque(hb, card)
		_cards[id] = [card, st]
	_foot = Control.new()
	_foot.position = Vector2(_px, _vs.y - IU.ALT_ACOES - 12.0)
	_foot.size = Vector2(w, IU.ALT_ACOES)
	root.add_child(_foot)

func _pick(id: String) -> void:
	if id == sel:
		return
	sel = id
	if lobby:
		lobby.set_char(id)
	_paint()

func _paint() -> void:
	var mine := DZChar.mine()
	if is_instance_valid(_marca):
		_marca.queue_free()
	_marca = null
	for id in _cards:
		var card: Panel = _cards[id][0]
		var st: Label = _cards[id][1]
		var on: bool = id == sel
		# o escolhido (na prova): verde com as cantoneiras, a marca do tema
		card.add_theme_stylebox_override("panel", TEMA.caixa_card("selecionado" if on else "normal", "comum", {"margens": [0, 0]}))
		if on:
			_marca = TEMA.marca_selecao(card)
		st.text = "EM USO" if id == mine else ""
	for c in _foot.get_children():
		c.queue_free()
	# USAR (âmbar, a ação) ou EM USO (o estado: verde, com o visto, sem ação, como antes)
	var using := sel == mine
	var bw := IU.LARG_ACAO + 16.0
	IU.botao_acao(_foot, Vector2(_foot.size.x - bw, 0), Vector2(bw, IU.ALT_ACOES), "EM USO" if using else "USAR",
		"estado" if using else "principal", Callable() if using else _use, "confirmar")

func _use() -> void:
	Game.profile["char"] = sel
	Game.save()
	# os amigos e a equipe veem o personagem novo no cartão e no lobby
	if lobby and lobby.get("social") and lobby.social.get("soc"):
		var soc = lobby.social.soc
		if soc.has_method("publish_card"):
			soc.publish_card()
	_paint()

func _slide_cam(open: bool) -> void:
	var cam: Camera3D = lobby.get_viewport().get_camera_3d()
	if cam == null:
		return
	var target := _px * 0.5
	# o boneco um pouco menor e mais baixo: a cabeça fica abaixo da placa do título (cabeçalho de 70 px)
	if not cam.has_meta("fov_base"):
		cam.set_meta("fov_base", cam.fov)          # a câmera do saguão só muda de fov aqui: guarda o original uma vez
	var fov0: float = cam.get_meta("fov_base")
	var fov := fov0 + 6.0 if open else fov0
	var d := cam.global_position.distance_to(lobby.ch.global_position + Vector3(0, 0.9, 0))
	var ppm := (_vs.y * 0.5) / (d * tan(deg_to_rad(fov * 0.5)))
	var off := (_vs.x * 0.5 - target) / ppm
	# preso à câmera (a tela some antes do fim ao fechar: presa a ela a câmera ficava torta no saguão)
	var tw := cam.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam, "h_offset", off if open else 0.0, 0.35)
	tw.tween_property(cam, "v_offset", 40.0 / ppm if open else 0.0, 0.35)
	tw.tween_property(cam, "fov", fov, 0.35)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		close()

func close() -> void:
	if _closing:
		return
	_closing = true
	if lobby:
		lobby.set_char(DZChar.mine())      # desfaz a prova
		_slide_cam(false)
		lobby.ui.visible = true
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)
