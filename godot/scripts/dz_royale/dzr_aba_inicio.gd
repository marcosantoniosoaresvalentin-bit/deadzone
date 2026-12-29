## DZ ROYALE > INÍCIO: os cartões e o dinheiro do jogador, TRANSFORMAR e ABRIR BAÚS, os três baús com o item mais
## raro que pode sair de cada um e o acesso rápido a CARTÕES, HISTÓRICO e PROBABILIDADES.
extends Control

const E := preload("res://scripts/dz_royale/dzr_estilo.gd")
const DZR := preload("res://scripts/dz_royale/dzr.gd")
const CFG := preload("res://scripts/dz_royale/dzr_config.gd")
const IT := preload("res://scripts/dz_royale/dzr_itens.gd")

var tela
var _c: Label
var _t: Label
var _d: Label
var _dica: Label
var _bt_tr: Panel


func montar() -> void:
	var W := size.x
	var H := size.y
	# ---- faixa dos cartões ----
	var hh := 186.0
	var hero := E.painel(self, Vector2.ZERO, Vector2(W, hh), Color(E.VIOLETA, 0.55), 14, 1.0, Color(0.09, 0.05, 0.14, 0.94))
	var gl := TextureRect.new()
	gl.texture = E.tex_brilho()
	gl.material = E.mat_soma()
	gl.modulate = Color(E.OURO, 0.3)                 # brilho quente do evento atrás dos cartões
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.position = Vector2(-60, -90)
	gl.size = Vector2(420, 380)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(gl)
	hero.clip_contents = true
	var cc := E.imagem(hero, E.TEX_COMUM, Vector2(26, 40), Vector2(178, 106))
	cc.rotation = -0.12
	var ct := E.imagem(hero, E.TEX_TRANSF, Vector2(118, 22), Vector2(196, 126))
	ct.rotation = 0.06
	var x0 := 338.0
	var tw := W - x0 - 24.0
	var tit := E.rotulo(hero, "SEUS CARTÕES DZ", Vector2(x0, 14), 24, E.OURO_CLARO, true, tw)
	var col_w := minf(250.0, tw / 3.0)
	_c = _saldo(hero, Vector2(x0, 52), col_w, E.TEX_COMUM_P, "COMUNS")
	_t = _saldo(hero, Vector2(x0 + col_w, 52), col_w, E.TEX_TRANSF_P, "TRANSFORMADOS")
	_d = _saldo(hero, Vector2(x0 + col_w * 2.0, 52), col_w, E.DINHEIRO, "DINHEIRO")
	var bw := minf(250.0, (tw - 16.0) * 0.5)
	_bt_tr = E.botao(hero, Vector2(x0, 122), Vector2(bw, 50), "TRANSFORMAR", "roxo", func(): tela.ir("transformar"), "aba", "star")
	E.botao(hero, Vector2(x0 + bw + 16.0, 122), Vector2(bw, 50), "ABRIR BAÚS", "ouro", func(): tela.ir("roupas"), "aba", "box")
	# a dica fica ao lado dos botões; nas telas estreitas (pouco espaço ali) ela sobe para a linha do título, à direita
	var dx := x0 + bw * 2.0 + 32.0
	if W - dx - 16.0 >= 200.0:
		_dica = E.rotulo_pronto(hero, "", Vector2(dx, 116), 15, E.CINZA, false)
		_dica.size = Vector2(W - dx - 16.0, 62)
	else:
		dx = x0 + minf(DZUI.largura(tit), tw) + 28.0
		_dica = E.rotulo_pronto(hero, "", Vector2(dx, 6), 15, E.CINZA, false)
		_dica.size = Vector2(maxf(W - dx - 20.0, 0.0), 44)
	_dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dica.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# ---- os três baús ----
	var y := hh + 14.0
	E.titulo(self, "BAÚS EM DESTAQUE", Vector2(0, y), W * 0.6)
	y += 36.0
	var qh := 98.0
	var bh := H - y - qh - 12.0
	var gap := 14.0
	var cw := (W - gap * 2.0) / 3.0
	for i in E.CATS.size():
		_bau(Vector2(i * (cw + gap), y), Vector2(cw, bh), String(E.CATS[i]))
	# ---- acesso rápido ----
	var qy := H - qh
	E.titulo(self, "ACESSO RÁPIDO", Vector2(0, qy), W * 0.6)
	var aw := (W - gap * 2.0) / 3.0
	var atalhos := [["cartoes", "INVENTÁRIO DE CARTÕES", "card"], ["historico", "HISTÓRICO", "clock"], ["chances", "PROBABILIDADES", "chart"]]
	for i in atalhos.size():
		var a: Array = atalhos[i]
		var id := String(a[0])
		E.botao(self, Vector2(i * (aw + gap), qy + 38.0), Vector2(aw, 58), String(a[1]), "escuro", func(): tela.ir(id), "aba", String(a[2]))
	atualizar()


## coluna de saldo: imagem pequena, número grande e o nome embaixo
func _saldo(pai: Control, pos: Vector2, w: float, img: String, nome: String) -> Label:
	var im := E.imagem(pai, img, pos + Vector2(0, 4), Vector2(54, 36))
	if img == E.DINHEIRO:
		im.size = Vector2(36, 36)
	var n := E.rotulo_pronto(pai, "0", pos + Vector2(60, -2), 30, E.TXT, true)
	n.size = Vector2(w - 66.0, 40)
	E.rotulo(pai, nome, pos + Vector2(60, 40), 14, E.CINZA, false, w - 66.0)
	return n


func _bau(pos: Vector2, tam: Vector2, cat: String) -> void:
	var cor: Color = E.CAT_COR[cat]
	var p := E.painel(self, pos, tam, Color(cor, 0.7), 12, 0.6, Color(0.07, 0.07, 0.1, 0.95))
	p.clip_contents = true
	var gl := TextureRect.new()
	gl.texture = E.tex_brilho()
	gl.material = E.mat_soma()
	gl.modulate = Color(cor, 0.35)
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.position = Vector2(tam.x * 0.5 - 150, tam.y * 0.42 - 150)
	gl.size = Vector2(300, 300)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(gl)
	DZUI.icon(p, String(E.CAT_ICONE[cat]), Vector2(16, 14), 26, cor)
	E.rotulo(p, String(E.CAT_NOME[cat]), Vector2(50, 10), 24, E.TXT, true, tam.x - 66.0)
	# o item mais raro que pode sair para este jogador
	var top := _mais_raro(cat)
	var ih := maxf(tam.y - 48.0 - 122.0, 40.0)
	if not top.is_empty():
		var q := E.quadro_item(p, Vector2(16, 48), Vector2(tam.x - 32.0, ih), top, false, false)
		q.name = "Q"
		var et := E.etiqueta_rar(p, String(top.rar), Vector2(24, 56), 15)
		et.name = "R"
		var nl := E.rotulo_pronto(p, Game.t(String(top.nome)), Vector2(16, 48 + ih + 6), 17, E.rar_cor(String(top.rar)), true)
		nl.size = Vector2(tam.x - 32.0, 24)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(nl, tam.x - 32.0, 0.65)
	else:
		E.bloco(p, "Você já tem todos os itens deste baú.", Vector2(16, 48 + ih * 0.3), Vector2(tam.x - 32.0, 60), 16, E.CINZA, true)
	# preço (o cartão desenhado deixa claro que é o Cartão DZ Transformado)
	_preco(p, cat, Vector2(16, 48 + ih + 32.0), tam.x - 32.0)
	var aberto := bool(CFG.bau(cat).get("ativo", false))
	E.botao(p, Vector2(16, tam.y - 62.0), Vector2(tam.x - 32.0, 48), "VER BAÚ" if aberto else "FECHADO", "escuro" if aberto else "off",
		func(): tela.ir(cat), "aba")
	DZUI.hit(p, func(): tela.ir(cat), "")
	p.move_child(p.get_child(p.get_child_count() - 1), 0)


## preço do baú numa linha: [cartão transformado] 1 ou $ 1.000
func _preco(p: Control, cat: String, pos: Vector2, w: float) -> void:
	var pc := DZR.preco(cat, "cartao")
	var pd := DZR.preco(cat, "din")
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	hb.position = pos
	hb.size = Vector2(w, 24)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)
	if pc > 0:
		var im := TextureRect.new()
		im.texture = E.tex(E.TEX_TRANSF_P)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		im.custom_minimum_size = Vector2(36, 24)
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(im)
		_txt(hb, str(pc), E.OURO_CLARO)
	if pc > 0 and pd > 0:
		_txt(hb, Game.t("ou"), E.CINZA)
	if pd > 0:
		_txt(hb, E.din(pd), E.TXT)

func _txt(hb: HBoxContainer, t: String, cor: Color) -> void:
	var l := DZUI.label(hb, "", Vector2.ZERO, 15, cor, false, true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = t


## o item mais raro que pode sair (raridade mais alta; entre iguais, o de menor chance; os destaques da equipe primeiro)
static func _mais_raro(cat: String) -> Dictionary:
	var sub := "fuzis" if cat == "armas" else ""
	var tab := DZR.tabela(cat, sub)
	var dest = CFG.dados().get("destaques", {})
	if dest is Dictionary and dest.get(cat) is Array:
		for k in dest[cat]:
			for r in CFG.RARS:
				for it in tab.pools.get(r, []):
					if String(it.k) == String(k):
						return it
	for i in range(CFG.RARS.size() - 1, -1, -1):
		var pool: Array = tab.pools.get(CFG.RARS[i], [])
		if pool.is_empty():
			continue
		var melhor: Dictionary = pool[0]
		for it in pool:
			if float(it.peso) < float(melhor.peso):
				melhor = it
		return melhor
	return {}


func atualizar() -> void:
	if not is_instance_valid(_c):
		return
	_c.text = E.num(DZR.comuns())
	_t.text = E.num(DZR.transformados())
	_d.text = E.din(int(Game.profile.get("coins", 0)))
	for l in [_c, _t, _d]:
		DZUI.cabe(l, l.size.x, 0.55, false)
	var n := DZR.transformacoes_possiveis()
	E.estilo_botao(_bt_tr, "roxo" if n > 0 else "escuro")
	if n > 0:
		_dica.text = Game.t("Você pode transformar %d agora.") % n if n != 1 else Game.t("Você pode transformar 1 agora.")
	else:
		_dica.text = Game.t("Junte %d Cartões DZ Comuns para cada transformação.") % CFG.por_transformado()
	_dica.add_theme_font_size_override("font_size", 15)
	DZUI.cabe_bloco(_dica, _dica.size.y, 0.87)
