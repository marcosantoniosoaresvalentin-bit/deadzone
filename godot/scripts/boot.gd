## TELA DE ABERTURA + ATUALIZAÇÃO (fica no APK; as atualizações não trocam este arquivo).
##  1) liga o pacote de atualização que já foi baixado antes (se houver);
##  2) pergunta ao servidor se existe versão nova (godot-version.json);
##  3) se existir, baixa SÓ o que mudou (um pacote .pck), mostrando "X MB de Y MB". O download roda numa
##     linha separada do jogo: dá para sair do jogo (botão de início) que ele continua baixando; se a internet
##     cair ou o celular fechar o jogo, continua de onde parou na próxima vez;
##  4) confere o arquivo, instala e abre o carregamento do jogo (Start).
## Anti-trapaça: a atualização instalada só entra no jogo depois de conferida (selo do installed.json + sha256 do
## pacote, e o sha256 do servidor quando é a mesma versão). Ver _conferir_instalado().
## Não usa nada do jogo (Game, DZUI...): esses arquivos só podem ser carregados depois da instalação.
## VISUAL: o mesmo do carregamento do jogo (carga_ui.gd, que esta tela não pode carregar: as medidas e cores estão
## repetidas aqui). Começa igual à imagem de abertura do Android (assets/splash.png: a arte com o logo grande no meio,
## feita por tools/gen_abertura.py); o logo desce para o canto de baixo e a interface aparece (cantos com listras,
## estado em cima da barra vermelha inclinada, porcentagem quando baixa). No fim a tela fica igual ao começo do
## carregamento (start.gd), que continua dali sem piscar.
extends Control

const URL := "https://github.com/marcosantoniosoaresvalentin-bit/deadzone/releases/download/godot-teste/"
const VFILE := "godot-version.json"
const DIR := "user://update"
const NEXT := "res://scenes/Start.tscn"
const SELO_V := 1       # versão do selo do installed.json: só muda junto com um APK base novo

const ARTE := "res://assets/ui/load0.jpg"                  # a arte do carregamento (cobrindo a tela)
const LOGO := "res://assets/ui/logo.png"                   # o logo do carregamento do jogo (canto de baixo)
const LOGO_GRANDE := "res://assets/ui/logo_abertura.png"   # o mesmo logo em tamanho grande (o do meio da abertura)
## a imagem de abertura é a ARTE com uma sombra oval e o LOGO_GRANDE no meio, nestes lugares (pixels da arte,
## 1920x864; os MESMOS números de tools/gen_abertura.py) e mostrada cobrindo a tela (boot_splash/stretch_mode=4)
const AB_LOGO := Rect2(576, 249, 768, 228)
const AB_SOMBRA_C := Vector2(960, 363)
const AB_SOMBRA_R := Vector2(660, 250)
const AB_SOMBRA := [[0.0, 0.46], [0.4, 0.38], [0.72, 0.16], [1.0, 0.0]]   # (distância 0..1 do centro, opacidade)
const INTRO_ESPERA := 0.2      # s parada igual à imagem de abertura
const INTRO := 0.8             # s do logo descendo para o canto (a interface aparece junto)
# carga_ui.gd: logo, cores e inclinação da barra
const LOGO_H := 96.0
const RED := Color(0.93, 0.07, 0.11)
const RED_ESC := Color(0.62, 0.03, 0.07)
const TINTA := Color(0.012, 0.012, 0.018, 0.9)
const BORDA := Color(0.8, 0.81, 0.83, 0.9)
const ERRO := Color(1, 0.35, 0.3)
const INCL := 13.0

var apk_build := 0      # versão que veio no APK
var cur_build := 0      # versão em uso (APK + atualização instalada)
var remote := {}
var base_url := URL
var status: Label       # estado em cima da barra (VERIFICANDO ATUALIZAÇÃO...)
var pc: Label           # porcentagem ao lado da barra (só baixando e instalando)
var info: Label         # à direita em cima da barra (MB baixados, versão)
var hint: Label         # embaixo da barra
var http: HTTPRequest
var _phase := "check"
var _wait := 0.0
var _arte: Texture2D
var _logo_g: Texture2D
var _logo_p: Texture2D
var _sombra: GradientTexture2D
var _v := 0.0           # barra (0..1)
var _st := ""           # estado já traduzido (sem os pontinhos)
var _pontos := false
var _np := -1           # pontinhos mostrados (0..3)
var _tt := 0.0          # s desde o começo (descida do logo, pontinhos e brilho da barra)
# barra (em _arruma): x0 = ponta de baixo à esquerda, x1 = ponta de cima à direita
var x0 := 64.0
var x1 := 1146.0
var y0 := 644.0
var y1 := 660.0
# download (linha separada)
var _th: Thread
var _mx := Mutex.new()
var _got := 0
var _total := 0
var _state := ""        # "run", "ok", "err:..."
var _stop := false
var _spd := 0.0
var _spd_got := 0
var _spd_t := 0.0
var _lg := {}           # textos desta tela na língua do jogador (vazio = português)
var _dec := ","         # vírgula ou ponto nos MB
var _inst := {}         # atualização instalada e conferida, ainda não ligada: {build, file, sha256}
var _inst_ligado := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # os textos já saem traduzidos por _t()
	for a in _args():
		if a.begins_with("--update-url="):
			base_url = a.substr(13)
	_lingua()
	_ui()
	apk_build = _build_of("res://version.json")    # lido antes de ligar qualquer pacote: é o do APK
	cur_build = apk_build
	DirAccess.make_dir_recursive_absolute(DIR)
	_conferir_instalado()
	if _args().has("--no-update"):
		_ligar_instalado()
		_go(0.0)
		return
	_check()

# ---------------- tela ----------------
func _ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS     # o logo diminuindo sem serrilhar
	_arte = load(ARTE)
	_logo_g = load(LOGO_GRANDE)
	_logo_p = load(LOGO)
	# sombra oval atrás do logo grande (preto com a opacidade de AB_SOMBRA pela distância ao centro)
	var g := Gradient.new()
	var ofs := PackedFloat32Array()
	var cores := PackedColorArray()
	for p in AB_SOMBRA:
		ofs.append(p[0])
		cores.append(Color(0, 0, 0, p[1]))
	g.offsets = ofs
	g.colors = cores
	_sombra = GradientTexture2D.new()
	_sombra.gradient = g
	_sombra.fill = GradientTexture2D.FILL_RADIAL
	_sombra.fill_from = Vector2(0.5, 0.5)
	_sombra.fill_to = Vector2(1.0, 0.5)
	_sombra.width = 256
	_sombra.height = 256
	var anton: Font = load("res://assets/fonts/Anton-Regular.ttf")    # a do CARREGANDO do jogo
	var bold := FontVariation.new()
	bold.base_font = load("res://assets/fonts/Roboto.ttf")
	bold.variation_opentype = {"wght": 800}
	var med := FontVariation.new()
	med.base_font = bold.base_font
	med.variation_opentype = {"wght": 500}
	if anton.fallbacks.is_empty():
		var fb: Array[Font] = [bold.base_font]
		anton.fallbacks = fb          # letras que a Anton não tem (russo): Roboto, como em game.gd
	status = _label(anton, 30, Color.WHITE)
	status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	pc = _label(anton, 30, Color.WHITE)
	pc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.visible = false
	info = _label(bold, 15, Color(0.93, 0.94, 0.96))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint = _label(med, 15, Color(1, 1, 1, 0.86))
	resized.connect(_arruma)
	_arruma()
	_estado("VERIFICANDO ATUALIZAÇÃO", true)

func _label(font: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.modulate.a = 0.0          # aparecem com o logo descendo
	add_child(l)
	return l

func _vs() -> Vector2:
	return size if size.x > 1.0 else get_viewport().get_visible_rect().size

## lugares da barra e dos textos (os de carga_ui.gd)
func _arruma() -> void:
	var vs := _vs()
	x0 = 64.0
	x1 = vs.x - 134.0
	y1 = vs.y - 60.0
	y0 = y1 - 16.0
	status.position = Vector2(x0 + 2.0, y0 - 50.0)
	status.size = Vector2(minf(560.0, x1 - x0), 46.0)
	pc.position = Vector2(x1 + 12.0, (y0 + y1) * 0.5 - 24.0)
	pc.size = Vector2(100.0, 48.0)
	var wi := maxf(160.0, x1 - x0 - 280.0)
	info.position = Vector2(x1 - wi, y0 - 30.0)
	info.size = Vector2(wi, 24.0)
	hint.position = Vector2(x0, y1 + 12.0)
	hint.size = Vector2(maxf(200.0, vs.x - x0 - 360.0), 24.0)
	queue_redraw()

## estado em cima da barra (chave de tradução), com os pontinhos andando e a cor (ERRO: sem conexão...)
func _estado(chave: String, pontos := false, cor := Color.WHITE) -> void:
	_st = _t(chave)
	_pontos = pontos
	_np = -1
	status.add_theme_color_override("font_color", cor)
	_pontinhos()

func _pontinhos() -> void:
	var n := (int(_tt / 0.38) % 4) if _pontos else 0
	if n == _np:
		return
	_np = n
	status.text = _st + ".".repeat(n)

## barra e porcentagem (baixando e instalando)
func _valor(x: float) -> void:
	_v = clampf(x, 0.0, 1.0)
	pc.visible = true
	pc.text = "%d%%" % int(_v * 100.0)

## 0 = igual à imagem de abertura, 1 = logo no canto e a interface do carregamento inteira (suave nas pontas)
func _intro() -> float:
	var k := clampf((_tt - INTRO_ESPERA) / INTRO, 0.0, 1.0)
	return 4.0 * k * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 3.0) * 0.5

## logo no carregamento do jogo (carga_ui.gd): embaixo à esquerda, em cima do texto do estado
func _logo_fim(vs: Vector2) -> Rect2:
	var ts := _logo_p.get_size()
	return Rect2(Vector2(x0 - 4.0, vs.y - 136.0 - LOGO_H), Vector2(LOGO_H * ts.x / maxf(1.0, ts.y), LOGO_H))

func _draw() -> void:
	var vs := _vs()
	# a arte cobrindo a tela (como a imagem de abertura e o carregamento do jogo)
	var ta := _arte.get_size()
	var s := maxf(vs.x / ta.x, vs.y / ta.y)
	var o := (vs - ta * s) * 0.5
	draw_texture_rect(_arte, Rect2(o, ta * s), false)
	var e := _intro()
	if e < 1.0:
		var r := AB_SOMBRA_R * s
		draw_texture_rect(_sombra, Rect2(o + AB_SOMBRA_C * s - r, r * 2.0), false, Color(1, 1, 1, 1.0 - e))
	if e > 0.0:
		# escurece embaixo (texto e barra legíveis), cantos e barra: aparecem junto com a descida do logo
		var gy := vs.y - 210.0
		var cl := Color(0, 0, 0, 0)
		var ce := Color(0, 0, 0, 0.72 * e)
		draw_polygon(PackedVector2Array([Vector2(0, gy), Vector2(vs.x, gy), Vector2(vs.x, vs.y), Vector2(0, vs.y)]),
			PackedColorArray([cl, cl, ce, ce]))
		_canto_cima(e)
		_canto_baixo(vs.x, vs.y, e)
		_barra(e)
	# logo: do meio (como na imagem de abertura) para o canto de baixo; no fim o pequeno (o do carregamento) por cima
	var ra := Rect2(o + AB_LOGO.position * s, AB_LOGO.size * s)
	var rb := _logo_fim(vs)
	var rl := Rect2(ra.position.lerp(rb.position, e), ra.size.lerp(rb.size, e))
	if e < 1.0:
		draw_texture_rect(_logo_g, rl, false)
	if e > 0.75:
		draw_texture_rect(_logo_p, rl, false, Color(1, 1, 1, (e - 0.75) / 0.25))

static func _c(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)

## polígono com a borda lisa (sozinho ele fica serrilhado nas partes inclinadas)
func _poli(p: Array, col: Color) -> void:
	var pts := PackedVector2Array(p)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.0, true)

func _canto_cima(a: float) -> void:
	_poli([Vector2(0, 0), Vector2(262, 0), Vector2(240, 20), Vector2(0, 20)], _c(TINTA, a))
	draw_polyline(PackedVector2Array([Vector2(112, 20), Vector2(240, 20), Vector2(262, 0)]), _c(RED, a), 2.5, true)
	draw_line(Vector2(158, 26), Vector2(228, 26), _c(Color(RED, 0.55), a), 1.5, true)
	_poli([Vector2(0, 23), Vector2(152, 23), Vector2(126, 56), Vector2(0, 56)], _c(TINTA, a))
	draw_polyline(PackedVector2Array([Vector2(0, 56), Vector2(126, 56), Vector2(152, 23)]), _c(RED, a), 2.5, true)
	_poli([Vector2(0, 31), Vector2(42, 31), Vector2(29, 48), Vector2(0, 48)], _c(RED_ESC, a))
	for i in 3:
		var x := 48.0 + 24.0 * i
		_poli([Vector2(x, 31), Vector2(x + 16, 31), Vector2(x + 3, 48), Vector2(x - 13, 48)], _c(RED, a))

func _canto_baixo(r: float, b: float, a: float) -> void:
	_poli([Vector2(r - 300, b - 22), Vector2(r, b - 22), Vector2(r, b), Vector2(r - 322, b)], _c(TINTA, a))
	draw_polyline(PackedVector2Array([Vector2(r - 322, b), Vector2(r - 300, b - 22), Vector2(r, b - 22)]), _c(RED, a), 2.5, true)
	draw_line(Vector2(r - 262, b - 28), Vector2(r - 130, b - 28), _c(Color(RED, 0.5), a), 1.5, true)
	_poli([Vector2(r - 74, b - 58), Vector2(r, b - 58), Vector2(r, b - 24), Vector2(r - 100, b - 24)], _c(TINTA, a))
	draw_polyline(PackedVector2Array([Vector2(r - 100, b - 24), Vector2(r - 74, b - 58), Vector2(r, b - 58)]), _c(RED, a), 2.5, true)
	for i in 4:
		var x := r - 64.0 + 22.0 * i
		_poli([Vector2(x, b - 52), Vector2(x + 13, b - 52), Vector2(x - 4, b - 30), Vector2(x - 17, b - 30)], _c(RED, a))

## x na linha inclinada "/" que passa em xb embaixo da barra (y1)
func _xi(xb: float, y: float) -> float:
	return xb + INCL * (y1 - y) / (y1 - y0)

func _faixa(xa: float, xb: float, a: float, b: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(_xi(xa, a), a), Vector2(_xi(xb, a), a), Vector2(_xi(xb, b), b), Vector2(_xi(xa, b), b)])

func _barra(al: float) -> void:
	# trilho preto com borda clara
	var tri := _faixa(x0, x1 - INCL, y0, y1)
	draw_colored_polygon(tri, Color(0, 0, 0, 0.82 * al))
	var bt := tri.duplicate()
	bt.append(tri[0])
	draw_polyline(bt, _c(BORDA, al), 1.6, true)
	if _v <= 0.002:
		return
	# preenchimento vermelho (mais claro em cima)
	var a := y0 + 3.0
	var b := y1 - 3.0
	var xl := x0 + 4.0
	var xr := xl + (x1 - INCL - 4.0 - xl) * _v
	var f := _faixa(xl, xr, a, b)
	var cc := _c(Color(1.0, 0.2, 0.22), al)
	var cb := _c(Color(0.8, 0.02, 0.07), al)
	draw_polygon(f, PackedColorArray([cc, cc, cb, cb]))
	draw_line(f[3], f[0], cc.lerp(cb, 0.5), 1.0, true)
	draw_line(Vector2(f[0].x + 1.0, a + 1.2), Vector2(f[1].x - 1.0, a + 1.2), Color(1, 0.62, 0.62, 0.55 * al), 1.2, true)
	# brilho passando da esquerda para a direita
	var p := fmod(_tt, 1.9) / 1.9
	var cx := lerpf(xl - 60.0, xr + 60.0, p)
	for q in Geometry2D.intersect_polygons(_faixa(cx - 45.0, cx + 45.0, a, b), f):
		draw_colored_polygon(q, Color(1, 0.86, 0.86, 0.12 * al))
	for q in Geometry2D.intersect_polygons(_faixa(cx - 12.0, cx + 12.0, a, b), f):
		draw_colored_polygon(q, Color(1, 0.9, 0.9, 0.2 * al))
	# ponta acesa
	draw_line(f[1], f[2], Color(1, 0.8, 0.8, 0.95 * al), 2.0, true)

func _mb(b: int) -> String:
	return ("%.1f MB" % (b / 1048576.0)).replace(".", _dec)

## língua desta tela, escolhida como em scripts/lang.gd (--lang=, a das Configurações, a do celular; língua que o
## jogo não tem = inglês). Não carrega nada do jogo: lê o save e o res://lang/<código>.json direto.
func _lingua() -> void:
	var code := ""
	var save := "user://perfil.json"
	for a in _args():
		if a.begins_with("--lang=") and _tem(a.substr(7)):
			code = a.substr(7)
		elif a.begins_with("--perfil="):
			save = "user://perfil_" + a.substr(9) + ".json"
	if code == "":
		var sv = _json(save)
		if sv is Dictionary and sv.get("settings") is Dictionary and _tem(String(sv.settings.get("lang", ""))):
			code = String(sv.settings.lang)
	if code == "":
		code = OS.get_locale_language()
		if code == "in":
			code = "id"
		if not _tem(code):
			code = "en"
	if code == "pt":
		return
	var d = _json("res://lang/%s.json" % code)
	if d is Dictionary:
		_lg = d
		_dec = "." if code == "en" else ","

func _tem(code: String) -> bool:
	return code == "pt" or (code.length() == 2 and FileAccess.file_exists("res://lang/%s.json" % code))

func _t(s: String) -> String:
	return String(_lg.get(s, s))

# ---------------- versões ----------------
func _json(path: String):
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _build_of(path: String) -> int:
	var d = _json(path)
	return int(d.get("build", 0)) if d is Dictionary else 0

## a atualização baixada antes (anti-trapaça): só entra no jogo depois de conferir o selo do installed.json (só este
## arquivo, que vem no APK, sabe fazer) e o sha256 do pacote. Selo errado ou faltando = alguém mexeu de propósito =
## banido (guarda.gd lê a marca "dz_pacote"). Pacote diferente com o selo certo: trocado por outro pacote inteiro de
## outro tamanho = banido; senão pode ser arquivo estragado (o celular desligou no meio): só apaga e baixa de novo.
## Apaga também os pacotes velhos ou que o APK já tem.
func _conferir_instalado() -> void:
	var st = _json(DIR + "/installed.json")
	var keep := ""
	if st is Dictionary and int(st.get("build", 0)) > apk_build and FileAccess.file_exists(DIR + "/" + str(st.get("file", ""))):
		var arq := DIR + "/" + str(st.get("file", ""))
		if str(st.get("sig", "")) != _selo(st):
			_estragado("installed.json alterado (build %d)" % int(st.build), true)
		elif FileAccess.get_sha256(arq) != str(st.get("sha256", "")):
			var tam := _tam(arq)
			if int(st.get("size", -1)) > 0 and tam > 0 and tam != int(st.size) and pck_inteiro(arq):
				_estragado("pacote da atualização trocado por outro (build %d, %d bytes; o baixado tinha %d)" % [int(st.build), tam, int(st.size)], true)
			else:
				_estragado("pacote da atualização diferente do baixado (build %d)" % int(st.build), false)
		else:
			keep = str(st.file)
			_inst = {"build": int(st.build), "file": keep, "sha256": str(st.sha256)}
	elif st is Dictionary:
		DirAccess.remove_absolute(DIR + "/installed.json")   # o APK instalado já é mais novo
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with("game_") and f.ends_with(".pck") and f != keep:
			DirAccess.remove_absolute(DIR + "/" + f)

## a atualização conferida entra no jogo (uma vez só)
func _ligar_instalado() -> void:
	if _inst.is_empty() or _inst_ligado:
		return
	_inst_ligado = true
	if ProjectSettings.load_resource_pack(DIR + "/" + str(_inst.file)):
		cur_build = int(_inst.build)

## com a resposta do servidor: a instalada é desta versão mas não é o arquivo do servidor = não entra (baixa de novo).
## Se o servidor tem uma mais nova para baixar, a instalada nem entra (o pacote novo já leva tudo o que mudou desde o
## APK); ela só entra se não der para baixar (sem internet no meio, precisa do APK novo).
func _conferir_servidor(d: Dictionary) -> void:
	if _inst_ligado or _inst.is_empty():
		return
	var rb := int(d.get("build", 0))
	var sha := str(d.get("sha256", ""))
	if rb == int(_inst.build) and sha != "" and sha != str(_inst.sha256):
		DirAccess.remove_absolute(DIR + "/" + str(_inst.file))
		_estragado("pacote da atualização diferente do servidor (build %d)" % rb, false)
		return
	if not (rb > int(_inst.build) and str(d.get("file", "")) != "" and int(d.get("base", 0)) <= apk_build):
		_ligar_instalado()

## a atualização instalada não passou: apaga (o jogo baixa de novo). ban = alguém mexeu de propósito (guarda.gd bane)
func _estragado(x: String, ban: bool) -> void:
	DirAccess.remove_absolute(DIR + "/installed.json")
	_inst = {}
	print("[anti-trapaça] ", x)
	Engine.set_meta("dz_pacote" if ban else "dz_pacote_marca", x)

## selo do installed.json (HMAC-SHA256 da versão, do arquivo, do sha256 e do tamanho)
static func _selo(st: Dictionary) -> String:
	var txt := "%d|%s|%s|%d" % [int(st.get("build", 0)), str(st.get("file", "")), str(st.get("sha256", "")), int(st.get("size", -1))]
	var k := ("dz-pacote|%d|" % SELO_V + "w3Tn" + "p8Qa" + "|vx").sha256_buffer()
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, k, txt.to_utf8_buffer()).hex_encode()

static func _tam(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else -1

## pacote .pck inteiro (formato 3/4 do Godot 4): cabeçalho certo, índice que termina no fim do arquivo e cada arquivo
## de dentro entre o cabeçalho e o índice (estragado quase nunca fica assim). A MESMA de baixar.gd (pck_inteiro):
## fica repetida aqui porque esta tela não carrega outros scripts antes de ligar a atualização
static func pck_inteiro(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var tam := f.get_length()
	if tam < 108 or f.get_32() != 0x43504447:
		return false
	var fmt := f.get_32()
	if fmt != 3 and fmt != 4:
		return false
	f.get_32()
	f.get_32()
	f.get_32()
	if f.get_32() & 1:
		return false
	var base := f.get_64()
	var dir := f.get_64()
	if base < 0 or base > tam or dir < 104 or dir + 4 > tam:
		return false
	f.seek(dir)
	var n := f.get_32()
	if n < 1 or n > 200000:
		return false
	for i in n:
		var sl := f.get_32()
		if sl < 1 or sl > 4096 or f.get_position() + sl + 36 > tam:
			return false
		f.seek(f.get_position() + sl)
		var ofs := f.get_64()
		var sz := f.get_64()
		f.seek(f.get_position() + 20)
		if ofs < 0 or sz < 0 or ofs > tam or sz > tam or base + ofs + sz > dir:
			return false
	return f.get_position() == tam

func _check() -> void:
	_phase = "check"
	if http:
		http.queue_free()
	http = HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	http.request_completed.connect(_on_version)
	if http.request(base_url + VFILE + "?t=%d" % Time.get_unix_time_from_system()) != OK:
		_offline()

func _on_version(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_offline()
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	if not (d is Dictionary):
		_ligar_instalado()
		_go(0.2)
		return
	remote = d
	_conferir_servidor(d)
	var rb := int(d.get("build", 0))
	if rb <= cur_build or str(d.get("file", "")) == "":
		_estado("JOGO ATUALIZADO")
		info.text = _t("Versão ") + str(d.get("name", "")) if rb == cur_build else ""
		_go(0.3)
		return
	if int(d.get("base", 0)) > apk_build:
		# a mudança é grande demais para um pacote: precisa do aplicativo novo
		_estado("NOVA VERSÃO DO APLICATIVO")
		info.text = _t("Instale o APK novo do Deadzone para receber a versão ") + str(d.get("name", ""))
		_go(4.0)
		return
	_start_download()

func _offline() -> void:
	_ligar_instalado()      # sem resposta do servidor: vale a instalada (conferida no celular)
	_estado("SEM CONEXÃO", false, ERRO)
	info.text = ""          # a tela de carregamento (start.gd) não deixa entrar sem internet
	_go(1.2)

func _go(delay: float) -> void:
	_phase = "go"
	_wait = delay

# ---------------- download ----------------
func _start_download() -> void:
	_phase = "download"
	var part := DIR + "/dl.part"
	var meta = _json(DIR + "/dl.json")
	if not (meta is Dictionary and int(meta.get("build", 0)) == int(remote.build) and str(meta.get("sha256", "")) == str(remote.get("sha256", ""))):
		DirAccess.remove_absolute(part)
		var f := FileAccess.open(DIR + "/dl.json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"build": int(remote.build), "sha256": str(remote.get("sha256", ""))}))
		f.close()
	var have := 0
	if FileAccess.file_exists(part):
		var pf := FileAccess.open(part, FileAccess.READ)
		have = pf.get_length()
		pf.close()
	_total = int(remote.get("size", 0))
	if _total > 0 and have > _total:
		DirAccess.remove_absolute(part)
		have = 0
	_got = have
	_spd_got = have
	_spd_t = 0.0
	_state = "run"
	_estado("BAIXANDO ATUALIZAÇÃO", true)
	hint.text = _t("Pode sair do jogo: o download continua em segundo plano")
	_valor(float(have) / _total if _total > 0 else 0.0)
	_th = Thread.new()
	_th.start(_download.bind(base_url + str(remote.file), part, have))

func _progress(got: int, st := "") -> void:
	_mx.lock()
	_got = got
	if st != "":
		_state = st
	_mx.unlock()

## roda fora da linha do jogo (continua mesmo com o jogo minimizado)
func _download(url: String, part: String, offset: int) -> void:
	var u := url
	for hop in 10:
		var p := _parse(u)
		var c := HTTPClient.new()
		c.read_chunk_size = 65536
		if c.connect_to_host(p.host, p.port, TLSOptions.client() if p.https else null) != OK:
			_progress(offset, "err:conexão")
			return
		var t0 := Time.get_ticks_msec()
		while c.get_status() == HTTPClient.STATUS_RESOLVING or c.get_status() == HTTPClient.STATUS_CONNECTING:
			c.poll()
			OS.delay_msec(20)
			if _stop:
				return
			if Time.get_ticks_msec() - t0 > 20000:
				_progress(offset, "err:sem resposta")
				return
		if c.get_status() != HTTPClient.STATUS_CONNECTED:
			_progress(offset, "err:conexão")
			return
		var hd := PackedStringArray(["User-Agent: Deadzone-Godot", "Accept: */*"])
		if offset > 0:
			hd.append("Range: bytes=%d-" % offset)
		if c.request(HTTPClient.METHOD_GET, p.path, hd) != OK:
			_progress(offset, "err:pedido")
			return
		while c.get_status() == HTTPClient.STATUS_REQUESTING:
			c.poll()
			OS.delay_msec(10)
			if _stop:
				return
		if not c.has_response():
			_progress(offset, "err:sem resposta")
			return
		var code := c.get_response_code()
		if code in [301, 302, 303, 307, 308]:
			var loc := _header(c.get_response_headers(), "location")
			c.close()
			if loc == "":
				_progress(offset, "err:endereço")
				return
			u = loc if loc.begins_with("http") else ("https://" + p.host + loc)
			continue
		if code == 416 and _total > 0 and offset >= _total:
			_progress(offset, "ok")        # já tinha baixado tudo
			return
		if code == 200:
			offset = 0                 # o servidor não continuou de onde parou: recomeça
		elif code != 206:
			_progress(offset, "err:servidor %d" % code)
			return
		var f := FileAccess.open(part, FileAccess.READ_WRITE if offset > 0 else FileAccess.WRITE)
		if f == null:
			_progress(offset, "err:arquivo")
			return
		f.seek_end()
		_progress(offset)
		var last := Time.get_ticks_msec()
		while c.get_status() == HTTPClient.STATUS_BODY:
			c.poll()
			var ch := c.read_response_body_chunk()
			if ch.is_empty():
				if Time.get_ticks_msec() - last > 25000:
					f.close()
					_progress(offset, "err:parou")
					return
				OS.delay_msec(5)
			else:
				f.store_buffer(ch)
				offset += ch.size()
				last = Time.get_ticks_msec()
				_progress(offset)
			if _stop:
				f.close()
				return
		f.close()
		if _total > 0 and offset < _total:
			_progress(offset, "err:incompleto")
			return
		_progress(offset, "ok")
		return
	_progress(offset, "err:endereço")

static func _parse(url: String) -> Dictionary:
	var https := url.begins_with("https://")
	var rest := url.substr(8 if https else 7)
	var s := rest.find("/")
	var hostport := rest if s < 0 else rest.substr(0, s)
	var path := "/" if s < 0 else rest.substr(s)
	var port := 443 if https else 80
	var c := hostport.find(":")
	if c >= 0:
		port = int(hostport.substr(c + 1))
		hostport = hostport.substr(0, c)
	return {"https": https, "host": hostport, "port": port, "path": path}

static func _header(h: PackedStringArray, name: String) -> String:
	for line in h:
		var i := line.find(":")
		if i > 0 and line.substr(0, i).strip_edges().to_lower() == name:
			return line.substr(i + 1).strip_edges()
	return ""

func _install() -> void:
	_phase = "install"
	_estado("INSTALANDO ATUALIZAÇÃO", true)
	info.text = ""
	hint.text = ""
	await get_tree().process_frame
	var part := DIR + "/dl.part"
	var want := str(remote.get("sha256", ""))
	var tem := FileAccess.get_sha256(part)
	if want != "" and tem != want:
		# arquivo estragado ou trocado no servidor no meio do download (saiu uma versão mais nova):
		# apaga e pergunta de novo qual é a versão atual antes de baixar outra vez
		DirAccess.remove_absolute(part)
		DirAccess.remove_absolute(DIR + "/dl.json")
		_estado("ARQUIVO COM ERRO", false, ERRO)
		info.text = _t("Baixando de novo")
		_phase = "recheck"
		_wait = 2.0
		return
	var fname := "game_%d.pck" % int(remote.build)
	DirAccess.remove_absolute(DIR + "/" + fname)
	DirAccess.rename_absolute(part, DIR + "/" + fname)
	var st := {"build": int(remote.build), "name": str(remote.get("name", "")), "file": fname, "sha256": tem,
		"size": _tam(DIR + "/" + fname)}
	st["sig"] = _selo(st)
	var f := FileAccess.open(DIR + "/installed.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(st))
	f.close()
	DirAccess.remove_absolute(DIR + "/dl.json")
	if ProjectSettings.load_resource_pack(DIR + "/" + fname):
		cur_build = int(remote.build)
	_valor(1.0)
	_estado("ATUALIZADO")
	info.text = _t("Versão ") + str(remote.get("name", ""))
	_go(0.6)

# ---------------- a cada quadro ----------------
func _process(dt: float) -> void:
	_tt += minf(dt, 0.05)       # um quadro demorado não pula a descida do logo
	var e := _intro()
	for l in [status, pc, info, hint]:
		l.modulate.a = e
	_pontinhos()
	queue_redraw()              # descida do logo, pontinhos e brilho da barra
	match _phase:
		"download":
			_mx.lock()
			var g := _got
			var st := _state
			_mx.unlock()
			if _total > 0:
				_valor(float(g) / _total)
				_spd_t += dt
				if _spd_t >= 1.0:
					_spd = lerpf(_spd, (g - _spd_got) / _spd_t, 0.5) if _spd > 0.0 else (g - _spd_got) / _spd_t
					_spd_got = g
					_spd_t = 0.0
				var s := _t("%s de %s") % [_mb(g), _mb(_total)]
				if _spd > 1.0:
					s += "  ·  " + _mb(int(_spd)) + "/s"
				info.text = s
			if st == "ok":
				_th.wait_to_finish()
				_install()
			elif st.begins_with("err"):
				_th.wait_to_finish()
				_estado("CONEXÃO PERDIDA", false, ERRO)
				info.text = _t("Tentando de novo...")
				_phase = "recheck"      # pode ter saído versão nova enquanto baixava
				_wait = 3.0
		"recheck":
			_wait -= dt
			if _wait <= 0.0:
				_check()
		"go":
			_wait -= dt
			if _wait <= 0.0 and e >= 1.0:       # o logo já chegou ao canto: a tela está igual ao começo do carregamento
				_phase = "done"
				get_tree().root.set_meta("dz_abertura", true)    # start.gd continua daqui sem entrar do preto
				get_tree().change_scene_to_file(NEXT)
	_test_tools()

func _exit_tree() -> void:
	_stop = true
	if _th and _th.is_started():
		_th.wait_to_finish()

# teste automático no computador (igual ao do jogo): --shot=arquivo.png --at=N
func _test_tools() -> void:
	for a in _args():
		if a.begins_with("--shot="):
			var at := 150
			for b in _args():
				if b.begins_with("--at="):
					at = int(b.substr(5))
			if Engine.get_process_frames() == at:
				get_viewport().get_texture().get_image().save_png(a.substr(7))
				get_tree().quit()

## opções de teste da linha de comando: só no computador (no celular qualquer aplicativo pode abrir o jogo com
## parâmetros, até um endereço de atualização falso). Igual a Game.args(), que esta tela não pode usar
static func _args() -> PackedStringArray:
	return OS.get_cmdline_user_args() if OS.has_feature("editor") else PackedStringArray()
