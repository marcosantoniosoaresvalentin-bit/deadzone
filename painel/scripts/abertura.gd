## ABERTURA do DZ Painel: o emblema monta na tela (engrenagem girando, coroa descendo, Z acendendo), o nome do jogo e
## PAINEL ADMINISTRATIVO aparecem, e a barrinha vermelha mostra cada etapa. Enquanto isso confere a sessão guardada
## deste celular (nuvem.gd retomar): vale → abre direto o painel; não tem, saiu ou não vale mais → entrada (senha).
extends Control

const UI = preload("res://scripts/ui.gd")

const PASSOS := [[0.0, "Iniciando"], [0.55, "Carregando o painel"], [1.25, "Preparando a conexão segura"],
	[2.05, "Pronto"]]
const DURA := 2.7

var main: Node
var t := 0.0
var saindo := false
var _acesso := -2                # sessão guardada: -2 = conferindo; 1 = vale; 0 = pede a senha; -1 = sem internet
var _sem_net := false            # a 1ª conferência ficou sem resposta: tentando de novo
var grupo: Control
var engr: TextureRect
var coroa: TextureRect
var zz: TextureRect
var luz: TextureRect
var marca: TextureRect
var titulo: Label
var linhas: Array[ColorRect] = []
var barra: ColorRect
var barra_fundo: ColorRect
var passo_l: Label
var pct_l: Label
var _vp := Vector2(1280, 720)


func iniciar(m: Node, _d: Dictionary) -> void:
	main = m
	_vp = get_viewport_rect().size
	var cx := _vp.x * 0.5
	# luz vermelha atrás do emblema
	luz = TextureRect.new()
	luz.texture = UI.luz()
	luz.size = Vector2(620, 620)
	luz.position = Vector2(cx - 310, 210 - 310)
	luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(luz)
	# emblema em camadas (a engrenagem gira)
	grupo = Control.new()
	grupo.size = Vector2(300, 300)
	grupo.position = Vector2(cx - 150, 60)
	grupo.pivot_offset = Vector2(150, 150)
	grupo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grupo)
	engr = _camada("engrenagem")
	_camada("disco")
	zz = _camada("z")
	coroa = _camada("coroa")
	# nome do jogo e o título do painel
	marca = UI.imagem(self, "res://assets/arte/marca.png", Vector2(cx - 230, 372), Vector2(460, 136))
	titulo = UI.rotulo(self, "PAINEL ADMINISTRATIVO", Vector2(cx - 300, 512), 30, Color("d9dce1"), "titulo", 600,
		HORIZONTAL_ALIGNMENT_CENTER)
	var fv := FontVariation.new()
	fv.base_font = UI.fonte("titulo")
	fv.spacing_glyph = 5
	titulo.add_theme_font_override("font", fv)
	for lado in [-1, 1]:
		var l := UI.retangulo(self, Vector2(cx + lado * 215 - (70 if lado < 0 else 0), 534), Vector2(70, 2), UI.VERMELHO)
		l.pivot_offset = Vector2(70 if lado < 0 else 0, 1)      # cresce de dentro para fora
		linhas.append(l)
	# barrinha de etapas
	barra_fundo = UI.retangulo(self, Vector2(cx - 200, 618), Vector2(400, 4), Color(1, 1, 1, 0.08))
	barra = UI.retangulo(self, Vector2(cx - 200, 618), Vector2(0, 4), UI.VERMELHO_CLARO)
	passo_l = UI.rotulo(self, "", Vector2(cx - 200, 630), 14, UI.TEXTO3, 500, 300)
	pct_l = UI.rotulo(self, "0%", Vector2(cx + 100, 630), 14, UI.TEXTO2, 700, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	_aplicar(0.0)
	_conferir()


## a sessão deste celular ainda vale? (sem resposta: tenta mais uma vez)
func _conferir() -> void:
	var r: int = await main.nuvem.retomar()
	if r == -1 and is_inside_tree():
		_sem_net = true
		await get_tree().create_timer(2.5).timeout
		if not is_inside_tree():
			return
		r = await main.nuvem.retomar()
	_acesso = r


func _camada(nome: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://assets/arte/emblema_%s.png" % nome)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = grupo.size
	r.pivot_offset = grupo.size * 0.5
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grupo.add_child(r)
	return r


func _process(dt: float) -> void:
	t += dt
	_aplicar(t)
	if t >= DURA and _acesso != -2 and not saindo:
		saindo = true
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.28)
		tw.tween_callback(_seguir)


func _seguir() -> void:
	if _acesso == 1:
		main.mostrar("painel")
		return
	if _acesso == -1:
		main.aviso_entrada = "Sem internet. Confira a conexão e entre de novo."
	main.mostrar("entrada")


static func _sai(x: float) -> float:       # ease out
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func _volta(x: float) -> float:     # ease out com um pulinho
	x = clampf(x, 0.0, 1.0)
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


func _aplicar(s: float) -> void:
	engr.rotation = s * 0.55
	var e := _sai(s / 0.6)
	grupo.scale = Vector2.ONE * lerpf(0.82, 1.0, e)
	grupo.modulate.a = e
	var c := clampf((s - 0.35) / 0.5, 0.0, 1.0)
	coroa.position.y = lerpf(-46.0, 0.0, _volta(c))
	coroa.modulate.a = _sai(c * 1.6)
	zz.modulate = Color(1, 1, 1).lerp(Color(1.25, 1.1, 1.1), 0.5 + 0.5 * sin(s * 3.2)) if s > 0.8 else Color.WHITE
	luz.modulate.a = _sai((s - 0.2) / 0.8) * (0.85 + 0.15 * sin(s * 2.4))
	var m := _sai((s - 0.7) / 0.5)
	marca.modulate.a = m
	marca.position.y = 372.0 + (1.0 - m) * 18.0
	var ti := _sai((s - 1.0) / 0.4)
	titulo.modulate.a = ti
	for l in linhas:
		l.modulate.a = ti
		l.scale.x = ti
	var p := _sai(clampf((s - 0.45) / (DURA - 0.75), 0.0, 1.0))
	var esperando := _acesso == -2
	if esperando:
		p = minf(p, 0.92)        # ainda conferindo o acesso: a barrinha espera antes do fim
	barra.size.x = 400.0 * p
	barra_fundo.modulate.a = _sai(s / 0.4)
	var txt := ""
	for st in PASSOS:
		if s >= float(st[0]):
			txt = String(st[1])
	if esperando and txt == "Pronto":
		txt = "Sem internet: tentando de novo" if _sem_net else "Conferindo o acesso"
	passo_l.text = txt.to_upper() + ("" if txt == "Pronto" else "...")
	pct_l.text = "%d%%" % int(round(p * 100.0))
