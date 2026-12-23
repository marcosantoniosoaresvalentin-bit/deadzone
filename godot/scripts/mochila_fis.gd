## Física da mochila nas costas (criada por mochila.gd). Depois da animação de cada quadro:
##  - as alças ficam presas ao tronco: o alto no ombro e o fundo na lombar (pontos da pele das costas), então a mochila
##    acompanha a curva das costas em vez de ficar empinada;
##  - o corpo da mochila fica pendurado no alto das alças e é empurrado pela "gravidade sentida": a gravidade menos a
##    aceleração do ponto onde as alças prendem, mais o giro do tronco. Três movimentos com mola e amortecimento:
##    o fundo sai das costas quando o corpo arranca ou inclina para trás e volta encostando sem quicar; balança um pouco
##    de lado nas curvas; sobe e desce nas alças na corrida, no pulo e na queda. Parado ou andando reto (velocidade
##    constante) ela fica quieta, encostada. Passos fixos de 1/120 s: o mesmo movimento a 30 e a 60 quadros por segundo;
##  - as regulagens de baixo das alças (do peito até o canto da mochila) esticam quando ela sai das costas;
##  - as pontas soltas das fitas são correntes de partículas (gravidade, vento, inércia) que não entram na mochila nem
##    no peito;
##  - os chaveiros (chav_fis.gd) ficam pendurados nos ganchos do corpo.
## Longe da câmera não simula: a mochila fica parada no lugar e os chaveiros pendurados retos (bem longe, escondidos).
extends SkeletonModifier3D

const ChavFis = preload("res://scripts/chav_fis.gd")
const DIST = preload("res://scripts/distancias.gd")

const NEAR := 30.0           # metros até a câmera para simular a mochila
const NEAR_CHAV := 25.0      # ... e os chaveiros
const FAR_CHAV := 45.0       # chaveiros escondidos daqui para longe
const GAP := 0.03            # folga do encosto: os músculos das costas estufam na pose e entrariam na mochila
const PASSO := 1.0 / 120.0   # passo fixo da simulação
const ACC_MAX := 28.0        # m/s²: aceleração do tronco considerada (trancos de animação e da rede são cortados)
const K_IN := 0.75           # quanto da gravidade sentida vira giro (o resto as alças seguram)
# fundo saindo das costas (giro no eixo x da mochila, em volta do alto das alças): frequência, amortecimento, limite
const W_P := TAU * 2.1
const Z_P := 0.62
const MAX_P := 0.3
# balanço de lado (giro no eixo que sai das costas)
const W_R := TAU * 2.4
const Z_R := 0.55
const G_R := 0.5
const MAX_R := 0.15
# sobe e desce nas alças
const W_S := TAU * 4.2
const Z_S := 0.42
const G_S := 0.8
const MAX_S := 0.018

var lv := 1
var fit: Array = [0.0, -0.112, 1.0]
var model: Node3D
var corpo: MeshInstance3D
var alcas: MeshInstance3D
var baixo_mi: MeshInstance3D   # regulagens de baixo paradas (de longe); de perto são desenhadas esticando
var fitas: MeshInstance3D
var im: ImmediateMesh
var mat: StandardMaterial3D
var bA := -1                 # osso do alto (ombros)
var bB := -1                 # osso do fundo (lombar)
var locA := Vector3.ZERO
var locB := Vector3.ZERO
var locBack := Vector3.BACK
var pivot_y := 0.38
var base_y := 0.06
var box := Vector3(0.15, 0.45, 0.17)
var tails: Array = []        # {f, a, wd, w, len, n, zmax, p, pp, tl}
var baixo: Array = []        # regulagens de baixo das alças: {pts, w, t} (malha das alças)
var ganchos: Array = []      # chaveiros: {p, o, n, t} (malha do corpo)
var chav = null              # chav_fis.gd
var esc_chav := 1.0
var skin: Array = []         # 4 pontos da pele: [[osso, ponto no osso, peso], ...]
var corr := Transform3D.IDENTITY
var ok := false
static var _picks := {}      # pontos escolhidos por personagem e nível (a busca na malha é feita uma vez)
static var rigid := false    # testes: sem balanço
var _fr0 := -1
var _sleep := true
# estado do balanço: fundo para fora (rad), lado (rad), descida nas alças (m) e as velocidades
var _a := 0.0
var _va := 0.0
var _b := 0.0
var _vb := 0.0
var _s := 0.0
var _vs := 0.0
# o que o tronco está fazendo (filtrado): velocidade e aceleração do ponto das alças, giro e aceleração do giro
var _piv0 := Vector3.ZERO
var _R0 := Basis.IDENTITY
var _vf := Vector3.ZERO
var _af := Vector3.ZERO
var _wf := Vector3.ZERO
var _alf := Vector3.ZERO
var _warm := 0
var tau_f := 0.05            # filtro (s): mais longo nos outros jogadores (posição vinda da rede, aos trancos)
var _r0 := Vector3.ZERO      # centro de massa em relação ao alto das alças (malha)
var _ip := 0.05              # inércias por kg em volta do alto das alças (fundo para fora / lado)
var _ir := 0.05
var _chav_ver := true
var _Fl := Transform3D.IDENTITY   # moldura das costas * corr no espaço do esqueleto (último cálculo inteiro)
var _Fl_ok := false
var _part := -1                   # 1 = na partida (lá a Baixa não tem sombra nenhuma), 0 = saguão/vitrines (luz com sombra)

func setup(m: Node3D, sk: Skeleton3D, level: int, f: Array) -> void:
	model = m
	lv = level
	fit = f
	var M = load("res://scripts/mochila.gd")
	var masc := String(m.get_meta("ch", "m")) == "m"
	var cm: ArrayMesh = M.mesh(lv, "_corpo")
	var am: ArrayMesh = M.mesh(lv, "_alcas_m" if masc else "_alcas")
	pivot_y = float(cm.get_meta("pivot", 0.38))
	base_y = float(cm.get_meta("base", 0.06))
	box = cm.get_meta("box", box)
	var y0 := float(cm.get_meta("y0", 1.02)) + float(fit[0])
	var s := float(fit[2])
	# mochila -> personagem (metros, de frente para +z): virada para trás, encosto em z = fit[1]
	var pc := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * s), Vector3(0, y0, float(fit[1])))
	var ca: Vector3 = pc * Vector3(0, pivot_y, 0)
	var cb: Vector3 = pc * Vector3(0, base_y, 0)
	# personagem -> esqueleto (o nó do personagem vem escalado: o modelo é em centímetros)
	var k := 1.0 / maxf(m.transform.basis.get_scale().x, 1e-6)
	var sx := Transform3D.IDENTITY
	var n: Node = sk
	while n != null and n != m:
		if n is Node3D:
			sx = (n as Node3D).transform * sx
		n = n.get_parent()
	var sxi := sx.affine_inverse()
	var to_sk := sxi * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)
	var key := "%s%d" % [String(m.get_meta("ch", "m")), lv]
	if _picks.has(key):
		skin = _picks[key]
	else:
		# pontos da pele das costas: alto das omoplatas e lombar, dos dois lados (um pouco por trás da pele)
		var body: MeshInstance3D = null
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			if mi.name == "RB_Body" and (mi as MeshInstance3D).skin != null:
				body = mi
		if body:
			var tg := []
			for c in [Vector3(0.07, ca.y, -0.2), Vector3(-0.07, ca.y, -0.2), Vector3(0.065, cb.y, -0.2), Vector3(-0.065, cb.y, -0.2)]:
				tg.append(to_sk * c)
			skin = _pick(body, sk, tg)
		_picks[key] = skin
	if skin.is_empty():
		# sem malha do corpo: presa nos ossos da coluna (alto no Spine2, fundo no osso logo abaixo)
		bA = sk.find_bone("Spine2")
		var best := -INF
		var low := INF
		var lowb := -1
		for nm in ["Hips", "Spine", "Spine1"]:
			var bi := sk.find_bone(nm)
			if bi < 0:
				continue
			var cy: float = (sx * sk.get_bone_global_rest(bi).origin).y / k
			if cy <= cb.y + 0.03 and cy > best:
				best = cy
				bB = bi
			if cy < low:
				low = cy
				lowb = bi
		if bB < 0:
			bB = lowb
		if bA < 0 or bB < 0:
			return
		var ra := sk.get_bone_global_rest(bA)
		locA = ra.affine_inverse() * (to_sk * ca)
		locB = sk.get_bone_global_rest(bB).affine_inverse() * (to_sk * cb)
		locBack = (ra.basis.inverse() * (to_sk.basis * Vector3(0, 0, -1))).normalized()
	ok = true
	# correção fixa: da moldura das costas (em repouso) até onde a mochila deve ficar
	corr = _frame(sk, true).affine_inverse() * (to_sk * pc)
	# balanço: centro de massa um pouco abaixo do meio e no meio da profundidade; inércia de uma caixa em volta do alto
	_r0 = Vector3(0.0, box.y * 0.45 - pivot_y, box.z * 0.5)
	_ip = (box.y * box.y + box.z * box.z) / 12.0 + _r0.length_squared()
	_ir = (4.0 * box.x * box.x + box.y * box.y) / 12.0 + _r0.y * _r0.y
	tau_f = 0.09 if bool(m.get_meta("rede", false)) else 0.05
	ganchos = cm.get_meta("ganchos", [])
	esc_chav = [0.85, 1.0, 1.05][clampi(lv, 1, 3) - 1]
	for t: Dictionary in cm.get_meta("tails", []):
		_add_tail(t, 0)
	# por cima do colete (fit[3] = 1): sem as alças próprias nem as pontas e regulagens delas
	var sobre_colete := fit.size() > 3 and int(fit[3]) == 1
	if not sobre_colete:
		for t: Dictionary in am.get_meta("tails", []):
			_add_tail(t, 1)
		baixo = am.get_meta("baixo", [])
	corpo = _mi(cm)
	alcas = _mi(am)
	alcas.visible = not sobre_colete
	var bm: ArrayMesh = M.mesh(lv, "_baixo_m" if masc else "_baixo")
	if bm and not sobre_colete:
		baixo_mi = _mi(bm)
	for i in cm.get_surface_count():
		if cm.surface_get_name(i) == "fita":
			mat = (cm.surface_get_material(i) as StandardMaterial3D).duplicate()
	if mat == null:
		mat = StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	im = ImmediateMesh.new()
	fitas = MeshInstance3D.new()
	fitas.top_level = true
	fitas.mesh = im
	add_child(fitas)

## tela de carregamento: o material das fitas desenhadas a cada quadro é o 'fita' da mochila SEM cull (outro shader
## que o da mochila do loot); a primeira mochila da partida compilava esse programa no meio do jogo
static func aquecer_mats() -> Array:
	var cm: ArrayMesh = load("res://scripts/mochila.gd").mesh(2, "_corpo")
	if cm == null:
		return []
	for i in cm.get_surface_count():
		if cm.surface_get_name(i) == "fita":
			var m0 := cm.surface_get_material(i) as StandardMaterial3D
			if m0 == null:
				return []
			var m := m0.duplicate() as StandardMaterial3D
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			return [m]
	return []

## pendura os chaveiros (6 lugares, chaveiros.gd LUGARES; "" = vazio)
func set_chav(ids: Array) -> void:
	if chav == null:
		chav = ChavFis.new()
	chav.montar(self, ganchos, ids, esc_chav)
	_chav_ver = true

func _add_tail(t: Dictionary, frame: int) -> void:
	var n := int(t.get("n", 4))
	var e := t.duplicate()
	e["f"] = frame
	e["p"] = []
	e["pp"] = []
	for i in n + 1:
		e.p.append(Vector3.ZERO)
		e.pp.append(Vector3.ZERO)
	e["tl"] = Vector3.INF
	tails.append(e)

func _mi(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.top_level = true
	add_child(mi)
	return mi

## escolhe, para cada alvo (espaço do esqueleto), o vértice do corpo mais perto e guarda como ele se move com os ossos
static func _pick(body: MeshInstance3D, sk: Skeleton3D, targets: Array) -> Array:
	var sn: Skin = body.skin
	var arr := body.mesh.surface_get_arrays(0)
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var Bn = arr[Mesh.ARRAY_BONES]
	var Wt = arr[Mesh.ARRAY_WEIGHTS]
	if Bn == null or Wt == null or V.is_empty():
		return []
	var per := int(Bn.size() / V.size())
	var bone_of := []
	var bind := []
	for i in sn.get_bind_count():
		var bi := sn.get_bind_bone(i)
		if bi < 0:
			bi = sk.find_bone(String(sn.get_bind_name(i)))
		bone_of.append(bi)
		bind.append(sn.get_bind_pose(i))
	# em repouso todos os ossos levam a malha para o mesmo lugar: uma transformação só serve para achar os vértices
	var m0: Transform3D = sk.get_bone_global_rest(bone_of[0]) * bind[0]
	var best := []
	for t in targets:
		best.append([-1, INF])
	for vi in V.size():
		var q: Vector3 = m0 * V[vi]
		for j in targets.size():
			var d: float = q.distance_squared_to(targets[j])
			if d < best[j][1]:
				best[j] = [vi, d]
	var out := []
	for j in targets.size():
		var vi: int = best[j][0]
		var inf := []
		for w in per:
			var wt: float = Wt[vi * per + w]
			var bidx: int = Bn[vi * per + w]
			if wt > 0.001 and bidx < bone_of.size() and bone_of[bidx] >= 0:
				inf.append([bone_of[bidx], (bind[bidx] as Transform3D) * V[vi], wt])
		out.append(inf)
	return out

## ponto da pele (espaço do esqueleto) na pose atual ou em repouso
static func _skin_pt(sk: Skeleton3D, inf: Array, rest: bool) -> Vector3:
	var p := Vector3.ZERO
	var tw := 0.0
	for e in inf:
		var g: Transform3D = sk.get_bone_global_rest(e[0]) if rest else sk.get_bone_global_pose(e[0])
		p += (g * (e[1] as Vector3)) * float(e[2])
		tw += float(e[2])
	return p / maxf(tw, 1e-6)

## moldura das costas (espaço do esqueleto): origem na lombar, y para o alto das costas, z para fora das costas
func _frame(sk: Skeleton3D, rest: bool) -> Transform3D:
	if not skin.is_empty():
		var al := _skin_pt(sk, skin[0], rest)
		var ar := _skin_pt(sk, skin[1], rest)
		var bl := _skin_pt(sk, skin[2], rest)
		var br := _skin_pt(sk, skin[3], rest)
		var a := (al + ar) * 0.5
		var b := (bl + br) * 0.5
		var up := (a - b).normalized()
		var x := (ar - al) + (br - bl)
		x = (x - up * x.dot(up)).normalized()
		return Transform3D(Basis(x, up, x.cross(up)), b)
	var ga := sk.get_bone_global_rest(bA) if rest else sk.get_bone_global_pose(bA)
	var gb := sk.get_bone_global_rest(bB) if rest else sk.get_bone_global_pose(bB)
	var pa: Vector3 = ga * locA
	var pb: Vector3 = gb * locB
	var up2 := (pa - pb).normalized()
	var bk := (ga.basis * locBack).normalized()
	bk = (bk - up2 * bk.dot(up2)).normalized()
	return Transform3D(Basis(up2.cross(bk), up2, bk), pb)

static func _wind() -> Vector3:
	var t := Time.get_ticks_msec() / 1000.0
	var d := Vector3(sin(t * 0.13), 0.0, cos(t * 0.11)).normalized()
	var g := 0.55 + 0.45 * sin(t * 0.9) + 0.25 * sin(t * 2.3 + 1.0) + 0.15 * sin(t * 5.1)
	return d * maxf(g, 0.0) * 2.2

## esfera (c, r) toda fora da câmera (os planos de get_frustum têm a normal para fora, como em is_position_in_frustum)
static func _fora_da_vista(cam: Camera3D, c: Vector3, r: float) -> bool:
	for pl: Plane in cam.get_frustum():
		if pl.distance_to(c) > r:
			return true
	return false

## daqui para longe a mochila não faz sombra que apareça (com sombra: até o "sempre", onde bots e jogadores da rede
## fora da tela ainda animam o corpo para a sombra dele)
static func _sem_sombra() -> float:
	var s := DIST.por_q(DIST.SOMBRA)
	return NEAR if s <= 0.0 else maxf(maxf(NEAR, s + 10.0), DIST.por_q(DIST.JOGADOR_SEMPRE))

## na partida e na qualidade sem sombra (Baixa): o que está fora da câmera não aparece de jeito nenhum
func _sem_sombra_aqui(sk: Skeleton3D) -> bool:
	if _part < 0:
		var cs := sk.get_tree().current_scene if sk.is_inside_tree() else null
		if cs == null:
			return false
		_part = 1 if cs.scene_file_path == "res://scenes/Match.tscn" else 0
	return _part == 1 and DIST.por_q(DIST.SOMBRA) <= 0.0

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not ok or corpo == null:
		return
	# tempo do quadro: o do jogo (igual ao que move o personagem); se o esqueleto for atualizado de novo no mesmo
	# quadro, não simula outra vez
	var fr := Engine.get_process_frames()
	var dt := clampf(get_process_delta_time(), 0.0, 0.05) if fr != _fr0 else 0.0
	_fr0 = fr
	var cam := sk.get_viewport().get_camera_3d() if sk.is_inside_tree() else null
	# já parada (longe), além de onde faria sombra e com a mochila inteira fora da câmera: só acompanha o corpo com a
	# última moldura, sem ler os ossos. Entrou na câmera ou chegou perto: a conta inteira roda neste mesmo quadro
	if _sleep and _Fl_ok and cam != null:
		var c0 := sk.global_transform.origin + Vector3.UP
		if cam.global_position.distance_to(c0) > _sem_sombra() + 2.5 and _fora_da_vista(cam, c0, 2.5):
			var F0 := sk.global_transform * _Fl
			alcas.global_transform = F0
			if baixo_mi:
				baixo_mi.global_transform = F0
			var C1 := F0 * Transform3D(Basis.IDENTITY, Vector3(0, 0, GAP))
			corpo.global_transform = C1
			_chaveiros(C1, dt, INF, false)   # além dos chaveiros visíveis: só esconde, se ainda não estiverem escondidos
			return
	var Fs := _frame(sk, false)
	_Fl = Fs * corr
	_Fl_ok = true
	var F: Transform3D = sk.global_transform * Fs * corr
	var sc := F.basis.get_scale().x
	alcas.global_transform = F
	if baixo_mi:
		baixo_mi.global_transform = F
	var piv: Vector3 = F * Vector3(0, pivot_y, 0)
	var dcam := cam.global_position.distance_to(piv) if cam else 0.0
	var reset := _sleep or piv.distance_to(_piv0) > 1.5
	if dcam > NEAR:
		_sleep = true
		var C0 := F * Transform3D(Basis.IDENTITY, Vector3(0, 0, GAP))
		corpo.global_transform = C0
		fitas.visible = false
		if baixo_mi:
			baixo_mi.visible = alcas.visible
		_chaveiros(C0, dt, dcam, false)
		_piv0 = piv
		return
	_sleep = false
	# as fitas (malha refeita a cada quadro) só são montadas quando podem aparecer: corpo escondido (luneta de 2x para
	# cima, jogador no avião ou morto) ou, na Baixa (sem sombra), a mochila inteira fora da câmera: a física continua
	# igual e a malha volta a ser montada no mesmo quadro em que pode ser vista
	var desenha := sk.is_visible_in_tree() and not (cam != null and _sem_sombra_aqui(sk) and _fora_da_vista(cam, piv, 1.5))
	fitas.visible = desenha
	if baixo_mi:
		baixo_mi.visible = false
	var R := F.basis.orthonormalized()
	if reset:
		_a = 0.0
		_va = 0.0
		_b = 0.0
		_vb = 0.0
		_s = 0.0
		_vs = 0.0
		_warm = 0
	_sentir(piv, R, dt)
	if rigid:
		_a = 0.0
		_b = 0.0
		_s = 0.0
	else:
		_balanco(R, dt)
	var rot := Basis(Vector3.RIGHT, -_a) * Basis(Vector3.BACK, _b)
	var P := Vector3(0, pivot_y, 0)
	var C := F * Transform3D(rot, P - rot * P + Vector3(0, _s, GAP))
	corpo.global_transform = C
	_chaveiros(C, dt, dcam, dcam < NEAR_CHAV and not rigid)
	if not desenha:
		_pontas(F, C, sc, dt, reset, Time.get_ticks_usec(), false)
		return
	# ---- fitas: regulagens de baixo e pontas soltas ----
	im.clear_surfaces()
	if tails.is_empty() and (baixo.is_empty() or not alcas.visible):
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	if alcas.visible:
		_regulagens(F, C, sc)
	_pontas(F, C, sc, dt, reset, Time.get_ticks_usec())
	im.surface_end()

## o que o tronco está fazendo, pelo ponto onde as alças prendem e pela moldura das costas (filtrado)
func _sentir(piv: Vector3, R: Basis, dt: float) -> void:
	if _warm == 0 or dt < 0.0005:
		if _warm == 0:
			_vf = Vector3.ZERO
			_af = Vector3.ZERO
			_wf = Vector3.ZERO
			_alf = Vector3.ZERO
			_warm = 1
		_piv0 = piv
		_R0 = R
		return
	var v := (piv - _piv0) / dt
	var q := (_R0.transposed() * R).get_rotation_quaternion()
	if q.w < 0.0:
		q = -q
	var ang := q.get_angle()
	var w := q.get_axis() * (ang / dt) if ang > 1e-5 else Vector3.ZERO
	if _warm == 1:
		_vf = v
		_wf = w
	else:
		var k := 1.0 - exp(-dt / tau_f)
		var nv := _vf.lerp(v, k)
		var nw := _wf.lerp(w, k)
		_af = _af.lerp(((nv - _vf) / dt).limit_length(ACC_MAX * 2.0), k).limit_length(ACC_MAX)
		_alf = _alf.lerp(((nw - _wf) / dt).limit_length(120.0), k).limit_length(40.0)
		_vf = nv
		_wf = nw
	_warm += 1
	_piv0 = piv
	_R0 = R

## balanço do corpo em passos fixos: a gravidade sentida (na mochila) gira o centro de massa em volta do alto das alças
func _balanco(R: Basis, dt: float) -> void:
	if dt <= 0.0:
		return
	var ge := R.transposed() * (Vector3(0, -9.8, 0) - _af)
	var n := clampi(ceili(dt / PASSO), 1, 8)
	var h := dt / n
	for i in n:
		var rot := Basis(Vector3.RIGHT, -_a) * Basis(Vector3.BACK, _b)
		var tq := (rot * _r0).cross(ge)
		# fundo para fora das costas: não entra nas costas (encosta e para, sem quicar)
		_va += (K_IN * (-tq.x / _ip + _alf.x) - W_P * W_P * _a - 2.0 * Z_P * W_P * _va) * h
		_a += _va * h
		if _a < 0.0:
			_a = 0.0
			_va = maxf(_va, 0.0)
		elif _a > MAX_P:
			_a = MAX_P
			_va = minf(_va, 0.0)
		# de lado
		_vb += (G_R * (tq.z / _ir - _alf.z) - W_R * W_R * _b - 2.0 * Z_R * W_R * _vb) * h
		_b += _vb * h
		if absf(_b) > MAX_R:
			_b = clampf(_b, -MAX_R, MAX_R)
			_vb = 0.0
		# sobe e desce nas alças: o peso a mais (ou a menos) estica as alças
		_vs += (G_S * (ge.y + 9.8) - W_S * W_S * _s - 2.0 * Z_S * W_S * _vs) * h
		_s += _vs * h
		if absf(_s) > MAX_S:
			_s = clampf(_s, -MAX_S, MAX_S)
			_vs = 0.0

func _chaveiros(C: Transform3D, dt: float, dcam: float, simular: bool) -> void:
	if chav == null or chav.itens.is_empty():
		return
	var ver := dcam < FAR_CHAV
	if ver != _chav_ver:
		_chav_ver = ver
		chav.mostrar(ver)
	if ver:
		chav.passo(C, dt, simular)

## regulagens de baixo das alças: do peito (preso nas alças) até o canto da mochila (preso no corpo, que balança)
func _regulagens(F: Transform3D, C: Transform3D, sc: float) -> void:
	var Fi := F.affine_inverse()
	for b: Dictionary in baixo:
		var L: Array = b.pts
		var n := L.size()
		var pw := []
		for i in n:
			var q: Vector3 = L[i]
			if i == n - 1:
				pw.append(C * q)
			elif i == n - 2:
				pw.append((F * q).lerp(C * q, 0.5))
			else:
				pw.append(F * q)
		var path := _spline(pw, 3)
		var w := float(b.w) * sc * 0.5
		var np := path.size()
		var pa := Vector3.ZERO
		var pb := Vector3.ZERO
		for i in np:
			var p: Vector3 = path[i]
			var T: Vector3 = ((path[mini(i + 1, np - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
			var N: Vector3 = p - F * Vector3(0, (Fi * p).y, -0.12)
			N = (N - T * N.dot(T)).normalized()
			var B := T.cross(N).normalized() * w
			var qa := p - B
			var qb := p + B
			if i > 0:
				im.surface_set_normal(N)
				im.surface_add_vertex(pa)
				im.surface_add_vertex(qa)
				im.surface_add_vertex(qb)
				im.surface_add_vertex(pa)
				im.surface_add_vertex(qb)
				im.surface_add_vertex(pb)
			pa = qa
			pb = qb

static func _spline(pts: Array, sub: int) -> Array:
	if pts.size() < 3 or sub <= 1:
		return pts
	var out := []
	for i in pts.size() - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for s in sub:
			var t := float(s) / sub
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[-1])
	return out

## pontas soltas das fitas: correntes de partículas que não entram na mochila nem no peito
func _pontas(F: Transform3D, C: Transform3D, sc: float, dt: float, reset: bool, now: int, desenha := true) -> void:
	var wind := _wind()
	var Ci := C.affine_inverse()
	var Fi := F.affine_inverse()
	var amort := pow(0.94, dt * 60.0)
	for t: Dictionary in tails:
		var fr: Transform3D = C if int(t.f) == 0 else F
		var fri: Transform3D = Ci if int(t.f) == 0 else Fi
		var P: Array = t.p
		var PP: Array = t.pp
		var n := P.size() - 1
		var seg := float(t.len) * sc / n
		var a: Vector3 = fr * (t.a as Vector3)
		if reset or t.tl == Vector3.INF:
			for i in n + 1:
				P[i] = a + Vector3(0, -seg * i, 0)
				PP[i] = P[i]
		else:
			var mv: Vector3 = (a - t.tl) * 0.6
			var ph := float(t.a.x * 37.0)
			var acc := Vector3(0, -9.8, 0) + wind * (1.3 + 0.5 * sin(now / 1000000.0 * 4.1 + ph))
			for i in range(1, n + 1):
				P[i] += mv
				PP[i] += mv
				var v: Vector3 = (P[i] - PP[i]) * amort
				PP[i] = P[i]
				P[i] += v + acc * dt * dt
		P[0] = a
		t.tl = a
		var costas := int(t.f) == 0
		var tem_z := t.has("zmax")
		var zmax := float(t.zmax) if tem_z else 0.0
		for it in 2:
			for i in range(1, n + 1):
				P[i] = P[i - 1] + ((P[i] - P[i - 1]) as Vector3).normalized() * seg
				var lq: Vector3 = fri * P[i]
				if costas:
					lq.z = maxf(lq.z, 0.004)           # não entra nas costas
					if lq.y > 0.0 and lq.y < box.y and absf(lq.x) < box.x and lq.z < box.z:
						var px := box.x - absf(lq.x)
						var pz := box.z - lq.z
						if px < pz:
							lq.x = signf(lq.x) * (box.x + 0.004)
						else:
							lq.z = box.z + 0.004
				elif tem_z:
					lq.z = minf(lq.z, zmax)    # fica na frente do peito
				P[i] = fr * lq
		if not desenha:
			continue
		# desenha a fita (dos dois lados)
		var wv: Vector3 = (fr.basis * (t.wd as Vector3)).normalized() * float(t.w) * sc * 0.5
		for i in n:
			var p0: Vector3 = P[i]
			var p1: Vector3 = P[i + 1]
			var nr := (p1 - p0).cross(wv).normalized()
			var w1 := wv * (1.0 - 0.15 * (i + 1) / n)
			var w0 := wv * (1.0 - 0.15 * i / n)
			im.surface_set_normal(nr)
			im.surface_add_vertex(p0 - w0)
			im.surface_add_vertex(p1 - w1)
			im.surface_add_vertex(p1 + w1)
			im.surface_add_vertex(p0 - w0)
			im.surface_add_vertex(p1 + w1)
			im.surface_add_vertex(p0 + w0)
