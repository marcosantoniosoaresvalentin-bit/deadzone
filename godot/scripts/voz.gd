extends Node
## Voz das partidas: salinha (sala de espera e partida), Contra Squad (só a equipe), Clássico e Ranqueado (equipe a
## qualquer distância + TODOS: inimigos perto, até ALCANCE m, com o som vindo do lado deles).
## Captura, na ordem: plugin DzVoz do Android (microfone de chamada: o próprio celular tira o eco do alto-falante e o
## ruído, em 16 kHz) → entrada de áudio do Godot lida direto (AudioServer.get_input_frames: não passa pelo mixer,
## então não estala) → testes (injetar_pcm). Tudo vira 8 kHz mono → passa-alta 100 Hz → detector de voz com o ruído
## de fundo medido → expansor (abaixa o chiado entre as palavras) → ganho automático que nunca sobe o ruído →
## limitador suave → pré-ênfase → IMA ADPCM 4 bits em pacotes binários de 200 ms → MQTT.
## Rede (0.99.227): o servidor público aguenta uns 4-5 KB/s por conexão. A v2 (16 kHz em base64, 7 pacotes/s) mandava
## ~11 KB/s falando e o servidor segurava/perdia quase tudo; agora são ~4,4 KB/s (5 pacotes de ~870 bytes por segundo).
## Pacote: [bits: 1 = fim da fala, 2 = teste][seq u32] (+ teste: [hora s64][posição s32]) + ADPCM (cabeçalho de 4).
## Tópicos (P = prefixo da partida, lado = equipe ou "x"):
##   P + "v3/e/<lado>/<pid>"            só a equipe
##   P + "v3/t/<lado>/<célula>/<pid>"   todos: célula de CELULA m de quem fala ("g" na salinha e na sala de espera)
## Quem ouve assina a própria equipe sempre (os dois canais dela) e, com o som em TODOS, as células em volta.
## Cada jogador toca num AudioStreamGenerator de 8 kHz com folga que se ajusta à internet de cada um; pacote atrasado
## é coberto repetindo o último pedaço cada vez mais baixo (sem estalo).
## Leve para celular fraco: só arrays empacotados, nada é criado por amostra, e sem voz quase nada roda.

signal falando(pid: String, nivel: float)  # ~10x por segundo enquanto tem voz (pid == eu: o meu microfone)
signal mic_negado                          # Android recusou a permissão
signal recebido(pid: String, info: Dictionary)   # só com teste = true (tools/voz_test.gd)

const MQTT := preload("res://scripts/mqtt.gd")

const RATE := 8000             # Hz da voz (4 bits por amostra = 4000 bytes/s enquanto fala)
const CAPTURA := 16000         # Hz pedidos ao plugin DzVoz (a taxa testada nos aparelhos; vira 8 kHz aqui)
const VER := "v3/"             # versão dos tópicos (a v2 era 16 kHz em base64: mais que o dobro do que o servidor aguenta)
const TAXA_B_VOZ := 4600.0     # bytes/s da conexão da voz no limite de envio de mqtt.gd (5 pacotes de ~870 bytes/s)
const BLOCO := 160             # 20 ms: o detector de voz olha bloco a bloco
const PACOTE := 2400           # 300 ms por pacote (3,3 por segundo; 0.99.228): o servidor público conta mensagens por
                               # conexão (com 80 ms, 12,5 por segundo, a voz chegava segundos atrasada; 200 ms ainda
                               # somava 5 por segundo para cada um falando)
const PRE := 800               # guarda 100 ms antes do começo da fala (não come a 1ª sílaba)
const CAUDA := 20              # 400 ms de silêncio antes de parar de mandar
const MAX_AMOSTRAS := 2400     # maior pacote aceito (300 ms)
const PACOTE_MS := PACOTE * 1000 / RATE   # duração de um pacote: as janelas do tocador seguem esse tamanho
const JANELA_MS := PACOTE_MS + PACOTE_MS / 2   # sem pacote novo por mais que isso no meio da fala = furo
const ENFASE := 0.5            # pré-ênfase: o chiado do ADPCM fica embaixo da voz (agudo mais limpo)
const MAX_JOG := 16
const LIM_LIGA := 0.006        # rms mínimo para começar a fala (-44 dBFS)
const LIM_SEGUE := 0.004       # rms mínimo para a fala continuar
const RUIDO_MIN := 0.0003
const RUIDO_MAX := 0.06
const JANELA := 75             # 1,5 s de blocos: o menor rms dessa janela é o ruído de fundo
const AGC_ALVO := 0.16         # pico da fala em -16 dBFS depois do ganho automático
const AGC_MAX := 3.0
const RUIDO_TETO := 0.0035     # o ganho nunca deixa o ruído de fundo passar disso (-49 dBFS)
const LIMITE := 0.6            # acima disso o limitador arredonda (sem estourar)...
const TETO := 0.8              # ...até no máximo isso (com o +1,5 dB do barramento fica abaixo de 0 dBFS)
const RUIDO_INI_MAX := 0.012   # microfone abriu: o ruído de fundo começa do 1º bloco, até isso (-38 dBFS)
const FOLGA_INI := 140         # ms de fala guardados antes de começar a tocar
const FOLGA_MIN := 80
const FOLGA_MAX := 480
const PLC_G := [0.55, 0.3, 0.12]   # pacote atrasado: repete os últimos 20 ms com esses volumes
const ALCANCE := 15.0          # m: inimigo falando para TODOS
const ALCANCE_FOLGA := 3.0     # m a mais para não picotar quem está na beira
const PERTO := 5.0             # m: até aqui o inimigo fala no volume cheio
const CELULA := 40.0           # m: lado da célula dos tópicos de TODOS (2x2 células cobrem o alcance)
const BUS_VOZ := &"Voz"
const PERM := "android.permission.RECORD_AUDIO"
const PASSOS := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66,
	73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544,
	598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327,
	3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818,
	18500, 20350, 22385, 24623, 27086, 29794, 32767]
const AJUSTE := [-1, -1, -1, -1, 2, 4, 6, 8]

static var mudos := {}                     # pid -> true (vale entre telas)
static var volumes := {}                   # pid -> 0..1 (sem nada = 1; 0 = mudo)
static var _vol_antes := {}                # pid -> volume antes de mutar (volta ao desmutar)
static var _passo := PackedInt32Array()    # tabelas do ADPCM (montadas uma vez)
static var _dif := PackedInt32Array()      # [índice * 16 + código] -> diferença com sinal
static var _prox := PackedInt32Array()     # [índice * 16 + código] -> próximo índice
static var _dono: Node = null              # a voz que está com o microfone (só uma lê de cada vez)

var mic := false                           # microfone ligado
var som := true:                           # ouvir os outros
	set(v):
		som = v
		if not v:
			_parar_todos()
		_suja = true
var na_partida := false:                   # false: sala de espera (fala e ouve todos); true: mic_alvo/som_de
	set(v):
		na_partida = v
		_suja = true
var mic_alvo := "equipe"                   # "todos" | "equipe" | "ninguem"
var som_de := "equipe":                    # "todos" | "equipe" | "ninguem"
	set(v):
		som_de = v
		_suja = true
var modo := "sala":                        # "sala" (todos = sala inteira) | "br" (todos = inimigos perto) | "cs" (só equipe)
	set(v):
		modo = v
		_suja = true
var teste := false                         # testes: pacotes levam "tt"/"o" e sai o sinal recebido
var pos_de := Callable()                   # pid -> Vector3 (onde o jogador está) ou null
var minha_pos := Callable()                # () -> Vector3 ou null
var lista_equipe := Callable()             # () -> [[pid, nome], ...] parceiros de verdade (sem bots)
var fonte := ""                            # de onde vem o microfone: "dzvoz" | "godot" | "teste" | ""

var enviados := 0
var recebidos := 0
var perdidos := 0
var descartados := 0
var cortes := 0
var furos := 0                             # a fila de alguém secou no meio da fala (internet travou)
var remendos := 0                          # pedaços repetidos para cobrir pacote atrasado

## um jogador que fala: o tocador dele e a fila de pacotes
class Jog:
	var pid := ""
	var p2: AudioStreamPlayer = null       # parceiro (e salinha): som sem direção
	var p3: AudioStreamPlayer3D = null     # inimigo perto: som vem do lado dele
	var pb: AudioStreamGeneratorPlayback = null
	var cap := 0                           # quadros que cabem no gerador vazio
	var ult_s := -1
	var ult_ms := 0                        # chegada do último pacote
	var lado := -1                         # lado que veio no tópico
	var canal := "e"
	var inimigo := false
	var espera: Array[PackedVector2Array] = []
	var espera_n := 0
	var espera_ms := 0
	var tocando := false
	var fim := false                       # o último pacote da fala já chegou
	var furou := false
	var parado_ms := 0
	var niveis: Array = []                 # [ms em que o pacote acaba de tocar, nível]
	var folga := FOLGA_INI
	var plc := 0
	var plc_g := 1.0
	var tocou_ms := -100000                # último som empurrado (a folga do alcance vale até 1 s depois)
	var ult := PackedVector2Array()        # últimos 20 ms empurrados (para cobrir atraso)
	var de := 0.0                          # estado da de-ênfase

var _pref := ""
var _eu := ""
var _lado_de := Callable()
var _lados := {}                           # último lado conhecido (se o lado_de sumir)
var _mq: Node = null
var _jog := {}                             # pid -> Jog
var _seq := 0
var _est := [0, 0]                         # estado do codificador (previsão, índice)
var _suja := false                         # as assinaturas precisam ser refeitas
var _assin := {}                           # tópicos assinados
var _meu_topico := ""

var _plug: Object = null
var _plug_aec := false
var _capturando := false
var _pedindo := false
var _pedido_ms := 0
var _prox_perm := 0
var _pausado := false
var _injetado := false
var _inj := PackedFloat32Array()
var _inj_rate := 0
var _inj_us := 0
var _inj_acc := 0.0
var _taxa := 16000.0                       # taxa do que chega da captura
var _rs_k := PackedFloat32Array()          # passa-baixa antes de ir para 8 kHz: 3 biquads + taxa
var _rs_z := PackedFloat32Array()
var _rs_pos := 0.0
var _rs_ult := 0.0
var _hp_k := PackedFloat32Array()          # passa-alta de 100 Hz
var _hp_z := PackedFloat32Array()
var _bloco := PackedFloat32Array()
var _bn := 0
var _pend := PackedFloat32Array()
var _pend_o := 0
var _ruido := 0.002
var _nivel_fala := 0.0                     # pico recente da fala (ganho automático)
var _hist := PackedFloat32Array()          # rms dos últimos blocos (JANELA)
var _hist_i := 0
var _hist_n := 0
var _ativo := false
var _acima := 0
var _cauda := 0
var _ganho := 1.0
var _g_ant := 1.0                          # ganho no fim do bloco anterior (rampa sem degrau)
var _exp := 1.0                            # expansor
var _enf := 0.0                            # pré-ênfase: última amostra
var _pico := 0.0
var _eco_ate := 0
var _prox_nivel := 0
var _prox_regra := 0
var _conectar_em := 0           # ms (relógio do jogo) em que a conexão da voz pode abrir; 0 = não está esperando
var _espera_ini := 0
var _rede_ok := Callable()      # a rede da partida já conectou?

func _ready() -> void:
	_bloco.resize(BLOCO)
	_hp_k = _biquad(100.0, float(RATE), 0.7071, true)
	_hp_z = PackedFloat32Array([0, 0, 0, 0])

## liga na partida: P (prefixo dos tópicos), o meu id e quem diz o lado (equipe) de cada jogador.
## espera_ms > 0: a conexão da voz só abre depois desse tempo E da rede da partida conectar (rede_ok): no começo da
## partida o celular não abre duas conexões no mesmo instante (o servidor público recusa conexões demais de uma vez, e
## a rede do jogo é a que importa). Botões, microfone e lista já funcionam na espera
## alguém da partida está com o microfone ligado? (Clássico/Contra Squad: sem ninguém a conexão da voz nem abre — uma
## conexão a menos no servidor; o primeiro que ligar abre a de todos)
var quer_voz := Callable()
var _caiu_ms := 0
var _quieto_ms := 0
var _fala_ms := 0

func ligar(prefixo: String, eu: String, lado_de: Callable, espera_ms := 0, rede_ok := Callable()) -> void:
	_fechar_rede()
	_pref = prefixo
	_eu = eu
	_lado_de = lado_de
	if _pref == "" or _eu == "":
		return
	_seq = randi() % 1000000
	_bus_voz()
	if espera_ms > 0:
		_espera_ini = Time.get_ticks_msec()
		_conectar_em = _espera_ini + espera_ms
		_rede_ok = rede_ok
		return
	_conectar()

## chegou a hora da conexão que esperava (_process)? Com a rede da partida caída continua esperando: antes abria
## depois de 20 s assim mesmo, mais uma conexão tentando entrar enquanto o servidor recusava a da partida (e a voz sem
## a partida não serve). A da partida entrando, a da voz abre logo depois
func _ver_espera(agora: int) -> void:
	if agora < _conectar_em:
		return
	var ok := true
	if _rede_ok.is_valid():
		ok = bool(_rede_ok.call())
	if ok and not mic and quer_voz.is_valid() and not bool(quer_voz.call()):
		ok = false                                  # ninguém com o microfone ligado: espera (sem conexão à toa)
	if ok:
		_conectar()

## com a voz aberta: a rede da partida caiu (2 s) — fecha a da voz e abre de novo 2,5-6 s depois que a da partida voltar
## (não reconectam juntas: o servidor recusa entradas demais de uma vez). Ninguém com microfone há 60 s: fecha também
func _vigia_rede(agora: int) -> void:
	if _rede_ok.is_valid() and not bool(_rede_ok.call()):
		if _caiu_ms == 0:
			_caiu_ms = agora
		elif agora - _caiu_ms > 2000:
			_reabre_depois(agora)
		return
	_caiu_ms = 0
	if quer_voz.is_valid() and not mic and not bool(quer_voz.call()):
		if _quieto_ms == 0:
			_quieto_ms = agora
		elif agora - _quieto_ms > 60000:
			_reabre_depois(agora)
	else:
		_quieto_ms = 0

func _reabre_depois(agora: int) -> void:
	_caiu_ms = 0
	_quieto_ms = 0
	if is_instance_valid(_mq):
		_mq.call("encerrar")
		_mq.queue_free()
	_mq = null
	_assin.clear()
	_meu_topico = ""
	_conectar_em = agora + 2500 + absi(hash(_eu + str(Time.get_ticks_usec()))) % 3500

## abre a conexão da voz
func _conectar() -> void:
	_conectar_em = 0                           # (_rede_ok fica: a rede da partida caindo fecha a voz até ela voltar)
	if _pref == "" or _eu == "" or is_instance_valid(_mq):
		return
	var mq: Node = MQTT.new()
	mq.set("compartilhar", false)              # conexão própria (o limite de envio de mqtt.gd vale por conexão)
	mq.set("tipo_envio", 2)                    # pacote que esperou demais na fila do limite é jogado fora (voz atrasada não serve)
	mq.set("binario", true)                    # pacote binário (sem JSON nem base64: 25% menor)
	mq.set("taxa_b", TAXA_B_VOZ)
	mq.set("so_pong", true)                    # chega voz dos outros sem parar: conexão travada só aparece pelo ping
	mq.set("ip_semente", _pref)                # todos da partida pelo mesmo endereço do servidor
	mq.set("on_message", _ao_msg)
	mq.set("on_connected", _ao_conectar)
	add_child(mq)
	mq.call("start", "dzv_" + _eu + "_" + str(randi() % 100000))
	_mq = mq

## o meu id (o que foi passado no ligar)
func meu_pid() -> String:
	return _eu

func _ao_conectar() -> void:
	_assin.clear()                 # conexão nova: o servidor esqueceu as assinaturas
	_suja = true
	_assinar()

## o app tem microfone (plugin do Android ou entrada de áudio ligada) e a plataforma tem placa de som
func pode_mic() -> bool:
	if _injetado:
		return true
	if Engine.has_singleton("DzVoz"):
		return true
	if not bool(ProjectSettings.get_setting("audio/driver/enable_input", false)):
		return false
	return AudioServer.get_driver_name() != "Dummy"

## TODOS existe neste modo? (Contra Squad: só a equipe)
func pode_todos() -> bool:
	return modo != "cs"

## liga/desliga o microfone (no Android pede a permissão na primeira vez)
func ligar_mic(v: bool) -> void:
	if not v:
		mic = false
		_pedindo = false
		_fechar_mic()
		_inj = PackedFloat32Array()
		return
	if not pode_mic():
		mic = false
		return
	mic = true
	_sincronizar_mic()
	if is_instance_valid(_mq):
		_mq.call("conferir")                   # vai falar: confere já se a conexão da voz ainda vive (7 s)

func mutar(pid: String, v: bool) -> void:
	if v:
		if not mudos.has(pid) and volume(pid) > 0.0:
			_vol_antes[pid] = volume(pid)   # barra no fim não apaga o volume de antes
		mudos[pid] = true
		var j: Jog = _jog.get(pid)
		if j != null:
			_parar(j)
	else:
		mudos.erase(pid)
		if volume(pid) <= 0.0:
			volumes[pid] = maxf(float(_vol_antes.get(pid, 1.0)), 0.25)

func esta_mudo(pid: String) -> bool:
	return mudos.has(pid) or volume(pid) <= 0.0

## volume de um jogador (0..1)
static func volume(pid: String) -> float:
	return clampf(float(volumes.get(pid, 1.0)), 0.0, 1.0)

## barra de volume do jogador: no fim (0) fica mudo; subindo de novo desmuta
func definir_volume(pid: String, v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if v < 0.02:
		volumes[pid] = 0.0
		mutar(pid, true)
		return
	volumes[pid] = v
	_vol_antes[pid] = v
	if mudos.has(pid):
		mudos.erase(pid)
	var j: Jog = _jog.get(pid)
	if j != null:
		_aplicar_volume(j)

## parceiros que podem falar comigo (para o menu do som): [[pid, nome], ...]
func equipe() -> Array:
	if lista_equipe.is_valid():
		var r: Variant = lista_equipe.call()
		if r is Array:
			return r
	return []

func desligar() -> void:
	ligar_mic(false)
	_fechar_rede()
	_pref = ""

## para os testes: o que está acontecendo
func estado() -> Dictionary:
	var js := {}
	for k in _jog.keys():
		var j: Jog = _jog[k]
		js[k] = {"tocando": j.tocando, "folga": j.folga, "inimigo": j.inimigo, "fila": j.espera_n,
			"vol": _vol_final(j), "p3": is_instance_valid(j.p3)}
	return {"fonte": fonte, "capturando": _capturando, "ativo": _ativo, "ruido": _ruido, "ganho": _ganho,
		"assin": _assin.keys(), "topico": _topico_meu(), "jog": js, "enviados": enviados, "recebidos": recebidos,
		"perdidos": perdidos, "descartados": descartados, "cortes": cortes, "furos": furos, "remendos": remendos}

func _fechar_rede() -> void:
	_conectar_em = 0
	_rede_ok = Callable()
	for j in _jog.values():
		_soltar(j)
	_jog.clear()
	_assin.clear()
	_meu_topico = ""
	if is_instance_valid(_mq):
		_mq.call("encerrar")
		_mq.queue_free()
	_mq = null

func _soltar(j: Jog) -> void:
	if is_instance_valid(j.p2):
		j.p2.queue_free()
	if is_instance_valid(j.p3):
		j.p3.queue_free()
	j.p2 = null
	j.p3 = null
	j.pb = null

## testes: fala sintética no lugar do microfone (entra no ritmo real, como se viesse do microfone)
func injetar_pcm(frames: PackedVector2Array, rate: int) -> void:
	_injetado = true
	if rate < 1000 or rate > 192000:
		return
	if rate != _inj_rate:
		_inj = PackedFloat32Array()
		_inj_rate = rate
		_zerar_entrada()
	var base := _inj.size()
	_inj.resize(base + frames.size())
	for i in frames.size():
		var v := frames[i]
		_inj[base + i] = (v.x + v.y) * 0.5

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
	_abrir_captura()

func _ao_permissao(perm: String, ok: bool) -> void:
	if not perm.ends_with("RECORD_AUDIO"):
		return
	_pedindo = false
	if ok:
		_sincronizar_mic()
	elif mic:
		mic = false
		mic_negado.emit()

## abre o microfone: plugin do Android → entrada do Godot (false: não deu, ou outra voz está com ele)
func _abrir_captura() -> bool:
	if is_instance_valid(_dono) and _dono != self:
		return false                   # outra tela ainda está com o microfone: tenta de novo depois
	if Engine.has_singleton("DzVoz"):
		_plug = Engine.get_singleton("DzVoz")
		var ok: Variant = _plug.call("abrir", CAPTURA)
		if ok is bool and ok:
			_taxa = float(CAPTURA)
			_plug_aec = false
			var inf: Variant = JSON.parse_string(str(_plug.call("info")))
			if inf is Dictionary:
				var tx: Variant = (inf as Dictionary).get("taxa")
				if (tx is float or tx is int) and int(tx) >= 8000:
					_taxa = float(tx)
				_plug_aec = (inf as Dictionary).get("aec") == true
			return _capturou("dzvoz")
	if bool(ProjectSettings.get_setting("audio/driver/enable_input", false)) and AudioServer.get_driver_name() != "Dummy":
		AudioServer.set_input_device_active(false)   # uma abertura que falhou deixa o servidor preso em "ligado"
		if AudioServer.set_input_device_active(true) == OK:
			_taxa = AudioServer.get_input_mix_rate()
			if _taxa < 8000.0:
				_taxa = AudioServer.get_mix_rate()
			var velho := AudioServer.get_input_frames_available()
			if velho > 0:
				AudioServer.get_input_frames(velho)     # o que ficou guardado de antes não vale
			return _capturou("godot")
		AudioServer.set_input_device_active(false)
	mic = false
	return false

func _capturou(f: String) -> bool:
	fonte = f
	_dono = self
	_capturando = true
	_zerar_entrada()
	return true

func _abrir_injecao() -> void:
	_inj_us = Time.get_ticks_usec()
	_inj_acc = 0.0
	_taxa = float(maxi(_inj_rate, 1))
	fonte = "teste"
	_capturando = true
	_zerar_entrada()

func _fechar_mic() -> void:
	if not _capturando:
		return
	_capturando = false
	if _ativo:
		_ativo = false
		var n := _pend.size()
		var nf := mini(RATE / 50, n)   # sai suave em 20 ms (desligou no meio da palavra: sem estalo)
		for i in nf:
			_pend[n - nf + i] *= 1.0 - float(i + 1) / nf
		_mandar(n, true)               # o resto da fala
	_pend = PackedFloat32Array()
	if fonte == "dzvoz" and _plug != null:
		_plug.call("fechar")
	elif fonte == "godot":
		AudioServer.set_input_device_active(false)
	fonte = ""
	if _dono == self:
		_dono = null

func _zerar_entrada() -> void:
	_rs_pos = 0.0
	_rs_ult = 0.0
	_rs_z = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	_hp_z = PackedFloat32Array([0, 0, 0, 0])
	_bn = 0
	_pend = PackedFloat32Array()
	_ativo = false
	_acima = 0
	_cauda = 0
	_hist_i = 0
	_hist_n = 0
	_exp = 1.0
	_g_ant = _ganho
	_enf = 0.0
	if _bloco.size() != BLOCO:
		_bloco.resize(BLOCO)

## o que chegou do microfone desde o último quadro
func _ler() -> void:
	if fonte == "dzvoz":
		for _i in 4:                   # quadro demorado: esvazia o que juntou (até 4 x 4096)
			var a: Variant = _plug.call("ler", 4096)
			if not (a is PackedFloat32Array) or (a as PackedFloat32Array).is_empty():
				break
			_entrada(a, _taxa)
			if (a as PackedFloat32Array).size() < 4096:
				break
	elif fonte == "godot":
		var n := mini(AudioServer.get_input_frames_available(), 16384)
		if n > 0:
			var fr := AudioServer.get_input_frames(n)
			var s := PackedFloat32Array()
			s.resize(fr.size())
			for i in fr.size():
				var v := fr[i]
				s[i] = (v.x + v.y) * 0.5
			_entrada(s, _taxa)
	elif fonte == "teste":
		_ler_injecao()

func _ler_injecao() -> void:
	var agora := Time.get_ticks_usec()
	_inj_acc += (agora - _inj_us) * float(maxi(_inj_rate, 1)) / 1000000.0
	_inj_us = agora
	var n := int(_inj_acc)
	if n <= 0:
		return
	n = mini(n, maxi(_inj_rate, 1))      # no máximo 1 s por quadro
	_inj_acc -= n
	var s: PackedFloat32Array
	if _inj.size() >= n:
		s = _inj.slice(0, n)
		_inj = _inj.slice(n)
	else:
		s = _inj                         # acabou a fala injetada: o resto é silêncio (microfone ligado)
		var k := s.size()
		s.resize(n)
		for i in range(k, n):
			s[i] = 0.0
		_inj = PackedFloat32Array()
	_entrada(s, float(maxi(_inj_rate, 1)))

## mono na taxa do microfone → 8 kHz
func _entrada(s: PackedFloat32Array, taxa: float) -> void:
	if s.is_empty():
		return
	if absf(taxa - RATE) < 1.0:
		_amostras(s)
	else:
		_amostras(_para_rate(s, taxa))

## coeficientes de um biquad (passa-baixa ou passa-alta): [b0, b1, b2, a1, a2]
static func _biquad(f0: float, fs: float, q: float, alta: bool) -> PackedFloat32Array:
	var w := TAU * f0 / fs
	var c := cos(w)
	var al := sin(w) / (2.0 * q)
	var a0 := 1.0 + al
	if alta:
		return PackedFloat32Array([(1.0 + c) * 0.5 / a0, -(1.0 + c) / a0, (1.0 + c) * 0.5 / a0, -2.0 * c / a0, (1.0 - al) / a0])
	return PackedFloat32Array([(1.0 - c) * 0.5 / a0, (1.0 - c) / a0, (1.0 - c) * 0.5 / a0, -2.0 * c / a0, (1.0 - al) / a0])

## reamostra para RATE: passa-baixa de 6ª ordem (Butterworth, 3,6 kHz) e interpolação linear
func _para_rate(s: PackedFloat32Array, taxa: float) -> PackedFloat32Array:
	var n := s.size()
	if taxa > RATE:
		if _rs_k.size() != 16 or absf(_rs_k[15] - taxa) > 0.5:
			var fc := minf(RATE * 0.45, taxa * 0.42)
			_rs_k = _biquad(fc, taxa, 0.5176, false)
			_rs_k.append_array(_biquad(fc, taxa, 0.7071, false))
			_rs_k.append_array(_biquad(fc, taxa, 1.9319, false))
			_rs_k.append(taxa)
			_rs_z = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
		var b0 := _rs_k[0]
		var b1 := _rs_k[1]
		var a1 := _rs_k[3]
		var a2 := _rs_k[4]
		var c0 := _rs_k[5]
		var c1 := _rs_k[6]
		var d1 := _rs_k[8]
		var d2 := _rs_k[9]
		var e0 := _rs_k[10]
		var e1 := _rs_k[11]
		var f1 := _rs_k[13]
		var f2 := _rs_k[14]
		var x1 := _rs_z[0]
		var x2 := _rs_z[1]
		var y1 := _rs_z[2]
		var y2 := _rs_z[3]
		var u1 := _rs_z[4]
		var u2 := _rs_z[5]
		var z1 := _rs_z[6]
		var z2 := _rs_z[7]
		var v1 := _rs_z[8]
		var v2 := _rs_z[9]
		var w1 := _rs_z[10]
		var w2 := _rs_z[11]
		for i in n:
			var x := s[i]
			var y := b0 * (x + x2) + b1 * x1 - a1 * y1 - a2 * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			var z := c0 * (y + u2) + c1 * u1 - d1 * z1 - d2 * z2
			u2 = u1
			u1 = y
			z2 = z1
			z1 = z
			var w := e0 * (z + v2) + e1 * v1 - f1 * w1 - f2 * w2
			v2 = v1
			v1 = z
			w2 = w1
			w1 = w
			s[i] = w
		_rs_z = PackedFloat32Array([x1, x2, y1, y2, u1, u2, z1, z2, v1, v2, w1, w2])
	var passo := taxa / RATE
	var out := PackedFloat32Array()
	out.resize(int((n - _rs_pos) / passo) + 2)
	var k := 0
	var p := _rs_pos
	var lim := float(n - 1)
	while p < lim:
		var i := floori(p)
		var f := p - i
		var a := _rs_ult if i < 0 else s[i]
		out[k] = a + (s[i + 1] - a) * f
		k += 1
		p += passo
	_rs_pos = p - n
	_rs_ult = s[n - 1]
	out.resize(k)
	return out

## 8 kHz mono: passa-alta e blocos de 20 ms
func _amostras(s: PackedFloat32Array) -> void:
	var b0 := _hp_k[0]
	var b1 := _hp_k[1]
	var a1 := _hp_k[3]
	var a2 := _hp_k[4]
	var x1 := _hp_z[0]
	var x2 := _hp_z[1]
	var y1 := _hp_z[2]
	var y2 := _hp_z[3]
	for i in s.size():
		var x := s[i]
		var y := b0 * (x + x2) + b1 * x1 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		_bloco[_bn] = y
		_bn += 1
		if _bn >= BLOCO:
			_bn = 0
			_fim_bloco()
	_hp_z = PackedFloat32Array([x1, x2, y1, y2])

## detector de voz (energia com histerese) + expansor + ganho automático + limitador + pacotes
func _fim_bloco() -> void:
	var soma := 0.0
	for i in BLOCO:
		var v := _bloco[i]
		soma += v * v
	var rms := sqrt(soma / BLOCO)
	# ruído de fundo = o menor rms dos últimos 1,5 s (a fala sempre tem buracos; ventilador/rua não).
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
	if _hist_n == 1:
		# microfone acabou de abrir: começa do ruído de agora (num lugar barulhento não manda ruído até a 1ª frase)
		_ruido = clampf(rms, RUIDO_MIN, RUIDO_INI_MAX)
	elif rms < _ruido:
		_ruido = maxf(rms, RUIDO_MIN)
	elif minimo > _ruido:
		var sobe := 1.01 if _ativo else 1.04
		if _hist_n >= JANELA and minimo > _ruido * 1.6:
			sobe = 1.1                   # 1,5 s inteiros bem acima: o fundo ficou mais barulhento
		_ruido = minf(minf(_ruido * sobe, minimo), RUIDO_MAX)
	var liga := maxf(LIM_LIGA, _ruido * 3.2)
	var segue := maxf(LIM_SEGUE, _ruido * 2.0)
	if Time.get_ticks_msec() < _eco_ate:
		# os outros estão tocando no alto-falante: não dispara com o eco (com o eco tirado pelo celular, menos)
		liga *= 1.4 if _plug_aec else 2.0
		segue *= 1.2 if _plug_aec else 1.5
	var comecou := false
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
		if _acima >= 2 or rms >= liga * 2.5:
			_ativo = true
			_cauda = CAUDA
			_acima = 0
			comecou = true
			var ag := Time.get_ticks_msec()
			if ag - _fala_ms > 5000 and is_instance_valid(_mq):
				_mq.call("conferir")           # primeira fala depois de um tempo calado: a conexão ainda vive?
			_fala_ms = ag
	# ganho automático: só aprende com a fala, e nunca sobe o ruído de fundo acima de RUIDO_TETO
	if _ativo and rms >= segue:
		_nivel_fala = maxf(rms, _nivel_fala * 0.97)   # pico da fala (cai 0,26 dB por bloco)
		var alvo := clampf(AGC_ALVO / maxf(_nivel_fala, 0.0001), 0.5, AGC_MAX)
		alvo = minf(alvo, maxf(1.0, RUIDO_TETO / maxf(_ruido, RUIDO_MIN)))
		var k := 0.25 if alvo < _ganho else (0.08 if alvo > _ganho * 1.5 else 0.04)
		_ganho += (alvo - _ganho) * k
	# expansor: perto do ruído de fundo abaixa (o chiado some entre as palavras); abre na hora, fecha devagar
	var lim_exp := _ruido * 3.0
	var e_alvo := clampf(rms / maxf(lim_exp, 0.00001), 0.2, 1.0) if rms < lim_exp else 1.0
	_exp = e_alvo if e_alvo > _exp else maxf(e_alvo, _exp * 0.72)
	var g1 := _ganho * _exp
	var g := _g_ant
	var dg := (g1 - g) / BLOCO
	_g_ant = g1
	var base := _pend.size()
	_pend.resize(base + BLOCO)
	for i in BLOCO:
		g += dg
		var v := _bloco[i] * g
		var a := absf(v)
		if a > LIMITE:
			var w := LIMITE + (TETO - LIMITE) * tanh((a - LIMITE) / (TETO - LIMITE))
			v = w if v > 0.0 else -w
		_pend[base + i] = v
	if _ativo or acabou:
		_pico = maxf(_pico, rms * g1)
	if comecou:
		var nf := mini(RATE / 100, _pend.size())    # entra suave (10 ms) (a gravação de antes começa no meio do ruído)
		for i in nf:
			_pend[i] *= float(i) / nf
		_enf = 0.0
	if _ativo:
		while _pend.size() >= PACOTE:
			_mandar(PACOTE, false)
	elif acabou:
		var n := _pend.size()
		var nf := mini(RATE / 50, n)         # sai suave (20 ms)
		for i in nf:
			_pend[n - nf + i] *= 1.0 - float(i + 1) / nf
		_mandar(n, true)
	elif _pend.size() > PRE:
		var tira := _pend.size() - PRE
		_pend = _pend.slice(tira)
		_pend_o += tira

func _pode_mandar() -> bool:
	return _pref != "" and (not na_partida or mic_alvo != "ninguem")

## a célula (de CELULA m) em que estou, para os tópicos de TODOS no Clássico/Ranqueado
func _celula(p: Vector3) -> String:
	return "%d_%d" % [floori(p.x / CELULA), floori(p.z / CELULA)]

func _minha() -> Variant:
	if minha_pos.is_valid():
		var p: Variant = minha_pos.call()
		if p is Vector3:
			return p
	return null

## onde a minha voz sai agora
func _topico_meu() -> String:
	var l := _lado(_eu)
	var ls := str(l) if l >= 0 else "x"
	if na_partida and (mic_alvo != "todos" or modo == "cs"):
		return _pref + VER + "e/" + ls + "/" + _eu
	var cel := "g"
	if na_partida and modo == "br":
		var p: Variant = _minha()
		if p is Vector3:
			cel = _celula(p)
	return _pref + VER + "t/" + ls + "/" + cel + "/" + _eu

## manda as primeiras n amostras da fila (fim: último pacote da fala)
func _mandar(n: int, fim: bool) -> void:
	if n <= 0:
		return
	var trecho := _pend.slice(0, n)
	var o := _pend_o
	_pend = _pend.slice(n)
	_pend_o += n
	if not _pode_mandar():
		return
	var ant := _enf
	for i in trecho.size():
		var x := trecho[i]
		trecho[i] = x - ENFASE * ant
		ant = x
	_enf = ant
	var dados := codificar(trecho, _est)
	var pk := PackedByteArray()
	pk.resize(17 if teste else 5)
	pk[0] = (1 if fim else 0) | (2 if teste else 0)
	pk.encode_u32(1, _seq)
	if teste:
		pk.encode_s64(5, int(Time.get_unix_time_from_system() * 1000.0))
		pk.encode_s32(13, o)
	pk.append_array(dados)
	_seq += 1
	enviados += 1
	if is_instance_valid(_mq) and bool(_mq.get("connected")):
		var t := _topico_meu()
		if t != _meu_topico:
			var pe: Dictionary = _mq.get("pula_eco")
			pe.erase(_meu_topico)
			pe[t] = []                 # a minha fala voltando do servidor nem é lida
			_meu_topico = t
		_mq.call("publish_bytes", t, pk)

# ---------------------------------------------------------------- assinaturas

## células em volta de mim que cobrem o alcance de TODOS (até 2 x 2)
func _celulas_perto() -> Array[String]:
	var r: Array[String] = []
	var p: Variant = _minha()
	if not (p is Vector3):
		return r
	var v: Vector3 = p
	var a := ALCANCE + ALCANCE_FOLGA
	for cx in range(floori((v.x - a) / CELULA), floori((v.x + a) / CELULA) + 1):
		for cz in range(floori((v.z - a) / CELULA), floori((v.z + a) / CELULA) + 1):
			r.append("%d_%d" % [cx, cz])
	return r

## assina o que eu ouço e solta o resto (roda a cada 250 ms e quando muda alguma regra)
func _assinar() -> void:
	_suja = false
	if _pref == "" or not is_instance_valid(_mq) or not bool(_mq.get("connected")):
		return
	var quer := {}
	if som and (not na_partida or som_de != "ninguem"):
		if not na_partida:
			quer[_pref + VER + "t/+/+/+"] = true
		else:
			var l := _lado(_eu)
			var ls := str(l) if l >= 0 else "x"
			if (modo == "cs" or modo == "br") and lista_equipe.is_valid():
				# cada parceiro no tópico dele: o curinga trazia de volta a minha própria fala (download dobrado)
				for it in equipe():
					var pid := String((it as Array)[0]) if it is Array and not (it as Array).is_empty() else ""
					if pid != "" and pid != _eu:
						quer[_pref + VER + "e/" + ls + "/" + pid] = true
						if modo != "cs":
							quer[_pref + VER + "t/" + ls + "/+/" + pid] = true
			else:
				quer[_pref + VER + "e/" + ls + "/+"] = true
				quer[_pref + VER + "t/" + ls + "/+/+"] = true
			if som_de == "todos" and modo != "cs":
				if modo == "br":
					for c in _celulas_perto():
						quer[_pref + VER + "t/+/" + c + "/+"] = true
				else:
					quer[_pref + VER + "t/+/g/+"] = true
	for t in _assin.keys():
		if not quer.has(t):
			_mq.call("unsubscribe", t)
			_assin.erase(t)
	var novos: Array = []
	for t in quer.keys():
		if not _assin.has(t):
			novos.append(t)
			_assin[t] = true
	if novos.size() == 1:
		_mq.call("subscribe", novos[0])
	elif novos.size() > 1:
		_mq.call("subscribe_many", novos)              # um pacote só

# ---------------------------------------------------------------- receber e tocar

func _ao_msg(topico: String, d: Variant) -> void:
	var raiz := _pref + VER
	if _pref == "" or not topico.begins_with(raiz):
		return
	var partes := topico.substr(raiz.length()).split("/")
	var canal := ""
	var pid := ""
	var ls := ""
	if partes.size() == 3 and partes[0] == "e":
		canal = "e"
		ls = partes[1]
		pid = partes[2]
	elif partes.size() == 4 and partes[0] == "t":
		canal = "t"
		ls = partes[1]
		pid = partes[3]
	else:
		return
	if pid == "" or pid == _eu or pid.length() > 48:
		return
	var l := ls.to_int() if ls.is_valid_int() else -1
	if not (d is PackedByteArray):
		return
	var pk: PackedByteArray = d
	if pk.size() < 10:
		return
	var bits := pk[0]
	var ini := 5
	var info := {}
	if bits & 2:
		if pk.size() < 22:
			return
		info["tt"] = pk.decode_s64(5)
		info["o"] = pk.decode_s32(13)
		ini = 17
	var dados := pk.slice(ini)
	if dados.size() < 5 or dados[2] > 88 or (dados.size() - 4) * 2 > MAX_AMOSTRAS:
		return
	recebidos += 1
	_receber(pid, int(pk.decode_u32(1)), l, canal, dados, bits & 1 == 1, info)

func _receber(pid: String, seq: int, l: int, canal: String, dados: PackedByteArray, fim: bool, d: Dictionary) -> void:
	var agora := Time.get_ticks_msec()
	var j: Jog = _jog.get(pid)
	var pode := _pode_tocar(pid, l, canal, j)
	if j == null:
		if not pode and not teste:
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
	var novo := not j.tocando and j.espera_n == 0
	if novo:
		j.de = 0.0                     # começo de fala
		j.fim = false
	j.ult_s = seq
	j.ult_ms = agora
	j.lado = l
	j.canal = canal
	var pcm := PackedVector2Array()
	if pode or teste:
		pcm = _decodificar_para(j, dados)
	if teste:
		recebido.emit(pid, {"s": seq, "tt": d.get("tt", 0), "o": d.get("o", -1), "pcm": pcm, "tocou": pode,
			"canal": canal, "l": l, "f": fim})
	if not pode:
		_parar(j)
		return
	j.inimigo = _inimigo(pid, l)
	if fim:
		j.fim = true
	if j.tocando:
		_empurrar(j, pcm, agora)
	else:
		if j.espera_n == 0:
			j.espera_ms = agora
		j.espera.append(pcm)
		j.espera_n += pcm.size()
		var lim := int((FOLGA_MAX + PACOTE_MS + 100) * RATE / 1000.0)
		while j.espera_n > lim and j.espera.size() > 1:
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
		_soltar(_jog[velho])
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

func _mesmo_lado(pid: String, l: int) -> bool:
	var meu := _lado(_eu)
	var dele := _lado(pid)
	if dele < 0:
		dele = l
	return meu >= 0 and dele == meu

func _inimigo(pid: String, l: int) -> bool:
	return na_partida and modo == "br" and not _mesmo_lado(pid, l)

func _dist(pid: String) -> float:
	if not pos_de.is_valid():
		return INF
	var p: Variant = pos_de.call(pid)
	var m: Variant = _minha()
	if p is Vector3 and m is Vector3:
		return (p as Vector3).distance_to(m)
	return INF

## regras de quem toca. Sala de espera: todos. Partida: parceiro sempre (qualquer distância, os dois canais);
## quem não é parceiro só falando para TODOS, com o meu som em TODOS e fora do Contra Squad; no Clássico/Ranqueado
## ainda tem que estar perto (ALCANCE m; quem já está tocando tem um pouco mais de folga)
func _pode_tocar(pid: String, l: int, canal: String, j: Jog) -> bool:
	if not som or mudos.has(pid) or volume(pid) <= 0.0:
		return false
	if not na_partida:
		return true
	if som_de == "ninguem":
		return false
	if _mesmo_lado(pid, l):
		return true
	if canal != "t" or som_de != "todos" or modo == "cs":
		return false
	if modo == "br":
		var recente := j != null and (j.tocando or Time.get_ticks_msec() - j.tocou_ms < 1000)
		var folga := ALCANCE_FOLGA if recente else 0.0
		return _dist(pid) <= ALCANCE + folga
	return true

## volume do inimigo pela distância: cheio até PERTO, cai até ALCANCE e some na folga
func _fator_dist(pid: String) -> float:
	var d := _dist(pid)
	if d <= PERTO:
		return 1.0
	if d <= ALCANCE:
		return lerpf(1.0, 0.3, (d - PERTO) / (ALCANCE - PERTO))
	return lerpf(0.3, 0.0, clampf((d - ALCANCE) / ALCANCE_FOLGA, 0.0, 1.0))

func _vol_final(j: Jog) -> float:
	var v := volume(j.pid)
	if j.inimigo:
		v *= _fator_dist(j.pid)
	return v

func _aplicar_volume(j: Jog) -> void:
	var db := linear_to_db(maxf(_vol_final(j), 0.0001))
	if is_instance_valid(j.p2):
		j.p2.volume_db = db
	if is_instance_valid(j.p3):
		j.p3.volume_db = db

func _posicionar(j: Jog) -> void:
	if not is_instance_valid(j.p3) or not pos_de.is_valid():
		return
	var p: Variant = pos_de.call(j.pid)
	if p is Vector3:
		j.p3.global_position = (p as Vector3) + Vector3(0.0, 1.55, 0.0)

## pacote → quadros (v, v) prontos para o gerador, com a de-ênfase (continua de um pacote para o outro)
func _decodificar_para(j: Jog, dados: PackedByteArray) -> PackedVector2Array:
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
	var y := j.de
	var o := 0
	for k in nb:
		var by := dados[4 + k]
		var c := idx * 16 + (by & 15)
		pred = clampi(pred + _dif[c], -32768, 32767)
		idx = _prox[c]
		y = pred / 32768.0 + ENFASE * y
		out[o] = Vector2(y, y)
		c = idx * 16 + (by >> 4)
		pred = clampi(pred + _dif[c], -32768, 32767)
		idx = _prox[c]
		y = pred / 32768.0 + ENFASE * y
		out[o + 1] = Vector2(y, y)
		o += 2
	j.de = y
	return out

## multiplica por uma rampa de g0 até g1 (n = quantos quadros do começo; -1 = todos)
static func _rampa(pcm: PackedVector2Array, g0: float, g1: float, n: int) -> void:
	var m := pcm.size() if n < 0 else mini(n, pcm.size())
	if m <= 0:
		return
	for i in m:
		pcm[i] *= lerpf(g0, g1, float(i + 1) / m)
	if n >= 0 and g1 != 1.0:
		for i in range(m, pcm.size()):
			pcm[i] *= g1

func _empurrar(j: Jog, pcm: PackedVector2Array, agora: int) -> void:
	if j.pb == null or pcm.size() == 0:
		return
	var fila := j.cap - j.pb.get_frames_available()
	var max_fila := int((j.folga + PACOTE_MS + 100) * RATE / 1000.0)
	if fila + pcm.size() > max_fila:
		# chegou tudo junto depois de uma travada: corta o começo (o atraso não cresce)
		var tira := fila + pcm.size() - max_fila
		cortes += 1
		if tira >= pcm.size():
			return
		pcm = pcm.slice(tira)
		_rampa(pcm, 0.0, 1.0, 48)
	if j.plc > 0:
		_rampa(pcm, j.plc_g, 1.0, 64)  # sai da repetição sem estalo
		j.plc = 0
		j.plc_g = 1.0
	if not j.pb.can_push_buffer(pcm.size()):
		# não cabe tudo: toca o fim do pacote (o mais novo) em vez de perder ele inteiro
		var cabe := j.pb.get_frames_available()
		cortes += 1
		if cabe < BLOCO:
			return
		pcm = pcm.slice(pcm.size() - cabe)
		_rampa(pcm, 0.0, 1.0, 48)
	j.pb.push_buffer(pcm)
	j.tocou_ms = agora
	j.ult = pcm.slice(maxi(0, pcm.size() - BLOCO))
	var fim := agora + int((fila + pcm.size()) * 1000.0 / RATE)
	j.niveis.append([fim, _nivel_de(pcm)])
	_eco_ate = maxi(_eco_ate, fim + 150)

func _novo_gerador() -> AudioStreamGenerator:
	var g := AudioStreamGenerator.new()
	g.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
	g.mix_rate = RATE
	g.buffer_length = 1.5            # cabe a folga máxima + um pacote de 300 ms (com 0,5 s o pacote inteiro era jogado fora)
	return g

func _comecar(j: Jog, agora: int) -> void:
	var quer3 := j.inimigo and pos_de.is_valid()
	if quer3 and not is_instance_valid(j.p3):
		_soltar(j)
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = _novo_gerador()
		p3.bus = _bus_voz()
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED   # o volume pela distância é feito aqui
		p3.attenuation_filter_db = 0.0
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		p3.max_db = 0.0
		add_child(p3)
		j.p3 = p3
	elif not quer3 and not is_instance_valid(j.p2):
		_soltar(j)
		var p2 := AudioStreamPlayer.new()
		p2.stream = _novo_gerador()
		p2.bus = _bus_voz()
		add_child(p2)
		j.p2 = p2
	_aplicar_volume(j)
	if quer3:
		_posicionar(j)
	var pl: Variant = j.p3 if quer3 else j.p2
	if j.pb == null or not pl.playing:
		pl.play()
		j.pb = pl.get_stream_playback() as AudioStreamGeneratorPlayback
		if j.pb == null:
			_parar(j)
			return
		j.cap = j.pb.get_frames_available()
	j.tocando = true
	j.plc = 0
	j.plc_g = 1.0
	var junto := PackedVector2Array()
	for pcm in j.espera:
		junto.append_array(pcm)
	j.espera.clear()
	j.espera_n = 0
	_empurrar(j, junto, agora)

func _parar(j: Jog) -> void:
	j.espera.clear()
	j.espera_n = 0
	j.tocando = false
	j.fim = false
	j.niveis.clear()
	j.parado_ms = Time.get_ticks_msec()
	for pl in [j.p2, j.p3]:
		if is_instance_valid(pl) and pl.playing:
			pl.stop()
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

## barramento da voz (criado uma vez; vale para o jogo todo): passa-baixa tira o resto do chiado agudo
static func _bus_voz() -> StringName:
	var i := AudioServer.get_bus_index(BUS_VOZ)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS_VOZ)
		AudioServer.set_bus_send(i, &"Master")
	if AudioServer.get_bus_effect_count(i) == 0:
		var f := AudioEffectLowPassFilter.new()
		f.cutoff_hz = 7500.0
		f.resonance = 0.7
		f.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(i, f)
		var lim := AudioEffectHardLimiter.new()   # vários falando juntos: a soma nunca estoura
		lim.ceiling_db = -1.0
		lim.release = 0.12
		AudioServer.add_bus_effect(i, lim)
	AudioServer.set_bus_mute(i, false)
	AudioServer.set_bus_volume_db(i, 1.5)
	return BUS_VOZ

func _process(_dt: float) -> void:
	var agora := Time.get_ticks_msec()
	if _conectar_em > 0:
		_ver_espera(agora)
	elif is_instance_valid(_mq) and na_partida:
		_vigia_rede(agora)
	if mic:
		if _capturando:
			_ler()
		elif not _pausado:
			if _pedindo and agora >= _prox_perm:
				_prox_perm = agora + 1000      # a resposta do Android pode não chegar: confere a cada 1 s
				if OS.get_name() == "Android" and PERM in OS.get_granted_permissions():
					_pedindo = false
			if not _pedindo or agora - _pedido_ms > 15000:
				_sincronizar_mic()
	elif _capturando:
		_fechar_mic()
	if _suja:
		_assinar()
	for j in _jog.values():
		var jj: Jog = j
		if not jj.tocando:
			# começa a tocar a folga depois do 1º pacote (cobre o atraso do próximo); antes disso só se
			# já chegou mais de um pacote inteiro além da folga (rajada depois de uma travada)
			if jj.espera_n > 0 and (agora - jj.espera_ms >= jj.folga or jj.fim \
					or jj.espera_n * 1000 >= (jj.folga + PACOTE_MS) * RATE):
				_comecar(jj, agora)
			continue
		if jj.pb == null:
			jj.tocando = false
			continue
		if is_instance_valid(jj.p3):
			_posicionar(jj)
		var fila := jj.cap - jj.pb.get_frames_available()
		if fila >= BLOCO + BLOCO / 2:
			continue
		if not jj.fim and agora - jj.ult_ms < JANELA_MS and jj.plc < PLC_G.size() and jj.ult.size() > 0:
			# o próximo pacote atrasou: repete o último pedaço, cada vez mais baixo
			var g0 := jj.plc_g if jj.plc > 0 else 1.0
			var g1: float = PLC_G[jj.plc]
			var rep := jj.ult.duplicate()
			_rampa(rep, g0, g1, -1)
			if jj.pb.can_push_buffer(rep.size()):
				jj.pb.push_buffer(rep)
			jj.plc += 1
			jj.plc_g = g1
			remendos += 1
		elif fila <= 0:
			if not jj.fim and agora - jj.ult_ms < JANELA_MS:
				# secou no meio da fala: espera juntar de novo, com mais folga para esse jogador
				jj.folga = mini(jj.folga + 40, FOLGA_MAX)
				jj.furou = true
				furos += 1
			else:
				if not jj.furou:
					jj.folga = maxi(jj.folga - 10, FOLGA_MIN)
				jj.furou = false
				jj.fim = false
			jj.tocando = false             # a próxima fala espera a folga de novo
			jj.parado_ms = agora
	if agora >= _prox_regra:
		_prox_regra = agora + 250
		_conferir(agora)
	if agora >= _prox_nivel:
		_prox_nivel = agora + 100
		_niveis(agora)

## a cada 250 ms: assinaturas (lado, células, regras), quem não pode mais tocar, tocador parado e jogador sumido
func _conferir(agora: int) -> void:
	_assinar()
	if _capturando and fonte == "dzvoz" and _plug != null and _plug.call("aberto") != true:
		_fechar_mic()                  # o gravador do Android parou sozinho: o _process abre de novo
	var sair: Array[String] = []
	for k in _jog.keys():
		var j: Jog = _jog[k]
		if (j.tocando or j.espera_n > 0) and not _pode_tocar(j.pid, j.lado, j.canal, j):
			_parar(j)
		if not j.tocando and j.espera_n == 0 and agora - j.parado_ms > 1500:
			for pl in [j.p2, j.p3]:
				if is_instance_valid(pl) and pl.playing:
					pl.stop()                 # sem fala: não gasta mixagem
					j.pb = null
		if agora - j.ult_ms > 15000 and not j.tocando and j.espera_n == 0:
			sair.append(String(k))
	for k in sair:
		_soltar(_jog[k])
		_jog.erase(k)

func _niveis(agora: int) -> void:
	if _capturando and _ativo and _pode_mandar():
		falando.emit(_eu, _nivel(_pico))
	_pico = 0.0
	for j in _jog.values():
		var jj: Jog = j
		if jj.tocando:
			_aplicar_volume(jj)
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

## pacote → amostras mono (sem a de-ênfase: quem toca usa _decodificar_para)
static func decodificar(dados: PackedByteArray) -> PackedFloat32Array:
	_tabelas()
	var nb := mini(dados.size() - 4, MAX_AMOSTRAS >> 1)
	if nb <= 0:
		return PackedFloat32Array()
	var pred := dados[0] | (dados[1] << 8)
	if pred >= 32768:
		pred -= 65536
	var idx := mini(dados[2], 88)
	var out := PackedFloat32Array()
	out.resize(nb * 2)
	var o := 0
	for j in nb:
		var by := dados[4 + j]
		var k := idx * 16 + (by & 15)
		pred = clampi(pred + _dif[k], -32768, 32767)
		idx = _prox[k]
		out[o] = pred / 32768.0
		k = idx * 16 + (by >> 4)
		pred = clampi(pred + _dif[k], -32768, 32767)
		idx = _prox[k]
		out[o + 1] = pred / 32768.0
		o += 2
	return out
