extends Node
## Voz da sala personalizada (sala de espera e partida da sala).
## Microfone → barramento "VozMic" (mudo: não sai no alto-falante) com filtro passa-baixa + AudioEffectCapture →
## 8 kHz mono → detector de voz → IMA ADPCM 4 bits em pacotes de ~80 ms (base64) → MQTT P + "voz/<pid>".
## Quem recebe toca cada jogador num AudioStreamGenerator (8 kHz) com ~120 ms de folga.
## Leve para celular fraco: só arrays empacotados, nada é criado por amostra, e sem voz quase nada roda.

signal falando(pid: String, nivel: float)  # ~10x por segundo enquanto tem voz (pid == eu: o meu microfone)
signal mic_negado                          # Android recusou a permissão
signal recebido(pid: String, info: Dictionary)   # só com teste = true (tools/voz_test.gd)

const MQTT := preload("res://scripts/mqtt.gd")

const RATE := 8000
const PACOTE := 640           # 80 ms por pacote
const BLOCO := 160            # 20 ms: o detector de voz olha bloco a bloco
const PRE := 640              # guarda 80 ms antes do começo da fala (não come a 1ª sílaba)
const CAUDA := 15             # 300 ms de silêncio antes de parar de mandar
const MAX_AMOSTRAS := 1600    # maior pacote aceito (200 ms)
const B64_MAX := 1100         # base64 de 4 + 800 bytes
const FOLGA_MS := 120         # começo de fala: espera esse tanto antes de tocar (rede irregular)
const FILA_MAX := 3200        # 400 ms na fila do gerador: mais que isso, o pacote é cortado (atraso não cresce)
const MAX_JOG := 16
const HP_R := 0.94            # passa-alta de ~75 Hz (tira o DC e o ronco do microfone)
const LIM_LIGA := 0.010       # rms mínimo para começar a fala (-40 dBFS)
const LIM_SEGUE := 0.0065     # rms mínimo para a fala continuar
const RUIDO_MIN := 0.0006
const RUIDO_MAX := 0.05
const JANELA := 100           # 2 s de blocos: o menor rms dessa janela é o ruído de fundo
const AGC_ALVO := 0.12        # volume da fala depois do ganho automático
const AGC_MAX := 4.0
const BUS_MIC := &"VozMic"
const BUS_VOZ := &"Voz"
const PERM := "android.permission.RECORD_AUDIO"
const PASSOS := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66,
	73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544,
	598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327,
	3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818,
	18500, 20350, 22385, 24623, 27086, 29794, 32767]
const AJUSTE := [-1, -1, -1, -1, 2, 4, 6, 8]

static var mudos := {}                     # pid -> true (vale entre telas)
static var _passo := PackedInt32Array()    # tabelas do ADPCM (montadas uma vez)
static var _dif := PackedInt32Array()      # [índice * 16 + código] -> diferença com sinal
static var _prox := PackedInt32Array()     # [índice * 16 + código] -> próximo índice
static var _re_b64: RegEx = null
static var _mics := 0                      # microfones abertos (todas as vozes)

var mic := false                           # microfone ligado
var som := true:                           # ouvir os outros
	set(v):
		som = v
		if not v:
			_parar_todos()
var na_partida := false                    # false: sala de espera (fala e ouve todos); true: usa mic_alvo/som_de
var mic_alvo := "equipe"                   # "todos" | "equipe" | "ninguem"
var som_de := "equipe"                     # "todos" | "equipe" | "ninguem"
var teste := false                         # testes: pacotes levam "tt"/"o" e sai o sinal recebido
# números para testes e diagnóstico
var enviados := 0
var recebidos := 0
var perdidos := 0
var descartados := 0
var cortes := 0

## um jogador que fala: o tocador dele e a fila de pacotes
class Jog:
	var pid := ""
	var player: AudioStreamPlayer = null
	var pb: AudioStreamGeneratorPlayback = null
	var cap := 0                           # quadros que cabem no gerador vazio
	var ult_s := -1
	var ult_ms := 0
	var lado := -1                         # lado que veio no pacote
	var a := "e"
	var espera: Array[PackedVector2Array] = []
	var espera_n := 0
	var espera_ms := 0
	var tocando := false
	var parado_ms := 0
	var niveis: Array = []                 # [ms em que o pacote acaba de tocar, nível]

var _pref := ""
var _eu := ""
var _lado_de := Callable()
var _lados := {}                           # último lado conhecido (se o lado_de sumir)
var _mq: Node = null
var _jog := {}                             # pid -> Jog
var _seq := 0
var _est := [0, 0]                         # estado do codificador (previsão, índice)
# microfone
var _mic_player: AudioStreamPlayer = null
var _cap: AudioEffectCapture = null
var _capturando := false
var _pedindo := false
var _pedido_ms := 0
var _prox_perm := 0
var _pausado := false
var _injetado := false
var _inj := PackedVector2Array()
var _inj_rate := 0
var _inj_us := 0
var _inj_acc := 0.0
var _lp := PackedFloat32Array()            # passa-baixa da fala injetada (2 biquads)
var _lp_k := PackedFloat32Array()
# 8 kHz, detector de voz e pacote
var _pos := 0.0
var _ult := 0.0
var _hp_x := 0.0
var _hp_y := 0.0
var _bloco := PackedFloat32Array()
var _bn := 0
var _pend := PackedFloat32Array()
var _pend_o := 0
var _ruido := 0.003
var _hist := PackedFloat32Array()          # rms dos últimos blocos (JANELA)
var _hist_i := 0
var _hist_n := 0
var _ativo := false
var _acima := 0
var _cauda := 0
var _ganho := 1.0
var _pico := 0.0
var _eco_ate := 0
var _prox_nivel := 0
var _prox_regra := 0

func _ready() -> void:
	_bloco.resize(BLOCO)

## liga na sala: P (prefixo dos tópicos), o meu id e quem diz o lado (0/1) de cada jogador
func ligar(prefixo: String, eu: String, lado_de: Callable) -> void:
	_fechar_rede()
	_pref = prefixo
	_eu = eu
	_lado_de = lado_de
	if _pref == "" or _eu == "":
		return
	_seq = randi() % 1000000
	_bus(BUS_VOZ, false)
	var mq: Node = MQTT.new()
	mq.set("on_message", _ao_msg)
	mq.set("on_connected", _ao_conectar)
	add_child(mq)
	mq.call("start", "dzv_" + _eu + "_" + str(randi() % 100000))
	_mq = mq

## o meu id (o que foi passado no ligar)
func meu_pid() -> String:
	return _eu

func _ao_conectar() -> void:
	if is_instance_valid(_mq) and _pref != "":
		_mq.call("subscribe", _pref + "voz/+")

## o app foi feito com entrada de áudio (APK novo) e a plataforma tem microfone
func pode_mic() -> bool:
	if _injetado:
		return true
	if not bool(ProjectSettings.get_setting("audio/driver/enable_input", false)):
		return false
	return AudioServer.get_driver_name() != "Dummy"

## liga/desliga o microfone (no Android pede a permissão na primeira vez)
func ligar_mic(v: bool) -> void:
	if not v:
		mic = false
		_pedindo = false
		_fechar_mic()
		_inj = PackedVector2Array()
		return
	if not pode_mic():
		mic = false
		return
	mic = true
	_sincronizar_mic()

func mutar(pid: String, v: bool) -> void:
	if v:
		mudos[pid] = true
		var j: Jog = _jog.get(pid)
		if j != null:
			_parar(j)
	else:
		mudos.erase(pid)

func desligar() -> void:
	ligar_mic(false)
	_fechar_rede()
	_pref = ""

func _fechar_rede() -> void:
	for j in _jog.values():
		if is_instance_valid((j as Jog).player):
			(j as Jog).player.queue_free()
	_jog.clear()
	if is_instance_valid(_mq):
		_mq.call("encerrar")
		_mq.queue_free()
	_mq = null

## testes: fala sintética no lugar do microfone (entra no ritmo real, como se viesse do microfone)
func injetar_pcm(frames: PackedVector2Array, rate: int) -> void:
	_injetado = true
	if rate < 1000 or rate > 192000:
		return
	if rate != _inj_rate:
		_inj = PackedVector2Array()
		_inj_rate = rate
		_zerar_entrada()
	_inj.append_array(frames)

func _exit_tree() -> void:
	desligar()
	var t := get_tree()
	if t != null and t.on_request_permissions_result.is_connected(_ao_permissao):
		t.on_request_permissions_result.disconnect(_ao_permissao)

func _notification(what: int) -> void:
	# app em segundo plano: solta o microfone (volta sozinho ao voltar)
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_pausado = true
		_fechar_mic()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_pausado = false

# ---------------------------------------------------------------- microfone

func _sincronizar_mic() -> void:
	if not mic or _capturando or _pausado:
		return
	if _injetado:
		_abrir_injecao()
		return
	if OS.get_name() == "Android" and not (PERM in OS.get_granted_permissions()):
		if _pedindo and Time.get_ticks_msec() - _pedido_ms < 15000:
			return
		_pedindo = true
		_pedido_ms = Time.get_ticks_msec()
		var t := get_tree()
		if t != null and not t.on_request_permissions_result.is_connected(_ao_permissao):
			t.on_request_permissions_result.connect(_ao_permissao)
		if not OS.request_permission(PERM):
			return                     # a janela do Android abriu: a resposta chega em _ao_permissao
		_pedindo = false
	_abrir_mic_com(AudioStreamMicrophone.new())

func _ao_permissao(perm: String, ok: bool) -> void:
	if not perm.ends_with("RECORD_AUDIO"):
		return
	_pedindo = false
	if ok:
		_sincronizar_mic()
	elif mic:
		mic = false
		mic_negado.emit()

## barramentos da voz (criados uma vez; valem para o jogo todo)
static func _bus(nome: StringName, mudo: bool) -> int:
	var i := AudioServer.get_bus_index(nome)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nome)
		AudioServer.set_bus_send(i, &"Master")
	AudioServer.set_bus_mute(i, mudo)
	return i

## o barramento do microfone: mudo (o efeito de captura roda antes do mudo, então ainda recebe tudo)
static func _bus_mic() -> int:
	var i := _bus(BUS_MIC, true)
	if AudioServer.get_bus_effect_count(i) < 2:
		while AudioServer.get_bus_effect_count(i) > 0:
			AudioServer.remove_bus_effect(i, 0)
		var f := AudioEffectLowPassFilter.new()   # anti-serrilhado antes de ir para 8 kHz
		f.cutoff_hz = 4000.0
		f.resonance = 0.8
		f.db = AudioEffectFilter.FILTER_24DB
		AudioServer.add_bus_effect(i, f)
		var c := AudioEffectCapture.new()
		c.buffer_length = 0.5
		AudioServer.add_bus_effect(i, c)
		AudioServer.set_bus_effect_enabled(i, 0, false)
		AudioServer.set_bus_effect_enabled(i, 1, false)
	return i

## abre a captura com um fluxo (o microfone; os testes usam outro fluxo para testar o caminho inteiro)
func _abrir_mic_com(fluxo: AudioStream) -> bool:
	var i := _bus_mic()
	_cap = AudioServer.get_bus_effect(i, 1) as AudioEffectCapture
	if _cap == null:
		mic = false
		return false
	if not is_instance_valid(_mic_player):
		_mic_player = AudioStreamPlayer.new()
		add_child(_mic_player)
	_mic_player.stream = fluxo
	_mic_player.bus = BUS_MIC
	AudioServer.set_bus_effect_enabled(i, 0, true)
	AudioServer.set_bus_effect_enabled(i, 1, true)
	if _mics == 0 and fluxo is AudioStreamMicrophone:
		AudioServer.set_input_device_active(false)   # uma abertura que falhou deixa o servidor preso em "ligado"
	_mic_player.play()
	var pb := _mic_player.get_stream_playback()
	if pb == null or not pb.is_playing():
		_mic_player.stop()
		if _mics == 0:
			AudioServer.set_bus_effect_enabled(i, 0, false)
			AudioServer.set_bus_effect_enabled(i, 1, false)
		mic = false
		return false
	_cap.clear_buffer()
	_mics += 1
	_capturando = true
	_zerar_entrada()
	return true

func _abrir_injecao() -> void:
	_capturando = true
	_inj_us = Time.get_ticks_usec()
	_inj_acc = 0.0
	_zerar_entrada()

func _fechar_mic() -> void:
	if not _capturando:
		return
	_capturando = false
	if _ativo:
		_ativo = false
		_mandar(_pend.size())          # o resto da fala
	_pend = PackedFloat32Array()
	if is_instance_valid(_mic_player) and _mic_player.playing:
		_mic_player.stop()
		_mics = maxi(_mics - 1, 0)
		if _mics == 0:
			var i := AudioServer.get_bus_index(BUS_MIC)
			if i >= 0 and AudioServer.get_bus_effect_count(i) >= 2:
				AudioServer.set_bus_effect_enabled(i, 0, false)
				AudioServer.set_bus_effect_enabled(i, 1, false)

func _zerar_entrada() -> void:
	_pos = 0.0
	_ult = 0.0
	_hp_x = 0.0
	_hp_y = 0.0
	_bn = 0
	_pend = PackedFloat32Array()
	_ativo = false
	_acima = 0
	_cauda = 0
	_hist_i = 0
	_hist_n = 0
	_lp = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
	if _bloco.size() != BLOCO:
		_bloco.resize(BLOCO)

func _ler_mic() -> void:
	if _cap == null:
		return
	var n := mini(_cap.get_frames_available(), 8192)
	if n <= 0:
		return
	var fr := _cap.get_buffer(n)
	if fr.size() > 0:
		_entrada(fr, AudioServer.get_mix_rate())

func _ler_injecao() -> void:
	var agora := Time.get_ticks_usec()
	_inj_acc += (agora - _inj_us) * float(maxi(_inj_rate, 1)) / 1000000.0
	_inj_us = agora
	var n := int(_inj_acc)
	if n <= 0:
		return
	n = mini(n, maxi(_inj_rate, 1))      # no máximo 1 s por quadro
	_inj_acc -= n
	var fr: PackedVector2Array
	if _inj.size() >= n:
		fr = _inj.slice(0, n)
		_inj = _inj.slice(n)
	else:
		fr = _inj                        # acabou a fala injetada: o resto é silêncio (microfone ligado)
		var k := fr.size()
		fr.resize(n)
		for i in range(k, n):
			fr[i] = Vector2.ZERO
		_inj = PackedVector2Array()
	if _inj_rate != RATE:
		_passa_baixa(fr, float(_inj_rate))
	_entrada(fr, float(maxi(_inj_rate, 1)))

## passa-baixa em GDScript (só a fala injetada; o microfone usa o filtro do barramento)
func _passa_baixa(fr: PackedVector2Array, rate: float) -> void:
	if _lp_k.size() != 5 or absf(_lp_k[4] - rate) > 0.5:
		var w := TAU * 3600.0 / rate
		var al := sin(w) / (2.0 * 0.75)
		var c := cos(w)
		var a0 := 1.0 + al
		_lp_k = PackedFloat32Array([(1.0 - c) * 0.5 / a0, (1.0 - c) / a0, -2.0 * c / a0, (1.0 - al) / a0, rate])
	var b0 := _lp_k[0]
	var b1 := _lp_k[1]
	var a1 := _lp_k[2]
	var a2 := _lp_k[3]
	if _lp.size() != 8:
		_lp = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var x1 := _lp[0]
	var x2 := _lp[1]
	var y1 := _lp[2]
	var y2 := _lp[3]
	var u1 := _lp[4]
	var u2 := _lp[5]
	var z1 := _lp[6]
	var z2 := _lp[7]
	for i in fr.size():
		var v := fr[i]
		var x := (v.x + v.y) * 0.5
		var y := b0 * x + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		var z := b0 * y + b1 * u1 + b0 * u2 - a1 * z1 - a2 * z2
		u2 = u1
		u1 = y
		z2 = z1
		z1 = z
		fr[i] = Vector2(z, z)
	_lp = PackedFloat32Array([x1, x2, y1, y2, u1, u2, z1, z2])

## quadros do microfone (rate Hz, estéreo) → 8 kHz mono
func _entrada(fr: PackedVector2Array, rate: float) -> void:
	var n := fr.size()
	if n == 0:
		return
	if absf(rate - RATE) < 1.0:
		var s := PackedFloat32Array()
		s.resize(n)
		for i in n:
			var v := fr[i]
			s[i] = (v.x + v.y) * 0.5
		_amostras(s)
	else:
		_amostras(_decimar(fr, rate))

## reamostra para 8 kHz (interpolação linear; o passa-baixa já tirou o que serrilharia)
func _decimar(fr: PackedVector2Array, rate: float) -> PackedFloat32Array:
	var passo := rate / RATE
	var n := fr.size()
	var out := PackedFloat32Array()
	out.resize(int((n - _pos) / passo) + 2)
	var k := 0
	var p := _pos
	var lim := float(n - 1)
	while p < lim:
		var i := floori(p)
		var f := p - i
		var a := _ult
		if i >= 0:
			var va := fr[i]
			a = (va.x + va.y) * 0.5
		var vb := fr[i + 1]
		var b := (vb.x + vb.y) * 0.5
		out[k] = a + (b - a) * f
		k += 1
		p += passo
	_pos = p - n
	var vl := fr[n - 1]
	_ult = (vl.x + vl.y) * 0.5
	out.resize(k)
	return out

func _amostras(s: PackedFloat32Array) -> void:
	for i in s.size():
		var x := s[i]
		var y := x - _hp_x + HP_R * _hp_y
		_hp_x = x
		_hp_y = y
		_bloco[_bn] = y
		_bn += 1
		if _bn >= BLOCO:
			_bn = 0
			_fim_bloco()

## detector de voz (energia com histerese) + ganho automático + pacotes
func _fim_bloco() -> void:
	var soma := 0.0
	for i in BLOCO:
		var v := _bloco[i]
		soma += v * v
	var rms := sqrt(soma / BLOCO)
	# ruído de fundo = o menor rms dos últimos 2 s (a fala sempre tem buracos; ventilador/rua não).
	# Desce na hora; sobe devagar até esse mínimo (durante a fala mais devagar: vogal longa não vira ruído)
	if _hist.size() != JANELA:
		_hist.resize(JANELA)
		_hist_i = 0
		_hist_n = 0
	_hist[_hist_i] = rms
	_hist_i = (_hist_i + 1) % JANELA
	_hist_n = mini(_hist_n + 1, JANELA)
	var minimo := rms
	for i in _hist_n:
		minimo = minf(minimo, _hist[i])
	if rms < _ruido:
		_ruido = maxf(rms, RUIDO_MIN)
	elif minimo > _ruido:
		_ruido = minf(minf(_ruido * (1.01 if _ativo else 1.03), minimo), RUIDO_MAX)
	var liga := maxf(LIM_LIGA, _ruido * 3.2)
	var segue := maxf(LIM_SEGUE, _ruido * 2.0)
	if Time.get_ticks_msec() < _eco_ate:
		liga *= 2.0                      # os outros estão tocando no alto-falante: não dispara com o eco
		segue *= 1.5
	var acabou := false
	if _ativo:
		if rms >= segue:
			_cauda = CAUDA
		else:
			_cauda -= 1
			if _cauda <= 0:
				_ativo = false
				acabou = true
	else:
		_acima = _acima + 1 if rms >= liga else 0
		if _acima >= 2:
			_ativo = true
			_cauda = CAUDA
	if _ativo and rms >= segue:
		var alvo := clampf(AGC_ALVO / maxf(rms, 0.0001), 1.0, AGC_MAX)
		_ganho += (alvo - _ganho) * (0.2 if alvo < _ganho else 0.03)
	var g := _ganho
	var base := _pend.size()
	_pend.resize(base + BLOCO)
	for i in BLOCO:
		_pend[base + i] = clampf(_bloco[i] * g, -1.0, 1.0)
	if _ativo or acabou:
		_pico = maxf(_pico, rms * g)
	if _ativo:
		while _pend.size() >= PACOTE:
			_mandar(PACOTE)
	elif acabou:
		_mandar(_pend.size())
	elif _pend.size() > PRE:
		var tira := _pend.size() - PRE
		_pend = _pend.slice(tira)
		_pend_o += tira

func _pode_mandar() -> bool:
	return not na_partida or mic_alvo != "ninguem"

## manda as primeiras n amostras da fila
func _mandar(n: int) -> void:
	if n <= 0:
		return
	var trecho := _pend.slice(0, n)
	var o := _pend_o
	_pend = _pend.slice(n)
	_pend_o += n
	if not _pode_mandar():
		return
	var dados := codificar(trecho, _est)
	var pk := {"s": _seq, "l": _lado(_eu), "a": "t" if (not na_partida or mic_alvo == "todos") else "e",
		"d": Marshalls.raw_to_base64(dados)}
	if teste:
		pk["tt"] = int(Time.get_unix_time_from_system() * 1000.0)
		pk["o"] = o
	_seq += 1
	enviados += 1
	if is_instance_valid(_mq) and bool(_mq.get("connected")):
		_mq.call("publish", _pref + "voz/" + _eu, pk)

# ---------------------------------------------------------------- receber e tocar

func _ao_msg(topico: String, d: Dictionary) -> void:
	var raiz := _pref + "voz/"
	if _pref == "" or not topico.begins_with(raiz):
		return
	var pid := topico.substr(raiz.length())
	if pid == "" or pid == _eu or pid.length() > 48 or pid.contains("/"):
		return
	var sv: Variant = d.get("s")
	var dv: Variant = d.get("d")
	if not (sv is float or sv is int) or not (dv is String):
		return
	var b64: String = dv
	var nb := b64.length()
	if nb < 8 or nb > B64_MAX or nb % 4 != 0:
		return
	if _re_b64 == null:
		_re_b64 = RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	if _re_b64.search(b64) == null:
		return
	var dados := Marshalls.base64_to_raw(b64)
	if dados.size() < 5 or dados[2] > 88:
		return
	var lv: Variant = d.get("l", -1)
	var l := int(lv) if (lv is float or lv is int) else -1
	var av: Variant = d.get("a", "e")
	var a := "t" if (av is String and av == "t") else "e"
	recebidos += 1
	_receber(pid, int(sv), l, a, dados, d)

func _receber(pid: String, seq: int, l: int, a: String, dados: PackedByteArray, d: Dictionary) -> void:
	var agora := Time.get_ticks_msec()
	var pode := _pode_tocar(pid, l, a)
	var j: Jog = _jog.get(pid)
	var pcm := PackedVector2Array()
	if pode or teste:
		pcm = decodificar(dados)
	if teste:
		recebido.emit(pid, {"s": seq, "tt": d.get("tt", 0), "o": d.get("o", -1), "pcm": pcm, "tocou": pode, "a": a, "l": l})
	if j == null:
		if not pode:
			return
		if _jog.size() >= MAX_JOG:
			_tirar_mais_velho()
		j = Jog.new()
		j.pid = pid
		_jog[pid] = j
	# sequência: repetido/velho/fora de ordem fica de fora; pulo para trás grande ou 3 s parado = recomeçou
	if j.ult_s >= 0 and agora - j.ult_ms < 3000:
		var dif := seq - j.ult_s
		if dif <= 0 and dif >= -10:
			descartados += 1
			return
		if dif > 1 and dif <= 50:
			perdidos += dif - 1
	j.ult_s = seq
	j.ult_ms = agora
	j.lado = l
	j.a = a
	if not pode:
		_parar(j)
		return
	if j.tocando:
		_empurrar(j, pcm, agora)
	else:
		if j.espera_n == 0:
			j.espera_ms = agora
		j.espera.append(pcm)
		j.espera_n += pcm.size()
		while j.espera_n > FILA_MAX and j.espera.size() > 1:
			j.espera_n -= j.espera[0].size()
			j.espera.pop_front()
			cortes += 1

func _tirar_mais_velho() -> void:
	var velho := ""
	var t := 0
	for k in _jog.keys():
		var j: Jog = _jog[k]
		if velho == "" or j.ult_ms < t:
			velho = k
			t = j.ult_ms
	if velho != "":
		var j: Jog = _jog[velho]
		if is_instance_valid(j.player):
			j.player.queue_free()
		_jog.erase(velho)

func _lado(pid: String) -> int:
	if _lado_de.is_valid():
		var v: Variant = _lado_de.call(pid)
		if v is int or v is float:
			var l := int(v)
			if l >= 0:
				_lados[pid] = l
			return l
	return int(_lados.get(pid, -1))

## regras de quem toca (sala de espera: todos; partida: som_de e o "a" do pacote)
func _pode_tocar(pid: String, l: int, a: String) -> bool:
	if not som or mudos.has(pid):
		return false
	if not na_partida:
		return true
	if som_de == "ninguem":
		return false
	var meu := _lado(_eu)
	var dele := _lado(pid)
	if dele < 0:
		dele = l
	var mesmo := meu >= 0 and dele == meu
	if som_de == "todos":
		return mesmo or a == "t"
	return mesmo

func _empurrar(j: Jog, pcm: PackedVector2Array, agora: int) -> void:
	if j.pb == null or pcm.size() == 0:
		return
	var fila := j.cap - j.pb.get_frames_available()
	if fila + pcm.size() > FILA_MAX or not j.pb.can_push_buffer(pcm.size()):
		cortes += 1
		return
	j.pb.push_buffer(pcm)
	var fim := agora + int((fila + pcm.size()) / 8.0)
	j.niveis.append([fim, _nivel_de(pcm)])
	_eco_ate = maxi(_eco_ate, fim + 150)

func _comecar(j: Jog, agora: int) -> void:
	if not is_instance_valid(j.player):
		var g := AudioStreamGenerator.new()
		g.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
		g.mix_rate = RATE
		g.buffer_length = 1.0
		var p := AudioStreamPlayer.new()
		p.stream = g
		p.bus = BUS_VOZ if AudioServer.get_bus_index(BUS_VOZ) >= 0 else &"Master"
		add_child(p)
		j.player = p
		j.pb = null
	if j.pb == null or not j.player.playing:
		j.player.play()
		j.pb = j.player.get_stream_playback() as AudioStreamGeneratorPlayback
		if j.pb == null:
			_parar(j)
			return
		j.cap = j.pb.get_frames_available()
	j.tocando = true
	for pcm in j.espera:
		_empurrar(j, pcm, agora)
	j.espera.clear()
	j.espera_n = 0

func _parar(j: Jog) -> void:
	j.espera.clear()
	j.espera_n = 0
	j.tocando = false
	j.niveis.clear()
	j.parado_ms = Time.get_ticks_msec()
	if is_instance_valid(j.player) and j.player.playing:
		j.player.stop()
	j.pb = null

func _parar_todos() -> void:
	for j in _jog.values():
		_parar(j)

static func _nivel_de(pcm: PackedVector2Array) -> float:
	var n := pcm.size()
	if n == 0:
		return 0.0
	var soma := 0.0
	var k := 0
	for i in range(0, n, 4):
		var v := pcm[i].x
		soma += v * v
		k += 1
	return _nivel(sqrt(soma / maxi(k, 1)))

## rms → 0..1 (-50 dBFS → 0; -10 dBFS → 1), nunca abaixo de 0,05 enquanto tem voz
static func _nivel(rms: float) -> float:
	return clampf((20.0 * log(maxf(rms, 0.00001)) / log(10.0) + 50.0) / 40.0, 0.05, 1.0)

func _process(_dt: float) -> void:
	var agora := Time.get_ticks_msec()
	if mic:
		if _capturando:
			if _injetado:
				_ler_injecao()
			else:
				_ler_mic()
		elif not _pausado:
			if _pedindo and agora >= _prox_perm:
				_prox_perm = agora + 1000      # a resposta do Android pode não chegar: confere a cada 1 s
				if OS.get_name() == "Android" and PERM in OS.get_granted_permissions():
					_pedindo = false
			if not _pedindo or agora - _pedido_ms > 15000:
				_sincronizar_mic()
	elif _capturando:
		_fechar_mic()
	if _jog.is_empty() and agora < _prox_nivel:
		return
	for j in _jog.values():
		var jj: Jog = j
		if not jj.tocando:
			if jj.espera_n > 0 and agora - jj.espera_ms >= FOLGA_MS:
				_comecar(jj, agora)
		elif jj.pb == null or jj.cap - jj.pb.get_frames_available() <= 0:
			jj.tocando = false             # a fila esvaziou: a próxima fala espera a folga de novo
			jj.parado_ms = agora
	if agora >= _prox_regra:
		_prox_regra = agora + 250
		_conferir(agora)
	if agora >= _prox_nivel:
		_prox_nivel = agora + 100
		_niveis(agora)

## a cada 250 ms: regras mudaram (mudo, som, lado), tocador parado e jogador sumido
func _conferir(agora: int) -> void:
	var sair: Array[String] = []
	for k in _jog.keys():
		var j: Jog = _jog[k]
		if (j.tocando or j.espera_n > 0) and not _pode_tocar(j.pid, j.lado, j.a):
			_parar(j)
		if not j.tocando and j.espera_n == 0 and is_instance_valid(j.player) and j.player.playing \
				and agora - j.parado_ms > 1500:
			j.player.stop()                # sem fala: não gasta mixagem
			j.pb = null
		if agora - j.ult_ms > 15000 and not j.tocando and j.espera_n == 0:
			sair.append(String(k))
	for k in sair:
		var j: Jog = _jog[k]
		if is_instance_valid(j.player):
			j.player.queue_free()
		_jog.erase(k)

func _niveis(agora: int) -> void:
	if _capturando and _ativo and _pode_mandar():
		falando.emit(_eu, _nivel(_pico))
	_pico = 0.0
	for j in _jog.values():
		var jj: Jog = j
		while jj.niveis.size() > 0 and int(jj.niveis[0][0]) < agora:
			jj.niveis.pop_front()
		if jj.niveis.size() > 0 and jj.tocando:
			falando.emit(jj.pid, float(jj.niveis[0][1]))

# ---------------------------------------------------------------- IMA ADPCM (tabelas padrão)

static func _tabelas() -> void:
	if _dif.size() == 89 * 16:
		return
	_passo = PackedInt32Array(PASSOS)
	var dif := PackedInt32Array()
	var prox := PackedInt32Array()
	dif.resize(89 * 16)
	prox.resize(89 * 16)
	for i in 89:
		var st: int = PASSOS[i]
		for c in 16:
			var v := st >> 3
			if c & 4:
				v += st
			if c & 2:
				v += st >> 1
			if c & 1:
				v += st >> 2
			dif[i * 16 + c] = -v if c & 8 else v
			prox[i * 16 + c] = clampi(i + int(AJUSTE[c & 7]), 0, 88)
	_dif = dif
	_prox = prox

## pcm (-1..1, 8 kHz) → [previsão int16 LE, índice, 0] + códigos de 4 bits (o primeiro no nibble de baixo).
## est = [previsão, índice] continua de um pacote para o outro (cada pacote se decodifica sozinho).
static func codificar(pcm: PackedFloat32Array, est: Array) -> PackedByteArray:
	_tabelas()
	var n := pcm.size()
	var pred := clampi(int(est[0]), -32768, 32767) if est.size() > 0 else 0
	var idx := clampi(int(est[1]), 0, 88) if est.size() > 1 else 0
	var out := PackedByteArray()
	out.resize(4 + ((n + 1) >> 1))
	out[0] = pred & 255
	out[1] = (pred >> 8) & 255
	out[2] = idx
	out[3] = 0
	var o := 4
	var baixo := 0
	for i in n:
		var d := clampi(int(pcm[i] * 32767.0), -32768, 32767) - pred
		var c := 0
		if d < 0:
			c = 8
			d = -d
		var st := _passo[idx]
		if d >= st:
			c |= 4
			d -= st
		st >>= 1
		if d >= st:
			c |= 2
			d -= st
		st >>= 1
		if d >= st:
			c |= 1
		var k := idx * 16 + c
		pred = clampi(pred + _dif[k], -32768, 32767)
		idx = _prox[k]
		if i & 1 == 0:
			baixo = c
		else:
			out[o] = baixo | (c << 4)
			o += 1
	if n & 1 == 1:
		out[o] = baixo
	if est.size() >= 2:
		est[0] = pred
		est[1] = idx
	return out

## pacote → quadros (v, v) prontos para o gerador
static func decodificar(dados: PackedByteArray) -> PackedVector2Array:
	_tabelas()
	var nb := mini(dados.size() - 4, MAX_AMOSTRAS >> 1)
	if nb <= 0:
		return PackedVector2Array()
	var pred := dados[0] | (dados[1] << 8)
	if pred >= 32768:
		pred -= 65536
	var idx := mini(dados[2], 88)
	var out := PackedVector2Array()
	out.resize(nb * 2)
	var o := 0
	for j in nb:
		var by := dados[4 + j]
		var k := idx * 16 + (by & 15)
		pred = clampi(pred + _dif[k], -32768, 32767)
		idx = _prox[k]
		var v := pred / 32768.0
		out[o] = Vector2(v, v)
		k = idx * 16 + (by >> 4)
		pred = clampi(pred + _dif[k], -32768, 32767)
		idx = _prox[k]
		v = pred / 32768.0
		out[o + 1] = Vector2(v, v)
		o += 2
	return out
