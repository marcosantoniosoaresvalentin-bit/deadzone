## RANKING (aba da tela do clã): os 50 clãs com mais pontos.
##  - em cima: RANKING DE CLÃS e os botões SEMANAL / GERAL; embaixo do título, o que conta (semanal: os pontos desta
##    semana e quanto falta para ela virar; geral: os pontos totais);
##  - a lista (C.ranking): posição (1º a 3º em ouro, prata e bronze), emblema, nome e [TAG], nível, membros e pontos
##    (semanal: sem; geral: xp); o meu clã fica marcado em dourado;
##  - no pé, fixo: o meu clã com a posição dele (da lista ou de C.posicao, quando está fora dela), só quando a linha
##    dele não está inteira à vista na lista (rolar mostra ou esconde; sem o pé a lista desce até embaixo);
##  - carregando: a rodinha; sem clãs: o aviso no meio. Cada lista fica guardada 1 minuto (trocar de botão não relê).
## mostrar(lista) desenha uma lista pronta (testes de tela, sem nuvem).
extends Control

const SC := preload("res://scripts/sala_criar.gd")
const SL := preload("res://scripts/salas_lista.gd")
const EMB := preload("res://scripts/cla_emblema.gd")
const GOLD := Color(1, 0.79, 0.2)
const GREY := Color(0.66, 0.69, 0.74)
const TXT := Color(0.88, 0.9, 0.93)
const INK := Color("1a1405")
const FUNDO_LINHA := Color(0.06, 0.065, 0.075, 0.92)
const MEDALHAS := [Color(1, 0.79, 0.2), Color(0.8, 0.83, 0.88), Color(0.86, 0.54, 0.3)]
const ROW_H := 72.0
const SEP := 8                   # espaço entre as linhas da lista
const FOLGA := 6                 # + SEP: 14 px livres depois da última linha (a sombra de baixo não cobre ela)
const PE := ROW_H + 18.0         # altura do meu clã fixo no pé (linha + o traço em cima dele)
const SOMBRA := Vector2(28, 36)  # sombras da lista que rola (em cima, embaixo): tela.esmaecer
const GUARDA := 60000            # ms que uma lista lida continua valendo

var tela                         # a tela do clã (cla_tela.gd)
var C: Node                      # o nó Cla
var _semanal := true
var _req := 0                    # pedido de lista mais novo (resposta velha é ignorada)
var _cache := {}                 # semanal -> {ms, lista}
var _pos := {}                   # semanal -> posição do meu clã (C.posicao) quando ele está fora da lista
var _dados: Array = []           # a lista desenhada
var _carregando := false
var _raiz: Control
var _box: Panel
var _botoes: Control
var _sub: Label
var _scroll: ScrollContainer
var _lista: VBoxContainer
var _rodape: Control
var _fio: ColorRect              # o traço dourado em cima do meu clã no pé
var _alt_cheia := 0.0            # altura da lista sem o pé
var _pe_pedido := false          # _conferir_pe já pedido (roda no fim do quadro)
var _vazio: Control
var _lw := 0.0
var _col := {}


func montar() -> void:
	C = tela.C
	_montar()
	_carregar()


func atualizar() -> void:
	if C == null or not C.tem_cla():
		return                   # saí do clã: a tela refaz as abas
	_desenhar(_dados, _carregando)


## desenha uma lista pronta (testes; [{cid, nome, tag, emb, cor, n, xp, sem}]); posicao >= 0: a do meu clã fora dela
func mostrar(lista: Array, posicao := -1) -> void:
	_req += 1
	_carregando = false
	_cache[_semanal] = {"ms": Time.get_ticks_msec(), "lista": lista}
	if posicao >= 0:
		_pos[_semanal] = posicao
	_desenhar(lista, false)
	_carregar_posicao(_req, _semanal)


func _montar() -> void:
	_raiz = Control.new()
	_raiz.size = size
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	var W := size.x
	var H := size.y
	_box = SC.caixa(_raiz, Vector2.ZERO, size)
	var x0 := 22.0
	var w := W - x0 * 2.0
	_botoes = Control.new()
	_botoes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_botoes)
	var bw := 176.0
	# terminam na borda direita da lista, como os botões dos cabeçalhos das outras abas
	_botoes.position = Vector2(x0 + w - (bw * 2.0 + 12.0), 12)
	_botoes.size = Vector2(bw * 2.0 + 12.0, 54)
	_pinta_botoes()
	SC.titulo_secao(_box, "trophy", "RANKING DE CLÃS", Vector2(x0, 22), _botoes.position.x - x0 - 24.0)
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
	ln.position = Vector2(x0, 78)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(ln)
	DZUI.icon(_box, "clock", Vector2(x0, 92), 20, GOLD)
	_sub = DZUI.label(_box, "", Vector2(x0 + 30.0, 91), 16, GREY, false, true)
	_sub.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# títulos das colunas e a lista (com o meu clã no pé, a lista termina em cima dele; sem o pé, desce até embaixo)
	var rod := 0.0 if not C.tem_cla() else PE
	_alt_cheia = H - 150.0 - 12.0
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 150)
	_scroll.size = Vector2(W - 24.0, _alt_cheia - rod)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(_scroll)
	tela.esmaecer(_scroll, SOMBRA.x, SOMBRA.y)
	_scroll.get_v_scroll_bar().value_changed.connect(_pedir_pe)
	_lw = _scroll.size.x - 14.0
	_colunas(_lw)
	for c in [["#", "pos"], ["CLÃ", "emb"], ["NÍVEL", "nv"], ["MEMBROS", "n"], ["PONTOS", "pts"]]:
		var cl: Array = _col[c[1]]
		var hw: float = cl[1] if c[1] != "emb" else float(_col.nome[0]) + float(_col.nome[1]) - float(cl[0])
		var hl := DZUI.label(_box, String(c[0]), Vector2(12.0 + float(cl[0]), 124), 14, GREY, false, true)
		hl.size = Vector2(hw, 20)
		if c[1] != "emb":
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(hl, hw)
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(_lw, 0)
	_lista.add_theme_constant_override("separation", SEP)
	_scroll.add_child(_lista)
	# o meu clã, fixo no pé (_conferir_pe mostra ou esconde)
	if rod > 0.0:
		_fio = ColorRect.new()
		_fio.color = Color(1, 0.79, 0.2, 0.25)
		_fio.position = Vector2(x0, H - 12.0 - ROW_H - 9.0)
		_fio.size = Vector2(w, 1)
		_fio.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(_fio)
		_rodape = Control.new()
		_rodape.position = Vector2(12, H - 12.0 - ROW_H)
		_rodape.size = Vector2(_lw, ROW_H)
		_rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(_rodape)
	_vazio = Control.new()
	_vazio.position = _scroll.position
	_vazio.size = _scroll.size
	_vazio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_vazio)


## colunas da linha (da direita para a esquerda); o nome fica com o que sobra
func _colunas(lw: float) -> void:
	var k := clampf(lw / 960.0, 1.0, 1.3)
	var x := lw - 14.0
	for c in [["pts", 150.0], ["n", 128.0], ["nv", 96.0]]:
		var cw: float = float(c[1]) * k
		x -= cw
		_col[c[0]] = [x, cw]
	_col["pos"] = [0.0, 60.0]
	_col["emb"] = [66.0, 52.0]
	_col["nome"] = [132.0, x - 132.0 - 14.0]


## SEMANAL / GERAL (o escolhido fica dourado)
func _pinta_botoes() -> void:
	for c in _botoes.get_children():
		_botoes.remove_child(c)
		c.queue_free()
	var bw := (_botoes.size.x - 12.0) * 0.5
	SC.botao(_botoes, Vector2.ZERO, Vector2(bw, 54), "SEMANAL", "gold" if _semanal else "dark", func(): _escolher(true), "aba")
	SC.botao(_botoes, Vector2(bw + 12.0, 0), Vector2(bw, 54), "GERAL", "dark" if _semanal else "gold", func(): _escolher(false), "aba")


func _escolher(semanal: bool) -> void:
	if semanal == _semanal:
		return
	_semanal = semanal
	_pinta_botoes()
	_scroll.scroll_vertical = 0
	_carregar()


func _carregar() -> void:
	_req += 1
	var meu := _req
	var sem := _semanal
	var c = _cache.get(sem)
	if c is Dictionary and Time.get_ticks_msec() - int(c.ms) < GUARDA:
		_carregando = false
		_desenhar(c.lista, false)
		_carregar_posicao(meu, sem)
		return
	_carregando = true
	_desenhar([], true)
	var L: Array = await C.ranking(sem)
	if meu != _req or not is_instance_valid(_lista):
		return
	_carregando = false
	if not L.is_empty():
		_cache[sem] = {"ms": Time.get_ticks_msec(), "lista": L}      # lista vazia (ou sem internet) relê da próxima vez
	_desenhar(L, false)
	_carregar_posicao(meu, sem)


## posição do meu clã quando ele não está na lista (C.posicao: 0 = sem posição)
func _carregar_posicao(meu: int, sem: bool) -> void:
	if not C.tem_cla() or _indice_meu(_dados) >= 0 or _pos.has(sem):
		return
	var p: int = await C.posicao(sem)
	if meu != _req or not is_instance_valid(_lista):
		return
	_pos[sem] = p
	_desenhar_rodape()


## a lista do jeito que a tela usa (campos conferidos), em ordem de pontos, até 50
func _arrumar(lista: Array) -> Array:
	var out := []
	for e in lista:
		if not (e is Dictionary):
			continue
		var d := e as Dictionary
		out.append({"cid": String(d.get("cid", "")), "nome": String(d.get("nome", "")), "tag": String(d.get("tag", "")),
			"emb": int(d.get("emb", 0)), "cor": int(d.get("cor", 0)), "n": maxi(0, int(d.get("n", 0))),
			"xp": maxi(0, int(d.get("xp", 0))), "sem": maxi(0, int(d.get("sem", 0)))})
	var k := "sem" if _semanal else "xp"
	out.sort_custom(func(a, b):
		if int(a[k]) != int(b[k]):
			return int(a[k]) > int(b[k])
		return String(a.nome).naturalnocasecmp_to(String(b.nome)) < 0)
	return out.slice(0, 50)


func _indice_meu(lista: Array) -> int:
	if C.cid == "":
		return -1
	for i in lista.size():
		if String((lista[i] as Dictionary).get("cid", "")) == C.cid:
			return i
	return -1


func _desenhar(lista: Array, carregando: bool) -> void:
	var rolagem := _scroll.scroll_vertical
	_dados = _arrumar(lista)
	for c in _lista.get_children():
		_lista.remove_child(c)
		c.queue_free()
	_sub.text = (Game.t("Pontos desta semana") + "   ·   " + _fim_semana()) if _semanal else Game.t("Pontos totais desde a criação do clã")
	_sub.add_theme_font_size_override("font_size", 16)
	DZUI.cabe(_sub, _box.size.x - 44.0 - 30.0)
	var meu := _indice_meu(_dados)
	for i in _dados.size():
		_linha(_lista, _dados[i], i + 1, i == meu, false)
	if not _dados.is_empty():
		var fim := Control.new()     # folga depois da última linha
		fim.custom_minimum_size = Vector2(0, FOLGA)
		fim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lista.add_child(fim)
	_desenhar_vazio(carregando)
	_desenhar_rodape()
	_scroll.set_deferred("scroll_vertical", rolagem)
	_pedir_pe()


func _pedir_pe(_v = null) -> void:
	if _pe_pedido:
		return
	_pe_pedido = true
	_conferir_pe.call_deferred()     # depois da rolagem voltar e fora da arrumação da lista (que muda a altura)


## o meu clã no pé só quando a linha dele não está inteira à vista na lista (fora dela ou embaixo das sombras das
## pontas); sem o pé, a lista usa a altura toda. A conta é feita com a lista na altura toda: o que cabe inteiro nela
## não precisa do pé, e esconder o pé não tira a linha da vista (a lista só cresce para baixo), então não pisca.
func _conferir_pe() -> void:
	_pe_pedido = false
	if not is_instance_valid(_rodape) or not is_instance_valid(_scroll):
		return
	var i := _indice_meu(_dados)
	var mostra := true
	if i >= 0:
		var v := _scroll.get_v_scroll_bar().value
		var alto := float(_dados.size()) * (ROW_H + SEP) + FOLGA
		var cima := SOMBRA.x if v > 1.0 else 0.0                                  # sombra de cima: lista rolada
		var baixo := _alt_cheia - (SOMBRA.y if v < alto - _alt_cheia - 1.0 else 0.0)   # de baixo: tem mais embaixo
		var y := float(i) * (ROW_H + SEP) - v
		mostra = y < cima - 1.0 or y + ROW_H > baixo + 1.0
	_rodape.visible = mostra
	_fio.visible = mostra
	var alt := _alt_cheia - (PE if mostra else 0.0)
	if not is_equal_approx(_scroll.size.y, alt):
		_scroll.size = Vector2(_scroll.size.x, alt)


func _desenhar_vazio(carregando: bool) -> void:
	for c in _vazio.get_children():
		_vazio.remove_child(c)
		c.queue_free()
	_vazio.visible = carregando or _dados.is_empty()
	if not _vazio.visible:
		return
	var w := _vazio.size.x
	var cy := _vazio.size.y * 0.5 - 30.0
	var ic := DZUI.panel(_vazio, Vector2(w * 0.5 - 44.0, cy - 104.0), Vector2(88, 88), Color(1, 1, 1, 0.04), 44,
		Color(1, 0.79, 0.2, 0.35))
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if carregando:
		var r: Control = SL.Roda.new()
		r.position = Vector2(4, 4)
		r.size = Vector2(80, 80)
		ic.add_child(r)
	else:
		DZUI.icon(ic, "trophy", Vector2(20, 20), 48, Color(1, 0.79, 0.2, 0.85))
	# lista vazia porque a leitura não veio da nuvem (sem internet)
	var falhou: bool = not carregando and bool(C.get("ranking_falhou"))
	var titulo := "Carregando ranking…"
	var texto := ""
	if falhou:
		titulo = "Não deu para carregar o ranking"
		texto = "Confira a internet e tente de novo."
	elif not carregando:
		titulo = "Nenhum clã pontuou nesta semana" if _semanal else "Nenhum clã no ranking ainda"
		texto = "Jogue partidas para somar pontos para o seu clã."
	var tl := DZUI.label(_vazio, titulo, Vector2(20, cy), 30, Color.WHITE, true)
	tl.size = Vector2(w - 40.0, 44)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(tl, w - 40.0)
	if texto != "":
		var dl := DZUI.label(_vazio, texto, Vector2(40, cy + 52.0), 18, GREY, false, true)
		dl.size = Vector2(w - 80.0, 26)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(dl, w - 80.0, 0.75)
	if falhou:
		_vazio.mouse_filter = Control.MOUSE_FILTER_PASS
		SC.botao(_vazio, Vector2(roundf(w * 0.5 - 160.0), cy + 100.0), Vector2(320, 60), "TENTAR DE NOVO", "gold", func():
			_cache.erase(_semanal)
			_carregar(), "confirmar", "replay")
	else:
		_vazio.mouse_filter = Control.MOUSE_FILTER_IGNORE


## pontos do meu clã no modo escolhido (semana ou total)
func _meus_pontos() -> int:
	return int(C.pontos_semana()) if _semanal else int(C.cla.get("xp", 0))


## o meu clã no pé: a posição da lista, a de C.posicao (fora da lista) ou "—"
func _desenhar_rodape() -> void:
	if not is_instance_valid(_rodape):
		return
	for c in _rodape.get_children():
		_rodape.remove_child(c)
		c.queue_free()
	if not C.tem_cla():
		return
	var i := _indice_meu(_dados)
	var pos := i + 1 if i >= 0 else int(_pos.get(_semanal, 0))
	var d := {"cid": C.cid, "nome": String(C.cla.get("nome", "")), "tag": String(C.cla.get("tag", "")),
		"emb": int(C.cla.get("emb", 0)), "cor": int(C.cla.get("cor", 0)),
		"n": maxi(int(C.cla.get("n", 0)), (C.cla.get("m", {}) as Dictionary).size()), "xp": int(C.cla.get("xp", 0)),
		"sem": int(C.pontos_semana())}
	if i >= 0:
		d = _dados[i]
	_linha(_rodape, d, pos, true, true)


## uma linha: posição, emblema, nome e [TAG], nível, membros e pontos (rodape: o meu clã fixo no pé)
func _linha(pai: Control, d: Dictionary, pos: int, meu: bool, rodape: bool) -> void:
	var r := Panel.new()
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2 if rodape else 1)
	if meu:
		sb.bg_color = Color(0.15, 0.12, 0.04, 0.96)
		sb.border_color = Color(1, 0.79, 0.2, 0.75 if rodape else 0.6)
		sb.border_width_left = 4
	else:
		sb.bg_color = FUNDO_LINHA
		sb.border_color = Color(1, 1, 1, 0.1)
	r.add_theme_stylebox_override("panel", sb)
	if rodape:
		r.position = Vector2.ZERO
		r.size = Vector2(_lw, ROW_H)
	else:
		r.custom_minimum_size = Vector2(_lw, ROW_H)
	pai.add_child(r)
	# posição (1º a 3º com a medalha)
	var pc: Array = _col.pos
	if pos >= 1 and pos <= 3:
		var mc: Color = MEDALHAS[pos - 1]
		var md := DZUI.panel(r, Vector2(float(pc[0]) + (float(pc[1]) - 42.0) * 0.5, (ROW_H - 42.0) * 0.5), Vector2(42, 42), mc, 21,
			mc.lightened(0.45))
		(md.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
		(md.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(mc.r, mc.g, mc.b, 0.35)
		(md.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 8
		md.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ml := DZUI.label(md, str(pos), Vector2.ZERO, 24, INK, true)
		ml.size = Vector2(42, 42)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		var pl := DZUI.label(r, str(pos) if pos > 0 else "—", Vector2(pc[0], 0), 24 if pos < 1000 else 19,
			GOLD if meu else Color(1, 1, 1, 0.6), true)
		pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		pl.size = Vector2(pc[1], ROW_H)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(pl, float(pc[1]) - 4.0, 0.6)   # posição grande de C.posicao (fora do top 50)
	# emblema
	var e := EMB.novo(int(d.get("emb", 0)), int(d.get("cor", 0)), 52.0)
	e.position = Vector2(_col.emb[0], (ROW_H - 52.0) * 0.5)
	r.add_child(e)
	# nome e [TAG]; no pé, embaixo: SEU CLÃ e a situação
	var nc: Array = _col.nome
	var tg := String(d.get("tag", ""))
	var tl: Label = null
	var tw := 0.0
	if tg != "":
		tl = DZUI.label(r, "[" + tg + "]", Vector2.ZERO, 18, GOLD, false, true)
		tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tw = ceilf(DZUI.largura(tl)) + 10.0
	var ny := 12.0 if rodape else (ROW_H - 28.0) * 0.5
	var nm := DZUI.label(r, String(d.get("nome", "")), Vector2(nc[0], ny), 22, GOLD if meu else Color.WHITE, false, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, float(nc[1]) - tw, 0.8)
	if tl:
		tl.position = Vector2(float(nc[0]) + minf(DZUI.largura(nm), float(nc[1]) - tw) + 10.0, ny + 3.0)
	if rodape:
		var st := DZUI.label(r, _txt_rodape(pos, d), Vector2(nc[0], 42), 14, Color(1, 0.85, 0.55), false, true)
		st.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(st, nc[1], 0.85)
	# nível do clã
	var xp := int(d.get("xp", 0))
	var vc: Array = _col.nv
	var nb := DZUI.panel(r, Vector2(float(vc[0]) + (float(vc[1]) - 48.0) * 0.5, (ROW_H - 32.0) * 0.5), Vector2(48, 32),
		Color(1, 0.79, 0.2, 0.1), 6, Color(1, 0.79, 0.2, 0.45))
	nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nl := DZUI.label(nb, str(C.nivel(xp)), Vector2.ZERO, 19, GOLD, false, true)
	nl.size = Vector2(48, 32)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# membros n/vagas
	var mc2: Array = _col.n
	var ml2 := DZUI.label(r, "%d/%d" % [int(d.get("n", 0)), C.vagas(xp)], Vector2.ZERO, 18, TXT, false, true)
	ml2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var mw := 22.0 + 8.0 + DZUI.largura(ml2)
	var mx := float(mc2[0]) + (float(mc2[1]) - mw) * 0.5
	DZUI.icon(r, "team", Vector2(mx, (ROW_H - 22.0) * 0.5), 22, GREY)
	ml2.position = Vector2(mx + 30.0, (ROW_H - 24.0) * 0.5)
	# pontos
	var pts := int(d.get("sem", 0)) if _semanal else xp
	var ptc: Array = _col.pts
	var pl2 := DZUI.label(r, _num(pts), Vector2(ptc[0], 0), 27, GOLD if (meu or (pos >= 1 and pos <= 3)) else Color.WHITE, true)
	pl2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pl2.size = Vector2(ptc[1], ROW_H)
	pl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(pl2, ptc[1], 0.7)


## a linha de baixo do meu clã no pé
func _txt_rodape(pos: int, d: Dictionary) -> String:
	var s := Game.t("SEU CLÃ")
	if _semanal and int(d.get("sem", 0)) <= 0:
		return s + "   ·   " + Game.t("Ainda sem pontos nesta semana")
	if pos <= 0:
		return s                 # posição ainda desconhecida (sem internet)
	if pos > 50:
		return s + "   ·   " + Game.t("%dº lugar (fora do top 50)") % pos
	return s + "   ·   " + Game.t("%dº lugar") % pos


## quanto falta para a semana do clã virar (segunda 00:00 de Brasília, igual a C.semana)
func _fim_semana() -> String:
	var w: int = C.semana()
	var fim := int((float(w + 1) * 604800000.0 + 356400000.0) / 1000.0)
	var falta := maxi(0, fim - int(C.agora()))
	return Game.t("Termina em %dd %dh") % [falta / 86400, (falta % 86400) / 3600]


static func _num(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out
