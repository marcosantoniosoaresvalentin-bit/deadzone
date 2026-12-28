## DZ ROYALE — cores, raridades e peças visuais comuns das telas do DZ ROYALE (dzr_tela.gd, as abas e as animações).
## Identidade própria da área: preto grafite, roxo neon, violeta elétrico, dourado, prata, azul elétrico e vermelho raro.
## Sem emojis: só os ícones desenhados do jogo (assets/icons/*.svg) e as artes do DZ ROYALE (assets/dz_royale/).
extends RefCounted

const BP = preload("res://scripts/battle_pass.gd")

const GRAFITE := Color("111218")          # fundo
const GRAFITE2 := Color("1a1c26")         # painel
const GRAFITE3 := Color("232634")         # painel por cima de painel
const ROXO := Color("a020f0")             # roxo neon
const VIOLETA := Color("c12cff")          # violeta elétrico
const OURO := Color("d4a62e")
const OURO_CLARO := Color("f3cf6a")
const PRATA := Color("c7cbd4")
const AZUL := Color("00bfff")             # azul elétrico (baú de armas)
const VERMELHO := Color("ff334f")         # vermelho raro (mítico, avisos)
const LARANJA := Color("ff7a1a")          # laranja elétrico (baú de veículos)
const TXT := Color(0.91, 0.92, 0.95)
const CINZA := Color(0.62, 0.64, 0.71)
const INK := Color("140d1c")              # texto escuro em cima do dourado
const BORDA := Color(1, 1, 1, 0.1)

## as 6 raridades do DZ ROYALE: cor, nome e ordem (da mais comum para a mais rara)
const RARS := ["comum", "incomum", "raro", "epico", "lendario", "mitico"]
const RAR_COR := {"comum": Color("b4bac6"), "incomum": Color("3fd47e"), "raro": Color("1fb6ff"), "epico": Color("c12cff"),
	"lendario": Color("f0b93a"), "mitico": Color("ff334f")}
const RAR_NOME := {"comum": "COMUM", "incomum": "INCOMUM", "raro": "RARO", "epico": "ÉPICO", "lendario": "LENDÁRIO",
	"mitico": "MÍTICO"}
## categorias dos baús: nome, cor da identidade, ícone
const CATS := ["roupas", "armas", "veiculos"]
const CAT_NOME := {"roupas": "ROUPAS", "armas": "ARMAS", "veiculos": "VEÍCULOS"}
const CAT_COR := {"roupas": Color("c12cff"), "armas": Color("00bfff"), "veiculos": Color("ff7a1a")}
const CAT_ICONE := {"roupas": "shirt", "armas": "gun", "veiculos": "car"}
## artes dos cartões
const TEX_COMUM := "res://assets/dz_royale/cartao_comum.png"
const TEX_COMUM_P := "res://assets/dz_royale/cartao_comum_p.png"
const TEX_TRANSF := "res://assets/dz_royale/cartao_transformado.png"
const TEX_TRANSF_P := "res://assets/dz_royale/cartao_transformado_p.png"
const DINHEIRO := "res://assets/ui/dinheiro.png"

static func rar_cor(r: String) -> Color:
	return RAR_COR.get(r, PRATA)

static func rar_nome(r: String) -> String:
	return String(RAR_NOME.get(r, r.to_upper()))

static func rar_ordem(r: String) -> int:
	return RARS.find(r)

## "$ 1.500"
static func din(n: int) -> String:
	return "$ " + BP._num(n)

## número com separador de milhar ("1.500")
static func num(n: int) -> String:
	return BP._num(n)

## porcentagem a partir de centésimos (1250 -> "12,5%"; 5 -> "0,05%"); vírgula ou ponto conforme a língua
static func pct(bp: int) -> String:
	var s := "%.2f" % (bp / 100.0)
	while s.ends_with("0"):
		s = s.substr(0, s.length() - 1)
	if s.ends_with("."):
		s = s.substr(0, s.length() - 1)
	if String(load("res://scripts/lang.gd").atual) in ["pt", "es", "fr", "id", "ru", "tr", "vi"]:
		s = s.replace(".", ",")
	return s + "%"

## chance de um item (centésimos de % com fração) em texto: "0,05%", "0,004%"
static func pct_fino(bp: float) -> String:
	if bp <= 0.0:
		return "0%"
	var pc := bp / 100.0
	var casas := 2
	if pc < 0.01:
		casas = 4
	elif pc < 0.1:
		casas = 3
	var s := String.num(pc, casas)
	if s.contains("."):
		while s.ends_with("0"):
			s = s.substr(0, s.length() - 1)
		if s.ends_with("."):
			s = s.substr(0, s.length() - 1)
	if String(load("res://scripts/lang.gd").atual) != "en":
		s = s.replace(".", ",")
	return s + "%"

## "1 DIA" / "7 DIAS"
static func dias(d: int) -> String:
	return Game.t("1 DIA") if d == 1 else Game.t("%d DIAS") % d

## lista de durações possíveis: "1, 3 ou 7 DIAS"
static func dias_lista(L: Array) -> String:
	var ns := []
	for p in L:
		if p is Array and p.size() >= 2 and float(p[1]) > 0.0:
			ns.append(int(p[0]))
	ns.sort()
	if ns.is_empty():
		return ""
	if ns.size() == 1:
		return dias(ns[0])
	var a := []
	for i in ns.size() - 1:
		a.append(str(ns[i]))
	return Game.t("%s ou %s DIAS") % [", ".join(a), str(ns[-1])]

## a mesma lista, curta, para caber embaixo dos cards da grade: "7/15/30 DIAS"
static func dias_curto(L: Array) -> String:
	var ns := []
	for p in L:
		if p is Array and p.size() >= 2 and float(p[1]) > 0.0:
			ns.append(int(p[0]))
	ns.sort()
	var f := Game.t("%d DIAS")
	if ns.size() <= 1 or not f.contains("%d"):
		return dias_lista(L)
	var a := []
	for v in ns:
		a.append(str(v))
	return f.replace("%d", "/".join(a))

static func tex(p: String) -> Texture2D:
	return load(p) if p != "" and ResourceLoader.exists(p) else null

## imagem de item sem a sobra transparente em volta, para o item encher a moldura. Os recortes foram medidos nos PNGs
## (assets/dz_royale/recortes.json: caminho -> [x, y, largura, altura] de 0 a 1); sem recorte, a imagem inteira.
const RECORTES := "res://assets/dz_royale/recortes.json"
static var _rec := {}
static var _rec_lido := false

static func tex_item(p: String) -> Texture2D:
	var t := tex(p)
	if t == null:
		return null
	if not _rec_lido:
		_rec_lido = true
		if FileAccess.file_exists(RECORTES):
			var d = JSON.parse_string(FileAccess.get_file_as_string(RECORTES))
			if d is Dictionary:
				_rec = d
	var r = _rec.get(p)
	if not (r is Array) or r.size() < 4:
		return t
	var s := t.get_size()
	var a := AtlasTexture.new()            # sem guardar: a imagem some da memória junto com a tela
	a.atlas = t
	a.region = Rect2(float(r[0]) * s.x, float(r[1]) * s.y, float(r[2]) * s.x, float(r[3]) * s.y)
	a.filter_clip = true
	return a

# ---------------- peças ----------------
## painel grafite com borda fina colorida e brilho suave em volta (glow = 0 sem brilho)
static func painel(pai: Control, pos: Vector2, tam: Vector2, borda := BORDA, raio := 10, glow := 0.0, fundo := GRAFITE2) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	var sb := StyleBoxFlat.new()
	sb.bg_color = fundo
	sb.border_color = borda
	sb.set_border_width_all(1 if glow <= 0.0 else 2)
	sb.set_corner_radius_all(raio)
	if glow > 0.0:
		sb.shadow_color = Color(borda.r, borda.g, borda.b, 0.35 * glow)
		sb.shadow_size = int(14 * glow)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(p)
	return p

## rótulo (texto traduzido pela própria cena); w > 0 diminui a letra até caber
static func rotulo(pai: Control, texto: String, pos: Vector2, fs := 18, cor := TXT, titulo := false, w := 0.0, negrito := true) -> Label:
	var l := DZUI.label(pai, texto, pos, fs, cor, titulo, negrito and not titulo)
	if w > 0.0:
		DZUI.cabe(l, w)
	return l

## junta as duas últimas palavras com espaço fixo (a última palavra não fica sozinha na linha de baixo)
static func sem_viuva(s: String) -> String:
	var i := s.strip_edges().rfind(" ")
	return s if i <= 0 else s.substr(0, i) + "\u00a0" + s.substr(i + 1)

## rótulo já traduzido/montado (não passa pela tradução automática de novo)
static func rotulo_pronto(pai: Control, texto: String, pos: Vector2, fs := 18, cor := TXT, titulo := false, w := 0.0) -> Label:
	var l := DZUI.label(pai, "", pos, fs, cor, titulo, not titulo)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = texto
	if w > 0.0:
		DZUI.cabe(l, w)
	return l

## texto com quebra de linha numa caixa (já traduzido ou não: traduzir = passa pela tradução)
static func bloco(pai: Control, texto: String, pos: Vector2, tam: Vector2, fs := 16, cor := TXT, centro := false, traduzir := true) -> Label:
	var l := DZUI.label(pai, "", pos, fs, cor, false, false)
	if not traduzir:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centro:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = tam
	l.text = texto
	DZUI.cabe_bloco(l, tam.y, 0.72)
	return l

## botão inclinado do DZ ROYALE: estilo "roxo" (principal), "ouro", "escuro" ou "off" (sem saldo: toca, mas fica
## apagado). icone: nome do ícone desenhado ou caminho de imagem (res://...). Devolve o Panel (filho "L" = texto)
static func botao(pai: Control, pos: Vector2, tam: Vector2, texto: String, estilo: String, cb: Callable, som := "toque",
		icone := "") -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = tam
	b.add_theme_stylebox_override("panel", _sb_botao(estilo))
	pai.add_child(b)
	var cor := INK if estilo == "ouro" else (Color(1, 1, 1, 0.45) if estilo == "off" else Color.WHITE)
	var iw := 0.0
	var ic: TextureRect = null
	if icone != "":
		var isz := roundf(tam.y * 0.46)
		if icone.begins_with("res://"):
			ic = TextureRect.new()
			ic.texture = tex(icone)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.size = Vector2(isz * 1.5, isz)
			b.add_child(ic)
			if icone in [TEX_TRANSF_P, TEX_COMUM_P, TEX_TRANSF, TEX_COMUM]:
				# aro escuro atrás do cartão: a arte roxa some no botão roxo sem ele
				var aro := DZUI.panel(ic, Vector2(-3, -3), ic.size + Vector2(6, 6), Color(0.04, 0.03, 0.07, 0.92), 5,
					OURO_CLARO if icone in [TEX_TRANSF_P, TEX_TRANSF] else PRATA)
				aro.show_behind_parent = true
				aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if estilo == "off":
				ic.modulate = Color(1, 1, 1, 0.45)
		else:
			ic = DZUI.icon(b, icone, Vector2.ZERO, isz, cor)
		ic.name = "I"
		iw = ic.size.x + 10.0
	var l := DZUI.label(b, texto, Vector2.ZERO, int(tam.y * 0.42), cor, true)
	l.name = "L"
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, tam.x - 28.0 - iw, 0.6)
	var lw := minf(DZUI.largura(l), tam.x - 28.0 - iw)
	var x0 := (tam.x - lw - iw) * 0.5
	if ic:
		ic.position = Vector2(x0, (tam.y - ic.size.y) * 0.5)
	l.position = Vector2(x0 + iw, 0)
	l.size = Vector2(lw + 4.0, tam.y)
	DZUI.hit(b, cb, som)
	return b

## troca o estilo de um botão feito por botao()
static func estilo_botao(b: Panel, estilo: String) -> void:
	if not is_instance_valid(b):
		return
	b.add_theme_stylebox_override("panel", _sb_botao(estilo))
	var cor := INK if estilo == "ouro" else (Color(1, 1, 1, 0.45) if estilo == "off" else Color.WHITE)
	var l := b.get_node_or_null("L") as Label
	if l:
		l.add_theme_color_override("font_color", cor)
	var ic := b.get_node_or_null("I") as TextureRect
	if ic:
		ic.modulate = Color(1, 1, 1, 0.45) if estilo == "off" else (cor if ic.texture and String(ic.texture.resource_path).ends_with(".svg") else Color.WHITE)

static func _sb_botao(estilo: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.skew = Vector2(0.2, 0)
	sb.border_width_top = 2
	sb.border_width_bottom = 4
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.set_corner_radius_all(3)
	match estilo:
		"roxo":
			sb.bg_color = Color("8a16d6")
			sb.border_color = Color("e2a6ff")
			sb.shadow_color = Color(0.75, 0.17, 1.0, 0.45)
			sb.shadow_size = 12
		"ouro":
			sb.bg_color = Color("e2b23a")
			sb.border_color = Color("fff0b0")
			sb.shadow_color = Color(1.0, 0.75, 0.15, 0.35)
			sb.shadow_size = 10
		"off":
			sb.bg_color = Color(0.16, 0.16, 0.2, 0.95)
			sb.border_color = Color(1, 1, 1, 0.12)
		_:
			sb.bg_color = Color(0.11, 0.115, 0.16, 0.96)
			sb.border_color = Color(1, 1, 1, 0.28)
			sb.shadow_color = Color(0, 0, 0, 0.3)
			sb.shadow_size = 8
	return sb

## imagem (TextureRect) mantendo a proporção dentro de tam
static func imagem(pai: Control, caminho: String, pos: Vector2, tam: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex_item(caminho)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = pos
	t.size = tam
	pai.add_child(t)
	return t

## quadro de item com a moldura da raridade: fundo escuro com o brilho da cor da raridade embaixo, a imagem do item,
## a faixa da raridade e (opcional) o nome embaixo. it: item do dzr_itens.gd ({nome, rar, icone, ...})
static func quadro_item(pai: Control, pos: Vector2, tam: Vector2, it: Dictionary, com_nome := true, marca := true) -> Panel:
	var r := String(it.get("rar", "comum"))
	var c := rar_cor(r)
	var p := Panel.new()
	p.position = pos
	p.size = tam
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.075, 0.1, 0.96)
	sb.border_color = Color(c.r, c.g, c.b, 0.85)
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(8)
	if r in ["lendario", "mitico"]:
		sb.shadow_color = Color(c.r, c.g, c.b, 0.45)
		sb.shadow_size = 12
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(p)
	# brilho da raridade vindo de baixo
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(c.r, c.g, c.b, 0.42))
	gr.set_color(1, Color(c.r, c.g, c.b, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 1.0)
	gt.fill_to = Vector2(0.5, 0.15)
	gt.width = 64
	gt.height = 64
	g.texture = gt
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.position = Vector2(2, 2)
	g.size = tam - Vector2(4, 6)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(g)
	var nh := 24.0 if com_nome else 0.0
	var img := imagem(p, String(it.get("icone", "")), Vector2(8, 8), Vector2(tam.x - 16.0, tam.y - 16.0 - nh - 6.0))
	img.name = "Img"
	# faixa da raridade no canto (sem ela quando a etiqueta da raridade vai por cima)
	if marca:
		var fx := DZUI.panel(p, Vector2(6, 6), Vector2(10, 10), c, 2, Color(0, 0, 0, 0))
		fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx.rotation = PI * 0.25
		fx.position = Vector2(10, 4)
	if com_nome:
		var l := rotulo_pronto(p, String(it.get("nome", "")), Vector2(6, tam.y - nh - 6.0), 14, Color.WHITE, false, 0.0)
		l.size = Vector2(tam.x - 12.0, nh)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.text = Game.t(String(it.get("nome", "")))
		DZUI.cabe(l, tam.x - 12.0, 0.7)
		if l.get_theme_font_size("font_size") < 14:
			l.position.y = tam.y - nh - 6.0
	return p

## etiqueta pequena da raridade (fundo na cor da raridade, texto escuro)
static func etiqueta_rar(pai: Control, r: String, pos: Vector2, fs := 14) -> Panel:
	var c := rar_cor(r)
	var l0 := DZUI.label(pai, rar_nome(r), Vector2.ZERO, fs, INK, false, true)
	var w := DZUI.largura(l0) + 16.0
	l0.queue_free()
	var p := DZUI.panel(pai, pos, Vector2(w, fs + 10.0), c, 4, Color(1, 1, 1, 0.35))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := DZUI.label(p, rar_nome(r), Vector2.ZERO, fs, INK, false, true)
	l.size = p.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p

## fundo do DZ ROYALE: grafite com brilhos roxo e violeta, faixas inclinadas finas e o fio dourado
static func fundo(pai: Control, vs: Vector2) -> void:
	var bg := ColorRect.new()
	bg.color = GRAFITE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(bg)
	for g in [[Vector2(0.86, 0.12), Vector2(1.3, 0.95), Color(0.63, 0.12, 0.94, 0.17)],
			[Vector2(0.08, 0.98), Vector2(0.62, 0.3), Color(0.76, 0.17, 1.0, 0.09)]]:
		var gl := TextureRect.new()
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, g[2])
		gr.set_color(1, Color(g[2].r, g[2].g, g[2].b, 0.0))
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = g[0]
		gt.fill_to = g[1]
		gt.width = 256
		gt.height = 256
		gl.texture = gt
		gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gl.set_anchors_preset(Control.PRESET_FULL_RECT)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pai.add_child(gl)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(deco)
	deco.draw.connect(func():
		var W := vs.x
		var H := vs.y
		var k := H * 0.5
		var x := -k
		while x < W:
			deco.draw_colored_polygon(PackedVector2Array([Vector2(x, H), Vector2(x + 18, H), Vector2(x + 18 + k, 0), Vector2(x + k, 0)]),
				Color(1, 1, 1, 0.012))
			x += 56.0
		var x0 := W * 0.66
		deco.draw_colored_polygon(PackedVector2Array([Vector2(x0, H), Vector2(x0 + 120, H), Vector2(x0 + 120 + k, 0), Vector2(x0 + k, 0)]),
			Color(0.76, 0.17, 1.0, 0.025))
		deco.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 140, H), Vector2(x0 + 145, H), Vector2(x0 + 145 + k, 0), Vector2(x0 + 140 + k, 0)]),
			Color(0.83, 0.65, 0.18, 0.07)))

## textura de brilho redondo (centro claro, borda some) para efeitos somados
static var _brilho: Texture2D
static func tex_brilho() -> Texture2D:
	if _brilho == null:
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		_brilho = gt
	return _brilho

## material de mistura somada (luz) para brilhos e partículas
static var _add: CanvasItemMaterial
static func mat_soma() -> CanvasItemMaterial:
	if _add == null:
		_add = CanvasItemMaterial.new()
		_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add

## tema com a fonte do jogo para as janelas que ficam fora da raiz da tela (outra camada)
static var _tema: Theme
static func tema() -> Theme:
	if _tema == null:
		_tema = Theme.new()
		_tema.default_font = Game.font_body
	return _tema

## altura do texto com quebra de linha de um rótulo (largura, fonte e tamanho dele)
static func altura_texto(l: Label) -> float:
	var t := l.atr(l.text) if l.can_auto_translate() else l.text
	var f: Font = l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	return f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, fs, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y

## toca um som do DZ ROYALE (assets/sfx/dzr/<nome>.ogg); sem o arquivo, nada
static func som(host: Node, nome: String, vol_db := 0.0) -> AudioStreamPlayer:
	var p := "res://assets/sfx/dzr/%s.ogg" % nome
	if host == null or not ResourceLoader.exists(p):
		return null
	var a := AudioStreamPlayer.new()
	a.stream = load(p)
	a.volume_db = vol_db
	var bus: StringName = load("res://scripts/som_ui.gd").BUS
	if AudioServer.get_bus_index(bus) >= 0:
		a.bus = bus
	host.add_child(a)
	a.play()
	a.finished.connect(a.queue_free)
	return a

# ---------------- listas, filtros e datas ----------------
## lista que rola com o dedo: devolve a VBoxContainer onde as linhas entram (largura fixa w - 14)
static func rolagem(pai: Control, pos: Vector2, tam: Vector2, sep := 8) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.position = pos
	sc.size = tam
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pai.add_child(sc)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(tam.x - 14.0, 0)
	v.add_theme_constant_override("separation", sep)
	sc.add_child(v)
	_sombra_baixo(pai, sc, pos, tam)
	return v

## grade que rola (itens de tamanho fixo): devolve a GridContainer
## margem: espaço em volta da grade (esquerda, cima e baixo) para o brilho dos quadros não ser cortado na borda
static func grade(pai: Control, pos: Vector2, tam: Vector2, colunas: int, sep := 10, margem := 0) -> GridContainer:
	var sc := ScrollContainer.new()
	sc.position = pos
	sc.size = tam
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pai.add_child(sc)
	var g := GridContainer.new()
	g.columns = maxi(1, colunas)
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	if margem > 0:
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", margem)
		m.add_theme_constant_override("margin_top", margem)
		m.add_theme_constant_override("margin_bottom", margem)
		m.add_theme_constant_override("margin_right", 0)
		m.mouse_filter = g.mouse_filter
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(m)
		m.add_child(g)
	else:
		sc.add_child(g)
	_sombra_baixo(pai, sc, pos, tam)
	return g

## sombra no pé da lista enquanto ainda tem coisa para rolar (some no fim e quando tudo cabe)
static func _sombra_baixo(pai: Control, sc: ScrollContainer, pos: Vector2, tam: Vector2) -> void:
	var f := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.03, 0.03, 0.05, 0.0))
	gr.set_color(1, Color(0.03, 0.03, 0.05, 0.88))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 32
	f.texture = gt
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.position = pos + Vector2(0, tam.y - 30.0)
	f.size = Vector2(tam.x - 14.0, 30)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.visible = false
	pai.add_child(f)
	var vb := sc.get_v_scroll_bar()
	var upd := func():
		if is_instance_valid(f) and is_instance_valid(vb):
			f.visible = vb.max_value - vb.page > 2.0 and vb.value < vb.max_value - vb.page - 2.0
	vb.changed.connect(upd)
	vb.value_changed.connect(func(_v): upd.call())

## botãozinho de filtro (ligado = violeta com borda dourada); devolve o Panel
static func chip(pai: Control, pos: Vector2, tam: Vector2, texto: String, on: bool, cb: Callable, traduz := true) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(tam.y * 0.5))
	if on:
		sb.bg_color = Color("7a14c4")
		sb.border_color = OURO_CLARO
		sb.set_border_width_all(2)
	else:
		sb.bg_color = Color(1, 1, 1, 0.05)
		sb.border_color = Color(1, 1, 1, 0.16)
		sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	pai.add_child(p)
	var l := DZUI.label(p, "", Vector2.ZERO, int(tam.y * 0.42), Color.WHITE if on else Color(1, 1, 1, 0.75), false, true)
	if not traduz:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.size = tam
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = texto
	DZUI.cabe(l, tam.x - 12.0, 0.6)
	DZUI.hit(p, cb, "aba")
	return p

## chave liga/desliga: texto à esquerda e a chavinha à direita (ligada = trilho roxo com a bolinha dourada)
static func chave(pai: Control, pos: Vector2, tam: Vector2, texto: String, on: bool, cb: Callable) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(tam.y * 0.5))
	if on:
		sb.bg_color = Color(0.3, 0.06, 0.48, 0.92)
		sb.border_color = OURO_CLARO
		sb.set_border_width_all(2)
	else:
		sb.bg_color = Color(1, 1, 1, 0.05)
		sb.border_color = Color(1, 1, 1, 0.16)
		sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	pai.add_child(p)
	var kh := roundf(tam.y * 0.56)
	var kw := roundf(kh * 1.85)
	var trilho := DZUI.panel(p, Vector2(tam.x - kw - 12.0, roundf((tam.y - kh) * 0.5)), Vector2(kw, kh),
		ROXO if on else Color(0.24, 0.24, 0.3), int(kh * 0.5), Color(1, 1, 1, 0.3) if on else Color(1, 1, 1, 0.12))
	trilho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := kh - 6.0
	var bola := DZUI.panel(trilho, Vector2(kw - bs - 3.0 if on else 3.0, 3), Vector2(bs, bs), OURO_CLARO if on else Color(0.72, 0.73, 0.78),
		int(bs * 0.5), Color(0, 0, 0, 0))
	bola.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lw := tam.x - kw - 34.0
	var l := DZUI.label(p, "", Vector2(16, 0), int(tam.y * 0.4), Color.WHITE if on else Color(1, 1, 1, 0.8), false, true)
	l.size = Vector2(lw, tam.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = texto
	DZUI.cabe(l, lw, 0.6)
	DZUI.hit(p, cb, "aba")
	return p

## largura que um chip precisa para o texto (traduzido)
static func chip_w(texto: String, h := 40.0, minimo := 90.0) -> float:
	var f: Font = Game.font_body
	return maxf(minimo, f.get_string_size(Game.t(texto), HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.42)).x + 34.0)

## data e hora curtas no fuso do celular ("27/12/2026 18:40")
static func data_hora(t: int) -> String:
	if t <= 0:
		return "—"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(t + bias)
	return "%02d/%02d/%d %02d:%02d" % [int(d.day), int(d.month), int(d.year), int(d.hour), int(d.minute)]

## título de uma parte da aba (barrinha violeta + texto)
static func titulo(pai: Control, texto: String, pos: Vector2, w: float, fs := 22) -> Label:
	var bar := DZUI.panel(pai, pos + Vector2(0, 4), Vector2(4, fs + 2.0), VIOLETA, 2, Color(0, 0, 0, 0))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := DZUI.label(pai, texto, pos + Vector2(14, 0), fs, Color.WHITE, true)
	DZUI.cabe(l, w - 14.0)
	return l
