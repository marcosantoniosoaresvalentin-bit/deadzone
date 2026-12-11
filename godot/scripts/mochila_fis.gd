## Física da mochila nas costas (criada por mochila.gd). Depois da animação de cada quadro:
##  - as alças ficam presas ao tronco: o alto no ombro (osso Spine2) e o fundo na lombar, então a mochila acompanha
##    a curva das costas em vez de ficar empinada;
##  - o corpo da mochila é um pêndulo preso no alto das alças: fica para trás quando o corpo acelera, balança na corrida
##    e bate de volta nas costas (não entra no corpo; quica um pouco);
##  - as pontas soltas das fitas são correntes de partículas (gravidade, vento, inércia) que não entram na mochila nem no peito.
## Longe da câmera não simula (a mochila fica parada no lugar).
extends SkeletonModifier3D

const NEAR := 30.0           # metros até a câmera para simular
const STIFF := 7.0           # mola que traz a mochila de volta para as costas
const DAMP := 0.93           # amortecimento do balanço
const FOLLOW := 0.45         # quanto do movimento do corpo a mochila herda na hora (alças apertadas)
const BOUNCE := 0.35         # quique ao bater nas costas
const MAXD := 0.14           # quanto o fundo pode se afastar das costas (m)
const GAP := 0.03            # folga do encosto: os músculos das costas estufam na pose e entrariam na mochila

var lv := 1
var fit: Array = [0.0, -0.112, 1.0]
var model: Node3D
var corpo: MeshInstance3D
var alcas: MeshInstance3D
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
var tails: Array = []
var skin: Array = []         # 4 pontos da pele: [[osso, ponto no osso, peso], ...]
var corr := Transform3D.IDENTITY
var ok := false
static var _picks := {}
static var rigid := false      # testes: sem balanço      # pontos escolhidos por personagem e nível (a busca na malha é feita uma vez)        # {f, a, wd, w, len, n, zmax, p, pp, tl}
var p := Vector3.ZERO        # fundo da mochila (partícula)
var pp := Vector3.ZERO
var tl := Vector3.INF
var _t0 := 0
var _sleep := true

func setup(m: Node3D, sk: Skeleton3D, level: int, f: Array) -> void:
	model = m
	lv = level
	fit = f
	var cm: ArrayMesh = load("res://scripts/mochila.gd").mesh(lv, "_corpo")
	var am: ArrayMesh = load("res://scripts/mochila.gd").mesh(lv, "_alcas_m" if String(m.get_meta("ch", "m")) == "m" else "_alcas")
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
	for t: Dictionary in cm.get_meta("tails", []):
		_add_tail(t, 0)
	# por cima do colete (fit[3] = 1): sem as alças próprias nem as pontas delas
	var sobre_colete := fit.size() > 3 and int(fit[3]) == 1
	if not sobre_colete:
		for t: Dictionary in am.get_meta("tails", []):
			_add_tail(t, 1)
	corpo = _mi(cm)
	alcas = _mi(am)
	alcas.visible = not sobre_colete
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

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not ok or corpo == null:
		return
	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _t0) / 1000000.0, 0.0, 0.05) if _t0 > 0 else 0.016
	_t0 = now
	var F: Transform3D = sk.global_transform * _frame(sk, false) * corr
	var fb := F.basis
	var sc := fb.get_scale().x
	var back := fb.z.normalized()
	alcas.global_transform = F
	var piv: Vector3 = F * Vector3(0, pivot_y, 0)
	var br: Vector3 = F * Vector3(0, base_y, 0)
	var cam := sk.get_viewport().get_camera_3d() if sk.is_inside_tree() else null
	var far := cam != null and cam.global_position.distance_to(br) > NEAR
	var reset := _sleep or tl == Vector3.INF or br.distance_to(tl) > 2.0
	if far:
		_sleep = true
		corpo.global_transform = Transform3D(fb, F.origin + back * GAP * sc)
		fitas.visible = false
		return
	_sleep = false
	fitas.visible = true
	# ---- balanço do corpo (pêndulo preso no alto das alças) ----
	if reset:
		p = br
		pp = br
	else:
		var mv := (br - tl) * FOLLOW
		p += mv
		pp += mv
		var v := (p - pp) * DAMP
		pp = p
		p += v + Vector3(0, -9.8, 0) * dt * dt
		p = p.lerp(br, 1.0 - exp(-STIFF * dt))
		var L := (br - piv).length()
		p = piv + (p - piv).normalized() * L
		# não entra nas costas: quica de volta
		var d := (p - br).dot(back)
		if d < 0.0:
			p -= back * d
			var vel := p - pp
			var vn := vel.dot(back)
			if vn < 0.0:
				vel -= back * vn * (1.0 + BOUNCE)
				pp = p - vel
		var off := p - br
		if off.length() > MAXD * sc:
			p = br + off.limit_length(MAXD * sc)
	if rigid:
		p = br
	tl = br
	var q := Quaternion((br - piv).normalized(), (p - piv).normalized())
	var rb := Basis(q)
	var C := Transform3D(rb * fb, piv + rb * (F.origin - piv) + back * GAP * sc)
	corpo.global_transform = C
	# ---- pontas soltas das fitas ----
	var wind := _wind()
	var Ci := C.affine_inverse()
	var Fi := F.affine_inverse()
	im.clear_surfaces()
	if tails.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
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
				var v: Vector3 = (P[i] - PP[i]) * 0.94
				PP[i] = P[i]
				P[i] += v + acc * dt * dt
		P[0] = a
		t.tl = a
		for it in 2:
			for i in range(1, n + 1):
				P[i] = P[i - 1] + ((P[i] - P[i - 1]) as Vector3).normalized() * seg
				var lq: Vector3 = fri * P[i]
				if int(t.f) == 0:
					lq.z = maxf(lq.z, 0.004)           # não entra nas costas
					if lq.y > 0.0 and lq.y < box.y and absf(lq.x) < box.x and lq.z < box.z:
						var px := box.x - absf(lq.x)
						var pz := box.z - lq.z
						if px < pz:
							lq.x = signf(lq.x) * (box.x + 0.004)
						else:
							lq.z = box.z + 0.004
				elif t.has("zmax"):
					lq.z = minf(lq.z, float(t.zmax))    # fica na frente do peito
				P[i] = fr * lq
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
	im.surface_end()
