## ABA SUPORTE: as mensagens dos jogadores (1 por semana: pergunta nas Configurações ou contestação na tela de
## banimento). Outras línguas chegam traduzidas para o português, com a língua marcada. Tocar abre a mensagem para
## responder (a resposta vai na língua do jogador).
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const JG = preload("res://scripts/jogo.gd")
const NV = preload("res://scripts/nuvem.gd")

const MAX_DOCS := 300

var titulo := "SUPORTE AOS JOGADORES"
var aba := "suporte"
var info := ""

var sh: Node
var N: Node
var estado := "esperando"         # esperando | respondidas | todas
var tipo := ""                    # "" | pergunta | recurso
var docs: Array = []
var lista: VBoxContainer
var msg_l: Label
var g_estado := {}
var g_tipo := {}
var _carregando := false


## quantas mensagens dos últimos 60 dias ainda não têm resposta (-1 = não deu)
static func contar_pendentes(n: Node) -> int:
	var desde: int = n.agora() - 60 * 86400
	var q := {"from": [{"collectionId": "suporte"}], "where": NV.filtro("t", "GREATER_THAN_OR_EQUAL", desde),
		"select": {"fields": [{"fieldPath": "resp_t"}]}, "limit": 1000}
	var r: Dictionary = await n.consultar(q)
	if int(r.code) != 200:
		return -1
	var c := 0
	for d in r.docs:
		if int((d.campos as Dictionary).get("resp_t", 0)) <= 0:
			c += 1
	return c


func montar(painel: Node, _d: Dictionary) -> void:
	sh = painel
	N = painel.N
	var w := size.x
	g_estado = _chips(Vector2(0, 0), [["esperando", "AGUARDANDO"], ["respondidas", "RESPONDIDAS"], ["todas", "TODAS"]],
		estado, func(v):
			estado = v
			_mostrar())
	g_tipo = _chips(Vector2(470, 0), [["", "TUDO"], ["pergunta", "PERGUNTAS"], ["recurso", "CONTESTAÇÕES"]], tipo, func(v):
		tipo = v
		_mostrar())
	msg_l = UI.rotulo(self, "", Vector2(w - 200, 14), 15, UI.TEXTO2, 500, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	var rol := UI.rolagem(self, Vector2(0, 60), Vector2(w, size.y - 60))
	lista = VBoxContainer.new()
	lista.custom_minimum_size.x = w - 12
	lista.add_theme_constant_override("separation", 8)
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
	var q := {"from": [{"collectionId": "suporte"}], "orderBy": [{"field": {"fieldPath": "t"}, "direction": "DESCENDING"}],
		"limit": MAX_DOCS}
	var r: Dictionary = await N.consultar(q)
	_carregando = false
	if int(r.code) != 200:
		msg_l.text = "Sem resposta da nuvem."
		return
	docs = r.docs
	var esp := 0
	for d in docs:
		if int(d.campos.get("resp_t", 0)) <= 0:
			esp += 1
	info = "%d aguardando resposta" % esp
	if visible:
		sh.barra()
	_mostrar()
	_traduzir_faltando()


func _filtrados() -> Array:
	var out := []
	for d in docs:
		var c: Dictionary = d.campos
		var resp := int(c.get("resp_t", 0)) > 0
		if estado == "esperando" and resp:
			continue
		if estado == "respondidas" and not resp:
			continue
		if tipo != "" and String(c.get("tipo", "pergunta")) != tipo:
			continue
		out.append(d)
	return out


func _mostrar() -> void:
	for c in lista.get_children():
		c.queue_free()
	var l := _filtrados()
	msg_l.text = "%d na lista" % l.size()
	if l.is_empty():
		var v := UI.rotulo(lista, "Nenhuma mensagem aqui.", Vector2.ZERO, 17, UI.TEXTO3, 500, lista.custom_minimum_size.x,
			HORIZONTAL_ALIGNMENT_CENTER)
		v.custom_minimum_size.y = 120
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	var agora: int = N.agora()
	for d in l:
		_linha(d, agora)


func _linha(d: Dictionary, agora: int) -> void:
	var c: Dictionary = d.campos
	var w := lista.custom_minimum_size.x
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, 92)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	lista.add_child(box)
	var resp := int(c.get("resp_t", 0)) > 0
	var rec := String(c.get("tipo", "")) == "recurso"
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, 92), {"corte": 12.0, "brilho": 0.0 if resp else 0.4,
		"cor_cima": Color("17181d"), "cor_baixo": Color("111216")})
	var b := UI.toque(m, func(): sh.abrir("res://scripts/ticket.gd", {"id": String(d.id)}))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	_selo(m, "CONTESTAÇÃO" if rec else "PERGUNTA", Vector2(16, 14), UI.VERMELHO_CLARO if rec else UI.AZUL)
	var nm := UI.rotulo(m, String(c.get("nome", "Jogador")), Vector2(150, 10), 19, UI.TEXTO, "titulo")
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(nm, 240, 12)
	var lg := String(c.get("lang", "pt"))
	var sub := "%s  ·  %s  ·  %s" % [String(c.get("id", "")), JG.lingua(lg), UI.ha(int(c.get("t", 0)), agora)]
	UI.rotulo(m, sub, Vector2(400, 16), 13, UI.TEXTO3, 700)
	_selo(m, "RESPONDIDA" if resp else "AGUARDANDO", Vector2(w - 150, 14), UI.VERDE if resp else UI.AMARELO)
	var txt := String(c.get("pt", "")) if lg != "pt" and String(c.get("pt", "")) != "" else String(c.get("texto", ""))
	var tl := UI.rotulo(m, txt.replace("\n", " "), Vector2(16, 52), 16, UI.TEXTO2, 500)
	tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tl.clip_text = true
	tl.size.x = w - 60
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.icone(m, "seta", Vector2(w - 38, 52), 20, UI.TEXTO3)


func _selo(pai: Node, txt: String, pos: Vector2, cor: Color) -> void:
	UI.selo(pai, txt, pos, cor, 12, 26.0)


## traduz para o português as mensagens de outras línguas que ainda não têm tradução (e guarda na nuvem)
func _traduzir_faltando() -> void:
	var por_lingua := {}
	for d in docs:
		var c: Dictionary = d.campos
		var lg := String(c.get("lang", "pt"))
		if lg == "" or lg == "pt" or String(c.get("pt", "")) != "":
			continue
		if not por_lingua.has(lg):
			por_lingua[lg] = []
		if (por_lingua[lg] as Array).size() < 20:
			(por_lingua[lg] as Array).append(d)
	var mudou := false
	for lg in por_lingua:
		var l: Array = por_lingua[lg]
		var textos := []
		for d in l:
			textos.append(String(d.campos.get("texto", "")))
		var tr: Array = await N.traduzir(textos, "pt", lg)
		if tr.size() != l.size():
			continue
		for i in l.size():
			var t := String(tr[i]).strip_edges()
			if t == "":
				continue
			l[i].campos["pt"] = t
			mudou = true
			N.gravar("suporte/" + String(l[i].id), {"pt": t.left(2000)}, ["pt"], true)
	if mudou and is_inside_tree():
		_mostrar()


func ao_voltar() -> void:
	atualizar()
