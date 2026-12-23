## ZONA VERMELHA (bombardeio): de tempos em tempos, no Clássico e na Ranqueada (Ilha e Deserto), uma área vermelha
## aparece dentro da zona segura. Quem está dentro (ou perto) ouve a sirene e vê a contagem (zonas_hud.gd); acabado o
## aviso, caem bombas na área por uns 20 s e depois ela some. Dentro de construção (teto em cima) a bomba não
## machuca: só quem está fora.
## Tudo sai da semente da zona (zone.mseed) e do relógio da partida (zone.t): as áreas, a hora e o lugar de cada bomba
## saem iguais em todos os aparelhos, sem mandar nada pela rede. Cada aparelho machuca só o próprio jogador; os bots,
## só quem manda neles (offline, ou o dono da partida online). Os bots fogem da área no aviso e nas bombas (bots.gd
## pergunta aqui: perigo / perigo2 / rumo).
extends Node3D

const PERFIL = preload("res://scripts/mapa_perfil.gd")
const DZSteps = preload("res://scripts/steps.gd")
const VFX = preload("res://scripts/veh_fx.gd")
const DIST = preload("res://scripts/distancias.gd")

const AVISO := 12.0          # sirene e contagem antes da 1ª bomba (s); o som da sirene (sirene.ogg) tem 12,6 s
const DURA := 22.0           # bombas caindo (s)
const SOME := 3.0            # depois das bombas a área some aos poucos (s)
const QUEDA := 2.3           # o assobio (bomba_assobio.ogg, 2,35 s) começa este tanto antes da bomba bater
const R_BOMBA := 11.0        # alcance do dano de cada bomba (m)
const DANO := 230.0          # dano no ponto da explosão (cai com a distância)
const COR := Color(1.0, 0.2, 0.14)
const PERTO_FX := 420.0      # explosão mais longe da câmera que isso: só o estrondo (sem fogo nem fumaça)
const PERTO_ASSOBIO := 140.0
const MAX_ASSOBIOS := 3
const ALTO := 90.0           # altura da parede vermelha (m)
const SIRENE_LONGE := 260.0  # fora da área, a sirene ainda se ouve (mais baixa) até esta distância da beira

var lista: Array = []        # áreas da partida, em ordem de hora: {t, c, r, y, b: [[hora, Vector2], ...]}
var main
var idx := 0                 # área da vez
var centro := Vector2.INF
var raio := 0.0
var fase := 0                # 0 nada · 1 aviso (sirene e contagem) · 2 bombas caindo · 3 sumindo
var falta := 0.0             # segundos até a 1ª bomba (aviso) ou até a última (bombas)
var forca := 0.0             # 0..1: o desenho no mapa e no mundo aparece e some aos poucos
var novo := 0                # conta as áreas anunciadas (o aviso da tela olha quando muda)
var _anunciada := -1
var _ativa_i := -1           # área montada no mundo agora
var _bi := 0                 # próxima bomba a estourar (da área da vez)
var _wi := 0                 # próxima bomba a assobiar
var _assobios := 0
var _sirene: AudioStreamPlayer
var _sir_on := false
var _parede: MeshInstance3D
var _mat: ShaderMaterial
var _cam_p := Vector3.INF
var _chao_ok := false
var _tenta := 0.0
var _y0 := 0.0
var _abrigo_f := -1          # teto em cima do jogador: um raio por quadro, no máximo
var _abrigo := false
var _t := 0.0
var _des := false           # deserto: poeira das bombas cor de areia

func ativa() -> bool:
	return centro != Vector2.INF and fase >= 1 and forca > 0.01

func dentro(p: Vector3, margem := 0.0) -> bool:
	return centro != Vector2.INF and fase >= 1 and Vector2(p.x - centro.x, p.z - centro.y).length() < raio + margem

## aviso ou bombas e o ponto dentro da área (com folga): os bots fogem e o aviso grande aparece
func perigo(p: Vector3, margem := 0.0) -> bool:
	return (fase == 1 or fase == 2) and Vector2(p.x - centro.x, p.z - centro.y).length() < raio + margem

func perigo2(p: Vector2, margem := 0.0) -> bool:
	return (fase == 1 or fase == 2) and p.distance_to(centro) < raio + margem

## rumo de um bot que está em p indo para t: dentro da área, um ponto de fuga fora dela; fora, o destino não pode
## cair dentro (é empurrado para a beira de fora)
func rumo(p: Vector2, t: Vector2, y := NAN) -> Vector2:
	if fase != 1 and fase != 2:
		return t
	if p.distance_to(centro) < raio + 10.0:
		return _fuga(p, y)
	if t.distance_to(centro) < raio + 8.0:
		var d := t - centro
		if d.length() < 0.1:
			d = p - centro
		return centro + d.normalized() * (raio + 22.0)
	return t

## saída mais perto para fora da área; com a altura do bot (y), pula os rumos com parede logo na frente dele
func _fuga(p: Vector2, y := NAN) -> Vector2:
	var d := p - centro
	if d.length() < 0.5:
		d = Vector2(1, 0)
	var a0 := d.angle()
	var zn = main.get("zone") if main else null
	var sp: PhysicsDirectSpaceState3D = null if is_nan(y) else get_world_3d().direct_space_state
	var reserva := Vector2.INF
	for k in 9:
		var lado := 1.0 if k % 2 == 1 else -1.0
		var a := a0 + 0.45 * ceilf(k / 2.0) * lado
		var q := centro + Vector2(cos(a), sin(a)) * (raio + 30.0)
		if zn != null and Vector2(q.x - zn.center.x, q.y - zn.center.y).length() > float(zn.radius) - 10.0:
			continue                          # não foge para fora da zona segura
		if not DZSteps.terra(q.x, q.y):
			continue
		if sp:
			var dir := (q - p).normalized()
			var o := Vector3(p.x, y + 1.2, p.y)
			var rq := PhysicsRayQueryParameters3D.create(o, o + Vector3(dir.x, 0.0, dir.y) * 10.0)
			rq.collision_mask = 1
			if not sp.intersect_ray(rq).is_empty():
				if reserva == Vector2.INF:
					reserva = q
				continue                      # parede na frente: tenta outro lado
		return q
	if reserva != Vector2.INF:
		return reserva
	return centro + d.normalized() * (raio + 30.0)

func setup(m) -> void:
	main = m
	var zn = m.get("zone")
	if zn == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(zn.mseed) * 13 + 5          # sequência própria (não mexe nas lojinhas nem na zona)
	var des := PERFIL.deserto()
	_des = des
	var t: float = (120.0 if des else 150.0) + rng.randf_range(0.0, 40.0)
	var maxn := 4 if des else 5
	var nb := 50 if des else 80                # bombas por área (~0,6 % da área coberta por bomba: ficar fora é arriscado)
	# pontos de loot (construções): boa parte das áreas cai em cima de algum lugar com casas, onde tem gente
	var pts := PackedFloat32Array()
	var res: Resource = load(PERFIL.pasta() + "loot.res")
	if res:
		pts = res.get_meta("pts", PackedFloat32Array())
	var npts := pts.size() / 3
	# zona azul (zona_azul.gd, criada antes): o bombardeio não cai em cima dela (é onde todos pulam atrás de loot)
	var az_c := Vector2.INF
	var az_r := 0.0
	var az = m.get("azul")
	if az != null and is_instance_valid(az) and az.centro != Vector2.INF:
		az_c = az.centro
		az_r = float(az.raio)
	var falhas := 0
	while lista.size() < maxn and falhas < 12:
		var rr := rng.randf_range(90.0, 110.0) if des else rng.randf_range(115.0, 150.0)
		var zc: Array = zn.circulo_em(t + AVISO)
		var zcen: Vector2 = zc[0]
		var zr: float = zc[1]
		if zr < rr * 2.0:
			break                                  # a zona segura já está pequena: acabou o bombardeio da partida
		var c := Vector2.INF
		for k in 30:
			var cand: Vector2
			if npts > 0 and rng.randf() < 0.65:
				var i := rng.randi() % npts
				cand = Vector2(pts[i * 3], pts[i * 3 + 2])
			else:
				var a := rng.randf() * TAU
				cand = zcen + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * (zr - rr * 0.5)
			if cand.distance_to(zcen) > zr - rr * 0.5 or not DZSteps.terra(cand.x, cand.y):
				continue
			if az_c != Vector2.INF and cand.distance_to(az_c) < rr + az_r + 40.0:
				continue
			c = cand
			break
		if c == Vector2.INF:
			t += 60.0
			falhas += 1
			continue
		var bs: Array = []
		for k in nb:
			var bt := t + AVISO + 0.3 + rng.randf() * (DURA - 0.8)
			var bp := c
			for tr in 4:
				var a := rng.randf() * TAU
				bp = c + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * rr
				if DZSteps.terra(bp.x, bp.y):
					break
			bs.append([bt, bp])
		bs.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		lista.append({"t": t, "c": c, "r": rr, "y": _chao_aprox(pts, c), "b": bs})
		t += AVISO + DURA + (rng.randf_range(90.0, 140.0) if des else rng.randf_range(100.0, 160.0))
	_sirene = AudioStreamPlayer.new()
	_sirene.stream = load("res://assets/sfx/zona/sirene.ogg")
	_sirene.volume_db = -80.0
	add_child(_sirene)

## altura do chão perto de c sem raio (antes do mapa montar): o piso mais baixo dos pontos de loot em volta.
## Ao ligar a área, os raios de _confere_chao acertam a base da parede
static func _chao_aprox(pts: PackedFloat32Array, c: Vector2) -> float:
	var lo := INF
	var best := INF
	var by := 0.0
	for i in range(0, pts.size(), 3):
		var d2 := Vector2(pts[i] - c.x, pts[i + 2] - c.y).length_squared()
		if d2 < 160.0 * 160.0:
			lo = minf(lo, pts[i + 1])
		if d2 < best:
			best = d2
			by = pts[i + 1]
	return lo if lo != INF else by

func _process(dt: float) -> void:
	_t += dt
	var zn = main.get("zone") if main else null
	if zn == null or lista.is_empty():
		set_process(false)
		return
	if main.get("ended") == true:
		_desliga()
		set_process(false)
		return
	var now: float = zn.t
	while idx < lista.size() and now > float(lista[idx].t) + AVISO + DURA + SOME:
		idx += 1
		_bi = 0
		_wi = 0
	if idx >= lista.size():
		_desliga()
		set_process(false)
		return
	var z: Dictionary = lista[idx]
	var t0: float = z.t
	if now < t0:
		if fase != 0:
			_desliga()
		return
	if _ativa_i != idx:
		_liga(z)
	var tb := t0 + AVISO
	var te := tb + DURA
	if now < tb:
		fase = 1
		falta = tb - now
		forca = clampf((now - t0) / 1.2, 0.0, 1.0)
	elif now < te:
		fase = 2
		falta = te - now
		forca = 1.0
	else:
		fase = 3
		falta = 0.0
		forca = clampf(1.0 - (now - te) / SOME, 0.0, 1.0)
	if _anunciada != idx:
		_anunciada = idx
		novo += 1
		if now < tb:
			_alerta()
	_bombas(z, now)
	_som(dt, now - t0)
	_parede_tick(dt)

func _liga(z: Dictionary) -> void:
	_ativa_i = idx
	centro = z.c
	raio = float(z.r)
	_chao_ok = false
	_tenta = 0.0
	if _parede == null:
		_parede = MeshInstance3D.new()
		_parede.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/zona_azul.gdshader")
		_mat.set_shader_parameter("facho", false)
		_mat.set_shader_parameter("cor", Vector3(COR.r, COR.g, COR.b))
		_mat.set_shader_parameter("claro", Vector3(1.0, 0.62, 0.5))
		_parede.material_override = _mat
		add_child(_parede)
	var cm := CylinderMesh.new()
	cm.top_radius = raio
	cm.bottom_radius = raio
	cm.height = ALTO
	cm.radial_segments = 80
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	_parede.mesh = cm
	_base(float(z.y) - 12.0)
	_confere_chao()                           # (as colisões do mapa estão sempre lá: a base certa já vista de longe)
	_parede.visible = false

func _desliga() -> void:
	fase = 0
	falta = 0.0
	forca = 0.0
	if _parede:
		_parede.visible = false
	if _sirene and _sirene.playing:
		_sirene.stop()
	_sir_on = false

func _base(y: float) -> void:
	_y0 = y
	_parede.position = Vector3(centro.x, y + ALTO * 0.5, centro.y)
	_mat.set_shader_parameter("base_y", y)
	_mat.set_shader_parameter("alto", ALTO)

## o chão em volta da área, com raios (só quando o mapa dali já tem colisão): a parede começa embaixo dele
func _confere_chao() -> void:
	var sp := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var lo := INF
	var n := 0
	for k in 12:
		var a := TAU * k / 12.0
		var x := centro.x + cos(a) * raio
		var zz := centro.y + sin(a) * raio
		q.from = Vector3(x, 450.0, zz)
		q.to = Vector3(x, -60.0, zz)
		var r := sp.intersect_ray(q)
		if r:
			lo = minf(lo, (r.position as Vector3).y)
			n += 1
	if n >= 6:
		_chao_ok = true
		_base(lo - 3.0)

func _parede_tick(dt: float) -> void:
	if _parede == null:
		return
	# no aviso a parede pulsa (chama a atenção); nas bombas fica firme
	var k := forca * ((0.72 + 0.28 * sin(_t * 6.0)) if fase == 1 else 1.0)
	_parede.visible = k > 0.01
	if not _parede.visible:
		return
	_mat.set_shader_parameter("forca", k)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cp := cam.global_position
		if not _chao_ok and Vector2(cp.x - centro.x, cp.z - centro.y).length() < raio + 350.0:
			_tenta -= dt
			if _tenta <= 0.0:
				_tenta = 1.5
				_confere_chao()
		if cp.distance_squared_to(_cam_p) > 0.25:
			_cam_p = cp
			_mat.set_shader_parameter("cam", cp)

## uma área nova: três bipes para todos (o aviso da tela diz onde); quem está dentro ouve a sirene logo depois
func _alerta() -> void:
	var a := AudioStreamPlayer.new()
	a.stream = load("res://assets/sfx/zona/zona_alerta.ogg")
	a.volume_db = -7.0
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)

## sirene: só no aviso. Dentro da área alta; fora, mais baixa até SIRENE_LONGE da beira; longe, nada
func _som(dt: float, desde: float) -> void:
	var alvo := -80.0
	if fase == 1:
		var cam := get_viewport().get_camera_3d()
		var cp: Vector3 = cam.global_position if cam else Vector3.INF
		if cp != Vector3.INF:
			var d := Vector2(cp.x - centro.x, cp.z - centro.y).length() - raio
			if d < 0.0:
				alvo = 0.0
			elif d < SIRENE_LONGE:
				alvo = lerpf(-7.0, -26.0, d / SIRENE_LONGE)
		if not _sir_on:
			_sir_on = true
			_sirene.volume_db = alvo
			_sirene.play(clampf(desde, 0.0, 11.0))
	elif _sir_on:
		alvo = -80.0
		if _sirene.volume_db <= -40.0:
			_sirene.stop()
			_sir_on = false
	if _sir_on:
		# sobe e desce macio (entrar e sair da área não dá tranco no som)
		var v := _sirene.volume_db
		var passo := dt * (40.0 if alvo > v else 25.0)
		_sirene.volume_db = minf(v + passo, alvo) if alvo > v else maxf(v - passo, alvo)

func _bombas(z: Dictionary, now: float) -> void:
	var bs: Array = z.b
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else Vector3.INF
	# assobio: começa antes da bomba bater (só as que caem perto de quem ouve, e poucas de uma vez)
	while _wi < bs.size() and float(bs[_wi][0]) - QUEDA <= now:
		var bt: float = bs[_wi][0]
		var bp: Vector2 = bs[_wi][1]
		_wi += 1
		if bt - now < QUEDA - 0.6 or cp == Vector3.INF:
			continue                          # já devia estar assobiando faz tempo (o jogo estava parado)
		if _assobios < MAX_ASSOBIOS and Vector2(cp.x - bp.x, cp.z - bp.y).length() < PERTO_ASSOBIO:
			_assobio(Vector3(bp.x, cp.y + 30.0, bp.y), bt - now)
	while _bi < bs.size() and float(bs[_bi][0]) <= now:
		var bt2: float = bs[_bi][0]
		var bp2: Vector2 = bs[_bi][1]
		_bi += 1
		if now - bt2 > 1.0:
			continue                          # velha: o jogo estava parado (segundo plano) ou entrou atrasado
		_estoura(bp2, float(z.y), cp, _bi % 2 == 0)

func _assobio(at: Vector3, lead: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/sfx/zona/bomba_assobio.ogg")
	a.unit_size = 22.0
	a.max_distance = 260.0
	a.volume_db = 0.0
	add_child(a)
	a.global_position = at
	_assobios += 1
	a.play(clampf(2.35 - lead, 0.0, 2.0))
	a.finished.connect(func():
		_assobios -= 1
		a.queue_free())

func _estoura(bp: Vector2, y_aprox: float, cp: Vector3, par: bool) -> void:
	var dc := Vector2(cp.x - bp.x, cp.z - bp.y).length() if cp != Vector3.INF else 1e9
	var at := Vector3(bp.x, y_aprox, bp.y)
	var bateu := false
	# as colisões do mapa ficam sempre (setores.gd só tira detalhes e sombras): a bomba bate no telhado ou no chão
	# em qualquer lugar, perto ou longe da câmera (bots longe também levam)
	var q := PhysicsRayQueryParameters3D.create(Vector3(bp.x, 500.0, bp.y), Vector3(bp.x, -60.0, bp.y))
	q.collision_mask = 1
	var P = main.get("player")
	if P:
		q.exclude = [P.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h:
		at = h.position
		bateu = true
	# estrondo: perto o seco, longe o abafado (de longe só metade das bombas, para não somar som demais)
	if dc < 160.0 or (dc < 1100.0 and par):
		_boom(at, dc)
	if dc < PERTO_FX and bateu:
		_fx(at, dc)
	if bateu:
		_dano(at)

func _boom(at: Vector3, dc: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/sfx/armas/%s.ogg" % ("explosao" if dc < 160.0 else "explosao_longe"))
	a.unit_size = 45.0
	a.max_distance = 1500.0
	a.volume_db = 5.0
	a.pitch_scale = randf_range(0.86, 1.0)    # bomba: um pouco mais grave que a granada
	add_child(a)
	a.global_position = at
	a.play()
	a.finished.connect(a.queue_free)

## bomba de avião: clarão, bola de fogo, coluna de fumaça escura e, perto, anel de poeira correndo pelo chão
## e terra voando (menos partículas na qualidade baixa: são muitas bombas seguidas)
func _fx(at: Vector3, dc: float) -> void:
	var sc: Node = get_tree().current_scene
	var hq := DIST.luz_efeito()
	var up := Vector3.UP
	VFX._ps(sc, at + up * 1.0, 5, 0.2, 0.0, 0.6, Color(1.0, 0.95, 0.82, 1.0), Vector2(11.0, 15.0), 0.0)                              # clarão
	var fb := VFX._ps(sc, at + up * 1.2, 22 if hq else 14, 1.15, 5.0, 14.0, Color.WHITE, Vector2(4.5, 8.0), 3.5, 180.0, up, 0.5)  # bola de fogo
	fb.color_ramp = _rampa_fogo()
	VFX._ps(sc, at + up * 1.5, 12 if hq else 7, 1.4, 5.0, 11.0, Color(1.0, 0.75, 0.3, 0.85), Vector2(1.6, 3.2), 7.0, 35.0, up, 0.6)  # chamas subindo
	VFX._ps(sc, at + up * 2.0, 18 if hq else 11, 5.5, 4.0, 11.0, Color(0.17, 0.15, 0.13, 0.85), Vector2(6.0, 11.0), 1.4, 55.0, up, 0.4)  # coluna de fumaça
	if dc < 220.0:
		var po := Color(0.74, 0.62, 0.46, 0.7) if _des else Color(0.5, 0.45, 0.37, 0.7)
		var an := VFX._ps(sc, at + up * 0.5, 14 if hq else 9, 2.8, 10.0, 18.0, po, Vector2(4.0, 7.5), -0.6, 180.0, Vector3.RIGHT, 0.45)  # anel de poeira
		an.flatness = 1.0                    # só para os lados, rente ao chão
		VFX._ps(sc, at, 24 if hq else 14, 1.8, 9.0, 24.0, Color(0.2, 0.16, 0.12, 1.0), Vector2(0.18, 0.42), -9.8, 45.0)             # terra
	if hq and dc < 160.0:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.omni_range = 34.0
		l.light_energy = 14.0
		sc.add_child(l)
		l.global_position = at + Vector3(0, 2.0, 0)
		var tw := l.create_tween()
		tw.tween_property(l, "light_energy", 0.0, 0.5)
		tw.tween_callback(l.queue_free)

## cor da bola de fogo: começa quase branca, vira laranja, depois vermelho escuro e some (uma só para todas as bombas)
static var _g_fogo: Gradient
static func _rampa_fogo() -> Gradient:
	if _g_fogo == null:
		_g_fogo = Gradient.new()
		_g_fogo.offsets = PackedFloat32Array([0.0, 0.2, 0.55, 1.0])
		_g_fogo.colors = PackedColorArray([Color(1.0, 0.92, 0.62, 1.0), Color(1.0, 0.62, 0.18, 0.98), Color(0.85, 0.3, 0.08, 0.75), Color(0.25, 0.12, 0.06, 0.0)])
	return _g_fogo

func _dano(at: Vector3) -> void:
	var P = main.get("player")
	if P and not P.dead:
		var pp: Vector3 = P.global_position + Vector3(0, 1.0, 0)
		var d := pp.distance_to(at)
		if d < 70.0:
			P.shake(clampf(1.0 - d / 70.0, 0.0, 1.0) * 0.85)
		if d < R_BOMBA and P.air == DZPlayer.Air.NONE:
			var ex: Array[RID] = [P.get_rid()]
			if P.veh is CollisionObject3D:
				ex.append((P.veh as CollisionObject3D).get_rid())
			if _ve(at, pp, ex) and not _abrigado_eu(P, ex):
				_fere_eu(P, DANO * pow(1.0 - d / R_BOMBA, 1.2))
	var B = main.get("bots")
	if B and not B.puppet:
		B.cause = "bombardeio"
		var vazio: Array[RID] = []
		for b in B.list:
			if b.dead:
				continue
			var st := String(b.st)
			if st == "plane" or st == "fall" or st == "chute":
				continue
			var bp: Vector3 = (b.n as Node3D).global_position + Vector3(0, 1.0, 0)
			if absf(bp.x - at.x) > R_BOMBA or absf(bp.z - at.z) > R_BOMBA:
				continue
			var d2 := bp.distance_to(at)
			if d2 >= R_BOMBA:
				continue
			if not _ve(at, bp, vazio) or _teto(bp + Vector3(0, 0.7, 0), vazio):
				continue
			B.damage(b, DANO * pow(1.0 - d2 / R_BOMBA, 1.2), false, "bombardeio")
		B.cause = ""
	# portas, vidros, cactos e veículos perto (cada aparelho estoura as mesmas bombas: sai igual em todos)
	var dr = main.get("doors")
	if dr:
		dr.blast(at, 7.0, 300.0)
	var gl = main.get("glass")
	if gl:
		gl.blast(at, 9.0)
	get_tree().call_group("cactos", "blast", at, 6.0, false)
	get_tree().call_group("explosivo", "on_blast", at, 8.0)

## nada no caminho entre a explosão e o corpo (para 0,4 m antes, não bate no próprio corpo)
func _ve(at: Vector3, p: Vector3, ex: Array[RID]) -> bool:
	var from := at + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, p + (from - p).normalized() * 0.4)
	q.collision_mask = 1
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## teto em cima (casa, prédio, galpão, ponte): a bomba não pega
func _teto(p: Vector3, ex: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, 60.0, 0))
	q.collision_mask = 1
	q.exclude = ex
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _abrigado_eu(P, ex: Array[RID]) -> bool:
	var f := Engine.get_process_frames()
	if f != _abrigo_f:
		_abrigo_f = f
		_abrigo = _teto(P.global_position + Vector3(0, 1.7, 0), ex)
	return _abrigo

## o jogador daqui leva a bomba: o chat de abates mostra a bomba (killer "|bombardeio", sem nome).
## Caído: a bomba acaba com ele (o abate fica com quem derrubou, igual à zona)
func _fere_eu(P, dmg: float) -> void:
	if P.protegido or P.immortal:
		return
	if P.downed:
		P.down_hp -= dmg
		if P.hurt_cb.is_valid():
			P.hurt_cb.call(dmg)
		if P.down_hp <= 0.0:
			P.killer = "|bombardeio"
			P.die_down()
		return
	P.killer = "|bombardeio"
	P.hurt(dmg, false, true)

## para testes (tools): a próxima área começa daqui a s segundos (todas as horas andam junto)
func adiantar(s: float) -> void:
	var zn = main.get("zone") if main else null
	if zn == null or idx >= lista.size():
		return
	var dt: float = float(lista[idx].t) - (float(zn.t) + s)
	for i in range(idx, lista.size()):
		var z: Dictionary = lista[i]
		z.t = float(z.t) - dt
		for bb in (z.b as Array):
			bb[0] = float(bb[0]) - dt
