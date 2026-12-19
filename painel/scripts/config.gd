## CONFIGURAÇÕES (a engrenagem): os pacotes da RECARGA da loja do jogo (quantidade, bônus e preço de cada pacote de
## Moedas DZ e de dinheiro), este celular (ligado ao painel) e sair. Os preços vão para config/recarga na nuvem; o
## jogo lê quando abre e confere do mesmo jeito (shop.gd pacotes_ok): 1 a 5 pacotes, quantidade 1 a 10.000.000,
## bônus 0 a 500 % e preço "4,99".
extends Control

const UI = preload("res://scripts/ui.gd")
const MOLD = preload("res://scripts/moldura.gd")
const DLG = preload("res://scripts/dialogo.gd")

const PACOTES_MAX := 5
const FABRICA := {
	"dz": [[100, 0, "4,99"], [500, 10, "19,99"], [1000, 20, "34,99"], [5000, 35, "99,99"], [10000, 50, "199,99"]],
	"din": [[1000, 0, "2,99"], [5000, 10, "9,99"], [12000, 20, "19,99"], [30000, 35, "49,99"], [75000, 50, "99,99"]],
}

var titulo := "CONFIGURAÇÕES"
var aba := ""
var info := ""

var sh: Node
var N: Node
var rol: ScrollContainer
var col: VBoxContainer
var colunas := {}                 # "dz"/"din" → {"caixa": Control, "linhas": [[qtd, bonus, preco]: LineEdit], "mais": Button}
var pacotes := {"dz": [], "din": []}
var nota_l: Label
var erro_l: Label
var salvar_b: Button
var _ocupado := false


func montar(painel: Node, _d: Dictionary) -> void:
	sh = painel
	N = painel.N
	info = "DZ Painel " + String(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	rol = UI.rolagem(self, Vector2.ZERO, size)
	col = VBoxContainer.new()
	col.custom_minimum_size.x = size.x - 12
	col.add_theme_constant_override("separation", 16)
	rol.add_child(col)
	_recarga()
	_celular()
	atualizar()


func atualizar() -> void:
	if _ocupado:
		return
	nota_l.text = "Carregando os preços da nuvem..."
	nota_l.add_theme_color_override("font_color", UI.TEXTO2)
	var r: Dictionary = await N.ler("config/recarga")
	if not is_inside_tree():
		return
	var achou := 0
	pacotes = {"dz": FABRICA.dz.duplicate(true), "din": FABRICA.din.duplicate(true)}
	if int(r.code) == 200:
		for k in ["dz", "din"]:
			var l = JSON.parse_string(String(r.campos.get(k, "")))
			if _ok(l) == "":
				var L := []
				for e in l:
					L.append([int(e[0]), int(e[1]), String(e[2])])
				pacotes[k] = L
				achou += 1
		var t := int(r.campos.get("t", 0))
		nota_l.text = ("Preços da equipe na nuvem" + (" · salvos em " + UI.data_hora(t) if t > 0 else "")) if achou > 0 \
			else "A nuvem tem preços com erro: o jogo usa os de fábrica."
	elif int(r.code) == 404:
		nota_l.text = "A nuvem ainda não tem preços da equipe: o jogo usa os de fábrica (mostrados aqui)."
	else:
		nota_l.text = "Sem resposta da nuvem: mostrando os preços de fábrica."
		nota_l.add_theme_color_override("font_color", UI.AMARELO)
	for k in ["dz", "din"]:
		_preencher(k)
	erro_l.text = ""


# ================= RECARGA =================
func _recarga() -> void:
	var w := col.custom_minimum_size.x
	var cab := _cabecalho("RECARGA DA LOJA", "coin")
	nota_l = UI.rotulo(cab, "", Vector2(260, 8), 14, UI.TEXTO2, 500, w - 260, HORIZONTAL_ALIGNMENT_RIGHT)
	var cw := (w - 16.0) * 0.5
	var h := 92.0 + PACOTES_MAX * 56.0 + 64.0
	var linha := Control.new()
	linha.custom_minimum_size = Vector2(w, h)
	linha.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(linha)
	_coluna(linha, "dz", "MOEDAS DZ", "res://assets/arte/moeda_dz.png", Vector2(0, 0), Vector2(cw, h))
	_coluna(linha, "din", "DINHEIRO DO JOGO", "res://assets/arte/dinheiro.png", Vector2(cw + 16, 0), Vector2(cw, h))
	var pe := Control.new()
	pe.custom_minimum_size = Vector2(w, 64)
	pe.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(pe)
	erro_l = UI.rotulo(pe, "", Vector2(0, 4), 15, UI.VERMELHO_CLARO, 600, w - 560)
	UI.botao(pe, "PREÇOS DE FÁBRICA", Vector2(w - 540, 0), Vector2(250, 56), _fabrica, "escuro", "restore", 15)
	salvar_b = UI.botao(pe, "SALVAR PREÇOS", Vector2(w - 278, 0), Vector2(278, 56), _salvar, "vermelho", "check", 17)
	var dica := UI.rotulo(col, "Os jogadores veem os preços novos na RECARGA da próxima vez que abrirem o jogo. O preço é só o que aparece no botão: a compra com dinheiro de verdade continua EM BREVE.",
		Vector2.ZERO, 13, UI.TEXTO3, 500, w)
	dica.custom_minimum_size.x = w


func _cabecalho(txt: String, icone_nome: String) -> Control:
	var w := col.custom_minimum_size.x
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 34)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(c)
	UI.icone(c, icone_nome, Vector2(0, 4), 24, UI.VERMELHO_CLARO)
	UI.rotulo(c, txt, Vector2(34, 0), 22, UI.TEXTO, "titulo")
	return c


func _coluna(pai: Control, tipo: String, nome: String, img: String, pos: Vector2, tam: Vector2) -> void:
	var m := MOLD.nova(pai, pos, tam, {"corte": 14.0, "brilho": 0.45, "cor_cima": Color("17181d"), "cor_baixo": Color("101115")})
	UI.imagem(m, img, Vector2(16, 12), Vector2(40, 40))
	UI.rotulo(m, nome, Vector2(66, 18), 19, UI.TEXTO, "titulo")
	var x := 16.0
	var larg := _larguras(tam.x)
	for i in 3:
		UI.rotulo(m, ["QUANTIDADE", "BÔNUS %", "PREÇO (R$)"][i], Vector2(x, 64), 12, UI.TEXTO3, 700)
		x += larg[i] + 8.0
	var caixa := Control.new()
	caixa.position = Vector2(16, 86)
	caixa.size = Vector2(tam.x - 32, PACOTES_MAX * 56.0)
	caixa.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(caixa)
	var mais := UI.botao(m, "ADICIONAR PACOTE", Vector2(16, tam.y - 16 - 46), Vector2(tam.x - 32, 46),
		func(): _mais(tipo), "contorno", "plus", 15)
	colunas[tipo] = {"caixa": caixa, "linhas": [], "mais": mais}


func _larguras(w: float) -> Array:
	var livre := w - 32.0 - 46.0 - 24.0
	return [livre * 0.4, livre * 0.24, livre * 0.36]


func _preencher(tipo: String) -> void:
	var cl: Dictionary = colunas[tipo]
	var caixa: Control = cl.caixa
	for c in caixa.get_children():
		c.queue_free()
	cl.linhas = []
	var larg := _larguras(caixa.size.x + 32.0)
	var y := 0.0
	for i in (pacotes[tipo] as Array).size():
		var e: Array = pacotes[tipo][i]
		var x := 0.0
		var campos := []
		for k in 3:
			var f := UI.campo(caixa, ["1000", "0", "4,99"][k], Vector2(x, y), Vector2(larg[k], 48))
			f.text = UI.num(int(e[0])) if k == 0 else (str(int(e[1])) if k == 1 else String(e[2]))
			f.max_length = [11, 3, 8][k]
			f.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER if k < 2 else LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
			f.alignment = HORIZONTAL_ALIGNMENT_CENTER
			f.text_changed.connect(func(_t): erro_l.text = "")
			campos.append(f)
			x += larg[k] + 8.0
		var idx := i
		var rm := UI.botao_icone(caixa, "lixo", Vector2(x, y + 1), 46, func(): _tirar(tipo, idx), UI.TEXTO2, true)
		rm.disabled = (pacotes[tipo] as Array).size() <= 1
		cl.linhas.append(campos)
		y += 56.0
	(cl.mais as Button).disabled = (pacotes[tipo] as Array).size() >= PACOTES_MAX


## lê o que está escrito nos campos (para não perder o que foi digitado ao tirar/pôr um pacote)
func _ler_campos(tipo: String) -> Array:
	var L := []
	for campos in colunas[tipo].linhas:
		L.append([_inteiro((campos[0] as LineEdit).text), _inteiro((campos[1] as LineEdit).text), _preco((campos[2] as LineEdit).text)])
	return L


func _mais(tipo: String) -> void:
	pacotes[tipo] = _ler_campos(tipo)
	if (pacotes[tipo] as Array).size() >= PACOTES_MAX:
		return
	var ult: Array = (pacotes[tipo] as Array).back() if not (pacotes[tipo] as Array).is_empty() else [100, 0, "4,99"]
	(pacotes[tipo] as Array).append([maxi(1, int(ult[0]) * 2), mini(500, int(ult[1]) + 10), String(ult[2])])
	_preencher(tipo)


func _tirar(tipo: String, i: int) -> void:
	pacotes[tipo] = _ler_campos(tipo)
	if (pacotes[tipo] as Array).size() <= 1:
		return
	(pacotes[tipo] as Array).remove_at(i)
	_preencher(tipo)


func _fabrica() -> void:
	var ok: bool = await DLG.confirmar(sh, "PREÇOS DE FÁBRICA", "Trocar o que está na tela pelos pacotes e preços de fábrica? Só vale para o jogo depois de SALVAR.",
		"TROCAR", "vermelho", "restore")
	if not ok:
		return
	pacotes = {"dz": FABRICA.dz.duplicate(true), "din": FABRICA.din.duplicate(true)}
	for k in ["dz", "din"]:
		_preencher(k)
	erro_l.add_theme_color_override("font_color", UI.AMARELO)
	erro_l.text = "Preços de fábrica na tela. Toque em SALVAR PREÇOS para valer no jogo."


func _salvar() -> void:
	if _ocupado:
		return
	var novo := {}
	for k in ["dz", "din"]:
		var L := _ler_campos(k)
		var e := _ok(L)
		if e != "":
			erro_l.add_theme_color_override("font_color", UI.VERMELHO_CLARO)
			erro_l.text = ("Moedas DZ: " if k == "dz" else "Dinheiro: ") + e
			return
		novo[k] = L
	var txt := "Os jogadores vão ver estes pacotes na RECARGA:\n\nMoedas DZ: %s\nDinheiro: %s" % [_resumo(novo.dz), _resumo(novo.din)]
	var ok: bool = await DLG.confirmar(sh, "SALVAR PREÇOS", txt, "SALVAR", "vermelho", "coin")
	if not ok:
		return
	_ocupado = true
	salvar_b.disabled = true
	erro_l.add_theme_color_override("font_color", UI.TEXTO2)
	erro_l.text = "Salvando..."
	var r: Dictionary = await N.gravar("config/recarga", {"dz": JSON.stringify(novo.dz), "din": JSON.stringify(novo.din), "t": N.agora()})
	_ocupado = false
	if not is_inside_tree():
		return
	salvar_b.disabled = false
	if int(r.code) != 200:
		erro_l.add_theme_color_override("font_color", UI.VERMELHO_CLARO)
		erro_l.text = "A nuvem recusou (%d). Tente de novo." % int(r.code)
		return
	pacotes = novo
	erro_l.text = ""
	sh.aviso("Preços salvos. Valem no jogo na próxima vez que o jogador abrir.", UI.VERDE)
	atualizar()


static func _resumo(L: Array) -> String:
	var p := []
	for e in L:
		p.append("%s%s por R$ %s" % [UI.num(int(e[0])), (" +%d%%" % int(e[1])) if int(e[1]) > 0 else "", String(e[2])])
	return ", ".join(p)


## confere como o jogo (shop.gd pacotes_ok): "" = certo, senão o que está errado
static func _ok(L) -> String:
	if not (L is Array) or (L as Array).is_empty():
		return "precisa de pelo menos 1 pacote."
	if (L as Array).size() > PACOTES_MAX:
		return "no máximo %d pacotes." % PACOTES_MAX
	var re := RegEx.create_from_string("^\\d{1,5},\\d{2}$")
	var i := 0
	for e in L:
		i += 1
		if not (e is Array) or (e as Array).size() != 3 or not (e[2] is String):
			return "pacote %d com erro." % i
		if int(e[0]) < 1 or int(e[0]) > 10000000:
			return "pacote %d: a quantidade vai de 1 a 10.000.000." % i
		if int(e[1]) < 0 or int(e[1]) > 500:
			return "pacote %d: o bônus vai de 0 a 500 %%." % i
		if re.search(String(e[2])) == null or String(e[2]) == "0,00":
			return "pacote %d: preço como 4,99." % i
	return ""


static func _inteiro(t: String) -> int:
	var s := ""
	for ch in t:
		if ch >= "0" and ch <= "9":
			s += ch
	return int(s.left(9)) if s != "" else -1


## "4.99" → "4,99"; "5" → "5,00"; "5,9" → "5,90" (o resto fica como está e a conferência avisa)
static func _preco(t: String) -> String:
	var s := t.strip_edges().replace("R$", "").strip_edges().replace(".", ",")
	if RegEx.create_from_string("^\\d{1,5}$").search(s) != null:
		return s + ",00"
	if RegEx.create_from_string("^\\d{1,5},\\d$").search(s) != null:
		return s + "0"
	return s


# ================= ESTE CELULAR =================
func _celular() -> void:
	var w := col.custom_minimum_size.x
	_cabecalho("ESTE CELULAR", "celular")
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, 176)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(box)
	var m := MOLD.nova(box, Vector2.ZERO, Vector2(w, 176), {"corte": 14.0, "brilho": 0.45, "cor_cima": Color("17181d"),
		"cor_baixo": Color("101115")})
	var ib := Panel.new()
	ib.position = Vector2(18, 18)
	ib.size = Vector2(64, 64)
	ib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ib.add_theme_stylebox_override("panel", UI.caixa(Color("3b0c10"), UI.VERMELHO, 12))
	m.add_child(ib)
	UI.icone(ib, "cadeado", Vector2(14, 14), 36, UI.VERMELHO_CLARO)
	var nm := String(N.aparelho_nome) if String(N.aparelho_nome) != "" else "este celular"
	var l1 := UI.rotulo(m, "O painel está ligado a: " + nm, Vector2(100, 18), 19, UI.TEXTO, 700)
	l1.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(l1, w - 120, 12)
	var l2 := UI.rotulo(m, "Conta: " + String(N.email), Vector2(100, 48), 15, UI.TEXTO2, 500)
	l2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UI.caber(l2, w - 120, 10)
	UI.rotulo(m, "Só este celular entra no painel. Para usar outro celular, desligue este aqui e entre no novo: o primeiro que entrar fica ligado.",
		Vector2(100, 74), 13, UI.TEXTO3, 500, w - 120)
	UI.botao(m, "SAIR DO PAINEL", Vector2(w - 18 - 250 - 12 - 330, 110), Vector2(250, 50), _sair, "escuro", "sair", 15)
	UI.botao(m, "DESLIGAR ESTE CELULAR", Vector2(w - 18 - 330, 110), Vector2(330, 50), _desligar, "perigo", "celular", 15)
	var fim := Control.new()
	fim.custom_minimum_size = Vector2(w, 30)
	col.add_child(fim)


func _sair() -> void:
	N.sair()
	sh.main.aviso_entrada = "Você saiu do painel."
	sh.main.mostrar("entrada")


func _desligar() -> void:
	var ok: bool = await DLG.confirmar(sh, "DESLIGAR ESTE CELULAR",
		"Este celular deixa de entrar no painel. O próximo celular que entrar com a conta da equipe fica ligado no lugar dele.",
		"DESLIGAR", "perigo", "celular")
	if not ok:
		return
	var feito: bool = await N.desligar()
	if not feito:
		sh.aviso("A nuvem não deixou desligar. Tente de novo.", UI.VERMELHO_CLARO)
		return
	sh.main.aviso_entrada = "Este celular foi desligado do painel. O próximo celular que entrar fica ligado."
	sh.main.mostrar("entrada")
