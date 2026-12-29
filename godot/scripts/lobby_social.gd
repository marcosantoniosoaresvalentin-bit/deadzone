## Lobby — parte social: a equipe aparece no cenário (o personagem de cada um, com a roupa dele), com uma
## etiqueta embaixo de cada personagem (nome + nível) que abre o cartão do jogador: dados da conta, botão de
## adicionar amigo (se ainda não é), expulsar (só o dono) e sair da equipe. Caixa de mensagens (envelope MENSAGENS):
## tela cheia (presentes_screen.gd no modo "cartas") com os convites de equipe (aceitar/recusar) e os avisos do jogo
## em cima e as cartinhas da EQUIPE do jogo (mensagem, advertência, resposta do suporte, ajuste de moedas;
## presentes.gd) embaixo. Lista de amigos (online primeiro) para convidar, adicionar amigo pelo ID e o cartão do
## convite no alto da tela quando chega convite ou pedido de amizade (convite_aviso.gd), com os avisos de quem
## entrou na equipe ou recusou o convite.
extends Node

const Outfit := preload("res://scripts/outfit.gd")
const RANKS := preload("res://scripts/ranks.gd")
const AVISO := preload("res://scripts/convite_aviso.gd")
const ENT := preload("res://scripts/entradas.gd")
const TEMA = preload("res://scripts/ui_tema.gd")
const PLACA_TAM := Vector2(304, 64)     # placa embaixo dos pés de cada parceiro
## parceiros atrás de mim (eu sempre na frente, no meio): 1 à esquerda, 2 à direita, 3 mais atrás à direita
const SPOTS := [Vector3(-1.2, 0, -1.7), Vector3(1.4, 0, -1.7), Vector3(2.6, 0, -2.5)]
const YEL := Color("ffc933")
const GREEN := Color(0.3, 0.85, 0.4)
const RED := Color(0.9, 0.3, 0.27)

var lobby
var soc
var mates := {}          # id -> personagem 3D
var tags := {}           # id -> etiqueta (Control)
var layer: CanvasLayer
var card_layer: CanvasLayer
var aviso: AVISO                # convite_aviso.gd: cartão do convite e avisos curtos no alto (criado no 1º convite)
var _mail_tela: CanvasLayer       # MENSAGENS aberta (tela cheia)
var _fr_list: VBoxContainer
var _sig := ""
# ENTRADAS (entradas.gd): quem chega na equipe com o saguão aberto aparece com a entrada equipada dele
var _vistos := {}         # parceiros que já estavam aqui (a entrada só toca para quem chega depois)
var _base_ok := false     # a primeira leitura da equipe (quem já estava) já passou
var _entrando_ant := false
var _t0 := 0
var _pend := {}           # id -> ms em que chegou: escondido esperando o cartão (qual entrada) e o saguão à mostra
var _ent_fx := {}         # id -> entrada tocando no parceiro
var _minha_ent := 0       # ms do "entrei na equipe" por convite: a minha entrada toca quando o saguão estiver à mostra
var aguias := {}          # id -> águia do parceiro pousada do lado dele (aguia_pousada.gd), pelo "pet" do cartão
# onde a águia do parceiro fica (em relação aos pés dele, um lugar por vaga de SPOTS), de frente para a câmera e virada
# um pouco para o dono (AG_OLHAR). Medido na tela (larga e 16:9) com o esqueleto novo da águia, para quase não cobrir
# ninguém, nem as outras águias, nem os botões e nomes: a da vaga 0 fica do lado direito e bem atrás (longe do botão
# SALAS); a da vaga 1 fica do lado ESQUERDO do dono (do lado direito dele fica o parceiro da vaga 2); a da vaga 2,
# do lado direito e um pouco atrás. AG_OFF_CHEIA = vaga 1 com a equipe cheia (o mesmo lugar)
## (vaga 1: do lado direito e atrás do dono, como a minha — do lado esquerdo ela ficava bem atrás da minha águia na
## tela, parecendo uma águia de duas cabeças; com a equipe cheia um pouco mais perto dele, longe do parceiro da vaga 2)
const AG_OFF := [Vector3(0.45, 0, -0.9), Vector3(0.58, 0, -0.7), Vector3(0.55, 0, -0.4)]
const AG_OFF_CHEIA := Vector3(0.5, 0, -0.62)
const AG_OLHAR := 2.35

func _exit_tree() -> void:
	if soc:
		soc.on_change = Callable()
		soc.on_toast = Callable()
		soc.go_cb = Callable()
		soc.on_team_msg = Callable()
		soc.on_emote = Callable()

func setup(l) -> void:
	lobby = l
	soc = load("res://scripts/social.gd").get_or_make()
	soc.on_change = func(): _refresh()
	soc.on_toast = func(e): _toast(e)
	# avisos da equipe (alguém saiu, equipe desfeita, não deu para entrar, novo dono): no alto da tela
	soc.on_team_msg = func(t: String): _aviso().aviso(t, YEL, "team")
	# gesto de um parceiro no saguão dele: toca no personagem dele aqui (social.gd send_emote)
	soc.on_emote = func(id: String, gid: String): _emote_parceiro(id, gid)
	soc.call_deferred("set_playing", false)
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_t0 = Time.get_ticks_msec()
	_refresh.call_deferred()

## status da equipe, dos amigos e da caixa mudou
func _refresh() -> void:
	if not is_instance_valid(lobby):
		return
	_sync_mates()
	# o cartão do convite sobe se o convite já foi respondido (pela caixa de mensagens)
	if aviso and is_instance_valid(aviso) and aviso.aberto():
		var te: Dictionary = aviso.e
		if not (soc.inbox.has(te) or (String(te.get("k", "")) == "fr" and soc.has_request(String(te.get("from", ""))))):
			aviso.fechar()
	if lobby.has_method("social_changed"):
		lobby.social_changed()
	if is_instance_valid(_mail_tela):
		_mail_tela.recarregar()
	if _fr_list and is_instance_valid(_fr_list):
		_fill_friends()

# ---------------- equipe no cenário ----------------
func _sync_mates() -> void:
	var others: Array = soc.members().filter(func(x): return x != soc.me)
	# quem já estava na equipe quando o saguão abriu (ou quando eu entrei numa equipe) aparece direto, sem entrada
	var entra: bool = soc.entrando()
	var base: bool = not _base_ok or _entrando_ant or entra or Time.get_ticks_msec() - _t0 < 2500
	_entrando_ant = entra
	_base_ok = true
	for id in aguias.keys():
		if not others.has(id) or others.find(id) >= SPOTS.size():
			if is_instance_valid(aguias[id]):
				(aguias[id] as Node).queue_free()
			aguias.erase(id)
	for id in mates.keys():
		if not others.has(id):
			(mates[id] as Node).queue_free()
			mates.erase(id)
			if _ent_fx.has(id) and is_instance_valid(_ent_fx[id]):
				(_ent_fx[id] as Node).queue_free()
			_ent_fx.erase(id)
	for id in _vistos.keys():
		if not others.has(id):
			_vistos.erase(id)                      # saiu: se voltar, chega com a entrada de novo
			_pend.erase(id)
	for id in others:
		if not _vistos.has(id):
			_vistos[id] = true
			if not base:
				_pend[id] = Time.get_ticks_msec()
	for i in others.size():
		var id: String = others[i]
		if i >= SPOTS.size():
			break
		var c: Dictionary = soc.card(id)
		var kind := String(c.get("ch2", c.get("ch", "m")))   # "ch2" (social.gd my_card): "ch" fica "m" para versões antigas
		if not kind in DZChar.KINDS:
			kind = "m"                             # tipo desconhecido vira masculino (senão remontava a cada aviso)
		if mates.has(id) and String((mates[id] as Node).get_meta("ch", "m")) != kind:
			(mates[id] as Node).queue_free()       # trocou de personagem: monta de novo
			mates.erase(id)
		if not mates.has(id):
			var ch: Node3D = DZChar.make(kind)
			lobby.add_child(ch)
			ch.position = SPOTS[i]
			ch.rotation.y = -0.22 * signf(SPOTS[i].x)
			var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
			if ap and ap.has_animation("IdleLobby"):
				ap.play("IdleLobby")
				ap.seek(randf() * 2.0, true)
			mates[id] = ch
			ch.set_meta("look", "")
			if _pend.has(id):
				ch.visible = false                 # chegou agora: aparece com a entrada dele (_entradas)
		var chn: Node3D = mates[id]
		if not (_ent_fx.has(id) and is_instance_valid(_ent_fx[id])):
			chn.position = SPOTS[i]                # no meio da entrada quem mexe nele é ela (o Portal anda até o lugar)
		var look := String(c.get("shirt", "")) + "|" + String(c.get("shoes", "")) + "|" + String(c.get("pants", "")) + "|" + String(c.get("ac", ""))
		if String(chn.get_meta("look")) != look:
			chn.set_meta("look", look)
			Outfit.apply(chn, String(c.get("shirt", "")))
			Outfit.apply_pants(chn, String(c.get("pants", "")))
			Outfit.apply_shoes(chn, String(c.get("shoes", "")))
			Outfit.apply_acc_code(chn, String(c.get("ac", "")))
		_sync_aguia(id, i, c, base, mini(others.size(), SPOTS.size()))
	_sync_tags()

## a águia do parceiro (cartão "pet" = "aguia", e o visual em "pet_skin"): pousada do lado dele. Quem já estava quando o saguão abriu tem ela
## pousada; quem chega agora (ou equipa agora) tem ela chegando voando depois da entrada dele
func _sync_aguia(id: String, i: int, c: Dictionary, base: bool, qtd: int) -> void:
	var ag: Node3D = aguias.get(id)
	if ag != null and not is_instance_valid(ag):
		aguias.erase(id)
		ag = null
	if String(c.get("pet", "")) != "aguia":
		if ag != null:
			ag.queue_free()
			aguias.erase(id)
		return
	var sk := String(c.get("pet_skin", ""))        # o visual dela (pets.gd skin: "" a comum, "fogo" a Águia de Fogo)
	if sk != "" and sk != "fogo":
		sk = ""                                    # visual que esta versão não conhece: a comum
	if ag != null:
		ag.call("set_skin", sk)                    # ele trocou de águia no inventário: o visual troca na hora
	if ag == null:
		ag = load("res://scripts/aguia_pousada.gd").new()
		ag.name = "AguiaParceiro"
		ag.set("skin", sk)
		ag.set("dono", func():
			var n = mates.get(id)
			return n if n != null and is_instance_valid(n) else null)
		ag.set("entrada", func(): return _pend.has(id) or (_ent_fx.has(id) and is_instance_valid(_ent_fx[id])))
		ag.set("espera", func(): return not lobby.livre())
		ag.set("chegar", not base)
		lobby.add_child(ag)
		aguias[id] = ag
	ag.set("off", AG_OFF_CHEIA if i == 1 and qtd >= 3 else AG_OFF[i])
	ag.set("olhar", AG_OLHAR)

## gesto de um parceiro (ele tocou no personagem dele e escolheu na roda): o personagem dele aqui faz o mesmo gesto,
## com o som (só com o saguão à mostra), e volta para o parado no fim. Escondido esperando a entrada ou no meio
## dela: não faz (a entrada tem a vez)
func _emote_parceiro(id: String, gid: String) -> void:
	# gesto da águia dele (aguia_gestos.gd): a águia pousada do lado dele aqui faz o mesmo (só com o saguão à mostra)
	var AGG = load("res://scripts/aguia_gestos.gd")
	if AGG.e_da_aguia(gid):
		var ag = aguias.get(id)
		if ag != null and is_instance_valid(ag) and (ag as Node).has_method("emote") and lobby.livre():
			ag.call("emote", gid)
		return
	var EM = load("res://scripts/emotes.gd")
	var E: Dictionary = EM.LIST.get(gid, {})
	var n = mates.get(id)
	if E.is_empty() or n == null or not is_instance_valid(n) or not (n as Node3D).visible or _pend.has(id) or _ent_fx.has(id):
		return
	var ap: AnimationPlayer = (n as Node).get_node_or_null("DZAnim")
	if ap == null or not ap.has_animation(String(E.clip)):
		return
	ap.play(String(E.clip), 0.3)
	if lobby.livre():
		EM.play_sfx(gid, n)
	else:
		EM.objeto(gid, n)              # tela aberta: sem o som, mas o objeto do gesto aparece
	if not ap.has_meta("em_fim"):
		ap.set_meta("em_fim", true)
		ap.animation_finished.connect(func(nome: StringName):
			if String(nome).begins_with("Emote_") and is_instance_valid(ap) and ap.has_animation("IdleLobby"):
				ap.play("IdleLobby", 0.45))

## placa embaixo dos pés de cada parceiro (a minha não aparece): foto do perfil, nome, situação na equipe
## e o + de adicionar amigo. Tocar na foto ou no nome abre a janelinha do perfil dele.
func _sync_tags() -> void:
	var ids: Array = soc.members().filter(func(x): return x != soc.me)
	for id in tags.keys():
		if not ids.has(id):
			(tags[id] as Node).queue_free()
			tags.erase(id)
	for id in ids:
		var c: Dictionary = soc.card(id)
		if not tags.has(id):
			tags[id] = _plate(String(id))
		var tg: Panel = tags[id]
		var ctag := String(c.get("cl", "")).left(4)           # TAG do clã dele (cla.gd), na frente do nome
		(tg.find_child("N", true, false) as Label).text = ("[" + ctag + "] " if ctag != "" else "") + String(c.get("n", id))
		(tg.find_child("P", true, false) as TextureRect).texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
		var rdl := tg.find_child("R", true, false) as Label
		if id == soc.leader():
			rdl.text = Game.t("DONO  ·  %s") % RANKS.title(int(c.get("lvl", 1)))
			_pinta_placa(tg, "dono")
		elif soc.is_ready(id):
			rdl.text = Game.t("PRONTO  ·  %s") % RANKS.title(int(c.get("lvl", 1)))
			_pinta_placa(tg, "pronto")
		else:
			rdl.text = Game.t("AGUARDANDO  ·  %s") % RANKS.title(int(c.get("lvl", 1)))
			_pinta_placa(tg, "aguardando")
		var add: Control = tg.find_child("A", true, false)
		var fr: bool = soc.is_friend(id)
		(add.find_child("I", true, false) as TextureRect).texture = load("res://assets/icons/%s.svg" % ("check" if fr or add.has_meta("sent") else "plus"))
		add.modulate = Color(1, 1, 1, 0.45) if fr or add.has_meta("sent") else Color.WHITE

## cor da placa pela situação na equipe: dono (metal claro), pronto (verde) ou aguardando (metal); a caixa vem do TEMA
## (guardada: a mesma situação usa a mesma caixa)
func _pinta_placa(tg: Control, estado: String) -> void:
	var cor: Color = TEMA.METAL_CLARO if estado == "dono" else (TEMA.VERDE_CLARO if estado == "pronto" else TEMA.METAL)
	tg.add_theme_stylebox_override("panel", TEMA.caixa_painel("elevado", {"chanfros": [10, 0, 10, 0], "margens": [0, 0],
		"faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": cor, "cor_borda": Color(cor, 0.55) if estado != "aguardando"
		else Color(TEMA.METAL, 0.4), "sombra": 8.0, "cor_sombra": Color(0, 0, 0, 0.4)}))
	var rl := tg.find_child("R", true, false) as Label
	if rl:
		rl.add_theme_color_override("font_color", TEMA.TEXTO if estado == "dono" else (TEMA.VERDE_CLARO if estado == "pronto"
			else TEMA.TEXTO_2))
		rl.add_theme_font_size_override("font_size", 14)
		DZUI.cabe(rl, PLACA_TAM.x - 72 - 62, 0.93)       # situação comprida (outras línguas): letra um pouco menor

func _plate(id: String) -> Panel:
	var p := Panel.new()
	p.size = PLACA_TAM
	layer.add_child(p)
	_pinta_placa(p, "aguardando")
	var fr := Panel.new()
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.position = Vector2(9, 6)
	fr.size = Vector2(52, 52)
	fr.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0], "margens": [0, 0],
		"cor_borda": Color(TEMA.METAL_CLARO, 0.5), "cantoneira": 8.0, "cantoneira_larg": 2.0, "cantoneira_dist": 3.0,
		"cor_cantoneira": TEMA.VERDE_CLARO, "cantoneiras": 5}))
	p.add_child(fr)
	var pic := TextureRect.new()
	pic.name = "P"
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(2, 2)
	pic.size = Vector2(48, 48)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(pic)
	var nl := TEMA.rotulo(p, "", "corpo_forte", TEMA.TEXTO)
	nl.name = "N"
	nl.add_theme_font_override("font", TEMA.fonte_corpo(800))
	nl.add_theme_font_size_override("font_size", 19)
	nl.position = Vector2(71, 6)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.size = Vector2(PLACA_TAM.x - 71 - 62, 28)
	var rl := TEMA.rotulo(p, "", "legenda", TEMA.TEXTO_2)
	rl.name = "R"
	rl.add_theme_font_override("font", TEMA.fonte_corpo(700))
	rl.add_theme_font_size_override("font_size", 14)
	rl.position = Vector2(72, 35)
	rl.clip_text = true
	rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rl.size = Vector2(PLACA_TAM.x - 72 - 62, 20)
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var hit := Control.new()
	hit.size = Vector2(PLACA_TAM.x - 58, PLACA_TAM.y)
	p.add_child(hit)
	TEMA.animar_toque(DZUI.hit(hit, func(): open_card(id, p), "abrir"), p)
	# + adicionar amigo
	var a := Panel.new()
	a.name = "A"
	a.position = Vector2(PLACA_TAM.x - 56, 8)
	a.size = Vector2(48, 48)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(a)
	var ai := DZUI.icon(a, "plus", Vector2(13, 13), 22, TEMA.TEXTO)
	ai.name = "I"
	var ah := DZUI.hit(a, func():
		if not soc.is_friend(id) and not a.has_meta("sent"):
			soc.add_friend(id)
			a.set_meta("sent", true)
			_sync_tags(), "confirmar")
	TEMA.estados_hit(ah, a, TEMA.caixa_botao("icone", "normal", {"margens": [0, 0], "chanfros": [6, 0, 6, 0]}),
		TEMA.caixa_botao("icone", "pressed", {"margens": [0, 0], "chanfros": [6, 0, 6, 0]}))
	return p

func _process(_dt: float) -> void:
	var cam: Camera3D = lobby.get_viewport().get_camera_3d() if is_instance_valid(lobby) else null
	if cam == null:
		return
	for id in tags:
		var n: Node3D = lobby.ch if id == soc.me else mates.get(id)
		if n == null or not is_instance_valid(n):
			continue
		var sp: Vector2 = cam.unproject_position(n.global_position + Vector3(0, -0.02, 0.25))
		var tg: Control = tags[id]
		tg.position = sp - Vector2(tg.size.x * 0.5, 0)
		# a placa espera a entrada do parceiro (e a minha) acabar
		tg.visible = not cam.is_position_behind(n.global_position) and not _pend.has(id) and not _ent_fx.has(id) \
			and not (id == soc.me and lobby.entrada_tocando())
	_entradas()

## parceiro que acabou de chegar fica escondido até o cartão dele dizer qual entrada está equipada e o saguão estar à
## mostra (sem tela cheia por cima); aí a entrada toca no lugar dele. Sem entrada, sem cartão em 2,5 s ou esperando
## mais de 15 s: só aparece. E a minha entrada, quando entrei na equipe de alguém aceitando o convite
func _entradas() -> void:
	var agora := Time.get_ticks_msec()
	for id in _pend.keys():
		var n: Node3D = mates.get(id)
		if n == null or not is_instance_valid(n):
			continue
		var en := String(soc.card(id).get("en", ""))
		var espera := agora - int(_pend[id])
		var tem := ENT.LIST.has(en)
		if (not tem and (soc.cards.has(id) or espera > 2500)) or espera > 15000:
			n.visible = true
			_pend.erase(id)
			continue
		if not tem or not lobby.livre():
			n.visible = false
			continue
		n.visible = true
		_pend.erase(id)
		# skin de helicóptero do parceiro (cartão "heli"), para a entrada de helicóptero vir com a dele
		n.set_meta("skin_heli", String(soc.card(id).get("heli", "")))
		var fx = ENT.tocar(en, lobby, n)
		if fx:
			_ent_fx[id] = fx
	var acabou := false
	for id in _ent_fx.keys():
		if not is_instance_valid(_ent_fx[id]):
			_ent_fx.erase(id)
			acabou = true
	if acabou:
		_sync_mates()                              # quem andou na entrada fica no lugar certo (a equipe pode ter mudado)
	if _minha_ent > 0:
		if agora - _minha_ent > 15000:
			_minha_ent = 0
		elif lobby.livre():
			_minha_ent = 0
			lobby.play_entrada()

# ---------------- cartão do jogador ----------------
static func rank_name(pts: int) -> String:
	if pts < 100:
		return "Bronze"
	if pts < 300:
		return "Prata"
	if pts < 700:
		return "Ouro"
	if pts < 1500:
		return "Platina"
	if pts < 3000:
		return "Diamante"
	return "Mestre"

func open_card(id: String, near: Control = null) -> void:
	close_card()
	var c: Dictionary = soc.card(id)
	card_layer = CanvasLayer.new()
	card_layer.layer = 22
	add_child(card_layer)
	var dim := Control.new()                         # tocar fora fecha (sem escurecer a tela)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.add_child(dim)
	DZUI.hit(dim, close_card, "fechar")
	var vp: Vector2 = lobby.get_viewport().get_visible_rect().size
	var w := 460.0
	var h := 400.0
	var at := Vector2((vp.x - w) * 0.5, (vp.y - h) * 0.5)
	if near and is_instance_valid(near):
		# em cima da placa do parceiro
		at = Vector2(clampf(near.position.x + near.size.x * 0.5 - w * 0.5, 12, vp.x - w - 12), clampf(near.position.y - h - 12, 70, vp.y - h - 12))
	var box := Panel.new()
	box.position = at
	box.size = Vector2(w, h)
	box.add_theme_stylebox_override("panel", TEMA.caixa_janela(false, {"margens": [0, 0]}))
	dim.add_child(box)
	box.scale = Vector2(0.92, 0.92)
	box.pivot_offset = Vector2(w * 0.5, h)
	box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var av := Panel.new()
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.position = Vector2(20, 20)
	av.size = Vector2(76, 76)
	av.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0], "margens": [0, 0],
		"cor_borda": Color(TEMA.METAL_CLARO, 0.55), "cantoneira": 10.0, "cantoneira_larg": 2.0, "cantoneira_dist": 3.0,
		"cor_cantoneira": TEMA.VERDE_CLARO, "cantoneiras": 5}))
	box.add_child(av)
	var pic := TextureRect.new()                      # foto de perfil escolhida pelo jogador
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = Vector2(3, 3)
	pic.size = Vector2(70, 70)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(c.get("pic", 0)), 0, 7))
	av.add_child(pic)
	var rk := TextureRect.new()                    # patente
	rk.texture = RANKS.icon(int(c.get("lvl", 1)))
	rk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rk.position = Vector2(-14, 40)
	rk.size = Vector2(46, 46)
	rk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(rk)
	var nm := DZUI.label(box, String(c.get("n", id)), Vector2(112, 14), 28, TEMA.TEXTO, true)
	nm.add_theme_font_override("font", TEMA.fonte_titulo())
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size = Vector2(w - 112 - 66, 40)
	var idl := DZUI.label(box, "ID " + id, Vector2(114, 54), TEMA.FS_LEGENDA, TEMA.TEXTO_2)
	idl.add_theme_font_override("font", TEMA.fonte_corpo(500))
	var on: bool = id == soc.me or bool(soc.online.get(id, false))
	var st := DZUI.label(box, ("Dono da equipe  ·  " if id == soc.leader() and soc.in_team() else "") + ("Online" if on else "Offline"), Vector2(114, 75), TEMA.FS_LEGENDA, TEMA.VERDE_CLARO if on else TEMA.TEXTO_2)
	st.add_theme_font_override("font", TEMA.fonte_corpo(700))
	st.size = Vector2(320, 20)
	var bio := String(c.get("bio", ""))
	if bio != "":
		var bl := DZUI.label(box, "\"" + bio + "\"", Vector2(114, 95), TEMA.FS_LEGENDA, TEMA.TEXTO_2)
		bl.add_theme_font_override("font", TEMA.fonte_corpo(400))
		bl.clip_text = true
		bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bl.size = Vector2(w - 134, 20)
	var x := Panel.new()
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.position = Vector2(w - 60, 12)
	x.size = Vector2(48, 48)
	box.add_child(x)
	DZUI.icon(x, "close", Vector2(14, 14), 20, TEMA.TEXTO)
	TEMA.estados_hit(DZUI.hit(x, close_card, "fechar"), x, TEMA.caixa_botao("icone", "normal", {"margens": [0, 0]}),
		TEMA.caixa_botao("icone", "pressed", {"margens": [0, 0]}))
	# números da conta
	var kills := int(c.get("kills", 0))
	var m := int(c.get("matches", 0))
	var wins := int(c.get("wins", 0))
	var deaths := maxi(1, m - wins)
	var stats := [["Patente", load("res://scripts/ranks.gd").title(int(c.get("lvl", 1)))], ["Partidas", str(m)], ["Vitórias", str(wins)],
		["Abates", str(kills)], ["Abates/Morte", "%.2f" % (float(kills) / float(deaths))], ["Taxa de vitória", "%d%%" % (int(100.0 * wins / m) if m > 0 else 0)]]
	for i in stats.size():
		var cell := Panel.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.position = Vector2(20 + (i % 3) * 142, 120 + (i / 3) * 86)
		cell.size = Vector2(134, 76)
		cell.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [8, 0, 8, 0], "margens": [0, 0],
			"cor_borda": Color(TEMA.METAL, 0.28), "faixa_lado": SIDE_LEFT, "faixa": 2.0, "cor_faixa": Color(TEMA.OLIVA, 0.9)}))
		box.add_child(cell)
		var v := DZUI.label(cell, stats[i][1], Vector2(11, 6 if i > 0 else 10), 26 if i > 0 else 21, TEMA.TEXTO, true)
		v.add_theme_font_override("font", TEMA.fonte_titulo())
		v.clip_text = true
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.size = Vector2(118, 36)
		if i == 0:                                   # nome da patente: diminui a letra até caber
			var fs := 21
			while fs > 12 and TEMA.fonte_titulo().get_string_size(String(stats[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 116.0:
				fs -= 1
			v.add_theme_font_size_override("font_size", fs)
		var sl := DZUI.label(cell, stats[i][0], Vector2(12, 46), 14, TEMA.TEXTO_2)
		sl.add_theme_font_override("font", TEMA.fonte_corpo(600))
		DZUI.cabe(sl, 116, 0.93)
	# botões (só ícones)
	var bx := 20.0
	if id != soc.me and not soc.is_friend(id):
		_cbtn(box, Vector2(bx, h - 82), "user_add", YEL, func():
			soc.add_friend(id)
			close_card(), "confirmar")
		bx += 76.0
	if soc.is_leader() and id != soc.me and soc.members().has(id):
		_cbtn(box, Vector2(bx, h - 82), "kick", RED, func():
			soc.kick(id)
			close_card(), "fechar")
		bx += 76.0
	if id == soc.me:
		# meu cartão: trocar a foto e copiar o ID
		_cbtn(box, Vector2(bx, h - 82), "swap", YEL, func():
			close_card()
			lobby._pick_pic(), "abrir")
		bx += 76.0
		_cbtn(box, Vector2(bx, h - 82), "copy", Color(1, 1, 1, 0.14), func(): DisplayServer.clipboard_set(id), "confirmar")
		bx += 76.0
	if id == soc.me and soc.in_team():
		_cbtn(box, Vector2(bx, h - 82), "back", RED, func():
			soc.leave_team()
			close_card(), "fechar")

## botão redondo antigo do cartão, agora chanfrado do visual novo: adicionar amigo em verde, expulsar e sair da equipe
## em vermelho, trocar foto e copiar ID neutros (a cor de antes diz qual é)
func _cbtn(parent: Control, pos: Vector2, icon: String, col: Color, cb: Callable, som := "toque") -> void:
	var tipo := "perigo" if col == RED else ("verde" if icon == "user_add" else "secundario")
	var b := Panel.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.position = pos
	b.size = Vector2(62, 62)
	parent.add_child(b)
	DZUI.icon(b, icon, Vector2(15, 15), 32, TEMA.VERMELHO_CLARO if tipo == "perigo" else TEMA.TEXTO)
	TEMA.estados_hit(DZUI.hit(b, cb, som), b, TEMA.caixa_botao(tipo, "normal", {"margens": [0, 0]}),
		TEMA.caixa_botao(tipo, "pressed", {"margens": [0, 0]}))

func close_card() -> void:
	if card_layer and is_instance_valid(card_layer):
		card_layer.queue_free()
	card_layer = null

# ---------------- caixa de mensagens ----------------
## MENSAGENS (envelope do saguão): a tela cheia das cartinhas da equipe com os convites de equipe e os avisos do jogo
## em cima (presentes_screen.gd no modo "cartas"; aceitar, recusar e o OK do aviso ficam nela)
func open_mail() -> void:
	if not is_instance_valid(lobby) or is_instance_valid(_mail_tela):
		return
	var ps: CanvasLayer = load("res://scripts/presentes_screen.gd").new()
	ps.modo = "cartas"
	ps.lobby = lobby
	ps.ao_fechar = func(): _mail_tela = null
	_mail_tela = ps
	lobby.add_child(ps)

## chegou cartinha da equipe (conta.gd correio_novo): a tela MENSAGENS aberta mostra na hora
func cartas_mudaram() -> void:
	if is_instance_valid(_mail_tela):
		_mail_tela.recarregar()

# ---------------- amigos ----------------
func open_friends() -> void:
	var m := DZUI.modal(lobby, "AMIGOS")
	var list: VBoxContainer = m.list
	# adicionar pelo ID
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	list.add_child(top)
	var me := Label.new()
	me.text = "Seu ID: " + soc.me
	me.add_theme_color_override("font_color", YEL)
	me.custom_minimum_size = Vector2(190, 0)
	top.add_child(me)
	var le := LineEdit.new()
	le.placeholder_text = "ID do amigo (DZ-...)"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.max_length = 12
	top.add_child(le)
	var add := Button.new()
	add.icon = load("res://assets/icons/user_add.svg")
	add.expand_icon = true
	add.custom_minimum_size = Vector2(52, 44)
	add.focus_mode = Control.FOCUS_NONE
	DZUI.com_som(add, "confirmar")
	add.pressed.connect(func():
		soc.add_friend(le.text)
		le.text = "")
	top.add_child(add)
	_fr_list = VBoxContainer.new()
	_fr_list.add_theme_constant_override("separation", 8)
	list.add_child(_fr_list)
	_fill_friends()

func _fill_friends() -> void:
	for c in _fr_list.get_children():
		c.queue_free()
	var ids: Array = soc.friends().keys()
	if ids.is_empty():
		DZUI.row(_fr_list, "Você ainda não tem amigos. Mande seu ID ou adicione pelo ID deles.", "")
		return
	# online primeiro, depois por nome
	ids.sort_custom(func(a, b):
		var oa: bool = soc.online.get(a, false)
		var ob: bool = soc.online.get(b, false)
		if oa != ob:
			return oa
		return String(soc.card(a).get("n", a)).naturalnocasecmp_to(String(soc.card(b).get("n", b))) < 0)
	for id in ids:
		var fid: String = id
		var c: Dictionary = soc.card(fid)
		var on: bool = soc.online.get(fid, false)
		var p := Panel.new()
		p.custom_minimum_size = Vector2(0, 62)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.07 if on else 0.03)
		sb.set_corner_radius_all(8)
		p.add_theme_stylebox_override("panel", sb)
		_fr_list.add_child(p)
		var av := DZUI.panel(p, Vector2(10, 7), Vector2(48, 48), Color(0.13, 0.17, 0.22), 24, YEL if on else Color(0.4, 0.4, 0.4))
		DZUI.icon(av, "user", Vector2(9, 9), 30, Color(0.85, 0.9, 0.95) if on else Color(0.5, 0.5, 0.5))
		DZUI.panel(av, Vector2(36, 36), Vector2(14, 14), GREEN if on else Color(0.45, 0.45, 0.45), 7, Color(0.06, 0.09, 0.12))
		var nl := DZUI.label(p, String(c.get("n", fid)), Vector2(70, 8), 18, Color.WHITE if on else Color(0.65, 0.65, 0.65), false, true)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.size = Vector2(300, 24)
		DZUI.label(p, (RANKS.title(int(c.get("lvl", 1))) + "  ·  ") + ("Online" if on else "Offline"), Vector2(70, 34), 13, GREEN if on else Color(0.55, 0.55, 0.55))
		var hit := Control.new()
		hit.position = Vector2(0, 0)
		hit.size = Vector2(360, 62)
		p.add_child(hit)
		DZUI.hit(hit, func(): open_card(fid), "abrir")
		var in_my: bool = soc.members().has(fid)
		if on and soc.is_leader() and not in_my and soc.members().size() < soc.MAX_TEAM:
			var b := DZUI.panel(p, Vector2(0, 8), Vector2(46, 46), YEL, 23, Color(1, 1, 1, 0.3))
			b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			b.position = Vector2(-60, 8)
			DZUI.icon(b, "team", Vector2(8, 8), 30, Color("14110a"))
			DZUI.hit(b, func():
				soc.invite(fid)
				b.modulate.a = 0.35, "confirmar")
		elif in_my:
			var l2 := DZUI.label(p, "NA EQUIPE", Vector2(0, 20), 14, YEL, true)
			l2.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			l2.position = Vector2(-110, 20)

# ---------------- convite no alto da tela (convite_aviso.gd) ----------------
## chegou convite de equipe ou pedido de amizade (cartão com ACEITAR/RECUSAR) ou a resposta de um convite que mandei
func _toast(e: Dictionary) -> void:
	var nome := str(e.get("n", e.get("from", "")))
	match String(e.get("k", "")):
		"ti", "fr":
			_aviso().mostrar(e, soc)
		"tj":                       # aceitou meu convite e entrou na equipe
			_aviso().aviso(Game.t("%s entrou na equipe") % nome, GREEN, "team")
		"tok":                      # o dono confirmou: estou na equipe dele
			_aviso().aviso(Game.t("Você entrou na equipe de %s") % nome, GREEN, "team")
			if bool(e.get("convite", false)) and ENT.equipada() != "":
				_minha_ent = Time.get_ticks_msec()   # aceitei o convite: chego com a minha entrada
		"td":                       # recusou meu convite (ou só aceita convite de amigos)
			if String(e.get("why", "")) == "amigos":
				_aviso().aviso(Game.t("%s só aceita convites de amigos") % nome, RED, "close")
			else:
				_aviso().aviso(Game.t("%s recusou o convite") % nome, RED, "close")

func _aviso() -> AVISO:
	if aviso == null or not is_instance_valid(aviso):
		aviso = AVISO.new()
		aviso.name = "ConviteAviso"
		aviso.on_aceitar = func(ev: Dictionary): _aceitar(ev)
		aviso.on_recusar = func(ev: Dictionary): soc.refuse(ev)
		add_child(aviso)
	return aviso

## ACEITAR no cartão: entra na equipe (ou vira amigo) e confirma no alto da tela
func _aceitar(ev: Dictionary) -> void:
	var nome := str(ev.get("n", ev.get("from", "")))
	var amizade := String(ev.get("k", "")) == "fr"
	soc.accept(ev)
	if is_instance_valid(aviso):
		if amizade:
			aviso.aviso(Game.t("%s agora é seu amigo") % nome, GREEN, "user_add")
		else:
			# a confirmação ("Você entrou na equipe de ...") vem quando o dono responder (social.gd)
			aviso.aviso(Game.t("Entrando na equipe de %s...") % nome, YEL, "team")
