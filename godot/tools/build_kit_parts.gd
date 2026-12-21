extends SceneTree
## Peças do Primeiro Socorros para a animação de uso (scripts/kit_anim.gd), a partir da bolsa do jogo (models.gd):
##  assets/items/socorros_aberta.res  = a bolsa sem o puxador da direita do zíper (no lugar dele vai um remendo do
##                                      zíper e da frente, copiado do lado, um pouco para dentro)
##  assets/items/socorros_puxador.res = só o puxador da direita (desliza no zíper, mesmo material)
##  scripts/kit_ziper.gd              = a superfície em volta da linha do zíper (onde a abertura escura encosta)
## uso: godot --headless --path . -s res://tools/build_kit_parts.gd
const DZModels = preload("res://scripts/models.gd")

## bolsa: X = comprimento, Y = cima, Z = frente (rótulo e zíper)
const ZIP_C := Vector3(0.0, 0.1205, 0.0305)
const ZN := Vector3(0.0, 0.70710678, 0.70710678)
const ZD := Vector3(0.0, -0.70710678, 0.70710678)
## o puxador da direita (aba pendurada e o cursor em cima do zíper)
const PX := Vector2(0.0005, 0.0138)
const PY := Vector2(0.1075, 0.1258)
const PATCH_DX := -0.0150           # o remendo vem do trecho logo à direita do puxador
## superfície em volta do puxador (z por altura), medida no modelo
const ZS := [[0.106, 0.0402], [0.108, 0.0395], [0.110, 0.0378], [0.112, 0.0358], [0.114, 0.0345], [0.116, 0.0332],
	[0.118, 0.0318], [0.120, 0.0310], [0.122, 0.0300], [0.124, 0.0265], [0.126, 0.0222], [0.128, 0.0195]]
## tabela da superfície do zíper (x ao longo, d descendo pela frente)
const TX0 := -0.004
const TDX := 0.004
const TNX := 28
const TD0 := -0.018
const TDD := 0.003
const TND := 13

func _zs(y: float) -> float:
	if y <= float(ZS[0][0]):
		return float(ZS[0][1])
	for i in ZS.size() - 1:
		var a: Array = ZS[i]
		var b: Array = ZS[i + 1]
		if y <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (y - float(a[0])) / (float(b[0]) - float(a[0])))
	return float(ZS[-1][1])

func _initialize():
	var mesh: Mesh = DZModels.item("socorros")
	var arr: Array = mesh.surface_get_arrays(0)
	var mat: Material = mesh.surface_get_material(0)
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nv := V.size()
	var keep := PackedInt32Array()
	var pull := PackedInt32Array()
	var patch := PackedInt32Array()
	for t in range(0, I.size(), 3):
		var c := (V[I[t]] + V[I[t + 1]] + V[I[t + 2]]) / 3.0
		var in_y := c.y > PY.x and c.y < PY.y
		var raised := c.z > _zs(c.y) + (0.0013 if c.y > 0.1165 else 0.0017)      # o cursor do zíper é mais baixo que a aba
		if c.x > PX.x and c.x < PX.y and in_y and raised:
			pull.append_array([I[t], I[t + 1], I[t + 2]])
		else:
			keep.append_array([I[t], I[t + 1], I[t + 2]])
			# remendo: o zíper e a frente logo à direita do puxador, empurrados para o lugar dele
			if c.x > PX.x - PATCH_DX and c.x < PX.y - PATCH_DX + 0.0006 and c.y > PY.x - 0.0015 and c.y < PY.y + 0.0004 and not raised:
				patch.append_array([I[t], I[t + 1], I[t + 2]])
	print("triângulos: bolsa=%d puxador=%d remendo=%d" % [keep.size() / 3, pull.size() / 3, patch.size() / 3])
	# ---- bolsa sem o puxador + remendo (vértices copiados no fim)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var remap := {}
	var extra: Array = []                      # índices originais copiados para o remendo
	for i in patch:
		if not remap.has(i):
			remap[i] = nv + extra.size()
			extra.append(i)
	for k in Mesh.ARRAY_MAX:
		var a = arr[k]
		if a == null or k == Mesh.ARRAY_INDEX:
			continue
		out[k] = _append(a, extra, nv, k)
	var VV: PackedVector3Array = out[Mesh.ARRAY_VERTEX]
	for j in extra.size():
		var p: Vector3 = VV[nv + j]
		VV[nv + j] = Vector3(p.x + PATCH_DX, p.y, p.z - 0.0004)
	out[Mesh.ARRAY_VERTEX] = VV
	var idx := keep.duplicate()
	for i in patch:
		idx.append(int(remap[i]))
	out[Mesh.ARRAY_INDEX] = idx
	var bag := ArrayMesh.new()
	bag.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, _flags(mesh))
	bag.surface_set_material(0, mat)
	# ---- só o puxador (vértices usados, reindexados)
	var pm := {}
	var used: Array = []
	for i in pull:
		if not pm.has(i):
			pm[i] = used.size()
			used.append(i)
	var pa: Array = []
	pa.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		var a = arr[k]
		if a == null or k == Mesh.ARRAY_INDEX:
			continue
		pa[k] = _pick(a, used, nv, k)
	var pidx := PackedInt32Array()
	for i in pull:
		pidx.append(int(pm[i]))
	pa[Mesh.ARRAY_INDEX] = pidx
	var pmesh := ArrayMesh.new()
	pmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa, [], {}, _flags(mesh))
	pmesh.surface_set_material(0, mat)
	var e1 := ResourceSaver.save(bag, "res://assets/items/socorros_aberta.res", ResourceSaver.FLAG_COMPRESS)
	var e2 := ResourceSaver.save(pmesh, "res://assets/items/socorros_puxador.res", ResourceSaver.FLAG_COMPRESS)
	print("salvo: ", e1, " ", e2, " puxador aabb=", pmesh.get_aabb())
	# ---- superfície em volta do zíper (na bolsa sem o puxador): altura ao longo de ZN de cada ponto (x, d)
	var tris: Array = []
	var BV: PackedVector3Array = out[Mesh.ARRAY_VERTEX]
	for t in range(0, idx.size(), 3):
		var a3 := BV[idx[t]]
		var b3 := BV[idx[t + 1]]
		var c3 := BV[idx[t + 2]]
		var cc := (a3 + b3 + c3) / 3.0
		if cc.x > TX0 - 0.01 and cc.x < TX0 + TDX * TNX + 0.01 and cc.y > 0.085 and cc.z > -0.01:
			tris.append([a3, b3, c3])
	var rows: Array = []
	var worst := 0.0
	for ix in TNX:
		var x := TX0 + TDX * ix
		var row: Array = []
		for id in TND:
			var d := TD0 + TDD * id
			var o := ZIP_C + Vector3(x, 0, 0) + ZD * d + ZN * 0.03
			var best := 1.0
			for tr in tris:
				var hit = Geometry3D.ray_intersects_triangle(o, -ZN, tr[0], tr[1], tr[2])
				if hit != null:
					best = minf(best, o.distance_to(hit))
			row.append(0.03 - best if best < 0.9 else NAN)
		rows.append(row)
	# raios que passaram por uma fresta da malha: média dos vizinhos que acertaram
	for it in 6:
		for ix in TNX:
			for id in TND:
				if not is_nan(float(rows[ix][id])):
					continue
				var s := 0.0
				var n := 0
				for o2 in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var jx: int = ix + o2.x
					var jd: int = id + o2.y
					if jx >= 0 and jx < TNX and jd >= 0 and jd < TND and not is_nan(float(rows[jx][jd])):
						s += float(rows[jx][jd])
						n += 1
				if n > 0:
					rows[ix][id] = s / n
	for ix in TNX:
		for id in TND:
			var hv := float(rows[ix][id])
			if is_nan(hv):
				hv = 0.0
			worst = maxf(worst, absf(hv))
			rows[ix][id] = snappedf(hv, 0.0001)
	var src := "## Gerado por tools/build_kit_parts.gd (não editar à mão): superfície da bolsa do Primeiro Socorros em volta\n"
	src += "## da linha do zíper (espaço da bolsa). H[ix][id] = quanto (m) a superfície fica para fora (ZN) do plano do zíper no\n"
	src += "## ponto x = X0 + DX * ix ao longo dele e d = D0 + DD * id descendo pela frente (ZD)\n"
	src += "extends RefCounted\n\nconst X0 := %.4f\nconst DX := %.4f\nconst NX := %d\nconst D0 := %.4f\nconst DD := %.4f\nconst ND := %d\n\nconst H := [\n" % [TX0, TDX, TNX, TD0, TDD, TND]
	for row in rows:
		var parts := PackedStringArray()
		for v in row:
			parts.append("%.4f" % float(v))
		src += "\t[" + ", ".join(parts) + "],\n"
	src += "]\n"
	var f := FileAccess.open("res://scripts/kit_ziper.gd", FileAccess.WRITE)
	f.store_string(src)
	f.close()
	print("tabela do zíper: maior desvio do plano = %.4f m" % worst)
	quit()

func _flags(m: Mesh) -> int:
	return (m as ArrayMesh).surface_get_format(0) & ~Mesh.ARRAY_FORMAT_INDEX if m is ArrayMesh else 0

## dados por vértice: tamanho de cada vértice no array (tangente = 4 floats, pesos/ossos = 4 por vértice)
func _per(a, nv: int) -> int:
	var n := 0
	if a is PackedVector3Array or a is PackedVector2Array or a is PackedColorArray:
		n = a.size()
	elif a is PackedFloat32Array or a is PackedInt32Array or a is PackedByteArray:
		n = a.size()
	return maxi(1, n / maxi(1, nv))

func _append(a, extra: Array, nv: int, _k: int):
	var w := _per(a, nv)
	var r = a.duplicate()
	for i in extra:
		for j in w:
			r.append(a[int(i) * w + j])
	return r

func _pick(a, used: Array, nv: int, _k: int):
	var w := _per(a, nv)
	var r = a.duplicate()
	r.resize(0)
	for i in used:
		for j in w:
			r.append(a[int(i) * w + j])
	return r
