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
