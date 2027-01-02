## Armas do jogador: na mão (as duas mãos na arma, apontando para onde a mira está), nas costas
## (as duas principais cruzadas) e a pistola na coxa.
##  - Atirar: o tiro sai do centro da tela (mira) e vai até o alcance da arma; acerta o mapa (poeira e
##    marca de bala) e os bots (sangue, dano maior na cabeça, capacete/colete seguram parte); escopeta
##    solta 9 bagos abertos; recuo sobe a mira e a arma dá um tranco para trás; clarão no cano e
##    traçante; som real de cada arma (perto e longe).
##  - Automáticas atiram segurando o botão; as outras um tiro por toque (escopeta de bomba/sniper com o
##    tempo de manejo).
##  - Recarregar: a mão esquerda tira o pente e põe outro (escopeta: cartucho por cartucho), com o som;
##    vazia, recarrega sozinha se tiver munição do calibre.
##  - Mirar: aproxima a câmera do ombro e fecha o campo de visão (luneta 2x/4x/8x aproxima mais).
##  - Granada na mão: segurar o botão de atirar mostra a curva do arremesso; soltar joga.
extends Node3D

const DZItems = preload("res://scripts/items.gd")
const DZModels = preload("res://scripts/models.gd")
const HOLD = preload("res://scripts/hold.gd")
const NADE = preload("res://scripts/nade.gd")
const LATA = preload("res://scripts/lata_chao.gd")
const DIST = preload("res://scripts/distancias.gd")
const FIRE = preload("res://scripts/fire.gd")
const SHIELD = preload("res://scripts/shield.gd")
const GunSkin = preload("res://scripts/gun_skin.gd")
const INCL = preload("res://scripts/inclinar.gd")
const TIROS = preload("res://scripts/tiros.gd")
const LIGHT_T := 0.5            # molotov: tempo para acender o pano com o isqueiro
const NADE_GRIP = HOLD.NADE_GRIP   # granada/coquetel na mão direita (medidas em hold.gd)

var player
var inv
var shots_fired := 0         # disparos (precisão no fim da partida)
var shots_hit := 0           # disparos que acertaram alguém
var bots
var loot
var hold
var skel: Skeleton3D
var wnode: Node3D
var wmesh: MeshInstance3D
var att_scope: MeshInstance3D
var att_muzzle: MeshInstance3D
var backs: Array = []
var trigger := false
var _pressed := false           # toque rápido no botão (mesmo que solte antes do próximo quadro)
var _fire_buf := 0.0            # tocou para atirar enquanto a arma ainda não podia: atira assim que puder (até 0,15 s)
var ads := false
var reloading := false
var rl_t := 0.0
var rl_len := 1.0
var rl_in := 0.75               # quando o pente encaixa (a munição entra aqui, não no fim)
var rl_done := false            # munição já entrou nesta recarga
var rl_snd := ""                # som desta recarga (tocado em duas partes, junto com a mão)
var rl_cut := -1.0              # fim da 1ª parte do som (tirando o pente)
var rl_p2 := -1.0               # quando começa a 2ª parte (colocando o pente)
var rl_w = null                 # arma que está sendo recarregada
var cd := 0.0
var bloom := 0.0
var ready_t := 9.0
var draw_t := 0.0
var aim_w := 0.0
var kick := 0.0
## escopeta de bomba ("PU" em items.gd): depois do tiro e no fim da recarga a telha vai para trás e volta, com o som
## da bombada e a mão esquerda junto; o shader da arma (m870dz.gdshader) empurra as peças com COLOR.a = 0
const PUMP_T0 := 0.12            # espera depois do tiro (o coice assenta)
const PUMP_IN := 0.12            # puxando para trás (o 1º estalo do som)
const PUMP_STAY := 0.03          # parada lá atrás
const PUMP_OUT := 0.12           # empurrando para a frente (o 2º estalo)
var _pump_t := -1.0              # tempo desde o tiro; -1 = parada
var _pump_snd := false           # o som ainda vai tocar quando a telha começar a andar
var _pump_m: ShaderMaterial = null   # material da arma na mão (cópia com a "bomba" ou o "abre")
## escopeta de dobradiça ("AB" = ângulo dos canos abertos, graus; "AH" = pino da dobradiça [x, y] cm, em items.gd):
## na recarga a trava abre e os canos descem com a mão esquerda na telha; a mão vai ao colete, põe um cartucho em
## cada cano, volta para a telha e levanta os canos até fechar. O shader da arma (serradadz.gdshader) gira as peças
## com COLOR.a = 0 em volta do pino ("abre"); a munição entra no estalo de fechar
const BRK_OPEN := 0.20           # canos descendo (o batente do som serrada_abre)
const BRK_EJ := 0.26             # o extrator joga os dois cartuchos vazios para trás
const BRK_LEAVE := 0.30          # a mão sai da telha
const BRK_POCKET := 0.58         # a mão chega no bolso da frente (começa o som serrada_carrega)
const BRK_OUT := 0.84            # sai do bolso com dois cartuchos lado a lado na pinça
const BRK_PRE := 1.14            # as pontas dos dois na boca das câmaras
const BRK_SEAT := 1.32           # empurrou os dois de uma vez: as bases encostam na culatra
const BRK_SHUT := 0.45           # o som de fechar começa esse tanto antes do fim da recarga
const BRK_SNAP := 0.17           # no som de fechar: o estalo (os canos acabaram de subir)
const BRK_CLOSE := 0.16          # canos subindo
const BRK_GAP := 0.024           # entre os eixos dos dois canos (m)
const BRK_PINCH := [0.95, 0.8, 0.85, 1.05, 1.15]  # dedos da esquerda segurando os cartuchos pela base (pontas para baixo)
const BRK_REACH := [0.55, 0.45, 0.5, 0.6, 0.7]    # entrando no bolso: dedos meio abertos
var _brk_snd := 0                # recarga andando: 1 = vazios jogados, 2 = som dos cartuchos, 3 = som de fechar
var _shell: Node3D = null        # os dois cartuchos na mão esquerda ("CT" em items.gd), postos na pinça pelo hold.gd
var _ej: Array = []              # cartuchos vazios voando ou no chão: [nó, velocidade, giro (eixo * rad/s), tempo, chão (y)]
var _ej_i := 0                   # próximo a ser reaproveitado quando todos estão em uso
const EJ_MAX := 8
## escopeta de pente ("MP" em items.gd = o pente sozinho, com a origem no meio da boca dele; Saiga): na recarga a mão
## esquerda pega o pente pelo lado esquerdo ("MH": palma [frente, eixo, lado] cm a partir da boca do pente), aperta o
## retém e o pente bascula para a frente em volta da quina da frente do poço e sai para baixo ("MR": [frente, eixo]
## da quina, graus basculando, cm saindo). Com cartuchos, a mão leva o pente até a cintura e volta com outro; vazio,
## a mão solta e ele cai no chão. O novo entra inclinado pela boca do poço, bascula para trás até o estalo (a munição
## entra aí); se estava vazio, a mão ainda puxa a manivela ("CH": pá [x, y, lado] cm) até o fim e solta. A cada tiro
## o ferrolho ("BO" = curso, cm) vai para trás e volta e um cartucho vazio ("CT") sai pela janela da direita ("EJ").
## Por arma: "MT" estica os tempos, "SN" é o começo do nome dos sons, "MX" solta no chão até o pente com munição (o
## tambor), "MQ" muda o bolso [frente, fora, cima] (m), "MF" a pegada dos dedos, "MB" as pontas que batem no chão e
## "ML" como ele deita lá (ver _mag_drop)
const MAG_T := {"reach": 0.28, "rock": 0.40, "out": 0.58, "up": 0.98, "in": 1.08, "new": 1.16, "up2": 1.26,
	"under": 1.62, "seat": 1.78, "click": 1.90, "leave": 1.98, "end": 2.30}
const MAG_TE := {"reach": 0.26, "rock": 0.36, "out": 0.45, "up": 0.78, "in": 0.86, "new": 0.86, "up2": 0.98,
	"under": 1.32, "seat": 1.46, "click": 1.56, "leave": 1.62, "hdl": 1.86, "rack": 2.02, "slam": 2.06, "end": 2.42}
# solta no chão o pente que ainda tem munição ("MX": o tambor não cabe no bolso) e pega outro: como o vazio, sem a manivela
const MAG_TX := {"reach": 0.26, "rock": 0.36, "out": 0.45, "up": 0.78, "in": 0.86, "new": 0.86, "up2": 0.98,
	"under": 1.32, "seat": 1.46, "click": 1.56, "leave": 1.62, "end": 1.94}
const MAG_PK := [0.11, 0.07, 0.03]          # bolso do pente: da junta do quadril esquerdo [frente, fora, cima] (m)
## pistola ("MD": o pente cai sozinho): o polegar direito aperta o retém em "reach" e o pente velho escorrega do punho
## caindo até "out" (aí solta no ar); a mão esquerda já vai direto ao porta-pentes ("up" a "in"), pega o novo de cabeça
## para baixo ("new"), gira trazendo ele em pé por baixo do punho ("under"), enfia até quase o fim ("seat") e bate com a
## palma ("click": a munição entra). Vazia, o ferrolho está travado atrás ("SL"): a mão passa por cima, a palma pega a
## traseira do ferrolho ("hdl"), puxa um pouco ("rack") e solta: ele bate na frente ("slam")
const MAG_TP := {"reach": 0.06, "rock": 0.06, "out": 0.24, "up": 0.30, "in": 0.40, "new": 0.47, "up2": 0.55,
	"under": 0.84, "seat": 0.98, "click": 1.06, "leave": 1.12, "end": 1.42}
const MAG_TPE := {"reach": 0.06, "rock": 0.06, "out": 0.24, "up": 0.30, "in": 0.40, "new": 0.47, "up2": 0.55,
	"under": 0.84, "seat": 0.98, "click": 1.06, "leave": 1.12, "hdl": 1.36, "rack": 1.46, "slam": 1.49, "end": 1.82}
const MD_G := 9.0                           # o pente velho escorregando do punho (m/s²)
const MD_SEAT := 0.012                      # quanto falta para o pente novo encaixar quando a palma bate (m)
const SL_PULL := 0.004                      # a mão puxa o ferrolho travado mais um pouco antes de soltar (m)
const MAG_PF := [0.35, 0.5, 0.72, 0.8, 0.86]       # pistola: palma embaixo da base, dedos subindo pela frente do pente
const MAG_PUSH := [0.12, 0.18, 0.24, 0.3, 0.36]    # pistola: palma aberta empurrando a base (os dedos por fora do punho)
const MAG_GRAB := [0.3, 0.62, 0.68, 0.72, 0.78]    # dedos dando a volta na frente do pente
const MAG_OPEN := [0.25, 0.25, 0.3, 0.35, 0.4]     # mão vazia (soltou o pente vazio)
const MAG_RACK := [0.95, 0.8, 0.85, 1.05, 1.15]    # pinça na pá da manivela
const MAG_ENC := 0.24            # no som <SN>_encaixa: o estalo
var _mag: MeshInstance3D = null  # o pente na mão (cópia do material: quantos cartuchos aparecem)
var _mag_m: ShaderMaterial = null
var _mag_empty := false          # esta recarga começou com o pente vazio
var _mag_dump := false           # o pente velho cai no chão (vazio, ou "MX")
var _mag_S: Dictionary = {}      # os tempos desta recarga (_mag_tl)
var _mag_n0 := 0                 # cartuchos no pente velho / no novo
var _mag_n1 := 0
var _mag_ev := 0                 # sons e queda já feitos nesta recarga
var _mag_seen := false           # a mão mexeu no pente neste quadro (senão ele some)
var _mdrop: Array = []           # pentes soltos caindo ou no chão: [nó, velocidade, giro, tempo, chão (y), pontas, deitado]
const BOLT_BACK := 0.035         # ferrolho indo para trás depois do tiro (s)
const BOLT_STAY := 0.012
const BOLT_FWD := 0.07
const BOLT_EJ := 0.02            # o cartucho vazio sai aqui
var _bolt_t := -1.0              # tempo desde o tiro; -1 = parado
## fuzil de ferrolho de manejo ("BA" = graus que a alavanca levanta, "BH" = eixo da haste [y, lado] cm e "CH" = bola da
## alavanca abaixada [x, y, lado] cm, em items.gd; KSVK): depois de cada tiro (e no fim da troca do pente vazio) a mão
## esquerda sai do guarda-mão, pega a bola da alavanca, levanta, puxa o ferrolho até o fim (o estojo vazio sai pela
## janela da direita, "EJ"), empurra de volta, abaixa a alavanca, solta e volta ao guarda-mão. O shader da arma
## (ksvkdz.gdshader) gira a alavanca em volta da haste ("giro") e anda com ela e com o ferrolho ("ferrolho"); o som
## ferrolho_manejo começa quando a mão pega a alavanca ("grab")
const BA_T := {"go": 0.06, "grab": 0.28, "lift": 0.38, "back": 0.54, "hold": 0.58, "fwd": 0.72, "shut": 0.80, "free": 0.86,
	"end": 1.08}
const BA_GRIP := [0.9, 0.85, 0.9, 1.05, 1.15]     # pinça na bola da alavanca
var _ba_t := -1.0                # tempo desde o começo do manejo; -1 = parado
var _ba_after := false           # a troca de pente começou com o pente vazio: maneja quando acabar
var _ba_rl := false              # pediu a recarga no meio do manejo: recarrega quando acabar
## Kar98 ("BR" em items.gd): o manejo é da mão direita (a bola da alavanca fica na direita, logo acima do punho) e a
## esquerda fica no guarda-mão. "CL" = base do carregador encaixado na guia [x, y] cm: a recarga abre o ferrolho, pega
## um carregador ("CM") na bolsa da frente do cinto, encaixa na guia, o polegar empurra os cartuchos para o depósito (um
## estalo por cartucho, a munição entra um por um), fecha o ferrolho (o carregador vazio "CV" pula fora) e volta ao
## punho. Com luneta a montagem tampa a guia: os cartuchos ("CR") entram um por um pela janela ("CB" = [x, y] cm do meio
## do cartucho de cima do depósito); atirar no meio para depois do cartucho que está na mão
const BR_GRIP := [0.9, 0.8, 0.95, 1.1, 1.2]       # pinça direita na bola da alavanca
const BR_FIST := [1.0, 1.0, 1.0, 1.0, 1.0]        # dedos fechados no punho
const CL_HOLD := [0.85, 0.7, 1.0, 1.15, 1.25]     # carregador (ou cartucho) na pinça
const CL_PUSH := [0.05, 0.95, 1.15, 1.25, 1.35]   # polegar esticado empurrando os cartuchos, dedos fechados
const CL_ONE := 0.62                              # com luneta: cada cartucho (bolso, janela, empurra)
const CLIP_Y1 := 0.0072                           # carregador (o mesmo do kar98dz.gdshader): eixo do cartucho de baixo
const CLIP_P := 0.012                             # entre um cartucho e o próximo
const CLIP_BOCA := -0.004                         # o cartucho entra no depósito quando o eixo passa daqui
const CLIP_H := 0.064
const CLIP_PINCH := Vector3(0.0, 0.055, -0.004)   # onde a pinça segura o carregador (espaço dele)
const RND_PINCH := Vector3(0.0, 0.0, 0.025)       # onde a pinça segura o cartucho (perto da base)
var _clip: MeshInstance3D = null                  # carregador na mão e na guia (cópia do material: "desce", "cartuchos")
var _clip_m: ShaderMaterial = null
var _rnd: MeshInstance3D = null                   # cartucho na pinça (recarga com luneta)
var _cl_S := {}                                   # tempos desta recarga
var _cl_n := 0                                    # cartuchos desta recarga
var _cl_in := 0                                   # quantos já entraram no depósito
var _cl_snd := 0                                  # estalos de cartucho já tocados
var _cl_pk := 0                                   # idas ao bolso já tocadas (um por um)
var _cl_one := false                              # um por um (luneta)
var _cl_ev := 0                                   # sons, estojo e carregador vazio já feitos
var _cl_spent := false                            # o estojo do último tiro está na câmara (sai quando o ferrolho abre)
var iron_w := 0.0                # 1 = mirando pela mira de ferro (ou holográfica) no olho
var p1_pull := 0.0               # pistola na mira: quanto ela chega para perto do olho (m) para as mãos alcançarem
var aim_point := Vector3.ZERO
var aim_block := Vector3.INF    # a bala (que sai do corpo, _shot_origin) bate aqui antes de chegar na mira; INF = caminho livre
var throw_key := ""            # granada na mão
var cook_t := -1.0             # pino puxado (ou pano aceso) há quanto tempo; -1 = ainda não
var _lit_t := 0.0              # molotov: acendendo o pano
var _hand_fire: Node3D         # molotov: chama no pano na mão
var _lighter: Node3D           # molotov: chaminha do isqueiro enquanto acende
var _pend_throw := false       # molotov: soltou o botão antes de acender (joga assim que acender)
var _trig_was := false
var _shown_id := ""
var _skin_on := ""                # skin da arma na mão (gun_skin.gd) com as chamas e a mira especial montadas
var _hand_sk := ""                # skin equipada da arma na mão (a de pintura vai também nos pentes da recarga)
var _mag_sk := "?"                # pintura posta no material do pente na mão
var _skin_fx: MeshInstance3D
var _skin_mira: MeshInstance3D
var _skin_s := -1.0               # mirada já posta no efeito e na mira da skin (_skin_tick só mexe quando muda)
var _stock := {}
var flash: MeshInstance3D
var flash_light: OmniLight3D
var _flash_t := 0.0
const FLASH_SIZE := 0.32          # clarão do cano visto de fora (m); mirando ele fica menor (_muzzle_flash)
const GUN_LAYER := 1 << 10        # camada de desenho da arma na mão (só ela): mirando, a luz do clarão não acende a mira
const ALL_LAYERS := 0xFFFFFFFF    # máscara padrão das luzes (todas as camadas)
var snd: AudioStreamPlayer3D
var snd2: AudioStreamPlayer3D
var _sounds := {}
var arc: MeshInstance3D
var arc_mark: MeshInstance3D
var hit_cb: Callable            # HUD: marcador de acerto (morto?)
var kill_cb: Callable           # HUD: acerto de sniper que derrubou alguém (distância em m, "abate"/"cabeca"/"derrubou"/"alvo")
var _holes: Array = []
var _fx: Array = []
var _stowed := false            # curando: a arma da mão vai para as costas
var _asa_costas := false        # voando de asa (e no pouso dela): a arma da mão vai para as costas (não some)
var _shown_body := true
var doors                       # portas do mapa (tiro e soco quebram)
var glass                       # vidro das janelas (tiro e soco quebram)
var cactos                      # cactos do Deserto (cactos.gd): a bala passa e quebra
var shields                     # escudos de campo (shield.gd): a bala para no aço e arranca pedaço
var _mounting := false          # montando o escudo: quando termina, volta para a arma
var net                         # Vila de Treino online: os outros jogadores
var punch_t := -1.0             # soco em andamento (s); -1 = parado
var _punch_cd := 0.0
var _punch_hit := false
var _guard := 0.0               # guarda alta depois do soco
var _punch_side := 1.0          # alterna direita/esquerda

func setup(p, b, l) -> void:
	player = p
	inv = p.inv
	bots = b
	loot = l
	skel = DZAnim.find_skeleton(p.model)
	if skel:
		hold = HOLD.new()
		skel.add_child(hold)
	wnode = Node3D.new()
	add_child(wnode)
	wmesh = MeshInstance3D.new()
	wmesh.layers = GUN_LAYER
	wnode.add_child(wmesh)
	att_scope = MeshInstance3D.new()
	att_scope.layers = GUN_LAYER
	wnode.add_child(att_scope)
	att_muzzle = MeshInstance3D.new()
	att_muzzle.layers = GUN_LAYER
	wnode.add_child(att_muzzle)
	wnode.visible = false
	# clarão do cano (o tamanho de cada tiro vem de _muzzle_flash, pela escala)
	flash = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(FLASH_SIZE, FLASH_SIZE)
	flash.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.billboard_keep_scale = true
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.95, 0.75, 1.0))
	gr.set_color(1, Color(1.0, 0.55, 0.1, 0.0))
	gt.gradient = gr
	fm.albedo_texture = gt
	flash.material_override = fm
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.visible = false
	add_child(flash)
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.75, 0.4)
	flash_light.omni_range = 5.0
	flash_light.light_energy = 0.0
	flash_light.visible = false        # só aparece no tiro (apagada fora da conta das luzes; na Baixa nunca)
	add_child(flash_light)
	snd = AudioStreamPlayer3D.new()
	snd.max_polyphony = 6
	snd.unit_size = 12.0
	snd.max_distance = 400.0
	add_child(snd)
	snd2 = AudioStreamPlayer3D.new()
	snd2.max_polyphony = 3
	snd2.unit_size = 4.0
	add_child(snd2)
	# sons das armas carregados já na entrada da partida (antes o primeiro tiro de cada arma lia o arquivo
	# na hora e o som saía atrasado, com uma travadinha)
	for nm in ["ak", "ar", "auto12", "bersa", "cd12", "m1911", "mosin", "nova", "ppq", "pump", "savage", "sks", "smg762", "smg9", "tikka",
			"sacar", "vazio", "recarga_pistola", "recarga_sniper", "escopeta_cartucho", "recarga_fuzil", "escopeta_bomba", "soco_corpo", "soco_vento", "pino"]:
		_snd(nm)
	# curva do arremesso da granada
	arc = MeshInstance3D.new()
	arc.mesh = ImmediateMesh.new()
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.albedo_color = Color(1.0, 0.85, 0.3, 0.85)
	am.vertex_color_use_as_albedo = true
	am.cull_mode = BaseMaterial3D.CULL_DISABLED
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.no_depth_test = true
	arc.material_override = am
	arc.visible = false
	add_child(arc)
	arc_mark = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	arc_mark.mesh = tm
	arc_mark.material_override = am
	arc_mark.visible = false
	add_child(arc_mark)
	for i in 2:
		var bm := MeshInstance3D.new()
		bm.visible = false
		add_child(bm)
		backs.append(bm)
	var pm := MeshInstance3D.new()
	pm.visible = false
	add_child(pm)
	backs.append(pm)
	# shaders das skins de arma (gun_skin.gd), dos acessórios, óculos e máscaras (outfit.gd), do colete e dos capacetes
	# (equip.gd), da faísca do pneu furado (pneus.gd) e da atadura, prontos já no carregamento
	get_tree().process_frame.connect(func():
		GunSkin.warm(self)
		load("res://scripts/outfit.gd").warm_acc(self)
		load("res://scripts/equip.gd").warm(self)
		load("res://scripts/pneus.gd").warm(self)
		_band_warm(), CONNECT_ONE_SHOT)

func _snd(name: String) -> AudioStream:
	if not _sounds.has(name):
		if name.ends_with(".wav"):
			_sounds[name] = load("res://assets/sfx/armas/" + name)
		else:
			_sounds[name] = load(("res://assets/sfx/%s.ogg" if name.contains("/") else "res://assets/sfx/armas/%s.ogg") % name)
	return _sounds[name]

func _play(p: AudioStreamPlayer3D, name: String, vol := 0.0, pitch := 1.0) -> void:
	var st := _snd(name)
	if st == null:
		return
	p.stream = st
	p.volume_db = vol
	p.pitch_scale = pitch
	p.play()

## pontos medidos no modelo (cm; z para a frente do cano) -> espaço do modelo (m; cano para -Z)
static func _pt(v) -> Vector3:
	if v == null:
		return Vector3.ZERO
	return Vector3(0, float(v[1]) / 100.0, -float(v[0]) / 100.0)

## monta o escudo de campo (shield.gd) na frente; a câmera vai para a 1ª pessoa enquanto monta
func _mount_shield() -> void:
	if shields == null or inv.count("escudo") <= 0 or float(player.get("mount_t")) > 0.0:
		return
	if not shields.deploy_mine(player, float(player.yaw)):
		_play(snd2, "vazio", -6.0)          # sem lugar (parede na frente, degrau, outro escudo)
		return
	inv.take("escudo", 1)
	player.mount_t = shields.MOUNT_T
	player.busy = maxf(float(player.busy), shields.MOUNT_T)
	throw_key = ""
	_mounting = true
	refresh()

func _back_to_weapon() -> void:
	if throw_key != "" or inv.hand >= 0:
		return
	for i in 3:
		if inv.slots[i] != null:
			equip(i)
			return

## botão de atirar/socar: apertou (true) ou soltou (false)
func press(on: bool) -> void:
	if on and player and player.get("pager_on"):
		return                            # pager na mão: não atira
	if on and player and player.emote != "":
		player.stop_emote()               # atirar interrompe o emote
	trigger = on
	if on:
		_pressed = true
		_fire_buf = 0.15

## aproximação da mira da arma na mão (1 = sem luneta)
func zoom() -> float:
	if not has_weapon():
		return 1.0
	var att: Dictionary = inv.weapon().get("att", {})
	if att.has("scope"):
		var it: Dictionary = DZItems.ITEMS[att.scope]
		if it.has("zmin"):
			return clampf(zoom_var, float(it.zmin), float(it.zoom))     # luneta tática: o jogador escolhe na roda
		return float(it.zoom)
	return 1.0

## LUNETA TÁTICA (item com "zmin", items.gd): a aproximação vai de "zmin" (2x) a "zoom" (10x) e o jogador escolhe na
## roda do lado esquerdo da lente (hud_combat.gd) ou na roda do mouse. Fica guardada a partida toda (tirar a mira ou
## trocar de arma não volta para o começo). A câmera (ads_fov), a sensibilidade (player.gd) e o desenho de longe
## acompanham sozinhos, porque todos leem zoom().
const ZOOM_VAR_MIN := 2.0
const ZOOM_VAR_MAX := 10.0
var zoom_var := 4.0

## a arma na mão está com a luneta tática
func tat_on() -> bool:
	if not has_weapon():
		return false
	var k = inv.weapon().get("att", {}).get("scope", null)
	return k != null and DZItems.ITEMS.has(String(k)) and (DZItems.ITEMS[String(k)] as Dictionary).has("zmin")

## muda a aproximação da luneta tática (fica entre 2x e 10x)
func set_zoom_var(z: float) -> void:
	zoom_var = clampf(z, ZOOM_VAR_MIN, ZOOM_VAR_MAX)

## mirando sem luneta: a arma sobe até o olho e mira pela alça e massa (ou pela holográfica)
func iron() -> bool:
	return ads and not reloading and throw_key == "" and has_weapon() and zoom() < 2.0 \
		and not DZModels.sight_line(inv.weapon().id).is_empty()

func ads_fov() -> float:
	if iron():
		# mira de ferro (campo de visão da própria arma) ou holográfica: um leve zoom
		return (52.0 if zoom() > 1.01 else float(HOLD.tune.get("IF", inv.weapon_data().get("IF", 52.0)))) / zoom()
	return clampf(60.0 / zoom(), 6.0, 60.0)

func has_weapon() -> bool:
	return inv.hand >= 0 and inv.slots[inv.hand] != null

func busy() -> bool:
	return reloading or draw_t > 0.0 or float(player.get("mount_t")) > 0.0

## troca de arma: tocar no lugar da arma; tocar de novo na mesma guarda
func equip(i: int) -> void:
	if i >= 0 and inv.slots[i] == null and throw_key == "":
		return                       # lugar vazio: não faz nada
	if cook_t >= 0.0:
		_throw(2)                    # pino já puxado: a granada cai viva no chão
	throw_key = ""
	if i < 0 or inv.slots[i] == null or inv.hand == i:
		inv.hand = -1
	else:
		inv.hand = i
		draw_t = 0.35
		_play(snd2, "sacar", -6.0)
	_cancel_reload()
	ads = false
	refresh()

func equip_throw(key: String) -> void:
	if inv.count(key) <= 0:
		return
	if cook_t >= 0.0:
		if key == throw_key:
			return
		_throw(2)
	throw_key = key
	inv.hand = -1
	_cancel_reload()
	ads = false
	draw_t = 0.3
	refresh()

## monta o que aparece: arma na mão (com acessórios) e as que estão guardadas (costas/coxa)
func refresh() -> void:
	var w: Dictionary = inv.weapon()
	if _stowed and (player.using != "" or player.toss_t >= 0.0):
		# na mão: o item da cura (jogando a lata fora: a lata até soltar, depois a mão vazia)
		var uk: String = player.using if player.using != "" else "energetico"
		wmesh.mesh = _rem_parts()[0] if uk == "analgesico" else DZModels.item(uk)
		wmesh.position = Vector3.ZERO
		wmesh.material_override = null
		att_scope.mesh = null
		att_muzzle.mesh = null
		wnode.visible = (player.using != "" or not player.tossed) and not (uk == "analgesico" and _rem_u >= REM_REL)
		_shown_id = "u:" + uk + ("" if wnode.visible else ":vazia")
	elif throw_key == "escudo":
		wnode.visible = false            # escudo: não vai na mão (as mãos ficam livres até montar)
		_shown_id = "t:escudo"
	elif throw_key != "":
		wmesh.mesh = DZModels.item(throw_key)
		wmesh.position = Vector3.ZERO          # fundo no nó (a mão segura pela altura em NADE_GRIP)
		wmesh.material_override = null
		att_scope.mesh = null
		att_muzzle.mesh = null
		wnode.visible = true
		_shown_id = "t:" + throw_key
	elif not w.is_empty():
		var id: String = w.id
		var W: Dictionary = DZItems.WEAPONS[id]
		var att: Dictionary = w.get("att", {})
		var sk := GunSkin.equipped(id)
		wmesh.mesh = GunSkin.weapon_mesh(id, sk, not att.has("scope"))
		wmesh.position = -_pt(W.G)
		# escopeta de bomba, de dobradiça ou de pente: o modelo na mão usa uma cópia do material (a telha anda com
		# "bomba", os canos giram com "abre", o ferrolho e a manivela andam e o pente some na recarga)
		var wm: Material = wmesh.mesh.surface_get_material(0) if wmesh.mesh else null
		if (W.has("PU") or W.has("AB") or W.has("BO")) and wm is ShaderMaterial:
			if _pump_m == null or _pump_m.shader != (wm as ShaderMaterial).shader:
				_pump_m = (wm as ShaderMaterial).duplicate() as ShaderMaterial
			GunSkin.paint(_pump_m, sk)
			wmesh.material_override = _pump_m
		else:
			wmesh.material_override = GunSkin.material(id, sk, not att.has("scope"))
		_hand_sk = sk
		if _shown_id != id:
			_pump_t = -1.0
			_bolt_t = -1.0
			_ba_t = -1.0
			_ba_rl = false
		_pump_set()
		_skin_nodes(sk, not att.has("scope"))
		att_scope.mesh = DZModels.scope_mesh(String(att.scope), id) if att.has("scope") else null
		if att.has("scope"):
			att_scope.position = _scope_seat(W)
			att_scope.rotation = Vector3.ZERO      # holo e lunetas feitas aqui já olham para a frente (-Z)
			if W.kind == "pistol":
				_pump_set()                        # pistola: a mira presa no ferrolho já começa onde ele está
		att_muzzle.mesh = DZModels.item("silenciador") if att.has("muzzle") else null
		if att.has("muzzle"):
			# MS: o silenciador entra por cima do freio de boca (cm para trás a partir da boca do cano); MZ: mais grosso
			# (freio de boca largo, .50)
			var mz := float(W.get("MZ", 1.0))
			att_muzzle.position = _pt(W.M) - _pt(W.G) + Vector3(0, -0.025 * mz, -0.09 + float(W.get("MS", 0.0)) / 100.0)
			att_muzzle.rotation = Vector3(0, PI * 0.5, 0)
			att_muzzle.scale = Vector3(1.0, mz, mz)
		wnode.visible = not _asa_costas
		_shown_id = id
	else:
		wnode.visible = false
		_shown_id = ""
	for i in 3:
		var s = inv.slots[i]
		var m: MeshInstance3D = backs[i]
		if s == null or (i == inv.hand and not _stowed and not _asa_costas):
			m.visible = false
		else:
			var bs := GunSkin.equipped(s.id)
			m.mesh = GunSkin.weapon_mesh(s.id, bs)
			m.material_override = GunSkin.material(s.id, bs)
			m.visible = true
	if _shown_id == "" or _shown_id.contains(":") or wmesh.mesh == null or not wnode.visible:
		_skin_nodes("", false)

## chamas e mira especial da skin da arma na mão (filhos do modelo da arma)
func _skin_nodes(sk: String, irons: bool) -> void:
	var key := "" if sk == "" else sk + ("|i" if irons else "|f")
	if key == _skin_on:
		return
	_skin_on = key
	_skin_s = -1.0
	for n in [_skin_fx, _skin_mira]:
		if n != null and is_instance_valid(n):
			if n.get_parent():
				n.get_parent().remove_child(n)      # sai já (o nome fica livre para o novo)
			n.queue_free()
	_skin_fx = null
	_skin_mira = null
	if sk == "":
		return
	_skin_fx = GunSkin.fx(sk, true)
	if _skin_fx:
		_skin_fx.layers = wmesh.layers
		(_skin_fx.material_override as ShaderMaterial).set_shader_parameter("brasa", 1.0 if irons else 0.0)
		wmesh.add_child(_skin_fx)
	if irons:
		_skin_mira = GunSkin.reticle(sk)
		if _skin_mira:
			_skin_mira.layers = wmesh.layers
			wmesh.add_child(_skin_mira)

## mirando: o efeito da skin afina (gun_skin.gd fx_aim) e a mira especial acende
func _skin_tick() -> void:
	var s := smoothstep(0.0, 1.0, iron_w)
	if s == _skin_s:
		return                        # mirada parada: já está tudo posto
	_skin_s = s
	if _skin_fx:
		GunSkin.fx_aim(_skin_fx, s)
	if _skin_mira:
		_skin_mira.visible = s > 0.02
		(_skin_mira.material_override as ShaderMaterial).set_shader_parameter("alpha", s)

func _bone_world(n: String) -> Vector3:
	var i := skel.find_bone(n)
	if i < 0:
		return player.global_position + Vector3(0, 1.4, 0)
	return skel.global_transform * skel.get_bone_global_pose(i).origin

func _bone_xform(n: String) -> Transform3D:
	var i := skel.find_bone(n)
	if i < 0:
		return player.global_transform
	return skel.global_transform * skel.get_bone_global_pose(i)

## pneu/aro de buggy que a bala acerta antes de dist (vehicles.gd): {} = nenhum
func _tire_hit(o: Vector3, d: Vector3, dist: float) -> Dictionary:
	var m := get_tree().current_scene
	var V = m.get("vehicles") if m else null
	if V == null or not V.has_method("ray_tire"):
		return {}
	return V.ray_tire(o, d, dist)

## o que o tiro atravessa: o próprio corpo e, de dentro de um veículo, o veículo
func _excl() -> Array:
	var e := [player.get_rid()]
	var v = player.get("veh")
	if v != null and v is CollisionObject3D:
		e.append((v as CollisionObject3D).get_rid())
	if cactos != null:
		e.append(cactos.rid)                    # cacto: a bala passa (e quebra ele: cactos.shoot)
	return e

## ponto que está no centro da tela (onde o tiro vai). Com a luneta no olho (qualquer arma, não só a sniper): onde está
## a cruz da luneta (a lente balança um tiquinho com a respiração; de longe esse tiquinho vira meio metro, e no fuzil o
## tiro ia para o meio da tela e não para a cruz: mirando na cabeça a bala passava do lado)
var veh_block := false            # sentado num veículo: a mira está fora do que o banco deixa (ou a linha pega o próprio veículo)
func _update_aim() -> void:
	var ct: Transform3D = player.cam.global_transform
	var f := -ct.basis.z
	if scope_w > 0.98 and not scope_lens.is_empty():
		f = player.cam.project_ray_normal(scope_lens.c)
	var o := ct.origin
	# começa na altura do jogador (não acerta nada que está atrás dele, entre ele e a câmera)
	var skip := maxf(0.0, (player.global_position + Vector3(0, 1.4, 0) - o).dot(f))
	o += f * skip
	var ex := _excl()                 # a mesma exclusão para os 3 raios do quadro (nada muda no meio)
	var ss := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(o, o + f * 400.0)
	q.exclude = ex
	var h := ss.intersect_ray(q)
	aim_point = (h.position as Vector3) if not h.is_empty() else o + f * 400.0
	# a bala sai do corpo e não da câmera (_shot_origin): parede entre o corpo e a mira segura o tiro → sinal na mira
	# (hud_combat) no lugar onde ela vai bater
	aim_block = Vector3.INF
	if has_weapon() and throw_key == "":
		var so := _shot_origin(f, ex)
		var to := _aim_target(f, 40.0) - so
		var L := to.length()
		if L > 0.4:
			q.from = so                   # mesmo pedido de raio, só muda o caminho
			q.to = so + to * ((L - 0.2) / L)
			var h2 := ss.intersect_ray(q)
			if not h2.is_empty():
				aim_block = h2.position
			elif doors and L < 40.0:
				var lf: Dictionary = doors.ray_leaf(so, to / L, L - 0.2)
				if not lf.is_empty():
					aim_block = lf.pos
	_veh_block_tick(f, ss)

## no veículo: fora da faixa do banco (para a frente na garupa, para dentro do carro, para trás...) a arma fica baixa e
## não atira; dentro dela, a linha da bala (que sai por fora da lataria, _shot_origin) não pode passar pelo próprio
## veículo (a bala atravessaria a carroceria): aí também não atira e a mira mostra o sinal no ponto onde bateria
func _veh_block_tick(f: Vector3, ss: PhysicsDirectSpaceState3D) -> void:
	veh_block = false
	var v = player.veh
	if v == null or not (has_weapon() or throw_key != ""):
		return
	if not player.veh_can_arm() or not player.veh_aim_ok():
		veh_block = true
		return
	if throw_key != "" or not (v is CollisionObject3D):
		return
	var so: Vector3 = player.veh_muzzle(f)
	var to: Vector3 = _aim_target(f, 40.0) - so
	var L: float = to.length()
	if L < 0.3:
		return
	var q := PhysicsRayQueryParameters3D.create(so, so + to * minf(1.0, 60.0 / L))
	q.exclude = [player.get_rid()]
	var h := ss.intersect_ray(q)
	if not h.is_empty() and h.collider == v:
		veh_block = true
		aim_block = h.position

## o que está no meio da tela: o cenário (aim_point) ou, antes dele, um bot, um inimigo ou um pneu, que não têm colisão
## (o raio da câmera passa por eles). A bala sai do corpo (_shot_origin), ao lado da linha da câmera: mirando em quem
## está perto, com o fundo longe atrás dele, ela ia até o fundo e passava do lado. Então ela vai até esse ponto.
## maxd: até onde procurar bots/inimigos (o sinal de bloqueado procura perto a cada quadro; o tiro procura até o fim)
func _aim_target(fc: Vector3, maxd := INF) -> Vector3:
	var co: Vector3 = player.cam.global_transform.origin
	co += fc * maxf(0.0, (player.global_position + Vector3(0, 1.4, 0) - co).dot(fc))
	var dist := co.distance_to(aim_point)
	var t := minf(dist, maxd)
	var bh: Dictionary = bots.ray_hit(co, fc, t) if bots else {}
	if not bh.is_empty():
		t = co.distance_to(bh.point)
	var nh: Dictionary = net.ray_hit(co, fc, t) if net else {}
	if not nh.is_empty():
		t = co.distance_to(nh.point)
	var th := _tire_hit(co, fc, t)
	if not th.is_empty():
		t = float(th.t)
	if t >= dist:
		return aim_point
	return co + fc * (t + 0.12)    # um pouco para dentro: a bala vem do corpo, de outro ângulo, e não passa raspando

## TELÊMETRO da luneta tática: distância (m) do olho até o que está na cruz, medida a cada TELE_DT s só com ela no olho.
## O cenário pela física (terreno, prédios, veículos); bots, inimigos e pneus pelos raios próprios deles (não têm
## colisão); no mapa com mar, a água (y = 0) quando ela vem antes do fundo. Nada até TELE_MAX (céu, longe demais) = -1
## e o HUD mostra "---".
const TELE_DT := 0.1
const TELE_MAX := 1500.0
const MAPA_PERFIL = preload("res://scripts/mapa_perfil.gd")
var tele_dist := -1.0
var _tele_t := 0.0

func _tele_tick(dt: float) -> void:
	if scope_w < 0.98 or scope_lens.is_empty() or not tat_on():
		tele_dist = -1.0
		_tele_t = 0.0
		return
	_tele_t -= dt
	if _tele_t > 0.0:
		return
	_tele_t = TELE_DT
	tele_dist = tele_medir(player.cam.project_ray_normal(scope_lens.c))

## distância do olho (câmera) até o primeiro obstáculo na direção f; -1 = nada até TELE_MAX
func tele_medir(f: Vector3) -> float:
	var o: Vector3 = player.cam.global_transform.origin
	var q := PhysicsRayQueryParameters3D.create(o, o + f * TELE_MAX)
	q.exclude = _excl()
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var t := TELE_MAX + 1.0
	if not h.is_empty():
		t = o.distance_to(h.position)
	# o mar da ilha fica em y = 0 (map.gd/swim.gd); embaixo dele tem o fundo, que a física acharia bem mais longe
	var w = bots.get("world") if bots else null
	if w is DZMap and not MAPA_PERFIL.deserto() and not MAPA_PERFIL.cs1() and f.y < -0.0005 and o.y > 0.0:
		t = minf(t, o.y / -f.y)
	var lim := minf(t, TELE_MAX)
	var bh: Dictionary = bots.ray_hit(o, f, lim) if bots else {}
	if not bh.is_empty():
		t = o.distance_to(bh.point)
		lim = minf(t, TELE_MAX)
	var nh: Dictionary = net.ray_hit(o, f, lim) if net else {}
	if not nh.is_empty():
		t = o.distance_to(nh.point)
		lim = minf(t, TELE_MAX)
	var th := _tire_hit(o, f, lim)
	if not th.is_empty():
		t = float(th.t)
	return t if t <= TELE_MAX else -1.0

## de onde a bala sai. O ponto da mira (aim_point) vem da câmera, mas na 3ª pessoa a câmera fica atrás do ombro direito,
## meio metro para o lado do corpo (e deitado, acima da cabeça): a linha dela passa da quina da parede e por cima do
## tronco com o corpo escondido, e a bala que saía dessa linha acertava quem não conseguia ver quem atirou. Agora ela sai
## do ponto dessa linha na altura do jogador puxado para dentro do corpo: no máximo SHOT_R do meio da cápsula em que os
## outros acertam este jogador (br_net.ray_hit) e nunca acima da cabeça. Só dá para acertar quem também enxerga (e
## acerta) você. Na mira de ferro e na luneta a câmera já está no olho, dentro da cabeça, e o ponto quase não muda.
const SHOT_R := 0.15
## ex: a exclusão dos raios já pronta (_update_aim); vazio = monta aqui (_excl)
func _shot_origin(f: Vector3, ex: Array = []) -> Vector3:
	if player.veh != null and player.veh_can_arm():
		return player.veh_muzzle(f)       # no veículo: do ponto do banco, já por fora da lataria (arm_cfg "o")
	var o: Vector3 = player.cam.global_transform.origin
	o += f * maxf(0.0, (player.global_position + Vector3(0, 1.4, 0) - o).dot(f))
	var base: Vector3 = player.global_position
	var st := clampi(int(player.stance), 0, 2)
	var lo := base.y + (0.1 if st == DZPlayer.Stance.PRONE else 0.25)
	# nunca acima do topo da cápsula em que os outros acertam este jogador (br_net.ray_hit: 1,58 em pé, 1,15 agachado,
	# 0,45 deitado) nem da cabeça como está na tela (sentado no veículo ela fica mais baixa)
	# inclinado (inclinar.gd): a cápsula tomba para o lado em volta da cintura, como os outros a acertam (INCL.ray)
	var ln: float = player.lean
	var rot: float = player.model.rotation.y
	var hi: float = base.y + INCL.topo(ln, [1.58, 1.15, 0.45][st], st)
	if player._skel_get() != null and player._head_i >= 0:
		hi = minf(hi, player._head_world().y + 0.1)
	var y := clampf(o.y, lo, maxf(lo, hi))
	var ax := base + INCL.eixo(ln, rot, y - base.y, st)
	var hor := Vector2(o.x - ax.x, o.z - ax.z).limit_length(SHOT_R)
	var p := Vector3(ax.x + hor.x, y, ax.z + hor.y)
	# encostado numa parede fina (ou numa porta aberta, que não tem colisão) o ponto não passa para o outro lado
	var c := Vector3(base.x, p.y, base.z)
	var L := c.distance_to(p)
	if L > 0.01:
		var q := PhysicsRayQueryParameters3D.create(c, p)
		q.exclude = ex if not ex.is_empty() else _excl()
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			p = c.lerp(h.position, 0.5)
		elif doors:
			var lf: Dictionary = doors.ray_leaf(c, (p - c) / L, L)
			if not lf.is_empty():
				p = c.lerp(lf.pos, 0.5)
	return p

func _process_dz(dt: float) -> void:
	if reloading and ads:
		ads = false                       # recarregando: a mira fecha e só abre de novo depois
	if player == null or skel == null:
		return
	# os sons da arma saem de onde o jogador está (antes ficavam parados no centro do mapa e ninguém ouvia)
	var sp: Vector3 = wnode.global_position if wnode.visible else player.global_position + Vector3(0, 1.4, 0)
	snd.global_position = sp
	snd2.global_position = sp
	draw_t = maxf(0.0, draw_t - dt)
	cd -= dt
	ready_t += dt
	_fire_buf -= dt
	kick = move_toward(kick, 0.0, dt * 0.6)
	bloom = move_toward(bloom, 0.0, dt * 2.5)
	_flash_t -= dt
	if _flash_t <= 0.0 and (flash.visible or flash_light.visible):
		flash.visible = false
		flash_light.visible = false
		flash_light.light_energy = 0.0
	# no veículo só o passageiro usa a arma (o motorista está com as mãos no volante)
	var on_ground: bool = player.air == DZPlayer.Air.NONE and not player.dead and not player.downed and player.reviving == null and not player.vaulting() \
		and (player.veh == null or int(player.veh_seat) > 0) and player.pouso_asa <= 0.0
	var prone: bool = player.stance == DZPlayer.Stance.PRONE
	var crawling: bool = prone and Vector2(player.velocity.x, player.velocity.z).length() > 0.2
	var healing: bool = player.using != "" or player.toss_t >= 0.0
	# deitado atira parado (rastejando a arma vai junto do corpo); curando, a arma vai para as costas
	# no veículo: só num banco que deixa usar armas agora (garupa, janela aberta, porta aberta: player.veh_can_arm)
	var veh_ok: bool = player.veh == null or player.veh_can_arm()
	var armed: bool = (has_weapon() or throw_key != "") and on_ground and veh_ok and not crawling and not healing
	if healing and trigger and not _trig_was:
		player.cancel_use()          # atirar cancela a cura
	_update_aim()
	_tele_tick(dt)
	if not _bullets.is_empty():
		_bullets_tick(dt)
	if reloading:
		rl_t += dt
		_reload_tick()
		if _pump_m:
			_pump_set()
	_pump_tick(dt)
	if _bolt_t >= 0.0:
		_bolt_tick(dt)
	if _ba_t >= 0.0:
		_ba_tick(dt)
	if not _ej.is_empty():
		_ej_tick(dt)
	if not _mdrop.is_empty():
		_mdrop_tick(dt)
	# sem arma na mão: soco
	var fists: bool = not has_weapon() and throw_key == "" and on_ground and not prone and not healing and player.veh == null
	if _mounting and float(player.get("mount_t")) <= 0.0:
		_mounting = false
		_back_to_weapon()
	if throw_key == "escudo":
		# escudo escolhido: tocar em atirar monta ele no chão, na frente
		if armed and not prone and player.veh == null and (_pressed or _fire_buf > 0.0 or (trigger and not _trig_was)):
			_fire_buf = 0.0
			_mount_shield()
		_trig_was = trigger
	elif throw_key != "":
		_throw_tick(dt, armed and not prone and (player.veh == null or (player.veh_nade_ok() and not veh_block)))
	elif armed and has_weapon():
		var W: Dictionary = inv.weapon_data()
		var auto: bool = W.auto
		if (trigger or _pressed or _fire_buf > 0.0) and (auto or not _trig_was or _pressed or _fire_buf > 0.0):
			if veh_block:
				_fire_buf = 0.0           # no veículo, mirando para onde o banco não deixa: não atira
			else:
				_try_fire(W)
		_trig_was = trigger
	elif fists:
		_punch_tick(dt)
		_trig_was = trigger
	else:
		_trig_was = trigger
		punch_t = -1.0
	_pressed = false
	# guardar a arma da mão nas costas enquanto cura
	var stow: bool = healing and on_ground
	# voando de asa e no pouso dela: a arma da mão fica nas costas (as mãos estão abrindo a asa / apoiando no chão)
	var asa_c: bool = has_weapon() and not healing and player.model.visible \
		and (player.air == DZPlayer.Air.WING or player.pouso_asa > 0.0)
	if stow != _stowed or asa_c != _asa_costas:
		_stowed = stow
		_asa_costas = asa_c
		refresh()
	iron_w = move_toward(iron_w, 1.0 if iron() and on_ground and not stow else 0.0, dt * 7.0)
	if _skin_on != "":
		_skin_tick()
	# cabeça some com a câmera no olho, ou com a câmera passando perto dela (abrindo a mira, encostada na parede):
	# o cabelo comprido da personagem feminina não atravessa a tela
	hold.hide_head = ((player.hands_fp() or iron_w > 0.01 or player.veh_fp()) and player.fp > 0.3) or player.cam_near_head()
	if _aux != null and _aux.visible and not (stow and player.hands_fp()):
		_aux.visible = false
	hold.grip_node = null
	hold.band = false
	# inclinado para o lado (inclinar.gd): o tronco gira na cintura (hold.gd) em qualquer pose; a arma vai junto (_place)
	hold.lean = float(player.lean) * INCL.ANG
	hold.lean_ax = INCL.frente(player.model.rotation.y)
	hold.rtwist = 0.0
	hold.head_tilt = 0.0
	hold.cheek = 0.0
	hold.twist = 0.0
	hold.lslide = 0.0
	hold.ltip_on = 0.0
	hold.lweight = 1.0
	hold.wrist_line = 0.0
	hold.lbend = -1.0
	hold.lfingers = NO_FINGERS
	hold.lpinch_on = 0.0
	hold.rfingers = NO_FINGERS
	hold.rpinch_on = 0.0
	hold.rpinch_thumb = false
	hold.rbox_on = false
	hold.lobj_across = Vector3.ZERO
	hold.lgrip_on = 0.0
	hold.lpalm_node = null
	hold.lpalm_on = 0.0
	hold.lmag = null
	hold.rweight = 1.0
	hold.grip_r = 0.0394
	hold.grip_h = CAN_H
	hold.grip_y = 0.072
	_furo_show(false)
	_rem_hide()
	_med_tick()                     # analgésico: sons, a tampa caindo, o frasco jogado (mesmo deitado)
	_adren_tick()                   # adrenalina: sons, coração, a tampa e a caneta caindo
	_kit_tick()                     # Primeiro Socorros: sons do zíper; a bolsa some quando acaba
	if player.using == "energetico":
		_drink_sfx(clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0))     # abrir e goles (mesmo deitado)
	# deitado na 3ª pessoa (energético/remédio): a animação da 1ª pessoa, feita de um olho na cabeça do personagem
	_eye_v = stow and prone and not player.hands_fp() and (player.using in player.USE_TP or (player.using == "" and player.toss_t >= 0.0)) \
		and player.using != "socorros"     # (o Primeiro Socorros tem a pose de deitado dele: kit_anim.gd)
	if _eye_v:
		var mm: Node3D = player.model
		var ef := Vector3(sin(mm.rotation.y), 0, cos(mm.rotation.y))
		_eye_t = Transform3D(Basis.looking_at(ef, Vector3.UP), _bone_world("Head") + ef * 0.042 + Vector3.UP * 0.08)
	_mag_seen = false
	if stow and (not prone or player.hands_fp() or _eye_v or player.using == "socorros"):
		_heal_pose(dt)
	elif player.downed and player.using == "adrenalina" and not player.dead and skel != null:
		_adren_pose(dt)
	elif player.pager_on and player.pager_node != null and player.hands_fp():
		_pager_pose(dt)
	elif fists and (punch_t >= 0.0 or _guard > 0.0):
		_punch_pose(dt)
	else:
		_place(dt, armed and not (throw_key != "" and prone))
	if not hold.band:
		_band_off()
	if not _mag_seen:
		if _mag != null and _mag.visible:
			_mag.visible = false
		if _clip != null and _clip.visible:
			_clip.visible = false
		if _rnd != null and _rnd.visible:
			_rnd.visible = false
	_place_backs()
	# câmera no olho (luneta) ou corpo escondido (avião): nada de arma aparecendo na frente
	var show: bool = player.model.visible
	if show != _shown_body:
		_shown_body = show
		refresh()
	if not show:
		wnode.visible = false
		for m in backs:
			(m as MeshInstance3D).visible = false
	_scope_view(dt)

# ---------------- luneta (2x ou mais) no olho ----------------
## Com a luneta a câmera aproxima o mundo inteiro (ads_fov) e a arma, com a luneta montada, aparece por cima num quadro
## 3D só dela (scope_vp: SubViewport com mundo próprio e fundo transparente, que o HUD desenha por cima do mundo
## desfocado): a ocular em volta da lente, o corpo e as torres da luneta, a trava no trilho e a arma embaixo, nítidos,
## presos na arma e sem entrar nas paredes. Pela lente (o HUD abre ali um furo redondo no quadro) aparece o mundo
## aproximado; o retículo, a sombra na borda da lente e o desfoque em volta ficam no HUD (hud_combat.gd).
## O olho fica SCOPE_EYE vezes mais para trás que o "eye_d" da luneta (dali aparecem as torres e a trava descendo para
## o trilho) e a câmera do quadro fecha o campo de visão na mesma conta: a lente sai com raio de SCOPE_LENS_H da altura
## da tela. A luneta fica SCOPE_TILT graus de bico para baixo (o olho um tiquinho acima do eixo: aparece o topo do
## corpo). A câmera do quadro olha para o mesmo lado que a câmera do jogo e a luz do quadro é a do sol, então a arma
## fica iluminada como no mundo. Sem mirar, o quadro fica com 2 px (não segura memória de vídeo).
## Metas da luneta (m): "eye_y" = eixo acima do trilho, "lens_r" = raio da lente, "eye_d" = olho atrás da lente,
## "shadow" = sombra na borda da lente. A tática não é redonda: "lens_r" é a meia altura da janela, "lens_h" troca o
## SCOPE_LENS_H dela, "win" dá a forma da janela (retângulo chanfrado), "tela" os cantos da telinha da distância (o HUD
## acende o número ali), "aro" a beirada esquerda da cabeça (a roda de zoom do HUD fica à esquerda) e "borda" a
## grossura do aro da ocular.
const SCOPE_EYE := 3.0
const SCOPE_LENS_H := 0.26
const SCOPE_TILT := 3.0
## centro da lente de trás no modelo inteiro de cada luneta (m para trás da origem; tools/build_lunetas.gd: xm - xl)
const SCOPE_LENS_Z := {"luneta2": 0.0348, "luneta3": 0.0785, "luneta4": 0.051, "luneta6": 0.088, "luneta8": 0.121,
	"luneta_tat": 0.1345}
var scope_vp: SubViewport         # quadro da arma com a luneta (o HUD desenha); feito quando a partida começa
var scope_w := 0.0                # 0 → 1: a luneta subindo até o olho
var scope_lens := {}              # para o HUD: "c" centro e "r" raio da lente (px na tela), "key", "w", "sh" = sombra
                                  # na borda da lente (meta "shadow" de cada luneta), "vp" = o quadro; na tática também
                                  # "win" (meia largura, chanfro de cima, de baixo, raio das quinas, em px), "borda"
                                  # (px), "tela" (4 cantos da telinha na tela) e "aro_x" (beirada esquerda da cabeça)
var _svm_cam: Camera3D
var _svm_rig: Node3D              # a arma inteira presa na câmera do quadro, com o centro da lente de trás na origem
var _svm_gun: MeshInstance3D
var _svm_scope: MeshInstance3D
var _svm_muzzle: MeshInstance3D
var _svm_sun: DirectionalLight3D
var _svm_warm := 0                # quadros de aquecimento que faltam (o shader do quadro fica pronto antes da 1ª mira)
var _svm_tmp: Array = []
var _svm_fila: Array = []         # malhas que ainda vão passar na frente da câmera do quadro (SVM_LOTE por vez)
var _svm_q := 0                   # quadros de aquecimento já feitos
const SVM_LOTE := 4

## olhando pela luneta agora (a câmera já está no olho)
func scoped_view() -> bool:
	return ads and zoom() >= 2.0 and has_weapon() and throw_key == "" and player.fp > 0.5 \
		and player.air == DZPlayer.Air.NONE and not player.dead

## monta o quadro da luneta: mundo próprio só com a arma, a luz do sol e um céu parado (luz ambiente e brilho do metal)
func _svm_make() -> void:
	scope_vp = SubViewport.new()
	scope_vp.name = "QuadroLuneta"
	scope_vp.transparent_bg = true
	scope_vp.gui_disable_input = true
	scope_vp.positional_shadow_atlas_size = 0
	scope_vp.size = Vector2i(4, 4)
	scope_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var w := World3D.new()
	w.environment = _svm_env()
	scope_vp.world_3d = w
	_svm_cam = Camera3D.new()
	_svm_cam.near = 0.01
	_svm_cam.far = 4.0
	_svm_cam.current = true
	scope_vp.add_child(_svm_cam)
	_svm_rig = Node3D.new()
	_svm_cam.add_child(_svm_rig)
	_svm_gun = MeshInstance3D.new()
	_svm_scope = MeshInstance3D.new()
	_svm_muzzle = MeshInstance3D.new()
	for m in [_svm_gun, _svm_scope, _svm_muzzle]:
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_svm_rig.add_child(m)
	_svm_sun = DirectionalLight3D.new()
	_svm_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_svm_sun.rotation_degrees = Vector3(-50, -35, 0)
	_svm_sun.light_energy = 1.15
	scope_vp.add_child(_svm_sun)
	add_child(scope_vp)

## céu do quadro: o degradê do céu do mapa, parado (a luz que ele dá é calculada uma vez só e não mexe no céu do mapa)
static func _svm_env() -> Environment:
	var img := Image.create(4, 64, false, Image.FORMAT_RGB8)
	var top := Color(0.3, 0.5, 0.82)
	var hor := Color(0.72, 0.8, 0.9)
	var low := Color(0.66, 0.75, 0.85)
	for y in 64:
		var v := (float(y) + 0.5) / 64.0          # 0 = em cima, 0,5 = horizonte, 1 = embaixo
		var c := top.lerp(hor, pow(v / 0.5, 1.6)) if v < 0.5 else hor.lerp(low, (v - 0.5) / 0.5)
		for x in 4:
			img.set_pixel(x, y, c)
	var ps := PanoramaSkyMaterial.new()
	ps.panorama = ImageTexture.create_from_image(img)
	var sky := Sky.new()
	sky.sky_material = ps
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.45
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0
	return e

## o quadro com o mesmo acerto de cor do mapa (contraste e saturação no gráfico Alto)
func _svm_look() -> void:
	var cs := get_tree().current_scene
	var me = cs.get("env") if cs else null
	var e := scope_vp.world_3d.environment
	if me is Environment:
		e.adjustment_enabled = (me as Environment).adjustment_enabled
		e.adjustment_contrast = (me as Environment).adjustment_contrast
		e.adjustment_saturation = (me as Environment).adjustment_saturation

## começo da partida: desenha num quadro de 4 px a arma comum, a luneta, o silenciador, todas as armas e as armas com
## skin equipada, para os shaders do quadro já ficarem prontos (sem travar na primeira mira). Vai em lotes de SVM_LOTE
## malhas, cada lote 2 quadros na tela: todas de uma vez eram 350 mil triângulos e todos os shaders montados num
## quadro só (a capa do carregamento parava)
func _svm_warmup() -> void:
	if _svm_q == 0:
		var ms: Array = [DZModels.weapon("rifle_assault_west", false), DZModels.item("luneta4"), DZModels.item("silenciador")]
		if ResourceLoader.exists(DZModels.LUNETA_RES % "luneta_tat"):
			ms.append(DZModels.item("luneta_tat"))   # luneta tática (materiais próprios)
		# travadas (0.99.183): todas as armas (cada uma tem shader próprio e o quadro da luneta é outro mundo, com
		# outra versão do shader); antes só a M4 ficava pronta e a 1ª mira com outra arma travava compilando
		for id in DZItems.WEAPONS:
			var bm: Mesh = DZModels.weapon(id, false)
			if bm != null and not ms.has(bm):
				ms.append(bm)
		for id in DZItems.WEAPONS:
			var sk := GunSkin.equipped(id)
			if sk != "":
				ms.append(GunSkin.weapon_mesh(id, sk, false))
				var sem: Mesh = GunSkin.weapon_mesh(id, sk, true)
				if GunSkin.no_irons(sk) and sem != ms.back():
					ms.append(sem)      # lendária sem mira de ferro: o modelo sem luneta também já fica carregado
		_svm_fila = ms.filter(func(m): return m != null)
		_svm_cam.fov = 70.0
		scope_vp.size = Vector2i(4, 4)
		scope_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_svm_q += 1
	if _svm_q % 2 == 0:
		return                          # o lote fica mais um quadro na tela
	for mi in _svm_tmp:
		(mi as Node).queue_free()
	_svm_tmp.clear()
	if _svm_fila.is_empty():
		_svm_warm = 0
		scope_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		# travadas (0.99.183): o quadro já fica do tamanho da tela (atrás da capa do carregamento) e não muda mais
		# ao tirar a mira; antes cada mira de luneta refazia um quadro do tamanho da tela no meio da luta
		scope_vp.size = _svm_tam()
		return
	for k in mini(SVM_LOTE, _svm_fila.size()):
		var mi := MeshInstance3D.new()
		mi.mesh = _svm_fila.pop_front()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, 0, -0.6)
		_svm_cam.add_child(mi)
		_svm_tmp.append(mi)

## tamanho do quadro da luneta: a tela, na resolução 3D do jogo
func _svm_tam() -> Vector2i:
	var vp := get_viewport()
	var px := Vector2(vp.size) * vp.scaling_3d_scale
	return Vector2i(maxi(roundi(px.x), 2), maxi(roundi(px.y), 2))

func _scope_view(dt: float) -> void:
	var on := scoped_view()
	scope_w = move_toward(scope_w, 1.0 if on else 0.0, dt * (7.0 if on else 12.0))
	var sm: Mesh = att_scope.mesh if has_weapon() else null
	var cam: Camera3D = player.cam
	if cam != null and scope_vp == null:
		_svm_make()
		_svm_warm = 4
		_svm_q = 0
	if _svm_warm > 0:
		_svm_warmup()
		scope_lens = {}
		return
	if scope_w <= 0.001 or sm == null or cam == null or not is_instance_valid(cam) or not sm.has_meta("eye_d"):
		scope_lens = {}
		if scope_vp and scope_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			scope_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_svm_gun.mesh = null
			_svm_scope.mesh = null
			_svm_muzzle.mesh = null
		return
	if scope_vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		scope_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_svm_look()
	# o quadro do tamanho da tela, na resolução 3D do jogo
	var want := _svm_tam()
	if scope_vp.size != want:
		scope_vp.size = want
	# a arma como está na mão (skin, luneta e silenciador), com o centro da lente de trás na origem do conjunto
	var key := String(inv.weapon().get("att", {}).get("scope", ""))
	var lens := att_scope.position + Vector3(0.0, float(sm.get_meta("eye_y", 0.045)), float(SCOPE_LENS_Z.get(key, 0.05)))
	_svm_gun.mesh = wmesh.mesh
	if _svm_gun.material_override != wmesh.material_override:
		_svm_gun.material_override = wmesh.material_override
	_svm_gun.position = wmesh.position - lens
	_svm_scope.mesh = sm
	_svm_scope.position = att_scope.position - lens
	_svm_muzzle.mesh = att_muzzle.mesh
	_svm_muzzle.transform = Transform3D(att_muzzle.basis, att_muzzle.position - lens)
	var lr: float = float(sm.get_meta("lens_r", 0.018))
	var d: float = float(sm.get_meta("eye_d", 0.08)) * SCOPE_EYE
	var u := 1.0 - smoothstep(0.0, 1.0, scope_w)         # 1 = ainda embaixo, subindo
	# sem respiração: a luneta (e o retículo no meio dela) fica parada na frente do olho; só o coice a tira do lugar (a
	# arma chega um tiquinho para trás e a boca sobe). Quem mexe a mira é o dedo do jogador
	var pos := Vector3(0.0, -(0.05 * u + kick * 0.03) * SCOPE_EYE, -(d + (0.04 * u - kick * 0.12) * SCOPE_EYE))
	_svm_rig.transform = Transform3D(Basis.from_euler(Vector3(kick * 0.35 + 0.35 * u - deg_to_rad(SCOPE_TILT), 0.0, 0.0)), pos)
	_svm_cam.fov = rad_to_deg(2.0 * atan(lr / d / (2.0 * float(sm.get_meta("lens_h", SCOPE_LENS_H)))))
	_svm_cam.basis = cam.global_basis
	var cs := get_tree().current_scene
	var sun = cs.get("sun") if cs else null
	if sun is DirectionalLight3D and is_instance_valid(sun):
		_svm_sun.basis = (sun as DirectionalLight3D).global_basis
		_svm_sun.light_energy = (sun as DirectionalLight3D).light_energy
		_svm_sun.light_color = (sun as DirectionalLight3D).light_color
	# onde a lente aparece na tela (para o HUD)
	var f := get_viewport().get_visible_rect().size / Vector2(scope_vp.size)
	var gt := _svm_rig.global_transform
	var c2 := _svm_cam.unproject_position(gt.origin) * f
	var r2 := c2.distance_to(_svm_cam.unproject_position(gt * Vector3(lr, 0.0, 0.0)) * f)
	scope_lens = {"c": c2, "r": r2, "ro": r2, "key": key, "w": scope_w, "sh": float(sm.get_meta("shadow", 0.15)),
		"vp": scope_vp}
	if sm.has_meta("win"):
		# janela da tática: forma em px pela meia altura na tela, a telinha e a beirada da cabeça projetadas
		var wv: Vector4 = sm.get_meta("win")
		scope_lens["win"] = wv * r2
		scope_lens["lh"] = float(sm.get_meta("lens_h", SCOPE_LENS_H))
		scope_lens["borda"] = float(sm.get_meta("borda", 0.3)) * r2
		var st := _svm_scope.transform
		var tl := PackedVector2Array()
		for q in (sm.get_meta("tela", PackedVector3Array()) as PackedVector3Array):
			tl.append(_svm_cam.unproject_position(gt * (st * q)) * f)
		scope_lens["tela"] = tl
		scope_lens["aro_x"] = (_svm_cam.unproject_position(gt * (st * (sm.get_meta("aro", Vector3.ZERO) as Vector3))) * f).x

## posição da arma e dos braços
func _place(dt: float, armed: bool) -> void:
	if hold == null:
		return
	if not armed or (throw_key == "" and not has_weapon()) or throw_key == "escudo":
		hold.amount = move_toward(hold.amount, 0.0, dt * 6.0)
		wnode.visible = false if hold.amount < 0.05 else wnode.visible
		return
	if not wnode.visible and player.model.visible:
		refresh()
	var model: Node3D = player.model
	var sh := _bone_world("RightArm")
	var shl := _bone_world("LeftArm")
	var chest := (sh + shl) * 0.5
	var fwd_m := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var up := Vector3.UP
	# sentado num veículo (player.gd veh_tw / hold.gd vyaw): o quadril e as pernas ficam no banco e só o tronco vira.
	# As contas daqui são feitas no corpo "sem o giro" (a mira volta o mesmo tanto, VX) e no fim a arma e os alvos das
	# mãos vão junto com o tronco. A frente usada é a da mira já presa na faixa do banco: a arma nunca aponta para dentro
	# do veículo (nem baixa, nem mirando para onde não pode)
	var VX := Transform3D.IDENTITY
	var vy: bool = player.veh != null
	var aimp: Vector3 = aim_point
	if vy:
		VX = HOLD.vyaw_xf(skel, hold.vyaw_up, hold.vyaw, hold.vlean_ax, hold.vlean)
		var vd: Vector3 = player.veh_aim_dir()
		if veh_block or not player.veh_aim_ok():
			aimp = sh + vd * maxf(2.0, sh.distance_to(aim_point))
		var VI := VX.affine_inverse()
		aimp = VI * aimp
		var hz0 := VI.basis * Vector3(vd.x, 0.0, vd.z)
		hz0.y = 0.0
		if hz0.length() > 0.05:
			fwd_m = hz0.normalized()
	# inclinado: a arma sobe, pronta para atirar da quina
	var aiming: bool = ads or trigger or ready_t < 2.5 or reloading or absf(player.lean) > 0.02 or player.lean_in != 0
	if vy and veh_block:
		aiming = reloading            # no veículo, mirando para onde o banco não deixa: a arma fica baixa, para fora
	if reloading and has_weapon() and DZItems.WEAPONS[inv.weapon().id].has("AB"):
		aiming = false               # escopeta de dobradiça: recarrega com a arma baixa, os canos pendurados
	aim_w = move_toward(aim_w, 1.0 if aiming else 0.0, dt * (6.0 if aiming else 2.5))
	# inclinado: o alto do tronco (ombros, braços, arma) gira em volta da cintura como os ossos em hold.gd
	var LX := HOLD.lean_xf(skel, fwd_m, hold.lean)
	var leaned := absf(hold.lean) > 0.0005
	var sh0 := sh                    # o ombro da animação (as contas de hold.gd partem dele)
	if leaned:
		sh = LX * sh
		shl = LX * shl
		chest = (sh + shl) * 0.5
	var aim_dir := (aimp - sh).normalized()
	# mirando muito para baixo, o ponto no chão fica atrás do ombro: mantém a direção para a frente
	# do boneco e limita o ângulo, para ele só se curvar um pouco em vez de tombar para trás
	var hz := Vector3(aim_dir.x, 0.0, aim_dir.z)
	var yaw_d := fwd_m
	if hz.length() > 0.05 and hz.normalized().dot(fwd_m) > 0.3:
		yaw_d = hz.normalized()
	var el := clampf(atan2(aim_dir.y, maxf(hz.dot(yaw_d), 0.0)), -1.0, 1.45)
	aim_dir = (yaw_d * cos(el) + up * sin(el)).normalized()
	var low_dir := (fwd_m * cos(0.65) - up * sin(0.65)).normalized()
	var dir := low_dir.slerp(aim_dir, aim_w).normalized()
	var right := dir.cross(up).normalized()
	var wup := right.cross(dir).normalized()
	var B := Basis(right, wup, -dir)
	var grip: Vector3
	if throw_key != "":
		# granada/coquetel: parado, a mão direita fechada em volta dele na frente da barriga e o braço esquerdo solto
		# (com a animação); segurando o botão a mão vai para trás da cabeça (braço armado) e o braço esquerdo aponta
		# para onde vai jogar. hold.gd põe o objeto na palma pelos ossos e fecha cada dedo nele, como a lata do
		# energético (NADE_GRIP)
		var hd := Vector3(dir.x, 0, dir.z).normalized()
		var rt := hd.cross(up).normalized()
		var cock: float = _cock
		var GR: Array = NADE_GRIP.get(throw_key, NADE_GRIP.granada)
		hold.grip_r = GR[0]
		hold.grip_h = GR[1]
		hold.grip_y = GR[2]
		var g0 := chest + hd * 0.25 + rt * 0.1 - up * 0.32
		var g1 := sh + up * 0.08 - hd * 0.17 + rt * 0.07
		grip = g0.lerp(g1, cock)
		var ax := (up + hd * lerpf(0.12, -0.2, cock)).normalized()
		var pm := (-rt).slerp(hd, cock)             # palma virada para o meio do corpo; armado, para a frente
		var H := _can_hand(grip, ax, pm)
		wnode.global_transform = Transform3D(_can_basis(ax, pm), grip)
		hold.grip_node = wnode
		hold.grip_turn = GR[3]
		hold.rh = H[0]
		hold.rdir = H[1]
		hold.racross = H[2]
		hold.rpole = (rt - up * 0.6).lerp(rt * 0.6 - up, 1.0 - cock)
		hold.lh = chest + hd * 0.55 + up * 0.18 - rt * 0.14
		hold.ldir = hd
		hold.lacross = (-up - rt).normalized()
		hold.lweight = cock
		if throw_key == "molotov" and cook_t >= 0.0 and _lit_t < LIGHT_T:
			# acendendo: a outra mão vem com o isqueiro embaixo do pano e volta
			var k := sin(clampf(_lit_t / LIGHT_T, 0.0, 1.0) * PI)
			hold.lh = grip + ax * (0.18 + 0.03 * k) - rt * 0.08 + hd * 0.03
			hold.ldir = rt
			hold.lacross = -up
			hold.lweight = maxf(cock, smoothstep(0.0, 0.6, k))
		hold.lpole = -rt - up
		hold.trigger_finger = false
		hold.rcurl = 0.9
		hold.lcurl = lerpf(0.45, 0.3, cock)
		hold.right_on = true
		hold.left_on = true
		hold.pitch = 0.0
		hold.side = rt
		if vy:
			_vx_hold(VX)
		hold.amount = move_toward(hold.amount, 1.0, dt * 8.0)
		return
	var w: Dictionary = inv.weapon()
	var W: Dictionary = DZItems.WEAPONS[w.id]
	var G := _pt(W.G)
	if _shell:
		_shell.visible = false
	if not _stock.has(w.id):
		_stock[w.id] = DZModels.weapon(w.id).get_aabb().end.z - G.z
	var stock: float = _stock[w.id]
	var pistol: bool = W.kind == "pistol"
	var p1_pole := Vector3.ZERO      # pistola: para onde o cotovelo direito aponta
	var p1_left := 0.0               # pistola: quanto a mão esquerda vai na arma (levantada ou trocando o pente)
	var p1_line := 0.0               # pistola levantada: pulso reto (hold.gd, wrist_line)
	if pistol:
		# pistola: baixa, numa mão só (a mão fica onde a animação põe, a arma anda e balança com o passo); levantada,
		# com as duas mãos, a esquerda abraçando a direita (hold.gd, pistol_one e pistol_left)
		var P := HOLD.pistol_one(skel, fwd_m, aim_dir, aim_w)
		B = P.b
		grip = LX * P.o if leaned else P.o
		dir = P.dir
		p1_pole = P.pole
		p1_left = HOLD.pistol_left(aim_w)
		p1_line = p1_left
		if reloading:
			# trocando o pente: a arma vem para a frente do peito e a mão esquerda vem ajudar; a boca sobe e o topo gira
			# para a direita (o poço do pente fica de frente para a mão esquerda que vem de baixo)
			var rk := smoothstep(0.0, 0.18, rl_t) * (1.0 - smoothstep(rl_len - 0.3, rl_len, rl_t))
			var cr := aim_dir.cross(up).normalized()
			var cu := cr.cross(aim_dir).normalized()
			var cB := Basis(cr, cu, -aim_dir)
			var cg := chest + aim_dir * 0.39 - cu * 0.08 + cr * 0.02
			if W.has("MD"):
				cB = Basis(aim_dir, 0.3) * Basis(cr, 0.22) * cB
			B = Basis(B.get_rotation_quaternion().slerp(cB.get_rotation_quaternion(), rk))
			grip = grip.lerp(cg, rk)
			dir = dir.slerp(aim_dir, rk).normalized()
			p1_pole = p1_pole.lerp(cr * 0.7 - up, rk).normalized()
			p1_left = maxf(p1_left, rk)
			p1_line *= 1.0 - rk
		right = dir.cross(up).normalized()
		wup = right.cross(dir).normalized()
	else:
		# arma longa baixa: a boca vai para a frente e para a esquerda, cruzando o corpo (a mão de apoio chega no
		# guarda-mão); levantada, aponta para a mira. O tronco fica de lado (hold.gd, twist)
		var low_l := (fwd_m.rotated(up, HOLD.LOW_YAW) * cos(0.65) - up * sin(0.65)).normalized()
		dir = low_l.slerp(aim_dir, aim_w).normalized()
		right = dir.cross(up).normalized()
		wup = right.cross(dir).normalized()
		B = Basis(right, wup, -dir)
		# coronha no ombro já girado (o ombro direito vai para trás com o giro do tronco)
		var pocket := HOLD.twisted(skel, sh0, HOLD.TWIST * hold.amount) - right * 0.06 - wup * 0.04 + dir * HOLD.BUTT_FWD
		grip = pocket + dir * clampf(stock, 0.12, 0.45)
		grip += -up * HOLD.LOW_DROP * (1.0 - aim_w)
		hold.twist = HOLD.TWIST
		# corpo largo (barriga, peito): a mão na empunhadura e o pulso ficam na frente da roupa; a arma vai para a frente
		# o que faltar
		var cl: Array = HOLD.body_clear(skel, String(model.get_meta("ch", "m")), HOLD.TWIST * hold.amount,
			[grip, Transform3D(B, grip) * HOLD.RH_AT], [3.5, 3.0])
		grip += (cl[1] as Vector3) * float(cl[0])
		if leaned:
			grip = LX * grip             # a coronha no ombro que saiu para o lado com o tronco
	if leaned:
		# a arma tomba um pouco com o corpo (a boca continua na mira)
		B = Basis(dir, hold.lean * 0.7) * B
	grip -= dir * kick
	# sacando: a arma vem de baixo
	if draw_t > 0.0:
		grip -= up * draw_t * 0.6
	# escopeta de dobradiça recarregando: a boca desce um pouco e a arma vai um pouco para a frente (o braço esquerdo
	# passa na frente da barriga até a culatra)
	var bt := _brk_tilt(W)
	if bt > 0.0:
		B = Basis(right, -0.1 * bt) * B
		grip += (-up * 0.04 + fwd_m * 0.07) * bt
	# Kar98 carregando (carregador ou um por um): a arma desce um pouco e o topo gira para a direita, com a culatra
	# aberta de frente para a mão direita (o braço não precisa subir até a altura do ombro)
	var ct := _cl_tilt()
	if ct > 0.0:
		B = Basis(dir, 0.32 * ct) * B
		grip += (-up * 0.07 + right * 0.02) * ct
	# pistola na mira olhando para cima: os braços esticados não alcançam a arma no lugar de sempre (hold.gd mede quanto
	# falta, rgap e lgap); ela chega para perto do olho pela linha da mira só o que faltar e volta olhando reto
	if pistol and iron_w > 0.001:
		p1_pull = clampf(p1_pull + maxf(hold.rgap, hold.lgap if p1_left > 0.5 else -1.0) * 0.4, 0.0, 0.14)
	else:
		p1_pull = 0.0
	if vy:
		# sentado no veículo: tudo o que foi contado no corpo sem o giro vai junto com o tronco virado
		B = VX.basis * B
		grip = VX * grip
		dir = VX.basis * dir
		right = VX.basis * right
		wup = VX.basis * wup
		p1_pole = VX.basis * p1_pole
		fwd_m = VX.basis * fwd_m
		chest = VX * chest
	if iron_w > 0.001:
		var IB := _iron_pose(w.id, W, G)
		if not IB.is_empty():
			var s := smoothstep(0.0, 1.0, iron_w)
			B = Basis(B.get_rotation_quaternion().slerp((IB.b as Basis).get_rotation_quaternion(), s))
			grip = grip.lerp(IB.o, s)
			dir = dir.slerp(-(IB.b as Basis).z, s).normalized()
			right = (IB.b as Basis).x.lerp(right, 1.0 - s).normalized()
	wnode.global_transform = Transform3D(B, grip)
	# mão direita na empunhadura: pulso atrás e um pouco acima, dedos para a frente/baixo envolvendo,
	# indicador em cima (no gatilho) e mindinho embaixo
	hold.rh = wnode.global_transform * HOLD.RH_AT
	hold.rdir = B * Vector3(-0.15, -0.45, -0.88).normalized()
	hold.racross = B * Vector3(0.0, -0.95, 0.3).normalized()
	hold.rpole = p1_pole if pistol else right * 0.7 - up
	hold.trigger_finger = true
	hold.rcurl = 1.0
	hold.lcurl = 1.0
	# punho vertical na frente ("VG"): o punho esquerdo fica atrás dele, com a palma virada para a direita
	var vg: bool = W.has("VG")
	if W.F != null:
		var F := _pt(W.F) - G
		var lp := F + (Vector3(-0.028, 0.0, 0.082) if vg else Vector3(-0.025, -0.05, 0.045))
		# recarregando: a mão esquerda vai ao pente, desce (tira), volta (põe) e volta ao guarda-mão
		if reloading:
			var u := clampf(rl_t / rl_len, 0.0, 1.0)
			var mag := Vector3(0.0, -0.08, -0.12) if W.kind != "shotgun" else Vector3(0.0, -0.06, -0.15)
			var vest := Vector3(0.12, -0.32, 0.12)
			var tgt := lp
			if u < 0.2:
				tgt = lp.lerp(mag, u / 0.2)
			elif u < 0.45:
				tgt = mag.lerp(vest, (u - 0.2) / 0.25)
			elif u < 0.75:
				tgt = vest.lerp(mag, (u - 0.45) / 0.3)
			else:
				tgt = mag.lerp(lp, (u - 0.75) / 0.25)
			lp = tgt
		hold.lh = wnode.global_transform * lp
		if vg:
			hold.ldir = B * Vector3(0.0, 0.0, -1.0)
			hold.lacross = B * Vector3(0.0, -1.0, 0.0)
		else:
			# mão de apoio embaixo do guarda-mão: palma para cima, dedos subindo pelo lado direito
			hold.ldir = B * Vector3(0.55, 0.55, -0.6).normalized()
			hold.lacross = B * Vector3(0.0, 0.0, 1.0)
		if reloading:
			hold.lcurl = 0.4
		elif not W.has("GA"):
			# sem a forma do guarda-mão: a mão pode escorregar para trás pela arma até uns 16 cm da mão direita
			hold.lslide_ax = B * Vector3(0.0, 0.0, -1.0)
			hold.lslide = maxf(0.0, (float(W.F[0]) - float(W.G[0])) / 100.0 - 0.16)
	else:
		# pistola: a mão esquerda abraça a direita pelo lado esquerdo
		hold.lh = wnode.global_transform * Vector3(-0.05, -0.015, 0.06)
		hold.ldir = B * Vector3(0.45, -0.6, -0.65).normalized()
		hold.lacross = B * Vector3(0.0, -0.9, 0.4).normalized()
	hold.lpole = -right * 0.5 - up
	if leaned:
		# os cotovelos tombam com o tronco
		hold.rpole = LX.basis * (hold.rpole as Vector3)
		hold.lpole = LX.basis * (hold.lpole as Vector3)
	var ki := minf(iron_w, player.fp)
	if ki > 0.001 and player.cam != null:
		# mira de ferro (câmera no olho): os cotovelos dobram para baixo da tela. Olhando para baixo, o "baixo" do mundo
		# fica na frente da câmera e o braço direito passava na frente da mira
		var cb: Basis = player.cam.global_transform.basis.orthonormalized()
		ki = smoothstep(0.0, 1.0, ki)
		hold.rpole = (hold.rpole as Vector3).lerp(cb.x * (0.5 if pistol else 0.7) - cb.y, ki)
		hold.lpole = (hold.lpole as Vector3).lerp(-cb.x * 0.5 - cb.y, ki)
	# pistola levantada com as duas mãos: os cotovelos vão para onde os antebraços saem na linha das mãos (pulso reto)
	hold.wrist_line = p1_line * float(HOLD.tune.get("WL", 1.0))
	# armas com o formato do punho e do guarda-mão em items.gd: as mãos agarram de verdade (palma encostada,
	# dedos fechando até encostar na arma); recarregando, a mão esquerda fica com o movimento de trocar o pente
	if W.has("GA"):
		var lpos: Vector3 = hold.lh
		var brk: bool = reloading and W.has("AB")
		var mgr: bool = reloading and W.has("MP")
		var clr: bool = reloading and W.has("CL")
		hold.weapon_grip(wnode.global_transform, W, (not reloading or brk or mgr or clr) and not (pistol and p1_left <= 0.001))
		if mgr and W.has("MD"):
			_pmag_hand(W, G, fwd_m)
		elif mgr:
			_mag_hand(W, G, fwd_m)
		elif brk:
			_brk_hand(W, G, _bone_world("LeftUpLeg") + fwd_m * 0.1 - up * 0.07 + up.cross(fwd_m) * 0.03)
			# fora da telha: o cotovelo esquerdo vai para o lado e para a frente (não entra na barriga)
			hold.lpole = (hold.lpole as Vector3).lerp(up.cross(fwd_m) * 0.8 + fwd_m * 0.5 - up * 0.3, float(hold.lpinch_on))
		elif clr:
			_cl_hand(W, G, fwd_m, up)
		elif reloading:
			hold.lh = lpos
		elif _ba_t >= 0.0 and W.has("BA"):
			if W.has("BR"):
				_ba_rhand(W, G)
			else:
				_ba_hand(W, G)
	var pb := _pump_off()
	if pb > 0.0 and not reloading:
		# bombeando: a mão esquerda vai junto com a telha
		var dz := wnode.global_transform.basis * Vector3(0.0, 0.0, pb)
		hold.lh += dz
		if hold.lthumb != Vector3.ZERO:
			hold.lthumb += dz
		if not hold.lshape.is_empty():
			hold.lshape["o"] = (hold.lshape["o"] as Vector3) + dz
	if iron_w > 0.001 and W.kind == "pistol" and not W.has("GA"):
		# pistola antiga na mira de ferro: as mãos um pouco abaixo, deixando ver a arma e as miras (as novas têm a
		# pegada de verdade, a mão fica no punho)
		var dn := B.y * 0.028 * smoothstep(0.0, 1.0, iron_w)
		hold.rh -= dn
		hold.lh -= dn
	hold.right_on = true
	# pistola baixa: a mão esquerda fica solta (só a animação); levantada ou trocando o pente, vem para a arma
	hold.left_on = not pistol or p1_left > 0.001
	if pistol:
		hold.lweight = p1_left
	hold.pitch = HOLD.aim_pitch(dir.y, aim_w)     # para baixo: só uma leve curvatura
	# mira de ferro com arma longa: o rosto na coronha (a câmera vai junto, então ele fica nela também manejando o
	# ferrolho da Kar98: quem sai um pouco do rosto é a arma, _iron_pose)
	hold.cheek = 0.0 if pistol else smoothstep(0.0, 1.0, iron_w)
	hold.side = right
	hold.amount = move_toward(hold.amount, 1.0, dt * 8.0)

## sentado no veículo com a granada na mão: os alvos das mãos (contados no corpo sem o giro do tronco) vão junto com ele
func _vx_hold(VX: Transform3D) -> void:
	wnode.global_transform = VX * wnode.global_transform
	hold.rh = VX * (hold.rh as Vector3)
	hold.lh = VX * (hold.lh as Vector3)
	for k in ["rdir", "racross", "rpole", "ldir", "lacross", "lpole", "side"]:
		hold.set(k, VX.basis * (hold.get(k) as Vector3))

## mira de ferro: o olho fica atrás da alça, com a alça, a massa e o centro da tela na mesma linha
## (com a holográfica, o olho fica atrás da janela dela). Devolve a base e a posição da empunhadura.
## Kar98 na mira de ferro: quanto o rosto sai da coronha enquanto a mão direita maneja o ferrolho (0 a 1)
func _ba_dip(W: Dictionary) -> float:
	if _ba_t < 0.0 or not W.has("BR"):
		return 0.0
	var S := BA_T
	return smoothstep(float(S.go), float(S.grab), _ba_t) * (1.0 - smoothstep(float(S.shut), float(S.end), _ba_t))

func _iron_pose(id: String, W: Dictionary, G: Vector3) -> Dictionary:
	var L := DZModels.sight_line(id)
	if L.is_empty() or player.cam == null:
		return {}
	var ct: Transform3D = player.cam.global_transform
	var Bc := ct.basis.orthonormalized()
	var pistol: bool = W.kind == "pistol"
	var eye: Vector3 = L.rear
	eye.z += float(HOLD.tune.get("ER", W.get("ER", 44.0 if pistol else 17.0))) / 100.0 - (p1_pull if pistol else 0.0)
	if pistol:
		# mirando para baixo a mira desce até a altura dos ombros: os braços esticam (a pistola vai mais para a frente)
		# em vez de o cotovelo dobrar para cima, na frente da tela
		eye.z += float(HOLD.tune.get("EDN", 8.0)) / 100.0 * clampf((Bc.z.y - 0.4) / 0.55, 0.0, 1.0)
	if zoom() > 1.01 and W.R != null:
		# holográfica: o olho no meio da janela e sempre à mesma distância atrás dela (a janela fica do mesmo tamanho em
		# todas as armas); a altura e a distância vêm do próprio modelo (tools/build_holo.gd)
		var hm: Mesh = att_scope.mesh
		var R := _pt(W.R)
		var ey: float = float(hm.get_meta("eye_y", 0.034)) if hm else 0.034
		if pistol:
			# pistola (mira compacta, tools/build_holo_p.gd): os braços continuam esticados como na mira de ferro (ER,
			# p1_pull e EDN acima); só a altura do olho vai para o meio da janela. O ponto é desenhado no infinito no
			# eixo da mira: cai no meio da tela, onde a bala vai (_update_aim)
			eye.y = R.y + 0.004 + ey
		else:
			var ez: float = float(hm.get_meta("eye_z", 0.17)) if hm else 0.17
			eye = Vector3(0.0, R.y + 0.004 + ey, R.z + ez)
	# coice: a arma recua e sobe um pouco
	var kb := Bc.rotated(Bc.x, kick * 0.6)
	# Kar98 manejando o ferrolho com a mão direita: o rosto sai um pouco da coronha (a arma desce, vai para a frente e
	# o topo inclina para a direita), e a alavanca levantada passa embaixo do olho em vez de cruzar a tela
	var bd := _ba_dip(W)
	if bd > 0.0:
		eye += Vector3(0.0, 0.05, 0.05) * bd
		kb = kb.rotated(Bc.z, -0.1 * bd)
	var o := ct.origin - kb * (eye - G) + Bc.z * kick * 0.5
	if draw_t > 0.0:
		o -= Bc.y * draw_t * 0.6
	return {"b": kb, "o": o}

## armas guardadas: as duas principais cruzadas nas costas, a pistola no coldre da coxa direita
func _place_backs() -> void:
	var chest := _bone_xform("Spine2")
	var model: Node3D = player.model
	var mm := model.global_transform.basis.orthonormalized()
	# base do tronco (segue o corpo: em pé, agachado ou deitado as armas ficam rente às costas)
	var sy := _bone_world("Neck") - _bone_world("Hips")
	var mb := mm
	if sy.length() > 0.05:
		var y := sy.normalized()
		var x := (mm.x - y * mm.x.dot(y)).normalized()
		mb = Basis(x, y, x.cross(y))
	var back := chest.origin - mb.z * 0.17
	for i in 2:
		var m: MeshInstance3D = backs[i]
		if not m.visible:
			continue
		var tilt := 0.55 if i == 0 else -0.55
		var b := mb * Basis(Vector3(0, 0, 1), tilt) * Basis(Vector3(0, 1, 0), PI * 0.5) * Basis(Vector3(1, 0, 0), PI * 0.5)
		m.global_transform = Transform3D(b, back - mb.z * 0.03 * i + mb.y * 0.02)
	var pm: MeshInstance3D = backs[2]
	if pm.visible:
		var th := _bone_xform("RightUpLeg")
		var b2 := mb * Basis(Vector3(1, 0, 0), -PI * 0.5)
		# a coxa da personagem é ~1,1 cm mais fina que a do masculino no lado de fora: o coldre chega mais perto
		var lado := 0.129 if String(model.get_meta("ch", "m")) == "f" else 0.14
		pm.global_transform = Transform3D(b2, th.origin - mb.x * lado - mb.y * 0.12)

# ---------------- tiro ----------------
## imprecisão do tiro (graus no cone em volta da mira). Sem mirar (tiro do quadril) abre como nos outros jogos de tiro
## e mais andando. Mirando (mira de ferro, holográfica ou luneta) e parado a bala vai no centro da mira: antes ela
## abria 35% do tiro sem mirar (0,5° no fuzil = 1,7 m de largura a 100 m, mirando na cabeça a bala passava do lado);
## agora 3% (fuzil 0,04° = 7 cm a 100 m). Andando mirando ainda abre um pouco (ADS_ANDANDO por 3 m/s).
const ADS_PRECISO := 0.03
const ADS_ANDANDO := 0.12
const SPREAD_BASE := {"rifle": 1.4, "smg": 1.6, "shotgun": 4.5, "pistol": 1.8, "sniper": 0.6}   # graus por tipo (fixo: não monta a tabela a cada chamada)
func _spread(W: Dictionary) -> float:
	var base: float = SPREAD_BASE[W.kind]
	var mv := Vector2(player.velocity.x, player.velocity.z).length()
	var k := 1.0 + clampf(mv / 3.0, 0.0, 1.5)
	if ads:
		if W.kind == "shotgun":
			k *= 0.75
		else:
			k = ADS_PRECISO + ADS_ANDANDO * clampf(mv / 3.0, 0.0, 1.5)
		if W.kind == "sniper":
			k *= 0.08       # sniper mirando parado: a bala vai onde a mira manda (de longe quem erra é a queda, não o sorteio)
	if player.stance == DZPlayer.Stance.CROUCH:
		k *= 0.8
	return deg_to_rad(base * k + bloom)

func _jitter(f: Vector3, ang: float) -> Vector3:
	if ang <= 0.0:
		return f
	var r := f.cross(Vector3.UP).normalized()
	if r.length() < 0.5:
		r = Vector3.RIGHT
	var u := r.cross(f).normalized()
	var a := randf() * TAU
	var m := sqrt(randf()) * ang
	return (f + (r * cos(a) + u * sin(a)) * tan(m)).normalized()

# ---------------- cofre anti-trapaça (cofre.gd): balas do pente ----------------
const COFRE = preload("res://scripts/cofre.gd")
var _mag_c: Array = []     # [arma (o dicionário do lugar), cópia cifrada das balas do pente]
var _cofre_on := false     # o jogador está inscrito no cofre (cofre_recifra): quem grava confere a cópia antes

## o jogo mexeu nas balas do pente: guarda a cópia (a mesma arma substitui a anterior). antes = as balas que
## estavam no pente antes do jogo mexer: têm que bater com a cópia (cofre.gd antes; senão o tiro "lavava" o pente
## trocado por fora)
func _mag_cofre(w: Dictionary, antes := -1) -> void:
	for e in _mag_c:
		if is_same(e[0], w):
			if antes >= 0 and _cofre_on:
				COFRE.antes(float(antes), int(e[1]), "pente " + String(w.get("id", "")))
			e[1] = COFRE.cifra(float(w.mag))
			return
	_mag_c.append([w, COFRE.cifra(float(w.mag))])

func _no_cofre(w: Dictionary) -> bool:
	for e in _mag_c:
		if is_same(e[0], w):
			return true
	return false

func _na_mochila(w: Dictionary) -> bool:
	if inv == null:
		return false
	for s in inv.slots:
		if s != null and is_same(s, w):
			return true
	return false

## "" = as balas dos pentes batem; arma que saiu da mochila deixa de ser conferida
func cofre_confere() -> String:
	var vivos: Array = []
	var r := ""
	for e in _mag_c:
		if not _na_mochila(e[0]):
			continue
		vivos.append(e)
		if r == "" and not COFRE.ok(float(e[0].get("mag", 0)), int(e[1])):
			r = "pente " + String(e[0].get("id", ""))
	_mag_c = vivos
	# arma que entrou na mochila e ainda não atirou nem recarregou: passa a ser conferida desde já
	if inv:
		for s in inv.slots:
			if s is Dictionary and not _no_cofre(s):
				_mag_c.append([s, COFRE.cifra(float(s.get("mag", 0)))])
	return r

func cofre_recifra() -> void:
	_cofre_on = true
	for e in _mag_c:
		e[1] = COFRE.cifra(float(e[0].get("mag", 0)))

func _try_fire(W: Dictionary) -> void:
	if cd > 0.0 or busy() or _ba_t >= 0.0:
		return
	_fire_buf = 0.0
	var w: Dictionary = inv.weapon()
	if int(w.mag) <= 0:
		_play(snd2, "vazio", -4.0)
		cd = 0.3
		if inv.count("ammo:" + String(W.cal)) > 0:
			reload()
		return
	var antes := int(w.mag)
	w.mag = antes - 1
	_mag_cofre(w, antes)
	cd = W.rate
	ready_t = 0.0
	var ct: Transform3D = player.cam.global_transform
	# a bala sai de dentro do corpo (_shot_origin, não da câmera atrás do ombro) e vai até o ponto da mira
	var fc := (aim_point - ct.origin).normalized()
	var o := _shot_origin(fc)
	var f := _aim_target(fc) - o
	f = f.normalized() if f.dot(fc) > 0.05 else fc
	var muzzle := wnode.global_transform * (_pt(W.M) - _pt(W.G))
	var pellets: int = W.get("pellets", 1)
	var spread := _spread(W)
	var killed := false
	var hit_any := false
	var vel := float(W.get("VEL", 0.0))
	var ss := get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.new()     # um pedido de raio para todos os chumbos (só muda o caminho)
	# escopeta: os bots que algum chumbo pode alcançar, separados uma vez só (bots.near_list, na ordem da lista)
	var bcand = null
	if pellets > 1 and bots and bots.has_method("near_list") and bots.get_method_argument_count("ray_hit") >= 4:
		bcand = bots.near_list(o, DZItems.alcance_bala(W))
	var sil: bool = (w.get("att", {}) as Dictionary).has("muzzle")    # silenciador: vai no aviso do tiro (tiros.gd)
	for i in pellets:
		var d := _jitter(f, spread)
		if vel > 0.0:
			# sniper: a bala voa com a velocidade da arma e vai caindo (de longe tem que mirar mais alto);
			# o acerto acontece quando ela chega (_bullets_tick)
			_bullet_fire(o, d * vel, muzzle, W, String(w.id), sil)
			continue
		var rng: float = W.range
		# a bala vai até 400 m (items.gd: alcance_bala; escopeta só até o alcance dela). Antes ela sumia no "range" da
		# arma (fuzil 160 m) e passava direto por quem estava mais longe; o "range" fica só para a queda do dano
		var reach := DZItems.alcance_bala(W)
		rq.from = o
		rq.to = o + d * reach
		rq.exclude = _excl()                  # a cada chumbo: um chumbo pode explodir um veículo e mudar o do jogador
		var h := ss.intersect_ray(rq)
		var dist := reach
		var p := o + d * reach
		var n := Vector3.UP
		if not h.is_empty():
			p = h.position
			n = h.normal
			dist = o.distance_to(p)
		# porta aberta no caminho (não tem colisão): a bala para nela
		var lf: Dictionary = doors.ray_leaf(o, d, dist) if doors else {}
		if not lf.is_empty():
			dist = float(lf.t)
			p = lf.pos
			h = {}
		# pneu ou aro de buggy no caminho (as rodas não têm colisão): a bala para nele
		var th := _tire_hit(o, d, dist)
		if not th.is_empty():
			dist = float(th.t)
			p = th.p
			n = th.n
			h = {}
			lf = {}
		# vidro no caminho: quebra e a bala segue
		if glass:
			glass.shoot(o, d, dist)
		if cactos:
			cactos.shoot(o, d, dist)
		var dmg: float = W.dmg / float(pellets) * (1.25 if pellets > 1 else 1.0)
		# queda do dano com a distância
		dmg *= lerpf(1.0, 0.55, clampf(dist / rng, 0.0, 1.0))
		var bh: Dictionary = {}
		if bots:
			bh = bots.ray_hit(o, d, dist) if bcand == null else bots.ray_hit(o, d, dist, bcand)
		var nh: Dictionary = net.ray_hit(o, d, dist) if net else {}
		if not bh.is_empty() and not nh.is_empty():
			# bot e jogador na mesma linha: só o mais perto leva (como a bala da sniper, _bullet_seg; antes o jogador
			# atrás do bot levava o tiro)
			if o.distance_to(bh.point) < o.distance_to(nh.point):
				nh = {}
			else:
				bh = {}
		var r := _shot_apply(h, lf, bh, nh, p, n, d, dmg, pellets, th, String(w.id))
		p = r.p
		if r.hit:
			hit_any = true
		if int(r.res) == 2:
			killed = true
		_note_hit(r, o.distance_to(p), false)
		if i < 2:
			_tracer(muzzle, p)
			if net:
				net.shot(muzzle, p, String(w.id), sil)
	if pellets > 1 and net and net.has_method("pvp_ja"):
		net.pvp_ja()                                # os chumbos que acertaram vão já (antes: só no fim do quadro)
	shots_fired += 1
	if hit_any:
		shots_hit += 1
	if hit_any and hit_cb.is_valid():
		hit_cb.call(killed)
	# clarão, som e recuo. Com silenciador: sem clarão, e o som baixo e abafado (barramento "Silenciado", tiros.gd)
	if not sil:
		_muzzle_flash(muzzle, f)
	snd.bus = TIROS.bus_sil() if sil else TIROS.bus_base()
	_play(snd, String(W.snd), (-12.0 if sil else 0.0), float(W.pitch) * randf_range(0.97, 1.03) * (1.15 if sil else 1.0))
	# os bots em volta ouvem o tiro (sem silenciador de longe; com ele só bem perto) e reparam em quem atirou
	if bots and bots.has_method("ouvir_tiro"):
		bots.ouvir_tiro(muzzle, sil, "player")
	if W.has("PU"):
		_pump_t = 0.0
		_pump_snd = true
	if W.has("BA"):
		if int(w.mag) > 0:
			_ba_t = 0.0
	elif W.has("BO"):
		_bolt_t = 0.0
		_pump_set()
	var rc: float = W.recoil * (0.55 if ads else 1.0) * (0.75 if player.stance == DZPlayer.Stance.CROUCH else 1.0)
	player.pitch = clampf(player.pitch + deg_to_rad(rc), -1.1, 0.7)
	player.yaw += deg_to_rad(randf_range(-0.35, 0.35) * rc)
	kick = minf(0.06, kick + 0.012 * rc)
	bloom = minf(bloom + 0.35 * rc, 6.0)
	if int(w.mag) <= 0 and inv.count("ammo:" + String(W.cal)) > 0:
		get_tree().create_timer(0.25).timeout.connect(reload)

## clarão do cano e a luz dele. Mirando (câmera no olho) a boca do cano fica logo embaixo da mira e o clarão inteiro
## cobria a alça, a massa e a holográfica: aí ele vai para a frente da boca e o raio fica menor que a distância da boca
## até o meio da tela, então nunca chega na mira; a luz vai um pouco à frente, mais fraca e sem acender a própria arma
## (a moldura da holográfica e a massa brilhavam em volta da mira), só o cenário e as mãos.
## Visto de fora (3ª pessoa) continua do mesmo tamanho, 6 cm para trás da boca (o cano não tapa).
func _muzzle_flash(muzzle: Vector3, f: Vector3) -> void:
	var eye := smoothstep(0.0, 1.0, float(player.fp))
	var bore := -wnode.global_basis.z.normalized()
	var p := (muzzle - f * 0.06).lerp(muzzle + bore * 0.04, eye)
	# mirando ele abre mais para os lados (aparece dos dois lados da massa, sem subir até a mira)
	var a := lerpf(1.0, 1.8, eye)
	var size := FLASH_SIZE * randf_range(0.85, 1.1)
	var cam: Camera3D = player.cam
	if cam:
		# o meio da tela fica fora da elipse do clarão, com folga (a altura dela é no máximo 1,2 × a distância
		# da boca até a linha do meio da tela, contando a largura maior)
		var v := p - cam.global_position
		var ox := v.dot(cam.global_basis.x.normalized()) / a
		var oy := v.dot(cam.global_basis.y.normalized())
		size = minf(size, sqrt(ox * ox + oy * oy) * 1.2)
	var s := size / FLASH_SIZE
	flash.scale = Vector3(s * a, s, s)
	flash.global_position = p
	flash.visible = true
	if DIST.luz_efeito():
		flash_light.visible = true
		flash_light.global_position = muzzle + bore * 0.3 * eye
		flash_light.light_energy = lerpf(2.2, 1.2, eye)
		flash_light.light_cull_mask = (ALL_LAYERS & ~GUN_LAYER) if eye > 0.5 else ALL_LAYERS
	_flash_t = 0.045

## o que o tiro acertou (jogador de verdade, bot, escudo, porta, alvo ou parede): aplica o dano e os efeitos.
## Devolve {"p": onde acertou, "hit": acertou alguém ou um alvo, "res": 2 = derrubou, "key": em quem ("b:nome" bot,
## "p:id" jogador; o abate pode ser confirmado depois pela rede), "head": cabeça, "dead": morreu de vez, "alvo": alvo do treino}
func _shot_apply(h: Dictionary, lf: Dictionary, bh: Dictionary, nh: Dictionary, p: Vector3, n: Vector3, d: Vector3,
		dmg: float, pellets: int, th := {}, wid := "") -> Dictionary:
	var r := {"p": p, "hit": false, "res": 0, "key": "", "head": false, "dead": false, "alvo": false}
	var did: int = doors.door_of(h) if doors and bh.is_empty() else -1
	if not lf.is_empty() and bh.is_empty():
		did = int(lf.id)
	if not nh.is_empty():
		# outro jogador (online): manda o dano para ele
		r.p = nh.point
		net.damage(nh.id, dmg * (2.0 if nh.head else 1.0), nh.head, wid)     # wid: a arma do tiro (anti-trapaça confere)
		r.hit = true
		r.res = 1
		r.key = "p:" + String(nh.id)
		r.head = bool(nh.head)
		_impact(r.p, -d, true)
	elif not bh.is_empty():
		r.p = bh.point
		var head: bool = bh.head
		r.res = bots.damage(bh.bot, dmg * (2.0 if head else 1.0), head)
		r.hit = true
		r.key = "b:" + String(bh.bot.name)
		r.head = head
		r.dead = bool(bh.bot.dead)
		r["ass"] = r.dead and String(bh.bot.get("kk", "P")) != "P"     # finalizei o caído de outro: assistência
		_impact(r.p, -d, true)
	elif not th.is_empty():
		# pneu do buggy: fura (o carro segue no aro); no aro de metal é como tiro na lataria
		th.v.tire_shot(int(th.w), bool(th.pneu))
		r.hit = true
		_impact(p, n, false, th.v as Node)
		if not bool(th.pneu):
			_lataria(th.v as Node, p, n)            # no aro de metal: o "tchang" (o pneu estourando já tem o som dele)
	elif shields and SHIELD.is_hit(h):
		# escudo de campo: a bala para no aço, marca e (vários tiros no mesmo lugar) arranca o pedaço
		shields.shot(h, d, dmg * (1.6 if pellets > 1 else 1.0))
		_impact(p, n, false, null)
	elif did >= 0:
		# porta: a bala lasca a madeira e tira vida dela (sem vida, quebra)
		doors.damage(did, dmg * (1.6 if pellets > 1 else 1.0), p, d)
	elif not h.is_empty() and is_instance_valid(h.get("collider")) and (h.collider as Object).has_meta("on_shot"):
		# alvo do campo de treino (ou veículo). Tronco de árvore (arvores.gd) é corpo só do servidor de física, sem
		# objeto: collider vem nulo e cai no impacto comum
		((h.collider as Object).get_meta("on_shot") as Callable).call(p, d)
		r.hit = true
		r.alvo = (h.collider as Object).has_meta("alvo")
		_impact(p, n, false, h.collider as Node)
		if (h.collider as Node).is_in_group("veiculo"):
			_lataria(h.collider as Node, p, n)
	elif not h.is_empty():
		_impact(p, n, false, h.collider as Node)
		if is_instance_valid(h.get("collider")) and (h.collider as Object).has_meta("airdrop"):
			veh_impact(h.collider as Node, p, n)     # caixa do airdrop (airdrop_caixa.gd): aço, o "tchang" e a faísca
	return r

## meu tiro bateu no veículo: o "tchang" e a faísca aqui e o aviso para os outros aparelhos (match_net "vt": o
## mesmo efeito lá, a vida do veículo na cópia deles e, para quem está dentro, de onde veio o tiro)
func _lataria(v: Node, p: Vector3, n: Vector3) -> void:
	veh_impact(v, p, n)
	if net and net.has_method("veh_hit"):
		net.veh_hit(v, p, 1)

# ---------------- bala que voa e cai (snipers) ----------------
# A bala sai na linha da mira com a velocidade da arma ("VEL", m/s) e a gravidade puxa para baixo: perto quase não
# muda, de longe ela chega bem abaixo de onde a mira estava (quem atira tem que mirar mais alto). Ela leva um tempo
# para chegar: o acerto, o dano e o marcador só acontecem quando ela bate em alguma coisa.
const BALA_G := 18.0            # quanto a bala cai (m/s²): ~0,5 m a 200 m, ~1,2 m a 300 m, ~2 m a 400 m
const BALA_T := 2.2             # voando isso (s) sem bater em nada, some
const BALA_PASSO := 1.0 / 30.0  # trecho máximo de cada passo (s): quadro lento não deixa a curva virar reta
const BALA_RISCO := 7.0         # comprimento do risco do traçante (m)
var _bullets: Array = []        # balas voando: {p, v, o, mz, t, W, vis}
var _last_hit := {}             # último acerto em cada bot/jogador: {sn: foi sniper, d: distância, h: cabeça, ms}

## luneta: quanto (ângulo, rad) a bala da arma na mão cai abaixo da linha da mira a D metros; -1 = arma sem queda
func drop_angle(D: float) -> float:
	if not has_weapon():
		return -1.0
	var v := float(inv.weapon_data().get("VEL", 0.0))
	if v <= 0.0:
		return -1.0
	return BALA_G * D / (2.0 * v * v)

func _bullet_fire(o: Vector3, v: Vector3, muzzle: Vector3, W: Dictionary, wid: String, sil := false) -> void:
	var B := {"p": o, "v": v, "o": o, "mz": muzzle - o, "t": 0.0, "W": W, "vis": null, "wid": wid}
	# os outros jogadores veem o traçante até onde a bala vai parar no cenário
	if net:
		net.shot(muzzle, _bullet_land(o, v), wid, sil)
	# o primeiro pedaço já sai agora: de perto o acerto é na hora (risco curto, igual às outras armas)
	if _bullet_step(B, 1.0 / 60.0):
		_tracer(muzzle, B.p)
		return
	B.vis = _bullet_vis()
	_bullet_vis_at(B)
	_bullets.append(B)

func _bullets_tick(dt: float) -> void:
	var n := maxi(1, ceili(dt / BALA_PASSO))
	var h := dt / float(n)
	var i := 0
	while i < _bullets.size():
		var B: Dictionary = _bullets[i]
		var done := false
		for k in n:
			if _bullet_step(B, h):
				done = true
				break
		if done:
			if is_instance_valid(B.vis):
				(B.vis as Node).queue_free()
			_bullets.remove_at(i)
		else:
			_bullet_vis_at(B)
			i += 1

## anda a bala dt segundos (reta entre o antes e o depois; a curva vem dos passos). true = acabou (bateu ou cansou)
func _bullet_step(B: Dictionary, dt: float) -> bool:
	var p: Vector3 = B.p
	var v: Vector3 = B.v
	var p1 := p + v * dt + Vector3(0.0, -0.5 * BALA_G * dt * dt, 0.0)
	B.v = v + Vector3(0.0, -BALA_G * dt, 0.0)
	B.t = float(B.t) + dt
	var r := _bullet_seg(B, p, p1)
	if r.is_empty():
		B.p = p1
		return float(B.t) >= BALA_T or p1.y < -60.0
	B.p = r.p
	var dist := (B.o as Vector3).distance_to(r.p)
	if not r.hit:
		_far_puff(r.p)
	if r.hit:
		shots_hit += 1
		if hit_cb.is_valid():
			hit_cb.call(int(r.res) == 2)
	_note_hit(r, dist, true)
	if int(r.res) == 2:
		_last_hit.erase(r.key)
		_kill_show(dist, "derrubou" if not r.dead else ("assist" if bool(r.get("ass", false)) else ("cabeca" if r.head else "abate")))
	elif r.alvo:
		_kill_show(dist, "alvo")
	return true

## um trecho da bala, de a até b: o que ela acerta primeiro. {} = passou sem bater em nada
func _bullet_seg(B: Dictionary, a: Vector3, b: Vector3) -> Dictionary:
	var L := a.distance_to(b)
	if L < 0.0001:
		return {}
	var d := (b - a) / L
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = _excl()
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var dist := L
	var p := b
	var n := Vector3.UP
	if not h.is_empty():
		p = h.position
		n = h.normal
		dist = a.distance_to(p)
	var lf: Dictionary = doors.ray_leaf(a, d, dist) if doors else {}
	if not lf.is_empty():
		dist = float(lf.t)
		p = lf.pos
		h = {}
	var th := _tire_hit(a, d, dist)
	if not th.is_empty():
		dist = float(th.t)
		p = th.p
		n = th.n
		h = {}
		lf = {}
	if glass:
		glass.shoot(a, d, dist)
	if cactos:
		cactos.shoot(a, d, dist)
	var bh: Dictionary = bots.ray_hit(a, d, dist) if bots else {}
	var nh: Dictionary = net.ray_hit(a, d, dist) if net else {}
	if not nh.is_empty():
		net.set("tiro_o", B.o)                      # match_net: o aviso leva de onde a bala saiu ("o"), não o trecho
	if not bh.is_empty() and not nh.is_empty():
		if a.distance_to(bh.point) < a.distance_to(nh.point):
			nh = {}
		else:
			bh = {}
	if h.is_empty() and lf.is_empty() and bh.is_empty() and nh.is_empty() and th.is_empty():
		return {}
	# o dano cai com a distância de verdade: de onde a bala saiu até onde ela bateu
	var hp: Vector3 = nh.point if not nh.is_empty() else (bh.point if not bh.is_empty() else p)
	var W: Dictionary = B.W
	var dmg: float = float(W.dmg) * lerpf(1.0, 0.55, clampf((B.o as Vector3).distance_to(hp) / float(W.range), 0.0, 1.0))
	return _shot_apply(h, lf, bh, nh, p, n, d, dmg, 1, th, String(B.get("wid", "")))

## de longe a poeirinha normal do impacto some: a bala da sniper levanta uma nuvem do tamanho certo para ver na
## luneta onde ela caiu (e corrigir o próximo tiro)
var _puff_ramp: Gradient
func _far_puff(p: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var dc := p.distance_to(cam.global_position)
	if dc < 50.0:
		return
	var k := dc / 50.0
	if _puff_ramp == null:
		_puff_ramp = Gradient.new()
		_puff_ramp.set_color(0, Color(0.62, 0.57, 0.48, 0.85))
		_puff_ramp.set_color(1, Color(0.62, 0.57, 0.48, 0.0))
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.emitting = false
	ps.amount = 9
	ps.lifetime = 1.1
	ps.explosiveness = 0.92
	ps.direction = Vector3.UP
	ps.spread = 55.0
	ps.initial_velocity_min = 0.5 * k
	ps.initial_velocity_max = 1.4 * k
	ps.gravity = Vector3(0.0, -1.2 * k, 0.0)
	ps.damping_min = 0.8 * k
	ps.damping_max = 1.2 * k
	ps.scale_amount_min = 0.1 * k
	ps.scale_amount_max = 0.2 * k
	ps.color_ramp = _puff_ramp
	ps.mesh = impacto("gota")                  # a mesma bolinha do impacto (raio 0,5, 6 x 3)
	ps.material_override = impacto("nuvem")    # pronto no carregamento (aquecer_mats)
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(ps)
	ps.global_position = p + Vector3.UP * 0.05 * k
	ps.emitting = true
	get_tree().create_timer(1.6).timeout.connect(ps.queue_free)

## onde a bala vai parar no cenário (sem contar gente): o fim do traçante que os outros jogadores veem
func _bullet_land(o: Vector3, v: Vector3) -> Vector3:
	var ss := get_world_3d().direct_space_state
	var ex := _excl()
	var q := PhysicsRayQueryParameters3D.new()     # um pedido de raio para a curva toda (só muda o trecho)
	q.exclude = ex
	var p := o
	var dt := 0.05
	var t := 0.0
	while t < BALA_T:
		var p1 := p + v * dt + Vector3(0.0, -0.5 * BALA_G * dt * dt, 0.0)
		v.y -= BALA_G * dt
		q.from = p
		q.to = p1
		var h := ss.intersect_ray(q)
		if not h.is_empty():
			return h.position
		p = p1
		t += dt
	return p

## traçante da bala voando: risco atrás da ponta, que vai seguindo a curva
func _bullet_vis() -> Node3D:
	var holder := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = impacto("caixa")
	m.material_override = impacto("bala")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(m)
	get_tree().current_scene.add_child(holder)
	return holder

func _bullet_vis_at(B: Dictionary) -> void:
	if not is_instance_valid(B.vis):
		return
	var hd := B.vis as Node3D
	var s := (B.o as Vector3).distance_to(B.p)
	# perto da arma o risco sai do cano e vai encontrando o caminho da bala (que sai na linha da mira)
	var pos: Vector3 = (B.p as Vector3) + (B.mz as Vector3) * (1.0 - smoothstep(0.0, 30.0, s))
	var dir: Vector3 = (B.v as Vector3).normalized()
	# grossura: no mínimo uns 2 pixels na tela (de longe, e na luneta, a bala ainda aparece caindo)
	var th := 0.02
	var cam := get_viewport().get_camera_3d()
	if cam:
		var px := 2.0 * pos.distance_to(cam.global_position) * tan(deg_to_rad(cam.fov) * 0.5) \
			/ maxf(1.0, get_viewport().get_visible_rect().size.y)
		th = maxf(th, 2.0 * px)
	var ln := clampf(s, 0.05, BALA_RISCO)
	var m := hd.get_child(0) as MeshInstance3D
	m.scale = Vector3(th, th, ln)
	m.position = Vector3(0.0, 0.0, ln * 0.5)
	hd.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT), pos)

## guarda o último acerto em cada um (para o abate que a rede confirma depois)
func _note_hit(r: Dictionary, dist: float, sniper: bool) -> void:
	var k := String(r.key)
	if k == "":
		return
	_last_hit[k] = {"sn": sniper, "d": dist, "h": bool(r.head), "ms": Time.get_ticks_msec()}
	if _last_hit.size() > 80:
		var now := Time.get_ticks_msec()
		for kk in _last_hit.keys():
			if now - int(_last_hit[kk].ms) > 15000:
				_last_hit.erase(kk)

## abate confirmado depois (jogador de verdade, ou bot de quem roda os bots): o último tiro nele foi de sniper?
## Então mostra a distância. key = "p:id" ou "b:nome"
func kill_confirmed(key: String, kind := "") -> void:
	var e: Dictionary = _last_hit.get(key, {})
	_last_hit.erase(key)
	if e.is_empty() or not bool(e.sn) or Time.get_ticks_msec() - int(e.ms) > 8000:
		return
	_kill_show(float(e.d), kind if kind != "" else ("cabeca" if bool(e.h) else "abate"))

func _kill_show(dist: float, kind: String) -> void:
	if kill_cb.is_valid():
		kill_cb.call(dist, kind)

## tiro de outro jogador (online) ou de bot: o som da arma dele vindo de onde ele está
## travadas (0.99.183): os tiros dos outros (bots e jogadores da rede) tocam num conjunto fixo de tocadores 3D
## reaproveitados, em vez de criar e apagar um nó a cada tiro; além de 400 m (onde já não se ouvia) nem toca.
## Marca no mapa e na bússola e eco de longe: tiros.gd (quem = "b<n>" bot, "R:<id>" jogador; inimigo = marca).
## Com silenciador: baixo, abafado (barramento "Silenciado") e só até 3x o alcance da marca dele (90 a 180 m)
const VOZES_TIRO := 16
var _vozes: Array = []
var _voz_i := 0
var _tiros_no: Node = null

func remote_shot_sound(at: Vector3, wid: String, sil := false, quem := "", inimigo := true) -> void:
	var W: Dictionary = DZItems.WEAPONS.get(wid, {})
	var st := _snd(String(W.get("snd", "ar")))
	if st == null:
		return
	var pitch := float(W.get("pitch", 1.0)) * randf_range(0.97, 1.03)     # sorteia sempre (mesma ordem de antes)
	var cam := get_viewport().get_camera_3d()
	var ouvido: Vector3 = cam.global_position if cam else at
	var tr := _tiros()
	if tr:
		tr.ouvir(quem, at, wid, sil, inimigo, ouvido)
	var d2 := ouvido.distance_squared_to(at)
	var lim := TIROS.alcance(wid, true) * 3.0 if sil else 400.0
	if d2 > lim * lim:
		return
	var a := _voz(ouvido, d2)
	if a == null:
		return
	a.stream = st
	a.pitch_scale = pitch * (1.15 if sil else 1.0)
	a.volume_db = -4.0 if sil else 0.0
	a.unit_size = 8.0 if sil else 12.0
	a.max_distance = lim
	a.bus = TIROS.bus_sil() if sil else TIROS.bus_base()
	a.global_position = at
	a.play()

## as marcas de tiro da partida (main.gd: tiros); fora da partida não tem
func _tiros() -> Node:
	if _tiros_no == null or not is_instance_valid(_tiros_no):
		var m := get_parent()
		var t = m.get("tiros") if m else null
		_tiros_no = t if t is Node else null
	return _tiros_no

## um tocador livre; todos ocupados: o que toca mais longe (se for mais longe que este tiro; senão este fica mudo)
func _voz(ouvido: Vector3, d2: float) -> AudioStreamPlayer3D:
	if _vozes.is_empty() or not is_instance_valid(_vozes[0]):
		_vozes.clear()
		var cena := get_tree().current_scene
		if cena == null:
			return null
		for k in VOZES_TIRO:
			var a := AudioStreamPlayer3D.new()
			a.unit_size = 12.0
			a.max_distance = 400.0
			cena.add_child(a)
			_vozes.append(a)
	var pior: AudioStreamPlayer3D = null
	var pior_d := d2
	for k in VOZES_TIRO:
		var a: AudioStreamPlayer3D = _vozes[(_voz_i + k) % VOZES_TIRO]
		if not a.playing:
			_voz_i = (_voz_i + k + 1) % VOZES_TIRO
			return a
		var dk := a.global_position.distance_squared_to(ouvido)
		if dk > pior_d:
			pior_d = dk
			pior = a
	return pior

## som da recarga em duas partes, no ritmo da mão: [fim da 1ª parte (pente saindo), começo da 2ª parte,
## estalo do pente encaixando] (segundos no arquivo de som)
const RL_SND := {
	"recarga_fuzil": [0.5, 0.80, 0.90],
	"recarga_pistola": [0.75, 0.86, 0.96],
	"recarga_sniper": [0.6, 1.12, 1.22],
}
const RL_IN := 0.75             # a mão encaixa o pente em 75% da recarga (igual à animação da mão)

## escopeta de bomba: quanto a telha anda agora (0 parada na frente, 1 toda para trás)
func _pump_u() -> float:
	if _pump_t < PUMP_T0:
		return 0.0
	var t := _pump_t - PUMP_T0
	if t < PUMP_IN:
		return smoothstep(0.0, 1.0, t / PUMP_IN)
	t -= PUMP_IN
	if t < PUMP_STAY:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (t - PUMP_STAY) / PUMP_OUT)

## quanto a telha está para trás agora (m, no modelo da arma)
func _pump_off() -> float:
	if _pump_t < 0.0 or not has_weapon():
		return 0.0
	return _pump_u() * float(DZItems.WEAPONS[inv.weapon().id].get("PU", 0.0)) / 100.0

func _pump_tick(dt: float) -> void:
	if _pump_t < 0.0:
		return
	var was := _pump_t
	_pump_t += dt
	if _pump_snd and was < PUMP_T0 and _pump_t >= PUMP_T0:
		_pump_snd = false
		_play(snd2, "escopeta_bomba", -2.0)
	if _pump_t >= PUMP_T0 + PUMP_IN + PUMP_STAY + PUMP_OUT:
		_pump_t = -1.0
	_pump_set()

## onde a mira (holográfica ou luneta) senta na arma, no espaço do wnode: "R" = topo do trilho (na pistola, o topo
## do ferrolho entre a alça e a janela de ejeção), 4 mm acima (a mira compacta da pistola já desce esses 4 mm)
func _scope_seat(W: Dictionary) -> Vector3:
	return _pt(W.R) - _pt(W.G) + Vector3(0, 0.004, 0)

func _pump_set() -> void:
	if _pump_m == null or not has_weapon():
		return
	var W: Dictionary = DZItems.WEAPONS[inv.weapon().id]
	if W.has("BA"):
		# ferrolho de manejo: a alavanca gira e anda com o ferrolho; o pente some enquanto está fora
		var u := _cl_uv() if reloading and W.has("CL") else _ba_uv()
		_pump_m.set_shader_parameter("giro", u.x * deg_to_rad(float(W.BA)))
		_pump_m.set_shader_parameter("ferrolho", u.y * float(W.BO) / 100.0)
		_pump_m.set_shader_parameter("pente", 0.0 if _mag_out() else 1.0)
		_pump_m.set_shader_parameter("cartuchos", float(int(inv.weapon().mag)))
	elif W.has("AB"):
		_pump_m.set_shader_parameter("abre", _brk_u() * deg_to_rad(float(W.AB)))
		_pump_m.set_shader_parameter("carga", _brk_carga())
	elif W.has("BO"):
		# escopeta de pente: o ferrolho anda com o tiro (e com a manivela puxada), o pente some enquanto está fora
		# e a janela dele mostra os cartuchos que restam
		var hm := _mag_handle(W)
		var bu := _bolt_u()
		if W.has("SL") and not reloading and int(inv.weapon().mag) <= 0 and (_bolt_t < 0.0 or _bolt_t >= BOLT_BACK):
			bu = 1.0                    # pistola vazia: o ferrolho fica travado atrás
		var fe := maxf(bu * float(W.BO) / 100.0, hm)
		_pump_m.set_shader_parameter("ferrolho", fe)
		_pump_m.set_shader_parameter("manivela", hm)
		_pump_m.set_shader_parameter("pente", 0.0 if _mag_out() else 1.0)
		_pump_m.set_shader_parameter("cartuchos", float(int(inv.weapon().mag)))
		if W.kind == "pistol" and att_scope.mesh != null:
			# mira 1x da pistola presa no ferrolho: vai para trás no tiro, fica travada atrás com a pistola vazia e
			# anda com a mão na recarga (o shader empurra o ferrolho +Z em metros; a mira é irmã do modelo)
			att_scope.position = _scope_seat(W) + Vector3(0.0, 0.0, fe)
	else:
		_pump_m.set_shader_parameter("bomba", _pump_off())

## escopeta de dobradiça: quanto os canos estão abertos agora (0 fechada, 1 toda aberta)
func _brk_u() -> float:
	if not reloading:
		return 0.0
	var t := rl_t
	var t1 := _brk_shut_t()
	if t >= t1:
		return 0.0
	if t > t1 - BRK_CLOSE:
		# subindo: a mão acelera os canos até o estalo
		var c := (t - (t1 - BRK_CLOSE)) / BRK_CLOSE
		return 1.0 - c * c
	if t < BRK_OPEN:
		# caindo com o peso até o batente
		var o := t / BRK_OPEN
		return o * o
	# o batente devolve um pouquinho
	var b := (t - BRK_OPEN) / 0.16
	return 1.0 - 0.06 * sin(PI * b) if b < 1.0 else 1.0

## escopeta de dobradiça: as bases dos cartuchos nas câmaras (0 = vazias: do extrator até os novos entrarem)
func _brk_carga() -> float:
	return 0.0 if reloading and rl_t >= BRK_EJ and rl_t < BRK_SEAT else 1.0

## quando os canos acabam de fechar (s desde o começo da recarga)
func _brk_shut_t() -> float:
	return rl_len - BRK_SHUT + BRK_SNAP

## escopeta de dobradiça recarregando: a boca desce um pouco (0 a 1) enquanto está aberta
## Kar98: quanto a arma desce e gira na recarga (0 a 1): depois de abrir o ferrolho até o último cartucho entrar
func _cl_tilt() -> float:
	if not reloading or _cl_S.is_empty() or not has_weapon() or not is_same(inv.weapon(), rl_w) \
			or not DZItems.WEAPONS[inv.weapon().id].has("CL"):
		return 0.0
	var S := _cl_S
	var a := float(S.back) - 0.12
	var b := float(S.push1) if S.has("push1") else float(S.r0) + CL_ONE * float(_cl_n)
	return smoothstep(a, float(S.back) + 0.12, rl_t) * (1.0 - smoothstep(b, float(S.knob) + 0.05, rl_t))

func _brk_tilt(W: Dictionary) -> float:
	if not reloading or not W.has("AB"):
		return 0.0
	return smoothstep(0.0, 0.32, rl_t) * (1.0 - smoothstep(_brk_shut_t() - 0.12, rl_len, rl_t))

## mão esquerda na recarga da escopeta de dobradiça. Chamado depois de hold.weapon_grip (mão na telha fechada):
## gira a mão junto com os canos; no meio da recarga vai ao bolso da frente ("pocket", mundo), volta com dois
## cartuchos lado a lado na pinça (um para cada cano) e empurra os dois de uma vez
func _brk_hand(W: Dictionary, G: Vector3, pocket: Vector3) -> void:
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var a := deg_to_rad(float(W.AB))
	var H := T * (_pt(W.AH) - G)
	var R := Basis(Bo.x, -_brk_u() * a)
	hold.lh = H + R * (hold.lh - H)
	hold.ldir = R * hold.ldir
	hold.lacross = R * hold.lacross
	if hold.lthumb != Vector3.ZERO:
		hold.lthumb = H + R * (hold.lthumb - H)
	if not hold.lshape.is_empty():
		var sh: Dictionary = hold.lshape
		sh["o"] = H + R * ((sh.o as Vector3) - H)
		sh["ax"] = R * (sh.ax as Vector3)
		sh["ref"] = R * (sh.ref as Vector3)
	var t := rl_t
	var t_back := _brk_shut_t() - BRK_CLOSE - 0.05      # mão de volta na telha antes de levantar os canos
	if t <= BRK_LEAVE or t >= t_back:
		return
	# fora da telha: caminho da pinça em coordenadas da arma (a partir da empunhadura), com os canos todos abertos
	var Ti := T.affine_inverse()
	var Bi := Bo.inverse()
	var on: Vector3 = Ti * (hold.lh as Vector3)
	var Ra := Basis(Vector3.RIGHT, -a)
	var Hl := _pt(W.AH) - G
	var bd := Ra * Vector3(0.0, 0.0, -1.0)               # direção do cano aberto (para a boca)
	var nb := Ra * Vector3.UP                            # em cima dos canos abertos (a faixa)
	# pinça (origem do cartucho do cano da direita) com os dois todo dentro: as bases na culatra
	var seat := Hl + Ra * (Vector3(BRK_GAP * 0.5, 0.0, 0.0) - G - Hl)
	var pre := seat - bd * 0.075                         # pontas dos dois na boca das câmaras
	var pk: Vector3 = Ti * pocket
	var pk_up: Vector3 = Ti * (pocket + Vector3.UP * 0.09)
	var reach := float(hold.hand_len) * 1.25             # do punho até a pinça (aprox.: o hold.gd acerta o resto)
	# como a mão fica (dedos, do indicador ao mindinho): na telha; no bolso (dedos para baixo, palma para o corpo);
	# pondo os cartuchos (palma para baixo em cima das câmaras, dedos para a direita da arma, pontas segurando
	# os cartuchos pendurados)
	var q_on := _hand_q(Bi * (hold.ldir as Vector3), Bi * (hold.lacross as Vector3))
	var q_pk := _hand_q(bd, Vector3.LEFT)
	var hd := (Vector3.RIGHT * 0.75 + nb * 0.65).normalized()
	var q_in := _hand_q(hd, hd.cross(bd))
	var t_ret := BRK_SEAT + 0.1
	var q: Quaternion
	if t < BRK_OUT:
		q = q_on.slerp(q_pk, smoothstep(BRK_LEAVE, BRK_LEAVE + 0.2, t))
	elif t < t_ret:
		q = q_pk.slerp(q_in, smoothstep(BRK_OUT - 0.02, BRK_PRE - 0.08, t))
	else:
		q = q_in.slerp(q_on, smoothstep(t_ret, t_back - 0.04, t))
	var hb := Basis(q)
	var ld := hb.x
	var on_p := on + (Bi * (hold.ldir as Vector3)).normalized() * reach
	# [até, ponto]: a pinça chega em cada ponto no tempo dado (suave entre eles)
	var path: Array = [[BRK_LEAVE, on_p], [BRK_POCKET - 0.08, pk_up], [BRK_POCKET, pk], [BRK_OUT - 0.12, pk],
		[BRK_OUT, pk_up], [BRK_PRE, pre], [BRK_SEAT, seat], [BRK_SEAT + 0.04, seat],
		[t_ret + 0.08, seat - bd * 0.06 - nb * 0.02], [t_back, on_p]]
	var lp := on_p
	for i in range(1, path.size()):
		var t0: float = path[i - 1][0]
		var t1: float = path[i][0]
		if t <= t1:
			lp = (path[i - 1][1] as Vector3).lerp(path[i][1] as Vector3, smoothstep(t0, t1, t))
			break
	hold.ldir = Bo * ld
	hold.lacross = Bo * hb.y
	hold.lh = T * (lp - ld * reach)
	hold.lpinch = T * lp
	hold.lpinch_on = smoothstep(BRK_LEAVE, BRK_LEAVE + 0.16, t) * (1.0 - smoothstep(t_back - 0.2, t_back, t))
	hold.lshape = {}
	hold.lthumb = Vector3.ZERO
	hold.lcurl = 1.0
	# dedos: da pegada da telha meio abertos para o bolso, fecham na pinça com os cartuchos e voltam para a telha
	var g_in := smoothstep(BRK_LEAVE, BRK_LEAVE + 0.16, t) * (1.0 - smoothstep(t_back - 0.16, t_back, t))
	var g_pin := smoothstep(BRK_OUT - 0.16, BRK_OUT - 0.06, t) * (1.0 - smoothstep(t_ret, t_ret + 0.14, t) * 0.5)
	var f: Array = []
	for k in 5:
		var fk := lerpf(float(BRK_REACH[k]), float(BRK_PINCH[k]), g_pin)
		f.append(lerpf(1.0, fk, g_in))
	hold.lfingers = f
	# os dois cartuchos na pinça: aparecem saindo do bolso e ficam nas câmaras quando as bases encostam
	if t > BRK_OUT - 0.06 and t < BRK_SEAT + 0.02:
		_brk_shell(W, Bo * bd, Bo * Vector3.LEFT)

## pose do pente na arma (espaço da arma, a partir da empunhadura): r = quanto basculou (0 encaixado, 1 = MR[2] graus
## para a frente em volta da quina da frente da boca do poço), p = quanto desceu pelo próprio eixo (m)
func _mag_local(W: Dictionary, G: Vector3, r: float, p: float) -> Transform3D:
	var mr: Array = W.MR
	var k := deg_to_rad(float(W.get("MK", 0.0)))
	var ax := Vector3(0.0, cos(k), sin(k))                    # eixo do pente (para cima)
	var fw := Vector3(0.0, sin(k), -cos(k))                   # frente do pente
	var pv := fw * float(mr[0]) / 100.0 + ax * float(mr[1]) / 100.0
	var R := Basis(Vector3.RIGHT, deg_to_rad(float(mr[2])) * r)
	return Transform3D(Basis(), _pt(W.MG) - G) * Transform3D(R, pv - R * pv) * Transform3D(Basis(), -ax * p)

## palma esquerda segurando o pente (espaço do pente; eixos de hold._lpalm): no lado esquerdo, virada para ele, dedos
## para a frente dando a volta na frente do pente, indicador em cima
func _mag_grip(W: Dictionary) -> Transform3D:
	var k := deg_to_rad(float(W.get("MK", 0.0)))
	var ax := Vector3(0.0, cos(k), sin(k))
	var fw := Vector3(0.0, sin(k), -cos(k))
	var mh: Array = W.MH
	var o := fw * float(mh[0]) / 100.0 + ax * float(mh[1]) / 100.0 + Vector3(float(mh[2]) / 100.0, 0.0, 0.0)
	if W.has("MO"):
		# pistola: a palma embaixo da base (virada para cima, para dentro do pente), dedos para a frente subindo pela
		# frente dele, indicador do lado esquerdo
		return Transform3D(Basis(Vector3.LEFT, ax, fw), o)
	return Transform3D(Basis(ax, Vector3.RIGHT, fw), o)

## punho esquerdo e giro da mão para a palma ficar em P (mundo; eixos de hold._lpalm): [punho, quaternion de _hand_q]
func _wrist_of(P: Transform3D) -> Array:
	var b := P.basis.orthonormalized()
	return [P.origin - b.y * HOLD.GRIP_PALM - b.z * float(hold.hand_len) * HOLD.GRIP_AT, _hand_q(b.z, -b.x)]

## caminho suave por poses [[t, Transform3D]...]: posições numa curva que passa por todas (Catmull-Rom), giro de uma
## pose para a outra; sai e chega parado
func _path_xf(pts: Array, t: float) -> Transform3D:
	var n := pts.size()
	var t0: float = pts[0][0]
	var t1: float = pts[n - 1][0]
	var tt := t0 + smoothstep(t0, t1, t) * (t1 - t0)
	for i in range(1, n):
		var tb: float = pts[i][0]
		if tt <= tb or i == n - 1:
			var ta: float = pts[i - 1][0]
			var u := clampf((tt - ta) / maxf(tb - ta, 1e-4), 0.0, 1.0)
			var A: Transform3D = pts[i - 1][1]
			var B: Transform3D = pts[i][1]
			var pa: Vector3 = (pts[maxi(i - 2, 0)][1] as Transform3D).origin
			var pb: Vector3 = (pts[mini(i + 1, n - 1)][1] as Transform3D).origin
			var q := A.basis.get_rotation_quaternion().slerp(B.basis.get_rotation_quaternion(), u)
			return Transform3D(Basis(q), A.origin.cubic_interpolate(B.origin, pa, pb, u))
	return pts[n - 1][1]

## o pente na mão (criado na 1ª recarga; cópia do material para mostrar os cartuchos dele)
func _mag_node(W: Dictionary) -> MeshInstance3D:
	if _mag == null or not is_instance_valid(_mag):
		_mag = MeshInstance3D.new()
		_mag.top_level = true
		_mag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mag.visible = false
		wnode.add_child(_mag)
	var m: Mesh = load(String(W.MP))
	if _mag.mesh != m:
		_mag.mesh = m
		_mag_m = (m.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
		_mag.material_override = _mag_m
		_mag_sk = "?"
	if _mag_sk != _hand_sk:
		_mag_sk = _hand_sk
		GunSkin.paint(_mag_m, _hand_sk)        # o pente pintado como o da arma
	return _mag

## manivela puxada agora (m; recarga com o pente vazio): até o fim com a mão e volta batendo quando ela solta
func _mag_handle(W: Dictionary) -> float:
	if not reloading or not _mag_empty or not W.has("MP"):
		return 0.0
	var t := rl_t
	var bo := float(W.get("BO", 8.0)) / 100.0
	if W.has("SL"):
		# pistola vazia: o ferrolho está travado atrás; a mão puxa mais um pouco e solta, ele bate na frente
		if t < float(_mag_S.hdl):
			return bo
		if t < float(_mag_S.rack):
			return bo + SL_PULL * smoothstep(_mag_S.hdl, _mag_S.rack, t)
		var xs: float = (t - float(_mag_S.rack)) / maxf(float(_mag_S.slam) - float(_mag_S.rack), 0.01)
		return (bo + SL_PULL) * (1.0 - xs * xs) if xs < 1.0 else 0.0
	if t < float(_mag_S.hdl):
		return 0.0
	if t < float(_mag_S.rack):
		return bo * smoothstep(_mag_S.hdl, _mag_S.rack, t)
	var x: float = (t - float(_mag_S.rack)) / 0.035
	return bo * (1.0 - x * x) if x < 1.0 else 0.0

## o pente está fora da arma (o modelo da arma esconde o dele e o pente da mão aparece)
func _mag_out() -> bool:
	if not reloading or not has_weapon():
		return false
	var W: Dictionary = DZItems.WEAPONS[inv.weapon().id]
	return W.has("MP") and not _mag_S.is_empty() and rl_t < float(_mag_S.click)

## mão esquerda e pente na recarga da escopeta de pente. Chamado depois de hold.weapon_grip (mão na telha: de onde a
## mão sai e para onde volta)
func _mag_hand(W: Dictionary, G: Vector3, fwd_m: Vector3) -> void:
	_mag_seen = true
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var S: Dictionary = _mag_S
	var t := rl_t
	var up := Vector3.UP
	var left := up.cross(fwd_m).normalized()
	var mr: Array = W.MR
	var out_full := float(mr[3]) / 100.0
	var out_e := out_full * 0.55 if _mag_dump else out_full        # vai cair: a mão só tira um pouco e solta
	var grab: Array = W.get("MF", MAG_GRAB)
	var gl := _mag_grip(W)
	var m := _mag_node(W)
	var hg_lh: Vector3 = hold.lh
	var hg_q := _hand_q(hold.ldir, hold.lacross)
	var hg_shape: Dictionary = hold.lshape
	var hg_thumb: Vector3 = hold.lthumb
	# pente na arma: basculando e saindo, ou entrando e basculando de volta até o estalo
	var r := 0.0
	var p := 0.0
	if t >= S.reach and t < S.click:
		if t < S.rock:
			r = smoothstep(S.reach, S.rock, t)
		elif t < S.under:
			r = 1.0
			p = out_e * smoothstep(S.rock, S.out, t)
		elif t < S.seat:
			r = 1.0
			p = out_full * (1.0 - smoothstep(S.under, S.seat, t))
		else:
			var c := clampf((t - S.seat) / (S.click - S.seat), 0.0, 1.0)
			r = 1.0 - c * c                     # a mão acelera o pente até o estalo
	var MF := T * _mag_local(W, G, r, p)
	var P_on := MF * gl
	# bolso do pente na cintura (lado esquerdo, na frente; "MQ" muda o lugar): pente em pé, a frente dele para a frente
	# do corpo
	var pk: Array = W.get("MQ", MAG_PK)
	var pk_o := _bone_world("LeftUpLeg") + fwd_m * float(pk[0]) + left * float(pk[1]) + up * float(pk[2])
	var PK := Transform3D(Basis(up, -left, fwd_m), pk_o)
	var PK_up := PK.translated(up * 0.075)
	var vis: bool = t < float(S.click)
	var mix := 0.0
	var P := P_on
	var w_on := _wrist_of(P_on)
	var lh: Vector3 = w_on[0]
	var q: Quaternion = w_on[1]
	var palm_on := 1.0
	var pinch_on := 0.0
	var fing: Array = grab
	var pole_k := 0.0
	var keep_hg := false
	if t < S.reach:
		# saindo da telha: a mão desce um pouco por baixo da arma e abre antes de chegar no pente
		var k := smoothstep(0.0, S.reach, t)
		lh = hg_lh.lerp(lh, k) - Bo.y * 0.03 * sin(PI * k)
		q = hg_q.slerp(q, k)
		palm_on = k
		keep_hg = k < 0.2
		fing = _fing_mix(MAG_OPEN, grab, smoothstep(0.6, 1.0, k))
	elif t >= S.out and t < S.under:
		# pente fora da arma: vai com a mão até o bolso da cintura e volta com outro
		mix = 1.0 - smoothstep(S.under - 0.05, S.under, t)
		pole_k = smoothstep(S.out, S.out + 0.12, t) * (1.0 - smoothstep(S.under - 0.16, S.under, t))
		var P_out := T * _mag_local(W, G, 1.0, out_e) * gl
		var P_under := T * _mag_local(W, G, 1.0, out_full) * gl
		if t < S.in:
			var mid := P_out.interpolate_with(PK_up, 0.5).translated(left * 0.05 + fwd_m * 0.04)
			P = _path_xf([[S.out, P_out], [(S.out + S.up) * 0.5, mid], [S.up, PK_up], [S.in, PK]], t)
		elif t < S.new:
			P = PK
		else:
			var mid2 := P_under.interpolate_with(PK_up, 0.5).translated(left * 0.05 + fwd_m * 0.04)
			P = _path_xf([[S.new, PK], [S.up2, PK_up], [(S.up2 + S.under) * 0.5, mid2], [S.under, P_under]], t)
		var w := _wrist_of(P)
		lh = w[0]
		q = w[1]
		if _mag_dump:
			# soltou o pente velho: mão aberta até pegar o novo no bolso
			vis = t >= S.in
			fing = _fing_mix(MAG_OPEN, grab, smoothstep(S.in - 0.06, S.in, t))
		elif t >= S.in and t < S.new:
			# guardou o velho e pega o novo: a mão abre e fecha dentro do bolso
			vis = false
			fing = _fing_mix(grab, MAG_OPEN, sin(PI * (t - S.in) / (S.new - S.in)))
	elif t >= S.leave:
		var w_hg := [hg_lh, hg_q]
		if _mag_empty and t < S.end - 0.36:
			# pente vazio: a mão vai até a pá da manivela, puxa até o fim e solta
			var bo := float(W.get("BO", 8.0)) / 100.0
			var ch: Array = W.CH
			var man := bo * smoothstep(S.hdl, S.rack, t) if t < S.rack else bo
			var C := T * (_pt(ch) - G + Vector3(float(ch[2]) / 100.0, 0.0, man))
			var rd := Bo * Vector3(0.0, 0.5, -0.85).normalized()
			var ra := Bo * Vector3(0.0, -0.85, -0.5).normalized()
			var lh_c := C - rd * float(hold.hand_len) * 1.25
			var q_c := _hand_q(rd, ra)
			var k := smoothstep(S.leave, S.hdl - 0.04, t)
			lh = lh.lerp(lh_c, k)
			q = q.slerp(q_c, k)
			palm_on = 1.0 - smoothstep(S.leave, S.leave + 0.1, t)
			pinch_on = smoothstep(S.hdl - 0.12, S.hdl - 0.02, t)
			hold.lpinch = C
			fing = _fing_mix(_fing_mix(grab, MAG_OPEN, smoothstep(S.leave, S.leave + 0.1, t)), MAG_RACK, smoothstep(S.hdl - 0.1, S.hdl, t))
			if t >= S.rack:
				fing = _fing_mix(MAG_RACK, MAG_OPEN, smoothstep(S.rack, S.slam, t))
				pinch_on *= 1.0 - smoothstep(S.rack, S.slam, t)
		elif _mag_empty:
			# de volta para a telha (de onde soltou a manivela)
			var bo := float(W.get("BO", 8.0)) / 100.0
			var ch: Array = W.CH
			var C := T * (_pt(ch) - G + Vector3(float(ch[2]) / 100.0, 0.0, bo))
			var rd := Bo * Vector3(0.0, 0.5, -0.85).normalized()
			var k := smoothstep(S.end - 0.36, S.end, t)
			lh = (C - rd * float(hold.hand_len) * 1.25).lerp(hg_lh, k)
			q = _hand_q(rd, Bo * Vector3(0.0, -0.85, -0.5).normalized()).slerp(hg_q, k)
			palm_on = 0.0
			keep_hg = k > 0.8
			fing = MAG_OPEN
		else:
			# pente no lugar: a mão volta para a telha
			var k := smoothstep(S.leave, S.end, t)
			lh = lh.lerp(hg_lh, k) - Bo.y * 0.025 * sin(PI * k)
			q = q.slerp(w_hg[1] as Quaternion, k)
			palm_on = 1.0 - k
			keep_hg = k > 0.8
			fing = _fing_mix(grab, MAG_OPEN, smoothstep(0.0, 0.5, k))
	m.visible = vis
	if vis and _mag_m:
		_mag_m.set_shader_parameter("cartuchos", float(_mag_n0 if t < S.new else _mag_n1))
	var hb := Basis(q)
	hold.lh = lh
	hold.ldir = hb.x
	hold.lacross = hb.y
	hold.lpalm_t = P
	hold.lpalm_on = palm_on
	hold.lpinch_on = pinch_on
	if pole_k > 0.0:
		hold.lpole = (hold.lpole as Vector3).lerp(left * 0.8 - fwd_m * 0.35 - up * 0.4, pole_k)
	if keep_hg:
		hold.lshape = hg_shape
		hold.lthumb = hg_thumb
	else:
		hold.lshape = {}
		hold.lthumb = Vector3.ZERO
		hold.lcurl = 1.0
		hold.lfingers = fing
	hold.lmag = m
	hold.lmag_local = gl.affine_inverse()
	hold.lmag_fix = MF
	hold.lmag_mix = mix

## quadro da palma (eixos de hold._lpalm) que deixa o punho em lh com a mão girada em q (o contrário de _wrist_of)
func _palm_of(lh: Vector3, q: Quaternion) -> Transform3D:
	var hb := Basis(q)
	var bz := hb.x
	var bx := -hb.y
	var by := bz.cross(bx).normalized()
	return Transform3D(Basis(bx, by, bz), lh + by * HOLD.GRIP_PALM + bz * float(hold.hand_len) * HOLD.GRIP_AT)

## pistola ("MD"): o pente velho cai sozinho, a mão esquerda busca o novo no porta-pentes da cintura (de cabeça para
## baixo: a palma pega por cima da base), gira trazendo ele em pé por baixo do punho, enfia e bate com a palma. Vazia
## ("SL"), passa por cima da arma, a palma pega a traseira do ferrolho travado ("CH": [x, y, lado] cm, o ponto da palma
## em cima dele), puxa e solta. Chamado depois de hold.weapon_grip (a mão de apoio: de onde sai e para onde volta)
func _pmag_hand(W: Dictionary, G: Vector3, fwd_m: Vector3) -> void:
	_mag_seen = true
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var S: Dictionary = _mag_S
	var t := rl_t
	var up := Vector3.UP
	var left := up.cross(fwd_m).normalized()
	var pull := float((W.MR as Array)[3]) / 100.0
	var grab: Array = W.get("MF", MAG_PF)
	var gl := _mag_grip(W)
	var m := _mag_node(W)
	var hg_lh: Vector3 = hold.lh
	var hg_q := _hand_q(hold.ldir, hold.lacross)
	var hg_shape: Dictionary = hold.lshape
	var hg_thumb: Vector3 = hold.lthumb
	var P_hg := _palm_of(hg_lh, hg_q)
	# o pente: o velho escorregando para fora (caindo) até "out"; o novo subindo pelo punho de "under" até o estalo
	var p := 0.0
	if t < S.out:
		var a := maxf(0.0, t - float(S.reach))
		p = minf(0.5 * MD_G * a * a, pull)
	elif t >= S.under and t < S.click:
		if t < S.seat:
			p = lerpf(pull, MD_SEAT, smoothstep(S.under, S.seat, t))
		else:
			var c := clampf((t - S.seat) / (S.click - S.seat), 0.0, 1.0)
			p = MD_SEAT * (1.0 - c * c)             # a palma acelera o pente até o estalo
	var MF := T * _mag_local(W, G, 0.0, p)
	# porta-pentes na cintura ("MQ"): o pente de cabeça para baixo, a frente para a frente; a palma em cima da base
	var pk: Array = W.get("MQ", MAG_PK)
	var pk_o := _bone_world("LeftUpLeg") + fwd_m * float(pk[0]) + left * float(pk[1]) + up * float(pk[2])
	var PK := Transform3D(Basis(-left, -up, fwd_m), pk_o)
	var PK_up := PK.translated(up * 0.07)
	var P_under := T * _mag_local(W, G, 0.0, pull) * gl
	var P := P_hg
	var vis := false
	var mix := 1.0
	var palm_on := 0.0
	var pinch_on := 0.0
	var fing: Array = MAG_OPEN
	var pole_k := 0.0
	var keep_hg := false
	var l0 := 0.03                                   # a mão sai do punho logo depois do polegar no retém
	if t < S.out:
		# o pente velho escorregando do punho (fora da mão)
		vis = true
		mix = 0.0
	if t < l0:
		keep_hg = true
	elif t < S.in:
		# até o porta-pentes (por fora do corpo)
		var mid := P_hg.interpolate_with(PK_up, 0.5).translated(left * 0.07 + fwd_m * 0.05 - up * 0.02)
		P = _path_xf([[l0, P_hg], [(l0 + S.up) * 0.5, mid], [S.up, PK_up], [S.in, PK]], t)
		pole_k = smoothstep(l0, S.up, t)
		fing = _fing_mix(MAG_OPEN, grab, smoothstep(S.up, S.in, t) * 0.6)
		if t >= S.out:
			vis = false
	elif t < S.under:
		# pega o novo, tira do porta-pentes e traz girando até ficar em pé embaixo do punho
		vis = true
		mix = 1.0
		if t < S.new:
			P = PK
			fing = _fing_mix(_fing_mix(MAG_OPEN, grab, 0.6), grab, smoothstep(S.in, S.new, t))
		else:
			var mid2 := P_under.interpolate_with(PK_up, 0.5).translated(left * 0.06 + fwd_m * 0.05)
			P = _path_xf([[S.new, PK], [S.up2, PK_up], [(S.up2 + S.under) * 0.5, mid2], [S.under, P_under]], t)
			fing = grab
		pole_k = 1.0 - smoothstep(S.under - 0.16, S.under, t)
		palm_on = 1.0
	elif t < S.click:
		# enfiando: a mão vai com o pente (a palma embaixo da base); os dedos abrem quando o pente entra no punho
		vis = true
		mix = 0.0
		P = MF * gl
		palm_on = 1.0
		fing = _fing_mix(grab, MAG_PUSH, smoothstep(S.under, S.seat, t))
	else:
		var P_seat := T * _mag_local(W, G, 0.0, 0.0) * gl
		if t < S.leave:
			P = P_seat
			palm_on = 1.0 - smoothstep(S.click, S.leave, t)
			fing = _fing_mix(MAG_PUSH, MAG_OPEN, smoothstep(S.click, S.leave, t))
		elif _mag_empty:
			# por cima da arma até a traseira do ferrolho travado: a palma em cima, os dedos descendo pela direita
			var ch: Array = W.CH
			var hm := _mag_handle(W)
			# pistola com a mira 1x: a palma pega por cima da mira (ela anda com o ferrolho), não dentro dela
			var dy := 0.0
			if att_scope.mesh != null:
				dy = maxf(0.0, att_scope.position.y + float(att_scope.mesh.get_meta("top", 0.0)) - (_pt(ch).y - G.y))
			var Bp := Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, -1.0, 0.0), Vector3(0.9, -0.44, 0.0).normalized())
			var P_sl := T * Transform3D(Bp, _pt(ch) - G + Vector3(float(ch[2]) / 100.0, dy, hm))
			var P_sl0 := T * Transform3D(Bp, _pt(ch) - G + Vector3(float(ch[2]) / 100.0, dy, float(W.BO) / 100.0))
			if t < S.hdl:
				var midr := P_seat.interpolate_with(P_sl0, 0.5).translated(-Bo.x * 0.06 + Bo.y * 0.04)
				P = _path_xf([[S.leave, P_seat], [(S.leave + S.hdl) * 0.5, midr], [S.hdl, P_sl0]], t)
				palm_on = smoothstep(S.hdl - 0.1, S.hdl, t)
				fing = _fing_mix(MAG_OPEN, MAG_RACK, smoothstep(S.hdl - 0.1, S.hdl, t))
			elif t < S.rack:
				P = P_sl
				palm_on = 1.0
				fing = MAG_RACK
			else:
				# soltou: o ferrolho bate na frente e a mão volta para o punho
				var P_rel := T * Transform3D(Bp, _pt(ch) - G + Vector3(float(ch[2]) / 100.0, dy, float(W.BO) / 100.0 + SL_PULL))
				var k := smoothstep(S.rack, S.end, t)
				P = P_rel.interpolate_with(P_hg, k).translated(Bo.y * 0.03 * sin(PI * k))
				fing = _fing_mix(MAG_RACK, MAG_OPEN, smoothstep(S.rack, S.slam, t))
				keep_hg = k > 0.85
		else:
			# pente no lugar: a mão volta para o punho
			var k := smoothstep(S.leave, S.end, t)
			P = P_seat.interpolate_with(P_hg, k).translated(-Bo.y * 0.02 * sin(PI * k))
			fing = _fing_mix(MAG_OPEN, grab, 0.3 * sin(PI * k))
			keep_hg = k > 0.85
	m.visible = vis
	if vis and _mag_m:
		_mag_m.set_shader_parameter("cartuchos", float(_mag_n0 if t < S.in else _mag_n1))
	var w := _wrist_of(P)
	var hb := Basis(w[1] as Quaternion)
	if keep_hg:
		hold.lh = hg_lh
		hold.ldir = hg_q * Vector3.RIGHT
		hold.lacross = hg_q * Vector3.UP
		hold.lshape = hg_shape
		hold.lthumb = hg_thumb
	else:
		hold.lh = w[0]
		hold.ldir = hb.x
		hold.lacross = hb.y
		hold.lshape = {}
		hold.lthumb = Vector3.ZERO
		hold.lcurl = 1.0
		hold.lfingers = fing
	hold.lpalm_t = P
	hold.lpalm_on = palm_on
	hold.lpinch_on = pinch_on
	if pole_k > 0.0:
		hold.lpole = (hold.lpole as Vector3).lerp(left * 0.8 - fwd_m * 0.35 - up * 0.4, pole_k)
	hold.lmag = m
	hold.lmag_local = gl.affine_inverse()
	hold.lmag_fix = MF
	hold.lmag_mix = mix
	# polegar direito no botão do pente ("MRB": [x, y, lado] cm) enquanto o pente velho sai
	if W.has("MRB") and hold.rthumb != Vector3.ZERO:
		var kb := smoothstep(0.0, float(S.reach), t) * (1.0 - smoothstep(float(S.out), float(S.out) + 0.12, t))
		if kb > 0.0:
			var mb: Array = W.MRB
			hold.rthumb = (hold.rthumb as Vector3).lerp(T * (_pt(mb) - G + Vector3(float(mb[2]) / 100.0, 0.0, 0.0)), kb)

## dedos: de a para b (0 a 1), um por um
func _fing_mix(a: Array, b: Array, k: float) -> Array:
	var f: Array = []
	for i in 5:
		f.append(lerpf(float(a[i]), float(b[i]), k))
	return f

## tempos da troca de pente desta recarga: os da Saiga esticados por "MT" (o tambor pesa: tudo mais devagar)
func _mag_tl(W: Dictionary) -> Dictionary:
	var base: Dictionary = MAG_TE if _mag_empty else (MAG_TX if _mag_dump else MAG_T)
	if W.has("MD"):
		base = MAG_TPE if _mag_empty else MAG_TP
	var k := float(W.get("MT", 1.0))
	var S := {}
	for key in base:
		S[key] = float(base[key]) * k
	return S

## nome dos sons da troca de pente da arma ("SN" + "_solta", "_bolsa", "_encaixa", "_manivela", "_pente_chao")
static func _mag_sn(W: Dictionary) -> String:
	return String(W.get("SN", "saiga"))

## sons e a queda do pente solto, na hora certa da recarga da escopeta de pente
func _mag_events(W: Dictionary) -> void:
	var S: Dictionary = _mag_S
	var t := rl_t
	var sn := _mag_sn(W)
	if _mag_ev == 0 and t >= S.reach:
		_mag_ev = 1
		_play(snd2, sn + "_solta", -2.0)
	elif _mag_ev == 1 and t >= S.out:
		_mag_ev = 2
		if _mag_dump:
			_mag_drop(W)
	elif _mag_ev == 2 and t >= S.up - (0.0 if _mag_dump else 0.04):
		_mag_ev = 3
		_play(snd2, sn + "_bolsa", -4.0)
	elif _mag_ev == 3 and t >= S.click - MAG_ENC:
		_mag_ev = 4
		_play(snd2, sn + "_encaixa", -2.0)
	elif _mag_ev == 4 and _mag_empty and t >= S.hdl - 0.02:
		_mag_ev = 5
		_play(snd2, sn + "_manivela", -1.0)

## o pente solto cai da mão: some da mão e um igual cai girando, quica e fica deitado no chão um tempo
func _mag_drop(W: Dictionary) -> void:
	if not wnode.is_inside_tree() or not wnode.visible:
		return
	var G := _pt(W.G)
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var mr: Array = W.MR
	var md: bool = W.has("MD")
	# pistola: o pente já saiu inteiro do punho escorregando (e continua caindo)
	var xf := T * _mag_local(W, G, 0.0 if md else 1.0, float(mr[3]) / 100.0 * (1.0 if md else 0.55))
	var k := deg_to_rad(float(W.get("MK", 0.0)))
	var ax := Bo * Vector3(0.0, cos(k), sin(k))
	var gy := _ground_y(xf.origin)
	var e: Array = []
	var i := 0
	while i < _mdrop.size():
		if not is_instance_valid(_mdrop[i][0]):
			_mdrop.remove_at(i)
		else:
			i += 1
	for x in _mdrop:
		if not (x[0] as Node3D).visible:
			e = x
			break
	if e.is_empty():
		if _mdrop.size() < 2:
			var n := MeshInstance3D.new()
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var a := AudioStreamPlayer3D.new()
			a.unit_size = 4.0
			a.max_polyphony = 2
			n.add_child(a)
			get_tree().current_scene.add_child(n)
			e = [n, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, [], []]
			_mdrop.append(e)
		else:
			e = _mdrop.pop_front()
			_mdrop.append(e)
	var n0: MeshInstance3D = e[0]
	# o mesmo nó serve para o pente de qualquer arma: troca o modelo e o som se mudou
	var mm: Mesh = load(String(W.MP))
	if n0.mesh != mm:
		n0.mesh = mm
		n0.material_override = (mm.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
		(n0.get_child(0) as AudioStreamPlayer3D).stream = _snd(_mag_sn(W) + "_pente_chao")
	(n0.material_override as ShaderMaterial).set_shader_parameter("cartuchos", float(_mag_n0))
	GunSkin.paint(n0.material_override, _hand_sk)
	# pontas que encostam no chão ("MB", cm no espaço do pente) e como ele deita ("ML": [0 de lado / 2 numa face, altura cm])
	e[5] = W.get("MB", [[0.0, 0.0, 0.0], [0.0, -13.0, 0.0]])
	e[6] = W.get("ML", [0, 2.4])
	n0.global_transform = xf
	n0.visible = true
	if md:
		var v0 := MD_G * maxf(float(_mag_S.get("out", 0.2)) - float(_mag_S.get("reach", 0.0)), 0.05)
		e[1] = (player.velocity as Vector3) - ax * v0 + Bo.x * randf_range(-0.08, 0.08)
		e[2] = Bo.x * randf_range(0.6, 1.6) + ax * randf_range(-0.8, 0.8)
	else:
		e[1] = (player.velocity as Vector3) - ax * 0.35 + Bo.x * randf_range(-0.12, 0.12)
		e[2] = Bo.x * randf_range(1.5, 3.0) + ax * randf_range(-1.2, 1.2)
	e[3] = 0.0
	e[4] = gy

## altura do chão embaixo de um ponto (um raio; sem chão perto: os pés do jogador)
func _ground_y(from: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else (player.global_position as Vector3).y

## pentes caídos: caem girando, quicam e deitam (de lado, ou o tambor numa face); somem depois de um tempo
func _mdrop_tick(dt: float) -> void:
	for e in _mdrop:
		var n: MeshInstance3D = e[0]
		if not is_instance_valid(n) or not n.visible:
			continue
		e[3] = float(e[3]) + dt
		if float(e[3]) > 15.0:
			n.visible = false
			continue
		var v: Vector3 = e[1]
		if v == Vector3.ZERO:
			continue
		v.y -= 9.8 * dt
		var xf := n.global_transform
		xf.origin += v * dt
		var wv: Vector3 = e[2]
		if wv.length() > 0.01:
			xf.basis = Basis(wv.normalized(), wv.length() * dt) * xf.basis
		# o ponto mais baixo entre as pontas do pente
		var low := INF
		for b in (e[5] as Array):
			low = minf(low, (xf * (Vector3(float(b[0]), float(b[1]), float(b[2])) / 100.0)).y)
		var ml: Array = e[6]
		var face := int(ml[0]) == 2
		var fl: float = float(e[4]) + 0.02
		if low < fl:
			xf.origin.y += fl - low
			if v.y < -0.7 and n.get_child_count() > 0:
				var a := n.get_child(0) as AudioStreamPlayer3D
				a.volume_db = linear_to_db(clampf(-v.y / 4.0, 0.15, 1.0)) - 2.0
				a.pitch_scale = randf_range(0.92, 1.08)
				a.play()
			if v.y < -1.4:
				v = Vector3(v.x * 0.35, -v.y * 0.22, v.z * 0.35)
				e[2] = wv * 0.3 + (xf.basis.x if face else xf.basis.z) * 3.0
			else:
				# deitado: o eixo do pente na horizontal; de lado (a janela para cima ou para baixo) ou, o tambor, com a
				# face de trás no chão
				v = Vector3.ZERO
				var ax := xf.basis.y
				ax.y = 0.0
				ax = ax.normalized() if ax.length() > 0.01 else Vector3.FORWARD
				if face:
					xf.basis = Basis(ax.cross(Vector3.DOWN), ax, Vector3.DOWN)
				else:
					var sx := Vector3.UP if xf.basis.x.y >= 0.0 else Vector3.DOWN
					xf.basis = Basis(sx, ax, sx.cross(ax))
				xf.origin.y = float(e[4]) + float(ml[1]) / 100.0
		e[1] = v
		n.global_transform = xf

## escopeta de pente: quanto o ferrolho está para trás agora depois do tiro (0 a 1)
func _bolt_u() -> float:
	if _bolt_t < 0.0:
		return 0.0
	if _bolt_t < BOLT_BACK:
		return smoothstep(0.0, 1.0, _bolt_t / BOLT_BACK)
	var t := _bolt_t - BOLT_BACK
	if t < BOLT_STAY:
		return 1.0
	var x := clampf((t - BOLT_STAY) / BOLT_FWD, 0.0, 1.0)
	return 1.0 - x * x

func _bolt_tick(dt: float) -> void:
	var was := _bolt_t
	_bolt_t += dt
	if was < BOLT_EJ and _bolt_t >= BOLT_EJ and has_weapon():
		_bolt_eject(DZItems.WEAPONS[inv.weapon().id])
	if _bolt_t >= BOLT_BACK + BOLT_STAY + BOLT_FWD:
		_bolt_t = -1.0
	_pump_set()

## tiro da escopeta de pente: o cartucho vazio sai pela janela da direita ("EJ"), girando para a direita, para cima e
## um pouco para trás
func _bolt_eject(W: Dictionary) -> void:
	var path := String(W.get("CT", ""))
	if path == "" or not W.has("EJ") or not wnode.is_inside_tree() or not wnode.visible:
		return
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var ej: Array = W.EJ
	var from := T * (_pt(ej) - _pt(W.G) + Vector3(float(ej[2]) / 100.0, 0.0, 0.0))
	var vel: Vector3 = (player.velocity as Vector3) + Bo.x * randf_range(2.0, 2.7) + Bo.y * randf_range(1.0, 1.5) + Bo.z * randf_range(0.3, 0.7)
	var spin := Bo.y * randf_range(-20.0, -14.0) + Bo.z * randf_range(-5.0, 5.0)
	_ej_spawn(path, Transform3D(Bo, from), vel, spin, _ground_y(from))

## ferrolho de manejo agora: x = quanto a alavanca levantou (0 a 1), y = quanto o ferrolho foi para trás (0 a 1)
func _ba_uv() -> Vector2:
	var t := _ba_t
	if t < 0.0:
		return Vector2.ZERO
	var S := BA_T
	if t < S.grab:
		return Vector2.ZERO
	if t < S.lift:
		return Vector2(smoothstep(S.grab, S.lift, t), 0.0)
	if t < S.back:
		var x := (t - float(S.lift)) / (float(S.back) - float(S.lift))
		return Vector2(1.0, x * x * (2.0 - x))      # arranca e chega rápido no fim (bate atrás)
	if t < S.hold:
		return Vector2(1.0, 1.0)
	if t < S.fwd:
		return Vector2(1.0, 1.0 - smoothstep(S.hold, S.fwd, t))
	if t < S.shut:
		return Vector2(1.0 - smoothstep(S.fwd, S.shut, t), 0.0)
	return Vector2.ZERO

func _ba_tick(dt: float) -> void:
	var was := _ba_t
	_ba_t += dt
	var S := BA_T
	if was < S.grab and _ba_t >= S.grab:
		_play(snd2, "ferrolho_manejo", -2.0)
	if was < S.back - 0.02 and _ba_t >= S.back - 0.02 and has_weapon():
		_bolt_eject(DZItems.WEAPONS[inv.weapon().id])
	if _ba_t >= S.end:
		_ba_t = -1.0
		_pump_set()
		if _ba_rl:
			_ba_rl = false
			reload()
		return
	_pump_set()

## mão esquerda no manejo do ferrolho: sai do guarda-mão por baixo, a pinça (polegar e indicador) pega a bola da
## alavanca por baixo, levanta, puxa, empurra, abaixa, solta e volta. Chamado depois de hold.weapon_grip (a mão já
## está no guarda-mão: de onde sai e para onde volta)
func _ba_hand(W: Dictionary, G: Vector3) -> void:
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var S := BA_T
	var t := _ba_t
	var u := _ba_uv()
	var ang := u.x * deg_to_rad(float(W.BA))
	var ch: Array = W.CH
	var bh: Array = W.BH
	# bola da alavanca agora (modelo): gira em volta da haste e anda para trás com o ferrolho
	var hinge := Vector2(float(bh[1]), float(bh[0])) / 100.0
	var k0 := Vector2(float(ch[2]), float(ch[1])) / 100.0
	var kr := hinge + (k0 - hinge).rotated(-ang)
	var C := T * (Vector3(kr.x, kr.y, -float(ch[0]) / 100.0 + u.y * float(W.BO) / 100.0) - G)
	# dedos para a frente e um pouco para cima, palma virada para cima e para a arma: pega a bola por baixo
	var rd := Bo * Vector3(0.3, 0.25, -0.92).normalized()
	var ra := Bo * Vector3(0.7, -0.7, 0.05).normalized()
	var lh_c := C - rd * float(hold.hand_len) * 1.25
	var q_c := _hand_q(rd, ra)
	var hg_lh: Vector3 = hold.lh
	var hg_q := _hand_q(hold.ldir, hold.lacross)
	var k := 1.0
	if t < S.grab:
		k = smoothstep(S.go, S.grab - 0.02, t)
	elif t > S.free:
		k = 1.0 - smoothstep(S.free, S.end, t)
	var lh := hg_lh.lerp(lh_c, k)
	if t < S.grab or t > S.free:
		lh -= Bo.y * 0.035 * sin(PI * k)          # passa por baixo da arma
	var hb := Basis(hg_q.slerp(q_c, k))
	hold.lh = lh
	hold.ldir = hb.x
	hold.lacross = hb.y
	var pin := smoothstep(S.grab - 0.1, S.grab, t) * (1.0 - smoothstep(S.shut, S.free, t))
	hold.lpinch = C
	hold.lpinch_on = pin
	if k > 0.15:
		hold.lshape = {}
		hold.lthumb = Vector3.ZERO
		hold.lcurl = 1.0
		hold.lfingers = _fing_mix(MAG_OPEN, BA_GRIP, pin)

## bola da alavanca no mundo com o ferrolho em u (x = quanto levantou, y = quanto foi para trás; _ba_uv/_cl_uv)
func _knob_at(W: Dictionary, G: Vector3, u: Vector2) -> Vector3:
	var ang := u.x * deg_to_rad(float(W.BA))
	var ch: Array = W.CH
	var bh: Array = W.BH
	var hinge := Vector2(float(bh[1]), float(bh[0])) / 100.0
	var k0 := Vector2(float(ch[2]), float(ch[1])) / 100.0
	var kr := hinge + (k0 - hinge).rotated(-ang)
	return wnode.global_transform * (Vector3(kr.x, kr.y, -float(ch[0]) / 100.0 + u.y * float(W.BO) / 100.0) - G)

## pose da mão direita (Kar98): punho "w", giro "q" (_hand_q), ponto da pinça "p" e quanto ela puxa "pin", curvatura
## dos dedos "f" e "th" = só a ponta do polegar vai ao ponto; "side" põe o punho para o lado do mindinho (o polegar fica
## no ponto)
func _rp(p: Vector3, d: Vector3, palm: Vector3, f: Array, back: float, th := false, side := 0.0) -> Dictionary:
	var dn := d.normalized()
	var pm := (palm - dn * palm.dot(dn)).normalized()
	var ac := pm.cross(dn)
	return {"w": p - dn * float(hold.hand_len) * back + ac * float(hold.hand_len) * side, "q": _hand_q(dn, ac), "p": p, "f": f,
		"th": th, "pin": 1.0}

## a mão direita no punho, como hold.weapon_grip acabou de pôr
func _rp_grip() -> Dictionary:
	return {"w": hold.rh, "q": _hand_q(hold.rdir, hold.racross), "p": hold.rh, "f": BR_FIST, "th": false, "pin": 0.0,
		"grip": true}

## pinça na bola da alavanca por baixo: dedos para a frente e um pouco para cima, palma para cima e para a arma
func _rp_knob(C: Vector3, Bo: Basis) -> Dictionary:
	return _rp(C, Bo * Vector3(-0.3, 0.25, -0.92), Bo * Vector3(-0.63, 0.66, 0.38), BR_GRIP, 1.25)

## segurando o carregador (ou o cartucho) por cima: dedos para a frente e para baixo, palma para baixo; X = onde ele
## está (mundo), at = ponto da pinça no espaço dele
func _rp_obj(X: Transform3D, at: Vector3) -> Dictionary:
	var b := X.basis
	return _rp(X * at, b * Vector3(-0.1, -0.4, -0.91), b * Vector3(-0.2, -1.0, 0.1), CL_HOLD, 1.2)

## o mesmo objeto em cima da arma, com a mão vindo pela direita: palma para baixo, dedos para a esquerda por cima da
## caixa e o polegar para trás (o cotovelo fica baixo, ao lado do corpo)
func _rp_top(X: Transform3D, at: Vector3) -> Dictionary:
	var b := X.basis
	return _rp(X * at, b * Vector3(-0.85, -0.2, -0.3), b * Vector3(-0.3, -0.95, 0.1), CL_HOLD, 0.8, false, 0.08)

## polegar em cima do cartucho de cima do carregador encaixado (X), empurrando para baixo: a mão vem pela direita com a
## palma para baixo, os dedos fechados por cima da caixa e pelo lado esquerdo, o polegar para trás no cartucho
func _rp_push(X: Transform3D, desce: float) -> Dictionary:
	var b := X.basis
	var P := X * Vector3(0.0, CLIP_Y1 + float(_cl_n - 1) * CLIP_P + 0.006 - desce, -0.012)
	return _rp(P, b * Vector3(-0.85, 0.15, -0.35), b * Vector3(-0.35, -0.93, 0.0), CL_PUSH, 0.55, true, 0.3)

## põe a mão direita entre as poses A e B (0 = A, 1 = B); "off" desvia o punho no caminho (mundo). A pinça solta no
## começo do caminho e pega no fim; perto do punho a mão continua agarrando a empunhadura (hold.rshape)
func _rhand_set(A: Dictionary, B: Dictionary, k: float, off := Vector3.ZERO, keep := false) -> void:
	hold.rh = (A.w as Vector3).lerp(B.w, k) + off
	var hb := Basis((A.q as Quaternion).slerp(B.q, k))
	hold.rdir = hb.x
	hold.racross = hb.y
	hold.rpinch = A.p if k < 0.5 else B.p
	hold.rpinch_on = float(A.pin) * (1.0 - smoothstep(0.0, 0.35, k)) + float(B.pin) * smoothstep(0.65, 1.0, k)
	if keep:
		hold.rpinch = (A.p as Vector3).lerp(B.p, k)    # objeto na mão: a pinça não solta no caminho
		hold.rpinch_on = 1.0
	hold.rpinch_thumb = bool(A.th if k < 0.5 else B.th)
	if (A.has("grip") and k < 0.15) or (B.has("grip") and k > 0.85):
		return                                       # ainda (ou já) no punho: a pegada de sempre
	hold.rshape = {}
	hold.trigger_finger = false
	hold.rthumb = Vector3.ZERO
	hold.rtrig = Vector3.ZERO
	hold.rcurl = 1.0
	hold.rfingers = _fing_mix(A.f, B.f, k)

## Kar98: o manejo do ferrolho pela mão direita (chamado depois de hold.weapon_grip: a mão sai do punho e volta para
## ele); o caminho vai um pouco para fora, longe da coronha
func _ba_rhand(W: Dictionary, G: Vector3) -> void:
	var S := BA_T
	var t := _ba_t
	var Bo := wnode.global_transform.basis.orthonormalized()
	var knob := _rp_knob(_knob_at(W, G, _ba_uv()), Bo)
	if t < S.grab:
		var k := smoothstep(S.go, S.grab - 0.02, t)
		_rhand_set(_rp_grip(), knob, k, Bo.x * 0.025 * sin(PI * k))
	elif t > S.free:
		var k2 := smoothstep(S.free, S.end, t)
		_rhand_set(knob, _rp_grip(), k2, Bo.x * 0.025 * sin(PI * k2))
	else:
		_rhand_set(knob, knob, 1.0)

## tempos da recarga da Kar98 (s): abre o ferrolho, n cartuchos (carregador ou um por um) e fecha
func _cl_tl(n: int, one: bool) -> Dictionary:
	var S := {"grab": 0.2, "lift": 0.3, "back": 0.46}
	var t := 0.46
	if one:
		S["r0"] = t
		t += CL_ONE * float(n)
	else:
		S["pocket"] = 0.74
		S["leave"] = 0.86
		S["over"] = 1.12
		S["seat"] = 1.22
		S["push0"] = 1.32
		S["push1"] = 1.42 + 0.13 * float(n)
		t = float(S.push1)
	S["knob"] = t + 0.2
	S["fwd"] = float(S.knob) + 0.14
	S["shut"] = float(S.fwd) + 0.1
	S["free"] = float(S.shut) + 0.06
	S["end"] = float(S.free) + 0.26
	return S

## ferrolho na recarga da Kar98: x = quanto a alavanca levantou, y = quanto o ferrolho foi para trás (0 a 1)
func _cl_uv() -> Vector2:
	var S := _cl_S
	if not reloading or S.is_empty():
		return Vector2.ZERO
	var t := rl_t
	if t < float(S.grab):
		return Vector2.ZERO
	if t < float(S.lift):
		return Vector2(smoothstep(S.grab, S.lift, t), 0.0)
	if t < float(S.back):
		var x := (t - float(S.lift)) / (float(S.back) - float(S.lift))
		return Vector2(1.0, x * x * (2.0 - x))
	if t < float(S.knob):
		return Vector2(1.0, 1.0)
	if t < float(S.fwd):
		return Vector2(1.0, 1.0 - smoothstep(S.knob, S.fwd, t))
	if t < float(S.shut):
		return Vector2(1.0 - smoothstep(S.fwd, S.shut, t), 0.0)
	return Vector2.ZERO

## carregador: quanto a pilha já desceu (m) no instante t
func _cl_desce(t: float) -> float:
	var S := _cl_S
	if _cl_one or S.is_empty() or t <= float(S.push0):
		return 0.0
	return smoothstep(S.push0, S.push1, t) * (CLIP_Y1 - CLIP_BOCA + float(_cl_n - 1) * CLIP_P + 0.003)

## quantos cartuchos do carregador já passaram da boca com a pilha descida d
func _cl_past(d: float) -> int:
	if d <= 0.0:
		return 0
	return clampi(int(floor((d - (CLIP_Y1 - CLIP_BOCA)) / CLIP_P)) + 1, 0, _cl_n)

## um por um: quantos cartuchos já passaram (entraram no depósito) no instante t
func _cl_one_past(t: float) -> int:
	if not _cl_one or _cl_S.is_empty():
		return 0
	var r := t - float(_cl_S.r0)
	if r < 0.0:
		return 0
	return clampi(int(floor(r / CL_ONE)) + (1 if fposmod(r, CL_ONE) >= 0.58 else 0), 0, _cl_n)

## um cartucho do bolso para o depósito
func _cl_commit() -> void:
	_cl_in += 1
	if _cl_in >= _cl_n:
		rl_done = true
	if not has_weapon() or not is_same(inv.weapon(), rl_w):
		return
	var w: Dictionary = inv.weapon()
	var W: Dictionary = DZItems.WEAPONS[w.id]
	if int(w.mag) < int(W.mag):
		var antes := int(w.mag)
		w.mag = antes + inv.take("ammo:" + String(W.cal), 1)
		_mag_cofre(w, antes)

## sons, o estojo, a munição entrando e o carregador vazio pulando fora, na hora certa da recarga da Kar98
func _cl_events(W: Dictionary) -> void:
	var S := _cl_S
	var t := rl_t
	if _cl_one and trigger and _cl_in >= 1 and _cl_n > _cl_in:
		# atirou no meio: termina o cartucho que está na mão e fecha
		var n := clampi(int(floor((t - float(S.r0)) / CL_ONE)) + 1, _cl_in, _cl_n)
		if n < _cl_n:
			_cl_n = n
			_cl_S = _cl_tl(n, true)
			S = _cl_S
			rl_len = float(S.end)
			rl_in = rl_len + 1.0
			if _cl_in >= _cl_n:
				rl_done = true
	if _cl_ev == 0 and t >= float(S.grab):
		_cl_ev = 1
		_play(snd2, "kar_abre", -2.0)
	if _cl_ev == 1 and t >= float(S.back) - 0.02:
		_cl_ev = 2 if not _cl_one else 4
		if _cl_spent:
			_bolt_eject(W)
	if _cl_ev == 2 and t >= float(S.pocket) - 0.06:
		_cl_ev = 3
		_play(snd2, "kar_bolso", -4.0)
	if _cl_ev == 3 and t >= float(S.seat) - 0.09:
		_cl_ev = 4
		_play(snd2, "kar_clip", -2.0)
	var got := 0
	var heard := 0
	if _cl_one:
		got = _cl_one_past(t)
		heard = _cl_one_past(t + 0.07)
		var r := t - float(S.r0) - 0.14
		var pk := clampi(int(floor(r / CL_ONE)) + 1, 0, _cl_n) if r >= 0.0 else 0
		while _cl_pk < pk:
			_cl_pk += 1
			_play(snd2, "kar_bolso", -9.0, randf_range(1.0, 1.1))
	else:
		got = _cl_past(_cl_desce(t))
		heard = _cl_past(_cl_desce(minf(t + 0.07, float(S.push1))))
	while _cl_snd < heard:
		_cl_snd += 1
		_play(snd2, "kar_cartucho", -3.0, randf_range(0.96, 1.05))
	while _cl_in < got:
		_cl_commit()
	if _cl_ev == 4 and t >= float(S.knob) - 0.03:
		_cl_ev = 5
		_play(snd2, "kar_fecha", -1.0)
	if _cl_ev == 5 and t >= float(S.knob) + 0.03:
		_cl_ev = 6
		if not _cl_one:
			_clip_eject(W)

## o ferrolho fechando empurra o carregador vazio para fora da guia: pula para cima e para a direita, gira e cai
func _clip_eject(W: Dictionary) -> void:
	if _clip:
		_clip.visible = false
	var path := String(W.get("CV", ""))
	if path == "" or not wnode.is_inside_tree() or not wnode.visible:
		return
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var c := T * (_pt(W.CL) - _pt(W.G)) + Bo.y * (CLIP_H * 0.5)
	var vel: Vector3 = (player.velocity as Vector3) + Bo.y * randf_range(1.6, 2.1) + Bo.x * randf_range(0.6, 0.9) \
		+ Bo.z * randf_range(0.1, 0.3)
	var spin := Bo.z * randf_range(-9.0, -6.0) + Bo.x * randf_range(-3.0, 3.0)
	_ej_spawn(path, Transform3D(Basis(Bo.x, -Bo.z, Bo.y), c), vel, spin, _ground_y(c), "kar_clip_chao", 0.0013)

func _cl_hide() -> void:
	if _clip:
		_clip.visible = false
	if _rnd:
		_rnd.visible = false

## o carregador (cópia do material: "desce" e "cartuchos") ou o cartucho solto da recarga da Kar98 (na 1ª vez)
func _cl_node(W: Dictionary, one: bool) -> MeshInstance3D:
	var n: MeshInstance3D = _rnd if one else _clip
	if n == null or not is_instance_valid(n):
		n = MeshInstance3D.new()
		n.top_level = true
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		wnode.add_child(n)
		var m: Mesh = load(String(W.CR if one else W.CM))
		n.mesh = m
		if one:
			_rnd = n
		else:
			_clip = n
			_clip_m = (m.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
			_clip.material_override = _clip_m
	return n

## mão direita na recarga da Kar98 (chamado depois de hold.weapon_grip: a direita está no punho, a esquerda no
## guarda-mão). Bolsa do carregador: na frente do cinto, do lado direito
func _cl_hand(W: Dictionary, G: Vector3, fwd_m: Vector3, up: Vector3) -> void:
	_mag_seen = true
	var S := _cl_S
	if S.is_empty():
		return
	var t := rl_t
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var rt := fwd_m.cross(up).normalized()
	var knob := _rp_knob(_knob_at(W, G, _cl_uv()), Bo)
	var pouch := _bone_world("RightUpLeg") + fwd_m * 0.13 + up * 0.07 + rt * 0.02
	var PB := Basis(rt, up, -fwd_m)                  # carregador (ou cartucho) saindo da bolsa: em pé, para a frente
	var obj: MeshInstance3D = null
	var OX := Transform3D()
	if t < float(S.grab):
		var k := smoothstep(0.02, float(S.grab) - 0.02, t)
		_rhand_set(_rp_grip(), knob, k, Bo.x * 0.025 * sin(PI * k))
	elif t < float(S.back):
		_rhand_set(knob, knob, 1.0)
	elif _cl_one and t < float(S.knob):
		# um por um: bolso, janela, empurra para dentro do depósito
		var cb: Array = W.CB
		var XI := Transform3D(Bo, T * (_pt(cb) - G) + Bo.y * 0.006)
		var XO := Transform3D(Bo, XI.origin + Bo.x * 0.016 + Bo.y * 0.022)
		var XP := Transform3D(PB, pouch - PB * RND_PINCH)
		var r := t - float(S.r0)
		var j := int(floor(r / CL_ONE))
		var tau := r - float(j) * CL_ONE
		if j >= _cl_n:
			var k := smoothstep(float(S.r0) + CL_ONE * float(_cl_n), float(S.knob), t)
			_rhand_set(_rp_top(XI, RND_PINCH), knob, k, up * 0.03 * sin(PI * k))
		elif tau < 0.2:
			var A := knob if j == 0 else _rp_top(XI, RND_PINCH)
			var k := smoothstep(0.0, 0.2, tau)
			_rhand_set(A, _rp_obj(XP, RND_PINCH), k, rt * 0.04 * sin(PI * k))
		elif tau < 0.28:
			var dip := Transform3D(PB, XP.origin - up * 0.03 * sin(PI * (tau - 0.2) / 0.08))
			_rhand_set(_rp_obj(dip, RND_PINCH), _rp_obj(dip, RND_PINCH), 1.0)
			if tau >= 0.22:
				obj = _cl_node(W, true)
				OX = dip
		elif tau < 0.5:
			var XM := XP.interpolate_with(XO, 0.5)
			XM.origin += rt * 0.05 + up * 0.03
			OX = _path_xf([[0.28, XP], [0.39, XM], [0.5, XO]], tau)
			obj = _cl_node(W, true)
			_rhand_set(_rp_obj(OX, RND_PINCH), _rp_top(OX, RND_PINCH), smoothstep(0.28, 0.5, tau), Vector3.ZERO, true)
		else:
			OX = XO.interpolate_with(XI, smoothstep(0.5, 0.58, tau))
			if tau < 0.58:
				obj = _cl_node(W, true)
			_rhand_set(_rp_top(OX, RND_PINCH), _rp_top(OX, RND_PINCH), 1.0)
	elif not _cl_one and t < float(S.knob):
		# carregador: bolsa, guia, polegar empurrando os cartuchos
		var XS := Transform3D(Bo, T * (_pt(W.CL) - G))
		var XA := Transform3D(Bo, XS.origin + Bo.y * 0.022 + Bo.z * 0.004)
		var XP := Transform3D(PB, pouch - PB * CLIP_PINCH)
		var d := _cl_desce(t)
		if t < float(S.pocket):
			var k := smoothstep(float(S.back), float(S.pocket), t)
			_rhand_set(knob, _rp_obj(XP, CLIP_PINCH), k, rt * 0.06 * sin(PI * k))
		elif t < float(S.leave):
			OX = Transform3D(PB, XP.origin - up * 0.035 * sin(PI * (t - float(S.pocket)) / (float(S.leave) - float(S.pocket))))
			_rhand_set(_rp_obj(OX, CLIP_PINCH), _rp_obj(OX, CLIP_PINCH), 1.0)
			if t >= float(S.pocket) + 0.05:
				obj = _cl_node(W, false)
		elif t < float(S.seat):
			if t < float(S.over):
				var XM := XP.interpolate_with(XA, 0.5)
				XM.origin += rt * 0.05 + up * 0.04
				OX = _path_xf([[float(S.leave), XP], [(float(S.leave) + float(S.over)) * 0.5, XM], [float(S.over), XA]], t)
			else:
				OX = XA.interpolate_with(XS, smoothstep(S.over, S.seat, t))
			obj = _cl_node(W, false)
			_rhand_set(_rp_obj(OX, CLIP_PINCH), _rp_top(OX, CLIP_PINCH), smoothstep(float(S.leave), float(S.over), t), Vector3.ZERO, true)
		elif t < float(S.push0):
			OX = XS
			obj = _cl_node(W, false)
			_rhand_set(_rp_top(XS, CLIP_PINCH), _rp_push(XS, 0.0), smoothstep(S.seat, S.push0, t))
		elif t < float(S.push1):
			OX = XS
			obj = _cl_node(W, false)
			_rhand_set(_rp_push(XS, d), _rp_push(XS, d), 1.0)
		else:
			OX = XS
			obj = _cl_node(W, false)
			var k := smoothstep(S.push1, S.knob, t)
			_rhand_set(_rp_push(XS, d), knob, k, up * 0.03 * sin(PI * k))
		if obj != null:
			_clip_m.set_shader_parameter("desce", d)
			_clip_m.set_shader_parameter("cartuchos", float(_cl_n))
	elif t < float(S.free):
		if not _cl_one and _cl_ev < 6 and _clip != null:
			obj = _clip
			OX = Transform3D(Bo, T * (_pt(W.CL) - G))
		_rhand_set(knob, knob, 1.0)
	else:
		var k := smoothstep(float(S.free), float(S.end), t)
		_rhand_set(knob, _rp_grip(), k, Bo.x * 0.025 * sin(PI * k))
	for n in [_clip, _rnd]:
		if n != null and n != obj and (n as MeshInstance3D).visible:
			(n as MeshInstance3D).visible = false
	if obj != null:
		obj.global_transform = OX
		obj.visible = true

## um cartucho vazio voando (com os EJ_MAX em uso, reaproveita um deles). sn: som ao bater no chão; os cartuchos
## e os estojos caem calados ("" = sem som), só o carregador vazio da Kar98 faz barulho
func _ej_spawn(path: String, xf: Transform3D, vel: Vector3, spin: Vector3, gy: float, sn := "", rest := -1.0) -> void:
	var i := 0
	while i < _ej.size():
		if not is_instance_valid(_ej[i][0]):
			_ej.remove_at(i)
		else:
			i += 1
	var e: Array = []
	for x in _ej:
		if not (x[0] as Node3D).visible:
			e = x
			break
	if e.is_empty():
		if _ej.size() < EJ_MAX:
			var n := MeshInstance3D.new()
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var a := AudioStreamPlayer3D.new()
			a.unit_size = 3.0
			a.max_polyphony = 2
			n.add_child(a)
			get_tree().current_scene.add_child(n)
			e = [n, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.011]
			_ej.append(e)
		else:
			_ej_i = (_ej_i + 1) % _ej.size()
			e = _ej[_ej_i]
	var n0: MeshInstance3D = e[0]
	var m: Mesh = load(path)
	if n0.mesh != m:
		n0.mesh = m
		# deitado no chão: o eixo (z) na horizontal, o meio a um raio do chão
		var ab := m.get_aabb()
		e[5] = (ab.size.x + ab.size.y) * 0.25
	if rest >= 0.0:
		e[5] = rest                                  # chato (o carregador): a altura do meio deitado
	var a0 := n0.get_child(0) as AudioStreamPlayer3D
	var st: AudioStream = _snd(sn) if sn != "" else null
	if a0.stream != st:
		a0.stream = st
	n0.global_transform = xf
	n0.visible = true
	e[1] = vel
	e[2] = spin
	e[3] = 0.0
	e[4] = gy

## mão como quaternion: x = para onde os dedos apontam, y = do indicador ao mindinho (perpendicular)
func _hand_q(dir: Vector3, across: Vector3) -> Quaternion:
	var x := dir.normalized()
	var y := across - x * across.dot(x)
	y = y.normalized() if y.length() > 1e-4 else x.cross(Vector3.UP).normalized()
	return Basis(x, y, x.cross(y)).get_rotation_quaternion()

## mostra os dois cartuchos na mão esquerda apontando para dir, o 2º para o lado "across" (o hold.gd põe o 1º
## entre as pontas do polegar e do indicador)
func _brk_shell(W: Dictionary, dir: Vector3, across: Vector3) -> void:
	if _shell == null:
		var path := String(W.get("CT", ""))
		if path == "":
			return
		var m: Mesh = load(path)
		_shell = Node3D.new()
		_shell.top_level = true
		for k in 2:
			var c := MeshInstance3D.new()
			c.mesh = m
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.position = Vector3(BRK_GAP * k, 0.0, 0.0)
			_shell.add_child(c)
		wnode.add_child(_shell)
	hold.lobj = _shell
	hold.lobj_dir = dir
	hold.lobj_across = across
	_shell.visible = true

## o extrator joga os dois cartuchos vazios para trás (por cima do ombro); eles quicam e ficam um tempo no chão
func _brk_eject(W: Dictionary) -> void:
	var path := String(W.get("CT", ""))
	if path == "" or not wnode.is_inside_tree():
		return
	var T := wnode.global_transform
	var Bo := T.basis.orthonormalized()
	var G := _pt(W.G)
	var Hl := _pt(W.AH) - G
	var R := Basis(Vector3.RIGHT, -_brk_u() * deg_to_rad(float(W.AB)))
	var bd := Bo * (R * Vector3(0.0, 0.0, -1.0))
	var pv: Vector3 = player.velocity
	var from := T * (Hl + R * (Vector3(0.0, 0.0, -0.006) - G - Hl))
	var gy := _ground_y(from)                       # chão embaixo da arma (um raio só por recarga)
	for k in 2:
		var sd := 1.0 if k == 0 else -1.0
		var c := T * (Hl + R * (Vector3(BRK_GAP * 0.5 * sd, 0.0, -0.006) - G - Hl))
		var z := -bd
		_ej_spawn(path, Transform3D(Basis(Bo.x, z.cross(Bo.x), z), c), pv + z * (2.3 + 0.25 * k) + Vector3.UP * 0.7 + Bo.x * (0.35 * sd),
			Bo.x * (11.0 + 4.0 * k) + bd * (2.0 * sd), gy)

## cartuchos vazios: caem girando, quicam e deitam no chão; somem depois de uns segundos
func _ej_tick(dt: float) -> void:
	for e in _ej:
		var n: MeshInstance3D = e[0]
		if not is_instance_valid(n) or not n.visible:
			continue
		e[3] = float(e[3]) + dt
		if float(e[3]) > 6.0:
			n.visible = false
			continue
		var v: Vector3 = e[1]
		if v == Vector3.ZERO:
			continue
		v.y -= 9.8 * dt
		var xf := n.global_transform
		xf.origin += v * dt
		var wv: Vector3 = e[2]
		if wv.length() > 0.01:
			xf.basis = Basis(wv.normalized(), wv.length() * dt) * xf.basis
		var floor_y: float = float(e[4]) + float(e[5])
		if xf.origin.y < floor_y:
			xf.origin.y = floor_y
			var a: AudioStreamPlayer3D = n.get_child(0) as AudioStreamPlayer3D if n.get_child_count() > 0 else null
			if v.y < -0.6 and a != null and a.stream != null:
				# batendo no chão (só o carregador da Kar98 tem som): mais fraco a cada quique
				a.volume_db = linear_to_db(clampf(-v.y / 4.5, 0.12, 1.0)) - 3.0
				a.pitch_scale = randf_range(0.9, 1.12)
				a.play()
			if v.y < -1.0:
				v = Vector3(v.x * 0.4, -v.y * 0.25, v.z * 0.4)
				e[2] = wv * 0.35
			else:
				# deitado: o eixo do cartucho na horizontal
				v = Vector3.ZERO
				var ax := xf.basis.z
				ax.y = 0.0
				ax = ax.normalized() if ax.length() > 0.01 else Vector3.FORWARD
				xf.basis = Basis(Vector3.UP.cross(ax), Vector3.UP, ax)
		e[1] = v
		n.global_transform = xf

func reload() -> void:
	if not has_weapon() or reloading or draw_t > 0.0:
		return
	if _ba_t >= 0.0:
		_ba_rl = true
		return
	var w: Dictionary = inv.weapon()
	var W: Dictionary = DZItems.WEAPONS[w.id]
	if int(w.mag) >= int(W.mag) or inv.count("ammo:" + String(W.cal)) <= 0:
		return
	reloading = true
	rl_t = 0.0
	_pump_t = -1.0
	_pump_set()
	rl_len = W.reload
	rl_w = w
	rl_done = false
	rl_cut = -1.0
	rl_p2 = -1.0
	ads = false
	match String(W.kind):
		"pistol":
			rl_snd = "recarga_pistola"
		"sniper":
			rl_snd = "recarga_sniper"
		"shotgun":
			rl_snd = "serrada_abre" if W.has("AB") else "escopeta_cartucho"
		_:
			rl_snd = "recarga_fuzil"
	# escopeta: cartuchos entram um por um e a munição conta na bombada do fim
	rl_in = rl_len if W.kind == "shotgun" else rl_len * RL_IN
	if W.has("AB"):
		rl_in = _brk_shut_t()
		_brk_snd = 0
	if W.has("MP"):
		# escopeta de pente: a mão troca o pente (_mag_hand); os sons vão junto com ela (_mag_events)
		_mag_empty = int(w.mag) <= 0
		_mag_dump = _mag_empty or bool(W.get("MX", false))
		if W.has("BA"):
			# ferrolho de manejo: sem manivela; o pente vazio cai e o manejo vem depois da troca
			_ba_after = _mag_empty
			_mag_empty = false
		_mag_S = _mag_tl(W)
		rl_len = float(_mag_S.end)
		rl_in = float(_mag_S.click)
		rl_snd = ""
		_mag_ev = 0
		_mag_n0 = int(w.mag)
		_mag_n1 = mini(int(W.mag), int(w.mag) + inv.count("ammo:" + String(W.cal)))
		_bolt_t = -1.0
		_pump_set()
	if W.has("CL"):
		# Kar98: a mão direita abre o ferrolho, põe o carregador (com luneta, um cartucho de cada vez) e fecha; a
		# munição entra cartucho por cartucho (_cl_events)
		_cl_one = (w.get("att", {}) as Dictionary).has("scope")
		_cl_n = mini(int(W.mag) - int(w.mag), inv.count("ammo:" + String(W.cal)))
		_cl_in = 0
		_cl_snd = 0
		_cl_pk = 0
		_cl_ev = 0
		_cl_spent = int(w.mag) <= 0
		_cl_S = _cl_tl(_cl_n, _cl_one)
		rl_len = float(_cl_S.end)
		rl_in = rl_len + 1.0
		rl_snd = ""
	if rl_snd != "":
		_play(snd2, rl_snd, -2.0)
	if RL_SND.has(rl_snd):
		var sp: Array = RL_SND[rl_snd]
		rl_cut = float(sp[0])
		rl_p2 = maxf(rl_cut, rl_in - (float(sp[2]) - float(sp[1])))

## recarga andando: corta o som do pente saindo, toca o do pente entrando na hora em que a mão encaixa,
## e a munição entra no estalo (trocar de arma depois disso não perde a recarga)
func _reload_tick() -> void:
	if rl_snd != "":
		var st := _snd(rl_snd)
		if rl_cut >= 0.0 and rl_t >= rl_cut:
			rl_cut = -1.0
			if snd2.stream == st:
				snd2.stop()
		if rl_p2 >= 0.0 and rl_t >= rl_p2:
			var late := rl_t - rl_p2           # o quadro passou do ponto: começa o som um pouco adiante
			rl_p2 = -1.0
			snd2.stream = st
			snd2.volume_db = -2.0
			snd2.pitch_scale = 1.0
			snd2.play(float(RL_SND[rl_snd][1]) + late)
	if has_weapon() and is_same(inv.weapon(), rl_w) and DZItems.WEAPONS[inv.weapon().id].has("MP"):
		_mag_events(DZItems.WEAPONS[inv.weapon().id])
	if has_weapon() and is_same(inv.weapon(), rl_w) and DZItems.WEAPONS[inv.weapon().id].has("CL"):
		_cl_events(DZItems.WEAPONS[inv.weapon().id])
	if _brk_snd < 3 and rl_snd == "serrada_abre":
		if _brk_snd == 0 and rl_t >= BRK_EJ:
			_brk_snd = 1
			if has_weapon():
				_brk_eject(DZItems.WEAPONS[inv.weapon().id])
		elif _brk_snd == 1 and rl_t >= BRK_POCKET:
			_brk_snd = 2
			_play(snd2, "serrada_carrega", -2.0)
		elif _brk_snd == 2 and rl_t >= rl_len - BRK_SHUT:
			_brk_snd = 3
			_play(snd2, "serrada_fecha", -1.0)
	if not rl_done and rl_t >= rl_in:
		_commit_reload()
	if rl_t >= rl_len:
		_finish_reload()

## munição do bolso para o pente
func _commit_reload() -> void:
	rl_done = true
	if not has_weapon() or not is_same(inv.weapon(), rl_w):
		return
	var w: Dictionary = inv.weapon()
	var W: Dictionary = DZItems.WEAPONS[w.id]
	var need: int = int(W.mag) - int(w.mag)
	var got: int = inv.take("ammo:" + String(W.cal), need)
	var antes := int(w.mag)
	w.mag = antes + got
	_mag_cofre(w, antes)

func _finish_reload() -> void:
	if reloading and not rl_done:
		_commit_reload()
	reloading = false
	rl_w = null
	if _mag:
		_mag.visible = false
	_cl_hide()
	if not has_weapon():
		return
	var W: Dictionary = DZItems.WEAPONS[inv.weapon().id]
	if W.has("BA") and _ba_after:
		_ba_t = 0.0                 # o estojo do último tiro ainda está na câmara: maneja
	_ba_after = false
	if W.has("BO"):
		_pump_set()                 # pente de volta no modelo da arma
	if W.kind == "shotgun" and not W.has("AB") and not W.has("MP"):
		_play(snd2, "escopeta_bomba", -2.0)
		if W.has("PU"):
			_pump_t = PUMP_T0
			_pump_snd = false

## trocou de arma (ou guardou) no meio da recarga: se o pente ainda não encaixou, a recarga se perde
## e o som dela para (senão tocaria o pente entrando sem a munição entrar)
func _cancel_reload() -> void:
	if _shell:
		_shell.visible = false
	if _mag:
		_mag.visible = false
	_cl_hide()
	if reloading and not rl_done and _mag_ev > 0 and rl_snd == "":
		snd2.stop()
	if reloading and not rl_done and rl_snd != "" and (snd2.stream == _snd(rl_snd)
			or (rl_snd == "serrada_abre" and _brk_snd > 1)):
		snd2.stop()
	reloading = false
	rl_w = null
	rl_cut = -1.0
	rl_p2 = -1.0
	_ba_after = false
	if _pump_m:
		_pump_set()             # canos fechados e câmaras cheias de novo

# ---------------- efeitos ----------------
## traçante de a até b; strong = tiro vindo em você (mais grosso e mais lento: dá para ver de onde vem)
func _tracer(a: Vector3, b: Vector3, strong := false) -> void:
	var L := a.distance_to(b)
	if L < 2.0:
		return
	# travadas (0.99.183): a caixa de 1 m e o material da bala são os mesmos para todos (antes: malha e material
	# novos a cada tiro); a grossura e o comprimento vão na escala, então o risco fica igual
	var w := 0.035 if strong else 0.018
	var seg: float = minf(L, 9.0) if strong else minf(L, 6.0)
	# o risco que acabou volta escondido (_tracer_volta) e serve para o próximo tiro: sem criar e soltar 2 nós por
	# tiro. Só na cena da partida (a mesma da arma); fora dela fica como antes (nós novos, soltos no fim)
	var cs := get_tree().current_scene
	var guarda := cs != null and cs.is_ancestor_of(self)
	var holder: Node3D = null
	while guarda and not _tr_livres.is_empty():
		var c = _tr_livres.pop_back()
		if is_instance_valid(c):
			if (c as Node).get_parent() == cs:
				holder = c
				break
			(c as Node).queue_free()
	var m: MeshInstance3D
	if holder == null:
		m = MeshInstance3D.new()
		m.mesh = impacto("caixa")
		m.material_override = impacto("bala")
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder = Node3D.new()
		cs.add_child(holder)
		holder.add_child(m)
	else:
		m = holder.get_child(0) as MeshInstance3D
	# o risco fica atrás da ponta (cauda), começando no cano: nada aparece atrás de quem atirou
	m.scale = Vector3(w, w, seg)
	m.position = Vector3(0, 0, seg * 0.5)
	var dir := (b - a).normalized()
	holder.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT), a + dir * minf(seg, L))
	holder.visible = true              # (o guardado volta a aparecer já no lugar novo)
	var tw := holder.create_tween()
	var t := L / (260.0 if strong else 600.0)
	tw.tween_property(holder, "global_position", b, maxf(t, 0.08 if strong else 0.03))
	tw.tween_callback(_tracer_volta.bind(holder) if guarda else holder.queue_free)

const TR_LIVRES_MAX := 48         # traçantes escondidos guardados no máximo (os de sobra são soltos)
var _tr_livres: Array = []        # traçantes que já chegaram (escondidos na cena), prontos para o próximo tiro

## o risco chegou: some (escondido) e fica guardado para o próximo traçante
func _tracer_volta(h: Node3D) -> void:
	if _tr_livres.size() >= TR_LIVRES_MAX:
		h.queue_free()
		return
	h.visible = false
	_tr_livres.append(h)

## materiais e malhas do impacto da bala e do traçante da bala voando, feitos uma vez só e repartidos (antes cada
## tiro criava material, malha e uma textura de degradê nova). aquecer.gd desenha os materiais no carregamento.
static var _imp := {}
static func impacto(k: String) -> Resource:
	if _imp.is_empty():
		for b in [true, false]:
			var mt := StandardMaterial3D.new()
			mt.albedo_color = Color(0.55, 0.05, 0.05) if b else Color(0.42, 0.38, 0.33)
			mt.roughness = 1.0
			_imp["sangue" if b else "poeira"] = mt
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 6
		sm.rings = 3
		_imp["gota"] = sm
		var qm := QuadMesh.new()
		qm.size = Vector2(0.07, 0.07)
		_imp["furo"] = qm
		var hm := StandardMaterial3D.new()
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(0.05, 0.05, 0.05, 0.95))
		gr.set_color(1, Color(0.2, 0.18, 0.16, 0.0))
		gt.gradient = gr
		hm.albedo_texture = gt
		_imp["marca"] = hm
		var bl := StandardMaterial3D.new()
		bl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bl.albedo_color = Color(1.0, 0.85, 0.45)
		_imp["bala"] = bl
		var bx := BoxMesh.new()
		bx.size = Vector3.ONE
		_imp["caixa"] = bx
		# nuvem da bala de longe (_far_puff): sem luz, cor da rampa
		var nv := StandardMaterial3D.new()
		nv.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nv.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		nv.vertex_color_use_as_albedo = true
		_imp["nuvem"] = nv
	return _imp[k]

## para o aquecer.gd: [material, desenhado em multimesh (partículas)]
static func aquecer_mats() -> Array:
	return [[impacto("sangue"), true], [impacto("poeira"), true], [impacto("marca"), false], [impacto("bala"), false], [impacto("nuvem"), true]]

const IMP_LIVRES_MAX := 48         # emissores parados guardados no máximo por tipo (os de sobra são soltos)
var _imp_livres: Array = [[], []]  # emissores do impacto que já acabaram (escondidos na cena): [poeira, sangue]

func _impact(p: Vector3, n: Vector3, blood: bool, on: Node = null) -> void:
	# o emissor que acabou volta escondido (_imp_volta) e serve para o próximo impacto do mesmo tipo: sem criar e
	# soltar um nó por acerto. Só na cena da partida (a mesma da arma); fora dela fica como antes
	var cs := get_tree().current_scene
	var guarda := cs != null and cs.is_ancestor_of(self)
	var mat := impacto("sangue" if blood else "poeira")
	var ps: CPUParticles3D = null
	var livres: Array = _imp_livres[1 if blood else 0]
	while guarda and not livres.is_empty():
		var c = livres.pop_back()
		if is_instance_valid(c):
			if (c as Node).get_parent() == cs and (c as GeometryInstance3D).material_override == mat:
				ps = c
				break
			(c as Node).queue_free()
	if ps == null:
		ps = CPUParticles3D.new()
		ps.one_shot = true
		ps.emitting = false
		ps.amount = 10 if blood else 8
		ps.lifetime = 0.5 if blood else 0.7
		ps.explosiveness = 0.95
		ps.direction = n
		ps.spread = 35.0
		ps.initial_velocity_min = 1.0
		ps.initial_velocity_max = 3.5
		ps.gravity = Vector3(0, -6.0, 0)
		ps.scale_amount_min = 0.04
		ps.scale_amount_max = 0.09
		ps.mesh = impacto("gota")
		ps.material_override = mat
		cs.add_child(ps)
		ps.global_position = p + n * 0.03
		ps.emitting = true
	else:
		# parado e escondido desde a última vez (o jato acaba em 0,5/0,7 s e ele só volta em 1,2 s)
		ps.direction = n
		ps.global_position = p + n * 0.03
		ps.visible = true                  # antes do restart: o primeiro passo roda na hora, como num nó novo
		ps.restart()                       # o mesmo que emitting = true num nó novo (zera e sorteia semente nova)
	get_tree().create_timer(1.2).timeout.connect(_imp_volta.bind(ps, blood) if guarda else ps.queue_free)
	if not blood:
		# marca de bala na parede/chão
		# preso no objeto atingido: alvo que cai, carro que anda... o furo vai junto
		var host: Node = on if on is Node3D and is_instance_valid(on) else cs
		var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
		# já são 40: o mais velho vira o novo quando está no mesmo objeto e como foi criado (ninguém mexeu nele)
		if _holes.size() >= 40 and _furo_serve(_holes[0], host):
			var velho: MeshInstance3D = _holes.pop_front()
			velho.global_transform = Transform3D(Basis.looking_at(-n, up), p + n * 0.01)
			_holes.append(velho)
			return
		var hole := MeshInstance3D.new()
		hole.mesh = impacto("furo")
		hole.material_override = impacto("marca")
		hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(hole)
		hole.global_transform = Transform3D(Basis.looking_at(-n, up), p + n * 0.01)
		_holes.append(hole)
		while _holes.size() > 40:
			var old: Variant = _holes.pop_front()
			if is_instance_valid(old):
				(old as Node).queue_free()

## o emissor do impacto acabou (1,2 s): some (escondido) e fica guardado para o próximo do mesmo tipo
func _imp_volta(ps, blood: bool) -> void:
	if not is_instance_valid(ps):
		return
	var livres: Array = _imp_livres[1 if blood else 0]
	if livres.size() >= IMP_LIVRES_MAX:
		(ps as Node).queue_free()
		return
	(ps as Node3D).visible = false
	livres.append(ps)

# ---------------- bala na lataria dos veículos ----------------
## BALA NA LATARIA (0.99.251): o tiro que bate num veículo (carro, moto, helicóptero, ultraleve) faz o "tchang" do
## metal e solta faísca no ponto do acerto: o meu tiro (_shot_apply), o dos outros jogadores (match_net "vt") e o
## dos bots (bots.gd). Antes só tirava vida e fazia poeira/furo, sem som: quem estava dentro nem sabia que estavam
## atirando nele. Os sons são de tools/gen_sons_bala_lataria.py (o 4º tem o zunido do ricochete, sai menos vezes)
const SOM_LATARIA := ["res://assets/sfx/veiculos/bala_lataria_1.ogg", "res://assets/sfx/veiculos/bala_lataria_2.ogg",
	"res://assets/sfx/veiculos/bala_lataria_3.ogg", "res://assets/sfx/veiculos/bala_lataria_4.ogg"]
const LATARIA_VOZES := 8
const LATARIA_ALCANCE := 140.0     # m: daí para lá nem cria o som (o eco do tiro já chega de longe, tiros.gd)
const LATARIA_INTERVALO := 45      # ms: chumbos da escopeta no mesmo veículo no mesmo instante = um "tchang" só
var _lat_vozes: Array = []
var _lat_i := 0
var _lat_ms := {}                  # id do veículo -> hora do último som nele
var _lat_fx_ms := {}               # id do veículo -> [hora, faíscas nesse instante] (no máximo 3 por instante)
var _fa_livres: Array = []         # emissores de faísca que já acabaram (escondidos na cena)

## o tiro bateu no veículo v no ponto p (normal n): som do metal e faísca. Quem está dentro dele ouve mais forte
## (como de dentro da lataria). Não tira vida nem mexe no veículo: só o efeito
func veh_impact(v: Node, p: Vector3, n: Vector3) -> void:
	if not is_instance_valid(v) or not is_inside_tree():
		return
	var cena := get_tree().current_scene
	if cena == null:
		return
	var vid := v.get_instance_id()
	var now := Time.get_ticks_msec()
	var cam := get_viewport().get_camera_3d()
	var ouvido: Vector3 = cam.global_position if cam != null else p
	var dentro: bool = player != null and is_instance_valid(player) and player.get("veh") == v
	var perto: bool = dentro or ouvido.distance_squared_to(p) < LATARIA_ALCANCE * LATARIA_ALCANCE
	if perto and now - int(_lat_ms.get(vid, -100000)) >= LATARIA_INTERVALO:
		_lat_ms[vid] = now
		var a := _lat_voz(ouvido, ouvido.distance_squared_to(p))
		if a != null:
			var k := 3 if randf() < 0.18 else randi() % 3       # ricochete de vez em quando
			a.stream = load(SOM_LATARIA[k])
			a.bus = TIROS.bus_base()
			a.volume_db = 2.0 if dentro else 0.0
			a.pitch_scale = randf_range(0.9, 1.12)
			a.global_position = p
			a.play()
		if _lat_ms.size() > 64:
			_lat_ms.clear()
	# faísca: no máximo 3 por veículo no mesmo instante (escopeta) e só onde dá para ver
	if not perto:
		return
	var fx: Array = _lat_fx_ms.get(vid, [-100000, 0])
	if now - int(fx[0]) >= LATARIA_INTERVALO:
		fx = [now, 0]
	if int(fx[1]) >= 3:
		return
	fx[1] = int(fx[1]) + 1
	_lat_fx_ms[vid] = fx
	if _lat_fx_ms.size() > 64:
		_lat_fx_ms.clear()
	_faisca(cena, p, n if n.length_squared() > 0.01 else Vector3.UP)

## voz livre para o som da lataria (8 guardadas na cena; todas tocando: a mais longe de quem ouve)
func _lat_voz(ouvido: Vector3, d2: float) -> AudioStreamPlayer3D:
	if _lat_vozes.is_empty() or not is_instance_valid(_lat_vozes[0]):
		_lat_vozes.clear()
		var cena := get_tree().current_scene
		if cena == null:
			return null
		for k in LATARIA_VOZES:
			var a := AudioStreamPlayer3D.new()
			a.unit_size = 9.0
			a.max_distance = LATARIA_ALCANCE
			cena.add_child(a)
			_lat_vozes.append(a)
	var pior: AudioStreamPlayer3D = null
	var pior_d := d2
	for k in LATARIA_VOZES:
		var a: AudioStreamPlayer3D = _lat_vozes[(_lat_i + k) % LATARIA_VOZES]
		if not a.playing:
			_lat_i = (_lat_i + k + 1) % LATARIA_VOZES
			return a
		var dk := a.global_position.distance_squared_to(ouvido)
		if dk > pior_d:
			pior_d = dk
			pior = a
	return pior

## faísca da bala no metal: os mesmos riscos de luz da faísca do aro no asfalto (pneus.gd, já aquecidos no
## carregamento), poucos, rápidos e espirrando para fora da lataria
func _faisca(cena: Node, p: Vector3, n: Vector3) -> void:
	var ps: CPUParticles3D = null
	while not _fa_livres.is_empty():
		var c = _fa_livres.pop_back()
		if is_instance_valid(c) and (c as Node).get_parent() == cena:
			ps = c
			break
		if is_instance_valid(c):
			(c as Node).queue_free()
	if ps == null:
		ps = load("res://scripts/pneus.gd")._faisca_nova()
		ps.one_shot = true
		ps.emitting = false
		ps.amount = 9
		ps.lifetime = 0.24
		ps.explosiveness = 1.0
		ps.spread = 50.0
		ps.initial_velocity_min = 3.5
		ps.initial_velocity_max = 8.0
		ps.scale_amount_min = 0.35
		ps.scale_amount_max = 0.75
		cena.add_child(ps)
	ps.direction = n
	ps.global_position = p + n * 0.02
	ps.visible = true
	ps.restart()
	get_tree().create_timer(0.6).timeout.connect(_fa_volta.bind(ps))

func _fa_volta(ps) -> void:
	if not is_instance_valid(ps):
		return
	if _fa_livres.size() >= 12:
		(ps as Node).queue_free()
		return
	(ps as Node3D).visible = false
	_fa_livres.append(ps)

## o furo mais velho pode virar o novo? Só se está no mesmo objeto (sem trocar de pai) e do jeito que foi criado:
## ninguém mexeu nele depois (faixa de distância dos veículos, material de queimado, camadas...). Senão: furo novo
func _furo_serve(h, host: Node) -> bool:
	if not is_instance_valid(h) or not (h is MeshInstance3D):
		return false
	var m := h as MeshInstance3D
	return not m.is_queued_for_deletion() and m.get_parent() == host and m.visible and m.mesh == impacto("furo") \
		and m.material_override == impacto("marca") and m.material_overlay == null and m.transparency == 0.0 \
		and m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and m.layers == 1 and m.lod_bias == 1.0 \
		and m.visibility_range_begin == 0.0 and m.visibility_range_end == 0.0 \
		and m.visibility_range_begin_margin == 0.0 and m.visibility_range_end_margin == 0.0 \
		and m.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

# ---------------- soco (sem arma) ----------------
func punching() -> bool:
	return punch_t >= 0.0 or _guard > 0.3

func _punch_tick(dt: float) -> void:
	_punch_cd -= dt
	_guard = maxf(0.0, _guard - dt)
	if (_pressed or (trigger and not _trig_was)) and _punch_cd <= 0.0:
		punch_t = 0.0
		_punch_cd = 0.42
		_punch_hit = false
		_punch_side = -_punch_side
		aim_w = 1.0
		ready_t = 0.0
	if punch_t >= 0.0:
		punch_t += dt
		if punch_t >= 0.11 and not _punch_hit:
			_punch_hit = true
			_punch_hit_test()
		if punch_t >= 0.34:
			punch_t = -1.0
			_guard = 1.2
	elif trigger and _punch_cd <= 0.0:
		_trig_was = false              # segurando o botão: continua socando

## acertou? porta (madeira), bot (corpo) ou só o ar
func _punch_hit_test() -> void:
	var sh := _bone_world("RightArm")
	var shl := _bone_world("LeftArm")
	var chest := (sh + shl) * 0.5
	var dir := (aim_point - chest)
	dir.y = clampf(dir.y, -0.5 * Vector2(dir.x, dir.z).length(), 0.5 * Vector2(dir.x, dir.z).length())
	dir = dir.normalized()
	var reach := 1.35
	var q := PhysicsRayQueryParameters3D.create(chest, chest + dir * reach)
	q.exclude = [player.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var alc := reach if h.is_empty() else chest.distance_to(h.position)   # parede (ou porta) na frente: o soco para nela
	var nh: Dictionary = net.ray_hit(chest, dir, alc) if net else {}
	if not nh.is_empty():
		net.damage(nh.id, 14.0, false, "soco")
		_play(snd2, "soco_corpo", -2.0, randf_range(0.95, 1.05))
		if hit_cb.is_valid():
			hit_cb.call(false)
		return
	var bh: Dictionary = bots.ray_hit(chest, dir, alc) if bots else {}
	if not bh.is_empty():
		var res: int = bots.damage(bh.bot, 14.0, false)
		_play(snd2, "soco_corpo", -2.0, randf_range(0.95, 1.05))
		if hit_cb.is_valid():
			hit_cb.call(res == 2)
		return
	if glass:
		var gr: Array = glass.ray(chest, dir, reach if h.is_empty() else chest.distance_to(h.position))
		if int(gr[0]) >= 0:
			glass.break_pane(int(gr[0]), dir, chest + dir * float(gr[1]))
			_play(snd2, "soco_corpo", -6.0, 1.3)
			return
	var did: int = doors.door_of(h) if doors else -1
	var hpos: Vector3 = h.position if not h.is_empty() else chest + dir * reach
	var lf: Dictionary = doors.ray_leaf(chest, dir, chest.distance_to(hpos)) if doors else {}
	if not lf.is_empty():
		did = int(lf.id)
		hpos = lf.pos
	if did >= 0:
		doors.damage(did, 34.0, hpos, dir, false, "soco_porta")
		return
	if not h.is_empty() and is_instance_valid(h.get("collider")) and (h.collider as Object).has_meta("on_shot"):
		((h.collider as Object).get_meta("on_shot") as Callable).call(h.position, dir)
		return
	if not h.is_empty():
		_play(snd2, "portas/soco_porta", -8.0, 0.8)
		return
	_play(snd2, "soco_vento", -6.0, randf_range(0.95, 1.1))

## braços no soco: guarda alta e o braço sai reto (alterna os lados)
func _punch_pose(dt: float) -> void:
	if hold == null:
		return
	var model: Node3D = player.model
	var sh := _bone_world("RightArm")
	var shl := _bone_world("LeftArm")
	var chest := (sh + shl) * 0.5
	var fwd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var up := Vector3.UP
	var rt := fwd.cross(up).normalized()
	var k := 0.0
	if punch_t >= 0.0:
		var u := punch_t / 0.34
		k = u / 0.35 if u < 0.35 else maxf(0.0, 1.0 - (u - 0.35) / 0.65)
		k = smoothstep(0.0, 1.0, k)
	var gr := chest + fwd * 0.24 + up * 0.1 + rt * 0.13
	var gl := chest + fwd * 0.26 + up * 0.12 - rt * 0.12
	var hit := chest + fwd * 0.6 + up * 0.08
	if _punch_side > 0.0:
		hold.rh = gr.lerp(hit + rt * 0.04, k)
		hold.lh = gl
	else:
		hold.rh = gr
		hold.lh = gl.lerp(hit - rt * 0.04, k)
	hold.rdir = fwd.lerp(up, 0.15).normalized()
	hold.ldir = fwd.lerp(up, 0.15).normalized()
	hold.racross = -up
	hold.lacross = -up
	hold.rpole = rt * 0.6 - up
	hold.lpole = -rt * 0.6 - up
	hold.trigger_finger = false
	hold.rcurl = 1.25
	hold.lcurl = 1.25
	hold.right_on = true
	hold.left_on = true
	hold.pitch = 0.0
	hold.side = rt
	hold.amount = move_toward(hold.amount, 1.0 if (punch_t >= 0.0 or _guard > 0.3) else 0.0, dt * 10.0)

# ---------------- cura ----------------
const CAN_H := 0.167      # altura da lata do energético (models.gd)

## braços usando o item: bandagem (_band_pose: a mão direita enrola a faixa no antebraço esquerdo), kit (as duas
## mãos no kit e depois a injeção no braço), energético (bebe a lata), analgésico (comprimido na boca)
func _heal_pose(dt: float) -> void:
	if player.using == "":
		_toss_pose(dt)
		return
	if player.using == "galao":
		_galao_pose(dt)
		return
	if player.using == "pneu":
		_pneu_pose(dt)
		return
	var fpv: bool = (player.hands_fp() and player.fp > 0.05) or _eye_v
	if player.using == "bandagem":
		_band_pose(dt, fpv)
		return
	if player.using == "analgesico":
		_med_pose(dt, fpv)
		return
	if player.using == "socorros" and not fpv and skel != null:
		_kit_pose(dt)
		return
	if fpv:
		_heal_pose_fp(dt)
		return
	var key: String = player.using
	var model: Node3D = player.model
	var sh := _bone_world("RightArm")
	var shl := _bone_world("LeftArm")
	var chest := (sh + shl) * 0.5
	var fwd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var up := Vector3.UP
	var rt := fwd.cross(up).normalized()
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var lh := chest + fwd * 0.3 - up * 0.16 - rt * 0.05
	var rh := chest + fwd * 0.3 - up * 0.16 + rt * 0.1
	var rdir := -rt
	var racross := -up
	var can_t := Transform3D.IDENTITY
	var left := true
	match key:
		"socorros", "kit_medico":
			lh = chest + fwd * 0.34 - up * 0.2 - rt * 0.09
			rh = chest + fwd * 0.34 - up * 0.2 + rt * 0.09
			if u > 0.45 and u < 0.8:
				var k := sin((u - 0.45) / 0.35 * PI)
				rh = rh.lerp(shl + fwd * 0.08 - up * 0.14 + rt * 0.04, k)
			rdir = fwd
		"energetico":
			var E := _drink_tp(u, chest, fwd, rt, up)
			rh = E.rh; rdir = E.rdir; racross = E.racross
			lh = E.lh
			can_t = E.can
	wnode.global_transform = can_t if key == "energetico" else Transform3D(Basis(rt, up, rt.cross(up)), rh - up * 0.03)
	hold.rh = rh
	hold.rdir = rdir
	hold.rpole = rt * 0.8 - up
	hold.lh = lh
	hold.ldir = (fwd + rt * 0.4).normalized()
	hold.lpole = -rt * 0.8 - up
	hold.racross = racross
	hold.lacross = -fwd
	hold.trigger_finger = false
	hold.rcurl = 0.7
	hold.lcurl = 0.5
	if key == "energetico":
		_drink_left(rt, up, fwd)
		hold.rpole = (rt * 0.9 - up * 0.6).normalized()
		hold.head_tilt = _drink.tilt
		hold.grip_node = wnode
		hold.grip_turn = -PI * 0.5
		_furo_show(u >= OPEN_U)
	hold.right_on = true
	hold.left_on = left
	hold.pitch = 0.0
	hold.side = rt
	hold.amount = move_toward(hold.amount, 1.0, dt * 6.0)

# ---------------- atadura ----------------
## Bandagem (como se enrola o próprio braço com uma mão só): o antebraço esquerdo fica parado, atravessado na frente
## do peito com a palma para baixo; a mão direita segura o rolo, sobe com ele pelo lado de perto e passa por cima
## (indo para longe do corpo). Passando por cima ela solta o rolo, que dá a volta sozinho por trás e por baixo
## pendurado na tira, enquanto a mão volta e espera embaixo para pegar de novo. São 3 voltas do cotovelo para o punho,
## cada uma um pouco por cima da anterior. Na 1ª pessoa a câmera abaixa olhando o braço (player.look_dn). A faixa
## aparece enrolada no antebraço, encostada nele pela grossura medida do braço de cada personagem
## (scripts/antebraco.gd), e uma tira sai dela até o rolo; no fim a ponta é apertada, a mão sai e a atadura pronta
## fica à vista até acabar o uso. Os alvos da mão direita são calculados no meio do cálculo dos braços (hold.gd:
## band_cb), em volta do antebraço esquerdo como ele ficou de verdade neste quadro.
const ANTEBRACO := preload("res://scripts/antebraco.gd")
const BAND_W := 0.058           # largura da faixa (m)
const BAND_ROLL_R := 0.026      # raio do rolo cheio (m)
const BAND_ROLL_H := 0.062      # altura do rolo (m)
const BAND_TURNS := 3           # voltas no antebraço
const BAND_PITCH := 0.034       # quanto cada volta anda para o punho (m)
const BAND_D0 := 0.15           # meio da 1ª volta: distância do punho (m)
const BAND_LH := Vector3(0.02, -0.03, 0.385)    # 1ª pessoa: punho esquerdo em relação à câmera (direita, cima, frente; m)
const BAND_LD := Vector2(0.6, 0.0)      # 1ª pessoa: antebraço esquerdo para a direita da tela, inclinado (frente, cima)
const BAND_MOD := -0.25         # ritmo da volta: < 0 = rápido por cima (a mão não fica tampando), devagar atrás e embaixo
const BAND_BACK := 0.45         # parte da meia volta solta que a mão leva para voltar para baixo do braço
const BAND_GAP := 0.012         # do braço enrolado até o rolo (m): a tira aparece entre os dois
const BAND_LAYER := 0.0013      # cada volta fica por cima da anterior (m)
const BAND_U0 := 0.13           # a mão chegou no braço: começa a enrolar
const BAND_U1 := 0.78           # acabou de enrolar: aperta a ponta
const BAND_OFF := 0.82          # ponta presa: a tira acaba e a mão sai do braço
const BAND_TH0 := -0.35         # onde a faixa começa (rad em volta do antebraço; 0 = em cima, + = indo para longe do corpo)
const BAND_REL := 0.9           # a mão solta o rolo passando por cima (rad); pega de novo meia volta depois, embaixo
const BAND_LF := [0.25, 0.3, 0.38, 0.45, 0.5]   # dedos da mão esquerda soltos, do polegar ao mindinho
var _band_mi: MeshInstance3D
var _band_im: ImmediateMesh
var _band_f := -10              # último quadro com a atadura (outro uso começa do zero)
var _band_u := 0.0
var _band_fr: Array = []        # [direita, cima, frente] da câmera (1ª pessoa) ou do corpo (3ª)
var _band_rdy := Vector3.ZERO   # punho direito antes de chegar no braço (o rolo na frente do peito)
var _band_up := Vector3.ZERO    # "em cima" do antebraço no espaço do osso (fixo no uso: a faixa não escorrega no braço)
var _band_D: Dictionary = {}    # medidas do antebraço do personagem
var _band_sl := 0.0             # manga comprida por baixo da faixa (m)
var _band_rr := BAND_ROLL_R     # raio do rolo agora (a faixa vai saindo dele)
var _band_th := BAND_TH0        # ângulo do rolo neste quadro
var _band_gap := BAND_GAP
static var _band_mat: ShaderMaterial

func _band_pose(dt: float, fpv: bool) -> void:
	var f := Engine.get_process_frames()
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	if f - _band_f > 3 or u < _band_u - 0.05:
		# começou agora: medidas do antebraço deste personagem e se a camiseta tem manga comprida
		_band_up = Vector3.ZERO
		_band_D = ANTEBRACO.DATA.get(String(player.model.get_meta("ch", "m")), ANTEBRACO.DATA["m"])
		_band_sl = _band_sleeve()
	_band_f = f
	_band_u = u
	var cr: Vector3
	var cu: Vector3
	var cf: Vector3
	var lh: Vector3
	var ld: Vector3
	var lp: Vector3
	if fpv:
		# 1ª pessoa: a câmera abaixa olhando o braço (player.look_dn) e os braços sobem até a altura do peito no
		# começo e descem no fim. O antebraço esquerdo fica atravessado no meio da tela, do cotovelo (embaixo, à
		# esquerda) até o punho (à direita), com a faixa logo à esquerda do círculo do X; o tronco gira um pouco (a mão
		# direita alcança o braço inteiro)
		var c: Transform3D = _view()
		cr = c.basis.x.normalized()
		cu = c.basis.y.normalized()
		cf = -c.basis.z.normalized()
		var low := -cu * 0.24 * (1.0 - smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.95, 1.0, u)))
		lh = _cam_pt(BAND_LH.x, BAND_LH.y, BAND_LH.z) + low
		ld = (cr + cf * BAND_LD.x + cu * BAND_LD.y).normalized()
		lp = (-cr - cu * 0.35).normalized()
		_band_rdy = _cam_pt(BAND_LH.x + 0.14, BAND_LH.y - 0.12, BAND_LH.z - 0.05) + low
		hold.twist = -0.2 * hold.amount
	else:
		var model: Node3D = player.model
		cf = Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
		cu = Vector3.UP
		cr = cf.cross(cu).normalized()
		var chest := (_bone_world("RightArm") + _bone_world("LeftArm")) * 0.5
		lh = chest + cf * 0.34 - cu * 0.2 + cr * 0.05
		ld = (cr + cf * 0.3).normalized()
		lp = (-cr * 0.7 - cu).normalized()
		_band_rdy = chest + cf * 0.28 - cu * 0.27 + cr * 0.17
	_band_fr = [cr, cu, cf]
	# antebraço esquerdo atravessado, palma para baixo, dedos soltos
	hold.lh = lh
	hold.ldir = ld
	hold.lacross = cf
	hold.lpole = lp
	hold.lcurl = 1.0
	hold.lfingers = BAND_LF
	# mão direita com o rolo: os alvos saem de _band_cb, no meio do cálculo dos braços
	hold.right_on = true
	hold.left_on = true
	hold.band = true
	hold.band_cb = _band_cb           # (o Primeiro Socorros usa o mesmo caminho com o _kit_cb)
	_band_rr = BAND_ROLL_R * lerpf(1.0, 0.82, clampf((u - BAND_U0) / (BAND_U1 - BAND_U0), 0.0, 1.0))
	hold.grip_node = wnode
	hold.grip_r = _band_rr
	hold.grip_h = BAND_ROLL_H
	hold.grip_y = BAND_ROLL_H * 0.5
	hold.rtwist = 0.5
	hold.trigger_finger = false
	hold.rcurl = 0.9               # dedos fechados no rolo (_band_cb abre quando solta)
	hold.pitch = _view_pitch() if fpv else 0.0
	hold.side = cr
	hold.amount = move_toward(hold.amount, 1.0, dt * (8.0 if fpv else 6.0))
	_roll(true)
	wmesh.position = Vector3(0, BAND_ROLL_H * 0.5, 0)
	var k := _band_rr / BAND_ROLL_R
	wmesh.scale = Vector3(k, 1.0, k)
	_aux_show("", Transform3D())

## a camiseta tem manga comprida (a faixa passa por cima dela)
func _band_sleeve() -> float:
	var cam := player.model.find_child("Camiseta", true, false) as MeshInstance3D
	if cam == null or not (cam.material_override is ShaderMaterial):
		return 0.0
	var sl = (cam.material_override as ShaderMaterial).get_shader_parameter("sleeve")
	return 0.014 if (sl != null and float(sl) > 30.0) else 0.0

## sem atadura: some a faixa e o rolo volta ao tamanho normal
func _band_off() -> void:
	if _band_mi != null and _band_mi.visible:
		_band_mi.visible = false
	if wmesh.scale != Vector3.ONE:
		wmesh.scale = Vector3.ONE

## ângulo do rolo em volta do antebraço: rápido por cima, onde a mão passaria na frente da faixa, e devagar atrás e
## embaixo, com o rolo sozinho (BAND_MOD)
static func _band_angle(u: float) -> float:
	var s := clampf((u - BAND_U0) / (BAND_U1 - BAND_U0), 0.0, 1.0)
	s = lerpf(s, smoothstep(0.0, 1.0, s), 0.35)
	var tt := s * float(BAND_TURNS)
	var k := minf(floorf(tt), float(BAND_TURNS) - 1.0)
	var x := tt - k
	return BAND_TH0 + TAU * (k + x - BAND_MOD * sin(TAU * x) / TAU)

## meio da faixa no ângulo "th" da espiral: distância do punho (m). A 1ª volta quase não anda (prende a ponta)
static func _band_d(th: float) -> float:
	var T := maxf(0.0, (th - BAND_TH0) / TAU)
	return BAND_D0 - BAND_PITCH * (T * T * 0.5 if T < 1.0 else T - 0.5)

## grossura do antebraço (unidades do esqueleto) na fatia t (0 = cotovelo, 1 = punho), na direção n (mundo)
func _band_r(t: float, n: Vector3, E1: Vector3, E2: Vector3) -> float:
	var R: Array = _band_D.r
	var nt: int = ANTEBRACO.NT
	var na: int = ANTEBRACO.NA
	var ft := clampf(t, 0.0, 1.0) * float(nt - 1)
	var i0 := mini(int(ft), nt - 2)
	var kt := ft - float(i0)
	var fa := fposmod(atan2(n.dot(E2), n.dot(E1)), TAU) / TAU * float(na)
	var j0 := int(fa) % na
	var j1 := (j0 + 1) % na
	var ka := fa - floorf(fa)
	var r0: Array = R[i0]
	var r1: Array = R[i0 + 1]
	return lerpf(lerpf(float(r0[j0]), float(r0[j1]), ka), lerpf(float(r1[j0]), float(r1[j1]), ka), kt)

## _band_r com o ângulo em volta do braço já contado (fa, em fatias): as duas bordas de um pedaço da faixa usam o mesmo
func _band_rk(t: float, fa: float) -> float:
	var R: Array = _band_D.r
	var nt: int = ANTEBRACO.NT
	var na: int = ANTEBRACO.NA
	var ft := clampf(t, 0.0, 1.0) * float(nt - 1)
	var i0 := mini(int(ft), nt - 2)
	var kt := ft - float(i0)
	var j0 := int(fa) % na
	var j1 := (j0 + 1) % na
	var ka := fa - floorf(fa)
	var r0: Array = R[i0]
	var r1: Array = R[i0 + 1]
	return lerpf(lerpf(float(r0[j0]), float(r0[j1]), ka), lerpf(float(r1[j0]), float(r1[j1]), ka), kt)

## chamado por hold.gd: 0 = o braço esquerdo já está no lugar (põe os alvos da mão direita em volta dele),
## 1 = os dois braços e o rolo no lugar (desenha a faixa)
func _band_cb(sk: Skeleton3D, stage: int) -> void:
	if _band_D.is_empty() or _band_fr.size() < 3:
		return
	var fa: int = hold._bone(sk, "LeftForeArm")
	if fa < 0:
		return
	var FA: Transform3D = sk.global_transform * sk.get_bone_global_pose(fa)
	var axl: Vector3 = _band_D.ax
	var xv: Vector3 = FA.basis * axl
	var L := xv.length()
	if L < 0.01:
		return
	var X := xv / L
	var sc := L / axl.length()
	var E1: Vector3 = (FA.basis * (_band_D.e1 as Vector3)).normalized()
	var E2: Vector3 = (FA.basis * (_band_D.e2 as Vector3)).normalized()
	if _band_up == Vector3.ZERO or _band_u < BAND_U0:
		# até a mão chegar no braço (o braço já subiu): "em cima" é o cima da câmera (ou do corpo), guardado no espaço
		# do osso; depois fica fixo no braço
		var cu0: Vector3 = _band_fr[1]
		_band_up = FA.basis.inverse() * (cu0 - X * cu0.dot(X))
	var U := FA.basis * _band_up
	U = (U - X * U.dot(X)).normalized()
	var Fw := U.cross(X)            # para longe do corpo
	if stage == 0:
		_band_hand(FA.origin, X, L, sc, E1, E2, U, Fw)
	else:
		_band_draw(FA.origin, X, L, sc, E1, E2, U, Fw)

## centro do rolo no ângulo "th" em volta do antebraço: encostado na faixa já enrolada, com a folga da tira (+ "out")
func _band_c(th: float, O: Vector3, X: Vector3, L: float, sc: float, E1: Vector3, E2: Vector3, U: Vector3, Fw: Vector3, out: float) -> Vector3:
	var n := U * cos(th) + Fw * sin(th)
	var T := maxf(0.0, (th - BAND_TH0) / TAU)
	var t := 1.0 - _band_d(th) / L
	return O + X * (L * t) + n * (_band_r(t, n, E1, E2) * sc + _band_sl + 0.002 + BAND_LAYER * (T + 1.0) + _band_gap + _band_rr + out)

## mão direita (como se enrola o próprio braço com uma mão só): segura o rolo por cima e pelo lado de perto, onde a
## câmera vê, com a palma virada para o braço; passando por cima solta o rolo do outro lado (BAND_REL), o rolo dá a
## volta sozinho por trás e por baixo pendurado na tira, e a mão volta logo por cima e desce pelo lado de perto
## (BAND_BACK) para esperar embaixo e pegar de novo. Assim o braço direito nunca sobe na frente dos olhos nem dá a
## volta no braço esquerdo
func _band_hand(O: Vector3, X: Vector3, L: float, sc: float, E1: Vector3, E2: Vector3, U: Vector3, Fw: Vector3) -> void:
	var u := _band_u
	var cr: Vector3 = _band_fr[0]
	var th := _band_angle(u)
	_band_th = th
	_band_gap = BAND_GAP * (1.0 - smoothstep(BAND_U1, BAND_U1 + 0.05, u))
	var C := _band_c(th, O, X, L, sc, E1, E2, U, Fw, 0.0)
	# solto: da soltura (BAND_REL) até meia volta depois, onde a mão pega de novo
	var ph := fposmod(th - BAND_REL, TAU)
	var free := ph < PI
	var a := th
	var Ch := C
	var curl := 0.9
	if free:
		var e := smoothstep(0.0, BAND_BACK, ph / PI)
		a = th - ph - PI * e
		Ch = _band_c(a, O, X, L, sc, E1, E2, U, Fw, 0.03 * sin(PI * e))
		curl = lerpf(0.9, 0.3, smoothstep(0.0, 0.15, ph / PI) * (1.0 - smoothstep(0.75, 1.0, ph / PI)))
		# o rolo sozinho: eixo junto do braço, girando com a volta
		var z := U * cos(th) + Fw * sin(th)
		var y := -X
		wnode.global_transform = Transform3D(Basis(y.cross(z).normalized(), y, z), C - y * BAND_ROLL_H * 0.5)
		hold.grip_node = null
	hold.rcurl = curl
	# palma virada para o braço: por cima os dedos apontam para longe; pelo lado de perto, para cima (embaixo fica
	# assim também: a mão chega por baixo)
	var psi := clampf(wrapf(a, -PI, PI), deg_to_rad(-105.0), BAND_REL)
	var along := (Fw * cos(psi) - U * sin(psi)).normalized()
	var palm := along.cross(X).normalized()
	var ip := palm.cross(along).normalized()
	var wrist: Vector3 = Ch - palm * (hold.GRIP_PALM + _band_rr) - along * hold.hand_len * hold.GRIP_AT
	# no fim (BAND_OFF) a ponta já foi apertada: a mão sai com o resto do rolo e a atadura pronta aparece
	var reach := smoothstep(0.03, BAND_U0, u) * (1.0 - smoothstep(BAND_OFF, BAND_OFF + 0.05, u))
	if reach < 0.999:
		# longe do braço: o rolo na frente do peito, dedos para a frente, palma virada para dentro
		var cu: Vector3 = _band_fr[1]
		var cf: Vector3 = _band_fr[2]
		var a0 := (cf * 0.85 - cr * 0.35 + cu * 0.1).normalized()
		var p0 := -cr * 0.8 - cu * 0.4
		p0 = (p0 - a0 * p0.dot(a0)).normalized()
		var B := Basis(p0.cross(a0), p0, a0).slerp(Basis(ip, palm, along), reach)
		ip = B.x
		palm = B.y
		along = B.z
		wrist = _band_rdy.lerp(wrist, reach)
	hold.rh = wrist
	hold.rdir = along
	hold.racross = ip
	hold.rpole = (cr * 0.7 + Vector3.DOWN).normalized()     # cotovelo direito pendurado para baixo, do lado de fora

## faixa enrolada no antebraço (do começo até onde a tira sai do braço) e a tira solta até o rolo
func _band_draw(O: Vector3, X: Vector3, L: float, sc: float, E1: Vector3, E2: Vector3, U: Vector3, Fw: Vector3) -> void:
	if _band_mi == null:
		_band_im = ImmediateMesh.new()
		_band_mi = MeshInstance3D.new()
		_band_mi.mesh = _band_im
		_band_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.get_parent().add_child(_band_mi)
		_band_mi.global_transform = Transform3D.IDENTITY
	_band_im.clear_surfaces()
	if _band_u < BAND_U0 - 0.03:
		_band_mi.visible = false
		return
	_band_mi.layers = wmesh.layers
	var th := _band_th
	# a tira sai do braço atrás do rolo, na tangente do braço até ele
	var nr := U * cos(th) + Fw * sin(th)
	var tr := 1.0 - _band_d(th) / L
	var rr := _band_r(tr, nr, E1, E2) * sc + _band_sl + 0.002
	var dl := acos(clampf(rr / (rr + _band_gap + 0.004), -1.0, 1.0))
	var the := maxf(BAND_TH0, th - dl - 0.05)
	_band_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _band_material())
	var nseg := maxi(1, int(ceil((the - BAND_TH0) / 0.15)))
	var pa0 := Vector3.ZERO
	var pb0 := Vector3.ZERO
	var n0 := Vector3.ZERO
	var s0 := 0.0
	for i in nseg + 1:
		var a := lerpf(BAND_TH0, the, float(i) / float(nseg))
		var n := U * cos(a) + Fw * sin(a)
		var d := _band_d(a)
		var lay := _band_sl + 0.002 + BAND_LAYER * (maxf(0.0, (a - BAND_TH0) / TAU) + 1.0)
		var ta := 1.0 - (d - BAND_W * 0.5) / L       # borda do lado do punho
		var tb := 1.0 - (d + BAND_W * 0.5) / L       # borda do lado do cotovelo
		var fa_n := fposmod(atan2(n.dot(E2), n.dot(E1)), TAU) / TAU * float(ANTEBRACO.NA)   # o mesmo nas duas bordas
		var pa := O + X * (L * ta) + n * (_band_rk(ta, fa_n) * sc + lay)
		var pb := O + X * (L * tb) + n * (_band_rk(tb, fa_n) * sc + lay)
		if i > 0:
			var s1 := s0 + pa.distance_to(pa0)
			_band_quad(pa0, pb0, pa, pb, n0, n, s0, s1)
			s0 = s1
		pa0 = pa
		pb0 = pb
		n0 = n
	# tira solta: das bordas da faixa no braço até o lado do rolo virado para ela (até a ponta ser presa)
	var rt: Transform3D = wnode.global_transform
	var ay := rt.basis.y.normalized()
	var rc := rt.origin + ay * BAND_ROLL_H * 0.5
	if ay.dot(X) < 0.0:
		ay = -ay
	var m := (pa0 + pb0) * 0.5 - rc
	m -= ay * m.dot(ay)
	if m.length() > 1e-4 and _band_u < BAND_OFF:
		var p := rc + m.normalized() * _band_rr
		var qa := p + ay * BAND_W * 0.5
		var qb := p - ay * BAND_W * 0.5
		var nf := (qa - pa0).cross(pb0 - pa0).normalized()
		var mid := (pa0 + pb0 + qa + qb) * 0.25
		var axp := O + X * X.dot(mid - O)
		if nf.dot(mid - axp) < 0.0:
			nf = -nf
		_band_quad(pa0, pb0, qa, qb, nf, nf, s0, s0 + pa0.distance_to(qa))
	_band_im.surface_end()
	_band_mi.visible = true

func _band_quad(a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3, n0: Vector3, n1: Vector3, s0: float, s1: float) -> void:
	var im := _band_im
	# os 2 triângulos na mesma ordem de sempre (a0 b0 a1, b0 b1 a1), sem montar listas a cada pedaço
	var u00 := Vector2(s0, 0.0)
	var u01 := Vector2(s0, 1.0)
	var u10 := Vector2(s1, 0.0)
	var u11 := Vector2(s1, 1.0)
	im.surface_set_normal(n0)
	im.surface_set_uv(u00)
	im.surface_add_vertex(a0)
	im.surface_set_normal(n0)
	im.surface_set_uv(u01)
	im.surface_add_vertex(b0)
	im.surface_set_normal(n1)
	im.surface_set_uv(u10)
	im.surface_add_vertex(a1)
	im.surface_set_normal(n0)
	im.surface_set_uv(u01)
	im.surface_add_vertex(b0)
	im.surface_set_normal(n1)
	im.surface_set_uv(u11)
	im.surface_add_vertex(b1)
	im.surface_set_normal(n1)
	im.surface_set_uv(u10)
	im.surface_add_vertex(a1)

## faixa de crepe: branca encardida, com as rugas finas atravessadas e as bordas mais escuras (dá grossura)
static func _band_material() -> ShaderMaterial:
	if _band_mat == null:
		var sh := Shader.new()
		# as camisetas chegam 1 cm para a frente na profundidade da câmera (outfit: sobre_calca; vale nas mangas também):
		# sem isso a manga tampava a faixa encostada nela
		sh.code = """shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz -= normalize(vp.xyz) * 0.014 * step(0.5, abs(PROJECTION_MATRIX[2][3]));
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	float e = min(UV.y, 1.0 - UV.y);
	float edge = mix(0.7, 1.0, smoothstep(0.0, 0.16, e));
	float crepe = 0.93 + 0.07 * sin(UV.x * 1300.0 + sin(UV.y * 9.0) * 1.6);
	ALBEDO = vec3(0.9, 0.885, 0.85) * edge * crepe;
	ROUGHNESS = 0.97;
	SPECULAR = 0.2;
}
"""
		_band_mat = ShaderMaterial.new()
		_band_mat.shader = sh
	return _band_mat

## shader da atadura pronto no carregamento (o celular compila na primeira vez que desenha): um pedacinho na frente
## da câmera por meio segundo, no mesmo formato da faixa
func _band_warm() -> void:
	if not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _band_material())
	for v in [Vector3(0, 0, 0), Vector3(0.002, 0, 0), Vector3(0, 0.002, 0)]:
		im.surface_set_normal(Vector3.BACK)
		im.surface_set_uv(Vector2(v.x, v.y))
		im.surface_add_vertex(v)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.name = "AquecerAtadura"
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, -0.6)
	cam.add_child(mi)
	get_tree().create_timer(0.5).timeout.connect(mi.queue_free)

# ---------------- galão de combustível ----------------
## galão (modelo do dono do jogo, tools/build_galao.gd): fundo na origem, comprido em Z com o bico na ponta +Z de cima,
## alças em cima
const GALAO_H := 0.459
const GALAO_L := 0.407
## abastecendo (3ª pessoa): o galão sai pendurado na mão direita do lado do corpo, sobe para a frente da barriga
## atravessado (o bico para a direita, onde fica o veículo: player.gd vira o corpo de lado para ele) e tomba para o
## lado despejando, balançando com as golfadas; a esquerda segura o fundo da ponta de trás, que sobe. No fim volta
## a ficar pendurado do lado. Dentro do veículo (abastecendo parado no banco) não aparece
func _galao_pose(dt: float) -> void:
	if player.veh != null:
		wnode.visible = false
		hold.amount = move_toward(hold.amount, 0.0, dt * 6.0)
		return
	var model: Node3D = player.model
	var chest := (_bone_world("RightArm") + _bone_world("LeftArm")) * 0.5
	var fwd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var up := Vector3.UP
	var rt := fwd.cross(up).normalized()
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var lift := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.86, 1.0, u))
	var pour := smoothstep(0.1, 0.22, u) * (1.0 - smoothstep(0.8, 0.92, u))
	var th: float = pour * (float(HOLD.tune.get("GT", 0.9)) + 0.07 * sin(u * 41.0))
	# pendurado: comprido para a frente; levantado: comprido para a direita, tombando o bico para baixo
	var b_low := Basis(-rt, up, fwd)
	var b_high := Basis(fwd, up * cos(th) + rt * sin(th), rt * cos(th) - up * sin(th))
	var b := b_low.slerp(b_high, lift)
	var low := chest + rt * 0.27 - up * 0.74 + fwd * 0.03
	var high := chest + fwd * float(HOLD.tune.get("GF", 0.32)) - up * float(HOLD.tune.get("GD", 0.36)) + rt * 0.06
	var t := Transform3D(b, low.lerp(high, lift) - b * Vector3(0, GALAO_H * 0.5, 0))
	wnode.global_transform = t
	wnode.visible = true
	# mão direita na alça: a barra em cima do furo (altura 0,397 a 0,432, meio em z -0,08, 9 cm de largura em X).
	# Pendurado: o punho em cima da barra, a mão desce pela beirada de fora e os dedos enganchados por baixo,
	# entrando no furo. Levantado: a palma deitada em cima da barra e os dedos dobrando pela beirada da frente para
	# dentro do furo. Nos dois a palma fica virada para a esquerda e para baixo: só os dedos giram de para baixo para a
	# frente (do indicador ao mindinho: pendurado para trás, levantado para o bico)
	var T: Dictionary = HOLD.tune
	var ga: float = float(T.get("GLA", 0.44))
	var gb: float = float(T.get("GHA", 0.0))
	# o lugar é o da junta do dedo médio (o punho fica uma mão para trás dela): trocando de pegada, os nós dos dedos
	# não saem da barra
	var k_low := Vector3(float(T.get("GLX", -0.075)), float(T.get("GLY", 0.412)), float(T.get("GLZ", -0.08)))
	var k_high := Vector3(float(T.get("GHX", 0.055)), float(T.get("GHY", 0.447)), float(T.get("GHZ", -0.08)))
	# trocando de pegada (subindo/descendo) a mão abre e passa por cima da barra
	var arc := sin(PI * lift)
	var rd := (b_low * Vector3(-sin(ga), -cos(ga), 0)).lerp(b_high * Vector3(cos(gb), -sin(gb), 0), lift).normalized()
	var hl := _bone_world("RightHand").distance_to(_bone_world("RightHandMiddle1"))
	if hl < 0.05 or hl > 0.16:
		hl = 0.1
	hold.rh = t * (k_low.lerp(k_high, lift) + Vector3(0, float(T.get("GAR", 0.05)) * arc, 0)) - rd * hl
	hold.rdir = rd
	hold.racross = (-b_low.z).lerp(b_high.z, lift).normalized()
	hold.rpole = (rt * 0.45 - fwd * 0.75 - up * 0.3).lerp(rt * 0.7 - up * 0.6 - fwd * 0.1, lift).normalized()
	hold.rcurl = lerpf(float(T.get("GLC", 0.45)), float(T.get("GHC", 0.8)), lift) * (1.0 - float(T.get("GOP", 0.75)) * arc)
	# dobra de cada dedo com o eixo da 1ª junta (passando de 90° a ponta não vira para trás); anelar e mindinho
	# (mais curtos, com a junta mais para trás) dobram menos para não entrar na barra; o polegar fica esticado
	hold.rfingers = [float(T.get("GTH", -0.5)), 1.0, 1.0, float(T.get("GRI", 0.85)), float(T.get("GPI", 0.6))]
	# mão esquerda: embaixo do fundo, perto da ponta de trás (palma para o galão, dedos para a frente)
	hold.lh = t * Vector3(float(T.get("GQX", -0.08)), float(T.get("GQY", -0.02)), float(T.get("GQZ", -0.15)))
	hold.ldir = b.x
	hold.lacross = b.z
	hold.lpole = (-rt * 0.7 - up * 0.6 - fwd * 0.1).normalized()
	hold.lcurl = 0.3
	hold.trigger_finger = false
	hold.right_on = true
	hold.left_on = lift > 0.2
	hold.lweight = smoothstep(0.2, 0.6, lift)
	hold.pitch = 0.0
	hold.side = rt
	hold.amount = move_toward(hold.amount, 1.0, dt * 6.0)

# ---------------- pneu do carro ----------------
## trocando o pneu (3ª pessoa, ajoelhado de frente para a roda: player.gd e a pose TireChange). O pneu (o item, o
## mesmo da roda do carro, tools/veiculos_lod.gd --pneus: deitado, eixo em Y) vem nas duas mãos de baixo para a frente
## do peito, em pé com o eixo para a roda, entra no aro e é empurrado até assentar; depois a mão esquerda segura o
## pneu por cima e a direita vai de porca em porca em volta do meio da roda, girando. No fim o pneu fica no carro
## (vehicles.fix_tire mostra o do carro) e os braços voltam para a animação
const PNEU_R := 0.42
func _pneu_pose(dt: float) -> void:
	var tj: Dictionary = player.tire_job
	if tj.is_empty() or not is_instance_valid(tj.v) or player.veh != null:
		wnode.visible = false
		hold.amount = move_toward(hold.amount, 0.0, dt * 6.0)
		return
	var car: Node3D = tj.v
	var vw: Node3D = (car._wheels as Array)[int(tj.w)]
	var model: Node3D = player.model
	var chest := (_bone_world("RightArm") + _bone_world("LeftArm")) * 0.5
	var fwd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var up := Vector3.UP
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	# a roda: meio e eixo virado para fora do carro (para quem troca)
	var c: Vector3 = vw.global_position
	var ax: Vector3 = vw.global_basis.x.normalized()
	if ax.dot(c - car.global_position) < 0.0:
		ax = -ax
	var sr := (fwd.cross(up) - ax * fwd.cross(up).dot(ax)).normalized()     # direita de quem troca, no plano da roda
	var top := (up - ax * up.dot(ax)).normalized()
	# o pneu: na frente do peito -> na boca do aro -> assentado (gira um pouco entrando)
	var hold_p := chest + fwd * 0.34 - up * 0.2
	var boca := c + ax * 0.3
	var k1 := smoothstep(0.0, 0.12, u)
	var k2 := smoothstep(0.12, 0.3, u)
	var k3 := smoothstep(0.3, 0.4, u)
	var p := (chest + fwd * 0.2 - up * 0.55).lerp(hold_p, k1).lerp(boca, k2).lerp(c, k3)
	p += ax * 0.012 * sin(u * 70.0) * (k2 - k3)               # chacoalha encaixando
	var spin := (k2 + k3) * 0.9
	var b := Basis(ax.cross(top).rotated(ax, spin), ax, top.rotated(ax, spin))
	var mesh: Mesh = wmesh.mesh
	var mc := mesh.get_aabb().get_center() if mesh else Vector3(0, 0.18, 0)
	wnode.global_transform = Transform3D(b, p - b * mc)
	wnode.visible = true
	var hl := _bone_world("RightHand").distance_to(_bone_world("RightHandMiddle1"))
	if hl < 0.05 or hl > 0.16:
		hl = 0.1
	var aperta := smoothstep(0.38, 0.46, u) * (1.0 - smoothstep(0.86, 0.94, u))
	# segurando o pneu pelos lados (dedos para cima, palmas para dentro)
	var rh_s := p + sr * (PNEU_R + 0.015) + top * 0.05 - up * hl * 0.5
	var lh_s := p - sr * (PNEU_R + 0.015) + top * 0.05 - up * hl * 0.5
	# apertando: a esquerda em cima do pneu (dedos para o carro, palma para baixo), a direita de porca em porca
	var lh_a := c + top * (PNEU_R + 0.02) + ax * 0.06 + ax * hl * 0.55
	var porca := int(clampf((u - 0.42) / 0.44, 0.0, 0.999) * 6.0)
	var giro := fmod((u - 0.42) / 0.44 * 6.0, 1.0)
	var ang := float(porca) * TAU / 6.0 + 0.4
	var np := c + ax * 0.2 + (top * cos(ang) + sr * sin(ang)) * 0.075
	var th := -0.6 + 1.2 * giro                                 # o punho gira na porca
	var rd_a := (top * cos(th) + sr * sin(th)).normalized()
	var rh_a := np + ax * 0.04 - rd_a * hl * 0.6
	hold.rh = rh_s.lerp(rh_a, aperta)
	hold.lh = lh_s.lerp(lh_a, aperta)
	hold.rdir = up.lerp(rd_a, aperta).normalized()
	hold.racross = (-ax).lerp(sr * cos(th) - top * sin(th), aperta).normalized()
	hold.ldir = up.lerp(-ax, aperta).normalized()
	hold.lacross = (-ax).lerp(-sr, aperta).normalized()
	var rt := fwd.cross(up).normalized()
	hold.rpole = (rt * 0.6 - up * 0.8).normalized()
	hold.lpole = (-rt * 0.6 - up * 0.8).normalized()
	hold.rcurl = lerpf(0.55, 0.85, aperta)
	hold.lcurl = lerpf(0.55, 0.35, aperta)
	hold.trigger_finger = false
	hold.right_on = true
	hold.left_on = true
	hold.pitch = 0.0
	hold.side = rt
	hold.amount = move_toward(hold.amount, 1.0 - smoothstep(0.94, 1.0, u), dt * 6.0)

## galão vazio depois de abastecer: cai da mão no chão (abastecendo de dentro do veículo "v", sai pelo lado do banco)
func drop_galao(v = null) -> void:
	var t := wnode.global_transform
	var shown: bool = wnode.visible and wmesh.mesh == DZModels.item("galao")
	var m: Node3D = player.model
	if v != null:
		var e: Vector3 = v.exit_of(int(player.veh_seat))
		var vb: Basis = (v as Node3D).global_transform.basis.orthonormalized()
		t = Transform3D(vb, (v as Node3D).global_transform * Vector3(e.x, 0.6, e.z))
	elif not shown:
		var f := Vector3(sin(m.rotation.y), 0, cos(m.rotation.y))
		t = Transform3D(Basis(Vector3.UP, m.rotation.y), player.global_position + Vector3(0, 0.35, 0) + f.cross(Vector3.UP) * 0.35)
	var bb := t.basis.orthonormalized()
	var at := Transform3D(bb, t.origin + bb.y * GALAO_H * 0.5)
	var lv := Vector3(player.velocity.x, 0, player.velocity.z) * 0.8 + Vector3(randf_range(-0.3, 0.3), -0.4, randf_range(-0.3, 0.3))
	var av := Vector3(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	spawn_can(at, lv, av, player, "galao")
	if net and net.has_method("can_toss"):
		net.can_toss(at, lv, av, "galao")
	refresh()

## de onde a animação de 1ª pessoa é medida: a câmera; deitado na 3ª pessoa, um olho na cabeça do personagem
## olhando para a frente dele (_eye_v): as mãos levam o item à boca do mesmo jeito
var _eye_v := false
var _eye_t := Transform3D()
func _view() -> Transform3D:
	return _eye_t if _eye_v else player.cam.global_transform

## o peito acompanha a câmera para cima/baixo (com o olho de mentira, não)
func _view_pitch() -> float:
	return 0.0 if _eye_v else clampf(player.pitch * 0.5, -0.4, 0.4)

## 1ª pessoa: tudo acontece na frente da câmera, com os braços do próprio personagem (pele e roupa dele)
## c(x, y, z): ponto no espaço da câmera (x direita, y cima, z para a frente), em metros
func _cam_pt(x: float, y: float, z: float) -> Vector3:
	var c: Transform3D = _view()
	return c.origin + c.basis.x * x + c.basis.y * y - c.basis.z * z

## mão direita: palma = rdir x racross; mão esquerda: palma = lacross x ldir (hold.gd)
var _aux: MeshInstance3D                                 # segundo objeto na mão (gaze tirada do kit, comprimido)
func _aux_show(key: String, at: Transform3D) -> void:
	if _aux == null:
		_aux = MeshInstance3D.new()
		_aux.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.get_parent().add_child(_aux)
	if key == "":
		_aux.visible = false
		return
	_aux.mesh = DZModels.item(key)
	_aux.global_transform = at
	_aux.visible = true

## atadura: só o rolo (cilindro branco) na mão direita
var _roll_mesh: CylinderMesh
func _roll(on: bool) -> void:
	if on:
		if _roll_mesh == null:
			_roll_mesh = CylinderMesh.new()
			_roll_mesh.top_radius = BAND_ROLL_R
			_roll_mesh.bottom_radius = BAND_ROLL_R
			_roll_mesh.height = BAND_ROLL_H
			_roll_mesh.radial_segments = 20
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("f1efe8")
			m.roughness = 0.95
			_roll_mesh.material = m
		if wmesh.mesh != _roll_mesh:
			wmesh.mesh = _roll_mesh
			wmesh.position = Vector3.ZERO
			_skin_nodes("", false)
	elif wmesh.mesh == _roll_mesh:
		wmesh.scale = Vector3.ONE
		refresh()

# ---------------- energético ----------------
## lata na mão direita: fundo em "b", eixo "a" (do fundo para a boca), palma virada para "pm" (da mão para a
## lata). Devolve o punho, a direção dos dedos e indicador->mindinho para hold.gd, que põe a lata na palma
## pelos ossos e fecha os dedos em volta dela.
func _can_hand(b: Vector3, a: Vector3, pm: Vector3) -> Array:
	a = a.normalized()
	pm = (pm - a * pm.dot(a)).normalized()
	var along := pm.cross(a)
	var pc: Vector3 = b + a * hold.grip_y
	return [pc - pm * (hold.GRIP_PALM + hold.grip_r) - along * hold.hand_len * hold.GRIP_AT, along, -a]

## base da lata: Y = eixo, o furo da tampa (+Z do modelo) virado para o rosto, o lacre para fora
static func _can_basis(a: Vector3, pm: Vector3) -> Basis:
	a = a.normalized()
	var x := (-pm - a * (-pm).dot(a)).normalized()
	return Basis(x, a, x.cross(a).normalized())

## furo aberto na tampa (aparece depois que puxa o lacre)
var _furo: MeshInstance3D
func _furo_show(on: bool) -> void:
	if not on:
		if _furo:
			_furo.visible = false
		return
	if _furo == null:
		_furo = LATA.furo()
		_furo.layers = wmesh.layers
		wnode.add_child(_furo)
	_furo.visible = true

## mistura de duas posições da lata [fundo, eixo, palma]
static func _can_mix(A: Array, B: Array, t: float) -> Array:
	t = smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))
	return [(A[0] as Vector3).lerp(B[0], t), (A[1] as Vector3).lerp(B[1], t).normalized(), (A[2] as Vector3).lerp(B[2], t).normalized()]

static func _can_seq(keys: Array, u: float) -> Array:
	for i in keys.size() - 1:
		if u <= float(keys[i + 1][0]):
			var a: Array = keys[i]
			var b: Array = keys[i + 1]
			return _can_mix(a[1], b[1], (u - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])))
	return keys[-1][1]

## lata virada na boca: o lábio de baixo encosta na borda; th = quanto a lata deita (rad, 0 = em pé)
func _can_at_mouth(lip: Vector3, th: float, sd: Vector3, fw: Vector3, upv: Vector3, pm: Vector3) -> Array:
	var rot := Basis(sd, th)
	var ax := rot * upv
	var top: Vector3 = lip + rot * fw * hold.grip_r
	return [top - ax * CAN_H, ax, pm]

## caminho da mão esquerda para abrir a lata: sai da animação perto do quadril (rest), sobe pela esquerda até
## em cima e atrás da lata (pre), desce até o lacre, puxa e volta pelo mesmo caminho. Devolve
## [alvo do punho, peso do braço (lon), puxão (pull), indicador no lacre (ldown)]
static func _left_path(u: float, rest: Vector3, top: Vector3, app: Vector3, upv: Vector3) -> Array:
	var lon := smoothstep(0.08, 0.115, u) * (1.0 - smoothstep(0.32, 0.355, u))
	var rise := smoothstep(0.1, 0.155, u) * (1.0 - smoothstep(0.295, 0.335, u))
	var ldown := smoothstep(0.15, 0.185, u) * (1.0 - smoothstep(0.27, 0.3, u))
	var pull := smoothstep(0.19, 0.225, u) * (1.0 - smoothstep(0.25, 0.29, u))
	var pre := top + upv * 0.1 - app * 0.16
	var at := rest.lerp(pre, rise).lerp(top + upv * 0.06 - app * 0.09, ldown)
	return [at, lon, pull, ldown]

## mão esquerda abrindo a lata (hold.gd, _left_soft): sai da animação e vem por cima da lata com a palma para
## baixo e o punho quase reto; o indicador faz o gancho no anel do lacre e os outros dedos ficam recolhidos;
## puxando, o indicador fecha e o punho levanta um pouco. sd/upv/fw: direita, cima e frente (corpo ou câmera)
const NO_FINGERS := []
func _drink_left(sd: Vector3, upv: Vector3, fw: Vector3) -> void:
	var lon: float = _drink.get("lon", 0.0)
	var pull: float = _drink.get("pull", 0.0)
	hold.lweight = lon
	hold.ldir = (sd * 0.62 + fw * 0.62 - upv * (0.3 + 0.12 * pull)).normalized()   # dedos para a frente e à direita
	hold.lbend = 0.5
	hold.lpalm = -upv
	hold.lcurl = 1.0
	hold.lfingers = [0.8, 0.45 + 0.2 * pull, 1.05, 1.15, 1.22]
	hold.lpole = (-upv * 0.7 - sd * 0.6 - fw * 0.2).normalized()
	hold.ltip_local = _drink.get("ltip", Vector3.ZERO)
	hold.ltip_on = _drink.get("ldown", 0.0)

## onde a ponta do indicador esquerdo fica no anel do lacre (espaço da lata): pull 0 encostado, 1 levantado
static func _ring(pull: float) -> Vector3:
	return Vector3(0.0, 0.164 + 0.013 * pull, -0.018 + 0.006 * pull)

## goles: 3 empurrõezinhos da lata (e da cabeça) enquanto bebe; som de cada gole
const GULPS := [0.5, 0.6, 0.7]
const OPEN_U := 0.215
var _drink := {"tilt": 0.0, "lon": 0.0, "pull": 0.0, "ltip": Vector3.ZERO}
var _drink_u := 0.0
static func _bump(u: float, at: float, w := 0.035) -> float:
	return exp(-pow((u - at) / w, 2.0))

## sons da lata conforme a animação avança (abrir, goles)
func _drink_sfx(u: float) -> void:
	if u < _drink_u - 0.2:
		_drink_u = 0.0                  # bebida nova
	if _drink_u < OPEN_U and u >= OPEN_U:
		_play(snd2, "lata_abrir", -6.0, randf_range(0.96, 1.04))
	for g in GULPS:
		if _drink_u < float(g) and u >= float(g):
			_play(snd2, "lata_gole", -16.0, randf_range(0.92, 1.06))
	_drink_u = u

## 3ª pessoa. u: 0 tira a lata do bolso, 0,09 lata na frente do peito, 0,15-0,3 a esquerda abre o lacre,
## 0,4 lata na boca, 0,4-0,8 bebe (3 goles, a lata vai deitando e a cabeça vai para trás), 0,9 abaixa
func _drink_tp(u: float, chest: Vector3, fwd: Vector3, rt: Vector3, up: Vector3) -> Dictionary:
	var pm := -rt
	var neck := _bone_world("Neck")
	var head := _bone_world("Head")
	var dk := smoothstep(0.34, 0.44, u) * (1.0 - smoothstep(0.8, 0.88, u))
	var gul := 0.0
	for g in GULPS:
		gul += _bump(u, float(g))
	var tilt := dk * (0.1 + 0.16 * smoothstep(0.44, 0.8, u) + 0.04 * gul)
	var lip0 := head + fwd * 0.112 - up * 0.045
	var lip := neck + Basis(rt, tilt) * (lip0 - neck)
	var low := [chest + fwd * 0.2 + rt * 0.17 - up * 0.52, up, pm]
	var hold_c := [chest + fwd * 0.27 + rt * 0.05 - up * 0.31, (up - fwd * 0.08).normalized(), pm]
	var m1 := _can_at_mouth(lip, deg_to_rad(68.0), rt, fwd, up, pm)
	var th := lerpf(78.0, 116.0, smoothstep(0.44, 0.8, u)) + 7.0 * gul
	var m2 := _can_at_mouth(lip, deg_to_rad(th), rt, fwd, up, pm)
	var down := [chest + fwd * 0.3 + rt * 0.1 - up * 0.33, up, pm]
	var side := [chest + fwd * 0.24 + rt * 0.19 - up * 0.4, (up + rt * 0.1).normalized(), pm]
	var C: Array
	if u < 0.42:
		C = _can_seq([[0.0, low], [0.09, hold_c], [0.3, hold_c], [0.42, m1]], u)
	elif u < 0.8:
		C = _can_mix(m1, m2, (u - 0.42) / 0.06) if u < 0.48 else m2
	else:
		C = _can_seq([[0.8, m2], [0.9, down], [1.0, side]], u)
	var H := _can_hand(C[0], C[1], C[2])
	# mão esquerda: fica com a animação; de 0,1 a 0,34 vem por cima da lata e puxa o lacre com o indicador
	var top: Vector3 = (C[0] as Vector3) + (C[1] as Vector3) * CAN_H
	var app := (rt * 0.7 + fwd * 0.55).normalized()        # a mão vem de trás e da esquerda da lata
	var L := _left_path(u, chest - rt * 0.22 + fwd * 0.1 - up * 0.46, top, app, up)
	_drink = {"tilt": tilt, "lon": L[1], "pull": L[2], "ltip": _ring(L[2]), "ldown": L[3]}
	return {"rh": H[0], "rdir": H[1], "racross": H[2], "lh": L[0],
		"can": Transform3D(_can_basis(C[1], C[2]), C[0])}

## 1ª pessoa: o mesmo, medido pela câmera (cr direita, cu cima, cf frente). Na boca a lata tampa um pedaço
## da tela e aparece o fundo subindo, como de verdade
func _drink_fp(u: float, cr: Vector3, cu: Vector3, cf: Vector3) -> Dictionary:
	var pm := -cr
	var gul := 0.0
	for g in GULPS:
		gul += _bump(u, float(g))
	var lip := _cam_pt(0.0, -0.125, 0.07)
	var low := [_cam_pt(0.17, -0.46, 0.24), cu, pm]
	var hold_c := [_cam_pt(0.07, -0.25, 0.31), (cu - cf * 0.28).normalized(), pm]
	var m1 := _can_at_mouth(lip, deg_to_rad(65.0), cr, cf, cu, pm)
	var th := lerpf(76.0, 112.0, smoothstep(0.44, 0.8, u)) + 6.0 * gul
	var m2 := _can_at_mouth(lip, deg_to_rad(th), cr, cf, cu, pm)
	var down := [_cam_pt(0.08, -0.28, 0.31), (cu - cf * 0.15).normalized(), pm]
	var side := [_cam_pt(0.16, -0.36, 0.28), (cu + cr * 0.1).normalized(), pm]
	var C: Array
	if u < 0.42:
		C = _can_seq([[0.0, low], [0.09, hold_c], [0.3, hold_c], [0.42, m1]], u)
	elif u < 0.8:
		C = _can_mix(m1, m2, (u - 0.42) / 0.06) if u < 0.48 else m2
	else:
		C = _can_seq([[0.8, m2], [0.9, down], [1.0, side]], u)
	var H := _can_hand(C[0], C[1], C[2])
	var top: Vector3 = (C[0] as Vector3) + (C[1] as Vector3) * CAN_H
	var app := (cr * 0.85 + cf * 0.3).normalized()           # na 1ª pessoa vem mais de lado (longe da câmera)
	var L := _left_path(u, _cam_pt(-0.22, -0.52, 0.3), top, app, cu * 0.6)
	return {"rh": H[0], "rdir": H[1], "racross": H[2], "lh": L[0],
		"lon": L[1], "pull": L[2], "ltip": _ring(L[2]), "ldown": L[3],
		"can": Transform3D(_can_basis(C[1], C[2]), C[0])}

## depois de beber: leva a lata um pouco para trás e joga no chão para a frente e para o lado (a lata sai da
## mão em TOSS_REL); na 1ª pessoa o mesmo, pela câmera
var _toss_v := Vector3.ZERO      # velocidade da lata quando sai da mão
func _toss_pose(dt: float) -> void:
	var s: float = clampf(player.toss_t / player.TOSS_LEN, 0.0, 1.0)
	var rel: float = player.TOSS_REL / player.TOSS_LEN
	var fpv: bool = (player.hands_fp() and player.fp > 0.05) or _eye_v
	var k0: Array
	var k1: Array
	var k2: Array
	var k3: Array
	var sd: Vector3
	var fw: Vector3
	var upv: Vector3
	if fpv:
		var c: Transform3D = _view()
		sd = c.basis.x.normalized()
		upv = c.basis.y.normalized()
		fw = -c.basis.z.normalized()
		k0 = [_cam_pt(0.16, -0.36, 0.28), (upv + sd * 0.1).normalized(), -sd]
		k1 = [_cam_pt(0.22, -0.62, 0.08), (upv - fw * 0.3).normalized(), -sd]
		k2 = [_cam_pt(0.2, -0.4, 0.4), (upv + fw * 0.8).normalized(), -sd]
		k3 = [_cam_pt(0.18, -0.26, 0.46), (upv + fw * 1.2).normalized(), -sd]
		hold.pitch = _view_pitch()
	else:
		var sh := _bone_world("RightArm")
		var chest := (sh + _bone_world("LeftArm")) * 0.5
		var model: Node3D = player.model
		fw = Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
		upv = Vector3.UP
		sd = fw.cross(upv).normalized()
		k0 = [chest + fw * 0.24 + sd * 0.19 - upv * 0.4, (upv + sd * 0.1).normalized(), -sd]
		k1 = [chest - fw * 0.14 + sd * 0.24 - upv * 0.66, (upv - fw * 0.3).normalized(), -sd]
		k2 = [chest + fw * 0.3 + sd * 0.21 - upv * 0.5, (upv + fw * 0.8).normalized(), -sd]
		k3 = [chest + fw * 0.42 + sd * 0.19 - upv * 0.32, (upv + fw * 1.2).normalized(), -sd]
		hold.pitch = 0.0
	var C := _can_seq([[0.0, k0], [rel * 0.6, k1], [rel, k2], [0.85, k3], [1.0, k3]], s)
	var H := _can_hand(C[0], C[1], C[2])
	hold.rh = H[0]
	hold.rdir = H[1]
	hold.racross = H[2]
	hold.rpole = (sd * 0.9 - upv * 0.6).normalized()
	hold.trigger_finger = false
	hold.right_on = true
	hold.left_on = false
	hold.side = sd
	# a lata sai para a frente, um pouco para o lado e para cima, girando
	var flat := Vector3(fw.x, 0, fw.z).normalized()
	var sflat := Vector3(sd.x, 0, sd.z).normalized()
	_toss_v = flat * 2.6 + sflat * 0.6 + Vector3.UP * 2.0
	if not player.tossed:
		wnode.global_transform = Transform3D(_can_basis(C[1], C[2]), C[0])
		hold.grip_node = wnode
		hold.grip_turn = -PI * 0.5
		_furo_show(true)
	else:
		hold.rcurl = lerpf(hold.rcurl, 0.2, minf(1.0, dt * 14.0))      # mão abre
	hold.amount = move_toward(hold.amount, 1.0 - smoothstep(0.8, 1.0, s), dt * 8.0)

## solta a lata vazia: voando (fim da jogada) ou caindo da mão (drop: jogada interrompida)
func toss_release(drop: bool) -> void:
	var t := wnode.global_transform
	if not (wnode.visible and _stowed and wmesh.mesh != null):
		# a lata não estava aparecendo (no veículo, no ar...): sai do lado do corpo
		var m: Node3D = player.model
		var f := Vector3(sin(m.rotation.y), 0, cos(m.rotation.y))
		t = Transform3D(Basis(), player.global_position + Vector3(0, 1.0, 0) + f * 0.3 + f.cross(Vector3.UP) * 0.25)
	var b := t.basis.orthonormalized()
	var lv: Vector3 = Vector3(player.velocity.x, 0, player.velocity.z) * 0.8
	var av := Vector3.ZERO
	if drop:
		lv += Vector3(randf_range(-0.4, 0.4), -0.5, randf_range(-0.4, 0.4))
		av = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	else:
		lv += _toss_v
		av = b.x * randf_range(-14.0, -9.0) + Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		_play(snd2, "soco_vento", -18.0, 1.3)
	var at := Transform3D(b, t.origin + b.y * LATA.H * 0.5)
	spawn_can(at, lv, av, player)
	if net and net.has_method("can_toss"):
		net.can_toss(at, lv, av)
	refresh()

## lata no chão (minha ou de outro jogador, pela rede); kind: lata, frasco ou tampa (lata_chao.gd)
func spawn_can(at: Transform3D, lv: Vector3, av: Vector3, thrower: Node3D = null, kind := "lata") -> void:
	var c: RigidBody3D = LATA.new()
	c.kind = kind
	c.main = get_tree().current_scene
	c.thrower = thrower
	get_tree().current_scene.add_child(c)
	c.global_transform = at
	c.linear_velocity = lv
	c.angular_velocity = av

# ---------------- analgésico ----------------
## frasco de vidro do remédio (modelo do dono do jogo, tools/build_remedio.gd): fundo na origem, eixo +Y e o
## rótulo na frente (+Z). A tampa de rosca é outra peça (gira, sai e cai no chão) e os comprimidos de dentro
## também (escorregam para a boca quando o frasco deita)
const REM_FRASCO = preload("res://assets/items/remedio_frasco.res")
const REM_TAMPA = preload("res://assets/items/remedio_tampa.res")
const REM_COMP = preload("res://assets/items/remedio_comprimido.res")
const REM_H := 0.0709            # do fundo até a boca (m)
const REM_CAP_Y := 0.0657        # meio da tampa (altura no frasco)
const REM_TW := [[0.125, 0.2], [0.26, 0.335]]   # os dois giros da tampa; no meio a mão solta e volta sem ela
const REM_TURN := 1.15           # quanto a mão gira em cada giro (rad)
const REM_OFF := 0.375           # a tampa sai da rosca (subiu com a mão)
const REM_DROP := 0.4            # a mão esquerda solta a tampa (cai no chão)
const REM_SHAKE := [0.535, 0.575, 0.615]   # chacoalhadas: caem comprimidos na palma
const REM_FALL := [2, 1, 1]      # quantos caem em cada uma
const REM_REL := 0.735           # o frasco sai da mão (jogado para a frente, como a lata)
const REM_EAT := 0.875           # os comprimidos entram na boca
const REM_GULP := 0.915          # engole
## cada comprimido na palma esquerda (x do mindinho ao indicador, y para fora da palma, z dedos; w = giro); a pele
## no meio da palma fica uns 11 mm acima do ponto da palma de hold.gd
const REM_SLOTS := [Vector4(0.006, 0.0125, 0.004, 0.3), Vector4(-0.005, 0.0125, 0.0, 1.2),
	Vector4(0.001, 0.0125, -0.007, 2.0), Vector4(0.0, 0.0165, -0.001, 2.7)]
## posições [x direita, y cima, z frente] a partir do peito (3ª pessoa) ou do olho (1ª pessoa); tilt = o frasco
## em pé inclina para o rosto
const REM_AT := {
	"tp": {"low": Vector3(0.17, -0.52, 0.2), "hold": Vector3(0.03, -0.27, 0.28), "cup": Vector3(-0.07, -0.32, 0.3),
		"k0": Vector3(0.19, -0.4, 0.24), "k1": Vector3(0.24, -0.66, -0.14), "k2": Vector3(0.21, -0.5, 0.3),
		"k3": Vector3(0.19, -0.32, 0.42), "tilt": -0.06},
	"fp": {"low": Vector3(0.17, -0.42, 0.24), "hold": Vector3(0.035, -0.15, 0.31), "cup": Vector3(-0.04, -0.17, 0.29),
		"k0": Vector3(0.15, -0.27, 0.29), "k1": Vector3(0.21, -0.52, 0.1), "k2": Vector3(0.19, -0.32, 0.42),
		"k3": Vector3(0.17, -0.22, 0.5), "tilt": 0.05},
}
const REM_OPEN := [0.3, 0.2, 0.2, 0.25, 0.3]       # dedos da esquerda: chegando aberta
const REM_GRIP := [0.85, 0.7, 0.75, 0.8, 0.85]     # fechada na tampa
const REM_LOOSE := [0.5, 0.35, 0.4, 0.45, 0.5]     # solta (voltando a mão sem a tampa)
const REM_CUP := [0.25, 0.16, 0.18, 0.22, 0.27]    # concha (comprimidos na palma)
var _rem := {}                    # tampa, palma esquerda, comprimidos de dentro e os da mão, som da palma
var _rem_u := -1.0                # onde a animação estava (eventos e sons); -1 = sem remédio na mão
var _rem_ms := 0                  # quando a pose do remédio rodou por último (os nós estão no lugar?)

static var _rem_mesh: Array = []
## frasco da mão: vidro e rótulo numa malha, os comprimidos de dentro em outra (escorregam quando deita)
static func _rem_parts() -> Array:
	if _rem_mesh.is_empty():
		var src: ArrayMesh = REM_FRASCO
		var body := ArrayMesh.new()
		var pile := ArrayMesh.new()
		for i in src.get_surface_count():
			var dst := pile if src.surface_get_name(i) == "comprimidos" else body
			dst.add_surface_from_arrays(src.surface_get_primitive_type(i), src.surface_get_arrays(i))
			dst.surface_set_material(dst.get_surface_count() - 1, src.surface_get_material(i))
			dst.surface_set_name(dst.get_surface_count() - 1, src.surface_get_name(i))
		_rem_mesh = [body, pile]
	return _rem_mesh

func _rem_nodes() -> Dictionary:
	if _rem.is_empty():
		var palm := Node3D.new()
		add_child(palm)
		var cap := MeshInstance3D.new()
		cap.mesh = REM_TAMPA
		wnode.add_child(cap)
		var pile := MeshInstance3D.new()
		pile.mesh = _rem_parts()[1]
		wnode.add_child(pile)
		var pills: Array = []
		for i in REM_SLOTS.size():
			var m := MeshInstance3D.new()
			m.mesh = REM_COMP
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			palm.add_child(m)
			pills.append(m)
		var ps := AudioStreamPlayer3D.new()
		ps.unit_size = 3.0
		ps.max_polyphony = 3
		palm.add_child(ps)
		_rem = {"palm": palm, "cap": cap, "pile": pile, "pills": pills, "snd": ps}
		_rem_hide()
	return _rem

## esconde tampa e comprimidos a cada quadro (a pose do remédio mostra o que precisa)
func _rem_hide() -> void:
	if _rem.is_empty():
		return
	(_rem.cap as Node3D).visible = false
	(_rem.pile as Node3D).visible = false
	for m in _rem.pills:
		(m as Node3D).visible = false

static func _at(F: Array, p: Vector3) -> Vector3:
	return (F[0] as Vector3) + (F[1] as Vector3) * p.x + (F[2] as Vector3) * p.y + (F[3] as Vector3) * p.z

## frasco deitado sobre a palma: a boca em "mouth" e o fundo para cima e para a direita; th = quanto deita para a
## esquerda (rad). A mão direita vira junto (fica por cima do frasco, a palma para baixo)
static func _rem_pour(mouth: Vector3, th: float, F: Array) -> Array:
	var R := Basis(F[3] as Vector3, -th)
	var a: Vector3 = R * (F[2] as Vector3)
	return [mouth - a * REM_H, a, R * -(F[1] as Vector3)]

## base do frasco como hold.gd põe na mão (eixo "a", palma "pm", rótulo girado "turn")
static func _rem_basis(a: Vector3, pm: Vector3, turn: float) -> Basis:
	a = a.normalized()
	var z := (-pm - a * (-pm).dot(a)).normalized().rotated(a, turn)
	return Basis(a.cross(z).normalized(), a, z)

## palma esquerda na tampa (espaço do frasco): por cima, a palma para baixo, os dedos para a direita e para a
## frente e a tampa embaixo do meio da mão; psi = giro da mão em volta do frasco, dy = quanto a mão subiu
static func _rem_lgrip(psi: float, dy: float) -> Transform3D:
	var z := Vector3(-0.92, 0.0, 0.38).normalized()
	var y := Vector3(0, -1, 0)
	return Transform3D(Basis(Vector3.UP, psi), Vector3.ZERO) * Transform3D(Basis(y.cross(z), y, z), Vector3(0, 0.0725 + dy, 0) - z * 0.012)

static func _mixf(a: Array, b: Array, t: float) -> Array:
	var o: Array = []
	for i in a.size():
		o.append(lerpf(float(a[i]), float(b[i]), clampf(t, 0.0, 1.0)))
	return o

## analgésico (3ª e 1ª pessoa: a mesma conta, medida pelo peito ou pelo olho):
##  0-0,08 a direita tira o frasco do bolso; 0,05-0,125 a esquerda vem por cima e pega a tampa;
##  2 giros (REM_TW): gira, solta e volta a mão sem a tampa, pega e gira de novo; a tampa sobe e sai (REM_OFF)
##  e cai da mão (REM_DROP); a esquerda vira a palma para cima embaixo do frasco, que deita sobre ela e chacoalha
##  3 vezes (caem comprimidos na palma); o frasco volta e é jogado para a frente (REM_REL, como a lata); a
##  esquerda leva os comprimidos à boca (REM_EAT), a cabeça vai para trás e engole (REM_GULP)
func _med_pose(dt: float, fpv: bool) -> void:
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var N := _rem_nodes()
	_rem_ms = Time.get_ticks_msec()
	_aux_show("", Transform3D())
	var F: Array
	if fpv:
		var c: Transform3D = _view()
		F = [c.origin, c.basis.x.normalized(), c.basis.y.normalized(), -c.basis.z.normalized()]
		hold.pitch = _view_pitch()
	else:
		var model: Node3D = player.model
		var f := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
		F = [(_bone_world("RightArm") + _bone_world("LeftArm")) * 0.5, f.cross(Vector3.UP).normalized(), Vector3.UP, f]
		hold.pitch = 0.0
	var sd: Vector3 = F[1]
	var upv: Vector3 = F[2]
	var fw: Vector3 = F[3]
	var A: Dictionary = REM_AT["fp" if fpv else "tp"]
	# ---- tampa: giros (psi = mão, theta = tampa), a mão solta no meio (loose) e a tampa sobe e sai (lift)
	var t0a: float = REM_TW[0][0]
	var t0b: float = REM_TW[0][1]
	var t1a: float = REM_TW[1][0]
	var t1b: float = REM_TW[1][1]
	var s0 := smoothstep(t0a, t0b, u)
	var s1 := smoothstep(t1a, t1b, u)
	var back := smoothstep(t0b + 0.012, t1a - 0.008, u)
	var psi := REM_TURN * (s0 - back + s1)
	var theta := REM_TURN * (s0 + s1)
	var loose := smoothstep(t0b, t0b + 0.012, u) - smoothstep(t1a - 0.014, t1a, u)
	var lift := smoothstep(t1b, REM_OFF, u)
	var rise := 0.0034 * theta / TAU + 0.016 * lift                 # a rosca sobe a tampa um pouquinho
	# a direita gira o frasco um pouco ao contrário em cada giro (as duas mãos fazem força)
	var beta := -0.12 * ((s0 - smoothstep(t0b, t0b + 0.04, u)) + (s1 - smoothstep(t1b, t1b + 0.04, u)))
	# ---- frasco na mão direita [fundo, eixo, palma]
	var pm := -sd
	var low := [_at(F, A.low), upv, pm]
	var hold_c := [_at(F, A.hold), (upv + fw * float(A.tilt)).normalized(), pm]
	var cup: Vector3 = _at(F, A.cup)
	var tilt1 := _rem_pour(cup + upv * 0.1 + sd * 0.05, deg_to_rad(55.0), F)
	var pour := _rem_pour(cup + upv * 0.05 + sd * 0.012, deg_to_rad(118.0), F)
	var k0 := [_at(F, A.k0), (upv + sd * 0.1).normalized(), pm]
	var k1 := [_at(F, A.k1), (upv - fw * 0.3).normalized(), pm]
	var k2 := [_at(F, A.k2), (upv + fw * 0.8).normalized(), pm]
	var k3 := [_at(F, A.k3), (upv + fw * 1.2).normalized(), pm]
	var C: Array
	if u < 0.4:
		C = _can_seq([[0.0, low], [0.08, hold_c]], u)
	elif u < 0.64:
		C = _can_seq([[0.4, hold_c], [0.46, tilt1], [0.52, pour]], u)
	else:
		C = _can_seq([[0.64, pour], [0.69, k0], [0.715, k1], [REM_REL, k2], [0.765, k3]], u)
	C = C.duplicate()
	var jk := 0.0                                                   # chacoalhadas (trancos para a boca)
	for s in REM_SHAKE:
		jk += _bump(u, float(s), 0.007)
	C[0] = (C[0] as Vector3) + (C[1] as Vector3) * 0.014 * jk - upv * 0.008 * (smoothstep(t1b, 0.36, u) - smoothstep(REM_OFF, 0.41, u))
	hold.grip_r = 0.0228
	hold.grip_h = REM_H
	hold.grip_y = 0.026
	hold.grip_turn = PI * 0.5 + beta
	var H := _can_hand(C[0], C[1], C[2])
	hold.rh = H[0]
	hold.rdir = H[1]
	hold.racross = H[2]
	hold.rpole = (sd * 0.9 - upv * 0.6).normalized()
	hold.trigger_finger = false
	hold.right_on = true
	var thrown := u >= REM_REL
	if thrown:
		hold.rcurl = lerpf(hold.rcurl, 0.25, minf(1.0, dt * 14.0))   # mão abre
		hold.rweight = 1.0 - smoothstep(0.77, 0.85, u)
		wnode.visible = false
	else:
		hold.grip_node = wnode
		hold.rcurl = 0.8
		wnode.global_transform = Transform3D(_rem_basis(C[1], C[2], hold.grip_turn), C[0])
	# ---- mão esquerda: [meio da palma, dedos, palma] fora da tampa; na tampa vai pela pegada (lgrip)
	var BT := Transform3D(_rem_basis(C[1], C[2], hold.grip_turn), C[0])     # onde o frasco vai ficar
	var LG := _rem_lgrip(psi, rise + 0.004 * loose)
	var gw: Transform3D = BT * LG
	var gon := smoothstep(0.085, 0.125, u) * (1.0 - smoothstep(REM_OFF, REM_OFF + 0.014, u))
	var pre := [gw.origin + upv * 0.05 - sd * 0.04 - fw * 0.01, gw.basis.z, gw.basis.y]
	var on_cap := [gw.origin, gw.basis.z, gw.basis.y]
	var capw: Vector3 = BT * Vector3(0, REM_CAP_Y + rise, 0)
	var aside := [capw - sd * 0.07 + upv * 0.03, gw.basis.z, -upv]
	var cupk := [cup, (fw * 0.85 + sd * 0.45).normalized(), upv]
	var turnk := [(aside[0] as Vector3).lerp(cup, 0.5) - sd * 0.02, (fw * 0.8 + sd * 0.3 + upv * 0.2).normalized(), sd]
	var tilt := 0.0
	var ma: Array
	var mb: Array
	if fpv and not _eye_v:            # olho de mentira (deitado): a boca de verdade
		ma = [_at(F, Vector3(-0.01, -0.1, 0.2)), (fw * 0.6 + upv * 0.5 + sd * 0.3).normalized(), (upv * 0.6 - fw * 0.8).normalized()]
		mb = [_at(F, Vector3(0.0, -0.21, 0.09)), (fw * 0.4 + upv * 0.8 + sd * 0.3).normalized(), (-fw * 0.9 + upv * 0.3).normalized()]
	else:
		# boca: a cabeça vai para trás na hora de pôr os comprimidos e engolir
		tilt = 0.3 * smoothstep(0.84, REM_EAT, u) * (1.0 - smoothstep(0.935, 0.98, u)) + 0.06 * _bump(u, REM_GULP, 0.012)
		var neck := _bone_world("Neck")
		var lip := neck + Basis(sd, tilt) * (_bone_world("Head") + fw * 0.11 - upv * 0.05 - neck)
		ma = [lip + fw * 0.08 - upv * 0.05, (fw * 0.7 + upv * 0.55 + sd * 0.3).normalized(), (upv * 0.85 - fw * 0.5).normalized()]
		mb = [lip + fw * 0.045 - upv * 0.01, (upv * 0.85 + fw * 0.35 + sd * 0.3).normalized(), (-fw * 0.85 + upv * 0.45).normalized()]
	hold.head_tilt = tilt
	var L: Array
	if u < REM_OFF:
		L = pre
	else:
		L = _can_seq([[REM_OFF, on_cap], [0.395, aside], [0.425, turnk], [0.46, cupk], [0.79, cupk], [0.845, ma], [REM_EAT, mb]], u)
	var Ld: Vector3 = (L[1] as Vector3).normalized()
	var Lm: Vector3 = L[2]
	Lm = (Lm - Ld * Lm.dot(Ld)).normalized()
	hold.lh = (L[0] as Vector3) - Ld * hold.hand_len * hold.GRIP_AT - Lm * hold.GRIP_PALM
	hold.ldir = Ld
	hold.lpalm = Lm
	hold.lbend = lerpf(0.65, 1.0, smoothstep(0.4, 0.46, u))           # palma para cima: o punho dobra mais
	hold.lcurl = 1.0
	hold.lpole = (-upv * 0.7 - sd * 0.6 - fw * 0.2).normalized()
	hold.lweight = smoothstep(0.035, 0.1, u) * (1.0 - smoothstep(0.9, 0.97, u))
	hold.lgrip_local = LG
	hold.lgrip_on = gon
	hold.lpalm_node = N.palm
	hold.ltip_on = 0.0
	var fg: Array
	if u < REM_OFF:
		fg = _mixf(_mixf(REM_OPEN, REM_GRIP, smoothstep(0.1, 0.125, u)), REM_LOOSE, loose)
	elif u < 0.46:
		fg = _mixf(REM_GRIP, REM_OPEN, smoothstep(REM_DROP - 0.006, REM_DROP + 0.01, u))
		fg = _mixf(fg, REM_CUP, smoothstep(0.425, 0.46, u))
	else:
		fg = REM_CUP
	hold.lfingers = fg
	hold.left_on = true
	hold.side = sd
	hold.amount = move_toward(hold.amount, 1.0, dt * 6.0)
	# ---- tampa: na rosca (gira e sobe com o frasco) e depois na palma, até cair
	var cap: MeshInstance3D = N.cap
	if u < REM_OFF:
		if cap.get_parent() != wnode:
			cap.reparent(wnode, false)
		cap.transform = Transform3D(Basis(Vector3.UP, theta), Vector3(0, rise, 0))
		cap.visible = not thrown
	elif u < REM_DROP:
		if cap.get_parent() != N.palm:
			cap.reparent(N.palm, true)          # fica onde estava em relação à palma
		cap.visible = true
	# ---- comprimidos de dentro: com a boca para baixo escorregam até o ombro do frasco (e pulam nos trancos)
	var pile: MeshInstance3D = N.pile
	var down := 1.0 - smoothstep(-0.45, 0.15, (C[1] as Vector3).dot(Vector3.UP))
	pile.position = Vector3(0, (0.023 + 0.003 * jk) * down, 0)
	pile.visible = not thrown
	pile.layers = wmesh.layers
	cap.layers = wmesh.layers
	# ---- comprimidos que caem na palma: saem da boca do frasco (onde estava no último quadro) e assentam
	var mouthw: Vector3 = wnode.global_transform * Vector3(0, REM_H - 0.004, 0)
	var pinv: Transform3D = (N.palm as Node3D).global_transform.affine_inverse()
	var k := 0
	for si in REM_SHAKE.size():
		for j in int(REM_FALL[si]):
			var m: MeshInstance3D = N.pills[k]
			var sl: Vector4 = REM_SLOTS[k]
			var ts: float = float(REM_SHAKE[si]) + 0.004 + j * 0.006
			k += 1
			if u < ts or u >= REM_EAT:
				continue
			m.visible = true
			m.layers = wmesh.layers
			var slot := Transform3D(Basis(Vector3.UP, sl.w), Vector3(sl.x, sl.y, sl.z))
			var f := clampf((u - ts) / 0.016, 0.0, 1.0)
			if f < 1.0 and not thrown:
				var spin := Basis.from_euler(Vector3(2.2, 1.3, 0.7) * (1.0 - f) + Vector3(0, sl.w, 0))
				m.transform = Transform3D(spin.slerp(slot.basis, f), (pinv * mouthw).lerp(slot.origin, f * f))
			else:
				m.transform = Transform3D(slot.basis, slot.origin + Vector3(0, 0.0012 * _bump(u, ts + 0.02, 0.004), 0))

## eventos do analgésico conforme a animação anda (roda até deitado, sem a pose): sons, a tampa caindo, o
## frasco jogado. Interrompido no meio (dano, pulo, tiro...), o frasco aberto e a tampa caem da mão
func _med_tick() -> void:
	if player.using != "analgesico":
		if _rem_u >= 0.0:
			if _rem_u >= REM_OFF and _rem_u < REM_DROP:
				_rem_drop("tampa", true)
			if _rem_u >= REM_OFF and _rem_u < REM_REL:
				_rem_drop("frasco", true)
			_rem_u = -1.0
		return
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var u0 := _rem_u
	if u0 < 0.0 or u < u0 - 0.2:
		u0 = 0.0                        # começou agora
		_rem_u = 0.0
	var ps: AudioStreamPlayer3D = _rem_nodes().snd
	for tw in REM_TW:
		if u0 < float(tw[0]) and u >= float(tw[0]):
			_play(snd2, "remedio_tampa", -9.0, randf_range(0.95, 1.05))
	if u0 < REM_OFF - 0.012 and u >= REM_OFF - 0.012:
		_play(snd2, "remedio_destampa", -8.0, randf_range(0.96, 1.04))
	if u0 < REM_DROP and u >= REM_DROP:
		_rem_drop("tampa", false)
	for s in REM_SHAKE:
		if u0 < float(s) - 0.004 and u >= float(s) - 0.004:
			_play(snd2, "remedio_chacoalhar", -7.0, randf_range(0.94, 1.06))
		if u0 < float(s) + 0.02 and u >= float(s) + 0.02:
			_play(ps, "remedio_palma", -10.0, randf_range(0.92, 1.08))
	if u0 < REM_REL and u >= REM_REL:
		_rem_drop("frasco", false)
	if u0 < REM_GULP and u >= REM_GULP:
		_play(snd2, "lata_gole", -16.0, randf_range(0.92, 1.06))
	_rem_u = u

## a tampa ou o frasco aberto saem da mão para o chão (a física faz o resto; os outros jogadores também veem).
## drop = caiu da mão (interrompido); senão foi jogado (o frasco para a frente, a tampa para o lado)
func _rem_drop(kind: String, drop: bool) -> void:
	var N := _rem_nodes()
	var m: Node3D = player.model
	var f := Vector3(sin(m.rotation.y), 0, cos(m.rotation.y))
	var sdv := f.cross(Vector3.UP).normalized()
	var t: Transform3D
	if Time.get_ticks_msec() - _rem_ms < 200 and m.visible:
		t = (N.cap as Node3D).global_transform if kind == "tampa" else wnode.global_transform
		t.origin = t * Vector3(0, REM_CAP_Y if kind == "tampa" else REM_H * 0.5, 0)
	else:
		# a mão não estava aparecendo (deitado, no veículo...): sai do lado do corpo
		t = Transform3D(Basis(), player.global_position + Vector3(0, 1.0, 0) + f * 0.3 + sdv * (0.25 if kind == "frasco" else -0.15))
	var b := t.basis.orthonormalized()
	var lv: Vector3 = Vector3(player.velocity.x, 0, player.velocity.z) * 0.8
	var av := Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	if drop:
		lv += Vector3(randf_range(-0.4, 0.4), -0.5, randf_range(-0.4, 0.4))
	elif kind == "tampa":
		lv += -sdv * 0.5 + f * 0.2 + Vector3.UP * 0.3
	else:
		lv += f * 2.6 + sdv * 0.6 + Vector3.UP * 2.0
		av = b.x * randf_range(-14.0, -9.0) + Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		_play(snd2, "soco_vento", -18.0, 1.4)
	var at := Transform3D(b, t.origin)
	spawn_can(at, lv, av, player, kind)
	if net and net.has_method("can_toss"):
		net.can_toss(at, lv, av, kind)
	if kind == "frasco" and not drop:
		wnode.visible = false

# ---------------- adrenalina ----------------
## caneta auto-injetora aplicada caído, em 3ª pessoa (adren_anim.gd faz a conta das mãos; os outros jogadores veem
## a mesma coisa pela rede, match_net.gd)
const ADR = preload("res://scripts/adren_anim.gd")
var _adr := {}                    # caneta, tampa, protetor e a palma esquerda
var _adr_u := -1.0                # onde a animação estava (eventos e sons); -1 = sem adrenalina na mão
var _adr_ms := 0                  # quando a pose rodou por último (os nós estão no lugar?)
var _heart: AudioStreamPlayer     # o coração disparando (só quem aplicou ouve)

func _adr_nodes() -> Dictionary:
	if _adr.is_empty():
		_adr = ADR.make(player.model)
	return _adr

func _adren_pose(dt: float) -> void:
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	wnode.visible = false
	_aux_show("", Transform3D())
	ADR.pose(hold, skel, player.model, _adr_nodes(), u, dt, 0.0)
	_adr_ms = Time.get_ticks_msec()

## eventos da adrenalina conforme a animação anda: estalo da tampa, a tampa jogada, o clique da mola, o coração e a
## caneta usada jogada. Interrompido (cancelou, o parceiro reanimou antes, morreu): a tampa que estava na mão cai
## e a caneta volta para o bolso (não foi gasta)
func _adren_tick() -> void:
	if not (player.downed and player.using == "adrenalina" and not player.dead):
		if _adr_u >= 0.0:
			if _adr_u >= ADR.T_POP and _adr_u < ADR.T_DROP:
				_adren_drop("tampa_caneta", true)
			_adr_u = -1.0
			ADR.stow(_adr)
			if _heart and _heart.playing and player.using != "":
				_heart.stop()
		return
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var u0 := _adr_u
	if u0 < 0.0 or u < u0 - 0.2:
		u0 = 0.0                        # começou agora
		_adr_u = 0.0
	var N := _adr_nodes()
	var ps: AudioStreamPlayer3D = N.snd
	if u0 < ADR.T_POP - 0.004 and u >= ADR.T_POP - 0.004:
		_play(ps, "adren_tampa", -6.0, randf_range(0.96, 1.04))
	if u0 < ADR.T_DROP and u >= ADR.T_DROP:
		_adren_drop("tampa_caneta", false)
	if u0 < ADR.T_HIT and u >= ADR.T_HIT:
		_play(snd2, "adren_clique", -3.0, randf_range(0.97, 1.03))
	if u0 < ADR.T_BEAT and u >= ADR.T_BEAT:
		if _heart == null:
			_heart = AudioStreamPlayer.new()
			add_child(_heart)
		_heart.stream = _snd("adren_coracao")
		_heart.volume_db = -4.0
		_heart.play()
	if u0 < ADR.T_OUT and u >= ADR.T_OUT:
		_play(ps, "adren_tampa", -16.0, 1.6)          # o protetor da agulha travando
	if u0 < ADR.T_REL and u >= ADR.T_REL:
		_adren_drop("caneta", false)
	_adr_u = u

## a tampa laranja ou a caneta usada saem da mão para o chão (a física faz o resto; os outros jogadores também
## veem). drop = caiu da mão (interrompido); senão foi jogada (a tampa para a esquerda, a caneta para a direita)
func _adren_drop(kind: String, drop: bool) -> void:
	var N := _adr_nodes()
	var m: Node3D = player.model
	var f := Vector3(sin(m.rotation.y), 0, cos(m.rotation.y))
	var sdv := f.cross(Vector3.UP).normalized()
	var at: Transform3D
	if Time.get_ticks_msec() - _adr_ms < 200 and m.visible:
		at = ADR.cap_at(N) if kind == "tampa_caneta" else ADR.pen_at(N)
	else:
		# a mão não estava aparecendo: sai do lado do corpo
		at = Transform3D(Basis(), player.global_position + Vector3(0, 0.6, 0) + f * 0.3 + sdv * (0.3 if kind == "caneta" else -0.2))
	var lv: Vector3 = Vector3(player.velocity.x, 0, player.velocity.z) * 0.8
	var av := Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
	if drop:
		lv += Vector3(randf_range(-0.3, 0.3), -0.4, randf_range(-0.3, 0.3))
	elif kind == "tampa_caneta":
		lv += -sdv * 1.3 + Vector3.UP * 0.7 + f * 0.3
		av += at.basis.x * randf_range(8.0, 14.0)
	else:
		lv += sdv * 1.7 + f * 1.1 + Vector3.UP * 1.5
		av = at.basis.z * randf_range(-14.0, -9.0) + Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		_play(snd2, "soco_vento", -18.0, 1.5)
	spawn_can(at, lv, av, player, kind)
	if net and net.has_method("can_toss"):
		net.can_toss(at, lv, av, kind)
	if kind == "tampa_caneta":
		(N.cap as Node3D).visible = false
	else:
		(N.pen as Node3D).visible = false

# ---------------- primeiro socorros ----------------
## a bolsa do Primeiro Socorros usada em pé ou agachado, em 3ª pessoa (kit_anim.gd faz a conta das mãos): a esquerda
## traz a bolsa pela alça, a direita abre o zíper, tira a gaze, aperta no antebraço esquerdo e fecha o zíper. Os outros
## jogadores veem a mesma coisa pela rede (match_net.gd, "sk")
const KIT = preload("res://scripts/kit_anim.gd")
var _kit := {}                    # bolsa, puxador, abertura, gaze, palma esquerda e o som
var _kit_u := -1.0                # onde a animação estava (sons do zíper); -1 = sem a bolsa na mão
var _kit_f := -10                 # último quadro com a pose da bolsa

func _kit_nodes() -> Dictionary:
	if _kit.is_empty():
		_kit = KIT.make(player.model)
	return _kit

func _kit_pose(dt: float) -> void:
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var f := Engine.get_process_frames()
	if f - _kit_f > 3:
		_band_sl = _band_sleeve()       # começou agora: manga comprida embaixo da gaze
	_kit_f = f
	wnode.visible = false
	_aux_show("", Transform3D())
	KIT.pose(hold, skel, player.model, _kit_nodes(), u, dt, _band_sl, String(player.model.get_meta("ch", "m")))
	hold.band = true                  # braço esquerdo primeiro; a direita sai da bolsa e do antebraço (_kit_cb)
	hold.band_cb = _kit_cb

func _kit_cb(sk: Skeleton3D, stage: int) -> void:
	KIT.cb(hold, sk, _kit, stage)

## sons do zíper (abrindo e fechando) conforme o uso anda; sem a pose da bolsa neste quadro (acabou, cancelou,
## entrou no veículo) ela some
func _kit_tick() -> void:
	var on: bool = player.using == "socorros" and not player.dead
	var posed: bool = Engine.get_process_frames() - _kit_f <= 2
	if (not on or not posed) and not _kit.is_empty() and float(_kit.u) >= 0.0:
		KIT.stow(_kit)
	if not on:
		_kit_u = -1.0
		return
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var u0 := _kit_u
	if u0 < 0.0 or u < u0 - 0.2:
		u0 = 0.0                        # começou agora
	_kit_u = u
	var ps: AudioStreamPlayer3D = _kit.snd if posed and not _kit.is_empty() else snd2
	if u0 < KIT.T_Z0 and u >= KIT.T_Z0:
		_play(ps, "ziper", -4.0, 1.2)
	elif u0 < KIT.T_C0 and u >= KIT.T_C0:
		_play(ps, "ziper", -4.0, 1.3)

func _heal_pose_fp(dt: float) -> void:
	var key: String = player.using
	var c: Transform3D = _view()
	var cr := c.basis.x.normalized()
	var cu := c.basis.y.normalized()
	var cf := -c.basis.z.normalized()
	var face := Basis(cr, cu, -cf)                        # item de frente para a câmera
	var u: float = clampf(player.use_t / maxf(0.01, player.use_len), 0.0, 1.0)
	var lift := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.93, 1.0, u))   # sobe para a frente dos olhos e desce no fim
	var low := -cu * 0.22 * (1.0 - lift)
	var lh := _cam_pt(-0.12, -0.2, 0.28)
	var rh := _cam_pt(0.12, -0.2, 0.26)
	var rdir := cf
	var racross := -cu
	var ldir := cf
	var lacross := -cu
	var left := true
	var ipos := Vector3.ZERO
	var ibas := face
	var rcurl := 0.8
	var lcurl := 0.8
	var aux := ""
	var aux_t := Transform3D()
	var roll := false
	match key:
		"socorros", "kit_medico":
			# as duas mãos seguram a bolsa pelos lados; depois a esquerda abaixa a bolsa e a direita tira a gaze e aplica
			var big := 0.27 if key == "socorros" else 0.34 * 0.65
			var half := big * 0.5
			var ctr := _cam_pt(0.0, -0.09, 0.31) if key == "socorros" else _cam_pt(0.0, -0.1, 0.33)
			var inj := smoothstep(0.35, 0.47, u) * (1.0 - smoothstep(0.8, 0.9, u))
			ctr = ctr.lerp(_cam_pt(-0.1, -0.26, 0.32), inj)
			ipos = ctr - cu * 0.075
			ibas = face.rotated(cu, 0.25 * inj)
			if key == "kit_medico":
				ibas = ibas.scaled(Vector3.ONE * 0.65)
				ipos = ctr - cu * 0.052
			lh = ctr - cr * (half + 0.015) - cf * 0.06
			rh = ctr + cr * (half + 0.015) - cf * 0.06
			rdir = (cf + cu * 0.15).normalized()
			ldir = (cf + cu * 0.15).normalized()
			if inj > 0.0:
				# gaze na mão direita, apertada no ombro/peito com toques
				var tap := sin(clampf((u - 0.47) / 0.33, 0.0, 1.0) * PI * 4.0) * 0.02
				var press := _cam_pt(0.07, -0.15 + tap, 0.2)
				rh = rh.lerp(press, inj)
				rdir = rdir.lerp(cu, inj).normalized()
				racross = racross.lerp(-cr, inj).normalized()
				rcurl = lerpf(0.8, 0.5, inj)
				if inj > 0.5:
					aux = "bandagem"
					aux_t = Transform3D(Basis(cr, cf, -cu).scaled(Vector3.ONE * 0.8), rh + cu * 0.07 + cf * 0.03)
		"energetico":
			# na 1ª pessoa tudo é medido pela câmera; a lata sobe sem o "low" das outras curas
			var E := _drink_fp(u, cr, cu, cf)
			rh = E.rh - low; rdir = E.rdir; racross = E.racross
			lh = E.lh - low
			ipos = E.can.origin - low
			ibas = E.can.basis
			_drink = E
	ipos += low
	lh += low
	rh += low
	wnode.global_transform = Transform3D(ibas, ipos)
	_roll(roll)
	_aux_show(aux, Transform3D(aux_t.basis, aux_t.origin + low) if aux != "" else aux_t)
	hold.rh = rh
	hold.rdir = rdir
	hold.rpole = (cr * 0.7 - cu).normalized()
	hold.lh = lh
	hold.ldir = ldir
	hold.lpole = (-cr * 0.7 - cu).normalized()
	hold.racross = racross
	hold.lacross = lacross
	hold.trigger_finger = false
	hold.rcurl = rcurl
	hold.lcurl = lcurl
	hold.right_on = true
	hold.left_on = left
	hold.pitch = _view_pitch()
	hold.side = cr
	hold.amount = move_toward(hold.amount, 1.0, dt * 8.0)
	if key == "energetico":
		hold.grip_node = wnode
		hold.grip_turn = -PI * 0.5
		_furo_show(u >= OPEN_U)
		_drink_left(cr, cu, cf)
		hold.rpole = (cr * 0.9 - cu * 0.6).normalized()

## pager: a mão direita segura o aparelho pela lateral direita — os dedos nas costas dele e o polegar na lateral, fora
## da tela e dos botões. A pegada é no espaço do aparelho (vai junto quando ele sobe); a animação deixa os dedos
## dobrados, então eles abrem um pouco para deitar nas costas, e a caixa do aparelho (hold.rbox) não deixa nenhum dedo
## atravessar a tela, qualquer que seja a mão ou a animação
const PG_BOX_C := Vector3(0.0, -0.095, 0.0)        # centro do corpo do aparelho (modelo do pager: frente = +X, esquerda = +Z)
const PG_BOX_H := Vector3(0.12, 0.395, 0.33)       # meia medida do corpo (sem a antena)
const PG_WRIST := Vector3(-0.3, -0.5, -0.73)       # punho (modelo)
const PG_DIR := Vector3(-0.1, 0.55, 0.8)           # do punho para os dedos (modelo)
const PG_ACROSS := Vector3(0.0, -0.8, 0.55)        # do indicador para o mindinho (modelo)
const PG_POLE := Vector3(0.0, -1.0, -0.6)          # para onde o cotovelo aponta (modelo)
const PG_FINGERS := [0.0, -0.2, -0.25, -0.33, -0.42]   # [polegar, indicador, médio, anelar, mindinho]: negativo abre
func _pager_pose(dt: float) -> void:
	var pg: Node3D = player.pager_node
	var m: Node3D = pg.get("model")
	if m == null:
		return
	var M: Transform3D = m.global_transform
	var B := M.basis.orthonormalized()
	hold.rh = M * PG_WRIST
	hold.rdir = (B * PG_DIR).normalized()
	hold.racross = (B * PG_ACROSS).normalized()
	hold.rpole = (B * PG_POLE).normalized()
	hold.rcurl = 1.0
	hold.rfingers = PG_FINGERS
	var sc := M.basis.get_scale()
	hold.rbox_on = true
	hold.rbox_t = Transform3D(B, M * PG_BOX_C)
	hold.rbox_h = PG_BOX_H * sc
	hold.rbox_in = Vector2(PG_BOX_H.y * sc.y, float(pg.LCD_SZ.x) * 0.5 * sc.z)
	hold.trigger_finger = false
	hold.right_on = true
	hold.left_on = false
	hold.pitch = clampf(player.pitch * 0.5, -0.4, 0.4)
	hold.side = player.cam.global_transform.basis.x.normalized()
	hold.amount = move_toward(hold.amount, 1.0, dt * 8.0)

# ---------------- granadas ----------------
var _aiming_throw := false
var _cock := 0.0
func _throw_vel() -> Vector3:
	var ct: Transform3D = player.cam.global_transform
	var f := -ct.basis.z
	return (f + Vector3.UP * 0.32).normalized() * 17.0

## de onde a granada sai: da mão; no veículo (porta aberta do helicóptero), do ponto do banco por fora da fuselagem
func _throw_from() -> Vector3:
	if player.veh != null and player.veh_nade_ok():
		return player.veh_muzzle(-player.cam.global_transform.basis.z)
	return wnode.global_position

func _throw_tick(dt: float, armed: bool) -> void:
	var lighting: bool = throw_key == "molotov" and cook_t >= 0.0 and _lit_t < LIGHT_T
	_cock = move_toward(_cock, 1.0 if (_aiming_throw and armed and not lighting) else 0.0, dt * 5.0)
	if cook_t >= 0.0:
		cook_t += dt
		if throw_key == "molotov":
			_lit_t += dt
			if _lit_t > 0.12 and _lit_t < LIGHT_T and not is_instance_valid(_lighter):
				_lighter = FIRE.flame(wnode, Vector3(-0.05, 0.21, 0.02), 0.18)
			if _lit_t >= LIGHT_T and not is_instance_valid(_hand_fire):
				_hand_fire = FIRE.flame(wnode, Vector3(0, 0.27, 0), 0.8)
				if is_instance_valid(_lighter):
					_lighter.queue_free()
		if cook_t >= NADE.FUSE:
			# segurou os 10 s: estoura na mão
			_aiming_throw = false
			arc.visible = false
			arc_mark.visible = false
			_throw(1)
			return
	if not armed:
		arc.visible = false
		arc_mark.visible = false
		if cook_t >= 0.0 and (player.dead or player.downed or (player.veh != null and not player.veh_nade_ok()) or player.air != DZPlayer.Air.NONE):
			_aiming_throw = false
			_throw(2)
		return
	if _pend_throw:
		if _lit_t >= LIGHT_T:
			_pend_throw = false
			_throw()
		return
	if trigger and draw_t <= 0.0:
		if cook_t < 0.0:
			# apertou: puxa o pino (molotov: acende o pano com o isqueiro); daqui são 10 s
			cook_t = 0.0
			_lit_t = 0.0
			if throw_key == "molotov":
				_play(snd2, "isqueiro.wav", -4.0)
			else:
				_play(snd2, "pino", -6.0)
		_aiming_throw = true
		_draw_arc()
	elif _aiming_throw and not trigger:
		_aiming_throw = false
		arc.visible = false
		arc_mark.visible = false
		if throw_key == "molotov" and _lit_t < LIGHT_T:
			_pend_throw = true
			return
		_throw()

## curva do arremesso: uma fita virada para a câmera (bem visível) até onde a granada bate primeiro
func _draw_arc() -> void:
	var im: ImmediateMesh = arc.mesh
	im.clear_surfaces()
	var p: Vector3 = _throw_from()
	var v: Vector3 = _throw_vel() + player.veh_vel()
	var g := Vector3(0, -9.8, 0)
	var space := get_world_3d().direct_space_state
	var pts := PackedVector3Array([p])
	var end := p
	var hitn := Vector3.UP
	var q := PhysicsRayQueryParameters3D.new()     # um pedido de raio para o arco todo (só muda o trecho)
	q.exclude = _excl()
	for i in 70:
		var dt := 0.05
		var np := p + v * dt + g * dt * dt * 0.5
		q.from = p
		q.to = np
		var h := space.intersect_ray(q)
		if not h.is_empty():
			end = h.position
			hitn = h.normal
			pts.append(end)
			break
		v += g * dt
		p = np
		end = p
		pts.append(p)
	var eye: Vector3 = player.cam.global_position
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var a := pts[i]
		var nx := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var sd := nx.cross(eye - a).normalized() * clampf(a.distance_to(eye) * 0.006, 0.012, 0.09)
		var al := clampf(float(i) / 4.0, 0.0, 1.0)
		im.surface_set_color(Color(1.0, 0.85, 0.3, 0.85 * al))
		im.surface_add_vertex(a - sd)
		im.surface_set_color(Color(1.0, 0.85, 0.3, 0.85 * al))
		im.surface_add_vertex(a + sd)
	im.surface_end()
	arc.visible = true
	arc_mark.global_position = end + hitn * 0.03
	arc_mark.global_basis = Basis(Quaternion(Vector3.UP, hitn.normalized())) if hitn.length() > 0.5 else Basis()
	arc_mark.visible = true

## mode 0: arremesso; 1: estourou na mão; 2: caiu viva no chão (trocou de arma, entrou no carro, caiu)
func _throw(mode := 0) -> void:
	var t0 := maxf(cook_t, 0.0)
	cook_t = -1.0
	_pend_throw = false
	if is_instance_valid(_hand_fire):
		_hand_fire.queue_free()
	_hand_fire = null
	if is_instance_valid(_lighter):
		_lighter.queue_free()
	if throw_key == "" or inv.take(throw_key, 1) <= 0:
		return
	var n: RigidBody3D = NADE.new()
	n.kind = throw_key
	n._t = t0
	if mode == 1:
		n._t = NADE.FUSE
	n.player = player
	n.bots = bots
	n.doors = doors
	n.glass = glass
	n.net = net
	get_tree().current_scene.add_child(n)
	n.global_position = _throw_from()
	if player.veh is PhysicsBody3D:
		n.add_collision_exception_with(player.veh)     # da porta do helicóptero: não bate nele
	if mode == 0:
		n.linear_velocity = _throw_vel() + Vector3(player.velocity.x, 0, player.velocity.z) * 0.5 + player.veh_vel()
		n.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
		_play(snd2, "soco_vento", -10.0, 0.8)
	else:
		n.linear_velocity = Vector3(player.velocity.x, -1.0, player.velocity.z) * 0.3
		if mode == 2:
			n._air = 0.0
	# online: os outros aparelhos veem a mesma granada saindo da minha mão
	if net and net.has_method("nade_throw"):
		n.gid = net.nade_throw(n.kind, n.global_position, n.linear_velocity, n._t)
	ready_t = 0.0
	# acabou essa granada: volta para a arma
	if inv.count(throw_key) <= 0:
		throw_key = ""
		for i in 3:
			if inv.slots[i] != null:
				inv.hand = i
				break
	draw_t = 0.4
	refresh()

# ---------------- granadas dos outros jogadores (online) ----------------
const NADE_KINDS := ["granada", "fumaca", "atordoante", "molotov"]
const RNADE_D := 300.0          # granada de outro jogador mais longe que isso da câmera: não aparece
var _rnade := {}                # "id:número" -> granada de outro jogador voando aqui
var _rdone := {}                # "id:número" -> já estourou aqui (o aviso repetido não estoura de novo)

## alguém jogou uma granada (d: kd tipo, p posição, v velocidade, t tempo desde o pino, g número): a mesma aparece
## aqui saindo da mão dele e voa (cada aparelho faz a física). foe: ela machuca, cega e queima o meu jogador
func remote_nade(from: String, d: Dictionary, foe: bool) -> void:
	var kind := String(d.get("kd", ""))
	if not kind in NADE_KINDS or not d.has("p"):
		return
	var key := "%s:%d" % [from, int(d.get("g", 0))]
	if _rnade.has(key) or _rdone.has(key):
		return
	var p := _arr3(d.p)
	if _far(p):
		return
	var n := _ghost(kind, from, foe, key)
	n._t = clampf(float(d.get("t", 0.0)), 0.0, NADE.FUSE)
	get_tree().current_scene.add_child(n)
	n.global_position = p
	n.linear_velocity = _arr3(d.get("v", [0, 0, 0]))
	n.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))

## a granada de alguém estourou lá (d: kd, p, g): a daqui vai para o mesmo ponto e estoura (se o aviso de que ela
## saiu da mão não chegou, ela aparece direto ali)
func remote_boom(from: String, d: Dictionary, foe: bool) -> void:
	var kind := String(d.get("kd", ""))
	if not kind in NADE_KINDS or not d.has("p"):
		return
	var key := "%s:%d" % [from, int(d.get("g", 0))]
	if _rdone.has(key):
		return
	var now := Time.get_ticks_msec()
	for k in _rdone.keys():
		if now - int(_rdone[k]) > 60000:
			_rdone.erase(k)
	_rdone[key] = now
	var p := _arr3(d.p)
	var n = _rnade.get(key)
	_rnade.erase(key)
	if n == null or not is_instance_valid(n):
		if _far(p):
			return
		n = _ghost(kind, from, foe, "")
		get_tree().current_scene.add_child(n)
	(n as RigidBody3D).global_position = p
	(n as RigidBody3D).linear_velocity = Vector3.ZERO
	n.call("_go")

func _ghost(kind: String, from: String, foe: bool, key: String) -> RigidBody3D:
	var n: RigidBody3D = NADE.new()
	n.kind = kind
	n.from = from
	n.foe = foe
	n.player = player
	n.doors = doors
	n.glass = glass
	n.net = net
	# bots: o dano da granada neles vai de quem jogou para quem roda os bots; a cegueira da atordoante é contada
	# aqui, se este aparelho é o que roda os bots
	if kind == "atordoante" and bots and not bool(bots.get("puppet")):
		n.bots = bots
	if key != "":
		for k in _rnade.keys():
			if not is_instance_valid(_rnade[k]):
				_rnade.erase(k)
		_rnade[key] = n
	return n

## longe demais da câmera (assistindo um parceiro, é a câmera dele) para mostrar a granada de outro jogador
func _far(p: Vector3) -> bool:
	if player == null:
		return true
	var c := get_viewport().get_camera_3d()
	var o: Vector3 = c.global_position if c else player.global_position
	return o.distance_to(p) > RNADE_D

static func _arr3(a) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO

## rede: arma levantada (mirando, atirando, recarregando) e o ângulo da mira (rad, + = para cima): os outros
## aparelhos mostram a arma do mesmo jeito (remote_arms.gd)
func net_aim() -> Array:
	var pt := 0.0
	if skel and has_weapon():
		var d := aim_point - _bone_world("RightArm")
		pt = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.0, 1.45)
	return [aim_w > 0.5, snappedf(pt, 0.01)]

## rede: granada na mão (sem arma na mão)
func net_nade() -> String:
	return throw_key if throw_key in NADE_KINDS else ""

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("arma", t0)
