## Cliente MQTT 3.1.1 mínimo por WebSocket (servidor público), usado pelo social (amigos, equipe, caixa de
## mensagens): conectar com "último aviso" (o servidor avisa os outros se a conexão cair), assinar (com +/#),
## publicar (com mensagem retida: quem entra depois já recebe), ping e reconectar sozinho.
extends Node

const URL := "wss://broker.emqx.io:8084/mqtt"
var client_id := ""
var will_topic := ""
var will_msg := ""
var on_message: Callable        # (topic: String, data: Dictionary)
var raw_text := ""               # texto da última mensagem recebida, como chegou (conferir a assinatura, assinatura.gd)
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
	ws.connect_to_url(_url())
	connected = false
	_buf.clear()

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
		b.append_array(JSON.stringify(data).to_utf8_buffer())
	_packet(0x30 | (1 if retain else 0), b)

## publica um texto JSON já montado (mensagem assinada: o texto tem que sair igual ao que foi assinado)
func publish_text(topic: String, text: String, retain := false) -> void:
	if not connected:
		return
	var b := _str(topic)
	b.append_array(text.to_utf8_buffer())
	_packet(0x30 | (1 if retain else 0), b)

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
	ws.poll()
	if parado:
		return
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not connected and _retry <= 0.0:
			_hello()
			_retry = 5.0
		_retry -= dt
		_read()
		_ping += dt
		if connected and _ping > 20.0:
			_ping = 0.0
			_packet(0xC0, PackedByteArray())
	elif st == WebSocketPeer.STATE_CLOSED:
		connected = false
		_retry -= dt
		if _retry <= -4.0:
			_retry = 0.0
			_connect()

func _read() -> void:
	while ws.get_available_packet_count() > 0:
		_buf.append_array(ws.get_packet())
	while _buf.size() >= 2:
		var mult := 1
		var len := 0
		var i := 1
		var ok := false
		while i < _buf.size() and i < 5:
			var b := _buf[i]
			len += (b & 127) * mult
			mult *= 128
			i += 1
			if b & 128 == 0:
				ok = true
				break
		if not ok or _buf.size() < i + len:
			return
		var head := _buf[0]
		var body := _buf.slice(i, i + len)
		_buf = _buf.slice(i + len)
		var kind := head >> 4
		if kind == 2:
			connected = true
			_retry = 0.0
			if on_connected.is_valid():
				on_connected.call()
		elif kind == 3:
			var tl := (body[0] << 8) | body[1]
			var topic := body.slice(2, 2 + tl).get_string_from_utf8()
			var off := 2 + tl
			if (head >> 1) & 3 > 0:
				off += 2
			var raw := body.slice(off)
			raw_text = raw.get_string_from_utf8() if raw.size() > 0 else ""
			var data = JSON.parse_string(raw_text) if raw.size() > 0 else {}
			if data == null:
				data = {}
			if data is Dictionary and on_message.is_valid():
				on_message.call(topic, data)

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
