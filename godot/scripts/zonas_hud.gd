## Avisos das zonas na tela (hud.gd põe embaixo da bússola; só no Clássico e na Ranqueada):
##   zona azul (zona_azul.gd): no começo (no avião), um cartão com a mochila: "ZONA AZUL · Loot melhor em <lugar>";
##   zona vermelha (bombardeio.gd): quando uma área nova aparece, um cartão curto para todos ("Zona vermelha marcada
##   no mapa"); quem está dentro vê a faixa vermelha grande com a contagem ("Bombardeio em 9 s") e, com as bombas
##   caindo, "BOMBARDEIO! Saia da área ou entre numa construção".
## Só redesenha enquanto tem alguma coisa na tela.
extends Control

const AZUL := Color(0.25, 0.62, 1.0)
const AZUL_CLARO := Color(0.62, 0.88, 1.0)
const VERM := Color(1.0, 0.24, 0.18)
const TOPO := 82.0             # embaixo da bússola e do rumo em graus (hud_combat: 8..74)
const T_AZUL := 8.0
const T_VERM := 5.0

var main
var player
var _font: Font
var _ft: Font
var _ic_bag: Texture2D
var _ic_bomba: Texture2D
var _azul_t := -1.0            # tempo do cartão da zona azul (-1: ainda não mostrou)
var _novo := 0
var _verm_t := -1.0            # tempo do cartão curto da zona vermelha
var _grande := 0.0             # 0..1: faixa grande (dentro da área), entra e sai macio
var _t := 0.0
var _vis := false

func setup(m, p) -> void:
	main = m
	player = p
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = Game.font_body if Game.font_body else get_theme_default_font()
	_ft = Game.font_title if Game.font_title else _font
	_ic_bag = load("res://assets/icons/hud/bag.svg")
	_ic_bomba = load("res://assets/icons/hud/bomba.svg")

func _process(dt: float) -> void:
	if main == null or player == null:
		return
	_t += dt
	var az = main.get("azul")
	var bm = main.get("bomba")
	# zona azul: no avião (ou logo no começo, quando entra sem avião) mostra uma vez
	if _azul_t < 0.0 and az != null and az.call("ativa"):
		var zn = main.get("zone")
		var cedo: bool = zn != null and float(zn.t) < 90.0
		if player.air == DZPlayer.Air.PLANE or cedo:
			_azul_t = 0.0
	if _azul_t >= 0.0 and _azul_t < T_AZUL:
		_azul_t += dt
	# zona vermelha
	var dentro := false
	if bm != null:
		if int(bm.novo) != _novo:
			_novo = int(bm.novo)
			_verm_t = 0.0
		var cam := get_viewport().get_camera_3d()
		var cp: Vector3 = cam.global_position if cam else player.global_position
		dentro = bm.perigo(cp, 0.0) and not player.dead
	if _verm_t >= 0.0 and _verm_t < T_VERM:
		_verm_t += dt
	_grande = move_toward(_grande, 1.0 if dentro else 0.0, dt * 4.0)
	var vis := _grande > 0.0 or (_azul_t >= 0.0 and _azul_t < T_AZUL) or (_verm_t >= 0.0 and _verm_t < T_VERM)
	if vis or _vis:
		queue_redraw()
	_vis = vis

## entra deslizando e some no fim (0..1)
static func _fade(t: float, dur: float) -> float:
	return clampf(t / 0.35, 0.0, 1.0) * clampf((dur - t) / 0.6, 0.0, 1.0)

func _draw() -> void:
	var vs := get_viewport_rect().size
	var mm = main.get("hud").get("minimap") if main and main.get("hud") else null
	if mm and mm.get("big") and mm.big.visible:
		return                                     # mapa grande aberto: ele já mostra as zonas
	var y := TOPO
	if _grande > 0.0:
		_faixa(vs, y, _grande)
		return
	if _verm_t >= 0.0 and _verm_t < T_VERM:
		var a := _fade(_verm_t, T_VERM)
		_cartao(vs, y, a, VERM, _ic_bomba, Color(1.0, 0.6, 0.55), Game.t("ZONA VERMELHA"), Game.t("Zona vermelha marcada no mapa"))
		y += 66.0
	if _azul_t >= 0.0 and _azul_t < T_AZUL:
		var a2 := _fade(_azul_t, T_AZUL)
		var az = main.get("azul")
		var nm := Game.t(String(az.nome)) if az else ""
		_cartao(vs, y, a2, AZUL, _ic_bag, AZUL_CLARO, Game.t("ZONA AZUL"), Game.t("Loot melhor em %s") % nm)

## cartão pequeno: faixa da cor na esquerda, ícone num círculo, título e uma linha
func _cartao(vs: Vector2, y: float, a: float, cor: Color, ic: Texture2D, tint: Color, tit: String, sub: String) -> void:
	if a <= 0.0:
		return
	var w := minf(vs.x - 40.0, maxf(330.0, _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 96.0))
	var h := 56.0
	var x := vs.x * 0.5 - w * 0.5
	y -= (1.0 - minf(1.0, a * 1.6)) * 10.0          # desce um pouquinho ao entrar
	draw_rect(Rect2(x, y, w, h), Color(0.03, 0.04, 0.06, 0.78 * a))
	draw_rect(Rect2(x, y, 4, h), Color(cor, a))
	draw_rect(Rect2(x, y + h - 2, w, 2), Color(cor, 0.55 * a))
	var c := Vector2(x + 34, y + h * 0.5)
	draw_circle(c, 19.0, Color(cor.r * 0.35, cor.g * 0.35, cor.b * 0.35, 0.9 * a))
	draw_arc(c, 19.0, 0, TAU, 32, Color(cor, a), 2.0, true)
	if ic:
		draw_texture_rect(ic, Rect2(c - Vector2(12, 12), Vector2(24, 24)), false, Color(tint, a))
	var tx := x + 62.0
	draw_string(_ft, Vector2(tx, y + 25), tit, HORIZONTAL_ALIGNMENT_LEFT, w - 70.0, 21, Color(tint, a))
	draw_string(_font, Vector2(tx, y + 46), sub, HORIZONTAL_ALIGNMENT_LEFT, w - 70.0, 16, Color(1, 1, 1, 0.95 * a))

## faixa grande de quem está dentro da zona vermelha: contagem no aviso, ordem de sair nas bombas
func _faixa(vs: Vector2, y: float, a: float) -> void:
	var bm = main.get("bomba")
	if bm == null:
		return
	var aviso := int(bm.fase) == 1
	var w := minf(vs.x - 40.0, 520.0)
	var h := 70.0
	var x := vs.x * 0.5 - w * 0.5
	var pul := 0.5 + 0.5 * sin(_t * (7.0 if aviso else 11.0))
	draw_rect(Rect2(x, y, w, h), Color(0.32, 0.03, 0.02, 0.84 * a))
	draw_rect(Rect2(x, y, w, h * 0.45), Color(0.6, 0.06, 0.04, 0.35 * a))
	draw_rect(Rect2(x, y, w, h), Color(1.0, 0.3, 0.22, (0.55 + 0.45 * pul) * a), false, 2.0)
	# ícone da bomba num círculo que pulsa
	var c := Vector2(x + 38, y + h * 0.5)
	draw_circle(c, 23.0 + 2.0 * pul, Color(0.85, 0.1, 0.06, (0.6 + 0.3 * pul) * a))
	if _ic_bomba:
		draw_texture_rect(_ic_bomba, Rect2(c - Vector2(15, 15), Vector2(30, 30)), false, Color(1, 1, 1, a))
	var tx := x + 72.0
	var tw := w - 80.0
	draw_string(_ft, Vector2(tx, y + 28), Game.t("ZONA VERMELHA"), HORIZONTAL_ALIGNMENT_LEFT, tw, 22, Color(1, 1, 1, a))
	if aviso:
		var s := int(ceil(float(bm.falta)))
		# o número grande na direita e a frase embaixo do título
		var num := str(s)
		var nw := _ft.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string(_ft, Vector2(x + w - 18.0 - nw, y + 52), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1.0, 0.86, 0.3, a))
		draw_string(_font, Vector2(tx, y + 54), Game.t("Bombardeio em %d s") % s, HORIZONTAL_ALIGNMENT_LEFT, tw - nw - 20.0, 18, Color(1.0, 0.86, 0.3, a))
	else:
		var k := 0.65 + 0.35 * pul
		draw_string(_font, Vector2(tx, y + 54), Game.t("BOMBARDEIO! Saia da área ou entre numa construção"), HORIZONTAL_ALIGNMENT_LEFT, tw, 16, Color(1.0, 0.9 * k + 0.1, 0.75 * k, a))
