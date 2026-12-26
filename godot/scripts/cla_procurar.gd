## PROCURAR (aba da tela CLÃ, para quem ainda não tem clã): achar um clã para entrar.
##  - em cima: o campo (nome ou TAG do clã) e PROCURAR; com o campo vazio a lista mostra os clãs recomendados;
##  - a lista: emblema, nome e [TAG], nível do clã, entrada (livre / com pedido / só convite), "Convidou você" (o clã
##    convidou o jogador), nível mínimo da conta e a descrição, membros n/vagas e pontos da semana; o botão de cada
##    clã: ENTRAR (entrada livre), PEDIR (com pedido),
##    PEDIDO ENVIADO (tocar cancela), ACEITAR (o clã me convidou) ou SÓ CONVITE; clã cheio ou nível da conta abaixo do
##    mínimo: o botão apagado com o motivo (tocar explica);
##  - tocar num clã abre os detalhes por cima da lista (classe Detalhe, também usada pela aba CONVITES): emblema grande,
##    nome, TAG, nível com a barra, números, líder, descrição, os membros (com as cores dos cargos) e o mesmo botão.
## As peças das linhas e as ações (entrar, pedir, cancelar o pedido) ficam na classe Pecas (a aba CONVITES também usa).
extends Control

const T := preload("res://scripts/cla_tela.gd")
const SC := preload("res://scripts/sala_criar.gd")
const EMB := preload("res://scripts/cla_emblema.gd")
const CL := preload("res://scripts/cla.gd")
const RANKS := preload("res://scripts/ranks.gd")
const GOLD := Color(1.0, 0.79, 0.2)
const GREY := Color(0.66, 0.69, 0.74)
const TXT := Color(0.88, 0.9, 0.93)
const ERRO := Color(1.0, 0.45, 0.4)
const ROW_H := 116.0
const BT := Vector2(184, 56)          # botão de ação das linhas

var tela                               # cla_tela.gd
var C: Node
var _campo: LineEdit
var _limpar: Control                   # o x dentro do campo
var _painel: Panel
var _tit_ic: TextureRect
var _tit: Label
var _conta: Label
var _scroll: ScrollContainer
var _lista: VBoxContainer
var _lw := 600.0
var _estado: Control                   # procurando / nenhum clã, no meio da lista
var _itens: Array = []                 # os clãs mostrados
var _busca := ""                       # o que a lista mostra ("" = recomendados)
var _ticket := 0                       # cada busca nova vale mais que as respostas antigas
var _lendo := false
var _sig := ""
var _det: Control                      # detalhes abertos


func montar() -> void:
	C = tela.C
	var W := size.x
	var H := size.y
	var bw := 210.0
	var mg := 22.0                         # o botão termina na mesma linha dos cartões da lista (x0 = 22 no painel)
	_campo = SC.campo(self, Vector2.ZERO, Vector2(W - mg - bw - 18.0, 62), "Nome ou TAG do clã")
	_campo.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.5))
	_campo.max_length = 16
	var sb := _campo.get_theme_stylebox("normal") as StyleBoxFlat
	sb.content_margin_left = 58
	sb.content_margin_right = 58
	DZUI.icon(_campo, "search", Vector2(18, 16), 30, Color(1, 1, 1, 0.42))
	_limpar = Control.new()
	_limpar.position = Vector2(_campo.size.x - 60.0, 2)
	_limpar.size = Vector2(58, 58)
	_campo.add_child(_limpar)
	DZUI.icon(_limpar, "close", Vector2(17, 17), 24, Color(1, 1, 1, 0.62))
	DZUI.hit(_limpar, _limpar_busca, "toque")
	_limpar.visible = false
	_campo.text_changed.connect(func(_t: String): _limpar.visible = _campo.text != "")
	_campo.text_submitted.connect(func(_t: String): _buscar())
	T.botao(self, Vector2(W - mg - bw, 0), Vector2(bw, 62), "PROCURAR", "gold", _buscar, "confirmar", "search")
	_painel = SC.caixa(self, Vector2(0, 78), Vector2(W, H - 78))
	var x0 := 22.0
	var w := W - x0 * 2.0
	_tit_ic = DZUI.icon(_painel, "star", Vector2(x0, 22), 24, GOLD)
	_tit = DZUI.label(_painel, "", Vector2(x0 + 34.0, 16), 26, Color.WHITE, true)
	_conta = DZUI.label(_painel, "", Vector2(x0 + w - 220.0, 21), 17, GREY, false, true)
	_conta.size = Vector2(220, 24)
	_conta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_conta.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
	ln.position = Vector2(x0, 62)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(ln)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 72)
	_scroll.size = Vector2(W - 24.0, _painel.size.y - 84.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_painel.add_child(_scroll)
	T.esmaecer(_scroll)
	_lw = _scroll.size.x - 16.0
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(_lw, 0)
	_lista.add_theme_constant_override("separation", 10)
	_scroll.add_child(_lista)
	_buscar()


## a tela chama quando o clã muda (pedido enviado ou cancelado, convite novo): refaz os botões
func atualizar() -> void:
	if _lendo or _lista == null:
		return
	if _assinatura() != _sig:
		_monta()
	elif is_instance_valid(_det):
		_det.atualizar()


## voltar / ESC com os detalhes abertos: fecha os detalhes
func voltar() -> bool:
	if is_instance_valid(_det):
		_det.fechar()
		return true
	return false


func _limpar_busca() -> void:
	_campo.text = ""
	_limpar.visible = false
	if _busca != "" or _itens.is_empty():
		_buscar()


func _buscar() -> void:
	_soltar_teclado()
	var q := _campo.text.strip_edges()
	_busca = q
	_ticket += 1
	var tk := _ticket
	_itens = []
	_lendo = true
	_monta()
	var L: Array = []
	if q == "":
		L = await C.recomendados()
	else:
		L = await C.procurar(q)
	if not is_inside_tree() or tk != _ticket:
		return
	_lendo = false
	_itens = L
	_monta()


func _soltar_teclado() -> void:
	if _campo and _campo.has_focus():
		_campo.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()


func _assinatura() -> String:
	var a := [_busca, _lendo]
	for s in _itens:
		a.append([String(s.get("cid", "")), Pecas.estado(C, s), Pecas.convidou(C, s)])
	return str(a)


func _monta() -> void:
	var rolagem := _scroll.scroll_vertical
	for c in _lista.get_children():
		_lista.remove_child(c)
		c.queue_free()
	if is_instance_valid(_estado):
		_estado.queue_free()
	_estado = null
	var rec := _busca == ""
	_tit_ic.texture = load("res://assets/icons/%s.svg" % ("star" if rec else "search"))
	_tit.text = "CLÃS RECOMENDADOS" if rec else "RESULTADOS DA BUSCA"
	_tit.add_theme_font_size_override("font_size", 26)
	_tit.position.y = 16.0
	DZUI.cabe(_tit, _painel.size.x - 44.0 - 34.0 - 240.0)
	var n := _itens.size()
	_conta.text = "" if (_lendo or n == 0) else (Game.t("1 CLÃ") if n == 1 else Game.t("%d CLÃS") % n)
	for s in _itens:
		_linha(s)
	if n > 0:
		Pecas.folga(_lista, 4.0)               # + a separação (10): o último clã não fica embaixo da sombra
	var r := Rect2(_scroll.position, _scroll.size)
	if _lendo:
		_estado = T.vazio(_painel, r, "", "Procurando clãs…", "Os clãs aparecem aqui em instantes.", true)
	elif n == 0:
		if rec:
			_estado = T.vazio(_painel, r, "team", "Nenhum clã recomendado agora",
				"Procure pelo nome ou pela TAG, ou crie o seu clã e chame os amigos.", false, 62.0)
		else:
			_estado = T.vazio(_painel, r, "search", "Nenhum clã encontrado",
				"Confira o nome ou a TAG e tente de novo, ou crie o seu clã.", false, 62.0)
		var fy := float(_estado.get_meta("fim", r.size.y - 80.0))
		T.botao(_estado, Vector2(roundf(r.size.x * 0.5 - 150.0), minf(fy, r.size.y - 70.0)), Vector2(300, 62), "CRIAR CLÃ",
			"red", func(): tela.ir("criar"), "abrir", "plus")
	_scroll.set_deferred("scroll_vertical", rolagem)
	_sig = _assinatura()
	if is_instance_valid(_det):
		_det.atualizar()


## um clã da lista: emblema, nome e TAG, etiquetas, nível mínimo e descrição, membros, pontos e o botão
func _linha(s: Dictionary) -> void:
	var w := _lw
	var r := Pecas.linha(_lista, w, ROW_H, String(s.get("tipo", "aberto")))
	var h := DZUI.hit(r, func(): _abrir(s), "abrir")
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.button_down.connect(func():
		if is_instance_valid(r):
			r.self_modulate = Color(1.3, 1.25, 1.15))
	h.button_up.connect(func():
		if is_instance_valid(r):
			r.self_modulate = Color.WHITE)
	var e := EMB.novo(int(s.get("emb", 0)), int(s.get("cor", 0)), 80.0)
	e.position = Vector2(20, roundf((ROW_H - 80.0) * 0.5))
	r.add_child(e)
	var ax := w - 16.0 - BT.x
	var px := ax - 22.0 - 136.0
	var mx := px - 14.0 - 124.0
	var x0 := 118.0
	var nw := mx - 18.0 - x0
	Pecas.titulo(r, s, x0, 12.0, nw)
	Pecas.etiquetas(r, s, Vector2(x0, 58), nw, Pecas.convidou(C, s))
	# nível mínimo (vermelho quando a conta não chega) e a descrição
	var nmin := int(s.get("nmin", 1))
	var baixo := Pecas.estado(C, s) == "nivel"
	var ml := DZUI.label(r, Game.t("Nível mínimo: %d") % nmin, Vector2(x0, 89), 15, ERRO if baixo else GREY, false, true)
	ml.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(ml, nw)
	var mw := minf(DZUI.largura(ml), nw)
	var desc := String(s.get("desc", "")).strip_edges()
	if desc != "" and nw - mw > 60.0:
		var dl := DZUI.label(r, "·  " + desc, Vector2(x0 + mw + 10.0, 89), 15, Color(1, 1, 1, 0.42), false, false)
		dl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		T.corta(dl, nw - mw - 10.0)
	Pecas.col_membros(r, s, mx)
	Pecas.col_pontos(r, s, px)
	Pecas.botao(r, Vector2(ax, roundf((ROW_H - BT.y) * 0.5)), BT, tela, s, _monta)


## abre os detalhes do clã por cima da lista
func _abrir(s: Dictionary) -> void:
	_soltar_teclado()
	if is_instance_valid(_det):
		remove_child(_det)
		_det.queue_free()
	var d := Detalhe.new()
	d.tela = tela
	d.s = s.duplicate(true)
	# o clã convidou: os detalhes mostram quem convidou (como os da aba CONVITES), explicando o ACEITAR
	var cv := Pecas.convite(C, s)
	if String(cv.get("por", "")).strip_edges() != "" and String(d.s.get("por", "")).strip_edges() == "":
		d.s["por"] = String(cv.get("por", ""))
	d.position = Vector2.ZERO
	d.size = size
	add_child(d)
	d.montar()
	_det = d


# ---------------- peças das linhas e ações (também da aba CONVITES) ----------------

class Pecas:
	## o que o jogador pode fazer com esse clã: "entrar", "pedir", "enviado" (pedido esperando), "aceitar" (convite),
	## "fechado" (só convite), "cheio", "nivel" (nível da conta abaixo do mínimo), "membro" (é o meu) ou "tem_cla"
	static func estado(C: Node, s: Dictionary) -> String:
		var id := String(s.get("cid", ""))
		if C.tem_cla():
			return "membro" if id == C.cid else "tem_cla"
		var convidado := convidou(C, s)
		var cheio := int(s.get("n", 0)) >= CL.vagas(int(s.get("xp", 0)))
		if convidado:
			return "cheio" if cheio else "aceitar"
		if C.pedidos_meus.has(id):
			return "enviado"
		var tipo := String(s.get("tipo", "aberto"))
		if tipo == "fechado":
			return "fechado"
		if cheio:
			return "cheio"
		if int(Game.profile.get("level", 1)) < int(s.get("nmin", 1)):
			return "nivel"
		return "entrar" if tipo == "aberto" else "pedir"

	## o convite desse clã para o jogador sem clã ({} se não tem convite dele)
	static func convite(C: Node, s: Dictionary) -> Dictionary:
		if C.tem_cla():
			return {}
		var id := String(s.get("cid", ""))
		for cv in C.convites:
			if cv is Dictionary and String((cv as Dictionary).get("cid", "")) == id:
				return cv as Dictionary
		return {}

	## o clã convidou o jogador (o botão vira ACEITAR e a linha mostra "Convidou você")
	static func convidou(C: Node, s: Dictionary) -> bool:
		return not convite(C, s).is_empty()

	## espaço vazio no fim de uma lista que rola (somado à separação da lista): rolada até o fim, o último item fica
	## acima da sombra de baixo
	static func folga(lista: Control, h: float) -> void:
		var c := Control.new()
		c.custom_minimum_size = Vector2(0, h)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lista.add_child(c)

	## painel de uma linha da lista, com a faixa da esquerda na cor da entrada
	static func linha(lista: Control, w: float, h: float, tipo: String) -> Panel:
		var r := Panel.new()
		r.custom_minimum_size = Vector2(w, h)
		r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.075, 0.08, 0.095, 0.97)
		sb.border_color = Color(1, 1, 1, 0.1)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(10)
		r.add_theme_stylebox_override("panel", sb)
		lista.add_child(r)
		var fx := ColorRect.new()
		fx.color = T.cor_tipo(tipo)
		fx.position = Vector2(0, 12)
		fx.size = Vector2(4, h - 24.0)
		fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(fx)
		return r

	## nome do clã (grande) e a [TAG] dourada logo depois
	static func titulo(r: Control, s: Dictionary, x0: float, y: float, w: float, fs := 29) -> void:
		var tl := DZUI.label(r, "[%s]" % String(s.get("tag", "")), Vector2.ZERO, int(fs * 0.7), GOLD, false, true)
		tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var tw := DZUI.largura(tl)
		var nl := DZUI.label(r, String(s.get("nome", "")), Vector2(x0, y), fs, Color.WHITE, true)
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(nl, w - tw - 12.0, 0.7)
		var nlw := minf(DZUI.largura(nl), w - tw - 12.0)
		tl.position = Vector2(x0 + nlw + 12.0, y + fs * 0.34)

	## etiquetas: NÍVEL do clã e a entrada (livre / com pedido / só convite); com convite, "Convidou você" em verde
	## depois delas. Se as três não cabem na largura w, o convite fica no lugar da entrada (para quem foi convidado a
	## entrada não conta: é só aceitar). Devolve a largura usada
	static func etiquetas(r: Control, s: Dictionary, pos: Vector2, w := 0.0, convidado := false) -> float:
		var p1 := T.pilula(r, Game.t("Nível %d") % CL.nivel(int(s.get("xp", 0))), pos, GOLD, 14, 26.0, false)
		var x := p1.size.x + 8.0
		var tipo := String(s.get("tipo", "aberto"))
		var p2 := T.pilula(r, String(CL.NOME_TIPO.get(tipo, tipo)), pos + Vector2(x, 0), T.cor_tipo(tipo))
		if not convidado:
			return x + p2.size.x
		var p3 := T.pilula(r, "Convidou você", pos + Vector2(x + p2.size.x + 8.0, 0), T.VERDE)
		if w > 0.0 and x + p2.size.x + 8.0 + p3.size.x > w:
			r.remove_child(p2)
			p2.free()
			p3.position.x = pos.x + x
			return x + p3.size.x
		return x + p2.size.x + 8.0 + p3.size.x

	## membros n/vagas com a barrinha (vermelha quando cheio)
	static func col_membros(r: Control, s: Dictionary, x: float, w := 124.0) -> void:
		var n := int(s.get("n", 0))
		var v := CL.vagas(int(s.get("xp", 0)))
		var cheio := n >= v
		DZUI.icon(r, "team", Vector2(x, 30), 26, ERRO if cheio else GOLD)
		var l := DZUI.label(r, "%d/%d" % [n, v], Vector2(x + 34.0, 22), 28, Color.WHITE, true)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(l, w - 34.0)
		var c := DZUI.label(r, "CHEIO" if cheio else "MEMBROS", Vector2(x, 64), 13, ERRO if cheio else GREY, false, true)
		DZUI.cabe(c, w)
		var bg := DZUI.panel(r, Vector2(x, 88), Vector2(w, 6), Color(1, 1, 1, 0.1), 3, Color(0, 0, 0, 0))
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f := DZUI.panel(bg, Vector2.ZERO, Vector2(maxf(6.0, w * clampf(float(n) / maxf(1.0, v), 0.0, 1.0)), 6),
			ERRO if cheio else GOLD, 3, Color(0, 0, 0, 0))
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE

	## pontos da semana
	static func col_pontos(r: Control, s: Dictionary, x: float, w := 136.0) -> void:
		DZUI.icon(r, "chart", Vector2(x, 30), 26, GOLD)
		var l := DZUI.label(r, T.num(int(s.get("sem", 0))), Vector2(x + 34.0, 22), 28, Color.WHITE, true)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(l, w - 34.0)
		var c := DZUI.label(r, "PONTOS DA SEMANA", Vector2(x, 64), 13, GREY, false, true)
		DZUI.cabe(c, w)

	## o botão do estado do clã (depois: chamado quando a ação termina sem mudar a tela)
	static func botao(pai: Control, pos: Vector2, sz: Vector2, tela, s: Dictionary, depois: Callable) -> Panel:
		var est := estado(tela.C, s)
		var cb := func(): agir(tela, s, depois)
		match est:
			"entrar":
				return T.botao(pai, pos, sz, "ENTRAR NO CLÃ", "gold", cb, "", "next")
			"pedir":
				return T.botao(pai, pos, sz, "PEDIR", "gold", cb, "", "send")
			"enviado":
				return T.botao(pai, pos, sz, "PEDIDO ENVIADO", "dark", cb, "toque", "check")
			"aceitar":
				return T.botao(pai, pos, sz, "ACEITAR", "verde", cb, "", "check")
			"fechado":
				return T.botao(pai, pos, sz, "SÓ CONVITE", "off", cb, "", "lock")
			"cheio":
				return T.botao(pai, pos, sz, "CLÃ CHEIO", "off", cb, "", "team")
			"nivel":
				var b := T.botao(pai, pos, sz, Game.t("NÍVEL MÍN. %d") % int(s.get("nmin", 1)), "off", cb, "", "lock")
				(b.get_node("L") as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				return b
			"membro":
				return T.botao(pai, pos, sz, "SEU CLÃ", "off", cb, "", "check")
		return T.botao(pai, pos, sz, "JÁ TEM CLÃ", "off", cb, "", "lock")

	## a ação do botão (confirma, roda girando, resultado)
	static func agir(tela, s: Dictionary, depois: Callable) -> void:
		var nome := String(s.get("nome", ""))
		match estado(tela.C, s):
			"entrar":
				DZUI.som("abrir")
				tela.pergunta("ENTRAR NO CLÃ", Game.t("Entrar no clã %s?") % nome, [
					["CONFIRMAR", "check", "hot", func(): entrar(tela, s, depois)], ["CANCELAR", "close", "dark", Callable()]])
			"aceitar":
				DZUI.som("confirmar")
				entrar(tela, s, depois)
			"pedir":
				DZUI.som("confirmar")
				pedir(tela, s, depois)
			"enviado":
				tela.pergunta("PEDIDO ENVIADO", Game.t("Cancelar o pedido para entrar no clã %s?") % nome, [
					["CANCELAR PEDIDO", "close", "red", func(): cancelar(tela, s, depois)], ["VOLTAR", "back", "dark", Callable()]])
			"fechado":
				DZUI.som("negado")
				tela.aviso("Esse clã só aceita jogadores convidados")
			"cheio":
				DZUI.som("negado")
				tela.aviso("Esse clã está cheio")
			"nivel":
				DZUI.som("negado")
				tela.aviso(Game.t("Você precisa do nível %d para entrar nesse clã. Seu nível é %d.") % [int(s.get("nmin", 1)),
					int(Game.profile.get("level", 1))])
			"tem_cla":
				DZUI.som("negado")
				tela.aviso("Você já está num clã")

	static func entrar(tela, s: Dictionary, depois: Callable) -> void:
		tela.carregando(true)
		var r: Dictionary = await tela.C.entrar(String(s.get("cid", "")))
		if not is_instance_valid(tela):
			return
		tela.carregando(false)
		if bool(r.get("ok", false)):
			DZUI.som("premio")
			tela.aviso(Game.t("Bem-vindo ao clã %s!") % String(s.get("nome", "")))
			tela.recarregar()
			return
		_falhou(tela, r, "Não foi possível entrar no clã", depois)

	static func pedir(tela, s: Dictionary, depois: Callable) -> void:
		tela.carregando(true)
		var r: Dictionary = await tela.C.pedir(String(s.get("cid", "")))
		if not is_instance_valid(tela):
			return
		tela.carregando(false)
		if bool(r.get("ok", false)):
			if tela.C.tem_cla():
				# o clã abriu a entrada nesse meio tempo: já entrou
				DZUI.som("premio")
				tela.aviso(Game.t("Bem-vindo ao clã %s!") % String(s.get("nome", "")))
				tela.recarregar()
				return
			DZUI.som("comprar")
			tela.aviso("Pedido enviado! Quando aceitarem, você entra no clã.")
			if depois.is_valid():
				depois.call()
			return
		_falhou(tela, r, "Não foi possível enviar o pedido", depois)

	static func cancelar(tela, s: Dictionary, depois: Callable) -> void:
		tela.carregando(true)
		var r: Dictionary = await tela.C.cancelar_pedido(String(s.get("cid", "")))
		if not is_instance_valid(tela):
			return
		tela.carregando(false)
		if bool(r.get("ok", false)):
			tela.aviso("Pedido cancelado")
			if depois.is_valid():
				depois.call()
			return
		_falhou(tela, r, "Não foi possível cancelar o pedido", depois)

	static func _falhou(tela, r: Dictionary, padrao: String, depois: Callable) -> void:
		DZUI.som("negado")
		var e := String(r.get("erro", "")).strip_edges()
		tela.aviso(e if e != "" else padrao)
		if depois.is_valid():
			depois.call()


# ---------------- detalhes de um clã (também da aba CONVITES) ----------------

## por cima da aba inteira: à esquerda o emblema grande, nome, TAG, nível com a barra, números, líder e o botão; à
## direita a descrição e os membros (lidos na nuvem com Cla.ler_cla; o resumo da lista aparece na hora)
class Detalhe extends Control:
	var tela
	var s: Dictionary = {}             # resumo do clã (lista ou convite)
	var d: Dictionary = {}             # o clã inteiro (ler_cla), quando chegar
	var ao_fechar: Callable
	var _box: Panel
	var _bt: Control
	var _bt_pos := Vector2.ZERO
	var _bt_sz := Vector2.ZERO
	var _lendo := true
	var _fechando := false
	var _escondidos: Array = []

	func _exit_tree() -> void:
		_mostra_lista()

	func _mostra_lista() -> void:
		for c in _escondidos:
			if is_instance_valid(c):
				(c as CanvasItem).visible = true
		_escondidos = []

	func montar() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		# a lista some enquanto os detalhes estão abertos (nada aparece por trás nem pelas beiradas)
		for c in get_parent().get_children():
			if c != self and c is CanvasItem and (c as CanvasItem).visible:
				_escondidos.append(c)
				(c as CanvasItem).visible = false
		_monta()
		modulate.a = 0.0
		_box.pivot_offset = _box.size * 0.5
		_box.scale = Vector2.ONE * 0.97
		var tw := create_tween().set_parallel()
		tw.tween_property(self, "modulate:a", 1.0, 0.14)
		tw.tween_property(_box, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_ler()

	func _ler() -> void:
		var r: Dictionary = await tela.C.ler_cla(String(s.get("cid", "")))
		if not is_inside_tree() or _fechando:
			return
		_lendo = false
		d = r
		if not d.is_empty():
			for k in ["nome", "tag", "emb", "cor", "tipo", "nmin", "xp", "desc", "lider"]:
				if d.has(k):
					s[k] = d[k]
			s["n"] = (d.get("m", {}) as Dictionary).size()
			s["sem"] = tela.C.pontos_semana(d)
		_monta()

	## o clã mudou (pedido enviado, convite): só o botão
	func atualizar() -> void:
		if _fechando or not is_instance_valid(_box):
			return
		if is_instance_valid(_bt):
			_bt.queue_free()
		_bt = Pecas.botao(_box, _bt_pos, _bt_sz, tela, s, atualizar)

	func fechar() -> void:
		if _fechando:
			return
		_fechando = true
		DZUI.som("fechar")
		_mostra_lista()
		if ao_fechar.is_valid():
			ao_fechar.call()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.12)
		tw.tween_callback(queue_free)

	func _monta() -> void:
		if is_instance_valid(_box):
			remove_child(_box)
			_box.queue_free()
		var W := size.x
		var H := size.y
		_box = SC.caixa(self, Vector2.ZERO, size, Color(1.0, 0.79, 0.2, 0.32))
		_box.mouse_filter = Control.MOUSE_FILTER_STOP
		_box.clip_contents = true
		(_box.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 1.0
		var lw := clampf(roundf(W * 0.35), 330.0, 430.0)
		var x0 := 26.0
		_esquerda(x0, lw, H)
		var rx := x0 + lw + 30.0
		var sep := ColorRect.new()
		sep.color = Color(1, 1, 1, 0.07)
		sep.position = Vector2(rx - 15.0, 22)
		sep.size = Vector2(1, H - 44.0)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(sep)
		_direita(rx, W - rx - 24.0, H)
		# fechar
		var xb := DZUI.panel(_box, Vector2(W - 22.0 - 54.0, 18), Vector2(54, 54), Color(1, 1, 1, 0.07), 10, Color(1, 1, 1, 0.18))
		DZUI.icon(xb, "close", Vector2(15, 15), 24)
		DZUI.hit(xb, fechar, "")

	func _esquerda(x0: float, lw: float, H: float) -> void:
		var xp := int(s.get("xp", 0))
		# brilho atrás do emblema e o emblema
		var gl := TextureRect.new()
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(1.0, 0.75, 0.2, 0.32))
		gr.set_color(1, Color(1.0, 0.75, 0.2, 0.0))
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gl.texture = gt
		gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gl.position = Vector2(x0 + lw * 0.5 - 130.0, -40.0)
		gl.size = Vector2(260, 260)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(gl)
		var e := EMB.novo(int(s.get("emb", 0)), int(s.get("cor", 0)), 136.0)
		e.position = Vector2(roundf(x0 + (lw - 136.0) * 0.5), 22)
		_box.add_child(e)
		var nl := DZUI.label(_box, String(s.get("nome", "")), Vector2(x0, 164), 34, Color.WHITE, true)
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nl.clip_text = true                    # antes do tamanho: o Label não cresce para o lado com o nome comprido
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.size = Vector2(lw, 46)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(nl, lw, 0.7)
		var tl := DZUI.label(_box, "[%s]" % String(s.get("tag", "")), Vector2(x0, 208), 20, GOLD, false, true)
		tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tl.clip_text = true
		tl.size = Vector2(lw, 28)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# nível e a barra dos pontos
		var lv := CL.nivel(xp)
		var f := CL.faixa(xp)
		var ll := DZUI.label(_box, Game.t("NÍVEL %d") % lv, Vector2(x0, 246), 24, GOLD, true)
		ll.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var xl := DZUI.label(_box, "", Vector2(x0, 254), 15, GREY, false, true)
		xl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		xl.size = Vector2(lw, 22)
		xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var prog := 1.0
		if f.y > f.x:
			prog = clampf(float(xp - f.x) / float(f.y - f.x), 0.0, 1.0)
			xl.text = Game.t("%s / %s pontos") % [T.num(xp), T.num(f.y)]
		else:
			xl.text = Game.t("NÍVEL MÁXIMO")
		var bb := DZUI.panel(_box, Vector2(x0, 284), Vector2(lw, 10), Color(1, 1, 1, 0.1), 5, Color(0, 0, 0, 0))
		bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bf := DZUI.panel(bb, Vector2.ZERO, Vector2(maxf(10.0, lw * prog), 10), GOLD, 5, Color(0, 0, 0, 0))
		bf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# números
		var n := int(s.get("n", 0))
		var v := CL.vagas(xp)
		var tipo := String(s.get("tipo", "aberto"))
		var nmin := int(s.get("nmin", 1))
		var baixo := Pecas.estado(tela.C, s) == "nivel"
		var cel := [["team", "MEMBROS", "%d/%d" % [n, v], ERRO if n >= v else Color.WHITE, false],
			["chart", "PONTOS DA SEMANA", T.num(int(s.get("sem", 0))), Color.WHITE, false],
			["entrada", "ENTRADA", String(CL.NOME_TIPO.get(tipo, tipo)), T.cor_tipo(tipo), true],
			["user", "NÍVEL MÍNIMO", str(nmin), ERRO if baixo else Color.WHITE, false]]
		var cw := (lw - 10.0) * 0.5
		for i in cel.size():
			var c: Array = cel[i]
			var p := DZUI.panel(_box, Vector2(x0 + (i % 2) * (cw + 10.0), 308.0 + (i / 2) * 64.0), Vector2(cw, 56),
				Color(1, 1, 1, 0.035), 8, Color(1, 1, 1, 0.06))
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			DZUI.icon(p, String(c[0]), Vector2(12, 16), 24, GOLD)
			var cl := DZUI.label(p, String(c[1]), Vector2(46, 7), 12, GREY, false, true)
			DZUI.cabe(cl, cw - 54.0)
			var vl := DZUI.label(p, String(c[2]), Vector2(46, 24), 19, c[3], false, true)
			if not bool(c[4]):
				vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			DZUI.cabe(vl, cw - 54.0)
		# líder
		var ly := 308.0 + 2.0 * 64.0 + 8.0
		DZUI.icon(_box, "star", Vector2(x0, ly + 2), 22, GOLD)
		var lc := DZUI.label(_box, "LÍDER", Vector2(x0 + 32.0, ly + 3), 14, GREY, false, true)
		var lcw := DZUI.largura(lc)
		var ln := DZUI.label(_box, _lider(), Vector2(x0 + 32.0 + lcw + 10.0, ly), 18, GOLD, false, true)
		ln.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(ln, lw - 42.0 - lcw, 0.8)
		# convite: quem convidou
		var por := String(s.get("por", "")).strip_edges()
		if por != "" and ly + 34.0 + 26.0 < H - 24.0 - 62.0 - 8.0:
			DZUI.icon(_box, "user_add", Vector2(x0, ly + 36.0), 22, GOLD)
			var pc := DZUI.label(_box, "CONVIDADO POR", Vector2(x0 + 32.0, ly + 37.0), 14, GREY, false, true)
			var pcw := DZUI.largura(pc)
			var pn := DZUI.label(_box, por, Vector2(x0 + 32.0 + pcw + 10.0, ly + 34.0), 18, Color.WHITE, false, true)
			pn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			DZUI.cabe(pn, lw - 42.0 - pcw, 0.8)
		# o botão
		_bt_sz = Vector2(lw, 62)
		_bt_pos = Vector2(x0, H - 24.0 - _bt_sz.y)
		_bt = Pecas.botao(_box, _bt_pos, _bt_sz, tela, s, atualizar)

	## nome do líder (do clã inteiro; antes de chegar, "…")
	func _lider() -> String:
		var m: Dictionary = d.get("m", {}) if d.get("m") is Dictionary else {}
		var u := String(d.get("lider", s.get("lider", "")))
		if m.has(u):
			return String((m[u] as Dictionary).get("nome", "—"))
		for k in m:
			if int((m[k] as Dictionary).get("cg", 0)) == 3:
				return String((m[k] as Dictionary).get("nome", "—"))
		return "…" if _lendo else "—"

	func _direita(rx: float, rw: float, H: float) -> void:
		var C: Node = tela.C
		SC.titulo_secao(_box, "doc", "SOBRE O CLÃ", Vector2(rx, 22), rw - 80.0)
		var desc := String(s.get("desc", "")).strip_edges()
		var dl := DZUI.label(_box, "", Vector2(rx, 62), 18, TXT if desc != "" else Color(1, 1, 1, 0.4), false, desc == "")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size = Vector2(rw - 70.0, 70)
		if desc != "":
			dl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			dl.text = desc
		else:
			dl.text = "Sem descrição"
		DZUI.cabe_bloco(dl, 70.0)
		# membros
		var my := 150.0
		SC.titulo_secao(_box, "friends", "MEMBROS", Vector2(rx, my), rw - 140.0)
		var ms: Array = CL.membros_de(d, C.semana()) if not d.is_empty() else []
		var nc := DZUI.label(_box, "", Vector2(rx + rw - 200.0, my + 4.0), 17, GREY, false, true)
		nc.size = Vector2(200, 24)
		nc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		nc.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if not ms.is_empty():
			nc.text = "%d/%d" % [ms.size(), CL.vagas(int(s.get("xp", 0)))]
		var ln := ColorRect.new()
		ln.color = Color(1, 1, 1, 0.08)
		ln.position = Vector2(rx, my + 42.0)
		ln.size = Vector2(rw, 1)
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(ln)
		var r := Rect2(rx - 4.0, my + 52.0, rw + 8.0, H - my - 52.0 - 18.0)
		if _lendo:
			T.vazio(_box, r, "", "Carregando membros…", "", true)
			return
		if ms.is_empty():
			T.vazio(_box, r, "friends", "Não deu para ver os membros", "Confira a internet e abra o clã de novo.")
			return
		var sc := ScrollContainer.new()
		sc.position = r.position
		sc.size = r.size
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_box.add_child(sc)
		T.esmaecer(sc)
		var lista := VBoxContainer.new()
		var w := r.size.x - 14.0
		lista.custom_minimum_size = Vector2(w, 0)
		lista.add_theme_constant_override("separation", 6)
		sc.add_child(lista)
		for m in ms:
			_membro(lista, m, w)
		Pecas.folga(lista, 8.0)                    # + a separação (6) = 14 de folga no fim

	## uma linha da lista de membros: faixa e cargo na cor do cargo, nome, patente da conta e pontos da semana
	func _membro(lista: Control, m: Dictionary, w: float) -> void:
		var cg := int(m.get("cg", 0))
		var cor := T.cor_cargo(cg)
		var r := Panel.new()
		r.custom_minimum_size = Vector2(w, 58)
		r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.035) if cg == 0 else Color(cor.r, cor.g, cor.b, 0.07)
		sb.set_corner_radius_all(8)
		r.add_theme_stylebox_override("panel", sb)
		lista.add_child(r)
		var fx := ColorRect.new()
		fx.color = cor
		fx.position = Vector2(0, 10)
		fx.size = Vector2(4, 38)
		fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(fx)
		# direita: pontos da semana; antes, a patente da conta
		var pw := 112.0
		var pl := DZUI.label(r, T.num(int(m.get("sem", 0))), Vector2(w - 16.0 - pw, 6), 22, Color.WHITE, true)
		pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		pl.size = Vector2(pw, 30)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var pc := DZUI.label(r, "NA SEMANA", Vector2(w - 16.0 - pw, 34), 12, GREY, false, true)
		pc.size = Vector2(pw, 18)
		pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var nv := maxi(1, int(m.get("nv", 1)))
		var rx := w - 16.0 - pw - 18.0 - 96.0
		var ri := TextureRect.new()
		ri.texture = T.patente(nv)     # 21-25 ainda sem imagem: usa a patente mais perto
		ri.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ri.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ri.position = Vector2(rx, 9)
		ri.size = Vector2(40, 40)
		ri.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(ri)
		var nl2 := DZUI.label(r, Game.t("Nv. %d") % nv, Vector2(rx + 44.0, 17), 16, GREY, false, true)
		nl2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(nl2, 52.0)
		# nome e cargo
		var nw := rx - 18.0 - 16.0
		var nm := DZUI.label(r, String(m.get("nome", "")), Vector2(18, 6), 19, Color.WHITE, false, true)
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		T.corta(nm, nw)
		var cl := DZUI.label(r, CL.nome_cargo(cg), Vector2(18, 32), 14, cor, false, true)
		DZUI.cabe(cl, nw)
