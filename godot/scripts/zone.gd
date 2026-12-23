## Zona segura que fecha (como no jogo antigo, no tamanho da ilha daqui): 5 fases, cada uma com uma espera e
## um tempo fechando; o centro vai andando até a zona final, que fica sempre em terra. Fora da zona perde vida
## (cada fase dói mais). A parede é azul transparente, mais forte embaixo, com faixas subindo devagar.
extends Node3D

const DZSteps = preload("res://scripts/steps.gd")
const CENTER0 := Vector2(-19.0, -31.0)       # centro da ilha
const PERFIL = preload("res://scripts/mapa_perfil.gd")
var CENTER := CENTER0                         # centro do mapa (o Deserto troca no setup: mapa_perfil.gd)
var FINAL_R := 800.0                          # a zona final cai até esta distância do centro
## valores do Battle Royale (o Contra Squad troca por uma arena pequena: arena())
var R0 := 1790.0                              # antes de começar: cobre a ilha toda
# ilha menor (0.99.183, bordas vazias cortadas): o 1º círculo aperta mais (1210 -> 1050 m, a mesma pressão de antes
# sobre a terra que sobrou), a 1ª espera começa antes (2 min -> 1,5 min, o voo agora é 34 s) e é mais curta, e o 1º
# fechamento ganha 20 s para a parede andar na mesma velocidade de antes (a faixa ficou mais larga)
var RADII := [1050.0, 770.0, 440.0, 220.0, 76.0, 0.0]
var WAIT := [120.0, 120.0, 100.0, 80.0, 60.0, 45.0]       # espera antes de fechar (s)
var SHRINK := [120.0, 80.0, 65.0, 55.0, 45.0, 60.0]       # tempo fechando (s); a última fecha até sumir
var START := 90.0                             # a 1ª espera começa 1,5 min depois do início da partida
var DPS := [1.5, 2.7, 3.9, 5.1, 6.3, 8.0, 10.0]           # vida por segundo fora da zona, por fase

var t := 0.0
var radius := R0
var center := CENTER0
var phase := 0               # 0..5 fases (a 6ª fecha até sumir), 6 = acabou
var closing := false
var left := 0.0              # segundos até a próxima mudança (espera ou fechamento)
var final_pt := CENTER0
var _centers: Array = []     # centro de cada fase (0 = começo)
var mseed := 0               # semente usada (lojas do mapa, map_shops.gd)
var _wall: MeshInstance3D
var _mat: ShaderMaterial
var _far := -1.0             # alcance da câmera já mandado ao shader (só muda com a qualidade ou outra câmera)
var _wp := Vector3.INF       # posição e escala da parede já aplicadas (nas esperas ficam paradas)
var _ws := Vector3.INF

func setup(seed := -1) -> void:
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	mseed = int(rng.seed & 0x3fffffff)
	if PERFIL.deserto():
		var zd: Dictionary = PERFIL.ZONA_DESERTO
		CENTER = zd.c
		R0 = float(zd.r0)
		FINAL_R = float(zd.final_r)
		START = float(zd.start)
		RADII = (zd.radii as Array).duplicate()
		WAIT = (zd.wait as Array).duplicate()
		SHRINK = (zd.shrink as Array).duplicate()
		radius = R0
		center = CENTER
		final_pt = CENTER
	# zona final em terra, longe da beira: sorteia até achar chão
	for tries in 200:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * FINAL_R
		var p := CENTER + Vector2(cos(a), sin(a)) * d
		if _land(p) and _land(p + Vector2(60, 0)) and _land(p - Vector2(60, 0)) and _land(p + Vector2(0, 60)) and _land(p - Vector2(0, 60)):
			final_pt = p
			break
	# cada centro anda para a zona final na proporção do que o raio já fechou
	var tot: float = R0 - float(RADII[RADII.size() - 2])
	_centers = [CENTER]
	for r in RADII:
		_centers.append(CENTER.lerp(final_pt, clampf((R0 - float(r)) / tot, 0.0, 1.0)))
	_build_wall()
	_update()

static func _land(p: Vector2) -> bool:
	return DZSteps.terra(p.x, p.y)

func _build_wall() -> void:
	_wall = MeshInstance3D.new()
	_wp = Vector3.INF
	_ws = Vector3.INF
	_far = -1.0                  # material novo: o alcance vai de novo no próximo quadro
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	# de -20 a 170 m (centro em 75, _update): acima de 170 o shader zera o alfa (zone.gdshader, smoothstep 50-170),
	# então a parte de cima só gastava a placa de vídeo sem mudar nenhum pixel. Mudou o 170 lá: muda aqui também
	cm.height = 190.0
	cm.radial_segments = 128
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	_wall.mesh = cm
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/zone.gdshader")
	_wall.material_override = _mat
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.extra_cull_margin = 16384.0
	# a mesma caixa da parede de 260 m (de -20 a 240): o centro dela decide a ordem de desenho com a fumaça e os
	# outros transparentes, então essa ordem fica igual à de antes
	_wall.custom_aabb = AABB(Vector3(-1.0, -95.0, -1.0), Vector3(2.0, 260.0, 2.0))
	add_child(_wall)

func _process_dz(dt: float) -> void:
	var passo := dt
	if _acerto != 0.0:
		var c := clampf(_acerto, -dt, dt)          # acerto do relógio da partida online (acerta): até 1 s por segundo
		passo += c
		_acerto -= c
	t += passo
	_update()
	var cam := get_viewport().get_camera_3d()
	if cam:
		_mat.set_shader_parameter("cam", cam.global_position)
		if cam.far != _far:
			_far = cam.far
			_mat.set_shader_parameter("far", _far)

func _update() -> void:
	var s := t - START
	if s < 0.0:
		phase = 0
		closing = false
		left = -s
		radius = R0
		center = CENTER
	else:
		var acc := 0.0
		phase = RADII.size()
		for i in RADII.size():
			var w: float = WAIT[i]
			var sh: float = SHRINK[i]
			if s < acc + w:
				phase = i
				closing = false
				left = acc + w - s
				radius = R0 if i == 0 else float(RADII[i - 1])
				center = _centers[i]
				break
			if s < acc + w + sh:
				phase = i
				closing = true
				var k := (s - acc - w) / sh
				left = acc + w + sh - s
				radius = lerpf(R0 if i == 0 else float(RADII[i - 1]), float(RADII[i]), k)
				center = (_centers[i] as Vector2).lerp(_centers[i + 1], k)
				break
			acc += w + sh
		if phase >= RADII.size():
			closing = false
			left = 0.0
			radius = RADII[RADII.size() - 1]
			center = final_pt
	if _wall:
		# só mexe na parede quando muda (cada troca avisa a cena e a placa de vídeo)
		var wp := Vector3(center.x, 75.0, center.y)
		if wp != _wp:
			_wp = wp
			_wall.position = wp
		var ws := Vector3(radius, 1.0, radius)
		if ws != _ws:
			_ws = ws
			_wall.scale = ws

## partida online: o relógio desta zona segue o de quem roda os bots (match_net.gd manda o dele junto com os bots, e
## chega aqui já somado com a idade do pacote). Antes cada celular contava o seu: quem terminava de carregar depois
## (ou ficava com o jogo parado) via a zona e a zona vermelha (que sai deste relógio) aparecerem e fecharem mais tarde,
## e um levava dano num lugar que para o outro ainda era dentro da zona. Diferença pequena: corrige aos poucos (até
## 1 s por segundo; adiantada, a zona só espera, nunca anda para trás). Grande (carregou muito depois, celular parado):
## pula direto para a hora certa
const ACERTO_PULO := 4.0        # s: diferença maior que isso pula direto
const ACERTO_FOLGA := 0.15      # s: diferença menor que isso fica como está (a idade do pacote é só uma conta)
var _acerto := 0.0              # s que ainda faltam acertar (+ atrasada, - adiantada)
func acerta(alvo: float) -> void:
	if not is_finite(alvo) or alvo < 0.0:
		return
	var dif := alvo - t
	if absf(dif) >= ACERTO_PULO:
		t = alvo
		_acerto = 0.0
		_update()
	elif absf(dif) <= ACERTO_FOLGA:
		_acerto = 0.0
	else:
		_acerto = dif

## Contra Squad: arena pequena em volta de c (raio r0) que fecha em etapas até sumir, sempre no mesmo centro
func arena(c: Vector2, r0: float, radii: Array, waits: Array, shrinks: Array, dps: Array) -> void:
	R0 = r0
	RADII = radii
	WAIT = waits
	SHRINK = shrinks
	DPS = dps
	START = 0.0
	final_pt = c
	_centers = [c]
	for r in RADII:
		_centers.append(c)
	t = 0.0
	_acerto = 0.0
	_update()

## centro e raio da zona no tempo tt da partida (a mesma conta do _update, sem mexer em nada): [centro, raio].
## A zona vermelha (bombardeio.gd) sorteia as áreas dela dentro da zona da hora das bombas
func circulo_em(tt: float) -> Array:
	var s := tt - START
	if s < 0.0:
		return [CENTER, R0]
	var acc := 0.0
	for i in RADII.size():
		var w: float = WAIT[i]
		var sh: float = SHRINK[i]
		var r0: float = R0 if i == 0 else float(RADII[i - 1])
		if s < acc + w:
			return [_centers[i], r0]
		if s < acc + w + sh:
			var k := (s - acc - w) / sh
			return [(_centers[i] as Vector2).lerp(_centers[i + 1], k), lerpf(r0, float(RADII[i]), k)]
		acc += w + sh
	return [final_pt, float(RADII[RADII.size() - 1])]

func outside(p: Vector3) -> bool:
	return Vector2(p.x - center.x, p.z - center.y).length() > radius

## dano por segundo fora da zona agora
func dps() -> float:
	return DPS[mini(phase, DPS.size() - 1)]

## próxima zona (para onde ir): centro e raio de destino da fase atual
func next_center() -> Vector2:
	if t < START:
		return _centers[1]
	return _centers[mini(phase + 1, _centers.size() - 1)]

func next_radius() -> float:
	return RADII[mini(phase, RADII.size() - 1)]

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("zona", t0)
