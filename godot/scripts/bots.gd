## Bots de teste: saltam do avião junto com você (cada um na sua hora), caem de barriga, abrem o
## paraquedas e pousam espalhados perto do caminho do avião; depois andam e correm pelo mapa (sem física:
## seguem a altura do chão), com as mesmas animações. Longe da câmera não são desenhados (economiza).
## Levam tiro (dano maior na cabeça) e granada; quando morrem caem e deixam no chão algumas coisas
## (arma com munição, kit ou granada).
## Combate: depois de pousar cada um pega uma arma; procura inimigos por perto (você e os outros bots) e só
## atira se enxerga (raio no mapa); rajadas com recarga, som e traçante; a chance de acertar cai com a
## distância. Vão para a próxima zona e correm quando estão fora dela (fora da zona perdem vida).
## Perto da câmera seguram e apontam a arma com os braços (mesmo ajuste do jogador); longe atualizam menos.
class_name DZBots
extends Node3D

const DZChute = preload("res://scripts/chute.gd")
const DZSteps = preload("res://scripts/steps.gd")
var ZONA_C: Vector2 = preload("res://scripts/mapa_perfil.gd").centro()     # centro do mapa (o mesmo CENTER de zone.gd)
const DZItems = preload("res://scripts/items.gd")
const HOLD = preload("res://scripts/hold.gd")
const DZModels = preload("res://scripts/models.gd")
const BOT_NAV = preload("res://scripts/bot_nav.gd")      # caminho dos parceiros: carregado junto (antes o 1º load compilava no meio da partida)
const PANO_GD = preload("res://scripts/pano.gd")
const PANO_PERTO2 := 32.0 * 32.0      # PERTO do pano.gd (22 m) + 10 m de folga: daqui para lá o pano desligado não muda nada
const NAMES := ["Lobo", "Faísca", "Trovão", "Sombra", "Coruja", "Pantera", "Raio", "Tubarão", "Cobra", "Falcão", "Vulto", "Gavião",
	"Furacão", "Bala", "Fantasma", "Jaguar", "Escorpião", "Tigre", "Corvo", "Lince", "Brasa", "Neblina", "Ferro", "Cacique",
	"Pirata", "Ninja", "Mamba", "Urso", "Vespa", "Zangão", "Fera", "Caçador", "Atirador", "Sniper", "Guerreiro", "Viking"]
const ARMS := ["rifle", "rifle", "rifle", "smg", "smg", "shotgun", "pistol", "sniper"]
const NEAR := 120.0          # até essa distância da câmera: braços na arma e arma na mão (visíveis)
const CHUTE_COLORS := [[Color(0.16, 0.44, 0.82), Color(0.95, 0.95, 0.95)], [Color(0.85, 0.16, 0.14), Color(0.12, 0.12, 0.13)],
	[Color(0.2, 0.62, 0.3), Color(0.94, 0.92, 0.86)], [Color(0.95, 0.78, 0.2), Color(0.16, 0.16, 0.18)],
	[Color(0.55, 0.3, 0.75), Color(0.95, 0.95, 0.95)], [Color(0.91, 0.455, 0.176), Color(0.95, 0.95, 0.95)]]

var world: Node3D
var center := Vector2.ZERO
var list: Array = []
var drop                    # avião (partida começando nele)
var loot                    # itens do chão
var boxes                   # caixas de loot (deathbox.gd): o que o bot carregava fica nela ao morrer
var kills := 0              # quantos o jogador derrubou
var alive := 0
var player                  # o jogador (alvo e quem conta abates)
var gun                     # armas do jogador (som e traçante dos tiros dos bots)
var shields                 # escudos de campo (shield.gd): seguram a bala dos bots
var doors                   # portas do mapa (bot abre a porta fechada que está no caminho)
var cactos                  # cactos do Deserto (cactos.gd): a bala do bot quebra os do caminho
var zone                    # zona segura (zone.gd)
var bomba                   # zona vermelha (bombardeio.gd): no aviso e nas bombas os bots saem da área
var dmg_by_player := 0.0    # dano que o jogador causou (fim de partida)
var hs_kills := 0           # abates do jogador com tiro na cabeça (perfil)
var assists := {}           # quem ajudou num abate (machucou e outro terminou): "P" você, "b<i>" bot, "R:<id>" parceiro online
var p_assists := 0          # assistências em jogadores de verdade (finalizei quem outro derrubou: "pa", match_net.gd)

## quem atacou, como chave (fim de partida: assistências)
static func akey(by) -> String:
	if by is Dictionary:
		return "b%d" % int(by.i)
	if by is String:
		if by == "player":
			return "P"
		if String(by).begins_with("R:"):
			return String(by)
	return ""
var on_player_kill: Callable    # (nome) o jogador derrubou alguém
var team_size := 1          # 1 solo, 2 dupla, 3 trio, 4 squad
var mates_n := 0            # parceiros bots do jogador (time 0)
var arena := false          # Contra Squad: sem loot ao morrer, vão atrás do inimigo, param na hora da compra
var frozen := false         # Contra Squad: hora da compra (todos parados no quadrado da equipe)
const REVIVE_T := 6.0       # segundos para reanimar
# partida online da equipe (match_net.gd): no dono os bots pensam; nos outros só repetem o que o dono manda
var puppet := false
var on_remote_hit: Callable      # (índice, dano, cabeça) — parceiro acertou um bot: manda para o dono
var remote_player: Callable      # (id) -> estado do parceiro de verdade
var remote_ids: Callable         # () -> ids dos parceiros de verdade
var on_hit_remote: Callable      # (id, dano, cabeça, "nome|arma") — bot acertou um parceiro de verdade
var on_kill_remote: Callable     # (id, nome do bot) — parceiro de verdade derrubou um bot
var on_feed: Callable            # (quem fez, bot que caiu, só derrubou?) — chat de abates
var cause := ""                  # dano de agora veio de granada/veículo (o chat mostra o desenho certo)
var on_revive_remote: Callable   # (id, progresso) — bot reanimando parceiro de verdade
var on_shot: Callable            # (índice) — bot atirou (vai no pacote)
var on_veh_hit: Callable         # (veículo, ponto, de onde veio) — bala de bot na lataria do veículo de um parceiro de verdade
var on_fling: Callable           # (índice, velocidade) — atropelei um bot: os outros aparelhos veem ele voar
var on_fling_remote: Callable    # (id, velocidade, dano, "nome|veiculo") — atropelei um jogador de verdade
var _wkeys: Array = []
var _down_teams := {}
var _frame := 0
## até onde os bots aparecem: alcance próprio dos jogadores (distancias.gd JOGADOR_ALCANCE, 400 m em todas as qualidades,
## nunca reduzido pela qualidade automática), que cresce com o zoom da luneta. Só o desenho: posição, movimento, tiros e
## rede continuam iguais a qualquer distância
const D = preload("res://scripts/distancias.gd")
var _alc := D.JOGADOR_ALCANCE    # alcance de desenho agora (com o zoom)
var _zoom := 1.0
var _cam: Camera3D
var prof_us := 0.0          # tempo gasto pelos bots por quadro (média, microssegundos)

var _made := 0              # quantos bots já foram montados (a ordem é a mesma em todos os aparelhos)

func _make(rng: RandomNumberGenerator) -> Dictionary:
	# 1 em cada 3 bots é a personagem feminina (pela ordem de criação: igual para todos no online). A malha dela é leve
	# como a do masculino (≈18 mil triângulos) e o LOD automático do Godot cuida da distância
	var kind := "f" if _made % 3 == 1 and "f" in DZChar.KINDS else "m"
	_made += 1
	var b := DZChar.make(kind)
	add_child(b)
	var gis: Array = []
	for mi in b.find_children("*", "GeometryInstance3D", true, false):
		var gi := mi as GeometryInstance3D
		gi.visibility_range_end = D.fim_godot(_alc, D.JOGADOR_MARGEM)
		gi.visibility_range_end_margin = D.JOGADOR_MARGEM      # aparece em X, só some em X + 2 × margem (não pisca)
		gi.lod_bias = D.JOGADOR_LOD_BIAS      # de longe (e na luneta) mantém o modelo com todos os detalhes
		gis.append(gi)
	var ap: AnimationPlayer = b.get_node_or_null("DZAnim")
	# pano das roupas: quem chama o _process dele é o _panos (só quando pode mudar alguma coisa)
	var pn := b.get_node_or_null("Pano") as PANO_GD
	if pn != null:
		pn.externo = true
		pn.set_process(false)
	var d := {"n": b, "ap": ap, "t": Vector2.ZERO, "wait": rng.randf_range(0, 3), "run": rng.randf() < 0.5, "anim": "",
		"st": "ground", "home": center, "vy": 0.0, "chute": null, "open_h": 160.0, "tj": 0.0, "land": Vector2.ZERO, "gy": 0.0,
		"hp": 100.0, "dead": false, "name": NAMES[rng.randi() % NAMES.size()] + str(rng.randi_range(1, 99)),
		"w": "", "arm_t": rng.randf_range(4.0, 22.0), "mag": 0, "cd": 0.0, "burst": 0, "rl": 0.0, "tgt": null, "scan": rng.randf(),
		"react": 0.0, "skill": rng.randf_range(0.55, 1.0), "acc": 0.0, "hold": null, "wm": null, "aim": Vector3.FORWARD,
		"strafe": 0.0, "angry": 0.0, "team": -1, "off": Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9)),
		"dhp": 0.0, "knocker": null, "rev_t": 0.0, "rev_p": 0.0, "tag": null, "ouviu": 0.0}
	d["gis"] = gis
	d["pano"] = pn
	d["alc"] = _alc
	alive += 1
	d["i"] = list.size()
	list.append(d)
	return d

## zoom da câmera agora e o alcance de desenho que vem dele (distancias.gd)
var _troca := 0
var _aviao := 0      # bots ainda no avião (só liga o atalho do _tick; se a conta errar, só fica sem o atalho)
func _zoom_agora(cam: Camera3D) -> float:
	_cam = cam
	_zoom = D.zoom_de(cam)
	var alc := D.jogador_alcance(_zoom)
	if absf(alc - _alc) > 1.0:
		_alc = alc
	_troca = 12
	return _zoom

## alcance de desenho de um boneco (muda com a luneta): quem está na faixa que muda troca na hora (aparece ou some
## agora); os outros, até 12 por quadro (sem pico no quadro em que a luneta entra)
func _faixa_bot(b: Dictionary, dc: float) -> void:
	var ba := float(b.get("alc", _alc))
	if ba == _alc:
		return
	var na_faixa := dc > minf(ba, _alc) - 80.0 and dc < maxf(ba, _alc) + 80.0
	if not na_faixa:
		if _troca <= 0:
			return
		_troca -= 1
	b.alc = _alc
	for g in b.get("gis", []):
		if is_instance_valid(g):
			(g as GeometryInstance3D).visibility_range_end = D.fim_godot(_alc, D.JOGADOR_MARGEM)

## anima o boneco a cada "step" quadros (com o tempo somado, então o ritmo é o mesmo)
var _ap1: Array = []        # tocadores dos bots perto (passo 1) neste quadro: andam no fim do _process (anda_fila)
func _anim_rate(b: Dictionary, step: int, dt: float, i: int, parado := false) -> void:
	anim_rate(b, step, dt, _frame + i, parado, _ap1)

## a regra de animação dos bonecos, a mesma para os bots e os jogadores da rede (match_net.gd):
## tick = contador de quadros + o número do boneco (assim eles não avançam todos no mesmo quadro).
## Com "fila" (bots e match_net) o tocador fica sempre em MANUAL e ligado: os de passo 1 entram na fila e andam no
## fim do _process de quem chamou (anda_fila), o mesmo ponto do quadro em que o modo IDLE os processava. Trocar o
## modo (IDLE <-> MANUAL) ou desligar o tocador apagava os caches das trilhas e o quadro seguinte refazia tudo (pico)
static func anim_rate(b: Dictionary, step: int, dt: float, tick: int, parado := false, fila = null) -> void:
	var ap := b.ap as AnimationPlayer
	if ap == null:
		return
	if fila != null:
		if ap.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			b.adt = 0.0
		if parado:
			b.adt = 0.0             # pose parada na última (o mesmo que o tocador desligado)
			return
		if step <= 1:
			b.adt = 0.0
			(fila as Array).append(ap)
			return
		b.adt = float(b.get("adt", 0.0)) + dt
		if tick % step == 0:
			if ap.active and ap.is_playing():     # clipe sem repetição já terminado: o avanço só refazia e apagava os caches
				ap.advance(float(b.adt))
			b.adt = 0.0
		return
	if parado:
		# esqueleto parado na última pose: o tocador fica ligado (desligar e religar refaz os caches dele) e
		# volta a andar sozinho quando o boneco aparece de novo
		if ap.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		b.adt = 0.0
		return
	if step <= 1:
		if ap.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			b.adt = 0.0
		return
	if ap.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		b.adt = 0.0
	b.adt = float(b.get("adt", 0.0)) + dt
	if tick % step == 0:
		if ap.active and ap.is_playing():     # (clipe sem repetição terminado: o avanço só refazia e apagava os caches)
			ap.advance(float(b.adt))
		b.adt = 0.0

## fila dos tocadores de passo 1 (anim_rate com fila): andam o quadro inteiro, como o modo IDLE fazia, só os ligados e
## tocando (o IDLE só processava esses; avançar um clipe sem repetição já terminado refazia e apagava os caches)
static func anda_fila(fila: Array, dt: float) -> void:
	for k in fila:
		if is_instance_valid(k):
			var ap := k as AnimationPlayer
			if ap.active and ap.is_playing():
				ap.advance(dt)
	fila.clear()

## bots já no chão (teste sem avião)
func spawn(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k in n:
		var d := _make(rng)
		var p := center + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
		(d.n as Node3D).position = Vector3(p.x, world.ground(p.x, p.y), p.y)
	_make_teams()
	for b in list:
		if b.team == 0:
			b.tj = 0.0

## bots dentro do avião: cada um salta numa hora sorteada e escolhe um lugar em terra perto do caminho
func spawn_in_plane(n: int, d, seed := -1) -> void:
	drop = d
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed + 99              # mesma semente em todos da equipe: mesmos bots (nomes, times, ordem)
	else:
		rng.randomize()
	for k in n:
		var b := _make(rng)
		b.st = "plane"
		_aviao += 1
		(b.n as Node3D).visible = false
		var tj := 0.0
		for tries in 20:
			tj = rng.randf_range(0.08, 0.85)
			var tt: float = tj * d.total
			var p: Vector3 = d.pos_at(tt)
			var side := Vector2(-d.dir.y, d.dir.x) * rng.randf_range(-520, 520)
			var fw: Vector2 = d.dir * rng.randf_range(20, 300)
			var land := Vector2(p.x, p.z) + side + fw
			if DZSteps.terra(land.x, land.y):
				b.tj = tt
				b.land = land
				break
		if b.land == Vector2.ZERO:
			b.tj = rng.randf_range(0.3, 0.6) * d.total
			var p2: Vector3 = d.pos_at(b.tj)
			b.land = Vector2(p2.x, p2.z)
			# nunca no mar (ilha menor): anda na direção do centro da ilha até a terra (sem sortear nada a mais)
			for i in 60:
				if DZSteps.terra(b.land.x, b.land.y):
					break
				b.land = b.land.move_toward(ZONA_C, 40.0)
		b.open_h = rng.randf_range(120.0, 220.0)
		b.home = b.land
		b.chute_col = CHUTE_COLORS[k % CHUTE_COLORS.size()]
	_make_teams()

## equipes: os primeiros são os parceiros do jogador (time 0); os outros em grupos que saltam e pousam juntos
func _make_teams() -> void:
	seed(int(list.size()) * 7919 + 13)
	var k := 0
	for b in list:
		if k < mates_n:
			b.team = 0
			b.tj = 1e9                          # salta junto com o jogador
			_tag(b)
		else:
			b.team = 1 + (k - mates_n) / maxi(1, team_size)
		k += 1
	if team_size <= 1:
		return
	var lead := {}
	for b in list:
		if b.team <= 0:
			continue
		if not lead.has(b.team):
			lead[b.team] = b
			continue
		var L: Dictionary = lead[b.team]
		b.tj = float(L.tj) + randf_range(0.2, 1.0)
		b.land = (L.land as Vector2) + Vector2(randf_range(-14, 14), randf_range(-14, 14))
		b.home = b.land
		if L.has("chute_col"):
			b.chute_col = L.chute_col
	randomize()

## nome em cima da cabeça dos parceiros (só do meu time: inimigo não tem nome). O boneco (DZChar) vem em centímetros
## e fica com escala ~0,01; o nome, filho dele, leva a escala de volta (antes ficava 2 cm acima do pé e 100 vezes
## menor: ninguém via o nome dos parceiros bots no Contra Squad nem no BR)
func _tag(b: Dictionary) -> void:
	var l := Label3D.new()
	l.text = String(b.name)
	l.font = Game.font_body
	l.font_size = 40
	l.pixel_size = 0.005
	l.outline_size = 8
	l.modulate = Color(0.4, 0.85, 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	var n := b.n as Node3D
	var s: float = maxf(0.0001, n.scale.x)
	l.scale = Vector3.ONE / s
	l.position = Vector3(0, 2.1 / s, 0)
	n.add_child(l)
	b.tag = l

func _process_dz(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	prof_us = lerpf(prof_us, float(Time.get_ticks_usec() - t0), 0.05)

func _tick(dt: float) -> void:
	_frame += 1
	_ap1.clear()
	_ss = get_world_3d().direct_space_state      # o espaço da física, 1x por quadro (os raios dos bots)
	if arena and _csn != -1:
		if _csn != 2:
			_csn_prepara()          # mapa próprio do Contra Squad: a malha do mapa inteiro (uma vez, na hora da compra)
		elif not frozen:
			_csn_conta()
	if puppet:
		_puppet_tick(dt)
		return
	# times com alguém caído (só esses procuram parceiro para reanimar)
	_down_teams.clear()
	if team_size > 1:
		for o in list:
			if not o.dead and o.st == "down":
				_down_teams[o.team] = true
		if player and player.downed:
			_down_teams[0] = true
		if remote_ids.is_valid():
			for rid in remote_ids.call():
				var e: Dictionary = remote_player.call(rid)
				if not e.is_empty() and e.downed and not e.dead:
					_down_teams[_rteam(e)] = true
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else Vector3.ZERO
	# zoom da mira: com a luneta o inimigo longe aparece grande, então conta como se estivesse mais perto
	var zoom := _zoom_agora(cam)
	var sempre := D.por_q(D.JOGADOR_SEMPRE)
	_fr = cam.get_frustum() if cam else []
	var lim := _alc + 2.0 * D.JOGADOR_MARGEM
	for i in list.size():
		var b: Dictionary = list[i]
		if b.has("fl"):
			_anim_rate(b, 1, dt, i)
			_fling_tick(b, dt)
			_hold_skip(b, false)
			continue
		if b.dead:
			# corpo já sumiu (_vanish_tick): tocador e braços já ficaram parados enquanto estava à vista; nada muda até
			# sky_revive/cs_reset/apply_snapshot, que tiram o "vanish" e mostram o boneco de novo
			if b.has("vanish") and not (b.n as Node3D).visible:
				continue
			_anim_rate(b, 1, dt, i)
			_vanish_tick(b)
			_hold_skip(b, false)
			continue
		# no avião: escondido, esqueleto parado e tocador em MANUAL desde o 1º quadro ("pl"); até a hora do salto nada
		# visível muda. A mesma conta do "plane" do match abaixo; na hora do salto segue o caminho normal (que salta)
		if _aviao > 0 and b.st == "plane" and b.has("pl") and drop != null and is_instance_valid(drop):
			if b.team == 0 and player and player.air != DZPlayer.Air.PLANE and b.tj > 1e8:
				b.tj = drop.t + randf_range(0.3, 1.6)
			if drop.t < b.tj:
				continue
		var n0: Node3D = b.n
		var gp := n0.global_position
		var dc := gp.distance_to(cp)
		if float(b.get("alc", _alc)) != _alc:     # o teste da 1ª linha de _faixa_bot, sem a chamada
			_faixa_bot(b, dc)
		# animação dos bonecos longe a cada 2 ou 3 quadros (a animação é o que mais pesa no processador do
		# celular); perto (ou grande na luneta) anima todo quadro
		var de := dc / zoom
		var step := 1 if de < float(D.JOGADOR_ANIM[0]) else (2 if de < float(D.JOGADOR_ANIM[1]) else 3)
		if dbg_step > 0:
			step = dbg_step
		# na tela (até onde aparece) anima; fora da tela e longe: sem animação
		var st: String = b.st            # nada daqui até o match muda o estado
		var seen := dc < sempre or (dc < lim and cam != null and cam.is_position_in_frustum(gp))
		# travadas (0.99.183): dentro do avião (escondido) ou caindo/no paraquedas fora da tela o esqueleto não anda
		# (a queda e o pouso não leem os ossos); antes os ~99 bots animavam o voo inteiro sem ninguém ver.
		# "ativo" é o antigo ap.active: no chão fora da tela a pose fica parada (tocador em MANUAL sem avançar);
		# desligar o tocador apagava os caches dele e religar refazia tudo (pico a cada bot que entrava na tela)
		var ativo: bool = seen or st != "ground"
		var parado: bool = not ativo or st == "plane" or (not seen and (st == "fall" or st == "chute"))
		_anim_rate(b, step, dt, i, parado)
		if st == "ground" or st == "walk" or st == "down":
			if (_frame + i) % 32 == 0:
				_desenterra(b)
			b.acc = float(b.acc) + dt
			# pensa, anda e acerta os braços no mesmo quadro em que a animação dele avança (longe: a cada 2 ou 3
			# quadros); nos outros quadros o boneco fica como está e o esqueleto não é recalculado (os braços na
			# arma só são refeitos quando a animação mexe). Fora da tela: a cada 2 quadros, ou 4 bem longe
			var every := step if seen else (4 if dc > 220.0 else maxi(step, 2))
			var adv: bool = b.ap != null and ativo and (step == 1 or (_frame + i) % step == 0)
			var st0 := int(b.get("stp", step))
			b.stp = step
			var hk = b.get("hold")
			if hk != null:
				hk.skip = not adv and st0 == step
			if (_frame + i) % every != 0:
				continue
			var bdt: float = b.acc
			b.acc = 0.0
			_think(b, bdt, dc)
			continue
		_hold_skip(b, false)
		match st:
			"plane":
				if drop == null or not is_instance_valid(drop):
					b.st = "ground"
					continue
				b["pl"] = true          # já passou 1 quadro inteiro no avião (atalho do começo do laço)
				if b.team == 0 and player and player.air != DZPlayer.Air.PLANE and b.tj > 1e8:
					b.tj = drop.t + randf_range(0.3, 1.6)      # parceiro: salta logo depois de você
				if drop.t >= b.tj:
					var n: Node3D = b.n
					n.visible = true
					n.position = drop.pos() - drop.forward() * 15.0 + Vector3(0, -4, 0)
					b.vy = -3.0
					b.st = "fall"
					_aviao = maxi(_aviao - 1, 0)
					b.gy = world.ground(b.land.x, b.land.y)
					_anim(b, "FreeFall")
					if b.ap:
						(b.ap as AnimationPlayer).advance(0.0)     # aparece já na pose de queda
			"fall":
				_fall(b, dt)
			"chute":
				# longe (ou fora da tela) o velame só segue o boneco, sem o balanço do tecido
				_glide(b, dt, de > CHUTE_PERTO or not _velame_na_tela(gp))
			_:
				_walk(b, dt)

func _fall(b: Dictionary, dt: float) -> void:
	_follow_land(b)
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	var to: Vector2 = b.land - p
	var dist := to.length()
	var hs := minf(30.0, dist * 0.12) if dist > 1.0 else 0.0
	var v := to.normalized() * hs if dist > 1.0 else Vector2.ZERO
	b.vy = lerpf(b.vy, -(45.0 + 18.0 * clampf(hs / 30.0, 0.0, 1.0)), minf(1.0, dt * 1.6))
	n.position += Vector3(v.x, b.vy, v.y) * dt
	if dist > 2.0:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.y), minf(1.0, dt * 2.0))
	_anim(b, "FreeDive" if hs > 22.0 else "FreeFall")
	var th := _th(n.position.x, n.position.z)
	if n.position.y - b.gy < b.open_h or (not is_nan(th) and n.position.y - th < 40.0):
		b.st = "chute"
		var c: Node3D = DZChute.new()
		c.scale = Vector3.ONE * 0.82
		add_child(c)
		c.alcance(CHUTE_ALCANCE)
		var cc: Array = b.get("chute_col", CHUTE_COLORS[int(b.i) % CHUTE_COLORS.size()])
		c.colors(cc[0], cc[1])
		c.open(n.rotation.y)
		b.chute = c
		_anim(b, "ChuteHang")

const CHUTE_PERTO := 150.0      # até aqui (e na tela) o tecido do velame balança; longe só segue o boneco
var _fr: Array = []             # planos da câmera neste quadro

## o velame (uns 4 m acima do ombro, raio ~6,5 m) aparece na tela? (os planos da câmera apontam para fora)
func _velame_na_tela(p: Vector3) -> bool:
	return velame_na_tela(_fr, p)

## o velame (uns 4 m acima de quem está pendurado) aparece nos planos da câmera fr? (também para match_net.gd)
static func velame_na_tela(fr: Array, p: Vector3) -> bool:
	var c := p + Vector3(0, 4.0, 0)
	for pl in fr:
		if (pl as Plane).distance_to(c) > 6.5:
			return false
	return true
const CHUTE_ALCANCE := 1200.0   # velame dos bots some daqui em diante (1 ou 2 pontos na tela; o boneco some em ~425 m)
var _gq: PhysicsRayQueryParameters3D = null

## chão logo abaixo de quem está no paraquedas: raio curto (de 1 m acima até 5 cm abaixo), reaproveitado.
## Dá o mesmo pouso do raio comprido até o fundo do mar (o primeiro chão que ele achava é este mesmo; só pousa
## quando o chão está a 2 cm do pé), sem varrer 200 m de mapa nem criar um objeto novo por bot a cada quadro.
## y0: altura antes do passo deste quadro. Num quadro longo (travada do celular) o bot descia mais de 1 m de uma vez,
## o raio nascia dentro da terra, não achava o chão e ele caía até o piso de segurança (e andava embaixo da terra a
## partida inteira): agora o raio sai de onde ele estava e, se mesmo assim passou do relevo, o relevo segura.
func _chao_pe(p: Vector3, y0 := -INF) -> float:
	if not (world is DZMap):
		return world.ground(p.x, p.z, p.y + 1.0)
	if _gq == null:
		_gq = PhysicsRayQueryParameters3D.new()
	_gq.from = Vector3(p.x, maxf(p.y, y0) + 1.0, p.z)
	_gq.to = p - Vector3(0, 0.05, 0)
	var ss: PhysicsDirectSpaceState3D = _ss if _ss != null else world.get_world_3d().direct_space_state
	var r := ss.intersect_ray(_gq)
	var th := _th(p.x, p.z)
	if r:
		var gy := (r.position as Vector3).y
		return th if not is_nan(th) and gy < th - 0.3 else gy
	if not is_nan(th) and p.y <= th + 0.02:
		return th
	# sem chão nenhum embaixo (não acontece no mapa: o fundo do mar segura): o raio comprido de sempre decide
	return world.ground(p.x, p.z, p.y + 1.0) if p.y <= 0.02 else -INF

## altura do relevo (só o terreno, sem prédios) em (x, z): scripts/map.gd terreno_h. NAN fora do mapa
func _th(x: float, z: float) -> float:
	return (world as DZMap).terreno_h(x, z) if world is DZMap else NAN

## chão no ponto pelo raio de 1 m acima do pé (caiu/morreu ali), nunca embaixo do relevo
func _chao_aqui(p: Vector3) -> float:
	var g: float = world.ground(p.x, p.z, p.y + 1.0)
	var th := _th(p.x, p.z)
	return th if not is_nan(th) and g < th - 0.3 else g

## rede de segurança (a cada 32 quadros por bot no chão ou caído): embaixo do relevo volta para cima da terra e
## esquece o caminho que tinha (feito lá de baixo)
func _desenterra(b: Dictionary) -> void:
	var n: Node3D = b.n
	var p := n.position
	var th := _th(p.x, p.z)
	if is_nan(th) or p.y >= th - 0.5:
		return
	n.position.y = th
	b.erase("nv")

func _glide(b: Dictionary, dt: float, lite := false) -> void:
	_follow_land(b, false)
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	var to: Vector2 = b.land - p
	var dist := to.length()
	var v := to.normalized() * minf(10.0, dist * 0.4) if dist > 0.5 else Vector2.ZERO
	b.vy = lerpf(b.vy, -5.5, minf(1.0, dt * 2.6))
	var y0 := n.position.y
	n.position += Vector3(v.x, b.vy, v.y) * dt
	if v.length() > 0.5:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(v.x, v.y), minf(1.0, dt * 2.0))
	var side := clampf(angle_difference(n.rotation.y, atan2(to.x, to.y)) * 0.8, -1.0, 1.0) if dist > 2.0 else 0.0
	_anim(b, "ChuteL" if side < -0.5 else ("ChuteR" if side > 0.5 else "ChuteHang"))
	if b.chute:
		(b.chute as Node3D).call("update", dt, n.position + Vector3(0, 1.55, 0), n.rotation.y, side, 0.0, lite)
	var gy := _chao_pe(n.position, y0)
	if n.position.y <= gy + 0.02:
		n.position.y = gy
		if b.chute:
			(b.chute as Node3D).call("collapse")
		b.st = "ground"
		b.wait = randf_range(0.5, 2.0)
		b.erase("rev_land")
		_anim(b, "Land")

## parceiro no ar: vai pousar perto de onde o jogador vai/está
func _follow_land(b: Dictionary, chao := true) -> void:
	if b.team != 0 or player == null or b.has("rev_land"):
		return
	var pp: Vector3 = player.global_position
	b.land = Vector2(pp.x, pp.z) + (b.off as Vector2) * 1.6
	b.home = b.land
	if chao:      # b.gy só é lido no _fall, que chama com chao = true logo antes (no paraquedas o raio comprido sobrava)
		b.gy = world.ground(b.land.x, b.land.y)

func _walk(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var p := Vector2(n.position.x, n.position.z)
	# zona vermelha (bombardeio.gd): no aviso e nas bombas, quem está dentro sai correndo e ninguém vai para lá
	var foge: bool = bomba != null and bomba.perigo2(p, 10.0)
	var fuga: bool = b.get("fuga", false)
	if foge and not fuga:
		b.wait = 0.0                       # viu o perigo agora: larga a espera e escolhe a saída
	elif fuga and not foge:
		b.erase("fuga")
		fuga = false
	b.wait -= dt
	if b.wait > 0.0:
		if b.anim != "Land" or b.wait < 0.3:
			_anim(b, "Idle")
		if b.ap:
			(b.ap as AnimationPlayer).speed_scale = 1.0
		return
	var out: bool = zone != null and zone.outside(n.global_position)
	# parceiro que passou da coleira (o jogador foi para longe) larga o rumo dele e volta correndo
	var longe := _longe(b, p)
	# dentro: escolhe a saída uma vez (os desvios de parede no caminho valem); fora: o rumo não pode entrar na área
	var rumo_ruim := false
	if bomba != null:
		rumo_ruim = (not fuga) if foge else bomba.perigo2(b.t as Vector2, 6.0)
	if p.distance_to(b.t as Vector2) < 1.5 or b.t == Vector2.ZERO or (out and not b.run) or (longe and not b.get("volta", false)) or rumo_ruim:
		b.t = _next_spot(b, p)
		if bomba != null:
			b.t = bomba.rumo(p, b.t, n.position.y)
			if foge:
				b["fuga"] = true
		b["volta"] = longe
		b.run = randf() < 0.6 or out or longe or foge
		b.wait = 0.0 if out or longe or foge else randf_range(0.0, 2.0)
		return
	if _csn == 2:
		_csn_anda(b, p, dt)          # mapa próprio do Contra Squad: pelo caminho da malha (contorna prédios e muros)
		return
	var tgt: Vector2 = b.t
	var d: Vector2 = (tgt - p).normalized()
	var sp: float = 5.5 if b.run else 1.6
	var mvd := _move(b, d * sp * dt)
	if mvd == Vector2.ZERO:
		# parede no caminho: depois de um tempinho escolhe outro rumo (para um lado livre)
		b.stuck = float(b.get("stuck", 0.0)) + dt
		if float(b.stuck) > 0.5:
			b.stuck = 0.0
			b.t = _free_spot(b, p)
		_anim(b, "Idle")
		return
	b.stuck = 0.0
	d = mvd.normalized()
	n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), minf(1.0, dt * 8.0))
	_anim(b, "Run" if b.run else "Walk")
	if b.ap:
		(b.ap as AnimationPlayer).speed_scale = sp / (6.2 if b.run else 1.6)   # ritmo dos passos = velocidade

## no chão: zona, arma, procurar inimigo, lutar ou andar
func _think(b: Dictionary, dt: float, dc: float) -> void:
	var n: Node3D = b.n
	if b.st == "down":
		_down_tick(b, dt, dc)
		return
	if frozen:
		_anim(b, "Idle")
		b.tgt = null
		b.aim = Vector3(sin(n.rotation.y), -0.55, cos(n.rotation.y)).normalized()
		_hold(b, dt, dc, false)
		return
	# cego (granada atordoante): não acha ninguém nem atira; fica parado, virando sem rumo, até passar
	if float(b.get("blind", 0.0)) > 0.0:
		b.blind = float(b.blind) - dt
		b.tgt = null
		b.scan = maxf(float(b.scan), 0.3)
		_anim(b, "Idle")
		n.rotation.y += sin(float(b.blind) * 2.3) * dt * 0.8
		b.aim = Vector3(sin(n.rotation.y), -0.55, cos(n.rotation.y)).normalized()
		_hold(b, dt, dc, false)
		return
	# zona: fora dela perde vida
	if zone and zone.outside(n.global_position):
		b.hp = float(b.hp) - zone.dps() * dt
		if b.hp <= 0.0:
			_die(b, null)
			return
	if b.w == "":
		b.arm_t = float(b.arm_t) - dt
		if b.arm_t <= 0.0:
			var L: Array = DZItems.weapons_loot(ARMS[randi() % ARMS.size()])    # sem as snipers .50 (só do airdrop)
			b.w = L[randi() % L.size()]
			b.mag = int(DZItems.WEAPONS[b.w].mag)
	b.angry = maxf(0.0, float(b.angry) - dt)
	if float(b.get("ouviu", 0.0)) > 0.0:
		b.ouviu = float(b.ouviu) - dt
	b.scan = float(b.scan) - dt
	if b.scan <= 0.0 and b.w != "":
		b.scan = randf_range(0.45, 0.75)
		var t0 = b.tgt
		b.tgt = _find_target(b)
		if b.tgt != null and not _same(b.tgt, t0):
			b.react = randf_range(0.5, 1.1) / float(b.skill)
	if b.tgt != null and (b.w == "" or not _target_ok(b.tgt)):
		b.tgt = null
	var luta := false
	if bomba != null and bomba.perigo(n.global_position, 10.0):
		# zona vermelha: larga a briga (e a reanimação) e sai da área antes das bombas
		_stop_revive(b)
		_walk(b, dt)
		b.aim = Vector3(sin(n.rotation.y), -0.55, cos(n.rotation.y)).normalized()
	elif b.tgt != null and not _rev_firme(b):
		_stop_revive(b)
		_fight(b, dt)
		luta = true
	elif _revive_tick(b, dt):
		pass
	elif b.tgt != null:
		_fight(b, dt)
		luta = true
	else:
		_walk(b, dt)
		b.aim = Vector3(sin(n.rotation.y), -0.55, cos(n.rotation.y)).normalized()
	_hold(b, dt, dc, luta)

## reanimando (ou chegando no parceiro caído): o bot não larga só porque viu um inimigo longe — antes, nas arenas
## pequenas do Contra Squad, qualquer inimigo à vista zerava a reanimação e ela recomeçava toda hora. Larga se
## levou tiro agora há pouco ou se o inimigo chegou perto.
const REV_PERIGO := 12.0       # inimigo mais perto que isso: larga e luta
const REV_VAI := 40.0          # caído até essa distância: vai reanimar mesmo com inimigo longe à vista
func _rev_firme(b: Dictionary) -> bool:
	if team_size <= 1 or not _down_teams.has(b.team):
		return false
	var me: Vector3 = (b.n as Node3D).global_position
	var td := _tpos(b.tgt).distance_to(me)
	var tiro := Time.get_ticks_msec() - int(b.get("hit_ms", 0)) < 1500
	if float(b.rev_t) > 0.0:
		# já ajoelhado reanimando: termina; levando tiro só larga se ainda está no começo (perto do fim, termina)
		if tiro and float(b.rev_t) < REVIVE_T * 0.55:
			return false
		return td > REV_PERIGO * (0.5 if tiro else 1.0)
	if tiro:
		return false                       # levando tiro: revida
	return _down_dist(b, me) < REV_VAI and td > REV_PERIGO * 2.0

## distância até o parceiro caído mais perto (bot, jogador ou jogador de verdade da equipe)
func _down_dist(b: Dictionary, me: Vector3) -> float:
	var bd := 1e9
	if int(b.team) == 0 and player and player.downed and not player.dead:
		bd = me.distance_to(player.global_position)
	if remote_ids.is_valid():
		for rid in remote_ids.call():
			var e: Dictionary = remote_player.call(rid)
			if not e.is_empty() and not e.dead and e.downed and _rteam(e) == int(b.team):
				bd = minf(bd, me.distance_to(e.pos))
	for o in list:
		if not is_same(o, b) and not o.dead and o.team == b.team and o.st == "down":
			bd = minf(bd, me.distance_to((o.n as Node3D).global_position))
	return bd

func _same(a, c) -> bool:
	if a == null or c == null:
		return false
	if a is String or c is String:
		return a is String and c is String
	return a == c

func _rp(t: String) -> Dictionary:
	return remote_player.call(t.substr(2)) if remote_player.is_valid() else {}

func _target_ok(t) -> bool:
	if t is String and t.begins_with("R:"):
		var e := _rp(t)
		return not e.is_empty() and not e.dead and int(e.air) == 0
	if t is String:
		return player != null and not player.dead and player.air == DZPlayer.Air.NONE
	return not t.dead and (t.st == "ground" or t.st == "walk" or t.st == "down")

func _tpos(t) -> Vector3:
	if t is String and t.begins_with("R:"):
		var e := _rp(t)
		return (e.pos as Vector3) + Vector3(0, 0.6 if e.downed else [1.25, 0.85, 0.3][clampi(int(e.stance), 0, 2)], 0)
	if t is String:
		return player.global_position + Vector3(0, 0.6 if player.downed else [1.25, 0.85, 0.3][player.stance], 0)
	return (t.n as Node3D).global_position + Vector3(0, 0.6 if t.st == "down" else 1.25, 0)

## inimigo mais perto que dá para ver (raio no mapa sem parede no meio)
## granada atordoante: cego por t segundos (soma com o que ainda falta)
func flash(b: Dictionary, t: float) -> void:
	b.blind = maxf(float(b.get("blind", 0.0)), t)
	b.tgt = null

## Em alerta (alguém do time caído) o bot olha em volta toda (sem o cone da frente) e confere os 3
## inimigos mais perto, não só o primeiro: com parceiro caído, matar quem está à vista vem antes de
## reanimar (só reanima quando não vê mais ninguém). Inimigo caído longe não é ameaça: aí fica para depois.
func _find_target(b: Dictionary):
	var n: Node3D = b.n
	var p := n.global_position
	var W: Dictionary = DZItems.WEAPONS[b.w]
	var alerta: bool = team_size > 1 and _down_teams.has(b.team)
	var reach: float = minf(float(W.range), 70.0) * (1.4 if b.angry > 0.0 or alerta else 1.0)
	# sem alerta só o mais perto conta (antes juntava todos, ordenava e via só o 1º); em alerta, até 3 tentativas
	var cands: Array = []          # [distância, alvo] (só em alerta)
	var best = null
	var bd := INF
	if player and not player.dead and player.air == DZPlayer.Air.NONE and not (team_size > 1 and b.team == 0):
		var d0 := p.distance_to(player.global_position)
		if d0 < reach and not (alerta and player.downed and d0 > 15.0):
			if alerta:
				cands.append([d0, "P"])
			elif d0 < bd:
				bd = d0
				best = "P"
	if remote_ids.is_valid():
		for rid in remote_ids.call():
			var e: Dictionary = remote_player.call(rid)
			if e.is_empty() or e.dead or int(e.air) != 0:
				continue
			if team_size > 1 and _rteam(e) == int(b.team):
				continue
			var dr := p.distance_to(e.pos)
			if dr < reach and not (alerta and e.downed and dr > 15.0):
				if alerta:
					cands.append([dr, "R:" + String(rid)])
				elif dr < bd:
					bd = dr
					best = "R:" + String(rid)
	var mt := team_size > 1
	var bt = b.team
	# os testes baratos primeiro (morto e a caixa do alcance tiram quase todos); mesma lista e mesma ordem
	for o: Dictionary in list:
		if o.dead or is_same(o, b):
			continue
		var ost: String = o.st
		if not (ost == "ground" or ost == "walk" or ost == "down"):
			continue
		if mt and o.team == bt:
			continue
		var q := (o.n as Node3D).global_position
		if absf(q.x - p.x) > reach or absf(q.z - p.z) > reach:
			continue
		var d := p.distance_to(q)
		if d < reach and not (alerta and ost == "down" and d > 15.0):
			if alerta:
				cands.append([d, o])
			elif d < bd:
				bd = d
				best = o
	var olho := p + Vector3(0, 1.5, 0)
	if not alerta:
		if best == null:
			return null
		var tpb := _tpos(best)
		# campo de visão: só nota quem está na frente (perto ou levando tiro, percebe em volta)
		if bd > 7.0 and float(b.angry) <= 0.0 and float(b.get("ouviu", 0.0)) <= 0.0:
			var fw := Vector2(sin(n.rotation.y), cos(n.rotation.y))
			var td := Vector2(tpb.x - p.x, tpb.z - p.z).normalized()
			if fw.dot(td) < 0.34:
				return null
		return best if _sees(olho, tpb) else null
	if cands.is_empty():
		return null
	cands.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	for k in mini(cands.size(), 3):
		var bk = cands[k][1]
		if _sees(olho, _tpos(bk)):
			return bk
	return null

## tiro de bot: é inimigo meu (marca no mapa e na bússola, tiros.gd)? Os da minha equipe (0) não marcam
func _inimigo_meu(b: Dictionary) -> bool:
	return not (team_size > 1 and int(b.team) == 0)

## ouviu tiro (gun.gd: o meu; match_net.gd: o dos outros jogadores): tiro sem silenciador perto faz o bot reparar em
## volta por uns segundos, sem o campo de visão (acha quem atirou mesmo estando de costas, se der para ver); com
## silenciador só bem perto. Só no aparelho que roda os bots; a equipe de quem atirou não liga
const OUVE := 70.0              # m: tiro sem silenciador (o alcance da procura de alvo)
const OUVE_SIL := 14.0          # m: tiro com silenciador
const OUVE_T := 4.0             # s reparando em volta
const OUVE_LONGE := 820.0       # m: tiro de bot mais longe que isso do jogador nem chega a ele (tiros.gd: MAX)
func ouvir_tiro(at: Vector3, sil: bool, quem: String) -> void:
	if puppet or frozen or not at.is_finite():
		return
	var r := OUVE_SIL if sil else OUVE
	var r2 := r * r
	var mt := team_size > 1
	for b: Dictionary in list:
		if b.dead or b.tgt != null:
			continue
		var bst: String = b.st
		if not (bst == "ground" or bst == "walk"):
			continue
		var q := (b.n as Node3D).global_position
		if absf(q.x - at.x) > r or absf(q.z - at.z) > r or q.distance_squared_to(at) > r2:
			continue
		if mt and _amigo(b, quem):
			continue
		b.ouviu = OUVE_T
		b.scan = minf(float(b.scan), randf_range(0.1, 0.35))      # procura já (cada um no seu tempo)

func _sees(a: Vector3, c: Vector3) -> bool:
	var h := _ray(a, c, 0xFFFFFFFF)
	return h.is_empty() or (h.position as Vector3).distance_to(c) < 0.25

## raio no mapa com uma consulta só, reaproveitada (criar uma por raio, centenas por quadro, pesava no celular);
## o jogador fica de fora (os bots não se enxergam através dele)
var _rq := PhysicsRayQueryParameters3D.new()
var _rq_me := RID()
var _rq_pl = null                          # jogador cujo RID está no exclude (o RID de um corpo nunca muda)
var _ss: PhysicsDirectSpaceState3D = null  # espaço da física, pego 1x por quadro no _tick
func _ray(a: Vector3, c: Vector3, mask: int) -> Dictionary:
	if player != _rq_pl:
		_rq_pl = player
		if player and _rq_me != player.get_rid():
			_rq_me = player.get_rid()
			_rq.exclude = [_rq_me]
	_rq.from = a
	_rq.to = c
	_rq.collision_mask = mask
	if _ss == null:
		_ss = get_world_3d().direct_space_state
	return _ss.intersect_ray(_rq)

## anda "step" (x, z) sem atravessar parede: raio na altura do joelho e do peito; encostou na parede,
## desliza ao longo dela; porta fechada no caminho, abre. Devolve o quanto andou (zero = bloqueado).
## sem_queda: não desce mais de 1 m de uma vez (seguindo o caminho por dentro do prédio, a beirada do vão da
## escada ou da sacada é parede: antes o bot "caía" para o andar de baixo na hora)
func _move(b: Dictionary, step: Vector2, sem_queda := false) -> Vector2:
	var L := step.length()
	if L < 1e-5:
		return Vector2.ZERO
	var n: Node3D = b.n
	var me := n.global_position
	var hit := _wall(me, Vector3(step.x, 0, step.y) / L, L + 0.35)
	if not hit.is_empty():
		var porta := -1
		if doors:
			porta = doors.door_of(hit)
			if porta >= 0 and not doors.is_open(porta):
				doors.open(porta, me)
				return Vector2.ZERO
		# parede (ou folha de porta aberta): desliza por ela; trancado de frente numa folha aberta, empurra a porta
		var nn := Vector2(hit.normal.x, hit.normal.z)
		if nn.length() < 0.1:
			return _empurra(porta, hit)
		nn = nn.normalized()
		var sl := step - nn * step.dot(nn)
		var sL := sl.length()
		if sL < L * 0.2:
			return _empurra(porta, hit)
		sl = sl / sL * L
		if not _wall(me, Vector3(sl.x, 0, sl.y) / L, L + 0.35).is_empty():
			return _empurra(porta, hit)
		step = sl
	var q := Vector2(me.x, me.z) + step
	# chão no novo ponto: de pouco acima do pé (degrau/rampa sobe; teto e andar de cima não contam)
	var top := Vector3(q.x, me.y + 0.6 + L, q.y)
	var g := _ray(top, top - Vector3(0, 60, 0), 1)
	if g.is_empty():
		return Vector2.ZERO
	var gy := (g.position as Vector3).y
	# chão embaixo do relevo não vale: o raio nasceu dentro da terra (encosta muito íngreme na frente) e achou o piso
	# de segurança lá embaixo. Em cima da terra: não anda; já embaixo dela (versão antiga): sobe para cima
	var th := _th(q.x, q.y)
	if not is_nan(th) and gy < th - 0.3:
		var th0 := _th(me.x, me.z)
		if is_nan(th0) or me.y > th0 - 0.3:
			return Vector2.ZERO
		gy = th
	if sem_queda and me.y - gy > 1.0:
		return Vector2.ZERO
	n.position = Vector3(q.x, gy, q.y)
	return step

## folha de porta ABERTA trancando o caminho de frente (antes o bot "abria" a porta já aberta para sempre e
## ficava parado): fecha a porta; se o caminho passa pelo vão, ele abre de novo e a folha vai para o outro lado.
## Só a folha (corpo "folhas_abertas"): a caixa da porta fechada ainda aparece no raio logo depois de abrir (ela
## some no fim do quadro); fechar aí fazia a porta abrir e fechar sem parar com o bot parado na frente.
func _empurra(porta: int, hit: Dictionary) -> Vector2:
	if porta >= 0 and doors and doors.is_open(porta):
		var co = hit.get("collider")
		if co is Node and String((co as Node).name) == "folhas_abertas":
			doors.close(porta)
	return Vector2.ZERO

## nada no meio (porta fechada não conta: o bot abre)
func _livre(me: Vector3, q: Vector3) -> bool:
	var v := Vector3(q.x - me.x, 0, q.z - me.z)
	var d := v.length()
	if d < 0.05:
		return true
	var h := _wall(me, v / d, d)
	return h.is_empty() or (doors != null and doors.door_of(h) >= 0)

const WALL_H := [0.55, 1.35]      # alturas dos raios de parede: joelho e peito (antes um Array novo a cada raio)
func _wall(me: Vector3, dir: Vector3, dist: float) -> Dictionary:
	for h in WALL_H:
		var a: Vector3 = me + Vector3(0, h, 0)
		var r := _ray(a, a + dir * dist, 1)
		if not r.is_empty() and absf((r.normal as Vector3).y) < 0.7:
			return r
	return {}

## preso: um ponto perto para um lado sem parede
func _free_spot(b: Dictionary, p: Vector2) -> Vector2:
	var me: Vector3 = (b.n as Node3D).global_position
	var a0 := randf() * TAU
	for k in 8:
		var a := a0 + k * TAU / 8.0
		var d := Vector3(sin(a), 0, cos(a))
		if _wall(me, d, 4.0).is_empty():
			return p + Vector2(d.x, d.z) * randf_range(5.0, 12.0)
	return p + Vector2(randf_range(-6, 6), randf_range(-6, 6))

## luta: vira para o alvo, anda um pouco de lado, atira em rajadas e recarrega
func _fight(b: Dictionary, dt: float) -> void:
	var n: Node3D = b.n
	var W: Dictionary = DZItems.WEAPONS[b.w]
	var me := n.global_position
	var tp := _tpos(b.tgt)
	var to := tp - (me + Vector3(0, 1.4, 0))
	var dist := to.length()
	if dist < 0.2:
		return
	b.aim = to.normalized()
	n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 9.0))
	# longe demais para a arma: chega mais perto; perto: anda de lado
	var mv := Vector3.ZERO
	var anim := "Idle"
	if dist > float(W.range) * 0.8:
		mv = Vector3(to.x, 0, to.z).normalized() * 1.1
		anim = "AimWalkF"
	else:
		b.strafe = float(b.strafe) - dt
		if absf(float(b.strafe)) < 0.05 or float(b.strafe) < -2.0:
			b.strafe = randf_range(0.8, 2.0) * (1.0 if randf() < 0.5 else -1.0)
		if absf(float(b.strafe)) > 0.4:
			var side := Vector3(to.z, 0, -to.x).normalized() * signf(float(b.strafe))
			mv = side * 0.95
			var lm := Vector3(cos(n.rotation.y), 0, -sin(n.rotation.y))
			anim = "AimWalkL" if side.dot(lm) > 0.0 else "AimWalkR"
	if mv != Vector3.ZERO:
		if _move(b, Vector2(mv.x, mv.z) * dt) == Vector2.ZERO:
			b.strafe = -float(b.strafe)          # parede do lado: vai para o outro
			anim = "Idle"
	_anim(b, anim)
	# arma
	if b.rl > 0.0:
		b.rl = float(b.rl) - dt
		if b.rl <= 0.0:
			b.mag = int(W.mag)
		return
	# só atira vendo o alvo agora (dos olhos e do cano): atrás de parede, casa ou morro não tem tiro
	b.vis_t = float(b.get("vis_t", 0.0)) - dt
	if float(b.vis_t) <= 0.0:
		b.vis_t = 0.12
		b.vis = _sees(me + Vector3(0, 1.5, 0), tp) and _sees(me + Vector3(0, 1.45, 0) + (b.aim as Vector3) * 0.75, tp)
	if not b.vis:
		b.lost = float(b.get("lost", 0.0)) + dt
		b.burst = 0
		if float(b.lost) > 1.2:
			b.tgt = null                         # perdeu de vista: volta a procurar
			b.lost = 0.0
		return
	if float(b.get("lost", 0.0)) > 0.0:
		b.lost = 0.0
		b.react = maxf(float(b.react), randf_range(0.25, 0.5) / float(b.skill))   # reapareceu: tempo para mirar de novo
	b.react = float(b.react) - dt
	b.cd = float(b.cd) - dt
	if b.react > 0.0 or b.cd > 0.0:
		return
	if b.burst <= 0:
		b.burst = randi_range(2, 5) if W.auto else 1
	_shoot(b, W, tp, dist)
	b.mag = int(b.mag) - 1
	b.burst = int(b.burst) - 1
	b.cd = float(W.rate) * randf_range(1.15, 1.6)
	if b.burst <= 0:
		b.cd = randf_range(0.45, 1.2) + (0.6 if W.kind == "sniper" else 0.0)
	if b.mag <= 0:
		b.rl = float(W.reload) * 1.2
		b.burst = 0

func _shoot(b: Dictionary, W: Dictionary, tp: Vector3, dist: float) -> void:
	var n: Node3D = b.n
	var mz: Vector3 = n.global_position + Vector3(0, 1.45, 0) + (b.aim as Vector3) * 0.75
	var wm = b.wm
	if wm != null and (wm as Node3D).visible:
		mz = (wm as Node3D).global_transform * Vector3(0, 0.03, -0.55)
	# chance de acertar: melhor perto, pior longe e com escopeta de longe
	var p: float = clampf(1.05 - dist / float(W.range), 0.05, 0.85) * float(b.skill)
	if b.tgt is String:
		p *= 0.33                              # contra jogador de verdade erram mais (dá tempo de reagir)
		var stn: int = player.stance if b.tgt == "P" else int(_rp(b.tgt).get("stance", 0))
		if stn == DZPlayer.Stance.PRONE:
			p *= 0.6
		elif stn == DZPlayer.Stance.CROUCH:
			p *= 0.8
	else:
		p *= 0.55                              # bot contra bot: lutas mais longas (não acaba tudo no começo)
	if W.kind == "shotgun" and dist > 18.0:
		p *= 0.3
	if on_shot.is_valid():
		on_shot.call(int(b.i))
	var hit := randf() < p
	var end := tp
	if not hit:
		end = tp + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.9), randf_range(-1, 1)).normalized() * randf_range(0.7, 2.5)
		end = mz + (end - mz).normalized() * (dist + 30.0)
	# som e traçante só perto de quem está jogando; de longe o eco e a marca do tiro (tiros.gd)
	if gun and player:
		var dp := mz.distance_to(player.global_position)
		if dp < OUVE_LONGE:
			gun.remote_shot_sound(mz, b.w, false, "b%d" % int(b.i), _inimigo_meu(b))
		if dp < 420.0:
			# tiro em você: traçante sempre, saindo do cano do atirador (dá para ver de onde vem)
			if b.tgt is String and b.tgt == "P":
				gun._tracer(mz, end, true)
			elif dp < 220.0 and randf() < 0.6:
				gun._tracer(mz, end)
			# bala passando pela janela perto do jogador: quebra o vidro
			if dp < 120.0 and gun.glass:
				var sd := end - mz
				gun.glass.shoot(mz, sd.normalized(), minf(sd.length(), dist + 1.0))
	# alvo dentro de um veículo: a bala que bate na lataria faz o "tchang" do metal e quem está dentro vê de onde vem
	if b.tgt is String:
		_bala_lataria(String(b.tgt), mz, end, dist)
	# escudo de campo no caminho: a bala para no aço (e marca / arranca pedaço)
	if shields and not shields.list.is_empty():
		var sq := PhysicsRayQueryParameters3D.create(mz, end)
		var sh := get_world_3d().direct_space_state.intersect_ray(sq)
		if shields.is_hit(sh):
			shields.shot(sh, (end - mz).normalized(), float(W.dmg) * (2.2 if W.kind == "shotgun" else 1.0))
			return
	# cacto no caminho (Deserto): quebra e a bala segue (quem roda os bots avisa os outros aparelhos)
	if cactos != null:
		var cv := end - mz
		var cl := cv.length()
		if cl > 0.05:
			cactos.shoot(mz, cv / cl, minf(cl, dist + 1.0))
	if not hit:
		return
	var head := randf() < 0.14
	var dmg: float = float(W.dmg) * (1.8 if head else 1.0)
	if W.kind == "shotgun":
		dmg *= 2.2
	if b.tgt is String and String(b.tgt).begins_with("R:"):
		if on_hit_remote.is_valid():
			on_hit_remote.call(String(b.tgt).substr(2), dmg * 0.85, head, String(b.name) + "|" + String(b.w), mz)
	elif b.tgt is String:
		player.set("killer", String(b.name) + "|" + String(b.w))
		player.set("bot_ms", Time.get_ticks_msec())     # (online: bot que acaba comigo não dá abate a jogador)
		player.mark_hit(mz)
		player.hurt(dmg * 0.85, head)
	else:
		var t: Dictionary = b.tgt
		t.angry = 6.0
		if t.tgt == null and t.w != "":
			t.tgt = b
			t.react = randf_range(0.3, 0.8)
		damage(t, dmg, head, b)

## BALA NA LATARIA (0.99.251): o jogador alvo (eu ou um parceiro de verdade) está num veículo e a bala do bot bate
## nele: o "tchang" do metal e a faísca (gun.veh_impact), a marca de onde vem o tiro para quem está dentro (eu: aqui;
## parceiro: o aviso vai pelo estado, match_net "vt"). Só o efeito: tiro de bot continua sem tirar vida do veículo
func _bala_lataria(t: String, mz: Vector3, end: Vector3, dist: float) -> void:
	var v = null
	if t == "P":
		v = player.get("veh") if player else null
	elif t.begins_with("R:"):
		var e := _rp(t)
		var vi := int(e.get("vh", -1))
		var V = get_parent().get("vehicles") if get_parent() else null
		if V != null and vi >= 0 and vi < (V.list as Array).size():
			v = V.list[vi]
	if v == null or not is_instance_valid(v) or bool(v.get("dead")):
		return
	var sd := end - mz
	var sl := sd.length()
	if sl < 0.05:
		return
	var q := PhysicsRayQueryParameters3D.create(mz, mz + sd / sl * minf(sl, dist + 4.0))
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h.collider != v:
		return
	if gun and gun.has_method("veh_impact"):
		gun.veh_impact(v, h.position, h.normal)
	if t == "P":
		player.mark_hit(mz)
	elif on_veh_hit.is_valid():
		on_veh_hit.call(v, h.position, mz)

## braços na arma (hold.gd): pula o recálculo quando a animação do boneco não mexeu neste quadro
static var dbg_step := 0     # testes: força o passo da animação de todos os bots (0 = normal)
func _hold_skip(b: Dictionary, on: bool) -> void:
	var h = b.get("hold")
	if h != null:
		h.skip = on

const FINGERS_D := 30.0      # até essa distância os dedos fecham na arma (longe não aparecem)

## braços na arma e arma na mão (só perto da câmera)
func _hold(b: Dictionary, dt: float, dc: float, aiming: bool) -> void:
	# arma na mão até NEAR; na luneta, até onde o zoom deixa o boneco do tamanho que teria a NEAR (só os que estão na tela)
	var show: bool = b.w != "" and (dc < NEAR or (_zoom > 1.01 and dc < NEAR * _zoom and dc < 1e8 and _cam != null
		and _cam.is_position_in_frustum((b.n as Node3D).global_position)))
	var wm = b.wm
	if not show:
		if wm != null:
			(wm as Node3D).visible = false
		if b.hold != null:
			(b.hold as Node).set("amount", 0.0)
		return
	var n: Node3D = b.n
	# esqueleto guardado (procurar nos filhos do modelo a cada quadro pesava)
	var sk = b.get("skel")
	if sk == null or not is_instance_valid(sk) or not (sk as Node).is_inside_tree():
		sk = DZAnim.find_skeleton(n)
		b.skel = sk
	if sk == null:
		return
	if b.hold == null:
		var h = HOLD.new()
		sk.add_child(h)
		# antes da mochila: ela lê o tronco já virado para a mira
		var mo = sk.get_node_or_null("Mochila")
		if mo:
			sk.move_child(h, mo.get_index())
		b.hold = h
	if wm == null or String((wm as Node).get_meta("id", "")) != String(b.w):
		if wm == null:
			wm = Node3D.new()
			add_child(wm)
			var mi := MeshInstance3D.new()
			mi.name = "M"
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(wm as Node3D).add_child(mi)
			b.wm = wm
		var W0: Dictionary = DZItems.WEAPONS[b.w]
		var mi2: MeshInstance3D = (wm as Node).get_node("M")
		mi2.mesh = DZModels.weapon(b.w)
		mi2.position = -_pt(W0.G)
		(wm as Node).set_meta("id", b.w)
	(wm as Node3D).visible = true
	var W: Dictionary = DZItems.WEAPONS[b.w]
	var sh := _bw(sk, "RightArm")
	var up := Vector3.UP
	var fwd := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
	var low := (fwd * cos(0.65) - up * sin(0.65)).normalized()
	if String(DZItems.WEAPONS[b.w].kind) != "pistol":
		# arma longa baixa cruzando o corpo, como a do jogador (gun.gd)
		low = (fwd.rotated(up, HOLD.LOW_YAW) * cos(0.65) - up * sin(0.65)).normalized()
	var av: Vector3 = b.aim
	if av.length() < 0.01 or not av.is_finite():
		av = low
	# a arma sobe e desce com a mira, mas o lado vem do corpo (que vira para o alvo): com o corpo ainda virando, a arma
	# não vai para o lado e os braços não cruzam o peito (como os outros jogadores, remote_arms.gd)
	var apt := clampf(asin(clampf(av.normalized().y, -1.0, 1.0)), -1.0, 1.45)
	av = (fwd * cos(apt) + up * sin(apt)).normalized()
	var dir: Vector3 = low.slerp(av.normalized(), 1.0 if aiming else 0.0).normalized()
	if not dir.is_finite() or absf(dir.y) > 0.98:
		dir = low
	var right := dir.cross(up).normalized()
	var wup := right.cross(dir).normalized()
	var Bm := Basis(right, wup, -dir)
	var G := _pt(W.G)
	var stock: float = clampf(DZModels.weapon(b.w).get_aabb().end.z - G.z, 0.12, 0.45)
	var grip: Vector3
	var pistol: bool = W.kind == "pistol"
	var p1_pole := Vector3.ZERO
	var aw := 1.0 if aiming else 0.0
	if pistol:
		# pistola como a do jogador (hold.gd, pistol_one): baixa, numa mão só, na mão que balança com o passo; mirando,
		# com as duas mãos (a esquerda abraça a direita)
		aw = move_toward(float(b.get("aw", 0.0)), aw, dt * (6.0 if aiming else 2.5))
		b["aw"] = aw
		var P := HOLD.pistol_one(sk, fwd, av.normalized(), aw)
		Bm = P.b
		grip = P.o
		dir = P.dir
		right = Bm.x
		wup = Bm.y
		p1_pole = P.pole
	else:
		var pocket := HOLD.twisted(sk, sh, HOLD.TWIST * float(b.hold.amount)) - right * 0.06 - wup * 0.04
		grip = pocket + dir * (stock + HOLD.BUTT_FWD) - up * (0.0 if aiming else HOLD.LOW_DROP)
		# corpo largo: mão e pulso na frente da roupa (como o jogador, gun.gd)
		var cl: Array = HOLD.body_clear(sk, String(n.get_meta("ch", "m")), HOLD.TWIST * float(b.hold.amount),
			[grip, Transform3D(Bm, grip) * HOLD.RH_AT], [3.5, 3.0])
		grip += (cl[1] as Vector3) * float(cl[0])
	(wm as Node3D).global_transform = Transform3D(Bm, grip)
	var h = b.hold
	h.rh = (wm as Node3D).global_transform * HOLD.RH_AT
	h.rdir = Bm * Vector3(-0.15, -0.45, -0.88).normalized()
	h.racross = Bm * Vector3(0.0, -0.95, 0.3).normalized()
	h.rpole = p1_pole if pistol else right * 0.7 - up
	h.lslide = 0.0
	if W.F != null:
		h.lh = (wm as Node3D).global_transform * (_pt(W.F) - G + Vector3(-0.025, -0.05, 0.045))
		h.ldir = Bm * Vector3(0.55, 0.55, -0.6).normalized()
		h.lacross = Bm * Vector3(0.0, 0.0, 1.0)
		if not W.has("GA"):
			# sem a forma do guarda-mão: escorrega para trás pela arma se o braço não alcança (como o jogador)
			h.lslide_ax = Bm * Vector3(0.0, 0.0, -1.0)
			h.lslide = maxf(0.0, (float(W.F[0]) - float(W.G[0])) / 100.0 - 0.16)
	else:
		h.lh = (wm as Node3D).global_transform * Vector3(-0.05, -0.015, 0.06)
		h.ldir = Bm * Vector3(0.45, -0.6, -0.65).normalized()
		h.lacross = Bm * Vector3(0.0, -0.9, 0.4).normalized()
	h.lpole = -right * 0.5 - up
	# mesma pegada de verdade do jogador (armas com o formato do punho em items.gd); longe, dedos com a curva fixa
	h.contact = dc < 9.0
	var pl: float = HOLD.pistol_left(aw) if pistol else 1.0
	if W.has("GA"):
		h.weapon_grip((wm as Node3D).global_transform, W, pl > 0.001)
	h.right_on = true
	h.left_on = pl > 0.001
	h.lweight = pl
	h.wrist_line = pl if pistol else 0.0     # pistola levantada: pulso reto (hold.gd)
	h.pitch = HOLD.aim_pitch(dir.y, aw)
	h.side = right
	h.twist = HOLD.TWIST if not pistol else 0.0
	h.fingers = dc < FINGERS_D
	h.amount = move_toward(float(h.amount), 1.0, dt * 6.0)

static func _pt(v) -> Vector3:
	if v == null:
		return Vector3.ZERO
	return Vector3(0, float(v[1]) / 100.0, -float(v[0]) / 100.0)

func _bw(sk: Skeleton3D, nm: String) -> Vector3:
	var i := sk.find_bone(nm)
	return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else sk.global_position + Vector3(0, 1.4, 0)

## para onde ir: perto de onde pousou no começo; quando a zona vai fechar, um lugar dentro da próxima zona
## Parceiro (time 0) tem caminho próprio: não fica colado no jogador. Explora a região em volta dele,
## segue a zona e caça inimigo na reta final como qualquer bot; só volta para perto quando passa de
## COLEIRA metros do jogador (e mesmo assim para um ponto em volta dele, não grudado).
const COLEIRA := 100.0
func _longe(b: Dictionary, p: Vector2) -> bool:
	if b.team != 0 or arena or player == null or player.dead or player.air != DZPlayer.Air.NONE:
		return false
	return p.distance_to(Vector2(player.global_position.x, player.global_position.z)) > COLEIRA

func _next_spot(b: Dictionary, p: Vector2) -> Vector2:
	if b.team == 0 and not arena and player and not player.dead and player.air == DZPlayer.Air.NONE:
		var pp := Vector2(player.global_position.x, player.global_position.z)
		# a "casa" do parceiro vai acompanhando a região do jogador aos poucos
		b.home = (b.home as Vector2).lerp(pp, 0.5)
		if p.distance_to(pp) > COLEIRA:
			b.home = pp
			var a := randf() * TAU
			var tv := pp + Vector2(cos(a), sin(a)) * randf_range(15.0, 35.0)
			if tv.distance_to(p) > 250.0:
				tv = p + (tv - p).normalized() * 250.0
			for tries in 6:
				if DZSteps.terra(tv.x, tv.y):
					break
				tv = pp + (tv - pp) * 0.5
			return tv
	# Contra Squad: arena pequena, todo mundo vai atrás do inimigo mais perto (em passos curtos)
	if arena:
		if _csn == 2:
			b.perna = 0.0
			return _csn_rumo(b, p)       # mapa próprio: perto do inimigo, e o caminho da malha contorna as paredes
		var e0 := _nearest_enemy(b, p)
		if e0 != Vector2.INF:
			var tg := p + (e0 - p).limit_length(18.0) + Vector2(randf_range(-4, 4), randf_range(-4, 4))
			if zone and Vector2(tg.x - zone.center.x, tg.y - zone.center.y).length() > zone.radius * 0.85:
				tg = zone.center + (tg - zone.center).normalized() * zone.radius * 0.7
			return tg
	# reta final: vai atrás do inimigo mais perto (a partida não fica parada)
	if b.w != "" and zone and (zone.phase >= 3 or alive <= 6):
		var e := _nearest_enemy(b, p)
		if e != Vector2.INF:
			return p + (e - p).limit_length(60.0)
	var tgt := (b.home as Vector2) + Vector2(randf_range(-80, 80), randf_range(-80, 80))
	if zone and zone.t > zone.START - 40.0:
		var c: Vector2 = zone.next_center()
		var r: float = zone.next_radius()
		if p.distance_to(c) > r * 0.75:
			var a := randf() * TAU
			tgt = c + Vector2(cos(a), sin(a)) * r * sqrt(randf()) * 0.6
			# não precisa atravessar tudo de uma vez: vai em etapas de até 250 m
			if tgt.distance_to(p) > 250.0:
				tgt = p + (tgt - p).normalized() * 250.0
		else:
			tgt = p + Vector2(randf_range(-60, 60), randf_range(-60, 60))
			if tgt.distance_to(c) > r * 0.75:
				tgt = c + (tgt - c).normalized() * r * 0.6
	for tries in 6:
		if DZSteps.terra(tgt.x, tgt.y):
			break
		tgt = p + (tgt - p) * 0.5
	return tgt

func _nearest_enemy(b: Dictionary, p: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := 1e9
	if player and not player.dead and player.air == DZPlayer.Air.NONE and not (team_size > 1 and b.team == 0):
		best = Vector2(player.global_position.x, player.global_position.z)
		bd = p.distance_to(best)
		_ne_y = player.global_position.y
	if remote_ids.is_valid():
		for rid in remote_ids.call():
			var e: Dictionary = remote_player.call(rid)
			if e.is_empty() or e.dead or int(e.air) != 0 or _rteam(e) == int(b.team):
				continue
			var rq := Vector2((e.pos as Vector3).x, (e.pos as Vector3).z)
			if p.distance_to(rq) < bd:
				bd = p.distance_to(rq)
				best = rq
				_ne_y = (e.pos as Vector3).y
	for o in list:
		if is_same(o, b) or o.dead or o.st != "ground":
			continue
		if team_size > 1 and o.team == b.team:
			continue
		var q := Vector2((o.n as Node3D).global_position.x, (o.n as Node3D).global_position.z)
		var d := p.distance_to(q)
		if d < bd:
			bd = d
			best = q
			_ne_y = (o.n as Node3D).global_position.y
	return best

# ---------------- caído e reanimar ----------------
## quantos do time estão de pé (sem contar "except"); o jogador conta no time 0
func _standing(team: int, except) -> int:
	var n := 0
	for o in list:
		if not is_same(o, except) and not o.dead and o.team == team and o.st != "down":
			n += 1
	# o jogador conta de pé também caído com adrenalina (ainda levanta sozinho e reanima os outros)
	if team == 0 and player and not player.dead and (not player.downed or player.adren_ok()) and not (except is String):
		n += 1
	if remote_ids.is_valid():
		for rid in remote_ids.call():
			var e: Dictionary = remote_player.call(rid)
			if e.is_empty() or _rteam(e) != team:
				continue
			# sem sinal há pouco (até 45 s): ainda está na partida, conta de pé (a internet dele travando não derruba
			# a equipe toda)
			var sumiu: bool = bool(e.get("sumiu", false)) and Time.get_ticks_msec() - int(e.get("last", 0)) < 45000
			if (not e.dead or sumiu) and (not e.downed or bool(e.get("dna", false))):
				n += 1
	return n

## time de um jogador de verdade (do ponto de vista deste aparelho): 0 = parceiro, 1 = inimigo (Contra Squad online)
static func _rteam(e: Dictionary) -> int:
	return int(e.get("team", 0))

## parceiros bots do jogador de pé (para o jogador poder cair em vez de morrer)
func standing_mates() -> int:
	return _standing(0, "P") if team_size > 1 else 0

func _knock(b: Dictionary, by) -> void:
	if on_feed.is_valid():
		on_feed.call(by, b, true)
	b.st = "down"
	b.dhp = 100.0
	b.knocker = by
	b.tgt = null
	b.rev_t = 0.0
	b.rev_p = 0.0
	if b.chute:
		(b.chute as Node3D).call("collapse")
	var n: Node3D = b.n
	n.position.y = _chao_aqui(n.position)
	_hold(b, 0.0, 1e9, false)
	if b.ap:
		(b.ap as AnimationPlayer).active = true
	b.anim = ""
	_anim(b, "GoDown")
	b.wait = 0.8
	if b.tag != null:
		(b.tag as Label3D).modulate = Color(1.0, 0.35, 0.3)
	_wipe_check(int(b.team))

## time inteiro caído: ninguém para reanimar, os caídos morrem
func _wipe_check(team: int) -> void:
	if puppet and team != 0:
		return
	if team_size <= 1 or team < 0 or _standing(team, null) > 0:
		return
	for o in list:
		if not o.dead and o.team == team and o.st == "down":
			_die(o, o.knocker)
	if team == 0 and player and player.downed and not player.adren_ok():
		player.die_down()                  # o abate é de quem derrubou o jogador

## caído: sangra, se arrasta até o parceiro mais perto
func _down_tick(b: Dictionary, dt: float, dc: float) -> void:
	var n: Node3D = b.n
	if zone and zone.outside(n.global_position):
		b.dhp = float(b.dhp) - zone.dps() * dt
	if float(b.rev_p) <= 0.0:
		b.dhp = float(b.dhp) - dt * 100.0 / 32.0
	if b.dhp <= 0.0:
		_die(b, b.knocker)
		_wipe_check(int(b.team))
		return
	b.wait = float(b.wait) - dt
	if b.wait > 0.0:
		return
	var p := Vector2(n.position.x, n.position.z)
	var mate := _nearest_mate(b, n.global_position)
	# se arrasta até o parceiro de pé mais perto, só no mesmo andar (de outro andar ele é que vem pela escada)
	if float(b.rev_p) <= 0.0 and mate != Vector3.INF and p.distance_to(Vector2(mate.x, mate.z)) > 2.5 and absf(mate.y - n.global_position.y) < REV_ANDAR:
		var d := (Vector2(mate.x, mate.z) - p).normalized()
		_move(b, d * 0.6 * dt, true)          # se arrasta sem atravessar parede (nem cair da beirada)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), minf(1.0, dt * 3.0))
		_anim(b, "DownCrawl")
	else:
		_anim(b, "DownIdle")

func _nearest_mate(b: Dictionary, me: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := 1e9
	for o in list:
		if is_same(o, b) or o.dead or o.team != b.team or o.st == "down" or o.st == "plane":
			continue
		var q: Vector3 = (o.n as Node3D).global_position
		var d := me.distance_to(q)
		if d < bd:
			bd = d
			best = q
	if b.team == 0 and player and not player.dead and not player.downed:
		var pq: Vector3 = player.global_position
		if me.distance_to(pq) < bd:
			best = pq
	return best

## parceiro caído: vai até ele e reanima (6 s ajoelhado). true = está cuidando disso.
## O caído é escolhido pela distância de verdade (com a altura): antes era só no x/z e, com o caído num andar
## de cima, o bot ficava embaixo dele no térreo e "reanimava" pelo teto. Agora só reanima colado e na mesma
## altura; em outro andar (ou travado numa parede no caminho) vai pelo caminho da malha (bot_nav.gd): portas e
## escadas. Sem caminho (telhado sem escada) ele desiste daquele caído por um tempo e segue a vida.
const REV_LONGE := 150.0     # até essa distância o bot vai reanimar (o parceiro tem vida própria, longe de você)
const REV_ANDAR := 1.2       # diferença de altura que já é outro andar
func _revive_tick(b: Dictionary, dt: float) -> bool:
	if team_size <= 1 or not _down_teams.has(b.team):
		if float(b.rev_t) > 0.0:
			_stop_revive(b)
		b.erase("nv")
		return false
	var n: Node3D = b.n
	var me := n.global_position
	var p := Vector2(me.x, me.z)
	var who = null
	var key := ""
	var wpos := Vector3.ZERO
	var bd := REV_LONGE
	var agora := Time.get_ticks_msec()
	var desiste: Dictionary = b.get("rv_x", {})
	if b.team == 0 and player and player.downed and not player.dead and int(desiste.get("P", 0)) < agora:
		var pq: Vector3 = player.global_position
		if me.distance_to(pq) < bd:
			bd = me.distance_to(pq)
			who = "P"
			key = "P"
			wpos = pq
	if remote_ids.is_valid():
		for rid in remote_ids.call():
			var e: Dictionary = remote_player.call(rid)
			if e.is_empty() or e.dead or not e.downed or _rteam(e) != int(b.team):
				continue
			var kr := "R:" + String(rid)
			if int(desiste.get(kr, 0)) >= agora:
				continue
			var rq: Vector3 = e.pos
			if me.distance_to(rq) < bd:
				bd = me.distance_to(rq)
				who = kr
				key = kr
				wpos = rq
	for o in list:
		if is_same(o, b) or o.dead or o.team != b.team or o.st != "down":
			continue
		var kb := "b%d" % int(o.i)
		if int(desiste.get(kb, 0)) >= agora:
			continue
		var q: Vector3 = (o.n as Node3D).global_position
		if me.distance_to(q) < bd:
			bd = me.distance_to(q)
			who = o
			key = kb
			wpos = q
	if who == null:
		_stop_revive(b)
		b.erase("nv")
		return false
	var dy := wpos.y - me.y
	var d2 := p.distance_to(Vector2(wpos.x, wpos.z))
	if d2 > 1.3 or absf(dy) >= REV_ANDAR:
		_stop_revive(b)
		# outro andar (ou travado na parede indo em linha reta): caminho pela malha, já perto do prédio
		# (mapa próprio do Contra Squad: a malha do mapa inteiro já está pronta; vai sempre pelo caminho dela)
		var perto := _csn == 2 or (absf(wpos.x - me.x) < 19.0 and absf(wpos.z - me.z) < 19.0)
		if perto and (_csn == 2 or absf(dy) >= REV_ANDAR or b.has("nv") or float(b.get("rv_preso", 0.0)) > 0.8):
			var st := _nav_anda(b, key, wpos, dt)
			if st > 0:
				return true
			if st < 0:
				# não tem como chegar lá (telhado sem escada, por exemplo): desiste desse caído por 12 s
				desiste[key] = agora + 12000
				b.rv_x = desiste
				b.erase("nv")
				b.rv_preso = 0.0
				return false
			# malha ainda sendo montada (frações de segundo): espera virado para lá
			if d2 < 6.0:
				var tw := Vector2(wpos.x, wpos.z) - p
				n.rotation.y = lerp_angle(n.rotation.y, atan2(tw.x, tw.y), minf(1.0, dt * 6.0))
				_anim(b, "Idle")
				return true
		var d := (Vector2(wpos.x, wpos.z) - p).normalized()
		var sp := 5.5 if d2 > 6.0 else 1.6
		# vai até o caído sem atravessar parede; parede no caminho: contorna por um lado livre
		var mvd := _move(b, d * sp * dt)
		if mvd == Vector2.ZERO:
			b.rv_preso = float(b.get("rv_preso", 0.0)) + dt
			if float(b.get("rv_side", 0.0)) == 0.0:
				b.rv_side = 1.0 if randf() < 0.5 else -1.0
			var sd := Vector2(-d.y, d.x) * float(b.rv_side)
			mvd = _move(b, sd * sp * dt)
			if mvd == Vector2.ZERO:
				b.rv_side = -float(b.rv_side)     # desse lado também tem parede: tenta o outro
				_anim(b, "Idle")
				return true
		else:
			b.rv_preso = maxf(0.0, float(b.get("rv_preso", 0.0)) - dt * 0.5)
		d = mvd.normalized()
		n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), minf(1.0, dt * 8.0))
		_anim(b, "Run" if sp > 3.0 else "Walk")
		if b.ap:
			(b.ap as AnimationPlayer).speed_scale = sp / (6.2 if sp > 3.0 else 1.6)
		return true
	b.erase("nv")
	b.rv_preso = 0.0
	# ajoelhado reanimando
	var to := Vector2(wpos.x, wpos.z) - p
	n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.y), minf(1.0, dt * 8.0))
	_anim(b, "Revive")
	if b.ap:
		(b.ap as AnimationPlayer).speed_scale = 1.0
	b.rev_t = float(b.rev_t) + dt
	b["rev_who"] = who
	var k := clampf(float(b.rev_t) / REVIVE_T, 0.0, 1.0)
	if who is String and String(who).begins_with("R:"):
		if on_revive_remote.is_valid():
			on_revive_remote.call(String(who).substr(2), k)
	elif who is String:
		player.revive_p = maxf(k, 0.001)
	else:
		who.rev_p = maxf(k, 0.001)
	if k >= 1.0:
		b.rev_t = 0.0
		if who is String and String(who).begins_with("R:"):
			pass
		elif who is String:
			player.revive_up()
		else:
			revive(who)
		b.erase("rev_who")
	return true

## caminho da malha (bot_nav.gd) até "wpos": 1 = andando por ele, 0 = malha sendo montada, -1 = não chega
var nav: Node = null
func _nav_anda(b: Dictionary, key: String, wpos: Vector3, dt: float) -> int:
	var n: Node3D = b.n
	var me := n.global_position
	var nv: Dictionary = b.get("nv", {})
	if nv.is_empty() or String(nv.k) != key or (nv.alvo as Vector3).distance_to(wpos) > 1.5:
		if nav == null or not is_instance_valid(nav):
			nav = BOT_NAV.new()
			nav.name = "BotNav"
			add_child(nav)
		var a: Dictionary = _csn_a if _csn == 2 else nav.call("area", wpos, me)    # mapa próprio: a malha do mapa inteiro
		if a.is_empty() or String(a.st) == "falhou":
			return -1
		if String(a.st) != "pronta":
			return 0
		var path: PackedVector3Array = nav.call("caminho", a, me, wpos)
		if path.is_empty():
			return 0                       # a malha entra no mapa de navegação no próximo quadro
		if not _livre(me, path[0]):
			# o começo do caminho ficou do outro lado da parede: colado nela, o bot fica fora da malha e o ponto
			# da malha mais perto pode ser o de dentro da casa. Começa de um ponto livre ao lado dele.
			var ini := _nav_inicio(a, me, CSN_INICIO if _csn == 2 else 99)
			if ini == Vector3.INF:
				return -1
			path = nav.call("caminho", a, ini, wpos)
			if path.is_empty():
				return 0
			var pp := PackedVector3Array([ini])
			pp.append_array(path)
			path = pp
		if path[path.size() - 1].distance_to(wpos) > 1.0:
			return -1                      # o caminho não chega no caído
		var tent := int(nv.get("tent", 0)) if not nv.is_empty() and String(nv.k) == key else 0
		nv = {"k": key, "alvo": wpos, "p": path, "i": 1, "t": 0.0, "d": 1e9, "tent": tent}
		b.nv = nv
	var path: PackedVector3Array = nv.p
	var i := int(nv.i)
	while i < path.size():
		var w0: Vector3 = path[i]
		if Vector2(w0.x - me.x, w0.z - me.z).length() < 0.15 and absf(w0.y - me.y) < 1.4:
			i += 1
			nv.d = 1e9
		else:
			break
	nv.i = i
	if i >= path.size():
		# fim do caminho, do lado do caído: chega o resto em linha reta (o reanimar começa quando colar)
		var tw := Vector2(wpos.x - me.x, wpos.z - me.z)
		if tw.length() > 0.05:
			_move(b, tw.normalized() * minf(1.6 * dt, tw.length()), true)
			n.rotation.y = lerp_angle(n.rotation.y, atan2(tw.x, tw.y), minf(1.0, dt * 8.0))
		_anim(b, "Walk")
		return 1
	var w: Vector3 = path[i]
	var to := Vector2(w.x - me.x, w.z - me.z)
	var dd := to.length()
	var sp := 5.5 if me.distance_to(wpos) > 4.0 else 1.6
	# não passa do ponto (na quina do vão da escada, passar do ponto é cair para o andar de baixo)
	var mvd := _move(b, to / maxf(dd, 0.001) * minf(sp * dt, dd), true)
	if mvd == Vector2.ZERO and i > 0:
		# saiu da reta do caminho (escorregou na parede, cortou a quina do batente ou a ponta da mureta do
		# meio da escada): volta para a reta entre o ponto anterior e este, um pouco à frente
		var a0: Vector3 = path[i - 1]
		var sg := Vector2(w.x - a0.x, w.z - a0.z)
		var sl := sg.length()
		if sl > 0.05:
			var u := sg / sl
			var tt := clampf(Vector2(me.x - a0.x, me.z - a0.z).dot(u), 0.0, sl)
			var tv := Vector2(a0.x, a0.z) + u * minf(sl, tt + 0.25) - Vector2(me.x, me.z)
			var tl := tv.length()
			if tl > 0.03:
				mvd = _move(b, tv / tl * minf(sp * dt, tl), true)
	if mvd == Vector2.ZERO and dd < 0.8 and absf(w.y - me.y) < 1.0 and i < path.size() - 1:
		nv.i = i + 1                       # quina: a parede não deixa encostar no ponto, já vale
		nv.d = 1e9
	if dd < float(nv.d) - 0.05:
		nv.d = dd
		nv.t = 0.0
	else:
		nv.t = float(nv.t) + dt
	if float(nv.t) > 1.6:
		# travou (porta, quina, outro boneco): faz o caminho de novo de onde está; 4 vezes = não chega
		nv.tent = int(nv.tent) + 1
		nv.t = 0.0
		if int(nv.tent) > 4:
			b.erase("nv")
			return -1
		nv.alvo = Vector3(1e9, 1e9, 1e9)
	if mvd != Vector2.ZERO:
		var d := mvd.normalized()
		n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), minf(1.0, dt * 10.0))
		_anim(b, "Run" if sp > 3.0 else "Walk")
		if b.ap:
			(b.ap as AnimationPlayer).speed_scale = sp / (6.2 if sp > 3.0 else 1.6)
	else:
		_anim(b, "Idle")
	return 1

## ponto da malha bem ao lado do bot, sem parede no meio (de 0,5 a 1,3 m, em 12 direções)
## (maxq: no máximo tantas perguntas à malha; na do mapa inteiro cada uma custa ~0,2 ms)
func _nav_inicio(a: Dictionary, me: Vector3, maxq := 99) -> Vector3:
	for r in [0.5, 0.9, 1.3]:
		for k in 12:
			var ang := TAU * float(k) / 12.0
			var d := Vector3(cos(ang), 0, sin(ang))
			if not _wall(me, d, float(r) + 0.3).is_empty():
				continue
			maxq -= 1
			if maxq < 0:
				return Vector3.INF
			var s: Vector3 = me + d * float(r)
			var c: Vector3 = nav.call("perto", a, s)
			if c == Vector3.INF:
				return Vector3.INF
			if Vector2(c.x - s.x, c.z - s.z).length() < 0.3 and absf(c.y - me.y) < 0.8:
				return c
	return Vector3.INF

# ---------------- mapa próprio do Contra Squad: caminho pela malha do mapa inteiro ----------------
## No mapa próprio (fechado, cheio de prédios e muros) a linha reta encalhava os bots nas paredes. A malha do mapa
## inteiro vem pronta (tools/cs1_nav.gd grava res://map_cs1/nav.res), é carregada uma vez na hora da compra e o bot
## segue o caminho dela até o alvo: contorna prédios, muros e contêineres, entra pela porta (o _move abre) e sobe
## escada. Sem o arquivo, nas Arenas da Ilha, no BR e na Ilha fica tudo como sempre: o código daqui só roda com
## _csn == 2, que só acontece com arena e cs1.
const PERFIL = preload("res://scripts/mapa_perfil.gd")
const CSN_ARQ := "res://map_cs1/nav.res"
const CSN_POR_QUADRO := 1        # caminhos pedidos por quadro, somando todos os bots (quem passar espera o próximo):
                                 # no mapa inteiro um caminho longo custa ~0,5 ms
const CSN_MARGEM := 3.0          # m: o alvo fica pelo menos isso para dentro da borda da área jogável
const CSN_INICIO := 4            # pontos da malha perguntados para achar o começo livre do caminho (_nav_inicio)
const CSN_REFAZ_MIN := 1.2       # s até refazer o caminho (sorteado entre os dois: os bots não pedem no mesmo quadro)
const CSN_REFAZ_MAX := 2.0
const CSN_CANTO := 0.25          # m: perto assim do canto do caminho, já mira no próximo
const CSN_PRESO := 1.0           # s sem chegar mais perto do canto = travou: refaz o caminho de onde está
const CSN_PERNA := 18.0          # m andados no caminho: para e escolhe o rumo de novo (o mesmo passo do andar antigo)
const CSN_SEGUE := 10.0          # m: o inimigo saiu de perto do alvo mais que isso, o alvo vai junto (sem parar)
var _csn := 0                    # 0 = não olhou · 3 = malha entrando no mapa de navegação · 2 = pronta · -1 = sem malha
var _csn_map := RID()
var _csn_reg := RID()
var _csn_v0 := Vector3.ZERO      # um vértice da malha: confere quando ela já entrou no mapa de navegação
var _csn_a := {}                 # a malha no formato de área do bot_nav.gd (caminho, perto): o _nav_anda usa direto
var _csn_qf := -1                # quadro da conta de caminhos pedidos
var _csn_qn := 0
var _ne_y := 0.0                 # altura do inimigo mais perto (o _nearest_enemy devolve só x/z)
## números para os testes (tools/cs1_bots_test.gd), só na luta: tempo do andar novo por quadro (µs), só o das
## consultas à malha e só o do _move (os raios de parede e chão de sempre)
var csn_us := 0
var csn_pico := 0
var csn_nav_us := 0
var csn_nav_pico := 0
var csn_mv_us := 0
var csn_q := 0
var csn_pedidos := 0
var _csn_us_q := 0
var _csn_nav_q := 0
var _csn_mv_q := 0

## carrega a malha do mapa (uma vez) e monta o mapa de navegação com ela (o mesmo jeito do bot_nav.gd _assou)
func _csn_prepara() -> void:
	if _csn == 0:
		var nm: NavigationMesh = null
		if PERFIL.cs1() and ResourceLoader.exists(CSN_ARQ):
			nm = load(CSN_ARQ) as NavigationMesh
		if nm == null or nm.get_polygon_count() == 0:
			_csn = -1                 # sem a malha: o andar de sempre
			return
		_csn_map = NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(_csn_map, nm.cell_size)
		NavigationServer3D.map_set_cell_height(_csn_map, nm.cell_height)
		NavigationServer3D.map_set_active(_csn_map, true)
		_csn_reg = NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(_csn_reg, _csn_map)
		NavigationServer3D.region_set_navigation_mesh(_csn_reg, nm)
		_csn_v0 = nm.get_vertices()[0]
		_csn = 3
		return
	# a malha entra no mapa de navegação nos próximos quadros (montada em outra linha de execução)
	if NavigationServer3D.map_get_iteration_id(_csn_map) == 0 \
			or NavigationServer3D.map_get_closest_point(_csn_map, _csn_v0).distance_to(_csn_v0) > 0.5:
		return
	_csn_a = {"st": "pronta", "map": _csn_map}
	if nav == null or not is_instance_valid(nav):
		nav = BOT_NAV.new()            # (o _nav_inicio pergunta a ele o ponto da malha)
		nav.name = "BotNav"
		add_child(nav)
	_csn = 2

func _exit_tree() -> void:
	if _csn_reg.is_valid():
		NavigationServer3D.free_rid(_csn_reg)
	if _csn_map.is_valid():
		NavigationServer3D.free_rid(_csn_map)
	_csn_reg = RID()
	_csn_map = RID()
	_csn_a = {}
	if _csn > 0:
		_csn = 0                       # se voltar para a árvore, monta de novo

## fecha a conta do quadro anterior (testes)
func _csn_conta() -> void:
	csn_q += 1
	csn_us += _csn_us_q
	csn_pico = maxi(csn_pico, _csn_us_q)
	csn_nav_us += _csn_nav_q
	csn_nav_pico = maxi(csn_nav_pico, _csn_nav_q)
	csn_mv_us += _csn_mv_q
	_csn_us_q = 0
	_csn_nav_q = 0
	_csn_mv_q = 0

## ainda dá para pedir caminho neste quadro? (no máximo CSN_POR_QUADRO, somando todos os bots)
func _csn_vez() -> bool:
	if _csn_qf != _frame:
		_csn_qf = _frame
		_csn_qn = 0
	if _csn_qn >= CSN_POR_QUADRO:
		return false
	_csn_qn += 1
	return true

## saiu do caminho? (mais de 1,5 m da reta entre o canto anterior e o da vez: escorregou na parede, foi empurrado)
func _csn_fora(cp: Dictionary, me: Vector3) -> bool:
	var path: PackedVector3Array = cp.get("p", PackedVector3Array())
	var i := int(cp.get("i", 0))
	if path.is_empty() or i >= path.size():
		return true
	var w: Vector3 = path[i]
	var a0: Vector3 = path[i - 1] if i > 0 else w
	var m2 := Vector2(me.x, me.z)
	return Geometry2D.get_closest_point_to_segment(m2, Vector2(a0.x, a0.z), Vector2(w.x, w.z)).distance_to(m2) > 1.5

## o _move de sempre (sem cair de beirada), com o tempo dele contado à parte (testes)
func _csn_move(b: Dictionary, step: Vector2) -> Vector2:
	var t0 := Time.get_ticks_usec()
	var r := _move(b, step, true)
	_csn_mv_q += Time.get_ticks_usec() - t0
	return r

## rumo no mapa próprio: perto do inimigo mais perto (na altura dele: no andar de cima, o caminho sobe a escada), cada
## bot chegando por um lado (desvio próprio, b.off: maior de longe, assim pegam ruas diferentes e não andam em fila),
## sempre dentro da área jogável (3 m do muro) e do gás. b.t3 guarda a altura; o fim do caminho já cai em cima da malha
## (sem perguntar o ponto mais perto aqui: na malha do mapa inteiro cada pergunta custa ~0,2 ms)
func _csn_rumo(b: Dictionary, p: Vector2) -> Vector2:
	var t0 := Time.get_ticks_usec()
	var me: Vector3 = (b.n as Node3D).global_position
	var e0 := _nearest_enemy(b, p)
	var alvo := Vector3(p.x + randf_range(-20, 20), me.y, p.y + randf_range(-20, 20))    # sem inimigo: em volta
	if e0 != Vector2.INF:
		var to := e0 - p
		var dist := to.length()
		var lado := Vector2(-to.y, to.x) / maxf(dist, 0.01)
		var t2 := e0 + lado * ((b.off as Vector2).x / 9.0) * clampf(dist * 0.3, 2.0, 20.0) \
			+ Vector2(randf_range(-3, 3), randf_range(-3, 3))
		alvo = Vector3(t2.x, _ne_y, t2.y)
	if zone:
		var zc: Vector2 = zone.center
		var z2 := Vector2(alvo.x, alvo.z)
		if z2.distance_to(zc) > zone.radius * 0.85:
			z2 = zc + (z2 - zc).normalized() * zone.radius * 0.7
			alvo = Vector3(z2.x, alvo.y, z2.y)
	var a2 := Vector2(alvo.x, alvo.z)
	if not PERFIL.cs_dentro(a2, -CSN_MARGEM):
		a2 = PERFIL.cs_perto(a2, CSN_MARGEM)    # dentro do polígono da borda (área em cruz: nada nos cantos de fora)
	alvo = Vector3(a2.x, alvo.y, a2.y)
	b.t3 = alvo
	_csn_us_q += Time.get_ticks_usec() - t0
	return Vector2(alvo.x, alvo.z)

## anda pelo caminho da malha até b.t, mirando no próximo canto. O caminho é refeito quando o alvo muda, quando trava
## e quando sai dele; a cada 1,2-2 s confere se o inimigo se afastou do alvo (o alvo vai junto). No máximo
## CSN_POR_QUADRO pedidos por quadro, somando todos os bots; sem caminho ainda, anda reto como antes. Depois de
## CSN_PERNA metros para e escolhe o rumo de novo (o _walk: espera e corre/anda sorteados)
func _csn_anda(b: Dictionary, p: Vector2, dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var q0 := _csn_us_q
	var n: Node3D = b.n
	var me := n.global_position
	var sp: float = 5.5 if b.run else 1.6
	var cp: Dictionary = b.get("cp", {})
	if not cp.is_empty():
		cp.rf = float(cp.rf) - dt
	var refaz: bool = cp.is_empty() or (cp.alvo as Vector2).distance_to(b.t as Vector2) > 1.0
	if not refaz and float(cp.rf) <= 0.0:
		# de tempos em tempos (contas baratas; o caminho mesmo só se precisar, a malha não muda): o inimigo saiu de
		# perto do alvo, o alvo vai junto (sem parar); travou ou saiu do caminho, refaz de onde está
		refaz = int(cp.tent) > 0 or _csn_fora(cp, me)
		if int(cp.tent) == 0:
			var e0 := _nearest_enemy(b, p)
			if e0 != Vector2.INF and e0.distance_to(b.t as Vector2) > CSN_SEGUE:
				b.t = _csn_rumo(b, p)
				refaz = true
		if not refaz:
			cp.rf = randf_range(CSN_REFAZ_MIN, CSN_REFAZ_MAX)
	if refaz and _csn_vez():
		cp = _csn_caminho(b, me, cp)
		b.cp = cp
	var path: PackedVector3Array = cp.get("p", PackedVector3Array())
	var mvd := Vector2.ZERO
	if path.is_empty():
		mvd = _csn_move(b, ((b.t as Vector2) - p).normalized() * sp * dt)     # ainda sem caminho: reto, como antes
	else:
		mvd = _csn_segue(b, cp, path, me, sp, dt)
	if mvd == Vector2.ZERO:
		_anim(b, "Idle")
	else:
		b.perna = float(b.get("perna", 0.0)) + mvd.length()
		if float(b.perna) > CSN_PERNA:
			b.t = p + mvd                   # fim da perna: o _walk escolhe o rumo de novo
		var d := mvd.normalized()
		n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), minf(1.0, dt * 8.0))
		_anim(b, "Run" if b.run else "Walk")
		if b.ap:
			(b.ap as AnimationPlayer).speed_scale = sp / (6.2 if b.run else 1.6)   # ritmo dos passos = velocidade
	_csn_us_q = q0 + (Time.get_ticks_usec() - t0)

## pede o caminho até b.t (na altura de b.t3, se o alvo é o mesmo). Começo do outro lado da parede (colado nela, o
## ponto da malha mais perto pode ser o de dentro da casa): começa de um ponto livre ao lado (_nav_inicio). Alvo onde
## a malha não chega (telhado sem escada): o fim do caminho vira o alvo
func _csn_caminho(b: Dictionary, me: Vector3, cp: Dictionary) -> Dictionary:
	csn_pedidos += 1
	var t1 := Time.get_ticks_usec()
	var tg: Vector2 = b.t
	var t3: Vector3 = b.get("t3", Vector3.INF)
	if not t3.is_finite() or Vector2(t3.x, t3.z).distance_to(tg) > 0.5:
		t3 = Vector3(tg.x, me.y, tg.y)          # alvo escolhido em outro lugar: na altura do bot
	var path := NavigationServer3D.map_get_path(_csn_map, me, t3, true)
	if not path.is_empty() and not _livre(me, path[0]):
		var ini := _nav_inicio(_csn_a, me, CSN_INICIO)
		if ini != Vector3.INF:
			var p2 := NavigationServer3D.map_get_path(_csn_map, ini, t3, true)
			if not p2.is_empty():
				path = PackedVector3Array([ini])
				path.append_array(p2)
	_csn_nav_q += Time.get_ticks_usec() - t1
	var mesmo: bool = not cp.is_empty() and (cp.alvo as Vector2).distance_to(tg) <= 1.0
	var novo := {"alvo": tg, "p": path, "i": 0, "rf": randf_range(CSN_REFAZ_MIN, CSN_REFAZ_MAX), "d": 1e9, "t": 0.0,
		"tent": int(cp.tent) if mesmo else 0}
	if path.is_empty():
		novo.rf = 0.5                           # não achou: tenta de novo daqui a pouco (até lá, reto)
	elif Vector2(path[path.size() - 1].x, path[path.size() - 1].z).distance_to(tg) > 1.5:
		var fim: Vector3 = path[path.size() - 1]
		b.t = Vector2(fim.x, fim.z)             # o alvo fica onde a malha não chega: vai até onde dá
		b.t3 = fim
		novo.alvo = b.t
	return novo

## segue o caminho: mira no canto da vez sem passar dele (na quina do vão da escada, passar do ponto é cair para o
## andar de baixo); escorregou para fora da reta, volta para ela; travou, refaz o caminho (4 vezes: outro rumo)
func _csn_segue(b: Dictionary, cp: Dictionary, path: PackedVector3Array, me: Vector3, sp: float, dt: float) -> Vector2:
	var i := int(cp.i)
	while i < path.size():
		var w0: Vector3 = path[i]
		if Vector2(w0.x - me.x, w0.z - me.z).length() < CSN_CANTO and absf(w0.y - me.y) < 1.4:
			i += 1
			cp.d = 1e9
		else:
			break
	cp.i = i
	if i >= path.size():
		b.t = Vector2(me.x, me.z)               # fim do caminho: o _walk escolhe o próximo rumo
		return Vector2.ZERO
	var w: Vector3 = path[i]
	var to := Vector2(w.x - me.x, w.z - me.z)
	var dd := to.length()
	var mvd := _csn_move(b, to / maxf(dd, 0.001) * minf(sp * dt, dd))
	if mvd == Vector2.ZERO and i > 0:
		# saiu da reta do caminho (escorregou na parede, cortou a quina do batente): volta para a reta entre o canto
		# anterior e este, um pouco à frente
		var a0: Vector3 = path[i - 1]
		var sg := Vector2(w.x - a0.x, w.z - a0.z)
		var sl := sg.length()
		if sl > 0.05:
			var u := sg / sl
			var tt := clampf(Vector2(me.x - a0.x, me.z - a0.z).dot(u), 0.0, sl)
			var tv := Vector2(a0.x, a0.z) + u * minf(sl, tt + 0.25) - Vector2(me.x, me.z)
			var tl := tv.length()
			if tl > 0.03:
				mvd = _csn_move(b, tv / tl * minf(sp * dt, tl))
	if mvd == Vector2.ZERO and dd < 0.8 and absf(w.y - me.y) < 1.0 and i < path.size() - 1:
		cp.i = i + 1                            # quina: a parede não deixa encostar no canto, já vale
		cp.d = 1e9
	if dd < float(cp.d) - 0.05:
		cp.d = dd
		cp.t = 0.0
	else:
		cp.t = float(cp.t) + dt
	if float(cp.t) > CSN_PRESO:
		# travou (porta, quina, beirada): refaz o caminho de onde está; 4 vezes seguidas = outro rumo
		cp.t = 0.0
		cp.d = 1e9
		cp.tent = int(cp.tent) + 1
		cp.rf = 0.0
		if int(cp.tent) > 3:
			b.t = Vector2(me.x, me.z)
			b.erase("cp")
	return mvd

func _stop_revive(b: Dictionary) -> void:
	if float(b.rev_t) <= 0.0:
		return
	b.rev_t = 0.0
	var who = b.get("rev_who")
	if who is String and String(who).begins_with("R:"):
		pass
	elif who is String:
		player.revive_p = 0.0
	elif who is Dictionary:
		who.rev_p = 0.0
	b.erase("rev_who")

## reanimado: levanta com pouca vida
func revive(b: Dictionary) -> void:
	if b.dead or b.st != "down":
		return
	b.st = "ground"
	b.hp = 25.0
	b.rev_p = 0.0
	b.wait = 0.9
	b.anim = ""
	_anim(b, "ReviveUp")
	if b.tag != null:
		(b.tag as Label3D).modulate = Color(0.4, 0.85, 1.0)

## times inimigos com alguém vivo (fim de partida em equipe)
## parceiro eliminado salvo pelo pager: volta à partida caindo do céu em cima de quem salvou (sem nada,
## como no começo: pega arma e itens no chão). Pousa perto de onde caiu, não segue o jogador deste aparelho.
func sky_revive(b: Dictionary, at: Vector3) -> void:
	if not b.dead:
		return
	b.dead = false
	alive += 1
	b.erase("vanish")
	b.erase("dt_ms")
	b.hp = 100.0
	b.dhp = 0.0
	b.knocker = null
	b.rev_t = 0.0
	b.rev_p = 0.0
	b.tgt = null
	b.erase("nv")
	b.erase("rv_x")
	b.erase("rv_preso")
	b.w = ""
	b.mag = 0
	b.arm_t = randf_range(3.0, 7.0)
	b["hb"] = {}
	if b.chute and is_instance_valid(b.chute):
		(b.chute as Node).queue_free()
	b.chute = null
	var n: Node3D = b.n
	n.visible = true
	n.global_position = at
	b.vy = -3.0
	b.st = "fall"
	b["rev_land"] = true
	b.land = Vector2(at.x, at.z) + (b.off as Vector2) * 0.4
	b.home = b.land
	b.gy = world.ground(b.land.x, b.land.y)
	b.open_h = randf_range(120.0, 180.0)
	if b.ap:
		(b.ap as AnimationPlayer).active = true
	if b.team == 0 and b.tag == null:
		_tag(b)
	b.anim = ""
	_anim(b, "FreeFall")

## Contra Squad: começo de rodada — volta vivo, com vida cheia, de pé no quadrado da equipe (arma "w")
func cs_reset(b: Dictionary, pos: Vector3, face: float, w: String) -> void:
	if b.dead:
		alive += 1
	b.dead = false
	b.erase("vanish")
	b.erase("dt_ms")
	b.erase("rev_land")
	b.hp = 100.0
	b.dhp = 0.0
	b.knocker = null
	b.rev_t = 0.0
	b.rev_p = 0.0
	b.tgt = null
	b.erase("nv")
	b.erase("cp")
	b.erase("rv_x")
	b.erase("rv_preso")
	b.angry = 0.0
	b.t = Vector2.ZERO
	b.wait = 0.0
	b.st = "ground"
	b.w = w
	b.mag = int(DZItems.WEAPONS[w].mag) if w != "" else 0
	b.rl = 0.0
	b.cd = 0.0
	b.burst = 0
	b["hb"] = {}
	b.home = Vector2(pos.x, pos.z)
	var n: Node3D = b.n
	n.visible = true
	n.global_position = pos
	n.rotation = Vector3(0, face, 0)
	if b.ap:
		(b.ap as AnimationPlayer).active = true
	if b.team == 0 and b.tag == null:
		_tag(b)
	if b.tag != null:
		(b.tag as Label3D).modulate = Color(0.4, 0.85, 1.0)
	b.anim = ""
	_anim(b, "Idle")

## quantos de pé neste time (o jogador conta no time 0)
func standing(team: int) -> int:
	return _standing(team, null)

func enemy_teams_alive() -> int:
	var t := {}
	for o in list:
		if not o.dead and o.team != 0:
			t[o.team] = true
	return t.size()

# ---------------- online: pacote dos bots (dono) e marionetes (os outros) ----------------
func _widx(w: String) -> int:
	if _wkeys.is_empty():
		_wkeys = DZItems.WEAPONS.keys()
	return _wkeys.find(w)

## pacote dos bots para os outros aparelhos (marionetes). Com "olhos" (onde estão os jogadores de verdade que veem os
## bots daqui), só vai quem mudou: bot igual ao último pacote que saiu vai como [2] (fica como está lá; as versões
## antigas também ignoram e deixam como está), e os [2] do fim da lista nem vão (lá também ficam como estão). Pela
## distância até o jogador de verdade mais perto:
##   perto (até SNAP_PERTO): andou, mudou postura, animação, arma, alvo ou vida: vai no próximo; parado, de novo a cada 2 s
##   meio (até SNAP_MEIO, onde os outros ainda enxergam): 1 pacote em 3; parado, a cada 4 s
##   longe (ninguém enxerga): 1 pacote em 16 (o que mudou também espera a vez); parado, a cada 15 s
## Atirou: vai sempre (traçante e som). Morto ([0]) e no avião ([1]) vão sempre (são curtos). O servidor público segura
## conexão que manda mais de ~5 KB/s: antes o pacote levava todos os bots 4x por segundo (2 a 3 KB cada) e atrasava a
## posição do dono. Quem chama (match_net._publish_bots) só monta o próximo depois que o anterior saiu
const SNAP_PERTO := 150.0
const SNAP_MEIO := 400.0
const SNAP_CADA := [1, 3, 16]
const SNAP_REFRESCA := [2000, 4000, 15000]
var _snap_n := 0
var _snap_ult := {}            # índice na lista -> [entrada, ms] do último pacote montado com ele
func snapshot(anims: Array, shots: Dictionary, olhos: Variant = null) -> Dictionary:
	_snap_n += 1
	var agora := Time.get_ticks_msec()
	var out := []
	var cand := []                                     # [índice, entrada completa]
	var i := -1
	for b in list:
		i += 1
		if b.dead:
			out.append([0])
			continue
		if b.st == "plane":
			out.append([1])
			continue
		var n: Node3D = b.n
		var p := n.global_position
		var a: Vector3 = b.aim
		var e := [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(n.rotation.y, 0.01), ST_I.get(b.st, 3),
			anims.find(String(b.anim)), _widx(String(b.w)), 1 if b.tgt != null else 0, snappedf(a.x, 0.01), snappedf(a.y, 0.01), snappedf(a.z, 0.01),
			int(shots.get(int(b.i), 0)), int(b.hp), int(b.dhp)]
		if olhos is Array and int(e[11]) == 0 and not _snap_vai(i, e, p, olhos, agora):
			out.append([2])
			continue
		cand.append([i, e])
		out.append(e)
	if olhos is Array and cand.size() > SNAP_MAX:
		# no máximo SNAP_MAX bots completos por pacote (~2 KB): quem atirou vai sempre, depois os que estão há mais
		# tempo sem ir; o resto vai como [2] (os outros mantêm o último) e entra no próximo. Antes, logo depois do
		# pulo, 40-98 bots iam juntos (3-6 KB) e o pacote grande segurava a conexão de quem roda os bots por 1-2 s
		cand.sort_custom(func(x: Array, y: Array) -> bool:
			var tx := int((x[1] as Array)[11]) > 0
			var ty := int((y[1] as Array)[11]) > 0
			if tx != ty:
				return tx
			var ux = _snap_ult.get(int(x[0]))
			var uy = _snap_ult.get(int(y[0]))
			return (int(ux[1]) if ux is Array else -1) < (int(uy[1]) if uy is Array else -1))
		for k in range(SNAP_MAX, cand.size()):
			if int((cand[k][1] as Array)[11]) > 0:
				continue                                # (tiro não fica para depois)
			out[int(cand[k][0])] = [2]
			cand[k] = []
	for c in cand:
		if not (c as Array).is_empty():
			_snap_ult[int(c[0])] = [c[1], agora]
	if olhos is Array:
		while not out.is_empty() and (out.back() as Array).size() == 1 and int((out.back() as Array)[0]) == 2:
			out.pop_back()
	return {"b": out}

const SNAP_MAX := 30
## este bot vai neste pacote? (ver snapshot)
func _snap_vai(i: int, e: Array, p: Vector3, olhos: Array, agora: int) -> bool:
	var u = _snap_ult.get(i)
	if not (u is Array):
		return true
	var d2 := INF
	for o in olhos:
		if o is Vector3:
			d2 = minf(d2, Vector2(p.x - (o as Vector3).x, p.z - (o as Vector3).z).length_squared())
	var faixa := 0 if d2 < SNAP_PERTO * SNAP_PERTO else (1 if d2 < SNAP_MEIO * SNAP_MEIO else 2)
	if agora - int(u[1]) >= int(SNAP_REFRESCA[faixa]):
		return true
	var ue: Array = u[0]
	var mudou := false
	for j in [4, 5, 6, 7, 12, 13]:
		if e[j] != ue[j]:
			mudou = true                               # postura, animação, arma, alvo ou vida mudou
			break
	if mudou and faixa == 0:
		return true
	if not mudou:
		var dx := float(e[0]) - float(ue[0])
		var dy := float(e[1]) - float(ue[1])
		var dz := float(e[2]) - float(ue[2])
		if dx * dx + dy * dy + dz * dz < 0.0025 and absf(float(e[3]) - float(ue[3])) < 0.05 and absf(float(e[9]) - float(ue[9])) < 0.05:
			return false                               # parado no mesmo lugar e virado para o mesmo lado
	var cada := int(SNAP_CADA[faixa])
	return cada == 1 or (_snap_n + i) % cada == 0

const ST_I := {"plane": 0, "fall": 1, "chute": 2, "ground": 3, "walk": 3, "down": 4}
const ST_N := ["plane", "fall", "chute", "ground", "down"]

const SALTO_LONGE := 25.0      # (marionetes) pulo maior que isso entre duas mensagens = mudou de lugar: aparece direto
## ts: relógio do dono quando mandou ("_ts"; -1 = não usar); av: idade do pacote ao chegar (s, match_net._bot_ts)
func apply_snapshot(d: Dictionary, anims: Array, ts: int = -1, av: float = 0.0) -> void:
	var arr: Array = d.get("b", [])
	for i in mini(arr.size(), list.size()):
		var b: Dictionary = list[i]
		var e: Array = arr[i]
		if e.size() == 1:
			if int(e[0]) == 0 and not b.dead:
				b.dead = true
				alive -= 1
				if b.chute:
					(b.chute as Node3D).call("soltar")
					b.chute = null
				if b.wm != null:
					(b.wm as Node3D).visible = false
				if b.hold != null:
					(b.hold as Node).set("amount", 0.0)
				if b.tag != null:
					(b.tag as Node).queue_free()
					b.tag = null
				b.anim = ""
				_anim(b, "Death")
				if boxes:
					_vanish(b)
			elif int(e[0]) == 1:
				b.st = "plane"
				(b.n as Node3D).visible = false
			continue
		var n: Node3D = b.n
		if b.dead:
			# voltou (salvo pelo pager de um parceiro): aparece de novo onde o dono diz
			b.dead = false
			alive += 1
			b.erase("vanish")
			b.anim = "Idle"
			n.global_position = Vector3(e[0], e[1], e[2])
			if b.ap:
				(b.ap as AnimationPlayer).active = true
				if (b.ap as AnimationPlayer).has_animation("Idle"):
					(b.ap as AnimationPlayer).play("Idle", 0.0)     # levanta na hora (sem misturar com a queda)
			if b.team == 0 and b.tag == null:
				_tag(b)
		var np := Vector3(e[0], e[1], e[2])
		if b.st == "plane" or n.global_position.distance_to(np) > SALTO_LONGE:
			# mudou de lugar de propósito (rodada nova do Contra Squad, quadrado em outra cidade): aparece direto lá.
			# Antes ia "voando" do lugar antigo até o novo e parecia cair do céu
			n.global_position = np
		n.visible = true
		b["tp"] = np
		b["tr"] = float(e[3])
		b.st = ST_N[clampi(int(e[4]), 0, 4)]
		var ai := int(e[5])
		if ai >= 0 and ai < anims.size():
			_anim(b, String(anims[ai]))
		_prev_bot(b, np, ts, av)
		var wi := int(e[6])
		if _wkeys.is_empty():
			_wkeys = DZItems.WEAPONS.keys()
		b.w = String(_wkeys[wi]) if wi >= 0 and wi < _wkeys.size() else ""
		b.tgt = "x" if int(e[7]) == 1 else null
		b.aim = Vector3(e[8], e[9], e[10])
		b["shots"] = int(b.get("shots", 0)) + int(e[11])
		b.hp = float(e[12])
		b.dhp = float(e[13])

## marionete andando (_prev_tick): velocidade pela diferença entre os dois últimos pacotes no relógio do dono ("_ts").
## Só no chão (ou caído) e com animação de passos; parado, no ar, pulo grande ou pacote sem relógio: sem adiantar.
## Andando perto da câmera, um raio na direção em que ele anda: para antes da parede (como match_net._limite)
const PREV_ANDA := ["Run", "Walk", "AimWalkF", "AimWalkL", "AimWalkR", "DownCrawl"]
const PREV_MAIS := 0.35        # s depois do último pacote (vem a cada 0,25 s, mais a demora a mais), no máximo
const PREV_VEL := 7.0          # m/s: mais que isso não é andando (o dono o mudou de lugar)
const PREV_LONGE := 120.0      # m da câmera: mais longe não confere a parede (não se vê o detalhe)
const PREV_CORR := 10.0        # 1/s: a diferença para a conta cai ~63% em 0,1 s
func _prev_bot(b: Dictionary, np: Vector3, ts: int, av: float) -> void:
	var t0 := int(b.get("tp_ts", -1))
	var p0: Vector3 = b.get("tp0", np)
	b["tp_ts"] = ts
	b["tp0"] = np
	b["tp_ms"] = Time.get_ticks_msec()
	b["tp_av"] = clampf(av, 0.0, 0.5)
	b["tv"] = Vector3.ZERO
	b["tp_lim"] = 9.0
	if ts <= 0 or t0 <= 0 or ts - t0 < 100 or ts - t0 > 600 or not (b.st == "ground" or b.st == "down") \
			or not PREV_ANDA.has(String(b.anim)):
		return
	var v := (np - p0) * (1000.0 / float(ts - t0))
	var sp := Vector2(v.x, v.z).length()
	if sp < 0.3 or sp > PREV_VEL:
		return
	v.y = clampf(v.y, -sp * 1.2, sp * 1.2)          # rampa ou escada
	b["tv"] = v
	if sp < 0.5 or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(np) > PREV_LONGE:
		return
	var a := np + Vector3(0, 0.9, 0)
	var h := _ray(a, a + Vector3(v.x, 0.0, v.z) / sp * (sp * (float(b.tp_av) + PREV_MAIS) + 0.35), 1)
	if h.is_empty() or absf((h.normal as Vector3).y) >= 0.7 or (doors != null and doors.door_of(h) >= 0):
		return                                     # livre, rampa ou porta (ele abre)
	b["tp_lim"] = maxf(0.0, ((h.position as Vector3).distance_to(a) - 0.35) / sp)

## marionete: fica à frente do último pacote o quanto ele já tinha de idade ao chegar (tp_av) e anda junto entre um
## pacote e outro; sem pacote novo, anda mais PREV_MAIS no máximo e espera; parede na frente (tp_lim), para antes. A
## diferença some aos poucos (antes ia atrás do último pacote com dt * 8: correndo, ~0,5 s e quase 3 m atrás)
func _prev_tick(b: Dictionary, n: Node3D, dt: float) -> void:
	var v: Vector3 = b.get("tv", Vector3.ZERO)
	var av := float(b.get("tp_av", 0.0))
	var a := float(Time.get_ticks_msec() - int(b.get("tp_ms", 0))) / 1000.0 + av
	var fim := minf(av + PREV_MAIS, float(b.get("tp_lim", 9.0)))
	var p := n.global_position
	if a < fim:
		p += v * dt
	var tp: Vector3 = b.tp
	var np := p.lerp(tp + v * clampf(a, 0.0, fim), 1.0 - exp(-PREV_CORR * dt))
	# descendo a rampa, a conta adiantada passava do fim dela e mostrava o bot afundado na terra: no máximo até o
	# relevo (ou até o último pacote, se o próprio dono o mostra mais embaixo)
	var th := _th(np.x, np.z)
	if not is_nan(th) and np.y < th:
		np.y = maxf(np.y, minf(th, tp.y))
	n.global_position = np

## este aparelho passa a rodar os bots (quem rodava saiu): continua do último pacote recebido
func take_over() -> void:
	puppet = false
	alive = 0
	for b in list:
		if b.dead:
			continue
		alive += 1
		var n: Node3D = b.n
		if b.st != "plane" and b.has("tp"):
			n.global_position = b.tp
			n.rotation.y = float(b.get("tr", n.rotation.y))
		match String(b.st):
			"plane":
				pass                                   # salto: mesma hora e lugar em todos (semente)
			"fall", "chute":
				b.vy = -5.5 if b.st == "chute" else -40.0
				b.gy = world.ground(b.land.x, b.land.y)
			"down":
				b.knocker = null
			_:
				b.st = "ground"
				b.t = Vector2.ZERO
				b.wait = randf_range(0.0, 0.6)
		b.tgt = null
		b.scan = randf() * 0.5
		b.react = randf_range(0.3, 0.7)
		b.cd = 0.0
		b.burst = 0
		b.rl = 0.0
		b.acc = 0.0
		if b.w != "" and DZItems.WEAPONS.has(b.w):
			b.mag = int(DZItems.WEAPONS[b.w].mag)
		elif b.w == "":
			b.arm_t = minf(float(b.arm_t), 4.0)
		b.shots = 0

## outro aparelho voltou a rodar os bots: aqui só mostra
func give_up() -> void:
	puppet = true
	for b in list:
		if not b.dead:
			b["tp"] = (b.n as Node3D).global_position
			b["tr"] = (b.n as Node3D).rotation.y
			b["tv"] = Vector3.ZERO                     # sem adiantar até o pacote do dono novo (_prev_bot)
			b["tp_ts"] = -1

func _puppet_tick(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else Vector3.ZERO
	var zoom := _zoom_agora(cam)
	var sempre := D.por_q(D.JOGADOR_SEMPRE)
	_fr = cam.get_frustum() if cam else []
	for i in list.size():
		var b: Dictionary = list[i]
		if b.has("fl"):
			_anim_rate(b, 1, dt, i)
			_fling_tick(b, dt)
			continue
		if b.dead:
			if b.has("vanish") and not (b.n as Node3D).visible:
				continue                                # corpo já sumiu: nada muda (como no _tick)
			_anim_rate(b, 1, dt, i)
			_vanish_tick(b)
			continue
		if b.st == "plane" or not b.has("tp"):
			if b.st == "plane":
				_anim_rate(b, 1, dt, i, true)       # escondido no avião: esqueleto parado
			continue
		var n: Node3D = b.n
		_prev_tick(b, n, dt)                       # anda junto com a conta (antes ia atrás do último pacote)
		n.rotation.y = lerp_angle(n.rotation.y, float(b.tr), minf(1.0, dt * 10.0))
		var dc := n.global_position.distance_to(cp)
		_faixa_bot(b, dc)
		# travadas (0.99.183): a mesma cadência do dono da partida (antes cada marionete animava todo quadro a qualquer
		# distância): perto todo quadro, longe a cada 2 ou 3; caindo/no paraquedas fora da tela, esqueleto parado
		var de := dc / zoom
		var step := 1 if de < float(D.JOGADOR_ANIM[0]) else (2 if de < float(D.JOGADOR_ANIM[1]) else 3)
		if dbg_step > 0:
			step = dbg_step
		var seen := dc < sempre or (dc < _alc + 2.0 * D.JOGADOR_MARGEM and cam != null and cam.is_position_in_frustum(n.global_position))
		var ativo: bool = seen or b.st != "ground"      # o antigo ap.active (ver o _tick)
		_anim_rate(b, step, dt, i, not ativo or (not seen and (b.st == "fall" or b.st == "chute")))
		# paraquedas
		if b.st == "chute" and b.chute == null:
			var c: Node3D = DZChute.new()
			c.scale = Vector3.ONE * 0.82
			add_child(c)
			c.alcance(CHUTE_ALCANCE)
			var cc: Array = b.get("chute_col", CHUTE_COLORS[int(b.i) % CHUTE_COLORS.size()])
			c.colors(cc[0], cc[1])
			c.open(n.rotation.y)
			b.chute = c
		elif b.st != "chute" and b.chute != null:
			(b.chute as Node3D).call("soltar")
			b.chute = null
		if b.chute != null:
			(b.chute as Node3D).call("update", dt, n.position + Vector3(0, 1.55, 0), n.rotation.y, 0.0, 0.0,
				de > CHUTE_PERTO or not _velame_na_tela(n.global_position))
		if b.st == "ground":
			# braços na arma refeitos só no quadro em que a animação dele andou (como no dono)
			var ap := b.ap as AnimationPlayer
			var adv: bool = ap != null and ativo and (step == 1 or (_frame + i) % step == 0)
			var st0 := int(b.get("stp", step))
			b.stp = step
			_hold_skip(b, not adv and st0 == step)
			_hold(b, dt, dc, b.tgt != null)
		else:
			_hold_skip(b, false)
			_hold(b, dt, 1e9, false)
		# tiros do bot: som e traçante
		var s := int(b.get("shots", 0))
		if s > 0 and b.w != "" and gun and player:
			b.shots = 0
			var mz: Vector3 = n.global_position + Vector3(0, 1.45, 0) + (b.aim as Vector3) * 0.75
			var dp := mz.distance_to(player.global_position)
			if dp < OUVE_LONGE:
				gun.remote_shot_sound(mz, b.w, false, "b%d" % int(b.i), _inimigo_meu(b))
			if dp < 220.0:
				gun._tracer(mz, mz + (b.aim as Vector3).normalized() * 70.0)

## tiro: o raio (origem o, direção d) acerta algum bot antes de "maxd"? (corpo = cápsula, cabeça no alto)
## escopeta (gun.gd): os bots que algum chumbo pode alcançar, separados uma vez só: o mesmo filtro e a mesma caixa do
## ray_hit com o alcance inteiro da bala (r), na ordem da lista
func near_list(o: Vector3, r: float) -> Array:
	var out: Array = []
	for b in list:
		if b.dead or b.st == "plane":
			continue
		var base: Vector3 = (b.n as Node3D).global_position
		if absf(base.x - o.x) > r + 2.0 or absf(base.z - o.z) > r + 2.0:
			continue
		out.append(b)
	return out

func ray_hit(o: Vector3, d: Vector3, maxd: float, cand = null) -> Dictionary:
	var best := {}
	var bd := maxd
	var src: Array = list if cand == null else cand
	for b in src:
		if b.dead or b.st == "plane":
			continue
		var base: Vector3 = (b.n as Node3D).global_position
		if absf(base.x - o.x) > maxd + 2.0 or absf(base.z - o.z) > maxd + 2.0:
			continue
		var top := 0.95 if b.st == "down" else 1.58
		var t := _ray_capsule(o, d, base + Vector3(0, 0.25, 0), base + Vector3(0, top, 0), 0.3)
		if t >= 0.0 and t < bd:
			bd = t
			var p := o + d * t
			best = {"bot": b, "point": p, "head": p.y > base.y + (0.85 if b.st == "down" else 1.47)}
	return best

static func _ray_capsule(ro: Vector3, rd: Vector3, pa: Vector3, pb: Vector3, r: float) -> float:
	var ba := pb - pa
	var oa := ro - pa
	var baba := ba.dot(ba)
	var bard := ba.dot(rd)
	var baoa := ba.dot(oa)
	var rdoa := rd.dot(oa)
	var oaoa := oa.dot(oa)
	var a := baba - bard * bard
	var b := baba * rdoa - baoa * bard
	var c := baba * oaoa - baoa * baoa - r * r * baba
	var h := b * b - a * c
	if h >= 0.0 and absf(a) > 1e-6:
		var t := (-b - sqrt(h)) / a
		var y := baoa + t * bard
		if y > 0.0 and y < baba:
			return t
		var oc := oa if y <= 0.0 else ro - pb
		b = rd.dot(oc)
		c = oc.dot(oc) - r * r
		h = b * b - c
		if h > 0.0:
			return -b - sqrt(h)
	return -1.0

## dano no bot: 1 = acertou, 2 = derrubou
## by = "player" (tiro/granada do jogador), outro bot, ou null (zona)
func damage(b: Dictionary, amount: float, head: bool, by = "player") -> int:
	if b.dead:
		return 0
	if puppet:
		if by is String and by == "player" and not (team_size > 1 and b.team == 0):
			dmg_by_player += amount
			if on_remote_hit.is_valid():
				on_remote_hit.call(int(b.i), amount, head)
		return 1
	if by is String and team_size > 1 and by != "bombardeio" and _amigo(b, String(by)):
		return 0                           # parceiro: sem fogo amigo (a bomba da zona vermelha pega todo mundo)
	# números do fim de partida: quem machucou este bot e o dano dos bots
	var ak := akey(by)
	if ak != "":
		if not b.has("hb"):
			b["hb"] = {}
		b.hb[ak] = true
	if by is Dictionary:
		by["sdmg"] = float(by.get("sdmg", 0.0)) + minf(amount, maxf(float(b.hp), 0.0) if b.st != "down" else amount)
	if b.st == "down":
		b.dhp = float(b.dhp) - amount
		if by is String and by == "player":
			dmg_by_player += amount
		if b.dhp <= 0.0:
			# ABATE É DE QUEM DERRUBOU: quem só finalizou o caído fica com a assistência (ele está em "hb", e o _die
			# dá assistência a todo mundo que machucou, menos ao dono do abate). Quem derrubou e finalizou: abate.
			# Sem dono de verdade na queda (gás, veículo, bombardeio): o abate é de quem finalizou, como antes
			var dono = b.knocker if akey(b.knocker) != "" else by
			if akey(by) != "" and akey(by) != akey(dono):
				b["fin"] = by                  # (chat de abates: "dono + quem finalizou")
			if dono is String and dono == "player" and (bool(b.get("kh", false)) or (head and by is String and by == "player")):
				hs_kills += 1
			_die(b, dono)
			_wipe_check(int(b.team))
			return 2
		return 1
	if by is String and by != "bombardeio":
		if by == "player":
			dmg_by_player += minf(amount, maxf(float(b.hp), 0.0))
		b.angry = 8.0                      # leva tiro de um jogador: vai atrás dele
		if b.w != "" and ((by == "player" and player and not player.dead) or String(by).begins_with("R:")):
			b.tgt = "P" if by == "player" else by
			b.react = maxf(float(b.react), randf_range(0.35, 0.8))
	b["hit_ms"] = Time.get_ticks_msec()       # (reanimando: levou tiro, larga e revida)
	b.hp = float(b.hp) - amount
	if b.hp <= 0.0:
		if team_size > 1 and _standing(int(b.team), b) > 0:
			b["kh"] = head and by is String and by == "player"
			_knock(b, by)
			return 2
		if head and by is String and by == "player":
			hs_kills += 1
		_die(b, by)
		_wipe_check(int(b.team))
		return 2
	b.wait = maxf(float(b.wait), 0.5)      # para e procura de onde veio o tiro
	return 1

## quem machucou é da equipe deste bot? (sem fogo amigo) "player" é o jogador deste aparelho (equipe 0); "R:id" é um
## jogador de verdade de outro aparelho: parceiro (equipe 0) ou inimigo (Contra Squad online e BR com várias equipes
## de verdade), com a equipe que a rede deu a ele. Antes todo "R:" contava como parceiro dos bots da equipe 0: no
## Contra Squad online o inimigo de verdade não matava os bots parceiros de quem roda os bots (o tiro dele chegava
## aqui e era jogado fora como fogo amigo)
func _amigo(b: Dictionary, by: String) -> bool:
	if by.begins_with("R:"):
		var e := _rp(by)
		return int(b.team) == (0 if e.is_empty() else _rteam(e))
	return int(b.team) == 0

func _die(b: Dictionary, by = "player") -> void:
	if on_feed.is_valid() and not b.dead:
		on_feed.call(by, b, false)
	b.erase("fin")
	b.dead = true
	alive -= 1
	b["dt_ms"] = Time.get_ticks_msec()
	if by is Dictionary:
		by["sk"] = int(by.get("sk", 0)) + 1
	var kk := akey(by)
	b["kk"] = kk                       # dono do abate ("P" = eu): finalizar o caído de outro é assistência
	for h in b.get("hb", {}):
		if String(h) != kk:
			assists[h] = int(assists.get(h, 0)) + 1
	if by is String and by == "player":
		kills += 1
		if on_player_kill.is_valid():
			on_player_kill.call(String(b.name))
	elif by is String and String(by).begins_with("R:") and on_kill_remote.is_valid():
		on_kill_remote.call(String(by).substr(2), String(b.name))
	if b.hold != null:
		(b.hold as Node).set("amount", 0.0)
	if b.wm != null:
		(b.wm as Node3D).visible = false
	if b.ap:
		(b.ap as AnimationPlayer).active = true
	if b.tag != null:
		(b.tag as Node).queue_free()
		b.tag = null
	b.st = "ground"
	if b.chute:
		(b.chute as Node3D).call("collapse")
	var n: Node3D = b.n
	if b.st != "ground":
		n.position.y = _chao_aqui(n.position)
	b.anim = ""
	_anim(b, "Death")
	# o que ele carregava (a arma dele com o pente cheio, munição do calibre e um item) vai para a caixa de loot;
	# o corpo some logo depois de cair. Sem caixas (campo de treino): fica solto no chão como antes
	var p := n.global_position
	if arena:
		_vanish(b)                       # Contra Squad: nada cai no chão
		return
	var kinds := ["rifle", "smg", "shotgun", "pistol", "sniper"]
	var L: Array = DZItems.weapons_loot(kinds[randi() % kinds.size()])
	var w: String = String(b.w) if b.w != "" else L[randi() % L.size()]
	if DZItems.SNIPER_DROP.has(w):
		w = L[randi() % L.size()]        # sniper .50 só sai do airdrop do pager, nunca da caixa de um bot
	var cal: String = DZItems.WEAPONS[w].cal
	var extra := ["bandagem", "socorros", "granada", "energetico", "colete1", "capacete1"]
	var e: String = extra[randi() % extra.size()]
	# e quase sempre umas Moedas DZ (para dar para comprar na lojinha do mapa)
	var din := randi_range(30, 110) if randf() < 0.7 else 0
	if boxes:
		var L2 := [{"key": w, "n": 1, "x": {"mag": int(DZItems.WEAPONS[w].mag), "att": {}}},
			{"key": "ammo:" + cal, "n": int(DZItems.CAL[cal].box)}, {"key": e, "n": 3 if e == "bandagem" else 1}]
		if din > 0:
			L2.append({"key": "moedas", "n": din})
		boxes.spawn(String(b.name), p, L2)
		_vanish(b)
	elif loot:
		loot.add(w, 1, p + Vector3(0.6, 0.02, 0.2), randf() * TAU, {"mag": int(DZItems.WEAPONS[w].mag)})
		loot.add("ammo:" + cal, int(DZItems.CAL[cal].box), p + Vector3(-0.5, 0.02, 0.4), randf() * TAU)
		loot.add(e, 3 if e == "bandagem" else 1, p + Vector3(0.1, 0.02, -0.6), randf() * TAU)
		if din > 0:
			loot.add("moedas", din, p + Vector3(-0.3, 0.02, -0.3), randf() * TAU)

## morreu de vez: o corpo some depois da queda (fica só a caixa de loot)
const VANISH_MS := 1500
func _vanish(b: Dictionary) -> void:
	b["vanish"] = Time.get_ticks_msec() + VANISH_MS

# ---------------- atropelado ----------------
## o corpo voa (velocidade v) girando, quica e cai; o dano entra quando ele bate no chão
## (quem atropelou aplica; nos outros aparelhos é só a animação). A caixa de loot sai onde ele parou.
func fling(b: Dictionary, v: Vector3, dmg := 0.0, by = "veiculo") -> void:
	if b.dead or b.has("fl") or b.st == "plane":
		return
	var n: Node3D = b.n
	if b.chute:
		(b.chute as Node3D).call("soltar")
		b.chute = null
	# chão e paredes sem contar os veículos (o corpo passa por cima do capô em vez de "pousar" nele)
	var ex := []
	for o in get_tree().get_nodes_in_group("veiculo"):
		if o is CollisionObject3D:
			ex.append((o as CollisionObject3D).get_rid())
	b["fl"] = {"p": n.global_position, "v": v, "a": 0.0, "dmg": dmg, "by": by, "t": 0.0, "bn": 0, "ex": ex}
	_hold(b, 0.0, 1e9, false)
	if b.ap:
		(b.ap as AnimationPlayer).active = true
	b.anim = ""
	# de costas para o lado para onde é empurrado: cai para trás, deitado
	if Vector2(v.x, v.z).length() > 0.1:
		n.rotation.y = atan2(-v.x, -v.z)
	_anim(b, "Death")

func _fling_tick(b: Dictionary, dt: float) -> void:
	var f: Dictionary = b.fl
	var n: Node3D = b.n
	f.t = float(f.t) + dt
	var v: Vector3 = f.v
	v.y -= 20.0 * dt
	v.x *= 1.0 - 0.35 * dt
	v.z *= 1.0 - 0.35 * dt
	var p0: Vector3 = f.p
	var p := p0 + v * dt
	# parede no caminho: bate e escorrega para baixo
	var ss := n.get_world_3d().direct_space_state
	var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(p0 + Vector3(0, 0.9, 0), p + Vector3(0, 0.9, 0), 1, f.ex))
	if not h.is_empty() and absf((h.normal as Vector3).y) < 0.5:
		p = Vector3(p0.x, p.y, p0.z)
		v.x *= -0.15
		v.z *= -0.15
	var top := maxf(p.y, p0.y) + 1.5
	var gh := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 300.0, p.z), 1, f.ex))
	var g: float = (gh.position as Vector3).y if not gh.is_empty() else world.ground(p.x, p.z, top)
	var th := _th(p.x, p.z)
	if not is_nan(th) and g < th - 0.3:
		g = th
	if p.y <= g and v.y < 0.0:
		p.y = g
		f.p = p
		_fling_end(b)
		return
	f.v = v
	f.p = p
	n.global_position = p
	if float(f.t) > 3.0:
		_fling_end(b)

func _fling_end(b: Dictionary) -> void:
	var f: Dictionary = b.fl
	b.erase("fl")
	var n: Node3D = b.n
	n.rotation.x = 0.0
	n.global_position = f.p
	b["tp"] = f.p
	b["_ro"] = Time.get_ticks_msec() + 700                # um instante caído antes de poder ser atropelado de novo
	if b.st == "fall" or b.st == "chute":
		b.st = "ground"
	# o golpe entra primeiro: a pose final já é a certa (morto deitado, caído deitado ou de pé)
	if float(f.dmg) > 0.0:
		cause = "veiculo"
		damage(b, float(f.dmg), false, f.by)
		cause = ""
	if b.dead:
		_anim(b, "Death")                                 # já está caindo para trás: não recomeça
		if b.has("vanish"):
			b.vanish = Time.get_ticks_msec() + VANISH_MS
	elif b.st == "down":
		_anim(b, "DownIdle")
	else:
		_anim(b, "Idle")

func _vanish_tick(b: Dictionary) -> void:
	if b.has("vanish") and Time.get_ticks_msec() >= int(b.vanish) and (b.n as Node3D).visible:
		(b.n as Node3D).visible = false

func _anim(b: Dictionary, a: String) -> void:
	if b.anim == a or b.ap == null:
		return
	b.anim = a
	if (b.ap as AnimationPlayer).has_animation(a):
		(b.ap as AnimationPlayer).speed_scale = 1.0
		(b.ap as AnimationPlayer).play(a, 0.3)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("bots", t0)
	# tocadores dos bots perto (passo 1): andam aqui, no fim do _process dos bots, onde o modo IDLE os processava
	# (mesmo dt e mesma condição: ligados e tocando)
	anda_fila(_ap1, dt)
	_panos(dt)

## pano das roupas dos bots: o nó de cada bot só roda quando pode mudar alguma coisa: perto (pode ligar), ligado (para
## simular ou desligar), com o boneco escondido (para dormir como antes) ou sem câmera. Longe e desligado o _process
## dele só media a distância e saía (eram ~100 chamadas por quadro no começo da partida, sem efeito nenhum)
func _panos(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else Vector3.ZERO
	for b in list:
		var pv = b.get("pano")
		if pv == null or not is_instance_valid(pv):
			continue
		var pn := pv as PANO_GD
		if pn.dorme or not pn.externo:
			continue
		var n: Node3D = b.n
		if cam == null or pn._on or not n.is_visible_in_tree() or n.global_position.distance_squared_to(cp) < PANO_PERTO2:
			pn._process(dt)
