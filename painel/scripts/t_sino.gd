## NOTIFICAÇÕES (o sino): denúncias (o anti-trapaça do jogo e a denúncia que o jogador faz como espectador) com o nome
## e o e-mail de quem foi denunciado e de quem denunciou, e os alertas de acesso (alguém tentou entrar no painel em
## outro celular). Daqui dá para abrir a ficha, mandar e-mail a um dos dois e apagar a notificação.
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const JG = preload("res://scripts/jogo.gd")
const DLG = preload("res://scripts/dialogo.gd")

const MAX_DEN := 60
const MAX_ALE := 30
const LOTE := 20                 # nomes e fotos: tantas denúncias por pedido

var titulo := "NOTIFICAÇÕES"
var aba := ""
var info := ""

var sh: Node
var N: Node
var filtro := "tudo"              # tudo | den | ale
var chips := {}
var itens: Array = []             # [{"tipo": "den"|"ale", "t", "doc": caminho, "c": campos}]
var visto_antes := 0              # o que chegou depois disso ganha o selo NOVA
var lista: VBoxContainer
var rol: ScrollContainer
var msg_l: Label
var _carregando := false


func montar(painel: Node, _d: Dictionary) -> void:
	sh = painel
	N = painel.N
	visto_antes = int(painel.sino_visto)
	painel.sino_lido()
	var w := size.x
	chips = _chips(Vector2.ZERO, [["tudo", "TUDO"], ["den", "DENÚNCIAS"], ["ale", "ACESSOS AO PAINEL"]], filtro,
		func(v): filtro = v; _mostrar())
	msg_l = UI.rotulo(self, "", Vector2(w - 320, 14), 15, UI.TEXTO2, 500, 320, HORIZONTAL_ALIGNMENT_RIGHT)
	rol = UI.rolagem(self, Vector2(0, 62), Vector2(w, size.y - 62))
	lista = VBoxContainer.new()
	lista.custom_minimum_size.x = w - 12
	lista.add_theme_constant_override("separation", 10)
	rol.add_child(lista)
	atualizar()


func _chips(pos: Vector2, l: Array, valor, muda: Callable) -> Dictionary:
	var g := {"valor": valor, "botoes": {}}
	var x := pos.x
	for e in l:
		var v = e[0]
		var txt := String(e[1])
		var bw := UI.fonte(700).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 36.0
		var b := UI.botao(self, txt, Vector2(x, pos.y), Vector2(bw, 46), func():
			g.valor = v
			_pintar(g)
			muda.call(v), "escuro", "", 15)
		g.botoes[v] = b
		x += bw + 8.0
	_pintar(g)
	return g


static func _pintar(g: Dictionary) -> void:
	for v in g.botoes:
		var b: Button = g.botoes[v]
		var on: bool = v == g.valor
		var n := UI.caixa(Color("3b0c10") if on else UI.PAINEL2, UI.VERMELHO if on else UI.BORDA_CLARA, 8)
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, n)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, Color.WHITE if on else UI.TEXTO2)


func atualizar() -> void:
	if _carregando:
		return
	_carregando = true
	msg_l.text = "Carregando..."
	var qd := {"from": [{"collectionId": "denuncias"}], "orderBy": [{"field": {"fieldPath": "t"}, "direction": "DESCENDING"}],
		"limit": MAX_DEN}
	var qa := {"from": [{"collectionId": "painel_alertas"}],
		"orderBy": [{"field": {"fieldPath": "t"}, "direction": "DESCENDING"}], "limit": MAX_ALE}
	var rs: Array = await N.juntos([func(): return await N.consultar(qd), func(): return await N.consultar(qa)])
	var rd: Dictionary = rs[0]
	var ra: Dictionary = rs[1]
	_carregando = false
	if not is_inside_tree():
		return
	if int(rd.code) != 200 and int(ra.code) != 200:
		msg_l.text = "Sem resposta da nuvem."
		return
	itens = []
	for d in rd.docs:
		itens.append({"tipo": "den", "t": int(d.campos.get("t", 0)), "doc": "denuncias/" + String(d.id), "c": d.campos})
	for d in ra.docs:
		itens.append({"tipo": "ale", "t": int(d.campos.get("t", 0)), "doc": "painel_alertas/" + String(d.id), "c": d.campos})
	itens.sort_custom(func(a, b): return int(a.t) > int(b.t))
	var nd: int = rd.docs.size()
	var na: int = ra.docs.size()
	info = "%d denúncia%s · %d alerta%s de acesso" % [nd, "" if nd == 1 else "s", na, "" if na == 1 else "s"]
	sh.barra()
	_mostrar()


func _mostrar() -> void:
	for c in lista.get_children():
		c.queue_free()
	var l := []
	for it in itens:
		if filtro == "tudo" or it.tipo == filtro:
			l.append(it)
	var novas := 0
	for it in l:
		if int(it.t) > visto_antes:
			novas += 1
	msg_l.text = ("%d nova%s" % [novas, "" if novas == 1 else "s"]) if novas > 0 else "Nada novo"
	if l.is_empty():
		var vazio := UI.rotulo(lista, "Nenhuma notificação." if filtro != "ale" else "Ninguém tentou entrar no painel em outro celular.",
			Vector2.ZERO, 17, UI.TEXTO3, 500, lista.custom_minimum_size.x, HORIZONTAL_ALIGNMENT_CENTER)
		vazio.custom_minimum_size.y = 140
		vazio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	var agora: int = N.agora()
	var faltam := []
	for it in l:
		if it.tipo == "den":
			faltam.append(_denuncia(it, agora))
		else:
			_alerta(it, agora)
	# nomes, fotos e e-mails (perfis guardados em jogo.gd): de LOTE em LOTE denúncias, cada lote num pedido só
	for i in range(0, faltam.size(), LOTE):
		var parte: Array = faltam.slice(i, i + LOTE)
		var us: Dictionary = await JG.uids_dos_ids(parte.map(func(x): return String(x.gid)))
		var uids := []
		for x in parte:
			uids.append(String(us.get(String(x.gid), "")))
			uids.append(String((x.it.c as Dictionary).get("uid", "")))
		await JG.perfis_curtos(uids)
		if not is_instance_valid(lista):
			return
		for x in parte:
			_preencher(x, true)       # já está tudo guardado: não pede nada à nuvem
			if not is_instance_valid(lista):
				return


# ---------------- uma denúncia ----------------
func _denuncia(it: Dictionary, agora: int) -> Dictionary:
	var c: Dictionary = it.c
	var w := lista.custom_minimum_size.x
	var h := 128.0
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	lista.add_child(box)
	var nova := int(it.t) > visto_antes
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, h), {"corte": 12.0, "brilho": 0.55 if nova else 0.0,
		"cor_cima": Color("17181d"), "cor_baixo": Color("111216"), "cor_borda": UI.BORDA})
	var auto := String(c.get("m", "")) != "jogador"
	# foto de quem foi denunciado com o ícone do tipo
	var fm := MOLD.nova(m, Vector2(14, 14), Vector2(70, 70), {"corte": 9.0, "cor_borda": UI.VERMELHO,
		"cor_cima": Color("0d0e11"), "cor_baixo": Color("0d0e11")})
	var foto := UI.imagem(fm, JG.foto(0), Vector2(3, 3), Vector2(64, 64))
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var ib := Panel.new()
	ib.position = Vector2(58, 58)
	ib.size = Vector2(32, 32)
	ib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ib.add_theme_stylebox_override("panel", UI.caixa(UI.VERMELHO if auto else UI.AMARELO, Color(0, 0, 0, 0), 16))
	m.add_child(ib)
	UI.icone(ib, "escudo" if auto else "alert", Vector2(6, 6), 20, Color.WHITE if auto else Color("1a1a1a"))
	var x0 := 104.0
	var bx := w - 14.0 - 300.0            # onde começam os botões
	var gid := String(c.get("id", "")).to_upper()
	var mot := _motivo(c)
	var fmt := "%s foi pego pelo anti-trapaça: %s" if auto else "%s foi denunciado por %s"
	var tl := UI.rotulo(m, fmt % [gid, mot], Vector2(x0, 12), 19, UI.TEXTO, 700)
	tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(tl, bx - x0 - 12, 12)
	var d1 := UI.rotulo(m, "Denunciado: %s  ·  e-mail carregando..." % gid, Vector2(x0, 44), 15, UI.TEXTO2, 500)
	d1.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(d1, bx - x0 - 12, 10)
	var quem := "Visto pelo anti-trapaça no jogo de" if auto else "Quem denunciou:"
	var por := String(c.get("por", "")).to_upper()
	var d2 := UI.rotulo(m, "%s %s  ·  e-mail carregando..." % [quem, por if por != "" else "—"], Vector2(x0, 68), 15, UI.TEXTO2, 500)
	d2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(d2, bx - x0 - 12, 10)
	var sub := "%s  ·  %s" % [UI.ha(int(it.t), agora), "anti-trapaça do jogo" if auto else "denúncia de jogador (espectador)"]
	UI.rotulo(m, sub, Vector2(x0, 96), 13, UI.TEXTO3, 600)
	if nova:
		_selo(m, "NOVA", Vector2(bx - 76, 96), UI.VERMELHO_CLARO)
	var ref := {"it": it, "foto": foto, "titulo": tl, "d1": d1, "d2": d2, "quem": quem, "gid": gid, "por": por, "mot": mot,
		"fmt": fmt, "auto": auto, "den": {}, "rep": {}, "uid_den": ""}
	UI.botao(m, "VER", Vector2(bx, 14), Vector2(120, 46), func(): _ver(ref), "escuro", "user", 15)
	UI.botao(m, "E-MAIL", Vector2(bx + 128, 14), Vector2(120, 46), func(): _email(ref), "escuro", "mail", 15)
	UI.botao_icone(m, "lixo", Vector2(bx + 256, 14), 46, func(): _apagar(it), UI.VERMELHO_CLARO, true)
	var partida := String(c.get("partida", ""))
	if partida != "":
		var pl := UI.rotulo(m, "Partida " + partida.left(24), Vector2(bx, 72), 13, UI.TEXTO3, 600, 300, HORIZONTAL_ALIGNMENT_RIGHT)
		pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		pl.clip_text = true
	return ref


## o motivo em português: o que o jogador escolheu (espectador) ou o que o anti-trapaça viu
func _motivo(c: Dictionary) -> String:
	var m := String(c.get("m", ""))
	if m == "jogador":
		var pv = JSON.parse_string(String(c.get("pv", "[]")))
		if pv is Array and not (pv as Array).is_empty() and pv[0] is Dictionary:
			var t := String(pv[0].get("motivo", ""))
			if t != "":
				return t.to_lower()
		return "outro motivo"
	return String(JG.MOTIVOS.get(m, m if m != "" else "trapaça"))


## guardado: só o que já foi lido (os perfis do lote), sem pedir nada à nuvem
func _preencher(ref: Dictionary, guardado := false) -> void:
	var c: Dictionary = ref.it.c
	var uid_den := ""
	var den := {}
	var rep := {}
	var ru := String(c.get("uid", ""))
	if guardado:
		uid_den = String(JG._uids.get(String(ref.gid), ""))
		den = JG._perfis.get(uid_den, {})
		rep = JG._perfis.get(ru, {})
	else:
		if String(ref.gid) != "":
			uid_den = await JG.uid_do_id(String(ref.gid))
		if uid_den != "":
			den = await JG.perfil_curto(uid_den)
		rep = await JG.perfil_curto(ru)
	if not is_instance_valid(ref.titulo):
		return
	ref.uid_den = uid_den
	ref.den = den
	ref.rep = rep
	var nd := String(den.get("nome", "")) if not den.is_empty() else ""
	var nr := String(rep.get("nome", "")) if not rep.is_empty() else ""
	(ref.titulo as Label).text = String(ref.fmt) % [nd if nd != "" else String(ref.gid), ref.mot]
	(ref.d1 as Label).text = "Denunciado: %s (%s)  ·  %s" % [nd if nd != "" else "?", ref.gid,
		String(den.get("email", "")) if String(den.get("email", "")) != "" else "sem e-mail"]
	(ref.d2 as Label).text = "%s %s (%s)  ·  %s" % [ref.quem, nr if nr != "" else "?", ref.por,
		String(rep.get("email", "")) if String(rep.get("email", "")) != "" else "sem e-mail"]
	if not den.is_empty():
		(ref.foto as TextureRect).texture = load(JG.foto(int(den.pic)))


func _ver(ref: Dictionary) -> void:
	var uid := String(ref.uid_den)
	if uid == "" and String(ref.gid) != "":
		uid = await JG.uid_do_id(String(ref.gid))
	if uid == "":
		sh.aviso("Não achei a conta de %s." % String(ref.gid), UI.AMARELO)
		return
	sh.abrir("res://scripts/ficha.gd", {"uid": uid})


## E-MAIL: escolhe para quem (o denunciado ou quem denunciou) e abre a janela de e-mail da ficha
func _email(ref: Dictionary) -> void:
	var den: Dictionary = ref.den
	var rep: Dictionary = ref.rep
	var d: Control = DLG.abrir(sh, "MANDAR E-MAIL PARA", Vector2(640, 400), "mail")
	var cw: float = d.corpo.size.x
	var y := 4.0
	var opcoes := [[den, "QUEM FOI DENUNCIADO", String(ref.gid), "Aviso da equipe DEADZONE"],
		[rep, "QUEM ESTAVA NA PARTIDA" if bool(ref.auto) else "QUEM DENUNCIOU", String(ref.por),
			"Aviso da equipe DEADZONE" if bool(ref.auto) else "Sobre a sua denúncia"]]
	for o in opcoes:
		var p: Dictionary = o[0]
		var em := String(p.get("email", ""))
		var nome := String(p.get("nome", "")) if String(p.get("nome", "")) != "" else String(o[2])
		var lg := String(p.get("lang", ""))
		var b := UI.botao(d.corpo, "", Vector2(0, y), Vector2(cw, 78), func():
			d.fechar(true)
			load("res://scripts/ficha.gd").abrir_email(sh, em, lg, String(o[3])),
			"escuro", "", 15)
		b.disabled = em == ""
		UI.rotulo(b, String(o[1]), Vector2(18, 10), 12, UI.TEXTO3, 700)
		var nl := UI.rotulo(b, "%s (%s)" % [nome, String(o[2])], Vector2(18, 28), 19, UI.TEXTO, 700)
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UI.caber(nl, cw - 36, 12)
		var el := UI.rotulo(b, em if em != "" else "sem e-mail na conta", Vector2(18, 52), 14, UI.TEXTO2 if em != "" else UI.TEXTO3, 500)
		el.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		y += 90.0
	d.botoes([["FECHAR", "escuro", func(): d.fechar(false)]])


# ---------------- um alerta de acesso ----------------
func _alerta(it: Dictionary, agora: int) -> void:
	var c: Dictionary = it.c
	var w := lista.custom_minimum_size.x
	var h := 84.0
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	lista.add_child(box)
	var nova := int(it.t) > visto_antes
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, h), {"corte": 12.0, "brilho": 0.55 if nova else 0.0,
		"cor_cima": Color("1b1416"), "cor_baixo": Color("121013"), "cor_borda": Color("4a2226")})
	var ib := Panel.new()
	ib.position = Vector2(14, 14)
	ib.size = Vector2(56, 56)
	ib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ib.add_theme_stylebox_override("panel", UI.caixa(Color("3b0c10"), UI.VERMELHO, 10))
	m.add_child(ib)
	UI.icone(ib, "celular", Vector2(12, 12), 32, UI.VERMELHO_CLARO)
	var x0 := 86.0
	var tl := UI.rotulo(m, "Tentaram entrar no painel em outro celular", Vector2(x0, 12), 19, UI.TEXTO, 700)
	UI.caber(tl, w - x0 - 90, 12)
	var cel := String(c.get("nome", ""))
	var sl := UI.rotulo(m, "Celular: %s  ·  %s  ·  %s" % [cel if cel != "" else "desconhecido", UI.data_hora(int(it.t)), UI.ha(int(it.t), agora)],
		Vector2(x0, 46), 14, UI.TEXTO2, 500)
	sl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(sl, w - x0 - 160, 10)
	if nova:
		_selo(m, "NOVO", Vector2(w - 14 - 46 - 12 - 70, 29), UI.VERMELHO_CLARO)
	UI.botao_icone(m, "lixo", Vector2(w - 14 - 46, 19), 46, func(): _apagar(it), UI.VERMELHO_CLARO, true)


func _selo(pai: Node, txt: String, pos: Vector2, cor: Color) -> void:
	UI.selo(pai, txt, pos, cor, 12, 24.0)


func _apagar(it: Dictionary) -> void:
	var den: bool = it.tipo == "den"
	var ok: bool = await DLG.confirmar(sh, "APAGAR NOTIFICAÇÃO", "Apagar esta %s? Não dá para desfazer." % ("denúncia" if den else "notificação de acesso"),
		"APAGAR", "perigo", "lixo")
	if not ok:
		return
	var r: Dictionary = await N.apagar(String(it.doc))
	if int(r.code) != 200:
		sh.aviso("A nuvem recusou (%d)." % int(r.code), UI.VERMELHO_CLARO)
		return
	itens.erase(it)
	sh.aviso("Apagada.", UI.VERDE)
	_mostrar()
