## ZONA AZUL: zona de loot bom. Uma por partida (Clássico e Ranqueada, na Ilha e no Deserto), sorteada pela semente
## da partida (sai igual em todos os aparelhos) entre os lugares do mapa com mais pontos de loot. Dentro dela todo
## ponto de loot tem item, vem mais coisa por ponto e o que vem é melhor (items.gd LOOT_AZUL: capacete, colete e
## mochila nível 2 e 3, fuzis, snipers, lunetas, kits) e ainda alguns nível 3 garantidos (loot.gd pergunta aqui).
## Aparece desde o avião: no minimapa e no mapa grande (círculo azul cheio com a mochila), num aviso com o nome do
## lugar e no mundo, como uma parede azul clara em volta da área e um facho de luz no meio (visto do avião).
## Algumas equipes de bots saltam para lá (atrair_bots): quem vai atrás do loot bom encontra disputa.
## Quando a zona segura já passou dela (a área toda ficou de fora), some do mapa e do mundo.
extends Node3D

const PERFIL = preload("res://scripts/mapa_perfil.gd")
const R_ILHA := 85.0          # raio da zona (m)
const R_DESERTO := 70.0
const BUSCA := 120.0          # em volta do nome do lugar: onde ficam as construções dele
const MIN_PONTOS := 25        # lugar com menos pontos de loot que isso dentro do círculo não vira zona azul
const CELL := 64.0
const FRACAO_BOTS := 0.12     # equipes de bots que saltam para a zona azul (se ela fica perto do caminho do avião)
const COR := Color(0.25, 0.62, 1.0)
const GARANTIDOS := ["mochila3", "mochila3", "colete3", "colete3", "capacete3", "capacete3", "mochila3", "colete3"]

var centro := Vector2.INF
var raio := 0.0
var nome := ""                 # lugar (em português; a tela traduz)
var semente := 0
var pontos := 0                # pontos de loot dentro dela
var main
var forca := 0.0               # 0..1: o desenho no mundo e no mapa aparece e some aos poucos
var _fim := false              # a zona segura passou dela: vai sumindo
var _parede: MeshInstance3D
var _facho: MeshInstance3D
var _mats: Array = []
var _cam_p := Vector3.INF
var _y0 := 0.0                 # onde a parede começa (m)
var _y_alto := 0.0             # piso mais alto dos pontos de loot dela
var _chao_ok := false          # o chão em volta já foi conferido com raios
var _tenta := 0.0
const ALTO_FACHO := 520.0

func ativa() -> bool:
	return centro != Vector2.INF and forca > 0.01

func dentro(p: Vector3) -> bool:
	return centro != Vector2.INF and Vector2(p.x - centro.x, p.z - centro.y).length() < raio

func setup(m, seed := -1) -> void:
	main = m
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed * 31 + 17          # sequência própria: não mexe no sorteio do loot (loot.gd)
	else:
		rng.randomize()
	semente = int(rng.seed & 0x3fffffff)
	raio = R_DESERTO if PERFIL.deserto() else R_ILHA
	var res: Resource = load(PERFIL.pasta() + "loot.res")
	if res == null:
		return
	var pts: PackedFloat32Array = res.get_meta("pts", PackedFloat32Array())
	# grade de 64 m com os pontos de cada célula: cada lugar só olha as células perto dele
	var grade := {}
	for i in range(0, pts.size(), 3):
		var q := Vector3(pts[i], pts[i + 1], pts[i + 2])
		var c := Vector2i(floori(q.x / CELL), floori(q.z / CELL))
		if not grade.has(c):
			grade[c] = []
		(grade[c] as Array).append(q)
	# candidatos: o centro de cada lugar puxado para o meio das construções dele; vale pelos pontos dentro do círculo
	var cands: Array = []
	var tot := 0.0
	for pl in PERFIL.lugares():
		var c0 := Vector2(float(pl[1]), float(pl[2]))
		var perto := _pontos(grade, c0, BUSCA)
		if perto.size() < MIN_PONTOS:
			continue
		var soma := Vector2.ZERO
		for q in perto:
			soma += Vector2((q as Vector3).x, (q as Vector3).z)
		var cc: Vector2 = soma / float(perto.size())
		var dentro_c := _pontos(grade, cc, raio)
		if dentro_c.size() < MIN_PONTOS:
			continue
		var wt := pow(float(dentro_c.size()), 0.7)    # lugar grande sai mais, mas os outros também saem
		cands.append([cc, dentro_c, String(pl[0]), wt])
		tot += wt
	if cands.is_empty():
		return
	var r := rng.randf() * tot
	var esc: Array = cands[cands.size() - 1]
	for cd in cands:
		r -= float(cd[3])
		if r <= 0.0:
			esc = cd
			break
	centro = esc[0]
	nome = esc[2]
	var lista: Array = esc[1]
	pontos = lista.size()
	# altura da parede: do piso mais baixo dos pontos até bem acima do mais alto (o chão em volta é conferido com raios
	# quando a câmera chega perto: aí o mapa daquele lugar já tem colisão)
	var y0 := INF
	var y1 := -INF
	for q in lista:
		y0 = minf(y0, (q as Vector3).y)
		y1 = maxf(y1, (q as Vector3).y)
	_y_alto = y1
	_montar(y0 - 14.0)

## pontos (x, y, z) da grade a menos de R de c (no chão: só x e z contam)
func _pontos(grade: Dictionary, c: Vector2, R: float) -> Array:
	var out: Array = []
	var r2 := R * R
	for gx in range(floori((c.x - R) / CELL), floori((c.x + R) / CELL) + 1):
		for gz in range(floori((c.y - R) / CELL), floori((c.y + R) / CELL) + 1):
			var L = grade.get(Vector2i(gx, gz))
			if L == null:
				continue
			for q in L:
				var v: Vector3 = q
				if Vector2(v.x - c.x, v.z - c.y).length_squared() < r2:
					out.append(v)
	return out

func _montar(base: float) -> void:
	var sh: Shader = load("res://assets/zona_azul.gdshader")
	_parede = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = raio
	cm.bottom_radius = raio
	cm.height = 1.0
	cm.radial_segments = 96
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	_parede.mesh = cm
	_parede.material_override = _mat(sh, false)
	_parede.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_parede)
	# facho de luz no meio: fino e alto, se vê do avião e de longe (perto some)
	_facho = MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 6.0
	fm.bottom_radius = 6.0
	fm.height = ALTO_FACHO
	fm.radial_segments = 12
	fm.rings = 1
	fm.cap_top = false
	fm.cap_bottom = false
	_facho.mesh = fm
	_facho.material_override = _mat(sh, true)
	_facho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_facho)
	_base(base)
	forca = 1.0
	_aplica_forca()

## põe a parede e o facho a partir da altura y (chão mais baixo em volta)
func _base(y: float) -> void:
	_y0 = y
	var alto := maxf(80.0, _y_alto - y + 50.0)
	(_parede.mesh as CylinderMesh).height = alto
	_parede.position = Vector3(centro.x, y + alto * 0.5, centro.y)
	_facho.position = Vector3(centro.x, y + ALTO_FACHO * 0.5, centro.y)
	for i in _mats.size():
		var m: ShaderMaterial = _mats[i]
		m.set_shader_parameter("base_y", y)
		m.set_shader_parameter("alto", ALTO_FACHO if i == 1 else alto)

## o chão em volta da zona, com raios (só quando o mapa daquele lugar já tem colisão): a parede começa embaixo dele
func _confere_chao() -> void:
	var sp := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var lo := INF
	var n := 0
	for k in 16:
		var a := TAU * k / 16.0
		var x := centro.x + cos(a) * raio
		var z := centro.y + sin(a) * raio
		q.from = Vector3(x, _y_alto + 200.0, z)
		q.to = Vector3(x, _y0 - 80.0, z)
		var r := sp.intersect_ray(q)
		if r:
			lo = minf(lo, (r.position as Vector3).y)
			n += 1
	if n >= 8:
		_chao_ok = true
		if lo - 3.0 < _y0:
			_base(lo - 3.0)

func _mat(sh: Shader, facho: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("facho", facho)
	m.set_shader_parameter("cor", Vector3(COR.r, COR.g, COR.b))
	_mats.append(m)
	return m

func _aplica_forca() -> void:
	for m in _mats:
		(m as ShaderMaterial).set_shader_parameter("forca", forca)
	var vis := forca > 0.01
	if _parede:
		_parede.visible = vis
	if _facho:
		_facho.visible = vis

func _process(dt: float) -> void:
	if centro == Vector2.INF or _parede == null:
		set_process(false)
		return
	# a zona segura passou dela (a área toda ficou de fora): some aos poucos do mundo e do mapa
	var zn = main.get("zone") if main else null
	if zn != null and not _fim:
		var zc: Vector2 = zn.center
		if centro.distance_to(zc) > float(zn.radius) + raio:
			_fim = true
	if _fim and forca > 0.0:
		forca = maxf(0.0, forca - dt / 6.0)
		_aplica_forca()
		if forca <= 0.0:
			set_process(false)
			return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cp := cam.global_position
		if not _chao_ok and Vector2(cp.x - centro.x, cp.z - centro.y).length() < 420.0:
			_tenta -= dt
			if _tenta <= 0.0:
				_tenta = 2.0
				_confere_chao()
		if cp.distance_squared_to(_cam_p) > 0.25:
			_cam_p = cp
			for m in _mats:
				(m as ShaderMaterial).set_shader_parameter("cam", cp)

## algumas equipes de bots saltam para a zona azul (só quando ela fica a um alcance do caminho do avião). Sorteio
## próprio (não mexe no dos bots): sai igual em todos os aparelhos
func atrair_bots(bots, d) -> void:
	if centro == Vector2.INF or bots == null or d == null:
		return
	var a: Vector2 = d.start
	var dir: Vector2 = d.dir
	var rel := centro - a
	var along := rel.dot(dir)
	if absf(rel.cross(dir)) > 560.0:
		return
	var total := float(d.total)
	var tt := clampf(along / maxf(1.0, float(d.speed)) - 3.0, 0.1 * total, 0.9 * total)
	var rng := RandomNumberGenerator.new()
	rng.seed = semente + 7
	var alvo := {}                        # equipe -> [ponto de pouso, hora do salto] (ou [] se não vai)
	for b in bots.list:
		var tm := int(b.team)
		if tm <= 0:
			continue                          # os parceiros do jogador saltam com ele
		if not alvo.has(tm):
			if rng.randf() < FRACAO_BOTS:
				var ang := rng.randf() * TAU
				var rr := sqrt(rng.randf()) * raio * 0.55
				alvo[tm] = [centro + Vector2(cos(ang), sin(ang)) * rr, tt + rng.randf_range(-2.0, 1.0)]
			else:
				alvo[tm] = []
		var A: Array = alvo[tm]
		if A.is_empty():
			continue
		# a equipe pousa junta (como em bots._make_teams): o mesmo ponto com uns metros de diferença
		b.land = (A[0] as Vector2) + Vector2(rng.randf_range(-14, 14), rng.randf_range(-14, 14))
		b.home = b.land
		b.tj = float(A[1]) + rng.randf_range(0.0, 1.0)

## itens nível 3 garantidos (espalhados em pontos sorteados dentro dela): loot.gd chama no fim do sorteio do mapa
func garantidos() -> Array:
	return GARANTIDOS
