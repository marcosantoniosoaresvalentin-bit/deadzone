## Cliente MQTT 3.1.1 mínimo por WebSocket (servidor público), usado pelo social (amigos, equipe, caixa de
## mensagens): conectar com "último aviso" (o servidor avisa os outros se a conexão cair), assinar (com +/#),
## publicar (com mensagem retida: quem entra depois já recebe), ping e reconectar sozinho.
extends Node

const URL := "wss://broker.hivemq.com:8884/mqtt"
## Servidor público de mensagens: HiveMQ (desde a 0.99.206). O EMQX público (usado até a 0.99.205) mudou em
## dezembro de 2026: não guarda mais as mensagens retidas e joga fora o que passa de ~10 mensagens por segundo de
## cada conexão (medido pelo GitHub: .github/diag/mqtt_regras.py). O HiveMQ guarda as retidas, entrega tudo e
## responde do Brasil em ~200 ms. Conecta sempre pelo nome (os IPs dele mudam e ficam atrás de um balanceador)
const HOST := "broker.hivemq.com"
const PORTA := 8884
const CON_MAX := 10000          # ms conectando sem resposta: desiste e tenta de novo (o WebSocket sozinho espera para sempre)
const ACK_MAX := 8000           # ms com o WebSocket aberto sem o servidor aceitar a entrada (CONNACK): fecha e tenta de novo
var _con_ms := 0                # quando começou a tentativa atual
var _open_ms := 0               # quando o WebSocket abriu (esperando o CONNACK)
var _hello_ok := false          # já mandei o pedido de entrada nesta conexão (uma vez só por conexão)
var falhas := 0                 # tentativas seguidas sem entrar (cada uma espera um pouco mais, até 10 s)
var client_id := ""
var will_topic := ""
var will_msg := ""
var on_message: Callable        # (topic: String, data: Dictionary)
var raw_text := ""               # texto da última mensagem recebida, como chegou (conferir a assinatura, assinatura.gd)
## tópicos em que a minha própria mensagem voltando do servidor não serve para nada (match_net.gd: quem lê joga fora a
## que tem o meu nome): tópico -> últimos textos (bytes) que publiquei nele. A volta igual nem é lida (sem JSON).
## Vazio (o normal: social, voz, sala) = lê tudo como sempre
var pula_eco := {}
const ECO_N := 16                # textos guardados por tópico (os que ainda podem voltar)
var on_connected: Callable      # () — assine e publique aqui (vale também nas reconexões)
var connected := false
var ws := WebSocketPeer.new()
var _buf := PackedByteArray()
var _ping := 0.0
var _retry := 0.0
var _pid := 1
var parado := false             # encerrar(): não reconecta mais

func start(cid: String) -> void:
	client_id = cid
	_connect()

func _url() -> String:
	for a in Game.args():
		if a.begins_with("--broker="):
			return a.substr(9)
	return URL

func _connect() -> void:
	ws = WebSocketPeer.new()
	ws.supported_protocols = PackedStringArray(["mqtt"])
	connected = false
	_hello_ok = false
	_buf.clear()
	_con_ms = Time.get_ticks_msec()
	ws.connect_to_url(_url())

## (antes da 0.99.206 o jogo fixava um IP do servidor; o HiveMQ é usado sempre pelo nome)
static func ip_fixo() -> String:
	return ""

static func _varlen(n: int) -> PackedByteArray:
	var out := PackedByteArray()
	while true:
		var b := n % 128
		n = n / 128
		if n > 0:
			b |= 128
		out.append(b)
		if n == 0:
			break
	return out

static func _str(s: String) -> PackedByteArray:
	var u := s.to_utf8_buffer()
	var out := PackedByteArray([u.size() >> 8, u.size() & 255])
	out.append_array(u)
	return out

func _packet(head: int, body: PackedByteArray) -> void:
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var p := PackedByteArray([head])
	p.append_array(_varlen(body.size()))
	p.append_array(body)
	ws.send(p, WebSocketPeer.WRITE_MODE_BINARY)

func _hello() -> void:
	var flags := 2                                  # sessão limpa
	if will_topic != "":
		flags |= 4 | 32                             # último aviso, retido
	var b := _str("MQTT")
	b.append_array(PackedByteArray([4, flags, 0, 40]))
	b.append_array(_str(client_id))
	if will_topic != "":
		b.append_array(_str(will_topic))
		b.append_array(_str(will_msg))
	_packet(0x10, b)

func subscribe(topic: String) -> void:
	_pid = (_pid % 60000) + 1
	var b := PackedByteArray([_pid >> 8, _pid & 255])
	b.append_array(_str(topic))
	b.append(0)
	_packet(0x82, b)

func unsubscribe(topic: String) -> void:
	_pid = (_pid % 60000) + 1
	var b := PackedByteArray([_pid >> 8, _pid & 255])
	b.append_array(_str(topic))
	_packet(0xA2, b)

## publica (data vazio + retain = apaga a mensagem retida)
func publish(topic: String, data: Dictionary, retain := false) -> void:
	if not connected:
		return
	var b := _str(topic)
	if not data.is_empty():
		var u := JSON.stringify(data).to_utf8_buffer()
		if not pula_eco.is_empty():
			_eco_guarda(topic, u)
		b.append_array(u)
	_packet(0x30 | (1 if retain else 0), b)

## publica um texto JSON já montado (mensagem assinada: o texto tem que sair igual ao que foi assinado)
func publish_text(topic: String, text: String, retain := false) -> void:
	if not connected:
		return
	var b := _str(topic)
	var u := text.to_utf8_buffer()
	if not pula_eco.is_empty() and not u.is_empty():
		_eco_guarda(topic, u)
	b.append_array(u)
	_packet(0x30 | (1 if retain else 0), b)

## guarda o texto que saiu num tópico de pula_eco (só os ECO_N últimos de cada um)
func _eco_guarda(topic: String, u: PackedByteArray) -> void:
	var l = pula_eco.get(topic)
	if l is Array:
		(l as Array).append(u)
		if (l as Array).size() > ECO_N:
			(l as Array).pop_front()

## a mensagem em _buf[ini..fim) é uma que eu publiquei neste tópico? (compara o tamanho antes de copiar; a que bateu
## sai da lista)
func _eco_volta(topic: String, ini: int, fim: int) -> bool:
	var l = pula_eco.get(topic)
	if not (l is Array) or (l as Array).is_empty():
		return false
	var n := fim - ini
	var pl := PackedByteArray()
	for i in (l as Array).size():
		var u: PackedByteArray = (l as Array)[i]
		if u.size() != n:
			continue
		if pl.is_empty():
			pl = _buf.slice(ini, fim)
		if u == pl:
			(l as Array).remove_at(i)
			return true
	return false

func close() -> void:
	if connected:
		_packet(0xE0, PackedByteArray())
	ws.close()
	connected = false

## fecha de vez (sem reconectar): o resto do que foi mandado ainda sai enquanto o nó existir
func encerrar() -> void:
	close()
	parado = true

func _process(dt: float) -> void:
	if parado:
		ws.poll()
		return
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _hello_ok:
			_hello()                                # o pedido de entrada vai uma vez só por conexão
			_hello_ok = true
			_open_ms = Time.get_ticks_msec()
		_read()
		if not connected and Time.get_ticks_msec() - _open_ms > ACK_MAX:
			ws.close()                              # aberto mas o servidor não respondeu a entrada: começa de novo
			return
		_ping += dt
		if connected and _ping > 20.0:
			_ping = 0.0
			_packet(0xC0, PackedByteArray())
	elif st == WebSocketPeer.STATE_CONNECTING:
		if Time.get_ticks_msec() - _con_ms > CON_MAX:
			falhas += 1
			_connect()                              # sem resposta: desiste desta e tenta de novo
	elif st == WebSocketPeer.STATE_CLOSED:
		if connected or _hello_ok:
			_retry = 0.0
			if not connected:
				falhas += 1
		connected = false
		_hello_ok = false
		_retry -= dt
		# espera um pouco antes de tentar de novo (mais a cada falha seguida, até 10 s; sorteio para os celulares
		# não voltarem todos no mesmo instante quando o servidor cair)
		if _retry <= -minf(2.0 + 2.0 * falhas, 10.0) - randf() * 0.5:
			_retry = 0.0
			_connect()

## lendo agora (uma mensagem que chame ler() lá dentro não lê de novo as mesmas)
var _lendo := false

## lê as mensagens que chegaram. Anda pelo buffer e corta uma vez só no fim (antes cortava a cada mensagem: com
## muitas juntas, depois de uma travada da internet, copiava o resto do buffer de novo a cada uma)
func _read() -> void:
	if _lendo:
		return
	_lendo = true
	while ws.get_available_packet_count() > 0:
		_buf.append_array(ws.get_packet())
	var at := 0                                     # começo da próxima mensagem no buffer
	while _buf.size() - at >= 2:
		var mult := 1
		var len := 0
		var i := at + 1
		var ok := false
		while i < _buf.size() and i < at + 5:
			var b := _buf[i]
			len += (b & 127) * mult
			mult *= 128
			i += 1
			if b & 128 == 0:
				ok = true
				break
		if not ok or _buf.size() < i + len:
			break                                   # mensagem pela metade: o resto chega depois
		var head := _buf[at]
		var ini := i                                # começo do corpo
		at = i + len                                # fim do corpo = começo da próxima
		var kind := head >> 4
		if kind == 2:
			# CONNACK: o segundo byte é a resposta (0 = aceito; outro = recusado: fecha e tenta de novo depois)
			if len >= 2 and _buf[ini + 1] != 0:
				ws.close()
				_lendo = false
				_buf.clear()
				return
			connected = true
			_retry = 0.0
			falhas = 0
			if on_connected.is_valid():
				on_connected.call()
		elif kind == 3 and len >= 2:
			var tl := (_buf[ini] << 8) | _buf[ini + 1]
			var topic := _buf.slice(ini + 2, mini(ini + 2 + tl, at)).get_string_from_utf8()
			var off := ini + 2 + tl
			if (head >> 1) & 3 > 0:
				off += 2
			if at > off and not pula_eco.is_empty() and _eco_volta(topic, off, at):
				continue                                # a minha própria mensagem voltando: quem lê jogaria fora
			raw_text = _buf.slice(off, at).get_string_from_utf8() if at > off else ""
			var data = JSON.parse_string(raw_text) if at > off else {}
			if data == null:
				data = {}
			if data is Dictionary and on_message.is_valid():
				on_message.call(topic, data)
	if at > 0:
		_buf = _buf.slice(at)                       # (_connect() no meio limpou o buffer: slice devolve vazio)
	_lendo = false

## lê já o que chegou (match_net.gd chama no começo do quadro, antes de mexer nos bonecos: o estado novo vale neste
## quadro e a hora da chegada fica certa). Conectar, ping e reconectar continuam no _process
func ler() -> void:
	if parado or not connected:
		return
	ws.poll()
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_read()

func _exit_tree() -> void:
	close()
