extends Node3D
## Entrada "Helicóptero": o helicóptero do próprio jogo (com a skin de helicóptero equipada) entra pela direita, vem
## crescendo de longe, passa por cima e para lá no alto, acima do lugar do personagem. A corda é jogada e bate no chão,
## o personagem desce escorregando por ela, freia perto do chão, solta, gira para a frente e cai agachado no pouso de
## herói levantando poeira. A corda sobe recolhida e o helicóptero vai embora pelo fundo, subindo até sumir no céu.
## Enquanto ele está perto: sombra no chão com as pás girando, poeira do vento do rotor e luzes piscando.
## O modelo é o mesmo da partida (helicopter.glb, já carregado pelo saguão); a corda é desenhada pela placa de vídeo
## (pontos da física num uniform), sem montar malha a cada quadro.
## Uso igual ao das outras entradas: var fx = load("res://scripts/entrada_heli.gd").new(); pai.add_child(fx); fx.tocar(personagem)
## O personagem precisa estar parado no lugar final, virado para onde vai olhar no fim. Ele some no mesmo quadro e só
## aparece descendo pela corda. Meta "skin_heli" no personagem (parceiros, do cartão da equipe) escolhe a skin.

signal terminou

# linha do tempo (segundos): o som (tools/gen_som_heli.py) segue estes tempos
const T_CORDA := 1.53      # a corda é jogada lá de cima
const T_PARADO := 1.57     # o helicóptero parou em cima do lugar (a corda sai com ele já parado)
const T_DESCE := 1.85      # o personagem começa a descer (ainda acima da tela)
const T_FREIA := 2.49      # aperta a corda e freia (som do aperto)
const T_SOLTA := 2.75      # solta a corda logo acima do chão
const T_POUSO := 2.91      # os pés batem no chão: pouso de herói
const T_RECOLHE := 2.96    # a corda sobe recolhida
const T_SAI := 3.1         # o helicóptero vai embora
const T_SUMIU := 5.3       # já saiu da tela por cima
const T_FIM := 5.45

const HELI_GLB := "res://assets/vehicles/helicopter.glb"
const SOM := "res://assets/sfx/entradas/helicoptero.ogg"
const RAPEL := "Rapel"     # pose de descer pela corda (poses.gd); sem ela usa a "RopeSlide"
const Y_ANC := 6.9         # altura do gancho da corda (m): o helicóptero fica com os esquis a ~4,2 m
const ANC := Vector3(1.75, 2.75, 2.2)   # gancho no braço da porta esquerda (espaço do modelo: nariz em +Z)
const RUMO_PARADO := -1.4  # para em cima com o nariz para a esquerda da tela (a porta da corda para a câmera)
const D_MAO := 0.28        # a corda passa esta distância na frente do personagem (pose "Rapel")
const LADO := Vector3(-0.19, 0.0, -0.26)   # onde ele desce: atrás e à esquerda do lugar final (a ponta da corda e a
                                           # poeira ficam acima da barra do chat); ao soltar ele vai para o lugar
const ANG_DESCE := -1.15   # de lado para a câmera enquanto desce (rad, em relação ao giro final)
const GIRO_DESCE := 0.32   # gira um pouco em volta da corda enquanto desce
const GIRO_FREIA := 0.5    # e enquanto freia já vai virando para a frente (o giro no ar fica menor)
const Y_INI := 3.4         # altura do personagem quando a descida começa (ainda acima da tela)
const V_INI := 4.6         # já vem escorregando (m/s)
const Y_FREIA := 0.57      # onde aperta a corda para frear
const V_FREIA := 4.3
const Y_SOLTA := -0.12     # pendurado com os pés a um palmo do chão (cabeça e mãos aparecem)
const V_SOLTA := 0.3
const N_CORDA := 30
const SOBRA := 1.5         # corda que fica deitada no chão (m)
const CHAO := 0.012
const CRUZEIRO := 0.45     # parte da chegada em velocidade de cruzeiro; o resto é a freada (nariz para cima)
const K_SAI := 2.3         # quanto acelera na saída (começa devagar)
const V_CORDA := 9.0       # velocidade da corda jogada (bate no chão em ~1,8 s, igual ao som)

# voo (espaço do efeito: +Z = lado da câmera, o personagem na origem). A chegada termina no ponto parado e a saída
# começa nele (os dois são calculados pela corda). Chega baixo, entrando pela direita da tela e aparecendo inteiro
# abaixo da barra de cima enquanto está longe; sai pelo fundo à esquerda e some subindo
const CHEGADA := [Vector3(55, 8.1, -55), Vector3(25, 7.1, -41), Vector3(8.5, 6.2, -24), Vector3(2.2, 5.3, -10.5)]
const SAIDA := [Vector3(-0.6, 0.15, -3.5), Vector3(-2.5, 4.2, -12), Vector3(-5.6, 4.6, -24.6), Vector3(-9.5, 6.2, -38),
	Vector3(-14, 12.5, -55), Vector3(-18, 25, -70)]     # o 1º é somado ao ponto parado

# luzes do helicóptero (espaço do modelo): giroflex vermelho no alto da cauda e embaixo, estrobo branco na ponta
const LUZ_CAUDA := Vector3(-0.03, 4.3, -6.2)
const LUZ_BARRIGA := Vector3(-0.13, 0.48, 1.9)
const LUZ_PONTA := Vector3(0.08, 2.2, -6.9)

# corda: tubo desenhado pela placa de vídeo seguindo os pontos da física (Catmull-Rom), fios trançados
const SH_CORDA := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 pts[30];
uniform float raio = 0.017;
uniform float comp = 8.0;
varying float vs;
varying float vang;
void vertex() {
	float s = clamp(VERTEX.z, 0.0, 1.0) * 29.0;
	int i = min(int(floor(s)), 28);
	float f = s - float(i);
	vec3 p0 = pts[max(i - 1, 0)];
	vec3 p1 = pts[i];
	vec3 p2 = pts[i + 1];
	vec3 p3 = pts[min(i + 2, 29)];
	vec3 a = 2.0 * p1;
	vec3 b = p2 - p0;
	vec3 c = 2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3;
	vec3 d = -p0 + 3.0 * p1 - 3.0 * p2 + p3;
	vec3 P = 0.5 * (a + b * f + c * f * f + d * f * f * f);
	vec3 T = 0.5 * (b + 2.0 * c * f + 3.0 * d * f * f);
	float tl = length(T);
	T = tl > 0.00001 ? T / tl : vec3(0.0, 1.0, 0.0);
	// referência fixa em X (só troca se a corda ficar deitada na direção X): os anéis não giram de repente
	vec3 ref = abs(T.x) < 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 b1 = normalize(cross(T, ref));
	vec3 b2 = cross(T, b1);
	vec3 nrm = b1 * VERTEX.x + b2 * VERTEX.y;
	VERTEX = P + nrm * raio;
	NORMAL = nrm;
	vs = UV.y * comp;
	vang = UV.x;
}
void fragment() {
	// corda verde-oliva de fios trançados: sulcos só um pouco mais escuros
	float tw = fract(vang * 3.0 + vs * 9.0);
	float fio = smoothstep(0.0, 0.35, tw) * (1.0 - smoothstep(0.62, 1.0, tw));
	ALBEDO = mix(vec3(0.15, 0.16, 0.085), vec3(0.3, 0.31, 0.18), fio);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
"""

# sombra do helicóptero no chão: cabine, cauda e o disco do rotor com as pás girando (mais clara e borrada quanto
# mais alto ele está). Só aparece perto do lugar (raio_max): no saguão o chão da arte desce para o fundo e longe ela
# ficaria flutuando em cima dos morros; na vitrine fica só em cima da plataforma
const SH_SOMBRA := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float forca = 0.0;
uniform float borrao = 0.2;
uniform float giro = 0.0;
uniform vec3 origem = vec3(0.0);
uniform float raio_max = 1000.0;
uniform float suave = 0.1;
varying vec2 q;
varying vec3 wp;
void vertex() {
	q = VERTEX.xz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float b = borrao;
	float cab = length((q - vec2(0.0, 2.6)) / vec2(1.15, 3.7));
	float corpo = 1.0 - smoothstep(1.0 - 0.3 - b, 1.0 + b, cab);
	float cauda = (1.0 - smoothstep(0.2, 0.5 + b, abs(q.x))) * smoothstep(-7.1 - b, -6.5, q.y) * (1.0 - smoothstep(-1.4, -0.6 + b, q.y));
	float esq = (1.0 - smoothstep(0.05, 0.18 + b, abs(abs(q.x) - 1.45))) * smoothstep(-0.3 - b, 0.3, q.y) * (1.0 - smoothstep(4.3, 4.9 + b, q.y));
	vec2 r = q - vec2(0.0, 1.73);
	float d = length(r);
	float disco = (1.0 - smoothstep(5.5 - b * 2.0, 6.1 + b * 2.0, d)) * smoothstep(0.2, 0.9, d);
	float pas = pow(abs(cos(atan(r.y, r.x) * 2.0 - giro)), 12.0);
	float a = max(max(corpo, cauda) * 0.9, max(esq * 0.6, disco * (0.1 + 0.16 * pas)));
	float clip = 1.0 - smoothstep(raio_max - suave, raio_max, length(wp.xz - origem.xz));
	// some macio antes da borda da placa (nada de corte reto)
	float borda = (1.0 - smoothstep(8.2, 9.8, abs(q.x))) * (1.0 - smoothstep(8.2, 9.8, abs(q.y)));
	ALBEDO = vec3(0.0);
	ALPHA = a * forca * clip * borda;
}
"""

const SH_OCULTO := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
void vertex() {
	POSITION = vec4(0.0, 0.0, 2.0, 1.0);
}
void fragment() {
	ALBEDO = vec3(0.0);
}
"""

var alvo: Node3D
var t := -1.0
var som_plano := false       # vitrine do inventário (outro mundo 3D, sem ouvinte): som sem posição
var som: Node
var _mats := {}              # MeshInstance3D -> [material_override, material_overlay] de verdade
var _modo := ""              # "oculto" ou "real"
var _p_orig := Vector3.ZERO  # lugar e giro do personagem no espaço do pai dele (volta igual no fim)
var _r_orig := 0.0
var _yaw_fim := 0.0          # para onde ele olha no fim (espaço do efeito)
var _R := Vector3.ZERO       # onde a corda chega no chão (espaço do efeito)
var _H := Vector3.ZERO       # ponto parado do helicóptero
var _ch := {}                # caminhos medidos pelo comprimento
var _sa := {}
var _anim_fase := 0          # 0 nada, 1 descendo, 2 soltou, 3 pouso, 4 parado
var _rot_a := 0.0
var _tail_a := 0.0
var _pitch := 0.0
var _roll := 0.0
var _yaw := RUMO_PARADO
var _vel := Vector3.ZERO
var _vitrine := false
var heli: Node3D
var rotor: Node3D
var cauda: Node3D
var luzes: Array = []        # [nó, tipo]
var corda: MeshInstance3D
var sombra: MeshInstance3D
var vento: CPUParticles3D
var poeira_pouso: CPUParticles3D
var poeira_corda: CPUParticles3D
var mat_corda: ShaderMaterial
var mat_sombra: ShaderMaterial
var mat_oculto: ShaderMaterial
# física da corda (Verlet, passo fixo)
var _cp := PackedVector3Array()
var _cq := PackedVector3Array()
var _seg := 0.3
var _seg0 := 0.3
var _corda_on := false
var _acum := 0.0
var _bateu := false
var _empurrou := false
var _rng := RandomNumberGenerator.new()

static var _shaders := {}
static var _glb: PackedScene
static var _m_tubo: ArrayMesh
static var _m_poeira: StandardMaterial3D
static var _m_luz := {}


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


## materiais para o aquecer do saguão (o celular monta os shaders antes da primeira entrada). Guarda o modelo do
## helicóptero (o saguão já carregou ele) para a entrada não carregar nada na hora
static func materiais_aquecer() -> Array:
	if _glb == null and ResourceLoader.exists(HELI_GLB):
		_glb = load(HELI_GLB)
	return [_mat(SH_CORDA), _mat(SH_SOMBRA), _mat(SH_OCULTO), _mat_poeira(), _mat_luz(Color(1.0, 0.12, 0.08)),
		_mat_luz(Color(1.0, 1.0, 1.0))]


static func _textura_redonda(miolo: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(miolo, Color(1, 1, 1, 0.6))
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 64
	tx.height = 64
	return tx


## poeira: mancha redonda bem macia (a cor vem das partículas)
static func _mat_poeira() -> StandardMaterial3D:
	if _m_poeira:
		return _m_poeira
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.billboard_keep_scale = true
	sm.vertex_color_use_as_albedo = true
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.albedo_texture = _textura_redonda(0.35)
	_m_poeira = sm
	return sm


## luz piscando: ponto que brilha (soma a cor), sempre de frente para a câmera
static func _mat_luz(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if _m_luz.has(k):
		return _m_luz[k]
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.albedo_color = c
	sm.albedo_texture = _textura_redonda(0.18)
	sm.no_depth_test = false
	_m_luz[k] = sm
	return sm


## tubo da corda: anéis ao longo de v (0..1) com 6 lados; VERTEX guarda (cos, sin, v) e o shader monta a curva
static func _malha_tubo() -> ArrayMesh:
	if _m_tubo:
		return _m_tubo
	var aneis := 5 * (N_CORDA - 1) + 1
	var lados := 8
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in aneis:
		var s := float(r) / float(aneis - 1)
		for k in lados + 1:
			var a := TAU * float(k) / float(lados)
			v.append(Vector3(cos(a), sin(a), s))
			n.append(Vector3(cos(a), sin(a), 0.0))
			uv.append(Vector2(float(k) / float(lados), s))
	for r in aneis - 1:
		for k in lados:
			var i0 := r * (lados + 1) + k
			var i1 := i0 + 1
			var j0 := i0 + lados + 1
			var j1 := j0 + 1
			idx.append_array([i0, j0, i1, i1, j0, j1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_m_tubo = m
	return m


func tocar(personagem: Node3D) -> void:
	alvo = personagem
	_rng.seed = 7351
	_vitrine = som_plano
	_p_orig = personagem.position
	_r_orig = personagem.rotation.y
	# o efeito fica no lugar do personagem com +Z para o lado da câmera (o helicóptero vem do fundo e vai para o fundo)
	var g := personagem.global_transform
	var fz := Vector3.ZERO
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		fz = cam.global_position - g.origin
		fz.y = 0.0
	if fz.length() < 0.001:
		fz = Vector3(g.basis.z.x, 0.0, g.basis.z.z)
	fz = fz.normalized() if fz.length() > 0.0001 else Vector3.BACK
	global_transform = Transform3D(Basis.looking_at(-fz, Vector3.UP), g.origin)
	var fl := global_transform.basis.inverse() * g.basis.z
	_yaw_fim = atan2(fl.x, fl.z) if Vector2(fl.x, fl.z).length() > 0.001 else 0.0
	# a corda chega no chão na frente de onde ele desce (LADO); o helicóptero para com o gancho bem em cima dela
	var ys := _yaw_fim + ANG_DESCE
	_R = LADO + Vector3(sin(ys), 0.0, cos(ys)) * D_MAO
	var bh := Basis(Vector3.UP, RUMO_PARADO)
	_H = Vector3(_R.x, Y_ANC, _R.z) - bh * ANC
	var pc: Array = CHEGADA.duplicate()
	pc.append(_H)
	_ch = _tabela(pc)
	var ps: Array = [_H]
	for i in SAIDA.size():
		ps.append(_H + SAIDA[i] if i == 0 else SAIDA[i])
	_sa = _tabela(ps)
	mat_oculto = _mat(SH_OCULTO)
	_aplica("oculto")
	_monta_cena()
	t = 0.0
	_atualiza(0.0)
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
			a3.position = Vector3(0, 1.6, 0)
			som = a3
			add_child(a3)
			a3.play()
	if Game.music:
		Game.music.duck(5.1)


func _monta_cena() -> void:
	_monta_heli()
	# corda
	mat_corda = _mat(SH_CORDA)
	_seg0 = (Y_ANC + SOBRA) / float(N_CORDA - 1)
	_seg = _seg0
	mat_corda.set_shader_parameter("comp", Y_ANC + SOBRA)
	_cp.resize(N_CORDA)
	_cq.resize(N_CORDA)
	corda = MeshInstance3D.new()
	corda.mesh = _malha_tubo()
	corda.material_override = mat_corda
	corda.custom_aabb = AABB(Vector3(-90, -5, -90), Vector3(180, 80, 180))
	corda.visible = false
	add_child(corda)
	# sombra do helicóptero
	mat_sombra = _mat(SH_SOMBRA)
	if _vitrine:
		mat_sombra.set_shader_parameter("raio_max", 1.25)
		mat_sombra.set_shader_parameter("suave", 0.1)
	else:
		mat_sombra.set_shader_parameter("raio_max", 2.5)
		mat_sombra.set_shader_parameter("suave", 1.2)
	sombra = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	sombra.mesh = pm
	sombra.material_override = mat_sombra
	sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sombra.visible = false
	add_child(sombra)
	# poeira do vento do rotor (anel no chão embaixo do rotor, empurrada para fora)
	vento = _particulas(22 if _vitrine else 40, 1.5, false)
	vento.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	vento.emission_ring_axis = Vector3.UP
	vento.emission_ring_height = 0.05
	vento.emission_ring_radius = 1.05 if _vitrine else 3.8
	vento.emission_ring_inner_radius = 0.3 if _vitrine else 1.1
	vento.direction = Vector3.UP
	vento.spread = 60.0
	vento.initial_velocity_min = 0.3
	vento.initial_velocity_max = 1.1
	vento.radial_accel_min = 1.2 if _vitrine else 4.0
	vento.radial_accel_max = 2.2 if _vitrine else 7.5
	vento.damping_min = 0.8
	vento.damping_max = 1.6
	vento.gravity = Vector3(0, -0.3, 0)
	vento.scale_amount_min = 0.35 if _vitrine else 0.8
	vento.scale_amount_max = 0.6 if _vitrine else 1.5
	_cor_poeira(vento, 0.3)
	# poeira do pouso (anel que corre pelo chão) e da ponta da corda batendo
	poeira_pouso = _particulas(18, 0.95, true)
	poeira_pouso.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	poeira_pouso.emission_ring_axis = Vector3.UP
	poeira_pouso.emission_ring_height = 0.02
	poeira_pouso.emission_ring_radius = 0.5
	poeira_pouso.emission_ring_inner_radius = 0.2
	poeira_pouso.direction = Vector3(1, 0, 0)
	poeira_pouso.spread = 180.0
	poeira_pouso.flatness = 0.85
	poeira_pouso.initial_velocity_min = 1.4 if _vitrine else 1.8
	poeira_pouso.initial_velocity_max = 2.2 if _vitrine else 3.0
	poeira_pouso.damping_min = 2.5
	poeira_pouso.damping_max = 3.5
	poeira_pouso.gravity = Vector3(0, 0.15, 0)
	poeira_pouso.scale_amount_min = 0.35
	poeira_pouso.scale_amount_max = 0.7
	_cor_poeira(poeira_pouso, 0.42)
	poeira_corda = _particulas(8, 0.7, true)
	poeira_corda.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	poeira_corda.emission_sphere_radius = 0.15
	poeira_corda.direction = Vector3(0, 1, 0)
	poeira_corda.spread = 75.0
	poeira_corda.initial_velocity_min = 0.6
	poeira_corda.initial_velocity_max = 1.4
	poeira_corda.damping_min = 2.0
	poeira_corda.damping_max = 3.0
	poeira_corda.gravity = Vector3(0, -0.4, 0)
	poeira_corda.scale_amount_min = 0.2
	poeira_corda.scale_amount_max = 0.4
	_cor_poeira(poeira_corda, 0.35)


## o helicóptero da partida: corpo, rotor e cauda com os eixos no meio das pás (igual ao veh_parts.gd), skin equipada
func _monta_heli() -> void:
	heli = Node3D.new()
	add_child(heli)
	var ps: PackedScene = _glb
	if ps == null and ResourceLoader.exists(HELI_GLB):
		ps = load(HELI_GLB)
		_glb = ps
	if ps == null:
		return
	var g: Node3D = ps.instantiate()
	heli.add_child(g)
	var lo := 1e9
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.mesh == null:
			continue
		var tr := Transform3D()
		var n: Node = m
		while n != null and n != g:
			if n is Node3D:
				tr = (n as Node3D).transform * tr
			n = n.get_parent()
		lo = minf(lo, (tr * m.mesh.get_aabb()).position.y)
	if lo < 1e8:
		g.position.y = -lo
	for k in [["main_rotor", "rotor"], ["back_fan", "cauda"]]:
		var mi := g.find_child(k[0], true, false) as MeshInstance3D
		var piv := Node3D.new()
		piv.name = "Eixo_" + String(k[1])
		g.add_child(piv)
		if mi and mi.mesh and mi.get_parent() == g:
			var c := (mi.transform * mi.mesh.get_aabb()).get_center()
			piv.position = c
			g.remove_child(mi)
			mi.owner = null
			piv.add_child(mi)
			mi.transform = Transform3D(mi.transform.basis, mi.transform.origin - c)
		if k[1] == "rotor":
			rotor = piv
		else:
			cauda = piv
	var VS = load("res://scripts/veh_skin.gd")
	var skin := ""
	if is_instance_valid(alvo) and alvo.has_meta("skin_heli"):
		skin = String(alvo.get_meta("skin_heli"))
	else:
		skin = String(VS.equipped("heli"))
	if skin != "":                     # sem skin: a pintura original do modelo (igual ao helicóptero do saguão)
		VS.apply_heli(heli, skin)
	# luzes piscando
	for L in [[LUZ_CAUDA, 0], [LUZ_BARRIGA, 0], [LUZ_PONTA, 1]]:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * (0.55 if L[1] == 0 else 0.7)
		var li := MeshInstance3D.new()
		li.mesh = q
		li.material_override = _mat_luz(Color(1.0, 0.12, 0.08) if L[1] == 0 else Color(1.0, 1.0, 1.0))
		li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		li.position = L[0]
		li.visible = false
		heli.add_child(li)
		luzes.append([li, L[1]])


func _particulas(qtd: int, vida: float, uma_vez: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = qtd
	p.lifetime = vida
	p.one_shot = uma_vez
	p.explosiveness = 1.0 if uma_vez else 0.0
	p.randomness = 0.5
	p.emitting = false
	p.local_coords = false
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 0.45))
	curva.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = curva
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = _mat_poeira()
	p.mesh = q
	add_child(p)
	return p


## poeira cor de areia iluminada pelo pôr do sol: aparece rápido e some devagar
func _cor_poeira(p: CPUParticles3D, alfa: float) -> void:
	var r := Gradient.new()
	r.set_color(0, Color(0.86, 0.72, 0.56, 0.0))
	r.set_color(1, Color(0.8, 0.66, 0.52, 0.0))
	r.add_point(0.18, Color(0.84, 0.7, 0.55, alfa))
	r.add_point(0.55, Color(0.82, 0.68, 0.53, alfa * 0.6))
	p.color_ramp = r


## caminho por pontos (Catmull-Rom) medido pelo comprimento, para andar nele com a velocidade que quiser
static func _tabela(pts: Array) -> Dictionary:
	var P := PackedVector3Array()
	var S := PackedFloat32Array()
	var n := pts.size()
	var tot := 0.0
	for i in n - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, n - 1)]
		for k in 16:
			var f := float(k) / 16.0
			var q := 0.5 * ((2.0 * p1) + (p2 - p0) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f \
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f * f * f)
			if P.size() > 0:
				tot += q.distance_to(P[P.size() - 1])
			P.append(q)
			S.append(tot)
	var fim: Vector3 = pts[n - 1]
	tot += fim.distance_to(P[P.size() - 1])
	P.append(fim)
	S.append(tot)
	return {"p": P, "s": S, "L": tot}


static func _no_caminho(tb: Dictionary, s: float) -> Vector3:
	var S: PackedFloat32Array = tb.s
	var P: PackedVector3Array = tb.p
	s = clampf(s, 0.0, float(tb.L))
	var lo := 0
	var hi := S.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if S[mid] <= s:
			lo = mid
		else:
			hi = mid
	var d := S[hi] - S[lo]
	return P[lo].lerp(P[hi], (s - S[lo]) / d if d > 0.00001 else 0.0)


## posição do helicóptero no tempo tt: chega freando, para balançando de leve e sai acelerando
func _heli_pos(tt: float) -> Vector3:
	if tt < T_PARADO:
		return _no_caminho(_ch, float(_ch.L) * _chegada(clampf(tt / T_PARADO, 0.0, 1.0)))
	if tt < T_SAI:
		var w := smoothstep(T_PARADO, T_PARADO + 0.45, tt) * (1.0 - smoothstep(T_SAI - 0.3, T_SAI, tt))
		return _H + Vector3(0.06 * sin(tt * 1.3), 0.08 * sin(tt * 1.7 + 1.0), 0.05 * sin(tt * 1.1 + 2.0)) * w
	var u2 := clampf((tt - T_SAI) / (T_SUMIU - T_SAI), 0.0, 1.0)
	var p := _no_caminho(_sa, float(_sa.L) * pow(u2, K_SAI))
	if tt > T_SUMIU:
		var fim := _no_caminho(_sa, float(_sa.L))
		var antes := _no_caminho(_sa, float(_sa.L) * 0.97)
		p = fim + (fim - antes).normalized() * (tt - T_SUMIU) * 30.0
	return p


## rumo (ângulo do nariz) do caminho naquele ponto
static func _rumo(tb: Dictionary, s: float) -> float:
	var a := _no_caminho(tb, s - 0.6)
	var b := _no_caminho(tb, s + 0.6)
	return atan2(b.x - a.x, b.z - a.z)


## fração do caminho da chegada: velocidade de cruzeiro e depois uma freada suave até parar (cosseno)
static func _chegada(u: float) -> float:
	var a := CRUZEIRO
	var k := 2.0 / (1.0 + a)
	if u <= a:
		return k * u
	var f := (u - a) / (1.0 - a)
	return minf(1.0, k * (a + 0.5 * (u - a) + 0.5 * (1.0 - a) / PI * sin(PI * f)))


func _gancho() -> Vector3:
	if heli == null:
		return _H + Basis(Vector3.UP, RUMO_PARADO) * ANC
	return heli.position + Basis(Vector3.UP, _yaw) * ANC


func _process(delta: float) -> void:
	if t < 0.0:
		return
	t += delta
	_atualiza(delta)


func _atualiza(delta: float) -> void:
	if not is_instance_valid(alvo):
		_fim()
		return
	if _modo == "oculto":
		_aplica("oculto")
	_voo(delta)
	_personagem()
	_corda(delta)
	_efeitos()
	if t >= T_FIM:
		_fim()


## helicóptero: posição pelo caminho, nariz para onde vai, empina freando, abaixa acelerando e inclina nas curvas
func _voo(delta: float) -> void:
	if heli == null:
		return
	var h := 0.08
	var p0 := _heli_pos(t - h)
	var p1 := _heli_pos(t)
	var p2 := _heli_pos(t + h)
	var vel := (p2 - p0) / (2.0 * h)
	var acc := (p2 - 2.0 * p1 + p0) / (h * h)
	var sp := Vector2(vel.x, vel.z).length()
	# nariz para onde o caminho vai; gira para o rumo parado freando e volta para o caminho saindo (pelo tempo)
	var yaw := RUMO_PARADO
	if t < T_PARADO:
		var tg := _rumo(_ch, float(_ch.L) * _chegada(clampf(t / T_PARADO, 0.0, 1.0)))
		yaw = tg + wrapf(RUMO_PARADO - tg, -PI, PI) * smoothstep(T_PARADO - 0.6, T_PARADO - 0.04, t)
	elif t > T_SAI:
		var u2 := clampf((t - T_SAI) / (T_SUMIU - T_SAI), 0.0, 1.0)
		var tg2 := _rumo(_sa, float(_sa.L) * pow(u2, K_SAI))
		yaw = RUMO_PARADO + wrapf(tg2 - RUMO_PARADO, -PI, PI) * smoothstep(T_SAI + 0.08, T_SAI + 0.8, t)
	if t > T_PARADO and t < T_SAI:
		yaw += 0.02 * sin(t * 0.9)
	var nariz := Vector3(sin(yaw), 0.0, cos(yaw))
	var direita := Vector3(-cos(yaw), 0.0, sin(yaw))
	# nariz baixo em velocidade e acelerando, nariz para cima freando (até ~22 graus)
	var af := acc.dot(nariz)
	var quer_p := clampf(sp * 0.0022 + 0.38 * tanh(af / 55.0), -0.38, 0.3)
	var quer_r := clampf(0.5 * tanh(acc.dot(direita) / 40.0), -0.45, 0.45)
	var k := 1.0 - exp(-delta * 9.0) if delta > 0.0 else 1.0
	_pitch = lerpf(_pitch, quer_p, k)
	_roll = lerpf(_roll, quer_r, k)
	_yaw = yaw
	_vel = vel
	heli.transform = Transform3D(Basis.from_euler(Vector3(_pitch, yaw, _roll)), p1)
	heli.visible = t < T_SUMIU + 0.1
	# pás: no máximo 0,55 rad por quadro (igual ao heli.gd), senão parecem girar ao contrário
	_rot_a = fmod(_rot_a + minf(30.0 * delta, 0.55), TAU)
	_tail_a = fmod(_tail_a + minf(120.0 * delta, 0.55), TAU)
	if rotor:
		rotor.rotation.y = _rot_a
	if cauda:
		cauda.rotation.x = _tail_a
	# luzes: giroflex vermelho 1 vez por segundo, estrobo branco duas piscadas
	for L in luzes:
		var li: MeshInstance3D = L[0]
		var f := fmod(t + (0.0 if L[1] == 0 else 0.37), 1.1)
		li.visible = heli.visible and (f < 0.09 if L[1] == 0 else (f < 0.05 or (f > 0.16 and f < 0.21)))


## altura de quem desce pela corda: escorrega rápido, aperta a corda e freia até ficar a um palmo do chão
static func _y_desce(tt: float) -> float:
	if tt < T_FREIA:
		return _hermite(Y_INI, -V_INI, Y_FREIA, -V_FREIA, T_FREIA - T_DESCE,
			clampf((tt - T_DESCE) / (T_FREIA - T_DESCE), 0.0, 1.0))
	return _hermite(Y_FREIA, -V_FREIA, Y_SOLTA, -V_SOLTA, T_SOLTA - T_FREIA,
		clampf((tt - T_FREIA) / (T_SOLTA - T_FREIA), 0.0, 1.0))


## personagem: escondido até começar a descer; desce girando de leve na corda, freia perto do chão, solta, vira para a
## frente esticando as pernas e cai agachado no lugar dele (pouso de herói), depois levanta.
## O agachamento usa só o começo da "WingLand" (mais fundo que isso a bermuda estica entre as pernas) com o tempo dela
## controlado aqui (velocidade 0 + seek), e levanta pela "Land"
func _personagem() -> void:
	var ap := _ap()
	if t < T_DESCE:
		return
	if _modo == "oculto":
		_aplica("real")
	var pos := Vector3.ZERO
	var yaw := _yaw_fim
	var y0 := _yaw_fim + ANG_DESCE
	if t < T_SOLTA:
		var u := (t - T_DESCE) / (T_SOLTA - T_DESCE)
		yaw = y0 + GIRO_DESCE * (u - 1.0) + GIRO_FREIA * smoothstep(T_FREIA, T_SOLTA, t)
		pos = _R - Vector3(sin(yaw), 0.0, cos(yaw)) * D_MAO
		pos.y = _y_desce(t)
		if _anim_fase < 1:
			_anim_fase = 1
			if ap:
				var c := RAPEL if ap.has_animation(RAPEL) else "RopeSlide"
				if ap.has_animation(c):
					ap.play(c, 0.0)
	elif t < T_POUSO:
		# soltou: vira de frente e estica as pernas para o chão (a pose do pouso entra misturando)
		var k := smoothstep(0.0, T_POUSO - T_SOLTA, t - T_SOLTA)
		var y1 := y0 + GIRO_FREIA
		pos = (_R - Vector3(sin(y1), 0.0, cos(y1)) * D_MAO).lerp(Vector3.ZERO, k)
		pos.y = lerpf(Y_SOLTA, 0.0, k)
		yaw = lerp_angle(y1, _yaw_fim, k)
		if _anim_fase < 2:
			_anim_fase = 2
			if ap and ap.has_animation("WingLand"):
				ap.play("WingLand", T_POUSO - T_SOLTA, 0.0)
				ap.seek(0.0, true)
	else:
		var dt := t - T_POUSO
		if _anim_fase < 2 and ap and ap.has_animation("WingLand"):
			ap.play("WingLand", 0.05, 0.0)
		if _anim_fase < 3:
			_anim_fase = 3
		if _anim_fase == 3:
			# impacto: agacha rápido e segura agachado um instante
			if ap and String(ap.current_animation) == "WingLand":
				var x := 0.038 * (1.0 - pow(1.0 - clampf(dt / 0.09, 0.0, 1.0), 2.0)) + 0.007 * clampf((dt - 0.09) / 0.33, 0.0, 1.0)
				ap.seek(x, true)
			if dt >= 0.42:
				_anim_fase = 4
				if ap and ap.has_animation("Land"):
					ap.play("Land", 0.28)
		if _anim_fase == 4 and dt >= 0.8:
			_anim_fase = 5
			if ap and ap.has_animation("IdleLobby"):
				ap.play("IdleLobby", 0.35)
	_poe(pos, yaw)


static func _hermite(y0: float, v0: float, y1: float, v1: float, dur: float, u: float) -> float:
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * y0 + (u3 - 2.0 * u2 + u) * dur * v0 + (-2.0 * u3 + 3.0 * u2) * y1 \
		+ (u3 - u2) * dur * v1


## põe o personagem num lugar/giro do espaço do efeito (convertendo para o espaço do pai dele, que pode girar)
func _poe(pos_l: Vector3, yaw_l: float) -> void:
	var gpos := global_transform * pos_l
	var gdir := global_transform.basis * Vector3(sin(yaw_l), 0.0, cos(yaw_l))
	var pa := alvo.get_parent() as Node3D
	if pa:
		alvo.position = pa.global_transform.affine_inverse() * gpos
		var dl := pa.global_transform.basis.inverse() * gdir
		alvo.rotation.y = atan2(dl.x, dl.z)
	else:
		alvo.position = gpos
		alvo.rotation.y = atan2(gdir.x, gdir.z)


## corda: jogada lá de cima (cai abrindo e bate no chão), presa no gancho; esticada até os pés enquanto ele desce;
## empurrada quando ele solta e depois recolhida para dentro do helicóptero
func _corda(delta: float) -> void:
	if t < T_CORDA:
		return
	var anc := _gancho()
	if not _corda_on:
		_corda_on = true
		corda.visible = true
		var h := 1.0 / 60.0
		var vh := Vector3(_vel.x, 0.0, _vel.z)
		for i in N_CORDA:
			var p := anc + Vector3(_rng.randf_range(-0.03, 0.03), -minf(float(i) * 0.05, 1.2), _rng.randf_range(-0.03, 0.03))
			var v := vh + Vector3(_rng.randf_range(-0.12, 0.12), -(V_CORDA + 12.0 * float(i) / float(N_CORDA - 1)), _rng.randf_range(-0.12, 0.12))
			_cp[i] = p
			_cq[i] = p - v * h
	if t >= T_RECOLHE:
		# puxada para dentro em ritmo constante logo depois do pouso: a ponta sobe e sai da tela em ~0,45 s
		var k := clampf((t - T_RECOLHE) / 1.1, 0.0, 1.0)
		_seg = _seg0 * maxf(0.03, 1.0 - k)
		if k >= 1.0:
			corda.visible = false
			return
	_acum = minf(_acum + delta, 4.0 / 60.0)
	while _acum >= 1.0 / 60.0:
		_acum -= 1.0 / 60.0
		_corda_passo(1.0 / 60.0, anc)
	mat_corda.set_shader_parameter("pts", _cp)


func _corda_passo(h: float, anc: Vector3) -> void:
	# até onde a corda vai reta (gancho até os pés de quem desce)
	var preso := -1
	var base := anc
	if t >= T_DESCE and t < T_SOLTA:
		base = Vector3(_R.x, maxf(_y_desce(t) + 0.1, 0.05), _R.z)
		preso = mini(int(anc.distance_to(base) / _seg), N_CORDA - 2)
	elif t >= T_SOLTA and not _empurrou:
		_empurrou = true
		var y0 := _yaw_fim + ANG_DESCE + GIRO_FREIA
		var f0 := Vector3(sin(y0), 0.0, cos(y0))
		for i in N_CORDA:
			if _cp[i].y > 0.2 and _cp[i].y < 2.2:
				_cq[i] -= f0 * 1.6 * h * clampf(1.0 - absf(_cp[i].y - 1.2), 0.2, 1.0)
	var g := Vector3(0, -12.0, 0) * h * h
	var centro := heli.position + Basis(Vector3.UP, _yaw) * Vector3(0.0, 0.0, 1.73) if heli else anc
	for i in range(1, N_CORDA):
		var p := _cp[i]
		var v := p - _cq[i]
		# resistência do ar: a corda grossa e pesada não fica balançando
		v = Vector3(v.x * 0.965, v.y * 0.992, v.z * 0.965)
		_cq[i] = p
		var np := p + v + g
		# corda esticada pelo próprio peso: a parte pendurada fica na linha do gancho até o chão (onde ele desce)
		if t > T_CORDA + 0.2 and t < T_SOLTA and np.y > 0.05:
			var lin := anc.lerp(Vector3(_R.x, 0.0, _R.z), clampf((anc.y - np.y) / maxf(anc.y, 0.1), 0.0, 1.0))
			np.x += (lin.x - np.x) * 0.07
			np.z += (lin.z - np.z) * 0.07
		# vento do rotor: empurra para fora perto do chão, com rajadas
		if t > T_PARADO - 0.2 and t < T_SAI + 0.4 and np.y < 1.0:
			var off := Vector3(np.x - centro.x, 0.0, np.z - centro.z)
			var dl := off.length()
			if dl > 0.01:
				var raj := 0.6 + 0.4 * sin(t * 13.0 + float(i) * 0.7)
				np += off / dl * (2.2 * raj) * h * h
		if np.y < CHAO:
			np.y = CHAO
			np.x = p.x + (np.x - p.x) * 0.3
			np.z = p.z + (np.z - p.z) * 0.3
			if i == N_CORDA - 1 and not _bateu:
				_bateu = true
				poeira_corda.global_position = global_transform * Vector3(np.x, 0.05, np.z)
				poeira_corda.restart()
				poeira_corda.emitting = true
		_cp[i] = np
	for _it in 10:
		_cp[0] = anc
		if preso >= 0:
			for i in preso + 1:
				_cp[i] = anc.lerp(base, minf(1.0, float(i) * _seg / maxf(anc.distance_to(base), 0.001)))
		for i in N_CORDA - 1:
			var a := _cp[i]
			var b := _cp[i + 1]
			var d := b - a
			var l := d.length()
			if l > _seg and l > 0.00001:
				var c := d * ((l - _seg) / l)
				if i <= preso or i == 0:
					_cp[i + 1] = b - c
				else:
					_cp[i] = a + c * 0.5
					_cp[i + 1] = b - c * 0.5
		for i in range(1, N_CORDA):
			if _cp[i].y < CHAO:
				var q := _cp[i]
				q.y = CHAO
				_cp[i] = q
	# passada final do gancho para baixo: nenhum pedaço fica mais comprido que o tamanho dele (corda não estica)
	for i in range(1, N_CORDA):
		var d := _cp[i] - _cp[i - 1]
		var l := d.length()
		if l > _seg and l > 0.00001:
			var q := _cp[i - 1] + d * (_seg / l)
			q.y = maxf(q.y, CHAO)
			_cp[i] = q


## sombra, poeira do rotor e poeira do pouso
func _efeitos() -> void:
	if heli == null:
		return
	var hp := heli.position
	var alto := maxf(hp.y, 0.0)
	# sombra quase embaixo do helicóptero, puxada um pouco para trás (a luz vem do lado da câmera); só perto do lugar
	var sp := Vector3(hp.x - 0.05 * alto, CHAO, hp.z - 0.12 * alto)
	var forca := 0.45 * pow(clampf(1.0 - (alto - 4.0) / 16.0, 0.0, 1.0), 2.0)
	forca *= 1.0 - smoothstep(4.0, 7.5, Vector2(sp.x, sp.z).length())
	if not heli.visible:
		forca = 0.0
	sombra.visible = forca > 0.005
	if sombra.visible:
		sombra.position = sp
		sombra.rotation = Vector3(0.0, heli.rotation.y, 0.0)
		mat_sombra.set_shader_parameter("forca", forca)
		mat_sombra.set_shader_parameter("borrao", clampf(0.08 + alto * 0.022, 0.08, 0.6))
		mat_sombra.set_shader_parameter("giro", _rot_a * 2.0)
		mat_sombra.set_shader_parameter("origem", global_position)
	# vento do rotor levantando poeira embaixo dele (só quando está baixo e perto)
	var hub := heli.transform * Vector3(0.0, 0.0, 1.73)
	var perto := t > 0.95 and t < T_SAI + 0.35 and alto < 9.0 and Vector2(hub.x, hub.z).length() < 4.5
	if _vitrine:
		vento.position = Vector3(0.0, 0.03, 0.0)
	else:
		vento.position = Vector3(hub.x, 0.05, hub.z)
	if vento.emitting != perto:
		vento.emitting = perto
	if t >= T_POUSO and not poeira_pouso.emitting and _anim_fase >= 3 and not poeira_pouso.has_meta("foi"):
		poeira_pouso.set_meta("foi", true)
		poeira_pouso.position = Vector3(0.0, 0.04, 0.0)
		poeira_pouso.restart()
		poeira_pouso.emitting = true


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
		elif ov != mat_oculto:
			_mats[m][0] = ov
			_mats[m][1] = ol
	for m in _mats.keys():
		if not is_instance_valid(m):
			_mats.erase(m)
			continue
		var orig: Array = _mats[m]
		var quer_ov = orig[0]
		var quer_ol = orig[1]
		if modo == "oculto":
			quer_ov = mat_oculto
			quer_ol = null
		if m.material_override != quer_ov:
			m.material_override = quer_ov
		if m.material_overlay != quer_ol:
			m.material_overlay = quer_ol
	_modo = modo


func _ap() -> AnimationPlayer:
	if not is_instance_valid(alvo):
		return null
	return alvo.get_node_or_null("DZAnim") as AnimationPlayer


func _fim() -> void:
	t = -1.0
	_aplica("real")
	_solta_personagem()
	terminou.emit()
	queue_free()


## devolve o personagem parado no lugar e no giro de antes (fim normal ou efeito apagado no meio)
func _solta_personagem() -> void:
	if not is_instance_valid(alvo):
		return
	alvo.position = _p_orig
	alvo.rotation.y = _r_orig
	var ap := _ap()
	if ap and ap.is_inside_tree() and ap.has_animation("IdleLobby"):
		var c := String(ap.current_animation)
		if c == RAPEL or c == "RopeSlide" or c == "WingLand" or c == "Land" or c == "":
			ap.play("IdleLobby", 0.25)


func _exit_tree() -> void:
	if _modo != "real" and _modo != "":
		_aplica("real")
	if t >= 0.0:
		t = -1.0
		_solta_personagem()
