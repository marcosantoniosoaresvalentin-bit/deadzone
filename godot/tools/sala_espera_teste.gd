## Teste da SALA DE ESPERA (scripts/sala_espera.gd) com a rede e a voz FALSAS (tools/sala_espera_net_falso.gd e
## tools/sala_espera_voz_falso.gd) e um saguão falso: os estados da sala, toques de verdade (eventos do mouse na
## tela, no meio de cada botão) e fotos. Rodar uma vez em cada tamanho de tela:
##   xvfb-run -a -s "-screen 0 1600x720x24" $G --path . --rendering-driver opengl3 --resolution 1600x720 \
##     -s res://tools/sala_espera_teste.gd -- --tag=1600 --out=<pasta das fotos> --perfil=teste_sala_espera --lang=pt
## Saída: "OK"/"ERRO" por conferência e "TESTE FIM erros=N".
extends SceneTree

const ESPERA := "res://scripts/sala_espera.gd"
const NF := preload("res://tools/sala_espera_net_falso.gd")
const VF := preload("res://tools/sala_espera_voz_falso.gd")

var tag := "1280"
var out := "user://sala_espera_fotos/"
var erros := 0
var oks := 0
var info_comecou = null
var msg_pronto := ""
var msg_iniciar := ""
var lob: Node = null
var esp = null
var net = null
var feito_ref: Array = []           # o que a tela chamou no net falso (vale depois que a tela solta o net)
var vz = null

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
	create_timer(400.0).timeout.connect(func():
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

func checa(ok: bool, txt: String) -> void:
	print(("OK   " if ok else "ERRO ") + txt)
	if ok:
		oks += 1
	else:
		erros += 1

func foto(nome: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var p := out + "espera_" + nome + "_" + tag + ".png"
	root.get_viewport().get_texture().get_image().save_png(p)
	print("FOTO ", p)

## toque de verdade: aperta e solta o botão do mouse no ponto (coordenadas da tela)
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

## toca no meio de um nó da tela (por nome; dentro de "dentro", se vier)
func toca_no(nome: String, dentro = null) -> bool:
	var n := no(nome, dentro)
	if n == null:
		checa(false, "achar %s para tocar" % nome)
		return false
	await toca((n as Control).get_global_rect().get_center())
	return true

func no(nome: String, dentro = null) -> Control:
	var base = dentro if dentro != null else esp
	if base == null or not is_instance_valid(base):
		return null
	var n = (base as Node).find_child(nome, true, false)
	return n as Control if n is Control else null

## algum rótulo com esse texto dentro do nó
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

## aviso da Nuvem (camada 40 na raiz) com esse texto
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

func _ao_comecar(info) -> void:
	info_comecou = info

func _pode_pronto() -> String:
	return msg_pronto

func _pode_iniciar() -> String:
	return msg_iniciar

func jg(n: String, pic: int, lv: int, pr: bool, mic := false) -> Dictionary:
	return {"n": n, "pic": float(pic), "pr": pr, "mic": mic, "lv": float(lv)}     # números da rede chegam float

func sala(modo: String, nome: String, priv: bool, dono: String, lados: Array, j: Dictionary) -> Dictionary:
	return {"id": "K7Q2MX", "nome": nome, "modo": modo, "priv": priv, "dono": dono, "st": "espera", "lados": lados,
		"j": j, "seq": 7.0, "b": 330.0}

## saguão falso: ui, social.layer e chat (a tela esconde e mostra de novo) e _refresh
func saguao_falso() -> Node:
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar ui\nvar social\nvar chat\nvar refresh_n := 0\nfunc _refresh() -> void:\n\trefresh_n += 1\n"
	gs.reload()
	var gs2 := GDScript.new()
	gs2.source_code = "extends Node\nvar layer\n"
	gs2.reload()
	var lb: Node = gs.new()
	lb.name = "SaguaoFalso"
	root.add_child(lb)
	var ui := Control.new()
	lb.add_child(ui)
	lb.set("ui", ui)
	var so: Node = gs2.new()
	lb.add_child(so)
	var ly := CanvasLayer.new()
	so.add_child(ly)
	so.set("layer", ly)
	lb.set("social", so)
	var ch := Control.new()
	lb.add_child(ch)
	lb.set("chat", ch)
	return lb

func saguao_visivel() -> bool:
	return bool(lob.get("ui").visible) and bool(lob.get("social").get("layer").visible) and bool(lob.get("chat").visible)

## abre a sala de espera com uma rede falsa (e a voz falsa; cfg "sem_voz": sem voz nenhuma)
func abre(s: Dictionary, eu: String, dono: bool, cfg := {}) -> void:
	await fecha()
	limpa_avisos()
	info_comecou = null
	msg_pronto = ""
	msg_iniciar = ""
	net = NF.new()
	net.name = "NetFalso"
	net.eu = eu
	net.dono = dono
	net.sala = s
	if bool(cfg.get("voz_real", false)):
		net.prefixo_txt = ""                     # voz.gd de verdade sem prefixo: não abre conexão nenhuma
	root.add_child(net)
	feito_ref = net.feito
	vz = null
	if not bool(cfg.get("sem_voz", false)) and not bool(cfg.get("voz_real", false)):
		vz = VF.new()
		vz.name = "VozFalsa"
		vz.tem_mic = bool(cfg.get("tem_mic", true))
		vz.negar = bool(cfg.get("negar", false))
		vz.falantes = cfg.get("falantes", {})
		vz.mic = bool(cfg.get("mic", false))
		(vz.mudos as Dictionary).clear()
	esp = load(ESPERA).new()
	esp.name = "SalaEspera"
	esp.net = net
	esp.lobby = lob
	if not bool(cfg.get("voz_real", false)):
		esp.voz = vz if vz != null else false    # false: a tela fica sem voz (como sem o voz.gd)
	esp.ao_comecar = _ao_comecar
	esp.pode_pronto = _pode_pronto
	esp.pode_iniciar = _pode_iniciar
	root.add_child(esp)
	await _espera(0.5)

func fecha() -> void:
	if esp != null and is_instance_valid(esp):
		esp.queue_free()
	if net != null and is_instance_valid(net):
		net.queue_free()
	esp = null
	net = null
	vz = null
	await _espera(0.1)

func aberta() -> bool:
	return esp != null and is_instance_valid(esp) and not esp.is_queued_for_deletion()

func feitos(acao: String) -> Array:
	if net != null and is_instance_valid(net):
		return net.feitos(acao)
	return feito_ref.filter(func(f): return f is Array and (f as Array).size() > 0 and f[0] == acao)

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

## nada da tela pode sair da área visível (controles com tamanho, menos o fundo)
func dentro_da_tela() -> void:
	var vs: Vector2 = root.get_visible_rect().size
	var fora := []
	for c in (esp as Node).find_children("*", "Control", true, false):
		var cc := c as Control
		if not cc.is_visible_in_tree() or cc.size.x <= 0.0 or cc.size.y <= 0.0:
			continue
		if cc is Button or String(cc.name).begins_with("Brilho"):
			continue                            # áreas de toque cobrem o pai; os brilhos do fundo somem no degradê
		var r := cc.get_global_rect()
		if r.size.x >= vs.x - 1.0 and r.size.y >= vs.y - 1.0:
			continue                            # fundo e camadas de tela cheia
		if r.position.x < -0.5 or r.position.y < -0.5 or r.end.x > vs.x + 0.5 or r.end.y > vs.y + 0.5:
			fora.append("%s %s" % [cc.name, r])
	checa(fora.is_empty(), "nada fora da tela %s %s" % [vs, fora.slice(0, 4)])

## rótulos cortados ("…") ou maiores que o pai
func sem_corte(onde: String) -> void:
	var cortados := []
	for l in (esp as Node).find_children("*", "Label", true, false):
		var lb := l as Label
		if not lb.is_visible_in_tree() or lb.text == "":
			continue
		if lb.clip_text and DZUI.largura(lb) > lb.size.x + 1.0:
			cortados.append(lb.text)
	checa(cortados.is_empty(), "%s: textos inteiros (sem cortar) %s" % [onde, cortados])

# ---------------- os testes ----------------

func _rodar() -> void:
	await _espera(0.3)
	lob = saguao_falso()
	await t_1x1_dono()
	await t_2x2_tres()
	await t_4x4_cheia()
	await t_membro()
	await t_microfone()
	await t_sem_voz()
	await t_voz_real()
	await t_fechou()
	await t_dados_ruins()
	await t_conectando()
	await fecha()
	print("TESTE FIM oks=%d erros=%d" % [oks, erros])
	quit(0 if erros == 0 else 1)

## 1 x 1: eu sou o dono, sozinho na VERMELHA (INICIAR apagado: falta gente na outra equipe)
func t_1x1_dono() -> void:
	print("--- 1x1 dono sozinho")
	await abre(sala("1v1", "Sala do Marcos", false, "DZ-MARCOS", [["DZ-MARCOS"], [""]],
		{"DZ-MARCOS": jg("Marcos", 2, 37, true)}), "DZ-MARCOS", true)
	checa(not saguao_visivel(), "saguão escondido atrás da tela")
	checa(vz.feito.has(["ligar", net.prefixo_txt, "DZ-MARCOS", true]), "voz ligada com o prefixo, eu e lado_de (%s)" % [vz.feito])
	checa(nome_na_vaga(0, 0) == "Marcos", "eu na VERMELHA")
	checa(no("Coroa", no("Vaga0_0")) != null, "coroa no dono")
	checa(no("Mudo", no("Vaga0_0")) == null, "sem botão de mutar na minha vaga")
	checa(no("Trocar", no("Vaga1_0")) != null, "vaga livre da outra equipe: TOCAR PARA TROCAR")
	checa(grande() == "INICIAR" and grande_sub() == "Precisa de jogador nas duas equipes", "INICIAR apagado: %s / %s" % [grande(), grande_sub()])
	dentro_da_tela()
	sem_corte("1x1")
	await foto("1x1_dono")
	await toca_no("BtnGrande")
	checa(feitos("iniciar").is_empty() and aviso("Precisa de jogador nas duas equipes"), "INICIAR apagado não inicia e avisa o que falta")
	limpa_avisos()
	# copiar o código
	await toca_no("Codigo")
	await _espera(0.1)
	checa(DisplayServer.clipboard_get() == "K7Q2MX", "código copiado (%s)" % DisplayServer.clipboard_get())
	checa(no("Flash", no("Codigo")) != null and tem_texto(no("Codigo"), "Código copiado"), "aviso Código copiado no painel do código")
	await foto("codigo_copiado")
	# tocar na vaga livre da outra equipe troca de equipe
	await toca_no("Vaga1_0")
	await _espera(0.2)
	checa(feitos("trocar") == [["trocar", 1, 0]], "trocar(1, 0) (%s)" % [feitos("trocar")])
	checa(nome_na_vaga(1, 0) == "Marcos" and no("SuaEquipe", no("Equipe1")) != null, "agora na AMARELA (SUA EQUIPE)")
	# sair (dono): pergunta FECHAR A SALA?, NÃO fecha a janela, SIM fecha a sala e volta ao saguão
	await toca_no("BtnSair")
	await _espera(0.2)
	checa(tem_texto(no("Janela"), "FECHAR A SALA?") and tem_texto(no("Janela"), "Você é o dono: a sala fecha e todos os jogadores saem."), "janela FECHAR A SALA?")
	await foto("sair_dono")
	await toca_no("BtnNao")
	await _espera(0.1)
	checa(no("Janela") == null and aberta(), "NÃO: fica na sala")
	await toca_no("BtnSair")
	await _espera(0.2)
	await toca_no("BtnSim")
	await _espera(0.4)
	checa(feitos("sair").size() == 1, "SIM: net.sair()")
	checa(not aberta(), "tela fechada")
	checa(saguao_visivel() and int(lob.get("refresh_n")) >= 1, "saguão de volta (_refresh)")

## 2 x 2: eu dono na VERMELHA; AMARELA com Caio (AGUARDANDO) e Duda (PRONTO, falando)
func t_2x2_tres() -> void:
	print("--- 2x2 com 3 jogadores")
	await abre(sala("2v2", "Rachas da Quebrada", true, "DZ-MARCOS", [["DZ-MARCOS", ""], ["DZ-CAIO", "DZ-DUDA"]],
		{"DZ-MARCOS": jg("Marcos", 2, 37, true), "DZ-CAIO": jg("CaioZika", 1, 8, false),
		"DZ-DUDA": jg("Duda_Sniper", 6, 54, true, true)}), "DZ-MARCOS", true, {"falantes": {"DZ-DUDA": 0.8}})
	await _espera(0.6)
	checa(status_da_vaga(1, 0) == "AGUARDANDO" and status_da_vaga(1, 1) == "PRONTO" and status_da_vaga(0, 0) == "PRONTO",
		"status: %s / %s / %s" % [status_da_vaga(0, 0), status_da_vaga(1, 0), status_da_vaga(1, 1)])
	var sd := no("Mic", no("Vaga1_1"))
	var sc := no("Mic", no("Vaga1_0"))
	checa(sd != null and float(sd.get_meta("v", 0.0)) > 0.3, "Duda falando: microfone aceso (%s)" % (sd.get_meta("v", 0.0) if sd else "-"))
	checa(sc != null and float(sc.get_meta("v", 0.0)) == 0.0, "Caio calado")
	checa(no("Mudo", no("Vaga1_0")) != null and no("Mudo", no("Vaga1_1")) != null, "botão de mutar nos outros")
	checa(grande() == "INICIAR" and grande_sub() == "Aguardando todos ficarem prontos", "INICIAR apagado: %s" % grande_sub())
	checa(no("Trocar", no("Vaga0_1")) == null, "vaga livre da minha equipe sem TOCAR PARA TROCAR")
	dentro_da_tela()
	sem_corte("2x2")
	await foto("2x2_tres")
	# mutar o Caio (e desmutar)
	await toca_no("Mudo", no("Vaga1_0"))
	await _espera(0.1)
	checa((vz.mudos as Dictionary).has("DZ-CAIO"), "Caio mutado")
	var ic := no("Mudo", no("Vaga1_0"))
	var tem_ic := false
	if ic != null:
		for x in ic.get_children():
			tem_ic = tem_ic or (x is TextureRect and (x as TextureRect).texture is ImageTexture)
	checa(tem_ic, "ícone de mudo (alto-falante riscado) no botão")
	await toca_no("Mudo", no("Vaga1_0"))
	await _espera(0.1)
	checa(not (vz.mudos as Dictionary).has("DZ-CAIO"), "Caio desmutado")
	# microfone e som
	await toca_no("BtnMic")
	await _espera(0.1)
	checa(bool(vz.mic) and feitos("mic") == [["mic", true]] and estado_botao("BtnMic") == "LIGADO", "microfone ligado (%s)" % estado_botao("BtnMic"))
	await toca_no("BtnSom")
	await _espera(0.1)
	checa(not bool(vz.som) and estado_botao("BtnSom") == "DESLIGADO", "som desligado")
	await toca_no("BtnSom")
	await _espera(0.1)
	checa(bool(vz.som), "som ligado de novo")
	# eu falando: meu microfone acende
	vz.falantes = {"DZ-MARCOS": 0.6, "DZ-DUDA": 0.8}
	await _espera(0.5)
	var sm := no("Mic", no("Vaga0_0"))
	checa(sm != null and float(sm.get_meta("v", 0.0)) > 0.3, "eu falando: meu microfone aceso")
	await foto("2x2_falando")
	vz.falantes = {"DZ-DUDA": 0.8}
	# expulsar o Caio: toque na foto dele
	await toca_no("Foto", no("Vaga1_0"))
	await _espera(0.25)
	checa(tem_texto(no("Janela"), "EXPULSAR JOGADOR?") and tem_texto(no("Janela"), "CaioZika"), "janela EXPULSAR JOGADOR? com o Caio")
	await foto("expulsar")
	await toca_no("BtnNao")
	await _espera(0.1)
	checa(no("Janela") == null and feitos("expulsar").is_empty(), "CANCELAR não expulsa")
	await toca_no("Foto", no("Vaga1_0"))
	await _espera(0.25)
	await toca_no("BtnSim")
	await _espera(0.2)
	checa(feitos("expulsar") == [["expulsar", "DZ-CAIO"]], "EXPULSAR: net.expulsar(Caio)")
	checa(no("Janela") == null and nome_na_vaga(1, 0) == "" and no("Trocar", no("Vaga1_0")) != null, "Caio saiu: vaga livre")
	# o dono não expulsa a si mesmo: tocar na própria foto não abre nada
	await toca_no("Foto", no("Vaga0_0"))
	await _espera(0.2)
	checa(no("Janela") == null, "dono tocando em si mesmo: nada")

## 4 x 4 cheia, todos prontos: INICIAR aceso; tocar começa (ao_comecar com o info) e a tela sai
func t_4x4_cheia() -> void:
	print("--- 4x4 cheia")
	var nomes := [["DZ-MARCOS", "Marcos", 2, 37], ["DZ-BIA", "Bia.Rush", 5, 12], ["DZ-LEO", "LeoHS", 3, 61], ["DZ-GABI", "GabiGames", 7, 23],
		["DZ-CAIO", "CaioZika", 1, 8], ["DZ-DUDA", "Duda_Sniper", 6, 54], ["DZ-RAFA", "RafaTheKing", 4, 99], ["DZ-TETE", "Teté", 0, 5]]
	var j := {}
	for x in nomes:
		j[x[0]] = jg(x[1], x[2], x[3], true, x[0] in ["DZ-BIA", "DZ-RAFA", "DZ-MARCOS"])
	await abre(sala("4v4", "X1 DOS CRIAS 4x4", false, "DZ-MARCOS", [["DZ-MARCOS", "DZ-BIA", "DZ-LEO", "DZ-GABI"],
		["DZ-CAIO", "DZ-DUDA", "DZ-RAFA", "DZ-TETE"]], j), "DZ-MARCOS", true, {"falantes": {"DZ-BIA": 0.7, "DZ-RAFA": 0.9}, "mic": true})
	await _espera(0.6)
	checa(grande() == "INICIAR" and grande_sub() == "", "INICIAR aceso (%s / %s)" % [grande(), grande_sub()])
	var ok := true
	for l in 2:
		for v in 4:
			ok = ok and status_da_vaga(l, v) == "PRONTO"
	checa(ok, "os 8 PRONTOS")
	dentro_da_tela()
	sem_corte("4x4")
	await foto("4x4_cheia")
	await toca_no("BtnGrande")
	await _espera(0.4)
	checa(feitos("iniciar").size() == 1, "net.iniciar()")
	checa(info_comecou is Dictionary and String(info_comecou.get("sala", {}).get("id", "")) == "K7Q2MX", "ao_comecar(info)")
	checa(not aberta(), "tela saiu para a partida")
	checa(not saguao_visivel(), "saguão continua escondido (a partida carrega)")
	checa(vz == null or not is_instance_valid(vz) or vz.feito.has(["desligar"]), "voz desligada")
	checa(not Game.sel.has("match") or Game.sel.get("match") != info_comecou, "sem Game.sel (a integração cuida)")

## membro (AMARELA) não pronto: PRONTO (pode_pronto barra com aviso), CANCELAR, trocar de equipe e sair
func t_membro() -> void:
	print("--- membro")
	await abre(sala("2v2", "Sala do Rafa", true, "DZ-RAFA", [["DZ-RAFA", ""], ["DZ-LEO", "DZ-GABI"]],
		{"DZ-RAFA": jg("RafaTheKing", 4, 99, true, true), "DZ-LEO": jg("LeoHS", 3, 61, false),
		"DZ-GABI": jg("GabiGames", 7, 23, true)}), "DZ-LEO", false)
	checa(grande() == "PRONTO", "botão PRONTO (%s)" % grande())
	checa(status_da_vaga(1, 0) == "AGUARDANDO" and no("SuaEquipe", no("Equipe1")) != null, "eu AGUARDANDO na AMARELA")
	checa(no("Coroa", no("Vaga0_0")) != null, "coroa no dono (Rafa)")
	dentro_da_tela()
	sem_corte("membro")
	await foto("membro")
	msg_pronto = "Baixe o mapa para ficar pronto"
	await toca_no("BtnGrande")
	checa(feitos("pronto").is_empty() and aviso("Baixe o mapa para ficar pronto"), "pode_pronto barrou com aviso")
	limpa_avisos()
	msg_pronto = ""
	await toca_no("BtnGrande")
	await _espera(0.2)
	checa(feitos("pronto") == [["pronto", true]], "net.pronto(true)")
	checa(status_da_vaga(1, 0) == "PRONTO" and grande() == "CANCELAR", "eu PRONTO, botão CANCELAR (%s)" % grande())
	await foto("membro_pronto")
	await toca_no("BtnGrande")
	await _espera(0.2)
	checa(feitos("pronto").back() == ["pronto", false] and status_da_vaga(1, 0) == "AGUARDANDO" and grande() == "PRONTO", "CANCELAR: net.pronto(false)")
	# o membro não expulsa ninguém
	await toca_no("Foto", no("Vaga1_1"))
	await _espera(0.2)
	checa(no("Janela") == null, "membro tocando em jogador da equipe: nada")
	# PRONTO sem resposta do dono (rede lenta): o botão já mostra; volta sozinho depois de 2,5 s
	net.responde = false
	await toca_no("BtnGrande")
	await _espera(0.2)
	checa(grande() == "CANCELAR", "PRONTO mostra na hora (sem esperar o dono)")
	await _espera(2.8)
	checa(grande() == "PRONTO", "sem resposta do dono: volta a PRONTO")
	net.responde = true
	# tocar na faixa da VERMELHA (outra equipe, com vaga): troca
	await toca(no("Equipe0").get_global_rect().position + Vector2(no("Equipe0").size.x * 0.5, 26))
	await _espera(0.2)
	checa(feitos("trocar").size() == 1 and feitos("trocar")[0] == ["trocar", 0, -1], "trocar(0, -1) pela faixa (%s)" % [feitos("trocar")])
	checa(nome_na_vaga(0, 1) == "LeoHS" and status_da_vaga(0, 1) == "AGUARDANDO", "agora na VERMELHA, AGUARDANDO")
	# a outra equipe (AMARELA) agora tem vaga; a VERMELHA está cheia: tocar na AMARELA troca de novo
	await toca(no("Equipe1").get_global_rect().get_center())
	await _espera(0.2)
	checa(feitos("trocar").size() == 2, "toque no meio da AMARELA troca")
	# sair (membro)
	await toca_no("BtnSair")
	await _espera(0.2)
	checa(tem_texto(no("Janela"), "SAIR DA SALA?"), "janela SAIR DA SALA?")
	await foto("sair_membro")
	await toca_no("BtnSim")
	await _espera(0.4)
	checa(feitos("sair").size() == 1 and not aberta(), "membro saiu")

## microfone: aplicativo sem microfone (aviso de atualizar) e permissão negada
func t_microfone() -> void:
	print("--- microfone")
	await abre(sala("2v2", "Sala do Marcos", false, "DZ-MARCOS", [["DZ-MARCOS", "DZ-BIA"], ["DZ-CAIO", ""]],
		{"DZ-MARCOS": jg("Marcos", 2, 37, true), "DZ-BIA": jg("Bia.Rush", 5, 12, true), "DZ-CAIO": jg("CaioZika", 1, 8, true)}),
		"DZ-MARCOS", true, {"tem_mic": false})
	checa(estado_botao("BtnMic") == "INDISPONÍVEL", "microfone INDISPONÍVEL")
	checa(grande() == "INICIAR" and grande_sub() == "", "todos prontos e alguém em cada equipe: INICIAR aceso")
	await toca_no("BtnMic")
	await _espera(0.3)
	checa(aviso("Atualize o aplicativo para usar o microfone") and not bool(vz.mic) and feitos("mic").is_empty(), "aviso de atualizar o aplicativo")
	await foto("aviso_mic")
	limpa_avisos()
	# permissão negada pelo Android
	vz.tem_mic = true
	vz.negar = true
	await _espera(0.5)
	checa(estado_botao("BtnMic") == "DESLIGADO", "com microfone: DESLIGADO")
	await toca_no("BtnMic")
	await _espera(0.2)
	checa(aviso("Permita o microfone nas configurações do celular") and feitos("mic").back() == ["mic", false] and not bool(vz.mic),
		"permissão negada: aviso e microfone desligado na sala (%s)" % [feitos("mic")])
	limpa_avisos()
	# pode_iniciar da integração barra o começo
	msg_iniciar = "Seu cartão de sala venceu"
	await toca_no("BtnGrande")
	checa(feitos("iniciar").is_empty() and aviso("Seu cartão de sala venceu"), "pode_iniciar barrou com aviso")
	limpa_avisos()
	msg_iniciar = ""
	net.iniciar_resp = "sem_rede"
	await toca_no("BtnGrande")
	checa(feitos("iniciar").size() == 1 and aviso("Sem conexão. Tente de novo") and aberta(), "iniciar sem rede: aviso e continua")
	limpa_avisos()

## sem voz (sem o voz.gd): MICROFONE e SOM apagados, sem botão de mutar
func t_sem_voz() -> void:
	print("--- sem voz")
	await abre(sala("2v2", "Sala do Marcos", false, "DZ-MARCOS", [["DZ-MARCOS", ""], ["DZ-CAIO", ""]],
		{"DZ-MARCOS": jg("Marcos", 2, 37, true), "DZ-CAIO": jg("CaioZika", 1, 8, false)}), "DZ-MARCOS", true, {"sem_voz": true})
	checa(estado_botao("BtnMic") == "INDISPONÍVEL" and estado_botao("BtnSom") == "INDISPONÍVEL", "MICROFONE e SOM indisponíveis")
	checa(no("Mudo", no("Vaga1_0")) == null, "sem botão de mutar")
	await toca_no("BtnSom")
	await _espera(0.2)
	checa(aviso("Atualize o aplicativo para usar a voz"), "aviso de atualizar (voz)")
	await foto("sem_voz")
	limpa_avisos()

## o voz.gd de verdade (carregado pela tela com load): botões, mutar, falando e soltar ao fechar
func t_voz_real() -> void:
	print("--- voz.gd de verdade")
	if not ResourceLoader.exists("res://scripts/voz.gd"):
		print("PULA voz.gd não existe")
		return
	await abre(sala("2v2", "Sala do Marcos", false, "DZ-MARCOS", [["DZ-MARCOS", ""], ["DZ-CAIO", ""]],
		{"DZ-MARCOS": jg("Marcos", 2, 37, true), "DZ-CAIO": jg("CaioZika", 1, 8, false)}), "DZ-MARCOS", true, {"voz_real": true})
	var v = esp.get("voz")
	checa(v is Node and is_instance_valid(v) and (v as Node).get_parent() == esp
		and String(((v as Node).get_script() as Script).resource_path) == "res://scripts/voz.gd", "voz.gd carregado e filho da tela")
	if not (v is Node and is_instance_valid(v)):
		return
	var pm := bool(v.call("pode_mic"))
	print("INFO voz.pode_mic() = %s" % pm)
	checa(estado_botao("BtnMic") == ("DESLIGADO" if pm else "INDISPONÍVEL"), "MICROFONE segue o pode_mic() (%s)" % estado_botao("BtnMic"))
	checa(estado_botao("BtnSom") == "LIGADO", "SOM ligado")
	await toca_no("BtnSom")
	await _espera(0.2)
	checa(not bool(v.get("som")) and estado_botao("BtnSom") == "DESLIGADO", "SOM desliga o voz.som")
	await toca_no("BtnSom")
	await _espera(0.2)
	checa(bool(v.get("som")), "SOM liga de novo")
	if not pm:
		await toca_no("BtnMic")
		await _espera(0.2)
		checa(aviso("Atualize o aplicativo para usar o microfone") and not bool(v.get("mic")), "sem microfone: aviso e mic desligado")
		limpa_avisos()
		await _espera(0.1)                   # o aviso some no fim do quadro (ele fica por cima da vaga)
	# mutar o outro jogador (voz.mudos é estático)
	await toca_no("Mudo", no("Vaga1_0"))
	await _espera(0.2)
	var mudos = v.get("mudos")
	checa(mudos is Dictionary and (mudos as Dictionary).has("DZ-CAIO"), "mutar põe em voz.mudos")
	await toca_no("Mudo", no("Vaga1_0"))
	await _espera(0.2)
	mudos = v.get("mudos")
	checa(mudos is Dictionary and not (mudos as Dictionary).has("DZ-CAIO"), "desmutar tira de voz.mudos")
	# o sinal falando do voz.gd acende o microfone da vaga
	for i in 4:
		v.emit_signal("falando", "DZ-CAIO", 0.8)
		await _espera(0.1)
	var fala = esp.get("_fala")
	checa(fala is Dictionary and (fala as Dictionary).has("DZ-CAIO"), "falando (voz.gd) chega na vaga")
	# fechar a tela solta a voz
	await toca_no("BtnSair")
	await _espera(0.3)
	await toca_no("BtnSim")
	await _espera(0.6)
	checa(not is_instance_valid(v), "voz.gd solto ao fechar a tela")
	limpa_avisos()

## a sala acaba: expulso, dono fechou, conexão perdida
func t_fechou() -> void:
	print("--- fechou")
	for m in [["expulso", "Você foi expulso da sala"], ["dono_saiu", "O dono fechou a sala"], ["sem_rede", "Conexão perdida"], ["fechada", "O dono fechou a sala"]]:
		await abre(sala("1v1", "Sala do Rafa", false, "DZ-RAFA", [["DZ-RAFA"], ["DZ-LEO"]],
			{"DZ-RAFA": jg("RafaTheKing", 4, 99, true), "DZ-LEO": jg("LeoHS", 3, 61, false)}), "DZ-LEO", false)
		net.fechou.emit(m[0])
		await _espera(0.4)
		checa(aviso(m[1]) and not aberta() and saguao_visivel(), "fechou(%s): aviso \"%s\" e volta ao saguão" % [m[0], m[1]])
		checa(feitos("sair").is_empty(), "fechou(%s): sem net.sair()" % m[0])
		limpa_avisos()
	# estado "fechada" sem o sinal
	await abre(sala("1v1", "Sala do Rafa", false, "DZ-RAFA", [["DZ-RAFA"], ["DZ-LEO"]],
		{"DZ-RAFA": jg("RafaTheKing", 4, 99, true), "DZ-LEO": jg("LeoHS", 3, 61, false)}), "DZ-LEO", false)
	net.sala["st"] = "fechada"
	net.mudou.emit()
	await _espera(0.4)
	checa(not aberta() and aviso("O dono fechou a sala"), "estado fechada: fecha com aviso")
	limpa_avisos()
	# a rede esqueceu a sala sem sinal (sair chamado por fora): fecha sozinha
	await abre(sala("1v1", "Sala do Rafa", false, "DZ-RAFA", [["DZ-RAFA"], ["DZ-LEO"]],
		{"DZ-RAFA": jg("RafaTheKing", 4, 99, true), "DZ-LEO": jg("LeoHS", 3, 61, false)}), "DZ-LEO", false)
	net.sala = {}
	await _espera(0.6)
	checa(aberta() and no("Vaga1_0") != null, "sala vazia: mantém a tela por um instante (sem piscar Conectando)")
	await _espera(3.0)
	checa(not aberta(), "sala vazia por 2,5 s: fecha")
	# a rede liberada por fora
	await abre(sala("1v1", "Sala do Rafa", false, "DZ-RAFA", [["DZ-RAFA"], ["DZ-LEO"]],
		{"DZ-RAFA": jg("RafaTheKing", 4, 99, true), "DZ-LEO": jg("LeoHS", 3, 61, false)}), "DZ-LEO", false)
	net.free()
	net = null
	await _espera(0.6)
	checa(not aberta() and aviso("Conexão perdida"), "rede liberada: Conexão perdida e fecha")
	limpa_avisos()

## dados ruins da rede: tipos trocados, chaves faltando, listas tortas (não pode dar erro)
func t_dados_ruins() -> void:
	print("--- dados ruins")
	var ruins := [
		{"id": 123, "nome": ["x"], "modo": "9v9", "priv": "1", "dono": null, "st": 5, "lados": "lixo", "j": [1, 2]},
		{"id": "ABC123", "nome": "Sala torta", "modo": "2v2", "dono": "DZ-A", "st": "espera",
			"lados": [["DZ-A", 5, null, "DZ-B"], "x"], "j": {"DZ-A": {"n": 7, "pic": "abc", "lv": -3, "pr": "true"}, "DZ-B": "lixo"}},
		{"id": "ABC123", "nome": "", "modo": "4v4", "dono": "DZ-A", "lados": [[], ["DZ-A", "DZ-A"]],
			"j": {"DZ-A": {"n": "", "pic": 99.0, "lv": 1e300, "mic": "sim"}}},
		{"id": "ABC123", "nome": "Nome gigante de sala que não cabe de jeito nenhum WWWWWWWWWW", "modo": "1v1", "priv": true,
			"dono": "DZ-W", "st": "espera", "lados": [["DZ-W"], ["DZ-X"]],
			"j": {"DZ-W": jg("WWWWWWWWWWWWWWWW", 3, 9999, true, true), "DZ-X": jg("MMMMMMMMMMMMMMMM", 5, 9999, true, true)}},
	]
	var i := 0
	for s in ruins:
		await abre(s, "DZ-A" if i < 3 else "DZ-X", i == 1, {"falantes": {"DZ-W": 1.0, "DZ-X": 0.5}})
		await _espera(0.3)
		checa(aberta() and no("BtnGrande") != null, "dados ruins %d: tela de pé" % i)
		if i == 3:
			dentro_da_tela()
			await foto("nomes_longos")
		# tocar em tudo não pode quebrar
		for n in ["Equipe0", "Equipe1", "Vaga0_0", "Vaga1_0", "BtnGrande", "BtnMic", "BtnSom", "Codigo"]:
			if no(n) != null:
				await toca(no(n).get_global_rect().get_center())
		await _espera(0.2)
		checa(aberta(), "dados ruins %d: tocar em tudo sem erro" % i)
		i += 1
	limpa_avisos()

## acabou de entrar (sem estado ainda): Conectando…; o dono recusou: aviso e fecha
func t_conectando() -> void:
	print("--- conectando")
	await abre({}, "DZ-LEO", false)
	checa(grande() == "AGUARDE", "sem estado: AGUARDE (%s)" % grande())
	await foto("conectando")
	net.entrou.emit(false, "senha")
	await _espera(0.4)
	checa(aviso("Senha errada") and not aberta(), "entrou(false, senha): aviso e fecha")
	limpa_avisos()
	# o estado chega: a sala aparece e a voz liga
	await abre({}, "DZ-LEO", false)
	checa(vz.feito.filter(func(f): return f[0] == "ligar").is_empty(), "voz só liga com a sala")
	net.sala = sala("1v1", "Sala do Rafa", false, "DZ-RAFA", [["DZ-RAFA"], ["DZ-LEO"]],
		{"DZ-RAFA": jg("RafaTheKing", 4, 99, true), "DZ-LEO": jg("LeoHS", 3, 61, false)})
	net.mudou.emit()
	await _espera(0.3)
	checa(nome_na_vaga(1, 0) == "LeoHS" and grande() == "PRONTO", "estado chegou: sala na tela")
	checa(vz.feito.filter(func(f): return f[0] == "ligar").size() == 1, "voz ligou uma vez")
