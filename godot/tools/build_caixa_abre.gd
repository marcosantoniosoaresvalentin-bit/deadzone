## CAIXA QUE ABRE: a caixa 3D do jogo (assets/items/lootbox.glb, o modelo do usuário) separada em CORPO e TAMPA na
## emenda de verdade dela (a faixa de metal em volta da caixa, entre as cantoneiras de cima e as de baixo), para a
## tampa abrir na dobradiça de trás. Ganha também o que o modelo não tinha (ele é só a casca de fora):
##  - a borda das paredes (metal), onde a tampa encosta;
##  - as paredes por dentro e o fundo (forro de espuma);
##  - o forro da tampa por dentro (espuma de caixa de transporte).
## Saem em assets/items/caixa/: corpo.res e tampa.res (a casca, com a pintura e o metal do modelo) e corpo_dentro.res e
## tampa_dentro.res (0 = borda de metal, 1 = forro; a cor do vértice R é a fundura: 0 na borda, 1 no fundo).
## A tampa fica com a origem na dobradiça: meta "dobradica" = onde a dobradiça fica no corpo (eixo Z).
## Rodar da pasta godot/:  $G --headless --path . -s tools/build_caixa_abre.gd
extends SceneTree

const SRC := "res://assets/items/lootbox.glb"
const OUT := "res://assets/items/caixa/"
const YS := 0.2101          # altura da emenda (entre as cantoneiras da tampa e as do corpo)
const PAREDE := 0.034       # grossura das paredes
const RAIO := 0.016         # canto arredondado por dentro
const FUNDO := -0.262       # o fundo por dentro (por fora a caixa vai até -0.33)
const TETO := 0.27          # o forro da tampa por dentro (por fora a tampa vai até ~0.31)
const ARCO := 5             # pedaços de cada canto arredondado

var V: PackedVector3Array
var N: PackedVector3Array
var T: PackedFloat32Array
var U: PackedVector2Array
# vértices novos (na emenda); índice global = V.size() + i
var cv := PackedVector3Array()
var cn := PackedVector3Array()
var ct := PackedFloat32Array()
var cu := PackedVector2Array()
var _cut := {}
var A := 0.0                # meia largura de dentro (X)
var B := 0.0                # meio comprimento de dentro (Z)

func _initialize() -> void:
	var sc: Node = (load(SRC) as PackedScene).instantiate()
	var mi: MeshInstance3D = _acha_malha(sc)
	var a: Array = mi.mesh.surface_get_arrays(0)
	V = a[Mesh.ARRAY_VERTEX]
	N = a[Mesh.ARRAY_NORMAL]
	T = a[Mesh.ARRAY_TANGENT]
	U = a[Mesh.ARRAY_TEX_UV]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	print("caixa: %d vértices, %d triângulos" % [V.size(), I.size() / 3])
	_confere_ordem(I)
	# ---- corta na emenda ----
	var up := PackedByteArray()
	up.resize(V.size())
	for i in V.size():
		up[i] = 1 if V[i].y >= YS else 0
	var tu := PackedInt32Array()          # triângulos da tampa
	var td := PackedInt32Array()          # triângulos do corpo
	var segs: Array = []                  # pedaços da linha da emenda (pares de vértices novos)
	for f in range(0, I.size(), 3):
		var i0 := I[f]
		var i1 := I[f + 1]
		var i2 := I[f + 2]
		var s := int(up[i0]) + int(up[i1]) + int(up[i2])
		if s == 3:
			tu.append_array([i0, i1, i2])
			continue
		if s == 0:
			td.append_array([i0, i1, i2])
			continue
		# o vértice que ficou sozinho do seu lado vai primeiro (sem mudar o sentido do triângulo)
		var sozinho := 1 if s == 1 else 0
		var aa := i0
		var bb := i1
		var cc := i2
		if int(up[i1]) == sozinho:
			aa = i1; bb = i2; cc = i0
		elif int(up[i2]) == sozinho:
			aa = i2; bb = i0; cc = i1
		var ab := _corte(aa, bb)
		var ac := _corte(aa, cc)
		var so := PackedInt32Array([aa, ab, ac])
		var ou := PackedInt32Array([ab, bb, cc, ab, cc, ac])
		if sozinho == 1:
			tu.append_array(so)
			td.append_array(ou)
		else:
			td.append_array(so)
			tu.append_array(ou)
		segs.append([ab, ac])
	print("emenda: %d vértices novos, %d pedaços de linha" % [cv.size(), segs.size()])
	# ---- a linha da emenda (voltas fechadas, juntando pela posição) ----
	var voltas := _voltas(segs)
	voltas.sort_custom(func(x, y): return absf(_area(x)) > absf(_area(y)))
	for i in voltas.size():
		print("volta %d: %d pontos, área %.4f" % [i, voltas[i].size(), _area(voltas[i])])
	var fora: PackedVector2Array = voltas[0]
	var xmin := 9.0
	var xmax := -9.0
	var zmin := 9.0
	var zmax := -9.0
	for p in fora:
		xmin = minf(xmin, p.x); xmax = maxf(xmax, p.x)
		zmin = minf(zmin, p.y); zmax = maxf(zmax, p.y)
	# paredes de fora (a faixa da emenda, sem contar fivelas e cantoneiras): a mediana do contorno em cada lado
	var fx := _lado(fora, 0, 1.0)
	var bx := _lado(fora, 0, -1.0)
	var lz := _lado(fora, 1, 1.0)
	var rz := _lado(fora, 1, -1.0)
	A = minf(fx, bx) - PAREDE
	B = minf(lz, rz) - PAREDE
	print("contorno x %.4f..%.4f z %.4f..%.4f | paredes x +%.4f -%.4f z +%.4f -%.4f | dentro %.4f x %.4f" % [xmin, xmax, zmin, zmax, fx, bx, lz, rz, A, B])
	var dob := Vector3(-bx, YS, 0.0)          # dobradiça: atrás (lado -X), na altura da emenda
	# ---- corpo (casca separada do lado de dentro: a luz de dentro só acende o lado de dentro) ----
	var corpo := ArrayMesh.new()
	_casca(corpo, td, Vector3.ZERO)
	corpo.set_meta("boca", Vector3(0, YS, 0))
	corpo.set_meta("dentro", Vector3(A, YS - FUNDO, B))
	var corpo_d := ArrayMesh.new()
	_borda(corpo_d, voltas, Vector3.UP, Vector3.ZERO)
	_forro(corpo_d, YS, FUNDO, Vector3.UP, Vector3.ZERO)
	# ---- tampa (origem na dobradiça) ----
	var tampa := ArrayMesh.new()
	_casca(tampa, tu, dob)
	tampa.set_meta("dobradica", dob)
	tampa.set_meta("frente", xmax - dob.x)
	var tampa_d := ArrayMesh.new()
	_borda(tampa_d, voltas, Vector3.DOWN, dob)
	_forro(tampa_d, YS, TETO, Vector3.DOWN, dob)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for par in [[corpo, "corpo"], [corpo_d, "corpo_dentro"], [tampa, "tampa"], [tampa_d, "tampa_dentro"]]:
		print("salvar %s: %d" % [par[1], ResourceSaver.save(par[0], OUT + par[1] + ".res", ResourceSaver.FLAG_COMPRESS)])
	print("dobradiça ", dob, " frente da tampa ", xmax - dob.x)
	sc.free()
	quit()

func _acha_malha(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _acha_malha(c)
		if m:
			return m
	return null

## confere o sentido dos triângulos do modelo (a face da frente no Godot é a de sentido horário)
func _confere_ordem(I: PackedInt32Array) -> void:
	var ok := 0
	var ruim := 0
	for f in range(0, I.size(), 3):
		var a := V[I[f]]
		var g := (V[I[f + 2]] - a).cross(V[I[f + 1]] - a)
		if g.length_squared() < 1e-14:
			continue
		if g.dot(N[I[f]] + N[I[f + 1]] + N[I[f + 2]]) > 0.0:
			ok += 1
		else:
			ruim += 1
	print("sentido dos triângulos: %d certos, %d ao contrário" % [ok, ruim])

## vértice novo no meio da aresta (a, b), na altura da emenda (o mesmo para os dois triângulos da aresta)
func _corte(a: int, b: int) -> int:
	var p := mini(a, b)
	var q := maxi(a, b)
	var key := p * 1000003 + q
	if _cut.has(key):
		return _cut[key]
	var t := clampf((YS - V[p].y) / (V[q].y - V[p].y), 0.0, 1.0)
	var pos := V[p].lerp(V[q], t)
	pos.y = YS
	cv.append(pos)
	cn.append(N[p].lerp(N[q], t).normalized())
	var ta := Vector3(T[p * 4], T[p * 4 + 1], T[p * 4 + 2])
	var tb := Vector3(T[q * 4], T[q * 4 + 1], T[q * 4 + 2])
	var tt := ta.lerp(tb, t).normalized()
	ct.append_array([tt.x, tt.y, tt.z, T[p * 4 + 3]])
	cu.append(U[p].lerp(U[q], t))
	var id := V.size() + cv.size() - 1
	_cut[key] = id
	return id

func _pos(i: int) -> Vector3:
	return V[i] if i < V.size() else cv[i - V.size()]

## junta os pedaços da emenda em voltas fechadas (pela posição: o modelo repete vértices nas costuras da textura)
func _voltas(segs: Array) -> Array:
	var chave := func(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x * 200000.0), roundi(p.z * 200000.0))
	var pts := {}
	var viz := {}
	for s in segs:
		var pa: Vector3 = _pos(s[0])
		var pb: Vector3 = _pos(s[1])
		var ka: Vector2i = chave.call(pa)
		var kb: Vector2i = chave.call(pb)
		if ka == kb:
			continue
		pts[ka] = Vector2(pa.x, pa.z)
		pts[kb] = Vector2(pb.x, pb.z)
		if not viz.has(ka):
			viz[ka] = []
		if not viz.has(kb):
			viz[kb] = []
		if not viz[ka].has(kb):
			viz[ka].append(kb)
		if not viz[kb].has(ka):
			viz[kb].append(ka)
	var visto := {}
	var out: Array = []
	var abertas := 0
	for k0 in viz:
		if visto.has(k0) or viz[k0].size() != 2:
			continue
		var volta := PackedVector2Array()
		var ant = null
		var cur = k0
		var fechou := false
		while true:
			visto[cur] = true
			volta.append(pts[cur])
			var nx = null
			for c in viz[cur]:
				if c != ant:
					nx = c
					break
			if nx == null or viz[cur].size() != 2:
				break
			if nx == k0:
				fechou = true
				break
			if visto.has(nx):
				break
			ant = cur
			cur = nx
		if fechou and volta.size() >= 3:
			out.append(volta)
		else:
			abertas += 1
	var tortos := 0
	for k in viz:
		if viz[k].size() != 2:
			tortos += 1
	print("voltas: %d fechadas, %d abertas, %d pontos sem par" % [out.size(), abertas, tortos])
	return out

func _area(v: PackedVector2Array) -> float:
	var s := 0.0
	for i in v.size():
		var p := v[i]
		var q := v[(i + 1) % v.size()]
		s += p.x * q.y - q.x * p.y
	return s * 0.5

## onde fica a parede de um lado (eixo 0 = x, 1 = z; sinal = qual lado): mediana dos pontos daquele lado
func _lado(v: PackedVector2Array, eixo: int, sinal: float) -> float:
	var vals: Array = []
	for p in v:
		var a := p.x if eixo == 0 else p.y
		var b := p.y if eixo == 0 else p.x
		var lim := 0.3 if eixo == 0 else 0.22       # só o meio do lado (longe dos cantos)
		if a * sinal > 0.2 and absf(b) < lim:
			vals.append(a * sinal)
	vals.sort()
	return vals[vals.size() / 2] if vals.size() > 0 else 0.3

# ---------------- montar as partes ----------------
## casca de fora (do modelo), com os vértices usados renumerados
func _casca(m: ArrayMesh, tri: PackedInt32Array, origem: Vector3) -> void:
	var mapa := {}
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pt := PackedFloat32Array()
	var pu := PackedVector2Array()
	var idx := PackedInt32Array()
	idx.resize(tri.size())
	for j in tri.size():
		var g := tri[j]
		if not mapa.has(g):
			mapa[g] = pv.size()
			if g < V.size():
				pv.append(V[g] - origem)
				pn.append(N[g])
				pt.append_array([T[g * 4], T[g * 4 + 1], T[g * 4 + 2], T[g * 4 + 3]])
				pu.append(U[g])
			else:
				var c := g - V.size()
				pv.append(cv[c] - origem)
				pn.append(cn[c])
				pt.append_array([ct[c * 4], ct[c * 4 + 1], ct[c * 4 + 2], ct[c * 4 + 3]])
				pu.append(cu[c])
		idx[j] = mapa[g]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = pn
	arr[Mesh.ARRAY_TANGENT] = pt
	arr[Mesh.ARRAY_TEX_UV] = pu
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	print("  casca: %d vértices, %d triângulos" % [pv.size(), idx.size() / 3])

## o ponto mais perto na borda de dentro (retângulo de cantos redondos)
func _dentro(p: Vector2) -> Vector2:
	var c := Vector2(clampf(p.x, -(A - RAIO), A - RAIO), clampf(p.y, -(B - RAIO), B - RAIO))
	var d := p - c
	if d.length() < 1e-6:
		return c
	return c + d.normalized() * RAIO

## contorno de dentro, em volta (sentido anti-horário visto de cima), com os cantos redondos
func _contorno_dentro() -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [[Vector2(A - RAIO, B - RAIO), 0.0], [Vector2(-(A - RAIO), B - RAIO), PI * 0.5],
		[Vector2(-(A - RAIO), -(B - RAIO)), PI], [Vector2(A - RAIO, -(B - RAIO)), PI * 1.5]]
	for c in cs:
		for j in ARCO + 1:
			var ang: float = float(c[1]) + PI * 0.5 * j / ARCO
			# x = cos, z = sin: começa em +x e gira para +z
			out.append((c[0] as Vector2) + Vector2(cos(ang), sin(ang)) * RAIO)
	return out

## acerta o sentido do triângulo para a face da frente olhar para n
func _tri(idx: PackedInt32Array, pv: PackedVector3Array, a: int, b: int, c: int, n: Vector3) -> void:
	var g := (pv[c] - pv[a]).cross(pv[b] - pv[a])
	if g.length_squared() < 1e-16:
		return
	if g.dot(n) >= 0.0:
		idx.append_array([a, b, c])
	else:
		idx.append_array([a, c, b])

func _superficie(m: ArrayMesh, pv: PackedVector3Array, pn: PackedVector3Array, pt: PackedFloat32Array, pu: PackedVector2Array, pc: PackedColorArray, idx: PackedInt32Array, nome: String) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = pn
	arr[Mesh.ARRAY_TANGENT] = pt
	arr[Mesh.ARRAY_TEX_UV] = pu
	if pc.size() > 0:
		arr[Mesh.ARRAY_COLOR] = pc
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	print("  %s: %d vértices, %d triângulos" % [nome, pv.size(), idx.size() / 3])

## borda: da linha de fora da emenda até a parede de dentro, plana na altura da emenda (e as voltas pequenas
## da emenda, de fivelas e cantoneiras, fechadas)
func _borda(m: ArrayMesh, voltas: Array, n: Vector3, origem: Vector3) -> void:
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pt := PackedFloat32Array()
	var pu := PackedVector2Array()
	var idx := PackedInt32Array()
	var add := func(p: Vector2) -> int:
		pv.append(Vector3(p.x, YS, p.y) - origem)
		pn.append(n)
		pt.append_array([1.0, 0.0, 0.0, 1.0])
		pu.append(Vector2(p.x, p.y))
		return pv.size() - 1
	var fora: PackedVector2Array = voltas[0]
	var na := fora.size()
	var o0: int = pv.size()
	for p in fora:
		add.call(p)
	var i0: int = pv.size()
	for p in fora:
		add.call(_dentro(p))
	for i in na:
		var j := (i + 1) % na
		_tri(idx, pv, o0 + i, o0 + j, i0 + j, n)
		_tri(idx, pv, o0 + i, i0 + j, i0 + i, n)
	# voltas pequenas: leque a partir do meio
	for k in range(1, voltas.size()):
		var v: PackedVector2Array = voltas[k]
		var mid := Vector2.ZERO
		for p in v:
			mid += p
		mid /= v.size()
		var c: int = add.call(mid)
		var b0: int = pv.size()
		for p in v:
			add.call(p)
		for i in v.size():
			_tri(idx, pv, c, b0 + i, b0 + (i + 1) % v.size(), n)
	_superficie(m, pv, pn, pt, pu, PackedColorArray(), idx, "borda")

## forro: paredes de dentro (de y0 até y1) e o fundo (ou o teto da tampa) em y1; n = para onde a boca olha
func _forro(m: ArrayMesh, y0: float, y1: float, n: Vector3, origem: Vector3) -> void:
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pt := PackedFloat32Array()
	var pu := PackedVector2Array()
	var pc := PackedColorArray()
	var idx := PackedInt32Array()
	var cont := _contorno_dentro()
	var nc := cont.size()
	var per := 0.0
	var base := pv.size()
	for i in nc + 1:
		var p := cont[i % nc]
		if i > 0:
			per += p.distance_to(cont[i - 1])
		var c := Vector2(clampf(p.x, -(A - RAIO), A - RAIO), clampf(p.y, -(B - RAIO), B - RAIO))
		var dn := (c - p).normalized()                 # para dentro
		var nxt := cont[(i + 1) % nc] - p
		var tg := Vector3(nxt.x, 0, nxt.y).normalized()
		for y in [y0, y1]:
			pv.append(Vector3(p.x, y, p.y) - origem)
			pn.append(Vector3(dn.x, 0, dn.y))
			pt.append_array([tg.x, tg.y, tg.z, 1.0])
			pu.append(Vector2(per, y))
			pc.append(Color(0.0 if y == y0 else 1.0, 0, 0))
	for i in nc:
		var a := base + i * 2
		var b := base + (i + 1) * 2
		var dn3: Vector3 = pn[a]
		_tri(idx, pv, a, b, b + 1, dn3)
		_tri(idx, pv, a, b + 1, a + 1, dn3)
	# fundo / teto: leque a partir do meio, olhando para a boca
	var c0 := pv.size()
	pv.append(Vector3(0, y1, 0) - origem)
	pn.append(n)
	pt.append_array([1.0, 0.0, 0.0, 1.0])
	pu.append(Vector2.ZERO)
	pc.append(Color(1, 0, 0))
	var b0 := pv.size()
	for p in cont:
		pv.append(Vector3(p.x, y1, p.y) - origem)
		pn.append(n)
		pt.append_array([1.0, 0.0, 0.0, 1.0])
		pu.append(p)
		pc.append(Color(1, 0, 0))
	for i in nc:
		_tri(idx, pv, c0, b0 + i, b0 + (i + 1) % nc, n)
	_superficie(m, pv, pn, pt, pu, pc, idx, "forro")
