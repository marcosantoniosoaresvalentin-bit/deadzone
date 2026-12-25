extends Node3D
## Entrada "Teletransporte": um raio de luz cai do céu, abre um feixe em volta do lugar do personagem, ele se monta
## dos pés à cabeça em holograma azul piscando, dá um clarão e vira ele de verdade. Tudo feito em código.
## Uso: var fx = load("res://scripts/entrada_tele.gd").new(); pai.add_child(fx); fx.tocar(personagem)
## O personagem some no mesmo quadro (holograma ainda vazio), então pode chamar logo depois de criar o boneco.

signal terminou

# linha do tempo (segundos)
const T_IMPACTO := 0.28   # raio fino chega no chão
const T_ABERTO := 0.55    # feixe já abriu em volta do personagem
const T_MONTADO := 1.9    # holograma montado até a cabeça
const T_CLARAO := 2.02    # clarão e onda no chão
const T_REAL := 2.3       # personagem de verdade (só o brilho por cima sumindo)
const T_FIM := 2.95
const ALTO_FEIXE := 16.0
const SOM := "res://assets/sfx/entradas/teleporte.ogg"

const SH_HOLO := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
uniform float corte = -100.0;
uniform float forca = 1.0;
uniform float glitch = 0.0;
uniform float puxa = 0.0;
uniform vec4 cor : source_color = vec4(0.12, 0.5, 1.0, 1.0);
uniform vec4 cor_borda : source_color = vec4(0.75, 0.97, 1.0, 1.0);
varying float wy;
float ruido(float x) { return fract(sin(x * 91.17) * 43758.547); }
void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	if (glitch > 0.0) {
		float faixa = step(0.72, ruido(floor(wy * 7.0) + floor(TIME * 14.0) * 2.31));
		float esc = max(length(MODEL_MATRIX[0].xyz), 0.0001);
		VERTEX.x += faixa * glitch * (ruido(floor(wy * 7.0) * 1.7 + floor(TIME * 14.0)) - 0.5) * 2.0 / esc;
	}
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz -= normalize(vp.xyz) * puxa;
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	float d = corte - wy;
	if (d < 0.0) { discard; }
	// perto da linha de montagem, pedacinhos ainda se formando
	if (d < 0.16 && ruido(floor(wy * 40.0) + floor(TIME * 24.0) * 7.31) < 0.5 * (1.0 - d / 0.16)) { discard; }
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float linhas = 0.6 + 0.4 * step(0.42, fract(wy * 46.0 - TIME * 2.4));
	float pisca = 0.82 + 0.18 * ruido(floor(TIME * 24.0));
	float borda = 1.0 - smoothstep(0.0, 0.05, d);
	vec3 c = mix(cor.rgb * (0.6 + 1.1 * fres), cor_borda.rgb, max(borda, fres * 0.35)) * linhas * pisca;
	ALBEDO = c;
	ALPHA = clamp((0.62 + 0.38 * fres) * linhas * pisca + borda, 0.0, 1.0) * forca;
}
"""

const SH_FEIXE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float baixo = 0.0;
uniform float alto = 16.0;
uniform float forca = 1.0;
uniform float miolo = 0.1;
uniform float aro = 0.7;
uniform vec4 cor : source_color = vec4(0.3, 0.75, 1.0, 1.0);
varying float wy;
varying float ang;
void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	ang = atan(VERTEX.z, VERTEX.x);
}
void fragment() {
	float nv = abs(dot(normalize(NORMAL), VIEW));
	float rim = pow(1.0 - nv, 2.5);
	float riscos = 0.55 + 0.45 * sin(ang * 9.0 + sin(wy * 0.8) * 2.0) * sin(wy * 2.3 + TIME * 16.0);
	float a = (miolo + aro * rim) * riscos;
	a *= smoothstep(baixo, baixo + 0.15, wy);
	a *= 1.0 - smoothstep(alto - 6.0, alto, wy);
	a *= 1.0 + 0.9 * (1.0 - smoothstep(baixo, baixo + 0.6, wy));
	ALBEDO = cor.rgb * a * forca;
}
"""

const SH_ANEL := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float forca = 1.0;
uniform float onda = 0.0;
uniform float onda_forca = 0.0;
uniform float giro = 0.0;
uniform vec4 cor : source_color = vec4(0.3, 0.8, 1.0, 1.0);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) + giro;
	float anel1 = 1.0 - smoothstep(0.0, 0.03, abs(r - 0.42));
	float tracos = step(0.0, sin(a * 10.0));
	float anel2 = (1.0 - smoothstep(0.0, 0.022, abs(r - 0.62))) * tracos;
	float marcas = (1.0 - smoothstep(0.0, 0.05, abs(r - 0.52))) * step(0.93, fract(a * 3.8197));
	float brilho = (1.0 - smoothstep(0.0, 0.45, r)) * 0.4;
	float o = (1.0 - smoothstep(0.0, 0.06, abs(r - onda))) * onda_forca * (1.0 - smoothstep(0.7, 1.0, onda));
	float v = (anel1 + anel2 * 0.8 + marcas + brilho) * forca + o;
	v *= 1.0 - smoothstep(0.92, 1.0, r);
	ALBEDO = cor.rgb * v;
}
"""

const SH_CLARAO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float forca = 0.0;
uniform vec4 cor : source_color = vec4(0.55, 0.9, 1.0, 1.0);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float v = pow(max(1.0 - r, 0.0), 2.4);
	float raios = pow(abs(sin(atan(p.y, p.x) * 3.0)), 10.0) * pow(max(1.0 - r, 0.0), 1.2);
	ALBEDO = cor.rgb * (v * 1.5 + raios * 0.7) * forca;
}
"""

var alvo: Node3D
var t := -1.0
var base_y := 0.0
var topo_y := 1.85
var _mats := {}            # MeshInstance3D -> [material_override, material_overlay] de verdade
var _modo := ""            # "holo", "overlay" ou "real"
var _estourou := false
var _corte_nucleo := -1000.0   # o miolo de luz começa aqui (acima do que já montou)
var mat_holo: ShaderMaterial
var mat_over: ShaderMaterial
var mat_feixe: ShaderMaterial
var mat_nucleo: ShaderMaterial
var mat_anel: ShaderMaterial
var mat_scan: ShaderMaterial
var mat_clarao: ShaderMaterial
var feixe: MeshInstance3D
var nucleo: MeshInstance3D
var scan: MeshInstance3D
var clarao: MeshInstance3D
var faiscas: CPUParticles3D
var estouro: CPUParticles3D
var som: Node                # AudioStreamPlayer3D no lugar (saguão) ou AudioStreamPlayer (som_plano)
var som_plano := false       # vitrine do inventário (outro mundo 3D, sem ouvinte): som sem posição


static var _shaders := {}
static var _faisca: StandardMaterial3D


## um Shader por tipo, dividido por todos os materiais: o celular monta cada programa uma vez só
static func _mat(code: String) -> ShaderMaterial:
	var sh: Shader = _shaders.get(code)
	if sh == null:
		sh = Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## materiais para o aquecer da tela de carregamento (o celular monta os shaders antes da primeira entrada)
static func materiais_aquecer() -> Array:
	return [_mat(SH_HOLO), _mat(SH_FEIXE), _mat(SH_ANEL), _mat(SH_CLARAO), _mat_faisca()]


## faísca: pontinho redondo e suave (textura em degradê do meio para fora), o mesmo material para todas
static func _mat_faisca() -> StandardMaterial3D:
	if _faisca:
		return _faisca
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 0.85))
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 32
	tx.height = 32
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.billboard_keep_scale = true
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = tx
	_faisca = sm
	return sm


func tocar(personagem: Node3D) -> void:
	alvo = personagem
	global_position = personagem.global_position
	base_y = personagem.global_position.y
	topo_y = base_y + _altura(personagem)
	mat_holo = _mat(SH_HOLO)
	mat_holo.render_priority = 1
	mat_holo.set_shader_parameter("corte", base_y - 0.05)
	mat_over = _mat(SH_HOLO)
	mat_over.render_priority = 1
	mat_over.set_shader_parameter("corte", 1000.0)
	mat_over.set_shader_parameter("puxa", 0.025)
	_aplica("holo")
	_monta_cena()
	t = 0.0
	if ResourceLoader.exists(SOM):
		if som_plano:
			var a2 := AudioStreamPlayer.new()
			a2.stream = load(SOM)
			a2.volume_db = -2.0
			som = a2
			add_child(a2)
			a2.play()
		else:
			var a3 := AudioStreamPlayer3D.new()
			a3.stream = load(SOM)
			a3.unit_size = 6.0
			a3.max_db = 3.0
			a3.volume_db = 0.0
			a3.position = Vector3(0, 1.2, 0)
			som = a3
			add_child(a3)
			a3.play()
	if Game.music:
		Game.music.duck(T_FIM + 0.3)


func _altura(p: Node3D) -> float:
	var sk := DZAnim.find_skeleton(p)
	if sk:
		var i := sk.find_bone("Head")
		if i >= 0:
			var cab := (sk.global_transform * sk.get_bone_global_pose(i)).origin
			return clampf(cab.y - p.global_position.y + 0.22, 1.0, 2.4)
	return 1.85


func _monta_cena() -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = ALTO_FEIXE
	cm.radial_segments = 28
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	mat_feixe = _mat(SH_FEIXE)
	mat_feixe.set_shader_parameter("forca", 0.0)
	feixe = _malha(cm, mat_feixe, Vector3(0, ALTO_FEIXE * 0.5, 0))
	feixe.scale = Vector3(0.05, 1.0, 0.05)
	mat_nucleo = _mat(SH_FEIXE)
	mat_nucleo.set_shader_parameter("miolo", 1.0)
	mat_nucleo.set_shader_parameter("aro", 0.2)
	mat_nucleo.set_shader_parameter("cor", Color(0.7, 0.94, 1.0))
	mat_nucleo.set_shader_parameter("forca", 0.0)
	nucleo = _malha(cm, mat_nucleo, Vector3(0, ALTO_FEIXE * 0.5, 0))
	nucleo.scale = Vector3(0.07, 1.0, 0.07)
	mat_anel = _mat(SH_ANEL)
	mat_anel.set_shader_parameter("forca", 0.0)
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.8, 2.8)
	_malha(pm, mat_anel, Vector3(0, 0.02, 0))
	mat_scan = _mat(SH_ANEL)
	mat_scan.set_shader_parameter("forca", 0.0)
	var ps := PlaneMesh.new()
	ps.size = Vector2(1.25, 1.25)
	scan = _malha(ps, mat_scan, Vector3(0, 0.02, 0))
	mat_clarao = _mat(SH_CLARAO)
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	clarao = _malha(q, mat_clarao, Vector3(0, (topo_y - base_y) * 0.62, 0.25))
	clarao.visible = false
	faiscas = _particulas(26, 0.9, false)
	faiscas.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	faiscas.emission_ring_axis = Vector3.UP
	faiscas.emission_ring_radius = 0.5
	faiscas.emission_ring_inner_radius = 0.3
	faiscas.emission_ring_height = 0.0
	faiscas.direction = Vector3.UP
	faiscas.spread = 8.0
	faiscas.gravity = Vector3(0, 0.6, 0)
	faiscas.initial_velocity_min = 0.8
	faiscas.initial_velocity_max = 2.2
	estouro = _particulas(22, 0.65, true)
	estouro.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	estouro.emission_sphere_radius = 0.12
	estouro.direction = Vector3.UP
	estouro.spread = 75.0
	estouro.gravity = Vector3(0, -7.0, 0)
	estouro.initial_velocity_min = 1.8
	estouro.initial_velocity_max = 3.6
	estouro.position = Vector3(0, 0.05, 0)


func _particulas(qtd: int, vida: float, uma_vez: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = qtd
	p.lifetime = vida
	p.one_shot = uma_vez
	p.explosiveness = 1.0 if uma_vez else 0.0
	p.emitting = false
	p.local_coords = false
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var rampa := Gradient.new()
	rampa.set_color(0, Color(0.9, 1.0, 1.0, 1.0))
	rampa.set_color(1, Color(0.2, 0.6, 1.0, 0.0))
	p.color_ramp = rampa
	var q := QuadMesh.new()
	q.size = Vector2(0.085, 0.085)
	q.material = _mat_faisca()
	p.mesh = q
	add_child(p)
	return p


func _malha(m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	add_child(mi)
	return mi


func _malhas() -> Array:
	var r: Array = []
	if not is_instance_valid(alvo):
		return r
	for n in alvo.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.is_visible_in_tree():
			r.append(m)
	return r


## guarda o material de verdade de cada peça (roupa que troca no meio do efeito também conta) e aplica o modo
func _aplica(modo: String) -> void:
	for m in _malhas():
		var ov = m.material_override
		var ol = m.material_overlay
		if not _mats.has(m):
			_mats[m] = [ov, ol]
		else:
			if ov != mat_holo:
				_mats[m][0] = ov
			if ol != mat_over:
				_mats[m][1] = ol
	for m in _mats.keys():
		if not is_instance_valid(m):
			_mats.erase(m)
			continue
		var orig: Array = _mats[m]
		var quer_ov = orig[0]
		var quer_ol = orig[1]
		if modo == "holo":
			quer_ov = mat_holo
			quer_ol = null
		elif modo == "overlay":
			quer_ol = mat_over
		if m.material_override != quer_ov:
			m.material_override = quer_ov
		if m.material_overlay != quer_ol:
			m.material_overlay = quer_ol
	_modo = modo


func _process(delta: float) -> void:
	if t < 0.0:
		return
	t += delta
	_atualiza()


func _atualiza() -> void:
	var alt := topo_y - base_y
	if _modo != "real":
		_aplica(_modo)
	# raio fino caindo e feixe abrindo/fechando
	var baixo := base_y
	var raio := 0.05
	var f_feixe := 0.0
	var f_nucleo := 1.0
	if t < T_IMPACTO:
		var k := t / T_IMPACTO
		baixo = lerpf(base_y + ALTO_FEIXE, base_y, k * k)
		f_nucleo = 0.7 + 0.3 * k
	elif t < T_ABERTO:
		var k := (t - T_IMPACTO) / (T_ABERTO - T_IMPACTO)
		raio = lerpf(0.05, 0.58, 1.0 - pow(1.0 - k, 3.0))
		f_feixe = k
		f_nucleo = lerpf(1.0, 0.55, k)
	elif t < T_CLARAO:
		raio = 0.58
		f_feixe = 1.0
		f_nucleo = lerpf(0.55, 0.4, clampf((t - T_ABERTO) / (T_MONTADO - T_ABERTO), 0.0, 1.0))
	else:
		var k := clampf((t - T_CLARAO) / 0.45, 0.0, 1.0)
		raio = lerpf(0.58, 0.02, k * k)
		baixo = lerpf(base_y, base_y + ALTO_FEIXE, k * k * k)
		f_feixe = 1.0 - k
		f_nucleo = 0.6 * (1.0 - k)
	var pulso := 0.88 + 0.12 * sin(t * 31.0)
	feixe.scale = Vector3(raio, 1.0, raio)
	mat_feixe.set_shader_parameter("baixo", baixo)
	mat_feixe.set_shader_parameter("alto", base_y + ALTO_FEIXE)
	mat_feixe.set_shader_parameter("forca", 0.85 * f_feixe * pulso)
	mat_nucleo.set_shader_parameter("baixo", maxf(baixo, _corte_nucleo))
	mat_nucleo.set_shader_parameter("alto", base_y + ALTO_FEIXE)
	mat_nucleo.set_shader_parameter("forca", 0.9 * f_nucleo * pulso)
	# impacto: faíscas espalhando e anel aceso no chão
	if t >= T_IMPACTO and not _estourou:
		_estourou = true
		estouro.restart()
		estouro.emitting = true
	var fa := 0.0
	if t >= T_IMPACTO:
		fa = 1.0 + 0.8 * maxf(0.0, 1.0 - (t - T_IMPACTO) / 0.25)
		if t > T_REAL:
			fa *= 1.0 - clampf((t - T_REAL) / (T_FIM - T_REAL - 0.1), 0.0, 1.0)
	mat_anel.set_shader_parameter("forca", fa * (0.85 + 0.15 * sin(t * 12.0)))
	mat_anel.set_shader_parameter("giro", t * 2.0)
	if t > T_CLARAO:
		var k := clampf((t - T_CLARAO) / 0.7, 0.0, 1.0)
		mat_anel.set_shader_parameter("onda", 0.2 + 0.8 * sqrt(k))
		mat_anel.set_shader_parameter("onda_forca", 2.0 * (1.0 - k))
	# montagem dos pés à cabeça
	if t < T_ABERTO:
		mat_holo.set_shader_parameter("corte", base_y - 0.05)
	elif t < T_MONTADO:
		var k := (t - T_ABERTO) / (T_MONTADO - T_ABERTO)
		var corte := base_y - 0.02 + (alt + 0.08) * (1.0 - pow(1.0 - k, 1.5))
		mat_holo.set_shader_parameter("corte", corte)
		_corte_nucleo = corte - 0.1
		scan.position.y = corte - base_y
		mat_scan.set_shader_parameter("forca", 1.0)
		mat_scan.set_shader_parameter("giro", -t * 4.0)
		faiscas.emitting = true
	else:
		mat_holo.set_shader_parameter("corte", topo_y + 1.0)
		_corte_nucleo = topo_y - 0.1
		mat_scan.set_shader_parameter("forca", 0.0)
		faiscas.emitting = false
	# pisca entre holograma e de verdade, clarão e o brilho por cima sumindo
	if t >= T_MONTADO and t < T_REAL:
		var k := t - T_MONTADO
		var modo := "holo"
		if k > 0.05 and k < 0.09:
			modo = "real"
		elif k > 0.12 and k < 0.15:
			modo = "real"
		elif k >= 0.15:
			modo = "overlay"
		mat_holo.set_shader_parameter("glitch", 0.035)
		if modo != _modo:
			_aplica(modo)
	elif t >= T_REAL and _modo != "real":
		_aplica("real")
	if _modo == "overlay":
		var k := clampf((t - T_MONTADO - 0.15) / (T_REAL - T_MONTADO - 0.15), 0.0, 1.0)
		mat_over.set_shader_parameter("forca", 0.9 * (1.0 - k))
	var fc := 0.0
	if t >= T_CLARAO and t < T_CLARAO + 0.5:
		var k := (t - T_CLARAO) / 0.5
		fc = (k / 0.12) if k < 0.12 else pow(1.0 - (k - 0.12) / 0.88, 2.0)
		clarao.scale = Vector3.ONE * (0.6 + 0.6 * k)
	clarao.visible = fc > 0.001
	mat_clarao.set_shader_parameter("forca", fc)
	if t >= T_FIM:
		_fim()


func _fim() -> void:
	t = -1.0
	_aplica("real")
	terminou.emit()
	queue_free()


func _exit_tree() -> void:
	if _modo != "real" and _modo != "":
		_aplica("real")
