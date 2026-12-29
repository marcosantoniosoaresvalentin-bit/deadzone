## CRIAR SALA (tela cheia por cima do saguão): abre quando o jogador usa o Cartão Criar Sala (Inventário > OUTROS >
## CARTÕES) ou pelo CRIAR SALA da tela SALAS (o saguão decide, _criar_sala).
##  - em cima: voltar, o desenho do cartão e o título;
##  - esquerda: NOME DA SALA (3 a 20 letras; já vem "Sala de <nome do jogador>"), PÚBLICA ou PRIVADA e a SENHA (4 a 8
##    números, só na privada; tocar no campo da senha com a pública marcada passa para PRIVADA);
##  - direita: o MODO em três cartões grandes (1 x 1, 2 x 2, 4 x 4, com os bonequinhos das equipes VERMELHA e AMARELA)
##    e o resumo da partida: o MAPA (o próprio do Contra Squad, já escolhido, ou as Arenas da Ilha, que pedem o mapa
##    da ilha baixado), sem bots, escudo, granadas e todas as armas na loja;
##  - embaixo: VOLTAR e CRIAR SALA. CRIAR confere os campos (o que falta fica em vermelho embaixo do campo e no
##    aviso), cria a rede da sala (sala_net.gd, filha do saguão ou da raiz), chama criar com o mapa (vira o dono),
##    abre a SALA DE ESPERA (sala_espera.gd) com essa rede e fecha. O cartão escolhido (ct_ate) e os Callables da
##    integração (ao_comecar, pode_pronto, pode_iniciar) seguem para a espera; o sinal criou entrega a rede e a espera.
## Os campos sobem quando o teclado do celular abre. As peças estáticas daqui (fundo, cabeçalho, botões, campos e as
## conversões do que chega da rede) também servem à tela SALAS (salas_lista.gd).
extends CanvasLayer

signal criou(net: Node, espera: Node)

const Nuvem := preload("res://scripts/nuvem.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const Baixar := preload("res://scripts/baixar.gd")             # as Arenas da Ilha precisam do mapa da ilha baixado
const PF := preload("res://scripts/mapa_perfil.gd")            # os nomes dos mapas do Contra Squad
const RED := Color("c03a30")                   # TEMA.VERMELHO
const GOLD := Color("f5c96a")                  # TEMA.AMBAR_CLARO
const INK := Color("1a1308")                   # TEMA.TINTA
const GREY := Color("b2b9b2")                  # TEMA.TEXTO_2
const TXT := Color("eceee8")                   # TEMA.TEXTO
const VERDE := Color("a9bd70")                 # TEMA.VERDE_CLARO (o escolhido)
const BG := Color(0.035, 0.04, 0.05)
const PAINEL := Color(0.05, 0.055, 0.07, 0.96)
const VERMELHA := Color(0.93, 0.2, 0.16)        # equipes (contra.gd COLS)
const AMARELA := Color(1.0, 0.78, 0.15)
const ERRO := Color("e2685d")                  # TEMA.VERMELHO_CLARO
const MODOS := ["1v1", "2v2", "4v4"]
const MAPAS := [PF.CS1, PF.ARENAS_ILHA]       # mapas da sala: o próprio do Contra Squad (padrão) e as Arenas da Ilha
const NOME_MIN := 3
const NOME_MAX := 20
const SENHA_MIN := 4
const SENHA_MAX := 8
const CARTAO_SALA := "res://scripts/cartao_sala.gd"            # o cartão de sala (outro agente faz)
const CARTAO_RESERVA := "res://assets/ui/cartao_nome_pt.png"    # enquanto ele não existe
const CONTA := "res://scripts/conta.gd"                         # o filtro de palavrões dos nomes

var lobby                              # saguão (pode ser null: a rede e a espera ficam na raiz)
var ct_ate := -1                       # o cartão escolhido no inventário (vai como meta "ct_ate" na rede)
var ao_comecar: Callable               # repassados para a sala de espera (a integração)
var pode_pronto: Callable
var pode_iniciar: Callable
var net_path := "res://scripts/sala_net.gd"           # testes: a rede falsa (tools/sala_net_falso.gd)
var espera_path := "res://scripts/sala_espera.gd"
var teclado_teste := 0.0               # testes no computador: altura do teclado do celular (pixels da janela)

var root: Control
var _cont: Control                     # tudo o que sobe quando o teclado abre (o fundo fica)
var _vs := Vector2(1280, 720)
var _nome: LineEdit
var _senha: LineEdit
var _nome_n: Label                     # 12/20
var _senha_n: Label                    # 4/8
var _nome_dica: Label                  # a regra ou o erro, embaixo do campo
var _senha_dica: Label
var _tipo_txt: Label                   # o que a PÚBLICA / PRIVADA quer dizer
var _bt_tipo: Array = []               # [PÚBLICA, PRIVADA]
var _cartoes := {}                     # modo -> cartão do modo
var _priv := false
var _modo := "2v2"
var _mapa: String = PF.CS1             # o mapa da sala (abre no próprio do Contra Squad)
var _bt_mapa := {}                     # mapa -> botão da escolha do mapa
var _senha_guardada := ""              # a senha digitada continua guardada se voltar para PÚBLICA
var _ocupado := false
var _fechando := false
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)

## os bonequinhos do modo: os da equipe VERMELHA, o VS e os da AMARELA (4 por lado: duas fileiras, a de trás menor)
class Bonecos extends Control:
	const CV := Color(0.93, 0.2, 0.16)
	const CA := Color(1.0, 0.78, 0.15)
	var n := 1
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		# em alturas de boneco (h): meia largura de um grupo (com a sombra) e a distância do VS até o meio dele;
		# a largura toda (mais uma folga) cabe no cartão
		var ext := 0.38 if n <= 1 else (0.71 if n == 2 else 0.9)
		var lado := 0.62 if n <= 1 else (0.8 if n == 2 else 1.05)
		var k := 2.0 * (0.42 + lado + ext) + 0.1
		var h := minf(size.y * 0.92, size.x / k)
		var base := size.y * 0.5 + h * 0.5
		_grupo(Vector2(size.x * 0.5 - h * (0.42 + lado), base), h, CV, false)
		_grupo(Vector2(size.x * 0.5 + h * (0.42 + lado), base), h, CA, true)
		var f: Font = Game.font_title
		var fs := int(h * 0.44)
		var vs := Game.t("VS")
		var tw := f.get_string_size(vs, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(f, Vector2(size.x * 0.5 - tw.x * 0.5, base - h * 0.5 + fs * 0.36), vs, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(1, 1, 1, 0.82))
	## um grupo de n bonequinhos com os pés em p (centro); dir: o grupo da direita (a fileira de trás vai para fora)
	func _grupo(p: Vector2, h: float, c: Color, dir: bool) -> void:
		if n <= 1:
			_boneco(p, h, c)
		elif n == 2:
			_boneco(p + Vector2(-h * 0.36, 0), h * 0.92, c)
			_boneco(p + Vector2(h * 0.36, 0), h * 0.92, c)
		else:
			var atras := c.darkened(0.3)
			var s := -1.0 if dir else 1.0
			_boneco(p + Vector2(-h * 0.62, -h * 0.2), h * 0.74, atras)
			_boneco(p + Vector2(h * 0.62, -h * 0.2), h * 0.74, atras)
			_boneco(p + Vector2(-h * 0.3 + s * h * 0.02, 0), h * 0.86, c)
			_boneco(p + Vector2(h * 0.3 + s * h * 0.02, 0), h * 0.86, c)
	## cabeça redonda e ombros arredondados, com uma sombra escura em volta (lê bem em cima de outro bonequinho)
	func _boneco(p: Vector2, h: float, c: Color) -> void:
		var r := h * 0.19
		var cab := p + Vector2(0, -h + r)
		var top := p.y - h + 2.0 * r + h * 0.06
		var sw := h * 0.66
		var bw := h * 0.52
		var rr := h * 0.17
		var pts := PackedVector2Array()
		pts.append(Vector2(p.x - bw * 0.5, p.y))
		for i in 7:
			var a := PI + PI * 0.5 * i / 6.0
			pts.append(Vector2(p.x - sw * 0.5 + rr, top + rr) + Vector2(cos(a), sin(a)) * rr)
		for i in 7:
			var a2 := PI * 1.5 + PI * 0.5 * i / 6.0
			pts.append(Vector2(p.x + sw * 0.5 - rr, top + rr) + Vector2(cos(a2), sin(a2)) * rr)
		pts.append(Vector2(p.x + bw * 0.5, p.y))
		var sombra := Color(0.02, 0.02, 0.03, 0.85)
		var gr := PackedVector2Array()
		var ctr := Vector2(p.x, (top + p.y) * 0.5)
		for q in pts:
			gr.append(ctr + (q - ctr) * 1.0 + (q - ctr).normalized() * h * 0.05)
		draw_colored_polygon(gr, sombra)
		draw_circle(cab, r + h * 0.05, sombra)
		draw_colored_polygon(pts, c)
		draw_circle(cab, r, c)
		draw_circle(cab + Vector2(-r * 0.3, -r * 0.35), r * 0.32, Color(1, 1, 1, 0.22))

func _ready() -> void:
	layer = 21                  # por cima do inventário e dos presentes (19), de onde o cartão também abre
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP           # o saguão por trás não recebe os toques
	root.gui_input.connect(_toque_fundo)
	root.theme = TEMA.tema()                                 # o tema do jogo não atravessa a camada
	add_child(root)
	saguao(lobby, false)
	fundo(root, _vs)
	_cont = Control.new()
	_cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cont)
	cabecalho(_cont, _vs, "CRIAR SALA", icone_cartao(), "", _voltar)
	var a := TEMA.area_util(root)
	var top := TEMA.ALT_CABECALHO + 16.0
	var bh := 72.0
	var by := _vs.y - 16.0 - bh
	var ph := by - 14.0 - top
	var lw := clampf(roundf(a.size.x * 0.41), 500.0, 640.0)
	var rx := a.position.x + lw + 16.0
	_form(Vector2(a.position.x, top), Vector2(lw, ph))
	_modos(Vector2(rx, top), Vector2(a.end.x - rx, ph))
	# embaixo: VOLTAR (secundário), como os amigos entram e CRIAR SALA (âmbar, à direita)
	botao(_cont, Vector2(a.position.x, by), Vector2(260, bh), "VOLTAR", "dark", _voltar, "fechar", "back")
	var cw := clampf(roundf(a.size.x * 0.3), 340.0, 420.0)
	var inf := TEMA.painel(_cont, Vector2(a.position.x + 276.0, by), Vector2(a.size.x - cw - 16.0 - 276.0, bh), "elevado")
	DZUI.icon(inf, "friends", Vector2(20, (bh - 28) * 0.5), 28, VERDE)
	var il := TEMA.rotulo(inf, "", "corpo_medio", TXT)
	il.position = Vector2(62, 0)
	il.size = Vector2(inf.size.x - 62 - 18, bh)
	il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	il.text = "Os amigos entram pela lista SALAS ou pelo código da sala."
	DZUI.cabe(il, inf.size.x - 62 - 18)
	var bc := botao(_cont, Vector2(a.end.x - cw, by), Vector2(cw, bh), "CRIAR SALA", "gold", _tocar_criar, "", "plus")
	TEMA.brilho_corrida(bc.get_child(bc.get_child_count() - 1) as Control)
	TEMA.entrar(root)

# ---------------- montagem ----------------

## nome, tipo (PÚBLICA / PRIVADA) e senha
func _form(pos: Vector2, sz: Vector2) -> void:
	var p := caixa(_cont, pos, sz)
	var x0 := 24.0
	var w := sz.x - x0 * 2.0
	titulo_secao(p, "edit", "NOME DA SALA", Vector2(x0, 18), w - 90.0)
	_nome_n = _contador(p, Vector2(x0 + w - 90.0, 24))
	_nome = campo(p, Vector2(x0, 54), Vector2(w, 62), "Nome da sala")
	_nome.max_length = NOME_MAX
	_nome.text = nome_padrao()
	_nome.text_changed.connect(func(_t: String): _nome_mudou())
	_nome.text_submitted.connect(func(_t: String): _depois_do_nome())
	_nome_dica = _dica(p, Vector2(x0 + 2, 122), w)
	titulo_secao(p, "globe", "TIPO DE SALA", Vector2(x0, 168), w)
	var tw := (w - 14.0) * 0.5
	_bt_tipo = [_tipo_bt(p, Vector2(x0, 204), Vector2(tw, 66), "PÚBLICA", "globe", false),
		_tipo_bt(p, Vector2(x0 + tw + 14.0, 204), Vector2(tw, 66), "PRIVADA", "lock", true)]
	_tipo_txt = _dica(p, Vector2(x0 + 2, 276), w)
	titulo_secao(p, "lock", "SENHA", Vector2(x0, 318), w - 90.0)
	_senha_n = _contador(p, Vector2(x0 + w - 90.0, 324))
	_senha = campo(p, Vector2(x0, 354), Vector2(w, 62), "")
	_senha.max_length = SENHA_MAX
	_senha.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_senha.text_changed.connect(func(_t: String): _senha_mudou())
	_senha.text_submitted.connect(func(_t: String): _soltar_teclado())
	_senha.gui_input.connect(_toque_senha)
	_senha_dica = _dica(p, Vector2(x0 + 2, 422), w)
	_nome_mudou()
	_tipo(false, false)

## os três cartões de modo e o resumo da partida
func _modos(pos: Vector2, sz: Vector2) -> void:
	var p := caixa(_cont, pos, sz)
	var x0 := 24.0
	var w := sz.x - x0 * 2.0
	titulo_secao(p, "team", "MODO", Vector2(x0, 18), w * 0.4)
	# as duas equipes, à direita do título
	var x := x0 + w
	for e in [["AMARELA", AMARELA], ["VERMELHA", VERMELHA]]:
		var l := TEMA.rotulo(p, "", "corpo_forte", e[1])
		l.add_theme_font_size_override("font_size", 16)
		l.text = String(e[0])
		var lw := DZUI.largura(l)
		x -= lw
		l.position = Vector2(x, 26)
		var dot := DZUI.panel(p, Vector2(x - 20.0, 30), Vector2(13, 13), e[1], 7, Color(0, 0, 0, 0))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x -= 20.0 + 22.0
	var gap := 16.0
	var cw := minf(276.0, (w - gap * 2.0) / 3.0)
	var ch := clampf(sz.y - 60.0 - 156.0, 200.0, 300.0)
	var cx := x0 + (w - (cw * 3.0 + gap * 2.0)) * 0.5
	for i in MODOS.size():
		var m: String = MODOS[i]
		_cartoes[m] = _cartao_modo(p, Vector2(cx + i * (cw + gap), 60), Vector2(cw, ch), m)
	# resumo da partida
	var ry := 60.0 + ch + 18.0
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.22)
	ln.position = Vector2(x0, ry)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ln)
	# (a 1ª linha é a escolha do mapa)
	var itens := [["map", ""], ["soldier", "Sem bots, só jogadores de verdade"],
		["shop", "Escudo, granadas e todas as armas na loja"]]
	var dy := clampf((sz.y - ry - 16.0) / 3.0, 32.0, 40.0)
	for k in itens.size():
		var y := ry + 12.0 + k * dy
		DZUI.icon(p, String(itens[k][0]), Vector2(x0, y), 24, VERDE)
		if k == 0:
			_escolha_mapa(p, Vector2(x0 + 36, y), w - 36.0)
			continue
		var il := TEMA.rotulo(p, "", "corpo", TXT)
		il.position = Vector2(x0 + 36, y)
		il.text = String(itens[k][1])
		DZUI.cabe(il, w - 36.0)
	_pinta_modos()

## cartão de um modo: "2 x 2" grande, os bonequinhos, quantos jogadores e a faixa das duas equipes embaixo
func _cartao_modo(p: Control, pos: Vector2, sz: Vector2, m: String) -> Panel:
	var c := Panel.new()
	c.position = pos
	c.size = sz
	c.pivot_offset = sz * 0.5
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_stylebox_override("panel", caixa_modo(false))
	p.add_child(c)
	var t := TEMA.rotulo(c, "", "titulo_tela", TXT)
	t.add_theme_font_size_override("font_size", 54)
	t.position = Vector2(0, 12)
	t.text = String(Game.TEAM_N.get(m, m))
	t.size = Vector2(sz.x, 76)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.name = "T"
	DZUI.cabe(t, sz.x - 20.0)
	var b := Bonecos.new()
	b.n = vagas_de(m)
	b.position = Vector2(8, 92)
	b.size = Vector2(sz.x - 16, sz.y - 92 - 62)
	b.name = "B"
	c.add_child(b)
	var j := TEMA.rotulo(c, "", "corpo_forte", GREY)
	j.add_theme_font_size_override("font_size", 17)
	j.position = Vector2(0, sz.y - 54)
	j.text = Game.t("%d JOGADORES") % (vagas_de(m) * 2)
	j.size = Vector2(sz.x, 24)
	j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	j.name = "J"
	DZUI.cabe(j, sz.x - 16.0)
	# faixa das equipes (vermelha | amarela) no pé do cartão
	var fx := Control.new()
	fx.position = Vector2(18, sz.y - 18)
	fx.size = Vector2(sz.x - 36, 5)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.name = "F"
	c.add_child(fx)
	fx.draw.connect(func():
		var hw := fx.size.x * 0.5
		fx.draw_rect(Rect2(0, 0, hw - 2, fx.size.y), VERMELHA)
		fx.draw_rect(Rect2(hw + 2, 0, hw - 2, fx.size.y), AMARELA))
	# certinho do escolhido (canto de cima)
	var ok := Panel.new()
	ok.position = Vector2(sz.x - 46, 12)
	ok.size = Vector2(34, 34)
	ok.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ok.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": Color("61763c"), "cor_base": Color("3b4a22"), "borda": 1.0,
		"cor_borda": Color(VERDE, 0.85), "cor_borda_base": Color(VERDE, 0.4), "filete": 0.0, "chanfros": [7, 0, 7, 0]}))
	c.add_child(ok)
	DZUI.icon(ok, "check", Vector2(6, 6), 22, TXT)
	ok.name = "OK"
	var h := DZUI.hit(c, func(): _escolher(m), "aba")
	TEMA.animar_toque(h, c)
	return c

## caixa do cartão de modo: o cartão do TEMA; escolhido com a borda verde-oliva clara, as cantoneiras e a marca do lado
static func caixa_modo(on: bool) -> StyleBox:
	if on:
		return TEMA.caixa_card("selecionado", "comum", {"faixa_lado": SIDE_LEFT, "faixa": 4.0, "cor_faixa": VERDE,
			"brilho_cor": Color(VERDE, 0.16), "brilho_alt": 0.5, "hachura": 0.0})
	return TEMA.caixa_card("normal", "comum", {"faixa": 0.0, "brilho_cor": Color(1, 1, 1, 0.03), "hachura": 0.0})

func _pinta_modos() -> void:
	for m in _cartoes:
		var c: Panel = _cartoes[m]
		if not is_instance_valid(c):
			continue
		var on: bool = m == _modo
		c.add_theme_stylebox_override("panel", caixa_modo(on))
		var t := c.get_node_or_null("T") as Label
		if t:
			t.add_theme_color_override("font_color", TXT if on else Color(TXT, 0.72))
		var b := c.get_node_or_null("B") as Control
		if b:
			b.modulate = Color(1, 1, 1, 1.0) if on else Color(0.75, 0.75, 0.78, 0.6)
		var j := c.get_node_or_null("J") as Label
		if j:
			j.add_theme_color_override("font_color", VERDE if on else GREY)
		var f := c.get_node_or_null("F") as Control
		if f:
			f.modulate.a = 1.0 if on else 0.35
		var ok := c.get_node_or_null("OK") as Control
		if ok:
			ok.visible = on
		c.queue_redraw()

func _escolher(m: String) -> void:
	if _ocupado or not (m in MODOS):
		return
	var mudou := m != _modo
	_modo = m
	_pinta_modos()
	var c = _cartoes.get(m)
	if mudou and c is Control and is_instance_valid(c):
		var tw := (c as Control).create_tween()
		tw.tween_property(c, "scale", Vector2.ONE * 1.04, 0.07)
		tw.tween_property(c, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## escolha do MAPA (1ª linha do resumo): "MAPA" e os dois mapas lado a lado; o escolhido fica verde, como PÚBLICA /
## PRIVADA. pos: onde começa o texto da linha (os botões sobem um pouco para ficar no meio dela)
func _escolha_mapa(p: Control, pos: Vector2, w: float) -> void:
	var t := TEMA.rotulo(p, "", "corpo_forte", TXT)
	t.position = pos
	t.text = "MAPA"
	DZUI.cabe(t, 110.0)
	var x := pos.x + minf(DZUI.largura(t), 110.0) + 14.0
	var bw := floorf((pos.x + w - x - 10.0) * 0.5)
	for i in MAPAS.size():
		var m: String = MAPAS[i]
		var b := Panel.new()
		b.position = Vector2(x + i * (bw + 10.0), pos.y - 6.0)
		b.size = Vector2(bw, 36)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(b)
		var l := TEMA.rotulo(b, "", "botao", TXT)
		l.add_theme_font_size_override("font_size", 19)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # o nome do mapa já vem traduzido (Game.tu)
		l.name = "L"
		l.position = Vector2(8, 0)
		l.size = Vector2(bw - 16.0, 36)          # antes do texto: o nome comprido não alarga o rótulo (fica no meio)
		l.text = Game.tu(m)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(l, bw - 16.0)
		var h := DZUI.hit(b, func(): _escolher_mapa(m), "aba")
		TEMA.animar_toque(h, b)
		_bt_mapa[m] = b
	_pinta_mapas()

func _pinta_mapas() -> void:
	for m in _bt_mapa:
		var b: Panel = _bt_mapa[m]
		if not is_instance_valid(b):
			continue
		var on: bool = m == _mapa
		b.add_theme_stylebox_override("panel", caixa_tipo(on))
		(b.get_node("L") as Label).add_theme_color_override("font_color", TXT if on else GREY)
		b.queue_redraw()

## escolhe o mapa da sala. As Arenas da Ilha precisam do mapa da ilha neste celular: sem ele vem o aviso (o saguão
## oferece baixar) e o mapa continua o que estava
func _escolher_mapa(m: String) -> void:
	if _ocupado or not (m in MAPAS):
		return
	if not mapa_pronto(self, lobby, m):
		return
	_mapa = m
	_pinta_mapas()

## botão PÚBLICA / PRIVADA (o escolhido fica verde, como as opções do TEMA)
func _tipo_bt(p: Control, pos: Vector2, sz: Vector2, txt: String, ic: String, priv: bool) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", caixa_tipo(false))
	p.add_child(b)
	var l := TEMA.rotulo(b, "", "botao", TXT)
	l.add_theme_font_size_override("font_size", 28)
	l.text = txt
	l.name = "L"
	var iw := 30.0
	var lw := minf(DZUI.largura(l), sz.x - iw - 40.0)
	var x := (sz.x - (iw + 10.0 + lw)) * 0.5
	var i := DZUI.icon(b, ic, Vector2(x, (sz.y - iw) * 0.5), iw)
	i.name = "I"
	l.position = Vector2(x + iw + 10.0, 0)
	l.size = Vector2(lw + 4.0, sz.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, lw + 4.0)
	var h := DZUI.hit(b, func(): _tipo(priv), "aba")
	TEMA.animar_toque(h, b)
	return b

static func caixa_tipo(on: bool) -> StyleBox:
	if on:
		return TEMA.caixa_aba("selecionada", true, {"chanfros": [10, 0, 10, 0]})
	return TEMA.caixa_botao("secundario", "normal", {"chanfros": [10, 0, 10, 0], "riscos": 0})

## escolhe PÚBLICA ou PRIVADA; na privada a senha acende (e já recebe o foco quando foi o jogador que tocou)
func _tipo(priv: bool, focar := true) -> void:
	if _ocupado:
		return
	if not priv and _priv:
		_senha_guardada = _senha.text
	_priv = priv
	for i in _bt_tipo.size():
		var b: Panel = _bt_tipo[i]
		var on := (i == 1) == priv
		b.add_theme_stylebox_override("panel", caixa_tipo(on))
		var cor := TXT if on else GREY
		(b.get_node("L") as Label).add_theme_color_override("font_color", cor)
		(b.get_node("I") as TextureRect).modulate = VERDE if on else GREY
		b.queue_redraw()
	if priv:
		_senha.editable = true
		_senha.focus_mode = Control.FOCUS_ALL
		_senha.text = _senha_guardada
		_senha.placeholder_text = "Senha de 4 a 8 números"
		_senha.modulate.a = 1.0
		_tipo_txt.text = "Aparece com cadeado na lista: só entra quem souber a senha."
		cabe_campo(_senha)
		cabe_dica(_tipo_txt)
		if focar:
			_senha.grab_focus()
			_senha.caret_column = _senha.text.length()
	else:
		_senha.text = ""
		_senha.release_focus()
		_senha.editable = false
		_senha.focus_mode = Control.FOCUS_NONE
		_senha.placeholder_text = "Sem senha na sala pública"
		_senha.modulate.a = 0.55
		_tipo_txt.text = "Aparece na lista SALAS e qualquer um pode entrar."
		cabe_campo(_senha)
		cabe_dica(_tipo_txt)
	_senha_n.visible = priv
	_senha_mudou()

# ---------------- campos ----------------

func _contador(p: Control, pos: Vector2) -> Label:
	var l := TEMA.rotulo(p, "", "corpo_forte", GREY)
	l.add_theme_font_size_override("font_size", 16)
	l.position = pos
	l.size = Vector2(90, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l

func _dica(p: Control, pos: Vector2, w: float) -> Label:
	var l := TEMA.rotulo(p, "", "legenda", GREY)
	l.add_theme_font_size_override("font_size", 16)
	l.position = pos
	l.size = Vector2(w, 24)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l

## dica de uma linha: a letra diminui (até 13) para o texto traduzido caber; só corta com "…" se nem assim couber
static func cabe_dica(l: Label, fs := 16) -> void:
	var f := l.get_theme_font("font")
	if f == null:
		return
	var t := l.atr(l.text) if l.can_auto_translate() else l.text
	var n := fs
	while n > 13 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > l.size.x:
		n -= 1
	l.add_theme_font_size_override("font_size", n)

## letra do campo de texto: a maior (até fs) em que a dica dele (traduzida) cabe inteira
static func cabe_campo(ed: LineEdit, fs := 27) -> void:
	var f := ed.get_theme_font("font")
	if f == null:
		return
	var t := ed.atr(ed.placeholder_text) if ed.can_auto_translate() else ed.placeholder_text
	var sb := ed.get_theme_stylebox("normal")
	var w := ed.size.x - 6.0 - ((sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)) if sb else 0.0)
	var n := fs
	while n > 16 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > w:
		n -= 1
	ed.add_theme_font_size_override("font_size", n)

## a linha embaixo do campo: a regra (cinza) ou o que está errado (vermelho, com a borda do campo vermelha)
func _marca(ed: LineEdit, dica: Label, txt: String, erro: bool) -> void:
	dica.text = txt
	cabe_dica(dica)
	dica.add_theme_color_override("font_color", ERRO if erro else GREY)
	marca_campo(ed, erro)

func _nome_mudou() -> void:
	var n := limpar_nome(_nome.text).length()
	_nome_n.text = "%d/%d" % [n, NOME_MAX]
	_nome_n.add_theme_color_override("font_color", ERRO if n < NOME_MIN else GREY)
	_marca(_nome, _nome_dica, "De 3 a 20 letras.", false)

## só números, no máximo 8 (o teclado do celular é o de números, mas colar texto ainda passa)
func _senha_mudou() -> void:
	var t := _senha.text
	var s := so_numeros(t, SENHA_MAX)
	if s != t:
		_senha.text = s
		_senha.caret_column = s.length()
	_senha_n.text = "%d/%d" % [s.length(), SENHA_MAX]
	_senha_n.add_theme_color_override("font_color", ERRO if s.length() < SENHA_MIN else GREY)
	_marca(_senha, _senha_dica, "De 4 a 8 números. Passe a senha para os amigos." if _priv else "Só a sala privada tem senha.", false)

## tocar no campo da senha com a PÚBLICA marcada: passa para PRIVADA
func _toque_senha(ev: InputEvent) -> void:
	if _priv or _ocupado:
		return
	if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
		DZUI.som("aba")
		_tipo(true)

func _depois_do_nome() -> void:
	if _priv:
		_senha.grab_focus()
		_senha.caret_column = _senha.text.length()
	else:
		_soltar_teclado()

func _soltar_teclado() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()
	if _tem_teclado:
		DisplayServer.virtual_keyboard_hide()

## tocar no fundo (fora dos campos) fecha o teclado
func _toque_fundo(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		_soltar_teclado()

## "" se o nome serve; senão o que está errado
func _erro_nome(nm: String) -> String:
	if nm.length() < NOME_MIN or nm.length() > NOME_MAX:
		return "O nome da sala precisa ter de 3 a 20 letras."
	if nome_feio(nm):
		return "Esse nome não é permitido. Escolha outro."
	return ""

## nome com palavrão: o mesmo filtro dos nomes dos jogadores (conta.gd), palavra por palavra (juntar as palavras
## achava palavrão onde não tem, como "Ana Zita")
static func nome_feio(nm: String) -> bool:
	var C = load(CONTA) if ResourceLoader.exists(CONTA) else null
	if not (C is GDScript):
		return false
	for p in nm.split(" ", false):
		var ch := String((C as GDScript).call("chave_de", p))
		if ch != "" and bool((C as GDScript).call("_feio", ch)):
			return true
	return false

static func erro_senha(s: String) -> String:
	if s.is_empty():
		return "Digite a senha da sala privada (4 a 8 números)."
	if s.length() < SENHA_MIN or s.length() > SENHA_MAX or not s.is_valid_int():
		return "A senha precisa ter de 4 a 8 números."
	return ""

# ---------------- criar ----------------

func _tocar_criar() -> void:
	if _ocupado or _fechando:
		return
	var nm := limpar_nome(_nome.text)
	var en := _erro_nome(nm)
	var es := erro_senha(_senha.text) if _priv else ""
	if en != "":
		_marca(_nome, _nome_dica, en, true)
	if es != "":
		_marca(_senha, _senha_dica, es, true)
	if en != "" or es != "":
		DZUI.som("negado")
		Nuvem.aviso(self, en if en != "" else es)
		return
	if not mapa_pronto(self, lobby, _mapa):
		return                                   # as Arenas da Ilha sem o mapa da ilha no celular: não cria
	_soltar_teclado()
	var S = load(net_path) if ResourceLoader.exists(net_path) else null
	if not (S is Script) or not (S as Script).can_instantiate():
		DZUI.som("negado")
		Nuvem.aviso(self, "Não deu para criar a sala agora. Tente de novo.")
		return
	_ocupado = true
	DZUI.som("confirmar")
	var pai: Node = lobby if is_instance_valid(lobby) else get_tree().root
	var net = S.new()
	if not (net is Node):
		_ocupado = false
		Nuvem.aviso(self, "Não deu para criar a sala agora. Tente de novo.")
		return
	(net as Node).set_meta("ct_ate", ct_ate)
	pai.add_child(net)
	if net.has_method("criar"):
		# o mapa vai como 4º argumento (uma rede que só recebe 3, como a falsa dos testes, recebe só os de antes)
		var args: Array = [nm, _modo, _senha.text if _priv else ""]
		if (net as Node).get_method_argument_count("criar") >= 4:
			args.append(_mapa)
		net.callv("criar", args)
	var esp := abrir_espera(pai, espera_path, net, lobby, ao_comecar, pode_pronto, pode_iniciar, ct_ate)
	if esp == null:
		# sem a sala de espera não dá para seguir: desfaz a sala
		if net.has_method("sair"):
			net.call("sair")
		(net as Node).queue_free()
		_ocupado = false
		DZUI.som("negado")
		Nuvem.aviso(self, "Não deu para abrir a sala de espera. Tente de novo.")
		return
	criou.emit(net, esp)
	_fechar(false)

func _voltar() -> void:
	if _ocupado:
		return
	_fechar(true)

## fecha; restaurar = false quando a sala de espera tomou o lugar (o saguão continua escondido por ela)
func _fechar(restaurar: bool) -> void:
	if _fechando:
		return
	_fechando = true
	if _tem_teclado:
		DisplayServer.virtual_keyboard_hide()
	if restaurar:
		saguao(lobby, true)
	queue_free()

## teclado do celular aberto: a tela sobe para o campo que está sendo digitado (e o aviso embaixo dele) ficar à vista
func _process(dt: float) -> void:
	if _cont == null:
		return
	var alvo := 0.0
	var kh := teclado_teste
	if _tem_teclado:
		kh = maxf(kh, float(DisplayServer.virtual_keyboard_get_height()))
	var f := get_viewport().gui_get_focus_owner()
	if kh > 0.0 and f is LineEdit and _cont.is_ancestor_of(f) and f.is_visible_in_tree():
		var ws := Vector2(DisplayServer.window_get_size())
		var khv := kh * _vs.y / maxf(1.0, ws.y)
		var fim := f.get_global_rect().end.y - _cont.position.y + 34.0
		alvo = minf(0.0, _vs.y - khv - 10.0 - fim)
	_cont.position.y = lerpf(_cont.position.y, alvo, minf(1.0, dt * 12.0))

# ---------------- peças estáticas (também da tela SALAS) ----------------

## número que chegou da rede (o JSON manda inteiro como float; texto, nulo ou lixo vira o padrão)
static func num(v, pad := 0) -> int:
	if v is int:
		return v
	if v is float:
		return int(clampf(v, -2.0e9, 2.0e9)) if not is_nan(v) else pad
	if v is bool:
		return 1 if v else 0
	if v is String or v is StringName:
		var s := String(v).strip_edges()
		if s.is_valid_int():
			return s.to_int()
		if s.is_valid_float():
			return int(clampf(s.to_float(), -2.0e9, 2.0e9))
	return pad

static func txt(v, pad := "") -> String:
	if v is String or v is StringName:
		return String(v)
	if v is int or v is float or v is bool:
		return str(v)
	return pad

static func sim(v, pad := false) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String or v is StringName:
		var s := String(v).strip_edges().to_lower()
		return s == "true" or s == "1" or s == "sim"
	return pad

## o mapa da sala do jeito que a rede guarda (sala_net.gd _mapa_ok): as Arenas da Ilha só com o nome exato; o resto
## (vazio, sala sem o campo, lixo) é o mapa próprio do Contra Squad
static func mapa_ok(m) -> String:
	return PF.ARENAS_ILHA if txt(m) == PF.ARENAS_ILHA else PF.CS1

## dá para jogar nesse mapa neste celular? (o próprio do Contra Squad vem no jogo; as Arenas da Ilha precisam do mapa
## da ilha baixado). Não dá: avisa — o saguão oferece baixar (_sem_mapa); sem ele, só o aviso
static func mapa_pronto(host: Node, lb, m: String) -> bool:
	var id := Baixar.mapa_de("sq", mapa_ok(m))
	if id == "" or Baixar.ok(id):
		return true
	DZUI.som("negado")
	var msg := Game.t("Baixe o mapa %s para jogar.") % Baixar.nome_mapa(id)
	if is_instance_valid(lb) and lb.has_method("_sem_mapa"):
		lb.call("_sem_mapa", id, msg)
	else:
		Nuvem.aviso(host, msg)
	return false

## só os números do texto (no máximo n)
static func so_numeros(t: String, n := SENHA_MAX) -> String:
	var s := ""
	for c in t:
		if "0123456789".contains(c):
			s += c
	return s.left(n)

## por lado: 1v1 = 1, 2v2 = 2, 4v4 = 4
static func vagas_de(m: String) -> int:
	match m:
		"1v1":
			return 1
		"4v4":
			return 4
	return 2

## nome sem espaço sobrando e sem caracteres de controle
static func limpar_nome(t: String) -> String:
	var s := ""
	for c in t:
		if c.unicode_at(0) >= 32:
			s += c
	s = s.strip_edges()
	while s.contains("  "):
		s = s.replace("  ", " ")
	return s

## "Sala de <nome do jogador>" (cortado em 20 letras)
static func nome_padrao() -> String:
	var n := limpar_nome(txt(Game.profile.get("name", "Jogador"), "Jogador"))
	var s := limpar_nome(Game.t("Sala de %s") % n)
	if s.length() > NOME_MAX:
		s = s.left(NOME_MAX).strip_edges()
	return s

## o desenho do Cartão Criar Sala (cartao_sala.gd icone()); enquanto as imagens dele não existem (icone() devolve o
## ícone genérico .svg), o do cartão de nome
static func icone_cartao() -> Texture2D:
	if ResourceLoader.exists(CARTAO_SALA):
		var s = load(CARTAO_SALA)
		if s is GDScript and (s as GDScript).can_instantiate() and _estatica(s as GDScript, "icone"):
			var r = (s as GDScript).call("icone")
			if r is Texture2D:
				return r
			var p := String(r) if (r is String or r is StringName) else ""
			if p != "" and p.get_extension().to_lower() != "svg" and ResourceLoader.exists(p):
				var t = load(p)
				if t is Texture2D:
					return t
	if ResourceLoader.exists(CARTAO_RESERVA):
		var t2 = load(CARTAO_RESERVA)
		if t2 is Texture2D:
			return t2
	return null

static func _estatica(s: GDScript, nome: String) -> bool:
	for m in s.get_script_method_list():
		if m is Dictionary and String(m.get("name", "")) == nome and (int(m.get("flags", 0)) & METHOD_FLAG_STATIC) != 0:
			return true
	return false

## esconde o saguão por trás da tela cheia (mostrar = false) ou mostra de novo e atualiza (ao fechar)
static func saguao(lb, mostrar: bool) -> void:
	if not is_instance_valid(lb):
		return
	var u = lb.get("ui")
	if is_instance_valid(u) and u is CanvasItem:
		(u as CanvasItem).visible = mostrar
	var so = lb.get("social")
	if is_instance_valid(so):
		var ly = so.get("layer")
		if is_instance_valid(ly) and ly is CanvasLayer:
			(ly as CanvasLayer).visible = mostrar
	var ch = lb.get("chat")
	if is_instance_valid(ch) and ch is CanvasItem:
		(ch as CanvasItem).visible = mostrar
	if mostrar and lb.has_method("_refresh"):
		lb.call("_refresh")

## abre a SALA DE ESPERA (sala_espera.gd) com a rede da sala, no mesmo pai da rede; null se não deu. Os Callables que
## não vierem saem do saguão (_sala_comecou, _sala_pode_pronto e _sala_pode_iniciar, quando ele tiver)
static func abrir_espera(pai: Node, caminho: String, net, lb, ao_com: Callable, pode_pr: Callable, pode_in: Callable,
		cartao := -1) -> Node:
	if pai == null or not is_instance_valid(net) or not ResourceLoader.exists(caminho):
		return null
	var E = load(caminho)
	if not (E is Script) or not (E as Script).can_instantiate():
		return null
	var esp = E.new()
	if not (esp is Node):
		return null
	var saguao_ok := is_instance_valid(lb) and lb is Object
	if saguao_ok:
		if not ao_com.is_valid() and lb.has_method("_sala_comecou"):
			ao_com = Callable(lb, "_sala_comecou")
		if not pode_pr.is_valid() and lb.has_method("_sala_pode_pronto"):
			pode_pr = Callable(lb, "_sala_pode_pronto")
		if not pode_in.is_valid() and lb.has_method("_sala_pode_iniciar"):
			pode_in = Callable(lb, "_sala_pode_iniciar")
	esp.set("net", net)
	esp.set("lobby", lb if saguao_ok else null)
	if ao_com.is_valid():
		esp.set("ao_comecar", ao_com)
	if pode_pr.is_valid():
		esp.set("pode_pronto", pode_pr)
	if pode_in.is_valid():
		esp.set("pode_iniciar", pode_in)
	if cartao >= 0 and "ct_ate" in esp:
		esp.set("ct_ate", cartao)
	pai.add_child(esp)
	return esp

## fundo das telas cheias: grafite com um brilho verde-militar suave no alto à direita, faixas finas inclinadas
## (textura militar discreta) e as bordas de cima e de baixo mais escuras
static func fundo(pai: Control, vs: Vector2) -> void:
	var bg := ColorRect.new()
	bg.color = TEMA.GRAFITE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(bg)
	var gl := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(TEMA.OLIVA, 0.2))
	gr.set_color(1, Color(TEMA.OLIVA, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.74, 0.12)
	gt.fill_to = Vector2(1.32, 1.08)
	gt.width = 256
	gt.height = 256
	gl.texture = gt
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.set_anchors_preset(Control.PRESET_FULL_RECT)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(gl)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(deco)
	deco.draw.connect(func():
		var W := vs.x
		var H := vs.y
		var k := H * 0.55
		# riscos finos inclinados por toda a tela (quase invisíveis: dão textura sem brigar com o conteúdo)
		var x := -k
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 2, H), Vector2(x + 2 + k, 0), Vector2(x + k, 0)]),
				Color(TEMA.METAL, 0.035))
			x += 30.0
		# a faixa larga oliva e o filete verde atravessando a tela do lado direito
		var x0 := W * 0.62
		deco.draw_colored_polygon(PackedVector2Array([Vector2(x0, H), Vector2(x0 + 150, H), Vector2(x0 + 150 + k, 0), Vector2(x0 + k, 0)]),
			Color(TEMA.OLIVA, 0.06))
		deco.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 176, H), Vector2(x0 + 179, H), Vector2(x0 + 179 + k, 0), Vector2(x0 + 176 + k, 0)]),
			Color(TEMA.VERDE_CLARO, 0.09))
		# sombra em cima (embaixo do cabeçalho) e embaixo (atrás dos botões)
		var c0 := Color(0, 0, 0, 0.38)
		var c1 := Color(0, 0, 0, 0)
		deco.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, 170), Vector2(0, 170)]),
			PackedColorArray([c0, c0, c1, c1]))
		deco.draw_polygon(PackedVector2Array([Vector2(0, H - 190), Vector2(W, H - 190), Vector2(W, H), Vector2(0, H)]),
			PackedColorArray([c1, c1, Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.42)])))

## cabeçalho das telas cheias (o do TEMA): voltar, o desenho (cartão) ou o ícone e o título; devolve o título
static func cabecalho(pai: Control, vs: Vector2, titulo: String, tex: Texture2D, icone: String, voltar: Callable) -> Label:
	var cab := TEMA.cabecalho(pai, titulo, voltar)
	var tl: Label = cab.titulo
	var hb := tl.get_parent() as Control
	var x := TEMA.recuos_seguros(pai).x + TEMA.MARGEM_TELA + (68.0 if voltar.is_valid() else 0.0)
	if tex:
		var t := TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := 50.0
		var w := roundf(h * tex.get_width() / maxf(1.0, tex.get_height()))
		t.custom_minimum_size = Vector2(w, h)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(t)
		hb.move_child(t, tl.get_index())
		x += w + TEMA.ESP_4
	elif icone != "":
		var ic := DZUI.icon(hb, icone, Vector2.ZERO, 32, TEMA.VERDE_CLARO)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.move_child(ic, tl.get_index())
		x += 32.0 + TEMA.ESP_4
	# título comprido (outras línguas): a letra diminui até caber na metade da tela
	var lim := maxf(160.0, vs.x * 0.5 - x)
	TEMA.caber(tl, lim)
	if tl.clip_text:
		tl.custom_minimum_size.x = lim
	return tl

## título de uma parte da tela: ícone verde e o texto (Anton reta)
static func titulo_secao(pai: Control, icone: String, texto: String, pos: Vector2, w: float) -> Label:
	DZUI.icon(pai, icone, pos + Vector2(0, 4), 24, TEMA.VERDE_CLARO)
	var l := TEMA.rotulo(pai, "", "titulo_secao", TEMA.TEXTO)
	l.position = pos + Vector2(34, -1)
	l.text = texto
	DZUI.cabe(l, w - 34.0)
	return l

## painel do TEMA (chanfrado, grafite com filete metálico). Borda diferente da padrão = painel em destaque (faixa
## oliva e cantoneiras). A caixa é uma cópia só deste painel (r não é mais usado: o chanfro é o do TEMA)
static func caixa(pai: Control, pos: Vector2, sz: Vector2, borda := Color(1, 1, 1, 0.1), r := 12) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tipo := "normal" if borda.is_equal_approx(Color(1, 1, 1, 0.1)) else "destaque"
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel(tipo).duplicate())
	pai.add_child(p)
	return p

## campo de texto do TEMA (letra fs). As caixas (normal, foco, só leitura) são cópias só deste campo: pode mudar as
## margens dele; a borda de erro sai com marca_campo
static func campo(pai: Control, pos: Vector2, sz: Vector2, dica: String, fs := 27) -> LineEdit:
	var ed := LineEdit.new()
	ed.position = pos
	ed.size = sz
	ed.placeholder_text = dica
	ed.caret_blink = true
	ed.context_menu_enabled = false
	TEMA.estilizar_campo(ed)
	for k in ["normal", "focus", "read_only"]:
		var sb: StyleBox = ed.get_theme_stylebox(k).duplicate()
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		ed.add_theme_stylebox_override(k, sb)
	ed.add_theme_font_size_override("font_size", fs)
	ed.add_theme_color_override("font_placeholder_color", Color(TEMA.TEXTO_2, 0.62))
	pai.add_child(ed)
	return ed

## borda do campo vermelha (o que está errado) ou a normal
static func marca_campo(ed: LineEdit, erro: bool) -> void:
	if not is_instance_valid(ed):
		return
	var base := TEMA.caixa_campo("normal")
	var sb := ed.get_theme_stylebox("normal")
	if sb == null or sb == base or not ("cor_borda" in sb):
		return
	if erro:
		sb.set("cor_borda", Color(TEMA.VERMELHO_CLARO, 0.9))
		sb.set("cor_borda_base", Color(TEMA.VERMELHO, 0.6))
		sb.set("cor_faixa", TEMA.VERMELHO_CLARO)
	else:
		for k in ["cor_borda", "cor_borda_base", "cor_faixa"]:
			sb.set(k, base.get(k))

## botão grande do jogo (Panel com o toque animado do TEMA): estilo "gold" (âmbar: a ação principal), "dark"
## (secundário), "red" (perigo), "verde" ou "off" (apagado; "gold_off" = principal apagado); ícone opcional antes
## do texto. Nós "L" (texto) e "I" (ícone). som "": quem decide o som é a ação (confirmar ou negado)
static func botao(pai: Control, pos: Vector2, sz: Vector2, texto: String, estilo: String, cb: Callable, som := "toque",
		icone := "") -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	pai.add_child(b)
	var t := _tipo_botao(estilo)
	var principal: bool = t[0] == "principal"
	var cor := _cor_botao(t)
	var l := TEMA.rotulo(b, "", "botao_principal" if principal else "botao", cor)
	l.name = "L"
	l.add_theme_font_size_override("font_size", int(roundf(sz.y * (0.46 if principal else 0.4))))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = texto
	var iw := roundf(sz.y * 0.42) if icone != "" else 0.0
	var gap := 10.0 if icone != "" else 0.0
	# primeiro a letra diminui até caber; depois o ícone e o texto ficam juntos no meio
	var livre := sz.x - 44.0 - iw - gap
	DZUI.cabe(l, livre)
	var lw := minf(DZUI.largura(l), livre)
	var x := roundf((sz.x - (iw + gap + lw)) * 0.5)
	if icone != "":
		var i := DZUI.icon(b, icone, Vector2(x, roundf((sz.y - iw) * 0.5)), iw, cor)
		i.name = "I"
	l.position = Vector2(x + iw + gap, 0)
	l.size = Vector2(lw + 6.0, sz.y)
	b.set_meta("sc_tipo", t)
	_caixa_botao(b, false)
	var h := DZUI.hit(b, cb, som)
	h.button_down.connect(func(): _caixa_botao(b, true))
	h.button_up.connect(func(): _caixa_botao(b, false))
	h.draw.connect(func():
		var dm := h.get_draw_mode()
		if b.get_meta("sc_baixo", false) and dm != BaseButton.DRAW_PRESSED and dm != BaseButton.DRAW_HOVER_PRESSED:
			_caixa_botao(b, false))
	TEMA.animar_toque(h, b)
	return b

## troca o estilo de um botão feito com botao() (mesmos nomes: gold, dark, red, verde, off, gold_off)
static func estilo_botao(b: Control, estilo: String) -> void:
	if not is_instance_valid(b):
		return
	var t := _tipo_botao(estilo)
	b.set_meta("sc_tipo", t)
	_caixa_botao(b, false)
	var cor := _cor_botao(t)
	var l := b.get_node_or_null("L") as Label
	if l:
		l.add_theme_color_override("font_color", cor)
	var i := b.get_node_or_null("I") as CanvasItem
	if i:
		i.modulate = cor

## [tipo do TEMA, estado] de um estilo do kit
static func _tipo_botao(estilo: String) -> Array:
	match estilo:
		"gold", "principal":
			return ["principal", "normal"]
		"red", "perigo":
			return ["perigo", "normal"]
		"verde", "green":
			return ["verde", "normal"]
		"off":
			return ["secundario", "disabled"]
		"gold_off", "principal_off":
			return ["principal", "disabled"]
	return ["secundario", "normal"]

static func _cor_botao(t: Array) -> Color:
	if t[1] == "disabled":
		return TEMA.TEXTO_3
	return TEMA.TINTA if t[0] == "principal" else TEMA.TEXTO

static func _caixa_botao(b: Control, baixo: bool) -> void:
	if not is_instance_valid(b):
		return
	b.set_meta("sc_baixo", baixo)
	var t: Array = b.get_meta("sc_tipo", ["secundario", "normal"])
	var est: String = t[1]
	if baixo and est == "normal":
		est = "pressed"
	b.add_theme_stylebox_override("panel", TEMA.caixa_botao(t[0], est))
