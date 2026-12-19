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
extends Control

const URL := "https://github.com/marcosantoniosoaresvalentin-bit/deadzone/releases/download/godot-teste/"
const VFILE := "godot-version.json"
const DIR := "user://update"
const NEXT := "res://scenes/Start.tscn"
const YEL := Color("ffc933")
const SELO_V := 1       # versão do selo do installed.json: só muda junto com um APK base novo

var apk_build := 0      # versão que veio no APK
var cur_build := 0      # versão em uso (APK + atualização instalada)
var remote := {}
var base_url := URL
var status: Label
var info: Label
var hint: Label
var bar: Panel
var track: Panel
var http: HTTPRequest
var _phase := "check"
var _wait := 0.0
var _vw := 1280.0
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
	_vw = get_viewport().get_visible_rect().size.x
	var vh := get_viewport().get_visible_rect().size.y
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/load0.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var gr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.8))
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	gr.texture = gt
	gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gr.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	gr.offset_top = -190
	add_child(gr)
	var anton: FontFile = load("res://assets/fonts/Anton-Regular.ttf")
	var title := FontVariation.new()
	title.base_font = anton
	title.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)
	var bold := FontVariation.new()
	bold.base_font = load("res://assets/fonts/Roboto.ttf")
	bold.variation_opentype = {"wght": 800}
	var lg := HBoxContainer.new()
	lg.position = Vector2(40, vh - 128)
	lg.add_theme_constant_override("separation", 2)
	add_child(lg)
	for part in [["DEAD", Color.WHITE], ["ZONE", YEL]]:
		var l := Label.new()
		l.text = part[0]
		l.add_theme_font_override("font", title)
		l.add_theme_font_size_override("font_size", 46)
		l.add_theme_color_override("font_color", part[1])
		lg.add_child(l)
	status = _label(bold, 17, Color.WHITE, Vector2(_vw * 0.4, vh - 92), Vector2(_vw * 0.6 - 40, 26))
	info = _label(bold, 15, Color(1, 1, 1, 0.85), Vector2(_vw * 0.4, vh - 64), Vector2(_vw * 0.6 - 40, 24))
	hint = _label(bold, 13, Color(1, 1, 1, 0.6), Vector2(_vw * 0.4, vh - 38), Vector2(_vw * 0.6 - 40, 22))
	track = Panel.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(1, 1, 1, 0.15)
	track.add_theme_stylebox_override("panel", ts)
	track.position = Vector2(0, vh - 6)
	track.size = Vector2(_vw, 6)
	add_child(track)
	bar = Panel.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = YEL
	bar.add_theme_stylebox_override("panel", bs)
	bar.size = Vector2(0, 6)
	track.add_child(bar)
	status.text = _t("VERIFICANDO ATUALIZAÇÃO")

func _label(font: Font, size: int, col: Color, pos: Vector2, sz: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.position = pos
	l.size = sz
	add_child(l)
	return l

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
		status.text = _t("JOGO ATUALIZADO")
		info.text = _t("Versão ") + str(d.get("name", "")) if rb == cur_build else ""
		_go(0.3)
		return
	if int(d.get("base", 0)) > apk_build:
		# a mudança é grande demais para um pacote: precisa do aplicativo novo
		status.text = _t("NOVA VERSÃO DO APLICATIVO")
		info.text = _t("Instale o APK novo do Deadzone para receber a versão ") + str(d.get("name", ""))
		_go(4.0)
		return
	_start_download()

func _offline() -> void:
	_ligar_instalado()      # sem resposta do servidor: vale a instalada (conferida no celular)
	status.text = _t("SEM CONEXÃO")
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
	status.text = _t("BAIXANDO ATUALIZAÇÃO")
	hint.text = _t("Pode sair do jogo: o download continua em segundo plano")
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
	status.text = _t("INSTALANDO ATUALIZAÇÃO")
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
		status.text = _t("ARQUIVO COM ERRO")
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
	bar.size.x = _vw
	status.text = _t("ATUALIZADO")
	info.text = _t("Versão ") + str(remote.get("name", ""))
	_go(0.6)

# ---------------- a cada quadro ----------------
func _process(dt: float) -> void:
	match _phase:
		"download":
			_mx.lock()
			var g := _got
			var st := _state
			_mx.unlock()
			if _total > 0:
				bar.size.x = _vw * clampf(float(g) / _total, 0.0, 1.0)
				_spd_t += dt
				if _spd_t >= 1.0:
					_spd = lerpf(_spd, (g - _spd_got) / _spd_t, 0.5) if _spd > 0.0 else (g - _spd_got) / _spd_t
					_spd_got = g
					_spd_t = 0.0
				var s := _t("%s de %s  ·  %d%%") % [_mb(g), _mb(_total), int(100.0 * g / _total)]
				if _spd > 1.0:
					s += "  ·  " + _mb(int(_spd)) + "/s"
				info.text = s
			if st == "ok":
				_th.wait_to_finish()
				_install()
			elif st.begins_with("err"):
				_th.wait_to_finish()
				status.text = _t("CONEXÃO PERDIDA")
				info.text = _t("Tentando de novo...")
				_phase = "recheck"      # pode ter saído versão nova enquanto baixava
				_wait = 3.0
		"recheck":
			_wait -= dt
			if _wait <= 0.0:
				_check()
		"go":
			_wait -= dt
			if _wait <= 0.0:
				_phase = "done"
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
