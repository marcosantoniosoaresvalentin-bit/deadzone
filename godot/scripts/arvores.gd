## ÁRVORES do mapa do clássico/ranqueado (posições em res://map/arvores.json, feitas por tools/place_arvores.gd;
## modelos em res://assets/props/arvore, feitos por tools/build_arvore.gd).
## Três níveis de detalhe por pé, escolhidos no shader pela distância de cada árvore até a câmera:
##   perto (tronco inteiro + copa de placas), meio (tronco grosso + copa) e a foto da árvore (duas placas
##   cruzadas); as distâncias de cada nível ficam em distancias.gd ARVORE (pela qualidade e pelo degrau da qualidade
##   automática) e são relidas quando mudam (aplicar_dist). As MultiMesh ficam em quadrados do mapa (menores para os
##   níveis pesados) só para a câmera não mandar desenhar o que está longe ou fora da tela.
##   Nos níveis perto e meio cada quadrado só manda os pés que podem estar na faixa (_filtra, refeito quando a
##   câmera anda MARGEM): antes ia o quadrado inteiro e o shader sumia com o resto, mas cada pé sumido ainda
##   custava os vértices (na Baixa, ~12 pés de 5,5 mil triângulos para 2 de fato perto).
## Colisão: um cilindro no tronco de cada pé (direto no PhysicsServer, sem nós), barra gente, carro e tiro.
extends Node3D

const DATA := "res://map/arvores.json"
const DIR := "res://assets/props/arvore/"
const DIST = preload("res://scripts/distancias.gd")
## tamanho do quadrado de cada nível (perto, meio, longe)
const CELL := [32.0, 64.0, 256.0]
const MARGEM := 4.0

var mats: Array[ShaderMaterial] = []
var _mats_lv := [[], [], []]     # materiais de cada nível (rmin/rmax do shader)
var _mis_lv := [[], [], []]      # [quadrado, meia diagonal] de cada nível (faixa de visibilidade do quadrado)
## níveis perto (0) e meio (1): Vector2i do quadrado -> {mi, mm, tf: transformações dos pés, pos: onde estão}
var quadros := [{}, {}]
var faixas := []
var ativos := [{}, {}]
var ult_cam := Vector3(INF, INF, INF)
var _fv := 0                                # versão das faixas (quadrado perto/meio guarda a dele em "fv")
var _cam_mat := Vector3(INF, INF, INF)      # última posição da câmera mandada aos materiais
var bodies: Array[RID] = []
var shapes: Array[RID] = []

func _ready() -> void:
	if not FileAccess.file_exists(DATA):
		return
	var L: Array = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	add_to_group("dz_dist")
	var ranges := _faixas()
	faixas = ranges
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
			(_mats_lv[lv] as Array).append(m)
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
			var tf := []
			var pos := PackedVector3Array()
			for j in ids.size():
				var i: int = ids[j]
				var s := float(L[i + 4])
				var p := Vector3(float(L[i]), float(L[i + 1]) - 0.12 * s, float(L[i + 2]))
				ymin = minf(ymin, p.y)
				var t := Transform3D(Basis(Vector3.UP, float(L[i + 3])).scaled(Vector3.ONE * s), p - c)
				mm.set_instance_transform(j, t)
				tf.append(t)
				pos.append(p)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = c
			if lv < 2:
				# a caixa do quadrado inteiro (a lista de pés muda, a caixa para a câmera cortar fica a mesma)
				mi.custom_aabb = mm.get_aabb()
				mm.visible_instance_count = 0
				mi.visible = false
				# quem mostra e esconde estes quadrados é só o _filtra (o main.gd não mexe neles no ar)
				mi.set_meta("filtra", true)
				(quadros[lv] as Dictionary)[k] = {"mi": mi, "mm": mm, "tf": tf, "pos": pos}
			# o quadrado inteiro só some quando nenhuma árvore dele pode estar na faixa deste nível
			mi.visibility_range_begin = maxf(0.0, float(ranges[lv][0]) - half_diag)
			mi.visibility_range_end = float(ranges[lv][1]) + half_diag
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lv == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			(_mis_lv[lv] as Array).append([mi, half_diag])
	_collision(L)
	_sombra_meio()

## árvores do nível meio com sombra (distancias.gd ARVORE_SOMBRA_MEIO: Alta para cima, saem no 2º degrau automático).
## Ligar/desligar sombra não troca o shader de quem já desenha (só entra ou sai do passe da sombra)
var _som_meio := false
func _sombra_meio() -> void:
	var on := DIST.arvore_sombra_meio()
	if on == _som_meio:
		return
	_som_meio = on
	var cs := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for e in _mis_lv[1]:
		var mi = e[0]
		if is_instance_valid(mi):
			(mi as MultiMeshInstance3D).cast_shadow = cs

## [[começo, fim] de cada nível] na qualidade e no degrau automático de agora (distancias.gd ARVORE)
func _faixas() -> Array:
	var f: Array = DIST.arvore()
	return [[0.0, float(f[0])], [float(f[0]), float(f[1])], [float(f[1]), float(f[2])]]

## a qualidade (ou o degrau da qualidade automática) mudou: novas faixas nos shaders, nos quadrados e no filtro
func aplicar_dist() -> void:
	_sombra_meio()
	var ranges := _faixas()
	if ranges == faixas:
		return
	faixas = ranges
	_fv += 1
	for lv in 3:
		for m in _mats_lv[lv]:
			(m as ShaderMaterial).set_shader_parameter("rmin", ranges[lv][0])
			(m as ShaderMaterial).set_shader_parameter("rmax", ranges[lv][1])
		if lv < 2:
			# perto e meio: só os quadrados na tela mudam já; os escondidos (quase todos) recebem a faixa nova quando o
			# _filtra for mostrar (escondido não desenha: a faixa dele não muda nada na tela)
			var Q: Dictionary = quadros[lv]
			for k in ativos[lv]:
				_faixa_q(lv, Q[k])
			continue
		for e in _mis_lv[lv]:
			var mi := e[0] as MultiMeshInstance3D
			if is_instance_valid(mi):
				mi.visibility_range_begin = maxf(0.0, float(ranges[lv][0]) - float(e[1]))
				mi.visibility_range_end = float(ranges[lv][1]) + float(e[1])
	ult_cam = Vector3(INF, INF, INF)        # refaz o filtro dos pés no próximo quadro

## faixa de visibilidade de um quadrado perto/meio na versão atual das faixas (mesma conta do _ready); sem "fv" o
## quadrado ainda tem a faixa que o _ready deu (versão 0)
func _faixa_q(lv: int, C: Dictionary) -> void:
	if int(C.get("fv", 0)) == _fv:
		return
	C["fv"] = _fv
	var o = C.get("mi")
	if not is_instance_valid(o):
		return
	var mi := o as MultiMeshInstance3D
	var hd: float = float(CELL[lv]) * 0.7072 + 6.0      # meia diagonal do quadrado (como no _ready)
	mi.visibility_range_begin = maxf(0.0, float(faixas[lv][0]) - hd)
	mi.visibility_range_end = float(faixas[lv][1]) + hd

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
	if p != _cam_mat:
		# câmera parada: o mesmo valor não vai de novo (cada envio marca o material para ser reenviado à placa)
		_cam_mat = p
		for m in mats:
			m.set_shader_parameter(&"cam", p)
	if p.distance_squared_to(ult_cam) > MARGEM * MARGEM:
		ult_cam = p
		_filtra(p)

## perto e meio: em cada quadrado perto da câmera, só os pés a até MARGEM da faixa do nível vão para a lista
## (o shader escolhe pé a pé, então a lista só precisa conter todos que podem estar na faixa até a próxima vez)
func _filtra(p: Vector3) -> void:
	for lv in 2:
		var cell: float = CELL[lv]
		var r0: float = maxf(0.0, float(faixas[lv][0]) - MARGEM)
		var r1: float = float(faixas[lv][1]) + MARGEM
		var D: Dictionary = quadros[lv]
		var novos := {}
		for cx in range(floori((p.x - r1) / cell), floori((p.x + r1) / cell) + 1):
			for cz in range(floori((p.z - r1) / cell), floori((p.z + r1) / cell) + 1):
				var k := Vector2i(cx, cz)
				if not D.has(k):
					continue
				var C: Dictionary = D[k]
				var pos: PackedVector3Array = C.pos
				var tf: Array = C.tf
				var mm: MultiMesh = C.mm
				var n := 0
				for j in pos.size():
					var d := pos[j].distance_to(p)
					if d >= r0 and d < r1:
						mm.set_instance_transform(n, tf[j])
						n += 1
				mm.visible_instance_count = n
				if n > 0:
					_faixa_q(lv, C)        # a faixa da versão atual antes de aparecer
					novos[k] = true
				(C.mi as Node3D).visible = n > 0
		for k in ativos[lv]:
			if not novos.has(k):
				var C: Dictionary = D[k]
				(C.mm as MultiMesh).visible_instance_count = 0
				(C.mi as Node3D).visible = false
		ativos[lv] = novos

func _exit_tree() -> void:
	for b in bodies:
		PhysicsServer3D.free_rid(b)
	for s in shapes:
		PhysicsServer3D.free_rid(s)
	bodies.clear()
	shapes.clear()
