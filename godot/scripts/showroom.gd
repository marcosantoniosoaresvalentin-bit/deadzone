## VITRINE do inventário (wardrobe.gd): um mundo 3D separado do lobby, desenhado atrás dos painéis.
## Pátio de aeroporto no fim da tarde: pista de concreto com faixas, hangar grande de teto curvo ao fundo,
## torre de controle, luzes de pista, e no meio uma plataforma giratória com o item escolhido sozinho
## (o personagem com a roupa, o veículo inteiro com a skin: carro, moto, helicóptero, avião, planador, paraquedas,
## ou a arma com a skin, grande e flutuando em cima da plataforma, com as chamas da skin acesas).
## A câmera se afasta conforme o tamanho do item, para ele caber inteiro no espaço livre entre os painéis;
## arrastar o dedo gira o item (veículo parado gira devagar sozinho até alguém arrastar).
extends SubViewportContainer

const VS := preload("res://scripts/veh_skin.gd")
const Outfit := preload("res://scripts/outfit.gd")
const GunSkin := preload("res://scripts/gun_skin.gd")

var vp: SubViewport
var stage: Node3D          # o que fica em cima da plataforma (gira)
var cam: Camera3D
var ch: Node3D             # personagem da vitrine
var item: Node3D           # veículo da vitrine
var kind := ""             # "" = personagem
var free_l := 0.0          # espaço livre na tela (x de onde a onde)
var free_r := 0.0
var _spin := 0.0
var _auto := true
var _plat: MeshInstance3D
var _ring: MeshInstance3D
var _cam_to := Transform3D()
var _off_to := 0.0
var _first := true

func setup(screen: Vector2, l: float, r: float) -> void:
	free_l = l
	free_r = r
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	size = screen
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(screen)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	_world()
	stage = Node3D.new()
	vp.add_child(stage)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.1
	cam.far = 2500.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	vp.add_child(cam)
	cam.make_current()
	ch = DZChar.make(DZChar.mine())
	ch.scale = Vector3.ONE * DZChar.S
	Outfit.apply_all(ch)
	stage.add_child(ch)
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap and ap.has_animation("IdleLobby"):
		ap.play("IdleLobby")
	show_char()

# ---------------- o cenário ----------------
func _world() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.36, 0.62)
	sm.sky_horizon_color = Color(0.95, 0.68, 0.45)
	sm.ground_horizon_color = Color(0.55, 0.45, 0.38)
	sm.ground_bottom_color = Color(0.2, 0.18, 0.17)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.56, 0.52)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.0
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, -38, 0)
	sun.light_color = Color(1.0, 0.86, 0.7)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, 150, 0)
	fill.light_color = Color(0.55, 0.65, 0.9)
	fill.light_energy = 0.35
	vp.add_child(fill)
	# pátio: concreto com juntas, faixas amarelas de taxiamento e grama longe
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	g.mesh = pm
	var gm := ShaderMaterial.new()
	var gs := Shader.new()
	gs.code = GROUND
	gm.shader = gs
	g.material_override = gm
	vp.add_child(g)
	# plataforma giratória (o tamanho acompanha o item)
	_plat = MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 1.0
	cy.bottom_radius = 1.04
	cy.height = 0.06
	cy.radial_segments = 64
	_plat.mesh = cy
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.09, 0.09, 0.1)
	pmat.metallic = 0.7
	pmat.roughness = 0.3
	_plat.material_override = pmat
	_plat.position.y = 0.03
	vp.add_child(_plat)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.97
	tm.outer_radius = 1.0
	tm.rings = 64
	_ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.9, 0.1, 0.1)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.12, 0.1)
	rmat.emission_energy_multiplier = 2.0
	_ring.material_override = rmat
	_ring.position.y = 0.06
	vp.add_child(_ring)
	_hangar(Vector3(0, 0, -95))
	_tower(Vector3(-120, 0, -150))
	_tower(Vector3(160, 0, -260))
	for i in 24:
		var x := -230.0 + i * 20.0
		for z in [40.0, 70.0]:
			var l := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.35
			sp.height = 0.5
			l.mesh = sp
			var lm := StandardMaterial3D.new()
			lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lm.albedo_color = Color(1.0, 0.8, 0.35) if z < 50.0 else Color(0.4, 0.7, 1.0)
			l.material_override = lm
			l.position = Vector3(x, 0.2, z)
			vp.add_child(l)

const GROUND := """
shader_type spatial;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float r = length(p);
	vec3 conc = vec3(0.34, 0.34, 0.335) * (0.85 + 0.15 * n(p * 0.35)) * (0.93 + 0.07 * n(p * 3.0));
	// juntas das placas de concreto
	vec2 g = abs(fract(p / 7.5) - 0.5);
	conc *= 1.0 - 0.25 * smoothstep(0.485, 0.5, max(g.x, g.y));
	// faixa amarela de taxiamento em volta da plataforma e linha até o hangar
	float ring = smoothstep(0.18, 0.08, abs(r - 34.0));
	float line = smoothstep(0.18, 0.08, abs(p.x)) * step(p.y, -34.0) * step(-80.0, p.y);
	vec3 col = mix(conc, vec3(0.95, 0.72, 0.1), max(ring, line));
	// pista (faixa escura com tracejado branco) na frente
	float run = step(40.0, p.y) * step(p.y, 70.0);
	vec3 asph = vec3(0.12, 0.12, 0.13) * (0.85 + 0.25 * n(p * 0.8));
	float dash = smoothstep(0.35, 0.25, abs(p.y - 55.0)) * step(0.5, fract(p.x / 24.0));
	asph = mix(asph, vec3(0.92), dash);
	col = mix(col, asph, run);
	// grama longe
	float grass = smoothstep(300.0, 340.0, r);
	col = mix(col, vec3(0.27, 0.34, 0.16) * (0.8 + 0.3 * n(p * 0.05)), grass);
	ALBEDO = col;
	ROUGHNESS = mix(0.85, 0.6, run);
}
"""

## hangar de teto curvo, aberto na frente (cabe o avião)
func _hangar(at: Vector3) -> void:
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.42, 0.44, 0.47)
	wall.metallic = 0.5
	wall.roughness = 0.5
	var inner := StandardMaterial3D.new()
	inner.albedo_color = Color(0.09, 0.095, 0.11)
	inner.roughness = 0.8
	inner.cull_mode = BaseMaterial3D.CULL_DISABLED
	var roof := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 42.0
	cy.bottom_radius = 42.0
	cy.height = 70.0
	cy.radial_segments = 48
	cy.cap_top = false
	cy.cap_bottom = false
	roof.mesh = cy
	roof.material_override = wall
	roof.rotation_degrees = Vector3(90, 0, 0)
	roof.position = at + Vector3(0, -12.0, -30.0)
	vp.add_child(roof)
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(84, 30, 1)
	back.mesh = bm
	back.material_override = inner
	back.position = at + Vector3(0, 15, -64)
	vp.add_child(back)
	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(80, 0.2, 70)
	fl.mesh = fm
	fl.material_override = inner
	fl.position = at + Vector3(0, 0.05, -30)
	vp.add_child(fl)
	# portas abertas (as duas folhas encostadas nos lados) e faixas de aviso
	for sx in [-1.0, 1.0]:
		var d := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(12, 26, 1.2)
		d.mesh = dm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.72, 0.18, 0.14)
		m.roughness = 0.6
		d.material_override = m
		d.position = at + Vector3(sx * 44.0, 13, 4.0)
		vp.add_child(d)
	# luzes dentro do hangar
	for i in 3:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.92, 0.8)
		o.light_energy = 1.6
		o.omni_range = 40.0
		o.position = at + Vector3(-25.0 + i * 25.0, 22, -30)
		vp.add_child(o)

## torre de controle: base, coluna e cabine de vidro
func _tower(at: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.77, 0.74)
	m.roughness = 0.7
	var col := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 3.0
	cy.bottom_radius = 4.0
	cy.height = 34.0
	col.mesh = cy
	col.material_override = m
	col.position = at + Vector3(0, 17, 0)
	vp.add_child(col)
	var cab := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 6.5
	cm.bottom_radius = 5.0
	cm.height = 5.0
	cab.mesh = cm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.15, 0.3, 0.38)
	gm.metallic = 0.8
	gm.roughness = 0.1
	cab.material_override = gm
	cab.position = at + Vector3(0, 36.5, 0)
	vp.add_child(cab)
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 2.0
	tm.bottom_radius = 7.0
	tm.height = 1.2
	top.mesh = tm
	top.material_override = m
	top.position = at + Vector3(0, 39.6, 0)
	vp.add_child(top)

# ---------------- o que aparece ----------------
func show_char() -> void:
	kind = ""
	if item and is_instance_valid(item):
		item.queue_free()
	item = null
	ch.visible = true
	_auto = false
	_frame(Vector3(0, 0.92, 0), 0.55, 1.95, 1.4)

func show_vehicle(k: String, skin: String) -> void:
	if item and is_instance_valid(item):
		item.queue_free()
	kind = k
	ch.visible = false
	var m: Node3D = VS.showcase(k)
	if skin != "":
		VS.apply(k, m, skin)
	var bb: AABB = VS.bounds(m)
	var holder := Node3D.new()
	# assentado na plataforma, centrado no eixo de giro
	var c := bb.get_center()
	m.position = Vector3(-c.x, -bb.position.y + 0.07, -c.z)
	if k == "paraquedas":
		m.position.y += 1.5                       # o velame fica um pouco acima do chão
	holder.add_child(m)
	stage.add_child(holder)
	item = holder
	_auto = true
	var rad := Vector2(bb.size.x, bb.size.z).length() * 0.5
	_frame(Vector3(0, bb.size.y * 0.5 + 0.07 + (1.5 if k == "paraquedas" else 0.0), 0), rad, bb.size.y, rad)

## ARMAS: a arma (com a skin) grande, de lado, flutuando em cima da plataforma e girando devagar
func show_weapon(w: String, skin: String) -> void:
	if item and is_instance_valid(item):
		item.queue_free()
	kind = "arma"
	ch.visible = false
	var mi := MeshInstance3D.new()
	mi.mesh = GunSkin.weapon_mesh(w, skin, true)
	var f := GunSkin.fx(skin) if skin != "" else null
	if f:
		mi.add_child(f)
	var bb: AABB = mi.mesh.get_aabb()
	var sc := 1.9 / maxf(0.3, bb.size.z)
	var holder := Node3D.new()
	var piv := Node3D.new()
	piv.rotation.y = PI * 0.5                    # de lado para a câmera
	piv.scale = Vector3.ONE * sc
	var c := bb.get_center()
	mi.position = -c
	piv.position = Vector3(0, bb.size.y * 0.5 * sc + 0.45, 0)
	piv.add_child(mi)
	holder.add_child(piv)
	stage.add_child(holder)
	item = holder
	_auto = true
	_spin = 0.0
	stage.rotation.y = 0.0
	var rad := bb.size.z * sc * 0.5
	_frame(Vector3(0, piv.position.y, 0), rad, bb.size.y * sc + 0.45, rad)

## câmera: o item (raio r no chão, altura h) inteiro no espaço livre entre os painéis
func _frame(center: Vector3, r: float, h: float, plat_r: float) -> void:
	var vs := Vector2(vp.size)
	var half := tan(deg_to_rad(cam.fov * 0.5))
	var free_w := maxf(200.0, free_r - free_l - 40.0)
	# metros por pixel na distância d = 2*d*half / vs.y -> o item (2r de largo) cabe em free_w*0.9
	var d_w := (2.0 * r) * vs.y / (free_w * 0.9 * 2.0 * half)
	var d_h := h / (0.62 * 2.0 * half)
	var d := maxf(d_w, d_h) + r * 0.15
	var pitch := deg_to_rad(8.0 if kind == "" else 10.0)
	var eye := center + Vector3(0, sin(pitch), cos(pitch)) * d
	_cam_to = Transform3D(Basis.looking_at(center - eye, Vector3.UP), eye)
	# desloca a imagem para o item ficar no meio do espaço livre
	var ppm := (vs.y * 0.5) / (d * half)
	_off_to = (vs.x * 0.5 - (free_l + free_r) * 0.5) / ppm
	var pr := maxf(plat_r * 1.15, 1.2)
	_plat.scale = Vector3(pr, 1.0, pr)
	_ring.scale = Vector3(pr * 1.02, 1.0, pr * 1.02)
	if _first:
		_first = false
		cam.transform = _cam_to
		cam.h_offset = _off_to

func turn(dx: float) -> void:
	_spin += dx * 0.01
	_auto = false

func play_emote(id: String) -> void:
	var E: Dictionary = load("res://scripts/emotes.gd").LIST.get(id, {})
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if E.is_empty() or ap == null or not ap.has_animation(String(E.clip)):
		return
	ap.play(String(E.clip), 0.3)
	_spin = 0.0
	if not ap.animation_finished.is_connected(_emote_done):
		ap.animation_finished.connect(_emote_done)

func _emote_done(n: StringName) -> void:
	if String(n).begins_with("Emote_"):
		(ch.get_node("DZAnim") as AnimationPlayer).play("IdleLobby", 0.45)

func _process(dt: float) -> void:
	if stage == null:
		return
	if _auto:
		_spin += dt * 0.35
	stage.rotation.y = lerp_angle(stage.rotation.y, _spin, minf(1.0, dt * 10.0))
	var k := minf(1.0, dt * 4.0)
	cam.transform = cam.transform.interpolate_with(_cam_to, k)
	cam.h_offset = lerpf(cam.h_offset, _off_to, k)
