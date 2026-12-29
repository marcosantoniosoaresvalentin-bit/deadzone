## DZ ROYALE > HISTÓRICO: todas as aberturas e transformações (do mais novo para o mais velho), com data e hora, o
## baú, como pagou, o que saiu (raridade e duração), o código do pedido e a versão da tabela de chances. Filtros:
## TODOS, ROUPAS, ARMAS, VEÍCULOS e TRANSFORMAÇÕES. Fica salvo no perfil da conta (vai junto para a nuvem).
extends Control

const E := preload("res://scripts/dz_royale/dzr_estilo.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const DZR := preload("res://scripts/dz_royale/dzr.gd")
const IT := preload("res://scripts/dz_royale/dzr_itens.gd")
const FILTROS := [["todos", "TODOS"], ["roupas", "ROUPAS"], ["armas", "ARMAS"], ["veiculos", "VEÍCULOS"], ["transformar", "TRANSFORMAÇÕES"]]

var tela
var filtro := "todos"
var _chips: Control
var _lista: VBoxContainer
var _vazio: Label


func montar() -> void:
	var W := size.x
	var H := size.y
	E.titulo(self, "HISTÓRICO", Vector2(0, 0), W * 0.5, 24)
	_chips = Control.new()
	_chips.position = Vector2(0, 42)
	_chips.size = Vector2(W, 42)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips)
	_monta_chips()
	_lista = E.rolagem(self, Vector2(0, 96), Vector2(W, H - 96.0 - 30.0), 6)
	var nota := E.rotulo(self, "O histórico fica salvo na sua conta (os últimos 150 registros).", Vector2(0, H - 26.0), 13, E.CINZA, false, W, false)
	nota.size.y = 24
	_monta_lista()


func _monta_chips() -> void:
	for c in _chips.get_children():
		c.queue_free()
	var x := 0.0
	var W := _chips.size.x
	var ws := []
	var total := 0.0
	for f in FILTROS:
		var w := E.chip_w(String(f[1]), 40.0, 96.0)
		ws.append(w)
		total += w
	var k := minf(1.0, (W - 8.0 * (FILTROS.size() - 1)) / total)
	for i in FILTROS.size():
		var id := String(FILTROS[i][0])
		var w: float = ws[i] * k
		E.chip(_chips, Vector2(x, 0), Vector2(w, 40), String(FILTROS[i][1]), id == filtro, func(): _filtra(id))
		x += w + 8.0


func _filtra(id: String) -> void:
	if id == filtro:
		return
	filtro = id
	_monta_chips()
	_monta_lista()


func _monta_lista() -> void:
	for x in _lista.get_children():
		x.queue_free()
	var H: Array = DZR.historico()
	var n := 0
	for i in range(H.size() - 1, -1, -1):
		var e = H[i]
		if not (e is Dictionary):
			continue
		var cat := String(e.get("cat", ""))
		if cat == "ganho":
			continue
		if filtro != "todos" and cat != filtro:
			continue
		_lista.add_child(_linha(e))
		n += 1
	if n == 0:
		var l := E.bloco(_lista, "Nenhuma abertura ainda." if filtro != "transformar" else "Nenhuma transformação ainda.",
			Vector2.ZERO, Vector2(_lista.custom_minimum_size.x, 60), 17, E.CINZA, true)
		l.custom_minimum_size = Vector2(_lista.custom_minimum_size.x, 60)


func _linha(e: Dictionary) -> Control:
	var w := _lista.custom_minimum_size.x
	var h := 74.0
	var cat := String(e.get("cat", ""))
	var s := String(e.get("s", ""))
	var r := String(e.get("rar", ""))
	var cor := E.CINZA
	var titulo := ""
	var icone := ""
	var it: Dictionary = {}
	if cat == "transformar":
		titulo = Game.t("+%d Cartões DZ Transformados") % int(e.get("n", 1)) if int(e.get("n", 1)) != 1 else Game.t("+1 Cartão DZ Transformado")
		icone = E.TEX_TRANSF_P
		cor = E.OURO_CLARO
	else:
		match s:
			"item":
				it = IT.por_chave(String(e.get("k", "")))
				titulo = Game.t(String(e.get("nm", it.get("nome", ""))))
				icone = String(it.get("icone", ""))
				cor = E.rar_cor(r)
			"cartoes":
				var n := int(e.get("n", 1))
				titulo = Game.t("+%d Cartões DZ Comuns") % n if n != 1 else Game.t("+1 Cartão DZ Comum")
				icone = E.TEX_COMUM_P
				cor = E.PRATA
			"transformado":
				var n2 := int(e.get("n", 1))
				titulo = Game.t("+%d Cartões DZ Transformados") % n2 if n2 != 1 else Game.t("+1 Cartão DZ Transformado")
				icone = E.TEX_TRANSF_P
				cor = E.OURO_CLARO
			_:
				titulo = Game.t("Não foi dessa vez.")
				cor = E.CINZA
	var p := Panel.new()
	p.custom_minimum_size = Vector2(w, h)
	p.add_theme_stylebox_override("panel", _cx_linha(cor))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	# imagem
	var q := Panel.new()
	q.position = Vector2(12, 8)
	q.size = Vector2(104, h - 16.0)                 # largo: as armas (imagens compridas) aparecem bem
	q.add_theme_stylebox_override("panel", _cx_foto(cor))
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(q)
	if icone != "":
		E.imagem(q, icone, Vector2(4, 4), q.size - Vector2(8, 8))
	else:
		DZUI.icon(q, "close", Vector2(q.size.x * 0.5 - 14.0, q.size.y * 0.5 - 14.0), 28, E.CINZA)
	var x := 12.0 + q.size.x + 14.0
	var tw := w - x - 200.0
	var t := E.rotulo_pronto(p, titulo, Vector2(x, 8), 18, cor if s == "item" else E.TXT, true)
	t.size = Vector2(tw, 28)
	DZUI.cabe(t, tw, 0.6)
	# linha de baixo: data · baú · pagamento · raridade · duração
	var partes := [E.data_hora(int(e.get("q", 0)))]
	if cat == "transformar":
		partes.append(Game.t("Transformação"))
		partes.append(Game.t("usou %d Cartões DZ Comuns") % int(e.get("usou", 0)))
	else:
		var bau := Game.t("BAÚ DE %s") % Game.t(String(E.CAT_NOME.get(cat, "")))
		var sub := String(e.get("sub", ""))
		if sub != "":
			bau += " · " + Game.t(IT.nome_sub(sub))
		partes.append(bau)
		var v := int(e.get("v", 0))
		if String(e.get("pg", "")) == "cartao":
			partes.append(Game.t("1 Cartão DZ Transformado") if v == 1 else Game.t("%d Cartões DZ Transformados") % v)
		else:
			partes.append(E.din(v))
		if s == "item":
			partes.append(Game.t(E.rar_nome(r)))
			partes.append(E.dias(int(e.get("dias", 1))))
	var b := E.rotulo_pronto(p, "  ·  ".join(partes), Vector2(x, 38), 14, E.CINZA, false)
	b.size = Vector2(tw, 24)
	DZUI.cabe(b, tw, 0.6)
	# código do pedido e versão da tabela
	var tx := String(e.get("tx", ""))
	var cod := E.rotulo_pronto(p, "#" + tx.substr(0, 8).to_upper() if tx != "" else "", Vector2(w - 190.0, 10), 13, Color(E.CINZA, 0.8), false)
	cod.size = Vector2(176, 24)
	cod.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if e.has("ver"):
		var vl := E.rotulo_pronto(p, Game.t("Tabela de chances v%s") % String(e.get("ver", "")), Vector2(w - 190.0, 38), 13, Color(E.CINZA, 0.85), false)
		vl.size = Vector2(176, 24)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return p


## linha do histórico: o painel escuro do tema com a faixa na esquerda na cor do resultado
static var _cx := {}
static func _cx_linha(cor: Color) -> StyleBox:
	var k := "l" + cor.to_html()
	if not _cx.has(k):
		_cx[k] = TEMA.caixa_painel("escuro", {"chanfros": [10, 0, 10, 0], "margens": [0, 0], "cor_borda": Color(cor, 0.3),
			"faixa_lado": SIDE_LEFT, "faixa": 4.0, "cor_faixa": Color(cor, 0.9)})
	return _cx[k]

## fundo da foto da linha: a cor do resultado bem fraca, com os cantos do tema
static func _cx_foto(cor: Color) -> StyleBox:
	var k := "f" + cor.to_html()
	if not _cx.has(k):
		_cx[k] = TEMA.caixa({"cor_topo": Color(cor, 0.16), "cor_base": Color(cor, 0.07), "borda": 0.0, "filete": 0.0,
			"chanfros": [6, 0, 6, 0], "margens": [0, 0]})
	return _cx[k]


func atualizar() -> void:
	if is_instance_valid(_lista):
		_monta_lista()
