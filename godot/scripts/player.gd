## Jogador: corpo com física, três posturas (em pé, agachado, deitado), pulo, câmera em 3ª pessoa no ombro,
## animações e sons de verdade (gravações reais: roupa, coturno, terra, corpo no chão).
##  - Agachar: o corpo abaixa de verdade (quadril desce, joelhos dobram, pés no chão) e anda agachado;
##  - Deitar: ajoelha, apoia as mãos e deita; rasteja devagar com o som do arrasto a cada puxada do cotovelo;
##    vira o corpo aos poucos (como uma pessoa deitada de verdade); DEITAR de novo levanta e fica de pé;
##  - Pulo: impulso (pernas esticam, braços sobem), no ar (pernas encolhidas, braços equilibrando) e
##    aterrissagem que amortece; o som da queda é mais forte quanto maior a altura.
##  - Andar e correr: o analógico só faz andar (mais rápido quanto mais empurrado); para correr é preciso
##    arrastar o analógico até o botão de correr em cima dele, que trava a corrida (corre para onde a
##    câmera olha até tocar no analógico de novo, agachar ou deitar). As animações de andar/correr são
##    nossas (pés presos no chão) e o ritmo acompanha a velocidade de verdade.
##  - Passos: cada passo toca quando o pé encosta no chão, com o som do chão embaixo (asfalto, calçada,
##    piso, madeira, metal, grama, terra, cascalho, areia, água); correndo os passos são mais fortes e a
##    roupa balança junto.
##  - Salto do avião: dentro do avião a câmera fica em volta dele; ao saltar, queda livre de barriga
##    (analógico para a frente = mergulho de cabeça, mais rápido; para trás = plana; para os lados =
##    desliza), com o vento cada vez mais forte; o paraquedas abre no botão ou sozinho a 150 m do chão:
##    o tranco segura a queda, o velame infla, e daí o analógico guia (frente = desce mais rápido,
##    trás = freia, lados = puxa a alça daquele lado e vira). Ao tocar o chão o velame murcha.
class_name DZPlayer
extends CharacterBody3D

const SPEED := 6.2          # correndo (só com a corrida travada no analógico) de mãos vazias
const SPEED_ARMED := 5.5    # correndo com arma na mão (o peso segura)
const AIM_SPEED := 1.1      # andando mirando para a frente / para os lados
const AIM_BACK := 0.85      # andando mirando para trás (passo furtivo)
const WALK_MAX := 1.9       # andando com o analógico todo empurrado
const WALK_MIN := 0.75      # andando bem devagar (analógico pouco empurrado)
const CROUCH_SPEED := 1.9   # andando agachado (a animação acompanha essa velocidade)
const CRAWL_SPEED := 0.95   # rastejando
const CRAWL_TURN := 2.2     # rad/s: deitado o corpo gira devagar
const JUMP := 5.2
const GRAVITY := 19.0
const T_DOWN := 1.0         # tempo para deitar (GoProne)
const T_UP := 0.85          # tempo para levantar (GetUp)

enum Stance { STAND, CROUCH, PRONE }
enum Air { NONE, PLANE, FALL, CHUTE, WING }
const DZChute = preload("res://scripts/chute.gd")
const DZAsa = preload("res://scripts/asa.gd")
# asa de planar (asa.gd): abre sozinha quando a queda machucaria (prédio, torre, morro, cânion); o paraquedas fica só
# para o salto do avião e para quem sai de um veículo voando
const WING_MIN := 4.6       # queda (m) que abre a asa: o que já caiu + o que falta até o chão (acima de FALL_SAFE)
const WING_H := 14.0        # planando: anda para a frente (m/s)
const WING_FAST := 21.0     # analógico para a frente: mergulha
const WING_SLOW := 8.0      # analógico para trás: freia
const WING_SINK := 4.2      # e desce (m/s) planando
const WING_SINK_DIVE := 11.0
const WING_SINK_SLOW := 3.4
const WING_TURN := 1.45     # curva (rad/s) com o analógico todo para o lado
const WING_HERO := 1.3      # planou mais que isso (s): pouso de três apoios
const WING_SLIDE := 26.0    # o corpo escorrega no chão no pouso e para com esta freada (m/s²)
const FALL_V := 45.0        # m/s caindo de barriga
const DIVE_V := 68.0        # mergulhando de cabeça
const FALL_H := 26.0        # deslocamento de lado no ar
const CHUTE_AT := 150.0     # o paraquedas abre sozinho a esta altura do chão
const FALL_SAFE := 4.0      # queda (m) que não machuca
const FALL_KILL := 16.0     # queda (m) que mata sem colete (dano cresce mais rápido perto do fim)
const LEDGE_CHUTE := 11.0   # caindo de um lugar alto: com mais que isso até o chão aparece o paraquedas
const LEDGE_G := 12.0       # caindo de prédio/torre/morro: gravidade de queda de verdade (dá tempo de abrir o paraquedas)
const LEDGE_V := 30.0       # e a velocidade máxima dessa queda
const CHUTE_V := 6.5        # descendo de paraquedas com o analógico solto
const CHUTE_DIVE := 15.0    # analógico para a frente: mergulha (desce e anda bem mais rápido)
const CHUTE_SLOW := 3.5     # analógico para trás: freia (desce devagar, quase parado)
const CHUTE_H := 10.0       # andando para a frente de paraquedas com o analógico solto
const CHUTE_FAST := 22.0    # analógico para a frente
const CHUTE_BRAKE := 3.5    # analógico para trás
var ISLAND_C := Vector2(-19.0, -31.0)      # centro da ilha (o Deserto troca: main.gd, mapa_perfil.gd)
var ISLAND_R := 1700.0
var MAR_Y0 := 0.0                           # altura do "mar" do mapa e quanto acima dele o vento empurra (o Deserto:
var MAR_ALT := 160.0                        # montanhas da borda, 60 m + 240 m)
const DZPoses = preload("res://scripts/poses.gd")
const DZSteps = preload("res://scripts/steps.gd")
const DZAuto = preload("res://scripts/autopick.gd")
const STEP_MARKS := {"Walk": [0.0, 0.5], "Run": [0.0, 0.5], "CrouchWalk": [0.25, 0.75],
	"AimWalkF": [0.0, 0.5], "AimWalkL": [0.0, 0.5], "AimWalkR": [0.0, 0.5], "AimWalkB": [0.38, 0.88]}
const DZItems = preload("res://scripts/items.gd")
const DZInv = preload("res://scripts/inv.gd")

var move_in := Vector2.ZERO  # joystick (x = lado, y = frente)
var inv = DZInv.new()        # mochila e equipamento
var gun                      # armas na mão / costas
var loot                     # itens do chão
var boxes                    # caixas de loot de quem morreu (deathbox.gd)
var shed_cb: Callable        # pegando de uma caixa: o que sai do lugar na troca vai para ela
var vanished := false        # morreu de vez: o corpo some (fica só a caixa de loot)
var _vazio_t := 0.0          # de quanto em quanto confere se caiu embaixo do mapa (_no_vazio)
var _chao_ok := Vector3.INF  # último chão firme (resgate de baixo do mapa)
var _resgate_ms := -100000   # quando foi o último resgate (de novo em menos de 3 s: procura outro chão)
var doors                    # portas do mapa (abrir, fechar, quebrar)
var glass                    # vidro das janelas (quebra pulando pela janela)
## cofre anti-trapaça (cofre.gd): cada número que programa de memória congela tem a cópia cifrada ao lado; os
## setters atualizam a cópia e a guarda confere a cada meio segundo (declaradas antes, para nascerem iguais)
const COFRE = preload("res://scripts/cofre.gd")
const INCL = preload("res://scripts/inclinar.gd")
const HOLD = preload("res://scripts/hold.gd")   # giro/inclinação do tronco no banco do veículo (vyaw_xf)
var _hp_c := COFRE.cifra(100.0)
var _boost_c := COFRE.cifra(0.0)
var _down_c := COFRE.cifra(100.0)
var _imortal_c := COFRE.cifra(0.0)
var _prot_c := COFRE.cifra(0.0)
var _cofre_on := false       # inscrito no cofre (cofre_recifra): daí em diante quem grava confere a cópia antes
var hp := 100.0:             # vida
	set(v):
		if _cofre_on:
			COFRE.antes(hp, _hp_c, "vida")
		hp = v
		_hp_c = COFRE.cifra(hp)
var boost := 0.0:            # energia (bebida/analgésico): cura devagar enquanto dura
	set(v):
		if _cofre_on:
			COFRE.antes(boost, _boost_c, "energia")
		boost = v
		_boost_c = COFRE.cifra(boost)
var dead := false
var protegido := false:      # (Contra online) esperando a 1ª rodada: não leva dano (contra.gd); no cofre como o imortal
	set(v):
		if _cofre_on:
			COFRE.antes(1.0 if protegido else 0.0, _prot_c, "protegido")
		protegido = v
		_prot_c = COFRE.cifra(1.0 if protegido else 0.0)
var no_auto := {}            # itens que o próprio jogador soltou: a coleta automática não pega de volta
var using := ""              # item de cura em uso
var fuel_veh = null          # galão: o veículo sendo abastecido
var tire_job := {}           # pneu: {"v": carro, "w": roda} sendo trocado (ajoelhado do lado da roda)
var use_t := 0.0
var use_len := 1.0
var toss_t := -1.0           # depois do energético: jogando a lata vazia no chão (s); -1 = não
var tossed := false          # a lata já saiu da mão
const TOSS_LEN := 0.6
const TOSS_REL := 0.33       # quando a lata sai da mão
var _shake := 0.0
var stun := 0.0              # atordoado (0..1): quanto da tela está branca (scripts/flash_fx.gd)
const FLASH_FX = preload("res://scripts/flash_fx.gd")
var _flash: CanvasLayer
var immortal := false:       # campo de treino: ninguém morre
	set(v):
		if _cofre_on:
			COFRE.antes(1.0 if immortal else 0.0, _imortal_c, "imortal")
		immortal = v
		_imortal_c = COFRE.cifra(1.0 if immortal else 0.0)
var sem_queda := false       # ilha de espera: cair de qualquer altura não machuca (cama elástica, farol, mirante)
var respawn_cb: Callable     # Vila de Treino: renascer em vez de voltar ao lobby
var hurt_cb: Callable        # HUD: tela vermelha ao levar dano
var hit_from: Array = []     # HUD: de onde vieram os tiros que me acertaram [{"p": posição do atirador, "t": hora}]

## um tiro me acertou vindo de "src" (o HUD mostra a direção por um tempo)
func mark_hit(src: Vector3) -> void:
	var now := Time.get_ticks_msec() * 0.001
	for e in hit_from:
		if (e.p as Vector3).distance_to(src) < 3.0:
			e.p = src
			e.t = now
			return
	hit_from.append({"p": src, "t": now})
	if hit_from.size() > 6:
		hit_from.pop_front()
var death_cb: Callable       # partida: morreu (mostra o fim de partida em vez de voltar direto ao lobby)
var killer := ""             # quem derrubou: "nome|arma" (bot) ou "zona"
var downer := ""             # quem me derrubou (caído): "nome|arma" na hora da queda — fica com o abate se eu morrer
var fin := ""                # quem acabou comigo caído ("nome|arma"): só assistência — o abate é de quem me derrubou
                             # caído sem ninguém acabar (sangrando, gás, equipe toda caída)
var bot_ms := -999999        # último golpe de um bot em mim (ms): bot que acaba comigo não dá abate a jogador nenhum
## caído (modos em equipe): em vez de morrer cai ferido se ainda tem parceiro de pé; sangra até morrer
var knock_cb: Callable       # () -> bool: pode cair em vez de morrer?
var feed_cb: Callable        # (só derrubou?) — chat de abates: o jogador caiu/morreu
var credit_cb: Callable      # (online) morri: decide quem fica com o abate antes do chat de abates (match_net.gd)
var downed := false
var down_hp := 100.0:
	set(v):
		if _cofre_on:
			COFRE.antes(down_hp, _down_c, "vida caído")
		down_hp = v
		_down_c = COFRE.cifra(down_hp)
var knocks := 0              # quantas vezes caiu (cada vez sangra mais rápido)
var revive_p := 0.0          # sendo reanimado (0..1); enquanto isso não sangra
var reviving: Node3D = null  # estou reanimando alguém (fico parado)
const DOWN_SPEED := 0.75
## emote tocando (scripts/emotes.gd): parado, sem arma; mexer o analógico, pular, atirar, mirar, agachar,
## curar ou levar dano interrompe; no fim volta suave para a pose normal e a arma volta para a mão
var emote := ""
var emote_t := 0.0
var _emote_len := 0.0
var _emote_slot := -1
# veículos e corda (Torre Zênite)
var used := {}                # itens usados na partida (missões)
var veh = null               # buggy/helicóptero onde estou sentado
var veh_seat := 0            # 0 = motorista/piloto, 1 = passageiro
var _pas_turn := 0.0          # (antigo: o corpo inteiro girava no banco; agora só o tronco gira, veh_tw)
## armas nos veículos: cada veículo diz o que cada banco pode (arm_cfg); aqui ficam o estado e as regras
var veh_out := false          # carro: passageiro com o corpo para fora da janela (só assim usa armas)
var veh_door := false         # helicóptero, banco de trás: a porta do próprio lado aberta (armas, granadas, 1ª pessoa)
var veh_tw := 0.0             # giro do tronco no banco (rad, + = para a esquerda) em volta da frente do tronco (veh_tb)
var veh_tb := 0.0             # para onde o tronco fica virado na pose do banco (rad em volta da frente do banco)
var veh_ln := 0.0             # carro, corpo para fora: o tronco tomba para a janela depois do giro (rad, cfg "ln")
var veh_rel := 0.0            # armado no banco: para onde mira em volta da frente do banco, já presa na faixa (rad; vai na rede, "pg")
var _veh_cam := Vector3.ZERO  # carro com o corpo para fora: a câmera vai com o peito (senão fica dentro do carro)
var _veh_lado := -1.0         # garupa/planador olhando para a frente (fora da faixa): o lado em que o tronco fica
var _veh_slot := -1          # arma que estava na mão (volta ao descer)
var _look_idle := 9.0        # tempo sem mexer a câmera (no veículo ela volta para trás dele sozinha)
var _ap_t := 0.0             # próxima passada da coleta automática
var rope := {}               # subindo/descendo a corda: {a, b, out, face, up, y}
var seat := {}               # sentado num banco da ilha: {at: Transform3D (pé do corpo, virado para a frente), out: onde levanta}

var cam_side := 0.5          # câmera atrás do ombro direito (m para o lado)
var cam_h := 1.65            # altura da câmera
var fp := 0.0                # 1 = câmera no olho (mirando com luneta)
var pager_on := false        # pager na mão (pager.gd): câmera em 1ª pessoa, sem atirar
var pager_node: Node3D       # pager.gd (a mão direita do personagem segura ele)
var _skel: Skeleton3D
var _head_i := -1
var _head_mod := Vector3.INF  # cabeça como aparece na tela (com a inclinação do tronco de hold.gd), no espaço do esqueleto
var _head_pose := Transform3D()  # o osso da cabeça inteiro (com o giro) como aparece na tela, no espaço do esqueleto
var _head_f := -10
var _bag_on := 0             # nível da mochila que está nas costas do modelo (mochila.gd)
var _eq_on := Vector2i(-1, -1)  # níveis do capacete e do colete vestidos no modelo (equip.gd)
var sprint := false          # corrida travada (botão de correr do analógico)
## inclinar para o lado (botões de inclinar, inclinar.gd): lean_in é o pedido (-1 esquerda, 0 reto, 1 direita) e lean
## quanto está inclinado agora (-1 a 1): vai até o pedido aos poucos e para antes de o corpo entrar numa parede
var lean_in := 0
var lean := 0.0
var air := Air.NONE          # no avião, em queda livre ou de paraquedas
var drop                     # o avião (enquanto está dentro dele)
var chute: Node3D
var air_t := 0.0             # tempo desde que saltou / abriu o paraquedas
var ledge := false           # queda livre saindo de um lugar alto (não do avião): sem abrir, machuca ou mata
var asa: Node                # a asa de planar presa no esqueleto (asa.gd); criada na primeira vez que abre
var asa_vento: AudioStreamPlayer   # o vento rasgando no tecido da asa
var pouso_asa := 0.0         # no pouso de três apoios da asa (a arma fica nas costas até levantar: gun.gd)
var _wturn := 0.0            # curva da asa (-1 esquerda .. 1 direita), suavizada
var _wslide := Vector3.ZERO  # escorregando no chão depois do pouso da asa
var _wflare := false         # chegando no chão: o corpo levanta e freia
var _wsprint := false        # estava com a corrida travada quando a asa abriu (volta no pouso)
var _wpreso := 0.0           # tempo planando sem sair do lugar (preso num canto)
var _wwall := 0.0            # parede na frente há pouco (freando encostado nela)
var follow_on := false       # seguindo o líder do salto (salto_lider.gd): o corpo vai sozinho, o analógico não mexe
var follow_tgt := Vector3.ZERO   # o meu lugar na formação, do lado do líder
var follow_vel := Vector3.ZERO   # velocidade do líder
var follow_rot := 0.0            # para onde o líder está virado
var _fall_v := 0.0           # velocidade de queda antes de tocar o chão (no ar)
var vlt := {}                # pulando um obstáculo (mureta, janela): caminho e tempo; vazio = não
var _gh := -1000.0           # altura do chão embaixo (medida de vez em quando)
var _gh_t := 0.0
var wind: AudioStreamPlayer
var flutter: AudioStreamPlayer
var yaw := 0.0
var free_yaw := 0.0          # olhadinha: a câmera vira para o lado sem virar o personagem (limite: não olha para trás)
var free_on := false
const FREE_MAX := 1.75
var pitch := -0.18
## bandagem na 1ª pessoa: a cabeça abaixa para olhar o braço que está sendo enrolado (só a câmera: a mira e o pitch
## do jogador não mudam, e volta sozinha no fim)
var look_dn := 0.0
const LOOK_BAND := 0.7        # quanto a câmera abaixa (rad)
var stance := Stance.STAND
var crouch := false          # (compatibilidade)
var busy := 0.0              # deitando/levantando: não anda
var mount_t := 0.0           # montando o escudo de campo (1ª pessoa, parado)
var model: Node3D
var ap: AnimationPlayer
var cam: Camera3D
var arm: SpringArm3D
var shape: CapsuleShape3D
var col: CollisionShape3D
var sfx: AudioStreamPlayer3D
var feet: AudioStreamPlayer3D      # passos
var gear: AudioStreamPlayer3D      # roupa balançando na corrida
var _step_anim := ""
var _step_ph := 0.0
var _cur_anim := ""
var fling_t := 0.0           # atropelado: voando (s desde a batida); 0 = não
var fling_v := Vector3.ZERO
var fling_end_ms := 0
var tp_n := 0                # quantas vezes o jogo mudou o jogador de lugar de propósito (renascer, praia, pager):
                             # vai no estado da partida (a vigia dos outros não confunde com teleporte, vigia_partida.gd)
var _fl_dmg := 0.0
var _fl_by := ""
var _fl_bn := 0
var _tumble := 0.0
var _mpos := Vector3.ZERO
var _snd := {}
var _last_ph := 0.0
var _last_crawl := -1
var _air := 0.0              # tempo no ar
var _jumped := false
var _land := 0.0             # tempo da aterrissagem ainda tocando
## pulo: depois de aterrissar o corpo precisa de um tempo para pular de novo; pulos seguidos (sem parar no
## chão) cansam: cada um sai mais baixo e o próximo demora mais. Assim ninguém fica pulando sem parar
const JUMP_CD := 0.5         # tempo no chão até poder pular de novo
const JUMP_CD_TIRED := 1.0   # do 3º pulo seguido em diante
const HOP_CHAIN := 1.0       # pulou de novo até esse tempo depois de aterrissar: é pulo seguido
const COYOTE := 0.12         # o pé acabou de sair do chão (degrau, rampa) sem pular: ainda dá para pular
const LAND_SLOW := 0.4       # aterrissou de um pulo andando/correndo: perde embalo e retoma nesse tempo
var _jump_cd := 0.0
var _hops := 0               # pulos seguidos
var _ground_t := 9.0         # tempo no chão desde a última aterrissagem
var _land_slow := 0.0

func _ready() -> void:
	call_deferred("_flash_make")
	COFRE.vigiar(self)                  # anti-trapaça: a guarda confere vida, colete, balas (cofre.gd)
	floor_snap_length = 0.45            # desce escada/rampa colado nos degraus (sem pulinhos)
	floor_max_angle = deg_to_rad(48.0)
	col = CollisionShape3D.new()
	shape = CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	col.shape = shape
	col.position.y = 0.9
	add_child(col)
	model = DZChar.make(DZChar.mine())
	add_child(model)
	load("res://scripts/outfit.gd").apply_all(model)
	ap = model.get_node_or_null("DZAnim")
	# câmera atrás do ombro direito
	arm = SpringArm3D.new()
	arm.spring_length = 3.4
	arm.position = Vector3(0, 1.65, 0)
	arm.margin = 0.2
	arm.add_excluded_object(get_rid())
	add_child(arm)
	cam = Camera3D.new()
	cam.position = Vector3(0.55, 0, 0)
	cam.fov = 70.0
	cam.far = 600.0
	arm.add_child(cam)
	cam.make_current()
	sfx = AudioStreamPlayer3D.new()
	sfx.unit_size = 6.0
	sfx.max_distance = 40.0
	sfx.position.y = 0.3
	sfx.max_polyphony = 3
	add_child(sfx)
	feet = AudioStreamPlayer3D.new()
	feet.unit_size = 5.0
	feet.max_distance = 45.0
	feet.position.y = 0.05
	add_child(feet)
	gear = AudioStreamPlayer3D.new()
	gear.unit_size = 4.0
	gear.max_distance = 30.0
	gear.position.y = 1.0
	add_child(gear)
	wind = _loop2d("res://assets/sfx/ar/vento.ogg")
	flutter = _loop2d("res://assets/sfx/ar/velame.ogg")
	asa_vento = _loop2d("res://assets/sfx/ar/asa_vento.ogg")
	swim = load("res://scripts/swim.gd").new()
	swim.name = "Nado"
	swim.p = self
	add_child(swim)
	# sons do corpo: rastejar, agachar/levantar, pular, aterrissar, deitar/levantar (ficavam depois de um "return"
	# e nunca carregavam: o pulo e a aterrissagem ficavam mudos e rastejar dava erro a cada puxada)
	for s in [["crawl", 6], ["crouch_down", 2], ["crouch_up", 2], ["jump", 2], ["land", 3]]:
		var L := []
		for i in s[1]:
			L.append(load("res://assets/sfx/%s_%d.wav" % [s[0], i]))
		_snd[s[0]] = L
	_snd["prone_down"] = [load("res://assets/sfx/prone_down.wav")]
	_snd["prone_up"] = [load("res://assets/sfx/prone_up.wav")]
	_snd["asa_abre"] = [load("res://assets/sfx/ar/asa_abre.ogg")]
	_snd["asa_pouso"] = [load("res://assets/sfx/ar/asa_pouso.ogg")]

## natação (swim.gd)
var swim: Node
func swimming() -> bool:
	return swim != null and swim.active

func _loop2d(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	p.stream = st
	p.volume_db = -80.0
	add_child(p)
	return p

## gira a câmera com o dedo. no_tiro: o dedo começou no botão de atirar (o arraste leva o tiro de um ponto ao outro)
func look(dx: float, dy: float, no_tiro := false) -> void:
	_look_idle = 0.0
	# sensibilidade das configurações (70 = 1x): a "atirando" vale no arraste do botão de atirar e enquanto o gatilho
	# está apertado (atirando pelo botão auxiliar); a da tela no resto
	var S: Dictionary = Game.settings
	var atirando: bool = no_tiro or (gun != null and gun.trigger)
	var k := maxf(1.0, float(S.get("sens_fire" if atirando else "sens", 70))) / 70.0
	if gun and gun.ads:
		# mirando: mais devagar quanto maior o zoom da mira (a mesma sensibilidade vale para todas)
		k *= 0.5 / maxf(1.0, gun.zoom() * 0.6)
	yaw -= dx * 0.0042 * k
	pitch = clampf(pitch - dy * 0.0032 * k, -1.1, 0.7)

func jump() -> void:
	if not seat.is_empty():
		stand_up()                    # sentado: pular = levantar
		return
	if emote != "":
		stop_emote()
	if air == Air.PLANE:
		leap()
		return
	if air == Air.FALL:
		open_chute()
		return
	if air != Air.NONE or busy > 0.0 or dead or downed or reviving:
		return
	if swimming():
		swim.jump()
		return
	var on_floor := is_on_floor()
	if stance == Stance.STAND:
		if _jumped or _jump_cd > 0.0:
			return                    # já no ar ou acabou de aterrissar: o toque não vale (nem fica guardado)
		if not on_floor and _air > COYOTE:
			return                    # caindo: sem pulo no ar
	cancel_use()
	if stance != Stance.STAND:
		set_stance(Stance.STAND)      # pular agachado/deitado = levantar
		return
	lean_in = 0                       # pulou: volta o corpo para o meio
	if on_floor and _try_vault():
		return
	_hops = _hops + 1 if _ground_t < HOP_CHAIN else 1
	velocity.y = JUMP * (1.0 - 0.12 * float(clampi(_hops - 1, 0, 2)))   # 1º pulo inteiro; seguidos, mais baixos
	_jumped = true
	_land = 0.0
	_force_anim("JumpUp", 0.06)
	_sound("jump", -2.0)
	_footstep(-4.0, 1.0)            # o pé empurra o chão

func toggle_crouch() -> void:
	if not seat.is_empty() or air == Air.WING:
		return
	if emote != "":
		stop_emote()
	if busy > 0.0 or downed or swimming():
		return
	set_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH)

func toggle_prone() -> void:
	if not seat.is_empty() or air == Air.WING:
		return
	if emote != "":
		stop_emote()
	if busy > 0.0 or downed or swimming():
		return
	set_stance(Stance.STAND if stance == Stance.PRONE else Stance.PRONE)

## trava/destrava a corrida (botão de correr do analógico); agachado ou deitado, levanta para correr
func set_sprint(on: bool) -> void:
	if on == sprint or (on and (air != Air.NONE or downed or not seat.is_empty())):
		return
	sprint = on
	if on and stance != Stance.STAND:
		set_stance(Stance.STAND)
		sprint = true

## pode inclinar agora? Em pé ou agachado, no chão e a pé, sem correr, sem pular e sem estar usando nada
func lean_ok() -> bool:
	return air == Air.NONE and veh == null and seat.is_empty() and rope.is_empty() and vlt.is_empty() \
		and not dead and not downed and reviving == null and emote == "" and using == "" and fling_t <= 0.0 \
		and not pager_on and stance != Stance.PRONE and busy <= 0.0 and not _jumped \
		and not (sprint and stance == Stance.STAND) and not swimming()

## botão de inclinar (d: -1 esquerda, 1 direita). Tocar: inclina, outro toque volta; tocar o outro lado troca de lado.
## Correndo, para de correr e inclina
func toggle_lean(d: int) -> void:
	if sprint:
		set_sprint(false)
	if emote != "":
		stop_emote()
	lean_in = 0 if (lean_in == d or not lean_ok()) else clampi(d, -1, 1)

## segurando o botão (modo Segurar): inclina enquanto segura (d = 0: soltou)
func hold_lean(d: int) -> void:
	if d != 0 and sprint:
		set_sprint(false)
	lean_in = clampi(d, -1, 1) if (d == 0 or lean_ok()) else 0

## a cada quadro: o pedido cai se não dá mais para inclinar (correu, deitou, pulou, entrou num carro, caiu...) e a
## inclinação anda até ele, só até onde cabe do lado (parede encostada)
var _lean_room := 1.0
var _lean_v := 0.0             # velocidade da inclinação (INCL.suave)
func _lean_tick(dt: float) -> void:
	if lean_in != 0 and not lean_ok():
		lean_in = 0
	if lean_in == 0 and lean == 0.0:
		_lean_v = 0.0
		return
	var alvo := float(lean_in)
	if lean_in != 0:
		_lean_room = _lean_space(lean_in)
		alvo *= _lean_room
	elif lean != 0.0:
		# voltando para o meio: também não entra numa parede (andou para perto dela inclinado)
		_lean_room = _lean_space(1 if lean > 0.0 else -1)
		if absf(lean) > _lean_room:
			lean = signf(lean) * _lean_room
	var sv := INCL.suave(lean, alvo, _lean_v, dt)
	lean = sv.x
	_lean_v = sv.y
	if lean_in != 0 and lean * float(lean_in) > _lean_room:
		lean = float(lean_in) * _lean_room        # a parede chegou perto: não entra nela
		_lean_v = 0.0
	if absf(lean) < 0.002 and lean_in == 0:
		lean = 0.0
		_lean_v = 0.0

## quanto do lado "d" cabe inclinar (0 a 1): do meio do corpo, na altura da cabeça e do ombro, um raio para o lado mede
## onde está a parede; a cabeça e o ombro param antes dela
const LEAN_H := [[1.6, 1.38], [1.12, 0.92]]       # cabeça e ombro (m acima dos pés), em pé e agachado
func _lean_space(d: int) -> float:
	if not is_inside_tree():
		return 1.0
	var st := clampi(int(stance), 0, 1)
	var rot := model.rotation.y
	var sd := INCL.lado(rot) * float(d)
	var k := 1.0
	var space := get_world_3d().direct_space_state
	for j in 2:
		var h: float = LEAN_H[st][j]
		var pad: float = 0.17 if j == 0 else 0.27      # meia cabeça / meio ombro, e uma folga
		var full := INCL.desvio(float(d), rot, h, st)
		var lat := absf(full.dot(sd))
		if lat < 0.01:
			continue
		var a := global_position + Vector3(0.0, h, 0.0)
		var hit := space.intersect_ray(_cam_q(0, a, a + sd * (lat + pad)))
		if not hit.is_empty():
			k = minf(k, clampf((a.distance_to(hit.position as Vector3) - pad) / lat, 0.0, 1.0))
	return k

func set_stance(s: Stance) -> void:
	if s == stance:
		return
	if s != Stance.STAND:
		sprint = false                 # agachar/deitar para a corrida
	var was := stance
	stance = s
	crouch = s == Stance.CROUCH
	if s == Stance.PRONE:
		busy = T_DOWN
		_force_anim("GoProne", 0.15)
		_sound("prone_down", 0.0)
	elif was == Stance.PRONE:
		busy = T_UP
		_force_anim("GetUp", 0.1)
		_sound("prone_up", 0.0)
	elif s == Stance.CROUCH:
		_sound("crouch_down", -1.0)
	else:
		_sound("crouch_up", -2.0)
	_shape_for(s)

## cápsula de colisão de cada postura (deitado fica baixa para passar embaixo de coisas)
func _shape_for(s: Stance) -> void:
	var h: float = [1.8, 1.25, 0.7][s]
	var r: float = [0.35, 0.35, 0.33][s]
	shape.radius = r
	shape.height = maxf(h, r * 2.0)
	col.position.y = shape.height * 0.5

func _physics_process_dz(dt: float) -> void:
	if not free_on and free_yaw != 0.0:
		free_yaw = move_toward(free_yaw, 0.0, dt * 5.0)     # soltou: volta para a frente
	var ldn := LOOK_BAND if (using == "bandagem" and hands_fp()) else 0.0
	if look_dn != ldn:
		look_dn = ldn if absf(look_dn - ldn) < 0.002 else lerpf(look_dn, ldn, 1.0 - exp(-dt * 5.0))
	_lean_tick(dt)
	# inclinado: a imagem tomba um pouco para o lado (mais com a câmera no olho)
	arm.rotation = Vector3(maxf(pitch - look_dn, -1.25), yaw + free_yaw, -lean * lerpf(0.05, 0.2, fp))
	mount_t = maxf(0.0, mount_t - dt)
	_jump_cd = maxf(0.0, _jump_cd - dt)
	_land_slow = maxf(0.0, _land_slow - dt)
	pouso_asa = maxf(0.0, pouso_asa - dt)
	_combat_tick(dt)
	if fling_t > 0.0:
		_fling_process(dt)
		return
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= GRAVITY * dt
		move_and_slide()
		return
	if not seat.is_empty():
		_seat_process(dt)
		return
	if veh != null:
		_veh_process(dt)
		return
	if not rope.is_empty():
		_rope_process(dt)
		return
	if not vlt.is_empty():
		_vault_process(dt)
		return
	# caiu embaixo do mapa (buraco na colisão): volta para cima do chão na hora (antes ficava preso no "limbo",
	# nadando embaixo da cidade, e a cada rodada nova do Contra Squad era puxado de volta para baixo do chão)
	_vazio_t -= dt
	if _vazio_t <= 0.0:
		_vazio_t = 0.25
		if air == Air.NONE and is_on_floor() and global_position.y > -0.5 and not (swim and swim.active):
			_chao_ok = global_position          # último chão firme (para onde volta se cair embaixo do mapa)
		elif air != Air.PLANE and _no_vazio():
			_resgate_vazio()
	if air != Air.NONE:
		_air_process(dt)
		return
	if downed or reviving:
		_down_process(dt)
		return
	if emote != "":
		_emote_process(dt)
		return
	if swim and swim.check():
		swim.process(dt)
		_ground_cam(dt, false)
		return
	var aiming: bool = gun != null and gun.ads
	var f := Vector3(sin(yaw), 0, cos(yaw)) * -1.0
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var running := sprint and stance == Stance.STAND
	var dir := (r * move_in.x + f * move_in.y)
	if running:
		# corrida travada: corre para onde a câmera olha; no modo Manual o analógico ainda escolhe a direção
		if int(Game.settings.get("run_mode", 1)) == 0 and move_in.length() > 0.2:
			dir = (r * move_in.x + f * move_in.y).normalized()
		else:
			dir = f
	if dir.length() > 1.0:
		dir = dir.normalized()
	busy = maxf(0.0, busy - dt)
	var sp := SPEED_ARMED if gun != null and gun.has_weapon() else SPEED
	if stance == Stance.CROUCH:
		sp = CROUCH_SPEED
	elif stance == Stance.PRONE:
		sp = CRAWL_SPEED
	elif not running:
		# andando: mais rápido quanto mais o analógico é empurrado (sem travar não corre)
		var amt := minf(move_in.length(), 1.0)
		sp = lerpf(WALK_MIN, WALK_MAX, smoothstep(0.12, 0.92, amt))
		if dir.length() > 0.05:
			dir = dir.normalized()
	if busy > 0.0:
		dir = Vector3.ZERO
	if pager_on:
		sp = minf(sp, WALK_MAX * 0.6)                                   # mexendo no pager: só anda devagar
		if running:
			set_sprint(false)
			running = false
	var leaning := absf(lean) > 0.05 or lean_in != 0
	if using != "" or aiming or leaning:
		if using == "pneu":
			sp = 0.0                                                    # trocando o pneu: ajoelhado, não anda
		elif using != "":
			sp = minf(sp, WALK_MAX * 0.55)                              # curando: só anda devagar
		elif stance == Stance.STAND:
			# mirando: passo tático lento; para trás ainda mais devagar
			var back := -dir.dot(f)
			sp = minf(sp, lerpf(AIM_SPEED, AIM_BACK, smoothstep(0.2, 0.8, back)) * lerpf(0.55, 1.0, minf(move_in.length(), 1.0)))
		else:
			sp = minf(sp, WALK_MAX * 0.8)
		if running:
			set_sprint(false)
			running = false
	# deitado: o corpo vira aos poucos para onde vai e só rasteja bem quando já está virado
	var moving := dir.length() > 0.1
	# com a arma apontada o corpo fica virado para a mira (anda de lado/de costas sem girar o corpo)
	var aim_face: bool = gun != null and gun.aim_w > 0.4 and stance != Stance.PRONE and (gun.has_weapon() or gun.throw_key != "" or gun.punching())
	if hands_fp() and stance != Stance.PRONE:
		aim_face = true                      # 1ª pessoa com o item: o corpo acompanha para onde se olha
	if leaning:
		aim_face = true                      # inclinado: o corpo de frente para a mira (inclina para o lado da tela)
	if moving and not aim_face:
		var target := atan2(dir.x, dir.z)
		if stance == Stance.PRONE:
			var diff := angle_difference(model.rotation.y, target)
			model.rotation.y += clampf(diff, -CRAWL_TURN * dt, CRAWL_TURN * dt)
			sp *= clampf(1.2 - absf(diff) / 1.2, 0.15, 1.0)
		else:
			model.rotation.y = lerp_angle(model.rotation.y, target, minf(1.0, dt * 12.0))
	# com a arma apontada o corpo fica virado para onde a mira está (anda de lado/de costas)
	if aim_face:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(f.x, f.z), minf(1.0, dt * 14.0))
	# abastecendo parado: o corpo fica de lado, com o veículo à direita (o bico do galão aponta para ele: gun.gd)
	elif using == "galao" and not moving and fuel_veh != null and is_instance_valid(fuel_veh):
		var tv: Vector3 = (fuel_veh as Node3D).global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(tv.x, tv.z) + PI * 0.42, minf(1.0, dt * 6.0))
	# trocando o pneu: de frente para a roda
	elif using == "pneu" and not tire_job.is_empty() and is_instance_valid(tire_job.v):
		var tw: Vector3 = ((tire_job.v._wheels as Array)[int(tire_job.w)] as Node3D).global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(tw.x, tw.z), minf(1.0, dt * 8.0))
	if _land_slow > 0.0:
		sp *= 1.0 - 0.35 * (_land_slow / LAND_SLOW)       # aterrissou de um pulo: perde embalo e retoma
	velocity.x = dir.x * sp
	velocity.z = dir.z * sp
	if _wslide != Vector3.ZERO:
		# pouso da asa: o corpo ainda escorrega um pouco no chão
		velocity.x += _wslide.x
		velocity.z += _wslide.z
		_wslide = _wslide.move_toward(Vector3.ZERO, WING_SLIDE * dt)
	# trocando o pneu: vai sozinho para o lado da roda (de frente para ela, a um braço de distância)
	if using == "pneu" and not tire_job.is_empty() and is_instance_valid(tire_job.v):
		var to := _tire_spot() - global_position
		to.y = 0.0
		if to.length() > 0.06:
			var vv := to * 5.0
			if vv.length() > 2.2:
				vv = vv.normalized() * 2.2
			velocity.x = vv.x
			velocity.z = vv.z
	if not is_on_floor():
		velocity.y -= GRAVITY * dt
	var vy := velocity.y
	_step_up(dt)
	move_and_slide()
	# no ar / aterrissagem
	if is_on_floor():
		if (_jumped or _air > 0.3) and stance != Stance.PRONE:
			_landed(-vy)
		if _jumped or _air > 0.3:
			_ground_t = 0.0
			if _jumped:
				_jump_cd = JUMP_CD_TIRED if _hops >= 3 else JUMP_CD
				_land_slow = LAND_SLOW
		else:
			_ground_t += dt
		_air = 0.0
		_jumped = false
	else:
		_air += dt
		if velocity.y < -6.0 and stance != Stance.PRONE and _queda_alta():
			_wing_open()
			return
	_animate(moving, dir.length(), dt)
	_ground_cam(dt, aiming)
	# coleta automática (configurações → Avançado)
	_ap_t -= dt
	if _ap_t <= 0.0:
		_ap_t = 0.25
		DZAuto.tick(self)
	# não deixa cair no mar para sempre
	if global_position.y < -20:
		_to_beach()

## para onde o jogador quer andar (analógico ou corrida travada), no chão; zero parado
func intent_dir() -> Vector3:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	if sprint and not (int(Game.settings.get("run_mode", 1)) == 0 and move_in.length() > 0.2):
		return f
	return r * move_in.x + f * move_in.y

## câmera no chão: atrás do ombro direito (o personagem fica à esquerda e o meio da tela livre para a
## mira); mirando chega mais perto do ombro; com luneta (2x ou mais) vai para o olho (1ª pessoa) e o
## corpo some da tela. Desce junto com o corpo agachado/deitado.
func _ground_cam(dt: float, aiming: bool) -> void:
	var ch: float = [1.65, 1.2, 0.72][stance]
	var cl: float = [3.4, 3.1, 2.7][stance]
	if downed:
		ch = 1.0
		cl = 3.0
	var side := 0.5
	if aiming:
		cl *= 0.56
		ch += 0.05
		side = 0.68
	var scoped: bool = (aiming and (gun.zoom() >= 2.0 or gun.iron())) or hands_fp()
	fp = move_toward(fp, 1.0 if scoped else 0.0, dt * 6.0)
	if lean != 0.0 and stance != Stance.PRONE:
		# inclinado na 3ª pessoa: a câmera vai para o lado da inclinação (para a esquerda passa para trás do ombro
		# esquerdo: dá para ver da quina da esquerda) e desce um pouco com a cabeça
		var al := absf(lean)
		side = lerpf(side, signf(lean) * (0.3 + side * 0.7), smoothstep(0.0, 1.0, al))
		ch -= 0.03 * al
	var k := minf(1.0, dt * 6.0)
	cam_side = lerpf(cam_side, side, k)
	cam_h = lerpf(cam_h, ch, k)
	arm.spring_length = lerpf(arm.spring_length, cl * (1.0 - smoothstep(0.0, 1.0, fp)), minf(1.0, dt * (14.0 if scoped else 6.0)))
	_place_arm()
	# curando/pager: câmera no olho, mas o corpo continua (as mãos do próprio personagem aparecem na frente)
	var irons: bool = gun != null and (gun.iron() or gun.iron_w > 0.01)
	model.visible = (fp < 0.6 or hands_fp() or irons) and not vanished
	_cam_near(0.02 if irons or hands_fp() else 0.05)

## plano de perto da câmera: só manda ao mudar (cada envio refazia a projeção no servidor de desenho a cada quadro)
func _cam_near(v: float) -> void:
	if not is_equal_approx(cam.near, v):
		cam.near = v

## câmera a menos de 45 cm da cabeça (o cabelo ficaria na frente da tela)
func cam_near_head() -> bool:
	if _skel_get() == null or cam == null or not model.visible or _head_i < 0:
		return false
	return cam.global_position.distance_to(_head_world() + Vector3(0, 0.1, 0)) < 0.45

func _skel_get() -> Skeleton3D:
	if _skel == null:
		_skel = DZAnim.find_skeleton(model)
		if _skel != null:
			_head_i = _skel.find_bone("Head")
			_skel.skeleton_updated.connect(_on_skel_updated)
	return _skel

func _on_skel_updated() -> void:
	if _head_i >= 0:
		_head_pose = _skel.get_bone_global_pose(_head_i)
		_head_mod = _head_pose.origin
		_head_f = Engine.get_process_frames()

## cabeça no mundo como ela aparece na tela. Mirando para baixo o tronco inclina para a frente (hold.gd) e a cabeça vai
## junto: a câmera no olho tem de ir com ela, senão fica para trás e o pescoço e as costas tampam a mira
func _head_world() -> Vector3:
	if Engine.get_process_frames() - _head_f <= 2 and _head_mod.is_finite():
		return _skel.global_transform * _head_mod
	return _skel.global_transform * _skel.get_bone_global_pose(_head_i).origin

## usando um consumível ou com o pager na mão: 1ª pessoa com os braços do personagem.
## Energético, analgésico, bandagem e Primeiro Socorros ficam na 3ª pessoa (a animação deles também existe na 1ª, para quando o jogo
## ganhar a câmera de 1ª pessoa)
const USE_TP := ["energetico", "analgesico", "bandagem", "galao", "pneu", "socorros"]
func hands_fp() -> bool:
	return (pager_on or (using != "" and not (using in USE_TP)) or mount_t > 0.0) and veh == null and air == Air.NONE and not downed and not dead

## posição do braço da câmera (sem atraso ao girar): ombro direito, ou o olho com a luneta
func _place_arm() -> void:
	var rr := Vector3(cos(yaw), 0, -sin(yaw))
	var shoulder := Vector3(rr.x * cam_side, cam_h, rr.z * cam_side) + _veh_cam
	var p := shoulder if fp <= 0.001 else shoulder.lerp(_eye_local() + _olho_firme(), smoothstep(0.0, 1.0, fp))
	arm.position = _cam_keep_out(p)
	_cam_ray_clamp()

## Mirando com a mira de ferro, a holográfica ou a luneta (câmera no olho) a mira não balança sozinha: o olho seguia a
## cabeça da animação, que anda com a respiração parada (até uns 8 cm para o lado) e com o passo andando (uns 6 cm para
## cima e para baixo de lado). O ponto da animação pura (o esqueleto fora do sinal de atualização, sem os modificadores)
## que a câmera usa (o olho direito na mira de ferro e na holográfica, a cabeça na luneta) é trocado por um ponto firme
## preso ao corpo. Parado e sem mexer a mira ele não anda; andando ou mexendo a mira ele vai devagar para o meio do
## balanço (o movimento some no do jogador); agachando, deitando ou se a cabeça sair da folga ele acompanha logo. O que
## vem dos modificadores (o tronco inclinando com a mira para cima e para baixo, o rosto na coronha, os botões de
## inclinar) continua valendo inteiro: isso é o jogador mexendo a mira. Devolve quanto somar ao olho (mundo).
const OLHO_FOLGA := Vector3(0.12, 0.08, 0.12)   # m: para o lado, para cima e para a frente (no giro da câmera)
const OLHO_ACERTO := 2.5                         # s: andando ou mexendo a mira, o ponto firme vai para o meio do balanço
var _olho_s := Vector3.ZERO                      # ponto firme (lado, cima, frente), relativo ao corpo
var _olho_pega := 0.0                            # > 0: acompanhando a animação depois de uma mudança grande
var _olho_on := false
var _olho_modo := -1                             # 0 olho (ferro e holográfica), 1 cabeça (luneta)
var _olho_st := -1                               # postura (agachou ou deitou: acompanha na hora)
var _olho_vista := Vector2.ZERO                  # giro e inclinação do quadro anterior (o jogador mexendo a mira)
var _olho_f := -1                                # quadro da última conta (chamado duas vezes no quadro: conta uma)
func _olho_firme() -> Vector3:
	var mira: bool = gun != null and gun.ads and (gun.iron() or gun.zoom() >= 2.0)
	var on: bool = fp > 0.001 and air == Air.NONE and veh == null and not downed and not dead and not hands_fp() \
		and (mira or _olho_on) and _skel_get() != null and _head_i >= 0
	if not on:
		_olho_on = false
		return Vector3.ZERO
	var rr := Vector3(cos(yaw), 0, -sin(yaw))
	var ff := Vector3(-sin(yaw), 0, -cos(yaw))
	var modo := 0 if gun.iron() else 1
	var hp: Transform3D = _skel.get_bone_global_pose(_head_i)       # fora do sinal: só a animação
	var lp := hp.origin
	if modo == 0:
		lp += hp.basis.orthonormalized() * (EYE_R.get(String(model.get_meta("ch", "m")), EYE_R["m"]) as Vector3)
	var h: Vector3 = _skel.global_transform * lp - global_position
	var a := Vector3(h.dot(rr), h.y, h.dot(ff))
	var f := Engine.get_process_frames()
	var dt := get_process_delta_time() if f != _olho_f else 0.0
	_olho_f = f
	if not _olho_on or modo != _olho_modo:
		_olho_on = true
		_olho_modo = modo
		_olho_s = a
		_olho_pega = 0.0
		_olho_st = stance
		_olho_vista = Vector2(yaw, pitch)
	if mira and dt > 0.0:
		var d := a - _olho_s
		if stance != _olho_st:
			_olho_st = stance
			_olho_pega = 0.5
		if absf(d.x) > OLHO_FOLGA.x or absf(d.y) > OLHO_FOLGA.y or absf(d.z) > OLHO_FOLGA.z:
			_olho_pega = maxf(_olho_pega, 0.3)
		var vista := Vector2(yaw, pitch)
		var mexe: bool = vista.distance_squared_to(_olho_vista) > 1e-8 or move_in != Vector2.ZERO \
			or Vector2(velocity.x, velocity.z).length_squared() > 0.09
		_olho_vista = vista
		if _olho_pega > 0.0:
			_olho_pega -= dt
			_olho_s += d * minf(1.0, dt * 12.0)
		elif mexe:
			_olho_s += d * minf(1.0, dt / OLHO_ACERTO)
	var c := _olho_s - a
	return rr * c.x + Vector3(0.0, c.y, 0.0) + ff * c.z

## O braço da câmera sai do ombro (meio metro para o lado): encostado numa parede, o ombro passava para
## dentro dela (ou para o outro lado de uma parede fina) e a câmera mostrava o outro lado / o miolo da parede.
## Um raio do meio do corpo (que nunca entra na parede) até o ombro diz quanto espaço tem: o ombro chega
## mais para perto do corpo na hora e volta devagar quando a parede sai.
const CAM_PAD := 0.28
var _cam_room := 9.0
func _cam_keep_out(p: Vector3) -> Vector3:
	var c := Vector3(0.0, p.y, 0.0)
	var off := Vector3(p.x, 0.0, p.z)
	var d := off.length()
	if d < 0.02 or not is_inside_tree():
		_cam_room = 9.0
		return p
	var a := to_global(c)
	var q := _cam_q(0, a, to_global(c + off * ((d + CAM_PAD) / d)))
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var room := d
	if not h.is_empty():
		room = maxf(0.0, a.distance_to(h.position as Vector3) - CAM_PAD)
	if room < _cam_room:
		_cam_room = room
	else:
		_cam_room = minf(room, _cam_room + get_process_delta_time() * 1.5)
	return p if _cam_room >= d else c + off * (_cam_room / d)

func _cam_ex() -> Array:
	return [get_rid()] if veh == null or not veh.has_method("get_rid") else [get_rid(), veh.get_rid()]

## as duas consultas de raio da câmera (0 = do corpo para o lado, 1 = do ombro para trás) reaproveitadas a cada
## quadro: a lista do que o raio ignora (você e o veículo) só é refeita quando o veículo muda
var _cq: Array[PhysicsRayQueryParameters3D] = [PhysicsRayQueryParameters3D.new(), PhysicsRayQueryParameters3D.new()]
var _cq_v := PackedInt64Array([-1, -1])
func _cam_q(i: int, a: Vector3, b: Vector3) -> PhysicsRayQueryParameters3D:
	var q := _cq[i]
	var k: int = veh.get_instance_id() if veh != null and veh.has_method("get_rid") else 0
	if _cq_v[i] != k:
		_cq_v[i] = k
		q.exclude = _cam_ex()
	q.from = a
	q.to = b
	return q

## E do ombro para trás: um raio até onde a câmera ficaria encurta o braço antes de ela passar para o outro
## lado de uma parede ou telhado. (O teste do SpringArm3D ignora a malha inteira do prédio quando a câmera
## começa encostada em qualquer face dela, e aí atravessava o telhado em sótão e debaixo de escada.)
func _cam_ray_clamp() -> void:
	if arm.spring_length < 0.3 or not is_inside_tree():
		return
	var a := arm.global_position
	var back := arm.global_basis.z.normalized()
	var q := _cam_q(1, a, a + back * (arm.spring_length + CAM_PAD))
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty():
		arm.spring_length = maxf(0.0, a.distance_to(h.position as Vector3) - CAM_PAD)

## olho direito no espaço do osso da cabeça (cm, como o esqueleto): no masculino é o osso do olho; na feminina é o olho
## direito dela com a mesma distância até a frente do rosto que o masculino (1,7 cm, medida na malha)
const EYE_R := {"m": Vector3(10.92, 6.70, -3.19), "f": Vector3(11.54, 6.74, -3.48)}
## olho direito no mundo, como aparece na tela (com a cabeça encolhida a escala sai, só o giro conta)
func _eye_r_world() -> Vector3:
	var hp: Transform3D = _head_pose if Engine.get_process_frames() - _head_f <= 2 else _skel.get_bone_global_pose(_head_i)
	var e: Vector3 = EYE_R.get(String(model.get_meta("ch", "m")), EYE_R["m"])
	return _skel.global_transform * (hp.origin + hp.basis.orthonormalized() * e)

## olho do personagem (um pouco à frente da cabeça), no espaço do jogador
func _eye_local() -> Vector3:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	if _skel_get() != null and _head_i >= 0:
		var hp3 := _head_world()
		if gun != null and gun.iron() and not hands_fp():
			# mira de ferro: no olho direito, então a arma passa pela maçã do rosto direita com o rosto encostado na
			# coronha (hold.gd cheek), e não por dentro do pescoço
			return _eye_r_world() - global_position
		if hands_fp() or veh_fp():
			# com o item nas mãos (ou na porta do helicóptero) a câmera fica no lugar da cabeça (encolhida em hold.gd): os braços alcançam a frente.
			# Olhando para baixo o olho gira com a cabeça (vai para a frente e desce) e o pescoço fica fora da tela
			var dn := maxf(0.0, look_dn - pitch)
			return hp3 - global_position + fwd * (0.03 * cos(dn) + 0.07 * sin(dn)) + Vector3(0, 0.07 * cos(dn) - 0.03 * sin(dn), 0)
		return hp3 - global_position + fwd * 0.16 + Vector3(0, 0.07, 0)
	return Vector3(0, [1.6, 1.15, 0.45][stance], 0) + fwd * 0.2

# ---------------- avião, queda livre e paraquedas ----------------
## entra no avião (começo da partida): some dentro dele e a câmera fica em volta do avião
func board(d) -> void:
	drop = d
	air = Air.PLANE
	sprint = false
	move_in = Vector2.ZERO
	model.visible = false
	col.disabled = true
	velocity = Vector3.ZERO
	yaw = atan2(-d.dir.x, -d.dir.y) + PI * 0.75     # começa vendo o avião de lado
	pitch = -0.32
	arm.spring_length = 46.0
	cam_h = 4.0
	global_position = d.pos()

## salta do avião (pela rampa de trás)
func leap() -> void:
	if air != Air.PLANE or drop == null:
		return
	var f: Vector3 = drop.forward()
	global_position = drop.pos() - f * 15.0 + Vector3(0, -4.0, 0)
	velocity = f * 28.0 + Vector3(0, -3.0, 0)       # sai com o embalo do avião, que vai passando
	drop.left()
	drop = null
	air = Air.FALL
	air_t = 0.0
	_gh_t = 0.0
	col.disabled = false
	model.visible = true
	model.rotation.y = atan2(f.x, f.z)
	_force_anim("FreeFall", 0.2)
	wind.volume_db = -30.0
	wind.play()
	_sound("jump", -6.0)

## abre o paraquedas (botão ou sozinho perto do chão)
func open_chute() -> void:
	if air != Air.FALL or air_t < 1.0:
		return
	air = Air.CHUTE
	air_t = 0.0
	if chute == null:
		chute = DZChute.new()
		chute.scale = Vector3.ONE * 0.82
		get_parent().add_child(chute)
		chute.skin(preload("res://scripts/veh_skin.gd").equipped("paraquedas"))
	chute.open(model.rotation.y)
	_force_anim("ChuteHang", 0.45)
	var st: AudioStream = load("res://assets/sfx/ar/abre_paraquedas.ogg")
	_play_sfx(st, 0.0, 2.0)
	flutter.volume_db = -30.0
	flutter.play()

# ---------------- pular obstáculo (mureta baixa, janela, parapeito) ----------------
## com o botão de pulo perto de um obstáculo de 45 cm a 1,8 m (os muros do mapa têm 1,5 m acima da calçada para
## esconder quem está agachado, até ~1,75 m do outro lado): apoia as mãos em cima, encolhe as pernas, passa por cima e
## cai do outro lado (o vidro da janela quebra com o corpo passando).
const VLT_T := 0.85
const VLT_KEYS := [[0.0, 0.0], [0.22, 0.04], [0.45, 0.30], [0.62, 0.30], [0.82, 0.16], [1.0, 0.0]]   # quanto o quadril desce no corpo (m)

func vaulting() -> bool:
	return not vlt.is_empty()

func _vray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func _try_vault() -> bool:
	if stance != Stance.STAND or air != Air.NONE or veh != null:
		return false
	var p := global_position
	var f := intent_dir()
	if f.length() < 0.2:
		f = Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	f = Vector3(f.x, 0, f.z).normalized()
	# 1) obstáculo logo à frente, na altura da cintura
	var d0 := -1.0
	for hh in [0.4, 0.62]:
		var h := _vray(p + Vector3(0, hh, 0), p + Vector3(0, hh, 0) + f * 1.3)
		if not h.is_empty() and absf((h.normal as Vector3).y) < 0.5:
			var dd := Vector2((h.position as Vector3).x - p.x, (h.position as Vector3).z - p.z).length()
			if d0 < 0.0 or dd < d0:
				d0 = dd
	if d0 < 0.0:
		return false
	# 2) altura do topo (raio de cima para baixo logo depois da borda)
	var e := p + f * (d0 + 0.12)
	var ht := _vray(Vector3(e.x, p.y + 1.6, e.z), Vector3(e.x, p.y + 0.2, e.z))
	if ht.is_empty():
		# topo acima de 1,6 m: o raio começou dentro do muro; mede de mais alto
		ht = _vray(Vector3(e.x, p.y + 2.0, e.z), Vector3(e.x, p.y + 0.2, e.z))
	if ht.is_empty():
		# parede fina (10-12 cm, janela de trailer/barraco): 12 cm já passou dela; mede no meio da parede
		e = p + f * (d0 + 0.05)
		ht = _vray(Vector3(e.x, p.y + 1.6, e.z), Vector3(e.x, p.y + 0.2, e.z))
		if ht.is_empty():
			return false
	var top: float = (ht.position as Vector3).y
	var hgt := top - p.y
	if hgt < 0.45 or hgt > 1.8:
		return false
	# 3) espaço livre em cima do obstáculo para o corpo encolhido passar
	if not _vray(Vector3(e.x, top + 0.05, e.z), Vector3(e.x, top + 0.95, e.z)).is_empty():
		return false
	# 4) onde o obstáculo acaba (espessura até 1,5 m)
	var d1 := -1.0
	var dd2 := d0 + 0.2
	while dd2 < d0 + 1.6:
		var q2 := p + f * dd2
		var hb := _vray(Vector3(q2.x, top + 0.3, q2.z), Vector3(q2.x, top - 0.3, q2.z))
		if hb.is_empty() or (hb.position as Vector3).y < top - 0.25:
			d1 = dd2
			break
		dd2 += 0.1
	if d1 < 0.0:
		return false
	for hh in [0.18, 0.5, 0.85]:
		var a := Vector3(p.x, top + hh, p.z)
		if not _vray(a, a + f * (d1 + 0.7)).is_empty():
			return false
	# 5) chegada do outro lado: chão (se for alto, termina na altura do obstáculo e cai)
	var land := p + f * (d1 + 0.5)
	var hg := _vray(Vector3(land.x, top + 0.5, land.z), Vector3(land.x, top - 6.0, land.z))
	var ye := top
	if not hg.is_empty() and (hg.position as Vector3).y >= top - 1.6:
		ye = (hg.position as Vector3).y
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = cap
	sq.transform = Transform3D(Basis(), Vector3(land.x, ye + 0.9, land.z))
	sq.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(sq, 1).is_empty():
		return false
	vlt = {"p0": p, "end": Vector3(land.x, ye, land.z), "top": top, "f": f, "t": 0.0}
	cancel_use()
	if emote != "":
		stop_emote()
	col.disabled = true
	velocity = Vector3.ZERO
	model.rotation.y = atan2(f.x, f.z)
	_force_anim("Vault", 0.08)
	_sound("jump", -4.0)
	_footstep(-4.0, 1.0)
	return true

func _vault_process(dt: float) -> void:
	var V := vlt
	V.t = minf(1.0, float(V.t) + dt / VLT_T)
	var u: float = V.t
	var p0: Vector3 = V.p0
	var pe: Vector3 = V.end
	var top: float = V.top
	# anda devagar enquanto sobe apoiando, passa por cima e desce do outro lado
	var sh := 0.2 * smoothstep(0.0, 1.0, u / 0.3) if u < 0.3 else 0.2 + 0.8 * smoothstep(0.0, 1.0, (u - 0.3) / 0.7)
	var hp := _vlt_hip(p0.y + 0.95, top + 0.3, pe.y + 0.95, u)
	var drop := 0.0
	for i in VLT_KEYS.size() - 1:
		var a: Array = VLT_KEYS[i]
		var b: Array = VLT_KEYS[i + 1]
		if u <= float(b[0]):
			drop = lerpf(float(a[1]), float(b[1]), smoothstep(0.0, 1.0, (u - float(a[0])) / (float(b[0]) - float(a[0]))))
			break
	var np := Vector3(lerpf(p0.x, pe.x, sh), hp - 0.95 + drop, lerpf(p0.z, pe.z, sh))
	global_position = np
	velocity = Vector3.ZERO
	var f: Vector3 = V.f
	model.rotation.y = atan2(f.x, f.z)
	if glass:
		glass.touch(np + f * 0.3, f, 1.5, 0.6)
	_ground_cam(dt, false)
	if u >= 1.0:
		vlt = {}
		col.disabled = false
		global_position = pe + Vector3(0, 0.02, 0)
		velocity = f * 2.0
		_air = 0.0
		_jumped = pe.y > top - 0.05     # terminou no alto (caindo do outro lado): segue a queda
		_landed(3.0)

## altura do quadril no mundo: sobe até a borda, passa rente por cima, desce do outro lado
func _vlt_hip(a: float, b: float, c: float, u: float) -> float:
	if u < 0.3:
		return a + (b - a) * smoothstep(0.0, 1.0, u / 0.3)
	if u < 0.65:
		return b + 0.04 * sin((u - 0.3) / 0.35 * PI)
	return b + (c - b) * smoothstep(0.0, 1.0, (u - 0.65) / 0.35)

## dano de queda pela velocidade ao bater no chão (altura equivalente v²/2g): até FALL_SAFE nada;
## FALL_KILL mata quem está sem colete (o colete não segura queda)
func fall_damage(speed: float) -> void:
	var h := speed * speed / (2.0 * GRAVITY)
	if h <= FALL_SAFE or dead or sem_queda:
		return
	var dmg := 100.0 * pow((h - FALL_SAFE) / (FALL_KILL - FALL_SAFE), 1.5)
	hurt(dmg, false, false, true)

## altura até o chão logo embaixo (raio curto), para saber se a queda é alta
func _ledge_height() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position - Vector3(0, 60, 0))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - (h.position as Vector3).y if not h.is_empty() else 60.0

## caindo de um prédio/torre/morro alto: vira queda livre com o botão do paraquedas (o mesmo do salto)
func _ledge_fall() -> void:
	cancel_use()
	if emote != "":
		stop_emote()
	air = Air.FALL
	ledge = true
	air_t = 1.01
	_gh_t = 0.0
	_jumped = false
	_air = 0.0
	_force_anim("JumpAir", 0.3)
	wind.volume_db = -30.0
	wind.play()

# ---------------- asa de planar ----------------
## caindo de um lugar alto: a queda inteira (o que já caiu + o que falta até o chão) machucaria? A cama elástica da
## ilha não conta (lá o pulo é de brincadeira)
func _queda_alta() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position - Vector3(0, 60, 0))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var falta := 60.0
	if not h.is_empty():
		var c = h.collider
		if c is Node and (c as Node).has_meta("pulo"):
			return false
		falta = global_position.y - (h.position as Vector3).y
	return velocity.y * velocity.y / (2.0 * GRAVITY) + falta > WING_MIN

## a asa abre sozinha: os braços e as pernas abrem, o tecido desenrola e pega o ar com um estalo
func _wing_open() -> void:
	cancel_use()
	if emote != "":
		stop_emote()
	_wsprint = sprint
	sprint = false
	if stance != Stance.STAND:
		stance = Stance.STAND
		crouch = false
		_shape_for(Stance.STAND)
	air = Air.WING
	air_t = 0.0
	ledge = false
	_jumped = false
	_air = 0.0
	_land = 0.0
	busy = 0.0
	_wturn = 0.0
	_wflare = false
	_wpreso = 0.0
	_wwall = 0.0
	_wslide = Vector3.ZERO
	_look_idle = 9.0
	fp = 0.0
	model.visible = not vanished
	_cam_near(0.05)
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() > 1.0:
		model.rotation.y = atan2(hv.x, hv.y)     # de frente para onde estava indo
	if asa == null or not is_instance_valid(asa):
		asa = DZAsa.de(model)
	if asa:
		asa.call("abrir")
	_force_anim("WingOpen", 0.12)
	_sound("asa_abre", 0.0)
	wind.volume_db = -30.0
	wind.pitch_scale = 1.0
	wind.play()
	asa_vento.volume_db = -34.0
	asa_vento.play()

## a asa fecha (pousou, caiu na água, foi derrubado, rodada nova)
func _wing_end() -> void:
	if air == Air.WING:
		air = Air.NONE
		air_t = 0.0
		wind.stop()
	_wflare = false
	_wturn = 0.0
	if asa and is_instance_valid(asa):
		asa.call("fechar")
	if asa_vento:
		asa_vento.stop()

## planando: o corpo vai para onde está virado; para os lados faz a curva (o corpo deita para o lado), para a frente
## mergulha (desce e anda bem mais rápido), para trás freia; perto do chão levanta o corpo e freia sozinho
func _wing_process(dt: float) -> void:
	if dead or downed:
		_wing_end()
		return
	var fw := maxf(move_in.y, 0.0)
	var bk := maxf(-move_in.y, 0.0)
	var sd := clampf(move_in.x, -1.0, 1.0)
	if air_t < 0.4:
		var k0 := air_t / 0.4        # abrindo: o analógico vai valendo aos poucos
		fw *= k0
		bk *= k0
		sd *= k0
	_wturn = lerpf(_wturn, sd, minf(1.0, dt * 3.0))
	model.rotation.y -= _wturn * WING_TURN * dt
	var hd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	# chegando no chão (ou numa parede): levanta o corpo e freia; só solta se o chão ficar longe de novo
	if _wing_parede(hd):
		_wwall = 0.6                  # parede na frente: freia forte e desce encostado (sem bater de cara)
	_wwall = maxf(0.0, _wwall - dt)
	var tc := _wing_choque()
	_wflare = (tc < (0.95 if _wflare else 0.5) or _wwall > 0.0) and air_t > 0.3
	var hs := lerpf(lerpf(WING_H, WING_FAST, fw), WING_SLOW, bk)
	var sink := lerpf(lerpf(WING_SINK, WING_SINK_DIVE, fw), WING_SINK_SLOW, bk) + absf(_wturn) * 1.0
	if _wflare:
		hs = minf(hs, 2.0 if _wwall > 0.0 else 9.0)
		sink = 2.6
	var kh := minf(1.0, dt * (3.5 if _wwall > 0.0 and air_t > 0.3 else (0.9 if air_t < 1.0 else 1.6)))
	velocity.x = lerpf(velocity.x, hd.x * hs, kh)
	velocity.z = lerpf(velocity.z, hd.z * hs, kh)
	velocity.y = lerpf(velocity.y, -sink, minf(1.0, dt * (2.2 if air_t < 0.7 else 3.0)))
	_keep_off_sea()
	if air != Air.WING:
		return                        # caiu na água: já virou nado
	_fall_v = -velocity.y
	move_and_slide()
	if is_on_floor():
		_wing_land()
		return
	# preso entre paredes ou num barranco muito em pé (não anda mais): fecha a asa e pousa normal
	_wpreso = _wpreso + dt if get_real_velocity().length() < 0.8 and air_t > 0.8 else 0.0
	if _wpreso > 0.5:
		air_t = 0.0
		_wing_land()
		return
	# animação: abrindo, chegando no chão, mergulho, freio, curvas ou planando
	if air_t >= 0.55:
		var a := "WingGlide"
		if _wflare:
			a = "WingFlare"
		elif fw > 0.5:
			a = "WingDive"
		elif bk > 0.5:
			a = "WingBrake"
		elif _wturn < -0.35:
			a = "WingL"
		elif _wturn > 0.35:
			a = "WingR"
		_play(a, 0.45)
	var spd := velocity.length()
	if asa:
		asa.set("vento", clampf(spd / 20.0, 0.35, 1.0))
	wind.volume_db = lerpf(wind.volume_db, lerpf(-30.0, -9.0, clampf((spd - 6.0) / 18.0, 0.0, 1.0)), minf(1.0, dt * 3.0))
	wind.pitch_scale = lerpf(0.85, 1.1, clampf((spd - 8.0) / 16.0, 0.0, 1.0))
	asa_vento.volume_db = lerpf(asa_vento.volume_db, lerpf(-24.0, -10.0, clampf((spd - 8.0) / 14.0, 0.0, 1.0)), minf(1.0, dt * 3.0))
	asa_vento.pitch_scale = lerpf(0.9, 1.2, clampf((spd - 8.0) / 14.0, 0.0, 1.0))
	# câmera atrás e um pouco acima (as asas aparecem); sem mexer o dedo ela volta sozinha para trás do corpo
	_look_idle += dt
	if _look_idle > 0.7:
		yaw = lerp_angle(yaw, model.rotation.y + PI, minf(1.0, dt * 2.2))
		pitch = lerpf(pitch, -0.42, minf(1.0, dt * 1.5))
	cam_h = lerpf(cam_h, 1.3, minf(1.0, dt * 3.0))
	arm.spring_length = lerpf(arm.spring_length, 3.8 + 0.05 * spd, minf(1.0, dt * 2.5))
	cam_side = lerpf(cam_side, 0.0, minf(1.0, dt * 3.0))
	_place_arm()

## parede na frente (raio reto para onde o corpo aponta, na altura do peito)
func _wing_parede(hd: Vector3) -> bool:
	var from := global_position + Vector3(0, 1.0, 0)
	var hs := Vector2(velocity.x, velocity.z).length()
	var q := PhysicsRayQueryParameters3D.create(from, from + hd * (hs * 0.9 + 1.2))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty() and absf((h.normal as Vector3).y) < 0.5

## segundos até bater em alguma coisa indo assim (raio na direção do movimento; 9 = nada na frente)
func _wing_choque() -> float:
	var sp := velocity.length()
	if sp < 0.5:
		return 9.0
	var from := global_position + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + velocity / sp * (sp * 1.0 + 0.6))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return 9.0
	return maxf(0.0, from.distance_to(h.position) - 0.4) / sp

## tocou o chão planando: sem dano. Planou bastante: pouso de três apoios (joelho e punho no chão, escorrega um pouco,
## poeira) e levanta; planou pouco: aterrissa normal
func _wing_land() -> void:
	var t := air_t
	var hv := Vector3(velocity.x, 0, velocity.z)
	_wing_end()
	velocity = Vector3.ZERO
	_fall_v = 0.0
	_air = 0.0
	_jumped = false
	_ground_t = 0.0
	sprint = _wsprint
	if t >= WING_HERO and not swimming():
		_force_anim("WingLand", 0.08)
		busy = 0.62
		_land = 0.3
		pouso_asa = 1.0
		_wslide = hv.limit_length(8.0)
		_sound("asa_pouso", 0.0)
		_footstep(1.0, 0.92)
		DZAsa.poeira(self, global_position, hv.normalized() if hv.length() > 0.5 else Vector3.ZERO)
	else:
		_wslide = hv.limit_length(3.0)
		_landed(5.0)                  # (sem dano: a asa segurou a queda)

## altura até o chão embaixo (raio para baixo, medido de vez em quando)
func _height_above_ground(dt: float) -> float:
	_gh_t -= dt
	if _gh_t <= 0.0:
		_gh_t = 0.15
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position - Vector3(0, 2500, 0))
		q.exclude = [get_rid()]
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		_gh = (h.position as Vector3).y if not h.is_empty() else -10.0
	return global_position.y - maxf(_gh, 0.0)

func _air_process(dt: float) -> void:
	air_t += dt
	if air == Air.WING:
		_wing_process(dt)
		return
	if air == Air.PLANE:
		if drop == null or not is_instance_valid(drop):
			air = Air.NONE
			model.visible = true
			col.disabled = false
			return
		global_position = drop.pos()
		cam_h = lerpf(cam_h, 4.0, minf(1.0, dt * 2.0))
		arm.spring_length = lerpf(arm.spring_length, 46.0, minf(1.0, dt * 2.0))
		cam_side = lerpf(cam_side, 0.0, minf(1.0, dt * 2.0))
		_place_arm()
		return
	var f := Vector3(sin(yaw), 0, cos(yaw)) * -1.0
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var fw := maxf(move_in.y, 0.0)
	var bk := maxf(-move_in.y, 0.0)
	var sd := move_in.x
	var fc := fw + 0.6 * bk
	var fol := follow_on and not ledge
	if fol:
		fw = 0.0
		bk = 0.0
		sd = 0.0
		fc = 0.0
	if air == Air.FALL:
		if ledge:
			# caiu de um prédio/torre/morro: cai em pé (não é o salto do avião), com o embalo que tinha e só
			# um pouco de controle; a gravidade é a de uma queda de verdade e o botão do paraquedas aparece
			var tl := (f * fw + r * sd) * 4.0
			var kl := minf(1.0, dt * 1.0)
			velocity.x = lerpf(velocity.x, tl.x, kl)
			velocity.z = lerpf(velocity.z, tl.z, kl)
			velocity.y = maxf(velocity.y - LEDGE_G * dt, -LEDGE_V)
		elif fol:
			_follow_steer(dt, 62.0, -85.0, -2.0)
		else:
			var tgt := (f * fc + r * sd) * FALL_H * (1.0 + 0.5 * fw)
			var k := minf(1.0, dt * 2.0)
			velocity.x = lerpf(velocity.x, tgt.x, k)
			velocity.z = lerpf(velocity.z, tgt.z, k)
			velocity.y = lerpf(velocity.y, -(FALL_V + (DIVE_V - FALL_V) * fw - 10.0 * bk), minf(1.0, dt * 1.6))
		_keep_off_sea()
		_fall_v = -velocity.y
		move_and_slide()
		if ledge:
			var hvl := Vector2(velocity.x, velocity.z)
			if hvl.length() > 1.0:
				model.rotation.y = lerp_angle(model.rotation.y, atan2(hvl.x, hvl.y), minf(1.0, dt * 2.0))
			_play("JumpAir", 0.3)
		elif fol:
			# seguindo: virado para o mesmo lado do líder, mergulhando quando ele mergulha
			model.rotation.y = lerp_angle(model.rotation.y, follow_rot, minf(1.0, dt * 3.0))
			_play("FreeDive" if -velocity.y > 56.0 else "FreeFall", 0.35)
		else:
			# corpo de cabeça para onde a câmera olha
			model.rotation.y = lerp_angle(model.rotation.y, atan2(f.x, f.z), minf(1.0, dt * 3.0))
			_play("FreeDive" if fw > 0.5 else "FreeFall", 0.35)
		var spd := velocity.length()
		wind.volume_db = lerpf(wind.volume_db, lerpf(-26.0, -3.0, clampf(spd / 70.0, 0.0, 1.0)), minf(1.0, dt * 3.0))
		wind.pitch_scale = lerpf(0.85, 1.15, clampf((spd - 30.0) / 40.0, 0.0, 1.0))
		if _height_above_ground(dt) < CHUTE_AT and not ledge:
			open_chute()
		if is_on_floor():
			_touchdown()
		cam_h = lerpf(cam_h, 1.2, minf(1.0, dt * 2.5))
		arm.spring_length = lerpf(arm.spring_length, 6.5, minf(1.0, dt * 2.5))
	else:
		# solto: o paraquedas plana para a frente (para onde o corpo está virado); para a frente: mergulha
		# para onde a câmera olha, descendo e andando bem mais rápido; para trás: freia (desce devagar,
		# quase parado); para os lados: faz a curva
		var hd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
		var want := f * fw + r * sd
		var wl := minf(want.length(), 1.0)
		var dirh := hd
		if wl > 0.05:
			dirh = (hd * (1.0 - wl) + want.normalized() * wl).normalized()
		var spd := lerpf(lerpf(CHUTE_H, CHUTE_FAST, fw), CHUTE_BRAKE, bk)
		var tgt := dirh * spd
		if fol and air_t > 0.6:
			_follow_steer(dt, 26.0, -17.0, -1.0)     # seguindo: vai junto com o líder (depois do tranco da abertura)
		else:
			var kh := minf(1.0, dt * (2.2 if air_t > 1.0 else 1.0))
			velocity.x = lerpf(velocity.x, tgt.x, kh)
			velocity.z = lerpf(velocity.z, tgt.z, kh)
			# o tranco da abertura segura a queda em pouco mais de um segundo (saindo de um prédio, bem mais
			# rápido: a altura é pouca)
			var kv := 5.0 if ledge else (2.6 if air_t > 0.25 else 1.2)
			velocity.y = lerpf(velocity.y, -lerpf(lerpf(CHUTE_V, CHUTE_DIVE, fw), CHUTE_SLOW, bk), minf(1.0, dt * kv))
		_keep_off_sea()
		_fall_v = -velocity.y
		move_and_slide()
		var hv := Vector2(velocity.x, velocity.z)
		if hv.length() > 0.8:
			model.rotation.y = lerp_angle(model.rotation.y, atan2(hv.x, hv.y), minf(1.0, dt * 2.2))
		var a := "ChuteHang"
		if bk > 0.5:
			a = "ChuteBrake"
		elif sd < -0.45:
			a = "ChuteL"
		elif sd > 0.45:
			a = "ChuteR"
		_play(a, 0.35)
		if chute:
			chute.update(dt, global_position + Vector3(0, 1.55, 0), model.rotation.y, sd, 0.0 if fol else move_in.y)
		wind.volume_db = lerpf(wind.volume_db, -80.0, minf(1.0, dt * 1.5))
		flutter.volume_db = lerpf(flutter.volume_db, -8.0 + 4.0 * fw, minf(1.0, dt * 2.0))
		if is_on_floor():
			_touchdown()
		cam_h = lerpf(cam_h, 3.2, minf(1.0, dt * 2.0))
		arm.spring_length = lerpf(arm.spring_length, 9.5, minf(1.0, dt * 2.0))
	cam_side = lerpf(cam_side, 0.0, minf(1.0, dt * 2.0))
	_place_arm()

## seguindo o líder do salto: a velocidade dele mais a correção até o meu lugar na formação, sem passar do limite
## de cada fase (hmax: de lado; vmin/vmax: descendo), e chegando aos poucos (sem tranco)
func _follow_steer(dt: float, hmax: float, vmin: float, vmax: float) -> void:
	var want := follow_vel + (follow_tgt - global_position) * 1.2
	var h := Vector2(want.x, want.z).limit_length(hmax)
	want = Vector3(h.x, clampf(want.y, vmin, vmax), h.y)
	velocity = velocity.lerp(want, minf(1.0, dt * 3.0))

## perto da água o vento leva para a terra (ninguém pousa no mar fundo): quanto mais baixo sobre o mar,
## mais forte ele empurra para a ilha; e se mesmo assim cair na água funda, sai na praia mais perto
func _keep_off_sea() -> void:
	var p := global_position
	var hv := Vector3(velocity.x, 0, velocity.z)
	var ahead := p + hv * 1.5
	var sea_here := DZSteps.mar(p.x, p.z)
	var sea_ahead := DZSteps.mar(ahead.x, ahead.z)
	var far := Vector2(p.x - ISLAND_C.x, p.z - ISLAND_C.y).length() > ISLAND_R
	if far or ((sea_here or sea_ahead) and p.y < MAR_Y0 + MAR_ALT):
		var to := Vector3(ISLAND_C.x - p.x, 0, ISLAND_C.y - p.z).normalized()
		var k := clampf(1.0 - (p.y - MAR_Y0) / MAR_ALT, 0.15, 1.0) if not far else 1.0
		velocity.x = lerpf(velocity.x, to.x * 16.0, 0.06 * k)
		velocity.z = lerpf(velocity.z, to.z * 16.0, 0.06 * k)
	if p.y < -0.4 and not DZSteps.arena:
		_fall_v = 0.0                 # caiu na água: sem dano de queda, vai nadar
		velocity.y = 0.0
		_touchdown()

## embaixo do mapa: abaixo do nível do mar em terra firme (nem mar, nem lago) e sem chão logo embaixo. Embaixo da
## ilha inteira tem o "fundo do mar" (map.gd, plano infinito em y -14): ele não conta como chão. Quem cai num buraco
## da colisão (ou fica embaixo do terreno) nada na "superfície" do limbo em y -0,9 até sair dali
func _no_vazio() -> bool:
	var p := global_position
	if p.y > -0.5 or DZSteps.arena or not DZSteps.terra(p.x, p.z):
		return false
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 3.0, 0))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or (h.position as Vector3).y < -13.0

## chão firme em cima de (x, z): o primeiro de cima para baixo acima do nível do mar (INF = não tem)
func _chao_em(x: float, z: float, de := 600.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, de, z), Vector3(x, -60.0, z))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or (h.position as Vector3).y < -0.5:
		return Vector3.INF
	return (h.position as Vector3) + Vector3(0, 0.3, 0)

## tira de baixo do mapa: volta para o último chão firme onde estava (se foi há pouco e perto), senão para cima do chão
## daquele ponto (ou do mais perto que tiver chão). É o jogo mudando o jogador de lugar de propósito (tp_n: a vigia
## dos outros não conta como teleporte)
func _resgate_vazio() -> void:
	var p := global_position
	var agora := Time.get_ticks_msec()
	var alvo := Vector3.INF
	if _chao_ok != Vector3.INF and agora - _resgate_ms > 3000 \
			and Vector2(_chao_ok.x - p.x, _chao_ok.z - p.z).length() < 60.0:
		alvo = _chao_em(_chao_ok.x, _chao_ok.z, _chao_ok.y + 2.0)
		if alvo != Vector3.INF and absf(alvo.y - _chao_ok.y) > 2.5:
			alvo = Vector3.INF
	if alvo == Vector3.INF:
		for r in [0.0, 4.0, 9.0, 16.0, 30.0, 60.0, 120.0]:
			for k in (1 if r == 0.0 else 8):
				var a := TAU * float(k) / 8.0
				alvo = _chao_em(p.x + sin(a) * r, p.z + cos(a) * r)
				if alvo != Vector3.INF:
					break
			if alvo != Vector3.INF:
				break
	_resgate_ms = agora
	if alvo == Vector3.INF:
		_to_beach()
		return
	ground_reset()
	if swim:
		swim.reset()
	global_position = alvo
	velocity = Vector3.ZERO
	tp_n += 1

func _to_beach() -> void:
	if swim:
		swim.reset()
	var p := Vector2(global_position.x, global_position.z)
	var to := (ISLAND_C - p).normalized()
	for i in 400:
		if not DZSteps.mar(p.x, p.y):
			break
		p += to * 8.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 400, p.y), Vector3(p.x, -40, p.y))
	q.exclude = [get_rid()]           # o raio não bate no próprio jogador (embaixo do mapa ele estaria no caminho)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	global_position = Vector3(p.x, ((h.position as Vector3).y if not h.is_empty() else 2.0) + 0.3, p.y)
	tp_n += 1
	velocity = Vector3.ZERO
	if air != Air.NONE:
		_touchdown()

## tocou o chão: o paraquedas murcha e o corpo amortece
func _touchdown() -> void:
	var v := maxf(-velocity.y, _fall_v)
	if air == Air.WING:
		_wing_end()
	air = Air.NONE
	air_t = 0.0
	if chute:
		chute.collapse()
	wind.stop()
	flutter.stop()
	velocity = Vector3.ZERO
	var was_ledge := ledge
	ledge = false
	_landed(v if was_ledge else minf(maxf(v, 6.0), 8.0))

## tocou o chão depois de pular/cair: o corpo amortece e o som acompanha a força da queda
func _landed(speed: float) -> void:
	fall_damage(speed)
	var keep_running := sprint and _moving_fast()      # correndo: a corrida continua sem parar para amortecer
	_land = 0.0 if keep_running else 0.32
	if stance == Stance.STAND and not keep_running:
		_force_anim("Land", 0.05)
	_sound("land", lerpf(-12.0, 0.0, clampf((speed - 2.0) / 9.0, 0.0, 1.0)))
	_footstep(lerpf(-3.0, 2.0, clampf((speed - 2.0) / 7.0, 0.0, 1.0)), 0.94)   # os dois pés no chão

func _moving_fast() -> bool:
	return Vector2(velocity.x, velocity.z).length() > 3.0

func _animate(moving: bool, amount: float, dt: float) -> void:
	if ap == null:
		return
	var msc := Vector3.ONE * DZChar.S
	if model.scale != msc:
		model.scale = msc          # escrever a escala avisava todos os filhos do boneco a cada quadro
	if busy > 0.0:
		return   # GoProne / GetUp tocando
	if _land > 0.0:
		_land -= dt
		if not (moving and _land < 0.16):
			return    # deixa a aterrissagem amortecer (andando, já emenda na corrida)
	if _cur_anim == "WingLand" and ap.is_playing() and not moving:
		return        # o pouso da asa termina de levantar
	if not is_on_floor() and stance == Stance.STAND:
		if _cur_anim == "JumpUp" and ap.is_playing():
			return
		if _jumped or _air > 0.25:
			ap.speed_scale = 1.0
			_play("JumpAir", 0.2)
			return
	ap.speed_scale = 1.0
	var v := Vector2(velocity.x, velocity.z).length()
	if using == "pneu" and not moving:
		if v > 0.5:
			_play_gait("Walk", v)            # indo para o lado da roda
		else:
			_play("TireChange", 0.3)         # ajoelhado do lado da roda trocando o pneu
		return
	match stance:
		Stance.PRONE:
			if moving:
				_play("ProneCrawl", 0.25)
				ap.speed_scale = clampf(v / CRAWL_SPEED, 0.35, 1.3)
				_crawl_steps()
			else:
				_play("ProneIdle", 0.3)
		Stance.CROUCH:
			if moving:
				_play("CrouchWalk", 0.2)
				ap.speed_scale = clampf(v / CROUCH_SPEED, 0.4, 1.3)
			else:
				_play("CrouchIdle", 0.25)
		_:
			if moving:
				var ag := _aim_gait()
				if ag != "":
					_play(ag, 0.18)
					ap.speed_scale = clampf(v / float(DZPoses.AIM_GAITS.get(ag, DZPoses.AIM_GAITS["AimWalkF"]).v), 0.45, 1.5)
				else:
					_play_gait("Run" if sprint else "Walk", v)
			else:
				_play("Idle")
	_gait_steps()

## com a arma apontada o corpo fica virado para a mira: escolhe o passo pela direção do movimento em
## relação ao corpo (frente, trás, esquerda, direita). "" = andar normal.
func _aim_gait() -> String:
	if gun == null or sprint or gun.aim_w <= 0.4 or not (gun.has_weapon() or gun.throw_key != ""):
		return ""
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length() < 0.1:
		return ""
	var fm := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var lm := Vector3(fm.z, 0, -fm.x)            # esquerda do personagem
	var fw := v.dot(fm)
	var sd := v.dot(lm)
	if absf(fw) >= absf(sd) * 0.8:
		return "AimWalkF" if fw > 0.0 else "AimWalkB"
	return "AimWalkL" if sd > 0.0 else "AimWalkR"

## andar/correr: troca mantendo o passo (o pé que estava no chão continua no chão) e acerta o ritmo
## da animação com a velocidade de verdade (os pés não escorregam)
func _play_gait(n: String, v: float) -> void:
	var G: Dictionary = DZPoses.GAITS.get(n, {})
	if _cur_anim != n and ap.has_animation(n):
		var ph := 0.0
		if _cur_anim in ["Walk", "Run"] and ap.is_playing():
			var a := ap.get_animation(_cur_anim)
			ph = fmod(ap.current_animation_position / a.length, 1.0)
		_cur_anim = n
		ap.play(n, 0.22)
		ap.seek(ph * ap.get_animation(n).length, true)
	if not G.is_empty():
		ap.speed_scale = clampf(v / float(G.v), 0.45, 1.6)

## passo: quando o pé encosta no chão (marcas de cada animação), toca o som do chão embaixo
func _gait_steps() -> void:
	if not STEP_MARKS.has(_cur_anim) or not ap.is_playing() or ap.current_animation != _cur_anim:
		_step_anim = ""
		return
	var a := ap.get_animation(_cur_anim)
	var ph := fmod(ap.current_animation_position / a.length, 1.0)
	if _step_anim != _cur_anim:
		_step_anim = _cur_anim
		_step_ph = ph
		return
	for mark in STEP_MARKS[_cur_anim]:
		var m: float = mark
		if (_step_ph < m and ph >= m) or (_step_ph > ph and (m <= ph or m > _step_ph)):
			match _cur_anim:
				"Run":
					_footstep(0.0, 0.96)
					_gear()
				"CrouchWalk":
					_footstep(-12.0, 1.04)
				_:
					var v := Vector2(velocity.x, velocity.z).length()
					_footstep(lerpf(-11.0, -6.0, clampf((v - WALK_MIN) / (WALK_MAX - WALK_MIN), 0.0, 1.0)), 1.0)
	_step_ph = ph

var debug_steps := false

func _footstep(vol: float, pitch: float) -> void:
	var kind := DZSteps.kind_at(get_world_3d().direct_space_state, global_position, [get_rid()])
	if debug_steps:
		print("PASSO %s %s %.1f dB v=%.2f" % [_cur_anim, kind, vol, Vector2(velocity.x, velocity.z).length()])
	var st := DZSteps.pick(kind)
	if st == null:
		return
	feet.stream = st
	feet.pitch_scale = pitch * randf_range(0.95, 1.05)
	feet.volume_db = vol + randf_range(-1.5, 0.5)
	feet.play()

func _gear() -> void:
	if randf() < 0.35:
		return
	var st := DZSteps.pick("roupa")
	if st == null:
		return
	gear.stream = st
	gear.pitch_scale = randf_range(0.9, 1.1)
	gear.volume_db = randf_range(-4.0, 0.0)
	gear.play()

## som de arrastar a cada puxada (duas por ciclo do rastejar): toca quando o cotovelo apoia no chão
## (1/4 do ciclo = esquerdo, 3/4 = direito) e o arrasto da roupa acompanha a puxada do corpo.
## Gravações reais (pano, terra, raspão, corpo no chão) montadas em 6 variações que não se repetem seguidas.
func _crawl_steps() -> void:
	var a := ap.get_animation("ProneCrawl")
	if a == null:
		return
	var ph := fmod(ap.current_animation_position / a.length, 1.0)
	for mark in [0.25, 0.75]:
		if (_last_ph < mark and ph >= mark) or (_last_ph > ph and mark <= ph):
			var L: Array = _snd["crawl"]
			var k := randi() % L.size()
			if k == _last_crawl:
				k = (k + 1) % L.size()
			_last_crawl = k
			_play_sfx(L[k], randf_range(-0.05, 0.05), randf_range(-3.0, 0.0))
	_last_ph = ph

func _sound(kind: String, vol: float) -> void:
	var L: Array = _snd.get(kind, [])
	if L.is_empty():
		return
	_play_sfx(L[randi() % L.size()], randf_range(-0.04, 0.04), vol + randf_range(-1.5, 0.0))

func _play_sfx(st: AudioStream, pitch_var: float, vol := 0.0) -> void:
	if st == null:
		return
	sfx.stream = st
	sfx.pitch_scale = 1.0 + pitch_var
	sfx.volume_db = vol
	sfx.play()

func _play(n: String, blend := 0.18) -> void:
	if ap == null or n == _cur_anim or not ap.has_animation(n):
		return
	_cur_anim = n
	ap.play(n, blend)

func _force_anim(n: String, blend: float) -> void:
	if ap == null or not ap.has_animation(n):
		return
	_cur_anim = n
	ap.speed_scale = 1.0
	ap.play(n, blend)

# ---------------- vida, itens e armas ----------------
## vida, energia (boost), cura em uso, câmera (mira, tremor, atordoado)
func _combat_tick(dt: float) -> void:
	# energia: vai acabando devagar e cura um pouco enquanto dura
	if boost > 0.0 and not dead:
		boost = maxf(0.0, boost - dt * 0.4)
		hp = minf(100.0, hp + dt * (0.35 if boost > 60.0 else 0.18))
	if using != "":
		use_t += dt
		if using == "galao":
			# abastecendo: o veículo saiu, andou, encheu, explodiu ou eu me afastei: para
			var V = _vehicles()
			if V == null or not V.can_fuel(fuel_veh, 0.8):
				cancel_use()
		elif using == "pneu":
			# trocando o pneu: o carro andou, alguém entrou, eu me afastei ou mexi o analógico: para
			var V = _vehicles()
			if V == null or tire_job.is_empty() or not V.can_tire(tire_job.v, int(tire_job.w), 0.6) or move_in.length() > 0.35:
				cancel_use()
			else:
				# o canto do carro sobe (macaco) enquanto o pneu vem para a roda
				tire_job.v.macaco(int(tire_job.w), smoothstep(0.03, 0.25, use_t / maxf(0.01, use_len)))
		if using != "" and use_t >= use_len:
			_finish_use()
	if toss_t >= 0.0:
		toss_t += dt
		if not tossed and toss_t >= TOSS_REL:
			tossed = true
			if gun:
				gun.toss_release(false)
		if toss_t >= TOSS_LEN:
			toss_t = -1.0
	var fov := 70.0
	if gun and gun.ads:
		fov = gun.ads_fov()
	var nfov := lerpf(cam.fov, fov, minf(1.0, dt * 12.0))
	if Vector2(nfov, 0.0).x != cam.fov:
		cam.fov = nfov             # o fov é guardado em float32 (como o Vector2): igual a ele = mesmo valor, não reenvia a projeção
	_shake = move_toward(_shake, 0.0, dt * 1.6)
	var ho := randf_range(-1.0, 1.0) * _shake * 0.12
	var vo := randf_range(-1.0, 1.0) * _shake * 0.12
	if ho != cam.h_offset:
		cam.h_offset = ho
	if vo != cam.v_offset:
		cam.v_offset = vo

## leva dano (cabeça: capacete segura parte; corpo/explosão: colete segura parte)
# ---------------- cofre anti-trapaça (cofre.gd, guarda.gd) ----------------
## os números bateram com as cópias? "" = sim; senão o que foi mexido por fora do jogo
func cofre_confere() -> String:
	if not COFRE.ok(hp, _hp_c):
		return "vida"
	if not COFRE.ok(down_hp, _down_c):
		return "vida caído"
	if not COFRE.ok(boost, _boost_c):
		return "energia"
	if not COFRE.ok(1.0 if immortal else 0.0, _imortal_c):
		return "imortal"
	if not COFRE.ok(1.0 if protegido else 0.0, _prot_c):
		return "protegido"
	var r := String(inv.cofre_confere()) if inv else ""
	if r == "" and gun and gun.has_method("cofre_confere"):
		r = String(gun.cofre_confere())
	return r

## chave nova: cifra de novo tudo (o que estiver congelado por fora fica com a cifra velha)
func cofre_recifra() -> void:
	_cofre_on = true
	_hp_c = COFRE.cifra(hp)
	_down_c = COFRE.cifra(down_hp)
	_boost_c = COFRE.cifra(boost)
	_imortal_c = COFRE.cifra(1.0 if immortal else 0.0)
	_prot_c = COFRE.cifra(1.0 if protegido else 0.0)
	if inv:
		inv.cofre_recifra()
	if gun and gun.has_method("cofre_recifra"):
		gun.cofre_recifra()

func hurt(amount: float, head := false, explosive := false, pure := false) -> void:
	if dead or amount <= 0.0 or protegido:
		return
	if emote != "":
		stop_emote()
	if downed:
		down_hp -= amount * (1.5 if head else 1.0)
		if hurt_cb.is_valid():
			hurt_cb.call(amount)
		if down_hp <= 0.0:
			fin = killer                 # quem finalizou fica com a assistência; o abate é de quem me derrubou
			die_down()
		return
	var cut: float = 0.0 if pure else inv.armor_cut(head)
	if explosive and inv.vest != "" and not pure:
		cut = inv.armor_cut(false) * 0.8
	var absorbed := amount * cut
	if head and inv.helmet != "":
		inv.helmet_hp -= absorbed
		if inv.helmet_hp <= 0.0:
			inv.helmet = ""
	elif inv.vest != "" and cut > 0.0:
		inv.vest_hp -= absorbed
		if inv.vest_hp <= 0.0:
			inv.vest = ""
	hp -= amount - absorbed
	if immortal:
		hp = maxf(hp, 1.0)
	cancel_use()
	if hurt_cb.is_valid():
		hurt_cb.call(amount)
	if hp <= 0.0:
		hp = 0.0
		if knock_cb.is_valid() and knock_cb.call():
			_knock()
		else:
			_die()

## cai ferido: larga a arma (fica nas costas), não atira nem cura, se arrasta devagar
func _knock() -> void:
	_eject()
	if feed_cb.is_valid():
		feed_cb.call(true)
	downer = killer                  # (o chat acabou de mostrar quem derrubou: é o mesmo nome)
	downed = true
	knocks += 1
	down_hp = 100.0
	revive_p = 0.0
	sprint = false
	cancel_use()
	if gun:
		gun.trigger = false
		gun.ads = false
		gun.equip(-1)
	if stance != Stance.STAND:
		stance = Stance.STAND
		_shape_for(Stance.STAND)
	_force_anim("GoDown", 0.12)
	busy = 0.8

## caído com adrenalina na mochila: ainda pode levantar sozinho (a equipe não está toda fora)
func adren_ok() -> bool:
	return downed and not dead and inv != null and (inv.count("adrenalina") > 0 or using == "adrenalina")

## reanimado: levanta com pouca vida (self_up: levantou sozinho com a adrenalina, já ajoelhado)
func revive_up(self_up := false) -> void:
	if not downed or dead:
		return
	if using == "adrenalina":
		cancel_use()                 # o parceiro terminou antes: a adrenalina fica guardada
	downed = false
	downer = ""
	revive_p = 0.0
	hp = 25.0
	_force_anim("AdrenUp" if self_up else "ReviveUp", 0.15)
	busy = 0.8 if self_up else 0.9

## caído (se arrasta e sangra) ou reanimando alguém (parado, ajoelhado)
func _down_process(dt: float) -> void:
	busy = maxf(0.0, busy - dt)
	var f := Vector3(sin(yaw), 0, cos(yaw)) * -1.0
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var dir := Vector3.ZERO
	var adren := downed and using == "adrenalina"      # aplicando a adrenalina: parado, sem sangrar
	if downed:
		if revive_p <= 0.0 and not adren:
			down_hp -= dt * 100.0 / maxf(14.0, 38.0 - 9.0 * float(knocks - 1))
			if down_hp <= 0.0:
				die_down()                   # sangrou até o fim: o abate é de quem derrubou
				return
		if busy <= 0.0 and revive_p <= 0.0 and not adren:
			dir = (r * move_in.x + f * move_in.y)
			if dir.length() > 1.0:
				dir = dir.normalized()
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 4.0))
	elif reviving and is_instance_valid(reviving):
		var to := reviving.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 8.0))
	velocity.x = dir.x * DOWN_SPEED
	velocity.z = dir.z * DOWN_SPEED
	if not is_on_floor():
		velocity.y -= GRAVITY * dt
	move_and_slide()
	if ap and busy <= 0.0:
		ap.speed_scale = 1.0
		if reviving:
			_play("Revive", 0.2)
		elif adren:
			_play("AdrenKneel", 0.45)
		elif dir.length() > 0.1:
			_play("DownCrawl", 0.25)
		else:
			_play("DownIdle", 0.3)
	_ground_cam(dt, false)

# ---------------- emotes ----------------
## toca um emote (id de scripts/emotes.gd): só parado no chão, em pé, sem estar curando/caído
func play_emote(id: String) -> bool:
	if not seat.is_empty():
		return false
	var E: Dictionary = load("res://scripts/emotes.gd").LIST.get(id, {})
	if E.is_empty() or dead or downed or reviving or air != Air.NONE or busy > 0.0 or using != "" or not is_on_floor():
		return false
	if ap == null or not ap.has_animation(String(E.clip)):
		return false
	if stance != Stance.STAND:
		set_stance(Stance.STAND)
		return false
	sprint = false
	move_in = Vector2.ZERO
	_emote_slot = -1
	if gun:
		gun.trigger = false
		gun.ads = false
		if gun.has_weapon():
			_emote_slot = int(inv.hand)
			gun.equip(-1)                     # guarda a arma (volta no fim)
	emote = id
	emote_t = 0.0
	_emote_len = float(E.len)
	_force_anim(String(E.clip), 0.3)
	load("res://scripts/emotes.gd").play_sfx(id, self)
	return true

## para o emote (interrompido ou no fim): volta suave para a pose normal e devolve a arma
func stop_emote() -> void:
	if emote == "":
		return
	if emote_t < _emote_len - 0.05:
		load("res://scripts/emotes.gd").stop_sfx(self)     # interrompido: o som para junto
	emote = ""
	_force_anim("Idle", 0.45)
	if _emote_slot >= 0 and gun and not dead and inv.slots[_emote_slot] != null:
		gun.equip(_emote_slot)
	_emote_slot = -1

func _emote_process(dt: float) -> void:
	emote_t += dt
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * dt
		stop_emote()
	move_and_slide()
	if move_in.length() > 0.25 or emote_t >= _emote_len:
		stop_emote()
	_ground_cam(dt, false)

# ---------------- veículos ----------------
## guarda a arma (fica nas costas) e lembra qual era
func _holster() -> int:
	var slot := -1
	if gun:
		gun.trigger = false
		gun.ads = false
		if gun.has_weapon():
			slot = int(inv.hand)
			gun.equip(-1)
	return slot

func _unholster(slot: int) -> void:
	if slot >= 0 and gun and not dead and not downed and inv.slots[slot] != null:
		gun.equip(slot)

## senta no veículo (o gerente de veículos chama)
func enter_vehicle(v, seat_i := 0) -> void:
	if swim:
		swim.reset()
	if emote != "":
		stop_emote()
	cancel_use()
	if stance != Stance.STAND:
		stance = Stance.STAND
		_shape_for(Stance.STAND)
	sprint = false
	move_in = Vector2.ZERO
	# motorista, piloto e copiloto guardam a arma, e quem precisa abrir a janela ou a porta também (pega ela ao abrir);
	# quem atira direto do banco (garupa da moto, passageiro do planador) fica com ela na mão
	_veh_slot = _holster() if not _seat_free_arm(v, seat_i) else -1
	veh = v
	veh_seat = seat_i
	veh_out = false
	veh_door = false
	veh_tw = 0.0
	veh_tb = 0.0
	veh_ln = 0.0
	col.disabled = true
	velocity = Vector3.ZERO
	arm.add_excluded_object(v.get_rid())
	if v is PhysicsBody3D:
		add_collision_exception_with(v)
	fp = 0.0
	_look_idle = 9.0
	_force_anim(_seat_anim(), 0.35)
	_veh_process(0.0)

func _seat_anim() -> String:
	if veh_seat == 0:
		return veh.anim()
	if veh_out:
		return "RideOut"                     # carro: o corpo para fora da janela (pernas no banco)
	return veh.pas_anim() if veh.has_method("pas_anim") else "Ride"

## troca de banco sem descer: a janela/porta do banco antigo fecha; a arma vai para a mão só em banco que atira direto
func change_seat(seat_i: int) -> void:
	_veh_close()
	var was := _seat_free_arm(veh, veh_seat)
	var now := _seat_free_arm(veh, seat_i)
	if was and not now:
		_veh_slot = _holster()               # foi para o volante (ou para um banco sem arma): guarda a arma
	elif now and not was:
		_unholster(_veh_slot)                # foi para um banco que atira direto: pega a arma de novo
		_veh_slot = -1
	veh_seat = seat_i
	veh_tw = 0.0
	veh_ln = 0.0
	_force_anim(_seat_anim(), 0.3)

## passageiro com arma (ou granada) na mão num banco que deixa usar agora
func pas_armed() -> bool:
	return veh_can_arm() and gun != null and (gun.has_weapon() or gun.throw_key != "")

# ---------------- armas nos veículos ----------------
## o que este banco deixa fazer com armas ({} = nada). A tabela fica no veículo (arm_cfg): ângulos em volta da frente
## do banco (rad, + = para a esquerda), "ya".."yb" a faixa da mira ("two": a mesma faixa dos dois lados), "pa".."pb" para
## baixo e para cima, "tw" giro máximo do tronco, "tb" para onde o tronco fica virado com o corpo para fora, "o" de onde
## sai a bala (no banco, mirando para a direita; do outro lado o x troca de sinal), "need" o que precisa antes ("out" =
## corpo para fora da janela, "door" = porta aberta), "nade" granadas liberadas
func veh_cfg() -> Dictionary:
	if veh == null or veh_seat <= 0 or not veh.has_method("arm_cfg"):
		return {}
	return veh.arm_cfg(veh_seat)

## banco i do veículo v atira direto, sem abrir nada (a arma fica na mão ao sentar)
func _seat_free_arm(v, i: int) -> bool:
	if v == null or i <= 0 or not v.has_method("arm_cfg"):
		return false
	var c: Dictionary = v.arm_cfg(i)
	return not c.is_empty() and String(c.get("need", "")) == ""

## pode estar com a arma na mão agora (carro: só com o corpo para fora; helicóptero: só com a porta aberta)
func veh_can_arm() -> bool:
	var c := veh_cfg()
	if c.is_empty() or dead or downed:
		return false
	match String(c.get("need", "")):
		"out":
			return veh_out
		"door":
			return veh_door
	return true

## granadas neste banco (helicóptero, banco de trás com a porta aberta)
func veh_nade_ok() -> bool:
	return veh_can_arm() and bool(veh_cfg().get("nade", false))

## carro: este banco tem os botões de pôr o corpo para fora e de voltar
func veh_can_lean_out() -> bool:
	return String(veh_cfg().get("need", "")) == "out" and not dead and not downed

## helicóptero: este banco tem o botão de abrir/fechar a porta do próprio lado
func veh_door_seat() -> bool:
	return String(veh_cfg().get("need", "")) == "door" and not dead and not downed

## helicóptero, banco de trás com a porta aberta: câmera em 1ª pessoa (braços e arma aparecem, a cabeça encolhe)
func veh_fp() -> bool:
	return veh != null and veh_door and not dead and not downed

## a câmera olha para uma direção em que este banco deixa atirar? (a faixa da tabela do veículo, em volta do banco)
func veh_aim_ok() -> bool:
	var c := veh_cfg()
	if c.is_empty() or cam == null:
		return false
	var a := _veh_cam_angles()
	var rel := a.x
	if a.y < float(c.get("pa", -0.8)) or a.y > float(c.get("pb", 0.8)):
		return false
	if bool(c.get("two", false)):
		rel = absf(rel)
	return rel >= float(c.get("ya", -PI)) and rel <= float(c.get("yb", PI))

## para onde a câmera olha em volta do banco: x = giro (rad, + = esquerda, 0 = frente do banco), y = para cima
func _veh_cam_angles() -> Vector2:
	var T: Transform3D = veh.seat_at(veh_seat)
	var d: Vector3 = T.basis.orthonormalized().inverse() * (-cam.global_transform.basis.z)
	return Vector2(atan2(d.x, d.z), atan2(d.y, Vector2(d.x, d.z).length()))

## o giro da mira preso na faixa do banco (para a frente na garupa: o lado onde estava; para trás: a borda)
func _veh_clamp_rel(rel: float, c: Dictionary) -> float:
	var ya := float(c.get("ya", -PI))
	var yb := float(c.get("yb", PI))
	if bool(c.get("two", false)):
		if absf(rel) > 0.12 and absf(rel) < PI - 0.12:
			_veh_lado = signf(rel)
		return _veh_lado * clampf(absf(rel), ya, yb)
	return clampf(rel, ya, yb)

## direção (mundo) para onde a arma aponta no banco: a da câmera, presa na faixa do banco
func veh_aim_dir() -> Vector3:
	var f: Vector3 = -cam.global_transform.basis.z if cam != null else Vector3.FORWARD
	var c := veh_cfg()
	if c.is_empty() or veh == null:
		return f
	var a := _veh_cam_angles()
	var rel := _veh_clamp_rel(a.x, c)
	var pit := clampf(a.y, float(c.get("pa", -0.8)), float(c.get("pb", 0.8)))
	var B: Basis = veh.seat_at(veh_seat).basis.orthonormalized()
	return (B * Vector3(sin(rel) * cos(pit), sin(pit), cos(rel) * cos(pit))).normalized()

## velocidade do veículo onde estou (a granada jogada da porta sai com ela)
func veh_vel() -> Vector3:
	if veh == null:
		return Vector3.ZERO
	if veh is RigidBody3D:
		return (veh as RigidBody3D).linear_velocity
	if veh is CharacterBody3D:
		return (veh as CharacterBody3D).velocity
	return Vector3.ZERO

## de onde sai a bala no banco: o ponto "o" da tabela (fora da lataria), do lado para onde se mira
func veh_muzzle(f: Vector3) -> Vector3:
	var c := veh_cfg()
	var T: Transform3D = veh.seat_at(veh_seat)
	var B := T.basis.orthonormalized()
	var o: Vector3 = c.get("o", Vector3(0, 1.2, 0))
	if bool(c.get("two", false)) and (B.inverse() * f).x > 0.0:
		o.x = -o.x
	return T.origin + B * o

## carro: põe o corpo para fora da janela (pega a arma) ou volta para dentro (guarda a arma e senta de novo)
func set_veh_out(on: bool) -> void:
	if veh == null or on == veh_out or (on and not veh_can_lean_out()):
		return
	if not on and gun != null and gun.cook_t >= 0.0:
		return                               # pino puxado: joga primeiro
	veh_out = on
	if on:
		_veh_arm_up()
	else:
		_veh_slot = _veh_arm_down()
	_force_anim(_seat_anim(), 0.35)

## helicóptero, banco de trás: abre (pega a arma, 1ª pessoa) ou fecha (guarda a arma) a porta do próprio lado
func set_veh_door(on: bool) -> void:
	if veh == null or on == veh_door or (on and not veh_door_seat()):
		return
	if not on and gun != null and gun.cook_t >= 0.0:
		return                               # pino puxado: joga primeiro
	veh_door = on
	if on:
		_veh_arm_up()
		if veh.has_method("door_keep"):
			veh.door_keep(veh_seat)
	else:
		_veh_slot = _veh_arm_down()

## pega a arma que estava na mão ao sentar (ou a primeira que tiver)
func _veh_arm_up() -> void:
	var s := _veh_slot
	if s < 0 or s >= inv.slots.size() or inv.slots[s] == null:
		s = -1
		for i in [1, 0, 2]:
			if i < inv.slots.size() and inv.slots[i] != null:
				s = i
				break
	_veh_slot = -1
	if gun != null and not gun.has_weapon() and gun.throw_key == "":
		_unholster(s)

## guarda o que está na mão (arma ou granada sem o pino puxado) e devolve qual arma era
func _veh_arm_down() -> int:
	if gun != null and gun.throw_key != "" and gun.cook_t < 0.0:
		gun.equip(-1)
	var s := _holster()
	return s if s >= 0 else _veh_slot

## a janela/porta do banco fecha (trocou de banco, desceu, caiu)
func _veh_close() -> void:
	if veh_out or veh_door:
		var s := _veh_arm_down()
		if s >= 0:
			_veh_slot = s
	veh_out = false
	veh_door = false

## desce do veículo em pé no lugar "at" (olhando para "face"); salto de paraquedas se "fall"
func exit_vehicle(at: Vector3, face: float, fall := false, vel := Vector3.ZERO) -> void:
	if veh != null:
		_veh_close()
	veh_tw = 0.0
	veh_tb = 0.0
	veh_ln = 0.0
	_veh_cam = Vector3.ZERO
	if gun and gun.hold:
		gun.hold.vyaw = 0.0
		gun.hold.vlean = 0.0
	var v = veh
	veh = null
	if v:
		arm.remove_excluded_object(v.get_rid())
	# primeiro vai para o lado do carro e só no passo seguinte volta a ter corpo; o carro fica sem
	# encostar no jogador por um instante (senão o corpo, ainda no banco, empurra o carro para dentro do chão)
	global_position = at
	_col_back.call_deferred()
	if v is PhysicsBody3D:
		var vv: PhysicsBody3D = v
		get_tree().create_timer(0.8).timeout.connect(func():
			if is_instance_valid(vv) and veh != vv:
				remove_collision_exception_with(vv))
	model.rotation = Vector3(0, face, 0)
	velocity = vel
	if fall:
		air = Air.FALL
		air_t = 1.1
		_gh_t = 0.0
		_force_anim("FreeFall", 0.2)
		wind.volume_db = -30.0
		wind.play()
	else:
		_force_anim("Idle", 0.3)
		_unholster(_veh_slot)
	_veh_slot = -1

func _col_back() -> void:
	if veh == null and rope.is_empty():
		col.disabled = false

## morreu/caiu dentro do veículo: o corpo vai para o lado dele
func _eject() -> void:
	if air == Air.WING:
		_wing_end()                   # derrubado/morto planando: a asa fecha e o corpo cai
	if veh != null:
		var v = veh
		if v.get("vehicles"):
			v.vehicles.force_out()
		else:
			exit_vehicle(v.exit_point(), model.global_rotation.y)
	if not rope.is_empty():
		var at: Vector3 = global_position
		rope = {}
		col.disabled = false
		global_position = at

## sentado: o corpo vai junto com o banco (inclina com o carro/helicóptero), a câmera fica atrás do
## veículo e volta sozinha para trás dele quando o jogador não está girando a câmera
func _veh_process(dt: float) -> void:
	var T: Transform3D = veh.seat_at(veh_seat)
	global_position = T.origin
	var SB: Basis = T.basis.orthonormalized()
	var armed := pas_armed()
	var vc := veh_cfg()
	# o corpo fica sentado como o banco manda (quadril, pernas e pés no lugar, nada atravessa o veículo); armado, só o
	# tronco, os ombros, os braços e a cabeça giram para a mira (hold.gd vyaw), até o limite do banco (tw)
	veh_tb = float(vc.get("tb", 0.0)) if veh_out else 0.0
	var tw_want := 0.0
	if armed and cam != null:
		# a mira presa na faixa do banco: olhando para onde ele não deixa, o tronco fica virado para a borda
		var rel := _veh_clamp_rel(_veh_cam_angles().x, vc)
		veh_rel = rel
		var lim := float(vc.get("tw", 1.7))
		tw_want = clampf(wrapf(rel - veh_tb, -PI, PI), -lim, lim)
	veh_tw = lerpf(veh_tw, tw_want, minf(1.0, dt * (12.0 if armed else 6.0)))
	# corpo para fora da janela: depois do giro o tronco tomba para fora, sempre para o lado da janela (olhando para a
	# frente ou para trás o peito continua do lado de fora, nunca volta para dentro do carro)
	veh_ln = lerpf(veh_ln, float(vc.get("ln", 0.0)) if veh_out else 0.0, minf(1.0, dt * 5.0))
	if gun and gun.hold:
		gun.hold.vyaw = veh_tw
		gun.hold.vyaw_up = SB.y
		gun.hold.vlean = veh_ln
		gun.hold.vlean_ax = SB.z
	if veh_door and veh.has_method("door_keep"):
		veh.door_keep(veh_seat)              # a porta fica aberta enquanto o banco pede
	model.global_transform = Transform3D(SB * Basis.from_scale(Vector3.ONE * DZChar.S), T.origin)
	velocity = Vector3.ZERO
	_play(_seat_anim(), 0.3)
	_look_idle += dt
	var vb: Basis = veh.global_transform.basis
	var vf := vb.z
	if _look_idle > 1.4 and veh.speed() > 3.0 and not armed:
		var want := atan2(vf.x, vf.z) + PI
		yaw = lerp_angle(yaw, want, minf(1.0, dt * 1.6))
		pitch = lerpf(pitch, -0.2, minf(1.0, dt * 1.2))
	var k := minf(1.0, dt * 4.0)
	# passageiro mirando: a câmera vai para o olho (mira da arma / luneta), como a pé; no banco de trás do helicóptero
	# com a porta aberta ela fica no olho (1ª pessoa)
	var scoped: bool = armed and gun.ads and (gun.zoom() >= 2.0 or gun.iron())
	var vfp := veh_fp()
	fp = move_toward(fp, 1.0 if (scoped or vfp) else 0.0, dt * (6.0 if scoped or not vfp else 3.0))
	var cl: float = veh.cam_len()
	if armed and veh.KIND != "heli":
		cl = minf(cl, 5.5)                   # armado: câmera mais perto, por cima do ombro (no helicóptero ficaria dentro da cabine)
	if veh_out:
		cl = minf(cl, 3.8)                   # corpo para fora da janela: por cima do ombro, do lado de fora
	if armed and gun.ads and not scoped:
		cl = minf(cl, 4.0) * 0.56
	cam_side = lerpf(cam_side, 0.5 if armed else 0.0, k)
	cam_h = lerpf(cam_h, veh.cam_h() if not veh_out else 1.45, k)
	# corpo para fora: o ponto da câmera vai com o peito, fora da janela
	var cw := Vector3.ZERO
	if veh_out and _skel_get() != null:
		var sp := _skel.find_bone("Spine2")
		if sp >= 0:
			var XF: Transform3D = HOLD.vyaw_xf(_skel, SB.y, veh_tw, SB.z, veh_ln)
			cw = XF * (_skel.global_transform * _skel.get_bone_global_pose(sp).origin) - global_position
			cw.y = 0.0
	_veh_cam = _veh_cam.lerp(cw, k)
	arm.spring_length = lerpf(arm.spring_length, cl * (1.0 - smoothstep(0.0, 1.0, fp)), minf(1.0, dt * (14.0 if scoped else 4.0)))
	_place_arm()
	var irons: bool = gun != null and (gun.iron() or gun.iron_w > 0.01)
	model.visible = fp < 0.6 or irons or vfp
	_cam_near(0.02 if irons or vfp else 0.05)

# ---------------- banco da ilha ----------------
## senta no banco: o corpo vai para o assento (sem colisão, parado) e a câmera desce um pouco.
## "at" = onde fica o pé do corpo sentado e para onde ele olha; "out" = onde fica em pé ao levantar
func sit(at: Transform3D, out: Vector3) -> void:
	if emote != "":
		stop_emote()
	cancel_use()
	if stance != Stance.STAND:
		stance = Stance.STAND
		_shape_for(Stance.STAND)
	sprint = false
	move_in = Vector2.ZERO
	seat = {"at": at, "out": out}
	col.disabled = true
	velocity = Vector3.ZERO
	_force_anim("Sit", 0.4)
	_seat_process(0.0)

## levanta do banco: fica em pé na frente do assento, virado para o mesmo lado
func stand_up() -> void:
	if seat.is_empty():
		return
	var T: Transform3D = seat.at
	var out: Vector3 = seat.out
	seat = {}
	global_position = out
	model.rotation = Vector3(0, T.basis.get_euler().y, 0)
	velocity = Vector3.ZERO
	col.disabled = false
	_force_anim("Idle", 0.35)

func _seat_process(dt: float) -> void:
	var T: Transform3D = seat.at
	global_position = T.origin
	model.global_transform = Transform3D(T.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * DZChar.S), T.origin)
	velocity = Vector3.ZERO
	_play("Sit", 0.4)
	if move_in.length() > 0.55:
		stand_up()                    # empurrou o analógico: levanta
		return
	var k := minf(1.0, dt * 5.0)
	cam_side = lerpf(cam_side, 0.45, k)
	cam_h = lerpf(cam_h, 1.3, k)
	fp = move_toward(fp, 0.0, dt * 6.0)
	arm.spring_length = lerpf(arm.spring_length, 3.0, minf(1.0, dt * 6.0))
	_place_arm()
	model.visible = not vanished
	_cam_near(0.05)

# ---------------- corda (Torre Zênite) ----------------
const ROPE_UP := 3.4          # m/s subindo (mão sobre mão)
const ROPE_DOWN := 6.5        # m/s descendo (escorregando, freando com as mãos e os pés)
const ROPE_PULL := 1.9        # m que o corpo sobe a cada ciclo da animação (duas puxadas)

## agarra a corda: "r" = {a: embaixo, b: em cima, out_top, out_bot, face}; up = subir ou descer
func climb_rope(r: Dictionary, up: bool) -> void:
	if emote != "":
		stop_emote()
	cancel_use()
	if stance != Stance.STAND:
		stance = Stance.STAND
		_shape_for(Stance.STAND)
	sprint = false
	move_in = Vector2.ZERO
	_veh_slot = _holster()
	rope = r.duplicate()
	rope.up = up
	rope.y = (r.a as Vector3).y if up else (r.b as Vector3).y
	col.disabled = true
	velocity = Vector3.ZERO
	model.rotation = Vector3(0, float(r.face), 0)
	_look_idle = 9.0
	_force_anim("RopeClimb" if up else "RopeSlide", 0.25)

func _rope_process(dt: float) -> void:
	var a: Vector3 = rope.a
	var b: Vector3 = rope.b
	var up: bool = rope.up
	var y: float = rope.y
	y += (ROPE_UP if up else -ROPE_DOWN) * dt
	rope.y = y
	# o corpo fica de frente para a corda, as mãos nela (a corda passa na frente do peito)
	var face: float = rope.face
	var f := Vector3(sin(face), 0, cos(face))
	global_position = Vector3(a.x, y, a.z) - f * 0.32
	model.rotation = Vector3(0, face, 0)
	if up and ap and _cur_anim == "RopeClimb":
		ap.speed_scale = ROPE_UP / ROPE_PULL * ap.get_animation("RopeClimb").length
	# câmera: atrás, um pouco abaixo, olhando para cima (subindo) ou para baixo (descendo)
	var want := face + PI
	yaw = lerp_angle(yaw, want, minf(1.0, dt * 2.0))
	pitch = lerpf(pitch, 0.35 if up else -0.5, minf(1.0, dt * 2.0))
	var k := minf(1.0, dt * 4.0)
	cam_side = lerpf(cam_side, 0.25, k)
	cam_h = lerpf(cam_h, 1.2 if up else 1.9, k)
	arm.spring_length = lerpf(arm.spring_length, 3.2, k)
	_place_arm()
	if (up and y >= b.y) or (not up and y <= a.y):
		var out: Vector3 = rope.out_top if up else rope.out_bot
		rope = {}
		if ap:
			ap.speed_scale = 1.0
		col.disabled = false
		global_position = out
		velocity = Vector3.ZERO
		model.rotation = Vector3(0, face + PI, 0)
		_force_anim("Idle", 0.3)
		_unholster(_veh_slot)
		_veh_slot = -1

## zona: perde vida direto (o colete não segura)
## sem fôlego embaixo d'água (swim.gd)
func drown_hurt(amount: float) -> void:
	if dead or amount <= 0.0 or immortal:
		return
	hp -= amount
	if hurt_cb.is_valid():
		hurt_cb.call(amount * 0.35)
	if hp <= 0.0:
		hp = 0.0
		killer = "agua"
		if downed:
			die_down()                   # caído na água: o abate continua de quem me derrubou
		else:
			_die()

func zone_hurt(amount: float) -> void:
	if dead or amount <= 0.0 or immortal:
		return
	hp -= amount
	if hurt_cb.is_valid():
		hurt_cb.call(amount * 0.35)
	if downed:
		down_hp -= amount
		if down_hp <= 0.0:
			killer = "zona"
			die_down()                       # o gás acabou com quem estava caído: o abate é de quem derrubou
		return
	if hp <= 0.0:
		hp = 0.0
		killer = "zona"
		if knock_cb.is_valid() and knock_cb.call():
			_knock()
		else:
			_die()

func shake(k: float) -> void:
	_shake = maxf(_shake, k)

## já na partida: os sons do jogo passam a ir pelo barramento que a atordoante abafa
func _flash_make() -> void:
	if _flash == null:
		_flash = FLASH_FX.new()
		_flash.player = self
		add_child(_flash)

func stunned(k: float) -> void:
	flashed(1.0 + 5.0 * k, 2.0 + 7.0 * k)

## granada atordoante: cego por bt s e surdo (só o zumbido, depois os sons voltando) por dt s
func flashed(bt: float, dt: float) -> void:
	_flash_make()
	_flash.hit(bt, dt)
	shake(0.5)

## morreu caído sem ninguém acabar (sangrou, gás, equipe toda caída): quem derrubou fica com o abate (e é o nome
## que aparece no chat de abates). Antes ficava o nome do último que acertou o caído (ou "zona") e, na partida
## online, o abate só contava se a morte viesse até 10 s depois do último tiro — sangrando, ninguém ganhava
func die_down() -> void:
	if dead:
		return
	if downer != "" and downer != "zona" and downer != "agua":
		killer = downer
	_die()

func _die() -> void:
	if swim:
		swim.reset()
	_eject()
	if credit_cb.is_valid() and not dead:
		credit_cb.call()                 # (online) quem fica com o abate: arruma "killer" antes do chat de abates
	if feed_cb.is_valid() and not dead:
		feed_cb.call(false)
	fin = ""
	downed = false
	reviving = null
	dead = true
	sprint = false
	cancel_use()
	if gun:
		gun.trigger = false
		gun.ads = false
		gun.equip(-1)
	if _cur_anim != "Death":                             # atropelado já caiu para trás
		_force_anim("Death", 0.15)
	if respawn_cb.is_valid():
		get_tree().create_timer(3.0).timeout.connect(respawn_cb)     # Vila de Treino: volta em 3 s
	elif death_cb.is_valid():
		death_cb.call()
	else:
		get_tree().create_timer(5.0).timeout.connect(func(): Game.go_lobby())

# ---------------- atropelado ----------------
## o corpo voa girando (velocidade v), quica e cai; o dano entra quando bate no chão (cai derrubado ou morre)
func fling(v: Vector3, dmg := 0.0, by := "") -> void:
	if dead or veh != null or fling_t > 0.0:
		return
	if air != Air.NONE or not rope.is_empty():
		if dmg > 0.0:
			killer = by
			hurt(dmg)
		return
	if emote != "":
		stop_emote()
	cancel_use()
	sprint = false
	if gun:
		gun.trigger = false
		gun.ads = false
	fling_v = v
	fling_t = 0.001
	_fl_dmg = dmg
	_fl_by = by
	_fl_bn = 0
	_tumble = 0.0
	_mpos = model.position
	# de costas para o lado para onde é empurrado: cai para trás, deitado
	if Vector2(v.x, v.z).length() > 0.1:
		model.rotation.y = atan2(-v.x, -v.z)
	_force_anim("Death", 0.08)

func _fling_process(dt: float) -> void:
	fling_t += dt
	fling_v.y -= GRAVITY * dt
	fling_v.x *= 1.0 - 0.35 * dt
	fling_v.z *= 1.0 - 0.35 * dt
	velocity = fling_v
	move_and_slide()
	if is_on_wall():
		fling_v.x *= 0.2
		fling_v.z *= 0.2
	if (is_on_floor() and fling_t > 0.12 and fling_v.y <= 0.0) or fling_t > 3.0:
		_fling_end()

func _fling_end() -> void:
	fling_t = 0.0
	fling_end_ms = Time.get_ticks_msec()
	model.rotation.x = 0.0
	model.position = _mpos
	velocity = Vector3.ZERO
	if _fl_dmg > 0.0 and not dead:
		killer = _fl_by
		hurt(_fl_dmg)
	_fl_dmg = 0.0
	if dead:
		if _cur_anim != "Death":                         # já está caindo para trás: não recomeça
			_force_anim("Death", 0.12)
	elif downed:
		_force_anim("DownIdle", 0.35)
		busy = 0.8
	else:
		_force_anim("Idle", 0.4)

## salvo por um parceiro (pager): volta à partida caindo do céu, na altura do avião, em cima de quem salvou
func sky_revive(at: Vector3) -> void:
	tp_n += 1
	if swim:
		swim.reset()
	dead = false
	downed = false
	vanished = false
	hp = 100.0
	down_hp = 100.0
	knocks = 0
	boost = 0.0
	stun = 0.0
	if _flash:
		_flash.clear()
	killer = ""
	reviving = null
	revive_p = 0.0
	busy = 0.0
	set_stance(Stance.STAND)
	global_position = at
	velocity = Vector3(0, -3.0, 0)
	if drop:
		drop = null
	air = Air.FALL
	air_t = 0.0
	_gh_t = 0.0
	col.disabled = false
	model.visible = true
	_force_anim("FreeFall", 0.2)
	wind.volume_db = -30.0
	wind.play()

## volta a viver (Vila de Treino) num ponto
## posto no chão de propósito (rodada nova do Contra Squad): sem queda pendente, sem paraquedas, sem dano de queda
## guardado. Antes, quem estava caindo (do morro do começo, de um prédio) continuava "em queda" no lugar novo e, ao
## tocar o chão, levava o dano da queda inteira (podia morrer)
func ground_reset() -> void:
	if air != Air.NONE:
		air = Air.NONE
		air_t = 0.0
		if chute:
			chute.call("collapse")
		if wind:
			wind.stop()
		if flutter:
			flutter.stop()
	_wing_end()
	_wslide = Vector3.ZERO
	pouso_asa = 0.0
	ledge = false
	_fall_v = 0.0
	_air = 0.0
	_jumped = false

func revive(at: Vector3) -> void:
	tp_n += 1
	if swim:
		swim.reset()                  # nadando (ou preso embaixo do mapa) não continua nadando no lugar novo
	dead = false
	downer = ""
	hp = 100.0
	boost = 0.0
	stun = 0.0
	if _flash:
		_flash.clear()
	global_position = at
	velocity = Vector3.ZERO
	set_stance(Stance.STAND)
	_force_anim("Idle", 0.2)

## usar kit/bebida: leva um tempo (anda devagar enquanto isso); levar dano ou pular cancela
func use_item(key: String) -> void:
	if emote != "":
		stop_emote()
	if dead or air != Air.NONE or inv.count(key) <= 0 or using == key:
		return
	var it: Dictionary = DZItems.ITEMS[key]
	# caído só usa a adrenalina (e não enquanto um parceiro reanima); a adrenalina só se usa caído
	if downed != (String(it.type) == "adren") or (downed and revive_p > 0.0):
		return
	if toss_t >= 0.0:
		cancel_use()                 # ainda jogando a lata: ela cai da mão
	if it.type == "heal" and hp >= float(it.cap) - 0.5:
		return
	if using == "pneu":
		cancel_use()                 # largou a troca do pneu no meio: o carro desce no aro
	if it.type == "fuel":
		# galão: só com um veículo perto (ou o meu, parado) e sem o tanque cheio
		var V = _vehicles()
		fuel_veh = V.fuel_target() if V else null
		if fuel_veh == null:
			return
	if it.type == "tire":
		# pneu: só com uma roda furada perto (carro parado e ninguém dirigindo)
		var V2 = _vehicles()
		tire_job = V2.tire_target() if V2 else {}
		if tire_job.is_empty():
			return
	using = key
	use_t = 0.0
	use_len = it.time
	if gun:
		gun.ads = false
		gun.trigger = false
	var snd := {"bandagem": "bandagem", "socorros": "pegar", "energetico": "pegar", "analgesico": "remedio_pegar",
		"galao": "galao_abastecer", "pneu": "pneu_trocar", "adrenalina": "remedio_pegar"}.get(key, "pegar") as String
	_use_snd = load("res://assets/sfx/armas/%s.ogg" % snd)
	_play_sfx(_use_snd, 0.0, {"energetico": -9.0, "analgesico": -8.0, "galao": -4.0, "pneu": -3.0}.get(key, -3.0))

## onde ficar para trocar o pneu: do lado de fora da roda, a um braço de distância
func _tire_spot() -> Vector3:
	var car: Node3D = tire_job.v
	var vw: Node3D = (car._wheels as Array)[int(tire_job.w)]
	var c := vw.global_position
	var ax := vw.global_basis.x
	if ax.dot(c - car.global_position) < 0.0:
		ax = -ax
	ax.y = 0.0
	return c + ax.normalized() * 0.78

## gerente de veículos da partida (o galão procura o veículo perto)
func _vehicles():
	var m = get_tree().current_scene if is_inside_tree() else null
	return m.get("vehicles") if m else null

## parou no meio (X do círculo, tiro, dano, pulo, veículo...): o som do item para junto (bandagem enrolando,
## galão despejando)
var _use_snd: AudioStream
func cancel_use() -> void:
	if using != "" and sfx and sfx.playing and sfx.stream == _use_snd:
		sfx.stop()
	fuel_veh = null
	if not tire_job.is_empty() and is_instance_valid(tire_job.v):
		tire_job.v.macaco(-1, 0.0)             # parou no meio: o carro desce de novo no aro
	tire_job = {}
	using = ""
	if toss_t >= 0.0:
		# interrompeu a jogada (atirou, entrou no carro, caiu...): a lata cai da mão ali mesmo
		toss_t = -1.0
		if not tossed:
			tossed = true
			if gun:
				gun.toss_release(true)

func _finish_use() -> void:
	var key := using
	using = ""
	var it: Dictionary = DZItems.ITEMS[key]
	if it.type == "fuel":
		var V = _vehicles()
		var fv = fuel_veh
		fuel_veh = null
		if V == null or not V.can_fuel(fv, 0.8) or inv.take(key, 1) <= 0:
			return
		used[key] = int(used.get(key, 0)) + 1
		V.refuel(fv, float(it.liters))
		if gun:
			gun.drop_galao(fv if veh == fv else null)       # e larga o galão vazio no chão
		return
	if it.type == "tire":
		var V3 = _vehicles()
		var tj := tire_job
		tire_job = {}
		if V3 == null or tj.is_empty() or not V3.can_tire(tj.v, int(tj.w), 0.6) or inv.take(key, 1) <= 0:
			if not tj.is_empty() and is_instance_valid(tj.v):
				tj.v.macaco(-1, 0.0)
			return
		used[key] = int(used.get(key, 0)) + 1
		V3.fix_tire(tj.v, int(tj.w))
		if gun:
			gun.refresh()
		return
	if it.type == "adren":
		# adrenalina: aplicada até o fim, levanta sozinho (como reanimado por um parceiro) e ganha um pouco de energia
		if not downed or dead or inv.take(key, 1) <= 0:
			return
		used[key] = int(used.get(key, 0)) + 1
		revive_up(true)
		boost = minf(100.0, boost + 25.0)
		return
	if inv.take(key, 1) <= 0:
		return
	used[key] = int(used.get(key, 0)) + 1      # missões
	if key == "energetico" and not dead:
		toss_t = 0.0                 # e joga a lata vazia no chão
		tossed = false
	if it.type == "heal":
		hp = minf(float(it.cap), hp + float(it.hp)) if key == "bandagem" else maxf(hp, minf(float(it.cap), float(it.hp)))
	else:
		boost = minf(100.0, boost + float(it.boost))

## onde soltar algo: aos pés, um pouco à frente
## degraus (entrada das casas, calçadas, escadas): andando contra um degrau baixo, o personagem sobe sozinho
const STEP_H := 0.42
func _step_up(dt: float) -> void:
	if not is_on_floor() or velocity.y > 0.5:
		return
	var hv := Vector3(velocity.x, 0, velocity.z)
	if hv.length() < 0.2:
		return
	var ahead := hv.normalized() * maxf(hv.length() * dt, 0.12)
	var tr := global_transform
	if not test_move(tr, ahead):
		return                                   # nada na frente
	var up := Vector3(0, STEP_H, 0)
	if test_move(tr, up):
		return                                   # teto em cima
	var t2 := tr.translated(up)
	var hit := KinematicCollision3D.new()
	if test_move(t2, ahead, hit):
		# andando na diagonal encostado numa parede (escada com parede do lado): o degrau está na frente e a
		# parede do lado; escorrega pela parede e tenta de novo só com o que sobra para a frente
		var n := hit.get_normal()
		n.y = 0.0
		if n.length() < 0.5:
			return
		n = n.normalized()
		var slid := ahead - n * ahead.dot(n)
		if slid.length() < 0.04 or test_move(t2, slid):
			return                               # alto demais: é parede, não degrau
		ahead = slid
	var t3 := t2.translated(ahead)
	var col := KinematicCollision3D.new()
	if not test_move(t3, -up, col):
		return                                   # não tem chão do outro lado
	if col.get_normal().y < 0.7:
		return
	var rise: float = (t3.origin + col.get_travel()).y - tr.origin.y
	if rise > 0.02:
		global_position.y += rise + 0.01

func drop_pos() -> Vector3:
	var f := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var p := global_position + f * 0.6 + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p - Vector3(0, 3.0, 0))
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return (h.position as Vector3) + Vector3(0, 0.02, 0) if not h.is_empty() else p

## pegar um item do chão (id do loot). Devolve false se não coube na mochila.
## Item de caixa de loot (deathbox.gd): vira um pedido para a caixa (ela entrega pelo receive abaixo).
func pick(id: int) -> bool:
	if loot == null or dead or not loot.items.has(id):
		return false
	var it: Dictionary = loot.items[id]
	if it.has("box"):
		return boxes != null and boxes.request(id)
	var got := receive(it)
	if got <= 0:
		return false
	if got >= int(it.n):
		loot.remove(id)
	else:
		it.n = int(it.n) - got
	return true

## recebe um item (do chão ou de uma caixa) pelas regras do inventário: arma vai para um lugar (a que estava
## sai), munição/kits/granadas/acessórios entram até onde cabe, capacete/colete/mochila trocam com o atual.
## slot = lugar da arma (0, 1 ou 2 para pistola; -1 = escolhe). Devolve quantos entraram (0 = nada).
func receive(it: Dictionary, slot := -1) -> int:
	var key: String = it.key
	var got := 0
	if DZItems.WEAPONS.has(key):
		var pistol: bool = DZItems.WEAPONS[key].kind == "pistol"
		if slot >= 0 and pistol != (slot == 2):
			return 0
		if slot < 0:
			slot = inv.free_slot(key)
			if slot < 0:
				slot = 2 if pistol else (inv.hand if inv.hand in [0, 1] else 0)
		var old = inv.slots[slot]
		var na: Dictionary = (it.get("att", {}) as Dictionary).duplicate()
		# acessório que não serve nesta arma (ex.: luneta tática fora de sniper) não fica nela: cai solto do lado
		for sn in na.keys():
			var ak := String(na[sn])
			if ak == "" or not DZItems.att_fits(key, ak):
				na.erase(sn)
				if ak != "" and DZItems.ITEMS.has(ak):
					_shed(ak, 1, {})
		# troca de arma: o que estava na arma que sai e serve na nova (com o encaixe livre) passa para ela; o resto cai
		# com a arma que sai. A luneta tática só passa de sniper para sniper (att_fits)
		if old != null and old.get("att") is Dictionary:
			var oa: Dictionary = old.att
			for sn2 in oa.keys():
				var ak2 := String(oa[sn2])
				if ak2 != "" and not na.has(sn2) and DZItems.att_fits(key, ak2):
					na[sn2] = ak2
					oa.erase(sn2)
		inv.slots[slot] = {"id": key, "mag": int(it.get("mag", 0)), "att": na}
		if old != null:
			_shed_weapon(old)
		_auto_attach()
		if gun:
			if inv.hand < 0:
				gun.equip(slot)
			else:
				gun.refresh()
		got = 1
	elif key.begins_with("ammo:") or ["heal", "boost", "throw", "shield", "att", "money", "fuel", "tire", "adren"].has(String(DZItems.ITEMS.get(key, {}).get("type", ""))):
		var it_type := "ammo" if key.begins_with("ammo:") else String(DZItems.ITEMS[key].type)
		if it_type == "att" and _try_attach(key):
			got = 1
		else:
			got = inv.fits(key, int(it.n))
			if got <= 0:
				return 0
			inv.add(key, got)
			if it_type == "ammo" and gun and gun.has_weapon() and int(inv.weapon().mag) == 0:
				gun.reload()
	elif DZItems.ITEMS.has(key):
		var t: String = DZItems.ITEMS[key].type
		var lv: int = DZItems.ITEMS[key].lv
		if t == "helmet":
			if inv.helmet != "":
				_shed(inv.helmet, 1, {"hp": inv.helmet_hp})
			inv.helmet = key
			inv.helmet_hp = float(it.get("hp", DZItems.ITEMS[key].hp))
		elif t == "vest":
			if inv.vest != "":
				_shed(inv.vest, 1, {"hp": inv.vest_hp})
			inv.vest = key
			inv.vest_hp = float(it.get("hp", DZItems.ITEMS[key].hp))
		elif t == "bag":
			if inv.bag > 0:
				_shed("mochila%d" % inv.bag, 1, {})
			inv.bag = lv
		got = 1
	if got > 0:
		_play_sfx(load("res://assets/sfx/armas/pegar.ogg"), randf_range(-0.05, 0.05), -6.0)
	return got

## o que saiu do lugar numa troca: cai no chão aos pés (ou, pegando de uma caixa, vai para dentro dela).
## auto_ok: a coleta automática pode pegar de novo (balas do pente que nenhuma arma usa: se o jogador pegar
## depois uma arma desse calibre, elas voltam sozinhas); o resto que ele soltou ela não pega
func _shed(key: String, n: int, x: Dictionary, auto_ok := false) -> void:
	if shed_cb.is_valid():
		shed_cb.call(key, n, x)
	elif loot:
		var lid: int = loot.add(key, n, drop_pos(), randf() * TAU, x)
		if not auto_ok:
			no_auto[lid] = true

## arma que sai (trocada por outra ou solta pela mochila): cai vazia e sem acessórios.
##  - balas do pente: se alguma arma que fica (a nova ou a outra) usa o mesmo calibre, vão para a mochila (o que
##    não couber cai do lado); se nenhuma usa, caem numa caixa de munição separada da arma;
##  - luneta, mira e silenciador que não passaram para a arma nova (receive) caem soltos ao lado (pegar de novo
##    encaixa sozinho na arma que aceitar).
## Pegando de uma caixa de loot (shed_cb), tudo isso vai separado para dentro da caixa
func _shed_weapon(w: Dictionary) -> void:
	var n := int(w.get("mag", 0))
	var cal := String(DZItems.WEAPONS.get(String(w.id), {}).get("cal", ""))
	if n > 0 and cal != "":
		var ck := "ammo:" + cal
		var fica := 0
		if inv.usa_calibre(cal):
			fica = inv.fits(ck, n)
			inv.add(ck, fica)
		if n - fica > 0:
			_shed(ck, n - fica, {}, true)
	var att = w.get("att", {})
	if att is Dictionary:
		for sn in att:
			var ak := String(att[sn])
			if ak != "" and DZItems.ITEMS.has(ak):
				_shed(ak, 1, {})
	_shed(String(w.id), 1, {"mag": 0, "att": {}})

## dá para encaixar esse acessório direto numa arma agora?
func can_attach(key: String) -> bool:
	var slot_name := String(DZItems.ITEMS.get(key, {}).get("slot", ""))
	if slot_name == "":
		return false
	for i in [inv.hand, 0, 1, 2]:
		if i >= 0 and inv.slots[i] != null and DZItems.att_fits(inv.slots[i].id, key) and not (inv.slots[i].att as Dictionary).has(slot_name):
			return true
	return false

## encaixa um acessório numa arma que aceita (e que ainda não tem um daquele tipo)
func _try_attach(key: String) -> bool:
	var slot_name: String = DZItems.ITEMS[key].slot
	for i in [inv.hand, 0, 1, 2]:
		if i < 0 or inv.slots[i] == null:
			continue
		var w: Dictionary = inv.slots[i]
		if DZItems.att_fits(w.id, key) and not (w.att as Dictionary).has(slot_name):
			w.att[slot_name] = key
			if gun:
				gun.refresh()
			return true
	return false

# ---------------- mochila: acessórios e armas (tela da mochila) ----------------
## põe um acessório da mochila na arma i (o que estava no encaixe volta para a mochila). false = não serve
func install_att(i: int, key: String) -> bool:
	if i < 0 or i > 2 or inv.slots[i] == null or inv.count(key) <= 0:
		return false
	var w: Dictionary = inv.slots[i]
	if not DZItems.att_fits(w.id, key):
		return false
	var sn: String = DZItems.ITEMS[key].slot
	inv.take(key, 1)
	var old := String((w.att as Dictionary).get(sn, ""))
	w.att[sn] = key
	if old != "":
		inv.add(old, 1)                 # troca: mesmo tamanho, sempre cabe
	if gun:
		gun.refresh()
	return true

## tira o acessório do encaixe e guarda na mochila (sem espaço: cai no chão)
func remove_att(i: int, sn: String, to_ground := false) -> bool:
	if i < 0 or i > 2 or inv.slots[i] == null:
		return false
	var w: Dictionary = inv.slots[i]
	var key := String((w.att as Dictionary).get(sn, ""))
	if key == "":
		return false
	w.att.erase(sn)
	if not to_ground and inv.fits(key, 1) >= 1:
		inv.add(key, 1)
	else:
		_shed(key, 1, {})
	if gun:
		gun.refresh()
	return true

## passa o acessório do encaixe da arma i para a arma j (se a j já tiver um, os dois trocam)
func move_att(i: int, sn: String, j: int) -> bool:
	if i == j or i < 0 or j < 0 or i > 2 or j > 2 or inv.slots[i] == null or inv.slots[j] == null:
		return false
	var a: Dictionary = inv.slots[i].att
	var b: Dictionary = inv.slots[j].att
	var key := String(a.get(sn, ""))
	if key == "" or not DZItems.att_fits(inv.slots[j].id, key):
		return false
	var other := String(b.get(sn, ""))
	if other != "" and not DZItems.att_fits(inv.slots[i].id, other):
		return false
	b[sn] = key
	if other != "":
		a[sn] = other
	else:
		a.erase(sn)
	if gun:
		gun.refresh()
	return true

## troca as duas armas principais de lugar (a da mão continua na mão)
func swap_weapons() -> void:
	var t = inv.slots[0]
	inv.slots[0] = inv.slots[1]
	inv.slots[1] = t
	if inv.hand == 0:
		inv.hand = 1
	elif inv.hand == 1:
		inv.hand = 0
	if gun:
		gun.refresh()

## pegar uma arma do chão direto num lugar (1 ou 2 para as principais, 3 para pistola); a que estava cai no chão
func pick_weapon_to(id: int, slot: int) -> bool:
	if loot == null or dead or not loot.items.has(id):
		return false
	var it: Dictionary = loot.items[id]
	if not DZItems.WEAPONS.has(String(it.key)):
		return false
	if (DZItems.WEAPONS[String(it.key)].kind == "pistol") != (slot == 2):
		return false
	if it.has("box"):
		return boxes != null and boxes.request(id, slot)
	if receive(it, slot) <= 0:
		return false
	loot.remove(id)
	return true

## depois de pegar uma arma: põe nela os acessórios soltos que servirem
func _auto_attach() -> void:
	for k in ["luneta_tat", "luneta8", "luneta6", "luneta4", "luneta3", "luneta2", "holo", "silenciador"]:
		if inv.count(k) > 0 and _try_attach(k):
			inv.take(k, 1)

## soltar do inventário (n = quantos)
func drop_item(key: String, n: int) -> void:
	if loot == null:
		return
	var k: int = inv.take(key, n)
	if k > 0:
		_shed(key, k, {})

func drop_weapon(i: int) -> void:
	if loot == null or inv.slots[i] == null:
		return
	var w: Dictionary = inv.slots[i]
	inv.slots[i] = null
	_shed_weapon(w)
	if inv.hand == i:
		inv.hand = -1
	if gun:
		gun.refresh()

func drop_armor(t: String) -> void:
	if loot == null:
		return
	if t == "helmet" and inv.helmet != "":
		_shed(inv.helmet, 1, {"hp": inv.helmet_hp})
		inv.helmet = ""
	elif t == "vest" and inv.vest != "":
		_shed(inv.vest, 1, {"hp": inv.vest_hp})
		inv.vest = ""
	elif t == "bag" and inv.bag > 0 and inv.used() <= DZItems.BAG_CAP[0]:
		_shed("mochila%d" % inv.bag, 1, {})
		inv.bag = 0

## nível do capacete ou do colete vestido (0 = nenhum)
static func eq_lv(key: String) -> int:
	if key == "" or not DZItems.ITEMS.has(key):
		return 0
	return int(DZItems.ITEMS[key].get("lv", 1))

## O jogador (e a câmera presa nele) anda a cada quadro desenhado, não no passo fixo da física (60 por segundo):
## com o celular desenhando 45 ou 50 quadros por segundo, uns quadros tinham 2 passos de física e outros 1, e o
## personagem e a câmera andavam aos trancos (o mesmo acima de 60: quadro sem passo = imagem parada). O tempo de
## um quadro lento conta no máximo 50 ms (como antes: no máximo 3 passos de física por quadro).
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	# "Não mostrar" nas configurações: nada no modelo (a proteção continua)
	var eq := Vector2i(eq_lv(inv.helmet), eq_lv(inv.vest)) if preload("res://scripts/equip.gd").visivel() else Vector2i.ZERO
	if eq != _eq_on:
		# a mochila muda de lugar quando o colete entra ou sai (vai por cima dele)
		if (eq.y > 0) != (_eq_on.y > 0) and _bag_on > 0:
			_bag_on = -1
		_eq_on = eq
		preload("res://scripts/equip.gd").wear(model, eq.x, eq.y)
	if int(inv.bag) != _bag_on:
		_bag_on = int(inv.bag)
		if not model.has_meta("chav"):
			model.set_meta("chav", preload("res://scripts/chaveiros.gd").equipados())   # meus chaveiros vão na mochila
		preload("res://scripts/mochila.gd").wear(model, _bag_on, load("res://scripts/outfit.gd").bag_skin(_bag_on))
	_physics_process_dz(minf(dt, 0.05))
	preload("res://scripts/perf.gd").add("jogador", t0)
