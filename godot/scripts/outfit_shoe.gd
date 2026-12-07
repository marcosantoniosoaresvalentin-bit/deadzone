## Tênis: feito da pele dos pés (mesmos ossos, dobra junto em qualquer animação), cortado na gola do tornozelo,
## subdividido e alisado para virar uma forma de calçado (sem os dedos), com o solado mais largo que o pé.
## Os painéis (couro preto/branco, raio vermelho, cadarço, entressola e sola vermelha) são desenhados pelo shader (assets/outfit/tenis.gdshader).
extends RefCounted

static var _mesh: ArrayMesh = null
const BONES := ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase", "LeftLeg", "RightLeg"]

## altura da gola do tênis (cm) conforme a posição ao longo do pé (y: dedos -20 ... calcanhar +9)
static func collar(y: float) -> float:
	return 8.0 + 1.7 * smoothstep(2.0, 7.0, y) + 4.6 * smoothstep(-0.5, -4.5, y) - 2.0 * smoothstep(-9.0, -14.0, y)

## meio do pé (|x| em cm) ao longo do comprimento, medido no modelo
const CX := [[-21.0, 15.0], [-16.0, 16.0], [-12.0, 15.7], [-8.0, 15.1], [-4.0, 14.3], [0.0, 12.9], [4.0, 11.9], [9.0, 11.9]]

static func center_x(y: float) -> float:
	if y <= CX[0][0]:
		return CX[0][1]
	for k in range(1, CX.size()):
		if y <= CX[k][0]:
			return lerpf(CX[k - 1][1], CX[k][1], (y - CX[k - 1][0]) / (CX[k][0] - CX[k - 1][0]))
	return CX[CX.size() - 1][1]

## fôrma da frente do tênis: seção quadrada-arredondada (superelipse) e ponta em elipse vista de cima
const W0 := 6.8        # meia largura da caixa dos dedos (cm)
const TIP := 8.8       # da caixa até a ponta (cm)
const Y0 := -12.8      # onde a ponta começa a arredondar

static func _top(y: float) -> float:
	return lerpf(6.7, 8.8, smoothstep(-12.0, -7.0, y))

static func _last(p: Vector3, q: Vector3, n: Vector3) -> Vector3:
	var sg := signf(p.x) if p.x != 0.0 else 1.0
	var bot := -0.08
	var yc := maxf(q.y, Y0)
	var top := _top(yc)
	var b := (top - bot) * 0.5
	var zc := (top + bot) * 0.5
	var a := W0 * lerpf(1.0, 0.92, smoothstep(-11.0, -7.0, yc))
	var cx := center_x(yc)
	# direção a partir do centro da caixa dos dedos (na frente) ou do eixo da seção (no meio do pé)
	var d := Vector3(absf(q.x) - cx, minf(q.y - Y0, 0.0), q.z - zc)
	if d.length() < 0.001:
		return q
	var m := 3.2
	var sxz := pow(pow(absf(d.x / a), m) + pow(absf(d.z / b), m), 1.0 / m)
	var g := sqrt(sxz * sxz + pow(d.y / TIP, 2.0))
	var t := 1.0 / maxf(g, 0.0001)
	var r := d * t
	return Vector3(sg * (cx + r.x), Y0 + r.y if q.y < Y0 else q.y, zc + r.z)

static func mesh(body: MeshInstance3D) -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var a: Array = body.mesh.surface_get_arrays(0)
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var B = a[Mesh.ARRAY_BONES]
	var W = a[Mesh.ARRAY_WEIGHTS]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var nb: int = B.size() / V.size()
	var sk: Skin = body.skin
	var skel: Skeleton3D = _skel(body)
	var nsum := {}
	for i in V.size():
		var k := Vector3i((V[i] * 20.0).round())
		nsum[k] = nsum.get(k, Vector3.ZERO) + N[i]
	# campo dentro/fora (gola do tornozelo)
	var F := PackedFloat32Array()
	F.resize(V.size())
	for i in V.size():
		var bi := 0
		var bw := -1.0
		for k in nb:
			if float(W[i * nb + k]) > bw:
				bw = W[i * nb + k]
				bi = B[i * nb + k]
		var bname: String = sk.get_bind_name(bi)
		if bname == "":
			bname = skel.get_bone_name(sk.get_bind_bone(bi))
		if not BONES.has(bname) or V[i].z > 20.0:
			F[i] = -4.0
		else:
			F[i] = collar(V[i].y) - V[i].z
	# 1) recorte: cada vértice guarda posição do corpo (p), normal e pesos; vértices de corte interpolam
	var pv := PackedVector3Array()      # posição no corpo
	var pn := PackedVector3Array()
	var pb := PackedInt32Array()
	var pw := PackedFloat32Array()
	var tri := PackedInt32Array()
	var vid := {}
	var eid := {}
	var put := func(i: int) -> int:
		if vid.has(i):
			return vid[i]
		vid[i] = pv.size()
		pv.append(V[i])
		pn.append((nsum[Vector3i((V[i] * 20.0).round())] as Vector3).normalized())
		for k in nb:
			pb.append(B[i * nb + k]); pw.append(W[i * nb + k])
		return pv.size() - 1
	var cut := func(i: int, j: int) -> int:
		var key := Vector2i(i, j)
		if eid.has(key):
			return eid[key]
		var s := F[i] / (F[i] - F[j])
		eid[key] = pv.size()
		pv.append(V[i].lerp(V[j], s))
		var ni: Vector3 = (nsum[Vector3i((V[i] * 20.0).round())] as Vector3).normalized()
		var nj: Vector3 = (nsum[Vector3i((V[j] * 20.0).round())] as Vector3).normalized()
		pn.append(ni.lerp(nj, s).normalized())
		for k in nb:
			pb.append(B[i * nb + k]); pw.append(W[i * nb + k])
		return pv.size() - 1
	for f in range(0, I.size(), 3):
		var t := [I[f], I[f + 1], I[f + 2]]
		var ins := 0
		for i in t:
			if F[i] > 0.0:
				ins += 1
		if ins == 0:
			continue
		if ins == 3:
			for i in t:
				tri.append(put.call(i))
			continue
		for r in 3:
			var a0: int = t[0]
			var a1: int = t[1]
			var a2: int = t[2]
			if ins == 1 and F[a0] > 0.0:
				tri.append(put.call(a0)); tri.append(cut.call(a0, a1)); tri.append(cut.call(a0, a2))
				break
			if ins == 2 and F[a2] <= 0.0:
				var y0: int = put.call(a0)
				var y1: int = put.call(a1)
				var e12: int = cut.call(a1, a2)
				var e02: int = cut.call(a0, a2)
				tri.append(y0); tri.append(y1); tri.append(e12)
				tri.append(y0); tri.append(e12); tri.append(e02)
				break
			t = [a1, a2, a0]
	# 2) subdivide duas vezes (cada triângulo vira 4): pé do modelo é grosso demais para um calçado liso
	for it in 2:
		var mid := {}
		var nt := PackedInt32Array()
		var midf := func(i: int, j: int) -> int:
			var pa := Vector3i((pv[i] * 50.0).round())
			var pq := Vector3i((pv[j] * 50.0).round())
			var key := [pa, pq] if (pa.x < pq.x or (pa.x == pq.x and (pa.y < pq.y or (pa.y == pq.y and pa.z <= pq.z)))) else [pq, pa]
			var ks := str(key)
			if mid.has(ks):
				return mid[ks]
			mid[ks] = pv.size()
			pv.append((pv[i] + pv[j]) * 0.5)
			pn.append((pn[i] + pn[j]).normalized())
			# pesos: junta os dois e fica com os 4 maiores
			var acc := {}
			for k in nb:
				acc[pb[i * nb + k]] = float(acc.get(pb[i * nb + k], 0.0)) + pw[i * nb + k] * 0.5
				acc[pb[j * nb + k]] = float(acc.get(pb[j * nb + k], 0.0)) + pw[j * nb + k] * 0.5
			var ids := acc.keys()
			ids.sort_custom(func(x, y): return acc[x] > acc[y])
			var tot := 0.0
			for k in nb:
				if k < ids.size():
					tot += acc[ids[k]]
			for k in nb:
				if k < ids.size():
					pb.append(ids[k]); pw.append(acc[ids[k]] / tot)
				else:
					pb.append(0); pw.append(0.0)
			return pv.size() - 1
		for f in range(0, tri.size(), 3):
			var i0 := tri[f]
			var i1 := tri[f + 1]
			var i2 := tri[f + 2]
			var m01: int = midf.call(i0, i1)
			var m12: int = midf.call(i1, i2)
			var m20: int = midf.call(i2, i0)
			nt.append_array([i0, m01, m20, m01, i1, m12, m20, m12, i2, m01, m12, m20])
		tri = nt
	# 3) afasta do pé: sola larga embaixo, biqueira e calcanhar mais cheios, fundo quase reto
	var cnt := pv.size()
	var sp := PackedVector3Array()
	sp.resize(cnt)
	var mn := PackedFloat32Array()       # folga mínima de cada ponto
	mn.resize(cnt)
	for i in cnt:
		var p: Vector3 = pv[i]
		var n: Vector3 = pn[i]
		var hn := Vector3(n.x, n.y, 0.0)
		hn = hn.normalized() if hn.length() > 0.05 else Vector3.ZERO
		var cz := collar(p.y)
		# corpo cheio + gola acolchoada (bem fofa em volta do tornozelo) + língua grossa na frente
		var off := 0.7 + 0.9 * smoothstep(-11.0, -15.0, p.y) + 0.45 * smoothstep(4.0, 7.0, p.y) * (1.0 - smoothstep(6.0, 9.0, p.z))
		off += 0.75 * smoothstep(cz - 3.0, cz - 0.6, p.z) * (1.0 - smoothstep(-1.0, -3.5, p.y))
		off += 0.55 * smoothstep(-1.5, -4.0, p.y) * smoothstep(7.0, 10.0, p.z)
		var q := p + n * off
		# caixa dos dedos: o pé do modelo é baixo na frente, o tênis sobe e arredonda a ponta
		var toe := smoothstep(-7.0, -15.0, p.y)
		q.z += 1.5 * toe * smoothstep(-0.1, 0.5, n.z) * smoothstep(2.0, 3.5, p.z)
		q.y -= 0.6 * smoothstep(-16.0, -19.0, p.y) * smoothstep(1.0, 2.5, p.z)
		# solado: borda mais larga que o pé
		# solado alto: borda bem mais larga que o pé até quase 4 cm de altura
		var sole := 1.0 - smoothstep(3.0, 4.0, p.z)
		q += hn * 1.6 * sole
		q.z += 0.6 * sole * (1.0 - smoothstep(0.0, 1.5, p.z)) * maxf(0.0, n.z + 0.2)
		if n.z < -0.45:
			q = p + n * 0.15
		sp[i] = q
		mn[i] = (0.32 if n.z > -0.45 else 0.1) - 0.3 * smoothstep(-11.0, -14.0, p.y)
	# 4) alisa (Laplaciano) mantendo a folga: some o desenho dos dedos e as quinas
	var nbrs := []
	nbrs.resize(cnt)
	for i in cnt:
		nbrs[i] = {}
	for f in range(0, tri.size(), 3):
		for e in [[0, 1], [1, 2], [2, 0]]:
			var u: int = tri[f + e[0]]
			var w: int = tri[f + e[1]]
			(nbrs[u] as Dictionary)[w] = true
			(nbrs[w] as Dictionary)[u] = true
	# pontos na mesma posição (costuras de UV) andam juntos
	var same := {}
	for i in cnt:
		var k := Vector3i((pv[i] * 50.0).round())
		if not same.has(k):
			same[k] = []
		(same[k] as Array).append(i)
	for it in 22:
		# a ponta (dedos) alisa muito mais; o resto do pé só nas primeiras passadas
		var only_toe := it >= 6
		var avg := PackedVector3Array()
		avg.resize(cnt)
		for k in same:
			var grp: Array = same[k]
			var s := Vector3.ZERO
			var c := 0
			for i in grp:
				for j in nbrs[i]:
					s += sp[j]
					c += 1
			for i in grp:
				avg[i] = s / float(c) if c > 0 else sp[i]
		for i in cnt:
			if only_toe and pv[i].y > -9.0:
				continue
			var q: Vector3 = sp[i].lerp(avg[i], 0.55)
			var d := (q - pv[i]).dot(pn[i])
			if d < mn[i]:
				q += pn[i] * (mn[i] - d)
			if pv[i].z < 0.5 and pn[i].z < -0.45:
				q.z = minf(q.z, -0.08)
			sp[i] = q
	# 4b) frente do pé: troca a forma dos dedos pela fôrma do tênis
	for i in cnt:
		var w := smoothstep(-6.5, -10.0, pv[i].y)
		if w > 0.0:
			sp[i] = sp[i].lerp(_last(pv[i], sp[i], pn[i]), w)
	# 5) normais da forma nova
	var fn := PackedVector3Array()
	fn.resize(cnt)
	for f in range(0, tri.size(), 3):
		var a0 := sp[tri[f]]
		var nrm := (sp[tri[f + 1]] - a0).cross(sp[tri[f + 2]] - a0)
		for k in 3:
			fn[tri[f + k]] += nrm
	var gn := {}
	for k in same:
		var s := Vector3.ZERO
		for i in same[k]:
			s += fn[i]
		gn[k] = s.normalized()
	var oN := PackedVector3Array()
	var oUV := PackedVector2Array()
	var oUV2 := PackedVector2Array()
	var oC := PackedColorArray()
	for i in cnt:
		var nn: Vector3 = gn[Vector3i((pv[i] * 50.0).round())]
		# o corpo usa a regra da mão contrária: confere com a normal do pé
		if nn.dot(pn[i]) < 0.0:
			nn = -nn
		oN.append(nn)
		# desenho segue a forma do tênis (não a pele): solado reto, biqueira lisa
		var p: Vector3 = sp[i]
		var xr := absf(p.x) - center_x(p.y)
		oUV.append(Vector2(xr, signf(p.x)))
		oUV2.append(Vector2(p.y, maxf(p.z, 0.0)))
		var outw := nn.x * signf(p.x)
		oC.append(Color(outw * 0.5 + 0.5, nn.z * 0.5 + 0.5, nn.y * 0.5 + 0.5, 1.0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = sp
	arr[Mesh.ARRAY_NORMAL] = oN
	arr[Mesh.ARRAY_BONES] = pb
	arr[Mesh.ARRAY_WEIGHTS] = pw
	arr[Mesh.ARRAY_TEX_UV] = oUV
	arr[Mesh.ARRAY_TEX_UV2] = oUV2
	arr[Mesh.ARRAY_COLOR] = oC
	arr[Mesh.ARRAY_INDEX] = tri
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if nb == 8 else 0)
	print("tênis: %d vértices, %d triângulos" % [cnt, tri.size() / 3])
	return _mesh

## esqueleto de uma malha com ossos. No Godot 4.7 o caminho "skeleton" dos modelos importados vem vazio
## (vale o Skeleton3D pai); no 4.3 vinha preenchido. Funciona nos dois casos.
static func _skel(mi: MeshInstance3D) -> Skeleton3D:
	if not mi.skeleton.is_empty() and mi.has_node(mi.skeleton):
		var s = mi.get_node(mi.skeleton)
		if s is Skeleton3D:
			return s
	var n: Node = mi.get_parent()
	while n != null and not (n is Skeleton3D):
		n = n.get_parent()
	return n as Skeleton3D
