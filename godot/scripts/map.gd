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

## trees: árvores (scripts/arvores.gd) só no clássico/ranqueado; o Contra Squad usa o mapa sem elas
func build(trees := true) -> void:
	for p in tile_paths():
		var ps: PackedScene = ResourceLoader.load_threaded_get(p) if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED else load(p)
		if ps:
			add_child(ps.instantiate())
	_sea()
	_ramps()
	add_child(load("res://scripts/base_militar.gd").new())
	if trees and Game.sel.get("tab", "br") != "sq":
		var t: Node3D = load("res://scripts/arvores.gd").new()
		t.name = "Arvores"
		add_child(t)

## ESCADAS: cada rampa do jogo antigo vira uma cunha sólida (do chão do lance até o degrau de cima):
## dá para subir andando (inclinação menor que o limite do personagem) e não sobra vão embaixo/atrás da
## escada para entrar ou se esconder. res://map/ramps.json: [x0, x1, z0, z1, eixo(0=x,1=z), a0, a1, y0, y1]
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
func ground(x: float, z: float, from_y := 400.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -30, z))
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return (r.position as Vector3).y if r else 0.0
