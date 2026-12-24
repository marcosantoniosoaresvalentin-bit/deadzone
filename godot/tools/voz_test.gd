extends SceneTree
## Regras da voz das partidas (scripts/voz.gd, 16 kHz): quem ouve quem, pelo broker MQTT local.
## Um processo só, 4 voz.gd de verdade, cada um com o seu cliente MQTT: A e B na equipe 0, C na 1 e D na 2.
## Posições num dicionário (pos_de / minha_pos), lado_de num dicionário e lista_equipe falsa. A fala (injetar_pcm)
## ~1,5 s de voz sintética por fase; um 5º cliente MQTT (espião, assina P + "v3/#") conta o que A publicou e onde.
## "Toca" = pacotes com tocou = true (sinal recebido, teste = true) e estado().jog[A].tocando visto nos quadros.
## Uso (broker só deste teste na porta 8893; a trava do Godot é de todos):
##   python3 $SP/broker/wsmqtt.py 8893 &
##   flock $SP/arte/godot.lock timeout 300 $G --headless --audio-driver Dummy --path . -s res://tools/voz_test.gd \
##     -- --voz=rede --broker=ws://127.0.0.1:8893
## Internet do celular (check 13): python3 $SP/broker/wsmqtt_lag.py 8893 <atraso ms> <variação ms> [<período s> <travada ms>]
##   e ... -- --voz=rede --so=jitter --lag=<texto para o log> --broker=ws://127.0.0.1:8893
##   com travadas (período/travada): + --travadas (a travada maior que a folga máxima sempre deixa um buraco: o check
##   passa a ser voltar a tocar depois de cada uma, sem perder pacote e sem o atraso crescer)
## --vozgd=<caminho>: roda com outra cópia do voz.gd (conferir uma correção sem mexer em scripts/)
## Saída: "VOZT OK <nome> ..." ou "VOZT FALHA <nome> ..." e no fim "VOZT FIM rede ok=N falhas=M".

const MQTT := preload("res://scripts/mqtt.gd")
const RATE := 16000            # da fala sintética injetada (voz.gd reamostra para a dela)
const VOZ_RATE := 8000         # voz.gd RATE: taxa dos geradores que tocam
const NOMES := ["A", "B", "C", "D"]
const PIDS := {"A": "DZ-VTA", "B": "DZ-VTB", "C": "DZ-VTC", "D": "DZ-VTD"}
const LADOS := {"A": 0, "B": 0, "C": 1, "D": 2}
const BASE := Vector3(100.0, 0.0, 100.0)    # A no meio da célula 2_2 (células de 40 m)
const CEL_A := "2_2"
const TOL_VOL := 0.03

var modo := ""
var so := ""
var lag := ""
var travadas := false
var vozgd := "res://scripts/voz.gd"
var oks := 0
var falhas := 0
var pref := ""
var vz := {}                 # "A".."D" -> voz.gd
var pos := {}                # pid -> Vector3
var mortos := {}             # pid -> true: pos_de e minha_pos devolvem null (morto para todos)
var cegos := {}              # pid -> true: só a minha_pos dele devolve null (os outros ainda veem a posição velha)
var lados := {}              # pid -> lado
var esp: Node = null         # espião MQTT
var jan := {}                # janela aberta: nome -> estatísticas de quem ouve A
var esp_jan := {}            # janela aberta do espião: o que A publicou
var dup_b := false           # B recebe uma cópia por assinatura que casa (broker que manda cópias)
var dup_extra := 0
var segura_c := false        # C segura o que chega (internet de C travada)
var _segurados: Array = []
var _fala := PackedVector2Array()
var _ult_ms := 0
var _fim_dado := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--voz="):
			modo = a.substr(6)
		elif a.begins_with("--so="):
			so = a.substr(5)
		elif a.begins_with("--lag="):
			lag = a.substr(6)
		elif a == "--travadas":
			travadas = true
		elif a.begins_with("--vozgd="):
			vozgd = a.substr(8)
	create_timer(280.0).timeout.connect(func() -> void:
		falha("tempo_esgotado", "o teste passou de 280 s")
		fim())
	if modo != "rede":
		print("VOZT FALHA modo_desconhecido '%s' (use --voz=rede)" % modo)
		print("VOZT FIM %s ok=0 falhas=1" % modo)
		quit(2)
		return
	_rede.call_deferred()

# ---------------------------------------------------------------- saída

func ok(nome: String, txt: String) -> void:
	oks += 1
	print("VOZT OK %s %s" % [nome, txt])

func falha(nome: String, txt: String) -> void:
	falhas += 1
	print("VOZT FALHA %s %s" % [nome, txt])

func checa(c: bool, nome: String, txt: String) -> void:
	if c:
		ok(nome, txt)
	else:
		falha(nome, txt)

func fim() -> void:
	if _fim_dado:
		return
	_fim_dado = true
	print("VOZT FIM rede ok=%d falhas=%d" % [oks, falhas])
	quit(0 if falhas == 0 else 1)

func _broker() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--broker="):
			return a.substr(9)
	return "(servidor público!)"

# ---------------------------------------------------------------- montagem

func _rede() -> void:
	await process_frame
	Engine.max_fps = 240
	var sc = load(vozgd)
	if not (sc is GDScript) or not (sc as GDScript).can_instantiate():
		falha("carregar_voz", "não carregou " + vozgd)
		fim()
		return
	_fala = fala(4.6, RATE)
	pref = "dzt/vozt%d/" % (randi() % 1000000)
	for nm in NOMES:
		lados[PIDS[nm]] = LADOS[nm]
	for nm in NOMES:
		var v: Node = (sc as GDScript).new()
		v.name = "Voz" + nm
		root.add_child(v)
		v.set("teste", true)
		v.set("pos_de", _pos_de)
		v.set("minha_pos", _minha.bind(PIDS[nm]))
		v.set("lista_equipe", _equipe.bind(nm))
		v.connect("recebido", _ao_recebido.bind(nm))
		v.connect("falando", _ao_falando.bind(nm))
		vz[nm] = v
	padrao_br()
	for nm in NOMES:
		vz[nm].call("ligar", pref, PIDS[nm], _lado_de)
	# o ligar põe on_message = _ao_msg: B e C passam por aqui antes (cópias por assinatura / internet travada)
	(vz["B"].get("_mq") as Node).set("on_message", _msg_b)
	(vz["C"].get("_mq") as Node).set("on_message", _msg_c)
	esp = MQTT.new()
	esp.name = "Espiao"
	esp.set("binario", true)                   # a voz vai em pacote binário (voz.gd v3)
	esp.set("on_message", _ao_espiao)
	esp.set("on_connected", _esp_conectou)
	root.add_child(esp)
	esp.call("start", "dzt_esp_%d" % (randi() % 100000))
	var con: bool = await ate(_conectados, 10.0)
	if not con:
		falha("conectar", "os 5 clientes MQTT não conectaram em 10 s (broker %s)" % _broker())
		fim()
		return
	var a: Node = vz["A"]
	a.call("injetar_pcm", PackedVector2Array([Vector2.ZERO]), RATE)   # pode_mic() fica true com fala injetada
	a.call("ligar_mic", true)
	await espera(0.8)
	print("VOZT info voz=%s prefixo=%s broker=%s audio=%s fonte_A=%s capturando_A=%s" % [vozgd, pref, _broker(),
		AudioServer.get_driver_name(), a.get("fonte"), a.get("_capturando")])
	if so == "jitter":
		await t13_jitter()
	else:
		await t1_equipe()
		await t2_todos()
		await t3_c_som_equipe()
		await t4_histerese()
		await t5_mortos()
		await t6_mic_ninguem()
		await t7_som()
		await t8_sobrepostas()
		await t10_cs()
		await t11_salinha()
		await t12_espera()
		await t9_mudo_volume()       # por último: mudos/volumes são static (valem para as 4 vozes do processo)
	fim()

func _esp_conectou() -> void:
	esp.call("subscribe", pref + "v3/#")

func _conectados() -> bool:
	for nm in NOMES:
		var mq = vz[nm].get("_mq")
		if not is_instance_valid(mq) or not bool(mq.get("connected")):
			return false
	return is_instance_valid(esp) and bool(esp.get("connected"))

func _pos_de(pid: String) -> Variant:
	if mortos.has(pid):
		return null
	return pos.get(pid)

func _minha(pid: String) -> Variant:
	if cegos.has(pid):
		return null
	return _pos_de(pid)

func _lado_de(pid: String) -> int:
	return int(lados.get(pid, -1))

func _equipe(nm: String) -> Array:
	var r: Array = []
	for o in NOMES:
		if o != nm and LADOS[o] == LADOS[nm]:
			r.append([PIDS[o], "Jogador " + o])
	return r

func poe(nm: String, p: Vector3) -> void:
	pos[PIDS[nm]] = p

## Clássico/Ranqueado na partida: A no meio da célula, B parceiro a 500 m (som equipe), C inimigo a 8 m e D (outra
## equipe) a 60 m, os dois com som todos
func padrao_br() -> void:
	for nm in NOMES:
		var v: Node = vz[nm]
		v.set("modo", "br")
		v.set("na_partida", true)
		v.set("som", true)
		v.set("mic_alvo", "equipe")
		v.set("som_de", "equipe")
	vz["C"].set("som_de", "todos")
	vz["D"].set("som_de", "todos")
	mortos.clear()
	cegos.clear()
	poe("A", BASE)
	poe("B", BASE + Vector3(500.0, 0.0, 0.0))
	poe("C", BASE + Vector3(8.0, 0.0, 0.0))
	poe("D", BASE + Vector3(60.0, 0.0, 0.0))
	dup_b = false
	if segura_c:
		solta_c()

## fala sintética (vogais com sílabas), a mesma do tools/sala_espera_rede_teste.gd
static func fala(seg: float, rate: int) -> PackedVector2Array:
	var n := int(seg * rate)
	var f := PackedVector2Array()
	f.resize(n)
	for i in n:
		var t := float(i) / rate
		var env := 0.55 + 0.45 * sin(TAU * 3.0 * t)
		var s := (sin(TAU * 170.0 * t) * 0.6 + sin(TAU * 340.0 * t) * 0.25 + sin(TAU * 690.0 * t) * 0.12) * 0.4 * env
		f[i] = Vector2(s, s)
	return f

func fala_a(seg: float) -> void:
	vz["A"].call("injetar_pcm", _fala.slice(0, mini(int(seg * RATE), _fala.size())), RATE)

## MQTT: o filtro casa com o tópico? (+ e #)
static func _casa(f: String, t: String) -> bool:
	var fp := f.split("/")
	var tp := t.split("/")
	for i in fp.size():
		if fp[i] == "#":
			return true
		if i >= tp.size():
			return false
		if fp[i] != "+" and fp[i] != tp[i]:
			return false
	return fp.size() == tp.size()

## B: com dup_b, uma cópia por assinatura que casa (o MQTT 3.1.1 deixa o broker mandar assim, 3.3.5)
func _msg_b(topico: String, d: Variant) -> void:
	var b: Node = vz["B"]
	var n := 1
	if dup_b:
		n = 0
		for f in (b.get("_assin") as Dictionary).keys():
			if _casa(String(f), topico):
				n += 1
		n = maxi(n, 1)
		dup_extra += n - 1
	for i in n:
		b.call("_ao_msg", topico, d)

## C: com segura_c nada chega (internet travada); solta_c entrega tudo junto
func _msg_c(topico: String, d: Variant) -> void:
	if segura_c:
		_segurados.append([topico, d])
		return
	vz["C"].call("_ao_msg", topico, d)

func solta_c() -> void:
	segura_c = false
	var l := _segurados
	_segurados = []
	for m in l:
		vz["C"].call("_ao_msg", m[0], m[1])

# ---------------------------------------------------------------- medidas

func _ao_espiao(topico: String, d: Variant) -> void:
	if esp_jan.is_empty() or not topico.begins_with(pref + "v3/") or not (d is PackedByteArray):
		return
	var t := topico.substr(pref.length())
	var partes := t.split("/")
	if partes[partes.size() - 1] != PIDS["A"]:
		return
	esp_jan["n"] += 1
	var tops: Dictionary = esp_jan["topicos"]
	tops[t] = int(tops.get(t, 0)) + 1
	var pk: PackedByteArray = d
	if pk.size() < 10:
		return
	var ini := 17 if pk[0] & 2 else 5          # [bits][seq u32] (+ teste: [hora s64][posição s32]) + ADPCM
	esp_jan["amostras"] += maxi(pk.size() - ini - 4, 0) * 2
	if pk[0] & 1:
		esp_jan["fim"] = true

func _ao_recebido(pid: String, info: Dictionary, quem: String) -> void:
	if pid != PIDS["A"] or not jan.has(quem):
		return
	var s: Dictionary = jan[quem]
	s["rx"] += 1
	if bool(info.get("tocou", false)):
		s["ok"] += 1
	else:
		s["no"] += 1
	var pcm = info.get("pcm")
	if pcm is PackedVector2Array:
		s["quadros"] += (pcm as PackedVector2Array).size()
	var tt := float(info.get("tt", 0.0))
	if tt > 0.0:
		var lat := Time.get_unix_time_from_system() * 1000.0 - tt
		s["lat_soma"] += lat
		s["lat_n"] += 1
		s["lat_max"] = maxf(float(s["lat_max"]), lat)

func _ao_falando(pid: String, _nivel: float, quem: String) -> void:
	if pid == PIDS["A"] and jan.has(quem):
		jan[quem]["fal"] += 1

func _contadores(v: Node) -> Dictionary:
	return {"env": int(v.get("enviados")), "rec": int(v.get("recebidos")), "desc": int(v.get("descartados")),
		"cor": int(v.get("cortes")), "fur": int(v.get("furos")), "rem": int(v.get("remendos")),
		"per": int(v.get("perdidos"))}

## volume no tocador de A (linear), fila no gerador (ms), se é o tocador 3D e onde ele está
func _aplicado(v: Node) -> Array:
	var jd = v.get("_jog")
	if not (jd is Dictionary):
		return [-1.0, 0, false, Vector3.ZERO]
	var jg = (jd as Dictionary).get(PIDS["A"])
	if jg == null:
		return [-1.0, 0, false, Vector3.ZERO]
	var p3 = jg.get("p3")
	var p2 = jg.get("p2")
	var tem3 := is_instance_valid(p3)
	var pl = p3 if tem3 else p2
	if not is_instance_valid(pl):
		return [-1.0, 0, tem3, Vector3.ZERO]
	var fila := 0
	var pb = jg.get("pb")
	if pb is AudioStreamGeneratorPlayback:
		fila = int((int(jg.get("cap")) - (pb as AudioStreamGeneratorPlayback).get_frames_available()) * 1000 / VOZ_RATE)
	var onde: Vector3 = (p3 as Node3D).global_position if tem3 else Vector3.ZERO
	return [db_to_linear(float(pl.get("volume_db"))), fila, tem3, onde]

## abre uma janela de medida (zera o que cada um ouviu de A e o que o espião viu)
func abre() -> void:
	jan = {}
	var agora := Time.get_ticks_msec()
	for nm in NOMES:
		jan[nm] = {"rx": 0, "ok": 0, "no": 0, "quadros": 0, "toc_ms": 0, "p3": false, "inim": false, "vol": -1.0,
			"vol_ap": -1.0, "fila_max": 0, "fila_soma": 0, "fila_n": 0, "p3pos": Vector3.ZERO, "fal": 0, "paradas": 0,
			"era": false, "t_ini": -1, "t_fim": -1, "t0": agora, "dur": 0, "lat_soma": 0.0, "lat_n": 0, "lat_max": 0.0,
			"folga": -1, "c0": _contadores(vz[nm])}
	esp_jan = {"n": 0, "amostras": 0, "topicos": {}, "fim": false}
	dup_extra = 0

func fecha() -> Dictionary:
	var r := {}
	var agora := Time.get_ticks_msec()
	for nm in jan.keys():
		var s: Dictionary = (jan[nm] as Dictionary).duplicate()
		var c1 := _contadores(vz[nm])
		var c0: Dictionary = s["c0"]
		var dd := {}
		for k in c1.keys():
			dd[k] = int(c1[k]) - int(c0[k])
		s["d"] = dd
		s["dur"] = agora - int(s["t0"])
		r[nm] = s
	r["esp"] = esp_jan.duplicate(true)
	r["dup"] = dup_extra
	jan = {}
	esp_jan = {}
	return r

## a cada quadro: o tocador de A em cada voz (tocando, 3D, inimigo, volume)
func _amostrar() -> void:
	var agora := Time.get_ticks_msec()
	var dt := clampi(agora - _ult_ms, 0, 100)
	_ult_ms = agora
	if jan.is_empty():
		return
	for nm in jan.keys():
		var s: Dictionary = jan[nm]
		var e: Dictionary = vz[nm].call("estado")
		var js: Dictionary = e["jog"]
		var toc := false
		if js.has(PIDS["A"]):
			var x: Dictionary = js[PIDS["A"]]
			toc = bool(x["tocando"])
			s["folga"] = int(x["folga"])
			if toc:
				s["toc_ms"] += dt
				s["vol"] = float(x["vol"])
				s["inim"] = bool(s["inim"]) or bool(x["inimigo"])
				s["p3"] = bool(s["p3"]) or bool(x["p3"])
				var ap := _aplicado(vz[nm])
				s["vol_ap"] = ap[0]
				s["fila_max"] = maxi(int(s["fila_max"]), int(ap[1]))
				s["fila_soma"] += int(ap[1])
				s["fila_n"] += 1
				if bool(ap[2]):
					s["p3pos"] = ap[3]
				if int(s["t_ini"]) < 0:
					s["t_ini"] = agora
				s["t_fim"] = agora
		if bool(s["era"]) and not toc:
			s["paradas"] += 1
		s["era"] = toc

func espera(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await process_frame
		_amostrar()

func ate(cond: Callable, s: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		if bool(cond.call()):
			return true
		await process_frame
		_amostrar()
	return bool(cond.call())

func _fim_a() -> bool:
	return bool(esp_jan.get("fim", false))

## uma fase: as regras novas valem (o voz.gd refaz as assinaturas a cada 250 ms), A fala seg segundos e a janela
## fica aberta até o espião ver o último pacote de A e o resto tocar
func fase(seg: float) -> Dictionary:
	await espera(0.6)
	abre()
	fala_a(seg)
	await ate(_fim_a, seg + 2.5)
	await espera(0.7)
	return fecha()

func tocou(s: Dictionary) -> bool:
	return int(s["ok"]) > 0 and int(s["toc_ms"]) > 0

func calado(s: Dictionary) -> bool:
	return int(s["ok"]) == 0 and int(s["toc_ms"]) == 0

## nada de A chegou (nem pacote recusado: o broker nem mandou)
func nada(s: Dictionary) -> bool:
	return int(s["rx"]) == 0 and int((s["d"] as Dictionary)["rec"]) == 0 and calado(s)

## tempo tocando / tempo entre o primeiro e o último quadro tocando
func cont(s: Dictionary) -> float:
	if int(s["t_ini"]) < 0:
		return 0.0
	return float(s["toc_ms"]) / maxf(float(int(s["t_fim"]) - int(s["t_ini"])), 1.0)

func d(s: Dictionary) -> String:
	var dd: Dictionary = s["d"]
	var t := "rx=%d tocou=%d recusados=%d tocando=%dms" % [s["rx"], s["ok"], s["no"], s["toc_ms"]]
	if int(s["toc_ms"]) > 0:
		t += " p3=%s inimigo=%s vol=%.2f no_tocador=%.2f" % [s["p3"], s["inim"], s["vol"], s["vol_ap"]]
	t += " recebidos=%d" % dd["rec"]
	if int(dd["desc"]) > 0:
		t += " descartados=%d" % dd["desc"]
	return t

func dj(s: Dictionary, n: int) -> String:
	var dd: Dictionary = s["d"]
	var lm := float(s["lat_soma"]) / maxf(float(s["lat_n"]), 1.0)
	var fm := float(s["fila_soma"]) / maxf(float(s["fila_n"]), 1.0)
	return "rx=%d/%d contínuo=%.0f%% furos=%d remendos=%d cortes=%d perdidos=%d folga=%dms fila=%.0f/%dms atraso_rede=%.0f/%.0fms p3=%s" % [
		s["rx"], n, cont(s) * 100.0, dd["fur"], dd["rem"], dd["cor"], dd["per"], s["folga"], fm, s["fila_max"], lm,
		s["lat_max"], s["p3"]]

func topicos(r: Dictionary) -> String:
	var tops: Dictionary = r["esp"]["topicos"]
	var l: Array = []
	for t in tops.keys():
		l.append("%s x%d" % [String(t).replace(PIDS["A"], "A"), tops[t]])
	return "A publicou %d pacotes em %s" % [r["esp"]["n"], str(l)]

func so_topico(r: Dictionary, t: String) -> bool:
	var tops: Dictionary = r["esp"]["topicos"]
	return tops.size() == 1 and tops.has(t) and int(r["esp"]["n"]) > 0

func assin_bruto(nm: String) -> Array:
	return (vz[nm].call("estado") as Dictionary)["assin"]

func assin(nm: String) -> String:
	var l: Array = []
	for t in assin_bruto(nm):
		l.append(String(t).substr(pref.length()))
	l.sort()
	return str(l)

## junta as janelas de um ouvinte (fala com várias janelas)
func junta(ws: Array, nm: String) -> Dictionary:
	var r := {}
	for w in ws:
		var s: Dictionary = w[nm]
		if r.is_empty():
			r = s.duplicate(true)
			continue
		for k in ["rx", "ok", "no", "quadros", "toc_ms", "fal", "lat_n", "paradas", "fila_soma", "fila_n"]:
			r[k] = int(r[k]) + int(s[k])
		r["lat_soma"] = float(r["lat_soma"]) + float(s["lat_soma"])
		r["lat_max"] = maxf(float(r["lat_max"]), float(s["lat_max"]))
		r["fila_max"] = maxi(int(r["fila_max"]), int(s["fila_max"]))
		for k in ["p3", "inim"]:
			r[k] = bool(r[k]) or bool(s[k])
		if int(s["toc_ms"]) > 0:
			r["vol"] = s["vol"]
			r["vol_ap"] = s["vol_ap"]
			if int(r["t_ini"]) < 0:
				r["t_ini"] = s["t_ini"]
			r["t_fim"] = s["t_fim"]
		var rd: Dictionary = r["d"]
		var sd: Dictionary = s["d"]
		for k in rd.keys():
			rd[k] = int(rd[k]) + int(sd[k])
	return r

# ---------------------------------------------------------------- os checks

## 1. Clássico/Ranqueado: A fala para a EQUIPE
func t1_equipe() -> void:
	print("--- 1 br: A fala para a EQUIPE")
	padrao_br()
	vz["A"].set("mic_alvo", "equipe")
	var r: Dictionary = await fase(1.5)
	checa(so_topico(r, "v3/e/0/" + PIDS["A"]) and int(r["A"]["d"]["env"]) == int(r["esp"]["n"]), "br_equipe_topico",
		"%s (A: enviados=%d)" % [topicos(r), r["A"]["d"]["env"]])
	checa(tocou(r["B"]), "br_equipe_B_500m", "B parceiro a 500 m com som equipe toca: " + d(r["B"]))
	checa(nada(r["C"]), "br_equipe_C_8m", "C inimigo a 8 m com som todos não recebe nada: " + d(r["C"]))

## 2. A fala para TODOS: parceiro a qualquer distância; inimigo perto pelo tocador 3D com volume pela distância
func t2_todos() -> void:
	print("--- 2 br: A fala para TODOS")
	padrao_br()
	vz["A"].set("mic_alvo", "todos")
	await espera(0.6)
	abre()
	fala_a(3.2)
	await espera(1.0)
	var w8 := fecha()
	abre()
	poe("C", BASE + Vector3(0.0, 0.0, 4.0))
	await espera(0.9)
	var w4 := fecha()
	abre()
	poe("C", BASE + Vector3(-6.0, 0.0, 8.0))        # 10 m
	await espera(0.9)
	var w10 := fecha()
	abre()
	await ate(_fim_a, 3.0)
	await espera(0.7)
	var wf := fecha()
	var ws := [w8, w4, w10, wf]
	var tops := {}
	var npk := 0
	for w in ws:
		npk += int(w["esp"]["n"])
		for t in (w["esp"]["topicos"] as Dictionary).keys():
			tops[t] = true
	var tt := "v3/t/0/%s/%s" % [CEL_A, PIDS["A"]]
	checa(tops.size() == 1 and tops.has(tt), "br_todos_topico", "A publicou %d pacotes em %s" % [npk,
		str(tops.keys()).replace(PIDS["A"], "A")])
	var b := junta(ws, "B")
	checa(tocou(b), "br_todos_B_500m", "B parceiro a 500 m (som equipe) toca: " + d(b))
	var c8: Dictionary = w8["C"]
	var onde: Vector3 = c8["p3pos"]
	var alvo := BASE + Vector3(0.0, 1.55, 0.0)
	checa(tocou(c8) and bool(c8["p3"]) and bool(c8["inim"]) and absf(float(c8["vol"]) - 0.79) <= TOL_VOL
		and onde.distance_to(alvo) < 0.01, "br_todos_C_3d_8m",
		"C inimigo a 8 m (som todos) toca no tocador 3D em %s (A + 1,55 m), vol esperado 0.79: %s" % [str(onde), d(c8)])
	var c4: Dictionary = w4["C"]
	checa(tocou(c4) and absf(float(c4["vol"]) - 1.0) <= TOL_VOL and absf(float(c4["vol_ap"]) - 1.0) <= TOL_VOL,
		"br_todos_C_vol_4m", "C a 4 m: volume %.2f (tocador %.2f), esperado 1.00" % [c4["vol"], c4["vol_ap"]])
	var c10: Dictionary = w10["C"]
	checa(tocou(c10) and absf(float(c10["vol"]) - 0.65) <= TOL_VOL and absf(float(c10["vol_ap"]) - 0.65) <= TOL_VOL,
		"br_todos_C_vol_10m", "C a 10 m: volume %.2f (tocador %.2f), esperado 0.65" % [c10["vol"], c10["vol_ap"]])
	var dd := junta(ws, "D")
	checa(calado(dd), "br_todos_D_60m", "D (outra equipe) a 60 m com som todos não toca: %s; assina %s" % [d(dd),
		assin("D")])

## 3. A para TODOS, mas C perto está com o som em EQUIPE
func t3_c_som_equipe() -> void:
	print("--- 3 br: A para TODOS, C a 8 m com som EQUIPE")
	padrao_br()
	vz["A"].set("mic_alvo", "todos")
	vz["C"].set("som_de", "equipe")
	var r: Dictionary = await fase(1.5)
	checa(calado(r["C"]), "br_todos_C_som_equipe", "C não toca: %s; assina %s (B toca: %s)" % [d(r["C"]), assin("C"),
		tocou(r["B"])])

## 4. alcance de 15 m, com 3 m de folga só para quem já está tocando
func t4_histerese() -> void:
	print("--- 4 br: alcance 15 m + folga de 3 m enquanto toca")
	padrao_br()
	vz["A"].set("mic_alvo", "todos")
	poe("C", BASE + Vector3(16.0, 0.0, 0.0))
	var r: Dictionary = await fase(1.5)
	checa(int(r["C"]["rx"]) > 0 and calado(r["C"]), "br_16m_sem_tocar_antes",
		"C a 16 m (não estava tocando) recebe e não toca: " + d(r["C"]))
	poe("C", BASE + Vector3(25.0, 0.0, 0.0))
	await espera(0.6)
	abre()
	fala_a(4.0)
	await espera(0.9)
	var w25 := fecha()
	abre()
	poe("C", BASE + Vector3(12.0, 0.0, 0.0))
	await espera(0.9)
	var w12 := fecha()
	abre()
	poe("C", BASE + Vector3(17.0, 0.0, 0.0))
	await espera(0.9)
	var w17 := fecha()
	abre()
	poe("C", BASE + Vector3(19.0, 0.0, 0.0))
	await espera(0.9)
	var w19 := fecha()
	abre()
	await ate(_fim_a, 3.0)
	await espera(0.7)
	var wf := fecha()
	var c25: Dictionary = w25["C"]
	var c12: Dictionary = w12["C"]
	var c17: Dictionary = w17["C"]
	var c19: Dictionary = w19["C"]
	var cf: Dictionary = wf["C"]
	checa(int(c25["rx"]) > 0 and calado(c25), "br_histerese_25m", "C a 25 m (assina a célula de A) recebe e não toca: "
		+ d(c25))
	var t12: int = int(c12["t_ini"]) - int(c12["t0"]) if int(c12["t_ini"]) >= 0 else -1
	checa(tocou(c12), "br_histerese_12m", "C foi para 12 m no meio da fala e começou a tocar em %d ms: %s" % [t12, d(c12)])
	var f17 := float(c17["toc_ms"]) / maxf(float(c17["dur"]), 1.0)
	checa(tocou(c17) and int(c17["no"]) == 0 and f17 >= 0.9 and absf(float(c17["vol"]) - 0.1) <= TOL_VOL,
		"br_histerese_17m", "C a 17 m continua tocando (%.0f%% da janela, vol %.2f, esperado 0.10): %s" % [f17 * 100.0,
		c17["vol"], d(c17)])
	var t19: int = int(c19["t_fim"]) - int(c19["t0"]) if int(c19["t_fim"]) >= 0 else 0
	checa(int(c19["no"]) > 0 and t19 <= 350 and calado(cf), "br_histerese_19m",
		"C a 19 m parou em %d ms (pacotes recusados=%d); depois: %s" % [t19, c19["no"], d(cf)])
	# 4b. a mesma folga quando a internet de C trava um pouco (a fila seca no meio da fala)
	print("--- 4b br: C a 17 m tocando e a internet de C trava 350 ms (extra)")
	poe("C", BASE + Vector3(12.0, 0.0, 0.0))
	await espera(0.6)
	abre()
	fala_a(3.2)
	await ate(func() -> bool: return int(jan["C"]["toc_ms"]) > 100, 2.0)
	poe("C", BASE + Vector3(17.0, 0.0, 0.0))
	await espera(0.4)
	var wa := fecha()
	abre()
	segura_c = true
	await espera(0.35)
	var nseg := _segurados.size()
	solta_c()
	await espera(0.3)
	var wb := fecha()
	abre()
	await espera(0.8)
	var wc := fecha()
	abre()
	await ate(_fim_a, 3.0)
	await espera(0.7)
	var wd := fecha()
	var cb: Dictionary = wb["C"]
	checa(tocou(wa["C"]) and tocou(wc["C"]) and int(wc["C"]["no"]) == 0, "br_histerese_17m_travada",
		"C a 17 m tocando, 350 ms sem pacotes (%d segurados; furos=%d remendos=%d) e A continua falando a 17 m: logo depois %s | depois %s | fim %s | B no mesmo tempo: %s" % [
		nseg, cb["d"]["fur"], cb["d"]["rem"], d(cb), d(wc["C"]), d(wd["C"]), d(wc["B"])])

## 5. mortos: C morto não ouve inimigo; A morto falando para todos só a equipe ouve
func t5_mortos() -> void:
	print("--- 5 br: mortos")
	padrao_br()
	vz["A"].set("mic_alvo", "todos")
	mortos[PIDS["C"]] = true
	var r: Dictionary = await fase(1.5)
	checa(nada(r["C"]) and tocou(r["B"]), "br_C_morto", "C morto (minha_pos null) a 8 m de A, som todos: %s; assina %s (B toca: %s)" % [
		d(r["C"]), assin("C"), tocou(r["B"])])
	mortos.clear()
	mortos[PIDS["A"]] = true
	r = await fase(1.5)
	var tg := "v3/t/0/g/" + PIDS["A"]
	checa(so_topico(r, tg) and tocou(r["B"]) and nada(r["C"]) and nada(r["D"]), "br_A_morto_todos",
		"%s | B: %s | C: %s | D: %s" % [topicos(r), d(r["B"]), d(r["C"]), d(r["D"])])
	mortos.clear()
	cegos[PIDS["A"]] = true          # a morte de A ainda não chegou aos outros: pos_de(A) devolve a posição velha
	r = await fase(1.5)
	checa(so_topico(r, tg) and tocou(r["B"]) and nada(r["C"]), "br_A_morto_pos_velha",
		"só a minha_pos de A é null (os outros ainda veem A a 8 m de C): %s | B: %s | C: %s" % [topicos(r), d(r["B"]),
		d(r["C"])])
	cegos.clear()
	mortos[PIDS["B"]] = true         # parceiro morto continua ouvindo a equipe
	r = await fase(1.5)
	checa(tocou(r["B"]), "br_B_morto_ouve_parceiro", "B morto ouve A (todos): " + d(r["B"]))
	mortos.clear()

## 6. microfone em NINGUÉM: nada sai
func t6_mic_ninguem() -> void:
	print("--- 6 br: A com o microfone em NINGUÉM")
	padrao_br()
	vz["A"].set("mic_alvo", "ninguem")
	vz["B"].set("som_de", "todos")
	poe("B", BASE + Vector3(3.0, 0.0, 0.0))
	var r: Dictionary = await fase(1.5)
	var a: Dictionary = r["A"]
	checa(int(a["d"]["env"]) == 0 and int(r["esp"]["n"]) == 0 and nada(r["B"]) and nada(r["C"]) and nada(r["D"])
		and int(a["fal"]) == 0, "br_mic_ninguem",
		"A: enviados=%d, espião viu %d pacotes, falando(A)=%d; recebidos B/C/D=%d/%d/%d" % [a["d"]["env"], r["esp"]["n"],
		a["fal"], r["B"]["d"]["rec"], r["C"]["d"]["rec"], r["D"]["d"]["rec"]])

## 7. B com o som desligado ou som de NINGUÉM
func t7_som() -> void:
	print("--- 7 br: B com som desligado / som de NINGUÉM")
	padrao_br()
	vz["A"].set("mic_alvo", "equipe")
	vz["B"].set("som", false)
	var r: Dictionary = await fase(1.5)
	checa(nada(r["B"]) and assin_bruto("B").is_empty(), "br_B_som_desligado", "B (som = false): %s; assina %s" % [
		d(r["B"]), assin("B")])
	vz["B"].set("som", true)
	vz["B"].set("som_de", "ninguem")
	r = await fase(1.5)
	checa(nada(r["B"]) and assin_bruto("B").is_empty(), "br_B_som_de_ninguem", "B (som_de ninguem): %s; assina %s" % [
		d(r["B"]), assin("B")])

## 8. assinaturas sobrepostas: parceiro com som TODOS ao lado de A recebe o mesmo pacote por dois filtros
func t8_sobrepostas() -> void:
	print("--- 8 br: assinaturas sobrepostas (B com som todos a 2 m de A)")
	padrao_br()
	vz["A"].set("mic_alvo", "todos")
	vz["B"].set("som_de", "todos")
	poe("B", BASE + Vector3(2.0, 0.0, 0.0))
	var r: Dictionary = await fase(1.5)
	var n := int(r["esp"]["n"])
	var casam := 0
	for f in assin_bruto("B"):
		if _casa(String(f), pref + "v3/t/0/%s/%s" % [CEL_A, PIDS["A"]]):
			casam += 1
	var b: Dictionary = r["B"]
	checa(n > 0 and casam >= 2 and int(b["rx"]) == n and int(b["d"]["rec"]) == n and int(b["d"]["desc"]) == 0
		and tocou(b), "br_sobrepostas_broker_local",
		"o tópico de A casa com %d assinaturas de B %s; broker local manda 1 cópia: recebidos=%d de %d pacotes, descartados=%d, tocou=%d" % [
		casam, assin("B"), b["d"]["rec"], n, b["d"]["desc"], b["ok"]])
	dup_b = true
	r = await fase(1.5)
	n = int(r["esp"]["n"])
	b = r["B"]
	var extra := n * (casam - 1)
	checa(n > 0 and int(r["dup"]) == extra and int(b["d"]["rec"]) == n * casam and int(b["d"]["desc"]) == extra
		and int(b["rx"]) == n and int(b["quadros"]) == int(r["esp"]["amostras"]) and tocou(b)
		and int(b["d"]["cor"]) == 0, "br_sobrepostas_duplicadas",
		"uma cópia por assinatura: recebidos=%d (%d pacotes x %d), descartados=%d, chegaram ao tocador %d pacotes = %d quadros (A mandou %d amostras), cortes=%d" % [
		b["d"]["rec"], n, casam, b["d"]["desc"], b["rx"], b["quadros"], r["esp"]["amostras"], b["d"]["cor"]])
	dup_b = false

## 9. mutar e volume (por último: mudos/volumes são static)
func t9_mudo_volume() -> void:
	print("--- 9 mutar e volume")
	padrao_br()
	vz["A"].set("mic_alvo", "equipe")
	var b: Node = vz["B"]
	var pa: String = PIDS["A"]
	b.call("mutar", pa, true)
	var r: Dictionary = await fase(1.5)
	var m: bool = b.call("esta_mudo", pa)
	checa(m and int(r["B"]["rx"]) > 0 and calado(r["B"]), "mudo_B_muta_A", "B mutou A (esta_mudo=%s): %s" % [m, d(r["B"])])
	b.call("mutar", pa, false)
	r = await fase(1.5)
	m = b.call("esta_mudo", pa)
	checa(not m and tocou(r["B"]) and absf(float(r["B"]["vol"]) - 1.0) <= TOL_VOL, "mudo_B_desmuta_A",
		"B desmutou A (esta_mudo=%s): %s" % [m, d(r["B"])])
	b.call("definir_volume", pa, 0.5)
	r = await fase(1.5)
	checa(tocou(r["B"]) and absf(float(r["B"]["vol"]) - 0.5) <= TOL_VOL and absf(float(r["B"]["vol_ap"]) - 0.5) <= TOL_VOL,
		"volume_0_5", "definir_volume(A, 0.5): " + d(r["B"]))
	b.call("definir_volume", pa, 0.01)
	r = await fase(1.5)
	m = b.call("esta_mudo", pa)
	checa(m and calado(r["B"]), "volume_0_01_muta", "definir_volume(A, 0.01): esta_mudo=%s %s" % [m, d(r["B"])])
	b.call("definir_volume", pa, 0.8)
	r = await fase(1.5)
	m = b.call("esta_mudo", pa)
	checa(not m and tocou(r["B"]) and absf(float(r["B"]["vol"]) - 0.8) <= TOL_VOL
		and absf(float(r["B"]["vol_ap"]) - 0.8) <= TOL_VOL, "volume_0_8_volta",
		"definir_volume(A, 0.8): esta_mudo=%s %s" % [m, d(r["B"])])
	# extra: barra no zero e depois o botão de desmutar: volta o volume de antes
	b.call("definir_volume", pa, 0.0)
	var m0: bool = b.call("esta_mudo", pa)
	b.call("mutar", pa, false)
	var vv := float(b.call("volume", pa))
	checa(m0 and absf(vv - 0.8) <= 0.01, "volume_zero_e_desmutar",
		"(extra) definir_volume(A, 0) (mudo=%s) e depois mutar(A, false): volume=%.2f, esperado o de antes 0.80" % [m0, vv])
	# extra: mutar no meio da fala para na hora
	b.call("definir_volume", pa, 1.0)
	await espera(0.6)
	abre()
	fala_a(2.0)
	var come: bool = await ate(func() -> bool: return int(jan["B"]["toc_ms"]) > 150, 2.0)
	var ok_antes := int(jan["B"]["ok"])
	b.call("mutar", pa, true)
	var js: Dictionary = (b.call("estado") as Dictionary)["jog"]
	var parou := not bool((js.get(pa, {}) as Dictionary).get("tocando", false))
	await ate(_fim_a, 3.0)
	await espera(0.5)
	r = fecha()
	checa(come and parou and int(r["B"]["ok"]) == ok_antes and int(r["B"]["no"]) > 0, "mudo_no_meio_da_fala",
		"(extra) B mutou A tocando: parou na hora=%s, pacotes tocados depois=%d, recusados=%d" % [parou,
		int(r["B"]["ok"]) - ok_antes, r["B"]["no"]])
	b.call("mutar", pa, false)
	(b.get("mudos") as Dictionary).clear()
	(b.get("volumes") as Dictionary).clear()
	(b.get("_vol_antes") as Dictionary).clear()

## 10. Contra Squad: TODOS vira equipe
func t10_cs() -> void:
	print("--- 10 cs: Contra Squad (só a equipe)")
	padrao_br()
	for nm in NOMES:
		vz[nm].set("modo", "cs")
		vz[nm].set("som_de", "todos")
	vz["A"].set("mic_alvo", "todos")
	poe("C", BASE + Vector3(3.0, 0.0, 0.0))
	poe("D", BASE + Vector3(0.0, 0.0, 5.0))
	var r: Dictionary = await fase(1.5)
	var pt := false
	for nm in NOMES:
		pt = pt or bool(vz[nm].call("pode_todos"))
	checa(so_topico(r, "v3/e/0/" + PIDS["A"]) and tocou(r["B"]) and nada(r["C"]) and nada(r["D"]) and not pt,
		"cs_todos_vira_equipe", "%s; pode_todos=%s | B: %s | C a 3 m (som todos): %s, assina %s | D a 5 m: %s" % [
		topicos(r), pt, d(r["B"]), d(r["C"]), assin("C"), d(r["D"])])

## 11. salinha na partida: TODOS = a sala inteira, a qualquer distância
func t11_salinha() -> void:
	print("--- 11 salinha na partida")
	padrao_br()
	for nm in NOMES:
		vz[nm].set("modo", "sala")
	vz["A"].set("mic_alvo", "todos")
	vz["C"].set("som_de", "todos")
	vz["D"].set("som_de", "equipe")
	poe("C", BASE + Vector3(700.0, 0.0, 300.0))
	var r: Dictionary = await fase(1.5)
	var tg := "v3/t/0/g/" + PIDS["A"]
	checa(so_topico(r, tg) and tocou(r["C"]) and not bool(r["C"]["p3"]) and not bool(r["C"]["inim"]) and tocou(r["B"]),
		"sala_todos_C_longe", "%s | C inimigo a 760 m com som todos: %s | B: %s" % [topicos(r), d(r["C"]), d(r["B"])])
	checa(nada(r["D"]), "sala_todos_D_som_equipe", "D (outra equipe) com som equipe: " + d(r["D"]))
	vz["C"].set("som_de", "equipe")
	r = await fase(1.5)
	checa(nada(r["C"]), "sala_todos_C_som_equipe", "C com som equipe: " + d(r["C"]))
	vz["A"].set("mic_alvo", "equipe")
	vz["C"].set("som_de", "todos")
	vz["D"].set("som_de", "todos")
	r = await fase(1.5)
	checa(so_topico(r, "v3/e/0/" + PIDS["A"]) and tocou(r["B"]) and nada(r["C"]) and nada(r["D"]), "sala_equipe_so_B",
		"%s | B: %s | C: %s | D: %s" % [topicos(r), d(r["B"]), d(r["C"]), d(r["D"])])

## 12. sala de espera (na_partida = false): todos ouvem todos
func t12_espera() -> void:
	print("--- 12 sala de espera: todos ouvem todos")
	padrao_br()
	for nm in NOMES:
		vz[nm].set("modo", "sala")
		vz[nm].set("na_partida", false)
	vz["A"].set("mic_alvo", "ninguem")        # escolhas da partida não valem na sala de espera
	vz["B"].set("som_de", "ninguem")
	vz["C"].set("som_de", "equipe")
	vz["D"].set("som_de", "todos")
	var r: Dictionary = await fase(1.5)
	var p3 := bool(r["B"]["p3"]) or bool(r["C"]["p3"]) or bool(r["D"]["p3"])
	checa(so_topico(r, "v3/t/0/g/" + PIDS["A"]) and tocou(r["B"]) and tocou(r["C"]) and tocou(r["D"]) and not p3,
		"espera_todos_ouvem", "%s (mic_alvo ninguem) | B (som_de ninguem): %s | C (equipe): %s | D (todos): %s" % [
		topicos(r), d(r["B"]), d(r["C"]), d(r["D"])])
	vz["B"].set("som", false)
	r = await fase(1.5)
	checa(nada(r["B"]) and tocou(r["C"]) and tocou(r["D"]), "espera_B_som_desligado",
		"B som = false: %s | C: %s | D: %s" % [d(r["B"]), d(r["C"]), d(r["D"])])
	vz["B"].set("som", true)

## 13. internet do celular (broker com atraso e variação): o parceiro continua ouvindo liso
func t13_jitter() -> void:
	print("--- 13 internet do celular (broker com atraso/variação: %s)" % lag)
	padrao_br()
	vz["A"].set("mic_alvo", "todos")
	await espera(1.0)
	var ws: Array = []
	for i in 4:
		abre()
		fala_a(2.0)
		await ate(_fim_a, 6.0)
		await espera(1.2)
		var w := fecha()
		ws.append(w)
		for nm in ["B", "C"]:
			# fila = som esperando no tocador (média/máx., é atraso a mais); atraso_rede = envio até chegar (média/máx.)
			print("VOZT info jitter fala%d %s: %s" % [i + 1, nm, dj(w[nm], int(w["esp"]["n"]))])
	var lim := 0.75 if travadas else 0.9          # tempo tocando entre o começo e o fim de cada fala
	var sfx := "_travadas" if travadas else ""
	var okb := true
	var okc := true
	var fmax := 0
	var tot := {"B": [0, 0, 0, 0], "C": [0, 0, 0, 0]}    # furos, remendos, cortes, perdidos
	var conts := {"B": [], "C": []}
	for w in ws:
		var n := int(w["esp"]["n"])
		for nm in ["B", "C"]:
			var s: Dictionary = w[nm]
			var sd: Dictionary = s["d"]
			var tv: Array = tot[nm]
			tv[0] += int(sd["fur"])
			tv[1] += int(sd["rem"])
			tv[2] += int(sd["cor"])
			tv[3] += int(sd["per"])
			(conts[nm] as Array).append("%.0f%%" % (cont(s) * 100.0))
			fmax = maxi(fmax, int(s["fila_max"]))
			var bom := int(s["rx"]) == n and n > 0 and int(sd["per"]) == 0 and tocou(s) and cont(s) >= lim
			if nm == "B":
				okb = okb and bom
			else:
				okc = okc and bom and bool(s["p3"])
	var ult: Dictionary = ws[ws.size() - 1]
	checa(okb, "jitter_B_suave" + sfx, "B parceiro a 500 m, 4 falas de 2 s: contínuo %s (mínimo %.0f%%), furos=%d remendos=%d cortes=%d perdidos=%d, folga %d ms" % [
		str(conts["B"]), lim * 100.0, tot["B"][0], tot["B"][1], tot["B"][2], tot["B"][3], ult["B"]["folga"]])
	checa(okc, "jitter_C_3d" + sfx, "C inimigo a 8 m (3D): contínuo %s (mínimo %.0f%%), furos=%d remendos=%d cortes=%d perdidos=%d, folga %d ms" % [
		str(conts["C"]), lim * 100.0, tot["C"][0], tot["C"][1], tot["C"][2], tot["C"][3], ult["C"]["folga"]])
	var fb := int(ult["B"]["folga"])
	var fc := int(ult["C"]["folga"])
	checa(fb >= 80 and fb <= 360 and fc >= 80 and fc <= 360 and fmax <= 360 + 260 + 40, "jitter_folga" + sfx,
		"folga adaptativa B=%d ms C=%d ms (80-360), maior fila no tocador %d ms (limite folga + 260 ms)" % [fb, fc, fmax])
	# a folga de 3 m do alcance com a internet variando (C chega a 17 m tocando)
	poe("C", BASE + Vector3(12.0, 0.0, 0.0))
	await espera(0.6)
	abre()
	fala_a(3.0)
	await ate(func() -> bool: return int(jan["C"]["toc_ms"]) > 100, 4.0)
	poe("C", BASE + Vector3(17.0, 0.0, 0.0))
	await ate(_fim_a, 7.0)
	await espera(1.2)
	var wh := fecha()
	var c: Dictionary = wh["C"]
	var b: Dictionary = wh["B"]
	var falta := int(b["t_fim"]) - int(c["t_fim"])
	checa(int(c["no"]) == 0 and tocou(c) and falta <= 300, "jitter_histerese_17m" + sfx,
		"C a 17 m tocando com a internet variando: parou %d ms antes de B, recusados=%d, furos de C=%d | C: %s" % [falta,
		c["no"], c["d"]["fur"], dj(c, int(wh["esp"]["n"]))])
