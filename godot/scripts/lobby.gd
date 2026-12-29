## LOBBY — fundo com a arte do heliponto no pôr do sol; o buggy e o helicóptero são os modelos 3D reais do jogo, o personagem 3D grande no centro
## (dá para girar arrastando), perfil no canto de cima, dinheiro e botões à direita, modo de jogo e INICIAR
## embaixo à esquerda, abas embaixo. Tudo com ícones desenhados do jogo (sem emoji).
extends Node3D

var ui: Control
var ch: Node3D
var turn := 0.0
var searching := false
var search_t := 0.0
var _queue: Node                # Contra Squad: procurando outra equipe online (cs_queue.gd)
var _q_info := {}               # partida combinada com a outra equipe
const CS_WAIT := 30.0           # sem adversário nesse tempo: começa com bots no lugar deles
var go_lbl: Label
var mode_name: Label
var mode_line: Label
var mode_state: Label
var mode_img: TextureRect
var coins_lbl: Label
var dz_lbl: Label
var name_lbl: Label
var rank_img: TextureRect     # patente da conta (canto da foto)
var xp_fill: Panel
var _drag := -1
var social: Node                 # amigos, equipe, caixa de mensagens (lobby_social.gd)
var _slots: Array = []           # vagas da equipe (direita)
var _mail_badge: Panel
var wheel: Control               # roda de emotes (tocar no próprio personagem)
var _tap0 := Vector2.ZERO
var _tap_t := 0
var _warm_t := 0.0             # tempo no saguão (o carregamento das telas em segundo plano começa depois)
const DARK := Color(0.04, 0.06, 0.09, 0.72)      # (painéis antigos; o saguão usa o visual de scripts/ui_tema.gd)
const Outfit := preload("res://scripts/outfit.gd")
const RANKS := preload("res://scripts/ranks.gd")
const LKEEP := preload("res://scripts/lobby_keep.gd")
const BANIMENTO := preload("res://scripts/banimento.gd")   # anti-trapaça: conta banida não joga
const Baixar := preload("res://scripts/baixar.gd")
const Nuvem := preload("res://scripts/nuvem.gd")
const Presentes := preload("res://scripts/presentes.gd")
const RTS := preload("res://scripts/rank_temporada.gd")
const CT := preload("res://scripts/cartoes.gd")            # CARTÃO CRIAR SALA (sala personalizada)
const ENT := preload("res://scripts/entradas.gd")          # ENTRADAS na equipe (teletransporte...)
var _entrada_fx: Node = null     # entrada tocando no meu personagem
const PT := preload("res://scripts/pets.gd")
const AGG := preload("res://scripts/aguia_gestos.gd")    # gestos da águia (a roda dela, tocando nela)
const CLA := preload("res://scripts/cla.gd")             # CLÃ (dados e nuvem; a tela é scripts/cla_tela.gd)
const DIARIO := preload("res://scripts/diario.gd")       # PRÊMIO DIÁRIO (calendário de 7 dias; tela diario_tela.gd)
const DZROY := preload("res://scripts/dz_royale/dzr.gd")  # DZ ROYALE (cartões e baús; tela dz_royale/dzr_tela.gd)
var _aguia: Node3D = null        # a águia equipada pousada do meu lado (aguia_pousada.gd)
var _aguia_t := 0.0
var aguia_some := false          # o perfil (profile_screen.gd) põe a dele do outro lado: a do saguão some enquanto ele está aberto
var _ent_aquecido := false       # shaders das entradas já montados neste saguão

# DOWNLOADS (scripts/baixar.gd): a nuvem do canto de cima abre a tela; a foto do modo fica escura enquanto falta o mapa
var _nv_btn: Panel
var _nv_ic: TextureRect
var _nv_bar: Panel               # barrinha do que está baixando agora
var _nv_fill: Panel
var _nv_dot: Panel               # ponto amarelo: falta o mapa ou tem atualização
var _nv_falta := false
var _nv_t := 0.0
var _mode_nuvem = null           # a nuvem por cima da foto do modo (mapa não baixado)
var _mode_nuvem_id := ""
var _mp_antes: Array = []        # mapas que este celular tinha (mudou: avisa a equipe pelo cartão)
var _rq_antes := false           # eu podia jogar a Ranqueada (mudou: avisa a equipe pelo cartão)

var _av_img: TextureRect
var chat: Control                # bate-papo da equipe (lobby_chat.gd)
var invite: CanvasLayer          # tela de AMIGOS (friends_screen.gd)
var _fr_badge: Panel
var _gift_badge: Panel           # quantos presentes faltam resgatar (botão PRESENTE)
var _diario_badge: Panel         # o prêmio diário de hoje está esperando (botão DIÁRIO)
var _cla_badge: Panel            # pedidos, convites e chat do clã ainda não vistos (botão CLÃ)
var _dzr_badge: Panel            # DZ ROYALE: NOVO (nunca aberto) ou quantos cartões dá para usar agora

## escolher a foto de perfil (8 fotos do personagem): salva, mostra no canto e avisa os amigos
func _pick_pic() -> void:
	var m := DZUI.modal(self, "FOTO DE PERFIL")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	(m.list as Control).add_child(grid)
	var cur := int(Game.profile.get("pic", 0))
	for i in 8:
		var cell := Panel.new()
		cell.custom_minimum_size = Vector2(160, 160)
		# a foto escolhida: moldura verde com as cantoneiras (o "selecionado" do visual novo)
		cell.add_theme_stylebox_override("panel", TEMA.caixa_painel("escuro", {"chanfros": [10, 0, 10, 0], "margens": [0, 0],
			"borda": 3.0 if i == cur else 1.0, "cor_borda": TEMA.VERDE_CLARO if i == cur else Color(TEMA.METAL, 0.4),
			"cor_borda_base": TEMA.VERDE_CLARO if i == cur else Color(TEMA.METAL, 0.25), "cantoneira": 14.0 if i == cur else 0.0,
			"cantoneira_larg": 3.0, "cantoneira_dist": -6.0, "cor_cantoneira": TEMA.VERDE_CLARO, "cantoneiras": 15}))
		var tr := TextureRect.new()
		tr.texture = load("res://assets/ui/fotos/foto_%d.jpg" % i)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.position = Vector2(6, 6)
		tr.size = Vector2(148, 148)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(tr)
		grid.add_child(cell)
		var k := i
		var hb := DZUI.hit(cell, func():
			Game.profile.pic = k
			Game.save()
			_av_img.texture = load("res://assets/ui/fotos/foto_%d.jpg" % k)
			var soc: Node = get_tree().root.get_node_or_null("Social")
			if soc:
				soc.publish_card()
			(m.layer as Node).queue_free(), "confirmar")
		TEMA.animar_toque(hb, cell)

func _ready() -> void:
	Game.init()
	_sala_volta()
	Baixar.pausar(false)                      # os downloads andam no saguão (na partida ficam parados)
	get_viewport().disable_3d = false         # o cenário do lobby sempre aparece (o vestuário desliga enquanto aberto)
	Game.music.call_deferred("lobby")     # o carregamento some, intervalo, e o tema entra
	_scene3d()
	# qualidade gráfica (graficos.gd): resolução 3D cheia (a partida não pode deixar reduzida), LOD do saguão, sem MSAA
	# (estraga rosto e cabelo), sombra/brilho/cor do nível. Trocou nas Configurações: graficos_mudou() refaz na hora
	add_to_group(GRAF.GRUPO)
	graficos_mudou()
	pet_changed(false)                        # a águia equipada já aparece pousada do meu lado
	_ui()
	Baixar.atualizar()                        # pergunta ao servidor se tem mapa ou skin nova para baixar
	Baixar.no().mudou.connect(_baixou)
	_mp_antes = Baixar.mapas_ok()
	_rq_antes = RTS.pode_ranqueada()
	_nv_falta = _falta_aviso()
	var wl := CanvasLayer.new()
	wl.layer = 18
	add_child(wl)
	wheel = load("res://scripts/emote_wheel.gd").new()
	wl.add_child(wheel)
	wheel.on_pick = func(id: String):
		if AGG.e_da_aguia(id):
			aguia_emote(id)                  # roda da águia (aguia_gestos.gd)
		else:
			play_emote(id)
	social = load("res://scripts/lobby_social.gd").new()
	add_child(social)
	social.setup(self)
	social.soc.go_cb = func(d: Dictionary): _team_go(d)
	social.soc.on_mode = func(md: Dictionary): _leader_mode(md)
	# bate-papo da equipe (embaixo, no meio)
	chat = load("res://scripts/lobby_chat.gd").new()
	chat.lobby = self
	ui.add_child(chat)
	if chat.get("_bar") is Control:
		_entra(chat.get("_bar"), Vector2(0, 24), 0.1)     # a faixa do bate-papo entra junto com os grupos
	_refresh()
	_ligar_conta.call_deferred()
	_ligar_cla.call_deferred()
	_test_args()
	if BANIMENTO.tela(self) != null:
		return                                    # conta banida (anti-trapaça): só o aviso, sem partida
	# as novidades agora passam na tela de carregamento (scripts/novidades_carga.gd); aqui só a pergunta da partida
	get_tree().create_timer(0.7).timeout.connect(_ao_entrar)

## só no computador (fotos de teste): --vestir, --girar=graus, --inventario, --actshot=arquivo.png
func _test_args() -> void:
	for a in Game.args():
		if a == "--vestir":
			Outfit.apply(ch, "camiseta_deadzone")
		elif a.begins_with("--pescam="):
			var v := a.substr(9).split(",")
			var c1: Camera3D = get_viewport().get_camera_3d()
			c1.fov = 26.0
			Outfit.apply(ch, Outfit.NU)
			var sk: Skeleton3D = ch.find_children("*", "Skeleton3D", true, false)[0]
			var side := "Left" if v.size() > 3 and float(v[3]) > 0.0 else "Right"
			var bi := sk.find_bone(side + "Foot")
			var tgt: Vector3 = sk.global_transform * sk.get_bone_global_pose(bi).origin
			var tb: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "ToeBase")).origin
			tgt = (tgt + tb) * 0.5
			tgt.y = 0.06
			c1.look_at_from_position(tgt + Vector3(float(v[0]), float(v[1]), float(v[2])), tgt)
		elif a == "--pes":
			var c0: Camera3D = get_viewport().get_camera_3d()
			c0.look_at_from_position(Vector3(0.0, 0.42, 1.5), Vector3(0, 0.08, 0))
			c0.fov = 30.0
		elif a.begins_with("--girar="):
			turn = deg_to_rad(float(a.substr(8)))
			ch.rotation.y = turn
		elif a.begins_with("--emote="):
			var eid := a.substr(8)
			get_tree().create_timer(2.0).timeout.connect(func(): play_emote(eid))
		elif a == "--mao":
			var cm: Camera3D = get_viewport().get_camera_3d()
			cm.fov = 34.0
			cm.look_at_from_position(Vector3(-0.2, 1.45, 1.35), Vector3(-0.12, 1.3, 0.1))
		elif a.begins_with("--fotos="):           # teste: --fotos=prefixo,t1,t2,... (segundos depois de 2 s)
			var q := a.substr(8).split(",")
			for k in range(1, q.size()):
				var tt := float(q[k])
				var pre := q[0]
				get_tree().create_timer(2.0 + tt).timeout.connect(func():
					get_viewport().get_texture().get_image().save_png(pre + "%04.1f.png" % tt))
			get_tree().create_timer(2.0 + float(q[q.size() - 1]) + 0.5).timeout.connect(func(): get_tree().quit())
		elif a == "--roda":
			(func(): abrir_roda(); wheel.point(wheel.center + Vector2(0, -160))).call_deferred()
		elif a.begins_with("--anim="):
			var apx: AnimationPlayer = ch.get_node_or_null("DZAnim")
			apx.play(a.substr(7))
			if a.substr(7) in ["GoDown", "ReviveUp"]:
				apx.seek(0.75, true)
				apx.pause()
		elif a == "--perto":
			var c: Camera3D = get_viewport().get_camera_3d()
			c.look_at_from_position(Vector3(0, 1.32, 1.25), Vector3(0, 1.2, 0))
		elif a == "--icone":
			# foto do item: só a camiseta, sem corpo, fundo transparente
			Outfit.apply(ch, "camiseta_deadzone")
			for n in ch.find_children("*", "MeshInstance3D", true, false):
				if n.name == "RB_Body":
					n.visible = false
			for c in get_children():
				if c is CanvasLayer or c is Control:
					c.visible = false
				elif c is Node3D and c != ch and not (c is Light3D) and not (c is Camera3D):
					c.visible = false
			var we: WorldEnvironment = find_children("*", "WorldEnvironment", false, false)[0]
			we.environment.background_mode = Environment.BG_CLEAR_COLOR
			we.environment.ambient_light_color = Color(0.9, 0.85, 0.8)
			we.environment.ambient_light_energy = 0.8
			get_viewport().transparent_bg = true
			var c3: Camera3D = get_viewport().get_camera_3d()
			c3.look_at_from_position(Vector3(0.12, 1.32, 1.55), Vector3(0, 1.16, 0))
			if ui:
				ui.visible = false
		elif a == "--inventario":
			_inventory.call_deferred("roupas")
		elif a.begins_with("--socialteste="):
			add_child(load("res://tools/social_test.gd").new())
		elif a == "--equipar":
			get_tree().create_timer(1.2).timeout.connect(func():
				for b in find_children("*", "Button", true, false):
					var lb: Node = b.get_parent().get_child(0)
					if lb is Label and lb.text == "EQUIPAR":
						b.pressed.emit()
						print("LOBBY equipou: ", Outfit.equipped())
						break)
		elif a.begins_with("--actshot=") and not Array(Game.args()).any(func(x): return String(x).begins_with("--socialteste=")):
			var path := a.substr(10)
			get_tree().create_timer(3.0).timeout.connect(func():
				get_viewport().get_texture().get_image().save_png(path)
				get_tree().quit())

# ---------------- fundo + personagem ----------------
## posição dos veículos 3D (no lugar onde estavam na arte)
const BUGGY_AT := Vector3(-3.7, -0.62, -5.2)
const BUGGY_YAW := 1.3
const HELI_AT := Vector3(8.6, -2.3, -15.5)
const HELI_YAW := -2.05
const GRAF = preload("res://scripts/graficos.gd")
const POSFX = preload("res://scripts/posfx.gd")
var _env3d: Environment
var _key: DirectionalLight3D
var _frio: DirectionalLight3D

## qualidade gráfica do saguão (graficos.gd): mapa e borda da sombra do personagem, resolução 3D (Ultra e Extrema
## desenham maior e reduzem: cabelo, orelha e gola lisos), LOD, brilho, cor e (Ultra/Extrema) nitidez do pós de tela; da Média para cima uma luz fria
## de contorno do lado roxo do céu separa o personagem do fundo. O saguão sempre passa pelo pós-processamento (fundo
## de tela): o brilho não muda de um nível para o outro
func graficos_mudou() -> void:
	var q := GRAF.q()
	# sombra do personagem sempre com a borda suave (dura, o braço levantado vira uma mancha marrom na camiseta)
	GRAF.aplicar_global(q, RenderingServer.SHADOW_QUALITY_SOFT_HIGH)   # borda bem suave (o saguão é leve)
	GRAF.aplicar_viewport(get_viewport(), float(GRAF.de(GRAF.ESCALA_SAGUAO, q)), float(GRAF.de(GRAF.LOD_SAGUAO, q)))
	if _env3d:
		GRAF.aplicar_ambiente(_env3d, null, false, q)
	if _frio:
		_frio.visible = q >= GRAF.MEDIA
	POSFX.ligar(self, q)                    # Ultra/Extrema: nitidez, contraste e vinheta por cima do 3D (posfx.gd)

func _scene3d() -> void:
	var bgl := CanvasLayer.new()
	bgl.layer = -1
	add_child(bgl)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/lobby_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bgl.add_child(bg)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.62, 0.42)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env3d = env
	# sol da arte (atrás, no centro) + luz suave na frente
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.6, 0.28)
	rim.light_energy = 1.8
	add_child(rim)
	rim.look_at_from_position(Vector3(1.0, 2.0, -20), Vector3(0, 0, 0))
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.84, 0.7)
	key.light_energy = 0.75
	key.shadow_enabled = true
	# sombra só do personagem: um mapa só (sem as 4 divisões) e curto — cada divisão desenhava a cena toda de novo
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 6.0
	# sombra no próprio corpo bem leve: o chão do saguão é a mancha redonda (blob), então esta sombra só aparece no
	# personagem, e mais forte o braço levantado virava uma mancha de camuflagem na camiseta
	key.shadow_opacity = 0.15
	add_child(key)
	_key = key
	# contorno frio de trás (o céu roxo da arte), sem sombra: só da Média para cima (graficos_mudou). Fraco, pouco
	# saturado e por trás: forte, pintava meia bochecha de roxo
	var frio := DirectionalLight3D.new()
	frio.light_color = Color(0.72, 0.72, 0.95)
	frio.light_energy = 0.5
	frio.light_specular = 0.15                # sem fio branco brilhando no contorno do rosto
	frio.visible = false
	add_child(frio)
	frio.look_at_from_position(Vector3(-3, 2.5, -9), Vector3(0, 1.2, 0))
	_frio = frio
	key.look_at_from_position(Vector3(3, 5, 6), Vector3(0, 0, 0))
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = 38.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.0, 3.05), Vector3(0, 0.86, 0))
	cam.make_current()
	# chão invisível que só recebe sombra
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0, 0, 0, 0)
	fl.material_override = sm
	add_child(fl)
	var blob := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.3, 0.75)
	blob.mesh = qm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.55))
	g.set_color(1, Color(0, 0, 0, 0))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	bm.albedo_texture = gt
	blob.material_override = bm
	blob.rotation.x = -PI / 2
	blob.position = Vector3(0, 0.005, 0)
	add_child(blob)
	var bug := DZLobbyScene.vehicle("res://assets/vehicles/buggy.glb", 3.9)
	preload("res://scripts/veh_skin.gd").apply_buggy(bug, preload("res://scripts/veh_skin.gd").equipped("carro"))
	_veh["carro"] = bug
	bug.position = BUGGY_AT
	bug.rotation.y = BUGGY_YAW
	add_child(bug)
	var heli := DZLobbyScene.vehicle("res://assets/vehicles/helicopter.glb", 15.0)
	heli.position = HELI_AT
	heli.rotation.y = HELI_YAW
	add_child(heli)
	preload("res://scripts/veh_skin.gd").apply_heli(heli, preload("res://scripts/veh_skin.gd").equipped("heli"))
	_veh["heli"] = heli
	ch = DZChar.make("f" if Game.args().has("--fem") else DZChar.mine())
	add_child(ch)
	Outfit.apply_all(ch)
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap and ap.has_animation("IdleLobby"):
		ap.play("IdleLobby")

## troca o personagem do lobby (tela PERSONAGENS): mesmo lugar e giro, já parado em pé
func set_char(kind: String) -> void:
	if ch and is_instance_valid(ch) and String(ch.get_meta("ch", "m")) == kind:
		return
	var rot := ch.rotation.y if ch else 0.0
	if ch:
		ch.queue_free()
	ch = DZChar.make(kind)
	add_child(ch)
	ch.rotation.y = rot
	Outfit.apply_all(ch)
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap and ap.has_animation("IdleLobby"):
		ap.play("IdleLobby")

var _eat_t := 0
# arrastar no meio da tela gira o personagem; tocar nele abre a roda de emotes (sempre no mesmo lugar, em volta dele);
# tocar na minha águia abre a roda dela (em volta dela)
func _unhandled_input(e: InputEvent) -> void:
	if wheel and wheel.visible:
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
			wheel.pick(e.position)
			_eat_t = Time.get_ticks_msec() + 450     # o resto desse toque (soltar, clique repetido) não reabre a roda
		return
	if Time.get_ticks_msec() < _eat_t and (e is InputEventScreenTouch or e is InputEventMouseButton):
		_tap_t = -100000
		return
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		_tap0 = e.position
		_tap_t = Time.get_ticks_msec()
	elif (e is InputEventScreenTouch or e is InputEventMouseButton) and not e.pressed:
		if e.position.distance_to(_tap0) < 18.0 and Time.get_ticks_msec() - _tap_t < 400 and not entrada_tocando():
			if _on_aguia(e.position):
				abrir_roda_aguia()
			elif _on_me(e.position):
				abrir_roda()
	if e is InputEventScreenTouch:
		_drag = e.index if e.pressed else -1
	elif e is InputEventMouseButton:
		_drag = 0 if e.pressed else -1
	elif (e is InputEventScreenDrag or e is InputEventMouseMotion) and _drag >= 0:
		turn += e.relative.x * 0.012

## a roda dos gestos, sempre no mesmo lugar: em volta do meu personagem (centro na altura do peito)
func abrir_roda() -> void:
	var cam := get_viewport().get_camera_3d()
	var c := get_viewport().get_visible_rect().size * 0.5
	if cam != null and ch != null and is_instance_valid(ch):
		c = cam.unproject_position(ch.global_position + Vector3(0, 1.05, 0))
	wheel.open(c)

## a roda da águia, em volta da minha águia pousada
func abrir_roda_aguia() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not _aguia_pousada():
		return
	var chao: float = ch.global_position.y if ch != null and is_instance_valid(ch) else _aguia.global_position.y
	var base := Vector3(_aguia.global_position.x, chao, _aguia.global_position.z)
	wheel.open_aguia(cam.unproject_position(base + Vector3(0, 0.32, 0)))

## a minha águia está pousada do meu lado, à mostra e parada (pode abrir a roda dela)?
func _aguia_pousada() -> bool:
	if _aguia == null or not is_instance_valid(_aguia) or not _aguia.visible or aguia_some:
		return false
	return int(_aguia.get("st")) == 3        # eagle.gd St.PERCH

## o toque foi em cima da minha águia? (caixa do chão até a cabeça dela, larga para o dedo)
func _on_aguia(p: Vector2) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not _aguia_pousada():
		return false
	var chao: float = ch.global_position.y if ch != null and is_instance_valid(ch) else _aguia.global_position.y
	var base := Vector3(_aguia.global_position.x, chao, _aguia.global_position.z)
	if cam.is_position_behind(base):
		return false
	var pe := cam.unproject_position(base)
	var topo := cam.unproject_position(base + Vector3(0, 0.75, 0))
	var lado := cam.unproject_position(base + cam.global_transform.basis.x * 0.4)
	var hw := maxf(absf(lado.x - pe.x), 64.0)
	var h := maxf(absf(pe.y - topo.y), 130.0)
	return p.x > pe.x - hw and p.x < pe.x + hw and p.y > pe.y - h and p.y < pe.y + 24.0

## gesto da águia escolhido na roda dela: a minha águia faz (aguia_pousada.gd emote) e a equipe vê na águia do meu
## lado no saguão dela
func aguia_emote(id: String) -> void:
	if not AGG.equipado(id) or not _aguia_pousada() or not _aguia.has_method("emote"):
		return
	if not bool(_aguia.call("emote", id)):
		return
	if social and social.soc:
		social.soc.send_emote(id)
	if Game.music != null and Game.music.has_method("duck"):
		Game.music.duck(float(AGG.LIST[id].get("len", 3.5)), 0.3)

## o toque foi em cima do meu personagem?
func _on_me(p: Vector2) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or ch == null:
		return false
	var feet := cam.unproject_position(ch.global_position)
	var head := cam.unproject_position(ch.global_position + Vector3(0, 1.85, 0))
	var w := absf(feet.y - head.y) * 0.24
	return p.x > feet.x - w and p.x < feet.x + w and p.y > head.y and p.y < feet.y

## emote no lobby: toca no personagem e volta para o parado no fim
func play_emote(id: String) -> void:
	var E: Dictionary = load("res://scripts/emotes.gd").LIST.get(id, {})
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if E.is_empty() or ap == null or not ap.has_animation(String(E.clip)) or entrada_tocando():
		return
	ap.play(String(E.clip), 0.3)
	turn = 0.0
	load("res://scripts/emotes.gd").play_sfx(id, ch)
	if social and social.soc:
		social.soc.send_emote(id)              # a equipe vê o gesto no meu personagem no saguão dela
	if Game.music != null and Game.music.has_method("duck"):
		Game.music.duck(float(E.get("len", 3.0)), 0.2)    # gesto: a música do saguão fica bem baixa
	if not ap.animation_finished.is_connected(_emote_done):
		ap.animation_finished.connect(_emote_done)

func _emote_done(n: StringName) -> void:
	if String(n).begins_with("Emote_"):
		(ch.get_node("DZAnim") as AnimationPlayer).play("IdleLobby", 0.45)

# ---------------- ENTRADAS (entradas.gd) ----------------
## o saguão está à mostra (nenhuma tela cheia por cima e o cenário 3D ligado)? As entradas só tocam assim
func livre() -> bool:
	if ui == null or not ui.visible or get_viewport().disable_3d:
		return false
	for c in get_children():
		if c is CanvasLayer and (c as CanvasLayer).visible and (c as CanvasLayer).layer >= 15 and c.get_script() != null:
			return false
	return true

## a entrada no meu personagem (aceitei um convite e entrei na equipe, ou a prévia do inventário); "" = a equipada.
## Devolve se tocou. Enquanto toca, o toque no personagem não abre a roda de gestos
func play_entrada(id := "") -> bool:
	if id == "":
		id = ENT.equipada()
	if id == "" or ch == null or not is_instance_valid(ch) or entrada_tocando():
		return false
	if wheel and wheel.visible:
		wheel.close()
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap and ap.has_animation("IdleLobby") and String(ap.current_animation) != "IdleLobby":
		ap.play("IdleLobby", 0.2)
	load("res://scripts/emotes.gd").stop_sfx(ch)
	turn = 0.0
	ch.rotation.y = 0.0                        # de frente (ele some no começo): o Portal anda para a frente
	_entrada_fx = ENT.tocar(id, self, ch)
	return _entrada_fx != null

func entrada_tocando() -> bool:
	return _entrada_fx != null and is_instance_valid(_entrada_fx)

# ---------------- ÁGUIA (pets.gd) ----------------
## a águia equipada pousada do meu lado (aguia_pousada.gd); tirada no inventário, some. voando: chega voando lá do alto
## quando o saguão estiver à mostra (acabou de equipar ou comprar); ao abrir o saguão ela já está pousada
func pet_changed(voando := true) -> void:
	PT.vigia()                                 # a do passe venceu: o cartão novo vai para a equipe
	var quer: bool = PT.equipada()
	var tem := _aguia != null and is_instance_valid(_aguia)
	if quer and tem:
		_aguia.call("set_skin", PT.skin())     # trocou a comum pela de fogo (ou o contrário): o visual troca na hora
		return
	if quer == tem:
		return
	if tem:
		_aguia.queue_free()
		_aguia = null
		return
	_aguia = load("res://scripts/aguia_pousada.gd").new()
	_aguia.name = "AguiaPousada"
	_aguia.set("dono", func(): return ch if not aguia_some else null)
	_aguia.set("entrada", func(): return entrada_tocando())
	_aguia.set("espera", func(): return not livre())
	_aguia.set("chegar", voando)
	_aguia.set("skin", PT.skin())              # a comum ou a de fogo (aguia_fogo.gd)
	add_child(_aguia)

## monta os shaders das entradas uma vez, logo que o saguão aparece (minúsculos na frente da câmera, meio segundo):
## a primeira entrada não engasga. As faíscas são desenhadas como partículas (multimesh), igual ao aquecer da partida
func _aquecer_entradas() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var mats: Array = ENT.materiais_aquecer()
	mats.append_array(load("res://scripts/gesto_malhas.gd").aquecer_mats())    # holograma, pano e rastro dos gestos
	var af = load("res://scripts/aguia_fogo.gd")
	af.preparar()                                    # Águia de Fogo: as malhas das chamas ficam montadas (vitrine da loja e do inventário)
	mats.append_array(af.aquecer_mats())             # e a pele, as chamas, as brasas e o rastro aquecidos
	for e in mats:
		var m = e[0] if e is Array else e          # [material, true] = desenhado como partícula
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.0004
		var gi: GeometryInstance3D
		if (e is Array and bool(e[1])) or (m is StandardMaterial3D and (m as StandardMaterial3D).billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = q
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			mm.set_instance_color(0, Color.WHITE)
			mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			gi = mmi
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = q
			gi = mi
		gi.name = "AquecerEntrada"
		gi.material_override = m
		gi.position = Vector3(0, 0, -0.6)
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(gi)
		get_tree().create_timer(0.5).timeout.connect(gi.queue_free)

# ---------------- interface ----------------
## Visual do saguão (scripts/ui_tema.gd): zonas presas às bordas e o meio livre para o personagem. Em cima à esquerda
## a placa do jogador e o cartão do DZ ROYALE; em cima à direita UMA barra (moedas e ícones na mesma altura); à
## esquerda o menu (LOJA ... CLÃ); à direita as vagas da equipe; embaixo à esquerda o bloco da partida (modo em cima,
## INICIAR e SALAS embaixo); embaixo à direita a doca (INVENTÁRIO, ARMAS, PERSONAGEM, PET) com o DIÁRIO em cima.
## Medidas no canvas de 720 de altura; na tela larga os grupos ficam nos cantos e só o meio cresce.
const TEMA = preload("res://scripts/ui_tema.gd")
const BORDA := 40.0              # margem dos lados da tela: nem os cantos bem arredondados (raio até ~92 no canvas de
                                 # 720) raspam a ponta quadrada da engrenagem e do INICIAR
const FOLGA_RECORTE := 8.0       # do lado do recorte da câmera: a área segura dele + esta folga
const FOLGA_FURO := 4.0          # sobra em cima e embaixo do furo da câmera quando uma pilha abre o vão dele
const VAO_MIN := 4.0             # menor espaço entre as entradas de uma pilha que abriu o vão do furo
const GRUPOS_ESQ := ["e0", "em", "e2"]   # grupos presos à esquerda: placa e DZ ROYALE · menu (pilha) · bloco da partida
const GRUPOS_DIR := ["d1", "dm", "d3"]   # à direita: barra de cima · EQUIPE e vagas (pilha) · DIÁRIO e doca
const TOPO_Y := 16.0             # linha de cima: placa, DZ ROYALE, moedas e ícones
const ALT_BARRA := 48.0          # altura da barra de cima à direita (moedas e ícones)
const ICONE_PASSO := 56.0        # ícones da barra de cima: 48 + 8
const CHIP_W := 168.0            # moedas DZ e dinheiro
const PLACA := Vector2(300, 72)  # placa do jogador
const XP_W := 148.0              # barra de XP da placa
const DZR_TAM := Vector2(244, 72)
const MENU_Y := 104.0            # menu da esquerda: LOJA, MISSÕES, RANKING, PASSE, PRESENTE, CLÃ
const MENU_TAM := Vector2(224, 54)
const MENU_PASSO := 60.0
const VAGA := 72.0               # vagas da equipe (direita)
const VAGA_Y := 100.0
const VAGA_PASSO := 82.0
const BLOCO_W := 476.0           # bloco da partida: cartão do modo em cima, INICIAR + SALAS embaixo
const MODO_ALT := 92.0
const MODO_TXT := 244.0          # largura dos textos do cartão do modo
const INICIAR_TAM := Vector2(372, 84)
const TILE := Vector2(104, 84)   # doca de baixo à direita
const TILE_PASSO := 112.0
const DOCA_W := 440.0            # 4 botões de 104 + 3 espaços de 8
const BAIXO := 20.0              # margem de baixo
const ENTRE := 10.0              # espaço entre as duas fileiras de baixo
var _esq := BORDA                # margem do bloco da partida (embaixo à esquerda): o bate-papo começa depois dele
var _dir := BORDA                # margem da doca (embaixo à direita)
var _borda_t := 0.5              # confere de tempos em tempos se o recorte da câmera trocou de lado
var _lay := ""                   # margens e vãos aplicados agora (_conferir_bordas só mexe quando mudam)
var chat_x := Vector2(412, 786)  # faixa livre do bate-papo (x do começo e do fim): lobby_chat.gd usa
var _entrada: Array = []         # grupos que entram deslizando da borda: [Control, deslocamento, atraso, offsets]
var _lvl_lbl: Label              # "Nv. 12" na placa do jogador
var _go_luz: Panel               # luz âmbar que respira em volta do INICIAR

func _place(c: Control, corner: int, pos: Vector2, size: Vector2) -> void:
	# corner: 0 topo-esq · 1 topo-dir · 2 baixo-esq · 3 baixo-dir · 4 baixo-centro
	var right := corner == 1 or corner == 3
	var bottom := corner >= 2
	c.anchor_left = 0.5 if corner == 4 else (1.0 if right else 0.0)
	c.anchor_right = c.anchor_left
	c.anchor_top = 1.0 if bottom else 0.0
	c.anchor_bottom = c.anchor_top
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + size.x
	c.offset_bottom = pos.y + size.y
	c.set_meta("lob_canto", corner)        # _conferir_bordas anda os grupos presos aos lados
	# grupo do lado: o saguão é montado com a margem BORDA e _aplicar_bordas anda cada grupo a partir desta base
	var g := ""
	match corner:
		0: g = "em" if pos.y >= MENU_Y - 2.0 else "e0"
		1: g = "d1" if pos.y + size.y <= TOPO_Y + ALT_BARRA + 2.0 else "dm"
		2: g = "e2"
		3: g = "d3"
	if g != "":
		c.set_meta("lob_grupo", g)
		c.set_meta("lob_base", Vector4(c.offset_left, c.offset_top, c.offset_right, c.offset_bottom))

## margens e vãos de cada grupo preso aos lados. Do lado da câmera só o que fica na altura do furo desvia dele: as
## pilhas (menu da esquerda, vagas da equipe) abrem um vão na altura do furo quando cabe; o que não consegue desviar
## entra o tanto do recorte + FOLGA_RECORTE; o resto fica na BORDA, como do outro lado. Sem os retângulos do recorte,
## ou com a área segura maior que eles (uma barra do sistema, por exemplo), o lado todo entra como antes
func _calc_bordas() -> Dictionary:
	var vs := get_viewport().get_visible_rect().size
	var rs := TEMA.recuos_seguros(ui, false)
	var furos: Array[Rect2] = []
	if rs.x > 0.5 or rs.z > 0.5:
		furos = TEMA.recortes(ui)         # só pergunta ao celular onde fica o furo quando a área segura tem recuo
	var els := {}                         # grupo -> [Vector3(topo, fim, índice na pilha ou -1)] na base
	for n in ui.get_children():
		if not (n is Control) or not n.has_meta("lob_grupo"):
			continue
		var b: Vector4 = n.get_meta("lob_base")
		var oy := vs.y if int(n.get_meta("lob_canto")) >= 2 else 0.0
		var g: String = n.get_meta("lob_grupo")
		if not els.has(g):
			els[g] = []
		(els[g] as Array).append(Vector3(oy + b.y, oy + b.w, float(n.get_meta("lob_pilha", -1))))
	var m := {}
	var dy := {}
	for lado in 2:
		var ins := rs.x if lado == 0 else rs.z
		var meus: Array = []              # furos deste lado que a BORDA não livra: Vector3(topo, fim, margem que livra)
		var fundo := 0.0
		for r: Rect2 in furos:
			if (r.get_center().x < vs.x * 0.5) != (lado == 0):
				continue
			var prof := r.end.x if lado == 0 else vs.x - r.position.x
			if prof > ins + 4.0:
				fundo = -1.0                  # o furo não bate com a área segura (dado estranho): o lado todo entra
				break
			fundo = maxf(fundo, prof)
			if prof + FOLGA_RECORTE > BORDA:
				meus.append(Vector3(r.position.y - FOLGA_FURO, r.end.y + FOLGA_FURO, prof + FOLGA_RECORTE))
		var por_grupo := fundo > 0.0 and ins <= fundo + 4.0
		for g: String in (GRUPOS_ESQ if lado == 0 else GRUPOS_DIR):
			m[g] = maxf(BORDA, ins + FOLGA_RECORTE)
			if not por_grupo:
				continue
			m[g] = BORDA
			var lista: Array = els.get(g, [])
			var bate := 0.0
			for e: Vector3 in lista:
				bate = maxf(bate, _furo_bate(meus, e.x, e.y))
			if bate <= 0.0:
				continue
			# pilha: abre o vão na altura do furo (até o grupo de baixo daquele lado)
			var itens: Array = []
			for e: Vector3 in lista:
				if e.z >= 0.0:
					while itens.size() <= int(e.z):
						itens.append(Vector2.ZERO)
					itens[int(e.z)] = Vector2(e.x, e.y)
			if itens.size() > 1:
				var hi := vs.y
				for e: Vector3 in els.get("e2" if lado == 0 else "d3", []):
					hi = minf(hi, e.x - ENTRE)
				var d := _pilha_vao(itens, meus, hi)
				var livre := not d.is_empty()
				for e: Vector3 in lista:
					if livre:
						var sy: float = d[maxi(0, int(e.z))]
						livre = _furo_bate(meus, e.x + sy, e.y + sy) <= 0.0
				if livre:
					dy[g] = d
					continue
			m[g] = maxf(BORDA, bate)
	return {"m": m, "dy": dy}

## a maior margem que livra os furos que batem na faixa de altura y0..y1 (0: nenhum bate)
func _furo_bate(meus: Array, y0: float, y1: float) -> float:
	var mx := 0.0
	for b: Vector3 in meus:
		if y0 < b.y and y1 > b.x:
			mx = maxf(mx, b.z)
	return mx

## a pilha (entradas da mesma altura e com o mesmo espaço; itens = Vector2(topo, fim) na base, em ordem) abre um vão
## na altura do furo: k entradas em cima dele (o espaço entre elas diminui até VAO_MIN se precisar) e as outras
## embaixo, até hi. Fica a divisão que menos mexe. Devolve quanto cada entrada desce; [] se não cabe
func _pilha_vao(itens: Array, meus: Array, hi: float) -> Array:
	var n := itens.size()
	var lo: float = itens[0].x
	var h: float = itens[0].y - itens[0].x
	var g0: float = itens[1].x - itens[0].y
	var bandas: Array = []
	for b: Vector3 in meus:
		if b.x < hi and b.y > lo:
			bandas.append(b)
	if bandas.size() != 1:
		return []                         # mais de um furo na altura da pilha: o grupo entra o tanto do recorte
	var a: float = bandas[0].x
	var z: float = bandas[0].y
	var melhor: Array = []
	var custo := INF
	for k in range(n, -1, -1):
		var tops: Array = []
		var gc := g0                      # espaço usado em cima do furo (embaixo fica igual, para a pilha não ficar torta)
		if k > 0:
			if lo + k * h + (k - 1) * g0 > a:
				if k == 1:
					continue
				gc = floorf((a - lo - k * h) / float(k - 1))
				if gc < VAO_MIN:
					continue
			for i in k:
				tops.append(lo + i * (h + gc))
		var resto := n - k
		if resto > 0:
			var y0 := maxf(z, float(itens[k].x))
			var g := gc
			if y0 + resto * h + (resto - 1) * g > hi:
				if resto == 1:
					continue
				g = floorf((hi - y0 - resto * h) / float(resto - 1))
				if g < VAO_MIN:
					continue
			for j in resto:
				tops.append(y0 + j * (h + g))
		var c := 0.0
		for i in n:
			c += absf(float(tops[i]) - float(itens[i].x))
		if c < custo:
			custo = c
			melhor = []
			for i in n:
				melhor.append(float(tops[i]) - float(itens[i].x))
	return melhor

## o celular virou (o recorte da câmera foi para o outro lado) ou a tela abriu: os grupos vão para as margens e vãos
## novos sem refazer a tela; as entradas deslizando terminam no lugar novo e o bate-papo acompanha a faixa livre
func _conferir_bordas() -> void:
	if ui == null:
		return
	var lay := _calc_bordas()
	var sl := str(lay)
	if sl == _lay:
		return
	_lay = sl
	_aplicar_bordas(lay)

func _aplicar_bordas(lay: Dictionary) -> void:
	var m: Dictionary = lay.m
	var dy: Dictionary = lay.dy
	for e in _entrada:
		if not is_instance_valid(e[0]):
			continue
		var c0: Control = e[0]
		if c0.has_meta("lob_tw"):
			var t0: Variant = c0.get_meta("lob_tw")
			if t0 is Tween and (t0 as Tween).is_valid() and (t0 as Tween).is_running():
				(t0 as Tween).kill()
				_desloca(c0, e[3], Vector2.ZERO)
				c0.modulate.a = 1.0
	for n in ui.get_children():
		if not (n is Control) or not n.has_meta("lob_grupo"):
			continue
		var c := n as Control
		var g: String = c.get_meta("lob_grupo")
		var b: Vector4 = c.get_meta("lob_base")
		var dx: float = float(m.get(g, BORDA)) - BORDA
		if g in GRUPOS_DIR:
			dx = -dx
		var sy := 0.0
		if dy.has(g):
			var d: Array = dy[g]
			sy = float(d[clampi(int(c.get_meta("lob_pilha", 0)), 0, d.size() - 1)])   # EQUIPE desce com a 1ª vaga
		var o := Vector4(b.x + dx, b.y + sy, b.z + dx, b.w + sy)
		c.offset_left = o.x
		c.offset_top = o.y
		c.offset_right = o.z
		c.offset_bottom = o.w
		for e in _entrada:
			if e[0] == c:
				e[3] = o
	_esq = float(m.get("e2", BORDA))
	_dir = float(m.get("d3", BORDA))
	var vs := get_viewport().get_visible_rect().size
	chat_x = Vector2(_esq + BLOCO_W + 16.0, vs.x - _dir - DOCA_W - 16.0)
	if chat and chat.has_method("faixa"):
		chat.call("faixa")
		var bar: Variant = chat.get("_bar")
		if bar is Control:
			for e in _entrada:
				if e[0] == bar:
					e[3] = Vector4(bar.offset_left, bar.offset_top, bar.offset_right, bar.offset_bottom)

func _box(corner: int, pos: Vector2, size: Vector2, _col := DARK, _r := 6) -> Panel:
	var p := TEMA.painel(ui, Vector2.ZERO, Vector2.ZERO, "vidro")
	_place(p, corner, pos, size)
	return p

## botão do saguão: painel com a caixa do visual novo (a apertada enquanto o dedo está em cima, com o toque animado)
## e o toque invisível por cima (DZUI.hit: a mesma ação e o mesmo som de sempre)
func _btn(corner: int, pos: Vector2, tam: Vector2, normal: StyleBox, apertado: StyleBox, cb: Callable, som := "abrir") -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(p)
	_place(p, corner, pos, tam)
	var h := DZUI.hit(p, cb, som)
	TEMA.estados_hit(h, p, normal, apertado)
	return p

## painel só de enfeite dentro de outro (não segura o toque)
func _enfeite(pai: Control, pos: Vector2, tam: Vector2, cx: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = pos
	p.size = tam
	p.add_theme_stylebox_override("panel", cx)
	pai.add_child(p)
	return p

## o grupo entra deslizando da borda (d = de onde vem) quando o saguão aparece
func _entra(c: Control, d: Vector2, atraso: float) -> void:
	if c == null:
		return
	_entrada.append([c, d, atraso, Vector4(c.offset_left, c.offset_top, c.offset_right, c.offset_bottom)])

func _animar_entrada() -> void:
	for e in _entrada:
		var c: Control = e[0]
		if not is_instance_valid(c):
			continue
		var o: Vector4 = e[3]
		var d: Vector2 = e[1]
		if c.has_meta("lob_tw"):
			var t0: Variant = c.get_meta("lob_tw")
			if t0 is Tween and (t0 as Tween).is_valid():
				(t0 as Tween).kill()
		_desloca(c, o, d)
		c.modulate.a = 0.0
		var tw := c.create_tween().set_parallel(true)
		tw.tween_method(func(k: float): _desloca(c, o, d * (1.0 - k)), 0.0, 1.0, 0.18).set_delay(float(e[2])) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, 0.15).set_delay(float(e[2]))
		c.set_meta("lob_tw", tw)

func _desloca(c: Control, o: Vector4, d: Vector2) -> void:
	if not is_instance_valid(c):
		return
	c.offset_left = o.x + d.x
	c.offset_right = o.z + d.x
	c.offset_top = o.y + d.y
	c.offset_bottom = o.w + d.y

## o saguão voltou a aparecer (uma tela cheia fechou): os grupos entram de novo
func _ui_visivel() -> void:
	if ui and ui.visible:
		_animar_entrada()

## bolinha de aviso (octógono vermelho; o NOVO do DZ ROYALE em oliva) com o número no Label "N", presa no canto de
## cima à direita do pai (metade para fora)
func _badge(pai: Control, cor := TEMA.VERMELHO) -> Panel:
	var b := Panel.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", TEMA.caixa_badge(cor))
	var l := TEMA.rotulo(b, "", "mini", Color.WHITE)
	l.name = "N"
	l.add_theme_font_override("font", TEMA.fonte_corpo(800))
	l.add_theme_font_size_override("font_size", 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	pai.add_child(b)
	_badge_tam(b, 24.0)
	b.visible = false
	return b

## largura da bolinha; dentro = no meio da altura do botão, encostada na direita por dentro (menu da esquerda)
func _badge_tam(b: Control, w: float, dentro := false) -> void:
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.5 if dentro else 0.0
	b.anchor_bottom = b.anchor_top
	b.offset_right = -12.0 if dentro else 9.0
	b.offset_left = b.offset_right - w
	b.offset_top = -12.0 if dentro else -9.0
	b.offset_bottom = b.offset_top + 24.0
	b.pivot_offset = Vector2(w, 24.0) * 0.5

## a bolinha cresce com o texto (2 dígitos, "99+", NOVO)
func _badge_ajusta(b: Control) -> void:
	if b == null or not is_instance_valid(b):
		return
	var l := b.get_node("N") as Label
	var w := maxf(24.0, DZUI.largura(l) + 13.0)
	_badge_tam(b, w, b.anchor_top > 0.25)

## número com o separador de milhar da língua (1.000 / 1,000 / 1 000), como nas outras telas (cla_tela.num)
static func _milhar(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = Game.milhar() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

## caixas do saguão (guardadas no TEMA: a mesma chamada devolve a mesma caixa)
func _cx_menu(loja: bool, apertado: bool) -> StyleBox:
	if apertado:
		return TEMA.caixa_aba("pressionada", true, {"chanfros": [8, 0, 10, 0], "faixa": 4.0, "cor_faixa": TEMA.VERDE_CLARO,
			"cor_borda": Color(TEMA.VERDE_CLARO, 0.45)})
	return TEMA.caixa_aba("normal", true, {"chanfros": [8, 0, 10, 0], "filete": 1.0, "cor_filete": Color(TEMA.METAL_CLARO, 0.16),
		"faixa_lado": SIDE_LEFT, "faixa": 3.0 if loja else 2.0, "cor_faixa": TEMA.AMBAR if loja else Color(TEMA.METAL, 0.55),
		"cor_borda": Color(TEMA.METAL, 0.3), "sombra": 6.0, "cor_sombra": Color(0, 0, 0, 0.3), "sombra_desloc": Vector2(0, 2)})

func _cx_tile(apertado: bool) -> StyleBox:
	if apertado:
		return TEMA.caixa_botao("secundario", "pressed", {"chanfros": [10, 0, 10, 0], "faixa_lado": SIDE_BOTTOM, "faixa": 3.0,
			"cor_faixa": TEMA.VERDE_CLARO})
	return TEMA.caixa_botao("secundario", "normal", {"chanfros": [10, 0, 10, 0], "faixa_lado": SIDE_BOTTOM, "faixa": 2.0,
		"cor_faixa": Color(TEMA.OLIVA, 0.95), "brilho_cor": Color(TEMA.OLIVA, 0.16), "brilho_alt": 0.55, "hachura": 5.0,
		"cor_hachura": Color(1, 1, 1, 0.045), "hachura_area": Rect2(0.7, 0, 0.3, 0.32)})

func _cx_icone(apertado: bool) -> StyleBox:
	return TEMA.caixa_botao("icone", "pressed" if apertado else "normal", {"margens": [0, 0]})

## vaga da equipe: "livre" (hachura, o + para convidar), "ocupada" (parceiro aguardando), "pronta" (verde), "apertada"
func _cx_vaga(estado: String) -> StyleBox:
	match estado:
		"apertada":
			return TEMA.caixa_botao("icone", "pressed", {"chanfros": [10, 0, 10, 0], "margens": [0, 0]})
		"pronta":
			return TEMA.caixa_botao("icone", "normal", {"chanfros": [10, 0, 10, 0], "margens": [0, 0],
				"cor_borda": Color(TEMA.VERDE_CLARO, 0.9), "cor_borda_base": Color(TEMA.VERDE_CLARO, 0.45),
				"faixa_lado": SIDE_BOTTOM, "faixa": 3.0, "cor_faixa": TEMA.VERDE_CLARO, "brilho_cor": Color(TEMA.VERDE_CLARO, 0.16),
				"brilho_alt": 0.6, "cantoneira": 10.0, "cantoneira_larg": 2.0, "cantoneira_dist": 3.0,
				"cor_cantoneira": TEMA.VERDE_CLARO, "cantoneiras": 10})
		"ocupada":
			return TEMA.caixa_botao("icone", "normal", {"chanfros": [10, 0, 10, 0], "margens": [0, 0],
				"cor_borda": Color(TEMA.METAL_CLARO, 0.6), "faixa_lado": SIDE_BOTTOM, "faixa": 2.0, "cor_faixa": TEMA.METAL})
	return TEMA.caixa_botao("icone", "normal", {"chanfros": [10, 0, 10, 0], "margens": [0, 0], "cor_topo": Color("22282c", 0.86),
		"cor_borda": Color(TEMA.METAL, 0.42), "hachura": 6.0, "hachura_area": Rect2(0, 0, 1, 1),
		"cor_hachura": Color(1, 1, 1, 0.04)})

## vaga: troca a caixa do estado (a apertada continua valendo enquanto o dedo está em cima)
func _pinta_vaga(sl: Panel, estado: String) -> void:
	sl.set_meta("cx", _cx_vaga(estado))
	if not sl.get_meta("baixo", false):
		sl.add_theme_stylebox_override("panel", _cx_vaga(estado))

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = TEMA.tema()                    # letra, campos e listas do visual novo (o tema do root não passa da camada)
	layer.add_child(ui)
	# monta tudo com a margem BORDA dos dois lados; no fim _conferir_bordas leva cada grupo para a margem dele (do lado
	# da câmera só o que fica na altura do furo desvia)
	_esq = BORDA
	_dir = BORDA
	_lay = ""
	var L := BORDA
	var R := BORDA
	var vs := get_viewport().get_visible_rect().size
	chat_x = Vector2(L + BLOCO_W + 16.0, vs.x - R - DOCA_W - 16.0)
	_entrada.clear()
	# ---- placa do jogador (canto de cima à esquerda): foto com a patente, nome, nível, ID e a barra de XP ----
	var prof := _btn(0, Vector2(L, TOPO_Y), PLACA, TEMA.caixa_painel("destaque", {"margens": [0, 0]}),
		TEMA.caixa_painel("destaque", {"margens": [0, 0], "cor_topo": Color(TEMA.GRAFITE_2, 0.96), "faixa": 4.0,
			"cor_faixa": TEMA.VERDE_CLARO}), _profile, "abrir")
	_entra(prof, Vector2(0, -20), 0.0)
	var av := _enfeite(prof, Vector2(10, 8), Vector2(56, 56), TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0],
		"margens": [0, 0], "borda": 1.0, "cor_borda": Color(TEMA.METAL_CLARO, 0.55), "cor_borda_base": Color(TEMA.METAL, 0.35),
		"cantoneira": 9.0, "cantoneira_larg": 2.0, "cantoneira_dist": 3.0, "cor_cantoneira": TEMA.VERDE_CLARO, "cantoneiras": 5}))
	# foto de perfil (aparece no chat de abates e para os amigos); tocar nela troca
	_av_img = TextureRect.new()
	_av_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_av_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_av_img.position = Vector2(2, 2)
	_av_img.size = Vector2(52, 52)
	_av_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_av_img.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(Game.profile.get("pic", 0)), 0, 7))
	av.add_child(_av_img)
	rank_img = TextureRect.new()
	rank_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rank_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rank_img.position = Vector2(-15, 23)
	rank_img.size = Vector2(44, 44)
	rank_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(rank_img)
	name_lbl = TEMA.rotulo(prof, "", "corpo_forte", TEMA.TEXTO)
	name_lbl.add_theme_font_override("font", TEMA.fonte_corpo(800))
	name_lbl.add_theme_font_size_override("font_size", 21)
	name_lbl.position = Vector2(80, 5)
	name_lbl.size = Vector2(PLACA.x - 80 - 12, 28)
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var idl := TEMA.rotulo(prof, "ID " + str(Game.profile.id), "legenda", TEMA.TEXTO_2)
	idl.position = Vector2(80, 32)
	DZUI.icon(prof, "copy", Vector2(80 + idl.get_minimum_size().x + 7, 34), 16, TEMA.TEXTO_2)
	var xb := _enfeite(prof, Vector2(80, 57), Vector2(XP_W, 8), TEMA.caixa_barra_fundo())
	xp_fill = _enfeite(xb, Vector2.ZERO, Vector2(0, 8), TEMA.caixa_barra_cheia(TEMA.VERDE_CLARO))
	_lvl_lbl = TEMA.rotulo(prof, "", "corpo_forte", TEMA.VERDE_CLARO)
	_lvl_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # já vem traduzido (Game.t)
	_lvl_lbl.add_theme_font_override("font", TEMA.fonte_corpo(800))
	_lvl_lbl.add_theme_font_size_override("font_size", 15)
	_lvl_lbl.position = Vector2(80 + XP_W + 8, 50)
	_lvl_lbl.size = Vector2(PLACA.x - (80 + XP_W + 8) - 10, 22)
	_lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var avh := Control.new()
	avh.position = Vector2(10, 8)
	avh.size = Vector2(56, 56)
	prof.add_child(avh)
	DZUI.hit(avh, _profile, "abrir")     # minha foto: o meu perfil completo
	# ---- barra de cima à direita: moedas DZ (compradas na loja) + dinheiro + downloads, mensagens, amigos e
	# configurações, todos na mesma altura e na mesma linha ----
	var x_ic := -R - ALT_BARRA                                   # engrenagem (a última da direita)
	var x_chip := x_ic - 3.0 * ICONE_PASSO - 14.0 - CHIP_W        # dinheiro
	var dzc := TEMA.chip_moeda(ui, load("res://assets/ui/moeda_dz_loja.png"), "", func(): _shop("dz"), CHIP_W, "abrir")
	_place(dzc.raiz, 1, Vector2(x_chip - 8.0 - CHIP_W, TOPO_Y), Vector2(CHIP_W, ALT_BARRA))
	dz_lbl = dzc.valor
	var cpc := TEMA.chip_moeda(ui, load("res://assets/ui/dinheiro.png"), "", func(): _shop("din"), CHIP_W, "abrir")
	_place(cpc.raiz, 1, Vector2(x_chip, TOPO_Y), Vector2(CHIP_W, ALT_BARRA))
	coins_lbl = cpc.valor
	_entra(dzc.raiz, Vector2(0, -20), 0.02)
	_entra(cpc.raiz, Vector2(0, -20), 0.04)
	var tops := [["mail", _mail, "abrir"], ["friends", _friends, "abrir"], ["gear", _settings, "config"]]
	for i in tops.size():
		var tb := _btn(1, Vector2(x_ic - (2 - i) * ICONE_PASSO, TOPO_Y), Vector2(ALT_BARRA, ALT_BARRA), _cx_icone(false),
			_cx_icone(true), tops[i][1], tops[i][2])     # a engrenagem tem som próprio (catraca)
		DZUI.icon(tb, tops[i][0], Vector2(11, 11), 26, TEMA.TEXTO)
		_entra(tb, Vector2(0, -20), 0.08 + 0.02 * i)
		if i == 0:
			_mail_badge = _badge(tb)
		elif i == 1:
			_fr_badge = _badge(tb)
	# ---- nuvem de downloads (mapas e pacotes de skins que não vêm no APK) ----
	_nv_btn = _btn(1, Vector2(x_ic - 3.0 * ICONE_PASSO, TOPO_Y), Vector2(ALT_BARRA, ALT_BARRA), _cx_icone(false),
		_cx_icone(true), _downloads, "abrir")
	_entra(_nv_btn, Vector2(0, -20), 0.06)
	_nv_ic = TextureRect.new()
	_nv_ic.texture = load("res://assets/icons/nuvem_traco.svg")      # traço, como os outros ícones da barra
	_nv_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_nv_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_nv_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nv_ic.modulate = TEMA.TEXTO
	_nv_ic.position = Vector2(10, 8)
	_nv_ic.size = Vector2(28, 28)
	_nv_btn.add_child(_nv_ic)
	var nvf := StyleBoxFlat.new()                 # a barrinha muda de tamanho a cada quadro: caixa simples
	nvf.bg_color = Color(TEMA.GRAFITE, 0.9)
	_nv_bar = _enfeite(_nv_btn, Vector2(9, 39), Vector2(30, 4), nvf)
	var nvc := StyleBoxFlat.new()
	nvc.bg_color = TEMA.VERDE_CLARO
	_nv_fill = _enfeite(_nv_bar, Vector2.ZERO, Vector2(0, 4), nvc)
	_nv_bar.visible = false
	_nv_dot = Panel.new()
	_nv_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nv_dot.add_theme_stylebox_override("panel", TEMA.caixa_badge(TEMA.AMBAR, {"chanfros": [4, 4, 4, 4], "cor_borda": Color(TEMA.GRAFITE, 0.9),
		"cor_borda_base": Color(TEMA.GRAFITE, 0.9), "borda": 2.0}))
	_nv_btn.add_child(_nv_dot)
	_badge_tam(_nv_dot, 16.0)
	_nv_dot.offset_bottom = _nv_dot.offset_top + 16.0
	_nv_dot.offset_top += 2.0
	_nv_dot.offset_bottom += 2.0
	_nv_dot.visible = false
	# ---- menu da esquerda: um bloco só, entradas iguais (ícone, nome e o aviso) ----
	var left := [["shop", "LOJA", _shop], ["missions", "MISSÕES", _missions], ["chart", "RANKING", _ranking],
		["pass", "PASSE", _pass], ["gift", "PRESENTE", _gift], ["cla", "CLÃ", _cla]]
	for i in left.size():
		var it: Array = left[i]
		var sbtn := _side_btn(Vector2(L, MENU_Y + i * MENU_PASSO), it[0], it[1], i == 0, it[2], false, "abrir")
		sbtn.set_meta("lob_pilha", i)            # entrada da pilha: abre o vão na altura do furo da câmera
		_entra(sbtn, Vector2(-28, 0), 0.04 + 0.025 * i)
		if it[0] == "cla":
			# o treino continua na escolha de modo (aba Treinamento); aqui fica o CLÃ com o número de avisos
			_cla_badge = _badge(sbtn)
			_badge_tam(_cla_badge, 24.0, true)
		if it[0] == "gift":
			# presentes que faltam resgatar: número vermelho pulsando no botão (presentes.gd)
			_gift_badge = _badge(sbtn)
			_badge_tam(_gift_badge, 24.0, true)
			TEMA.pulso(_gift_badge, "escala", 0.6, 1.0)
	# ---- equipe (direita): as vagas para convidar; o parceiro aparece nelas (pronto em verde) ----
	var eq := TEMA.rotulo(ui, "", "legenda", TEMA.TEXTO_2)
	eq.add_theme_font_override("font", TEMA.fonte_corpo(800, 1))
	eq.add_theme_color_override("font_outline_color", Color(TEMA.GRAFITE, 0.85))
	eq.add_theme_constant_override("outline_size", 5)
	eq.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	eq.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(eq, 1, Vector2(-R - 160.0, VAGA_Y - 26.0), Vector2(160, 22))
	eq.text = "EQUIPE"
	_entra(eq, Vector2(28, 0), 0.05)
	for i in 3:
		var k := i
		var sl := Panel.new()
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(sl)
		_place(sl, 1, Vector2(-R - VAGA, VAGA_Y + i * VAGA_PASSO), Vector2(VAGA, VAGA))
		sl.set_meta("lob_pilha", i)
		var hb := DZUI.hit(sl, func(): _slot_tap(k), "abrir")
		_pinta_vaga(sl, "livre")
		# a caixa muda com o estado (social_changed): ao soltar volta para a do estado atual
		hb.button_down.connect(func():
			sl.set_meta("baixo", true)
			sl.add_theme_stylebox_override("panel", _cx_vaga("apertada")))
		hb.button_up.connect(func():
			sl.set_meta("baixo", false)
			sl.add_theme_stylebox_override("panel", sl.get_meta("cx", _cx_vaga("livre"))))
		TEMA.animar_toque(hb, sl)
		var ic := DZUI.icon(sl, "plus", Vector2(21, 21), 30, Color(TEMA.TEXTO_2, 0.95))
		ic.name = "I"
		_entra(sl, Vector2(28, 0), 0.06 + 0.03 * i)
		_slots.append(sl)
	# ---- bloco da partida (baixo à esquerda): cartão do modo, INICIAR e SALAS ----
	var mb := _btn(2, Vector2(L, -BAIXO - INICIAR_TAM.y - ENTRE - MODO_ALT), Vector2(BLOCO_W, MODO_ALT),
		TEMA.caixa_botao("secundario", "normal", {"chanfros": [12, 0, 12, 0], "margens": [0, 0], "faixa_lado": SIDE_LEFT,
			"faixa": 3.0, "cor_faixa": TEMA.OLIVA, "riscos": 0, "cantoneira": 10.0, "cantoneira_larg": 1.5,
			"cantoneira_dist": -5.0, "cor_cantoneira": Color(TEMA.METAL_CLARO, 0.35), "cantoneiras": 10}),
		TEMA.caixa_botao("secundario", "pressed", {"chanfros": [12, 0, 12, 0], "margens": [0, 0], "faixa_lado": SIDE_LEFT,
			"faixa": 3.0, "cor_faixa": TEMA.VERDE_CLARO}), _mode_select, "abrir")
	_entra(mb, Vector2(-28, 0), 0.06)
	_enfeite(mb, Vector2(9, 7), Vector2(138, 78), TEMA.caixa_painel("escuro", {"chanfros": [0, 0, 0, 0], "margens": [0, 0],
		"cor_borda": Color(TEMA.METAL, 0.5), "cantoneira": 9.0, "cantoneira_larg": 2.0, "cantoneira_dist": 3.0,
		"cor_cantoneira": Color(TEMA.VERDE_CLARO, 0.85), "cantoneiras": 5}))
	mode_img = TextureRect.new()
	mode_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mode_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mode_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mb.add_child(mode_img)
	mode_img.position = Vector2(10, 8)
	mode_img.size = Vector2(136, 76)
	mode_name = TEMA.rotulo(mb, "", "titulo_secao", TEMA.TEXTO)
	mode_name.position = Vector2(160, 8)
	mode_line = TEMA.rotulo(mb, "", "legenda", TEMA.TEXTO_2)
	mode_line.position = Vector2(161, 43)
	mode_line.size = Vector2(MODO_TXT, 20)
	mode_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode_state = TEMA.rotulo(mb, "", "corpo_forte", TEMA.VERDE_CLARO)
	mode_state.add_theme_font_override("font", TEMA.fonte_corpo(800))
	mode_state.add_theme_font_size_override("font_size", 15)
	mode_state.position = Vector2(161, 64)
	mode_state.size = Vector2(MODO_TXT, 20)
	mode_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode_state.clip_text = true
	mode_state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var troca := _enfeite(mb, Vector2(BLOCO_W - 58, 24), Vector2(44, 44), TEMA.caixa_painel("escuro", {"chanfros": [6, 0, 6, 0],
		"margens": [0, 0], "cor_borda": Color(TEMA.METAL, 0.35)}))
	DZUI.icon(troca, "swap", Vector2(10, 10), 24, TEMA.TEXTO_2)
	var go := _btn(2, Vector2(L, -BAIXO - INICIAR_TAM.y), INICIAR_TAM, TEMA.caixa_botao("principal", "normal"),
		TEMA.caixa_botao("principal", "pressed"), _start, "")
	_entra(go, Vector2(-28, 0), 0.09)
	# luz âmbar que respira em volta do INICIAR (atrás dele; só a transparência muda: nada é redesenhado)
	_go_luz = Panel.new()
	_go_luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_go_luz.show_behind_parent = true
	_go_luz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_go_luz.add_theme_stylebox_override("panel", TEMA.caixa_botao("principal", "normal", {"cor_topo": Color(0, 0, 0, 0),
		"cor_base": Color(0, 0, 0, 0), "borda": 0.0, "filete": 0.0, "filete_brilho": 0.0, "hachura": 0.0, "riscos": 0,
		"sombra": 18.0, "cor_sombra": Color(TEMA.AMBAR, 0.42), "sombra_desloc": Vector2(0, 0)}))
	go.add_child(_go_luz)
	TEMA.pulso(_go_luz, "alfa", 0.32, 2.6)
	go_lbl = TEMA.rotulo(go, "", "botao_principal", TEMA.TINTA)
	TEMA.aplicar_nivel(go_lbl, "botao_principal", 56)
	go_lbl.position = Vector2(0, 2)
	go_lbl.size = INICIAR_TAM
	go_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	go_lbl.text = "INICIAR"
	TEMA.brilho_corrida(go)
	_salas_btn()
	# ---- doca de baixo à direita: inventário, armas, personagem e pet ----
	var tabs := [["backpack", "INVENTÁRIO", func(): _inventory("roupas")], ["rifle", "ARMAS", func(): _weapons()],
		["soldier", "PERSONAGEM", func(): _characters()], ["paw", "PET", func(): _inventory("pet")]]
	for i in tabs.size():
		var tl := _tile(Vector2(-R - DOCA_W + i * TILE_PASSO, -BAIXO - TILE.y), tabs[i][0], tabs[i][1], tabs[i][2])
		_entra(tl, Vector2(28, 0), 0.05 + 0.025 * (3 - i))
	# ---- PRÊMIO DIÁRIO: em cima do PET, com a bolinha vermelha quando o prêmio de hoje está esperando ----
	var dt := _tile(Vector2(-R - TILE.x, -BAIXO - TILE.y - ENTRE - MODO_ALT), "calendario", "DIÁRIO", _diario,
		Vector2(TILE.x, MODO_ALT))
	_entra(dt, Vector2(28, 0), 0.03)
	_diario_badge = _badge(dt)
	(_diario_badge.get_node("N") as Label).text = "1"
	TEMA.pulso(_diario_badge, "escala", 0.6, 1.0)
	_diario_badge.visible = false
	# o dia vira à meia-noite com o saguão aberto: a bolinha aparece sozinha
	var dtm := Timer.new()
	dtm.wait_time = 30.0
	dtm.autostart = true
	dtm.timeout.connect(_diario_aviso)
	dtm.timeout.connect(_dzr_vencidos)
	ui.add_child(dtm)
	_dzr_botao()
	_conferir_bordas()                        # margens de cada grupo (e o vão do furo da câmera) antes da entrada
	ui.visibility_changed.connect(_ui_visivel)
	_animar_entrada.call_deferred()

## entrada do menu da esquerda: caixa do visual novo, ícone num poço escuro e o nome; a LOJA leva só o detalhe âmbar
## (faixa e ícone), sem o amarelo cheio que parecia seleção. badge: bolinha "badge" no canto
func _side_btn(pos: Vector2, ic: String, text: String, hot: bool, cb: Callable, badge := false, som := "abrir") -> Panel:
	var b := _btn(0, pos, MENU_TAM, _cx_menu(hot, false), _cx_menu(hot, true), cb, som)
	var poco := _enfeite(b, Vector2(9, 7), Vector2(40, 40), TEMA.caixa_painel("escuro", {"chanfros": [6, 0, 6, 0],
		"margens": [0, 0], "cor_borda": Color(TEMA.AMBAR, 0.6) if hot else Color(TEMA.METAL, 0.3)}))
	DZUI.icon(poco, ic, Vector2(7, 7), 26, TEMA.AMBAR_CLARO if hot else TEMA.TEXTO)
	var l := TEMA.rotulo(b, "", "botao", TEMA.TEXTO)
	l.position = Vector2(60, 0)
	l.size = Vector2(MENU_TAM.x - 60 - 38, MENU_TAM.y)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = text
	DZUI.cabe(l, MENU_TAM.x - 60 - 38, 0.75)
	if badge:
		var bd := _badge(b)
		bd.name = "badge"
	return b

## botão da doca (baixo à direita): ícone grande em cima e o nome embaixo, do mesmo tamanho para todos
func _tile(pos: Vector2, ic: String, text: String, cb: Callable, tam := TILE) -> Panel:
	var b := _btn(3, pos, tam, _cx_tile(false), _cx_tile(true), cb, "abrir")
	DZUI.icon(b, ic, Vector2(roundf((tam.x - 38.0) * 0.5), 10.0 + roundf((tam.y - TILE.y) * 0.5)), 38, TEMA.TEXTO)
	var l := TEMA.rotulo(b, "", "botao", TEMA.TEXTO)
	l.add_theme_font_override("font", TEMA.fonte_titulo(0))      # sem o espaço extra: nomes compridos (russo) cabem
	l.add_theme_font_size_override("font_size", 17)
	l.position = Vector2(4, tam.y - 34)
	l.size = Vector2(tam.x - 8, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = text
	DZUI.cabe(l, tam.x - 10, 0.88)
	return b

func _refresh() -> void:
	var p: Dictionary = Game.profile
	Presentes.checar()                        # boas-vindas e cartão de troca de nome (só entra o que ainda não veio)
	_diario_aviso()
	_dzr_aviso()
	RTS.checar()                              # a temporada virou: guarda o resultado e zera os pontos do ranking
	_ranq_check()
	if _gift_badge:
		var ng := Presentes.novos()
		_gift_badge.visible = ng > 0
		(_gift_badge.get_node("N") as Label).text = str(mini(ng, 99))
		_badge_ajusta(_gift_badge)
	_cla_aviso()
	if _mail_badge:
		var nm := _mail_n()
		_mail_badge.visible = nm > 0
		(_mail_badge.get_node("N") as Label).text = str(mini(nm, 9))
		_badge_ajusta(_mail_badge)
	name_lbl.text = str(p.name)
	rank_img.texture = RANKS.icon(int(p.level))
	xp_fill.size.x = XP_W * float(RANKS.progress(p)[2])
	if _lvl_lbl:
		_lvl_lbl.text = Game.t("Nv. %d") % int(p.level)
	coins_lbl.text = _milhar(int(p.coins))
	dz_lbl.text = _milhar(int(p.get("dz", 0)))
	for ml in [coins_lbl, dz_lbl]:
		(ml as Label).add_theme_font_size_override("font_size", TEMA.FS_NUMERO)
		DZUI.cabe(ml, (ml as Label).size.x, 0.75)                   # valor grande: letra um pouco menor
	mode_name.text = Game.sel.map
	mode_name.add_theme_font_size_override("font_size", 26)     # nome comprido (outras línguas): letra menor
	mode_name.position.y = 8
	mode_name.clip_text = false
	DZUI.cabe(mode_name, MODO_TXT)
	mode_line.text = Game.mode_line()
	mode_state.text = ""
	# equipe: quem não é o dono aperta PRONTO; o dono só inicia quando todos estiverem prontos
	var so = social.soc if social else null
	if so and so.in_team():
		_fit_team()
		so.sync_mode()
		mode_line.text = Game.mode_line()
		var rc: Array = so.ready_count()
		mode_state.text = Game.t("%d/%d PRONTOS") % [rc[0], rc[1]]
		if not so.is_leader():
			go_lbl.text = "CANCELAR" if so.is_ready(so.me) else "PRONTO"
		else:
			go_lbl.text = "INICIAR" if so.all_ready() else "AGUARDANDO"
	else:
		go_lbl.text = "INICIAR"
	go_lbl.add_theme_font_size_override("font_size", 56 if go_lbl.text in ["INICIAR", "PRONTO"] else 40)
	DZUI.cabe(go_lbl, INICIAR_TAM.x - 44.0)
	mode_line.add_theme_font_size_override("font_size", TEMA.FS_LEGENDA)
	DZUI.cabe(mode_line, MODO_TXT, 0.87)
	if go_lbl.get_parent():
		var wait: bool = go_lbl.text == "AGUARDANDO"
		var gp := go_lbl.get_parent() as Control
		gp.modulate = Color(0.6, 0.6, 0.6, gp.modulate.a) if wait else Color(1, 1, 1, gp.modulate.a)
	var img := {"br": "map_br", "sq": "map_sq", "du": "map_du", "tr": "map_tr"}
	var mk: String = "map_ilha" if Game.island_visit() else str(img.get(Game.sel.tab, "map_br"))
	# Contra Squad no mapa próprio: a foto dele (enquanto ela não existir, fica a das Arenas da Ilha)
	if mk == "map_sq" and load("res://scripts/mapa_perfil.gd").de("sq", String(Game.sel.get("map", ""))) == "cs1" \
			and ResourceLoader.exists("res://assets/ui/map_cs1.jpg"):
		mk = "map_cs1"
	mode_img.texture = load("res://assets/ui/" + mk + ".jpg")
	# mapa do modo ainda não baixado: a foto fica escura com a nuvem e o tamanho (clareia conforme baixa)
	var mapa := _mapa_sel()
	if mapa != _mode_nuvem_id or not is_instance_valid(_mode_nuvem):
		if is_instance_valid(_mode_nuvem):
			_mode_nuvem.queue_free()
		_mode_nuvem = Nuvem.cobrir(mode_img, [mapa], Callable(), false, 40.0) if mapa != "" else null
		_mode_nuvem_id = mapa

# ---------------- ações ----------------
func _start() -> void:
	if BANIMENTO.tela(self) != null:
		return                                    # banido não joga
	# na equipe só o dono começa (os outros apertam PRONTO e entram junto quando ele começar)
	var so = social.soc if social else null
	var mapa := _mapa_sel()                        # mapa que o modo precisa ("" = vem no jogo)
	if so and so.in_team() and not so.is_leader():
		var pronto: bool = so.is_ready(so.me)
		if not pronto and mapa != "" and not Baixar.ok(mapa):
			DZUI.som("negado")
			_sem_mapa(mapa)                        # só fica PRONTO quem já baixou o mapa que o dono escolheu
			return
		if not pronto and _ranq_sel() and not RTS.pode_ranqueada():
			DZUI.som("negado")
			_sem_nivel()                           # Ranqueada do dono: só fica PRONTO quem já tem o nível do Passe
			return
		DZUI.som("fechar" if pronto else "confirmar")
		so.set_ready(not pronto)
		_refresh()
		return
	# procurando partida: o cronômetro aparece no quadro do modo; tocar de novo cancela
	if searching:
		DZUI.som("fechar")
		searching = false
		_stop_queue()
		_refresh()
		return
	if mapa != "" and not Baixar.ok(mapa):
		DZUI.som("negado")
		_sem_mapa(mapa)
		return
	if _ranq_sel() and not RTS.pode_ranqueada():
		Game.sel.ranked = false                    # (modo salvo de antes da regra) volta para o Normal e avisa
		Game.save()
		DZUI.som("negado")
		_sem_nivel()
		_refresh()
		return
	if so and so.in_team():
		# dono: quem da equipe não tem o mapa (ou, na Ranqueada, o nível do Passe), ou está com outra versão do jogo,
		# aparece numa pergunta (expulsar ou não), mesmo sem todos prontos
		var ver := _versao_outra()
		if _sou_velho(ver):
			DZUI.som("negado")                     # a versão velha é a minha: não dá para expulsar ninguém por isso
			Nuvem.aviso(self, Game.t("Seu jogo está desatualizado: a equipe já está na versão nova. Feche e abra o jogo para atualizar."))
			return
		var faltam := _faltam_mapa(mapa)
		var sem_nv := _faltam_nivel() if _ranq_sel() else []
		if not faltam.is_empty() or not sem_nv.is_empty() or not ver.is_empty():
			DZUI.som("abrir")
			_expulsar(faltam, mapa, sem_nv, ver)
			return
		if not so.all_ready():
			DZUI.som("negado")
			return                                 # ainda tem gente aguardando
	DZUI.som("iniciar")                       # partida: alavanca puxada e ferrolho batendo
	searching = true
	search_t = 0.0
	if Game.sel.tab == "sq":
		# Contra Squad: procura outra equipe de verdade (qualquer rede); quem faltar vira bot
		_q_info = {}
		_queue = load("res://scripts/cs_queue.gd").new()
		add_child(_queue)
		var mem: Array = so.members() if so and so.in_team() else [String(Game.profile.id)]
		var base: Dictionary = so.new_match_info() if so else {}
		_queue.on_match = func(info: Dictionary): _q_info = info
		var tk: String = {"3v3": "trio", "4v4": "squad"}.get(String(Game.sel.team), String(Game.sel.team))
		if tk != "trio":
			tk = "squad"
		Game.sel.team = tk
		base["team"] = tk
		_queue.start(tk, mem, base)
	_refresh()

func _exit_tree() -> void:
	LKEEP.release()          # a partida usa a memória das imagens das telas

## cartinha nova da equipe (correio da nuvem, conta.gd): o número da cartinha MENSAGENS atualiza na hora e a janela
## de mensagens aberta mostra a carta nova
func _ligar_conta() -> void:
	var C = get_tree().root.get_node_or_null("Conta") if is_inside_tree() else null
	if C and C.has_signal("correio_novo") and not C.is_connected("correio_novo", _carta_nova):
		C.connect("correio_novo", _carta_nova)

func _carta_nova() -> void:
	_refresh()
	if social and social.has_method("cartas_mudaram"):
		social.cartas_mudaram()

## número da cartinha MENSAGENS: avisos e convites (social) + cartinhas da equipe ainda não abertas
func _mail_n() -> int:
	var n := Presentes.cartas_novas()
	if social and social.soc:
		n += int(social.soc.unread())
	return n

func _stop_queue() -> void:
	if _queue and is_instance_valid(_queue):
		_queue.stop()
	_queue = null

func _process(dt: float) -> void:
	if ch:
		ch.rotation.y = lerp_angle(ch.rotation.y, turn, minf(1.0, dt * 8.0))
	# telas e imagens do saguão carregando em segundo plano (depois que o saguão já apareceu)
	_warm_t += dt
	if _warm_t > 1.5:
		LKEEP.step()
	if _warm_t > 1.0 and not _ent_aquecido:
		_ent_aquecido = true
		_aquecer_entradas()
	_nuvem_tick(dt)
	# o celular virou de lado (o recorte da câmera trocou de lado): os grupos acompanham
	_borda_t -= dt
	if _borda_t <= 0.0:
		_borda_t = 0.5
		_conferir_bordas()
	# equipou/tirou/comprou a águia (inventário, loja, conta de volta da nuvem): confere de tempos em tempos
	_aguia_t -= dt
	if _aguia_t <= 0.0:
		_aguia_t = 0.5
		pet_changed()
	if not searching:
		return
	if social.soc.in_team() and not social.soc.all_ready():
		searching = false                          # alguém deixou de estar pronto: volta a aguardar
		_stop_queue()
		_refresh()
		return
	search_t += dt
	var s := int(search_t)
	go_lbl.text = "CANCELAR"
	mode_state.text = Game.t("PROCURANDO PARTIDA  %02d:%02d") % [s / 60, s % 60]
	if Game.sel.tab == "sq" and _q_info.is_empty():
		if search_t < CS_WAIT:
			return                                 # Contra Squad: ainda procurando a outra equipe
		if _queue and is_instance_valid(_queue) and _queue.call("em_proposta") and search_t < CS_WAIT + 11.0:
			_queue.set("sem_novas", true)
			return                                 # proposta minha no ar (o outro pode já ter ido): espero a resposta
	if search_t > 3.0:
		searching = false
		# equipe: o dono avisa todos (mesma partida: avião, zona e loot iguais)
		var so = social.soc
		var info: Dictionary = so.new_match_info() if _q_info.is_empty() else _q_info
		_stop_queue()
		Game.sel["match"] = info
		if so.in_team():
			so.start_match(info)
		if Game.sel.tab == "tr" and not Game.island_visit():
			Game.sel["train_zone"] = "campo"      # treino começa no Campo, de mãos vazias
			Game.sel.map = "Campo de Treino"
			Game.carry = {}
		Game.save()
		Game.go_match()

func _training() -> void:
	Game.sel.tab = "tr"
	Game.sel.map = "Campo de Treino"
	Game.sel["train_zone"] = "campo"
	Game.carry = {}
	_refresh()
	_start()

## tamanho da equipe segue quem está nela: Solo com 1 amigo vira Dupla, com 2 vira Trio, com 3 vira Squad
## (nos outros modos: 3 x 3 -> 4 x 4, 1 x 1 -> 2 x 2). Só aumenta; quem escolhe é o dono.
const TEAM_SIZE := {"solo": 1, "duo": 2, "trio": 3, "squad": 4, "3v3": 3, "4v4": 4, "1v1": 1, "2v2": 2}
const TEAM_OPTS := {"br": ["solo", "duo", "trio", "squad"], "sq": ["trio", "squad"], "du": ["1v1", "2v2"]}

func _fit_team() -> void:
	var so = social.soc
	if not so.is_leader():
		return
	var n: int = so.members().size()
	var opts: Array = TEAM_OPTS.get(Game.sel.tab, [])
	if opts.is_empty() or int(TEAM_SIZE.get(Game.sel.team, 4)) >= n:
		return
	var pick: String = opts[opts.size() - 1]
	for o in opts:
		if int(TEAM_SIZE[o]) >= n:
			pick = o
			break
	if pick != Game.sel.team:
		Game.sel.team = pick
		Game.save()

## o dono mudou o modo: quem está na equipe dele passa a mostrar o mesmo
func _leader_mode(md: Dictionary) -> void:
	for k in ["tab", "team", "map", "ranked", "fill"]:
		if md.has(k):
			Game.sel[k] = md[k]
	Game.save()
	# o dono trocou para um modo com um mapa que não tenho (ou para a Ranqueada, ainda bloqueada para mim): deixo de
	# estar pronto (o botão volta a PRONTO)
	var so = social.soc if social else null
	var mp := _mapa_sel()
	var nao := (mp != "" and not Baixar.ok(mp)) or (_ranq_sel() and not RTS.pode_ranqueada())
	if so and so.in_team() and not so.is_leader() and so.is_ready(so.me) and nao:
		so.set_ready(false)
	_refresh()

func _mode_select() -> void:
	# na equipe só o dono escolhe o modo (quem não é o dono e não tem o mapa: tocar na foto escura baixa)
	if social and social.soc.in_team() and not social.soc.is_leader():
		var mp := _mapa_sel()
		if mp != "" and Nuvem.falta([mp]) and not Baixar.fila.has(mp):
			_pedir([mp])
		return
	var ms: Node = load("res://scripts/mode_select.gd").new()
	ms.done = func(): _refresh()
	add_child(ms)

## MISSÕES em tela cheia (scripts/missions_screen.gd; regras em scripts/missions.gd)
func _missions() -> void:
	var ms: CanvasLayer = load("res://scripts/missions_screen.gd").new()
	ms.lobby = self
	add_child(ms)

## RANKING MUNDIAL em tela cheia (scripts/ranking.gd)
func _ranking() -> void:
	var rk: CanvasLayer = load("res://scripts/ranking.gd").new()
	rk.lobby = self
	add_child(rk)

## loja em tela cheia (scripts/shop.gd); "tab" abre direto numa seção
func _shop(tab := "skin") -> void:
	if tab == "dz" or tab == "din":
		preload("res://scripts/shop.gd").open_recarga(self, tab)      # moedas e dinheiro: tela de RECARGA
		return
	var sh: CanvasLayer = load("res://scripts/shop.gd").new()
	add_child(sh)
	if tab != "skin":
		sh.call_deferred("show_tab", tab)

## PERSONAGENS em tela cheia (scripts/char_select.gd): escolher com qual personagem jogar
func _characters() -> void:
	var cs: CanvasLayer = load("res://scripts/char_select.gd").new()
	cs.set("lobby", self)
	add_child(cs)

func _inventory(cat := "roupas") -> void:
	# vestuário em tela cheia (scripts/wardrobe.gd): categorias, cartões por raridade e o personagem no meio.
	# cat: categoria (só abre a lista de seções dela) ou seção (já abre com os itens: "cima", "oculos", "pet"...)
	var wd: CanvasLayer = load("res://scripts/wardrobe.gd").new()
	wd.set("lobby", self)
	wd.set("cat0", cat)
	add_child(wd)

## ARMAS em tela cheia (scripts/armas_screen.gd): categorias, as armas de cada uma e as skins de cada arma
func _weapons() -> void:
	var a: CanvasLayer = load("res://scripts/armas_screen.gd").new()
	a.set("lobby", self)
	add_child(a)

func _root_ctl(layer: CanvasLayer) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(c)
	return c

## AMIGOS em tela cheia (convidar para a equipe, amigos, pedidos, adicionar, bloqueados...)
func _friends(tab := "") -> void:
	if invite and is_instance_valid(invite):
		invite.close()
	invite = load("res://scripts/friends_screen.gd").new()
	invite.set("lobby", self)
	invite.set("soc", social.soc)
	if tab == "" and social.soc.requests.size() > 0 and not social.soc.in_team():
		tab = "pedidos"                       # tem pedido novo esperando: abre nos pedidos
	if tab != "":
		invite.set("tab", tab)
	add_child(invite)

## PERFIL DO JOGADOR em tela cheia (scripts/profile_screen.gd); só o próprio jogador abre o dele
func _profile() -> void:
	var ps: CanvasLayer = load("res://scripts/profile_screen.gd").new()
	ps.set("lobby", self)
	add_child(ps)

func _mail() -> void:
	social.open_mail()

## vagas da equipe: quem já está aparece (toque abre o cartão); vazia abre os amigos para convidar
func _slot_tap(i: int) -> void:
	var others: Array = social.soc.members().filter(func(x): return x != social.soc.me)
	if i < others.size():
		social.open_card(String(others[i]))
	else:
		_friends("convidar")

## social mudou: vagas da equipe, aviso de mensagens (número em _refresh) e botão de iniciar
func social_changed() -> void:
	var s = social.soc
	var others: Array = s.members().filter(func(x): return x != s.me)
	for i in _slots.size():
		var sl: Panel = _slots[i]
		var ic: TextureRect = sl.get_node("I")
		var filled := i < others.size()
		ic.texture = load("res://assets/icons/" + ("user" if filled else "plus") + ".svg")
		# parceiro pronto em verde; aguardando apagado
		var pronto: bool = filled and s.is_ready(String(others[i]))
		ic.modulate = (TEMA.VERDE_CLARO if pronto else Color(TEMA.TEXTO, 0.72)) if filled else Color(TEMA.TEXTO_2, 0.95)
		_pinta_vaga(sl, "pronta" if pronto else ("ocupada" if filled else "livre"))
	if _fr_badge:
		var nr: int = s.requests.size()
		_fr_badge.visible = nr > 0
		(_fr_badge.get_node("N") as Label).text = str(mini(nr, 9))
		_badge_ajusta(_fr_badge)
	_refresh()

## o dono da equipe começou: todo mundo entra junto
func _team_go(d: Dictionary) -> void:
	if BANIMENTO.tela(self) != null:
		return                                    # banido não entra com a equipe
	if int(d.get("b", 0)) != int(Game.version.get("build", 0)):
		# o dono está com outra versão do jogo (aviso sem "b": versão de antes da 0.99.183): versões diferentes não
		# caem na mesma partida (cada versão tem a sua sala em match_net.gd), então fica no saguão e avisa
		DZUI.som("negado")
		Nuvem.aviso(self, Game.t("A equipe começou a partida, mas o dono está com outra versão do jogo. Quem estiver com a versão antiga precisa fechar e abrir o jogo para atualizar."))
		return
	var mp := Baixar.mapa_de(String(d.get("tab", Game.sel.tab)), String(d.get("map", Game.sel.map)))
	if mp != "" and not Baixar.ok(mp):
		# sem o mapa não dá para entrar: fica no saguão e avisa (o dono já tinha sido avisado de quem não tem)
		_sem_mapa(mp, Game.t("A equipe começou a partida, mas você ainda não baixou o mapa %s.") % Baixar.nome_mapa(mp))
		return
	if String(d.get("tab", Game.sel.tab)) == "br" and bool(d.get("ranked", false)) and not RTS.pode_ranqueada():
		_sem_nivel(Game.t("A equipe começou uma Ranqueada, mas você ainda não chegou ao nível %d do Passe.") % RTS.NIVEL_RANQ)
		return
	if d.has("tab"):
		Game.sel.tab = String(d.tab)
		Game.sel.map = String(d.get("map", Game.sel.map))
		Game.sel.team = String(d.get("team", Game.sel.team))
	if d.has("ranked"):
		Game.sel.ranked = bool(d.ranked)
	if d.has("fill"):
		Game.sel.fill = bool(d.fill)          # completar com bots: o mesmo que o dono escolheu
	Game.sel["match"] = d
	Game.save()
	Game.go_match()

## veículos do cenário (buggy, helicóptero): trocou a skin no inventário -> pinta de novo
var _veh := {}
func veh_skins_changed() -> void:
	var VS = preload("res://scripts/veh_skin.gd")
	for k in _veh:
		if is_instance_valid(_veh[k]):
			VS.apply(String(k), _veh[k], VS.equipped(String(k)))

# ---------------- downloads (mapas e skins que não vêm no APK) ----------------

## DOWNLOADS em tela cheia (scripts/downloads_screen.gd): os mapas e os pacotes de skins
func _downloads() -> void:
	var d: CanvasLayer = load("res://scripts/downloads_screen.gd").new()
	d.set("lobby", self)
	add_child(d)

## mapa que o modo escolhido precisa ("" = vem no jogo: treino e Ilha de Passeio)
func _mapa_sel() -> String:
	return Baixar.mapa_de(String(Game.sel.tab))

func _pedir(ids: Array) -> void:
	var r := Baixar.pedir(ids)
	if r != "":
		Nuvem.aviso(self, r)
	_refresh()

## este celular não tem o mapa: avisa e oferece baixar (já baixando: mostra quanto falta)
func _sem_mapa(mapa: String, txt := "") -> void:
	if txt == "":
		txt = Game.t("Você ainda não baixou o mapa %s.") % Baixar.nome_mapa(mapa)
	var e := Baixar.estado(mapa)
	if e == "baixando":
		Nuvem.aviso(self, txt + Game.t("\nBaixando: %s / %s") % [Nuvem.mb(Baixar.baixado(mapa)), Nuvem.mb(Baixar.tamanho(mapa))])
		return
	if e == "fila":
		Nuvem.aviso(self, txt + "\nEle já está na fila de downloads.")
		return
	Nuvem.pergunta(self, "MAPA NÃO BAIXADO", txt + "\nTamanho: " + Nuvem.mb(Baixar.tamanho(mapa)), [
		["AGORA NÃO", "close", "dark", Callable()],
		["BAIXAR", "baixar", "hot", func(): _pedir([mapa])],
	])

## quem da equipe (menos eu) não tem o mapa (pelo cartão de cada um; cartão sem a lista: não dá para saber, entra)
func _faltam_mapa(mapa: String) -> Array:
	var out := []
	var so = social.soc if social else null
	if mapa == "" or so == null:
		return out
	for m in so.members():
		var id := String(m)
		if id == String(so.me):
			continue
		var mp = (so.card(id) as Dictionary).get("mp")
		if mp is Array and not (mp as Array).has(mapa):
			out.append(id)
	return out

## quem da equipe (menos eu) não pode jogar a Ranqueada (pelo cartão; cartão sem a informação: não dá para saber, entra)
func _faltam_nivel() -> Array:
	var out := []
	var so = social.soc if social else null
	if so == null:
		return out
	for m in so.members():
		var id := String(m)
		if id == String(so.me):
			continue
		var rq = (so.card(id) as Dictionary).get("rq")
		if rq is bool and not rq:
			out.append(id)
	return out

## quem da equipe (menos eu) está com outra versão do jogo, pelo cartão ("b" = build). Cartão com a lista de mapas e
## sem "b" é de antes da 0.99.183 (versão velha); cartão que ainda não chegou: não dá para saber, entra.
## Versões diferentes não caem na mesma partida (cada versão tem a sua sala em match_net.gd)
func _versao_outra() -> Array:
	var out := []
	var so = social.soc if social else null
	if so == null:
		return out
	var eu := int(Game.version.get("build", 0))
	for m in so.members():
		var id := String(m)
		if id == String(so.me):
			continue
		var c: Dictionary = so.card(id)
		if c.has("mp") and int(c.get("b", 0)) != eu:
			out.append(id)
	return out

## alguém da equipe está numa versão mais nova que a minha: quem precisa atualizar sou eu
func _sou_velho(ids: Array) -> bool:
	var eu := int(Game.version.get("build", 0))
	for id in ids:
		if int((social.soc.card(String(id)) as Dictionary).get("b", 0)) > eu:
			return true
	return false

## "Ana", "Ana e Bia", "Ana, Bia e Caio"
func _nomes(ids: Array) -> String:
	var so = social.soc
	var nomes := PackedStringArray()
	for id in ids:
		nomes.append(String((so.card(String(id)) as Dictionary).get("n", id)))
	if nomes.size() <= 1:
		return nomes[0] if nomes.size() == 1 else ""
	return ", ".join(nomes.slice(0, nomes.size() - 1)) + " e " + nomes[nomes.size() - 1]

## dono tocou em INICIAR e alguém da equipe não pode jogar (sem o mapa, com outra versão do jogo e/ou, na Ranqueada, sem o nível do Passe):
## mostra quem é e pergunta se expulsa da equipe
func _expulsar(ids: Array, mapa: String, sem_nv: Array = [], ver: Array = []) -> void:
	var so = social.soc
	var todos: Array = []
	for id in ver + ids + sem_nv:
		if not todos.has(id):
			todos.append(id)
	var linhas := PackedStringArray()
	if not ver.is_empty():
		linhas.append((Game.t("%s está com uma versão antiga do jogo: precisa fechar e abrir o jogo para atualizar.") if ver.size() == 1
			else Game.t("%s estão com uma versão antiga do jogo: precisam fechar e abrir o jogo para atualizar.")) % _nomes(ver))
	if not ids.is_empty():
		linhas.append((Game.t("%s ainda não baixou o mapa %s.") if ids.size() == 1 else Game.t("%s ainda não baixaram o mapa %s.")) % [_nomes(ids), Baixar.nome_mapa(mapa)])
	if not sem_nv.is_empty():
		linhas.append((Game.t("%s ainda não chegou ao nível %d do Passe para jogar a Ranqueada.") if sem_nv.size() == 1
			else Game.t("%s ainda não chegaram ao nível %d do Passe para jogar a Ranqueada.")) % [_nomes(sem_nv), RTS.NIVEL_RANQ])
	var um := todos.size() == 1
	linhas.append((Game.t("Deseja expulsar %s da equipe?") % _nomes(todos)) if um else Game.t("Deseja expulsá-los da equipe?"))
	var titulo := "MAPA NÃO BAIXADO"
	if not sem_nv.is_empty():
		titulo = "RANQUEADA BLOQUEADA" if ids.is_empty() else "NÃO DÁ PARA INICIAR"
	if not ver.is_empty():
		titulo = "VERSÃO DIFERENTE" if ids.is_empty() and sem_nv.is_empty() else "NÃO DÁ PARA INICIAR"
	Nuvem.pergunta(self, titulo, "\n".join(linhas), [
		["NÃO", "close", "dark", Callable()],
		["EXPULSAR", "kick", "red", func():
			for id in todos:
				so.kick(String(id))
			_refresh()],
	])

## o modo escolhido é a Ranqueada (só existe no Battle Royale)
func _ranq_sel() -> bool:
	return String(Game.sel.tab) == "br" and bool(Game.sel.get("ranked", false))

## Ranqueada fechada para mim (1ª temporada, abaixo do nível do Passe): sozinho ou dono, o modo fica no Normal (na
## equipe de outro, quem manda é o dono); mudou (subi de nível, temporada nova): a equipe fica sabendo pelo cartão
func _ranq_check() -> void:
	var pode := RTS.pode_ranqueada()
	var so = social.soc if social else null
	if not pode and bool(Game.sel.get("ranked", false)) and (so == null or not so.in_team() or so.is_leader()):
		Game.sel.ranked = false
		Game.save()
	if pode != _rq_antes:
		_rq_antes = pode
		if so:
			so.publish_card()

## a Ranqueada ainda está bloqueada para mim: avisa o nível que abre e quanto já tenho
func _sem_nivel(txt := "") -> void:
	var f: Array = RTS.falta_ranq()
	if txt == "":
		txt = Game.t("Na sua primeira temporada, a Ranqueada abre no nível %d do Passe.") % int(f[1])
	Nuvem.pergunta(self, "RANQUEADA BLOQUEADA", txt + Game.t("\nVocê está no nível %d de %d. O XP do Passe vem das partidas do Clássico.") % [mini(int(f[0]), int(f[1])), int(f[1])], [
		["OK", "check", "hot", Callable()],
	])

## o download andou (fila, terminou, manifesto novo): a equipe fica sabendo se agora tenho o mapa e o que acabou
## de chegar aparece no personagem e nos veículos do saguão
func _baixou(id: String) -> void:
	var mp := Baixar.mapas_ok()
	if mp != _mp_antes:
		_mp_antes = mp
		if social and social.soc:
			social.soc.publish_card()
	_nv_falta = _falta_aviso()
	if id != "" and Baixar.ok(id) and not Baixar.fila.has(id):
		if ch and id.begins_with("roupa:"):
			Outfit.apply_all(ch)
		elif id.begins_with("veiculo:"):
			veh_skins_changed()
	if ui:
		_refresh()

## ponto amarelo na nuvem: falta baixar um mapa ou algo baixado tem versão nova
func _falta_aviso() -> bool:
	for id in Baixar.NOME_MAPA:
		if Baixar.baixavel(String(id)) and not Baixar.ok(String(id)):
			return true
	for id in Baixar.inst:
		if Baixar.desatualizado(String(id)):
			return true
	return false

## nuvem do canto: barrinha do que está baixando agora (a nuvem "respira") e o ponto amarelo
func _nuvem_tick(dt: float) -> void:
	if _nv_btn == null:
		return
	_nv_t += dt
	var cur := String(Baixar.fila[0]) if not Baixar.fila.is_empty() else ""
	var anda := cur != "" and not Baixar.pausa
	_nv_bar.visible = anda
	if anda:
		_nv_fill.size.x = _nv_bar.size.x * clampf(float(Baixar.baixado(cur)) / maxf(1.0, float(Baixar.tamanho(cur))), 0.0, 1.0)
		_nv_ic.modulate.a = 0.72 + 0.28 * sin(_nv_t * 4.0)
	else:
		_nv_ic.modulate.a = 1.0
	_nv_dot.visible = _nv_falta and not anda

## saguão pronto: se a internet caiu numa partida e o jogo foi reiniciado, pergunta se continua; senão, na primeira
## entrada do dia com o prêmio diário esperando, abre o calendário
func _ao_entrar() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or get_tree().current_scene != self:
		return
	var w := get_tree().root.get_node_or_null("VigiaInternet")
	if w and w.get("ui") and w.ui.has_method("offer"):
		w.ui.offer()
		if bool(w.ui.get("_offered")):
			return                        # a pergunta da partida vem primeiro; o DIÁRIO fica com a bolinha
	_dzr_vencidos()
	_diario_auto()

## PRÊMIO DIÁRIO em tela cheia (scripts/diario_tela.gd; regras e prêmios em scripts/diario.gd)
func _diario() -> void:
	var dt: CanvasLayer = load("res://scripts/diario_tela.gd").new()
	dt.lobby = self
	add_child(dt)

## bolinha vermelha do botão DIÁRIO: o prêmio de hoje ainda não foi pego
func _diario_aviso() -> void:
	if _diario_badge and is_instance_valid(_diario_badge):
		_diario_badge.visible = DIARIO.pode()

## abre o calendário sozinho uma vez por dia (a primeira entrada no saguão com o prêmio esperando); nunca por cima
## de outra tela cheia
func _diario_auto() -> void:
	if not DIARIO.pode() or Game.args().has("--semdiario"):
		return
	var hoje := DIARIO.hoje()
	if int(Game.settings.get("diario_auto", 0)) == hoje:
		return
	for c in get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer >= 19 and (c as CanvasLayer).visible:
			return
	Game.settings["diario_auto"] = hoje
	Game.save()
	_diario()

# ---------------- DZ ROYALE ----------------
## cartão do evento DZ ROYALE no alto, ao lado da placa do jogador: grafite quente com o acabamento dourado queimado,
## o cartão transformado e o nome; NOVO (oliva) até a primeira abertura, depois a bolinha com quantos cartões dá para
## usar (transformados + transformações possíveis)
func _dzr_botao() -> void:
	var ex := {"cor_topo": Color("2b2317", 0.95), "cor_base": Color("120f0a", 0.96), "cor_borda": Color(TEMA.AMBAR, 0.72),
		"cor_borda_base": Color(TEMA.AMBAR_ESC, 0.55), "cor_filete": Color(TEMA.AMBAR_CLARO, 0.32), "chanfros": [14, 0, 14, 0],
		"faixa_lado": SIDE_LEFT, "faixa": 3.0, "cor_faixa": TEMA.AMBAR, "hachura": 6.0, "hachura_larg": 1.2, "hachura_ang": 60.0,
		"cor_hachura": Color(TEMA.AMBAR, 0.12), "hachura_area": Rect2(0.8, 0, 0.2, 1), "riscos": 4, "riscos_lado": SIDE_BOTTOM,
		"riscos_pos": 1.0, "cor_riscos": Color(TEMA.AMBAR, 0.45), "brilho_cor": Color(TEMA.AMBAR, 0.1), "brilho_alt": 0.7,
		"cantoneira": 0.0, "margens": [0, 0]}
	var exa := ex.duplicate()
	exa.merge({"cor_topo": Color("17130c", 0.97), "cor_base": Color("231c11", 0.97), "cor_filete": Color(0, 0, 0, 0),
		"cor_borda": Color(TEMA.AMBAR_CLARO, 0.85), "sombra": 2.0}, true)
	var b := _btn(0, Vector2(_esq + PLACA.x + 12.0, TOPO_Y), DZR_TAM, TEMA.caixa_painel("elevado", ex),
		TEMA.caixa_painel("elevado", exa), _dz_royale, "abrir")
	_entra(b, Vector2(0, -20), 0.04)
	var card := TextureRect.new()
	card.texture = load("res://assets/dz_royale/cartao_transformado_p.png")
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(7, 13)
	card.size = Vector2(66, 46)
	card.pivot_offset = Vector2(33, 23)
	card.rotation = -0.08
	b.add_child(card)
	var t := TEMA.rotulo(b, "", "titulo_secao", TEMA.AMBAR_CLARO)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t.add_theme_font_size_override("font_size", 25)
	t.position = Vector2(80, 7)
	t.text = "DZ ROYALE"
	DZUI.cabe(t, DZR_TAM.x - 80 - 14)
	var st := TEMA.rotulo(b, "", "legenda", TEMA.TEXTO_2)
	st.position = Vector2(81, 41)
	st.size = Vector2(DZR_TAM.x - 81 - 10, 20)
	st.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	st.text = "CARTÕES E BAÚS"
	DZUI.cabe(st, DZR_TAM.x - 81 - 10, 0.8)
	_dzr_badge = _badge(b)
	(_dzr_badge.get_node("N") as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	TEMA.pulso(_dzr_badge, "escala", 0.48, 1.0)
	_dzr_badge.visible = false
	_dzr_aviso()

## DZ ROYALE em tela cheia (scripts/dz_royale/dzr_tela.gd; regras em dzr.gd, configuração em dzr_config.gd)
func _dz_royale() -> void:
	var t: CanvasLayer = load("res://scripts/dz_royale/dzr_tela.gd").new()
	t.lobby = self
	add_child(t)

## bolinha do botão DZ ROYALE
func _dzr_aviso() -> void:
	if not _dzr_badge or not is_instance_valid(_dzr_badge):
		return
	var D = Game.profile.get("dzr")
	var l := _dzr_badge.get_node("N") as Label
	if not (D is Dictionary) or int(D.get("visto", 0)) == 0:
		l.text = Game.t("NOVO")
		_dzr_badge.add_theme_stylebox_override("panel", TEMA.caixa_badge(TEMA.OLIVA))
		_dzr_badge_tam(maxf(48.0, DZUI.largura(l) + 16.0))
		_dzr_badge.visible = true
		return
	_dzr_badge.add_theme_stylebox_override("panel", TEMA.caixa_badge(TEMA.VERMELHO))
	var n := DZROY.transformados() + DZROY.transformacoes_possiveis()
	_dzr_badge.visible = n > 0
	l.text = str(mini(n, 99))
	_dzr_badge_tam(24.0 if n < 10 else 32.0)     # número: bolinha redonda (dois dígitos, um pouco mais larga)

## largura da bolinha do DZ ROYALE (o lado direito fica no mesmo lugar: no canto do cartão)
func _dzr_badge_tam(w: float) -> void:
	_badge_tam(_dzr_badge, w)

## prêmios do DZ ROYALE que venceram: avisa uma vez e veste o padrão no personagem e nos veículos do saguão.
## Nunca por cima de outra tela cheia (fica para a próxima checagem)
func _dzr_vencidos() -> void:
	for c in get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer >= 19 and (c as CanvasLayer).visible:
			return
	var venc: Array = DZROY.vencidos()
	if venc.is_empty():
		return
	Game.save()
	if ch and is_instance_valid(ch):
		Outfit.apply_all(ch)
	veh_skins_changed()
	var nomes := []
	for it in venc:
		nomes.append(Game.t(String(it.get("nome", ""))))
		if nomes.size() >= 3:
			break
	var txt := ", ".join(nomes)
	if venc.size() > 3:
		txt += Game.t(" e mais %d") % (venc.size() - 3)
	Nuvem.aviso(self, Game.t("O tempo destes prêmios do DZ ROYALE acabou: %s") % txt)

## CLÃ em tela cheia (scripts/cla_tela.gd; dados, nuvem e regras em scripts/cla.gd)
func _cla() -> void:
	var ct: CanvasLayer = load("res://scripts/cla_tela.gd").new()
	ct.lobby = self
	add_child(ct)

## número vermelho do botão CLÃ: pedidos para entrar (Oficial para cima), convites e chat não lido
func _cla_aviso(_x = null) -> void:
	if _cla_badge == null or not is_instance_valid(_cla_badge):
		return
	var k: Node = get_tree().root.get_node_or_null("Cla") if is_inside_tree() else null
	var n: int = int(k.avisos()) if k else 0
	_cla_badge.visible = n > 0
	(_cla_badge.get_node("N") as Label).text = str(mini(n, 99))
	_badge_ajusta(_cla_badge)

## o clã fica vivo no jogo todo (nó /root/Cla): o saguão só escuta e pede para conferir na nuvem (no máximo
## 1x por minuto; o MQTT do clã avisa pedidos, convites e chat na hora)
func _ligar_cla() -> void:
	var k: Node = CLA.get_or_make()
	for sg in ["mudou", "convites_mudou", "chat_novo"]:
		if not k.is_connected(sg, _cla_aviso):
			k.connect(sg, _cla_aviso)
	k.atualizar(false)
	_cla_aviso()

## PASSE DE BATALHA em tela cheia (scripts/battle_pass_screen.gd)
func _pass() -> void:
	var bp: CanvasLayer = load("res://scripts/battle_pass_screen.gd").new()
	bp.lobby = self
	add_child(bp)

## PRESENTES em tela cheia (scripts/presentes_screen.gd): o que o jogo deu (boas-vindas, cartão de troca de nome...)
func _gift() -> void:
	var ps: CanvasLayer = load("res://scripts/presentes_screen.gd").new()
	ps.lobby = self
	add_child(ps)

## configurações em tela cheia (scripts/settings_screen.gd)
func _settings() -> void:
	add_child(load("res://scripts/settings_screen.gd").new())

# ---------------- SALA PERSONALIZADA (Cartão Criar Sala) ----------------
## botão SALAS (ao lado do INICIAR, secundário): a lista de salas para entrar e o CRIAR SALA
func _salas_btn() -> void:
	var tam := Vector2(BLOCO_W - INICIAR_TAM.x - 8.0, INICIAR_TAM.y)
	var b := _btn(2, Vector2(_esq + INICIAR_TAM.x + 8.0, -BAIXO - INICIAR_TAM.y), tam,
		TEMA.caixa_botao("secundario", "normal", {"chanfros": [10, 0, 10, 0], "margens": [0, 0]}),
		TEMA.caixa_botao("secundario", "pressed", {"chanfros": [10, 0, 10, 0], "margens": [0, 0]}), _salas, "abrir")
	_entra(b, Vector2(-28, 0), 0.11)
	DZUI.icon(b, "team", Vector2(roundf((tam.x - 36.0) * 0.5), 9), 36, TEMA.TEXTO)
	var l := TEMA.rotulo(b, "", "botao", TEMA.TEXTO)
	l.add_theme_font_override("font", TEMA.fonte_titulo(0))
	l.add_theme_font_size_override("font_size", 19)
	l.position = Vector2(4, tam.y - 35)
	l.size = Vector2(tam.x - 8, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = "SALAS"
	DZUI.cabe(l, tam.x - 10, 0.8)

## dá para ir para uma sala agora? Banido não joga; procurando partida, para. (O mapa próprio do Contra Squad vem no
## jogo; as Arenas da Ilha precisam do mapa da ilha: quem cria a sala escolhe e a sala de espera confere)
func _sala_pode() -> bool:
	if BANIMENTO.tela(self) != null:
		return false
	if searching:
		searching = false
		_stop_queue()
		_refresh()
	return true

## CRIAR SALA em tela cheia (sala_criar.gd). Precisa de um Cartão Criar Sala: o comprado é gasto quando a partida começa;
## o do Passe vale à vontade até vencer. ate: o cartão escolhido no inventário (-1: qualquer um)
func _criar_sala(ate := -1) -> void:
	if not CT.tem_sala():
		DZUI.som("negado")
		Nuvem.pergunta(self, "CARTÃO CRIAR SALA", Game.t("Para criar uma sala você precisa de um Cartão Criar Sala.\nCompre na LOJA > ITENS (%d Moedas DZ) ou ganhe no Passe.") % CT.PRECO_SALA, [
			["AGORA NÃO", "close", "dark", Callable()],
			["LOJA", "shop", "hot", func(): _shop("item")],
		])
		return
	if not _sala_pode():
		return
	var sc: CanvasLayer = load("res://scripts/sala_criar.gd").new()
	sc.lobby = self
	sc.ct_ate = ate
	add_child(sc)

## SALAS em tela cheia (salas_lista.gd): as salas abertas (a privada pede a senha) e entrar pelo código
func _salas() -> void:
	if not _sala_pode():
		return
	var sl: CanvasLayer = load("res://scripts/salas_lista.gd").new()
	sl.lobby = self
	add_child(sl)

## sala de espera: dá para ficar PRONTO? ("" = sim; senão o aviso). O mapa da sala (e se ele precisa ser baixado) a
## própria sala de espera confere: aqui fica o que é do saguão
func _sala_pode_pronto() -> String:
	return ""

## sala de espera: o dono pode INICIAR? (o cartão pode ter vencido enquanto esperava)
func _sala_pode_iniciar() -> String:
	if not CT.tem_sala():
		return Game.t("Seu Cartão Criar Sala acabou. Compre outro na LOJA > ITENS para iniciar a partida.")
	return _sala_pode_pronto()

## a partida da sala começou (todos recebem o mesmo info de sala_net.gd): o dono gasta o cartão comprado (o do Passe
## não é gasto) e todos entram. O modo que estava escolhido no saguão volta depois da partida (_sala_volta)
func _sala_comecou(info: Dictionary) -> void:
	if String(info.get("host", "")) == String(Game.profile.id):
		CT.gastar_sala()
	Game.sel["sala_volta"] = {"tab": String(Game.sel.get("tab", "br")), "team": String(Game.sel.get("team", "squad")),
		"map": String(Game.sel.get("map", ""))}
	Game.sel.tab = "sq"                           # a tela de carregamento já é a do Contra Squad
	Game.sel.team = String(info.get("team", "4v4"))
	# o mapa da sala: o próprio do Contra Squad (padrão) ou as Arenas da Ilha
	var PF = load("res://scripts/mapa_perfil.gd")
	Game.sel.map = PF.ARENAS_ILHA if String(info.get("map", "")) == PF.ARENAS_ILHA else PF.CS1
	# o microfone continua como estava na sala de espera (sala_espera.gd guarda em sala_mic antes de desligar a voz;
	# main.gd: ligado = fala com a EQUIPE)
	Game.sel["sala_mic"] = bool(Game.sel.get("sala_mic", false))
	Game.sel["match"] = info
	Game.save()
	Game.go_match()

## voltou da partida da sala: o modo escolhido antes dela (a partida troca para Contra Squad 1 x 1/2 x 2/4 x 4)
func _sala_volta() -> void:
	var v = Game.sel.get("sala_volta")
	if not (v is Dictionary):
		return
	Game.sel.erase("sala_volta")
	for k in ["tab", "team", "map"]:
		if String((v as Dictionary).get(k, "")) != "":
			Game.sel[k] = String(v[k])
	Game.save()

