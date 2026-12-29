## VITRINE do inventário (wardrobe.gd): um mundo 3D separado do lobby, desenhado atrás dos painéis.
## Pátio de aeroporto no fim da tarde: pista de concreto com faixas, hangar grande de teto curvo ao fundo,
## torre de controle, luzes de pista, e no meio uma plataforma giratória com o item escolhido sozinho
## (o personagem com a roupa, o veículo inteiro com a skin: carro, moto, helicóptero, avião, planador, paraquedas,
## ou a arma com a skin, grande e flutuando em cima da plataforma, com as chamas da skin acesas).
## A câmera se afasta conforme o tamanho do item, para ele caber inteiro no espaço livre entre os painéis;
## arrastar o dedo gira o item (veículo parado gira devagar sozinho até alguém arrastar).
## Tela ARMAS (armas_screen.gd): além da arma sozinha, o personagem do jogador segurando a arma (a mesma pegada da
## partida, hold.gd) e a vista pela mira (a câmera no olho atrás da alça, como mirando na partida, com alvos de tiro
## na frente): só a arma, ou o personagem mirando (as mãos dele aparecem na arma).
## INSPECIONAR (skin com "insp", gun_skin.gd): a arma sozinha chega mais perto, dá uma volta inclinando e um surto de
## energia corre por ela (inspect).
extends SubViewportContainer

const VS := preload("res://scripts/veh_skin.gd")
const Outfit := preload("res://scripts/outfit.gd")
const GunSkin := preload("res://scripts/gun_skin.gd")
const HOLD := preload("res://scripts/hold.gd")
const DZItems := preload("res://scripts/items.gd")
const DZModels := preload("res://scripts/models.gd")
const CN := preload("res://scripts/cartao_nome.gd")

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
# tela ARMAS: personagem com a arma e vista pela mira
var sight := false                 # olhando pela mira (só a arma, ou o personagem mirando)
var gun_w := ""                    # arma da vitrine (items.gd)
var gun_skin := ""
var _gn: Node3D                    # arma em tamanho real, origem na empunhadura: na mão ou na frente do olho
var _gm: MeshInstance3D
var _gfx: MeshInstance3D           # chamas da skin (material próprio: baixam na mira, como na partida)
var _gret: MeshInstance3D          # mira especial da skin (acesa só na mira)
var _gkey := ""
var _stock := 0.0                  # da empunhadura até a chapa da coronha (m)
var _hold                          # hold.gd no esqueleto do personagem
var _sk: Skeleton3D
var _alvo: Node3D                  # alvos de tiro (só na vista pela mira)
var _look := Vector2.ZERO          # mira: olhar em volta arrastando [para o lado, para cima] (rad)
var _pull := 0.0                   # pistola na mira: quanto ela chega para perto do olho (m) para as mãos alcançarem
var _spin_keep := 0.0              # giro do personagem antes de mirar (volta igual)
var _fading := false
# INSPECIONAR: a arma da plataforma (giro, escala e material próprios) e a animação
var _wpiv: Node3D
var _wmi: MeshInstance3D
var _wfx: MeshInstance3D
var _wsc := 1.0
var _insp: Tween
var _insp_on := false
# CARTÕES: o cartão flutuando e balançando devagar; arrastar gira, e solto ele volta a ficar de frente
var _cpiv: Node3D
var _ct := 0.0
var _cdrag := 0.0                  # quando arrastou por último (s)
const CARD_Y := 1.0
const PLAT_TOP := 0.06                    # altura da plataforma giratória: o personagem fica em cima dela (antes ficava
                                          # no chão, dentro dela, e metade do sapato sumia)
const EYE := Vector3(0.0, 1.55, 1.0)     # olho na mira só da arma (em cima da plataforma, olhando para os alvos)
const ALVO_Y := 1.55                      # altura do miolo dos alvos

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
	ch.position.y = PLAT_TOP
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
	# anel aceso da plataforma: verde-claro (a cor do escolhido no visual novo do inventário e das armas)
	rmat.albedo_color = Color(0.26, 0.29, 0.21)
	rmat.emission_enabled = true
	rmat.emission = Color(0.66, 0.74, 0.44)
	rmat.emission_energy_multiplier = 0.3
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
	_unarm(true)
	kind = ""
	if item and is_instance_valid(item):
		item.queue_free()
	item = null
	ch.visible = true
	_auto = false
	_frame(Vector3(0, 0.92, 0), 0.55, 1.95, 1.4)

## óculos e máscaras: a câmera chega no rosto do personagem (false volta o corpo inteiro)
func show_face(on: bool) -> void:
	if kind != "" or not ch.visible:
		return
	if not on:
		_frame(Vector3(0, 0.92, 0), 0.55, 1.95, 1.4)
		return
	var s3: Skeleton3D = DZAnim.find_skeleton(ch)
	var y := 1.62
	if s3 and s3.find_bone("Head") >= 0:
		y = (s3.global_transform * s3.get_bone_global_pose(s3.find_bone("Head"))).origin.y - ch.global_position.y + 0.07
	_frame(Vector3(0, y, 0), 0.17, 0.32, 1.4)

## CHAVEIROS (inventário): o personagem vira de costas, um pouco de lado, e a câmera chega no tronco (a mochila com
## os chaveiros); false volta de frente com o corpo inteiro
func show_back(on: bool) -> void:
	if kind != "" or not ch.visible:
		return
	_auto = false
	if on:
		_spin = PI - 0.55
		_frame(Vector3(0, 1.18, 0), 0.36, 0.9, 1.4)
	else:
		_spin = 0.0
		_frame(Vector3(0, 0.92, 0), 0.55, 1.95, 1.4)

func show_vehicle(k: String, skin: String) -> void:
	_unarm(true)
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
	_unarm(false)
	_insp_stop()
	if item and is_instance_valid(item):
		item.queue_free()
	kind = "arma"
	ch.visible = false
	gun_w = w
	gun_skin = skin
	if sight:
		_gun(w, skin)                             # na mira: a arma em tamanho real na frente do olho
	var mi := MeshInstance3D.new()
	mi.mesh = GunSkin.weapon_mesh(w, skin, true)
	GunSkin.showcase(mi, w, skin)                # sozinha: os cristais da soleira à mostra (ou a pintura)
	# com INSPECIONAR: partículas com material próprio (o surto acende só estas)
	var f := GunSkin.fx(skin, GunSkin.inspecao(skin), true) if skin != "" else null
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
	holder.visible = not sight
	item = holder
	_wpiv = piv
	_wmi = mi
	_wfx = f
	_wsc = sc
	_auto = true
	_spin = 0.0
	stage.rotation.y = 0.0
	var rad := bb.size.z * sc * 0.5
	_frame(Vector3(0, piv.position.y, 0), rad, bb.size.y * sc + 0.45, rad)

## CARTÕES (inventário): o cartão 3D do tipo (cartao_nome.gd ou cartao_sala.gd: cartoes.gd modelo_de) de frente
## para a câmera, flutuando em cima da plataforma e balançando devagar; arrastar gira, e solto ele volta a ficar de frente
func show_card(tipo := "nome") -> void:
	_unarm(true)
	_insp_stop()
	if item and is_instance_valid(item):
		item.queue_free()
	kind = "cartao"
	ch.visible = false
	var holder := Node3D.new()
	var piv := Node3D.new()
	piv.position = Vector3(0, CARD_Y, 0)
	var M = preload("res://scripts/cartoes.gd").modelo_de(tipo)
	var cm: Dictionary = (M as Script).get_script_constant_map() if M is Script else {}
	piv.add_child(M.modelo(self))
	holder.add_child(piv)
	stage.add_child(holder)
	item = holder
	_cpiv = piv
	_ct = 0.0
	_cdrag = -10.0
	_auto = false
	_spin = 0.0
	stage.rotation.y = 0.0
	_frame(Vector3(0, CARD_Y, 0), float(cm.get("W", CN.W)) * 0.62, float(cm.get("H", CN.H)) * 1.6, 0.9)

## TELA ARMAS: o personagem do jogador segurando a arma (com a skin): arma baixa cruzando o corpo, como parado na
## partida; arrastar gira. Na mira (set_sight) a câmera vai para o olho dele e ele mira pela alça e massa.
func show_armed(w: String, skin: String) -> void:
	if item and is_instance_valid(item):
		item.queue_free()
	item = null
	var was := kind == "armado"
	kind = "armado"
	ch.visible = true
	_anim("Idle")
	if _sk == null:
		_sk = DZAnim.find_skeleton(ch)
	if _hold == null and _sk:
		_hold = HOLD.new()
		_sk.add_child(_hold)
	if _hold:
		_hold.amount = 1.0                        # já com a arma na mão (sem os braços subindo)
	_gun(w, skin)
	_auto = false
	if not was:
		_spin = 0.45                              # um pouco de lado: o lado direito (o da arma) para a câmera
		stage.rotation.y = _spin
	_frame(Vector3(0, 0.95, 0), 0.7, 1.95, 1.4)

## olhar pela mira (true) ou voltar (false): escurece um instante, troca a câmera e clareia
func set_sight(on: bool) -> void:
	if on == sight or gun_w == "" or kind not in ["arma", "armado"]:
		return
	fade(func(): _sight_apply(on))

## escurece a vitrine, troca o que aparece (cb) e clareia de novo (a câmera não passa por dentro de nada)
func fade(cb: Callable) -> void:
	if _fading:
		return
	_fading = true
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.BLACK, 0.1)
	tw.tween_callback(cb)
	tw.tween_interval(0.06)
	tw.tween_property(self, "modulate", Color.WHITE, 0.16)
	tw.tween_callback(func(): _fading = false)

func busy() -> bool:
	return _fading

## sai da mira na hora (quem chama já escureceu a vitrine com fade)
func sight_off() -> void:
	if sight:
		_sight_apply(false)

## arrastar: gira o que está na vitrine; na mira, olha um pouco em volta
func drag(rel: Vector2) -> void:
	if sight:
		_look.x = clampf(_look.x - rel.x * 0.003, -0.4, 0.4)
		_look.y = clampf(_look.y - rel.y * 0.003, -0.2, 0.25)
	else:
		turn(rel.x)

func _sight_apply(on: bool) -> void:
	if on:
		_insp_stop()
	sight = on
	_look = Vector2.ZERO
	if _alvo == null:
		_alvos()
	_alvo.visible = on
	if on:
		_gun(gun_w, gun_skin)
		if item and is_instance_valid(item):
			item.visible = false                  # a arma grande da plataforma sai; fica a de verdade no olho
		var ey := EYE.y
		if kind == "armado":
			_spin_keep = _spin
			stage.rotation.y = PI                 # de costas para a câmera, de frente para os alvos
			_spin = PI
			if _sk:
				ey = _bw("Head").y + 0.07
		_alvo.position.y = ey - ALVO_Y            # o miolo do primeiro alvo na altura do olho
		_sight_cam()
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.near = 0.1
		cam.transform = _cam_to
		cam.h_offset = _off_to
		if kind == "arma":
			if item and is_instance_valid(item):
				item.visible = true
			if _gn:
				_gn.visible = false
		elif kind == "armado":
			_spin = _spin_keep
			stage.rotation.y = _spin
	if _hold:
		_hold.hide_head = on and kind == "armado"
	_skin_aim()
	_pose(0.0)

## câmera da mira: campo de visão da mira de ferro da arma (o mesmo da partida) e a linha de mira no meio do
## espaço livre (projeção deslocada: a câmera continua no olho, só a imagem anda para o lado)
func _sight_cam() -> void:
	var W: Dictionary = DZItems.WEAPONS.get(gun_w, {})
	var fov := float(W.get("IF", 52.0))
	cam.near = 0.02
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	var vs := Vector2(vp.size)
	var s := 2.0 * cam.near * tan(deg_to_rad(fov) * 0.5)
	cam.size = s
	cam.frustum_offset = Vector2((vs.x * 0.5 - (free_l + free_r) * 0.5) * s / vs.y, 0.0)
	cam.h_offset = 0.0

## arma em tamanho real (na mão do personagem ou na frente do olho), com as chamas e a mira especial da skin
func _gun(w: String, skin: String) -> void:
	gun_w = w
	gun_skin = skin
	if _gn == null:
		_gn = Node3D.new()
		vp.add_child(_gn)
		_gm = MeshInstance3D.new()
		_gn.add_child(_gm)
	_gn.visible = true
	var key := w + ":" + skin
	if key != _gkey:
		_gkey = key
		var W: Dictionary = DZItems.WEAPONS[w]
		_gm.mesh = GunSkin.weapon_mesh(w, skin, true)
		_gm.material_override = GunSkin.material(w, skin, true)
		_gm.position = -_pt(W.G)
		_stock = DZModels.weapon(w).get_aabb().end.z - _pt(W.G).z
		for n in [_gfx, _gret]:
			if n != null and is_instance_valid(n):
				if n.get_parent():
					n.get_parent().remove_child(n)
				n.queue_free()
		_gfx = GunSkin.fx(skin, true) if skin != "" else null
		if _gfx:
			(_gfx.material_override as ShaderMaterial).set_shader_parameter("brasa", 1.0)
			_gm.add_child(_gfx)
		_gret = GunSkin.reticle(skin) if skin != "" else null
		if _gret:
			_gm.add_child(_gret)
		if sight:
			_sight_cam()                          # outra arma: outro campo de visão
	_skin_aim()

## na mira o efeito da skin afina e a mira especial acende (gun.gd _skin_tick)
func _skin_aim() -> void:
	if _gfx:
		GunSkin.fx_aim(_gfx, 1.0 if sight else 0.0)
	if _gret:
		_gret.visible = sight
		(_gret.material_override as ShaderMaterial).set_shader_parameter("alpha", 1.0)

## tira a arma da mão (a vitrine mostra outra coisa); hard = também sai da mira
func _unarm(hard: bool) -> void:
	if hard and sight:
		_sight_apply(false)
	if _hold:
		_hold.amount = 0.0
		_hold.hide_head = false
	if _gn and not sight:
		_gn.visible = false
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim") if ch else null
	if ap and ap.current_animation == "Idle":
		ap.play("IdleLobby", 0.2)

func _anim(n: String) -> void:
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap and ap.has_animation(n) and ap.current_animation != n:
		ap.play(n, 0.2)

## a arma e os braços neste quadro
func _pose(dt: float) -> void:
	if kind == "armado":
		_armed(dt)
	elif kind == "arma" and sight and _gn:
		var cb := _look_basis(Vector3.FORWARD, true)
		cam.global_transform = Transform3D(cb, EYE)
		var IB := _iron(cb, EYE)
		_gn.global_transform = Transform3D(IB.b as Basis, IB.o as Vector3)

## pose do personagem com a arma (a mesma conta da partida, gun.gd _place): baixa cruzando o corpo, ou na mira
## com a câmera no olho (a cabeça encolhe) e a arma com a alça e a massa na linha do centro da vista
func _armed(dt: float) -> void:
	if _sk == null or _hold == null or _gn == null or gun_w == "":
		return
	var W: Dictionary = DZItems.WEAPONS[gun_w]
	var h = _hold
	var up := Vector3.UP
	var fwd := ch.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var pistol: bool = W.kind == "pistol"
	var G := _pt(W.G)
	var B: Basis
	var grip: Vector3
	var dir: Vector3
	var right: Vector3
	var p1_pole := Vector3.ZERO      # pistola: para onde o cotovelo direito aponta
	# pistola na mira olhando para cima: chega para perto do olho até as mãos alcançarem (como na partida, gun.gd)
	_pull = clampf(_pull + maxf(h.rgap, h.lgap) * 0.4, 0.0, 0.14) if pistol and sight else 0.0
	if sight:
		var eye := _bw("Head") + fwd * 0.03 + up * 0.07
		var cb := _look_basis(fwd, false)
		cam.global_transform = Transform3D(cb, eye)
		var IB := _iron(cb, eye)
		B = IB.b
		grip = IB.o
		dir = -B.z
		right = B.x
		p1_pole = (right * 0.5 - up).normalized()
	elif pistol:
		# pistola baixa numa mão só (a direita), como na partida: na mão onde a animação deixa (hold.gd, pistol_one)
		var P := HOLD.pistol_one(_sk, fwd, fwd, 0.0)
		B = P.b
		grip = P.o
		dir = P.dir
		right = B.x
		p1_pole = P.pole
	else:
		var sh := _bw("RightArm")
		dir = (fwd.rotated(up, HOLD.LOW_YAW) * cos(0.65) - up * sin(0.65)).normalized()
		right = dir.cross(up).normalized()
		var wup := right.cross(dir).normalized()
		B = Basis(right, wup, -dir)
		# coronha no ombro já girado; corpo largo: a mão e o pulso na frente da roupa
		var pocket := HOLD.twisted(_sk, sh, HOLD.TWIST * float(h.amount)) - right * 0.06 - wup * 0.04 + dir * HOLD.BUTT_FWD
		grip = pocket + dir * clampf(_stock, 0.12, 0.45) - up * HOLD.LOW_DROP
		var cl: Array = HOLD.body_clear(_sk, String(ch.get_meta("ch", "m")), HOLD.TWIST * float(h.amount),
			[grip, Transform3D(B, grip) * HOLD.RH_AT], [3.5, 3.0])
		grip += (cl[1] as Vector3) * float(cl[0])
	_gn.global_transform = Transform3D(B, grip)
	var T := _gn.global_transform
	h.twist = HOLD.TWIST if not pistol else 0.0
	h.rh = T * HOLD.RH_AT
	h.rdir = B * Vector3(-0.15, -0.45, -0.88).normalized()
	h.racross = B * Vector3(0.0, -0.95, 0.3).normalized()
	h.rpole = p1_pole if pistol else right * 0.7 - up
	h.trigger_finger = true
	h.rcurl = 1.0
	h.lcurl = 1.0
	h.lslide = 0.0
	if W.F != null:
		var vg: bool = W.has("VG")
		var F := _pt(W.F) - G
		h.lh = T * (F + (Vector3(-0.028, 0.0, 0.082) if vg else Vector3(-0.025, -0.05, 0.045)))
		if vg:
			h.ldir = B * Vector3(0.0, 0.0, -1.0)
			h.lacross = B * Vector3(0.0, -1.0, 0.0)
		else:
			h.ldir = B * Vector3(0.55, 0.55, -0.6).normalized()
			h.lacross = B * Vector3(0.0, 0.0, 1.0)
			if not W.has("GA"):
				h.lslide_ax = B * Vector3(0.0, 0.0, -1.0)
				h.lslide = maxf(0.0, (float(W.F[0]) - float(W.G[0])) / 100.0 - 0.16)
	else:
		h.lh = T * Vector3(-0.05, -0.015, 0.06)
		h.ldir = B * Vector3(0.45, -0.6, -0.65).normalized()
		h.lacross = B * Vector3(0.0, -0.9, 0.4).normalized()
	h.lpole = -right * 0.5 - up
	# pistola: baixa, a mão esquerda solta; mirando, as duas mãos (a esquerda abraça a direita), como na partida
	var two: bool = not pistol or sight
	if W.has("GA"):
		h.weapon_grip(T, W, two)
	if sight and pistol and not W.has("GA"):
		var dn := B.y * 0.028                     # pistola antiga na mira: as mãos um pouco abaixo, deixando ver as miras
		h.rh -= dn
		h.lh -= dn
	h.right_on = true
	h.left_on = two
	h.lweight = 1.0
	h.wrist_line = 1.0 if pistol and sight else 0.0     # pistola na mira: pulso reto (hold.gd)
	h.pitch = HOLD.aim_pitch(dir.y, 1.0) if sight else 0.0
	h.side = right
	h.hide_head = sight
	h.amount = move_toward(float(h.amount), 1.0, dt * 8.0)

## mira de ferro (gun.gd _iron_pose): o olho atrás da alça, com a alça, a massa e o centro da vista na mesma linha
func _iron(cb: Basis, eye: Vector3) -> Dictionary:
	var W: Dictionary = DZItems.WEAPONS[gun_w]
	var L := DZModels.sight_line(gun_w)
	var e: Vector3 = (L.rear as Vector3) if not L.is_empty() else _pt(W.S)
	e.z += float(W.get("ER", 44.0 if W.kind == "pistol" else 17.0)) / 100.0 - (_pull if kind == "armado" else 0.0)
	return {"b": cb, "o": eye - cb * (e - _pt(W.G))}

## para onde a câmera da mira olha: a frente (fwd) mais o olhar em volta (yaw = também para o lado)
func _look_basis(fwd: Vector3, yaw: bool) -> Basis:
	var d := fwd.rotated(Vector3.UP, _look.x) if yaw else fwd
	var r := d.cross(Vector3.UP).normalized()
	d = d.rotated(r, _look.y)
	return Basis.looking_at(d, Vector3.UP)

func _bw(n: String) -> Vector3:
	var i := _sk.find_bone(n)
	return _sk.global_transform * _sk.get_bone_global_pose(i).origin if i >= 0 else ch.global_position + Vector3(0, 1.4, 0)

## pontos medidos no modelo (cm; z para a frente do cano) -> espaço do modelo (m; cano para -Z)
static func _pt(v) -> Vector3:
	if v == null:
		return Vector3.ZERO
	return Vector3(0, float(v[1]) / 100.0, -float(v[0]) / 100.0)

## alvos de tiro na frente da plataforma (só aparecem na mira): placas redondas de papel em cavaletes de madeira
func _alvos() -> void:
	_alvo = Node3D.new()
	vp.add_child(_alvo)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	wood.roughness = 0.85
	var face := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = ALVO
	face.shader = sh
	# [onde, tamanho]: o primeiro bem na frente, os outros mais longe e para os lados
	for A in [[Vector3(0.0, 0.0, -14.0), 1.0], [Vector3(4.5, 0.0, -30.0), 1.2], [Vector3(-7.0, 0.0, -46.0), 1.4]]:
		var at: Vector3 = A[0]
		var s: float = A[1]
		var cy := ALVO_Y if at.z > -20.0 else ALVO_Y - 0.15 * s
		var board := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0) * s
		board.mesh = q
		board.material_override = face
		board.position = at + Vector3(0, cy, 0.03)
		_alvo.add_child(board)
		var back := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.04 * s, 1.04 * s, 0.05)
		back.mesh = bm
		back.material_override = wood
		back.position = at + Vector3(0, cy, 0.0)
		_alvo.add_child(back)
		for sx in [-1.0, 1.0]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.07, cy, 0.07)
			leg.mesh = lm
			leg.material_override = wood
			leg.position = at + Vector3(sx * 0.42 * s, cy * 0.5, -0.06)
			_alvo.add_child(leg)
	_alvo.visible = false

const ALVO := """
shader_type spatial;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float w = fwidth(r) * 1.2;
	vec3 paper = vec3(0.9, 0.88, 0.82);
	// miolo preto (anéis de 6 a 10) e o resto do papel claro
	float blk = 1.0 - smoothstep(0.6 - w, 0.6 + w, r);
	vec3 col = mix(paper, vec3(0.07), blk);
	// linhas dos anéis (10 anéis), clara no preto e escura no papel
	float k = r * 10.0;
	float d = abs(k - round(k)) / 10.0;
	float ln = (1.0 - smoothstep(0.004, 0.004 + w, d)) * step(0.15, r);
	col = mix(col, mix(vec3(0.08), paper, blk), ln);
	// ponto do meio laranja
	col = mix(col, vec3(0.95, 0.38, 0.08), 1.0 - smoothstep(0.1 - w, 0.1 + w, r));
	// fora do círculo: o papelão
	col = mix(col, vec3(0.6, 0.5, 0.36), smoothstep(0.98 - w, 0.98 + w, r));
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
"""

## câmera: o item (raio r no chão, altura h) inteiro no espaço livre entre os painéis
func _frame(center: Vector3, r: float, h: float, plat_r: float) -> void:
	var vs := Vector2(vp.size)
	var half := tan(deg_to_rad(cam.fov * 0.5))
	var free_w := maxf(200.0, free_r - free_l - 40.0)
	# metros por pixel na distância d = 2*d*half / vs.y -> o item (2r de largo) cabe em free_w*0.9
	var d_w := (2.0 * r) * vs.y / (free_w * 0.9 * 2.0 * half)
	var d_h := h / (0.62 * 2.0 * half)
	var d := maxf(d_w, d_h) + r * 0.15
	# paraquedas: a câmera mais alta, olhando de cima para o velame (o desenho da skin fica em cima)
	var pitch := deg_to_rad(8.0 if kind == "" else (30.0 if kind == "paraquedas" else 10.0))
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

## INSPECIONAR (tela ARMAS, skin com "insp"): a arma da plataforma chega um pouco mais perto, dá uma volta inteira
## inclinando para mostrar em cima e embaixo, e um surto de energia corre da coronha até o cano (uniformes "surto" e
## "surto_x" do material dela e "surto" das brasas). Uns 4 s; depois volta a girar devagar. Tocar de novo recomeça
func inspect() -> void:
	if kind != "arma" or sight or _wpiv == null or not is_instance_valid(_wpiv):
		return
	_insp_stop()
	_insp_on = true
	_auto = false
	var m: ShaderMaterial = _wmi.material_override as ShaderMaterial if _wmi != null and is_instance_valid(_wmi) else null
	var fm: ShaderMaterial = _wfx.material_override as ShaderMaterial if _wfx != null and is_instance_valid(_wfx) else null
	var sc := Vector3.ONE * _wsc
	_insp = create_tween().set_parallel(true)
	_insp.tween_property(self, "_spin", _spin + TAU, 3.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_insp.tween_property(_wpiv, "scale", sc * 1.12, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_insp.tween_property(_wpiv, "scale", sc, 0.6).set_delay(3.4).set_trans(Tween.TRANS_SINE)
	# inclina em volta do cano: mostra em cima, depois embaixo, e volta
	_insp.tween_property(_wpiv, "rotation:z", 0.42, 0.9).set_delay(0.3).set_trans(Tween.TRANS_SINE)
	_insp.tween_property(_wpiv, "rotation:z", -0.3, 1.2).set_delay(1.25).set_trans(Tween.TRANS_SINE)
	_insp.tween_property(_wpiv, "rotation:z", 0.0, 0.9).set_delay(2.5).set_trans(Tween.TRANS_SINE)
	if m:
		_insp.tween_method(func(v: float): m.set_shader_parameter("surto", v), 0.0, 1.0, 0.35).set_delay(0.4)
		_insp.tween_method(func(v: float): m.set_shader_parameter("surto_x", v), -30.0, 70.0, 2.4).set_delay(0.4)
		_insp.tween_method(func(v: float): m.set_shader_parameter("surto", v), 1.0, 0.0, 0.9).set_delay(2.9)
	if fm:
		_insp.tween_method(func(v: float): fm.set_shader_parameter("surto", v), 0.0, 1.0, 0.4).set_delay(0.4)
		_insp.tween_method(func(v: float): fm.set_shader_parameter("surto", v), 1.0, 0.0, 1.0).set_delay(2.9)
	_insp.chain().tween_callback(func():
		_insp_on = false
		_auto = true)

## para a inspeção no meio (outra arma, mira): a arma volta ao tamanho e ao giro de antes, sem o surto
func _insp_stop() -> void:
	if _insp and _insp.is_valid():
		_insp.kill()
	_insp = null
	if not _insp_on:
		return
	_insp_on = false
	_auto = true
	if _wpiv and is_instance_valid(_wpiv):
		_wpiv.scale = Vector3.ONE * _wsc
		_wpiv.rotation.z = 0.0
	for n in [_wmi, _wfx]:
		if n != null and is_instance_valid(n) and n.material_override is ShaderMaterial:
			(n.material_override as ShaderMaterial).set_shader_parameter("surto", 0.0)

func turn(dx: float) -> void:
	_spin += dx * 0.01
	_auto = false
	_cdrag = _ct

func play_emote(id: String) -> void:
	var E: Dictionary = load("res://scripts/emotes.gd").LIST.get(id, {})
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if E.is_empty() or ap == null or not ap.has_animation(String(E.clip)):
		return
	ap.play(String(E.clip), 0.3)
	_spin = 0.0
	load("res://scripts/emotes.gd").play_sfx(id, ch)
	if Game.music != null and Game.music.has_method("duck"):
		Game.music.duck(float(E.get("len", 3.0)), 0.2)    # gesto: a música do saguão fica bem baixa
	if not ap.animation_finished.is_connected(_emote_done):
		ap.animation_finished.connect(_emote_done)

func _emote_done(n: StringName) -> void:
	if String(n).begins_with("Emote_"):
		(ch.get_node("DZAnim") as AnimationPlayer).play("IdleLobby", 0.45)

func _process(dt: float) -> void:
	if stage == null:
		return
	if sight and kind == "armado":
		# mirando: o personagem vira junto com o olhar (de frente para os alvos)
		stage.rotation.y = PI + _look.x
		_spin = stage.rotation.y
	else:
		if _auto:
			_spin += dt * 0.35
		if kind == "cartao" and _cpiv and is_instance_valid(_cpiv):
			_ct += dt
			if _ct - _cdrag > 2.0:                   # solto: volta devagar a ficar de frente
				_spin = lerp_angle(_spin, roundf(_spin / TAU) * TAU, minf(1.0, dt * 1.6))
			_cpiv.rotation = Vector3(sin(_ct * 0.8) * 0.05 - 0.04, sin(_ct * 0.5) * 0.3, sin(_ct * 0.65) * 0.025)
			_cpiv.position.y = CARD_Y + sin(_ct * 1.2) * 0.03
		stage.rotation.y = lerp_angle(stage.rotation.y, _spin, minf(1.0, dt * 10.0))
	_pose(dt)
	if sight:
		return                                    # na mira a câmera fica no olho (_pose)
	var k := minf(1.0, dt * 4.0)
	cam.transform = cam.transform.interpolate_with(_cam_to, k)
	cam.h_offset = lerpf(cam.h_offset, _off_to, k)
