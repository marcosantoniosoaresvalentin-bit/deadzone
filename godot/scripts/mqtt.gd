## Cliente MQTT 3.1.1 mínimo por WebSocket (servidor público), usado pelo social (amigos, equipe, caixa de
## mensagens), ilha, Contra Squad, partida, voz, salas e ranking: conectar com "último aviso" (o servidor avisa os
## outros se a conexão cair), assinar (com +/#), publicar (com mensagem retida: quem entra depois já recebe), ping e
## reconectar sozinho.
##
## CONEXÃO ÚNICA (0.99.226): antes cada parte do jogo abria a sua conexão (amigos, ilha, pódio, partida, voz...): 3 a 4
## por celular ao mesmo tempo, cada uma tentando entrar sozinha num servidor público que recusa quem conecta demais
## (medido pelo GitHub: metade das entradas novas sem resposta). Cada parte caía e voltava numa hora diferente: o
## amigo aparecia offline, o convite não chegava, um entrava na partida e o outro ficava preso na ilha. Agora o celular
## tem UMA conexão (o nó MqttHub, filho da raiz, aberto desde o saguão) e cada parte vira um cliente dela: assina e
## publica por ela e recebe só o que assinou. A partida, a ilha e o Contra Squad já nascem conectados. Quem precisa
## de um "último aviso" próprio (passeio, sala) continua com a conexão dele; o do social (offline) vai na única.
extends Node

const URL := "wss://broker.hivemq.com:8884/mqtt"
## Servidor público de mensagens: HiveMQ (desde a 0.99.206). O EMQX público (usado até a 0.99.205) mudou em
## dezembro de 2026: não guarda mais as mensagens retidas e joga fora o que passa de ~10 mensagens por segundo de
## cada conexão (medido pelo GitHub: .github/diag/mqtt_regras.py). O HiveMQ guarda as retidas e entrega tudo.
## Conecta pelo IPv4 (o nome também tem endereços IPv6, que o servidor não atende: no 4G com IPv6 a tentativa ficava
## pendurada) com o certificado conferido pelo nome; a cada 3 tentativas uma vai pelo nome, de reserva
const HOST := "broker.hivemq.com"
const PORTA := 8884
const CAMINHO := "/mqtt"
const CON_MAX := 10000          # ms conectando sem resposta: desiste e tenta de novo (o WebSocket sozinho espera para sempre)
const ACK_MAX := 8000           # ms com o WebSocket aberto sem o servidor aceitar a entrada (CONNACK): fecha e tenta de novo
var _con_ms := 0                # quando começou a tentativa atual
var _open_ms := 0               # quando o WebSocket abriu (esperando o CONNACK)
var _hello_ok := false          # já mandei o pedido de entrada nesta conexão (uma vez só por conexão)
var falhas := 0                 # tentativas seguidas sem entrar (cada uma espera mais, até 20 s)
var client_id := ""
var will_topic := ""
var will_msg := ""
var on_message: Callable        # (topic: String, data: Dictionary)
var raw_text := ""               # texto da última mensagem recebida, como chegou (conferir a assinatura, assinatura.gd)
## tópicos em que a minha própria mensagem voltando do servidor não serve para nada (match_net.gd: quem lê joga fora a
## que tem o meu nome): tópico -> últimos textos (bytes) que publiquei nele. A volta igual nem é lida (sem JSON).
## Vazio (o normal: social, sala) = lê tudo como sempre
var pula_eco := {}
const ECO_N := 16                # textos guardados por tópico (os que ainda podem voltar)
var on_connected: Callable      # () — assine e publique aqui (vale também nas reconexões)
var connected := false
var ws := WebSocketPeer.new()
var _buf := PackedByteArray()
var _pid := 1
var parado := false             # encerrar(): não reconecta mais
var _iniciado := false          # start() já foi chamado (sem isso não conecta)
## CONEXÃO MORTA (0.99.226): no celular a conexão pode morrer sem aviso (trocou de Wi-Fi para 4G, o app ficou em
## segundo plano, o servidor público derrubou): o WebSocket continua "aberto" por minutos e nada passa (presença,
## convites, sala, ilha). Agora o ping espera resposta: nada do servidor em RESP_MAX depois do ping = conexão morta;
## larga e conecta de novo na hora, com o mesmo nome (o servidor troca a velha pela nova)
const PING_MS := 20000          # ping a cada 20 s (o servidor derruba quem fica 60 s calado: keepalive 40 × 1,5)
const RESP_MAX := 12000         # ms esperando qualquer resposta depois do ping antes de dar a conexão como morta
const ACORDA_MAX := 7000        # ao voltar do segundo plano (ou ao conferir()): resposta em até 7 s
var _rx_ms := 0                 # quando chegou a última coisa do servidor
var _ping_ms := 0               # quando mandei o último ping
var _espera_resp := 0           # desde quando espero resposta do servidor (0 = não espero)
var _resp_max := RESP_MAX
var _ult_proc := 0              # último quadro (um buraco grande = o app ficou parado em segundo plano)
var _ult_unix := 0.0            # o mesmo pela hora do celular (o relógio do jogo para quando o celular dorme)
var _fechando_ms := 0           # desde quando o WebSocket está "fechando" (numa conexão morta isso não acaba)
var quedas := 0                 # conexões mortas trocadas por novas (diagnóstico)
var _ok_ms := 0                 # quando a conexão atual entrou (CONNACK)
var _curtas := 0                # conexões seguidas que caíram logo depois de entrar (outro com o mesmo nome? servidor cheio?)
var _proxima := -1              # ms da próxima tentativa (-1: tentando agora ou ainda não agendada)
var _tent := 0                  # tentativas feitas (uma em cada 3 vai pelo nome)
var _rng := RandomNumberGenerator.new()
var _velhos: Array = []         # [WebSocketPeer, até ms]: conexões largadas terminando de mandar o DISCONNECT
## endereço IPv4 do servidor (pedido ao DNS sem travar o jogo)
var _ips: Array = []
var _ip_i := 0
var _res_id := -1
var _res_ms := 0
var _res_ult := -100000

## ---- conexão única ----
const HUB_NOME := "MqttHub"
const RETIDA_MS := 30000        # retida (mensagem guardada) só vai para quem assinou nos últimos 30 s (ou se mudou)
static var _hub_unico: Node = null
static var _inst_id := ""
var papel := 0                  # 0 = conexão própria, 1 = cliente da conexão única, 2 = a conexão única (MqttHub)
var compartilhar := true        # false: conexão própria mesmo sem "último aviso"
var principal := false          # o "último aviso" deste cliente vai na conexão única (social: aparece offline se cair)
var _hub: Node = null           # cliente: a conexão única
var _filtros := {}              # cliente: tópico assinado -> quando assinou (ms)
var _curingas := {}             # cliente: tópico com + ou # -> partes (PackedStringArray)
var _ret := {}                  # cliente: tópico -> hash da última retida entregue (a mesma de novo não vai)
var _serie_vista := -1          # cliente: a conexão (número) em que on_connected já foi chamado
var _clientes: Array = []       # hub: clientes ligados, na ordem em que chegaram
var _conta := {}                # hub: tópico -> quantos clientes assinam (UNSUBSCRIBE só quando ninguém mais quer)
var _serie := 0                 # hub: número da conexão (cada CONNACK)
var _aviso_con := ""            # hub: "tópico\nmensagem" do último aviso que foi nesta conexão
var _aviso_dif_ms := 0          # hub: desde quando o último aviso que devia ir é outro (social entrou/saiu)
var _vazio_ms := 0              # hub: desde quando ninguém usa a conexão
var _id_extra := ""             # hub: sufixo sorteado depois de várias quedas logo na entrada

## LIMITE DE ENVIO (0.99.226). O servidor público passou a segurar a conexão que manda mais de ~10 mensagens por
## segundo: o excesso fica na fila de lá e chega 30-110 s atrasado, e até a resposta do ping atrasa (a conexão parece
## morta e é trocada à toa). Medido no GitHub com o tráfego do jogo: partida a 15/s chegou com 30-110 s de atraso e
## 20/s virou 10/s. Agora cada conexão (a própria ou a única do celular) manda no máximo TAXA por segundo, com BALDE
## de folga, e o resto espera AQUI, onde dá para escolher o que sai:
##  - tipo 1 "estado" (posição: só a última vale): a nova toma o lugar da que esperava no mesmo tópico
##  - tipo 2 "voz": pacote que esperou mais de VOZ_MAX_MS é jogado fora (voz atrasada não serve)
##  - tipo 0 (convites, eventos, avisos, guardadas, assinadas): sai na ordem, nada se perde
## publish() sem tipo: o tipo_envio do cliente; sem ele, estado se o tópico for de estado (".../s/<id>", o padrão de
## partida, ilha, passeio e treino) e não for guardada; senão 0.
## Bytes também contam (medido: 5 por segundo de 900 bytes chegou inteiro; de 1200, 6 KB/s, chegou pouco mais da
## metade, com 4-6 s de atraso, e o ping parou junto), então cada conexão tem também um balde de bytes (TAXA_B por
## segundo, BALDE_B de folga). E o servidor também segura a entrega para quem recebe demais (4 conexões x 7/s
## chegando numa só: até 7 s de atraso e perdas), então a partida baixa a taxa (match_net.gd) quando tem mais gente
## de verdade na sala (cada um recebe de todos).
const TAXA := 8.0
const BALDE := 10.0
const TAXA_B := 4000.0
const BALDE_B := 6000.0
const VOZ_MAX_MS := 450
const FILA_MAX := 300
var tipo_envio := -1            # cliente: tipo de tudo o que ele publica (-1: pelo tópico)
var binario := false            # cliente: on_message recebe os bytes (PackedByteArray), sem JSON (voz: publish_bytes)
var taxa := TAXA                # mensagens por segundo desta conexão (a partida baixa com mais gente na sala)
var taxa_b := TAXA_B            # bytes por segundo desta conexão
var _fichas := BALDE
var _bytes := BALDE_B
var _fichas_ms := 0
var _fila: Array = []           # [tópico, bytes, guardada, tipo, ms]
var _fila_est := {}             # tópico -> item de estado esperando na fila
var enviadas := 0               # diagnóstico: mensagens que saíram, trocadas na fila e jogadas fora
var bytes_env := 0
var trocadas := 0
var jogadas := 0
var fila_max := 0

func _ready() -> void:
	_rng.randomize()

func start(cid: String) -> void:
	client_id = cid
	parado = false
	if papel == 0 and compartilhar and (will_topic == "" or principal) and not _separado():
		papel = 1
	if papel == 1:
		_hub = _pega_hub()
		_hub._liga(self)
		return
	_iniciado = true
	_rng.randomize()
	_connect()

## teste: --mq-separado volta ao jeito antigo (uma conexão por parte)
static func _separado() -> bool:
	return "--mq-separado" in Game.args()

func _url() -> String:
	for a in Game.args():
		if a.begins_with("--broker="):
			return a.substr(9)
	return URL

func _connect() -> void:
	if papel == 2:
		_cai()
	var agora := Time.get_ticks_msec()
	var u := _url()
	if u == URL:
		_resolve_tick(agora)
		if _ips.is_empty() and _res_id < 0 and agora - _res_ult > 30000:
			_res_id = IP.resolve_hostname_queue_item(HOST, IP.TYPE_IPV4)
			_res_ms = agora
			_res_ult = agora
		if _res_id >= 0 and agora - _res_ms < 1500:
			_proxima = agora + 100                  # espera o endereço chegar (um instante)
			return
	ws = WebSocketPeer.new()
	ws.supported_protocols = PackedStringArray(["mqtt"])
	connected = false
	_hello_ok = false
	_buf.clear()
	_espera_resp = 0
	_proxima = -1
	_con_ms = agora
	_tent += 1
	if u == URL and not _ips.is_empty() and _tent % 3 != 0:
		var ip := str(_ips[_ip_i % _ips.size()])
		ws.connect_to_url("wss://%s:%d%s" % [ip, PORTA, CAMINHO], TLSOptions.client(null, HOST))
		return
	ws.connect_to_url(u)

## o pedido de endereço ao DNS terminou? (sem travar: o jogo olha a cada quadro)
func _resolve_tick(agora: int) -> void:
	if _res_id < 0:
		return
	var s := IP.get_resolve_item_status(_res_id)
	if s == IP.RESOLVER_STATUS_DONE:
		var l: Array = []
		for x in IP.get_resolve_item_addresses(_res_id):
			var ip := str(x)
			if ip.is_valid_ip_address() and not ip.contains(":"):
				l.append(ip)
		if not l.is_empty():
			_ips = l
			_ip_i = _rng.randi() % l.size()         # cada celular começa num endereço
		IP.erase_resolve_item(_res_id)
		_res_id = -1
	elif s != IP.RESOLVER_STATUS_WAITING or agora - _res_ms > 5000:
		IP.erase_resolve_item(_res_id)
		_res_id = -1

## (antes da 0.99.206 o jogo fixava um IP do servidor; agora pede o IPv4 ao DNS)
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
	if papel == 2:
		var av := _aviso_quer()
		will_topic = av[0]
		will_msg = av[1]
		_aviso_con = will_topic + "\n" + will_msg
		client_id = _id_hub()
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
	if papel == 1:
		if _hub_ok() and connected:
			_hub._assina(self, [topic])
		return
	_assina_pacote([topic])

## vários tópicos de uma vez (até 16 por pedido): bem menos pacotes que um subscribe() por tópico. Assinar de novo
## um tópico já assinado faz o servidor mandar de novo a mensagem retida dele (é assim que a lista de amigos atualiza)
func subscribe_many(topics: Array) -> void:
	if topics.is_empty():
		return
	if papel == 1:
		if _hub_ok() and connected:
			_hub._assina(self, topics)
		return
	_assina_pacote(topics)

func _assina_pacote(topics: Array) -> void:
	var i := 0
	while i < topics.size():
		_pid = (_pid % 60000) + 1
		var b := PackedByteArray([_pid >> 8, _pid & 255])
		for j in range(i, mini(i + 16, topics.size())):
			b.append_array(_str(String(topics[j])))
			b.append(0)
		_packet(0x82, b)
		i += 16

func unsubscribe(topic: String) -> void:
	if papel == 1:
		if _hub_ok():
			_hub._desassina(self, [topic])
		return
	_desassina_pacote(topic)

func _desassina_pacote(topic: String) -> void:
	_pid = (_pid % 60000) + 1
	var b := PackedByteArray([_pid >> 8, _pid & 255])
	b.append_array(_str(topic))
	_packet(0xA2, b)

## publica (data vazio + retain = apaga a mensagem retida)
func publish(topic: String, data: Dictionary, retain := false, tipo := -1) -> void:
	if not connected:
		return
	var u := PackedByteArray()
	if not data.is_empty():
		u = JSON.stringify(data).to_utf8_buffer()
		if not pula_eco.is_empty():
			_eco_guarda(topic, u)
	if tipo < 0:
		tipo = tipo_envio
	if tipo < 0:
		tipo = 1 if not retain and topic.contains("/s/") else 0
	_publica(topic, u, retain, tipo)

## publica bytes como estão (voz: pacote binário, sem JSON nem base64)
func publish_bytes(topic: String, u: PackedByteArray, retain := false, tipo := -1) -> void:
	if not connected:
		return
	if not pula_eco.is_empty() and not u.is_empty():
		_eco_guarda(topic, u)
	if tipo < 0:
		tipo = tipo_envio
	_publica(topic, u, retain, maxi(tipo, 0))

## publica um texto JSON já montado (mensagem assinada: o texto tem que sair igual ao que foi assinado). Sem tipo:
## sai na ordem (uma assinada nunca é trocada por outra)
func publish_text(topic: String, text: String, retain := false, tipo := 0) -> void:
	if not connected:
		return
	var u := text.to_utf8_buffer()
	if not pula_eco.is_empty() and not u.is_empty():
		_eco_guarda(topic, u)
	_publica(topic, u, retain, tipo)

func _publica(topic: String, u: PackedByteArray, retain: bool, tipo := 0) -> void:
	if papel == 1:
		if _hub_ok():
			_hub._publica(topic, u, retain, tipo)
		return
	if not connected:
		return
	var agora := Time.get_ticks_msec()
	_recarrega(agora)
	if _fila.is_empty() and _pode(topic, u):
		_manda(topic, u, retain)
		return
	if tipo == 1 and not retain:
		var it = _fila_est.get(topic)
		if it is Array:
			(it as Array)[1] = u                    # a posição nova toma o lugar da que esperava (só a última vale)
			trocadas += 1
			return
	var item := [topic, u, retain, tipo, agora]
	_fila.append(item)
	if tipo == 1 and not retain:
		_fila_est[topic] = item
	else:
		_fila_est.erase(topic)                      # o estado seguinte vem depois desta (a ordem no tópico fica)
	if _fila.size() > FILA_MAX:
		_apara()
	fila_max = maxi(fila_max, _fila.size())

## manda (e gasta do limite): a mensagem e os bytes dela
func _manda(topic: String, u: PackedByteArray, retain: bool) -> void:
	var b := _str(topic)
	b.append_array(u)
	_packet(0x30 | (1 if retain else 0), b)
	_fichas -= 1.0
	_bytes -= float(b.size() + 4)
	enviadas += 1
	bytes_env += b.size() + 4

## cabe agora no limite? (uma mensagem maior que o balde de bytes inteiro sai quando ele está cheio)
func _pode(topic: String, u: PackedByteArray) -> bool:
	if _fichas < 1.0:
		return false
	var n := float(u.size() + topic.length() + 6)
	return _bytes >= n or _bytes >= BALDE_B

func _recarrega(agora: int) -> void:
	if _fichas_ms > 0:
		var dt := float(agora - _fichas_ms) / 1000.0
		_fichas = minf(BALDE, _fichas + dt * taxa)
		_bytes = minf(BALDE_B, _bytes + dt * taxa_b)
	_fichas_ms = agora

## manda o que esperava na fila, no ritmo do limite (a cada quadro)
func _esvazia(agora: int) -> void:
	if _fila.is_empty():
		return
	_recarrega(agora)
	while not _fila.is_empty():
		var it: Array = _fila[0]
		var tp := String(it[0])
		if int(it[3]) == 2 and agora - int(it[4]) > VOZ_MAX_MS:
			_fila.pop_front()
			jogadas += 1                            # voz atrasada: não serve mais
			continue
		if not _pode(tp, it[1]):
			break
		_fila.pop_front()
		if int(it[3]) == 1 and _fila_est.get(tp) == it:
			_fila_est.erase(tp)
		_manda(tp, it[1], bool(it[2]))

## fila grande demais (a conexão não está dando conta): sai primeiro a voz, depois estado, depois o mais velho
func _apara() -> void:
	for tipo in [2, 1, 0]:
		for i in _fila.size():
			var it: Array = _fila[i]
			if int(it[3]) == tipo and (tipo != 0 or not bool(it[2])):
				if tipo == 1 and _fila_est.get(String(it[0])) == it:
					_fila_est.erase(String(it[0]))
				_fila.remove_at(i)
				jogadas += 1
				return
	_fila.pop_front()
	jogadas += 1

## vai fechar de propósito: manda já tudo o que esperava (menos voz), sem esperar o ritmo
## ainda tem mensagem deste tópico esperando a vez na fila (quem manda só o que mudou espera a anterior sair)
func na_fila(topic: String) -> bool:
	if papel == 1:
		return _hub != null and is_instance_valid(_hub) and bool(_hub.na_fila(topic))
	if _fila_est.has(topic):
		return true
	for it in _fila:
		if String(it[0]) == topic:
			return true
	return false

func _despeja() -> void:
	for it in _fila:
		if int(it[3]) != 2:
			_manda(String(it[0]), it[1], bool(it[2]))
	_limpa_fila()

## conexão acabou: o que esperava se perde (como qualquer mensagem sem conexão; quem precisa repete)
func _limpa_fila() -> void:
	_fila.clear()
	_fila_est.clear()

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

## o mesmo para um cliente da conexão única (o texto já vem copiado)
func _eco_volta_pl(topic: String, pl: PackedByteArray) -> bool:
	var l = pula_eco.get(topic)
	if not (l is Array) or (l as Array).is_empty():
		return false
	for i in (l as Array).size():
		var u: PackedByteArray = (l as Array)[i]
		if u.size() == pl.size() and u == pl:
			(l as Array).remove_at(i)
			return true
	return false

func close() -> void:
	if papel == 1:
		_solta()
		return
	if connected:
		_despeja()                                  # o que esperava na fila sai antes de fechar (o "saí" da partida)
		_packet(0xE0, PackedByteArray())
	ws.close()
	connected = false
	_limpa_fila()
	if papel == 2:
		_cai()

## fecha de vez (sem reconectar): o resto do que foi mandado ainda sai enquanto o nó existir
func encerrar() -> void:
	close()
	parado = true

func _process(dt: float) -> void:
	if papel == 1:
		return
	ws.poll()
	if not _velhos.is_empty():
		_poll_velhos()
	if parado or not _iniciado:
		return
	var agora := Time.get_ticks_msec()
	var un := Time.get_unix_time_from_system()
	var sem_rodar := agora - _ult_proc if _ult_proc > 0 else 0     # quanto tempo o jogo ficou sem rodar
	if _ult_unix > 0.0:
		sem_rodar = maxi(sem_rodar, int((un - _ult_unix) * 1000.0))  # (o celular dormindo não conta no relógio do jogo)
	_ult_proc = agora
	_ult_unix = un
	_resolve_tick(agora)
	if papel == 2:
		_hub_tick(agora)
		if not _iniciado:
			return
	var st := ws.get_ready_state()
	if st != WebSocketPeer.STATE_CLOSING:
		_fechando_ms = 0
	if st == WebSocketPeer.STATE_OPEN:
		if not _hello_ok:
			_hello()                                # o pedido de entrada vai uma vez só por conexão
			_hello_ok = true
			_open_ms = agora
		_read()
		if ws.get_ready_state() != WebSocketPeer.STATE_OPEN or not _hello_ok:
			return                                  # (a leitura largou esta conexão)
		if not connected:
			if agora - _open_ms > ACK_MAX:
				_descarta(false)                    # aberto mas o servidor não respondeu a entrada: começa de novo
			return
		if sem_rodar > 50000:
			_descarta(true)                         # ficou quase 1 min parado (segundo plano): o servidor já largou esta
			return
		if sem_rodar > 8000:
			conferir()                              # voltou do segundo plano: confere já se a conexão ainda vive
		if _espera_resp > 0 and agora - _espera_resp > _resp_max:
			_descarta(true)                         # pediu resposta e nada chegou: conexão morta, troca por outra
			return
		if (falhas > 0 or _curtas > 0) and agora - _ok_ms > 30000:
			falhas = 0                              # ficou de pé: a próxima queda volta a tentar rápido
			_curtas = 0
		if agora - _ping_ms >= PING_MS:
			_pinga(RESP_MAX)
		if connected:
			_esvazia(agora)
	elif st == WebSocketPeer.STATE_CONNECTING:
		if agora - _con_ms > CON_MAX:
			_descarta(false)                        # sem resposta: desiste desta e tenta de novo
	elif st == WebSocketPeer.STATE_CLOSING:
		if _fechando_ms == 0:
			_fechando_ms = agora
		elif agora - _fechando_ms > 2500:
			_descarta(true)                         # fechando sem fim (a conexão morta não responde o fechamento)
	elif st == WebSocketPeer.STATE_CLOSED:
		if _proxima < 0:
			_descarta(connected)                    # fechou sozinha (o servidor largou, a internet caiu ou nem abriu)
		elif agora >= _proxima:
			_connect()

## as conexões largadas terminam de mandar o que tinham (o DISCONNECT) e somem
func _poll_velhos() -> void:
	var agora := Time.get_ticks_msec()
	for i in range(_velhos.size() - 1, -1, -1):
		var v: Array = _velhos[i]
		var w: WebSocketPeer = v[0]
		w.poll()
		if w.get_ready_state() == WebSocketPeer.STATE_CLOSED or agora > int(v[1]):
			_velhos.remove_at(i)

## ping pedindo resposta em até max_ms (qualquer coisa que chegar do servidor vale como resposta)
func _pinga(max_ms: int) -> void:
	var agora := Time.get_ticks_msec()
	_packet(0xC0, PackedByteArray())
	_ping_ms = agora
	if _espera_resp == 0:
		_espera_resp = agora
		_resp_max = max_ms
	else:
		_resp_max = mini(_resp_max, agora - _espera_resp + max_ms)

## confere já se a conexão vive (ping com resposta curta). Desconectado esperando a próxima tentativa: tenta agora.
## Chamado ao voltar do segundo plano e quando o jogador atualiza a lista de amigos
func conferir() -> void:
	if papel == 1:
		if _hub_ok():
			_hub.conferir()
		return
	if parado or not _iniciado:
		return
	if connected:
		_pinga(ACORDA_MAX)
	elif ws.get_ready_state() == WebSocketPeer.STATE_CLOSED and _proxima >= 0:
		falhas = mini(falhas, 1)
		_curtas = 0
		_proxima = Time.get_ticks_msec()

## larga esta conexão (morta, recusada ou presa fechando) sem esperar o servidor e agenda a próxima tentativa
## (rapido: em ~1 s; senão espera mais a cada falha seguida, para não martelar um servidor cheio)
func _descarta(rapido: bool) -> void:
	var agora := Time.get_ticks_msec()
	if connected:
		quedas += 1
		if agora - _ok_ms < 10000:
			_curtas += 1                            # caiu logo depois de entrar
		else:
			_curtas = 0
			falhas = 0
	else:
		falhas += 1                                 # nem chegou a entrar
		_ip_i += 1                                  # a próxima vai por outro endereço
		if falhas % 8 == 0 and _url() == URL:
			IP.clear_cache(HOST)                    # endereços velhos? pede de novo ao DNS
			_ips.clear()
			_res_ult = -100000
	if papel == 2 and _curtas >= 3 and _id_extra == "":
		_id_extra = "_" + str(_rng.randi() % 1000)  # outro conectando com o mesmo nome? troca o nome
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN or st == WebSocketPeer.STATE_CONNECTING:
		ws.close()
	ws = WebSocketPeer.new()                        # a velha some (e o socket dela fecha junto)
	connected = false
	_hello_ok = false
	_espera_resp = 0
	_buf.clear()
	_limpa_fila()
	if papel == 2:
		_cai()
	_agenda(rapido)

func _agenda(rapido: bool) -> void:
	var s := 0.0
	if rapido and _curtas < 2:
		s = _rng.randf_range(0.6, 1.4)
	else:
		var n := maxi(falhas, _curtas)
		s = minf(1.5 * pow(1.7, float(n)), 20.0) * _rng.randf_range(0.7, 1.0)
	_proxima = Time.get_ticks_msec() + int(s * 1000.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if papel == 1:
			_solta()
		return
	if papel == 1:
		return
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		conferir()                                  # o app voltou: a conexão pode ter morrido enquanto estava parado

## lendo agora (uma mensagem que chame ler() lá dentro não lê de novo as mesmas)
var _lendo := false

## lê as mensagens que chegaram. Anda pelo buffer e corta uma vez só no fim (antes cortava a cada mensagem: com
## muitas juntas, depois de uma travada da internet, copiava o resto do buffer de novo a cada uma)
func _read() -> void:
	if _lendo:
		return
	_lendo = true
	if ws.get_available_packet_count() > 0:
		_rx_ms = Time.get_ticks_msec()              # chegou algo do servidor: a conexão está viva
		_espera_resp = 0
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
			# CONNACK: o segundo byte é a resposta (0 = aceito; outro = recusado: servidor cheio ou entradas demais)
			if len >= 2 and _buf[ini + 1] != 0:
				_lendo = false
				falhas += 1                         # recusou: espera bem mais antes de tentar de novo
				_descarta(false)
				return
			connected = true
			_ok_ms = Time.get_ticks_msec()
			_proxima = -1
			_ping_ms = _ok_ms
			if papel == 2:
				_hub_entrou()
			elif on_connected.is_valid():
				on_connected.call()
		elif kind == 3 and len >= 2:
			var tl := (_buf[ini] << 8) | _buf[ini + 1]
			var topic := _buf.slice(ini + 2, mini(ini + 2 + tl, at)).get_string_from_utf8()
			var off := ini + 2 + tl
			if (head >> 1) & 3 > 0:
				off += 2
			if papel == 2:
				_distribui(topic, off, at, head & 1 == 1)
				continue
			if at > off and not pula_eco.is_empty() and _eco_volta(topic, off, at):
				continue                                # a minha própria mensagem voltando: quem lê jogaria fora
			if binario:
				if at > off and on_message.is_valid():
					on_message.call(topic, _buf.slice(off, at))
				continue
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
	if papel == 1:
		if _hub_ok():
			_hub.ler()
		return
	if parado or not connected:
		return
	ws.poll()
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_read()

func _exit_tree() -> void:
	if papel == 1:
		return                  # cliente: continua ligado (pode só estar mudando de pai); solta quando for apagado
	if papel == 2:
		ws.close()              # o jogo fechando: sem DISCONNECT (o servidor manda o "offline" do social)
		return
	close()

# ================================================================ conexão única

## a conexão única do celular (cria na primeira vez; fica na raiz até o jogo fechar)
static func _pega_hub() -> Node:
	if is_instance_valid(_hub_unico) and not _hub_unico.is_queued_for_deletion():
		return _hub_unico
	var h: Node = load("res://scripts/mqtt.gd").new()
	h.name = HUB_NOME
	h.papel = 2
	h.process_mode = Node.PROCESS_MODE_ALWAYS
	_hub_unico = h
	var tr := Engine.get_main_loop() as SceneTree
	if tr != null and tr.root != null:
		tr.root.add_child.call_deferred(h)
	return h

## o hub existe? (testes e tela: estado da conexão)
static func hub() -> Node:
	return _hub_unico if is_instance_valid(_hub_unico) else null

## nome desta instalação (6 letras sorteadas uma vez, guardadas só neste celular: não vai para a nuvem)
static func _inst() -> String:
	if _inst_id != "":
		return _inst_id
	var p := "user://mq_inst.txt"
	var s := ""
	if FileAccess.file_exists(p):
		var f := FileAccess.open(p, FileAccess.READ)
		if f:
			s = f.get_as_text().strip_edges()
	if s.length() != 6:
		var c := "abcdefghijkmnpqrstuvwxyz23456789"
		var r := Crypto.new().generate_random_bytes(6)
		s = ""
		for i in 6:
			s += c[r[i] % c.length()]
		var w := FileAccess.open(p, FileAccess.WRITE)
		if w:
			w.store_string(s)
	_inst_id = s
	return s

## nome da conexão única: o mesmo a cada abertura do jogo neste celular com esta conta. Reabriu o jogo depois de a
## conexão morrer sem aviso: o servidor troca a velha pela nova na hora (o "offline" dela sai antes da entrada nova,
## não um minuto depois por cima do "online")
func _id_hub() -> String:
	var me := str(Game.profile.get("id", "")).replace("DZ-", "")
	if me.length() < 4 or me.length() > 12:
		me = "x"
	return "dz_" + me + "_" + _inst() + _id_extra

func _hub_ok() -> bool:
	return is_instance_valid(_hub) and not parado

## hub: um cliente chegou
func _liga(c: Node) -> void:
	if not _clientes.has(c):
		_clientes.append(c)
	_vazio_ms = 0
	if not _iniciado:
		_iniciado = true
		_rng.randomize()
		_proxima = Time.get_ticks_msec() + 150      # um instante: quem nasce junto (o social) entra antes do pedido
	elif connected:
		c.connected = true
		c.call_deferred("_avisa_entrou")

## cliente: a conexão única já estava de pé quando cheguei: on_connected agora (como numa conexão nova)
func _avisa_entrou() -> void:
	if papel != 1 or not _hub_ok() or not _hub.connected or _serie_vista == _hub._serie:
		return
	connected = true
	_serie_vista = _hub._serie
	if on_connected.is_valid():
		on_connected.call()

## cliente: sai da conexão única (fechou ou foi apagado)
func _solta() -> void:
	if is_instance_valid(_hub):
		_hub._desliga(self)
	_hub = null
	connected = false
	_filtros.clear()
	_curingas.clear()

## hub: a conexão entrou (CONNACK): todos os clientes ficam conectados e assinam de novo (on_connected)
func _hub_entrou() -> void:
	_serie += 1
	_conta.clear()
	var l := _clientes.duplicate()
	for c in l:
		if is_instance_valid(c) and c._hub == self and not c.parado:
			c.connected = true
			c._filtros.clear()
			c._curingas.clear()
	for c in l:
		if not is_instance_valid(c) or c._hub != self or c.parado or c._serie_vista == _serie:
			continue
		c._serie_vista = _serie
		if c.on_connected.is_valid():
			c.on_connected.call()

## hub: a conexão acabou: os clientes ficam desconectados e sem assinaturas (a próxima conexão começa limpa)
func _cai() -> void:
	_conta.clear()
	for c in _clientes:
		if is_instance_valid(c):
			c.connected = false
			c._filtros.clear()
			c._curingas.clear()

## hub: um cliente saiu (as assinaturas que só ele tinha saem do servidor)
func _desliga(c: Node) -> void:
	var i := _clientes.find(c)
	if i < 0:
		return
	_clientes.remove_at(i)
	var tirar: Array = []
	for f in c._filtros:
		var n := int(_conta.get(f, 0)) - 1
		if n <= 0:
			_conta.erase(f)
			tirar.append(f)
		else:
			_conta[f] = n
	if connected:
		for f in tirar:
			_desassina_pacote(String(f))
	if _clientes.is_empty():
		_vazio_ms = Time.get_ticks_msec()

func _assina(c: Node, topics: Array) -> void:
	if not connected:
		return
	var agora := Time.get_ticks_msec()
	for t in topics:
		var s := String(t)
		if not c._filtros.has(s):
			_conta[s] = int(_conta.get(s, 0)) + 1
		c._filtros[s] = agora
		if s.contains("+") or s.contains("#"):
			c._curingas[s] = s.split("/")
	_assina_pacote(topics)

func _desassina(c: Node, topics: Array) -> void:
	for t in topics:
		var s := String(t)
		if not c._filtros.has(s):
			continue
		c._filtros.erase(s)
		c._curingas.erase(s)
		var n := int(_conta.get(s, 0)) - 1
		if n <= 0:
			_conta.erase(s)
			if connected:
				_desassina_pacote(s)
		else:
			_conta[s] = n

## o último aviso que a conexão única deve levar (o do cliente principal: o social)
func _aviso_quer() -> Array:
	for c in _clientes:
		if is_instance_valid(c) and c.principal and not c.parado and c.will_topic != "":
			return [c.will_topic, c.will_msg]
	return ["", ""]

func _hub_tick(agora: int) -> void:
	if connected:
		var av := _aviso_quer()
		if av[0] + "\n" + av[1] != _aviso_con:
			# o social entrou depois da entrada (ou saiu: outra conta): conexão nova com o aviso certo. O DISCONNECT
			# faz o servidor jogar fora o aviso velho (a conta que saiu daqui não aparece offline por engano)
			if _aviso_dif_ms == 0:
				_aviso_dif_ms = agora
			elif agora - _aviso_dif_ms > 800:
				_aviso_dif_ms = 0
				_troca()
		else:
			_aviso_dif_ms = 0
	if _clientes.is_empty() and _vazio_ms > 0 and agora - _vazio_ms > 60000:
		close()                                     # ninguém usa há 1 min: desliga (volta quando alguém chegar)
		_iniciado = false
		_vazio_ms = 0

## hub: troca a conexão por uma nova já (DISCONNECT limpo na velha)
func _troca() -> void:
	if connected:
		_despeja()
		_packet(0xE0, PackedByteArray())
	ws.close()
	_velhos.append([ws, Time.get_ticks_msec() + 2000])
	ws = WebSocketPeer.new()
	connected = false
	_hello_ok = false
	_espera_resp = 0
	_buf.clear()
	_cai()
	_proxima = Time.get_ticks_msec() + 200

## hub: entrega uma mensagem para cada cliente que assinou o tópico. Retida (o servidor manda ao assinar): só para
## quem assinou agora ou se mudou (outro cliente assinando o mesmo tópico não repete a de quem já tinha)
func _distribui(topic: String, off: int, fim: int, retida: bool) -> void:
	if _clientes.is_empty():
		return
	var agora := Time.get_ticks_msec()
	var pl := _buf.slice(off, fim) if fim > off else PackedByteArray()
	var h := hash(pl) if retida else 0
	var partes := PackedStringArray()
	var txt := ""
	var lido := false
	var n := 0
	for c in _clientes.duplicate():
		if not is_instance_valid(c) or c._hub != self or c.parado or not c.on_message.is_valid():
			continue
		var quer := 0
		if c._filtros.has(topic):
			quer = 2 if agora - int(c._filtros[topic]) < RETIDA_MS else 1
		if quer < 2 and not c._curingas.is_empty():
			if partes.is_empty():
				partes = topic.split("/")
			for f in c._curingas:
				if _bate(c._curingas[f], partes):
					quer = 2 if agora - int(c._filtros.get(f, 0)) < RETIDA_MS else 1
					if quer == 2:
						break
		if quer == 0:
			continue
		if retida:
			if quer == 1 and int(c._ret.get(topic, -1)) == h:
				continue
			c._ret[topic] = h
		if not c.pula_eco.is_empty() and not pl.is_empty() and c._eco_volta_pl(topic, pl):
			continue
		if c.binario:
			if not pl.is_empty():
				c.on_message.call(topic, pl)
				n += 1
			continue
		if not lido:
			lido = true
			txt = pl.get_string_from_utf8() if not pl.is_empty() else ""
		var data = JSON.parse_string(txt) if txt != "" else {}     # cada cliente com a sua cópia
		if data == null:
			data = {}
		if not (data is Dictionary):
			return
		c.raw_text = txt
		c.on_message.call(topic, data)
		n += 1

## o filtro (partes, com + e #) pega o tópico (partes)?
static func _bate(f: PackedStringArray, t: PackedStringArray) -> bool:
	for i in f.size():
		var p := f[i]
		if p == "#":
			return true
		if i >= t.size():
			return false
		if p != "+" and p != t[i]:
			return false
	return f.size() == t.size()

## estado para testes e diagnóstico
static func estado() -> Dictionary:
	var h := hub()
	if h == null:
		return {"hub": false}
	return {"hub": true, "conectado": h.connected, "clientes": h._clientes.size(), "falhas": h.falhas,
		"quedas": h.quedas, "assinaturas": h._conta.size(), "serie": h._serie, "ips": h._ips.size(),
		"enviadas": h.enviadas, "trocadas": h.trocadas, "jogadas": h.jogadas, "fila": h._fila.size(),
		"fila_max": h.fila_max}
