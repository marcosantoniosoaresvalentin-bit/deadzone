extends SceneTree
## SALA DE ESPERA de ponta a ponta com o sala_net.gd e o voz.gd de verdade: dono e membro no mesmo processo,
## conversando por um broker MQTT local (python3 $SP/broker/wsmqtt.py <porta>; rode com --broker=ws://127.0.0.1:<porta>).
## Toques de verdade nas duas telas (uma de cada vez na frente). Fotos: <out>espera_rede_<nome>_<tag>.png
##   xvfb-run ... -s res://tools/sala_espera_rede_teste.gd -- --broker=ws://127.0.0.1:8897 --tag=1280 --out=<pasta>
##     --perfil=teste_sala_espera_rede --lang=pt

const ESPERA := "res://scripts/sala_espera.gd"
const NET := "res://scripts/sala_net.gd"
const DONO := {"id": "DZ-TDONO1", "name": "Marcos", "pic": 2, "level": 37}
const MEMB := {"id": "DZ-TMEMB1", "name": "CaioZika", "pic": 1, "level": 8}

var tag := "1280"
var out := "user://sala_espera_fotos/"
var erros := 0
var oks := 0
var nd = null          # rede do dono
var nm = null          # rede do membro
var ed = null          # tela do dono
var em = null          # tela do membro
var frente = null      # tela na frente: toques e buscas vão nela
var info_d = null
var info_m = null
var entrou_m: Array = []
var fechou_m: Array = []

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--out="):
			out = a.substr(6)
			if not out.ends_with("/"):
				out += "/"
		elif a.begins_with("--perfil=teste_"):
			DirAccess.remove_absolute("user://perfil_" + a.substr(9) + ".json")
	create_timer(240.0).timeout.connect(func():
		print("TESTE: tempo esgotado")
		quit(2))
	DirAccess.make_dir_recursive_absolute(out)
	Game.init()
	Game.settings.show_fps = false
	_rodar.call_deferred()

# ---------------- ajudas ----------------

func _espera(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await process_frame

## espera a condição (até s segundos)
func ate(cond: Callable, s: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		if bool(cond.call()):
			return true
		await process_frame
	return bool(cond.call())

func checa(ok: bool, txt: String) -> void:
	print(("OK   " if ok else "ERRO ") + txt)
	if ok:
		oks += 1
	else:
		erros += 1

func foto(nome: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var p := out + "espera_rede_" + nome + "_" + tag + ".png"
	root.get_viewport().get_texture().get_image().save_png(p)
	print("FOTO ", p)

func toca(p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	root.push_input(mv, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = p
	ev.global_position = p
	ev.pressed = true
	root.push_input(ev, true)
	await process_frame
	var ev2 := InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_LEFT
	ev2.position = p
	ev2.global_position = p
	ev2.pressed = false
	root.push_input(ev2, true)
	await process_frame
	await process_frame

func toca_no(nome: String, dentro = null) -> bool:
	var n := no(nome, dentro)
	if n == null:
		checa(false, "achar %s para tocar" % nome)
		return false
	await toca((n as Control).get_global_rect().get_center())
	return true

func no(nome: String, dentro = null) -> Control:
	var base = dentro if dentro != null else frente
	if base == null or not is_instance_valid(base):
		return null
	var n = (base as Node).find_child(nome, true, false)
	return n as Control if n is Control else null

func tem_texto(base, txt: String) -> bool:
	if base == null or not is_instance_valid(base):
		return false
	for l in (base as Node).find_children("*", "Label", true, false):
		if (l as Label).text == txt:
			return true
	return false

func texto(nome: String, dentro = null) -> String:
	var n := no(nome, dentro)
	return (n as Label).text if n is Label else ""

func aviso(txt: String) -> bool:
	for c in root.get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer == 40 and not c.is_queued_for_deletion():
			for l in c.find_children("*", "Label", true, false):
				if (l as Label).text == txt:
					return true
	return false

func limpa_avisos() -> void:
	for c in root.get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer == 40:
			c.queue_free()

func nome_na_vaga(l: int, v: int) -> String:
	var c := no("Vaga%d_%d" % [l, v])
	return texto("Nome", c) if c != null else ""

func status_da_vaga(l: int, v: int) -> String:
	var c := no("Vaga%d_%d" % [l, v])
	var st := no("Status", c) if c != null else null
	if st == null:
		return ""
	for x in st.get_children():
		if x is Label:
			return (x as Label).text
	return ""

func grande() -> String:
	return texto("Txt", no("BtnGrande"))

func grande_sub() -> String:
	return texto("Sub", no("BtnGrande"))

func estado_botao(nome: String) -> String:
	var b := no(nome)
	if b == null:
		return ""
	var ls: Array = b.find_children("*", "Label", false, false)
	return (ls[1] as Label).text if ls.size() > 1 else ""

func aberta(t) -> bool:
	return t != null and is_instance_valid(t) and not (t as Node).is_queued_for_deletion()

## põe o perfil de um dos dois (o sala_net lê o ID, nome, foto e nível do perfil ao criar/entrar)
func perfil(p: Dictionary) -> void:
	Game.profile["id"] = p.id
	Game.profile["name"] = p.name
	Game.profile["pic"] = p.pic
	Game.profile["level"] = p.level

## só uma tela na frente (a outra fica escondida e sem toques)
func na_frente(t) -> void:
	for x in [ed, em]:
		if aberta(x):
			(x as CanvasLayer).visible = x == t
	frente = t
	await process_frame
	await process_frame

func j_membro(campo: String) -> Variant:
	if not aberta(nd):
		return null
	var j = nd.sala.get("j", {})
	if not (j is Dictionary):
		return null
	var e = (j as Dictionary).get(MEMB.id, {})
	return (e as Dictionary).get(campo) if e is Dictionary else null

## a tela como o jogo abre (sala_criar.abrir_espera): rede, sem saguão, voz.gd de verdade (load na tela)
func abre_tela(rede, quem: String) -> Node:
	var e = load(ESPERA).new()
	e.name = "Espera_" + quem
	e.set("net", rede)
	e.set("lobby", null)
	e.set("ao_comecar", _comecou_tela.bind(quem))
	root.add_child(e)
	return e

func _comecou_tela(info, quem: String) -> void:
	if quem == "d":
		info_d = info
	else:
		info_m = info

func _entrou_m(ok = false, motivo = "") -> void:
	entrou_m.append([ok, motivo])

func _fechou_m(motivo = "") -> void:
	fechou_m.append(motivo)

func nova_rede(nome: String) -> Node:
	var n: Node = load(NET).new()
	n.name = nome
	root.add_child(n)
	return n

## fala sintética (vogais com sílabas) para o microfone injetado do voz.gd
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

## dono cria (perfil do dono), membro entra pelo código (perfil do membro) e as duas telas abrem
func monta(nome_sala: String, modo: String, senha: String) -> bool:
	perfil(DONO)
	nd = nova_rede("RedeDono")
	nd.criar(nome_sala, modo, senha)
	ed = abre_tela(nd, "d")
	await na_frente(ed)
	if not await ate(func(): return no("Codigo") != null, 3.0):
		checa(false, "dono: sala com código")
		return false
	await _espera(0.8)                               # MQTT do dono conectado
	perfil(MEMB)
	nm = nova_rede("RedeMembro")
	nm.entrou.connect(_entrou_m)
	nm.fechou.connect(_fechou_m)
	entrou_m.clear()
	fechou_m.clear()
	nm.entrar(String(nd.sala.get("id", "")), senha)
	var ok := await ate(func(): return not entrou_m.is_empty(), 8.0)
	perfil(DONO)
	checa(ok and bool(entrou_m[0][0]), "membro entrou na sala %s (%s)" % [nd.sala.get("id", ""), entrou_m])
	if not (ok and bool(entrou_m[0][0])):
		return false
	em = abre_tela(nm, "m")                          # como a lista SALAS: abre depois do entrou ok
	await na_frente(ed)
	return true

func solta() -> void:
	for x in [ed, em]:
		if aberta(x):
			(x as Node).queue_free()
	for r in [nd, nm]:
		if r != null and is_instance_valid(r):
			if String(r.sala.get("id", "")) != "":
				r.sair()
			(r as Node).queue_free()
	ed = null
	em = null
	nd = null
	nm = null
	frente = null
	info_d = null
	info_m = null
	limpa_avisos()
	await _espera(1.8)                               # MQTTs soltos fecham sozinhos

# ---------------- os testes ----------------

func _rodar() -> void:
	await _espera(0.3)
	await t_partida()
	await t_expulsar()
	await t_sair_e_fechar()
	await solta()
	print("TESTE FIM oks=%d erros=%d" % [oks, erros])
	quit(0 if erros == 0 else 1)

## 2 x 2: entrar, PRONTO, trocar de equipe, voz e INICIAR (os dois começam)
func t_partida() -> void:
	print("--- partida (2 x 2)")
	if not await monta("Rachas da Quebrada", "2v2", ""):
		return
	var cod := String(nd.sala.get("id", ""))
	checa(tem_texto(no("Codigo"), cod), "dono: código %s no painel" % cod)
	checa(nome_na_vaga(0, 0) == "Marcos" and no("Coroa", no("Vaga0_0")) != null, "dono na VERMELHA com a coroa")
	checa(await ate(func(): return nome_na_vaga(1, 0) == "CaioZika", 4.0), "dono vê CaioZika na AMARELA")
	checa(status_da_vaga(1, 0) == "AGUARDANDO", "CaioZika AGUARDANDO")
	checa(grande() == "INICIAR" and grande_sub() == "Aguardando todos ficarem prontos", "INICIAR apagado: %s / %s" % [grande(), grande_sub()])
	await foto("dono_aguardando")
	# membro: tela dele mostra as duas equipes; PRONTO
	await na_frente(em)
	checa(await ate(func(): return nome_na_vaga(0, 0) == "Marcos" and nome_na_vaga(1, 0) == "CaioZika", 3.0), "membro vê Marcos e ele mesmo")
	checa(no("Coroa", no("Vaga0_0")) != null and no("Mudo", no("Vaga1_0")) == null, "membro: coroa no dono e sem mutar a si mesmo")
	checa(grande() == "PRONTO", "membro: botão PRONTO")
	await toca_no("BtnGrande")
	checa(await ate(func(): return grande() == "CANCELAR", 3.0), "membro: PRONTO vira CANCELAR")
	checa(await ate(func(): return j_membro("pr") == true, 4.0), "dono recebeu o PRONTO")
	await foto("membro_pronto")
	# membro troca para a VERMELHA tocando na vaga livre dela
	await toca_no("Vaga0_1")
	checa(await ate(func(): return nm.lado_de(MEMB.id) == 0 and nome_na_vaga(0, 1) == "CaioZika", 4.0), "membro trocou para a VERMELHA")
	checa(await ate(func(): return grande() == "PRONTO", 3.0) and j_membro("pr") == false, "trocou: PRONTO volta a falso")
	# dono: ninguém na AMARELA
	await na_frente(ed)
	checa(await ate(func(): return nome_na_vaga(0, 1) == "CaioZika" and grande_sub() == "Precisa de jogador nas duas equipes", 3.0), "dono: INICIAR pede jogador nas duas equipes")
	await toca_no("BtnGrande")
	await _espera(0.2)
	checa(aviso("Precisa de jogador nas duas equipes") and String(nd.sala.get("st", "")) == "espera", "INICIAR apagado: aviso e não começa")
	limpa_avisos()
	await _espera(0.1)
	# membro volta para a AMARELA e fica PRONTO
	await na_frente(em)
	await toca_no("Vaga1_0")
	checa(await ate(func(): return nm.lado_de(MEMB.id) == 1, 4.0), "membro voltou para a AMARELA")
	await _espera(0.3)
	await toca_no("BtnGrande")
	checa(await ate(func(): return j_membro("pr") == true, 4.0), "membro PRONTO de novo")
	# voz: o membro liga o microfone (fala sintética no voz.gd) e o dono vê/ouve
	var vm = em.get("voz")
	var vd = ed.get("voz")
	checa(vm is Node and vd is Node, "as duas telas com o voz.gd")
	if vm is Node and vd is Node:
		vm.call("injetar_pcm", fala(3.0, 16000), 16000)
		await _espera(0.5)                           # a tela pega o pode_mic() novo
		await toca_no("BtnMic")
		checa(await ate(func(): return estado_botao("BtnMic") == "LIGADO", 3.0), "membro: MICROFONE LIGADO")
		checa(await ate(func(): return j_membro("mic") == true, 4.0), "dono recebeu o microfone ligado (net.mic)")
		var minha_fala := await ate(func(): return (em.get("_fala") as Dictionary).has(MEMB.id), 3.0)
		checa(minha_fala, "membro: a própria vaga acende falando")
		var chegou := await ate(func(): return int(vd.get("recebidos")) > 0, 4.0)
		checa(chegou, "voz do membro chega no voz.gd do dono (%d pacotes)" % int(vd.get("recebidos")))
		await na_frente(ed)
		var ouviu := await ate(func(): return (ed.get("_fala") as Dictionary).has(MEMB.id), 2.5)
		if ouviu:
			checa(true, "dono: vaga do CaioZika acende falando")
		else:
			print("INFO dono: falando do outro não chegou (o voz.gd só avisa enquanto toca; sem placa de som no teste)")
		await foto("dono_voz")
		# o dono muta o CaioZika pelo botão da vaga
		await toca_no("Mudo", no("Vaga1_0"))
		await _espera(0.2)
		var mudos = vd.get("mudos")
		checa(mudos is Dictionary and (mudos as Dictionary).has(MEMB.id), "dono mutou o CaioZika (voz.mudos)")
		await toca_no("Mudo", no("Vaga1_0"))
		await _espera(0.2)
		mudos = vd.get("mudos")
		checa(mudos is Dictionary and not (mudos as Dictionary).has(MEMB.id), "dono desmutou")
	else:
		await na_frente(ed)
	# dono: INICIAR aceso e começa nos dois
	checa(await ate(func(): return grande() == "INICIAR" and grande_sub() == "", 4.0), "dono: INICIAR aceso (%s)" % grande_sub())
	await foto("dono_iniciar")
	await toca_no("BtnGrande")
	checa(await ate(func(): return info_d != null and info_m != null, 6.0), "começou nos dois (ao_comecar)")
	if info_d is Dictionary and info_m is Dictionary:
		var m: Array = (info_d as Dictionary).get("m", [])
		var side: Dictionary = (info_d as Dictionary).get("side", {})
		checa(m.has(DONO.id) and m.has(MEMB.id) and int(side.get(DONO.id, -1)) == 0 and int(side.get(MEMB.id, -1)) == 1,
			"info: os dois e as equipes certas (%s %s)" % [m, side])
		checa(String((info_d as Dictionary).get("team", "")) == "2v2" and not bool((info_d as Dictionary).get("fill", true))
			and String(((info_d as Dictionary).get("sala", {}) as Dictionary).get("id", "")) == cod, "info: 2v2, sem bots e a sala")
		checa(int((info_d as Dictionary).get("seed", -1)) == int((info_m as Dictionary).get("seed", -2)), "dono e membro com a mesma semente")
	checa(await ate(func(): return not aberta(ed) and not aberta(em), 2.0), "as duas telas fecharam")
	var vz_ok := true
	for v in [vm, vd]:
		vz_ok = vz_ok and not is_instance_valid(v)     # (is num objeto liberado dá erro: só is_instance_valid)
	checa(vz_ok, "voz.gd das duas telas solto")
	await solta()

## 1 x 1 privada: o dono expulsa (confirmação) e o membro sai com aviso
func t_expulsar() -> void:
	print("--- expulsar (1 x 1 privada)")
	if not await monta("Sala do Marcos", "1v1", "segredo"):
		return
	checa(no("Modo") != null and tem_texto(ed, "PRIVADA"), "sala privada: PRIVADA")
	checa(await ate(func(): return nome_na_vaga(1, 0) == "CaioZika", 4.0), "dono vê o membro")
	await toca_no("Vaga1_0")
	checa(tem_texto(no("Janela"), "EXPULSAR JOGADOR?") and tem_texto(no("Janela"), "CaioZika"), "janela EXPULSAR JOGADOR?")
	await foto("expulsar")
	await toca_no("BtnSim")
	checa(await ate(func(): return fechou_m.has("expulso"), 4.0), "membro: fechou(expulso) (%s)" % [fechou_m])
	checa(await ate(func(): return not aberta(em), 2.0) and aviso("Você foi expulso da sala"), "membro: aviso e a tela fecha")
	checa(await ate(func(): return nome_na_vaga(1, 0) == "" and no("Vaga1_0") != null, 3.0), "dono: vaga livre de novo")
	limpa_avisos()
	await solta()

## 1 x 1: o membro sai (SAIR > SIM), entra de novo e o dono fecha a sala
func t_sair_e_fechar() -> void:
	print("--- sair e fechar")
	if not await monta("Sala 3", "1v1", ""):
		return
	var cod := String(nd.sala.get("id", ""))
	checa(await ate(func(): return nome_na_vaga(1, 0) == "CaioZika", 4.0), "dono vê o membro")
	await na_frente(em)
	await toca_no("BtnSair")
	checa(tem_texto(no("Janela"), "SAIR DA SALA?"), "membro: janela SAIR DA SALA?")
	await toca_no("BtnSim")
	checa(await ate(func(): return not aberta(em), 2.0), "membro: tela fechou")
	await na_frente(ed)
	checa(await ate(func(): return nome_na_vaga(1, 0) == "", 4.0), "dono: o membro saiu da vaga")
	# entra de novo (quem sai pode voltar). A sala de espera solta a rede ao sair: como a lista SALAS, uma rede nova
	checa(not is_instance_valid(nm), "membro: a rede da sala foi solta ao sair")
	entrou_m.clear()
	perfil(MEMB)
	nm = nova_rede("RedeMembro2")
	nm.entrou.connect(_entrou_m)
	nm.fechou.connect(_fechou_m)
	nm.entrar(cod, "")
	var ok := await ate(func(): return not entrou_m.is_empty(), 8.0)
	perfil(DONO)
	checa(ok and bool(entrou_m[0][0]), "membro entrou de novo")
	em = abre_tela(nm, "m")
	await na_frente(ed)
	checa(await ate(func(): return nome_na_vaga(1, 0) == "CaioZika", 4.0), "dono vê o membro de novo")
	# o dono fecha a sala
	fechou_m.clear()
	await toca_no("BtnSair")
	checa(tem_texto(no("Janela"), "FECHAR A SALA?"), "dono: janela FECHAR A SALA?")
	await toca_no("BtnSim")
	checa(await ate(func(): return not aberta(ed), 2.0), "dono: tela fechou")
	checa(await ate(func(): return not fechou_m.is_empty(), 5.0), "membro: fechou(%s)" % [fechou_m])
	checa(await ate(func(): return not aberta(em) and aviso("O dono fechou a sala"), 2.0), "membro: aviso O dono fechou a sala e a tela fecha")
	limpa_avisos()
	await solta()
