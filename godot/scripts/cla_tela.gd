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
const TEMA := preload("res://scripts/ui_tema.gd")
const ICONE_CLA := "res://assets/icons/cla.svg"     # o agente de arte faz; até lá, "team"
const GOLD := TEMA.AMBAR
const YEL := TEMA.AMBAR_CLARO
const GREY := TEMA.TEXTO_2
const TXT := TEMA.TEXTO
const VERMELHO := TEMA.VERMELHO
const INK := TEMA.TINTA
const BORDA := Color(1, 1, 1, 0.1)
## coluna das abas (x somado ao recuo da área segura) e a área da aba aberta, embaixo do cabeçalho do TEMA
const ABA_X := 20.0
const ABA_Y := 90.0
const ABA_W := 228.0
const ABA_H := 56.0
const ABA_PASSO := 62.0
const AREA_X := 270.0
const AREA_Y := 86.0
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
var _ins := Vector4.ZERO               # recuos da área segura (entalhe da câmera)
var _lateral: Panel                    # painel colado na borda esquerda, atrás das abas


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
	_ins = TEMA.recuos_seguros(root)
	SC.saguao(lobby, false)
	SC.fundo(root, vs)
	_lateral = Panel.new()
	_lateral.position = Vector2(0, TEMA.ALT_CABECALHO)
	_lateral.size = Vector2(_ins.x + AREA_X - 14.0, vs.y - TEMA.ALT_CABECALHO)
	_lateral.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lateral.add_theme_stylebox_override("panel", TEMA.caixa_painel_lateral(SIDE_LEFT))
	_lateral.visible = false
	root.add_child(_lateral)
	SC.cabecalho(root, vs, "CLÃ", null, icone_cla(), _voltar)
	_coluna = Control.new()
	_coluna.set_anchors_preset(Control.PRESET_FULL_RECT)
	_coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_coluna)
	_area = Control.new()
	_area.position = Vector2(_ins.x + AREA_X, AREA_Y)
	_area.size = Vector2(vs.x - _ins.z - TEMA.MARGEM_TELA - _ins.x - AREA_X, vs.y - 16.0 - AREA_Y)
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_area)
	C.mudou.connect(_mudou)
	C.convites_mudou.connect(_convites_mudou)
	C.chat_novo.connect(_chat_novo)
	TEMA.entrar(self, Vector2(0, 12))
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
## (o tema é o do visual novo: TEMA.tema(), com a letra, os botões, os campos e as barras de rolagem)
static func tema() -> Theme:
	return TEMA.tema()


## sombra em cima e embaixo de uma lista que rola: a linha que passa da borda some aos poucos em vez de cortar
## seco. A de cima só aparece com a lista rolada; a de baixo só quando ainda tem mais coisa para baixo.
static func esmaecer(sc: ScrollContainer, topo := 28.0, base := 36.0, cor_fundo := Color(0, 0, 0, 0)) -> void:
	var pai := sc.get_parent() as Control
	if pai == null:
		return
	var cor := Color(TEMA.GRAFITE_2.lerp(TEMA.CHUMBO, 0.45), 1.0)
	if cor_fundo.a > 0.0:
		cor = Color(cor_fundo, 1.0)          # quem chamou sabe a cor do fundo atrás da lista
	elif pai is Panel:
		var sb = pai.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			cor = Color((sb as StyleBoxFlat).bg_color, 1.0)
		elif sb != null and "cor_base" in sb:
			# caixa do TEMA (degradê): a cor do meio, já misturada com o fundo escuro atrás dela
			var cm: Color = (sb.get("cor_topo") as Color).lerp(sb.get("cor_base") as Color, 0.55)
			cor = TEMA.GRAFITE.lerp(Color(cm, 1.0), cm.a)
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
	_lateral.visible = _estado == "abas"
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
		b.position = Vector2(_ins.x + ABA_X, ABA_Y + i * ABA_PASSO)
		b.size = Vector2(ABA_W, ABA_H)
		_coluna.add_child(b)
		var ic := DZUI.icon(b, _icone_aba(id), Vector2(22, 15), 26)
		ic.name = "I"
		var l := rotulo(b, String(d[1]), Vector2(62, 0), TEMA.FS_ABA, TEMA.TEXTO_2, true)
		l.name = "L"
		l.size = Vector2(ABA_W - 62.0 - 10.0, ABA_H)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		DZUI.cabe(l, ABA_W - 62.0 - 46.0, 0.7)
		# bolinha de aviso (octógono do TEMA): Panel "B" com o número "N"
		var bd := Panel.new()
		bd.name = "B"
		bd.position = Vector2(ABA_W - 40.0, 16)
		bd.size = Vector2(26, 24)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bd.add_theme_stylebox_override("panel", TEMA.caixa_badge())
		b.add_child(bd)
		var bl := rotulo(bd, "", Vector2.ZERO, 14, Color.WHITE, false, true)
		bl.add_theme_color_override("font_color", Color.WHITE)
		bl.name = "N"
		bl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		bl.size = Vector2(26, 24)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bd.visible = false
		var h := DZUI.hit(b, func(): ir(id), "aba")
		# apertando: a caixa da aba apertada; ao soltar, _pinta põe a certa (a tocada já é a aberta)
		h.button_down.connect(func():
			if is_instance_valid(b):
				b.add_theme_stylebox_override("panel", TEMA.caixa_aba("pressionada", true)))
		h.button_up.connect(_pinta)
		TEMA.animar_toque(h, b)
		_bts[id] = b
	if C.tem_cla():
		_cartao_cla()
	else:
		_cartao_vantagens()
	_pinta()


## cartãozinho do clã embaixo das abas (tocar abre o início)
func _cartao_cla() -> void:
	var y0 := ABA_Y + _ids.size() * ABA_PASSO + 12.0
	var h := 96.0
	var y := vs.y - 18.0 - h
	if y < y0:
		return
	var p := Panel.new()
	p.name = "Cartao"
	p.position = Vector2(_ins.x + ABA_X, y)
	p.size = Vector2(ABA_W, h)
	_coluna.add_child(p)
	var e := EMB.novo(int(C.cla.get("emb", 0)), int(C.cla.get("cor", 0)), 66.0)
	e.position = Vector2(14, 15)
	p.add_child(e)
	var tg := rotulo(p, "[%s]" % String(C.cla.get("tag", "")), Vector2(92, 12), 17, TEMA.AMBAR, false, true)
	tg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(tg, ABA_W - 104.0)
	var nm := rotulo(p, String(C.cla.get("nome", "")), Vector2(92, 34), 19, TEMA.TEXTO, true)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(nm, ABA_W - 104.0, 0.8)
	var lv := rotulo(p, Game.t("Nível %d") % C.nivel(int(C.cla.get("xp", 0))), Vector2(92, 64), 15, TEMA.VERDE_CLARO, false, true)
	lv.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	DZUI.cabe(lv, ABA_W - 104.0)
	var hh := DZUI.hit(p, func(): ir("inicio"), "aba")
	TEMA.estados_hit(hh, p, TEMA.caixa_painel("destaque"), TEMA.caixa_painel("destaque", {"cor_topo": Color(TEMA.CHUMBO_3, 0.96),
		"brilho_cor": Color(TEMA.VERDE_CLARO, 0.16)}))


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
	var p := TEMA.painel(_coluna, Vector2(_ins.x + ABA_X, y), Vector2(ABA_W, h), "escuro")
	p.name = "Vantagens"
	var t := rotulo(p, "VANTAGENS DO CLÃ", Vector2(16, 12), 16, TEMA.TEXTO_2, true)
	DZUI.cabe(t, ABA_W - 32.0)
	var ln := ColorRect.new()
	ln.color = Color(TEMA.METAL, 0.22)
	ln.position = Vector2(16, 42)
	ln.size = Vector2(ABA_W - 32.0, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ln)
	var fx := ColorRect.new()          # filete verde no começo da linha (o mesmo dos títulos de seção)
	fx.color = TEMA.VERDE_CLARO
	fx.position = Vector2(16, 41)
	fx.size = Vector2(28, 2)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(fx)
	for i in linhas.size():
		var ly := 54.0 + passo * i
		var bola := moldura(p, Vector2(14, ly + 6.0), 36.0)
		DZUI.icon(bola, String(linhas[i][0]), Vector2(8, 8), 20, TEMA.VERDE_CLARO)
		# o texto entra depois da quebra de linha e da largura: criado já com o texto, o rótulo guardava a largura de
		# uma linha só e o texto passava da borda do quadro
		var l := rotulo(p, "", Vector2(60, ly), 15, TEMA.TEXTO, false, false)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = true
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size = Vector2(ABA_W - 60.0 - 12.0, 48)
		l.text = String(linhas[i][1])
		DZUI.cabe_bloco(l, 46.0, 0.75)


## abas: a aberta com a caixa selecionada do TEMA (verde, faixa e riscos), as outras apagadas; e as bolinhas
func _pinta() -> void:
	for id in _bts:
		var b: Panel = _bts[id]
		if not is_instance_valid(b):
			continue
		var on: bool = id == aba_id
		b.add_theme_stylebox_override("panel", TEMA.caixa_aba("selecionada" if on else "normal", true))
		(b.get_node("I") as TextureRect).modulate = TEMA.VERDE_CLARO.lightened(0.25) if on else TEMA.TEXTO_2
		(b.get_node("L") as Label).add_theme_color_override("font_color", TEMA.TEXTO if on else TEMA.TEXTO_2)
		var bd := b.get_node("B") as Panel
		var n := _contagem(String(id))
		bd.visible = n > 0
		if n > 0:
			var bl := bd.get_node("N") as Label
			bl.text = str(n) if n <= 99 else "99+"
			var w := maxf(26.0, DZUI.largura(bl) + 12.0)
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
	var ic := moldura(p, Vector2(roundf(_area.size.x * 0.5 - 52.0), cy - 40.0), 104.0)
	DZUI.icon(ic, _icone_aba(id), Vector2(26, 26), 52, TEMA.VERDE_CLARO)
	var t := rotulo(p, "EM BREVE", Vector2(20, cy + 82.0), 34, TEMA.TEXTO, true)
	t.size = Vector2(_area.size.x - 40.0, 50)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return c


## aviso no lugar das abas: sem conta, sem as regras na nuvem ou sem internet
func _mostra_estado(est: String) -> void:
	var com_bt := est == "rede" or est == "conta"
	var lw := minf(vs.x - _ins.x - _ins.z - 2.0 * TEMA.MARGEM_TELA, 900.0)
	var lh := 432.0 if com_bt else 352.0
	var r := Rect2(roundf((vs.x - lw) * 0.5), roundf(AREA_Y + (vs.y - AREA_Y - lh) * 0.5), lw, lh)
	var p := TEMA.painel(root, r.position, r.size, "destaque")
	p.mouse_filter = Control.MOUSE_FILTER_PASS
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
	var cy := 44.0
	var cc := moldura(p, Vector2(roundf(r.size.x * 0.5 - 64.0), cy), 128.0, TEMA.VERMELHO_CLARO if est == "regras" else TEMA.VERDE_CLARO)
	DZUI.icon(cc, ic, Vector2(32, 32), 64, TEMA.VERMELHO_CLARO if est == "regras" else TEMA.VERDE_CLARO)
	var tl := rotulo(p, t, Vector2(40, cy + 150.0), TEMA.FS_TITULO_SECAO + 10, TEMA.TEXTO, true)
	tl.size = Vector2(r.size.x - 80.0, 50)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(tl, r.size.x - 80.0)
	var dl := rotulo(p, "", Vector2(60, cy + 206.0), 20, TEMA.TEXTO_2)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.size = Vector2(r.size.x - 120.0, 60)
	dl.text = d
	DZUI.cabe_bloco(dl, 60.0)
	if est == "rede":
		SC.botao(p, Vector2(roundf(r.size.x * 0.5 - 170.0), cy + 290.0), Vector2(340, 64), "TENTAR DE NOVO", "gold", func():
			if is_instance_valid(_estado_box):
				_estado_box.queue_free()
			_estado_box = null
			_iniciar(), "confirmar", "replay")
	elif est == "conta":
		# a mesma tela de login das Configurações, por cima do clã (antes era um beco sem saída)
		SC.botao(p, Vector2(roundf(r.size.x * 0.5 - 170.0), cy + 290.0), Vector2(340, 64), "ENTRAR", "gold", _abrir_login,
			"abrir", "user")


## tela de login por cima do clã (igual à das Configurações); pronta: saguão de novo; fechou: lê o clã de novo
var _login_cl: CanvasLayer
func _abrir_login() -> void:
	var conta := get_tree().root.get_node_or_null("Conta")
	if conta == null or String(conta.get("estado")) != "" or is_instance_valid(_login_cl):
		return
	_login_cl = CanvasLayer.new()
	_login_cl.layer = 30
	add_child(_login_cl)
	var lg: Control = load("res://scripts/tela_login.gd").new()
	lg.set("pode_fechar", true)
	_login_cl.add_child(lg)
	lg.connect("pronto", func(): Game.go_lobby())
	lg.connect("fechou", func():
		if is_instance_valid(_login_cl):
			_login_cl.queue_free()
		_login_cl = null
		if is_inside_tree() and not _fechando and _estado_atual() != "conta":
			_iniciar())


## roda girando no meio, por cima de tudo menos o cabeçalho (segura os toques; o voltar do cabeçalho continua à mão)
func _monta_carga() -> void:
	var y0 := float(TEMA.ALT_CABECALHO)
	_carga_box = Control.new()
	_carga_box.position = Vector2(0, y0)
	_carga_box.size = Vector2(vs.x, vs.y - y0)
	_carga_box.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_carga_box)
	var dim := ColorRect.new()
	dim.color = Color(TEMA.VEU, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carga_box.add_child(dim)
	var bw := 184.0
	var b := Panel.new()
	b.position = ((_carga_box.size - Vector2(bw, bw)) * 0.5).round()
	b.size = Vector2(bw, bw)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", TEMA.caixa_janela())
	_carga_box.add_child(b)
	var rd: Control = SL.Roda.new()
	rd.position = Vector2(bw * 0.5 - 40.0, 30)
	rd.size = Vector2(80, 80)
	b.add_child(rd)
	var l := rotulo(b, "Carregando…", Vector2(0, 124), 19, TEMA.TEXTO, false, true)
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
	# tela de login aberta por cima (ENTRAR): ela mesma fecha e devolve o estado da conta
	if is_instance_valid(_login_cl):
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
	TEMA.sair(self, Callable(), Vector2(0, 10))      # some deslizando e depois sai da árvore


# ---------------- peças das abas (estáticas: const T := preload("res://scripts/cla_tela.gd")) ----------------

const VERDE := TEMA.VERDE_CLARO
const ERRO := TEMA.VERMELHO_CLARO
## cargos: membro metal, oficial verde, vice-líder prata, líder âmbar (as tags dos cargos usam as mesmas cores)
const CARGO_COR := [TEMA.METAL, TEMA.VERDE_CLARO, TEMA.METAL_CLARO, TEMA.AMBAR]


## rótulo do visual novo no lugar do DZUI.label (mesmos parâmetros): titulo = a letra de título do TEMA (Anton reta;
## em russo a Roboto pesada), forte = Roboto 700, senão Roboto 400. Branco vira o TEXTO do TEMA; letra mínima 13
static func rotulo(pai: Node, txt: String, pos: Vector2, fs := 18, cor := Color.WHITE, titulo := false, forte := false) -> Label:
	var l := Label.new()
	l.text = ""
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	l.add_theme_font_override("font", TEMA.fonte_titulo(1) if titulo else TEMA.fonte_corpo(700 if forte else 400))
	l.add_theme_font_size_override("font_size", maxi(fs, 13))
	l.add_theme_color_override("font_color", TEMA.TEXTO if cor == Color.WHITE else cor)
	if pai:
		pai.add_child(l)
	l.text = txt
	return l


## selo octogonal do TEMA para um ícone (fundo escuro tingido, borda e brilho da cor). Ignora os toques
static func moldura(pai: Control, pos: Vector2, tam: float, cor := TEMA.VERDE_CLARO) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(tam, tam)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa_selo(cor, roundf(tam * 0.29)))
	if pai:
		pai.add_child(p)
	return p


## caixa do selo octogonal (k = o corte dos cantos)
static func caixa_selo(cor: Color, k: float) -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [k, k, k, k], "borda": 1.0, "cor_borda": Color(cor, 0.55),
		"cor_borda_base": Color(cor, 0.22), "cor_topo": Color(cor.darkened(0.72), 0.92), "cor_base": Color(TEMA.GRAFITE, 0.92),
		"brilho_cor": Color(cor, 0.12), "brilho_alt": 0.55, "margens": [0, 0]})


## caixa de uma linha de lista (cartão do TEMA, chanfrado): cor = a faixa à esquerda (transparente = sem faixa);
## destaque = a linha que é sua (tingida de verde, borda verde); apertada = enquanto o dedo está em cima
static func caixa_linha(cor := Color(0, 0, 0, 0), destaque := false, apertada := false) -> StyleBox:
	var ex := {"chanfros": [10, 0, 10, 0], "sombra": 0.0, "riscos": 0, "margens": [12, 8]}
	if cor.a > 0.0:
		ex.merge({"faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": cor}, true)
	if destaque:
		ex.merge({"cor_topo": Color("2f3a22", 0.96), "cor_base": Color("1b2116", 0.96), "cor_borda": Color(TEMA.VERDE_CLARO, 0.6),
			"cor_borda_base": Color(TEMA.VERDE_CLARO, 0.22), "cor_filete": Color(TEMA.VERDE_CLARO, 0.2)}, true)
	if apertada:
		ex.merge({"cor_topo": Color(TEMA.GRAFITE_2, 0.97), "cor_base": Color(TEMA.CHUMBO, 0.97), "cor_borda": Color(TEMA.VERDE_CLARO, 0.65),
			"brilho_cor": Color(TEMA.VERDE_CLARO, 0.1), "brilho_alt": 0.5}, true)
	return TEMA.caixa_painel("elevado", ex)


## barra de progresso do TEMA (o fundo e a parte cheia em Panels; prog de 0 a 1). A parte cheia é o filho "Cheia"
static func barra(pai: Control, pos: Vector2, sz: Vector2, prog: float, cor := TEMA.VERDE_CLARO) -> Panel:
	var f := Panel.new()
	f.position = pos
	f.size = sz
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_stylebox_override("panel", TEMA.caixa_barra_fundo())
	pai.add_child(f)
	var w := roundf((sz.x - 2.0) * clampf(prog, 0.0, 1.0))
	if w >= 3.0:
		var c := Panel.new()
		c.name = "Cheia"
		c.position = Vector2(1, 1)
		c.size = Vector2(w, sz.y - 2.0)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_theme_stylebox_override("panel", TEMA.caixa_barra_cheia(cor))
		f.add_child(c)
	return f


## etiqueta cheia do TEMA (fundo na cor, texto escuro ou claro; ponta cortada): VOCÊ e afins. A largura vem do texto
## (filho "L")
static func tag(pai: Control, txt: String, pos: Vector2, fundo: Color, cor: Color, h := 24.0, fs := 14, traduz := true) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(10, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_tag(fundo))
	pai.add_child(p)
	var l := rotulo(p, "", Vector2.ZERO, fs, cor, false, true)
	l.name = "L"
	if not traduz:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = txt
	var w := ceilf(DZUI.largura(l)) + 20.0
	p.size.x = w
	l.size = Vector2(w, h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p


## fundo e texto da tag de cada cargo (membro, oficial, vice-líder, líder)
const CARGO_FUNDO := [TEMA.CHUMBO_3, TEMA.VERDE, TEMA.METAL, TEMA.AMBAR]
const CARGO_TEXTO := [TEMA.TEXTO_2, TEMA.TEXTO, TEMA.TINTA, TEMA.TINTA]

## tag do cargo (a do TEMA, cheia na cor do cargo; o Líder com a estrela), em maiúsculas como era. nome: o do cargo
static func tag_cargo(pai: Control, cg: int, nome: String, h := 30.0, fs := 15) -> Panel:
	cg = clampi(cg, 0, 3)
	var cor: Color = CARGO_TEXTO[cg]
	var p := Panel.new()
	p.size = Vector2(10, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", TEMA.caixa_tag(CARGO_FUNDO[cg]))
	pai.add_child(p)
	var x := 12.0
	if cg == 3:
		DZUI.icon(p, "star", Vector2(10, roundf((h - 16.0) * 0.5)), 16, cor)
		x = 31.0
	var l := rotulo(p, "", Vector2(x, 0), fs, cor, false, true)
	l.name = "L"
	l.uppercase = true
	l.text = nome
	var lw := ceilf(DZUI.largura(l))
	l.size = Vector2(lw + 2.0, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size = Vector2(x + lw + 14.0, h)
	return p


## moldura da foto de um jogador (chanfrada como os cartões; a borda na cor da situação). A foto vai 4 px para dentro
static func caixa_foto(cor: Color) -> StyleBox:
	return TEMA.caixa_painel("escuro", {"chanfros": [6, 0, 6, 0], "borda": 2.0, "cor_borda": cor,
		"cor_borda_base": Color(cor, cor.a * 0.7), "cor_topo": Color("1e2429", 0.98), "cor_base": Color("13171a", 0.98),
		"margens": [0, 0]})


## toque numa linha de lista (DZUI.hit por cima): troca a caixa enquanto aperta, sem crescer (a lista rola)
static func toque_linha(hit: BaseButton, painel: Control, normal: StyleBox, apertada: StyleBox) -> void:
	painel.add_theme_stylebox_override("panel", normal)
	hit.button_down.connect(func():
		if is_instance_valid(painel):
			painel.add_theme_stylebox_override("panel", apertada))
	hit.button_up.connect(func():
		if is_instance_valid(painel):
			painel.add_theme_stylebox_override("panel", normal))
	hit.draw.connect(func():
		var dm := hit.get_draw_mode()
		if dm != BaseButton.DRAW_PRESSED and dm != BaseButton.DRAW_HOVER_PRESSED and is_instance_valid(painel) \
				and painel.get_theme_stylebox("panel") == apertada:
			painel.add_theme_stylebox_override("panel", normal))


## botão X das janelas do clã (o botão de ícone do TEMA, 54 px)
static func bt_fechar(pai: Control, pos: Vector2, cb: Callable, som := "fechar") -> Panel:
	var x := Panel.new()
	x.position = pos
	x.size = Vector2(54, 54)
	pai.add_child(x)
	DZUI.icon(x, "close", Vector2(15, 15), 24, TEMA.TEXTO)
	var h := DZUI.hit(x, cb, som)
	TEMA.estados_hit(h, x, TEMA.caixa_botao("icone", "normal"), TEMA.caixa_botao("icone", "pressed"))
	return x


## caixa dos avisos em âmbar (mural do líder, dicas): escura, tingida de âmbar, com a faixa âmbar à esquerda
static func caixa_mural() -> StyleBox:
	return TEMA.caixa_painel("escuro", {"cor_topo": Color("2a2518", 0.94), "cor_base": Color(TEMA.GRAFITE, 0.94),
		"cor_borda": Color(TEMA.AMBAR, 0.34), "cor_borda_base": Color(TEMA.AMBAR, 0.12), "faixa_lado": SIDE_LEFT, "faixa": 3.0,
		"cor_faixa": TEMA.AMBAR})


## caixa das janelas do clã (a do TEMA: moldura metálica, cantoneiras e o filete verde em cima)
static func caixa_janela() -> StyleBox:
	return TEMA.caixa_janela()


## caixa das etiquetas (pilula): fundo escuro tingido da cor, borda fina, a faixa da cor à esquerda e a ponta cortada
static func caixa_etiqueta(cor: Color) -> StyleBox:
	return TEMA.caixa_tag(cor, {"cor_topo": Color(cor.darkened(0.64), 0.95), "cor_base": Color(cor.darkened(0.76), 0.95),
		"borda": 1.0, "cor_borda": Color(cor, 0.5), "cor_borda_base": Color(cor, 0.24), "faixa_lado": SIDE_LEFT, "faixa": 3.0,
		"cor_faixa": cor, "chanfros": [0, 0, 7, 0]})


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


## cor da entrada do clã: livre verde, com pedido âmbar, só convite metal
static func cor_tipo(tipo: String) -> Color:
	match tipo:
		"aberto":
			return VERDE
		"pedido":
			return GOLD
	return TEMA.METAL


## rótulo de uma linha que corta com "…" na largura w (o corte liga antes da largura)
static func corta(l: Label, w: float) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = Vector2(w, l.size.y)
	return l


## etiqueta do TEMA (texto na cor, fundo escuro tingido, a faixa da cor à esquerda e a ponta cortada); a largura vem
## do texto. O texto é o filho "L"
static func pilula(pai: Control, txt: String, pos: Vector2, cor: Color, fs := 14, h := 26.0, traduz := true) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(10, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa_etiqueta(cor))
	pai.add_child(p)
	var l := rotulo(p, "", Vector2(2, 0), fs, cor.lightened(0.12), false, true)
	l.name = "L"
	if not traduz:
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = txt
	var w := ceilf(DZUI.largura(l)) + 24.0
	p.size.x = w
	l.size = Vector2(w - 2.0, h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p


## botão do jogo (o mesmo do sala_criar.botao, no TEMA): "gold" (âmbar, a ação principal), "dark" (secundário),
## "red" (perigo), "verde" e "off" (apagado: o toque ainda chama cb, para explicar por que não dá); ícone opcional
## antes do texto. Nós "L" (texto) e "I" (ícone)
static func botao(pai: Control, pos: Vector2, sz: Vector2, texto: String, estilo: String, cb: Callable, som := "toque",
		icone := "") -> Panel:
	var b := SC.botao(pai, pos, sz, texto, estilo, cb, som, icone)
	var l := b.get_node_or_null("L") as Label
	if l and l.clip_text:
		# botão estreito (linhas das listas) ou tradução comprida: a letra desce mais um pouco antes do "…"
		var ic := b.get_node_or_null("I") as Control
		var iw := ic.size.x if ic else 0.0
		var gap := 8.0 if ic else 0.0
		var livre := sz.x - 32.0 - iw - gap
		var fs := l.get_theme_font_size("font_size")
		while fs > 15 and DZUI.largura(l, fs) > livre:
			fs -= 1
		l.add_theme_font_size_override("font_size", fs)
		var lw := minf(DZUI.largura(l, fs), livre)
		l.clip_text = DZUI.largura(l, fs) > livre
		var x := roundf((sz.x - (iw + gap + lw)) * 0.5)
		if ic:
			ic.position.x = x
		l.position.x = x + iw + gap
		l.size.x = lw + 4.0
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
	var cc := moldura(c, Vector2(roundf(r.size.x * 0.5 - 48.0), cy), 96.0)
	if roda:
		var rd: Control = SL.Roda.new()
		rd.position = Vector2(6, 6)
		rd.size = Vector2(84, 84)
		cc.add_child(rd)
	else:
		DZUI.icon(cc, icone, Vector2(24, 24), 48, TEMA.VERDE_CLARO)
	var tl := rotulo(c, titulo, Vector2(20, cy + 110.0), 28, TEMA.TEXTO, true)
	tl.size = Vector2(r.size.x - 40.0, 44)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(tl, r.size.x - 40.0)
	var w := minf(r.size.x - 60.0, 640.0)
	var dl := rotulo(c, "", Vector2(roundf((r.size.x - w) * 0.5), cy + 156.0), 18, TEMA.TEXTO_2)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.size = Vector2(w, 50)
	dl.text = texto
	DZUI.cabe_bloco(dl, 50.0)
	c.set_meta("fim", cy + 230.0)
	return c
