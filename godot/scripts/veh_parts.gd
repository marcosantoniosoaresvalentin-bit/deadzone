## Monta os modelos dos veículos para a partida a partir dos .glb:
##  - BUGGY: o modelo vem com as 4 rodas juntas numa peça só; aqui cada roda vira uma peça separada,
##    centrada no próprio eixo (para girar de verdade e esterçar), e o volante ganha um pivô na coluna
##    de direção (gira com a direção). Medidas em metros, frente em +Z, chão no y = 0.
##  - HELICÓPTERO (modelo enviado pelo dono do jogo, já convertido: 13,5 m, nariz em +Z, esquis no y = 0):
##    rotor principal e rotor de cauda carenado com pivô no eixo de verdade (encontrado medindo as pontas
##    das pás).
## As malhas das rodas/volante/rotores são calculadas uma vez e reaproveitadas em todos os veículos.
extends RefCounted

const BUGGY := "res://assets/vehicles/buggy.glb"
const HELI := "res://assets/vehicles/helicopter.glb"
const BUGGY_LEN := 3.9
const WHEEL_PARTS := ["rotor_hub6", "rotor_hub7", "rotor_hub8"]
const STEER_PART := "rotor_hub3"
const HELI_HIDE := []
const HELI_SCALE := 1.0

static var _wheels := []          # [{c: Vector3, parts: [[ArrayMesh, Material]]}] (frente esq, frente dir, trás esq, trás dir)
static var _steer := {}           # {c: Vector3, basis: Basis, mesh: ArrayMesh, mat: Material}
static var _bscale := 1.0
static var _lift := 0.0
static var _wheel_extra := []     # pedaços que vinham grudados nas rodas (suspensão): ficam parados no carro           # sobe o carro para a roda encostar no chão (y = 0)
static var _heli := {}            # {rotor_c, tail_c, lift}

## malha de uma peça já levada para o espaço do carro (pontos, normais, uv e índices)
static func _arrays(mi: MeshInstance3D, xf: Transform3D) -> Dictionary:
	var a: Array = mi.mesh.surface_get_arrays(0)
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N = a[Mesh.ARRAY_NORMAL]
	var out_p := PackedVector3Array()
	out_p.resize(P.size())
	var out_n := PackedVector3Array()
	var nb := xf.basis.inverse().transposed()
	for i in P.size():
		out_p[i] = xf * P[i]
	if N is PackedVector3Array and (N as PackedVector3Array).size() == P.size():
		out_n.resize(P.size())
		for i in P.size():
			out_n[i] = (nb * (N as PackedVector3Array)[i]).normalized()
	var idx = a[Mesh.ARRAY_INDEX]
	if not (idx is PackedInt32Array) or (idx as PackedInt32Array).is_empty():
		idx = PackedInt32Array(range(P.size()))
	return {"p": out_p, "n": out_n, "uv": a[Mesh.ARRAY_TEX_UV], "i": idx, "mat": mi.mesh.surface_get_material(0)}

## malha só com os triângulos escolhidos, com os pontos deslocados (origem nova = "c")
static func _sub(A: Dictionary, tris: PackedInt32Array, c: Vector3, basis := Basis()) -> ArrayMesh:
	var map := {}
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var I := PackedInt32Array()
	var has_n: bool = (A.n as PackedVector3Array).size() > 0
	var uv = A.uv
	var has_uv: bool = uv is PackedVector2Array and (uv as PackedVector2Array).size() == (A.p as PackedVector3Array).size()
	var inv := basis.inverse()
	for v in tris:
		if not map.has(v):
			map[v] = P.size()
			P.append(inv * ((A.p as PackedVector3Array)[v] - c))
			if has_n:
				N.append(inv * (A.n as PackedVector3Array)[v])
			if has_uv:
				U.append((uv as PackedVector2Array)[v])
		I.append(map[v])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	if has_n:
		arr[Mesh.ARRAY_NORMAL] = N
	if has_uv:
		arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if A.mat:
		m.surface_set_material(0, A.mat)
	return m

## centro de um rotor: círculo que passa pelas pontas das pás (ajuste por mínimos quadrados no plano u/v)
static func _hub(P: PackedVector3Array, u: int, v: int) -> Vector2:
	var c0 := Vector2.ZERO
	for p in P:
		c0 += Vector2(p[u], p[v])
	c0 /= maxf(1.0, P.size())
	var rmax := 0.0
	for p in P:
		rmax = maxf(rmax, Vector2(p[u], p[v]).distance_to(c0))
	# pontas: os pontos mais longe do centro aproximado
	var sx := 0.0; var sy := 0.0; var sxx := 0.0; var syy := 0.0; var sxy := 0.0; var sz := 0.0; var szx := 0.0; var szy := 0.0; var n := 0.0
	for p in P:
		var q := Vector2(p[u], p[v])
		if q.distance_to(c0) < rmax * 0.8:
			continue
		var z := q.x * q.x + q.y * q.y
		sx += q.x; sy += q.y; sxx += q.x * q.x; syy += q.y * q.y; sxy += q.x * q.y
		sz += z; szx += z * q.x; szy += z * q.y; n += 1.0
	if n < 3.0:
		return c0
	# Kasa: x²+y² = a x + b y + c
	var M := [[sxx, sxy, sx], [sxy, syy, sy], [sx, sy, n]]
	var r := [szx, szy, sz]
	var s := _solve3(M, r)
	return Vector2(s[0] * 0.5, s[1] * 0.5)

static func _solve3(M: Array, r: Array) -> Array:
	var a: Array = [M[0].duplicate(), M[1].duplicate(), M[2].duplicate()]
	var b: Array = r.duplicate()
	for i in 3:
		var piv: int = i
		for k in range(i + 1, 3):
			if absf(a[k][i]) > absf(a[piv][i]):
				piv = k
		var t = a[i]; a[i] = a[piv]; a[piv] = t
		var tb = b[i]; b[i] = b[piv]; b[piv] = tb
		if absf(a[i][i]) < 1e-12:
			return [0.0, 0.0, 0.0]
		for k in range(i + 1, 3):
			var f: float = a[k][i] / a[i][i]
			for j in range(i, 3):
				a[k][j] -= f * a[i][j]
			b[k] -= f * b[i]
	var x := [0.0, 0.0, 0.0]
	for i in range(2, -1, -1):
		var s: float = b[i]
		for j in range(i + 1, 3):
			s -= a[i][j] * x[j]
		x[i] = s / a[i][i]
	return x

static func _prep_buggy() -> void:
	if not _wheels.is_empty():
		return
	var g: Node3D = (load(BUGGY) as PackedScene).instantiate()
	# tamanho: o comprimento do modelo vira BUGGY_LEN metros
	var box := AABB()
	var first := true
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as Node3D).transform * (mi as MeshInstance3D).mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	_bscale = BUGGY_LEN / maxf(box.size.z, box.size.x)
	var S := Transform3D(Basis.from_scale(Vector3.ONE * _bscale), Vector3.ZERO)
	# rodas: triângulos de cada peça separados pelo canto (esq/dir, frente/trás)
	var groups := [[], [], [], []]
	var lo := 1e9
	for nm in WHEEL_PARTS:
		var mi: MeshInstance3D = g.find_child(nm, true, false)
		if mi == null:
			continue
		var A := _arrays(mi, S * mi.transform)
		var tris := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		var I: PackedInt32Array = A.i
		var P: PackedVector3Array = A.p
		for t in range(0, I.size(), 3):
			var c: Vector3 = (P[I[t]] + P[I[t + 1]] + P[I[t + 2]]) / 3.0
			var q := (0 if c.x > 0.0 else 1) + (0 if c.z > 0.0 else 2)
			tris[q].append_array([I[t], I[t + 1], I[t + 2]])
		for q in 4:
			groups[q].append([A, tris[q]])
		for p in P:
			lo = minf(lo, p.y)
	_lift = -lo
	for q in 4:
		# centro da roda medido no PNEU (a peça maior): eixo = círculo que passa pela banda de rodagem;
		# a largura vem do pneu. Pedaços de suspensão que vieram grudados no canto ficam parados no carro
		# (antes o centro saía torto e a roda girava balançando).
		var tire: Array = groups[q][groups[q].size() - 1]
		var AT: Dictionary = tire[0]
		var PT: PackedVector3Array = AT.p
		var used := {}
		for v in (tire[1] as PackedInt32Array):
			used[v] = true
		# eixo de verdade do pneu (no modelo as rodas da frente vêm esterçadas ~14°): direção de menor
		# espalhamento dos pontos do pneu; B leva o eixo X da roda para esse eixo
		var c0 := Vector3.ZERO
		for v in used:
			c0 += PT[v]
		c0 /= maxf(1.0, used.size())
		var cov := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
		for v in used:
			var dd: Vector3 = PT[v] - c0
			for i in 3:
				for j in 3:
					cov[i][j] += dd[i] * dd[j]
		var ax := _smallest_axis(cov)
		if ax.x < 0.0:
			ax = -ax
		var B := Basis(Quaternion(Vector3.RIGHT, ax.normalized()))
		var Bi := B.inverse()
		var xs := []
		var yz := []
		for v in used:
			var lp: Vector3 = Bi * (PT[v] - c0)
			xs.append(lp.x)
			yz.append(Vector2(lp.y, lp.z))
		xs.sort()
		var x0: float = xs[int(xs.size() * 0.03)]
		var x1: float = xs[int(xs.size() * 0.97)]
		var cx := (x0 + x1) * 0.5
		var hw := (x1 - x0) * 0.5
		var c2 := Vector2.ZERO
		var R := 0.0
		for it in 4:
			var rs := []
			for p2v in yz:
				rs.append((p2v as Vector2).distance_to(c2))
			rs.sort()
			R = rs[int(rs.size() * 0.97)]
			var sx := 0.0; var sy := 0.0; var sxx := 0.0; var syy := 0.0; var sxy := 0.0; var sz := 0.0; var szx := 0.0; var szy := 0.0; var n := 0.0
			for p2v in yz:
				var p2: Vector2 = p2v
				var d := p2.distance_to(c2)
				if d < R * 0.88 or d > R * 1.01:
					continue
				var z := p2.x * p2.x + p2.y * p2.y
				sx += p2.x; sy += p2.y; sxx += p2.x * p2.x; syy += p2.y * p2.y; sxy += p2.x * p2.y
				sz += z; szx += z * p2.x; szy += z * p2.y; n += 1.0
			if n < 8.0:
				break
			var sol := _solve3([[sxx, sxy, sx], [sxy, syy, sy], [sx, sy, n]], [szx, szy, sz])
			c2 = Vector2(sol[0] * 0.5, sol[1] * 0.5)
		var c := c0 + B * Vector3(cx, c2.x, c2.y)
		# cada triângulo: dentro do cilindro da roda gira com ela (já endireitado); fora fica no carro
		var parts := []
		for e in groups[q]:
			var A2: Dictionary = e[0]
			var P2: PackedVector3Array = A2.p
			var I2: PackedInt32Array = e[1]
			var inw := PackedInt32Array()
			var out := PackedInt32Array()
			for t in range(0, I2.size(), 3):
				var ok := true
				for j in 3:
					var lp3: Vector3 = Bi * (P2[I2[t + j]] - c)
					if Vector2(lp3.y, lp3.z).length() > R * 1.06 or absf(lp3.x) > hw * 1.25 + 0.02:
						ok = false
						break
				if ok:
					inw.append_array([I2[t], I2[t + 1], I2[t + 2]])
				else:
					out.append_array([I2[t], I2[t + 1], I2[t + 2]])
			if inw.size() > 0:
				parts.append(_sub(A2, inw, c, B))
			if out.size() > 0:
				_wheel_extra.append(_sub(A2, out, Vector3(0, -_lift, 0)))
		_wheels.append({"c": c + Vector3(0, _lift, 0), "r": R, "parts": parts})
	# volante: pivô no centro, eixo = direção em que a peça é mais fina (a coluna de direção)
	var sm: MeshInstance3D = g.find_child(STEER_PART, true, false)
	if sm:
		var A3 := _arrays(sm, S * sm.transform)
		var P3: PackedVector3Array = A3.p
		var c3 := Vector3.ZERO
		for p in P3:
			c3 += p
		c3 /= maxf(1.0, P3.size())
		var cov := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
		for p in P3:
			var d := p - c3
			for i in 3:
				for j in 3:
					cov[i][j] += d[i] * d[j]
		var ax := _smallest_axis(cov)
		if ax.z < 0.0:
			ax = -ax                      # aponta para a frente do carro
		var zb := ax.normalized()
		var xb := Vector3.UP.cross(zb).normalized()
		var yb := zb.cross(xb).normalized()
		var B := Basis(xb, yb, zb)
		var all_t := PackedInt32Array(A3.i)
		_steer = {"c": c3 + Vector3(0, _lift, 0), "basis": B, "mesh": _sub(A3, all_t, c3, B)}
	g.free()

## eixo de menor espalhamento (normal do disco do volante), por iteração de potência na inversa
static func _smallest_axis(C: Array) -> Vector3:
	var v := Vector3(0.1, 0.2, 1.0).normalized()
	var M := Basis(Vector3(C[0][0], C[1][0], C[2][0]), Vector3(C[0][1], C[1][1], C[2][1]), Vector3(C[0][2], C[1][2], C[2][2]))
	if absf(M.determinant()) < 1e-12:
		return Vector3.BACK
	var Mi := M.inverse()
	for i in 40:
		v = (Mi * v).normalized()
	return v

## buggy: {"body": Node3D (lataria), "wheels": [{c, r, node}], "steer": Node3D (pivô do volante)}
static func buggy() -> Dictionary:
	_prep_buggy()
	var body := Node3D.new()
	var g: Node3D = (load(BUGGY) as PackedScene).instantiate()
	g.scale = Vector3.ONE * _bscale
	g.position.y = _lift
	body.add_child(g)
	for nm in WHEEL_PARTS + [STEER_PART]:
		var n := g.find_child(nm, true, false)
		if n:
			n.free()
	for m in _wheel_extra:
		var xm := MeshInstance3D.new()
		xm.mesh = m
		body.add_child(xm)
	var W := []
	for w in _wheels:
		var wn := Node3D.new()
		for m in w.parts:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			wn.add_child(mi)
		W.append({"c": w.c, "r": w.r, "node": wn})
	var steer := Node3D.new()
	if not _steer.is_empty():
		steer.position = _steer.c
		steer.basis = _steer.basis
		var sm := MeshInstance3D.new()
		sm.mesh = _steer.mesh
		steer.add_child(sm)
		body.add_child(steer)
	return {"body": body, "wheels": W, "steer": steer}

## helicóptero: {"body": Node3D, "rotor": Node3D (gira em Y), "tail": Node3D (gira em X), "rotor_r": raio das pás}
static func heli() -> Dictionary:
	var body := Node3D.new()
	var g: Node3D = (load(HELI) as PackedScene).instantiate()
	g.scale = Vector3.ONE * HELI_SCALE
	body.add_child(g)
	for nm in HELI_HIDE:
		var n := g.find_child(nm, true, false)
		if n:
			n.free()
	var lo := 1e9
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as Node3D).transform * (mi as MeshInstance3D).mesh.get_aabb()
		lo = minf(lo, bb.position.y)
	g.position.y = -lo * HELI_SCALE
	var out := {"body": body}
	for k in [["main_rotor", 0, 2, "rotor"], ["back_fan", 1, 2, "tail"]]:
		var mi: MeshInstance3D = g.find_child(k[0], true, false)
		if mi == null:
			out[k[3]] = Node3D.new()
			continue
		var A := _arrays(mi, mi.transform)
		var hub := _hub(A.p, k[1], k[2])
		var c := Vector3.ZERO
		var bb := mi.transform * mi.mesh.get_aabb()
		c = bb.get_center()
		if k[3] == "rotor":
			c.x = hub.x
			c.z = hub.y
			out["rotor_r"] = maxf(bb.size.x, bb.size.z) * 0.5 * HELI_SCALE
		else:
			c.y = hub.x
			c.z = hub.y
		var piv := Node3D.new()
		piv.position = c
		g.add_child(piv)
		mi.get_parent().remove_child(mi)
		piv.add_child(mi)
		mi.transform = Transform3D(mi.transform.basis, mi.transform.origin - c)
		out[k[3]] = piv
	return out
