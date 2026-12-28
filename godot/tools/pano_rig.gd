## Ferramenta (roda no computador, não vai no jogo; usada por tools/build_roupas.gd): física de pano de uma peça.
## Onde o tecido fica solto (barra da camiseta, ponta da manga curta, canela da calça, barra da bermuda) entram correntes
## de "ossos de pano" penduradas no corpo. Os pesos da malha passam da pele para essas correntes aos poucos (sem degrau)
## e a malha guarda tudo o que o jogo precisa (scripts/pano.gd cria os ossos e o SpringBoneSimulator3D):
##   meta "pano": {"ossos": [[nome, pai, repouso no espaço do esqueleto]], "cadeias": [...], "colisores": [...]}
##   meta "pano_skin": Skin da peça (a do corpo e mais os ossos de pano, pelo nome)
## Colisão: cada osso de pano tem um plano preso no corpo logo por dentro da ponta dele. O plano fica onde a ponta pode
## chegar girando para dentro até o primeiro ponto do pano daquele osso encostar na pele (ou na calça, na barra da camiseta):
## o pano balança para fora e para dentro só até o corpo. Mais cápsulas nas coxas e antebraços (a coxa que sobe empurra a
## barra), nos lados do peito (manga) e na outra perna (calça). Tudo medido na pele; parado nada encosta. E por último uma
## esfera "por dentro" em volta da ponta de cada osso: o pano não se afasta mais que alguns cm de onde ficaria sem física
## (a manga ou a canela que abre demais mostraria a pele escondida por baixo).
extends RefCounted

const OF := preload("res://scripts/outfit.gd")

const TORSO_Z := [115.0, 103.5, 92.0]   # juntas da barra da camiseta (cm, medidas de referência; barra 93, ver _torso_z)
const TORSO_N := 12
const TORSO_FIM := 7.0                 # a última junta continua 7 cm para baixo (passa da barra)
const MANGA_N := 6
const PERNA_N := 8
const R_TORSO := 0.6                   # raio das juntas do pano (cm)
const R_MANGA := 0.4
const R_PERNA := 0.45
const CALCA_Z := 111.0                 # abaixo disso a barra da camiseta passa por cima da calça
const CALCA_E := 1.2                   # espessura da calça por baixo (cm)

static var M := Transform3D()          # malha -> esqueleto
static var sk: Skeleton3D
static var J := {}                     # juntas do corpo (malha, cm)
static var BV := PackedVector3Array()  # pele do corpo (malha)
static var BDOM := PackedStringArray() # osso principal de cada vértice da pele
static var BN := PackedVector3Array()  # normal da pele
static var GRADE := {}                 # célula (2,5 cm) -> vértices da pele
static var CALCA_V := PackedVector3Array()  # calças já montadas nesta rodada (malha, cm): raio da coxa que empurra a camiseta
const QUADRIL := Vector3(8.0, -1.0, 101.0)  # centro das esferas do quadril que seguram a camiseta fora da cintura (lado esquerdo)
const QUADRIL_R := 15.0
const CEL := 2.5
## personagem das peças desta rodada (tools/build_roupas.gd --ch=f): as medidas acima são do corpo do masculino (cm,
## espaço da malha); as da feminina ficam em FEM (cós mais baixo, quadril mais largo, busto)
static var CH := "m"
const FEM := {"calca_z": 109.5, "quadril": Vector3(8.6, 0.0, 99.5), "peito_x": 8.2, "peito_z": [110.0, 133.0], "peito_r": 9.2}
## cós mais alto das calças desta rodada (tools/build_roupas.gd; 110 = o de sempre): a camiseta é a mesma por cima de
## qualquer calça dela, então a barra passa por cima da calça até o cós mais alto (cintura alta)
static var COS := 110.0
## lado de cada vértice da calça pelos pesos da pele (+ = Left*, - = Right*), para as correntes das pernas (_perna)
static var LADO := PackedFloat32Array()
## short/bermuda da feminina (a peça desta chamada de rig): a canela não empurra o pano acima do joelho (agachada, a canela
## dobrada pegava a barra de trás e esticava uma tira de pano por ela)
static var CURTA_F := false
static func _calca_z() -> float:
	return float(FEM.calca_z) + (COS - 110.0) if CH == "f" else CALCA_Z
static func _quadril() -> Vector3:
	return FEM.quadril if CH == "f" else QUADRIL

static func _prep(body: MeshInstance3D) -> void:
	sk = OF.skel(body)
	var skin: Skin = body.skin
	var hb := sk.find_bone("Hips")
	for i in skin.get_bind_count():
		if skin.get_bind_bone(i) == hb or String(skin.get_bind_name(i)) == "Hips":
			M = sk.get_bone_global_rest(hb) * skin.get_bind_pose(i)
	var MI := M.affine_inverse()
	J.clear()
	for b in sk.get_bone_count():
		J[sk.get_bone_name(b)] = MI * sk.get_bone_global_rest(b).origin
	var src: Mesh = body.get_meta("malha_orig", body.mesh)
	BV = PackedVector3Array()
	BDOM = PackedStringArray()
	BN = PackedVector3Array()
	GRADE.clear()
	for si in src.get_surface_count():
		var a: Array = src.surface_get_arrays(si)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		BN.append_array(a[Mesh.ARRAY_NORMAL])
		var B = a[Mesh.ARRAY_BONES]
		var W = a[Mesh.ARRAY_WEIGHTS]
		var nb: int = B.size() / V.size()
		for i in V.size():
			var bi := 0
			var bw := -1.0
			for k in nb:
				if float(W[i * nb + k]) > bw:
					bw = W[i * nb + k]
					bi = B[i * nb + k]
			var nm := String(skin.get_bind_name(bi))
			if nm == "":
				nm = sk.get_bone_name(skin.get_bind_bone(bi))
			BV.append(V[i])
			BDOM.append(nm)
	for i in BV.size():
		var c := Vector3i((BV[i] / CEL).floor())
		if not GRADE.has(c):
			GRADE[c] = PackedInt32Array()
		GRADE[c].append(i)

## peso do osso do quadril em cada vértice da pele (mesma ordem de BV)
static func _peso_quadril(body: MeshInstance3D) -> PackedFloat32Array:
	var hw := PackedFloat32Array()
	var src: Mesh = body.get_meta("malha_orig", body.mesh)
	for si in src.get_surface_count():
		var a: Array = src.surface_get_arrays(si)
		var B = a[Mesh.ARRAY_BONES]
		var W = a[Mesh.ARRAY_WEIGHTS]
		var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var nb: int = B.size() / n
		for i in n:
			var h := 0.0
			for k in nb:
				var bi := int(B[i * nb + k])
				var nm := String(body.skin.get_bind_name(bi))
				if nm == "":
					nm = sk.get_bone_name(body.skin.get_bind_bone(bi))
				if nm == "Hips":
					h += float(W[i * nb + k])
			hw.append(h)
	return hw

## peso do quadril da pele mais perto de v (só a do quadril e das coxas; 1 se não tem pele perto)
static func _quadril_perto(v: Vector3, hw: PackedFloat32Array) -> float:
	var c0 := Vector3i((v / CEL).floor())
	var bd := 1e9
	var h := 1.0
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			for dz in range(-2, 3):
				var l = GRADE.get(c0 + Vector3i(dx, dy, dz))
				if l == null:
					continue
				for i in l:
					if BDOM[i] != "Hips" and not BDOM[i].ends_with("UpLeg"):
						continue
					var d := v.distance_squared_to(BV[i])
					if d < bd:
						bd = d
						h = hw[i]
	return h

## folga do pano em v até a pele mais perto (só dos ossos okb), medida pela normal da pele (cm; 6 se não tem pele perto)
static func _folga(v: Vector3, okb: Array) -> float:
	var c0 := Vector3i((v / CEL).floor())
	var bd := 1e9
	var g := 6.0
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			for dz in range(-2, 3):
				var l = GRADE.get(c0 + Vector3i(dx, dy, dz))
				if l == null:
					continue
				for i in l:
					if not okb.has(BDOM[i]):
						continue
					var d := v.distance_squared_to(BV[i])
					if d < bd:
						bd = d
						g = (v - BV[i]).dot(BN[i])
	return g

## raio do "miolo" de um membro: distância da pele até o eixo a-b (percentil pct), só a pele do osso
static func _raio(bone: String, a: Vector3, b: Vector3, pct: float) -> float:
	var ds := []
	var ab := b - a
	for p in _amostra(bone):
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if t < 0.2 or t > 0.8:
			continue
		ds.append((p - (a + ab * t)).length())
	ds.sort()
	return float(ds[int(ds.size() * pct)]) if ds.size() > 0 else 3.0

## raio da pele do osso perto de uma ponta (t de t0 a t1 ao longo de a-b), percentil pct
static func _raio_t(bone: String, a: Vector3, b: Vector3, t0: float, t1: float, pct: float) -> float:
	var ds := []
	var ab := b - a
	for p in _amostra(bone):
		var t := (p - a).dot(ab) / ab.length_squared()
		if t < t0 or t > t1:
			continue
		ds.append((p - (a + ab * t)).length())
	ds.sort()
	return float(ds[int(ds.size() * pct)]) if ds.size() > 0 else 3.0

## cápsulas dos membros que empurram o pano para fora no shader da peça (scripts/pano.gd as põe a cada quadro): a pele
## que vem por dentro (coxa com a calça, braço, antebraço, canela) não atravessa a roupa. Cada uma é um cilindro de a até
## b com o eixo pelo meio do membro; a ponta b é reta (fora dela não empurra) e a ponta a também, menos na coxa da
## camiseta, que tem meia esfera na junta do quadril (a calça em volta do quadril gira um pouco junto com a coxa). Na
## camiseta o raio da coxa muda em volta dela (_raio_lado: medido nas calças, frente/fora/costas/dentro) e mais duas esferas
## presas no quadril (QUADRIL) seguram a barra fora da cintura da calça quando o tronco gira. Cada vértice guarda
## (CUSTOM0/CUSTOM1, um canal por cápsula) a distância dele até a cápsula parado e vale a menor entre ela e o raio: parado
## nada se mexe; quando o membro chega mais perto que isso (a coxa que sobe, o braço que vai para trás, a manga ou a canela
## que balança para dentro), o pano vai junto para fora. Braço e antebraço não empurram a barriga (abaixo da pele escondida,
## 15 cm acima da barra, o pano entraria no corpo e a pele apareceria em volta deles). Devolve [cápsulas, 8 distâncias por
## vértice]
static func _empurra(V: PackedVector3Array, Q: PackedVector3Array, UV: PackedVector2Array, tag: String, barra := 93.0) -> Array:
	# [osso, junta a, junta b, t do começo, t do fim, faixa do raio em a, faixa do raio em b, percentil, camada por cima,
	#  meia esfera em a]
	var segs := []
	for s in ["Left", "Right"]:
		var hip: Vector3 = J[s + "UpLeg"]
		var knee: Vector3 = J[s + "Leg"]
		if tag == "cam":
			# coxa com a calça por baixo da camiseta, do quadril até 70% do osso (o raio vale para o que está longe; perto
			# da coxa cada vértice já guarda a própria distância)
			segs.append([s + "UpLeg", hip, knee, 0.0, 0.7, [0.1, 0.3], [0.5, 0.7], 0.8, CALCA_E + 0.6, true])
			# braço do meio do músculo do ombro para baixo (o ombro fica com a camiseta)
			segs.append([s + "Arm", J[s + "Arm"], J[s + "ForeArm"], 0.3, 1.0, [0.3, 0.5], [0.7, 0.95], 0.85, 0.3, false])
			segs.append([s + "ForeArm", J[s + "ForeArm"], J[s + "Hand"], 0.0, 1.0, [0.05, 0.3], [0.7, 0.95], 0.85, 0.3, false])
		else:
			segs.append([s + "UpLeg", hip, knee, 0.45, 1.0, [0.45, 0.65], [0.75, 0.95], 0.85, 0.3, false])
			segs.append([s + "Leg", knee, J[s + "Foot"], 0.0, 1.08, [0.05, 0.3], [0.75, 1.0], 0.85, 0.3, false])
	if tag == "cam":
		# quadril: uma esfera de cada lado, presa no osso do quadril. O tronco que gira ou dobra na corrida leva a camiseta
		# junto e a cintura da calça fica com o quadril: cada vértice perto não chega mais perto do quadril que parado
		for sx in [1.0, -1.0]:
			var q0 := _quadril()
			var c := Vector3(q0.x * sx, q0.y, q0.z)
			segs.append(["Hips", c, c, 0.0, 0.0, [], [], 0.0, 0.0, false])
	var caps := []
	var lim := PackedFloat32Array()
	lim.resize(V.size() * 8)
	lim.fill(0.0)
	for ci in segs.size():
		var sg: Array = segs[ci]
		if (sg[1] as Vector3) == (sg[2] as Vector3):
			# esfera (ponta a = ponta b): cada vértice guarda a distância parado até o centro
			var cc: Vector3 = sg[1]
			var nn := 0
			for i in V.size():
				var dd := V[i].distance_to(cc)
				lim[i * 8 + ci] = maxf(dd - 0.05, 0.0)
				if dd < QUADRIL_R:
					nn += 1
			var GH := sk.get_bone_global_rest(sk.find_bone(sg[0]))
			var ch := GH.affine_inverse() * (M * cc)
			caps.append({"osso": sg[0], "a": ch, "b": ch, "ra": QUADRIL_R, "rb": QUADRIL_R, "esf": false})
			if OS.has_environment("DZ_PANO_DEBUG"):
				print("    empurra esfera ", sg[0], " em ", cc, ": raio ", QUADRIL_R, ", ", nn, " vértices dentro")
			continue
		var e := _eixo(sg[0], sg[1], sg[2])
		var a0: Vector3 = e[0]
		var b0: Vector3 = e[1]
		var ra := _raio_t(sg[0], a0, b0, sg[5][0], sg[5][1], sg[7]) + float(sg[8])
		var rb := _raio_t(sg[0], a0, b0, sg[6][0], sg[6][1], sg[7]) + float(sg[8])
		var a := a0.lerp(b0, sg[3])
		var b := a0.lerp(b0, sg[4])
		var ab := b - a
		if OS.has_environment("DZ_PANO_DEBUG") and tag == "cam" or OS.has_environment("DZ_PANO_PERFIL"):
			_perfil(sg[0], a0, b0)
		var dmin := 1e9
		var nperto := 0
		var esf: bool = sg[9]
		var braco := String(sg[0]).ends_with("Arm")
		var canela := String(sg[0]).ends_with("Leg") and not String(sg[0]).ends_with("UpLeg")
		# coxa da camiseta: o raio muda em volta da coxa, medido nas calças (atrás o bumbum vai bem mais longe do eixo que
		# na frente); a cápsula fica grande e cada vértice guarda o raio do lado dele
		var tab := []
		var esq := String(sg[0]).begins_with("Left")
		if tag == "cam" and String(sg[0]).ends_with("UpLeg") and CALCA_V.size() > 0:
			tab = _raios_calca(a, b, esq)
			ra = 0.0
			for sec in tab:
				for r in sec:
					ra = maxf(ra, float(r))
			ra += 1.0
			rb = ra
		for i in V.size():
			var t := (V[i] - a).dot(ab) / ab.length_squared()
			var t0 := t
			if esf:
				t = maxf(t, 0.0)
			var d := (V[i] - (a + ab * t)).length()
			lim[i * 8 + ci] = maxf(d - 0.05, 0.0)
			if not tab.is_empty():
				lim[i * 8 + ci] = minf(lim[i * 8 + ci], _raio_lado(tab, a, ab, esq, V[i], t0))
				# feminina: na frente da coxa parado vai negativo e o shader da blusa não empurra esse vértice para trás da
				# coxa (agachada, a barra da frente ia para baixo da coxa e aparecia por trás como uma faixa sob o bumbum)
				var dfr := V[i] - (a + ab * maxf(t0, 0.0))
				if CH == "f" and dfr.length() > 1e-3 and dfr.normalized().dot(ab.cross(Vector3.RIGHT).normalized()) > 0.3:
					lim[i * 8 + ci] = -lim[i * 8 + ci]
			if CURTA_F and canela and Q[i].z > float((OF.REF_J[sg[0]] as Vector3).z) + 3.0:
				lim[i * 8 + ci] = 0.0
			if braco and UV[i].y <= 0.001 and Q[i].z < barra + 15.0:
				lim[i * 8 + ci] = 0.0
			elif t >= 0.0 and t <= 1.0:
				dmin = minf(dmin, d)
				if d < lerpf(ra, rb, t):
					nperto += 1
		var G := sk.get_bone_global_rest(sk.find_bone(sg[0]))
		caps.append({"osso": sg[0], "a": G.affine_inverse() * (M * a), "b": G.affine_inverse() * (M * b), "ra": ra, "rb": rb,
			"esf": esf})
		if OS.has_environment("DZ_PANO_DEBUG"):
			print("    empurra ", sg[0], ": raio ", snappedf(ra, 0.1), " -> ", snappedf(rb, 0.1), ", ", nperto,
				" vértices mais perto que o raio (o mais perto a ", snappedf(dmin, 0.1), " cm)")
	return [caps, lim]

## lados em volta da coxa (ângulo do lado de fora para as costas): frente, fora, costas, dentro
const LADOS := [-90.0, 0.0, 90.0, 180.0]
const FAIXAS := 12          # t de -0,4 a 0,7 (0,1 cada)

## direção em volta da coxa: ângulo (graus) a partir do lado de fora, 90 = costas
static func _angulo(ab: Vector3, esq: bool, dv: Vector3) -> float:
	var ax := ab.normalized()
	var fora := Vector3(1.0 if esq else -1.0, 0.0, 0.0)
	fora = (fora - ax * fora.dot(ax)).normalized()
	var costas := ax.cross(fora).normalized()
	if costas.y < 0.0:
		costas = -costas
	return rad_to_deg(atan2(dv.dot(costas), dv.dot(fora)))

## o mais longe que as calças vão do eixo da coxa (meia esfera acima do quadril), por lado e faixa de t; as calças dos dois
## lados juntas (a de lá espelhada)
static func _raios_calca(a: Vector3, b: Vector3, esq: bool) -> Array:
	var ab := b - a
	var tab := []
	for k in LADOS.size():
		var l := []
		l.resize(FAIXAS)
		l.fill(-1.0)
		tab.append(l)
	for v in CALCA_V:
		var vv := Vector3(absf(v.x) if esq else -absf(v.x), v.y, v.z)
		var t := (vv - a).dot(ab) / ab.length_squared()
		var fi := int(floor(t * 10.0)) + 4
		if fi < 0 or fi >= FAIXAS:
			continue
		var q := a + ab * maxf(t, 0.0)
		var dv := vv - q
		var ang := _angulo(ab, esq, dv)
		var k := 0
		var bd := 999.0
		for j in LADOS.size():
			var da := absf(wrapf(ang - float(LADOS[j]), -180.0, 180.0))
			if da < bd:
				bd = da
				k = j
		tab[k][fi] = maxf(tab[k][fi], dv.length())
	# faixa sem calça: a vizinha mais perto
	for k in LADOS.size():
		for fi in FAIXAS:
			if tab[k][fi] >= 0.0:
				continue
			for dd in range(1, FAIXAS):
				var achou := -1.0
				for f2 in [fi - dd, fi + dd]:
					if f2 >= 0 and f2 < FAIXAS and tab[k][f2] >= 0.0:
						achou = maxf(achou, tab[k][f2])
				if achou >= 0.0:
					tab[k][fi] = achou
					break
	if OS.has_environment("DZ_PANO_DEBUG"):
		for k in LADOS.size():
			var txt := "      calça em volta da coxa (%d graus):" % int(LADOS[k])
			for fi in FAIXAS:
				txt += " %.1f" % float(tab[k][fi])
			print(txt)
	return tab

## raio que o vértice guarda na coxa da camiseta: o da calça do lado dele mais folga (0,6 cm atrás, 0,8 nos outros
## lados). Na frente, fora e dentro vale o da coxa mesmo, de 25% para baixo (a calça da barriga e da virilha não gira com a coxa: na coxa que sobe, sentado, a camiseta
## da barriga encosta na coxa e não fica longe dela); dentro vale o da frente (o fundo da calça liga as duas coxas e não é
## coxa: no meio, entre as duas, uma empurraria contra a outra); atrás vale o da própria faixa (o bumbum gira com a coxa)
static func _raio_lado(tab: Array, a: Vector3, ab: Vector3, esq: bool, v: Vector3, t: float) -> float:
	var dv := v - (a + ab * maxf(t, 0.0))
	var ang := _angulo(ab, esq, dv)
	var vals := []
	for k in LADOS.size():
		var tk := t if k == 2 else maxf(t, 0.25)
		var kk := 0 if k == 3 else k
		# na frente e dos lados a coxa que sobe chega por baixo com o pedaço de mais para o joelho: o maior até 30% adiante
		var m := 0.0
		for dt in ([0.0] if k == 2 else [0.0, 0.1, 0.2, 0.3]):
			var x := clampf((tk + dt) * 10.0 + 4.0 - 0.5, 0.0, FAIXAS - 1.0)
			var f0 := int(floor(x))
			var f1 := mini(f0 + 1, FAIXAS - 1)
			m = maxf(m, lerpf(float(tab[kk][f0]), float(tab[kk][f1]), x - f0) + (0.6 if k == 2 else 0.8))
		vals.append(m)
	# entre os dois lados vizinhos, pelo ângulo; de costas até perto de dentro vale o de costas (o bumbum vai até o rego)
	var aw := wrapf(ang + 90.0, 0.0, 360.0)        # 0 = frente, 90 = fora, 180 = costas, 270 = dentro
	if aw >= 180.0 and aw <= 255.0:
		return float(vals[2])
	if aw > 255.0 and aw < 285.0:
		return lerpf(float(vals[2]), float(vals[3]), (aw - 255.0) / 30.0)
	var k0 := int(floor(aw / 90.0)) % 4
	var k1 := (k0 + 1) % 4
	var f := (aw - k0 * 90.0) / 90.0
	return lerpf(float(vals[k0]), float(vals[k1]), f)

## raio da pele em volta do eixo, faixa por faixa do osso (percentis 50, 85, 95 e o maior)
static func _perfil(bone: String, a: Vector3, b: Vector3) -> void:
	var ab := b - a
	var fx := []
	for k in 10:
		fx.append([])
	for p in _amostra(bone):
		var t := (p - a).dot(ab) / ab.length_squared()
		var k := int(floor(t * 10.0))
		if k < 0 or k > 9:
			continue
		fx[k].append((p - (a + ab * t)).length())
	var txt := "      perfil " + bone + ":"
	for k in 10:
		var l: Array = fx[k]
		l.sort()
		if l.is_empty():
			txt += " [-]"
			continue
		txt += " [%.1f %.1f %.1f %.1f]" % [l[int(l.size() * 0.5)], l[int(l.size() * 0.85)], l[int(l.size() * 0.95)], l[-1]]
	print(txt)

## pele de um membro para medir eixo e raio: a do osso e a do mesmo osso do outro lado espelhada (x com o sinal trocado). A
## malha do corpo não é igual dos dois lados (mais vértices de um lado, em outro lugar): medindo os dois juntos o membro sai
## igual dos dois lados
static func _amostra(bone: String) -> PackedVector3Array:
	var outro := ""
	if bone.begins_with("Left"):
		outro = "Right" + bone.substr(4)
	elif bone.begins_with("Right"):
		outro = "Left" + bone.substr(5)
	var out := PackedVector3Array()
	for i in BV.size():
		if BDOM[i] == bone:
			out.append(BV[i])
		elif BDOM[i] == outro:
			out.append(Vector3(-BV[i].x, BV[i].y, BV[i].z))
	return out

## eixo do membro pelo meio da pele (o osso não passa no meio): centros dos círculos que melhor passam pela pele em 15-40% e
## 60-85% do osso (a média dos pontos puxaria para o lado onde a malha tem mais vértices), com a e b no mesmo t do osso
static func _eixo(bone: String, a: Vector3, b: Vector3) -> Array:
	var ab := b - a
	var l2 := ab.length_squared()
	var u := ab.normalized().cross(Vector3(0, 1, 0) if absf(ab.normalized().y) < 0.9 else Vector3(1, 0, 0)).normalized()
	var w := ab.normalized().cross(u).normalized()
	var fx := [[], []]
	for p in _amostra(bone):
		var t := (p - a).dot(ab) / l2
		if t >= 0.15 and t <= 0.4:
			fx[0].append(p)
		elif t >= 0.6 and t <= 0.85:
			fx[1].append(p)
	if fx[0].size() < 10 or fx[1].size() < 10:
		return [a, b]
	var cs := []
	var ts := []
	for k in 2:
		var tm := 0.0
		var cm := Vector3.ZERO
		for p: Vector3 in fx[k]:
			tm += (p - a).dot(ab) / l2
			cm += p
		tm /= fx[k].size()
		cm /= fx[k].size()
		# círculo que melhor passa pelos pontos no plano do corte (x² + y² + Dx + Ey + F = 0, mínimos quadrados)
		var o := a + ab * tm
		var S := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
		var R := [0.0, 0.0, 0.0]
		for p: Vector3 in fx[k]:
			var x := (p - o).dot(u)
			var y := (p - o).dot(w)
			var row := [x, y, 1.0]
			var z := -(x * x + y * y)
			for r in 3:
				R[r] += row[r] * z
				for c in 3:
					S[r][c] += row[r] * row[c]
		var sol := _resolve3(S, R)
		var c := cm
		if sol.size() == 3:
			var cc := o + u * (-0.5 * float(sol[0])) + w * (-0.5 * float(sol[1]))
			# só se o círculo for razoável (pele de um lado só pode dar um círculo enorme)
			if cc.distance_to(cm) < 4.0:
				c = cc
		cs.append(c)
		ts.append(tm)
	var d: Vector3 = (cs[1] - cs[0]) / (float(ts[1]) - float(ts[0]))
	return [cs[0] - d * float(ts[0]), cs[0] + d * (1.0 - float(ts[0]))]

## sistema 3x3 (eliminação de Gauss); vazio se não tem solução
static func _resolve3(S: Array, R: Array) -> Array:
	var A := []
	for r in 3:
		A.append([float(S[r][0]), float(S[r][1]), float(S[r][2]), float(R[r])])
	for c in 3:
		var piv := c
		for r in range(c + 1, 3):
			if absf(A[r][c]) > absf(A[piv][c]):
				piv = r
		if absf(A[piv][c]) < 1e-9:
			return []
		var tmp = A[c]
		A[c] = A[piv]
		A[piv] = tmp
		for r in 3:
			if r == c:
				continue
			var f: float = A[r][c] / A[c][c]
			for k in range(c, 4):
				A[r][k] -= f * A[c][k]
	return [A[0][3] / A[0][0], A[1][3] / A[1][1], A[2][3] / A[2][2]]

static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return (p - (a + ab * t)).length()

## colisor preso num osso do corpo: posição e giro no espaço do osso (repouso)
static func _capsula(nome: String, bone: String, a: Vector3, b: Vector3, r: float) -> Dictionary:
	var G := sk.get_bone_global_rest(sk.find_bone(bone))
	var c := M * ((a + b) * 0.5)
	var d: Vector3 = (G.basis.inverse() * (M.basis * (b - a))).normalized()
	return {"nome": nome, "tipo": "capsula", "osso": bone, "pos": G.affine_inverse() * c, "rot": Quaternion(Vector3.UP, d),
		"raio": r, "altura": (b - a).length() + 2.0 * r, "a": a, "b": b}

static func _plano(nome: String, bone: String, p: Vector3, n: Vector3) -> Dictionary:
	var G := sk.get_bone_global_rest(sk.find_bone(bone))
	var d: Vector3 = (G.basis.inverse() * (M.basis * n)).normalized()
	return {"nome": nome, "tipo": "plano", "osso": bone, "pos": G.affine_inverse() * (M * p), "rot": Quaternion(Vector3.UP, d),
		"p": p, "n": n}

## esfera presa num osso do corpo; dentro: prende a ponta do osso de pano dentro dela (o pano não se afasta demais)
static func _esfera(nome: String, bone: String, p: Vector3, r: float, dentro: bool) -> Dictionary:
	var G := sk.get_bone_global_rest(sk.find_bone(bone))
	return {"nome": nome, "tipo": "esfera", "osso": bone, "pos": G.affine_inverse() * (M * p), "rot": Quaternion(),
		"raio": r, "dentro": dentro, "p": p}

## repouso do osso de pano (espaço do esqueleto): y aponta para a próxima junta
static func _xf(p: Vector3, dir: Vector3, out: Vector3) -> Transform3D:
	var y: Vector3 = (M.basis * dir).normalized()
	var o: Vector3 = (M.basis * out).normalized()
	var x := y.cross(o)
	if x.length() < 0.1:
		x = y.cross(Vector3(0, 0, 1) if absf(y.z) < 0.9 else Vector3(1, 0, 0))
	x = x.normalized()
	return Transform3D(Basis(x, y, x.cross(y).normalized()), M * p)

static func _wrap(a: float) -> float:
	return wrapf(a, -PI, PI)

## vértice da peça mais perto do ângulo alvo numa faixa (sel = índices candidatos, ang = ângulo de cada um)
static func _melhor(sel: Array, ang: Dictionary, alvo: float) -> int:
	var best := -1
	var bd := 1e9
	for i in sel:
		var d := absf(_wrap(float(ang[i]) - alvo))
		if d < bd:
			bd = d
			best = i
	return best

static func _add(d: Dictionary, k: String, w: float) -> void:
	if w > 0.0:
		d[k] = float(d.get(k, 0.0)) + w

static func rig(m: ArrayMesh, key: String, body: MeshInstance3D) -> ArrayMesh:
	_prep(body)
	var parts := key.split("_")
	var a: Array = m.surface_get_arrays(0)
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var UV: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var UV2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var B = a[Mesh.ARRAY_BONES]
	var W = a[Mesh.ARRAY_WEIGHTS]
	var nv := V.size()
	var nb: int = B.size() / nv
	var Q := PackedVector3Array()
	Q.resize(nv)
	for i in nv:
		Q[i] = Vector3(UV2[i].x, UV[i].x, UV2[i].y)
	var ossos := []            # [nome, pai, G]
	var cad := []              # correntes
	var col := {}              # colisores pelo nome
	var cw := []               # por vértice: [c, {osso: peso}]
	cw.resize(nv)
	for i in nv:
		cw[i] = [0.0, {}]
	var tag := ""
	var barra: float = OF.HEM
	CURTA_F = false
	# o corte pelo nome da peça (OF.corte_cam/corte_cal: a mesma gramática do jogo)
	if parts[0] == "camiseta":
		tag = "cam"
		var cc: Dictionary = OF.corte_cam(key.substr(9))
		var slv := float(cc.slv)
		barra = float(cc.barra)
		_torso(V, N, UV, Q, ossos, cad, col, cw, cc)
		# ponta da manga curta (sem manga não tem; a comprida fica no corpo)
		if slv > 0.0 and slv < 30.0:
			for sg in [1.0, -1.0]:
				_manga(V, N, UV, Q, sg, slv, ossos, cad, col, cw)
	else:
		tag = "cal"
		var cc: Dictionary = OF.corte_cal(key.substr(6))
		var cuff := float(cc.cuff)
		var solta := float(cc.solta)
		var dentro := bool(cc.dentro)
		CURTA_F = CH == "f" and cuff > OF.CURTA
		if CURTA_F and cuff > 71.0:
			# short bem curto da feminina (barra acima de 71): o pano perto da barra cai de mais alto (da virilha) e trazia de
			# lá o peso do quadril (até 0,35; a pele embaixo dele tem 0,1). Agachada, a coxa atravessava a barra da frente. Até
			# 4 cm acima da barra o peso do quadril não passa o da pele mais perto (some aos poucos até 10 cm) e a sobra vai
			# para a coxa do lado
			var hw := _peso_quadril(body)
			for i in nv:
				var f := smoothstep(cuff + 10.0, cuff + 4.0, Q[i].z)
				if f <= 0.0:
					continue
				var kh := -1
				var ku := -1
				var sl := 0.0
				for k in nb:
					var w := float(W[i * nb + k])
					if w <= 0.0:
						continue
					var bi := int(B[i * nb + k])
					var nm := String(body.skin.get_bind_name(bi))
					if nm == "":
						nm = sk.get_bone_name(body.skin.get_bind_bone(bi))
					if nm == "Hips":
						kh = k
					elif nm.ends_with("UpLeg") and (ku < 0 or w > float(W[i * nb + ku])):
						ku = k
					sl += w if nm.begins_with("Left") else (-w if nm.begins_with("Right") else 0.0)
				# no gancho (pesos das duas pernas) fica como está
				if kh < 0 or ku < 0 or absf(sl) < 0.5:
					continue
				var sobra := (float(W[i * nb + kh]) - _quadril_perto(V[i], hw)) * f
				if sobra > 0.0:
					W[i * nb + kh] = float(W[i * nb + kh]) - sobra
					W[i * nb + ku] = float(W[i * nb + ku]) + sobra
		# lado pelos pesos da pele: o pano largo (boca de sino, pantalona) passa do meio das pernas (x < 0 na esquerda) e
		# pelo x ia para as correntes da outra perna (faixa esticada entre as pernas correndo)
		LADO.resize(nv)
		for i in nv:
			var sl := 0.0
			for k in nb:
				var w := float(W[i * nb + k])
				if w <= 0.0:
					continue
				var bi := int(B[i * nb + k])
				var nm := String(body.skin.get_bind_name(bi))
				if nm == "":
					nm = sk.get_bone_name(body.skin.get_bind_bone(bi))
				sl += w if nm.begins_with("Left") else (-w if nm.begins_with("Right") else 0.0)
			LADO[i] = sl
		# legging/skinny: rente à perna, sem pano solto (só as cápsulas que empurram)
		if String(cc.tipo) != "j":
			for sg in [1.0, -1.0]:
				_perna(V, N, Q, sg, cuff, solta, dentro, ossos, cad, col, cw)
	var sets := _por_osso(cad, col, cw, V, N)
	_validar(sets, col)
	# nomes com a peça (camiseta e calça não dividem ossos)
	var ren := {}
	for o in ossos:
		ren[o[0]] = "DZC_%s_%s" % [tag, o[0]]
	for o in ossos:
		o[0] = ren[o[0]]
		if ren.has(o[1]):
			o[1] = ren[o[1]]
	for c in sets:
		var l := []
		for b in c.ossos:
			l.append(ren[b])
		c.ossos = l
	# skin da peça: as do corpo (mesma ordem) + as de pano
	var bskin: Skin = body.skin
	var skin := Skin.new()
	for i in bskin.get_bind_count():
		if String(bskin.get_bind_name(i)) != "":
			skin.add_named_bind(bskin.get_bind_name(i), bskin.get_bind_pose(i))
		else:
			skin.add_bind(bskin.get_bind_bone(i), bskin.get_bind_pose(i))
	var idx := {}
	for o in ossos:
		idx[o[0]] = skin.get_bind_count()
		skin.add_named_bind(o[0], (o[2] as Transform3D).affine_inverse() * M)
	# pesos: pele (2 maiores) * (1 - c) + pano * c, no máximo 4
	var B2 := PackedInt32Array()
	var W2 := PackedFloat32Array()
	B2.resize(nv * 4)
	W2.resize(nv * 4)
	var npano := 0
	for i in nv:
		var c: float = cw[i][0]
		var pw: Dictionary = cw[i][1]
		var lst := []
		if c < 0.999:
			var bw := []
			for k in nb:
				if float(W[i * nb + k]) > 0.0:
					bw.append([float(W[i * nb + k]), int(B[i * nb + k])])
			bw.sort_custom(func(x, y): return x[0] > y[0])
			var keep := 2 if c > 0.001 else 4
			var s := 0.0
			for k in mini(keep, bw.size()):
				s += float(bw[k][0])
			for k in mini(keep, bw.size()):
				lst.append([float(bw[k][0]) / s * (1.0 - c), int(bw[k][1])])
		if c > 0.001:
			npano += 1
			var s2 := 0.0
			for bn in pw:
				s2 += float(pw[bn])
			for bn in pw:
				if float(pw[bn]) > 0.0:
					lst.append([float(pw[bn]) / s2 * c, int(idx[ren[bn]])])
		lst.sort_custom(func(x, y): return x[0] > y[0])
		var tot := 0.0
		for k in mini(4, lst.size()):
			tot += float(lst[k][0])
		for k in 4:
			if k < lst.size():
				B2[i * 4 + k] = lst[k][1]
				W2[i * 4 + k] = float(lst[k][0]) / tot
			else:
				B2[i * 4 + k] = 0
				W2[i * 4 + k] = 0.0
	a[Mesh.ARRAY_BONES] = B2
	a[Mesh.ARRAY_WEIGHTS] = W2
	# distância de descanso até cada cápsula que empurra (4 em CUSTOM0, 4 em CUSTOM1)
	var emp := _empurra(V, Q, UV, tag, barra)
	var lim: PackedFloat32Array = emp[1]
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	c0.resize(nv * 4)
	c1.resize(nv * 4)
	for i in nv:
		for k in 4:
			c0[i * 4 + k] = lim[i * 8 + k]
			c1[i * 4 + k] = lim[i * 8 + 4 + k]
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
	for mk in m.get_meta_list():
		out.set_meta(mk, m.get_meta(mk))
	var cl := []
	for nm in col:
		var d: Dictionary = col[nm].duplicate()
		d.erase("a"); d.erase("b"); d.erase("p"); d.erase("n")
		cl.append(d)
	var cd := []
	for c in sets:
		cd.append({"ossos": c.ossos, "raio": c.raio, "rigidez": c.rigidez, "arrasto": c.arrasto, "fim": c.fim, "col": c.col})
	out.set_meta("pano", {"ossos": ossos, "cadeias": cd, "colisores": cl, "empurra": emp[0]})
	out.set_meta("pano_skin", skin)
	print("  pano %s: %d ossos, %d correntes, %d colisores, %d vértices soltos de %d" % [key, ossos.size(), sets.size(), col.size(), npano, nv])
	return out

## uma corrente (setting) por osso de pano, cada uma com o plano por dentro da ponta do osso e os colisores da corrente.
## O osso gira na raiz: cada ponto do pano dele anda para dentro na proporção da distância até a raiz (e do quanto ele
## segue o osso). O giro máximo é o que leva o primeiro ponto do pano até a pele; a ponta anda esse tanto e para no plano.
static func _por_osso(cad: Array, col: Dictionary, cw: Array, V: PackedVector3Array, N: PackedVector3Array) -> Array:
	var por := {}              # osso -> [[vértice, quanto segue o osso]]
	for i in cw.size():
		var c: float = cw[i][0]
		if c <= 0.0:
			continue
		var pw: Dictionary = cw[i][1]
		var s := 0.0
		for b in pw:
			s += float(pw[b])
		for b in pw:
			if not por.has(b):
				por[b] = []
			por[b].append([i, c * float(pw[b]) / s])
	var dbg := OS.has_environment("DZ_PANO_DEBUG")
	var out := []
	for ch in cad:
		var ob: Array = ch.ossos
		var jt: Array = ch.juntas
		for j in ob.size():
			var R: Vector3 = jt[j]
			var T: Vector3 = jt[j + 1]
			var u := (T - R).normalized()
			var L := (T - R).length()
			var vs: Array = por.get(ob[j], [])
			var nsum := Vector3.ZERO
			for e in vs:
				nsum += N[e[0]] * maxf(0.1, (V[e[0]] - R).dot(u)) * float(e[1])
			var n := (nsum - u * nsum.dot(u)).normalized()
			var amax := 1e9
			var pior := Vector3.ZERO
			for e in vs:
				var f: float = e[1]
				if f < 0.03:
					continue
				var v: Vector3 = V[e[0]]
				var lv := maxf(1.0, (v - R).dot(u))
				var g := _folga(v, ch.okb)
				if ch.calca and v.z < _calca_z():
					g -= CALCA_E
				g = maxf(0.05, g)
				var al := g / (f * lv * maxf(0.3, n.dot(N[e[0]])))
				if al < amax:
					amax = al
					pior = v
			var anda := clampf(amax * L, 0.15, 4.0)
			var pn := "P_" + String(ob[j])
			col[pn] = _plano(pn, String(ch.base[j]), T - n * (anda + float(ch.raio)), n)
			if dbg:
				print("    ", pn, ": a ponta anda ", snappedf(anda, 0.01), " cm (", vs.size(), " pontos; limita em ", pior.snapped(Vector3.ONE * 0.1), ")")
			# primeiro: a ponta não sai mais que "solto" cm de onde ficaria sem física, presa no osso do corpo de onde a
			# corrente pendura (a manga que abre não mostra a pele escondida). Os outros vêm depois e valem sobre ela:
			# a coxa que sobe levanta a barra mesmo além disso
			var ln := "L_" + String(ob[j])
			var solto: float = ch.solto[mini(j, (ch.solto as Array).size() - 1)]
			col[ln] = _esfera(ln, String(ch.pai), T, solto + float(ch.raio), true)
			var cols := [ln, pn]
			cols.append_array(ch.col)
			var ultimo := j == ob.size() - 1
			out.append({"ossos": [ob[j]] if ultimo else [ob[j], ob[j + 1]], "raio": ch.raio, "rigidez": ch.rigidez,
				"arrasto": ch.arrasto, "fim": ch.fim if ultimo else 0.0, "col": cols, "pontas": [T]})
	return out

## ---------------------------------------------------------------- camiseta: barra
## fileiras de juntas da barra (z): 22 e 10,5 cm acima dela e 1 cm abaixo (barra 93 = TORSO_Z). No busto (acima de 128)
## não entra junta: o pano ali fica com o corpo. Cropped com uma fileira só não leva ossos de pano (a barra fica no corpo)
static func _torso_z(barra: float) -> Array:
	var z := []
	for d in [22.0, 10.5, -1.0]:
		if barra + d <= 128.0 or d < 0.0:
			z.append(barra + d)
	return z

## cc: corte da camiseta (OF.corte_cam: barra e ajuste; vazio = a de sempre)
static func _torso(V: PackedVector3Array, N: PackedVector3Array, UV: PackedVector2Array, Q: PackedVector3Array, ossos: Array,
		cad: Array, col: Dictionary, cw: Array, cc: Dictionary = {}) -> void:
	var nv := V.size()
	var Z := _torso_z(float(cc.get("barra", OF.HEM)))
	if Z.size() < 2:
		return
	var nz := Z.size()
	var aj := String(cc.get("ajuste", ""))
	# a corrente pendura no osso da altura da primeira fileira (a de sempre, 115, no Spine; cropped e barra alta no Spine1)
	var pai := "Spine" if float(Z[0]) < 117.0 else "Spine1"
	# centro de cada fatia do tronco (z de 2 em 2 cm)
	var zmax := maxi(124, int(Z[0]) + 6)
	var cen := {}
	for zi in range(80, zmax, 2):
		var mn := Vector2(1e9, 1e9)
		var mx := Vector2(-1e9, -1e9)
		for i in nv:
			if UV[i].y > 0.001 or absf(Q[i].z - float(zi)) > 1.0 or absf(Q[i].x) > 22.0:
				continue
			mn = Vector2(minf(mn.x, Q[i].x), minf(mn.y, Q[i].y))
			mx = Vector2(maxf(mx.x, Q[i].x), maxf(mx.y, Q[i].y))
		if mx.x > mn.x:
			cen[zi] = (mn + mx) * 0.5
	var center := func(z: float) -> Vector2:
		var zi := clampi(int(round(z / 2.0)) * 2, 80, zmax - 2)
		while not cen.has(zi) and zi > 80:
			zi -= 2
		return cen.get(zi, Vector2.ZERO)
	var ang := {}
	for i in nv:
		if UV[i].y > 0.001:
			continue
		var c: Vector2 = center.call(Q[i].z)
		ang[i] = atan2(Q[i].x - c.x, -(Q[i].y - c.y))
	# colisores das coxas (com a calça por cima: a coxa que sobe empurra a barra) e dos antebraços. A coxa é a mais grossa
	# que não encosta em nenhuma ponta do pano parado
	for s in [["L", 1.0], ["R", -1.0]]:
		var pre: String = "Left" if s[0] == "L" else "Right"
		var hip: Vector3 = J[pre + "UpLeg"]
		var knee: Vector3 = J[pre + "Leg"]
		col["coxa_" + s[0]] = {"pre": pre, "a": hip.lerp(knee, 0.15), "b": knee,
			"r": _raio(pre + "UpLeg", hip, knee, 0.75) + CALCA_E}
		var el: Vector3 = J[pre + "ForeArm"]
		var wr: Vector3 = J[pre + "Hand"]
		col["antebraco_" + s[0]] = _capsula("antebraco_" + s[0], pre + "ForeArm", el, wr, _raio(pre + "ForeArm", el, wr, 0.4))
	var L: float = Z[0] - Z[1]
	var feitas := {}           # correntes que existem (fileira sem pano: a corrente não sai)
	# justa: balança menos (mais dura e a ponta sai menos de onde fica parada); oversized: mais solta
	var rig := 150.0
	var fs := 1.0
	if aj == "j":
		rig = 300.0
		fs = 0.6
	elif aj == "x":
		rig = 115.0
		fs = 1.25
	for k in TORSO_N:
		var alvo := TAU * float(k) / float(TORSO_N)
		alvo = _wrap(alvo)
		var js := []
		var jn := []
		for z in Z:
			var sel := []
			for i in ang:
				if absf(Q[i].z - float(z)) < 1.2:
					sel.append(i)
			var b := _melhor(sel, ang, alvo)
			if b < 0:
				break
			js.append(V[b] - N[b] * 0.15)
			jn.append(N[b])
		if js.size() < nz:
			push_warning("pano: sem pano na fileira da barra (corrente %d)" % k)
			continue
		var names := []
		for j in js.size():
			var nm := "T%02d_%d" % [k, j]
			var dir: Vector3 = (js[j + 1] - js[j]) if j + 1 < js.size() else (js[j] - js[j - 1])
			ossos.append([nm, pai if j == 0 else names[j - 1], _xf(js[j], dir, jn[j])])
			names.append(nm)
		var dl: Vector3 = (js[nz - 1] - js[nz - 2]).normalized()
		var juntas := js.duplicate()
		juntas.append(js[nz - 1] + dl * TORSO_FIM)
		# o plano de cada osso fica preso no osso do corpo da altura da ponta dele (medidas de referência; a barra de
		# sempre: no quadril)
		var base := []
		var solto := []
		for j in nz:
			var zp: float = float(Z[j + 1]) if j + 1 < nz else float(Z[nz - 1]) - TORSO_FIM
			base.append("Hips" if zp < 108.0 else ("Spine" if zp < 117.0 else "Spine1"))
			solto.append([1.5, 3.0, 4.5][j] * fs)
		cad.append({"ossos": names, "juntas": juntas, "base": base,
			"pai": pai, "solto": solto,
			"okb": ["Hips", "Spine", "Spine1", "Spine2", "LeftUpLeg", "RightUpLeg"], "calca": true,
			"raio": R_TORSO, "rigidez": rig, "arrasto": 0.32, "fim": TORSO_FIM,
			"col": ["coxa_L", "coxa_R", "antebraco_L", "antebraco_R"]})
		feitas[k] = true
	for s in ["L", "R"]:
		var cx: Dictionary = col["coxa_" + s]
		var r: float = cx.r
		var rmax := 1e9
		for ch in cad:
			for p in (ch.juntas as Array).slice(1):
				rmax = minf(rmax, _seg_dist(p, cx.a, cx.b) - (R_TORSO + 0.2))
		if OS.has_environment("DZ_PANO_DEBUG"):
			print("    coxa_", s, ": raio da coxa com calça ", snappedf(r, 0.01), ", sem encostar no pano ", snappedf(rmax, 0.01))
		col["coxa_" + s] = _capsula("coxa_" + s, cx.pre + "UpLeg", cx.a, cx.b, minf(r, rmax))
	# pesos
	for i in ang:
		var s := (float(Z[0]) - Q[i].z) / L
		if s < -0.15:
			continue
		var c := smoothstep(-0.15, 0.45, s)
		var u := clampf(s - 0.5, 0.0, float(nz - 1))
		var lo := mini(int(u), nz - 1)
		var f := u - float(lo) if lo < nz - 1 else 0.0
		var fa: float = fposmod(float(ang[i]), TAU) / TAU * float(TORSO_N)
		var ka := int(fa) % TORSO_N
		var kb := (ka + 1) % TORSO_N
		var t := fa - floorf(fa)
		var pw := {}
		var ta := (1.0 - t) if feitas.has(ka) else 0.0
		var tb := t if feitas.has(kb) else 0.0
		_add(pw, "T%02d_%d" % [ka, lo], ta * (1.0 - f))
		_add(pw, "T%02d_%d" % [kb, lo], tb * (1.0 - f))
		if f > 0.0:
			_add(pw, "T%02d_%d" % [ka, lo + 1], ta * f)
			_add(pw, "T%02d_%d" % [kb, lo + 1], tb * f)
		if not pw.is_empty():
			cw[i] = [c, pw]

## ---------------------------------------------------------------- camiseta: ponta da manga curta
static func _manga(V: PackedVector3Array, N: PackedVector3Array, UV: PackedVector2Array, Q: PackedVector3Array, sg: float,
		slv: float, ossos: Array, cad: Array, col: Dictionary, cw: Array) -> void:
	var nv := V.size()
	var S := Vector3(19.0 * sg, 1.0, 141.0)
	var D := Vector3(21.0 * sg, -1.0, -20.0).normalized()
	var e1 := Vector3(0, -1, 0)
	e1 = (e1 - D * e1.dot(D)).normalized()
	var e2 := D.cross(e1) * sg
	var lado := "L" if sg > 0.0 else "R"
	var pre := "Left" if sg > 0.0 else "Right"
	var t0 := 0.35 * slv
	var t1 := slv + 1.5
	var ang := {}
	var tt := {}
	for i in nv:
		if UV[i].y <= 0.001 or signf(Q[i].x) != sg:
			continue
		var d := Q[i] - S
		tt[i] = d.dot(D)
		ang[i] = atan2(d.dot(e2), d.dot(e1))
	# lados do peito (a manga não entra no tronco com o braço abaixado)
	for s2 in [["L", 1.0], ["R", -1.0]]:
		if col.has("peito_" + s2[0]):
			continue
		var x: float = (float(FEM.peito_x) if CH == "f" else 7.5) * float(s2[1])
		var sp: Vector3 = J["Spine1"]
		var pz: Array = FEM.peito_z if CH == "f" else [108.0, 136.0]
		col["peito_" + s2[0]] = _capsula("peito_" + s2[0], "Spine1", Vector3(x, sp.y, float(pz[0])), Vector3(x, sp.y, float(pz[1])),
			float(FEM.peito_r) if CH == "f" else 8.5)
	var feitas := {}
	for k in MANGA_N:
		var alvo := _wrap(TAU * float(k) / float(MANGA_N))
		var s0 := []
		var s1 := []
		for i in ang:
			if absf(float(tt[i]) - t0) < 1.0:
				s0.append(i)
			if absf(float(tt[i]) - (slv - 0.6)) < 1.0:
				s1.append(i)
		var b0 := _melhor(s0, ang, alvo)
		var b1 := _melhor(s1, ang, alvo)
		if b0 < 0 or b1 < 0 or b0 == b1:
			push_warning("pano: manga sem pano para a corrente %s%d" % [lado, k])
			continue
		feitas[k] = true
		var j0 := V[b0] - N[b0] * 0.15
		var j1 := V[b1] - N[b1] * 0.15
		var nm := "%s%d_0" % [lado, k]
		ossos.append([nm, pre + "Arm", _xf(j0, j1 - j0, N[b0])])
		var fim := (j1 - j0).length() + 1.5
		cad.append({"ossos": [nm], "juntas": [j0, j0 + (j1 - j0).normalized() * fim], "base": [pre + "Arm"],
			"pai": pre + "Arm", "solto": [1.6],
			"okb": [pre + "Arm"], "calca": false, "raio": R_MANGA, "rigidez": 450.0, "arrasto": 0.4, "fim": fim,
			"col": ["peito_L", "peito_R"]})
	for i in ang:
		var s := (float(tt[i]) - t0) / (t1 - t0)
		if s < -0.1:
			continue
		var c := smoothstep(-0.1, 0.35, s)
		var fa: float = fposmod(float(ang[i]), TAU) / TAU * float(MANGA_N)
		var ka := int(fa) % MANGA_N
		var kb := (ka + 1) % MANGA_N
		var t := fa - floorf(fa)
		var pw := {}
		_add(pw, "%s%d_0" % [lado, ka], (1.0 - t) if feitas.has(ka) else 0.0)
		_add(pw, "%s%d_0" % [lado, kb], t if feitas.has(kb) else 0.0)
		if not pw.is_empty():
			cw[i] = [c, pw]

## ---------------------------------------------------------------- calça: canela (comprida) ou barra (bermuda)
static func _perna(V: PackedVector3Array, N: PackedVector3Array, Q: PackedVector3Array, sg: float, cuff: float, solta: float,
		dentro: bool, ossos: Array, cad: Array, col: Dictionary, cw: Array) -> void:
	var nv := V.size()
	var lado := "L" if sg > 0.0 else "R"
	var pre := "Left" if sg > 0.0 else "Right"
	var curta := cuff > OF.CURTA        # short/bermuda (a capri segue a calça comprida)
	var RJ: Dictionary = OF.REF_J
	var top: Vector3 = (RJ[pre + "UpLeg"] if curta else RJ[pre + "Leg"])
	var bot: Vector3 = (RJ[pre + "Leg"] if curta else RJ[pre + "Foot"])
	var D := (bot - top).normalized()
	var e1 := Vector3(0, -1, 0)
	e1 = (e1 - D * e1.dot(D)).normalized()
	var e2 := D.cross(e1) * sg
	# fileiras de juntas: só as que ficam acima da barra (capri: uma só; short bem curto, acima de 69: nenhuma, a barra
	# fica com a coxa e só as cápsulas empurram)
	var Z: Array = []
	for z in ([72.0] if curta else ([48.0, 35.0] if dentro else [48.0, 30.0])):
		if z > cuff + 3.0:
			Z.append(z)
	if Z.is_empty():
		return
	var zfim := 25.0 if dentro else cuff - 1.5
	var ang := {}
	for i in nv:
		# feminina: o lado sai dos pesos da pele (a perna de cada vértice); no gancho (pesos divididos) e no masculino
		# (malhas prontas como sempre), do x
		var lx := LADO[i] if CH == "f" and i < LADO.size() and absf(LADO[i]) > 0.5 else Q[i].x
		if signf(lx) != sg or Q[i].z > float(Z[0]) + 6.0:
			continue
		var d := Q[i] - top
		ang[i] = atan2(d.dot(e2), d.dot(e1))
	# a canela (ou a coxa) da outra perna
	for s2 in [["L", "Left"], ["R", "Right"]]:
		var nmc: String = ("coxaP_" if curta else "canela_") + s2[0]
		if col.has(nmc):
			continue
		var p0: Vector3 = J[s2[1] + ("UpLeg" if curta else "Leg")]
		var p1: Vector3 = J[s2[1] + ("Leg" if curta else "Foot")]
		var r := _raio(s2[1] + ("UpLeg" if curta else "Leg"), p0, p1, 0.45)
		col[nmc] = _capsula(nmc, s2[1] + ("UpLeg" if curta else "Leg"), p0.lerp(p1, 0.3 if curta else 0.05), p1, r)
	var other: String = ("coxaP_" if curta else "canela_") + ("R" if lado == "L" else "L")
	var lb := pre + ("UpLeg" if curta else "Leg")
	var rig := 700.0 if curta else (2000.0 if solta < 0.5 else 1200.0)
	var feitas := {}
	for k in PERNA_N:
		var alvo := _wrap(TAU * float(k) / float(PERNA_N))
		var js := []
		var jn := []
		for z in Z:
			var sel := []
			for i in ang:
				if absf(Q[i].z - float(z)) < 1.2:
					sel.append(i)
			var b := _melhor(sel, ang, alvo)
			if b < 0:
				break
			js.append(V[b] - N[b] * 0.15)
			jn.append(N[b])
		var se := []
		for i in ang:
			if absf(Q[i].z - (zfim + 1.5)) < 1.2:
				se.append(i)
		var be := _melhor(se, ang, alvo)
		if js.size() < Z.size() or be < 0:
			push_warning("pano: perna sem pano para a corrente %s%d" % [lado, k])
			continue
		feitas[k] = true
		var jend: Vector3 = V[be] - N[be] * 0.15
		var names := []
		for j in js.size():
			var nm := "%s%d_%d" % [lado, k, j]
			var nxt: Vector3 = js[j + 1] if j + 1 < js.size() else jend
			ossos.append([nm, lb if j == 0 else names[j - 1], _xf(js[j], nxt - js[j], jn[j])])
			names.append(nm)
		var last: Vector3 = js[js.size() - 1]
		var fim := (jend - last).length() + (1.5 if curta else 0.3)
		var juntas := js.duplicate()
		juntas.append(last + (jend - last).normalized() * fim)
		var base := []
		for j in js.size():
			base.append(lb)
		cad.append({"ossos": names, "juntas": juntas, "base": base,
			"pai": lb, "solto": [2.5] if curta else ([1.5, 2.5] if Z.size() > 1 else [2.0]),
			"okb": [lb] if curta else [lb, pre + "Foot"], "calca": false,
			"raio": R_PERNA, "rigidez": rig, "arrasto": 0.45, "fim": fim, "col": [other]})
	for i in ang:
		var z := Q[i].z
		var s: float
		if curta or Z.size() == 1:
			s = (float(Z[0]) - z) / (float(Z[0]) - zfim)
		elif z >= float(Z[1]):
			s = (float(Z[0]) - z) / (float(Z[0]) - float(Z[1]))
		else:
			s = 1.0 + (float(Z[1]) - z) / (float(Z[1]) - zfim)
		if s < -0.15:
			continue
		var c := smoothstep(-0.15, 0.4, s)
		if dentro:
			# dentro do cano do coturno: segue a perna (feminina: até 1 cm acima da boca do cano mais alto, 23,7 atrás)
			c *= smoothstep(26.0, 30.0, z) if CH == "f" else smoothstep(23.0, 26.0, z)
		if solta < 0.5 and not curta:
			c *= 1.0 - 0.7 * smoothstep(cuff + 8.0, cuff + 1.0, z)     # punho de elástico: fecha no tornozelo
		var nbone: int = Z.size()
		var u := clampf(s - 0.5, 0.0, float(nbone - 1))
		var lo := mini(int(u), nbone - 1)
		var f := u - float(lo) if lo < nbone - 1 else 0.0
		var fa: float = fposmod(float(ang[i]), TAU) / TAU * float(PERNA_N)
		var ka := int(fa) % PERNA_N
		var kb := (ka + 1) % PERNA_N
		var t := fa - floorf(fa)
		var pw := {}
		var ta := (1.0 - t) if feitas.has(ka) else 0.0
		var tb := t if feitas.has(kb) else 0.0
		_add(pw, "%s%d_%d" % [lado, ka, lo], ta * (1.0 - f))
		_add(pw, "%s%d_%d" % [lado, kb, lo], tb * (1.0 - f))
		if f > 0.0:
			_add(pw, "%s%d_%d" % [lado, ka, lo + 1], ta * f)
			_add(pw, "%s%d_%d" % [lado, kb, lo + 1], tb * f)
		if not pw.is_empty():
			cw[i] = [c, pw]

## parado (pose de descanso) nada pode encostar: cápsula que encosta na ponta de um osso sai da corrente dele
static func _validar(sets: Array, col: Dictionary) -> void:
	var tirou := 0
	for c in sets:
		var r: float = c.raio
		var keep := []
		for cn in c.col:
			var cd: Dictionary = col[cn]
			var ok := true
			if cd.tipo == "capsula" and not cd.get("dentro", false):
				for p in c.pontas:
					var dist := _seg_dist(p, cd.a, cd.b) - float(cd.raio)
					if dist < r + 0.15:
						if ok and OS.has_environment("DZ_PANO_DEBUG"):
							print("    tira ", cn, " de ", c.ossos[0], " dist ", snappedf(dist, 0.01))
						ok = false
			if ok:
				keep.append(cn)
			else:
				tirou += 1
		c.col = keep
		c.erase("pontas")
	if tirou > 0:
		print("  (", tirou, " colisores tirados de correntes onde encostavam parados)")
