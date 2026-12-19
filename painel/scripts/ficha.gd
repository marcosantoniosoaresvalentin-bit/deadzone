## FICHA DO JOGADOR: foto, nome, ID, patente, Moedas DZ e dinheiro, conta (e-mail, língua, último acesso), partidas,
## coleção, advertências, banimentos e as cartas que ainda vão chegar. Ações: BANIR / PERDOAR, ADVERTIR, MOEDAS,
## MENSAGEM e E-MAIL.
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const JG = preload("res://scripts/jogo.gd")
const DLG = preload("res://scripts/dialogo.gd")

var titulo := "FICHA DO JOGADOR"
var aba := "jogadores"
var info := ""

var sh: Node
var N: Node
var uid := ""
var gid := ""                    # o ID, quando já se sabe (adianta a leitura)
var perfil0 := {}                # o perfil que a busca já trouxe (só na primeira carga)
var j := {}
var corpo: Control
var _ocupado := false


func montar(painel: Node, d: Dictionary) -> void:
	sh = painel
	N = painel.N
	uid = String(d.get("uid", ""))
	gid = String(d.get("id", ""))
	if d.get("perfil") is Dictionary:
		perfil0 = d.perfil
	if d.has("aba"):
		aba = String(d.aba)
	atualizar()


func atualizar() -> void:
	if is_instance_valid(corpo):
		corpo.queue_free()
	corpo = Control.new()
	corpo.size = size
	corpo.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(corpo)
	var esp := UI.rotulo(corpo, "Carregando o jogador...", Vector2(0, size.y * 0.42), 18, UI.TEXTO2, 500, size.x,
		HORIZONTAL_ALIGNMENT_CENTER)
	var p0 := perfil0
	perfil0 = {}                 # atualizar depois (ação feita) lê tudo de novo
	var r: Dictionary = await JG.carregar(uid, String(j.get("id", gid)), p0)
	if not is_instance_valid(esp):
		return
	if r.has("erro"):
		esp.text = String(r.erro)
		esp.add_theme_color_override("font_color", UI.VERMELHO_CLARO)
		UI.botao(corpo, "TENTAR DE NOVO", Vector2(size.x * 0.5 - 110, size.y * 0.42 + 50), Vector2(220, 52), atualizar,
			"escuro", "atualizar")
		return
	esp.queue_free()
	j = r
	info = "%s  ·  visto %s" % [String(j.id), UI.ha(int(j.visto), N.agora())]
	_montar()
	sh.barra()


func ao_voltar() -> void:
	pass


# ================= montagem =================
func _montar() -> void:
	var P: Dictionary = j.perfil
	var agora: int = N.agora()
	var ban := JG.ban_atual(j)
	var av: Dictionary = j.get("avisos", {})
	var n_av := int(av.get("n", 0))
	# ---------- coluna da esquerda ----------
	var lw := 300.0
	var e := MOLD.nova(corpo, Vector2.ZERO, Vector2(lw, size.y), {"corte": 16.0, "brilho": 0.5,
		"cor_cima": Color("17181d"), "cor_baixo": Color("0e0f12")})
	var fm := MOLD.nova(e, Vector2(18, 18), Vector2(100, 100), {"corte": 12.0, "cor_borda": UI.VERMELHO,
		"cor_cima": Color("0d0e11"), "cor_baixo": Color("0d0e11")})
	var foto := UI.imagem(fm, JG.foto(int(P.get("pic", 0))), Vector2(5, 5), Vector2(90, 90))
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	foto.clip_contents = true
	var nl := UI.rotulo(e, String(j.nome), Vector2(132, 16), 27, UI.TEXTO, "titulo")
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(nl, lw - 132 - 14, 15)
	UI.rotulo(e, String(j.id) if String(j.id) != "" else "sem ID", Vector2(132, 56), 16, UI.TEXTO2, 600)
	UI.botao_icone(e, "copy", Vector2(lw - 50, 50), 34, func():
		DisplayServer.clipboard_set(String(j.id))
		sh.aviso("ID copiado: " + String(j.id)), UI.TEXTO3, false)
	# situação
	var sit := "ATIVO"
	var cor_sit := UI.VERDE
	if not ban.is_empty():
		var ate := int(ban.get("ate", 0))
		sit = "BANIDO PARA SEMPRE" if ate <= 0 else "BANIDO ATÉ " + UI.data(ate)
		cor_sit = UI.VERMELHO_CLARO
	elif n_av > 0:
		sit = "ADVERTIDO %d/%d" % [n_av, JG.AVISOS_MAX]
		cor_sit = UI.AMARELO
	_selo(e, sit, Vector2(132, 86), cor_sit, lw - 132 - 14)
	# patente da temporada e nível
	var pts := int(P.get("rank_pts", 0))
	var lvt := JG.nivel_temp(pts)
	var pi := TextureRect.new()
	pi.texture = JG.icone_patente(lvt)
	pi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pi.position = Vector2(18, 134)
	pi.size = Vector2(58, 58)
	pi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.add_child(pi)
	UI.rotulo(e, JG.patente(lvt).to_upper(), Vector2(86, 138), 19, JG.cor_patente(lvt), "titulo")
	UI.rotulo(e, "%s pontos na temporada" % UI.num(pts), Vector2(86, 166), 14, UI.TEXTO3, 500)
	UI.rotulo(e, "Nível da conta: %d" % int(P.get("level", 1)), Vector2(18, 202), 15, UI.TEXTO2, 600)
	# moedas
	UI.imagem(e, "res://assets/arte/moeda_dz.png", Vector2(16, 230), Vector2(30, 30))
	var dzl := UI.rotulo(e, UI.num(int(P.get("dz", 0))), Vector2(50, 230), 22, UI.TEXTO, "titulo")
	UI.caber(dzl, 96, 13)
	UI.imagem(e, "res://assets/arte/dinheiro.png", Vector2(152, 230), Vector2(30, 30))
	var dil := UI.rotulo(e, UI.num(int(P.get("coins", 0))), Vector2(186, 230), 22, UI.TEXTO, "titulo")
	UI.caber(dil, lw - 186 - 12, 13)
	UI.retangulo(e, Vector2(18, 276), Vector2(lw - 36, 1), UI.BORDA)
	# ações
	var bw := (lw - 36 - 10) * 0.5
	var y := 290.0
	if ban.is_empty():
		UI.botao(e, "BANIR", Vector2(18, y), Vector2(bw, 50), _banir, "perigo", "banir", 16)
	else:
		UI.botao(e, "PERDOAR", Vector2(18, y), Vector2(bw, 50), _perdoar, "verde", "perdoar", 16)
	UI.botao(e, "ADVERTIR", Vector2(28 + bw, y), Vector2(bw, 50), _advertir, "escuro", "aviso", 16)
	y += 60.0
	UI.botao(e, "MOEDAS", Vector2(18, y), Vector2(bw, 50), _moedas, "escuro", "coin", 16)
	UI.botao(e, "MENSAGEM", Vector2(28 + bw, y), Vector2(bw, 50), _mensagem, "escuro", "mail", 16)
	y += 60.0
	var em_b := UI.botao(e, "E-MAIL", Vector2(18, y), Vector2(bw, 50), func(): _email(String(j.email), String(j.lang)),
		"escuro", "send", 16)
	em_b.disabled = String(j.email) == ""
	UI.botao(e, "ATUALIZAR", Vector2(28 + bw, y), Vector2(bw, 50), atualizar, "escuro", "atualizar", 16)
	# ---------- direita: tudo do jogador ----------
	var rx := lw + 16.0
	var rw := size.x - rx
	var rol := UI.rolagem(corpo, Vector2(rx, 0), Vector2(rw, size.y))
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = rw - 12
	col.add_theme_constant_override("separation", 12)
	rol.add_child(col)
	# conta
	var visto := int(j.visto)
	_secao(col, "CONTA", "user", [
		["E-mail", String(j.email) if String(j.email) != "" else "—"],
		["Idioma do jogo", JG.lingua(String(j.lang))],
		["Último acesso", (UI.data_hora(visto) + "  (" + UI.ha(visto, agora) + ")") if visto > 0 else "—"],
		["Conta criada", UI.data(int(j.criado))],
		["Salvo na nuvem", UI.ha(int(j.salvo), agora)],
		["Aparelho", (String(j.ap).left(12) + "…") if String(j.ap) != "" else "—"],
	])
	# partidas
	var mt := int(P.get("matches", 0))
	var wi := int(P.get("wins", 0))
	_secao(col, "PARTIDAS", "trophy", [
		["Partidas", UI.num(mt)],
		["Vitórias", UI.num(wi) + ("  (%d%%)" % roundi(wi * 100.0 / mt) if mt > 0 else "")],
		["Abates", UI.num(int(P.get("kills", 0)))],
		["Abates por partida", ("%.1f" % (float(P.get("kills", 0)) / mt)) if mt > 0 else "—"],
		["Nível do passe", str(int(P.get("pass_level", 1)))],
		["XP da conta", UI.num(int(P.get("xp", 0)))],
	])
	# coleção
	_secao(col, "COLEÇÃO", "gift", [
		["Roupas", UI.num(_qtd(P.get("clothes")))],
		["Skins de armas", UI.num(_qtd(P.get("gun_skins")))],
		["Skins de armas por tempo", UI.num(_qtd(P.get("gun_temp")))],
		["Veículos", UI.num(_qtd(P.get("veh_bought")))],
		["Skins de veículos", UI.num(_qtd(P.get("veh_skins")))],
		["Itens do passe", UI.num(_qtd(P.get("bp_items")))],
		["Caixas", UI.num(_qtd(P.get("caixas")))],
		["Cartões", UI.num(_qtd(P.get("cartoes")))],
	])
	_advertencias(col, av)
	_banimentos(col, agora)
	_fila(col, agora)


## selo colorido (situação)
func _selo(pai: Node, txt: String, pos: Vector2, cor: Color, maximo := 0.0) -> void:
	UI.selo(pai, txt, pos, cor, 13, 26.0, maximo)


static func _qtd(v) -> int:
	if v is Array:
		return (v as Array).size()
	if v is Dictionary:
		var soma := 0
		var so_numeros := true
		for k in v:
			if v[k] is int or v[k] is float:
				soma += int(v[k])
			else:
				so_numeros = false
		return soma if so_numeros and not (v as Dictionary).is_empty() and soma > 0 and _parece_contagem(v) else (v as Dictionary).size()
	if v is int or v is float:
		return int(v)
	return 0


## caixas: {"comum": 2, "rara": 1} (contagem); gun_temp: {"skin": até quando} (não é contagem)
static func _parece_contagem(v: Dictionary) -> bool:
	for k in v:
		if int(v[k]) > 100000:
			return false
	return true


## seção com título e pares (rótulo: valor) em duas colunas
func _secao(col: Node, txt: String, icone_nome: String, pares: Array) -> Control:
	var w: float = col.custom_minimum_size.x
	var linhas := ceili(pares.size() / 2.0)
	var h := 56.0 + linhas * 50.0
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(box)
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, h), {"corte": 12.0, "cor_cima": Color("15161a"),
		"cor_baixo": Color("111216")})
	UI.icone(m, icone_nome, Vector2(18, 15), 22, UI.VERMELHO_CLARO)
	UI.rotulo(m, txt, Vector2(50, 12), 19, UI.TEXTO, "titulo")
	var cw := (w - 36) * 0.5
	for i in pares.size():
		var x := 18.0 + (i % 2) * cw
		var y := 50.0 + (i / 2) * 50.0
		UI.rotulo(m, String(pares[i][0]).to_upper(), Vector2(x, y), 12, UI.TEXTO3, 700)
		var v := UI.rotulo(m, String(pares[i][1]), Vector2(x, y + 17), 17, UI.TEXTO, 500)
		v.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UI.caber(v, cw - 14, 11)
	return m


func _advertencias(col: Node, av: Dictionary) -> void:
	var n := int(av.get("n", 0))
	var lista = JSON.parse_string(String(av.get("lista", "[]")))
	if not (lista is Array):
		lista = []
	var w: float = col.custom_minimum_size.x
	var itens: Array = (lista as Array).duplicate()
	itens.reverse()
	var h := 60.0 + maxf(1, itens.size()) * 54.0 + (58.0 if n > 0 else 0.0)
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(box)
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, h), {"corte": 12.0, "cor_cima": Color("15161a"),
		"cor_baixo": Color("111216")})
	UI.icone(m, "aviso", Vector2(18, 15), 22, UI.AMARELO)
	UI.rotulo(m, "ADVERTÊNCIAS  %d/%d" % [n, JG.AVISOS_MAX], Vector2(50, 12), 19, UI.TEXTO, "titulo")
	UI.rotulo(m, "A 4ª advertência bane a conta para sempre.", Vector2(w - 360, 17), 13, UI.TEXTO3, 500, 340,
		HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 52.0
	if itens.is_empty():
		UI.rotulo(m, "Nenhuma advertência.", Vector2(18, y + 8), 16, UI.TEXTO2, 500)
	for it in itens:
		var t := int((it as Dictionary).get("t", 0)) if it is Dictionary else 0
		var tx := String((it as Dictionary).get("txt", "")) if it is Dictionary else ""
		UI.rotulo(m, UI.data_hora(t), Vector2(18, y), 12, UI.TEXTO3, 700)
		var l := UI.rotulo(m, tx if tx != "" else "(sem texto)", Vector2(18, y + 17), 16, UI.TEXTO, 500)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UI.caber(l, w - 36, 11)
		y += 54.0
	if n > 0:
		UI.botao(m, "TIRAR A ÚLTIMA", Vector2(18, h - 62), Vector2(210, 46), _tirar_aviso, "escuro", "restore", 15)


func _banimentos(col: Node, agora: int) -> void:
	var bans: Array = j.get("bans", [])
	var w: float = col.custom_minimum_size.x
	var h := 60.0 + maxf(1, bans.size()) * 78.0
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(box)
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, h), {"corte": 12.0, "cor_cima": Color("15161a"),
		"cor_baixo": Color("111216")})
	UI.icone(m, "banir", Vector2(18, 15), 22, UI.VERMELHO_CLARO)
	UI.rotulo(m, "BANIMENTOS", Vector2(50, 12), 19, UI.TEXTO, "titulo")
	var y := 52.0
	if bans.is_empty():
		UI.rotulo(m, "Nunca foi banido.", Vector2(18, y + 8), 16, UI.TEXTO2, 500)
	for b in bans:
		var d: Dictionary = b.d
		var alvo := String(b.alvo)
		var tipo := "CONTA" if alvo.begins_with("c_") else ("E-MAIL" if alvo.begins_with("e_") else "APARELHO")
		var vale := JG.ativo(d, agora)
		var perdoado := int(d.get("p", 0)) >= int(d.get("n", 0))
		var est := "VALENDO" if vale else ("PERDOADO" if perdoado else "TERMINOU")
		var cor := UI.VERMELHO_CLARO if vale else (UI.VERDE if perdoado else UI.TEXTO3)
		_selo(m, tipo, Vector2(18, y), UI.AZUL)
		_selo(m, est, Vector2(18 + 92, y), cor)
		var ate := int(d.get("ate", 0))
		var dura := "PARA SEMPRE" if ate <= 0 else "ATÉ " + UI.data_hora(ate)
		var rec := "PODE CONTESTAR" if bool(d.get("rec", false)) else "SEM CONTESTAÇÃO"
		var cab := "%s  ·  %s  ·  %s  ·  %s" % [JG.nome_categoria(JG.categoria(d)).to_upper(), dura, rec,
			UI.data_hora(int(d.get("t", 0)))]
		var cl := UI.rotulo(m, cab, Vector2(210, y + 4), 12, UI.TEXTO3, 700)
		UI.caber(cl, w - 228, 9)
		var ml := UI.rotulo(m, JG.motivo(d), Vector2(18, y + 32), 16, UI.TEXTO, 500)
		ml.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UI.caber(ml, w - 36, 11)
		y += 78.0


func _fila(col: Node, agora: int) -> void:
	var fila: Array = j.get("fila", [])
	var w: float = col.custom_minimum_size.x
	var h := 60.0 + maxf(1, fila.size()) * 54.0
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(box)
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, h), {"corte": 12.0, "cor_cima": Color("15161a"),
		"cor_baixo": Color("111216")})
	UI.icone(m, "mail", Vector2(18, 15), 22, UI.AZUL)
	UI.rotulo(m, "CARTAS ESPERANDO O JOGADOR", Vector2(50, 12), 19, UI.TEXTO, "titulo")
	var y := 52.0
	if fila.is_empty():
		UI.rotulo(m, "Nenhuma: tudo o que a equipe mandou já chegou no jogo.", Vector2(18, y + 8), 16, UI.TEXTO2, 500)
	var nomes := {"msg": "MENSAGEM", "aviso": "ADVERTÊNCIA", "resp": "RESPOSTA DO SUPORTE", "ajuste": "AJUSTE DE MOEDAS"}
	for c in fila:
		var f: Dictionary = c.campos
		var tipo := String(f.get("tipo", "msg"))
		var cab := "%s  ·  %s" % [String(nomes.get(tipo, tipo.to_upper())), UI.ha(int(f.get("t", 0)), agora)]
		if tipo == "ajuste":
			cab += "  ·  %+d Moedas DZ  ·  %+d dinheiro" % [int(f.get("dz", 0)), int(f.get("din", 0))]
		UI.rotulo(m, cab, Vector2(18, y), 12, UI.TEXTO3, 700)
		var l := UI.rotulo(m, String(f.get("texto", "")).replace("\n", " "), Vector2(18, y + 17), 16, UI.TEXTO, 500)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UI.caber(l, w - 36, 11)
		y += 54.0


# ================= ações =================
func _banir() -> void:
	var d: Control = DLG.abrir(sh, "BANIR " + String(j.nome).to_upper(), Vector2(760, 640), "banir")
	var c: Control = d.corpo
	var cw: float = c.size.x
	d.etiqueta("Categoria", Vector2(0, 0))
	var cats := []
	for k in ["hack", "abuso", "nome", "golpe", "outro"]:
		cats.append([k, JG.CATEGORIAS[k]])
	var g := {}                   # os grupos de opções (a categoria trapaça muda os outros dois)
	var gcat: Dictionary = d.opcoes(Vector2(0, 20), cats, "hack", func(v):
		# trapaça: para sempre e sem contestação (pode mudar)
		if v == "hack" and g.has("tempo"):
			d.escolher(g.tempo, 0)
			d.escolher(g.contesta, false))
	var y: float = gcat.fim_y + 16.0
	d.etiqueta("Duração", Vector2(0, y))
	var tempo: Dictionary = d.opcoes(Vector2(0, y + 20), [[1, "1 DIA"], [3, "3 DIAS"], [7, "7 DIAS"], [15, "15 DIAS"],
		[30, "30 DIAS"], [0, "PARA SEMPRE"]], 0, Callable())
	y = tempo.fim_y + 16.0
	d.etiqueta("Contestação", Vector2(0, y))
	var contesta: Dictionary = d.opcoes(Vector2(0, y + 20), [[true, "PODE CONTESTAR"], [false, "DEFINITIVO (SEM CONTESTAÇÃO)"]],
		false, Callable())
	g["tempo"] = tempo
	g["contesta"] = contesta
	y = contesta.fim_y + 16.0
	d.etiqueta("Motivo (o jogador vê na tela de banimento)", Vector2(0, y))
	var lg := String(j.lang)
	if lg != "" and lg != "pt":
		UI.rotulo(c, "vai traduzido para " + JG.lingua(lg), Vector2(cw - 260, y), 13, UI.AZUL, 600, 260,
			HORIZONTAL_ALIGNMENT_RIGHT)
	var txt := UI.texto_longo(c, "Escreva o motivo do banimento em português.", Vector2(0, y + 20),
		Vector2(cw, maxf(90.0, c.size.y - y - 20)))
	d.botoes([["CANCELAR", "escuro", func(): d.fechar()], ["BANIR", "perigo", func():
		var t := txt.text.strip_edges()
		if t.length() < 5:
			d.erro("Escreva o motivo (o jogador vai ver).")
			return
		if _ocupado:
			return
		_ocupado = true
		d.erro("Gravando na nuvem...", UI.TEXTO2)
		var e: String = await JG.banir(j, String(gcat.valor), int(tempo.valor), bool(contesta.valor), t)
		_ocupado = false
		if e != "":
			d.erro(e)
			return
		d.fechar(true)
		sh.aviso("%s foi banido." % String(j.nome), UI.VERMELHO_CLARO)
		atualizar()]])


func _perdoar() -> void:
	var ok: bool = await DLG.confirmar(sh, "PERDOAR " + String(j.nome).to_upper(),
		"Tirar o banimento? A conta, o e-mail e o aparelho do jogador voltam a poder jogar na próxima vez que ele abrir o jogo.",
		"PERDOAR", "verde", "perdoar")
	if not ok or _ocupado:
		return
	_ocupado = true
	var e: String = await JG.perdoar(j)
	_ocupado = false
	if e != "":
		sh.aviso(e, UI.VERMELHO_CLARO)
		return
	sh.aviso("Banimento retirado.", UI.VERDE)
	atualizar()


func _advertir() -> void:
	var av: Dictionary = j.get("avisos", {})
	var n := int(av.get("n", 0)) + 1
	var d: Control = DLG.abrir(sh, "ADVERTIR " + String(j.nome).to_upper(), Vector2(700, 470), "aviso")
	var c: Control = d.corpo
	var cw: float = c.size.x
	var aviso := ("Esta será a advertência %d de %d. Ela chega numa cartinha em PRESENTES, na língua do jogador." % [n, JG.AVISOS_MAX]) \
		if n <= JG.AVISOS_MAX else "Esta é a 4ª advertência: a conta será BANIDA PARA SEMPRE (pode contestar)."
	var al := UI.rotulo(c, aviso, Vector2(0, 0), 16, UI.AMARELO if n <= JG.AVISOS_MAX else UI.VERMELHO_CLARO, 600, cw)
	al.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	d.etiqueta("Motivo da advertência", Vector2(0, 56))
	var txt := UI.texto_longo(c, "Escreva o motivo em português.", Vector2(0, 76), Vector2(cw, c.size.y - 76))
	d.botoes([["CANCELAR", "escuro", func(): d.fechar()], ["ADVERTIR" if n <= JG.AVISOS_MAX else "ADVERTIR E BANIR",
		"vermelho" if n <= JG.AVISOS_MAX else "perigo", func():
		var t := txt.text.strip_edges()
		if t.length() < 5:
			d.erro("Escreva o motivo.")
			return
		if _ocupado:
			return
		_ocupado = true
		d.erro("Mandando...", UI.TEXTO2)
		var r: Dictionary = await JG.advertir(j, t)
		_ocupado = false
		if r.has("erro"):
			d.erro(String(r.erro))
			return
		d.fechar(true)
		sh.aviso("Conta banida pela 4ª advertência." if bool(r.get("baniu", false)) else "Advertência %d enviada." % int(r.n),
			UI.AMARELO)
		atualizar()]])


func _tirar_aviso() -> void:
	var ok: bool = await DLG.confirmar(sh, "TIRAR ADVERTÊNCIA", "Tirar a última advertência do jogador? (a cartinha que ele já recebeu continua no jogo)",
		"TIRAR", "vermelho", "restore")
	if not ok:
		return
	var e: String = await JG.tirar_advertencia(j)
	sh.aviso(e if e != "" else "Advertência retirada.", UI.VERMELHO_CLARO if e != "" else UI.VERDE)
	atualizar()


func _moedas() -> void:
	var d: Control = DLG.abrir(sh, "MOEDAS DE " + String(j.nome).to_upper(), Vector2(720, 560), "coin")
	var c: Control = d.corpo
	var cw: float = c.size.x
	UI.rotulo(c, "Entra na conta do jogador quando ele abrir o jogo (chega uma cartinha em PRESENTES). Para tirar, use o botão TIRAR.",
		Vector2(0, 0), 15, UI.TEXTO2, 500, cw)
	var campos := {}
	var sinais := {}
	var y := 56.0
	for k in [["dz", "Moedas DZ", "res://assets/arte/moeda_dz.png"], ["din", "Dinheiro", "res://assets/arte/dinheiro.png"]]:
		UI.imagem(c, String(k[2]), Vector2(0, y + 8), Vector2(40, 40))
		UI.rotulo(c, String(k[1]), Vector2(50, y + 16), 18, UI.TEXTO, 600)
		sinais[k[0]] = d.opcoes(Vector2(190, y + 4), [[1, "ADICIONAR"], [-1, "TIRAR"]], 1, Callable(), 0.0, 48.0)
		var e := UI.campo(c, "0", Vector2(cw - 200, y + 4), Vector2(200, 48))
		e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		e.max_length = 8
		campos[k[0]] = e
		y += 68.0
	d.etiqueta("Motivo (o jogador vê na cartinha)", Vector2(0, y + 6))
	var txt := UI.texto_longo(c, "Ex.: Reembolso da compra que não entrou.", Vector2(0, y + 26), Vector2(cw, c.size.y - y - 26))
	d.botoes([["CANCELAR", "escuro", func(): d.fechar()], ["MANDAR", "vermelho", func():
		var v := {}
		for k in campos:
			var s := (campos[k] as LineEdit).text.strip_edges().replace(".", "")
			if s != "" and not s.is_valid_int():
				d.erro("Digite só números.")
				return
			v[k] = clampi(int(s), 0, 10000000) * int((sinais[k] as Dictionary).valor)
		if int(v.dz) == 0 and int(v.din) == 0:
			d.erro("Digite quantas moedas.")
			return
		var t := txt.text.strip_edges()
		if t.length() < 3:
			d.erro("Escreva o motivo (o jogador vê na cartinha).")
			return
		if _ocupado:
			return
		_ocupado = true
		d.erro("Mandando...", UI.TEXTO2)
		var tr: String = await JG.para_jogador(t, String(j.lang))
		var e: String = await JG.carta(String(j.uid), "ajuste", tr, {"dz": int(v.dz), "din": int(v.din)})
		_ocupado = false
		if e != "":
			d.erro(e)
			return
		d.fechar(true)
		sh.aviso("Ajuste enviado: entra quando o jogador abrir o jogo.", UI.VERDE)
		atualizar()]])


func _mensagem() -> void:
	var d: Control = DLG.abrir(sh, "MENSAGEM PARA " + String(j.nome).to_upper(), Vector2(700, 470), "mail")
	var c: Control = d.corpo
	var cw: float = c.size.x
	var lg := String(j.lang)
	UI.rotulo(c, "Chega numa cartinha em PRESENTES" + (", traduzida para " + JG.lingua(lg) + "." if lg != "" and lg != "pt" else "."),
		Vector2(0, 0), 15, UI.TEXTO2, 500, cw)
	var txt := UI.texto_longo(c, "Escreva a mensagem em português.", Vector2(0, 34), Vector2(cw, c.size.y - 34))
	d.botoes([["CANCELAR", "escuro", func(): d.fechar()], ["MANDAR", "vermelho", func():
		var t := txt.text.strip_edges()
		if t.length() < 2:
			d.erro("Escreva a mensagem.")
			return
		if _ocupado:
			return
		_ocupado = true
		d.erro("Mandando...", UI.TEXTO2)
		var tr: String = await JG.para_jogador(t, lg)
		var e: String = await JG.carta(String(j.uid), "msg", tr)
		_ocupado = false
		if e != "":
			d.erro(e)
			return
		d.fechar(true)
		sh.aviso("Mensagem enviada.", UI.VERDE)
		atualizar()]])


## e-mail da equipe (sai pela conta Google do serviço do jogo)
func _email(para: String, lang: String) -> void:
	abrir_email(sh, para, lang)


static func abrir_email(painel: Node, para: String, lang: String, assunto0 := "", texto0 := "") -> void:
	var d: Control = DLG.abrir(painel, "E-MAIL DA EQUIPE", Vector2(760, 600), "send")
	var c: Control = d.corpo
	var cw: float = c.size.x
	d.etiqueta("Para", Vector2(0, 0))
	var pl := UI.campo(c, "email@exemplo.com", Vector2(0, 20), Vector2(cw, 50), false, "mail")
	pl.text = para
	pl.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	d.etiqueta("Assunto", Vector2(0, 84))
	var al := UI.campo(c, "Assunto do e-mail", Vector2(0, 104), Vector2(cw, 50))
	al.text = assunto0
	al.max_length = 150
	var traduz := {}
	if lang != "" and lang != "pt":
		traduz = d.opcoes(Vector2(0, 168), [[true, "TRADUZIR PARA " + JG.lingua(lang).to_upper()], [false, "MANDAR EM PORTUGUÊS"]],
			true, Callable(), 0.0, 42.0)
	var ty := 168.0 + (54.0 if not traduz.is_empty() else 0.0)
	d.etiqueta("Texto", Vector2(0, ty))
	var tx := UI.texto_longo(c, "Escreva o e-mail em português.", Vector2(0, ty + 20), Vector2(cw, c.size.y - ty - 20))
	tx.text = texto0
	var ocupado := [false]
	d.botoes([["CANCELAR", "escuro", func(): d.fechar()], ["ENVIAR", "vermelho", func():
		var em := pl.text.strip_edges().to_lower()
		if not em.contains("@") or em.length() < 5:
			d.erro("E-mail inválido.")
			return
		var a := al.text.strip_edges()
		var t := tx.text.strip_edges()
		if a == "" or t.length() < 2:
			d.erro("Escreva o assunto e o texto.")
			return
		if ocupado[0]:
			return
		ocupado[0] = true
		d.erro("Enviando...", UI.TEXTO2)
		if not traduz.is_empty() and bool(traduz.valor):
			var tr: Array = await painel.N.traduzir([a, t], lang, "pt")
			if tr.size() == 2:
				a = String(tr[0])
				t = String(tr[1])
		var e: String = await painel.N.mandar_email(em, a, t)
		ocupado[0] = false
		if e != "":
			d.erro(e)
			return
		d.fechar(true)
		painel.aviso("E-mail enviado para " + em + ".", UI.VERDE)]])
