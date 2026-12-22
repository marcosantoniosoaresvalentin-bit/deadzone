extends SceneTree
## Testes e fotos das telas SALAS (scripts/salas_lista.gd) e CRIAR SALA (scripts/sala_criar.gd) com a rede, a sala
## de espera e o saguão FALSOS (tools/sala_net_falso.gd, sala_espera_falsa.gd, sala_saguao_falso.gd), com toques e
## teclas de verdade (push_input). Uso (uma vez em 1280x720 e outra em 1600x720):
##   xvfb-run -a -s "-screen 0 1280x720x24" $G --path . --rendering-driver opengl3 --resolution 1280x720 \
##     -s res://tools/sala_telas_teste.gd -- --perfil=teste_sala --no-net-check --lang=pt --saida=<pasta> --tag=1280
## No fim: "TESTES FIM erros=N" (sai com 0 se tudo deu certo).
const NF := preload("res://tools/sala_net_falso.gd")
const EF := preload("res://tools/sala_espera_falsa.gd")
const SC := preload("res://scripts/sala_criar.gd")
const LISTA := "res://scripts/salas_lista.gd"
const CRIAR := "res://scripts/sala_criar.gd"
const NET_F := "res://tools/sala_net_falso.gd"
const ESP_F := "res://tools/sala_espera_falsa.gd"

var out := "user://sala_telas/"
var tag := "1280"
var erros := 0
var lob: Node
var cartao := ""                 # --cartao=<png>: o ícone do Cartão Criar Sala (tools/icone_cartao.gd --tipo=sala)
var _cartao_tex: Texture2D       # (fica guardado: o cache só vale enquanto ele existe)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--saida="):
			out = a.substr(8).trim_suffix("/") + "/"
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--cartao="):
			cartao = a.substr(9)
		elif a.begins_with("--perfil=teste_"):
			DirAccess.remove_absolute("user://perfil_" + a.substr(9) + ".json")
			DirAccess.remove_absolute("user://conta_" + a.substr(9) + ".json")
	create_timer(420.0).timeout.connect(func():
		print("TESTE: tempo esgotado")
		quit(2))
	DirAccess.make_dir_recursive_absolute(out)
	Game.init()
	Game.settings.show_fps = false
	Game.profile["name"] = "Marcos"
	Game.profile["id"] = "DZ-TESTE1"
	_comeca()

func _comeca() -> void:
	while root.get_node_or_null("Conta") == null:
		await process_frame
	await process_frame
	lob = load("res://tools/sala_saguao_falso.gd").new()
	root.add_child(lob)
	await _wait(0.3)
	_testes_cartao()
	await _testes_lista()
	await _testes_criar()
	print("TESTES FIM erros=%d" % erros)
	quit(0 if erros == 0 else 1)

# ---------------- ajudas ----------------

func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await process_frame

func checa(ok: bool, txt: String) -> void:
	print(("OK   " if ok else "ERRO ") + txt)
	if not ok:
		erros += 1

func foto(nome: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out + tag + "_" + nome + ".png")
	print("FOTO ", out + tag + "_" + nome + ".png ", img.get_size())

func tocar(c) -> void:
	if not (c is Control) or not is_instance_valid(c):
		checa(false, "tocar: controle não existe")
		return
	await tocar_em((c as Control).get_global_rect().get_center())

func tocar_em(p: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	root.push_input(m, true)
	await process_frame
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = p
	e.global_position = p
	e.pressed = true
	root.push_input(e, true)
	await process_frame
	var e2 := InputEventMouseButton.new()
	e2.button_index = MOUSE_BUTTON_LEFT
	e2.position = p
	e2.global_position = p
	e2.pressed = false
	root.push_input(e2, true)
	await process_frame
	await process_frame

func _tecla(k: Key, uni := 0) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.unicode = uni
	e.pressed = true
	root.push_input(e, true)
	await process_frame
	var e2 := InputEventKey.new()
	e2.keycode = k
	e2.unicode = uni
	e2.pressed = false
	root.push_input(e2, true)
	await process_frame

func digitar(t: String) -> void:
	for ch in t:
		await _tecla(KEY_NONE, ch.unicode_at(0))
	await process_frame

func apagar(n: int) -> void:
	await _tecla(KEY_END)
	for i in n:
		await _tecla(KEY_BACKSPACE)

## o botão grande (sala_criar.botao) com esse texto
func _bt(no: Node, txt: String) -> Control:
	if not is_instance_valid(no):
		return null
	for n in no.find_children("*", "Panel", true, false):
		var l = n.get_node_or_null("L")
		if l is Label and (l as Label).text == txt and (n as Control).is_visible_in_tree():
			return n
	return null

## a linha da sala na lista (rola até ela aparecer)
func _linha(sl, id: String) -> Control:
	var i := 0
	for s in sl._salas:
		if String(s.id) == id:
			var r: Control = sl._lista.get_child(i)
			sl._scroll.ensure_control_visible(r)
			await process_frame
			await process_frame
			return r
		i += 1
	checa(false, "linha %s não está na lista" % id)
	return null

func _aviso(txt: String) -> bool:
	for c in root.get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer == 40 and not c.is_queued_for_deletion():
			for l in c.find_children("*", "Label", true, false):
				if (l as Label).text == txt:
					return true
	return false

func _limpa_avisos() -> void:
	for c in root.get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer == 40:
			c.queue_free()

## teclado do celular de mentira na foto (o computador não tem): a faixa de baixo com a altura dada
func _teclado_falso(kh: float) -> void:
	var old := root.get_node_or_null("TecladoFalso")
	if old:
		old.free()
	if kh <= 0.0:
		return
	var cl := CanvasLayer.new()
	cl.name = "TecladoFalso"
	cl.layer = 100
	root.add_child(cl)
	var vs := root.get_visible_rect().size
	var ws := Vector2(DisplayServer.window_get_size())
	var khv := kh * vs.y / maxf(1.0, ws.y)
	var r := ColorRect.new()
	r.color = Color(0.16, 0.17, 0.19)
	r.position = Vector2(0, vs.y - khv)
	r.size = Vector2(vs.x, khv)
	cl.add_child(r)
	var tw := (vs.x - 40.0) / 10.0
	for lin in 4:
		for col in 10:
			var k := ColorRect.new()
			k.color = Color(0.3, 0.31, 0.34)
			k.position = Vector2(20 + col * tw + 4, vs.y - khv + 14 + lin * (khv - 20) / 4.0)
			k.size = Vector2(tw - 8, (khv - 20) / 4.0 - 10)
			cl.add_child(k)

func _tela(caminho: String) -> Node:
	for n in root.find_children("*", "", true, false):
		var s = n.get_script()
		if s is Script and String((s as Script).resource_path) == caminho and not n.is_queued_for_deletion():
			return n
	return null

func _abrir_lista(lb: Node) -> Node:
	var sl = load(LISTA).new()
	sl.lobby = lb
	sl.net_path = NET_F
	sl.espera_path = ESP_F
	(lb if lb != null else root).add_child(sl)
	return sl

func _abrir_criar(lb: Node, ct := -1) -> Node:
	var sc = load(CRIAR).new()
	sc.lobby = lb
	sc.ct_ate = ct
	sc.net_path = NET_F
	sc.espera_path = ESP_F
	(lb if lb != null else root).add_child(sc)
	return sc

## fecha a espera falsa e a rede que ela recebeu; o saguão volta a aparecer
func _limpa_espera() -> void:
	var e = EF.ultima
	if is_instance_valid(e):
		if is_instance_valid(e.net):
			e.net.queue_free()
		e.queue_free()
	lob.ui.visible = true
	await _wait(0.15)

func _fechou(n) -> bool:
	return not is_instance_valid(n) or (n as Node).is_queued_for_deletion()

# ---------------- desenho do cartão ----------------

## sem as imagens cartao_sala_<língua>.png o cartao_sala.gd devolve o ícone genérico (.svg): as telas usam o do cartão
## de nome. Com --cartao=<png> a imagem gerada fica no lugar de res://assets/ui/cartao_sala_pt.png (só na memória,
## como se o arquivo existisse) e as fotos saem com o cartão de verdade.
func _testes_cartao() -> void:
	var p_sala := "res://assets/ui/cartao_sala_pt.png"
	if not ResourceLoader.exists(p_sala):
		var t0 := SC.icone_cartao()
		checa(t0 != null and t0.resource_path == SC.CARTAO_RESERVA, "cartão: sem a imagem do Cartão Criar Sala usa a do cartão de nome (%s)" % (t0.resource_path if t0 else "null"))
	if cartao != "" and FileAccess.file_exists(cartao):
		var img := Image.load_from_file(cartao)
		if img and not img.is_empty():
			img.generate_mipmaps()
			_cartao_tex = ImageTexture.create_from_image(img)
			_cartao_tex.take_over_path(p_sala)
		var t1 := SC.icone_cartao()
		checa(t1 != null and t1.resource_path == p_sala, "cartão: com a imagem do Cartão Criar Sala usa ela (%s)" % (t1.resource_path if t1 else "null"))

# ---------------- SALAS ----------------

func _testes_lista() -> void:
	NF.exemplo = "cheio"
	var sl = _abrir_lista(lob)
	await _wait(0.9)
	var net = NF.ultima
	checa(is_instance_valid(net) and net.get_parent() == lob, "lista: rede criada filha do saguão")
	checa(net.chamou("ouvir_lista") == 1, "lista: ouvir_lista chamado")
	checa(not lob.ui.visible, "lista: saguão escondido")
	checa(sl._lista.get_child_count() == 7, "lista: 7 salas (%d)" % sl._lista.get_child_count())
	var ids := []
	for s in sl._salas:
		ids.append(String(s.id))
	checa(ids == ["W6EF4G", "P4ZW8R", "K7Q2MX", "R3TY6U", "H2N9TQ", "B8VC3K", "M5XJ7D"], "lista: ordem (%s)" % str(ids))
	checa(sl._conta.text == "7 SALAS", "lista: contagem (%s)" % sl._conta.text)
	await foto("01_lista")
	# ao vivo: sala nova aparece, sala que sumiu sai
	var d: Dictionary = net.salas
	d["T9Y8U7"] = {"id": "T9Y8U7", "nome": "Nova", "modo": "1v1", "priv": false, "n": 1.0, "max": 2.0, "dono_n": "Bia",
		"st": "espera"}
	net.lista_mudou.emit()
	await process_frame
	checa(sl._lista.get_child_count() == 8, "lista: sala nova aparece na hora")
	d.erase("T9Y8U7")
	await _wait(1.2)
	checa(sl._lista.get_child_count() == 7, "lista: sala que fechou sai (leitura a cada 1 s)")
	# EM JOGO e CHEIA não entram
	await tocar(await _linha(sl, "M5XJ7D"))
	checa(_aviso("Partida já começou"), "lista: EM JOGO avisa 'Partida já começou'")
	checa(net.chamou("entrar") == 0, "lista: EM JOGO não pede para entrar")
	_limpa_avisos()
	await tocar(await _linha(sl, "B8VC3K"))
	checa(_aviso("Sala cheia"), "lista: CHEIA avisa 'Sala cheia'")
	checa(net.chamou("entrar") == 0, "lista: CHEIA não pede para entrar")
	_limpa_avisos()
	await _linha(sl, "M5XJ7D")              # o fim da lista: CHEIA e EM JOGO
	await foto("01b_lista_fim")
	# privada: a janelinha da senha
	await tocar(await _linha(sl, "P4ZW8R"))
	await _wait(0.45)
	checa(is_instance_valid(sl._jan), "lista: privada abre a janela da senha")
	checa(is_instance_valid(sl._jan_ed) and sl._jan_ed.has_focus(), "lista: campo da senha já com o foco")
	await foto("02_senha")
	await tocar(sl._jan_bt[1])
	checa(sl._jan_erro.text == "A senha tem de 4 a 8 números.", "lista: ENTRAR sem senha avisa (%s)" % sl._jan_erro.text)
	checa(net.chamou("entrar") == 0, "lista: senha vazia não pede para entrar")
	await digitar("12a34")
	checa(sl._jan_ed.text == "1234", "lista: só números na senha (%s)" % sl._jan_ed.text)
	await tocar(sl._jan_bt[1])
	checa(net.ultima_chamada("entrar") == ["entrar", "P4ZW8R", "1234"], "lista: entrar(P4ZW8R, 1234) (%s)" % str(net.ultima_chamada("entrar")))
	await _wait(0.25)
	checa(sl._jan_roda.visible and sl._jan_erro.text == "Entrando na sala…", "lista: esperando a resposta na janela")
	await _wait(0.7)
	checa(sl._jan_erro.text == "Senha errada", "lista: 'Senha errada' na janela (%s)" % sl._jan_erro.text)
	checa(is_instance_valid(sl._jan) and sl._jan_ed.text == "" and sl._jan_ed.has_focus(), "lista: janela continua, campo limpo com o foco")
	await foto("03_senha_errada")
	# teclado aberto: a janela sobe
	sl.teclado_teste = 340.0
	_teclado_falso(340.0)
	await _wait(0.7)
	checa(sl._jan_box.position.y < sl._jan_y0 - 20.0, "lista: janela sobe com o teclado (%.0f)" % sl._jan_box.position.y)
	await foto("04_senha_teclado")
	sl.teclado_teste = 0.0
	_teclado_falso(0.0)
	await digitar("4321")
	var ab0: int = EF.abertas
	await tocar(sl._jan_bt[1])
	await _wait(0.9)
	var esp = EF.ultima
	checa(EF.abertas == ab0 + 1 and is_instance_valid(esp), "lista: senha certa abre a sala de espera")
	if is_instance_valid(esp):
		checa(esp.net == net and esp.lobby == lob, "lista: espera com a mesma rede e o saguão")
		checa(esp.get_parent() == lob, "lista: espera filha do saguão")
		checa(esp.ao_comecar.is_valid() and esp.ao_comecar.get_method() == &"_sala_comecou", "lista: ao_comecar = saguão._sala_comecou")
		checa(esp.pode_pronto.is_valid() and esp.pode_iniciar.is_valid(), "lista: pode_pronto e pode_iniciar do saguão")
	checa(_fechou(sl), "lista: fechou ao entrar")
	checa(is_instance_valid(net) and net.get_parent() == lob, "lista: rede continua viva e filha do saguão")
	checa(net.chamou("parar_lista") >= 1, "lista: parou de ouvir a lista")
	checa(net.chamou("sair") == 0, "lista: não saiu da sala ao fechar a lista")
	checa(not lob.ui.visible, "lista: saguão continua escondido (a espera cuida)")
	await _limpa_espera()

	# sala pública: ENTRANDO NA SALA…
	sl = _abrir_lista(lob)
	await _wait(0.8)
	net = NF.ultima
	await tocar(await _linha(sl, "K7Q2MX"))
	await _wait(0.2)
	checa(is_instance_valid(sl._carreg), "lista: pública mostra ENTRANDO NA SALA")
	checa(net.ultima_chamada("entrar") == ["entrar", "K7Q2MX", ""], "lista: entrar(K7Q2MX, \"\")")
	await foto("05_entrando")
	await _wait(0.8)
	checa(_fechou(sl) and is_instance_valid(EF.ultima) and EF.ultima.net == net, "lista: pública entrou e abriu a espera")
	await _limpa_espera()

	# código: não existe (6 s sem resposta)
	sl = _abrir_lista(lob)
	await _wait(0.8)
	net = NF.ultima
	await tocar(sl._cod)
	await digitar("zz9-z99")
	checa(sl._cod.texto() == "ZZ9Z99", "código: maiúsculas e só letras e números (%s)" % sl._cod.texto())
	await tocar(sl._bt_cod)
	await _wait(0.4)
	checa(is_instance_valid(sl._carreg), "código: PROCURANDO A SALA")
	checa(net.ultima_chamada("entrar") == ["entrar", "ZZ9Z99", ""], "código: entrar(ZZ9Z99)")
	await foto("06_procurando_codigo")
	await _wait(5.9)
	checa(_aviso("Sala não encontrada"), "código: 6 s sem resposta, 'Sala não encontrada'")
	checa(net.chamou("sair") >= 1 and net.chamou("ouvir_lista") >= 2, "código: desistiu (sair) e voltou a ouvir a lista")
	checa(not is_instance_valid(sl._carreg), "código: tirou o PROCURANDO")
	await foto("07_nao_encontrada")
	_limpa_avisos()
	# código curto
	await tocar(sl._cod)
	await apagar(6)
	await digitar("ab")
	await tocar(sl._bt_cod)
	checa(sl._cod_dica.text == "O código tem 6 letras e números.", "código: curto avisa (%s)" % sl._cod_dica.text)
	await foto("08_codigo_curto")
	# código da sala privada escondida: pede a senha e entra
	await tocar(sl._cod)
	await apagar(6)
	await digitar("Q8Z3KD")
	await tocar(sl._bt_cod)
	await _wait(0.9)
	checa(is_instance_valid(sl._jan), "código: sala privada pede a senha")
	await digitar("2468")
	await tocar(sl._jan_bt[1])
	await _wait(0.9)
	checa(net.ultima_chamada("entrar") == ["entrar", "Q8Z3KD", "2468"], "código: entrar(Q8Z3KD, 2468)")
	checa(_fechou(sl) and EF.ultima.net == net, "código: entrou na sala do código")
	await _limpa_espera()

	# resposta atrasada (depois dos 6 s): não abre a espera e sai da sala
	NF.atraso_sala = {"H2N9TQ": 7.0}
	NF.resp_depois_de_sair = true
	sl = _abrir_lista(lob)
	await _wait(0.8)
	net = NF.ultima
	var ab1: int = EF.abertas
	await tocar(await _linha(sl, "H2N9TQ"))
	await _wait(6.3)
	checa(_aviso("Sala não encontrada"), "atrasada: aviso aos 6 s")
	var s1: int = net.chamou("sair")
	await _wait(1.2)
	checa(EF.abertas == ab1, "atrasada: ok depois dos 6 s não abre a espera")
	checa(net.chamou("sair") == s1 + 1, "atrasada: sai da sala quando o ok chega atrasado")
	checa(not _fechou(sl), "atrasada: lista continua aberta")
	NF.atraso_sala = {}
	NF.resp_depois_de_sair = false
	_limpa_avisos()
	# a sala fechou enquanto esperava
	await tocar(await _linha(sl, "R3TY6U"))
	await _wait(0.3)
	await digitar("2580")
	await tocar(sl._jan_bt[1])
	await _wait(0.1)
	net.fechou.emit("dono_saiu")
	await process_frame
	checa(_aviso("Essa sala foi fechada"), "fechou: 'Essa sala foi fechada'")
	checa(not is_instance_valid(sl._jan), "fechou: fechou a janela da senha")
	await _wait(0.8)
	checa(not _fechou(sl) and EF.abertas == ab1, "fechou: continua na lista")
	_limpa_avisos()
	# CANCELAR na janela
	await tocar(await _linha(sl, "P4ZW8R"))
	await _wait(0.3)
	await tocar(sl._jan_bt[0])
	await _wait(0.3)
	checa(not is_instance_valid(sl._jan), "janela: CANCELAR fecha")
	# CRIAR SALA sem o cartão: o saguão só avisa e a lista continua aberta
	lob.sem_cartao = true
	var c00: int = lob.criar_n
	await tocar(_bt(sl, "CRIAR SALA"))
	await _wait(0.3)
	checa(lob.criar_n == c00 + 1 and not _fechou(sl) and not _fechou(net), "lista: sem o cartão o saguão avisa e a lista fica aberta")
	checa(not lob.ui.visible, "lista: sem o cartão o saguão continua escondido")
	_limpa_avisos()
	lob.sem_cartao = false
	# CRIAR SALA: o saguão abre a tela CRIAR SALA
	var c0: int = lob.criar_n
	await tocar(_bt(sl, "CRIAR SALA"))
	await _wait(0.4)
	checa(lob.criar_n == c0 + 1 and is_instance_valid(lob.criar_tela), "lista: CRIAR SALA chama o _criar_sala do saguão")
	checa(_fechou(sl), "lista: fechou para abrir o CRIAR SALA")
	checa(_fechou(net), "lista: a rede da lista saiu junto")
	checa(not lob.ui.visible, "lista: CRIAR SALA por cima, saguão escondido")
	await tocar(_bt(lob.criar_tela, "VOLTAR"))
	await _wait(0.3)
	checa(_fechou(lob.criar_tela) and lob.ui.visible, "criar: VOLTAR fecha e mostra o saguão")

	# saguão sem _criar_sala: o aviso do cartão
	var sem := Node.new()
	root.add_child(sem)
	sl = _abrir_lista(sem)
	await _wait(0.6)
	net = NF.ultima
	checa(net.get_parent() == sem, "lista: rede filha do saguão dado")
	await tocar(_bt(sl, "CRIAR SALA"))
	checa(_aviso("Use o Cartão Criar Sala no Inventário"), "lista: sem _criar_sala avisa do cartão")
	checa(not _fechou(sl), "lista: continua aberta")
	_limpa_avisos()
	await tocar_em(Vector2(42, 37))         # voltar do cabeçalho
	await _wait(0.3)
	checa(_fechou(sl) and _fechou(net), "lista: voltar fecha e solta a rede")
	sem.queue_free()

	# lista vazia
	NF.exemplo = "vazio"
	sl = _abrir_lista(lob)
	await _wait(0.6)
	checa(sl._vazio.visible and sl._roda.visible and sl._conta.text == "", "vazia: 'Procurando salas…' (sem contagem)")
	await foto("09_procurando")
	await _wait(2.6)
	checa(sl._vazio_t.text == "Nenhuma sala aberta agora" and not sl._roda.visible, "vazia: 'Nenhuma sala aberta agora'")
	checa(sl._conta.text == "NENHUMA SALA", "vazia: contagem")
	await foto("10_lista_vazia")
	sl._voltar()
	await _wait(0.3)
	checa(lob.ui.visible and lob.refresh_n > 0, "lista: voltar mostra o saguão e atualiza")

	# dados ruins da rede: nada quebra
	NF.exemplo = "ruim"
	sl = _abrir_lista(lob)
	await _wait(1.2)
	net = NF.ultima
	checa(sl._lista.get_child_count() == 6, "ruins: 6 salas aproveitáveis (%d)" % sl._lista.get_child_count())
	await foto("11_dados_ruins")
	var entrou_ruim := 0
	for s in sl._salas.duplicate():
		var rid := String((s as Dictionary).get("id", "")) if s is Dictionary else ""
		await tocar(await _linha(sl, rid))
		await _wait(0.2)
		if is_instance_valid(sl) and is_instance_valid(sl._jan):
			await tocar(sl._jan_bt[0])
		await _wait(NF.atraso + 0.3)
		if _fechou(sl):
			# sala pública livre: entrou (a espera abriu com a rede da lista); volta para a lista
			entrou_ruim += 1
			checa(is_instance_valid(EF.ultima) and EF.ultima.net == net, "ruins: entrou na sala %s com a rede da lista" % rid)
			await _limpa_espera()
			sl = _abrir_lista(lob)
			await _wait(1.2)
			net = NF.ultima
	checa(entrou_ruim > 0, "ruins: tocar nas salas não quebra (%d entraram)" % entrou_ruim)
	net.salas = ["lixo"]
	net.lista_mudou.emit()
	await process_frame
	checa(sl._lista.get_child_count() == 0, "ruins: salas que não é Dictionary vira lista vazia")
	net.salas = null
	await _wait(1.1)
	_limpa_avisos()
	sl._voltar()
	await _wait(0.6)
	checa(lob.ui.visible, "ruins: fechou normal")

	# sem a rede (script que não existe): a lista mostra que não deu
	sl = load(LISTA).new()
	sl.lobby = lob
	sl.net_path = "res://nao_existe.gd"
	lob.add_child(sl)
	await _wait(0.5)
	checa(sl._vazio_t.text == "Não deu para buscar as salas agora" and sl._conta.text == "", "sem rede: avisa na lista (%s)" % sl._vazio_t.text)
	await tocar(sl._cod)
	await digitar("K7Q2MX")
	await tocar(sl._bt_cod)
	checa(_aviso("Não deu para entrar na sala. Confira a internet."), "sem rede: ENTRAR avisa")
	_limpa_avisos()
	sl._voltar()
	await _wait(0.3)

# ---------------- CRIAR SALA ----------------

func _testes_criar() -> void:
	NF.exemplo = "cheio"
	lob.ui.visible = true
	var r0: int = lob.refresh_n
	var sc = _abrir_criar(lob, 777)
	await _wait(0.6)
	checa(not lob.ui.visible, "criar: saguão escondido")
	checa(sc._nome.text == "Sala de Marcos", "criar: nome 'Sala de <jogador>' (%s)" % sc._nome.text)
	checa(sc._modo == "2v2" and not sc._priv, "criar: começa em 2 x 2 e PÚBLICA")
	checa(not sc._senha.editable, "criar: senha apagada na pública")
	await foto("20_criar_publica")
	# PRIVADA, senha (só números) e 4 x 4
	await tocar(sc._bt_tipo[1])
	await _wait(0.1)
	checa(sc._priv and sc._senha.editable and sc._senha.has_focus(), "criar: PRIVADA liga a senha com o foco")
	await digitar("25a80")
	checa(sc._senha.text == "2580", "criar: só números na senha (%s)" % sc._senha.text)
	await tocar(sc._cartoes["4v4"])
	checa(sc._modo == "4v4", "criar: 4 x 4 escolhido")
	await _wait(0.5)
	await foto("21_criar_privada")
	# erros: nome curto e senha curta
	var u0: int = NF.criadas
	await tocar(sc._nome)
	await apagar(30)
	await digitar("ab")
	checa(sc._nome_n.text == "2/20", "criar: contador do nome (%s)" % sc._nome_n.text)
	await tocar(sc._senha)
	await apagar(10)
	await digitar("12")
	await tocar(_bt(sc, "CRIAR SALA"))
	checa(sc._nome_dica.text == "O nome da sala precisa ter de 3 a 20 letras.", "criar: erro do nome (%s)" % sc._nome_dica.text)
	checa(sc._senha_dica.text == "A senha precisa ter de 4 a 8 números.", "criar: erro da senha (%s)" % sc._senha_dica.text)
	checa(_aviso("O nome da sala precisa ter de 3 a 20 letras."), "criar: aviso do que falta")
	checa(NF.criadas == u0, "criar: com erro não cria a rede")
	await _wait(0.3)
	await foto("22_criar_erro")
	_limpa_avisos()
	# senha vazia na privada
	await tocar(sc._nome)
	await apagar(30)
	await digitar("Sala Boa")
	await tocar(sc._senha)
	await apagar(10)
	await tocar(_bt(sc, "CRIAR SALA"))
	checa(sc._senha_dica.text == "Digite a senha da sala privada (4 a 8 números).", "criar: privada sem senha (%s)" % sc._senha_dica.text)
	_limpa_avisos()
	# palavrão (o filtro dos nomes) e sem achar palavrão juntando palavras
	await tocar(sc._nome)
	await apagar(30)
	await digitar("Sala da porra")
	await tocar(_bt(sc, "CRIAR SALA"))
	checa(sc._nome_dica.text == "Esse nome não é permitido. Escolha outro.", "criar: palavrão barrado (%s)" % sc._nome_dica.text)
	checa(not SC.nome_feio("Sala da Ana Zita") and SC.nome_feio("P0rra total"), "criar: filtro palavra por palavra")
	_limpa_avisos()
	# cria de verdade: privada 4 x 4 com senha
	await tocar(sc._nome)
	await apagar(30)
	await digitar("Só os  Brabos ")
	await tocar(sc._senha)
	await apagar(10)
	await digitar("4321")
	var ab0: int = EF.abertas
	await tocar(_bt(sc, "CRIAR SALA"))
	await _wait(0.3)
	var net = NF.ultima
	checa(NF.criadas == u0 + 1 and is_instance_valid(net), "criar: criou a rede da sala")
	if is_instance_valid(net):
		checa(net.ultima_chamada("criar") == ["criar", "Só os Brabos", "4v4", "4321"], "criar: criar(nome, 4v4, senha) (%s)" % str(net.ultima_chamada("criar")))
		checa(net.get_parent() == lob, "criar: rede filha do saguão")
		checa(int(net.get_meta("ct_ate", -9)) == 777, "criar: cartão escolhido na rede (meta ct_ate)")
	checa(EF.abertas == ab0 + 1 and EF.ultima.net == net and EF.ultima.lobby == lob, "criar: abriu a sala de espera com a rede")
	checa(EF.ultima.get_parent() == lob and EF.ultima.ao_comecar.is_valid(), "criar: espera no saguão com ao_comecar")
	checa(int(EF.ultima.ct_ate) == 777, "criar: ct_ate na espera")
	checa(_fechou(sc), "criar: fechou")
	checa(not lob.ui.visible and lob.refresh_n == r0, "criar: saguão continua escondido (a espera cuida)")
	await _limpa_espera()

	# pública com tudo padrão e sem saguão (raiz)
	sc = _abrir_criar(null)
	await _wait(0.5)
	await tocar(_bt(sc, "CRIAR SALA"))
	await _wait(0.3)
	net = NF.ultima
	checa(net.ultima_chamada("criar") == ["criar", "Sala de Marcos", "2v2", ""], "criar: pública padrão (%s)" % str(net.ultima_chamada("criar")))
	checa(net.get_parent() == root and EF.ultima.get_parent() == root and EF.ultima.lobby == null, "criar: sem saguão vai para a raiz")
	await _limpa_espera()

	# senha guardada ao voltar para PÚBLICA; tocar na senha passa para PRIVADA; 1 x 1
	sc = _abrir_criar(lob)
	await _wait(0.5)
	await tocar(sc._bt_tipo[1])
	await digitar("9999")
	await tocar(sc._bt_tipo[0])
	checa(sc._senha.text == "" and not sc._priv, "criar: PÚBLICA esconde a senha")
	await tocar(sc._senha)
	checa(sc._priv and sc._senha.text == "9999", "criar: tocar na senha volta para PRIVADA com a senha")
	await tocar(sc._cartoes["1v1"])
	checa(sc._modo == "1v1", "criar: 1 x 1")
	# teclado aberto: a tela sobe até a senha aparecer
	sc.teclado_teste = 340.0
	_teclado_falso(340.0)
	await tocar(sc._senha)
	await _wait(0.8)
	checa(sc._cont.position.y < -20.0, "criar: tela sobe com o teclado (%.0f)" % sc._cont.position.y)
	var fim: float = sc._senha_dica.get_global_rect().end.y
	var vs := root.get_visible_rect().size
	var khv := 340.0 * vs.y / float(DisplayServer.window_get_size().y)
	checa(fim <= vs.y - khv + 2.0, "criar: senha e o aviso dela acima do teclado (%.0f / %.0f)" % [fim, vs.y - khv])
	await foto("23_criar_teclado")
	sc.teclado_teste = 0.0
	_teclado_falso(0.0)
	await tocar_em(Vector2(vs.x * 0.5, 84))          # fundo: fecha o teclado
	await _wait(0.6)
	checa(sc._cont.position.y > -2.0, "criar: tocar no fundo solta o campo e a tela desce")
	# sem a rede da sala: avisa e continua
	sc.net_path = "res://nao_existe.gd"
	await tocar(_bt(sc, "CRIAR SALA"))
	checa(_aviso("Não deu para criar a sala agora. Tente de novo."), "criar: sem sala_net avisa")
	checa(not _fechou(sc), "criar: continua aberta")
	_limpa_avisos()
	# sem a sala de espera: desfaz a sala
	sc.net_path = NET_F
	sc.espera_path = "res://nao_existe.gd"
	var sai0 := NF.sairam
	await tocar(_bt(sc, "CRIAR SALA"))
	await _wait(0.2)
	net = NF.ultima
	checa(_aviso("Não deu para abrir a sala de espera. Tente de novo."), "criar: sem sala_espera avisa")
	checa(NF.sairam == sai0 + 1 and _fechou(net), "criar: sem espera sai e solta a rede")
	checa(not _fechou(sc) and not sc._ocupado, "criar: continua aberta para tentar de novo")
	_limpa_avisos()
	# VOLTAR
	var r1: int = lob.refresh_n
	await tocar(_bt(sc, "VOLTAR"))
	await _wait(0.3)
	checa(_fechou(sc) and lob.ui.visible and lob.refresh_n == r1 + 1, "criar: VOLTAR fecha, mostra e atualiza o saguão")
	# nome do jogador comprido: "Sala de ..." cortado em 20
	Game.profile["name"] = "UmNomeMuitoGrandeMesmo"
	checa(SC.nome_padrao().length() <= 20, "criar: nome padrão até 20 letras (%s)" % SC.nome_padrao())
	Game.profile["name"] = "Marcos"
	# conversões do que chega da rede
	checa(SC.num(3.0) == 3 and SC.num("7") == 7 and SC.num(null, 5) == 5 and SC.num(NAN, 2) == 2 and SC.num([], 1) == 1, "num()")
	checa(SC.txt(12) == "12" and SC.txt(null, "x") == "x" and SC.txt({}, "y") == "y", "txt()")
	checa(SC.sim(1.0) and SC.sim("true") and not SC.sim(null) and not SC.sim("x"), "sim()")
	# o desenho do cartão (cartao_sala.gd quando existir; senão o do cartão de nome)
	checa(SC.icone_cartao() != null, "criar: desenho do cartão carregado")
