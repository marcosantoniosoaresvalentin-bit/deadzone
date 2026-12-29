## DZ ROYALE > PROBABILIDADES: as chances de verdade de cada baú para este jogador (as mesmas usadas no sorteio),
## a chance de cada item, as durações com as chances de cada uma, as quantidades de cartões, os preços, a versão da
## tabela e as regras (redistribuição, itens permanentes que não saem, tempo somado, sorteio na confirmação).
extends Control

const E := preload("res://scripts/dz_royale/dzr_estilo.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const DZR := preload("res://scripts/dz_royale/dzr.gd")
const CFG := preload("res://scripts/dz_royale/dzr_config.gd")
const IT := preload("res://scripts/dz_royale/dzr_itens.gd")
const POR_QUADRO := 16

var tela
var cat := "roupas"
var sub := ""
var _topo: Control
var _esq: Control
var _lista: VBoxContainer
var _geracao := 0


func montar() -> void:
	var d: Dictionary = tela.dados if tela and tela.dados is Dictionary else {}
	if String(d.get("cat", "")) in E.CATS:
		cat = String(d.cat)
	sub = String(d.get("sub", ""))
	if cat == "armas" and IT.nome_sub(sub) == "":
		sub = "fuzis"
	var W := size.x
	E.titulo(self, "PROBABILIDADES", Vector2(0, 0), W * 0.6, 24)
	var v := E.rotulo_pronto(self, Game.t("Tabela de chances v%s") % CFG.versao(), Vector2(W - 300.0, 4), 15, E.CINZA, false)
	v.size = Vector2(300, 26)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_topo = Control.new()
	_topo.position = Vector2(0, 42)
	_topo.size = Vector2(W, 92)
	_topo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_topo)
	_monta()


func _monta() -> void:
	_geracao += 1
	for c in _topo.get_children():
		c.queue_free()
	if is_instance_valid(_esq):
		_esq.queue_free()
	if is_instance_valid(_lista):
		_lista.get_parent().queue_free()
	var W := size.x
	var H := size.y
	# baús
	var x := 0.0
	for c in E.CATS:
		var id := String(c)
		var w := E.chip_w(String(E.CAT_NOME[id]), 40.0, 120.0)
		E.chip(_topo, Vector2(x, 0), Vector2(w, 40), String(E.CAT_NOME[id]), id == cat, func(): _troca(id, ""))
		x += w + 8.0
	var y0 := 56.0
	if cat == "armas":
		var ws := []
		var total := 0.0
		for S in IT.SUB_ARMAS:
			var w2 := E.chip_w(String(S[1]), 40.0, 80.0)
			ws.append(w2)
			total += w2
		var k := minf(1.0, (W - 8.0 * (IT.SUB_ARMAS.size() - 1)) / total)
		var x2 := 0.0
		for i in IT.SUB_ARMAS.size():
			var sid := String(IT.SUB_ARMAS[i][0])
			var w3: float = ws[i] * k
			E.chip(_topo, Vector2(x2, 50), Vector2(w3, 40), String(IT.SUB_ARMAS[i][1]), sid == sub, func(): _troca("armas", sid))
			x2 += w3 + 8.0
		y0 = 98.0
	var top := 42.0 + y0
	var tab := DZR.tabela(cat, sub)
	# ---- esquerda: chances do baú ----
	var lw := minf(390.0, W * 0.42)
	_esq = Control.new()
	_esq.position = Vector2(0, top)
	_esq.size = Vector2(lw, H - top)
	_esq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_esq)
	_monta_esquerda(tab, lw, H - top)
	# ---- direita: itens por raridade ----
	var rx := lw + 16.0
	_lista = E.rolagem(self, Vector2(rx, top), Vector2(W - rx, H - top), 4)
	_monta_itens(tab, _geracao)


func _troca(c: String, s: String) -> void:
	if c == cat and (c != "armas" or s == "" or s == sub):
		return
	cat = c
	sub = s if s != "" else ("fuzis" if c == "armas" else "")
	if tela and tela.dados is Dictionary:
		tela.dados["cat"] = cat
		tela.dados["sub"] = sub
	_monta()


func _monta_esquerda(tab: Dictionary, w: float, h: float) -> void:
	var p := E.painel(_esq, Vector2.ZERO, Vector2(w, h), Color(E.VIOLETA, 0.4), 12, 0.0, Color(0.07, 0.065, 0.1, 0.95))
	E.rotulo(p, "CHANCES DO BAÚ", Vector2(16, 12), 17, E.OURO_CLARO, true, w - 32.0)
	var y := 46.0
	for k in CFG.SAIDAS:
		var v := int(tab.bp.get(k, 0))
		var nome := ""
		var cor := E.TXT
		if k in E.RARS:
			nome = Game.t("Item %s") % Game.t(E.rar_nome(k))
			cor = E.rar_cor(k)
		elif k == "cartoes":
			nome = Game.t("Cartões DZ Comuns")
			cor = E.PRATA
		elif k == "transformado":
			nome = Game.t("Cartão DZ Transformado")
			cor = E.OURO_CLARO
		else:
			nome = Game.t("Sem prêmio")
			cor = E.CINZA
		var l := E.rotulo_pronto(p, nome, Vector2(16, y), 15, cor if v > 0 else Color(1, 1, 1, 0.3), false)
		l.size = Vector2(w - 110.0, 24)
		DZUI.cabe(l, w - 110.0, 0.7)
		var pl := E.rotulo_pronto(p, E.pct(v), Vector2(w - 90.0, y), 15, E.TXT if v > 0 else Color(1, 1, 1, 0.3), true)
		pl.size = Vector2(74, 24)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var fundo := ColorRect.new()
		fundo.color = Color(1, 1, 1, 0.06)
		fundo.position = Vector2(16, y + 25)
		fundo.size = Vector2(w - 32.0, 4)
		fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(fundo)
		if v > 0:
			var barra := ColorRect.new()
			barra.color = cor
			barra.position = fundo.position
			barra.size = Vector2(maxf((w - 32.0) * v / 10000.0, 3.0), 4)      # escala de 0 a 100%
			barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(barra)
		y += 34.0
	# quantidades de cartões, preço e regras
	var cfg := CFG.dados()
	var qc := _lista_pesos(cfg.get("qtd_cartoes", []), "")
	var qt := _lista_pesos(cfg.get("qtd_transformado", []), "")
	var pc := DZR.preco(cat, "cartao")
	var pd := DZR.preco(cat, "din")
	var preco := ""
	if pc > 0:
		preco = Game.t("1 Cartão DZ Transformado") if pc == 1 else Game.t("%d Cartões DZ Transformados") % pc
	if pd > 0:
		preco = (preco + " " + Game.t("ou") + " " if preco != "" else "") + E.din(pd)
	var txt := Game.t("Preço: %s") % preco
	txt += "\n" + Game.t("Cartões DZ Comuns por prêmio: %s") % qc
	txt += "\n" + Game.t("Cartões DZ Transformados por prêmio: %s") % qt
	txt += "\n" + Game.t("Valores arredondados; o sorteio usa os exatos.")
	E.bloco(p, txt, Vector2(16, y + 4.0), Vector2(w - 32.0, h - y - 12.0), 14, E.CINZA, false, false)


## "1 (50%), 2 (30%), 5 (5%)" ou "1 DIA (60%) · 3 DIAS (40%)" (dias = true)
static func _lista_pesos(L, modo: String) -> String:
	if not (L is Array):
		return ""
	var partes := []
	for p in L:
		if not (p is Array) or p.size() < 2 or float(p[1]) <= 0.0:
			continue
		var v := int(p[0])
		var nome := E.dias(v) if modo == "dias" else str(v)
		partes.append("%s\u00a0(%s)" % [nome, E.pct(CFG.bp(p[1]))])      # espaço que não quebra: "5 (5%)" fica junto
	return (" · " if modo == "dias" else ", ").join(partes)


## a lista de itens por raridade, da mais rara para a mais comum, montada aos poucos (POR_QUADRO linhas por quadro)
func _monta_itens(tab: Dictionary, ger: int) -> void:
	var w := _lista.custom_minimum_size.x
	var fila := []
	var cfg_d: Dictionary = CFG.dados().get("duracoes", {})
	for i in range(CFG.RARS.size() - 1, -1, -1):
		var r: String = CFG.RARS[i]
		var pool: Array = tab.pools.get(r, [])
		var v := int(tab.bp.get(r, 0))
		if pool.is_empty() or v <= 0:
			continue
		fila.append(["cab", r, v, pool.size(), _lista_pesos(cfg_d.get(r, []), "dias")])
		var ord := pool.duplicate()
		ord.sort_custom(func(a, b): return float(a.peso) < float(b.peso) if float(a.peso) != float(b.peso) else String(a.nome) < String(b.nome))
		for it in ord:
			fila.append(["it", it])
	if fila.is_empty():
		E.bloco(_lista, "Nenhum item pode sair deste baú para você agora.", Vector2.ZERO, Vector2(w, 60), 16, E.CINZA, true).custom_minimum_size = Vector2(w, 60)
	fila.append(["nota"])
	var n := 0
	for f in fila:
		if ger != _geracao or not is_instance_valid(_lista):
			return
		match String(f[0]):
			"cab":
				_lista.add_child(_cabecalho(String(f[1]), int(f[2]), int(f[3]), String(f[4]), w))
			"it":
				_lista.add_child(_linha_item(f[1], tab, w))
			"nota":
				var nt := Game.t("As chances acima já são as suas: raridades sem itens para você (ou com itens que você já tem para sempre) passam a chance para as outras raridades de item, na mesma proporção.")
				nt += " " + Game.t("Todos os prêmios são temporários; se sair um item que você já tem por tempo, o tempo é somado.")
				nt += " " + Game.t("O resultado é sorteado no momento da confirmação e não muda depois.")
				nt += " " + Game.t("As porcentagens aparecem arredondadas; o sorteio usa os valores exatos da tabela.")
				var l := E.bloco(_lista, nt, Vector2.ZERO, Vector2(w, 400), 14, E.CINZA, false, false)
				l.custom_minimum_size = Vector2(w, E.altura_texto(l) + 16.0)
		n += 1
		if n % POR_QUADRO == 0:
			await get_tree().process_frame


func _cabecalho(r: String, v: int, qtd: int, durs: String, w: float) -> Control:
	var c := E.rar_cor(r)
	var p := Panel.new()
	p.custom_minimum_size = Vector2(w, 54)
	p.add_theme_stylebox_override("panel", _cx_cab(c))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	E.etiqueta_rar(p, r, Vector2(10, 6), 14)
	var t := E.rotulo_pronto(p, E.pct(v) + "  ·  " + (Game.t("%d itens") % qtd if qtd != 1 else Game.t("1 item")), Vector2(140, 6), 16, E.TXT, true)
	t.size = Vector2(w - 150.0, 26)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var d := E.rotulo_pronto(p, Game.t("Duração: %s") % durs, Vector2(10, 29), 14, E.CINZA, false)
	d.size = Vector2(w - 20.0, 22)
	DZUI.cabe(d, w - 20.0, 0.6)
	return p


func _linha_item(it: Dictionary, tab: Dictionary, w: float) -> Control:
	var h := 48.0
	var p := Panel.new()
	p.custom_minimum_size = Vector2(w, h)
	p.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [6, 0, 6, 0], "margens": [0, 0]}))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var iw := 80.0                                   # largo: as armas (imagens compridas) aparecem bem
	E.imagem(p, String(it.get("icone", "")), Vector2(8, 3), Vector2(iw, h - 6.0))
	var tx := iw + 18.0
	var n := E.rotulo_pronto(p, Game.t(String(it.nome)), Vector2(tx, 2), 15, E.TXT, false)
	n.size = Vector2(w - tx - 110.0, 24)
	DZUI.cabe(n, w - tx - 110.0, 0.65)
	var g := E.rotulo_pronto(p, Game.t(String(it.grupo)) + "  ·  " + E.dias_lista(it.dias), Vector2(tx, 24), 14, E.CINZA, false)
	g.size = Vector2(w - tx - 110.0, 22)
	DZUI.cabe(g, w - tx - 110.0, 0.6)
	var pc := E.rotulo_pronto(p, E.pct_fino(DZR.chance_item(tab, it)), Vector2(w - 106.0, 0), 15, E.rar_cor(String(it.rar)), true)
	pc.size = Vector2(96, h)
	pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p


## faixa de cada raridade na lista: a cor da raridade bem escura, a linha embaixo na cor e os cantos do tema
static var _cx_cabs := {}
static func _cx_cab(c: Color) -> StyleBox:
	var k := c.to_html()
	if not _cx_cabs.has(k):
		_cx_cabs[k] = TEMA.caixa({"cor_topo": Color(c.darkened(0.68), 0.94), "cor_base": Color(c.darkened(0.8), 0.94), "borda": 0.0,
			"filete": 0.0, "faixa_lado": SIDE_BOTTOM, "faixa": 2.0, "cor_faixa": Color(c, 0.75), "chanfros": [8, 0, 8, 0],
			"margens": [0, 0]})
	return _cx_cabs[k]


func atualizar() -> void:
	pass
