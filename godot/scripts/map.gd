## Mapa real do Deadzone (4 × 4 km), convertido do jogo antigo em blocos de 256 m (res://map/tiles):
## terreno com os 4 solos, prédios por fora (vistos de longe) e por dentro (só de perto), objetos
## repetidos em MultiMesh, colisões (paredes, muros, pisos e chão), mar.
class_name DZMap
extends Node3D

const TILES_LIST := "res://map/tiles.json"
## o mapa da partida (a Ilha ou o Deserto Rubro) vem do perfil (mapa_perfil.gd): a pasta dele tem o mesmo formato
const PERFIL = preload("res://scripts/mapa_perfil.gd")

## todos os blocos (o carregamento da partida já pede todos em segundo plano)
static func tile_paths() -> Array:
	var out := []
	var pasta := PERFIL.pasta()
	var lista := pasta + "tiles.json"
	if not FileAccess.file_exists(lista):
		return out
	var ks = JSON.parse_string(FileAccess.get_file_as_string(lista))
	if not (ks is Array):
		return out
	for k in ks:
		out.append(pasta + "tiles/t_%s.scn" % k)
	return out

## blocos já montados pela tela de carregamento (fora do mundo, poucos por quadro): caminho -> bloco (null: não deu,
## build() tenta de novo). Antes os 146 blocos eram montados todos no primeiro quadro da partida.
static var prontos := {}

## tela de carregamento: monta os blocos que já terminaram de carregar até gastar `ms` neste quadro; devolve quantos
## já estão prontos
static func preparar(ms: float) -> int:
	var t0 := Time.get_ticks_usec()
	_so_do_mapa()
	for p in tile_paths():
		if prontos.has(p):
			continue
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var t: Node = null
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var ps: PackedScene = ResourceLoader.load_threaded_get(p)
			if ps:
				t = ps.instantiate()
				_two_sided(t)
		prontos[p] = t
		if Time.get_ticks_usec() - t0 >= ms * 1000.0:
			break
	return prontos.size()

## blocos montados para o outro mapa (trocou de mapa entre uma tela e outra) são apagados
static func _so_do_mapa() -> void:
	var pasta := PERFIL.pasta()
	for p in prontos.keys():
		if not String(p).begins_with(pasta):
			var t = prontos[p]
			if is_instance_valid(t):
				(t as Node).free()
			prontos.erase(p)

## saiu antes de a partida começar: os blocos montados fora do mundo são apagados (senão ficam soltos na memória)
static func descartar_prontos() -> void:
	for t in prontos.values():
		if is_instance_valid(t):
			(t as Node).free()
	prontos.clear()

## trees: árvores (scripts/arvores.gd) só no clássico/ranqueado; o Contra Squad usa o mapa sem elas
## Os detalhes dos prédios e as malhas de sombra entram e saem da memória por setor (scripts/setores.gd).
func build(trees := true) -> void:
	_so_do_mapa()
	var setores: Node = load("res://scripts/setores.gd").new()
	setores.name = "Setores"
	for p in tile_paths():
		var t: Node = prontos.get(p)
		if t == null:
			var ps: PackedScene = ResourceLoader.load_threaded_get(p) if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED else load(p)
			if ps:
				t = ps.instantiate()
				_two_sided(t)
		if t:
			add_child(t)
			setores.registra(t, p)
	prontos.clear()
	add_child(setores)
	_rel_ok = false           # o relevo (terreno_h) é refeito na 1ª consulta, já com os blocos novos
	_ramps()
	if PERFIL.deserto():
		_deserto_longe()          # sem mar: chão de areia até o horizonte e o piso de segurança embaixo
		return
	if PERFIL.cs1():
		_cs1_piso()               # mapa do Contra Squad: o horizonte já vem nos blocos; sem mar, base militar e árvores
		return
	_sea()
	add_child(load("res://scripts/base_militar.gd").new())
	if trees and Game.sel.get("tab", "br") != "sq":
		var t: Node3D = load("res://scripts/arvores.gd").new()
		t.name = "Arvores"
		add_child(t)

## colisão em malha dos prédios (telhados e formas que as caixas não cobrem) e dos pisos: bate dos dois lados.
## Só de um lado, o que vinha de dentro da casa (a câmera, principalmente) passava pelo telhado e por algumas
## paredes e mostrava o lado de fora / o miolo delas.
static func _two_sided(t: Node) -> void:
	for nm in ["predios_col", "pisos_col"]:
		var b := t.get_node_or_null(nm)
		if b == null:
			continue
		for c in b.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is ConcavePolygonShape3D:
				var sh := (c as CollisionShape3D).shape as ConcavePolygonShape3D
				if not sh.backface_collision:
					sh.backface_collision = true

## ESCADAS: cada rampa do jogo antigo vira uma cunha sólida (do chão do lance até o degrau de cima):
## dá para subir andando (inclinação menor que o limite do personagem) e não sobra vão embaixo/atrás da
## escada para entrar ou se esconder. res://map/ramps.json: [x0, x1, z0, z1, eixo(0=x,1=z), a0, a1, y0, y1]
## Escada mais estreita que RAMP_NARROW (só a escadinha da torre de salva-vidas, 0,8 m e 47°): o corpo (0,7 m)
## mal cabia; com o analógico na diagonal ele pendurava na beirada ou pegava na quina das pernas da torre e
## parava no meio. Ganha duas guias invisíveis dos lados (como corrimão): o corpo sobe sempre no meio dela.
const RAMP_NARROW := 1.0
const GUIDE_GAP := 0.41      # da linha do meio da escada até a face de dentro da guia (corpo: raio 0,35)
func _ramps() -> void:
	var RAMPS := PERFIL.pasta() + "ramps.json"
	if not FileAccess.file_exists(RAMPS):
		return
	var L = JSON.parse_string(FileAccess.get_file_as_string(RAMPS))
	if not (L is Array):
		return
	var body := StaticBody3D.new()
	body.name = "escadas"
	add_child(body)
	for r in L:
		var x0: float = r[0]
		var x1: float = r[1]
		var z0: float = r[2]
		var z1: float = r[3]
		var ax: int = r[4]
		var a0: float = r[5]
		var a1: float = r[6]
		var y0: float = r[7]
		var y1: float = r[8]
		var lo := minf(y0, y1) - 0.25
		var c := Vector3((x0 + x1) * 0.5, lo, (z0 + z1) * 0.5)
		var pts := PackedVector3Array()
		# 4 cantos de cima (na altura da rampa naquele ponto) e 4 de baixo (no chão do lance)
		for xa in [x0, x1]:
			for za in [z0, z1]:
				var a: float = xa if ax == 0 else za
				var t := clampf((a - a0) / (a1 - a0), 0.0, 1.0) if absf(a1 - a0) > 0.001 else 0.0
				var y := lerpf(y0, y1, t)
				pts.append(Vector3(xa, y, za) - c)
				pts.append(Vector3(xa, lo, za) - c)
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = sh
		cs.position = c
		body.add_child(cs)
		var wide: float = (z1 - z0) if ax == 0 else (x1 - x0)
		if wide < RAMP_NARROW and absf(a1 - a0) > 0.5:
			_ladder_guides(body, ax, ((z0 + z1) if ax == 0 else (x0 + x1)) * 0.5, a0, a1, y0, y1)

## guias da escada estreita: duas placas finas em pé, uma de cada lado, acompanhando a inclinação (de 0,1 m a
## 2 m acima dos degraus); começam 0,45 m depois do pé da escada, para dar para entrar nela de qualquer lado
static func _ladder_guides(body: StaticBody3D, ax: int, mid: float, a0: float, a1: float, y0: float, y1: float) -> void:
	var s := signf(a1 - a0)
	var ga := a0 + s * 0.45
	var gb := a1 - s * 0.05
	for side in [-1.0, 1.0]:
		var l_in: float = mid + side * GUIDE_GAP
		var l_out: float = mid + side * (GUIDE_GAP + 0.08)
		var pts := PackedVector3Array()
		for a in [ga, gb]:
			var y := lerpf(y0, y1, (a - a0) / (a1 - a0))
			for l in [l_in, l_out]:
				for h in [0.1, 2.0]:
					pts.append(Vector3(a, y + h, l) if ax == 0 else Vector3(l, y + h, a))
		var c := Vector3.ZERO
		for q in pts:
			c += q
		c /= float(pts.size())
		for i in pts.size():
			pts[i] -= c
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = sh
		cs.position = c
		body.add_child(cs)

## MAR: a água animada (ondinhas, brilho) só no quadrado em volta do gás do começo da partida (onde dá para
## nadar, swim.gd); para fora dele, até o horizonte, uma água lisa e barata (sem efeito por pixel), para não
## pesar quando a tela está cheia de mar (avião, paraquedas). Embaixo, o fundo do mar (y -14) com piso
## invisível, para quem mergulha não cair onde o terreno do mapa acaba.
const SEA_C := Vector2(-19.0, -31.0)
const SEA_IN := 3700.0          # lado do quadrado com a água animada (o gás começa com raio 1790)
const SEA_OUT := 12000.0
var mar_mat: ShaderMaterial          # o da água animada (a qualidade gráfica troca o shader: graficos.gd aplicar_agua)
func _sea() -> void:
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SEA_IN, SEA_IN)
	sea.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://map/shaders/water.gdshader")
	sea.material_override = wm
	mar_mat = wm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.position = Vector3(SEA_C.x, 0, SEA_C.y)
	add_child(sea)
	# para fora: 4 faixas lisas em volta do quadrado
	var om := StandardMaterial3D.new()
	om.albedo_color = Color(0.13, 0.33, 0.47)
	om.roughness = 0.35
	om.metallic = 0.2
	om.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var h := SEA_IN * 0.5
	var far := SEA_OUT * 0.5
	for r in [[0.0, -(h + far) * 0.5, SEA_OUT, far - h], [0.0, (h + far) * 0.5, SEA_OUT, far - h],
			[-(h + far) * 0.5, 0.0, far - h, SEA_IN], [(h + far) * 0.5, 0.0, far - h, SEA_IN]]:
		var mi := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(r[2], r[3])
		mi.mesh = q
		mi.material_override = om
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(SEA_C.x + r[0], 0, SEA_C.y + r[1])
		add_child(mi)
	var deep := MeshInstance3D.new()
	var dm := PlaneMesh.new()
	dm.size = Vector2(SEA_IN, SEA_IN)
	deep.mesh = dm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("0d3550")
	mm.roughness = 0.97
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	deep.material_override = mm
	deep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deep.position = Vector3(SEA_C.x, -14.05, SEA_C.y)
	add_child(deep)
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor.add_child(cs)
	floor.position.y = -14.05
	add_child(floor)

## DESERTO RUBRO: o mapa acaba nas montanhas da borda (até 1280 m do meio). Para fora, uma "saia" de serras que
## começa na altura exata da beirada (map_deserto/borda.json, tools/deserto/chao.py) e vai baixando até uma planície
## de areia no horizonte: lá do alto do avião não aparece o fim do mundo. Malha única, barata (cor por vértice, sem
## textura, sem sombra) e embaixo de tudo um piso invisível (ninguém cai para fora do mapa).
## anel: [escala do quadrado da borda, quanto da altura da beirada fica, altura de base, ondulação]
const SAIA := [[1.0, 1.0, 0.0, 0.0], [1.06, 0.85, 22.0, 14.0], [1.25, 0.45, 70.0, 38.0], [1.8, 0.15, 95.0, 45.0],
	[3.2, 0.0, 78.0, 25.0], [9.0, 0.0, 58.0, 0.0]]
func _deserto_longe() -> void:
	var bp := PERFIL.pasta() + "borda.json"
	var B = JSON.parse_string(FileAccess.get_file_as_string(bp)) if FileAccess.file_exists(bp) else null
	if B is Dictionary and (B.get("p") is Array) and (B.get("h") is Array) and (B.p as Array).size() == (B.h as Array).size():
		var P: Array = B.p
		var Hs: Array = B.h
		var n := P.size()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var areia := Color(0.74, 0.62, 0.47)
		var rocha := Color(0.58, 0.45, 0.35)
		var rings: Array = []
		for r in SAIA.size():
			var ring := PackedVector3Array()
			var cols := PackedColorArray()
			var sc: float = SAIA[r][0]
			# a altura da beirada vai sendo alisada de anel em anel: os picos da borda não viram cristas compridas em
			# leque (de cima do avião apareciam como faixas no horizonte)
			var hr := _suave(Hs, [0, 2, 6, 16, 24, 24][mini(r, 5)])
			for i in n:
				var x: float = float(P[i][0]) * sc
				var z: float = float(P[i][1]) * sc
				var hb: float = hr[i]
				var a := atan2(z, x)
				var ond: float = float(SAIA[r][3]) * (0.6 * sin(a * 5.0 + r * 1.7) + 0.4 * sin(a * 11.0 + r * 0.6))
				var y: float = hb * float(SAIA[r][1]) + float(SAIA[r][2]) * (1.0 - float(SAIA[r][1])) + ond
				if r == 0:
					y = hb - 0.4                # encosta embaixo da beirada do terreno (sem fresta)
				ring.append(Vector3(x, y, z))
				cols.append(areia.lerp(rocha, clampf((y - 60.0) / 120.0, 0.0, 1.0)))
			rings.append([ring, cols])
		for r in SAIA.size() - 1:
			var a0: PackedVector3Array = rings[r][0]
			var c0: PackedColorArray = rings[r][1]
			var a1: PackedVector3Array = rings[r + 1][0]
			var c1: PackedColorArray = rings[r + 1][1]
			for i in n:
				var k := (i + 1) % n
				for v in [[a0[i], c0[i]], [a1[i], c1[i]], [a1[k], c1[k]], [a0[i], c0[i]], [a1[k], c1[k]], [a0[k], c0[k]]]:
					st.set_color(v[1])
					st.add_vertex(v[0])
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		var mi := MeshInstance3D.new()
		mi.name = "saia"
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor.add_child(cs)
	floor.position.y = 10.0
	add_child(floor)

## MAPA DO CONTRA SQUAD: piso invisível bem embaixo do chão (que fica em y 20). Como o fundo do mar da ilha: quem cai
## num buraco da colisão passa de y -0,5 e o jogador volta para cima do chão (player.gd _no_vazio / _resgate_vazio)
func _cs1_piso() -> void:
	var floor := StaticBody3D.new()
	floor.name = "piso_seguranca"
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor.add_child(cs)
	floor.position.y = -14.0
	add_child(floor)

## média móvel circular (w pontos para cada lado) das alturas da beirada
static func _suave(h: Array, w: int) -> PackedFloat32Array:
	var n := h.size()
	var out := PackedFloat32Array()
	out.resize(n)
	if w <= 0 or n == 0:
		for i in n:
			out[i] = float(h[i])
		return out
	var s := 0.0
	for d in range(-w, w + 1):
		s += float(h[(d + n) % n])
	for i in n:
		out[i] = s / float(2 * w + 1)
		s += float(h[(i + w + 1) % n]) - float(h[(i - w + n) % n])
	return out

## RELEVO: altura só do terreno (sem prédios) em (x, z), a mesma da colisão em mapa de alturas dos blocos (a mesma
## divisão em dois triângulos por quadrado da HeightMapShape3D: (i,j) (i+1,j) (i,j+1) e (i+1,j) (i+1,j+1) (i,j+1)).
## NAN fora dos blocos. Os bots usam para nunca ficar embaixo da terra (scripts/bots.gd): um raio que nasce dentro do
## terreno não acha o chão e ia direto até o piso de segurança, e o bot andava lá embaixo a partida inteira.
const REL_Q := 256.0
var _rel := {}               # Vector2i(célula de 256 m) -> [[xf, inv, w, d, alturas, x0, z0, x1, z1], ...]
var _rel_ok := false

func _relevo() -> void:
	_rel_ok = true
	_rel.clear()
	var gx := global_transform if is_inside_tree() else Transform3D.IDENTITY
	for t in get_children():
		var ch := t.get_node_or_null("terreno/chao")
		if ch == null:
			continue
		for c in ch.get_children():
			var cs := c as CollisionShape3D
			if cs == null or not (cs.shape is HeightMapShape3D):
				continue
			var hm := cs.shape as HeightMapShape3D
			var w := hm.map_width
			var d := hm.map_depth
			var hs: PackedFloat32Array = hm.map_data
			if w < 2 or d < 2 or hs.size() < w * d:
				continue
			# do formato até o mapa sem depender da árvore (só escala e posição, sem giro)
			var xf := cs.transform
			var p: Node = ch
			while p != null and p != self:
				if p is Node3D:
					xf = (p as Node3D).transform * xf
				p = p.get_parent()
			xf = gx * xf
			var a := xf * Vector3(-(w - 1) * 0.5, 0.0, -(d - 1) * 0.5)
			var b := xf * Vector3((w - 1) * 0.5, 0.0, (d - 1) * 0.5)
			var e := [xf, xf.affine_inverse(), w, d, hs, minf(a.x, b.x), minf(a.z, b.z), maxf(a.x, b.x), maxf(a.z, b.z)]
			for cx in range(floori(float(e[5]) / REL_Q), floori(float(e[7]) / REL_Q) + 1):
				for cz in range(floori(float(e[6]) / REL_Q), floori(float(e[8]) / REL_Q) + 1):
					var k := Vector2i(cx, cz)
					if not _rel.has(k):
						_rel[k] = []
					(_rel[k] as Array).append(e)

func terreno_h(x: float, z: float) -> float:
	if not _rel_ok:
		_relevo()
	var l = _rel.get(Vector2i(floori(x / REL_Q), floori(z / REL_Q)))
	if l == null:
		return NAN
	for e in l:
		if x < float(e[5]) or x > float(e[7]) or z < float(e[6]) or z > float(e[8]):
			continue
		var w: int = e[2]
		var d: int = e[3]
		var hs: PackedFloat32Array = e[4]
		var lp: Vector3 = (e[1] as Transform3D) * Vector3(x, 0.0, z)
		var fx := clampf(lp.x + (w - 1) * 0.5, 0.0, float(w - 1))
		var fz := clampf(lp.z + (d - 1) * 0.5, 0.0, float(d - 1))
		var i := mini(int(fx), w - 2)
		var j := mini(int(fz), d - 2)
		var u := fx - float(i)
		var v := fz - float(j)
		var h00 := hs[j * w + i]
		var h10 := hs[j * w + i + 1]
		var h01 := hs[(j + 1) * w + i]
		var h11 := hs[(j + 1) * w + i + 1]
		var h := (h00 + (h10 - h00) * u + (h01 - h00) * v) if u + v <= 1.0 else (h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v))
		return ((e[0] as Transform3D) * Vector3(lp.x, h, lp.z)).y
	return NAN

## altura do chão (terreno, rua, telhado) num ponto: raio de cima para baixo
var _gq: PhysicsRayQueryParameters3D = null      # um só, reaproveitado (antes: um objeto novo a cada chamada)
func ground(x: float, z: float, from_y := 400.0) -> float:
	if _gq == null:
		_gq = PhysicsRayQueryParameters3D.new()      # mesma coisa do create(): todas as camadas, sem exceções
	_gq.from = Vector3(x, from_y, z)
	_gq.to = Vector3(x, -30, z)
	var r := get_world_3d().direct_space_state.intersect_ray(_gq)
	return (r.position as Vector3).y if r else 0.0
