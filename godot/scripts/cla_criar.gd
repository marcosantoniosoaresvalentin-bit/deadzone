## CRIAR CLÃ (aba da tela CLÃ, para quem ainda não tem clã): o formulário do clã novo.
##  - esquerda (fixa): a prévia ao vivo (emblema grande, nome, [TAG], entrada e nível mínimo), o saldo de Moedas DZ (sem
##    moedas suficientes: quanto falta e RECARGA) e o botão CRIAR CLÃ com o preço (GRÁTIS para a equipe): dourado só com
##    o nome e a TAG valendo e Moedas DZ que bastem; senão apagado, e o toque explica o que falta;
##  - direita (rola): NOME DO CLÃ (as regras conferidas na hora e, parado de digitar, se o nome está livre), TAG (2 a 4
##    letras ou números, sempre maiúsculas), EMBLEMA (forma, símbolo e cor: cla_emblema.gd seletor), DESCRIÇÃO
##    (opcional, até 120), TIPO DE ENTRADA (livre, com pedido, só convite) e NÍVEL MÍNIMO da conta (1 a 50; segurar o
##    botão repete).
## CRIAR confere tudo (o que está errado fica vermelho embaixo do campo), confirma, cria na nuvem (Cla.criar) com a roda
## girando e, deu certo, refaz as abas (abre o início do clã novo). Sem Moedas DZ: o aviso e a RECARGA (saguão _shop).
## Teclado do celular aberto: a lista ganha espaço embaixo e rola até o campo ficar à vista acima do teclado.
extends Control

const T := preload("res://scripts/cla_tela.gd")
const SC := preload("res://scripts/sala_criar.gd")
const TEMA := preload("res://scripts/ui_tema.gd")
const EMB := preload("res://scripts/cla_emblema.gd")
const CL := preload("res://scripts/cla.gd")
const RANKS := preload("res://scripts/ranks.gd")
const MOEDA := "res://assets/ui/moeda_dz_loja.png"
const GOLD := TEMA.AMBAR
const GREY := TEMA.TEXTO_2
const TXT := TEMA.TEXTO
const ERRO := TEMA.VERMELHO_CLARO
const VERDE := TEMA.VERDE_CLARO
const INK := TEMA.TINTA
const APAGADO := TEMA.TEXTO_3              # texto do botão desligado (o mesmo do estilo "off" do cla_tela.botao)
const DICA_COR := Color(0.7, 0.725, 0.7, 0.62)   # dica dentro do campo vazio (TEXTO_2 do TEMA, a do campo)
const NOME_MAX := 16
const TAG_MAX := 4
const NIVEL_MAX := 50
const ESPERA_NOME := 0.6           # segundos parado de digitar antes de conferir se o nome está livre
## [tipo, ícone, explicação]
const TIPOS := [["aberto", "globe", "Qualquer jogador entra na hora."],
	["pedido", "mail", "Quem quiser entrar pede e um oficial aceita."],
	["fechado", "lock", "Só entra quem for convidado."]]
const DICA_NOME := "De 3 a 16 caracteres. Cada clã tem um nome único."
const DICA_TAG := "De 2 a 4 letras ou números"
const DICA_DESC := "Opcional. Aparece para quem procura um clã."

var tela                           # cla_tela.gd
var C: Node
var teclado_teste := 0.0           # testes no computador: altura do teclado do celular (pixels da janela)

var _emb := 0
var _cor := 0
var _tipo := "aberto"
var _nmin := 1
# esquerda
var _esq: Panel
var _prev_emb: Control
var _prev_nome: Label
var _prev_tag: Label
var _prev_chips: Control
var _saldo_box: Control
var _saldo_visto := -999999
var _bt_criar: Panel
var _bt_txt: Label                 # "CRIAR CLÃ" no botão
var _bt_et: Panel                  # etiqueta escura do preço
var _bt_moeda: TextureRect         # moeda da etiqueta (null de graça)
var _bt_preco: Label               # o preço (ou GRÁTIS)
var _bt_cor_preco := Color.WHITE   # cor do preço com o botão ligado
# direita
var _scroll: ScrollContainer
var _form: Control
var _form_h := 0.0
var _espaco := 0.0                 # espaço embaixo da lista enquanto o teclado está aberto
var _nome: LineEdit
var _nome_n: Label
var _nome_dica: Label
var _nome_ic: Control
var _tag: LineEdit
var _tag_n: Label
var _tag_dica: Label
var _tag_ic: Control
var _desc: LineEdit
var _desc_n: Label
var _desc_dica: Label
var _tipos := {}                   # tipo -> cartão
var _nv_val: Label
var _nv_rank: TextureRect
var _nv_nome: Label
var _nv_menos: Panel
var _nv_mais: Panel
# nome livre?
var _livre := ""                   # "" | "conferindo" | "livre" | "existe" | "erro"
var _livre_nome := ""
var _espera := -1.0
var _ticket := 0
# segurar o - / + repete
var _rep := 0
var _rep_t := 0.0
var _rep_bt: BaseButton
var _criando := false
var _t := 0.0
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)


func montar() -> void:
	C = tela.C
	_emb = EMB.cod(0, 0)
	_cor = 0
	var W := size.x
	var H := size.y
	var lw := clampf(roundf(W * 0.3), 290.0, 380.0)
	_esquerda(Vector2.ZERO, Vector2(lw, H))
	_direita(Vector2(lw + 16.0, 0), Vector2(W - lw - 16.0, H))
	_nome_mudou("")
	_tag_mudou("")
	_desc_mudou("")
	_pinta_tipos()
	_passo(0)
	_atualiza_previa()


func sair() -> void:
	if _tem_teclado:
		DisplayServer.virtual_keyboard_hide()


# ---------------- esquerda: prévia, saldo e CRIAR ----------------

func _esquerda(pos: Vector2, sz: Vector2) -> void:
	_esq = SC.caixa(self, pos, sz)
	_esq.clip_contents = true
	var w := sz.x
	var x0 := 22.0
	var cw := w - x0 * 2.0
	SC.titulo_secao(_esq, "eye", "PRÉVIA", Vector2(x0, 18), cw)
	var gl := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.75, 0.2, 0.3))
	gr.set_color(1, Color(1.0, 0.75, 0.2, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gl.texture = gt
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.position = Vector2(roundf(w * 0.5 - 130.0), 141.0 - 130.0)
	gl.size = Vector2(260, 260)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_esq.add_child(gl)
	_prev_emb = EMB.novo(_emb, _cor, 150.0)
	_prev_emb.position = Vector2(roundf((w - 150.0) * 0.5), 66)
	_prev_emb.pivot_offset = Vector2(75, 75)
	_esq.add_child(_prev_emb)
	_prev_nome = T.rotulo(_esq, "", Vector2(x0, 224), 30, Color.WHITE, true)
	_prev_nome.clip_text = true                # antes do tamanho: o Label não cresce para o lado com o nome comprido
	_prev_nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_prev_nome.size = Vector2(cw, 42)
	_prev_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prev_tag = T.rotulo(_esq, "", Vector2(x0, 266), 19, GOLD, false, true)
	_prev_tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_prev_tag.clip_text = true
	_prev_tag.size = Vector2(cw, 26)
	_prev_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prev_chips = Control.new()
	_prev_chips.position = Vector2(0, 302)
	_prev_chips.size = Vector2(w, 26)
	_prev_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_esq.add_child(_prev_chips)
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.24)
	ln.position = Vector2(x0, 346)
	ln.size = Vector2(cw, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_esq.add_child(ln)
	_saldo_box = Control.new()
	_saldo_box.position = Vector2(0, 358)
	_saldo_box.size = Vector2(w, sz.y - 358.0 - 22.0 - 72.0 - 10.0)
	_saldo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_esq.add_child(_saldo_box)
	_bt_criar = _botao_criar(_esq, Vector2(x0, sz.y - 22.0 - 72.0), Vector2(cw, 72))
	_monta_saldo()


## o botão CRIAR CLÃ com o preço numa etiqueta escura (moeda DZ e o número; GRÁTIS para a equipe). As cores vêm do
## _pinta_criar: dourado quando dá para criar, apagado quando não (o toque, aí, explica o que falta)
func _botao_criar(pai: Control, pos: Vector2, sz: Vector2) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	b.add_theme_stylebox_override("panel", TEMA.caixa_botao("principal", "normal"))
	pai.add_child(b)
	var pr := int(C.preco())
	var l := T.rotulo(b, "CRIAR CLÃ", Vector2.ZERO, 30, INK, true)
	_bt_txt = l
	var et := Panel.new()
	et.add_theme_stylebox_override("panel", _caixa_preco(true))
	et.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(et)
	_bt_et = et
	var eh := sz.y - 24.0
	var ex := 10.0
	_bt_moeda = null
	if pr > 0:
		var m := TextureRect.new()
		m.texture = load(MOEDA)
		m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.position = Vector2(7, roundf((eh - 32.0) * 0.5))
		m.size = Vector2(32, 32)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		et.add_child(m)
		_bt_moeda = m
		ex = 46.0
	_bt_cor_preco = Color(1, 0.93, 0.72) if pr > 0 else VERDE
	var pl := T.rotulo(et, T.num(pr) if pr > 0 else "GRÁTIS", Vector2(ex, 0), 25, _bt_cor_preco, true)
	_bt_preco = pl
	if pr > 0:
		pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var plw := DZUI.largura(pl)
	pl.size = Vector2(plw + 4.0, eh)
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ew := ex + plw + 14.0
	et.size = Vector2(ew, eh)
	DZUI.cabe(l, sz.x - 44.0 - ew - 14.0, 0.62)
	var lw := minf(DZUI.largura(l), sz.x - 44.0 - ew - 14.0)
	var x := roundf((sz.x - (lw + 14.0 + ew)) * 0.5)
	l.position = Vector2(x, 0)
	l.size = Vector2(lw + 4.0, sz.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	et.position = Vector2(x + lw + 14.0, 12)
	var h := DZUI.hit(b, _tocar_criar, "")
	h.button_down.connect(func():
		if is_instance_valid(b) and _pode_criar():
			b.add_theme_stylebox_override("panel", TEMA.caixa_botao("principal", "pressed")))
	h.button_up.connect(_pinta_criar)
	TEMA.animar_toque(h, b)
	return b


## etiqueta do preço dentro do CRIAR (escura no botão aceso; quase transparente no apagado)
static func _caixa_preco(on: bool) -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [6, 0, 6, 0], "borda": 0.0, "cor_topo": Color(TEMA.TINTA, 0.86 if on else 0.3),
		"cor_base": Color(TEMA.TINTA, 0.92 if on else 0.3), "margens": [0, 0]})


## CRIAR dourado (com brilho) só quando o nome e a TAG valem e as Moedas DZ bastam para o preço; senão apagado: cinza
## escuro, texto apagado, sem brilho (o mesmo jeito do estilo "off" do cla_tela.botao). Chamado a cada mudança dos
## campos, da conferência do nome e do saldo
func _pinta_criar() -> void:
	if not is_instance_valid(_bt_criar):
		return
	var on := _pode_criar()
	_bt_criar.modulate = Color.WHITE
	_bt_criar.add_theme_stylebox_override("panel", TEMA.caixa_botao("principal", "normal" if on else "disabled"))
	if is_instance_valid(_bt_txt):
		_bt_txt.add_theme_color_override("font_color", INK if on else APAGADO)
	if is_instance_valid(_bt_et):
		_bt_et.add_theme_stylebox_override("panel", _caixa_preco(on))
	if is_instance_valid(_bt_moeda):
		_bt_moeda.modulate = Color.WHITE if on else Color(0.6, 0.6, 0.6, 0.55)
	if is_instance_valid(_bt_preco):
		_bt_preco.add_theme_color_override("font_color", _bt_cor_preco if on else APAGADO)
	_bt_criar.queue_redraw()


## dá para criar? (o nome e a TAG passam nas mesmas regras que o CRIAR confere e as Moedas DZ bastam; equipe: preço 0)
func _pode_criar() -> bool:
	var er := _erros_campos()
	return String(er[0]) == "" and String(er[1]) == "" and int(C.saldo_dz()) >= int(C.preco())


## [erro do nome, erro da TAG] ("" = serve): o que o CRIAR confere antes de perguntar
func _erros_campos() -> Array:
	var nm := SC.limpar_nome(_nome.text) if _nome else ""
	var tg := CL.tag_limpa(_tag.text) if _tag else ""
	var en := "Digite o nome do clã" if nm == "" else CL.nome_invalido(nm)
	if en == "" and _livre == "existe" and _livre_nome == nm:
		en = "Esse nome já existe"
	var et := "Digite a TAG do clã" if tg == "" else CL.tag_invalida(tg)
	return [en, et]


## saldo de Moedas DZ; sem o bastante: quanto falta e a RECARGA (o CRIAR fica apagado); com: o que o clã novo tem
func _monta_saldo() -> void:
	_saldo_visto = int(C.saldo_dz())
	for c in _saldo_box.get_children():
		_saldo_box.remove_child(c)
		c.queue_free()
	var w := _saldo_box.size.x
	var x0 := 22.0
	var cw := w - x0 * 2.0
	var pr := int(C.preco())
	var saldo := _saldo_visto
	var falta := pr > saldo
	var sl := T.rotulo(_saldo_box, "SEU SALDO", Vector2(x0, 6), 15, GREY, false, true)
	DZUI.cabe(sl, cw * 0.5)
	var vl := T.rotulo(_saldo_box, T.num(saldo), Vector2.ZERO, 26, ERRO if falta else Color.WHITE, true)
	vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var vw := DZUI.largura(vl)
	vl.position = Vector2(x0 + cw - vw, -2)
	var m := TextureRect.new()
	m.texture = load(MOEDA)
	m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.position = Vector2(x0 + cw - vw - 36.0, 0)
	m.size = Vector2(30, 30)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_saldo_box.add_child(m)
	if falta:
		var fl := T.rotulo(_saldo_box, Game.t("Faltam %d Moedas DZ para criar o clã") % (pr - saldo), Vector2(x0, 42), 16, ERRO,
			false, true)
		fl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(fl, cw)
		T.botao(_saldo_box, Vector2(x0, 76), Vector2(cw, 56), "COMPRAR DZ", "gold", _recarga, "abrir", "plus")
	else:
		var itens := [["star", "Você será o Líder do clã"], ["team", Game.t("%d vagas para começar") % int(CL.VAGAS[0])]]
		for i in itens.size():
			var y := 48.0 + i * 32.0
			DZUI.icon(_saldo_box, String(itens[i][0]), Vector2(x0, y), 22, TEMA.VERDE_CLARO)
			var il := T.rotulo(_saldo_box, String(itens[i][1]), Vector2(x0 + 32.0, y), 16, TXT, false, true)
			if i == 1:
				il.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			DZUI.cabe(il, cw - 32.0)
	_pinta_criar()


func _recarga() -> void:
	var lb = tela.lobby
	if is_instance_valid(lb) and lb.has_method("_shop"):
		lb.call("_shop", "dz")
	else:
		DZUI.som("negado")
		tela.aviso("Abra a LOJA no saguão para fazer uma recarga")


## a prévia: emblema, nome, TAG e as etiquetas da entrada e do nível mínimo
func _atualiza_previa() -> void:
	if not is_instance_valid(_prev_nome):
		return
	_prev_emb.call("mudar", _emb, _cor)
	var nm := SC.limpar_nome(_nome.text) if _nome else ""
	var cw := _esq.size.x - 44.0
	_prev_nome.add_theme_font_size_override("font_size", 30)
	_prev_nome.position.y = 224.0              # DZUI.cabe desce o Label quando diminui a letra: volta antes de medir
	if nm != "":
		_prev_nome.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_prev_nome.text = nm
		_prev_nome.add_theme_color_override("font_color", Color.WHITE)
	else:
		_prev_nome.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
		_prev_nome.text = "Nome do clã"
		_prev_nome.add_theme_color_override("font_color", TEMA.TEXTO_3)
	DZUI.cabe(_prev_nome, cw, 0.65)
	var tg := CL.tag_limpa(_tag.text) if _tag else ""
	_prev_tag.text = "[%s]" % (tg if tg != "" else "TAG")
	_prev_tag.add_theme_color_override("font_color", GOLD if tg != "" else Color(TEMA.AMBAR, 0.45))
	for c in _prev_chips.get_children():
		_prev_chips.remove_child(c)
		c.queue_free()
	var p1 := T.pilula(_prev_chips, String(CL.NOME_TIPO.get(_tipo, _tipo)), Vector2.ZERO, T.cor_tipo(_tipo))
	var p2 := T.pilula(_prev_chips, Game.t("Nível mínimo: %d") % _nmin, Vector2.ZERO, GREY, 14, 26.0, false)
	if p1.size.x + 8.0 + p2.size.x > _prev_chips.size.x - 24.0:
		# não coube por extenso (outras línguas): a forma curta
		_prev_chips.remove_child(p2)
		p2.queue_free()
		p2 = T.pilula(_prev_chips, Game.t("Nível mín. %d") % _nmin, Vector2.ZERO, GREY, 14, 26.0, false)
	var tot := p1.size.x + 8.0 + p2.size.x
	if tot > _prev_chips.size.x - 24.0:
		p2.visible = false
		tot = p1.size.x
	var x := roundf((_prev_chips.size.x - tot) * 0.5)
	p1.position.x = x
	p2.position.x = x + p1.size.x + 8.0


# ---------------- direita: o formulário ----------------

func _direita(pos: Vector2, sz: Vector2) -> void:
	var p := SC.caixa(self, pos, sz)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(6, 8)
	_scroll.size = Vector2(sz.x - 12.0, sz.y - 16.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(_scroll)
	T.esmaecer(_scroll)                # sombra embaixo (e em cima, rolada): avisa que o formulário continua
	_form = Control.new()
	_form.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_form)
	var fw := _scroll.size.x - 14.0
	var x0 := 18.0
	var cw := fw - x0 * 2.0
	var y := 12.0
	# nome e TAG (lado a lado na tela larga)
	if cw >= 700.0:
		var tw := 250.0
		_secao_nome(x0, y, cw - tw - 22.0)
		_secao_tag(x0 + cw - tw, y, tw)
		y += 152.0
	else:
		_secao_nome(x0, y, cw)
		y += 152.0
		_secao_tag(x0, y, minf(cw, 320.0))
		y += 152.0
	# emblema (título mais junto do seletor e menos vão depois: mais formulário à vista)
	_titulo(_form, "paint", "EMBLEMA", Vector2(x0, y), cw)
	y += 40.0
	var sel: Control = EMB.seletor(_form, Vector2(x0, y), cw, _emb, _cor, _emb_mudou)
	y += maxf(60.0, sel.size.y) + 22.0
	# descrição
	_secao_desc(x0, y, cw)
	y += 152.0
	# tipo de entrada
	_titulo(_form, "entrada", "TIPO DE ENTRADA", Vector2(x0, y), cw)
	y += 42.0
	var gap := 12.0
	var tw3 := floorf((cw - gap * 2.0) / 3.0)
	for i in TIPOS.size():
		var t: Array = TIPOS[i]
		_tipos[String(t[0])] = _cartao_tipo(Vector2(x0 + i * (tw3 + gap), y), Vector2(tw3, 108), t)
	y += 108.0 + 26.0
	# nível mínimo
	_titulo(_form, "user", "NÍVEL MÍNIMO", Vector2(x0, y), cw)
	y += 42.0
	_stepper(x0, y, cw)
	y += 62.0 + 10.0
	var nd := T.rotulo(_form, "Quem tiver nível menor não consegue entrar nem pedir para entrar.", Vector2(x0 + 2.0, y), 15, GREY,
		false, true)
	nd.size = Vector2(cw, 22)
	SC.cabe_dica(nd, 15)
	y += 22.0 + 24.0                   # folga no fim: rolada até o fim, a última linha não fica embaixo da sombra
	_form_h = y
	_form.custom_minimum_size = Vector2(fw, _form_h)


func _titulo(pai: Control, icone: String, texto: String, pos: Vector2, w: float) -> Label:
	return SC.titulo_secao(pai, icone, texto, pos, w)


func _contador(pos: Vector2) -> Label:
	var l := T.rotulo(_form, "", pos, 16, GREY, false, true)
	l.size = Vector2(90, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


func _dica(pos: Vector2, w: float) -> Label:
	var l := T.rotulo(_form, "", pos, 16, GREY, false, true)
	l.size = Vector2(w, 24)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _icone_dica(pos: Vector2) -> Control:
	var c := Control.new()
	c.position = pos
	c.size = Vector2(22, 22)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_form.add_child(c)
	return c


func _secao_nome(x: float, y: float, w: float) -> void:
	_titulo(_form, "edit", "NOME DO CLÃ", Vector2(x, y), w - 90.0)
	_nome_n = _contador(Vector2(x + w - 90.0, y + 6.0))
	_nome = SC.campo(_form, Vector2(x, y + 42.0), Vector2(w, 62), "Nome do clã")
	_nome.add_theme_color_override("font_placeholder_color", DICA_COR)
	_nome.max_length = NOME_MAX
	_nome.text_changed.connect(_nome_mudou)
	_nome.text_submitted.connect(func(_t: String): _tag.grab_focus())
	_nome_ic = _icone_dica(Vector2(x + 2.0, y + 113.0))
	_nome_dica = _dica(Vector2(x + 2.0, y + 112.0), w - 2.0)


func _secao_tag(x: float, y: float, w: float) -> void:
	_titulo(_form, "id", "TAG", Vector2(x, y), w - 70.0)
	_tag_n = _contador(Vector2(x + w - 90.0, y + 6.0))
	_tag = SC.campo(_form, Vector2(x, y + 42.0), Vector2(w, 62), "TAG")
	_tag.add_theme_color_override("font_placeholder_color", DICA_COR)
	_tag.max_length = TAG_MAX + 2
	_tag.text_changed.connect(_tag_mudou)
	_tag.text_submitted.connect(func(_t: String): _soltar_teclado())
	_tag_ic = _icone_dica(Vector2(x + 2.0, y + 113.0))
	_tag_dica = _dica(Vector2(x + 2.0, y + 112.0), w - 2.0)


func _secao_desc(x: float, y: float, w: float) -> void:
	_titulo(_form, "doc", "DESCRIÇÃO", Vector2(x, y), w - 90.0)
	_desc_n = _contador(Vector2(x + w - 90.0, y + 6.0))
	_desc = SC.campo(_form, Vector2(x, y + 42.0), Vector2(w, 62), "Conte como é o seu clã", 22)
	_desc.add_theme_color_override("font_placeholder_color", DICA_COR)
	_desc.max_length = CL.DESC_MAX
	_desc.text_changed.connect(_desc_mudou)
	_desc.text_submitted.connect(func(_t: String): _soltar_teclado())
	_desc_dica = _dica(Vector2(x + 2.0, y + 112.0), w - 2.0)


## cartão de um tipo de entrada (o escolhido fica dourado, com o certinho)
func _cartao_tipo(pos: Vector2, sz: Vector2, t: Array) -> Panel:
	var tipo := String(t[0])
	var c := Panel.new()
	c.position = pos
	c.size = sz
	c.add_theme_stylebox_override("panel", T.caixa_linha())
	_form.add_child(c)
	var ic := DZUI.icon(c, String(t[1]), Vector2(14, 15), 26)
	ic.name = "I"
	var tl := T.rotulo(c, String(CL.NOME_TIPO.get(tipo, tipo)), Vector2(48, 15), 19, Color.WHITE, false, true)
	tl.name = "T"
	DZUI.cabe(tl, sz.x - 48.0 - 40.0)
	var dl := T.rotulo(c, "", Vector2(14, 48), 14, GREY, false, true)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.size = Vector2(sz.x - 26.0, 54)
	dl.text = String(t[2])
	DZUI.cabe_bloco(dl, 54.0)
	var ok := Panel.new()
	ok.position = Vector2(sz.x - 34.0, 12)
	ok.size = Vector2(24, 24)
	ok.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ok.add_theme_stylebox_override("panel", TEMA.caixa_badge(TEMA.VERDE_CLARO, {"chanfros": [7, 7, 7, 7]}))
	c.add_child(ok)
	DZUI.icon(ok, "check", Vector2(4, 4), 16, INK)
	ok.name = "OK"
	DZUI.hit(c, func(): _escolhe_tipo(tipo), "aba")
	return c


func _escolhe_tipo(tipo: String) -> void:
	_tipo = tipo
	_pinta_tipos()
	_atualiza_previa()


func _pinta_tipos() -> void:
	for k in _tipos:
		var c: Panel = _tipos[k]
		var on: bool = k == _tipo
		var cor := T.cor_tipo(String(k))
		c.add_theme_stylebox_override("panel", T.caixa_linha(TEMA.VERDE_CLARO, true) if on else T.caixa_linha())
		(c.get_node("I") as TextureRect).modulate = cor if on else TEMA.TEXTO_2
		(c.get_node("T") as Label).add_theme_color_override("font_color", TEMA.TEXTO if on else TEMA.TEXTO_2)
		var ok := c.get_node("OK") as Panel
		ok.visible = on


## nível mínimo: - valor + (segurar repete) e a patente desse nível
func _stepper(x: float, y: float, cw: float) -> void:
	_nv_menos = _bt_passo(Vector2(x, y), -1)
	var vb := TEMA.painel(_form, Vector2(x + 70.0, y), Vector2(132, 62), "escuro")
	vb.add_theme_stylebox_override("panel", TEMA.caixa_campo("normal"))
	_nv_val = T.rotulo(vb, "1", Vector2.ZERO, 34, Color.WHITE, true)
	_nv_val.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_nv_val.size = Vector2(132, 62)
	_nv_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nv_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_nv_mais = _bt_passo(Vector2(x + 212.0, y), 1)
	var rx := x + 212.0 + 62.0 + 26.0
	if cw - (rx - x) >= 180.0:
		_nv_rank = TextureRect.new()
		_nv_rank.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_nv_rank.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_nv_rank.position = Vector2(rx, y + 3.0)
		_nv_rank.size = Vector2(56, 56)
		_nv_rank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_form.add_child(_nv_rank)
		_nv_nome = T.rotulo(_form, "", Vector2(rx + 64.0, y + 6.0), 20, Color.WHITE, true)
		_nv_nome.set_meta("y0", y + 6.0)
		_nv_nome.size = Vector2(cw - (rx - x) - 64.0, 30)
		var cap := T.rotulo(_form, "Patente mínima da conta", Vector2(rx + 64.0, y + 36.0), 14, GREY, false, true)
		DZUI.cabe(cap, cw - (rx - x) - 64.0)


func _bt_passo(pos: Vector2, d: int) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = Vector2(62, 62)
	_form.add_child(b)
	if d > 0:
		DZUI.icon(b, "plus", Vector2(17, 17), 28, TEMA.TEXTO)
	else:
		var bar := ColorRect.new()
		bar.color = TEMA.TEXTO
		bar.position = Vector2(19, 29)
		bar.size = Vector2(24, 4)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bar)
	var h := DZUI.hit(b, func(): pass, "toque")
	h.button_down.connect(func():
		_passo(d)
		_rep = d
		_rep_t = 0.42
		_rep_bt = h)
	h.button_up.connect(func(): _rep = 0)
	TEMA.estados_hit(h, b, TEMA.caixa_botao("secundario", "normal"), TEMA.caixa_botao("secundario", "pressed"))
	return b


func _passo(d: int) -> void:
	_nmin = clampi(_nmin + d, 1, NIVEL_MAX)
	if _nv_val:
		_nv_val.text = str(_nmin)
	if is_instance_valid(_nv_menos):
		_nv_menos.modulate.a = 0.4 if _nmin <= 1 else 1.0
	if is_instance_valid(_nv_mais):
		_nv_mais.modulate.a = 0.4 if _nmin >= NIVEL_MAX else 1.0
	if is_instance_valid(_nv_rank):
		_nv_rank.texture = RANKS.icon(_nmin)
		_nv_nome.text = RANKS.title(_nmin)
		_nv_nome.add_theme_color_override("font_color", RANKS.color(_nmin))
		_nv_nome.add_theme_font_size_override("font_size", 20)
		_nv_nome.position.y = float(_nv_nome.get_meta("y0", _nv_nome.position.y))
		DZUI.cabe(_nv_nome, _nv_nome.size.x)
	_atualiza_previa()


func _emb_mudou(e: int, c: int) -> void:
	_emb = e
	_cor = c
	_atualiza_previa()
	if is_instance_valid(_prev_emb):
		var tw := _prev_emb.create_tween()
		tw.tween_property(_prev_emb, "scale", Vector2.ONE * 1.07, 0.07)
		tw.tween_property(_prev_emb, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------- campos ----------------

## a linha embaixo do campo: a regra (cinza), conferindo (roda), livre (verde) ou o erro (vermelho, com a borda do campo)
func _marca(ed: LineEdit, dica: Label, ic: Control, txt: String, est: String) -> void:
	dica.text = txt
	var cor := GREY
	var borda := Color(1, 1, 1, 0.28)
	if est == "erro":
		cor = ERRO
		borda = ERRO
	elif est == "ok":
		cor = VERDE
		borda = Color(VERDE.r, VERDE.g, VERDE.b, 0.7)
	dica.add_theme_color_override("font_color", cor)
	var sb := ed.get_theme_stylebox("normal")
	if sb is StyleBoxFlat:
		(sb as StyleBoxFlat).border_color = borda
	else:
		SC.marca_campo(ed, est == "erro")         # caixa do TEMA (cópia só deste campo): borda vermelha no erro
		if est == "ok" and sb != null and "cor_borda" in sb:
			sb.set("cor_borda", Color(VERDE, 0.8))
			sb.set("cor_faixa", VERDE)
	ed.queue_redraw()
	var x0 := dica.position.x
	if ic:
		x0 = ic.position.x
		for c in ic.get_children():
			ic.remove_child(c)
			c.queue_free()
		var com := true
		match est:
			"ok":
				DZUI.icon(ic, "check", Vector2.ZERO, 22, VERDE)
			"erro":
				DZUI.icon(ic, "alert", Vector2.ZERO, 22, ERRO)
			"conferindo":
				var rd: Control = T.SL.Roda.new()
				rd.size = Vector2(22, 22)
				ic.add_child(rd)
			_:
				com = false
		dica.position.x = x0 + (28.0 if com else 0.0)
		dica.size.x = maxf(40.0, (ed.position.x + ed.size.x) - dica.position.x)
	SC.cabe_dica(dica)


func _nome_mudou(_t: String) -> void:
	var nm := SC.limpar_nome(_nome.text)
	var n := nm.length()
	_nome_n.text = "%d/%d" % [n, NOME_MAX]
	_livre = ""
	_livre_nome = ""
	_espera = -1.0
	_ticket += 1
	if n < 3:
		_marca(_nome, _nome_dica, _nome_ic, DICA_NOME, "")
	else:
		var e := CL.nome_invalido(nm)
		if e != "":
			_marca(_nome, _nome_dica, _nome_ic, e, "erro")
		else:
			_livre = "conferindo"
			_marca(_nome, _nome_dica, _nome_ic, "Conferindo o nome…", "conferindo")
			_espera = ESPERA_NOME
	_atualiza_previa()
	_pinta_criar()


## parou de digitar: pergunta à nuvem se o nome está livre
func _conferir_nome() -> void:
	var nm := SC.limpar_nome(_nome.text)
	if CL.nome_invalido(nm) != "":
		return
	_ticket += 1
	var tk := _ticket
	var r := String(await C.nome_livre(nm))
	if not is_inside_tree() or tk != _ticket or SC.limpar_nome(_nome.text) != nm:
		return
	_livre = r
	_livre_nome = nm
	match r:
		"livre":
			_marca(_nome, _nome_dica, _nome_ic, "Nome disponível", "ok")
		"existe":
			_marca(_nome, _nome_dica, _nome_ic, "Esse nome já existe", "erro")
		_:
			_marca(_nome, _nome_dica, _nome_ic, "Não deu para conferir agora: o nome é conferido ao criar.", "")
	_pinta_criar()


func _tag_mudou(t: String) -> void:
	var c := CL.tag_limpa(t)
	if c != t:
		_tag.text = c
		_tag.caret_column = c.length()
	_tag_n.text = "%d/%d" % [c.length(), TAG_MAX]
	if c.length() < 2:
		_marca(_tag, _tag_dica, _tag_ic, DICA_TAG, "")
	else:
		var e := CL.tag_invalida(c)
		if e != "":
			_marca(_tag, _tag_dica, _tag_ic, e, "erro")
		else:
			_marca(_tag, _tag_dica, _tag_ic, DICA_TAG, "ok")
	_atualiza_previa()
	_pinta_criar()


func _desc_mudou(_t: String) -> void:
	var n := _desc.text.length()
	_desc_n.text = "%d/%d" % [n, CL.DESC_MAX]
	_desc_n.add_theme_color_override("font_color", GOLD if n >= CL.DESC_MAX else GREY)
	_marca(_desc, _desc_dica, null, DICA_DESC, "")


func _soltar_teclado() -> void:
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f:
		f.release_focus()
	if _tem_teclado:
		DisplayServer.virtual_keyboard_hide()


func _rolar_para(ed: Control) -> void:
	if not is_instance_valid(ed) or _scroll == null:
		return
	var alvo := clampf(ed.position.y - 60.0, 0.0, maxf(0.0, _form.custom_minimum_size.y - _scroll.size.y))
	create_tween().tween_property(_scroll, "scroll_vertical", int(alvo), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ---------------- criar ----------------

func _tocar_criar() -> void:
	if _criando:
		return
	_soltar_teclado()
	var nm := SC.limpar_nome(_nome.text)
	var tg := CL.tag_limpa(_tag.text)
	var er := _erros_campos()          # botão apagado: daqui sai o motivo (o erro do campo ou a falta de Moedas DZ)
	var en := String(er[0])
	var et := String(er[1])
	if en != "":
		_marca(_nome, _nome_dica, _nome_ic, en, "erro")
	if et != "":
		_marca(_tag, _tag_dica, _tag_ic, et, "erro")
	if en != "" or et != "":
		DZUI.som("negado")
		tela.aviso(en if en != "" else et)
		_rolar_para(_nome if en != "" else _tag)
		return
	var pr := int(C.preco())
	var saldo := int(C.saldo_dz())
	if saldo < pr:
		DZUI.som("negado")
		tela.pergunta("MOEDAS DZ INSUFICIENTES", Game.t("Criar um clã custa %d Moedas DZ e você tem %d. Faça uma recarga para continuar.") % [pr, saldo],
			[["COMPRAR DZ", "plus", "hot", _recarga], ["AGORA NÃO", "", "dark", Callable()]])
		return
	DZUI.som("abrir")
	var txt := Game.t("Criar o clã %s [%s] por %d Moedas DZ?") % [nm, tg, pr] if pr > 0 else Game.t("Criar o clã %s [%s]?") % [nm, tg]
	tela.pergunta("CRIAR CLÃ", txt, [["CRIAR", "check", "hot", _criar], ["CANCELAR", "close", "dark", Callable()]])


func _criar() -> void:
	if _criando:
		return
	var nm := SC.limpar_nome(_nome.text)
	var tg := CL.tag_limpa(_tag.text)
	_criando = true
	tela.carregando(true)
	var r: Dictionary = await C.criar(nm, tg, _emb, _cor, _desc.text.strip_edges(), _tipo, _nmin)
	if not is_instance_valid(tela):
		return
	tela.carregando(false)
	_criando = false
	if bool(r.get("ok", false)):
		DZUI.som("premio")
		tela.aviso("Clã criado!")
		tela.recarregar()
		return
	DZUI.som("negado")
	var e := String(r.get("erro", "")).strip_edges()
	if e == "":
		e = "Não foi possível criar o clã. Tente de novo."
	tela.aviso(e)
	if not is_inside_tree():
		return
	if e == "Esse nome já existe" or e == CL.nome_invalido(nm):
		if e == "Esse nome já existe":
			_livre = "existe"
			_livre_nome = nm
		_marca(_nome, _nome_dica, _nome_ic, e, "erro")
		_rolar_para(_nome)
	elif e == CL.tag_invalida(tg):
		_marca(_tag, _tag_dica, _tag_ic, e, "erro")
		_rolar_para(_tag)
	else:
		_monta_saldo()
	_pinta_criar()


# ---------------- a cada quadro ----------------

func _process(dt: float) -> void:
	if _form == null:
		return
	# confere o nome depois de parar de digitar
	if _espera >= 0.0:
		_espera -= dt
		if _espera < 0.0:
			_conferir_nome()
	# segurando o - / +
	if _rep != 0:
		if not is_instance_valid(_rep_bt) or not _rep_bt.button_pressed:
			_rep = 0
		else:
			_rep_t -= dt
			if _rep_t <= 0.0:
				_rep_t = 0.07
				_passo(_rep)
	# o saldo mudou (voltou da recarga)
	_t += dt
	if _t >= 0.5:
		_t = 0.0
		if int(C.saldo_dz()) != _saldo_visto:
			_monta_saldo()
	_teclado(dt)


## teclado do celular aberto: espaço embaixo da lista e ela rola até o campo (com a dica) ficar acima do teclado
func _teclado(dt: float) -> void:
	var kh := teclado_teste
	if _tem_teclado:
		kh = maxf(kh, float(DisplayServer.virtual_keyboard_get_height()))
	var vs: Vector2 = tela.vs
	var ws := Vector2(DisplayServer.window_get_size())
	var khv := kh * vs.y / maxf(1.0, ws.y)
	var f := get_viewport().gui_get_focus_owner()
	var ativo := khv > 0.0 and f is LineEdit and _form.is_ancestor_of(f) and f.is_visible_in_tree()
	var esp := khv if ativo else 0.0
	if absf(esp - _espaco) > 0.5:
		_espaco = esp
		_form.custom_minimum_size.y = _form_h + _espaco
	if not ativo:
		return
	var sr := _scroll.get_global_rect()
	var fundo := minf(sr.end.y, vs.y - khv - 10.0)
	var fr := (f as Control).get_global_rect()
	var alvo := float(_scroll.scroll_vertical)
	if fr.end.y + 36.0 > fundo:
		alvo += fr.end.y + 36.0 - fundo
	elif fr.position.y - 48.0 < sr.position.y:
		alvo -= sr.position.y - (fr.position.y - 48.0)
	alvo = clampf(alvo, 0.0, maxf(0.0, _form.custom_minimum_size.y - _scroll.size.y))
	var novo := lerpf(float(_scroll.scroll_vertical), alvo, minf(1.0, dt * 12.0))
	if absf(novo - alvo) < 1.0:
		novo = alvo
	_scroll.scroll_vertical = int(roundf(novo))
