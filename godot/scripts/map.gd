## Mapa real do Deadzone (4 × 4 km), convertido do jogo antigo em blocos de 256 m (res://map/tiles):
## terreno com os 4 solos, prédios por fora (vistos de longe) e por dentro (só de perto), árvores e objetos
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

func build() -> void:
	for p in tile_paths():
		var ps: PackedScene = ResourceLoader.load_threaded_get(p) if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED else load(p)
		if ps:
			add_child(ps.instantiate())
	_sea()
	_ramps()
	add_child(load("res://scripts/base_militar.gd").new())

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

func _sea() -> void:
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12000, 12000)
	pm.subdivide_width = 0
	sea.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://map/shaders/water.gdshader")
	sea.material_override = wm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	var deep := MeshInstance3D.new()
	var dm := PlaneMesh.new()
	dm.size = Vector2(12000, 12000)
	deep.mesh = dm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("0d3550")
	mm.roughness = 0.97
	deep.material_override = mm
	deep.position.y = -14.05
	add_child(deep)

## altura do chão (terreno, rua, telhado) num ponto: raio de cima para baixo
func ground(x: float, z: float, from_y := 400.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -30, z))
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return (r.position as Vector3).y if r else 0.0
