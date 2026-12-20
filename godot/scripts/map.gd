## Mapa real do Deadzone (4 × 4 km), convertido do jogo antigo em blocos de 256 m (res://map/tiles):
## terreno com os 4 solos, prédios por fora (vistos de longe) e por dentro (só de perto), objetos
## repetidos em MultiMesh, colisões (paredes, muros, pisos e chão), mar.
class_name DZMap
extends Node3D

const TILES_LIST := "res://map/tiles.json"

## todos os blocos (o carregamento da partida já pede todos em segundo plano)
static func tile_paths() -> Array:
	var out := []
	if not FileAccess.file_exists(TILES_LIST):
		return out
	for k in JSON.parse_string(FileAccess.get_file_as_string(TILES_LIST)):
		out.append("res://map/tiles/t_%s.scn" % k)
	return out

## blocos já montados pela tela de carregamento (fora do mundo, poucos por quadro): caminho -> bloco (null: não deu,
## build() tenta de novo). Antes os 146 blocos eram montados todos no primeiro quadro da partida.
static var prontos := {}

## tela de carregamento: monta os blocos que já terminaram de carregar até gastar `ms` neste quadro; devolve quantos
## já estão prontos
static func preparar(ms: float) -> int:
	var t0 := Time.get_ticks_usec()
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

## saiu antes de a partida começar: os blocos montados fora do mundo são apagados (senão ficam soltos na memória)
static func descartar_prontos() -> void:
	for t in prontos.values():
		if is_instance_valid(t):
			(t as Node).free()
	prontos.clear()

## trees: árvores (scripts/arvores.gd) só no clássico/ranqueado; o Contra Squad usa o mapa sem elas
## Os detalhes dos prédios e as malhas de sombra entram e saem da memória por setor (scripts/setores.gd).
func build(trees := true) -> void:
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
	_sea()
	_ramps()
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
	const RAMPS := "res://map/ramps.json"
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
func _sea() -> void:
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SEA_IN, SEA_IN)
	sea.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://map/shaders/water.gdshader")
	sea.material_override = wm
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

## altura do chão (terreno, rua, telhado) num ponto: raio de cima para baixo
var _gq: PhysicsRayQueryParameters3D = null      # um só, reaproveitado (antes: um objeto novo a cada chamada)
func ground(x: float, z: float, from_y := 400.0) -> float:
	if _gq == null:
		_gq = PhysicsRayQueryParameters3D.new()      # mesma coisa do create(): todas as camadas, sem exceções
	_gq.from = Vector3(x, from_y, z)
	_gq.to = Vector3(x, -30, z)
	var r := get_world_3d().direct_space_state.intersect_ray(_gq)
	return (r.position as Vector3).y if r else 0.0
