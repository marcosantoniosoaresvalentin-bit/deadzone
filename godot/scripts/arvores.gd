## ÁRVORES do mapa do clássico/ranqueado (posições em res://map/arvores.json, feitas por tools/place_arvores.gd;
## modelos em res://assets/props/arvore, feitos por tools/build_arvore.gd).
## Três níveis de detalhe por pé, escolhidos no shader pela distância de cada árvore até a câmera:
##   perto (tronco inteiro + copa de placas) até R_PERTO, meio (tronco grosso + copa) até R_MEIO e a foto
##   da árvore (duas placas cruzadas) até R_LONGE. As MultiMesh ficam em quadrados do mapa (menores para os
##   níveis pesados) só para a câmera não mandar desenhar o que está longe ou fora da tela.
## Colisão: um cilindro no tronco de cada pé (direto no PhysicsServer, sem nós), barra gente, carro e tiro.
extends Node3D

const DATA := "res://map/arvores.json"
const DIR := "res://assets/props/arvore/"
const R_PERTO := 38.0
const R_MEIO := 110.0
const R_LONGE := 1100.0
## tamanho do quadrado de cada nível (perto, meio, longe)
const CELL := [32.0, 64.0, 256.0]

var mats: Array[ShaderMaterial] = []
var bodies: Array[RID] = []
var shapes: Array[RID] = []

func _ready() -> void:
	if not FileAccess.file_exists(DATA):
		return
	var L: Array = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	# qualidade Baixa: o nível mais pesado só bem perto
	var rp := R_PERTO if Game.quality() > 0 else 22.0
	var ranges := [[0.0, rp], [rp, R_MEIO], [R_MEIO, R_LONGE]]
	var names := ["perto", "meio", "longe"]
	for lv in 3:
		var src: ArrayMesh = load(DIR + names[lv] + ".res")
		var mesh := ArrayMesh.new()
		for s in src.get_surface_count():
			mesh.add_surface_from_arrays(src.surface_get_primitive_type(s), src.surface_get_arrays(s))
			var m := (src.surface_get_material(s) as ShaderMaterial).duplicate() as ShaderMaterial
			m.set_shader_parameter("rmin", ranges[lv][0])
			m.set_shader_parameter("rmax", ranges[lv][1])
			mesh.surface_set_material(s, m)
			mats.append(m)
		var cell: float = CELL[lv]
		var half_diag := cell * 0.7072 + 6.0
		var groups := {}
		for i in range(0, L.size(), 5):
			var k := Vector2i(floori(float(L[i]) / cell), floori(float(L[i + 2]) / cell))
			if not groups.has(k):
				groups[k] = []
			(groups[k] as Array).append(i)
		for k in groups:
			var ids: Array = groups[k]
			var c := Vector3((k.x + 0.5) * cell, 0.0, (k.y + 0.5) * cell)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = ids.size()
			var ymin := INF
			for j in ids.size():
				var i: int = ids[j]
				var s := float(L[i + 4])
				var p := Vector3(float(L[i]), float(L[i + 1]) - 0.12 * s, float(L[i + 2]))
				ymin = minf(ymin, p.y)
				mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, float(L[i + 3])).scaled(Vector3.ONE * s), p - c))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = c
			# o quadrado inteiro só some quando nenhuma árvore dele pode estar na faixa deste nível
			mi.visibility_range_begin = maxf(0.0, float(ranges[lv][0]) - half_diag)
			mi.visibility_range_end = float(ranges[lv][1]) + half_diag
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lv == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	_collision(L)

func _collision(L: Array) -> void:
	var ps := PhysicsServer3D
	var space := get_world_3d().space
	var bodies_by := {}
	for i in range(0, L.size(), 5):
		var k := Vector2i(floori(float(L[i]) / 256.0), floori(float(L[i + 2]) / 256.0))
		if not bodies_by.has(k):
			var b := ps.body_create()
			ps.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
			ps.body_set_space(b, space)
			ps.body_set_collision_layer(b, 1)
			ps.body_set_collision_mask(b, 0)
			bodies_by[k] = b
			bodies.append(b)
		var s := float(L[i + 4])
		var sh := ps.cylinder_shape_create()
		shapes.append(sh)
		ps.shape_set_data(sh, {"radius": 0.42 * s, "height": 5.0 * s})
		ps.body_add_shape(bodies_by[k], sh, Transform3D(Basis.IDENTITY, Vector3(float(L[i]), float(L[i + 1]) + 2.3 * s, float(L[i + 2]))))

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	for m in mats:
		m.set_shader_parameter("cam", p)

func _exit_tree() -> void:
	for b in bodies:
		PhysicsServer3D.free_rid(b)
	for s in shapes:
		PhysicsServer3D.free_rid(s)
	bodies.clear()
	shapes.clear()
