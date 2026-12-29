## DZ ROYALE (tela cheia por cima do saguão): transformar Cartões DZ, abrir os baús de ROUPAS, ARMAS e VEÍCULOS,
## ver os cartões, o histórico e as probabilidades.
##  - em cima: o cabeçalho do jogo (scripts/ui_tema.gd) com o voltar, o emblema e o título dourado DZ ROYALE e os
##    saldos (cartões comuns, transformados e dinheiro);
##  - esquerda: as 8 abas (abas do tema, a aberta em verde); direita: a aba aberta, um arquivo por aba
##    (scripts/dz_royale/dzr_aba_<arquivo>.gd);
##  - antes de cada abertura: a janela de transparência (custo, saldo depois, chances e regras) com CONFIRMAR;
##  - o resultado da última abertura que não chegou a aparecer (o jogo fechou no meio) aparece ao abrir a tela.
## Abre pelo saguão: var t = load("res://scripts/dz_royale/dzr_tela.gd").new(); t.lobby = self; add_child(t)
## Cada aba é um Control com: var tela; func montar() (o tamanho já está em size); func atualizar() (opcional: os
## saldos mudaram); func sair() (opcional); func voltar() -> bool (opcional: fecha algo aberto na aba; true = tratou).
## A tela oferece às abas: ir(id, dados), pedir_abrir(cat, sub, pg), pedir_transformar(qtd), aviso(txt), rapido(),
## set_rapido(b), vs, dados (o que veio no ir()).
extends CanvasLayer

const SC := preload("res://scripts/sala_criar.gd")
const E := preload("res://scripts/dz_royale/dzr_estilo.gd")
const DZR := preload("res://scripts/dz_royale/dzr.gd")
const CFG := preload("res://scripts/dz_royale/dzr_config.gd")
const IT := preload("res://scripts/dz_royale/dzr_itens.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const ABA_X := 16.0
const ABA_Y := 92.0
const ABA_W := 220.0
const ABA_H := 54.0
const ABA_PASSO := 62.0
const AREA_X := 262.0
## abas: [id, texto, ícone, arquivo]
const ABAS := [["inicio", "INÍCIO", "home", "inicio"], ["transformar", "TRANSFORMAÇÃO", "star", "transformar"],
	["roupas", "ROUPAS", "shirt", "bau"], ["armas", "ARMAS", "gun", "bau"], ["veiculos", "VEÍCULOS", "car", "bau"],
	["cartoes", "CARTÕES", "card", "cartoes"], ["historico", "HISTÓRICO", "clock", "historico"],
	["chances", "PROBABILIDADES", "chart", "chances"]]

var lobby                          # saguão (pode ser null nos testes)
var vs := Vector2(1280, 720)
var aba: Control
var aba_id := ""
var dados := {}                    # o que a aba recebeu no ir() (ex.: {"sub": "snipers"})
var primeira := "inicio"           # aba que abre primeiro

var root: Control
var _coluna: Control
var _area: Control
var _bts := {}
var _saldo := {}                   # "c" | "t" | "d" -> Label
var _janela: CanvasLayer           # janela de confirmação aberta
var _efeito: Node                  # animação (transformação/abertura) tocando
var _fechando := false
var _ocupado := false              # pedido em andamento (não aceita outro toque)


func _ready() -> void:
	layer = 19
	vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS    # imagens pequenas (cartões) sem serrilhado
	root.theme = TEMA.tema()
	add_child(root)
	SC.saguao(lobby, false)
	E.fundo(root, vs)
	# coluna das abas: o painel do tema colado na esquerda, embaixo do cabeçalho
	var lat := Panel.new()
	lat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lat.position = Vector2(0, TEMA.ALT_CABECALHO)
	lat.size = Vector2(ABA_X + ABA_W + 10.0, vs.y - TEMA.ALT_CABECALHO)
	lat.add_theme_stylebox_override("panel", TEMA.caixa_painel_lateral(SIDE_LEFT))
	root.add_child(lat)
	_cabecalho()
	_coluna = Control.new()
	_coluna.set_anchors_preset(Control.PRESET_FULL_RECT)
	_coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_coluna)
	_area = Control.new()
	_area.position = Vector2(AREA_X, ABA_Y)
	_area.size = Vector2(vs.x - 24.0 - AREA_X, vs.y - 20.0 - ABA_Y)
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_area)
	_monta_coluna()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)
	# primeira vez: o NOVO do botão do saguão some
	var D: Dictionary = DZR._d()
	if int(D.get("visto", 0)) == 0:
		D["visto"] = 1
		Game.save()
	if not CFG.ok():
		_fechado()
		return
	ir(primeira)
	_atualiza_saldos()
	# prêmios que venceram e a abertura que ficou sem mostrar
	var venc: Array = DZR.vencidos()
	if not venc.is_empty():
		Game.save()
		aviso(_txt_vencidos(venc))
	var pend := DZR.pendente()
	if not pend.is_empty():
		_mostrar_abertura(String(pend.get("cat", "roupas")), pend, true, true)


func _exit_tree() -> void:
	if is_instance_valid(_janela):
		_janela.queue_free()


# ---------------- cabeçalho ----------------
func _cabecalho() -> void:
	# o cabeçalho do jogo: voltar (o mesmo _voltar), o emblema e o título dourado e, à direita, os saldos
	var cab := TEMA.cabecalho(root, "DZ ROYALE", _voltar)
	var tl := cab.titulo as Label
	tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tl.add_theme_color_override("font_color", E.OURO_CLARO)
	# emblema: o cartão transformado pequeno, entre o voltar e o título
	var em := TextureRect.new()
	em.name = "Emblema"
	em.texture = E.tex_item(E.TEX_TRANSF_P)
	em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	em.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	em.mouse_filter = Control.MOUSE_FILTER_IGNORE
	em.custom_minimum_size = Vector2(72, 50)
	em.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tl.get_parent().add_child(em)
	tl.get_parent().move_child(em, tl.get_index())
	# fio dourado do evento embaixo do cabeçalho
	var fio := Control.new()
	fio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fio.position = Vector2(0, TEMA.ALT_CABECALHO - 1.0)
	fio.size = Vector2(vs.x, 2)
	root.add_child(fio)
	fio.draw.connect(func():
		fio.draw_polyline_colors(PackedVector2Array([Vector2(0, 0.5), Vector2(vs.x * 0.45, 0.5), Vector2(vs.x, 0.5)]),
			PackedColorArray([Color(E.OURO, 0.7), Color(E.OURO, 0.32), Color(E.OURO, 0.0)]), 1.0))
	# saldos (da esquerda para a direita): cartões comuns, transformados e o dinheiro, nas pílulas do tema
	for s in [["c", E.TEX_COMUM_P, 150.0], ["t", E.TEX_TRANSF_P, 150.0], ["d", E.DINHEIRO, 196.0]]:
		var w: float = s[2]
		var k := String(s[0])
		var p := Panel.new()
		p.custom_minimum_size = Vector2(w, TEMA.ALT_CHIP)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ext := {"content_margin_right": 14.0}
		if k == "t":
			ext = {"content_margin_right": 14.0, "cor_borda": Color(E.OURO, 0.8), "cor_borda_base": Color(E.OURO, 0.3)}
		p.add_theme_stylebox_override("panel", TEMA.caixa_chip(ext))
		cab.direita.add_child(p)
		var img := E.imagem(p, String(s[1]), Vector2(8, 5), Vector2(48, 34))
		if k == "d":
			img.size = Vector2(36, 36)
			img.position = Vector2(8, 4)
		var l := E.rotulo_pronto(p, "0", Vector2(60 if k != "d" else 50, 0), 20, TEMA.TEXTO, false)
		l.add_theme_font_override("font", TEMA.fonte_corpo(800))
		l.size = Vector2(w - (70 if k != "d" else 60), TEMA.ALT_CHIP)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_saldo[k] = l


func _atualiza_saldos() -> void:
	if _saldo.is_empty():
		return
	(_saldo.c as Label).text = E.num(DZR.comuns())
	(_saldo.t as Label).text = E.num(DZR.transformados())
	(_saldo.d as Label).text = E.din(int(Game.profile.get("coins", 0)))
	for k in _saldo:
		DZUI.cabe(_saldo[k], (_saldo[k] as Label).size.x, 0.6, false)
	_pinta()


# ---------------- abas ----------------
func _monta_coluna() -> void:
	var rotulos := []
	for i in ABAS.size():
		var d: Array = ABAS[i]
		var id := String(d[0])
		var b := Panel.new()
		b.position = Vector2(ABA_X, ABA_Y + i * ABA_PASSO)
		b.size = Vector2(ABA_W, ABA_H)
		_coluna.add_child(b)
		var ic := DZUI.icon(b, String(d[2]), Vector2(16, 13), 28)
		ic.name = "I"
		var l := DZUI.label(b, "", Vector2(56, 0), 21, Color.WHITE, true)
		l.add_theme_font_override("font", TEMA.fonte_titulo(1))
		l.name = "L"
		l.size = Vector2(ABA_W - 56.0 - 12.0, ABA_H)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if id == "inicio":
			# "INÍCIO" já é outra palavra na tradução (o começo da partida): fora do português, PÁGINA INICIAL
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			l.text = "INÍCIO" if String(load("res://scripts/lang.gd").atual) == "pt" else Game.t("PÁGINA INICIAL")
		else:
			l.text = String(d[1])
		DZUI.cabe(l, ABA_W - 56.0 - 12.0, 0.62)
		rotulos.append(l)
		# selo do contador no canto de cima do ícone (longe da aba de cima e do texto)
		var bd := Panel.new()
		bd.position = Vector2(30, 3)
		bd.size = Vector2(22, 22)
		bd.add_theme_stylebox_override("panel", TEMA.caixa_badge(TEMA.VERMELHO, {"margens": [0, 0]}))
		b.add_child(bd)
		bd.name = "B"
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bl := DZUI.label(bd, "", Vector2.ZERO, 13, Color.WHITE, false, true)
		bl.name = "N"
		bl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		bl.size = Vector2(22, 22)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bd.visible = false
		var hb := DZUI.hit(b, func(): ir(id), "aba")
		TEMA.animar_toque(hb, b)
		hb.button_down.connect(func(): if is_instance_valid(b): b.add_theme_stylebox_override("panel", TEMA.caixa_aba("pressionada", true)))
		hb.button_up.connect(_pinta)
		_bts[id] = b
	# todas as abas com a mesma letra (a menor que coube)
	var fs := 99
	for l in rotulos:
		fs = mini(fs, (l as Label).get_theme_font_size("font_size"))
	for l in rotulos:
		(l as Label).add_theme_font_size_override("font_size", fs)


## número da bolinha de cada aba
func _contagem(id: String) -> int:
	match id:
		"transformar":
			return DZR.transformacoes_possiveis()
	return 0


func _pinta() -> void:
	for id in _bts:
		var b: Panel = _bts[id]
		if not is_instance_valid(b):
			continue
		var on: bool = id == aba_id
		# a aba do tema: a aberta em verde com a faixa na esquerda (como em todas as telas do jogo)
		b.add_theme_stylebox_override("panel", TEMA.caixa_aba("selecionada" if on else "normal", true))
		var c := TEMA.TEXTO if on else TEMA.TEXTO_2
		(b.get_node("I") as TextureRect).modulate = TEMA.VERDE_CLARO.lightened(0.25) if on else c
		(b.get_node("L") as Label).add_theme_color_override("font_color", c)
		var bd := b.get_node("B") as Panel
		var n := _contagem(String(id))
		bd.visible = n > 0 and not on
		if n > 0:
			(bd.get_node("N") as Label).text = str(n) if n <= 99 else "99+"


## abre a aba id (dados: o que a aba precisa, ex.: {"sub": "snipers"} para ARMAS)
func ir(id: String, d := {}) -> void:
	if _fechando or not CFG.ok():
		return
	var def: Array = []
	for a in ABAS:
		if String(a[0]) == id:
			def = a
	if def.is_empty():
		return
	if is_instance_valid(aba):
		if aba.has_method("sair"):
			aba.call("sair")
		aba.queue_free()
		aba = null
	aba_id = id
	dados = d
	_pinta()
	var p := "res://scripts/dz_royale/dzr_aba_%s.gd" % String(def[3])
	var S = load(p) if ResourceLoader.exists(p) else null
	if not (S is GDScript) or not (S as GDScript).can_instantiate():
		return
	aba = S.new()
	aba.set("tela", self)
	if String(def[3]) == "bau":
		aba.set("cat", id)
	aba.position = Vector2.ZERO
	aba.size = _area.size
	aba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(aba)
	aba.call("montar")
	aba.modulate.a = 0.0
	create_tween().tween_property(aba, "modulate:a", 1.0, 0.12)


## os saldos mudaram: cabeçalho, bolinhas e a aba aberta
func saldos_mudaram() -> void:
	_atualiza_saldos()
	if is_instance_valid(aba) and aba.has_method("atualizar"):
		aba.call("atualizar")


## DZ ROYALE desligado pela equipe (configuração vazia ou ativo = false)
func _fechado() -> void:
	var p := E.painel(_area, Vector2((_area.size.x - 620.0) * 0.5, 120), Vector2(620, 220), Color(E.VIOLETA, 0.5), 14, 1.0)
	var t := E.rotulo_pronto(p, "DZ ROYALE", Vector2(0, 26), 40, E.OURO_CLARO, true)
	t.size = Vector2(620, 50)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	E.bloco(p, "DZ ROYALE indisponível no momento.", Vector2(30, 100), Vector2(560, 80), 22, E.TXT, true)


# ---------------- abertura rápida ----------------
func rapido() -> bool:
	return bool(Game.settings.get("dzr_rapido", false))

func set_rapido(b: bool) -> void:
	Game.settings["dzr_rapido"] = b
	Game.save()


# ---------------- transformar ----------------
func pedir_transformar(qtd: int) -> void:
	if _ocupado or _fechando:
		return
	var por := CFG.por_transformado()
	if qtd < 1 or DZR.comuns() < qtd * por:
		DZUI.som("negado")
		aviso(Game.t("Você precisa de %d Cartões DZ Comuns para cada Cartão DZ Transformado.") % por)
		return
	var sobra := DZR.comuns() - qtd * por
	var linhas := [
		[Game.t("Usar"), Game.t("%d Cartões DZ Comuns") % (qtd * por) if qtd * por != 1 else Game.t("1 Cartão DZ Comum"), E.PRATA],
		[Game.t("Receber"), Game.t("%d Cartões DZ Transformados") % qtd if qtd != 1 else Game.t("1 Cartão DZ Transformado"), E.OURO_CLARO],
		[Game.t("Sobram"), Game.t("%d Cartões DZ Comuns") % sobra if sobra != 1 else Game.t("1 Cartão DZ Comum"), E.CINZA]]
	_confirmar("TRANSFORMAÇÃO", linhas, [], Game.t("A transformação não pode ser desfeita."), func():
		_faz_transformar(qtd))


func _faz_transformar(qtd: int) -> void:
	_ocupado = true
	var tx := DZR.novo_pedido()
	var r := DZR.transformar(qtd, tx)
	_ocupado = false
	if not bool(r.get("ok", false)):
		DZUI.som("negado")
		aviso(Game.t(String(r.get("erro", "Não deu certo. Tente de novo."))))
		return
	if E.som(self, "dzr_transformar_botao") == null:      # som próprio da transformação (cai no de compra sem ele)
		DZUI.som("comprar")
	saldos_mudaram()
	var S = load("res://scripts/dz_royale/dzr_fx_transformar.gd") if ResourceLoader.exists("res://scripts/dz_royale/dzr_fx_transformar.gd") else null
	if not (S is GDScript) or not (S as GDScript).can_instantiate() or not bool(CFG.dados().get("animacoes", true)):
		aviso(Game.t("+%d CARTÃO DZ TRANSFORMADO") % qtd if qtd == 1 else Game.t("+%d CARTÕES DZ TRANSFORMADOS") % qtd)
		return
	var fx = S.new()
	fx.set("qtd", int(r.get("n", qtd)))
	fx.set("usados", int(r.get("usou", qtd * CFG.por_transformado())))
	fx.set("rapido", rapido())
	fx.set("ao_fim", func(): saldos_mudaram())
	_efeito = fx
	add_child(fx)


# ---------------- abrir baú ----------------
## o jogador tocou em ABRIR (pg = "cartao" ou "din"): confere, mostra a transparência e abre ao confirmar
func pedir_abrir(cat: String, sub: String, pg: String) -> void:
	if _ocupado or _fechando or is_instance_valid(_efeito):
		return
	var erro := DZR.pode_abrir(cat, sub, pg)
	if erro != "":
		DZUI.som("negado")
		aviso(Game.t(erro))
		return
	var preco := DZR.preco(cat, pg)
	var custo := ""
	var depois := []
	if pg == "cartao":
		custo = Game.t("1 Cartão DZ Transformado") if preco == 1 else Game.t("%d Cartões DZ Transformados") % preco
		depois = [E.num(DZR.transformados()), E.num(DZR.transformados() - preco), E.TEX_TRANSF_P]
	else:
		custo = E.din(preco)
		depois = [E.din(int(Game.profile.get("coins", 0))), E.din(int(Game.profile.get("coins", 0)) - preco), E.DINHEIRO]
	var nome_bau := Game.t(String(E.CAT_NOME.get(cat, "")))
	if sub != "":
		nome_bau += " · " + Game.t(IT.nome_sub(sub))
	var linhas := [[Game.t("Baú"), nome_bau, E.CAT_COR.get(cat, E.VIOLETA)], [Game.t("Custo"), custo, E.OURO_CLARO],
		[Game.t("Seu saldo"), depois, E.TXT]]
	var tab := DZR.tabela(cat, sub)
	var chances := []
	for k in CFG.SAIDAS:
		var v := int(tab.bp.get(k, 0))
		if v <= 0:
			continue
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
		chances.append([nome, E.pct(v), cor])
	var nota := Game.t("Todos os itens são temporários. O resultado é sorteado na hora da confirmação, com as chances acima (versão %s da tabela).") % CFG.versao()
	_confirmar("ABRIR BAÚ", linhas, chances, nota, func():
		_faz_abrir(cat, sub, pg))


func _faz_abrir(cat: String, sub: String, pg: String) -> void:
	_ocupado = true
	var tx := DZR.novo_pedido()
	var r := DZR.abrir(cat, sub, pg, tx)
	_ocupado = false
	if not bool(r.get("ok", false)):
		DZUI.som("negado")
		aviso(Game.t(String(r.get("erro", "Não deu certo. Tente de novo."))))
		return
	saldos_mudaram()
	_mostrar_abertura(cat, r, false, false, sub, pg)


func _mostrar_abertura(cat: String, r: Dictionary, pend: bool, forcar_rapido: bool, sub := "", pg := "") -> void:
	var S = load("res://scripts/dz_royale/dzr_abertura.gd") if ResourceLoader.exists("res://scripts/dz_royale/dzr_abertura.gd") else null
	var tx := String(r.get("tx", ""))
	if not (S is GDScript) or not (S as GDScript).can_instantiate():
		DZR.visto(tx)
		aviso(_txt_resultado(r))
		return
	var ab = S.new()
	ab.set("cat", cat)
	ab.set("res", r)
	ab.set("rapido", forcar_rapido or rapido() or not bool(CFG.dados().get("animacoes", true)))
	ab.set("pendente", pend)
	ab.set("pode_de_novo", not pend)
	ab.set("ao_fim", func(acao: String):
		DZR.visto(tx)
		_efeito = null
		saldos_mudaram()
		if acao == "de_novo" and not pend:
			pedir_abrir(cat, sub if sub != "" else String(r.get("sub", "")), pg if pg != "" else String(r.get("pg", "cartao"))))
	_efeito = ab
	add_child(ab)


## texto curto do resultado (sem a animação)
static func _txt_resultado(r: Dictionary) -> String:
	match String(r.get("s", "")):
		"item":
			return Game.t("Você ganhou: %s (%s)") % [Game.t(String(r.get("nm", ""))), E.dias(int(r.get("dias", 1)))]
		"cartoes":
			var n := int(r.get("n", 1))
			return Game.t("+%d CARTÕES DZ COMUNS") % n if n != 1 else Game.t("+1 CARTÃO DZ COMUM")
		"transformado":
			var n2 := int(r.get("n", 1))
			return Game.t("+%d CARTÕES DZ TRANSFORMADOS") % n2 if n2 != 1 else Game.t("+1 CARTÃO DZ TRANSFORMADO")
	return Game.t("Não foi dessa vez.")


static func _txt_vencidos(L: Array) -> String:
	var nomes := []
	for it in L:
		nomes.append(Game.t(String(it.get("nome", ""))))
		if nomes.size() >= 3:
			break
	var t := ", ".join(nomes)
	if L.size() > 3:
		t += Game.t(" e mais %d") % (L.size() - 3)
	return Game.t("O tempo destes prêmios do DZ ROYALE acabou: %s") % t


# ---------------- janela de confirmação (transparência) ----------------
## linhas: [[rótulo, valor, cor do valor]]; chances: [[nome, "12%", cor]] (vazio = sem a parte das chances);
## nota: texto embaixo; ok: o que fazer ao CONFIRMAR
func _confirmar(titulo: String, linhas: Array, chances: Array, nota: String, ok: Callable) -> void:
	_fecha_janela()
	var ly := CanvasLayer.new()
	ly.layer = 21
	add_child(ly)
	_janela = ly
	var dim := ColorRect.new()
	dim.color = TEMA.VEU
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.theme = E.tema()
	ly.add_child(dim)
	var w := minf(880.0, vs.x - 80.0)
	var col_w := w - 60.0
	dim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # cartões pequenos sem serrilhado
	# a janela do tema, com o filete dourado do evento em cima
	var box := Panel.new()
	box.size = Vector2(w, 200)
	box.add_theme_stylebox_override("panel", TEMA.caixa_janela(false, {"cor_faixa": E.OURO}))
	dim.add_child(box)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var tl := E.rotulo(box, titulo, Vector2(0, 16), 36, TEMA.TEXTO, true)
	tl.size = Vector2(w, 46)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var y := 80.0
	for ln in linhas:
		var a := E.rotulo_pronto(box, String(ln[0]), Vector2(30, y), 19, E.CINZA, false)
		a.size = Vector2(col_w * 0.32, 32)
		a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if ln[1] is Array:
			_valor_troca(box, ln[1], Vector2(30 + col_w * 0.34, y), col_w * 0.66, ln[2])
		else:
			var b := E.rotulo_pronto(box, String(ln[1]), Vector2(30 + col_w * 0.34, y), 21, ln[2], false)
			b.size = Vector2(col_w * 0.66, 32)
			b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			DZUI.cabe(b, col_w * 0.66, 0.65)
		var sep := ColorRect.new()
		sep.color = Color(TEMA.METAL, 0.16)
		sep.position = Vector2(30, y + 36)
		sep.size = Vector2(col_w, 1)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(sep)
		y += 40.0
	if not chances.is_empty():
		y += 10.0
		E.rotulo(box, "CHANCES DESTA ABERTURA", Vector2(30, y), 17, E.OURO_CLARO, false, col_w)
		y += 30.0
		var cw := col_w / 3.0
		for i in chances.size():
			var c: Array = chances[i]
			var cx := 30.0 + (i % 3) * cw
			var cy := y + (i / 3) * 34.0
			var dot := DZUI.panel(box, Vector2(cx, cy + 9), Vector2(12, 12), c[2], 6, Color(0, 0, 0, 0))
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var nl := E.rotulo_pronto(box, String(c[0]), Vector2(cx + 20, cy), 16, E.TXT, false)
			nl.size = Vector2(cw - 122.0, 30)
			nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			DZUI.cabe(nl, cw - 122.0, 0.7)
			# o valor termina 34 px antes da bolinha da coluna seguinte
			var pl := E.rotulo_pronto(box, String(c[1]), Vector2(cx + cw - 96.0, cy), 16, c[2], false)
			pl.size = Vector2(62, 30)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		y += int(ceil(chances.size() / 3.0)) * 34.0
	# nota com a altura do texto (sem sobra embaixo)
	var nt := E.bloco(box, E.sem_viuva(nota), Vector2(30, y + 10.0), Vector2(col_w, 66), 15, E.CINZA, true, false)
	var nh := clampf(E.altura_texto(nt), 20.0, 66.0)
	nt.size.y = nh
	y += 10.0 + nh + 22.0
	var bw := minf(250.0, (w - 80.0) * 0.5)
	E.botao(box, Vector2(w * 0.5 - bw - 14.0, y), Vector2(bw, 58), "CANCELAR", "escuro", func():
		_fecha_janela(), "fechar")
	E.botao(box, Vector2(w * 0.5 + 14.0, y), Vector2(bw, 58), "CONFIRMAR", "roxo", func():
		_fecha_janela()
		ok.call(), "confirmar")
	var h := minf(y + 58.0 + 24.0, vs.y - 24.0)
	box.size = Vector2(w, h)
	box.position = Vector2((vs.x - w) * 0.5, (vs.y - h) * 0.5)
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 0.92
	box.modulate.a = 0.0
	var tw := box.create_tween().set_parallel()
	tw.tween_property(box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.12)


## valor "antes -> depois" de uma linha da janela: v = [antes, depois, imagem (opcional)], com a seta desenhada
func _valor_troca(pai: Control, v: Array, pos: Vector2, w: float, cor: Color) -> void:
	var hb := HBoxContainer.new()
	hb.position = pos
	hb.size = Vector2(w, 32)
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(hb)
	if v.size() >= 3 and String(v[2]) != "":
		var im := TextureRect.new()
		im.texture = E.tex(String(v[2]))
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.custom_minimum_size = Vector2(40, 26)
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(im)
	for i in 2:
		var l := DZUI.label(hb, "", Vector2.ZERO, 21, cor if i == 0 else TEMA.TEXTO, false, true)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_FILL
		l.text = String(v[i])
		if i == 0:
			var seta := Control.new()
			seta.custom_minimum_size = Vector2(26, 32)
			seta.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(seta)
			DZUI.icon(seta, "next", Vector2(1, 4), 24, E.OURO_CLARO)


func _fecha_janela() -> bool:
	if is_instance_valid(_janela):
		_janela.queue_free()
		_janela = null
		return true
	return false


# ---------------- aviso ----------------
## aviso curto no meio da tela (some sozinho), no estilo do DZ ROYALE
func aviso(txt: String) -> void:
	var ly := CanvasLayer.new()
	ly.layer = 40
	ly.add_to_group("dz_aviso")
	add_child(ly)
	var w := minf(720.0, vs.x - 80.0)
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.theme = E.tema()
	ly.add_child(holder)
	var box := Panel.new()
	box.size = Vector2(w, 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", TEMA.caixa_janela(false, {"cor_faixa": E.OURO}))
	holder.add_child(box)
	var l := DZUI.label(box, "", Vector2(24, 16), 22, TEMA.TEXTO, false, true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(w - 48, 0)
	l.text = txt
	var hh := maxf(l.get_minimum_size().y, 30.0) + 32.0
	l.size.y = hh - 32.0
	box.size = Vector2(w, hh)
	box.position = Vector2((vs.x - w) * 0.5, vs.y * 0.5 - hh * 0.5)
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 0.88
	var tw := box.create_tween()
	tw.tween_property(box, "scale", Vector2.ONE, 0.14)
	tw.tween_interval(2.3)
	tw.tween_property(box, "modulate:a", 0.0, 0.3)
	tw.tween_callback(ly.queue_free)


# ---------------- voltar / fechar ----------------
func _voltar() -> void:
	if _fechando:
		return
	if _fecha_janela():
		DZUI.som("fechar")
		return
	if is_instance_valid(_efeito):
		return              # a animação tem o próprio PULAR
	if is_instance_valid(aba) and aba.has_method("voltar") and bool(aba.call("voltar")):
		return
	close()


func _unhandled_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_voltar()


func close() -> void:
	if _fechando:
		return
	_fechando = true
	_fecha_janela()
	if is_instance_valid(aba) and aba.has_method("sair"):
		aba.call("sair")
	SC.saguao(lobby, true)
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)
