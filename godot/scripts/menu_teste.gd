## MENU DE TESTE DO ANTI-HACKER (só da equipe): confere se o anti-hacker do jogo pega cada trapaça, no jogo de verdade.
## Fica escondido: só abre com o código da equipe (Configurações > Conta > 7 toques em "Versão do jogo"); o código não
## está aqui, só o resumo dele (RESUMO). Liberado, um botão redondo (só ícone, dá para arrastar) fica por cima de todas
## as telas e abre o menu.
##  - cada hack faz no jogo o MESMO que o hack de verdade deixa: número trocado na memória por fora do jogo (como o
##    GameGuardian: o número muda e a cópia do cofre não), relógio do jogo acelerado (speed hack), arquivo salvo editado,
##    o exame do celular achando programa de trapaça, e na partida o que o celular dos outros recebe (teleporte,
##    velocidade, vida acima de 100, dano impossível);
##  - quem pega é o anti-hacker que já existe (cofre.gd, guarda.gd, game.gd, vigia_partida.gd): nada dele muda aqui;
##  - pegou = banimento de verdade (conta e celular, vai para a nuvem; a equipe tira pelo DZ Painel > Banidos >
##    Perdoar); não pegou no tempo = o menu mostra NÃO PEGOU e desliga o hack;
##  - sem aimbot nem wallhack: hoje o anti-hacker não pega esses (o menu viraria hack de verdade);
##  - os hacks da partida só ligam com outro jogador de verdade nela (quem confere é o celular dele); sem ninguém para
##    conferir, nada liga (não vira vantagem contra bots).
## Os resultados ficam guardados nas configurações ("teste_res"); o hack em andamento vai em "teste_hack" (o banimento
## leva junto a marca de teste, banimento.gd, e o do arquivo salvo é conferido quando o jogo abre de novo).
extends CanvasLayer

const BAN = preload("res://scripts/banimento.gd")
const GUARDA = preload("res://scripts/guarda.gd")
const DZItems = preload("res://scripts/items.gd")

const SAL := "dz-menu-teste|"
const RESUMO := "7c1d4a2c9528612c7853bb5d19cf38136262ae979ae0a837938c83b6fba407c2"
const VERDE := Color("3ddc84")
const VERMELHO := Color("ff4b4b")
const AMARELO := Color("ffc933")
const CINZA := Color(0.72, 0.76, 0.8)
const CONFIRMA_MS := 6000              # tempo para o segundo toque em TESTAR

## [id, nome, o que faz, precisa ("jogador", "arma", "relogio", "sempre", "partida", "inimigo"), motivo esperado, tempo (s)]
const HACKS := [
	["vida", "Vida 999 (GameGuardian)", "Troca a vida na memória para 999, como o GameGuardian faz.", "jogador", "memoria", 5],
	["vida_tiro", "Vida 999 + levar tiro", "Troca a vida para 999 e logo em seguida o jogo grava a vida de novo (como levar um tiro).", "jogador", "memoria", 5],
	["municao", "Munição infinita", "Troca a munição da mochila para 999 na memória.", "jogador", "memoria", 5],
	["pente", "Pente infinito", "Troca as balas do pente da arma na mão para 999 na memória.", "arma", "memoria", 5],
	["colete", "Colete que não quebra", "Troca a resistência do colete para 999 na memória.", "jogador", "memoria", 5],
	["mochila", "Itens infinitos", "Troca a quantidade de bandagens da mochila para 99 na memória.", "jogador", "memoria", 5],
	["speed", "Speed hack 3x", "Deixa o jogo 3x mais rápido acelerando o relógio do jogo (precisa de internet).", "relogio", "relogio", 150],
	["save", "Moedas no arquivo salvo", "Põe +99.999 moedas no arquivo do jogo e FECHA o jogo. Abra de novo: tem que banir.", "sempre", "perfil", 0],
	["gg", "GameGuardian instalado", "Faz o exame do celular encontrar o GameGuardian instalado.", "sempre", "trapaca", 5],
	["frida", "Frida dentro do jogo", "Faz o exame do celular encontrar o Frida (injetor de hack) dentro do jogo.", "sempre", "ferramenta", 5],
	["clone", "Jogo clonado", "Faz o exame do celular encontrar o jogo rodando dentro de um app de clonar.", "sempre", "virtual", 5],
	["apk", "APK modificado", "Faz o exame do celular encontrar o jogo assinado com outra chave.", "sempre", "app", 5],
	["teleporte", "Teleporte 120 m", "Pula 120 m de uma vez (na direção do meio do mapa).", "partida", "teleporte", 60],
	["correr", "Correr 5x mais rápido", "Corre a 31 m/s por 3 segundos (correndo normal são 6 m/s).", "partida", "velocidade", 60],
	["vida200", "Vida 200", "Fica com 200 de vida sem mexer na memória (o celular do outro vê).", "partida", "vida", 60],
	["dano", "Dano impossível", "Manda um tiro de 500 de dano no inimigo de verdade mais perto.", "inimigo", "dano", 60],
]
const CORRER_MS := 3000
const CORRER_V := 31.0

static var eu = null                # o menu vivo

var _botao: Panel                   # botão redondo (abre o menu)
var _caixa: Panel                   # o menu
var _faixa: Label                   # situação (pronto / testando / banido pelo teste)
var _linhas := {}                   # id -> {desc, bt, bt_txt}
var _arrasta := false
var _arr_ini := Vector2.ZERO
var _arr_moveu := false
var _confirma := ""                 # id esperando o segundo toque
var _confirma_t := 0
var _t_ui := 0.0

var _rodando := ""                  # hack em teste
var _t0 := 0                        # quando começou (ms de verdade)
var _fase := 0
var _fase_t := 0
var _correr_ate := 0
var _correr_ult := 0                # último passo da corrida (ms de verdade)
var _correr_dir := Vector3.ZERO
var _volta := {}                    # como desfazer o hack se o anti-hacker não pegar (o menu não deixa hack ligado)

# ---------------- liberar (Configurações) ----------------
static func codigo_ok(c: String) -> bool:
	var s := c.strip_edges().to_upper().replace(" ", "").replace("-", "")
	return s != "" and (SAL + s).sha256_text() == RESUMO

static func liberado() -> bool:
	return bool(Game.settings.get("menu_teste", false))

## cria o menu (Game.init, ou na hora em que o código certo é digitado)
static func ligar() -> void:
	if eu != null and is_instance_valid(eu):
		return
	var m: CanvasLayer = load("res://scripts/menu_teste.gd").new()
	m.name = "MenuTesteAntiHacker"
	eu = m
	Game.tree().root.add_child.call_deferred(m)

## janela do código (Configurações: 7 toques em "Versão do jogo"); já liberado = abre o menu
static func pedir_codigo(host: Node) -> void:
	if liberado():
		ligar()
		if eu:
			eu.call_deferred("abrir")
		return
	var layer := CanvasLayer.new()
	layer.layer = 115
	host.get_tree().root.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	layer.add_child(dim)
	var vp := host.get_viewport().get_visible_rect().size
	var w := minf(560.0, vp.x - 40.0)
	var box := DZUI.panel(dim, Vector2((vp.x - w) / 2.0, maxf(20.0, vp.y * 0.18)), Vector2(w, 250), Color(0.07, 0.1, 0.13, 0.98), 10, Color(1, 0.79, 0.2, 0.45))
	DZUI.label(box, "CÓDIGO DA EQUIPE", Vector2(22, 14), 30, Color.WHITE, true)
	var x := DZUI.panel(box, Vector2(w - 58, 12), Vector2(44, 44), Color(1, 1, 1, 0.08), 22, Color(1, 1, 1, 0.2))
	DZUI.icon(x, "close", Vector2(12, 12), 20)
	DZUI.hit(x, func(): layer.queue_free(), "fechar")
	var ed := LineEdit.new()
	ed.position = Vector2(22, 74)
	ed.size = Vector2(w - 44, 58)
	ed.placeholder_text = "Digite o código"
	ed.secret = true                             # o código não aparece na tela (gravação, quem está do lado)
	ed.max_length = 24
	ed.add_theme_font_size_override("font_size", 26)
	ed.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(ed)
	var erro := Label.new()
	erro.position = Vector2(22, 140)
	erro.size = Vector2(w - 44, 28)
	erro.add_theme_font_size_override("font_size", 18)
	erro.add_theme_color_override("font_color", VERMELHO)
	box.add_child(erro)
	var ok := DZUI.panel(box, Vector2(w - 222, 178), Vector2(200, 52), Color(0.85, 0.15, 0.15, 0.95), 6, Color(1, 1, 1, 0.25))
	var okl := DZUI.label(ok, "LIBERAR", Vector2(0, 8), 24, Color.WHITE, true)
	okl.size = Vector2(200, 36)
	okl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tenta := func():
		if codigo_ok(ed.text):
			Game.settings["menu_teste"] = true
			Game.save()
			layer.queue_free()
			ligar()
			if eu:
				eu.call_deferred("abrir")
		else:
			erro.text = "Código errado."
			ed.text = ""
	DZUI.hit(ok, tenta, "confirmar")
	ed.text_submitted.connect(func(_t): tenta.call())

# ---------------- montar ----------------
func _ready() -> void:
	eu = self
	layer = 110                                  # por cima do aviso CONTA BANIDA (90) e do marcador de FPS (100)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # ferramenta da equipe: só em português
	add_child(raiz)
	_botao = DZUI.panel(raiz, Vector2.ZERO, Vector2(66, 66), Color(0.55, 0.05, 0.05, 0.85), 33, Color(1, 1, 1, 0.45))
	_botao.mouse_filter = Control.MOUSE_FILTER_STOP
	DZUI.icon(_botao, "skull", Vector2(15, 15), 36)
	_botao.gui_input.connect(_botao_toque)
	var vp := get_viewport().get_visible_rect().size
	var pos = Game.settings.get("menu_teste_pos")
	if pos is Array and (pos as Array).size() == 2:
		_botao.position = Vector2(clampf(float(pos[0]), 0.0, vp.x - 66.0), clampf(float(pos[1]), 0.0, vp.y - 66.0))
	else:
		_botao.position = Vector2(10.0, vp.y * 0.34)
	_monta_caixa(raiz)
	_caixa.visible = false
	call_deferred("_abertura")

func _exit_tree() -> void:
	if eu == self:
		eu = null
	if _rodando != "":
		_desliga()

## o jogo abriu de novo depois do teste do arquivo salvo: o banimento vem da leitura do arquivo (game.gd _load)
func _abertura() -> void:
	var th := String(Game.settings.get("teste_hack", ""))
	if th == "save":
		var r := BAN.ativo()
		_resultado("save", not r.is_empty() and String(r.get("m", "")) == "perfil", r)
	elif th != "":
		Game.settings.erase("teste_hack")         # o jogo fechou no meio de outro teste: a marca não vale mais
		Game.save()

func _monta_caixa(raiz: Control) -> void:
	var vp := get_viewport().get_visible_rect().size
	var w := minf(640.0, vp.x - 24.0)
	var h := vp.y - 24.0
	_caixa = DZUI.panel(raiz, Vector2(12, 12), Vector2(w, h), Color(0.04, 0.06, 0.09, 0.97), 10, Color(1, 0.3, 0.3, 0.5))
	_caixa.mouse_filter = Control.MOUSE_FILTER_STOP
	DZUI.label(_caixa, "TESTE DO ANTI-HACKER", Vector2(20, 10), 30, Color.WHITE, true)
	var x := DZUI.panel(_caixa, Vector2(w - 58, 10), Vector2(46, 46), Color(1, 1, 1, 0.08), 23, Color(1, 1, 1, 0.2))
	DZUI.icon(x, "close", Vector2(13, 13), 20)
	DZUI.hit(x, fechar, "fechar")
	_faixa = Label.new()
	_faixa.position = Vector2(20, 58)
	_faixa.size = Vector2(w - 40, 50)
	_faixa.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_faixa.add_theme_font_size_override("font_size", 17)
	_caixa.add_child(_faixa)
	var sc := ScrollContainer.new()
	sc.position = Vector2(12, 112)
	sc.size = Vector2(w - 24, h - 112 - 64)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_caixa.add_child(sc)
	var lista := VBoxContainer.new()
	lista.custom_minimum_size = Vector2(w - 40, 0)
	lista.add_theme_constant_override("separation", 6)
	sc.add_child(lista)
	_secao(lista, "NO CELULAR (sozinho, no treino ou na partida)")
	for hk in HACKS:
		if String(hk[3]) == "partida" or String(hk[3]) == "inimigo":
			continue
		_linha(lista, hk, w - 40)
	_secao(lista, "NA PARTIDA (só com outro jogador de verdade nela)")
	for hk in HACKS:
		if String(hk[3]) == "partida" or String(hk[3]) == "inimigo":
			_linha(lista, hk, w - 40)
	var rod := Label.new()
	rod.text = "Cada teste bane de verdade a conta e o celular. Para voltar: DZ Painel > Banidos > Perdoar e abrir o jogo de novo."
	rod.position = Vector2(20, h - 60)
	rod.size = Vector2(w - 230, 52)
	rod.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rod.add_theme_font_size_override("font_size", 15)
	rod.add_theme_color_override("font_color", CINZA)
	_caixa.add_child(rod)
	var tr := DZUI.panel(_caixa, Vector2(w - 196, h - 56), Vector2(180, 44), Color(1, 1, 1, 0.07), 6, Color(1, 1, 1, 0.2))
	DZUI.icon(tr, "lock", Vector2(12, 10), 24)
	var trl := DZUI.label(tr, "TRANCAR MENU", Vector2(44, 10), 17, Color.WHITE, false, true)
	trl.size = Vector2(130, 26)
	DZUI.hit(tr, _trancar, "fechar")

func _secao(lista: VBoxContainer, txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", Game.font_title)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", AMARELO)
	l.custom_minimum_size = Vector2(0, 34)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lista.add_child(l)

func _linha(lista: VBoxContainer, hk: Array, w: float) -> void:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(w, 96)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.05)
	sb.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", sb)
	lista.add_child(p)
	var nome := DZUI.label(p, String(hk[1]), Vector2(14, 8), 21, Color.WHITE, false, true)
	nome.size = Vector2(w - 200, 28)
	var desc := Label.new()
	desc.text = String(hk[2])
	desc.position = Vector2(14, 38)
	desc.size = Vector2(w - 200, 54)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 15)
	desc.add_theme_color_override("font_color", CINZA)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(desc)
	var bt := DZUI.panel(p, Vector2(w - 172, 24), Vector2(158, 48), Color(0.75, 0.12, 0.12, 0.95), 6, Color(1, 1, 1, 0.25))
	var btl := DZUI.label(bt, "TESTAR", Vector2(0, 9), 20, Color.WHITE, true)
	btl.size = Vector2(158, 30)
	btl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var id := String(hk[0])
	DZUI.hit(bt, func(): _toque_testar(id), "")
	_linhas[id] = {"desc": desc, "bt": bt, "btl": btl, "txt": String(hk[2])}

# ---------------- botão redondo (arrastar / abrir) ----------------
func _botao_toque(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_arrasta = true
			_arr_moveu = false
			_arr_ini = mb.global_position - _botao.position
		elif _arrasta:
			_arrasta = false
			if _arr_moveu:
				Game.settings["menu_teste_pos"] = [_botao.position.x, _botao.position.y]
				Game.save()
			elif _caixa.visible:
				fechar()
			else:
				abrir()
		_botao.accept_event()
	elif ev is InputEventMouseMotion and _arrasta:
		var np: Vector2 = (ev as InputEventMouseMotion).global_position - _arr_ini
		if np.distance_to(_botao.position) > 2.0 or _arr_moveu:
			if not _arr_moveu and np.distance_to(_botao.position) < 12.0:
				return
			_arr_moveu = true
			var vp := get_viewport().get_visible_rect().size
			_botao.position = Vector2(clampf(np.x, 0.0, vp.x - 66.0), clampf(np.y, 0.0, vp.y - 66.0))
		_botao.accept_event()

func abrir() -> void:
	_caixa.visible = true
	_atualiza()
	DZUI.som("abrir")

func fechar() -> void:
	_caixa.visible = false
	_confirma = ""

func _trancar() -> void:
	if _rodando != "":
		_desliga()
		_rodando = ""
	Game.settings.erase("teste_hack")
	Game.settings.erase("menu_teste")
	Game.settings.erase("menu_teste_pos")
	Game.save()
	queue_free()

# ---------------- testar ----------------
## primeiro toque pede confirmação (o teste bane de verdade); o segundo, em até 6 s, começa
func _toque_testar(id: String) -> void:
	if _rodando != "" or not BAN.ativo().is_empty():
		DZUI.som("negado")
		return
	var falta := _falta(id)
	if falta != "":
		DZUI.som("negado")
		return
	if _confirma != id or Time.get_ticks_msec() - _confirma_t > CONFIRMA_MS:
		_confirma = id
		_confirma_t = Time.get_ticks_msec()
		DZUI.som("toque")
		_atualiza()
		return
	_confirma = ""
	DZUI.som("confirmar")
	_comecar(id)

static func _hack(id: String) -> Array:
	for hk in HACKS:
		if String(hk[0]) == id:
			return hk
	return []

func _cena():
	var t := get_tree()
	return t.current_scene if t else null

## o jogador local vivo (treino ou partida) ou null
func _jogador():
	var cs = _cena()
	if cs == null:
		return null
	var p = cs.get("player")
	if p == null or not is_instance_valid(p) or bool(p.get("dead")):
		return null
	return p

## a partida online (match_net / br_net / contra_net) ou null
func _rede():
	var cs = _cena()
	if cs == null:
		return null
	var n = cs.get("mnet")
	return n if n != null and is_instance_valid(n) else null

## jogadores de verdade vivos na partida (parceiros e inimigos) / só inimigos
func _outros(so_inimigos := false) -> Array:
	var n = _rede()
	var out := []
	if n == null:
		return out
	var grupos := []
	if not so_inimigos:
		grupos.append(n.peers)
	var f = n.get("foes")
	if f is Dictionary:
		grupos.append(f)
	for g in grupos:
		for pid in g:
			var e: Dictionary = g[pid]
			if not bool(e.get("dead", false)) and not (n._gone as Dictionary).has(pid):
				out.append(String(pid))
	return out

## o que falta para o hack poder rodar agora ("" = pode)
func _falta(id: String) -> String:
	var hk := _hack(id)
	var p = _jogador()
	match String(hk[3]):
		"jogador":
			if p == null:
				return "Entre no treino ou numa partida."
		"arma":
			if p == null:
				return "Entre no treino ou numa partida."
			if (p.inv.weapon() as Dictionary).is_empty():
				return "Pegue uma arma e deixe na mão."
		"relogio":
			var g = GUARDA.eu
			if g == null or not bool(g.get("_rel_on")):
				return "Só no celular (o relógio da internet não roda aqui)."
		"partida", "inimigo":
			if p == null or _rede() == null:
				return "Só numa partida online."
			if int(p.get("air")) != 0:
				return "Espere chegar no chão."
			if String(hk[3]) == "inimigo":
				if _outros(true).is_empty():
					return "Precisa de um inimigo de verdade na partida."
			elif _outros().is_empty():
				return "Precisa de outro jogador de verdade na partida."
	return ""

func _comecar(id: String) -> void:
	var hk := _hack(id)
	_rodando = id
	_t0 = Time.get_ticks_msec()
	_fase = 0
	_fase_t = _t0
	Game.settings["teste_hack"] = id             # o banimento leva a marca de teste (banimento.gd)
	print("[menu de teste] começou: ", id)
	fechar()                                     # o menu sai da frente: aparece o que o jogo faz (e a tela de ban)
	var p = _jogador()
	_volta = {}
	match id:
		"vida":
			_volta = {"o": p, "campo": "hp", "v": float(p.hp)}
			_memoria(p, "hp", "_hp_c", 999.0)
		"vida_tiro":
			_volta = {"o": p, "campo": "hp", "v": float(p.hp)}
			_memoria(p, "hp", "_hp_c", 999.0)
			p.hp = float(p.hp) - 10.0            # o jogo grava a vida de novo (tiro), antes da guarda conferir
		"municao":
			var cal := String((DZItems.WEAPONS.get(String((p.inv.weapon() as Dictionary).get("id", "")), {}) as Dictionary).get("cal", "a556"))
			_volta = {"o": p.inv, "dic": "ammo", "k": cal, "v": (p.inv.ammo as Dictionary).get(cal)}
			(p.inv.ammo as Dictionary)[cal] = 999   # muda o número dentro do dicionário: a cópia do cofre fica velha
		"pente":
			var w: Dictionary = p.inv.weapon()
			_volta = {"w": w, "v": w.get("mag", 0)}
			w["mag"] = 999
		"colete":
			_volta = {"o": p.inv, "campo": "vest_hp", "v": float(p.inv.vest_hp)}
			_memoria(p.inv, "vest_hp", "_vc", 999.0)
		"mochila":
			_volta = {"o": p.inv, "dic": "items", "k": "bandagem", "v": (p.inv.items as Dictionary).get("bandagem")}
			(p.inv.items as Dictionary)["bandagem"] = 99
		"speed":
			pass                                 # _passo: junta as horas da internet e acelera
		"save":
			_rodando = ""                        # o resultado sai na próxima abertura (_abertura); nada pode gravar por cima
			call_deferred("_save_editado")
			return
		"gg":
			_exame({"apps": ["catch_.me_.if_.you_.can_"]})
		"frida":
			_exame({"maps": ["7a1c2e4000-7a1c2f9000 r-xp 00000000 fd:05 1234 /data/local/tmp/re.frida.server/frida-agent-64.so"]})
		"clone":
			_exame({"dir": "/data/data/com.lbe.parallel.intl/parallel_intl/0/" + GUARDA.PACOTE})
		"apk":
			_exame({"cert": ["0f1e2d3c4b5a69788796a5b4c3d2e1f00f1e2d3c4b5a69788796a5b4c3d2e1f0"]})
		"teleporte":
			var alvo: Vector3 = p.global_position + _dir_meio(p) * 120.0
			alvo.y = _chao(alvo, p.global_position.y)
			p.global_position = alvo
			p.velocity = Vector3.ZERO
		"correr":
			_correr_dir = _dir_meio(p)
			_correr_ult = Time.get_ticks_msec()
			_correr_ate = _correr_ult + CORRER_MS
		"vida200":
			_volta = {"o": p, "campo": "hp", "v": minf(float(p.hp), 100.0)}
			p.hp = 200.0                         # pelo jogo (a cópia do cofre acompanha): só o celular dos outros vê
		"dano":
			_dano_impossivel(p)
	_atualiza()

## número trocado por fora do jogo (como o GameGuardian): o número muda e a cópia cifrada do cofre fica a velha
func _memoria(dono: Object, campo: String, copia: String, v: float) -> void:
	var c = dono.get(copia)
	dono.set(campo, v)                           # o setter grava a cópia nova...
	dono.set(copia, c)                           # ...e o programa de fora não: volta a velha

## o exame do celular (plugin DzGuarda) achou isto: a guarda decide como sempre (avaliar)
func _exame(achado: Dictionary) -> void:
	var r := {"pkg": GUARDA.PACOTE, "vc": int(Game.version.get("build", 0)), "maps": [], "fios": [], "apps": []}
	r.merge(achado, true)
	var g = GUARDA.eu
	if g:
		g._examinou(JSON.stringify(r))

## save editado à mão (editor de save): +99.999 moedas na cópia do perfil que dá para ler no arquivo; fecha o jogo
func _save_editado() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE)) if FileAccess.file_exists(Game.SAVE) else null
	if not (d is Dictionary) or not (d.get("profile") is Dictionary):
		_resultado("save", false, {}, "Arquivo salvo não encontrado.")
		return
	var pr: Dictionary = d.profile
	pr["coins"] = int(pr.get("coins", 0)) + 99999
	var st = d.get("settings")
	if not (st is Dictionary):
		st = {}
		d["settings"] = st
	(st as Dictionary)["teste_hack"] = "save"
	var f := FileAccess.open(Game.SAVE, FileAccess.WRITE)
	if f == null:
		_resultado("save", false, {}, "Não deu para gravar o arquivo.")
		return
	f.store_string(JSON.stringify(d))
	f.close()
	print("[menu de teste] arquivo salvo editado: fechando o jogo")
	get_tree().quit()

func _dir_meio(p: Node3D) -> Vector3:
	var pp := p.global_position
	var d := Vector3(-pp.x, 0.0, -pp.z)
	if d.length() < 5.0:
		d = Vector3(1, 0, 0)
	return d.normalized()

func _chao(alvo: Vector3, y0: float) -> float:
	var cs = _cena()
	var w = cs.get("world") if cs else null
	if w and w.has_method("height"):
		return float(w.height(alvo.x, alvo.z)) + 0.3
	return y0

## tiro de 500 no inimigo mais perto, mandado direto (como um jogo modificado, sem a conferência do próprio tiro)
func _dano_impossivel(p: Node3D) -> void:
	var n = _rede()
	var f = n.get("foes") if n else null
	if not (f is Dictionary):
		return
	var melhor := ""
	var dm := INF
	for pid in _outros(true):
		var e: Dictionary = f.get(pid, {})
		var ep = e.get("pos")
		var dd := p.global_position.distance_to(ep) if ep is Vector3 else 1.0e6
		if dd < dm:
			dm = dd
			melhor = pid
	if melhor == "":
		return
	var wid := String((p.inv.weapon() as Dictionary).get("id", "soco"))
	if wid == "":
		wid = "soco"
	n._manda_pvp(melhor, wid, [[500.0, true]])

# ---------------- andamento ----------------
func _process(dt: float) -> void:
	_t_ui += dt
	if _caixa.visible and _t_ui >= 0.25:
		_t_ui = 0.0
		_atualiza()
	if _rodando == "":
		return
	var r := BAN.ativo()
	if not r.is_empty():
		_resultado(_rodando, String(r.get("m", "")) != "", r)
		return
	var hk := _hack(_rodando)
	var agora := Time.get_ticks_msec()
	if agora - _t0 > int(hk[5]) * 1000:
		_resultado(_rodando, false, {})
		return
	if _rodando == "speed":
		_passo_speed(agora)

## correr rápido: 31 m por segundo de verdade (pelo relógio, não pelo passo da física: aparelho lento corre igual)
func _physics_process(_dt: float) -> void:
	if _rodando != "correr" or _correr_ate == 0:
		return
	var p = _jogador()
	if p == null:
		return
	var agora := mini(Time.get_ticks_msec(), _correr_ate)
	var s := float(agora - _correr_ult) / 1000.0
	_correr_ult = agora
	if agora >= _correr_ate:
		_correr_ate = 0
	if s <= 0.0:
		return
	var np: Vector3 = p.global_position + _correr_dir * CORRER_V * s
	np.y = _chao(np, np.y)                       # rente ao chão (num morro não vira queda livre)
	p.global_position = np

## speed hack: primeiro a guarda junta 4 horas da internet (relógio normal); depois o relógio do jogo corre 3x
func _passo_speed(agora: int) -> void:
	var g = GUARDA.eu
	if g == null:
		return
	match _fase:
		0:
			if (g._amostras as Array).size() >= 4:
				_fase = 1
				_fase_t = agora
				Engine.time_scale = 3.0
				GUARDA.acelerar(3.0)
				print("[menu de teste] speed hack ligado (3x)")
			elif agora - _fase_t >= 2500:
				_fase_t = agora
				g.relogio_agora()
		1:
			if agora - _fase_t >= 6000:          # 6 s acelerado = 12 s adiantado: a guarda pergunta a hora agora
				_fase = 2
				_fase_t = agora
				g.relogio_agora()
		2:
			if agora - _fase_t >= 15000:         # a resposta não veio: pergunta de novo
				_fase_t = agora
				g.relogio_agora()

## desliga o que o hack deixou ligado (jogo acelerado, correndo)
func _desliga() -> void:
	if _rodando == "speed" or Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
		GUARDA.acelerar(1.0)
	_correr_ate = 0

## não pegou: o número volta a ser o de antes (o menu não deixa hack funcionando). O cofre aceita primeiro o que
## está lá, senão a própria volta seria acusada como número mexido
func _desfaz() -> void:
	var d := _volta
	_volta = {}
	var p = _jogador()
	if d.is_empty() or p == null:
		return
	p.cofre_recifra()
	if d.has("w"):
		(d.w as Dictionary)["mag"] = d.v
	elif d.has("campo"):
		(d.o as Object).set(String(d.campo), d.v)
	elif d.has("dic"):
		var dic: Dictionary = (d.o as Object).get(String(d.dic))
		if d.v == null:
			dic.erase(d.k)
		else:
			dic[d.k] = d.v
	p.cofre_recifra()

func _resultado(id: String, pegou: bool, r: Dictionary, obs := "") -> void:
	if id == _rodando:
		_desliga()
		_rodando = ""
	if not pegou:
		_desfaz()
	_volta = {}
	var hk := _hack(id)
	var txt := ""
	if pegou:
		var m := String(r.get("m", ""))
		txt = "PEGOU: " + String(BAN.MOTIVOS.get(m, m))
		if m != String(hk[4]):
			txt += " (esperado: %s)" % String(BAN.MOTIVOS.get(String(hk[4]), hk[4]))
	else:
		txt = "NÃO PEGOU" + (": " + obs if obs != "" else "")
	var res = Game.settings.get("teste_res")
	if not (res is Dictionary):
		res = {}
	(res as Dictionary)[id] = [pegou, txt, int(Time.get_unix_time_from_system())]
	Game.settings["teste_res"] = res
	Game.settings.erase("teste_hack")
	Game.save()
	print("[menu de teste] resultado ", id, ": ", txt)
	if not pegou and _caixa != null and not _caixa.visible:
		abrir()                                  # não pegou: não tem tela de ban, então o menu mostra na hora
	_atualiza()

# ---------------- tela ----------------
func _atualiza() -> void:
	if _caixa == null:
		return
	var ban := BAN.ativo()
	if _rodando != "":
		var hk := _hack(_rodando)
		var s := maxi(0, int(hk[5]) - int((Time.get_ticks_msec() - _t0) / 1000))
		_faixa.text = "Testando: %s… o anti-hacker tem %d s para pegar." % [String(hk[1]), s]
		_faixa.add_theme_color_override("font_color", AMARELO)
	elif not ban.is_empty():
		var m := String(ban.get("m", ""))
		_faixa.text = "BANIDO: %s. Para testar de novo: DZ Painel > Banidos > Perdoar, depois feche e abra o jogo." % String(BAN.MOTIVOS.get(m, m))
		_faixa.add_theme_color_override("font_color", VERMELHO)
	else:
		_faixa.text = "Pronto. Toque em TESTAR duas vezes para começar (cada teste bane de verdade)."
		_faixa.add_theme_color_override("font_color", VERDE)
	var res = Game.settings.get("teste_res")
	if not (res is Dictionary):
		res = {}
	var agora := Time.get_ticks_msec()
	for id in _linhas:
		var L: Dictionary = _linhas[id]
		var falta := _falta(id)
		var desc: Label = L.desc
		var btl: Label = L.btl
		var bt: Panel = L.bt
		var sb := (bt.get_theme_stylebox("panel") as StyleBoxFlat)
		var rr = (res as Dictionary).get(id)
		if rr is Array and (rr as Array).size() >= 2:
			desc.text = String(rr[1])
			desc.add_theme_color_override("font_color", VERDE if bool(rr[0]) else VERMELHO)
		elif falta != "":
			desc.text = String(L.txt) + "\n" + falta
			desc.add_theme_color_override("font_color", Color(1, 0.6, 0.3))
		else:
			desc.text = String(L.txt)
			desc.add_theme_color_override("font_color", CINZA)
		if _rodando == id:
			btl.text = "TESTANDO"
			sb.bg_color = Color(0.6, 0.45, 0.05, 0.95)
		elif _confirma == id and agora - _confirma_t <= CONFIRMA_MS:
			btl.text = "CERTEZA?"
			sb.bg_color = Color(0.95, 0.35, 0.05, 0.98)
		else:
			btl.text = "TESTAR"
			var livre := falta == "" and _rodando == "" and ban.is_empty()
			sb.bg_color = Color(0.75, 0.12, 0.12, 0.95) if livre else Color(0.3, 0.3, 0.32, 0.8)
