## DZ ROYALE > ROUPAS / ARMAS / VEÍCULOS (uma aba para os três baús; cat vem da tela).
##  - esquerda: o baú 3D da categoria no palco (dzr_palco.gd + dzr_bau.gd; sem eles, um baú desenhado), os botões
##    ABRIR COM 1 CARTÃO e ABRIR COM $ 1.000, ABERTURA RÁPIDA e VER PROBABILIDADES;
##  - direita: (ARMAS) a categoria de arma; os itens mais raros que podem sair para o jogador, com raridade, chance e
##    durações; tocar num item mostra os detalhes.
extends Control

const E := preload("res://scripts/dz_royale/dzr_estilo.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const DZR := preload("res://scripts/dz_royale/dzr.gd")
const CFG := preload("res://scripts/dz_royale/dzr_config.gd")
const IT := preload("res://scripts/dz_royale/dzr_itens.gd")
const PALCO := "res://scripts/dz_royale/dzr_palco.gd"
const BAU3D := "res://scripts/dz_royale/dzr_bau.gd"
const MAX_VITRINE := 12

var tela
var cat := "roupas"
var sub := ""
var _dir: Control
var _bt_c: Panel
var _bt_d: Panel
var _rap: Panel
var _det: Node                     # janela de detalhe (camada própria, por cima de toda a tela)
var _palco: Control
var _bau: Node3D
var _tw_idle: Tween


func montar() -> void:
	if cat == "armas":
		sub = String(tela.dados.get("sub", "")) if tela and tela.dados is Dictionary else ""
		if IT.nome_sub(sub) == "":
			sub = "fuzis"
	var W := size.x
	var H := size.y
	var cor: Color = E.CAT_COR[cat]
	var lw := minf(430.0, W * 0.42)
	E.titulo(self, Game.t("BAÚ DE %s") % Game.t(String(E.CAT_NOME[cat])), Vector2(0, 0), lw, 24)
	# ---- palco do baú ----
	var sh := H - 44.0 - 196.0
	var st := E.painel(self, Vector2(0, 44), Vector2(lw, sh), Color(cor, 0.6), 14, 0.8, Color(0.05, 0.05, 0.08, 0.96))
	st.clip_contents = true
	st.name = "Palco"
	var gl := TextureRect.new()
	gl.texture = E.tex_brilho()
	gl.material = E.mat_soma()
	gl.modulate = Color(cor, 0.4)
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.position = Vector2(lw * 0.5 - 230, sh * 0.62 - 230)
	gl.size = Vector2(460, 460)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.add_child(gl)
	if not _palco_3d(st):
		_bau_2d(st, cor)
	var aberto := bool(CFG.bau(cat).get("ativo", false))
	if not aberto:
		var fx := E.painel(st, Vector2(20, sh - 56.0), Vector2(lw - 40.0, 40), Color(E.VERMELHO, 0.7), 8, 0.0, Color(0.15, 0.03, 0.06, 0.92))
		var fl := E.rotulo(fx, "Este baú está fechado no momento.", Vector2.ZERO, 16, E.TXT, false, lw - 40.0)
		fl.size = Vector2(lw - 40.0, 40)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# ---- botões de abrir ----
	var y := 44.0 + sh + 12.0
	var pc := DZR.preco(cat, "cartao")
	var pd := DZR.preco(cat, "din")
	var txt_c := Game.t("ABRIR COM 1 CARTÃO") if pc == 1 else Game.t("ABRIR COM %d CARTÕES") % pc
	var txt_d := Game.t("ABRIR COM %s") % E.din(pd)
	if pc > 0:
		_bt_c = E.botao(self, Vector2(0, y), Vector2(lw, 58), txt_c, "roxo", func(): tela.pedir_abrir(cat, sub, "cartao"),
			"confirmar", E.TEX_TRANSF_P)
		_bt_c.get_node("L").auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		y += 66.0
	if pd > 0:
		_bt_d = E.botao(self, Vector2(0, y), Vector2(lw, 58), txt_d, "ouro", func(): tela.pedir_abrir(cat, sub, "din"),
			"confirmar", E.DINHEIRO)
		_bt_d.get_node("L").auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		y += 66.0
	var cw := (lw - 10.0) * 0.5
	_rap = E.chave(self, Vector2(0, H - 44.0), Vector2(cw, 40), "ABERTURA RÁPIDA", tela.rapido(), _troca_rapido)
	E.chip(self, Vector2(cw + 10.0, H - 44.0), Vector2(cw, 40), "VER PROBABILIDADES", false,
		func(): tela.ir("chances", {"cat": cat, "sub": sub}))
	# ---- lado direito ----
	_dir = Control.new()
	_dir.position = Vector2(lw + 18.0, 0)
	_dir.size = Vector2(W - lw - 18.0, H)
	_dir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dir)
	_monta_direita()
	atualizar()


func _troca_rapido() -> void:
	tela.set_rapido(not tela.rapido())
	var pos := _rap.position
	var tam := _rap.size
	_rap.queue_free()
	_rap = E.chave(self, pos, tam, "ABERTURA RÁPIDA", tela.rapido(), _troca_rapido)


func _monta_direita() -> void:
	for c in _dir.get_children():
		c.queue_free()
	var W := _dir.size.x
	var H := _dir.size.y
	var y := 0.0
	if cat == "armas":
		var x := 0.0
		var ws := []
		var total := 0.0
		for S in IT.SUB_ARMAS:
			var w := E.chip_w(String(S[1]), 40.0, 80.0)
			ws.append(w)
			total += w
		var k := minf(1.0, (W - 8.0 * (IT.SUB_ARMAS.size() - 1)) / total)
		for i in IT.SUB_ARMAS.size():
			var S: Array = IT.SUB_ARMAS[i]
			var id := String(S[0])
			var w: float = ws[i] * k
			E.chip(_dir, Vector2(x, 0), Vector2(w, 40), String(S[1]), id == sub, func(): _troca_sub(id))
			x += w + 8.0
		y = 54.0
	E.titulo(_dir, "ITENS MAIS RAROS", Vector2(0, y), W * 0.7, 22)
	y += 44.0 if cat != "armas" else 36.0      # sem as abas de armas, a grade começa na altura do palco do baú
	var tab := DZR.tabela(cat, sub)
	var itens := _vitrine(tab)
	var nota_h := 74.0
	var gh := H - y - nota_h
	if itens.is_empty():
		E.bloco(_dir, "Você já tem para sempre todos os itens que podem sair deste baú.", Vector2(0, y + 40.0),
			Vector2(W, 80), 18, E.CINZA, true)
	else:
		var cols := 5 if W >= 820.0 else (4 if W >= 540.0 else 3)
		var cwid := floorf((W - 14.0 - 10.0 * (cols - 1)) / cols)
		var chh := roundf(cwid * 0.86) + 52.0
		# a grade começa 12 px antes (esquerda e cima) com a mesma margem por dentro: os quadros ficam no lugar e o
		# brilho dos lendários/míticos da 1ª coluna e da 1ª linha não é cortado
		var g := E.grade(_dir, Vector2(-12, y - 12.0), Vector2(W + 12.0, gh + 12.0), cols, 10, 12)
		for it in itens:
			g.add_child(_celula(it, tab, Vector2(cwid, chh)))
	# ---- notas ----
	var nada := int(tab.bp.get("nada", 0))
	var nota := Game.t("Todos os itens são temporários. Itens permanentes que você já possui não saem.")
	if nada > 0:
		nota += " " + Game.t("Chance de não ganhar nada: %s.") % E.pct(nada)
	E.bloco(_dir, nota, Vector2(0, H - nota_h + 8.0), Vector2(W, nota_h - 8.0), 15, E.CINZA, false, false)


func _troca_sub(id: String) -> void:
	if id == sub:
		return
	sub = id
	if tela and tela.dados is Dictionary:
		tela.dados["sub"] = id
	_monta_direita()


## os itens da vitrine: destaques da equipe primeiro, depois da raridade mais alta para a mais baixa (dentro da
## raridade, o de menor chance primeiro), até MAX_VITRINE
func _vitrine(tab: Dictionary) -> Array:
	var out := []
	var vistos := {}
	var dest = CFG.dados().get("destaques", {})
	if dest is Dictionary and dest.get(cat) is Array:
		for k in dest[cat]:
			for r in CFG.RARS:
				for it in tab.pools.get(r, []):
					if String(it.k) == String(k) and not vistos.has(it.k):
						out.append(it)
						vistos[it.k] = true
	for i in range(CFG.RARS.size() - 1, -1, -1):
		var pool: Array = (tab.pools.get(CFG.RARS[i], []) as Array).duplicate()
		pool.sort_custom(func(a, b): return float(a.peso) < float(b.peso))
		for it in pool:
			if out.size() >= MAX_VITRINE:
				return out
			if not vistos.has(it.k):
				out.append(it)
				vistos[it.k] = true
	return out


func _celula(it: Dictionary, tab: Dictionary, tam: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = tam
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var ah := tam.y - 52.0
	var q := E.quadro_item(c, Vector2.ZERO, Vector2(tam.x, ah), it, false, false)
	var et := E.etiqueta_rar(q, String(it.rar), Vector2(6, 6), 13)
	# a imagem fica na caixa embaixo da etiqueta (não passa por baixo dela)
	var img := q.get_node_or_null("Img") as Control
	if img:
		var topo := et.position.y + et.size.y + 6.0
		img.position = Vector2(8.0, topo)
		img.size = Vector2(tam.x - 16.0, maxf(ah - topo - 8.0, 24.0))
	# nome e chance na letra estreita do título (sem espaço extra): cabem com 13 px ou mais mesmo na grade de 1280;
	# nome comprido demais ganha "…" (o nome inteiro está no detalhe); a chance vem antes e não é cortada
	var n := E.rotulo_pronto(c, Game.t(String(it.nome)), Vector2(0, ah + 2.0), 14, E.TXT, true)
	n.add_theme_font_override("font", TEMA.fonte_titulo(0))
	n.size = Vector2(tam.x, 22)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(n, tam.x - 4.0, 0.93)
	var ch := DZR.chance_item(tab, it)
	var info := E.rotulo_pronto(c, E.pct_fino(ch) + "  ·  " + E.dias_curto(it.dias), Vector2(0, ah + 24.0), 14, E.rar_cor(String(it.rar)), false)
	info.add_theme_font_override("font", TEMA.fonte_titulo(0))
	info.size = Vector2(tam.x, 22)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(info, tam.x, 0.6)   # chance e duração sempre inteiras, mesmo na grade estreita (4:3)
	var b := DZUI.hit(c, func(): _detalhe(it, tab), "toque")
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


# ---------------- detalhe de um item ----------------
func _detalhe(it: Dictionary, tab: Dictionary) -> void:
	_fecha_det()
	var vs := get_viewport().get_visible_rect().size
	var ly := CanvasLayer.new()
	ly.layer = 21
	add_child(ly)
	_det = ly
	var dim := ColorRect.new()
	dim.color = TEMA.VEU
	dim.position = Vector2.ZERO
	dim.size = vs
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.theme = E.tema()
	ly.add_child(dim)
	DZUI.hit(dim, _fecha_det, "fechar")
	var pw := minf(680.0, vs.x - 80.0)
	var ph := 340.0
	var r := String(it.rar)
	var c := E.rar_cor(r)
	var p := E.painel(dim, Vector2((vs.x - pw) * 0.5, (vs.y - ph) * 0.5), Vector2(pw, ph), Color(c, 0.9), 14, 1.0, Color(0.07, 0.065, 0.1, 0.99))
	p.add_theme_stylebox_override("panel", TEMA.caixa_janela(false, {"cor_faixa": c}))   # a janela do tema na cor da raridade
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	E.quadro_item(p, Vector2(20, 20), Vector2(260, ph - 40.0), it, false, false)
	var x := 300.0
	var w := pw - x - 22.0
	E.etiqueta_rar(p, r, Vector2(x, 24), 16)
	var nm := E.rotulo_pronto(p, Game.t(String(it.nome)), Vector2(x, 60), 26, E.TXT, true)
	nm.size = Vector2(w, 34)
	DZUI.cabe(nm, w, 0.6)
	var g := E.rotulo_pronto(p, Game.t(String(it.grupo)), Vector2(x, 96), 16, E.CINZA, false)
	g.size = Vector2(w, 24)
	var linhas := [[Game.t("Chance"), E.pct_fino(DZR.chance_item(tab, it))], [Game.t("Duração"), E.dias_lista(it.dias)]]
	var fim := IT.ate(it)
	var agora_t := DZR.agora()
	if agora_t > 0 and fim > agora_t:
		var s := fim - agora_t
		var t := Game.t("%d DIAS") % (s / 86400) if s >= 86400 * 2 else (Game.t("1 DIA") if s >= 86400 else Game.t("menos de 1 dia"))
		linhas.append([Game.t("Você tem por mais"), t])
	var y := 132.0
	for ln in linhas:
		var a := E.rotulo_pronto(p, String(ln[0]), Vector2(x, y), 16, E.CINZA, false)
		a.size = Vector2(w * 0.5, 28)
		a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var b := E.rotulo_pronto(p, String(ln[1]), Vector2(x + w * 0.45, y), 17, c, true)
		b.size = Vector2(w * 0.55, 28)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(b, w * 0.55, 0.6)
		var sep := ColorRect.new()
		sep.color = Color(TEMA.METAL, 0.16)
		sep.position = Vector2(x, y + 30)
		sep.size = Vector2(w, 1)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(sep)
		y += 34.0
	E.bloco(p, "Se sair de novo, o tempo é somado ao que falta.", Vector2(x, y + 6.0), Vector2(w, 44), 14, E.CINZA, false)
	E.botao(p, Vector2(x, ph - 72.0), Vector2(w, 52), "OK", "roxo", _fecha_det, "fechar")
	p.pivot_offset = p.size * 0.5
	p.scale = Vector2.ONE * 0.92
	p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.12)


func _fecha_det() -> bool:
	if is_instance_valid(_det):
		_det.queue_free()
		_det = null
		return true
	return false


func voltar() -> bool:
	return _fecha_det()


# ---------------- baú 3D (palco) ----------------
func _palco_3d(st: Panel) -> bool:
	if not ResourceLoader.exists(PALCO) or not ResourceLoader.exists(BAU3D):
		return false
	var SP = load(PALCO)
	var SB = load(BAU3D)
	if not (SP is GDScript and SB is GDScript) or not SP.can_instantiate() or not SB.can_instantiate():
		return false
	_palco = SP.new()
	st.add_child(_palco)
	_palco.position = Vector2.ZERO
	_palco.call("montar", st.size)
	_bau = SB.call("novo", cat)
	if _bau == null:
		_palco.queue_free()
		_palco = null
		return false
	(_palco.get("raiz") as Node3D).add_child(_bau)
	var cam: Dictionary = _bau.call("camera_fechado")
	_palco.call("enquadrar", cam.pos, cam.alvo, cam.fov)
	# parado: energia respirando devagar, sem abrir (a abertura é na outra tela)
	_bau.set("energia", 0.35)
	_tw_idle = create_tween().set_loops()
	_tw_idle.tween_property(_bau, "energia", 0.75, 1.6).set_trans(Tween.TRANS_SINE)
	_tw_idle.tween_property(_bau, "energia", 0.35, 1.6).set_trans(Tween.TRANS_SINE)
	return true


## baú desenhado (sem o palco 3D)
func _bau_2d(st: Panel, cor: Color) -> void:
	var w := st.size.x
	var h := st.size.y
	var bw := minf(w * 0.62, 250.0)
	var bh := bw * 0.56
	var cx := w * 0.5
	var cy := h * 0.58
	var corpo := E.painel(st, Vector2(cx - bw * 0.5, cy - bh * 0.2), Vector2(bw, bh), Color(E.OURO, 0.9), 10, 0.0, Color(0.09, 0.09, 0.12, 1))
	corpo.add_theme_stylebox_override("panel", _cx_bau(10.0))     # a borda dourada grossa (caixa própria: a do kit é compartilhada)
	var tampa := E.painel(st, Vector2(cx - bw * 0.54, cy - bh * 0.62), Vector2(bw * 1.08, bh * 0.46), Color(E.OURO, 0.9), 14, 0.0, Color(0.12, 0.11, 0.16, 1))
	tampa.add_theme_stylebox_override("panel", _cx_bau(14.0))
	for fx in [0.22, 0.78]:
		var faixa := DZUI.panel(st, Vector2(cx - bw * 0.5 + bw * fx - 5.0, cy - bh * 0.62), Vector2(10, bh * 1.42), Color(cor, 0.85), 3, Color(0, 0, 0, 0))
		faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var trava := E.painel(st, Vector2(cx - 26.0, cy - bh * 0.3), Vector2(52, 56), Color(cor, 1.0), 10, 1.0, Color(0.05, 0.04, 0.08, 1))
	DZUI.icon(trava, String(E.CAT_ICONE[cat]), Vector2(10, 12), 32, cor)
	var tw := trava.create_tween().set_loops()
	tw.tween_property(trava, "modulate", Color(1.35, 1.35, 1.35), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(trava, "modulate", Color.WHITE, 0.9).set_trans(Tween.TRANS_SINE)


## caixa do baú desenhado: grafite com a borda dourada de 3 pontos e os cantos cortados
static func _cx_bau(ch: float) -> StyleBox:
	return TEMA.caixa({"cor_topo": TEMA.CHUMBO_2, "cor_base": TEMA.GRAFITE_2, "borda": 3.0, "cor_borda": Color(E.OURO, 0.9),
		"cor_borda_base": Color(E.OURO.darkened(0.3), 0.9), "cor_filete": Color(E.OURO_CLARO, 0.2), "chanfros": [ch, 0, ch, 0],
		"margens": [0, 0]})


func atualizar() -> void:
	var pc := DZR.preco(cat, "cartao")
	var pd := DZR.preco(cat, "din")
	if is_instance_valid(_bt_c):
		E.estilo_botao(_bt_c, "roxo" if DZR.transformados() >= pc and bool(CFG.bau(cat).get("ativo", false)) else "off")
	if is_instance_valid(_bt_d):
		E.estilo_botao(_bt_d, "ouro" if int(Game.profile.get("coins", 0)) >= pd and bool(CFG.bau(cat).get("ativo", false)) else "off")


func sair() -> void:
	if _tw_idle:
		_tw_idle.kill()
