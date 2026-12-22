extends SceneTree
## Testes da voz da sala (scripts/voz.gd e scripts/voz_hud.gd). Quem roda tudo: $SP/sala/voz/roda.sh (broker local
## na porta 8892, dois Godots ao mesmo tempo, fotos com xvfb). Modos (depois de --):
##   --voz=unit   codec IMA ADPCM (SNR, tamanhos, pacote perdido, lixo), arquivos para conferir o codec com outra
##                implementação (--out=pasta), reamostragem para 8 kHz, caminho do barramento (filtro + captura no
##                barramento mudo e nada no alto-falante), detector de voz, mensagens ruins, mudos e CPU
##   --voz=b / --voz=a   (--rid=<id> --broker=ws://127.0.0.1:8892): A fala com injetar_pcm, B ouve. Fases com as
##                regras: sala de espera, mudo, som desligado e partida (lados, equipe/todos/ninguém)
##   --voz=foto   botões na tela com toques de verdade e fotos em --out=pasta (precisa de tela: xvfb-run)
## Saída: linhas "VOZT ..." e, no fim, "VOZT FIM <modo> ok=N falhas=M".

const VOZ := preload("res://scripts/voz.gd")
const HUDV := preload("res://scripts/voz_hud.gd")
const MQTT := preload("res://scripts/mqtt.gd")
const SR := 8000.0
const SEMENTE := 4200
const RMS_FALA := 0.08

## formantes (F1, F2, F3) de 5 vogais
const VOGAIS := [[730.0, 1090.0, 2440.0], [530.0, 1840.0, 2480.0], [270.0, 2290.0, 3010.0],
	[570.0, 840.0, 2410.0], [300.0, 870.0, 2240.0]]
## [duração em s, vogal ou -1 = pausa]: 3 palavras com pausas curtas, uma pausa longa (fecha a fala) e mais uma palavra
const PLANO := [[0.18, 0], [0.16, 1], [0.22, 2], [0.25, -1], [0.20, 3], [0.18, 4], [0.25, -1], [0.20, 0],
	[0.24, 2], [0.50, -1], [0.22, 1], [0.26, 3]]

## fases do teste em rede. a: o que A (quem fala) usa; b: o que B (quem ouve) usa; toca: B tem que tocar;
## zero: A não pode mandar nada. la/lb = lado de A/B (-1 = B não sabe o lado de A: vale o "l" do pacote)
const FASES := [
	{"nome": "espera", "a": {}, "b": {}, "toca": true},
	{"nome": "espera_mudo", "a": {}, "b": {"mudo": true}, "toca": false},
	{"nome": "espera_som_desligado", "a": {}, "b": {"som": false}, "toca": false},
	{"nome": "partida_lados_dif_A_equipe_B_todos", "a": {"part": true, "alvo": "equipe", "la": 0},
		"b": {"part": true, "de": "todos", "la": 0, "lb": 1}, "toca": false},
	{"nome": "partida_lados_dif_A_todos_B_todos", "a": {"part": true, "alvo": "todos", "la": 0},
		"b": {"part": true, "de": "todos", "la": 0, "lb": 1}, "toca": true},
	{"nome": "partida_lados_dif_A_todos_B_equipe", "a": {"part": true, "alvo": "todos", "la": 0},
		"b": {"part": true, "de": "equipe", "la": 0, "lb": 1}, "toca": false},
	{"nome": "partida_A_ninguem", "a": {"part": true, "alvo": "ninguem", "la": 0},
		"b": {"part": true, "de": "todos", "la": 0, "lb": 0}, "toca": false, "zero": true},
	{"nome": "partida_mesmo_lado_equipe", "a": {"part": true, "alvo": "equipe", "la": 1},
		"b": {"part": true, "de": "equipe", "la": 1, "lb": 1}, "toca": true},
	{"nome": "partida_B_som_de_ninguem", "a": {"part": true, "alvo": "equipe", "la": 1},
		"b": {"part": true, "de": "ninguem", "la": 1, "lb": 1}, "toca": false},
	{"nome": "partida_lado_pelo_pacote", "a": {"part": true, "alvo": "equipe", "la": 1},
		"b": {"part": true, "de": "equipe", "la": -1, "lb": 1}, "toca": true},
]

## voz.gd com espiões: guarda as amostras de 8 kHz (antes do passa-alta) e cada pacote montado
const ESPIA := """extends "res://scripts/voz.gd"
var coleta := PackedFloat32Array()
var coletar := false
var mandados: Array = []
func _amostras(s: PackedFloat32Array) -> void:
	if coletar:
		coleta.append_array(s)
	super(s)
func _mandar(n: int) -> void:
	if n > 0:
		var soma := 0.0
		for k in mini(n, _pend.size()):
			soma += _pend[k] * _pend[k]
		mandados.append([_pend_o, n, sqrt(soma / maxi(n, 1))])
	super(n)
"""

## HUD falso: só o tb/untb do hud.gd (registro dos toques)
const HUD_FALSO := """extends Control
var regs: Array = []
func tb(c: Control, opts: Dictionary) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	regs.append([c, opts])
func untb(c: Control) -> void:
	for i in range(regs.size() - 1, -1, -1):
		if regs[i][0] == c:
			regs.remove_at(i)
"""

var modo := ""
var out := ""
var rid := "0"
var oks := 0
var falhas := 0
var _espia_sc: GDScript = null

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--voz="):
			modo = a.substr(6)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--rid="):
			rid = a.substr(6)
		elif a.begins_with("--perfil=teste_"):
			DirAccess.remove_absolute("user://perfil_" + a.substr(9) + ".json")
	if out != "":
		if not out.ends_with("/"):
			out += "/"
		DirAccess.make_dir_recursive_absolute(out)
	create_timer(240.0).timeout.connect(func() -> void:
		print("VOZT FALHA tempo esgotado (", modo, ")")
		print("VOZT FIM %s ok=%d falhas=%d" % [modo, oks, falhas + 1])
		quit(2))
	match modo:
		"unit":
			_unit.call_deferred()
		"a":
			_a.call_deferred()
		"b":
			_b.call_deferred()
		"foto":
			_foto.call_deferred()
		_:
			print("VOZT FALHA modo desconhecido: ", modo)
			quit(2)

# ---------------------------------------------------------------- ajudas

func checa(ok: bool, txt: String) -> void:
	print("VOZT ", "ok     " if ok else "FALHA  ", txt)
	if ok:
		oks += 1
	else:
		falhas += 1

func info(txt: String) -> void:
	print("VOZT info   ", txt)

func _fim(m: String) -> void:
	print("VOZT FIM %s ok=%d falhas=%d" % [m, oks, falhas])
	quit(0 if falhas == 0 else 1)

func _espera(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await process_frame

func _espera_ate(cond: Callable, max_s: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		if Time.get_ticks_msec() - t0 > int(max_s * 1000.0):
			return false
		await process_frame
	return true

func _espia() -> Node:
	if _espia_sc == null:
		_espia_sc = GDScript.new()
		_espia_sc.source_code = ESPIA
		var err := _espia_sc.reload()
		if err != OK:
			print("VOZT FALHA espião não compilou: ", err)
	var e: Node = _espia_sc.new()
	e.call("_zerar_entrada")
	return e

static func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 1e-12)) / log(10.0)

static func _snr(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var s := 0.0
	var e := 0.0
	for i in mini(a.size(), b.size()):
		s += a[i] * a[i]
		var d := a[i] - b[i]
		e += d * d
	return 10.0 * log(s / maxf(e, 1e-20)) / log(10.0)

## amplitude de um tom (projeção em seno e cosseno) entre de e ate
static func _amp(x: PackedFloat32Array, de: int, ate: int, f: float, sr: float) -> float:
	var c := 0.0
	var s := 0.0
	for i in range(de, ate):
		var w := TAU * f * i / sr
		c += x[i] * cos(w)
		s += x[i] * sin(w)
	return 2.0 * sqrt(c * c + s * s) / maxf(float(ate - de), 1.0)

static func _rms(x: PackedFloat32Array, de: int, ate: int) -> float:
	var s := 0.0
	for i in range(de, ate):
		s += x[i] * x[i]
	return sqrt(s / maxf(float(ate - de), 1.0))

## mesmo passa-alta do voz.gd (tira o DC)
static func _hp(x: PackedFloat32Array) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	y.resize(x.size())
	var x1 := 0.0
	var y1 := 0.0
	for i in x.size():
		var v := x[i] - x1 + 0.94 * y1
		x1 = x[i]
		y1 = v
		y[i] = v
	return y

static func _quadros(x: PackedFloat32Array) -> PackedVector2Array:
	var fr := PackedVector2Array()
	fr.resize(x.size())
	for i in x.size():
		fr[i] = Vector2(x[i], x[i])
	return fr

## fala sintética a 8 kHz: pulsos da glote (fluxo -12 dB/oitava e radiação dos lábios +6 dB/oitava, como na voz
## de verdade) + 3 formantes por vogal, chiado de consoante no começo das sílabas, pausas e um chiado bem baixo de
## microfone. Mesma semente = mesma fala (A e B montam igual)
static func fala(semente: int, rms_alvo: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var total := 0
	for p in PLANO:
		total += int(float(p[0]) * SR)
	var x := PackedFloat32Array()
	x.resize(total)
	var sonoro := PackedByteArray()
	sonoro.resize(total)
	var st := PackedFloat64Array()
	st.resize(6)
	var co := _formantes(VOGAIS[0])
	var fase := 0.0
	var f0b := 100.0 + rng.randf() * 40.0
	var g1 := 0.0
	var g2 := 0.0
	var g2a := 0.0
	var t := 0
	for p in PLANO:
		var n := int(float(p[0]) * SR)
		var v := int(p[1])
		if v >= 0:
			co = _formantes(VOGAIS[v])
		for i in n:
			var src := 0.0
			if v >= 0:
				var env := minf(1.0, float(i) / 200.0) * minf(1.0, float(n - 1 - i) / 320.0)
				fase += (f0b + 20.0 * sin(TAU * 0.9 * t / SR) + rng.randf_range(-2.0, 2.0)) / SR
				if fase >= 1.0:
					fase -= 1.0
					src = 1.0
				g1 = 0.96 * g1 + src
				g2 = 0.96 * g2 + g1
				src = g2 - g2a
				g2a = g2
				src += rng.randf_range(-0.04, 0.04)
				if i < 240:
					src += rng.randf_range(-0.5, 0.5) * (1.0 - float(i) / 240.0)
				src *= env
				sonoro[t] = 1
			var y := 0.0
			for k in 3:
				var yy := co[k * 3] * st[k * 2] + co[k * 3 + 1] * st[k * 2 + 1] + co[k * 3 + 2] * src
				st[k * 2 + 1] = st[k * 2]
				st[k * 2] = yy
				y += yy
			x[t] = y
			t += 1
	var soma := 0.0
	var ns := 0
	for i in total:
		if sonoro[i] == 1:
			soma += x[i] * x[i]
			ns += 1
	var g := rms_alvo / sqrt(maxf(soma / maxi(ns, 1), 1e-12))
	for i in total:
		x[i] = clampf(x[i] * g + rng.randf_range(-0.0008, 0.0008), -0.95, 0.95)
	return x

static func _formantes(fs: Array) -> PackedFloat64Array:
	var co := PackedFloat64Array()
	for k in 3:
		var r := exp(-PI * (60.0 + 50.0 * k) / SR)
		var th := TAU * float(fs[k]) / SR
		co.append(2.0 * r * cos(th))
		co.append(-r * r)
		co.append((1.0 - r * r) * [1.0, 0.7, 0.45][k])
	return co

## trechos sonoros da fala: [[início, fim], ...] em amostras
static func sonoros() -> Array:
	var r: Array = []
	var t := 0
	for p in PLANO:
		var n := int(float(p[0]) * SR)
		if int(p[1]) >= 0:
			r.append([t, t + n])
		t += n
	return r

static func _ruido(rng: RandomNumberGenerator, n: int, sigma: float) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		x[i] = clampf(rng.randfn(0.0, sigma), -1.0, 1.0)
	return x

## passa-baixa de 4ª ordem (2 biquads Butterworth) para montar ruído de banda limitada
static func _filtra(x: PackedFloat32Array, fc: float, sr: float) -> PackedFloat32Array:
	var y := x.duplicate()
	for q: float in [0.5412, 1.3066]:
		var w := TAU * fc / sr
		var al := sin(w) / (2.0 * q)
		var c := cos(w)
		var a0 := 1.0 + al
		var b0 := (1.0 - c) * 0.5 / a0
		var b1 := (1.0 - c) / a0
		var a1 := -2.0 * c / a0
		var a2 := (1.0 - al) / a0
		var x1 := 0.0
		var x2 := 0.0
		var y1 := 0.0
		var y2 := 0.0
		for i in y.size():
			var v := y[i]
			var r := b0 * v + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2
			x2 = x1
			x1 = v
			y2 = y1
			y1 = r
			y[i] = r
	return y

# ---------------------------------------------------------------- unit

func _unit() -> void:
	info("driver de áudio=%s mix=%d entrada_de_audio=%s" % [AudioServer.get_driver_name(), int(AudioServer.get_mix_rate()),
		str(ProjectSettings.get_setting("audio/driver/enable_input", false))])
	_t_codec()
	_t_tamanhos_e_lixo()
	_t_referencia()
	_t_reamostrar()
	_t_injecao48k()
	_t_detector()
	_t_mensagens()
	_t_estado()
	_t_cpu()
	await _t_barramento()
	await _t_fila()
	_fim("unit")

## codifica em pacotes de 640 (estado contínuo, como no jogo); cada pacote é decodificado sozinho
static func _ida_volta(x: PackedFloat32Array, tam: Array) -> PackedFloat32Array:
	var est := [0, 0]
	var y := PackedFloat32Array()
	y.resize(x.size())
	var o := 0
	while o < x.size():
		var n := mini(640, x.size() - o)
		var pk := VOZ.codificar(x.slice(o, o + n), est)
		if pk.size() != 4 + ((n + 1) >> 1):
			tam[0] = false
		var d := VOZ.decodificar(pk)
		for k in n:
			y[o + k] = d[k].x
		o += n
	return y

func _t_codec() -> void:
	var n := 16000
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var s440 := PackedFloat32Array()
	var s1k := PackedFloat32Array()
	var var_ := PackedFloat32Array()
	var bra := PackedFloat32Array()
	var gau := PackedFloat32Array()
	s440.resize(n)
	s1k.resize(n)
	var_.resize(n)
	bra.resize(n)
	gau.resize(n)
	var fase := 0.0
	for i in n:
		var t := i / SR
		s440[i] = 0.5 * sin(TAU * 440.0 * t)
		s1k[i] = 0.05 * sin(TAU * 1000.0 * t)
		fase += TAU * (100.0 * pow(35.0, float(i) / n)) / SR        # varredura 100 → 3500 Hz
		var_[i] = 0.5 * sin(fase)
		bra[i] = rng.randf_range(-0.3, 0.3)
		gau[i] = clampf(rng.randfn(0.0, 0.15), -1.0, 1.0)
	var banda := _filtra(_ruido(rng, n, 0.15), 3400.0, SR)
	var rb := _rms(banda, 0, n)
	for i in n:
		banda[i] = clampf(banda[i] * 0.15 / maxf(rb, 1e-9), -1.0, 1.0)
	var fl := fala(SEMENTE, 0.1)
	var casos := [["seno 440 Hz (0,5)", s440, true], ["seno 1 kHz baixo (0,05)", s1k, true],
		["varredura 100-3500 Hz (0,5)", var_, true], ["ruído branco uniforme (±0,3)", bra, true],
		["ruído de banda 3,4 kHz (σ 0,15)", banda, true], ["fala sintética (rms 0,1)", fl, true],
		["ruído branco gaussiano banda cheia (σ 0,15)", gau, false]]
	for c in casos:
		var tam := [true]
		var x: PackedFloat32Array = c[1]
		var y := _ida_volta(x, tam)
		var snr := _snr(x, y)
		if bool(c[2]):
			checa(snr >= 15.0 and bool(tam[0]), "codec %s: SNR %.1f dB (mínimo 15), tamanho dos pacotes %s" % [c[0], snr,
				"certo" if tam[0] else "ERRADO"])
		else:
			info("codec %s: SNR %.1f dB (só informativo: ruído cheio até 4 kHz é o pior caso do ADPCM)" % [c[0], snr])
	# pacote perdido: os seguintes decodificam igual (cabeçalho com previsão e índice em cada pacote)
	var est := [0, 0]
	var pks: Array[PackedByteArray] = []
	for o in range(0, 8000, 640):
		pks.append(VOZ.codificar(fl.slice(o, mini(o + 640, 8000)), est))
	var cheio := PackedVector2Array()
	for p in pks:
		cheio.append_array(VOZ.decodificar(p))
	var dif := 0.0
	for j in range(4, pks.size()):
		var d := VOZ.decodificar(pks[j])
		for k in d.size():
			dif = maxf(dif, absf(d[k].x - cheio[j * 640 + k].x))
	checa(dif == 0.0, "pacote perdido não estraga os seguintes (cada pacote se decodifica sozinho)")

func _t_tamanhos_e_lixo() -> void:
	var ok := true
	var txt := ""
	for n: int in [640, 160, 333, 1, 0, 1600]:
		var x := PackedFloat32Array()
		x.resize(n)
		for i in n:
			x[i] = 0.3 * sin(i * 0.7)
		var pk := VOZ.codificar(x, [0, 0])
		var d := VOZ.decodificar(pk)
		var esp := 4 + ((n + 1) >> 1)
		txt += " %d→%dB" % [n, pk.size()]
		if pk.size() != esp or d.size() != ((n + 1) >> 1) * 2:
			ok = false
	checa(ok, "tamanho do pacote = 4 + metade das amostras:%s (640 amostras = 80 ms = 324 bytes)" % txt)
	var b64 := Marshalls.raw_to_base64(VOZ.codificar(PackedFloat32Array(range(640).map(func(i: int) -> float: return 0.0)), [0, 0]))
	checa(b64.length() == 432 and b64.length() <= VOZ.B64_MAX, "base64 do pacote de 80 ms: %d letras (~5,4 kB/s de voz)" % b64.length())
	# lixo: nunca quebra e nunca passa de 200 ms
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var maior := 0
	for k in 200:
		var nb := rng.randi_range(0, 1200)
		var b := PackedByteArray()
		b.resize(nb)
		for i in nb:
			b[i] = rng.randi_range(0, 255)
		var d := VOZ.decodificar(b)
		maior = maxi(maior, d.size())
	checa(maior <= VOZ.MAX_AMOSTRAS, "200 pacotes de lixo decodificados sem erro (maior saída %d amostras, limite %d)" % [maior, VOZ.MAX_AMOSTRAS])

## arquivos para a conferência com outra implementação do IMA ADPCM (Python, no roda.sh)
func _t_referencia() -> void:
	if out == "":
		return
	var x := PackedFloat32Array()
	x.resize(640)
	for i in 640:
		var t := i / SR
		x[i] = 0.6 * sin(TAU * 523.25 * t) + 0.25 * sin(TAU * 1975.0 * t + 1.0) + (0.2 if i % 97 < 3 else 0.0)
	var p16 := PackedByteArray()
	p16.resize(1280)
	for i in 640:
		p16.encode_s16(i * 2, clampi(int(x[i] * 32767.0), -32768, 32767))
	var pk := VOZ.codificar(x, [0, 0])
	var d := VOZ.decodificar(pk)
	var d16 := PackedByteArray()
	d16.resize(d.size() * 2)
	for i in d.size():
		d16.encode_s16(i * 2, int(round(d[i].x * 32768.0)))
	for par in [["ref_pcm16.bin", p16], ["ref_adpcm.bin", pk], ["ref_dec16.bin", d16]]:
		var f := FileAccess.open(out + String(par[0]), FileAccess.WRITE)
		if f != null:
			f.store_buffer(par[1])
			f.close()
	info("arquivos de referência do codec em %s (ref_pcm16/ref_adpcm/ref_dec16)" % out)

## 44,1 kHz → 8 kHz em pedaços de tamanhos diferentes (como chegam do microfone): sem degrau entre pedaços
func _t_reamostrar() -> void:
	var e := _espia()
	e.set("coletar", true)
	var rate := 44100.0
	var total := 88200
	var tams := [735, 1024, 1, 3, 4410, 512, 2048, 37]
	var k := 0
	var i0 := 0
	while i0 < total:
		var n := mini(int(tams[k % tams.size()]), total - i0)
		k += 1
		var fr := PackedVector2Array()
		fr.resize(n)
		for j in n:
			var v := 0.4 * sin(TAU * 1000.0 * (i0 + j) / rate)
			fr[j] = Vector2(v, v)
		e.call("_entrada", fr, rate)
		i0 += n
	var c: PackedFloat32Array = e.get("coleta")
	var ideal := PackedFloat32Array()
	ideal.resize(c.size())
	for m in c.size():
		ideal[m] = 0.4 * sin(TAU * 1000.0 * m / SR)
	var snr := _snr(ideal, c)
	checa(absi(c.size() - 16000) <= 1 and snr > 40.0,
		"reamostragem 44,1→8 kHz: %d amostras em 2 s (esperado 16000), erro %.1f dB abaixo do sinal" % [c.size(), snr])
	e.free()

## fala injetada a 48 kHz (só testes): passa-baixa em GDScript antes de ir para 8 kHz
func _t_injecao48k() -> void:
	var r := []
	for caso in [[1000.0, 1000.0], [6000.0, 2000.0]]:
		var e := _espia()
		e.set("coletar", true)
		var fr := PackedVector2Array()
		fr.resize(48000)
		for i in 48000:
			var v := 0.3 * sin(TAU * float(caso[0]) * i / 48000.0)
			fr[i] = Vector2(v, v)
		e.call("_passa_baixa", fr, 48000.0)
		e.call("_entrada", fr, 48000.0)
		var c: PackedFloat32Array = e.get("coleta")
		var ate := 800 + ((c.size() - 800) / 8) * 8
		r.append(_db(_amp(c, 800, ate, float(caso[1]), SR) / 0.3))
		e.free()
	checa(absf(r[0]) < 1.0 and r[1] < -15.0, "injeção a 48 kHz: 1 kHz passa (%.1f dB), 6 kHz que viraria 2 kHz cai %.1f dB" % [r[0], r[1]])

func _alimenta(e: Node, x: PackedFloat32Array) -> void:
	var o := 0
	while o < x.size():
		var n := mini(160, x.size() - o)
		e.call("_entrada", _quadros(x.slice(o, o + n)), SR)
		o += n

## detector de voz: silêncio, fala (pega o começo, para depois de ~300 ms), ruído alto constante, ganho automático
func _t_detector() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var e := _espia()
	_alimenta(e, _ruido(rng, 16000, 0.001))
	var m: Array = e.get("mandados")
	checa(m.is_empty(), "detector: 2 s de chiado baixo (-60 dBFS) não mandam nada")
	var ini := 16000
	var f := fala(SEMENTE, RMS_FALA)
	var r := _ruido(rng, f.size(), 0.001)
	for i in f.size():
		f[i] += r[i]
	_alimenta(e, f)
	_alimenta(e, _ruido(rng, 12000, 0.001))
	m = e.get("mandados")
	var son := sonoros()
	var cob := PackedByteArray()
	cob.resize(f.size())
	for p in m:
		for k in range(maxi(int(p[0]) - ini, 0), mini(int(p[0]) + int(p[1]) - ini, f.size())):
			cob[k] = 1
	var tot := 0
	var cob_n := 0
	for s in son:
		for k in range(int(s[0]), int(s[1])):
			tot += 1
			cob_n += cob[k]
	var primeiro := int(m[0][0]) if m.size() > 0 else -1
	var ultimo := int(m[-1][0]) + int(m[-1][1]) if m.size() > 0 else -1
	var fim_fala := ini + f.size()
	checa(m.size() > 0 and primeiro <= ini and primeiro >= ini - 800,
		"detector: o 1º pacote começa %d ms antes da fala (guarda até 80 ms + 1 bloco)" % int((ini - primeiro) / 8.0))
	checa(cob_n == tot, "detector: %d de %d amostras com voz foram mandadas (as pausas curtas não cortam)" % [cob_n, tot])
	checa(ultimo >= fim_fala and ultimo <= fim_fala + 2400 + 320,
		"detector: parou %d ms depois do fim da fala (cauda de 300 ms)" % int((ultimo - fim_fala) / 8.0))
	var segs := 1
	for j in range(1, m.size()):
		if int(m[j][0]) != int(m[j - 1][0]) + int(m[j - 1][1]):
			segs += 1
	info("detector: %d pacotes em %d trechos (a pausa de 0,5 s fecha um trecho e o resto vem em outro)" % [m.size(), segs])
	e.free()
	# ruído forte constante (ventilador, -34 dBFS) logo ao ligar: para sozinho; fala por cima ainda passa
	var e2 := _espia()
	_alimenta(e2, _ruido(rng, 64000, 0.02))
	var m2: Array = e2.get("mandados")
	var fim2 := (int(m2[-1][0]) + int(m2[-1][1])) / SR if m2.size() > 0 else 0.0
	checa(fim2 <= 4.0, "detector: ruído constante forte desde o começo para de ir em %.1f s (máximo 4 s)" % fim2)
	var n0 := m2.size()
	var f2 := fala(SEMENTE + 1, 0.15)
	var r2 := _ruido(rng, f2.size(), 0.02)
	for i in f2.size():
		f2[i] += r2[i]
	_alimenta(e2, f2)
	_alimenta(e2, _ruido(rng, 8000, 0.02))
	m2 = e2.get("mandados")
	checa(m2.size() - n0 >= 20, "detector: fala (-16 dBFS) por cima do ruído forte é mandada (%d pacotes)" % (m2.size() - n0))
	e2.free()
	# fala baixa: o ganho automático sobe o volume (sem estourar)
	var e3 := _espia()
	_alimenta(e3, _ruido(rng, 8000, 0.001))
	_alimenta(e3, fala(SEMENTE + 2, 0.03))
	_alimenta(e3, _ruido(rng, 4000, 0.001))
	var m3: Array = e3.get("mandados")
	var maior := 0.0
	for p in m3:
		maior = maxf(maior, float(p[2]))
	var g := float(e3.get("_ganho"))
	checa(g > 1.8 and g <= VOZ.AGC_MAX and maior > 0.06 and maior < 0.3,
		"ganho automático: fala baixa (rms 0,03) sobe para rms %.3f no pacote mais forte (ganho %.2f)" % [maior, g])
	e3.free()

## mensagens ruins da rede não quebram nem tocam; a boa passa
func _t_mensagens() -> void:
	var v = VOZ.new()
	v._pref = "t/"
	v._eu = "EU"
	var x := PackedFloat32Array()
	x.resize(640)
	for i in 640:
		x[i] = 0.2 * sin(i * 0.3)
	var bom := Marshalls.raw_to_base64(VOZ.codificar(x, [0, 0]))
	var ruim_idx := VOZ.codificar(x, [0, 0])
	ruim_idx[2] = 200
	var grande := PackedByteArray()
	grande.resize(1000)
	var ruins := [
		["t/voz/X", {"s": "1", "d": bom}], ["t/voz/X", {"s": 1.0, "d": 5}], ["t/voz/X", {"d": bom}],
		["t/voz/X", {"s": 1.0, "d": "@@@@" + bom.substr(4)}], ["t/voz/X", {"s": 1.0, "d": "QUJD"}],
		["t/voz/X", {"s": 1.0, "d": Marshalls.raw_to_base64(grande)}], ["t/voz/X", {"s": 1.0, "d": Marshalls.raw_to_base64(ruim_idx)}],
		["t/voz/EU", {"s": 1.0, "d": bom}], ["t/voz/a/b", {"s": 1.0, "d": bom}], ["t/voz/", {"s": 1.0, "d": bom}],
		["outra/voz/X", {"s": 1.0, "d": bom}], ["t/voz/" + "X".repeat(60), {"s": 1.0, "d": bom}],
		["t/voz/X", {"s": null, "d": null, "l": "x", "a": 3}], ["t/voz/X", {}],
	]
	for r in ruins:
		v._ao_msg(String(r[0]), r[1])
	var aceitos_ruins: int = v.recebidos
	v._ao_msg("t/voz/X", {"s": 7.0, "l": "lixo", "a": ["t"], "d": bom})
	checa(aceitos_ruins == 0 and v.recebidos == 1, "rede: %d mensagens ruins ignoradas sem erro; a boa (com l/a ruins) passou" % ruins.size())
	# mesmo número de novo e número velho: descartados; pulo: conta perdidos
	v._ao_msg("t/voz/X", {"s": 7.0, "d": bom})
	v._ao_msg("t/voz/X", {"s": 5.0, "d": bom})
	v._ao_msg("t/voz/X", {"s": 10.0, "d": bom})
	checa(v.descartados == 2 and v.perdidos == 2, "rede: repetido/velho descartados (%d), pulo de 7 para 10 = %d perdidos" % [v.descartados, v.perdidos])
	v.free()

func _t_estado() -> void:
	var v = VOZ.new()
	var m = v.get("mudos")
	v.mutar("TESTE_X", true)
	var tem: bool = m is Dictionary and (v.get("mudos") as Dictionary).has("TESTE_X") and VOZ.mudos.has("TESTE_X")
	v.mutar("TESTE_X", false)
	checa(tem and not VOZ.mudos.has("TESTE_X"), "voz.get(\"mudos\") devolve o dicionário de mudos (a sala de espera usa assim)")
	checa(not v.pode_mic(), "sem entrada de áudio no projeto (ou driver Dummy): pode_mic() falso")
	v.ligar_mic(true)
	checa(not v.mic, "ligar_mic(true) sem microfone: mic continua desligado")
	v.injetar_pcm(PackedVector2Array(), 8000)
	checa(v.pode_mic(), "com fala injetada (teste): pode_mic() verdadeiro")
	v.set("som", false)
	checa(v.som == false, "voz.set(\"som\", false) desliga o som")
	v.free()

func _tempo(cb: Callable, vezes: int) -> float:
	var t: Array[float] = []
	for k in vezes:
		var t0 := Time.get_ticks_usec()
		cb.call()
		t.append((Time.get_ticks_usec() - t0) / 1000.0)
	t.sort()
	return t[t.size() / 2]

## CPU por 1 s de áudio (mediana de 7 vezes)
func _t_cpu() -> void:
	var x := fala(SEMENTE, 0.1).slice(0, 8000)
	var tc := _tempo(func() -> void:
		var est := [0, 0]
		for o in range(0, 8000, 640):
			VOZ.codificar(x.slice(o, o + 640), est), 7)
	var est2 := [0, 0]
	var pks: Array[PackedByteArray] = []
	for o in range(0, 8000, 640):
		pks.append(VOZ.codificar(x.slice(o, o + 640), est2))
	var td := _tempo(func() -> void:
		for p in pks:
			VOZ.decodificar(p), 7)
	# cadeia do microfone: 1 s a 44,1 kHz estéreo (reamostrar, passa-alta, detector, ganho e codificar)
	var fr := PackedVector2Array()
	fr.resize(44100)
	for i in 44100:
		var p := i * SR / 44100.0
		var k := mini(int(p), 7998)
		var v := x[k] + (x[k + 1] - x[k]) * (p - k)
		fr[i] = Vector2(v, v)
	var e = VOZ.new()
	e._zerar_entrada()
	var tm := _tempo(func() -> void: e._entrada(fr, 44100.0), 7)
	var envs: int = e.enviados
	e.free()
	var silencio := PackedVector2Array()
	silencio.resize(44100)
	var e2 = VOZ.new()
	e2._zerar_entrada()
	var ts := _tempo(func() -> void: e2._entrada(silencio, 44100.0), 7)
	e2.free()
	# receber 1 s de um jogador: base64, conferências e decodificar
	var r = VOZ.new()
	r._pref = "x/"
	r._eu = "EU"
	var msgs: Array[Dictionary] = []
	for j in pks.size():
		msgs.append({"s": float(j), "l": 0.0, "a": "t", "d": Marshalls.raw_to_base64(pks[j])})
	var tr := _tempo(func() -> void:
		for d in msgs:
			r._ao_msg("x/voz/OUTRO", d), 7)
	r.free()
	info("CPU por 1 s de voz (este PC): codificar %.2f ms, decodificar %.2f ms, cadeia do microfone %.2f ms (%d pacotes), silêncio %.2f ms, receber %.2f ms" % [tc, td, tm, envs, ts, tr])
	checa(tc < 30.0 and td < 30.0, "CPU codec: codificar %.1f ms + decodificar %.1f ms por segundo de voz (< 3%% de um núcleo)" % [tc, td])
	checa(tm < 60.0 and ts < 40.0 and tr < 30.0,
		"CPU cadeia: microfone %.1f ms/s falando, %.1f ms/s calado; receber %.1f ms/s por jogador" % [tm, ts, tr])

func _tom_wav(f: float, a: float, sr: int) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.stereo = false
	var d := PackedByteArray()
	d.resize(sr * 2)
	for i in sr:
		d.encode_s16(i * 2, int(round(sin(TAU * f * i / sr) * a * 32767.0)))
	w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = sr
	return w

## caminho de verdade do microfone (sem o aparelho): um tom toca no barramento VozMic (mudo) → passa-baixa →
## captura → 8 kHz. O Master não pode receber nada (o microfone não sai no alto-falante)
func _t_barramento() -> void:
	if AudioServer.get_mix_rate() < 8000.0:
		checa(false, "barramento: servidor de áudio sem mixagem")
		return
	var e := _espia()
	root.add_child(e)
	await process_frame
	var mi := AudioServer.get_bus_index(&"Master")
	var cm := AudioEffectCapture.new()
	cm.buffer_length = 2.0
	AudioServer.add_bus_effect(mi, cm)
	var res := []
	var taxa := 0.0
	var pico_master := 0.0
	for caso in [[1000.0, 1000.0], [6000.0, 2000.0]]:
		e.set("coleta", PackedFloat32Array())
		e.set("coletar", true)
		e.set("mic", true)
		var ok: bool = e.call("_abrir_mic_com", _tom_wav(float(caso[0]), 0.3, int(AudioServer.get_mix_rate())))
		cm.clear_buffer()
		var t0 := Time.get_ticks_msec()
		await _espera(1.5)
		var dt := (Time.get_ticks_msec() - t0) / 1000.0
		var n := cm.get_frames_available()
		if n > 0:
			var fm := cm.get_buffer(n)
			for k in fm.size():
				pico_master = maxf(pico_master, maxf(absf(fm[k].x), absf(fm[k].y)))
		var bi := AudioServer.get_bus_index(&"VozMic")
		var mudo := bi >= 0 and AudioServer.is_bus_mute(bi)
		e.call("ligar_mic", false)
		e.set("coletar", false)
		var c: PackedFloat32Array = e.get("coleta")
		if float(caso[0]) == 1000.0:
			taxa = c.size() / dt
		var de := 1600
		var ate := de + maxi(((c.size() - de) / 8) * 8, 0)
		if not ok or ate - de < 4000 or not mudo:
			checa(false, "barramento: captura não abriu (ok=%s, %d amostras, mudo=%s)" % [ok, c.size(), mudo])
			res.append(0.0)
		else:
			res.append(_db(_amp(c, de, ate, float(caso[1]), SR) / 0.3))
	AudioServer.remove_bus_effect(mi, AudioServer.get_bus_effect_count(mi) - 1)
	e.queue_free()
	if res.size() == 2:
		checa(absf(res[0]) < 1.5, "barramento mudo → filtro → captura → 8 kHz: tom de 1 kHz chega com %.2f dB (%.0f amostras/s)" % [res[0], taxa])
		checa(res[1] < -25.0, "barramento: tom de 6 kHz (viraria 2 kHz em 8 kHz) cai %.1f dB no filtro do barramento" % res[1])
		checa(taxa > 7200.0 and taxa < 8800.0, "barramento: saída em 8 kHz (%.0f amostras por segundo)" % taxa)
	checa(pico_master == 0.0, "o microfone não sai no alto-falante: pico no Master = %.5f" % pico_master)

## amostras esperando no gerador de um jogador (-1 se não está tocando)
static func _na_fila(j) -> int:
	if j == null or j.pb == null:
		return -1
	return int(j.cap) - (j.pb as AudioStreamGeneratorPlayback).get_frames_available()

## fila de quem fala: folga de ~120 ms no começo, rajada cortada (o atraso não cresce) e rede irregular sem buraco
func _t_fila() -> void:
	if AudioServer.get_mix_rate() < 8000.0:
		checa(false, "fila: servidor de áudio sem mixagem")
		return
	var v = VOZ.new()
	v._pref = "t/"
	v._eu = "EU"
	root.add_child(v)
	await process_frame
	var x := PackedFloat32Array()
	x.resize(640)
	for i in 640:
		x[i] = 0.2 * sin(i * 0.3)
	var bom := Marshalls.raw_to_base64(VOZ.codificar(x, [0, 0]))
	# 1) folga: o primeiro pacote espera ~120 ms antes de tocar
	var t0 := Time.get_ticks_msec()
	v._ao_msg("t/voz/F", {"s": 1.0, "d": bom})
	var tocou: bool = await _espera_ate(func() -> bool: return v._jog.has("F") and bool(v._jog["F"].tocando), 2.0)
	var dt := Time.get_ticks_msec() - t0
	checa(tocou and dt >= 115 and dt <= 220, "fila: o 1º pacote espera a folga antes de tocar (%d ms; pedido ~120 ms)" % dt)
	# 2) rajada: a rede travou e soltou 12 pacotes (960 ms) de uma vez → a fila guarda no máximo 400 ms (os mais novos)
	var c0: int = v.cortes
	for k in 12:
		v._ao_msg("t/voz/R", {"s": float(k + 1), "d": bom})
	var jr = v._jog.get("R")
	var esp: int = int(jr.espera_n) if jr != null else -1
	var cortou: int = v.cortes - c0
	await _espera_ate(func() -> bool: return jr != null and bool(jr.tocando), 2.0)
	var fila0 := _na_fila(jr)
	# tocando com a fila cheia, mais 8 pacotes: não cabem e são cortados (o atraso não cresce)
	var c1: int = v.cortes
	for k in 8:
		v._ao_msg("t/voz/R", {"s": float(k + 13), "d": bom})
	var fila1 := _na_fila(jr)
	var cortou2: int = v.cortes - c1
	checa(esp == 3200 and cortou == 7 and fila0 > 0 and fila0 <= 3200 and fila1 <= 3200 and cortou2 >= 6,
		"fila: rajada de 12 pacotes guarda %d amostras (%.0f ms) e corta %d; tocando, mais 8 pacotes: %d cortados, fila em %.0f ms (máx 400)" % [
		esp, esp / 8.0, cortou, cortou2, fila1 / 8.0])
	# 3) rede irregular: pacotes de 80 ms chegando com atraso variável (sem trocar a ordem, como no TCP)
	for caso in [[80, true], [250, false]]:
		var jit: int = caso[0]
		var pid := "J%d" % jit
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242 + jit
		var chegada: Array[int] = []
		var ult := 0
		for k in 30:
			ult = maxi(ult, k * 80 + rng.randi_range(0, jit))
			chegada.append(ult)
		var ti := Time.get_ticks_msec()
		var prox := 0
		var subidas := 0
		var antes := false
		var fila_max := 0
		var cort0: int = v.cortes
		while true:
			var agora := Time.get_ticks_msec() - ti
			while prox < chegada.size() and chegada[prox] <= agora:
				v._ao_msg("t/voz/" + pid, {"s": float(prox + 1), "d": bom})
				prox += 1
			var jj = v._jog.get(pid)
			var toca: bool = jj != null and bool(jj.tocando)
			if toca and not antes:
				subidas += 1
			antes = toca
			fila_max = maxi(fila_max, _na_fila(jj) if toca else 0)
			if (prox >= chegada.size() and not toca and agora > chegada[-1] + 300) or agora > 9000:
				break
			await process_frame
		var cortados: int = v.cortes - cort0
		var txt := "fila: rede irregular (atraso de 0 a %d ms): %d pacotes, %d buraco(s) no som, %d cortado(s), fila máx %.0f ms" % [
			jit, chegada.size(), maxi(subidas - 1, 0), cortados, fila_max / 8.0]
		if bool(caso[1]):
			checa(subidas == 1 and cortados == 0 and fila_max <= 3200, txt)
		else:
			info(txt + " (acima da folga: pode ter buraco; o atraso não cresce)")
	v.queue_free()
	await process_frame

# ---------------------------------------------------------------- A e B (dois Godots pela rede)

var voz = null
var ctl: Node = null
var lados := {}
var _msgs: Array[Dictionary] = []
var fal_eu := 0
# B
var fase := -1
var pk_fase: Array = []
var fal_fase := 0
var cap_voz: AudioEffectCapture = null
var sai_soma := 0.0
var sai_n := 0
var sai_ativos := 0
var sai_t1 := 0
var rec0 := 0
var perd0 := 0
var desc0 := 0
var cort0 := 0
var fim_info := {}
var analisar_em := 0
var acabou := false
var tot := {"env": 0, "rec": 0, "perd": 0, "lat_n": 0, "lat_soma": 0.0, "lat_max": 0, "ponta": [], "corr": []}

func _pref() -> String:
	return "dz3d/teste_voz/%s/r/T1/" % rid

func _ctl(quem: String) -> String:
	return "dz3d/teste_voz/%s/ctl/%s" % [rid, quem]

func _agora_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)

func _conectado() -> bool:
	if voz == null:
		return false
	var mq = voz.get("_mq")
	return mq != null and is_instance_valid(mq) and bool(mq.get("connected")) and ctl != null and bool(ctl.get("connected"))

func _ligar_ctl(eu: String) -> void:
	ctl = MQTT.new()
	ctl.set("on_message", func(_t: String, d: Dictionary) -> void: _msgs.append(d))
	ctl.set("on_connected", func() -> void: ctl.call("subscribe", _ctl(eu)))
	root.add_child(ctl)
	ctl.call("start", "dzt_%s_%s" % [eu, rid])

func _msg(tipo: String, i: int) -> bool:
	for d in _msgs:
		if String(d.get("t", "")) == tipo and int(d.get("i", -99)) == i:
			return true
	return false

func _a() -> void:
	Engine.max_fps = 60
	voz = VOZ.new()
	voz.teste = true
	root.add_child(voz)
	voz.ligar(_pref(), "DZ-A", func(pid: String) -> int: return int(lados.get(pid, -1)))
	voz.falando.connect(func(pid: String, _n: float) -> void:
		if pid == "DZ-A":
			fal_eu += 1)
	voz.injetar_pcm(PackedVector2Array(), 8000)
	voz.ligar_mic(true)
	_ligar_ctl("a")
	if not await _espera_ate(func() -> bool: return _conectado() and _msg("pronto", -99), 30.0):
		checa(false, "A: sem conexão com o broker ou com B")
		_fim("a")
		return
	checa(voz.mic and voz.pode_mic(), "A: microfone (fala injetada) ligado")
	for i in FASES.size():
		await _a_fase(i)
	ctl.call("publish", _ctl("b"), {"t": "tudo"})
	await _espera(0.5)
	_fim("a")

func _a_fase(i: int) -> void:
	var f: Dictionary = FASES[i]
	var ca: Dictionary = f.get("a", {})
	ctl.call("publish", _ctl("b"), {"t": "fase", "i": i})
	if not await _espera_ate(func() -> bool: return _msg("ok", i), 10.0):
		checa(false, "A: B não respondeu a fase %s" % f.nome)
		return
	voz.na_partida = bool(ca.get("part", false))
	voz.mic_alvo = String(ca.get("alvo", "equipe"))
	lados = {"DZ-A": int(ca.get("la", -1))}
	await _espera(0.3)
	var env0: int = voz.enviados
	fal_eu = 0
	var o0: int = int(voz._pend_o) + (voz._pend as PackedFloat32Array).size() + int(voz._bn)
	var pcm := fala(SEMENTE + i, RMS_FALA)
	var t0 := _agora_ms()
	voz.injetar_pcm(_quadros(pcm), 8000)
	await _espera(pcm.size() / SR + 1.0)
	var env: int = voz.enviados - env0
	if bool(f.get("zero", false)):
		checa(env == 0 and fal_eu == 0, "A %s: mic_alvo ninguém não manda nada (%d pacotes, falando %d)" % [f.nome, env, fal_eu])
	else:
		checa(env >= 20 and fal_eu >= 10, "A %s: mandou a fala (%d pacotes, sinal falando %d vezes)" % [f.nome, env, fal_eu])
	ctl.call("publish", _ctl("b"), {"t": "fim", "i": i, "env": env, "o0": o0, "t0": t0, "n": pcm.size()})
	if not await _espera_ate(func() -> bool: return _msg("res", i), 10.0):
		checa(false, "A: B não mandou o resultado da fase %s" % f.nome)

func _b() -> void:
	Engine.max_fps = 60
	voz = VOZ.new()
	voz.teste = true
	root.add_child(voz)
	voz.ligar(_pref(), "DZ-B", func(pid: String) -> int: return int(lados.get(pid, -1)))
	voz.recebido.connect(_b_pacote)
	voz.falando.connect(func(pid: String, _n: float) -> void:
		if pid == "DZ-A":
			fal_fase += 1)
	var vi := AudioServer.get_bus_index(&"Voz")
	if vi >= 0:
		cap_voz = AudioEffectCapture.new()
		cap_voz.buffer_length = 2.0
		AudioServer.add_bus_effect(vi, cap_voz)
	checa(vi >= 0 and not AudioServer.is_bus_mute(vi), "B: barramento Voz criado (som dos outros sai nele)")
	_ligar_ctl("b")
	if not await _espera_ate(_conectado, 30.0):
		checa(false, "B: sem conexão com o broker")
		_fim("b")
		return
	await _espera(0.4)
	ctl.call("publish", _ctl("a"), {"t": "pronto"}, true)
	var t_fim := Time.get_ticks_msec() + 200000
	while not acabou and Time.get_ticks_msec() < t_fim:
		await process_frame
		_b_saida()
		while _msgs.size() > 0:
			_b_ctl(_msgs.pop_front())
		if analisar_em > 0 and Time.get_ticks_msec() >= analisar_em:
			analisar_em = 0
			_b_analisar()
	ctl.call("publish", _ctl("a"), {}, true)
	var lat_med: float = tot.lat_soma / maxf(float(tot.lat_n), 1.0)
	var pontas: Array = tot.ponta
	var corrs: Array = tot.corr
	var ponta_med := 0.0
	for p in pontas:
		ponta_med += float(p) / pontas.size()
	var corr_med := 0.0
	for c in corrs:
		corr_med += float(c) / corrs.size()
	info("AB resumo: %d pacotes mandados, %d recebidos, %d perdidos; rede %.1f ms (máx %d); boca→ouvido %.0f ms; correlação média %.4f" % [
		tot.env, tot.rec, tot.perd, lat_med, tot.lat_max, ponta_med, corr_med])
	checa(acabou, "B: todas as fases rodaram")
	_fim("b")

func _b_pacote(pid: String, d: Dictionary) -> void:
	if pid != "DZ-A" or fase < 0:
		return
	pk_fase.append([int(d.get("s", 0)), int(d.get("tt", 0)), int(d.get("o", -1)), d.get("pcm", PackedVector2Array()),
		bool(d.get("tocou", false)), String(d.get("a", "")), int(d.get("l", -1)), _agora_ms()])

func _b_saida() -> void:
	if cap_voz == null:
		return
	var n := cap_voz.get_frames_available()
	if n <= 0:
		return
	var fr := cap_voz.get_buffer(n)
	for k in fr.size():
		var v := fr[k].x
		sai_soma += v * v
		if absf(v) > 0.005:
			sai_ativos += 1
			if sai_t1 == 0:
				sai_t1 = _agora_ms()
	sai_n += fr.size()

func _b_ctl(d: Dictionary) -> void:
	var t := String(d.get("t", ""))
	var i := int(d.get("i", -1))
	if t == "fase" and i >= 0 and i < FASES.size():
		var cb: Dictionary = (FASES[i] as Dictionary).get("b", {})
		voz.na_partida = bool(cb.get("part", false))
		voz.som = bool(cb.get("som", true))
		voz.som_de = String(cb.get("de", "equipe"))
		voz.mutar("DZ-A", bool(cb.get("mudo", false)))
		lados = {"DZ-B": int(cb.get("lb", -1))}
		if int(cb.get("la", -1)) >= 0:
			lados["DZ-A"] = int(cb.get("la", -1))
		_b_saida()
		fase = i
		pk_fase = []
		fal_fase = 0
		sai_soma = 0.0
		sai_n = 0
		sai_ativos = 0
		sai_t1 = 0
		rec0 = voz.recebidos
		perd0 = voz.perdidos
		desc0 = voz.descartados
		cort0 = voz.cortes
		ctl.call("publish", _ctl("a"), {"t": "ok", "i": i})
	elif t == "fim" and i == fase:
		fim_info = d
		analisar_em = Time.get_ticks_msec() + 800
	elif t == "tudo":
		acabou = true

func _b_analisar() -> void:
	var f: Dictionary = FASES[fase]
	var nome := String(f.nome)
	var ca: Dictionary = f.get("a", {})
	var env := int(fim_info.get("env", 0))
	var o0 := int(fim_info.get("o0", 0))
	var t0 := int(fim_info.get("t0", 0))
	var rec := pk_fase.size()
	var perd: int = voz.perdidos - perd0
	var desc: int = voz.descartados - desc0
	var cort: int = voz.cortes - cort0
	var toca := bool(f.get("toca", false))
	var a_esp := "t" if (not bool(ca.get("part", false)) or String(ca.get("alvo", "equipe")) == "todos") else "e"
	var l_esp := int(ca.get("la", -1))
	var tocou_n := 0
	var a_ok := true
	var lat_soma := 0.0
	var lat_max := 0
	for p in pk_fase:
		if bool(p[4]):
			tocou_n += 1
		if String(p[5]) != a_esp or int(p[6]) != l_esp:
			a_ok = false
		var lat := int(p[7]) - int(p[1])
		lat_soma += lat
		lat_max = maxi(lat_max, lat)
	var lat_med := lat_soma / maxf(float(rec), 1.0)
	# o que chegou x a fala de A (mesma semente, mesmo passa-alta): correlação por pacote e cobertura
	var ref := _hp(fala(SEMENTE + fase, RMS_FALA))
	var nref := ref.size()
	var cob := PackedByteArray()
	cob.resize(nref)
	var corrs: Array[float] = []
	var snrs: Array[float] = []
	for p in pk_fase:
		var pcm: PackedVector2Array = p[3]
		var base := int(p[2]) - o0
		var dot := 0.0
		var ed := 0.0
		var er := 0.0
		for k in pcm.size():
			var j := base + k
			if j < 0 or j >= nref:
				continue
			cob[j] = 1
			var a := pcm[k].x
			var b := ref[j]
			dot += a * b
			ed += a * a
			er += b * b
		if er > 0.0005 * pcm.size() * RMS_FALA * RMS_FALA * 0.5 and ed > 0.0:
			corrs.append(dot / sqrt(ed * er))
			var sinal := dot * dot / er
			snrs.append(10.0 * log(sinal / maxf(ed - sinal, 1e-12)) / log(10.0))
	var tot_son := 0
	var cob_son := 0
	for s in sonoros():
		for k in range(int(s[0]), int(s[1])):
			tot_son += 1
			cob_son += cob[k]
	var corr_med := 0.0
	var corr_min := 1.0
	for c in corrs:
		corr_med += c / corrs.size()
		corr_min = minf(corr_min, c)
	var snr_med := 0.0
	for s in snrs:
		snr_med += s / snrs.size()
	var mix := AudioServer.get_mix_rate()
	var sai_ms := sai_ativos * 1000.0 / mix
	var sai_rms := sqrt(sai_soma / maxf(float(sai_n), 1.0))
	var ponta := sai_t1 - t0 if sai_t1 > 0 else -1
	info("B %s: %d mandados, %d recebidos, %d perdidos, %d descartados, %d cortes; tocou %d; rede %.1f ms (máx %d); saída %.0f ms com som (rms %.4f); falando %d" % [
		nome, env, rec, perd, desc, cort, tocou_n, lat_med, lat_max, sai_ms, sai_rms, fal_fase])
	tot.env += env
	tot.rec += rec
	tot.perd += perd
	tot.lat_n += rec
	tot.lat_soma += lat_soma
	tot.lat_max = maxi(int(tot.lat_max), lat_max)
	if bool(f.get("zero", false)):
		checa(env == 0 and rec == 0 and sai_ativos == 0, "B %s: nada mandado, nada recebido, nada tocado" % nome)
	else:
		checa(env > 0 and rec == env and perd == 0, "B %s: chegaram %d de %d pacotes (%d perdidos)" % [nome, rec, env, perd])
		checa(a_ok, "B %s: pacotes com \"a\"=\"%s\" e \"l\"=%d" % [nome, a_esp, l_esp])
		if toca:
			checa(tocou_n == rec and sai_ms > 1000.0 and fal_fase > 0,
				"B %s: tocou (%d pacotes, %.0f ms de som na saída, sinal falando %d vezes, boca→ouvido %d ms)" % [nome, tocou_n, sai_ms, fal_fase, ponta])
			checa(corr_med > 0.97 and corr_min > 0.9 and snr_med > 15.0 and cob_son == tot_son,
				"B %s: voz igual à de A: correlação média %.4f (mín %.4f), SNR %.1f dB, %d/%d amostras com voz chegaram" % [
					nome, corr_med, corr_min, snr_med, cob_son, tot_son])
			if ponta > 0:
				(tot.ponta as Array).append(ponta)
			(tot.corr as Array).append(corr_med)
		else:
			checa(tocou_n == 0 and sai_ativos == 0 and fal_fase == 0,
				"B %s: recebeu e NÃO tocou (tocou %d, %d amostras de som na saída, falando %d)" % [nome, tocou_n, sai_ativos, fal_fase])
	ctl.call("publish", _ctl("a"), {"t": "res", "i": fase})

# ---------------------------------------------------------------- fotos e toques nos botões

func _toca(p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	root.push_input(mv, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = p
	ev.global_position = p
	ev.pressed = true
	root.push_input(ev, true)
	await process_frame
	var ev2 := InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_LEFT
	ev2.position = p
	ev2.global_position = p
	ev2.pressed = false
	root.push_input(ev2, true)
	await process_frame
	await process_frame

func _tira(nome: String, zoom: Rect2i) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var p := out + nome + ".png"
	img.save_png(p)
	print("VOZT foto ", p)
	if zoom.size.x > 0:
		var z := img.get_region(zoom)
		z.resize(zoom.size.x * 2, zoom.size.y * 2, Image.INTERPOLATE_BILINEAR)
		z.save_png(out + nome + "_zoom.png")
		print("VOZT foto ", out + nome + "_zoom.png")

func _centro(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

## fundo de partida (céu e chão) e os botões de cima do HUD (configurações e sair) para comparar o tamanho
func _cenario(vs: Vector2) -> void:
	var bg := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.30, 0.40, 0.50))
	gr.set_color(1, Color(0.16, 0.18, 0.15))
	gr.add_point(0.55, Color(0.55, 0.6, 0.62))
	gr.add_point(0.56, Color(0.24, 0.27, 0.2))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 64
	gt.height = 256
	bg.texture = gt
	bg.size = vs
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.add_child(bg)
	for par in [["gear", -288.0], ["back", -350.0]]:
		var b := Panel.new()
		b.position = Vector2(vs.x + float(par[1]), 14)
		b.size = Vector2(52, 52)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.09, 0.11, 0.5)
		sb.border_color = Color(1, 1, 1, 0.42)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(52)
		b.add_theme_stylebox_override("panel", sb)
		root.add_child(b)
		DZUI.icon(b, String(par[0]), Vector2(12, 12), 28, Color(1, 1, 1, 0.95))

func _foto() -> void:
	Game.init()
	var vs := root.get_visible_rect().size
	_cenario(vs)
	var v = VOZ.new()
	root.add_child(v)
	var h = HUDV.new()
	root.add_child(h)
	h.position = Vector2(vs.x - 626.0, 14.0)
	h.setup(v)
	var zoom := Rect2i(int(vs.x) - 700, 0, 440, 300)
	await _espera(0.4)
	# 1) aplicativo sem microfone (enable_input desligado): microfone apagado; tocar mostra o aviso
	checa(not v.pode_mic() and h._alerta.visible and h._l_mic.text == Game.t("NINGUÉM"), "botões: sem microfone, mic apagado com alerta e NINGUÉM")
	await _toca(_centro(h.b_mic))
	checa(h._aviso.visible and h._aviso_l.text == Game.t("Atualize o aplicativo para usar o microfone") and not h._menu.visible,
		"botões: tocar no mic sem microfone mostra o aviso (%s)" % h._aviso_l.text)
	await _tira("voz_sem_mic", zoom)
	# 2) com microfone (fala injetada): tocar abre MICROFONE com as 3 opções
	v.injetar_pcm(PackedVector2Array(), 8000)
	await _espera(0.3)
	checa(not h._alerta.visible, "botões: com microfone o alerta some")
	await _toca(_centro(h.b_mic))
	checa(h._menu.visible and h._menu_de == "mic" and h._menu_tit.text == Game.t("MICROFONE"), "botões: tocar no mic abre o menu MICROFONE")
	await _espera(0.25)
	await _tira("voz_menu_mic", zoom)
	await _toca(_centro(h._ops[0]))
	checa(not h._menu.visible and v.mic and v.mic_alvo == "todos" and h._l_mic.text == Game.t("TODOS"),
		"botões: TODOS liga o microfone para todos (mic=%s alvo=%s)" % [v.mic, v.mic_alvo])
	# 3) falando: o anel do microfone acende
	v.injetar_pcm(_quadros(fala(SEMENTE, 0.1)), 8000)
	await _espera(0.7)
	checa(h._anel_mic.modulate.a > 0.2, "botões: anel do microfone acende com a minha voz (%.2f)" % h._anel_mic.modulate.a)
	await _tira("voz_falando", zoom)
	await _espera(2.6)
	# 4) SOM: abre o menu (EQUIPE marcado), NINGUÉM desliga
	await _toca(_centro(h.b_som))
	checa(h._menu.visible and h._menu_de == "som" and h._menu_tit.text == Game.t("SOM"), "botões: tocar no som abre o menu SOM")
	await _espera(0.25)
	await _tira("voz_menu_som", zoom)
	await _toca(_centro(h._ops[2]))
	checa(not h._menu.visible and v.som_de == "ninguem" and h._l_som.text == Game.t("NINGUÉM"), "botões: som NINGUÉM (som_de=%s)" % v.som_de)
	await _toca(_centro(h.b_som))
	await _toca(_centro(h._ops[1]))
	checa(v.som_de == "equipe" and v.som and h._l_som.text == Game.t("EQUIPE"), "botões: som EQUIPE de novo")
	# 5) toque fora fecha o menu; tocar de novo no mesmo botão também
	await _toca(_centro(h.b_mic))
	await _toca(Vector2(200, 500))
	checa(not h._menu.visible, "botões: toque fora fecha o menu")
	await _toca(_centro(h.b_mic))
	await _toca(_centro(h.b_mic))
	checa(not h._menu.visible, "botões: tocar de novo no botão fecha o menu")
	# 6) mic NINGUÉM desliga o microfone
	await _toca(_centro(h.b_mic))
	await _toca(_centro(h._ops[2]))
	checa(not v.mic and v.mic_alvo == "ninguem" and h._l_mic.text == Game.t("NINGUÉM"), "botões: mic NINGUÉM desliga o microfone")
	# 7) outro jogador falando: anel do som; Android recusou: aviso
	for k in 4:
		v.falando.emit("OUTRO", 0.9)
		await _espera(0.1)
	checa(h._anel_som.modulate.a > 0.2, "botões: anel do som acende quando outro fala (%.2f)" % h._anel_som.modulate.a)
	v.mic_negado.emit()
	await _espera(0.1)
	checa(h._aviso.visible and h._aviso_l.text == Game.t("Permita o microfone nas configurações do celular"), "botões: permissão recusada mostra o aviso")
	await _tira("voz_negado", zoom)
	await _espera(3.0)
	# 8) perto do pé da tela o menu abre em cima e nunca sai da tela
	h.position = Vector2(vs.x - 140.0, vs.y - 90.0)
	await _espera(0.2)
	await _toca(_centro(h.b_som))
	var rm: Rect2 = h._menu.get_global_rect()
	checa(h._menu.visible and rm.end.y <= h.global_position.y and rm.end.x <= vs.x and rm.position.x >= 0.0,
		"botões: no canto de baixo o menu abre em cima e cabe na tela (%s)" % str(rm))
	await _tira("voz_menu_em_cima", Rect2i(int(vs.x) - 460, int(vs.y) - 330, 460, 330))
	await _toca(Vector2(200, 200))
	# 9) dentro do HUD da partida: os toques vão para o hud.tb (e saem no untb)
	var sc := GDScript.new()
	sc.source_code = HUD_FALSO
	sc.reload()
	var hf: Control = sc.new()
	root.add_child(hf)
	var h2 = HUDV.new()
	hf.add_child(h2)
	h2.setup(v)
	var regs: Array = hf.get("regs")
	checa(regs.size() == 6 and h2.b_mic.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"botões no HUD: %d toques registrados no hud.tb (mic, som, menu e 3 opções)" % regs.size())
	if regs.size() == 6:
		((regs[1][1] as Dictionary)["tap"] as Callable).call()
		checa(h2._menu.visible and h2._menu_de == "som", "botões no HUD: o toque do HUD no som abre o menu")
		((regs[5][1] as Dictionary)["tap"] as Callable).call()
		checa(v.som_de == "ninguem" and not h2._menu.visible, "botões no HUD: o toque do HUD em NINGUÉM escolhe")
	hf.remove_child(h2)
	checa((hf.get("regs") as Array).is_empty() and h2.b_mic.mouse_filter == Control.MOUSE_FILTER_STOP,
		"botões no HUD: ao sair, tirou os toques (hud.untb)")
	h2.free()
	# 10) voz apagada antes dos botões: nada quebra
	v.queue_free()
	await _espera(0.3)
	await _toca(_centro(h.b_mic))
	checa(is_instance_valid(h) and h.voz == null, "botões: voz liberada antes dos botões não quebra nada")
	_fim("foto")
