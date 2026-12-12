## Pneu furado no buggy (buggy.gd cria este nó no primeiro furo e chama tick a cada passo da física):
##  - FAÍSCA: o aro raspando no duro (asfalto, calçada, piso, ponte) solta faíscas para trás, com o som do metal
##    arrastando (mais forte quanto mais rápido);
##  - RISCO: na terra, grama, cascalho e areia o aro abre um sulco no chão: fundo escuro no meio e a terra
##    revirada mais clara dos dois lados (fita de malha colada no chão com o perfil numa textura de gradiente, o
##    Compatibility não tem decal), que some aos poucos;
##  - ESTOURO: pedaços de borracha voando, poeira e o estouro.
## O tipo de chão vem do mapa dos passos (steps.gd): o terreno diz o que tem em cima; caixa de colisão (piso, ponte,
## calçada) conta como duro.
extends Node3D

const Steps = preload("res://scripts/steps.gd")
const Fx = preload("res://scripts/veh_fx.gd")
const RISCO_PASSO := 0.3        # um ponto do sulco a cada isso (m) andado
const RISCO_LARG := 0.36        # largura do sulco com a terra revirada dos lados (m)
const RISCO_VIDA := 45.0        # some aos poucos até isso (s)
const RISCO_MAX := 320          # pontos no total (os mais velhos saem)
const V_MIN := 1.2              # abaixo disso (m/s) o aro não raspa

var car                         # o buggy (buggy.gd)
var _sp := []                   # faíscas de cada roda (null até precisar)
var _tr := []                   # sulcos de cada roda: lista de trechos; trecho = [[ponto, lado, quando], ...]
var _ult := []                  # último ponto do sulco de cada roda (null: o próximo começa trecho novo)
var _n := 0
var _t := 0.0
var _im: ImmediateMesh
var _mi: MeshInstance3D
var _mat: StandardMaterial3D
var _refaz := 0.0
var _mudou := false
var _som: AudioStreamPlayer3D

func setup(c) -> void:
	car = c
	for i in (car._wheels as Array).size():
		_sp.append(null)
		_tr.append([])
		_ult.append(null)
	top_level = true                    # faíscas e sulcos ficam no mundo (não andam com o carro)
	_som = AudioStreamPlayer3D.new()
	var st: AudioStream = load("res://assets/sfx/veiculos/aro_raspando.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	_som.stream = st
	_som.unit_size = 7.0
	_som.max_distance = 110.0
	_som.position = Vector3(0, 0.3, 0)
	(car as Node).add_child(_som)

func _ready() -> void:
	global_transform = Transform3D.IDENTITY

## a cada passo da física do carro (dirigindo aqui ou seguindo o parceiro que dirige)
func tick(dt: float) -> void:
	_t += dt
	var v: Vector3 = car._lv()
	var sp := v.length()
	var raspa := 0.0                    # metal no duro (som forte)
	var terra := 0.0                    # aro afundando na terra (som abafado)
	var W: Array = car._wheels
	for i in W.size():
		var vw := W[i] as VehicleWheel3D
		var no_chao: bool = car.tem_furo(i) and not car.dead and sp > V_MIN and vw.is_in_contact()
		var duro := false
		var cp := Vector3.ZERO
		var cn := Vector3.UP
		if no_chao:
			cp = vw.get_contact_point()
			cn = vw.get_contact_normal()
			if cn.length_squared() < 0.5:
				cn = Vector3.UP
			duro = _duro(vw, cp)
		var ps: CPUParticles3D = _sp[i]
		if no_chao and duro:
			if ps == null:
				ps = _faisca()
				_sp[i] = ps
			ps.global_position = cp + cn * 0.04
			var tras := -v / maxf(sp, 0.01)
			ps.direction = (tras + cn * 0.45).normalized()
			ps.initial_velocity_min = 2.0 + sp * 0.15
			ps.initial_velocity_max = 4.0 + sp * 0.3
			ps.emitting = true
			raspa = maxf(raspa, clampf(sp / 14.0, 0.25, 1.0))
		elif ps != null:
			ps.emitting = false
		if no_chao and not duro:
			_marca(i, cp, cn, v)
			terra = maxf(terra, clampf(sp / 14.0, 0.2, 1.0))
		else:
			_ult[i] = null
	_audio(dt, raspa, terra)
	_refaz -= dt
	if _n > 0 and (_mudou and _refaz <= 0.0 or _refaz <= -0.6):
		_refaz = 0.12
		_mudou = false
		_malha()

## chão duro embaixo da roda?
func _duro(vw: VehicleWheel3D, cp: Vector3) -> bool:
	var b := vw.get_contact_body()
	if b == null or b.name != "chao":
		return true                     # piso, ponte, calçada de concreto (caixa de colisão), outro carro
	if Steps.arena:
		return true
	var g := Steps.code_at(cp.x, cp.z) & 15
	return g >= 1 and g <= 5

## faísca: riscos de luz (duas fitas finas em cruz, alinhadas com a velocidade de cada uma: de qualquer lado aparece
## um risco) somando cor no que está atrás, para aparecer de dia
func _faisca() -> CPUParticles3D:
	var ps := _faisca_nova()
	ps.amount = 34
	ps.lifetime = 0.3
	ps.direction = Vector3.BACK
	ps.spread = 26.0
	ps.initial_velocity_min = 3.0
	ps.initial_velocity_max = 6.0
	ps.emitting = false
	add_child(ps)
	return ps

static var _f_mesh: ArrayMesh
static var _f_mat: StandardMaterial3D
static func _faisca_nova() -> CPUParticles3D:
	if _f_mesh == null:
		const W := 0.03
		const L := 0.26
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for k in 2:
			var ax := Vector3(W * 0.5, 0, 0) if k == 0 else Vector3(0, 0, W * 0.5)
			var b := v.size()
			v.append_array([-ax - Vector3(0, L * 0.5, 0), ax - Vector3(0, L * 0.5, 0), ax + Vector3(0, L * 0.5, 0), -ax + Vector3(0, L * 0.5, 0)])
			uv.append_array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
			idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		_f_mesh = ArrayMesh.new()
		_f_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		# o risco: miolo claro no meio da largura; a cabeça (para onde voa) forte e a cauda sumindo
		var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 16:
				var u := absf((x + 0.5) / 16.0 * 2.0 - 1.0)
				var a := pow(1.0 - u, 1.6) * pow(1.0 - (y + 0.5) / 64.0, 0.8)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = ImageTexture.create_from_image(img)
		_f_mat = m
	var ps := CPUParticles3D.new()
	ps.local_coords = false
	ps.particle_flag_align_y = true
	ps.mesh = _f_mesh
	ps.material_override = _f_mat
	ps.gravity = Vector3(0, -9.8, 0)
	ps.damping_min = 0.5
	ps.damping_max = 1.5
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.25
	var cr := Gradient.new()
	cr.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	cr.colors = PackedColorArray([Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.62, 0.18, 1.0), Color(0.8, 0.2, 0.05, 0.0)])
	ps.color_ramp = cr
	return ps

## pedaços de borracha do estouro
static var _b_mesh: BoxMesh
static var _b_mat: StandardMaterial3D
static func _borracha() -> CPUParticles3D:
	if _b_mesh == null:
		_b_mesh = BoxMesh.new()
		_b_mesh.size = Vector3(0.09, 0.025, 0.06)
		_b_mat = StandardMaterial3D.new()
		_b_mat.albedo_color = Color(0.06, 0.06, 0.06)
		_b_mat.roughness = 0.95
	var ps := CPUParticles3D.new()
	ps.mesh = _b_mesh
	ps.material_override = _b_mat
	return ps

## shaders da faísca e dos pedaços de borracha prontos no carregamento (sem engasgo no primeiro pneu furado): um
## pouco de cada, minúsculo, na frente da câmera
static func warm(host: Node) -> void:
	if not host.is_inside_tree():
		return
	var cam := host.get_viewport().get_camera_3d()
	if cam == null:
		return
	for ps: CPUParticles3D in [_faisca_nova(), _borracha()]:
		ps.name = "AquecerPneu"
		ps.amount = 2
		ps.lifetime = 0.4
		ps.local_coords = true
		ps.gravity = Vector3.ZERO
		ps.initial_velocity_min = 0.0
		ps.initial_velocity_max = 0.0
		ps.scale_amount_min = 0.002
		ps.scale_amount_max = 0.002
		ps.position = Vector3(0, 0, -0.6)
		ps.emitting = true
		cam.add_child(ps)
		cam.get_tree().create_timer(0.5).timeout.connect(ps.queue_free)

## mais um ponto no sulco da roda i (só a cada RISCO_PASSO andado)
func _marca(i: int, cp: Vector3, cn: Vector3, v: Vector3) -> void:
	var fw := v - cn * v.dot(cn)
	if fw.length() < 0.2:
		return
	fw = fw.normalized()
	var p := cp + cn * 0.03
	var u = _ult[i]
	if u != null and (u as Vector3).distance_to(p) < RISCO_PASSO:
		return
	var tr: Array = _tr[i]
	if u == null or (u as Vector3).distance_to(p) > RISCO_PASSO * 5.0 or tr.is_empty():
		tr.append([])
	(tr[tr.size() - 1] as Array).append([p, cn.cross(fw).normalized() * RISCO_LARG * 0.5, _t])
	_ult[i] = p
	_n += 1
	_mudou = true
	while _n > RISCO_MAX:
		_tira_velho()

## tira o ponto mais velho de todos (o primeiro de algum trecho)
func _tira_velho() -> void:
	var bi := -1
	var bt := 1e18
	for i in _tr.size():
		var tr: Array = _tr[i]
		if tr.is_empty() or (tr[0] as Array).is_empty():
			continue
		var t0: float = tr[0][0][2]
		if t0 < bt:
			bt = t0
			bi = i
	if bi < 0:
		_n = 0
		return
	var tr: Array = _tr[bi]
	(tr[0] as Array).pop_front()
	_n -= 1
	if (tr[0] as Array).size() < 2:
		_n -= (tr[0] as Array).size()
		tr.pop_front()

## refaz a fita dos sulcos (some aos poucos com o tempo)
func _malha() -> void:
	# tira o que já sumiu
	for tr in _tr:
		while not (tr as Array).is_empty():
			var seg: Array = tr[0]
			while not seg.is_empty() and _t - float(seg[0][2]) > RISCO_VIDA:
				seg.pop_front()
				_n -= 1
			if seg.size() < 2:
				_n -= seg.size()
				(tr as Array).pop_front()
			else:
				break
	_n = maxi(_n, 0)
	if _im == null:
		_im = ImmediateMesh.new()
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		# perfil do sulco de lado a lado: borda some, terra revirada clara, fundo escuro no meio
		var g := Gradient.new()
		var berm := Color(0.4, 0.31, 0.2)
		var crista := Color(0.47, 0.37, 0.25)
		var fundo := Color(0.15, 0.11, 0.075)
		var meio := Color(0.09, 0.07, 0.05)
		g.offsets = PackedFloat32Array([0.0, 0.15, 0.27, 0.37, 0.5, 0.63, 0.73, 0.85, 1.0])
		g.colors = PackedColorArray([Color(berm, 0.0), Color(berm, 0.7), Color(crista, 0.85), Color(fundo, 0.92),
			Color(meio, 0.96), Color(fundo, 0.92), Color(crista, 0.85), Color(berm, 0.7), Color(berm, 0.0)])
		var gt := GradientTexture1D.new()
		gt.gradient = g
		gt.width = 64
		_mat.albedo_texture = gt
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.roughness = 1.0
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mi = MeshInstance3D.new()
		_mi.mesh = _im
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mi)
	_im.clear_surfaces()
	var aberto := false
	for tr in _tr:
		for seg in tr:
			var S: Array = seg
			if S.size() < 2:
				continue
			if not aberto:
				_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
				aberto = true
			for k in S.size() - 1:
				var a: Array = S[k]
				var b: Array = S[k + 1]
				var pa: Vector3 = a[0]
				var pb: Vector3 = b[0]
				var la: Vector3 = a[1]
				var lb: Vector3 = b[1]
				var ca := _cor(float(a[2]), k == 0)
				var cb := _cor(float(b[2]), k + 1 == S.size() - 1)
				var n := (lb + la).cross(pb - pa).normalized()
				if n.y < 0.0:
					n = -n
				for q in [[pa - la, ca, 0.0], [pa + la, ca, 1.0], [pb + lb, cb, 1.0], [pa - la, ca, 0.0], [pb + lb, cb, 1.0], [pb - lb, cb, 0.0]]:
					_im.surface_set_normal(n)
					_im.surface_set_color(q[1])
					_im.surface_set_uv(Vector2(q[2], 0.5))
					_im.surface_add_vertex(q[0])
	if aberto:
		_im.surface_end()

## quanto do sulco aparece (a cor vem do gradiente): some no fim da vida; as pontas do trecho mais fracas
func _cor(quando: float, ponta: bool) -> Color:
	var k := clampf(1.0 - (_t - quando) / RISCO_VIDA, 0.0, 1.0)
	return Color(1.0, 1.0, 1.0, minf(1.0, k * 3.0) * (0.55 if ponta else 1.0))

func _audio(dt: float, raspa: float, terra: float) -> void:
	var alvo := maxf(raspa, terra * 0.45)
	if alvo <= 0.01:
		if _som.playing:
			_som.volume_db = move_toward(_som.volume_db, -40.0, dt * 60.0)
			if _som.volume_db <= -39.0:
				_som.stop()
		return
	if not _som.playing:
		_som.volume_db = -30.0
		_som.play()
	var vol := lerpf(-12.0, 2.0, alvo) if raspa > 0.0 else lerpf(-20.0, -10.0, terra)
	_som.volume_db = move_toward(_som.volume_db, vol, dt * 50.0)
	_som.pitch_scale = lerpf(0.8, 1.25, raspa) if raspa > 0.0 else 0.55

## o pneu da roda i estourou: pedaços de borracha, poeira e o estouro
func estouro(i: int) -> void:
	var vw := (car._wheels as Array)[i] as Node3D
	var at := vw.global_position
	var sc: Node = (car as Node).get_tree().current_scene
	var fora: Vector3 = (car as Node3D).global_basis.x * signf(vw.position.x)
	var ps := _borracha()
	ps.one_shot = true
	ps.amount = 16
	ps.lifetime = 1.6
	ps.explosiveness = 1.0
	ps.direction = (fora + Vector3.UP * 0.8).normalized()
	ps.spread = 70.0
	ps.initial_velocity_min = 2.5
	ps.initial_velocity_max = 7.0
	ps.gravity = Vector3(0, -12.0, 0)
	ps.angular_velocity_min = -540.0
	ps.angular_velocity_max = 540.0
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.4
	sc.add_child(ps)
	ps.global_position = at
	ps.emitting = true
	sc.get_tree().create_timer(2.4).timeout.connect(ps.queue_free)
	Fx._ps(sc, at - Vector3(0, 0.25, 0), 14, 1.1, 0.8, 2.6, Color(0.5, 0.47, 0.42, 0.55), Vector2(0.35, 0.9), 0.25)
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/sfx/veiculos/pneu_estouro.ogg")
	a.unit_size = 12.0
	a.max_distance = 170.0
	sc.add_child(a)
	a.global_position = at
	a.play()
	a.finished.connect(a.queue_free)
