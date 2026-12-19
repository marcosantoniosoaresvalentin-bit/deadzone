## ABA BANIDOS: todos os banimentos (da equipe e do anti-trapaça do jogo), um por jogador. Ordem (mais novos / mais
## antigos), categoria e "só valendo". Tocar abre a ficha; PERDOAR tira o banimento na hora.
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const JG = preload("res://scripts/jogo.gd")
const DLG = preload("res://scripts/dialogo.gd")

const MAX_DOCS := 600
const LOTE := 25                 # nomes e fotos: tantas linhas por pedido

var titulo := "JOGADORES BANIDOS"
var aba := "banidos"
var info := ""

var sh: Node
var N: Node
var novos := true                 # mais novos primeiro
var so_ativos := true
var cat := ""                     # "" = todas
var grupos: Array = []            # [{"id", "uid", "docs": [{alvo, d}], "d": o mais novo, "vale": bool, "t"}]
var lista: VBoxContainer
var rol: ScrollContainer
var ordem_b: Button
var ativos_b: Button
var cat_b: OptionButton
var msg_l: Label
var _carregando := false


func montar(painel: Node, _d: Dictionary) -> void:
	sh = painel
	N = painel.N
	var w := size.x
	ordem_b = UI.botao(self, "", Vector2(0, 0), Vector2(210, 50), _trocar_ordem, "escuro", "ordem", 15)
	ativos_b = UI.botao(self, "", Vector2(222, 0), Vector2(190, 50), _trocar_ativos, "escuro", "filtro", 15)
	cat_b = OptionButton.new()
	cat_b.position = Vector2(424, 0)
	cat_b.size = Vector2(300, 50)
	cat_b.focus_mode = Control.FOCUS_NONE
	cat_b.add_theme_font_override("font", UI.fonte(700))
	cat_b.add_theme_font_size_override("font_size", 15)
	for k in ["normal", "hover", "pressed"]:
		var sb := UI.caixa(UI.PAINEL2, UI.BORDA_CLARA, 8)
		sb.content_margin_left = 16
		cat_b.add_theme_stylebox_override(k, sb)
	cat_b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	cat_b.add_theme_color_override("font_color", UI.TEXTO)
	var pop := cat_b.get_popup()
	pop.add_theme_font_override("font", UI.fonte(500))
	pop.add_theme_font_size_override("font_size", 20)
	var ps := UI.caixa(Color("17191e"), UI.BORDA_CLARA, 8)
	ps.set_content_margin_all(10)
	pop.add_theme_stylebox_override("panel", ps)
	pop.add_theme_constant_override("v_separation", 18)
	var cats := [["", "Todas as categorias"], ["auto", "Anti-trapaça do jogo"]]
	for k in JG.CATEGORIAS:
		cats.append([k, JG.CATEGORIAS[k]])
	for i in cats.size():
		cat_b.add_item(String(cats[i][1]), i)
		cat_b.set_item_metadata(i, cats[i][0])
	cat_b.item_selected.connect(func(i):
		cat = String(cat_b.get_item_metadata(i))
		_mostrar())
	add_child(cat_b)
	msg_l = UI.rotulo(self, "", Vector2(740, 15), 15, UI.TEXTO2, 500, w - 740, HORIZONTAL_ALIGNMENT_RIGHT)
	rol = UI.rolagem(self, Vector2(0, 64), Vector2(w, size.y - 64))
	lista = VBoxContainer.new()
	lista.custom_minimum_size.x = w - 12
	lista.add_theme_constant_override("separation", 8)
	rol.add_child(lista)
	_botoes()
	atualizar()


func _botoes() -> void:
	ordem_b.text = "MAIS NOVOS" if novos else "MAIS ANTIGOS"
	ativos_b.text = "SÓ VALENDO" if so_ativos else "TODOS"
	var on := UI.caixa(Color("3b0c10"), UI.VERMELHO, 8)
	var off := UI.caixa(UI.PAINEL2, UI.BORDA_CLARA, 8)
	for k in ["normal", "hover", "pressed"]:
		ativos_b.add_theme_stylebox_override(k, on if so_ativos else off)


func _trocar_ordem() -> void:
	novos = not novos
	_botoes()
	_mostrar()


func _trocar_ativos() -> void:
	so_ativos = not so_ativos
	_botoes()
	_mostrar()


func atualizar() -> void:
	if _carregando:
		return
	_carregando = true
	msg_l.text = "Carregando..."
	var q := {"from": [{"collectionId": "bans"}], "orderBy": [{"field": {"fieldPath": "t"}, "direction": "DESCENDING"}],
		"limit": MAX_DOCS}
	var r: Dictionary = await N.consultar(q)
	_carregando = false
	if int(r.code) != 200:
		msg_l.text = "Sem resposta da nuvem."
		return
	var agora: int = N.agora()
	var por_id := {}
	for doc in r.docs:
		var d: Dictionary = doc.campos
		var k := String(d.get("id", ""))
		if k == "":
			k = String(doc.id)
		if not por_id.has(k):
			por_id[k] = {"id": String(d.get("id", "")), "uid": "", "docs": [], "d": d, "vale": false, "t": int(d.get("t", 0))}
		var g: Dictionary = por_id[k]
		(g.docs as Array).append({"alvo": String(doc.id), "d": d})
		if String(doc.id).begins_with("c_"):
			g.uid = String(doc.id).substr(2)
		if JG.ativo(d, agora):
			if not g.vale:
				g.d = d               # o que vale é o que aparece
			g.vale = true
		if int(d.get("t", 0)) > int(g.t):
			g.t = int(d.get("t", 0))
	grupos = por_id.values()
	var n_vale := 0
	for g in grupos:
		if g.vale:
			n_vale += 1
	info = "%s banidos agora" % UI.num(n_vale)
	if visible:
		sh.barra()
	_mostrar()


func _mostrar() -> void:
	for c in lista.get_children():
		c.queue_free()
	var l := []
	for g in grupos:
		if so_ativos and not g.vale:
			continue
		if cat != "" and JG.categoria(g.d) != cat:
			continue
		l.append(g)
	l.sort_custom(func(a, b): return int(a.t) > int(b.t) if novos else int(a.t) < int(b.t))
	msg_l.text = "%d na lista" % l.size()
	if l.is_empty():
		var vazio := UI.rotulo(lista, "Nenhum banimento com esses filtros.", Vector2.ZERO, 17, UI.TEXTO3, 500,
			lista.custom_minimum_size.x, HORIZONTAL_ALIGNMENT_CENTER)
		vazio.custom_minimum_size.y = 120
		vazio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	var agora: int = N.agora()
	var faltam := []
	for g in l.slice(0, 120):
		faltam.append(_linha(g, agora))
	# nomes e fotos (do perfil): de LOTE em LOTE linhas, cada lote num pedido só (as de cima aparecem primeiro)
	for i in range(0, faltam.size(), LOTE):
		var parte: Array = faltam.slice(i, i + LOTE)
		var sem_uid := []
		for x in parte:
			var g: Dictionary = x[0]
			if String(g.uid) == "" and String(g.id) != "":
				sem_uid.append(String(g.id))
		if not sem_uid.is_empty():
			var us: Dictionary = await JG.uids_dos_ids(sem_uid)
			for x in parte:
				var g: Dictionary = x[0]
				if String(g.uid) == "" and us.has(String(g.id)):
					g.uid = String(us[String(g.id)])
		var ps: Dictionary = await JG.perfis_curtos(parte.map(func(x): return String(x[0].uid)))
		for x in parte:
			if not is_instance_valid(x[1]):
				return
			var g: Dictionary = x[0]
			var p: Dictionary = ps.get(String(g.uid), {})
			if not p.is_empty():
				(x[1] as Label).text = String(p.nome) if String(p.nome) != "" else String(g.id)
				(x[2] as TextureRect).texture = load(JG.foto(int(p.pic)))


func _linha(g: Dictionary, agora: int) -> Array:
	var w := lista.custom_minimum_size.x
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, 86)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	lista.add_child(box)
	var d: Dictionary = g.d
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, 86), {"corte": 12.0, "brilho": 0.35 if g.vale else 0.0,
		"cor_cima": Color("17181d"), "cor_baixo": Color("111216"), "cor_borda": UI.BORDA})
	var abrir := UI.toque(m, func(): _abrir(g))
	abrir.mouse_filter = Control.MOUSE_FILTER_PASS
	var foto := UI.imagem(m, JG.foto(0), Vector2(14, 14), Vector2(58, 58))
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var nome := UI.rotulo(m, String(g.id) if String(g.id) != "" else "Aparelho", Vector2(86, 10), 19, UI.TEXTO, "titulo")
	nome.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.rotulo(m, String(g.id), Vector2(86, 40), 13, UI.TEXTO3, 700)
	var c := JG.categoria(d)
	var cor := UI.AZUL if c == "auto" else UI.VERMELHO_CLARO
	_selo(m, JG.nome_categoria(c).to_upper(), Vector2(260, 12), cor)
	var ate := int(d.get("ate", 0))
	var est := ("PARA SEMPRE" if ate <= 0 else "ATÉ " + UI.data(ate)) if g.vale else "NÃO VALE MAIS"
	_selo(m, est, Vector2(260, 46), UI.VERMELHO_CLARO if g.vale else UI.TEXTO3)
	var mx := 480.0
	var mot := UI.rotulo(m, JG.motivo(d), Vector2(mx, 12), 16, UI.TEXTO, 500)
	mot.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(mot, w - mx - 170, 11)
	var alvos := []
	for x in g.docs:
		var a := String(x.alvo)
		var nm := "conta" if a.begins_with("c_") else ("e-mail" if a.begins_with("e_") else "aparelho")
		if not alvos.has(nm):
			alvos.append(nm)
	var sub := "%s  ·  %s  ·  %s" % [UI.data_hora(int(g.t)), ", ".join(alvos), "pode contestar" if bool(d.get("rec", false)) else "sem contestação"]
	var sl := UI.rotulo(m, sub, Vector2(mx, 46), 13, UI.TEXTO3, 600)
	UI.caber(sl, w - mx - 170, 9)
	if g.vale:
		UI.botao(m, "PERDOAR", Vector2(w - 150, 18), Vector2(136, 50), func(): _perdoar(g), "verde", "perdoar", 15)
	else:
		UI.icone(m, "seta", Vector2(w - 44, 32), 22, UI.TEXTO3)
	return [g, nome, foto]


func _selo(pai: Node, txt: String, pos: Vector2, cor: Color) -> void:
	UI.selo(pai, txt, pos, cor, 12, 26.0, 210.0)


func _abrir(g: Dictionary) -> void:
	var uid := String(g.uid)
	if uid == "" and String(g.id) != "":
		uid = await JG.uid_do_id(String(g.id))
	if uid == "":
		sh.aviso("Banimento só do aparelho: não tem conta ligada.", UI.AMARELO)
		return
	sh.abrir("res://scripts/ficha.gd", {"uid": uid, "aba": "banidos"})


func _perdoar(g: Dictionary) -> void:
	var nome := String(g.id) if String(g.id) != "" else "este aparelho"
	var ok: bool = await DLG.confirmar(sh, "PERDOAR " + nome, "Tirar o banimento de %s? A conta, o e-mail e o aparelho voltam a poder jogar." % nome,
		"PERDOAR", "verde", "perdoar")
	if not ok:
		return
	var e: String = await JG.perdoar({"bans": g.docs})
	if e != "":
		sh.aviso(e, UI.VERMELHO_CLARO)
		return
	sh.aviso("Banimento retirado.", UI.VERDE)
	atualizar()


func ao_voltar() -> void:
	atualizar()
