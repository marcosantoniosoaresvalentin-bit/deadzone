## CLÃ (tela cheia por cima do saguão): o clã do jogador.
##  - em cima: voltar, o ícone e o título CLÃ;
##  - esquerda: as abas. Sem clã: PROCURAR, CONVITES (bolinha com o número de convites) e CRIAR CLÃ. Com clã: CLÃ
##    (início), MEMBROS, PEDIDOS (só oficial para cima; número de pedidos), CHAT (mensagens não lidas), RANKING e
##    AJUSTES; embaixo das abas, o cartãozinho do clã (emblema, TAG, nome e nível; tocar abre o início);
##  - direita: a aba aberta, um arquivo por aba (scripts/cla_<id>.gd). Aba cujo arquivo ainda não existe: "EM BREVE".
## Sem conta, com o servidor ainda sem as regras do clã ou sem internet na primeira leitura: o aviso no meio da tela no
## lugar das abas. Ao abrir relê o clã na nuvem (Cla.atualizar) com a roda girando; o clã que muda com a tela aberta
## (entrou, saiu, cargo, pedidos, convites) atualiza as bolinhas e a aba aberta sozinho; mensagem nova do chat só
## atualiza a bolinha do CHAT (a aba do chat cuida das mensagens).
## Abre pelo saguão: var t = load("res://scripts/cla_tela.gd").new(); t.lobby = lobby; lobby.add_child(t)
## Cada aba é um Control com: var tela; func montar() (o tamanho já está em size); func atualizar() (opcional: o clã
## mudou com a aba aberta); func sair() (opcional: a aba vai fechar); func voltar() -> bool (opcional: o voltar e o ESC
## fecham primeiro o que a aba tem aberto por cima, como os detalhes de um clã; true = já tratou).
## A tela oferece às abas: C (nó Cla), lobby, vs (tamanho da tela), aviso(txt), pergunta(titulo, txt, botoes) (igual a
## Nuvem.pergunta), carregando(ligado) (roda girando por cima, segura os toques), ir(id) e recarregar() (refaz as abas:
## depois de entrar, sair, criar ou desfazer o clã).
extends CanvasLayer

const SC := preload("res://scripts/sala_criar.gd")
const SL := preload("res://scripts/salas_lista.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const EMB := preload("res://scripts/cla_emblema.gd")
const CL := preload("res://scripts/cla.gd")
const RANKS := preload("res://scripts/ranks.gd")
const ICONE_CLA := "res://assets/icons/cla.svg"     # o agente de arte faz; até lá, "team"
const GOLD := Color(1.0, 0.79, 0.2)
const YEL := Color("ffc933")
const GREY := Color(0.66, 0.69, 0.74)
const TXT := Color(0.88, 0.9, 0.93)
const VERMELHO := Color(0.9, 0.16, 0.16)
const INK := Color("15110a")
const BORDA := Color(1, 1, 1, 0.1)
const ABA_X := 24.0
const ABA_Y := 92.0
const ABA_W := 220.0
const ABA_H := 58.0
const ABA_PASSO := 66.0
const AREA_X := 260.0
## abas: [id, texto, ícone] ("" = o ícone do clã)
const SEM_CLA := [["procurar", "PROCURAR", "search"], ["convites", "CONVITES", "mail"], ["criar", "CRIAR CLÃ", "plus"]]
const COM_CLA := [["inicio", "MEU CLÃ", ""], ["membros", "MEMBROS", "friends"], ["pedidos", "PEDIDOS", "user_add"],
	["chat", "CHAT", "chat"], ["ranking", "RANKING", "trophy"], ["ajustes", "AJUSTES", "gear"]]

var lobby                          # saguão (pode ser null nos testes)
var C: Node                        # nó Cla (scripts/cla.gd)
var vs := Vector2(1280, 720)       # tamanho da tela
var aba: Control                   # a aba aberta
var aba_id := ""

var root: Control
var _coluna: Control               # botões das abas e o cartãozinho do clã
var _area: Control                 # onde a aba fica
var _estado_box: Control           # aviso no lugar das abas (sem conta, sem regras, sem internet)
var _estado := ""                  # "" (ainda lendo) | "abas" | "conta" | "regras" | "rede"
var _ids: Array = []               # abas mostradas
var _bts := {}                     # id -> botão da aba
var _carga := 0                    # carregando(true) sem o carregando(false) ainda
var _carga_box: Control
var _pendente := false             # o clã mudou com a roda girando: atualiza quando ela parar
var _pronta := false               # já leu o clã e montou as abas
var _fechando := false
var _pergunta: CanvasLayer            # janela de pergunta aberta (voltar fecha ela antes)
var _tem_teclado := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)


func _ready() -> void:
	layer = 19
	vs = get_viewport().get_visible_rect().size
	C = preload("res://scripts/cla.gd").get_or_make()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP           # o saguão por trás não recebe os toques
	root.gui_input.connect(_toque_fundo)
	root.theme = tema()
	add_child(root)
	SC.saguao(lobby, false)
	SC.fundo(root, vs)
	SC.cabecalho(root, vs, "CLÃ", null, icone_cla(), _voltar)
	_coluna = Control.new()
	_coluna.set_anchors_preset(Control.PRESET_FULL_RECT)
	_coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_coluna)
	_area = Control.new()
	_area.position = Vector2(AREA_X, ABA_Y)
	_area.size = Vector2(vs.x - 24.0 - AREA_X, vs.y - 20.0 - ABA_Y)
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_area)
	C.mudou.connect(_mudou)
	C.convites_mudou.connect(_convites_mudou)
	C.chat_novo.connect(_chat_novo)
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)
	_iniciar()


func _exit_tree() -> void:
	if is_instance_valid(C):
		if C.mudou.is_connected(_mudou):
			C.mudou.disconnect(_mudou)
		if C.convites_mudou.is_connected(_convites_mudou):
			C.convites_mudou.disconnect(_convites_mudou)
		if C.chat_novo.is_connected(_chat_novo):
			C.chat_novo.disconnect(_chat_novo)


## lê o clã na nuvem (com a roda) e monta as abas
func _iniciar() -> void:
	_pronta = false
	if not C.parado and C.eu() != "":
		carregando(true)
		await C.atualizar()
		if not is_inside_tree() or _fechando:
			return
		carregando(false)
	_pronta = true
	_pendente = false
	recarregar()


## ícone do clã (o desenho novo, quando existir; senão o das equipes)
## tema das telas do clã. O CanvasLayer corta o tema do saguão (root.theme): sem isto os textos simples, os campos
## de digitar e os textos ricos caíam na fonte padrão do Godot, misturando duas letras na mesma linha
static var _tema: Theme
static func tema() -> Theme:
	if _tema == null:
		_tema = Theme.new()
		_tema.default_font = Game.font_body
	return _tema


## sombra em cima e embaixo de uma lista que rola: a linha que passa da borda some aos poucos em vez de cortar
## seco. A de cima só aparece com a lista rolada; a de baixo só quando ainda tem mais coisa para baixo.
static func esmaecer(sc: ScrollContainer, topo := 28.0, base := 36.0, cor_fundo := Color(0, 0, 0, 0)) -> void:
	var pai := sc.get_parent() as Control
	if pai == null:
		return
	var cor := Color(0.05, 0.055, 0.07)
	if cor_fundo.a > 0.0:
		cor = Color(cor_fundo, 1.0)          # quem chamou sabe a cor do fundo atrás da lista
	elif pai is Panel:
		var sb = pai.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			cor = Color((sb as StyleBoxFlat).bg_color, 1.0)
	var faixas: Array[TextureRect] = []
	for lado in 2:
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(cor, 0.95))
		gr.set_color(1, Color(cor, 0.0))
		gt.gradient = gr
		gt.width = 4
		gt.height = 64
		gt.fill_from = Vector2(0, 0) if lado == 0 else Vector2(0, 1)
		gt.fill_to = Vector2(0, 1) if lado == 0 else Vector2(0, 0)
		var tr := TextureRect.new()
		tr.name = "EsmaeceTopo" if lado == 0 else "EsmaeceBase"
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.visible = false
		pai.add_child(tr)
		faixas.append(tr)
	var vb := sc.get_v_scroll_bar()
	var arruma := func(_x = null) -> void:
		if not is_instance_valid(sc) or not is_instance_valid(faixas[0]) or not is_instance_valid(faixas[1]):
			return
		var w := sc.size.x - (vb.size.x if vb.visible else 0.0)
		faixas[0].position = sc.position
		faixas[0].size = Vector2(w, topo)
		faixas[1].position = sc.position + Vector2(0, sc.size.y - base)
		faixas[1].size = Vector2(w, base)
		faixas[0].visible = sc.visible and vb.value > 1.0
		faixas[1].visible = sc.visible and vb.value < vb.max_value - vb.page - 1.0
	vb.value_changed.connect(arruma)
	vb.changed.connect(arruma)
	sc.item_rect_changed.connect(arruma)
	sc.visibility_changed.connect(arruma)
	arruma.call()


## escudo da patente do nível; faltando a imagem do nível (algumas ainda não chegaram), usa a do nível mais perto
static func patente(nv: int) -> Texture2D:
	var lv: int = RANKS.clamp_lv(nv)
	for d in RANKS.MAX:
		for n: int in [lv - d, lv + d]:
			if n >= 1 and n <= RANKS.MAX:
				var tex: Texture2D = RANKS.icon(n)
				if tex:
					return tex
	return null


static func icone_cla() -> String:
	return "cla" if ResourceLoader.exists(ICONE_CLA) else "team"


# ---------------- para as abas ----------------

## aviso rápido no meio da tela (some sozinho)
func aviso(txt: String) -> void:
	Nuvem.aviso(self, txt)


## janela com pergunta: botoes = [[texto, ícone, "hot"|"red"|"dark", Callable], ...] (tocar fecha)
func pergunta(titulo: String, txt: String, botoes: Array) -> CanvasLayer:
	_fecha_pergunta()
	_pergunta = Nuvem.pergunta(self, titulo, txt, botoes)
	if _pergunta and _pergunta.get_child_count() > 0 and _pergunta.get_child(0) is Control:
		(_pergunta.get_child(0) as Control).theme = tema()     # a janela é outro CanvasLayer: mesma letra da tela
	return _pergunta


func _fecha_pergunta() -> bool:
	if is_instance_valid(_pergunta) and not _pergunta.is_queued_for_deletion():
		_pergunta.queue_free()
		_pergunta = null
		return true
	_pergunta = null
	return false


## roda girando por cima de tudo, segurando os toques (cada carregando(true) pede um carregando(false))
func carregando(ligado: bool) -> void:
	_carga = maxi(0, _carga + (1 if ligado else -1))
	if _carga > 0:
		if not is_instance_valid(_carga_box):
			_monta_carga()
		return
	if is_instance_valid(_carga_box):
		_carga_box.queue_free()
	_carga_box = null
	if _pendente:
		_pendente = false
		_mudou.call_deferred()


## abre a aba (se ela estiver entre as mostradas)
func ir(id: String) -> void:
	if _fechando or not (id in _ids):
		return
	if id == aba_id and is_instance_valid(aba):
		return
	_abre(id)


## refaz as abas (o clã mudou: entrou, saiu, criou, desfez); a aba aberta continua se ainda existir
func recarregar() -> void:
	if _fechando:
		return
	var antes := aba_id
	_limpa_aba()
	if is_instance_valid(_estado_box):
		_estado_box.queue_free()
	_estado_box = null
	for c in _coluna.get_children():
		_coluna.remove_child(c)
		c.queue_free()
	_bts.clear()
	_estado = _estado_atual()
	if _estado != "abas":
		_ids = []
		aba_id = ""
		_mostra_estado(_estado)
		return
	_ids = _ids_abas()
	_monta_coluna()
	_abre(antes if antes in _ids else String(_ids[0]))


# ---------------- estado e abas ----------------

func _estado_atual() -> String:
	if C.eu() == "" or C.erro == "conta":
		return "conta"
	if C.erro == "regras":
		return "regras"
	# sem internet e sem o clã guardado (com ele, as abas mostram o que já se sabe)
	if C.erro == "rede" and not C.tem_cla() and not C.parado:
		return "rede"
	return "abas"


func _ids_abas() -> Array:
	var out := []
	for d in (COM_CLA if C.tem_cla() else SEM_CLA):
		if String(d[0]) == "pedidos" and C.meu_cargo() < 1:
			continue
		out.append(String(d[0]))
	return out


static func _def(id: String) -> Array:
	for d in SEM_CLA + COM_CLA:
		if String(d[0]) == id:
			return d
	return [id, id.to_upper(), "team"]


static func _icone_aba(id: String) -> String:
	var ic := String(_def(id)[2])
	return ic if ic != "" else icone_cla()


## número da bolinha vermelha de cada aba
func _contagem(id: String) -> int:
	match id:
		"convites":
			return C.convites.size()
		"pedidos":
			return C.pedidos().size() if C.meu_cargo() >= 1 else 0
		"chat":
			return 0 if aba_id == "chat" else int(C.nao_lidas)
	return 0


func _monta_coluna() -> void:
	for i in _ids.size():
		var id := String(_ids[i])
		var d := _def(id)
		var b := Panel.new()
		b.position = Vector2(ABA_X, ABA_Y + i * ABA_PASSO)
		b.size = Vector2(ABA_W, ABA_H)
		_coluna.add_child(b)
		var ic := DZUI.icon(b, _icone_aba(id), Vector2(18, 13), 32)
		ic.name = "I"
		var l := DZUI.label(b, String(d[1]), Vector2(64, 0), 26, Color.WHITE, true)
		l.name = "L"
		l.size = Vector2(ABA_W - 64.0 - 10.0, ABA_H)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(l, ABA_W - 64.0 - 50.0, 0.7)
		var bd := DZUI.panel(b, Vector2(ABA_W - 42.0, 15), Vector2(28, 28), VERMELHO, 14, Color(0, 0, 0, 0.4))
		bd.name = "B"
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		(bd.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
		var bl := DZUI.label(bd, "", Vector2.ZERO, 15, Color.WHITE, false, true)
		bl.name = "N"
		bl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		bl.size = Vector2(28, 28)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bd.visible = false
		DZUI.hit(b, func(): ir(id), "aba")
		_bts[id] = b
	if C.tem_cla():
		_cartao_cla()
	else:
		_cartao_vantagens()
	_pinta()


## cartãozinho do clã embaixo das abas (tocar abre o início)
func _cartao_cla() -> void:
	var y0 := ABA_Y + _ids.size() * ABA_PASSO + 12.0
	var h := 92.0
	var y := vs.y - 20.0 - h
	if y < y0:
		return
	var p := DZUI.panel(_coluna, Vector2(ABA_X, y), Vector2(ABA_W, h), Color(0.04, 0.045, 0.055, 0.88), 10, BORDA)
	p.name = "Cartao"
	var e := EMB.novo(int(C.cla.get("emb", 0)), int(C.cla.get("cor", 0)), 64.0)
	e.position = Vector2(12, 14)
	p.add_child(e)
	var tg := DZUI.label(p, "[%s]" % String(C.cla.get("tag", "")), Vector2(88, 10), 19, GOLD, false, true)
	tg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(tg, ABA_W - 100.0)
	var nm := DZUI.label(p, String(C.cla.get("nome", "")), Vector2(88, 34), 17, Color.WHITE, false, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, ABA_W - 100.0, 0.8)
	var lv := DZUI.label(p, Game.t("Nível %d") % C.nivel(int(C.cla.get("xp", 0))), Vector2(88, 60), 15, GREY, false, true)
	lv.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(lv, ABA_W - 100.0)
	DZUI.hit(p, func(): ir("inicio"), "aba")


## sem clã: o que o clã dá, embaixo das abas (a coluna ficava vazia)
func _cartao_vantagens() -> void:
	var y0 := ABA_Y + _ids.size() * ABA_PASSO + 16.0
	var linhas := [["chat", Game.t("Chat do clã")], ["trophy", Game.t("Ranking semanal e geral")],
		["gift", Game.t("Presença diária: +%d de dinheiro") % CL.DINHEIRO_PRESENCA], ["star", Game.t("Nível do clã com mais vagas")]]
	var passo := 66.0
	var h := 54.0 + passo * linhas.size()
	var y := vs.y - 20.0 - h
	if y < y0:
		return
	var p := DZUI.panel(_coluna, Vector2(ABA_X, y), Vector2(ABA_W, h), Color(0.04, 0.045, 0.055, 0.88), 10, BORDA)
	p.name = "Vantagens"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := DZUI.label(p, "VANTAGENS DO CLÃ", Vector2(16, 12), 15, GOLD, false, true)
	DZUI.cabe(t, ABA_W - 32.0)
	var ln := ColorRect.new()
	ln.color = Color(1, 1, 1, 0.08)
	ln.position = Vector2(16, 42)
	ln.size = Vector2(ABA_W - 32.0, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ln)
	for i in linhas.size():
		var ly := 54.0 + passo * i
		var bola := DZUI.panel(p, Vector2(14, ly + 6.0), Vector2(36, 36), Color(1.0, 0.79, 0.2, 0.12), 18, Color(1.0, 0.79, 0.2, 0.35))
		bola.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DZUI.icon(bola, String(linhas[i][0]), Vector2(8, 8), 20, GOLD)
		# o texto entra depois da quebra de linha e da largura: criado já com o texto, o rótulo guardava a largura de
		# uma linha só e o texto passava da borda do quadro
		var l := DZUI.label(p, "", Vector2(60, ly), 15, TXT, false, false)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = true
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size = Vector2(ABA_W - 60.0 - 12.0, 48)
		l.text = String(linhas[i][1])
		DZUI.cabe_bloco(l, 46.0, 0.75)


## cores das abas (amarela = aberta) e as bolinhas
func _pinta() -> void:
	for id in _bts:
		var b: Panel = _bts[id]
		if not is_instance_valid(b):
			continue
		var on: bool = id == aba_id
		var sb := StyleBoxFlat.new()
		sb.skew = Vector2(0.12, 0)
		sb.set_corner_radius_all(3)
		if on:
			sb.bg_color = YEL
			sb.border_color = Color(1, 0.95, 0.72)
			sb.set_border_width_all(2)
			sb.shadow_color = Color(1, 0.75, 0.1, 0.35)
			sb.shadow_size = 10
		else:
			sb.bg_color = Color(0.05, 0.055, 0.065, 0.82)
			sb.border_color = Color(1, 1, 1, 0.1)
			sb.set_border_width_all(1)
		b.add_theme_stylebox_override("panel", sb)
		var c := INK if on else Color(1, 1, 1, 0.85)
		(b.get_node("I") as TextureRect).modulate = c
		(b.get_node("L") as Label).add_theme_color_override("font_color", c)
		var bd := b.get_node("B") as Panel
		var n := _contagem(String(id))
		bd.visible = n > 0
		if n > 0:
			var bl := bd.get_node("N") as Label
			bl.text = str(n) if n <= 99 else "99+"
			var w := maxf(28.0, DZUI.largura(bl) + 14.0)
			bd.size.x = w
			bd.position.x = ABA_W - 14.0 - w
			bl.size.x = w


func _abre(id: String) -> void:
	if _fechando:
		return
	_soltar_teclado()
	_limpa_aba()
	aba_id = id
	_pinta()
	var p := "res://scripts/cla_%s.gd" % id
	var S = load(p) if ResourceLoader.exists(p) else null
	if S is GDScript and (S as GDScript).can_instantiate():
		var t = (S as GDScript).new()
		if t is Control:
			aba = t
			t.set("tela", self)
			t.position = Vector2.ZERO
			t.size = _area.size
			t.mouse_filter = Control.MOUSE_FILTER_PASS
			_area.add_child(t)
			t.size = _area.size
			if t.has_method("montar"):
				t.call("montar")
		elif t is Node:
			(t as Node).queue_free()
	if not is_instance_valid(aba):
		aba = _em_breve(id)
	# entra deslizando um pouquinho
	aba.modulate.a = 0.0
	aba.position.x = 14.0
	var tw := aba.create_tween().set_parallel()
	tw.tween_property(aba, "modulate:a", 1.0, 0.16)
	tw.tween_property(aba, "position:x", 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _limpa_aba() -> void:
	if is_instance_valid(aba):
		if aba.has_method("sair"):
			aba.call("sair")
		if aba.get_parent():
			aba.get_parent().remove_child(aba)
		aba.queue_free()
	aba = null


## aba sem arquivo ainda
func _em_breve(id: String) -> Control:
	var c := Control.new()
	c.size = _area.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(c)
	var p := SC.caixa(c, Vector2.ZERO, _area.size)
	var cy := _area.size.y * 0.5 - 70.0
	var ic := DZUI.panel(p, Vector2(_area.size.x * 0.5 - 52.0, cy - 40.0), Vector2(104, 104), Color(1, 1, 1, 0.04), 52,
		Color(1.0, 0.79, 0.2, 0.35))
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DZUI.icon(ic, _icone_aba(id), Vector2(26, 26), 52, Color(1.0, 0.79, 0.2, 0.85))
	var t := DZUI.label(p, "EM BREVE", Vector2(20, cy + 82.0), 36, Color.WHITE, true)
	t.size = Vector2(_area.size.x - 40.0, 50)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return c


## aviso no lugar das abas: sem conta, sem as regras na nuvem ou sem internet
func _mostra_estado(est: String) -> void:
	var r := Rect2(24, ABA_Y, vs.x - 48.0, vs.y - 20.0 - ABA_Y)
	var p := SC.caixa(root, r.position, r.size)
	_estado_box = p
	if is_instance_valid(_carga_box):
		root.move_child(_carga_box, -1)
	var ic := "user"
	var t := "Entre na sua conta para usar os clãs"
	var d := "Com a conta, você entra num clã, conversa com o grupo e soma pontos com os amigos."
	if est == "regras":
		ic = "alert"
		t = "Clãs indisponíveis no momento"
		d = "Tente de novo daqui a pouco."
	elif est == "rede":
		ic = "globe"
		t = "Não deu para carregar os clãs"
		d = "Confira a internet e tente de novo."
	var com_bt := est == "rede"
	var cy := r.size.y * 0.5 - (120.0 if com_bt else 86.0)
	var cc := DZUI.panel(p, Vector2(r.size.x * 0.5 - 60.0, cy - 30.0), Vector2(120, 120), Color(1, 1, 1, 0.04), 60,
		Color(1.0, 0.79, 0.2, 0.4))
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(cc.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
	DZUI.icon(cc, ic, Vector2(30, 30), 60, Color(1.0, 0.79, 0.2, 0.9))
	var tl := DZUI.label(p, t, Vector2(40, cy + 110.0), 36, Color.WHITE, true)
	tl.size = Vector2(r.size.x - 80.0, 52)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(tl, r.size.x - 80.0)
	var dl := DZUI.label(p, "", Vector2(80, cy + 168.0), 19, GREY, false, true)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.size = Vector2(r.size.x - 160.0, 56)
	dl.text = d
	if com_bt:
		SC.botao(p, Vector2(r.size.x * 0.5 - 170.0, cy + 240.0), Vector2(340, 64), "TENTAR DE NOVO", "gold", func():
			if is_instance_valid(_estado_box):
				_estado_box.queue_free()
			_estado_box = null
			_iniciar(), "confirmar", "replay")


## roda girando no meio, por cima de tudo menos o cabeçalho (segura os toques; o voltar do cabeçalho continua à mão)
func _monta_carga() -> void:
	var y0 := 78.0
	_carga_box = Control.new()
	_carga_box.position = Vector2(0, y0)
	_carga_box.size = Vector2(vs.x, vs.y - y0)
	_carga_box.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_carga_box)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carga_box.add_child(dim)
	var bw := 176.0
	var b := DZUI.panel(_carga_box, ((_carga_box.size - Vector2(bw, bw)) * 0.5).round(), Vector2(bw, bw),
		Color(0.05, 0.055, 0.07, 0.97), 14, Color(1.0, 0.79, 0.2, 0.55))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := b.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_border_width_all(2)
	sb.shadow_color = Color(1.0, 0.7, 0.15, 0.22)
	sb.shadow_size = 18
	var rd: Control = SL.Roda.new()
	rd.position = Vector2(bw * 0.5 - 40.0, 26)
	rd.size = Vector2(80, 80)
	b.add_child(rd)
	var l := DZUI.label(b, "Carregando…", Vector2(0, 120), 19, TXT, false, true)
	l.size = Vector2(bw, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(l, bw - 16.0)
	_carga_box.modulate.a = 0.0
	_carga_box.create_tween().tween_property(_carga_box, "modulate:a", 1.0, 0.12)


# ---------------- o clã mudou ----------------

func _mudou() -> void:
	if _fechando or not _pronta:
		return
	if _carga > 0:
		_pendente = true
		return
	var est := _estado_atual()
	if est != _estado or (est == "abas" and _ids_abas() != _ids):
		recarregar()
		return
	if est == "abas" and C.tem_cla():
		_atualiza_cartao()
	_pinta()
	_atualiza_aba()


func _convites_mudou() -> void:
	if _fechando or not _pronta:
		return
	if _carga > 0:
		_pendente = true
		return
	_pinta()
	_atualiza_aba()


## mensagem nova no chat: só a bolinha (a aba do chat cuida das mensagens)
func _chat_novo(_msg: Dictionary) -> void:
	if _fechando or not _pronta:
		return
	_pinta()


func _atualiza_aba() -> void:
	if is_instance_valid(aba) and aba.has_method("atualizar"):
		aba.call("atualizar")


func _atualiza_cartao() -> void:
	var p := _coluna.get_node_or_null("Cartao")
	if p:
		_coluna.remove_child(p)
		p.queue_free()
	_cartao_cla()


# ---------------- voltar, teclado e fechar ----------------

func _voltar() -> void:
	# com a roda de uma ação girando, espera ela acabar; lendo o clã ao abrir, o voltar fecha a tela
	if _fechando or (_carga > 0 and _pronta):
		return
	if _fecha_pergunta():
		DZUI.som("fechar")
		return
	if is_instance_valid(aba) and aba.has_method("voltar") and bool(aba.call("voltar")):
		return
	close()


func _unhandled_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_voltar()


func _soltar_teclado() -> void:
	if not is_inside_tree():
		return
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()
	if _tem_teclado:
		DisplayServer.virtual_keyboard_hide()


## tocar no fundo (fora dos campos) fecha o teclado
func _toque_fundo(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		_soltar_teclado()


func close() -> void:
	if _fechando:
		return
	_soltar_teclado()
	_fechando = true
	_fecha_pergunta()
	if is_instance_valid(aba) and aba.has_method("sair"):
		aba.call("sair")
	SC.saguao(lobby, true)
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)


# ---------------- peças das abas (estáticas: const T := preload("res://scripts/cla_tela.gd")) ----------------

const VERDE := Color(0.35, 0.85, 0.5)
const ERRO := Color(1.0, 0.45, 0.4)
const CARGO_COR := [Color(0.66, 0.69, 0.74), Color(0.18, 0.9, 0.9), Color(1, 0.55, 0.2), Color(1.0, 0.79, 0.2)]


## número com o separador de milhar da língua (1.250)
static func num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## data curta (dia/mês/ano)
static func data(t: int) -> String:
	if t <= 0:
		return "—"
	var d := Time.get_date_dict_from_unix_time(t)
	return "%02d/%02d/%d" % [int(d.day), int(d.month), int(d.year)]


## "agora", "há 5 min", "há 3 h", "há 2 d"
static func ha(t: int, agora_t: int) -> String:
	var s := agora_t - t
	if t <= 0 or s < 60:
		return Game.t("agora")
	if s < 3600:
		return Game.t("há %d min") % (s / 60)
	if s < 86400:
		return Game.t("há %d h") % (s / 3600)
	return Game.t("há %d d") % (s / 86400)


static func cor_cargo(cg: int) -> Color:
	return CARGO_COR[clampi(cg, 0, 3)]


## cor da entrada do clã: livre verde, com pedido dourada, só convite cinza
static func cor_tipo(tipo: String) -> Color:
	match tipo:
		"aberto":
			return VERDE
		"pedido":
			return GOLD
	return GREY


## rótulo de uma linha que corta com "…" na largura w (o corte liga antes da largura)
static func corta(l: Label, w: float) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(w, l.size.y)
	return l


## etiqueta arredondada (texto e borda na cor, fundo fraquinho da mesma cor); a largura vem do texto
static func pilula(pai: Control, txt: String, pos: Vector2, cor: Color, fs := 14, h := 26.0, traduz := true) -> Panel:
	var p := DZUI.panel(pai, pos, Vector2(10, h), Color(cor.r, cor.g, cor.b, 0.13), int(h * 0.5), Color(cor.r, cor.g, cor.b, 0.55))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := DZUI.label(p, txt, Vector2.ZERO, fs, cor, false, true)
	l.name = "L"
	if not traduz:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var w := ceilf(DZUI.largura(l)) + 22.0
	p.size.x = w
	l.size = Vector2(w, h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p


## botão inclinado do jogo (o mesmo desenho do sala_criar.botao) com mais estilos: "gold", "red", "dark", "verde" e
## "off" (apagado: o toque ainda chama cb, para explicar por que não dá); ícone opcional antes do texto
static func botao(pai: Control, pos: Vector2, sz: Vector2, texto: String, estilo: String, cb: Callable, som := "toque",
		icone := "") -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	var sb := StyleBoxFlat.new()
	sb.skew = Vector2(0.22, 0)
	sb.border_width_top = 2
	sb.border_width_bottom = 4
	sb.shadow_size = 8
	var cor := Color.WHITE
	match estilo:
		"gold":
			sb.bg_color = Color("ffc21a")
			sb.border_color = Color("fff0a8")
			sb.shadow_color = Color(1, 0.75, 0.1, 0.28)
			cor = Color("1a1405")
		"red":
			sb.bg_color = Color(0.86, 0.12, 0.12)
			sb.border_color = Color(1, 0.55, 0.5)
			sb.shadow_color = Color(0.9, 0.1, 0.1, 0.35)
		"verde":
			sb.bg_color = Color(0.17, 0.62, 0.31)
			sb.border_color = Color(0.62, 1.0, 0.72)
			sb.shadow_color = Color(0.2, 0.8, 0.4, 0.28)
		"off":
			sb.bg_color = Color(1, 1, 1, 0.045)
			sb.border_color = Color(1, 1, 1, 0.16)
			sb.border_width_bottom = 2
			sb.shadow_size = 0
			cor = Color(0.6, 0.63, 0.68)
		_:
			sb.bg_color = Color(0.12, 0.13, 0.15, 0.95)
			sb.border_color = Color(1, 1, 1, 0.3)
			sb.shadow_color = Color(0, 0, 0, 0.3)
	b.add_theme_stylebox_override("panel", sb)
	pai.add_child(b)
	var l := DZUI.label(b, texto, Vector2.ZERO, int(sz.y * 0.44), cor, true)
	l.name = "L"
	var iw := roundf(sz.y * 0.4) if icone != "" else 0.0
	var gap := 9.0 if icone != "" else 0.0
	DZUI.cabe(l, sz.x - 34.0 - iw - gap, 0.5)   # traduções compridas (russo) diminuem antes de cortar com "…"
	var lw := minf(DZUI.largura(l), sz.x - 34.0 - iw - gap)
	var x := roundf((sz.x - (iw + gap + lw)) * 0.5)
	if icone != "":
		var i := DZUI.icon(b, icone, Vector2(x, roundf((sz.y - iw) * 0.5)), iw, cor)
		i.name = "I"
	l.position = Vector2(x + iw + gap, 0)
	l.size = Vector2(lw + 6.0, sz.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.hit(b, cb, som)
	return b


## aviso no meio de uma área vazia (ou carregando, com a roda): a bolinha com o ícone, o título e a explicação.
## Devolve o Control da área (y_fim em meta "fim": onde cabe um botão embaixo)
static func vazio(pai: Control, r: Rect2, icone: String, titulo: String, texto: String, roda := false, botao := 0.0) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(c)
	# bloco: bolinha 96, título, texto (até 2 linhas) e, se vier, o botão embaixo (altura "botao")
	var alto := 206.0 + (24.0 + botao if botao > 0.0 else 0.0)
	var cy := maxf(8.0, roundf((r.size.y - alto) * 0.5))
	var cc := DZUI.panel(c, Vector2(roundf(r.size.x * 0.5 - 48.0), cy), Vector2(96, 96), Color(1, 1, 1, 0.04), 48,
		Color(1.0, 0.79, 0.2, 0.35))
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if roda:
		var rd: Control = SL.Roda.new()
		rd.position = Vector2(6, 6)
		rd.size = Vector2(84, 84)
		cc.add_child(rd)
	else:
		DZUI.icon(cc, icone, Vector2(24, 24), 48, Color(1.0, 0.79, 0.2, 0.85))
	var tl := DZUI.label(c, titulo, Vector2(20, cy + 108.0), 30, Color.WHITE, true)
	tl.size = Vector2(r.size.x - 40.0, 44)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(tl, r.size.x - 40.0)
	var w := minf(r.size.x - 60.0, 640.0)
	var dl := DZUI.label(c, "", Vector2(roundf((r.size.x - w) * 0.5), cy + 156.0), 18, GREY, false, true)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.size = Vector2(w, 50)
	dl.text = texto
	DZUI.cabe_bloco(dl, 50.0)
	c.set_meta("fim", cy + 230.0)
	return c
