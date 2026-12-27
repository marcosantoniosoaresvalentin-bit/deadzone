## "Bandeira" (comemoração com a bandeira do DEADZONE, 5,4 s):
## 0-0,4 antecipa (o ombro direito recua, olha a mão) e a mão direita vai à frente com a palma para cima;
## 0,4-0,9 a bandeira materializa na mão, que fecha na haste (0,48-0,58) e sente o peso, haste em pé, a cabeça subindo
## junto; 0,84-1,04 traz a haste para o meio e a esquerda pega abaixo da direita (fecha em 1,0); 1,04 impulso (abaixa
## um pouco) e 1,04-1,32 as duas erguem bem alto, peito aberto, olhando para cima; 1,32-1,52 prepara (o topo vai para
## a esquerda dele) e agita em quatro arcos acima da cabeça: 1,52-1,88 para a direita dele, 1,88-2,22 para a esquerda,
## 2,22-2,56 direita, 2,56-2,9 esquerda (a esquerda é o eixo no peito, a direita empurra; no fim de cada arco o pano
## passa para trás da haste; tronco, quadril e cabeça acompanham com atraso); 2,9-3,12 desce para a frente-esquerda
## dele e a haste escorrega pelas mãos frouxas; 3,12-3,26 ergue e 3,26-3,38 golpe para baixo: a ponta bate no chão em
## 3,38 (joelhos dobram, tronco vem junto) e a bandeira fica fincada (âncora "raiz"); 3,5-3,92 solta (a direita passa
## na frente da barriga), mãos na cintura, peito estufado, olhando orgulhoso para a bandeira (aceno 4,15-4,45);
## 4,6-4,98 olha para a frente; 4,7-5,0 a bandeira some, ainda fincada; 5,0-5,4 volta à pose parada.
## Finca na frente-ESQUERDA dele (à direita de quem olha): o pano sai para +X do objeto, então na frente-direita ele
## cobriria o corpo para a câmera do saguão (ou, virado para fora, mostraria a estampa espelhada).
## As mãos seguram a haste de verdade: a cada quadro os braços são calculados (IK de dois ossos, com o cotovelo
## escolhido para o pulso dobrar pouco) para a pegada da direita (âncora "rh" de scripts/gesto_obj.gd) e a da
## esquerda caírem na haste, com o polegar ao longo dela; o giro do objeto em volta da haste foi calculado da mesma
## pose para o pano seguir o movimento.
extends RefCounted

const PO = preload("res://scripts/poses.gd")
const CLIP := "Emote_Bandeira"
const LEN := 5.4
## mãos segurando objeto ([início, fim (s), "r"/"l"/"rl", "fixa"/"leva"]): no corpo feminino o ajuste dos braços
## (_clr_pega em scripts/poses.gd) mantém a pegada nessas horas
const PEGA := [[0.45, 0.95, "r", "leva"], [0.95, 3.1, "rl", "leva"], [3.1, 3.56, "rl", "fixa"]]
const ICONE := 4.1

const _FINCA := Vector3(0.26, 0.54, 0.4)      # fincada: origem do objeto na âncora "raiz" (ponta 1 cm no chão)
const _DESL := 0.52                           # para fincar a haste escorrega: a direita segura 0,52 m acima da origem
const _ESP := 0.28                            # da mão direita até a esquerda, na haste

const OBJ = preload("res://scripts/gestos/obj_bandeira.gd").OBJ   # dados do objeto em arquivo separado (a partida não carrega a animação)

# ---------------- esqueleto (masculino), medido na pose de referência: metros, espaço do personagem ----------------
const _HM_M := 1.70881                        # altura do corpo (as frações de "hip"/"hx" são disto)
const _HIP0_M := Vector3(0.0, 0.8981, -0.0050)
const _SP0_M := Vector3(0.0, 0.9979, -0.0299)
const _SP1_M := Vector3(0.0, 1.1476, -0.0249)
const _SP2_M := Vector3(0.0, 1.3012, -0.0499)
const _PESC0_M := Vector3(0.0, 1.5018, -0.0449)     # pescoço: os ombros são filhos dele neste esqueleto
const _OMBRO_R_M := Vector3(-0.2145, 1.4170, -0.0399)
const _OMBRO_L_M := Vector3(0.2145, 1.4170, -0.0399)
const _LB_M := 0.26143                        # braço
const _LA_M := 0.2177                         # antebraço
## âncora da mão fechada (gesto_obj.gd) na referência (braço solto): eixos X, Y, Z e posição a partir do pulso
const _ANC_R_M := [Vector3(0.9819, 0, -0.1895), Vector3(0.1895, 0, 0.9819), Vector3(0, -1, 0), Vector3(0.0275, -0.0636, -0.0050)]
const _ANC_L_M := [Vector3(0.9819, 0, 0.1895), Vector3(-0.1895, 0, 0.9819), Vector3(0, -1, 0), Vector3(-0.0275, -0.0636, -0.0050)]
## o corpo em uso: o masculino acima, ou o da feminina medido no esqueleto dela (_corpo)
static var _HM: float = _HM_M
static var _HIP0: Vector3 = _HIP0_M
static var _SP0: Vector3 = _SP0_M
static var _SP1: Vector3 = _SP1_M
static var _SP2: Vector3 = _SP2_M
static var _PESC0: Vector3 = _PESC0_M
static var _OMBRO_R: Vector3 = _OMBRO_R_M
static var _OMBRO_L: Vector3 = _OMBRO_L_M
static var _LB: float = _LB_M
static var _LA: float = _LA_M
static var _ANC_R: Array = _ANC_R_M
static var _ANC_L: Array = _ANC_L_M
static var _corpo_id := 0

## escolhe o corpo: o masculino (constantes acima, exatas) ou o da feminina, medido uma vez na pose de referência
## do esqueleto que está sendo montado (mesmas medidas, mesmo espaço)
static func _corpo() -> void:
	if not PO._fem:
		_HM = _HM_M
		_HIP0 = _HIP0_M
		_SP0 = _SP0_M
		_SP1 = _SP1_M
		_SP2 = _SP2_M
		_PESC0 = _PESC0_M
		_OMBRO_R = _OMBRO_R_M
		_OMBRO_L = _OMBRO_L_M
		_LB = _LB_M
		_LA = _LA_M
		_ANC_R = _ANC_R_M
		_ANC_L = _ANC_L_M
		_corpo_id = 0
		return
	var D = PO._D
	if _corpo_id == D.get_instance_id():
		return
	_corpo_id = D.get_instance_id()
	D.base_rot = PO._base
	for b in D.names:
		D.lrot[b] = PO._l0t[b]
	D.update()
	var u: float = PO._unit
	_HM = PO._H * u
	_HIP0 = _pos(D, "Hips")
	_SP0 = _pos(D, "Spine")
	_SP1 = _pos(D, "Spine1")
	_SP2 = _pos(D, "Spine2")
	_PESC0 = _pos(D, "Neck")
	_OMBRO_R = _pos(D, "RightArm")
	_OMBRO_L = _pos(D, "LeftArm")
	_LB = ((D.wpos["RightForeArm"] as Vector3) - (D.wpos["RightArm"] as Vector3)).length() * u
	_LA = ((D.wpos["RightHand"] as Vector3) - (D.wpos["RightForeArm"] as Vector3)).length() * u
	_ANC_R = _anc(D, "Right")
	_ANC_L = _anc(D, "Left")

## junta b da referência em metros no espaço do personagem (quadril na altura em pé)
static func _pos(D, b: String) -> Vector3:
	var p: Vector3 = D.wpos[b]
	var u: float = PO._unit
	return Vector3(p.x * u, PO._rapel_q0 + (p.y - PO._hipref) * u, p.z * u)

## âncora da mão (a mesma conta de gesto_obj.gd _mao) na referência: eixos e posição a partir do pulso
static func _anc(D, s: String) -> Array:
	var w: Vector3 = D.wpos[s + "Hand"]
	var i: Vector3 = D.wpos[s + "HandIndex1"]
	var m: Vector3 = D.wpos[s + "HandMiddle1"]
	var p: Vector3 = D.wpos[s + "HandPinky1"]
	var f := (m - w).normalized()
	var a := i - p
	a = (a - f * a.dot(f)).normalized()
	var n := (i - w).cross(p - w).normalized()
	if s == "Left":
		n = -n
	return [a.cross(f), a, f, (m - w) * 0.62 * PO._unit + n * 0.028]

const _GRIP := [0.62, 0.84, 0.9, 0.92, 0.94]          # mão fechada na haste
const _FROUXA := [0.45, 0.6, 0.66, 0.7, 0.74]         # afrouxa para a haste escorregar
const _ABERTA := [0.18, 0.1, 0.1, 0.13, 0.18]         # mão aberta (pegar / soltar)
const _CINTURA := [0.3, 0.14, 0.18, 0.22, 0.28]       # mão na cintura

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func _v2(x: float, y: float) -> Vector2:
	return Vector2(x, y)

## distância do ponto q ao segmento a-b
static func _dseg(q: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var k := clampf((q - a).dot(ab) / maxf(1e-9, ab.length_squared()), 0.0, 1.0)
	return (q - (a + ab * k)).length()

static func _ss(a: float, b: float, t: float) -> float:
	return smoothstep(a, b, t)

## sobe e desce (0..1..0) entre a e b
static func _bump(t: float, a: float, b: float) -> float:
	if t <= a or t >= b:
		return 0.0
	return sin(PI * (t - a) / (b - a))

## direção da haste (para o topo): "lado" graus (+ = topo para a direita do personagem), "tras" graus (+ = para trás)
static func _dir(lado: float, tras: float) -> Vector3:
	var l := deg_to_rad(lado)
	var b := deg_to_rad(tras)
	return Vector3(-sin(l) * cos(b), cos(l) * cos(b), -sin(b))

## curva suave (Catmull-Rom) por chaves [t, Vector3]; [t, Vector3, 0] = para nessa chave
static func _curva(K: Array, t: float) -> Vector3:
	var n := K.size()
	if t <= float(K[0][0]):
		return K[0][1]
	if t >= float(K[n - 1][0]):
		return K[n - 1][1]
	var i := 0
	while t > float(K[i + 1][0]):
		i += 1
	var t0: float = K[i][0]
	var t1: float = K[i + 1][0]
	var dt := t1 - t0
	var s := (t - t0) / dt
	var s2 := s * s
	var s3 := s2 * s
	var p0: Vector3 = K[i][1]
	var p1: Vector3 = K[i + 1][1]
	return p0 * (2.0 * s3 - 3.0 * s2 + 1.0) + _tang(K, i) * dt * (s3 - 2.0 * s2 + s) + p1 * (3.0 * s2 - 2.0 * s3) + _tang(K, i + 1) * dt * (s3 - s2)

static func _tang(K: Array, i: int) -> Vector3:
	if i == 0 or i == K.size() - 1 or (K[i] as Array).size() > 2:
		return Vector3.ZERO
	return ((K[i + 1][1] as Vector3) - (K[i - 1][1] as Vector3)) / (float(K[i + 1][0]) - float(K[i - 1][0]))

# ---------------- cinemática dos braços (a mesma conta de poses.gd _apply) ----------------
## giro do peito e onde ficam os ombros: [giro, ombro direito, ombro esquerdo, quadril, pescoço]
static func _tronco(P: Dictionary) -> Array:
	var body := Quaternion(Vector3.UP, deg_to_rad(float(P.sway))) * Quaternion(Vector3.BACK, deg_to_rad(float(P.roll))) * Quaternion(Vector3.RIGHT, deg_to_rad(float(P.lay)))
	var side: Vector3 = body * Vector3.RIGHT
	var up: Vector3 = body * Vector3.UP
	var q := Quaternion(side, deg_to_rad(float(P.bend)) / 3.0) * Quaternion(up, deg_to_rad(float(P.twist)) / 3.0)
	var hv: float = float(P.hip)
	var off := Vector3(float(P.get("hx", 0.0)) * _HM, (hv - PO._stand_hip) * _HM if hv >= 0.0 else 0.0, 0.0)
	var h := _HIP0 + off
	var s0 := h + body * (_SP0 - _HIP0)
	var s1 := s0 + (q * body) * (_SP1 - _SP0)
	var s2 := s1 + (q * q * body) * (_SP2 - _SP1)
	var rt := q * q * q * body
	var nk := s2 + rt * (_PESC0 - _SP2)
	rt = Quaternion(side, -deg_to_rad(float(P.neck))) * rt
	return [rt, nk + rt * (_OMBRO_R - _PESC0), nk + rt * (_OMBRO_L - _PESC0), h, nk]

## âncora da mão fechada ("r"/"l") para a pose P (exata: mesma conta das mãos em poses.gd)
static func _fk_braco(P: Dictionary, s: String, tr: Array) -> Transform3D:
	var rt: Quaternion = tr[0]
	var sh: Vector3 = tr[1] if s == "r" else tr[2]
	var yq := Quaternion(Vector3.UP, deg_to_rad(float(P.sway)))
	var a_dir: Vector3 = (yq * (P[s + "a"] as Vector3)).normalized()
	var f_dir: Vector3 = (yq * (P[s + "f"] as Vector3)).normalized()
	var h_dir: Vector3 = (yq * (P[s + "h"] as Vector3)).normalized()
	var u0 := Vector3(-0.14 if s == "r" else 0.14, -1, 0).normalized()
	var rot: Quaternion = rt
	rot = Quaternion((rt * u0).normalized(), a_dir) * rot
	var wr := sh + a_dir * _LB + f_dir * _LA
	rot = Quaternion((rot * Vector3.DOWN).normalized(), f_dir) * rot
	var tw := deg_to_rad(float(P.get(s + "tw", 0.0))) * (1.0 if s == "r" else -1.0)
	if tw != 0.0:
		rot = Quaternion(f_dir, tw * 0.65) * rot
	rot = Quaternion((rot * Vector3.DOWN).normalized(), h_dir) * rot
	if tw != 0.0:
		rot = Quaternion(h_dir, tw * 0.35) * rot
	var an: Array = _ANC_R if s == "r" else _ANC_L
	var B := Basis(rot * (an[0] as Vector3), rot * (an[1] as Vector3), rot * (an[2] as Vector3))
	return Transform3D(B, wr + rot * (an[3] as Vector3))

## mão s fechada em G (âncora de gesto_obj.gd), polegar para ydir, dedos para zdir (tirado o que vai na direção do
## polegar), cotovelo para o lado de "polo": escreve <s>a, <s>f, <s>h e <s>tw em P
static func _ik(P: Dictionary, s: String, G: Vector3, ydir: Vector3, zdir: Vector3, polo: Vector3, auto := false) -> void:
	var tr := _tronco(P)
	var sh: Vector3 = tr[1] if s == "r" else tr[2]
	var an: Array = _ANC_R if s == "r" else _ANC_L
	var y := ydir.normalized()
	var z := (zdir - y * zdir.dot(y)).normalized()
	var Q: Basis = Basis(y.cross(z), y, z) * Basis(an[0] as Vector3, an[1] as Vector3, an[2] as Vector3).transposed()
	var W: Vector3 = G - Q * (an[3] as Vector3)
	var v := W - sh
	var d := clampf(v.length(), absf(_LB - _LA) + 0.002, _LB + _LA - 0.0005)
	var n := v.normalized()
	var p := polo - n * polo.dot(n)
	if p.length() < 0.001:
		p = Vector3.DOWN - n * n.dot(Vector3.DOWN)
	p = p.normalized()
	var ca := (_LB * _LB + d * d - _LA * _LA) / (2.0 * d)
	var hh := sqrt(maxf(0.0, _LB * _LB - ca * ca))
	var C := sh + n * ca
	var E := C + p * hh
	if auto:
		# segurando a haste: gira o cotovelo (até ~70°) para o antebraço ficar mais de través na haste
		var vv := n.cross(p)
		var cs: Array = []
		for k in 47:
			var th := deg_to_rad(float(k - 23) * 3.0)
			var Ek := C + (p * cos(th) + vv * sin(th)) * hh
			var dv := rad_to_deg(asin(clampf((W - Ek).normalized().dot(y), -1.0, 1.0)))
			var ex := maxf(0.0, absf(dv) - 24.0)
			var dc := _dseg(Ek, tr[3], tr[4]) - 0.17
			cs.append(ex * ex + 0.08 * pow(float(k - 23) * 3.0, 2.0) + (1.0e5 * dc * dc if dc < 0.0 else 0.0))
		var kb := 0
		for k in 47:
			if float(cs[k]) < float(cs[kb]):
				kb = k
		var kf := float(kb)
		if kb > 0 and kb < 46:
			var c0: float = cs[kb - 1]
			var c1: float = cs[kb]
			var c2: float = cs[kb + 1]
			var den := c0 - 2.0 * c1 + c2
			if den > 1e-6:
				kf += clampf(0.5 * (c0 - c2) / den, -0.5, 0.5)
		var thb := deg_to_rad((kf - 23.0) * 3.0)
		E = C + (p * cos(thb) + vv * sin(thb)) * hh
	var yi := Quaternion(Vector3.UP, -deg_to_rad(float(P.sway)))
	P[s + "a"] = yi * (E - sh).normalized()
	P[s + "f"] = yi * (sh + n * d - E).normalized()
	P[s + "h"] = yi * z
	var tw := 0.0
	P[s + "tw"] = 0.0
	for it in 10:
		var yy: Vector3 = _fk_braco(P, s, tr).basis.y
		var err := atan2(yy.cross(y).dot(z), yy.dot(y))
		if absf(err) < 0.0003:
			break
		tw += rad_to_deg(err) * (1.0 if s == "r" else -1.0)
		P[s + "tw"] = tw

## antebraço s (no mundo): os dedos seguem o antebraço (pulso reto, só desvia para o lado do polegar)
static func _antebraco(P: Dictionary, s: String) -> Vector3:
	return Quaternion(Vector3.UP, deg_to_rad(float(P.sway))) * (P[s + "f"] as Vector3)

static func _mistura(P: Dictionary, Q: Dictionary, s: String, w: float) -> void:
	if w <= 0.0:
		return
	for k in ["a", "f", "h"]:
		P[s + k] = (P[s + k] as Vector3).normalized().slerp((Q[s + k] as Vector3).normalized(), w)
	P[s + "tw"] = lerpf(float(P.get(s + "tw", 0.0)), float(Q.get(s + "tw", 0.0)), w)

# ---------------- a bandeira nas mãos ----------------
## mão direita (âncora) até erguer: vai à frente, pega o peso, vem para o meio, agacha e ergue
const _K_MAO := [
	[0.3, Vector3(-0.2, 1.07, 0.35)],
	[0.42, Vector3(-0.2, 1.115, 0.37)],
	[0.56, Vector3(-0.19, 1.11, 0.36)],
	[0.67, Vector3(-0.17, 1.085, 0.35)],
	[0.84, Vector3(-0.08, 1.26, 0.3)],
	[0.98, Vector3(-0.02, 1.4, 0.27)],
	[1.1, Vector3(-0.04, 1.35, 0.27)],
	[1.32, Vector3(-0.2, 1.8, 0.15), 0]]
const _K_HASTE := [
	[0.3, Vector3(-0.0349, 0.9994, 0.0)],
	[0.56, Vector3(-0.0349, 0.9994, 0.0)],
	[0.67, Vector3(-0.0174, 0.9961, 0.0872)],
	[0.84, Vector3(0.0, 0.9994, -0.0349)],
	[1.1, Vector3(0.0, 0.9986, -0.0523)],
	[1.32, Vector3(-0.0502, 0.9600, -0.2756), 0]]

## arcos: [tempo, inclinação da haste nos extremos (graus, + = topo para a direita)]
const _ARCOS := [[1.32, 0.0], [1.52, -20.0], [1.88, 58.0], [2.22, -50.0], [2.56, 58.0], [2.9, -48.0]]
const _INCL := 14.0                           # a haste deita um pouco para trás: o pano fica por cima da cabeça

static func _arco(t: float) -> float:
	if t <= float(_ARCOS[0][0]):
		return float(_ARCOS[0][1])
	for i in _ARCOS.size() - 1:
		var a: Array = _ARCOS[i]
		var b: Array = _ARCOS[i + 1]
		if t <= float(b[0]):
			var k: float = (t - float(a[0])) / (float(b[0]) - float(a[0]))
			return lerpf(float(a[1]), float(b[1]), 0.5 - 0.5 * cos(PI * k))
	return float(_ARCOS[_ARCOS.size() - 1][1])

## agitando: [mão direita, direção da haste]; a esquerda (embaixo) é o eixo, no peito; a direita empurra os arcos
static func _agita(t: float) -> Array:
	var al := _arco(t)
	var s := sin(deg_to_rad(al))
	var k := _ss(1.32, 1.56, t)
	var ap := Vector3(-0.0502, 0.9600, -0.2756)
	var a := ap.slerp(_dir(al, _INCL), k).normalized()
	var Lp := Vector3(-0.2, 1.8, 0.15) - ap * _ESP
	var Lw := Vector3(-0.03 - 0.05 * s, 1.2 + 0.02 * (1.0 - s * s), 0.28)
	return [Lp.lerp(Lw, k) + a * _ESP, a]

## mão direita (âncora), direção da haste (para o topo) e espaço até a âncora da mão esquerda
static func _alvo(t: float) -> Array:
	if t < 1.32:
		return [_curva(_K_MAO, t), _curva(_K_HASTE, t).normalized(), _ESP]
	if t < 2.9:
		var w: Array = _agita(t)
		return [w[0], w[1], _ESP]
	var w0: Array = _agita(2.9)
	var cima := _FINCA + Vector3(0, _DESL, 0)
	var alto := cima + Vector3(0, 0.38, -0.01)
	var G: Vector3
	var a: Vector3 = Vector3.UP
	if t < 3.26:
		var K := [[2.9, w0[0]], [3.02, Vector3(0.18, 1.32, 0.32)], [3.12, cima + Vector3(0, 0.2, 0)], [3.26, alto, 0]]
		G = _curva(K, t)
		a = (w0[1] as Vector3).slerp(Vector3.UP, _ss(2.9, 3.1, t))
	elif t < 3.38:
		var k := (t - 3.26) / 0.12
		G = alto.lerp(cima, k * k)                # golpe: acelera até a ponta bater no chão
	else:
		G = cima
	return [G, a.normalized(), lerpf(_ESP, 0.13, _ss(2.9, 3.12, t))]

# ---------------- pose ----------------
static func pose(u: float) -> Dictionary:
	_corpo()
	var t := u * LEN
	var B := PO.idle_base()
	B["eyes"] = Vector2.ZERO
	B["rtw"] = 0.0
	B["ltw"] = 0.0
	var hb: float = B.hip
	# antecipa: o ombro direito recua e olha para a mão
	var K0 := B.duplicate()
	K0.bend = 1.5; K0.twist = -3.0; K0.hx = 0.004; K0.roll = -0.5; K0.head = -1.0; K0.hyaw = -5.0; K0.eyes = _v2(-4, -3)
	# a mão vai à frente
	var K1 := B.duplicate()
	K1.bend = -2.0; K1.twist = 6.0; K1.hx = -0.004; K1.roll = 0.8; K1.head = -4.0; K1.hyaw = -10.0; K1.eyes = _v2(-6, -8)
	# a haste aparece: olha subindo junto
	var K2 := K1.duplicate()
	K2.bend = -3.0; K2.twist = 5.0; K2.head = 3.0; K2.hyaw = -8.0; K2.eyes = _v2(-4, 6)
	var K3 := K2.duplicate()
	K3.bend = -6.0; K3.twist = 2.0; K3.head = 16.0; K3.neck = 4.0; K3.hyaw = -5.0; K3.eyes = _v2(-2, 14)
	# a esquerda pega a haste e agacha para erguer
	var K4 := K3.duplicate()
	K4.bend = 4.0; K4.twist = -9.0; K4.hx = 0.0; K4.roll = 0.0; K4.head = 9.0; K4.neck = 2.0; K4.hyaw = -2.0
	K4.eyes = _v2(0, 10); K4.hip = hb - 0.012
	# erguida bem alto: peito aberto, olha para cima
	var K5 := K4.duplicate()
	K5.bend = -10.0; K5.twist = -8.0; K5.head = 18.0; K5.neck = 6.0; K5.hyaw = 0.0; K5.eyes = _v2(0, 14); K5.hip = hb + 0.006
	# agitando (a base; o ritmo dos arcos vem por cima)
	var K6 := K5.duplicate()
	K6.bend = -7.0; K6.head = 15.0; K6.neck = 5.0; K6.hip = hb
	# desce na frente-esquerda e olha onde vai fincar
	var K8 := K6.duplicate()
	K8.bend = 12.0; K8.twist = 16.0; K8.hx = 0.03; K8.roll = -2.0; K8.head = -10.0; K8.neck = -3.0; K8.hyaw = 16.0
	K8.eyes = _v2(6, -12); K8.hip = hb - 0.012
	# ergue para o golpe
	var K9 := K8.duplicate()
	K9.bend = 11.0; K9.twist = 18.0; K9.hx = 0.034; K9.head = -6.0; K9.hip = hb - 0.004
	# finca: joelhos dobram, tronco vem junto
	var K10 := K8.duplicate()
	K10.bend = 22.0; K10.twist = 16.0; K10.hx = 0.036; K10.roll = -3.0; K10.head = -8.0; K10.neck = -4.0; K10.hyaw = 4.0
	K10.eyes = _v2(8, -16); K10.hip = hb - 0.085
	var K11 := K10.duplicate()
	K11.bend = 21.0; K11.hip = hb - 0.083; K11.head = -6.0
	# de pé, orgulhoso: peito estufado, mãos na cintura, olhando a bandeira
	var K12 := B.duplicate()
	K12.bend = -10.0; K12.twist = 6.0; K12.hx = -0.01; K12.roll = 1.5; K12.head = 6.0; K12.neck = 2.0; K12.hyaw = 32.0
	K12.eyes = _v2(12, -3); K12.hip = hb + 0.004
	# olha para a frente (a bandeira some)
	var K14 := K12.duplicate()
	K14.bend = -8.0; K14.twist = 2.0; K14.hyaw = 6.0; K14.head = 4.0; K14.eyes = Vector2.ZERO
	var keys := [[0.0, B], [0.12, K0], [0.4, K1], [0.58, K2], [0.82, K3], [1.04, K4], [1.3, K5], [1.52, K6],
		[2.9, K6], [3.12, K8], [3.26, K9], [3.38, K10], [3.5, K11], [3.92, K12], [4.6, K12], [4.98, K14], [LEN, B]]
	var P := PO._seq_t(keys, t)
	# ritmo dos arcos: tronco, quadril e cabeça acompanham a bandeira (com atraso)
	if t > 1.36 and t < 3.1:
		var wv := _ss(1.32, 1.5, t) * (1.0 - _ss(2.86, 3.02, t))
		var sw := sin(deg_to_rad(_arco(t - 0.05))) / sin(deg_to_rad(58.0))
		var sl := sin(deg_to_rad(_arco(t - 0.1))) / sin(deg_to_rad(58.0))
		P.twist = float(P.twist) - 6.0 * sw * wv
		P.roll = float(P.roll) + 4.0 * sw * wv
		P.hx = float(P.hx) - 0.012 * sl * wv
		P.hip = float(P.hip) - 0.012 * (1.0 - sw * sw) * wv
		P.hyaw = float(P.hyaw) - 16.0 * sl * wv
		P.head = float(P.head) + 4.0 * (1.0 - sw * sw) * wv
		P.eyes = (P.eyes as Vector2) + _v2(-9.0 * sw, 0) * wv
	# aceno de satisfação
	P.head = float(P.head) + 4.0 * _bump(t, 4.15, 4.45)
	P = PO._alive(P, t)
	# dedos
	var rfg: Array = B.rfg
	if t < 0.48:
		rfg = PO._lerp_arr(B.rfg, _ABERTA, _ss(0.1, 0.36, t))
	elif t < 2.9:
		rfg = PO._lerp_arr(_ABERTA, _GRIP, _ss(0.48, 0.58, t))
	elif t < 3.5:
		rfg = PO._lerp_arr(_GRIP, _FROUXA, _bump(t, 2.9, 3.12))
	elif t < 5.0:
		rfg = PO._lerp_arr(PO._lerp_arr(_GRIP, _ABERTA, _ss(3.5, 3.58, t)), _CINTURA, _ss(3.62, 3.9, t))
	else:
		rfg = PO._lerp_arr(_CINTURA, B.rfg, _ss(5.0, 5.35, t))
	var lfg: Array = B.lfg
	if t < 0.98:
		lfg = PO._lerp_arr(B.lfg, _ABERTA, _ss(0.82, 0.96, t))
	elif t < 2.9:
		lfg = PO._lerp_arr(_ABERTA, _GRIP, _ss(0.98, 1.06, t))
	elif t < 3.5:
		lfg = PO._lerp_arr(_GRIP, _FROUXA, _bump(t, 2.9, 3.12))
	elif t < 5.0:
		lfg = PO._lerp_arr(PO._lerp_arr(_GRIP, _ABERTA, _ss(3.5, 3.58, t)), _CINTURA, _ss(3.62, 3.9, t))
	else:
		lfg = PO._lerp_arr(_CINTURA, B.lfg, _ss(5.0, 5.35, t))
	P.rfg = rfg
	P.lfg = lfg
	# ---- braços: as duas mãos na haste (IK), depois na cintura ----
	var tt := clampf(t, 0.0, 3.5)
	var M: Array = _alvo(tt)
	var G: Vector3 = M[0]
	var a: Vector3 = M[1]
	var esp: float = M[2]
	var poloR := _v(-0.5, -1.0, -0.3).lerp(_v(-1.0, -0.5, 0.0), _ss(1.0, 1.3, tt)).lerp(_v(-0.6, -1.0, 0.0), _ss(2.9, 3.12, tt))
	var poloL := _v(1.0, -0.6, -0.1).lerp(_v(0.8, -0.8, -0.2), _ss(1.0, 1.3, tt)).lerp(_v(1.0, -0.6, -0.4), _ss(2.9, 3.12, tt))
	var F := P.duplicate()
	_ik(F, "r", G, a, Vector3.BACK, poloR, true)
	_ik(F, "r", G, a, _antebraco(F, "r"), poloR, true)
	var GL := G - a * esp
	_ik(F, "l", GL, a, _v(-0.6, 0.0, 0.8), poloL, true)
	_ik(F, "l", GL, a, _antebraco(F, "l"), poloL, true)
	# mãos na cintura
	var C := P.duplicate()
	var hc: Vector3 = _tronco(C)[3]
	_ik(C, "r", hc + _v(-0.15, 0.1, 0.02), _v(0.5, -0.3, -0.8), _v(0.75, -0.35, 0.55), _v(-1, 0.1, -0.5))
	_ik(C, "l", hc + _v(0.15, 0.1, 0.02), _v(-0.5, -0.3, -0.8), _v(-0.75, -0.35, 0.55), _v(1, 0.1, -0.5))
	# direita: vai à frente, segura até fincar, solta passando na frente da barriga, cintura e volta
	if t < 3.5:
		_mistura(P, F, "r", _ss(0.04, 0.38, t))
	elif t < 5.0:
		_mistura(P, F, "r", 1.0)
		if t < 3.92:
			var D := P.duplicate()
			var GD: Vector3 = _tronco(D)[3] + _v(-0.05, 0.24, 0.3)
			_ik(D, "r", GD, _v(0.1, 1.0, 0.1), _v(0.4, -0.3, 0.85), _v(-1.0, -0.4, -0.2))
			_ik(D, "r", GD, _v(0.1, 1.0, 0.1), _antebraco(D, "r"), _v(-1.0, -0.4, -0.2))
			_mistura(P, D, "r", _ss(3.5, 3.7, t))
		_mistura(P, C, "r", _ss(3.64, 3.92, t))
	else:
		_mistura(P, C, "r", 1.0 - _ss(5.0, 5.4, t))
	# esquerda: pega a haste abaixo da direita, solta, cintura, volta
	if t < 3.5:
		_mistura(P, F, "l", _ss(0.84, 1.0, t))
	elif t < 5.0:
		_mistura(P, F, "l", 1.0)
		_mistura(P, C, "l", _ss(3.52, 3.88, t))
	else:
		_mistura(P, C, "l", 1.0 - _ss(5.0, 5.4, t))
	return P
