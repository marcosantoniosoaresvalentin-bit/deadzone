## ABA JOGADORES: total, ativos hoje, banidos agora e novos hoje; procurar por ID, nome ou e-mail (abre a ficha do
## jogador); últimos cadastros para abrir rápido.
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const JG = preload("res://scripts/jogo.gd")
const NV = preload("res://scripts/nuvem.gd")

var titulo := "GERENCIAMENTO DE JOGADORES"
var aba := "jogadores"
var info := ""

var sh: Node
var N: Node
var numeros := {}                 # card → Label
var busca: LineEdit
var pesquisar_b: Button
var msg_l: Label
var lista: VBoxContainer
var lista_l: Label
var _ocupado := false


func montar(painel: Node, _d: Dictionary) -> void:
	sh = painel
	N = painel.N
	var w := size.x
	var cw := (w - 3 * 14.0) / 4.0
	var cards := [["total", "Total de jogadores", "jogadores", UI.TEXTO], ["ativos", "Jogaram hoje", "check", UI.VERDE],
		["banidos", "Banidos agora", "banir", UI.VERMELHO_CLARO], ["novos", "Novos hoje", "grafico", UI.AZUL]]
	for i in cards.size():
		var c: Array = cards[i]
		var m := MOLD.nova(self, Vector2(i * (cw + 14.0), 0), Vector2(cw, 112), {"corte": 14.0, "brilho": 0.45,
			"cor_cima": Color("17181d"), "cor_baixo": Color("101114")})
		UI.icone(m, String(c[2]), Vector2(cw * 0.5 - 16, 12), 32, c[3])
		numeros[c[0]] = UI.rotulo(m, "...", Vector2(0, 42), 34, UI.TEXTO, "titulo", cw, HORIZONTAL_ALIGNMENT_CENTER)
		UI.rotulo(m, String(c[1]), Vector2(0, 84), 15, UI.TEXTO2, 500, cw, HORIZONTAL_ALIGNMENT_CENTER)
	# procurar
	var bw := 190.0
	var lw := 150.0
	var fw := w - bw - lw - 26.0
	busca = UI.campo(self, "Digite o ID, o nome ou o e-mail do jogador...", Vector2(0, 128), Vector2(fw, 56), false,
		"search")
	busca.max_length = 120
	busca.text_submitted.connect(func(_t): _procurar())
	pesquisar_b = UI.botao(self, "PESQUISAR", Vector2(fw + 14, 128), Vector2(bw, 56), _procurar, "vermelho", "search")
	UI.botao(self, "LIMPAR", Vector2(fw + 14 + bw + 12, 128), Vector2(lw, 56), _limpar, "escuro", "atualizar")
	# área de baixo: ajuda + últimos cadastros
	var ah := size.y - 198.0
	var caixa := MOLD.nova(self, Vector2(0, 198), Vector2(w, ah), {"corte": 18.0, "cor_cima": Color("121317"),
		"cor_baixo": Color("0c0d10")})
	var lx := 34.0
	var lw2 := 330.0
	var ilu := Control.new()
	ilu.position = Vector2(lx + lw2 * 0.5 - 60, 34)
	ilu.size = Vector2(120, 90)
	ilu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(ilu)
	UI.icone(ilu, "jogadores", Vector2(0, 0), 120, Color("4a4e57"))
	var bola := Panel.new()
	bola.position = Vector2(44, 64)
	bola.size = Vector2(32, 32)
	var bs := StyleBoxFlat.new()
	bs.bg_color = UI.VERMELHO
	bs.set_corner_radius_all(16)
	bs.border_color = Color("121317")
	bs.set_border_width_all(3)
	bola.add_theme_stylebox_override("panel", bs)
	bola.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ilu.add_child(bola)
	UI.rotulo(bola, "i", Vector2(0, 2), 19, Color.WHITE, 800, 32, HORIZONTAL_ALIGNMENT_CENTER)
	msg_l = UI.rotulo(caixa, "", Vector2(lx, 140), 17, UI.TEXTO2, 500, lw2, HORIZONTAL_ALIGNMENT_CENTER)
	_ajuda()
	UI.retangulo(caixa, Vector2(lx + lw2 + 30, 24), Vector2(1, ah - 48), UI.BORDA)
	var rx := lx + lw2 + 60.0
	lista_l = UI.rotulo(caixa, "ÚLTIMOS CADASTROS", Vector2(rx, 20), 15, UI.TEXTO3, 700)
	var rol := UI.rolagem(caixa, Vector2(rx, 48), Vector2(w - rx - 24, ah - 64))
	lista = VBoxContainer.new()
	lista.custom_minimum_size.x = w - rx - 34
	lista.add_theme_constant_override("separation", 6)
	rol.add_child(lista)
	atualizar()


func _ajuda() -> void:
	msg_l.text = "Pesquise pelo ID (DZ-XXXXXX), pelo nome ou pelo e-mail para ver tudo do jogador."
	msg_l.add_theme_color_override("font_color", UI.TEXTO2)


func atualizar() -> void:
	for k in numeros:
		(numeros[k] as Label).text = "..."
	_recentes()
	var agora: int = N.agora()
	# os quatro números ao mesmo tempo
	var rs: Array = await N.juntos([
		func(): return await N.contar("perfis"),
		func(): return await N.contar("ativos", NV.filtro("dia", "EQUAL", UI.dia_br(agora))),
		func(): return await JG.banidos_agora(),
		func(): return await N.contar("ids", NV.filtro("t", "GREATER_THAN_OR_EQUAL", {"_ts": UI.meia_noite(agora)}))])
	var total := int(rs[0])
	_num("total", total)
	_num("ativos", int(rs[1]))
	_num("banidos", int(rs[2]))
	_num("novos", int(rs[3]))
	info = "Total de jogadores: %s" % (UI.num(total) if total >= 0 else "—")
	if is_instance_valid(sh) and visible:
		sh.barra()


func _num(k: String, n: int) -> void:
	if numeros.has(k):
		(numeros[k] as Label).text = UI.num(n) if n >= 0 else "—"


func _recentes() -> void:
	lista_l.text = "ÚLTIMOS CADASTROS"
	var rec: Array = await JG.recentes(6)
	_linhas(rec, "Nenhum cadastro ainda.")


## a lista da direita: últimos cadastros ou o resultado de uma busca com vários nomes ([{"uid", "id", "t"?, "nome"?}])
func _linhas(rec: Array, vazio: String) -> void:
	for c in lista.get_children():
		c.queue_free()
	if rec.is_empty():
		UI.rotulo(lista, vazio, Vector2.ZERO, 15, UI.TEXTO3, 500)
		return
	var agora: int = N.agora()
	var nomes := []
	for e in rec:
		var linha := Control.new()
		linha.custom_minimum_size = Vector2(lista.custom_minimum_size.x, 48)
		linha.mouse_filter = Control.MOUSE_FILTER_PASS
		lista.add_child(linha)
		var m := MOLD.nova(linha, Vector2.ZERO, Vector2(lista.custom_minimum_size.x, 48), {"corte": 8.0,
			"cor_cima": Color("17181d"), "cor_baixo": Color("131418")})
		var foto := UI.imagem(m, JG.foto(0), Vector2(8, 6), Vector2(36, 36))
		var nome := UI.rotulo(m, String(e.get("nome", "")) if String(e.get("nome", "")) != "" else String(e.id), Vector2(56, 5), 17, UI.TEXTO, 600)
		nome.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UI.rotulo(m, String(e.id) + ("  ·  " + UI.ha(int(e.t), agora) if int(e.get("t", 0)) > 0 else ""), Vector2(56, 26), 13, UI.TEXTO3, 500)
		UI.icone(m, "seta", Vector2(m.size.x - 34, 14), 20, UI.TEXTO3)
		var uid := String(e.uid)
		var gid := String(e.get("id", ""))
		var b := UI.toque(m, func(): _abrir(uid, gid))
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		nomes.append([uid, nome, foto])
	# nomes e fotos de todos num pedido só
	var ps: Dictionary = await JG.perfis_curtos(nomes.map(func(x): return String(x[0])))
	for x in nomes:
		var p: Dictionary = ps.get(String(x[0]), {})
		if not is_instance_valid(x[1]):
			return
		if not p.is_empty():
			(x[1] as Label).text = String(p.nome) if String(p.nome) != "" else String(p.id)
			(x[2] as TextureRect).texture = load(JG.foto(int(p.pic)))


func _procurar() -> void:
	if _ocupado:
		return
	UI.teclado_fora()
	_ocupado = true
	pesquisar_b.disabled = true
	msg_l.text = "Procurando..."
	msg_l.add_theme_color_override("font_color", UI.TEXTO2)
	var r: Dictionary = await JG.procurar(busca.text)
	_ocupado = false
	pesquisar_b.disabled = false
	if r.has("lista"):
		msg_l.text = "%d jogadores com esse nome: toque em um deles na lista." % (r.lista as Array).size()
		msg_l.add_theme_color_override("font_color", UI.AMARELO)
		lista_l.text = "RESULTADOS DA BUSCA"
		_linhas(r.lista, "")
		return
	if r.has("erro") or String(r.get("uid", "")) == "":
		msg_l.text = String(r.get("erro", "Jogador não encontrado."))
		msg_l.add_theme_color_override("font_color", UI.VERMELHO_CLARO)
		return
	_ajuda()
	_abrir(String(r.uid), String(r.get("id", "")), r.get("perfil", {}))


## perfil: os campos que a busca já trouxe (a ficha não lê de novo)
func _abrir(uid: String, gid := "", perfil := {}) -> void:
	if uid != "":
		sh.abrir("res://scripts/ficha.gd", {"uid": uid, "id": gid, "perfil": perfil})


func _limpar() -> void:
	busca.text = ""
	_ajuda()
	UI.teclado_fora()
	if lista_l.text != "ÚLTIMOS CADASTROS":
		_recentes()


func ao_voltar() -> void:
	atualizar()
