## HUD de combate (botões só com ícones, como nos battle royales):
##  - mira no centro (abre com a imprecisão do tiro) e marcador de acerto (vermelho = derrubou);
##  - atirar (direita, grande; arrastar em cima dele gira a câmera) e outro atirar à esquerda (sem arma
##    viram soco); mirar; recarregar; granada (cada toque passa para o próximo tipo e depois volta para a
##    arma); porta perto: abrir/fechar;
##  - embaixo: mochila, as 3 armas (foto, balas no pente / na mochila; tocar = sacar ou guardar), cura
##    (abre as curas que você tem) e a vida (energia em amarelo); capacete e colete com o nível;
##  - à direita do meio: o que está no chão perto (foto, nome e quantidade; tocar = pegar);
##  - mochila aberta: o chão de um lado e a mochila do outro (equipamento, armas, munição e itens,
##    com o espaço ocupado); tocar num item da mochila mostra o botão de soltar;
##  - no alto: vivos e abates; luneta (2x a 8x) mirando: retículo de cada uma na lente e a volta da luneta (o mundo
##    continua aparecendo em volta, sem tela preta); dano: bordas vermelhas; atordoado: tela branca.
extends Control

const DZItems = preload("res://scripts/items.gd")
const TIROS = preload("res://scripts/tiros.gd")
const YEL := Color(1.0, 0.79, 0.2)
var player
var gun
var hud
var b_fire: Button
var b_fire2: Button
var b_aim: Button
var b_reload: Button
var sel_heal: Dictionary         # seletor de cura (esquerda das armas): quadrado com o item escolhido + setinha
var sel_throw: Dictionary        # seletor de granada (direita das armas)
const SEL_W := 72.0
var b_bag: Button
var b_door: Button               # abrir/fechar a porta perto
var b_portal: Button             # treino: passar pela porta para o outro lugar
var _feed: Array = []            # Vila online: abates (nome, você abateu?, hora)
var b_arsenal: Button            # treino: abrir a lojinha (Arsenal) perto do balcão
var b_revive: Button             # perto de parceiro caído: segurar para reanimar
var b_levantar: Button           # caído com adrenalina na mochila: levanta sozinho (o mesmo tempo de reanimar)
var b_emote: Button              # segurar: abre a roda de emotes
var b_cancel: Button             # X: cancelar o tiro da sniper ou da escopeta
var use_ring: Control            # usando item (kit, bebida, galão): círculo enchendo; tocar no X do meio cancela
var _x_tex: Texture2D
var b_swap: Button               # botão extra de alternar arma (configurações: Ativado)
var b_ping: Button               # marcar / mensagens táticas
var b_vping: Button              # o mesmo marcar dentro do veículo (o de sempre fica no lugar do sair do veículo)
var b_eagle: Button              # águia: reconhecimento (mostra a recarga)
var b_pager: Button              # pager da Central de Suprimentos (pager.gd)
var pager                        # pager.gd (null no treino)
var b_cart: Button               # Contra Squad: abre a loja (contra_shop.gd)
var _eagle_lb: Label
var pwheel: Control
var _ping_t := -1
var _auto_ads := false           # a mira foi aberta pelo botão de atirar (fecha ao soltar)
var _wait_fire := false          # "focar e atirar": espera a mira abrir para atirar
var _snipe := false              # sniper ou escopeta focando (o tiro sai ao soltar)
var _snipe_cancel := false
var _wait_t := 0.0
const ADS_OPEN := 0.3
var wheel: Control
var _wheel_finger := -2
var ars_panel: Panel
var ars_close: Button
var ars_tabs: HBoxContainer
var ars_grid: GridContainer
var ars_scroll: ScrollContainer
var ars_cat := "rifle"
const ARS_TABS := [["rifle", "rifle_assault_west"], ["smg", "smg_full_west"], ["shotgun", "shotgun_pump_east"], ["sniper", "sniper_rifle_east"], ["pistol", "pistol_full_west"], ["item", "socorros"]]
var slots: Array = []
var slot_lbl: Array = []
var slot_img: Array = []
var slot_sb: Array = []
var _slot_st := [[null, Vector4i(-1, 0, 0, 0), null, "", -1], [null, Vector4i(-1, 0, 0, 0), null, "", -1], [null, Vector4i(-1, 0, 0, 0), null, "", -1]]     # o que cada quadro de arma mostra agora: [arma, (tem arma, pente, reserva, infinita), aceso, língua, nomes de jogadores conhecidos (a tradução deixa nome de jogador como está)]
var pick_box: VBoxContainer
var bag_panel: Control
var _pick_t := 0.0
var _pick_key := ""
var _bag_key := ""
var _hit_t := 0.0
var _hit_kill := false
var _hurt := 0.0
# camadas do desenho, filhas logo depois deste HUD (por cima do que ele desenha e por baixo de todos os botões):
# 0 fundo da bússola, 1 bússola/placar do Contra, 2 moedas/vivos/abates/zona/abates da Vila, 3 vida/colete/capacete,
# 4 dano/adrenalina/de onde vieram os tiros. Cada uma só é refeita quando o que ela mostra muda (a mira continua
# aqui, refeita todo quadro)
var _ly: Array[Control] = []
var _ly_k: Array = [[], [], [], [], []]
var _cv: CanvasItem = self          # onde as funções de desenho das camadas desenham (a camada da vez)
var _now_ms := 0                    # hora do desenho deste quadro (a mesma na conferência e no desenho das camadas)
var _now_f := -1
var font: Font
var _icons := {}
var _sil: ShaderMaterial
var _sil_warm: TextureRect         # 2 px transparente com a silhueta no 1º segundo (o shader fica pronto antes da 1ª arma)
var _scope_fx: ColorRect          # volta da luneta (assets/ui/luneta_volta.gdshader)
var _scope_mat: ShaderMaterial
var _scope_warm := 1.0            # segundos com o shader da volta da luneta desenhado (2 px) para já ficar pronto
var _scope_q := -1                 # qual volta está no material: 0 = leve (gráfico Baixo), 1 = com desfoque
var _scope_vm: TextureRect        # a arma com a luneta montada (quadro 3D de gun.gd), com o furo da lente
var _scope_vm_mat: ShaderMaterial
## volta da luneta: leve (sem copiar a tela) no gráfico Baixo; com o mundo desfocado no Médio e no Alto
const SCOPE_FX := ["res://assets/ui/luneta_volta_leve.gdshader", "res://assets/ui/luneta_volta.gdshader"]
var _fist := false
var _door_open := false
var _tex := {}
var _coin: Texture2D
const SLOT_W := [150.0, 150.0, 110.0]
const SLOT_X := [-213.0, -55.0, 103.0]

func _icon(key: String) -> Texture2D:
	if not _icons.has(key):
		var path := "res://assets/icons/loot/%s.png" % key.replace(":", "_")
		_icons[key] = load(path) if ResourceLoader.exists(path) else null
	return _icons[key]

func setup(p, h) -> void:
	player = p
	gun = p.gun
	hud = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = Game.font_body if Game.font_body else ThemeDB.fallback_font
	# armas nos lugares de baixo: silhueta branca (lê bem em qualquer fundo)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() { COLOR = vec4(1.0, 1.0, 1.0, texture(TEXTURE, UV).a * 0.92); }"
	_sil = ShaderMaterial.new()
	_sil.shader = sh
	# volta da luneta (2x ou mais): fora da ocular o mundo desfocado, na borda da lente a sombra; por cima do 3D e
	# por baixo do HUD. No começo fica 2 px na tela (transparente) para o shader ficar pronto antes da primeira mira.
	var sl := CanvasLayer.new()
	sl.layer = -1
	add_child(sl)
	_scope_fx = ColorRect.new()
	_scope_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_mat = ShaderMaterial.new()
	_scope_shader()
	_scope_mat.set_shader_parameter("forca", 0.0)
	_scope_fx.material = _scope_mat
	_scope_fx.size = Vector2(2, 2)
	sl.add_child(_scope_fx)
	# por cima do desfoque: a arma com a luneta montada (nítida), com o furo redondo na lente
	_scope_vm = TextureRect.new()
	_scope_vm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_vm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scope_vm.stretch_mode = TextureRect.STRETCH_SCALE
	_scope_vm_mat = ShaderMaterial.new()
	_scope_vm_mat.shader = load("res://assets/ui/luneta_quadro.gdshader")
	_scope_vm.material = _scope_vm_mat
	# 1º segundo: 2 px transparentes, como a volta (_scope_fx), para o shader do quadro da luneta e o da silhueta das
	# armas já estarem prontos antes da 1ª mira com luneta e da 1ª arma pegada
	var vazia := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	_scope_vm.texture = vazia
	_scope_vm.size = Vector2(2, 2)
	_scope_vm_mat.set_shader_parameter("forca", 0.0)
	_scope_vm.visible = true
	_sil_warm = TextureRect.new()
	_sil_warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sil_warm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sil_warm.texture = vazia
	_sil_warm.material = _sil
	_sil_warm.size = Vector2(2, 2)
	sl.add_child(_sil_warm)
	sl.add_child(_scope_vm)
	# camadas do desenho (antes de todos os botões: a ordem na tela fica a mesma de quando tudo era desenhado aqui)
	for i in 5:
		var ly := Control.new()
		ly.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ly)
		ly.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ly.draw.connect(_draw_layer.bind(i))
		_ly.append(ly)
	# direita: atirar, mirar, recarregar, granada
	b_fire = hud._ibtn(self, "fire", 116.0)
	hud._corner(b_fire, 1, 1, Vector2(-268, -388))
	hud.lay(b_fire, "fire")
	hud.tb(b_fire, {"down": _fire_on, "up": _fire_off, "look": true})
	b_aim = hud._ibtn(self, "aim", 76.0)
	hud._corner(b_aim, 1, 1, Vector2(-118, -338))
	hud.lay(b_aim, "aim")
	hud.tb(b_aim, {"down": _toggle_ads})
	b_reload = hud._ibtn(self, "reload", 66.0)
	hud._corner(b_reload, 1, 1, Vector2(-373, -283))
	hud.lay(b_reload, "reload")
	hud.tb(b_reload, {"down": func(): gun.reload()})
	# esquerda: outro atirar (em cima do analógico)
	b_fire2 = hud._ibtn(self, "fire2", 84.0)
	hud._corner(b_fire2, 0, 1, Vector2(336, -470))      # à direita da lista da equipe e do chat de abates
	hud.lay(b_fire2, "fire2")
	# auxiliar: só atira; arrastar o dedo em cima dele gira a mira igual ao botão de atirar
	hud.tb(b_fire2, {"down": func(): gun.press(true), "up": func(): gun.press(false), "look": true})
	# X para cancelar o tiro da sniper ou da escopeta (aparece enquanto segura o botão de atirar no modo focar)
	b_cancel = hud._ibtn(self, "close", 70.0)
	hud._corner(b_cancel, 1, 1, Vector2(-245, -470))      # grudado em cima do botão de atirar
	hud.lay(b_cancel, "fire", true)
	hud.tb(b_cancel, {"down": _cancel_snipe})
	b_cancel.visible = false
	# porta perto: abrir/fechar (o ícone mostra o que o toque faz)
	b_door = hud._ibtn(self, "door_open", 64.0)
	hud._corner(b_door, 1, 0.5, Vector2(-365, -67))      # coluna de ações (à direita da lista do chão)
	hud.lay(b_door, "door")
	hud.tb(b_door, {"down": _door_pressed})
	b_door.visible = false
	b_portal = hud._ibtn(self, "portal", 74.0)
	hud._corner(b_portal, 1, 0.5, Vector2(-610, -310))    # fileira em cima da lista do chão
	hud.lay(b_portal, "portal")
	hud.tb(b_portal, {"down": _portal_pressed})
	b_portal.visible = false
	b_emote = hud._ibtn(self, "emote", 60.0)
	hud._corner(b_emote, 0, 1, Vector2(348, -552))      # em cima do atirar pequeno da esquerda
	hud.lay(b_emote, "emote")
	hud.tb(b_emote, {"down": _open_wheel})
	wheel = load("res://scripts/emote_wheel.gd").new()
	add_child(wheel)
	wheel.on_pick = func(id: String): player.play_emote(id)
	b_revive = hud._ibtn(self, "revive", 66.0)
	hud._corner(b_revive, 1, 0.5, Vector2(-366, 4))
	hud.lay(b_revive, "revive")
	hud.tb(b_revive, {"down": func(): _mn_call("start_revive"), "up": func(): _mn_call("stop_revive")})
	b_revive.visible = false
	b_levantar = hud._ibtn(self, "levantar", 90.0)
	hud._corner(b_levantar, 1, 1, Vector2(-128, -258))      # no lugar livre perto do polegar (sem atirar/mirar caído)
	hud.lay(b_levantar, "levantar")
	hud.tb(b_levantar, {"down": func(): player.use_item("adrenalina")})
	var lv := _label(b_levantar, 15)
	lv.text = "LEVANTAR"
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.position = Vector2(-30, 92)
	lv.size = Vector2(150, 22)
	b_levantar.visible = false
	b_arsenal = hud._ibtn(self, "arsenal", 74.0)
	hud._corner(b_arsenal, 1, 0.5, Vector2(-610, -310))
	hud.lay(b_arsenal, "portal", true)
	hud.tb(b_arsenal, {"down": func(): _open_arsenal(not ars_panel.visible)})
	b_arsenal.visible = false
	_build_arsenal()
	var mn: Node = player.get_parent()
	if mn and mn.get("net"):
		mn.net.on_killed = func(nm: String, mine: bool): _feed.append([nm, mine, Time.get_ticks_msec()])
	for k in ["door_open", "door_close", "fire", "fire2", "fist"]:
		_tex[k] = hud.ico_tex(k)
	# embaixo: mochila, armas, cura
	b_bag = hud._ibtn(self, "bag", 60.0)
	hud._corner(b_bag, 0.5, 1, Vector2(SLOT_X[0] - 8.0 - SEL_W - 10.0 - 60.0, -94))
	hud.lay(b_bag, "bag")
	hud.tb(b_bag, {"down": func(): _open_bag(not bag_panel.is_open())})
	sel_heal = _sel_build(SLOT_X[0] - 8.0 - SEL_W, ["heal", "boost"], "heal")
	sel_throw = _sel_build(SLOT_X[2] + SLOT_W[2] + 8.0, ["throw", "shield"], "throw")
	for i in 3:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(SLOT_W[i], 64)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.09, 0.11, 0.5)
		sb.border_color = Color(1, 1, 1, 0.3)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		hud._corner(b, 0.5, 1, Vector2(SLOT_X[i], -96))
		hud.lay(b, "slots", true)
		var img := TextureRect.new()
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.position = Vector2(8, 0)
		img.size = b.size - Vector2(16, 18)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.material = _sil
		b.add_child(img)
		var lb := _label(b, 15)
		lb.position = Vector2(8, b.size.y - 23)
		lb.size = Vector2(b.size.x - 16, 20)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(b)
		var idx := i
		hud.tb(b, {"down": func(): _slot_tap(idx)})
		slots.append(b)
		slot_img.append(img)
		slot_lbl.append(lb)
		slot_sb.append(sb)
	# marcar / comunicação tática: tocar marca onde a mira aponta; segurar abre a roda de mensagens
	b_ping = hud._ibtn(self, "pin", 64.0)
	hud._corner(b_ping, 1, 0, Vector2(-290, 78))      # embaixo das configurações, ao lado do minimapa
	hud.lay(b_ping, "ping")
	hud.tb(b_ping, {"down": _ping_down, "up": _ping_up})
	b_ping.visible = false
	# dentro do veículo: o mesmo marcar (tocar marca, segurar abre a roda), no lugar do entrar no veículo (que só aparece
	# a pé), um pouco mais para cima e menor, entre o sair e o trocar de banco sem encostar neles nem na lista do chão
	b_vping = hud._ibtn(self, "pin", 60.0)
	hud._corner(b_vping, 1, 0.5, Vector2(-365, -233))
	hud.lay(b_vping, "car", true)
	hud.tb(b_vping, {"down": _ping_down, "up": _ping_up})
	b_vping.visible = false
	# águia de reconhecimento: embaixo do botão de marcar; na recarga fica apagado com os segundos
	b_eagle = hud._ibtn(self, "eagle", 64.0)
	hud._corner(b_eagle, 1, 0, Vector2(-290, 152))
	hud.lay(b_eagle, "eagle")
	hud.tb(b_eagle, {"down": func():
		var pt = player.get_parent().get("pet")
		if pt:
			pt.recon()})
	_eagle_lb = _label(b_eagle, 22)
	_eagle_lb.position = Vector2(0, 0)
	_eagle_lb.size = b_eagle.size
	_eagle_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_eagle_lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_eagle_lb.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_eagle_lb.add_theme_constant_override("outline_size", 6)
	b_eagle.visible = false
	# pager: embaixo da águia; abre a Central de Suprimentos (airdrop e veículo)
	var sup = player.get_parent().get("supply")
	b_pager = hud._ibtn(self, "pager", 64.0)
	hud._corner(b_pager, 1, 0, Vector2(-290, 226))
	hud.lay(b_pager, "pager")
	hud.tb(b_pager, {"down": func(): pager.toggle()})
	b_pager.visible = false
	# Contra Squad: carrinho da loja no mesmo lugar (sem pager nesse modo)
	# Battle Royale: o mesmo carrinho abre a lojinha do mapa quando está perto dela (map_shops.gd)
	var is_cs: bool = player.get_parent().get("cs") == true
	b_cart = hud._ibtn(self, "cart", 64.0)
	if is_cs:
		hud._corner(b_cart, 1, 0, Vector2(-290, 226))
	else:
		hud._corner(b_cart, 1, 0.5, Vector2(-365, -288))   # topo da coluna de ações
	hud.lay(b_cart, "cart")
	hud.tb(b_cart, {"down": func():
		var ct = player.get_parent().get("contra")
		if ct and ct.shop:
			ct.shop.toggle()
			return
		var ms = player.get_parent().get("shops")
		if ms:
			ms.toggle()})
	b_cart.visible = false
	if sup:
		pager = load("res://scripts/pager.gd").new()
		add_child(pager)
		pager.setup(player, sup, hud, self)
	pwheel = load("res://scripts/ping_wheel.gd").new()
	add_child(pwheel)
	pwheel.on_pick = func(t: String):
		var pg = player.get_parent().get("pings")
		if pg:
			pg.wheel_pick(t)
	# troca de arma no modo Automático: um botão passa para a próxima arma (em cima das armas)
	b_swap = hud._ibtn(self, "weapon_swap", 64.0)
	hud._corner(b_swap, 0.5, 1, Vector2(-32, -172))
	hud.lay(b_swap, "swap")
	hud.tb(b_swap, {"down": next_weapon})
	b_swap.visible = false
	# o que está no chão perto (à direita do meio)
	pick_box = VBoxContainer.new()
	pick_box.add_theme_constant_override("separation", 6)
	pick_box.size = Vector2(268, 290)
	hud._corner(pick_box, 1, 0.5, Vector2(-643, -230))
	hud.lay(pick_box, "loot")
	pick_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pick_box)
	# usando item (bandagem, kits, energético, analgésico, galão): o círculo vai enchendo com um X no meio; tocar
	# nele cancela. Arrastar em cima gira a câmera e não cancela (antes da mochila: ela fica por cima)
	use_ring = Control.new()
	use_ring.size = Vector2(96, 96)
	use_ring.set_meta("round", true)
	hud._corner(use_ring, 0.5, 0.5, Vector2(-48, 77))
	use_ring.draw.connect(_draw_use)
	add_child(use_ring)
	hud.tb(use_ring, {"tap": _use_cancel, "look": true, "cam": true})
	use_ring.visible = false
	_x_tex = load("res://assets/icons/hud/close.svg")
	_build_bag()
	gun.hit_cb = _on_hit
	gun.kill_cb = _on_snipe_kill
	player.hurt_cb = _on_hurt

# ---------------- Arsenal (treino) ----------------
func _build_arsenal() -> void:
	ars_panel = Panel.new()
	ars_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ars_panel.add_theme_stylebox_override("panel", _box(Color(0.04, 0.05, 0.07, 0.93), Color(YEL.r, YEL.g, YEL.b, 0.45), 14))
	ars_panel.size = Vector2(880, 580)
	hud._corner(ars_panel, 0.5, 0.5, Vector2(-440, -300))
	ars_panel.visible = false
	add_child(ars_panel)
	var t := _label(ars_panel, 26)
	t.text = "ARSENAL"
	t.add_theme_font_override("font", Game.font_title)
	t.add_theme_color_override("font_color", YEL)
	t.position = Vector2(22, 12)
	ars_close = hud._ibtn(ars_panel, "close", 44.0)
	ars_close.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ars_close.position = Vector2(822, 10)
	ars_tabs = HBoxContainer.new()
	ars_tabs.add_theme_constant_override("separation", 8)
	ars_tabs.position = Vector2(190, 8)
	ars_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ars_panel.add_child(ars_tabs)
	ars_scroll = ScrollContainer.new()
	ars_scroll.position = Vector2(14, 72)
	ars_scroll.size = Vector2(852, 494)
	ars_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ars_panel.add_child(ars_scroll)
	ars_grid = GridContainer.new()
	ars_grid.columns = 4
	ars_grid.add_theme_constant_override("h_separation", 10)
	ars_grid.add_theme_constant_override("v_separation", 10)
	ars_scroll.add_child(ars_grid)

func _open_arsenal(on: bool) -> void:
	ars_panel.visible = on
	hud.ui_block = on
	if on:
		gun.trigger = false
		_sel_open(sel_heal, false)
		_sel_open(sel_throw, false)
		_fill_arsenal()

func _fill_arsenal() -> void:
	for c in ars_tabs.get_children():
		c.queue_free()
	for c in ars_grid.get_children():
		c.queue_free()
	for tb in ARS_TABS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.custom_minimum_size = Vector2(96, 52)
		var on: bool = tb[0] == ars_cat
		var sb := _box(Color(YEL.r, YEL.g, YEL.b, 0.85) if on else Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.25), 8)
		for st in ["normal", "hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		var img := TextureRect.new()
		img.texture = _icon(tb[1])
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.position = Vector2(6, 4)
		img.size = Vector2(84, 44)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if tb[0] != "item":
			img.material = _sil
			img.modulate = Color(0.1, 0.09, 0.06) if on else Color(1, 1, 1)
		b.add_child(img)
		var cat: String = tb[0]
		b.set_meta("tap", func(): ars_cat = cat; _fill_arsenal())
		ars_tabs.add_child(b)
	var world = player.get_parent().world
	for key in world.catalog(ars_cat):
		var k: String = key
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.custom_minimum_size = Vector2(203, 112)
		var sb2 := _box(Color(0.17, 0.2, 0.22, 0.95), Color(1, 1, 1, 0.1), 8)
		var sp2 := _box(Color(0.23, 0.2, 0.12, 0.95), YEL, 8)
		for st in ["normal", "hover", "focus"]:
			card.add_theme_stylebox_override(st, sb2)
		card.set_meta("sb", sb2)
		card.set_meta("sp", sp2)
		var im := TextureRect.new()
		im.texture = _icon(k)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.position = Vector2(14, 4)
		im.size = Vector2(175, 72)
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ars_cat != "item":
			im.material = _sil
			im.modulate = Color(0.88, 0.9, 0.92)
		card.add_child(im)
		var lb := _label(card, 15)
		lb.text = DZItems.label(k)
		lb.position = Vector2(10, 82)
		lb.clip_text = true
		lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lb.size = Vector2(183, 22)
		card.set_meta("tap", func(): world.give(k))
		ars_grid.add_child(card)

## roda de emotes: abre segurando o botão; arrastar acende o emote; soltar escolhe (no meio cancela)
func _open_wheel() -> void:
	if player.dead or player.downed or player.air != DZPlayer.Air.NONE:
		return
	_wheel_finger = -1
	var p0 := Vector2.INF
	for k in hud._touch:
		if (hud._touch[k] as Dictionary).get("e", {}).get("c") == b_emote:
			_wheel_finger = k
			p0 = hud._touch[k].p0
	# a roda aparece no meio da tela, mas a escolha segue o dedo girando em volta do botão
	wheel.open(get_viewport_rect().size * 0.5, p0)

func _finger_idx(btn: Control) -> int:
	for k in hud._touch:
		if (hud._touch[k] as Dictionary).get("e", {}).get("c") == btn:
			return int(k)
	return -1

## onde o dedo apertou o botão (para a roda de marcar girar em volta dele)
func _finger_p0(btn: Control) -> Vector2:
	for k in hud._touch:
		if (hud._touch[k] as Dictionary).get("e", {}).get("c") == btn:
			return hud._touch[k].p0
	return Vector2.INF

## dedo no botão de marcar: o de sempre ou o do veículo (-1 = nenhum)
func _ping_finger() -> int:
	var k := _finger_idx(b_ping)
	return k if k >= 0 else _finger_idx(b_vping)

func _ping_p0() -> Vector2:
	var p0 := _finger_p0(b_ping)
	return p0 if p0 != Vector2.INF else _finger_p0(b_vping)

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and _tat_open():
		# computador: a roda do mouse muda a aproximação da luneta tática (meio x por clique)
		var mb := e as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var z0: float = gun.zoom_var
			gun.set_zoom_var(z0 + (0.5 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -0.5))
			_tat_detent(z0, gun.zoom_var)
			get_viewport().set_input_as_handled()
			return
	if pwheel and pwheel.visible and (e is InputEventScreenDrag or e is InputEventMouseMotion):
		# só o dedo que segura o botão de marcar gira a roda
		var pf := _ping_finger()
		if (e is InputEventScreenDrag and (pf < 0 or e.index == pf)) or (e is InputEventMouseMotion and pf < 0):
			pwheel.point(e.position)
	if wheel == null or not wheel.visible:
		return
	# só o dedo que segura o botão escolhe (o outro pode continuar andando)
	if e is InputEventScreenDrag:
		if _wheel_finger < 0 or e.index == _wheel_finger:
			wheel.point(e.position)
	elif e is InputEventMouseMotion:
		if _wheel_finger < 0:
			wheel.point(e.position)
	elif e is InputEventScreenTouch and not e.pressed:
		if _wheel_finger < 0 or e.index == _wheel_finger:
			wheel.pick(e.position)
	elif e is InputEventMouseButton and not e.pressed and _wheel_finger < 0:
		wheel.pick(e.position)

func _mn_call(f: String) -> void:
	var mn: Node = player.get_parent()
	if mn and mn.has_method(f):
		mn.call(f)

func _portal_pressed() -> void:
	var mn: Node = player.get_parent()
	if mn and mn.get("training") and mn.world.portal_near(player.global_position):
		mn.go_zone("campo" if mn.world.zone == "vila" else "vila")

func _door_pressed() -> void:
	var dr = player.doors
	if dr and dr.near_id >= 0:
		dr.toggle(dr.near_id, player.global_position)

## botão de marcar: segurou 0,25 s abre a roda; soltou antes disso é a marcação rápida
func _ping_down() -> void:
	_ping_t = Time.get_ticks_msec()

func _ping_up() -> void:
	var pg = player.get_parent().get("pings")
	if pwheel.visible:
		pwheel.pick(hud.last_up)
	elif pg and _ping_t >= 0:
		pg.quick()
	_ping_t = -1

## modo de troca de arma (configurações): 0 Manual (toca no ícone da arma), 1 Automática (botão de trocar)
## botão de alternar arma ligado nas configurações (é só um recurso a mais: os lugares das armas
## continuam funcionando sempre)
static func swap_btn_on() -> bool:
	return int(Game.settings.get("swap_btn", 1)) == 0

## toque no lugar de uma arma: no Manual escolhe essa arma; no Automático os ícones só mostram as armas
## tocar no lugar de uma arma: pega essa arma; tocar de novo na que está na mão guarda (fica sem arma)
func _slot_tap(i: int) -> void:
	gun.equip(i)

## botão de trocar: próxima arma na ordem dos lugares (pula os vazios; depois da última volta à primeira)
func next_weapon() -> void:
	var inv = player.inv
	var have := []
	for i in 3:
		if inv.slots[i] != null:
			have.append(i)
	if have.is_empty():
		return
	var cur: int = inv.hand
	var nxt: int = have[0]
	for i in have:
		if i > cur:
			nxt = i
			break
	if nxt == cur:
		return                                # só uma arma e ela já está na mão
	if gun.ads:
		gun.ads = false
	gun.equip(nxt)

## botão principal de atirar, conforme o "Modo de disparo" das configurações:
##  0 Apenas atirar: só atira (mira aberta só se o jogador abriu)
##  1 Focar atirando: abre a mira e já atira junto
##  2 Focar e atirar: abre a mira e só começa a atirar quando ela termina de abrir
## Sniper e escopeta (12) nos modos 1 e 2: segurar só foca; o tiro sai ao soltar; o X cancela. As outras (pistola
## também, que é automática) atiram sem parar enquanto segura, até acabar o pente ou soltar.
func _fire_on() -> void:
	var mode := int(Game.settings.get("fire_mode", 0))
	if mode == 0 or not gun.has_weapon():
		gun.press(true)
		return
	if player.emote != "":
		player.stop_emote()
	if gun.reloading:
		gun.press(true)                       # recarregando: não abre a mira
		return
	_auto_ads = not gun.ads
	gun.ads = true
	var W: Dictionary = DZItems.WEAPONS.get(String(player.inv.weapon().id), {})
	if String(W.get("kind", "")) in ["sniper", "shotgun"]:
		_snipe = true
		_snipe_cancel = false
		b_cancel.visible = true
		return
	if mode == 1:
		gun.press(true)
	else:
		_wait_fire = true
		_wait_t = 0.0 if _auto_ads else ADS_OPEN      # a mira já estava aberta: atira na hora

func _fire_off() -> void:
	_wait_fire = false
	if _snipe:
		_snipe = false
		b_cancel.visible = false
		var over_x := b_cancel.get_global_rect().grow(14.0).has_point(hud.last_up)
		hud._light(b_cancel, false)
		if _snipe_cancel or over_x:
			_auto_ads = false
			gun.ads = false                   # cancelou: sem tiro e a mira fecha
			return
		if gun.has_weapon():
			gun.press(true)                   # soltou: o tiro sai
			gun.press(false)
		if _auto_ads:
			_auto_ads = false
			get_tree().create_timer(0.35).timeout.connect(func():
				if not _snipe:
					gun.ads = false)
		return
	gun.press(false)
	if _auto_ads:
		_auto_ads = false
		gun.ads = false

## X: desiste do tiro da sniper ou da escopeta (a mira continua aberta até soltar)
func _cancel_snipe() -> void:
	if _snipe:
		_snipe_cancel = true
		b_cancel.visible = false
		gun.ads = false                       # cancelou com outro dedo: a mira fecha na hora

## arrastando o dedo do botão de atirar até o X (sniper ou escopeta focando): acende o X e não gira a câmera
func snipe_drag(pos: Vector2) -> bool:
	if not _snipe or not b_cancel.visible:
		return false
	var over := b_cancel.get_global_rect().grow(14.0).has_point(pos)
	hud._light(b_cancel, over)
	return over

func _toggle_ads() -> void:
	if player.emote != "":
		player.stop_emote()
	if gun.reloading and not gun.ads:
		return                                # recarregando: a mira só abre depois
	gun.ads = (not gun.ads) and gun.has_weapon()

func _on_hit(killed: bool) -> void:
	_hit_t = 0.2
	_hit_kill = killed

## sniper: derrubou alguém (ou um alvo do treino) → a distância do tiro aparece embaixo da mira por uns segundos
const KD_T := 3.2
const KD_TXT := {"abate": "ABATE", "cabeca": "ABATE NA CABEÇA", "derrubou": "DERRUBOU", "alvo": "ACERTOU", "assist": "ASSISTÊNCIA"}
var _kd := {}
var _kd_sb: StyleBoxFlat

func _on_snipe_kill(dist: float, kind: String) -> void:
	_kd = {"d": dist, "k": kind, "t": Time.get_ticks_msec() * 0.001}

func _draw_kill_dist(vs: Vector2, c: Vector2) -> void:
	var age := Time.get_ticks_msec() * 0.001 - float(_kd.t)
	if age > KD_T or age < 0.0:
		_kd = {}
		return
	var a := clampf((KD_T - age) / 0.45, 0.0, 1.0) * clampf(age / 0.06, 0.0, 1.0)
	var pop := 1.0 + 0.3 * (1.0 - smoothstep(0.0, 0.16, age))    # entra um pouco maior e assenta
	var kind := String(_kd.k)
	var top: String = Game.t(KD_TXT.get(kind, "ABATE"))
	var num := Game.t("%d m") % roundi(float(_kd.d))
	var ft: Font = Game.font_title if Game.font_title else font
	var fs1 := 16
	var fs2 := 38
	var w1 := font.get_string_size(top, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1).x
	var w2 := ft.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
	var bw := maxf(w1, w2) + 44.0
	var bh := float(fs1 + fs2) + 24.0
	if _kd_sb == null:
		_kd_sb = StyleBoxFlat.new()
		_kd_sb.set_corner_radius_all(8)
		_kd_sb.border_width_top = 3
	var accent := Color(0.95, 0.2, 0.12) if kind == "cabeca" else YEL
	_kd_sb.bg_color = Color(0.03, 0.035, 0.045, 0.62 * a)
	_kd_sb.border_color = Color(accent.r, accent.g, accent.b, a)
	draw_set_transform(Vector2(c.x, c.y + vs.y * 0.17 + bh * 0.5), 0.0, Vector2(pop, pop))
	var R := Rect2(-bw * 0.5, -bh * 0.5, bw, bh)
	draw_style_box(_kd_sb, R)
	draw_string(font, Vector2(-w1 * 0.5, R.position.y + 9.0 + fs1 * 0.8), top, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1,
		Color(accent.r, accent.g, accent.b, a))
	var bp := Vector2(-w2 * 0.5, R.end.y - 11.0)
	draw_string_outline(ft, bp, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 5, Color(0, 0, 0, 0.55 * a))
	draw_string(ft, bp, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _on_hurt(amount: float) -> void:
	_hurt = minf(1.0, _hurt + amount / 35.0)

func _label(parent: Control, sz: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _box(bg: Color, border: Color, r: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(r)
	return sb

## linha de lista (foto + nome + quantidade); "tap" = o que o toque faz
func _row(key: String, text: String, tap: Callable, w: float, sel := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size = Vector2(w, 52)
	var sb := _box(Color(0.06, 0.08, 0.1, 0.62), Color(1, 1, 1, 0.18), 8)
	var sp := _box(Color(YEL.r, YEL.g, YEL.b, 0.55), Color(1, 1, 1, 0.5), 8)
	var ss := _box(Color(0.16, 0.18, 0.2, 0.85), Color(YEL.r, YEL.g, YEL.b, 0.9), 8)
	var base := ss if sel else sb
	for st in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(st, base)
	b.set_meta("sb", base)
	b.set_meta("sp", sp)
	var img := TextureRect.new()
	img.texture = _icon(key)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(4, 2)
	img.size = Vector2(66, 48)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(img)
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", 15)
	lb.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	lb.position = Vector2(76, 14)
	lb.clip_text = true
	lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lb.size = Vector2(w - 82, 24)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lb)
	b.set_meta("tap", tap)
	return b

## botãozinho de marcação no fim da linha de um item do chão: marca só aquele item para a equipe
func _mark_btn(row: Button, id: int) -> void:
	var pg = player.get_parent().get("pings")
	if pg == null:
		return
	var on: bool = pg.is_marked(id)
	var w: float = row.custom_minimum_size.x
	for c in row.get_children():
		if c is Label:
			(c as Label).size.x = w - 82.0 - 46.0
	var m := Button.new()
	m.focus_mode = Control.FOCUS_NONE
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.size = Vector2(40, 40)
	m.position = Vector2(w - 46, 6)
	var sb := _box(YEL if on else Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.55), 20)
	for st in ["normal", "hover", "focus", "pressed"]:
		m.add_theme_stylebox_override(st, sb)
	m.icon = load("res://assets/icons/hud/pin.svg")
	m.expand_icon = true
	m.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.add_theme_color_override("icon_normal_color", Color(0.1, 0.09, 0.06) if on else Color(1, 1, 1))
	m.add_theme_constant_override("h_separation", 0)
	m.set_meta("tap", func():
		pg.toggle(id)
		_pick_key = ""
		_bag_key = "")
	row.add_child(m)

## botãozinho de soltar no fim da linha selecionada da mochila
func _drop_btn(row: Button, cb: Callable) -> void:
	var d := Button.new()
	d.focus_mode = Control.FOCUS_NONE
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.icon = load("res://assets/icons/hud/drop.svg")
	d.expand_icon = true
	d.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb := _box(Color(0.75, 0.2, 0.15, 0.85), Color(1, 1, 1, 0.6), 8)
	sb.set_content_margin_all(7)
	var sp := _box(Color(YEL.r, YEL.g, YEL.b, 0.9), Color(1, 1, 1, 0.9), 8)
	sp.set_content_margin_all(7)
	for st in ["normal", "hover", "focus"]:
		d.add_theme_stylebox_override(st, sb)
	d.set_meta("sb", sb)
	d.set_meta("sp", sp)
	d.size = Vector2(46, 44)
	d.position = Vector2(row.custom_minimum_size.x - 50, 4)
	d.set_meta("tap", cb)
	row.add_child(d)
	(row.get_child(1) as Control).size.x -= 50.0

# ---------------- seletores de cura e de granada (estilo lista que abre para cima) ----------------
## quadrado principal (mostra o item escolhido e a quantidade; tocar usa a cura / pega a granada) com a
## setinha em cima; tocar a setinha abre a coluna com todos os itens do tipo (quadrados iguais, um em
## cima do outro); escolher um fecha a coluna
func _sel_build(x: float, types: Array, icon: String) -> Dictionary:
	var S := {"types": types, "key": "", "open": false, "sig": "", "icon": icon}
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(SEL_W, 64)
	var sb := _box(Color(0.07, 0.09, 0.11, 0.5), Color(1, 1, 1, 0.3), 10)
	var sp := _box(Color(YEL.r, YEL.g, YEL.b, 0.55), Color(1, 1, 1, 0.8), 10)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.set_meta("sb", sb)
	b.set_meta("sp", sp)
	hud._corner(b, 0.5, 1, Vector2(x, -96))
	hud.lay(b, icon, true)
	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(6, 4)
	img.size = Vector2(SEL_W - 12, 42)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(img)
	var lb := _label(b, 14)
	lb.position = Vector2(4, 44)
	lb.size = Vector2(SEL_W - 8, 18)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# segundos que faltam para a granada estourar (só com o pino puxado)
	var cd := _label(b, 26)
	cd.position = Vector2(0, 8)
	cd.size = Vector2(SEL_W, 34)
	cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd.add_theme_color_override("font_color", Color(1, 0.35, 0.25))
	cd.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	cd.add_theme_constant_override("outline_size", 6)
	cd.visible = false
	add_child(b)
	var ar := Button.new()
	ar.focus_mode = Control.FOCUS_NONE
	ar.size = Vector2(SEL_W, 26)
	ar.icon = load("res://assets/icons/hud/up.svg")
	ar.expand_icon = true
	ar.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var asb := _box(Color(0.07, 0.09, 0.11, 0.5), Color(1, 1, 1, 0.3), 8)
	asb.set_content_margin_all(3)
	var asp := _box(Color(YEL.r, YEL.g, YEL.b, 0.7), Color(1, 1, 1, 0.8), 8)
	asp.set_content_margin_all(3)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		ar.add_theme_stylebox_override(st, asb)
	ar.set_meta("sb", asb)
	ar.set_meta("sp", asp)
	hud._corner(ar, 0.5, 1, Vector2(x, -96 - 6 - 26))
	hud.lay(ar, icon, true)
	add_child(ar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.visible = false
	add_child(col)
	S.main = b
	S.img = img
	S.lb = lb
	S.cd = cd
	S.arrow = ar
	S.col = col
	S.x = x
	hud.tb(b, {"down": func(): _sel_main(S)})
	hud.tb(ar, {"down": func(): _sel_open(S, not S.open)})
	return S

## a lista só muda quando entra ou sai um tipo de item da mochila (list_type varre o catálogo e cria um Array
## novo a cada chamada; quem recebe a lista só lê)
func _sel_list(S: Dictionary) -> Array:
	var ks: Array = player.inv.items.keys()
	var inv_v: bool = player.veh != null
	if not S.has("lc") or S["lk"] != ks or bool(S.get("lv", false)) != inv_v:
		S["lk"] = ks
		S["lv"] = inv_v
		# no veículo (porta aberta do helicóptero) só granadas: o escudo é montado no chão
		var tp: Array = S.types
		if inv_v and tp.has("shield"):
			tp = tp.duplicate()
			tp.erase("shield")
		S["lc"] = player.inv.list_type(tp)
	return S["lc"]

func _sel_open(S: Dictionary, on: bool) -> void:
	S.open = on and not _sel_list(S).is_empty()
	if S.open:
		var other: Dictionary = sel_throw if S == sel_heal else sel_heal
		if not other.is_empty():
			_sel_open(other, false)
		S.sig = ""
		_sel_fill(S)
	(S.col as Control).visible = S.open
	(S.arrow as Button).icon = load("res://assets/icons/hud/%s.svg" % ("down" if S.open else "up"))

## o item escolhido continua valendo enquanto tiver; acabou, passa para o primeiro que tiver
func _sel_key(S: Dictionary) -> String:
	var L := _sel_list(S)
	if S == sel_throw and gun.throw_key != "" and L.has(gun.throw_key):
		S.key = gun.throw_key
	if not L.has(S.key):
		S.key = L[0] if not L.is_empty() else ""
	return S.key

func _sel_main(S: Dictionary) -> void:
	var k := _sel_key(S)
	if k == "":
		return
	_sel_open(S, false)
	if S == sel_heal:
		player.use_item(k)
		return
	if gun.throw_key == k:
		# tocar de novo com a granada na mão: volta para a arma
		gun.throw_key = ""
		gun.equip(-1)
		for i in 3:
			if player.inv.slots[i] != null:
				gun.equip(i)
				break
	else:
		gun.equip_throw(k)

func _sel_pick(S: Dictionary, k: String) -> void:
	S.key = k
	_sel_open(S, false)
	# com outra granada na mão, troca para a escolhida
	if S == sel_throw and gun.throw_key != "" and gun.throw_key != k:
		gun.equip_throw(k)

func _sel_fill(S: Dictionary) -> void:
	var L := _sel_list(S)
	var k0 := _sel_key(S)
	var sig := str(L) + k0
	for k in L:
		sig += ",%d" % player.inv.count(k)
	if sig != S.sig:
		S.sig = sig
		var col: VBoxContainer = S.col
		for c in col.get_children():
			col.remove_child(c)
			c.queue_free()
		# o escolhido fica embaixo (perto da setinha), os outros vão subindo
		var order: Array = L.duplicate()
		order.reverse()
		for k in order:
			col.add_child(_sel_sq(S, k, player.inv.count(k), k == k0))
	var n: int = (S.col as Control).get_child_count()
	var h := n * (SEL_W + 6.0) - 6.0
	# em cima da setinha (no lugar e no tamanho que ela estiver: Editar HUD); sem espaço em cima, abre embaixo do
	# botão. A coluna fica com o mesmo tamanho do seletor (escala com o pivô no canto de cima à esquerda)
	var ar: Control = S.arrow
	var mb: Control = S.main
	var col := S.col as Control
	var sc := ar.scale.x
	var ra := ar.get_rect()
	var rm := mb.get_rect()
	var y := ra.position.y - 8.0 * sc - h * sc
	if y < 4.0:
		y = rm.end.y + 8.0 * sc
	col.pivot_offset = Vector2.ZERO
	col.scale = Vector2(sc, sc)
	col.position = Vector2(ra.position.x, y)
	col.size = Vector2(SEL_W, h)

func _sel_sq(S: Dictionary, key: String, n: int, on: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size = Vector2(SEL_W, SEL_W)
	var sb := _box(Color(0.2, 0.17, 0.08, 0.75) if on else Color(0.06, 0.08, 0.1, 0.75), Color(YEL.r, YEL.g, YEL.b, 0.95) if on else Color(1, 1, 1, 0.25), 10)
	var sp := _box(Color(YEL.r, YEL.g, YEL.b, 0.6), Color(1, 1, 1, 0.6), 10)
	for st in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.set_meta("sb", sb)
	b.set_meta("sp", sp)
	var img := TextureRect.new()
	img.texture = _icon(key)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.position = Vector2(6, 4)
	img.size = Vector2(SEL_W - 12, 48)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(img)
	var lb := _label(b, 14)
	lb.text = str(n)
	lb.position = Vector2(0, SEL_W - 21)
	lb.size = Vector2(SEL_W, 18)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var kk := key
	b.set_meta("tap", func(): _sel_pick(S, kk))
	return b

## todo quadro: mostra o item escolhido, a quantidade, a contagem da granada e esconde quando não dá
func _sel_tick(S: Dictionary, show: bool) -> void:
	var k := _sel_key(S) if show else ""
	show = show and k != ""
	(S.main as Control).visible = show
	(S.arrow as Control).visible = show
	if not show:
		if S.open:
			_sel_open(S, false)
		return
	var img: TextureRect = S.img
	img.texture = _icon(k)
	(S.lb as Label).text = str(player.inv.count(k))
	var on: bool = (S == sel_throw and gun.throw_key != "") or (S == sel_heal and player.using != "")
	hud._light(S.main, on)
	hud._light(S.arrow, S.open)
	var cd: Label = S.cd
	var cooking: bool = S == sel_throw and gun.cook_t >= 0.0
	cd.visible = cooking
	if cooking:
		cd.text = str(int(ceil(gun.NADE.FUSE - gun.cook_t)))
	img.modulate = Color(1, 1, 1, 0.35) if cooking else Color(1, 1, 1)
	if S.open:
		_sel_fill(S)

# ---------------- mochila ----------------
func _build_bag() -> void:
	bag_panel = load("res://scripts/bag_ui.gd").new()
	add_child(bag_panel)
	bag_panel.setup(self)

## abre/fecha a mochila: o jogo continua (dá para andar e girar a câmera com ela aberta)
func _open_bag(on: bool) -> void:
	if on == bag_panel.is_open():
		return
	bag_panel.open(on)
	hud.ui_block = false
	if on:
		_sel_open(sel_heal, false)
		_sel_open(sel_throw, false)
	hud.call("bag_layout", on)

func _pct(key: String, hp: float) -> int:
	return int(round(100.0 * hp / maxf(1.0, float(DZItems.ITEMS[key].hp))))

## o que está embaixo do dedo (para o HUD): botões da mochila e das listas
func hit(pos: Vector2) -> Dictionary:
	if ars_panel.visible:
		if ars_close.get_global_rect().grow(8.0).has_point(pos):
			return {"c": ars_close, "tap": func(): _open_arsenal(false)}
		var r0 := _hit_rows(ars_tabs, pos)
		if not r0.is_empty():
			return r0
		if ars_scroll.get_global_rect().has_point(pos):
			var r1 := _hit_rows(ars_grid, pos)
			if not r1.is_empty():
				return r1
		if ars_panel.get_global_rect().has_point(pos):
			return {"c": ars_panel}
	var rb: Dictionary = bag_panel.hit(pos)
	if not rb.is_empty():
		return rb
	for S in [sel_heal, sel_throw]:
		if S.open:
			var r2 := _hit_rows(S.col, pos)
			if not r2.is_empty():
				return r2
	if pick_box.visible:
		var r3 := _hit_rows(pick_box, pos)
		if not r3.is_empty():
			return r3
	var r4 := _tat_hit(pos)
	if not r4.is_empty():
		return r4
	return {}

func _hit_rows(box: Control, pos: Vector2) -> Dictionary:
	for row in box.get_children():
		var c := row as Control
		if c == null or c.is_queued_for_deletion() or not c.has_meta("tap"):
			continue
		for sub in c.get_children():
			if sub is Button and sub.has_meta("tap") and (sub as Control).get_global_rect().has_point(pos):
				return {"c": sub, "tap": sub.get_meta("tap")}
		if c.get_global_rect().has_point(pos):
			return {"c": c, "tap": c.get_meta("tap")}
	return {}

# ---------------- listas ----------------
func _refresh_pick() -> void:
	var show: bool = player.loot != null and player.air == DZPlayer.Air.NONE and not player.dead and not bag_panel.is_open()
	# itens das caixas de loot perto aparecem como os do chão (tocar = pegar da caixa); a caixa vem primeiro
	var L: Array = player.boxes.items_near(player.global_position, 2.6) if show and player.boxes else []
	if show:
		L.append_array(player.loot.nearby(player.global_position))
	L = L.slice(0, 5)
	var key := ""
	for id in L:
		key += "%d:%d," % [id, int(player.loot.items[id].n)]
	if key == _pick_key:
		return
	# linhas iguais (mesmo item, quantidade, marcação e língua) são reaproveitadas e só mudam de lugar (antes todas eram
	# refeitas); _pick_key "" = acabou de pegar/marcar: refaz tudo, como antes. A linha com um dedo em cima também é
	# refeita (a nova vem sem o amarelo de apertada, como antes)
	var old := pick_box.get_children()
	var keep := {}
	if _pick_key != "":
		for c in old:
			if not c.is_queued_for_deletion() and c.has_meta("pk") and not hud._held.has(c):
				keep[String(c.get_meta("pk"))] = c
	_pick_key = key
	var pg = player.get_parent().get("pings")
	var rows := []
	for id in L:
		var it: Dictionary = player.loot.items[id]
		var k: String = it.key
		var pk := "%d:%s:%d:%s:%s:%d" % [id, k, int(it.n), str(pg != null and pg.is_marked(id)), LG.atual, LG.nomes.size()]
		var row = keep.get(pk)
		if row == null:
			var txt := DZItems.label(k)
			if int(it.n) > 1:
				txt += "  x%d" % int(it.n)
			var iid: int = id
			row = _row(k, txt, func(): _pick(iid), 268.0)
			_mark_btn(row, iid)
			row.set_meta("pk", pk)
		else:
			keep.erase(pk)
		rows.append(row)
	# antes as velhas ficavam na lista (na fila de exclusão) até o fim do quadro e as novas entravam embaixo delas nesse
	# quadro: a velha que sai continua no lugar e no lugar de cada velha reaproveitada entra um espaço vazio do mesmo
	# tamanho, que também sai no fim do quadro; a lista fica com as mesmas medidas de antes
	var used := {}
	for r in rows:
		used[r] = true
	var order := []
	for c in old:
		if used.has(c):
			var cc := c as Control
			var sp := Control.new()
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sp.custom_minimum_size = cc.get_combined_minimum_size()
			sp.size_flags_horizontal = cc.size_flags_horizontal
			sp.size_flags_vertical = cc.size_flags_vertical
			sp.size_flags_stretch_ratio = cc.size_flags_stretch_ratio
			sp.visible = cc.visible
			pick_box.add_child(sp)
			sp.queue_free()
			order.append(sp)
		else:
			if not c.is_queued_for_deletion():
				c.queue_free()
			order.append(c)
	for r in rows:
		if (r as Node).get_parent() == null:
			pick_box.add_child(r)
		order.append(r)
	for i in order.size():
		pick_box.move_child(order[i], i)

func _pick(id: int) -> void:
	player.pick(id)
	_pick_key = ""
	_pick_t = 0.0

func _use(key: String) -> void:
	player.use_item(key)

## X no meio do círculo: para de usar o item (ele continua na mochila)
func _use_cancel() -> void:
	if player.using != "":
		player.cancel_use()

## círculo de usar item: fundo escuro, trilho claro, progresso amarelo e o X; apertando, o miolo fica amarelo.
## O ícone do item fica do lado esquerdo (em cima fica a lista do chão, embaixo o botão de trocar de arma)
func _draw_use() -> void:
	if player.using == "":
		return
	var o := use_ring.size * 0.5
	var k: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var held: bool = hud._held.has(use_ring)
	use_ring.draw_circle(o, 40.0, Color(YEL.r, YEL.g, YEL.b, 0.9) if held else Color(0, 0, 0, 0.45))
	use_ring.draw_arc(o, 40.0, 0, TAU, 64, Color(1, 1, 1, 0.22), 6.0, true)
	use_ring.draw_arc(o, 40.0, -PI * 0.5, -PI * 0.5 + TAU * k, 64, YEL, 6.0, true)
	if _x_tex:
		use_ring.draw_texture_rect(_x_tex, Rect2(o - Vector2(17, 17), Vector2(34, 34)), false,
			Color(0.1, 0.09, 0.06) if held else Color(1, 1, 1, 0.95))
	var tex := _icon(player.using)
	if tex:
		use_ring.draw_texture_rect(tex, Rect2(o + Vector2(-100, -19), Vector2(44, 38)), false)

# ---------------- todo quadro ----------------
func _process_dz(dt: float) -> void:
	if player == null:
		return
	_scope_tick(dt)
	var ground: bool = player.air == DZPlayer.Air.NONE and not player.dead and player.veh == null and player.rope.is_empty() and not player.swimming()
	var has_w: bool = gun.has_weapon()
	var armed: bool = has_w or gun.throw_key != ""
	var free: bool = not bag_panel.is_open()
	# sem arma: o botão de atirar vira o de soco (punho)
	var fists: bool = not armed and player.stance != DZPlayer.Stance.PRONE and player.using == ""
	# no veículo só atira, mira, recarrega e troca de arma quem está num banco que deixa usar armas agora (garupa,
	# passageiro do planador, corpo para fora da janela do carro, porta aberta do helicóptero: player.veh_can_arm);
	# granada só onde o banco deixa (player.veh_nade_ok). Motorista, piloto e copiloto não
	var pas: bool = player.veh != null and player.veh_can_arm()
	var pas_n: bool = pas and player.veh_nade_ok()
	var pas_w: bool = pas and (has_w or (gun.throw_key != "" and pas_n))
	b_fire.visible = (ground and (armed or fists)) or pas_w
	if _wait_fire:
		_wait_t += dt
		# a câmera leva ~0,3 s para fechar no ombro; luneta (2x+) espera chegar no olho
		if gun.has_weapon() and gun.ads and _wait_t >= ADS_OPEN and (gun.zoom() < 2.0 or player.fp >= 0.95):
			_wait_fire = false
			gun.press(true)                   # mira aberta: começa a atirar
	if _snipe and (not gun.has_weapon() or not (ground or pas_w)):
		_snipe = false
		b_cancel.visible = false
	# botão de disparo auxiliar (configurações): 0 ativado, 1 desativado, 2 só com a mira aberta
	var aux := int(Game.settings.get("fire_aux", 1))
	b_fire2.visible = ((ground and (armed or fists)) or pas_w) and (not free or aux == 0 or (aux == 2 and gun.ads))
	if fists != _fist:
		_fist = fists
		b_fire.icon = _tex["fist" if fists else "fire"]
		b_fire2.icon = _tex["fist" if fists else "fire2"]
	var mn: Node = player.get_parent()
	b_portal.visible = ground and free and mn != null and bool(mn.get("training")) and mn.world.portal_near(player.global_position)
	var nk: bool = ground and mn != null and bool(mn.get("training")) and mn.world.near_kiosk(player.global_position)
	b_arsenal.visible = nk and not bag_panel.is_open()
	b_emote.visible = ground and not player.downed and player.reviving == null and player.stance == DZPlayer.Stance.STAND and mn != null and not bool(mn.get("training"))
	hud._light(b_emote, wheel.visible or player.emote != "")
	var rv: bool = mn != null and mn.has_method("revive_target") and not player.downed and mn.revive_target() != null
	b_revive.visible = rv or player.reviving != null
	hud._light(b_revive, player.reviving != null)
	# caído com adrenalina: o botão de levantar sozinho (some enquanto aplica ou com um parceiro reanimando)
	b_levantar.visible = player.downed and not player.dead and player.using == "" and player.revive_p <= 0.0 \
		and player.inv.count("adrenalina") > 0 and player.air == DZPlayer.Air.NONE
	# caído: sem atirar, pular, agachar, curar nem mochila
	if player.downed:
		for bb in [b_fire, b_fire2, b_aim, b_reload, b_bag, b_door, b_portal, b_arsenal]:
			(bb as Control).visible = false
	hud._light(b_arsenal, ars_panel.visible)
	if ars_panel.visible and not nk:
		_open_arsenal(false)
	var dr = player.doors
	var dn: int = dr.near_id if dr else -1
	b_door.visible = ground and dn >= 0 and free
	if b_door.visible:
		var op: bool = dr.is_open(dn)
		if op != _door_open:
			_door_open = op
			b_door.icon = _tex["door_close" if op else "door_open"]
	b_aim.visible = (ground or pas) and has_w
	b_reload.visible = (ground or pas) and has_w
	var no_pager: bool = not (pager != null and pager.is_open)
	_sel_tick(sel_throw, (ground or pas_n) and free and not player.downed and no_pager)
	_sel_tick(sel_heal, ground and free and not player.downed and no_pager)
	# mochila, mapa e marcar: a pé e dentro do veículo (qualquer banco, quem dirige também)
	var inveh: bool = player.veh != null and not player.dead and not player.downed
	b_bag.visible = ground or inveh
	var pg0 = player.get_parent().get("pings")
	b_ping.visible = ground and free and pg0 != null and not player.downed
	b_vping.visible = inveh and free and pg0 != null
	var pt0 = player.get_parent().get("pet")
	# no veículo a coluna dela é do sair e do trocar de banco (ficava por cima do trocar de banco): só a pé, como o marcar
	b_eagle.visible = pt0 != null and pt0.tem_aguia() and not player.dead and not player.downed and player.air == DZPlayer.Air.NONE and free \
		and player.veh == null
	if b_eagle.visible:
		var cd: float = pt0.cooldown_left()
		var on: bool = pt0.recon_left() > 0.0
		_eagle_lb.text = str(int(ceil(cd))) if cd > 0.0 else ""
		if (cd > 0.0) != b_eagle.has_meta("cd"):
			if cd > 0.0:
				b_eagle.set_meta("cd", true)
			else:
				b_eagle.remove_meta("cd")
			for k in ["icon_normal_color", "icon_disabled_color", "icon_pressed_color", "icon_hover_color"]:
				b_eagle.add_theme_color_override(k, Color(1, 1, 1, 0.28) if cd > 0.0 else Color(1, 1, 1))
		hud._light(b_eagle, on)
	if _ping_t >= 0 and not pwheel.visible and Time.get_ticks_msec() - _ping_t > 250:
		pwheel.open(get_viewport_rect().size * 0.5, _ping_p0())
	b_swap.visible = (ground or pas) and swap_btn_on() and not player.downed and (player.inv.slots[0] != null or player.inv.slots[1] != null or player.inv.slots[2] != null)
	if not (ground or inveh) and bag_panel.is_open():
		_open_bag(false)
	hud._light(b_aim, gun.ads)
	hud._light(b_bag, bag_panel.is_open())
	# armas (3 quadros): só mexe no que mudou (trocar a cor do quadro a cada quadro redesenhava os três); o texto
	# "pente / reserva" só é montado quando um dos números muda (antes formatava e comparava os 3 todo quadro)
	var inf: bool = player.inv.infinite
	for i in 3:
		var w = player.inv.slots[i]
		(slots[i] as Control).visible = (ground or pas) and free
		var id := ""
		var mag := 0
		var res := 0
		if w != null:
			id = String(w.id)
			mag = int(w.mag)
			if not inf:
				res = int(player.inv.ammo.get(String(DZItems.WEAPONS[id].cal), 0))     # = inv.count("ammo:" + cal)
		var on: bool = i == player.inv.hand and gun.throw_key == ""
		var st: Array = _slot_st[i]
		if st[0] != id:
			st[0] = id
			(slot_img[i] as TextureRect).texture = _icon(id) if id != "" else null
		var tk := Vector4i(1 if w != null else 0, mag, res, 1 if inf else 0)
		if st[1] != tk or (inf and (st[3] != LG.atual or st[4] != LG.nomes.size())):
			st[1] = tk
			st[3] = LG.atual
			st[4] = LG.nomes.size()
			var txt := ""
			if w != null:
				txt = (Game.t("%d / \u221e") % mag) if inf else "%d / %d" % [mag, res]
			(slot_lbl[i] as Label).text = txt
		if st[2] != on:
			st[2] = on
			var sb: StyleBoxFlat = slot_sb[i]
			sb.border_color = Color(YEL.r, YEL.g, YEL.b, 0.95) if on else Color(1, 1, 1, 0.3)
			sb.bg_color = Color(0.2, 0.17, 0.08, 0.6) if on else Color(0.07, 0.09, 0.11, 0.5)
	var ct = player.get_parent().get("contra")
	var msh = player.get_parent().get("shops")
	if ct != null:
		b_cart.visible = ground and free and (ct.shop.is_open() or ct.can_buy())
		hud._light(b_cart, ct.shop.is_open())
	else:
		b_cart.visible = msh != null and ground and free and not player.downed and (msh.is_open() or msh.near() >= 0)
		hud._light(b_cart, msh != null and msh.is_open())
	# pager na mão: só ele (e andar); arma, mochila, cura e granada somem até fechar
	b_pager.visible = pager != null and ground and free and not player.downed and (pager.is_open or pager.can_open())
	hud._light(b_pager, pager != null and pager.is_open)
	if pager != null and pager.is_open:
		if bag_panel.is_open():
			_open_bag(false)
		for bb in [b_fire, b_fire2, b_aim, b_reload, b_bag, b_door, b_portal, b_arsenal, b_emote, b_swap, b_cancel, b_revive, b_levantar]:
			(bb as Control).visible = false
		for sl in slots:
			(sl as Control).visible = false
	_pick_t -= dt
	if _pick_t <= 0.0:
		_pick_t = 0.2
		_refresh_pick()
	pick_box.visible = free and not (pager != null and pager.is_open)
	use_ring.visible = player.using != "" and player.air == DZPlayer.Air.NONE and not player.dead
	if use_ring.visible:
		use_ring.queue_redraw()
	_hit_t -= dt
	_hurt = move_toward(_hurt, 0.0, dt * 0.8)
	queue_redraw()

func _draw_dz() -> void:
	var vs := get_viewport_rect().size
	var c := vs * 0.5
	var ground: bool = player.air == DZPlayer.Air.NONE and not player.dead
	# luneta (2x ou mais): retículo de cada uma na lente (a ocular é 3D, gun.gd; a volta é o shader da volta)
	_tat_aberta = not gun.scope_lens.is_empty() and String(gun.scope_lens.get("key", "")) == "luneta_tat" \
			and float(gun.scope_lens.get("w", 0.0)) > 0.75
	if not gun.scope_lens.is_empty():
		_draw_scope(gun.scope_lens)
	elif ground and gun.iron_w > 0.5 and player.fp > 0.6:
		pass    # mira de ferro ou holográfica: sem tracinhos (o retículo da holográfica é dela mesma, em 3D)
	elif ground and gun.has_weapon() and gun.throw_key == "" and not bag_panel.is_open():
		# mira: 4 tracinhos que abrem com a imprecisão do tiro
		var W: Dictionary = player.inv.weapon_data()
		var g := 10.0
		if not W.is_empty():
			g = 5.0 + rad_to_deg(gun._spread(W)) * 8.0
		var col := Color(1, 1, 1, 0.92)
		var o := Color(0, 0, 0, 0.45)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var dv: Vector2 = d
			draw_line(c + dv * g, c + dv * (g + 9.0), o, 4.0)
			draw_line(c + dv * g, c + dv * (g + 9.0), col, 2.0)
		draw_circle(c, 1.7, col)
		if gun.ads and gun.zoom() > 1.1:
			draw_circle(c, 2.6, Color(0.95, 0.15, 0.1))
		# a bala sai do corpo: com uma parede entre o corpo e a mira (a câmera, atrás do ombro, enxerga além da quina)
		# ela bate na parede. Sinal de "bloqueado" no ponto onde ela vai bater
		var ab: Vector3 = gun.aim_block
		if ab.is_finite() and not player.cam.is_position_behind(ab):
			var bp: Vector2 = player.cam.unproject_position(ab)
			var dg := Vector2(0.7071, -0.7071) * 8.0
			draw_arc(bp, 8.0, 0.0, TAU, 24, Color(0, 0, 0, 0.5), 4.5, true)
			draw_line(bp - dg, bp + dg, Color(0, 0, 0, 0.5), 4.5)
			draw_arc(bp, 8.0, 0.0, TAU, 24, Color(1, 1, 1, 0.95), 2.0, true)
			draw_line(bp - dg, bp + dg, Color(1, 1, 1, 0.95), 2.0)
	# marcador de acerto (vermelho = derrubou)
	if _hit_t > 0.0:
		var hc := Color(0.95, 0.15, 0.1) if _hit_kill else Color(1, 1, 1)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var dv: Vector2 = d
			draw_line(c + dv * 8.0, c + dv * 17.0, Color(0, 0, 0, 0.4), 4.5)
			draw_line(c + dv * 8.0, c + dv * 17.0, hc, 2.5)
	# sniper derrubou: a distância do tiro embaixo da mira
	if not _kd.is_empty():
		_draw_kill_dist(vs, c)
	# bússola (no alto, no meio), vivos/abates (no alto, à esquerda), vida e dano: nas camadas (_ly). Aqui só confere,
	# no mesmo ponto do quadro em que tudo era desenhado, se o que cada uma mostra mudou; o redesenho pedido daqui
	# roda no mesmo flush e sai neste mesmo quadro
	_now_ms = Time.get_ticks_msec()
	_now_f = Engine.get_process_frames()
	var ct = player.get_parent().get("contra")
	var cs: bool = true if ct else false
	var mm = hud.get("minimap")
	var big: bool = true if (mm and mm.get("big") and mm.big.visible) else false
	_ly_check(0, false, [vs.x] if not (cs or big) else [false])
	if cs:
		_ly_check(1, true, [])                       # placar do Contra: relógio, pontinhos e jogadores mudam sozinhos
	elif big:
		_ly_check(1, false, [false])                 # mapa grande aberto: a bússola some
	elif mm and (not (mm._mates() as Array).is_empty() or not (mm._pings() as Array).is_empty()):
		_ly_check(1, true, [])                       # marcadores de parceiros e itens andam com eles
	elif _tem_tiros():
		_ly_check(1, true, [])                       # marcas de tiro (tiros.gd): aparecem, pulsam e somem sozinhas
	else:
		var mk: Vector3 = mm.mark if mm else Vector3.INF
		_ly_check(1, false, [vs.x, player.yaw, LG.atual, mk, player.global_position if mk != Vector3.INF else Vector3.ZERO, _tat_aberta])
	_ly_check(2, false, _key_counts(vs, cs))
	_ly_check(3, false, _key_status(vs, ground))
	_ly_check(4, _hurt > 0.01 or (player.downed and player.using == "adrenalina") or not player.hit_from.is_empty(), [false])

## camada i: redesenha quando o que ela mostra (k) muda, ou todo quadro (force: muda sozinho a cada quadro)
func _ly_check(i: int, force: bool, k: Array) -> void:
	if force:
		_ly_k[i] = []                # depois de um quadro forçado, o próximo sempre redesenha
		_ly[i].queue_redraw()
	elif k != _ly_k[i]:
		_ly_k[i] = k
		_ly[i].queue_redraw()

## desenho de uma camada: as mesmas funções de antes, desenhando nela (_cv)
func _draw_layer(i: int) -> void:
	if player == null:
		return
	var t0 := Time.get_ticks_usec()
	if _now_f != Engine.get_process_frames():
		_now_ms = Time.get_ticks_msec()          # redesenho sem o desenho do HUD antes, neste quadro
		_now_f = Engine.get_process_frames()
	_cv = _ly[i]
	var vs := get_viewport_rect().size
	var c := vs * 0.5
	var ct = player.get_parent().get("contra")
	if i == 0:
		if not ct:
			_draw_compass_bg(vs)
	elif i == 1:
		if ct:
			_draw_cs(vs, ct)
		else:
			_draw_compass(vs)
	elif i == 2:
		if not ct:
			_draw_counts(vs)
	elif i == 3:
		if player.air == DZPlayer.Air.NONE and not player.dead:
			_draw_status(vs, c)
	else:
		_draw_hurt(vs)
		if player.downed and player.using == "adrenalina":
			_draw_adren(vs)
		_draw_hit_dirs(c)
	_cv = self
	preload("res://scripts/perf.gd").add("hud desenho", t0)

## o que os contadores mostram (moedas, vivos, abates, zona e abates da Vila): as mesmas contas de _draw_counts;
## [0] = nada (Contra: fica no placar; Campo de Treino: sem contadores)
func _key_counts(vs: Vector2, cs: bool) -> Array:
	if cs:
		return [0]
	var par: Node = player.get_parent()
	var bt = par.get("bots") if par else null
	var nt = par.get("net") if par else null
	var alive := 0
	var kills := 0
	var zk := []
	var fk := []
	if nt:
		alive = nt.count()
		kills = nt.kills
		fk = _feed_vis()
	elif par and par.get("zone") != null:
		fk = _feed_vis()
		var z = par.zone
		var p: Vector3 = player.global_position
		var out: bool = z.outside(p) and player.air == DZPlayer.Air.NONE
		zk = [out, bool(z.closing), int(ceil(z.left)), z.phase < 6, int(Vector2(p.x - z.center.x, p.z - z.center.y).length() - float(z.radius)) if out else 0]
		alive = int(bt.alive) + (0 if player.dead else 1)
		var mnt = par.get("mnet")
		if mnt:
			for pid in mnt.peers:
				if not mnt.peers[pid].dead:
					alive += 1
			if mnt.has_method("foes_alive"):
				alive += mnt.foes_alive()
		kills = int(bt.kills)
	elif bt == null or (bt.list as Array).is_empty():
		return [0]
	else:
		alive = int(bt.alive) + (0 if player.dead else 1)
		kills = int(bt.kills)
	return [vs, alive, kills, player.inv.count("moedas"), zk, fk, LG.atual, LG.nomes.size(), _mini_rect(vs)]

## onde o minimapa está na tela (lugar e tamanho do Editar HUD); sem minimapa, o lugar padrão
func _mini_rect(vs: Vector2) -> Rect2:
	var mm = hud.get("minimap")
	if mm and mm.has_method("mini_rect"):
		return mm.mini_rect()
	return Rect2(vs.x - 226.0, 12.0, 210.0, 210.0)

## abates da Vila: tira os vencidos (como o desenho sempre fez, a cada quadro) e devolve os que aparecem
func _feed_vis() -> Array:
	while not _feed.is_empty() and _now_ms - int(_feed[0][2]) > 5000:
		_feed.pop_front()
	return [] if _feed.is_empty() else _feed.slice(-4)

## o que a vida, o colete e o capacete mostram (as mesmas leituras de _draw_status); [false] = nada (no ar, morto)
func _key_status(vs: Vector2, ground: bool) -> Array:
	if not ground:
		return [false]
	var rk := 0.0
	var mn: Node = player.get_parent()
	if player.downed:
		rk = player.revive_p
	elif player.reviving != null and mn and mn.get("_rev_b") != null:
		rk = float(mn._rev_b.rev_p)
	var sw = player.swim
	var iv = player.inv
	return [vs, player.hp, player.downed, player.down_hp, rk, player.boost, bool(sw.active) if sw else false,
		float(sw.breath) if sw else 1.0, iv.helmet, iv.helmet_hp, iv.vest, iv.vest_hp]

## dano: bordas vermelhas
func _draw_hurt(vs: Vector2) -> void:
	if _hurt > 0.01:
		var k := _hurt
		for i in 6:
			var t := float(i) / 6.0
			var a := 0.5 * k * (1.0 - t)
			var e := 8.0 + t * 60.0
			var hc2 := Color(0.7, 0.0, 0.0, a * 0.35)
			_cv.draw_rect(Rect2(0, 0, vs.x, e), hc2)
			_cv.draw_rect(Rect2(0, vs.y - e, vs.x, e), hc2)
			_cv.draw_rect(Rect2(0, 0, e, vs.y), hc2)
			_cv.draw_rect(Rect2(vs.x - e, 0, e, vs.y), hc2)

## adrenalina aplicada: clarão branco na picada e as bordas da tela pulsando (âmbar) a cada batida do coração (as
## batidas são as do som adren_coracao, tools/gen_sons_adrenalina.py: 78 bpm subindo até ~150)
func _draw_adren(vs: Vector2) -> void:
	const ADR = preload("res://scripts/adren_anim.gd")
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var s0: float = (u - ADR.T_HIT) * player.use_len           # segundos desde a picada
	if s0 < 0.0:
		return
	var s: float = (u - ADR.T_BEAT) * player.use_len           # segundos desde o começo do som do coração
	var k := 0.0
	var tb := 0.03
	while tb < 3.05 and s > -0.2:
		var p := minf(1.0, tb / 2.4)
		var x: float = (s - tb - 0.02) / 0.07
		k = maxf(k, exp(-x * x) * (0.55 + 0.45 * p))
		tb += 60.0 / (78.0 + 72.0 * pow(p, 1.3))
	var fl := exp(-s0 / 0.2)                              # clarão da picada
	if k < 0.01 and fl < 0.01:
		return
	for i in 6:
		var t := float(i) / 6.0
		var e := 10.0 + t * 80.0
		var col := Color(1.0, 0.72, 0.25, 0.16 * k * (1.0 - t)).lerp(Color(1, 1, 1, 0.3 * (1.0 - t)), fl * 0.8)
		col.a = maxf(col.a, 0.3 * fl * (1.0 - t))
		_cv.draw_rect(Rect2(0, 0, vs.x, e), col)
		_cv.draw_rect(Rect2(0, vs.y - e, vs.x, e), col)
		_cv.draw_rect(Rect2(0, 0, e, vs.y), col)
		_cv.draw_rect(Rect2(vs.x - e, 0, e, vs.y), col)

## de onde vieram os tiros que me acertaram: arco vermelho em volta do centro, apontando para o atirador
func _draw_hit_dirs(c: Vector2) -> void:
	if player.hit_from.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var now := _now_ms * 0.001
	var bi := cam.global_transform.basis.inverse()     # a câmera não anda durante o laço: a mesma conta, uma vez só
	var venceu := false
	for e in player.hit_from:
		var age: float = now - float(e.t)
		if age > 2.2:
			venceu = true
			continue
		var to: Vector3 = (e.p as Vector3) - player.global_position
		var lc: Vector3 = bi * to
		var ang := atan2(lc.x, -lc.z)            # 0 = na frente, + = à direita
		var a := clampf(1.0 - age / 2.2, 0.0, 1.0)
		var mid := -PI * 0.5 + ang
		var R := 150.0
		_cv.draw_arc(c, R, mid - 0.32, mid + 0.32, 20, Color(0.95, 0.08, 0.05, 0.85 * a), 7.0, true)
		var tip := c + Vector2(cos(mid), sin(mid)) * (R + 22.0)
		var l := c + Vector2(cos(mid - 0.07), sin(mid - 0.07)) * (R + 6.0)
		var r := c + Vector2(cos(mid + 0.07), sin(mid + 0.07)) * (R + 6.0)
		_cv.draw_colored_polygon(PackedVector2Array([tip, l, r]), Color(0.95, 0.08, 0.05, 0.9 * a))
	if venceu:
		# alguma marca venceu: tira as vencidas (antes uma lista nova era criada todo quadro, mesmo sem nenhuma vencer)
		var keep := []
		for e in player.hit_from:
			if not (now - float(e.t) > 2.2):
				keep.append(e)
		player.hit_from = keep

## volta da luneta: segue a lente e a ocular da arma (gun.scope_lens); sem luneta fica escondida (depois do primeiro
## segundo, em que fica desenhada com 2 px e transparente só para o shader já ficar pronto)
func _scope_tick(dt: float) -> void:
	var L: Dictionary = gun.scope_lens
	if L.is_empty():
		_tat_ms = 0
		_scope_warm -= dt
		_scope_fx.visible = _scope_warm > 0.0
		_scope_vm.visible = _scope_fx.visible
		if _scope_fx.visible:
			_scope_fx.position = Vector2.ZERO
			_scope_fx.size = Vector2(2, 2)
			_scope_mat.set_shader_parameter("forca", 0.0)
			_scope_vm.position = Vector2.ZERO
			_scope_vm.size = Vector2(2, 2)
			_scope_vm_mat.set_shader_parameter("forca", 0.0)
		elif _sil_warm != null:
			_sil_warm.queue_free()
			_sil_warm = null
		return
	var vs := get_viewport_rect().size
	_scope_shader()
	_scope_fx.visible = true
	_scope_fx.position = Vector2.ZERO
	_scope_fx.size = vs
	_scope_mat.set_shader_parameter("tam", vs)
	_scope_mat.set_shader_parameter("centro", L.c)
	_scope_mat.set_shader_parameter("r_lente", L.r)
	_scope_mat.set_shader_parameter("r_ocular", L.ro)
	_scope_mat.set_shader_parameter("sombra", float(L.get("sh", 0.15)))
	_scope_mat.set_shader_parameter("forca", clampf(float(L.w) * 1.4 - 0.2, 0.0, 1.0))
	# a luneta tática tem a janela de retângulo chanfrado (gun.scope_lens "win"); as outras são redondas
	var wv = L.get("win")
	var fm := 1.0 if wv is Vector4 else 0.0
	_scope_mat.set_shader_parameter("forma", fm)
	if wv is Vector4:
		var w4: Vector4 = wv
		_scope_mat.set_shader_parameter("meia", Vector2(w4.x, float(L.r)))
		_scope_mat.set_shader_parameter("chanfro", Vector2(w4.y, w4.z))
		_scope_mat.set_shader_parameter("canto", w4.w)
		_scope_mat.set_shader_parameter("borda", float(L.get("borda", 0.0)))
	var vp = L.get("vp")
	_scope_vm.visible = vp is SubViewport and is_instance_valid(vp)
	if _scope_vm.visible:
		var tx: Texture2D = (vp as SubViewport).get_texture()
		if _scope_vm.texture != tx:
			_scope_vm.texture = tx
		_scope_vm.position = Vector2.ZERO
		_scope_vm.size = vs
		_scope_vm_mat.set_shader_parameter("forca", clampf(float(L.w) * 3.0, 0.0, 1.0))
		_scope_vm_mat.set_shader_parameter("tam", vs)
		_scope_vm_mat.set_shader_parameter("centro", L.c)
		_scope_vm_mat.set_shader_parameter("r_lente", L.r)
		_scope_vm_mat.set_shader_parameter("forma", fm)
		if wv is Vector4:
			var w5: Vector4 = wv
			_scope_vm_mat.set_shader_parameter("meia", Vector2(w5.x, float(L.r)))
			_scope_vm_mat.set_shader_parameter("chanfro", Vector2(w5.y, w5.z))
			_scope_vm_mat.set_shader_parameter("canto", w5.w)

## troca a volta da luneta quando a qualidade gráfica muda (também no meio da partida, pelas configurações)
func _scope_shader() -> void:
	var q := 1 if Game.quality() > 0 else 0
	if q != _scope_q:
		_scope_q = q
		_scope_mat.shader = load(SCOPE_FX[q])

## retículo da luneta na lente (centro c, raio r em px): linhas pretas finas gravadas no vidro e o centro vermelho
## aceso; cada luneta tem o seu, desenhado do zero (não copia luneta de verdade nem de jogo)
func _draw_scope(L: Dictionary) -> void:
	var c: Vector2 = L.c
	var r: float = L.r
	var a := clampf(float(L.w) * 2.0 - 1.0, 0.0, 1.0)
	if a <= 0.0 or r < 8.0:
		return
	match String(L.key):
		"luneta2":
			_ret_2x(c, r, a)
		"luneta3":
			_ret_3x(c, r, a)
		"luneta4":
			_ret_4x(c, r, a)
		"luneta6":
			_ret_6x(c, r, a)
		"luneta_tat":
			_ret_tat(L, a)
			_tat_tela(L, a)
			_tat_wheel(a)
		_:
			_ret_8x(c, r, a)

const RET_INK := Color(0.0, 0.0, 0.0, 0.88)

## sniper (bala que cai): quantos pixels abaixo do centro fica a marca de D metros, para a marca bater com a queda de
## verdade (mira nela, acerta naquela distância). Arma sem queda de bala: -1 (as marcas ficam no lugar de sempre)
func _bdc(D: float) -> float:
	var ang: float = gun.drop_angle(D)
	var cam := get_viewport().get_camera_3d()
	if ang < 0.0 or cam == null:
		return -1.0
	return tan(ang) * get_viewport_rect().size.y * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
const RET_RED := Color(1.0, 0.16, 0.08)

## poste grosso do retículo: de r0 (largura w0) até r1 (largura w1) na direção dir
func _post(c: Vector2, dir: Vector2, r0: float, r1: float, w0: float, w1: float, col: Color) -> void:
	var n := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([c + dir * r0 + n * w0 * 0.5, c + dir * r1 + n * w1 * 0.5,
		c + dir * r1 - n * w1 * 0.5, c + dir * r0 - n * w0 * 0.5]), col)

func _red_dot(c: Vector2, rad: float, a: float) -> void:
	draw_circle(c, rad * 2.6, Color(RET_RED.r, RET_RED.g * 1.3, RET_RED.b, 0.16 * a))
	draw_circle(c, rad, Color(RET_RED.r, RET_RED.g, RET_RED.b, a))

## 2x: três cantos vermelhos de um triângulo em volta do ponto; linhas finas dos lados e embaixo, que engrossam na borda
func _ret_2x(c: Vector2, r: float, a: float) -> void:
	var k := Color(RET_INK.r, RET_INK.g, RET_INK.b, RET_INK.a * a)
	var red := Color(RET_RED.r, RET_RED.g, RET_RED.b, a)
	var fw := maxf(1.3, r * 0.0045)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
		var dv: Vector2 = d
		draw_line(c + dv * r * (0.3 if dv.y > 0.0 else 0.34), c + dv * r * 0.62, k, fw, true)
		_post(c, dv, r * 0.62, r * 0.995, fw, r * 0.021, k)
	var R := r * 0.13
	var lw := maxf(1.8, r * 0.0095)
	for i in 3:
		var ang := -PI * 0.5 + TAU * float(i) / 3.0
		var v := c + Vector2(cos(ang), sin(ang)) * R
		for sd in [-1.0, 1.0]:
			var a2: float = ang + PI + float(sd) * PI / 6.0
			draw_line(v, v + Vector2(cos(a2), sin(a2)) * R * 0.46, red, lw, true)
	_red_dot(c, maxf(1.8, r * 0.009), a)

## 3x: losango vermelho vazado no centro; embaixo três barras de distância (cada vez mais curtas, com as pontas
## redondas); dos lados linha fina e depois poste; em cima aberto
func _ret_3x(c: Vector2, r: float, a: float) -> void:
	var k := Color(RET_INK.r, RET_INK.g, RET_INK.b, RET_INK.a * a)
	var red := Color(RET_RED.r, RET_RED.g, RET_RED.b, a)
	var fw := maxf(1.3, r * 0.0045)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
		var dv: Vector2 = d
		draw_line(c + dv * r * (0.1 if dv.y > 0.0 else 0.16), c + dv * r * 0.6, k, fw, true)
		_post(c, dv, r * 0.6, r * 0.995, fw * 1.2, r * 0.024, k)
	for i in 3:
		var y := c.y + r * (0.17 + 0.11 * float(i))
		var hw := r * (0.075 - 0.017 * float(i))
		draw_line(Vector2(c.x - hw, y), Vector2(c.x + hw, y), k, fw, true)
		draw_circle(Vector2(c.x - hw, y), fw * 0.95, k)
		draw_circle(Vector2(c.x + hw, y), fw * 0.95, k)
	var dd := r * 0.034
	var lw := maxf(1.5, r * 0.006)
	var P := [c + Vector2(0, -dd), c + Vector2(dd, 0), c + Vector2(0, dd), c + Vector2(-dd, 0)]
	for i in 4:
		draw_line(P[i], P[(i + 1) % 4], red, lw, true)
	_red_dot(c, maxf(1.3, r * 0.005), a)

## 4x: três postes grossos (lados e embaixo) que afinam até perto do meio, em cima só a linha fina; na linha de baixo
## as marcas de 200, 400 e 600 m com o número; no centro um anelzinho vermelho com o ponto
func _ret_4x(c: Vector2, r: float, a: float) -> void:
	var k := Color(RET_INK.r, RET_INK.g, RET_INK.b, RET_INK.a * a)
	var red := Color(RET_RED.r, RET_RED.g, RET_RED.b, a)
	var fw := maxf(1.2, r * 0.004)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
		var dv: Vector2 = d
		draw_line(c + dv * r * 0.06, c + dv * r * 0.46, k, fw, true)
		_post(c, dv, r * 0.46, r * 0.995, fw * 1.4, r * 0.032, k)
	draw_line(c + Vector2(0, -r * 0.06), c + Vector2(0, -r * 0.99), k, fw, true)
	var fs := int(maxf(9.0, r * 0.036))
	for i in 3:
		var dy := _bdc(200.0 * float(i + 1))
		var y := c.y + (dy if dy > 0.0 else r * (0.13 + 0.09 * float(i)))
		var hw := r * 0.03
		draw_line(Vector2(c.x - hw, y), Vector2(c.x + hw, y), k, fw, true)
		# sniper: as marcas ficam juntas, então os números alternam de lado
		var lb := str(2 + 2 * i)
		var lx := c.x + hw + r * 0.014 if (dy <= 0.0 or i % 2 == 0) else c.x - hw - r * 0.014 - _tw(lb, fs)
		draw_string(font, Vector2(lx, y + fs * 0.36), lb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, k)
	draw_arc(c, r * 0.024, 0.0, TAU, 32, red, maxf(1.4, r * 0.0055), true)
	_red_dot(c, maxf(1.3, r * 0.0048), a)

## 6x: cruz fina com o meio aberto e postes grossos perto da borda; pontinhos de vento na horizontal; embaixo a escada
## de queda (traço curto e comprido alternando, números 2 a 8 nos compridos); ponto vermelho bem pequeno
func _ret_6x(c: Vector2, r: float, a: float) -> void:
	var k := Color(RET_INK.r, RET_INK.g, RET_INK.b, RET_INK.a * a)
	var fw := maxf(1.1, r * 0.0035)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var dv: Vector2 = d
		draw_line(c + dv * r * 0.035, c + dv * r * 0.7, k, fw, true)
		_post(c, dv, r * 0.7, r * 0.995, fw * 1.4, r * 0.028, k)
	for i in range(1, 5):
		for sd in [-1.0, 1.0]:
			draw_circle(c + Vector2(float(sd) * r * 0.08 * float(i), 0.0), fw * 1.35, k)
	var fs := int(maxf(9.0, r * 0.032))
	for i in range(1, 9):
		var dy := _bdc(100.0 * float(i))           # sniper: uma marca a cada 100 m de queda
		var y := c.y + (dy if dy > 0.0 else r * 0.065 * float(i))
		var hw := r * (0.016 if i % 2 == 1 else 0.034)
		draw_line(Vector2(c.x - hw, y), Vector2(c.x + hw, y), k, fw, true)
		if i % 2 == 0:
			draw_string(font, Vector2(c.x + hw + r * 0.012, y + fs * 0.36), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, k)
	_red_dot(c, maxf(1.2, r * 0.0042), a)

## 8x: cruz bem fina com postes perto da borda; anéis vazados a cada marca nas quatro linhas; no centro quatro
## cantinhos vermelhos em volta do ponto
func _ret_8x(c: Vector2, r: float, a: float) -> void:
	var k := Color(RET_INK.r, RET_INK.g, RET_INK.b, RET_INK.a * a)
	var red := Color(RET_RED.r, RET_RED.g, RET_RED.b, a)
	var fw := maxf(1.0, r * 0.003)
	var st := _bdc(100.0)                      # sniper: na linha de baixo os anéis ficam a cada 100 m de queda da bala
	var fs := int(maxf(9.0, r * 0.03))
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var dv: Vector2 = d
		draw_line(c + dv * r * 0.045, c + dv * r * 0.65, k, fw, true)
		_post(c, dv, r * 0.65, r * 0.995, fw * 1.3, r * 0.026, k)
		var bdc := st > 0.0 and dv.y > 0.0
		var step := st if bdc else r * 0.06
		for i in range(1, 10):
			# 200, 400, 600 e 800 m: anel um pouco maior com o número do lado
			var big := bdc and i % 2 == 0
			draw_arc(c + dv * step * float(i), maxf(1.8, r * 0.0075) * (1.3 if big else 1.0), 0.0, TAU, 12, k, fw * 0.9, true)
			if big:
				draw_string(font, Vector2(c.x + r * 0.028, c.y + step * float(i) + fs * 0.36), str(i),
					HORIZONTAL_ALIGNMENT_LEFT, -1, fs, k)
	var q := r * 0.03
	var t := r * 0.016
	var lw := maxf(1.3, r * 0.0045)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var p := c + Vector2(float(sx) * q, float(sy) * q)
			draw_line(p, p - Vector2(float(sx) * t, 0.0), red, lw, true)
			draw_line(p, p - Vector2(0.0, float(sy) * t), red, lw, true)
	_red_dot(c, maxf(1.2, r * 0.0042), a)

## LUNETA TÁTICA (2x a 10x): a janela não é redonda (retângulo largo com os cantos de cima bem chanfrados, gun.scope_lens
## "win") e dentro dela fica só o retículo gravado no vidro: cruz preta fina com riscos de medida e postes grossos nas
## pontas e, no centro, o ponto vermelho aceso com quatro cantos vermelhos no formato da própria janela. Nas snipers,
## embaixo do centro, as barras de queda da bala (200, 400, 600 e 800 m, sem números); a mais perto da distância medida
## fica vermelha. Nenhum número dentro da janela: a distância aparece na telinha do medidor, em cima da ocular
## (_tat_tela), e a aproximação na roda do lado esquerdo. Desenho próprio.
const TAT_HUD := Color(0.5, 0.93, 1.0)
var _tat_sb2: StyleBoxFlat
var _tat_sb3: StyleBoxFlat

func _ret_tat(L: Dictionary, a: float) -> void:
	var c: Vector2 = L.c
	var r: float = L.r
	var wv: Vector4 = L.get("win", Vector4(r * 1.41, r * 0.41, r * 0.21, r * 0.07))
	var hw := wv.x                                   # meia largura da janela (px); a meia altura é r
	var k := Color(RET_INK.r, RET_INK.g, RET_INK.b, RET_INK.a * a)
	var red := Color(RET_RED.r, RET_RED.g, RET_RED.b, a)
	var fw := maxf(1.0, r * 0.0036)
	# cantos vermelhos em volta do ponto: a janela em miniatura (chanfro maior em cima, menor embaixo)
	var bw := r * 0.1
	var bh := r * 0.068
	var lw := maxf(1.3, r * 0.0072)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var ch := bh * (0.62 if sy < 0.0 else 0.34)
			var x0 := float(sx) * bw
			var y0 := float(sy) * bh
			var pts := PackedVector2Array([c + Vector2(x0 - float(sx) * (ch + bw * 0.34), y0),
				c + Vector2(x0 - float(sx) * ch, y0), c + Vector2(x0, y0 - float(sy) * ch),
				c + Vector2(x0, y0 - float(sy) * (ch + bh * 0.3))])
			draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.25 * a), lw + 1.6, true)
			draw_polyline(pts, red, lw, true)
	# ponto do meio: 4 a 5 px com o contorno escuro (menor sumia na folhagem)
	var dr := maxf(1.6, r * 0.012)
	draw_circle(c, dr * 2.6, Color(RET_RED.r, RET_RED.g * 1.3, RET_RED.b, 0.16 * a))
	draw_circle(c, dr + 1.0, Color(0.0, 0.0, 0.0, 0.55 * a))
	draw_circle(c, dr, Color(RET_RED.r, RET_RED.g, RET_RED.b, a))
	# cruz: dos lados vai quase até a borda da janela, que é mais larga que alta
	var g0 := bw + r * 0.06
	for sx in [-1.0, 1.0]:
		var d := Vector2(float(sx), 0.0)
		draw_line(c + d * g0, c + d * hw * 0.74, k, fw, true)
		_post(c, d, hw * 0.74, hw * 0.995, fw * 1.3, r * 0.034, k)
		# riscos de medida a cada 0,065 r (o 5º mais comprido)
		var i := 1
		while true:
			var x := g0 + r * 0.065 * float(i)
			if x > hw * 0.7:
				break
			var tl := r * (0.03 if i % 5 == 0 else 0.015)
			draw_line(c + Vector2(float(sx) * x, -tl), c + Vector2(float(sx) * x, tl), k, fw, true)
			i += 1
	var gv := bh + r * 0.06
	# em cima: fina até a borda (não tampa o alvo)
	draw_line(c + Vector2(0.0, -gv), c + Vector2(0.0, -r * 0.7), k, fw, true)
	_post(c, Vector2(0.0, -1.0), r * 0.7, r * 0.995, fw * 1.2, r * 0.014, k)
	# embaixo: a linha com o poste grosso; nas snipers as barras de queda, nas outras armas os riscos de medida
	draw_line(c + Vector2(0.0, gv), c + Vector2(0.0, r * 0.7), k, fw, true)
	_post(c, Vector2(0.0, 1.0), r * 0.7, r * 0.995, fw * 1.3, r * 0.034, k)
	var s1 := _bdc(100.0)
	if s1 > 0.0:
		var dd: float = gun.tele_dist
		var lit := -1
		if dd > 0.0:
			var bi := clampi(int(roundf(dd / 200.0)), 1, 4)
			if absf(dd - 200.0 * float(bi)) <= 100.0:
				lit = bi * 2
		for i in range(1, 9):
			var big := i % 2 == 0
			if not big and s1 < 8.0:
				continue
			var y := _bdc(100.0 * float(i))
			if y > r * 0.68:
				break
			if y < gv:
				continue
			var bwid := r * ((0.03 + 0.007 * float(i)) if big else 0.016)
			draw_line(c + Vector2(-bwid, y), c + Vector2(bwid, y), k, fw * (1.5 if big else 1.0), true)
			if i == lit:
				var rl := Color(RET_RED.r, RET_RED.g * 1.3, RET_RED.b, 0.2 * a)
				draw_line(c + Vector2(-bwid - 2.0, y), c + Vector2(bwid + 2.0, y), rl, lw + 4.0, true)
				draw_line(c + Vector2(-bwid, y), c + Vector2(bwid, y), red, lw + 0.6, true)
	else:
		var i := 1
		while true:
			var y := gv + r * 0.065 * float(i)
			if y > r * 0.66:
				break
			var tl := r * (0.03 if i % 5 == 0 else 0.015)
			draw_line(c + Vector2(-tl, y), c + Vector2(tl, y), k, fw, true)
			i += 1

## telinha do medidor a laser, em cima da ocular (no corpo da luneta, fora da janela): os 4 cantos vêm do modelo
## projetados na tela (gun.scope_lens "tela"), então ela anda junto com a luneta. Mostra a distância até o que está no
## centro da mira (gun.tele_dist) em números grandes alinhados à direita, com o "m" pequeno, e o laser (losango) que
## pisca enquanto mede; sem nada na mira (céu, longe demais), traços no lugar dos números.
func _tat_tela(L: Dictionary, a: float) -> void:
	var q: PackedVector2Array = L.get("tela", PackedVector2Array())
	if q.size() != 4:
		return
	var rc := Rect2(q[0], Vector2.ZERO)
	for p in q:
		rc = rc.expand(p)
	if rc.size.y < 8.0 or rc.size.x < 30.0:
		return
	draw_colored_polygon(q, Color(0.02, 0.08, 0.1, 0.62 * a))         # o vidro aceso por dentro
	var h := rc.size.y
	var col := Color(TAT_HUD.r, TAT_HUD.g, TAT_HUD.b, a)
	var fs := int(clampf(h * 0.74, 14.0, 72.0))
	var fu := int(maxf(10.0, float(fs) * 0.46))
	var pad := maxf(4.0, h * 0.2)
	var uw := _tw("m", fu)
	var ux := rc.end.x - pad - uw
	var by := rc.position.y + h * 0.5 + float(fs) * 0.36
	var dd: float = gun.tele_dist
	if dd < 0.0:
		var dw := maxf(6.0, roundf(float(fs) * 0.42))
		var dh := maxf(2.0, roundf(float(fs) * 0.1))
		var dg := maxf(3.0, roundf(float(fs) * 0.2))
		var dx := roundf(ux - 4.0)
		var dy := roundf(rc.position.y + h * 0.5 - dh * 0.5)
		for _q in 3:
			dx -= dw
			draw_rect(Rect2(dx, dy, dw, dh), Color(col.r, col.g, col.b, 0.75 * a))
			dx -= dg
	else:
		var t := str(int(roundf(dd)))
		draw_string(font, Vector2(ux - 4.0 - _tw(t, fs), by), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_string(font, Vector2(ux, by), "m", HORIZONTAL_ALIGNMENT_LEFT, -1, fu, Color(col.r, col.g, col.b, 0.8 * a))
	var s := h * 0.14
	var ic := Vector2(rc.position.x + pad + s, rc.position.y + h * 0.5)
	var lc := Color(1.0, 1.0, 1.0, 0.25 * a)
	if dd >= 0.0:
		lc = Color(RET_RED.r, RET_RED.g * 1.4, RET_RED.b, (0.75 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.008)) * a)
	draw_colored_polygon(PackedVector2Array([ic + Vector2(0.0, -s), ic + Vector2(s, 0.0), ic + Vector2(0.0, s),
		ic + Vector2(-s, 0.0)]), lc)

# ---------------- luneta tática: roda de zoom ----------------
## A roda (uma engrenagem vista de lado: os dentes rolam com o dedo) fica do lado esquerdo da luneta com a escala do
## lado: as marcas de 2x, 4x, 6x, 8x e 10x com o número e riscos curtos no meio. Arrastar para cima aproxima (até 10x),
## para baixo afasta (até 2x). Tocar perto de um número pula para ele; tocar no + ou no - da roda anda 1x; soltar bem
## perto de um número inteiro encaixa nele (com um clique a cada número que passa).
## Posição fixa (não entra no Editar HUD): do lado de fora da cabeça da luneta (gun.scope_lens "aro_x") e, se cair em
## cima de um botão do HUD, vai para a esquerda dele; nunca rouba o toque de um botão.
const TAT_W := 46.0          # largura do corpo da roda
const TAT_RING := 1.81       # sem "aro_x": da beirada da cabeça até o centro, em meias alturas da janela
const TAT_SWAY := 10.0       # a lente balança com a respiração uns 9,4 px para cada lado (gun._scope_view)
const TAT_GAP := 15.0        # distância do aro com a lente no canto do balanço
const TAT_Z0 := 2.0          # o mesmo que gun.ZOOM_VAR_MIN / gun.ZOOM_VAR_MAX
const TAT_Z1 := 10.0
var _tat_box := Rect2()      # roda + escala na tela
var _tat_ms := 0             # quando refazer o lugar (os botões em volta podem mudar)
var _tat_drag := {}          # dedo na roda: {"y": y inicial, "z": aproximação inicial, "p0": onde encostou, "mov": arrastou}
var _tat_snd: AudioStreamPlayer

## a luneta tática está aberta no olho
func _tat_open() -> bool:
	if gun == null:
		return false
	var L: Dictionary = gun.scope_lens
	return not L.is_empty() and float(L.w) > 0.9 and String(L.key) == "luneta_tat"

## retângulos dos botões do HUD que estão na tela (os pequenos: painéis grandes não contam)
func _tat_btns() -> Array:
	var out := []
	for e in hud._tb:
		var cc = (e as Dictionary).get("c")
		if not is_instance_valid(cc) or not (cc is Control) or cc == self:
			continue
		var ctl: Control = cc
		if not ctl.is_visible_in_tree():
			continue
		var rc := ctl.get_global_rect()
		if rc.size.x > 240.0 or rc.size.y > 240.0:
			continue
		out.append(rc)
	return out

## lugar da roda: do lado esquerdo da luneta, por fora da cabeça (ring = do centro até a beirada dela, em px); em cima
## de um botão, passa para a esquerda dele
func _tat_place(c: Vector2, r: float, ring: float) -> Rect2:
	var h := clampf(r * 1.2, 220.0, 300.0)
	var w := _tat_wbox()
	var pref := Rect2(c.x - ring - TAT_SWAY - TAT_GAP - w, c.y - h * 0.5 + 14.0, w, h)
	var box := pref
	var bs := _tat_btns()
	for _i in 12:
		var bate := false
		for rc in bs:
			var g: Rect2 = (rc as Rect2).grow(8.0)
			if g.intersects(box):
				box.position.x = g.position.x - w - 0.5
				bate = true
		if not bate:
			break
	if box.position.x < 8.0:
		return pref              # não coube: fica colada na lente (os botões continuam com os toques deles)
	return box

## largura da roda com a escala: o corpo, o trilho, os riscos e os números (a placa escura acaba logo depois deles)
func _tat_wbox() -> float:
	return TAT_W + 10.0 + 16.0 + maxf(_tw("10x", 17), _tw("4x", 17)) + 8.0

## altura da escala (de 2x a 10x) e onde fica cada aproximação nela
func _tat_len(bx: Rect2) -> float:
	return bx.size.y - 64.0

func _tat_y(bx: Rect2, z: float) -> float:
	return bx.end.y - 32.0 - (z - TAT_Z0) / (TAT_Z1 - TAT_Z0) * _tat_len(bx)

func _tat_wheel(a: float) -> void:
	var now := Time.get_ticks_msec()
	# a lente sobe, assenta e balança com a respiração; a roda não vai atrás dela: fica parada no lugar da lente assentada
	# (no meio da tela, com o tamanho dela) e só muda de lugar se um botão do HUD aparecer em cima
	if _tat_box.size.x <= 0.0 or (now >= _tat_ms and _tat_drag.is_empty()):
		var vs := get_viewport_rect().size
		var L: Dictionary = gun.scope_lens
		var r0 := vs.y * float(L.get("lh", gun.SCOPE_LENS_H))
		var ring := r0 * TAT_RING
		if L.has("aro_x") and float(L.r) > 1.0:
			ring = (float(L.c.x) - float(L.aro_x)) / float(L.r) * r0      # a mesma conta com a luneta assentada
		var nb := _tat_place(vs * 0.5, r0, ring)
		if _tat_box.size.x <= 0.0 or nb.position.distance_to(_tat_box.position) > 2.0 or absf(nb.size.y - _tat_box.size.y) > 2.0:
			_tat_box = nb
		_tat_ms = now + 500
	var bx := _tat_box
	var z: float = gun.zoom()
	var on := not _tat_drag.is_empty()
	var body := Rect2(bx.position, Vector2(TAT_W, bx.size.y))
	# corpo: cápsula escura com borda clara, como os botões do HUD (azul enquanto o dedo está nela)
	if _tat_sb2 == null:
		_tat_sb2 = StyleBoxFlat.new()
		_tat_sb2.set_corner_radius_all(int(TAT_W * 0.5))
		_tat_sb2.set_border_width_all(2)
		_tat_sb2.anti_aliasing = true
	_tat_sb2.bg_color = Color(0.07, 0.09, 0.11, 0.62 * a)
	var bc := TAT_HUD if on else Color(1.0, 1.0, 1.0)
	_tat_sb2.border_color = Color(bc.r, bc.g, bc.b, (0.9 if on else 0.42) * a)
	draw_style_box(_tat_sb2, body)
	# a engrenagem de lado: faixas de metal que rolam com a aproximação (mais juntas e escuras nas pontas, como um
	# cilindro girando, com o brilho no meio)
	var f := Rect2(body.position + Vector2(8.0, 28.0), Vector2(TAT_W - 16.0, body.size.y - 56.0))
	draw_rect(f, Color(0.02, 0.03, 0.04, 0.8 * a))
	var R := f.size.y * 0.5
	var cy := f.get_center().y
	var dth := PI / 18.0
	var th0 := fposmod(z * _tat_len(bx) / (TAT_Z1 - TAT_Z0) / R, dth)    # gira junto com o dedo
	for i in range(-10, 11):
		var th := th0 + float(i) * dth
		if th <= -PI * 0.5 or th >= PI * 0.5:
			continue
		var y := cy - R * sin(th)
		var cs := cos(th)
		var tw := maxf(1.0, 3.4 * cs)
		draw_line(Vector2(f.position.x, y), Vector2(f.end.x, y), Color(0.8, 0.86, 0.9, (0.18 + 0.7 * cs) * a), tw)
		draw_line(Vector2(f.position.x, y + tw * 0.5 + 0.8), Vector2(f.end.x, y + tw * 0.5 + 0.8),
			Color(0.0, 0.0, 0.0, 0.55 * cs * a), 1.0)
	var dk := Color(0.0, 0.0, 0.0, 0.6 * a)
	var cl := Color(0.0, 0.0, 0.0, 0.0)
	var h3 := f.size.y * 0.3
	draw_polygon(PackedVector2Array([f.position, Vector2(f.end.x, f.position.y), Vector2(f.end.x, f.position.y + h3),
		Vector2(f.position.x, f.position.y + h3)]), PackedColorArray([dk, dk, cl, cl]))
	draw_polygon(PackedVector2Array([Vector2(f.position.x, f.end.y - h3), Vector2(f.end.x, f.end.y - h3), f.end,
		Vector2(f.position.x, f.end.y)]), PackedColorArray([cl, cl, dk, dk]))
	var hl := Color(1.0, 1.0, 1.0, 0.08 * a)            # brilho do metal no meio do cilindro
	var hb := f.size.y * 0.16
	draw_polygon(PackedVector2Array([Vector2(f.position.x, cy - hb), Vector2(f.end.x, cy - hb), Vector2(f.end.x, cy),
		Vector2(f.position.x, cy)]), PackedColorArray([cl, cl, hl, hl]))
	draw_polygon(PackedVector2Array([Vector2(f.position.x, cy), Vector2(f.end.x, cy), Vector2(f.end.x, cy + hb),
		Vector2(f.position.x, cy + hb)]), PackedColorArray([hl, hl, cl, cl]))
	draw_line(Vector2(f.end.x + 1.5, f.position.y + 6.0), Vector2(f.end.x + 1.5, f.end.y - 6.0),
		Color(TAT_HUD.r, TAT_HUD.g, TAT_HUD.b, (0.8 if on else 0.4) * a), 1.5)
	# + em cima e - embaixo (apagados no limite)
	var ix := body.get_center().x
	var cp := Vector2(ix, body.position.y + 14.0)
	var cm := Vector2(ix, body.end.y - 14.0)
	var c_up := Color(1.0, 1.0, 1.0, (0.92 if z < TAT_Z1 - 0.01 else 0.3) * a)
	var c_dn := Color(1.0, 1.0, 1.0, (0.92 if z > TAT_Z0 + 0.01 else 0.3) * a)
	draw_line(cp - Vector2(6.5, 0.0), cp + Vector2(6.5, 0.0), c_up, 2.4)
	draw_line(cp - Vector2(0.0, 6.5), cp + Vector2(0.0, 6.5), c_up, 2.4)
	draw_line(cm - Vector2(6.5, 0.0), cm + Vector2(6.5, 0.0), c_dn, 2.4)
	# escala: trilho com a parte até a aproximação atual acesa, riscos de 2x a 10x e os números 2x, 4x, 6x, 8x e 10x
	var sx := body.end.x + 10.0
	var y2 := _tat_y(bx, TAT_Z0)
	var y8 := _tat_y(bx, TAT_Z1)
	var yz := _tat_y(bx, z)
	var sh := Color(0.0, 0.0, 0.0, 0.45 * a)
	if _tat_sb3 == null:
		_tat_sb3 = StyleBoxFlat.new()
		_tat_sb3.set_corner_radius_all(8)
		_tat_sb3.anti_aliasing = true
	_tat_sb3.bg_color = Color(0.02, 0.05, 0.07, 0.36 * a)      # placa escura atrás da escala: lê no céu claro
	draw_style_box(_tat_sb3, Rect2(Vector2(body.end.x + 3.0, y8 - 16.0), Vector2(bx.end.x - body.end.x - 3.0, y2 - y8 + 32.0)))
	draw_line(Vector2(sx, y2), Vector2(sx, y8), sh, 4.0)
	draw_line(Vector2(sx, y2), Vector2(sx, y8), Color(1.0, 1.0, 1.0, 0.35 * a), 2.0)
	draw_line(Vector2(sx, y2), Vector2(sx, yz), Color(TAT_HUD.r, TAT_HUD.g, TAT_HUD.b, 0.95 * a), 3.0)
	var fl := 17
	for m in range(2, 11):
		var y := _tat_y(bx, float(m))
		var big := m % 2 == 0
		var tl := 12.0 if big else 6.0
		draw_line(Vector2(sx, y), Vector2(sx + tl, y), sh, 4.0 if big else 3.0)
		draw_line(Vector2(sx, y), Vector2(sx + tl, y), Color(1.0, 1.0, 1.0, (0.95 if big else 0.6) * a), 2.0 if big else 1.4)
		if big:
			var t := "%dx" % m
			var perto := absf(z - float(m)) < 0.25
			var tc := TAT_HUD if perto else Color(1.0, 1.0, 1.0)
			var p := Vector2(sx + 16.0, y + float(fl) * 0.36)
			draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fl, 6, Color(0.0, 0.0, 0.0, 0.85 * a))
			draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fl, Color(tc.r, tc.g, tc.b, (1.0 if perto else 0.88) * a))
	# ponteiro do valor atual
	var pc := Color(TAT_HUD.r, TAT_HUD.g, TAT_HUD.b, a)
	draw_colored_polygon(PackedVector2Array([Vector2(sx - 1.0, yz), Vector2(sx - 9.0, yz - 6.0), Vector2(sx - 9.0, yz + 6.0)]), pc)
	draw_circle(Vector2(sx, yz), 3.2, pc)

## toque na roda (hud.gd): só com a luneta tática aberta, e nunca em cima de um botão do HUD
func _tat_hit(pos: Vector2) -> Dictionary:
	if not _tat_open() or _tat_box.size.x <= 0.0 or not _tat_box.grow(14.0).has_point(pos):
		return {}
	for rc in _tat_btns():
		if (rc as Rect2).grow(4.0).has_point(pos):
			return {}
	return {"c": self, "down_at": _tat_down, "drag": _tat_move, "up_at": _tat_up}

func _tat_down(p: Vector2) -> void:
	_tat_drag = {"y": p.y, "z": gun.zoom_var, "p0": p, "mov": false}

func _tat_move(p: Vector2) -> void:
	if _tat_drag.is_empty() or not _tat_open():
		return
	if not bool(_tat_drag.mov) and p.distance_to(_tat_drag.p0) <= 10.0:
		return
	_tat_drag.mov = true
	var z0: float = gun.zoom_var
	gun.set_zoom_var(float(_tat_drag.z) + (float(_tat_drag.y) - p.y) / _tat_len(_tat_box) * (TAT_Z1 - TAT_Z0))
	_tat_detent(z0, gun.zoom_var)

func _tat_up(p: Vector2) -> void:
	if _tat_drag.is_empty():
		return
	var mov: bool = _tat_drag.mov
	_tat_drag = {}
	if not _tat_open():
		return
	var z0: float = gun.zoom_var
	if not mov:
		var na_roda := p.x <= _tat_box.position.x + TAT_W + 4.0    # o + e o - ficam no corpo da roda, não na escala
		if na_roda and p.y < _tat_box.position.y + 30.0:
			gun.set_zoom_var(floorf(z0 + 0.01) + 1.0)      # o +: mais 1x
		elif na_roda and p.y > _tat_box.end.y - 30.0:
			gun.set_zoom_var(ceilf(z0 - 0.01) - 1.0)       # o -: menos 1x
		else:
			# pula para a marca (2x, 4x, 6x, 8x ou 10x) mais perto do dedo
			var best := -1.0
			var bd := 34.0
			for m in [2.0, 4.0, 6.0, 8.0, 10.0]:
				var dy := absf(_tat_y(_tat_box, float(m)) - p.y)
				if dy < bd:
					bd = dy
					best = float(m)
			if best > 0.0:
				gun.set_zoom_var(best)
	elif absf(z0 - roundf(z0)) < 0.12:
		gun.set_zoom_var(roundf(z0))                       # soltou bem perto de um número inteiro: encaixa nele
	_tat_detent(z0, gun.zoom_var)

## clique de engrenagem a cada número inteiro que a aproximação passa
func _tat_detent(z0: float, z1: float) -> void:
	if floorf(z0 + 0.001) == floorf(z1 + 0.001):
		return
	if _tat_snd == null:
		_tat_snd = AudioStreamPlayer.new()
		_tat_snd.stream = _tat_click()
		_tat_snd.volume_db = -12.0
		_tat_snd.bus = &"Interface" if AudioServer.get_bus_index(&"Interface") >= 0 else &"Master"
		add_child(_tat_snd)
	_tat_snd.pitch_scale = randf_range(0.96, 1.05)
	_tat_snd.play()

## o clique (feito aqui: um estalo curto de metal, 35 ms)
static func _tat_click() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.035)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.5
		var v := lp * 0.55 * exp(-t * 190.0) + sin(TAU * 3300.0 * t) * 0.55 * exp(-t * 260.0) \
			+ sin(TAU * 5200.0 * t) * 0.28 * exp(-t * 420.0)
		data.encode_s16(i * 2, int(clampf(v * 0.85, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w

## bússola no alto: faixa que corre com a câmera (N, NE, L, SE, S, SO, O, NO, números a cada 15 graus),
## o rumo em graus embaixo do ponteiro e marcadores de parceiros, marcação do mapa e itens marcados
var _tat_aberta := false      # luneta tática aberta (_draw_dz): a bússola não desenha o rumo em cima do corpo dela
func _draw_compass(vs: Vector2) -> void:
	var mm = hud.get("minimap")
	if mm and mm.get("big") and mm.big.visible:
		return
	var w := clampf(vs.x - 1000.0, 280.0, 460.0)
	var cx := vs.x * 0.5
	var top := 8.0
	var h := 30.0
	var ppd := 3.2                                   # pixels por grau
	var head := fposmod(rad_to_deg(-player.yaw), 360.0)
	var x0 := cx - w * 0.5
	# (o fundo com as pontas sumindo é a camada de baixo: _draw_compass_bg)
	var span := w * 0.5 / ppd
	var d0 := int(floor((head - span) / 5.0)) * 5
	var names: Dictionary = COMPASS_NAMES if LG.atual == "pt" else (COMPASS_EO if LG.atual in ["es", "fr"] else COMPASS_EW)
	var d := d0
	while d <= head + span:
		var x := cx + (float(d) - head) * ppd
		var dd := posmod(d, 360)
		var fade := clampf(1.0 - absf(x - cx) / (w * 0.5), 0.0, 1.0)
		var a := clampf(fade * 1.8, 0.0, 1.0)
		if names.has(dd):
			var nm: String = names[dd]
			var col := Color(0.95, 0.2, 0.18, a) if dd == 0 else Color(1, 1, 1, a)
			var tw := _tw(nm, 18)
			_cv.draw_string(font, Vector2(x - tw * 0.5, top + 21), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
		elif dd % 15 == 0:
			var t := _deg_s(dd)
			var tw2 := _tw(t, 12)
			_cv.draw_string(font, Vector2(x - tw2 * 0.5, top + 19), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, a * 0.75))
		else:
			_cv.draw_line(Vector2(x, top + h - 9), Vector2(x, top + h - 3), Color(1, 1, 1, a * 0.55), 1.5)
		d += 5
	# marcadores: direção de cada coisa a partir do jogador
	var p: Vector3 = player.global_position
	var marks := []
	if mm:
		if mm.mark != Vector3.INF:
			marks.append([mm.mark, Color(1.0, 0.82, 0.2), 0])
		var M: Array = mm._mates()
		for e in M:
			if not e.dead and e.pos != Vector3.INF:
				marks.append([e.pos, mm.num_col(int(e.n)), int(e.n)])
		for pg in mm._pings():
			marks.append([pg.pos, Color(0.95, 0.22, 0.2) if String(pg.get("type", "")) == "enemy" else mm._ping_col(pg, M), -1])
	for mk in marks:
		var q: Vector3 = mk[0]
		var v := Vector2(q.x - p.x, q.z - p.z)
		if v.length() < 1.0:
			continue
		var bd := fposmod(rad_to_deg(atan2(v.x, -v.y)), 360.0)
		var rel := fposmod(bd - head + 180.0, 360.0) - 180.0
		var mx := clampf(cx + rel * ppd, x0 + 8.0, x0 + w - 8.0)
		var mc: Color = mk[1]
		var my := top + h + 7.0
		if int(mk[2]) > 0:
			_cv.draw_circle(Vector2(mx, my), 6.0, mc)
			_cv.draw_string(font, Vector2(mx - 3.5, my + 4.5), str(mk[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0))
		else:
			_cv.draw_colored_polygon(PackedVector2Array([Vector2(mx, my - 6), Vector2(mx + 5, my), Vector2(mx, my + 6), Vector2(mx - 5, my)]), mc)
	# tiros ouvidos (tiros.gd): brilho na cor do tiro em cima da bússola, na direção de onde veio, e o clarão embaixo
	# (cresce quando aparece). Atrás (fora da bússola): o clarão fica na ponta, com a setinha para o lado de virar
	var tr = _tiros_no()
	if tr != null:
		var ty := top + h + 7.0
		for m in tr.marcas():
			var tq: Vector3 = m.p
			var tv := Vector2(tq.x - p.x, tq.z - p.z)
			if tv.length() < 1.0:
				continue
			var tb := fposmod(rad_to_deg(atan2(tv.x, -tv.y)), 360.0)
			var trl := fposmod(tb - head + 180.0, 360.0) - 180.0
			var tx := cx + trl * ppd
			var dentro := tx > x0 + 10.0 and tx < x0 + w - 10.0
			tx = clampf(tx, x0 + 10.0, x0 + w - 10.0)
			var ta := float(m.a)
			var tc: Color = TIROS.COR_SIL if bool(m.sil) else TIROS.COR
			if dentro:
				_cv.draw_rect(Rect2(tx - 7.0, top + 3.0, 14.0, h - 6.0), Color(tc, 0.16 * ta))
				_cv.draw_rect(Rect2(tx - 3.5, top + 3.0, 7.0, h - 6.0), Color(tc, 0.3 * ta))
				_cv.draw_rect(Rect2(tx - 1.25, top + 3.0, 2.5, h - 6.0), Color(tc, 0.9 * ta))
			else:
				var sx := -1.0 if trl < 0.0 else 1.0
				_cv.draw_colored_polygon(PackedVector2Array([Vector2(tx + sx * 14.0, ty), Vector2(tx + sx * 8.5, ty - 5.0), Vector2(tx + sx * 8.5, ty + 5.0)]), Color(tc, ta))
			var pu := float(m.pu)
			TIROS.icone(_cv, Vector2(tx, ty), 6.5 * (1.0 + 0.5 * (1.0 - pu) if pu >= 0.0 else 1.0), m)
	# ponteiro e rumo em graus (com a luneta tática aberta o rumo sai: o corpo dela e a telinha sobem até ali)
	_cv.draw_colored_polygon(PackedVector2Array([Vector2(cx - 6, top - 2), Vector2(cx + 6, top - 2), Vector2(cx, top + 6)]), Color(1, 1, 1))
	if _tat_aberta:
		return
	var hs := "%d°" % (int(round(head)) % 360)
	var hw := _tw(hs, 15)
	var hb := Rect2(cx - hw * 0.5 - 8, top + h + 16, hw + 16, 20)
	_cv.draw_rect(hb, Color(0.03, 0.035, 0.045, 0.6))
	_cv.draw_string(font, Vector2(cx - hw * 0.5, hb.position.y + 15), hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))

## as marcas de tiro da partida (main.gd: tiros); null fora da partida
var _tiros_ref: Node = null
func _tiros_no() -> Node:
	if _tiros_ref == null or not is_instance_valid(_tiros_ref):
		var m = player.get_parent() if player else null
		var t = m.get("tiros") if m else null
		_tiros_ref = t if t is Node else null
	return _tiros_ref

func _tem_tiros() -> bool:
	var tr = _tiros_no()
	return tr != null and not (tr.lista as Array).is_empty()

## fundo da bússola, com as pontas sumindo (camada própria, embaixo da bússola: só depende da largura da tela)
func _draw_compass_bg(vs: Vector2) -> void:
	var mm = hud.get("minimap")
	if mm and mm.get("big") and mm.big.visible:
		return
	var w := clampf(vs.x - 1000.0, 280.0, 460.0)
	var cx := vs.x * 0.5
	var top := 8.0
	var h := 30.0
	var x0 := cx - w * 0.5
	var n := 12
	for i in n:
		var a0 := float(i) / n
		var edge: float = minf(a0, 1.0 - a0 - 1.0 / n) * 2.0
		_cv.draw_rect(Rect2(x0 + w * a0, top, w / n + 0.5, h), Color(0.03, 0.035, 0.045, 0.42 * clampf(edge * 2.2 + 0.25, 0.0, 1.0)))

const COMPASS_NAMES := {0: "N", 45: "NE", 90: "L", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}
const COMPASS_EO := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}
const COMPASS_EW := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
const LG := preload("res://scripts/lang.gd")
var _degs := {}
func _deg_s(d: int) -> String:
	var t = _degs.get(d)
	if t == null:
		t = str(d)
		_degs[d] = t
	return t

## largura de um texto (medir a fonte a cada quadro pesava; os textos se repetem)
var _tws := {}
func _tw(t: String, sz: int) -> float:
	var dd: Dictionary
	if _tws.has(sz):
		dd = _tws[sz]
	else:
		dd = {}
		_tws[sz] = dd
	var w = dd.get(t)
	if w == null:
		w = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		dd[t] = w
	return w

## bonequinho (vivos) e mira (abates) com os números
func _draw_counts(vs: Vector2) -> void:
	var par: Node = player.get_parent()
	var bt = par.get("bots") if par else null
	var nt = par.get("net") if par else null
	var alive := 0
	var kills := 0
	if nt:
		alive = nt.count()             # Vila online: quantos estão na Vila e os seus abates
		kills = nt.kills
		_draw_feed(vs)
	elif par and par.get("zone") != null:
		_draw_feed(vs)
		_draw_zone(vs, par.zone)
		alive = int(bt.alive) + (0 if player.dead else 1)
		var mnt = par.get("mnet")
		if mnt:
			for pid in mnt.peers:
				if not mnt.peers[pid].dead:
					alive += 1
			if mnt.has_method("foes_alive"):
				alive += mnt.foes_alive()
		kills = int(bt.kills)
	elif bt == null or (bt.list as Array).is_empty():
		return                         # Campo de Treino: sem vivos/abates
	else:
		alive = int(bt.alive) + (0 if player.dead else 1)
		kills = int(bt.kills)
	var y := 34.0
	var x := 150.0                     # canto de cima à esquerda (moedas, vivos e abates); a equipe fica embaixo
	var bg := Color(0.05, 0.06, 0.08, 0.5)
	_cv.draw_rect(Rect2(x - 10, y - 20, 96, 40), bg)
	_cv.draw_rect(Rect2(x + 96, y - 20, 96, 40), bg)
	# moedas DZ (à esquerda dos vivos): a moeda do jogo + quanto tem
	if _coin == null:
		_coin = load("res://assets/ui/moeda_dz.png")
	var cw := 118.0
	_cv.draw_rect(Rect2(x - 16 - cw, y - 20, cw, 40), bg)
	_cv.draw_texture_rect(_coin, Rect2(x - 12 - cw, y - 16, 32, 32), false)
	_cv.draw_string(font, Vector2(x - 12 - cw + 38, y + 9), str(player.inv.count("moedas")), HORIZONTAL_ALIGNMENT_LEFT, cw - 44, 24, YEL)
	var w := Color(1, 1, 1, 0.95)
	# vivos: pessoa
	_cv.draw_circle(Vector2(x + 8, y - 8), 5.0, w)
	_cv.draw_colored_polygon(PackedVector2Array([Vector2(x, y + 12), Vector2(x + 1, y + 1), Vector2(x + 8, y - 2), Vector2(x + 15, y + 1), Vector2(x + 16, y + 12)]), w)
	_cv.draw_string(font, Vector2(x + 26, y + 9), str(alive), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, w)
	# abates: mira
	var kc := Vector2(x + 114, y)
	_cv.draw_arc(kc, 9.0, 0, TAU, 24, w, 2.4, true)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var dv: Vector2 = d
		_cv.draw_line(kc + dv * 5.0, kc + dv * 13.0, w, 2.4)
	_cv.draw_string(font, Vector2(x + 132, y + 9), str(kills), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, YEL if kills > 0 else w)

## zona (canto de cima, embaixo dos contadores): círculo azul + tempo; vermelho e com a distância quando está fora
func _draw_zone(vs: Vector2, z) -> void:
	# embaixo do minimapa, no meio dele (no lugar e no tamanho do Editar HUD); sem espaço embaixo, em cima dele
	var mr := _mini_rect(vs)
	var x := clampf(mr.get_center().x - 105.0, 4.0, maxf(4.0, vs.x - 214.0))
	var y := mr.end.y + 20.0
	if y + 20.0 > vs.y:
		y = mr.position.y - 20.0
	var out: bool = z.outside(player.global_position) and player.air == DZPlayer.Air.NONE
	var col := Color(1.0, 0.35, 0.3) if out else (YEL if z.closing else Color(1, 1, 1, 0.95))
	_cv.draw_rect(Rect2(x, y - 16, 210, 32), Color(0.05, 0.06, 0.08, 0.5))
	var c := Vector2(x + 18, y)
	_cv.draw_arc(c, 10.0, 0, TAU, 28, Color(0.25, 0.6, 1.0), 2.6, true)
	if z.closing:
		_cv.draw_arc(c, 5.0, 0, TAU, 20, Color(0.25, 0.6, 1.0), 2.0, true)
	var s := int(ceil(z.left))
	var txt := "%d:%02d" % [s / 60, s % 60] if z.phase < 6 else "--"
	_cv.draw_string(font, Vector2(x + 36, y + 8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
	if out:
		var p: Vector3 = player.global_position
		var d := Vector2(p.x - z.center.x, p.z - z.center.y).length() - float(z.radius)
		_cv.draw_string(font, Vector2(x + 104, y + 8), Game.t("%d m") % int(d), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)

## abates da Vila (canto de cima): mira + nome; amarelo = você derrubou, vermelho = derrubaram você
func _draw_feed(vs: Vector2) -> void:
	var now := _now_ms
	while not _feed.is_empty() and now - int(_feed[0][2]) > 5000:
		_feed.pop_front()
	var y := 96.0
	for e in _feed.slice(-4):
		var col := YEL if e[1] else Color(0.95, 0.3, 0.25)
		var x := 26.0
		_cv.draw_rect(Rect2(x - 10, y - 18, 290, 26), Color(0.05, 0.06, 0.08, 0.5))
		var kc := Vector2(x + 4, y - 5)
		_cv.draw_arc(kc, 7.0, 0, TAU, 20, col, 2.0, true)
		_cv.draw_line(kc - Vector2(10, 0), kc + Vector2(10, 0), col, 2.0)
		_cv.draw_line(kc - Vector2(0, 10), kc + Vector2(0, 10), col, 2.0)
		_cv.draw_string(font, Vector2(x + 20, y + 1), String(e[0]), HORIZONTAL_ALIGNMENT_LEFT, 250, 17, col)
		y += 30.0

## vida (energia em amarelo), capacete/colete e o anel de quem está usando um kit
func _draw_status(vs: Vector2, c: Vector2) -> void:
	var w := 426.0
	var p := Vector2(c.x - w * 0.5, vs.y - 22.0)
	_cv.draw_rect(Rect2(p - Vector2(2, 2), Vector2(w + 4, 14)), Color(0, 0, 0, 0.45))
	var hpk: float = clampf(player.hp / 100.0, 0.0, 1.0)
	var hcol := Color(0.96, 0.96, 0.96) if hpk > 0.3 else Color(0.92, 0.2, 0.15)
	if player.downed:
		hpk = clampf(player.down_hp / 100.0, 0.0, 1.0)      # caído: a barra vermelha é o sangramento
		hcol = Color(0.85, 0.12, 0.1)
	_cv.draw_rect(Rect2(p, Vector2(w * hpk, 10)), hcol)
	# caído: faixa CAÍDO embaixo do meio da tela (mesmo estilo do painel do veículo), com o sangramento embaixo do texto
	if player.downed and not player.dead:
		var dtx: String = Game.t("Caído").to_upper()
		var dft: Font = Game.font_title if Game.font_title else font
		var dtw: float = dft.get_string_size(dtx, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var dbw: float = maxf(190.0, dtw + 70.0)
		var dr := Rect2(c.x - dbw * 0.5, c.y + 56.0, dbw, 42.0)
		var ch := 9.0
		_cv.draw_colored_polygon(PackedVector2Array([dr.position + Vector2(ch, 0), Vector2(dr.end.x, dr.position.y),
			Vector2(dr.end.x, dr.end.y - ch), Vector2(dr.end.x - ch, dr.end.y), Vector2(dr.position.x, dr.end.y),
			Vector2(dr.position.x, dr.position.y + ch)]), Color(0.035, 0.045, 0.06, 0.62))
		_cv.draw_rect(Rect2(dr.position.x, dr.position.y + ch, 4.0, dr.size.y - ch), Color(0.92, 0.2, 0.15))
		_cv.draw_string(dft, Vector2(dr.position.x, dr.position.y + 28.0), dtx, HORIZONTAL_ALIGNMENT_CENTER, dbw, 24, Color(1.0, 0.45, 0.4))
		var dk: float = clampf(player.down_hp / 100.0, 0.0, 1.0)
		_cv.draw_rect(Rect2(dr.position.x + 14.0, dr.end.y - 7.0, dbw - 28.0, 3.0), Color(1, 1, 1, 0.15))
		_cv.draw_rect(Rect2(dr.position.x + 14.0, dr.end.y - 7.0, (dbw - 28.0) * dk, 3.0), Color(0.92, 0.2, 0.15))
	# reanimando alguém ou sendo reanimado: barra de progresso
	var rk := 0.0
	var mn: Node = player.get_parent()
	if player.downed:
		rk = player.revive_p
	elif player.reviving != null and mn and mn.get("_rev_b") != null:
		rk = float(mn._rev_b.rev_p)
	if rk > 0.0:
		var bw := 300.0
		var bp := Vector2(c.x - bw * 0.5, c.y + 110.0)
		_cv.draw_rect(Rect2(bp - Vector2(3, 3), Vector2(bw + 6, 20)), Color(0, 0, 0, 0.5))
		_cv.draw_rect(Rect2(bp, Vector2(bw * rk, 14)), Color(0.35, 0.85, 0.45))
		var cx := bp + Vector2(-26, 7)
		_cv.draw_rect(Rect2(cx - Vector2(3, 9), Vector2(6, 18)), Color.WHITE)
		_cv.draw_rect(Rect2(cx - Vector2(9, 3), Vector2(18, 6)), Color.WHITE)
	if player.boost > 0.0:
		_cv.draw_rect(Rect2(p + Vector2(0, -7), Vector2(w * player.boost / 100.0, 4)), YEL)
	# fôlego (nadando embaixo d'água): barra azul em cima da vida; acabando, fica vermelha
	if player.swim and (player.swim.active or player.swim.breath < 0.999) and player.swim.breath < 0.999:
		var bk: float = player.swim.breath
		var bp := p + Vector2(w * 0.25, -20)
		_cv.draw_rect(Rect2(bp - Vector2(2, 2), Vector2(w * 0.5 + 4, 10)), Color(0, 0, 0, 0.45))
		_cv.draw_rect(Rect2(bp, Vector2(w * 0.5 * bk, 6)), Color(0.35, 0.8, 1.0) if bk > 0.25 else Color(0.95, 0.3, 0.25))
	# capacete e colete (à esquerda da vida)
	var ix := p.x - 70.0
	for e in [[player.inv.helmet, player.inv.helmet_hp], [player.inv.vest, player.inv.vest_hp]]:
		var key: String = e[0]
		if key != "":
			var tex := _icon(key)
			_cv.draw_rect(Rect2(ix, vs.y - 32.0, 30, 30), Color(0, 0, 0, 0.45))
			if tex:
				_cv.draw_texture_rect(tex, Rect2(ix, vs.y - 32.0, 30, 30), false)
			var k: float = clampf(float(e[1]) / maxf(1.0, float(DZItems.ITEMS[key].hp)), 0.0, 1.0)
			_cv.draw_rect(Rect2(ix, vs.y - 3.0, 30.0 * k, 3), Color(0.95, 0.95, 0.95) if k > 0.3 else Color(0.92, 0.2, 0.15))
			_cv.draw_string(font, Vector2(ix + 21, vs.y - 21.0), str(int(DZItems.ITEMS[key].lv)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, YEL)
		ix += 34.0

# ---------------- Contra Squad: placar no alto ----------------
## [placar vermelho] rodada + tempo [placar amarelo]; embaixo de cada um, uma bolinha por jogador
## (cheia = de pé, vazada = caído, apagada = fora); você tem um anel branco
func _draw_cs(vs: Vector2, ct) -> void:
	_draw_feed(vs)
	if ct.state == "fight":
		_draw_zone(vs, ct.zone)
	var cx := vs.x * 0.5
	var top := 8.0
	var bw := 78.0
	var mw := 124.0
	var h := 50.0
	var dark := Color(0.04, 0.05, 0.07, 0.72)
	_cv.draw_rect(Rect2(cx - mw * 0.5, top, mw, h), dark)
	for i in 2:
		var col: Color = ct.COLS[i]
		var x: float = cx - mw * 0.5 - bw if i == 0 else cx + mw * 0.5
		_cv.draw_rect(Rect2(x, top, bw, h), Color(col.r * 0.85, col.g * 0.85, col.b * 0.85, 0.9))
		var sc := str(int(ct.score[i]))
		_cv.draw_string(font, Vector2(x, top + 38), sc, HORIZONTAL_ALIGNMENT_CENTER, bw, 36, Color(0.08, 0.06, 0.05) if i == 1 else Color.WHITE)
		# jogadores
		var R: Array = ct.roster(i)
		var n := R.size()
		var gap := 22.0
		var x0: float = x + bw * 0.5 - gap * float(n - 1) * 0.5
		for k in n:
			var e: Dictionary = R[k]
			var p := Vector2(x0 + gap * k, top + h + 16)
			var stt := int(e.st)
			if stt == 0:
				_cv.draw_circle(p, 7.0, col)
			elif stt == 1:
				_cv.draw_arc(p, 6.0, 0, TAU, 20, col, 2.4, true)
			else:
				_cv.draw_circle(p, 7.0, Color(0.3, 0.3, 0.32, 0.7))
			if bool(e.me):
				_cv.draw_arc(p, 10.0, 0, TAU, 24, Color(1, 1, 1, 0.95), 2.0, true)
	# meio: rodada e relógio (compra = amarelo, luta = branco)
	if ct.state == "wait":
		_draw_cs_espera(vs, ct, top + h + 34.0)
	elif int(ct.round_n) > 0:
		_cv.draw_string(font, Vector2(cx - mw * 0.5, top + 20), Game.t("R%d") % int(ct.round_n), HORIZONTAL_ALIGNMENT_CENTER, mw, 18, Color(1, 1, 1, 0.7))
		var s := int(ceil(ct.clock()))
		var tc: Color = YEL if ct.state == "prep" else Color.WHITE
		_cv.draw_string(font, Vector2(cx - mw * 0.5, top + 45), "%d:%02d" % [s / 60, s % 60], HORIZONTAL_ALIGNMENT_CENTER, mw, 26, tc)
	# dinheiro da partida (canto de cima à esquerda)
	if _coin == null:
		_coin = load("res://assets/ui/moeda_dz.png")
	var cw := 150.0
	var x2 := 24.0
	_cv.draw_rect(Rect2(x2, top + 6, cw, 40), Color(0.05, 0.06, 0.08, 0.5))
	_cv.draw_texture_rect(_coin, Rect2(x2 + 4, top + 10, 32, 32), false)
	_cv.draw_string(font, Vector2(x2 + 42, top + 35), str(int(ct.cash)), HORIZONTAL_ALIGNMENT_LEFT, cw - 46, 24, YEL)

## (Contra online) antes da 1ª rodada: quantos da partida já carregaram, com três pontinhos andando
func _draw_cs_espera(vs: Vector2, ct, y: float) -> void:
	var ei: Dictionary = ct.espera_info() if ct.has_method("espera_info") else {"n": 1, "total": 1, "s": 0.0}
	var pts := ".".repeat(1 + int(float(ei.get("s", 0.0)) * 2.0) % 3)
	var txt := "%s  %d/%d" % [Game.tu("Aguardando jogadores"), int(ei.get("n", 1)), int(ei.get("total", 1))]
	var tw := minf(vs.x - 40.0, 520.0)
	var x := vs.x * 0.5 - tw * 0.5
	_cv.draw_rect(Rect2(x, y, tw, 50), Color(0.04, 0.05, 0.07, 0.78))
	_cv.draw_rect(Rect2(x, y + 47, tw, 3), YEL)
	_cv.draw_string(font, Vector2(x, y + 34), txt + pts, HORIZONTAL_ALIGNMENT_CENTER, tw, 24, Color.WHITE)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("hud", t0)

func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	_draw_dz()
	preload("res://scripts/perf.gd").add("hud desenho", t0)
