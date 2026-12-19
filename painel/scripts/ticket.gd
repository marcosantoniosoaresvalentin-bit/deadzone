## MENSAGEM DO SUPORTE: o texto original (na língua do jogador) e em português, quem mandou, e a resposta. A resposta
## é escrita em português e chega ao jogador na língua dele (cartinha em PRESENTES). Contestação de banimento: a
## resposta também vai por e-mail (o jogador banido não entra no saguão) e dá para PERDOAR ou MANTER.
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const JG = preload("res://scripts/jogo.gd")
const DLG = preload("res://scripts/dialogo.gd")

var titulo := "MENSAGEM DO SUPORTE"
var aba := "suporte"
var info := ""

var sh: Node
var N: Node
var id := ""
var c := {}                       # campos da mensagem
var j := {}                       # jogador (para contestação: os banimentos)
var corpo: Control
var resposta: TextEdit
var erro_l: Label
var _ocupado := false


func montar(painel: Node, d: Dictionary) -> void:
	sh = painel
	N = painel.N
	id = String(d.get("id", ""))
	atualizar()


func atualizar() -> void:
	if is_instance_valid(corpo):
		corpo.queue_free()
	corpo = Control.new()
	corpo.size = size
	corpo.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(corpo)
	var esp := UI.rotulo(corpo, "Carregando a mensagem...", Vector2(0, size.y * 0.42), 18, UI.TEXTO2, 500, size.x,
		HORIZONTAL_ALIGNMENT_CENTER)
	var r: Dictionary = await N.ler("suporte/" + id)
	if not is_instance_valid(esp):
		return
	if int(r.code) != 200:
		esp.text = "Mensagem não encontrada." if int(r.code) == 404 else "Sem resposta da nuvem."
		esp.add_theme_color_override("font_color", UI.VERMELHO_CLARO)
		return
	c = r.campos
	var lg := String(c.get("lang", "pt"))
	# a tradução e a ficha do jogador (contestação) ao mesmo tempo
	var traduz := lg != "" and lg != "pt" and String(c.get("pt", "")) == ""
	var recurso := String(c.get("tipo", "")) == "recurso"
	var texto := String(c.get("texto", ""))
	var quem := String(c.get("uid", ""))
	var rs: Array = await N.juntos([
		func(): return await N.traduzir([texto], "pt", lg) if traduz else [],
		func(): return await JG.carregar(quem) if recurso else {"erro": ""}])
	var tr: Array = rs[0]
	if traduz and not tr.is_empty() and String(tr[0]).strip_edges() != "":
		c["pt"] = String(tr[0])
		N.gravar("suporte/" + id, {"pt": String(tr[0]).left(2000)}, ["pt"], true)
	var jj: Dictionary = rs[1]
	if recurso and not jj.has("erro"):
		j = jj
	if not is_instance_valid(esp):
		return
	esp.queue_free()
	titulo = "CONTESTAÇÃO DE BANIMENTO" if String(c.get("tipo", "")) == "recurso" else "PERGUNTA DO JOGADOR"
	info = "%s  ·  %s" % [JG.lingua(lg), UI.data_hora(int(c.get("t", 0)))]
	_montar()
	sh.barra()


func _montar() -> void:
	var agora: int = N.agora()
	var lg := String(c.get("lang", "pt"))
	var rec := String(c.get("tipo", "")) == "recurso"
	# ---------- quem mandou ----------
	var lw := 300.0
	var e := MOLD.nova(corpo, Vector2.ZERO, Vector2(lw, size.y), {"corte": 16.0, "brilho": 0.5,
		"cor_cima": Color("17181d"), "cor_baixo": Color("0e0f12")})
	var fm := MOLD.nova(e, Vector2(18, 18), Vector2(84, 84), {"corte": 10.0, "cor_borda": UI.VERMELHO,
		"cor_cima": Color("0d0e11"), "cor_baixo": Color("0d0e11")})
	var foto := UI.imagem(fm, JG.foto(0), Vector2(4, 4), Vector2(76, 76))
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var nl := UI.rotulo(e, String(c.get("nome", "Jogador")), Vector2(116, 20), 24, UI.TEXTO, "titulo")
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(nl, lw - 130, 13)
	UI.rotulo(e, String(c.get("id", "")), Vector2(116, 54), 15, UI.TEXTO2, 600)
	var y := 120.0
	for par in [["E-MAIL", String(c.get("email", "")) if String(c.get("email", "")) != "" else "—"],
			["IDIOMA", JG.lingua(lg)], ["ENVIADA", UI.ha(int(c.get("t", 0)), agora)]]:
		UI.rotulo(e, String(par[0]), Vector2(18, y), 12, UI.TEXTO3, 700)
		var v := UI.rotulo(e, String(par[1]), Vector2(18, y + 17), 16, UI.TEXTO, 500)
		v.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UI.caber(v, lw - 36, 11)
		y += 48.0
	if rec:
		var ban := JG.ban_atual(j) if not j.is_empty() else {}
		UI.rotulo(e, "BANIMENTO", Vector2(18, y), 12, UI.TEXTO3, 700)
		var bt := "Não está mais banido."
		if not ban.is_empty():
			bt = JG.nome_categoria(JG.categoria(ban)) + " · " + ("para sempre" if int(ban.get("ate", 0)) <= 0 else "até " + UI.data(int(ban.get("ate", 0))))
		var bl := UI.rotulo(e, bt, Vector2(18, y + 17), 15, UI.VERMELHO_CLARO if not ban.is_empty() else UI.VERDE, 600, lw - 36)
		bl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		y += 64.0
	var uid := String(c.get("uid", ""))
	UI.botao(e, "VER JOGADOR", Vector2(18, size.y - 18 - 50 - 60), Vector2(lw - 36, 50), func():
		sh.abrir("res://scripts/ficha.gd", {"uid": uid, "aba": "suporte"}), "escuro", "user", 16)
	var eb := UI.botao(e, "E-MAIL", Vector2(18, size.y - 18 - 50), Vector2(lw - 36, 50), func():
		load("res://scripts/ficha.gd").abrir_email(sh, String(c.get("email", "")), lg, "Resposta da equipe DEADZONE"),
		"escuro", "send", 16)
	eb.disabled = String(c.get("email", "")) == ""
	_foto(uid, foto)
	# ---------- a mensagem e a resposta ----------
	var rx := lw + 16.0
	var rw := size.x - rx
	var rol := UI.rolagem(corpo, Vector2(rx, 0), Vector2(rw, size.y))
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = rw - 12
	col.add_theme_constant_override("separation", 12)
	rol.add_child(col)
	var cw: float = col.custom_minimum_size.x
	var original := String(c.get("texto", ""))
	if lg != "" and lg != "pt":
		_bloco(col, "EM PORTUGUÊS (TRADUÇÃO AUTOMÁTICA)", String(c.get("pt", "")) if String(c.get("pt", "")) != "" else "(não deu para traduzir agora)", UI.TEXTO)
		_bloco(col, "ORIGINAL EM " + JG.lingua(lg).to_upper(), original, UI.TEXTO2)
	else:
		_bloco(col, "MENSAGEM", original, UI.TEXTO)
	if int(c.get("resp_t", 0)) > 0:
		_bloco(col, "SUA RESPOSTA  ·  " + UI.data_hora(int(c.get("resp_t", 0))), String(c.get("resp", "")), UI.VERDE)
	# caixa da resposta
	var box := Control.new()
	box.custom_minimum_size = Vector2(cw, 250)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(box)
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(cw, 250), {"corte": 12.0, "brilho": 0.5,
		"cor_cima": Color("15161a"), "cor_baixo": Color("111216")})
	var cab := "RESPONDER" if int(c.get("resp_t", 0)) <= 0 else "RESPONDER DE NOVO"
	UI.rotulo(m, cab, Vector2(18, 12), 18, UI.TEXTO, "titulo")
	var nota := "Escreva em português: chega em %s numa cartinha em PRESENTES%s." % [JG.lingua(lg), " e por e-mail" if rec else ""]
	var nl2 := UI.rotulo(m, nota, Vector2(200, 16), 13, UI.AZUL, 600)
	UI.caber(nl2, cw - 218, 9)
	resposta = UI.texto_longo(m, "Sua resposta...", Vector2(18, 46), Vector2(cw - 36, 120))
	erro_l = UI.rotulo(m, "", Vector2(18, 176), 14, UI.VERMELHO_CLARO, 600, cw - 36)
	if rec:
		UI.botao(m, "RESPONDER E PERDOAR", Vector2(cw - 18 - 250 - 12 - 250, 192), Vector2(250, 46),
			func(): _responder(true), "verde", "perdoar", 15)
		UI.botao(m, "RESPONDER E MANTER", Vector2(cw - 18 - 250, 192), Vector2(250, 46), func(): _responder(false),
			"vermelho", "send", 15)
	else:
		UI.botao(m, "RESPONDER", Vector2(cw - 18 - 220, 192), Vector2(220, 46), func(): _responder(false), "vermelho",
			"send", 16)


func _foto(uid: String, foto: TextureRect) -> void:
	var p: Dictionary = await JG.perfil_curto(uid)
	if is_instance_valid(foto) and not p.is_empty():
		foto.texture = load(JG.foto(int(p.pic)))


func _bloco(col: Node, cab: String, txt: String, cor: Color) -> void:
	var cw: float = col.custom_minimum_size.x
	var linhas := UI.fonte(500).get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, cw - 36, 17).y
	var h := 54.0 + maxf(26.0, linhas) + 14.0
	var box := Control.new()
	box.custom_minimum_size = Vector2(cw, h)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(box)
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(cw, h), {"corte": 12.0, "cor_cima": Color("15161a"),
		"cor_baixo": Color("111216")})
	UI.rotulo(m, cab, Vector2(18, 14), 13, UI.TEXTO3, 700)
	var l := UI.rotulo(m, txt, Vector2(18, 40), 17, cor, 500, cw - 36)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func _responder(perdoar: bool) -> void:
	if _ocupado:
		return
	var t := resposta.text.strip_edges()
	if t.length() < 2:
		erro_l.text = "Escreva a resposta."
		return
	if perdoar:
		var ok: bool = await DLG.confirmar(sh, "RESPONDER E PERDOAR", "Mandar a resposta e tirar o banimento do jogador?",
			"PERDOAR", "verde", "perdoar")
		if not ok:
			return
	_ocupado = true
	erro_l.add_theme_color_override("font_color", UI.TEXTO2)
	erro_l.text = "Traduzindo e mandando..."
	var lg := String(c.get("lang", "pt"))
	var uid := String(c.get("uid", ""))
	var rec := String(c.get("tipo", "")) == "recurso"
	var tr: String = await JG.para_jogador(t, lg)
	var e: String = await JG.carta(uid, "resp", tr)
	var aviso := ""
	if e != "":
		_ocupado = false
		erro_l.add_theme_color_override("font_color", UI.VERMELHO_CLARO)
		erro_l.text = e
		return
	if perdoar and j.is_empty():
		aviso = " (não deu para carregar o jogador para perdoar: perdoe pela ficha)"
	elif perdoar:
		var e2: String = await JG.perdoar(j)
		if e2 != "":
			aviso = " (o perdão falhou: " + e2 + ")"
	if rec and String(c.get("email", "")) != "":
		var assunto := "Resposta da equipe DEADZONE"
		if lg != "" and lg != "pt":
			var ta: Array = await N.traduzir([assunto], lg, "pt")
			if not ta.is_empty():
				assunto = String(ta[0])
		var e3: String = await N.mandar_email(String(c.email), assunto, tr)
		if e3 != "":
			aviso += " (e-mail não foi: " + e3 + ")"
	var r: Dictionary = await N.gravar("suporte/" + id, {"resp": t.left(2000), "resp_t": N.agora()}, ["resp", "resp_t"], true)
	_ocupado = false
	if int(r.code) != 200:
		aviso += " (não deu para marcar como respondida)"
	sh.aviso(("Resposta enviada." if not perdoar else "Resposta enviada e banimento retirado.") + aviso,
		UI.VERDE if aviso == "" else UI.AMARELO)
	sh.suporte_mudou()
	sh.voltar()
