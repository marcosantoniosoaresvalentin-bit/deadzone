## Loot mais leve de longe (roda no computador, não vai no jogo):
##   godot --headless --path . -s res://tools/loot_lod.gd [-- --only=luneta_tat,holo]
## (--only: só os arquivos com esses nomes, os mesmos do relatório; as mochilas prontas são i_mochila1..3)
## Os modelos do chão (armas, caixas de munição, granadas, kits, lunetas, mochilas) têm de 3 mil a 24 mil
## triângulos e não tinham níveis de detalhe: um item a 40 m custava o mesmo que um do lado (numa rua de cidade o
## loot era 1/4 de tudo que o celular desenhava). Aqui cada parte (superfície) de cada modelo ganha níveis:
##  1. perto: os níveis do próprio Godot na malha original (guardam as emendas de UV e as cores das peças);
##  2. longe: a malha soldada só pela posição é simplificada pelo Godot (as emendas não seguram mais) e cada canto
##     de cada triângulo que sobra usa um vértice ORIGINAL naquela posição, de preferência da mesma ilha (pedaço
##     ligado) dos outros dois cantos. Nenhum vértice novo: todos os canais (cor das peças que o shader da arma
##     anima, UV2, tangente) continuam iguais e de perto o modelo é exatamente o mesmo;
##  3. D_PERTO segura cada nível até uma distância mínima na qualidade Baixa (Média e Alta trocam 3x e 8x mais
##     longe); quem escolhe o nível é o Godot (mesh_lod_threshold por qualidade, scripts/distancias.gd).
## As mochilas (montadas no jogo por mochila.gd) passam a sair prontas em assets/baked/i_mochilaN.res.
## Rodar de novo refaz a partir do original (os níveis antigos são ignorados; o modelo não muda).
extends SceneTree

const DZModels = preload("res://scripts/models.gd")
const DZItems = preload("res://scripts/items.gd")

const Q := 10000.0          # solda: mesma posição até 0,1 mm
const MIN_TRIS := 12        # nível mais leve de cada parte
const MIN_F := 0.01         # nem abaixo disso do original
const BAIXA := 117.0        # distância (m) da troca na Baixa = chave x isso (6 px em 2400 de largura, câmera de 75 graus)
const D_PERTO := 2.5        # nível com fração f dos triângulos: só depois de D_PERTO / sqrt(f) metros (Baixa)
const REDUZ := 0.7          # cada nível tem no máximo isso dos triângulos do anterior
## os níveis da malha soldada podem esticar a textura nas emendas: só depois de D_SOLDA metros (Baixa); perto ficam
## os do Godot, que guardam as emendas
const D_SOLDA := 6.0
## formato a manter ao refazer a superfície: atributos comprimidos e formatos dos canais extras
const KEEP_FLAGS := (1 << 29) | (0xFFF << 13)

var _par := PackedInt32Array()
var tot := {"antes": 0, "longe": 0, "arquivos": 0}
var only := []

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	var files := {}
	for id in DZModels.OWN_GUNS:
		files[String(DZModels.OWN_GUNS[id][0])] = String(id)
	files[DZModels.HOLO_RES] = "holo"
	for k in ["luneta2", "luneta3", "luneta4", "luneta6", "luneta8", "luneta_tat"]:
		files[DZModels.LUNETA_RES % k] = k
	# mochilas: montadas como no jogo (sem os prontos) e salvas prontas
	DZModels.no_baked = true
	for lv in [1, 2, 3]:
		var key := "mochila%d" % lv
		if not only.is_empty() and not ("i_" + key in only):
			continue
		var mm: ArrayMesh = DZModels.item(key)
		var path := "res://assets/baked/i_%s.res" % key
		if ResourceSaver.save(mm, path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("não salvou " + path)
			continue
		files[path] = key
	DZModels.no_baked = false
	for f in DirAccess.get_files_at("res://assets/baked"):
		if f.begins_with("i_") and f.ends_with(".res"):
			files["res://assets/baked/" + f] = f.get_basename()
	for p in files:
		if ResourceLoader.exists(p) and (only.is_empty() or files[p] in only):
			_arquivo(p, files[p])
	print("loot: %d arquivos, %d triângulos; no nível mais leve %d (%d s)" % [tot.arquivos, tot.antes, tot.longe, (Time.get_ticks_msec() - t0) / 1000])
	quit()

func _arquivo(path: String, nome: String) -> void:
	var m: ArrayMesh = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if m == null:
		push_error("não abriu " + path)
		return
	if nome.begins_with("i_ammo"):
		m = _junta(m)
	var out := ArrayMesh.new()
	out.resource_name = m.resource_name
	out.custom_aabb = m.custom_aabb
	out.blend_shape_mode = m.blend_shape_mode
	for k in m.get_meta_list():
		out.set_meta(k, m.get_meta(k))
	var desc := []
	for s in m.get_surface_count():
		var A := m.surface_get_arrays(s)
		var r := _niveis(A)
		out.add_surface_from_arrays(m.surface_get_primitive_type(s), A, m.surface_get_blend_shape_arrays(s), r.lods,
			m.surface_get_format(s) & KEEP_FLAGS)
		var ns := out.get_surface_count() - 1
		out.surface_set_material(ns, m.surface_get_material(s))
		if m.surface_get_name(s) != "":
			out.surface_set_name(ns, m.surface_get_name(s))
		desc.append(String(r.desc))
	if ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("não salvou " + path)
		return
	tot.arquivos += 1
	print("%-22s %s" % [nome, " | ".join(desc)])

## caixa de munição (o item mais comum do chão: vem 1 ou 2 com cada arma): eram 5 partes (papelão, papelão escuro,
## etiqueta, latão e cobre) = 5 chamadas de desenho por caixa. As partes de material parecido (só a cor muda) viram
## uma só, com a cor em cada vértice: 2 chamadas (3 na de calibre 12, que tem o cartucho de plástico)
func _junta(m: ArrayMesh) -> ArrayMesh:
	var grupos := []
	for s in m.get_surface_count():
		var mat := m.surface_get_material(s) as StandardMaterial3D
		var ok := mat != null and mat.albedo_texture == null and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
			and not mat.vertex_color_use_as_albedo and m.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES
		var achou := false
		if ok:
			for g in grupos:
				var gm := m.surface_get_material(int(g[0])) as StandardMaterial3D
				if g.size() > 0 and bool(g[-1] != -1) and gm and absf(gm.metallic - mat.metallic) <= 0.15 \
						and absf(gm.roughness - mat.roughness) <= 0.2 and gm.shading_mode == mat.shading_mode \
						and (m.surface_get_format(int(g[0])) & 0xFF) == (m.surface_get_format(s) & 0xFF) \
						and gm.albedo_texture == null and not gm.vertex_color_use_as_albedo:
					g.append(s)
					achou = true
					break
		if not achou:
			grupos.append([s] if ok else [s, -1])
	var n_antes := m.get_surface_count()
	var out := ArrayMesh.new()
	out.resource_name = m.resource_name
	for g in grupos:
		var ss: Array = g.filter(func(x): return x >= 0)
		if ss.size() == 1:
			var s0: int = ss[0]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s0), [], {}, m.surface_get_format(s0) & KEEP_FLAGS)
			out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s0))
			continue
		var A := []
		A.resize(Mesh.ARRAY_MAX)
		var P := PackedVector3Array()
		var N := PackedVector3Array()
		var T := PackedFloat32Array()
		var UV := PackedVector2Array()
		var C := PackedColorArray()
		var I := PackedInt32Array()
		var met := 0.0
		var rug := 0.0
		for s in ss:
			var B := m.surface_get_arrays(s)
			var mat := m.surface_get_material(s) as StandardMaterial3D
			var base := P.size()
			var bp: PackedVector3Array = B[Mesh.ARRAY_VERTEX]
			P.append_array(bp)
			if B[Mesh.ARRAY_NORMAL] != null:
				N.append_array(B[Mesh.ARRAY_NORMAL])
			if B[Mesh.ARRAY_TANGENT] != null:
				T.append_array(B[Mesh.ARRAY_TANGENT])
			if B[Mesh.ARRAY_TEX_UV] != null:
				UV.append_array(B[Mesh.ARRAY_TEX_UV])
			for i in bp.size():
				C.append(mat.albedo_color)
			var bi: PackedInt32Array = B[Mesh.ARRAY_INDEX] if B[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(bp.size()))
			for i in bi:
				I.append(base + i)
			met += mat.metallic / ss.size()
			rug += mat.roughness / ss.size()
		A[Mesh.ARRAY_VERTEX] = P
		if N.size() == P.size():
			A[Mesh.ARRAY_NORMAL] = N
		if T.size() == P.size() * 4:
			A[Mesh.ARRAY_TANGENT] = T
		if UV.size() == P.size():
			A[Mesh.ARRAY_TEX_UV] = UV
		A[Mesh.ARRAY_COLOR] = C
		A[Mesh.ARRAY_INDEX] = I
		var nm := (m.surface_get_material(int(ss[0])) as StandardMaterial3D).duplicate() as StandardMaterial3D
		nm.albedo_color = Color.WHITE
		nm.vertex_color_use_as_albedo = true
		nm.vertex_color_is_srgb = true        # a cor do vértice é a albedo_color de antes (sRGB)
		nm.metallic = met
		nm.roughness = rug
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A, [], {}, m.surface_get_format(int(ss[0])) & KEEP_FLAGS)
		out.surface_set_material(out.get_surface_count() - 1, nm)
	print("   %s: %d partes -> %d" % [m.resource_path.get_file(), n_antes, out.get_surface_count()])
	return out

func _raiz(x: int) -> int:
	var r := x
	while _par[r] != r:
		r = _par[r]
	while _par[x] != r:
		var nx := _par[x]
		_par[x] = r
		x = nx
	return r

func _d_min(f: float) -> float:
	return D_PERTO / sqrt(maxf(f, 1e-4))

## níveis de uma superfície: {"lods": {chave: índices}, "desc": texto}
func _niveis(A: Array) -> Dictionary:
	var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
	if A[Mesh.ARRAY_INDEX] == null:
		return {"lods": {}, "desc": "sem índices"}
	var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
	var N: PackedVector3Array = A[Mesh.ARRAY_NORMAL] if A[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var nv := P.size()
	var nt := I.size() / 3
	if nt < 40:
		return {"lods": {}, "desc": "%d (pequena)" % nt}
	# ---- 1) perto: níveis do Godot na malha original
	var perto := []
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, A)
	im.generate_lods(25.0, 60.0, [])
	if (im.get_surface_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == nv:
		for l in im.get_surface_lod_count(0):
			perto.append([im.get_surface_lod_size(0, l), im.get_surface_lod_indices(0, l)])
	# ---- 2) solda pela posição
	var wid := PackedInt32Array()
	wid.resize(nv)
	var mapa := {}
	var WP := PackedVector3Array()
	for i in nv:
		var p := P[i]
		var k := Vector3i(roundi(p.x * Q), roundi(p.y * Q), roundi(p.z * Q))
		var w: int = mapa.get(k, -1)
		if w < 0:
			w = WP.size()
			mapa[k] = w
			WP.append(p)
		wid[i] = w
	var nw := WP.size()
	var ini := PackedInt32Array()          # vértices originais de cada posição: lst[ini[w] .. ini[w+1]-1]
	ini.resize(nw + 1)
	for i in nv:
		ini[wid[i] + 1] += 1
	for w in nw:
		ini[w + 1] += ini[w]
	var lst := PackedInt32Array()
	lst.resize(nv)
	var cur := ini.duplicate()
	for i in nv:
		lst[cur[wid[i]]] = i
		cur[wid[i]] += 1
	# ilhas (triângulos ligados por vértice em comum) e a área de cada uma
	_par.resize(nv)
	for i in nv:
		_par[i] = i
	for t in nt:
		var a := _raiz(I[t * 3])
		var b := _raiz(I[t * 3 + 1])
		_par[b] = a
		_par[_raiz(I[t * 3 + 2])] = a
	var isl := PackedInt32Array()
	isl.resize(nv)
	for i in nv:
		isl[i] = _raiz(i)
	var area := PackedFloat32Array()
	area.resize(nv)
	for t in nt:
		var a := I[t * 3]
		area[isl[a]] += (P[I[t * 3 + 1]] - P[a]).cross(P[I[t * 3 + 2]] - P[a]).length() * 0.5
	# lado da face (no Godot a frente é horária): confere com as normais
	var sg := 1.0
	if not N.is_empty():
		var lado := 0.0
		for t in mini(nt, 4000):
			var a := I[t * 3]
			lado += (P[I[t * 3 + 1]] - P[a]).cross(P[I[t * 3 + 2]] - P[a]).dot(N[a] + N[I[t * 3 + 1]] + N[I[t * 3 + 2]])
		sg = -1.0 if lado < 0.0 else 1.0
	# ---- 3) malha soldada (posição + normal suave) e os níveis do Godot nela
	var WT := PackedInt32Array()
	var WN := PackedVector3Array()
	WN.resize(nw)
	for t in nt:
		var a := wid[I[t * 3]]
		var b := wid[I[t * 3 + 1]]
		var c := wid[I[t * 3 + 2]]
		if a == b or b == c or a == c:
			continue
		WT.append(a)
		WT.append(b)
		WT.append(c)
		var fn := (WP[b] - WP[a]).cross(WP[c] - WP[a]) * sg
		WN[a] += fn
		WN[b] += fn
		WN[c] += fn
	for w in nw:
		WN[w] = WN[w].normalized() if WN[w].length_squared() > 1e-20 else Vector3.UP
	var B := []
	B.resize(Mesh.ARRAY_MAX)
	B[Mesh.ARRAY_VERTEX] = WP
	B[Mesh.ARRAY_NORMAL] = WN
	B[Mesh.ARRAY_INDEX] = WT
	var iw := ImporterMesh.new()
	iw.add_surface(Mesh.PRIMITIVE_TRIANGLES, B)
	iw.generate_lods(25.0, 60.0, [])
	var longe := []
	for l in iw.get_surface_lod_count(0):
		longe.append([iw.get_surface_lod_size(0, l), iw.get_surface_lod_indices(0, l)])
	# ---- 4) candidatos dos dois tipos (o erro de cada um é o que o Godot mediu ao simplificar)
	var ctx := {"WP": WP, "ini": ini, "lst": lst, "isl": isl, "area": area, "N": N, "sg": sg}
	var piso := maxf(MIN_TRIS, nt * MIN_F)
	var c_perto := []
	var c_todos := []
	for L in perto:
		var tris: int = (L[1] as PackedInt32Array).size() / 3
		if tris <= nt * REDUZ and tris >= piso:
			c_perto.append([tris, float(L[0]), L[1], ""])
	c_todos.append_array(c_perto)
	for L in longe:
		var src: PackedInt32Array = L[1]
		if src.size() / 3 > nt * REDUZ or src.size() / 3 < piso:
			continue
		var idx := _nivel_longe(src, ctx)
		var tris := idx.size() / 3
		if tris <= nt * REDUZ and tris >= piso:
			c_todos.append([tris, float(L[0]), idx, "*"])
	# ---- 5) do mais pesado ao mais leve, menos triângulos a cada um e a chave (distância) sempre crescendo:
	# até D_SOLDA só os níveis do Godot (guardam as emendas); dali em diante os dois tipos
	var ch := {"lods": {}, "k": 0.0, "t": nt, "desc": ["%d" % nt]}
	for cd in _bons(c_perto):
		if _chave(cd, nt, ch) >= D_SOLDA / BAIXA:
			break
		_poe(cd, nt, ch)
	var resto := c_todos.filter(func(cd): return int(cd[0]) <= int(ch.t) * REDUZ)
	for cd in _bons(resto):
		_poe(cd, nt, ch)
	var lods: Dictionary = ch.lods
	var ult_t: int = ch.t
	var desc: Array = ch.desc
	tot.antes += nt
	tot.longe += ult_t
	return {"lods": lods, "desc": " ".join(desc)}

## só quem não perde para outro: outro com menos triângulos e erro menor ou igual o substitui (um nível que
## arrancou uma peça grande cedo sai da lista). Volta do mais pesado ao mais leve
func _bons(cands: Array) -> Array:
	var cs := cands.duplicate()
	cs.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	var out := []
	var menor := INF
	for cd in cs:
		if float(cd[1]) < menor:
			out.append(cd)
			menor = float(cd[1])
	out.reverse()
	return out

## chave (distância do nível / BAIXA) se ele entrasse agora na cadeia
func _chave(cd: Array, nt: int, ch: Dictionary) -> float:
	var k := maxf(maxf(float(cd[1]), _d_min(float(cd[0]) / nt) / BAIXA), float(ch.k) * 1.15)
	if cd[3] == "*":
		k = maxf(k, D_SOLDA / BAIXA)
	return k

func _poe(cd: Array, nt: int, ch: Dictionary) -> void:
	var tris: int = cd[0]
	if tris > int(ch.t) * REDUZ:
		return
	var k := _chave(cd, nt, ch)
	(ch.lods as Dictionary)[k] = cd[2]
	(ch.desc as Array).append("%d%s@%.1fm" % [tris, cd[3], k * BAIXA])
	ch.k = k
	ch.t = tris

## índices de um nível de longe (feito na malha soldada) em vértices ORIGINAIS desta malha: os três cantos da
## mesma ilha quando ela existe (textura e cor certas); senão, em cada posição, o vértice com a normal mais
## parecida com a do triângulo
func _nivel_longe(src: PackedInt32Array, c: Dictionary) -> PackedInt32Array:
	var WP: PackedVector3Array = c.WP
	var ini: PackedInt32Array = c.ini
	var lst: PackedInt32Array = c.lst
	var isl: PackedInt32Array = c.isl
	var area: PackedFloat32Array = c.area
	var N: PackedVector3Array = c.N
	var sg: float = c.sg
	var out := PackedInt32Array()
	for t in src.size() / 3:
		var w := [src[t * 3], src[t * 3 + 1], src[t * 3 + 2]]
		var fn: Vector3 = (WP[w[1]] - WP[w[0]]).cross(WP[w[2]] - WP[w[0]]) * sg
		if fn.length_squared() < 1e-16:
			continue
		fn = fn.normalized()
		var esc := [-1, -1, -1]
		var melhor := -1.0
		for j0 in range(ini[w[0]], ini[w[0] + 1]):
			var v0 := lst[j0]
			var r := isl[v0]
			if area[r] <= melhor:
				continue
			var v1 := _canto(w[1], r, ini, lst, isl)
			if v1 < 0:
				continue
			var v2 := _canto(w[2], r, ini, lst, isl)
			if v2 < 0:
				continue
			melhor = area[r]
			esc = [v0, v1, v2]
		if esc[0] < 0:
			for k in 3:
				var bv := lst[ini[w[k]]]
				if not N.is_empty():
					var bd := -2.0
					for j in range(ini[w[k]], ini[w[k] + 1]):
						var d := N[lst[j]].dot(fn)
						if d > bd:
							bd = d
							bv = lst[j]
				esc[k] = bv
		out.append(int(esc[0]))
		out.append(int(esc[1]))
		out.append(int(esc[2]))
	return out

## vértice original da posição w que está na ilha r (ou -1)
func _canto(w: int, r: int, ini: PackedInt32Array, lst: PackedInt32Array, isl: PackedInt32Array) -> int:
	for j in range(ini[w], ini[w + 1]):
		if isl[lst[j]] == r:
			return lst[j]
	return -1
