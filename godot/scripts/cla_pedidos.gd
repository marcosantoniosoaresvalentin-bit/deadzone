## PEDIDOS (aba da tela do clã, Oficial para cima): quem pediu para entrar no meu clã, os mais antigos primeiro.
##  - em cima: PEDIDOS com quantos são, "Membros: n/vagas" (cheio: CLÃ CHEIO antes) e RECUSAR TODOS (pede confirmação);
##    embaixo do título, como se entra no clã (tipo de entrada e nível mínimo);
##  - cada pedido: foto, nome, nível da conta, há quanto tempo pediu, RECUSAR e ACEITAR (com o clã cheio avisa
##    "Clã cheio" sem ir à nuvem);
##  - sem pedidos: "Nenhum pedido" no meio, com a explicação do tipo de entrada.
## As ações já releem o clã e avisam (C.mudou): a tela chama atualizar() e a lista é refeita.
extends Control

const SC := preload("res://scripts/sala_criar.gd")
const RANKS := preload("res://scripts/ranks.gd")
const GOLD := Color(1, 0.79, 0.2)
const GREY := Color(0.66, 0.69, 0.74)
const TXT := Color(0.88, 0.9, 0.93)
const VERDE := Color(0.35, 0.85, 0.5)
const ERRO := Color(1.0, 0.45, 0.4)
const FUNDO_LINHA := Color(0.06, 0.065, 0.075, 0.92)
const ROW_H := 88.0
const ICONE_TIPO := {"aberto": "globe", "pedido": "user_add", "fechado": "lock"}

var tela                          # a tela do clã (cla_tela.gd)
var C: Node                       # o nó Cla
var _soc: Node
var _raiz: Control
var _scroll: ScrollContainer
var _lista: VBoxContainer
var _lw := 0.0


func montar() -> void:
	C = tela.C
	_soc = tela.get_tree().root.get_node_or_null("Social")
	_vigiar()
	_montar()


func atualizar() -> void:
	if C == null or not C.tem_cla():
		return                    # saí do clã: a tela refaz as abas
	_vigiar()
	_montar()


func _s() -> Node:
	return _soc if is_instance_valid(_soc) else null


## a foto e a situação de quem pediu (o Social acompanha)
func _vigiar() -> void:
	var s := _s()
	if s == null or not s.has_method("_watch"):
		return
	for p in C.pedidos():
		var pid := String(p.get("pid", ""))
		if pid != "":
			s._watch(pid)
	if s.has_method("_flush_watch"):
		s._flush_watch()


func _cheio() -> bool:
	return C.membros().size() >= C.vagas(int(C.cla.get("xp", 0)))


func _montar() -> void:
	var rolagem := _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	if is_instance_valid(_raiz):
		remove_child(_raiz)
		_raiz.queue_free()
	_raiz = Control.new()
	_raiz.size = size
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	var W := size.x
	var H := size.y
	var box := SC.caixa(_raiz, Vector2.ZERO, size)
	var x0 := 22.0
	var w := W - x0 * 2.0
	var pedidos: Array = C.pedidos()
	var pode: bool = C.pode("aceitar")
	var dir := x0 + w
	if pode and not pedidos.is_empty():
		var bw := 270.0
		SC.botao(box, Vector2(dir - bw, 12), Vector2(bw, 54), "RECUSAR TODOS", "dark", _perguntar_todos, "abrir", "close")
		dir -= bw + 28.0
	# PEDIDOS 5 · Membros: 14/35
	var tl := SC.titulo_secao(box, "user_add", "PEDIDOS", Vector2(x0, 22), minf(300.0, dir - x0))
	var x := x0 + 34.0 + DZUI.largura(tl) + 14.0
	var nl := DZUI.label(box, str(pedidos.size()), Vector2(x, 26), 22, GOLD, false, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	x += DZUI.largura(nl) + 26.0
	var n: int = C.membros().size()
	var vagas: int = C.vagas(int(C.cla.get("xp", 0)))
	if _cheio():
		var cp := _pill(box, "CLÃ CHEIO", Vector2(x, 25), Color(0.9, 0.16, 0.16, 0.16), ERRO, 28.0, 14, Color(1.0, 0.45, 0.4, 0.6))
		x += cp.size.x + 12.0
	var vl := DZUI.label(box, Game.t("Membros: %d/%d") % [n, vagas], Vector2(x, 28), 17, ERRO if _cheio() else GREY, false, true)
	vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(vl, maxf(40.0, dir - x))
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
	ln.position = Vector2(x0, 78)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ln)
	# como se entra: tipo de entrada e nível mínimo
	var tipo := String(C.cla.get("tipo", "pedido"))
	DZUI.icon(box, String(ICONE_TIPO.get(tipo, "user_add")), Vector2(x0, 92), 20, GOLD)
	var il := DZUI.label(box, Game.t("Entrada: %s") % Game.t(String(C.NOME_TIPO.get(tipo, tipo))) + "   ·   " + \
		Game.t("Nível mínimo: %d") % maxi(1, int(C.cla.get("nmin", 1))), Vector2(x0 + 30.0, 91), 16, GREY, false, true)
	il.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(il, w - 30.0)
	# a lista
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 124)
	_scroll.size = Vector2(W - 24.0, H - 124.0 - 12.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	tela.esmaecer(_scroll)        # a linha que passa da borda some aos poucos (em cima só com a lista rolada)
	_lw = _scroll.size.x - 14.0
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(_lw, 0)
	_lista.add_theme_constant_override("separation", 8)
	_scroll.add_child(_lista)
	if pedidos.is_empty():
		_vazio(tipo)
		return
	for p in pedidos:
		_linha(p, pode)
	_folga(_lista)
	_scroll.set_deferred("scroll_vertical", rolagem)


## folga no fim da lista (8 + o espaço de 8 entre as linhas): rolada até o fim, a última linha não encosta na borda
static func _folga(lista: VBoxContainer) -> void:
	var f := Control.new()
	f.custom_minimum_size = Vector2(0, 8)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lista.add_child(f)


func _linha(p: Dictionary, pode: bool) -> void:
	var uid := String(p.get("uid", ""))
	var pid := String(p.get("pid", ""))
	var nome := String(p.get("nome", ""))
	var r := Panel.new()
	r.custom_minimum_size = Vector2(_lw, ROW_H)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = FUNDO_LINHA
	sb.border_color = Color(1, 1, 1, 0.1)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	r.add_theme_stylebox_override("panel", sb)
	_lista.add_child(r)
	_foto(r, Vector2(14, (ROW_H - 60.0) * 0.5), 60.0, pid)
	# botões (da direita para a esquerda), no desenho dos botões das outras abas (ACEITAR verde, como em CONVITES).
	# O botão inclinado passa ~6 px do retângulo (regra 10): a 22 px da borda, o canto dele fica a ~16 px dela,
	# a mesma folga de cima e de baixo
	var bw := 178.0
	var by := (ROW_H - 56.0) * 0.5
	var bx := _lw - 22.0
	if pode:
		bx -= bw
		tela.botao(r, Vector2(bx, by), Vector2(bw, 56), "ACEITAR", "verde", func(): _aceitar(uid, nome), "toque", "check")
		bx -= 12.0 + bw
		tela.botao(r, Vector2(bx, by), Vector2(bw, 56), "RECUSAR", "dark", func(): _recusar(uid), "toque", "close")
		bx -= 16.0
	var tx := 92.0
	var tw := bx - tx
	var nm := DZUI.label(r, nome, Vector2(tx, 14), 23, Color.WHITE, false, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, tw, 0.8)
	# nível da conta e há quanto tempo pediu
	var x := tx
	var nv := maxi(1, int(p.get("nv", 1)))
	var ti := TextureRect.new()
	ti.texture = _patente(nv)      # todos os níveis com o escudo, no mesmo tamanho
	ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ti.position = Vector2(x - 2.0, 47)
	ti.size = Vector2(28, 28)
	r.add_child(ti)
	x += 30.0
	var ll := DZUI.label(r, Game.t("Nível %d") % nv, Vector2(x, 51), 16, TXT, false, true)
	ll.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	x += DZUI.largura(ll) + 22.0
	var t := int(p.get("t", 0))
	if t > 0 and x + 60.0 < bx:
		DZUI.icon(r, "clock", Vector2(x, 53), 17, GREY)
		var al := DZUI.label(r, Game.t("Pediu %s") % _ago(t), Vector2(x + 23.0, 51), 16, GREY, false, false)
		al.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(al, bx - x - 23.0, 0.8)


## escudo da patente do nível (1 até RANKS.MAX). Nível que ainda não tem desenho (hoje: 21 a 25, Especialista) usa o
## do nível mais perto que tem (empate: o de baixo), nunca um ícone genérico; o desenho que chegar entra sozinho
static func _patente(nv: int) -> Texture2D:
	var lv: int = RANKS.clamp_lv(nv)
	for d in RANKS.MAX:
		for n: int in [lv - d, lv + d]:
			if n >= 1 and n <= RANKS.MAX:
				var tex: Texture2D = RANKS.icon(n)
				if tex:
					return tex
	return null


## foto do jogador (a do cartão dele, quando o Social já tem) com a borda da situação
func _foto(pai: Control, pos: Vector2, tam: float, pid: String) -> void:
	var s := _s()
	var st := int(s.status(pid)) if (s and pid != "") else 0
	var cor := VERDE if st == 1 else (GOLD if st == 2 else Color(1, 1, 1, 0.22))
	var av := DZUI.panel(pai, pos, Vector2(tam, tam), Color(0.1, 0.12, 0.15), 6, cor)
	(av.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c: Dictionary = s.card(pid) if (s and pid != "") else {}
	if c.has("pic"):
		var pic := TextureRect.new()
		pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(3, 3)
		pic.size = Vector2(tam - 6.0, tam - 6.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.add_child(pic)
	else:
		DZUI.icon(av, "user", Vector2(tam * 0.2, tam * 0.2), tam * 0.6, Color(1, 1, 1, 0.32))
	if st >= 1:
		var d := DZUI.panel(av, Vector2(tam - 13.0, tam - 13.0), Vector2(16, 16), cor, 8, Color(0.03, 0.035, 0.045))
		(d.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE


## sem pedidos: no meio da lista, com o que o tipo de entrada quer dizer
func _vazio(tipo: String) -> void:
	var c := Control.new()
	c.position = _scroll.position
	c.size = _scroll.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.get_parent().add_child(c)
	var cy := c.size.y * 0.5 - 40.0
	var ic := DZUI.panel(c, Vector2(c.size.x * 0.5 - 46.0, cy - 118.0), Vector2(92, 92), Color(1, 1, 1, 0.04), 46,
		Color(1, 0.79, 0.2, 0.35))
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(ic, "user_add", Vector2(22, 22), 48, Color(1, 0.79, 0.2, 0.85))
	var tl := DZUI.label(c, "Nenhum pedido", Vector2(20, cy - 6.0), 32, Color.WHITE, true)
	tl.size = Vector2(c.size.x - 40.0, 46)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var txt := "Quando alguém pedir para entrar no clã, o pedido aparece aqui."
	if tipo == "aberto":
		txt = "Com a entrada livre, os jogadores entram direto, sem pedido."
	elif tipo == "fechado":
		txt = "Com a entrada só por convite, ninguém consegue pedir para entrar."
	var dl := DZUI.label(c, "", Vector2(60, cy + 50.0), 18, GREY, false, true)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.size = Vector2(c.size.x - 120.0, 56)
	dl.text = txt


## etiqueta arredondada, larga como o texto
func _pill(pai: Control, txt: String, pos: Vector2, fundo: Color, cor: Color, h := 26.0, fs := 14,
		borda := Color(0, 0, 0, 0)) -> Panel:
	var p := DZUI.panel(pai, pos, Vector2(10, h), fundo, int(h * 0.5), borda)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := DZUI.label(p, txt, Vector2.ZERO, fs, cor, false, true)
	var w := ceilf(DZUI.largura(l)) + 20.0
	p.size = Vector2(w, h)
	l.size = Vector2(w, h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p


## "agora", "há 5 min", "há 3h", "há 2 dias" (os textos da tela AMIGOS)
func _ago(t: int) -> String:
	var d := maxi(0, int(C.agora()) - t)
	if d < 120:
		return Game.t("agora")
	if d < 3600:
		return Game.t("há %d min") % (d / 60)
	if d < 86400:
		return Game.t("há %dh") % (d / 3600)
	return (Game.t("há %d dia") if d / 86400 == 1 else Game.t("há %d dias")) % (d / 86400)


# ---------------------------------------------------------------- ações

func _aceitar(uid: String, nome: String) -> void:
	if _cheio():
		DZUI.som("negado")
		tela.aviso("Clã cheio")
		return
	tela.carregando(true)
	var r: Dictionary = await C.aceitar(uid)
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	DZUI.som("confirmar")
	tela.aviso(Game.t("%s entrou no clã.") % nome)


func _recusar(uid: String) -> void:
	tela.carregando(true)
	var r: Dictionary = await C.recusar(uid)
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	DZUI.som("confirmar")


func _perguntar_todos() -> void:
	var n: int = C.pedidos().size()
	if n <= 0:
		return
	var txt := Game.t("Recusar o pedido de %s?") % String(C.pedidos()[0].get("nome", "")) if n == 1 \
		else Game.t("Recusar os %d pedidos?") % n
	tela.pergunta("RECUSAR TODOS", txt, [["CANCELAR", "close", "dark", Callable()], ["RECUSAR", "close", "red", _recusar_todos]])


func _recusar_todos() -> void:
	tela.carregando(true)
	var r: Dictionary = await C.recusar_todos()
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	DZUI.som("confirmar")
	tela.aviso("Pedidos recusados")


func _falhou(r: Dictionary) -> void:
	DZUI.som("negado")
	var e := String(r.get("erro", ""))
	if e != "":
		tela.aviso(e)
