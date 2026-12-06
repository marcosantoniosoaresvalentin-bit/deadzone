## Ferramenta (roda no computador, não vai no jogo): moto a partir do modelo enviado pelo dono do jogo
## (uma malha só, frente em -X). Gira para a frente em +Z, põe em metros (escala S), pneus no y = 0 e o meio
## entre os eixos na origem; separa as duas rodas (pneu, aro, raios e disco) em malhas próprias com a origem
## no eixo, para girarem de verdade.
## Grava res://assets/vehicles/moto_body.res, moto_rf.res (dianteira) e moto_rt.res (traseira) e mostra os
## centros e raios das rodas (vão em veh_parts.gd).
## O modelo de origem (moto.glb) não fica no projeto: para rodar de novo, coloque-o em SRC.
## uso: godot --headless --path . -s res://tools/build_moto.gd
extends SceneTree

const SRC := "res://assets/vehicles/moto.glb"
const S := 1.15
const HALF_W := 0.075          # meia largura do pneu (unidades do modelo)

func _init() -> void:
	var g: Node3D = load(SRC).instantiate()
	var mi: MeshInstance3D = g.find_children("*", "MeshInstance3D", true, false)[0]
	var a: Array = mi.mesh.surface_get_arrays(0)
	var mat: Material = mi.mesh.surface_get_material(0)
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var UV: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var T = a[Mesh.ARRAY_TANGENT]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	# centro lateral do pneu e os dois cubos (círculo pelos pontos da borda de cada pneu)
	var zc := 0.0
	var zn := 0
	for p in P:
		if p.y < -0.45:
			zc += p.z
			zn += 1
	zc /= maxf(1, zn)
	var hubs := []
	for half in [-1.0, 1.0]:
		var pts := []
		for p in P:
			if signf(p.x) == half and absf(p.z - zc) < 0.05 and absf(p.x) > 0.3:
				pts.append(Vector2(p.x, p.y))
		# círculo do pneu: o cubo fica em cima do ponto mais baixo; o raio é o que mais junta pontos na
		# borda de fora do pneu (procura de 0,22 a 0,36)
		var ymin := 9.0
		for q: Vector2 in pts:
			ymin = minf(ymin, q.y)
		var cx := 0.0
		var nlo := 0
		for q: Vector2 in pts:
			if q.y < ymin + 0.004:
				cx += q.x
				nlo += 1
		cx /= maxf(1, nlo)
		var best := -1
		var r := 0.3
		for k in 141:
			var rr := 0.22 + k * 0.001
			var c0 := Vector2(cx, ymin + rr)
			var m := 0
			for q: Vector2 in pts:
				var d := q.distance_to(c0)
				if d > rr - 0.012 and d < rr + 0.003:
					m += 1
			if m > best:
				best = m
				r = rr
		var c := Vector2(cx, ymin + r)
		hubs.append({"c": c, "r": r})
	print("zc ", zc, " hubs ", hubs)
	# frente (-X do modelo) vai para +Z; lateral (Z do modelo) vira X
	var mid := Vector3((hubs[0].c.x + hubs[1].c.x) * 0.5, minf(hubs[0].c.y - hubs[0].r, hubs[1].c.y - hubs[1].r), zc)
	var B := Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3.ONE * S)
	var X := Transform3D(B, -(B * mid))
	var part := []                 # 0 corpo, 1 dianteira, 2 traseira
	part.resize(I.size() / 3)
	var cnt := [0, 0, 0]
	for t in I.size() / 3:
		var k := 0
		for w in 2:
			var c: Vector2 = hubs[w].c
			var r: float = hubs[w].r
			var all_in := true
			for j in 3:
				var p := P[I[t * 3 + j]]
				if absf(p.z - zc) > HALF_W or Vector2(p.x, p.y).distance_to(c) > r + 0.008:
					all_in = false
					break
			if all_in:
				k = w + 1
				break
		part[t] = k
		cnt[k] += 1
	print("triângulos corpo/frente/trás ", cnt)
	var nb := B.inverse().transposed()
	for k in 3:
		var origin := Vector3.ZERO
		if k > 0:
			var c: Vector2 = hubs[k - 1].c
			origin = X * Vector3(c.x, c.y, zc)
			print("roda ", k, " centro ", origin, " raio ", hubs[k - 1].r * S)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var remap := {}
		var nv := 0
		var VP := PackedVector3Array()
		var VN := PackedVector3Array()
		var VU := PackedVector2Array()
		var VT := PackedFloat32Array()
		var VI := PackedInt32Array()
		for t in part.size():
			if part[t] != k:
				continue
			for j in 3:
				var vi := I[t * 3 + j]
				if not remap.has(vi):
					remap[vi] = nv
					nv += 1
					VP.append(X * P[vi] - origin)
					VN.append((nb * N[vi]).normalized())
					VU.append(UV[vi])
					if T is PackedFloat32Array and (T as PackedFloat32Array).size() == P.size() * 4:
						var tv := (B * Vector3(T[vi * 4], T[vi * 4 + 1], T[vi * 4 + 2])).normalized()
						VT.append_array([tv.x, tv.y, tv.z, T[vi * 4 + 3]])
				VI.append(remap[vi])
		var o := []
		o.resize(Mesh.ARRAY_MAX)
		o[Mesh.ARRAY_VERTEX] = VP
		o[Mesh.ARRAY_NORMAL] = VN
		o[Mesh.ARRAY_TEX_UV] = VU
		if VT.size() == VP.size() * 4:
			o[Mesh.ARRAY_TANGENT] = VT
		o[Mesh.ARRAY_INDEX] = VI
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
		am.surface_set_material(0, mat)
		var path: String = ["res://assets/vehicles/moto_body.res", "res://assets/vehicles/moto_rf.res", "res://assets/vehicles/moto_rt.res"][k]
		print(path, " ", ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS), " aabb ", am.get_aabb())
	g.free()
	quit()
