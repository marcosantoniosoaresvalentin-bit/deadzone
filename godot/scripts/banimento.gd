## BANIMENTO (anti-trapaça): trapaça comprovada = conta e aparelho banidos na hora, para sempre.
##  - vem da vigia da partida (vigia_partida.gd: a prova é a assinatura do próprio aparelho) ou do anti-hack do
##    aparelho (guarda.gd: ferramenta de trapaça aberta ou instalada, APK alterado, espaço virtual, Xposed, memória
##    mexida, relógio acelerado; baixar.gd/boot.gd: arquivo do jogo trocado);
##  - fica guardado no aparelho em mais de um lugar (apagar um não tira) e no perfil, que vai para a nuvem (entrar
##    em outra conta neste celular leva o banimento junto; o perfil banido que volta da nuvem também vale);
##  - banido não joga: o aviso CONTA BANIDA aparece já na tela de carregamento (start.gd) e o jogo não entra (só dá
##    para fechar o jogo); se acontecer com o jogo aberto, aparece no saguão (a partida volta para ele);
##  - quem a vigia tirou da partida vira denúncia automática (guardada aqui; vai para a nuvem quando der);
##  - na nuvem (conta.gd, coleção bans): a conta e o aparelho ficam banidos lá também, então reinstalar o jogo,
##    apagar os dados ou entrar com outra conta não tira; só a equipe do jogo tira (perdão pelo app DZ Painel);
##  - a equipe também bane pelo app: por tempo (dias) ou para sempre, com a categoria, o motivo escrito e se dá para
##    contestar (o botão CONTESTAR manda a contestação para o suporte da equipe).
## Sem dado pessoal: ID do jogo, motivo, hora e um resumo do aparelho (sem o identificador dele).
extends RefCounted

const ARQS := ["user://.dzb", "user://lang_cache.bin"]
const DENUNCIAS := "user://denuncias_auto.json"
const MOTIVOS := {
	"dano": "dano de arma alterado",
	"arma": "arma que não existe no jogo",
	"cadencia": "cadência de tiro alterada",
	"vida": "vida alterada",
	"teleporte": "teleporte",
	"velocidade": "velocidade alterada",
	"dano_bot": "bots alterados",
	"ferramenta": "programa de trapaça aberto",
	"app": "aplicativo do jogo modificado",
	"virtual": "jogo aberto dentro de app de clonar ou espaço virtual",
	"gancho": "Xposed/LSPosed mexendo no jogo",
	"trapaca": "programa de trapaça instalado",
	"memoria": "memória do jogo alterada",
	"relogio": "velocidade do jogo alterada",
	"perfil": "arquivo do jogo alterado",
	"pacote": "arquivo do jogo alterado",
	"admin": "decisão da equipe do Deadzone",
}
## categoria do banimento feito pela equipe (app DZ Painel; a mesma lista está lá)
const CATEGORIAS := {
	"hack": "Trapaça (hack)",
	"abuso": "Comportamento abusivo",
	"nome": "Nome ofensivo",
	"golpe": "Golpe ou fraude",
	"avisos": "Excesso de advertências",
	"outro": "Outro motivo",
}
static var hora_dif := 0         # hora da nuvem - hora do celular (conta.gd): o banimento por tempo acaba na hora certa

static var _cache := {}          # banimento lido nesta abertura do jogo ({} = não banido)
static var _lido := false
static var on_banido: Callable   # aviso para a nuvem (conta.gd liga): (registro)
const PERDOES := 10              # quantos perdões o perfil lembra (perfil "perdao": selos dos banimentos perdoados)
## jogo bloqueado neste aparelho: só arquivo baixado estragado (baixar.gd, motivo "pacote"; não é banimento: um
## celular que desligou no meio da gravação não é trapaça) até fechar o jogo (na abertura ele é apagado e baixado
## de novo). {"m": motivo, "txt": aviso (traduzido na tela), "arg": o que entra no %s do aviso}; {} = livre
static var bloqueio := {}
static var _camada: CanvasLayer = null   # o aviso na tela (banido ou bloqueado)

## resumo do aparelho (não dá para voltar ao identificador)
static func aparelho() -> String:
	return ("dz-ap|" + OS.get_unique_id() + "|" + OS.get_model_name()).sha256_text().substr(0, 24)

static func _selo(r: Dictionary) -> String:
	return ("dz-ban|%s|%s|%d|%d|%s" % [String(r.get("m", "")), String(r.get("id", "")), int(r.get("t", 0)), int(r.get("ate", 0)),
		String(r.get("ap", ""))]).sha256_text().substr(0, 20)

static func _valido(r) -> bool:
	return r is Dictionary and String((r as Dictionary).get("m", "")) != "" and String((r as Dictionary).get("h", "")) == _selo(r)

## banido agora? {} = não; senão {m: motivo, t: quando, ate: até quando (0 = para sempre), id, ap}
static func ativo() -> Dictionary:
	if not _lido:
		_lido = true
		_cache = {}
		var achados := []
		for a in ARQS:
			if FileAccess.file_exists(a):
				var r = JSON.parse_string(FileAccess.get_file_as_string(a))
				if _valido(r):
					achados.append(r)
		var pr = Game.profile.get("ban")
		if _valido(pr) and not _perdoado(pr):
			achados.append(pr)
		for r in achados:
			if _cache.is_empty() or int((r as Dictionary).get("ate", 0)) == 0:
				_cache = (r as Dictionary).duplicate()
		if not _cache.is_empty():
			_guardar(_cache)                        # repõe onde foi apagado
	elif _cache.is_empty():
		var pr = Game.profile.get("ban")            # o perfil banido chegou da nuvem depois (entrou na conta)
		if _valido(pr) and not _perdoado(pr):
			_cache = (pr as Dictionary).duplicate()
			_guardar(_cache)
	if not _cache.is_empty() and int(_cache.get("ate", 0)) > 0 and agora() >= int(_cache.ate):
		limpar()                                    # banimento por tempo acabou
	return _cache

static func agora() -> int:
	return int(Time.get_unix_time_from_system()) + hora_dif

## hora para combinar a partida entre celulares (pareamento e começo da partida, em segundos com fração): a do
## celular, corrigida pela da internet só quando o relógio dele está errado de verdade (3 s ou mais). A diferença
## vem do cabeçalho de hora da nuvem (só segundos inteiros): nos relógios certos ela daria 0 ou -1 e atrapalharia
static func hora_partida() -> float:
	return Time.get_unix_time_from_system() + (float(hora_dif) if absi(hora_dif) >= 3 else 0.0)

static func _guardar(r: Dictionary) -> void:
	var txt := JSON.stringify(r)
	for a in ARQS:
		var f := FileAccess.open(a, FileAccess.WRITE)
		if f:
			f.store_string(txt)
			f.close()
	if not _valido(Game.profile.get("ban")) or String((Game.profile.ban as Dictionary).get("h", "")) != String(r.h):
		Game.profile["ban"] = r
		Game.save()

## este aparelho trapaceou: banido na hora (motivo: chave de MOTIVOS; detalhe: o que foi visto, para a equipe)
static func banir_eu(motivo: String, ate := 0, detalhe := "") -> void:
	var r := {"m": motivo, "id": String(Game.profile.get("id", "")), "t": int(Time.get_unix_time_from_system()), "ate": ate, "ap": aparelho()}
	r["h"] = _selo(r)
	if detalhe != "":
		r["x"] = detalhe.left(200)                   # fora do selo: só informação
	if not ativo().is_empty() and int(_cache.get("ate", 0)) == 0:
		return                                      # já banido para sempre
	_cache = r
	_lido = true
	_guardar(r)
	print("[anti-trapaça] banido: ", motivo)
	if on_banido.is_valid():
		on_banido.call(r)

## tira o banimento (a equipe do jogo decidiu na nuvem, ou acabou o tempo)
static func limpar() -> void:
	_cache = {}
	_lido = true
	for a in ARQS:
		if FileAccess.file_exists(a):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(a))
	if Game.profile.has("ban"):
		Game.profile.erase("ban")
		Game.save()

## banimento que a equipe perdoou (o perfil guarda o selo): o perfil antigo que ainda tem esse banimento não vale mais
static func _perdoado(r) -> bool:
	var l = Game.profile.get("perdao")
	return l is Array and (l as Array).has(String((r as Dictionary).get("h", "")))

## banido na nuvem (a conta, o e-mail ou este aparelho; pela trapaça em outro aparelho ou pela equipe): vale aqui
## também. d: o documento da nuvem (conta.gd _ban_campos: m, t, x, ate, cat, txt, rec; o perdão da equipe é
## conferido por ela)
static func de_nuvem(d: Dictionary) -> Dictionary:
	var m := String(d.get("m", ""))
	var r := {"m": m if MOTIVOS.has(m) else "admin", "id": String(Game.profile.get("id", "")), "t": int(d.get("t", 0)),
		"ate": maxi(0, int(d.get("ate", 0))), "ap": aparelho()}
	r["h"] = _selo(r)
	if String(d.get("x", "")) != "":
		r["x"] = String(d.x).left(200)
	if String(d.get("cat", "")) != "":                # fora do selo: só para mostrar
		r["cat"] = String(d.cat).left(20)
	if String(d.get("txt", "")) != "":
		r["txt"] = String(d.txt).left(500)
	if bool(d.get("rec", false)):
		r["rec"] = true
	var l = Game.profile.get("perdao")
	if l is Array and (l as Array).has(String(r.h)):
		(l as Array).erase(String(r.h))            # a nuvem manda: banido de novo
	_cache = r
	_lido = true
	_guardar(r)
	print("[anti-trapaça] banido pela nuvem: ", r.m)
	return r

## banimento feito pela equipe (app DZ Painel)
static func da_equipe(r: Dictionary) -> bool:
	return String(r.get("m", "")) == "admin"

## o banimento daqui é o mesmo da nuvem (hora, tempo, motivo, texto, contestar)?
static func igual(r: Dictionary, d: Dictionary) -> bool:
	return int(r.get("t", 0)) == int(d.get("t", 0)) and int(r.get("ate", 0)) == maxi(0, int(d.get("ate", 0))) \
		and String(r.get("cat", "")) == String(d.get("cat", "")) and String(r.get("txt", "")) == String(d.get("txt", "")) \
		and bool(r.get("rec", false)) == bool(d.get("rec", false))

## a equipe tirou o banimento (perdão na nuvem): o aparelho volta a jogar. O selo fica no perfil (um perfil antigo da
## nuvem que ainda tem o banimento não bane de novo); o aviso some
static func perdoar() -> void:
	var selos := []
	if not _cache.is_empty():
		selos.append(String(_cache.get("h", "")))
	if _valido(Game.profile.get("ban")):
		selos.append(String(Game.profile.ban.get("h", "")))
	for a in ARQS:
		if FileAccess.file_exists(a):
			var r = JSON.parse_string(FileAccess.get_file_as_string(a))
			if _valido(r):
				selos.append(String(r.h))
	var l = Game.profile.get("perdao")
	if not (l is Array):
		l = []
	for h in selos:
		if h != "" and not (l as Array).has(h):
			(l as Array).append(h)
	while (l as Array).size() > PERDOES:
		(l as Array).pop_front()
	Game.profile["perdao"] = l
	print("[anti-trapaça] banimento perdoado pela equipe")
	limpar()
	Game.save()                                     # o perfil com o perdão e sem o banimento (vai para a nuvem)
	fechar_tela()

## tira o aviso CONTA BANIDA da tela (perdoado)
static func fechar_tela() -> void:
	if _camada_viva() and String(_camada.name) == "ContaBanida":
		_camada.queue_free()
	if _camada != null and not _camada_viva():
		_camada = null

## quem a vigia tirou da partida: denúncia automática (com as provas assinadas, se houver)
static func denuncia_auto(pid: String, motivo: String, provas: Array, partida: String) -> void:
	var l = JSON.parse_string(FileAccess.get_file_as_string(DENUNCIAS)) if FileAccess.file_exists(DENUNCIAS) else []
	if not (l is Array):
		l = []
	(l as Array).append({"t": int(Time.get_unix_time_from_system()), "id": pid, "m": motivo, "partida": partida,
		"por": String(Game.profile.get("id", "")), "pv": provas.slice(0, 6)})
	while (l as Array).size() > 30:
		(l as Array).pop_front()
	var f := FileAccess.open(DENUNCIAS, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(l))
		f.close()

## denúncia que o jogador fez (espectador, botão Denunciar): vai para a equipe junto com as automáticas (m "jogador",
## o motivo escolhido nas provas)
static func denuncia_jogador(pid: String, motivo: String, partida: String) -> void:
	denuncia_auto(pid, "jogador", [{"motivo": motivo.left(60)}], partida)

static func texto_motivo(m: String) -> String:
	return Game.t(String(MOTIVOS.get(m, "trapaça")))

## jogo bloqueado (baixar.gd: arquivo baixado estragado): o aviso aparece no saguão e só sai fechando o jogo
static func bloquear(m: String, txt: String, arg := "") -> void:
	if not bloqueio.is_empty():
		return
	bloqueio = {"m": m, "txt": txt, "arg": arg}

static func _camada_viva() -> bool:
	return _camada != null and is_instance_valid(_camada) and not _camada.is_queued_for_deletion()

## aviso por cima de tudo: CONTA BANIDA ou JOGO BLOQUEADO (os dois: só fechar o jogo).
## Devolve a camada (null = pode jogar)
static func tela(host: Node) -> CanvasLayer:
	var r := ativo()
	if r.is_empty():
		if bloqueio.is_empty():
			return null
		if _camada_viva():
			return _camada
		return _tela_bloqueio(host)
	if _camada_viva():
		if String(_camada.name) == "ContaBanida":
			return _camada
		_camada.queue_free()                         # estava bloqueado e agora foi banido
	var layer := CanvasLayer.new()
	layer.name = "ContaBanida"
	layer.layer = 90
	_camada = layer
	host.get_tree().root.add_child.call_deferred(layer)   # pode ser chamado no meio do _ready de uma cena
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.96)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var vp := host.get_viewport().get_visible_rect().size
	var w := minf(720.0, vp.x - 60.0)
	var h := 330.0
	var box := DZUI.panel(dim, Vector2((vp.x - w) / 2.0, (vp.y - h) / 2.0), Vector2(w, h), Color(0.09, 0.05, 0.05, 0.98), 10, Color(0.95, 0.25, 0.2, 0.8))
	var t := DZUI.label(box, Game.tu("Conta banida"), Vector2(0, 22), 40, Color(1, 0.33, 0.28), true)
	t.size.x = w
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var quando := Time.get_datetime_dict_from_unix_time(int(r.get("t", 0)))
	var linhas := []
	var equipe := da_equipe(r)
	if equipe:
		linhas.append(Game.t("Motivo: %s.") % Game.t(String(CATEGORIAS.get(String(r.get("cat", "")), "decisão da equipe do Deadzone"))))
	else:
		linhas.append(Game.t("Trapaça detectada: %s.") % texto_motivo(String(r.m)))
	linhas.append(Game.t("Data: %02d/%02d/%d") % [int(quando.day), int(quando.month), int(quando.year)])
	if int(r.get("ate", 0)) > 0:
		var ate := Time.get_datetime_dict_from_unix_time(int(r.ate))
		var dias := maxi(1, ceili((int(r.ate) - agora()) / 86400.0))
		linhas.append(Game.t("Banida até %02d/%02d/%d.") % [int(ate.day), int(ate.month), int(ate.year)] + " " +
			(Game.t("Falta 1 dia.") if dias == 1 else Game.t("Faltam %d dias.") % dias))
	elif equipe:
		linhas.append(Game.t("Banimento permanente."))
	else:
		linhas.append(Game.t("Esta conta não pode mais jogar o Deadzone."))
	var rec := bool(r.get("rec", false))
	if rec:
		linhas.append(Game.t("Se você acha que foi um engano, toque em CONTESTAR."))
	elif equipe:
		linhas.append(Game.t("Este banimento é definitivo: não dá para contestar."))
	var txt := String(r.get("txt", ""))
	# conta com login: as respostas da equipe (suporte e contestação) chegam aqui, já que banido não entra no saguão
	var C = host.get_tree().root.get_node_or_null("Conta")
	var correio: bool = C != null and C.registrado()
	h = 330.0 + (96.0 if txt != "" else 0.0) + (30.0 if rec or equipe else 0.0) + (FAIXA_H + 14.0 if correio else 0.0)
	box.size.y = h
	box.position.y = (vp.y - h) / 2.0
	var y := 92.0
	if txt != "":
		# o que a equipe escreveu (já vem na língua do jogador: não passa pela tradução do jogo)
		var q := DZUI.panel(box, Vector2(30, y), Vector2(w - 60, 84), Color(1, 1, 1, 0.05), 6, Color(1, 1, 1, 0.12))
		var ql := Label.new()
		ql.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		ql.text = "\u201c" + txt + "\u201d"
		ql.position = Vector2(14, 8)
		ql.size = Vector2(w - 88, 68)
		ql.add_theme_font_size_override("font_size", 18)
		ql.add_theme_color_override("font_color", Color(1, 0.86, 0.78))
		ql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ql.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ql.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q.add_child(ql)
		y += 96.0
	var b := DZUI.label(box, "\n".join(linhas), Vector2(30, y), 21, Color(0.92, 0.92, 0.92))
	b.size = Vector2(w - 60, h - y - 92 - (FAIXA_H + 14.0 if correio else 0.0))
	if correio:
		_faixa_correio(layer, box, Vector2(30, h - 92 - FAIXA_H), w - 60, C)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bw := 260.0
	var bx := (w - bw) / 2.0
	if rec:
		bx = w / 2.0 + 10.0
		var bc := DZUI.panel(box, Vector2(w / 2.0 - 10.0 - bw, h - 78), Vector2(bw, 54), Color(0.16, 0.17, 0.2), 8, Color(1, 0.8, 0.5, 0.6))
		var bcl := DZUI.label(bc, Game.tu("Contestar"), Vector2(0, 9), 24, Color(1, 0.86, 0.6), true)
		bcl.size.x = bw
		bcl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DZUI.hit(bc, func(): _contestar(host, layer), "abrir")
	var bt := DZUI.panel(box, Vector2(bx, h - 78), Vector2(bw, 54), Color(0.75, 0.16, 0.13), 8, Color(1, 1, 1, 0.25))
	var bl := DZUI.label(bt, Game.tu("Sair do jogo"), Vector2(0, 9), 24, Color.WHITE, true)
	bl.size.x = bw
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bt, func(): host.get_tree().quit(), "fechar")
	return layer

const FAIXA_H := 58.0

## MENSAGENS DA EQUIPE na tela CONTA BANIDA (conta com login): a resposta do suporte e da contestação, as advertências
## e os recados da equipe chegam aqui, porque banido não entra no saguão. Mostra a cartinha mais nova (as não abertas
## primeiro) e quantas ainda não foram abertas; o toque abre as cartinhas (presentes_screen.gd no modo "cartas", por
## cima do aviso). O correio da nuvem (conta.gd correio_checar) é olhado na hora e a cada minuto com o aviso na tela
static func _faixa_correio(layer: CanvasLayer, box: Control, pos: Vector2, fw: float, C) -> void:
	var PR = load("res://scripts/presentes.gd")
	var azul := Color(0.38, 0.64, 1.0)
	var f := DZUI.panel(box, pos, Vector2(fw, FAIXA_H), Color(0.05, 0.08, 0.14, 0.96), 8, Color(azul.r, azul.g, azul.b, 0.45))
	f.name = "Correio"
	var disco := DZUI.panel(f, Vector2(10, 9), Vector2(40, 40), Color(0.08, 0.14, 0.27), 20, Color(azul.r, azul.g, azul.b, 0.75))
	DZUI.icon(disco, "mail", Vector2(9, 9), 22, azul.lightened(0.35))
	var lw := fw - 62.0 - 214.0
	var tl := DZUI.label(f, "", Vector2(62, 6), 18, Color.WHITE, false, true)
	tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.size = Vector2(lw, 24)
	var sl := DZUI.label(f, "", Vector2(62, 31), 15, Color(0.66, 0.72, 0.82))
	sl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sl.clip_text = true
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sl.size = Vector2(lw, 20)
	var nv := DZUI.panel(f, Vector2(fw - 206, 17), Vector2(90, 24), Color(0.9, 0.16, 0.16), 12, Color(1, 0.6, 0.6, 0.8))
	var nl := DZUI.label(nv, "", Vector2.ZERO, 13, Color.WHITE, false, true)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nl.size = nv.size
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var lr := DZUI.panel(f, Vector2(fw - 106, 10), Vector2(94, 38), azul.darkened(0.35), 19, Color(1, 1, 1, 0.3))
	var ll := DZUI.label(lr, Game.tu("Ler"), Vector2.ZERO, 18, Color.WHITE, true)
	ll.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	ll.size = lr.size
	ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ll.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(ll, 86)
	var por := func():
		if not is_instance_valid(f):
			return
		var L: Array = PR.cartas_ordenadas()
		var n: int = PR.cartas_novas()
		if L.is_empty():
			tl.text = Game.t("MENSAGENS DA EQUIPE")
			sl.text = Game.t("As respostas da equipe aparecem aqui.")
		else:
			tl.text = PR.eq_titulo(L[0])
			sl.text = PR.eq_resumo(L[0])
		nv.visible = n > 0
		nl.text = (Game.t("%d NOVA") if n == 1 else Game.t("%d NOVAS")) % n
		DZUI.cabe(nl, 84)
		var sb := f.get_theme_stylebox("panel") as StyleBoxFlat
		if sb:
			sb.border_color = Color(azul.r, azul.g, azul.b, 0.95 if n > 0 else 0.45)
	por.call()
	DZUI.hit(f, func():
		var ps: CanvasLayer = load("res://scripts/presentes_screen.gd").new()
		ps.modo = "cartas"
		ps.camada = 95
		ps.ao_fechar = por
		f.get_tree().root.add_child(ps), "abrir")
	if C.has_signal("correio_novo"):
		C.correio_novo.connect(por)
		layer.tree_exiting.connect(func():
			if C.correio_novo.is_connected(por):
				C.correio_novo.disconnect(por))
	var tm := Timer.new()
	tm.wait_time = 60.0
	tm.autostart = true
	tm.timeout.connect(func(): C.correio_checar())
	layer.add_child(tm)
	C.correio_checar.call_deferred()

## CONTESTAR: a pessoa escreve por que acha que foi um engano e a contestação vai para o suporte da equipe (conta.gd
## suporte_enviar, tipo "recurso"; uma mensagem por semana). Sem conta neste celular: abre o Fale conosco do site
static func _contestar(host: Node, layer: CanvasLayer) -> void:
	var C = host.get_tree().root.get_node_or_null("Conta")
	if C == null or not C.registrado():
		OS.shell_open(String(load("res://scripts/conta.gd").SITE) + "contato.html")
		return
	var vp := host.get_viewport().get_visible_rect().size
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var w := minf(720.0, vp.x - 60.0)
	var h := 360.0
	var box := DZUI.panel(dim, Vector2((vp.x - w) / 2.0, maxf(16.0, (vp.y - h) / 2.0 - 60.0)), Vector2(w, h), Color(0.08, 0.08, 0.1, 0.99), 10, Color(1, 0.8, 0.5, 0.7))
	var t := DZUI.label(box, Game.tu("Contestar banimento"), Vector2(0, 16), 30, Color(1, 0.86, 0.6), true)
	t.size.x = w
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := DZUI.label(box, "Conte para a equipe por que você acha que foi um engano. A resposta aparece aqui e no seu e-mail.", Vector2(30, 62), 17, Color(0.85, 0.85, 0.88))
	info.size = Vector2(w - 60, 44)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ed := TextEdit.new()
	ed.position = Vector2(30, 112)
	ed.size = Vector2(w - 60, 150)
	ed.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	ed.placeholder_text = "Escreva aqui…"
	ed.add_theme_font_size_override("font_size", 19)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.45)
	sb.border_color = Color(1, 1, 1, 0.2)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	ed.add_theme_stylebox_override("normal", sb)
	ed.add_theme_stylebox_override("focus", sb)
	box.add_child(ed)
	var msg := DZUI.label(box, "", Vector2(30, 268), 16, Color(1, 0.6, 0.5))
	msg.size = Vector2(w - 60, 22)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bw := 220.0
	var bv := DZUI.panel(box, Vector2(w / 2.0 - 10.0 - bw, h - 70), Vector2(bw, 50), Color(0.16, 0.17, 0.2), 8, Color(1, 1, 1, 0.25))
	var bvl := DZUI.label(bv, Game.tu("Voltar"), Vector2(0, 8), 22, Color.WHITE, true)
	bvl.size.x = bw
	bvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bv, func(): dim.queue_free(), "fechar")
	var be := DZUI.panel(box, Vector2(w / 2.0 + 10.0, h - 70), Vector2(bw, 50), Color(0.75, 0.16, 0.13), 8, Color(1, 1, 1, 0.25))
	var bel := DZUI.label(be, Game.tu("Enviar"), Vector2(0, 8), 22, Color.WHITE, true)
	bel.size.x = bw
	bel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var estado := {"indo": false}
	DZUI.hit(be, func():
		if estado.indo:
			return
		if ed.text.strip_edges().length() < 5:
			msg.text = Game.t("Escreva a sua mensagem.")
			return
		estado.indo = true
		msg.add_theme_color_override("font_color", Color(0.85, 0.85, 0.88))
		msg.text = Game.t("Enviando…")
		var e: String = await C.suporte_enviar(ed.text, "recurso")
		estado.indo = false
		if not is_instance_valid(msg):
			return
		if e == "":
			info.text = Game.t("Contestação enviada! A equipe vai analisar e a resposta aparece aqui e no seu e-mail.")
			ed.editable = false
			msg.text = ""
			be.visible = false
			bv.position.x = (w - bw) / 2.0
		else:
			msg.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
			msg.text = Game.t(e), "confirmar")

static func _tela_bloqueio(host: Node) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "JogoBloqueado"
	layer.layer = 90
	_camada = layer
	host.get_tree().root.add_child.call_deferred(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var vp := host.get_viewport().get_visible_rect().size
	var w := minf(720.0, vp.x - 60.0)
	var h := 330.0
	var box := DZUI.panel(dim, Vector2((vp.x - w) / 2.0, (vp.y - h) / 2.0), Vector2(w, h), Color(0.08, 0.07, 0.05, 0.98), 10, Color(0.95, 0.7, 0.2, 0.8))
	var t := DZUI.label(box, Game.tu("Jogo bloqueado"), Vector2(0, 22), 40, Color(1, 0.78, 0.3), true)
	t.size.x = w
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var txt := Game.t(String(bloqueio.get("txt", "")))
	if txt.contains("%s"):
		txt = txt % String(bloqueio.get("arg", ""))
	var b := DZUI.label(box, txt, Vector2(30, 96), 22, Color(0.92, 0.92, 0.92))
	b.size = Vector2(w - 60, 140)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# arquivo estragado: só fechando o jogo (na abertura ele é apagado e baixado de novo)
	var bw := 260.0
	var bx := DZUI.panel(box, Vector2((w - bw) / 2.0, h - 78), Vector2(bw, 54), Color(0.75, 0.16, 0.13), 8, Color(1, 1, 1, 0.25))
	var bxl := DZUI.label(bx, Game.tu("Sair do jogo"), Vector2(0, 9), 24, Color.WHITE, true)
	bxl.size.x = bw
	bxl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(bx, func(): host.get_tree().quit(), "fechar")
	return layer
