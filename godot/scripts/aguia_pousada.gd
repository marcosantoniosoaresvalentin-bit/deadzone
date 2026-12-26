## ÁGUIA POUSADA NO SAGUÃO: a águia equipada (pets.gd) fica no chão do lado do dono — o meu personagem (lobby.gd) ou
## o de um parceiro (lobby_social.gd, pelo "pet" do cartão da equipe). Em pé, com as asas dobradas, olhando em volta e
## às vezes para o dono, e de vez em quando ajeita as penas: o mesmo "pousada" da partida (eagle.gd _perch), sem a
## física (o saguão não tem chão de colisão). Quando o dono chega com uma entrada (ou a águia acabou de ser equipada),
## ela aparece voando lá do alto e pousa do lado dele (a mesma curva de pouso da partida, _follow_path).
##  - dono: () -> Node3D, o personagem (o meu troca na tela PERSONAGENS);
##  - entrada: () -> bool, a entrada do dono tocando (ou ele escondido esperando ela): some e depois chega voando;
##  - espera: () -> bool, tela cheia por cima do saguão: a chegada voando espera para ser vista;
##  - off: onde ela fica, em relação aos pés do dono; olhar: para onde fica virada. Se o lugar muda com ela pousada
##    (a equipe mudou e o dono trocou de vaga, ou o lugar dela mudou), ela vai com um pulo curto batendo as asas.
## GESTOS DA ÁGUIA (aguia_gestos.gd; o saguão chama emote(id) na minha e, pela equipe, nas dos parceiros):
##  - "ag_grito" (Mortal no Ar, ~4 s; o id ficou o do gesto antigo, que quem tinha continua tendo): agacha, pula e
##    sobe batendo forte as asas até acima da cabeça do dono, de lado para a câmera; lá em cima recolhe meio as asas e
##    dá um mortal para trás (uma volta inteira no ar, com o assobio do vento), abre as asas com um grito, desce e
##    pousa de novo no lugar dela com a freada de sempre (_follow_path), os pés plantados;
##  - "ag_voo" (Voo Real, ~6 s): vira no pulinho, empurra o chão e decola para a frente (para o lado dela), faz a curva e
##    passa rasante NA FRENTE do dono (na altura das pernas, de asas meio recolhidas: o rosto nunca fica tampado), sobe
##    pelo outro lado, passa lá no alto ATRÁS dele (grita) e volta para o lugar com a freada de sempre, olhando para
##    `olhar`, e ajeita as asas: uma volta inteira em volta dele. A volta é uma corrente de curvas de Hermite (spline com
##    a aceleração contínua: inclina nas curvas sem tranco) por pontos medidos na tela. As asas passam a ~0,3 m do corpo
##    do dono; com gente perto (equipe) ela sobe por cima das cabeças em vez de atravessar alguém (a folga é conferida
##    antes de decolar, _vr_plano).
## SOMBRA: um borrão macio no chão embaixo dela (pousada, chegando e no Voo Real), mais fraco e maior quanto mais alto.
extends "res://scripts/eagle.gd"

const ESC := 0.8               # o mesmo tamanho do vestuário e do perfil (cabe do lado do personagem na câmera)
const DB_SFX := -8.0           # no saguão o grito e o pouso ficam baixinhos (a música está tocando)
const DB_ASA := -14.0
const DB_SFX_EM := -4.0        # no gesto comprado a música abaixa (lobby.gd aguia_emote): o som dela aparece
const DB_ASA_EM := -10.0
## Mortal no Ar ("ag_grito"): [prepara (vira nos pés), pulo + subida, o mortal, abre as asas freando] (s); depois o
## pouso de sempre. O giro vai de lado para a câmera, do lado de fora do lugar dela (longe do dono), o mais alto que
## cabe embaixo da barra de cima (o pico do centro do corpo no máximo MO_ALTO acima do chão; no mínimo MO_BAIXO)
const MO_T := [0.32, 0.85, 0.8, 0.5]
const MO_G := 3.2              # a "gravidade" no giro: mais leve que a de verdade (ela flutua enquanto gira)
const MO_VSUB := 1.2           # subindo assim (m/s) quando começa a girar
const MO_ALTO := 1.75
const MO_BAIXO := 0.95
const MO_RAIO := 0.48          # o giro inteiro (bico, rabo, asas meio recolhidas) cabe nesse raio em volta do centro
const MO_DOBRA := 0.22          # asas meio recolhidas no giro
const MO_INCL := 0.8           # o corpo bem inclinado para cima no fim da subida (rad; o giro começa daí)
const MO_SAIDA := 0.3          # e termina assim (rad): uma volta quase inteira, saindo com o bico um pouco para cima
const MO_SOM := "res://assets/sfx/pet/ag_mortal.ogg"
## Voo Real: a volta INTEIRA em volta do dono, no referencial da câmera: decola para a frente do lado dela, passa
## na frente dele (uma volta quase redonda, ~1 m dele, baixa e de asas abertas, inclinada para dentro como uma ave
## circulando: _vr_incl), sobe um pouco pelo outro lado, passa atrás dele na altura do peito (atrás da cabeça as asas
## pareciam cabelo) e volta para o lugar por trás. [marca (a ordem;
## o grito em VR_GRITO), de lado m (+ = o lado dela), atrás do dono m (− = na frente), altura m (acima dos pés do dono),
## velocidade m/s, asas (força da batida dali em diante; 0 = planando), dobra (0 abertas; no máximo DOB_MAX, porque
## meio dobradas as penas amassam)]. Cada ponto ainda vai para dentro da área livre da tela (_vr_na_tela: sem o menu,
## os botões, a barra, as vagas da equipe; na frente do dono, abaixo do queixo dele)
const VOLTA := [
	[30.0, 1.05, -0.10, 0.95, 2.9, 0.6, 0.15],
	[60.0, 0.74, -0.66, 0.86, 2.8, 0.0, 0.25],
	[95.0, 0.0, -1.02, 0.74, 2.8, 0.0, 0.25],
	[125.0, -0.62, -0.74, 0.86, 2.8, 0.0, 0.25],
	[140.0, -0.88, -0.44, 0.92, 2.8, 0.0, 0.25],
	[155.0, -1.02, -0.05, 0.98, 2.9, 0.4, 0.2],
	[190.0, -0.98, 0.84, 1.22, 2.9, 0.6, 0.1],
	[230.0, -0.65, 1.80, 1.18, 3.0, 0.0, 0.0],
	[265.0, 0.45, 1.95, 1.18, 3.0, 0.0, 0.0],
	[300.0, 1.50, 1.75, 1.28, 2.8, 0.5, 0.0],
]
const VR_GRITO := 285.0        # o grito: saindo de trás do dono, do outro lado (atrás dele ninguém vê)
const VR_DOB_PULO := 0.15      # dobra no fim do pulo da decolagem (quase abertas)
const VR_INCL := 1.1          # inclinação nas curvas (x o ângulo da aceleração de lado)
const VR_INCL_MAX := 0.85      # (rad, ~49°: a asa de fora não sobe na frente do rosto dele no rasante)
const VR_INCL_PERFIL := 0.6    # de perfil para a câmera a inclinação aparece inteira ("de faca"): ali só essa parte dela
const VR_RIG_INCL := 0.55       # na volta, só parte da pose de curva do esqueleto (toda, a asa de dentro ficava pendurada)
const VR_INCL_VOLTA := 0.85     # na volta, sempre inclinada para o lado dele (como uma ave circulando), mesmo no reto
const VR_PRE := 0.36           # pulinho no lugar antes do pulo, já virando (a virada de ~180° vai do pulinho ao pulo)
const VR_ALTO := 2.65          # o mais alto que ela sobe para passar por cima de alguém
const VR_FOLGA_PERTO := [0.12, 0.2, 0.15, 0.25]  # por trecho: pulo (asas dobradas, do lado dele), arranque, volta, pouso
                                                # (até o corpo do dono: duas cápsulas finas, `_dono_caps`)
const VR_FOLGA := 0.22         # e até os outros (parceiros, águias pousadas)
# tamanho da águia (já na escala do saguão), medido na malha: meia envergadura aberta e dobrada
const ENV := 0.83
const ENV_DOBRADA := 0.22
const DOB_MAX := 0.25          # dobra máxima no voo: entre ~0,3 e ~0,8 as penas das asas amassam (a forma "dobrada" só vale no fim)
const ENV_MEIA := 0.43         # meio recolhidas (dobra ~0,35: o rasante na frente do dono)
## sombra: a força em pé (o chão do saguão é muito claro — o sol refletido, acima de 1 antes do tonemap —, então 0,4
## de alfa não aparece; 0,85 fica parecendo uma sombra de ~0,4) e a altura (m) em que ela some
const SOMBRA_A := 0.85
const SOMBRA_ALTO := 3.0

var dono: Callable
var entrada: Callable
var espera: Callable
var off := Vector3(0.58, 0.0, -0.7)   # a minha: do lado direito, um pouco atrás (medido na tela: não cobre ninguém nem a interface)
var olhar := 2.35              # de frente para a câmera, virada um pouco para o dono (que fica à esquerda dela)
var chegar := false            # a próxima vez que aparecer vem voando (senão já aparece pousada)
var _em := ""                  # gesto da águia tocando ("ag_grito", "ag_voo")
var _em_pend := ""             # pedido esperando o gesto sorteado da pousada terminar (termina mais depressa)
var _em_pend_t := 0.0          # quanto o pedido ainda espera a águia assentar (acabou de pousar: asas ainda dobrando)
var _vr := {}                  # Voo Real em andamento (segmentos, tempo, fase), de _vr_plano
var _vr_roll := 0.0            # a inclinação da volta antes da parte do perfil (_vr_perfil)
var _mo := {}                  # Mortal no Ar em andamento, de _mo_plano
var _mo_ar: AudioStreamPlayer3D    # o assobio do giro (por cima do som da decolagem e do grito)
## POUSO COM OS PÉS PLANTADOS: o fim da curva de pouso é corrigido a cada quadro para os dedos (na pose de agora)
## caírem onde ficam os pés da pousada; ela toca quando o dedo mais baixo chega ao chão (nunca entra nele) e daí os pés
## ficam plantados enquanto o corpo passa por cima deles e as pernas ficam em pé (sem tranco e sem o pé escorregar)
const TD_DUR := 0.8            # quanto dura o "assentar" depois de tocar (o corpo vai para cima dos pés)
const TD_DY := 0.045           # o corpo sobe/desce no máximo isso por quadro perto do toque (m)
var _td := -1.0                # tempo desde que tocou o chão (<0: não está assentando)
var _td_pe := Vector3.ZERO     # onde os pés tocaram (média dos dedos, no chão)
var _td_pose := [1.0, 0.0, 0.0]    # pernas, bico, freada no toque (dali as pernas ficam em pé devagar: o pé não afunda)
const TD_ERGUE := 0.45         # em quanto tempo as pernas ficam (quase) em pé depois de tocar: o embalo do pouso leva o
                               # corpo para cima dos pés logo no toque e daí assenta devagar (sem ficar agachada)
const TD_FIN := 0.5           # o último trecho dos pés até o chão: freando, devagar (s)
var _off_pe := Vector3.ZERO    # do centro até os pés (xz: média dos dedos; y: o dedo mais baixo), no mundo, na pose de agora
var _off_pousada := Vector3.ZERO   # o mesmo na pose da pousada virada para yaw 0 (medido no _ready)
var _st_ant := -1
var _sombra_real := true
var _sombra: MeshInstance3D
var _sombra_mat: StandardMaterial3D
var _sombra_a := -1.0
static var _sombra_tex: GradientTexture2D

func _ready() -> void:
	super()
	scale = Vector3.ONE * ESC
	_sfx.max_db = DB_SFX
	_wing.max_db = DB_ASA
	st = St.HIDDEN
	visible = false
	_sombra_fazer()
	# os pés da pousada em relação ao centro (o super() já deixou a pose da pousada; yaw 0, sem inclinar)
	_medir_pes()
	_off_pousada = _off_pe

func _lugar(d: Node3D) -> Vector3:
	return d.global_position + off

func _esconder() -> void:
	_td = -1.0
	if _em != "" or _em_pend != "":
		_sfx.stop()
		if _mo_ar:
			_mo_ar.stop()
		_em_fim()
	if st != St.HIDDEN or visible:
		st = St.HIDDEN
		visible = false

## já pousada no lugar (o saguão abriu, ou voltou de uma tela cheia)
func _pousada(d: Node3D) -> void:
	st = St.PERCH
	amp = 0.0
	fold_ = 1.0
	pitch_ = STAND
	roll_ = 0.0
	leg_ = LEG_UP
	flare_ = 0.0
	yaw_ = olhar
	vel = Vector3.ZERO
	_path = {}
	_head_t = randf_range(0.5, 2.0)
	_g_next = randf_range(3.0, 9.0)
	_td = -1.0
	global_position = _lugar(d) + Vector3(0, -_pes_pousada * ESC, 0)
	visible = true

## chega voando: sai lá do alto, atrás e do lado de fora da tela, plana até o dono, freia batendo as asas e pousa
func _chegada(d: Node3D) -> void:
	var g := _lugar(d)
	var p1 := g + Vector3(0, -_pes_pousada * ESC, 0)
	# vem do alto e do lado dela (fora da tela), passando na frente dos parceiros que ficam atrás
	var lado := 1.0 if off.x >= 0.0 else -1.0
	var p0 := g + Vector3(5.0 * lado, 6.0, -3.0)
	var dist := p0.distance_to(p1)
	var T := clampf(dist / 6.5, 1.4, 3.6)
	vel = (p1 - p0).normalized() * 7.0
	var v1 := Vector3(-sin(olhar), 0, -cos(olhar)) * 0.8 + Vector3(0, -0.4, 0)
	global_position = p0
	yaw_ = atan2(-vel.x, -vel.z)
	pitch_ = 0.0
	roll_ = 0.0
	fold_ = 0.0
	leg_ = TUCK
	amp = 0.5
	_path = {"p0": p0, "v0": vel, "p1": p1, "v1": v1, "T": T, "t": 0.0, "land": true, "yaw": olhar, "snd": false}
	_land_at = d.global_position
	st = St.LAND
	visible = true
	var oft := _off_toque(olhar)        # centro -> dedos na pose do toque (pernas para a frente, bico para cima)
	_path["oft"] = oft
	_path["pf0"] = p0 + oft             # a curva dos pés (o corpo vai em cima dela)

## o lugar mudou com ela pousada: um pulo curto, batendo as asas, até o lugar novo (a mesma curva do pouso)
func _pulo(g: Vector3) -> void:
	var p0 := global_position
	var p1 := g + Vector3(0, -_pes_pousada * ESC, 0)
	var h := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var dist := h.length()
	var dir := h / maxf(dist, 0.001)
	var T := clampf(0.45 + dist * 0.25, 0.55, 1.4)
	vel = Vector3(0, 2.6 + dist * 0.6, 0) + dir * minf(dist / T, 4.0)
	amp = 0.7
	_path = {"p0": p0, "v0": vel, "p1": p1, "v1": dir * 0.5 + Vector3(0, -0.6, 0), "T": T, "t": 0.0, "land": true, "yaw": olhar, "snd": false, "hop": true, "pf0": p0 + _off_pe}
	st = St.LAND

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var d: Node3D = dono.call() if dono.is_valid() else null
	if d == null or not is_instance_valid(d) or not d.is_inside_tree():
		_esconder()
		return
	if entrada.is_valid() and bool(entrada.call()):
		chegar = true                  # a entrada do dono: ela some e chega voando depois
		_esconder()
		return
	if not d.is_visible_in_tree():
		_esconder()                    # o dono escondido por outro motivo: volta pousada, sem voar
		return
	if st == St.HIDDEN:
		if chegar:
			if espera.is_valid() and bool(espera.call()):
				return                 # tela cheia por cima: a chegada espera para ser vista
			chegar = false
			_chegada(d)
		else:
			_pousada(d)
	var op := d.global_position
	_land_at = op                      # (a pousada da partida decola se o dono se afastar; aqui nunca)
	_o_vel = Vector3.ZERO
	recon_t = 0.0
	if not _vr.is_empty() and (st == St.TAKEOFF or st == St.FLY):
		_vr_tick(dt, d)                # Voo Real: decolagem e a volta (o pouso é o de sempre, St.LAND)
	elif not _mo.is_empty() and (st == St.TAKEOFF or st == St.FLY):
		_mo_tick(dt, d)                # Mortal no Ar: pulo, subida, giro e freada (o pouso é o de sempre)
	elif st == St.LAND:
		var pf := bool(_path.get("land", false)) and _path.has("pf0")
		var pf1 := _pe_alvo(d)
		# o corpo fica em cima da curva dos pés com o deslocamento da pose do toque (curva lisa, sem o corpo balançar
		# quando as pernas vão para a frente); no fim, com os dedos de verdade (já na pose do toque: quase igual)
		var o_pe := _off_pe
		if pf and _path.has("oft"):
			o_pe = (_path.oft as Vector3).lerp(_off_pe, smoothstep(0.8, 0.97, clampf(float(_path.t) / float(_path.T), 0.0, 1.0)))
		if pf:
			_path.p1 = pf1 - o_pe          # (onde a curva do corpo acaba: o mesmo ponto)
		_follow_path(dt, op)
		if pf and st == St.LAND:
			# POUSO PELOS PÉS: os dedos seguem a curva deles até os pés da pousada; o corpo fica em cima deles na pose
			# deste quadro (pernas esticando para a frente, bico subindo) — tocam o chão no fim, no lugar, sem tranco
			# (dois trechos: a curva até 20 cm acima dos pés da pousada e a freada final, devagar, até o chão)
			var T: float = _path.T
			var t := minf(float(_path.t), T)
			var pf0: Vector3 = _path.pf0
			var dh := Vector3(pf1.x - pf0.x, 0.0, pf1.z - pf0.z)
			var fo := dh.normalized() if dh.length() > 0.05 else Vector3(-sin(olhar), 0.0, -cos(olhar))
			var tf := minf(TD_FIN, T * 0.45)
			var pm := pf1 + Vector3(0, 0.18, 0) - fo * minf(0.1, dh.length() * 0.5)
			var vm := fo * 0.45 + Vector3(0, -0.6, 0)
			var H: Array
			if t < T - tf:
				H = _herm({"p0": pf0, "v0": _path.v0, "p1": pm, "v1": vm, "T": T - tf}, t / (T - tf))
			else:
				H = _herm({"p0": pm, "v0": vm, "p1": pf1, "v1": fo * 0.2 + Vector3(0, -0.3, 0), "T": tf}, (t - (T - tf)) / tf)
			global_position = (H[0] as Vector3) - o_pe
			if not bool(_path.get("hop", false)):
				# a pose do pouso (bico para cima, pernas para a frente) fica pronta antes: nos últimos ~0,2 s só desce
				# nos pés, sem o corpo cair em cima deles
				var u := clampf(float(_path.t) / T, 0.0, 1.0)
				var fl := smoothstep(0.35, 0.72, u)
				flare_ = maxf(flare_, fl)
				leg_ = maxf(leg_, smoothstep(0.3, 0.7, u))
				pitch_ = lerpf(pitch_, 0.85, fl * minf(1.0, dt * 6.0))
	elif st == St.PERCH:
		var p := _lugar(d)
		var longe := Vector2(p.x - global_position.x, p.z - global_position.z).length() > 0.15
		if longe and not emote_ativo() and _td < 0.0:
			_pulo(p)
			_follow_path(dt, op)
		else:
			if emote_ativo():
				_g_next = maxf(_g_next, 1.0)   # no meio do gesto comprado nada de gesto sorteado
			if absf(wrapf(olhar - yaw_, -PI, PI)) > 0.001:
				# pousou virada de outro jeito (o Voo Real pousa com as asas longe do dono): vira nos pés para `olhar`
				# depois de dobrar as asas
				yaw_ = lerp_angle(yaw_, olhar, minf(1.0, dt * 3.0 * smoothstep(0.6, 0.95, fold_)))
			_perch(dt, op)
			if _td >= 0.0:
				# assentando: as pernas ficam em pé (e o corpo endireita) devagar, com os pés plantados
				var x := _td * 4.74 / TD_ERGUE
				var k := 1.0 - (1.0 + x) * exp(-x)    # (amortecido: 95% em TD_ERGUE, sem tranco no começo nem no fim)
				leg_ = lerpf(float(_td_pose[0]), LEG_UP, k)
				pitch_ = lerpf(float(_td_pose[1]), STAND, k)
				flare_ = lerpf(float(_td_pose[2]), 0.0, k)
	else:
		_pousada(d)                    # (decolar/voar fora do Voo Real não existe no saguão)
	_em_tick(dt)
	if st != St.FLY:
		bank_rig = 1.0
	_animate(dt)
	_pes_tick(dt, d)                   # depois da pose: os pés no chão (plantados logo depois de pousar)
	var sr := st == St.PERCH           # sombra de verdade só pousada (voando fica só o borrão no chão)
	if sr != _sombra_real and mesh != null:
		_sombra_real = sr
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sr else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_st_ant = st
	_sombra_tick(op.y)
	preload("res://scripts/perf.gd").add("aguia", t0)

# ---------------- PÉS ----------------
## pontas dos dedos (as solas), no mundo, na pose atual do esqueleto
func _dedos() -> Array:
	var r := []
	for k in 2:
		var p: Vector3 = rig.pe(k)
		r.append(global_transform * (body.transform * (Vector3(p.z, p.y, -p.x) * S)))
	return r

func _medir_pes() -> void:
	if rig == null:
		return
	var dd := _dedos()
	var a: Vector3 = dd[0]
	var b: Vector3 = dd[1]
	_off_pe = Vector3((a.x + b.x) * 0.5, minf(a.y, b.y), (a.z + b.z) * 0.5) - global_position

## onde ficam os pés dela pousada no lugar (virada para `olhar`), no chão
func _pe_alvo(d: Node3D) -> Vector3:
	var o := _off_pousada.rotated(Vector3.UP, olhar)
	var g := _lugar(d)
	return Vector3(g.x + o.x, d.global_position.y, g.z + o.z)

## depois de cada pose: no pouso o pé nunca entra no chão e ela toca quando o dedo chega nele; assentando, os pés ficam
## plantados onde tocaram (o corpo passa por cima); pousada, o dedo mais baixo fica no chão e o corpo no lugar
func _pes_tick(dt: float, d: Node3D) -> void:
	_medir_pes()
	var chao := d.global_position.y
	var pe := global_position + _off_pe
	if st == St.LAND and not _path.is_empty():
		var u := float(_path.t) / maxf(float(_path.T), 0.001)
		if pe.y < chao:
			global_position.y += chao - pe.y
			pe.y = chao
		if u > 0.9 and pe.y <= chao + 0.004 and vel.y <= 0.05:
			_tocou(pe, chao)
	elif st == St.PERCH:
		if _td < 0.0 and _st_ant == St.LAND:
			_tocou(pe, chao)               # a curva acabou (_follow_path) um tiquinho antes do dedo chegar: toca aqui
		if _td >= 0.0:
			_td += dt
			var dy := clampf(chao - pe.y, -TD_DY, TD_DY)
			global_position += Vector3(_td_pe.x - pe.x, dy, _td_pe.z - pe.z)
			if _td >= TD_DUR and absf(wrapf(olhar - yaw_, -PI, PI)) < 0.02:
				_td = -1.0                 # (os pés ficam plantados até virar para `olhar`)
		else:
			var g := _lugar(d)
			var dxz := Vector2(g.x - global_position.x, g.z - global_position.z)
			var passo := dxz.limit_length(0.01) if dxz.length() <= 0.15 else Vector2.ZERO   # (longe: o pulo resolve)
			global_position += Vector3(passo.x, clampf(chao - pe.y, -0.03, 0.03), passo.y)

func _tocou(pe: Vector3, chao: float) -> void:
	if st == St.LAND:
		st = St.PERCH
		vel = Vector3.ZERO
		_head_t = 0.8
		_g_next = randf_range(4.0, 8.0)
		# (sem o gesto de ajeitar as asas: com a forma corrigida das asas dobradas ele espetava penas)
	_td = 0.0
	_td_pe = Vector3(pe.x, chao, pe.z)
	_td_pose = [leg_, pitch_, flare_]

## os pés na pose do toque (pernas esticadas para a frente, bico para cima, freando), virada para `yaw`: a pose é
## montada por um instante (o _animate do quadro a refaz) e medida
func _off_toque(yaw: float) -> Vector3:
	if rig == null:
		return _off_pousada.rotated(Vector3.UP, yaw)
	var k := [leg_, flare_, pitch_, fold_, roll_, yaw_, amp]
	leg_ = 1.0
	flare_ = 1.0
	pitch_ = 0.75
	fold_ = 0.0
	roll_ = 0.0
	yaw_ = yaw
	amp = 1.0
	_animate(0.0)
	_medir_pes()
	var o := _off_pe
	leg_ = k[0]
	flare_ = k[1]
	pitch_ = k[2]
	fold_ = k[3]
	roll_ = k[4]
	yaw_ = k[5]
	amp = k[6]
	_animate(0.0)
	_medir_pes()
	return o

# ---------------- GESTOS DA ÁGUIA ----------------
## gesto comprado (a roda dela no saguão; parceiro: pela equipe). Só com ela pousada e parada no lugar, sem a entrada
## do dono tocando. true = começou (se estava no meio de um gesto da pousada, ele termina mais depressa antes)
func emote(id: String) -> bool:
	if id != "ag_grito" and id != "ag_voo":
		return false
	if not _pode_pedir():
		return false
	# o pedido espera (até 3 s) o gesto sorteado sair e a águia assentar (logo depois de pousar as asas ainda dobram)
	_em_pend = id
	_em_pend_t = 3.0
	_g_next = maxf(_g_next, 3.0)
	if _g == "" and _assentada():
		_em_comecar(id)
	return emote_ativo()

func emote_ativo() -> bool:
	return _em != "" or _em_pend != ""

## dá para pedir um gesto: pousada (mesmo ainda ajeitando as asas do pouso), visível, dono na tela, sem entrada
func _pode_pedir() -> bool:
	if rig == null or not visible or st != St.PERCH or emote_ativo() or not is_inside_tree():
		return false
	if entrada.is_valid() and bool(entrada.call()):
		return false
	var d: Node3D = dono.call() if dono.is_valid() else null
	return d != null and is_instance_valid(d) and d.is_inside_tree() and d.is_visible_in_tree()

## assentada: asas dobradas, em pé, parada e no lugar dela (um gesto da pousada tocando, até o "ajeitar as asas" do
## pouso, sai antes em 0,3 s)
func _assentada() -> bool:
	if fold_ < 0.97 or leg_ < 1.95 or amp > 0.05 or flare_ > 0.05:
		return false
	var d: Node3D = dono.call() if dono.is_valid() else null
	if d == null or not is_instance_valid(d):
		return false
	var p := _lugar(d)
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() <= 0.15

func _em_comecar(id: String) -> void:
	_em_pend = ""
	var d: Node3D = dono.call() if dono.is_valid() else null
	if d == null or not is_instance_valid(d) or st != St.PERCH:
		return
	_g_next = maxf(_g_next, 3.0)
	if id == "ag_grito":
		var pm := _mo_plano(d)
		if pm.is_empty():
			return
		_em = id
		_sfx.max_db = DB_SFX_EM
		_wing.max_db = DB_ASA_EM
		_mo = pm
		st = St.TAKEOFF
		_g = ""
	elif id == "ag_voo":
		var pl := _vr_plano(d)
		if pl.is_empty():
			return
		_em = id
		_sfx.max_db = DB_SFX_EM
		_wing.max_db = DB_ASA_EM
		_vr = pl
		st = St.TAKEOFF
		_g = ""
		if float(pl.get("pre", 0.0)) <= 0.0:
			_play("decolar")           # (com o pulinho antes: toca quando ela pula)

func _em_fim() -> void:
	_em = ""
	_em_pend = ""
	_vr = {}
	_mo = {}
	_sfx.max_db = DB_SFX
	_wing.max_db = DB_ASA
	_g_next = randf_range(4.0, 8.0)

func _em_tick(dt: float) -> void:
	if _em_pend != "":
		_em_pend_t -= dt
		if st != St.PERCH or _em_pend_t <= 0.0:
			_em_pend = ""              # não assentou a tempo (ou saiu da pousada): o pedido cai
		elif _g != "":
			if has_method("cortar_gesto"):
				call("cortar_gesto")       # o gesto da pousada sai em 0,3 s (sem pulo na pose) e o pedido começa
			else:
				_g_t += dt * 1.5           # (sem o corte: termina 2,5x mais depressa)
		elif _assentada():
			_em_comecar(_em_pend)
	if _em == "ag_grito":
		# pousou e ficou de pé (ou voltou para a pousada por outro motivo)
		if st == St.PERCH and (String(_mo.get("fase", "")) != "pouso" or leg_ >= 1.95 or _td < 0.0):
			_em_fim()
	elif _em == "ag_voo":
		# pousou e ficou de pé
		if st == St.PERCH and String(_vr.get("fase", "")) == "pouso" and (leg_ >= 1.95 or _td < 0.0):
			_em_fim()

# ---------------- MORTAL NO AR ----------------
## o Mortal no Ar planejado antes de pular. Vira de lado para a câmera, para fora (o giro é visto de perfil e as asas
## abertas não chegam no dono), sobe quase reto do lado de fora do lugar dela, um pouco para trás, até o mais alto que
## cabe embaixo da barra de cima; gira; abre as asas freando a queda e desce no lugar. Escolhe (na ordem) a direção e o
## ponto do giro em que as asas e o corpo passam longe do dono e dos outros e o giro não tampa o rosto do dono. {} = não dá
func _mo_plano(d: Node3D) -> Dictionary:
	var O := d.global_position
	var chao := O.y
	var fw := Vector3(0, 0, 1)                      # do dono para a câmera ("frente")
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var cv := cam.global_position - O
		cv.y = 0.0
		if cv.length() > 0.3:
			fw = cv.normalized()
	var rel := global_position - O
	rel.y = 0.0
	if rel.length() < 0.3:
		rel = Vector3(off.x, 0.0, off.z)
	if rel.length() < 0.3:
		return {}
	var rt := Vector3.UP.cross(fw)
	var rr := rt * (1.0 if rel.dot(rt) >= 0.0 else -1.0)   # o lado dela (para fora)
	var spot := O + rel                             # os pés dela no lugar
	var hb := -_pes_pousada * ESC                   # o centro do corpo acima dos pés, em pé
	var B0 := global_position
	var dono_c := [[O, 0.35, 1.85]]
	var obst := _vr_obst(d)
	var yaw_p := _vr_yaw_pouso(spot + Vector3.UP * hb, dono_c, obst)   # o pouso: as asas abertas longe de todos
	var TA: float = MO_T[0]
	var TB: float = MO_T[1]
	var TC: float = MO_T[2]
	var TD: float = MO_T[3]
	var Tv := TA + TB * 0.45                        # a virada nos pés acaba no meio da subida
	var t_pk := MO_VSUB / MO_G                      # o pico do giro (depois de começar a girar)
	var sobe := MO_VSUB * MO_VSUB / (2.0 * MO_G)
	var melhor := {}
	var melhor_f := -INF
	for fk in [-0.2, 0.0, -0.45, 0.2]:
		# de lado para a câmera, para fora (um pouco para longe da câmera: a asa da frente fica longe do dono)
		var fm := (rr + fw * float(fk)).normalized()
		var yaw_m := atan2(-fm.x, -fm.z)
		var dvira := wrapf(yaw_m - yaw_, -PI, PI)
		for co: Vector2 in [Vector2(0.25, 0.5), Vector2(0.4, 0.8), Vector2(0.15, 0.25), Vector2(0.0, 0.5), Vector2(0.5, 0.2)]:
			var c: Vector3 = spot + rr * co.x - fw * co.y   # o ponto do giro, no chão
			var pk := _mo_tela(Vector3(c.x, chao + MO_ALTO, c.z), cam, MO_RAIO)   # o pico do giro, dentro da tela
			var v1 := Vector3.UP * MO_VSUB + fm * 0.2
			var F0 := pk - Vector3.UP * sobe - fm * (0.2 * t_pk)
			F0.y = maxf(F0.y, chao + MO_BAIXO)
			var dy := F0.y - B0.y
			var dh := Vector3(F0.x - B0.x, 0.0, F0.z - B0.z)
			var v0 := Vector3.UP * clampf(1.6 * dy / TB, 1.0, 2.4) + dh * (0.7 / TB)
			var sb := {"p0": B0, "v0": v0, "p1": F0, "v1": v1, "T": TB}
			var E0 := F0 + v1 * TC + Vector3.DOWN * (0.5 * MO_G * TC * TC)
			var vE := v1 + Vector3.DOWN * (MO_G * TC)
			var din := Vector3(spot.x - E0.x, 0.0, spot.z - E0.z)
			din = din.normalized() if din.length() > 0.05 else -rr
			var D1 := E0 + Vector3.DOWN * 0.22 + din * 0.1
			var vD := Vector3.DOWN * 0.35 + din * 0.25
			var sd := {"p0": E0, "v0": vE, "p1": D1, "v1": vD, "T": TD}
			# pouso (o de sempre: _follow_path): do fim da freada até o lugar, virada para yaw_p
			var pl := spot + Vector3.UP * hb
			var fo := Vector3(-sin(yaw_p), 0.0, -cos(yaw_p))
			var v1p := fo * 0.5 + Vector3(0, -0.6, 0)
			var Lp := D1.distance_to(pl) * 1.25
			var t_pouso := clampf(2.0 * Lp / (vD.length() + 0.9), 1.0, 1.5)
			var pouso := {"p0": D1, "v0": vD, "p1": pl, "v1": v1p, "T": t_pouso, "yaw": yaw_p}
			# confere: subida, giro, freada e pouso (as asas como vão estar em cada momento)
			var f := INF
			for i in 11:
				var u := i / 10.0
				var tb := TA + u * TB
				var yb := float(yaw_) + dvira * smoothstep(0.0, Tv, tb)
				var eb := _env_dobra(_mo_dob_pulo(u))
				var pb: Vector3 = _herm(sb, u)[0]
				f = minf(f, _mo_folga(pb, yb, eb, 0.55, 0.4, dono_c, obst, O, cam))
				var tc := u * TC
				var pc := F0 + v1 * tc + Vector3.DOWN * (0.5 * MO_G * tc * tc)
				f = minf(f, _mo_folga(pc, yaw_m, MO_RAIO, MO_RAIO, MO_RAIO, dono_c, obst, O, cam, true))
				var yd := lerp_angle(yaw_m, yaw_p, 0.5 * smoothstep(0.0, 1.0, u))
				f = minf(f, _mo_folga(_herm(sd, u)[0], yd, ENV, 0.6, 0.45, dono_c, obst, O, cam))
				if u <= 0.85:
					var ye := lerp_angle(yd, yaw_p, smoothstep(0.55, 0.9, u))
					f = minf(f, _mo_folga(_herm(pouso, u)[0], ye, 0.8, 0.6, 0.45, dono_c, obst, O, cam))
			if f > melhor_f:
				melhor_f = f
				melhor = {"t": 0.0, "b0": B0, "chao": chao, "yaw0": yaw_, "dvira": dvira, "tv": Tv, "yaw_m": yaw_m,
					"yaw_p": yaw_p, "sb": sb, "f0": F0, "v1": v1, "sd": sd, "pouso": pouso, "fase": "voo",
					"pulou": false, "girou": false, "abriu": false, "folga": f}
			if f >= 0.0:
				return melhor
	return melhor

## a folga (m) de um momento do Mortal: as asas até o dono (só as asas, como no Voo Real), o corpo todo até os outros
## e, no giro (`giro`), o quanto ele fica longe do rosto do dono na tela (< 0: tampa)
func _mo_folga(p: Vector3, yaw: float, env: float, cima: float, baixo: float, dono_c: Array, obst: Array, O: Vector3,
		cam: Camera3D, giro := false) -> float:
	var f := _vr_folga(p, yaw, 0.0, env, cima, baixo, dono_c, false) - 0.25
	if not obst.is_empty():
		f = minf(f, _vr_folga(p, yaw, 0.0, env, cima, baixo, obst) - VR_FOLGA)
	if giro and cam != null and is_inside_tree() and not cam.is_position_behind(p):
		var cr := cam.global_transform.basis.x
		var rosto := O + Vector3.UP * 1.6
		var rp := cam.unproject_position(rosto)
		var rr := rp.distance_to(cam.unproject_position(rosto + cr * 0.2))
		var ep := cam.unproject_position(p)
		var er := ep.distance_to(cam.unproject_position(p + cr * MO_RAIO))
		var px := maxf(rr / 0.2, 1.0)               # px por metro (na distância do dono)
		f = minf(f, (ep.distance_to(rp) - rr - er) / px)
	return f

## o centro do giro dentro da área livre da tela: sem o menu e os botões dos lados (~250 px de 1600x720 de cada lado),
## com a margem `raio`, e com o giro inteiro (`raio` acima do centro) embaixo da barra de cima (~60 px)
func _mo_tela(p: Vector3, cam: Camera3D, raio: float) -> Vector3:
	if cam == null or not is_inside_tree():
		return p
	var vs := get_viewport().get_visible_rect().size
	if vs.x < 10.0 or vs.y < 10.0:
		return p
	var ct := cam.global_transform
	var l: Vector3 = ct.affine_inverse() * p
	var dz := maxf(-l.z, 1.0)
	var th := tan(deg_to_rad(cam.fov) * 0.5)
	var asp := maxf(vs.x / vs.y, 1.6)
	var nx := 1.0 - 2.0 * 250.0 / (720.0 * asp)
	var xm := maxf(0.2, nx * dz * th * asp - raio)
	l.x = clampf(l.x, -xm, xm)
	l.y = minf(l.y, (1.0 - 2.0 * 60.0 / 720.0) * dz * th - raio)
	return ct * l

## a dobra das asas no pulo da decolagem do Voo Real (u: 0..1 do trecho): dobradas até ~1/3, abrem rápido até quase
## abertas (sem passar devagar pela meia dobra, onde as penas amassam)
static func _vr_incl(r_voo: float, p: Vector3, yaw: float, O: Vector3) -> float:
	var d_in := Vector3(O.x - p.x, 0.0, O.z - p.z)
	if d_in.length() < 0.05:
		return r_voo
	# (do lado de dentro da curva em volta dele: a asa de dentro mais baixa e mais curta, longe dele; a de fora mais
	# alta e mais curta na tela)
	var r_in := -d_in.normalized().dot(Vector3(cos(yaw), 0.0, -sin(yaw))) * VR_INCL_VOLTA
	var r := signf(r_in) * maxf(absf(r_voo), absf(r_in)) if r_voo * r_in > 0.0 else r_voo + r_in
	return clampf(r, -VR_INCL_MAX, VR_INCL_MAX)

## voando de lado na tela (a câmera do saguão olha para −z) uma asa fica para cima e a outra para baixo, "de faca": ali
## só VR_INCL_PERFIL da inclinação (só bem de lado: nos outros trechos ela segura a asa longe dele, do menu e das vagas)
static func _vr_perfil(yaw: float) -> float:
	var s2 := sin(yaw) * sin(yaw)
	return lerpf(1.0, VR_INCL_PERFIL, s2 * s2)

static func _vr_dob_pulo(u: float) -> float:
	return 1.0 - (1.0 - VR_DOB_PULO) * smoothstep(0.55, 0.9, u)

## a dobra das asas no pulo do Mortal (u: 0..1 do pulo): dobradas no impulso das pernas, abrem rápido já batendo
static func _mo_dob_pulo(u: float) -> float:
	return 1.0 - smoothstep(0.1, 0.35, u)

## meia envergadura (m, na escala do saguão) pela dobra das asas (medida na malha)
static func _env_dobra(f: float) -> float:
	var xs := [0.0, 0.2, 0.3, 0.4, 0.5, 0.7, 1.0]
	var ys := [ENV, 0.66, 0.54, 0.43, 0.41, 0.43, ENV_DOBRADA]
	var x := clampf(f, 0.0, 1.0)
	for i in range(1, xs.size()):
		if x <= float(xs[i]):
			var k := (x - float(xs[i - 1])) / (float(xs[i]) - float(xs[i - 1]))
			return lerpf(float(ys[i - 1]), float(ys[i]), k)
	return ENV_DOBRADA

func _mo_tick(dt: float, d: Node3D) -> void:
	var t := float(_mo.t) + dt
	_mo.t = t
	var TA: float = MO_T[0]
	var TB: float = MO_T[1]
	var TC: float = MO_T[2]
	var TD: float = MO_T[3]
	var Tv: float = _mo.tv
	var chao: float = _mo.chao
	if t < TA:
		# prepara: vira nos pés para o lado do giro (a cabeça vai na frente), o corpo inclina para a frente e as asas
		# soltam um pouco, como quem vai pular
		st = St.TAKEOFF
		var u := smoothstep(0.0, 1.0, t / TA)
		yaw_ = float(_mo.yaw0) + float(_mo.dvira) * smoothstep(0.0, Tv, t)
		head_ = lerpf(head_, clampf(float(_mo.dvira) * (1.0 - smoothstep(0.0, Tv, t)) * 0.4, -0.7, 0.7), minf(1.0, dt * 8.0))
		fold_ = 1.0
		amp = move_toward(amp, 0.0, dt * 4.0)
		leg_ = move_toward(leg_, LEG_UP, dt * 4.0)
		pitch_ = lerpf(pitch_, -0.16 * u, minf(1.0, dt * 10.0))
		roll_ = lerpf(roll_, 0.0, minf(1.0, dt * 8.0))
		flare_ = move_toward(flare_, 0.0, dt * 4.0)
		vel = Vector3.ZERO
		var p0: Vector3 = _mo.b0
		p0.y = maxf(p0.y, chao - _feet_y() * ESC)
		global_position = p0
		return
	if t < TA + TB:
		# pulo e subida: as pernas esticam empurrando o chão e recolhem, as asas abrem e batem forte, o corpo bem
		# inclinado para cima (sobe quase reto), terminando de virar
		if not bool(_mo.pulou):
			_mo.pulou = true
			_play("decolar")
		st = St.TAKEOFF
		var u := (t - TA) / TB
		var H := _herm(_mo.sb, u)
		var pos: Vector3 = H[0]
		vel = H[1]
		yaw_ = float(_mo.yaw0) + float(_mo.dvira) * smoothstep(0.0, Tv, t)
		head_ = lerpf(head_, clampf(float(_mo.dvira) * (1.0 - smoothstep(0.0, Tv, t)) * 0.4, -0.7, 0.7), minf(1.0, dt * 8.0))
		fold_ = minf(fold_, _mo_dob_pulo(u))
		amp = move_toward(amp, smoothstep(0.1, 0.3, u), dt * 8.0)
		leg_ = LEG_UP - smoothstep(0.0, 0.25, u) - smoothstep(0.2, 0.7, u)   # em pé -> esticadas -> recolhidas
		pitch_ = lerpf(pitch_, lerpf(0.35, MO_INCL, smoothstep(0.1, 0.8, u)), minf(1.0, dt * 7.0))
		roll_ = lerpf(roll_, 0.0, minf(1.0, dt * 6.0))
		flare_ = move_toward(flare_, 0.0, dt * 4.0)
		pos.y = maxf(pos.y, chao - _feet_y() * ESC)   # o pé nunca entra no chão (empurrando)
		global_position = pos
		return
	if t < TA + TB + TC:
		# o mortal: recolhe meio as asas e dá uma volta inteira para trás no ar (mais rápido no meio), subindo um
		# pouco e começando a cair, com o assobio do vento
		st = St.FLY
		var tc := t - TA - TB
		if not bool(_mo.girou):
			_mo.girou = true
			_mo.p_ini = pitch_
			_mo_som()
		var u := tc / TC
		var F0: Vector3 = _mo.f0
		var v1: Vector3 = _mo.v1
		global_position = F0 + v1 * tc + Vector3.DOWN * (0.5 * MO_G * tc * tc)
		vel = v1 + Vector3.DOWN * (MO_G * tc)
		yaw_ = float(_mo.yaw_m)
		head_ = lerpf(head_, 0.0, minf(1.0, dt * 8.0))
		pitch_ = lerpf(float(_mo.p_ini), MO_SAIDA + TAU, 0.35 * u + 0.65 * smoothstep(0.0, 1.0, u))
		roll_ = lerpf(roll_, 0.0, minf(1.0, dt * 8.0))
		fold_ = move_toward(fold_, MO_DOBRA, dt * 4.0)
		amp = move_toward(amp, 0.0, dt * 8.0)
		leg_ = move_toward(leg_, TUCK, dt * 4.0)
		flare_ = 0.0
		return
	if t < TA + TB + TC + TD:
		# abre as asas de uma vez, bate forte freando a queda (quase parada no ar) e grita, já virando para o pouso
		st = St.FLY
		if not bool(_mo.abriu):
			_mo.abriu = true
			pitch_ -= TAU                  # (a volta já foi: nada de desenrolar o giro)
			_play("grito", 0.98)
		var u := (t - TA - TB - TC) / TD
		var H := _herm(_mo.sd, u)
		global_position = H[0]
		vel = H[1]
		yaw_ = lerp_angle(float(_mo.yaw_m), float(_mo.yaw_p), 0.5 * smoothstep(0.0, 1.0, u))
		pitch_ = lerpf(pitch_, 0.55, minf(1.0, dt * 6.0))
		roll_ = lerpf(roll_, 0.0, minf(1.0, dt * 6.0))
		fold_ = move_toward(fold_, 0.0, dt * 3.0)
		amp = move_toward(amp, 1.0, dt * 8.0)
		flare_ = move_toward(flare_, 0.35, dt * 2.0)
		leg_ = move_toward(leg_, TUCK, dt * 4.0)
		head_ = lerpf(head_, 0.0, minf(1.0, dt * 5.0))
		return
	# o pouso de sempre (St.LAND, os pés plantados) até o lugar
	_mo.fase = "pouso"
	_pouso_ir(d, _mo.pouso, t - (TA + TB + TC + TD))

## o assobio do vento no giro, num tocador só dele (o som da decolagem e o grito continuam no outro)
func _mo_som() -> void:
	if not ResourceLoader.exists(MO_SOM):
		return
	if _mo_ar == null:
		_mo_ar = _player3d(-2.0, 30.0)
	_mo_ar.max_db = DB_SFX_EM
	_mo_ar.stream = load(MO_SOM)
	_mo_ar.pitch_scale = 1.0
	_mo_ar.play()

# ---------------- VOO REAL ----------------
## Hermite cúbica do segmento s em u (0..1): [posição, velocidade, aceleração]
static func _herm(s: Dictionary, u: float) -> Array:
	var T: float = s.T
	var p0: Vector3 = s.p0
	var p1: Vector3 = s.p1
	var m0: Vector3 = (s.v0 as Vector3) * T
	var m1: Vector3 = (s.v1 as Vector3) * T
	var u2 := u * u
	var u3 := u2 * u
	var pos := p0 * (2 * u3 - 3 * u2 + 1) + m0 * (u3 - 2 * u2 + u) + p1 * (-2 * u3 + 3 * u2) + m1 * (u3 - u2)
	var v := (p0 * (6 * u2 - 6 * u) + m0 * (3 * u2 - 4 * u + 1) + p1 * (-6 * u2 + 6 * u) + m1 * (3 * u2 - 2 * u)) / T
	var a := (p0 * (12 * u - 6) + m0 * (6 * u - 4) + p1 * (-12 * u + 6) + m1 * (6 * u - 2)) / (T * T)
	return [pos, v, a]

## velocidades nos pontos de uma spline cúbica que passa por P nos tempos H (intervalos), com a velocidade do começo
## e do fim dadas: a aceleração fica contínua em todos os pontos (tridiagonal, Thomas)
static func _spline(P: Array, H: PackedFloat32Array, v0: Vector3, vn: Vector3) -> Array:
	var n := P.size() - 1
	var V := []
	V.resize(n + 1)
	V[0] = v0
	V[n] = vn
	var m := n - 1
	if m < 1:
		return V
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	var c := PackedFloat32Array()
	var r := []
	a.resize(m)
	b.resize(m)
	c.resize(m)
	r.resize(m)
	for k in m:
		var i := k + 1
		var h0 := H[i - 1]
		var h1 := H[i]
		a[k] = 1.0 / h0
		b[k] = 2.0 * (1.0 / h0 + 1.0 / h1)
		c[k] = 1.0 / h1
		var q: Vector3 = (((P[i] as Vector3) - (P[i - 1] as Vector3)) / (h0 * h0) + ((P[i + 1] as Vector3) - (P[i] as Vector3)) / (h1 * h1)) * 3.0
		if k == 0:
			q -= v0 * a[k]
		if k == m - 1:
			q -= vn * c[k]
		r[k] = q
	for k in range(1, m):
		var w := a[k] / b[k - 1]
		b[k] -= w * c[k - 1]
		r[k] = (r[k] as Vector3) - (r[k - 1] as Vector3) * w
	V[m] = (r[m - 1] as Vector3) / b[m - 1]
	for k in range(m - 2, -1, -1):
		V[k + 1] = ((r[k] as Vector3) - (V[k + 2] as Vector3) * c[k]) / b[k]
	return V

## quem está perto (o saguão não tem colisão): [pés, raio, altura] das outras pessoas e das outras águias pousadas
func _vr_obst(d: Node3D) -> Array:
	var r := []
	var pai := get_parent()
	if pai == null:
		return r
	var chao := d.global_position.y
	for c in pai.get_children():
		if c == d or c == self or not (c is Node3D) or not (c as Node3D).visible:
			continue
		var n := c as Node3D
		if n.get_node_or_null("DZAnim") != null:
			r.append([n.global_position, 0.35, 1.85])
		elif n.get_script() == get_script():
			r.append([Vector3(n.global_position.x, chao, n.global_position.z), 0.28, 0.7])
	return r

## folga (m) da águia — as duas asas (com a inclinação e a batida) e, se `corpo`, bico, rabo e pés — até cápsulas
## [pés, raio, altura]. Do dono só contam as asas (pousada, a cabeça dela já fica a ~0,1 m da perna dele)
static func _vr_folga(p: Vector3, yaw: float, roll: float, env: float, cima: float, baixo: float, obst: Array, corpo := true) -> float:
	var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var wr := Vector3(cos(yaw), 0.0, -sin(yaw)) * cos(roll) + Vector3.UP * sin(roll)   # asa direita (roll > 0: sobe)
	var pts := PackedVector3Array([p + f * 0.42, p - f * 0.42 - Vector3.UP * 0.05, p - Vector3.UP * 0.25]) if corpo else PackedVector3Array()
	for sd in [1.0, -1.0]:
		for k in [0.55, 1.0]:
			var b: Vector3 = p + wr * (float(sd) * env * float(k))
			pts.append(b + Vector3.UP * (cima * float(k)))
			pts.append(b - Vector3.UP * (baixo * float(k)))
	var m := INF
	for o in obst:
		var base: Vector3 = o[0]
		var rad: float = o[1]
		var alt: float = o[2]
		for q in pts:
			var y := clampf(q.y, base.y + rad, base.y + alt - rad)
			m = minf(m, q.distance_to(Vector3(base.x, y, base.z)) - rad)
	return m

## o Voo Real todo, planejado antes de decolar: [pulo virando, arranque, a volta (spline)] + o pouso. Confere a folga
## do dono e dos outros quadro a quadro e, onde falta, sobe os pontos (ou afasta da frente do dono) e planeja de novo.
## {} = não dá (nunca deveria acontecer)
func _vr_plano(d: Node3D) -> Dictionary:
	var O := d.global_position
	var chao := O.y
	var fw := Vector3(0, 0, 1)                      # do dono para a câmera ("frente")
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var cv := cam.global_position - O
		cv.y = 0.0
		if cv.length() > 0.3:
			fw = cv.normalized()
	var rel := global_position - O
	rel.y = 0.0
	if rel.length() < 0.3:
		rel = Vector3(off.x, 0.0, off.z)
	if rel.length() < 0.3:
		return {}
	var rt := Vector3.UP.cross(fw)                  # direita da tela
	var sg := 1.0 if rel.dot(rt) >= 0.0 else -1.0  # a volta começa pela frente (do lado dela para o outro)
	var rr := rt * sg
	var out := rel.normalized()                     # do dono para ela
	var spot := O + rel                             # os pés dela no lugar
	var hb := -_pes_pousada * ESC                   # o centro do corpo acima dos pés, em pé
	var a_s := 0.0                                  # (a marca do lugar dela: a volta começa nele)
	var hdir := (rr + fw * 0.3).normalized()        # decola para fora, do lado dela (as asas de lado: nenhuma aponta para o dono)
	var hdep := atan2(-hdir.x, -hdir.z)
	var dono_c := _dono_caps(O, rt)
	var obst := _vr_obst(d)
	var yaw_p := _vr_yaw_pouso(spot + Vector3.UP * hb, dono_c, obst)   # o pouso: as asas abertas longe de todos
	# pontos: K0 (fim da decolagem), os da volta (VOLTA) e o do começo do pouso (por fora do lugar, antes dele)
	var k0_out := 0.9                # sai para a frente do lado dela (a asa de dentro longe do dono)
	var k0_y := 1.0
	var kl_out := 0.45               # o começo do pouso: atrás e do lado de fora do lugar (vem de trás, nunca da câmera;
	var kl_lat := 0.6                # chega de lado: as asas abertas não ficam de frente para a câmera)
	var kl_y := 1.0
	var ext := {}                                   # ponto da volta -> quanto subiu / abriu (das correções)
	var dob_add := {}                               # ponto da volta -> asas mais recolhidas (a asa passou perto do dono)
	var plano := {}
	var melhor := {}
	var melhor_f := INF
	for it in 9:
		var K := []                                 # [posição, velocidade, asas, ângulo, dobra]
		# (o que as correções sobem para passar por cima de alguém fica fora do limite da tela: a folga vem primeiro)
		K.append([_vr_na_tela(spot + hdir * k0_out + Vector3.UP * 1.0, cam, true) + Vector3.UP * (k0_y - 1.0), 2.9, 1.0, a_s, 0.0])
		for e in VOLTA:
			var ang: float = e[0]
			var add: Vector2 = ext.get(ang, Vector2.ZERO)   # x: mais alto, y: mais longe do dono (para fora)
			var hv: Vector3 = rr * float(e[1]) - fw * float(e[2])
			var pk: Vector3 = O + hv + hv.normalized() * add.y + Vector3.UP * float(e[3])
			# (planando, asas sem bater: pode chegar mais perto da barra de cima)
			var dob := minf(float(e[6]) + float(dob_add.get(ang, 0.0)), DOB_MAX)
			K.append([_vr_na_tela(pk, cam, float(e[2]) < 1.0, 0.35 if float(e[5]) < 0.05 else 0.55, _env_dobra(dob)) + Vector3.UP * add.x,
				float(e[4]), float(e[5]), ang, dob])
		K.append([_vr_na_tela(spot + out * kl_out + rr * kl_lat + Vector3.UP, cam) + Vector3.UP * (kl_y - 1.0), 2.8, 0.5, a_s + 335.0, 0.0])
		# a altura não muda de repente entre um ponto e outro (sobe antes de passar por cima de alguém, desce depois)
		for i in range(1, K.size()):
			var L := Vector2((K[i][0] as Vector3).x - (K[i - 1][0] as Vector3).x, (K[i][0] as Vector3).z - (K[i - 1][0] as Vector3).z).length()
			var yi := maxf((K[i][0] as Vector3).y, (K[i - 1][0] as Vector3).y - 0.5 * L)
			K[i][0] = Vector3((K[i][0] as Vector3).x, yi, (K[i][0] as Vector3).z)
		for i in range(K.size() - 2, 0, -1):
			var L := Vector2((K[i][0] as Vector3).x - (K[i + 1][0] as Vector3).x, (K[i][0] as Vector3).z - (K[i + 1][0] as Vector3).z).length()
			var yi := maxf((K[i][0] as Vector3).y, (K[i + 1][0] as Vector3).y - 0.7 * L)
			K[i][0] = Vector3((K[i][0] as Vector3).x, yi, (K[i][0] as Vector3).z)
		# tempos (pela distância e a velocidade de cada ponto) e as velocidades da spline
		var P := []
		var H := PackedFloat32Array()
		for i in K.size():
			P.append(K[i][0])
			if i > 0:
				var L := (P[i] as Vector3).distance_to(P[i - 1] as Vector3) * 1.06
				H.append(L / ((float(K[i][1]) + float(K[i - 1][1])) * 0.5))
		var v0dir := (((P[1] as Vector3) - (P[0] as Vector3)).normalized() * 0.7 + hdir * 0.3).normalized()
		var V0 := v0dir * float(K[0][1])
		# no começo do pouso: baixo, ainda na volta (tangente); alto (passou por cima de alguém), já vindo para o lugar
		var KL: Vector3 = P[P.size() - 1]
		var bq := clampf((KL.y - chao - 1.0) / 1.2, 0.0, 1.0)
		var din := Vector3(spot.x - KL.x, 0.0, spot.z - KL.z)
		din = din.normalized() if din.length() > 0.05 else -out
		var Vn := din * float(K[K.size() - 1][1]) * (0.85 - 0.25 * bq) + Vector3(0, -0.25 - 0.5 * bq, 0)   # já vindo para o lugar
		var V := _spline(P, H, V0, Vn)
		# segmentos: 0 = pulo virando (asas dobradas), 1 = arranque (abre as asas e bate forte), 2.. = a volta
		var B0 := global_position
		var J := B0 + Vector3.UP * 0.3 + hdir * 0.22
		var vj := Vector3.UP * 1.0 + hdir * 0.8
		var segs := []
		segs.append({"p0": B0, "v0": Vector3.UP * 0.25, "p1": J, "v1": vj, "T": 0.45, "k": 0, "asas": 0.0})
		var t_arr := 0.7 + 0.18 * maxf(0.0, k0_y - 1.5)
		segs.append({"p0": J, "v0": vj, "p1": P[0], "v1": V[0], "T": t_arr, "k": 1, "asas": 1.0})
		var t_grito := 0.45 + t_arr
		var tt := t_grito
		var grito := -1.0
		for i in range(1, P.size()):
			segs.append({"p0": P[i - 1], "v0": V[i - 1], "p1": P[i], "v1": V[i], "T": H[i - 1], "k": 2, "asas": float(K[i - 1][2]), "asas1": float(K[i][2]),
				"dob0": float(K[i - 1][4]), "dob1": float(K[i][4])})
			if grito < 0.0 and float(K[i][3]) >= VR_GRITO:
				var a0: float = K[i - 1][3]
				var a1: float = K[i][3]
				grito = tt + H[i - 1] * clampf((VR_GRITO - a0) / maxf(a1 - a0, 1.0), 0.0, 1.0)
			tt += H[i - 1]
		# pouso (o de sempre: _follow_path): do último ponto até o lugar, freando, virado para `olhar`
		var pl := spot + Vector3.UP * hb
		var fo := Vector3(-sin(yaw_p), 0.0, -cos(yaw_p))
		var alto_pouso := (P[P.size() - 1] as Vector3).y - chao > 1.6
		var v1p := fo * 0.8 + Vector3(0, -0.4, 0) if not alto_pouso else fo * 0.45 + Vector3(0, -0.65, 0)
		var Lp := (P[P.size() - 1] as Vector3).distance_to(pl) * 1.25
		var t_pouso := clampf(2.0 * Lp / (Vn.length() + 0.9), 1.15, 1.9)
		var pouso := {"p0": P[P.size() - 1], "v0": Vn, "p1": pl, "v1": v1p, "T": t_pouso, "yaw": yaw_p}
		plano = {"seg": segs, "pouso": pouso, "i": 0, "t": 0.0, "tt": 0.0, "yaw0": yaw_, "hdep": hdep, "chao": chao, "O": O,
			"t_grito": (grito if grito > 0.0 else t_grito + 1.2) + VR_PRE, "grito": false, "fase": "voo", "it": it,
			"pre": VR_PRE, "pt": 0.0, "dvira": wrapf(hdep - yaw_, -PI, PI)}
		# confere a folga quadro a quadro (a orientação como _vr_tick e _follow_path vão fazer)
		var falta := _vr_conferir(plano, dono_c, obst)
		plano["folga"] = falta
		var pior := 0.0
		for f in falta:
			pior = maxf(pior, float(f[2]))
		if pior < melhor_f:
			melhor_f = pior
			melhor = plano
		if falta.is_empty():
			break
		# corrige onde faltou. Perto do dono: a decolagem sai mais para fora; na volta os dois pontos do trecho vão um
		# pouco para fora e recolhem mais as asas (subir não adianta: por cima da cabeça dele sai da tela); o pouso vem
		# mais de fora. Perto dos outros (parceiros, águias): passa por cima.
		for f in falta:
			var si: int = f[0]
			var do_dono: bool = f[1]
			if si <= 1:
				if do_dono:
					k0_out = minf(1.6, k0_out + 0.15)
				else:
					k0_y = minf(VR_ALTO, k0_y + 0.3)
			elif si >= segs.size():
				if do_dono:
					kl_out = minf(1.6, kl_out + 0.2)        # vem mais de fora e mais reto para o lugar (asas longe do dono)
				else:
					kl_y = minf(VR_ALTO, kl_y + 0.3)        # por cima de quem está no caminho
					kl_lat = maxf(0.0, kl_lat * 0.6)
			else:
				for j in [si - 2, si - 1]:
					if j <= 0:
						if do_dono:
							k0_out = minf(1.6, k0_out + 0.1)
						else:
							k0_y = minf(VR_ALTO, k0_y + 0.25)
						continue
					if j >= K.size() - 1:
						if do_dono:
							kl_out = minf(1.6, kl_out + 0.15)
						else:
							kl_y = minf(VR_ALTO, kl_y + 0.25)
						continue
					var ang: float = K[j][3]
					var add: Vector2 = ext.get(ang, Vector2.ZERO)
					if do_dono:
						add.y = minf(add.y + 0.12, 0.5)
						dob_add[ang] = minf(float(dob_add.get(ang, 0.0)) + 0.1, 0.3)
					else:
						add.x = minf(add.x + 0.25, VR_ALTO - 1.0)
					ext[ang] = add
	return melhor

## o corpo do dono para a folga das asas: duas cápsulas finas lado a lado (ombros/braços dos lados, fino na frente e
## atrás) — [pés, raio, altura]
static func _dono_caps(O: Vector3, rt: Vector3) -> Array:
	return [[O + rt * 0.12, 0.22, 1.85], [O - rt * 0.12, 0.22, 1.85]]

## puxa um ponto do voo para dentro da área livre da tela: sem o menu da esquerda e os botões da direita (~250 px de
## 1600x720 de cada lado), nem a barra de cima (~60 px); com margem para as asas abertas. Atrás (frente = false): nunca
## mais perto da câmera que o dono + 0,9 m. Do lado e na frente do dono (frente = true): até 1,8 m da câmera, com a margem
## das asas meio recolhidas, e na frente dele sempre abaixo do queixo (o rosto dele nunca fica tampado)
func _vr_na_tela(p: Vector3, cam: Camera3D, frente := false, cima := 0.55, env := -1.0) -> Vector3:
	if cam == null or not is_inside_tree():
		return p
	var vs := get_viewport().get_visible_rect().size
	if vs.x < 10.0 or vs.y < 10.0:
		return p
	var ct := cam.global_transform
	var l: Vector3 = ct.affine_inverse() * p          # (a câmera olha para -z)
	var o_d := 3.0
	var queixo := Vector3.INF
	var dn = dono.call() if dono.is_valid() else null
	if dn is Node3D:
		o_d = -(ct.affine_inverse() * (dn as Node3D).global_position).z
		queixo = ct.affine_inverse() * ((dn as Node3D).global_position + Vector3.UP * 1.42)
	if frente:
		l.z = minf(l.z, -1.8)                          # (não chega perto demais da câmera)
	else:
		l.z = minf(l.z, -(o_d + 0.9))                  # atrás do dono (e longe da câmera)
	var dz := -l.z
	var th := tan(deg_to_rad(cam.fov) * 0.5)
	var asp := maxf(vs.x / vs.y, 1.6)                  # (paisagem; sem janela de verdade: 16:10)
	var hx := dz * th * asp                            # meia largura do quadro nessa distância (m)
	var nx := 1.0 - 2.0 * 300.0 / (720.0 * asp)        # à esquerda: o menu (até ~240 px; a curva estufa e a ponta da asa passa)
	var nxd := 1.0 - 2.0 * 170.0 / (720.0 * asp)       # à direita: as vagas da equipe começam em ~1508 px
	# (com a envergadura que ela vai ter ali, se der: as pontas das asas não entram nos botões do lado)
	var em := env * 0.95 if env >= 0.0 else ENV * (0.55 if frente else 0.95)
	l.x = clampf(l.x, -maxf(0.2, nx * hx - em), maxf(0.2, nxd * hx - em))
	var ym := (1.0 - 2.0 * 60.0 / 720.0) * dz * th - cima
	l.y = minf(l.y, ym)
	# embaixo: os botões de baixo (modo de jogo e SALAS à esquerda até y ~500, as abas à direita até ~625): a águia
	# inteira (~0,35 m abaixo do centro, com a asa de baixo na curva) acima deles
	var yb := -((495.0 if l.x < 0.0 else 620.0) - 360.0) / 360.0 * dz * th + 0.35
	l.y = maxf(l.y, yb)
	if frente and queixo != Vector3.INF and dz < o_d and queixo.z < -0.5:
		# na frente do dono: a águia (com as asas meio recolhidas) fica toda abaixo da linha câmera -> queixo dele
		l.y = minf(l.y, queixo.y * dz / -queixo.z - 0.3)
	return ct * l

## para onde ela fica virada no pouso (freando de asas abertas): `olhar`, ou o mais perto dele com as asas longe do
## dono e dos outros (depois de dobrar as asas ela vira nos pés para `olhar`)
func _vr_yaw_pouso(p: Vector3, dono_c: Array, obst: Array) -> float:
	var melhor := olhar
	var melhor_f := -INF
	for k in 25:
		for sd in ([1.0, -1.0] if k > 0 else [1.0]):
			var y := olhar + float(sd) * deg_to_rad(5.0 * k)
			var f := _vr_folga(p, y, 0.0, 0.8, 0.71, 0.45, dono_c, false) - float(VR_FOLGA_PERTO[3])
			if not obst.is_empty():
				f = minf(f, _vr_folga(p, y, 0.0, 0.8, 0.71, 0.45, obst) - VR_FOLGA)
			if f >= 0.0:
				return y
			if f > melhor_f:
				melhor_f = f
				melhor = y
	return melhor

## confere a folga do plano: [[segmento (o do pouso = segs.size()), foi o dono?, quanto faltou (m)], ...] onde faltou
func _vr_conferir(pl: Dictionary, dono_c: Array, obst: Array) -> Array:
	var out := []
	var segs: Array = pl.seg
	var n := segs.size()
	var yaw := float(pl.yaw0)
	var hdep := float(pl.hdep)
	for si in n + 1:
		var s: Dictionary = segs[si] if si < n else pl.pouso
		var k: int = int(s.get("k", 3))
		var pior_d := INF
		var pior_o := INF
		var ns := 14
		for j in ns + 1:
			var u := float(j) / ns
			var H := _herm(s, u)
			var p: Vector3 = H[0]
			var v: Vector3 = H[1]
			var a: Vector3 = H[2]
			var hv := atan2(-v.x, -v.z) if Vector2(v.x, v.z).length() > 0.3 else yaw
			var roll := 0.0
			var env := ENV
			var cima := 0.49
			var baixo := 0.36
			if k == 0:
				var pre := float(pl.get("pre", 0.0))
				yaw = float(pl.yaw0) + float(pl.get("dvira", wrapf(hdep - float(pl.yaw0), -PI, PI))) * smoothstep(0.0, pre + float(s.T), pre + u * float(s.T))
				env = _env_dobra(_vr_dob_pulo(u))
				cima = 0.12
				baixo = 0.12
			elif k == 1:
				var hs1 := Vector2(v.x, v.z).length()
				var hr1 := atan2(-v.x, -v.z) if hs1 > 0.02 else hdep
				yaw = lerp_angle(hdep, lerp_angle(hdep, hr1, smoothstep(0.15, 0.6, hs1)), smoothstep(0.0, 1.0, u))
				env = _env_dobra(VR_DOB_PULO * (1.0 - smoothstep(0.0, 0.35, u)))
			elif k == 2:
				yaw = hv
				roll = _vr_incl(clampf(atan2(-a.dot(Vector3(cos(yaw), 0.0, -sin(yaw))), 9.8) * VR_INCL, -VR_INCL_MAX, VR_INCL_MAX),
					p, yaw, pl.get("O", p)) * _vr_perfil(yaw)
				if float(s.asas) < 0.2 and float(s.get("asas1", 0.0)) < 0.2:
					cima = 0.14
					baixo = 0.16
				var dob := lerpf(float(s.get("dob0", 0.0)), float(s.get("dob1", 0.0)), smoothstep(0.0, 1.0, u))
				if dob > 0.02:
					# asas meio recolhidas (o rasante na frente do dono): mais curtas, um pouco mais altas e baixas
					var kd := clampf(dob / 0.35, 0.0, 1.0)
					env = _env_dobra(dob)
					cima = lerpf(cima, 0.22, kd)
					baixo = lerpf(baixo, 0.3, kd)
			else:
				var fl := smoothstep(0.55, 0.9, u)
				yaw = lerp_angle(hv, float(s.get("yaw", olhar)), fl)
				cima = 0.71
				baixo = 0.45
				env = 0.8
			pior_d = minf(pior_d, _vr_folga(p, yaw, roll, env, cima, baixo, dono_c, false))
			if not obst.is_empty():
				pior_o = minf(pior_o, _vr_folga(p, yaw, roll, env, cima, baixo, obst))
		var lim := float(VR_FOLGA_PERTO[clampi(k, 0, 3)])
		if pior_d < lim:
			out.append([si, true, lim - pior_d])
		elif pior_o < VR_FOLGA:
			out.append([si, false, VR_FOLGA - pior_o])
	return out

## um quadro do Voo Real: segue os segmentos e orienta o corpo (vira para onde voa, inclina nas curvas pela
## aceleração de lado, bico para cima subindo); no fim dos segmentos entra o pouso de sempre (St.LAND)
func _vr_tick(dt: float, d: Node3D) -> void:
	var pre := float(_vr.get("pre", 0.0))
	if float(_vr.get("pt", 0.0)) < pre:
		_vr_pulinho(dt, pre)
		return
	var segs: Array = _vr.seg
	var i: int = _vr.i
	var t: float = float(_vr.t) + dt
	_vr.tt = float(_vr.tt) + dt
	while i < segs.size() and t >= float(segs[i].T):
		t -= float(segs[i].T)
		i += 1
	_vr.i = i
	_vr.t = t
	if i >= segs.size():
		_vr_pousar(d, t)
		return
	var s: Dictionary = segs[i]
	var u := t / float(s.T)
	var H := _herm(s, u)
	var pos: Vector3 = H[0]
	vel = H[1]
	var acc: Vector3 = H[2]
	var k: int = s.k
	var hs := Vector2(vel.x, vel.z).length()
	var hv := atan2(-vel.x, -vel.z) if hs > 0.3 else yaw_
	var r_voo := clampf(atan2(-acc.dot(Vector3(cos(yaw_), 0.0, -sin(yaw_))), 9.8) * VR_INCL, -VR_INCL_MAX, VR_INCL_MAX)
	var p_voo := clampf(atan2(vel.y, maxf(hs, 1.5)) * 0.55, -0.35, 0.4)
	if k == 0:
		# pulinho virando de costas para o dono, asas ainda dobradas; as pernas esticam empurrando o chão
		st = St.TAKEOFF
		yaw_ = _vr_vira(pre + t)
		fold_ = _vr_dob_pulo(u)                                    # as asas abrem no pulo, de uma vez e já batendo
		amp = move_toward(amp, smoothstep(0.55, 0.95, u), dt * 6.0)
		leg_ = LEG_UP - smoothstep(0.0, 1.0, u)
		pitch_ = lerpf(pitch_, 0.15 * u, minf(1.0, dt * 8.0))
		roll_ = lerpf(roll_, 0.0, minf(1.0, dt * 8.0))
		bank_rig = 1.0
	elif k == 1:
		# arranque: abre as asas, bate forte e sobe; as pernas recolhem
		st = St.TAKEOFF
		var hr := atan2(-vel.x, -vel.z) if hs > 0.02 else float(_vr.hdep)
		var hk := lerp_angle(float(_vr.hdep), hr, smoothstep(0.15, 0.6, hs))
		var y1 := lerp_angle(float(_vr.hdep), hk, smoothstep(0.0, 1.0, u))
		yaw_ += clampf(wrapf(y1 - yaw_, -PI, PI), -3.5 * dt, 3.5 * dt)   # (no máximo ~200°/s: sem tranco)
		fold_ = VR_DOB_PULO * (1.0 - smoothstep(0.0, 0.35, u))
		amp = move_toward(amp, 1.0, dt * 6.0)
		leg_ = 1.0 - smoothstep(0.0, 0.8, u)
		pitch_ = lerpf(pitch_, lerpf(0.3, p_voo, smoothstep(0.5, 1.0, u)), minf(1.0, dt * 6.0))
		roll_ = lerpf(roll_, r_voo * smoothstep(0.3, 1.0, u), minf(1.0, dt * 5.0))
		_vr_roll = roll_
		bank_rig = 1.0
	else:
		st = St.FLY
		bank_rig = VR_RIG_INCL
		yaw_ = lerp_angle(yaw_, hv, minf(1.0, dt * 8.0))
		_vr_roll = lerpf(_vr_roll, _vr_incl(r_voo, pos, yaw_, _vr.get("O", d.global_position)), minf(1.0, dt * 4.0))
		roll_ = _vr_roll * _vr_perfil(yaw_)    # (de perfil inclina menos na hora, sem atrasar a inclinação do resto da volta)
		pitch_ = lerpf(pitch_, p_voo, minf(1.0, dt * 4.0))
		# asas: abertas, ou meio recolhidas no rasante (a dobra marcada nos pontos, macia entre eles)
		var dob := lerpf(float(s.get("dob0", 0.0)), float(s.get("dob1", 0.0)), smoothstep(0.0, 1.0, u))
		fold_ = move_toward(fold_, dob, dt * 2.5)
		leg_ = move_toward(leg_, TUCK, dt * 3.0)
		# batida: a força marcada no ponto (no fim do trecho já vai para a do próximo)
		var a_to := lerpf(float(s.asas), float(s.get("asas1", s.asas)), smoothstep(0.7, 1.0, u))
		amp = move_toward(amp, a_to, dt * 2.2)
	flare_ = move_toward(flare_, 0.0, dt * 4.0)
	if k == 0:
		head_ = lerpf(head_, _vr_cabeca(pre + t), minf(1.0, dt * 8.0))   # a cabeça vai na frente da virada
	else:
		head_ = lerpf(head_, 0.0, minf(1.0, dt * 5.0))
	if k <= 1:
		pos.y = maxf(pos.y, float(_vr.chao) - _feet_y() * ESC)   # o pé nunca entra no chão (empurrando)
	global_position = pos
	if not bool(_vr.grito) and float(_vr.tt) >= float(_vr.t_grito):
		_vr.grito = true
		_play("grito", 0.96)

## antes do pulo: um pulinho no lugar (~7 cm) já virando; as asas dão uma abertinha para equilibrar, o corpo inclina
## para o lado da virada e a cabeça vai na frente. A virada continua no pulo e acaba antes de as asas abrirem
func _vr_pulinho(dt: float, pre: float) -> void:
	var pt := float(_vr.pt) + dt
	_vr.pt = pt
	_vr.tt = float(_vr.tt) + dt
	var u := clampf(pt / pre, 0.0, 1.0)
	var b := sin(PI * u)
	st = St.TAKEOFF
	yaw_ = _vr_vira(pt)
	fold_ = 1.0
	amp = move_toward(amp, 0.0, dt * 4.0)
	leg_ = LEG_UP - 0.3 * b
	pitch_ = lerpf(pitch_, 0.06 * b, minf(1.0, dt * 8.0))
	roll_ = 0.12 * b * signf(float(_vr.dvira))
	flare_ = move_toward(flare_, 0.0, dt * 4.0)
	head_ = lerpf(head_, _vr_cabeca(pt), minf(1.0, dt * 8.0))
	vel = Vector3.ZERO
	var pos: Vector3 = ((_vr.seg as Array)[0].p0 as Vector3) + Vector3.UP * (0.07 * b * b)
	pos.y = maxf(pos.y, float(_vr.chao) - _feet_y() * ESC)
	global_position = pos
	if pt >= pre:
		_vr.t = pt - pre               # (o resto deste quadro já conta no pulo)
		_play("decolar")

## a virada da decolagem (do pulinho até o fim do pulo, macia): yaw no tempo `tau` desde o começo do Voo Real
func _vr_vira(tau: float) -> float:
	var T := float(_vr.get("pre", 0.0)) + float((_vr.seg as Array)[0].T)
	return float(_vr.yaw0) + float(_vr.get("dvira", 0.0)) * smoothstep(0.0, T, tau)

## a cabeça um pouco na frente da virada (o quanto ainda falta virar), voltando ao meio no fim
func _vr_cabeca(tau: float) -> float:
	var T := float(_vr.get("pre", 0.0)) + float((_vr.seg as Array)[0].T)
	return clampf(float(_vr.get("dvira", 0.0)) * (1.0 - smoothstep(0.0, T, tau)) * 0.4, -0.7, 0.7)

## acabou a volta: o pouso de sempre até o lugar (que pode ter mudado no caminho), virada para `olhar`
func _vr_pousar(d: Node3D, resto: float) -> void:
	_vr.fase = "pouso"
	_pouso_ir(d, _vr.pouso, resto)

## o pouso de sempre (St.LAND: freando, os pés plantados no lugar — que pode ter mudado no caminho) a partir de
## P {p0, v0, v1, T, yaw}
func _pouso_ir(d: Node3D, P: Dictionary, resto: float) -> void:
	var p1 := _lugar(d) + Vector3(0, -_pes_pousada * ESC, 0)
	_path = {"p0": P.p0, "v0": P.v0, "p1": p1, "v1": P.v1, "T": P.T, "t": 0.0, "land": true, "yaw": float(P.get("yaw", olhar)), "snd": false}
	global_position = P.p0
	vel = P.v0
	_land_at = d.global_position
	st = St.LAND
	var oft := _off_toque(float(_path.get("yaw", olhar)))
	_path["oft"] = oft
	_path["pf0"] = (P.p0 as Vector3) + oft
	_follow_path(resto, d.global_position)

# ---------------- SOMBRA ----------------
func _sombra_fazer() -> void:
	if _sombra_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 1.0), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_sombra_tex = gt
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.albedo_texture = _sombra_tex
	m.albedo_color = Color(1, 1, 1, SOMBRA_A)
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	_sombra = MeshInstance3D.new()
	_sombra.name = "Sombra"
	_sombra.mesh = pm
	_sombra.material_override = m
	_sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sombra.top_level = true           # no chão, sem girar/inclinar com o corpo (some junto com ela)
	_sombra_mat = m
	add_child(_sombra)

## a sombra embaixo dela no chão: o tamanho da pousada (asas abertas: a envergadura), mais fraca e maior quanto mais alto
func _sombra_tick(chao: float) -> void:
	if _sombra == null:
		return
	var h := maxf(0.0, global_position.y - chao + _pes_pousada * ESC)
	var k := clampf(1.0 - h / SOMBRA_ALTO, 0.0, 1.0)
	var a := SOMBRA_A * pow(k, 1.3)
	if absf(a - _sombra_a) > 0.004:
		_sombra_a = a
		_sombra_mat.albedo_color = Color(1, 1, 1, a)
	_sombra.visible = a > 0.005
	if not _sombra.visible:
		return
	var abre := 1.0 - fold_
	var cresce := 1.0 + h * 0.3
	var sc := Vector3((0.5 + 1.0 * abre) * cresce, 1.0, (0.62 + 0.12 * abre) * cresce)
	_sombra.global_transform = Transform3D(Basis(Vector3.UP, yaw_) * Basis.from_scale(sc), Vector3(global_position.x, chao + 0.015, global_position.z))
