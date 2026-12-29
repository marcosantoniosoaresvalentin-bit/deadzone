## MALHA DE NAVEGAÇÃO do mapa próprio do Contra Squad: lê os blocos de res://map_cs1/ e assa a malha do mapa inteiro em res://map_cs1/nav.res (os bots seguem o caminho dela: bots.gd). Rodar SEMPRE depois do build_cs1.gd (de dentro da pasta godot/):  godot --headless --path . -s res://tools/cs1_nav.gd
## O que entra: a colisão estática do mapa, a mesma que o jogo monta (chão em mapa de alturas, caixas das paredes e
## pisos, malhas dos prédios, muros, contêineres, carros, sacos) e as cunhas das escadas (map.gd _ramps). As portas
## ficam de fora (o vão fica livre na malha e o bot abre a porta ao passar: bots.gd _move); quem diz qual caixa é porta
## é o próprio doors.gd, como na partida. Os vidros das janelas entram como parede fina (o vidro não tem colisão no
## jogo, mas o bot não deve atravessar janela).
## Os parâmetros são os do bot_nav.gd (a malha feita na hora para reanimar), menos a partição (bacia: em camadas, o mapa
## inteiro leva minutos). A célula fica em 0,15 m: o raio do bot na malha arredonda para cima em células (0,3 m com
## 0,15; com 0,2 viraria 0,4 m de cada lado e a porta de 1 m fecharia).
## Área: o polígono da borda do info.json ("borda"; sem ele, o quadrado de "meio"), com 2 m de folga para assar; o
## que sobrar fora do polígono (o chão de fora do muro) sai da malha.
## No fim confere: bases e centro em cima da malha, cada porta (de um lado ao outro) e cada escada (de baixo até em cima).
## Opções (testes): -- --cel=0.15 --raio=0.3 --part=camadas|monotono|bacia --saida=res://map_cs1/nav.res
extends SceneTree

const PERFIL = preload("res://scripts/mapa_perfil.gd")
const BN = preload("res://scripts/bot_nav.gd")        # formas que não são caixa nem malha (rampas, mapa de alturas)
const PASTA := "res://map_cs1/"

var cel := 0.15            # célula da malha (m)
const CEL_A := 0.1         # altura da célula (m)
var raio := 0.3            # raio do bot na malha (2 células)
const ALTURA := 1.7        # altura livre que o bot precisa
const DEGRAU := 0.4        # degrau que ele sobe sem pular (soleira, ponta da rampa no piso)
const RAMPA := 46.0        # inclinação máxima (as escadas do mapa têm ~32°)
const VIDRO_E := 0.08      # espessura da parede fina no lugar de cada vidro (m)
var saida := PASTA + "nav.res"
var part := NavigationMesh.SAMPLE_PARTITION_WATERSHED

var _cubo: Array = []      # malha de uma caixa de 1 m
var _n := {}               # formas lidas, por tipo (para o relatório)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cel="):
			cel = float(a.substr(6))
		elif a.begins_with("--raio="):
			raio = float(a.substr(7))
		elif a.begins_with("--saida="):
			saida = a.substr(8)
		elif a.begins_with("--part="):
			var pn := a.substr(7)
			part = NavigationMesh.SAMPLE_PARTITION_MONOTONE if pn == "monotono" else \
				(NavigationMesh.SAMPLE_PARTITION_LAYERS if pn == "camadas" else NavigationMesh.SAMPLE_PARTITION_WATERSHED)
	_rodar.call_deferred()

func _rodar() -> void:
	var t0 := Time.get_ticks_msec()
	PERFIL.id = "cs1"                                    # pasta(), ramps.json, materiais da porta: os do mapa próprio
	var info: Dictionary = PERFIL.cs_info()
	var meio := float(info.get("meio", 100.0))
	var y0 := float(info.get("y0", 20.0))
	var borda := PackedVector2Array()
	for v in info.get("borda", []):
		borda.append(Vector2(float(v[0]), float(v[1])))
	var r2 := Rect2(-meio, -meio, 2.0 * meio, 2.0 * meio)        # sem polígono: o quadrado
	if borda.size() >= 3:
		r2 = Rect2(borda[0], Vector2.ZERO)
		for v in borda:
			r2 = r2.expand(v)
	else:
		borda.clear()
	var lista := PASTA + "tiles.json"
	if not FileAccess.file_exists(lista):
		print("CS1NAV ERRO: sem ", lista, " (rode antes o tools/build_cs1.gd)")
		quit(1)
		return
	# 1) o mapa como na partida: blocos dentro de um DZMap na árvore, as escadas (map.gd) e as portas (doors.gd)
	var w := DZMap.new()
	w.name = "Mapa"
	root.add_child(w)
	var nb := 0
	for k in JSON.parse_string(FileAccess.get_file_as_string(lista)):
		var ps: PackedScene = load(PASTA + "tiles/t_%s.scn" % k)
		if ps:
			w.add_child(ps.instantiate())
			nb += 1
	w._ramps()
	await physics_frame
	await physics_frame
	var portas: Node3D = load("res://scripts/doors.gd").new()
	portas.setup(w, null)            # marca a caixa de cada porta com a meta "door" (fora da árvore: não roda o _process)
	var np := int(portas.n)
	var preg := int(portas.registered)
	print("CS1NAV blocos=%d portas=%d (caixas achadas %d) escadas=%d" % [nb, np, preg, _conta_rampas()])
	if preg < np:
		print("CS1NAV AVISO: %d porta(s) sem a caixa de colisão achada (ficam fechadas na malha)" % (np - preg))
	# 2) geometria: tudo que é estático dentro da área (com 2 m de folga), menos as portas; os vidros como parede fina
	r2 = r2.grow(2.0)
	var box := AABB(Vector3(r2.position.x, y0 - 10.0, r2.position.y), Vector3(r2.size.x, 60.0, r2.size.y))
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	_cubo = bm.get_mesh_arrays()
	var src := NavigationMeshSourceGeometryData3D.new()
	var out := PackedVector3Array()
	_le(w, src, out, box)
	var nv := _vidros(src, box)
	if not out.is_empty():
		src.add_faces(out, Transform3D.IDENTITY)
	print("CS1NAV formas ", _n, " vidros=", nv)
	portas.free()
	# 3) assa (aqui mesmo, sem pressa: é a ferramenta)
	var nm := NavigationMesh.new()
	nm.cell_size = cel
	nm.cell_height = CEL_A
	nm.agent_radius = raio
	nm.agent_height = ALTURA
	nm.agent_max_climb = DEGRAU
	nm.agent_max_slope = RAMPA
	nm.region_min_size = 2.0
	# partição em "bacia" (a padrão): no mapa inteiro de uma vez, "camadas" (a do bot_nav.gd) leva minutos (muitos
	# obstáculos pequenos num chão grande) e a "monótona" sai com polígonos finos (erros de borda, caminhos mais longos).
	# Com a bacia as escadas daqui sobem todas (conferido no fim); se alguma não subir, teste --part=camadas
	nm.sample_partition_type = part
	nm.filter_baking_aabb = box
	var t1 := Time.get_ticks_msec()
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	var ms_assa := Time.get_ticks_msec() - t1
	var fora := _corta_fora(nm, borda) if not borda.is_empty() else 0
	var npol := nm.get_polygon_count()
	var nvert := nm.get_vertices().size()
	if npol == 0:
		print("CS1NAV ERRO: a malha saiu vazia (assou em %d ms)" % ms_assa)
		quit(1)
		return
	var err := ResourceSaver.save(nm, saida, ResourceSaver.FLAG_COMPRESS)
	var tam := 0
	var f := FileAccess.open(saida, FileAccess.READ)
	if f:
		tam = f.get_length()
		f.close()
	# 4) confere numa região de verdade (o mesmo jeito que os bots montam)
	var m := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(m, cel)
	NavigationServer3D.map_set_cell_height(m, CEL_A)
	NavigationServer3D.map_set_use_async_iterations(m, false)
	NavigationServer3D.map_set_active(m, true)
	var r := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(r, false)
	NavigationServer3D.region_set_map(r, m)
	NavigationServer3D.region_set_navigation_mesh(r, nm)
	for i in 4:
		NavigationServer3D.map_force_update(m)
		await physics_frame
	var ok_bases := 0
	var n_bases := 0
	var linhas: Array = []
	var pts: Array = []
	for par in PERFIL.cs_bases():
		for q in par:
			pts.append(["base", Vector2(float(q[0]), float(q[1]))])
	var ce: Array = info.get("centro", [0.0, 0.0])
	pts.append(["centro", Vector2(float(ce[0]), float(ce[1]))])
	var na_malha: Array = []
	for e in pts:
		var p2: Vector2 = e[1]
		var gy := w.terreno_h(p2.x, p2.y)
		var p := Vector3(p2.x, y0 if is_nan(gy) else gy, p2.y)
		var c := NavigationServer3D.map_get_closest_point(m, p)
		var d := c.distance_to(p)
		var ok := d < 1.0
		if String(e[0]) == "base":
			n_bases += 1
			ok_bases += 1 if ok else 0
		na_malha.append(c)
		linhas.append("  %s (%.1f, %.1f): %s (ponto da malha a %.2f m)" % [e[0], p2.x, p2.y, "NA MALHA" if ok else "FORA", d])
	# de uma base até a outra (e até o centro): o chão aberto está ligado
	var ligadas := 0
	var n_lig := 0
	for i in range(0, na_malha.size() - 1, 2):
		for alvo in [i + 1, na_malha.size() - 1]:
			n_lig += 1
			var path := NavigationServer3D.map_get_path(m, na_malha[i], na_malha[alvo], true)
			if not path.is_empty() and path[path.size() - 1].distance_to(na_malha[alvo]) < 1.0:
				ligadas += 1
	var pr := _portas_ok(m, np)
	var er := _escadas_ok(m)
	NavigationServer3D.free_rid(r)
	NavigationServer3D.free_rid(m)
	print("CS1NAV ---------------- resultado")
	print("CS1NAV tempo total %.1f s (assar %.1f s) · célula %.2f m · raio %.2f m · partição %s" % [(Time.get_ticks_msec() - t0) / 1000.0, ms_assa / 1000.0, cel, raio,
		["bacia", "monótona", "camadas"][part]])
	print("CS1NAV polígonos %d · vértices %d · arquivo %s %.1f KB%s" % [npol, nvert, saida, tam / 1024.0, "" if err == OK else " (ERRO ao gravar: %d)" % err])
	print("CS1NAV área %s · fora do polígono da borda (tirados): %d polígonos" % [
		"polígono da borda (%d pontos)" % borda.size() if not borda.is_empty() else "quadrado de meio %.0f m" % meio, fora])
	print("CS1NAV bases na malha %d de %d · caminhos base-base/base-centro %d de %d" % [ok_bases, n_bases, ligadas, n_lig])
	for l in linhas:
		print("CS1NAV", l)
	print("CS1NAV portas passáveis %d de %d" % [pr[0], np])
	for l in pr[1]:
		print("CS1NAV  porta fechada na malha: ", l)
	print("CS1NAV escadas que sobem %d de %d%s" % [er[0], er[1], "" if (er[2] as Array).is_empty() else " · sem caminho: " + ", ".join(PackedStringArray(er[2]))])
	quit(0 if err == OK else 1)

## tira da malha os polígonos com o centro fora do polígono da borda (o chão de fora do muro: ninguém chega lá, mas o
## ponto da malha mais perto de um alvo na beira podia cair do outro lado)
func _corta_fora(nm: NavigationMesh, borda: PackedVector2Array) -> int:
	var vs := nm.get_vertices()
	var novos := PackedVector3Array()
	var idx := {}              # vértice antigo -> novo
	var polis: Array = []
	var tirou := 0
	for i in nm.get_polygon_count():
		var pl := nm.get_polygon(i)
		var c := Vector2.ZERO
		for k in pl:
			c += Vector2(vs[k].x, vs[k].z)
		c /= maxf(1.0, float(pl.size()))
		if not Geometry2D.is_point_in_polygon(c, borda):
			tirou += 1
			continue
		var pn := PackedInt32Array()
		for k in pl:
			if not idx.has(k):
				idx[k] = novos.size()
				novos.append(vs[k])
			pn.append(int(idx[k]))
		polis.append(pn)
	if tirou > 0:
		nm.clear_polygons()
		nm.set_vertices(novos)
		for pn in polis:
			nm.add_polygon(pn)
	return tirou

func _conta_rampas() -> int:
	var f := PERFIL.pasta() + "ramps.json"
	if not FileAccess.file_exists(f):
		return 0
	var L = JSON.parse_string(FileAccess.get_file_as_string(f))
	return (L as Array).size() if L is Array else 0

## colisão estática de tudo embaixo de "n" (como o bot_nav.gd _passo, mas lendo os nós em vez de consultar a física)
func _le(n: Node, src: NavigationMeshSourceGeometryData3D, out: PackedVector3Array, box: AABB) -> void:
	if n is StaticBody3D:
		var co := n as StaticBody3D
		for oid in co.get_shape_owners():
			if co.is_shape_owner_disabled(oid):
				continue
			var nd = co.shape_owner_get_owner(oid)
			if nd is Object and (nd as Object).has_meta("door"):
				_n["porta"] = int(_n.get("porta", 0)) + 1
				continue            # porta fechada: o vão fica livre (o bot abre a porta ao passar)
			var xf0: Transform3D = co.global_transform * co.shape_owner_get_transform(oid)
			for si in co.shape_owner_get_shape_count(oid):
				var sh: Shape3D = co.shape_owner_get_shape(oid, si)
				if sh != null:
					_forma(sh, xf0, src, out, box)
	for c in n.get_children():
		_le(c, src, out, box)

func _forma(sh: Shape3D, xf: Transform3D, src: NavigationMeshSourceGeometryData3D, out: PackedVector3Array, box: AABB) -> void:
	var tipo := sh.get_class()
	if sh is HeightMapShape3D:
		BN._forma(out, sh, xf, box)            # só os quadrados dentro da área
	elif not box.intersects(_caixa_da_forma(sh, xf)):
		return                                 # fora da área (parede invisível atrás do muro, piso de segurança)
	elif sh is BoxShape3D:
		src.add_mesh_array(_cubo, xf * Transform3D(Basis.from_scale((sh as BoxShape3D).size), Vector3.ZERO))
	elif sh is ConcavePolygonShape3D:
		src.add_faces((sh as ConcavePolygonShape3D).get_faces(), xf)
	elif sh is ConvexPolygonShape3D and (sh as ConvexPolygonShape3D).points.size() == 8:
		BN._forma(out, sh, xf, box)            # cunhas das escadas e guias da escadinha
	elif sh is ConvexPolygonShape3D:
		# outra forma convexa: a caixa em volta dos pontos (um pouco maior; o bot só passa mais longe)
		var pts: PackedVector3Array = (sh as ConvexPolygonShape3D).points
		var bb := AABB(pts[0], Vector3.ZERO) if not pts.is_empty() else AABB()
		for q in pts:
			bb = bb.expand(q)
		src.add_mesh_array(_cubo, xf * Transform3D(Basis.from_scale(bb.size), bb.get_center()))
	elif sh is CylinderShape3D or sh is SphereShape3D or sh is CapsuleShape3D:
		var pm: PrimitiveMesh
		if sh is CylinderShape3D:
			var cm := CylinderMesh.new()
			cm.top_radius = (sh as CylinderShape3D).radius
			cm.bottom_radius = (sh as CylinderShape3D).radius
			cm.height = (sh as CylinderShape3D).height
			cm.radial_segments = 12
			pm = cm
		elif sh is SphereShape3D:
			var sm := SphereMesh.new()
			sm.radius = (sh as SphereShape3D).radius
			sm.height = sm.radius * 2.0
			sm.radial_segments = 12
			sm.rings = 6
			pm = sm
		else:
			var km := CapsuleMesh.new()
			km.radius = (sh as CapsuleShape3D).radius
			km.height = (sh as CapsuleShape3D).height
			km.radial_segments = 12
			km.rings = 4
			pm = km
		src.add_mesh_array(pm.get_mesh_arrays(), xf)
	else:
		tipo = "ignorada:" + tipo              # plano infinito (piso de segurança) e outras
	_n[tipo] = int(_n.get(tipo, 0)) + 1

## caixa (no mundo) em volta de uma forma, para saber se ela toca a área
static func _caixa_da_forma(sh: Shape3D, xf: Transform3D) -> AABB:
	if sh is WorldBoundaryShape3D:
		return AABB(Vector3(-1e6, xf.origin.y - 1.0, -1e6), Vector3(2e6, 2.0, 2e6))
	var lb := AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	if sh is BoxShape3D:
		var s := (sh as BoxShape3D).size
		lb = AABB(-s * 0.5, s)
	elif sh is ConcavePolygonShape3D or sh is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (sh as ConcavePolygonShape3D).get_faces() if sh is ConcavePolygonShape3D else (sh as ConvexPolygonShape3D).points
		if pts.is_empty():
			return AABB()
		lb = AABB(pts[0], Vector3.ZERO)
		for q in pts:
			lb = lb.expand(q)
	else:
		var dm := sh.get_debug_mesh()
		if dm:
			lb = dm.get_aabb()
	return xf * lb

## vidros das janelas (map_cs1/glass.res): cada vidraça vira uma parede fina no lugar dela
func _vidros(src: NavigationMeshSourceGeometryData3D, box: AABB) -> int:
	var res: Resource = load(PERFIL.pasta() + "glass.res") if ResourceLoader.exists(PERFIL.pasta() + "glass.res") else null
	if res == null:
		return 0
	var V: PackedVector3Array = res.get_meta("v", PackedVector3Array())
	var O: PackedInt32Array = res.get_meta("o", PackedInt32Array())
	var n := 0
	for i in O.size() - 1:
		var a := O[i]
		var b := O[i + 1]
		if b - a < 3:
			continue
		# centro, normal e os dois eixos da vidraça (o mesmo jeito do glass.gd setup)
		var c := Vector3.ZERO
		for k in range(a, b):
			c += V[k]
		c /= float(b - a)
		var nn := (V[a + 1] - V[a]).cross(V[a + 2] - V[a]).normalized()
		var u := nn.cross(Vector3.UP)
		u = u.normalized() if u.length() > 0.2 else Vector3.RIGHT
		var v := u.cross(nn).normalized()
		var eu := 0.0
		var ev := 0.0
		for k in range(a, b):
			eu = maxf(eu, absf((V[k] - c).dot(u)))
			ev = maxf(ev, absf((V[k] - c).dot(v)))
		if not box.has_point(c):
			continue
		src.add_mesh_array(_cubo, Transform3D(Basis(u * eu * 2.0, v * ev * 2.0, nn * VIDRO_E), c))
		n += 1
	return n

## cada porta (doors.res): caminho de 1,2 m de um lado até 1,2 m do outro, passando pelo vão
func _portas_ok(m: RID, np: int) -> Array:
	var res: Resource = load(PERFIL.pasta() + "doors.res") if ResourceLoader.exists(PERFIL.pasta() + "doors.res") else null
	var ok := 0
	var ruins: Array = []
	if res == null:
		return [0, ruins]
	var a: PackedFloat32Array = res.get_meta("d", PackedFloat32Array())
	var k: int = int(res.get_meta("n", 7))
	for i in mini(np, a.size() / k):
		var o := i * k
		var c := Vector3(a[o], a[o + 2] + 0.1, a[o + 1])
		var nrm := Vector3(0, 0, 1) if int(a[o + 3]) == 0 else Vector3(1, 0, 0)    # eixo 0: parede ao longo de X
		var pa := NavigationServer3D.map_get_closest_point(m, c + nrm * 1.2)
		var pb := NavigationServer3D.map_get_closest_point(m, c - nrm * 1.2)
		var path := NavigationServer3D.map_get_path(m, pa, pb, true)
		var comp := 0.0
		for j in range(1, path.size()):
			comp += path[j - 1].distance_to(path[j])
		var da := pa.distance_to(c + nrm * 1.2)
		var db := pb.distance_to(c - nrm * 1.2)
		if not path.is_empty() and path[path.size() - 1].distance_to(pb) < 0.3 and comp < 4.0 and da < 0.8 and db < 0.8:
			ok += 1
		else:
			# por quê: a largura do vão, a que distância da malha ficou cada lado (longe = móvel, escada ou parede
			# encostada no vão) e o tamanho do caminho de um lado ao outro (comprido = dá a volta: o vão está fechado)
			ruins.append("(%.1f, %.1f, %.1f) vão %.2f m, lados a %.1f/%.1f m da malha, caminho %s" % [c.x, c.y, c.z, a[o + 4], da, db,
				"%.1f m" % comp if not path.is_empty() else "nenhum"])
	return [ok, ruins]

## cada escada (ramps.json): do pé da rampa até depois do topo
func _escadas_ok(m: RID) -> Array:
	var f := PERFIL.pasta() + "ramps.json"
	var ruins: Array = []
	if not FileAccess.file_exists(f):
		return [0, 0, ruins]
	var L = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not (L is Array):
		return [0, 0, ruins]
	var ok := 0
	for r in L:
		var ax := int(r[4])
		var a0 := float(r[5])
		var a1 := float(r[6])
		var s := signf(a1 - a0)
		var meio_l := (float(r[2]) + float(r[3])) * 0.5 if ax == 0 else (float(r[0]) + float(r[1])) * 0.5
		var pe := Vector3(a0 - s * 0.6, float(r[7]), meio_l) if ax == 0 else Vector3(meio_l, float(r[7]), a0 - s * 0.6)
		var topo := Vector3(a1 + s * 0.6, float(r[8]), meio_l) if ax == 0 else Vector3(meio_l, float(r[8]), a1 + s * 0.6)
		var pa := NavigationServer3D.map_get_closest_point(m, pe)
		var pb := NavigationServer3D.map_get_closest_point(m, topo)
		var path := NavigationServer3D.map_get_path(m, pa, pb, true)
		if pa.distance_to(pe) < 1.0 and pb.distance_to(topo) < 1.0 and not path.is_empty() and path[path.size() - 1].distance_to(pb) < 0.3:
			ok += 1
		else:
			ruins.append("(%.1f, %.1f)→%.1f m" % [pe.x, pe.z, float(r[8])])
	return [ok, (L as Array).size(), ruins]
