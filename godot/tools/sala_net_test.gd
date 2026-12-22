## teste (só no computador): REDE DA SALA PERSONALIZADA (scripts/sala_net.gd) com 3 jogos headless ao mesmo tempo
## no broker local, cada um com um papel e um perfil próprio (Game.profile mudado aqui, sem arquivo de perfil):
##   godot --headless --path . -s res://tools/sala_net_test.gd -- --salat=dono|m1|m2 --salarun=<n> \
##         --broker=ws://127.0.0.1:8891 [--salaperda=0.15]
## Os três combinam os passos por marcas retidas no mesmo broker (dz3d/teste/salat/<n>/<papel>/<marca>).
## --salaperda: cada jogo joga fora essa fração das mensagens da sala que recebe (rede ruim, QoS 0).
## Cada conferência imprime "SALAT <papel> ok ..." ou "SALAT <papel> FALHA ..."; no fim
## "SALAT <papel> FIM ok=<n> falhas=<n>".
## Cobre: sala privada 2v2 com senha e nome estranho; lista (anúncio retido) em poucos segundos; senha errada/certa;
## lados equilibrados; troca de equipe (zera o PRONTO); duas pessoas na mesma vaga; PRONTO; iniciar() sem todos
## prontos; começo igual nos 3; entrar em sala em jogo; voltar à sala em jogo com o mesmo ID; 1v1 cheia com os dois
## entrando junto com o dono ainda conectando; lixo na rede; expulsar; regras dos 8 s (membro sem rede, dono caído);
## dono saindo (fechou + anúncio apagado na hora); anúncio velho / estragado na lista; entrar sem resposta do dono
## (sala cheia, sala com vaga, código que ninguém usa, código inválido).
## Diagnóstico: "rede N: on/off" (conexões), o canal de controle também ouve a lista (sem perda) para comparar.
extends SceneTree

const SalaNet := preload("res://scripts/sala_net.gd")
const MQTT := preload("res://scripts/mqtt.gd")
const PAPEIS := ["dono", "m1", "m2"]
const IDS := {"dono": "DZ-TDONO1", "m1": "DZ-TMEMB1", "m2": "DZ-TMEMB2"}
const NOMES := {"dono": "Trovao", "m1": "Neblina", "m2": "Faisca"}
const FOTOS := {"dono": 3, "m1": 5, "m2": 9}       # 9: fora do limite (a sala guarda 7)
const NIVEIS := {"dono": 30, "m1": 12, "m2": 7}
const NOME_ESTRANHO := "  Sala\t do\u200b [b]Marco[/b]\u202e 😀 com nome comprido demais  "
const NOME_LIMPO := "Sala do bMarco/b com"
const SENHA := "abc123"

var papel := ""
var eu := ""
var run := "0"
var perda := 0.0
var build := 0
var T := ""
var ctl: MQTT = null
var marcas := {}
var n_ok := 0
var n_falha := 0
var eventos := {}          # instance_id da sala -> [eventos]
var nets: Array = []
var _fim_feito := false
var anun := {}             # o que o canal de controle (sem perda) viu na lista: id -> {ms, st, n}
var _falsos_on := false
var _sem_resp_fim := false
var lista_rx: Array = []   # o que o MQTT da lista recebeu antes da perda simulada: [ms, id, st]

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salat="):
			papel = a.substr(8)
		elif a.begins_with("--salarun="):
			run = a.substr(10)
		elif a.begins_with("--salaperda="):
			perda = clampf(a.substr(12).to_float(), 0.0, 0.9)
	if not IDS.has(papel):
		print("SALAT ? papel desconhecido: '%s' (use --salat=dono|m1|m2)" % papel)
		quit(1)
		return
	eu = IDS[papel]
	# perfil próprio deste papel (sem Game.init: só o que a rede da sala usa)
	Game.profile["id"] = eu
	Game.profile["name"] = NOMES[papel]
	Game.profile["pic"] = FOTOS[papel]
	Game.profile["level"] = NIVEIS[papel]
	var v = JSON.parse_string(FileAccess.get_file_as_string("res://version.json"))
	if v is Dictionary:
		Game.version = v
	build = int(Game.version.get("build", 0))
	T = "dz3d/teste/salat/%s/" % run
	create_timer(260.0).timeout.connect(func():
		_ok(false, "tempo do teste acabou")
		_fim())
	_roda()

func _roda() -> void:
	await process_frame
	print("SALAT %s .. começo: id=%s build=%d perda=%.2f" % [papel, eu, build, perda])
	_vigia()
	if not _ok(await _liga_ctl(), "canal de controle conectado"):
		_fim()
		return
	if papel == "dono":
		await _dono()
	else:
		await _membro()
	_fim()

func _fim() -> void:
	if _fim_feito:
		return
	_fim_feito = true
	print("SALAT %s FIM ok=%d falhas=%d" % [papel, n_ok, n_falha])
	for n in nets:
		if is_instance_valid(n):
			n.queue_free()
	await create_timer(1.5).timeout
	quit(0 if n_falha == 0 else 1)

# ---------------- ajudas ----------------

## registra quando o MQTT de cada sala conecta/cai (para entender falhas)
func _vigia() -> void:
	var antes := {}
	while not _fim_feito:
		for i in nets.size():
			var n = nets[i]
			if not is_instance_valid(n):
				continue
			var m = n.mq
			var c: String = ("on %d" % m.get_instance_id()) if m != null and is_instance_valid(m) and m.connected else "off"
			if antes.get(i, "off") != c:
				_log("rede %d: %s (%d ms)" % [i, c, Time.get_ticks_msec()])
				antes[i] = c
		await process_frame

## ouvir_lista() guardando tudo o que o MQTT da lista recebe (antes da perda simulada), para entender falhas
func _ouve(L: SalaNet) -> void:
	L.ouvir_lista()
	var m = L.mq
	if m != null and is_instance_valid(m):
		var orig: Callable = m.on_message
		m.on_message = func(t: String, d: Dictionary) -> void:
			lista_rx.append([Time.get_ticks_msec(), t.substr(t.rfind("/") + 1), d.get("st", "apagado")])
			orig.call(t, d)

## os últimos anúncios desta sala que chegaram ao MQTT da lista (há quantos ms)
func _rx_de(id: String) -> String:
	var r := []
	for e in lista_rx:
		if e[1] == id:
			r.append("%s -%d" % [e[2], Time.get_ticks_msec() - int(e[0])])
	return str(r.slice(maxi(0, r.size() - 6)))

func _ok(c: bool, txt: String) -> bool:
	if c:
		n_ok += 1
		print("SALAT %s ok %s" % [papel, txt])
	else:
		n_falha += 1
		print("SALAT %s FALHA %s" % [papel, txt])
	return c

func _log(txt: String) -> void:
	print("SALAT %s .. %s" % [papel, txt])

static func _agora() -> float:
	return Time.get_unix_time_from_system()

## espera f() dar verdadeiro (no máximo seg segundos)
func _ate(f: Callable, seg: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seg * 1000.0):
		if f.call():
			return true
		await process_frame
	return bool(f.call())

func _espera(seg: float) -> void:
	await create_timer(seg).timeout

func _liga_ctl() -> bool:
	ctl = MQTT.new()
	var RL := "dz3d/g1/salas/b%d/lista/" % build
	ctl.on_message = func(topic: String, d: Dictionary) -> void:
		if topic.begins_with(T) and not d.is_empty():
			marcas[topic.substr(T.length())] = d.get("v")
		elif topic.begins_with(RL):
			var a: Dictionary = anun.get(topic.substr(RL.length()), {"c": 0})
			anun[topic.substr(RL.length())] = {"ms": Time.get_ticks_msec(), "st": d.get("st", "apagado"), "c": int(a["c"]) + 1}
	ctl.on_connected = func() -> void:
		ctl.subscribe(T + "#")
		ctl.subscribe(RL + "+")
	root.add_child(ctl)
	ctl.start("salat_" + papel + "_" + str(randi() % 100000))
	return await _ate(func(): return ctl.connected, 10.0)

## marca retida no canal de controle (quem chega depois também vê)
func _marca(nome: String, v: Variant = true) -> void:
	ctl.publish(T + papel + "/" + nome, {"v": v}, true)

func _marca_de(quem: String, nome: String, seg := 60.0) -> Variant:
	var k := quem + "/" + nome
	if await _ate(func(): return marcas.has(k), seg):
		return marcas[k]
	_ok(false, "esperando a marca %s (%.0f s)" % [k, seg])
	return null

func _novo_net() -> SalaNet:
	var n: SalaNet = SalaNet.new()
	n.perda = perda
	root.add_child(n)
	nets.append(n)
	var ev: Array = []
	eventos[n.get_instance_id()] = ev
	n.entrou.connect(func(ok: bool, m: String) -> void:
		ev.append({"k": "entrou", "ok": ok, "m": m, "u": _agora()}))
	n.fechou.connect(func(m: String) -> void:
		ev.append({"k": "fechou", "m": m, "u": _agora()}))
	n.comecou.connect(func(info: Dictionary) -> void:
		ev.append({"k": "comecou", "info": info, "u": _agora()}))
	return n

## o primeiro evento k da sala (tira da fila); {} se não chegou a tempo
func _evento(n: SalaNet, k: String, seg: float) -> Dictionary:
	var ev: Array = eventos.get(n.get_instance_id(), [])
	var tem := func() -> bool:
		for e in ev:
			if String(e.get("k", "")) == k:
				return true
		return false
	if await _ate(tem, seg):
		for i in ev.size():
			if String(ev[i].get("k", "")) == k:
				var e: Dictionary = ev[i]
				ev.remove_at(i)
				return e
	return {}

func _conta_ev(n: SalaNet, k: String) -> int:
	var c := 0
	for e in eventos.get(n.get_instance_id(), []):
		if String(e.get("k", "")) == k:
			c += 1
	return c

static func _jj(n: SalaNet, pid: String) -> Dictionary:
	var j = n.sala.get("j", {})
	var e = j.get(pid, {}) if j is Dictionary else {}
	return e if e is Dictionary else {}

static func _lados(n: SalaNet) -> String:
	return str(n.sala.get("lados", []))

static func _papel_de(pid: String) -> String:
	for p in IDS:
		if IDS[p] == pid:
			return p
	return "?"

static func _nome_ok(s: String) -> bool:
	if s.length() < 3 or s.length() > 20 or s != s.strip_edges() or s.contains("  "):
		return false
	for i in s.length():
		var c := s.unicode_at(i)
		if c != 32 and not SalaNet._letra_ok(c):
			return false
	return true

# ---------------- conferências sem rede ----------------

func _unidade() -> void:
	var bons := true
	for i in 300:
		var c := SalaNet.codigo()
		if c.length() != 6:
			bons = false
		for ch in c:
			if not SalaNet.LETRAS.contains(ch) or ch in ["0", "O", "1", "I"]:
				bons = false
	_ok(bons, "codigo(): 300 códigos de 6 letras/números sem 0 O 1 I")
	_ok(SalaNet.hash_senha("K7Q2MX", "") == "" and SalaNet.hash_senha("K7Q2MX", "abc") == "K7Q2MX:abc".sha256_text(),
		"hash_senha: vazio sem senha, sha256 de id:senha com senha")
	var casos := [["  Olá\tMundo  ", 20, "Olá Mundo"], ["a\u200bb\u202ec", 20, "abc"], ["[b]X[/b]", 20, "bX/b"],
		["😀😀", 20, ""], ["Привет мир", 20, "Привет мир"], ["Z\u0337a\u0336l\u0338g\u0335o", 20, "Zalgo"],
		["abcdefghijklmnopqrstuvwxyz", 20, "abcdefghijklmnopqrst"], ["a\n\n b", 20, "a b"],
		["Tiếng Việt", 20, "Tiếng Việt"], ["   ", 20, ""], ["abc def", 4, "abc"], ["Çağrı ŞİMŞEK", 20, "Çağrı ŞİMŞEK"],
		["Sala 😀 do Zé", 20, "Sala do Zé"], [NOME_ESTRANHO, 20, NOME_LIMPO]]
	for c in casos:
		var r := SalaNet.limpa_nome(c[0], c[1])
		_ok(r == c[2], "limpa_nome(%s, %d) = %s" % [JSON.stringify(c[0]), c[1], JSON.stringify(r)])
	# o que chega da rede com tipo errado vira o padrão (String(5), int(null)... fecham o jogo de lançamento)
	_ok(SalaNet._num(5.9) == 5 and SalaNet._num("7", 3) == 3 and SalaNet._num(null) == 0 and SalaNet._num({}, -1) == -1
		and SalaNet._num(true) == 1, "_num com tipos errados")
	_ok(SalaNet._txt(5) == "" and SalaNet._txt(null, "x") == "x" and SalaNet._txt(&"ab") == "ab" and SalaNet._txt([1]) == "",
		"_txt com tipos errados")
	_ok(SalaNet._sim("sim") == false and SalaNet._sim(1.0) == true and SalaNet._sim(null) == false and SalaNet._sim(true),
		"_sim com tipos errados")
	_ok(SalaNet._limpa_ini({"host": 5, "m": "x", "side": 3}).is_empty() and SalaNet._limpa_ini(null).is_empty()
		and SalaNet._limpa_ini({"host": "DZ-A", "m": ["DZ-A"], "side": {"DZ-A": 0}, "sala": {"modo": "1v1"}}).is_empty(),
		"_limpa_ini recusa começo estragado ou com um lado vazio")
	_ok(SalaNet._id_ok("DZ-ABC123") and not SalaNet._id_ok("") and not SalaNet._id_ok("a/b") and not SalaNet._id_ok("x".repeat(30)),
		"_id_ok")

# ---------------- dono ----------------

func _dono() -> void:
	_unidade()
	var R := "dz3d/g1/salas/b%d/" % build
	# --- sala 1: 2v2 privada com senha e nome estranho ---
	var s1 := _novo_net()
	s1.criar(NOME_ESTRANHO, "2v2", "  " + SENHA + " ")
	var id1 := String(s1.sala.get("id", ""))
	var nm := String(s1.sala.get("nome", ""))
	_ok(s1.dono and SalaNet._codigo_ok(id1), "criou a sala %s (sou o dono)" % id1)
	_ok(nm == NOME_LIMPO and _nome_ok(nm), "nome estranho limpo e limitado: '%s' (%d letras)" % [nm, nm.length()])
	_ok(s1.sala.get("modo") == "2v2" and s1.sala.get("priv") == true and s1.sala.get("st") == "espera"
		and s1.sala.get("dono") == eu and s1.sala.get("b") == build, "2v2 privada em espera")
	_ok(_lados(s1) == str([[eu, ""], ["", ""]]), "lados iniciais %s" % _lados(s1))
	var ej := _jj(s1, eu)
	_ok(ej.get("n") == "Trovao" and ej.get("pr") == true and ej.get("pic") == 3 and ej.get("lv") == 30 and ej.get("mic") == false,
		"dono na sala e sempre PRONTO: %s" % str(ej))
	_ok(s1.vagas() == 2 and s1.meu_lado() == 0 and s1.lado_de("DZ-NINGUEM") == -1 and s1.lado_de("") == -1,
		"vagas()=2, meu_lado()=0, lado_de() de quem não está = -1")
	_ok(s1.prefixo() == R + "r/" + id1 + "/", "prefixo() = %s" % s1.prefixo())
	_ok(s1.todos_prontos() and s1.iniciar() == "lado_vazio", "sozinho: iniciar() = lado_vazio")
	s1.pronto(false)
	_ok(_jj(s1, eu).get("pr") == true, "dono continua PRONTO (pronto(false) não vale para o dono)")
	_ok(await _ate(func(): return s1.mq != null and s1.mq.connected, 10.0), "MQTT do dono conectado")
	_marca("nome1", nm)
	_marca("sala1", id1)
	# --- m1 e m2 entram ---
	await _marca_de("m1", "dentro1", 90.0)
	await _marca_de("m2", "dentro1", 90.0)
	_ok(await _ate(func(): return s1.lado_de(IDS.m1) >= 0 and s1.lado_de(IDS.m2) >= 0, 5.0), "m1 e m2 na sala")
	_ok(_lados(s1) == str([[eu, IDS.m2], [IDS.m1, ""]]),
		"lados equilibrados (m1 no lado com menos gente, m2 no empate: VERMELHA): %s" % _lados(s1))
	var j1 := _jj(s1, IDS.m1)
	var j2 := _jj(s1, IDS.m2)
	_ok(j1.get("n") == "Neblina" and j1.get("pr") == false and j1.get("lv") == 12 and j1.get("pic") == 5
		and j2.get("n") == "Faisca" and j2.get("pic") == 7 and j2.get("lv") == 7, "dados dos membros (foto 9 vira 7): %s %s" % [j1, j2])
	_marca("dois")
	# --- troca de equipe (m2) ---
	await _marca_de("m2", "trocou", 60.0)
	_ok(await _ate(func(): return _lados(s1) == str([[eu, ""], [IDS.m1, IDS.m2]]), 4.0), "m2 trocou de equipe: %s" % _lados(s1))
	_ok(_jj(s1, IDS.m2).get("pr") == false, "trocar de equipe zerou o PRONTO de m2")
	# --- duas pessoas atrás da mesma vaga (VERMELHA, vaga 1): o dono decide ---
	_marca("corrida")
	await _ate(func(): return String(s1.sala.get("lados", [[], []])[0][1]) != "", 8.0)
	await _espera(2.0)                           # o pedido do outro também chegou (e não deu em nada)
	var L: Array = s1.sala.get("lados", [[], []])
	var ganhou := String(L[0][1])
	var perdeu := IDS.m2 if ganhou == IDS.m1 else IDS.m1
	_ok((ganhou == IDS.m1 or ganhou == IDS.m2) and L[0][0] == eu and (L[1] as Array).has(perdeu) and (L[1] as Array).has(""),
		"mesma vaga: o dono deu para %s, o outro ficou na AMARELA: %s" % [_papel_de(ganhou), str(L)])
	_marca("corrida_ok", ganhou)
	# --- PRONTO e iniciar ---
	await _marca_de("m1", "pronto1", 60.0)
	_ok(await _ate(func(): return _jj(s1, IDS.m1).get("pr") == true, 5.0), "PRONTO de m1 chegou")
	_ok(await _ate(func(): return _jj(s1, IDS.m1).get("mic") == true, 5.0), "microfone de m1 aparece no estado")
	_ok(not s1.todos_prontos() and s1.iniciar() == "faltam_prontos", "iniciar() sem todos prontos = faltam_prontos")
	_marca("faltou")
	await _marca_de("m2", "pronto2", 60.0)
	_ok(await _ate(func(): return s1.todos_prontos(), 5.0), "todos prontos")
	_ok(s1.iniciar() == "", "iniciar() com todos prontos = \"\" (começou)")
	_ok(s1.iniciar() == "" and s1.sala.get("st") == "jogo", "segundo iniciar() não manda outro começo; sala em jogo")
	await _confere_comeco(s1, id1, nm)
	# --- sala 2: 1v1 pública; m1 e m2 entram juntos, com o dono ainda conectando ---
	await _marca_de("m1", "quer2", 90.0)
	await _marca_de("m2", "quer2", 90.0)
	var s2 := _novo_net()
	s2.criar("Duelo 1v1", "1v1", "")
	var id2 := String(s2.sala.get("id", ""))
	_marca("sala2", id2)                         # sai antes do MQTT da sala 2 conectar
	_ok(_lados(s2) == str([[eu], [""]]) and s2.vagas() == 1 and s2.sala.get("priv") == false, "1v1 pública criada")
	var r1 = await _marca_de("m1", "res2", 60.0)
	var r2 = await _marca_de("m2", "res2", 60.0)
	var ok1: bool = r1 is Dictionary and r1.get("ok") == true
	var ok2: bool = r2 is Dictionary and r2.get("ok") == true
	var recusa = r2 if ok1 else r1
	_ok(ok1 != ok2 and recusa is Dictionary and recusa.get("m") == "cheia",
		"1v1: um entrou e o outro recebeu 'cheia' (m1 %s, m2 %s)" % [str(r1), str(r2)])
	var dentro2 := IDS.m1 if ok1 else IDS.m2
	var fora2 := IDS.m2 if ok1 else IDS.m1
	_ok(await _ate(func(): return _lados(s2) == str([[eu], [dentro2]]), 3.0), "sala 2 cheia: %s" % _lados(s2))
	# --- lixo na rede: tudo ignorado, sem erro ---
	_lixo(R, s1.prefixo(), s2.prefixo(), id2)
	await _espera(2.5)
	_ok(_lados(s2) == str([[eu], [dentro2]]) and s2.sala.get("st") == "espera", "lixo na rede ignorado (sala 2 igual)")
	_ok(s1.sala.get("st") == "jogo" and s1.lado_de("DZ-LIXO02") == -1 and s1.lado_de("DZ-LIXO01") == -1,
		"lixo na rede ignorado (sala 1 igual)")
	_marca("lixo_ok")
	await _marca_de(_papel_de(dentro2), "lixo_visto", 30.0)
	# --- expulsar ---
	s2.expulsar(dentro2)
	_ok(s2.lado_de(dentro2) == -1 and _lados(s2) == str([[eu], [""]]), "expulsou %s" % _papel_de(dentro2))
	_marca("expulsou", dentro2)
	await _marca_de(_papel_de(fora2), "dentro2", 60.0)
	_ok(await _ate(func(): return _lados(s2) == str([[eu], [fora2]]), 5.0), "o outro entrou na vaga livre: %s" % _lados(s2))
	await _marca_de(_papel_de(dentro2), "reentrar", 60.0)
	_ok(s2.lado_de(dentro2) == -1, "o expulso continua fora")
	# --- sala 3: as regras dos 8 s ---
	var s3 := _novo_net()
	s3.criar("Sala Tres", "2v2", "")
	var id3 := String(s3.sala.get("id", ""))
	_marca("sala3", id3)
	await _marca_de("m1", "dentro3", 60.0)
	await _marca_de("m2", "dentro3", 60.0)
	_ok(await _ate(func(): return s3.lado_de(IDS.m1) >= 0 and s3.lado_de(IDS.m2) >= 0, 5.0), "m1 e m2 na sala 3")
	_marca("corta", _agora())                    # m2 fica sem rede
	var tc := _agora()
	var saiu: bool = await _ate(func(): return s3.lado_de(IDS.m2) == -1, 15.0)
	var dt := _agora() - tc
	_ok(saiu and dt >= 3.5 and dt <= 11.0, "o dono tirou m2 %.1f s depois do corte (8 s depois da última notícia)" % dt)
	_ok(s3.lado_de(IDS.m1) >= 0, "m1 (mandando 'vivo') continua na sala 3")
	await _marca_de("m2", "semrede", 30.0)
	await _marca_de("m1", "viu_m2_sair", 30.0)
	# o dono "cai" sem fechar a sala (o anúncio retido fica com a hora velha no servidor de teste)
	_marca("dono3_cai", _agora())
	s3.set_process(false)
	s3.mq.encerrar()
	await _marca_de("m1", "fechou3", 30.0)
	# --- o dono sai das salas 1 e 2 ---
	_marca("saiu", _agora())
	s2.sair()
	s1.sair()
	_ok(s1.sala.is_empty() and s2.sala.is_empty() and not s1.dono and not s2.dono and s2.prefixo() == "",
		"sair(): o dono fica fora das salas")
	await _marca_de("m1", "apagou", 60.0)
	await _marca_de("m2", "apagou", 60.0)
	# --- anúncios velhos e estragados na lista ---
	var agora := int(_agora())
	_falsos_on = true
	_repete_falsos(R, agora)
	await _espera(0.6)
	_marca("velhos", agora)
	await _marca_de("m1", "velhos_ok", 60.0)
	await _marca_de("m2", "velhos_ok", 60.0)
	_falsos_on = false
	await _espera(0.6)
	for id in ["ZZZZZZ", "YYYYYY", "AAAAAA", "BBBBBB", "DDDDDD", "minusc", "QQQQQQ", id3]:
		ctl.publish(R + "lista/" + id, {}, true)

## repete os anúncios falsos a cada 0,5 s (como um dono de verdade, mas sempre com a mesma hora)
func _repete_falsos(R: String, agora: int) -> void:
	while _falsos_on and not _fim_feito:
		_falsos(R, agora)
		await _espera(0.5)

## anúncios retidos falsos: um velho, um recente e alguns estragados
func _falsos(R: String, agora: int) -> void:
	ctl.publish(R + "lista/ZZZZZZ", {"id": "ZZZZZZ", "nome": "Sala Fantasma", "modo": "2v2", "priv": false, "n": 1, "max": 4,
		"dono_n": "Velho", "st": "espera", "ts": agora - 60, "b": build}, true)
	ctl.publish(R + "lista/YYYYYY", {"id": "YYYYYY", "nome": "Sala Recente", "modo": "4v4", "priv": true, "n": 3, "max": 8,
		"dono_n": "Novo", "st": "jogo", "ts": agora - 5, "b": build}, true)
	ctl.publish(R + "lista/AAAAAA", {"id": 5, "nome": [], "modo": 2, "ts": "agora", "n": {}}, true)
	ctl.publish(R + "lista/BBBBBB", {"id": "CCCCCC", "nome": "Outra", "modo": "1v1", "st": "espera", "ts": agora}, true)
	ctl.publish(R + "lista/DDDDDD", {"id": "DDDDDD", "nome": "Modo Ruim", "modo": "9v9", "st": "espera", "ts": agora}, true)
	ctl.publish(R + "lista/minusc", {"id": "minusc", "nome": "Codigo Ruim", "modo": "1v1", "st": "espera", "ts": agora}, true)

## mensagens estragadas ou de intrusos nos tópicos das salas (todas têm que ser ignoradas sem erro)
func _lixo(R: String, P1: String, P2: String, id2: String) -> void:
	ctl.publish(P2 + "pede/DZ-LIXO01", {"k": 7})
	ctl.publish(P2 + "pede/DZ-LIXO01", {"k": "entrar", "h": 5, "n": {"x": 1}, "pic": "foto", "lv": null})  # cheia
	ctl.publish(P2 + "pede/DZ-LIXO01", {"k": "lado", "l": "x", "v": [1]})
	ctl.publish(P2 + "pede/DZ-LIXO01", {"k": "pronto", "v": "sim"})
	ctl.publish(P2 + "pede/" + "x".repeat(40), {"k": "entrar", "n": "Grande"})
	ctl.publish(P2 + "pede/" + IDS.m1, {"k": ["sair"], "v": {}})
	ctl.publish(P2 + "pede/" + IDS.m2, {"k": "lado", "l": 7.5, "v": -3})
	ctl.publish(P2 + "est", {"id": 5, "lados": "x", "j": [1, 2]})
	ctl.publish(P2 + "est", {"id": id2, "modo": "9v9", "st": "espera", "dono": IDS.dono, "lados": [[], []], "seq": 1})
	ctl.publish(P2 + "est", {"id": id2, "modo": "1v1", "st": "fechada", "dono": "DZ-INTRUSO", "lados": [["DZ-INTRUSO"], [""]],
		"j": {}, "seq": 999999})                  # outro se passando pelo dono (fechando a sala)
	ctl.publish(P2 + "est", {"id": id2, "modo": "1v1", "st": "espera", "dono": IDS.dono, "lados": [[{}], [7]],
		"j": {"x": 1}, "seq": "9"})
	ctl.publish(P2 + "ini", {"host": 5, "m": "x", "side": 3})
	ctl.publish(P2 + "ini", {"host": "DZ-INTRUSO", "m": ["DZ-INTRUSO", IDS.m1, IDS.m2], "side": {"DZ-INTRUSO": 0, IDS.m1: 1, IDS.m2: 1},
		"seed": 1, "sala": {"id": id2, "nome": "x", "modo": "1v1"}})
	ctl.publish(P2 + "resp/" + IDS.m1, {"ok": "talvez", "m": 5})
	ctl.publish(P2 + "resp/" + IDS.m2, {"ok": "talvez", "m": 5})
	ctl.publish(P1 + "pede/DZ-LIXO02", {"k": "entrar", "h": 12345, "n": "Lixo", "pic": -4, "lv": 1e30})   # privada em jogo
	ctl.publish(P1 + "est", {"id": "OUTRA1", "modo": "2v2"})
	ctl.publish(R + "lista/QQQQQQ", {"id": "QQQQQQ", "ts": "agora", "n": {}, "modo": 2})

# ---------------- membros ----------------

func _membro() -> void:
	if papel == "m2":
		_sem_resposta()                          # corre junto com o resto (uns 10 s)
	# lista: m1 ouve desde o começo; m2 abre uma lista nova só no fim (quem chega depois)
	var L := _novo_net()
	if papel == "m1":
		_ouve(L)
	var id1 = await _marca_de("dono", "sala1", 90.0)
	var nome1 = await _marca_de("dono", "nome1", 10.0)
	if not (id1 is String) or not (nome1 is String):
		return
	var s1 := _novo_net()
	var e := {}
	if papel == "m1":
		var t0 := _agora()
		var viu: bool = await _ate(func(): return L.salas.has(id1), 12.0)
		_ok(viu, "vê a sala na lista em %.1f s (anúncio retido)" % (_agora() - t0))
		var a: Dictionary = L.salas.get(id1, {})
		_ok(a.get("nome") == nome1 and a.get("modo") == "2v2" and a.get("priv") == true and a.get("n") == 1 and a.get("max") == 4
			and a.get("dono_n") == "Trovao" and a.get("st") == "espera", "anúncio: %s" % str(a))
		s1.entrar(id1, "errada")
		e = await _evento(s1, "entrou", 15.0)
		_ok(e.get("ok") == false and e.get("m") == "senha", "senha errada: entrou(%s, '%s')" % [e.get("ok"), e.get("m")])
		_ok(s1.sala.is_empty() and s1.prefixo() == "", "recusado: fora da sala")
		s1.entrar(" " + String(id1).to_lower() + " ", " " + SENHA)     # código minúsculo e com espaço, senha com espaço
		e = await _evento(s1, "entrou", 15.0)
		_ok(e.get("ok") == true and e.get("m") == "", "senha certa: entrou(%s, '%s')" % [e.get("ok"), e.get("m")])
		_ok(s1.meu_lado() == 1 and not s1.dono and s1.sala.get("nome") == nome1 and s1.vagas() == 2
			and s1.prefixo().ends_with("/r/" + String(id1) + "/"), "na AMARELA (lado com menos gente), nome e prefixo certos")
		_marca("dentro1")
	else:
		await _marca_de("m1", "dentro1", 90.0)
		s1.entrar(id1, SENHA)
		e = await _evento(s1, "entrou", 15.0)
		_ok(e.get("ok") == true, "entrou(%s, '%s')" % [e.get("ok"), e.get("m")])
		_ok(s1.meu_lado() == 0 and _lados(s1) == str([[IDS.dono, eu], [IDS.m1, ""]]),
			"lados equilibrados (empate: VERMELHA): %s" % _lados(s1))
		_ok(_jj(s1, eu).get("pic") == 7, "foto 9 vira 7 no estado")
		_marca("dentro1")
	await _marca_de("dono", "dois", 60.0)
	if papel == "m1":
		_ok(await _ate(func(): return L.salas.get(id1, {}).get("n") == 3, 6.0), "a lista mostra 3 jogadores na sala")
	else:
		# troca de equipe: PRONTO volta a falso
		s1.pronto(true)
		_ok(await _ate(func(): return _jj(s1, eu).get("pr") == true, 6.0), "PRONTO aparece no estado")
		s1.trocar(1)
		_ok(await _ate(func(): return s1.meu_lado() == 1, 6.0), "trocou para a AMARELA: %s" % _lados(s1))
		_ok(_jj(s1, eu).get("pr") == false, "trocar de equipe zera o PRONTO")
		await _espera(1.5)
		_ok(_jj(s1, eu).get("pr") == false and s1.meu_lado() == 1, "PRONTO continua falso depois da troca (sem repetição velha)")
		_marca("trocou")
	# duas pessoas atrás da mesma vaga
	await _marca_de("dono", "corrida", 60.0)
	s1.trocar(0, 1)
	var ganhou = await _marca_de("dono", "corrida_ok", 60.0)
	if ganhou == eu:
		_ok(await _ate(func(): return s1.meu_lado() == 0, 3.0), "ganhei a vaga na VERMELHA")
	else:
		_ok(s1.meu_lado() == 1, "perdi a vaga: continuo na AMARELA")
		s1.trocar(0)
		await _espera(2.0)
		_ok(s1.meu_lado() == 1, "VERMELHA cheia: trocar(0) não muda nada")
	# PRONTO
	if papel == "m1":
		s1.pronto(true)
		s1.mic(true)
		_ok(await _ate(func(): return _jj(s1, eu).get("pr") == true and _jj(s1, eu).get("mic") == true, 6.0), "PRONTO e microfone no estado")
		_ok(s1.iniciar() == "nao_dono", "membro: iniciar() = nao_dono")
		s1.expulsar(IDS.m2)
		_ok(s1.lado_de(IDS.m2) >= 0, "membro não expulsa ninguém")
		_marca("pronto1")
	else:
		await _marca_de("dono", "faltou", 60.0)
		s1.pronto(true)
		_ok(await _ate(func(): return _jj(s1, eu).get("pr") == true, 6.0), "PRONTO no estado")
		_marca("pronto2")
	var info := await _confere_comeco(s1, id1, nome1)
	if papel == "m1":
		var t_l := Time.get_ticks_msec()
		_ok(await _ate(func(): return L.salas.get(id1, {}).get("st") == "jogo", 8.0), "a lista mostra a sala EM JOGO (%s; ts %s; visto há %d ms; esperou %d ms; controle viu %s há %d ms)"
			% [str(L.salas.get(id1, {})), str(L._lista_ts.get(id1)), Time.get_ticks_msec() - int(L._lista_ms.get(id1, 0)),
			Time.get_ticks_msec() - t_l, str(anun.get(id1, {})), Time.get_ticks_msec() - int(anun.get(id1, {}).get("ms", 0))])
		if L.salas.get(id1, {}).get("st") != "jogo":
			_log("lista recebeu de %s: %s" % [id1, _rx_de(id1)])
	else:
		# outro jogador tentando entrar na sala em jogo
		Game.profile["id"] = "DZ-TVISIT"
		var sv := _novo_net()
		sv.entrar(id1, SENHA)
		Game.profile["id"] = eu
		e = await _evento(sv, "entrou", 15.0)
		_ok(e.get("ok") == false and e.get("m") == "jogo", "entrar em sala em jogo: entrou(%s, '%s')" % [e.get("ok"), e.get("m")])
		# eu de novo (o jogo fechou e abriu): volto para a sala em jogo e recebo o mesmo começo
		var sb := _novo_net()
		sb.entrar(id1, SENHA)
		e = await _evento(sb, "entrou", 15.0)
		var e2 := await _evento(sb, "comecou", 10.0)
		var info2: Dictionary = e2.get("info", {})
		_ok(e.get("ok") == true and not info2.is_empty() and JSON.stringify(info2, "", true) == JSON.stringify(info, "", true),
			"voltar com o mesmo ID para a sala em jogo: entrou(true) e o mesmo começo")
		sb.sair()
	# --- sala 2: 1v1, m1 e m2 entram juntos ---
	_marca("quer2")
	var id2 = await _marca_de("dono", "sala2", 90.0)
	var s2 := _novo_net()
	s2.entrar(String(id2), "")
	e = await _evento(s2, "entrou", 20.0)
	_marca("res2", {"ok": e.get("ok", false), "m": e.get("m", "")})
	var na_sala2 := false
	if e.get("ok") == true:
		_ok(s2.meu_lado() == 1, "entrei na 1v1 (AMARELA)")
		await _marca_de("dono", "lixo_ok", 60.0)
		_ok(s2.meu_lado() == 1 and s2.sala.get("st") == "espera" and s2.sala.get("dono") == IDS.dono and _conta_ev(s2, "fechou") == 0
			and _conta_ev(s2, "comecou") == 0, "lixo na rede ignorado (dono falso, começo falso, resposta estragada): lado %d %s %s %s"
			% [s2.meu_lado(), s2.sala.get("st"), s2.sala.get("dono"), str(eventos.get(s2.get_instance_id(), []))])
		_marca("lixo_visto")
		var f := await _evento(s2, "fechou", 20.0)
		_ok(f.get("m") == "expulso", "expulso: fechou('%s')" % f.get("m"))
		_ok(s2.sala.is_empty() and s2.meu_lado() == -1, "fora da sala depois de expulso")
		s2.entrar(String(id2), "")
		e = await _evento(s2, "entrou", 20.0)
		_ok(e.get("ok") == false and e.get("m") == "expulso", "expulso não entra de novo: entrou(%s, '%s')" % [e.get("ok"), e.get("m")])
		_marca("reentrar")
	else:
		_ok(e.get("m") == "cheia", "1v1 cheia: entrou(%s, '%s')" % [e.get("ok"), e.get("m")])
		await _marca_de("dono", "expulsou", 60.0)
		s2.entrar(String(id2), "")
		e = await _evento(s2, "entrou", 20.0)
		_ok(e.get("ok") == true and s2.meu_lado() == 1, "entrei na vaga que ficou livre")
		na_sala2 = true
		_marca("dentro2")
	# --- sala 3: regras dos 8 s ---
	var id3 = await _marca_de("dono", "sala3", 120.0)
	var s3 := _novo_net()
	s3.entrar(String(id3), "")
	e = await _evento(s3, "entrou", 20.0)
	_ok(e.get("ok") == true, "entrei na sala 3")
	if papel == "m1":
		_ok(await _ate(func(): return L.salas.has(id3), 6.0), "sala 3 na lista")
	_marca("dentro3")
	var tc = await _marca_de("dono", "corta", 60.0)
	if papel == "m2":
		s3.mq.encerrar()                         # fico sem rede
		var f := await _evento(s3, "fechou", 16.0)
		var dt := float(f.get("u", 0.0)) - float(tc)
		_ok(f.get("m") == "sem_rede" and dt >= 4.5 and dt <= 11.0, "sem rede: fechou('%s') %.1f s depois do corte" % [f.get("m"), dt])
		_marca("semrede")
	else:
		_ok(await _ate(func(): return s3.lado_de(IDS.m2) == -1, 16.0), "m1 vê m2 sair por tempo (8 s sem notícia)")
		_marca("viu_m2_sair")
		var tq = await _marca_de("dono", "dono3_cai", 60.0)
		var f := await _evento(s3, "fechou", 16.0)
		var dt := float(f.get("u", 0.0)) - float(tq)
		_ok(f.get("m") == "fechada" and dt >= 4.5 and dt <= 11.0, "dono caiu: fechou('%s') %.1f s depois da queda" % [f.get("m"), dt])
		_marca("fechou3")
	# --- o dono sai: quem está na sala recebe fechou na hora e o anúncio some ---
	var ts = await _marca_de("dono", "saiu", 120.0)
	if na_sala2:
		var f := await _evento(s2, "fechou", 8.0)
		var dt := float(f.get("u", 0.0)) - float(ts)
		_ok(f.get("m") == "dono_saiu" and dt < 4.0, "dono saiu da sala 2: fechou('%s') em %.1f s" % [f.get("m"), dt])
	var f1 := await _evento(s1, "fechou", 8.0)
	_ok(f1.get("m") == "dono_saiu", "dono fechou a sala 1 (já em jogo): fechou('%s')" % f1.get("m"))
	if papel == "m1":
		if not _ok(await _ate(func(): return not L.salas.has(id1) and not L.salas.has(id2), 4.0), "salas fechadas saem da lista na hora"):
			_log("lista: %s | controle viu %s %s | %s recebeu %s | %s recebeu %s" % [str(L.salas.keys()), str(anun.get(id1)),
				str(anun.get(id2)), id1, _rx_de(id1), id2, _rx_de(String(id2))])
		_ok(await _ate(func(): return not L.salas.has(id3), 16.0), "sala 3 (dono caiu sem apagar) sai da lista pela hora velha")
	else:
		await _espera(0.5)
		_ouve(L)                                 # lista nova: recebe os anúncios retidos que ainda existem
		await _espera(2.5)
		_ok(not L.salas.has(id1) and not L.salas.has(id2), "quem abre a lista depois não vê as salas fechadas (retido apagado)")
	_marca("apagou")
	# --- anúncios velhos e estragados ---
	await _marca_de("dono", "velhos", 120.0)
	if papel == "m2":
		L.parar_lista()
		_ouve(L)
	await _espera(2.0)
	_ok(not L.salas.has("ZZZZZZ"), "anúncio velho (hora de 60 s atrás) não aparece")
	var y: Dictionary = L.salas.get("YYYYYY", {})
	_ok(y.get("nome") == "Sala Recente" and y.get("modo") == "4v4" and y.get("max") == 8 and y.get("st") == "jogo",
		"anúncio recente aparece: %s" % str(y))
	_ok(not L.salas.has("AAAAAA") and not L.salas.has("BBBBBB") and not L.salas.has("CCCCCC") and not L.salas.has("DDDDDD")
		and not L.salas.has("minusc") and not L.salas.has("QQQQQQ"), "anúncios estragados não aparecem: %s" % str(L.salas.keys()))
	_ok(await _ate(func(): return not L.salas.has("YYYYYY"), 9.0), "o recente sai da lista 12 s depois da hora dele")
	if papel == "m2":
		_ok(await _ate(func(): return _sem_resp_fim, 30.0), "terminou o teste de entrar sem resposta")
	_marca("velhos_ok")

## entrar sem resposta do dono (7 s): sala cheia (o estado mostra) -> "cheia"; sala com vaga (as respostas se
## perdem) -> "sem_rede"; código que ninguém usa -> "fechada"; código inválido -> "fechada" na hora
func _sem_resposta() -> void:
	var R := "dz3d/g1/salas/b%d/" % build
	var cods := [SalaNet.codigo(), SalaNet.codigo(), SalaNet.codigo()]
	var ns := []
	for c in cods:
		var n := _novo_net()
		n.entrar(c, "")
		ns.append(n)
	var ruim := _novo_net()
	ruim.entrar("AB1", "")
	var e := await _evento(ruim, "entrou", 1.0)
	_ok(e.get("ok") == false and e.get("m") == "fechada", "código inválido: entrou(%s, '%s') na hora" % [e.get("ok"), e.get("m")])
	var t0 := _agora()
	var seq := 1
	while _agora() - t0 < 9.0:
		for i in 2:                              # dois donos falsos que mandam o estado e não respondem a ninguém
			ctl.publish(R + "r/" + cods[i] + "/est", {"id": cods[i], "nome": "Sala Muda", "modo": "1v1", "priv": false,
				"dono": "DZ-FALSO1", "st": "espera", "lados": [["DZ-FALSO1"], ["DZ-FALSO2" if i == 0 else ""]], "j": {},
				"seq": seq, "b": build})
		seq += 1
		await _espera(1.0)
	var esperado := ["cheia", "sem_rede", "fechada"]
	var nome := ["sala cheia sem resposta", "sala com vaga sem resposta", "código que ninguém usa"]
	for i in 3:
		e = await _evento(ns[i], "entrou", 4.0)
		var dt := float(e.get("u", 0.0)) - t0
		_ok(e.get("ok") == false and e.get("m") == esperado[i] and dt > 5.5 and dt < 9.5,
			"%s: entrou(%s, '%s') em %.1f s" % [nome[i], e.get("ok"), e.get("m"), dt])
		_ok(ns[i].sala.is_empty() and ns[i].prefixo() == "", "%s: fora da sala" % nome[i])
	_sem_resp_fim = true

## confere o começo (comecou) e compara com os outros dois pelo canal de controle
func _confere_comeco(n: SalaNet, id: String, nome: String) -> Dictionary:
	var e := await _evento(n, "comecou", 20.0)
	if not _ok(not e.is_empty(), "recebeu comecou"):
		_marca("info", "nada")
		return {}
	var info: Dictionary = e.get("info", {})
	var m: Array = info.get("m", [])
	_ok(m.size() == 3 and m.has(IDS.dono) and m.has(IDS.m1) and m.has(IDS.m2), "info.m tem os 3: %s" % str(m))
	var side: Dictionary = info.get("side", {})
	var certos := side.size() == 3
	for pid in [IDS.dono, IDS.m1, IDS.m2]:
		if side.get(pid, -1) != n.lado_de(pid):
			certos = false
	_ok(certos and side.get(eu, -1) == n.meu_lado(), "lados certos no info: %s (sala %s)" % [str(side), _lados(n)])
	_ok(info.get("host") == IDS.dono and info.get("tab") == "sq" and info.get("team") == "2v2" and info.get("fill") == false
		and info.get("b") == build, "host/tab/team/fill/b")
	var sd = info.get("seed")
	var t0 = info.get("t0")
	_ok(sd is int and sd >= 0 and sd < 1000000 and t0 is int and absf(float(t0) - (_agora() + 3.0)) <= 3.5,
		"semente %s e t0 = agora + 3 (%s)" % [str(sd), str(t0)])
	var sl: Dictionary = info.get("sala", {})
	_ok(sl.get("id") == id and sl.get("modo") == "2v2" and sl.get("nome") == nome, "info.sala %s" % str(sl))
	var sig := JSON.stringify(info, "", true).sha256_text()
	_log("info %s" % JSON.stringify(info, "", true))
	_marca("info", sig)
	var iguais := true
	for p in PAPEIS:
		if p != papel:
			var v = await _marca_de(p, "info", 40.0)
			if not (v is String) or v != sig:
				iguais = false
	_ok(iguais, "o MESMO info nos 3 jogos (%s)" % sig.left(16))
	await _espera(1.5)
	_ok(_conta_ev(n, "comecou") == 0, "comecou chegou uma vez só")
	return info
