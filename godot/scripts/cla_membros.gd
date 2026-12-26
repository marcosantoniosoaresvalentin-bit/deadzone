## MEMBROS (aba da tela do clã, cla_tela.gd): quem está no meu clã, na ordem do clã (cargo, pontos da semana, pontos).
##  - em cima: MEMBROS com n/vagas, quantos estão online agora e CONVIDAR (Oficial para cima): a lista dos amigos que
##    ainda não estão no clã, cada um com CONVIDAR (C.convidar);
##  - a lista: posição, foto com a situação (borda verde online, dourada em partida), nome (a minha linha fica dourada,
##    com VOCÊ), cargo na cor dele, nível da conta, pontos da semana e pontos totais;
##  - tocar num membro abre o cartão dele, só com as ações que o meu cargo permite (C.pode): ADICIONAR AMIGO, PROMOVER
##    e REBAIXAR (respeitando C.MAX_VICE e C.MAX_OFICIAL), PASSAR LIDERANÇA e EXPULSAR (essas duas pedem confirmação).
## A situação vem do nó Social (online, em partida, visto por último): ao abrir, a aba pede para acompanhar os membros
## (_watch) e se redesenha quando alguém muda. As ações já releem o clã e avisam (C.mudou): a tela chama atualizar().
extends Control

const SC := preload("res://scripts/sala_criar.gd")
const SL := preload("res://scripts/salas_lista.gd")
const RANKS := preload("res://scripts/ranks.gd")
const GOLD := Color(1, 0.79, 0.2)
const GREY := Color(0.66, 0.69, 0.74)
const TXT := Color(0.88, 0.9, 0.93)
const VERDE := Color(0.35, 0.85, 0.5)
const VERMELHO := Color(0.9, 0.16, 0.16)
const INK := Color("1a1405")
const FUNDO_LINHA := Color(0.06, 0.065, 0.075, 0.92)
const CORES_CARGO := [Color(0.66, 0.69, 0.74), Color(0.18, 0.9, 0.9), Color(1, 0.55, 0.2), Color(1, 0.79, 0.2)]
const ROW_H := 78.0
const AMIGO_H := 78.0

var tela                          # a tela do clã (cla_tela.gd)
var C: Node                       # o nó Cla
var _soc: Node                    # o nó Social (pode não existir)
var _raiz: Control                # tudo da aba (refeito em _montar; as janelas ficam fora)
var _scroll: ScrollContainer
var _lista: VBoxContainer
var _lw := 0.0                    # largura das linhas
var _col := {}                    # coluna -> [x, largura]
var _jan: CanvasLayer             # janela por cima: cartão do membro ou CONVIDAR AMIGOS
var _jan_uid := ""                # o membro do cartão aberto
var _amigos: VBoxContainer        # a lista da janela CONVIDAR AMIGOS
var _amigos_w := 0.0
var _convidados := {}             # pid -> true: convidado agora (o botão vira CONVIDADO)
var _enviando := ""               # pid do convite que está indo (o botão vira a rodinha)
var _assin := ""                  # situação de todos quando a lista foi desenhada
var _t := 0.0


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
	if is_instance_valid(_jan):
		if _jan_uid != "":
			if _membro(_jan_uid).is_empty():
				_fechar_jan()     # saiu do clã (ou foi expulso) com o cartão aberto
			else:
				_cartao(_jan_uid)
		elif is_instance_valid(_amigos):
			_encher_amigos()


## voltar / ESC da tela: fecha primeiro a janela aberta (cartão do membro ou convidar amigos)
func voltar() -> bool:
	if is_instance_valid(_jan):
		DZUI.som("fechar")
		_fechar_jan()
		return true
	return false


func sair() -> void:
	_fechar_jan()


func _s() -> Node:
	return _soc if is_instance_valid(_soc) else null


## pede ao Social a situação de cada membro (uma assinatura só para todos)
func _vigiar() -> void:
	var s := _s()
	if s == null or not s.has_method("_watch"):
		return
	for m in C.membros():
		var pid := String(m.get("pid", ""))
		if pid != "":
			s._watch(pid)
	if s.has_method("_flush_watch"):
		s._flush_watch()


func _membro(uid: String) -> Dictionary:
	for m in C.membros():
		if String(m.get("uid", "")) == uid:
			return m
	return {}


# ---------------------------------------------------------------- lista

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
	var membros: Array = C.membros()
	var vagas: int = C.vagas(int(C.cla.get("xp", 0)))
	# CONVIDAR (Oficial para cima) na direita do título
	var dir := x0 + w
	if C.pode("convidar"):
		var bw := 236.0
		SC.botao(box, Vector2(dir - bw, 12), Vector2(bw, 54), "CONVIDAR", "gold", _abrir_convidar, "abrir", "user_add")
		dir -= bw + 28.0
	# MEMBROS 28/35 · ● 5 online
	var tl := SC.titulo_secao(box, "team", "MEMBROS", Vector2(x0, 22), minf(300.0, dir - x0))
	var x := x0 + 34.0 + DZUI.largura(tl) + 14.0
	var nl := DZUI.label(box, "%d/%d" % [membros.size(), vagas], Vector2(x, 26), 22, GOLD, false, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	x += DZUI.largura(nl) + 26.0
	if _s() and x + 80.0 < dir:
		var on := 0
		for m in membros:
			if _situacao(String(m.get("pid", ""))) >= 1:
				on += 1
		var dot := DZUI.panel(box, Vector2(x, 35), Vector2(11, 11), VERDE, 6, Color(0, 0, 0, 0))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ol := DZUI.label(box, Game.t("%d online") % on, Vector2(x + 19, 27), 18, VERDE, false, true)
		ol.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DZUI.cabe(ol, dir - x - 19.0)
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
	ln.position = Vector2(x0, 78)
	ln.size = Vector2(w, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ln)
	# títulos das colunas e a lista
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 114)
	_scroll.size = Vector2(W - 24.0, H - 114.0 - 12.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	tela.esmaecer(_scroll)        # a linha que passa da borda some aos poucos (em cima só com a lista rolada)
	_lw = _scroll.size.x - 14.0
	_colunas(_lw)
	for c in [["#", "pos"], ["JOGADOR", "foto"], ["CARGO", "cargo"], ["NÍVEL", "nv"], ["SEMANA", "sem"], ["TOTAL", "total"]]:
		var cl: Array = _col[c[1]]
		var hw: float = cl[1] if c[1] != "foto" else float(_col.nome[0]) + float(_col.nome[1]) - float(cl[0])
		var hl := DZUI.label(box, String(c[0]), Vector2(12.0 + float(cl[0]), 88), 14, GREY, false, true)
		hl.size = Vector2(hw, 20)
		if c[1] != "foto":
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(hl, hw)
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(_lw, 0)
	_lista.add_theme_constant_override("separation", 8)
	_scroll.add_child(_lista)
	for i in membros.size():
		_linha(membros[i], i)
	_folga(_lista)
	_scroll.set_deferred("scroll_vertical", rolagem)
	_assin = _assinatura()


## folga no fim da lista (8 + o espaço de 8 entre as linhas): rolada até o fim, a última linha não encosta na borda
static func _folga(lista: VBoxContainer) -> void:
	var f := Control.new()
	f.custom_minimum_size = Vector2(0, 8)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lista.add_child(f)


## colunas da linha (da direita para a esquerda); o nome fica com o que sobra
func _colunas(lw: float) -> void:
	var k := clampf(lw / 960.0, 1.0, 1.3)
	var x := lw - 12.0
	_col["seta"] = [x - 26.0, 26.0]
	x -= 26.0 + 8.0
	for c in [["total", 116.0], ["sem", 116.0], ["nv", 100.0], ["cargo", 160.0]]:
		var cw: float = float(c[1]) * k
		x -= cw
		_col[c[0]] = [x, cw]
	_col["pos"] = [0.0, 50.0]
	_col["foto"] = [54.0, 56.0]
	_col["nome"] = [124.0, x - 124.0 - 12.0]


func _linha(m: Dictionary, i: int) -> void:
	var uid := String(m.get("uid", ""))
	var pid := String(m.get("pid", ""))
	var cg := clampi(int(m.get("cg", 0)), 0, 3)
	var meu: bool = uid == C.eu()
	var r := Panel.new()
	r.custom_minimum_size = Vector2(_lw, ROW_H)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_theme_stylebox_override("panel", _estilo_linha(meu))
	_lista.add_child(r)
	# posição
	var pc: Array = _col.pos
	var pl := DZUI.label(r, str(i + 1), Vector2(pc[0], 0), 24, GOLD if meu else Color(1, 1, 1, 0.55), true)
	pl.size = Vector2(pc[1], ROW_H)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# foto com a situação
	var st := _situacao(pid)
	_foto(r, Vector2(_col.foto[0], (ROW_H - 56.0) * 0.5), 56.0, pid, st)
	# nome (+ VOCÊ) e, embaixo, a situação
	var nc: Array = _col.nome
	var ny := 12.0 if st >= 0 else (ROW_H - 30.0) * 0.5
	var maxw: float = nc[1]
	var voce: Panel = null
	if meu:
		voce = _pill(r, "VOCÊ", Vector2.ZERO, GOLD, INK, 22.0, 13)
		maxw -= voce.size.x + 10.0
	var nm := DZUI.label(r, String(m.get("nome", "")), Vector2(nc[0], ny), 22, GOLD if meu else Color.WHITE, false, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, maxw, 0.82)
	if voce:
		voce.position = Vector2(float(nc[0]) + minf(DZUI.largura(nm), maxw) + 10.0, ny + 3.0)
	if st >= 0:
		_linha_situacao(r, Vector2(nc[0], 44), nc[1], pid, m, st, 15)
	# cargo na cor dele
	var cc: Array = _col.cargo
	var cp := _pill_cargo(r, cg)
	cp.position = Vector2(float(cc[0]) + (float(cc[1]) - cp.size.x) * 0.5, (ROW_H - cp.size.y) * 0.5)
	# nível da conta: a patente e o número
	_nivel(r, _col.nv, int(m.get("nv", 0)), ROW_H)
	# pontos da semana e totais
	var sem := int(m.get("sem", 0))
	_valor(r, _col.sem, _num(sem), GOLD if sem > 0 else Color(1, 1, 1, 0.35), ROW_H)
	_valor(r, _col.total, _num(int(m.get("xp", 0))), TXT, ROW_H)
	DZUI.icon(r, "next", Vector2(_col.seta[0], (ROW_H - 22.0) * 0.5), 22, Color(1, 1, 1, 0.3))
	DZUI.hit(r, func(): _cartao(uid), "abrir")


static func _estilo_linha(meu: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.15, 0.12, 0.04, 0.94) if meu else FUNDO_LINHA
	sb.border_color = Color(1, 0.79, 0.2, 0.6) if meu else Color(1, 1, 1, 0.1)
	sb.set_border_width_all(1)
	if meu:
		sb.border_width_left = 4
	sb.set_corner_radius_all(8)
	return sb


## número no meio da coluna (letra forte)
func _valor(pai: Control, col: Array, txt: String, cor: Color, h: float) -> Label:
	var l := DZUI.label(pai, txt, Vector2(col[0], 0), 21, cor, false, true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.size = Vector2(col[1], h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, col[1], 0.75)
	return l


## patente da conta e o nível, juntos no meio da coluna (o escudo sempre no mesmo tamanho, em todos os níveis)
func _nivel(pai: Control, col: Array, nv: int, h: float) -> void:
	if nv <= 0:
		_valor(pai, col, "—", Color(1, 1, 1, 0.35), h)
		return
	var l := DZUI.label(pai, str(nv), Vector2.ZERO, 20, Color.WHITE, false, true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var iw := 34.0
	var gap := 6.0
	var tot := iw + gap + DZUI.largura(l)
	var gx := float(col[0]) + (float(col[1]) - tot) * 0.5
	var tr := TextureRect.new()
	tr.texture = _patente(nv)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = Vector2(gx, (h - iw) * 0.5)
	tr.size = Vector2(iw, iw)
	pai.add_child(tr)
	l.position = Vector2(gx + iw + gap, (h - 26.0) * 0.5)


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


## bolinha + "Online" / "Em partida" / "Último online: …" (a bolinha cinza já diz offline; sem a hora: "Offline")
func _linha_situacao(pai: Control, pos: Vector2, w: float, pid: String, m: Dictionary, st: int, fs: int) -> void:
	var cor := VERDE if st == 1 else (GOLD if st == 2 else Color(0.55, 0.58, 0.63))
	var dot := DZUI.panel(pai, pos + Vector2(1, roundf(fs * 0.575 - 7.0)), Vector2(10, 10), cor, 5, Color(0, 0, 0, 0))   # no meio das letras
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sl := DZUI.label(pai, _txt_situacao(pid, m, st), pos + Vector2(18, -2), fs, cor if st > 0 else Color(0.62, 0.65, 0.7),
		false, st > 0)
	sl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(sl, w - 18.0, 0.86)


## 0 offline · 1 online · 2 em partida · -1 sem o nó Social
func _situacao(pid: String) -> int:
	var s := _s()
	if s == null or pid == "":
		return -1
	return int(s.status(pid))


func _txt_situacao(pid: String, m: Dictionary, st: int) -> String:
	if st == 1:
		return Game.t("Online")
	if st == 2:
		return Game.t("Em partida")
	var s := _s()
	var visto := String(s.seen_text(pid)) if s else "Offline"
	if visto == "Offline" or visto == "Online agora" or visto == "Em jogo":
		var vis := int(m.get("vis", 0))
		visto = _visto(vis) if vis > 1000000000 else ""
	else:
		visto = Game.t(visto)
	return visto if visto != "" else Game.t("Offline")


## "visto por último" pela hora guardada no clã (o Social ainda não sabe desse jogador); os textos do Social
func _visto(t: int) -> String:
	var d := maxi(0, int(C.agora()) - t)
	if d < 120:
		return Game.t("Último online: agora há pouco")
	if d < 3600:
		return Game.t("Último online: %d min atrás") % (d / 60)
	if d < 86400:
		return Game.t("Último online: %dh atrás") % (d / 3600)
	if d < 30 * 86400:
		var n := d / 86400
		return (Game.t("Último online: %d dia atrás") if n == 1 else Game.t("Último online: %d dias atrás")) % n
	if d < 365 * 86400:
		var mm := d / (30 * 86400)
		return (Game.t("Último online: %d mês atrás") if mm == 1 else Game.t("Último online: %d meses atrás")) % mm
	return Game.t("Último online: mais de um ano atrás")


## foto do jogador (a do cartão dele, quando o Social já tem) com a borda da situação e a bolinha
func _foto(pai: Control, pos: Vector2, tam: float, pid: String, st: int) -> Panel:
	var cor := VERDE if st == 1 else (GOLD if st == 2 else Color(1, 1, 1, 0.22))
	var av := DZUI.panel(pai, pos, Vector2(tam, tam), Color(0.1, 0.12, 0.15), 6, cor)
	(av.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := _s()
	var c: Dictionary = s.card(pid) if (s and pid != "") else {}
	if c.has("pic"):
		var pic := TextureRect.new()
		pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(3, 3)
		pic.size = Vector2(tam - 6.0, tam - 6.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if st == 0:
			pic.modulate = Color(0.62, 0.62, 0.65)
		av.add_child(pic)
	else:
		DZUI.icon(av, "user", Vector2(tam * 0.2, tam * 0.2), tam * 0.6, Color(1, 1, 1, 0.32))
	if st >= 1:
		var d := DZUI.panel(av, Vector2(tam - 13.0, tam - 13.0), Vector2(16, 16), cor, 8, Color(0.03, 0.035, 0.045))
		(d.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return av


## etiqueta arredondada, larga como o texto (texto fixo: traduz)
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


## cargo na cor dele (o Líder com a estrela)
func _pill_cargo(pai: Control, cg: int) -> Panel:
	var cor: Color = CORES_CARGO[clampi(cg, 0, 3)]
	var h := 30.0
	var p := DZUI.panel(pai, Vector2.ZERO, Vector2(10, h), Color(cor.r, cor.g, cor.b, 0.13), 15, Color(cor.r, cor.g, cor.b, 0.55))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x := 13.0
	if cg == 3:
		DZUI.icon(p, "star", Vector2(11, 7), 16, cor)
		x = 32.0
	var l := DZUI.label(p, C.nome_cargo(cg), Vector2(x, 0), 15, cor, false, true)
	l.uppercase = true
	var lw := ceilf(DZUI.largura(l))
	l.size = Vector2(lw + 2.0, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size = Vector2(x + lw + 13.0, h)
	return p


static func _num(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


static func _data(t: int) -> String:
	if t <= 0:
		return "—"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(t + bias)
	return "%02d/%02d/%d" % [int(d.day), int(d.month), int(d.year)]


## a situação de todos (redesenha quando alguém entra, sai ou muda)
func _assinatura() -> String:
	var a := str(C.meu_cargo())
	var s := _s()
	if s == null:
		return a
	for m in C.membros():
		var pid := String(m.get("pid", ""))
		if pid == "":
			continue
		var st := int(s.status(pid))
		a += "|" + pid + str(st)
		if st == 0:
			a += ":" + str(int(s.last_seen(pid)) / 60) + ("p" if s.card(pid).has("pic") else "")
	return a


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or C == null:
		return
	_t = 1.0
	if C.tem_cla() and _assinatura() != _assin:
		_montar()


# ---------------------------------------------------------------- janelas

## janela por cima da tela (fundo escurecido; tocar fora fecha); devolve a caixa (centralizar depois de montar)
func _janela(sz: Vector2) -> Panel:
	_fechar_jan()
	_jan = CanvasLayer.new()
	var ly = tela.get("layer")
	_jan.layer = (int(ly) + 1) if ly != null else 20
	add_child(_jan)
	var dim := ColorRect.new()
	dim.theme = tela.tema()       # a janela é outro CanvasLayer: sem o tema, os textos simples caem na letra padrão
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_fechar_jan())
	_jan.add_child(dim)
	var box := DZUI.panel(dim, Vector2.ZERO, sz, Color(0.04, 0.05, 0.065, 0.98), 10, Color(1, 0.79, 0.2, 0.7))
	var sb := box.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_width_top = 4
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	return box


func _centrar(box: Panel, pop := true) -> void:
	var vs: Vector2 = tela.vs
	box.position = ((vs - box.size) * 0.5).round()
	box.pivot_offset = box.size * 0.5
	if pop:
		box.scale = Vector2.ONE * 0.92
		box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fechar_jan() -> void:
	if is_instance_valid(_jan):
		_jan.queue_free()
	_jan = null
	_jan_uid = ""
	_amigos = null


func _bt_fechar(pai: Control, pos: Vector2) -> void:
	var x := DZUI.panel(pai, pos, Vector2(54, 54), Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.18))
	DZUI.icon(x, "close", Vector2(15, 15), 24)
	DZUI.hit(x, _fechar_jan, "fechar")


# ---------------------------------------------------------------- cartão do membro

func _cartao(uid: String) -> void:
	var m := _membro(uid)
	if m.is_empty():
		return
	var vs: Vector2 = tela.vs
	var w := minf(640.0, vs.x - 80.0)
	var reabrir := is_instance_valid(_jan) and _jan_uid == uid
	var box := _janela(Vector2(w, 400))
	_jan_uid = uid
	var pid := String(m.get("pid", ""))
	var cg := clampi(int(m.get("cg", 0)), 0, 3)
	var meu: bool = uid == C.eu()
	var st := _situacao(pid)
	# foto, nome, cargo e situação
	_foto(box, Vector2(26, 26), 96.0, pid, st)
	var tx := 142.0
	var nm := DZUI.label(box, String(m.get("nome", "")), Vector2(tx, 20), 36, Color.WHITE, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, w - tx - 90.0, 0.7)
	var cp := _pill_cargo(box, cg)
	cp.position = Vector2(tx, 72)
	if meu:
		_pill(box, "VOCÊ", Vector2(tx + cp.size.x + 10.0, 76), GOLD, INK, 22.0, 13)
	if st >= 0:
		_linha_situacao(box, Vector2(tx, 112), w - tx - 26.0, pid, m, st, 16)
	_bt_fechar(box, Vector2(w - 72, 18))
	# números: nível, pontos da semana, pontos totais, no clã desde
	var y := 146.0
	var fx := DZUI.panel(box, Vector2(26, y), Vector2(w - 52.0, 88), Color(1, 1, 1, 0.04), 8, Color(1, 1, 1, 0.08))
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cw := (w - 52.0) / 4.0
	var nums := [["NÍVEL", ""], ["SEMANA", _num(int(m.get("sem", 0)))], ["TOTAL", _num(int(m.get("xp", 0)))],
		["NO CLÃ DESDE", _data(int(m.get("t", 0)))]]
	for k in nums.size():
		var cx := k * cw
		var tl := DZUI.label(fx, String(nums[k][0]), Vector2(cx + 6.0, 14), 13, GREY, false, true)
		tl.size = Vector2(cw - 12.0, 18)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(tl, cw - 12.0)
		if k == 0:
			_nivel(fx, [cx, cw], int(m.get("nv", 0)), 108.0)      # no meio da linha dos números (y 54)
		else:
			var vl := DZUI.label(fx, String(nums[k][1]), Vector2(cx + 6.0, 38), 24, GOLD if k == 1 else Color.WHITE, false, true)
			vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			vl.size = Vector2(cw - 12.0, 32)
			vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			DZUI.cabe(vl, cw - 12.0, 0.7)
		if k > 0:
			var sep := ColorRect.new()
			sep.color = Color(1, 1, 1, 0.08)
			sep.position = Vector2(cx, 16)
			sep.size = Vector2(1, 56)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fx.add_child(sep)
	y += 88.0 + 22.0
	# ações permitidas
	var acoes := _acoes(m)
	var bw := w - 52.0
	for a in acoes:
		var cb: Callable = a.get("cb", Callable())
		var motivo := String(a.get("motivo", ""))
		var off := bool(a.get("off", false))
		var acao := cb
		if off:
			acao = func():
				DZUI.som("negado")
				if motivo != "":
					tela.aviso(motivo)
		var b := SC.botao(box, Vector2(26, y), Vector2(bw, 56), String(a.t), String(a.e), acao, "toque" if not off else "",
			String(a.i))
		var ic := b.get_node_or_null("I") as Control
		if ic and a.has("rot"):
			ic.pivot_offset = ic.size * 0.5
			ic.rotation = float(a.rot)
		if off:
			b.modulate = Color(1, 1, 1, 0.42)
		y += 56.0
		if motivo != "":
			var ml := DZUI.label(box, motivo, Vector2(30, y + 5.0), 15, Color(1.0, 0.62, 0.45), false, true)
			ml.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			DZUI.cabe(ml, bw - 8.0, 0.8)
			y += 26.0
		y += 12.0
	if acoes.is_empty():
		SC.botao(box, Vector2(26, y), Vector2(bw, 56), "FECHAR", "dark", _fechar_jan, "fechar", "close")
		y += 56.0 + 12.0
	box.size.y = y + 14.0
	_centrar(box, not reabrir)


## o que eu posso fazer com esse membro: [{t, i, e, cb, off, motivo, rot}]
func _acoes(m: Dictionary) -> Array:
	var uid := String(m.get("uid", ""))
	var pid := String(m.get("pid", ""))
	var nome := String(m.get("nome", ""))
	var cg := clampi(int(m.get("cg", 0)), 0, 3)
	var out := []
	var s := _s()
	if s and pid != "" and uid != C.eu() and pid != String(s.me) and not s.is_friend(pid):
		if s.sent().has(pid):
			out.append({"t": "PEDIDO DE AMIZADE ENVIADO", "i": "check", "e": "dark", "off": true})
		else:
			out.append({"t": "ADICIONAR AMIGO", "i": "user_add", "e": "dark", "cb": func(): _amizade(uid, pid, nome)})
	if C.pode("promover", uid):
		var novo := cg + 1
		var mot := _limite(novo)
		out.append({"t": Game.t("PROMOVER A %s") % Game.tu(C.nome_cargo(novo)), "i": "next", "rot": -PI * 0.5, "e": "gold",
			"cb": func(): _mudar(uid, nome, novo), "off": mot != "", "motivo": mot})
	if C.pode("rebaixar", uid):
		var novo2 := cg - 1
		var mot2 := _limite(novo2)
		out.append({"t": Game.t("REBAIXAR A %s") % Game.tu(C.nome_cargo(novo2)), "i": "next", "rot": PI * 0.5, "e": "dark",
			"cb": func(): _mudar(uid, nome, novo2), "off": mot2 != "", "motivo": mot2})
	if C.pode("lider", uid):
		out.append({"t": "PASSAR LIDERANÇA", "i": "star", "e": "dark", "cb": func(): _perguntar_lider(uid, nome)})
	if C.pode("expulsar", uid):
		out.append({"t": "EXPULSAR DO CLÃ", "i": "kick", "e": "red", "cb": func(): _perguntar_expulsar(uid, nome)})
	return out


## "" se cabe mais um nesse cargo; senão o motivo (C.MAX_VICE vice-líderes, C.MAX_OFICIAL oficiais)
func _limite(cg_novo: int) -> String:
	var n := 0
	for x in C.membros():
		if int(x.get("cg", 0)) == cg_novo:
			n += 1
	if cg_novo == 2 and n >= C.MAX_VICE:
		return Game.t("O clã já tem %d vice-líderes, o máximo.") % C.MAX_VICE
	if cg_novo == 1 and n >= C.MAX_OFICIAL:
		return Game.t("O clã já tem %d oficiais, o máximo.") % C.MAX_OFICIAL
	return ""


func _amizade(uid: String, pid: String, nome: String) -> void:
	var s := _s()
	if s == null:
		return
	s.add_friend(pid, nome)
	DZUI.som("confirmar")
	tela.aviso("Pedido de amizade enviado")
	if is_instance_valid(_jan) and _jan_uid == uid:
		_cartao(uid)


func _mudar(uid: String, nome: String, cg_novo: int) -> void:
	_fechar_jan()
	tela.carregando(true)
	var r: Dictionary = await C.mudar_cargo(uid, cg_novo)
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	DZUI.som("confirmar")
	tela.aviso(Game.t("%s agora é %s.") % [nome, Game.t(C.nome_cargo(cg_novo))])


func _perguntar_expulsar(uid: String, nome: String) -> void:
	tela.pergunta("EXPULSAR", Game.t("Expulsar %s do clã?") % nome,
		[["CANCELAR", "close", "dark", Callable()], ["EXPULSAR", "kick", "red", func(): _expulsar(uid, nome)]])


func _expulsar(uid: String, nome: String) -> void:
	_fechar_jan()
	tela.carregando(true)
	var r: Dictionary = await C.expulsar(uid)
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	DZUI.som("confirmar")
	tela.aviso(Game.t("%s foi expulso do clã.") % nome)


func _perguntar_lider(uid: String, nome: String) -> void:
	tela.pergunta("PASSAR LIDERANÇA", Game.t("Passar a liderança do clã para %s? Você vira Vice-líder.") % nome,
		[["CANCELAR", "close", "dark", Callable()], ["PASSAR", "star", "hot", func(): _passar(uid, nome)]])


func _passar(uid: String, nome: String) -> void:
	_fechar_jan()
	tela.carregando(true)
	var r: Dictionary = await C.passar_lider(uid)
	tela.carregando(false)
	if not bool(r.get("ok", false)):
		_falhou(r)
		return
	DZUI.som("confirmar")
	tela.aviso(Game.t("%s agora é o Líder do clã.") % nome)


func _falhou(r: Dictionary) -> void:
	DZUI.som("negado")
	var e := String(r.get("erro", ""))
	if e != "":
		tela.aviso(e)


# ---------------------------------------------------------------- convidar amigos

func _abrir_convidar() -> void:
	var vs: Vector2 = tela.vs
	var w := minf(800.0, vs.x - 80.0)
	var h := minf(660.0, vs.y - 40.0)
	var box := _janela(Vector2(w, h))
	SC.titulo_secao(box, "user_add", "CONVIDAR AMIGOS", Vector2(26, 22), w - 130.0)
	_bt_fechar(box, Vector2(w - 72, 16))
	var n: int = C.membros().size()
	var vagas: int = C.vagas(int(C.cla.get("xp", 0)))
	var vl := DZUI.label(box, Game.t("Membros: %d/%d") % [n, vagas], Vector2.ZERO, 17, GOLD if n < vagas else Color(1.0, 0.45, 0.4),
		false, true)
	vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var vw := DZUI.largura(vl)
	vl.position = Vector2(w - 26.0 - vw, 70)
	var sub := DZUI.label(box, "Chame seus amigos para entrar no clã.", Vector2(26, 70), 17, GREY, false, true)
	DZUI.cabe(sub, w - 52.0 - vw - 20.0)
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
	ln.position = Vector2(26, 104)
	ln.size = Vector2(w - 52.0, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ln)
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 114)
	sc.size = Vector2(w - 32.0, h - 114.0 - 16.0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	tela.esmaecer(sc)             # a cor da sombra sai do fundo da janela (box)
	_amigos_w = sc.size.x - 14.0
	_amigos = VBoxContainer.new()
	_amigos.custom_minimum_size = Vector2(_amigos_w, 0)
	_amigos.add_theme_constant_override("separation", 8)
	sc.add_child(_amigos)
	_encher_amigos()
	_centrar(box)


## amigos que ainda não estão no clã: [[pid, nome], ...] (online primeiro, depois o nome)
func _lista_amigos() -> Array:
	var s := _s()
	if s == null:
		return []
	var no_cla := {}
	for m in C.membros():
		no_cla[String(m.get("pid", ""))] = true
	var out := []
	var F: Dictionary = s.friends()
	for id in F:
		var pid := String(id)
		if pid == "" or no_cla.has(pid) or pid == String(s.me):
			continue
		var v = F[id]
		var nome := String((v as Dictionary).get("n", pid)) if v is Dictionary else pid
		out.append([pid, nome if nome != "" else pid])
	var ordem := {1: 0, 2: 1, 0: 2}
	out.sort_custom(func(a, b):
		var ra: int = ordem.get(int(s.status(a[0])), 2)
		var rb: int = ordem.get(int(s.status(b[0])), 2)
		if ra != rb:
			return ra < rb
		return String(a[1]).naturalnocasecmp_to(String(b[1])) < 0)
	return out


func _encher_amigos() -> void:
	if not is_instance_valid(_amigos):
		return
	var sc := _amigos.get_parent() as ScrollContainer
	var rolagem := sc.scroll_vertical if sc else 0
	for c in _amigos.get_children():
		_amigos.remove_child(c)
		c.queue_free()
	var s := _s()
	var lista := _lista_amigos()
	if s == null or (s.friends() as Dictionary).is_empty():
		_vazio(_amigos, _amigos_w, "friends", "Você ainda não tem amigos",
			"Adicione amigos na tela AMIGOS do saguão para convidar para o clã.")
		return
	if lista.is_empty():
		_vazio(_amigos, _amigos_w, "check", "Todos os seus amigos já estão no clã", "")
		return
	var cheio: bool = C.membros().size() >= C.vagas(int(C.cla.get("xp", 0)))
	if cheio:
		var fx := DZUI.panel(_amigos, Vector2.ZERO, Vector2(_amigos_w, 50), Color(0.9, 0.16, 0.16, 0.14), 8,
			Color(0.9, 0.16, 0.16, 0.5))
		fx.custom_minimum_size = Vector2(_amigos_w, 50)
		fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DZUI.icon(fx, "alert", Vector2(16, 12), 26, Color(1.0, 0.55, 0.5))
		var fl := DZUI.label(fx, "O clã está cheio. Suba o nível do clã para ter mais vagas.", Vector2(54, 0), 17,
			Color(1.0, 0.78, 0.75), false, true)
		fl.size = Vector2(_amigos_w - 70.0, 50)
		fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(fl, _amigos_w - 70.0, 0.75)
	for e in lista:
		_linha_amigo(String(e[0]), String(e[1]), cheio)
	_folga(_amigos)
	if sc:
		sc.set_deferred("scroll_vertical", rolagem)


func _linha_amigo(pid: String, nome: String, cheio: bool) -> void:
	var r := Panel.new()
	r.custom_minimum_size = Vector2(_amigos_w, AMIGO_H)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_theme_stylebox_override("panel", _estilo_linha(false))
	_amigos.add_child(r)
	var st := _situacao(pid)
	_foto(r, Vector2(12, (AMIGO_H - 54.0) * 0.5), 54.0, pid, st)
	var bw := 196.0
	var tw := _amigos_w - 80.0 - bw - 28.0
	var nm := DZUI.label(r, nome, Vector2(80, 12), 22, Color.WHITE, false, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, tw, 0.82)
	if st >= 0:
		_linha_situacao(r, Vector2(80, 44), tw, pid, {}, st, 15)
	var bx := _amigos_w - 14.0 - bw
	var by := (AMIGO_H - 54.0) * 0.5
	if _enviando == pid:
		var roda: Control = SL.Roda.new()
		roda.position = Vector2(bx + (bw - 44.0) * 0.5, (AMIGO_H - 44.0) * 0.5)
		roda.size = Vector2(44, 44)
		r.add_child(roda)
	elif _convidados.has(pid) or _ja_convidado(nome):
		var b := SC.botao(r, Vector2(bx, by), Vector2(bw, 54), "CONVIDADO", "dark", func(): pass, "", "check")
		b.modulate = Color(1, 1, 1, 0.5)
	elif cheio:
		var b2 := SC.botao(r, Vector2(bx, by), Vector2(bw, 54), "CONVIDAR", "gold", func():
			DZUI.som("negado")
			tela.aviso("Clã cheio"), "", "user_add")
		b2.modulate = Color(1, 1, 1, 0.42)
	else:
		SC.botao(r, Vector2(bx, by), Vector2(bw, 54), "CONVIDAR", "gold", func(): _convidar(pid, nome), "toque", "user_add")


## convite já guardado no clã para alguém com esse nome (o convite guarda o nome, não o ID)
func _ja_convidado(nome: String) -> bool:
	var cv = C.cla.get("c", {})
	if not (cv is Dictionary):
		return false
	for k in cv:
		var e = cv[k]
		if e is Dictionary and String((e as Dictionary).get("nome", "")) == nome:
			return true
	return false


func _convidar(pid: String, nome: String) -> void:
	if _enviando != "":
		return
	_enviando = pid
	_encher_amigos()
	tela.carregando(true)
	var r: Dictionary = await C.convidar(pid, nome)
	tela.carregando(false)
	_enviando = ""
	if not bool(r.get("ok", false)):
		_falhou(r)
		_encher_amigos()
		return
	_convidados[pid] = true
	DZUI.som("confirmar")
	tela.aviso(Game.t("Convite enviado para %s.") % nome)
	_encher_amigos()


## lista sem ninguém: ícone na roda, título e a explicação
func _vazio(pai: Control, w: float, icone: String, titulo: String, texto: String) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 300)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(c)
	var ic := DZUI.panel(c, Vector2(w * 0.5 - 46.0, 30), Vector2(92, 92), Color(1, 1, 1, 0.04), 46, Color(1, 0.79, 0.2, 0.35))
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(ic, icone, Vector2(22, 22), 48, Color(1, 0.79, 0.2, 0.85))
	var tl := DZUI.label(c, titulo, Vector2(20, 140), 30, Color.WHITE, true)
	tl.size = Vector2(w - 40.0, 44)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(tl, w - 40.0)
	if texto != "":
		var dl := DZUI.label(c, "", Vector2(50, 192), 18, GREY, false, true)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.size = Vector2(w - 100.0, 60)
		dl.text = texto
