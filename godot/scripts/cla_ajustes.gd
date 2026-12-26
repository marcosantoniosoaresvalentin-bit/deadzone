## AJUSTES (aba da tela do clã).
##  - esquerda, CONFIGURAÇÕES DO CLÃ: emblema (EDITAR abre o seletor numa janela), TAG, nível mínimo da conta,
##    descrição, mural (o aviso do líder, no início e no chat do clã) e o tipo de entrada; SALVAR manda só o que mudou
##    (C.salvar_ajustes). Só o Líder e os Vice-líderes (C.pode("ajustes")) mudam; os outros veem tudo, sem mexer;
##  - direita, o clã: emblema, nome e TAG (numa linha), nível (com a barra e os pontos dentro do nível), membros, pontos,
##    líder e data de criação; SAIR DO CLÃ (confirma; o líder com outros membros precisa passar a liderança antes) e
##    DISSOLVER CLÃ (só o líder; discreto; confirma duas vezes; o líder sozinho só tem esse). Depois: tela.recarregar();
##  - o que foi mexido e ainda não foi salvo continua quando o clã muda (atualizar refaz só o lado direito); os campos
##    sobem com o teclado do celular (teclado_teste: a altura dele nos testes no computador).
extends Control

const SC := preload("res://scripts/sala_criar.gd")
const EMB := preload("res://scripts/cla_emblema.gd")
const GOLD := Color(1, 0.79, 0.2)
const GREY := Color(0.66, 0.69, 0.74)
const TXT := Color(0.88, 0.9, 0.93)
const ERRO := Color(1.0, 0.45, 0.4)
const INK := Color("1a1405")
const ICONE_TIPO := {"aberto": "globe", "pedido": "user_add", "fechado": "lock"}
const DICA_TIPO := {"aberto": "Quem tiver o nível mínimo entra na hora, sem pedido.",
	"pedido": "O jogador pede para entrar e um oficial aceita.", "fechado": "Só entra quem receber um convite do clã."}
const NMIN_MAX := 50             # nível máximo da conta (ranks.gd MAX)

var tela                         # a tela do clã (cla_tela.gd)
var C: Node                      # o nó Cla
var teclado_teste := 0.0         # testes no computador: altura do teclado do celular (pixels da janela)
var _raiz: Control               # tudo da aba (sobe com o teclado)
var _form: Panel                 # CONFIGURAÇÕES DO CLÃ
var _info: Panel                 # o clã (direita)
var _ed := {}                    # mexido e ainda não salvo: campo -> valor
var _campos := {}                # "tag" | "desc" | "aviso" -> LineEdit
var _conts := {}                 # contadores dos campos de texto
var _emb_prev: Control
var _tipo_bts := {}
var _tipo_dica: Label
var _nmin_lb: Label
var _salvar: Panel               # SALVAR dourado (com alteração)
var _salvar_off: Panel           # SALVAR apagado (nada mudou): cinza, sem brilho
var _estado: Label
var _estado_dot: Panel
var _jan: CanvasLayer
var _pode := false               # podia mexer quando o formulário foi montado
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)


func montar() -> void:
	C = tela.C
	gui_input.connect(_toque_fundo)
	_montar()


func atualizar() -> void:
	if C == null or not C.tem_cla():
		return                   # saí do clã: a tela refaz as abas
	var mexendo := _focado() != null or not _mudados().is_empty()
	if bool(C.pode("ajustes")) != _pode or not mexendo:
		_montar()
	else:
		_montar_info()           # o formulário fica como está (com o que ainda não foi salvo)


## voltar / ESC da tela: fecha primeiro a janela aberta (o editor do emblema)
func voltar() -> bool:
	if is_instance_valid(_jan):
		DZUI.som("fechar")
		_fechar_jan()
		return true
	return false


func sair() -> void:
	_fechar_jan()
	_soltar_teclado()


# ---------------------------------------------------------------- valores

func _base(k: String):
	match k:
		"emb", "cor":
			return int(C.cla.get(k, 0))
		"nmin":
			return clampi(int(C.cla.get("nmin", 1)), 1, NMIN_MAX)
		"tipo":
			var t := String(C.cla.get("tipo", "pedido"))
			return t if C.TIPOS.has(t) else "pedido"
	return String(C.cla.get(k, ""))


func _valor(k: String):
	return _ed.get(k, _base(k))


## só o que mudou, já limpo (é o que vai para C.salvar_ajustes)
func _mudados() -> Dictionary:
	var out := {}
	if C == null:
		return out
	for k in _ed:
		var v = _ed[k]
		if k == "desc" or k == "aviso":
			v = SC.limpar_nome(String(v))
		elif k == "tag":
			v = C.tag_limpa(String(v))
		if v != _base(k):
			out[k] = v
	return out


func _focado() -> Control:
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return f if (f != null and is_ancestor_of(f)) else null


# ---------------------------------------------------------------- montagem

func _montar() -> void:
	if is_instance_valid(_raiz):
		remove_child(_raiz)
		_raiz.queue_free()
	_raiz = Control.new()
	_raiz.size = size
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_info = null
	var rw := clampf(roundf(size.x * 0.34), 330.0, 420.0)
	_form = SC.caixa(_raiz, Vector2.ZERO, Vector2(size.x - rw - 20.0, size.y))
	_montar_form()
	_montar_info()


func _montar_form() -> void:
	_campos.clear()
	_conts.clear()
	_tipo_bts.clear()
	_pode = C.pode("ajustes")
	if not _pode:
		_ed.clear()
	var W := _form.size.x
	var H := _form.size.y
	var x0 := 24.0
	var w := W - x0 * 2.0
	SC.titulo_secao(_form, "gear", "CONFIGURAÇÕES DO CLÃ", Vector2(x0, 22), w)
	_linha_h(_form, Vector2(x0, 76), w)
	# emblema | TAG | nível mínimo
	var y := 90.0
	var cy := y + 24.0
	_rotulo(_form, "EMBLEMA", Vector2(x0, y), 220.0)
	var fr := DZUI.panel(_form, Vector2(x0, cy), Vector2(56, 56), Color(0.015, 0.02, 0.03, 0.96), 8, Color(1, 1, 1, 0.2))
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emb_prev = EMB.novo(int(_valor("emb")), int(_valor("cor")), 48.0)
	_emb_prev.position = Vector2(4, 4)
	fr.add_child(_emb_prev)
	var ex := x0 + 56.0
	if _pode:
		SC.botao(_form, Vector2(x0 + 68.0, cy), Vector2(140, 56), "EDITAR", "dark", _editar_emblema, "abrir", "paint")
		ex = x0 + 68.0 + 140.0 + 6.0          # + a ponta do botão inclinado
	var sx := x0 + w - 184.0
	_rotulo(_form, "NÍVEL MÍNIMO", Vector2(sx, y), 184.0)
	_stepper(Vector2(sx, cy))
	# TAG no meio do espaço entre o EDITAR e o NÍVEL MÍNIMO (no mínimo 20 de cada lado). Quem muda vê a dica ao lado do
	# nome; o campo fica da largura do nome + dica (a dica traduzida cabe inteira em cima dele)
	var livre := sx - ex - 40.0
	var tgw := clampf(livre, 110.0, 150.0)
	var tr := _rotulo(_form, "TAG", Vector2(0, y), tgw)
	var dl: Label = null
	if _pode:
		dl = DZUI.label(_form, "De 2 a 4 letras ou números", Vector2.ZERO, 13, Color(0.55, 0.58, 0.62), false, true)
		tgw = clampf(ceilf(DZUI.largura(tr) + 10.0 + DZUI.largura(dl)) + 2.0, tgw, maxf(tgw, livre))
	var tx := roundf(ex + (sx - ex - tgw) * 0.5)
	tr.position.x = tx
	if _pode:
		dl.position = Vector2(tx + DZUI.largura(tr) + 10.0, roundf(y + _asc(tr) - _asc(dl)))    # na linha de base do TAG
		DZUI.cabe(dl, tgw - DZUI.largura(tr) - 10.0, 0.8)
		var tg := SC.campo(_form, Vector2(tx, cy), Vector2(tgw, 56), "TAG", 26)
		tg.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.5))
		tg.max_length = 4
		tg.text = String(_valor("tag"))
		tg.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tg.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
		tg.text_changed.connect(_tag_mudou)
		tg.text_submitted.connect(func(_t: String): _soltar_teclado())
		_campos["tag"] = tg
	else:
		_caixa_valor(Vector2(tx, cy), Vector2(tgw, 56), String(_valor("tag")), 26, true, true)
	# descrição e mural
	y = cy + 56.0 + 20.0
	_texto_longo("desc", "DESCRIÇÃO", "Conte como é o clã", Vector2(x0, y), w)
	y += 24.0 + 56.0 + 18.0
	_texto_longo("aviso", "MURAL", "Aviso para os membros (aparece no início e no chat)", Vector2(x0, y), w)
	# tipo de entrada
	y += 24.0 + 56.0 + 18.0
	_rotulo(_form, "TIPO DE ENTRADA", Vector2(x0, y), w)
	var bw := (w - 24.0) / 3.0
	for i in C.TIPOS.size():
		var t: String = C.TIPOS[i]
		_tipo_bts[t] = _tipo_bt(Vector2(x0 + i * (bw + 12.0), y + 24.0), Vector2(bw, 56), t)
	_tipo_dica = DZUI.label(_form, "", Vector2(x0 + 2.0, y + 24.0 + 56.0 + 8.0), 15, GREY, false, true)
	_tipo_dica.size = Vector2(w, 22)
	_pinta_tipo()
	# SALVAR (ou o aviso de que só o Líder e os Vice-líderes mudam)
	var by := H - 24.0 - 58.0
	if _pode:
		var sw := 236.0
		# dois botões no mesmo lugar (_atualiza_estado mostra um): dourado com o que salvar; apagado sem nada mudado
		# (cinza escuro, texto 45% branco, sem brilho; o toque ainda explica que não há o que salvar)
		_salvar = tela.botao(_form, Vector2(x0 + w - sw, by), Vector2(sw, 58), "SALVAR", "gold", _tocar_salvar, "", "check")
		_salvar_off = tela.botao(_form, Vector2(x0 + w - sw, by), Vector2(sw, 58), "SALVAR", "off", _tocar_salvar, "", "check")
		_cor_bt(_salvar_off, Color(1, 1, 1, 0.45))
		_estado_dot = DZUI.panel(_form, Vector2(x0, by + 24.0), Vector2(10, 10), GOLD, 5, Color(0, 0, 0, 0))
		_estado_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_estado = DZUI.label(_form, "", Vector2(x0 + 18.0, by), 16, GREY, false, true)
		_estado.size = Vector2(w - sw - 40.0, 58)
		_estado.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_estado.clip_text = true
		_estado.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		_salvar = null
		_salvar_off = null
		_estado = null
		var lp := DZUI.panel(_form, Vector2(x0, by + 4.0), Vector2(w, 50), Color(1, 1, 1, 0.04), 8, Color(1, 1, 1, 0.08))
		lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DZUI.icon(lp, "lock", Vector2(14, 12), 26, GOLD)
		var ll := DZUI.label(lp, "Só o Líder e os Vice-líderes mudam as configurações.", Vector2(52, 0), 17, TXT, false, true)
		ll.size = Vector2(w - 66.0, 50)
		ll.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(ll, w - 66.0, 0.75)
	_atualiza_estado()


func _linha_h(pai: Control, pos: Vector2, w: float) -> void:
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
	ln.position = pos
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(ln)


## altura da linha de base de um rótulo (do topo dele): para pôr letras de tamanhos diferentes na mesma linha
func _asc(l: Label) -> float:
	return l.get_theme_font("font").get_ascent(l.get_theme_font_size("font_size"))


## cor do texto e do ícone de um botão já feito (SC.botao / tela.botao)
func _cor_bt(b: Panel, cor: Color) -> void:
	var l := b.get_node_or_null("L") as Label
	if l:
		l.add_theme_color_override("font_color", cor)
	var i := b.get_node_or_null("I") as TextureRect
	if i:
		i.modulate = cor


## nome do campo (letra pequena e forte, cinza)
func _rotulo(pai: Control, txt: String, pos: Vector2, w: float) -> Label:
	var l := DZUI.label(pai, txt, pos, 14, GREY, false, true)
	DZUI.cabe(l, w)
	return l


## descrição / mural: o nome, o contador e o campo (ou o texto, para quem só vê)
func _texto_longo(k: String, titulo: String, dica: String, pos: Vector2, w: float) -> void:
	_rotulo(_form, titulo, pos, w - 90.0)
	if not _pode:
		var v := String(_valor(k))
		var cv := _caixa_valor(pos + Vector2(0, 24), Vector2(w, 56), v if v != "" else Game.t("Nada escrito"), 17, false, v != "")
		if v == "":
			cv.modulate.a = 0.6
		return
	var n := DZUI.label(_form, "", pos + Vector2(w - 90.0, 0), 14, GREY, false, true)
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.size = Vector2(90, 20)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_conts[k] = n
	var ed := SC.campo(_form, pos + Vector2(0, 24), Vector2(w, 56), dica, 20)
	ed.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.5))
	ed.max_length = C.DESC_MAX
	ed.text = String(_valor(k))
	SC.cabe_campo(ed, 20)
	ed.text_changed.connect(func(t: String): _texto_mudou(k, t))
	ed.text_submitted.connect(func(_t: String): _soltar_teclado())
	_campos[k] = ed
	_conta(k)


## valor só para ver (quem não é Líder nem Vice-líder)
func _caixa_valor(pos: Vector2, sz: Vector2, txt: String, fs: int, meio: bool, nao_traduz := true) -> Panel:
	var p := DZUI.panel(_form, pos, sz, Color(0.015, 0.02, 0.03, 0.7), 6, Color(1, 1, 1, 0.12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := DZUI.label(p, "", Vector2(16, 4), fs, Color.WHITE, false, meio)
	if nao_traduz:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if not meio else TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(sz.x - 32.0, sz.y - 8.0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if meio:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text = txt
	if not meio:
		DZUI.cabe_bloco(l, sz.y - 8.0, 0.82)
	return p


## nível mínimo: [–] 10 [+] (de 1 a 50)
func _stepper(pos: Vector2) -> void:
	var vb := DZUI.panel(_form, pos + Vector2(60, 0), Vector2(64, 56), Color(0.015, 0.02, 0.03, 0.96 if _pode else 0.7), 6,
		Color(1, 1, 1, 0.28 if _pode else 0.12))
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nmin_lb = DZUI.label(vb, str(int(_valor("nmin"))), Vector2.ZERO, 28, Color.WHITE, true)
	_nmin_lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_nmin_lb.size = Vector2(64, 56)
	_nmin_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nmin_lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i in 2:
		var b := DZUI.panel(_form, pos + Vector2(0 if i == 0 else 132, 0), Vector2(52, 56), Color(1, 1, 1, 0.07), 8,
			Color(1, 1, 1, 0.2))
		var l := DZUI.label(b, "−" if i == 0 else "+", Vector2.ZERO, 34, Color.WHITE, false, true)
		l.size = Vector2(52, 54)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if not _pode:
			b.modulate.a = 0.35
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		var passo := -1 if i == 0 else 1
		DZUI.hit(b, func(): _nmin(passo), "toque")


func _nmin(passo: int) -> void:
	var v := clampi(int(_valor("nmin")) + passo, 1, NMIN_MAX)
	if v == int(_valor("nmin")):
		DZUI.som("negado")
		return
	_ed["nmin"] = v
	_nmin_lb.text = str(v)
	_atualiza_estado()


## botão de um tipo de entrada (o escolhido fica dourado)
func _tipo_bt(pos: Vector2, sz: Vector2, t: String) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	b.add_theme_stylebox_override("panel", sb)
	_form.add_child(b)
	var l := DZUI.label(b, String(C.NOME_TIPO.get(t, t)), Vector2.ZERO, 19, Color.WHITE, false, true)   # negrito do corpo
	l.name = "L"
	var iw := 24.0
	var lw := minf(DZUI.largura(l), sz.x - iw - 34.0)
	var x := roundf((sz.x - (iw + 8.0 + lw)) * 0.5)
	var i := DZUI.icon(b, String(ICONE_TIPO.get(t, "team")), Vector2(x, (sz.y - iw) * 0.5), iw)
	i.name = "I"
	l.position = Vector2(x + iw + 8.0, 0)
	l.size = Vector2(lw + 4.0, sz.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, lw + 4.0)
	if _pode:
		DZUI.hit(b, func(): _escolher_tipo(t), "aba")
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _escolher_tipo(t: String) -> void:
	_ed["tipo"] = t
	_pinta_tipo()
	_atualiza_estado()


func _pinta_tipo() -> void:
	var atual := String(_valor("tipo"))
	for t in _tipo_bts:
		var b: Panel = _tipo_bts[t]
		var on: bool = t == atual
		var sb := b.get_theme_stylebox("panel") as StyleBoxFlat
		sb.bg_color = Color(1.0, 0.79, 0.2, 0.17) if on else Color(1, 1, 1, 0.04)
		sb.border_color = GOLD if on else Color(1, 1, 1, 0.16)
		sb.set_border_width_all(2 if on else 1)
		var cor := GOLD if on else Color(0.72, 0.74, 0.78)
		if not _pode and not on:
			cor = Color(0.5, 0.52, 0.56)
		(b.get_node("L") as Label).add_theme_color_override("font_color", cor)
		(b.get_node("I") as TextureRect).modulate = cor
		b.queue_redraw()
	if is_instance_valid(_tipo_dica):
		_tipo_dica.text = String(DICA_TIPO.get(atual, ""))
		SC.cabe_dica(_tipo_dica, 15)


# ---------------------------------------------------------------- o clã (direita)

func _montar_info() -> void:
	if is_instance_valid(_info):
		_info.get_parent().remove_child(_info)
		_info.queue_free()
	var rw := clampf(roundf(size.x * 0.34), 330.0, 420.0)
	var H := size.y
	_info = SC.caixa(_raiz, Vector2(size.x - rw, 0), Vector2(rw, H))
	var x0 := 22.0
	var w := rw - x0 * 2.0
	var xp := int(C.cla.get("xp", 0))
	var e := EMB.novo(int(C.cla.get("emb", 0)), int(C.cla.get("cor", 0)), 92.0)
	e.position = Vector2(roundf((rw - 92.0) * 0.5), 20)
	_info.add_child(e)
	# nome e [TAG] numa linha só, no meio; a TAG na mesma linha de base do nome
	var tg := DZUI.label(_info, "[" + String(C.cla.get("tag", "")) + "]", Vector2.ZERO, 19, GOLD, false, true)
	tg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var tw := ceilf(DZUI.largura(tg))
	var nm := DZUI.label(_info, String(C.cla.get("nome", "")), Vector2(x0, 116), 30, Color.WHITE, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, w - tw - 10.0, 0.7)
	var nmw := ceilf(minf(DZUI.largura(nm), w - tw - 10.0))
	nm.position.x = roundf(x0 + (w - nmw - 10.0 - tw) * 0.5)
	tg.position = Vector2(nm.position.x + nmw + 10.0, roundf(nm.position.y + _asc(nm) - _asc(tg)))
	# nível e a barra até o próximo: o texto conta os pontos dentro do nível, igual à barra (no último, cheia)
	var ly := 172.0
	var lv: int = C.nivel(xp)
	var fx: Vector2i = C.faixa(xp)
	var ll := DZUI.label(_info, Game.t("NÍVEL %d") % lv, Vector2(x0, ly), 21, Color.WHITE, true)
	ll.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var maximo := fx.y <= fx.x
	var pl := DZUI.label(_info, Game.t("NÍVEL MÁXIMO") if maximo else "%s / %s" % [_num(xp - fx.x), _num(fx.y - fx.x)],
		Vector2.ZERO, 14, GREY, false, true)
	pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pl.size = Vector2(w * 0.6, 20)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pl.position = Vector2(x0 + w * 0.4, roundf(ly + _asc(ll) - _asc(pl)))      # na linha de base do NÍVEL
	var bar := DZUI.panel(_info, Vector2(x0, ly + 34.0), Vector2(w, 8), Color(1, 1, 1, 0.1), 4, Color(0, 0, 0, 0))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fr := 1.0 if maximo else clampf(float(xp - fx.x) / maxf(1.0, float(fx.y - fx.x)), 0.0, 1.0)
	if fr > 0.0:
		var f := DZUI.panel(bar, Vector2.ZERO, Vector2(maxf(8.0, w * fr), 8), GOLD, 4, Color(0, 0, 0, 0))
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# números do clã
	var lider := String(((C.cla.get("m", {}) as Dictionary).get(String(C.cla.get("lider", "")), {}) as Dictionary).get("nome", ""))
	var itens := [["team", "Membros", "%d/%d" % [C.membros().size(), C.vagas(xp)]],
		["trophy", "Pontos da semana", _num(int(C.pontos_semana()))],
		["chart", "Pontos totais", _num(xp)],
		["star", "Líder", lider if lider != "" else "—"],
		["clock", "Criado em", _data(int(C.cla.get("t", 0)))]]
	var y := ly + 54.0
	for it in itens:
		DZUI.icon(_info, String(it[0]), Vector2(x0, y + 5.0), 20, GOLD)
		var kl := DZUI.label(_info, String(it[1]), Vector2(x0 + 30.0, y + 1.0), 16, GREY, false, false)
		kl.add_theme_font_override("font", Game.font_body)       # a mesma fonte do valor (as linhas de base alinham)
		var kw := minf(DZUI.largura(kl), w * 0.55)
		DZUI.cabe(kl, w * 0.55, 0.8)
		kl.size.y = 28
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var vl := DZUI.label(_info, String(it[2]), Vector2.ZERO, 16, Color.WHITE, false, true)
		vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var vw := w - 30.0 - kw - 12.0
		vl.size = Vector2(vw, 28)
		vl.position = Vector2(x0 + w - vw, y + 1.0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vl.clip_text = true
		vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		y += 32.0
	# SAIR DO CLÃ / DISSOLVER CLÃ (discreto: fundo escuro, borda e texto vermelhos, sem brilho)
	var by := H - 22.0 - 56.0
	var lider_eu: bool = C.meu_cargo() == 3
	var outros: int = C.membros().size() - 1
	if lider_eu:
		var d := SC.botao(_info, Vector2(x0, by), Vector2(w, 56), "DISSOLVER CLÃ", "dark", _perguntar_desfazer, "abrir", "alert")
		var dsb := d.get_theme_stylebox("panel") as StyleBoxFlat
		dsb.bg_color = Color(0.13, 0.07, 0.075, 0.95)
		dsb.border_color = Color(ERRO, 0.75)
		_cor_bt(d, ERRO)
		if outros > 0:
			by -= 56.0 + 12.0
			var s := SC.botao(_info, Vector2(x0, by), Vector2(w, 56), "SAIR DO CLÃ", "dark", _tocar_sair, "", "kick")
			s.modulate.a = 0.45
			var nl := DZUI.label(_info, "Passe a liderança antes de sair", Vector2.ZERO, 15, Color(1.0, 0.75, 0.55), false, true)
			var nw := minf(DZUI.largura(nl), w - 26.0)
			DZUI.cabe(nl, w - 26.0, 0.8)
			var ix := x0 + (w - nw - 26.0) * 0.5
			DZUI.icon(_info, "alert", Vector2(ix, by - 27.0), 18, Color(1.0, 0.75, 0.55))
			nl.position = Vector2(ix + 26.0, by - 28.0)
	else:
		SC.botao(_info, Vector2(x0, by), Vector2(w, 56), "SAIR DO CLÃ", "dark", _tocar_sair, "abrir", "kick")


static func _num(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


static func _data(t: int) -> String:
	if t <= 0:
		return "—"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(t + bias)
	return "%02d/%02d/%d" % [int(d.day), int(d.month), int(d.year)]


# ---------------------------------------------------------------- campos

func _tag_mudou(t: String) -> void:
	var ed: LineEdit = _campos.get("tag")
	var s: String = C.tag_limpa(t)
	if s != t:
		ed.text = s
		ed.caret_column = s.length()
	_ed["tag"] = s
	_marca(ed, false)
	_atualiza_estado()


func _texto_mudou(k: String, t: String) -> void:
	_ed[k] = t
	_marca(_campos.get(k), false)
	_conta(k)
	_atualiza_estado()


func _conta(k: String) -> void:
	var n: Label = _conts.get(k)
	var ed: LineEdit = _campos.get(k)
	if n == null or ed == null:
		return
	var c := ed.text.length()
	n.text = "%d/%d" % [c, C.DESC_MAX]
	n.add_theme_color_override("font_color", ERRO if c >= C.DESC_MAX else GREY)


## borda do campo vermelha (o que está errado) ou normal
func _marca(ed, erro: bool) -> void:
	if not (ed is LineEdit):
		return
	var sb := (ed as LineEdit).get_theme_stylebox("normal") as StyleBoxFlat
	if sb:
		sb.border_color = ERRO if erro else Color(1, 1, 1, 0.28)


func _atualiza_estado() -> void:
	if not is_instance_valid(_salvar) or not is_instance_valid(_estado):
		return
	var n := _mudados().size()
	_salvar.visible = n > 0
	if is_instance_valid(_salvar_off):
		_salvar_off.visible = n == 0
	_estado.text = "Alterações não salvas" if n > 0 else "Nenhuma alteração"
	_estado.add_theme_color_override("font_color", GOLD if n > 0 else Color(0.55, 0.58, 0.62))
	_estado_dot.visible = n > 0
	_estado.position.x = _estado_dot.position.x + (18.0 if n > 0 else 0.0)


# ---------------------------------------------------------------- salvar

func _tocar_salvar() -> void:
	if not _pode:
		return
	var campos := _mudados()
	if campos.is_empty():
		DZUI.som("negado")
		tela.aviso("Nenhuma alteração para salvar")
		return
	if campos.has("tag"):
		var e: String = C.tag_invalida(String(campos.tag))
		if e != "":
			_marca(_campos.get("tag"), true)
			DZUI.som("negado")
			tela.aviso(e)
			return
	for k in ["desc", "aviso"]:
		if campos.has(k) and SC.nome_feio(String(campos[k])):
			_marca(_campos.get(k), true)
			DZUI.som("negado")
			tela.aviso("Esse texto não é permitido")
			return
	_soltar_teclado()
	tela.carregando(true)
	var r: Dictionary = await C.salvar_ajustes(campos)
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	_ed.clear()
	DZUI.som("confirmar")
	tela.aviso("Configurações salvas")
	if C.tem_cla():
		_montar()


func _falhou(r: Dictionary) -> void:
	DZUI.som("negado")
	var e := String(r.get("erro", ""))
	if e != "":
		tela.aviso(e)


# ---------------------------------------------------------------- sair / dissolver

func _tocar_sair() -> void:
	if C.meu_cargo() == 3 and C.membros().size() > 1:
		DZUI.som("negado")
		tela.aviso("Passe a liderança antes de sair")
		return
	var nome := String(C.cla.get("nome", ""))
	tela.pergunta("SAIR DO CLÃ", Game.t("Sair do clã %s?") % nome,
		[["CANCELAR", "close", "dark", Callable()], ["SAIR DO CLÃ", "kick", "red", func(): _sair(nome)]])


func _sair(nome: String) -> void:
	tela.carregando(true)
	var r: Dictionary = await C.sair()
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	DZUI.som("confirmar")
	tela.aviso(Game.t("Você saiu do clã %s.") % nome)
	tela.recarregar()


func _perguntar_desfazer() -> void:
	var nome := String(C.cla.get("nome", ""))
	var outros: int = C.membros().size() - 1
	var txt := Game.t("Desfazer o clã %s? Todos os membros saem e o clã deixa de existir.") % nome if outros > 0 \
		else Game.t("Desfazer o clã %s? O clã deixa de existir.") % nome
	tela.pergunta("DISSOLVER CLÃ", txt, [["CANCELAR", "close", "dark", Callable()],
		["DISSOLVER", "alert", "red", func(): _confirmar_desfazer(nome)]])


func _confirmar_desfazer(nome: String) -> void:
	tela.pergunta("TEM CERTEZA?", "Essa ação não pode ser desfeita.", [["CANCELAR", "close", "dark", Callable()],
		["DISSOLVER", "alert", "red", func(): _desfazer(nome)]])


func _desfazer(nome: String) -> void:
	tela.carregando(true)
	var r: Dictionary = await C.desfazer()
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	DZUI.som("confirmar")
	tela.aviso(Game.t("O clã %s foi desfeito.") % nome)
	tela.recarregar()


# ---------------------------------------------------------------- emblema

func _editar_emblema() -> void:
	_soltar_teclado()
	_fechar_jan()
	var vs: Vector2 = tela.vs
	var w := minf(1260.0, vs.x - 80.0)      # largo: os símbolos em 2 linhas e as cores numa (cabe sem rolar)
	var h := minf(640.0, vs.y - 40.0)
	_jan = CanvasLayer.new()
	var ly = tela.get("layer")
	_jan.layer = (int(ly) + 1) if ly != null else 20
	add_child(_jan)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.theme = tela.tema()                  # outro CanvasLayer: sem o tema da tela os textos caíam na letra padrão
	_jan.add_child(dim)
	var box := DZUI.panel(dim, ((vs - Vector2(w, h)) * 0.5).round(), Vector2(w, h), Color(0.04, 0.05, 0.065, 0.98), 10,
		Color(1, 0.79, 0.2, 0.7))
	var sb := box.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_width_top = 4
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	SC.titulo_secao(box, "paint", "EMBLEMA DO CLÃ", Vector2(26, 22), w - 130.0)
	var x := DZUI.panel(box, Vector2(w - 72, 16), Vector2(54, 54), Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.18))
	DZUI.icon(x, "close", Vector2(15, 15), 24)
	DZUI.hit(x, _fechar_jan, "fechar")
	_linha_h(box, Vector2(26, 82), w - 52.0)
	var st := {"e": int(_valor("emb")), "c": int(_valor("cor"))}
	var by := h - 24.0 - 58.0
	var ah := by - 18.0 - 98.0
	# prévia (esquerda)
	var pw := 236.0
	var pv := DZUI.panel(box, Vector2(26, 98), Vector2(pw, ah), Color(1, 1, 1, 0.035), 10, Color(1, 1, 1, 0.08))
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ps := minf(150.0, pw - 40.0)
	var prev := EMB.novo(st.e, st.c, ps)
	prev.position = Vector2(roundf((pw - ps) * 0.5), maxf(16.0, ah * 0.5 - ps * 0.5 - 40.0))
	pv.add_child(prev)
	var pn := DZUI.label(pv, String(C.cla.get("nome", "")), Vector2(10, prev.position.y + ps + 14.0), 24, Color.WHITE, true)
	pn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pn.size = Vector2(pw - 20.0, 34)
	pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(pn, pw - 20.0, 0.7)
	var tg := DZUI.label(pv, "[" + C.tag_limpa(String(_valor("tag"))) + "]", Vector2(10, pn.position.y + 36.0), 18, GOLD, false, true)
	tg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tg.size = Vector2(pw - 20.0, 24)
	tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# seletor de forma, símbolo e cor (rola se ficar mais alto que o espaço)
	var sx := 26.0 + pw + 22.0
	var sw := w - sx - 26.0
	var sc := ScrollContainer.new()
	sc.position = Vector2(sx, 98)
	sc.size = Vector2(sw, ah)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	tela.esmaecer(sc)                        # sombra em cima/embaixo quando rola (a cor sai do fundo da janela)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(holder)
	var sel: Control = EMB.seletor(holder, Vector2.ZERO, sw - 14.0, st.e, st.c, func(e: int, c: int):
		st.e = e
		st.c = c
		prev.mudar(e, c))
	# rolando, 14 de folga no fim: a última linha não fica embaixo da sombra (cabendo, nada muda e não rola)
	holder.custom_minimum_size = Vector2(sw - 14.0, sel.size.y + (14.0 if sel.size.y > ah else 0.0))
	# CANCELAR e USAR
	SC.botao(box, Vector2(w - 26.0 - 230.0, by), Vector2(230, 58), "USAR", "gold", func(): _usar_emblema(int(st.e), int(st.c)),
		"confirmar", "check")
	SC.botao(box, Vector2(w - 26.0 - 230.0 - 16.0 - 210.0, by), Vector2(210, 58), "CANCELAR", "dark", _fechar_jan, "fechar", "close")
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 0.94
	box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _usar_emblema(e: int, c: int) -> void:
	_ed["emb"] = e
	_ed["cor"] = c
	if is_instance_valid(_emb_prev):
		_emb_prev.mudar(e, c)
	_fechar_jan()
	_atualiza_estado()


func _fechar_jan() -> void:
	if is_instance_valid(_jan):
		_jan.queue_free()
	_jan = null


# ---------------------------------------------------------------- teclado

func _soltar_teclado() -> void:
	var f := _focado()
	if f:
		f.release_focus()
	if _tem_teclado:
		DisplayServer.virtual_keyboard_hide()


## tocar fora dos campos fecha o teclado
func _toque_fundo(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		_soltar_teclado()


## teclado do celular aberto: a aba sobe para o campo que está sendo digitado ficar à vista
func _process(dt: float) -> void:
	if not is_instance_valid(_raiz):
		return
	var alvo := 0.0
	var kh := teclado_teste
	if _tem_teclado:
		kh = maxf(kh, float(DisplayServer.virtual_keyboard_get_height()))
	var f := _focado()
	if kh > 0.0 and f is LineEdit and f.is_visible_in_tree():
		var ws := Vector2(DisplayServer.window_get_size())
		var vs: Vector2 = tela.vs
		var khv := kh * vs.y / maxf(1.0, ws.y)
		var fim := f.get_global_rect().end.y - _raiz.position.y + 24.0
		alvo = minf(0.0, vs.y - khv - 10.0 - fim)
	_raiz.position.y = lerpf(_raiz.position.y, alvo, minf(1.0, dt * 12.0))
