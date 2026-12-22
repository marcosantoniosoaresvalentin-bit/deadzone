## SALAS (tela cheia por cima do saguão; botão SALAS ao lado do quadro do modo): as salas abertas, ao vivo.
##  - esquerda: a lista (sala_net.gd no modo lista: ouvir_lista + sinal lista_mudou). Cada linha: o modo, o nome, o
##    cadeado da privada, o dono, os jogadores n/max e ENTRAR (EM JOGO e CHEIA não entram). Sem salas: a mensagem
##    e a dica de como criar ou entrar com o código;
##  - direita: ENTRAR COM CÓDIGO (as 6 letras e números que o amigo mandou) e CRIAR SALA (lobby._criar_sala).
## Tocar numa sala privada abre a janelinha da senha. Entrar: espera o sinal entrou da rede; deu certo abre a SALA DE
## ESPERA com a mesma rede e fecha a lista; não deu mostra o motivo; 6 s sem resposta: "Sala não encontrada".
## A rede nasce filha do saguão (ou da raiz) e não muda de pai: tirar da árvore derrubaria a conexão (mqtt.gd fecha
## em _exit_tree). Testes: net (a rede falsa já pronta), net_path, espera_path e teclado_teste.
extends CanvasLayer

signal entrou_sala(net: Node, espera: Node)

const SC := preload("res://scripts/sala_criar.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const GOLD := Color(1.0, 0.79, 0.2)
const RED := Color(0.86, 0.12, 0.12)
const GREY := Color(0.66, 0.69, 0.74)
const TXT := Color(0.88, 0.9, 0.93)
const ERRO := Color(1.0, 0.45, 0.4)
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
		var f: Font = Game.font_title
		var tam := int(size.y * 0.54)
		for i in N:
			var r := Rect2(Vector2(i * (w + gap), 0), Vector2(w, size.y))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.015, 0.02, 0.03, 0.96)
			var vez := foco and i == mini(t.length(), N - 1)
			if erro:
				sb.border_color = Color(1.0, 0.45, 0.4)
			elif vez:
				sb.border_color = Color("ffc933")
			else:
				sb.border_color = Color(1, 1, 1, 0.42) if i < t.length() else Color(1, 1, 1, 0.2)
			sb.set_border_width_all(3 if vez else 2)
			sb.set_corner_radius_all(8)
			draw_style_box(sb, r)
			if i < t.length():
				var ts := f.get_string_size(t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam)
				var base := r.position.y + size.y * 0.5 + tam * 0.36
				draw_string(f, Vector2(r.position.x + (w - ts.x) * 0.5, base), t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)
			elif vez and fmod(_t, 1.0) < 0.55:
				draw_rect(Rect2(r.get_center() + Vector2(-1.5, -size.y * 0.27), Vector2(3, size.y * 0.54)), Color("ffc933"))
			else:
				draw_rect(Rect2(r.get_center() + Vector2(-9, size.y * 0.2), Vector2(18, 3)), Color(1, 1, 1, 0.16))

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
	add_child(root)
	SC.saguao(lobby, false)
	SC.fundo(root, _vs)
	_cont = Control.new()
	_cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cont)
	SC.cabecalho(_cont, _vs, "SALAS", null, "team", _voltar)
	var M := 24.0
	var top := 92.0
	var ph := _vs.y - M - top
	var rw := clampf(roundf(_vs.x * 0.3), 380.0, 460.0)
	_painel_lista(Vector2(M, top), Vector2(_vs.x - M * 2.0 - rw - 20.0, ph))
	_painel_lado(Vector2(_vs.x - M - rw, top), Vector2(rw, ph))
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
	_conta = DZUI.label(p, "", Vector2.ZERO, 17, GREY, false, true)
	_conta.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_conta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_conta.size = Vector2(150, 24)
	_conta.position = Vector2(x0 + w - 150.0, 23)
	var pv := DZUI.panel(p, Vector2(x0 + w - 150.0 - 14.0 - 112.0, 18), Vector2(112, 32), Color(0.86, 0.12, 0.12, 0.16), 16,
		Color(0.86, 0.12, 0.12, 0.6))
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vivo = DZUI.panel(pv, Vector2(14, 10), Vector2(12, 12), Color(1.0, 0.3, 0.25), 6, Color(0, 0, 0, 0))
	_vivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lv := DZUI.label(pv, "AO VIVO", Vector2(34, 4), 17, Color(1, 0.86, 0.84), false, true)
	DZUI.cabe(lv, 70)
	SC.titulo_secao(p, "team", "SALAS ABERTAS", Vector2(x0, 18), w - 290.0)
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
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
	var cy := _vazio.size.y * 0.5 - 40.0
	var ic := DZUI.panel(_vazio, Vector2(_vazio.size.x * 0.5 - 46.0, cy - 118.0), Vector2(92, 92), Color(1, 1, 1, 0.04), 46,
		Color(1.0, 0.79, 0.2, 0.35))
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vazio_i = DZUI.icon(ic, "team", Vector2(22, 22), 48, Color(1.0, 0.79, 0.2, 0.85))
	_roda = Roda.new()
	_roda.position = Vector2(4, 4)
	_roda.size = Vector2(84, 84)
	ic.add_child(_roda)
	_vazio_t = DZUI.label(_vazio, "", Vector2(20, cy - 6.0), 32, Color.WHITE, true)
	_vazio_t.size = Vector2(_vazio.size.x - 40.0, 46)
	_vazio_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vazio_d = DZUI.label(_vazio, "", Vector2(40, cy + 48.0), 18, GREY, false, true)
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
	var d := DZUI.label(p, "", Vector2(x0, 56), 17, GREY, false, true)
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
	_cod_dica = DZUI.label(p, "", Vector2(x0 + 2, 180), 16, GREY, false, true)
	_cod_dica.size = Vector2(w, 24)
	_cod_dica.clip_text = true
	_cod_dica.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_bt_cod = SC.botao(p, Vector2(x0, 214), Vector2(w, 64), _txt_entrar(), "gold", _tocar_codigo, "", "next")
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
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
	var ct := DZUI.label(p, "", Vector2(x0, y), 17, TXT, false, true)
	ct.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var frase := "Tem o Cartão Criar Sala? Crie sua sala e chame os amigos."
	var cw2 := _largura_igual(ct, Game.t(frase), w)
	ct.position.x = x0 + (w - cw2) * 0.5
	ct.size = Vector2(cw2, maxf(24.0, by - 8.0 - y))
	ct.text = frase
	DZUI.cabe_bloco(ct, ct.size.y)
	SC.botao(p, Vector2(x0, by), Vector2(w, 64), "CRIAR SALA", "red", _tocar_criar, "", "plus")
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
		a2 += "%s|%s|%s|%s|%d|%d|%s|%s;" % [s.id, s.nome, s.modo, str(s.priv), s.n, s.max, s.dono_n, s.st]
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
	return {"id": id, "nome": nome, "modo": modo, "priv": SC.sim(a.get("priv", false)), "n": n, "max": mx,
		"dono_n": dono, "st": st}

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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.09, 0.105, 0.97) if livre else Color(0.06, 0.063, 0.074, 0.95)
	sb.border_color = Color(1, 1, 1, 0.1)
	sb.set_border_width_all(1)
	sb.border_width_left = 5
	sb.set_corner_radius_all(10)
	if livre:
		sb.border_color = Color(1, 1, 1, 0.12)
	r.add_theme_stylebox_override("panel", sb)
	_lista.add_child(r)
	# a faixa da esquerda: dourada com vaga, vermelha em jogo, cinza cheia
	var fx := ColorRect.new()
	fx.color = GOLD if livre else (Color(0.86, 0.12, 0.12) if jogo else Color(0.4, 0.42, 0.46))
	fx.position = Vector2(0, 8)
	fx.size = Vector2(5, ROW_H - 16.0)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(fx)
	# modo
	var bd := DZUI.panel(r, Vector2(18, 12), Vector2(100, 72), Color(0.2, 0.035, 0.035, 0.95), 8, Color(0.86, 0.12, 0.12, 0.65))
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ml := DZUI.label(bd, String(Game.TEAM_N.get(s.modo, s.modo)), Vector2.ZERO, 32, Color.WHITE, true)
	ml.size = Vector2(100, 72)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(ml, 88)
	# direita: ação (150) e jogadores (150)
	var ax := w - 16.0 - 150.0
	var px := ax - 22.0 - 140.0
	# nome e cadeado
	var x0 := 134.0
	var nw := px - x0 - 18.0
	var priv := bool(s.priv)
	var nl := DZUI.label(r, String(s.nome), Vector2(x0, 12), 29, Color.WHITE if not jogo else Color(0.82, 0.83, 0.86), true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var lockw := 34.0 if priv else 0.0
	DZUI.cabe(nl, nw - lockw, 0.8)
	if priv:
		var lx := x0 + minf(DZUI.largura(nl), nw - lockw) + 10.0
		DZUI.icon(r, "lock", Vector2(lx, 19), 24, GOLD)
	# dono e o tipo da sala
	DZUI.icon(r, "user", Vector2(x0, 58), 20, GREY)
	var dn := String(s.dono_n)
	var dl := DZUI.label(r, dn if dn != "" else "—", Vector2(x0 + 27, 56), 17, GREY, false, true)
	dl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var tl := DZUI.label(r, "PRIVADA" if priv else "PÚBLICA", Vector2.ZERO, 14, GOLD if priv else Color(0.55, 0.85, 0.6), false, true)
	var tw := DZUI.largura(tl)
	DZUI.cabe(dl, maxf(40.0, nw - 27.0 - tw - 34.0))
	var dlw := minf(DZUI.largura(dl), maxf(40.0, nw - 27.0 - tw - 34.0))
	var tg := DZUI.panel(r, Vector2(x0 + 27.0 + dlw + 12.0, 56), Vector2(tw + 16.0, 24), Color(1, 1, 1, 0.05), 12,
		(GOLD if priv else Color(0.55, 0.85, 0.6)) * Color(1, 1, 1, 0.5))
	tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.reparent(tg)
	tl.position = Vector2(8, 2)
	# jogadores: n/max e as vagas
	DZUI.icon(r, "team", Vector2(px, 15), 28, GOLD if livre else GREY)
	var jl := DZUI.label(r, "%d/%d" % [int(s.n), int(s.max)], Vector2(px + 36, 8), 32, Color.WHITE if livre else GREY, true)
	jl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var mx := int(s.max)
	var pg := 4.0
	var pw := (140.0 - pg * (mx - 1)) / maxf(1.0, mx)
	for i in mx:
		var pip := ColorRect.new()
		var ocupada := i < int(s.n)
		pip.color = (GOLD if livre else Color(0.62, 0.64, 0.68)) if ocupada else Color(1, 1, 1, 0.13)
		pip.position = Vector2(px + i * (pw + pg), 62)
		pip.size = Vector2(pw, 9)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(pip)
	# ação
	if jogo:
		var pl := DZUI.panel(r, Vector2(ax, 24), Vector2(150, 48), Color(0.86, 0.12, 0.12, 0.2), 24, Color(0.86, 0.12, 0.12, 0.8))
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := DZUI.panel(pl, Vector2(18, 18), Vector2(12, 12), Color(1.0, 0.3, 0.25), 6, Color(0, 0, 0, 0))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_piscas.append(dot)
		var el := DZUI.label(pl, "EM JOGO", Vector2(38, 0), 24, Color(1, 0.82, 0.8), true)
		el.size = Vector2(104, 48)
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(el, 104)
	elif cheia:
		var pc := DZUI.panel(r, Vector2(ax, 24), Vector2(150, 48), Color(1, 1, 1, 0.05), 24, Color(1, 1, 1, 0.25))
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cl := DZUI.label(pc, "CHEIA", Vector2.ZERO, 24, GREY, true)
		cl.size = Vector2(150, 48)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(cl, 130)
	else:
		var be := _mini_botao(r, Vector2(ax, 18), Vector2(150, 60), _txt_entrar())
		be.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not livre:
		r.modulate = Color(1, 1, 1, 0.78)
	var h := DZUI.hit(r, func(): _tocar_sala(id), "")
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.button_down.connect(func():
		if is_instance_valid(r):
			r.self_modulate = Color(1.35, 1.3, 1.2))
	h.button_up.connect(func():
		if is_instance_valid(r):
			r.self_modulate = Color.WHITE)

## botão dourado pequeno e inclinado, só o visual (a linha inteira é o toque)
## "ENTRAR" da sala: a chave "ENTRAR" é a do login (SIGN IN, CONNEXION...); aqui é JOIN, REJOINDRE, KATIL...
static func _txt_entrar() -> String:
	var r := Game.t("ENTRAR NA SALA")
	return "ENTRAR" if r == "ENTRAR NA SALA" else r

func _mini_botao(pai: Control, pos: Vector2, sz: Vector2, texto: String) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	var sb := StyleBoxFlat.new()
	sb.skew = Vector2(0.22, 0)
	sb.bg_color = Color("ffc21a")
	sb.border_color = Color("fff0a8")
	sb.border_width_top = 2
	sb.border_width_bottom = 4
	sb.shadow_color = Color(1, 0.75, 0.1, 0.25)
	sb.shadow_size = 8
	b.add_theme_stylebox_override("panel", sb)
	pai.add_child(b)
	var l := DZUI.label(b, texto, Vector2.ZERO, 28, INK, true)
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
		_bt_cod.modulate.a = 1.0 if n == COD_N else 0.55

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
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carreg.add_child(dim)
	var bw := 520.0
	var bh := 176.0
	var b := DZUI.panel(_carreg, Vector2((_vs.x - bw) * 0.5, (_vs.y - bh) * 0.5), Vector2(bw, bh), Color(0.05, 0.055, 0.07, 0.98), 10,
		GOLD)
	var bs := b.get_theme_stylebox("panel") as StyleBoxFlat
	bs.set_border_width_all(2)
	bs.shadow_color = Color(1.0, 0.7, 0.15, 0.25)
	bs.shadow_size = 20
	var rd := Roda.new()
	rd.position = Vector2(30, 46)
	rd.size = Vector2(84, 84)
	b.add_child(rd)
	var t := DZUI.label(b, "ENTRANDO NA SALA…" if not s.has("codigo") else "PROCURANDO A SALA…", Vector2(136, 40), 32, Color.WHITE, true)
	DZUI.cabe(t, bw - 160.0)
	var nl := DZUI.label(b, String(s.get("nome", "")), Vector2(138, 92), 22, GOLD, false, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nl, bw - 164.0)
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
	dim.color = Color(0, 0, 0, 0.66)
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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 0.98)
	sb.border_color = RED
	sb.set_border_width_all(2)
	sb.border_width_top = 6
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0.86, 0.12, 0.12, 0.35)
	sb.shadow_size = 24
	_jan_box.add_theme_stylebox_override("panel", sb)
	_jan.add_child(_jan_box)
	var x0 := 30.0
	var w := bw - x0 * 2.0
	DZUI.icon(_jan_box, "lock", Vector2(x0, 26), 36, GOLD)
	var t := DZUI.label(_jan_box, "SALA PRIVADA", Vector2(x0 + 48, 16), 40, Color.WHITE, true)
	DZUI.cabe(t, w - 48.0)
	# o modo e o nome da sala
	var x := x0
	var modo := String(s.get("modo", ""))
	if modo in SC.MODOS:
		var ch := DZUI.panel(_jan_box, Vector2(x, 80), Vector2(76, 34), Color(0.2, 0.035, 0.035, 0.95), 6, Color(0.86, 0.12, 0.12, 0.65))
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cl := DZUI.label(ch, String(Game.TEAM_N.get(modo, modo)), Vector2.ZERO, 22, Color.WHITE, true)
		cl.size = ch.size
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		x += 90.0
	var nl := DZUI.label(_jan_box, String(s.get("nome", "")), Vector2(x, 82), 24, GOLD, false, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nl, x0 + w - x)
	var d := DZUI.label(_jan_box, "Digite a senha da sala (4 a 8 números).", Vector2(x0, 128), 18, GREY, false, true)
	DZUI.cabe(d, w)
	_jan_ed = SC.campo(_jan_box, Vector2(x0, 160), Vector2(w, 66), "Senha", 32)
	_jan_ed.max_length = SC.SENHA_MAX
	_jan_ed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_jan_ed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_jan_ed.text_changed.connect(func(_t2: String): _jan_mudou())
	_jan_ed.text_submitted.connect(func(_t2: String): _jan_ok())
	_jan_erro = DZUI.label(_jan_box, "", Vector2(x0 + 2, 232), 17, ERRO, false, true)
	_jan_erro.size = Vector2(w - 40.0, 24)
	_jan_erro.clip_text = true
	_jan_roda = Roda.new()
	_jan_roda.position = Vector2(x0 + w - 28.0, 230)
	_jan_roda.size = Vector2(28, 28)
	_jan_roda.visible = false
	_jan_box.add_child(_jan_roda)
	var by := bh - 26.0 - 66.0
	var w1 := roundf((w - 18.0) * 0.42)
	_jan_bt = [SC.botao(_jan_box, Vector2(x0, by), Vector2(w1, 66), "CANCELAR", "dark", _cancelar_janela, "fechar", "close"),
		SC.botao(_jan_box, Vector2(x0 + w1 + 18.0, by), Vector2(w - w1 - 18.0, 66), _txt_entrar(), "red", _jan_ok, "", "next")]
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
	var sb := _jan_ed.get_theme_stylebox("normal") as StyleBoxFlat
	if sb:
		sb.border_color = ERRO if erro else Color(1, 1, 1, 0.28)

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
