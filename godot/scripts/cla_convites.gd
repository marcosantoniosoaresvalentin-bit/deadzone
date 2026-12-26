## CONVITES (aba da tela CLÃ, para quem ainda não tem clã): os clãs que convidaram o jogador.
## Cada convite: emblema, nome e [TAG], nível, entrada, membros n/vagas (e os pontos da semana na tela larga), quem
## convidou e quando; ACEITAR (entra no clã; clã cheio: o botão apagado) e RECUSAR. Tocar no convite abre os detalhes
## do clã (o mesmo painel da aba PROCURAR). Sem convites: "Nenhum convite" e o PROCURAR CLÃS.
extends Control

const T := preload("res://scripts/cla_tela.gd")
const SC := preload("res://scripts/sala_criar.gd")
const EMB := preload("res://scripts/cla_emblema.gd")
const PR := preload("res://scripts/cla_procurar.gd")
const GOLD := Color(1.0, 0.79, 0.2)
const GREY := Color(0.66, 0.69, 0.74)
const ROW_H := 116.0

var tela                               # cla_tela.gd
var C: Node
var _painel: Panel
var _conta: Label
var _scroll: ScrollContainer
var _lista: VBoxContainer
var _rodape: Control                   # "um clã por vez", embaixo da lista
var _lw := 600.0
var _vazio: Control
var _sig := ""
var _det: Control                      # detalhes abertos


func montar() -> void:
	C = tela.C
	var W := size.x
	var H := size.y
	_painel = SC.caixa(self, Vector2.ZERO, size)
	var x0 := 22.0
	var w := W - x0 * 2.0
	SC.titulo_secao(_painel, "mail", "CONVITES RECEBIDOS", Vector2(x0, 18), w - 240.0)
	_conta = DZUI.label(_painel, "", Vector2(x0 + w - 220.0, 23), 17, GREY, false, true)
	_conta.size = Vector2(220, 24)
	_conta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_conta.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
	ln.position = Vector2(x0, 62)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(ln)
	# embaixo: só dá para estar em um clã
	_rodape = DZUI.panel(_painel, Vector2(x0, H - 18.0 - 44.0), Vector2(w, 44), Color(1, 1, 1, 0.045), 8, Color(1, 1, 1, 0.07))
	_rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(_rodape, "alert", Vector2(14, 10), 24, GOLD)
	var rl := DZUI.label(_rodape, "Você só pode estar em um clã. Ao entrar num clã, os outros convites somem.", Vector2(50, 11),
		16, GREY, false, true)
	DZUI.cabe(rl, w - 64.0)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 72)
	_scroll.size = Vector2(W - 24.0, H - 72.0 - 18.0 - 44.0 - 12.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_painel.add_child(_scroll)
	T.esmaecer(_scroll)
	_lw = _scroll.size.x - 16.0
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(_lw, 0)
	_lista.add_theme_constant_override("separation", 10)
	_scroll.add_child(_lista)
	_monta()


## a tela chama quando o clã ou os convites mudam
func atualizar() -> void:
	if _lista == null:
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


func _convites() -> Array:
	var out := []
	for cv in C.convites:
		if cv is Dictionary:
			out.append(cv)
	return out


func _assinatura() -> String:
	var a := []
	for cv in _convites():
		a.append([String(cv.get("cid", "")), int(cv.get("n", 0)), PR.Pecas.estado(C, cv)])
	return str(a)


func _monta() -> void:
	var rolagem := _scroll.scroll_vertical
	for c in _lista.get_children():
		_lista.remove_child(c)
		c.queue_free()
	if is_instance_valid(_vazio):
		_vazio.queue_free()
	_vazio = null
	var L := _convites()
	var n := L.size()
	_conta.text = "" if n == 0 else (Game.t("1 CONVITE") if n == 1 else Game.t("%d CONVITES") % n)
	_rodape.visible = n > 0
	for cv in L:
		_linha(cv)
	if n > 0:
		PR.Pecas.folga(_lista, 4.0)            # + a separação (10): o último convite não fica embaixo da sombra
	if n == 0:
		var r := Rect2(_scroll.position, Vector2(_scroll.size.x, _painel.size.y - _scroll.position.y - 12.0))
		_vazio = T.vazio(_painel, r, "mail", "Nenhum convite", "Quando um clã convidar você, o convite aparece aqui.", false, 62.0)
		var fy := float(_vazio.get_meta("fim", r.size.y - 80.0))
		T.botao(_vazio, Vector2(roundf(r.size.x * 0.5 - 160.0), minf(fy, r.size.y - 72.0)), Vector2(320, 62), "PROCURAR CLÃS",
			"gold", func(): tela.ir("procurar"), "aba", "search")
	_scroll.set_deferred("scroll_vertical", rolagem)
	_sig = _assinatura()
	if is_instance_valid(_det):
		_det.atualizar()


## um convite: emblema, nome e TAG, etiquetas, quem convidou, membros (e pontos), ACEITAR e RECUSAR
func _linha(cv: Dictionary) -> void:
	var w := _lw
	var r := PR.Pecas.linha(_lista, w, ROW_H, String(cv.get("tipo", "aberto")))
	var h := DZUI.hit(r, func(): _abrir(cv), "abrir")
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.button_down.connect(func():
		if is_instance_valid(r):
			r.self_modulate = Color(1.3, 1.25, 1.15))
	h.button_up.connect(func():
		if is_instance_valid(r):
			r.self_modulate = Color.WHITE)
	var e := EMB.novo(int(cv.get("emb", 0)), int(cv.get("cor", 0)), 80.0)
	e.position = Vector2(20, roundf((ROW_H - 80.0) * 0.5))
	r.add_child(e)
	var bh := 56.0
	var by := roundf((ROW_H - bh) * 0.5)
	var aw := 170.0
	var rw := 156.0
	var ax := w - 16.0 - aw
	var rx := ax - 12.0 - rw
	var mx := rx - 22.0 - 124.0
	var x0 := 118.0
	var nw := mx - 18.0 - x0
	# tela larga: os pontos da semana também, entre os membros e os botões
	if nw >= 480.0:
		var px := rx - 22.0 - 136.0
		PR.Pecas.col_pontos(r, cv, px)
		mx = px - 14.0 - 124.0
		nw = mx - 18.0 - x0
	PR.Pecas.titulo(r, cv, x0, 12.0, nw)
	PR.Pecas.etiquetas(r, cv, Vector2(x0, 58))
	# quem convidou e quando
	DZUI.icon(r, "user_add", Vector2(x0, 90), 18, GREY)
	var por := String(cv.get("por", "")).strip_edges()
	var t := Game.t("Convidado por %s") % por if por != "" else Game.t("Convite do clã")
	var quando := int(cv.get("t_conv", 0))
	if quando > 0:
		t += "  ·  " + T.ha(quando, C.agora())
	var pl := DZUI.label(r, t, Vector2(x0 + 26.0, 88), 15, Color(0.8, 0.82, 0.86), false, true)
	pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	T.corta(pl, nw - 26.0)
	PR.Pecas.col_membros(r, cv, mx)
	T.botao(r, Vector2(rx, by), Vector2(rw, bh), "RECUSAR", "dark", func(): _recusar(cv), "toque", "close")
	PR.Pecas.botao(r, Vector2(ax, by), Vector2(aw, bh), tela, cv, _monta)


func _recusar(cv: Dictionary) -> void:
	tela.carregando(true)
	var r: Dictionary = await C.recusar_convite(String(cv.get("cid", "")))
	if not is_instance_valid(tela):
		return
	tela.carregando(false)
	if bool(r.get("ok", false)):
		tela.aviso("Convite recusado")
		if is_inside_tree():
			_monta()
		return
	DZUI.som("negado")
	var e := String(r.get("erro", "")).strip_edges()
	tela.aviso(e if e != "" else "Não foi possível recusar o convite")


## abre os detalhes do clã por cima da lista
func _abrir(cv: Dictionary) -> void:
	if is_instance_valid(_det):
		remove_child(_det)
		_det.queue_free()
	var d: Control = PR.Detalhe.new()
	d.set("tela", tela)
	d.set("s", cv.duplicate(true))
	d.position = Vector2.ZERO
	d.size = size
	add_child(d)
	d.call("montar")
	_det = d
