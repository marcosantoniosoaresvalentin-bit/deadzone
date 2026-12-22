## Cliente MQTT 3.1.1 mínimo por WebSocket (servidor público), usado pelo social (amigos, equipe, caixa de
## mensagens): conectar com "último aviso" (o servidor avisa os outros se a conexão cair), assinar (com +/#),
## publicar (com mensagem retida: quem entra depois já recebe), ping e reconectar sozinho.
extends Node

const URL := "wss://broker.emqx.io:8084/mqtt"
## Mesma região do servidor para todos. O servidor público tem duas regiões (EUA, Oregon: 44.232.241.40, e Europa,
## Irlanda: 34.243.217.54) e o nome dele sorteia uma para cada celular: quando cada um cai numa, todo aviso faz mais
## uma viagem entre as duas (~70 ms a mais). Do Brasil a de Oregon responde ~30 ms mais rápido (medido em São Paulo,
## Campinas, Rio e Porto Alegre). Então: descobre os IPs do nome uma vez (sem travar o quadro), conecta no IP preferido
## (ou no primeiro da lista em ordem, se os IPs mudarem) com o certificado conferido pelo nome do servidor. Não
## conectou: a próxima tentativa vai pelo nome, como antes (e as seguintes alternam)
const HOST := "broker.emqx.io"
const PORTA := 8084
const IP_PREF := "44.232.241.40"
const IP_ESPERA := 3000         # ms esperando os IPs antes de conectar pelo nome
const CON_MAX := 8000           # ms conectando sem resposta: desiste e tenta de novo (o WebSocket sozinho espera para sempre)
static var _ips := PackedStringArray()   # IPs do nome (valem para todas as conexões do jogo)
static var _rq := -1            # pedido dos IPs em andamento (IP.resolve_hostname_queue_item)
static var _rq_ms := 0
var _tent := 0                  # tentativas seguidas sem conectar: par = IP fixo, ímpar = pelo nome
var _por_ip := false            # a tentativa atual é pelo IP fixo
var _espera := false            # esperando os IPs para conectar (_process)
var _con_ms := 0                # quando começou a tentativa atual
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

## sem_ip: os IPs não vieram (erro ou demora): esta vai pelo nome
func _connect(sem_ip := false) -> void:
	ws = WebSocketPeer.new()
	ws.supported_protocols = PackedStringArray(["mqtt"])
	connected = false
	_buf.clear()
	_espera = false
	_por_ip = false
	var u := _url()
	if u == URL and _tent % 2 == 0 and not sem_ip:
		if resolvendo():
			_espera = true                          # os IPs ainda não chegaram: conecta no _process
			return
		var ip := ip_fixo()
		if ip != "":
			_por_ip = true
			u = "wss://%s:%d/mqtt" % [ip, PORTA]
	_tent += 1
	_con_ms = Time.get_ticks_msec()
	if _por_ip:
		ws.connect_to_url(u, TLSOptions.client(null, HOST))
	else:
		ws.connect_to_url(u)

## IPs do nome do servidor: pede uma vez, sem travar, e guarda para todas as conexões. true = ainda esperando a
## resposta (no máximo IP_ESPERA; sem resposta, conecta pelo nome e pede de novo na próxima vez)
static func resolvendo() -> bool:
	if not _ips.is_empty():
		return false
	if _rq < 0:
		_rq = IP.resolve_hostname_queue_item(HOST, IP.TYPE_IPV4)
		_rq_ms = Time.get_ticks_msec()
		return _rq >= 0
	var st := IP.get_resolve_item_status(_rq)
	if st == IP.RESOLVER_STATUS_WAITING and Time.get_ticks_msec() - _rq_ms < IP_ESPERA:
		return true
	if st == IP.RESOLVER_STATUS_DONE:
		var l := PackedStringArray()
		for a in IP.get_resolve_item_addresses(_rq):
			var t := String(a)
			if t.is_valid_ip_address() and not t.contains(":") and not l.has(t):
				l.append(t)
		l.sort()
		_ips = l
	IP.erase_resolve_item(_rq)
	_rq = -1
	return false

## o IP fixo (mesma região para todos): o preferido se ainda é do servidor, senão o primeiro em ordem; "" sem IPs
static func ip_fixo() -> String:
	if _ips.is_empty():
		return ""
	return IP_PREF if _ips.has(IP_PREF) else _ips[0]

## esquece os IPs do servidor (o IP fixo falhou). O Godot guarda a resposta do nome até fechar o jogo: sem limpar o
## guardado dele, o pedido novo devolve na hora a mesma lista, sem perguntar de novo
static func esquecer_ips() -> void:
	_ips = PackedStringArray()
	IP.clear_cache(HOST)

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
	if parado:
		ws.poll()
		return
	if _espera:
		if not resolvendo():
			_connect(ip_fixo() == "")
		return
	ws.poll()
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
	elif st == WebSocketPeer.STATE_CONNECTING:
		if Time.get_ticks_msec() - _con_ms > CON_MAX:
			if _por_ip:
				esquecer_ips()                      # o IP fixo não responde: pede os IPs de novo na próxima vez
			_connect()                              # desiste desta (a próxima alterna IP fixo / nome)
	elif st == WebSocketPeer.STATE_CLOSED:
		if _por_ip and not connected:
			esquecer_ips()                          # o IP fixo não respondeu: pede os IPs de novo na próxima vez
			_retry = -4.0                           # e a próxima (pelo nome) vai já, sem esperar os 4 s
		_por_ip = false
		connected = false
		_retry -= dt
		if _retry <= -4.0:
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
			connected = true
			_retry = 0.0
			_tent = 0
			if on_connected.is_valid():
				on_connected.call()
		elif kind == 3 and len >= 2:
			var tl := (_buf[ini] << 8) | _buf[ini + 1]
			var topic := _buf.slice(ini + 2, mini(ini + 2 + tl, at)).get_string_from_utf8()
			var off := ini + 2 + tl
			if (head >> 1) & 3 > 0:
				off += 2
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
