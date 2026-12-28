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
const DARK := Color(0.04, 0.06, 0.09, 0.72)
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
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.3)
		sb.set_corner_radius_all(8)
		sb.set_border_width_all(4 if i == cur else 1)
		sb.border_color = DZUI.YEL if i == cur else Color(1, 1, 1, 0.2)
		cell.add_theme_stylebox_override("panel", sb)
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
		DZUI.hit(cell, func():
			Game.profile.pic = k
			Game.save()
			_av_img.texture = load("res://assets/ui/fotos/foto_%d.jpg" % k)
			var soc: Node = get_tree().root.get_node_or_null("Social")
			if soc:
				soc.publish_card()
			(m.layer as Node).queue_free(), "confirmar")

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

func _box(corner: int, pos: Vector2, size: Vector2, col := DARK, r := 6) -> Panel:
	var p := DZUI.panel(ui, Vector2.ZERO, Vector2.ZERO, col, r, Color(1, 1, 1, 0.14))
	_place(p, corner, pos, size)
	return p

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	# ---- perfil (canto de cima à esquerda) ----
	var prof := _box(0, Vector2(18, 14), Vector2(300, 76), Color(0.04, 0.06, 0.09, 0.62))
	var av := DZUI.panel(prof, Vector2(8, 8), Vector2(60, 60), Color(0.13, 0.17, 0.22), 6, DZUI.YEL)
	# foto de perfil (aparece no chat de abates e para os amigos); tocar nela troca
	_av_img = TextureRect.new()
	_av_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_av_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_av_img.position = Vector2(2, 2)
	_av_img.size = Vector2(56, 56)
	_av_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_av_img.texture = load("res://assets/ui/fotos/foto_%d.jpg" % clampi(int(Game.profile.get("pic", 0)), 0, 7))
	av.add_child(_av_img)
	rank_img = TextureRect.new()
	rank_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rank_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rank_img.position = Vector2(-16, 22)
	rank_img.size = Vector2(50, 50)
	rank_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.add_child(rank_img)
	name_lbl = DZUI.label(prof, "", Vector2(80, 6), 22, Color.WHITE, false, true)
	var idl := DZUI.label(prof, "ID " + str(Game.profile.id), Vector2(80, 34), 14, Color(0.75, 0.8, 0.85))
	DZUI.icon(prof, "copy", Vector2(80 + idl.get_minimum_size().x + 8, 36), 15, Color(0.75, 0.8, 0.85))
	var xb := DZUI.panel(prof, Vector2(80, 58), Vector2(200, 6), Color(1, 1, 1, 0.15), 3, Color(0, 0, 0, 0))
	xp_fill = DZUI.panel(xb, Vector2.ZERO, Vector2(0, 6), DZUI.YEL, 3, Color(0, 0, 0, 0))
	DZUI.hit(prof, _profile, "abrir")
	var avh := Control.new()
	avh.position = Vector2(8, 8)
	avh.size = Vector2(60, 60)
	prof.add_child(avh)
	DZUI.hit(avh, _profile, "abrir")     # minha foto: o meu perfil completo
	# ---- moedas DZ (compradas na loja) + dinheiro + botões (canto de cima à direita) ----
	var dp := _box(1, Vector2(-704, 18), Vector2(170, 40), Color(0.04, 0.06, 0.09, 0.62), 20)   # moedas juntas dos botões da direita
	var dzi := TextureRect.new()
	dzi.texture = load("res://assets/ui/moeda_dz_loja.png")
	dzi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dzi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dzi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dzi.position = Vector2(3, 2)
	dzi.size = Vector2(36, 36)
	dp.add_child(dzi)
	dz_lbl = DZUI.label(dp, "", Vector2(44, 7), 19, Color.WHITE, false, true)
	var dplus := DZUI.panel(dp, Vector2(134, 6), Vector2(28, 28), DZUI.YEL, 14, Color(0, 0, 0, 0))
	DZUI.icon(dplus, "plus", Vector2(6, 6), 16, Color("1a1405"))
	DZUI.hit(dp, func(): _shop("dz"), "abrir")
	var cp := _box(1, Vector2(-522, 18), Vector2(170, 40), Color(0.04, 0.06, 0.09, 0.62), 20)
	var cash := TextureRect.new()                       # dinheiro ganho nas partidas (maço de notas)
	cash.texture = load("res://assets/ui/dinheiro.png")
	cash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cash.position = Vector2(2, 1)
	cash.size = Vector2(38, 38)
	cp.add_child(cash)
	coins_lbl = DZUI.label(cp, "", Vector2(42, 7), 19, Color.WHITE, false, true)
	var plus := DZUI.panel(cp, Vector2(134, 6), Vector2(28, 28), DZUI.YEL, 14, Color(0, 0, 0, 0))
	DZUI.icon(plus, "plus", Vector2(6, 6), 16, Color("1a1405"))
	DZUI.hit(cp, func(): _shop("din"), "abrir")
	var tops := [["mail", _mail, "abrir"], ["friends", _friends, "abrir"], ["gear", _settings, "config"]]
	for i in tops.size():
		var tb := _box(1, Vector2(-244 + i * 76, 12), Vector2(64, 52), Color(0.04, 0.06, 0.09, 0.55), 8)
		DZUI.icon(tb, tops[i][0], Vector2(16, 10), 32)
		DZUI.hit(tb, tops[i][1], tops[i][2])     # a engrenagem tem som próprio (catraca)
		if i == 0:
			_mail_badge = DZUI.panel(tb, Vector2(46, -6), Vector2(24, 22), Color("e53935"), 11, Color(0, 0, 0, 0))
			var bl := DZUI.label(_mail_badge, "", Vector2(0, 0), 13, Color.WHITE, false, true)
			bl.name = "N"
			bl.size = Vector2(24, 22)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_mail_badge.visible = false
		elif i == 1:
			_fr_badge = DZUI.panel(tb, Vector2(46, -6), Vector2(24, 22), Color("e53935"), 11, Color(0, 0, 0, 0))
			var fl := DZUI.label(_fr_badge, "", Vector2(0, 0), 13, Color.WHITE, false, true)
			fl.name = "N"
			fl.size = Vector2(24, 22)
			fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_fr_badge.visible = false
	# ---- nuvem de downloads (mapas e pacotes de skins que não vêm no APK) ----
	_nv_btn = _box(1, Vector2(-320, 12), Vector2(64, 52), Color(0.04, 0.06, 0.09, 0.55), 8)
	_nv_ic = TextureRect.new()
	_nv_ic.texture = load("res://assets/icons/nuvem_baixar.svg")
	_nv_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_nv_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_nv_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nv_ic.position = Vector2(6, 0)
	_nv_ic.size = Vector2(52, 52)
	_nv_btn.add_child(_nv_ic)
	_nv_bar = DZUI.panel(_nv_btn, Vector2(10, 43), Vector2(44, 5), Color(1, 1, 1, 0.2), 2, Color(0, 0, 0, 0))
	_nv_fill = DZUI.panel(_nv_bar, Vector2.ZERO, Vector2(0, 5), DZUI.YEL, 2, Color(0, 0, 0, 0))
	_nv_bar.visible = false
	_nv_dot = DZUI.panel(_nv_btn, Vector2(48, -5), Vector2(18, 18), DZUI.YEL, 9, Color(0, 0, 0, 0.55))
	_nv_dot.visible = false
	DZUI.hit(_nv_btn, _downloads, "abrir")
	# ---- atalhos da esquerda (botões largos com ícone e nome) ----
	var left := [["shop", "LOJA", _shop], ["missions", "MISSÕES", _missions], ["chart", "RANKING", _ranking],
		["pass", "PASSE", _pass], ["gift", "PRESENTE", _gift], ["cla", "CLÃ", _cla]]
	for i in left.size():
		var it: Array = left[i]
		var sbtn := _side_btn(Vector2(18, 104 + i * 62), it[0], it[1], i == 0, it[2], false, "abrir")
		if it[0] == "cla":
			# o treino continua na escolha de modo (aba Treinamento); aqui fica o CLÃ com o número de avisos
			# bolinha redonda dentro do próprio botão, à direita do nome (por fora ela encostava no botão de cima)
			_cla_badge = DZUI.panel(sbtn, Vector2(182, 14), Vector2(26, 26), Color("e53935"), 13, Color(1, 1, 1, 0.9))
			_cla_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var cl := DZUI.label(_cla_badge, "", Vector2(0, 0), 15, Color.WHITE, false, true)
			cl.name = "N"
			cl.size = Vector2(26, 26)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_cla_badge.visible = false
		if it[0] == "gift":
			# presentes que faltam resgatar: número vermelho pulsando no canto do botão (presentes.gd)
			_gift_badge = DZUI.panel(sbtn, Vector2(192, -10), Vector2(30, 26), Color("e53935"), 13, Color(1, 1, 1, 0.9))
			_gift_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_gift_badge.pivot_offset = Vector2(15, 13)
			var gl := DZUI.label(_gift_badge, "", Vector2(0, 1), 15, Color.WHITE, false, true)
			gl.name = "N"
			gl.size = Vector2(30, 24)
			gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var gtw := _gift_badge.create_tween().set_loops()
			gtw.tween_property(_gift_badge, "scale", Vector2.ONE * 1.18, 0.45).set_trans(Tween.TRANS_SINE)
			gtw.tween_property(_gift_badge, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)
			_gift_badge.visible = false
	# ---- equipe (direita): você + vagas para convidar ----
	for i in 3:
		var sl := _box(1, Vector2(-92, 140 + i * 84), Vector2(70, 70), Color(0.04, 0.06, 0.09, 0.5), 35)
		var ic := DZUI.icon(sl, "plus", Vector2(21, 21), 28, Color(1, 1, 1, 0.8))
		ic.name = "I"
		var k := i
		DZUI.hit(sl, func(): _slot_tap(k), "abrir")
		_slots.append(sl)
	# ---- modo de jogo + INICIAR (baixo à esquerda) ----
	var mb := _box(2, Vector2(18, -214), Vector2(372, 92), Color(0.04, 0.06, 0.09, 0.72), 6)
	mode_img = TextureRect.new()
	mode_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mode_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mode_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mb.add_child(mode_img)
	mode_img.position = Vector2(6, 6)
	mode_img.size = Vector2(110, 80)
	mode_name = DZUI.label(mb, "", Vector2(128, 6), 26, Color.WHITE, true)
	mode_line = DZUI.label(mb, "", Vector2(130, 42), 13, Color(0.8, 0.85, 0.9))
	mode_state = DZUI.label(mb, "", Vector2(130, 64), 14, DZUI.YEL, false, true)
	DZUI.icon(mb, "next", Vector2(332, 32), 26, Color(1, 1, 1, 0.8))
	DZUI.hit(mb, _mode_select, "abrir")
	var go := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ffc21a")
	sb.skew = Vector2(0.15, 0)
	sb.set_corner_radius_all(3)
	sb.border_color = Color("fff0a8")
	sb.border_width_top = 3
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	go.add_theme_stylebox_override("panel", sb)
	ui.add_child(go)
	_place(go, 2, Vector2(30, -112), Vector2(340, 84))
	go_lbl = DZUI.label(go, "INICIAR", Vector2(0, 2), 56, Color("1a1405"), true)
	go_lbl.size = Vector2(340, 80)
	go_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.hit(go, _start, "")
	_salas_btn()
	# ---- botões de baixo à direita: inventário, armas, personagem e pet ----
	var tabs := [["backpack", "INVENTÁRIO", func(): _inventory("roupas")], ["rifle", "ARMAS", func(): _weapons()],
		["soldier", "PERSONAGEM", func(): _characters()], ["paw", "PET", func(): _inventory("pet")]]
	for i in tabs.size():
		_tile(Vector2(-4 * 112 - 14 + i * 112, -92), tabs[i][0], tabs[i][1], tabs[i][2])
	# ---- PRÊMIO DIÁRIO: em cima do PET, com a bolinha vermelha quando o prêmio de hoje está esperando ----
	var dt := _tile(Vector2(-126, -178), "calendario", "DIÁRIO", _diario)
	_diario_badge = DZUI.panel(dt, Vector2(84, -9), Vector2(28, 26), Color("e53935"), 13, Color(1, 1, 1, 0.9))
	_diario_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diario_badge.pivot_offset = Vector2(14, 13)
	var dl := DZUI.label(_diario_badge, "1", Vector2(0, 1), 15, Color.WHITE, false, true)
	dl.size = Vector2(28, 24)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var dtw := _diario_badge.create_tween().set_loops()
	dtw.tween_property(_diario_badge, "scale", Vector2.ONE * 1.18, 0.45).set_trans(Tween.TRANS_SINE)
	dtw.tween_property(_diario_badge, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)
	_diario_badge.visible = false
	# o dia vira à meia-noite com o saguão aberto: a bolinha aparece sozinha
	var dtm := Timer.new()
	dtm.wait_time = 30.0
	dtm.autostart = true
	dtm.timeout.connect(_diario_aviso)
	dtm.timeout.connect(_dzr_vencidos)
	ui.add_child(dtm)
	_dzr_botao()

## botão largo da esquerda: faixa inclinada, ícone num quadrado e o nome (o primeiro em destaque)
func _side_btn(pos: Vector2, ic: String, text: String, hot: bool, cb: Callable, badge := false, som := "abrir") -> Panel:
	var b := Panel.new()
	var sb := StyleBoxFlat.new()
	if hot:
		sb.bg_color = Color(DZUI.YEL.r, DZUI.YEL.g, DZUI.YEL.b, 0.92)
		sb.border_color = Color(1, 0.95, 0.75)
	else:
		sb.bg_color = Color(0.03, 0.04, 0.055, 0.78)
		sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.border_color = Color(1, 0.95, 0.75) if hot else DZUI.YEL
	sb.skew = Vector2(-0.14, 0)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	b.add_theme_stylebox_override("panel", sb)
	ui.add_child(b)
	_place(b, 0, pos, Vector2(220, 54))
	var c := Color("15110a") if hot else Color.WHITE
	DZUI.icon(b, ic, Vector2(18, 11), 32, c)
	var l := DZUI.label(b, text, Vector2(66, 0), 24, c, true)
	l.size = Vector2(150, 54)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DZUI.cabe(l, 150)
	if badge:
		var bd := DZUI.panel(b, Vector2(204, -6), Vector2(18, 18), Color("e53935"), 9, Color(1, 1, 1, 0.8))
		bd.name = "badge"
	DZUI.hit(b, cb, som)
	return b

## botão de baixo à direita: ícone grande em cima, nome embaixo, risco amarelo no alto
func _tile(pos: Vector2, ic: String, text: String, cb: Callable) -> Panel:
	var b := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.055, 0.8)
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1)
	sb.border_width_top = 3
	sb.border_color = Color(DZUI.YEL.r, DZUI.YEL.g, DZUI.YEL.b, 0.9)
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	b.add_theme_stylebox_override("panel", sb)
	ui.add_child(b)
	_place(b, 3, pos, Vector2(104, 78))
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(DZUI.YEL.r, DZUI.YEL.g, DZUI.YEL.b, 0.16))
	gr.set_color(1, Color(DZUI.YEL.r, DZUI.YEL.g, DZUI.YEL.b, 0.0))
	gt.gradient = gr
	gt.fill_from = Vector2(0.5, 0)
	gt.fill_to = Vector2(0.5, 1)
	g.texture = gt
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.position = Vector2(1, 3)
	g.size = Vector2(102, 40)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(g)
	DZUI.icon(b, ic, Vector2(33, 8), 38)
	var l := DZUI.label(b, text, Vector2(0, 50), 15, Color.WHITE, true)
	l.size = Vector2(104, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(l, 100)
	DZUI.hit(b, cb, "abrir")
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
	_cla_aviso()
	if _mail_badge:
		var nm := _mail_n()
		_mail_badge.visible = nm > 0
		(_mail_badge.get_node("N") as Label).text = str(mini(nm, 9))
	name_lbl.text = str(p.name)
	rank_img.texture = RANKS.icon(int(p.level))
	xp_fill.size.x = 200.0 * float(RANKS.progress(p)[2])
	coins_lbl.text = str(int(p.coins))
	dz_lbl.text = str(int(p.get("dz", 0)))
	mode_name.text = Game.sel.map
	mode_name.add_theme_font_size_override("font_size", 26)     # nome comprido (outras línguas): letra menor
	mode_name.position.y = 6
	mode_name.clip_text = false
	DZUI.cabe(mode_name, 200)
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
	if go_lbl.get_parent():
		var wait: bool = go_lbl.text == "AGUARDANDO"
		(go_lbl.get_parent() as Control).modulate = Color(0.6, 0.6, 0.6) if wait else Color(1, 1, 1)
	var img := {"br": "map_br", "sq": "map_sq", "du": "map_du", "tr": "map_tr"}
	var mk: String = "map_ilha" if Game.island_visit() else str(img.get(Game.sel.tab, "map_br"))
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
		ic.modulate = (Color(0.3, 0.85, 0.4) if s.is_ready(String(others[i])) else Color(1, 1, 1, 0.55)) if filled else Color(1, 1, 1, 0.8)
	if _fr_badge:
		var nr: int = s.requests.size()
		_fr_badge.visible = nr > 0
		(_fr_badge.get_node("N") as Label).text = str(mini(nr, 9))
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
		_nv_fill.size.x = 44.0 * clampf(float(Baixar.baixado(cur)) / maxf(1.0, float(Baixar.tamanho(cur))), 0.0, 1.0)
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
## botão DZ ROYALE no alto, ao lado do perfil: faixa inclinada violeta com brilho, o cartão transformado e o nome
## (o brilho respira e um reflexo passa de tempos em tempos); NOVO até a primeira abertura, depois a bolinha com
## quantos cartões dá para usar (transformados + transformações possíveis)
func _dzr_botao() -> void:
	var b := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1d0a33")
	sb.skew = Vector2(0.15, 0)
	sb.set_corner_radius_all(4)
	sb.border_color = Color("c12cff")
	sb.set_border_width_all(2)
	sb.border_width_bottom = 3
	sb.shadow_color = Color(0.76, 0.17, 1.0, 0.5)
	sb.shadow_size = 8
	b.add_theme_stylebox_override("panel", sb)
	b.clip_contents = true
	ui.add_child(b)
	_place(b, 0, Vector2(334, 16), Vector2(226, 58))
	var gl := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.63, 0.13, 0.94, 0.55))
	gr.set_color(1, Color(0.63, 0.13, 0.94, 0.0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.2, 0.5)
	gt.fill_to = Vector2(0.95, 0.5)
	gl.texture = gt
	gl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gl.position = Vector2(-20, -30)
	gl.size = Vector2(200, 118)
	b.add_child(gl)
	var card := TextureRect.new()
	card.texture = load("res://assets/dz_royale/cartao_transformado_p.png")
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(6, 7)
	card.size = Vector2(70, 44)
	card.pivot_offset = Vector2(35, 22)
	card.rotation = -0.1
	b.add_child(card)
	var t := DZUI.label(b, "DZ ROYALE", Vector2(80, 1), 24, Color("f3cf6a"), true)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t.add_theme_color_override("font_shadow_color", Color(0.76, 0.17, 1.0, 0.85))
	t.add_theme_constant_override("shadow_offset_x", 0)
	t.add_theme_constant_override("shadow_offset_y", 0)
	t.add_theme_constant_override("shadow_outline_size", 6)
	DZUI.cabe(t, 140)
	var st := DZUI.label(b, "CARTÕES E BAÚS", Vector2(82, 36), 14, Color(0.92, 0.85, 1.0), false, true)
	DZUI.cabe(st, 136)
	# reflexo que atravessa o botão
	var rf := ColorRect.new()
	rf.color = Color(1, 1, 1, 0.16)
	rf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rf.size = Vector2(26, 110)
	rf.rotation = 0.5
	rf.position = Vector2(-60, -24)
	b.add_child(rf)
	var tw := rf.create_tween().set_loops()
	tw.tween_interval(2.6)
	tw.tween_property(rf, "position:x", 260.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): rf.position.x = -60.0)
	var tw2 := b.create_tween().set_loops()
	tw2.tween_property(sb, "shadow_size", 15, 1.2).set_trans(Tween.TRANS_SINE)
	tw2.tween_property(sb, "shadow_size", 7, 1.2).set_trans(Tween.TRANS_SINE)
	DZUI.hit(b, _dz_royale, "abrir")
	_dzr_badge = DZUI.panel(ui, Vector2.ZERO, Vector2.ZERO, Color("e53935"), 12, Color(1, 1, 1, 0.9))
	_place(_dzr_badge, 0, Vector2(526, 6), Vector2(48, 24))
	_dzr_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dzr_badge.pivot_offset = Vector2(24, 12)
	var bl := DZUI.label(_dzr_badge, "", Vector2.ZERO, 13, Color.WHITE, false, true)
	bl.name = "N"
	bl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	bl.size = Vector2(48, 24)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bt := _dzr_badge.create_tween().set_loops()
	bt.tween_property(_dzr_badge, "scale", Vector2.ONE * 1.12, 0.5).set_trans(Tween.TRANS_SINE)
	bt.tween_property(_dzr_badge, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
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
		_dzr_badge_tam(48.0)
		_dzr_badge.visible = true
		return
	var n := DZROY.transformados() + DZROY.transformacoes_possiveis()
	_dzr_badge.visible = n > 0
	l.text = str(mini(n, 99))
	_dzr_badge_tam(24.0 if n < 10 else 32.0)     # número: bolinha redonda (dois dígitos, um pouco mais larga)

## largura da bolinha do DZ ROYALE (o lado direito fica no mesmo lugar)
func _dzr_badge_tam(w: float) -> void:
	_place(_dzr_badge, 0, Vector2(574.0 - w, 6), Vector2(w, 24))
	_dzr_badge.pivot_offset = Vector2(w * 0.5, 12)
	(_dzr_badge.get_node("N") as Label).size = Vector2(w, 24)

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
## botão SALAS (ao lado do quadro do modo): a lista de salas para entrar e o CRIAR SALA. Preto com vermelho e dourado,
## como o cartão
func _salas_btn() -> void:
	var b := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.02, 0.02, 0.86)
	sb.set_border_width_all(2)
	sb.border_color = Color(1.0, 0.79, 0.2, 0.95)
	sb.border_width_left = 5
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 6
	b.add_theme_stylebox_override("panel", sb)
	ui.add_child(b)
	_place(b, 2, Vector2(398, -214), Vector2(100, 92))
	# faixa vermelha inclinada atrás do ícone (como no cartão)
	var fx := Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.86, 0.12, 0.12, 0.85)
	fs.skew = Vector2(-0.35, 0)
	fx.add_theme_stylebox_override("panel", fs)
	fx.position = Vector2(30, 6)
	fx.size = Vector2(48, 50)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(fx)
	DZUI.icon(b, "team", Vector2(30, 8), 42, Color.WHITE)
	var l := DZUI.label(b, "SALAS", Vector2(0, 60), 20, Color(1.0, 0.79, 0.2), true)
	l.size = Vector2(100, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DZUI.cabe(l, 92)
	DZUI.hit(b, _salas, "abrir")

## dá para ir para uma sala agora? Banido não joga; sem o mapa do Contra Squad oferece baixar; procurando partida, para
func _sala_pode() -> bool:
	if BANIMENTO.tela(self) != null:
		return false
	var mapa := Baixar.mapa_de("sq")
	if mapa != "" and not Baixar.ok(mapa):
		DZUI.som("negado")
		_sem_mapa(mapa, Game.t("As salas usam as cidades do Contra Squad: baixe o mapa %s para jogar.") % Baixar.nome_mapa(mapa))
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

## sala de espera: dá para ficar PRONTO? ("" = sim; senão o aviso)
func _sala_pode_pronto() -> String:
	var mapa := Baixar.mapa_de("sq")
	if mapa != "" and not Baixar.ok(mapa):
		return Game.t("Baixe o mapa %s para jogar.") % Baixar.nome_mapa(mapa)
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

