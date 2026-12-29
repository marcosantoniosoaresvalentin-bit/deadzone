## SALAS (tela cheia por cima do saguão; botão SALAS ao lado do quadro do modo): as salas abertas, ao vivo.
##  - esquerda: a lista (sala_net.gd no modo lista: ouvir_lista + sinal lista_mudou). Cada linha: o modo (com o mapa
##    embaixo), o nome, o cadeado da privada, o dono, os jogadores n/max e ENTRAR (EM JOGO e CHEIA não entram; sala
##    das Arenas da Ilha sem o mapa da ilha no celular avisa e oferece baixar). Sem salas: a mensagem e a dica de
##    como criar ou entrar com o código;
##  - direita: ENTRAR COM CÓDIGO (as 6 letras e números que o amigo mandou) e CRIAR SALA (lobby._criar_sala).
## Tocar numa sala privada abre a janelinha da senha. Entrar: espera o sinal entrou da rede; deu certo abre a SALA DE
## ESPERA com a mesma rede e fecha a lista; não deu mostra o motivo; 6 s sem resposta: "Sala não encontrada".
## A rede nasce filha do saguão (ou da raiz) e não muda de pai: tirar da árvore derrubaria a conexão (mqtt.gd fecha
## em _exit_tree). Testes: net (a rede falsa já pronta), net_path, espera_path e teclado_teste.
extends CanvasLayer

signal entrou_sala(net: Node, espera: Node)

const SC := preload("res://scripts/sala_criar.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const GOLD := Color("f5c96a")              # TEMA.AMBAR_CLARO
const RED := Color("c03a30")               # TEMA.VERMELHO
const GREY := Color("b2b9b2")              # TEMA.TEXTO_2
const TXT := Color("eceee8")               # TEMA.TEXTO
const ERRO := Color("e2685d")              # TEMA.VERMELHO_CLARO
const VERDE := Color("a9bd70")             # TEMA.VERDE_CLARO (vaga, pública, no ar)
const INK := Color("1a1405")
const ROW_H := 96.0
const ESPERA_MAX := 6.0          # segundos sem resposta do dono: "Sala não encontrada"
const PROCURA := 2.5             # segundos de "Procurando salas…" antes de dizer que não tem nenhuma
const COD_N := 6

var lobby                        # saguão (pode ser null)
var ao_comecar: Callable         # repassados para a sala de espera (vazios: os do saguão)
var pode_pronto: Callable
var pode_iniciar: Callable
var net: Node = null             # a rede no modo lista (null: cria uma, filha do saguão)
var net_path := "res://scripts/sala_net.gd"
var espera_path := "res://scripts/sala_espera.gd"
var teclado_teste := 0.0         # testes no computador: altura do teclado do celular (pixels da janela)

var root: Control
var _cont: Control               # tudo o que sobe com o teclado (o fundo fica)
var _vs := Vector2(1280, 720)
var _net_meu := false            # a rede foi criada aqui (sai junto se a lista fechar sem entrar)
var _scroll: ScrollContainer
var _lista: VBoxContainer
var _lw := 600.0                 # largura das linhas
var _vazio: Control
var _vazio_t: Label
var _vazio_d: Label
var _vazio_i: Control
var _roda: Control
var _conta: Label                # "3 SALAS"
var _vivo: Control               # bolinha do AO VIVO
var _salas: Array = []           # as salas já conferidas e em ordem
var _piscas: Array = []          # as bolinhas do EM JOGO (piscam)
var _assin := "-"                # o que está desenhado (para só refazer a lista quando mudar)
var _t := 0.0
var _ler_t := 0.0
var _cod: Codigo
var _cod_dica: Label
var _bt_cod: Panel
var _tent := {}                  # a sala que está tentando entrar ({} = nenhuma)
var _espera_t := 0.0
var _carreg: Control             # "ENTRANDO NA SALA…"
var _jan: Control                # janelinha da senha
var _jan_box: Panel
var _jan_y0 := 0.0
var _jan_ed: LineEdit
var _jan_erro: Label
var _jan_sala := {}
var _jan_bt: Array = []
var _jan_roda: Control
var _passou := false             # entrou: a rede é da sala de espera agora
var _fechando := false
var _sem_rede := false
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)

## o código da sala: 6 caixinhas (letras e números; o campo de verdade fica invisível por cima)
class Codigo extends Control:
	signal mudou(t: String)
	signal pronto(t: String)
	const N := 6
	var ed: LineEdit
	var erro := false
	var _t := 0.0
	func _ready() -> void:
		ed = LineEdit.new()
		ed.position = Vector2.ZERO
		ed.size = size
		ed.max_length = N
		ed.context_menu_enabled = false
		ed.caret_blink = false
		ed.modulate.a = 0.0
		ed.add_theme_font_size_override("font_size", 8)
		for st in ["normal", "focus", "read_only"]:
			ed.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		ed.text_changed.connect(_mudou)
		ed.text_submitted.connect(func(_t2: String): pronto.emit(texto()))
		ed.focus_entered.connect(queue_redraw)
		ed.focus_exited.connect(queue_redraw)
		add_child(ed)
	func texto() -> String:
		return ed.text if ed else ""
	func definir(t: String) -> void:
		if ed:
			ed.text = t
			_mudou(t)
	func _mudou(t: String) -> void:
		var d := ""
		for c in t.to_upper():
			if (c >= "A" and c <= "Z") or (c >= "0" and c <= "9"):
				d += c
		d = d.left(N)
		if d != ed.text:
			ed.text = d
		ed.caret_column = d.length()
		erro = false
		queue_redraw()
		mudou.emit(d)
	func _process(dt: float) -> void:
		if ed and ed.has_focus():
			_t += dt
			queue_redraw()
	func _draw() -> void:
		var gap := 8.0
		var w := (size.x - gap * (N - 1)) / N
		var t := texto()
		var foco := ed != null and ed.has_focus()
		var f: Font = TEMA.fonte_titulo()
		var tam := int(size.y * 0.54)
		var verde := Color("a9bd70")
		for i in N:
			var x := i * (w + gap)
			var rr := Rect2(Vector2.ZERO, Vector2(w, size.y))     # a mesma caixa em cada casa (a forma fica guardada)
			var vez := foco and i == mini(t.length(), N - 1)
			var sb: StyleBox
			if erro:
				sb = TEMA.caixa_campo("normal", {"cor_borda": Color("e2685d", 0.9), "cor_borda_base": Color("c03a30", 0.6),
					"cor_faixa": Color("e2685d")})
			elif vez:
				sb = TEMA.caixa_campo("focus")
			elif i < t.length():
				sb = TEMA.caixa_campo("normal", {"cor_borda": Color("8e989e", 0.55), "cor_faixa": Color("d0d6d9", 0.7)})
			else:
				sb = TEMA.caixa_campo("normal")
			draw_set_transform(Vector2(x, 0))
			draw_style_box(sb, rr)
			if i < t.length():
				var ts := f.get_string_size(t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam)
				var base := size.y * 0.5 + tam * 0.36
				draw_string(f, Vector2((w - ts.x) * 0.5, base), t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("eceee8"))
			elif vez and fmod(_t, 1.0) < 0.55:
				draw_rect(Rect2(rr.get_center() + Vector2(-1.5, -size.y * 0.27), Vector2(3, size.y * 0.54)), verde)
			else:
				draw_rect(Rect2(rr.get_center() + Vector2(-9, size.y * 0.2), Vector2(18, 3)), Color(1, 1, 1, 0.16))
		draw_set_transform(Vector2.ZERO)

## rodinha girando (procurando, entrando)
class Roda extends Control:
	var cor := Color(1.0, 0.79, 0.2)
	var _t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.1), 4.0, true)
		var a := _t * 5.5
		draw_arc(c, r, a, a + PI * 0.65, 24, cor, 4.0, true)

func _ready() -> void:
	layer = 21                  # por cima das telas cheias do saguão (19), como a CRIAR SALA
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP           # o saguão por trás não recebe os toques
	root.gui_input.connect(_toque_fundo)
	root.theme = TEMA.tema()                                 # o tema do jogo não atravessa a camada
	add_child(root)
	SC.saguao(lobby, false)
	SC.fundo(root, _vs)
	_cont = Control.new()
	_cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cont)
	SC.cabecalho(_cont, _vs, "SALAS", null, "team", _voltar)
	var a := TEMA.area_util(root)
	var top := TEMA.ALT_CABECALHO + 16.0
	var ph := _vs.y - 18.0 - top
	var rw := clampf(roundf(_vs.x * 0.3), 380.0, 460.0)
	_painel_lista(Vector2(a.position.x, top), Vector2(a.size.x - rw - 16.0, ph))
	_painel_lado(Vector2(a.end.x - rw, top), Vector2(rw, ph))
	_ligar_rede()
	_ler(true)
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

# ---------------- montagem ----------------

## a lista das salas, com o AO VIVO e quantas são
func _painel_lista(pos: Vector2, sz: Vector2) -> void:
	var p := SC.caixa(_cont, pos, sz)
	var x0 := 22.0
	var w := sz.x - x0 * 2.0
	# AO VIVO e quantas salas, à direita do título
	_conta = TEMA.rotulo(p, "", "corpo_forte", TXT)
	_conta.add_theme_font_size_override("font_size", 17)
	_conta.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_conta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_conta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_conta.size = Vector2(150, 34)
	_conta.position = Vector2(x0 + w - 150.0, 17)
	var pv := Panel.new()
	pv.position = Vector2(x0 + w - 150.0 - 14.0 - 118.0, 17)
	pv.size = Vector2(118, 34)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.GRAFITE_2, {"cor_topo": Color(TEMA.GRAFITE, 0.9),
		"cor_base": Color(TEMA.GRAFITE_2, 0.9), "borda": 1.0, "cor_borda": Color(VERDE, 0.45),
		"cor_borda_base": Color(VERDE, 0.18), "chanfros": [6, 6, 6, 6]}))
	p.add_child(pv)
	_vivo = Panel.new()
	_vivo.position = Vector2(13, 11)
	_vivo.size = Vector2(12, 12)
	_vivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vivo.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": VERDE, "cor_base": VERDE.darkened(0.2), "borda": 0.0,
		"filete": 0.0, "redondo": true, "chanfros": [6, 6, 6, 6], "sombra": 5.0, "cor_sombra": Color(VERDE, 0.5),
		"sombra_desloc": Vector2.ZERO}))
	pv.add_child(_vivo)
	var lv := TEMA.rotulo(pv, "", "corpo_forte", TXT)
	lv.add_theme_font_size_override("font_size", 16)
	lv.position = Vector2(33, 0)
	lv.size = Vector2(80, 34)
	lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv.text = "AO VIVO"
	DZUI.cabe(lv, 78)
	SC.titulo_secao(p, "team", "SALAS ABERTAS", Vector2(x0, 18), w - 290.0)
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.22)
	ln.position = Vector2(x0, 62)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ln)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 72)
	_scroll.size = Vector2(sz.x - 24.0, sz.y - 84.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(_scroll)
	_lw = _scroll.size.x - 16.0
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(_lw, 0)
	_lista.add_theme_constant_override("separation", 10)
	_scroll.add_child(_lista)
	# sem salas (ou ainda procurando): no meio da lista
	_vazio = Control.new()
	_vazio.position = _scroll.position
	_vazio.size = _scroll.size
	_vazio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_vazio)
	var cy := _vazio.size.y * 0.5 - 20.0
	# emblema chanfrado grande com o ícone (ou a rodinha procurando)
	var ic := Panel.new()
	ic.position = Vector2(roundf(_vazio.size.x * 0.5 - 70.0), cy - 168.0)
	ic.size = Vector2(140, 140)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": Color(TEMA.CHUMBO, 0.7), "cor_base": Color(TEMA.GRAFITE, 0.7),
		"borda": 1.0, "cor_borda": Color(VERDE, 0.4), "cor_borda_base": Color(VERDE, 0.12), "filete": 1.0,
		"cor_filete": Color(TEMA.METAL_CLARO, 0.12), "chanfros": [22, 0, 22, 0], "hachura": 9.0,
		"cor_hachura": Color(1, 1, 1, 0.025), "cantoneira": 14.0, "cantoneira_larg": 2.0, "cantoneira_dist": 6.0,
		"cantoneiras": 10, "cor_cantoneira": Color(VERDE, 0.6)}))
	_vazio.add_child(ic)
	_vazio_i = DZUI.icon(ic, "team", Vector2(32, 32), 76, Color(VERDE, 0.9))
	_roda = Roda.new()
	_roda.cor = VERDE
	_roda.position = Vector2(26, 26)
	_roda.size = Vector2(88, 88)
	ic.add_child(_roda)
	_vazio_t = TEMA.rotulo(_vazio, "", "titulo_secao", TXT)
	_vazio_t.add_theme_font_size_override("font_size", 30)
	_vazio_t.position = Vector2(20, cy - 6.0)
	_vazio_t.size = Vector2(_vazio.size.x - 40.0, 46)
	_vazio_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vazio_d = TEMA.rotulo(_vazio, "", "corpo", GREY)
	_vazio_d.position = Vector2(40, cy + 46.0)
	_vazio_d.size = Vector2(_vazio.size.x - 80.0, 52)
	_vazio_d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vazio_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

## ENTRAR COM CÓDIGO e CRIAR SALA
func _painel_lado(pos: Vector2, sz: Vector2) -> void:
	var p := SC.caixa(_cont, pos, sz)
	var x0 := 22.0
	var w := sz.x - x0 * 2.0
	SC.titulo_secao(p, "search", "ENTRAR COM CÓDIGO", Vector2(x0, 18), w)
	# texto com quebra: o texto entra depois da quebra e do tamanho (com ele antes, o tamanho mínimo guardado ainda é
	# o da linha inteira e o Label não aceita ficar mais estreito)
	var d := TEMA.rotulo(p, "", "corpo", GREY)
	d.add_theme_font_size_override("font_size", 17)
	d.position = Vector2(x0, 56)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var dica := "Digite o código da sala que seu amigo mandou."
	d.size = Vector2(_largura_igual(d, Game.t(dica), w), 44)
	d.text = dica
	DZUI.cabe_bloco(d, 44.0)
	_cod = Codigo.new()
	_cod.position = Vector2(x0, 108)
	_cod.size = Vector2(w, 66)
	p.add_child(_cod)
	_cod.mudou.connect(func(_t2: String): _cod_mudou())
	_cod.pronto.connect(func(_t2: String): _tocar_codigo())
	_cod_dica = TEMA.rotulo(p, "", "legenda", GREY)
	_cod_dica.add_theme_font_size_override("font_size", 16)
	_cod_dica.position = Vector2(x0 + 2, 180)
	_cod_dica.size = Vector2(w, 24)
	_cod_dica.clip_text = true
	_cod_dica.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_bt_cod = SC.botao(p, Vector2(x0, 214), Vector2(w, 64), _txt_entrar(), "gold", _tocar_codigo, "", "next")
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.22)
	ln.position = Vector2(x0, 302)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ln)
	SC.titulo_secao(p, "card", "CRIAR SALA", Vector2(x0, 322), w)
	# o cartão no meio e a frase embaixo, no espaço que sobra até o botão
	var by := sz.y - 22.0 - 64.0
	var y := 360.0
	var hc := clampf(by - y - 10.0 - 56.0, 56.0, 96.0)       # altura do cartão
	var tex := SC.icone_cartao()
	if tex:
		var t := TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cw := minf(w, roundf(hc * tex.get_width() / maxf(1.0, tex.get_height())))
		t.position = Vector2(x0 + (w - cw) * 0.5, y)
		t.size = Vector2(cw, hc)
		p.add_child(t)
		y += hc + 4.0
	var ct := TEMA.rotulo(p, "", "corpo", TXT)
	ct.add_theme_font_size_override("font_size", 17)
	ct.position = Vector2(x0, y)
	ct.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var frase := "Tem o Cartão Criar Sala? Crie sua sala e chame os amigos."
	var cw2 := _largura_igual(ct, Game.t(frase), w)
	ct.position.x = x0 + (w - cw2) * 0.5
	ct.size = Vector2(cw2, maxf(24.0, by - 8.0 - y))
	ct.text = frase
	DZUI.cabe_bloco(ct, ct.size.y)
	var bc := SC.botao(p, Vector2(x0, by), Vector2(w, 64), "CRIAR SALA", "gold", _tocar_criar, "", "plus")
	TEMA.brilho_corrida(bc.get_child(bc.get_child_count() - 1) as Control)
	_cod_mudou()

## largura para o texto quebrar em linhas parecidas (sem uma palavra sozinha na última linha)
func _largura_igual(l: Label, t: String, w: float) -> float:
	var f := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	if f == null or w <= 0.0:
		return w
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw <= w:
		return w
	# a menor largura que ainda dá o mesmo número de linhas da largura toda
	var alto := f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y
	var x := tw / ceilf(tw / w)
	while x < w and f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, x, fs).y > alto:
		x += 8.0
	return minf(w, x + 6.0)

# ---------------- rede ----------------

## liga na rede da lista (cria uma se não veio pronta)
func _ligar_rede() -> void:
	if not is_instance_valid(net):
		net = null
		var S = load(net_path) if ResourceLoader.exists(net_path) else null
		if S is Script and (S as Script).can_instantiate():
			var n = S.new()
			if n is Node:
				net = n
				_net_meu = true
				var pai: Node = lobby if is_instance_valid(lobby) else get_tree().root
				pai.add_child(net)
	if not is_instance_valid(net):
		_sem_rede = true
		return
	if net.get_parent() == null:
		(lobby if is_instance_valid(lobby) else get_tree().root).add_child(net)
	if net.has_signal("lista_mudou") and not net.is_connected("lista_mudou", _lista_mudou):
		net.connect("lista_mudou", _lista_mudou)
	if net.has_signal("entrou") and not net.is_connected("entrou", _entrou):
		net.connect("entrou", _entrou)
	if net.has_signal("fechou") and not net.is_connected("fechou", _fechou):
		net.connect("fechou", _fechou)
	if net.has_method("ouvir_lista"):
		net.call("ouvir_lista")

func _desligar() -> void:
	if not is_instance_valid(net):
		return
	for par in [["lista_mudou", _lista_mudou], ["entrou", _entrou], ["fechou", _fechou]]:
		if net.has_signal(String(par[0])) and net.is_connected(String(par[0]), par[1]):
			net.disconnect(String(par[0]), par[1])

## a lista fechou sem entrar em sala: para de ouvir e solta a rede (a criada aqui sai junto)
func _soltar_rede() -> void:
	if _passou or not is_instance_valid(net):
		return
	_desligar()
	if not _tent.is_empty() and net.has_method("sair"):
		net.call("sair")
	_tent = {}
	if net.has_method("parar_lista"):
		net.call("parar_lista")
	if _net_meu:
		net.queue_free()
	net = null

func _lista_mudou() -> void:
	_ler(false)

## lê as salas da rede (conferindo cada campo) e refaz a lista só quando mudou
func _ler(forcar: bool) -> void:
	var L: Array = []
	if is_instance_valid(net):
		var d = net.get("salas")
		if d is Dictionary:
			for k in (d as Dictionary).keys():
				var a = (d as Dictionary)[k]
				if a is Dictionary:
					var s := normalizar(SC.txt(k, ""), a as Dictionary)
					if not s.is_empty():
						L.append(s)
	L.sort_custom(_antes)
	var ids := {}
	var limpa: Array = []
	for s in L:
		if not ids.has(s.id):
			ids[s.id] = true
			limpa.append(s)
	_salas = limpa
	var a2 := ""
	for s in _salas:
		a2 += "%s|%s|%s|%s|%s|%d|%d|%s|%s;" % [s.id, s.nome, s.modo, s.get("map", ""), str(s.priv), s.n, s.max,
			s.dono_n, s.st]
	var procurando := _salas.is_empty() and _t < PROCURA and not _sem_rede
	a2 += "P" if procurando else ""
	if a2 == _assin and not forcar:
		return
	_assin = a2
	_montar(procurando)

## a sala do jeito que a tela usa, à prova de dados ruins (vazio: não mostra)
static func normalizar(k: String, a: Dictionary) -> Dictionary:
	var id := SC.txt(a.get("id", k), k).strip_edges().to_upper()
	if id == "":
		id = k.strip_edges().to_upper()
	if id == "" or id.length() > 12:
		return {}
	var st := SC.txt(a.get("st", "espera"), "espera").strip_edges().to_lower()
	if st == "fechada":
		return {}
	if st != "jogo":
		st = "espera"
	var modo := SC.txt(a.get("modo", "2v2"), "2v2")
	if not (modo in SC.MODOS):
		modo = "2v2"
	var mx := SC.num(a.get("max", 0), 0)
	if mx <= 0 or mx > 8:
		mx = SC.vagas_de(modo) * 2
	var n := clampi(SC.num(a.get("n", 0), 0), 0, mx)
	var nome := SC.limpar_nome(SC.txt(a.get("nome", ""), ""))
	if nome.length() > SC.NOME_MAX + 4:
		nome = nome.left(SC.NOME_MAX + 4).strip_edges()
	if nome == "":
		nome = Game.t("Sala %s") % id
	var dono := SC.limpar_nome(SC.txt(a.get("dono_n", ""), ""))
	if dono.length() > 24:
		dono = dono.left(23).strip_edges() + "…"
	return {"id": id, "nome": nome, "modo": modo, "map": SC.mapa_ok(a.get("map", "")),
		"priv": SC.sim(a.get("priv", false)), "n": n, "max": mx, "dono_n": dono, "st": st}

## em espera antes de em jogo; com vaga antes de cheia; mais gente primeiro; depois o nome
func _antes(a: Dictionary, b: Dictionary) -> bool:
	var ja: bool = a.st == "jogo"
	var jb: bool = b.st == "jogo"
	if ja != jb:
		return jb
	var ca: bool = int(a.n) >= int(a.max)
	var cb: bool = int(b.n) >= int(b.max)
	if ca != cb:
		return cb
	if int(a.n) != int(b.n):
		return int(a.n) > int(b.n)
	return String(a.nome).naturalnocasecmp_to(String(b.nome)) < 0

func _achar(id: String) -> Dictionary:
	for s in _salas:
		if String(s.id) == id:
			return s
	return {}

# ---------------- lista ----------------

func _montar(procurando: bool) -> void:
	var rolagem := _scroll.scroll_vertical
	_piscas.clear()
	for c in _lista.get_children():
		_lista.remove_child(c)
		c.queue_free()
	for s in _salas:
		_linha(s)
	var n := _salas.size()
	if n == 0:
		# procurando ou sem internet ainda não dá para dizer que não tem nenhuma
		_conta.text = "" if (procurando or _sem_rede) else Game.t("NENHUMA SALA")
	elif n == 1:
		_conta.text = Game.t("1 SALA")
	else:
		_conta.text = Game.t("%d SALAS") % n
	_vazio.visible = n == 0
	_roda.visible = procurando
	_vazio_i.visible = not procurando
	if procurando:
		_vazio_t.text = "Procurando salas…"
		_vazio_d.text = "As salas abertas aparecem aqui na hora."
	elif _sem_rede:
		_vazio_t.text = "Não deu para buscar as salas agora"
		_vazio_d.text = "Confira a internet e abra a lista de novo."
	else:
		_vazio_t.text = "Nenhuma sala aberta agora"
		_vazio_d.text = "Crie a sua com o Cartão Criar Sala ou entre com o código de um amigo. A lista atualiza sozinha."
	DZUI.cabe(_vazio_t, _vazio_t.size.x)
	# a explicação quebra em linhas parecidas, no meio
	var wd := _vazio.size.x - 80.0
	var bw := _largura_igual(_vazio_d, Game.t(_vazio_d.text), wd)
	_vazio_d.position.x = 40.0 + (wd - bw) * 0.5
	_vazio_d.size.x = bw
	_scroll.set_deferred("scroll_vertical", rolagem)

## uma sala: o modo, o nome (com o cadeado da privada), o dono, os jogadores e ENTRAR / EM JOGO / CHEIA
func _linha(s: Dictionary) -> void:
	var w := _lw
	var id := String(s.id)
	var jogo: bool = s.st == "jogo"
	var cheia: bool = int(s.n) >= int(s.max)
	var livre := not jogo and not cheia
	var r := Panel.new()
	r.custom_minimum_size = Vector2(w, ROW_H)
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_theme_stylebox_override("panel", _caixa_linha(livre, jogo))
	_lista.add_child(r)
	# a faixa da esquerda: verde com vaga, vermelha em jogo, cinza cheia
	var fx := ColorRect.new()
	fx.color = VERDE if livre else (RED if jogo else Color(TEMA.METAL, 0.6))
	fx.position = Vector2(0, 14)
	fx.size = Vector2(4, ROW_H - 28.0)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(fx)
	# modo e mapa: placa oliva chanfrada (o modo grande; o mapa embaixo, em letra pequena)
	var bd := Panel.new()
	bd.position = Vector2(18, 12)
	bd.size = Vector2(100, 72)
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bd.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": Color("3a4527"), "cor_base": Color("232a19"), "borda": 1.0,
		"cor_borda": Color(VERDE, 0.5), "cor_borda_base": Color(VERDE, 0.18), "filete": 1.0,
		"cor_filete": Color(1, 1, 0.9, 0.14), "chanfros": [10, 0, 10, 0]}))
	r.add_child(bd)
	var ml := TEMA.rotulo(bd, "", "titulo_secao", TXT)
	ml.add_theme_font_size_override("font_size", 32)
	ml.text = String(Game.TEAM_N.get(s.modo, s.modo))
	ml.size = Vector2(100, 50)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(ml, 88)
	var mp := TEMA.rotulo(bd, "", "corpo_forte", Color(TXT, 0.8))
	mp.add_theme_font_size_override("font_size", 14)
	mp.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED       # o nome do mapa já vem traduzido (Game.t)
	mp.position = Vector2(5, 46)
	mp.size = Vector2(90, 20)                # antes do texto: o nome comprido não alarga o rótulo (fica no meio)
	mp.text = Game.t(String(s.get("map", "")))
	mp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(mp, 88, 0.8)
	# direita: ação (150) e jogadores (150)
	var ax := w - 16.0 - 150.0
	var px := ax - 22.0 - 140.0
	# nome e cadeado
	var x0 := 134.0
	var nw := px - x0 - 18.0
	var priv := bool(s.priv)
	var nl := TEMA.rotulo(r, "", "titulo_secao", TXT if not jogo else Color("c9cec8"))
	nl.add_theme_font_size_override("font_size", 29)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nl.position = Vector2(x0, 11)
	nl.text = String(s.nome)
	var lockw := 34.0 if priv else 0.0
	DZUI.cabe(nl, nw - lockw, 0.8)
	if priv:
		var lx := x0 + minf(DZUI.largura(nl), nw - lockw) + 10.0
		DZUI.icon(r, "lock", Vector2(lx, 19), 24, GREY)
	# dono e o tipo da sala
	DZUI.icon(r, "user", Vector2(x0, 59), 20, GREY)
	var dn := String(s.dono_n)
	var dl := TEMA.rotulo(r, "", "corpo_medio", GREY)
	dl.add_theme_font_size_override("font_size", 17)
	dl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	dl.position = Vector2(x0 + 27, 56)
	dl.text = dn if dn != "" else "—"
	var ct := Color("d0d6d9") if priv else VERDE       # privada: metal (o âmbar fica só nas ações)
	var tl := TEMA.rotulo(r, "", "corpo_forte", ct)
	tl.add_theme_font_size_override("font_size", 14)
	tl.text = "PRIVADA" if priv else "PÚBLICA"
	var tw := DZUI.largura(tl)
	DZUI.cabe(dl, maxf(40.0, nw - 27.0 - tw - 34.0))
	var dlw := minf(DZUI.largura(dl), maxf(40.0, nw - 27.0 - tw - 34.0))
	var tg := Panel.new()
	tg.position = Vector2(x0 + 27.0 + dlw + 12.0, 56)
	tg.size = Vector2(tw + 18.0, 25)
	tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tg.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.GRAFITE, {"cor_topo": Color(TEMA.GRAFITE, 0.85),
		"cor_base": Color(TEMA.GRAFITE, 0.85), "borda": 1.0, "cor_borda": Color(ct, 0.55), "cor_borda_base": Color(ct, 0.3),
		"chanfros": [5, 5, 5, 5]}))
	r.add_child(tg)
	tl.reparent(tg, false)
	tl.position = Vector2(9, 0)
	tl.size = Vector2(tw + 2, 25)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# jogadores: n/max e as vagas
	DZUI.icon(r, "team", Vector2(px, 15), 28, VERDE if livre else GREY)
	var jl := TEMA.rotulo(r, "", "titulo_secao", TXT if livre else GREY)
	jl.add_theme_font_size_override("font_size", 32)
	jl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	jl.position = Vector2(px + 36, 7)
	jl.text = "%d/%d" % [int(s.n), int(s.max)]
	var mx := int(s.max)
	var pg := 4.0
	var pw := (140.0 - pg * (mx - 1)) / maxf(1.0, mx)
	for i in mx:
		var pip := ColorRect.new()
		var ocupada := i < int(s.n)
		pip.color = (VERDE if livre else Color(TEMA.METAL, 0.8)) if ocupada else Color(TEMA.METAL, 0.2)
		pip.position = Vector2(px + i * (pw + pg), 62)
		pip.size = Vector2(pw, 9)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(pip)
	# ação
	if jogo:
		var pl := Panel.new()
		pl.position = Vector2(ax, 24)
		pl.size = Vector2(150, 48)
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pl.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.VERMELHO_ESC, {"cor_topo": Color("3a1d1a", 0.95),
			"cor_base": Color("241312", 0.95), "borda": 1.0, "cor_borda": Color(RED, 0.8), "cor_borda_base": Color(RED, 0.4),
			"chanfros": [8, 0, 8, 0]}))
		r.add_child(pl)
		var dot := Panel.new()
		dot.position = Vector2(18, 18)
		dot.size = Vector2(12, 12)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": ERRO, "cor_base": RED, "borda": 0.0, "filete": 0.0,
			"redondo": true, "chanfros": [6, 6, 6, 6]}))
		pl.add_child(dot)
		_piscas.append(dot)
		var el := TEMA.rotulo(pl, "", "botao", Color("f2c4bf"))
		el.add_theme_font_size_override("font_size", 24)
		el.position = Vector2(38, 0)
		el.text = "EM JOGO"
		el.size = Vector2(104, 48)
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(el, 104)
	elif cheia:
		var pc := Panel.new()
		pc.position = Vector2(ax, 24)
		pc.size = Vector2(150, 48)
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.GRAFITE, {"cor_topo": Color(TEMA.GRAFITE_2, 0.9),
			"cor_base": Color(TEMA.GRAFITE, 0.9), "borda": 1.0, "cor_borda": Color(TEMA.METAL, 0.4),
			"cor_borda_base": Color(TEMA.METAL, 0.15), "chanfros": [8, 0, 8, 0]}))
		r.add_child(pc)
		var cl := TEMA.rotulo(pc, "", "botao", GREY)
		cl.add_theme_font_size_override("font_size", 24)
		cl.text = "CHEIA"
		cl.size = Vector2(150, 48)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(cl, 130)
	else:
		var be := _mini_botao(r, Vector2(ax, 18), Vector2(150, 60), _txt_entrar())
		be.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not livre:
		r.modulate = Color(1, 1, 1, 0.84)
	var h := DZUI.hit(r, func(): _tocar_sala(id), "")
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.button_down.connect(func():
		if is_instance_valid(r):
			r.self_modulate = Color(1.35, 1.3, 1.2))
	h.button_up.connect(func():
		if is_instance_valid(r):
			r.self_modulate = Color.WHITE)

## caixa de uma linha da lista: painel do TEMA; com vaga mais clara, em jogo ou cheia mais apagada
func _caixa_linha(livre: bool, jogo: bool) -> StyleBox:
	if livre:
		return TEMA.caixa_painel("elevado", {"chanfros": [12, 0, 12, 0], "sombra": 6.0, "riscos": 0})
	return TEMA.caixa_painel("escuro", {"chanfros": [12, 0, 12, 0], "sombra": 0.0, "riscos": 0,
		"cor_borda": Color(RED if jogo else TEMA.METAL, 0.3)})

## botão verde pequeno (entrar: o âmbar fica só para o CRIAR SALA e o ENTRAR do código), só o visual (a linha
## inteira é o toque)
## "ENTRAR" da sala: a chave "ENTRAR" é a do login (SIGN IN, CONNEXION...); aqui é JOIN, REJOINDRE, KATIL...
static func _txt_entrar() -> String:
	var r := Game.t("ENTRAR NA SALA")
	return "ENTRAR" if r == "ENTRAR NA SALA" else r

func _mini_botao(pai: Control, pos: Vector2, sz: Vector2, texto: String) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.add_theme_stylebox_override("panel", TEMA.caixa_botao("verde", "normal", {"sombra": 4.0}))
	pai.add_child(b)
	var l := TEMA.rotulo(b, "", "botao_principal", TXT)
	l.add_theme_font_size_override("font_size", 26)
	l.text = texto
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, sz.x - 30.0)
	return b

# ---------------- entrar ----------------

## tocou numa sala da lista
func _tocar_sala(id: String) -> void:
	if _fechando or _passou or not _tent.is_empty():
		return
	var s := _achar(id)
	if s.is_empty():
		DZUI.som("negado")
		Nuvem.aviso(self, "Sala não encontrada")
		return
	if s.st == "jogo":
		DZUI.som("negado")
		Nuvem.aviso(self, "Partida já começou")
		return
	if int(s.n) >= int(s.max):
		DZUI.som("negado")
		Nuvem.aviso(self, "Sala cheia")
		return
	if not SC.mapa_pronto(self, lobby, String(s.get("map", ""))):
		return                                   # Arenas da Ilha sem o mapa da ilha no celular: não entra
	if bool(s.priv):
		DZUI.som("abrir")
		_janela(s)
		return
	DZUI.som("confirmar")
	_entrar(s, "")

## ENTRAR do código: a sala da lista (se estiver nela) ou pede para entrar direto
func _tocar_codigo() -> void:
	if _fechando or _passou or not _tent.is_empty():
		return
	var c := _cod.texto()
	if c.length() != COD_N:
		DZUI.som("negado")
		_cod.erro = true
		_cod.queue_redraw()
		_cod_marca("O código tem 6 letras e números.", true)
		return
	_soltar_teclado()
	var s := _achar(c)
	if not s.is_empty():
		_tocar_sala(c)
		return
	DZUI.som("confirmar")
	_entrar({"id": c, "nome": Game.t("Sala %s") % c, "modo": "", "priv": false, "n": 0, "max": 0, "dono_n": "", "st": "espera",
		"codigo": true}, "")

func _cod_mudou() -> void:
	var n := _cod.texto().length()
	_cod_marca("Peça o código para o dono da sala." if n == 0 else ("%d/%d" % [n, COD_N]), false)
	if is_instance_valid(_bt_cod):
		SC.estilo_botao(_bt_cod, "gold" if n == COD_N else "gold_off")     # incompleto: apagado (o toque avisa)

func _cod_marca(t: String, erro: bool) -> void:
	_cod_dica.text = t
	_cod_dica.add_theme_color_override("font_color", ERRO if erro else GREY)

## pede para entrar e espera a resposta (no máximo 6 s)
func _entrar(s: Dictionary, senha: String) -> void:
	if not is_instance_valid(net) or not net.has_method("entrar"):
		DZUI.som("negado")
		Nuvem.aviso(self, "Não deu para entrar na sala. Confira a internet.")
		return
	_tent = s.duplicate()
	_tent["senha"] = senha
	_espera_t = ESPERA_MAX
	if is_instance_valid(_jan):
		_jan_esperando(true)
	else:
		_mostrar_carreg(s)
	net.call("entrar", String(s.id), senha)

## resposta da rede: ok abre a sala de espera; não: o motivo
func _entrou(ok = false, motivo = "") -> void:
	if _passou or _fechando:
		return
	var deu := SC.sim(ok)
	if _tent.is_empty():
		# resposta atrasada de quem já desistiu (6 s ou CANCELAR): sai para não ficar preso na sala
		if deu and is_instance_valid(net):
			if net.has_method("sair"):
				net.call("sair")
			if net.has_method("ouvir_lista"):
				net.call("ouvir_lista")
		return
	if deu:
		_entrou_ok()
		return
	var m := SC.txt(motivo, "").strip_edges().to_lower()
	var s := _tent
	_tent = {}
	_tirar_carreg()
	if m == "senha" and String(s.get("senha", "")) == "" and not is_instance_valid(_jan):
		# entrou pelo código numa sala privada: agora pede a senha
		DZUI.som("abrir")
		s["priv"] = true
		_janela(s)
		return
	DZUI.som("negado")
	if is_instance_valid(_jan):
		_jan_esperando(false)
		if m == "senha":
			_jan_marca("Senha errada", true)
			_jan_ed.text = ""
			_jan_ed.grab_focus()
			return
		_fechar_janela()
	Nuvem.aviso(self, motivo_texto(m))
	_ler(true)

## a sala fechou enquanto tentava entrar (ou a internet caiu)
func _fechou(motivo = "") -> void:
	if _passou or _fechando or _tent.is_empty():
		return
	var m := SC.txt(motivo, "")
	_tent = {}
	_tirar_carreg()
	if is_instance_valid(_jan):
		_jan_esperando(false)
		_fechar_janela()
	DZUI.som("negado")
	Nuvem.aviso(self, motivo_texto(m))
	if is_instance_valid(net) and net.has_method("ouvir_lista"):
		net.call("ouvir_lista")

## o motivo da rede em texto de tela
static func motivo_texto(m: String) -> String:
	match m:
		"senha":
			return "Senha errada"
		"cheia":
			return "Sala cheia"
		"jogo":
			return "Partida já começou"
		"fechada", "dono_saiu":
			return "Essa sala foi fechada"
		"expulso":
			return "Você foi expulso dessa sala"
		"sem_rede":
			return "Sem conexão com a internet"
		"", "tempo", "nao", "não":
			return "Sala não encontrada"
	return "Não deu para entrar na sala"

## entrou: a mesma rede vai para a sala de espera e a lista fecha
func _entrou_ok() -> void:
	var n := net
	if not is_instance_valid(n):
		_tent = {}
		_tirar_carreg()
		return
	_passou = true
	_tent = {}
	_desligar()
	if n.has_method("parar_lista"):
		n.call("parar_lista")
	var pai: Node = lobby if is_instance_valid(lobby) else get_tree().root
	if n.get_parent() == null:
		pai.add_child(n)
	elif is_ancestor_of(n):
		n.reparent(pai)          # só a rede de teste colocada dentro desta tela
	else:
		pai = n.get_parent()
	var esp := SC.abrir_espera(pai, espera_path, n, lobby, ao_comecar, pode_pronto, pode_iniciar)
	if esp == null:
		# sem a sala de espera não dá para ficar na sala: sai e continua na lista
		_passou = false
		if n.has_method("sair"):
			n.call("sair")
		_ligar_rede()
		_tirar_carreg()
		_fechar_janela()
		DZUI.som("negado")
		Nuvem.aviso(self, "Não deu para abrir a sala de espera. Tente de novo.")
		return
	_net_meu = false
	net = null
	entrou_sala.emit(n, esp)
	_fechar(false)

# ---------------- "entrando" e a janelinha da senha ----------------

func _mostrar_carreg(s: Dictionary) -> void:
	_tirar_carreg()
	_carreg = Control.new()
	_carreg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_carreg.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_carreg)
	var dim := ColorRect.new()
	dim.color = TEMA.VEU
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carreg.add_child(dim)
	var bw := 540.0
	var bh := 176.0
	var b := Panel.new()
	b.position = Vector2(roundf((_vs.x - bw) * 0.5), roundf((_vs.y - bh) * 0.5))
	b.size = Vector2(bw, bh)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", TEMA.caixa_janela())
	_carreg.add_child(b)
	var rd := Roda.new()
	rd.cor = TEMA.VERDE_CLARO
	rd.position = Vector2(32, 46)
	rd.size = Vector2(84, 84)
	b.add_child(rd)
	var t := TEMA.rotulo(b, "", "titulo_secao", TXT)
	t.add_theme_font_size_override("font_size", 32)
	t.position = Vector2(140, 42)
	t.text = "ENTRANDO NA SALA…" if not s.has("codigo") else "PROCURANDO A SALA…"
	DZUI.cabe(t, bw - 168.0)
	var nl := TEMA.rotulo(b, "", "corpo_forte", GREY)
	nl.add_theme_font_size_override("font_size", 22)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nl.position = Vector2(142, 94)
	nl.text = String(s.get("nome", ""))
	DZUI.cabe(nl, bw - 172.0)
	_carreg.modulate.a = 0.0
	_carreg.create_tween().tween_property(_carreg, "modulate:a", 1.0, 0.12)

func _tirar_carreg() -> void:
	if is_instance_valid(_carreg):
		_carreg.queue_free()
	_carreg = null

## janelinha da senha da sala privada
func _janela(s: Dictionary) -> void:
	_fechar_janela()
	_jan_sala = s
	_jan = Control.new()
	_jan.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jan.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_jan)
	var dim := ColorRect.new()
	dim.color = TEMA.VEU
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_toque_fundo)
	_jan.add_child(dim)
	var bw := minf(640.0, _vs.x - 48.0)
	var bh := 384.0
	_jan_y0 = roundf((_vs.y - bh) * 0.5)
	_jan_box = Panel.new()
	_jan_box.position = Vector2(roundf((_vs.x - bw) * 0.5), _jan_y0)
	_jan_box.size = Vector2(bw, bh)
	_jan_box.pivot_offset = _jan_box.size * 0.5
	_jan_box.add_theme_stylebox_override("panel", TEMA.caixa_janela())
	_jan.add_child(_jan_box)
	var x0 := 30.0
	var w := bw - x0 * 2.0
	DZUI.icon(_jan_box, "lock", Vector2(x0, 27), 34, VERDE)
	var t := TEMA.rotulo(_jan_box, "", "titulo_tela", TXT)
	t.add_theme_font_size_override("font_size", 38)
	t.position = Vector2(x0 + 48, 14)
	t.text = "SALA PRIVADA"
	DZUI.cabe(t, w - 48.0)
	# o modo e o nome da sala
	var x := x0
	var modo := String(s.get("modo", ""))
	if modo in SC.MODOS:
		var ch := Panel.new()
		ch.position = Vector2(x, 80)
		ch.size = Vector2(76, 34)
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch.add_theme_stylebox_override("panel", TEMA.caixa({"cor_topo": Color("3a4527"), "cor_base": Color("232a19"),
			"borda": 1.0, "cor_borda": Color(VERDE, 0.5), "cor_borda_base": Color(VERDE, 0.18), "filete": 0.0,
			"chanfros": [6, 0, 6, 0]}))
		_jan_box.add_child(ch)
		var cl := TEMA.rotulo(ch, "", "botao", TXT)
		cl.text = String(Game.TEAM_N.get(modo, modo))
		cl.size = ch.size
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		x += 90.0
	# o mapa da sala, à direita (a sala que veio pelo código, fora da lista, ainda não tem)
	var mw := 0.0
	var mapa := String(s.get("map", ""))
	if mapa != "":
		var mpl := TEMA.rotulo(_jan_box, "", "corpo_medio", GREY)
		mpl.add_theme_font_size_override("font_size", 18)
		mpl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # o nome do mapa já vem traduzido (Game.t)
		mpl.text = Game.t(mapa)
		mpl.position.y = 85
		DZUI.cabe(mpl, 190.0)
		var mpw := minf(DZUI.largura(mpl), 190.0)
		mpl.position.x = x0 + w - mpw
		DZUI.icon(_jan_box, "map", Vector2(x0 + w - mpw - 26.0, 86), 20, GREY)
		mw = mpw + 26.0 + 16.0
	var nl := TEMA.rotulo(_jan_box, "", "corpo_forte", TXT)
	nl.add_theme_font_size_override("font_size", 24)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nl.position = Vector2(x, 81)
	nl.text = String(s.get("nome", ""))
	DZUI.cabe(nl, x0 + w - x - mw)
	var d := TEMA.rotulo(_jan_box, "", "corpo", GREY)
	d.position = Vector2(x0, 128)
	d.text = "Digite a senha da sala (4 a 8 números)."
	DZUI.cabe(d, w)
	_jan_ed = SC.campo(_jan_box, Vector2(x0, 160), Vector2(w, 66), "Senha", 32)
	_jan_ed.max_length = SC.SENHA_MAX
	_jan_ed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_jan_ed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_jan_ed.text_changed.connect(func(_t2: String): _jan_mudou())
	_jan_ed.text_submitted.connect(func(_t2: String): _jan_ok())
	_jan_erro = TEMA.rotulo(_jan_box, "", "corpo_medio", ERRO)
	_jan_erro.add_theme_font_size_override("font_size", 17)
	_jan_erro.position = Vector2(x0 + 2, 232)
	_jan_erro.size = Vector2(w - 40.0, 24)
	_jan_erro.clip_text = true
	_jan_roda = Roda.new()
	_jan_roda.cor = VERDE
	_jan_roda.position = Vector2(x0 + w - 28.0, 230)
	_jan_roda.size = Vector2(28, 28)
	_jan_roda.visible = false
	_jan_box.add_child(_jan_roda)
	var by := bh - 26.0 - 66.0
	var w1 := roundf((w - 18.0) * 0.42)
	_jan_bt = [SC.botao(_jan_box, Vector2(x0, by), Vector2(w1, 66), "CANCELAR", "dark", _cancelar_janela, "fechar", "close"),
		SC.botao(_jan_box, Vector2(x0 + w1 + 18.0, by), Vector2(w - w1 - 18.0, 66), _txt_entrar(), "gold", _jan_ok, "", "next")]
	_jan_box.scale = Vector2.ONE * 0.94
	_jan.modulate.a = 0.0
	var tw := _jan.create_tween().set_parallel()
	tw.tween_property(_jan, "modulate:a", 1.0, 0.14)
	tw.tween_property(_jan_box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_jan_ed.grab_focus.call_deferred()

func _jan_mudou() -> void:
	var t := _jan_ed.text
	var s := SC.so_numeros(t, SC.SENHA_MAX)
	if s != t:
		_jan_ed.text = s
		_jan_ed.caret_column = s.length()
	if _tent.is_empty():
		_jan_marca("", false)

func _jan_marca(t: String, erro: bool) -> void:
	if not is_instance_valid(_jan_erro):
		return
	_jan_erro.text = t
	_jan_erro.add_theme_color_override("font_color", ERRO if erro else GREY)
	if is_instance_valid(_jan_ed):
		SC.marca_campo(_jan_ed, erro)

func _jan_ok() -> void:
	if not is_instance_valid(_jan) or not _tent.is_empty():
		return
	var senha := SC.so_numeros(_jan_ed.text, SC.SENHA_MAX)
	if senha.length() < SC.SENHA_MIN:
		DZUI.som("negado")
		_jan_marca("A senha tem de 4 a 8 números.", true)
		return
	DZUI.som("confirmar")
	_soltar_teclado()
	_entrar(_jan_sala, senha)

## esperando a resposta do dono: a rodinha e os botões apagados (CANCELAR continua valendo)
func _jan_esperando(on: bool) -> void:
	if not is_instance_valid(_jan):
		return
	_jan_roda.visible = on
	if on:
		_jan_marca("Entrando na sala…", false)
	elif _jan_erro.text == Game.t("Entrando na sala…") or _jan_erro.text == "Entrando na sala…":
		_jan_marca("", false)
	if _jan_bt.size() > 1 and is_instance_valid(_jan_bt[1]):
		(_jan_bt[1] as Control).modulate.a = 0.5 if on else 1.0
	_jan_ed.editable = not on

func _cancelar_janela() -> void:
	if not _tent.is_empty():
		# desistiu de esperar a resposta
		_tent = {}
		if is_instance_valid(net):
			if net.has_method("sair"):
				net.call("sair")
			if net.has_method("ouvir_lista"):
				net.call("ouvir_lista")
	_fechar_janela()

func _fechar_janela() -> void:
	if is_instance_valid(_jan):
		_soltar_teclado()
		_jan.queue_free()
	_jan = null
	_jan_ed = null
	_jan_erro = null
	_jan_bt = []

# ---------------- botões e teclado ----------------

## CRIAR SALA: o saguão abre a tela CRIAR SALA (ele confere o cartão); sem saguão, o aviso do cartão
func _tocar_criar() -> void:
	if _fechando or not _tent.is_empty():
		return
	if is_instance_valid(lobby) and lobby.has_method("_criar_sala"):
		# o saguão confere o cartão (sem ele, pergunta se quer ir à LOJA e a lista fica aberta embaixo)
		var antes := _telas_criar()
		lobby.call("_criar_sala")
		if _telas_criar() > antes:
			DZUI.som("abrir")
			_fechar(false)      # a CRIAR SALA abriu por cima e esconde o saguão
		return
	DZUI.som("negado")
	Nuvem.aviso(self, "Use o Cartão Criar Sala no Inventário")

## quantas telas CRIAR SALA estão abertas (no saguão ou na raiz)
func _telas_criar() -> int:
	var n := 0
	for pai in [lobby, get_tree().root if is_inside_tree() else null]:
		if not is_instance_valid(pai):
			continue
		for c in (pai as Node).get_children():
			var sc = c.get_script()
			if sc is Script and String((sc as Script).resource_path).get_file() == "sala_criar.gd":
				n += 1
	return n

func _voltar() -> void:
	if is_instance_valid(_jan):
		_cancelar_janela()
		return
	_fechar(true)

## fecha; restaurar = false quando a sala de espera tomou o lugar
func _fechar(restaurar: bool) -> void:
	if _fechando:
		return
	_fechando = true
	if _tem_teclado:
		DisplayServer.virtual_keyboard_hide()
	_soltar_rede()
	if restaurar:
		SC.saguao(lobby, true)
	queue_free()

func _exit_tree() -> void:
	_soltar_rede()

func _soltar_teclado() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()
	if _tem_teclado:
		DisplayServer.virtual_keyboard_hide()

func _toque_fundo(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		_soltar_teclado()

func _process(dt: float) -> void:
	_t += dt
	if is_instance_valid(_vivo):
		_vivo.modulate.a = 0.45 + 0.55 * absf(sin(_t * 3.0))
	# EM JOGO pisca
	for p in _piscas:
		if is_instance_valid(p):
			(p as Control).modulate.a = 0.35 + 0.65 * absf(sin(_t * 3.4))
	# a lista também é lida a cada segundo (a rede pode mudar sem avisar) e o "Procurando" vira "Nenhuma sala"
	_ler_t -= dt
	if _ler_t <= 0.0:
		_ler_t = 1.0
		_ler(false)
	# 6 s sem resposta do dono
	if not _tent.is_empty():
		_espera_t -= dt
		if _espera_t <= 0.0:
			_tent = {}
			if is_instance_valid(net):
				if net.has_method("sair"):
					net.call("sair")
				if net.has_method("ouvir_lista"):
					net.call("ouvir_lista")
			_tirar_carreg()
			if is_instance_valid(_jan):
				_jan_esperando(false)
				_fechar_janela()
			DZUI.som("negado")
			Nuvem.aviso(self, "Sala não encontrada")
	_teclado(dt)

## teclado do celular aberto: a janelinha (ou a tela) sobe para o campo e os botões ficarem à vista
func _teclado(dt: float) -> void:
	var kh := teclado_teste
	if _tem_teclado:
		kh = maxf(kh, float(DisplayServer.virtual_keyboard_get_height()))
	var ws := Vector2(DisplayServer.window_get_size())
	var khv := kh * _vs.y / maxf(1.0, ws.y)
	var f := get_viewport().gui_get_focus_owner()
	var k := minf(1.0, dt * 12.0)
	if is_instance_valid(_jan_box):
		var alvo := _jan_y0
		if khv > 0.0 and f is LineEdit and _jan_box.is_ancestor_of(f):
			alvo = clampf(_vs.y - khv - 10.0 - _jan_box.size.y, 6.0, _jan_y0)
		_jan_box.position.y = lerpf(_jan_box.position.y, alvo, k)
	if _cont:
		var alvo2 := 0.0
		if khv > 0.0 and f is LineEdit and _cont.is_ancestor_of(f) and is_instance_valid(_bt_cod):
			var fim := _bt_cod.get_global_rect().end.y - _cont.position.y + 10.0
			alvo2 = minf(0.0, _vs.y - khv - 10.0 - fim)
		_cont.position.y = lerpf(_cont.position.y, alvo2, k)
