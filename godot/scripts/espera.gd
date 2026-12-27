## ILHA DE ESPERA do Battle Royale: um mapinha separado (não fica no mapa da partida) onde os jogadores de
## verdade esperam a partida começar. A ilha é uma cena pronta (assets/ilha/ilha.scn, montada por
## tools/build_ilha.gd + tools/ilha_obras.gd, tudo feito em código): praça de pedra com rosa dos ventos,
## palco do Top 3 com arco de flores na frente da cachoeira, farol listrado com escada em caracol, casa do
## faroleiro, píer com barcos, quiosque de palha, praia com vôlei, guarda-sóis, fogueira e rede, área de
## diversão (camas elásticas, torre de pular, troncos), balões, mirante no alto do morro, gaivotas e golfinhos.
## Aqui ela ganha vida: o facho do farol gira, os balões voam em volta, os barcos balançam, as gaivotas
## circulam, os golfinhos saltam, a cama elástica joga para cima, a bola da praia pode ser chutada; e os sons
## (mar, cachoeira, fogueira, gaivotas) também são feitos em código (tools/gen_sons_ilha.py).
## No palco fica o PÓDIO do Top 3 do Ranking Mundial: cada pedestal com o personagem e a roupa que o jogador
## está usando, parado respirando, com o nome em cima da cabeça (a conexão dele só abre com a ilha já conectada).
## Quem está procurando partida no mesmo modo aparece andando na ilha (espera_net.gd); o relógio em cima
## mostra quanto falta (equipe ainda chegando: "aguardando" no lugar do relógio parado). Acabou: vai para a partida
## (Loading -> Match), que já estava carregando por trás.
## O personagem e os botões são os mesmos da partida (DZPlayer + DZHud): analógico do jeito configurado (corrida
## Manual/Automática/Mista), pular, agachar, deitar, olhadinha, nadar e os passos com o som do chão de cada lugar.
## Pelo Treinamento (mapa Ilha de Passeio) a ilha abre só para passear e conversar: sem fila, sem relógio; quem
## está passeando ao mesmo tempo aparece na ilha (passeio_net.gd) e o que cada um escreve no chat aparece num
## balão em cima da cabeça (some sozinho; escreveu de novo, troca). Na ilha do Battle Royale não tem chat.
## Nas duas: perto de um banco (ou dos troncos da fogueira) aparece o botão de sentar (dois lugares em cada);
## perto da luneta do mirante, o de olhar: pela luneta dá para ver lá longe a ilhota com a placa do jogo.
## Sair volta ao lobby.
extends Node3D

const NET := preload("res://scripts/espera_net.gd")
const PNET := preload("res://scripts/passeio_net.gd")
const BUBBLE_T := 6.0         # quanto tempo a mensagem fica em cima da cabeça
const TELE_FOV := 6.0         # luneta: aumento (campo de visão em graus)
## máscara da luneta: tudo preto menos os dois círculos das lentes (borda macia e um pouco escura por dentro)
const TELE_SH := """shader_type canvas_item;
uniform vec2 size = vec2(1280.0, 720.0);
void fragment() {
	vec2 p = UV * size;
	float r = size.y * 0.47;
	vec2 c1 = vec2(size.x * 0.5 - r * 0.6, size.y * 0.5);
	vec2 c2 = vec2(size.x * 0.5 + r * 0.6, size.y * 0.5);
	float d = min(length(p - c1), length(p - c2)) - r;
	float a = smoothstep(-r * 0.05, r * 0.015, d);
	float v = smoothstep(-r * 0.32, 0.0, d) * 0.35;
	COLOR = vec4(0.0, 0.0, 0.0, max(a, v));
}
"""
const MQTT := preload("res://scripts/mqtt.gd")
## o cenário da ilha: lido só quando a ilha monta (a tela de carregamento já pede em segundo plano). Como preload ele
## ficava na memória a partida inteira e depois no saguão (o script continua guardado pelo Godot depois de usado).
const ILHA := "res://assets/ilha/ilha.scn"
const STEPS := preload("res://scripts/steps.gd")
const RT := "dz3d/g1/rank/u/"
const RED := Color(0.78, 0.07, 0.09)
const SND := "res://assets/sfx/ilha/"
const SPAWN_Y := 2.3          # praça (piso em y = 2.02)
const KIND_HALF := 128        # mapa de chão da ilha: 1 pixel por metro, de -128 a +128

var net
var player: DZPlayer
var hud: DZHud
var island := true           # o HUD vê que é a ilha (sem minimapa; sair = sair da fila)
var visit := false           # passeio pelo Treinamento: sem fila e sem relógio
var _net_args := []          # Battle Royale: a fila (e o relógio) começa quando a ilha já está na tela
var _frames := 0
var _kb := false             # teclado (teste no computador) mexendo o personagem
var time_lbl: Label
var count_lbl: Label
var avatars := {}            # id -> {model, ap, tag, pos, tpos, rot, trot, anim, look}
var podium := []             # 3 pedestais: {top, node, tag, id, look}
var rank := {}               # id -> dados do ranking (nome, pontos, roupa)
var rmq
var _rank_t := 0.0
var _rank_dirty := false
## conexão do pódio: só abre depois que a da ilha já está de pé há um tempo (a lista do ranking são os avisos guardados
## de todos os jogadores: milhares de mensagens que, chegando junto com a ilha, atrasavam a sala e o aviso de começar).
## A lista inteira vem no máximo a cada 10 min; no resto do tempo só os primeiros do ranking (o pódio e os logo abaixo)
const RANK_ESPERA := 4.0
const RANK_TODOS_MS := 600000
const RANK_TOP := 10
static var _rank_cache := {}         # id -> aviso dos primeiros do ranking (o pódio já aparece na próxima ilha)
static var _rank_todos := -10000000  # quando a lista inteira chegou por último (relógio do celular)
var _rank_conta := 0.0       # há quanto tempo a conexão da ilha está de pé (antes de abrir a do pódio)
var _rank_fase := 0          # 1 = lista inteira chegando; 2 = só os primeiros
var _rank_ms := 0            # (fase 1) quando assinou a lista inteira
var _rank_ult := 0           # (fase 1) quando chegou o último aviso
var _rank_ass: Array = []    # (fase 2) tópicos dos primeiros assinados
var head_lbl: Label          # "A PARTIDA VAI COMEÇAR EM:" (ou o aviso de que está aguardando a equipe)
var _esp_vis := -1           # o que a placa mostra: 0 = relógio, 1/2 = aguardando (espera_net.gd aguardando())
var _leaving := false
var passeio := false         # Ilha de Passeio (Treinamento): outros jogadores passeando e chat
var seats := []              # lugares nos bancos: {at: Transform3D (pé do corpo e para onde olha), out: onde levanta}
var _seat_near := -1
var _sat_icon := false
var _luneta: Node3D
var _placa: Node3D
var _alvo: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _sky_mat: ShaderMaterial
const GRAF = preload("res://scripts/graficos.gd")
const POSFX = preload("res://scripts/posfx.gd")
const SOL_ENERGIA := 1.15
var _hud_root: Control
var b_seat: Button
var b_tele: Button
var b_chat: Button
var _tele := {}              # olhando pela luneta: {cam, layer, root, mask, fog, yaw, pitch, y0, p0}
var _chat := {}              # chat aberto: {layer, panel, edit}
var _bubbles := {}           # id ("" = eu) -> {box, lbl, tail, t}
var _bub_layer: CanvasLayer
var _bub_root: Control
# peças da ilha que mexem
var ilha: Node3D
var _kind_img: Image
var _facho: Node3D
var _facho_giro := 0.55
var _baloes := []            # {node, voo (Array) ou preso}
var _barcos := []            # {node, boia, y, fase}
var _bandos := []            # {node, giro}
var _golfinhos := []         # {node, salto, u, fx}
var _bola: RigidBody3D
var _bola_casa := Vector3.ZERO
var _bola_agua := 0.0
var _chute_t := 0.0
var _cama_t := 0.0
var _gaivota_t := 3.0
var _t := 0.0
# sons
var _ondas: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer3D] = []
var _pool_i := 0
var _snd := {}

func _ready() -> void:
	Game.init()
	get_viewport().disable_3d = false     # a ilha sempre desenha o 3D (uma tela do lobby pode ter deixado desligado)
	visit = Game.sel.tab != "br"          # a fila é só do Battle Royale
	passeio = visit
	STEPS.arena = false
	STEPS.kind_fn = _ground_kind
	_environment()
	_build()
	_seats()
	_podium()
	_player()
	_ui()
	_sounds()
	# o pódio aparece já com os primeiros do ranking da ilha anterior; a conexão dele abre depois (_rank_tick)
	rank = _rank_cache.duplicate(true)
	_rank_dirty = not rank.is_empty()
	if visit:
		_net_args = ["passeio"]           # a conexão do passeio também só começa com a ilha já na tela
		return
	var mi = Game.sel.get("match", {})
	var team: Array = [String(Game.profile.id)]
	var lead := String(Game.profile.id)
	if mi is Dictionary and (mi.get("m", []) as Array).size() > 0:
		team = (mi.m as Array).duplicate()
		lead = String(mi.get("host", lead))
	var S: int = {"solo": 1, "duo": 2, "trio": 3, "squad": 4}.get(String(Game.sel.get("team", "solo")), 1)
	_net_args = [team, lead, S]

## a fila só começa (e o relógio só anda) depois que a ilha já foi desenhada: no celular os primeiros quadros
## (shaders, texturas e sombras da ilha) levam alguns segundos, que antes saíam dos 25 de espera
func _start_net() -> void:
	if passeio:
		net = PNET.new()
		add_child(net)
		net.get_state = _my_state
		net.on_chat = _bubble
		net.start()
		_net_args = []
		return
	net = NET.new()
	add_child(net)
	net.get_state = _my_state
	net.on_go = _go
	net.start(_net_args[0], _net_args[1], _net_args[2])
	_net_args = []

# ---------------- ambiente ----------------
## céu azul com nuvens, sol da tarde vindo de lado (a ilha foi feita para essa luz) e névoa leve no horizonte
func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://map/shaders/sky.gdshader")
	sm.set_shader_parameter("top_color", Color(0.2, 0.45, 0.85))
	sm.set_shader_parameter("horizon_color", Color(0.72, 0.84, 0.95))
	sm.set_shader_parameter("ground_horizon", Color(0.72, 0.84, 0.95))
	sm.set_shader_parameter("ground_bottom", Color(0.3, 0.5, 0.65))
	sm.set_shader_parameter("cobertura", 0.36)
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
	sky.sky_material = sm
	_sky_mat = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# luz ambiente neutra e sem reflexo do céu (com o céu a pedra e a grama ficavam azuladas e estouradas)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.7, 0.76)
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.85, 0.95)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	_env = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0)
	sun.light_energy = SOL_ENERGIA
	sun.light_color = Color(1.0, 0.96, 0.88)
	add_child(sun)
	_sun = sun
	# qualidade gráfica (graficos.gd): sombra do sol, brilho, cor, nuvens, resolução 3D, LOD e pós do nível. Trocou
	# nas Configurações: graficos_mudou() refaz na hora
	add_to_group(GRAF.GRUPO)
	graficos_mudou()

## qualidade gráfica da ilha. Baixa sem sombra; Média a sombra de sempre (70 m, duas faixas); Alta, Ultra e Extrema
## sombra mais longa e suave, brilho, cor e (Ultra/Extrema) a nitidez do pós de tela (posfx.gd). A imagem passa sempre
## pelo pós-processamento (cor neutra ligada), como na partida: o brilho do sol fica igual em todos os níveis (sem pós,
## o sol com sombra clareava demais; ver graficos.gd)
func graficos_mudou() -> void:
	if not _tele.is_empty():
		return                      # olhando pela luneta (ela mexe na névoa e na cor): _tele_close() chama de novo
	var q := GRAF.q()
	GRAF.aplicar_global(q)
	GRAF.aplicar_viewport(get_viewport(), float(GRAF.de(GRAF.ESCALA_ILHA, q)), float(GRAF.de(GRAF.LOD_ILHA, q)))
	var dist := float(GRAF.de(GRAF.SOMBRA_ILHA, q))
	GRAF.aplicar_sol(_sun, dist, q)
	GRAF.aplicar_ambiente(_env, _sky_mat, true, q)
	POSFX.ligar(self, q)

# ---------------- a ilha ----------------
## a cena da ilha: a que a tela de carregamento já leu em segundo plano (ou lê agora)
static func _cena_ilha() -> PackedScene:
	var st := ResourceLoader.load_threaded_get_status(ILHA)
	if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var ps = ResourceLoader.load_threaded_get(ILHA)
		if ps is PackedScene:
			return ps
	return load(ILHA)

func _build() -> void:
	ilha = _cena_ilha().instantiate()
	add_child(ilha)
	var chao := ilha.get_node_or_null("Terreno/ChaoColisao")
	if chao and chao.has_meta("kind"):
		_kind_img = chao.get_meta("kind")
	_facho = ilha.get_node_or_null("Farol/Facho")
	if _facho:
		_facho_giro = float(_facho.get_meta("giro", 0.55))
	for n in _kids("Baloes"):
		if n.has_meta("voo"):
			_baloes.append({"node": n, "voo": n.get_meta("voo")})
			# lá no alto a sombra viraria uma mancha escura andando pela ilha
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n.has_meta("preso"):
			_baloes.append({"node": n, "voo": []})
	for n in _kids("Barcos"):
		if n.has_meta("boia"):
			_barcos.append({"node": n, "boia": n.get_meta("boia"), "y": n.position.y, "fase": randf() * TAU})
	for n in _kids("Gaivotas"):
		_bandos.append({"node": n, "giro": float(n.get_meta("giro", 0.3))})
	for n in _kids("Golfinhos"):
		if n.has_meta("salto"):
			(n as Node3D).visible = false
			_golfinhos.append({"node": n, "salto": n.get_meta("salto"), "u": -1.0, "fx": _respingo()})
	_bola = ilha.get_node_or_null("Bola") as RigidBody3D
	if _bola:
		_bola_casa = _bola.global_position

## lugares para sentar: cada marcador do nó "Bancos" (feito em tools/ilha_obras.gd) vira dois lugares, um de
## cada lado do meio do assento; a pessoa fica virada para a frente do banco
func _seats() -> void:
	var bn := ilha.get_node_or_null("Bancos")
	if bn:
		for c in bn.get_children():
			var m := c as Node3D
			if m == null:
				continue
			var B := m.global_transform.basis.orthonormalized()
			var w := float(m.get_meta("w", 0.45))
			var back := float(m.get_meta("back", 0.0))
			var dy := float(m.get_meta("dy", 0.0))
			var sai := float(m.get_meta("sai", 1.0))
			var face := Basis(Vector3.UP, m.global_rotation.y + PI)
			for sx: float in [-1.0, 1.0]:
				var o := m.global_position + B.x * (sx * w) + B.z * back + Vector3(0, dy, 0)
				seats.append({"at": Transform3D(face, o), "out": o - B.z * (0.75 * sai) + Vector3(0, 0.3, 0)})
	_luneta = ilha.get_node_or_null("Luneta") as Node3D
	_placa = ilha.get_node_or_null("IlhaPlaca") as Node3D
	_alvo = ilha.get_node_or_null("IlhaPlaca/Alvo") as Node3D

func _kids(path: String) -> Array:
	var n := ilha.get_node_or_null(path)
	return n.get_children() if n else []

## respingo d'água (golfinho entrando/saindo): gotinhas brancas que sobem e caem
func _respingo() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 26
	p.lifetime = 1.1
	p.explosiveness = 0.92
	p.direction = Vector3.UP
	p.spread = 28.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.5
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.1
	p.scale_amount_max = 0.24
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var gt := GradientTexture2D.new()
	gt.width = 32
	gt.height = 32
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.95))
	gr.set_color(1, Color(1, 1, 1, 0.0))
	gt.gradient = gr
	m.albedo_texture = gt
	qm.material = m
	p.mesh = qm
	var cr := Gradient.new()
	cr.set_color(0, Color(0.95, 0.98, 1.0, 0.9))
	cr.set_color(1, Color(0.9, 0.95, 1.0, 0.0))
	p.color_ramp = cr
	add_child(p)
	return p

# ---------------- pódio do Top 3 (no palco) ----------------
func _podium() -> void:
	var palco := ilha.get_node_or_null("Palco")
	for i in 3:
		var mk: Node3D = palco.get_node_or_null("Podio%d" % (i + 1)) if palco else null
		var top: Vector3 = mk.global_position if mk else Vector3([0.0, -3.1, 3.1][i], 3.5, -15.3)
		var h := float(mk.get_meta("h", 1.0)) if mk else 1.0
		var r := float(mk.get_meta("r", 1.0)) if mk else 1.0
		var col: Color = mk.get_meta("cor", Color.WHITE) if mk else Color.WHITE
		# número grande na parte lisa da frente do pedestal (virado para a praça)
		var nm: Vector2 = mk.get_meta("num", Vector2(-h * 0.52, h * 0.6)) if mk else Vector2(-0.5, 0.5)
		var num := Label3D.new()
		num.text = str(i + 1)
		num.font = Game.font_title
		num.font_size = clampi(int(nm.y * 268.0), 56, 210)
		num.pixel_size = 0.004
		num.modulate = col
		num.outline_size = 12
		num.outline_modulate = Color(0.16, 0.12, 0.06, 0.85)
		num.double_sided = false
		num.position = top + Vector3(0, nm.x, r + 0.04)
		add_child(num)
		var tag := Label3D.new()
		tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # nome de jogador
		tag.font = Game.font_body
		tag.font_size = 56
		tag.pixel_size = 0.008
		tag.outline_size = 14
		tag.modulate = col.lightened(0.25)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = top + Vector3(0, 2.15, 0)
		tag.text = ""
		add_child(tag)
		podium.append({"top": top, "node": null, "tag": tag, "id": "", "look": ""})

## o pódio mostra quem está em 1º, 2º e 3º no Ranking Mundial da temporada agora (troca quando muda; mesma ordem da
## tela do ranking: vagas fixas primeiro, depois pontos)
func _rank_net() -> void:
	rmq = MQTT.new()
	rmq.on_message = func(topic: String, d: Dictionary):
		var id := topic.substr(RT.length())
		if d.is_empty():
			rank.erase(id)
		else:
			rank[id] = d
		_rank_dirty = true
		_rank_ult = Time.get_ticks_msec()
	rmq.on_connected = _rank_assina
	add_child(rmq)
	rmq.start("dzr_" + String(Game.profile.id) + "_" + str(randi() % 100000))

## abre a conexão do pódio RANK_ESPERA s depois que a da ilha conectou (sem internet nem abre); a lista inteira chegou
## (sem aviso novo há 2 s): fica só com os primeiros
func _rank_tick(dt: float) -> void:
	if _leaving:
		return
	if rmq == null:
		var nm = net.get("mq") if net != null else null
		if nm != null and bool(nm.connected):
			_rank_conta += dt
			if _rank_conta >= RANK_ESPERA:
				_rank_net()
		return
	var ms := Time.get_ticks_msec()
	if _rank_fase == 1:
		if (ms - _rank_ms > 5000 and ms - _rank_ult > 2000) or ms - _rank_ms > 30000:
			_rank_so_top()
	elif _rank_fase == 2 and ms - _rank_todos > RANK_TODOS_MS and rmq.connected:
		_rank_assina()                       # passeio comprido: a lista inteira de novo de vez em quando

## assina a lista inteira (faz tempo que não vem, ou ainda não conheço ninguém) ou só os primeiros do ranking
func _rank_assina() -> void:
	if rmq == null or not rmq.connected:
		return
	var ms := Time.get_ticks_msec()
	var top := _rank_top()
	if ms - _rank_todos > RANK_TODOS_MS or top.is_empty():
		_rank_fase = 1
		_rank_ms = ms
		_rank_ult = ms
		rmq.subscribe(RT + "+")
	else:
		_rank_fase = 2
		_rank_ass = top
		rmq.subscribe_many(top)

## a lista inteira chegou: troca pelos primeiros do ranking (os avisos dos outros jogadores param de chegar)
func _rank_so_top() -> void:
	_rank_todos = Time.get_ticks_msec()
	_rank_fase = 2
	if rmq == null or not rmq.connected:
		return
	var top := _rank_top()
	rmq.subscribe_many(top)
	for t in _rank_ass:
		if not top.has(t):
			rmq.unsubscribe(String(t))
	_rank_ass = top
	rmq.unsubscribe(RT + "+")

## tópicos dos primeiros do ranking da temporada (os do pódio e alguns logo abaixo, para trocar na hora se um sair)
func _rank_top() -> Array:
	var out := []
	for e in _rank_ordem().slice(0, RANK_TOP):
		out.append(RT + String(e.id))
	return out

func _rank_ordem() -> Array:
	var RTS = load("res://scripts/rank_temporada.gd")
	var s: int = RTS.temporada()
	var L := []
	for k in rank:
		if rank[k] is Dictionary:
			var e: Dictionary = RTS.entrada(String(k), rank[k])
			if int(e.s) == s and int(e.p) > 0:
				L.append(e)
	return RTS.ordenar(L)

func _update_podium() -> void:
	var ord: Array = _rank_ordem()
	# os primeiros ficam guardados para a próxima ilha (o pódio aparece antes da conexão)
	var c := {}
	for e in ord.slice(0, RANK_TOP):
		if rank.has(String(e.id)):
			c[String(e.id)] = rank[String(e.id)]
	_rank_cache = c
	for i in 3:
		var slot: Dictionary = podium[i]
		var id := String(ord[i].id) if i < ord.size() else ""
		var d: Dictionary = rank.get(id, {})
		var look := "%s|%s|%s|%s|%s|%s" % [id, d.get("c", "m"), d.get("o", ""), d.get("pa", ""), d.get("sh", ""), d.get("ac", "")]
		(slot.tag as Label3D).text = String(d.get("n", "")).substr(0, 18) if id != "" else ""
		if look == String(slot.look):
			continue
		slot.look = look
		if slot.node != null:
			(slot.node as Node3D).queue_free()
			slot.node = null
		if id == "":
			continue
		var ch := String(d.get("c", "m"))
		var m := DZChar.make(ch if ch in DZChar.KINDS else "m")
		add_child(m)
		var OF = load("res://scripts/outfit.gd")
		OF.apply(m, String(d.get("o", "")))
		OF.apply_pants(m, String(d.get("pa", "")))
		OF.apply_shoes(m, String(d.get("sh", "")))
		OF.apply_acc_code(m, String(d.get("ac", "")))
		m.global_position = slot.top
		m.rotation.y = 0.0
		var a: AnimationPlayer = m.get_node_or_null("DZAnim")
		if a and a.has_animation("Idle"):
			a.play("Idle")
			a.seek(randf() * 2.0, true)
		slot.node = m

# ---------------- meu personagem ----------------
## o mesmo personagem da partida (andar, correr, pular, agachar, deitar, pular mureta, nadar, passos)
func _player() -> void:
	player = DZPlayer.new()
	player.immortal = true
	player.sem_queda = true
	add_child(player)
	player.global_position = Vector3(randf_range(-6, 6), SPAWN_Y, randf_range(3, 9))
	player.yaw = 0.0                              # olhando para o palco e a cachoeira
	player.pitch = -0.08
	player.model.rotation.y = PI

func _my_state() -> Dictionary:
	var p := player.global_position
	var a := String(player.get("_cur_anim"))
	return {"x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01), "r": snappedf(player.model.rotation.y, 0.01), "a": a if a != "" else "Idle"}

## tipo de chão embaixo do pé (som do passo): o terreno tem um mapa (areia, grama, terra, pedra) e cada
## obra diz o seu ("piso": madeira, metal, pedra...); dentro d'água rasa é água
func _ground_kind(space: PhysicsDirectSpaceState3D, p: Vector3, exclude: Array) -> String:
	if p.y < 0.05:
		return "agua"
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 1.0, 0))
	q.exclude = exclude
	var h := space.intersect_ray(q)
	if h.is_empty():
		return "grama"
	var n: Node = h.collider as Node
	while n != null and n != self:
		if n.has_meta("kind") and _kind_img != null:
			return _kind_at(h.position)
		if n.has_meta("piso"):
			var k := String(n.get_meta("piso"))
			return "roupa" if k == "cama" else k
		n = n.get_parent()
	return "duro"

func _kind_at(p: Vector3) -> String:
	var i := clampi(int(floor(p.x)) + KIND_HALF, 0, _kind_img.get_width() - 1)
	var j := clampi(int(floor(p.z)) + KIND_HALF, 0, _kind_img.get_height() - 1)
	return String(STEPS.NAMES.get(_kind_img.get_pixel(i, j).r8, "grama"))

## corpo embaixo do pé (cama elástica)
func _floor_body() -> Node:
	var p := player.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p - Vector3(0, 0.35, 0))
	q.exclude = [player.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.collider as Node if not h.is_empty() else null

func _process(dt: float) -> void:
	if not _net_args.is_empty() and not _leaving:
		_frames += 1
		if _frames >= 3:              # dois quadros da ilha já desenhados
			_start_net()
	if player == null:
		return
	_t += dt
	# teclado (teste no computador): setas andam
	var kb := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_down", "ui_up"))
	if kb.length() > 0.1:
		player.move_in = kb.limit_length(1.0)
		_kb = true
	elif _kb:
		player.move_in = Vector2.ZERO
		_kb = false
	if player.global_position.y < -15.0:
		player.global_position = Vector3(randf_range(-4, 4), SPAWN_Y + 0.3, randf_range(3, 8))
		player.velocity = Vector3.ZERO
	_cama(dt)
	_bola_proc(dt)
	_anima(dt)
	_ambiente(dt)
	_rank_tick(dt)
	_rank_t -= dt
	if _rank_dirty and _rank_t <= 0.0:
		_rank_t = 1.0
		_rank_dirty = false
		_update_podium()
	_avatars(dt)
	_seat_tick()
	_bubbles_tick(dt)
	if net and time_lbl:
		var esp: int = int(net.call("aguardando")) if net.has_method("aguardando") else 0
		if esp != _esp_vis:
			_esp_vis = esp
			_relogio_modo(esp)
		if esp > 0:
			head_lbl.modulate.a = 0.6 + 0.4 * absf(sin(_t * 2.4))     # piscando de leve: está esperando, não travado
		else:
			var s := int(ceilf(net.left()))
			time_lbl.text = "%02d:%02d" % [s / 60, s % 60]
		var n: int = net.count()
		count_lbl.text = (Game.t("%d JOGADOR") if n == 1 else Game.t("%d JOGADORES")) % n

## cama elástica: caiu nela, volta lá para cima (agachado para de pular)
func _cama(dt: float) -> void:
	_cama_t -= dt
	if _cama_t > 0.0 or not player.is_on_floor() or player.velocity.y > 0.5 or player.swimming():
		return
	if player.air != DZPlayer.Air.NONE or player.stance != DZPlayer.Stance.STAND:
		return
	var c := _floor_body()
	if c == null or not c.has_meta("pulo"):
		return
	player.velocity.y = float(c.get_meta("pulo")) * randf_range(0.96, 1.03)
	player.set("_jumped", true)
	player.set("_land", 0.0)
	_cama_t = 0.3
	_sfx("cama", player.global_position, -3.0, 6.0, randf_range(0.93, 1.07))

## bola da praia: encostou nela andando, ela sai rolando (correndo vai mais longe); na água ela boia
func _bola_proc(dt: float) -> void:
	if _bola == null:
		return
	_chute_t -= dt
	var bp := _bola.global_position
	var pp := player.global_position
	var d := Vector2(bp.x - pp.x, bp.z - pp.z)
	var dy := bp.y - pp.y
	if _chute_t <= 0.0 and d.length() < 0.72 and dy > -0.5 and dy < 1.2 and not player.swimming():
		var hv := Vector3(player.velocity.x, 0, player.velocity.z)
		var spd := hv.length()
		var dir := Vector3(d.x, 0, d.y).normalized() if d.length() > 0.05 else Vector3(-sin(player.yaw), 0, -cos(player.yaw))
		if spd > 0.5:
			dir = (dir + hv.normalized() * 1.5).normalized()
		_bola.sleeping = false
		_bola.linear_velocity = dir * clampf(2.2 + spd * 1.1, 2.2, 9.0) + Vector3(0, 1.2 + spd * 0.45, 0)
		_bola.angular_velocity = Vector3(dir.z, 0, -dir.x) * 8.0
		_chute_t = 0.35
		_sfx("chute", bp, -4.0, 5.0, randf_range(0.92, 1.08))
	# boia: dentro d'água o peso vira empuxo e a água segura
	var dentro := bp.y < -0.06
	_bola.gravity_scale = -0.7 if dentro else 1.0
	_bola.linear_damp = 2.5 if bp.y < 0.1 else 0.3
	_bola_agua = _bola_agua + dt if bp.y < 0.1 else 0.0
	# foi para o fundo do mar, longe demais ou ficou boiando muito tempo: volta para a areia
	if bp.y < -6.0 or Vector2(bp.x, bp.z).length() > 99.0 or _bola_agua > 40.0:
		_bola.global_position = _bola_casa
		_bola.linear_velocity = Vector3.ZERO
		_bola.angular_velocity = Vector3.ZERO
		_bola_agua = 0.0

## o que mexe sozinho: facho do farol, balões, barcos, gaivotas e golfinhos
func _anima(dt: float) -> void:
	if _facho:
		_facho.rotation.y += _facho_giro * dt
	for b in _baloes:
		var n: Node3D = b.node
		var v: Array = b.voo
		if v.is_empty():
			# preso no campo: só balança de leve na corda
			n.rotation = Vector3(sin(_t * 0.37 + 1.0) * 0.012, 0.0, sin(_t * 0.45) * 0.016)
			continue
		var a := float(v[4]) + float(v[3]) * _t
		var c: Vector3 = v[0]
		n.position = c + Vector3(sin(a) * float(v[1]), float(v[2]) + sin(_t * 0.23 + float(v[4])) * 1.8, cos(a) * float(v[1]))
		n.rotation.y = a * 0.4
	for b in _barcos:
		var n: Node3D = b.node
		var bo: Vector3 = b.boia                   # (sobe e desce em m, balanço em rad, ritmo)
		var ph: float = b.fase
		n.position.y = float(b.y) + sin(_t * bo.z + ph) * bo.x
		n.rotation.z = sin(_t * bo.z * 0.8 + ph + 1.0) * bo.y
		n.rotation.x = sin(_t * bo.z * 0.6 + ph) * bo.y * 0.5
	for g in _bandos:
		(g.node as Node3D).rotation.y += float(g.giro) * dt
	_golfinhos_proc()

## golfinhos: de tempos em tempos saltam (sai da água, arco no ar, mergulha) com respingo e som
func _golfinhos_proc() -> void:
	const J := 1.35           # tempo do salto (s)
	const D := 6.5            # distância andada no salto (m)
	const H := 2.9            # altura do arco (m)
	const Y0 := -0.7
	var u_in := asin(-Y0 / H) / PI     # instante em que o arco cruza a água subindo
	for e in _golfinhos:
		var n: Node3D = e.node
		var s: Array = e.salto
		var tc := fposmod(_t + float(s[3]), float(s[2]))
		var prev: float = e.u
		if tc > J:
			if n.visible:
				n.visible = false
			e.u = -1.0
			continue
		var u := tc / J
		var hd := float(s[1])
		var dir := Vector3(sin(hd), 0, cos(hd))
		var pos: Vector3 = (s[0] as Vector3) + dir * (u - 0.5) * D
		pos.y = Y0 + H * sin(PI * u)
		n.visible = true
		n.position = pos
		n.rotation = Vector3(atan2(H * PI * cos(PI * u) / J, D / J), hd + PI, 0.0)
		for cross: float in [u_in, 1.0 - u_in]:
			if prev < cross and u >= cross:
				var at := Vector3(pos.x, 0.05, pos.z)
				var fx: CPUParticles3D = e.fx
				fx.global_position = at
				fx.restart()
				_sfx("espirro", at, -4.0, 9.0, randf_range(0.9, 1.1))
		e.u = u

# ---------------- sons ----------------
func _sounds() -> void:
	_ondas = AudioStreamPlayer.new()
	_ondas.stream = _loop("ondas")
	_ondas.volume_db = -18.0
	add_child(_ondas)
	_ondas.play()
	var cach := ilha.get_node_or_null("Cachoeira")
	if cach:
		_loop3d("cachoeira", cach.get_meta("som", Vector3(-3, 2, -47)), 1.0, 11.0, 90.0)
	var fog := ilha.get_node_or_null("Fogos/SomFogueira") as Node3D
	if fog:
		_loop3d("fogueira", fog.global_position, -1.0, 2.8, 26.0)
	for i in 5:
		var a := AudioStreamPlayer3D.new()
		a.max_distance = 150.0
		add_child(a)
		_pool.append(a)

func _stream(name: String) -> AudioStream:
	if not _snd.has(name):
		_snd[name] = load(SND + name + ".ogg")
	return _snd[name]

func _loop(name: String) -> AudioStream:
	var st := _stream(name)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	return st

func _loop3d(name: String, at: Vector3, vol: float, unit: float, maxd: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = _loop(name)
	a.volume_db = vol
	a.unit_size = unit
	a.max_distance = maxd
	add_child(a)
	a.global_position = at
	a.play(randf() * 4.0)

## som solto num ponto do mundo (vários tocando juntos sem cortar um ao outro)
func _sfx(name: String, at: Vector3, vol: float, unit: float, pitch := 1.0) -> void:
	if _pool.is_empty() or at.distance_to(player.global_position) > 120.0:
		return
	var a: AudioStreamPlayer3D = _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	a.stream = _stream(name)
	a.volume_db = vol
	a.unit_size = unit
	a.pitch_scale = pitch
	a.global_position = at
	a.play()

## mar mais alto perto da praia; gaivotas gritando de vez em quando de um dos bandos
func _ambiente(dt: float) -> void:
	if _ondas:
		var r := Vector2(player.global_position.x, player.global_position.z).length()
		var want := lerpf(-24.0, -11.0, smoothstep(30.0, 82.0, r))
		_ondas.volume_db = move_toward(_ondas.volume_db, want, dt * 6.0)
	_gaivota_t -= dt
	if _gaivota_t <= 0.0 and not _bandos.is_empty():
		_gaivota_t = randf_range(6.0, 15.0)
		var g: Node3D = (_bandos[randi() % _bandos.size()] as Dictionary).node
		var a := randf() * TAU
		var at := g.global_position + Vector3(sin(a) * 10.0, randf_range(-2.0, 2.0), cos(a) * 10.0)
		_sfx("gaivota_%d" % (randi() % 3), at, 2.0, 22.0, randf_range(0.94, 1.08))

## outros jogadores na ilha (da mesma sala): aparecem andando com a roupa deles e o nome em cima
func _avatars(dt: float) -> void:
	if net == null:
		return
	var want := {}
	for id in net.visible_ids():
		want[id] = true
	for id in avatars.keys():
		if not want.has(id):
			(avatars[id].model as Node3D).queue_free()
			(avatars[id].tag as Node3D).queue_free()
			avatars.erase(id)
	for id in want:
		var st: Dictionary = net.players[id].st
		if not st.has("x"):
			continue
		var e: Dictionary = avatars.get(id, {})
		var look := "%s|%s|%s|%s|%s" % [st.get("c", "m"), st.get("o", ""), st.get("pa", ""), st.get("sh", ""), st.get("ac", "")]
		if e.is_empty() or String(e.look) != look:
			if not e.is_empty():
				(e.model as Node3D).queue_free()
				(e.tag as Node3D).queue_free()
			var ch := String(st.get("c", "m"))
			var m := DZChar.make(ch if ch in DZChar.KINDS else "m")
			add_child(m)
			var OF = load("res://scripts/outfit.gd")
			OF.apply(m, String(st.get("o", "")))
			OF.apply_pants(m, String(st.get("pa", "")))
			OF.apply_shoes(m, String(st.get("sh", "")))
			OF.apply_acc_code(m, String(st.get("ac", "")))
			var tag := Label3D.new()
			tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED     # nome de jogador
			tag.font = Game.font_body
			tag.font_size = 40
			tag.pixel_size = 0.005
			tag.outline_size = 8
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			add_child(tag)
			var p := Vector3(float(st.x), float(st.y), float(st.z))
			e = {"model": m, "ap": m.get_node_or_null("DZAnim"), "tag": tag, "pos": p, "rot": float(st.get("r", 0)), "anim": "", "look": look}
			avatars[id] = e
		var tp := Vector3(float(st.x), float(st.y), float(st.z))
		# de quanto em quanto tempo a posição dele chega (com mais gente na ilha cada um manda menos): anda suave até a
		# próxima, sem chegar e ficar parado esperando
		var rx := int(net.players[id].get("last", 0))
		if rx != int(e.get("rx", 0)):
			if int(e.get("rx", 0)) > 0:
				e["iv"] = lerpf(float(e.get("iv", 0.2)), clampf(float(rx - int(e.rx)) / 1000.0, 0.05, 3.0), 0.3)
			e["rx"] = rx
		var k := clampf(3.0 / float(e.get("iv", 0.2)), 2.0, 10.0)
		e.pos = (e.pos as Vector3).lerp(tp, minf(1.0, dt * k))
		e.rot = lerp_angle(float(e.rot), float(st.get("r", 0)), minf(1.0, dt * k))
		(e.model as Node3D).global_position = e.pos
		(e.model as Node3D).rotation.y = float(e.rot)
		var tag: Label3D = e.tag
		tag.text = String(st.get("n", "Jogador")).substr(0, 18)
		# parceiro de equipe em azul, os outros em branco
		tag.modulate = Color(0.4, 0.85, 1.0) if net.lead != "" and String(st.get("L", "")) == net.lead else Color(1, 1, 1)
		var an := String(st.get("a", "Idle"))
		tag.global_position = (e.pos as Vector3) + Vector3(0, 1.6 if an == "Sit" else 2.1, 0)
		if an != String(e.anim) and e.ap and (e.ap as AnimationPlayer).has_animation(an):
			e.anim = an
			(e.ap as AnimationPlayer).play(an, 0.2)

# ---------------- tela ----------------
func _ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4                       # o relógio fica por cima até da luneta
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	if not visit:
		_clock(root)
	# analógico, botões (pular, agachar, deitar, olhadinha), configurações e sair: o HUD da partida
	hud = DZHud.new()
	hud.player = player
	hud.main = self
	add_child(hud)
	_hud_root = hud.get_child(0) as Control
	# sentar/levantar (perto de um banco livre) e olhar (perto da luneta): no lugar do botão de entrar no carro
	b_seat = hud._ibtn(_hud_root, "sit", 88.0)
	hud._corner(b_seat, 1, 0.5, Vector2(-330, -150))
	hud.tb(b_seat, {"tap": _seat_btn})
	b_seat.visible = false
	b_tele = hud._ibtn(_hud_root, "telescope", 88.0)
	hud._corner(b_tele, 1, 0.5, Vector2(-330, -150))
	hud.tb(b_tele, {"tap": _tele_open})
	b_tele.visible = false
	# chat só na Ilha de Passeio
	if passeio:
		b_chat = hud._ibtn(_hud_root, "chat", 74.0)
		hud._corner(b_chat, 0, 0, Vector2(24, 96))
		hud.tb(b_chat, {"tap": _chat_open})
		_bub_layer = CanvasLayer.new()
		_bub_layer.layer = 0                  # balões embaixo dos botões
		add_child(_bub_layer)
		_bub_root = Control.new()
		_bub_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bub_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bub_layer.add_child(_bub_root)

## relógio em cima (placa escura com pontas vermelhas) e quantos jogadores já estão na sala
func _clock(root: Control) -> void:
	var top := Control.new()
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.offset_left = -230
	top.offset_right = 230
	top.offset_top = 8
	top.offset_bottom = 112
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_meta("ocupa", true)           # o marcador de FPS (overlay.gd) não fica em cima da placa
	top.draw.connect(func():
		var w := top.size.x
		var poly := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - 34, 92), Vector2(34, 92)])
		top.draw_colored_polygon(poly, Color(0.06, 0.08, 0.11, 0.9))
		top.draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(34, 92), Vector2(w - 34, 92), Vector2(w, 0)]), Color(0.3, 0.35, 0.42), 2.0)
		top.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(22, 0), Vector2(46, 64), Vector2(34, 92)]), RED)
		top.draw_colored_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w - 22, 0), Vector2(w - 46, 64), Vector2(w - 34, 92)]), RED))
	root.add_child(top)
	var t1 := DZUI.label(top, "A PARTIDA VAI COMEÇAR EM:", Vector2(0, 8), 20, Color(0.93, 0.95, 0.97), false, true)
	t1.size = Vector2(460, 28)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head_lbl = t1
	time_lbl = DZUI.label(top, "00:%02d" % int(NET.WAIT0), Vector2(0, 30), 50, DZUI.YEL, true)
	time_lbl.size = Vector2(460, 60)
	time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl = DZUI.label(root, "", Vector2(0, 0), 15, Color(0.85, 0.9, 0.95), false, true)
	count_lbl.anchor_left = 0.5
	count_lbl.anchor_right = 0.5
	count_lbl.offset_left = -120
	count_lbl.offset_right = 120
	count_lbl.offset_top = 112
	count_lbl.offset_bottom = 134
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## placa do relógio: a contagem (0) ou, enquanto a equipe ainda não está pronta para procurar partida (1: o dono
## esperando os parceiros chegarem na ilha; 2: o parceiro esperando o dono), o aviso de que está aguardando a equipe,
## em amarelo no meio da placa, no lugar do relógio (antes ficava 00:25 parado, parecendo travado)
func _relogio_modo(esp: int) -> void:
	var w := esp > 0
	head_lbl.text = "AGUARDANDO TODOS OS MEMBROS DA EQUIPE" if w else "A PARTIDA VAI COMEÇAR EM:"
	head_lbl.position.y = 30.0 if w else 8.0
	head_lbl.add_theme_color_override("font_color", DZUI.YEL if w else Color(0.93, 0.95, 0.97))
	head_lbl.modulate.a = 1.0
	time_lbl.visible = not w
	# o texto traduzido tem que caber na placa (embaixo ela é mais estreita)
	var f: Font = head_lbl.get_theme_font("font")
	var txt := head_lbl.atr(head_lbl.text)
	var fs := 24 if w else 20
	while fs > 12 and f != null and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > (350.0 if w else 440.0):
		fs -= 1
	head_lbl.add_theme_font_size_override("font_size", fs)

# ---------------- bancos ----------------
## lugar ocupado: alguém (de outro aparelho) sentado nele
func _seat_taken(i: int) -> bool:
	if net == null:
		return false
	var o: Vector3 = (seats[i].at as Transform3D).origin
	for id in net.players:
		var st: Dictionary = net.players[id].st
		if String(st.get("a", "")) == "Sit" and st.has("x"):
			if Vector3(float(st.x), float(st.y), float(st.z)).distance_to(o) < 0.4:
				return true
	return false

## botão de sentar: aparece perto de um lugar livre; sentado vira o de levantar
func _seat_tick() -> void:
	var sat := not player.seat.is_empty()
	var best := -1
	if not sat and _tele.is_empty() and _chat.is_empty() and player.is_on_floor() and player.air == DZPlayer.Air.NONE \
			and player.veh == null and not player.swimming() and not player.dead:
		var p := player.global_position
		var bd := 1.6
		for i in seats.size():
			var o: Vector3 = (seats[i].at as Transform3D).origin
			if absf(o.y - p.y) > 1.0:
				continue
			var d := Vector2(o.x - p.x, o.z - p.z).length()
			if d < bd and not _seat_taken(i):
				bd = d
				best = i
	_seat_near = best
	b_seat.visible = (best >= 0 or sat) and _tele.is_empty() and _chat.is_empty()
	if sat != _sat_icon:
		_sat_icon = sat
		hud.ico(b_seat, "stand" if sat else "sit")
	b_tele.visible = not sat and _tele.is_empty() and _chat.is_empty() and _luneta != null and _alvo != null \
			and player.is_on_floor() and player.global_position.distance_to(_luneta.global_position) < 2.0

func _seat_btn() -> void:
	if not player.seat.is_empty():
		player.stand_up()
		return
	if _seat_near < 0 or _seat_near >= seats.size() or _seat_taken(_seat_near):
		return
	var st: Dictionary = seats[_seat_near]
	player.sit(st.at, st.out)

# ---------------- luneta ----------------
## olhar pela luneta: a câmera vai para a frente da lente com bastante aumento, apontada para a ilhota da placa
## (que só aparece aqui); arrastar o dedo gira um pouco; o X fecha
func _tele_open() -> void:
	if not _tele.is_empty() or _luneta == null or _alvo == null:
		return
	hud.release_all()
	player.move_in = Vector2.ZERO
	var eye := _luneta.global_position + Vector3(0, 1.25, 0.45)
	var cam := Camera3D.new()
	cam.near = 3.0                       # longe: precisão de profundidade para as letras não sumirem na faixa
	cam.far = 1600.0
	cam.fov = TELE_FOV
	add_child(cam)
	cam.look_at_from_position(eye, _alvo.global_position)
	cam.make_current()
	if _placa:
		_placa.visible = true
	var fog := _env.fog_density
	var adj := [_env.adjustment_enabled, _env.adjustment_contrast, _env.adjustment_saturation]
	_env.fog_density = 0.0                 # a luneta enxerga longe: sem a névoa do horizonte e com cor mais viva
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.06
	_env.adjustment_saturation = 1.15
	player.model.rotation.y = 0.0          # de frente para a luneta, de costas para a câmera de fora
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var mask := ColorRect.new()
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = TELE_SH
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("size", get_viewport().get_visible_rect().size)
	mask.material = sm
	root.add_child(mask)
	var x := hud._ibtn(root, "close", 64.0)
	x.anchor_left = 1.0
	x.anchor_right = 1.0
	x.offset_left = -96.0
	x.offset_right = -32.0
	x.offset_top = 28.0
	x.offset_bottom = 92.0
	x.mouse_filter = Control.MOUSE_FILTER_STOP
	x.pressed.connect(_tele_close)
	hud.visible = false
	hud.modal = root
	if _bub_layer:
		_bub_layer.visible = false
	_tele = {"cam": cam, "layer": layer, "root": root, "mask": sm, "fog": fog, "adj": adj, "yaw": cam.rotation.y, "pitch": cam.rotation.x,
		"y0": cam.rotation.y, "p0": cam.rotation.x}

func _tele_close() -> void:
	if _tele.is_empty():
		return
	(_tele.cam as Camera3D).queue_free()
	(_tele.layer as CanvasLayer).queue_free()
	_env.fog_density = float(_tele.fog)
	_env.adjustment_enabled = bool(_tele.adj[0])
	_env.adjustment_contrast = float(_tele.adj[1])
	_env.adjustment_saturation = float(_tele.adj[2])
	if _placa:
		_placa.visible = false
	_tele = {}
	graficos_mudou()                  # cor e sombra do nível de novo
	player.cam.make_current()
	hud.modal = null
	hud.visible = true
	hud.release_all()
	if _bub_layer:
		_bub_layer.visible = true

func _input(e: InputEvent) -> void:
	if _tele.is_empty():
		return
	if e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		# gira para o lado do dedo, como a câmera do jogo, mas devagar (com o aumento da luneta um arrasto
		# curto já anda bastante) e só em volta da ilhota
		var k := deg_to_rad(TELE_FOV) / maxf(1.0, get_viewport().get_visible_rect().size.y)
		_tele.yaw = clampf(float(_tele.yaw) - d.relative.x * k, float(_tele.y0) - 0.1, float(_tele.y0) + 0.1)
		_tele.pitch = clampf(float(_tele.pitch) - d.relative.y * k, float(_tele.p0) - 0.04, float(_tele.p0) + 0.035)
		(_tele.cam as Camera3D).rotation = Vector3(float(_tele.pitch), float(_tele.yaw), 0)
	elif e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		_tele_close()

# ---------------- chat (só na Ilha de Passeio) ----------------
## abre a barra de escrever em cima (o teclado do celular cobre a parte de baixo da tela)
func _chat_open() -> void:
	if not _chat.is_empty() or not _tele.is_empty():
		return
	hud.release_all()
	player.move_in = Vector2.ZERO
	var vs := get_viewport().get_visible_rect().size
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	var w := minf(700.0, vs.x - 260.0)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var panel := DZUI.panel(root, Vector2((vs.x - w) * 0.5, 48), Vector2(w, 64), Color(0.03, 0.04, 0.055, 0.9), 10, Color(1, 1, 1, 0.18))
	var edit := LineEdit.new()
	edit.position = Vector2(10, 10)
	edit.size = Vector2(w - 150, 44)
	edit.max_length = PNET.MSG_MAX
	edit.add_theme_font_size_override("font_size", 20)
	edit.text_submitted.connect(func(_t): _chat_send())
	panel.add_child(edit)
	var sd := hud._ibtn(panel, "send", 56.0)          # botão redondo do HUD com o aviãozinho
	sd.position = Vector2(w - 132, 4)
	sd.pressed.connect(_chat_send)
	var x := Button.new()
	x.focus_mode = Control.FOCUS_NONE
	x.position = Vector2(w - 68, 6)
	x.size = Vector2(52, 52)
	x.flat = true
	x.icon = load("res://assets/icons/hud/close.svg")
	x.expand_icon = true
	x.pressed.connect(_chat_close)
	panel.add_child(x)
	b_chat.visible = false
	hud.modal = panel
	_chat = {"layer": layer, "panel": panel, "edit": edit}
	edit.grab_focus.call_deferred()

func _chat_send() -> void:
	if _chat.is_empty():
		return
	var edit: LineEdit = _chat.edit
	var txt: String = net.send_chat(edit.text) if net else edit.text.strip_edges().substr(0, PNET.MSG_MAX)
	if txt != "":
		_bubble("", txt)
	edit.text = ""
	edit.grab_focus.call_deferred()

func _chat_close() -> void:
	if _chat.is_empty():
		return
	(_chat.layer as CanvasLayer).queue_free()
	_chat = {}
	DisplayServer.virtual_keyboard_hide()
	hud.modal = null
	hud.release_all()
	b_chat.visible = true

## balão com a mensagem em cima da cabeça ("" = a minha); escreveu de novo enquanto o balão está lá: troca
func _bubble(id: String, txt: String) -> void:
	if _bub_root == null:
		return
	var b: Dictionary = _bubbles.get(id, {})
	if b.is_empty():
		var box := PanelContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.94)
		sb.set_corner_radius_all(14)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 8
		sb.content_margin_bottom = 9
		sb.shadow_color = Color(0, 0, 0, 0.25)
		sb.shadow_size = 4
		box.add_theme_stylebox_override("panel", sb)
		var lbl := Label.new()
		lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED         # mensagem do jogador
		lbl.add_theme_font_override("font", Game.font_body)
		lbl.add_theme_font_size_override("font_size", 19)
		lbl.add_theme_color_override("font_color", Color(0.08, 0.09, 0.11))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(lbl)
		var tail := Polygon2D.new()
		tail.color = Color(1, 1, 1, 0.94)
		tail.polygon = PackedVector2Array([Vector2(-9, 0), Vector2(9, 0), Vector2(0, 12)])
		_bub_root.add_child(box)
		_bub_root.add_child(tail)
		b = {"box": box, "lbl": lbl, "tail": tail, "t": 0.0}
		_bubbles[id] = b
	var l: Label = b.lbl
	l.text = _wrap(txt, 19, 300.0)
	(b.box as PanelContainer).reset_size()
	b.t = BUBBLE_T

## quebra o texto em linhas de até maxw px aqui mesmo (o Label com quebra automática só acerta a altura no
## quadro seguinte e o balão ficava enorme)
func _wrap(txt: String, fs: int, maxw: float) -> String:
	var f: Font = Game.font_body
	var lines := PackedStringArray()
	var cur := ""
	for w in txt.split(" ", false):
		var t := w if cur == "" else cur + " " + w
		if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= maxw:
			cur = t
			continue
		if cur != "":
			lines.append(cur)
		cur = w
		# palavra maior que a linha: corta no meio
		while cur.length() > 1 and f.get_string_size(cur, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > maxw:
			var n := cur.length() - 1
			while n > 1 and f.get_string_size(cur.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > maxw:
				n -= 1
			lines.append(cur.substr(0, n))
			cur = cur.substr(n)
	if cur != "":
		lines.append(cur)
	return "\n".join(lines)

func _bubbles_tick(dt: float) -> void:
	if _bubbles.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	for id in _bubbles.keys():
		var b: Dictionary = _bubbles[id]
		b.t = float(b.t) - dt
		var box: PanelContainer = b.box
		var tail: Polygon2D = b.tail
		if float(b.t) <= 0.0:
			box.queue_free()
			tail.queue_free()
			_bubbles.erase(id)
			continue
		var head := Vector3.INF
		if id == "":
			head = player.global_position + Vector3(0, 1.75 if not player.seat.is_empty() else 2.2, 0)
		elif avatars.has(id):
			var e: Dictionary = avatars[id]
			head = (e.pos as Vector3) + Vector3(0, 2.0 if String(e.anim) == "Sit" else 2.5, 0)
		var show := head != Vector3.INF and cam != null and not cam.is_position_behind(head) and cam.global_position.distance_to(head) < 45.0
		box.visible = show
		tail.visible = show
		if not show:
			continue
		var sp := cam.unproject_position(head)
		var dist := cam.global_position.distance_to(head)
		var k := clampf(12.0 / maxf(dist, 0.1), 0.62, 1.0)
		var a := clampf(float(b.t) / 0.4, 0.0, 1.0)
		box.scale = Vector2.ONE * k
		box.modulate.a = a
		tail.modulate.a = a
		var sz := box.size * k
		box.position = sp - Vector2(sz.x * 0.5, sz.y + 10.0 * k)
		tail.position = sp - Vector2(0, 10.0 * k + 1.0)
		tail.scale = Vector2.ONE * k

# ---------------- sair / começar ----------------
## botão de sair do HUD: sai da fila e volta ao lobby
func leave() -> void:
	_leave()

func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	if net:
		net.stop()
	Game.sel.erase("match")
	Game.go_lobby()

func _go(info: Dictionary) -> void:
	if _leaving:
		return
	_leaving = true
	Game.sel["match"] = info
	Game.sel["island_done"] = true
	if net:
		net.linger()            # quem montou a partida ainda repete o aviso por um instante
	get_tree().change_scene_to_file("res://scenes/Loading.tscn")

func _exit_tree() -> void:
	if rmq:
		rmq.close()
	if STEPS.kind_fn.is_valid() and STEPS.kind_fn.get_object() == self:
		STEPS.kind_fn = Callable()
