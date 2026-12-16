## Peças de osso da SCAR OSSUÁRIO (feitas por tools/make_scar_ossuario.py): leitura do arquivo e simplificação de cada
## peça até o número de triângulos dela. Usado por tools/build_scar_ossuario.gd (não vai no jogo).
##
## Cada região de um material é simplificada à parte com a borda travada (meshoptimizer pelo SurfaceTool do Godot):
## a divisa entre os materiais fica com os vértices da malha densa (sem serrilhado na cor) e as duas regiões continuam
## grudadas. Nenhum vértice novo: posição e normal (do campo de distância) são as da malha densa.
extends RefCounted

## lê o arquivo OSS2: lista de {nome, alvo, V (cm do desenho), N, A (material, convexidade, oclusão, 0), T}
static func ler(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("peças: não abriu " + path)
		return []
	if f.get_buffer(4).get_string_from_ascii() != "OSS2":
		push_error("peças: formato errado em " + path)
		return []
	var out := []
	var n := f.get_32()
	for i in n:
		var nome := f.get_buffer(f.get_32()).get_string_from_utf8()
		var alvo := f.get_32()
		var nv := f.get_32()
		var nt := f.get_32()
		var vf := f.get_buffer(nv * 12).to_float32_array()
		var nf := f.get_buffer(nv * 12).to_float32_array()
		var af := f.get_buffer(nv * 16).to_float32_array()
		var ti := f.get_buffer(nt * 12).to_int32_array()
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		V.resize(nv)
		N.resize(nv)
		for k in nv:
			V[k] = Vector3(vf[k * 3], vf[k * 3 + 1], vf[k * 3 + 2])
			N[k] = Vector3(nf[k * 3], nf[k * 3 + 1], nf[k * 3 + 2])
		out.append({"nome": nome, "alvo": alvo, "V": V, "N": N, "A": af, "T": ti})
	return out

## material de cada triângulo: o que aparece em pelo menos dois cantos (senão o do primeiro)
static func _mat_tri(A: PackedFloat32Array, T: PackedInt32Array) -> PackedInt32Array:
	var M := PackedInt32Array()
	M.resize(T.size() / 3)
	for i in M.size():
		var a := int(A[T[i * 3] * 4])
		var b := int(A[T[i * 3 + 1] * 4])
		var c := int(A[T[i * 3 + 2] * 4])
		M[i] = b if b == c else a
	return M

## peça simplificada: {V, N, A, T, M} (M = material por triângulo); alvo <= 0 = sem simplificar. erro_cm = o quanto a
## superfície pode sair do lugar (cm): para antes do alvo se passar disso (peça pequena não some, olho não vira ponto)
static func simplificar(p: Dictionary, alvo := -1, erro_cm := 0.03) -> Dictionary:
	var V: PackedVector3Array = p.V
	var Nn: PackedVector3Array = p.N
	var A: PackedFloat32Array = p.A
	var T: PackedInt32Array = p.T
	if alvo < 0:
		alvo = int(p.alvo)
	var caixa := AABB(V[0], Vector3.ZERO)
	for q in V:
		caixa = caixa.expand(q)
	var erro := erro_cm / maxf(0.01, maxf(caixa.size.x, maxf(caixa.size.y, caixa.size.z)))
	var M := _mat_tri(A, T)
	var total := M.size()
	var grupos := {}
	for i in total:
		if not grupos.has(M[i]):
			grupos[M[i]] = PackedInt32Array()
		var g: PackedInt32Array = grupos[M[i]]
		g.append(T[i * 3])
		g.append(T[i * 3 + 1])
		g.append(T[i * 3 + 2])
		grupos[M[i]] = g
	var outT := PackedInt32Array()
	var outM := PackedInt32Array()
	for mat in grupos:
		var I: PackedInt32Array = grupos[mat]
		var quer := I.size() / 3
		if alvo > 0 and alvo < total:
			quer = maxi(8, int(round(float(alvo) * float(I.size() / 3) / float(total))))
		var R := I
		if quer < I.size() / 3:
			var st := SurfaceTool.new()
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = V
			arr[Mesh.ARRAY_INDEX] = I
			st.create_from_arrays(arr, Mesh.PRIMITIVE_TRIANGLES)
			var L := st.generate_lod(erro, quer * 3)
			if L.size() >= 3:
				R = L
		outT.append_array(R)
		for k in R.size() / 3:
			outM.append(int(mat))
	# só os vértices usados
	var mapa := PackedInt32Array()
	mapa.resize(V.size())
	mapa.fill(-1)
	var V2 := PackedVector3Array()
	var N2 := PackedVector3Array()
	var A2 := PackedFloat32Array()
	for k in outT.size():
		var vi := outT[k]
		if mapa[vi] < 0:
			mapa[vi] = V2.size()
			V2.append(V[vi])
			N2.append(Nn[vi])
			A2.append_array(A.slice(vi * 4, vi * 4 + 4))
		outT[k] = mapa[vi]
	return {"nome": p.nome, "V": V2, "N": N2, "A": A2, "T": outT, "M": outM}
