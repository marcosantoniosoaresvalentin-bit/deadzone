## Deadzone (Godot) — PARTIDA: o mapa real de 4 × 4 km, você e 99 bots (100 jogadores) e controles de toque.
## Começa dentro do avião: todos saltam de paraquedas e pousam na ilha. A zona segura fecha em 5 fases;
## quem sobra por último vence (tela de fim de partida com colocação, abates, dano, tempo, distância e prêmios). Nos prédios tem loot
## (armas, munição, kits, granadas, capacetes, coletes, mochilas e acessórios) e as portas abrem e quebram.
## Testes no computador: --spawn=x,z[,giro] começa no chão (sem avião); --plane=semente fixa o caminho;
## --loot=semente fixa o loot.
extends Node3D

var world                    # a ilha (DZMap) ou o campo de treino (training.gd)
var training := false
var cs := false               # Contra Squad (contra.gd)
var contra: Node3D
var net                      # Vila de Treino online (net.gd)
var SPAWN := Vector2(250, -400)     # Nova Esperança (o Deserto troca: mapa_perfil.gd)
const PERFIL = preload("res://scripts/mapa_perfil.gd")
var player: DZPlayer
var bots: DZBots
var hud: DZHud
var drop: Node3D
var loot: Node3D             # itens do chão (loot.gd)
var boxes: Node3D            # caixas de loot de quem morreu (deathbox.gd)
var supply: Node3D           # pedidos do pager: airdrop e veículo (supply.gd)
var gun: Node3D              # armas do jogador (gun.gd)
var tiros: Node3D            # marcas de tiro no mapa e na bússola + eco de longe (tiros.gd)
var doors: Node3D            # portas do mapa (doors.gd)
var glass: Node3D            # vidro das janelas (glass.gd)
var cactos: Node3D           # cactos do Deserto que quebram (cactos.gd)
var visao: Node              # qualidade, distâncias de desenho e qualidade automática (visao.gd)
var zone: Node3D             # zona segura (zone.gd)
var BOTS_N := 99             # 99 bots + você = 100 (Deserto Rubro: 49 + você = 50)
var match_t := 0.0           # tempo de partida
var alive_t := 0.0           # quanto tempo você ficou vivo
var driven := 0.0            # distância dirigindo/pilotando (missões)
var revived := 0             # parceiros que reanimei (missões)
var _drv_p := Vector3.INF
var walked := 0.0            # distância percorrida no chão (m)
var _last_p := Vector3.INF
var ended := false
var end_ms := 0                 # quando a partida acabou (o relógio dos números do fim para aí)
var mnet: Node3D             # partida online da equipe (match_net.gd)
var salto: Control           # líder do salto no avião: seguir, passar e pedir a liderança (salto_lider.gd)
var vehicles: Node3D         # buggies, helicóptero e cordas da torre (vehicles.gd)
var feed: Node               # chat de abates (killfeed.gd)
var pings: Node              # itens marcados para a equipe (pings.gd)
var pet: Node3D              # águia de reconhecimento (pet.gd)
var shops: Node3D            # lojinhas do mapa (map_shops.gd), só no Battle Royale
var shields: Node3D          # escudos de campo montados (shield.gd), só no Battle Royale
var azul: Node3D             # zona azul: área de loot bom da partida (zona_azul.gd), só no Battle Royale
var bomba: Node3D            # zona vermelha: bombardeios de tempos em tempos (bombardeio.gd), só no Battle Royale
var minfo := {}              # dados da partida da equipe (semente, dono, membros, início)
const PV = preload("res://scripts/partida_viva.gd")
const RTS = preload("res://scripts/rank_temporada.gd")
var volta := {}              # voltando para uma partida que fechou no meio (partida_viva.gd): o que estava guardado
var _pv_t := 1.0             # próxima vez que a partida é guardada no celular
var _park_unix := 0.0        # hora em que a partida foi guardada na memória (park)
var _rv_send := 0.0
var _rev_b = null            # parceiro que estou reanimando
var _rev_t := 0.0
var _vic_t := 0.0
var sun: DirectionalLight3D
var env: Environment
var quality := 1   # 0 Baixa · 1 Média · 2 Alta · 3 Ultra · 4 Extrema (graficos.gd)

func _ready() -> void:
	Game.init()
	get_viewport().disable_3d = false             # a partida sempre desenha o 3D (uma tela do lobby pode ter deixado desligado)
	preload("res://scripts/keep.gd").ensure()     # sons, ícones, telas: já vêm da tela de carregamento (aqui só confere)
	if Game.music:
		Game.music.stop()     # a partida começou: a música some devagar
	# distâncias de desenho (distancias.gd): qualidade desta partida, primeiro degrau da qualidade automática, no chão
	DIST.q = GRAF.q()
	DIST.nivel = 0
	DIST.no_ar = false
	add_to_group(GRAF.GRUPO)                      # trocou a qualidade nas Configurações: graficos_mudou() refaz na hora
	# mapa da partida (Ilha ou Deserto Rubro): tudo daqui para frente pergunta ao perfil
	PERFIL.definir()
	SPAWN = PERFIL.spawn()
	BOTS_N = PERFIL.jogadores() - 1
	_environment()
	# volta para a partida que fechou no meio (net_ui.gd CONTINUAR; --volta no computador): a mesma partida, do ponto
	# em que o jogador estava (partida_viva.gd)
	var vv = Game.sel.get("volta", {})
	Game.sel.erase("volta")
	if "--volta" in Game.args():
		vv = PV.ler()
		if vv is Dictionary and (vv as Dictionary).get("mi") is Dictionary:
			Game.sel["match"] = (vv.mi as Dictionary).duplicate(true)
			Game.sel.tab = "br"
	if vv is Dictionary and (vv as Dictionary).get("mi") is Dictionary:
		volta = vv
	# partida da equipe: o modo é o que o dono escolheu (mesmo que aqui o lobby ainda mostrasse outro)
	var mi0 = Game.sel.get("match", {})
	if mi0 is Dictionary and mi0.has("tab") and (mi0.get("m", []) as Array).size() > 1:
		for k in ["tab", "team", "map"]:
			if mi0.has(k):
				Game.sel[k] = String(mi0[k])
	training = Game.sel.tab == "tr" or "--treino" in Game.args()
	cs = not training and (Game.sel.tab == "sq" or "--contra" in Game.args())
	if cs:
		Game.sel.tab = "sq"
		Game.sel.map = PERFIL.nome_cs()      # mapa próprio do Contra Squad ou as Arenas da Ilha (mapa_perfil.gd)
	load("res://scripts/steps.gd").arena = training      # passos: no treino o chão é concreto (não água)
	load("res://scripts/steps.gd").kind_fn = Callable()  # (o chão da ilha de espera não vale aqui)
	if training:
		world = load("res://scripts/training.gd").new()
		world.zone = String(Game.sel.get("train_zone", "campo"))
		if "--vila" in Game.args():
			world.zone = "vila"
	else:
		world = DZMap.new()
	# o mapa entra escondido: desenhado de uma vez, o 1º quadro montava os shaders de todos os materiais dele juntos e a
	# tela de carregamento congelava. aquecer.gd monta esses shaders aos poucos atrás da capa e mostra o mapa quando
	# eles ficam prontos (escondido antes de montar: as dezenas de milhares de peças já entram escondidas)
	world.visible = false
	add_child(world)
	world.build()
	get_tree().create_timer(30.0).timeout.connect(_mundo_seguro)
	player = DZPlayer.new()
	if PERFIL.deserto():
		# vento do paraquedas: leva de volta para dentro do mapa longe do meio ou sobre as montanhas da borda
		player.ISLAND_C = PERFIL.centro()
		player.ISLAND_R = PERFIL.raio()
		player.MAR_Y0 = 60.0
		player.MAR_ALT = 240.0
	elif PERFIL.cs1():
		# mapa do Contra Squad: o chão fica em y 20; fora do muro é "mar" (13) e a volta é para o meio
		player.ISLAND_C = PERFIL.centro()
		player.ISLAND_R = PERFIL.raio()
		player.MAR_Y0 = 20.0
		player.MAR_ALT = 60.0
	add_child(player)
	player.global_position = Vector3(SPAWN.x, 120.0, SPAWN.y)
	bots = DZBots.new()
	bots.world = world
	bots.center = SPAWN
	add_child(bots)
	# loot nos prédios e as armas do jogador
	loot = load("res://scripts/loot.gd").new()
	add_child(loot)
	player.loot = loot
	bots.loot = loot
	boxes = load("res://scripts/deathbox.gd").new()
	add_child(boxes)
	boxes.loot = loot
	boxes.player = player
	player.boxes = boxes
	bots.boxes = boxes
	gun = load("res://scripts/gun.gd").new()
	add_child(gun)
	tiros = load("res://scripts/tiros.gd").new()
	tiros.name = "Tiros"
	add_child(tiros)
	# a física precisa de um quadro para conhecer as colisões dos blocos
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sp := SPAWN
	for a in Game.args():
		if a.begins_with("--spawn="):
			var xz := a.substr(8).split(",")
			sp = Vector2(float(xz[0]), float(xz[1]))
			if xz.size() > 2:
				player.yaw = float(xz[2])
	var in_plane := true
	var seed := -1
	var loot_seed := -1
	for a in Game.args():
		if a.begins_with("--spawn=") or a == "--noplane":
			in_plane = false
		if a.begins_with("--plane="):
			seed = int(a.substr(8))
		if a.begins_with("--loot="):
			loot_seed = int(a.substr(7))
	if cs:
		in_plane = false
	# equipe com amigos: mesma partida para todos (semente do dono)
	var mi = Game.sel.get("match", {})
	for a in Game.args():
		if a.begins_with("--mi="):                 # teste: --mi=dono,membro,semente,t0
			var q := a.substr(5).split(",")
			mi = {"host": q[0], "m": [q[0], q[1]], "seed": int(q[2]), "t0": int(q[3]), "team": "squad", "tab": "br"}
			Game.sel.tab = "br"
	for a in Game.args():
		if a.begins_with("--csmi="):               # teste: --csmi=dono,outro,semente[,lado do outro]
			var q := a.substr(7).split(",")
			mi = {"host": q[0], "m": [q[0], q[1]], "seed": int(q[2]), "t0": 0, "team": "squad", "tab": "sq",
				"side": {q[0]: 0, q[1]: int(q[3]) if q.size() > 3 else 1}}
	for a in Game.args():
		if a.begins_with("--cssala=") and mi is Dictionary and not (mi as Dictionary).is_empty():
			mi["sala"] = {"id": a.substr(9), "nome": "Teste", "modo": "1v1"}   # teste: partida de sala 1 x 1
			mi["team"] = "1v1"
	if mi is Dictionary and not training and cs and String(mi.get("tab", "sq")) == "sq" and (mi.get("m", []) as Array).size() > 1:
		minfo = mi                                 # Contra Squad online (amigos e/ou inimigos de verdade)
		if mi.has("team"):
			Game.sel.team = String(mi.team)
	elif mi is Dictionary and not training and Game.sel.tab == "br" and (mi.get("m", []) as Array).size() > 1 and in_plane:
		minfo = mi
		seed = int(mi.seed)
		loot_seed = int(mi.seed)
	Game.sel.erase("match")
	if minfo.is_empty() or cs or training or not in_plane:
		volta = {}
	if volta.is_empty() and not training:
		PV.apagar()                                # partida nova: a que tinha ficado guardada não volta mais
	if training:
		# campo de treino: sem avião, sem bots, sem loot do mapa; itens nas mesas
		loot.call("setup_empty", player)
		gun.call("setup", player, bots, loot)
		player.gun = gun
		world.player = player
		_carry_in()
		if world.zone == "vila":
			# Vila online: todo mundo se vê e troca tiro; morreu, volta em 3 s
			net = load("res://scripts/net.gd").new()
			add_child(net)
			net.call("setup", player, gun)
			gun.net = net
			# renasce com tudo o que trouxe do Campo de Treino (o que gastou, largou ou quebrou volta)
			_vila_kit = _kit_of(player.inv)
			player.respawn_cb = func():
				player.revive(world.spawns[randi() % world.spawns.size()])
				_kit_back()
			var to: Vector3 = -world.start
			player.yaw = atan2(-to.x, -to.z)
			player.model.rotation.y = atan2(to.x, to.z)
		else:
			player.immortal = true
			world.stock(loot)
			player.yaw = 0.0
			player.model.rotation.y = PI
		player.inv.infinite = true       # treino: munição da bolsa infinita (o pente acaba e recarrega)
		player.global_position = world.start
		player.pitch = -0.05
		in_plane = false
	else:
		if cs:
			loot.call("setup_empty", player)        # Contra Squad: nada no chão, tudo vem da loja
		else:
			# zona azul (zona_azul.gd): a área de loot bom da partida, sorteada pela semente do loot (igual em todos)
			azul = load("res://scripts/zona_azul.gd").new()
			azul.name = "ZonaAzul"
			add_child(azul)
			azul.setup(self, loot_seed)
			loot.set("azul", azul)
			loot.call("setup", player, loot_seed)
		gun.call("setup", player, bots, loot)
		player.gun = gun
		# portas: abrem, fecham e quebram
		doors = load("res://scripts/doors.gd").new()
		add_child(doors)
		doors.call("setup", world, player)
		player.doors = doors
		gun.doors = doors
		bots.doors = doors
		# vidro das janelas: tiro, soco, explosão e o corpo passando quebram
		glass = load("res://scripts/glass.gd").new()
		add_child(glass)
		glass.call("setup", world, player)
		player.glass = glass
		gun.glass = glass
		# cactos do Deserto: tiro, granada e veículo andando quebram (a pé seguram)
		if PERFIL.deserto():
			cactos = load("res://scripts/cactos.gd").new()
			cactos.name = "Cactos"
			add_child(cactos)
			cactos.call("setup", self)
			gun.set("cactos", cactos)
			bots.set("cactos", cactos)
		if not cs:
			vehicles = load("res://scripts/vehicles.gd").new()
			add_child(vehicles)
			vehicles.call("setup", self)
			vehicles.call("fuel_init", seed)        # quanto cada um tem no tanque e galões perto de alguns
		if not cs:
			supply = load("res://scripts/supply.gd").new()
			add_child(supply)
			supply.setup(self)
			supply.on_revive = _sky_revive
			supply.on_dead_mate = _dead_mate
	if training:
		pass
	elif in_plane:
		# todo mundo no avião
		drop = load("res://scripts/drop.gd").new()
		drop.set("skin", _plane_skin())
		add_child(drop)
		drop.call("setup", player, seed)
		_teams()
		bots.spawn_in_plane(BOTS_N + 1 - (minfo.get("m", [1]) as Array).size(), drop, seed if not minfo.is_empty() else -1)
		if azul:
			azul.atrair_bots(bots, drop)            # algumas equipes de bots saltam para a zona azul
		if not volta.is_empty():
			_volta_entrar()
	elif cs:
		# o chão sem contar o próprio jogador: ele foi posto a 120 m bem em cima deste ponto e o raio do mapa batia
		# nele (quem esperava a 1ª rodada online ficava 80 m no ar)
		player.global_position = Vector3(sp.x, _chao_livre(sp.x, sp.y) + 0.5, sp.y)
		player.tp_n += 1                  # posto no lugar pelo jogo (a vigia dos outros não conta como teleporte)
		_cs_teams()
	else:
		player.global_position = Vector3(sp.x, world.ground(sp.x, sp.y) + 0.5, sp.y)
		player.tp_n += 1
		_teams()
		bots.spawn(20)
	_rank_largada(in_plane)
	# teste no computador: --prone (deita) e --move (anda para a frente)
	for a in Game.args():
		if a == "--prone":
			player.toggle_prone()
		if a == "--move":
			player.move_in = Vector2(0, 1)
		if a == "--crouch":
			player.toggle_crouch()
		if a.begins_with("--actest"):
			add_child(load("res://tools/actest.gd").new())
		if a == "--combate":
			add_child(load("res://tools/combat_test.gd").new())
		if a.begins_with("--vilateste="):
			add_child(load("res://tools/vila_test.gd").new())
		if a == "--treinoteste":
			add_child(load("res://tools/training_test.gd").new())
		if a.begins_with("--tnt="):
			add_child(load("res://tools/team_net_test.gd").new())
		if a.begins_with("--camvista="):
			add_child(load("res://tools/cam_view.gd").new())
		if a.begins_with("--vehteste="):
			add_child(load("res://tools/veh_test.gd").new())
		if a.begins_with("--mapafoto="):
			add_child(load("res://tools/map_shot.gd").new())
		if a == "--passos":
			player.debug_steps = true
		if a.begins_with("--pnt="):
			add_child(load("res://tools/ping_net_test.gd").new())
		if a.begins_with("--vnt="):
			add_child(load("res://tools/veh_net_test.gd").new())
		if a.begins_with("--vtt="):
			add_child(load("res://tools/volta_net_test.gd").new())
		if a.begins_with("--cst="):
			add_child(load("res://tools/cs_net_test.gd").new())
		if a.begins_with("--pst="):
			add_child(load("res://tools/pos_net_test.gd").new())
		if a.begins_with("--knt="):
			add_child(load("res://tools/kit_net_test.gd").new())
		if a.begins_with("--sst="):
			add_child(load("res://tools/sala_partida_test.gd").new())
		if a.begins_with("--vozt=") and ResourceLoader.exists("res://tools/voz_partida_test.gd"):
			add_child(load("res://tools/voz_partida_test.gd").new())   # voz na partida com 2 jogos
		if a.begins_with("--set="):
			add_child(load("res://tools/sala_entrada_test.gd").new())
		if a == "--taticoteste":
			add_child(load("res://tools/tac_test.gd").new())
		if a == "--marcarteste":
			add_child(load("res://tools/ping_test.gd").new())
		if a == "--coletateste":
			add_child(load("res://tools/autopick_test.gd").new())
		if a == "--trocateste":
			add_child(load("res://tools/swap_test.gd").new())
		if a == "--agacharteste":
			add_child(load("res://tools/crouch_test.gd").new())
		if a == "--sniperteste":
			add_child(load("res://tools/snipe_test.gd").new())
		if a == "--corridateste":
			add_child(load("res://tools/run_test.gd").new())
		if a == "--disparoteste":
			add_child(load("res://tools/firemode_test.gd").new())
		if a == "--auxteste":
			add_child(load("res://tools/aux_test.gd").new())
		if a == "--moedasteste":
			add_child(load("res://tools/money_test.gd").new())
		if a == "--chatteste":
			add_child(load("res://tools/feed_test.gd").new())
		if a == "--mapateste":
			add_child(load("res://tools/map_test.gd").new())
		if a == "--torre":
			add_child(load("res://tools/tower_probe.gd").new())
		if a == "--escada":
			add_child(load("res://tools/stair_test.gd").new())
		if a == "--caido":
			add_child(load("res://tools/knock_test.gd").new())
		if a == "--botluta":
			add_child(load("res://tools/bot_fight_test.gd").new())
		if a.begins_with("--brteste"):
			add_child(load("res://tools/br_test.gd").new())
		if a == "--aviaoteste":
			add_child(load("res://tools/plane_smooth_test.gd").new())
		if a == "--andarmirando":
			add_child(load("res://tools/aim_walk_test.gd").new())
		if a == "--tecido":
			add_child(load("res://tools/cloth_test.gd").new())
		if a == "--portas":
			add_child(load("res://tools/door_test.gd").new())
	if not training:
		bots.player = player
		bots.gun = gun
		zone = load("res://scripts/zone.gd").new()
		add_child(zone)
		zone.setup(seed if in_plane else -1)
		bots.zone = zone
		player.death_cb = _on_dead
		# abates do jogador: vão para o chat de abates (killfeed.gd), embaixo do mapa
		# cai em vez de morrer: com parceiro de pé, ou com adrenalina na mochila (levanta sozinho, até no solo)
		player.knock_cb = func(): return bots.standing_mates() > 0 or player.inv.count("adrenalina") > 0
		feed = load("res://scripts/killfeed.gd").new()
		add_child(feed)
		feed.warm()
		pings = load("res://scripts/pings.gd").new()
		add_child(pings)
		pings.setup(self)
		if not cs:
			shops = load("res://scripts/map_shops.gd").new()
			add_child(shops)
			shops.setup(self, zone.mseed)
			# zona vermelha (bombardeio.gd): áreas de bombardeio de tempos em tempos, pela semente da zona (igual em todos)
			bomba = load("res://scripts/bombardeio.gd").new()
			bomba.name = "Bombardeio"
			add_child(bomba)
			bomba.setup(self)
			bots.set("bomba", bomba)
			shields = load("res://scripts/shield.gd").new()
			add_child(shields)
			shields.setup(self)
			gun.shields = shields
			bots.shields = shields
			pet = load("res://scripts/pet.gd").new()
			add_child(pet)
			pet.setup(self)
		elif sala():
			# sala personalizada: o escudo de campo é vendido na loja da rodada (contra_shop.gd); some a cada rodada
			shields = load("res://scripts/shield.gd").new()
			add_child(shields)
			shields.setup(self)
			gun.shields = shields
			bots.shields = shields
		bots.on_feed = _feed_bot
		player.feed_cb = _feed_me
		# (online) morri: quem fica com o abate (match_net.gd) — antes do chat de abates, para os dois dizerem o mesmo
		player.credit_cb = func():
			if mnet and mnet.has_method("abate_credito"):
				mnet.abate_credito()
		var soc0: Node = Game.tree().root.get_node_or_null("Social")
		if soc0 == null:
			soc0 = load("res://scripts/social.gd").get_or_make()      # partida direto (teste): social ligado também
		soc0.call_deferred("set_playing", true)               # amigos veem "Em jogo"
		if not minfo.is_empty():
			_online()
	hud = DZHud.new()
	hud.player = player
	hud.main = self
	add_child(hud)
	_voz_partida()
	if mnet and drop and not cs and (mnet.members as Array).size() > 1 and player.air == DZPlayer.Air.PLANE:
		salto = load("res://scripts/salto_lider.gd").new()
		salto.name = "SaltoLider"
		hud.add_child(salto)
		salto.setup(self)
	visao = load("res://scripts/visao.gd").new()
	visao.name = "Visao"
	visao.main = self
	add_child(visao)
	quality = GRAF.q()
	apply_quality()
	if cs:
		contra = load("res://scripts/contra.gd").new()
		add_child(contra)
		contra.setup(self)
	# tudo pronto: os shaders da partida são montados atrás da capa (aquecer.gd), depois sai a tela de carregamento e
	# o 1º quadro já é o avião
	var aq: Node = load("res://scripts/aquecer.gd").new()
	aq.name = "Aquecer"
	add_child(aq)
	aq.comecar(self)

## segurança: se o aquecimento não mostrou o mapa (erro no meio da montagem da partida), ele aparece mesmo assim
func _mundo_seguro() -> void:
	if is_instance_valid(world) and not world.visible:
		world.visible = true

## treino: o que o jogador tinha volta com ele (armas, munição, itens, equipamento)
func _carry_in() -> void:
	var c: Dictionary = Game.carry
	var inv = player.inv
	if not c.is_empty():
		inv.slots = (c.slots as Array).duplicate(true)
		inv.ammo = (c.ammo as Dictionary).duplicate()
		inv.items = (c.items as Dictionary).duplicate()
		inv.helmet = c.helmet
		inv.helmet_hp = c.helmet_hp
		inv.vest = c.vest
		inv.vest_hp = c.vest_hp
		inv.bag = c.bag
		inv.hand = -1
		if int(c.hand) >= 0 and inv.slots[int(c.hand)] != null:
			gun.equip(int(c.hand))
	elif world.zone == "vila":
		# chegou sem nada: um fuzil e uma pistola com munição para poder treinar
		inv.slots[0] = {"id": "rifle_assault_west", "mag": 30, "att": {}}
		inv.slots[2] = {"id": "pistol_full_west", "mag": 15, "att": {}}
		inv.ammo = {"a556": 150, "a9": 60}
		gun.equip(0)

## Vila de Treino: o que o jogador tinha ao chegar (o que trouxe do Campo de Treino, ou o fuzil e a pistola de quem
## chegou sem nada). Morreu na Vila, renasce com tudo de volta: armas com os acessórios e o pente cheio, munição,
## granadas, kits, bebidas, capacete, colete e mochila; o que gastou, largou ou quebrou volta igual a quando entrou.
var _vila_kit := {}
func _kit_of(inv) -> Dictionary:
	return {"slots": inv.slots.duplicate(true), "ammo": inv.ammo.duplicate(), "items": inv.items.duplicate(),
		"helmet": inv.helmet, "helmet_hp": inv.helmet_hp, "vest": inv.vest, "vest_hp": inv.vest_hp, "bag": inv.bag,
		"order": inv.order.duplicate(true), "hand": inv.hand}

func _kit_back() -> void:
	var k: Dictionary = _vila_kit
	if k.is_empty():
		return
	var inv = player.inv
	inv.slots = (k.slots as Array).duplicate(true)
	for w in inv.slots:
		if w != null:
			w.mag = int(load("res://scripts/items.gd").WEAPONS[String(w.id)].mag)
	inv.ammo = (k.ammo as Dictionary).duplicate()
	inv.items = (k.items as Dictionary).duplicate()
	inv.helmet = k.helmet
	inv.helmet_hp = k.helmet_hp
	inv.vest = k.vest
	inv.vest_hp = k.vest_hp
	inv.bag = k.bag
	inv.order = (k.order as Array).duplicate(true)
	inv.hand = -1
	gun.refresh()
	if int(k.hand) >= 0 and inv.slots[int(k.hand)] != null:
		gun.equip(int(k.hand))

## passar pela porta do treino: leva o que tem e carrega o outro lugar
func go_zone(z: String) -> void:
	var inv = player.inv
	Game.carry = {"slots": inv.slots.duplicate(true), "ammo": inv.ammo.duplicate(), "items": inv.items.duplicate(), "helmet": inv.helmet,
		"helmet_hp": inv.helmet_hp, "vest": inv.vest, "vest_hp": inv.vest_hp, "bag": inv.bag, "hand": inv.hand}
	Game.sel["train_zone"] = z
	Game.sel.map = "Vila de Treino" if z == "vila" else "Campo de Treino"
	if net:
		net.leave()
	Game.go_match()

var sky_mat: ShaderMaterial
func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	# céu com nuvens (o detalhe das nuvens muda com a qualidade, em visao.gd)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://map/shaders/sky.gdshader")
	sm.set_shader_parameter("top_color", Color(0.3, 0.5, 0.82))
	sm.set_shader_parameter("horizon_color", Color(0.72, 0.8, 0.9))
	# embaixo do horizonte (o que aparece depois do fim da visão, lá do alto) é da cor da neblina: antes era
	# azul-escuro e fazia uma faixa que andava junto com a câmera
	sm.set_shader_parameter("ground_horizon", Color(0.72, 0.8, 0.9))
	sm.set_shader_parameter("ground_bottom", Color(0.66, 0.75, 0.85))
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.012
	nz.fractal_type = FastNoiseLite.FRACTAL_NONE
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.generate_mipmaps = true
	nt.noise = nz
	sm.set_shader_parameter("noise", nt)
	sky_mat = sm
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.8, 0.9)
	# neblina por distância: limpa até o alcance dos jogadores e fecha no fim da visão (distancias.gd NEBLINA). O modo
	# fica o mesmo a partida inteira (trocar o modo refaz os shaders e trava); visao.gd só muda o começo e o fim
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_curve = 1.0
	env.fog_depth_begin = float(DIST.lista_q(DIST.NEBLINA)[0])
	env.fog_depth_end = float(DIST.lista_q(DIST.NEBLINA)[1])
	env.fog_sky_affect = 0.0          # a neblina não cobre o céu (Godot 4.5+ cobre por padrão)
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.15
	sun.directional_shadow_max_distance = 80.0
	# sombra em 2 faixas (perto nítida, longe mais suave) em vez de 4: metade das passadas de sombra
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	if PERFIL.deserto() or PERFIL.cs1():
		PERFIL.ambiente(sm, env, sun)      # (o mapa do Contra Squad é feito com as peças do Deserto: mesma luz e neblina de areia)

## (a visão do ar e os objetos escondidos lá no alto ficam em visao.gd)
func _process_dz(_dt: float) -> void:
	if player == null:
		return
	if zone and not ended:
		_match_tick(_dt)

## skin do avião da partida: a do jogador de maior nível entre os da equipe online (empate: o menor id,
## para todos escolherem o mesmo); sozinho, a minha. Quem não informa usa a padrão (por enquanto todas as
## contas têm a "aurora").
func _plane_skin() -> String:
	var VS = load("res://scripts/veh_skin.gd")
	var P: Dictionary = Game.profile
	var best_lv := int(P.get("level", 1))
	var skin := String(VS.equipped("aviao"))
	var soc: Node = Game.tree().root.get_node_or_null("Social")
	if soc == null or minfo.is_empty():
		return skin
	var me := String(soc.get("me"))
	var best_id := me
	for id in (minfo.get("m", []) as Array):
		var sid := String(id)
		if sid == me:
			continue
		var c: Dictionary = soc.call("card", sid)
		var lv := int(c.get("lvl", 1))
		if lv > best_lv or (lv == best_lv and sid < best_id):
			best_lv = lv
			best_id = sid
			skin = String(c.get("plane", ""))
	return skin

## equipes: dupla/trio/squad; com "completar" ligado os parceiros que faltam são bots
func _teams() -> void:
	var S: int = {"solo": 1, "duo": 2, "trio": 3, "squad": 4, "3v3": 3, "4v4": 4}.get(String(minfo.get("team", Game.sel.get("team", "solo"))), 1)
	if cs and S < 3:
		S = 4
	for a in Game.args():
		if a.begins_with("--equipe="):
			S = int(a.substr(9))
	var real := (minfo.get("m", [1]) as Array).size()
	if multi_br():
		# várias equipes de verdade (ilha de espera): conta só a minha; sem bots parceiros (eles seriam do
		# ponto de vista de quem roda os bots, e lá eu sou inimigo)
		var sd: Dictionary = minfo.get("side", {})
		var my := int(sd.get(String(Game.profile.id), 0))
		real = 0
		for id in minfo.get("m", []):
			if int(sd.get(String(id), -1)) == my:
				real += 1
		bots.team_size = maxi(S, real)
		bots.mates_n = 0
		return
	S = maxi(S, real)
	bots.team_size = S
	bots.mates_n = (S - real) if (S > 1 and bool(minfo.get("fill", Game.sel.get("fill", true)))) else 0
	if cs:
		bots.mates_n = S - 1          # Contra Squad: sempre completa com bots

## Battle Royale com mais de uma equipe de verdade (todos que se juntaram na ilha de espera)
func multi_br() -> bool:
	if cs or minfo.is_empty():
		return false
	var t := {}
	for v in (minfo.get("side", {}) as Dictionary).values():
		t[int(v)] = true
	return t.size() > 1

## inimigos que faltam derrubar: equipes de bots + equipes de verdade (no solo, cada um)
func enemies_left() -> int:
	var n: int = bots.enemy_teams_alive() if bots.team_size > 1 else bots.alive
	if mnet and mnet.has_method("foe_teams_alive"):
		n += mnet.foe_teams_alive()
	return n

## mesma resposta de enemies_left() > 0 (todo quadro): para no 1º bot inimigo de pé, sem montar dicionário
func _has_enemies() -> bool:
	var n := 0
	if bots.team_size > 1:
		for o in bots.list:
			if not o.dead and o.team != 0:
				return true
	else:
		n = bots.alive
		if n > 0:
			return true
	if mnet and mnet.has_method("foe_teams_alive"):
		n += mnet.foe_teams_alive()
	return n > 0

## altura do chão num ponto sem contar o próprio jogador (world.ground() bate em tudo, até nele)
## mapa próprio do Contra Squad: ninguém fica do lado de fora do muro da borda (parede invisível alta; se mesmo assim
## passar, volta para o chão logo do lado de dentro). É o jogo mudando o jogador de lugar (tp_n)
func _cs1_dentro() -> void:
	if not PERFIL.cs1() or player.veh != null:
		return
	var p := player.global_position
	if PERFIL.cs_dentro(Vector2(p.x, p.z), 3.0):
		return
	var q := PERFIL.cs_perto(Vector2(p.x, p.z), 2.0)
	var x := q.x
	var z := q.y
	player.ground_reset()
	player.global_position = Vector3(x, _chao_livre(x, z) + 0.5, z)
	player.velocity = Vector3.ZERO
	player.tp_n += 1

func _chao_livre(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -30.0, z))
	q.exclude = [player.get_rid()]
	var r: Dictionary = (world as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return (r.position as Vector3).y if not r.is_empty() else 0.0

## Contra Squad: cada lado com S jogadores; o que faltar de gente de verdade vira bot.
## Os bots são criados na mesma ordem em todos os aparelhos (lado 0 primeiro); "team" é do ponto de vista
## deste aparelho (0 = a minha equipe, 1 = a outra) e "side" é o lado de verdade.
func _cs_teams() -> void:
	var S: int = {"trio": 3, "squad": 4, "3v3": 3, "4v4": 4, "1v1": 1, "2v2": 2}.get(String(minfo.get("team", Game.sel.get("team", "squad"))), 4)
	for a in Game.args():
		if a.begins_with("--equipe="):
			S = clampi(int(a.substr(9)), 1, 4)
	bots.team_size = maxi(S, 2)
	var me := String(Game.profile.id)
	var sd: Dictionary = minfo.get("side", {})
	var my := int(sd.get(me, 0))
	var reals := [0, 0]
	if minfo.is_empty():
		reals[0] = 1
	else:
		for id in minfo.get("m", [me]):
			reals[int(sd.get(String(id), 0))] += 1
	var nb := [maxi(0, S - reals[0]), maxi(0, S - reals[1])]
	if sala():
		nb = [0, 0]                        # sala personalizada: só gente de verdade (sem bots)
	bots.mates_n = 0
	bots.spawn(nb[0] + nb[1])
	for i in bots.list.size():
		var b: Dictionary = bots.list[i]
		var sdb := 0 if i < nb[0] else 1
		b["side"] = sdb
		b.team = 0 if sdb == my else 1
		if b.team == 0 and b.tag == null:
			bots._tag(b)
	bots.mates_n = nb[my]

## partida de uma SALA PERSONALIZADA (Cartão Criar Sala, sala_net.gd): Contra Squad 1 x 1, 2 x 2 ou 4 x 4 só com
## gente de verdade, escudo de campo na loja da rodada e sem recompensas no fim
func sala() -> bool:
	return minfo.get("sala") is Dictionary

## voz da partida (voz.gd + botões voz_hud.gd), só nas partidas online (com gente de verdade):
##   salinha: o mesmo canal da sala de espera (TODOS = a sala inteira);
##   Contra Squad: só a equipe;
##   Clássico e Ranqueado: a equipe a qualquer distância e, com TODOS, os inimigos perto (voz.gd ALCANCE), com o som
##   vindo do lado deles.
## O microfone e o som escolhidos ficam guardados para as próximas partidas (Game.settings voz_mic / voz_som).
var voz: Node = null
var voz_hud: Control = null
## a rede da partida já está conectada? (a voz só conecta depois dela: _voz_partida)
func _rede_partida_ok() -> bool:
	if not is_instance_valid(mnet):
		return false
	var m = mnet.get("mq")
	return m != null and is_instance_valid(m) and bool(m.get("connected"))

func _voz_partida() -> void:
	if voz != null or not ResourceLoader.exists("res://scripts/voz.gd") or not ResourceLoader.exists("res://scripts/voz_hud.gd"):
		return
	var pref := ""
	var md := ""
	if sala():
		var sl: Dictionary = minfo.get("sala")
		var sid := String(sl.get("id", ""))
		if sid == "":
			return
		pref = "dz3d/g1/salas/b%d/r/%s/" % [int(Game.version.get("build", 0)), sid]
		md = "sala"
	elif mnet != null and not training:
		# fora dos tópicos da partida (match_net assina room + "#"): a voz não passa pela rede do jogo
		pref = "dz3d/g1/vz/" + String(mnet.room).sha256_text().substr(0, 16) + "/"
		md = "cs" if cs else "br"
	else:
		return
	var eu := String(Game.profile.get("id", ""))
	var sd = minfo.get("side", {})
	var lados: Dictionary = sd if sd is Dictionary else {}
	var nt: Node = mnet
	var lado_de := func(pid: String) -> int:
		if is_instance_valid(nt):
			var sdn: Variant = nt.get("side")
			if sdn is Dictionary and (sdn as Dictionary).has(pid):
				return int(sdn[pid])
			var mem: Variant = nt.get("members")
			if mem is Array and (mem as Array).has(pid):
				# da minha equipe (match_net: uma equipe só de gente de verdade; Contra Squad sem adversário achado: a
				# partida veio sem os lados e a voz do parceiro chegava e era jogada fora como de outro lado)
				var msd: Variant = nt.get("my_side")
				return int(msd) if (msd is int or msd is float) else 0
		return int(lados.get(pid, -1))
	var pos_de := func(pid: String) -> Variant:
		if not is_instance_valid(nt):
			return null
		var e: Variant = (nt.peers as Dictionary).get(pid)
		if e == null:
			var fo: Variant = nt.get("foes")
			if fo is Dictionary:
				e = (fo as Dictionary).get(pid)
		if not (e is Dictionary) or bool((e as Dictionary).get("dead", false)):
			return null                                  # morto não fala com quem está perto
		var mo: Variant = (e as Dictionary).get("model")
		if mo is Node3D and is_instance_valid(mo):
			return (mo as Node3D).global_position
		var pp: Variant = (e as Dictionary).get("pos")
		return pp if pp is Vector3 else null
	var minha := func() -> Variant:
		if player == null or not is_instance_valid(player) or player.dead:
			return null                                  # morto: só a equipe (nem fala nem ouve quem está perto)
		return player.global_position
	var equipe := func() -> Array:
		var r: Array = []
		if not is_instance_valid(nt):
			return r
		var gone: Variant = nt.get("_gone")
		for id in (nt.members as Array):
			var pid := String(id)
			if pid == eu or pid == "" or (gone is Dictionary and (gone as Dictionary).has(pid)):
				continue
			if not (nt.peers as Dictionary).has(pid):
				continue                                 # só quem chegou na partida (o que nunca veio não aparece)
			var nm := ""
			var pe: Variant = (nt.peers as Dictionary).get(pid)
			if pe is Dictionary:
				nm = String((pe as Dictionary).get("n", ""))
			if nm == "" or nm == "Jogador":
				nm = Game.t("Jogador")
			r.append([pid, nm])
			if r.size() >= 3:
				break
		return r
	var ms := String(Game.settings.get("voz_mic", "ninguem"))
	if not Game.settings.has("voz_mic") and bool(Game.sel.get("sala_mic", false)):
		ms = "equipe"                                    # nunca escolheu na partida: segue o que usava na salinha
	var ss := String(Game.settings.get("voz_som", "equipe"))
	if not ms in ["todos", "equipe", "ninguem"]:
		ms = "ninguem"
	if not ss in ["todos", "equipe", "ninguem"]:
		ss = "equipe"
	if md == "cs":                                       # Contra Squad: só a equipe
		ms = "equipe" if ms == "todos" else ms
		ss = "equipe" if ss == "todos" else ss
	var mic_on := ms != "ninguem"
	var alvo := ms if ms != "ninguem" else "equipe"
	if md == "sala":
		mic_on = bool(Game.sel.get("sala_mic", false))  # como ficou na sala de espera
		if String(minfo.get("team", "")) == "1v1":
			# 1 x 1 não tem parceiro (EQUIPE não fala com ninguém): quem conversava na sala de espera continua se ouvindo
			alvo = "todos"
			if ss == "equipe":
				ss = "todos"
	voz = load("res://scripts/voz.gd").new()
	voz.name = "Voz"
	add_child(voz)
	voz.set("modo", md)
	voz.set("na_partida", true)
	voz.set("som_de", ss)
	voz.set("som", ss != "ninguem")
	voz.set("mic_alvo", alvo)
	voz.set("pos_de", pos_de)
	voz.set("minha_pos", minha)
	voz.set("lista_equipe", equipe)
	if md == "cs" or md == "br":
		# a conexão da voz só abre quando alguém da partida liga o microfone (match_net.gd: "vz" no estado)
		voz.set("quer_voz", func() -> bool: return is_instance_valid(nt) and nt.has_method("alguem_fala") and bool(nt.call("alguem_fala")))
	# a conexão da voz abre de 2,5 a 6 s depois da rede da partida conectar (cada celular num tempo: o hash do id,
	# porque o sorteio global fica igual em todos depois da semente dos bots)
	var espera := 2500 + int(absi(hash(eu + str(Time.get_ticks_usec()))) % 3500)
	voz.call("ligar", pref, eu, lado_de, espera, _rede_partida_ok)
	if mic_on and bool(voz.call("pode_mic")) and (OS.get_name() != "Android" or "android.permission.RECORD_AUDIO" in OS.get_granted_permissions()):
		voz.call("ligar_mic", true)                      # (sem a permissão: o botão pede no toque, sem parar o jogo agora)
	# botões MICROFONE e SOM: em cima, à esquerda de sair/configurações (Editar HUD: "voz")
	voz_hud = load("res://scripts/voz_hud.gd").new()
	voz_hud.name = "VozHud"
	hud.add_child(voz_hud)                               # dentro do HUD: os toques passam pelo hud.tb
	hud._corner(voz_hud, 1.0, 0.0, Vector2(-486.0, 14.0))
	hud.lay(voz_hud, "voz")
	hud.apply_layout()
	voz_hud.call("setup", voz)
	voz_hud.connect("mudou", _voz_mudou.bind(md))

## a pessoa trocou o microfone ou o som: vale para as próximas partidas também
func _voz_mudou(m: String, s: String, md: String) -> void:
	Game.settings["voz_mic"] = m
	Game.settings["voz_som"] = s
	if md == "sala":
		Game.sel["sala_mic"] = m != "ninguem"
	Game.save()

const ZONA_ATRASO_MAX := 600.0  # s: mais que isso é relógio do celular errado (a zona não começa no fim por isso)

## partida da equipe: liga a rede e acerta o relógio com o dos outros (início combinado)
func _online() -> void:
	mnet = load("res://scripts/contra_net.gd" if cs else ("res://scripts/br_net.gd" if multi_br() else "res://scripts/match_net.gd")).new()
	add_child(mnet)
	mnet.setup(self, minfo)
	if cs:
		gun.net = mnet
		boxes.net = mnet
		return                     # Contra Squad: o relógio é o das rodadas (contra.gd)
	gun.net = mnet
	boxes.net = mnet
	if supply:
		supply.net = mnet
	var desde := preload("res://scripts/banimento.gd").hora_partida() - float(minfo.get("t0", 0))
	var late := clampf(desde, 0.0, 60.0)
	# a zona (e a zona vermelha, que sai do relógio dela) segue o tempo de verdade da partida, sem o limite de 1 min do
	# avião: quem terminava de carregar mais de 1 min depois ficava com a zona atrasada a partida inteira. Na partida
	# todos seguem ainda o relógio de quem roda os bots (match_net.gd _zona_acerta)
	var zt := clampf(desde, 0.0, ZONA_ATRASO_MAX)
	if not volta.is_empty():
		# voltando para a partida: o relógio de verdade dela (sem o limite de quem só carregou atrasado); o resto do
		# estado (loot, caixas, veículos) vem de quem roda os bots
		late = maxf(0.0, desde)
		zt = late
		mnet.volta()
		loot.next_id = maxi(int(loot.next_id), int(volta.get("nid", 0)))     # o que eu largar não repete número
	if drop:
		# celular que terminou de carregar muito atrasado: o avião não começa já no fim da rota (o voo agora é de 34 s
		# e o pulo forçado no fim jogava a pessoa no mar); a zona e o relógio da partida seguem o tempo de verdade
		drop.t = minf(late, 0.6 * float(drop.total))
		if not volta.is_empty() and player.air != DZPlayer.Air.PLANE:
			drop.t = late                          # voltou no chão: o avião está onde está para todos
	zone.t = zt
	match_t = late

## partida: zona machuca, conta tempo e distância, vê se acabou (vitória)
func _match_tick(dt: float) -> void:
	match_t += dt
	_revive_tick(dt)
	_wipe_tick(dt)
	if mnet and not cs:
		_pv_t -= dt
		if _pv_t <= 0.0:
			_pv_t = 2.0
			_pv_salvar()                           # guarda a partida no celular (voltar se o jogo fechar)
	if cs:
		# Contra Squad: as rodadas, o placar e o fim ficam com contra.gd; aqui só o gás e os números
		if not player.dead:
			alive_t = match_t
			if zone.outside(player.global_position):
				player.zone_hurt(zone.dps() * dt)
			_cs1_dentro()
		return
	if not player.dead:
		alive_t = match_t
		if player.air == DZPlayer.Air.NONE:
			if zone.outside(player.global_position):
				player.zone_hurt(zone.dps() * dt)
			var p := player.global_position
			if _last_p != Vector3.INF:
				var d := Vector2(p.x - _last_p.x, p.z - _last_p.z).length()
				if d < 15.0:
					walked += d
			_last_p = p
		else:
			_last_p = Vector3.INF
		var pv = player.get("veh")
		if pv != null and is_instance_valid(pv) and pv is Node3D:
			var q := (pv as Node3D).global_position
			if _drv_p != Vector3.INF:
				var dd := q.distance_to(_drv_p)
				if dd < 40.0:
					driven += dd
			_drv_p = q
		else:
			_drv_p = Vector3.INF
		# vitória: só você (ou sua equipe) sobrou (depois que todos já saíram do avião)
		if player.air != DZPlayer.Air.PLANE and not player.downed and not _has_enemies():
			_vic_t += dt
			if _vic_t > 1.2:
				_end(true)
	elif bots.team_size > 1 and spectating:
		# você foi eliminado: a equipe decide (todos fora: derrota; inimigos acabaram: vitória da equipe)
		_spec_tick(dt)
		if not team_alive():
			_end(false)
		elif not _has_enemies():
			_vic_t += dt
			if _vic_t > 1.2:
				_end(true)

## bots parceiros (time 0) na mesma ordem de bots.list: o time não muda depois de montar a lista (bots._make_teams /
## _cs_teams), então só refaz quando a lista muda (o HUD chama revive_target todo quadro)
var _rt_src: Array = []
var _rt_n := -1
var _rt_mates: Array = []

## parceiro caído perto o bastante para reanimar
func revive_target():
	if bots == null or bots.team_size <= 1 or player.dead or player.downed:
		return null
	var best = null
	var bd := 1.9
	if mnet:
		var rid: String = mnet.downed_near(player.global_position, bd)
		if rid != "":
			return {"rid": rid, "rev_p": 0.0}
	var bl: Array = bots.list
	if not is_same(bl, _rt_src) or bl.size() != _rt_n:
		_rt_src = bl
		_rt_n = bl.size()
		_rt_mates = bl.filter(func(o): return o.team == 0)
	for b in _rt_mates:
		if not b.dead and b.st == "down":
			var d: float = (b.n as Node3D).global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				best = b
	return best

func start_revive() -> void:
	var b = revive_target()
	if b == null:
		return
	_rev_b = b
	_rev_t = 0.0
	player.reviving = mnet.peers[b.rid].model if b.has("rid") else b.n
	player.move_in = Vector2.ZERO

func stop_revive() -> void:
	if _rev_b != null:
		_rev_b.rev_p = 0.0
		if _rev_b.has("rid") and mnet:
			mnet.send_revive(String(_rev_b.rid), 0.0)
		elif mnet and bots and bots.puppet and _rev_b.has("i"):
			mnet.send_revive_bot(int(_rev_b.i), 0.0)
	_rev_b = null
	player.reviving = null

func _revive_tick(dt: float) -> void:
	if _rev_b == null:
		return
	var b = _rev_b
	if b.has("rid"):
		# parceiro de verdade: mando o progresso; no fim ele levanta lá no aparelho dele
		var e: Dictionary = mnet.peers.get(String(b.rid), {})
		if e.is_empty() or e.dead or not e.downed or player.downed or player.dead or (e.pos as Vector3).distance_to(player.global_position) > 2.6:
			stop_revive()
			return
		_rev_t += dt
		b.rev_p = maxf(_rev_t / bots.REVIVE_T, 0.001)
		_rv_send -= dt
		if _rv_send <= 0.0 or b.rev_p >= 1.0:
			_rv_send = 0.15
			mnet.send_revive(String(b.rid), minf(b.rev_p, 1.0))
		if b.rev_p >= 1.0:
			_rev_b = null
			player.reviving = null
		return
	if b.dead or b.st != "down" or player.downed or player.dead or (b.n as Node3D).global_position.distance_to(player.global_position) > 2.4:
		stop_revive()
		return
	_rev_t += dt
	b.rev_p = maxf(_rev_t / bots.REVIVE_T, 0.001)
	if mnet and bots.puppet:
		# os bots rodam em outro aparelho: o progresso vai para ele (lá o bot fica parado e levanta no fim)
		_rv_send -= dt
		if _rv_send <= 0.0 or _rev_t >= bots.REVIVE_T:
			_rv_send = 0.15
			mnet.send_revive_bot(int(b.i), minf(b.rev_p, 1.0))
	if _rev_t >= bots.REVIVE_T:
		revived += 1
		if mnet and bots.puppet:
			# o fim vai mais duas vezes (a mensagem pode se perder no caminho)
			var bi := int(b.i)
			for k in [0.25, 0.6]:
				get_tree().create_timer(k).timeout.connect(func():
					if is_instance_valid(mnet):
						mnet.send_revive_bot(bi, 1.0))
		bots.revive(b)
		_rev_b = null                    # (sem mandar "parou" depois do fim)
		player.reviving = null

## equipe toda caída: caído sem ninguém de pé para reanimar morre (o abate é de quem derrubou: player.die_down).
## Os bots já faziam isso (bots._wipe_check), mas só quando acontecia algo com um bot: com parceiros de verdade
## (sala personalizada, Contra Squad, BR em equipe) o caído ficava sangrando até 38 s, a rodada do Contra Squad
## não acabava e o abate se perdia. Com adrenalina não morre (levanta sozinho)
var _wipe_t := 0.0
func _wipe_tick(dt: float) -> void:
	if ended or bots == null or bots.team_size <= 1 or not player.downed or player.dead or player.adren_ok() \
			or bots.standing_mates() > 0:
		_wipe_t = 0.0
		return
	_wipe_t += dt
	if _wipe_t >= 0.6:                             # (um instante: o estado do parceiro ainda pode estar chegando)
		_wipe_t = 0.0
		player.die_down()

func _on_dead() -> void:
	stop_revive()
	PV.apagar()                                    # morreu: não tem mais partida para voltar
	if cs:
		# Contra Squad: sem caixa; acompanha a equipe até a próxima rodada (contra.gd decide o resto)
		if bots:
			bots._wipe_check(0)
		var k0 := String(player.killer)
		if k0 != "" and k0 != "zona" and k0 != "agua" and k0.split("|")[0] != "":
			_feed(k0.split("|")[0], false)
		get_tree().create_timer(2.0).timeout.connect(func():
			if is_instance_valid(player):
				player.vanished = true
				player.model.visible = false
			if player.dead and contra and contra.state == "fight" and contra.alive(0) > 0:
				_spectate())
		return
	_drop_box()
	if bots:
		bots._wipe_check(0)             # você caiu de vez: parceiros caídos sem ninguém de pé também
	if ended:
		return
	var k := String(player.killer)
	if k != "" and k != "zona" and k != "agua" and k.split("|")[0] != "":
		_feed(k.split("|")[0], false)
	publish_result()
	if rank_id != "":
		RTS.garantir(rank_id, enemies_left() + 1, _tot(), bots.kills)   # a colocação em que caiu fica garantida
	# equipe: se ainda tem parceiro de pé, você acompanha a equipe até o fim (vitória ou derrota da equipe)
	if bots and bots.team_size > 1 and team_alive():
		get_tree().create_timer(2.6).timeout.connect(_spectate)
		return
	get_tree().create_timer(2.6).timeout.connect(func(): _end(false))

## morreu de vez: tudo o que carregava vai para uma caixa de loot no lugar e o corpo some (fica só a caixa)
var _boxed := false
func _drop_box() -> void:
	if _boxed or boxes == null or player.respawn_cb.is_valid():
		return
	_boxed = true
	var at: Vector3 = player.global_position
	var L: Array = boxes.take_inventory(player.inv)
	if gun:
		gun.refresh()
	boxes.spawn(String(Game.profile.name), at, L)
	get_tree().create_timer(1.5).timeout.connect(func():
		if is_instance_valid(player):
			player.vanished = true
			player.model.visible = false)

## SALVAR (pager): parceiros eliminados que ainda estão na partida — [{id, n, bot}] (eu não entro: quem pede está vivo)
func dead_mates() -> Array:
	var out := []
	if bots == null or int(bots.team_size) <= 1:
		return out
	var me := String(Game.profile.id)
	if mnet:
		for id in mnet.members:
			var pid := String(id)
			if pid == me or not mnet.peers.has(pid) or not mnet._present(pid):
				continue
			var e: Dictionary = mnet.peers[pid]
			if bool(e.dead):
				out.append({"id": pid, "n": String(e.get("n", pid)), "bot": false})
	for b in bots.list:
		if int(b.team) == 0 and b.dead:
			out.append({"id": "b%d" % int(b.i), "n": String(b.name), "bot": true})
	return out

## (quem roda a partida) este id é de um parceiro eliminado? Inclui eu mesmo, se for o dono e estiver eliminado
func _dead_mate(id: String) -> bool:
	if id == String(Game.profile.id):
		return player.dead and not ended
	for m in dead_mates():
		if String(m.id) == id:
			return true
	return false

## um salvamento foi entregue: se fui eu, volto caindo do céu; bot parceiro volta (aqui, se este aparelho roda os bots)
func _sky_revive(id: String, at: Vector3, by: String) -> void:
	if id == String(Game.profile.id):
		if not player.dead or ended:
			return
		_boxed = false
		_vic_t = 0.0
		if spec:
			spec.close()
			spec = null
		spectating = false
		player.sky_revive(at)
		if rank_id != "":
			RTS.reabrir(rank_id)                   # vivo de novo: sair volta a contar como abandono
		player.cam.make_current()
		if hud:
			hud.visible = true
			hud.set_process_input(true)
		return
	if id.begins_with("b") and bots and not bots.puppet:
		var i := int(id.substr(1))
		if i >= 0 and i < bots.list.size():
			bots.sky_revive(bots.list[i], at)

## algum membro da equipe ainda está na partida (bot parceiro ou jogador de verdade, vivo ou caído)
func team_alive() -> bool:
	for b in bots.list:
		if int(b.team) == 0 and not b.dead:
			return true
	if mnet:
		for id in mnet.peers:
			if mnet.parceiro_na_partida(String(id)):
				return true
	return false

## meus números do fim de partida para os parceiros (match_result.gd)
func publish_result() -> void:
	if mnet:
		mnet.publish_result(load("res://scripts/match_result.gd").mine(self))
		if mnet.is_host:
			mnet.publish_ai(load("res://scripts/match_result.gd").host_part(self))

# ---------------- acompanhando a equipe (você foi eliminado): modo espectador ----------------
var spectating := false
var spec: CanvasLayer           # spectator.gd

func _spectate() -> void:
	if parked:
		_park_later = _spectate
		return
	if ended or not player.dead or spectating or spec != null:
		return
	spectating = true
	if hud:
		hud.visible = false
		hud.set_process_input(false)
	spec = load("res://scripts/spectator.gd").new()
	add_child(spec)
	spec.open(self)

func _spec_tick(_dt: float) -> void:
	pass                          # spectator.gd anda sozinho; aqui main.gd só decide o fim (_match_tick)

## eliminado, saindo antes do fim: guarda a partida no perfil (como "eliminado") e volta ao lobby.
## A equipe continua jogando; quem roda os bots passa para outro parceiro (match_net.gd).
func leave_to_lobby(go := true) -> void:
	if ended:
		return
	ended = true
	PV.apagar()
	var tot := BOTS_N + 1
	if bots.team_size > 1:
		tot = int(ceil(float(BOTS_N + 1) / float(bots.team_size)))
	var st := {"win": false, "state": "out", "place": 0, "total": tot, "kills": bots.kills, "dmg": int(bots.dmg_by_player),
		"time": int(alive_t), "dist": int(walked), "killer": player.killer, "hs": bots.hs_kills, "dur": int(match_t),
		"tab": String(minfo.get("tab", Game.sel.tab)), "team": String(minfo.get("team", Game.sel.get("team", "solo"))),
		"ranked": bool(minfo.get("ranked", Game.sel.get("ranked", false))),
		"map": String(Game.sel.get("map", "")), "mis": _mis_stats(), "sala": sala(),
		"rid": rank_id, "vivo": not player.dead, "pl_min": (enemies_left() + 1) if player.dead else 0}
	publish_result()
	var ME = load("res://scripts/match_end.gd").new()
	ME.win = false
	ME._save_profile(st)
	ME.free()
	var soc: Node = Game.tree().root.get_node_or_null("Social")
	if soc:
		soc.publish_card()
		if soc.in_team() and soc.rematch_ready(soc.me):
			soc.set_rematch(false)
	if spec:
		spec.close()
		spec = null
	if mnet:
		mnet.leave()
	if go:
		Game.go_lobby()

# ---------------- chat de abates ----------------
func _me_who() -> Dictionary:
	return {"n": String(Game.profile.name), "pic": int(Game.profile.get("pic", 0)), "me": true}

func _bot_who(b: Dictionary) -> Dictionary:
	return {"n": String(b.name), "pic": feed.bot_pic(String(b.name)), "mate": bots.team_size > 1 and int(b.team) == 0}

func _my_weapon() -> String:
	if gun and gun.has_weapon():
		var it = player.inv.slots[player.inv.hand]
		if it is Dictionary:
			return String(it.get("id", ""))
	return "soco"

## um bot caiu/morreu: quem fez (jogador, outro bot, parceiro online, zona, veículo) e com o quê
func _feed_bot(by, b: Dictionary, knock: bool) -> void:
	var k := {}
	var w := "zona"
	if by is String and by == "player":
		k = _me_who()
		w = bots.cause if bots.cause != "" else _my_weapon()
	elif by is Dictionary:
		k = _bot_who(by)
		w = String(by.get("w", ""))
	elif by is String and String(by).begins_with("R:"):
		var pid := String(by).substr(2)
		var e: Dictionary = _real(pid)
		k = {"n": String(e.get("n", pid)), "pic": int(e.get("pic", 0)), "mate": mnet != null and (mnet.members as Array).has(pid)}
		w = ""
	elif by is String and by == "veiculo":
		w = "veiculo"
	elif by is String and by == "bombardeio":
		w = "bombardeio"                         # zona vermelha (bombardeio.gd): o chat mostra a bomba, sem nome
	# o abate é de quem derrubou: aparece com a arma que derrubou (não a que ele tem na mão agora)
	if knock:
		b["kw"] = w
	elif String(b.get("st", "")) == "down" and b.has("kw") and DZBots.akey(b.get("knocker")) != "" \
			and DZBots.akey(b.get("knocker")) == DZBots.akey(by):
		w = String(b.kw)
	# quem só finalizou o caído (assistência): aparece depois do dono, "+ nome"
	var ass := {}
	var aa := {}
	var fz = b.get("fin")
	if not knock and fz != null:
		if fz is String and fz == "player":
			ass = _me_who()
			aa = _kf_eu()
		elif fz is Dictionary:
			ass = _bot_who(fz)
			aa = {"b": int(fz.i), "n": String(fz.name)}
		elif fz is String and String(fz).begins_with("R:"):
			var fid := String(fz).substr(2)
			var fe: Dictionary = _real(fid)
			ass = {"n": String(fe.get("n", fid)), "pic": int(fe.get("pic", 0)), "mate": mnet != null and (mnet.members as Array).has(fid)}
			aa = {"id": fid, "n": String(ass.n), "pic": int(ass.pic)}
	feed.add(k, _bot_who(b), w, knock, ass)
	# online: os outros aparelhos também mostram (os bots só rodam aqui)
	if mnet and not bots.puppet:
		var ka := {}
		if by is String and by == "player":
			ka = _kf_eu()
		elif by is Dictionary:
			ka = {"b": int(by.i), "n": String(by.name)}
		elif by is String and String(by).begins_with("R:"):
			ka = {"id": String(by).substr(2), "n": String(k.get("n", "")), "pic": int(k.get("pic", 0))}
		mnet.send_kf(ka, {"b": int(b.i), "n": String(b.name)}, w, knock, aa)

## jogador de verdade da partida (parceiro ou, no Contra Squad, inimigo)
func _real(pid: String) -> Dictionary:
	if mnet == null:
		return {}
	var e: Dictionary = mnet.peers.get(pid, {})
	if e.is_empty() and mnet.get("foes") is Dictionary:
		e = (mnet.get("foes") as Dictionary).get(pid, {})
	return e

# ---- chat de abates online: cada aparelho manda o que aconteceu nele; quem recebe monta do seu ponto de vista ----
func _kf_eu() -> Dictionary:
	return {"id": String(Game.profile.id), "n": String(Game.profile.name), "pic": int(Game.profile.get("pic", 0))}

## quem me derrubou, pelo nome (bot ou jogador de verdade)
func _kf_nome(nm: String) -> Dictionary:
	if mnet:
		for dct in [mnet.peers, mnet.get("foes")]:
			if dct is Dictionary:
				for id in dct:
					if String((dct[id] as Dictionary).get("n", "")) == nm:
						return {"id": String(id), "n": nm, "pic": int((dct[id] as Dictionary).get("pic", 0))}
	for b in bots.list:
		if String(b.name) == nm:
			return {"b": int(b.i), "n": nm}
	return {"n": nm}

## chegou de outro aparelho: mostra no chat de abates daqui
func kf_rx(d: Dictionary) -> void:
	if feed == null or ended:
		return
	feed.add(_kf_quem(d.get("a")), _kf_quem(d.get("v")), String(d.get("w", "")).substr(0, 40), bool(d.get("kn", false)),
		_kf_quem(d.get("as")))

func _kf_quem(x) -> Dictionary:
	if not (x is Dictionary) or (x as Dictionary).is_empty():
		return {}
	var nm := String(x.get("n", "")).substr(0, 18)
	if x.has("id"):
		var id := String(x.id)
		if id == String(Game.profile.id):
			return _me_who()
		return {"n": nm, "pic": clampi(int(x.get("pic", 0)), 0, 7), "mate": mnet != null and (mnet.members as Array).has(id)}
	if x.has("b"):
		var i := int(x.b)
		if i >= 0 and i < bots.list.size():
			return _bot_who(bots.list[i])
	return {"n": nm, "pic": feed.bot_pic(nm)}

## o jogador caiu/morreu
func _feed_me(knock: bool) -> void:
	if knock and mnet and mnet.has_method("abate_caido"):
		mnet.abate_caido()                         # (online) quem me derrubou: guardado para o abate e no chat
	var k := {}
	var w := "zona"
	var ks := String(player.killer)
	var ka := {}
	if ks == "agua":
		w = "agua"
	elif ks != "" and ks != "zona":
		var parts := ks.split("|")
		if parts[0] != "":
			ka = _kf_nome(parts[0])
			k = {"n": parts[0], "pic": int(ka.pic) if ka.has("pic") else feed.bot_pic(parts[0])}
		w = parts[1] if parts.size() > 1 else ""
	# morri caído: o abate é de quem me derrubou (player.die_down); quem acabou comigo aparece como assistência
	var ass := {}
	var aa := {}
	var fs := String(player.fin)
	if not knock and fs != "" and fs != "zona" and fs != "agua":
		var fp := fs.split("|")[0]
		if fp != "" and fp != String(k.get("n", "")):
			aa = _kf_nome(fp)
			ass = {"n": fp, "pic": int(aa.pic) if aa.has("pic") else feed.bot_pic(fp)}
	feed.add(k, _me_who(), w, knock, ass)
	if mnet:
		mnet.send_kf(ka, _kf_eu(), w, knock, aa)    # os outros da partida também veem

func _feed(nm: String, mine: bool) -> void:
	if hud and hud.combat:
		hud.combat._feed.append([nm, mine, Time.get_ticks_msec()])

## fim de partida: colocação, estatísticas e prêmios; salva no perfil.
## state "out": você saiu antes do fim (estava eliminado, a equipe ainda jogando) — sem colocação final.
func _end(win: bool, state := "") -> void:
	if ended:
		return
	if parked:
		_park_later = _end.bind(win, state)     # roda quando a partida voltar (tela final)
		return
	ended = true
	end_ms = Time.get_ticks_msec()
	PV.apagar()
	var place := 1 if win else enemies_left() + 1
	if state == "out":
		place = 0
	var tot := BOTS_N + 1
	if bots.team_size > 1:
		tot = int(ceil(float(BOTS_N + 1) / float(bots.team_size)))
	if spec:
		spec.close()
		spec = null
	var st := {"win": win, "state": state if state != "" else ("win" if win else "loss"), "place": place, "total": tot,
		"kills": bots.kills, "dmg": int(bots.dmg_by_player), "time": int(alive_t), "dist": int(walked), "killer": player.killer,
		"hs": bots.hs_kills, "dur": int(match_t), "tab": String(minfo.get("tab", Game.sel.tab)), "team": String(minfo.get("team", Game.sel.get("team", "solo"))),
		"ranked": bool(minfo.get("ranked", Game.sel.get("ranked", false))),
		"map": String(Game.sel.get("map", "")), "mis": _mis_stats(), "sala": sala(), "rid": rank_id}
	publish_result()
	var me = load("res://scripts/match_end.gd").new()
	add_child(me)
	me.show_result(st)

## números da partida para as missões (scripts/missions.gd)
func _mis_stats() -> Dictionary:
	var heals := 0
	for k in ["bandagem", "socorros", "analgesico", "energetico"]:
		heals += int(player.used.get(k, 0))
	var air := 0
	for bid in (boxes.looted if boxes else {}):
		if String(boxes.looted[bid]) == "AIRDROP":
			air += 1
	return {"drive": int(driven), "rev": revived, "heal": heals, "medkit": int(player.used.get("socorros", 0)),
		"box": boxes.looted.size() if boxes else 0, "air": air}

func quality_name() -> String:
	return GRAF.nome(quality)

## Qualidade gráfica (5 níveis). Baixa = celular bem fraco: resolução 3D menor, enxerga menos longe (a neblina esconde
## o corte), versões simples dos modelos mais cedo, detalhes e interiores dos prédios só de perto, terreno com menos
## texturas e sem sombra do sol. Extrema = tudo no máximo (sombra até longe e bem suave, nitidez, brilho, cor, visão
## até o horizonte). Quem aplica é scripts/visao.gd; os números ficam em scripts/distancias.gd (até onde cada coisa
## aparece e a qualidade automática) e scripts/graficos.gd (sombra, brilho, cor, céu, chão) e scripts/posfx.gd (nitidez).
const DIST = preload("res://scripts/distancias.gd")
const GRAF = preload("res://scripts/graficos.gd")

func apply_quality() -> void:
	if visao:
		visao.aplicar()

## o jogador trocou a qualidade nas Configurações (graficos.gd mudou(), fora do quadro): a imagem muda na hora, por trás
## da tela de Configurações. Guardada no saguão: não mexe na tela (é do saguão agora); unpark() reaplica
func graficos_mudou() -> void:
	quality = GRAF.q()
	if parked:
		return
	if visao:
		visao.qualidade_mudou()        # o jogador escolheu: a qualidade automática volta ao primeiro degrau


# ---------------- Contra Squad (contra.gd) ----------------
## começo de rodada: quem estava acompanhando a equipe volta a jogar
func cs_back() -> void:
	if spec:
		spec.close()
		spec = null
	spectating = false
	_boxed = false
	_vic_t = 0.0
	stop_revive()
	player.cam.make_current()
	if hud:
		hud.visible = true
		hud.set_process_input(true)

## fim do Contra Squad (alguém chegou a 5 rodadas)
func cs_over(win: bool) -> void:
	if ended:
		return
	ended = true
	end_ms = Time.get_ticks_msec()
	if spec:
		spec.close()
		spec = null
	spectating = false
	if hud:
		hud.visible = false
		hud.set_process_input(false)
	var st := {"win": win, "state": "win" if win else "loss", "place": 1 if win else 2, "total": 2,
		"kills": bots.kills, "dmg": int(bots.dmg_by_player), "time": int(alive_t), "dist": int(walked), "killer": player.killer,
		"hs": bots.hs_kills, "dur": int(match_t), "tab": "sq", "team": String(Game.sel.get("team", "squad")),
		"map": String(Game.sel.get("map", "")), "mis": _mis_stats(), "sala": sala()}
	# meus números vão para os parceiros: todos fazem a mesma conta e chegam no mesmo MVP (antes cada um só tinha os
	# próprios números e cada aparelho mostrava o seu jogador como MVP)
	publish_result()
	var me = load("res://scripts/match_end.gd").new()
	add_child(me)
	me.show_result(st)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("partida", t0)


# ---------------- partida guardada (internet caiu e o jogador apertou REINICIAR, net_ui.gd) ----------------
## O jogo recarrega (tela de carregamento -> lobby) com a partida guardada fora da tela: parada, escondida,
## fora da física e sem som. No lobby, depois das novidades, o jogador escolhe CONTINUAR (ela volta do ponto
## em que parou) ou DESISTIR. O que estava agendado para esse meio tempo (tela final, assistir a equipe)
## fica para quando ela voltar.
var parked := false
var _park_vis := []
var _park_env: Environment
var _park_cam: Camera3D
var _park_later := Callable()

func park() -> void:
	if parked:
		return
	_pv_salvar(true)                           # (se o jogo fechar com ela guardada, ainda dá para voltar)
	_park_unix = Time.get_unix_time_from_system()
	parked = true
	_park_cam = get_viewport().get_camera_3d()
	process_mode = Node.PROCESS_MODE_DISABLED
	visible = false
	_park_vis.clear()
	_hide_2d(self)
	for w in find_children("*", "WorldEnvironment", true, false):
		_park_env = (w as WorldEnvironment).environment
		(w as WorldEnvironment).environment = null
	if hud:
		hud.release_all()
		hud._move_fps(false)
	if player and player.get("_flash"):
		player._flash.queue_free()            # som abafado do clarão não pode ficar no lobby
		player._flash = null

func _hide_2d(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer or c is CanvasItem:
			if c.visible:
				_park_vis.append(c)
				c.visible = false
		else:
			_hide_2d(c)

func unpark() -> void:
	if not parked:
		return
	parked = false
	var tree := get_tree()
	var old := tree.current_scene
	tree.current_scene = self
	if old and old != self:
		old.queue_free()
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	for c in _park_vis:
		if is_instance_valid(c):
			c.visible = true
	_park_vis.clear()
	for w in find_children("*", "WorldEnvironment", true, false):
		(w as WorldEnvironment).environment = _park_env
	if is_instance_valid(_park_cam):
		_park_cam.make_current()
	quality = GRAF.q()                          # (pode ter trocado nas Configurações do saguão)
	apply_quality()
	# a partida online seguiu sem ela: o relógio, a zona e o avião andam o tempo que passou, e o loot, as caixas e os
	# veículos são pedidos de novo para quem roda os bots (match_net.gd volta)
	if mnet and not cs and _park_unix > 0.0:
		var gap := maxf(0.0, Time.get_unix_time_from_system() - _park_unix)
		match_t += gap
		if zone:
			zone.t += gap
		if drop and is_instance_valid(drop) and player.air != DZPlayer.Air.PLANE:
			drop.t += gap
		if mnet.has_method("volta"):
			mnet.volta(false)
	_park_unix = 0.0
	if Game.music:
		Game.music.stop()
	if hud:
		hud.release_all()
		if not spectating:
			hud._move_fps(true)
	if _park_later.is_valid():
		var f := _park_later
		_park_later = Callable()
		f.call()

## desistiu da partida guardada: conta como saída (igual ao DESISTIR da partida) e some sem trocar de tela
func drop_parked() -> void:
	if not ended:
		leave_to_lobby(false)
	queue_free()

# ---------------- Ranqueada: pontos da temporada (rank_temporada.gd) ----------------
var rank_id := ""              # partida ranqueada com o desconto da largada ("" = esta partida não desconta)

## total para a colocação: jogadores no solo, equipes nos outros modos (igual à tela final)
func _tot() -> int:
	if bots and bots.team_size > 1:
		return int(ceil(float(BOTS_N + 1) / float(bots.team_size)))
	return BOTS_N + 1

## esta partida vale pontos da temporada: Clássico Ranqueado (nem treino, nem Contra Squad, nem sala)
func _vale_rank() -> bool:
	return not training and not cs and not sala() and String(minfo.get("tab", Game.sel.tab)) == "br" \
		and bool(minfo.get("ranked", Game.sel.get("ranked", false))) and RTS.pode_ranqueada()

## largada: a ranqueada que tinha ficado para trás (fechou o jogo, saiu no meio) vira abandono; esta já desconta o
## pior resultado (volta no fim, match_end.gd). Voltando para a mesma partida (CONTINUAR), não desconta de novo.
func _rank_largada(in_plane: bool) -> void:
	if training:
		return
	if volta.is_empty():
		RTS.abandono_fim()
	if not _vale_rank() or not (in_plane or "--rkteste" in Game.args()):
		return
	if minfo.is_empty():
		rank_id = "l%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 100000]
	else:
		rank_id = "%d_%d" % [int(minfo.get("seed", 0)), int(minfo.get("t0", 0))]
	RTS.largar(rank_id, _tot(), String(minfo.get("team", Game.sel.get("team", "solo"))), String(Game.sel.get("map", "")))

## quanto sair agora custa na Ranqueada (hud.gd pergunta antes): 0 = sair não perde pontos (ou não é Ranqueada)
func custo_saida() -> int:
	if rank_id == "" or ended or player == null or player.dead:
		return 0
	return RTS.custo_saida(rank_id)

## botão sair da partida (hud.gd). Fora da Ranqueada sai direto, como sempre. Na Ranqueada: vivo, pergunta antes
## (sair conta como abandono e o desconto da largada fica); morto, sai valendo a colocação em que caiu.
func sair_pedido() -> void:
	if ended:
		return
	if rank_id == "" or RTS.pend().is_empty() or String(RTS.pend().get("id", "")) != rank_id:
		Game.go_lobby()
		return
	if player.dead:
		leave_to_lobby()
		return
	var c := custo_saida()
	var ct: Node = get_tree().root.get_node_or_null("Conta")
	if ct == null or not ct.has_method("perguntar"):
		sair_abandono()
		return
	var tx := Game.t("A partida não volta mais e não vale pontos.")
	if c < 0:
		tx = Game.t("Sair agora conta como abandono: você perde %d pontos da patente da temporada. Se ficar, perde no máximo isso.") % absi(c)
	ct.perguntar(Game.t("SAIR DA PARTIDA?"), tx, Game.t("SAIR AGORA"), Game.t("FICAR"), func(sim: bool):
		if not sim or ended:
			return
		if player.dead:
			leave_to_lobby()
		else:
			sair_abandono())

## saiu pelo botão no meio da Ranqueada: conta como abandono (o desconto da largada fica) e a partida não volta mais
func sair_abandono() -> void:
	if ended:
		return
	ended = true
	PV.apagar()
	if rank_id != "":
		RTS.abandono_fim("", rank_id)
	Game.go_lobby()

# ---------------- volta para a partida (partida_viva.gd) ----------------
## a partida online é guardada no celular (a cada 2 s, ao ir para o fundo e ao ser guardada na memória): se o jogo
## fechar no meio, o saguão oferece CONTINUAR (net_ui.gd offer). agora = grava já (fundo, fechar, guardar na
## memória); a de 2 em 2 s vai para o disco noutra linha (partida_viva.gd salvar)
func _pv_salvar(agora := false) -> void:
	if minfo.is_empty() or cs or training or ended or parked or player == null or player.dead or mnet == null:
		return
	var d := {"mi": minfo, "aviao": player.air == DZPlayer.Air.PLANE, "ar": int(player.air), "yaw": snappedf(player.yaw, 0.01),
		"hp": snappedf(float(player.hp), 0.1), "boost": snappedf(float(player.boost), 0.1), "dn": bool(player.downed),
		"dhp": snappedf(float(player.down_hp), 0.1), "kn": int(player.knocks), "kit": PV.kit(player.inv),
		"k": int(bots.kills), "dg": snappedf(float(bots.dmg_by_player), 0.1), "hs": int(bots.hs_kills),
		"wk": snappedf(walked, 0.1), "dr": snappedf(driven, 0.1), "rv": int(revived), "kl": String(player.killer),
		"nid": int(loot.next_id)}
	if player.air != DZPlayer.Air.PLANE:
		var p := player.global_position
		d["p"] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
		d["veh"] = player.veh != null
	PV.salvar(d, agora)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_inside_tree() and mnet != null and not cs:
			_pv_salvar(true)
		PV.esperar()                               # a de 2 em 2 s que ainda estava indo termina antes do fundo

func _exit_tree() -> void:
	PV.esperar()                                   # gravação da partida ainda indo para o disco: termina antes de sair

## entrou de novo numa partida que tinha fechado no meio: sai do avião sem saltar (ele segue o voo com os bots) e fica
## onde estava, com tudo o que tinha (vida, caído, armas, munição, itens, capacete, colete, mochila e os números).
## Fechou dentro do avião: entra como quem só chegou atrasado (salta normal)
func _volta_entrar() -> void:
	var v := volta
	var pp = v.get("p")
	if not bool(v.get("aviao", false)) and pp is Array and (pp as Array).size() >= 3:
		var p := Vector3(float(pp[0]), float(pp[1]), float(pp[2]))
		if drop:
			drop.left()
		player.drop = null
		player.air = DZPlayer.Air.NONE
		player.col.disabled = false
		player.model.visible = true
		player.velocity = Vector3.ZERO
		player.arm.spring_length = 3.4
		player.cam_h = 1.65
		player.pitch = -0.1
		# o chão embaixo de onde estava (no ar ou num veículo: o primeiro chão embaixo)
		var y := p.y
		var no_ar := int(v.get("ar", 0)) != 0 or bool(v.get("veh", false))
		var g: float = world.ground(p.x, p.z, p.y + (0.6 if no_ar else 1.2))
		if no_ar:
			if g != 0.0:
				y = g
		elif g > p.y - 4.0 and g < p.y + 1.3:
			y = g
		player.global_position = Vector3(p.x, y + 0.08, p.z)
		player.yaw = float(v.get("yaw", 0.0))
		player.model.rotation.y = player.yaw + PI
		player.tp_n += 1                           # o jogo mudou o jogador de lugar de propósito (a vigia dos outros sabe)
	var h: int = PV.kit_volta(player.inv, v.get("kit") if v.get("kit") is Dictionary else {})
	if h >= 0:
		gun.equip(h)
	player.hp = clampf(float(v.get("hp", 100.0)), 1.0, 100.0)
	player.boost = clampf(float(v.get("boost", 0.0)), 0.0, 100.0)
	bots.kills = int(v.get("k", 0))
	bots.dmg_by_player = float(v.get("dg", 0.0))
	bots.hs_kills = int(v.get("hs", 0))
	walked = float(v.get("wk", 0.0))
	driven = float(v.get("dr", 0.0))
	revived = int(v.get("rv", 0))
	player.killer = String(v.get("kl", ""))
	if bool(v.get("dn", false)) and player.air == DZPlayer.Air.NONE:
		player._knock()                            # estava caído (o chat de abates ainda não está ligado: sem aviso)
		player.down_hp = clampf(float(v.get("dhp", 100.0)), 1.0, 100.0)
		player.knocks = maxi(1, int(v.get("kn", 1)))
	print("VOLTA entrou: pos=%s hp=%.0f caido=%s mao=%d armas=%s" % [str(player.global_position), float(player.hp), str(player.downed), h, str(player.inv.slots)])

## voltou para uma partida que já acabou (ninguém mais rodando ela): avisa e volta ao saguão (não conta partida)
func volta_acabou() -> void:
	PV.apagar()
	if ended:
		return
	ended = true
	if rank_id != "":
		RTS.abandono_fim("", rank_id)              # a partida acabou sem ele: fica o desconto da largada (abandono)
	if mnet:
		mnet.leave()
	load("res://scripts/nuvem.gd").aviso(self, "A partida já terminou")
	Game.go_lobby()
