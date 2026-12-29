## NUVEM DE DOWNLOAD por cima do que precisa ser baixado (skin, mapa ou um pacote inteiro):
##  - não baixado: o item escurecido (dá para ver, mas não com clareza), a nuvem com a seta no meio e o tamanho;
##  - tocou na nuvem: entra na fila (scripts/baixar.gd) e a cortina preta quase transparente vai descendo até embaixo
##    conforme baixa, deixando o item claro por onde passou, com "MB baixados / MB total" no meio;
##  - terminou: a cortina some e o item fica todo visível (on_done avisa a tela: troca a foto pelo modelo, por exemplo).
## Pacote (vários recursos): baixa um depois do outro e mostra a soma.
##   Nuvem.cobrir(foto, ["arma:m4_labareda"], func(): ...)   -> a nuvem, ou null se já está tudo baixado
## Também tem o aviso rápido (aviso) e a janela de pergunta (pergunta) das telas de download.
extends Control

const Baixar = preload("res://scripts/baixar.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const YEL := Color("f5c96a")                 # TEMA.AMBAR_CLARO
const INK := Color("1a1308")                 # TEMA.TINTA
const CORTINA := Color(0, 0, 0, 0.62)

var ids: Array = []
var on_done := Callable()
var toque := true            # tocar na nuvem baixa (false: só mostra; quem cuida do toque é a tela)
var ic_max := 120.0          # tamanho máximo da nuvem (cartão pequeno: menor)
var _cort: ColorRect         # parte ainda não baixada (escura)
var _borda: ColorRect        # linha na frente da cortina enquanto baixa
var _ic: TextureRect
var _lbl: Label
var _hit: Button
var _p := 0.0                # progresso mostrado (suave)
var _ativo := false          # pediu: na fila ou baixando
var _fim := false
var _t := 0.0
var _cz_p := -1.0            # entradas da última cortina montada (iguais: os retângulos já estão assim)
var _cz_s := Vector2(-1, -1)
var _cz_a := false
var _mb_n := -1              # bytes e língua do último texto "X MB" (parada: o mesmo texto todo quadro)
var _mb_loc := ""
var _mb_txt := ""

## põe a nuvem em cima de "alvo" (do tamanho dele) se algum recurso da lista ainda não pode ser usado
static func cobrir(alvo: Control, lista: Array, done := Callable(), tocar := true, maximo := 120.0) -> Control:
	if not falta(lista):
		return null
	var n = load("res://scripts/nuvem.gd").new()
	n.ids = lista.duplicate()
	n.on_done = done
	n.toque = tocar
	n.ic_max = maximo
	alvo.add_child(n)
	return n

## cartão de loja/vestuário/passe: a nuvem só em cima da foto (area, no espaço do cartão) e por cima do toque do
## cartão; tocar na nuvem baixa, tocar no resto do cartão faz o de sempre (tocar = false: quem chama tocou() é a tela,
## como a fileira do passe, que arrasta e toca pela posição)
static func no_cartao(cartao: Control, area: Rect2, lista: Array, done := Callable(), maximo := 64.0, tocar := true) -> Control:
	if lista.is_empty() or not falta(lista):
		return null
	var h := Control.new()
	h.position = area.position
	h.size = area.size
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cartao.add_child(h)
	var n := cobrir(h, lista, func():
		if is_instance_valid(h):
			h.queue_free()
		if done.is_valid():
			done.call(), tocar, maximo)
	if n == null:
		h.queue_free()
	return n

## algum recurso da lista ainda precisa baixar (não pode ser usado, ou está na fila)
static func falta(lista: Array) -> bool:
	for id in lista:
		var s := String(id)
		if Baixar.baixavel(s) and (not Baixar.ok(s) or Baixar.fila.has(s)):
			return true
	return false

static func mb(bytes: int) -> String:
	var v := maxf(bytes / 1048576.0, 0.1 if bytes > 0 else 0.0)
	return ("%.1f MB" % v).replace(".", Game.decimal())

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_cort = ColorRect.new()
	_cort.color = CORTINA
	_cort.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cort)
	_borda = ColorRect.new()
	_borda.color = Color(TEMA.VERDE_CLARO, 0.75)        # a frente da cortina enquanto baixa
	_borda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_borda.visible = false
	add_child(_borda)
	_ic = TextureRect.new()
	_ic.texture = load("res://assets/icons/nuvem_baixar.svg")
	_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ic)
	_lbl = DZUI.label(self, "", Vector2.ZERO, 18, TEMA.TEXTO, false, true)
	_lbl.add_theme_font_override("font", TEMA.fonte_corpo(700))
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_lbl.add_theme_constant_override("outline_size", 5)
	if toque:
		_hit = Button.new()
		_hit.flat = true
		_hit.focus_mode = Control.FOCUS_NONE
		var e := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "focus", "disabled"]:
			_hit.add_theme_stylebox_override(s, e)
		DZUI.com_som(_hit, "confirmar")
		_hit.pressed.connect(tocou)
		add_child(_hit)
	resized.connect(_arruma)
	_le()
	_p = _alvo_p()
	_arruma()

func _arruma() -> void:
	var s := size
	if s.x < 2.0 or s.y < 2.0:
		return
	var ic := clampf(minf(s.x, s.y) * 0.36, 26.0, ic_max)
	var fs := int(clampf(ic * 0.24, 13.0, 26.0))
	_lbl.add_theme_font_size_override("font_size", fs)
	var lh := fs * 1.35 if _lbl.text != "" else 0.0
	var top := (s.y - ic - lh) * 0.5
	_ic.position = Vector2((s.x - ic) * 0.5, top)
	_ic.size = Vector2(ic, ic)
	_ic.pivot_offset = _ic.size * 0.5
	_lbl.position = Vector2(0, top + ic - fs * 0.1)
	_lbl.size = Vector2(s.x, lh)
	if _hit:
		var hw := maxf(ic * 1.5, minf(s.x, 220.0))
		_hit.position = Vector2((s.x - hw) * 0.5, top - 8)
		_hit.size = Vector2(hw, ic + lh + 16)
	_cortina()

func _cortina() -> void:
	var s := size
	if _p == _cz_p and s == _cz_s and _ativo == _cz_a:
		return                   # nada mudou (só _p, o tamanho e _ativo mexem nos dois retângulos)
	_cz_p = _p
	_cz_s = s
	_cz_a = _ativo
	var y := clampf(_p, 0.0, 1.0) * s.y
	_cort.position = Vector2(0, y)
	_cort.size = Vector2(s.x, s.y - y)
	_borda.position = Vector2(0, y - 1.0)
	_borda.size = Vector2(s.x, 2.0)
	_borda.visible = _ativo and y > 0.5 and y < s.y - 0.5

## progresso de verdade (0..1): bytes já baixados do pacote inteiro
func _alvo_p() -> float:
	var tot := 0
	var got := 0
	for id in ids:
		var s := Baixar.tamanho(String(id))
		tot += s
		got += s if not _falta1(String(id)) else Baixar.baixado(String(id))
	return float(got) / tot if tot > 0 else 1.0

func _falta1(id: String) -> bool:
	return Baixar.baixavel(id) and (not Baixar.ok(id) or Baixar.fila.has(id))

## lê o estado e escreve o texto do meio
func _le() -> void:
	var tot := 0
	var got := 0
	var falta_tot := 0
	var baixando := false
	var fila := false
	for id in ids:
		var s := String(id)
		var t := Baixar.tamanho(s)
		tot += t
		if not _falta1(s):
			got += t
			continue
		falta_tot += t
		var e := Baixar.estado(s)
		if e == "baixando":
			baixando = true
			fila = true
		elif e == "fila" or Baixar.fila.has(s):
			fila = true
		got += Baixar.baixado(s)
	_ativo = fila
	var txt := ""
	if fila:
		if baixando or got > 0:
			txt = "%s / %s" % [mb(got), mb(tot)]
		elif Baixar.erro != "" and not Baixar.fila.is_empty() and ids.has(Baixar.fila[0]):
			txt = "SEM CONEXÃO"
		else:
			txt = "NA FILA"
		if Baixar.pausa:
			txt = "PAUSADO"
	else:
		var loc := TranslationServer.get_locale()        # mb() só depende dos bytes e da língua (Game.decimal)
		if falta_tot != _mb_n or loc != _mb_loc or _mb_txt == "":     # (mb() nunca dá "": vazio = ainda não montou)
			_mb_n = falta_tot
			_mb_loc = loc
			_mb_txt = mb(falta_tot)
		txt = _mb_txt
	if _lbl.text != txt:
		var muda_linha := (_lbl.text == "") != (txt == "")
		_lbl.text = txt
		if muda_linha:
			_arruma()

func _process(dt: float) -> void:
	_t += dt
	if _fim:
		return
	if not falta(ids):
		_termina()
		return
	_le()
	var alvo := _alvo_p() if _ativo else 0.0
	_p = lerpf(_p, alvo, minf(1.0, dt * 6.0)) if alvo >= _p else alvo
	_cortina()
	# baixando: a nuvem "respira" de leve
	_ic.modulate.a = 0.8 + 0.2 * sin(_t * 4.0) if _ativo else 1.0

## pede o download (o toque na nuvem)
func tocou() -> void:
	if _ativo or _fim:
		return
	var r := Baixar.pedir(ids)
	if r != "":
		aviso(self, r)
	_le()
	_arruma()

## acabou: a cortina termina de descer, a nuvem some e o item fica todo visível
func _termina() -> void:
	_fim = true
	_ativo = false
	if _hit:
		_hit.queue_free()
		_hit = null
	var tw := create_tween()
	tw.tween_method(func(v: float):
		_p = v
		_cortina(), _p, 1.0, 0.35 * (1.0 - clampf(_p, 0.0, 1.0)) + 0.05)
	tw.parallel().tween_property(_ic, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(_lbl, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		if on_done.is_valid():
			on_done.call()
		queue_free())

# ---------------- aviso e pergunta (telas de download e lobby) ----------------

## aviso rápido no meio da tela (some sozinho)
static func aviso(host: Node, txt: String) -> void:
	var tree := host.get_tree() if host else (Engine.get_main_loop() as SceneTree)
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.add_to_group("dz_aviso")
	tree.root.add_child(layer)
	var vs := tree.root.get_visible_rect().size
	var w := minf(760.0, vs.x - 80.0)
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.theme = TEMA.tema()
	layer.add_child(holder)
	var box := Panel.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE   # o aviso não segura os toques da tela de baixo
	box.add_theme_stylebox_override("panel", TEMA.caixa_janela(false, {"chanfros": [14, 0, 14, 0], "margens": [0, 0]}))
	holder.add_child(box)
	var l := TEMA.rotulo(box, "", "corpo_forte", TEMA.TEXTO)
	l.add_theme_font_size_override("font_size", 24)
	l.position = Vector2(28, 17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(w - 56, 0)
	l.text = txt                  # texto só depois da largura: antes dela a linha comprida passava da caixa
	var h := maxf(l.get_minimum_size().y, 34.0) + 32.0
	l.size.y = h - 32.0
	box.size = Vector2(w, h)
	box.position = Vector2((vs.x - w) * 0.5, vs.y * 0.5 - h * 0.5)
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 0.85
	var tw := box.create_tween()
	tw.tween_property(box, "scale", Vector2.ONE, 0.14)
	tw.tween_interval(2.2)
	tw.tween_property(box, "modulate:a", 0.0, 0.35)
	tw.tween_callback(layer.queue_free)

## tira da tela os avisos rápidos que ainda estão aparecendo (ex.: abriu a roda de gestos logo depois)
static func limpar_avisos(host: Node) -> void:
	var tree := host.get_tree() if host and host.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	if tree == null:
		return
	for n in tree.get_nodes_in_group("dz_aviso"):
		n.queue_free()

## janela com uma pergunta e botões: botoes = [[texto, ícone, "hot"|"red"|"dark", Callable], ...] (tocar fecha)
static func pergunta(host: Node, titulo: String, txt: String, botoes: Array) -> CanvasLayer:
	var tree := host.get_tree()
	var layer := CanvasLayer.new()
	layer.layer = 40
	tree.root.add_child(layer)
	var vs := tree.root.get_visible_rect().size
	var dim := ColorRect.new()
	dim.color = Color(TEMA.VEU, 0.86)       # mais fechado que o véu comum: o saguão aceso atrás brigava com os botões
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.theme = TEMA.tema()
	layer.add_child(dim)
	var w := minf(700.0, vs.x - 60.0)
	var alerta := false
	for b0 in botoes:
		if b0 is Array and (b0 as Array).size() > 2 and String(b0[2]) == "red":
			alerta = true
	var box := Panel.new()
	box.size = Vector2(w, 100)
	box.add_theme_stylebox_override("panel", TEMA.caixa_janela(alerta))
	dim.add_child(box)
	var y := 22.0
	if titulo != "":
		var tl := TEMA.rotulo(box, "", "titulo_secao", TEMA.TEXTO)
		tl.add_theme_font_size_override("font_size", 34)
		tl.position = Vector2(20, 18)
		tl.text = titulo
		tl.size = Vector2(w - 40, 46)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.cabe(tl, w - 40)
		y = 72.0
	var l := TEMA.rotulo(box, "", "corpo", TEMA.TEXTO_2)
	l.add_theme_font_size_override("font_size", 21)
	l.position = Vector2(30, y)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(w - 60, 0)
	l.text = txt                  # texto só depois da largura: antes dela a linha comprida passava da caixa
	var lh := l.get_minimum_size().y
	l.size.y = lh
	var by := y + lh + 26.0
	var bw := minf(250.0, (w - 40.0 - 20.0 * (botoes.size() - 1)) / maxf(1.0, botoes.size()))
	var x0 := (w - bw * botoes.size() - 20.0 * (botoes.size() - 1)) * 0.5
	for i in botoes.size():
		var b: Array = botoes[i]
		var st := String(b[2])
		# hot = âmbar (a ação importante), red = perigo (o vermelho cheio da confirmação de alerta do TEMA), dark = secundário
		var tipo := "principal" if st == "hot" else ("perigo_cheio" if st == "red" else "secundario")
		var fg := TEMA.TINTA if st == "hot" else TEMA.TEXTO
		var p := Panel.new()
		p.position = Vector2(x0 + i * (bw + 20.0), by)
		p.size = Vector2(bw, 60)
		p.add_theme_stylebox_override("panel", TEMA.caixa_botao(tipo, "normal", {"sombra": 5.0} if st == "hot" else {}))
		box.add_child(p)
		var bl := TEMA.rotulo(p, "", "botao_principal" if st == "hot" else "botao", fg)
		bl.add_theme_font_size_override("font_size", 26 if String(b[0]).length() <= 9 else 21)
		bl.text = String(b[0])
		var isz := 28.0 if String(b[1]) != "" else 0.0
		var lw := minf(DZUI.largura(bl), bw - 24.0 - (isz + 10.0 if isz > 0.0 else 0.0))
		var gx := roundf((bw - (lw + (isz + 10.0 if isz > 0.0 else 0.0))) * 0.5)
		if isz > 0.0:
			DZUI.icon(p, String(b[1]), Vector2(gx, (60.0 - isz) * 0.5), isz, fg)
			gx += isz + 10.0
		bl.position = Vector2(gx, 0)
		bl.size = Vector2(lw + 4.0, 60)
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(bl, lw + 4.0)
		var cb: Callable = b[3]
		var hb := DZUI.hit(p, func():
			layer.queue_free()
			if cb.is_valid():
				cb.call(), "confirmar" if cb.is_valid() else "fechar")
		TEMA.estados_hit(hb, p, TEMA.caixa_botao(tipo, "normal", {"sombra": 5.0} if st == "hot" else {}),
			TEMA.caixa_botao(tipo, "pressed"))
	box.size.y = by + 60.0 + 26.0
	box.position = Vector2((vs.x - w) * 0.5, (vs.y - box.size.y) * 0.5)
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 0.9
	box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.12)
	return layer
