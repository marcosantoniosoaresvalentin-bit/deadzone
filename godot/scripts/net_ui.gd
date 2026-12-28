## Avisos de internet (net_watch.gd), por cima de qualquer tela:
##  - FRACA: ícone de Wi-Fi vermelho piscando no meio da tela, com as ondas apagando uma por uma; não
##    bloqueia nada (o jogo segue normal). Aparece na primeira falha ou quando a resposta demora.
##  - CAIU: escurece a tela por cima (o jogo continua rodando por baixo: bots, zona, parceiros), Wi-Fi
##    vermelho cortado, "SEM CONEXÃO" e REINICIAR (recarrega o jogo: tela de carregamento, que só entra com
##    internet; a partida fica guardada e, no lobby, depois de fechar as novidades, o jogador escolhe
##    CONTINUAR ou DESISTIR). Bloqueia os toques e solta os controles (o personagem fica parado).
##  - VOLTOU: no lobby o aviso some sozinho. Na partida:
##      partida já acabou para o jogador (morreu sozinho, equipe venceu/perdeu) -> some (fica a tela final);
##      ainda vivo, ou em equipe com parceiro vivo (mesmo caído/morto) -> CONTINUAR ou DESISTIR;
##      morto sozinho e a tela final ainda não abriu -> espera ela abrir e some.
extends CanvasLayer

const MATCH := "res://scenes/Match.tscn"
const PV = preload("res://scripts/partida_viva.gd")
const START := "res://scenes/Start.tscn"
const RED := Color(1.0, 0.25, 0.22)

## o desenho do Wi-Fi: ponto + 3 ondas; "lit" = quantas ondas acesas; "cut" = risco por cima (caiu)
class WifiIcon extends Control:
	var lit := 3.0
	var cut := false
	var col := Color(1.0, 0.25, 0.22)
	var disc := false
	func _draw() -> void:
		var s := size.x
		if disc:
			draw_circle(Vector2(s * 0.5, s * 0.5), s * 0.62, Color(0, 0, 0, 0.55))
		var c := Vector2(s * 0.5, s * 0.82)
		var dim := Color(col.r, col.g, col.b, 0.28)
		draw_circle(c, s * 0.07, col)
		for i in 3:
			var r := s * (0.22 + 0.2 * i)
			var on := float(i) < lit
			draw_arc(c, r, deg_to_rad(-135), deg_to_rad(-45), 32, col if on else dim, s * 0.085, true)
		if cut:
			var a := Vector2(s * 0.14, s * 0.12)
			var b := Vector2(s * 0.86, s * 0.9)
			draw_line(a, b, Color(0, 0, 0, 0.6), s * 0.13, true)
			draw_line(a, b, col, s * 0.08, true)

var state := "ok"            # ok, weak, down, back, back_wait, parked (pergunta no lobby)
var root: Control
var dim: ColorRect
var card: Panel
var icon: WifiIcon
var title: Label
var sub: Label
var b_restart: Control
var b_quit: Control
var b_cont: Control
var _t := 0.0
var _weak_hold := 0.0

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	card = DZUI.panel(root, Vector2.ZERO, Vector2(560, 400), Color(0.06, 0.08, 0.1, 0.96), 14, Color(1, 0.3, 0.25, 0.55))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon = WifiIcon.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(icon)
	title = _lab(34, Color.WHITE, true)
	sub = _lab(17, Color(1, 1, 1, 0.75), false)
	b_restart = _btn("REINICIAR", DZUI.YEL, Color(0.08, 0.08, 0.08), _restart)
	b_quit = _btn("DESISTIR", Color(0.1, 0.12, 0.15, 0.95), Color.WHITE, _give_up)
	b_cont = _btn("CONTINUAR", DZUI.YEL, Color(0.08, 0.08, 0.08), _resume)
	get_viewport().size_changed.connect(_layout)
	_show("ok")

func _lab(sz: int, col: Color, big: bool) -> Label:
	var l := DZUI.label(root, "", Vector2.ZERO, sz, col, big, not big)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	return l

func _btn(text: String, bg: Color, fg: Color, cb: Callable) -> Control:
	var p := DZUI.panel(root, Vector2.ZERO, Vector2(250, 60), bg, 8, Color(1, 1, 1, 0.25))
	var l := DZUI.label(p, text, Vector2.ZERO, 26, fg, true)
	l.size = Vector2(250, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(p, cb)
	return p

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var big := state != "weak"
	var s := 120.0 if big else 84.0
	var top := (vp.y - 400.0) * 0.5
	card.position = Vector2((vp.x - 560.0) * 0.5, top)
	card.visible = big
	icon.disc = not big
	icon.size = Vector2(s, s)
	icon.position = Vector2((vp.x - s) * 0.5, top + 34.0 if big else vp.y * 0.38)
	title.size = Vector2(vp.x, 46)
	title.position = Vector2(0, icon.position.y + s + 8)
	sub.size = Vector2(vp.x, 26)
	sub.position = Vector2(0, title.position.y + 48)
	var by := sub.position.y + 52
	b_restart.position = Vector2((vp.x - 250) * 0.5, by)
	b_quit.position = Vector2(vp.x * 0.5 - 262, by)
	b_cont.position = Vector2(vp.x * 0.5 + 12, by)
	icon.queue_redraw()

func _show(st: String) -> void:
	state = st
	visible = st != "ok"
	dim.visible = st == "down" or st == "back" or st == "parked"
	icon.cut = st == "down"
	icon.lit = 3.0 if st == "back" or st == "parked" else (0.0 if st == "down" else icon.lit)
	icon.col = Color(0.4, 0.9, 0.5) if st == "back" or st == "parked" else RED
	var sb = card.get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		(sb as StyleBoxFlat).border_color = Color(0.4, 0.9, 0.5, 0.55) if st == "back" or st == "parked" else Color(1, 0.3, 0.25, 0.55)
	title.text = {"down": "SEM CONEXÃO", "back": "PARTIDA EM ANDAMENTO", "parked": "PARTIDA EM ANDAMENTO"}.get(st, "")
	sub.text = {"down": "Verifique o Wi-Fi ou os dados móveis", "back": "A conexão voltou", "parked": "Sua partida ficou guardada"}.get(st, "")
	b_restart.visible = st == "down"
	b_quit.visible = st == "back" or st == "parked"
	b_cont.visible = st == "back" or st == "parked"
	if st == "down":
		_hold()
	_layout()

# ---------------- o vigia chama ----------------
## internet ruim (primeira falha ou resposta lenta)
func weak() -> void:
	_weak_hold = 6.0
	if state == "ok":
		icon.lit = 2.0
		_show("weak")

## caiu de vez
func down() -> void:
	if state != "down":
		_show("down")

## respondeu de novo
func ok() -> void:
	match state:
		"weak":
			if _weak_hold <= 0.0:
				_show("ok")
		"down":
			var m := _match()
			if m == null:
				# lobby e outras telas: segue normal (ou volta a pergunta da partida guardada)
				_show("parked" if _offered and (_parked_ok() or not _disco.is_empty()) else "ok")
			elif bool(m.get("ended")):
				_show("ok")                       # a tela final já está por baixo
			else:
				_back_check()                     # escolha agora, ou espera a tela final abrir

func _match() -> Node:
	var cs := get_tree().current_scene
	return cs if cs != null and cs.scene_file_path == MATCH else null

func _process(dt: float) -> void:
	_t += dt
	_weak_hold -= dt
	if parked != null:
		var cs := get_tree().current_scene
		if cs != null and cs != parked and cs.scene_file_path == MATCH:
			_drop_parked()                    # entrou em outra partida: a guardada conta como desistência
			if state == "parked":
				_show("ok")
	match state:
		"weak":
			# ondas apagando uma por uma e voltando, piscando
			icon.lit = 3.0 - fmod(_t * 1.6, 3.0)
			icon.modulate.a = 0.55 + 0.45 * absf(sin(_t * 4.0))
			icon.queue_redraw()
		"down":
			icon.modulate.a = 0.75 + 0.25 * absf(sin(_t * 2.5))
			_hold()
		"back_wait":
			_back_check()
		"back":
			var m := _match()
			if m == null or bool(m.get("ended")):
				_show("ok")

## internet voltou na partida: escolha (vivo / equipe viva) ou espera a tela final
func _back_check() -> void:
	var m := _match()
	if m == null or bool(m.get("ended")):
		_show("ok")
		return
	var p = m.get("player")
	var b = m.get("bots")
	var can: bool = (p != null and not p.dead) or (b != null and int(b.team_size) > 1 and m.team_alive())
	if can:
		_show("back")
	elif state != "back_wait":
		_show("down")
		b_restart.visible = false
		title.text = "CONECTANDO"
		sub.text = ""
		state = "back_wait"

## solta os controles da partida: o personagem fica parado
func _hold() -> void:
	var m := _match()
	if m == null:
		return
	var h = m.get("hud")
	if h and is_instance_valid(h) and h.has_method("release_all"):
		h.release_all()
	var p = m.get("player")
	if p:
		p.move_in = Vector2.ZERO

## REINICIAR: recarrega o jogo (tela de carregamento, que só passa com internet -> lobby). A partida em
## andamento não acaba: fica guardada (main.gd park) e, logo que o lobby entra, aparece CONTINUAR / DESISTIR
## (offer); morto sozinho, ela volta direto para mostrar a tela final.
func _restart() -> void:
	_show("ok")
	get_tree().paused = false
	if get_parent() and get_parent().get("_fails") != null:
		get_parent()._fails = 0                # recomeça a contagem (a tela de carregamento já exige internet)
	var m := _match()
	if m and not bool(m.get("ended")) and m.has_method("park"):
		_drop_parked()
		m.park()
		parked = m
		var ph := Node.new()                  # a troca de tela libera esta no lugar da partida
		get_tree().root.add_child(ph)
		get_tree().current_scene = ph
	get_tree().change_scene_to_file(START)

func _resume() -> void:
	if state == "parked" and _parked_ok():
		var m := parked
		parked = null
		_show("ok")
		m.unpark()
		return
	if state == "parked" and not _disco.is_empty():
		var d := _disco
		_disco = {}
		_offered = false
		_show("ok")
		_continuar_disco(d)
		return
	_show("ok")

## CONTINUAR a partida que fechou no meio (guardada no celular, partida_viva.gd): monta a mesma partida, sem a ilha de
## espera; main.gd põe o jogador onde estava, com tudo o que tinha
func _continuar_disco(d: Dictionary) -> void:
	var mi: Dictionary = (d.get("mi", {}) as Dictionary).duplicate(true)
	if mi.is_empty():
		return
	Game.sel["match"] = mi
	Game.sel["volta"] = d
	Game.sel["island_done"] = true
	Game.sel.tab = "br"
	for k in ["team", "map"]:
		if mi.has(k):
			Game.sel[k] = String(mi[k])
	if mi.has("ranked"):
		Game.sel["ranked"] = bool(mi.ranked)
	Game.go_match()

func _give_up() -> void:
	if state == "parked":
		if not _disco.is_empty():
			_disco = {}
			PV.apagar()                       # desistiu da partida guardada no celular
			load("res://scripts/rank_temporada.gd").abandono_fim()   # Ranqueada: fica o desconto da largada
		_drop_parked()
		_show("ok")
		return
	_show("ok")
	var m := _match()
	if m:
		m.leave_to_lobby()

# ---------------- partida guardada ----------------
var parked: Node = null
var _offered := false
var _disco := {}             # partida guardada no celular (o jogo fechou no meio dela): partida_viva.gd

func _parked_ok() -> bool:
	if parked != null and not is_instance_valid(parked):
		parked = null
	return parked != null

func _drop_parked() -> void:
	if _parked_ok():
		parked.drop_parked()
	parked = null
	_offered = false

## o lobby chama quando as novidades fecham (ou logo que entra, se não tiver novidades)
func offer() -> void:
	if not _parked_ok():
		# o jogo fechou no meio de uma partida (guardada no celular): CONTINUAR monta ela de novo
		_disco = PV.ler()
		if not _disco.is_empty():
			_offered = true
			if state == "ok" or state == "weak":
				_show("parked")
		return
	var m := parked
	if bool(m.get("ended")):
		_drop_parked()
		return
	var p = m.get("player")
	var b = m.get("bots")
	var can: bool = (p != null and not p.dead) or (b != null and int(b.team_size) > 1 and m.team_alive())
	if not can:
		parked = null                         # morto sozinho / equipe sem ninguém: direto para a tela final
		m.unpark()
		return
	_offered = true
	if state == "ok" or state == "weak":
		_show("parked")
