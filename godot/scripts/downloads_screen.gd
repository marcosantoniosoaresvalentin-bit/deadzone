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
const TEMA = preload("res://scripts/ui_tema.gd")
const MODOS_MAPA := {"mapa:ilha": "Ranqueada · Normal · Contra Squad · Duelo", "mapa:deserto": "Clássico · Ranqueada · 50 jogadores"}

var lobby
var root: Control
var _vs := Vector2.ZERO
var _content: Control
var _vivos: Array = []           # [Label, Callable] textos que mudam enquanto baixa
var _barras: Array = []          # [Panel da parte cheia, largura, ids] barras do quanto já baixou
var _esp_lbl: Label              # "Baixado no celular" no cabeçalho (fora do _vivos: o _build limpa a lista)
var _tudo_lbl: Label
var _tudo: Button
var _tudo_fs := 0
var _sec := 0.0
var _x0 := 20.0                  # margens (área segura do celular)
var _x1 := 1260.0

func _ready() -> void:
	layer = 19
	_vs = get_viewport().get_visible_rect().size
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = TEMA.tema()
	add_child(root)
	var area := TEMA.area_util(root)
	_x0 = area.position.x
	_x1 = area.end.x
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
	TEMA.entrar(self)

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
			var lb := v[0] as Label
			lb.text = (v[1] as Callable).call()
			if lb.has_meta("estado"):
				lb.add_theme_color_override("font_color", TEMA.VERDE_CLARO if lb.text == "TUDO BAIXADO" else TEMA.AMBAR_CLARO)
	if _esp_lbl and is_instance_valid(_esp_lbl):
		var by := 0
		for id in Baixar.inst:
			by += Baixar.tamanho(String(id))
		_esp_lbl.text = (Game.t("Baixado no celular: ") + Nuvem.mb(by)) if by > 0 else ""
	for b in _barras:
		if is_instance_valid(b[0]):
			(b[0] as Control).size.x = maxf(0.0, float(b[1]) * _fracao(b[2]))
	if _tudo_lbl and is_instance_valid(_tudo_lbl):
		var resta := _falta_tudo()
		var tx := "BAIXAR TUDO" if not resta.is_empty() and not _tudo_na_fila(resta) else ("BAIXANDO" if not resta.is_empty() else "TUDO BAIXADO")
		if tx != _tudo_lbl.text:
			_tudo_lbl.text = tx
			_tudo_lbl.add_theme_font_size_override("font_size", _tudo_fs)
			TEMA.caber(_tudo_lbl, _tudo_lbl.size.x)
		# nada para baixar (ou já na fila): o estado desabilitado do botão
		var livre := tx == "BAIXAR TUDO"
		_tudo.disabled = not livre
		var cor := TEMA.TINTA if livre else TEMA.TEXTO_3
		_tudo_lbl.add_theme_color_override("font_color", cor)
		(_tudo.get_node("I") as CanvasItem).modulate = cor

## quanto da lista já está no celular (bytes; o que está baixando conta o que já chegou)
func _fracao(ids: Array) -> float:
	var tot := 0
	var tem := 0
	for id in ids:
		if not Baixar.baixavel(String(id)):
			continue
		var t := Baixar.tamanho(String(id))
		tot += t
		tem += t if not Nuvem.falta([id]) else Baixar.baixado(String(id))
	if tot <= 0:
		return 0.0 if Nuvem.falta(ids) else 1.0
	return clampf(float(tem) / float(tot), 0.0, 1.0)

# ---------------- montagem ----------------

func _build() -> void:
	for c in _content.get_children():
		c.queue_free()
	_vivos.clear()
	_barras.clear()
	var top := TEMA.ALT_CABECALHO + 20.0
	var lw := clampf(_vs.x * 0.36, 420.0, 600.0)
	# ---- mapas ----
	_titulo(Vector2(_x0, top), "MAPAS", "globe")
	var y := top + 46.0
	var ids: Array = []
	for id in Baixar.NOME_MAPA:
		if Baixar.baixavel(String(id)):
			ids.append(String(id))
	# os cartões dividem a altura da tela (com dois mapas o segundo não fica para fora embaixo)
	var livre := _vs.y - y - 20.0 - 16.0 * maxf(0.0, ids.size() - 1)
	var h := clampf(livre / maxf(1.0, ids.size()), 200.0, lw * 0.5 + 96.0)
	for id in ids:
		_mapa(String(id), Vector2(_x0, y), Vector2(lw, h))
		y += h + 16.0
	if y == top + 46.0:
		_vazio(Vector2(_x0, y), lw, "Os mapas já vêm no jogo.")
	# ---- pacotes ----
	var x := _x0 + lw + 28.0
	var pw := _x1 - x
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
	_tudo = _botao(Vector2(_x1 - 340.0, _vs.y - 20.0 - 68.0), Vector2(340, 68), "BAIXAR TUDO", "baixar", _baixar_tudo)
	_tudo_lbl = _tudo.get_node("L")
	_tudo_fs = _tudo_lbl.get_theme_font_size("font_size")
	_sec = 0.0

## título de seção: o filete verde, o ícone e o nome
func _titulo(pos: Vector2, txt: String, ic: String) -> void:
	var fi := ColorRect.new()
	fi.color = TEMA.VERDE_CLARO
	fi.position = pos + Vector2(0, 7)
	fi.size = Vector2(4, 26)
	fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(fi)
	DZUI.icon(_content, ic, pos + Vector2(14, 6), 28, TEMA.METAL_CLARO)
	var l := TEMA.rotulo(_content, "", "titulo_secao", TEMA.TEXTO)
	l.add_theme_font_size_override("font_size", 28)
	l.position = pos + Vector2(52, 0)
	l.text = txt

func _vazio(pos: Vector2, w: float, txt: String) -> void:
	var p := _caixa(pos, Vector2(w, 70), "escuro")
	var l := TEMA.rotulo(p, "", "corpo_medio", TEMA.TEXTO_2)
	l.size = Vector2(w, 70)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = txt

func _caixa(pos: Vector2, sz: Vector2, tipo := "normal") -> Panel:
	var p := TEMA.painel(_content, pos, sz, tipo)
	p.clip_contents = true
	return p

## barra do quanto já baixou (a parte cheia anda no _process) e o estado escrito em cima dela, à direita
func _barra(p: Control, pos: Vector2, w: float, ids: Array) -> void:
	var fundo := Panel.new()
	fundo.position = pos
	fundo.size = Vector2(w, 8)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.add_theme_stylebox_override("panel", TEMA.caixa_barra_fundo())
	p.add_child(fundo)
	var cheia := Panel.new()
	cheia.size = Vector2(w * _fracao(ids), 8)
	cheia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cheia.add_theme_stylebox_override("panel", TEMA.caixa_barra_cheia(TEMA.VERDE_CLARO))
	fundo.add_child(cheia)
	_barras.append([cheia, w, ids])

func _estado(p: Control, pos: Vector2, w: float, ids: Array) -> void:
	var st := TEMA.rotulo(p, "", "corpo_forte", TEMA.VERDE_CLARO)
	st.position = pos
	st.size = Vector2(w, 24)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	st.set_meta("estado", true)
	_vivos.append([st, func() -> String: return _estado_txt(ids)])

## cartão de um mapa: a foto com a nuvem no meio (tocar baixa), o nome, os modos e o tamanho
func _mapa(id: String, pos: Vector2, sz: Vector2) -> void:
	var p := _caixa(pos, sz)
	var foto := TextureRect.new()
	foto.texture = load(String(Conteudo.MAPA_FOTO.get(id, "")))
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	foto.position = Vector2(8, 8)
	foto.size = Vector2(sz.x - 16, sz.y - 100)
	foto.clip_contents = true
	foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(foto)
	Nuvem.cobrir(foto, [id], Callable(), true, 110.0)
	# o nome não passa por baixo do estado (à direita, na mesma altura)
	var nm := TEMA.rotulo(p, "", "titulo_secao", TEMA.TEXTO)
	nm.add_theme_font_size_override("font_size", 28)
	nm.position = Vector2(18, sz.y - 88)
	nm.text = Game.tu(Baixar.nome_mapa(id))
	DZUI.cabe(nm, sz.x - 200)
	var md := TEMA.rotulo(p, "", "legenda", TEMA.TEXTO_2)
	md.position = Vector2(18, sz.y - 52)
	md.text = String(MODOS_MAPA.get(id, ""))
	DZUI.cabe(md, sz.x - 36)
	_estado(p, Vector2(sz.x - 236, sz.y - 82), 218, [id])
	_barra(p, Vector2(18, sz.y - 22), sz.x - 36, [id])

## cartão de um pacote (armas, roupas ou veículos): fotos das skins (as que faltam primeiro) com a nuvem por cima
func _pacote(g: Array, pos: Vector2, sz: Vector2) -> void:
	var gid := String(g[0])
	var ids := _do_grupo(gid)
	var p := _caixa(pos, sz)
	DZUI.icon(p, String(g[2]), Vector2(18, 16), 32, TEMA.VERDE_CLARO)
	var vx := clampf(sz.x * 0.38, 240.0, 330.0)        # onde começa a vitrine
	var nm := TEMA.rotulo(p, "", "titulo_secao", TEMA.TEXTO)
	nm.add_theme_font_size_override("font_size", 26)
	nm.position = Vector2(62, 12)
	nm.text = String(g[1])
	DZUI.cabe(nm, vx - 72)
	var tot := 0
	for id in ids:
		tot += Baixar.tamanho(String(id))
	var inf := TEMA.rotulo(p, "", "legenda", TEMA.TEXTO_2)
	inf.position = Vector2(20, 56)
	inf.text = Game.t("%d skins · %s") % [ids.size(), Nuvem.mb(tot)]
	DZUI.cabe(inf, vx - 30)
	_estado(p, Vector2(20, sz.y - 50), vx - 40, ids)
	(_vivos[_vivos.size() - 1][0] as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_barra(p, Vector2(20, sz.y - 20), vx - 40, ids)
	# vitrine: as fotos lado a lado, num poço escuro
	var vit := Control.new()
	vit.position = Vector2(vx, 8)
	vit.size = Vector2(sz.x - vx - 8, sz.y - 16)
	vit.clip_contents = true
	vit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(vit)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro"))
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
		var b := _botao(Vector2(18, sz.y - 58) + pos, Vector2(220, 48), "ATUALIZAR", "baixar", func():
			Baixar.pedir(velhos)
			_build(), "secundario")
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

## fundo neutro (grafite com degradê e uma textura de chapa bem fraca), o mesmo das telas de progressão
func _backdrop() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0], "borda": 0.0,
		"cor_topo": Color("161b1e"), "cor_base": Color("0b0d0f"), "hachura": 11.0, "hachura_larg": 1.0,
		"cor_hachura": Color(1, 1, 1, 0.016), "brilho_cor": Color(0.43, 0.49, 0.25, 0.06), "brilho_alt": 0.55,
		"margens": [0, 0]}))
	root.add_child(bg)

func _header() -> void:
	var cab := TEMA.cabecalho(root, "DOWNLOADS", close)
	_esp_lbl = TEMA.rotulo(cab.direita, "", "corpo_medio", TEMA.TEXTO_2)
	_esp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_esp_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # o texto já vem traduzido (Game.t + tamanho)

## botão do tema (BAIXAR TUDO é o principal, âmbar): o ícone "I" e o texto "L" (o _process troca o texto)
func _botao(pos: Vector2, sz: Vector2, txt: String, ic: String, cb: Callable, tipo := "principal") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	TEMA.estilizar_botao(b, tipo)
	b.custom_minimum_size = Vector2.ZERO
	b.position = pos
	b.size = sz
	_content.add_child(b)
	var cor := TEMA.TINTA if tipo == "principal" else TEMA.TEXTO
	var isz := minf(30.0, sz.y * 0.5)
	var icn := DZUI.icon(b, ic, Vector2(22, (sz.y - isz) * 0.5), isz, cor)
	icn.name = "I"
	var l := TEMA.rotulo(b, "", "botao_principal" if tipo == "principal" else "botao", cor)
	l.name = "L"
	if tipo == "principal":
		l.add_theme_font_size_override("font_size", 32)
	l.position = Vector2(22 + isz + 6, 0)
	l.size = Vector2(sz.x - (22 + isz + 6) - 18, sz.y)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = txt
	TEMA.caber(l, l.size.x)
	DZUI.com_som(b, "confirmar")
	b.pressed.connect(cb)
	return b
