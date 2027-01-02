## Braços segurando a arma: roda depois da animação (pernas e corpo continuam andando/correndo) e
## ajusta os braços para as mãos ficarem na arma — a direita na empunhadura e a esquerda no guarda-mão
## (pistola: só a direita, a esquerda solta) — e inclina o peito para cima/baixo junto com a mira.
## O cotovelo dobra para o lado certo (cálculo de 2 ossos), e a mão gira para os dedos envolverem a arma.
extends SkeletonModifier3D

var amount := 0.0                 # 0 = animação pura, 1 = braços na arma
var rh := Vector3.ZERO            # onde fica o punho direito (mundo)
var lh := Vector3.ZERO            # onde fica o punho esquerdo (mundo)
var rdir := Vector3.FORWARD       # para onde apontam os dedos da mão direita (mundo)
var ldir := Vector3.FORWARD
var rpole := Vector3.DOWN         # para onde o cotovelo aponta (mundo)
var lpole := Vector3.DOWN
var pitch := 0.0                  # o peito acompanha a mira (rad, + = para cima)
var side := Vector3.RIGHT         # eixo do peito para a inclinação (mundo)
var right_on := true              # braço direito na arma
var left_on := true               # braço esquerdo na arma
var racross := Vector3.DOWN       # do indicador ao mindinho da mão direita (mundo): gira a mão na empunhadura
var lacross := Vector3.BACK
var rcurl := 1.0                  # dedos fechados na arma (0 = soltos)
var lcurl := 1.0
var trigger_finger := true        # indicador direito esticado no gatilho
var hide_head := false            # 1ª pessoa com as mãos: a cabeça encolhe (a câmera fica no lugar dela)
var head_tilt := 0.0              # só pescoço e cabeça para trás (rad, + = queixo para cima): bebendo
## mira de ferro com arma longa (0 a 1): o rosto encosta na coronha. A câmera fica no olho direito (player.gd
## _eye_r_world) e a arma vem com ela: a cabeça desce para a frente e deita para a direita até a coronha chegar no
## ombro, que sobe um pouco para ela (sem isso a arma passava pelo queixo e pelo pescoço, com a cabeça "para cima")
var cheek := 0.0
const CHEEK_SPINE := 0.12         # alto das costas para a frente (rad)
const CHEEK_FLEX := 0.52          # pescoço para a frente (rad)
const CHEEK_HEAD := 0.22          # cabeça voltando (rad): o rosto fica um pouco para baixo, olhando pela mira
const CHEEK_ROLL := [0.28, 0.03]  # pescoço e cabeça deitando para a direita (rad)
const CHEEK_SHRUG := 0.28         # ombro direito subindo para a coronha (rad)
## postura de atirador com arma longa: o tronco gira com o ombro esquerdo para a frente (rad); o pescoço e a cabeça
## voltam, então o olhar continua para onde se mira. Quem tem ombro largo e braço curto alcança o guarda-mão
var twist := 0.0
const TWIST := 0.5                # arma longa na mão
const LOW_YAW := 0.45             # arma longa baixa: a boca vai para a esquerda, cruzando o corpo (rad)
const LOW_DROP := 0.04            # arma longa baixa: um pouco abaixo do ombro (m); a mão de apoio alcança o guarda-mão
## quanto do giro cada osso leva (a coluna vai, o pescoço e a cabeça voltam)
const TWIST_BONES := [["Spine", 0.3], ["Spine1", 0.35], ["Spine2", 0.35], ["Neck", -0.45], ["Head", -0.55]]
## inclinação para o lado (botões de inclinar, inclinar.gd): o tronco gira no eixo da frente do corpo (lean_ax, mundo) a
## partir da cintura, cada osso da coluna um pouco (a curva fica natural), e o pescoço e a cabeça voltam um pouco. Vem
## depois da mira (pitch, twist, cheek) e antes dos braços: eles vão para a arma já inclinada (gun.gd, remote_arms.gd)
var lean := 0.0                   # rad, + = para a direita
var lean_ax := Vector3.FORWARD    # frente do corpo (mundo, na horizontal)
const LEAN_BONES := [["Spine", 0.35], ["Spine1", 0.35], ["Spine2", 0.3], ["Neck", -0.15], ["Head", -0.15]]
## giro do tronco sentado num veículo (player.gd veh_tw): quadril, coxas, pernas e pés ficam no banco e só a coluna, os
## ombros, os braços e a cabeça viram para a mira, em volta do "cima" do banco (vyaw_up, mundo). Cada osso leva um pouco
## (a soma dá 1: a cabeça olha para onde a mira vai; o peito vira ~0,7 e os braços completam), e os ombros voltam o que o
## pescoço levou (ficam com o peito). Vem antes da mira (pitch, twist, cheek) e dos braços, inteiro (sem a mistura do amount)
var vyaw := 0.0                   # rad, + = para a esquerda (anti-horário visto de cima)
var vyaw_up := Vector3.UP         # "cima" do banco (mundo)
var vlean := 0.0                  # no banco, depois do giro: o tronco tomba para o lado (rad, + = para a direita do banco)
var vlean_ax := Vector3.FORWARD   # frente do banco (mundo, na horizontal): tomba sempre para o mesmo lado (a janela)
const VYAW_BONES := [["Spine", 0.06], ["Spine1", 0.30], ["Spine2", 0.32], ["Neck", 0.12], ["Head", 0.20],
	["LeftShoulder", -0.12], ["RightShoulder", -0.12]]
## quanto da inclinação do peito com a mira (pitch) cada osso leva
const PITCH_BONES := [["Spine", 0.16], ["Spine1", 0.2], ["Spine2", 0.22], ["Neck", 0.14], ["Head", 0.2]]
const BUTT_FWD := 0.075           # chapa da coronha à frente do centro do ombro (m): encosta na roupa sem entrar

## para onde vai um ponto preso no alto do tronco (ombros, braços, arma) com a inclinação "ang" (rad) no eixo "ax"
## (mundo): os três ossos da coluna giram cada um em volta da própria junta, como _process_modification faz (LEAN_BONES).
## "sk" na pose da animação (como em _process, antes dos modificadores)
static func lean_xf(sk: Skeleton3D, ax: Vector3, ang: float) -> Transform3D:
	var T := Transform3D.IDENTITY
	if absf(ang) < 0.0005 or ax.length() < 0.001:
		return T
	var a := ax.normalized()
	for k in 3:
		var i := sk.find_bone(String(LEAN_BONES[k][0]))
		if i < 0:
			continue
		var o: Vector3 = T * (sk.global_transform * sk.get_bone_global_pose(i).origin)
		var R := Basis(a, ang * float(LEAN_BONES[k][1]))
		T = Transform3D(R, o - R * o) * T
	return T

## para onde vai um ponto preso no alto do tronco (ombros, braços, arma) com o giro do tronco no banco (vyaw, em volta
## de "up", mundo): os três ossos da coluna giram cada um em volta da própria junta, como _vyaw_bones faz. "sk" na pose
## da animação (como em _process, antes dos modificadores)
static func vyaw_xf(sk: Skeleton3D, up: Vector3, ang: float, lax := Vector3.ZERO, lean := 0.0) -> Transform3D:
	var T := Transform3D.IDENTITY
	if absf(ang) >= 0.0005 and up.length() >= 0.001:
		var a := up.normalized()
		for k in 3:
			var i := sk.find_bone(String(VYAW_BONES[k][0]))
			if i < 0:
				continue
			var o: Vector3 = T * (sk.global_transform * sk.get_bone_global_pose(i).origin)
			var R := Basis(a, ang * float(VYAW_BONES[k][1]))
			T = Transform3D(R, o - R * o) * T
	# depois do giro, o tronco tomba para o lado do banco (vlean, em volta da frente do banco), como _vyaw_bones faz
	if absf(lean) >= 0.0005 and lax.length() >= 0.001:
		var la := lax.normalized()
		for k in 3:
			var i := sk.find_bone(String(LEAN_BONES[k][0]))
			if i < 0:
				continue
			var o: Vector3 = T * (sk.global_transform * sk.get_bone_global_pose(i).origin)
			var R := Basis(la, lean * float(LEAN_BONES[k][1]))
			T = Transform3D(R, o - R * o) * T
	return T

## ponto do peito (ombro) depois do giro do tronco: cada osso da coluna gira em volta da própria junta, no eixo
## de baixo. "sk" na pose da animação (como em _process, antes dos modificadores): a arma segue o ombro girado
static func twisted(sk: Skeleton3D, p: Vector3, tw: float) -> Vector3:
	var os: Array[Vector3] = []
	var ws: Array[float] = []
	for bw in TWIST_BONES:
		var w := float(bw[1])
		var i := sk.find_bone(String(bw[0]))
		if w > 0.0 and i >= 0:
			os.append(sk.global_transform * sk.get_bone_global_pose(i).origin)
			ws.append(w)
	for k in os.size():
		var o := os[k]
		var q := tw * ws[k]
		p = o + (p - o).rotated(Vector3.DOWN, q)
		for j in range(k + 1, os.size()):
			os[j] = o + (os[j] - o).rotated(Vector3.DOWN, q)
	return p

## frente do tronco de cada personagem (tabela presa no Spine1, feita por tools/tronco_frente.gd)
const TRONCO := preload("res://scripts/tronco_frente.gd")
const ROUPA := 2.5                # cm: roupa por cima da pele (camiseta solta, colete)
const RH_AT := Vector3(0.022, 0.032, 0.07)   # pulso direito no espaço da arma longa: atrás e acima da empunhadura (m)

## pistola, igual no jogador, nos bots, nos outros jogadores e na vitrine. Baixa (aw = 0), numa mão só (a direita): o
## pulso fica onde a animação põe a mão direita (a arma anda e balança junto com o passo e com a corrida), a boca para
## a frente e para baixo; levantada (aw = 1), com as duas mãos como na vida real: a arma na frente do meio do peito, os
## braços quase esticados, e a mão esquerda abraça a direita (quanto ela vai: pistol_left; a pegada: weapon_grip "VG").
## Devolve {"b": base da arma, "o": empunhadura, "dir": para onde a boca aponta, "pole": para onde o cotovelo aponta}
const P1_FWD := 0.8               # baixa: quanto a boca vai para a frente do antebraço (1 = 45 graus)
const P1_OUT := 0.04              # baixa: a mão um pouco para fora (m), a arma não entra na perna
const P2_REACH := 0.47            # levantada: do meio dos ombros à empunhadura (m), na direção da mira
const P2_DOWN := 0.06             # levantada: a empunhadura abaixo da linha da mira que sai do meio dos ombros (m)
const P2_RIGHT := 0.02            # levantada: um pouco para a direita (m), na frente do olho direito
const P2_YAW := 0.42              # levantada: a mira vai para os lados no máximo isso (rad) da frente do corpo; com o corpo
                                  # ainda virando para o alvo a arma não vai para o lado e os braços não cruzam o peito
const REACH_OK := 0.95            # braço na arma: até onde estica sem travar o cotovelo (fração do braço inteiro)
## direção d com o lado limitado a lim (rad) da frente f; o ângulo para cima ou para baixo fica o mesmo
static func yaw_limit(d: Vector3, f: Vector3, lim: float) -> Vector3:
	var hz := Vector3(d.x, 0.0, d.z)
	var fh := Vector3(f.x, 0.0, f.z)
	if hz.length() < 0.001 or fh.length() < 0.001 or not d.is_finite():
		return d
	fh = fh.normalized()
	var a := clampf(fh.signed_angle_to(hz.normalized(), Vector3.UP), -lim, lim)
	var el := atan2(d.y, hz.length())
	return (fh.rotated(Vector3.UP, a) * cos(el) + Vector3.UP * sin(el)).normalized()
## pistola: quanto a mão esquerda vai na arma (0 a 1) com a arma levantando (aw); baixa ela fica solta
static func pistol_left(aw: float) -> float:
	return smoothstep(0.45, 0.95, aw)

static func pistol_one(sk: Skeleton3D, fwd: Vector3, aim_dir: Vector3, aw: float) -> Dictionary:
	var up := Vector3.UP
	aim_dir = yaw_limit(aim_dir, fwd, P2_YAW)
	var ia := sk.find_bone("RightArm")
	var ie := sk.find_bone("RightForeArm")
	var ih := sk.find_bone("RightHand")
	var X := sk.global_transform
	var sh := X * sk.get_bone_global_pose(ia).origin if ia >= 0 else sk.global_position + up * 1.4
	var el := X * sk.get_bone_global_pose(ie).origin if ie >= 0 else sh - up * 0.26
	var wr := X * sk.get_bone_global_pose(ih).origin if ih >= 0 else el - up * 0.22
	var rt := fwd.cross(up).normalized()
	# baixa: o antebraço da animação mais a frente, a boca sempre um pouco para baixo (nem reta para o chão); deitado
	# (a mão rente ao chão) a arma fica deitada, sem enfiar a boca no chão
	var low := ((wr - el).normalized() + fwd * P1_FWD).normalized()
	var hz := Vector3(low.x, 0.0, low.z)
	hz = hz.normalized() if hz.length() > 0.05 else fwd
	var e := clampf(atan2(low.y, Vector3(low.x, 0.0, low.z).length()), -1.2, -0.3 if wr.y - X.origin.y > 0.3 else 0.03)
	low = (hz * cos(e) + up * sin(e)).normalized()
	var s := smoothstep(0.0, 1.0, clampf(aw, 0.0, 1.0))
	var dir := low.slerp(aim_dir, s).normalized()
	if not dir.is_finite() or absf(dir.y) > 0.98:
		dir = low
	var right := dir.cross(up).normalized()
	var B := Basis(right, right.cross(dir).normalized(), -dir)
	# levantada: a empunhadura na frente do meio dos ombros (as duas mãos alcançam por igual), o pulso direito atrás
	# dela; só a boca vira para o lado da mira (a câmera fica atrás do ombro: olhando para o chão perto, o ponto da mira
	# fica à direita do corpo e a arma iria para perto do ombro direito, com o braço direito dobrado)
	var aim_c := yaw_limit(aim_dir, fwd, 0.0)
	var aim_rt := aim_c.cross(up)
	aim_rt = aim_rt.normalized() if aim_rt.length() > 0.05 else rt
	var aim_up := aim_rt.cross(aim_c).normalized()
	var il := sk.find_bone("LeftArm")
	var shl := X * sk.get_bone_global_pose(il).origin if il >= 0 else sh - rt * 0.36
	# o peito inclina com a mira (aim_pitch) e leva os ombros: a distância conta dos ombros já inclinados, senão mirando
	# para baixo os ombros chegam perto da arma, os braços dobram e os cotovelos entram na barriga
	var pt := aim_pitch(dir.y, aw)
	var g2 := (pitched(sk, sh, right, pt) + pitched(sk, shl, right, pt)) * 0.5 + aim_c * P2_REACH - aim_up * P2_DOWN + aim_rt * P2_RIGHT
	var w := (wr + rt * P1_OUT).lerp(g2 + B * RH_AT, s)
	# cotovelo: baixa, para onde a animação deixa; levantada, para baixo e um pouco para fora
	var pl := el - (sh + wr) * 0.5
	var pole_low := pl.normalized() if pl.length() > 0.005 else -up
	return {"b": B, "o": w - B * RH_AT, "dir": dir, "pole": pole_low.lerp(right * 0.5 - up, s).normalized(), "pitch": pt}

## quanto o peito inclina com a arma apontando para "dir_y" (o y da direção da boca), já misturado com a arma levantando
## (aw); para baixo só uma leve curvatura. Igual no jogador, nos bots, nos outros jogadores e na vitrine (hold.pitch)
static func aim_pitch(dir_y: float, aw: float) -> float:
	var p := asin(clampf(dir_y, -1.0, 1.0)) * aw
	return p * 0.6 if p < 0.0 else p

## ponto do peito (ombro) depois de o tronco inclinar "pt" no eixo "side", como _process_modification faz com
## PITCH_BONES (cada osso da coluna gira em volta da própria junta). "sk" na pose da animação
static func pitched(sk: Skeleton3D, p: Vector3, side: Vector3, pt: float) -> Vector3:
	if absf(pt) < 0.001 or side.length() < 0.001:
		return p
	var ax := side.normalized()
	var os: Array[Vector3] = []
	var ws: Array[float] = []
	for bw in PITCH_BONES:
		var i := sk.find_bone(String(bw[0]))
		if i >= 0 and String(bw[0]).begins_with("Spine"):
			os.append(sk.global_transform * sk.get_bone_global_pose(i).origin)
			ws.append(float(bw[1]))
	for k in os.size():
		var o := os[k]
		var q := pt * ws[k]
		p = o + (p - o).rotated(ax, q)
		for j in range(k + 1, os.size()):
			os[j] = o + (os[j] - o).rotated(ax, q)
	return p

## frente do tronco (cm) no lado x e na altura y da tabela: a maior das quatro células em volta; -99 = fora do tronco
static func _frente(z: Array, x: float, y: float) -> float:
	var i0 := int(floor((x - TRONCO.X0) / TRONCO.DX))
	var j0 := int(floor((y - TRONCO.Y0) / TRONCO.DY))
	var best := -99.0
	for j in range(j0, j0 + 2):
		if j < 0 or j >= TRONCO.NY:
			continue
		var row: Array = z[j]
		for i in range(i0, i0 + 2):
			if i >= 0 and i < TRONCO.NX:
				best = maxf(best, float(row[i]))
	return best

## a arma não entra no corpo: quanto (m) empurrar pela frente do peito para os pontos ps (raios rs, cm) ficarem na frente
## do tronco e da roupa; devolve [m, direção]. tw = giro do tronco que este hold ainda vai aplicar (os ossos estão na
## pose da animação, como em twisted)
static func body_clear(sk: Skeleton3D, ch: String, tw: float, ps: Array, rs: Array) -> Array:
	var D: Dictionary = TRONCO.DATA.get(ch, TRONCO.DATA["m"])
	var i1 := sk.find_bone("Spine1")
	if i1 < 0:
		return [0.0, Vector3.ZERO]
	var G := sk.global_transform * sk.get_bone_global_pose(i1)
	var O := G.origin
	var R := (G.basis * (D.r as Vector3)).normalized()
	var U := (G.basis * (D.u as Vector3)).normalized()
	var F := (G.basis * (D.f as Vector3)).normalized()
	if absf(tw) > 0.001:
		# o Spine1 gira em volta do Spine e dele mesmo
		var i0 := sk.find_bone("Spine")
		if i0 >= 0:
			var o0 := sk.global_transform * sk.get_bone_global_pose(i0).origin
			O = o0 + (O - o0).rotated(Vector3.DOWN, tw * float(TWIST_BONES[0][1]))
		var q := tw * (float(TWIST_BONES[0][1]) + float(TWIST_BONES[1][1]))
		R = R.rotated(Vector3.DOWN, q)
		U = U.rotated(Vector3.DOWN, q)
		F = F.rotated(Vector3.DOWN, q)
	var z: Array = D.z
	var need := 0.0
	for k in ps.size():
		var d: Vector3 = ((ps[k] as Vector3) - O) * 100.0
		var x := d.dot(R)
		var y := d.dot(U)
		var r := float(rs[k])
		var fr := maxf(maxf(_frente(z, x, y), _frente(z, x - r, y)), maxf(_frente(z, x + r, y), maxf(_frente(z, x, y - r), _frente(z, x, y + r))))
		if fr > -90.0:
			need = maxf(need, fr + ROUPA + r - d.dot(F))
	return [need * 0.01, F]
## objeto cilíndrico na mão direita (lata): fica na palma, a partir dos ossos da mão já no lugar, e cada
## junta dos dedos fecha até encostar nele (não atravessa a lata nem a lata atravessa a mão)
var grip_node: Node3D = null      # null = nada na mão
var lobj: Node3D = null            # preso na pinça da mão esquerda (cartuchos da escopeta de dobradiça); só quando visível
var lobj_dir := Vector3.FORWARD    # para onde a ponta dele aponta (mundo)
var lobj_across := Vector3.ZERO    # o X dele (mundo; zero = do polegar para o indicador): o 2º cartucho fica para o lado do mindinho
## pinça esquerda num ponto: depois de pôr o braço, o punho anda até o meio das pontas do polegar e do indicador
## chegar em "lpinch" (mundo); a mão mantém o formato (os dedos são filhos dela). 0 = só o alvo do punho (lh)
var lpinch := Vector3.ZERO
var lpinch_on := 0.0
## pinça direita num ponto (a mão direita manejando o ferrolho da Kar98): igual à esquerda; "rfingers" = curvatura de
## cada dedo da direita [polegar, indicador, médio, anelar, mindinho] (vazio = rcurl em todos)
var rpinch := Vector3.ZERO
var rpinch_on := 0.0
var rfingers: Array = []
var rpinch_thumb := false         # só a ponta do polegar vai ao ponto (empurrando os cartuchos do carregador)
## aparelho chato na mão direita (o pager): a caixa dele no mundo (rbox_t: centro e eixos, X = frente da tela, Z =
## esquerda de quem olha; rbox_h: meia medida em m). Depois de pôr a mão, os dedos ficam nas costas (a mão anda para
## trás até nenhuma junta nem ponta ficar na frente da parte de trás dentro do contorno) e o polegar fica na lateral
## direita, fora da tela e dos botões (rbox_in: meia altura e meia largura dessa parte, m): a mão anda para a direita
## (ou para trás, o que for menor). Nada atravessa a tela, qualquer que seja a mão ou a animação
var rbox_on := false
var rbox_t := Transform3D.IDENTITY
var rbox_h := Vector3.ZERO
var rbox_in := Vector2.ZERO
## palma esquerda num lugar (segurando o pente na recarga): depois de pôr o braço, o punho anda até o meio da palma
## (na pele) chegar em lpalm_t (mundo; a direção da mão continua vindo de ldir/lacross). 0 = só o alvo do punho (lh)
var lpalm_on := 0.0
var lpalm_t := Transform3D.IDENTITY
## objeto preso na palma esquerda (o pente): lmag_local = onde ele fica no espaço da palma (eixos de _lpalm);
## lmag_mix 0 = fica em lmag_fix (mundo: preso na arma), 1 = vai junto com a palma
var lmag: Node3D = null
var lmag_local := Transform3D.IDENTITY
var lmag_fix := Transform3D.IDENTITY
var lmag_mix := 0.0
var grip_r := 0.0394              # raio (m)
var grip_h := 0.167               # altura (m)
var grip_y := 0.072               # altura da lata (a partir do fundo) onde fica o meio da palma
var grip_turn := 0.0              # gira a lata no próprio eixo (rad): o rótulo para onde se quer
## granada/coquetel na mão direita (gun.gd e remote_arms.gd): [raio, altura da parte segurada, altura do meio da palma
## (do fundo), giro no próprio eixo] em m e rad; o pano do coquetel fica para o lado de fora da mão
const NADE_GRIP := {
	"molotov": [0.044, 0.13, 0.065, 0.0],
	"granada": [0.041, 0.13, 0.068, 0.0],
	"fumaca": [0.0345, 0.118, 0.056, 0.0],
	"atordoante": [0.045, 0.14, 0.07, 0.0],
}
## mão esquerda "solta" (abrir a lata): segue o antebraço com o punho pouco dobrado, o giro da mão é dividido
## com o antebraço e cada dedo tem a sua curvatura; o braço inteiro se mistura com a animação por "lweight"
var lweight := 1.0                # 0 = braço esquerdo só da animação, 1 = no alvo
var lbend := -1.0                 # >= 0: a mão esquerda aponta para ldir, mas o punho dobra no máximo isso (rad)
var lpalm := Vector3.DOWN         # com lbend: para onde a palma da mão esquerda vira (mundo)
var lfingers: Array = []          # curvatura de cada dedo da esquerda [polegar, indicador, médio, anelar, mindinho]
const TWIST_SHARE := 0.55         # parte do giro da mão que vai para o antebraço (o punho não torce)
var ltip_local := Vector3.ZERO    # ponta do indicador esquerdo, no espaço da lata (puxar o lacre)
var ltip_on := 0.0                # 0 = mão esquerda livre, 1 = ponta do indicador exatamente em ltip_local
## palma esquerda presa no objeto da mão direita (tampa do remédio): alvo da palma no espaço do objeto
## (origem = meio da palma na pele, X = do mindinho para o indicador, Y = para onde a palma olha, Z = dedos)
var lgrip_local := Transform3D.IDENTITY
var lgrip_on := 0.0               # 0 = alvos de lh/ldir/lpalm, 1 = palma exatamente em lgrip_local
var lpalm_node: Node3D = null     # recebe onde ficou a palma esquerda (mesmos eixos): tampa e comprimidos na mão
var rweight := 1.0                # braço direito: 0 = só a animação, 1 = no alvo (mistura osso a osso)
## parte do giro da mão direita (em volta do eixo dos dedos) que vai para o antebraço: virar a palma para cima e para
## baixo é o rádio girando em volta da ulna, não o punho torcendo. 0 = só a mão gira (armas)
var rtwist := 0.0
var _rroll := 0.0                 # último giro pedido à mão direita (rad): segue contínuo de um quadro para o outro
var _rroll_f := -10
## atadura: os alvos da mão direita dependem de onde o antebraço esquerdo ficou neste quadro. Com "band" o braço
## esquerdo é resolvido primeiro; band_cb(sk, 0) põe rh/rdir/racross/rpole em volta dele, a direita é resolvida, e
## band_cb(sk, 1) desenha a faixa com os dois braços e o rolo já no lugar
var band := false
var band_cb: Callable
## pulso reto (pistola levantada): 0 = o cotovelo vai para "rpole"/"lpole", 1 = para o lado em que o antebraço sai na
## linha da mão (o punho não dobra para baixo quando os braços sobem dos ombros até a arma)
var wrist_line := 0.0
## quanto falta para cada mão chegar no alvo (m; positivo = braço quase esticado sem alcançar, negativo = folga),
## medido no último cálculo de cada braço: a pistola na mira chega para perto do olho até as duas alcançarem (gun.gd)
var rgap := 0.0
var lgap := 0.0
var hand_len := 0.09              # do punho até a junta do dedo médio (m), medido nos ossos
# arma com pegada por contato (armas com "GA" em items.gd): o que cada mão agarra, no mundo. Cilindro elíptico:
# {o: centro da base, ax: eixo (unitário), len: comprimento, ref: direção do semi-eixo a, a, b (m)}. Vazio = dedos
# com a curvatura fixa de sempre
var rshape := {}
var lshape := {}
## arma sem a forma do guarda-mão (sem "GA"): se o braço esquerdo não alcança, a mão escorrega para trás pela arma
## (eixo da frente da arma no mundo, no máximo "lslide" m), ainda embaixo dela
var lslide_ax := Vector3.ZERO
var lslide := 0.0
var contact := true               # dedos fecham até encostar (bots longe: curvatura fixa, mais leve)
var rtrig := Vector3.ZERO          # ponta do indicador direito no gatilho (mundo; zero = sem ponto)
var rtrig_k := 0.7                 # indicador no gatilho: quanto a última junta dobra junto com a do meio ("GJ")
var rtrig_s := -1.0                # indicador reto apontando para rtrig ("GS": curvinha natural na junta do meio, graus; < 0 = dobra até o gatilho)
var rthumb := Vector3.ZERO         # ponta do polegar direito (lado esquerdo do punho)
var lthumb := Vector3.ZERO         # ponta do polegar esquerdo (lado esquerdo do guarda-mão)
var _shape_f := -10               # quadro em que as formas foram postas (outra pose na mão = formas velhas)
var dbg_w := {}                   # testes: onde os punhos chegaram (mundo), ângulos dos dedos, custo
static var dbg := false           # testes ligam (o jogo no celular também roda como "debug": não dá para usar isso)
## bots: "skip" = neste quadro nada mudou (a animação dele não avançou): não recalcula e o esqueleto fica com a
## última pose ajustada; "fingers" = dedos fechando na arma (longe ninguém vê os dedos)
var skip := false
var fingers := true
const GRIP_PALM := 0.016          # da linha dos ossos até a pele da palma (m)
const GRIP_AT := 0.6              # o meio da palma: fração do punho até a junta do dedo médio
const FINGER_R := 0.0085          # meia grossura do dedo (m)
var _ids := {}
const CURL := [0.0, 1.0, 1.3, 0.85]        # dobra de cada junta (rad), dedos
const CURL_T := [0.0, 0.35, 0.55, 0.45]    # polegar

func _bone(sk: Skeleton3D, n: String) -> int:
	var v = _ids.get(n)
	if v == null:
		v = sk.find_bone(n)
		_ids[n] = v
	return v

## ossos de um lado ("Left"/"Right") que a conta dos braços pede várias vezes por quadro: os mesmos índices de _bone,
## guardados sem montar o nome a cada chamada
const _SUF := ["Arm", "ForeArm", "Hand", "HandMiddle1", "HandIndex1", "HandPinky1"]
var _lado := {}
func _bs(sk: Skeleton3D, s: String, k: int) -> int:
	var a = _lado.get(s)
	if a == null:
		var pa := PackedInt32Array()
		for n in _SUF:
			pa.append(_bone(sk, s + n))
		_lado[s] = pa
		a = pa
	return (a as PackedInt32Array)[k]
var _pit := PackedInt32Array()      # índices de PITCH_BONES
var _twi := PackedInt32Array()      # índices de TWIST_BONES

## ossos dos dedos de um lado, guardados: [[junta 1, 2, 3, 4] do polegar ao mindinho] (-1 = não tem)
var _fing := {}
func _fingers(sk: Skeleton3D, s: String) -> Array:
	if not _fing.has(s):
		var out := []
		for fg in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			var row := []
			for j in [1, 2, 3, 4]:
				row.append(_bone(sk, "%sHand%s%d" % [s, fg, j]))
			out.append(row)
		_fing[s] = out
	return _fing[s]

func _process_modification_with_delta(_delta: float) -> void:
	if skip:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	if hide_head:
		var hi := _bone(sk, "Head")
		if hi >= 0:
			sk.set_bone_pose_scale(hi, Vector3.ONE * 0.001)
	var vy := absf(vyaw) > 0.0005 or absf(vlean) > 0.0005
	if amount <= 0.001:
		if absf(lean) > 0.0005 or vy:
			_legs_keep(sk)
			if vy:
				_vyaw_bones(sk)           # sentado no veículo: o tronco vira no banco
			if absf(lean) > 0.0005:
				_lean_bones(sk)           # sem nada na mão: só o tronco inclina (os braços seguem a animação)
			_legs_back(sk)
		return
	var tronco := absf(pitch) > 0.001 or absf(twist) > 0.001 or absf(lean) > 0.0005 or vy
	if tronco:
		_legs_keep(sk)
	if vy:
		_vyaw_bones(sk)
	var inv := sk.global_transform.affine_inverse()
	var ib := inv.basis.orthonormalized()
	if absf(pitch) > 0.001:
		# o tronco inclina para trás mirando para cima (para a frente mirando para baixo) e o pescoço e a
		# cabeça completam: o olhar acompanha a mira e os braços não precisam torcer
		var ax := (ib * side).normalized()
		if _pit.size() != PITCH_BONES.size():
			_pit.clear()
			for bw in PITCH_BONES:
				_pit.append(_bone(sk, String(bw[0])))
		for k in _pit.size():
			var i := _pit[k]
			if i >= 0:
				_rot_global(sk, i, Quaternion(ax, pitch * float(PITCH_BONES[k][1])))
	if absf(head_tilt) > 0.001:
		var ax2 := (ib * side).normalized()
		for bw in [["Neck", 0.45], ["Head", 0.55]]:
			var i := _bone(sk, String(bw[0]))
			if i >= 0:
				_rot_global(sk, i, Quaternion(ax2, head_tilt * float(bw[1])))
	if absf(twist) > 0.001:
		# girando em volta do eixo de baixo o ombro esquerdo vai para a frente (o lado esquerdo é cima x frente)
		var tax := (ib * Vector3.DOWN).normalized()
		if _twi.size() != TWIST_BONES.size():
			_twi.clear()
			for bw in TWIST_BONES:
				_twi.append(_bone(sk, String(bw[0])))
		for k in _twi.size():
			var i := _twi[k]
			if i >= 0:
				_rot_global(sk, i, Quaternion(tax, twist * float(TWIST_BONES[k][1])))
	if cheek > 0.001:
		# rosto na coronha: girando no eixo da frente o lado direito desce (a orelha direita vai para o ombro)
		var cs := (ib * side).normalized()
		var cf := (ib * Vector3.UP.cross(side)).normalized()
		var s2 := _bone(sk, "Spine2")
		var ni := _bone(sk, "Neck")
		var hi := _bone(sk, "Head")
		var rs := _bone(sk, "RightShoulder")
		if s2 >= 0:
			_rot_global(sk, s2, Quaternion(cs, -float(tune.get("CS", CHEEK_SPINE)) * cheek))
		if rs >= 0:
			_rot_global(sk, rs, Quaternion(cf, -float(tune.get("CU", CHEEK_SHRUG)) * cheek))
		if ni >= 0:
			_rot_global(sk, ni, Quaternion(cf, float(tune.get("CRN", CHEEK_ROLL[0])) * cheek) * Quaternion(cs, -float(tune.get("CF", CHEEK_FLEX)) * cheek))
		if hi >= 0:
			_rot_global(sk, hi, Quaternion(cf, float(tune.get("CRH", CHEEK_ROLL[1])) * cheek) * Quaternion(cs, float(tune.get("CH", CHEEK_HEAD)) * cheek))
	if absf(lean) > 0.0005:
		_lean_bones(sk)
	if tronco:
		_legs_back(sk)
	if band and band_cb.is_valid():
		_left_part(sk, inv, ib)
		band_cb.call(sk, 0)
		_right_part(sk, inv, ib)
		band_cb.call(sk, 1)
	else:
		_right_part(sk, inv, ib)
		_left_part(sk, inv, ib)
	if dbg:
		# testes: onde cada osso das mãos ficou no fim (mundo)
		var bw := {}
		for i in sk.get_bone_count():
			var bn := sk.get_bone_name(i)
			if bn.begins_with("RightHand") or bn.begins_with("LeftHand"):
				bw[bn] = sk.global_transform * sk.get_bone_global_pose(i).origin
		dbg_w["b"] = bw

## braço direito: no alvo (rh/rdir/racross/rpole), com o objeto na mão, a forma da arma ou os dedos fechados
func _right_part(sk: Skeleton3D, inv: Transform3D, ib: Basis) -> void:
	if right_on and rweight > 0.001:
		var rch := _chain(sk, "Right") if rweight < 0.999 else []
		var rkeep: Array = []
		for i in rch:
			rkeep.append(sk.get_bone_pose_rotation(i))
		_arm(sk, "Right", inv * rh, ib * rdir, ib * rpole, ib * racross)
		if dbg:
			dbg_w["r"] = _gpos(sk, "RightHand")
		if grip_node != null:
			_grip(sk)
		elif contact and not rshape.is_empty() and Engine.get_process_frames() - _shape_f <= 1:
			_wrap_shape(sk, "Right", rshape, trigger_finger, rthumb, rtrig if trigger_finger else Vector3.ZERO)
		else:
			_curl(sk, "Right", rcurl, trigger_finger, rfingers)
		if rpinch_on > 0.001 and _bone(sk, "RightHandThumb3") >= 0 and _bone(sk, "RightHandIndex3") >= 0:
			# o punho anda até o meio das pontas do polegar e do indicador chegar no ponto (a mão mantém o formato)
			var rt := inv * rh
			var tgt := inv * rpinch
			for k in 3:
				var tip := _tip(sk, "RightHandThumb") if rpinch_thumb else (_tip(sk, "RightHandThumb") + _tip(sk, "RightHandIndex")) * 0.5
				var fix := (tgt - tip) * clampf(rpinch_on, 0.0, 1.0)
				if fix.length() < 0.0015:
					break
				rt += fix
				_arm(sk, "Right", rt, ib * rdir, ib * rpole, ib * racross)
		if rbox_on:
			_rbox_out(sk, inv, ib)
		for n in rch.size():
			var i: int = rch[n]
			sk.set_bone_pose_rotation(i, (rkeep[n] as Quaternion).slerp(sk.get_bone_pose_rotation(i), rweight))

## pager na mão: o punho anda até os dedos (juntas e pontas, com a grossura) saírem da frente da parte de trás do
## aparelho (para trás) e o polegar sair da frente da tela e dos botões (para a direita, ou para trás se for menos)
func _rbox_out(sk: Skeleton3D, inv: Transform3D, ib: Basis) -> void:
	var X := sk.global_transform
	var bi := rbox_t.affine_inverse()
	var back := -rbox_t.basis.x.normalized()
	var right := -rbox_t.basis.z.normalized()
	var full := Vector2(rbox_h.y, rbox_h.z)
	var rt := inv * rh
	var F := _fingers(sk, "Right")
	var moved := 0.0
	for k in 4:
		var pb := 0.0
		var ps := 0.0
		for fi in 5:
			var row: Array = F[fi]
			for j in 4:
				var p: Vector3
				if j < 3:
					if int(row[j]) < 0:
						continue
					p = bi * (X * sk.get_bone_global_pose(row[j]).origin)
				elif int(row[1]) >= 0 and int(row[2]) >= 0:
					p = bi * (X * _tip_row(sk, row))
				else:
					continue
				if fi > 0:
					pb = maxf(pb, _rbox_depth(p, full))
					continue
				var d := _rbox_depth(p, rbox_in)
				if d > 0.0:
					var sd := p.z + rbox_in.y + FINGER_R
					if sd < d:
						ps = maxf(ps, sd)
					else:
						pb = maxf(pb, d)
		if pb < 0.0005 and ps < 0.0005:
			break
		var mv := back * (pb + 0.001 if pb >= 0.0005 else 0.0) + right * (ps + 0.001 if ps >= 0.0005 else 0.0)
		moved += mv.length()
		rt += inv.basis * mv
		_arm(sk, "Right", rt, ib * rdir, ib * rpole, ib * racross)
	if dbg:
		dbg_w["rbox"] = moved

## quanto um ponto (no espaço da caixa, m) está na frente da parte de trás do aparelho, dentro do contorno dado
## (meia altura, meia largura): 0 = fora do contorno ou atrás
func _rbox_depth(p: Vector3, half: Vector2) -> float:
	if absf(p.y) > half.x + FINGER_R or absf(p.z) > half.y + FINGER_R:
		return 0.0
	return maxf(0.0, p.x + rbox_h.x + FINGER_R)

## braço esquerdo: solto (lbend), no guarda-mão (forma da arma), deslizando na arma, palma ou pinça num ponto
func _left_part(sk: Skeleton3D, inv: Transform3D, ib: Basis) -> void:
	if left_on and lbend >= 0.0:
		_left_soft(sk, inv, ib)
	elif left_on:
		# lweight < 1: o braço esquerdo se mistura com a animação, osso a osso (pistola: a mão esquerda solta vem para
		# trocar o pente e depois volta a ficar solta)
		var lch := _chain(sk, "Left") if lweight < 0.999 else []
		var lkeep: Array = []
		for i in lch:
			lkeep.append(sk.get_bone_pose_rotation(i))
		var lt := inv * lh
		var lfresh := not lshape.is_empty() and Engine.get_process_frames() - _shape_f <= 1
		var lmove := Vector3.ZERO
		if lfresh:
			var lt0 := lt
			_protract(sk, lt, 0.42)
			lt = _slide(sk, lt, (ib * (lshape.ax as Vector3)).normalized(), float(lshape.get("slide", 0.0)) / sk.global_transform.basis.get_scale().x)
			lmove = sk.global_transform.basis * (lt - lt0)
		elif lslide > 0.0 and lslide_ax != Vector3.ZERO:
			_protract(sk, lt, 0.42)
			lt = _slide(sk, lt, (ib * lslide_ax).normalized(), lslide / sk.global_transform.basis.get_scale().x)
		_arm(sk, "Left", lt, ib * ldir, ib * lpole, ib * lacross)
		if lpalm_on > 0.001 and _bone(sk, "LeftHandMiddle1") >= 0 and _bone(sk, "LeftHandIndex1") >= 0 and _bone(sk, "LeftHandPinky1") >= 0:
			# o punho anda até o meio da palma chegar no alvo (a mão acompanha o antebraço: repete até assentar);
			# com lpalm_on < 1 só essa parte da correção (a mão chegando ou saindo)
			var lt0 := lt
			for k in 4:
				var fix: Vector3 = lpalm_t.origin - _lpalm(sk).origin
				if fix.length() < 0.0008:
					break
				lt += inv.basis * fix
				_arm(sk, "Left", lt, ib * ldir, ib * lpole, ib * lacross)
			if lpalm_on < 0.999:
				lt = lt0.lerp(lt, lpalm_on)
				_arm(sk, "Left", lt, ib * ldir, ib * lpole, ib * lacross)
		if dbg:
			dbg_w["l"] = _gpos(sk, "LeftHand")
		if lfresh and contact:
			_wrap_shape(sk, "Left", lshape, false, lthumb + lmove if lthumb != Vector3.ZERO else Vector3.ZERO)
		else:
			_curl(sk, "Left", lcurl, false, lfingers)
		if lpinch_on > 0.001 and _bone(sk, "LeftHandThumb3") >= 0 and _bone(sk, "LeftHandIndex3") >= 0:
			var tgt := inv * lpinch
			for k in 3:
				var fix := (tgt - (_tip(sk, "LeftHandThumb") + _tip(sk, "LeftHandIndex")) * 0.5) * clampf(lpinch_on, 0.0, 1.0)
				if fix.length() < 0.0015:
					break
				lt += fix
				_arm(sk, "Left", lt, ib * ldir, ib * lpole, ib * lacross)
		for n in lch.size():
			var i: int = lch[n]
			sk.set_bone_pose_rotation(i, (lkeep[n] as Quaternion).slerp(sk.get_bone_pose_rotation(i), clampf(lweight, 0.0, 1.0)))
		if lobj != null and lobj.visible:
			_pinch(sk)
		if lmag != null and lmag.visible and _bone(sk, "LeftHandMiddle1") >= 0:
			lmag.global_transform = lmag_fix.interpolate_with(_lpalm(sk) * lmag_local, clampf(lmag_mix, 0.0, 1.0))

## braço esquerdo abrindo a lata: resolve tudo por inteiro (braço, punho, dedos, ponta do indicador no lacre)
## e no fim mistura cada osso com a pose da animação (lweight): a mão chega e sai sem girar de repente
func _left_soft(sk: Skeleton3D, inv: Transform3D, ib: Basis) -> void:
	var lw := clampf(lweight, 0.0, 1.0) * amount
	if lw <= 0.001:
		return
	var chain := _lchain(sk)
	var keep: Array = []
	for i in chain:
		keep.append(sk.get_bone_pose_rotation(i))
	var a0 := amount
	amount = 1.0
	var w := inv * lh
	var pole := ib * lpole
	var palm := ib * lpalm
	var hd := ib * ldir
	var gon := clampf(lgrip_on, 0.0, 1.0) if grip_node != null else 0.0
	var gt := Transform3D.IDENTITY
	if gon > 0.001:
		# alvo da palma no objeto já no lugar (a mão direita acabou de pôr o frasco na palma dela)
		gt = grip_node.global_transform * lgrip_local
		var gb := gt.basis.orthonormalized()
		var wr := gt.origin - gb.y * GRIP_PALM - gb.z * hand_len * GRIP_AT
		w = w.lerp(inv * wr, gon)
		hd = hd.lerp(ib * gb.z, gon).normalized()
		palm = palm.lerp(ib * gb.y, gon).normalized()
	_arm_soft(sk, "Left", w, pole, hd, lbend, palm)
	_curl(sk, "Left", lcurl, false, lfingers)
	if gon > 0.001:
		# o punho anda até o meio da palma ficar no alvo (a mão acompanha o antebraço: repete até assentar)
		for k in 4:
			var fix := (gt.origin - (_lpalm(sk) as Transform3D).origin) * gon
			if fix.length() < 0.0008:
				break
			w += inv.basis * fix
			_arm_soft(sk, "Left", w, pole, hd, lbend, palm)
	elif ltip_on > 0.001 and grip_node != null:
		# a mão já tem o formato: move o punho até a ponta do indicador chegar no lacre (a mão acompanha o
		# antebraço, então repete umas vezes até assentar)
		var tgt := inv * (grip_node.global_transform * ltip_local)
		for k in 4:
			var fix := (tgt - _tip(sk, "LeftHandIndex")) * ltip_on
			if fix.length() < 0.02:
				break
			w += fix
			_arm_soft(sk, "Left", w, pole, hd, lbend, palm)
	amount = a0
	if lw < 0.999:
		for n in chain.size():
			var i: int = chain[n]
			sk.set_bone_pose_rotation(i, (keep[n] as Quaternion).slerp(sk.get_bone_pose_rotation(i), lw))
	if lpalm_node != null:
		lpalm_node.global_transform = _lpalm(sk)

## palma esquerda (mundo): origem no meio da palma, na pele; X do mindinho para o indicador, Y para onde a palma
## olha, Z para os dedos
func _lpalm(sk: Skeleton3D) -> Transform3D:
	var H := _gpos(sk, "LeftHand")
	var M := _gpos(sk, "LeftHandMiddle1")
	var along := (M - H).normalized()
	var across := _gpos(sk, "LeftHandIndex1") - _gpos(sk, "LeftHandPinky1")
	across = (across - along * across.dot(along)).normalized()
	var palm := along.cross(across).normalized()
	return Transform3D(Basis(across, palm, along), H + along * H.distance_to(M) * GRIP_AT + palm * GRIP_PALM)

func _lchain(sk: Skeleton3D) -> Array:
	return _chain(sk, "Left")

## ossos de um braço (ombro, cotovelo, punho e dedos), para misturar com a animação
var _chains := {}
func _chain(sk: Skeleton3D, s: String) -> Array:
	if not _chains.has(s):
		var out: Array = []
		for n in ["Arm", "ForeArm", "Hand"]:
			var i := _bone(sk, s + n)
			if i >= 0:
				out.append(i)
		for fg in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for j in [1, 2, 3, 4]:
				var i := _bone(sk, "%sHand%s%d" % [s, fg, j])
				if i >= 0:
					out.append(i)
		_chains[s] = out
	return _chains[s]

## braço até "target" (cotovelo para "pole"); a mão aponta para "hdir" mas o punho dobra no máximo "maxb" (rad)
## em relação ao antebraço, e a palma vira para "palm"; parte do giro vai para o antebraço (TWIST_SHARE)
func _arm_soft(sk: Skeleton3D, s: String, target: Vector3, pole: Vector3, hdir: Vector3, maxb: float, palm: Vector3) -> void:
	if not _ik2(sk, s, target, pole):
		return
	var ie := _bs(sk, s, 1)
	var ih := _bs(sk, s, 2)
	var im := _bs(sk, s, 3)
	var ii := _bs(sk, s, 4)
	var ip := _bs(sk, s, 5)
	if im < 0 or ii < 0 or ip < 0:
		return
	for step in 2:
		var E := sk.get_bone_global_pose(ie).origin
		var W := sk.get_bone_global_pose(ih).origin
		var f := (W - E).normalized()
		var hd := hdir.normalized()
		var ang0 := f.angle_to(hd)
		if ang0 > maxb and ang0 > 1e-4:
			var axb := f.cross(hd)
			if axb.length() > 1e-5:
				hd = f.rotated(axb.normalized(), maxb)
		var pl := palm - hd * palm.dot(hd)
		if pl.length() < 1e-4:
			return
		pl = pl.normalized()
		var across := hd.cross(pl) if s == "Left" else pl.cross(hd)
		_aim_bone(sk, ih, sk.get_bone_global_pose(im).origin - W, hd)
		var ax := (sk.get_bone_global_pose(im).origin - W).normalized()
		var cur := sk.get_bone_global_pose(ip).origin - sk.get_bone_global_pose(ii).origin
		cur -= ax * cur.dot(ax)
		var want := across - ax * across.dot(ax)
		if cur.length() < 1e-4 or want.length() < 1e-4:
			return
		var ang := cur.normalized().signed_angle_to(want.normalized(), ax)
		if step == 0:
			_rot_global(sk, ie, Quaternion(f, ang * TWIST_SHARE))      # o antebraço gira junto (rádio e ulna)
		else:
			_rot_global(sk, ih, Quaternion(ax, ang))

## a inclinação para o lado nos ossos da coluna, inteira (sem a mistura do amount: ela já vem suave de quem pede)
var _lni := PackedInt32Array()
func _lean_bones(sk: Skeleton3D) -> void:
	var ax := (sk.global_transform.basis.orthonormalized().inverse() * lean_ax).normalized()
	if not ax.is_finite() or ax.length() < 0.5:
		return
	if _lni.size() != LEAN_BONES.size():
		_lni.clear()
		for bw in LEAN_BONES:
			_lni.append(_bone(sk, String(bw[0])))
	for k in _lni.size():
		var i := _lni[k]
		if i < 0:
			continue
		var g := sk.get_bone_global_pose(i)
		var ng := Basis(Quaternion(ax, lean * float(LEAN_BONES[k][1]))) * g.basis.orthonormalized()
		var p := sk.get_bone_parent(i)
		var pb := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
		sk.set_bone_pose_rotation(i, (pb.inverse() * ng).get_rotation_quaternion())

## o giro do tronco no banco (vyaw) nos ossos, inteiro (já vem suave de player.gd)
var _vyi := PackedInt32Array()
func _vyaw_bones(sk: Skeleton3D) -> void:
	var ib := sk.global_transform.basis.orthonormalized().inverse()
	var ax := (ib * vyaw_up).normalized()
	if not ax.is_finite() or ax.length() < 0.5:
		return
	if _vyi.size() != VYAW_BONES.size():
		_vyi.clear()
		for bw in VYAW_BONES:
			_vyi.append(_bone(sk, String(bw[0])))
	if absf(vyaw) > 0.0005:
		for k in _vyi.size():
			var i := _vyi[k]
			if i < 0:
				continue
			_rot_full(sk, i, Quaternion(ax, vyaw * float(VYAW_BONES[k][1])))
	# corpo para fora da janela: depois do giro, o tronco tomba para o lado do banco (a cabeça fica mais em pé)
	var lx := (ib * vlean_ax).normalized()
	if absf(vlean) > 0.0005 and lx.is_finite() and lx.length() > 0.5:
		if _lni.size() != LEAN_BONES.size():
			_lni.clear()
			for bw in LEAN_BONES:
				_lni.append(_bone(sk, String(bw[0])))
		for k in _lni.size():
			var i := _lni[k]
			if i >= 0:
				_rot_full(sk, i, Quaternion(lx, vlean * float(LEAN_BONES[k][1])))

## gira o osso no mundo, inteiro (sem misturar com amount): o tronco no banco vale com ou sem nada na mão
func _rot_full(sk: Skeleton3D, i: int, q: Quaternion) -> void:
	var g := sk.get_bone_global_pose(i)
	var ng := Basis(q) * g.basis.orthonormalized()
	var p := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
	sk.set_bone_pose_rotation(i, (pb.inverse() * ng).get_rotation_quaternion())

## as pernas deste boneco são filhas do "Spine" (não da cintura): sem isso elas iriam junto quando o tronco gira (mirar
## para cima ou para baixo, torcer, inclinar para o lado) e um pé sairia do chão. Guardadas antes dos giros do tronco e
## devolvidas depois, ficam onde a animação as pôs
const LEGS := ["LeftUpLeg", "RightUpLeg"]
var _lgi := PackedInt32Array()
var _lgk: Array[Transform3D] = [Transform3D(), Transform3D()]
func _legs_keep(sk: Skeleton3D) -> void:
	if _lgi.size() != LEGS.size():
		_lgi.clear()
		for nm in LEGS:
			_lgi.append(_bone(sk, String(nm)))
	for j in _lgi.size():
		if _lgi[j] >= 0:
			_lgk[j] = sk.get_bone_global_pose(_lgi[j])

func _legs_back(sk: Skeleton3D) -> void:
	for j in _lgi.size():
		var i := _lgi[j]
		var p := sk.get_bone_parent(i) if i >= 0 else -1
		if p < 0:
			continue
		var lt := sk.get_bone_global_pose(p).affine_inverse() * _lgk[j]
		sk.set_bone_pose_position(i, lt.origin)
		sk.set_bone_pose_rotation(i, lt.basis.get_rotation_quaternion())

## gira um osso no espaço do esqueleto (q aplicado por cima da rotação atual), misturando com "amount"
func _rot_global(sk: Skeleton3D, i: int, q: Quaternion) -> void:
	var g := sk.get_bone_global_pose(i)
	var ng := Basis(q) * g.basis.orthonormalized()
	var p := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
	var lq := (pb.inverse() * ng).get_rotation_quaternion()
	sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(lq, amount))

func _aim_bone(sk: Skeleton3D, i: int, cur: Vector3, want: Vector3) -> void:
	if cur.length() < 1e-5 or want.length() < 1e-5:
		return
	_rot_global(sk, i, Quaternion(cur.normalized(), want.normalized()))

## ombro e cotovelo: o punho vai para "target" e o cotovelo dobra para o lado de "pole" (cálculo de 2 ossos)
func _ik2(sk: Skeleton3D, s: String, target: Vector3, pole: Vector3) -> bool:
	var ia := _bs(sk, s, 0)
	var ie := _bs(sk, s, 1)
	var ih := _bs(sk, s, 2)
	if ia < 0 or ie < 0 or ih < 0:
		return false
	var A := sk.get_bone_global_pose(ia).origin
	var B := sk.get_bone_global_pose(ie).origin
	var C := sk.get_bone_global_pose(ih).origin
	var L1 := A.distance_to(B)
	var L2 := B.distance_to(C)
	var v := target - A
	var gap := (v.length() - (L1 + L2) * REACH_OK) * sk.global_transform.basis.get_scale().x
	if s == "Right":
		rgap = gap
	else:
		lgap = gap
	var d := clampf(v.length(), absf(L1 - L2) + 0.01, (L1 + L2) * 0.998)
	var vn := v.normalized()
	var p := pole - vn * pole.dot(vn)
	if p.length() < 1e-4:
		p = Vector3.DOWN - vn * Vector3.DOWN.dot(vn)
	p = p.normalized()
	var a := (L1 * L1 + d * d - L2 * L2) / (2.0 * d)
	var h := sqrt(maxf(0.0, L1 * L1 - a * a))
	var elbow := A + vn * a + p * h
	_aim_bone(sk, ia, B - A, elbow - A)
	var B2 := sk.get_bone_global_pose(ie).origin
	var C2 := sk.get_bone_global_pose(ih).origin
	_aim_bone(sk, ie, C2 - B2, (A + vn * d) - B2)
	return true

## com "wrist_line": para onde o cotovelo dobra para o antebraço sair na linha da mão (o cotovelo ideal fica um
## antebraço atrás do punho, na direção da mão; o cálculo de 2 ossos põe o cotovelo o mais perto que der dele)
func _line_pole(sk: Skeleton3D, s: String, target: Vector3, hdir: Vector3, pole: Vector3) -> Vector3:
	if wrist_line <= 0.001 or hdir.length() < 1e-4:
		return pole
	var ia := _bs(sk, s, 0)
	var ie := _bs(sk, s, 1)
	var ih := _bs(sk, s, 2)
	if ia < 0 or ie < 0 or ih < 0:
		return pole
	var A := sk.get_bone_global_pose(ia).origin
	var vn := (target - A).normalized()
	var L2 := sk.get_bone_global_pose(ie).origin.distance_to(sk.get_bone_global_pose(ih).origin)
	var e := target - hdir.normalized() * L2 - A
	e -= vn * e.dot(vn)
	var p0 := pole - vn * pole.dot(vn)
	if e.length() < 1e-4:
		return pole
	if p0.length() < 1e-4:
		return e
	var m := p0.normalized().lerp(e.normalized(), clampf(wrist_line, 0.0, 1.0))
	if m.length() <= 1e-3:
		m = e
	# braço apontando para baixo (pistola mirando para baixo): a linha da mão (e a dobra para baixo) levaria o cotovelo
	# para trás, para dentro da barriga; ele dobra para fora, para o lado do braço
	var ibs := sk.global_transform.affine_inverse().basis.orthonormalized()
	var k := smoothstep(0.3, 0.7, -vn.dot((ibs * Vector3.UP).normalized()))
	if k > 0.001 and side.length() > 0.001:
		m = m.normalized().lerp((ibs * side).normalized() * (1.0 if s == "Right" else -1.0), k)
	return m

func _arm(sk: Skeleton3D, s: String, target: Vector3, hdir: Vector3, pole: Vector3, across: Vector3) -> void:
	if not _ik2(sk, s, target, _line_pole(sk, s, target, hdir, pole)):
		return
	var ih := _bs(sk, s, 2)
	var im := _bs(sk, s, 3)
	if im < 0:
		return
	var share := rtwist if s == "Right" else 0.0
	for step in (2 if share > 0.001 else 1):
		var H := sk.get_bone_global_pose(ih).origin
		var M := sk.get_bone_global_pose(im).origin
		_aim_bone(sk, ih, M - H, hdir)
		# gira a mão em volta do eixo dos dedos: indicador e mindinho do jeito que seguram a arma
		var ii := _bs(sk, s, 4)
		var ip := _bs(sk, s, 5)
		if ii < 0 or ip < 0 or across.length() <= 0.01:
			return
		var ax := (sk.get_bone_global_pose(im).origin - sk.get_bone_global_pose(ih).origin).normalized()
		var cur := sk.get_bone_global_pose(ip).origin - sk.get_bone_global_pose(ii).origin
		cur -= ax * cur.dot(ax)
		var want := across - ax * across.dot(ax)
		if cur.length() <= 1e-4 or want.length() <= 1e-4:
			return
		var ang := cur.normalized().signed_angle_to(want.normalized(), ax)
		if step == 0 and share > 0.001:
			# primeiro o antebraço leva a parte dele do giro (rádio em volta da ulna); o giro continua do quadro
			# anterior (passando de meia volta não troca de lado de repente)
			var f := Engine.get_process_frames()
			if f != _rroll_f:
				if f - _rroll_f <= 2:
					ang += TAU * round((_rroll - ang) / TAU)
				_rroll = ang
				_rroll_f = f
			var ie := _bs(sk, s, 1)
			_rot_global(sk, ie, Quaternion((H - sk.get_bone_global_pose(ie).origin).normalized(), ang * share))
		else:
			_rot_global(sk, ih, Quaternion(ax, ang))

## fecha os dedos em volta da arma (cada junta gira em direção à palma)
func _curl(sk: Skeleton3D, s: String, amt: float, trig: bool, per: Array = []) -> void:
	if amt <= 0.01 or not fingers:
		return
	# arma ou soco (sem "per"): a mão fica no mesmo formato por uns quadros, então, como em _wrap_shape, só é refeito
	# a cada FING_EVERY quadros (no meio só copia as rotações guardadas) enquanto a força da curva não muda
	var fr := Engine.get_process_frames()
	var key := ""
	if per.is_empty() and amount > 0.999:
		key = "c" + s + ("t" if trig else "")
		var c: Dictionary = _fcache.get(key, {})
		if not c.is_empty() and fr - int(c.f) >= 0 and fr - int(c.f) < FING_EVERY and absf(float(c.a) - amt) < 1e-4:
			for e in c.q:
				sk.set_bone_pose_rotation(e[0], e[1])
			return
	var ih := _bs(sk, s, 2)
	var ii := _bs(sk, s, 4)
	var ip := _bs(sk, s, 5)
	var im := _bs(sk, s, 3)
	if ih < 0 or ii < 0 or ip < 0 or im < 0:
		return
	var across := sk.get_bone_global_pose(ii).origin - sk.get_bone_global_pose(ip).origin
	var along := sk.get_bone_global_pose(im).origin - sk.get_bone_global_pose(ih).origin
	var palm := across.cross(along).normalized() * (-1.0 if s == "Left" else 1.0)
	# com "per" (mão esquerda abrindo a lata) o eixo de dobra de cada dedo (a dobradiça) sai da 1ª junta e vale
	# para as outras: recalcular em cada junta vira o eixo ao contrário quando o dedo passa de 90° e a ponta
	# dobra para trás (mão em garra). Sem "per" (armas, soco) fica o cálculo de sempre, junta por junta.
	var fixed := per.size() == 5
	var F := _fingers(sk, s)
	for fi in 5:
		var row: Array = F[fi]
		var fm: float = float(per[fi]) if fixed else 1.0
		var hinge := Vector3.ZERO
		for j in [1, 2, 3]:
			var b: int = row[j - 1]
			if b < 0:
				continue
			if hinge == Vector3.ZERO or not fixed:
				var c: int = row[j]
				var b0 := sk.get_bone_global_pose(b).origin
				var dir: Vector3
				if c >= 0:
					dir = sk.get_bone_global_pose(c).origin - b0
				else:
					dir = b0 - sk.get_bone_global_pose(sk.get_bone_parent(b)).origin
				var ax := dir.cross(palm)
				if ax.length() < 1e-5:
					if fixed:
						break
					continue
				hinge = ax.normalized()
			var ang: float = (CURL_T[j] if fi == 0 else CURL[j]) * amt * fm
			if fi == 1 and trig:
				ang *= 0.3
			_rot_global(sk, b, Quaternion(hinge, ang))
	if key != "":
		var q := []
		for row in F:
			for b in row:
				if int(b) >= 0:
					q.append([int(b), sk.get_bone_pose_rotation(int(b))])
		_fcache[key] = {"f": fr, "a": amt, "q": q}

## ponta do dedo (espaço do esqueleto): o osso 4 se existir, senão a 3ª falange esticada
func _tip(sk: Skeleton3D, f: String) -> Vector3:
	var i4 := _bone(sk, f + "4")
	if i4 >= 0:
		return sk.get_bone_global_pose(i4).origin
	var b3 := sk.get_bone_global_pose(_bone(sk, f + "3")).origin
	return b3 + (b3 - sk.get_bone_global_pose(_bone(sk, f + "2")).origin) * 0.8

# ---------------- objeto na mão (lata) ----------------
func _gpos(sk: Skeleton3D, n: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(_bone(sk, n)).origin

## põe a lata na palma (pela posição de verdade dos ossos) e fecha os dedos em volta dela
func _grip(sk: Skeleton3D) -> void:
	for n in ["RightHand", "RightHandMiddle1", "RightHandIndex1", "RightHandPinky1"]:
		if _bone(sk, n) < 0:
			return
	var H := _gpos(sk, "RightHand")
	var M := _gpos(sk, "RightHandMiddle1")
	var I := _gpos(sk, "RightHandIndex1")
	var P := _gpos(sk, "RightHandPinky1")
	hand_len = H.distance_to(M)
	var along := (M - H).normalized()
	var across := I - P
	across = (across - along * across.dot(along)).normalized()       # do mindinho para o indicador = eixo da lata
	var palm := across.cross(along).normalized()
	var pc := H + along * hand_len * GRIP_AT + palm * (GRIP_PALM + grip_r)
	var base := pc - across * grip_y
	var z := (-palm).rotated(across, grip_turn)
	grip_node.global_transform = Transform3D(Basis(across.cross(z).normalized(), across, z), base)
	var ib := sk.global_transform.basis.orthonormalized().inverse()
	for fg in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
		_wrap(sk, fg, base, across, palm, ib)

## objeto na pinça da mão esquerda (entre as pontas do polegar e do indicador), apontando para lobj_dir (-Z dele)
func _pinch(sk: Skeleton3D) -> void:
	if _bone(sk, "LeftHandThumb3") < 0 or _bone(sk, "LeftHandIndex3") < 0:
		return
	var th := sk.global_transform * _tip(sk, "LeftHandThumb")
	var ix := sk.global_transform * _tip(sk, "LeftHandIndex")
	var z := -lobj_dir.normalized()
	var x := ix - th if lobj_across == Vector3.ZERO else lobj_across
	x -= z * x.dot(z)
	if x.length() < 1e-4:
		x = z.cross(Vector3.UP)
	x = x.normalized()
	lobj.global_transform = Transform3D(Basis(x, z.cross(x), z), (th + ix) * 0.5)

## distância de um ponto até a superfície da lata (negativo = dentro); fora da altura dela não encosta
func _can_gap(p: Vector3, base: Vector3, ax: Vector3) -> float:
	var v := p - base
	var h := v.dot(ax)
	if h < -0.01 or h > grip_h + 0.01:
		return 1.0
	return (v - ax * h).length() - grip_r

## dedo fecha junta por junta até a ponta da junta encostar na lata (com a grossura do dedo)
func _wrap(sk: Skeleton3D, fg: String, base: Vector3, ax: Vector3, palm: Vector3, ib: Basis) -> void:
	var thumb := fg == "Thumb"
	for j in [1, 2, 3]:
		var b := _bone(sk, "RightHand%s%d" % [fg, j])
		if b < 0:
			return
		var b0 := _gpos(sk, "RightHand%s%d" % [fg, j])
		var tip: Vector3
		if j < 3:
			tip = _gpos(sk, "RightHand%s%d" % [fg, j + 1])
		else:
			var prev := _gpos(sk, "RightHand%s%d" % [fg, j - 1])
			tip = b0 + (b0 - prev) * 0.8
		var seg := tip - b0
		if seg.length() < 1e-4:
			continue
		var rax := seg.cross(palm)
		if rax.length() < 1e-5:
			continue
		rax = rax.normalized()
		var amax := 1.0 if thumb else 1.65
		var step := 0.06
		var best := 0.0
		var a := step
		while a <= amax:
			var t2 := b0 + seg.rotated(rax, a)
			var mid := b0 + seg.rotated(rax, a) * 0.5
			if _can_gap(t2, base, ax) < FINGER_R or _can_gap(mid, base, ax) < FINGER_R:
				break
			best = a
			a += step
		if best > 0.0:
			_rot_global(sk, b, Quaternion((ib * rax).normalized(), best))

# ---------------- arma: pegada por contato ----------------
static func _ptv(v: Array) -> Vector3:
	return Vector3(0.0, float(v[1]) / 100.0, -float(v[0]) / 100.0)

## testes: valores que substituem os de items.gd na pegada (calibrar sem mexer na tabela); gun.gd também lê daqui
## "ER" e "IF" (olho e zoom da mira) e "WL" (pulso reto, wrist_line)
static var tune := {}

## alvos das mãos numa arma com o formato do punho ("GA", "GW") e do guarda-mão ("HG") em items.gd.
## As juntas dos dedos (nós) vão para um ponto escolhido ao lado da peça ("GK", "HK") e a mão aponta para
## "GP"/"HP"/"HF"; o punho do braço fica atrás, a um comprimento de mão. Pontas do indicador no gatilho ("GI") e dos
## polegares ("GT", "HT"). T = arma no mundo (origem no ponto G, cano para -Z).
## left = mão esquerda no guarda-mão (recarregando: livre). Devolve false se a arma não tem esses dados.
func weapon_grip(T: Transform3D, W0: Dictionary, left := true) -> bool:
	_shape_f = Engine.get_process_frames()
	if not W0.has("GA"):
		rshape = {}
		lshape = {}
		return false
	var W := W0
	if not tune.is_empty():
		W = W0.duplicate()
		W.merge(tune, true)
	var B := T.basis.orthonormalized()
	var G := _ptv(W.G)
	var rt := B.x
	var fw := -B.z
	# mão direita: nós dos dedos do lado direito do punho, dedos dando a volta pela frente, mindinho embaixo
	var ga: Array = W.GA
	var top := T * (_ptv([ga[0], ga[1]]) - G)
	var bot := T * (_ptv([ga[2], ga[3]]) - G)
	var u := (top - bot).normalized()                        # do mindinho para o indicador
	var fp := (fw - u * fw.dot(u)).normalized()               # frente do punho
	var gw: Array = W.GW
	var t := (float(W.get("GC", (float(ga[1]) + float(ga[3])) * 0.5)) - float(ga[3])) / (float(ga[1]) - float(ga[3]))
	var C := bot.lerp(top, t)
	var gk: Array = W.get("GK", [0.5, 2.8])
	var K := C + fp * float(gk[0]) / 100.0 + rt * float(gk[1]) / 100.0
	var phi := deg_to_rad(float(W.get("GP", 12.0)))
	var l := (fp * cos(phi) + rt * sin(phi)).normalized()
	# "GL": a mão levanta (graus) em volta dos nós dos dedos: o punho desce para trás da empunhadura e o antebraço sai
	# na linha da mão (pistola: os braços sobem dos ombros até a arma na altura do olho)
	l = l.rotated(rt, deg_to_rad(float(W.get("GL", 0.0))))
	rh = K - l * hand_len
	rdir = l
	racross = -u
	rshape = {"o": bot, "ax": u, "len": top.distance_to(bot), "ref": fp, "a": float(gw[0]) / 100.0, "b": float(gw[1]) / 100.0}
	# ponta do indicador no gatilho e do polegar no lado esquerdo do punho ([x, y, lado] em cm, como G)
	var gi: Array = W.get("GI", [])
	rtrig = T * (_ptv(gi) - G + Vector3(float(gi[2]) / 100.0, 0.0, 0.0)) if gi.size() == 3 else Vector3.ZERO
	rtrig_k = float(W.get("GJ", 0.7))
	rtrig_s = float(W.get("GS", -1.0))
	var gt: Array = W.get("GT", [])
	rthumb = T * (_ptv(gt) - G + Vector3(float(gt[2]) / 100.0, 0.0, 0.0)) if gt.size() == 3 else Vector3.ZERO
	if dbg:
		dbg_w["K"] = K
	lshape = {}
	if left and W.has("VG"):
		# mão esquerda no punho vertical da frente ("VG": eixo dele [x, y em cima, x, y embaixo], "VW" semi-eixos
		# [frente, lado]): espelho da direita no punho de trás. Nós dos dedos do lado esquerdo ("VK" [frente, lado
		# esquerdo] a partir do eixo na altura "VC"), dedos dando a volta pela frente, indicador em cima e mindinho
		# embaixo; "VP" gira a mão para a esquerda (graus) e "VT" é a ponta do polegar [x, y, lado], como "GT"
		var vg: Array = W.VG
		var vtop := T * (_ptv([vg[0], vg[1]]) - G)
		var vbot := T * (_ptv([vg[2], vg[3]]) - G)
		# "VS": eixo deslocado para a direita (cm). Pistola: o "punho" da esquerda é a mão direita fechada no punho
		# (a palma esquerda encosta na placa e os dedos abraçam os da direita pela frente)
		if W.has("VS"):
			vtop += rt * float(W.VS) / 100.0
			vbot += rt * float(W.VS) / 100.0
		var vc := (float(W.get("VC", (float(vg[1]) + float(vg[3])) * 0.5)) - float(vg[3])) / (float(vg[1]) - float(vg[3]))
		var VCp := vbot.lerp(vtop, vc)
		# "VL": a mão esquerda levanta (graus) em volta do lado da arma: o punho esquerdo desce e o antebraço vem de baixo
		# na linha da mão. "VLC": quanto desse giro leva junto o eixo que os dedos abraçam (os dedos da esquerda cruzam os
		# da direita na diagonal, como na pegada de verdade com o punho de apoio virado para baixo)
		var vl := deg_to_rad(float(W.get("VL", 0.0)))
		var vlc := clampf(float(W.get("VLC", 0.0)), 0.0, 1.0)
		if vl != 0.0 and vlc > 0.0:
			vtop = VCp + (vtop - VCp).rotated(rt, vl * vlc)
			vbot = VCp + (vbot - VCp).rotated(rt, vl * vlc)
		var vu := (vtop - vbot).normalized()
		var vfp := (fw - vu * fw.dot(vu)).normalized()
		var vw: Array = W.get("VW", [1.6, 1.35])
		var vk: Array = W.get("VK", [0.6, 2.85])
		var KV := VCp + vfp * float(vk[0]) / 100.0 - rt * float(vk[1]) / 100.0
		var vph := deg_to_rad(float(W.get("VP", 0.0)))
		var lv := (vfp * cos(vph) - rt * sin(vph)).normalized()
		lv = lv.rotated(rt, vl * (1.0 - vlc))
		lh = KV - lv * hand_len
		ldir = lv
		lacross = -vu
		var vth: Array = W.get("VT", [])
		lthumb = T * (_ptv(vth) - G + Vector3(float(vth[2]) / 100.0, 0.0, 0.0)) if vth.size() == 3 else Vector3.ZERO
		lshape = {"o": vbot, "ax": vu, "len": vtop.distance_to(vbot), "ref": vfp, "a": float(vw[0]) / 100.0, "b": float(vw[1]) / 100.0}
		if dbg:
			dbg_w["KL"] = KV
	elif left and W.has("HG"):
		# mão esquerda embaixo do guarda-mão: palma para cima, indicador para a frente, dedos subindo pelo lado direito
		var hg: Array = W.HG
		var c0 := T * (_ptv([hg[0], hg[2]]) - G)
		var c1 := T * (_ptv([hg[1], hg[2]]) - G)
		var ax := (c1 - c0).normalized()
		var r := float(hg[3]) / 100.0
		var CL := T * (_ptv([W.F[0], hg[2]]) - G)
		var hk: Array = W.get("HK", [-3.4, 0.8])
		var KL := CL + B.y * float(hk[0]) / 100.0 + rt * float(hk[1]) / 100.0
		var th := deg_to_rad(float(W.get("HP", 10.0)))
		var ps := deg_to_rad(float(W.get("HF", 0.0)))
		var ll := (rt * cos(th) * cos(ps) + B.y * sin(th) + fw * cos(th) * sin(ps))
		ll = (ll - ax * ll.dot(ax)).normalized()
		lh = KL - ll * hand_len
		ldir = ll
		lacross = -ax
		# polegar esquerdo pelo lado esquerdo do guarda-mão, apontando para a frente ([frente, cima, lado] em cm
		# a partir do eixo em F)
		var ht: Array = W.get("HT", [])
		lthumb = CL + fw * float(ht[0]) / 100.0 + B.y * float(ht[1]) / 100.0 + rt * float(ht[2]) / 100.0 if ht.size() == 3 else Vector3.ZERO
		lshape = {"o": c0, "ax": ax, "len": c0.distance_to(c1), "ref": B.y, "a": r, "b": r,
			"slide": maxf(0.0, (float(W.F[0]) - float(hg[0])) / 100.0 - 0.03)}
		if dbg:
			dbg_w["KL"] = KL
	return true

## forma que os dedos estão agarrando agora: copiada do dicionário uma vez por cálculo (a busca mede a distância
## centenas de vezes)
var _so := Vector3.ZERO
var _sax := Vector3.UP
var _se1 := Vector3.RIGHT
var _se2 := Vector3.BACK
var _slen := 0.0
var _sia := 1.0
var _sib := 1.0
var _smin := 0.0

func _use_shape(sh: Dictionary) -> void:
	_so = sh.o
	_sax = sh.ax
	_se1 = sh.ref
	_se2 = _sax.cross(_se1)
	_slen = float(sh.len)
	_sia = 1.0 / float(sh.a)
	_sib = 1.0 / float(sh.b)
	_smin = minf(float(sh.a), float(sh.b))

## distância de um ponto até a superfície do cilindro elíptico (negativo = dentro); fora do comprimento não encosta
func _shape_gap(p: Vector3) -> float:
	var v := p - _so
	var h := v.dot(_sax)
	if h < -0.012 or h > _slen + 0.012:
		return 1.0
	var r := v - _sax * h
	var qu := r.dot(_se1) * _sia
	var qw := r.dot(_se2) * _sib
	var q := sqrt(qu * qu + qw * qw)
	if q < 1e-6:
		return -_smin
	var rl := r.length()
	return rl - rl / q

## fecha os dedos de uma mão em volta da peça (cada dedo dobra sempre em volta da mesma dobradiça). A mão fica
## sempre no mesmo lugar da arma, então o formato vale por uns quadros: só é refeito a cada FING_EVERY (no meio
## só copia as rotações guardadas) e cada junta começa do ângulo da última vez (quase sempre ainda serve)
var _fcache := {}
var _fang := {}                    # último ângulo de cada junta (pelo número do osso)
const FING_EVERY := 5
const WRAP_LIM := [1.6, 1.7, 1.3]  # dobra máxima de cada junta (rad)

func _wrap_shape(sk: Skeleton3D, s: String, sh: Dictionary, trig: bool, thumb_t := Vector3.ZERO, trig_t := Vector3.ZERO) -> void:
	if not fingers:
		return
	var fr := Engine.get_process_frames()
	var key := s + ("t" if trig else "")
	var c: Dictionary = _fcache.get(key, {})
	if amount > 0.999 and not c.is_empty() and fr - int(c.f) >= 0 and fr - int(c.f) < FING_EVERY:
		var qs: Array = c.q
		for e in qs:
			sk.set_bone_pose_rotation(e[0], e[1])
		return
	var t0 := Time.get_ticks_usec() if dbg else 0
	_use_shape(sh)
	var F := _fingers(sk, s)
	var ih := _bs(sk, s, 2)
	var ii: int = F[1][0]
	var im: int = F[2][0]
	var ip: int = F[4][0]
	if ih < 0 or ii < 0 or im < 0 or ip < 0:
		return
	var X := sk.global_transform
	var H := X * sk.get_bone_global_pose(ih).origin
	var M := X * sk.get_bone_global_pose(im).origin
	if s == "Right":
		hand_len = H.distance_to(M)
	var along := (M - H).normalized()
	var across := X * sk.get_bone_global_pose(ii).origin - X * sk.get_bone_global_pose(ip).origin
	across = (across - along * across.dot(along)).normalized()
	var palm := across.cross(along).normalized() * (-1.0 if s == "Left" else 1.0)
	var ib := X.basis.orthonormalized().inverse()
	for fi in 5:
		var row: Array = F[fi]
		if fi == 0:
			if thumb_t != Vector3.ZERO:
				_reach_f(sk, row, palm, ib, thumb_t, 1.0, 0.8, 1.2)
			else:
				_fix_f(sk, row, palm, ib, [0.6, 0.6, 0.5])
		elif fi == 1 and trig:
			# indicador no gatilho (pistola: reto, deitado na arma na direção do gatilho)
			if trig_t != Vector3.ZERO and rtrig_s >= 0.0:
				_straight_f(sk, row, palm, ib, trig_t, deg_to_rad(rtrig_s))
			elif trig_t != Vector3.ZERO:
				_reach_f(sk, row, palm, ib, trig_t, 1.0, rtrig_k, 1.6)
			else:
				_fix_f(sk, row, palm, ib, [0.22, 0.55, 0.35])
		else:
			_wrap_f(sk, row, palm, ib)
	var q := []
	for row in F:
		for b in row:
			if int(b) >= 0:
				q.append([int(b), sk.get_bone_pose_rotation(int(b))])
	_fcache[key] = {"f": fr, "q": q}
	if dbg:
		dbg_w["us"] = int(dbg_w.get("us", 0)) + Time.get_ticks_usec() - t0
		dbg_w["n"] = int(dbg_w.get("n", 0)) + 1
		dbg_w["tip" + s] = X * _tip_row(sk, F[1])
		dbg_w["thumb" + s] = X * _tip_row(sk, F[0])

## ponta do dedo (espaço do esqueleto) pelos números dos ossos [junta 1, 2, 3, 4]
func _tip_row(sk: Skeleton3D, row: Array) -> Vector3:
	if int(row[3]) >= 0:
		return sk.get_bone_global_pose(row[3]).origin
	var b3 := sk.get_bone_global_pose(row[2]).origin
	return b3 + (b3 - sk.get_bone_global_pose(row[1]).origin) * 0.8

## um dedo: cada junta fecha até a ponta da falange encostar na peça (já encostando: abre até soltar)
func _wrap_f(sk: Skeleton3D, row: Array, palm: Vector3, ib: Basis) -> void:
	var X := sk.global_transform
	var hinge := Vector3.ZERO
	var hs := Vector3.ZERO
	for j in 3:
		var bi: int = row[j]
		if bi < 0:
			return
		var b0 := X * sk.get_bone_global_pose(bi).origin
		var tip: Vector3
		if j < 2:
			if int(row[j + 1]) < 0:
				return
			tip = X * sk.get_bone_global_pose(row[j + 1]).origin
		else:
			tip = b0 + (b0 - X * sk.get_bone_global_pose(row[1]).origin) * 0.8
		var seg := tip - b0
		if seg.length() < 1e-4:
			return
		if hinge == Vector3.ZERO:
			var hx := seg.cross(palm)
			if hx.length() < 1e-5:
				return
			hinge = hx.normalized()
			hs = (ib * hinge).normalized()
		var amax: float = WRAP_LIM[j]
		var ok := 0.0
		var prev: float = _fang.get(bi, 9.0)
		if prev < 8.0 and not _touch(b0, seg.rotated(hinge, prev)) and (prev >= amax - 0.001 or _touch(b0, seg.rotated(hinge, minf(prev + 0.06, amax)))):
			ok = prev                      # o ângulo da última vez ainda encosta certinho
		elif _touch(b0, seg):
			while ok > -0.5:
				ok -= 0.05
				if not _touch(b0, seg.rotated(hinge, ok)):
					break
		else:
			# fecha em passos até encostar e acerta o ponto entre o último solto e o primeiro encostado
			var lo := 0.0
			var hi := -1.0
			while lo < amax:
				var a2 := minf(lo + 0.2, amax)
				if _touch(b0, seg.rotated(hinge, a2)):
					hi = a2
					break
				lo = a2
			if hi > 0.0:
				for it in 4:
					var md := (lo + hi) * 0.5
					if _touch(b0, seg.rotated(hinge, md)):
						hi = md
					else:
						lo = md
			ok = lo
		_fang[bi] = ok
		if dbg:
			dbg_w[String(sk.get_bone_name(bi))] = [snappedf(ok, 0.01), snappedf(_shape_gap(b0) * 100.0, 0.1), snappedf(_shape_gap(b0 + seg) * 100.0, 0.1)]
		if absf(ok) > 0.001:
			_rot_global(sk, bi, Quaternion(hs, ok))

## a falange encosta na peça: a ponta dela chega na grossura do dedo (ou o meio afunda demais: falange longa
## numa peça fina)
func _touch(b0: Vector3, seg: Vector3) -> bool:
	return _shape_gap(b0 + seg) < FINGER_R or _shape_gap(b0 + seg * 0.5) < FINGER_R * 0.3

## dedo com curvatura fixa (rad em cada junta), dobrando na direção da palma
func _fix_f(sk: Skeleton3D, row: Array, palm: Vector3, ib: Basis, ang: Array) -> void:
	var i1: int = row[0]
	var i2: int = row[1]
	if i1 < 0 or i2 < 0:
		return
	var hx := (sk.get_bone_global_pose(i2).origin - sk.get_bone_global_pose(i1).origin)
	hx = (sk.global_transform.basis * hx).cross(palm)
	if hx.length() < 1e-5:
		return
	var hs := (ib * hx.normalized()).normalized()
	for j in 3:
		var bi: int = row[j]
		if bi < 0:
			return
		_rot_global(sk, bi, Quaternion(hs, float(ang[j])))

## mão esquerda no guarda-mão: se o braço não alcança o ponto, a mão escorrega pelo guarda-mão para trás
## (eixo "ax", no máximo "most") até o braço alcançar com o cotovelo ainda um pouco dobrado
func _slide(sk: Skeleton3D, t: Vector3, ax: Vector3, most: float) -> Vector3:
	var ia := _bone(sk, "LeftArm")
	var ie := _bone(sk, "LeftForeArm")
	var ih := _bone(sk, "LeftHand")
	if ia < 0 or ie < 0 or ih < 0 or most <= 0.0:
		return t
	var A := sk.get_bone_global_pose(ia).origin
	var E := sk.get_bone_global_pose(ie).origin
	var R := (A.distance_to(E) + E.distance_to(sk.get_bone_global_pose(ih).origin)) * 0.985
	var d := t - A
	if d.length() <= R:
		return t
	var b := d.dot(ax)
	var disc := b * b - d.length_squared() + R * R
	var sl := b - sqrt(disc) if disc >= 0.0 else b
	sl = clampf(sl, 0.0, most)
	if dbg:
		dbg_w["slide"] = sl * sk.global_transform.basis.get_scale().x
	return t - ax * sl

## ponta do dedo (espaço do esqueleto) pela direção do osso da ponta: a falange da ponta sai pelo mesmo eixo local
## que o osso de antes usa para chegar no filho (_tip_row só estica a linha das juntas 2 e 3, sem a dobra da última)
func _tip_real(sk: Skeleton3D, row: Array) -> Vector3:
	if int(row[3]) >= 0:
		return sk.get_bone_global_pose(row[3]).origin
	var p2 := sk.get_bone_global_pose(row[1])
	var p3 := sk.get_bone_global_pose(row[2])
	var ld := p2.basis.inverse() * (p3.origin - p2.origin)
	return p3.origin + (p3.basis * ld) * 0.8

## dedo reto apontando para um ponto (indicador da pistola deitado na arma, na direção do gatilho, sem precisar
## chegar nele): cada falange fica na linha da anterior, só com uma curvinha natural "curl" na junta do meio (metade
## na da ponta) para o lado da palma, e a junta 1 gira para o dedo apontar para o ponto. O dedo fica do tamanho dele
func _straight_f(sk: Skeleton3D, row: Array, palm: Vector3, ib: Basis, tgt: Vector3, curl: float) -> void:
	var i1: int = row[0]
	var i2: int = row[1]
	var i3: int = row[2]
	if i1 < 0 or i2 < 0 or i3 < 0:
		return
	var X := sk.global_transform
	var b1 := X * sk.get_bone_global_pose(i1).origin
	var b2 := X * sk.get_bone_global_pose(i2).origin
	var b3 := X * sk.get_bone_global_pose(i3).origin
	var d1 := b2 - b1
	var hx := d1.cross(palm)
	if hx.length() < 1e-5:
		return
	var h := hx.normalized()
	_aim_bone(sk, i2, ib * (b3 - b2), ib * d1.rotated(h, curl))
	b3 = X * sk.get_bone_global_pose(i3).origin
	_aim_bone(sk, i3, ib * (X * _tip_real(sk, row) - b3), ib * (b3 - b2).rotated(h, curl * 0.5))
	_aim_bone(sk, i1, ib * (X * _tip_real(sk, row) - b1), ib * (tgt - b1))

## dedo com a ponta num ponto da arma (indicador no gatilho, polegar do lado da peça): fecha as juntas 2 e 3
## (na proporção k) até a ponta ficar à mesma distância da junta 1 que o ponto, depois gira a junta 1 para a
## ponta chegar nele
func _reach_f(sk: Skeleton3D, row: Array, palm: Vector3, ib: Basis, tgt: Vector3, k0: float, k1: float, amax: float) -> void:
	var i1: int = row[0]
	var i2: int = row[1]
	var i3: int = row[2]
	if i1 < 0 or i2 < 0 or i3 < 0:
		return
	var X := sk.global_transform
	var b1 := X * sk.get_bone_global_pose(i1).origin
	var b2 := X * sk.get_bone_global_pose(i2).origin
	var b3 := X * sk.get_bone_global_pose(i3).origin
	var tp := X * _tip_row(sk, row)
	var hx := (b2 - b1).cross(palm)
	if hx.length() < 1e-5:
		return
	var h := hx.normalized()
	var want := b1.distance_to(tgt)
	var v23 := b3 - b2
	var v3t := tp - b3
	# as juntas 2 e 3 giram na mesma dobradiça: a ponta sai na conta, sem mexer no esqueleto a cada tentativa
	var lo := 0.0
	var hi := amax
	for it in 7:
		var md := (lo + hi) * 0.5
		var e3 := b2 + v23.rotated(h, md * k0)
		var et := e3 + v3t.rotated(h, md * (k0 + k1))
		if b1.distance_to(et) > want:
			lo = md
		else:
			hi = md
	var hs := (ib * h).normalized()
	_rot_global(sk, i2, Quaternion(hs, lo * k0))
	_rot_global(sk, i3, Quaternion(hs, lo * k1))
	var tip := X * _tip_row(sk, row)
	_aim_bone(sk, i1, ib * (tip - b1), ib * (tgt - b1))

## o ombro esquerdo vai para a frente (a clavícula gira, no máximo "most" rad) quando o braço não alcança o
## ponto: como uma pessoa esticando o braço para segurar o guarda-mão
func _protract(sk: Skeleton3D, t: Vector3, most: float) -> void:
	var ic := _bone(sk, "LeftShoulder")
	var ia := _bone(sk, "LeftArm")
	var ie := _bone(sk, "LeftForeArm")
	var ih := _bone(sk, "LeftHand")
	if ic < 0 or ia < 0 or ie < 0 or ih < 0:
		return
	var C := sk.get_bone_global_pose(ic).origin
	var A := sk.get_bone_global_pose(ia).origin
	var E := sk.get_bone_global_pose(ie).origin
	var R := (A.distance_to(E) + E.distance_to(sk.get_bone_global_pose(ih).origin)) * 0.985
	if A.distance_to(t) <= R:
		return
	var ax := (A - C).cross(t - C)
	if ax.length() < 1e-6:
		return
	ax = ax.normalized()
	var lo := 0.0
	var hi := most
	if (C + (A - C).rotated(ax, most)).distance_to(t) > R:
		lo = most
	else:
		for it in 7:
			var md := (lo + hi) * 0.5
			if (C + (A - C).rotated(ax, md)).distance_to(t) > R:
				lo = md
			else:
				hi = md
		lo = hi
	if dbg:
		dbg_w["prot"] = rad_to_deg(lo)
	_rot_global(sk, ic, Quaternion(ax, lo))
