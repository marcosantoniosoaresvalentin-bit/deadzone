## DOWNLOADS (tela cheia por cima do lobby, aberta pela nuvem com a seta lá em cima): o mapa e os pacotes de skins
## que não vêm no APK (scripts/baixar.gd baixa; scripts/conteudo.gd diz o que é cada um).
##  - esquerda: os mapas (um por vez): a foto do mapa com a nuvem no meio; tocou, baixa com a cortina descendo;
##  - direita: um pacote por tipo (armas, roupas, veículos): as fotos das skins escurecidas com a nuvem; tocou, baixa
##    tudo do pacote, um depois do outro;
##  - BAIXAR TUDO: o mapa e todos os pacotes na fila.
extends CanvasLayer

const Baixar = preload("res://scripts/baixar.gd")
const Conteudo = preload("res://scripts/conteudo.gd")
const Nuvem = preload("res://scripts/nuvem.gd")
const Outfit = preload("res://scripts/outfit.gd")
const YEL := Color(1.0, 0.79, 0.2)
const INK := Color("1a1405")
const GREEN := Color(0.4, 0.86, 0.48)
const GREY := Color(0.68, 0.7, 0.75)
const MODOS_MAPA := {"mapa:ilha": "Ranqueada · Normal · Contra Squad · Duelo", "mapa:deserto": "Clássico · Ranqueada · 50 jogadores"}

var lobby
var root: Control
var _vs := Vector2.ZERO
var _content: Control
var _vivos: Array = []           # [Label, Callable] textos que mudam enquanto baixa
var _tudo_lbl: Label
var _tudo: Control
var _sec := 0.0

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	if lobby:
		lobby.ui.visible = false
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = false
		if lobby.chat:
			lobby.chat.visible = false
	_backdrop()
	_header()
	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_content)
	Baixar.no().mudou.connect(_mudou)
	_build()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)

func close() -> void:
	if lobby:
		lobby.ui.visible = true
		if lobby.social and lobby.social.layer:
			lobby.social.layer.visible = true
		if lobby.chat:
			lobby.chat.visible = true
		lobby._refresh()
	queue_free()

## o manifesto do servidor chegou (pode ter coisa nova): monta de novo
func _mudou(id: String) -> void:
	if id == "":
		_build()

func _process(dt: float) -> void:
	_sec -= dt
	if _sec > 0.0:
		return
	_sec = 0.25
	for v in _vivos:
		if is_instance_valid(v[0]):
			(v[0] as Label).text = (v[1] as Callable).call()
	if _tudo_lbl and is_instance_valid(_tudo_lbl):
		var resta := _falta_tudo()
		_tudo_lbl.text = "BAIXAR TUDO" if not resta.is_empty() and not _tudo_na_fila(resta) else ("BAIXANDO" if not resta.is_empty() else "TUDO BAIXADO")
		_tudo.modulate = Color(1, 1, 1) if _tudo_lbl.text == "BAIXAR TUDO" else Color(0.6, 0.6, 0.6)

# ---------------- montagem ----------------

func _build() -> void:
	for c in _content.get_children():
		c.queue_free()
	_vivos.clear()
	var top := 96.0
	var lw := clampf(_vs.x * 0.36, 420.0, 600.0)
	# ---- mapas ----
	_titulo(Vector2(28, top), "MAPAS", "globe")
	var y := top + 46.0
	var ids: Array = []
	for id in Baixar.NOME_MAPA:
		if Baixar.baixavel(String(id)):
			ids.append(String(id))
	# os cartões dividem a altura da tela (com dois mapas o segundo não fica para fora embaixo)
	var livre := _vs.y - y - 20.0 - 16.0 * maxf(0.0, ids.size() - 1)
	var h := clampf(livre / maxf(1.0, ids.size()), 200.0, lw * 0.5 + 96.0)
	for id in ids:
		_mapa(String(id), Vector2(28, y), Vector2(lw, h))
		y += h + 16.0
	if y == top + 46.0:
		_vazio(Vector2(28, y), lw, "Os mapas já vêm no jogo.")
	# ---- pacotes ----
	var x := 28.0 + lw + 32.0
	var pw := _vs.x - x - 28.0
	_titulo(Vector2(x, top), "PACOTES DE SKINS", "box")
	var gs := []
	for g in Conteudo.GRUPOS:
		if String(g[0]) != "mapa" and not _do_grupo(String(g[0])).is_empty():
			gs.append(g)
	var avail := _vs.y - (top + 46.0) - 104.0
	var ph := clampf((avail - 12.0 * maxf(0.0, gs.size() - 1)) / maxf(1.0, gs.size()), 120.0, 170.0)
	y = top + 46.0
	for g in gs:
		_pacote(g, Vector2(x, y), Vector2(pw, ph))
		y += ph + 12.0
	if gs.is_empty():
		_vazio(Vector2(x, top + 46.0), pw, "Nenhuma skin para baixar.")
	# ---- baixar tudo ----
	_tudo = _botao(Vector2(_vs.x - 28.0 - 330.0, _vs.y - 86.0), Vector2(330, 62), "BAIXAR TUDO", "baixar", _baixar_tudo)
	_tudo_lbl = _tudo.get_node("L")
	_sec = 0.0

func _titulo(pos: Vector2, txt: String, ic: String) -> void:
	DZUI.icon(_content, ic, pos + Vector2(0, 4), 30, YEL)
	DZUI.label(_content, txt, pos + Vector2(40, -4), 30, Color.WHITE, true)

func _vazio(pos: Vector2, w: float, txt: String) -> void:
	var p := _caixa(pos, Vector2(w, 70))
	var l := DZUI.label(p, txt, Vector2(0, 0), 20, GREY, false, true)
	l.size = Vector2(w, 70)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _caixa(pos: Vector2, sz: Vector2, borda := Color(1, 1, 1, 0.14)) -> Panel:
	var p := DZUI.panel(_content, pos, sz, Color(0.04, 0.05, 0.065, 0.88), 8, borda)
	p.clip_contents = true
	return p

## cartão de um mapa: a foto com a nuvem no meio (tocar baixa), o nome, os modos e o tamanho
func _mapa(id: String, pos: Vector2, sz: Vector2) -> void:
	var p := _caixa(pos, sz, Color(YEL, 0.35))
	var foto := TextureRect.new()
	foto.texture = load(String(Conteudo.MAPA_FOTO.get(id, "")))
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	foto.position = Vector2(8, 8)
	foto.size = Vector2(sz.x - 16, sz.y - 96)
	foto.clip_contents = true
	foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(foto)
	Nuvem.cobrir(foto, [id], Callable(), true, 110.0)
	# o nome não passa por baixo do estado (à direita, na mesma altura)
	DZUI.cabe(DZUI.label(p, Game.tu(Baixar.nome_mapa(id)), Vector2(16, sz.y - 84), 28, Color.WHITE, true), sz.x - 182)
	DZUI.cabe(DZUI.label(p, String(MODOS_MAPA.get(id, "")), Vector2(16, sz.y - 44), 16, GREY, false, true), sz.x - 32)
	var st := DZUI.label(p, "", Vector2(sz.x - 236, sz.y - 78), 20, GREEN, false, true)
	st.size = Vector2(220, 30)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vivos.append([st, func() -> String: return _estado_txt([id])])

## cartão de um pacote (armas, roupas ou veículos): fotos das skins (as que faltam primeiro) com a nuvem por cima
func _pacote(g: Array, pos: Vector2, sz: Vector2) -> void:
	var gid := String(g[0])
	var ids := _do_grupo(gid)
	var p := _caixa(pos, sz)
	DZUI.icon(p, String(g[2]), Vector2(16, 16), 34, YEL)
	var vx := clampf(sz.x * 0.38, 240.0, 330.0)        # onde começa a vitrine
	DZUI.cabe(DZUI.label(p, String(g[1]), Vector2(60, 10), 26, Color.WHITE, true), vx - 68)
	var tot := 0
	for id in ids:
		tot += Baixar.tamanho(String(id))
	DZUI.cabe(DZUI.label(p, Game.t("%d skins · %s") % [ids.size(), Nuvem.mb(tot)], Vector2(18, 56), 17, GREY, false, true), vx - 26)
	var st := DZUI.label(p, "", Vector2(18, sz.y - 40), 18, GREEN, false, true)
	_vivos.append([st, func() -> String: return _estado_txt(ids)])
	# vitrine: as fotos lado a lado
	var vit := Control.new()
	vit.position = Vector2(vx, 8)
	vit.size = Vector2(sz.x - vx - 8, sz.y - 16)
	vit.clip_contents = true
	vit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(vit)
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vit.add_child(bg)
	var ord := ids.duplicate()
	ord.sort_custom(func(a, b): return int(Nuvem.falta([a])) > int(Nuvem.falta([b])))
	var t := vit.size.y - 8.0
	var n := int(floor((vit.size.x - 4.0) / (t + 6.0)))
	for i in mini(n, ord.size()):
		var ic := TextureRect.new()
		var path := Conteudo.icone(String(ord[i]))
		if path != "" and ResourceLoader.exists(path):
			ic.texture = load(path)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(4 + i * (t + 6.0), 4)
		ic.size = Vector2(t, t)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vit.add_child(ic)
	Nuvem.cobrir(vit, ids, Callable(), true, 84.0)
	# atualização (o pacote velho continua valendo até baixar o novo)
	var velhos := []
	for id in ids:
		if Baixar.desatualizado(String(id)):
			velhos.append(String(id))
	if not velhos.is_empty() and not Nuvem.falta(ids):
		var b := _botao(Vector2(18, sz.y - 50) + pos, Vector2(220, 40), "ATUALIZAR", "baixar", func():
			Baixar.pedir(velhos)
			_build())
		b.z_index = 1

func _estado_txt(ids: Array) -> String:
	var falta := 0
	var na_fila := false
	for id in ids:
		if Nuvem.falta([id]):
			falta += 1
			if Baixar.fila.has(String(id)):
				na_fila = true
	if falta == 0:
		var velhos := 0
		for id in ids:
			if Baixar.desatualizado(String(id)):
				velhos += 1
		return "TUDO BAIXADO" if velhos == 0 else ""
	var feitos := ids.size() - falta
	if ids.size() == 1:
		return "BAIXANDO" if na_fila else ""
	return ("%d de %d baixadas" % [feitos, ids.size()]) if feitos > 0 or na_fila else ""

## os pacotes de um grupo que interessam a este jogador: roupa só a que serve no personagem escolhido
## (BAIXAR TUDO não baixa as roupas do outro corpo; se ele trocar de personagem, a nuvem aparece na peça)
func _do_grupo(gid: String) -> Array:
	var out := []
	for id in Conteudo.do_grupo(gid):
		if gid != "roupa" or Outfit.serve(String(id).trim_prefix("roupa:")):
			out.append(id)
	return out

## tudo o que ainda falta (o mapa primeiro: é o que deixa jogar)
func _falta_tudo() -> Array:
	var out := []
	for id in Baixar.NOME_MAPA:
		if Nuvem.falta([id]):
			out.append(String(id))
	for g in Conteudo.GRUPOS:
		if String(g[0]) == "mapa":
			continue
		for id in _do_grupo(String(g[0])):
			if Nuvem.falta([id]):
				out.append(String(id))
	return out

func _tudo_na_fila(resta: Array) -> bool:
	for id in resta:
		if not Baixar.fila.has(String(id)):
			return false
	return true

func _baixar_tudo() -> void:
	var resta := _falta_tudo()
	if resta.is_empty() or _tudo_na_fila(resta):
		return
	var r := Baixar.pedir(resta)
	if r != "":
		Nuvem.aviso(self, r)

# ---------------- fundo, topo e botões ----------------

func _backdrop() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/load1.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.36, 0.35, 0.35)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	deco.draw.connect(func():
		deco.draw_rect(Rect2(0, 0, _vs.x, 74), Color(0, 0, 0, 0.55))
		deco.draw_rect(Rect2(0, 74, _vs.x, 2), Color(YEL, 0.55)))

func _header() -> void:
	var back := DZUI.panel(root, Vector2(16, 12), Vector2(54, 50), Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.15))
	DZUI.icon(back, "back", Vector2(12, 9), 30)
	DZUI.hit(back, close, "fechar")
	DZUI.panel(root, Vector2(84, 16), Vector2(5, 42), YEL, 2, Color(0, 0, 0, 0))
	DZUI.label(root, "DOWNLOADS", Vector2(100, 6), 44, Color.WHITE, true)
	var esp := DZUI.label(root, "", Vector2(_vs.x - 520, 22), 18, GREY, false, true)
	esp.size = Vector2(496, 30)
	esp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vivos.append([esp, func() -> String:
		var b := 0
		for id in Baixar.inst:
			b += Baixar.tamanho(String(id))
		return ("Baixado no celular: " + Nuvem.mb(b)) if b > 0 else ""])

## botão inclinado amarelo (o jeito dos botões grandes do jogo)
func _botao(pos: Vector2, sz: Vector2, txt: String, ic: String, cb: Callable) -> Control:
	var c := Control.new()
	c.position = pos
	c.size = sz
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	_content.add_child(c)
	var k := sz.y * 0.28
	c.draw.connect(func():
		c.draw_colored_polygon(PackedVector2Array([Vector2(k, 0), Vector2(sz.x, 0), Vector2(sz.x - k, sz.y), Vector2(0, sz.y)]), YEL)
		c.draw_polyline(PackedVector2Array([Vector2(k, 0), Vector2(sz.x, 0), Vector2(sz.x - k, sz.y), Vector2(0, sz.y), Vector2(k, 0)]), Color(1, 1, 1, 0.3), 1.5, true))
	var isz := sz.y * 0.62
	DZUI.icon(c, ic, Vector2(k + 10, (sz.y - isz) * 0.5), isz, INK)
	var l := DZUI.label(c, txt, Vector2(k + isz + 16, 0), int(sz.y * 0.46), INK, true)
	l.name = "L"
	l.size = Vector2(sz.x - (k + isz + 16) - k, sz.y)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(c, cb, "confirmar")
	return c
