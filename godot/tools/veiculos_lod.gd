## Veículos mais leves de longe para celular fraco (roda no computador, não vai no jogo):
##   godot --headless --path . -s res://tools/veiculos_lod.gd
## Os modelos dos veículos (buggy, helicóptero, moto, ultraleve) têm 20 a 87 mil triângulos e textura em atlas
## picado (milhares de ilhas de UV). O LOD do próprio Godot não mexe nas emendas de UV, então nesses modelos ele
## para com metade dos triângulos (na moto não tira nada) e um buggy a 500 m custava o mesmo que um do lado.
## Aqui cada malha ganha níveis de longe:
##  1. perto: o original; depois, os níveis do próprio Godot (guardam as emendas) quando servem;
##  2. longe: a malha soldada só pela posição (sem emendas) é simplificada pelo Godot. Cada triângulo que sobra
##     usa a ilha de UV que os três cantos têm em comum (textura certa) ou, sem ilha comum, vira uma cor só: os
##     três cantos apontam para o mesmo ponto da textura, o de cor mais parecida com a dos cantos (de longe o
##     triângulo é menor que um ponto da tela). As skins continuam valendo (usam a mesma malha e UV);
##  3. as quinas ficam vivas (acima de QUINA graus fica a normal da face) e os vértices novos vão no fim da malha:
##     de perto o desenho é exatamente o de antes (mesmos vértices e índices).
## A troca de nível é a do Godot (mesh_lod_threshold do main.gd por qualidade). D_PERTO segura cada nível até uma
## distância mínima na qualidade Baixa (Média e Alta trocam 3x e 8x mais longe), mais longe quanto menos
## triângulos ele tem. Buggy e helicóptero vêm de .glb: as malhas novas ficam em assets/vehicles/lod/ e
## veh_parts.gd troca na montagem. Moto e ultraleve são .res e mudam no lugar (guardam quantos vértices eram, então
## rodar de novo refaz a partir do original).
extends SceneTree

const DIR := "res://assets/vehicles/lod/"
const GLB := {"buggy": ["corpo"], "helicopter": ["corpo", "main_rotor", "back_fan"]}
## rodas do buggy em duas peças (o tiro fura o pneu e o carro anda só no aro, buggy.gd): cada triângulo vai pelo
## raio a partir do eixo (eixo em X): o pneu (borracha) de PNEU_R para fora, o aro (roda de metal) para dentro.
## Saem "buggy_pneu_<roda>.res" e "buggy_aro_<roda>.res" e o
## pneu solto do chão (item "pneu", deitado, base no y = 0) em assets/items/pneu.res.
## Só as rodas: godot --headless --path . -s res://tools/veiculos_lod.gd -- --pneus
const RODAS := ["roda_fe", "roda_fd", "roda_te", "roda_td"]
const PNEU_R := 0.245       # o anel parafusado do aro vai até ~0,245 m; dali para fora é borracha
const PNEU_ITEM := "res://assets/items/pneu.res"
const RES := ["moto_body", "moto_rf", "moto_rt", "moto_steer", "glider_body", "glider_prop"]
const Q := 10000.0          # solda: mesma posição até 0,1 mm
const QUINA := 50.0         # graus entre a face e a normal suave para virar quina
const MIN_TRIS := 60        # nível mais leve
const MIN_F := 0.05         # nem abaixo disso do original: mais leve que isso as peças finas (santantônio, rodas da
                            # moto, tubos do ultraleve) somem e o veículo ficava menos visível de longe
const BAIXA := 128.6        # distância (m) da troca na qualidade Baixa = chave x isso (6 px em 2400 de largura)
const D_PERTO := 25.0       # nível com fração f dos triângulos: só depois de D_PERTO / sqrt(f) metros (Baixa)
const REDUZ := 0.8          # cada nível tem no máximo isso dos triângulos do anterior
const REUSA := 0.9          # canto na ilha comum com a normal original até ~25 graus da nova: usa o vértice original

var _par := PackedInt32Array()
var log_tot := {"antes": 0, "longe": 0}

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var so_pneus := OS.get_cmdline_user_args().has("--pneus")
	for g in GLB:
		var root: Node = (load("res://assets/vehicles/%s.glb" % g) as PackedScene).instantiate()
		for nm in GLB[g]:
			if so_pneus:
				break
			var mi := root.find_child(nm, true, false) as MeshInstance3D
			if mi == null:
				push_error("sem a peça %s em %s.glb" % [nm, g])
				continue
			var m := _faz(mi.mesh, "%s:%s" % [g, nm])
			ResourceSaver.save(m, DIR + "%s_%s.res" % [g, nm], ResourceSaver.FLAG_COMPRESS)
		if g == "buggy":
			_pneus(root)
		root.free()
	if so_pneus:
		print("rodas: %d triângulos; no nível mais leve %d (%d s)" % [log_tot.antes, log_tot.longe, (Time.get_ticks_msec() - t0) / 1000])
		quit()
		return
	for r in RES:
		var p := "res://assets/vehicles/%s.res" % r
		var m := _faz(load(p), r)
		ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
	print("veículos: %d triângulos; no nível mais leve %d (%d s)" % [log_tot.antes, log_tot.longe, (Time.get_ticks_msec() - t0) / 1000])
	quit()

## rodas do buggy: aro e pneu de cada uma (com os níveis de longe) e o pneu solto do chão. A roda é uma malha só
## (o pneu é uma casca em U em volta do aro), então o corte é um círculo no plano da roda, com centro no anel
## parafusado do aro, que divide os triângulos no meio. O aro ganha um tambor de metal no raio do corte (por fora e
## por dentro: a roda furada rola nele) e o pneu solto, a borracha de dentro (senão dava para ver o oco dele)
func _pneus(root: Node) -> void:
	for nm in RODAS:
		var mi := root.find_child(nm, true, false) as MeshInstance3D
		if mi == null:
			push_error("sem a peça %s em buggy.glb" % nm)
			continue
		var A: Array = mi.mesh.surface_get_arrays(0)
		for k in [Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			A[k] = null
		var mat: Material = mi.mesh.surface_get_material(0)
		var img := _albedo(mat)
		var c := _centro_aro(A, img)
		var C := _corta_circulo(A, c, PNEU_R)
		var aro: Array = C.dentro
		var pneu: Array = C.fora
		var xs: Vector2 = C.xs
		var uv_metal := _uv_tipico(A, img, 0.2, PNEU_R, true)
		var uv_borr := _uv_tipico(A, img, PNEU_R + 0.01, 0.33, false)
		_faixa(aro, c, PNEU_R, xs, uv_metal, 1.0)
		_faixa(aro, c, PNEU_R, xs, uv_metal, -1.0)
		print("%s: centro do aro (%.4f, %.4f), bordas do corte em x %.3f e %.3f" % [nm, c.x, c.y, xs.x, xs.y])
		for k in 2:
			var parte: Array = pneu if k == 1 else aro
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parte)
			m.surface_set_material(0, mat)
			var peca: String = ["aro", "pneu"][k]
			ResourceSaver.save(_faz(m, "buggy:%s:%s" % [nm, peca]), DIR + "buggy_%s_%s.res" % [peca, nm.substr(5)], ResourceSaver.FLAG_COMPRESS)
		if nm == "roda_fe":
			var item := pneu.duplicate()
			_faixa(item, c, PNEU_R, xs, uv_borr, -1.0)
			_pneu_item(item, mat)

## centro (y, z) do anel parafusado do aro: círculo que passa mais perto dos vértices claros de lado entre 0,19 m
## e o corte (Kasa: x² + y² = a x + b y + c)
func _centro_aro(A: Array, img: Image) -> Vector2:
	var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
	var UV: PackedVector2Array = A[Mesh.ARRAY_TEX_UV]
	var N: PackedVector3Array = A[Mesh.ARRAY_NORMAL]
	var M := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	var r := [0.0, 0.0, 0.0]
	var n := 0
	for i in P.size():
		var q := Vector2(P[i].y, P[i].z)
		if q.length() < 0.19 or q.length() > PNEU_R or absf(N[i].x) < 0.6:
			continue
		if img:
			var cor := _amostra(img, UV[i])
			if (cor.x + cor.y + cor.z) / 3.0 < 0.2:
				continue
		var v := [q.x, q.y, 1.0]
		var z := q.length_squared()
		for a in 3:
			for b in 3:
				M[a][b] += float(v[a]) * float(v[b])
			r[a] += float(v[a]) * z
		n += 1
	if n < 20:
		return Vector2.ZERO
	var s: Array = preload("res://scripts/veh_parts.gd")._solve3(M, r)
	var c := Vector2(float(s[0]) * 0.5, float(s[1]) * 0.5)
	return c if c.length() < 0.03 else Vector2.ZERO

## divide os triângulos no círculo |(y, z) - c| = R: {"dentro": arrays, "fora": arrays, "xs": x das duas bordas}
## (os pontos novos ficam na aresta cortada, com normal, uv e tangente misturadas; a mesma aresta usa o mesmo ponto)
func _corta_circulo(A: Array, c: Vector2, R: float) -> Dictionary:
	var P: PackedVector3Array = (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var N: PackedVector3Array = (A[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var UV: PackedVector2Array = (A[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate()
	var tem_t: bool = A[Mesh.ARRAY_TANGENT] != null
	var TG := PackedFloat32Array()
	if tem_t:
		TG = (A[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
	var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
	var nv := P.size()
	var ins := PackedByteArray()
	ins.resize(nv)
	for i in nv:
		ins[i] = 1 if Vector2(P[i].y - c.x, P[i].z - c.y).length() < R else 0
	var corte := {}
	var xs_neg := PackedFloat32Array()
	var xs_pos := PackedFloat32Array()
	var dentro := PackedInt32Array()
	var fora := PackedInt32Array()
	for t in I.size() / 3:
		var v := [I[t * 3], I[t * 3 + 1], I[t * 3 + 2]]
		var n_in: int = ins[v[0]] + ins[v[1]] + ins[v[2]]
		if n_in == 3:
			dentro.append_array(PackedInt32Array(v))
			continue
		if n_in == 0:
			fora.append_array(PackedInt32Array(v))
			continue
		var pin := []
		var pout := []
		for k in 3:
			var a: int = v[k]
			var b: int = v[(k + 1) % 3]
			if ins[a] == 1:
				pin.append(a)
			else:
				pout.append(a)
			if ins[a] == ins[b]:
				continue
			var lo := mini(a, b)
			var hi := maxi(a, b)
			var key := lo * nv + hi
			var x: int = corte.get(key, -1)
			if x < 0:
				var qa := Vector2(P[lo].y - c.x, P[lo].z - c.y)
				var d := Vector2(P[hi].y - P[lo].y, P[hi].z - P[lo].z)
				var AA := d.dot(d)
				var BB := qa.dot(d)
				var CC := qa.dot(qa) - R * R
				var sq := sqrt(maxf(BB * BB - AA * CC, 0.0))
				var t1 := (-BB + sq) / AA
				var tt := t1 if t1 >= -1e-5 and t1 <= 1.0 + 1e-5 else (-BB - sq) / AA
				tt = clampf(tt, 0.0, 1.0)
				x = P.size()
				P.append(P[lo].lerp(P[hi], tt))
				N.append(N[lo].lerp(N[hi], tt).normalized())
				UV.append(UV[lo].lerp(UV[hi], tt))
				if tem_t:
					var ta := Vector3(TG[lo * 4], TG[lo * 4 + 1], TG[lo * 4 + 2])
					var tb := Vector3(TG[hi * 4], TG[hi * 4 + 1], TG[hi * 4 + 2])
					var tn := ta.lerp(tb, tt).normalized()
					TG.append_array(PackedFloat32Array([tn.x, tn.y, tn.z, TG[lo * 4 + 3]]))
				corte[key] = x
				if P[x].x < 0.0:
					xs_neg.append(P[x].x)
				else:
					xs_pos.append(P[x].x)
			pin.append(x)
			pout.append(x)
		for j in range(1, pin.size() - 1):
			dentro.append_array(PackedInt32Array([pin[0], pin[j], pin[j + 1]]))
		for j in range(1, pout.size() - 1):
			fora.append_array(PackedInt32Array([pout[0], pout[j], pout[j + 1]]))
	var B := A.duplicate()
	B[Mesh.ARRAY_VERTEX] = P
	B[Mesh.ARRAY_NORMAL] = N
	B[Mesh.ARRAY_TEX_UV] = UV
	if tem_t:
		B[Mesh.ARRAY_TANGENT] = TG
	xs_neg.sort()
	xs_pos.sort()
	var xs := Vector2(xs_neg[xs_neg.size() / 2] if xs_neg.size() > 0 else -0.16, xs_pos[xs_pos.size() / 2] if xs_pos.size() > 0 else 0.16)
	return {"dentro": _so_tris(B, dentro), "fora": _so_tris(B, fora), "xs": xs}

## uv de um ponto de cor típica dos lados da roda entre os raios r0 e r1 (claros: só o metal do anel do aro): o
## centro do triângulo de brilho mais perto da mediana
func _uv_tipico(A: Array, img: Image, r0: float, r1: float, claros: bool) -> Vector2:
	var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
	var UV: PackedVector2Array = A[Mesh.ARRAY_TEX_UV]
	var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
	var cand := []
	for t in I.size() / 3:
		var a := I[t * 3]
		var b := I[t * 3 + 1]
		var d := I[t * 3 + 2]
		var cen := (P[a] + P[b] + P[d]) / 3.0
		var rr := Vector2(cen.y, cen.z).length()
		var n := (P[b] - P[a]).cross(P[d] - P[a])
		if rr < r0 or rr > r1 or n.length_squared() < 1e-14 or absf(n.normalized().x) < 0.6:
			continue
		var uv := (UV[a] + UV[b] + UV[d]) / 3.0
		var cor := _amostra(img, uv) if img else Vector3.ONE * 0.2
		var br := (cor.x + cor.y + cor.z) / 3.0
		if claros and br < 0.2:
			continue
		cand.append([br, uv])
	if cand.is_empty():
		return UV[0]
	cand.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
	return cand[cand.size() / 2][1]

const FAIXA_SEG := 48
## cilindro no raio r (centro c no plano y, z) entre x = xs.x e xs.y, virado para fora (sentido 1) ou para dentro
## (-1), de uma cor só (todos os pontos no mesmo uv)
func _faixa(B: Array, c: Vector2, r: float, xs: Vector2, uv: Vector2, sentido: float) -> void:
	var P: PackedVector3Array = B[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = B[Mesh.ARRAY_NORMAL]
	var UV: PackedVector2Array = B[Mesh.ARRAY_TEX_UV]
	var tem_t: bool = B[Mesh.ARRAY_TANGENT] != null
	var TG := PackedFloat32Array()
	if tem_t:
		TG = B[Mesh.ARRAY_TANGENT]
	var I: PackedInt32Array = B[Mesh.ARRAY_INDEX]
	var base := P.size()
	for k in FAIXA_SEG:
		var ang := TAU * k / FAIXA_SEG
		var dir := Vector3(0, cos(ang), sin(ang))
		for x in [xs.x, xs.y]:
			P.append(Vector3(x, c.x + dir.y * r, c.y + dir.z * r))
			N.append(dir * sentido)
			UV.append(uv)
			if tem_t:
				TG.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
	for k in FAIXA_SEG:
		var a0 := base + k * 2
		var b0 := base + ((k + 1) % FAIXA_SEG) * 2
		for tri in [[a0, a0 + 1, b0], [b0, a0 + 1, b0 + 1]]:
			var p0 := P[tri[0]]
			var p1 := P[tri[1]]
			var p2 := P[tri[2]]
			# frente do Godot é horária: (b - a) x (c - a) aponta para o lado de trás
			if (p1 - p0).cross(p2 - p0).dot(N[tri[0]]) > 0.0:
				I.append_array(PackedInt32Array([tri[0], tri[2], tri[1]]))
			else:
				I.append_array(PackedInt32Array([tri[0], tri[1], tri[2]]))
	B[Mesh.ARRAY_VERTEX] = P
	B[Mesh.ARRAY_NORMAL] = N
	B[Mesh.ARRAY_TEX_UV] = UV
	if tem_t:
		B[Mesh.ARRAY_TANGENT] = TG
	B[Mesh.ARRAY_INDEX] = I

## só os triângulos dados, com os vértices que eles usam (todos os canais) renumerados
func _so_tris(A: Array, I: PackedInt32Array) -> Array:
	var nv: int = (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var novo := PackedInt32Array()
	novo.resize(nv)
	novo.fill(-1)
	var usa := PackedInt32Array()
	var I2 := PackedInt32Array()
	I2.resize(I.size())
	for j in I.size():
		var v := I[j]
		if novo[v] < 0:
			novo[v] = usa.size()
			usa.append(v)
		I2[j] = novo[v]
	var B := []
	B.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if k == Mesh.ARRAY_INDEX or A[k] == null:
			continue
		var src = A[k]
		var per: int = src.size() / nv
		var dst = src.duplicate()
		dst.resize(usa.size() * per)
		for j in usa.size():
			for q in per:
				dst[j * per + q] = src[usa[j] * per + q]
		B[k] = dst
	B[Mesh.ARRAY_INDEX] = I2
	return B

## pneu solto do chão: deitado (o eixo da roda em pé), centrado, encostando no chão no y = 0
func _pneu_item(A: Array, mat: Material) -> void:
	var b := Basis(Vector3(0, 0, 1), PI * 0.5)            # eixo X da roda vira o Y
	var P: PackedVector3Array = (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := -lo
	for i in P.size():
		P[i] = b * P[i]
		lo = lo.min(P[i])
		hi = hi.max(P[i])
	var off := Vector3(-(lo.x + hi.x) * 0.5, -lo.y, -(lo.z + hi.z) * 0.5)
	for i in P.size():
		P[i] += off
	var B := A.duplicate()
	B[Mesh.ARRAY_VERTEX] = P
	if A[Mesh.ARRAY_NORMAL] != null:
		var N: PackedVector3Array = (A[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		for i in N.size():
			N[i] = b * N[i]
		B[Mesh.ARRAY_NORMAL] = N
	if A[Mesh.ARRAY_TANGENT] != null:
		var T: PackedFloat32Array = (A[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
		for i in T.size() / 4:
			var t := b * Vector3(T[i * 4], T[i * 4 + 1], T[i * 4 + 2])
			T[i * 4] = t.x
			T[i * 4 + 1] = t.y
			T[i * 4 + 2] = t.z
		B[Mesh.ARRAY_TANGENT] = T
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, B)
	m.surface_set_material(0, mat)
	ResourceSaver.save(_faz(m, "pneu (item)"), PNEU_ITEM, ResourceSaver.FLAG_COMPRESS)

## superfícies do original (se a malha já passou por aqui, corta os vértices novos e larga os níveis)
func _superficies(m: Mesh) -> Array:
	var nv: Array = m.get_meta("lod_nv", []) if m.has_meta("lod_nv") else []
	var out := []
	for s in m.get_surface_count():
		var A := m.surface_get_arrays(s)
		if s < nv.size():
			A = _corta(A, int(nv[s]))
		out.append([A, m.surface_get_material(s), (m as ArrayMesh).surface_get_name(s) if m is ArrayMesh else ""])
	return out

func _corta(A: Array, n: int) -> Array:
	var B := A.duplicate()
	for k in Mesh.ARRAY_MAX:
		if k == Mesh.ARRAY_INDEX or B[k] == null:
			continue
		var per := 4 if k == Mesh.ARRAY_TANGENT else 1
		var v = B[k]
		if v.size() > n * per:
			B[k] = v.slice(0, n * per)
	return B

func _faz(m: Mesh, nome: String) -> ArrayMesh:
	var out := ArrayMesh.new()
	var nvs := []
	for sd in _superficies(m):
		var A: Array = sd[0]
		var mat: Material = sd[1]
		var r := _niveis(A, _albedo(mat), nome)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r.arrays, [], r.lods, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var s := out.get_surface_count() - 1
		out.surface_set_material(s, mat)
		if String(sd[2]) != "":
			out.surface_set_name(s, sd[2])
		nvs.append(r.nv)
	out.set_meta("lod_nv", nvs)
	return out

func _albedo(mat: Material) -> Image:
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture:
		var p := (mat as BaseMaterial3D).albedo_texture.resource_path
		var img := Image.load_from_file(ProjectSettings.globalize_path(p))
		if img:
			img.convert(Image.FORMAT_RGB8)
			return img
	return null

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

func _niveis(A: Array, img: Image, nome: String) -> Dictionary:
	var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = A[Mesh.ARRAY_NORMAL]
	var UV: PackedVector2Array = A[Mesh.ARRAY_TEX_UV]
	var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
	var nv := P.size()
	var nt := I.size() / 3
	# ---- 1) perto: níveis do Godot na malha original (guardam as emendas)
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
	var ini := PackedInt32Array()          # cantos (vértices originais) de cada posição: lst[ini[w] .. ini[w+1]-1]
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
	# ilhas de UV (triângulos ligados por vértice em comum), área de cada uma e um triângulo de cada vértice
	_par.resize(nv)
	for i in nv:
		_par[i] = i
	var tri_de := PackedInt32Array()
	tri_de.resize(nv)
	tri_de.fill(-1)
	for t in nt:
		var a := _raiz(I[t * 3])
		var b := _raiz(I[t * 3 + 1])
		var c := _raiz(I[t * 3 + 2])
		_par[b] = a
		_par[_raiz(c)] = a
		for j in 3:
			if tri_de[I[t * 3 + j]] < 0:
				tri_de[I[t * 3 + j]] = t
	var isl := PackedInt32Array()
	isl.resize(nv)
	for i in nv:
		isl[i] = _raiz(i)
	var area := PackedFloat32Array()
	area.resize(nv)
	for t in nt:
		var a := I[t * 3]
		area[isl[a]] += (P[I[t * 3 + 1]] - P[a]).cross(P[I[t * 3 + 2]] - P[a]).length() * 0.5
	# lado da face: no Godot a frente é horária, então (b-a)x(c-a) aponta para dentro; confere com as normais
	var lado := 0.0
	for t in mini(nt, 4000):
		var a := I[t * 3]
		lado += (P[I[t * 3 + 1]] - P[a]).cross(P[I[t * 3 + 2]] - P[a]).dot(N[a] + N[I[t * 3 + 1]] + N[I[t * 3 + 2]])
	var sg := -1.0 if lado < 0.0 else 1.0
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
	# ---- 4) escolhe os níveis: menos triângulos a cada um, chave (distância) sempre crescendo
	var ex := {"P": PackedVector3Array(), "N": PackedVector3Array(), "T": PackedFloat32Array(), "UV": PackedVector2Array(),
		"ref": PackedInt32Array(), "chave": {}}
	var ctx := {"A": A, "P": P, "N": N, "UV": UV, "I": I, "nv": nv, "WP": WP, "ini": ini, "lst": lst, "isl": isl,
		"area": area, "tri_de": tri_de, "img": img, "ex": ex, "TG": A[Mesh.ARRAY_TANGENT],
		"st": {"tri": 0, "cor": 0, "reusa": 0}, "sg": sg}
	var lods := {}
	var ult_k := 0.0
	var ult_t := nt
	var desc := []
	for L in perto:
		var tris: int = (L[1] as PackedInt32Array).size() / 3
		var dm := _d_min(float(tris) / nt)
		if tris > ult_t * REDUZ or tris < maxf(MIN_TRIS, nt * MIN_F) or float(L[0]) > 2.0 * dm / BAIXA:
			continue
		var k := maxf(maxf(float(L[0]), dm / BAIXA), ult_k * 1.15)
		lods[k] = L[1]
		desc.append("%d@%dm" % [tris, roundi(k * BAIXA)])
		ult_k = k
		ult_t = tris
	for L in longe:
		var src: PackedInt32Array = L[1]
		if src.size() / 3 > ult_t * REDUZ or src.size() / 3 < maxf(MIN_TRIS, nt * MIN_F):
			continue
		var idx := _nivel_longe(src, ctx)
		var tris := idx.size() / 3
		if tris > ult_t * REDUZ or tris < maxf(MIN_TRIS, nt * MIN_F):
			continue
		var k := maxf(maxf(float(L[0]), _d_min(float(tris) / nt) / BAIXA), ult_k * 1.15)
		lods[k] = idx
		desc.append("%d*@%dm" % [tris, roundi(k * BAIXA)])
		ult_k = k
		ult_t = tris
	# ---- 5) vértices novos no fim (os outros canais copiam do canto de referência)
	var A2 := A.duplicate()
	var add: int = (ex.P as PackedVector3Array).size()
	var P2 := P.duplicate()
	P2.append_array(ex.P)
	A2[Mesh.ARRAY_VERTEX] = P2
	var N2 := N.duplicate()
	N2.append_array(ex.N)
	A2[Mesh.ARRAY_NORMAL] = N2
	var U2 := UV.duplicate()
	U2.append_array(ex.UV)
	A2[Mesh.ARRAY_TEX_UV] = U2
	if A[Mesh.ARRAY_TANGENT] != null:
		var T2: PackedFloat32Array = (A[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
		T2.append_array(ex.T)
		A2[Mesh.ARRAY_TANGENT] = T2
	var REF: PackedInt32Array = ex.ref
	for k in [Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		if A[k] == null:
			continue
		var v = A[k].duplicate()
		for j in add:
			v.append(A[k][REF[j]])
		A2[k] = v
	log_tot.antes += nt
	log_tot.longe += ult_t
	var st: Dictionary = ctx.st
	print("%s: %d triângulos, %d vértices (+%d); níveis (Baixa): %s; de longe: %d%% cor só, %d%% cantos originais" % [nome, nt, nv, add,
		", ".join(desc), 100 * int(st.cor) / maxi(1, int(st.tri)), 100 * int(st.reusa) / maxi(1, 3 * int(st.tri))])
	return {"arrays": A2, "lods": lods, "nv": nv}

## índices de um nível de longe (feito na malha soldada) em vértices desta malha: com a ilha de UV comum aos três
## cantos ou com uma cor só
func _nivel_longe(src: PackedInt32Array, c: Dictionary) -> PackedInt32Array:
	var WP: PackedVector3Array = c.WP
	var ini: PackedInt32Array = c.ini
	var lst: PackedInt32Array = c.lst
	var isl: PackedInt32Array = c.isl
	var area: PackedFloat32Array = c.area
	var UV: PackedVector2Array = c.UV
	var N: PackedVector3Array = c.N
	var cos_q := cos(deg_to_rad(QUINA))
	var sg: float = c.sg
	# normal suave deste nível
	var VN := {}
	for t in src.size() / 3:
		var a := src[t * 3]
		var b := src[t * 3 + 1]
		var d := src[t * 3 + 2]
		var fn := (WP[b] - WP[a]).cross(WP[d] - WP[a]) * sg
		for w in [a, b, d]:
			VN[w] = VN.get(w, Vector3.ZERO) + fn
	var out := PackedInt32Array()
	for t in src.size() / 3:
		var w := [src[t * 3], src[t * 3 + 1], src[t * 3 + 2]]
		var fn: Vector3 = (WP[w[1]] - WP[w[0]]).cross(WP[w[2]] - WP[w[0]]) * sg
		if fn.length_squared() < 1e-16:
			continue
		fn = fn.normalized()
		# ilha comum aos três cantos (a maior)
		var esc := [-1, -1, -1]
		var melhor := -1.0
		for j0 in range(ini[w[0]], ini[w[0] + 1]):
			var v0 := lst[j0]
			var r := isl[v0]
			if area[r] <= melhor:
				continue
			var v1 := _canto(w[1], r, c)
			if v1 < 0:
				continue
			var v2 := _canto(w[2], r, c)
			if v2 < 0:
				continue
			melhor = area[r]
			esc = [v0, v1, v2]
		var uvs := []
		var refs := []
		if esc[0] >= 0:
			uvs = [UV[esc[0]], UV[esc[1]], UV[esc[2]]]
			refs = esc
		else:
			var cor := _uv_cor(w, c)
			uvs = [cor[0], cor[0], cor[0]]
			refs = [cor[1], cor[1], cor[1]]
		for k in 3:
			var n: Vector3 = (VN[w[k]] as Vector3).normalized()
			if n.dot(fn) < cos_q:
				n = fn
			if esc[0] >= 0 and N[esc[k]].dot(n) > REUSA:
				out.append(int(esc[k]))          # o canto original já serve (mesma ilha, normal parecida)
				c.st.reusa += 1
			else:
				out.append(_vert(int(w[k]), uvs[k], n, int(refs[k]), c))
		c.st.tri += 1
		if esc[0] < 0:
			c.st.cor += 1
	return out

## canto (vértice original) da posição w que está na ilha r
func _canto(w: int, r: int, c: Dictionary) -> int:
	var ini: PackedInt32Array = c.ini
	var lst: PackedInt32Array = c.lst
	var isl: PackedInt32Array = c.isl
	for j in range(ini[w], ini[w + 1]):
		if isl[lst[j]] == r:
			return lst[j]
	return -1

## UV de uma cor só para o triângulo: entre os cantos das três posições, o ponto (um pouco para dentro do
## triângulo original dele, longe da borda da ilha) com a cor mais perto da média
func _uv_cor(w: Array, c: Dictionary) -> Array:
	var ini: PackedInt32Array = c.ini
	var lst: PackedInt32Array = c.lst
	var UV: PackedVector2Array = c.UV
	var I: PackedInt32Array = c.I
	var tri_de: PackedInt32Array = c.tri_de
	var img: Image = c.img
	var pts := []
	var cores := []
	var soma := Vector3.ZERO
	for k in 3:
		for j in range(ini[w[k]], ini[w[k] + 1]):
			var v := lst[j]
			var t := tri_de[v]
			var u := UV[v]
			if t >= 0:
				u = UV[v] * 0.5 + (UV[I[t * 3]] + UV[I[t * 3 + 1]] + UV[I[t * 3 + 2]] - UV[v]) * 0.25
			pts.append([u, v])
			if img:
				var cc := _amostra(img, u)
				cores.append(cc)
				soma += cc
	if img == null or pts.size() == 1:
		return pts[0]
	var media := soma / float(pts.size())
	var bi := 0
	var bd := 1e9
	for j in pts.size():
		var d: float = (cores[j] as Vector3).distance_squared_to(media)
		if d < bd:
			bd = d
			bi = j
	return pts[bi]

func _amostra(img: Image, uv: Vector2) -> Vector3:
	var W := img.get_width()
	var H := img.get_height()
	var x := fposmod(uv.x, 1.0) * W - 0.5
	var y := fposmod(uv.y, 1.0) * H - 0.5
	var x0 := floori(x)
	var y0 := floori(y)
	var fx := x - x0
	var fy := y - y0
	var s := Vector3.ZERO
	for q in [[0, 0, (1 - fx) * (1 - fy)], [1, 0, fx * (1 - fy)], [0, 1, (1 - fx) * fy], [1, 1, fx * fy]]:
		var px := img.get_pixel(posmod(x0 + int(q[0]), W), posmod(y0 + int(q[1]), H))
		s += Vector3(px.r, px.g, px.b) * float(q[2])
	return s

## vértice novo (ou um já feito igual): posição soldada w, uv, normal n; os outros canais vêm do canto ref
func _vert(w: int, uv: Vector2, n: Vector3, ref: int, c: Dictionary) -> int:
	var ex: Dictionary = c.ex
	var oc := roundi((n.x * 0.5 + 0.5) * 1023.0) + roundi((n.y * 0.5 + 0.5) * 1023.0) * 1024 + (1 if n.z >= 0.0 else 0) * 1048576
	var key := Vector4i(w, roundi(uv.x * 65536.0), roundi(uv.y * 65536.0), oc)
	var ch: Dictionary = ex.chave
	if ch.has(key):
		return ch[key]
	var WP: PackedVector3Array = c.WP
	var i: int = int(c.nv) + (ex.P as PackedVector3Array).size()
	ex.P.append(WP[w])
	ex.N.append(n)
	ex.UV.append(uv)
	ex.ref.append(ref)
	if c.TG != null:
		var TG: PackedFloat32Array = c.TG
		var t := Vector3(TG[ref * 4], TG[ref * 4 + 1], TG[ref * 4 + 2])
		t = t - n * n.dot(t)
		if t.length_squared() < 1e-8:
			t = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT)
		t = t.normalized()
		ex.T.append_array(PackedFloat32Array([t.x, t.y, t.z, TG[ref * 4 + 3]]))
	ch[key] = i
	return i
