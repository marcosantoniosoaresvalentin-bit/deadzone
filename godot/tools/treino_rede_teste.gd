extends SceneTree
## teste da rede da VILA DE TREINO com dois jogos no servidor local (só no computador; nunca no servidor público):
##   python3 wsmqtt2.py 8890 --quiet &
##   godot --headless --path . -s res://tools/treino_rede_teste.gd -- --perfil=trn_a --quem=a --no-net-check \
##       --broker=ws://127.0.0.1:8890 --fim=90
##   godot --headless --path . -s res://tools/treino_rede_teste.gd -- --perfil=trn_b --quem=b --no-net-check \
##       --broker=ws://127.0.0.1:8890 --fim=90
## Entra direto na Vila (sem lobby e sem Campo) e escreve a cada 2 s: conectado, quantos a Vila mostra (net.count())
## e quem está na lista. Opções:
##   --fim=N          fecha o jogo aos N s
##   --sai=N          aos N s passa pela porta para o Campo de Treino (sai da Vila)
##   --volta=N        aos N s passa pela porta de volta para a Vila
##   --mata=N         aos N s o servidor local derruba a minha conexão (porta de controle: a do servidor + 1000)
##   --buraco=N,S     aos N s a minha conexão fica muda por S s (morta sem aviso, como no celular)
##   --anda           anda de um lado para o outro (a posição muda)
##   --social         o social (amigos, com o "último aviso") liga na conexão única antes da Vila, como no jogo
##   --crash=N        aos N s o jogo morre de uma vez (sem o "tchau"): os outros tiram o boneco pelo tempo sem estado
##   --antigo=CAMINHO comparar: troca a rede da Vila por outro net.gd (por exemplo a versão anterior, salva fora do jogo)
var quem := "a"
var t := 0.0
var fim := 90.0
var sai := -1.0
var volta := -1.0
var mata := -1.0
var buraco := -1.0
var buraco_s := 0.0
var anda := false
var social := false
var crash := -1.0
var antigo := ""
var _ult := -1
var _cena := ""
var _feito := {}
const MQTT := preload("res://scripts/mqtt.gd")

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quem="):
			quem = a.substr(7)
		elif a.begins_with("--fim="):
			fim = float(a.substr(6))
		elif a.begins_with("--sai="):
			sai = float(a.substr(6))
		elif a.begins_with("--volta="):
			volta = float(a.substr(8))
		elif a.begins_with("--mata="):
			mata = float(a.substr(7))
		elif a.begins_with("--buraco="):
			var p := a.substr(9).split(",")
			buraco = float(p[0])
			buraco_s = float(p[1]) if p.size() > 1 else 30.0
		elif a == "--anda":
			anda = true
		elif a == "--social":
			social = true
		elif a.begins_with("--crash="):
			crash = float(a.substr(8))
		elif a.begins_with("--antigo="):
			antigo = a.substr(9)
	Game.init()
	Game.profile.name = "Treino " + quem.to_upper()
	Game.sel.tab = "tr"
	Game.sel.map = "Vila de Treino"
	Game.sel["train_zone"] = "vila"
	Game.carry = {}
	if social:
		load("res://scripts/social.gd").get_or_make()      # como vindo do saguão: a conexão única já tem o social
	change_scene_to_file("res://scenes/Match.tscn")

func P(s: String) -> void:
	print("[%s %6.1f] %s" % [quem, t, s])

## a minha conexão no servidor local (o nome com que ela entrou)
func _cid() -> String:
	var sc = current_scene
	var net = sc.get("net") if sc != null else null
	if net != null and is_instance_valid(net):
		if net.get("ws") != null:
			return "dzg_" + String(net.id)            # net.gd antigo: conexão própria
		var m = net.get("mq")
		if m != null and is_instance_valid(m) and int(m.papel) == 0:
			return String(m.client_id)                # --mq-separado: a Vila com conexão própria
	var h := MQTT.hub()
	return String(h.client_id) if h != null else ""

## manda um comando para a porta de controle do servidor local
func _controle(cmd: String) -> void:
	var porta := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--broker="):
			porta = int(a.substr(9).get_slice(":", 2).get_slice("/", 0))
	if porta <= 0:
		return
	var tcp := StreamPeerTCP.new()
	if tcp.connect_to_host("127.0.0.1", porta + 1000) != OK:
		P("controle: não conectou")
		return
	var t0 := Time.get_ticks_msec()
	while tcp.get_status() == StreamPeerTCP.STATUS_CONNECTING and Time.get_ticks_msec() - t0 < 2000:
		tcp.poll()
		OS.delay_msec(10)
	tcp.put_data((cmd + "\n").to_utf8_buffer())
	var resp := ""
	while Time.get_ticks_msec() - t0 < 3000 and not resp.contains("\n"):
		tcp.poll()
		var n := tcp.get_available_bytes()
		if n > 0:
			resp += tcp.get_utf8_string(n)
		else:
			OS.delay_msec(10)
	tcp.disconnect_from_host()
	P("controle: %s -> %s" % [cmd, resp.strip_edges()])

func _uma_vez(k: String) -> bool:
	if _feito.has(k):
		return false
	_feito[k] = true
	return true

func _process(dt: float) -> bool:
	t += dt
	if t > fim:
		P("FIM")
		quit()
		return false
	var sc = current_scene
	if sc == null:
		return false
	if String(sc.name) != _cena:
		_cena = String(sc.name)
		P("CENA " + _cena)
	if sc.get("world") == null or sc.get("player") == null or sc.world == null:
		return false
	var zona := String(sc.world.get("zone"))
	var net = sc.get("net")
	if antigo != "" and net != null and is_instance_valid(net) and net.get("ws") == null:
		var velho: Node = load(antigo).new()
		net.leave()
		sc.remove_child(net)
		net.queue_free()
		sc.add_child(velho)
		velho.call("setup", sc.player, sc.gun)
		sc.gun.net = velho
		sc.net = velho
		net = velho
		P("rede da Vila trocada por " + antigo)
	if int(t / 2.0) != _ult:
		_ult = int(t / 2.0)
		if net != null and is_instance_valid(net):
			var L: Array = []
			for k in net.peers:
				L.append("%s=%s" % [k, String(net.peers[k].n)])
			P("zona=%s conectado=%s online=%d lista=[%s] eu=%s hub=%s" % [zona, str(net.connected), int(net.count()),
				", ".join(L), String(net.id), str(MQTT.estado())])
		else:
			P("zona=%s (sem rede) hub=%s" % [zona, str(MQTT.estado())])
	if anda and sc.player != null:
		sc.player.move_in = Vector2(1, 0) if int(t / 3.0) % 2 == 0 else Vector2(-1, 0)
	if sai > 0.0 and t >= sai and zona == "vila" and _uma_vez("sai"):
		P("SAI da Vila (porta para o Campo)")
		sc.go_zone("campo")
	if volta > 0.0 and t >= volta and zona == "campo" and _uma_vez("volta"):
		P("VOLTA para a Vila")
		sc.go_zone("vila")
	if mata > 0.0 and t >= mata and _uma_vez("mata"):
		_controle("kill " + _cid())
	if buraco > 0.0 and t >= buraco and _uma_vez("buraco"):
		_controle("blackhole %s %d" % [_cid(), int(buraco_s)])
	if crash > 0.0 and t >= crash and _uma_vez("crash"):
		P("CRASH (o jogo morre sem o tchau)")
		OS.kill(OS.get_process_id())
	return false
