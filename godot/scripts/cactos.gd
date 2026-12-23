## CACTOS QUE QUEBRAM (Deserto Rubro): tiro (o seu e o dos bots), granada e veículo andando quebram os cactos do mapa;
## a pé eles seguram (colisão do tronco, como era a caixa assada antes). O cacto some e vira muitos pedacinhos (casca
## com estrias e miolo verde claro) que voam para o lado da batida, quicam, deitam no chão e somem depois de uns
## segundos; sobe poeira com lascas verdes e toca um estalo abafado.
##  - res://map_deserto/cactos.res (tools/build_deserto.gd): posição, giro, escala e tipo de cada cacto, o MultiMesh do
##    bloco que desenha cada um (e a posição nele) e, por tipo: as cápsulas do tiro (de onde saem os pedacinhos) e a
##    caixa do tronco.
##  - Pedacinhos: todos num MultiMesh só (1 chamada de desenho), sem corpo de física: uma conta simples aqui (gravidade,
##    quique, deita no chão medido por raio). Até MAX_PEDACINHOS no mundo; passou, o mais velho é reaproveitado.
##  - Desenho: continua no MultiMesh do bloco. O quebrado fica com escala zero numa CÓPIA do MultiMesh (o recurso do
##    bloco fica guardado entre partidas e não pode mudar).
##  - Colisão: um StaticBody3D só (camada 1, meta "cacto"), uma caixa por cacto alto (a bola não tem, como antes).
##    A bala passa por ele (gun.gd _excl) e o cacto é testado nas células de 16 m que o raio atravessa (como o vidro).
##  - Veículo (buggy e moto): acima de V_MIN, o cacto quebra um pouco antes de o carro encostar (o carro não para;
##    só uma freadinha). Devagar, acelerando contra ele por EMPURRA_S, também quebra.
##  - Planador e helicóptero (AEREO): o corpo deles é testado 1,5 passo da física à frente (test_move) e o cacto que
##    ia bater quebra antes; o que escapar e encostar quebra na batida (bateu(), glider.gd/heli.gd) sem tirar vida
##    nem segurar o veículo.
##  - Online: quem quebrou avisa ("cq", em lotes de ENVIO_S) e os outros aparelhos quebram o mesmo (efeito só perto);
##    quem volta para a partida recebe os já quebrados (match_net.gd, volta: "cq" = 1 bit por cacto).
extends Node3D

const PERFIL = preload("res://scripts/mapa_perfil.gd")
const CELL := 16.0
const MAX_PEDACINHOS := 240    # pedacinhos no mundo ao mesmo tempo (passou: o mais velho é reaproveitado)
const GRAV := 11.0             # gravidade dos pedacinhos (um tico mais forte que a real: caem com peso)
const MAX_FX_QUADRO := 3       # quebras com pedaços e poeira por quadro (as outras quebram sem efeito)
const FX_DIST := 110.0         # efeito só até essa distância da câmera
const SOM_DIST := 75.0
const V_MIN := 2.2             # m/s (~8 km/h): veículo mais rápido que isso quebra o cacto ao passar
const EMPURRA_S := 0.6         # mais devagar, acelerando encostado nele por esse tempo: quebra também
const ENVIO_S := 0.1           # avisos juntados antes de ir para a rede
const LOTE_MAX := 48
const RX_JANELA := 10000       # aviso de fora: no máximo RX_MAX quebras por remetente nessa janela (ms)
const RX_MAX := 300
const VEIC := {"buggy": Vector2(0.95, 1.9), "moto": Vector2(0.4, 1.05)}   # meia largura e meio comprimento (lataria e rodas)
const AEREO := {"glider": true, "heli": true}   # CharacterBody3D: o cacto não segura nem machuca (quebra)

var n := 0
var P := PackedFloat32Array()  # x, y, z (base), giro, escala
var K := PackedByteArray()     # tipo
var MI := PackedInt32Array()   # MultiMesh do bloco (índice em _mmi)
var IX := PackedInt32Array()   # posição nele
var broken := PackedByteArray()
var broken_n := 0
var rid := RID()               # corpo da colisão (a bala passa: gun.gd _excl)
var main
var body: StaticBody3D
var grid := {}                 # Vector2i -> PackedInt32Array (cactos que tocam a célula)
var tipos: Array = []
var _cap: Array = []           # por tipo: cápsulas [ax, ay, az, bx, by, bz, r] (base, sem giro nem escala)
var _alt := PackedFloat32Array()   # por tipo: altura
var _bnd := PackedFloat32Array()   # por tipo: raio até a ponta dos braços
var _rad := PackedFloat32Array()   # por tipo: raio do tronco (bola: o maior)
var _own := PackedInt32Array()     # cacto -> dono da forma no corpo (-1 = sem colisão)
var _dono_i := {}                  # dono da forma no corpo -> cacto (o que o planador/helicóptero bateu)
var _kc: KinematicCollision3D      # teste do planador/helicóptero (_aereo)
var _mmi: Array = []           # MultiMeshInstance3D do bloco (null: não achou)
var _mm_buf: Array = []        # cópia do buffer (null até a primeira quebra naquele MultiMesh)
var _mm_ids: Array = []        # cactos de cada MultiMesh
var pedacinhos := 0            # pedacinhos ativos (no ar, deitando, parados ou sumindo)
var _pm: MultiMesh             # todos os pedacinhos (MAX_PEDACINHOS instâncias, cor por instância)
var _pmi: MultiMeshInstance3D
var _pbuf := PackedFloat32Array()   # 16 por pedacinho: transformação (12) e cor (4)
var _pp := PackedVector3Array()     # posição
var _pv := PackedVector3Array()     # velocidade
var _pw := PackedVector3Array()     # giro (rad/s)
var _pq: Array[Quaternion] = []     # rotação
var _pq1: Array[Quaternion] = []    # rotação deitado (para onde vai ao parar)
var _pf: Array[Basis] = []          # forma: escala de cada eixo e entortada
var _pe := PackedByteArray()        # estado: 0 livre, 1 no ar, 2 deitando, 3 parado, 4 sumindo
var _pt := PackedFloat32Array()     # tempo no estado
var _pr := PackedFloat32Array()     # quanto fica parado no chão
var _pg := PackedFloat32Array()     # altura do chão embaixo
var _pgx := PackedVector2Array()    # onde esse chão foi medido (x, z)
var _pk := PackedByteArray()        # quiques
var _prox := 0                      # próxima vaga (anel: a mais velha)
var _fx_quadro := -1
var _rq: PhysicsRayQueryParameters3D
var _fx_q := 0
var _out: Array = []
var _out_t := 0.0
var _push := {}                # veículo -> segundos acelerando encostado
var _rx := {}                  # remetente -> [início da janela (ms), quebras]
var _dust: Array = []
var _chips: Array = []
var _fx_i := 0
var _snd: Array = []
var _snd_i := 0
var setup_ms := 0
static var _sons: Array = []

func _ready() -> void:
	add_to_group("cactos")
	set_process(false)             # só roda com pedacinho ativo ou aviso esperando para ir à rede

func setup(m) -> void:
	var t0 := Time.get_ticks_msec()
	main = m
	var path: String = PERFIL.pasta() + "cactos.res"
	if not ResourceLoader.exists(path):
		return
	var res: Resource = load(path)
	if res == null:
		return
	P = res.get_meta("p", PackedFloat32Array())
	K = res.get_meta("k", PackedByteArray())
	MI = res.get_meta("mi", PackedInt32Array())
	IX = res.get_meta("ix", PackedInt32Array())
	var nm: PackedStringArray = res.get_meta("nm", PackedStringArray())
	var tp = res.get_meta("tipos", [])
	tipos = tp if tp is Array else []
	n = mini(mini(K.size(), P.size() / 5), mini(MI.size(), IX.size()))
	for t in tipos:
		var d: Dictionary = t if t is Dictionary else {}
		_cap.append(d.get("cap", PackedFloat32Array()))
		_alt.append(float(d.get("h", 1.0)))
		_bnd.append(float(d.get("b", 0.6)))
		_rad.append(float(d.get("r", 0.3)))
	broken.resize(n)
	_own.resize(n)
	# os MultiMesh dos blocos (o mapa já está montado: main.world)
	var w = m.get("world")
	for s in nm:
		var mmi: MultiMeshInstance3D = null
		if w is Node:
			mmi = (w as Node).get_node_or_null(NodePath(s)) as MultiMeshInstance3D
		_mmi.append(mmi)
		_mm_buf.append(null)
		_mm_ids.append([])
	body = StaticBody3D.new()
	body.name = "cactos_col"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("cacto", true)
	add_child(body)
	rid = body.get_rid()
	var formas := {}
	for i in n:
		_own[i] = -1
		var k := int(K[i])
		if k >= tipos.size():
			broken[i] = 1          # tipo desconhecido (arquivo de outra versão): fica fora
			continue
		var b := i * 5
		var base := Vector3(P[b], P[b + 1], P[b + 2])
		var e := P[b + 4]
		# células que o cacto toca (com os braços)
		var r := _bnd[k] * e
		for gx in range(floori((base.x - r) / CELL), floori((base.x + r) / CELL) + 1):
			for gz in range(floori((base.z - r) / CELL), floori((base.z + r) / CELL) + 1):
				var ck := Vector2i(gx, gz)
				if not grid.has(ck):
					grid[ck] = PackedInt32Array()
				var lst: PackedInt32Array = grid[ck]
				lst.append(i)
				grid[ck] = lst
		var j := MI[i]
		if j >= 0 and j < _mm_ids.size():
			(_mm_ids[j] as Array).append(i)
		# colisão do tronco (caixa, girada com o cacto); a escala vai em degraus de 5% (poucas formas)
		var col: Vector3 = (tipos[k] as Dictionary).get("col", Vector3.ZERO)
		if col.y > 0.0:
			var q := snappedf(e, 0.05)
			var fk := Vector2i(k, roundi(q * 20.0))
			var sh: BoxShape3D = formas.get(fk)
			if sh == null:
				sh = BoxShape3D.new()
				sh.size = col * q
				formas[fk] = sh
			var o := body.create_shape_owner(body)
			body.shape_owner_add_shape(o, sh)
			body.shape_owner_set_transform(o, Transform3D(Basis(Vector3.UP, P[b + 3]), base + Vector3(0.0, col.y * q * 0.5, 0.0)))
			_own[i] = o
			_dono_i[o] = i
	_fx_init()
	setup_ms = Time.get_ticks_msec() - t0

# ---------------- tiro, explosão, veículo ----------------
## tiro: quebra os cactos no caminho da bala (ela passa) até maxd; devolve quantos quebrou. envia = avisa a rede
func shoot(o: Vector3, d: Vector3, maxd: float, envia := true) -> int:
	if n == 0 or broken_n >= n:
		return 0
	var achados: Array = []
	var vistos := {}
	for ck in _cells_on_ray(o, d, minf(maxd, 600.0)):
		if not grid.has(ck):
			continue
		for i in (grid[ck] as PackedInt32Array):
			if broken[i] or vistos.has(i):
				continue
			vistos[i] = true
			var t := _raio(i, o, d)
			if t > -0.3 and t <= maxd:
				achados.append([t, i])
		if achados.size() >= 3:
			break
	if achados.is_empty():
		return 0
	achados.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var cnt := 0
	for a in achados:
		if cnt >= 3:
			break
		if quebra(int(a[1]), d, 2.2, true, envia):
			cnt += 1
	return cnt

## explosão em p (granada, veículo): quebra os cactos até R. envia = avisa a rede (só quem jogou a granada)
func blast(p: Vector3, R: float, envia := true) -> int:
	if n == 0:
		return 0
	var lista: Array = []
	var vistos := {}
	for gx in range(floori((p.x - R - 2.0) / CELL), floori((p.x + R + 2.0) / CELL) + 1):
		for gz in range(floori((p.z - R - 2.0) / CELL), floori((p.z + R + 2.0) / CELL) + 1):
			var ck := Vector2i(gx, gz)
			if not grid.has(ck):
				continue
			for i in (grid[ck] as PackedInt32Array):
				if broken[i] or vistos.has(i):
					continue
				vistos[i] = true
				var b := i * 5
				var base := Vector3(P[b], P[b + 1], P[b + 2])
				var top := base.y + _alt[K[i]] * P[b + 4]
				var q := Vector3(base.x, clampf(p.y, base.y, top), base.z)
				var dd := q.distance_to(p)
				if dd < R:
					lista.append([dd, i])
	if lista.is_empty():
		return 0
	lista.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for a in lista:
		var i: int = a[1]
		var b := i * 5
		var dir := Vector3(P[b] - p.x, 0.0, P[b + 2] - p.z)
		quebra(i, dir, lerpf(10.0, 4.5, clampf(float(a[0]) / R, 0.0, 1.0)), true, envia)
	return lista.size()

## veículos de chão andando (buggy e moto): o cacto quebra um pouco antes do encontro, sem parar o carro
func _physics_process(dt: float) -> void:
	if n == 0 or main == null:
		return
	var V = main.get("vehicles")
	if V == null or not is_instance_valid(V):
		return
	var t0 := Time.get_ticks_usec()
	for v in V.list:
		if not is_instance_valid(v):
			continue
		if v is CharacterBody3D:
			if AEREO.has(String(v.get("KIND"))):
				_aereo(v as CharacterBody3D, dt)
			continue
		if not (v is VehicleBody3D):
			continue
		var vb := v as VehicleBody3D
		if vb.freeze or vb.sleeping or bool(v.get("dead")):
			_push.erase(vb.get_instance_id())
			continue
		_veiculo(vb, dt)
	preload("res://scripts/perf.gd").add("cactos(f)", t0)

func _veiculo(vb: VehicleBody3D, dt: float) -> void:
	var tam: Vector2 = VEIC.get(String(vb.get("KIND")), Vector2.ZERO)
	if tam == Vector2.ZERO:
		return
	var lv := vb.linear_velocity
	var sp := Vector2(lv.x, lv.z).length()
	var vid := vb.get_instance_id()
	var gas := maxf(float(vb.get("gas")), float(vb.get("rev")))
	if sp < 0.4 and gas < 0.2:
		_push.erase(vid)
		return
	var xf := vb.global_transform
	var p := xf.origin
	var bt := xf.basis.transposed()                   # base do veículo é só giro: a inversa é a transposta
	var vl := bt * lv
	var la := 1.5 * dt + 0.02                         # olha 1,5 passo da física à frente: quebra antes de encostar
	var R := maxf(tam.x, tam.y) + sp * la + 1.8
	var encostado := false
	for gx in range(floori((p.x - R) / CELL), floori((p.x + R) / CELL) + 1):
		for gz in range(floori((p.z - R) / CELL), floori((p.z + R) / CELL) + 1):
			var ck := Vector2i(gx, gz)
			if not grid.has(ck):
				continue
			for i in (grid[ck] as PackedInt32Array):
				if broken[i]:
					continue
				var b := i * 5
				var k := int(K[i])
				var e := P[b + 4]
				var base := Vector3(P[b], P[b + 1], P[b + 2])
				if base.y > p.y + 1.8 or base.y + _alt[k] * e < p.y - 0.9:
					continue                          # passando por cima (pulo) ou embaixo
				var q := bt * (base - p)
				var rb := (_rad[k] + (0.05 if _rad[k] > 0.4 else 0.12)) * e    # tronco (e um tico dos braços)
				var x0 := -tam.x - rb
				var x1 := tam.x + rb
				var z0 := -tam.y - rb
				var z1 := tam.y + rb
				if sp >= V_MIN:
					x0 += minf(0.0, vl.x * la)
					x1 += maxf(0.0, vl.x * la)
					z0 += minf(0.0, vl.z * la)
					z1 += maxf(0.0, vl.z * la)
					if q.x > x0 and q.x < x1 and q.z > z0 and q.z < z1:
						_atropela(vb, i, lv, sp, k)
				elif q.x > x0 - 0.15 and q.x < x1 + 0.15 and q.z > z0 - 0.15 and q.z < z1 + 0.15 and gas >= 0.2:
					encostado = true
					var tt: float = float(_push.get(vid, 0.0)) + dt
					_push[vid] = tt
					if tt >= EMPURRA_S:
						_push.erase(vid)
						var fw := xf.basis.z * (1.0 if float(vb.get("gas")) >= float(vb.get("rev")) else -1.0)
						_atropela(vb, i, fw * 3.0, 3.0, k)
	if not encostado:
		_push.erase(vid)

## planador e helicóptero: o próprio corpo deles (as caixas da armação e da asa, a bola de baixo) andando 1,5 passo
## da física à frente; o cacto que ia bater quebra antes de encostar (o veículo nem sente). Só no aparelho que
## simula o veículo (o de outro aparelho chega pela rede: quem pilota quebra e avisa)
func _aereo(cb: CharacterBody3D, dt: float) -> void:
	if bool(cb.get("dead")) or String(cb.get("rdrv")) != "":
		return
	var vv: Vector3 = cb.velocity
	var sp := vv.length()
	if sp < 0.8:
		return
	var p := cb.global_position
	var R := 6.0 + sp * dt * 1.5                      # asa do planador: 3 m para cada lado
	var perto := false
	for gx in range(floori((p.x - R) / CELL), floori((p.x + R) / CELL) + 1):
		for gz in range(floori((p.z - R) / CELL), floori((p.z + R) / CELL) + 1):
			if grid.has(Vector2i(gx, gz)):
				perto = true
				break
		if perto:
			break
	if not perto:
		return
	if _kc == null:
		_kc = KinematicCollision3D.new()
	if not cb.test_move(cb.global_transform, vv * (1.5 * dt + 0.02), _kc, 0.001, false, 4):
		return
	var meu: bool = cb.get("driver") != null
	for c in _kc.get_collision_count():
		if _kc.get_collider_rid(c) == rid:
			_quebra_forma(_kc.get_collider_shape_index(c), _kc.get_position(c), vv, maxf(sp, 3.0), meu)

## o planador/helicóptero encostou no corpo dos cactos (glider.gd/heli.gd, na batida): quebra o cacto daquela forma
## (pedaços para o lado da batida). A batida não tira vida (quem chama ignora)
func bateu(shape_idx: int, at: Vector3, v: Vector3, envia: bool) -> void:
	_quebra_forma(shape_idx, at, v, maxf(v.length(), 3.0), envia)

func _quebra_forma(shape_idx: int, at: Vector3, v: Vector3, forca: float, envia: bool) -> void:
	var i := -1
	if is_instance_valid(body) and shape_idx >= 0:
		i = int(_dono_i.get(body.shape_find_owner(shape_idx), -1))
	if i < 0:
		i = _mais_perto(at, 2.5)                      # (não achou a forma: o cacto mais perto da batida)
	if i >= 0:
		quebra(i, v, forca, true, envia)

## o cacto inteiro (com colisão) mais perto do ponto, até r metros (no chão, de lado)
func _mais_perto(at: Vector3, r: float) -> int:
	var best := -1
	var bd := r * r
	var ck := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	if not grid.has(ck):
		return -1
	for i in (grid[ck] as PackedInt32Array):
		if broken[i] or _own[i] < 0:
			continue
		var b := i * 5
		var d := Vector2(P[b] - at.x, P[b + 2] - at.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return best

func _atropela(vb: VehicleBody3D, i: int, lv: Vector3, sp: float, k: int) -> void:
	var meu: bool = vb.get("driver") != null           # sou eu dirigindo: aviso os outros
	if not quebra(i, lv, maxf(sp, 3.0), true, meu):
		return
	if String(vb.get("rdrv")) == "" and not vb.freeze:
		vb.linear_velocity *= 0.985 if k == 2 else 0.965    # freadinha (o carro não para)

# ---------------- quebrar ----------------
## quebra o cacto i: some do desenho e da colisão; fx = pedaços, poeira e som (perto da câmera); envia = avisa a rede.
## dir = para onde os pedaços vão; forca = m/s (tiro ~2, carro = a velocidade dele)
func quebra(i: int, dir: Vector3, forca: float, fx := true, envia := true) -> bool:
	if i < 0 or i >= n or broken[i] != 0:
		return false
	broken[i] = 1
	broken_n += 1
	if _own[i] >= 0 and is_instance_valid(body):
		body.shape_owner_set_disabled(_own[i], true)
	_esconde(i)
	if fx:
		_efeito(i, dir, forca)
	if envia:
		_manda(i, dir, forca)
	return true

## o cacto i some do MultiMesh do bloco: na primeira vez o MultiMesh vira uma cópia montada daqui (o original é do
## recurso do bloco, guardado para a próxima partida); o quebrado fica com a base zerada (não desenha nada)
func _esconde(i: int) -> void:
	var j := MI[i]
	if j < 0 or j >= _mmi.size():
		return
	var mmi = _mmi[j]
	if mmi == null or not is_instance_valid(mmi):
		return
	var buf = _mm_buf[j]
	if buf == null:
		var mm0: MultiMesh = (mmi as MultiMeshInstance3D).multimesh
		var ids: Array = _mm_ids[j]
		if mm0 == null or mm0.instance_count != ids.size() or not (mmi as Node3D).is_inside_tree():
			_mmi[j] = null                            # não confere com os dados (outra versão do mapa): não mexe
			return
		var inv := (mmi as Node3D).global_transform.affine_inverse()
		var nb := PackedFloat32Array()
		nb.resize(ids.size() * 12)
		for c in ids:
			var b := int(c) * 5
			var at := IX[c] * 12
			if at < 0 or at + 12 > nb.size():
				_mmi[j] = null
				return
			var e := P[b + 4]
			var xf := inv * Transform3D(Basis(Vector3.UP, P[b + 3]).scaled(Vector3(e, e, e)), Vector3(P[b], P[b + 1], P[b + 2]))
			var bs := xf.basis
			var o := xf.origin
			nb[at] = bs.x.x; nb[at + 1] = bs.y.x; nb[at + 2] = bs.z.x; nb[at + 3] = o.x
			nb[at + 4] = bs.x.y; nb[at + 5] = bs.y.y; nb[at + 6] = bs.z.y; nb[at + 7] = o.y
			nb[at + 8] = bs.x.z; nb[at + 9] = bs.y.z; nb[at + 10] = bs.z.z; nb[at + 11] = o.z
		for c in ids:
			if broken[c] and int(c) != i:
				_zera(nb, IX[c] * 12)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = ids.size()
		mm.mesh = mm0.mesh
		(mmi as MultiMeshInstance3D).multimesh = mm
		buf = nb
	var pb: PackedFloat32Array = buf
	_zera(pb, IX[i] * 12)
	_mm_buf[j] = pb
	((mmi as MultiMeshInstance3D).multimesh as MultiMesh).buffer = pb

static func _zera(buf: PackedFloat32Array, at: int) -> void:
	for q in [0, 1, 2, 4, 5, 6, 8, 9, 10]:
		buf[at + q] = 0.0

## raio contra as cápsulas do cacto i (no espaço dele): distância até a primeira batida ou -1
func _raio(i: int, o: Vector3, d: Vector3) -> float:
	var b := i * 5
	var k := int(K[i])
	var e := P[b + 4]
	var base := Vector3(P[b], P[b + 1], P[b + 2])
	# esfera em volta (descarta rápido)
	var h := _alt[k] * e
	var c := base + Vector3(0.0, h * 0.5, 0.0)
	var rr := Vector2(h * 0.5, _bnd[k] * e).length()
	var oc := c - o
	var tc := oc.dot(d)
	if oc.length_squared() - tc * tc > rr * rr:
		return -1.0
	var inv := Basis(Vector3.UP, -P[b + 3])
	var lo := inv * (o - base) / e
	var ld := inv * d
	var best := INF
	var cap: PackedFloat32Array = _cap[k]
	for q in range(0, cap.size() - 6, 7):
		var t := _ray_capsule(lo, ld, Vector3(cap[q], cap[q + 1], cap[q + 2]), Vector3(cap[q + 3], cap[q + 4], cap[q + 5]), cap[q + 6])
		if t > -0.3 and t < best:
			best = t
	return best * e if best < INF else -1.0

static func _ray_capsule(ro: Vector3, rd: Vector3, pa: Vector3, pb: Vector3, r: float) -> float:
	var ba := pb - pa
	var oa := ro - pa
	var baba := ba.dot(ba)
	if baba < 1e-8:
		# esfera
		var bq := rd.dot(oa)
		var cq := oa.dot(oa) - r * r
		var hq := bq * bq - cq
		return -bq - sqrt(hq) if hq > 0.0 else -1.0
	var bard := ba.dot(rd)
	var baoa := ba.dot(oa)
	var rdoa := rd.dot(oa)
	var oaoa := oa.dot(oa)
	var a := baba - bard * bard
	var b := baba * rdoa - baoa * bard
	var c := baba * oaoa - baoa * baoa - r * r * baba
	var h := b * b - a * c
	if h >= 0.0 and absf(a) > 1e-6:
		var t := (-b - sqrt(h)) / a
		var y := baoa + t * bard
		if y > 0.0 and y < baba:
			return t
	# pontas (esferas)
	var best := INF
	for pc in [pa, pb]:
		var oc: Vector3 = ro - pc
		var b2 := rd.dot(oc)
		var c2 := oc.dot(oc) - r * r
		var h2 := b2 * b2 - c2
		if h2 > 0.0:
			best = minf(best, -b2 - sqrt(h2))
	return best if best < INF else -1.0

## células de 16 m que um raio atravessa (no chão), em ordem (igual ao glass.gd)
func _cells_on_ray(o: Vector3, d: Vector3, maxd: float) -> Array:
	var out := []
	var x := floori(o.x / CELL)
	var z := floori(o.z / CELL)
	var sx := 1 if d.x > 0.0 else -1
	var sz := 1 if d.z > 0.0 else -1
	var tdx := CELL / absf(d.x) if absf(d.x) > 1e-6 else INF
	var tdz := CELL / absf(d.z) if absf(d.z) > 1e-6 else INF
	var tmx := ((float(x + (1 if sx > 0 else 0)) * CELL) - o.x) / d.x if absf(d.x) > 1e-6 else INF
	var tmz := ((float(z + (1 if sz > 0 else 0)) * CELL) - o.z) / d.z if absf(d.z) > 1e-6 else INF
	out.append(Vector2i(x, z))
	if Vector2(d.x, d.z).length() < 1e-4:
		return out
	var guard := 0
	while guard < 64:
		guard += 1
		if tmx < tmz:
			if tmx > maxd:
				break
			x += sx
			tmx += tdx
		else:
			if tmz > maxd:
				break
			z += sz
			tmz += tdz
		out.append(Vector2i(x, z))
	return out

# ---------------- rede ----------------
func _manda(i: int, dir: Vector3, forca: float) -> void:
	var mn = main.get("mnet") if main != null else null
	if mn == null or not is_instance_valid(mn):
		return
	var hd := Vector2(dir.x, dir.z).normalized()
	_out.append([i, snappedf(hd.x, 0.01), snappedf(hd.y, 0.01), snappedf(clampf(forca, 0.0, 40.0), 0.1)])
	if _out.size() >= LOTE_MAX:
		_flush()
	elif _out.size() == 1:
		_out_t = ENVIO_S
		set_process(true)

func _flush() -> void:
	if _out.is_empty():
		return
	var mn = main.get("mnet") if main != null else null
	if mn != null and is_instance_valid(mn) and mn.has_method("send_ev"):
		mn.send_ev({"k": "cq", "c": _out})
	_out = []

## aviso de outro aparelho: quebra os mesmos aqui (efeito só perto). Lido desconfiando: lista, número inteiro no
## intervalo, direção e força limitadas; no máximo RX_MAX quebras por remetente a cada RX_JANELA
func net_event(d: Dictionary, from := "") -> void:
	var c = d.get("c")
	if not (c is Array) or n == 0:
		return
	var agora := Time.get_ticks_msec()
	var j: Array = _rx.get(from, [agora, 0])
	if agora - int(j[0]) > RX_JANELA:
		j = [agora, 0]
	var lst: Array = c
	for q in mini(lst.size(), LOTE_MAX * 2):
		if int(j[1]) >= RX_MAX:
			break
		var it = lst[q]
		var id := -1
		var dx := 0.0
		var dz := 0.0
		var f := 2.2
		if it is Array and (it as Array).size() >= 1:
			id = _id(it[0])
			if (it as Array).size() >= 4:
				dx = clampf(_num(it[1]), -1.0, 1.0)
				dz = clampf(_num(it[2]), -1.0, 1.0)
				f = clampf(_num(it[3]), 0.0, 40.0)
		else:
			id = _id(it)
		if id < 0 or id >= n or broken[id] != 0:
			continue
		j[1] = int(j[1]) + 1
		quebra(id, Vector3(dx, 0.0, dz), f, true, false)
	_rx[from] = j

static func _id(x) -> int:
	if x is int:
		return x
	if x is float and is_finite(x) and absf(x) < 1e7 and float(x) == floorf(x):
		return int(x)
	return -1

static func _num(x) -> float:
	if x is int:
		return float(x)
	if x is float and is_finite(x):
		return x
	return 0.0

## os quebrados (1 bit por cacto, base64): resposta para quem voltou para a partida
func net_snapshot() -> String:
	var raw := PackedByteArray()
	raw.resize((n + 7) / 8)
	for i in n:
		if broken[i]:
			raw[i >> 3] = raw[i >> 3] | (1 << (i & 7))
	return Marshalls.raw_to_base64(raw)

## voltei para a partida: quebra (sem efeito, sem avisar) os que já estavam quebrados lá
func net_restore(s) -> int:
	if not (s is String) or (s as String).length() > 4 * ((n + 7) / 8) / 3 + 8 or n == 0:
		return 0
	var txt: String = s
	for q in txt.length():
		var ch := txt.unicode_at(q)
		var ok := (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57) or ch == 43 or ch == 47 or ch == 61
		if not ok:
			return 0
	var raw := Marshalls.base64_to_raw(txt)
	var cnt := 0
	for i in mini(n, raw.size() * 8):
		if (raw[i >> 3] >> (i & 7)) & 1 and broken[i] == 0:
			quebra(i, Vector3.ZERO, 0.0, false, false)
			cnt += 1
	return cnt

# ---------------- efeito: pedaços, poeira, lascas e som ----------------
func _efeito(i: int, dir: Vector3, forca: float) -> void:
	var b := i * 5
	var base := Vector3(P[b], P[b + 1], P[b + 2])
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var dc := cam.global_position.distance_to(base) if cam else 0.0
	var fq := Engine.get_process_frames()
	if fq != _fx_quadro:
		_fx_quadro = fq
		_fx_q = 0
	if dc > FX_DIST or _fx_q >= MAX_FX_QUADRO:
		return
	_fx_q += 1
	var k := int(K[i])
	var e := P[b + 4]
	var hd := Vector3(dir.x, 0.0, dir.z)
	if hd.length() < 0.05:
		var a := randf() * TAU
		hd = Vector3(cos(a), 0.0, sin(a))
	hd = hd.normalized()
	_pedacinhos(i, hd, forca)
	_poeira(base, _alt[k] * e, k == 2, hd, forca)
	if dc < SOM_DIST:
		_som(base + Vector3(0.0, minf(1.2, _alt[k] * e * 0.4), 0.0), k == 2, forca)

## o cacto vira MUITOS pedacinhos: nascem espalhados pelo volume dele (tronco e braços: as cápsulas do tiro), virados
## como estavam (casca para fora), e saem para fora e para cima, mais para o lado da batida (bala, carro, explosão)
func _pedacinhos(i: int, hd: Vector3, forca: float) -> void:
	if _pm == null:
		return
	var b := i * 5
	var k := int(K[i])
	var e := P[b + 4]
	var base := Vector3(P[b], P[b + 1], P[b + 2])
	var bs := Basis(Vector3.UP, P[b + 3])
	var cap: PackedFloat32Array = _cap[k]
	var nc := cap.size() / 7
	if nc == 0:
		return
	var pesos := PackedFloat32Array()
	var soma := 0.0
	for c in nc:
		var o := c * 7
		var r := cap[o + 6]
		soma += r * r * (Vector3(cap[o], cap[o + 1], cap[o + 2]).distance_to(Vector3(cap[o + 3], cap[o + 4], cap[o + 5])) + r * 1.33)
		pesos.append(soma)
	var bola := _alt[k] < 1.6
	var npc := randi_range(9, 12) if bola else randi_range(17, 23)
	var smax := 0.26 if bola else 0.35
	var voa := forca > 4.0                             # carro / explosão: voam mais alto e mais longe
	for q in npc:
		var x := randf() * soma
		var c := 0
		while c < nc - 1 and pesos[c] < x:
			c += 1
		var o := c * 7
		var pa := Vector3(cap[o], cap[o + 1], cap[o + 2])
		var pb := Vector3(cap[o + 3], cap[o + 4], cap[o + 5])
		var ax := pb - pa
		ax = ax.normalized() if ax.length_squared() > 1e-6 else Vector3.UP
		var t1 := ax.cross(Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized()
		var t2 := ax.cross(t1)
		var ang := randf() * TAU
		var rad := t1 * cos(ang) + t2 * sin(ang)
		var wp := base + bs * ((pa.lerp(pb, randf()) + rad * cap[o + 6] * sqrt(randf()) * 0.8) * e)
		# virado como estava no cacto: y no comprido da cápsula, casca (+z) para fora
		var yw := (bs * ax).normalized()
		var zw := bs * rad
		zw = (zw - yw * zw.dot(yw)).normalized()
		var rot := Basis(yw.cross(zw), yw, zw).orthonormalized().get_rotation_quaternion()
		# tamanho e forma: caixa torta (cada eixo de um tamanho e um pouco entortada)
		var sz := lerpf(0.08, smax, pow(randf(), 1.4)) * e
		var fs := Basis.from_scale(Vector3(sz * randf_range(0.75, 1.15), sz * randf_range(0.8, 1.5), sz * randf_range(0.6, 1.0)))
		var fsh := Basis(Vector3(1, 0, 0), Vector3(randf_range(-0.3, 0.3), 1, randf_range(-0.2, 0.2)), Vector3(0, 0, 1))
		var fora := zw
		fora.y *= 0.4
		var v := fora * randf_range(0.6, 2.0) + Vector3.UP * randf_range(1.0, 3.0) + hd * forca * randf_range(0.25, 0.7)
		if voa:
			v += Vector3.UP * randf_range(0.5, 2.2)
		var s := _prox
		_prox = (_prox + 1) % MAX_PEDACINHOS
		if _pe[s] == 0:
			pedacinhos += 1
		_pp[s] = wp
		_pv[s] = v
		_pw[s] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * randf_range(5.0, 13.0)
		_pq[s] = rot
		_pf[s] = fsh * fs
		_pe[s] = 1
		_pt[s] = 0.0
		_pr[s] = randf_range(5.0, 7.0)
		_pg[s] = base.y                                # chão no pé do cacto; mede de novo quando sai de perto
		_pgx[s] = Vector2(base.x, base.z)
		_pk[s] = 0
		var tint := randf_range(0.86, 1.1)
		var oc := s * 16
		_pbuf[oc + 12] = tint
		_pbuf[oc + 13] = tint
		_pbuf[oc + 14] = tint * randf_range(0.9, 1.05)
		_pbuf[oc + 15] = 1.0
		_poe(s, Basis(rot) * _pf[s], wp)
	_pm.buffer = _pbuf
	_pmi.visible = true
	set_process(true)

## altura do chão embaixo de p (raio para baixo). Carro, gente e bot não contam (eles saem andando): passa deles
func _chao(p: Vector3, padrao: float) -> float:
	if not is_inside_tree():
		return padrao
	if _rq == null:
		_rq = PhysicsRayQueryParameters3D.new()
		_rq.collision_mask = 1
	_rq.from = p + Vector3(0.0, 0.6, 0.0)
	_rq.to = p - Vector3(0.0, 30.0, 0.0)
	var ex: Array[RID] = [rid]
	var ss := get_world_3d().direct_space_state
	for tentativa in 3:
		_rq.exclude = ex
		var h := ss.intersect_ray(_rq)
		if h.is_empty():
			return padrao
		var c = h.get("collider")
		if c == null or (c is StaticBody3D and not (c is AnimatableBody3D)):
			return (h.position as Vector3).y
		ex.append(h.rid)
	return padrao

## metade da altura (no mundo) da caixa de 1 m com essa base
static func _meia(M: Basis) -> float:
	return 0.5 * (absf(M.x.y) + absf(M.y.y) + absf(M.z.y))

## rotação deitada: o eixo mais fino e mais em pé fica bem em pé (o pedacinho deita na face maior)
static func _deitado(q: Quaternion, f: Basis) -> Quaternion:
	var B := Basis(q)
	var eixos := [B.x, B.y, B.z]
	var tams := [maxf(f.x.length(), 0.001), maxf(f.y.length(), 0.001), maxf(f.z.length(), 0.001)]
	var best := 0
	var nota := -1.0
	for a in 3:
		var nt: float = absf((eixos[a] as Vector3).y) / float(tams[a])
		if nt > nota:
			nota = nt
			best = a
	var ax: Vector3 = (eixos[best] as Vector3).normalized()
	var alvo := Vector3.UP if ax.y >= 0.0 else Vector3.DOWN
	if ax.dot(alvo) > 0.9999:
		return q
	return (Quaternion(ax, alvo) * q).normalized()

func _poe(s: int, M: Basis, p: Vector3) -> void:
	var o := s * 16
	_pbuf[o] = M.x.x
	_pbuf[o + 1] = M.y.x
	_pbuf[o + 2] = M.z.x
	_pbuf[o + 3] = p.x
	_pbuf[o + 4] = M.x.y
	_pbuf[o + 5] = M.y.y
	_pbuf[o + 6] = M.z.y
	_pbuf[o + 7] = p.y
	_pbuf[o + 8] = M.x.z
	_pbuf[o + 9] = M.y.z
	_pbuf[o + 10] = M.z.z
	_pbuf[o + 11] = p.z

## anda os pedacinhos: no ar (gravidade e giro), quique (1 ou 2, com atrito), deita no chão, fica parado 5 a 7 s e
## encolhe até sumir em 0,5 s
func _anda(dt: float) -> void:
	var mudou := false
	for s in MAX_PEDACINHOS:
		var st := _pe[s]
		if st == 0:
			continue
		var t := _pt[s] + dt
		_pt[s] = t
		if st == 1:
			var v := _pv[s]
			v.y -= GRAV * dt
			var p := _pp[s] + v * dt
			var w := _pw[s]
			var q: Quaternion = _pq[s]
			var wl := w.length()
			if wl > 0.01:
				q = (Quaternion(w / wl, wl * dt) * q).normalized()
			var gx := _pgx[s]
			if Vector2(p.x - gx.x, p.z - gx.y).length_squared() > 0.25:
				_pg[s] = _chao(p, _pg[s])
				_pgx[s] = Vector2(p.x, p.z)
			var M := Basis(q) * _pf[s]
			var g := _pg[s]
			var he := _meia(M)
			if p.y - he <= g and v.y < 0.0:
				p.y = g + he
				if _pk[s] < 2 and -v.y > 1.6:
					v.y = -v.y * 0.35                     # quica, perde força e gira menos
					v.x *= 0.5
					v.z *= 0.5
					w *= 0.5
					_pk[s] += 1
				else:
					_pg[s] = _chao(p, g)
					_pq1[s] = _deitado(q, _pf[s])
					_pe[s] = 2
					_pt[s] = 0.0
					v = Vector3.ZERO
			elif t > 8.0:
				_pe[s] = 4                                # nunca achou o chão: some assim mesmo
				_pt[s] = 0.0
			_pv[s] = v
			_pw[s] = w
			_pq[s] = q
			_pp[s] = p
			_poe(s, M, p)
			mudou = true
		elif st == 2:
			var q2: Quaternion = _pq[s].slerp(_pq1[s], minf(1.0, dt * 16.0))
			if t >= 0.16:
				q2 = _pq1[s]
				_pe[s] = 3
				_pt[s] = 0.0
			_pq[s] = q2
			var M2 := Basis(q2) * _pf[s]
			var p2 := _pp[s]
			p2.y = _pg[s] + _meia(M2)
			_pp[s] = p2
			_poe(s, M2, p2)
			mudou = true
		elif st == 3:
			if t >= _pr[s]:
				_pe[s] = 4
				_pt[s] = 0.0
		else:
			var kk := 1.0 - t / 0.5
			if kk <= 0.0:
				_pe[s] = 0
				pedacinhos -= 1
				_poe(s, Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
			else:
				var M4 := (Basis(_pq[s]) * _pf[s]) * kk
				var p4 := _pp[s]
				p4.y = _pg[s] + _meia(M4)
				_poe(s, M4, p4)
			mudou = true
	if mudou:
		_pm.buffer = _pbuf
	if pedacinhos <= 0:
		pedacinhos = 0
		_pmi.visible = false

func _poeira(base: Vector3, h: float, bola: bool, hd: Vector3, forca: float) -> void:
	if _dust.is_empty():
		return
	var d: CPUParticles3D = _dust[_fx_i % _dust.size()]
	var c: CPUParticles3D = _chips[_fx_i % _chips.size()]
	_fx_i += 1
	var hb := minf(h, 2.6)
	d.global_position = base + Vector3(0.0, hb * 0.35, 0.0)
	d.emission_box_extents = Vector3(0.35, hb * 0.35, 0.35)
	d.restart()
	c.global_position = base + Vector3(0.0, hb * (0.5 if bola else 0.3), 0.0)
	c.emission_box_extents = Vector3(0.2, hb * 0.3, 0.2)
	c.direction = (Vector3.UP * 1.4 + hd * clampf(forca / 8.0, 0.2, 1.2)).normalized()
	c.restart()

func _som(p: Vector3, bola: bool, forca: float) -> void:
	if _snd.is_empty():
		return
	var a: AudioStreamPlayer3D = _snd[_snd_i % _snd.size()]
	_snd_i += 1
	a.stream = _sons[randi() % _sons.size()]
	a.pitch_scale = randf_range(1.18, 1.35) if bola else randf_range(0.86, 1.08)
	a.volume_db = clampf(-6.0 + forca * 0.4, -6.0, 1.0)
	a.global_position = p
	a.play()

func _fx_init() -> void:
	# poeira: bolinhas macias cor de areia, sobem e somem
	var gt := GradientTexture2D.new()
	gt.width = 64
	gt.height = 64
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	gt.gradient = gr
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.vertex_color_use_as_albedo = true
	dm.albedo_texture = gt
	dm.disable_receive_shadows = true
	var qm := QuadMesh.new()
	qm.size = Vector2(1.1, 1.1)
	qm.material = dm
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	ramp.colors = PackedColorArray([Color(0.82, 0.7, 0.54, 0.0), Color(0.82, 0.7, 0.54, 0.6), Color(0.84, 0.74, 0.6, 0.0)])
	var cresce := Curve.new()
	cresce.add_point(Vector2(0.0, 0.5))
	cresce.add_point(Vector2(1.0, 1.0))
	# lascas: pedacinhos verde claro que espirram e caem
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.roughness = 0.9
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.045, 0.025)
	bm.material = cm
	var cores := Gradient.new()
	cores.offsets = PackedFloat32Array([0.0, 1.0])
	cores.colors = PackedColorArray([Color(0.5, 0.64, 0.3), Color(0.8, 0.86, 0.56)])
	var some := Curve.new()
	some.add_point(Vector2(0.0, 1.0))
	some.add_point(Vector2(0.75, 1.0))
	some.add_point(Vector2(1.0, 0.0))
	for q in 3:
		var d := CPUParticles3D.new()
		d.name = "poeira_%d" % q
		d.mesh = qm
		d.emitting = false
		d.one_shot = true
		d.explosiveness = 0.85
		d.amount = 12
		d.lifetime = 1.5
		d.local_coords = false
		d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		d.emission_box_extents = Vector3(0.35, 0.8, 0.35)
		d.direction = Vector3.UP
		d.spread = 75.0
		d.initial_velocity_min = 0.5
		d.initial_velocity_max = 1.8
		d.gravity = Vector3(0.0, -0.3, 0.0)
		d.damping_min = 0.8
		d.damping_max = 1.6
		d.scale_amount_min = 0.7
		d.scale_amount_max = 1.5
		d.scale_amount_curve = cresce
		d.color_ramp = ramp
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(d)
		_dust.append(d)
		var c := CPUParticles3D.new()
		c.name = "lascas_%d" % q
		c.mesh = bm
		c.emitting = false
		c.one_shot = true
		c.explosiveness = 0.95
		c.amount = 18
		c.lifetime = 0.9
		c.local_coords = false
		c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		c.emission_box_extents = Vector3(0.2, 0.5, 0.2)
		c.direction = Vector3.UP
		c.spread = 55.0
		c.initial_velocity_min = 2.0
		c.initial_velocity_max = 5.0
		c.gravity = Vector3(0.0, -9.8, 0.0)
		c.particle_flag_rotate_y = true
		c.angle_min = -180.0
		c.angle_max = 180.0
		c.angular_velocity_min = -540.0
		c.angular_velocity_max = 540.0
		c.scale_amount_min = 0.6
		c.scale_amount_max = 1.5
		c.scale_amount_curve = some
		c.color_initial_ramp = cores
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
		_chips.append(c)
		var a := AudioStreamPlayer3D.new()
		a.name = "som_%d" % q
		a.unit_size = 6.0
		a.max_distance = 70.0
		add_child(a)
		_snd.append(a)
	# pedacinhos: um MultiMesh só para todos (1 chamada de desenho); fica escondido sem nenhum ativo
	_pm = MultiMesh.new()
	_pm.transform_format = MultiMesh.TRANSFORM_3D
	_pm.use_colors = true
	_pm.instance_count = MAX_PEDACINHOS
	_pm.mesh = _malha_pedaco()
	_pbuf.resize(MAX_PEDACINHOS * 16)
	_pbuf.fill(0.0)
	_pm.buffer = _pbuf
	_pmi = MultiMeshInstance3D.new()
	_pmi.name = "pedacinhos"
	_pmi.multimesh = _pm
	_pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pmi.visible = false
	add_child(_pmi)
	_pp.resize(MAX_PEDACINHOS)
	_pv.resize(MAX_PEDACINHOS)
	_pw.resize(MAX_PEDACINHOS)
	_pe.resize(MAX_PEDACINHOS)
	_pt.resize(MAX_PEDACINHOS)
	_pr.resize(MAX_PEDACINHOS)
	_pg.resize(MAX_PEDACINHOS)
	_pgx.resize(MAX_PEDACINHOS)
	_pk.resize(MAX_PEDACINHOS)
	for q in MAX_PEDACINHOS:
		_pq.append(Quaternion.IDENTITY)
		_pq1.append(Quaternion.IDENTITY)
		_pf.append(Basis.IDENTITY)
	_gera_sons()

## malha do pedacinho (caixa de 1 m, centrada): fatia torta de cacto. Casca (+z) com estrias (gomo verde e vão mais
## escuro), miolo verde claro nos cortes e nas tampas (com a borda verde da casca)
static func _malha_pedaco() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var N := 5
	var ga := deg_to_rad(38.0)
	var anel: Array = [Vector3(-0.2, 0.0, -0.5)]       # contorno: corte, arco da casca, corte
	var casca: Array = [false]
	for j in N + 1:
		var a := lerpf(-ga, ga, float(j) / N)
		var x := 0.5 * sin(a) / sin(ga)
		var z := 0.46 - 0.12 * (1.0 - cos(a)) / (1.0 - cos(ga))
		if j % 2 == 1:
			x *= 1.04
			z += 0.045                                 # gomo para fora
		anel.append(Vector3(x, 0.0, z))
		casca.append(true)
	anel.append(Vector3(0.2, 0.0, -0.5))
	casca.append(false)
	var na := anel.size()
	var yt := PackedFloat32Array()
	var yb := PackedFloat32Array()
	for j in na:
		yt.append(0.5 + rng.randf_range(-0.09, 0.07))
		yb.append(-0.5 + rng.randf_range(-0.07, 0.09))
	var vs: Array = []
	var ns: Array = []
	var cs: Array = []
	var gomo := Color(0.34, 0.53, 0.23)
	var vao := Color(0.21, 0.37, 0.14)
	var polpa := Color(0.77, 0.83, 0.53)
	var corte := Color(0.68, 0.75, 0.45)
	for j in na:
		var j2 := (j + 1) % na
		var a0: Vector3 = anel[j] + Vector3(0, yb[j], 0)
		var a1: Vector3 = anel[j2] + Vector3(0, yb[j2], 0)
		var b1: Vector3 = anel[j2] + Vector3(0, yt[j2], 0)
		var b0: Vector3 = anel[j] + Vector3(0, yt[j], 0)
		var c := corte
		if casca[j] and casca[j2]:
			c = gomo if j % 2 == 0 else vao
		_tri_p(vs, ns, cs, a0, a1, b1, c, c, c, Vector3.ZERO)
		_tri_p(vs, ns, cs, a0, b1, b0, c, c, c, Vector3.ZERO)
	for lado in [1.0, -1.0]:
		var ys: PackedFloat32Array = yt if lado > 0.0 else yb
		var cen := Vector3.ZERO
		for j in na:
			cen += (anel[j] as Vector3) + Vector3(0, ys[j], 0)
		cen /= float(na)
		var dentro := cen - Vector3(0.0, lado, 0.0)
		for j in na:
			var j2 := (j + 1) % na
			var c0: Color = gomo if casca[j] else polpa
			var c1: Color = gomo if casca[j2] else polpa
			_tri_p(vs, ns, cs, cen, (anel[j] as Vector3) + Vector3(0, ys[j], 0), (anel[j2] as Vector3) + Vector3(0, ys[j2], 0), polpa, c0, c1, dentro)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(vs)
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(ns)
	arr[Mesh.ARRAY_COLOR] = PackedColorArray(cs)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.88
	am.surface_set_material(0, mat)
	return am

## triângulo com a normal para fora (longe de 'dentro'); frente no sentido horário, como o kit.gd
static func _tri_p(vs: Array, ns: Array, cs: Array, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, dentro: Vector3) -> void:
	var fn := (b - a).cross(c - a)
	if fn.length_squared() < 1e-12:
		return
	var n := fn.normalized()
	if fn.dot((a + b + c) / 3.0 - dentro) > 0.0:
		vs.append_array([a, c, b])
		cs.append_array([ca, cc, cb])
	else:
		n = -n
		vs.append_array([a, b, c])
		cs.append_array([ca, cb, cc])
	ns.append_array([n, n, n])

## estalo do cacto quebrando, feito aqui (3 jeitos): baque grave curto + estalo de fibra + chiado da polpa
static func _gera_sons() -> void:
	if not _sons.is_empty():
		return
	var rate := 22050
	for v in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7301 + v * 131
		var dur := 0.45
		var ns := int(rate * dur)
		var s := PackedFloat32Array()
		s.resize(ns)
		var f0: float = [118.0, 100.0, 136.0][v]
		var ph := 0.0
		var lp := 0.0
		var lp2 := 0.0
		for q in ns:
			var t := float(q) / rate
			ph += TAU * lerpf(f0, 50.0, minf(1.0, t / 0.2)) / rate
			var wn := rng.randf_range(-1.0, 1.0)
			lp += (wn - lp) * 0.32
			lp2 += (lp - lp2) * 0.45
			var baque := sin(ph) * exp(-t * 15.0) * 0.95
			var estalo := (lp - lp2 * 0.7) * exp(-t * 24.0) * 0.85
			var polpa := lp2 * 0.25 * exp(-absf(t - 0.07) * 28.0)
			s[q] = baque + estalo + polpa
		# fibras rompendo: estalinhos espalhados no começo
		for c in 6 + v:
			var at := int(rng.randf_range(0.0, 0.17) * rate)
			var amp := rng.randf_range(0.35, 0.8)
			for q in 260:
				if at + q >= ns:
					break
				s[at + q] += rng.randf_range(-1.0, 1.0) * amp * exp(-q / 40.0)
		var data := PackedByteArray()
		data.resize(ns * 2)
		var pico := 0.01
		for q in ns:
			pico = maxf(pico, absf(s[q]))
		for q in ns:
			var fade := minf(1.0, float(ns - q) / (0.06 * rate))
			data.encode_s16(q * 2, int(clampf(s[q] / pico * 0.9 * fade, -1.0, 1.0) * 30000.0))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = rate
		w.stereo = false
		w.data = data
		_sons.append(w)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	if pedacinhos > 0:
		_anda(dt)
	if not _out.is_empty():
		_out_t -= dt
		if _out_t <= 0.0:
			_flush()
	if pedacinhos <= 0 and _out.is_empty():
		set_process(false)
	preload("res://scripts/perf.gd").add("cactos", t0)
