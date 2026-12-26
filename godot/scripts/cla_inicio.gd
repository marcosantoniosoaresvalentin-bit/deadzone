## CLÃ (aba de início da tela CLÃ, para quem está num clã): o resumo do clã.
##  - em cima: o emblema grande, o nome e a [TAG], as etiquetas (nível, entrada, o meu cargo e a posição no ranking da
##    semana), a barra dos pontos dentro do nível (texto: pontos no nível / tamanho do nível) e, à direita, a presença
##    diária (+20 pontos para o clã e +100 de dinheiro para o jogador, uma vez por dia; botão MARCAR PRESENÇA;
##    feita: PRESENÇA FEITA);
##  - no meio: membros n/vagas, pontos da semana, o líder e a data de criação;
##  - embaixo: o MURAL DO LÍDER (o aviso do clã; "Sem avisos" quando vazio; EDITAR leva aos AJUSTES para vice-líder e
##    líder) e a descrição; à direita, os DESTAQUES DA SEMANA (os 3 que mais deram pontos) com VER TODOS (MEMBROS).
extends Control

const T := preload("res://scripts/cla_tela.gd")
const SC := preload("res://scripts/sala_criar.gd")
const EMB := preload("res://scripts/cla_emblema.gd")
const CL := preload("res://scripts/cla.gd")
const GOLD := Color(1.0, 0.79, 0.2)
const GREY := Color(0.66, 0.69, 0.74)
const TXT := Color(0.88, 0.9, 0.93)
const INK := Color("1a1405")
const MEDALHAS := [Color(1.0, 0.79, 0.2), Color(0.8, 0.82, 0.86), Color(0.85, 0.55, 0.3)]
const DINHEIRO := "res://assets/ui/dinheiro.png"

var tela                               # cla_tela.gd
var C: Node
var _sig := 0
var _posicao := 0                      # lugar do clã no ranking da semana (0 = sem)
var _chips: Control
var _chips_w := 0.0


func montar() -> void:
	C = tela.C
	_monta()
	_ler_posicao()


## o clã mudou (pontos, membros, mural, presença): refaz se algo do que aparece mudou
func atualizar() -> void:
	if C == null or not C.tem_cla():
		return
	if _assinatura() != _sig:
		_monta()


func _assinatura() -> int:
	return hash([C.cla, C.presenca_feita(), C.semana(), C.meu_cargo(), _posicao])


func _ler_posicao() -> void:
	var p := int(await C.posicao(true))
	if not is_inside_tree() or p == _posicao:
		return
	_posicao = p
	_monta_chips()
	_sig = _assinatura()


func _monta() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_sig = _assinatura()
	var W := size.x
	var H := size.y
	_topo(W)
	_numeros(Vector2(0, 214), Vector2(W, 88))
	var by := 316.0
	var bh := H - by
	var lw := roundf((W - 16.0) * 0.56)
	_mural(Vector2(0, by), Vector2(lw, bh))
	_destaques(Vector2(lw + 16.0, by), Vector2(W - lw - 16.0, bh))


# ---------------- topo: emblema, nome, etiquetas, pontos e presença ----------------

func _topo(W: float) -> void:
	var h := 200.0
	var p := SC.caixa(self, Vector2.ZERO, Vector2(W, h), Color(1.0, 0.79, 0.2, 0.22))
	p.clip_contents = true
	var pw := 300.0
	var px := W - 26.0 - pw
	var dx := px - 26.0                    # linha divisória entre o resumo e a presença
	# faixas inclinadas atrás da presença (marca do jogo), cortadas na divisória
	var deco := Control.new()
	deco.position = Vector2(dx + 1.0, 0)
	deco.size = Vector2(W - dx - 1.0, h)
	deco.clip_contents = true
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(deco)
	deco.draw.connect(func():
		var x0 := px - 70.0 - (dx + 1.0)
		for k in 8:
			var x := x0 + k * 48.0
			var a := 0.1 if k % 3 == 0 else 0.035
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x + 70, 0), Vector2(x + 92, 0), Vector2(x + 22, h),
				Vector2(x, h)]), Color(GOLD.r, GOLD.g, GOLD.b, a)))
	# brilho e emblema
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
	gl.position = Vector2(99.0 - 120.0, 100.0 - 120.0)
	gl.size = Vector2(240, 240)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(gl)
	var e := EMB.novo(int(C.cla.get("emb", 0)), int(C.cla.get("cor", 0)), 150.0)
	e.position = Vector2(24, 25)
	p.add_child(e)
	# nome e TAG (o título fica alto o bastante para a cedilha/descendente não encostar nas etiquetas)
	var x1 := 198.0
	var iw := dx - 28.0 - x1               # 28 px de folga até a divisória
	var ty := 4.0
	var tl := DZUI.label(p, "[%s]" % String(C.cla.get("tag", "")), Vector2.ZERO, 26, GOLD, false, true)
	tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var tw := DZUI.largura(tl)
	var nl := DZUI.label(p, String(C.cla.get("nome", "")), Vector2(x1, ty), 46, Color.WHITE, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nl, iw - tw - 14.0, 0.62)
	var nlw := minf(DZUI.largura(nl), iw - tw - 14.0)
	tl.position = Vector2(x1 + nlw + 14.0, ty + 46.0 * 0.4)
	# etiquetas (nível, entrada, meu cargo, ranking da semana)
	_chips = Control.new()
	_chips.position = Vector2(x1, 84)
	_chips.size = Vector2(iw, 28)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_chips)
	_chips_w = iw
	_monta_chips()
	# pontos do clã dentro do nível (texto e barra contam a mesma coisa: pontos no nível / tamanho do nível)
	var xp := int(C.cla.get("xp", 0))
	var lv := CL.nivel(xp)
	var f := CL.faixa(xp)
	var cap := DZUI.label(p, "PONTOS DO CLÃ", Vector2(x1, 120), 14, GREY, false, true)
	DZUI.cabe(cap, iw * 0.45)
	var vl := DZUI.label(p, "", Vector2(x1, 118), 16, Color.WHITE, false, true)
	vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	vl.size = Vector2(iw, 22)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var prog := 1.0
	var falta := ""
	if f.y > f.x:
		var dentro := clampi(xp - f.x, 0, f.y - f.x)
		prog = float(dentro) / float(f.y - f.x)
		vl.text = "%s / %s" % [T.num(dentro), T.num(f.y - f.x)]
		falta = Game.t("Faltam %s pontos para o nível %d") % [T.num(f.y - xp), lv + 1]
	else:
		vl.text = T.num(xp)
		falta = Game.t("O clã está no nível máximo")
	var bb := DZUI.panel(p, Vector2(x1, 146), Vector2(iw, 12), Color(1, 1, 1, 0.1), 6, Color(0, 0, 0, 0))
	bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bf := DZUI.panel(bb, Vector2.ZERO, Vector2(maxf(12.0, iw * prog), 12), GOLD, 6, Color(0, 0, 0, 0))
	bf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fl := DZUI.label(p, falta, Vector2(x1, 164), 14, GREY, false, true)
	fl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(fl, iw)
	# presença diária
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.08)
	sep.position = Vector2(dx, 20)
	sep.size = Vector2(1, h - 40.0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(sep)
	_presenca(p, Vector2(px, 0), Vector2(pw, h))


func _monta_chips() -> void:
	if not is_instance_valid(_chips):
		return
	for c in _chips.get_children():
		_chips.remove_child(c)
		c.queue_free()
	var tipo := String(C.cla.get("tipo", "aberto"))
	var cg: int = C.meu_cargo()
	var itens := [[Game.t("Nível %d") % CL.nivel(int(C.cla.get("xp", 0))), GOLD, false],
		[String(CL.NOME_TIPO.get(tipo, tipo)), T.cor_tipo(tipo), true],
		[Game.t("Você: %s") % Game.t(CL.nome_cargo(cg)), T.cor_cargo(cg), false]]
	if _posicao > 0:
		itens.append([Game.t("#%d na semana") % _posicao, Color(0.55, 0.78, 1.0), false])
	var x := 0.0
	for it in itens:
		var pl := T.pilula(_chips, String(it[0]), Vector2(x, 0), it[1], 15, 28.0, bool(it[2]))
		if x + pl.size.x > _chips_w:
			pl.queue_free()
			break
		x += pl.size.x + 8.0


## presença diária: o que ganha e o botão (MARCAR PRESENÇA, dourado; feita: PRESENÇA FEITA, apagado, com o check).
## Os ícones (24 px, na mesma coluna) ficam centrados na altura dos números ao lado.
func _presenca(p: Control, pos: Vector2, sz: Vector2) -> void:
	var feita: bool = C.presenca_feita()
	var x := pos.x
	var w := sz.x
	var t := DZUI.label(p, "RECOMPENSA DO DIA", Vector2(x, 18), 22, Color.WHITE, true)
	DZUI.cabe(t, w)
	# +20 pontos do clã
	var st := DZUI.icon(p, "star", Vector2(x, 58), 24, GOLD)
	var a := DZUI.label(p, "+%d" % CL.PONTOS_PRESENCA, Vector2(x + 32.0, 58), 19, Color.WHITE, false, true)
	a.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var aw := DZUI.largura(a)
	var al := DZUI.label(p, "pontos do clã", Vector2(x + 32.0 + aw + 6.0, 60), 16, GREY, false, true)
	DZUI.cabe(al, w - 38.0 - aw)
	# +100 de dinheiro
	var m := TextureRect.new()
	m.texture = load(DINHEIRO)
	m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.position = Vector2(x, 87)
	m.size = Vector2(24, 24)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(m)
	var b := DZUI.label(p, "+%d" % CL.DINHEIRO_PRESENCA, Vector2(x + 32.0, 88), 19, Color.WHITE, false, true)
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var bw := DZUI.largura(b)
	var bl := DZUI.label(p, "de dinheiro", Vector2(x + 32.0 + bw + 6.0, 90), 16, GREY, false, true)
	DZUI.cabe(bl, w - 38.0 - bw)
	if feita:
		for c in [st, a, al, m, b, bl]:
			(c as CanvasItem).modulate.a = 0.45
		T.botao(p, Vector2(x, 126), Vector2(w, 56), "PRESENÇA FEITA", "off", _tocar_presenca, "", "check")
	else:
		var bt := T.botao(p, Vector2(x, 126), Vector2(w, 56), "MARCAR PRESENÇA", "gold", _tocar_presenca, "", "gift")
		_brilha(bt)


## o botão da presença pulsa de leve enquanto não foi feita
func _brilha(bt: Control) -> void:
	var sb := bt.get_theme_stylebox("panel") as StyleBoxFlat
	if sb == null:
		return
	var tw := bt.create_tween().set_loops()
	tw.tween_method(func(v: float): sb.shadow_size = int(v), 6.0, 16.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(v: float): sb.shadow_size = int(v), 16.0, 6.0, 0.8).set_trans(Tween.TRANS_SINE)


func _tocar_presenca() -> void:
	if C.presenca_feita():
		DZUI.som("negado")
		tela.aviso("Você já marcou presença hoje. Volte amanhã!")
		return
	tela.carregando(true)
	var r: Dictionary = await C.presenca()
	if not is_instance_valid(tela):
		return
	tela.carregando(false)
	if bool(r.get("ok", false)):
		DZUI.som("premio")
		tela.aviso(Game.t("Presença marcada! +%d pontos para o clã e +%d de dinheiro.") % [CL.PONTOS_PRESENCA, CL.DINHEIRO_PRESENCA])
		if is_inside_tree():
			_monta()
		return
	DZUI.som("negado")
	var e := String(r.get("erro", "")).strip_edges()
	tela.aviso(e if e != "" else "Não foi possível agora. Tente de novo.")


# ---------------- números: membros, pontos da semana, líder e criação ----------------

func _numeros(pos: Vector2, sz: Vector2) -> void:
	var p := SC.caixa(self, pos, sz)
	var m: Dictionary = C.cla.get("m", {}) if C.cla.get("m") is Dictionary else {}
	var xp := int(C.cla.get("xp", 0))
	var n := m.size() if not m.is_empty() else int(C.cla.get("n", 0))
	var v := CL.vagas(xp)
	var lider := String(C.cla.get("lider", ""))
	var ln := String((m.get(lider, {}) as Dictionary).get("nome", "—"))
	var cel := [["team", "MEMBROS", "%d/%d" % [n, v], Color.WHITE],
		["chart", "PONTOS DA SEMANA", T.num(C.pontos_semana()), Color.WHITE],
		["star", "LÍDER", ln, GOLD],
		["clock", "CRIADO EM", T.data(int(C.cla.get("t", 0))), Color.WHITE]]
	var cw := sz.x / cel.size()
	for i in cel.size():
		var c: Array = cel[i]
		var x := i * cw
		if i > 0:
			var sep := ColorRect.new()
			sep.color = Color(1, 1, 1, 0.08)
			sep.position = Vector2(x, 16)
			sep.size = Vector2(1, sz.y - 32.0)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(sep)
		DZUI.icon(p, String(c[0]), Vector2(x + 22.0, 37), 28, GOLD)      # no meio da linha do valor
		var cl := DZUI.label(p, String(c[1]), Vector2(x + 62.0, 16), 13, GREY, false, true)
		DZUI.cabe(cl, cw - 76.0)
		var vl := DZUI.label(p, String(c[2]), Vector2(x + 62.0, 34), 26, c[3], true)
		vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(vl, cw - 76.0, 0.6)


# ---------------- mural do líder e descrição ----------------

func _mural(pos: Vector2, sz: Vector2) -> void:
	var p := SC.caixa(self, pos, sz)
	var x0 := 22.0
	var w := sz.x - x0 * 2.0
	SC.titulo_secao(p, "pin", "MURAL DO LÍDER", Vector2(x0, 16), w - 130.0)
	if C.pode("ajustes"):
		var ed := Control.new()
		p.add_child(ed)
		var el := DZUI.label(ed, "EDITAR", Vector2(28, 0), 16, GOLD, false, true)
		var ew := minf(DZUI.largura(el), 110.0)
		DZUI.cabe(el, ew)
		el.size = Vector2(ew + 4.0, 52)
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.icon(ed, "edit", Vector2(0, 15), 22, GOLD)
		ed.size = Vector2(ew + 36.0, 52)
		ed.position = Vector2(x0 + w - ed.size.x, 4)
		DZUI.hit(ed, func(): tela.ir("ajustes"), "aba")
	var av := String(C.cla.get("aviso", "")).strip_edges()
	var mb := DZUI.panel(p, Vector2(x0, 58), Vector2(w, 102), Color(1.0, 0.79, 0.2, 0.06), 8, Color(1.0, 0.79, 0.2, 0.18))
	mb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fx := ColorRect.new()
	fx.color = GOLD
	fx.position = Vector2(0, 12)
	fx.size = Vector2(4, 78)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mb.add_child(fx)
	var ml := DZUI.label(mb, "", Vector2(20, 10), 18, TXT if av != "" else Color(1, 1, 1, 0.38), false, av != "")
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ml.size = Vector2(w - 36.0, 82)
	ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if av != "":
		ml.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		ml.text = av
	else:
		ml.text = "Sem avisos"
	DZUI.cabe_bloco(ml, 82.0)
	var sy := 176.0
	SC.titulo_secao(p, "doc", "SOBRE O CLÃ", Vector2(x0, sy), w)
	var desc := String(C.cla.get("desc", "")).strip_edges()
	var dh := sz.y - (sy + 42.0) - 16.0
	var dl := DZUI.label(p, "", Vector2(x0, sy + 40.0), 17, Color(0.8, 0.82, 0.86) if desc != "" else Color(1, 1, 1, 0.38), false,
		desc == "")
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.size = Vector2(w, dh)
	if desc != "":
		dl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		dl.text = desc
	else:
		dl.text = "Sem descrição"
	DZUI.cabe_bloco(dl, dh)


# ---------------- destaques da semana ----------------

func _destaques(pos: Vector2, sz: Vector2) -> void:
	var p := SC.caixa(self, pos, sz)
	var x0 := 22.0
	var w := sz.x - x0 * 2.0
	SC.titulo_secao(p, "trophy", "DESTAQUES DA SEMANA", Vector2(x0, 16), w - 140.0)
	# VER TODOS (abre MEMBROS)
	var vt := Control.new()
	p.add_child(vt)
	var vl := DZUI.label(vt, "VER TODOS", Vector2(0, 0), 16, GOLD, false, true)
	var vw := minf(DZUI.largura(vl), 120.0)
	DZUI.cabe(vl, vw)
	vl.size = Vector2(vw + 4.0, 52)
	vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.icon(vt, "next", Vector2(vw + 4.0, 16), 20, GOLD)
	vt.size = Vector2(vw + 28.0, 52)
	vt.position = Vector2(x0 + w - vt.size.x, 4)
	DZUI.hit(vt, func(): tela.ir("membros"), "aba")
	var L: Array = C.membros().filter(func(m): return int(m.get("sem", 0)) > 0)
	L.sort_custom(func(a, b):
		if int(a.sem) != int(b.sem):
			return int(a.sem) > int(b.sem)
		return int(a.get("xp", 0)) > int(b.get("xp", 0)))
	if L.is_empty():
		T.vazio(p, Rect2(0, 52, sz.x, sz.y - 60.0), "trophy", "Ninguém pontuou nesta semana",
			"Jogue partidas e marque presença para somar pontos.")
		return
	var rh := 66.0
	var gap := 8.0
	var y := 60.0
	for i in mini(3, L.size()):
		var m: Dictionary = L[i]
		var cg := int(m.get("cg", 0))
		var r := DZUI.panel(p, Vector2(x0, y), Vector2(w, rh), Color(1, 1, 1, 0.035), 8, Color(1, 1, 1, 0.06))
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var md := DZUI.panel(r, Vector2(12, 13), Vector2(40, 40), MEDALHAS[i], 20, Color(1, 1, 1, 0.45))
		md.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nl := DZUI.label(md, str(i + 1), Vector2.ZERO, 22, INK, true)
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nl.size = Vector2(40, 40)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var pw := 110.0
		var pl := DZUI.label(r, T.num(int(m.get("sem", 0))), Vector2(w - 14.0 - pw, 7), 25, GOLD, true)
		pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		pl.size = Vector2(pw, 32)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var pc := DZUI.label(r, "PONTOS", Vector2(w - 14.0 - pw, 39), 12, GREY, false, true)
		pc.size = Vector2(pw, 18)
		pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var nw := w - 66.0 - pw - 24.0
		var nm := DZUI.label(r, String(m.get("nome", "")), Vector2(66, 9), 19, Color.WHITE, false, true)
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		T.corta(nm, nw)
		var cl := DZUI.label(r, CL.nome_cargo(cg), Vector2(66, 36), 14, T.cor_cargo(cg), false, true)
		DZUI.cabe(cl, nw)
		y += rh + gap
