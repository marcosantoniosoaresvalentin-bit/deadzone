## CHAT (aba da tela do clã): a conversa do clã, ao vivo.
##  - em cima: CHAT DO CLÃ, quantos estão online e o mural do líder (cla.aviso), quando tem;
##  - as mensagens: as minhas à direita, em balões dourados; as dos outros à esquerda, com a foto (ou a inicial), o nome
##    na cor do cargo e a hora (seguidas da mesma pessoa ficam juntas); os avisos do sistema (k "s": entrou, saiu,
##    cargo...) no meio, cinza e pequenos; a data separa os dias. O texto vem de C.texto_chat (avisos já traduzidos);
##  - embaixo: o campo (até C.TXT_MAX letras) e ENVIAR (dourado; cinza e apagado com o campo vazio ou enviando); Enter
##    também envia; no máximo uma mensagem a cada 2 s;
##  - ao abrir: C.chat_aberto = true e zera as não lidas, mostra o que já tem, carrega as últimas (C.chat_carregar) e
##    desce até a última; as novas chegam pelo sinal C.chat_novo (também as minhas, depois de enviadas), desligado em
##    sair(). Rolou para cima e chegou mensagem: aparece NOVAS MENSAGENS (tocar desce);
##  - com o teclado do celular aberto, o campo sobe para logo acima dele e a conversa encolhe (o título fica no lugar);
##    teclado_teste: a altura do teclado nos testes no computador.
extends Control

const T := preload("res://scripts/cla_tela.gd")
const TEMA := preload("res://scripts/ui_tema.gd")
const SC := preload("res://scripts/sala_criar.gd")
const SL := preload("res://scripts/salas_lista.gd")
const GOLD := TEMA.AMBAR
const GREY := TEMA.TEXTO_2
const TXT := TEMA.TEXTO
const VERDE := TEMA.VERDE_CLARO
const INK := TEMA.TINTA
const CORES_CARGO := T.CARGO_COR
const INTERVALO := 2000          # ms entre duas mensagens minhas
const AGRUPA := 300              # s: mensagens seguidas da mesma pessoa ficam juntas
const FS := 19                   # letra das mensagens
const DIA := 86400
const Y_TOPO := 82.0             # topo da conversa sem o mural
const LISTA_MIN := 96.0          # a conversa não encolhe menos que isso (teclado alto: a aba toda sobe o resto)

static var _aberta := 0          # a aba de chat que está na tela (outra pode estar saindo no mesmo quadro)

var tela                         # a tela do clã (cla_tela.gd)
var C: Node                      # o nó Cla
var teclado_teste := 0.0         # testes no computador: altura do teclado do celular (pixels da janela)
var _soc: Node
var _raiz: Control               # tudo da aba
var _barra: Control              # o campo, ENVIAR e NOVAS MENSAGENS (sobem com o teclado; a conversa encolhe)
var _scroll_h0 := 0.0            # altura da conversa sem o teclado
var _y_lista := 0.0              # topo da conversa (embaixo do mural, quando tem)
var _mural: Control              # o mural do líder (some enquanto o teclado está aberto)
var _lift := 0.0                 # quanto o campo subiu por causa do teclado
var _scroll: ScrollContainer
var _lista: VBoxContainer
var _lw := 0.0
var _campo: LineEdit
var _contador: Label
var _bt: Panel                   # ENVIAR dourado (tem o que mandar)
var _bt_off: Panel               # ENVIAR apagado, no mesmo lugar (campo vazio ou enviando)
var _online: Label
var _online_dot: Panel
var _vazio: Control
var _vazio_t: Label
var _vazio_d: Label
var _vazio_i: Control
var _roda: Control
var _novas: Control              # NOVAS MENSAGENS
var _dica: Control               # aviso pequeno em cima do campo
var _vistos := {}                # id -> true: já está na lista
var _ult := {}                   # a última mensagem desenhada (juntar as seguidas, separar os dias)
var _ult_envio := -100000
var _enviando := false
var _carregando := false
var _cargos := ""                # nomes e cargos quando a lista foi desenhada
var _descer_q := 0               # quadros até descer a lista (ela se arruma antes)
var _t := 0.0
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)


func montar() -> void:
	C = tela.C
	_soc = tela.get_tree().root.get_node_or_null("Social")
	if not is_inside_tree():
		await tree_entered
	_aberta = get_instance_id()
	C.chat_aberto = true
	C.nao_lidas = 0
	if not C.chat_novo.is_connected(_chegou):
		C.chat_novo.connect(_chegou)
	_vigiar()
	_montar()
	_carregar()


func atualizar() -> void:
	if C == null or not C.tem_cla():
		return                   # saí do clã: a tela refaz as abas
	_atualiza_online()
	# nomes ou cargos mudaram: redesenha as mensagens (cores e nomes), no mesmo lugar
	if _assinatura_cargos() != _cargos and is_instance_valid(_lista):
		var fim := _no_fim()
		_desenhar_tudo()
		if fim:
			_descer()


func sair() -> void:
	if C and _aberta == get_instance_id():
		_aberta = 0
		C.chat_aberto = false
	if C and C.chat_novo.is_connected(_chegou):
		C.chat_novo.disconnect(_chegou)
	if _tem_teclado and is_instance_valid(_campo) and _campo.has_focus():
		DisplayServer.virtual_keyboard_hide()


func _exit_tree() -> void:
	sair()


func _s() -> Node:
	return _soc if is_instance_valid(_soc) else null


func _vigiar() -> void:
	var s := _s()
	if s == null or not s.has_method("_watch"):
		return
	for m in C.membros():
		var pid := String(m.get("pid", ""))
		if pid != "":
			s._watch(pid)
	if s.has_method("_flush_watch"):
		s._flush_watch()


# ---------------------------------------------------------------- montagem

func _montar() -> void:
	_raiz = Control.new()
	_raiz.size = size
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	var W := size.x
	var H := size.y
	var box := SC.caixa(_raiz, Vector2.ZERO, size)
	var x0 := 22.0
	var w := W - x0 * 2.0
	SC.titulo_secao(box, "chat", "CHAT DO CLÃ", Vector2(x0, 20), w - 200.0)
	_online_dot = DZUI.panel(box, Vector2.ZERO, Vector2(11, 11), VERDE, 6, Color(0, 0, 0, 0))
	_online_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_online = T.rotulo(box, "", Vector2.ZERO, 18, VERDE, false, true)
	_online.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_online.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_online.size = Vector2(180, 26)
	_online.position = Vector2(x0 + w - 180.0, 25)
	_atualiza_online()
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.24)
	ln.position = Vector2(x0, 72)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ln)
	var y := 82.0
	# mural do líder (fixo em cima da conversa)
	var mural := SC.limpar_nome(String(C.cla.get("aviso", "")))
	if mural != "":
		var mp := TEMA.painel(box, Vector2(16, y), Vector2(W - 32.0, 42), "escuro")
		mp.add_theme_stylebox_override("panel", T.caixa_mural())
		_mural = mp
		DZUI.icon(mp, "pin", Vector2(14, 9), 24, GOLD)
		var ml := T.rotulo(mp, mural, Vector2(48, 0), 17, Color("f3e3bd"), false, true)
		ml.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ml.clip_text = true
		ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ml.size = Vector2(mp.size.x - 60.0, 42)
		y += 42.0 + 12.0         # folga entre o mural e a conversa
	# campo e ENVIAR (na barra que sobe com o teclado)
	_barra = Control.new()
	_barra.size = size
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_barra)
	var bh := 60.0
	var by := H - 16.0 - bh
	var sw := 84.0
	# ENVIAR: o desenho inclinado passa ~7 px do retângulo (o brilho, mais um pouco); com o retângulo a 24 px da borda, o
	# canto dele fica a ~17 px dela, a mesma folga do campo do outro lado (16); entre os dois, 16 px
	var bx := W - 24.0 - sw
	_campo = SC.campo(_barra, Vector2(16, by), Vector2(bx - 16.0 - 16.0, bh), "Escreva uma mensagem…", 21)
	_campo.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.5))       # dica mais legível
	_campo.max_length = C.TXT_MAX
	for k in ["normal", "focus", "read_only"]:          # caixas do campo (cópias só dele): lugar do ENVIAR
		var sbc := _campo.get_theme_stylebox(k)
		if sbc:
			sbc.content_margin_right = 84
	if "keep_editing_on_text_submit" in _campo:
		_campo.set("keep_editing_on_text_submit", true)          # Enter manda e o teclado continua aberto
	_campo.text_changed.connect(_texto_mudou)
	_campo.text_submitted.connect(func(_t2: String): _enviar())
	SC.cabe_campo(_campo, 21)
	_contador = T.rotulo(_barra, "", Vector2(16.0 + _campo.size.x - 76.0, by + 19.0), 14, GREY, false, true)
	_contador.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_contador.size = Vector2(62, 22)
	_contador.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bt = SC.botao(_barra, Vector2(bx, by), Vector2(sw, bh), "", "gold", _enviar, "toque", "send")
	# apagado (campo vazio ou enviando): cinza escuro, sem brilho e o ícone a 45% de branco, no lugar do dourado
	_bt_off = tela.botao(_barra, Vector2(bx, by), Vector2(sw, bh), "", "off", _enviar, "toque", "send")
	for b in [_bt, _bt_off]:
		var ic := (b as Panel).get_node_or_null("I") as Control
		if ic:
			ic.size = Vector2(30, 30)
			ic.position = (((b as Panel).size - ic.size) * 0.5).round()
	var io := _bt_off.get_node_or_null("I") as Control
	if io:
		io.modulate = Color(1, 1, 1, 0.45)
	# a conversa
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, y)
	_scroll.size = Vector2(W - 24.0, by - 12.0 - y)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	tela.esmaecer(_scroll)       # a mensagem que passa da borda (embaixo do mural) some aos poucos, sem corte seco
	_scroll.gui_input.connect(_toque_lista)
	_scroll_h0 = _scroll.size.y
	_y_lista = y
	_lw = _scroll.size.x - 14.0
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(_lw, 0)
	_lista.add_theme_constant_override("separation", 2)
	_lista.mouse_filter = Control.MOUSE_FILTER_PASS
	var folga := MarginContainer.new()       # 12 px depois da última mensagem: ela não fica embaixo da sombra de baixo
	folga.add_theme_constant_override("margin_bottom", 12)
	folga.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(folga)
	folga.add_child(_lista)
	# sem mensagens / carregando: no meio da conversa
	_vazio = Control.new()
	_vazio.position = _scroll.position
	_vazio.size = _scroll.size
	_vazio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_vazio)
	var cy := _vazio.size.y * 0.5
	var vi := T.moldura(_vazio, Vector2(roundf(_vazio.size.x * 0.5 - 40.0), cy - 110.0), 80.0)
	_vazio_i = DZUI.icon(vi, "chat", Vector2(20, 20), 40, TEMA.VERDE_CLARO)
	_roda = SL.Roda.new()
	_roda.position = Vector2(4, 4)
	_roda.size = Vector2(72, 72)
	vi.add_child(_roda)
	_vazio_t = T.rotulo(_vazio, "", Vector2(20, cy - 18.0), 28, Color.WHITE, true)
	_vazio_t.size = Vector2(_vazio.size.x - 40.0, 42)
	_vazio_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vazio_d = T.rotulo(_vazio, "", Vector2(40, cy + 30.0), 17, GREY, false, true)
	_vazio_d.size = Vector2(_vazio.size.x - 80.0, 26)
	_vazio_d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# NOVAS MENSAGENS (rolou para cima e chegou mensagem)
	box.move_child(_barra, -1)    # por cima da conversa
	_novas = Panel.new()
	_novas.size = Vector2(10, 40)
	_novas.add_theme_stylebox_override("panel", TEMA.caixa_tag(TEMA.AMBAR, {"chanfros": [8, 0, 8, 0], "borda": 1.0,
		"cor_borda": Color(TEMA.AMBAR_CLARO, 0.9), "sombra": 6.0, "cor_sombra": Color(0, 0, 0, 0.45)}))
	_barra.add_child(_novas)
	var nl := T.rotulo(_novas, "NOVAS MENSAGENS", Vector2(42, 0), 15, INK, false, true)
	var nw := ceilf(DZUI.largura(nl))
	nl.size = Vector2(nw + 4.0, 40)
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ni := DZUI.icon(_novas, "next", Vector2(14, 10), 20, INK)
	ni.pivot_offset = Vector2(10, 10)
	ni.rotation = PI * 0.5
	_novas.size = Vector2(nw + 60.0, 40)
	_novas.position = Vector2((W - _novas.size.x) * 0.5, by - 12.0 - 40.0 - 10.0)
	DZUI.hit(_novas, _descer, "toque")
	_novas.visible = false
	_desenhar_tudo()
	_texto_mudou("")
	_descer()


func _atualiza_online() -> void:
	if not is_instance_valid(_online):
		return
	var s := _s()
	_online.visible = s != null
	_online_dot.visible = s != null
	if s == null:
		return
	var on := 0
	for m in C.membros():
		var pid := String(m.get("pid", ""))
		if pid != "" and int(s.status(pid)) >= 1:
			on += 1
	_online.text = Game.t("%d online") % on
	var lw := DZUI.largura(_online)
	_online_dot.position = Vector2(_online.position.x + _online.size.x - lw - 19.0, 33)


## carrega as últimas mensagens da nuvem e redesenha na ordem
func _carregar() -> void:
	_carregando = true
	_atualiza_vazio()
	await C.chat_carregar()
	_carregando = false
	if not is_instance_valid(_lista):
		return
	C.nao_lidas = 0
	_desenhar_tudo()
	_descer()


func _atualiza_vazio() -> void:
	if not is_instance_valid(_vazio):
		return
	var vazio := _vistos.is_empty()
	_vazio.visible = vazio
	if not vazio:
		return
	_roda.visible = _carregando
	_vazio_i.visible = not _carregando
	if _carregando:
		_vazio_t.text = "Carregando mensagens…"
		_vazio_d.text = ""
	else:
		_vazio_t.text = "Nenhuma mensagem ainda"
		_vazio_d.text = "Mande a primeira mensagem para o clã!"
	DZUI.cabe(_vazio_t, _vazio_t.size.x)
	DZUI.cabe(_vazio_d, _vazio_d.size.x, 0.75)


# ---------------------------------------------------------------- mensagens

func _desenhar_tudo() -> void:
	for c in _lista.get_children():
		_lista.remove_child(c)
		c.queue_free()
	_vistos.clear()
	_ult = {}
	for m in C.chat:
		if m is Dictionary:
			_adicionar(m)
	_cargos = _assinatura_cargos()
	_atualiza_vazio()


## põe a mensagem no fim da lista; false se ela já estava
func _adicionar(m: Dictionary) -> bool:
	var id := String(m.get("id", ""))
	if id != "" and _vistos.has(id):
		return false
	var t := int(m.get("t", 0))
	if not _ult.is_empty() and t < int(_ult.get("t", 0)) and C.chat.has(m):
		_desenhar_tudo()         # chegou fora de ordem: redesenha na ordem (C.chat já está em ordem)
		return true
	_vistos[id if id != "" else str(_vistos.size()) + "_" + str(t)] = true
	var dia := _dia(t)
	var outro_dia := _ult.is_empty() or _dia(int(_ult.get("t", 0))) != dia
	if outro_dia:
		_separador(t)
	if String(m.get("k", "m")) == "s":
		_sistema(m)
	else:
		var junta: bool = not outro_dia and String(_ult.get("k", "m")) == "m" and \
			String(_ult.get("uid", "")) == String(m.get("uid", "")) and t - int(_ult.get("t", 0)) < AGRUPA
		_mensagem(m, junta)
	_ult = m
	return true


func _chegou(m: Dictionary) -> void:
	C.nao_lidas = 0
	if not is_instance_valid(_lista):
		return
	var fim := _no_fim()
	var meu: bool = String(m.get("uid", "")) == C.eu()
	if not _adicionar(m):
		return
	_atualiza_vazio()
	if fim or meu:
		_descer()
	else:
		_novas.visible = true


## "HOJE", "ONTEM" ou a data, no meio, com um fio de cada lado
func _separador(t: int) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(_lw, 42)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lista.add_child(c)
	var l := T.rotulo(c, _txt_dia(t), Vector2.ZERO, 14, TEMA.TEXTO_2, false, true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var lw := ceilf(DZUI.largura(l))
	var x := roundf((_lw - lw) * 0.5)
	l.position = Vector2(x, 13)
	for lado in 2:
		var f := ColorRect.new()
		f.color = Color(TEMA.METAL, 0.22)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fw := maxf(0.0, x - 16.0 - 24.0)
		f.size = Vector2(fw, 1)
		f.position = Vector2(24.0 if lado == 0 else x + lw + 16.0, 22)
		c.add_child(f)


## aviso do sistema: no meio, cinza e pequeno, com a hora
func _sistema(m: Dictionary) -> void:
	var txt := String(C.texto_chat(m)) + "   ·   " + _hora(int(m.get("t", 0)))
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lista.add_child(c)
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_chip({"sombra": 0.0}))
	c.add_child(p)
	var l := _texto(p, txt, 15, TEMA.TEXTO_2, _lw * 0.8 - 36.0)
	l.position = Vector2(18, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.size = Vector2(l.size.x + 36.0, l.size.y + 12.0)
	p.position = Vector2(roundf((_lw - p.size.x) * 0.5), 14)      # 14 em cima ≈ 2 embaixo + os 12 da mensagem seguinte
	c.custom_minimum_size = Vector2(_lw, p.size.y + 16.0)


## balão de mensagem: as minhas à direita (douradas), as dos outros à esquerda com foto, nome e cargo
func _mensagem(m: Dictionary, junta: bool) -> void:
	var uid := String(m.get("uid", ""))
	var meu: bool = uid == C.eu()
	var mb: Dictionary = (C.cla.get("m", {}) as Dictionary).get(uid, {})
	var cg := int(mb.get("cg", -1))
	var nome := String(mb.get("nome", m.get("nome", "")))
	var txt := String(C.texto_chat(m))
	var topo := 3.0 if junta else 12.0
	var com_nome := not junta and not meu
	var nome_h := 24.0 if com_nome else 0.0
	var av := 42.0
	var maxb := minf(_lw * 0.62, 660.0)
	var pad := Vector2(15, 9)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lista.add_child(c)
	var b := Panel.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", _caixa_balao(meu, junta))
	c.add_child(b)
	var l := _texto(b, txt, FS, TEMA.TEXTO, maxb - pad.x * 2.0)
	l.position = pad
	b.size = Vector2(l.size.x + pad.x * 2.0, l.size.y + pad.y * 2.0)
	var bx := (_lw - 6.0 - b.size.x) if meu else (6.0 + av + 12.0)
	b.position = Vector2(bx, topo + nome_h)
	if com_nome:
		_avatar(c, Vector2(6, topo + 2.0), av, uid, nome, cg)
		var cor: Color = CORES_CARGO[clampi(cg, 0, 3)] if cg >= 0 else GREY
		var nl := T.rotulo(c, nome, Vector2(bx + 2.0, topo - 1.0), 16, cor if cg >= 1 else TEMA.TEXTO_2, false, true)
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(nl, maxb - 120.0, 0.85)
		if cg >= 1:
			var cl := T.rotulo(c, C.nome_cargo(cg), Vector2(bx + 2.0 + DZUI.largura(nl) + 10.0, topo + 2.0), 13, cor, false, true)
			cl.uppercase = true
			cl.modulate.a = 0.85
	# a hora do lado do balão, embaixo
	var hl := T.rotulo(c, _hora(int(m.get("t", 0))), Vector2.ZERO, 13, TEMA.TEXTO_2, false, false)
	hl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var hw := ceilf(DZUI.largura(hl))
	hl.position = Vector2(bx - 8.0 - hw if meu else bx + b.size.x + 8.0, b.position.y + b.size.y - 19.0)
	c.custom_minimum_size = Vector2(_lw, b.position.y + b.size.y + 2.0)


## caixa do balão (TEMA, chanfrado): as minhas tingidas de verde; a primeira de um grupo dos outros com o canto de cima
## em ponta, apontando para a foto
static func _caixa_balao(meu: bool, junta: bool) -> StyleBox:
	if meu:
		return TEMA.caixa_painel("elevado", {"chanfros": [8, 0, 8, 0], "sombra": 0.0, "riscos": 0, "cor_topo": Color("34421f", 0.96),
			"cor_base": Color("273117", 0.96), "cor_borda": Color(TEMA.VERDE_CLARO, 0.5), "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.18),
			"cor_filete": Color(TEMA.VERDE_CLARO, 0.18)})
	return TEMA.caixa_painel("elevado", {"chanfros": [8.0 if junta else 0.0, 0, 8, 0], "sombra": 0.0, "riscos": 0})


## texto que quebra linhas a partir da largura maxw: a largura sai do próprio texto, medido na fonte do rótulo (a
## fonte que ele herda na tela, que não é sempre a Game.font_body); a altura sai das linhas
func _texto(pai: Control, txt: String, fs: int, cor: Color, maxw: float) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", cor)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(l)
	l.text = txt
	var w := minf(ceilf(DZUI.largura(l)) + 2.0, maxw)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	l.size = Vector2(w, 0)
	l.size = Vector2(w, l.get_minimum_size().y)
	return l


## foto do cartão do jogador (quando o Social tem) ou a inicial do nome na cor do cargo
func _avatar(pai: Control, pos: Vector2, tam: float, uid: String, nome: String, cg: int) -> void:
	var cor: Color = CORES_CARGO[clampi(cg, 0, 3)] if cg >= 0 else GREY
	var av := Panel.new()
	av.position = pos
	av.size = Vector2(tam, tam)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_theme_stylebox_override("panel", T.caixa_foto(Color(cor, 0.6)))
	pai.add_child(av)
	var s := _s()
	var pid := String(((C.cla.get("m", {}) as Dictionary).get(uid, {}) as Dictionary).get("pid", ""))
	var c: Dictionary = s.card(pid) if (s and pid != "") else {}
	if c.has("pic"):
		var pic := TextureRect.new()
		pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(4, 4)
		pic.size = Vector2(tam - 8.0, tam - 8.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.add_child(pic)
		return
	var ini := nome.strip_edges().left(1).to_upper()
	var l := T.rotulo(av, ini if ini != "" else "?", Vector2.ZERO, int(tam * 0.46), cor.lightened(0.2), true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.size = Vector2(tam, tam)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _assinatura_cargos() -> String:
	var a := ""
	var M: Dictionary = C.cla.get("m", {})
	for uid in M:
		var e = M[uid]
		if e is Dictionary:
			a += String(uid) + ":" + str(int(e.get("cg", 0))) + String(e.get("nome", "")) + "|"
	return a


static func _bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


static func _dia(t: int) -> int:
	return int(floor(float(t + _bias()) / DIA))


static func _hora(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t + _bias())
	return "%02d:%02d" % [int(d.hour), int(d.minute)]


func _txt_dia(t: int) -> String:
	var hoje := _dia(int(C.agora()))
	var d := _dia(t)
	if d == hoje:
		return Game.t("HOJE")
	if d == hoje - 1:
		return Game.t("ONTEM")
	var dd := Time.get_datetime_dict_from_unix_time(t + _bias())
	return "%02d/%02d/%d" % [int(dd.day), int(dd.month), int(dd.year)]


# ---------------------------------------------------------------- rolagem

func _no_fim() -> bool:
	if not is_instance_valid(_scroll):
		return true
	var vb := _scroll.get_v_scroll_bar()
	return _scroll.scroll_vertical >= vb.max_value - vb.page - 60.0


## desce até a última mensagem (daqui a dois quadros: a lista se arruma antes)
func _descer() -> void:
	_descer_q = 2
	if is_instance_valid(_novas):
		_novas.visible = false


## tocar na conversa fecha o teclado
func _toque_lista(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and is_instance_valid(_campo) and _campo.has_focus():
		_campo.release_focus()
		if _tem_teclado:
			DisplayServer.virtual_keyboard_hide()


# ---------------------------------------------------------------- enviar

func _texto_mudou(t: String) -> void:
	if not is_instance_valid(_contador):
		return
	var n := t.length()
	_contador.text = "%d/%d" % [n, C.TXT_MAX] if n > 0 else ""
	_contador.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if n >= C.TXT_MAX else GREY)
	_pinta_bt()


## ENVIAR dourado quando tem o que mandar; senão o apagado (cinza, sem brilho) no lugar dele
func _pinta_bt() -> void:
	if is_instance_valid(_bt) and is_instance_valid(_campo):
		var liga := SC.limpar_nome(_campo.text) != "" and not _enviando
		_bt.visible = liga
		if is_instance_valid(_bt_off):
			_bt_off.visible = not liga


func _enviar() -> void:
	if not is_instance_valid(_campo):
		return
	var txt := SC.limpar_nome(_campo.text)
	if txt == "":
		return
	var agora := Time.get_ticks_msec()
	if _enviando or agora - _ult_envio < INTERVALO:
		DZUI.som("negado")
		_mostra_dica("Espere um pouco para mandar outra mensagem.")
		return
	_ult_envio = agora
	_enviando = true
	_campo.text = ""
	_texto_mudou("")
	var r: Dictionary = await C.chat_enviar(txt)
	_enviando = false
	_pinta_bt()
	if bool(r.get("ok", false)):
		_descer()                # o balão chega pelo sinal chat_novo
		return
	DZUI.som("negado")
	var e := String(r.get("erro", ""))
	if e != "":
		tela.aviso(e)
	if is_instance_valid(_campo) and _campo.text == "":
		_campo.text = txt        # não foi: o texto volta para o campo
		_campo.caret_column = txt.length()
		_texto_mudou(txt)


## aviso pequeno logo acima do campo (some sozinho)
func _mostra_dica(txt: String) -> void:
	if is_instance_valid(_dica):
		_dica.queue_free()
	var box := _campo.get_parent() as Control
	_dica = Panel.new()
	_dica.size = Vector2(10, 38)
	_dica.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dica.add_theme_stylebox_override("panel", T.caixa_mural())
	box.add_child(_dica)
	var l := T.rotulo(_dica, txt, Vector2(18, 0), 16, TEMA.AMBAR_CLARO, false, true)
	var lw := ceilf(DZUI.largura(l))
	l.size = Vector2(lw + 2.0, 38)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dica.size = Vector2(lw + 34.0, 38)
	_dica.position = Vector2(_campo.position.x + 4.0, _campo.position.y - 38.0 - 10.0)
	var tw := _dica.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(_dica, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_dica.queue_free)


# ---------------------------------------------------------------- quadro a quadro

func _process(dt: float) -> void:
	if _descer_q > 0:
		_descer_q -= 1
		if _descer_q == 0 and is_instance_valid(_scroll):
			_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
	if is_instance_valid(_novas) and _novas.visible and _no_fim():
		_novas.visible = false
	_t -= dt
	if _t <= 0.0:
		_t = 2.0
		if C and C.tem_cla():
			_atualiza_online()
	# teclado do celular aberto: o mural some, a barra do campo sobe para logo acima dele e a conversa encolhe (fica
	# na última); teclado alto demais: depois do mínimo da conversa, a aba toda sobe o que faltar
	if not is_instance_valid(_barra) or not is_instance_valid(_campo):
		return
	var alvo := 0.0
	var kh := teclado_teste
	if _tem_teclado:
		kh = maxf(kh, float(DisplayServer.virtual_keyboard_get_height()))
	if kh > 0.0 and _campo.has_focus() and _campo.is_visible_in_tree():
		var ws := Vector2(DisplayServer.window_get_size())
		var vs: Vector2 = tela.vs
		var khv := kh * vs.y / maxf(1.0, ws.y)
		var fundo := _campo.get_global_rect().end.y + _lift + 10.0      # o pé do campo sem a subida
		alvo = maxf(0.0, fundo - (vs.y - khv - 8.0))
	if absf(alvo - _lift) < 0.5:
		if _lift == alvo:
			return
		_lift = alvo
	else:
		_lift = lerpf(_lift, alvo, minf(1.0, dt * 14.0))
	var fim := _no_fim()
	var sem_mural := _lift > 0.5 and is_instance_valid(_mural)
	if is_instance_valid(_mural):
		_mural.visible = not sem_mural
	var topo := Y_TOPO if sem_mural else _y_lista
	var cheia := _scroll_h0 + (_y_lista - topo)
	var encolhe := minf(_lift, maxf(0.0, cheia - LISTA_MIN))
	_scroll.position.y = topo
	_scroll.size.y = cheia - encolhe
	_barra.position.y = -encolhe
	_raiz.position.y = -(_lift - encolhe)
	if is_instance_valid(_vazio):
		_vazio.modulate.a = 0.0 if _lift > 0.5 else 1.0
	if fim:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
		_descer_q = 2            # e de novo quando a lista se arrumar no tamanho novo
