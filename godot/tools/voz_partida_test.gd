## teste (só no computador): VOZ NA PARTIDA ONLINE com dois jogos no broker local (o main.gd põe este nó com --vozt=a|b).
##   godot --headless --path . res://scenes/Match.tscn -- --perfil=teste_ca --contra --csmi=IDA,IDB,semente,LADO_DE_B
##       [--cssala=TESTE1] --vozt=a --vozsync=<arquivo> --no-net-check --broker=ws://127.0.0.1:8894
##   Clássico em equipe: --mi=IDA,IDB,semente,t0 no lugar de --contra --csmi=...
## O cenário sai da partida: cs1 = Contra Squad na mesma equipe, cs2 = Contra Squad em lados opostos, sala = salinha
## (partida de sala personalizada, lados opostos), br = Clássico em equipe (começa no avião).
## "a" fala (fala sintética: injetar_pcm + ligar_mic), "b" ouve (voz.teste = true: sinal recebido com info.tocou e
## estado().jog[a].tocando). As fases são combinadas por arquivo (--vozsync=<arquivo>: cada jogo escreve em
## <arquivo>_a / <arquivo>_b): b prepara e avisa "b_<fase>", a fala e avisa "a_<fase> <enviados> <tópico>", b confere
## e avisa "bfim_<fase>".
## Saída: "VOZP OK|FALHA <conferência> <números> [papel cenário]" e no fim "VOZP RESUMO <papel> <cenário> ok=N falhas=M".
extends Node

const RATE := 16000
const FALA_S := 2.5            # s de fala sintética por fase

var who := ""
var main
var t0 := 0
var _sync := ""
var cen := ""
var eu := ""
var outro := ""
var vz: Node = null
var vh: Node = null
var ok_n := 0
var falha_n := 0
var falhas: Array[String] = []
var _fala := PackedVector2Array()
# fase em andamento (b: o que chegou de a; a: o meu microfone)
var _fase := ""
var _n := 0
var _n_tocou := 0
var _n_fim := 0
var _canais := {}
var _lados_pk := {}
var _tocando := false
var _falando_outro := 0
var _falando_eu := 0
var _lat_soma := 0.0
var _lat_max := 0.0
var _vol := -1.0
var _p3 := false
var _inimigo := false
var _cont0 := {}
var _t_fim := 0                # (b) chegada do último pacote da fala ("f")
var _parou_ms := -1            # (b) ms entre o último pacote e o fim do tocar
# depois da marca (mudo no meio da fala)
var _marca := false
var _n2 := 0
var _n_tocou2 := 0
var _tocando2 := false
var _falando2 := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vozt="):
			who = a.substr(7)
		if a.begins_with("--vozsync="):
			_sync = a.substr(10)
	main = get_parent()
	t0 = Time.get_ticks_msec()
	eu = String(Game.profile.get("id", ""))
	for id in (main.minfo.get("m", []) as Array):
		if String(id) != eu:
			outro = String(id)
	_run()

# ---------------------------------------------------------------- ajuda

func _p(s: String) -> void:
	print("VOZP %s %.1fs %s" % [who, (Time.get_ticks_msec() - t0) / 1000.0, s])

func _ok(nome: String, info: String) -> void:
	ok_n += 1
	print("VOZP OK %s %s [%s %s]" % [nome, info, who, cen])

func _falha(nome: String, info: String) -> void:
	falha_n += 1
	falhas.append(nome)
	print("VOZP FALHA %s %s [%s %s]" % [nome, info, who, cen])

func _conf(v: bool, nome: String, info: String) -> void:
	if v:
		_ok(nome, info)
	else:
		_falha(nome, info)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ate(f: Callable, lim: float) -> bool:
	var ini := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ini < lim * 1000.0:
		if f.call():
			return true
		await get_tree().process_frame
	return false

## avisa o outro jogo (linha nova em <sync>_<eu>; troca o arquivo inteiro de uma vez: o outro nunca lê pela metade)
func _sinal(s: String) -> void:
	if _sync == "":
		return
	var path := _sync + "_" + who
	var old := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(old + s + "\n")
		f.close()
		DirAccess.rename_absolute(path + ".tmp", path)

## linha do outro jogo que é s ou começa com "s " ("" = ainda não)
func _linha(s: String) -> String:
	var path := _sync + "_" + ("b" if who == "a" else "a")
	if _sync == "" or not FileAccess.file_exists(path):
		return ""
	for l in FileAccess.get_file_as_string(path).split("\n"):
		if l == s or l.begins_with(s + " "):
			return l
	return ""

func _espera(s: String, lim: float) -> String:
	var ini := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ini < lim * 1000.0:
		var l := _linha(s)
		if l != "":
			return l
		await _wait(0.1)
	return ""

## fala sintética (vogal com 3 harmônicos e envelope de sílabas), como em tools/sala_espera_rede_teste.gd
func fala(seg: float, rate: int) -> PackedVector2Array:
	var n := int(seg * rate)
	var f := PackedVector2Array()
	f.resize(n)
	for i in n:
		var t := float(i) / rate
		var env := 0.55 + 0.45 * sin(TAU * 3.0 * t)
		var s := (sin(TAU * 170.0 * t) * 0.6 + sin(TAU * 340.0 * t) * 0.25 + sin(TAU * 690.0 * t) * 0.12) * 0.4 * env
		f[i] = Vector2(s, s)
	return f

func _estado() -> Dictionary:
	if vz == null or not is_instance_valid(vz):
		return {}
	var st: Dictionary = vz.call("estado")
	return st

func _cont() -> Dictionary:
	var st := _estado()
	var r := {}
	for k in ["enviados", "recebidos", "perdidos", "descartados", "cortes", "furos", "remendos"]:
		r[k] = int(st.get(k, 0))
	return r

func _dif_cont() -> String:
	var c := _cont()
	var L: Array[String] = []
	for k in ["perdidos", "descartados", "cortes", "furos", "remendos"]:
		L.append("%s=%d" % [k, int(c[k]) - int(_cont0.get(k, 0))])
	return " ".join(L)

func _assin() -> String:
	var st := _estado()
	var a: Array = st.get("assin", [])
	var L: Array = a.duplicate()
	L.sort()
	return str(L)

func _cenario() -> String:
	if bool(main.sala()):
		return "sala"
	if bool(main.cs):
		var sd: Dictionary = main.minfo.get("side", {})
		return "cs1" if int(sd.get(eu, 0)) == int(sd.get(outro, 0)) else "cs2"
	return "br"

func _modo_esperado() -> String:
	if cen == "sala":
		return "sala"
	if cen == "br":
		return "br"
	return "cs"

## o outro já apareceu na rede da partida (parceiro em peers, inimigo em foes)
func _outro_na_rede() -> bool:
	var mn = main.get("mnet")
	if mn == null:
		return false
	if (mn.peers as Dictionary).has(outro):
		return true
	var fo: Variant = mn.get("foes")
	return fo is Dictionary and (fo as Dictionary).has(outro)

func _equipe() -> Array:
	var r: Variant = vz.call("equipe")
	return r if r is Array else []

func _nome_na_equipe() -> String:
	for e in _equipe():
		if e is Array and (e as Array).size() >= 2 and String(e[0]) == outro:
			return String(e[1])
	return ""

# ---------------------------------------------------------------- sinais do voz

func _ao_recebido(pid: String, info: Dictionary) -> void:
	if pid != outro or _fase == "":
		return
	var tocou := bool(info.get("tocou", false))
	_n += 1
	if tocou:
		_n_tocou += 1
	if bool(info.get("f", false)):
		_n_fim += 1
		_t_fim = Time.get_ticks_msec()
	_canais[String(info.get("canal", "?"))] = true
	_lados_pk[int(info.get("l", -9))] = true
	var tt := float(info.get("tt", 0))
	if tt > 0.0:
		var lat := Time.get_unix_time_from_system() * 1000.0 - tt
		_lat_soma += lat
		_lat_max = maxf(_lat_max, lat)
	if _marca:
		_n2 += 1
		if tocou:
			_n_tocou2 += 1

func _ao_falando(pid: String, _nivel: float) -> void:
	if _fase == "":
		return
	if pid == outro:
		_falando_outro += 1
		if _marca:
			_falando2 += 1
	elif pid == eu:
		_falando_eu += 1

func _process(_dt: float) -> void:
	if main == null:
		return
	var p = main.get("player")
	if p != null and is_instance_valid(p) and not bool(p.get("protegido")):
		p.protegido = true                # ninguém morre no meio do teste (o contra.gd tira a proteção na rodada)
	if _fase == "" or who != "b" or vz == null or not is_instance_valid(vz):
		return
	var js: Dictionary = _estado().get("jog", {})
	var j: Variant = js.get(outro)
	var agora_toca := false
	if j is Dictionary and bool((j as Dictionary).get("tocando", false)):
		var jd: Dictionary = j
		agora_toca = true
		_tocando = true
		_vol = float(jd.get("vol", -1.0))
		_p3 = _p3 or bool(jd.get("p3", false))
		_inimigo = _inimigo or bool(jd.get("inimigo", false))
		if _marca:
			_tocando2 = true
	if _t_fim > 0 and _parou_ms < 0 and not agora_toca:
		_parou_ms = Time.get_ticks_msec() - _t_fim

func _zerar() -> void:
	_n = 0
	_n_tocou = 0
	_n_fim = 0
	_canais = {}
	_lados_pk = {}
	_tocando = false
	_falando_outro = 0
	_falando_eu = 0
	_lat_soma = 0.0
	_lat_max = 0.0
	_vol = -1.0
	_p3 = false
	_inimigo = false
	_marca = false
	_n2 = 0
	_n_tocou2 = 0
	_tocando2 = false
	_falando2 = 0
	_t_fim = 0
	_parou_ms = -1
	_cont0 = _cont()

# ---------------------------------------------------------------- fases de cada cenário
## alvo: microfone de a; b: o que b faz antes ("" nada); meio: o que b faz no meio da fala; toca: b tem que tocar;
## zero: nada pode chegar em b; canal: canal esperado em b; vol: volume esperado em b tocando; chega: tem que chegar
## (mudo: chega e não toca)
func _fases() -> Array:
	match cen:
		"cs1":
			return [
				{"f": "p1_mic_equipe", "alvo": "equipe", "b": "", "toca": true, "canal": "e"},
				{"f": "p2_mic_todos", "alvo": "todos", "b": "", "toca": true, "canal": "e"},
				{"f": "p3_mudo_no_meio", "alvo": "todos", "b": "", "meio": "mudo", "toca": true, "canal": "e"},
				{"f": "p4_mudo", "alvo": "equipe", "b": "", "toca": false, "chega": true},
				{"f": "p5_desmuta_vol50", "alvo": "equipe", "b": "desmuta_50", "toca": true, "canal": "e", "vol": 0.5},
				{"f": "p6_som_desligado", "alvo": "equipe", "b": "som_ninguem", "toca": false, "zero": true},
			]
		"cs2":
			return [
				{"f": "p1_mic_todos_som_equipe", "alvo": "todos", "b": "som_equipe", "toca": false, "zero": true},
				{"f": "p2_mic_todos_som_todos", "alvo": "todos", "b": "som_todos", "toca": false, "zero": true},
				{"f": "p3_mic_equipe_som_todos", "alvo": "equipe", "b": "som_todos", "toca": false, "zero": true},
			]
		"sala":
			return [
				{"f": "p1_mic_todos_som_todos", "alvo": "todos", "b": "som_todos", "toca": true, "canal": "t"},
				{"f": "p2_mic_todos_som_equipe", "alvo": "todos", "b": "som_equipe", "toca": false, "zero": true},
				{"f": "p3_mic_equipe_som_todos", "alvo": "equipe", "b": "som_todos", "toca": false, "zero": true},
				{"f": "p4_mic_todos_som_todos_mudo", "alvo": "todos", "b": "mudo", "toca": false, "chega": true},
			]
		_:
			return [
				{"f": "p1_mic_equipe", "alvo": "equipe", "b": "", "toca": true, "canal": "e"},
				{"f": "p2_mic_todos", "alvo": "todos", "b": "", "toca": true, "canal": "t"},
				{"f": "p3_mic_todos_som_todos", "alvo": "todos", "b": "som_todos", "toca": true, "canal": "t"},
				{"f": "p4_mudo", "alvo": "equipe", "b": "mudo", "toca": false, "chega": true},
			]

## o que b faz (os mesmos campos que o voz_hud.gd mexe)
func _acao_b(a: String) -> void:
	match a:
		"som_equipe":
			vz.set("som_de", "equipe")
			vz.set("som", true)
		"som_todos":
			vz.set("som_de", "todos")
			vz.set("som", true)
		"som_ninguem":
			vz.set("som_de", "ninguem")
			vz.set("som", false)
		"mudo":
			vz.call("mutar", outro, true)
		"desmuta_50":
			vz.call("mutar", outro, false)
			vz.call("definir_volume", outro, 0.5)

## canal em que a minha voz tem que sair
func _canal_esperado(alvo: String) -> String:
	if alvo != "todos" or cen == "cs1" or cen == "cs2":
		return "e"
	return "t"

# ---------------------------------------------------------------- roteiro

func _run() -> void:
	var achou := await _ate(func(): return main.get("voz") != null and main.get("mnet") != null and main.get("hud") != null, 150.0)
	vz = main.get("voz")
	cen = _cenario()
	_p("INICIO eu=%s outro=%s cenario=%s achou=%s cs=%s sala=%s" % [eu, outro, cen, str(achou), str(main.cs), str(main.sala())])
	if vz == null:
		_falha("voz_existe", "main.voz=null mnet=%s hud=%s" % [str(main.get("mnet") != null), str(main.get("hud") != null)])
		_fim()
		return
	vz.set("teste", true)
	vz.connect("recebido", _ao_recebido)
	vz.connect("falando", _ao_falando)
	_fala = fala(FALA_S, RATE)
	# 1) o que a partida montou
	var md := String(vz.get("modo"))
	_conf(true, "voz_existe", "nome=%s na_partida=%s som=%s som_de=%s mic=%s mic_alvo=%s" % [vz.name, str(vz.get("na_partida")),
		str(vz.get("som")), str(vz.get("som_de")), str(vz.get("mic")), str(vz.get("mic_alvo"))])
	_conf(md == _modo_esperado(), "modo", "modo=%s esperado=%s" % [md, _modo_esperado()])
	_conf(bool(vz.get("na_partida")), "na_partida", "na_partida=%s" % str(vz.get("na_partida")))
	var pt: bool = vz.call("pode_todos") == true
	_conf(pt == (md != "cs"), "pode_todos", "pode_todos=%s modo=%s" % [str(pt), md])
	vh = main.hud.get_node_or_null("VozHud")
	var vh_main = main.get("voz_hud")
	_conf(vh != null and vh == vh_main and vh.get("voz") == vz, "vozhud", "hud/VozHud=%s main.voz_hud=%s ligado=%s" % [str(vh != null),
		str(vh_main != null), str(vh != null and vh.get("voz") == vz)])
	if vh != null:
		var ops: Array = vh.call("_opcoes_vis")
		_conf(ops.size() == (2 if md == "cs" else 3), "hud_opcoes", "opcoes=%d esperado=%d (cs: só EQUIPE/DESLIGADO)" % [ops.size(), 2 if md == "cs" else 3])
		_p("HUD mic=%s som=%s rotulos=%s/%s" % [str(vh.call("_sel_mic")), str(vh.call("_sel_som")), String((vh.get("_l_mic") as Label).text),
			String((vh.get("_l_som") as Label).text)])
	# a conexão da voz abre uns segundos depois da rede da partida (main._voz_partida): lê o _mq de novo a cada vez
	var tv0 := Time.get_ticks_msec()
	var sem_mq: bool = not is_instance_valid(vz.get("_mq"))
	# Contra Squad e Clássico (0.99.228): a conexão da voz só abre quando alguém da partida liga o microfone
	# (voz.quer_voz): aqui ninguém ligou ainda, então basta não estar conectada à toa
	var tardia: bool = (vz.get("quer_voz") as Callable).is_valid() and not bool((vz.get("quer_voz") as Callable).call())
	var con := true
	if not tardia:
		con = await _ate(func(): return is_instance_valid(vz.get("_mq")) and bool(vz.get("_mq").get("connected")) and not (_estado().get("assin", []) as Array).is_empty(), 40.0)
	_p("VOZ_REDE sem_conexao_no_inicio=%s conectou_em=%.1fs rede_partida=%s" % [str(sem_mq), (Time.get_ticks_msec() - tv0) / 1000.0,
		str(main.call("_rede_partida_ok"))])
	var st0 := _estado()
	_conf(con and String(vz.call("meu_pid")) == eu, "voz_conectada", "meu_pid=%s topico=%s assin=%s" % [String(vz.call("meu_pid")),
		String(st0.get("topico", "")), _assin()])
	# 2) o outro chega na partida; equipe() com o nome dele (parceiro) ou vazia (inimigo / 1 x 1)
	var na_rede := await _ate(_outro_na_rede, 120.0)
	_p("OUTRO na_rede=%s peers=%s foes=%s" % [str(na_rede), str((main.mnet.peers as Dictionary).keys()),
		str((main.mnet.get("foes") as Dictionary).keys()) if main.mnet.get("foes") is Dictionary else "-"])
	var parceiro := cen == "cs1" or cen == "br"
	if parceiro:
		var generico := Game.t("Jogador")
		var tem := await _ate(func(): return _nome_na_equipe() != "" and _nome_na_equipe() != generico, 60.0)
		var nm := _nome_na_equipe()
		var esp := "Neblina" if who == "a" else "Trovao"
		_conf(tem and nm == esp, "equipe_nome", "equipe=%s nome=%s esperado=%s" % [str(_equipe()), nm, esp])
	else:
		await _wait(3.0)                  # o estado do outro já chegou (foes): ele não pode virar parceiro
		_conf(_equipe().is_empty(), "equipe_vazia", "equipe=%s (inimigo/1x1: sem parceiros)" % str(_equipe()))
	if vh != null:
		vh.call("_abrir_menu", "som")
		var nomes: Array = vh.get("_nomes")
		var linhas: Array = vh.get("_linhas")
		var vazio: Label = vh.get("_vazio")
		var nm0 := String((nomes[0] as Label).text)
		var vis0 := bool((linhas[0] as Control).visible)
		if parceiro:
			_conf(vis0 and nm0 == _nome_na_equipe(), "hud_parceiros", "linha0=%s nome=%s vazio=%s" % [str(vis0), nm0, str(vazio.visible)])
		else:
			_conf(not vis0 and vazio.visible, "hud_sem_parceiros", "linha0=%s vazio=%s texto=%s" % [str(vis0), str(vazio.visible), vazio.text])
		vh.call("_fechar_menu")
	_p("ESTADO_INICIAL topico=%s assin=%s" % [String(_estado().get("topico", "")), _assin()])
	_sinal("pronto")
	var pr := await _espera("pronto", 150.0)
	if pr == "":
		_falha("sync_pronto", "o outro jogo não ficou pronto")
		_fim()
		return
	# 3) as fases
	for fz in _fases():
		if who == "a":
			await _fase_a(fz)
		else:
			await _fase_b(fz)
	_fim()

## a: fala com o microfone em fz.alvo e conta o que mandou
func _fase_a(fz: Dictionary) -> void:
	var f := String(fz.f)
	var alvo := String(fz.alvo)
	var lb := await _espera("b_" + f, 90.0)
	if lb == "":
		_falha(f + ".sync", "b não avisou")
		return
	_zerar()
	_fase = f
	vz.set("mic_alvo", alvo)
	var e0 := int(vz.get("enviados"))
	vz.call("injetar_pcm", _fala, RATE)
	vz.call("ligar_mic", true)
	await _wait(0.4)
	var st := _estado()
	var cap := bool(st.get("capturando", false))
	var fonte := String(st.get("fonte", ""))
	var sel := str(vh.call("_sel_mic")) if vh != null else "-"
	await _wait(FALA_S + 0.8)
	var top := String(vz.get("_meu_topico"))
	var env := int(vz.get("enviados")) - e0
	vz.call("ligar_mic", false)
	_fase = ""
	var ce := _canal_esperado(alvo)
	var lado := 0 if who == "a" else -1
	var nums := "enviados=%d falando_eu=%d fonte=%s capturando=%s hud_mic=%s topico=%s" % [env, _falando_eu, fonte, str(cap), sel, top]
	_conf(env >= 10 and _falando_eu > 0 and fonte == "teste" and cap, f + ".a_fala", nums)
	var top_ok := top.ends_with("/" + eu) and top.contains("v3/%s/%d/" % [ce, lado])
	if ce == "t" and cen == "sala":
		top_ok = top_ok and top.contains("/g/")
	_conf(top_ok, f + ".a_topico_" + ce, "alvo=%s topico=%s" % [alvo, top])
	var hud_esp := "equipe" if ce == "e" else "todos"
	_conf(sel == hud_esp, f + ".a_hud_mic", "alvo=%s hud=%s esperado=%s" % [alvo, sel, hud_esp])
	_sinal("a_%s %d %s" % [f, env, top])
	await _espera("bfim_" + f, 40.0)

## b: prepara, avisa, conta o que chega de a e confere
func _fase_b(fz: Dictionary) -> void:
	var f := String(fz.f)
	var toca := bool(fz.get("toca", false))
	_acao_b(String(fz.get("b", "")))
	_zerar()
	await _wait(0.8)                      # as assinaturas novas chegam ao servidor antes de a falar
	var assin := _assin()
	var hud_som := str(vh.call("_sel_som")) if vh != null else "-"
	_fase = f
	_sinal("b_" + f)
	var meio := String(fz.get("meio", ""))
	var antes_mudo := false
	if meio == "mudo":
		# a pessoa ouve o parceiro e toca no mudo no meio da fala
		antes_mudo = await _ate(func(): return _tocando and _n >= 5, 8.0)
		vz.call("mutar", outro, true)
		_marca = true
	var l := await _espera("a_" + f, 60.0)
	await _wait(1.5)                      # últimos pacotes e a fila tocando até o fim
	_fase = ""
	var pt := l.split(" ")
	var env := pt[1].to_int() if pt.size() > 1 else -1
	var top_a := pt[2] if pt.size() > 2 else "?"
	var nums := "a_enviou=%d recebidos=%d tocou=%d fins=%d tocando=%s falando=%d canais=%s lados=%s lat_ms=%.0f/%.0f vol=%.2f p3=%s inimigo=%s %s som_de=%s som=%s hud_som=%s assin=%s topico_a=%s" % [
		env, _n, _n_tocou, _n_fim, str(_tocando), _falando_outro, str(_canais.keys()), str(_lados_pk.keys()),
		_lat_soma / maxf(_n, 1), _lat_max, _vol, str(_p3), str(_inimigo), _dif_cont(), str(vz.get("som_de")), str(vz.get("som")),
		hud_som, assin, top_a]
	if l == "":
		_falha(f + ".sync", "a não avisou " + nums)
	_conf(env >= 10, f + ".a_enviou", "a_enviou=%d" % env)
	if meio == "mudo":
		var nums2 := "antes: tocando=%s | depois do mudo: recebidos=%d tocou=%d tocando=%s falando=%d esta_mudo=%s" % [str(antes_mudo),
			_n2, _n_tocou2, str(_tocando2), _falando2, str(vz.call("esta_mudo", outro))]
		_conf(antes_mudo, f + ".b_tocava_antes", nums + " | " + nums2)
		_conf(_n2 > 0 and _n_tocou2 == 0 and not _tocando2 and _falando2 == 0, f + ".b_mudo_para", nums2)
	elif toca:
		_conf(_n > 0 and _n_tocou == _n and _tocando and _falando_outro > 0, f + ".b_toca", nums)
		_conf(_n == env, f + ".b_todos_pacotes", "recebidos=%d a_enviou=%d" % [_n, env])
		_conf(_n_fim >= 1, f + ".b_fim_da_fala", "fins=%d" % _n_fim)
		_conf(_parou_ms >= 0 and _parou_ms < 1200, f + ".b_para_no_fim", "parou de tocar %d ms depois do último pacote" % _parou_ms)
		var cn := String(fz.get("canal", ""))
		if cn != "":
			_conf(_canais.size() == 1 and _canais.has(cn), f + ".b_canal_" + cn, "canais=%s" % str(_canais.keys()))
		if fz.has("vol"):
			_conf(absf(_vol - float(fz.vol)) < 0.02, f + ".b_volume", "vol=%.3f esperado=%.2f" % [_vol, float(fz.vol)])
		_conf(not _inimigo and not _p3, f + ".b_sem_3d", "inimigo=%s p3=%s (parceiro/sala: som sem direção)" % [str(_inimigo), str(_p3)])
	else:
		_conf(_n_tocou == 0 and not _tocando and _falando_outro == 0, f + ".b_nao_toca", nums)
		if bool(fz.get("zero", false)):
			_conf(_n == 0, f + ".b_nao_recebe", "recebidos=%d a_enviou=%d assin=%s topico_a=%s" % [_n, env, assin, top_a])
		if bool(fz.get("chega", false)):
			_conf(_n > 0 and bool(vz.call("esta_mudo", outro)), f + ".b_chega_mudo", "recebidos=%d esta_mudo=%s" % [_n,
				str(vz.call("esta_mudo", outro))])
	_p("FASE %s %s" % [f, nums])
	_sinal("bfim_" + f)

func _fim() -> void:
	var st := _estado()
	_p("ESTADO_FINAL topico=%s assin=%s enviados=%d recebidos=%d perdidos=%d descartados=%d cortes=%d furos=%d remendos=%d fonte=%s jog=%s" % [
		String(st.get("topico", "")), _assin(), int(st.get("enviados", 0)), int(st.get("recebidos", 0)), int(st.get("perdidos", 0)),
		int(st.get("descartados", 0)), int(st.get("cortes", 0)), int(st.get("furos", 0)), int(st.get("remendos", 0)),
		String(st.get("fonte", "")), str(st.get("jog", {}))])
	print("VOZP RESUMO %s %s ok=%d falhas=%d %s" % [who, cen, ok_n, falha_n, str(falhas)])
	_sinal("fim")
	await _espera("fim", 20.0)
	await _wait(0.5)
	get_tree().quit()
