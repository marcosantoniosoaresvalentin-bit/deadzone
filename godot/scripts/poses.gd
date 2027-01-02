## POSES do Deadzone — animações feitas aqui, osso por osso (nada copiado de outro jogo):
## deitar/rastejar/levantar, agachar/andar agachado, pulo (impulso, no ar, aterrissagem), andar e correr.
##
## Cada pose é descrita no espaço do personagem em pé, de frente para +Z (esquerda = +X, cima = +Y):
##   lay   = quanto o corpo gira para a frente até ficar deitado (0 = em pé, 90 = deitado de bruços)
##   hip   = altura do quadril (fração da altura do corpo)
##   bend  = o tronco arqueia para trás (apoiado nos cotovelos), neck/head = cabeça levantada olhando à frente
##   sway/roll = o quadril balança e gira durante o rastejar; twist = o peito compensa
##   la/lf/lh, ra/rf/rh = direção do braço, antebraço e mão (esquerda/direita)
##   lu/ll/lt, ru/rl/rt = direção da coxa, canela e pé
##   lfoot/rfoot (opcional) = onde o pé fica (lado, altura, frente; em fração da altura do corpo, a partir
##       do lugar do pé em pé): a perna é calculada (IK) para o pé ficar ali, apoiado no chão mesmo com o
##       quadril baixo — usado no agachar, andar agachado e aterrissagem; aí lt/rt dizem só para onde o pé
##       aponta e lheel/rheel (graus) quanto o calcanhar sobe (0 = sola inteira no chão)
## As direções são do mundo do personagem (o chão está em -Y, a frente em +Z).
##
## Clipes: GoProne (deita: ajoelha, apoia as mãos e desce), ProneIdle (deitado respirando),
## ProneCrawl (rastejar: cotovelo e joelho opostos puxam o corpo), GetUp (levanta),
## CrouchIdle / CrouchWalk (agachado parado / andando), JumpUp (impulso), JumpAir (no ar), Land (aterrissagem),
## Walk / Run (andar / correr, com os pés presos no chão; substituem os de animação pronta),
## FreeFall / FreeDive (queda livre de barriga / mergulho), ChuteHang / ChuteL / ChuteR / ChuteBrake (no paraquedas),
## WingOpen / WingGlide / WingL / WingR / WingDive / WingBrake / WingFlare / WingLand (asa de planar: abrir, planar,
## curvas, mergulho, frear, chegando no chão e o pouso de três apoios),
## SwimIdle / Swim / SwimUnder / SwimDown / SwimUp (boiando, crawl, nado de peito embaixo d'água, mergulhando, subindo),
## TireChange (ajoelhado trocando o pneu do carro).
extends RefCounted

const FPS := 30.0
const ANKLE_MIN := 1.501     # 86 graus: o máximo que o tornozelo dobra (canela x pé) agachado
const HEEL_MAX := 0.96       # 55 graus: o máximo que o calcanhar sobe (na ponta do pé)
const HEEL_DN := 11.4        # calcanhar: quanto fica abaixo do tornozelo (unidades do esqueleto)
const HEEL_BK := 5.0         # e quanto fica atrás dele

static var _D
static var _l0t: Dictionary
static var _base: Quaternion
static var _skel_rot: Quaternion
static var _hips0 := Vector3.ZERO
static var _ground := 0.0
static var _H := 1.0
static var _hipref := 0.0
static var _stand_hip := 0.54   # altura do quadril em pé (fração de _H), medida no build
static var _footref := {}     # lado -> posição do tornozelo em pé
static var _len1 := {}        # lado -> comprimento da coxa
static var _len2 := {}        # lado -> comprimento da canela
static var _foot_rot := {}    # lado -> giro do pé em pé (sola reta no chão)
static var _toe_rot := {}     # lado -> giro dos dedos em pé
static var _toe_dir := {}     # lado -> direção tornozelo -> dedos em pé
static var _foot_len := {}    # lado -> distância tornozelo -> dedos
static var _fing := {}         # dedo -> [eixo de dobrar (no osso pai), junta 1..3, polegar?]
static var _hipj := {}         # lado -> articulação do quadril na pose de referência
static var _unit := 0.01       # metros por unidade do esqueleto (a passada bate com a velocidade do jogo)
## personagem feminina (meta "ch" = "f" na raiz): o mesmo esqueleto e as mesmas poses do masculino; só muda o que
## depende do corpo dela (medido no build: calcanhar, quadril, braços que não entram no quadril/peito) e o andar/correr
## próprio (GAITS_F). Com o masculino estes valores são as constantes de sempre (nada muda nele).
static var _fem := false
static var _heel_dn := HEEL_DN
static var _heel_bk := HEEL_BK
static var _rapel_q0 := 0.8981

# ---------------- poses ----------------
static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## de pé (parecida com a referência: braços para baixo, pés para a frente)
static func stand() -> Dictionary:
	return {"lay": 0.0, "hip": -1.0, "bend": 0.0, "neck": 0.0, "head": 0.0, "sway": 0.0, "roll": 0.0, "twist": 0.0,
		"la": _v(0.16, -1, 0.02), "lf": _v(0.08, -1, 0.12), "lh": _v(0.05, -1, 0.1),
		"ra": _v(-0.16, -1, 0.02), "rf": _v(-0.08, -1, 0.12), "rh": _v(-0.05, -1, 0.1),
		"lu": _v(0.06, -1, 0.0), "ll": _v(0.04, -1, -0.03), "lt": _v(0.05, -0.35, 1),
		"ru": _v(-0.06, -1, 0.0), "rl": _v(-0.04, -1, -0.03), "rt": _v(-0.05, -0.35, 1)}

## ajoelhando: joelho direito no chão, esquerdo dobrado à frente, tronco inclinado, mãos descendo
static func kneel() -> Dictionary:
	return {"lay": 28.0, "hip": 0.30, "bend": -6.0, "neck": 6.0, "head": 8.0, "sway": 4.0, "roll": 0.0, "twist": 0.0,
		"la": _v(0.25, -0.9, 0.35), "lf": _v(0.15, -0.95, 0.3), "lh": _v(0.1, -0.9, 0.4),
		"ra": _v(-0.25, -0.9, 0.35), "rf": _v(-0.15, -0.95, 0.3), "rh": _v(-0.1, -0.9, 0.4),
		"lu": _v(0.18, -0.25, 0.95), "ll": _v(0.12, -1, 0.05), "lt": _v(0.05, -0.2, 1),
		"ru": _v(-0.14, -0.95, -0.25), "rl": _v(-0.1, -0.12, -1), "rt": _v(-0.05, -0.6, -0.8)}

## de quatro: mãos e joelhos no chão, corpo indo para a frente
static func hands() -> Dictionary:
	return {"lay": 62.0, "hip": 0.24, "bend": -4.0, "neck": 18.0, "head": 16.0, "sway": 0.0, "roll": 0.0, "twist": 0.0,
		"la": _v(0.2, -0.95, 0.25), "lf": _v(0.12, -0.97, 0.2), "lh": _v(0.05, -0.2, 1),
		"ra": _v(-0.2, -0.95, 0.25), "rf": _v(-0.12, -0.97, 0.2), "rh": _v(-0.05, -0.2, 1),
		"lu": _v(0.12, -0.75, -0.65), "ll": _v(0.1, -0.08, -1), "lt": _v(0.0, -0.6, -0.8),
		"ru": _v(-0.12, -0.75, -0.65), "rl": _v(-0.1, -0.08, -1), "rt": _v(0.0, -0.6, -0.8)}

## deitado de bruços, apoiado nos cotovelos, cabeça erguida olhando à frente
static func prone() -> Dictionary:
	return {"lay": 80.0, "hip": 0.115, "bend": -14.0, "neck": 30.0, "head": 26.0, "sway": 0.0, "roll": 0.0, "twist": 0.0,
		"la": _v(0.38, -0.84, 0.38), "lf": _v(-0.32, -0.08, 0.94), "lh": _v(-0.25, -0.3, 0.92),
		"ra": _v(-0.38, -0.84, 0.38), "rf": _v(0.32, -0.08, 0.94), "rh": _v(0.25, -0.3, 0.92),
		"lu": _v(0.11, -0.27, -0.95), "ll": _v(0.13, -0.03, -1), "lt": _v(0.05, -0.55, -0.83),
		"ru": _v(-0.11, -0.27, -0.95), "rl": _v(-0.13, -0.03, -1), "rt": _v(-0.05, -0.55, -0.83)}

## um quadro do rastejar (ph 0..1): braço esquerdo + perna direita avançam juntos, depois o outro lado
static func crawl(ph: float) -> Dictionary:
	var P := prone()
	var a := TAU * ph
	var s := sin(a)
	var L := 0.5 + 0.5 * s          # esquerda avançando
	var R := 1.0 - L
	var liftL := maxf(0.0, cos(a)) * 0.35          # braço sobe do chão enquanto vai à frente
	var liftR := maxf(0.0, -cos(a)) * 0.35
	P.sway = 7.0 * s
	P.roll = 6.0 * s
	P.twist = -5.0 * s
	P.hip = 0.115 + 0.012 * absf(s)
	P.bend = -14.0 - 3.0 * absf(s)
	P.head = 26.0 + 2.0 * absf(s)
	# braços: o cotovelo vai à frente, apoia e puxa o corpo
	P.la = _v(0.36, -0.84, 0.38).lerp(_v(0.26, -0.42 + liftL, 0.88), L)
	P.lf = _v(-0.32, -0.08, 0.94).lerp(_v(-0.18, -0.12 + liftL * 0.5, 0.98), L)
	P.lh = _v(-0.25, -0.3, 0.92).lerp(_v(-0.15, -0.35, 0.92), L)
	P.ra = _v(-0.36, -0.84, 0.38).lerp(_v(-0.26, -0.42 + liftR, 0.88), R)
	P.rf = _v(0.32, -0.08, 0.94).lerp(_v(0.18, -0.12 + liftR * 0.5, 0.98), R)
	P.rh = _v(0.25, -0.3, 0.92).lerp(_v(0.15, -0.35, 0.92), R)
	# pernas: o joelho do lado oposto sobe pela lateral e o pé empurra o chão
	P.ru = _v(-0.11, -0.27, -0.95).lerp(_v(-0.86, -0.16, -0.32), L)
	P.rl = _v(-0.13, -0.03, -1).lerp(_v(0.32, -0.06, -0.95), L)
	P.rt = _v(-0.05, -0.55, -0.83).lerp(_v(0.55, -0.45, -0.7), L)
	P.lu = _v(0.11, -0.27, -0.95).lerp(_v(0.86, -0.16, -0.32), R)
	P.ll = _v(0.13, -0.03, -1).lerp(_v(-0.32, -0.06, -0.95), R)
	P.lt = _v(0.05, -0.55, -0.83).lerp(_v(-0.55, -0.45, -0.7), R)
	return P

# ---------------- EMOTES ----------------
## Cada emote é uma função de pose (u 0..1) e um tempo; para criar outro emote: escrever a função e pôr em
## EMOTE_CLIPS (o resto — roda de emotes, objeto na mão, rede — já funciona sozinho; ver scripts/emotes.gd).
const VEM_LEN := 3.6           # "Vem!" (provocação)
const EMOTE_CLIPS := {"Emote_Vem": [VEM_LEN, "vem"]}
## gestos da temporada 1: cada um no seu arquivo scripts/gestos/<id>.gd (CLIP, LEN, pose(u) e, se tiver objeto,
## OBJ para scripts/gesto_obj.gd); entram nas animações prontas junto com o resto (tools/bake_anims.gd)
const GESTOS := ["esperando", "chora_nao", "gargalhada", "pistoleiro", "samurai", "campeao", "bandeira", "passinho",
	"robo", "guitarra"]
static var so_gestos: Array = []      # ferramenta de teste: monta só estes gestos (nada mais), para ver mais rápido

static func _gesto_clip(lib: AnimationLibrary, gid: String, root: Node3D, skel: Skeleton3D) -> void:
	var G = load("res://scripts/gestos/%s.gd" % gid)
	if G == null or not (G as GDScript).can_instantiate():
		push_error("gesto sem script: " + gid)
		return
	# (feminina) onde as mãos seguram objeto o ajuste dos braços não tira o punho do lugar
	_clr_pega = (G as GDScript).get_script_constant_map().get("PEGA", [])
	_clip(lib, String(G.CLIP), float(G.LEN), false, func(u): return G.pose(u), root, skel)
	_clr_pega = []

static func emote_pose(name: String, u: float) -> Dictionary:
	match name:
		"Emote_Vem":
			return vem(u)
	return stand()

## "Vem!" (provocação, 3,6 s): ergue o queixo e joga o peso numa perna; a mão direita vai à frente com a palma para
## cima e os dedos chamam duas vezes; a esquerda junta e as duas mãos chamam com o antebraço, o peito indo à frente;
## abre os braços com as palmas para cima ("pode vir") balançando a cabeça e volta para a pose parada
const _VEM_ABERTA := [0.12, 0.04, 0.05, 0.08, 0.12]       # dedos esticados (polegar, indicador, médio, anelar, mínimo)
const _VEM_FECHA := [0.35, 0.92, 0.95, 0.95, 0.92]        # dedos dobrados chamando
static func vem(u: float) -> Dictionary:
	var t := u * VEM_LEN
	var B := idle_base()
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	B["eyes"] = Vector2.ZERO
	B["roll"] = 0.0
	# postura: queixo para cima, peito aberto, peso na perna direita
	var P1 := B.duplicate()
	P1.bend = -5.0
	P1.neck = 2.0
	P1.head = 7.0
	P1.hx = -0.018
	P1.roll = 1.5
	P1.eyes = Vector2(0, -4)
	P1.ra = _v(-0.2, -0.95, 0.2); P1.rf = _v(-0.05, -0.55, 0.85); P1.rh = _v(-0.03, -0.45, 0.9)
	P1.rtw = 45.0
	# mão direita à frente na altura do peito, palma para cima, dedos esticados
	var P2 := P1.duplicate()
	P2.twist = 8.0
	P2.ra = _v(-0.22, -0.74, 0.6); P2.rf = _v(0.1, 0.12, 1.0); P2.rh = _v(0.05, 0.22, 1.0)
	P2.rtw = 95.0
	P2.rfg = _VEM_ABERTA
	# as duas mãos à frente, palmas para cima, peito indo para a frente (cabeça continua erguida)
	var P3 := P2.duplicate()
	P3.twist = 0.0
	P3.hx = 0.0
	P3.roll = 0.0
	P3.bend = 3.0
	P3.neck = 3.0
	P3.head = 9.0
	P3.eyes = Vector2(0, -6)
	P3.ra = _v(-0.32, -0.74, 0.55); P3.rf = _v(-0.06, 0.06, 1.0); P3.rh = _v(-0.03, 0.18, 1.0)
	P3.la = _v(0.32, -0.74, 0.55); P3.lf = _v(0.06, 0.06, 1.0); P3.lh = _v(0.03, 0.18, 1.0)
	P3.ltw = 95.0
	P3.lfg = _VEM_ABERTA
	# braços abertos, palmas para cima e para a frente, peito aberto ("pode vir")
	var P4 := P3.duplicate()
	P4.bend = -4.0
	P4.head = 6.0
	P4.eyes = Vector2(0, -3)
	P4.ra = _v(-0.34, -0.89, 0.3); P4.rf = _v(-0.45, 0.06, 0.9); P4.rh = _v(-0.4, 0.16, 0.9)
	P4.la = _v(0.34, -0.89, 0.3); P4.lf = _v(0.45, 0.06, 0.9); P4.lh = _v(0.4, 0.16, 0.9)
	P4.rtw = 110.0
	P4.ltw = 110.0
	var keys := [[0.0, B], [0.3, P1], [0.6, P2], [1.4, P2], [1.7, P3], [2.5, P3], [2.78, P4], [3.3, P4], [VEM_LEN, B]]
	var P := _seq_t(keys, t)
	# dedos chamando duas vezes (só a direita), o punho dobra junto
	if t > 0.6 and t < 1.4:
		var c := 0.5 - 0.5 * cos(TAU * (t - 0.6) / 0.4)
		P.rfg = _lerp_arr(_VEM_ABERTA, _VEM_FECHA, c)
		P.rh = (P.rh as Vector3).lerp(_v(0.0, 0.8, 0.6), c * 0.8)
	# as duas mãos chamam com o antebraço (sobe e volta) e os dedos, o peito acompanha
	if t > 1.7 and t < 2.5:
		var c2 := 0.5 - 0.5 * cos(TAU * (t - 1.7) / 0.4)
		P.rfg = _lerp_arr(_VEM_ABERTA, _VEM_FECHA, c2)
		P.lfg = _lerp_arr(_VEM_ABERTA, _VEM_FECHA, c2)
		P.rf = (P.rf as Vector3).lerp(_v(-0.06, 0.7, 0.72), c2 * 0.85)
		P.lf = (P.lf as Vector3).lerp(_v(0.06, 0.7, 0.72), c2 * 0.85)
		P.rh = (P.rh as Vector3).lerp(_v(-0.03, 0.95, 0.3), c2 * 0.8)
		P.lh = (P.lh as Vector3).lerp(_v(0.03, 0.95, 0.3), c2 * 0.8)
		P.bend = float(P.bend) + 2.5 * c2
	# balança a cabeça duas vezes ("não adianta"), com o queixo erguido
	if t > 2.62 and t < 3.36:
		var k := (t - 2.62) / 0.74
		P.hyaw = float(P.get("hyaw", 0.0)) + 13.0 * sin(TAU * 2.0 * k) * sin(PI * k)
	return P

static func _lerp_arr(a: Array, b: Array, t: float) -> Array:
	var o := []
	for i in a.size():
		o.append(lerpf(float(a[i]), float(b[i]), t))
	return o

## base do emote: em pé, peso nas duas pernas, braços soltos, dedos relaxados, olhar à frente
static func _emo_base() -> Dictionary:
	var P := stand()
	P.hip = -1.0
	P["hyaw"] = 0.0
	P["eyes"] = Vector2.ZERO
	P["rfg"] = [0.15, 0.2, 0.25, 0.3, 0.35]
	P["lfg"] = [0.15, 0.2, 0.25, 0.3, 0.35]
	P["hx"] = 0.0
	return P

## como _seq, mas com tempos em segundos
static func _seq_t(keys: Array, t: float) -> Dictionary:
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t <= b[0]:
			var k: float = (t - a[0]) / maxf(0.0001, b[0] - a[0])
			return _mix(a[1], b[1], smoothstep(0.0, 1.0, k))
	return keys[keys.size() - 1][1]

# ---------------- parado ----------------
## parado em pé (base): coluna reta e peito aberto sem ficar duro, joelhos soltos, pés um pouco afastados com as
## pontas para fora, braços soltos ao lado do corpo com o cotovelo levemente dobrado e os dedos meio fechados
static func idle_base() -> Dictionary:
	var P := stand_ik()
	P.bend = -2.5
	P.neck = -1.0
	P.head = 1.0
	P["hyaw"] = 0.0
	P["hx"] = 0.0
	P.hip = _stand_hip - 0.006                    # joelhos soltos (nada travado)
	P.la = _v(0.17, -1, 0.06); P.lf = _v(0.04, -1, 0.3); P.lh = _v(-0.01, -1, 0.26)
	P.ra = _v(-0.17, -1, 0.06); P.rf = _v(-0.04, -1, 0.3); P.rh = _v(0.01, -1, 0.26)
	P["lfg"] = [0.2, 0.25, 0.32, 0.38, 0.45]
	P["rfg"] = [0.2, 0.25, 0.32, 0.38, 0.45]
	P.lfoot = _v(0.036, 0.0, 0.014)
	P.rfoot = _v(-0.034, 0.0, -0.01)
	return P

## o que mexe sozinho em cima de qualquer pose parada (t em segundos; ciclo de 6 s):
## respiração (peito sobe e desce, ombros acompanham), o peso passa de uma perna para a outra,
## a cabeça olha um pouco em volta e os dedos se mexem
static func _alive(P: Dictionary, t: float) -> Dictionary:
	var b := sin(TAU * t / 3.0)                   # respiração (3 s)
	var w := sin(TAU * t / 6.0)                   # peso de um lado para o outro (6 s)
	P.bend = float(P.bend) - 0.9 * b
	P.neck = float(P.neck) + 0.4 * b
	P.hx = float(P.get("hx", 0.0)) + 0.016 * w
	P.roll = float(P.roll) - 1.5 * w
	P.hyaw = float(P.get("hyaw", 0.0)) + 4.0 * sin(TAU * t / 6.0 + 1.3)
	P.head = float(P.head) + 1.2 * sin(TAU * t / 3.0 + 0.6)
	for k in ["la", "ra"]:
		var sd := 1.0 if k == "la" else -1.0
		P[k] = (P[k] as Vector3) + _v(sd * 0.012 * b, 0.0, 0.0)
	for k in ["lfg", "rfg"]:
		if P.has(k):
			var fg: Array = (P[k] as Array).duplicate()
			for i in fg.size():
				fg[i] = float(fg[i]) + 0.05 * sin(TAU * t / 6.0 * 2.0 + float(i) * 0.7 + (0.0 if k == "lfg" else 2.0))
			P[k] = fg
	return P

## parado na partida (6 s, repete)
static func idle(u: float) -> Dictionary:
	return _alive(idle_base(), u * 6.0)

## parado no lobby (repete): além de respirar e mudar o peso, olha em volta, confere o relógio e solta os
## ombros, sempre voltando à pose base. maos: também esfrega as mãos (ciclo de 16 s, feminino); sem isso o
## ciclo tem 12 s (masculino; múltiplo dos 6 s da respiração e do peso, então a volta emenda sem tranco)
static func idle_lobby(u: float, maos := true) -> Dictionary:
	var t := u * (16.0 if maos else 12.0)
	var A := idle_base()
	var LL := A.duplicate()                       # olha para a esquerda
	LL.hyaw = 28.0; LL.head = 3.0; LL.twist = 4.0
	var LR := A.duplicate()                       # olha para a direita
	LR.hyaw = -24.0; LR.head = 0.0; LR.twist = -3.0
	var W := A.duplicate()                        # confere o relógio no pulso esquerdo
	W.la = _v(0.3, -0.7, 0.65); W.lf = _v(-0.62, 0.3, 0.72); W.lh = _v(-0.7, 0.25, 0.66)
	W.lfg = [0.3, 0.35, 0.45, 0.5, 0.55]
	W.head = -16.0; W.neck = -5.0; W.hyaw = 14.0; W.twist = 3.0
	var R := A.duplicate()                        # mãos juntas na frente da barriga (esfregando)
	R.la = _v(0.18, -0.8, 0.58); R.lf = _v(-0.45, 0.0, 0.89); R.lh = _v(-0.4, 0.05, 0.91)
	R.ra = _v(-0.18, -0.8, 0.58); R.rf = _v(0.45, 0.0, 0.89); R.rh = _v(0.4, 0.05, 0.91)
	R.lfg = [0.15, 0.1, 0.12, 0.15, 0.2]; R.rfg = [0.15, 0.1, 0.12, 0.15, 0.2]
	R.head = -6.0
	var S1 := A.duplicate()                       # solta os ombros: gira o tronco para um lado...
	S1.twist = 9.0; S1.bend = -4.0; S1.head = 4.0
	var S2 := A.duplicate()                       # ...e para o outro
	S2.twist = -9.0; S2.bend = -4.0; S2.head = 4.0
	var keys := [[0.0, A], [1.8, A], [2.6, LL], [3.4, LL], [4.4, LR], [5.1, LR], [5.9, A],
		[6.6, A], [7.4, W], [8.4, W], [9.1, A]]
	if maos:
		keys.append_array([[9.6, A], [10.3, R], [11.9, R], [12.6, A],
			[13.0, A], [13.7, S1], [14.4, S2], [15.1, A], [16.0, A]])
	else:
		keys.append_array([[9.6, A], [10.25, S1], [10.9, S2], [11.55, A], [12.0, A]])
	var P := _seq_t(keys, t)
	# esfregando as mãos: os antebraços vão e voltam rápido, em sentidos contrários
	if maos and t > 10.3 and t < 11.9:
		var k := smoothstep(10.3, 10.6, t) * (1.0 - smoothstep(11.6, 11.9, t))
		var r := sin((t - 10.3) * TAU * 2.2) * k
		P.lf = (P.lf as Vector3) + _v(0.0, 0.1 * r, 0.0)
		P.rf = (P.rf as Vector3) + _v(0.0, -0.1 * r, 0.0)
	# relógio: o punho gira um pouco enquanto olha
	if t > 7.4 and t < 8.4:
		P.lh = (P.lh as Vector3) + _v(0.0, 0.05 * sin((t - 7.4) * TAU), 0.0)
	return _alive(P, t)

# ---------------- caído (ferido) e reanimar ----------------
## caído ferido: de joelhos, apoiado na mão esquerda, a direita apertando a barriga, corpo torto para o lado
## do ferimento, cabeça baixa; a respiração é curta e pesada (ph 0..1)
static func down_idle(ph := 0.0) -> Dictionary:
	var P := hands()
	var b := sin(TAU * ph)
	P.lay = 42.0 + 1.5 * b
	P.hip = 0.27 + 0.004 * b
	P.bend = 10.0 + 2.0 * b
	P.neck = 2.0
	P.head = -6.0 + 2.0 * b
	P.roll = 9.0
	P.twist = -8.0
	P.sway = 6.0
	# braço esquerdo esticado, mão no chão segurando o peso
	P.la = _v(0.22, -0.95, 0.32)
	P.lf = _v(0.14, -0.97, 0.22)
	P.lh = _v(0.05, -0.2, 1)
	# mão direita apertando a barriga
	P.ra = _v(-0.25, -0.93, -0.05)
	P.rf = _v(0.75, -0.25, 0.6)
	P.rh = _v(0.9, -0.05, 0.4)
	# pernas: joelhos no chão, a direita um pouco mais aberta
	P.lu = _v(0.14, -0.95, -0.28)
	P.ru = _v(-0.2, -0.93, -0.3)
	P.ll = _v(0.1, -0.06, -1)
	P.rl = _v(-0.1, -0.06, -1)
	return P

## caído se arrastando de joelhos (ph 0..1): um joelho de cada vez vai à frente e a mão esquerda dá o passo;
## a direita continua no ferimento; o corpo balança de um lado para o outro, devagar e pesado
static func down_crawl(ph: float) -> Dictionary:
	var P := down_idle(ph * 2.0)
	var a := TAU * ph
	var s := sin(a)
	var c := cos(a)
	var L := 0.5 + 0.5 * s
	var R := 1.0 - L
	P.sway = 6.0 + 6.0 * s
	P.roll = 9.0 + 5.0 * s
	P.hip = 0.272 + 0.008 * absf(s)
	# joelhos: o da frente vem por baixo do quadril, o de trás fica esticado para trás
	P.lu = _v(0.14, -0.88, -0.45).lerp(_v(0.14, -0.96, 0.05), L)
	P.ru = _v(-0.2, -0.88, -0.45).lerp(_v(-0.2, -0.96, 0.05), R)
	P.ll = _v(0.1, -0.06, -1).lerp(_v(0.1, -0.15, -0.99), L)
	P.rl = _v(-0.1, -0.06, -1).lerp(_v(-0.1, -0.15, -0.99), R)
	# mão esquerda: sobe um pouco, vai à frente e apoia
	var lift := maxf(0.0, c) * 0.25
	P.la = _v(0.22, -0.95, 0.15).lerp(_v(0.22, -0.8 + lift, 0.55), L)
	P.lf = _v(0.14, -0.97, 0.12).lerp(_v(0.14, -0.85 + lift, 0.5), L)
	return P

## reanimando: ajoelhado do lado do parceiro, as duas mãos no peito dele, empurrando no ritmo (ph 0..1)
static func revive(ph := 0.0) -> Dictionary:
	var P := kneel()
	var p := maxf(0.0, sin(TAU * ph))
	P.lay = 34.0 + 6.0 * p
	P.hip = 0.3
	P.bend = -4.0
	P.neck = -4.0
	P.head = -10.0
	P.la = _v(0.16, -0.75, 0.65)
	P.lf = _v(-0.05, -0.85 - 0.1 * p, 0.5)
	P.lh = _v(-0.1, -0.9, 0.3)
	P.ra = _v(-0.16, -0.75, 0.65)
	P.rf = _v(0.05, -0.85 - 0.1 * p, 0.5)
	P.rh = _v(0.1, -0.9, 0.3)
	return P

## adrenalina (caído, levantando sozinho): ajoelhado na perna esquerda, o pé direito no chão à frente (a coxa direita
## quase deitada: é onde a caneta entra, por cima e por fora), o tronco um pouco para a frente e virado para a coxa,
## olhando para ela; a respiração é pesada (ph 0..1). Os braços daqui são só o descanso (a mão direita na coxa, a
## esquerda solta): no jogador e nos outros jogadores as mãos de verdade vêm de adren_anim.gd
static func adren_kneel(ph := 0.0) -> Dictionary:
	var P := kneel()
	var b := sin(TAU * ph)
	P.lay = 16.0 + 1.5 * b
	P.hip = 0.30 + 0.003 * b
	P.bend = 6.0 + 1.5 * b
	P.neck = -4.0
	P.head = -16.0 + 1.5 * b
	P.sway = -4.0
	P.roll = 0.0
	P.twist = -6.0
	P["hyaw"] = -10.0
	P.la = _v(0.22, -0.95, 0.12)
	P.lf = _v(0.1, -0.95, 0.3)
	P.lh = _v(0.05, -0.9, 0.4)
	P.ra = _v(-0.2, -0.9, 0.38)
	P.rf = _v(-0.08, -0.55, 0.83)
	P.rh = _v(-0.04, -0.45, 0.9)
	# joelho esquerdo no chão (a canela deitada para trás, os dedos do pé apoiados) e o pé direito plantado à frente
	P.lu = _v(0.14, -0.95, -0.25)
	P.ll = _v(0.1, -0.12, -1)
	P.lt = _v(0.05, -0.6, -0.8)
	P.ru = _v(-0.18, -0.25, 0.95)
	P.rl = _v(-0.12, -1, 0.05)
	P.rt = _v(-0.05, -0.2, 1)
	return P

## trocando o pneu do carro: ajoelhado de frente para a roda, tronco inclinado, olhando para as mãos; os braços vão
## para a roda e a mão direita gira apertando as porcas (no jogador as mãos vão para o pneu de verdade: gun.gd)
static func tire_change(ph := 0.0) -> Dictionary:
	var P := kneel()
	var s := sin(TAU * ph)
	var c := cos(TAU * ph)
	P.lay = 20.0 + 3.0 * maxf(0.0, s)
	P.hip = 0.3
	P.bend = -3.0
	P.neck = -2.0
	P.head = -14.0
	P.sway = 2.0
	P.la = _v(0.22, -0.55, 0.8)
	P.lf = _v(0.06, -0.3, 0.95)
	P.lh = _v(0.0, -0.15, 1)
	P.ra = _v(-0.2, -0.55 + 0.06 * s, 0.8)
	P.rf = _v(-0.06 + 0.12 * c, -0.3 + 0.16 * s, 0.93)
	P.rh = _v(0.05 * c, -0.15 + 0.1 * s, 1)
	return P

## de pé com as pernas calculadas (para misturar com as poses de agachar/aterrissar)
static func stand_ik() -> Dictionary:
	var P := stand()
	P.lfoot = _v(0, 0, 0)
	P.rfoot = _v(0, 0, 0)
	P.lheel = 0.0
	P.rheel = 0.0
	P.lt = _v(0.19, 0, 0.83)
	P.rt = _v(-0.19, 0, 0.83)
	return P

## agachado: quadril baixo, joelhos à frente, pé esquerdo à frente e calcanhar direito levantado,
## tronco inclinado, cabeça olhando à frente, braços prontos
static func crouch() -> Dictionary:
	var P := stand()
	P.lay = 18.0
	P.hip = 0.34
	P.bend = 9.0
	P.neck = 10.0
	P.head = 16.0
	# braços soltos ao lado do corpo, cotovelo um pouco dobrado (nada esticado para a frente)
	P.la = _v(0.2, -0.97, 0.1)
	P.lf = _v(0.1, -0.9, 0.42)
	P.lh = _v(0.06, -0.92, 0.4)
	P.ra = _v(-0.2, -0.97, 0.1)
	P.rf = _v(-0.1, -0.9, 0.42)
	P.rh = _v(-0.06, -0.92, 0.4)
	# pé esquerdo à frente com a sola inteira no chão; o direito atrás, na ponta do pé
	P.lfoot = _v(0.02, 0.0, 0.09)
	P.rfoot = _v(-0.02, 0.0, -0.06)
	P.lheel = 0.0
	P.rheel = 30.0
	P.lt = _v(0.12, 0, 1)
	P.rt = _v(-0.1, 0, 1)
	return P

## andando agachado (ph 0..1): passos curtos, pé sobe ao avançar, quadril balança, braços em contrapeso
static func crouch_walk(ph: float) -> Dictionary:
	var P := crouch()
	var a := TAU * ph
	var s := sin(a)
	var c := cos(a)
	var A := 0.16
	# o pé de apoio vai de trás para a frente; quando fica para trás o calcanhar sobe (impulso na ponta
	# do pé), depois ele sai do chão, passa à frente e pousa com a sola reta
	P.lfoot = _v(0.025, 0.05 * maxf(0.0, c), 0.02 + A * s)
	P.rfoot = _v(-0.025, 0.05 * maxf(0.0, -c), 0.02 - A * s)
	P.lheel = 32.0 * pow(maxf(0.0, -s), 1.5)
	P.rheel = 32.0 * pow(maxf(0.0, s), 1.5)
	P.lt = _v(0.1, 0, 1)
	P.rt = _v(-0.1, 0, 1)
	P.hip = 0.355 - 0.012 * cos(2.0 * a)
	P.lay = 20.0
	P.twist = 7.0 * s
	P.sway = -3.0 * s
	P.roll = 2.5 * s
	P.la = _v(0.2, -0.97, 0.1 - 0.28 * s)       # braços balançam de leve, ao contrário das pernas
	P.ra = _v(-0.2, -0.97, 0.1 + 0.28 * s)
	return P

# ---------------- andar e correr ----------------
## Andar e correr feitos aqui, passo a passo (nada de animação pronta). Um ciclo tem dois passos: o pé
## esquerdo encosta no chão em u = 0 e o direito em u = 0,5.
##  - apoio: o pé fica PRESO no chão (vai para trás em relação ao quadril na mesma velocidade do corpo,
##    então não escorrega). Andando: o calcanhar encosta com a ponta do pé levantada, a sola assenta,
##    o calcanhar sobe e a ponta empurra. Correndo: pousa com o meio do pé e empurra forte na ponta;
##  - balanço: o pé sai do chão, sobe (correndo o calcanhar vai perto do bumbum), passa à frente e pousa;
##  - quadril: sobe e desce só o que a perna alcança (andando fica mais baixo com os dois pés no chão;
##    correndo afunda no apoio e sobe no voo), gira e inclina com a passada e vai para o lado do pé de
##    apoio; o peito gira ao contrário do quadril;
##  - braços: balançam ao contrário das pernas; andando quase retos, correndo com o cotovelo dobrado
##    (a mão vai do quadril até a altura do peito, sem esticar o braço para a frente);
##  - cabeça firme, olhando para a frente.
## "v" é a velocidade (m/s) para a qual o ciclo foi feito: o jogo acelera/desacelera a animação para a
## velocidade real e os pés continuam presos no chão.
const GAITS := {
	"Walk": {"v": 1.6, "T": 0.96, "beta": 0.59, "zc": 0.33, "hs": -15.0, "flat": 0.1, "hoff": 0.33, "to": 48.0,
		"lift": 0.07, "lift_at": 0.3, "tan0": 0.8, "tan1": 0.8, "wid": -0.006, "toe": 0.12, "base": 0.012, "bob": 0.0,
		"lay": 3.0, "bend": 0.0, "neck": 1.5, "head": 1.0, "pyaw": 4.5, "chest": 0.7, "roll": 3.0, "hx": 0.016,
		"arm": 16.0, "elb": 14.0, "elb_k": 0.35, "ax": 0.1, "fx": 0.07, "cross": 0.0, "lag": 0.04, "wrist": 6.0, "fist": 0.3},
	"Run": {"v": 6.2, "T": 0.64, "beta": 0.23, "zc": 0.31, "hs": -4.0, "flat": 0.04, "hoff": 0.1, "to": 55.0,
		"lift": 0.34, "lift_at": 0.25, "tan0": 0.45, "tan1": 0.4, "wid": -0.016, "toe": 0.07, "base": 0.035, "bob": 0.04,
		"lay": 11.0, "bend": -2.0, "neck": 7.0, "head": 5.0, "pyaw": 8.0, "chest": 0.9, "roll": 3.5, "hx": 0.007,
		"arm": 35.0, "elb": 85.0, "elb_k": 0.3, "ax": 0.13, "fx": 0.04, "cross": 0.2, "lag": 0.05, "wrist": 0.0, "fist": 1.0},
}
## andar e correr da FEMININA: a mesma velocidade, o mesmo tempo de ciclo e o mesmo apoio (v, T, beta) do masculino, então
## a passada no chão, o som dos passos (u = 0 e 0,5), a troca andar/correr e os bots/jogadores da rede continuam iguais;
## só muda o jeito: os pés pisam quase na linha do meio ("track" = meia distância entre os pés, m) e o pé que passa abre
## um pouco para não bater no outro ("out", m); o quadril gira e balança mais e os ombros ficam nivelados ("sroll" =
## quanto o peito desfaz a inclinação do quadril); braços leves e perto do corpo (correndo, cotovelos mais dobrados e as
## mãos cruzando um pouco na frente do peito). Só as chaves daqui trocam; o resto vem de GAITS.
const GAITS_F := {
	"Walk": {"track": 0.05, "out": 0.018, "toe": 0.08, "pyaw": 8.5, "chest": 0.4, "roll": 4.5, "sroll": 0.75, "hx": 0.026,
		"lay": 2.0, "bend": -1.5, "neck": 1.0, "head": 1.5, "arm": 13.0, "elb": 18.0, "elb_k": 0.4, "ax": 0.1, "fx": 0.16,
		"cross": 0.0, "wrist": 9.0, "fist": 0.22},
	"Run": {"track": 0.042, "out": 0.02, "toe": 0.05, "lift": 0.35, "pyaw": 12.0, "chest": 0.5, "roll": 5.0, "sroll": 0.75,
		"hx": 0.016, "lay": 8.5, "bend": -3.5, "neck": 4.5, "head": 3.5, "arm": 27.0, "elb": 96.0, "elb_k": 0.3, "ax": 0.1,
		"fx": 0.02, "cross": 0.34, "wrist": 10.0, "fist": 0.5},
}
## andar mirando (passo tático): joelhos dobrados, passos curtos, tronco firme, sem balançar os braços
## (os braços ficam na arma). "dir" = (lado, frente) do passo: x + = para a esquerda do personagem;
## "stag" afasta um pé para a frente e o outro para trás (de lado as pernas não se cruzam).
## Para trás é o andar para a frente tocado ao contrário: pisa com a ponta primeiro, como de verdade.
const AIM_GAITS := {
	"AimWalkF": {"v": 1.1, "T": 0.84, "beta": 0.62, "zc": 0.24, "hs": -9.0, "flat": 0.12, "hoff": 0.38, "to": 30.0,
		"lift": 0.055, "lift_at": 0.35, "tan0": 0.8, "tan1": 0.8, "wid": 0.035, "toe": 0.14, "base": 0.05, "bob": 0.0,
		"lay": 7.0, "bend": 2.0, "neck": -4.0, "head": -3.0, "pyaw": 2.0, "chest": 0.2, "roll": 1.5, "hx": 0.01,
		"arm": 0.0, "elb": 20.0, "elb_k": 0.0, "ax": 0.12, "fx": 0.08, "cross": 0.0, "lag": 0.0, "wrist": 0.0, "fist": 0.6,
		"dir": Vector2(0, 1), "stag": 0.0},
	"AimWalkL": {"v": 0.95, "T": 0.86, "beta": 0.6, "zc": 0.19, "hs": 0.0, "flat": 0.1, "hoff": 0.4, "to": 12.0,
		"lift": 0.05, "lift_at": 0.4, "tan0": 0.8, "tan1": 0.8, "wid": 0.1, "toe": 0.2, "base": 0.055, "bob": 0.0,
		"lay": 6.0, "bend": 2.0, "neck": -4.0, "head": -3.0, "pyaw": 0.0, "chest": 0.0, "roll": 2.5, "hx": 0.025,
		"arm": 0.0, "elb": 20.0, "elb_k": 0.0, "ax": 0.12, "fx": 0.08, "cross": 0.0, "lag": 0.0, "wrist": 0.0, "fist": 0.6,
		"dir": Vector2(1, 0), "stag": 0.06},
	"AimWalkR": {"v": 0.95, "T": 0.86, "beta": 0.6, "zc": 0.19, "hs": 0.0, "flat": 0.1, "hoff": 0.4, "to": 12.0,
		"lift": 0.05, "lift_at": 0.4, "tan0": 0.8, "tan1": 0.8, "wid": 0.1, "toe": 0.2, "base": 0.055, "bob": 0.0,
		"lay": 6.0, "bend": 2.0, "neck": -4.0, "head": -3.0, "pyaw": 0.0, "chest": 0.0, "roll": 2.5, "hx": 0.025,
		"arm": 0.0, "elb": 20.0, "elb_k": 0.0, "ax": 0.12, "fx": 0.08, "cross": 0.0, "lag": 0.0, "wrist": 0.0, "fist": 0.6,
		"dir": Vector2(-1, 0), "stag": -0.06},
}
const GAIT_N := 64             # amostras do ciclo para calcular a altura do quadril

## os ciclos de andar/correr deste personagem: GAITS (masculino) ou GAITS com as chaves de GAITS_F (feminina).
## v, T e beta ficam sempre os do masculino (a velocidade e o tempo dos passos não podem mudar)
static func gaits() -> Dictionary:
	if not _fem:
		return GAITS
	var out := {}
	for nm in GAITS:
		var G: Dictionary = (GAITS[nm] as Dictionary).duplicate()
		var F: Dictionary = GAITS_F.get(nm, {})
		for k in F:
			if not (k in ["v", "T", "beta"]):
				G[k] = F[k]
		assert(G.v == GAITS[nm].v and G.T == GAITS[nm].T and G.beta == GAITS[nm].beta)
		if G.has("track") and _footref.has("Left"):
			# "wid" é a partir do lugar do pé em pé: o quadril dela é mais largo, então tira a largura dele
			G.wid = float(G.track) - absf((_footref["Left"] as Vector3).x) * _unit
		out[nm] = G
	return out

## caminho do pé (em relação ao lugar dele em pé) num instante u do ciclo: x = frente (m), y = altura (m),
## z = calcanhar (graus; negativo = ponta do pé levantada)
static func _foot_track(G: Dictionary, u: float) -> Vector3:
	var V: float = G.v * G.T
	var b: float = G.beta
	var zc: float = G.zc
	u = fposmod(u, 1.0)
	if u < b:
		var heel := 0.0
		if u < G.flat:
			heel = lerpf(G.hs, 0.0, smoothstep(0.0, G.flat, u))
		elif u > G.hoff:
			heel = G.to * pow((u - G.hoff) / (b - G.hoff), 1.5)
		return Vector3(zc - V * u, 0.0, heel)
	var sw := (u - b) / (1.0 - b)
	var z0 := zc - V * b
	var m := -V * (1.0 - b)            # sai e chega quase na velocidade do apoio: sem tranco no chão
	var s2 := sw * sw
	var s3 := s2 * sw
	var z := (2.0 * s3 - 3.0 * s2 + 1.0) * z0 + (s3 - 2.0 * s2 + sw) * m * float(G.tan0) + (-2.0 * s3 + 3.0 * s2) * zc + (s3 - s2) * m * float(G.tan1)
	var a: float = G.lift_at
	var y: float = G.lift * (smoothstep(0.0, a, sw) if sw < a else 1.0 - smoothstep(a, 1.0, sw))
	var heel: float = lerpf(G.to, 0.0, smoothstep(0.0, 0.55, sw)) if sw < 0.55 else lerpf(0.0, G.hs, smoothstep(0.55, 1.0, sw))
	return Vector3(z, y, heel)

## braço (direções do braço, antebraço e mão) num instante u; sd = 1 esquerdo, -1 direito
static func _gait_arm(G: Dictionary, u: float, sd: float) -> Array:
	var c := -cos(TAU * (u - G.lag))                # -1 atrás .. 1 à frente (contrário da perna do mesmo lado)
	var a := deg_to_rad(G.arm) * c
	var el := deg_to_rad(G.elb + G.elb_k * G.arm * c)
	var fw := maxf(0.0, c)
	var ua := Vector3(G.ax * sd, -cos(a), sin(a))
	var tf := a + el
	var fa := Vector3((G.fx - G.cross * fw) * sd, -cos(tf), sin(tf))
	var th := tf + deg_to_rad(G.wrist)
	var ha := Vector3(fa.x * 0.7, -cos(th), sin(th))
	return [ua, fa, ha]

## pose do ciclo (sem a altura do quadril, que vem pronta em "hips")
static func _gait_pose(G: Dictionary, u: float, hips: PackedFloat32Array) -> Dictionary:
	var P := stand()
	var mH := _H * _unit                             # metros por "altura" das poses
	for sd in [["l", 0.0, 1.0], ["r", 0.5, -1.0]]:
		var k: String = sd[0]
		var f := _foot_track(G, u + sd[1])
		var dv: Vector2 = G.get("dir", Vector2(0, 1))
		var stg: float = G.get("stag", 0.0)
		P[k + "foot"] = Vector3((float(G.wid) * sd[2] + dv.x * f.x) / mH, f.y / mH, (dv.y * f.x + stg * sd[2]) / mH)
		if G.has("out"):
			# no balanço o pé abre para o lado e volta (passa pelo outro sem bater)
			var us := fposmod(u + sd[1], 1.0)
			if us > float(G.beta):
				var sw := (us - float(G.beta)) / (1.0 - float(G.beta))
				var fo: Vector3 = P[k + "foot"]
				fo.x += float(G.out) * sd[2] * pow(sin(PI * sw), 2.0) / mH
				P[k + "foot"] = fo
		P[k + "heel"] = f.z
		P[k + "t"] = Vector3(float(G.toe) * sd[2], 0, 1)
		var arm := _gait_arm(G, u + sd[1], sd[2])
		P[k + "a"] = arm[0]
		P[k + "f"] = arm[1]
		P[k + "h"] = arm[2]
	var py: float = -G.pyaw * cos(TAU * u)           # o quadril do pé que vai à frente gira para a frente
	P.pyaw = py
	P.twist = -(1.0 + G.chest) * py                  # o peito gira ao contrário
	P.roll = G.roll * sin(TAU * (u + 0.06))          # o quadril cai do lado da perna que está no ar
	P.hx = G.hx * sin(TAU * (u + 0.12)) / mH          # e vai para o lado do pé de apoio
	if G.has("sroll"):
		P["sroll"] = -float(G.sroll) * float(P.roll)     # a cintura desfaz a inclinação: ombros nivelados
	P.fist = G.fist
	P.lay = G.lay
	P.bend = G.bend
	P.neck = G.neck
	P.head = G.head
	var n := hips.size()
	var x := fposmod(u, 1.0) * n
	var i0 := int(x) % n
	P.hip = lerpf(hips[i0], hips[(i0 + 1) % n], x - floorf(x))
	return P

## altura do quadril em cada instante: o mais alto que a perna de apoio alcança (joelho quase reto),
## suavizado; correndo afunda mais no meio do apoio
static func _gait_hips(G: Dictionary) -> PackedFloat32Array:
	var drop := PackedFloat32Array()
	drop.resize(GAIT_N)
	var mH := _H * _unit
	var r: Vector3 = _toe_dir["Left"]
	var e0 := asin(clampf(-r.y, -1.0, 1.0))
	var fl: float = _foot_len["Left"]
	# (feminina) o quadril dela gira e inclina mais: a articulação de cada coxa sobe/desce e vai para a frente/trás com
	# o giro, e o quadril vai para o lado (hx); mede de verdade (pose aplicada) em vez da articulação parada
	var HJ := []
	var HX := PackedFloat32Array()
	if _fem and G.has("track"):
		var dummy := PackedFloat32Array()
		dummy.resize(GAIT_N)
		dummy.fill(_stand_hip)
		for i in GAIT_N:
			var P0 := _gait_pose(G, float(i) / GAIT_N, dummy)
			_apply(P0)
			HJ.append({"Left": _D.wpos["LeftUpLeg"], "Right": _D.wpos["RightUpLeg"]})
			HX.append(float(P0.get("hx", 0.0)))
	for i in GAIT_N:
		var u := float(i) / GAIT_N
		var need := 0.0
		for sd in [["Left", 0.0, 1.0], ["Right", 0.5, -1.0]]:
			var s: String = sd[0]
			var uu := fposmod(u + sd[1], 1.0)
			if uu >= float(G.beta):
				continue
			var f := _foot_track(G, uu)
			var fr: Vector3 = _footref[s]
			var dv: Vector2 = G.get("dir", Vector2(0, 1))
			var stg: float = G.get("stag", 0.0)
			var ank := Vector3(fr.x + (float(G.wid) * sd[2] + dv.x * f.x) / mH * _H, fr.y, fr.z + (dv.y * f.x + stg * sd[2]) / mH * _H)
			var heel := deg_to_rad(f.z)
			if heel < 0.0:
				ank += Vector3(0, _heel_dn * cos(-heel) + _heel_bk * sin(-heel) - _heel_dn, -(_heel_bk - (_heel_bk * cos(-heel) - _heel_dn * sin(-heel))))
			else:
				var e := e0 + minf(heel, HEEL_MAX)
				ank += Vector3(0, fl * (sin(e) - sin(e0)), fl * (cos(e0) - cos(e)))
			var hj: Vector3 = _hipj[s]
			if not HJ.is_empty():
				hj = HJ[i][s]
				ank.x -= HX[i] * _H
			var v: Vector3 = ank - hj
			var L: float = (_len1[s] + _len2[s]) * 0.985
			var hor := v.x * v.x + v.z * v.z
			var dn := -v.y - sqrt(maxf(0.0, L * L - hor))
			if G.bob > 0.0:
				dn += float(G.bob) / _unit * pow(sin(PI * uu / float(G.beta)), 2.0)
			need = maxf(need, dn)
		drop[i] = need
	# suaviza (sem deixar a perna esticar além do que alcança)
	for pass_ in 3:
		var sm := PackedFloat32Array()
		sm.resize(GAIT_N)
		for i in GAIT_N:
			var acc := 0.0
			var wsum := 0.0
			for k in range(-3, 4):
				var w := exp(-float(k * k) / 4.5)
				acc += drop[(i + k + GAIT_N) % GAIT_N] * w
				wsum += w
			sm[i] = maxf(acc / wsum, drop[i] * 0.9)
		drop = sm
	var out := PackedFloat32Array()
	out.resize(GAIT_N)
	for i in GAIT_N:
		out[i] = _stand_hip - (drop[i] + float(G.base) / _unit) / _H
	return out

# ---------------- no ar: queda livre e paraquedas ----------------
## queda livre de barriga para baixo (posição de "caixa"): corpo deitado no ar, costas arqueadas, cabeça
## levantada olhando à frente, braços abertos com os cotovelos dobrados (mãos na altura da cabeça),
## pernas abertas com os joelhos dobrados; o vento faz tudo tremer um pouco.
## (com lay perto de 90, a cabeça aponta para +Z, o peito para baixo e as costas para cima)
static func free_fall(ph := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	var w1 := sin(a * 3.0) * 0.05
	var w2 := sin(a * 2.0 + 1.3) * 0.06
	P.lay = 84.0 + 2.5 * sin(a)
	P.bend = -16.0
	P.neck = 24.0
	P.head = 26.0
	P.roll = 2.5 * sin(a + 0.7)
	P.la = _v(0.85, 0.32 + w1, 0.4)
	P.lf = _v(0.22, 0.34, 0.92 + w2)
	P.lh = _v(0.14, 0.3, 1)
	P.ra = _v(-0.85, 0.32 - w1, 0.4)
	P.rf = _v(-0.22, 0.34, 0.92 - w2)
	P.rh = _v(-0.14, 0.3, 1)
	P.lu = _v(0.3, -0.08, -0.95)
	P.ll = _v(0.16, 0.72 + w2, -0.66)
	P.lt = _v(0.08, 0.4, -0.92)
	P.ru = _v(-0.3, -0.08, -0.95)
	P.rl = _v(-0.16, 0.72 - w2, -0.66)
	P.rt = _v(-0.08, 0.4, -0.92)
	P.fist = 0.2
	return P

## mergulho de cabeça (empurrando o analógico para a frente): corpo inclinado de cabeça para baixo,
## braços colados para trás ao longo do corpo, pernas esticadas e juntas, pontas dos pés esticadas
static func free_dive(ph := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	var w := sin(a * 3.0) * 0.035
	P.lay = 126.0 + 1.5 * sin(a)
	P.bend = -6.0
	P.neck = 28.0
	P.head = 18.0
	P.roll = 1.5 * sin(a + 0.4)
	P.la = _v(0.34, 0.56 + w, -0.74)
	P.lf = _v(0.24, 0.6, -0.76)
	P.lh = _v(0.16, 0.62, -0.77)
	P.ra = _v(-0.34, 0.56 - w, -0.74)
	P.rf = _v(-0.24, 0.6, -0.76)
	P.rh = _v(-0.16, 0.62, -0.77)
	P.lu = _v(0.06, 0.6, -0.8)
	P.ll = _v(0.05, 0.63 + w, -0.78)
	P.lt = _v(0.03, 0.82, -0.57)
	P.ru = _v(-0.06, 0.6, -0.8)
	P.rl = _v(-0.05, 0.63 - w, -0.78)
	P.rt = _v(-0.03, 0.82, -0.57)
	P.fist = 0.3
	return P

## pendurado no paraquedas: sentado no arnês, balançando um pouco, mãos para cima segurando as alças
## de comando; virar puxa a alça daquele lado para baixo e frear puxa as duas; pernas soltas.
static func chute_hang(ph := 0.0, steer := 0.0, brake := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	var sw := sin(a)
	P.lay = -8.0 + 1.8 * sw
	P.bend = 3.0
	P.neck = -2.0
	P.head = -8.0
	P.roll = 1.6 * sin(a + 0.5) + 6.0 * steer
	var pl := clampf(maxf(-steer, 0.0) + brake, 0.0, 1.0)     # mão esquerda puxada
	var pr := clampf(maxf(steer, 0.0) + brake, 0.0, 1.0)      # mão direita puxada
	P.la = _v(0.32, 0.92, 0.14).lerp(_v(0.5, -0.45, 0.38), pl)
	P.lf = _v(0.04, 0.98, 0.12).lerp(_v(0.08, 0.5, 0.82), pl)
	P.lh = _v(0.02, 1, 0.06).lerp(_v(0.04, 0.45, 0.85), pl)
	P.ra = _v(-0.32, 0.92, 0.14).lerp(_v(-0.5, -0.45, 0.38), pr)
	P.rf = _v(-0.04, 0.98, 0.12).lerp(_v(-0.08, 0.5, 0.82), pr)
	P.rh = _v(-0.02, 1, 0.06).lerp(_v(-0.04, 0.45, 0.85), pr)
	P.lu = _v(0.1, -0.78, 0.6 + 0.08 * sw)
	P.ll = _v(0.04, -0.99, 0.02 - 0.08 * sw)
	P.lt = _v(0.03, -0.66, 0.74)
	P.ru = _v(-0.1, -0.8, 0.56 - 0.08 * sw)
	P.rl = _v(-0.04, -0.99, 0.06 + 0.08 * sw)
	P.rt = _v(-0.03, -0.66, 0.74)
	P.fist = 0.85
	return P

# ---------------- ASA DE PLANAR (asa.gd) ----------------
## gira as direções dos braços e pernas junto com o corpo inclinado na curva (roll em volta do eixo da cabeça aos pés)
static func _rolar(P: Dictionary, roll_deg: float) -> void:
	var q := Quaternion(Vector3.BACK, deg_to_rad(roll_deg))
	for k in ["la", "lf", "lh", "ra", "rf", "rh", "lu", "ll", "lt", "ru", "rl", "rt"]:
		P[k] = q * (P[k] as Vector3).normalized()

## planando de asa: corpo deitado no ar, costas arqueadas e cabeça erguida olhando para onde vai; braços esticados para
## os lados e um pouco para trás (o tecido vai do pulso até a coxa), pernas abertas em V (o tecido entre elas) e pontas
## dos pés esticadas; o vento faz tudo tremer de leve.
##   turn: -1 esquerda .. 1 direita (o corpo deita para o lado da curva e o braço de dentro vai mais para trás)
##   dive: mergulho (corpo de cabeça para baixo, braços colados para trás, pernas juntas)
##   brake: freando (o corpo levanta, os braços vão à frente segurando o ar e as pernas descem)
static func wing_glide(ph := 0.0, turn := 0.0, dive := 0.0, brake := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	var w1 := sin(a * 5.0) * 0.016
	var w2 := sin(a * 4.0 + 1.1) * 0.02
	P.lay = 80.0 + 1.5 * sin(a) + 24.0 * dive - 32.0 * brake
	P.bend = -12.0 + 5.0 * dive + 6.0 * brake
	P.neck = 24.0 + 6.0 * dive - 8.0 * brake
	P.head = 22.0 - 2.0 * dive - 6.0 * brake
	var roll := 1.2 * sin(a + 0.6) + 18.0 * turn
	P.roll = roll
	# braço esquerdo (o direito é o espelho): para o lado, um pouco para trás e para baixo
	var arm := Vector3(0.86, -0.07, -0.5).lerp(Vector3(0.46, 0.04, -0.89), dive).lerp(Vector3(0.93, 0.14, 0.02), brake)
	var fore := arm + Vector3(0.02, 0.04, 0.03)
	var hand := arm + Vector3(0.03, 0.0, 0.06)
	var l_a := arm + Vector3(0, w1, 0)
	var r_a := Vector3(-arm.x, arm.y - w1, arm.z)
	# na curva o braço de dentro vai para trás e desce, o de fora vem à frente
	var tl := maxf(-turn, 0.0)
	var tr := maxf(turn, 0.0)
	l_a += Vector3(0, -0.1 * tl + 0.08 * tr, -0.3 * tl + 0.14 * tr)
	r_a += Vector3(0, -0.1 * tr + 0.08 * tl, -0.3 * tr + 0.14 * tl)
	P.la = l_a
	P.lf = l_a + (fore - arm)
	P.lh = l_a + (hand - arm)
	P.ra = r_a
	P.rf = r_a + Vector3(-(fore - arm).x, (fore - arm).y, (fore - arm).z)
	P.rh = r_a + Vector3(-(hand - arm).x, (hand - arm).y, (hand - arm).z)
	# pernas abertas em V, joelhos quase retos, pontas dos pés esticadas
	var sp := 0.3 * (1.0 - 0.65 * dive) + 0.06 * brake
	var th := Vector3(sp, 0.05, -0.95).lerp(Vector3(sp, -0.5, -0.82), brake)
	var sh := th + Vector3(0.03, 0.08 * (1.0 - brake), 0.0)
	P.lu = th + Vector3(0, w2, 0)
	P.ll = sh + Vector3(0, w2, 0)
	P.lt = Vector3(0.1, -0.32, -0.94).lerp(Vector3(0.08, -0.62, -0.78), brake)
	P.ru = Vector3(-th.x, th.y - w2, th.z)
	P.rl = Vector3(-sh.x, sh.y - w2, sh.z)
	P.rt = Vector3(-0.1, -0.32, -0.94).lerp(Vector3(-0.08, -0.62, -0.78), brake)
	_rolar(P, roll)
	P.fist = 0.14
	return P

## abrindo a asa: os braços são jogados para os lados (passando um pouco do ponto), as pernas abrem e o corpo deita
static func wing_spread() -> Dictionary:
	var P := stand()
	P.lay = 46.0
	P.bend = -8.0
	P.neck = 16.0
	P.head = 14.0
	P.la = _v(0.96, 0.22, 0.12)
	P.lf = _v(0.95, 0.24, 0.16)
	P.lh = _v(0.94, 0.22, 0.2)
	P.ra = _v(-0.96, 0.22, 0.12)
	P.rf = _v(-0.95, 0.24, 0.16)
	P.rh = _v(-0.94, 0.22, 0.2)
	P.lu = _v(0.36, -0.55, -0.75)
	P.ll = _v(0.38, -0.46, -0.8)
	P.lt = _v(0.12, -0.62, -0.77)
	P.ru = _v(-0.36, -0.55, -0.75)
	P.rl = _v(-0.38, -0.46, -0.8)
	P.rt = _v(-0.12, -0.62, -0.77)
	P.fist = 0.06
	return P

## chegando no chão: o corpo levanta, os braços abrem à frente segurando o ar e as pernas descem para pousar
static func wing_flare(ph := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	P.lay = 26.0 + 2.0 * sin(a)
	P.bend = -6.0
	P.neck = 10.0
	P.head = 12.0
	P.la = _v(0.9, 0.24, 0.1)
	P.lf = _v(0.88, 0.3, 0.18)
	P.lh = _v(0.85, 0.3, 0.28)
	P.ra = _v(-0.9, 0.24, 0.1)
	P.rf = _v(-0.88, 0.3, 0.18)
	P.rh = _v(-0.85, 0.3, 0.28)
	P.lu = _v(0.16, -0.82, 0.5 + 0.04 * sin(a))
	P.ll = _v(0.1, -0.97, -0.1)
	P.lt = _v(0.1, -0.4, 0.92)
	P.ru = _v(-0.16, -0.86, 0.38 - 0.04 * sin(a))
	P.rl = _v(-0.1, -0.97, -0.2)
	P.rt = _v(-0.1, -0.4, 0.92)
	P.fist = 0.1
	return P

## pouso de três apoios (pés calculados): tocando o chão, os pés afastados amortecem e a mão direita já desce
static func wing_touch() -> Dictionary:
	var P := crouch()
	P.hip = 0.4
	P.lay = 24.0
	P.bend = 4.0
	P.neck = 10.0
	P.head = 16.0
	P.lfoot = _v(0.06, 0.0, 0.14)
	P.rfoot = _v(-0.05, 0.0, -0.08)
	P.lheel = 0.0
	P.rheel = 24.0
	P.lt = _v(0.22, 0, 1)
	P.rt = _v(-0.16, 0, 1)
	P.la = _v(0.9, 0.16, -0.24)
	P.lf = _v(0.88, 0.22, -0.16)
	P.lh = _v(0.86, 0.2, -0.08)
	P.ra = _v(-0.55, -0.78, 0.28)
	P.rf = _v(-0.36, -0.86, 0.34)
	P.rh = _v(-0.24, -0.88, 0.4)
	P.lfg = [0.15, 0.1, 0.1, 0.12, 0.14]
	P.rfg = [0.5, 0.7, 0.7, 0.7, 0.7]
	return P

## o pouso: joelho direito no chão, pé esquerdo plantado à frente, o punho direito no chão na frente do joelho e o braço
## esquerdo aberto para trás equilibrando; o corpo inclinado e a cabeça erguida olhando à frente
static func wing_hero(ph := 0.0) -> Dictionary:
	var P := crouch()
	P.hip = 0.25 - 0.008 * ph
	P.lay = 52.0 + 2.0 * ph
	P.bend = 12.0
	P.neck = 16.0
	P.head = 28.0
	P.twist = 6.0
	P.lfoot = _v(0.07, 0.0, 0.2)
	P.lheel = 0.0
	P.lt = _v(0.3, 0, 1)
	P.rfoot = _v(-0.04, 0.025, -0.24)
	P.rheel = 55.0
	P.rt = _v(-0.1, 0, 1)
	P.ra = _v(-0.16, -0.96, 0.22)
	P.rf = _v(-0.1, -0.98, 0.16)
	P.rh = _v(-0.06, -0.96, 0.25)
	P.rfg = [0.7, 1.0, 1.0, 1.0, 1.0]
	P.la = _v(0.82, 0.12 + 0.03 * ph, -0.56)
	P.lf = _v(0.8, 0.22, -0.56)
	P.lh = _v(0.8, 0.2, -0.56)
	P.lfg = [0.1, 0.05, 0.05, 0.08, 0.1]
	return P

## levantando do pouso (pés calculados), os braços voltam para perto do corpo
static func wing_rise() -> Dictionary:
	var P := crouch()
	P.hip = 0.42
	P.lay = 16.0
	P.bend = 6.0
	P.neck = 8.0
	P.head = 12.0
	P.lfoot = _v(0.05, 0.0, 0.12)
	P.rfoot = _v(-0.03, 0.0, -0.08)
	P.lheel = 0.0
	P.rheel = 26.0
	P.lfg = [0.1, 0.1, 0.1, 0.12, 0.14]
	P.rfg = [0.3, 0.4, 0.4, 0.4, 0.4]
	return P

static func _wing_stand() -> Dictionary:
	var P := stand_ik()
	P.lfg = [0.05, 0.05, 0.05, 0.05, 0.05]
	P.rfg = [0.05, 0.05, 0.05, 0.05, 0.05]
	return P

# ---------------- VEÍCULOS ----------------
## sentado no banco: quadril no assento, costas um pouco reclinadas, coxas para a frente, joelhos dobrados
static func _seated() -> Dictionary:
	var P := stand()
	P.lay = -9.0
	P.hip = 0.26
	P.bend = 4.0
	P.neck = 4.0
	P.head = 6.0
	P.lu = _v(0.16, -0.12, 0.98)
	P.ll = _v(0.06, -0.88, 0.47)
	P.lt = _v(0.06, -0.25, 1)
	P.ru = _v(-0.16, -0.12, 0.98)
	P.rl = _v(-0.06, -0.88, 0.47)
	P.rt = _v(-0.06, -0.25, 1)
	return P

## dirigindo o buggy: mãos no volante "10 e 2"; steer (-1 esquerda .. 1 direita) gira o volante e as mãos
## vão junto (uma sobe, a outra desce), a cabeça olha para a curva e o corpo pende um pouco para fora
static func drive(ph := 0.0, steer := 0.0) -> Dictionary:
	var P := _seated()
	var b := sin(TAU * ph)
	P.lay = -9.0 + 0.6 * b
	P.roll = -4.0 * steer
	P.hyaw = -16.0 * steer
	P.la = _v(0.2, -0.62, 0.76)
	P.lf = _v(-0.3, 0.12 + 0.42 * steer, 0.94)
	P.lh = _v(-0.25, 0.18 + 0.45 * steer, 0.95)
	P.ra = _v(-0.2, -0.62, 0.76)
	P.rf = _v(0.3, 0.12 - 0.42 * steer, 0.94)
	P.rh = _v(0.25, 0.18 - 0.45 * steer, 0.95)
	# pé direito no acelerador, esquerdo apoiado
	P.rl = _v(-0.05, -0.8, 0.6)
	P.rt = _v(-0.05, -0.05, 1)
	P.fist = 0.8
	return P

## pilotando o helicóptero: mão direita no manche entre os joelhos, esquerda na alavanca do lado do banco
static func pilot(ph := 0.0) -> Dictionary:
	var P := _seated()
	var b := sin(TAU * ph)
	P.lay = -6.0 + 0.5 * b
	P.head = 2.0
	P.ra = _v(-0.12, -0.9, 0.42)
	P.rf = _v(0.12, -0.32, 0.94)
	P.rh = _v(0.08, -0.55, 0.83)
	P.la = _v(0.3, -0.93, 0.18)
	P.lf = _v(0.12, -0.55, 0.83)
	P.lh = _v(0.05, -0.75, 0.66)
	P.fist = 0.85
	return P

## passageiro (buggy e helicóptero): sentado, mãos apoiadas nas coxas, olhando a paisagem de leve
static func ride(ph := 0.0) -> Dictionary:
	var P := _seated()
	var b := sin(TAU * ph)
	P.lay = -8.0 + 0.6 * b
	P.hyaw = 10.0 * sin(TAU * ph * 0.5)
	P.la = _v(0.14, -0.9, 0.4)
	P.lf = _v(0.02, -0.42, 0.9)
	P.lh = _v(0.0, -0.62, 0.78)
	P.ra = _v(-0.14, -0.9, 0.4)
	P.rf = _v(-0.02, -0.42, 0.9)
	P.rh = _v(0.0, -0.62, 0.78)
	P.fist = 0.35
	return P

## passageiro do carro com o corpo para fora da janela (a janela fica à direita dele): senta na beira do banco, o quadril
## vai para a janela e o peito fica em pé, virado para fora (o mesmo "tb" do carro em buggy.gd arm_cfg). No jogo o tronco
## ainda gira para a mira e tomba para fora da janela por cima desta pose (hold.gd vyaw/vlean). Os pés ficam presos onde
## estavam no "Ride" (não atravessam o carro) e as pernas continuam no banco
static var _ro_pe := {}        # m / f -> onde ficam os pés no Ride (para o RideOut prender no mesmo lugar)
static func ride_out(ph := 0.0) -> Dictionary:
	var k := "f" if _fem else "m"
	if not _ro_pe.has(k):
		var R := ride(0.0)
		_apply(R)
		var hy: float = _ground + float(R.hip) * _H
		var pe := {}
		for sd in ["Left", "Right"]:
			var w: Vector3 = (_D.wpos[sd + "Foot"] as Vector3) + Vector3(0, hy - _hipref, 0)
			pe[sd] = (w - (_footref[sd] as Vector3)) / _H
		_ro_pe[k] = pe
	var P := ride(ph)
	var b := sin(TAU * ph)
	P.hip = 0.32
	P.hx = -0.13
	P.roll = 12.0
	P.sroll = -12.0                  # a cintura desfaz a inclinação do quadril: o peito fica em pé
	P.twist = -34.4                  # peito virado para fora da janela (-0,6 rad = "tb" do carro)
	P.hyaw = 0.9 * P.twist + 4.0 * sin(TAU * ph * 0.5)    # a cabeça vai junto com o peito
	P.lay = -3.0 + 0.5 * b
	P.bend = 2.0
	P.neck = 2.0
	P.head = 3.0
	var fe: Dictionary = _ro_pe[k]
	P.lfoot = (fe.Left as Vector3) + _v(0.01, 0.0, 0.0)
	P.rfoot = (fe.Right as Vector3) + _v(0.04, 0.0, 0.0)    # pé direito um pouco para dentro: o joelho não encosta na porta
	P.lheel = 0.0
	P.rheel = 0.0
	# sem nada na mão: a direita apoiada na beira da janela, do lado de fora; a esquerda na coxa
	P.ra = _v(-0.62, -0.72, 0.3)
	P.rf = _v(-0.45, -0.55, 0.7)
	P.rh = _v(-0.3, -0.6, 0.74)
	P.la = _v(-0.2, -0.92, 0.33)
	P.lf = _v(-0.32, -0.42, 0.85)
	P.lh = _v(-0.28, -0.6, 0.75)
	P.fist = 0.45
	return P

## sentado num banco (ilha): quadril na altura de um banco de praça, coxas retas para a frente, canelas descendo
## até o chão com os pés apoiados, mãos descansando nas coxas; respira e olha a paisagem devagar
static func bench(ph := 0.0) -> Dictionary:
	var P := _seated()
	var b := sin(TAU * ph)
	P.hip = 0.338
	P.lay = -7.0 + 0.7 * b
	P.bend = 3.0
	P.neck = 3.0
	P.head = 4.0 + 1.5 * sin(TAU * ph * 0.5 + 1.0)
	P.hyaw = 16.0 * sin(TAU * ph * 0.5)
	P.lu = _v(0.17, -0.04, 0.99)
	P.ll = _v(0.05, -0.99, 0.12)
	P.lt = _v(0.07, -0.12, 1)
	P.ru = _v(-0.17, -0.04, 0.99)
	P.rl = _v(-0.05, -0.99, 0.12)
	P.rt = _v(-0.07, -0.12, 1)
	P.la = _v(0.2, -0.9, 0.38)
	P.lf = _v(-0.06, -0.38, 0.92)
	P.lh = _v(-0.04, -0.6, 0.8)
	P.ra = _v(-0.2, -0.9, 0.38)
	P.rf = _v(0.06, -0.38, 0.92)
	P.rh = _v(0.04, -0.6, 0.8)
	P.fist = 0.3
	return P

## na moto: montado (pernas abertas apertando o tanque, pés nas pedaleiras um pouco atrás dos joelhos), tronco
## inclinado para a frente e as mãos no guidão; steer (-1..1): o guidão vira, uma mão vai à frente e a outra
## volta, a cabeça olha a curva
static func moto(ph := 0.0, steer := 0.0) -> Dictionary:
	var P := _seated()
	var b := sin(TAU * ph)
	P.lay = 14.0 + 0.6 * b
	P.neck = -8.0
	P.head = -10.0
	P.hyaw = -12.0 * steer
	P.roll = -3.0 * steer
	P.la = _v(0.22, -0.5, 0.83)
	P.lf = _v(0.04, -0.28 - 0.05 * steer, 0.96)
	P.lh = _v(0.0, -0.3, 0.95)
	P.ra = _v(-0.22, -0.5, 0.83)
	P.rf = _v(-0.04, -0.28 + 0.05 * steer, 0.96)
	P.rh = _v(0.0, -0.3, 0.95)
	P.la = P.la.lerp(_v(0.2, -0.45, 0.6), maxf(0.0, -steer) * 0.4).normalized()
	P.ra = P.ra.lerp(_v(-0.2, -0.45, 0.6), maxf(0.0, steer) * 0.4).normalized()
	P.lu = _v(0.2, -0.42, 0.88)
	P.ll = _v(0.05, -0.93, -0.36)
	P.lt = _v(0.05, -0.2, 1)
	P.ru = _v(-0.2, -0.42, 0.88)
	P.rl = _v(-0.05, -0.93, -0.36)
	P.rt = _v(-0.05, -0.2, 1)
	P.fist = 0.85
	return P

## moto de ré: o piloto sentado, mãos no guidão e as pernas esticadas até o chão, empurrando com os pés
## (um pé de cada vez vai para trás apoiado e empurra para a frente)
static func moto_push(ph := 0.0) -> Dictionary:
	var P := moto(ph)
	P.lay = 6.0
	var a := TAU * ph
	for sd in [1.0, -1.0]:
		var s := sin(a + (0.0 if sd > 0.0 else PI))
		var up := maxf(0.0, cos(a + (0.0 if sd > 0.0 else PI))) * 0.18      # o pé sobe ao voltar
		var thigh := _v(0.32 * sd, -0.72 + up * 0.5, 0.4 + 0.25 * s)
		var shin := _v(0.12 * sd, -0.98, -0.05 + 0.35 * s - up)
		if sd > 0.0:
			P.lu = thigh
			P.ll = shin
			P.lt = _v(0.1, -0.3, 1)
		else:
			P.ru = thigh
			P.rl = shin
			P.rt = _v(-0.1, -0.3, 1)
	return P

## garupa da moto: montado atrás do piloto, pernas como as dele, mãos na cintura do piloto
static func moto_pas(ph := 0.0) -> Dictionary:
	var P := moto(ph)
	var b := sin(TAU * ph)
	P.lay = 8.0 + 0.6 * b
	P.neck = 0.0
	P.head = 2.0
	P.hyaw = 8.0 * sin(TAU * ph * 0.5)
	P.la = _v(0.18, -0.95, 0.25)
	P.lf = _v(-0.12, -0.45, 0.88)
	P.lh = _v(-0.2, -0.55, 0.8)
	P.ra = _v(-0.18, -0.95, 0.25)
	P.rf = _v(0.12, -0.45, 0.88)
	P.rh = _v(0.2, -0.55, 0.8)
	P.fist = 0.4
	return P

## subindo na corda (ph 0..1): uma mão vai lá em cima e agarra, puxa o corpo até o peito enquanto a outra
## sobe; as pernas dobram e prendem a corda entre os pés (um ciclo = duas puxadas)
static func rope_climb(ph := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	var s := sin(a)
	var L := 0.5 + 0.5 * s          # mão esquerda em cima
	var R := 1.0 - L
	P.lay = -4.0
	P.bend = 6.0
	P.neck = -14.0
	P.head = -18.0
	P.sway = 5.0 * s
	P.roll = 3.0 * s
	# em cima: braço esticado para o alto, mão na corda à frente da cabeça
	var up_a := _v(0.08, 0.96, 0.26)
	var up_f := _v(-0.08, 0.97, 0.22)
	var up_h := _v(-0.06, 0.98, 0.15)
	# embaixo: cotovelo dobrado, mão na corda na altura do peito
	var dn_a := _v(0.42, -0.45, 0.78)
	var dn_f := _v(-0.42, 0.62, 0.66)
	var dn_h := _v(-0.3, 0.85, 0.43)
	P.la = dn_a.lerp(up_a, L)
	P.lf = dn_f.lerp(up_f, L)
	P.lh = dn_h.lerp(up_h, L)
	P.ra = Vector3(-dn_a.x, dn_a.y, dn_a.z).lerp(Vector3(-up_a.x, up_a.y, up_a.z), R)
	P.rf = Vector3(-dn_f.x, dn_f.y, dn_f.z).lerp(Vector3(-up_f.x, up_f.y, up_f.z), R)
	P.rh = Vector3(-dn_h.x, dn_h.y, dn_h.z).lerp(Vector3(-up_h.x, up_h.y, up_h.z), R)
	# pernas: joelhos sobem e descem prendendo a corda
	var k := 0.5 + 0.5 * cos(a * 2.0)
	P.lu = _v(0.1, -0.75, 0.66).lerp(_v(0.12, -0.35, 0.94), k)
	P.ll = _v(-0.06, -0.97, -0.2).lerp(_v(-0.1, -0.95, -0.28), k)
	P.lt = _v(-0.2, -0.45, 0.87)
	P.ru = _v(-0.1, -0.75, 0.66).lerp(_v(-0.12, -0.35, 0.94), k)
	P.rl = _v(0.06, -0.97, -0.2).lerp(_v(0.1, -0.95, -0.28), k)
	P.rt = _v(0.2, -0.45, 0.87)
	P.fist = 0.9
	return P

## descendo a corda escorregando: as duas mãos apertando a corda acima da cabeça, pernas enroladas nela
static func rope_slide(ph := 0.0) -> Dictionary:
	var P := rope_climb(0.25)
	var b := sin(TAU * ph * 2.0)
	P.sway = 2.0 * b
	P.neck = 10.0
	P.head = 14.0                     # olha para baixo, para onde vai chegar
	P.la = _v(0.1, 0.94, 0.3)
	P.lf = _v(-0.12, 0.96, 0.24)
	P.lh = _v(-0.06, 0.98, 0.15)
	P.ra = _v(-0.16, 0.7, 0.68)
	P.rf = _v(0.2, 0.82, 0.52)
	P.rh = _v(0.12, 0.95, 0.3)
	P.lu = _v(0.1, -0.55, 0.83)
	P.ll = _v(-0.12, -0.96, -0.2)
	P.ru = _v(-0.1, -0.62, 0.78)
	P.rl = _v(0.14, -0.95, -0.22)
	return P

## RAPEL (entrada de helicóptero do saguão; ph 0..1, ciclo de 0,8 s): escorregando por uma corda só, vertical, que passa
## 0,28 m à frente da raiz do personagem (x = 0). A mão direita lá em cima (braço quase esticado) e a esquerda na frente
## do peito (cotovelo dobrado), as duas fechadas na corda com o polegar para cima; o corpo pende das mãos um pouco para
## trás, a cabeça olha o chão lá embaixo e as pernas dobradas prendem a corda entre os pés. Braços e pernas são
## calculados (IK) a cada quadro: a corda passa por dentro das duas mãos e entre os pés enquanto o corpo balança de leve
## e as mãos apertam e afrouxam (a de cima aperta quando a de baixo afrouxa).
const RAPEL_CORDA := 0.28      # a corda: metros à frente da raiz do personagem, em x = 0
const _RAPEL_Q0 := 0.8981      # altura do quadril em pé a partir da raiz (masculino; a mesma de gestos/bandeira.gd;
                               # a feminina usa a dela, _rapel_q0, medida no build)
static func rapel(ph := 0.0) -> Dictionary:
	var P := stand()
	var D = _D
	var a := TAU * ph
	var sq := 0.5 - 0.5 * cos(a)           # aperto da mão de cima: 0 em u = 0, 1 no meio do ciclo
	P.lay = -3.0 + 0.5 * sin(a)
	P.bend = 6.0 + 0.6 * cos(a)
	P.roll = -5.0 + 0.6 * sin(a + 0.8)    # pende para a esquerda: o rosto aparece ao lado da corda
	P.twist = 8.0
	P.sway = 1.2 * sin(a)
	P.neck = -6.0
	P.head = -10.0
	P.hyaw = 14.0
	_apply(P)                              # o corpo no lugar: daqui saem os ombros e o quadril
	var yi := Quaternion(Vector3.UP, -deg_to_rad(P.sway))
	# mãos: [lado, altura na corda (m), dedos para o meio e para cima (graus), onde a corda cruza a mão (cm a partir
	# do pulso: ao longo dos dedos e para fora da palma), cotovelo para, dedos fechados (polegar .. mínimo)].
	# A corda cruza a palma na diagonal, como numa pegada de verdade, por dentro dos dedos, e o polegar fica ao longo dela.
	var M := [["r", 1.9 + 0.006 * (sq - 0.5), 20.0, 48.0, 6.0, 2.8, _v(-0.4, -0.7, 0.6), [0.3, 0.85, 0.95, 1.0, 1.05]],
		["l", 1.5 - 0.006 * (sq - 0.5), 30.0, 38.0, 6.8, 2.6, _v(0.3, -1, 0.1), [0.35, 0.86, 0.92, 0.96, 1.0]]]
	var W := {}
	var C := {}
	for m in M:
		var k: String = m[0]
		var s := "Right" if k == "r" else "Left"
		var hd := deg_to_rad(float(m[2]))
		var el := deg_to_rad(float(m[3]))
		var f := Vector3((1.0 if k == "r" else -1.0) * sin(hd) * cos(el), sin(el), cos(hd) * cos(el))
		var c := (Vector3.UP - f * f.y).normalized()            # eixo do punho (do mínimo ao indicador): corda acima
		var n := c.cross(f) * (1.0 if k == "r" else -1.0)       # para fora da palma
		var rope := Vector3(0.0, _hipref + (float(m[1]) - _rapel_q0) / _unit, RAPEL_CORDA / _unit)
		W[k] = rope - (f * float(m[4]) + n * float(m[5])) * 0.01 / _unit
		C[k] = c
		P[k + "h"] = yi * f
		# aperta e afrouxa: a de cima fecha quando a de baixo abre
		var fg: Array = (m[7] as Array).duplicate()
		for i in 5:
			fg[i] = float(fg[i]) + 0.04 * ((sq - 0.5) if k == "r" else (0.5 - sq))
		P[k + "fg"] = fg
	# o corpo pende da mão de cima: o quadril sobe até o braço direito ficar quase esticado (cotovelo a 16 graus)
	var sh: Vector3 = D.wpos["RightArm"]
	var l1: float = ((D.wpos["RightForeArm"] as Vector3) - sh).length()
	var l2: float = ((D.wpos["RightHand"] as Vector3) - (D.wpos["RightForeArm"] as Vector3)).length()
	var be := deg_to_rad(16.0 + 3.0 * sq)
	var dr := sqrt(l1 * l1 + l2 * l2 + 2.0 * l1 * l2 * cos(be))
	var wr: Vector3 = W["r"]
	var hz := Vector2(wr.x - sh.x, wr.z - sh.z).length()
	var lift := wr.y - sh.y - sqrt(maxf(0.0, dr * dr - hz * hz))     # unidades do esqueleto
	P.hip = _stand_hip + lift / _H
	for m in M:
		var k: String = m[0]
		var s := "Right" if k == "r" else "Left"
		var ik := _ik2(s + "Arm", s + "ForeArm", s + "Hand", (W[k] as Vector3) - Vector3(0, lift, 0), m[6])
		P[k + "a"] = yi * (ik[0] as Vector3)
		P[k + "f"] = yi * (ik[1] as Vector3)
		P[k + "tw"] = 0.0
	# pernas: os tornozelos dos dois lados da corda (o direito um pouco à frente e mais baixo), os pés esticados
	# apertando a corda entre eles, os joelhos dobrados à frente e um pouco abertos
	var pe := 0.003 * sin(a + 0.5)        # os pés acompanham de leve o aperto
	for g in [["l", "Left", _v(0.048, 0.41 + pe, 0.235), _v(0.18, 0.2, 1), _v(-0.04, -0.8, 0.6)],
			["r", "Right", _v(-0.048, 0.385 + pe, 0.27), _v(-0.18, 0.2, 1), _v(0.12, -0.85, 0.5)]]:
		var k: String = g[0]
		var s: String = g[1]
		var t: Vector3 = g[2]
		var alvo := Vector3(t.x / _unit, _hipref + (t.y - _rapel_q0) / _unit - lift, t.z / _unit)
		var ik := _ik2(s + "UpLeg", s + "Leg", s + "Foot", alvo, g[3])
		P[k + "u"] = yi * (ik[0] as Vector3)
		P[k + "l"] = yi * (ik[1] as Vector3)
		P[k + "t"] = yi * (g[4] as Vector3)
	# giro do antebraço para o punho ficar com o polegar para cima, ao longo da corda
	for it in 8:
		_apply(P)
		var ok := true
		for k in ["r", "l"]:
			var s := "Right" if k == "r" else "Left"
			var f: Vector3 = ((D.wpos[s + "HandMiddle1"] as Vector3) - (D.wpos[s + "Hand"] as Vector3)).normalized()
			var c0: Vector3 = (D.wpos[s + "HandIndex1"] as Vector3) - (D.wpos[s + "HandPinky1"] as Vector3)
			c0 = (c0 - f * c0.dot(f)).normalized()
			var c1: Vector3 = C[k]
			var err := atan2(c0.cross(c1).dot(f), c0.dot(c1))
			ok = ok and absf(err) < 0.0005
			P[k + "tw"] = float(P[k + "tw"]) + rad_to_deg(err) * (1.0 if k == "r" else -1.0)
		if ok:
			break
	return P

## dois ossos (braço ou perna) no esqueleto com o corpo já no lugar: direções do osso de cima e do de baixo para a ponta
## chegar em "alvo", com a junta do meio (cotovelo, joelho) para o lado de "polo"
static func _ik2(b0: String, b1: String, b2: String, alvo: Vector3, polo: Vector3) -> Array:
	var D = _D
	var p0: Vector3 = D.wpos[b0]
	var l1: float = ((D.wpos[b1] as Vector3) - p0).length()
	var l2: float = ((D.wpos[b2] as Vector3) - (D.wpos[b1] as Vector3)).length()
	var v := alvo - p0
	var d := clampf(v.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var n := v.normalized()
	var p := (polo - n * polo.dot(n)).normalized()
	var c := (l1 * l1 + d * d - l2 * l2) / (2.0 * d)
	var m := p0 + n * c + p * sqrt(maxf(0.0, l1 * l1 - c * c))
	return [(m - p0).normalized(), (p0 + n * d - m).normalized()]

## morrendo: os joelhos dobram, o corpo tomba para a frente e fica caído de bruços, braços soltos
static func dead_kneel() -> Dictionary:
	var P := kneel()
	P.lay = 40.0
	P.neck = -10.0
	P.head = -14.0
	P.la = _v(0.15, -0.95, 0.2)
	P.lf = _v(0.08, -0.98, 0.1)
	P.lh = _v(0.05, -1, 0.05)
	P.ra = _v(-0.15, -0.95, 0.2)
	P.rf = _v(-0.08, -0.98, 0.1)
	P.rh = _v(-0.05, -1, 0.05)
	return P

static func dead_prone() -> Dictionary:
	var P := prone()
	P.bend = 0.0
	P.neck = -8.0
	P.head = -20.0
	P.sway = 6.0
	P.la = _v(0.75, -0.35, 0.45)
	P.lf = _v(0.6, -0.45, 0.55)
	P.lh = _v(0.5, -0.5, 0.6)
	P.ra = _v(-0.4, -0.25, -0.85)
	P.rf = _v(-0.35, -0.3, -0.85)
	P.rh = _v(-0.3, -0.35, -0.85)
	P.lu = _v(0.2, -0.02, -1)
	P.ll = _v(0.22, -0.04, -1)
	P.ru = _v(-0.12, -0.02, -1)
	P.rl = _v(-0.1, -0.03, -1)
	return P

## impulso do pulo: pernas esticadas, pontas dos pés para baixo, braços subindo à frente
static func jump_push() -> Dictionary:
	var P := stand()
	P.lay = 5.0
	P.bend = -3.0
	P.head = 4.0
	# braços vão um pouco para trás e para fora no impulso (cotovelos dobrados)
	P.la = _v(0.3, -0.92, -0.18)
	P.lf = _v(0.18, -0.85, 0.3)
	P.lh = _v(0.12, -0.85, 0.35)
	P.ra = _v(-0.3, -0.92, -0.18)
	P.rf = _v(-0.18, -0.85, 0.3)
	P.rh = _v(-0.12, -0.85, 0.35)
	P.lu = _v(0.05, -1, 0.04)
	P.ll = _v(0.04, -1, -0.12)
	P.lt = _v(0.03, -0.9, 0.42)
	P.ru = _v(-0.05, -1, -0.12)
	P.rl = _v(-0.04, -1, -0.2)
	P.rt = _v(-0.03, -0.92, 0.38)
	return P

## no ar: pernas encolhidas (uma mais à frente), braços abertos equilibrando
static func jump_air(ph := 0.0) -> Dictionary:
	var P := stand()
	var s := sin(TAU * ph)
	P.lay = 8.0
	P.bend = 6.0
	P.head = 8.0
	# braços um pouco abertos para equilibrar, cotovelos dobrados, mãos na altura da cintura
	P.la = _v(0.42, -0.9 + 0.04 * s, 0.02)
	P.lf = _v(0.28, -0.78, 0.32)
	P.lh = _v(0.2, -0.78, 0.38)
	P.ra = _v(-0.42, -0.9 - 0.04 * s, 0.02)
	P.rf = _v(-0.28, -0.78, 0.32)
	P.rh = _v(-0.2, -0.78, 0.38)
	P.lu = _v(0.08, -0.62, 0.78)
	P.ll = _v(0.06, -0.88, -0.45)
	P.lt = _v(0.05, -0.55, 0.82)
	P.ru = _v(-0.08, -0.85, 0.48)
	P.rl = _v(-0.06, -0.78, -0.62)
	P.rt = _v(-0.05, -0.65, 0.75)
	return P

## PULAR OBSTÁCULO (mureta, janela): "drop" = quanto o quadril desce no corpo (m), o mesmo que
## player.gd usa para levar o corpo por cima do obstáculo
static func _vhip(drop: float) -> float:
	return _stand_hip * (1.0 - drop / 0.95)

## estica os braços para a frente e para baixo, mãos indo para o topo do obstáculo
static func vault_reach() -> Dictionary:
	var P := stand()
	P.lay = 34.0
	P.hip = _vhip(0.04)
	P.bend = 4.0
	P.neck = 12.0
	P.head = 18.0
	P.la = _v(0.26, -0.5, 0.82)
	P.lf = _v(0.12, -0.78, 0.6)
	P.lh = _v(0.06, -0.95, 0.3)
	P.ra = _v(-0.26, -0.5, 0.82)
	P.rf = _v(-0.12, -0.78, 0.6)
	P.rh = _v(-0.06, -0.95, 0.3)
	P.lu = _v(0.06, -1, 0.2)
	P.ll = _v(0.04, -1, -0.2)
	P.lt = _v(0.05, -0.5, 0.86)
	P.ru = _v(-0.06, -1, -0.05)
	P.rl = _v(-0.04, -0.95, -0.3)
	P.rt = _v(-0.05, -0.6, 0.8)
	return P

## mãos apoiadas em cima, braços esticados empurrando, quadril de lado e pernas encolhidas passando
static func vault_tuck() -> Dictionary:
	var P := stand()
	P.lay = 22.0
	P.hip = _vhip(0.30)
	P.sway = 32.0
	P.roll = 10.0
	P.bend = 8.0
	P.neck = 10.0
	P.head = 18.0
	P.twist = -18.0
	P.la = _v(0.34, -0.9, 0.28)
	P.lf = _v(0.12, -0.97, 0.18)
	P.lh = _v(0.05, -1, 0.15)
	P.ra = _v(-0.34, -0.9, 0.28)
	P.rf = _v(-0.12, -0.97, 0.18)
	P.rh = _v(-0.05, -1, 0.15)
	P.lu = _v(0.42, 0.12, 0.9)
	P.ll = _v(0.12, -0.82, -0.55)
	P.lt = _v(0.1, -0.55, 0.82)
	P.ru = _v(0.12, 0.02, 0.99)
	P.rl = _v(-0.05, -0.78, -0.62)
	P.rt = _v(-0.05, -0.6, 0.8)
	return P

## passou: solta as mãos, braços abrem para equilibrar e as pernas descem para a chegada
static func vault_over() -> Dictionary:
	var P := stand()
	P.lay = 10.0
	P.hip = _vhip(0.16)
	P.sway = 10.0
	P.bend = 4.0
	P.head = 10.0
	P.la = _v(0.6, -0.72, 0.3)
	P.lf = _v(0.4, -0.5, 0.75)
	P.lh = _v(0.3, -0.5, 0.8)
	P.ra = _v(-0.6, -0.72, 0.3)
	P.rf = _v(-0.4, -0.5, 0.75)
	P.rh = _v(-0.3, -0.5, 0.8)
	P.lu = _v(0.08, -0.9, 0.38)
	P.ll = _v(0.05, -0.97, 0.05)
	P.lt = _v(0.05, -0.5, 0.86)
	P.ru = _v(-0.08, -0.96, 0.12)
	P.rl = _v(-0.05, -0.97, -0.18)
	P.rt = _v(-0.05, -0.55, 0.83)
	return P

## aterrissagem: o corpo amortece (quadril desce, joelhos dobram, braços à frente) com os pés no chão
static func land_impact() -> Dictionary:
	var P := crouch()
	P.hip = 0.40
	P.lay = 13.0
	P.bend = 6.0
	P.head = 10.0
	P.la = _v(0.32, -0.93, 0.12)
	P.lf = _v(0.18, -0.82, 0.45)
	P.ra = _v(-0.32, -0.93, 0.12)
	P.rf = _v(-0.18, -0.82, 0.45)
	P.lfoot = _v(0.01, 0.0, 0.03)
	P.rfoot = _v(-0.01, 0.0, -0.02)
	P.lheel = 0.0
	P.rheel = 0.0
	P.lt = _v(0.12, 0, 1)
	P.rt = _v(-0.12, 0, 1)
	return P

static func _mix(A: Dictionary, B: Dictionary, t: float) -> Dictionary:
	var o := {}
	for k in A:
		if not B.has(k):
			o[k] = A[k]
		elif A[k] is Vector3:
			o[k] = (A[k] as Vector3).lerp(B[k], t)
		elif A[k] is Vector2:
			o[k] = (A[k] as Vector2).lerp(B[k], t)
		elif A[k] is Array:
			var arr := []
			for i in (A[k] as Array).size():
				arr.append(lerpf(float(A[k][i]), float(B[k][i]), t))
			o[k] = arr
		elif k == "hip":
			# "em pé" (-1) vira a altura de verdade do quadril: a passagem nunca afunda o corpo no chão
			var ha: float = A[k] if A[k] >= 0.0 else _stand_hip
			var hb: float = B[k] if B[k] >= 0.0 else _stand_hip
			o[k] = lerpf(ha, hb, t)
		else:
			o[k] = lerpf(A[k], B[k], t)
	return o

# ---------------- aplicação no esqueleto ----------------
static func _apply(P: Dictionary) -> void:
	var D = _D
	D.base_rot = _base
	for b in D.names:
		D.lrot[b] = _l0t[b]
	D.update()
	var lay := deg_to_rad(P.lay)
	var pyaw: float = P.get("pyaw", 0.0)       # giro só do quadril (andar/correr): os pés continuam no lugar
	var body := Quaternion(Vector3.UP, deg_to_rad(P.sway + pyaw)) * Quaternion(Vector3.BACK, deg_to_rad(P.roll)) * Quaternion(Vector3.RIGHT, lay)
	D.set_world("Hips", (body * D.wrot["Hips"]).normalized())
	var side: Vector3 = body * Vector3.RIGHT
	var up: Vector3 = body * Vector3.UP
	# tronco arqueado e girando para compensar o quadril
	for b in ["Spine", "Spine1", "Spine2"]:
		if D.wrot.has(b):
			var q := Quaternion(side, deg_to_rad(P.bend) / 3.0) * Quaternion(up, deg_to_rad(P.twist) / 3.0)
			if P.has("sroll") and b != "Spine":
				# (feminina) a cintura gira contra a inclinação do quadril: metade em cada osso acima da bacia
				q = Quaternion(body * Vector3.BACK, deg_to_rad(float(P.sroll)) * 0.5) * q
			D.set_world(b, (q * D.wrot[b]).normalized())
	# cabeça erguida, olhando para a frente (gira contra o balanço do quadril)
	var yaw_fix := Quaternion(Vector3.UP, -deg_to_rad(P.sway) * 0.8 - deg_to_rad(pyaw + P.twist) * 0.9 + deg_to_rad(P.get("hyaw", 0.0)))
	if D.wrot.has("Neck"):
		D.set_world("Neck", (Quaternion(side, -deg_to_rad(P.neck)) * D.wrot["Neck"]).normalized())
	if D.wrot.has("Head"):
		D.set_world("Head", (yaw_fix * Quaternion(side, -deg_to_rad(P.head)) * D.wrot["Head"]).normalized())
	# olhos (emotes): sobem/descem e viram junto com o que a cabeça acompanha
	if P.has("eyes"):
		var ev: Vector2 = P.eyes
		for eb in ["Bip01_LEye", "Bip01_REye"]:
			if D.wrot.has(eb):
				D.set_world(eb, (Quaternion(Vector3.UP, deg_to_rad(ev.x)) * Quaternion(side, -deg_to_rad(ev.y)) * D.wrot[eb]).normalized())
	var yq := Quaternion(Vector3.UP, deg_to_rad(P.sway))
	for s in ["Left", "Right"]:
		var k := "l" if s == "Left" else "r"
		D.aim(s + "Arm", s + "ForeArm", yq * (P[k + "a"] as Vector3))
		D.aim(s + "ForeArm", s + "Hand", yq * (P[k + "f"] as Vector3))
		# palma virada (emotes, "rtw"/"ltw" em graus; + = palma para cima com o antebraço à frente): o antebraço leva a
		# maior parte do giro (o rádio gira em volta da ulna) e a mão o resto, sem torcer o punho
		var tw: float = deg_to_rad(float(P.get(k + "tw", 0.0))) * (1.0 if s == "Right" else -1.0)
		if tw != 0.0 and D.wpos.has(s + "Hand") and D.wpos.has(s + "HandMiddle1"):
			var fa: Vector3 = ((D.wpos[s + "Hand"] as Vector3) - (D.wpos[s + "ForeArm"] as Vector3)).normalized()
			D.set_world(s + "ForeArm", (Quaternion(fa, tw * 0.65) * (D.wrot[s + "ForeArm"] as Quaternion)).normalized())
		D.aim(s + "Hand", s + "HandMiddle1", yq * (P[k + "h"] as Vector3))
		if tw != 0.0 and D.wpos.has(s + "HandMiddle1"):
			var ha: Vector3 = ((D.wpos[s + "HandMiddle1"] as Vector3) - (D.wpos[s + "Hand"] as Vector3)).normalized()
			D.set_world(s + "Hand", (Quaternion(ha, tw * 0.35) * (D.wrot[s + "Hand"] as Quaternion)).normalized())
		if P.has(k + "fg"):
			_curl_each(s, P[k + "fg"])           # cada dedo: polegar, indicador, médio, anelar, mínimo
		elif P.get("fist", 0.0) > 0.0:
			_curl(s, P.fist)
		if P.has(k + "foot") and _footref.has(s) and _toe_dir.has(s):
			# perna calculada: o pé vai para o lugar pedido, apoiado no chão mesmo com o quadril baixo
			var drop: float = 0.0 if P.hip < 0.0 else _hipref - (_ground + P.hip * _H)
			var off: Vector3 = P[k + "foot"]
			var fr: Vector3 = _footref[s]
			var hc: Vector3 = D.wpos["Hips"]
			var hx: float = P.get("hx", 0.0)          # quadril deslocado para o lado: o pé fica onde está
			var ank := Vector3(fr.x + (off.x - hx) * _H, fr.y + drop + off.y * _H, fr.z + off.z * _H)
			ank = hc + yq * (ank - hc)
			var head: Vector3 = yq * (P[k + "t"] as Vector3)
			_plant_leg(s, ank, head, deg_to_rad(P.get(k + "heel", 0.0)), yq * Vector3(0.12 if s == "Left" else -0.12, 0, 1))
		else:
			D.aim(s + "UpLeg", s + "Leg", yq * (P[k + "u"] as Vector3))
			D.aim(s + "Leg", s + "Foot", yq * (P[k + "l"] as Vector3))
			D.aim(s + "Foot", s + "ToeBase", yq * (P[k + "t"] as Vector3))   # deitado / no ar: segue a perna

## perna apoiada: "ank" é onde fica o tornozelo com a sola reta no chão; "heel" levanta o calcanhar
## (o pé gira na ponta, que continua no chão). O tornozelo não dobra além do que um tornozelo de
## verdade dobra: se a canela deitar demais, o calcanhar sobe sozinho (como quem fica na ponta do pé).
static func _plant_leg(s: String, ank: Vector3, head: Vector3, heel: float, pole: Vector3) -> void:
	var D = _D
	var r: Vector3 = _toe_dir[s]
	var e0 := asin(clampf(-r.y, -1.0, 1.0))      # inclinação do pé reto (pose de referência)
	var fl: float = _foot_len[s]
	var hd := Vector3(head.x, 0, head.z).normalized()
	if heel < 0.0:
		# ponta do pé levantada (calcanhar encostando): o pé gira em volta do calcanhar
		var th := -heel
		var up_ := _heel_dn * cos(th) + _heel_bk * sin(th)
		var fw_ := _heel_bk * cos(th) - _heel_dn * sin(th)
		var tgt0 := ank + Vector3(0, up_ - _heel_dn, 0) + hd * (fw_ - _heel_bk)
		_leg_ik(s, tgt0, pole)
		_orient_foot(s, hd * cos(e0 - th) + Vector3(0, -sin(e0 - th), 0))
		return
	var e := e0 + clampf(heel, 0.0, HEEL_MAX)
	for it in 6:
		var tgt := ank + Vector3(0, fl * (sin(e) - sin(e0)), 0) + hd * fl * (cos(e0) - cos(e))
		_leg_ik(s, tgt, pole)
		var shin: Vector3 = (D.wpos[s + "Leg"] as Vector3) - (D.wpos[s + "Foot"] as Vector3)
		var ang := shin.angle_to(hd * cos(e) + Vector3(0, -sin(e), 0))
		if ang >= ANKLE_MIN - 0.005 or e >= e0 + HEEL_MAX:
			break
		e = minf(e + (ANKLE_MIN - ang) * 0.75 + 0.004, e0 + HEEL_MAX)
	_orient_foot(s, hd * cos(e) + Vector3(0, -sin(e), 0))

## pé com a sola reta: gira só para os lados (rumo) e para cima/baixo (calcanhar), nunca "torce" de lado;
## com o calcanhar levantado os dedos ficam retos no chão
static func _orient_foot(s: String, d: Vector3) -> void:
	var D = _D
	if not _foot_rot.has(s):
		D.aim(s + "Foot", s + "ToeBase", d)
		return
	d = d.normalized()
	var r: Vector3 = _toe_dir[s]
	var yaw := atan2(d.x, d.z) - atan2(r.x, r.z)
	var qy := Quaternion(Vector3.UP, yaw)
	var de := asin(clampf(-d.y, -1.0, 1.0)) - asin(clampf(-r.y, -1.0, 1.0))
	var fwd := qy * Vector3(r.x, 0, r.z).normalized()
	var axis := fwd.cross(Vector3.DOWN).normalized()
	var qp := Quaternion(axis, de) if axis.length() > 0.5 else Quaternion.IDENTITY
	D.set_world(s + "Foot", (qp * qy * (_foot_rot[s] as Quaternion)).normalized())
	if D.wrot.has(s + "ToeBase"):
		if de > -0.01:
			D.set_world(s + "ToeBase", (qy * (_toe_rot[s] as Quaternion)).normalized())   # dedos retos no chão
		else:
			D.set_world(s + "ToeBase", (qp * qy * (_toe_rot[s] as Quaternion)).normalized())

## dedos dobrados (mão fechada de leve ao correr, solta ao andar)
const CURL := [0.0, 0.85, 1.2, 0.8]     # dobra (rad) de cada junta dos dedos com a mão fechada
const CURL_T := [0.0, 0.25, 0.45, 0.35]  # polegar
static func _curl(s: String, amt: float) -> void:
	var D = _D
	for b in _fing:
		if not (b as String).begins_with(s):
			continue
		var f: Array = _fing[b]
		var j: int = f[1]
		var ang: float = (CURL_T[j] if f[2] else CURL[j]) * amt
		D.lrot[b] = (Quaternion(f[0] as Vector3, ang) * (_l0t[b] as Quaternion)).normalized()
	D.update()

## dobra cada dedo separado (0 = esticado, 1 = fechado): [polegar, indicador, médio, anelar, mínimo]
static func _curl_each(s: String, amt: Array) -> void:
	var D = _D
	for b in _fing:
		if not (b as String).begins_with(s):
			continue
		var nm: String = b
		var fi := 0 if nm.contains("Thumb") else (1 if nm.contains("Index") else (2 if nm.contains("Middle") else (3 if nm.contains("Ring") else 4)))
		var f: Array = _fing[b]
		var j: int = f[1]
		var ang: float = (CURL_T[j] if f[2] else CURL[j]) * float(amt[fi])
		D.lrot[b] = (Quaternion(f[0] as Vector3, ang) * (_l0t[b] as Quaternion)).normalized()
	D.update()

## eixo de dobrar de cada dedo, medido na pose de referência: o dedo gira em direção à palma
static func _finger_axes() -> void:
	var D = _D
	for sd in ["Left", "Right"]:
		var h: String = sd + "Hand"
		if not (D.wpos.has(h) and D.wpos.has(sd + "HandIndex1") and D.wpos.has(sd + "HandPinky1") and D.wpos.has(sd + "HandMiddle1")):
			continue
		var across: Vector3 = (D.wpos[sd + "HandIndex1"] as Vector3) - (D.wpos[sd + "HandPinky1"] as Vector3)
		var along: Vector3 = (D.wpos[sd + "HandMiddle1"] as Vector3) - (D.wpos[h] as Vector3)
		var palm := across.cross(along).normalized() * (-1.0 if sd == "Left" else 1.0)
		for fg in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for j in [1, 2, 3]:
				var b := "%sHand%s%d" % [sd, fg, j]
				var c := "%sHand%s%d" % [sd, fg, j + 1]
				if not D.wpos.has(b):
					continue
				var dir: Vector3
				if D.wpos.has(c):
					dir = (D.wpos[c] as Vector3) - (D.wpos[b] as Vector3)
				else:
					dir = (D.wpos[b] as Vector3) - (D.wpos[D.parent[b]] as Vector3)
				var ax := dir.cross(palm).normalized()
				if ax.length() < 0.5:
					continue
				var pr: Quaternion = D.wrot[D.parent[b]]
				_fing[b] = [pr.inverse() * ax, j, fg == "Thumb"]

## perna de 2 ossos: acha o joelho (lei dos cossenos) para o tornozelo chegar no alvo; o joelho aponta para "pole"
static func _leg_ik(s: String, target: Vector3, pole: Vector3) -> void:
	var D = _D
	var hj: Vector3 = D.wpos[s + "UpLeg"]
	var v := target - hj
	var L1: float = _len1[s]
	var L2: float = _len2[s]
	var d := clampf(v.length(), absf(L1 - L2) + 0.001, L1 + L2 - 0.001)
	var vn := v.normalized()
	var p := (pole - vn * pole.dot(vn)).normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var knee := hj + vn * a + p * h
	D.aim(s + "UpLeg", s + "Leg", knee - hj)
	D.aim(s + "Leg", s + "Foot", (hj + vn * d) - (D.wpos[s + "Leg"] as Vector3))

static func _key(out: Animation, tr: Dictionary, hp: int, t: float, P: Dictionary) -> void:
	_apply(P)
	_key_out(out, tr, hp, t, P)

## grava a pose que está no esqueleto de trabalho (depois do _apply)
static func _key_out(out: Animation, tr: Dictionary, hp: int, t: float, P: Dictionary) -> void:
	var D = _D
	for b in tr:
		var p: String = D.parent[b]
		var pr: Quaternion = _skel_rot if p == "" else D.wrot[p]
		out.rotation_track_insert_key(tr[b], t, (pr.inverse() * (D.wrot[b] as Quaternion)).normalized())
	# altura do quadril (o corpo desce até o chão)
	var hy: float = _hipref if P.hip < 0.0 else _ground + P.hip * _H
	out.position_track_insert_key(hp, t, _hips0 + _skel_rot.inverse() * Vector3(P.get("hx", 0.0) * _H, hy - _hipref, 0))

# ---------------- natação (swim.gd) ----------------
## direção (normalizada) de x, y, z
static func _n(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z).normalized()

## BOIANDO parado: em pé na água, cabeça para fora, braços abertos na frente "remando" de lado e pernas
## pedalando devagar (uma de cada vez)
static func swim_idle(ph := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	P.lay = 10.0 + 2.0 * sin(a * 2.0)
	P.neck = -6.0
	P.head = -4.0
	var sc := sin(a * 2.0)
	P.la = _n(0.75, -0.32, 0.45 + 0.25 * sc)
	P.lf = _n(0.35 + 0.35 * sc, -0.22, 0.9)
	P.lh = _n(0.3 + 0.45 * sc, -0.3, 0.85)
	P.ra = _n(-0.75, -0.32, 0.45 + 0.25 * sc)
	P.rf = _n(-0.35 - 0.35 * sc, -0.22, 0.9)
	P.rh = _n(-0.3 - 0.45 * sc, -0.3, 0.85)
	for sd in [1.0, -1.0]:
		var k := "l" if sd > 0.0 else "r"
		var c := a + (0.0 if sd > 0.0 else PI)
		P[k + "u"] = _n(sd * 0.16, -0.85, 0.35 + 0.3 * sin(c))
		P[k + "l"] = _n(sd * 0.08, -0.95, -0.25 + 0.3 * cos(c))
		P[k + "t"] = _n(sd * 0.05, -0.6, -0.8)
	return P

## CRAWL na superfície: de barriga, cabeça para a frente, um braço passa por cima da água enquanto o outro
## puxa por baixo do corpo; o corpo gira um pouco com cada braçada e as pernas batem rápido
static func swim_crawl(ph := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	P.lay = 80.0
	P.bend = -6.0
	P.neck = 26.0
	P.head = 14.0
	P.roll = 22.0 * sin(a)
	P.twist = -8.0 * sin(a)
	for sd in [1.0, -1.0]:
		var k := "l" if sd > 0.0 else "r"
		var t := a + (0.0 if sd > 0.0 else PI)
		# t = 0: braço esticado na frente; 90: puxando embaixo; 180: junto do quadril; 270: voltando por cima
		var arm := _n(sd * (0.18 + 0.2 * maxf(0.0, -sin(t))), -sin(t) * 0.95, cos(t))
		var bendk := maxf(0.0, sin(t))                    # puxando: cotovelo dobra um pouco
		var hi := maxf(0.0, -sin(t))                      # voltando por cima: cotovelo alto, mão solta
		P[k + "a"] = arm
		P[k + "f"] = _n(arm.x * 0.6, arm.y - 0.5 * bendk - 0.6 * hi, arm.z + 0.35 * bendk)
		P[k + "h"] = _n(arm.x * 0.5, arm.y - 0.6 * bendk - 0.9 * hi, arm.z + 0.4 * bendk)
		var kick := sin(a * 3.0 + (0.0 if sd > 0.0 else PI))
		P[k + "u"] = _n(sd * 0.07, -0.08 + 0.22 * kick, -1.0)
		P[k + "l"] = _n(sd * 0.05, -0.02 + 0.32 * kick, -1.0)
		P[k + "t"] = _n(sd * 0.03, 0.25, -1.0)
	P.fist = 0.05
	return P

## NADO DE PEITO embaixo d'água: corpo deitado, braços abrem para os lados, recolhem no peito e esticam de
## novo para a frente; as pernas dobram para os lados e chutam para trás juntas
static func swim_under(ph := 0.0) -> Dictionary:
	var P := stand()
	P.lay = 88.0
	P.neck = 18.0
	P.head = 8.0
	var u := ph
	for sd in [1.0, -1.0]:
		var k := "l" if sd > 0.0 else "r"
		var fwd := _n(sd * 0.12, 0.05, 1.0)
		var out := _n(sd * 0.95, -0.25, 0.15)
		var chest := _n(sd * 0.35, -0.9, 0.2)
		var arm: Vector3
		var fore: Vector3
		if u < 0.35:
			var t := smoothstep(0.0, 0.35, u)
			arm = fwd.slerp(out, t)
			fore = fwd.slerp(_n(sd * 0.5, -0.7, 0.4), t)
		elif u < 0.55:
			var t := smoothstep(0.35, 0.55, u)
			arm = out.slerp(chest, t)
			fore = _n(sd * 0.5, -0.7, 0.4).slerp(_n(-sd * 0.4, -0.2, 0.9), t)
		else:
			var t := smoothstep(0.55, 0.9, u)
			arm = chest.slerp(fwd, t)
			fore = _n(-sd * 0.4, -0.2, 0.9).slerp(fwd, t)
		P[k + "a"] = arm
		P[k + "f"] = fore
		P[k + "h"] = fore
		# pernas: esticadas -> dobram abrindo (0.45..0.65) -> chutam para trás (0.65..0.85)
		var bend := smoothstep(0.4, 0.62, u) * (1.0 - smoothstep(0.66, 0.85, u))
		P[k + "u"] = _n(sd * (0.06 + 0.35 * bend), -0.5 * bend - 0.05, -1.0 + 0.5 * bend)
		P[k + "l"] = _n(sd * (0.04 + 0.45 * bend), 0.45 * bend, -1.0)
		P[k + "t"] = _n(sd * (0.03 + 0.4 * bend), 0.3, -1.0)
	return P

## MERGULHANDO: de cabeça para baixo, braços esticados na direção da cabeça fazendo braçada de peito curta,
## pernas juntas batendo como golfinho
static func swim_down(ph := 0.0) -> Dictionary:
	var P := swim_under(ph)
	P.lay = 138.0 + 4.0 * sin(TAU * ph)
	P.neck = 6.0
	P.head = 4.0
	var w := sin(TAU * ph * 2.0)
	for sd in [1.0, -1.0]:
		var k := "l" if sd > 0.0 else "r"
		P[k + "u"] = _n(sd * 0.05, 0.62 + 0.18 * w, -0.78)
		P[k + "l"] = _n(sd * 0.04, 0.68 + 0.3 * w, -0.72)
		P[k + "t"] = _n(sd * 0.03, 0.85, -0.5)
	return P

## SUBINDO para a superfície: em pé, olhando para cima, braços puxam a água de cima para baixo pelos lados
## e as pernas batem
static func swim_up(ph := 0.0) -> Dictionary:
	var P := stand()
	var a := TAU * ph
	P.lay = -4.0
	P.neck = -18.0
	P.head = -16.0
	var t := 0.5 + 0.5 * sin(a)          # 1 = braços em cima, 0 = puxou até embaixo
	for sd in [1.0, -1.0]:
		var k := "l" if sd > 0.0 else "r"
		var arm := _n(sd * (0.35 + 0.5 * (1.0 - absf(t * 2.0 - 1.0))), -1.0 + 1.9 * t, 0.15)
		P[k + "a"] = arm
		P[k + "f"] = _n(arm.x * 0.8, arm.y + 0.2, 0.35)
		P[k + "h"] = _n(arm.x * 0.7, arm.y + 0.1, 0.4)
		var kick := sin(a * 2.0 + (0.0 if sd > 0.0 else PI))
		P[k + "u"] = _n(sd * 0.08, -1.0, 0.25 * kick)
		P[k + "l"] = _n(sd * 0.05, -1.0, -0.1 + 0.35 * kick)
		P[k + "t"] = _n(sd * 0.03, -0.75, -0.6)
	return P

static func _clip(lib: AnimationLibrary, name: String, length: float, loop: bool, pose_at: Callable, root: Node3D, skel: Skeleton3D) -> void:
	var out := Animation.new()
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var base := str(root.get_path_to(skel)) + ":"
	var tr := {}
	var bones: Array = DZAnim.BAKE.duplicate()
	var P0: Dictionary = pose_at.call(0.0)
	if P0.get("fist", 0.0) > 0.0 or P0.has("rfg") or P0.has("lfg"):
		bones.append_array(_fing.keys())
	if P0.has("eyes"):
		bones.append_array(["Bip01_LEye", "Bip01_REye"])
	for b in bones:
		if _D.parent.has(b):
			var t := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(t, NodePath(base + b))
			tr[b] = t
	var hp := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hp, NodePath(base + "Hips"))
	var n := int(ceil(length * FPS))
	if _fem and not _clr.is_empty():
		_clip_fem(out, tr, hp, n, length, loop, pose_at)
	else:
		for i in n + 1:
			var t := length * i / n
			_key(out, tr, hp, t, pose_at.call(t / length))
	lib.add_animation(name, out)

## feminina: os braços que entram no corpo são corrigidos em cada quadro (_clr_fix). A correção de cada braço vira
## [quanto o punho andou (no espaço do ombro), giro do cotovelo em volta da linha ombro-punho, giro de cada dedo], que
## vale em qualquer pose; isto é suavizado no tempo (o maior dos vizinhos, depois média; a janela é de ~5 cm do
## caminho do punho/cotovelo: larga no braço parado, curta no golpe rápido; no clipe em ciclo dá a volta) e
## aplicado de novo em cada quadro (sem tranco). Se ainda assim o quadro entra mais no corpo que a correção dele
## sozinho, corrige de novo ali
static func _clip_fem(out: Animation, tr: Dictionary, hp: int, n: int, length: float, loop: bool, pose_at: Callable) -> void:
	var D = _D
	var lados := {}
	for s in ["Left", "Right"]:
		if not (D.wpos.has(s + "Hand") and D.wpos.has(s + "Arm") and D.wpos.has(s + "ForeArm")):
			continue
		var bs: Array = [s + "Arm", s + "ForeArm", s + "Hand"]
		var dd: Array = []
		for b in D.names:
			if String(b).begins_with(s + "Hand") and b != s + "Hand":
				bs.append(b)
				if tr.has(b):
					dd.append(b)
		lados[s] = [bs, dd]
	var Ps := []
	var C := []       # por quadro: {lado: [punho (espaço do ombro), giro do cotovelo, {dedo: giro (eixo * ângulo)}]}
	var W0 := []      # por quadro: {lado: [punho, giro da mão no mundo, {dedo: giro local}, cotovelo]} sem ajuste
	var RES := []     # por quadro: quanto ainda entra depois da correção do próprio quadro
	for i in n + 1:
		var t := length * i / n
		var P: Dictionary = pose_at.call(t / length)
		Ps.append(P)
		_apply(P)
		var base := {}
		var orig := {}
		for s in lados:
			for b in lados[s][0]:
				base[b] = D.lrot[b]
			var dd := {}
			for b in lados[s][1]:
				dd[b] = D.lrot[b]
			orig[s] = [D.wpos[s + "Hand"], D.wrot[s + "Hand"], dd, D.wpos[s + "ForeArm"]]
		W0.append(orig)
		var pm := _clr_presa(t, 0.0)
		_clr_fix(tr, pm)
		RES.append(_clr_pior(_clr_listas(tr, pm))[0])
		var cc := {}
		var fim := {}
		for s in lados:
			var par: String = D.parent[s + "Arm"]
			var Wf: Vector3 = D.wpos[s + "Hand"]
			var dg := {}
			for b in lados[s][1]:
				var r := _qlog((D.lrot[b] as Quaternion) * (base[b] as Quaternion).inverse())
				if r.length() > 1e-6:
					dg[b] = r
			cc[s] = [(D.wrot[par] as Quaternion).inverse() * (Wf - (orig[s][0] as Vector3)), 0.0, dg]
			fim[s] = [Wf, D.wpos[s + "ForeArm"]]
		# giro do cotovelo: comparado com o braço da pose levado (2 ossos) ao mesmo punho
		for s in lados:
			var Wf: Vector3 = fim[s][0]
			var Ef: Vector3 = fim[s][1]
			for b in lados[s][0]:
				D.lrot[b] = base[b]
			D.update()
			if (Wf - (orig[s][0] as Vector3)).length() > 1e-5:
				_clr_ik(s, Wf)
			var S: Vector3 = D.wpos[s + "Arm"]
			var ax := (Wf - S).normalized()
			var u1: Vector3 = (D.wpos[s + "ForeArm"] as Vector3) - S
			var u2: Vector3 = Ef - S
			u1 -= ax * u1.dot(ax)
			u2 -= ax * u2.dot(ax)
			if u1.length() > 1e-4 and u2.length() > 1e-4:
				cc[s][1] = atan2(ax.dot(u1.cross(u2)), u1.dot(u2))
		C.append(cc)
	var m := n if loop else n + 1
	var idx := func(i: int) -> int:
		return posmod(i, m) if loop else clampi(i, 0, n)
	# janela de cada quadro/lado (em quadros): ~5 cm do caminho do punho ou do cotovelo, de 1,5 a 4
	var JN := []
	for i in m:
		var jj := {}
		for s in lados:
			var o0: Array = W0[idx.call(i - 1)][s]
			var o1: Array = W0[idx.call(i + 1)][s]
			var v := maxf(((o1[0] as Vector3) - (o0[0] as Vector3)).length(), ((o1[3] as Vector3) - (o0[3] as Vector3)).length()) * 0.5 * _unit
			jj[s] = clampf(0.05 / maxf(v, 0.0001), 1.5, 4.0)
		JN.append(jj)
	# o maior dos vizinhos (metade da janela), cada parte
	var C2 := []
	for i in m:
		var cc := {}
		for s in lados:
			var bw := Vector3.ZERO
			var bg := 0.0
			var bd := {}
			var rm := int(round(float(JN[i][s]) * 0.5))
			for k in range(-rm, rm + 1):
				var c: Array = C[idx.call(i + k)][s]
				if (c[0] as Vector3).length() > bw.length():
					bw = c[0]
				if absf(float(c[1])) > absf(bg):
					bg = c[1]
				for b in c[2]:
					if not bd.has(b) or (c[2][b] as Vector3).length() > (bd[b] as Vector3).length():
						bd[b] = c[2][b]
			cc[s] = [bw, bg, bd]
		C2.append(cc)
	# média (gaussiana de meia janela)
	var C3 := []
	for i in m:
		var cc := {}
		for s in lados:
			var aw := Vector3.ZERO
			var ag := 0.0
			var ad := {}
			var ws := 0.0
			var sg := maxf(0.01, float(JN[i][s]) * 0.5)
			var rg := int(ceil(2.0 * sg))
			for k in range(-rg, rg + 1):
				var w := exp(-float(k * k) / (2.0 * sg * sg))
				var c: Array = C2[idx.call(i + k)][s]
				aw += (c[0] as Vector3) * w
				ag += float(c[1]) * w
				for b in c[2]:
					ad[b] = (ad.get(b, Vector3.ZERO) as Vector3) + (c[2][b] as Vector3) * w
				ws += w
			for b in ad:
				ad[b] = (ad[b] as Vector3) / ws
			cc[s] = [aw / ws, ag / ws, ad]
		C3.append(cc)
	for i in n + 1:
		var t := length * i / n
		_apply(Ps[i])
		for s in lados:
			var c: Array = C3[idx.call(i)][s]
			var dW: Vector3 = (D.wrot[D.parent[s + "Arm"]] as Quaternion) * (c[0] as Vector3)
			if dW.length() > 1e-5:
				_clr_ik(s, (D.wpos[s + "Hand"] as Vector3) + dW)
			if absf(float(c[1])) > 1e-5:
				var ax := ((D.wpos[s + "Hand"] as Vector3) - (D.wpos[s + "Arm"] as Vector3)).normalized()
				var hr: Quaternion = D.wrot[s + "Hand"]
				D.set_world(s + "Arm", (Quaternion(ax, float(c[1])) * (D.wrot[s + "Arm"] as Quaternion)).normalized())
				D.set_world(s + "Hand", hr)
			for b in c[2]:
				D.lrot[b] = (_qexp(c[2][b]) * (D.lrot[b] as Quaternion)).normalized()
			D.update()
		# mãos segurando objeto: o giro da mão e os dedos voltam para os da pose (a suavização trouxe dos vizinhos);
		# "leva": as mãos andam juntas (a média do que andaram); "fixa": o punho volta; perto da pegada entra aos poucos
		var pr := _clr_presa(t, 0.15)
		var lv: Array = []
		for s in pr:
			if float(pr[s][0]) > 0.0 and W0[i].has(s):
				lv.append(s)
		if not lv.is_empty():
			var dv := Vector3.ZERO
			for s in lv:
				dv += (D.wpos[s + "Hand"] as Vector3) - (W0[i][s][0] as Vector3)
			dv /= float(lv.size())
			if lv.size() > 1:
				# o mesmo deslocamento nas duas, só até onde os dois braços alcançam
				for it in 8:
					var bad := false
					for s in lv:
						var S: Vector3 = D.wpos[s + "Arm"]
						var L: float = ((D.wpos[s + "ForeArm"] as Vector3) - S).length() + ((D.wpos[s + "Hand"] as Vector3) - (D.wpos[s + "ForeArm"] as Vector3)).length()
						if ((W0[i][s][0] as Vector3) + dv - S).length() > L * 0.99:
							bad = true
					if not bad:
						break
					dv *= 0.7
			for s in lv:
				_clr_volta(s, W0[i][s], (W0[i][s][0] as Vector3) + dv, float(pr[s][0]))
		for s in pr:
			if float(pr[s][1]) > 0.0 and W0[i].has(s):
				_clr_volta(s, W0[i][s], W0[i][s][0], float(pr[s][1]))
		# a suavização deixou entrar mais que a correção do quadro sozinho: corrige de novo
		var pm := _clr_presa(t, 0.0)
		var rs := float(_clr_pior(_clr_listas(tr, pm))[0])
		if rs > float(RES[i]) + 0.002 / _unit and rs > 0.003 / _unit:
			_clr_fix(tr, pm)
		_key_out(out, tr, hp, t, Ps[i])

## pontos dos dois braços (para medir), cada um no seu modo
static func _clr_listas(tr: Dictionary, presa: Dictionary) -> Dictionary:
	var D = _D
	var L := {}
	for s in ["Left", "Right"]:
		if D.wpos.has(s + "Hand") and D.wpos.has(s + "Arm") and D.wpos.has(s + "ForeArm"):
			L[s] = _clr_lista(s, tr, int(presa.get(s, 0)))
	return L

## mão s volta (peso w) para o punho alvo, o giro da mão e os dedos da pose o = [punho, giro, {dedo: giro local}]
static func _clr_volta(s: String, o: Array, alvo: Vector3, w: float) -> void:
	var D = _D
	var hr: Quaternion = (D.wrot[s + "Hand"] as Quaternion).slerp(o[1], w)
	_clr_ik(s, (D.wpos[s + "Hand"] as Vector3).lerp(alvo, w))
	D.set_world(s + "Hand", hr)
	for b in o[2]:
		D.lrot[b] = (D.lrot[b] as Quaternion).slerp(o[2][b], w)
	D.update()

## mãos segurando objeto no tempo t (das janelas _clr_pega). Com rampa 0: {lado: 1 "fixa" / 2 "leva"} ("fixa"
## ganha); com rampa > 0: {lado: [peso "leva", peso "fixa"]}, o peso caindo suave até zero nessa distância (s) fora
## da janela
static func _clr_presa(t: float, rampa: float) -> Dictionary:
	var out := {}
	for jn in _clr_pega:
		var t0 := float(jn[0])
		var t1 := float(jn[1])
		var md := 2 if jn.size() > 3 and String(jn[3]) == "leva" else 1
		var w := 0.0
		if t >= t0 and t <= t1:
			w = 1.0
		elif rampa > 0.0:
			if t < t0:
				w = 1.0 - smoothstep(0.0, rampa, t0 - t)
			else:
				w = 1.0 - smoothstep(0.0, rampa, t - t1)
		if w <= 0.0:
			continue
		for c in String(jn[2]):
			var s := "Right" if c == "r" else "Left"
			if rampa > 0.0:
				var a: Array = out.get(s, [0.0, 0.0])
				var k := 0 if md == 2 else 1
				a[k] = maxf(float(a[k]), w)
				out[s] = a
			elif int(out.get(s, 0)) != 1:
				out[s] = md
	return out

static func _qlog(q: Quaternion) -> Vector3:
	q = q.normalized()
	if q.w < 0.0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var sn := v.length()
	if sn < 1e-9:
		return Vector3.ZERO
	return v / sn * (2.0 * atan2(sn, q.w))

static func _qexp(r: Vector3) -> Quaternion:
	var a := r.length()
	if a < 1e-9:
		return Quaternion.IDENTITY
	return Quaternion(r / a, a)

## sequência de poses com tempos (0..1), passagem suave entre elas
static func _seq(keys: Array, u: float) -> Dictionary:
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if u <= b[0]:
			var t: float = (u - a[0]) / maxf(0.0001, b[0] - a[0])
			return _mix(a[1], b[1], smoothstep(0.0, 1.0, t))
	return keys[keys.size() - 1][1]

static func build(lib: AnimationLibrary, D, l0t: Dictionary, tgt_base: Quaternion, skel_rot: Quaternion, root: Node3D, skel: Skeleton3D) -> void:
	_D = D
	_l0t = l0t
	_base = tgt_base
	_skel_rot = skel_rot
	var hi := skel.find_bone("Hips")
	if hi < 0 or not D.parent.has("Hips"):
		return
	_hips0 = skel.get_bone_pose_position(hi)
	# medidas na pose de referência: chão (pés), altura do corpo e do quadril
	D.base_rot = tgt_base
	for b in D.names:
		D.lrot[b] = l0t[b]
	D.update()
	_ground = 1e9
	for b in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
		if D.wpos.has(b):
			_ground = minf(_ground, (D.wpos[b] as Vector3).y)
	_hipref = (D.wpos["Hips"] as Vector3).y
	_H = ((D.wpos["Head"] as Vector3).y - _ground) * 1.1 if D.wpos.has("Head") else 1.0
	_ground -= _H * 0.03     # o tornozelo fica um pouco acima do chão
	_stand_hip = (_hipref - _ground) / _H
	for sd in ["Left", "Right"]:
		if D.wpos.has(sd + "Foot") and D.wpos.has(sd + "Leg") and D.wpos.has(sd + "UpLeg"):
			_footref[sd] = D.wpos[sd + "Foot"]
			_hipj[sd] = D.wpos[sd + "UpLeg"]
			_len1[sd] = ((D.wpos[sd + "Leg"] as Vector3) - (D.wpos[sd + "UpLeg"] as Vector3)).length()
			_len2[sd] = ((D.wpos[sd + "Foot"] as Vector3) - (D.wpos[sd + "Leg"] as Vector3)).length()
			if D.wpos.has(sd + "ToeBase"):
				_foot_rot[sd] = D.wrot[sd + "Foot"]
				_toe_rot[sd] = D.wrot[sd + "ToeBase"]
				var td: Vector3 = (D.wpos[sd + "ToeBase"] as Vector3) - (D.wpos[sd + "Foot"] as Vector3)
				_toe_dir[sd] = td.normalized()
				_foot_len[sd] = td.length()
	_finger_axes()
	# metros por unidade do esqueleto (a passada do andar/correr bate com a velocidade do jogo)
	var sc := 1.0
	var nd: Node = skel
	while nd != null and nd != root:
		if nd is Node3D:
			sc *= (nd as Node3D).scale.x
		nd = nd.get_parent()
	_unit = sc * root.scale.x
	_fem = String(root.get_meta("ch", "m")) == "f"
	_heel_dn = HEEL_DN
	_heel_bk = HEEL_BK
	_rapel_q0 = _RAPEL_Q0
	_clr = {}
	if _fem:
		_fem_medidas(root, skel)
	if not so_gestos.is_empty():
		for gid in so_gestos:
			_gesto_clip(lib, String(gid), root, skel)
		return
	# parado: substitui o "Idle" de animação pronta (que era curvado, de joelho dobrado e braços abertos)
	if lib.has_animation("Idle"):
		lib.remove_animation("Idle")
	_clip(lib, "Idle", 6.0, true, func(u): return idle(u), root, skel)
	# lobby: o masculino não esfrega as mãos (ciclo de 12 s); o feminino continua como era
	if String(root.get_meta("ch", "m")) == "f":
		_clip(lib, "IdleLobby", 16.0, true, func(u): return idle_lobby(u), root, skel)
	else:
		_clip(lib, "IdleLobby", 12.0, true, func(u): return idle_lobby(u, false), root, skel)
	var go := [[0.0, stand()], [0.3, kneel()], [0.62, hands()], [1.0, prone()]]
	var up := [[0.0, prone()], [0.35, hands()], [0.68, kneel()], [1.0, stand()]]
	_clip(lib, "GoProne", 1.0, false, func(u): return _seq(go, u), root, skel)
	_clip(lib, "GetUp", 0.85, false, func(u): return _seq(up, u), root, skel)
	_clip(lib, "ProneIdle", 2.6, true, func(u):
		var P := prone()
		P.bend = -14.0 - 1.5 * sin(TAU * u)    # respiração
		P.hip = 0.115 + 0.004 * sin(TAU * u)
		return P, root, skel)
	_clip(lib, "ProneCrawl", 1.4, true, func(u): return crawl(u), root, skel)
	# agachar
	_clip(lib, "CrouchIdle", 2.4, true, func(u):
		var P := crouch()
		P.hip += 0.004 * sin(TAU * u)       # respiração
		P.bend += 1.2 * sin(TAU * u)
		return P, root, skel)
	_clip(lib, "CrouchWalk", 0.61, true, func(u): return crouch_walk(u), root, skel)
	# emotes
	for en in EMOTE_CLIPS:
		var nm: String = en
		_clip(lib, nm, float(EMOTE_CLIPS[nm][0]), false, func(u): return emote_pose(nm, u), root, skel)
	for gid in GESTOS:
		_gesto_clip(lib, gid, root, skel)
	# caído (ferido), se arrastando, levantando e reanimando o parceiro
	var gd := [[0.0, stand()], [0.35, kneel()], [1.0, down_idle()]]
	_clip(lib, "GoDown", 0.8, false, func(u): return _seq(gd, u), root, skel)
	_clip(lib, "DownIdle", 1.3, true, func(u): return down_idle(u), root, skel)
	_clip(lib, "DownCrawl", 1.6, true, func(u): return down_crawl(u), root, skel)
	var ru := [[0.0, down_idle()], [0.45, kneel()], [1.0, stand()]]
	_clip(lib, "ReviveUp", 0.9, false, func(u): return _seq(ru, u), root, skel)
	_clip(lib, "Revive", 0.9, true, func(u): return revive(u), root, skel)
	# adrenalina: ajoelhado aplicando (repete, respirando) e levantando dali (sem voltar para o chão)
	_clip(lib, "AdrenKneel", 2.4, true, func(u): return adren_kneel(u), root, skel)
	var st0 := stand()
	st0["hyaw"] = 0.0
	var au := [[0.0, adren_kneel()], [1.0, st0]]
	_clip(lib, "AdrenUp", 0.8, false, func(u): return _seq(au, u), root, skel)
	# trocando o pneu do carro (ajoelhado do lado da roda)
	_clip(lib, "TireChange", 1.6, true, func(u): return tire_change(u), root, skel)
	# morrer
	var dk := [[0.0, stand()], [0.28, dead_kneel()], [1.0, dead_prone()]]
	_clip(lib, "Death", 1.15, false, func(u): return _seq(dk, u), root, skel)
	# no ar: queda livre, mergulho e paraquedas
	_clip(lib, "FreeFall", 1.6, true, func(u): return free_fall(u), root, skel)
	_clip(lib, "SwimIdle", 2.2, true, func(u): return swim_idle(u), root, skel)
	_clip(lib, "Swim", 1.5, true, func(u): return swim_crawl(u), root, skel)
	_clip(lib, "SwimUnder", 1.7, true, func(u): return swim_under(u), root, skel)
	_clip(lib, "SwimDown", 1.5, true, func(u): return swim_down(u), root, skel)
	_clip(lib, "SwimUp", 1.2, true, func(u): return swim_up(u), root, skel)
	_clip(lib, "FreeDive", 1.6, true, func(u): return free_dive(u), root, skel)
	_clip(lib, "ChuteHang", 2.6, true, func(u): return chute_hang(u), root, skel)
	_clip(lib, "ChuteL", 2.6, true, func(u): return chute_hang(u, -1.0), root, skel)
	_clip(lib, "ChuteR", 2.6, true, func(u): return chute_hang(u, 1.0), root, skel)
	_clip(lib, "ChuteBrake", 2.6, true, func(u): return chute_hang(u, 0.0, 1.0), root, skel)
	# asa de planar (asa.gd): abrir, planar, curvas, mergulho, frear, chegando no chão e o pouso de três apoios
	var wo := [[0.0, jump_air()], [0.32, wing_spread()], [0.74, wing_glide(0.0)], [1.0, wing_glide(0.0)]]
	_clip(lib, "WingOpen", 0.62, false, func(u): return _seq(wo, u), root, skel)
	_clip(lib, "WingGlide", 2.0, true, func(u): return wing_glide(u), root, skel)
	_clip(lib, "WingL", 2.0, true, func(u): return wing_glide(u, -1.0), root, skel)
	_clip(lib, "WingR", 2.0, true, func(u): return wing_glide(u, 1.0), root, skel)
	_clip(lib, "WingDive", 2.0, true, func(u): return wing_glide(u, 0.0, 1.0), root, skel)
	_clip(lib, "WingBrake", 2.0, true, func(u): return wing_glide(u, 0.0, 0.0, 1.0), root, skel)
	_clip(lib, "WingFlare", 1.2, true, func(u): return wing_flare(u), root, skel)
	var wl := [[0.0, wing_touch()], [0.13, wing_hero(0.0)], [0.52, wing_hero(1.0)], [0.8, wing_rise()], [1.0, _wing_stand()]]
	_clip(lib, "WingLand", 1.25, false, func(u): return _seq(wl, u), root, skel)
	# veículos: dirigindo (reto, virando para a esquerda/direita), pilotando, subindo na corda
	_clip(lib, "Drive", 3.0, true, func(u): return drive(u), root, skel)
	_clip(lib, "DriveL", 3.0, true, func(u): return drive(u, -1.0), root, skel)
	_clip(lib, "DriveR", 3.0, true, func(u): return drive(u, 1.0), root, skel)
	_clip(lib, "Pilot", 3.0, true, func(u): return pilot(u), root, skel)
	_clip(lib, "Ride", 6.0, true, func(u): return ride(u), root, skel)
	_clip(lib, "RideOut", 6.0, true, func(u): return ride_out(u), root, skel)
	_clip(lib, "Sit", 6.0, true, func(u): return bench(u), root, skel)
	_clip(lib, "Moto", 3.0, true, func(u): return moto(u), root, skel)
	_clip(lib, "MotoL", 3.0, true, func(u): return moto(u, -1.0), root, skel)
	_clip(lib, "MotoR", 3.0, true, func(u): return moto(u, 1.0), root, skel)
	_clip(lib, "MotoPush", 1.1, true, func(u): return moto_push(u), root, skel)
	_clip(lib, "MotoPas", 6.0, true, func(u): return moto_pas(u), root, skel)
	_clip(lib, "RopeClimb", 1.2, true, func(u): return rope_climb(u), root, skel)
	_clip(lib, "RopeSlide", 0.8, true, func(u): return rope_slide(u), root, skel)
	_clip(lib, "Rapel", 0.8, true, func(u): return rapel(u), root, skel)
	# andar e correr (substituem os de antes)
	var GS := gaits()
	for nm in GS:
		var G: Dictionary = GS[nm]
		var hips := _gait_hips(G)
		_clip(lib, nm, G.T, true, func(u): return _gait_pose(G, u, hips), root, skel)
	# andar mirando: frente, lados e (o da frente ao contrário) para trás
	for nm in AIM_GAITS:
		var G2: Dictionary = AIM_GAITS[nm]
		var hips2 := _gait_hips(G2)
		_clip(lib, nm, G2.T, true, func(u): return _gait_pose(G2, u, hips2), root, skel)
	var GF: Dictionary = AIM_GAITS["AimWalkF"]
	var hipsF := _gait_hips(GF)
	_clip(lib, "AimWalkB", GF.T, true, func(u): return _gait_pose(GF, 1.0 - u, hipsF), root, skel)
	# pulo
	var jp := [[0.0, jump_push()], [0.4, jump_push()], [1.0, jump_air()]]
	_clip(lib, "JumpUp", 0.32, false, func(u): return _seq(jp, u), root, skel)
	_clip(lib, "JumpAir", 1.2, true, func(u): return jump_air(u), root, skel)
	var ld := [[0.0, land_impact()], [0.22, land_impact()], [1.0, stand_ik()]]
	_clip(lib, "Land", 0.45, false, func(u): return _seq(ld, u), root, skel)
	var vk := [[0.0, stand()], [0.22, vault_reach()], [0.45, vault_tuck()], [0.62, vault_tuck()], [0.82, vault_over()], [1.0, stand()]]
	_clip(lib, "Vault", 0.85, false, func(u): return _seq(vk, u), root, skel)

# ---------------- FEMININA: medidas do corpo dela e braços que não entram no corpo ----------------
## calcanhar dela (medido na malha): o tornozelo fica 7,3 cm acima da sola e, parada, ela pisa com a ponta dos dedos e o
## calcanhar ~9 mm no ar (o pé veio um pouco esticado); o apoio do calcanhar ao pisar fica um pouco à frente do tornozelo
## para o calcanhar encostar no chão em -15 graus (no masculino 11,4 / 5,0 fazem o mesmo com o pé dele)
const HEEL_DN_F := 7.3
const HEEL_BK_F := -2.0

## ossos do corpo que os braços não podem atravessar (quadril/bumbum, barriga, peito/seios, coxas, pescoço/cabeça)
const _CLR_BONES := ["Hips", "Spine", "Spine1", "Spine2", "LeftUpLeg", "RightUpLeg", "Neck", "Head"]
const _CLR_DH := 2.0           # altura de cada faixa da tabela (unidades do esqueleto, ~cm)
const _CLR_NA := 24            # fatias em volta do eixo (15 graus)
const _CLR_FOLGA := 0.006      # folga (m) entre o braço e a pele depois de corrigir (a roupa por cima tem espessura)
## pontos do braço testados: [osso de cima, osso de baixo, fração entre eles, raio (cm, medido na malha dela), 1 = mão]
const _CLR_PTS := [["Arm", "ForeArm", 0.55, 4.3, 0], ["Arm", "ForeArm", 0.8, 4.2, 0], ["ForeArm", "Hand", 0.0, 4.2, 0],
	["ForeArm", "Hand", 0.33, 3.8, 0], ["ForeArm", "Hand", 0.66, 3.1, 0], ["ForeArm", "Hand", 1.0, 2.6, 1],
	["Hand", "HandMiddle1", 0.5, 1.6, 1], ["Hand", "HandMiddle1", 1.0, 1.3, 1]]
## pele do corpo por osso: [eixo, e1, e2 (no espaço do osso), h0, nh, raios (nh x _CLR_NA; -1 = sem corpo)]
static var _clr := {}
## do gesto: [[início, fim (s), "r"/"l"/"rl", modo], ...] mãos segurando objeto. "fixa": o objeto não anda com a mão
## (no peito, fincado, na boca): punho, giro da mão e dedos ficam, só o cotovelo pode girar; "leva": o objeto vai na
## mão: o giro da mão e os dedos ficam, os punhos podem andar (as duas mãos juntas, do mesmo tanto)
static var _clr_pega: Array = []

## medidas da feminina (build): calcanhar, altura do quadril (rapel) e a pele do tronco/coxas/cabeça para os braços
static func _fem_medidas(root: Node3D, skel: Skeleton3D) -> void:
	_heel_dn = HEEL_DN_F
	_heel_bk = HEEL_BK_F
	var hi := skel.find_bone("Hips")
	_rapel_q0 = (DZAnim._chain(skel, root) * skel.get_bone_global_pose(hi).origin).y * root.scale.x
	_clr_build(root, skel)
	_fem_pes(root, skel)

## pé dela: na pose de referência o pé fica de dedos levantados (calcanhar no chão e dedos ~1 cm no ar). Acerta a
## inclinação do "pé reto" para a sola ficar plana, a altura do tornozelo para a sola encostar no chão e o apoio do
## calcanhar (pisando de dedos para cima), tudo medido na malha dela
static func _fem_pes(root: Node3D, skel: Skeleton3D) -> void:
	var body: MeshInstance3D = null
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			body = n
	if body == null or body.skin == null or body.mesh == null:
		return
	var D = _D
	D.base_rot = _base
	for b in D.names:
		D.lrot[b] = _l0t[b]
	D.update()
	var skin := body.skin
	var bname := {}
	for i in skin.get_bind_count():
		var bi := skin.get_bind_bone(i)
		bname[i] = skel.get_bone_name(bi) if bi >= 0 else String(skin.get_bind_name(i))
	var chao: float = (D.wpos["Hips"] as Vector3).y - _rapel_q0 / _unit
	var fit_dn := 0.0
	var fit_bk := 0.0
	var nfit := 0
	for s in ["Left", "Right"]:
		if not (_foot_rot.has(s) and _toe_dir.has(s) and _toe_rot.has(s)):
			continue
		var A: Vector3 = D.wpos[s + "Foot"]
		var T: Vector3 = D.wpos[s + "ToeBase"]
		var pts := PackedVector3Array()
		for si in body.mesh.get_surface_count():
			var arr := body.mesh.surface_get_arrays(si)
			var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var BI = arr[Mesh.ARRAY_BONES]
			var BW = arr[Mesh.ARRAY_WEIGHTS]
			var nb: int = BI.size() / maxi(1, V.size())
			for i in V.size():
				var wf := 0.0
				var ws := 0.0
				var p := Vector3.ZERO
				for j in nb:
					var w: float = BW[i * nb + j]
					var nm: String = bname.get(BI[i * nb + j], "")
					if w <= 0.0 or not D.wrot.has(nm):
						continue
					p += ((D.wpos[nm] as Vector3) + (D.wrot[nm] as Quaternion) * (skin.get_bind_pose(BI[i * nb + j]) * V[i])) * w
					ws += w
					if nm == s + "Foot" or nm == s + "ToeBase":
						wf += w
				if wf >= 0.5 and ws > 0.99:
					pts.append(p / ws)
		if pts.size() < 30:
			continue
		var fw := Vector3(T.x - A.x, 0, T.z - A.z).normalized()
		var lat := Vector3.UP.cross(fw).normalized()
		var zt := (T - A).dot(fw) - 0.03 / _unit
		var hb := Vector3(0, 1e9, 0)
		var tb := Vector3(0, 1e9, 0)
		for p in pts:
			var z := (p - A).dot(fw)
			if z < 0.0 and p.y < hb.y:
				hb = p
			if z > zt and p.y < tb.y:
				tb = p
		if hb.y > 1e8 or tb.y > 1e8:
			continue
		# sola plana: o pé gira em volta do tornozelo até o calcanhar e a ponta ficarem na mesma altura
		var dl := atan2(tb.y - hb.y, (tb - hb).dot(fw))
		var Q := Quaternion(lat, dl)
		_foot_rot[s] = (Q * (_foot_rot[s] as Quaternion)).normalized()
		_toe_rot[s] = (Q * (_toe_rot[s] as Quaternion)).normalized()
		_toe_dir[s] = (Q * (_toe_dir[s] as Vector3)).normalized()
		var low := 1e9
		for i in pts.size():
			pts[i] = A + Q * (pts[i] - A)
			low = minf(low, pts[i].y)
		# tornozelo na altura em que a sola encosta no chão (onde a perna alcança)
		var fr: Vector3 = _footref[s]
		fr.y += chao - low
		_footref[s] = fr
		# apoio do calcanhar (pisando de dedos para cima, 4 a 28 graus), no mesmo modelo do masculino: um ponto "dn"
		# abaixo (a altura do tornozelo sobre a sola) e "bk" atrás do tornozelo, com bk tirado de quanto o tornozelo
		# sobe na malha ao girar o pé
		var d0 := A.y - low
		var s22 := 0.0
		var r2 := 0.0
		for k in range(1, 8):
			var th := deg_to_rad(4.0 * k)
			var Qu := Quaternion(lat, -th)
			var lo := 1e9
			for p in pts:
				lo = minf(lo, (A + Qu * (p - A)).y)
			var dd := (A.y - lo) - d0
			s22 += sin(th) * sin(th)
			r2 += sin(th) * (dd - d0 * (cos(th) - 1.0))
		fit_dn += d0
		fit_bk += r2 / s22
		nfit += 1
	if nfit > 0:
		_heel_dn = fit_dn / nfit
		_heel_bk = fit_bk / nfit

static func _clr_build(root: Node3D, skel: Skeleton3D) -> void:
	_clr = {}
	var body: MeshInstance3D = null
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			body = n
	if body == null or body.skin == null or body.mesh == null:
		return
	var D = _D
	D.base_rot = _base
	for b in D.names:
		D.lrot[b] = _l0t[b]
	D.update()
	var skin := body.skin
	var bind := {}          # índice do bind -> nome do osso (só os do corpo)
	for i in skin.get_bind_count():
		var bi := skin.get_bind_bone(i)
		var nm := skel.get_bone_name(bi) if bi >= 0 else String(skin.get_bind_name(i))
		if nm in _CLR_BONES and D.wrot.has(nm):
			bind[i] = nm
	# eixo de cada osso (no espaço do osso): tronco e cabeça em pé (vertical da referência), coxa do quadril ao joelho
	var eixo := {}
	for nm0 in _CLR_BONES:
		var nm: String = nm0
		if not D.wrot.has(nm):
			continue
		var qi: Quaternion = (D.wrot[nm] as Quaternion).inverse()
		var ax: Vector3 = qi * Vector3.UP
		if nm.ends_with("UpLeg"):
			var lg := nm.replace("UpLeg", "Leg")
			ax = ((D.lpos[lg] as Vector3)).normalized() if D.lpos.has(lg) else ax
		var e1: Vector3 = qi * Vector3.BACK
		e1 = (e1 - ax * e1.dot(ax)).normalized()
		eixo[nm] = [ax, e1, ax.cross(e1)]
	# pontos da pele no espaço de cada osso: os vértices e amostras dentro dos triângulos (a malha é rala, só os
	# vértices deixam buracos na tabela); um vértice entra em todo osso que pesa >= 0,3 nele
	var pts := {}
	for nm in eixo:
		pts[nm] = PackedVector3Array()
	for si in body.mesh.get_surface_count():
		var arr := body.mesh.surface_get_arrays(si)
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var BI = arr[Mesh.ARRAY_BONES]
		var BW = arr[Mesh.ARRAY_WEIGHTS]
		var IX = arr[Mesh.ARRAY_INDEX]
		var nb: int = BI.size() / maxi(1, V.size())
		var vb := []          # vértice -> {osso: índice do bind}
		vb.resize(V.size())
		for i in V.size():
			var dv := {}
			for j in nb:
				var w: float = BW[i * nb + j]
				var bidx: int = BI[i * nb + j]
				if w >= 0.3 and bind.has(bidx):
					dv[bind[bidx]] = bidx
					(pts[bind[bidx]] as PackedVector3Array).append(skin.get_bind_pose(bidx) * V[i])
			vb[i] = dv
		var idx := PackedInt32Array()
		if IX is PackedInt32Array and (IX as PackedInt32Array).size() > 0:
			idx = IX
		else:
			for i in V.size():
				idx.append(i)
		for t in idx.size() / 3:
			var i0: int = idx[t * 3]
			var i1: int = idx[t * 3 + 1]
			var i2: int = idx[t * 3 + 2]
			var d0: Dictionary = vb[i0]
			for nm in d0:
				if not ((vb[i1] as Dictionary).has(nm) and (vb[i2] as Dictionary).has(nm)):
					continue
				var bpose: Transform3D = skin.get_bind_pose(d0[nm])
				var q0: Vector3 = bpose * V[i0]
				var q1: Vector3 = bpose * V[i1]
				var q2: Vector3 = bpose * V[i2]
				var ed := maxf(q0.distance_to(q1), maxf(q1.distance_to(q2), q2.distance_to(q0)))
				var n := clampi(int(ceil(ed / 0.8)), 1, 12)
				if n < 2:
					continue
				var arrp: PackedVector3Array = pts[nm]
				for a in range(0, n + 1):
					for b2 in range(0, n + 1 - a):
						var c := n - a - b2
						if a == n or b2 == n or c == n:
							continue
						arrp.append((q0 * float(a) + q1 * float(b2) + q2 * float(c)) / float(n))
				pts[nm] = arrp
	for nm in eixo:
		var P: PackedVector3Array = pts[nm]
		if P.size() < 20:
			continue
		var E: Array = eixo[nm]
		var ax: Vector3 = E[0]
		var hmin := 1e9
		var hmax := -1e9
		for q in P:
			var h := (q as Vector3).dot(ax)
			hmin = minf(hmin, h)
			hmax = maxf(hmax, h)
		var nh := int(ceil((hmax - hmin) / _CLR_DH)) + 1
		var R := PackedFloat32Array()
		R.resize(nh * _CLR_NA)
		R.fill(-1.0)
		for q in P:
			var h := q.dot(ax)
			var rv := q - ax * h
			var ia := int(fposmod(atan2(rv.dot(E[2]), rv.dot(E[1])) / TAU * _CLR_NA + 0.5, _CLR_NA)) % _CLR_NA
			var ih := clampi(int(round((h - hmin) / _CLR_DH)), 0, nh - 1)
			R[ih * _CLR_NA + ia] = maxf(R[ih * _CLR_NA + ia], rv.length())
		# buracos que sobraram: média dos vizinhos (em volta e em cima/embaixo)
		for pass_ in 2:
			var R2 := R.duplicate()
			for ih in nh:
				for ia in _CLR_NA:
					if R[ih * _CLR_NA + ia] >= 0.0:
						continue
					var acc := 0.0
					var k := 0
					for nbh in [[ih, ia + 1], [ih, ia - 1], [ih + 1, ia], [ih - 1, ia]]:
						var jh: int = nbh[0]
						if jh < 0 or jh >= nh:
							continue
						var v: float = R[jh * _CLR_NA + posmod(int(nbh[1]), _CLR_NA)]
						if v >= 0.0:
							acc += v
							k += 1
					if k >= 2:
						R2[ih * _CLR_NA + ia] = acc / k
			R = R2
		_clr[nm] = [ax, E[1], E[2], hmin, nh, R]

## quanto o ponto p (espaço do esqueleto) com raio rr entra na pele do osso b: [quanto, direção para fora]
static func _clr_pen(b: String, p: Vector3, rr: float) -> Array:
	var C: Array = _clr[b]
	var D = _D
	var q: Vector3 = (D.wrot[b] as Quaternion).inverse() * (p - (D.wpos[b] as Vector3))
	var ax: Vector3 = C[0]
	var h := q.dot(ax)
	var nh: int = C[4]
	var fh := (h - float(C[3])) / _CLR_DH
	if fh < 0.0 or fh > float(nh - 1):
		return [0.0, Vector3.ZERO]
	var rv := q - ax * h
	var r := rv.length()
	var fa := fposmod(atan2(rv.dot(C[2]), rv.dot(C[1])) / TAU * _CLR_NA, _CLR_NA)
	var R: PackedFloat32Array = C[5]
	var i0 := int(fh)
	var i1 := mini(i0 + 1, nh - 1)
	var th := fh - float(i0)
	var a0 := int(fa) % _CLR_NA
	var a1 := (a0 + 1) % _CLR_NA
	var ta := fa - floorf(fa)
	var acc := 0.0
	var ws := 0.0
	for c in [[i0, a0, (1.0 - th) * (1.0 - ta)], [i0, a1, (1.0 - th) * ta], [i1, a0, th * (1.0 - ta)], [i1, a1, th * ta]]:
		var v: float = R[int(c[0]) * _CLR_NA + int(c[1])]
		if v >= 0.0:
			acc += v * float(c[2])
			ws += float(c[2])
	if ws < 0.5:
		return [0.0, Vector3.ZERO]
	var pen := acc / ws + rr - r
	if pen <= 0.0 or r < 1e-4:
		return [0.0, Vector3.ZERO]
	return [pen, (D.wrot[b] as Quaternion) * (rv / r)]

## braços (feminina) depois da pose: se a mão, um dedo, o antebraço ou o braço entra no corpo, corrige o mínimo para
## só encostar (com folga para a roupa). A cada passo pega o ponto que mais entra e tenta, na ordem: cotovelo girando
## em volta da linha ombro-punho (a mão fica onde está); o antebraço inteiro indo para fora (o braço gira no ombro e
## o antebraço e a mão mantêm o giro); o punho indo para fora (o braço refaz os 2 ossos, a mão mantém o giro); o dedo
## dobrando. Um passo que não melhora é desfeito e vai para o próximo; se nenhum melhora, para. O punho anda no
## máximo _CLR_MAX. presa = {lado: 0 livre / 1 "fixa" / 2 "leva"} (ver _clr_pega)
const _CLR_MAX := 0.25
static func _clr_fix(tr: Dictionary, presa := {}) -> void:
	var D = _D
	var lim := 0.0008 / _unit
	var leva: Array = []
	var grupos: Array = []
	for s in ["Left", "Right"]:
		if not (D.wpos.has(s + "Hand") and D.wpos.has(s + "Arm") and D.wpos.has(s + "ForeArm")):
			continue
		if int(presa.get(s, 0)) == 2:
			leva.append(s)
		else:
			grupos.append([s])
	if not leva.is_empty():
		grupos.append(leva)
	for g in grupos:
		var listas := {}
		var W0 := {}
		var ossos: Array = []
		for s in g:
			listas[s] = _clr_lista(s, tr, int(presa.get(s, 0)))
			W0[s] = D.wpos[s + "Hand"]
			for b in D.names:
				if String(b).begins_with(s + "Hand") or b == s + "Arm" or b == s + "ForeArm":
					ossos.append(b)
		var cur: Array = _clr_pior(listas)
		for it in 16:
			if float(cur[0]) < lim:
				break
			var s: String = cur[1]
			var md := int(presa.get(s, 0))
			var passos: Array
			match int(cur[4]):
				0:
					passos = ["giro", "ante", "punho", "fora"]
				1:
					passos = ["punho", "mao", "fora"]
				_:
					passos = ["punho", "mao", "dedo", "fora"]
			if md == 1:
				passos = ["giro"]
			elif md == 2:
				passos = ["giro", "punho", "frente", "fora", "ante"]
			var ok := false
			for ps in passos:
				var salvo := {}
				for b in ossos:
					salvo[b] = D.lrot[b]
				if not _clr_passo(String(ps), g, cur, W0):
					for b in salvo:
						D.lrot[b] = salvo[b]
					D.update()
					continue
				var nv: Array = _clr_pior(listas)
				if float(nv[0]) < float(cur[0]) - 0.0002 / _unit:
					cur = nv
					ok = true
					break
				for b in salvo:
					D.lrot[b] = salvo[b]
				D.update()
			if not ok:
				break

## pontos de um braço para medir: [osso a, osso b, fração, raio (cm), tipo (0 braço/antebraço, 1 punho/mão, 2 dedo),
## dedo da base (para dobrar) ou ""]; modo "fixa" só o braço e o antebraço; modo "leva" sem dobrar dedo
static func _clr_lista(s: String, tr: Dictionary, md: int) -> Array:
	var lista: Array = []
	for pt in _CLR_PTS:
		if md == 1 and int(pt[4]) != 0:
			continue
		lista.append([s + String(pt[0]), s + String(pt[1]), pt[2], pt[3], pt[4], ""])
	if md == 1:
		return lista
	for fg in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
		var f1: String = s + "Hand" + fg + "1"
		var f2: String = s + "Hand" + fg + "2"
		var f3: String = s + "Hand" + fg + "3"
		var base: String = f1 if tr.has(f1) and md == 0 else ""
		lista.append([f2, f3, 0.0, 0.9, 2, base])
		lista.append([f2, f3, 1.0, 0.85, 2, base])
		lista.append([f2, f3, 1.8, 0.75, 2, base])      # ponta do dedo
	return lista

## o ponto que mais entra no corpo: [quanto, lado, ponto, normal, tipo, dedo da base, osso a, fração]
static func _clr_pior(listas: Dictionary) -> Array:
	var D = _D
	var best := [0.0, "", Vector3.ZERO, Vector3.ZERO, 0, "", "", 0.0]
	for s in listas:
		for pt in listas[s]:
			if not (D.wpos.has(pt[0]) and D.wpos.has(pt[1])):
				continue
			var p: Vector3 = (D.wpos[pt[0]] as Vector3).lerp(D.wpos[pt[1]], float(pt[2]))
			var rr := float(pt[3]) * 0.01 / _unit
			for b in _clr:
				var r: Array = _clr_pen(b, p, rr)
				if float(r[0]) > float(best[0]):
					best = [r[0], s, p, r[1], pt[4], pt[5], pt[0], pt[2]]
	return best

## um passo da correção (false se não se aplica)
static func _clr_passo(ps: String, g: Array, cur: Array, W0: Dictionary) -> bool:
	var D = _D
	var s: String = cur[1]
	var bp: Vector3 = cur[2]
	var bn: Vector3 = cur[3]
	var d: float = float(cur[0]) + _CLR_FOLGA / _unit
	var S: Vector3 = D.wpos[s + "Arm"]
	var E: Vector3 = D.wpos[s + "ForeArm"]
	var W: Vector3 = D.wpos[s + "Hand"]
	var cap := _CLR_MAX / _unit
	match ps:
		"giro":
			var ax := (W - S).normalized()
			var ef := ax.cross(bp - S).dot(bn)
			if absf(ef) < 0.05 * (bp - S).length():
				return false
			var hr: Quaternion = D.wrot[s + "Hand"]
			D.set_world(s + "Arm", (Quaternion(ax, clampf(d / ef, -0.3, 0.3)) * (D.wrot[s + "Arm"] as Quaternion)).normalized())
			D.set_world(s + "Hand", hr)
			return true
		"ante":
			# o cotovelo anda para fora (na esfera do braço); antebraço e mão vão junto sem girar
			var u := (E - S).normalized()
			var f := 1.0 if String(cur[6]) != s + "Arm" else maxf(0.3, float(cur[7]))
			var dl := bn * (d / f)
			dl -= u * dl.dot(u)
			var dw: Vector3 = W + dl - (W0[s] as Vector3)
			if dw.length() > cap:
				dl = (W0[s] as Vector3) + dw.normalized() * cap - W
				dl -= u * dl.dot(u)
			if dl.length() < 0.0005 / _unit:
				return false
			var fr: Quaternion = D.wrot[s + "ForeArm"]
			var hr: Quaternion = D.wrot[s + "Hand"]
			var e2 := (E + dl - S).normalized() * (E - S).length()
			D.set_world(s + "Arm", (Quaternion(u, e2.normalized()) * (D.wrot[s + "Arm"] as Quaternion)).normalized())
			D.set_world(s + "ForeArm", fr)
			D.set_world(s + "Hand", hr)
			# modo "leva": a outra mão anda o mesmo tanto (se não alcança, o passo não vale)
			var dm: Vector3 = (D.wpos[s + "Hand"] as Vector3) - W
			for s2 in g:
				if s2 != s:
					if _clr_alcance(s2, dm) < 0.999:
						return false
					_clr_ik(s2, (D.wpos[s2 + "Hand"] as Vector3) + dm)
			return true
		"punho", "frente", "fora":
			# o punho anda para fora (no máximo _CLR_MAX desde o começo); no modo "leva" as duas mãos andam juntas
			# ("frente": para a frente do peito; "fora": para longe do eixo do corpo, na horizontal)
			var dv := bn * d
			if ps == "frente":
				var fw := ((D.wpos["LeftArm"] as Vector3) - (D.wpos["RightArm"] as Vector3)).cross(Vector3.UP).normalized()
				dv = fw * (d / maxf(0.3, absf(fw.dot(bn))))
			elif ps == "fora":
				var rd: Vector3 = bp - (D.wpos["Hips"] as Vector3)
				rd.y = 0.0
				if rd.length() < 1e-4:
					return false
				rd = rd.normalized()
				dv = rd * (d / maxf(0.3, absf(rd.dot(bn))))
			for s2 in g:
				var dw: Vector3 = (D.wpos[s2 + "Hand"] as Vector3) + dv - (W0[s2] as Vector3)
				if dw.length() > cap:
					dv = (W0[s2] as Vector3) + dw.normalized() * cap - (D.wpos[s2 + "Hand"] as Vector3)
			if g.size() > 1:
				# as duas mãos juntas: só até onde os dois braços alcançam
				for s2 in g:
					dv *= _clr_alcance(s2, dv)
			if dv.length() < 0.0005 / _unit:
				return false
			for s2 in g:
				_clr_ik(s2, (D.wpos[s2 + "Hand"] as Vector3) + dv)
			return true
		"mao":
			# a mão gira no punho para o ponto sair (ponto longe do punho)
			var v: Vector3 = bp - W
			if v.length() < 0.003 / _unit:
				return false
			var ax := v.cross(bn)
			if ax.length() < 1e-6:
				return false
			return _clr_eixo(s + "Hand", ax.normalized(), bp, bn, d, 0.3, 0.25)
		"dedo":
			var bb: String = cur[5]
			if bb == "" or not _fing.has(bb):
				return false
			var fax: Vector3 = (D.wrot[D.parent[bb]] as Quaternion) * (_fing[bb][0] as Vector3)
			return _clr_eixo(bb, fax.normalized(), bp, bn, d, 0.3, 0.3)
	return false

## quanto (0..1) do deslocamento dv do punho de s o braço alcança (sem esticar demais nem dobrar demais)
static func _clr_alcance(s: String, dv: Vector3) -> float:
	var D = _D
	var S: Vector3 = D.wpos[s + "Arm"]
	var E: Vector3 = D.wpos[s + "ForeArm"]
	var W: Vector3 = D.wpos[s + "Hand"]
	var L1 := (E - S).length()
	var L2 := (W - E).length()
	var lo := absf(L1 - L2) + 0.02 * (L1 + L2)
	var hi := (L1 + L2) * 0.99
	var ok := func(k: float) -> bool:
		var dd := (W + dv * k - S).length()
		return dd >= lo and dd <= hi
	if ok.call(1.0):
		return 1.0
	if not ok.call(0.0):
		return 0.0
	var a := 0.0
	var b := 1.0
	for it in 8:
		var c := (a + b) * 0.5
		if ok.call(c):
			a = c
		else:
			b = c
	return a

## braço s refeito por 2 ossos para o punho ir a Wn: o cotovelo continua para o mesmo lado e a mão mantém o giro
static func _clr_ik(s: String, Wn: Vector3) -> void:
	var D = _D
	var S: Vector3 = D.wpos[s + "Arm"]
	var E: Vector3 = D.wpos[s + "ForeArm"]
	var W: Vector3 = D.wpos[s + "Hand"]
	var hr: Quaternion = D.wrot[s + "Hand"]
	var L1 := (E - S).length()
	var L2 := (W - E).length()
	var v := Wn - S
	var dd := clampf(v.length(), absf(L1 - L2) + 0.01, (L1 + L2) * 0.999)
	var vn := v.normalized()
	var sw := (W - S).normalized()
	var pole := (E - S) - sw * (E - S).dot(sw)
	var p := pole - vn * pole.dot(vn)
	if p.length() < 1e-4:
		p = Vector3.DOWN - vn * vn.dot(Vector3.DOWN)
	p = p.normalized()
	var a := (L1 * L1 + dd * dd - L2 * L2) / (2.0 * dd)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	D.aim(s + "Arm", s + "ForeArm", (S + vn * a + p * h) - S)
	D.aim(s + "ForeArm", s + "Hand", (S + vn * dd) - (D.wpos[s + "ForeArm"] as Vector3))
	D.set_world(s + "Hand", hr)

## gira o osso b em volta do eixo ax (mundo) para o ponto p andar d na direção n (para o lado que for preciso)
static func _clr_eixo(b: String, ax: Vector3, p: Vector3, n: Vector3, d: float, cap: float, ef_min: float) -> bool:
	var D = _D
	var v: Vector3 = p - (D.wpos[b] as Vector3)
	var ef := ax.cross(v).dot(n)
	if absf(ef) < ef_min * v.length() or v.length() < 1e-6:
		return false
	D.set_world(b, (Quaternion(ax, clampf(d / ef, -cap, cap)) * (D.wrot[b] as Quaternion)).normalized())
	return true
